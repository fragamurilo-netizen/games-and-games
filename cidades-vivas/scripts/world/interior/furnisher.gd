class_name Furnisher
extends RefCounted
## Mobiliador dos interiores gerados (cap. 45, camadas 5 a 7). Recebe a planta pronta do
## InteriorGen e, cômodo por cômodo, põe as camas de quem mora ali e depois os móveis das regras
## de data/interiors/arranjos.json (e programas.json para comércio), escolhendo cada peça pelo que
## a família pode pagar e pelo jeito dela (fé, time, vícios, bagunça, bichos, crianças).
##
## Cada cômodo vira uma grade fina (10 cm) de ocupação: parede, móvel, espaço de uso na frente do
## móvel e passagem das portas e escadas. Um móvel só entra se couber, se o espaço de uso dele
## ficar livre e se todas as portas do cômodo continuarem ligadas por um caminho de pelo menos
## meio metro — ninguém fica preso e nenhuma porta é bloqueada.

const T := 0.16                  # espessura das paredes (igual ao BuildingBuilder)
const F_FREE := 0
const F_SOLID := 1
const F_FURN := 2
const F_CLEAR := 3
const F_PASS := 4

enum { SN, SS, SW, SE }          # lados do cômodo: parede norte (z menor), sul, oeste, leste
const SIDE_ROT := [0.0, 180.0, 90.0, 270.0]
const K_WALL := 0
const K_WIN := 1
const K_DOOR := 2
const K_OPEN := 3

## Tampo dos móveis antigos de data/objects.json (sem "superficie"): [altura, largura, fundo, desloc. x]
const SURF := {
	"comoda": [0.86, 0.9, 0.4, 0.0], "criado_mudo": [0.56, 0.38, 0.32, 0.0], "mesa_centro": [0.43, 0.9, 0.46, 0.0],
	"mesa_jantar_4": [0.76, 0.8, 0.8, 0.0], "bancada_pia": [0.92, 0.5, 0.46, 0.5], "escrivaninha_pc": [0.75, 0.4, 0.45, 0.36],
	"mesa_escritorio": [0.75, 0.6, 0.5, 0.3], "mesa_cafe": [0.76, 0.45, 0.45, 0.0], "caixa_balcao": [1.02, 0.45, 0.4, -0.35],
	"balcao_padaria": [1.0, 1.3, 0.4, 0.7], "balcao_bar": [1.1, 2.2, 0.42, 0.0], "mesa_bar": [0.76, 0.55, 0.55, 0.0],
	"mesa_professor": [0.76, 1.0, 0.5, 0.0], "estante_livros": [1.9, 0.9, 0.3, 0.0], "arquivo": [1.32, 0.42, 0.5, 0.0],
	"pia_banheiro": [0.9, 0.2, 0.2, 0.18], "maquina_lavar": [0.9, 0.5, 0.5, 0.0], "geladeira": [1.75, 0.5, 0.5, 0.0],
}
const BED_DOUBLE := ["cama_casal_madeira", "cama_casal_box", "cama_casal", "cama_queen"]
const BED_SINGLE := ["cama_solteiro_madeira", "cama_solteiro_box", "cama_solteiro"]


class Item:
	var obj := ""
	var pos := Vector2.ZERO
	var rot := 0.0
	var w := 0.5
	var d := 0.5
	var h := 0.5
	var y := 0.0
	var side := -1
	var t := 0.0
	var key := ""
	var surf: Array = []
	var used: Array = []          # Rect2 ocupados no tampo (coordenadas locais do móvel)
	var clear: Array = []         # Rect2 do espaço de uso (planta)
	var var_i := 0
	var dono := ""

	func facing() -> Vector2:
		return Furnisher.dir_of(rot)


class Occ:
	var rm: InteriorGen.Room
	var g: InteriorGen.Grid
	var fi := 0
	var r := 0.1
	var x0 := 0.0
	var z0 := 0.0
	var x1 := 0.0
	var z1 := 0.0
	var nx := 0
	var nz := 0
	var f := PackedByteArray()
	var sat_any := PackedInt32Array()
	var sat_hard := PackedInt32Array()
	var dirty := true
	var items: Array = []
	var keys := {}
	var landings: Array[Vector2] = [] # passagens sem folha e patamares
	var doors: Array = []          # {p: Vector2, n: Vector2, side, t, main}
	var windows: Array = []        # {p, n, side, t, kind}
	var kinds: Array = [PackedByteArray(), PackedByteArray(), PackedByteArray(), PackedByteArray()]
	var kpre: Array = [[], [], [], []]     # somas acumuladas de cada tipo ao longo do lado
	var wall_used: Array = [[], [], [], []]   # [a, b, base]
	var ceil_used: Array = []
	var flat_used: Array = []
	var cond := {}
	var commerce := false
	var missing: Array = []        # donos de cama que não couberam aqui

	func ix(px: float) -> int:
		return int(floor((px - x0) / r))

	func iz(pz: float) -> int:
		return int(floor((pz - z0) / r))

	func at(i: int, k: int) -> int:
		if i < 0 or k < 0 or i >= nx or k >= nz:
			return F_SOLID
		return f[k * nx + i]

	func side_len(s: int) -> Vector2:
		## Faixa (mín, máx) da coordenada ao longo do lado.
		return Vector2(x0, x1) if s == SN or s == SS else Vector2(z0, z1)


# =================================================================== entrada

static func furnish(c: InteriorGen.Ctx) -> void:
	if _objs.is_empty() or _tams.is_empty():
		prepare()
	var unit_types := {}
	for rm: InteriorGen.Room in c.rooms:
		if not unit_types.has(rm.unit):
			unit_types[rm.unit] = {}
		unit_types[rm.unit][rm.tipo] = true
	var base := {"classe": c.cls, "epoca": c.era, "clima": c.climate, "regiao": c.region,
		"fe": String(c.spec.get("fe", ["catolica", "evangelica"][c.rng.randi() % 2] if c.tags.has("igreja") else "nenhuma"))}
	base.merge(c.cond_extra, true)
	var conds := {}
	for u in c.units:
		var hp: HouseholdPlan = c.units[u]["plano"]
		var cd := hp.conditions(c.cls, c.era, c.climate, c.region)
		if "em_obra" in c.units[u].get("reformas", []):
			cd["em_obra"] = true
		cd["_time"] = HouseholdPlan.TEAMS.find(hp.team)
		conds[u] = cd
	var occs: Array = []
	for rm: InteriorGen.Room in c.rooms:
		if rm.tipo == "elevador":
			continue
		var o := _occ(c, rm)
		if o.nx <= 0 or o.nz <= 0:
			continue
		o.cond = conds.get(rm.unit, base).duplicate()
		o.cond["_tipos"] = unit_types.get(rm.unit, {})
		o.commerce = not conds.has(rm.unit)
		occs.append(o)
	# 1. camas primeiro, em todos os cômodos (camas = moradores)
	for o: Occ in occs:
		_sleep(c, o)
	# confere morador a morador: quem não ganhou lugar (por falta de espaço ou porque a planta
	# apertou os quartos) entra na lista de quem dorme fora do próprio quarto
	var placed := {}
	for o: Occ in occs:
		for it: Item in o.items:
			if it.dono != "":
				for dn in it.dono.split(","):
					placed["%s/%s" % [o.rm.unit, dn]] = true
	for u in c.units:
		var hp: HouseholdPlan = c.units[u]["plano"]
		for i in hp.members.size():
			var dn := "m%d" % i
			if placed.has("%s/%s" % [u, dn]):
				continue
			var already := false
			for o: Occ in occs:
				if o.rm.unit == u and dn in o.missing:
					already = true
			if already:
				continue
			for o: Occ in occs:
				if o.rm.unit == u:
					o.missing.append(dn)
					break
	# quem ficou sem lugar no próprio quarto dorme num colchão (bebê, no berço) em outro cômodo
	var order := ["sala", "quarto", "quarto_crianca", "quarto_casal", "quarto_idoso", "escritorio", "dependencia", "sala_jantar", "varanda", "corredor", "cozinha"]
	for o: Occ in occs:
		for dono: String in o.missing:
			var ok := false
			for tipo: String in order:
				for o2: Occ in occs:
					var hp2: HouseholdPlan = c.units[o.rm.unit]["plano"]
					var baby := int(hp2.members[int(dono.substr(1))]["idade"]) < 2
					if o2.rm.unit == o.rm.unit and o2.rm.tipo == tipo and _bed_one(c, o2, ["berco"] if baby else ["colchao_chao"], dono, false, false) != null:
						ok = true
						break
				if ok:
					break
			if not ok:
				push_warning("InteriorGen %s: sem lugar para %s (%s)" % [c.spec.get("id", "?"), dono, o.rm.unit])
	# 2. o resto da casa
	for o: Occ in occs:
		_furnish_room(c, o)
	for o: Occ in occs:
		_emit(c, o)


static func _sleep(c: InteriorGen.Ctx, o: Occ) -> void:
	var rm := o.rm
	var unit_hp: HouseholdPlan = c.units.get(rm.unit, {}).get("plano", null)
	if unit_hp == null:
		return
	if not rm.sleepers.is_empty():
		_beds(c, o, unit_hp, rm.sleepers, rm.bed)
	var sala_extra: Array = rm.extra.get("dorme_na_sala", [])
	for m in sala_extra:
		if m in rm.sleepers:
			continue
		_bed_one(c, o, ["colchao_chao"] if _ci(c) >= 2 else ["sofa_cama", "colchao_chao"], "m%d" % int(m), false)


static func _furnish_room(c: InteriorGen.Ctx, o: Occ) -> void:
	var rm := o.rm
	var unit_hp: HouseholdPlan = c.units.get(rm.unit, {}).get("plano", null)
	# 2. casa de um cômodo só: o canto da cozinha entra antes do resto
	var tipos: Dictionary = o.cond.get("_tipos", {})
	if unit_hp != null and not rm.ext and rm.tipo in ["sala", "quarto", "quarto_casal"] and not tipos.has("cozinha") and (rm.bed == "kitnet" or rm.tipo == "sala"):
		for rule: Dictionary in _ints.get("arranjos", {}).get("cozinha_canto", []):
			if _rule_ok(c, o, rule):
				_apply_rule(c, o, rule)
	# 3. regras do cômodo (ou do programa da loja)
	var rules: Array = []
	if rm.shop != "":
		rules = _ints.get("programas", {}).get(rm.shop, {}).get("loja", [])
	else:
		rules = _ints.get("arranjos", {}).get(rm.tipo, [])
	var style_rules: Array = []
	if unit_hp != null and rm.tipo == "sala":
		style_rules = _ints.get("estilos", {}).get(unit_hp.taste, {}).get("objetos", [])
	# Sofá e televisão primeiro. Depois entram as preferências dos moradores,
	# antes de os itens genéricos consumirem as paredes disponíveis.
	for rule: Dictionary in rules:
		if _rule_ok(c, o, rule):
			_apply_rule(c, o, rule)
		if not style_rules.is_empty() and rule.get("chave", "") == "tv":
			for piece: Dictionary in style_rules:
				if _rule_ok(c, o, piece):
					_apply_rule(c, o, piece)


# =================================================================== grade do cômodo

static func _occ(c: InteriorGen.Ctx, rm: InteriorGen.Room) -> Occ:
	var o := Occ.new()
	o.rm = rm
	o.fi = rm.fi
	o.g = c.grids[rm.fi]
	var area := rm.area()
	o.r = 0.1 if area <= 110 else 0.2
	o.x0 = rm.rect.position.x - 0.5 + T * 0.5
	o.z0 = rm.rect.position.y - 0.5 + T * 0.5
	o.x1 = rm.rect.end.x + 0.5 - T * 0.5
	o.z1 = rm.rect.end.y + 0.5 - T * 0.5
	o.nx = int(ceil((o.x1 - o.x0) / o.r - 0.001))
	o.nz = int(ceil((o.z1 - o.z0) / o.r - 0.001))
	if o.nx <= 0 or o.nz <= 0:
		return o
	o.f.resize(o.nx * o.nz)
	o.f.fill(F_SOLID)
	# célula a célula: as do cômodo enchem direto; só as de parede pedem conta fina
	var g := o.g
	for cz in range(rm.rect.position.y - 1, rm.rect.end.y + 1):
		var k0 := maxi(0, int(ceil((cz - o.z0) / o.r - 0.5)))
		var k1 := mini(o.nz, int(ceil((cz + 1 - o.z0) / o.r - 0.5)))
		for cx in range(rm.rect.position.x - 1, rm.rect.end.x + 1):
			var i0 := maxi(0, int(ceil((cx - o.x0) / o.r - 0.5)))
			var i1 := mini(o.nx, int(ceil((cx + 1 - o.x0) / o.r - 0.5)))
			if g.rid(cx, cz) == rm.id:
				for k in range(k0, k1):
					for i in range(i0, i1):
						o.f[k * o.nx + i] = F_FREE
			elif g.wallish(cx, cz):
				for k in range(k0, k1):
					var pz := o.z0 + (k + 0.5) * o.r
					for i in range(i0, i1):
						if _inside(o, o.x0 + (i + 0.5) * o.r, pz):
							o.f[k * o.nx + i] = F_FREE
	_scan_openings(o)
	_scan_passages(o)
	_scan_kinds(o)
	_mark_stairs(c, o)
	o.dirty = true
	return o


static func _inside(o: Occ, px: float, pz: float) -> bool:
	var cx := int(floor(px))
	var cz := int(floor(pz))
	var id := o.rm.id
	var g := o.g
	if g.rid(cx, cz) == id:
		return true
	if not g.wallish(cx, cz):
		return false
	var dx := px - (cx + 0.5)
	var dz := pz - (cz + 0.5)
	var h := T * 0.5 + 0.02
	var sx := 1 if dx > 0.0 else -1
	var sz := 1 if dz > 0.0 else -1
	if absf(dx) > h and g.rid(cx + sx, cz) == id:
		return true
	if absf(dz) > h and g.rid(cx, cz + sz) == id:
		return true
	if absf(dx) > h and absf(dz) > h and g.rid(cx + sx, cz + sz) == id and g.wallish(cx + sx, cz) and g.wallish(cx, cz + sz):
		return true
	return false


static func _side_of_normal(n: Vector2i) -> int:
	if n == Vector2i(0, 1):
		return SN
	if n == Vector2i(0, -1):
		return SS
	if n == Vector2i(1, 0):
		return SW
	return SE


static func _scan_openings(o: Occ) -> void:
	var r := o.rm.rect
	var g := o.g
	for cz in range(r.position.y - 1, r.end.y + 1):
		for cx in range(r.position.x - 1, r.end.x + 1):
			var code := g.at(cx, cz)
			var is_door := code == InteriorGen.C_DOOR or code == InteriorGen.C_MAIN or code == InteriorGen.C_GATE
			var is_win := code == InteriorGen.C_WIN or code == InteriorGen.C_BASC or code == InteriorGen.C_VIT
			if not is_door and not is_win:
				continue
			for n: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if g.rid(cx + n.x, cz + n.y) != o.rm.id:
					continue
				var s := _side_of_normal(n)
				var p := Vector2(cx + 0.5, cz + 0.5)
				var e := {"p": p, "n": Vector2(n), "side": s, "t": p.x if s == SN or s == SS else p.y, "code": code}
				if is_door:
					e["main"] = code != InteriorGen.C_DOOR
					o.doors.append(e)
					# passagem: 1,1 m de largura por 1,05 m para dentro
					var a := p + Vector2(n) * (T * 0.5)
					var b := p + Vector2(n) * 1.05
					var half := Vector2(absf(n.y), absf(n.x)) * 0.55
					_mark_rect(o, _rect_from(a - half, b + half), F_PASS, true)
				else:
					o.windows.append(e)
	# porta principal primeiro
	o.doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bool(a["main"]) and not bool(b["main"]))


static func _scan_kinds(o: Occ) -> void:
	var r := o.rm.rect
	for s in 4:
		var span := o.side_len(s)
		var n := int(ceil((span.y - span.x) / o.r - 0.001))
		var arr := PackedByteArray()
		arr.resize(n)
		for i in n:
			var t := span.x + (i + 0.5) * o.r
			var cell := Vector2i.ZERO
			match s:
				SN:
					cell = Vector2i(int(floor(t)), r.position.y - 1)
				SS:
					cell = Vector2i(int(floor(t)), r.end.y)
				SW:
					cell = Vector2i(r.position.x - 1, int(floor(t)))
				_:
					cell = Vector2i(r.end.x, int(floor(t)))
			var code := o.g.at(cell.x, cell.y)
			var k := K_OPEN
			match code:
				InteriorGen.C_WALL, InteriorGen.C_MURO:
					k = K_WALL
				InteriorGen.C_WIN, InteriorGen.C_BASC, InteriorGen.C_VIT:
					k = K_WIN
				InteriorGen.C_DOOR, InteriorGen.C_MAIN, InteriorGen.C_GATE:
					k = K_DOOR
			arr[i] = k
		o.kinds[s] = arr
		var pres: Array = []
		for kk in 4:
			var pre := PackedInt32Array()
			pre.resize(n + 1)
			for i in n:
				pre[i + 1] = pre[i] + (1 if arr[i] == kk else 0)
			pres.append(pre)
		o.kpre[s] = pres


static func _scan_passages(o: Occ) -> void:
	## Um vão de corredor, sem porta, também precisa de passagem livre para a sala.
	var r := o.rm.rect
	for n: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var edge := Vector2i(r.end.x - 1 if n.x > 0 else r.position.x, r.end.y - 1 if n.y > 0 else r.position.y)
		var along := Vector2i(absi(n.y), absi(n.x))
		for i in r.size.x if n.x == 0 else r.size.y:
			var p := edge + along * i
			var cl := p + n
			if o.g.rid(p.x, p.y) != o.rm.id or o.g.at(cl.x, cl.y) != InteriorGen.C_ROOM:
				continue
			if o.g.wallish(cl.x + along.x, cl.y + along.y) and o.g.wallish(cl.x - along.x, cl.y - along.y):
				_landing(o, p)


static func _landing(o: Occ, cell: Vector2i) -> void:
	if o.g.rid(cell.x, cell.y) != o.rm.id:
		return
	o.landings.append(Vector2(cell) + Vector2(0.5, 0.5))
	_mark_rect(o, Rect2(Vector2(cell), Vector2.ONE), F_PASS, true)


static func _mark_stairs(c: InteriorGen.Ctx, o: Occ) -> void:
	var dirs := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}
	for st: Dictionary in c.stairs:
		var fi := int(st.get("andar", 0))
		var dv: Vector2i = dirs.get(String(st.get("dir", "N")), Vector2i(0, -1))
		var de: Array = st.get("de", [0, 0])
		var c0 := Vector2i(int(de[0]), int(de[1]))
		var comp := int(st.get("comp", 5))
		if fi == o.fi:
			for k in comp:
				var cl := c0 + dv * k
				_mark_rect(o, Rect2(Vector2(cl.x - 0.05, cl.y - 0.05), Vector2(1.1, 1.1)), F_SOLID, false)
			_landing(o, c0 - dv)
		elif fi == o.fi - 1:
			_landing(o, c0 + dv * comp)


static func _rect_from(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(a.x - b.x), absf(a.y - b.y)))


static func _mark_rect(o: Occ, rc: Rect2, val: int, only_free: bool) -> void:
	var i0 := maxi(0, int(floor((rc.position.x - o.x0) / o.r + 0.3)))
	var i1 := mini(o.nx, int(ceil((rc.end.x - o.x0) / o.r - 0.3)))
	var k0 := maxi(0, int(floor((rc.position.y - o.z0) / o.r + 0.3)))
	var k1 := mini(o.nz, int(ceil((rc.end.y - o.z0) / o.r - 0.3)))
	for k in range(k0, k1):
		for i in range(i0, i1):
			var idx := k * o.nx + i
			var cur := o.f[idx]
			if only_free:
				if cur == F_FREE or (val == F_PASS and cur == F_CLEAR):
					o.f[idx] = val
			else:
				if cur != F_SOLID or val == F_SOLID:
					o.f[idx] = val
	o.dirty = true


static func _sat(o: Occ) -> void:
	if not o.dirty:
		return
	var W := o.nx + 1
	o.sat_any.resize(W * (o.nz + 1))
	o.sat_hard.resize(W * (o.nz + 1))
	o.sat_any.fill(0)
	o.sat_hard.fill(0)
	for k in o.nz:
		var ra := 0
		var rh := 0
		for i in o.nx:
			var v := o.f[k * o.nx + i]
			ra += 1 if v != F_FREE else 0
			rh += 1 if v == F_SOLID or v == F_FURN else 0
			o.sat_any[(k + 1) * W + i + 1] = o.sat_any[k * W + i + 1] + ra
			o.sat_hard[(k + 1) * W + i + 1] = o.sat_hard[k * W + i + 1] + rh
	o.dirty = false


static func _count(o: Occ, sat: PackedInt32Array, rc: Rect2) -> int:
	## Quantas células "ruins" há em rc (fora da grade conta como ruim).
	var i0 := int(floor((rc.position.x - o.x0) / o.r + 0.25))
	var i1 := int(ceil((rc.end.x - o.x0) / o.r - 0.25))
	var k0 := int(floor((rc.position.y - o.z0) / o.r + 0.25))
	var k1 := int(ceil((rc.end.y - o.z0) / o.r - 0.25))
	if i1 <= i0 or k1 <= k0:
		return 0
	if i0 < 0 or k0 < 0 or i1 > o.nx or k1 > o.nz:
		return 1 << 20
	var W := o.nx + 1
	return sat[k1 * W + i1] - sat[k0 * W + i1] - sat[k1 * W + i0] + sat[k0 * W + i0]


# =================================================================== utilidades

static func dir_of(rot: float) -> Vector2:
	var a := deg_to_rad(rot)
	return Vector2(sin(a), cos(a)).round()


static func rot_of(d: Vector2) -> float:
	if absf(d.x) > absf(d.y):
		return 90.0 if d.x > 0 else 270.0
	return 0.0 if d.y > 0 else 180.0


static func _local_to_plan(it: Item, l: Vector2) -> Vector2:
	var a := deg_to_rad(it.rot)
	return it.pos + Vector2(l.x * cos(a) + l.y * sin(a), -l.x * sin(a) + l.y * cos(a))


static func _local_rect(pos: Vector2, rot: float, lr: Rect2) -> Rect2:
	## Retângulo local (em volta do centro do móvel) levado para a planta (giros de 90°).
	var a := deg_to_rad(rot)
	var cs := cos(a)
	var sn := sin(a)
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p: Vector2 in [lr.position, Vector2(lr.end.x, lr.position.y), lr.end, Vector2(lr.position.x, lr.end.y)]:
		var q := pos + Vector2(p.x * cs + p.y * sn, -p.x * sn + p.y * cs)
		mn = Vector2(minf(mn.x, q.x), minf(mn.y, q.y))
		mx = Vector2(maxf(mx.x, q.x), maxf(mx.y, q.y))
	return Rect2(mn, mx - mn)


static func _def(obj: String) -> Dictionary:
	return _objs.get(obj, {})


static func _tam(obj: String) -> Vector3:
	return _tams.get(obj, Vector3(0.5, 0.5, 0.5))


static func _monta(obj: String) -> String:
	var d := _def(obj)
	if d.has("monta"):
		return String(d["monta"])
	if obj in ["armario_aereo", "tv_parede"]:
		return "parede"
	return "chao"


static func _surf(obj: String) -> Array:
	var d := _def(obj)
	if d.has("superficie"):
		var s: Array = d["superficie"]
		return [float(s[0]), float(s[1]), float(s[2]), 0.0]
	return SURF.get(obj, [])


static var _bottoms := {}
static var _objs: Dictionary = {}
static var _ints: Dictionary = {}
static var _tams: Dictionary = {}


static func prepare() -> void:
	## Chame na thread principal antes de gerar em paralelo: guarda os catálogos e as medidas.
	_objs = DB.objects
	_ints = DB.interiors
	_tams.clear()
	for k in _objs:
		var t: Array = (_objs[k] as Dictionary).get("tam", [0.5, 0.5, 0.5])
		_tams[k] = Vector3(float(t[0]), float(t[1]), float(t[2]) if t.size() > 2 else 0.8)

static var _bottoms_lock := Mutex.new()


static func _bottom(obj: String) -> float:
	## Altura da parte mais baixa de uma peça de parede (quadro a 1,4 m, aéreo a 1,5 m...).
	_bottoms_lock.lock()
	var cached: Variant = _bottoms.get(obj, null)
	_bottoms_lock.unlock()
	if cached != null:
		return float(cached)
	var lo := INF
	for p: Dictionary in _def(obj).get("partes", []):
		if not p.has("t"):
			continue
		var y := float(p["t"][1])
		if p.has("s") and String(p.get("f", "box")) in ["box", "rbox", "glass", "emit"]:
			y -= float(p["s"][1]) * 0.5
		lo = minf(lo, y)
	if lo == INF:
		lo = 0.0
	_bottoms_lock.lock()
	_bottoms[obj] = lo
	_bottoms_lock.unlock()
	return lo

static func _ci(c: InteriorGen.Ctx) -> int:
	return clampi("ABCDE".find(c.cls), 0, 4)


static func _choose(c: InteriorGen.Ctx, o: Occ, cands: Array, avoid := {}) -> String:
	## Escolhe entre os candidatos pelo preço que a casa pode pagar (classe A leva o mais caro,
	## E o mais barato), com sorte no meio. Evita repetir peça no mesmo cômodo quando dá.
	var pool: Array = []
	for x in cands:
		if _objs.has(String(x)) and not avoid.has(String(x)):
			pool.append(String(x))
	if pool.is_empty():
		for x in cands:
			if _objs.has(String(x)):
				pool.append(String(x))
	if pool.is_empty():
		return ""
	if pool.size() == 1:
		return pool[0]
	pool.sort_custom(func(a: String, b: String) -> bool: return int(_def(a).get("valor", 0)) < int(_def(b).get("valor", 0)))
	var q := 1.0 - _ci(c) / 4.0
	var ws: Array = []
	var tot := 0.0
	for i in pool.size():
		var rk := float(i) / float(pool.size() - 1)
		var w := exp(-pow(rk - q, 2.0) / 0.09) + 0.06
		ws.append(w)
		tot += w
	var x := c.rng.randf() * tot
	for i in pool.size():
		x -= float(ws[i])
		if x <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


static func _variant(c: InteriorGen.Ctx, o: Occ, obj: String) -> int:
	if obj == "bandeira_time":
		var ti := int(o.cond.get("_time", -1))
		if ti >= 0:
			return ti
	return c.rng.randi() % 61


# =================================================================== condições

static func _rule_ok(c: InteriorGen.Ctx, o: Occ, rule: Dictionary) -> bool:
	var se: Dictionary = rule.get("se", {})
	for k in se:
		var want: Variant = se[k]
		match String(k):
			"sem_comodo":
				if (o.cond.get("_tipos", {}) as Dictionary).has(String(want)) or (String(want) == "sala_jantar" and o.rm.extra.get("com_jantar", false)):
					return false
				continue
			"sem":
				var placed := false
				for it: Item in o.items:
					if it.obj == String(want):
						placed = true
				if placed:
					return false
				continue
		var have: Variant = o.cond.get(k, null)
		if want is bool:
			var truthy := false
			if have is bool:
				truthy = have
			elif have is String:
				truthy = have != "" and have != "nenhuma"
			elif have is Array:
				truthy = not (have as Array).is_empty()
			elif have != null:
				truthy = true
			if truthy != bool(want):
				return false
		elif want is Array:
			var hit := false
			if have is Array:
				for x in have:
					if x in want:
						hit = true
			elif have != null:
				hit = String(have) in want
			if not hit:
				return false
		else:
			if have is Array:
				if not want in have:
					return false
			elif String(have) != String(want):
				return false
	if rule.has("p") and c.rng.randf() >= float(rule["p"]):
		return false
	return true


static func _count_of(c: InteriorGen.Ctx, rule: Dictionary, area := 12.0) -> int:
	var n: Variant = rule.get("n", 1)
	if n is String:
		return int(rule.get("max", 12))
	if n is Array:
		# cômodo grande junta mais coisa (mais quadro, mais planta, mais porta-retrato)
		var hi := int(n[1]) + (int((area - 14.0) / 10.0) if area > 14.0 and int(n[1]) >= 1 else 0)
		return c.rng.randi_range(int(n[0]), mini(hi, int(n[1]) * 3))
	return int(n)


# =================================================================== regras

static func _apply_rule(c: InteriorGen.Ctx, o: Occ, rule: Dictionary) -> void:
	var onde := String(rule.get("onde", "parede"))
	var n := _count_of(c, rule, float(o.rm.area()))
	var fill := rule.get("n", 1) is String
	var cands: Array = rule.get("obj", [])
	if onde == "fileiras":
		var obj := _choose(c, o, cands)
		if obj != "":
			_rows(c, o, obj, rule)
		return
	if onde == "janela":
		var obj := _choose(c, o, cands)
		if obj != "":
			_windows_dress(c, o, obj)
		return
	if onde == "teto" and rule.has("grade"):
		var obj := _choose(c, o, cands)
		if obj != "":
			_ceiling_grid(c, o, obj, float(rule["grade"]))
		return
	var used := {}
	var i := 0
	while i < n:
		i += 1
		# a peça que a casa escolheu; se não couber, a próxima da lista (geladeira menor...)
		var tried := used.duplicate()
		var it: Item = null
		var obj := ""
		for attempt in cands.size():
			obj = _choose(c, o, cands, tried)
			if obj == "" or tried.has(obj):
				break
			it = _place_by(c, o, obj, rule, onde)
			if it != null:
				break
			tried[obj] = true
		if it == null:
			return
		if not fill:
			used[obj] = true
		if rule.has("chave") and not o.keys.has(String(rule["chave"])):
			o.keys[String(rule["chave"])] = it
			it.key = String(rule["chave"])
		for ac: Dictionary in rule.get("acompanha", []):
			if String(ac.get("onde", "")) == "parede_alta":
				_place_wall_high(c, o, String(ac["obj"]), {}, it)


# ------------------------------------------------------------- chão encostado

static func _place_by(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary, onde: String) -> Item:
	match onde:
		"parede", "canto", "porta":
			return _place_floor_wall(c, o, obj, rule, onde)
		"centro":
			return _place_center(c, o, obj, rule)
		"frente_de":
			return _place_front_of(c, o, obj, rule)
		"sobre":
			return _place_on(c, o, obj, rule)
		"parede_alta":
			return _place_wall_high(c, o, obj, rule, null)
		"teto":
			return _place_ceiling(c, o, obj)
	return null


static func _clear_depth(o: Occ, obj: String, tam: Vector3) -> float:
	var tags: Array = _def(obj).get("tags", [])
	if tam.z < 0.06:
		return 0.0
	if tam.x * tam.y < 0.12:
		return 0.0
	if "planta" in tags or obj.begins_with("planta") or obj.begins_with("vaso") or obj in ["lixeira_cozinha", "balde_rodo", "botijao_gas", "caixa_dagua", "pilha_tijolos", "saco_cimento", "entulho", "carrinho_mao", "casinha_cachorro", "pote_racao", "manequim", "pilha_pneus"]:
		return 0.0
	return 0.95 if o.commerce else 0.55


static func _place_floor_wall(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary, onde: String, dono := "") -> Item:
	var tam := _tam(obj)
	var cd := _clear_depth(o, obj, tam)
	# O funcionário fica atrás do balcão. Encostá-lo na parede deixaria
	# a posição de atendimento dentro da alvenaria.
	var aisle := 0.0
	if o.rm.shop != "":
		for slot: Dictionary in _def(obj).get("slots", []):
			var approach: Array = slot.get("chegar", [])
			if slot.get("papel", "") == "funcionario" and approach.size() >= 3 and float(approach[2]) < 0:
				aisle = maxf(aisle, maxf(1.0, -float(approach[2]) - tam.y * 0.5 + 0.45))
	var envelope := Vector3(tam.x, tam.y + aisle, tam.z)
	var key_it: Item = o.keys.get(String(rule.get("frente", "")), null)
	var near_door: Dictionary = o.doors[0] if not o.doors.is_empty() else {}
	var diag := maxf(1.0, Vector2(o.x1 - o.x0, o.z1 - o.z0).length())
	var same: Array = []
	for prev: Item in o.items:
		if prev.obj == obj and prev.side >= 0:
			same.append(prev)
	var far := bool(rule.get("longe_porta", false))
	var near := bool(rule.get("perto_porta", false))
	var win := bool(rule.get("perto_janela", false))
	var step := maxf(o.r, 0.2)
	var cands: Array = []
	for s in 4:
		var span := o.side_len(s)
		var lo := span.x + tam.x * 0.5
		var hi := span.y - tam.x * 0.5
		if hi < lo - 0.001:
			continue
		var ts: Array = []
		if onde == "canto":
			ts = [lo, hi]
		else:
			var t := lo
			while t <= hi + 0.001:
				ts.append(t)
				t += step
			if absf(float(ts[ts.size() - 1]) - hi) > 0.01:
				ts.append(hi)
		var mid_wall := Vector2.ZERO
		for t: float in ts:
			if onde == "porta":
				if near_door.is_empty() or int(near_door["side"]) != s:
					continue
				var dt := absf(t - float(near_door["t"]))
				if dt < 0.6 + tam.x * 0.5 or dt > 1.8 + tam.x * 0.5:
					continue
			if not _fits_wall(o, s, t, envelope, cd):
				continue
			var p := _side_point(o, s, t, tam.y)
			var sc := c.rng.randf() * 0.6
			# Em banheiros mínimos, o canto pode cair no encontro de duas
			# paredes. Mantém o eixo da louça dentro da faixa do cômodo.
			if o.rm.tipo == "banheiro" and o.rm.area() <= 2:
				sc -= absf(t - (span.x + span.y) * 0.5) * 2.0
			var dmin := _door_dist(o, p)
			if far:
				sc += dmin / diag * 3.0
			if near:
				sc += (1.0 - dmin / diag) * 3.0
			if dmin < 0.9:
				sc -= 1.0
			if win and _has_kind(o, s, t - tam.x * 0.5, t + tam.x * 0.5, K_WIN):
				sc += 2.0
			if key_it != null:
				if key_it.side >= 0 and s == _opposite(key_it.side):
					sc += 3.0 - absf(t - key_it.t) * 0.8
				else:
					sc -= 2.0
			if t - lo < 0.05 or hi - t < 0.05:
				sc += 0.35 if tam.z > 1.2 else 0.15
			for prev: Item in same:
				if prev.side == s:
					sc += 1.2 - minf(1.2, absf(absf(prev.t - t) - (tam.x + 0.35)) * 0.6)
			cands.append([sc, s, t])
	if cands.is_empty():
		return null
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for k in mini(cands.size(), 6):
		var it := _wall_item(o, obj, tam, int(cands[k][1]), float(cands[k][2]), cd)
		if aisle > 0.0:
			it.pos += it.facing() * aisle
			it.clear = [
				_local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, tam.y * 0.5, tam.x, cd)),
				_local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, -tam.y * 0.5 - aisle, tam.x, aisle)),
			]
		if _commit(o, it):
			it.dono = dono
			return it
	return null


static func _side_point(o: Occ, s: int, t: float, d: float) -> Vector2:
	match s:
		SN:
			return Vector2(t, o.z0 + d * 0.5)
		SS:
			return Vector2(t, o.z1 - d * 0.5)
		SW:
			return Vector2(o.x0 + d * 0.5, t)
	return Vector2(o.x1 - d * 0.5, t)

static func _wall_rects(o: Occ, s: int, t: float, w: float, d: float, cd: float) -> Array:
	## [pegada, espaço de uso] de um móvel encostado no lado s, centrado em t.
	var g := 0.01
	match s:
		SN:
			return [Rect2(t - w * 0.5, o.z0 + g, w, d), Rect2(t - w * 0.5, o.z0 + g + d, w, cd)]
		SS:
			return [Rect2(t - w * 0.5, o.z1 - g - d, w, d), Rect2(t - w * 0.5, o.z1 - g - d - cd, w, cd)]
		SW:
			return [Rect2(o.x0 + g, t - w * 0.5, d, w), Rect2(o.x0 + g + d, t - w * 0.5, cd, w)]
	return [Rect2(o.x1 - g - d, t - w * 0.5, d, w), Rect2(o.x1 - g - d - cd, t - w * 0.5, cd, w)]


static func _fits_wall(o: Occ, s: int, t: float, tam: Vector3, cd: float) -> bool:
	var a := t - tam.x * 0.5
	var b := t + tam.x * 0.5
	if _has_kind(o, s, a, b, K_DOOR) or _has_kind(o, s, a, b, K_OPEN):
		return false
	if tam.z > 1.0 and _has_kind(o, s, a, b, K_WIN):
		return false
	for wu: Array in o.wall_used[s]:
		if b > float(wu[0]) and a < float(wu[1]) and tam.z > float(wu[2]) - 0.05:
			return false
	_sat(o)
	var rs := _wall_rects(o, s, t, tam.x, tam.y, cd)
	if _count(o, o.sat_any, rs[0]) > 0:
		return false
	if cd > 0.0 and _count(o, o.sat_hard, rs[1]) > 0:
		return false
	return true


static func _wall_item(o: Occ, obj: String, tam: Vector3, s: int, t: float, cd: float) -> Item:
	var it := Item.new()
	it.obj = obj
	it.w = tam.x
	it.d = tam.y
	it.h = tam.z
	it.side = s
	it.t = t
	it.rot = SIDE_ROT[s]
	var g := 0.01
	match s:
		SN:
			it.pos = Vector2(t, o.z0 + tam.y * 0.5 + g)
		SS:
			it.pos = Vector2(t, o.z1 - tam.y * 0.5 - g)
		SW:
			it.pos = Vector2(o.x0 + tam.y * 0.5 + g, t)
		_:
			it.pos = Vector2(o.x1 - tam.y * 0.5 - g, t)
	if cd > 0.0:
		it.clear = [_local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, tam.y * 0.5, tam.x, cd))]
	return it


static func _fits(o: Occ, it: Item, tam: Vector3, s: int, t: float) -> bool:
	_sat(o)
	var fp := _local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, -tam.y * 0.5, tam.x, tam.y))
	if _count(o, o.sat_any, fp) > 0:
		return false
	for cr: Rect2 in it.clear:
		if _count(o, o.sat_hard, cr) > 0:
			return false
	if s >= 0:
		var a := t - tam.x * 0.5
		var b := t + tam.x * 0.5
		if _has_kind(o, s, a, b, K_DOOR) or _has_kind(o, s, a, b, K_OPEN):
			return false
		if tam.z > 1.0 and not "cama" in _def(it.obj).get("tags", []) and _has_kind(o, s, a, b, K_WIN):
			return false
		# não cobre quadro/peça de parede que já está ali
		for wu: Array in o.wall_used[s]:
			if b > float(wu[0]) and a < float(wu[1]) and tam.z > float(wu[2]) - 0.05:
				return false
	return true


static func _has_kind(o: Occ, s: int, a: float, b: float, k: int) -> bool:
	var pre: PackedInt32Array = o.kpre[s][k]
	var n := pre.size() - 1
	var span := o.side_len(s)
	var i0 := clampi(int(floor((a - span.x) / o.r + 0.3)), 0, n)
	var i1 := clampi(int(ceil((b - span.x) / o.r - 0.3)), 0, n)
	return i1 > i0 and pre[i1] - pre[i0] > 0

static func _opposite(s: int) -> int:
	return [SS, SN, SE, SW][s] if s >= 0 else -1


static func _door_dist(o: Occ, p: Vector2) -> float:
	var best := 99.0
	for d: Dictionary in o.doors:
		best = minf(best, (d["p"] as Vector2).distance_to(p))
	return best


static func _commit_best(o: Occ, cands: Array, dono := "") -> Item:
	if cands.is_empty():
		return null
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for k in mini(cands.size(), 6):
		var it: Item = cands[k][1]
		if _commit(o, it):
			it.dono = dono
			return it
	return null


static func _commit(o: Occ, it: Item, flat := false, check := true) -> bool:
	## Marca o móvel na grade; desfaz se alguma porta ou espaço de uso ficar sem caminho.
	## Com check = false só marca (quem chama confere o caminho no fim, de uma vez).
	var tam := Vector3(it.w, it.d, it.h)
	var fp := _local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, -tam.y * 0.5, tam.x, tam.y))
	if flat:
		for fr: Rect2 in o.flat_used:
			if fr.intersects(fp):
				return false
		o.flat_used.append(fp)
		_finish(o, it)
		return true
	if not check:
		_mark_rect(o, fp, F_FURN, false)
		for cr: Rect2 in it.clear:
			_mark_rect(o, cr, F_CLEAR, true)
		_finish(o, it)
		return true
	var crowded := fp.get_area() > 0.12 and _crowded(o, it, fp)
	var backup := o.f.duplicate()
	_mark_rect(o, fp, F_FURN, false)
	for cr: Rect2 in it.clear:
		_mark_rect(o, cr, F_CLEAR, true)
	if crowded and not _connected(o, it):
		o.f = backup
		o.dirty = true
		return false
	_finish(o, it)
	return true


static func _crowded(o: Occ, it: Item, fp: Rect2) -> bool:
	## Com meio metro livre em volta (menos o lado da parede), o móvel não tem como fechar
	## passagem nenhuma: dá para pular a busca de caminho, que é a parte cara.
	_sat(o)
	var m := 0.55
	var rs: Array = []
	if it.side != SW:
		rs.append(Rect2(fp.position.x - m, fp.position.y - m, m, fp.size.y + m * 2.0))
	if it.side != SE:
		rs.append(Rect2(fp.end.x, fp.position.y - m, m, fp.size.y + m * 2.0))
	if it.side != SN:
		rs.append(Rect2(fp.position.x, fp.position.y - m, fp.size.x, m))
	if it.side != SS:
		rs.append(Rect2(fp.position.x, fp.end.y, fp.size.x, m))
	for r: Rect2 in rs:
		if _count(o, o.sat_hard, r) > 0:
			return true
	return false


static func _finish(o: Occ, it: Item) -> void:
	it.surf = _surf(it.obj)
	if it.obj.begins_with("rack_tv") or it.obj == "tv_rack":
		it.used.append(Rect2(-0.55, -it.d * 0.5, 1.1, it.d))
	o.items.append(it)
	if it.side >= 0 and it.h >= 1.3 and it.y < 0.01:
		o.wall_used[it.side].append([it.t - it.w * 0.5, it.t + it.w * 0.5, 0.0])


static func _connected(o: Occ, new_it: Item) -> bool:
	## Todas as portas ligadas entre si e todo espaço de uso alcançável, com folga de ~0,5 m.
	## Roda numa grade de 0,2 m (célula ruim se qualquer pedaço dela tem parede ou móvel).
	if o.doors.is_empty() and o.landings.is_empty():
		return true
	var q := maxi(1, int(round(0.2 / o.r)))
	var cr := o.r * q
	var mx := (o.nx + q - 1) / q
	var mz := (o.nz + q - 1) / q
	var bad := PackedByteArray()
	bad.resize(mx * mz)
	for k in o.nz:
		var row := (k / q) * mx
		for i in o.nx:
			var v := o.f[k * o.nx + i]
			if v == F_SOLID or v == F_FURN:
				bad[row + i / q] = 1
	# folga: célula andável se ela e as vizinhas (3x3 = 0,6 m) estão livres
	var walk := PackedByteArray()
	walk.resize(mx * mz)
	for k in range(1, mz - 1):
		for i in range(1, mx - 1):
			var b := k * mx + i
			if bad[b] == 0 and bad[b - 1] == 0 and bad[b + 1] == 0 and bad[b - mx] == 0 and bad[b + mx] == 0 \
					and bad[b - mx - 1] + bad[b - mx + 1] + bad[b + mx - 1] + bad[b + mx + 1] <= 1:
				walk[b] = 1
	var seeds: Array = []
	for p: Vector2 in o.landings:
		var x := int(floor((p.x - o.x0) / cr))
		var z := int(floor((p.y - o.z0) / cr))
		if x < 0 or z < 0 or x >= mx or z >= mz or walk[z * mx + x] == 0:
			return false
		seeds.append(z * mx + x)
	for d: Dictionary in o.doors:
		var p: Vector2 = d["p"] + d["n"] * 0.75
		var i := int(floor((p.x - o.x0) / cr))
		var k := int(floor((p.y - o.z0) / cr))
		if i < 0 or k < 0 or i >= mx or k >= mz:
			return false
		var sd := k * mx + i
		if walk[sd] == 0:
			# a passagem pode cair na borda da célula: tenta a vizinha mais para dentro
			var n: Vector2 = d["n"]
			var i2 := i + int(n.x)
			var k2 := k + int(n.y)
			if i2 < 0 or k2 < 0 or i2 >= mx or k2 >= mz or walk[k2 * mx + i2] == 0:
				return false
			sd = k2 * mx + i2
		seeds.append(sd)
	var seen := PackedByteArray()
	seen.resize(mx * mz)
	var offsets := PackedInt32Array([-1, 1, -mx, mx])
	var stack := PackedInt32Array([seeds[0]])
	seen[seeds[0]] = 1
	while not stack.is_empty():
		var cur := stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		for offset: int in offsets:
			var nb := cur + offset
			# A borda nunca está em walk: só visitamos o miolo da grade.
			if seen[nb] == 0 and walk[nb] == 1:
				seen[nb] = 1
				stack.append(nb)
	for sd: int in seeds:
		if seen[sd] == 0:
			return false
	var all: Array = o.items.duplicate()
	all.append(new_it)
	for it: Item in all:
		for r: Rect2 in it.clear:
			var i0 := clampi(int(floor((r.position.x - o.x0) / cr)), 0, mx - 1)
			var i1 := clampi(int(ceil((r.end.x - o.x0) / cr)), i0 + 1, mx)
			var k0 := clampi(int(floor((r.position.y - o.z0) / cr)), 0, mz - 1)
			var k1 := clampi(int(ceil((r.end.y - o.z0) / cr)), k0 + 1, mz)
			var hit := false
			for k in range(k0, k1):
				for i in range(i0, i1):
					if seen[k * mx + i] == 1:
						hit = true
						break
				if hit:
					break
			if not hit:
				return false
	return true

static func _reached(o: Occ, seen: PackedByteArray, cr: Rect2) -> bool:
	var i0 := clampi(int(floor((cr.position.x - o.x0) / o.r)), 0, o.nx - 1)
	var i1 := clampi(int(ceil((cr.end.x - o.x0) / o.r)), 0, o.nx)
	var k0 := clampi(int(floor((cr.position.y - o.z0) / o.r)), 0, o.nz - 1)
	var k1 := clampi(int(ceil((cr.end.y - o.z0) / o.r)), 0, o.nz)
	for k in range(k0, k1):
		for i in range(i0, i1):
			if seen[k * o.nx + i] == 1:
				return true
	return false


# ------------------------------------------------------------- centro

static func _place_center(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary) -> Item:
	var tam := _tam(obj)
	var flat := tam.z < 0.06
	var tags: Array = _def(obj).get("tags", [])
	var ring := 0.45 if ("mesa_refeicao" in tags or "mesa_cafe" in tags or obj.begins_with("mesa_") or obj in ["varal_chao", "piscina_plastico", "paleteira_caixas", "mesa_reuniao", "ilha_cozinha"]) else 0.0
	var key_it: Item = o.keys.get(String(rule.get("frente", "")), null)
	if key_it == null and obj in ["mesa_centro", "mesa_centro_vidro", "tapete"]:
		key_it = o.keys.get("sofa", null)
	if key_it != null:
		var fd := key_it.facing()
		var gap := 0.38 if not flat else -0.1
		for extra: float in [0.0, 0.1, 0.2, -0.05]:
			var it := _row_item(obj, tam, key_it.pos + fd * (key_it.d * 0.5 + gap + extra + tam.y * 0.5), key_it.rot)
			if flat:
				if _commit(o, it, true):
					return it
			elif _fits_center(o, it, tam) and _commit(o, it):
				return it
	_sat(o)
	var cx := (o.x0 + o.x1) * 0.5
	var cz := (o.z0 + o.z1) * 0.5
	var long_x := (o.x1 - o.x0) >= (o.z1 - o.z0)
	var step := maxf(o.r, 0.25)
	var cands: Array = []
	var z := o.z0 + 0.3
	while z < o.z1 - 0.3:
		var x := o.x0 + 0.3
		while x < o.x1 - 0.3:
			for k in 2:
				var along := (k == 0) == long_x     # comprido ao longo do cômodo primeiro
				var ex := tam.x if along else tam.y
				var ez := tam.y if along else tam.x
				var fp := Rect2(x - ex * 0.5, z - ez * 0.5, ex, ez)
				var ok := false
				if flat:
					ok = _inside_room(o, fp)
				else:
					ok = _count(o, o.sat_any, fp) == 0 and (ring == 0.0 or _count(o, o.sat_hard, fp.grow(ring)) == 0)
				if ok:
					var sc := -Vector2(x - cx, z - cz).length() * 0.7 + c.rng.randf() * 0.8 + (0.3 if k == 0 else 0.0)
					if _door_dist(o, Vector2(x, z)) < 1.2:
						sc -= 2.0
					cands.append([sc, x, z, 0.0 if along else 90.0])
			x += step
		z += step
	if cands.is_empty():
		return null
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for k in mini(cands.size(), 6):
		var rot := float(cands[k][3])
		if not flat and c.rng.randf() < 0.5:
			rot += 180.0
		var it := _row_item(obj, tam, Vector2(float(cands[k][1]), float(cands[k][2])), rot)
		if ring > 0.0:
			it.clear = [_local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5 - ring, -tam.y * 0.5 - ring, tam.x + ring * 2.0, tam.y + ring * 2.0))]
		if _commit(o, it, flat):
			return it
	return null

static func _inside_room(o: Occ, fp: Rect2) -> bool:
	## Tapete: pode ir por baixo de móvel, só não atravessa parede.
	var i0 := int(floor((fp.position.x - o.x0) / o.r + 0.25))
	var i1 := int(ceil((fp.end.x - o.x0) / o.r - 0.25))
	var k0 := int(floor((fp.position.y - o.z0) / o.r + 0.25))
	var k1 := int(ceil((fp.end.y - o.z0) / o.r - 0.25))
	if i0 < 0 or k0 < 0 or i1 > o.nx or k1 > o.nz:
		return false
	for k in range(k0, k1):
		for i in range(i0, i1):
			if o.f[k * o.nx + i] == F_SOLID:
				return false
	return true


static func _fits_center(o: Occ, it: Item, tam: Vector3) -> bool:
	_sat(o)
	var fp := _local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, -tam.y * 0.5, tam.x, tam.y))
	if _count(o, o.sat_any, fp) > 0:
		return false
	for cr: Rect2 in it.clear:
		if _count(o, o.sat_hard, cr) > 0:
			return false
	return true


static func _fits_direct(o: Occ, it: Item, tam: Vector3) -> bool:
	## O mesmo que _fits_center, lendo a grade direto (sem refazer a tabela de somas, que custa
	## a sala inteira a cada móvel marcado): usado nas fileiras, que marcam dezenas de peças.
	var fp := _local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, -tam.y * 0.5, tam.x, tam.y))
	if _count_direct(o, fp, false) > 0:
		return false
	for cr: Rect2 in it.clear:
		if _count_direct(o, cr, true) > 0:
			return false
	return true


static func _count_direct(o: Occ, rc: Rect2, hard: bool) -> int:
	var i0 := int(floor((rc.position.x - o.x0) / o.r + 0.25))
	var i1 := int(ceil((rc.end.x - o.x0) / o.r - 0.25))
	var k0 := int(floor((rc.position.y - o.z0) / o.r + 0.25))
	var k1 := int(ceil((rc.end.y - o.z0) / o.r - 0.25))
	if i1 <= i0 or k1 <= k0:
		return 0
	if i0 < 0 or k0 < 0 or i1 > o.nx or k1 > o.nz:
		return 1 << 20
	for k in range(k0, k1):
		var row := k * o.nx
		for i in range(i0, i1):
			var v := o.f[row + i]
			if v == F_SOLID or v == F_FURN or (not hard and v != F_FREE):
				return 1
	return 0


static func _place_front_of(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary) -> Item:
	## Cadeira na frente da mesa, virada para ela, metade enfiada embaixo.
	var key_it: Item = o.keys.get(String(rule.get("frente", "")), null)
	if key_it == null:
		return null
	var tam := _tam(obj)
	var it := Item.new()
	it.obj = obj
	it.w = tam.x
	it.d = tam.y
	it.h = tam.z
	it.rot = fmod(key_it.rot + 180.0, 360.0)
	it.pos = key_it.pos + key_it.facing() * (key_it.d * 0.5 + tam.y * 0.5 - 0.18)
	_sat(o)
	var fp := _local_rect(it.pos, it.rot, Rect2(-tam.x * 0.5, -tam.y * 0.5 + 0.2, tam.x, tam.y - 0.2))
	if _count(o, o.sat_hard, fp) > 0:
		return null
	_finish(o, it)
	return it


# ------------------------------------------------------------- em cima de outro móvel

static func _place_on(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary) -> Item:
	var tam := _tam(obj)
	var hosts: Array = []
	if rule.has("sobre"):
		var k: Item = o.keys.get(String(rule["sobre"]), null)
		if k != null:
			hosts.append(k)
	else:
		for it: Item in o.items:
			if not it.surf.is_empty() and it.y < 0.01:
				hosts.append(it)
		_shuffle(c, hosts)
	for host: Item in hosts:
		if host.surf.is_empty():
			continue
		var sh := float(host.surf[0])
		var sw := float(host.surf[1])
		var sd := float(host.surf[2])
		var ox := float(host.surf[3])
		var w := tam.x
		var d := tam.y
		var turn := 0.0
		if w > sw or d > sd:
			if d <= sw and w <= sd:
				turn = 90.0
				var tmp := w
				w = d
				d = tmp
			else:
				continue
		for attempt in 12:
			var lx := ox + c.rng.randf_range(-(sw - w) * 0.5, (sw - w) * 0.5)
			var lz := c.rng.randf_range(-(sd - d) * 0.5, (sd - d) * 0.5)
			var lr := Rect2(lx - w * 0.5 - 0.02, lz - d * 0.5 - 0.02, w + 0.04, d + 0.04)
			var clash := false
			for u: Rect2 in host.used:
				if u.intersects(lr):
					clash = true
					break
			if clash:
				continue
			host.used.append(lr)
			var it := Item.new()
			it.obj = obj
			it.w = tam.x
			it.d = tam.y
			it.h = tam.z
			it.pos = _local_to_plan(host, Vector2(lx, lz))
			var jitter := 0.0
			if tam.x < 0.4 and not "eletronico" in _def(obj).get("tags", []):
				jitter = c.rng.randf_range(-18.0, 18.0)
			it.rot = fmod(host.rot + turn + jitter + 360.0, 360.0)
			it.y = host.y + sh
			o.items.append(it)
			return it
	return null


# ------------------------------------------------------------- parede (alto)

static func _place_wall_high(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary, over: Item) -> Item:
	if not _objs.has(obj):
		return null
	var tam := _tam(obj)
	var base := _bottom(obj)
	var host: Item = over
	if host == null and rule.has("sobre"):
		host = o.keys.get(String(rule["sobre"]), null)
		if host == null:
			return null
	var cands: Array = []
	for s in 4:
		if host != null and host.side != s:
			continue
		var on_side: Array = []
		for it: Item in o.items:
			if it.side == s and it.y < 0.01 and it.h > 0.05:
				on_side.append(it)
		var span := o.side_len(s)
		var lo := span.x + tam.x * 0.5 + 0.05
		var hi := span.y - tam.x * 0.5 - 0.05
		var t := lo
		while t <= hi + 0.001:
			var a := t - tam.x * 0.5
			var b := t + tam.x * 0.5
			var ok := not (_has_kind(o, s, a - 0.12, b + 0.12, K_DOOR) or _has_kind(o, s, a, b, K_WIN) or _has_kind(o, s, a, b, K_OPEN))
			if ok:
				for wu: Array in o.wall_used[s]:
					if b + 0.1 > float(wu[0]) and a - 0.1 < float(wu[1]):
						ok = false
						break
			var sc := c.rng.randf() * 0.5
			if ok:
				for it: Item in on_side:
					if b > it.t - it.w * 0.5 and a < it.t + it.w * 0.5:
						if it.h > base - 0.05:
							ok = false
							break
						if host == null:
							sc += 1.2 - absf(t - it.t) * 0.6
			if ok and host != null:
				sc += 4.0 - absf(t - host.t) * 2.0
			if ok:
				cands.append([sc, t, s])
			t += maxf(o.r, 0.2)
	if cands.is_empty():
		return null
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var best: Array = cands[0]
	var s2 := int(best[2])
	var t2 := float(best[1])
	var it := _wall_item(o, obj, tam, s2, t2, 0.0)
	it.pos -= dir_of(it.rot) * 0.005
	o.wall_used[s2].append([t2 - tam.x * 0.5, t2 + tam.x * 0.5, base])
	o.items.append(it)
	return it


# ------------------------------------------------------------- teto, janelas

static func _place_ceiling(c: InteriorGen.Ctx, o: Occ, obj: String) -> Item:
	var p := _room_center(o)
	for u: Vector2 in o.ceil_used:
		if u.distance_to(p) < 1.2:
			return null
	o.ceil_used.append(p)
	var it := Item.new()
	it.obj = obj
	it.pos = p
	it.rot = 0.0 if (o.x1 - o.x0) >= (o.z1 - o.z0) else 90.0
	var tam := _tam(obj)
	it.w = tam.x
	it.d = tam.y
	it.h = tam.z
	o.items.append(it)
	return it


static func _room_center(o: Occ) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for k in o.nz:
		for i in o.nx:
			if o.f[k * o.nx + i] != F_SOLID:
				sum += Vector2(o.x0 + (i + 0.5) * o.r, o.z0 + (k + 0.5) * o.r)
				n += 1
	return sum / maxf(1.0, float(n))


static func _ceiling_grid(c: InteriorGen.Ctx, o: Occ, obj: String, step: float) -> void:
	var lx := o.x1 - o.x0
	var lz := o.z1 - o.z0
	var nxs := maxi(1, int(round(lx / step)))
	var nzs := maxi(1, int(round(lz / step)))
	var tam := _tam(obj)
	for a in nxs:
		for b in nzs:
			var p := Vector2(o.x0 + lx * (a + 0.5) / nxs, o.z0 + lz * (b + 0.5) / nzs)
			if o.at(o.ix(p.x), o.iz(p.y)) == F_SOLID:
				continue
			var it := Item.new()
			it.obj = obj
			it.pos = p
			it.rot = 0.0 if lx >= lz else 90.0
			it.w = tam.x
			it.d = tam.y
			it.h = tam.z
			o.items.append(it)
			o.ceil_used.append(p)


static func _windows_dress(c: InteriorGen.Ctx, o: Occ, obj: String) -> void:
	var tam := _tam(obj)
	for wd: Dictionary in o.windows:
		if int(wd["code"]) == InteriorGen.C_VIT or (int(wd["code"]) == InteriorGen.C_BASC and obj == "cortina"):
			continue
		var s := int(wd["side"])
		var t := float(wd["t"])
		var blocked := false
		for it: Item in o.items:
			if it.side == s and it.y < 0.01 and it.h > 1.0 and absf(it.t - t) < (it.w + tam.x) * 0.5:
				blocked = true
		if blocked:
			continue
		var it := _wall_item(o, obj, tam, s, t, 0.0)
		o.items.append(it)


# ------------------------------------------------------------- fileiras (gôndolas, bancos, baias)

static func _rows(c: InteriorGen.Ctx, o: Occ, obj: String, rule: Dictionary) -> void:
	## Fileiras deixam corredor entre si: monta tudo de uma vez e confere o caminho só no fim
	## (sala de aula com 40 carteiras levava segundos conferindo carteira por carteira). Se o
	## caminho fechar, divide só o lote que falhou até retirar o obstáculo.
	var backup := o.f.duplicate()
	var n0 := o.items.size()
	var placed := _rows_pass(o, obj, rule)
	if placed > 0 and not _connected(o, o.items.back()):
		var trial := o.items.slice(n0)
		o.f = backup
		o.items.resize(n0)
		o.dirty = true
		_retry_rows(o, trial, 0, placed)


static func _retry_rows(o: Occ, items: Array, start: int, end: int) -> void:
	## As posições foram testadas juntas e não se sobrepõem. Reaproveitar
	## subconjuntos evita recalcular a grade do supermercado a cada gôndola.
	if start >= end:
		return
	var backup := o.f.duplicate()
	var n0 := o.items.size()
	for i in range(start, end):
		_commit(o, items[i], false, false)
	if _connected(o, items[end - 1]):
		return
	o.f = backup
	o.items.resize(n0)
	o.dirty = true
	if end - start > 1:
		var mid := (start + end) / 2
		_retry_rows(o, items, start, mid)
		_retry_rows(o, items, mid, end)


static func _rows_pass(o: Occ, obj: String, rule: Dictionary) -> int:
	var tam := _tam(obj)
	var maxn := int(rule.get("max", 12))
	var aisle := float(rule.get("corredor", 1.2))
	var across := String(rule.get("eixo", "frente")) == "atravessado"
	var central := bool(rule.get("central", false))
	var door: Dictionary = o.doors[0] if not o.doors.is_empty() else {"p": Vector2((o.x0 + o.x1) * 0.5, o.z1), "n": Vector2(0, -1), "side": SS, "t": (o.x0 + o.x1) * 0.5}
	var n: Vector2 = door["n"]
	var u_axis := Vector2(absf(n.y), absf(n.x))       # perpendicular à entrada
	# limites em (u, v): v = distância da parede da porta para dentro
	var wall_p: Vector2 = door["p"] + n * (T * 0.5)
	var box_min := Vector2(o.x0, o.z0)
	var box_max := Vector2(o.x1, o.z1)
	var u_min := box_min.dot(u_axis)
	var u_max := box_max.dot(u_axis)
	var v_len := (box_max - box_min).dot(Vector2(absf(n.x), absf(n.y)))
	var v_start := 1.05 + (1.4 if not across else 0.9)
	var v_end := v_len - (1.0 if not across else 0.6)
	var face_rot := rot_of(n) if String(rule.get("olha", "fundo")) == "fundo" else rot_of(-n)
	var it_rot := rot_of(u_axis) if not across else face_rot
	# extensão ao longo de u e de v conforme o giro
	var ext_u := tam.y if not across else tam.x
	var ext_v := tam.x if not across else tam.y
	var door_u: float = (door["p"] as Vector2).dot(u_axis)
	var placed := 0
	# "quebra": a cada tantas peças a fileira abre uma passagem (corredor transversal de mercado);
	# "dupla": fileiras de costas uma para a outra, aos pares (gôndola dupla, porta-palete)
	var brk := int(rule.get("quebra", 0))
	var pairs := bool(rule.get("dupla", false))
	var cols_done := 0
	if not across:
		var u := u_min + 0.2 + (aisle if pairs else 0.0)
		while u + ext_u <= u_max - 0.2 and placed < maxn:
			var col := 0
			var v := v_start
			var run := 0
			while v + ext_v <= v_end and placed < maxn:
				var cu := u + ext_u * 0.5
				var cv := v + ext_v * 0.5
				var p := _uv_to_plan(wall_p, n, u_axis, cu, cv)
				var it := _row_item(obj, tam, p, it_rot + 180.0 if pairs and cols_done % 2 == 0 else it_rot)
				if _fits_direct(o, it, tam) and _commit(o, it, false, false):
					placed += 1
					col += 1
					run += 1
					v += ext_v + 0.02
					if brk > 0 and run >= brk:
						run = 0
						v += aisle
				else:
					run = 0
					v += o.r * 2.0
			if col > 0:
				cols_done += 1
				u += ext_u + (0.02 if pairs and cols_done % 2 == 1 else aisle)
			else:
				u += o.r * 2.0
	else:
		var v := v_start
		while v + ext_v <= v_end and placed < maxn:
			var row := 0
			var u := u_min + 0.2
			while u + ext_u <= u_max - 0.2 and placed < maxn:
				if central and u + ext_u > door_u - 0.65 and u < door_u + 0.65:
					u = door_u + 0.65
					continue
				var p := _uv_to_plan(wall_p, n, u_axis, u + ext_u * 0.5, v + ext_v * 0.5)
				var it := _row_item(obj, tam, p, it_rot)
				if _fits_direct(o, it, tam) and _commit(o, it, false, false):
					placed += 1
					row += 1
					u += ext_u + 0.08
				else:
					u += o.r * 2.0
			v += (ext_v + aisle) if row > 0 else o.r * 2.0
	return placed


static func _uv_to_plan(wall_p: Vector2, n: Vector2, u_axis: Vector2, u: float, v: float) -> Vector2:
	## u é absoluto (projeção no eixo u); v é medido da parede da porta para dentro.
	var p := wall_p + n * v
	return p - u_axis * p.dot(u_axis) + u_axis * u


static func _row_item(obj: String, tam: Vector3, p: Vector2, rot: float) -> Item:
	var it := Item.new()
	it.obj = obj
	it.w = tam.x
	it.d = tam.y
	it.h = tam.z
	it.pos = p
	it.rot = rot
	return it


# =================================================================== camas

static func _beds(c: InteriorGen.Ctx, o: Occ, hp: HouseholdPlan, sleepers: Array, bed: String) -> void:
	## Uma cama por pessoa (casal divide a de casal): é daqui que a simulação conta os moradores.
	var adults: Array = []
	var babies: Array = []
	var kids: Array = []
	for m in sleepers:
		var age := int(hp.members[int(m)]["idade"])
		if age < 2:
			babies.append(int(m))
		elif age < 18:
			kids.append(int(m))
		else:
			adults.append(int(m))
	var poor := _ci(c) >= 3
	match bed:
		"casal":
			var couple := adults.slice(0, 2)
			if couple.size() < 2 and adults.is_empty() and not kids.is_empty():
				couple = [kids.pop_front()]
			if not couple.is_empty():
				var it := _bed_one(c, o, BED_DOUBLE, "m%d" % int(couple[0]), true)
				if it != null and couple.size() > 1:
					it.dono += ",m%d" % int(couple[1])
			for a in adults.slice(2):
				_bed_one(c, o, BED_SINGLE, "m%d" % int(a), false)
		"kitnet":
			if adults.size() >= 2 and hp.kind in ["casal", "casal_filhos", "idosos", "tres_geracoes"]:
				var it := _bed_one(c, o, BED_DOUBLE, "m%d" % int(adults[0]), true)
				if it != null:
					it.dono += ",m%d" % int(adults[1])
				for a in adults.slice(2):
					_bed_one(c, o, ["colchao_chao"] if poor else BED_SINGLE, "m%d" % int(a), false)
			else:
				for a in adults:
					_bed_one(c, o, BED_SINGLE, "m%d" % int(a), false)
		"beliche", "beliche+1":
			pass
		_:
			for a in adults:
				_bed_one(c, o, BED_SINGLE, "m%d" % int(a), false)
	# crianças: pares no beliche, o resto em cama de solteiro
	var rest := kids.duplicate()
	if bed.begins_with("beliche") or (rest.size() >= 2 and (poor or o.rm.area() < 9)):
		while rest.size() >= 2:
			var a := int(rest.pop_front())
			var b := int(rest.pop_front())
			var it := _bed_one(c, o, ["beliche"], "m%d,m%d" % [a, b], false)
			if it == null:
				_bed_one(c, o, BED_SINGLE, "m%d" % a, false)
				_bed_one(c, o, BED_SINGLE, "m%d" % b, false)
	for k in rest:
		_bed_one(c, o, BED_SINGLE, "m%d" % int(k), false)
	if bed == "beliche" or bed == "beliche+1":
		for a in adults:
			_bed_one(c, o, BED_SINGLE, "m%d" % int(a), false)
	for b in babies:
		_bed_one(c, o, ["berco"], "m%d" % int(b), false)


static func _bed_one(c: InteriorGen.Ctx, o: Occ, kinds: Array, dono: String, double: bool, report := true) -> Item:
	## Tenta a cama que a classe pede; se não couber, uma menor; no fim, colchão no chão.
	var first := _choose(c, o, kinds)
	var order: Array = [first]
	var smaller: Array = kinds.duplicate()
	smaller.sort_custom(func(a: String, b: String) -> bool: return _tam(a).x * _tam(a).y < _tam(b).x * _tam(b).y)
	for k in smaller:
		if not k in order and _objs.has(String(k)):
			order.append(k)
	if not double and not "colchao_chao" in order:
		order.append("colchao_chao")
	for obj: String in order:
		if obj == "":
			continue
		var it := _place_bed(c, o, obj, double)
		if it != null:
			it.dono = dono
			if obj.begins_with("cama") or obj == "beliche":
				_nightstands(c, o, it, double)
			return it
	# último recurso: colchão sem folga (ainda dentro do cômodo)
	var tam := _tam("colchao_chao")
	for s in 4:
		var span := o.side_len(s)
		var t := span.x + tam.x * 0.5
		while t <= span.y - tam.x * 0.5:
			var it := _wall_item(o, "colchao_chao", tam, s, t, 0.0)
			if _fits(o, it, tam, s, t) and _commit(o, it):
				it.dono = dono
				return it
			t += 0.2
	if report:
		for dn in dono.split(","):
			o.missing.append(dn)
	return null


static func _place_bed(c: InteriorGen.Ctx, o: Occ, obj: String, double: bool) -> Item:
	var tam := _tam(obj)
	var cands: Array = []
	var diag := Vector2(o.x1 - o.x0, o.z1 - o.z0).length()
	for s in 4:
		var span := o.side_len(s)
		var lo := span.x + tam.x * 0.5
		var hi := span.y - tam.x * 0.5
		var t := lo
		while t <= hi + 0.001:
			for mode in (["meio", "esq", "dir"] if double else ["esq", "dir", "meio"]):
				var it := _wall_item(o, obj, tam, s, t, 0.0)
				var side_c := 0.55
				var foot := Rect2(-tam.x * 0.5, tam.y * 0.5, tam.x, 0.4)
				var L := Rect2(-tam.x * 0.5 - side_c, -tam.y * 0.5 + 0.35, side_c, tam.y - 0.35)
				var R := Rect2(tam.x * 0.5, -tam.y * 0.5 + 0.35, side_c, tam.y - 0.35)
				match mode:
					"meio":
						it.clear = [_local_rect(it.pos, it.rot, L), _local_rect(it.pos, it.rot, R), _local_rect(it.pos, it.rot, foot)] if double else [_local_rect(it.pos, it.rot, R), _local_rect(it.pos, it.rot, L)]
					"esq":
						it.clear = [_local_rect(it.pos, it.rot, R)]
					"dir":
						it.clear = [_local_rect(it.pos, it.rot, L)]
				if not _fits(o, it, tam, s, t):
					continue
				var sc := c.rng.randf() * 0.5 + _door_dist(o, it.pos) / maxf(1.0, diag) * 2.0
				if _has_kind(o, s, t - tam.x * 0.5, t + tam.x * 0.5, K_WIN):
					sc -= 1.5
				if double:
					sc -= absf(t - (span.x + span.y) * 0.5) * 0.4
					if mode != "meio":
						sc -= 2.5     # encostada de lado só quando o quarto é apertado
				elif mode != "meio":
					sc += 0.6
				cands.append([sc, it])
			t += maxf(o.r, 0.2)
	return _commit_best(o, cands)


static func _nightstands(c: InteriorGen.Ctx, o: Occ, bed: Item, double: bool) -> void:
	var cands := ["criado_mudo"]
	var obj := _choose(c, o, cands)
	if obj == "" or bed.side < 0:
		return
	var tam := _tam(obj)
	var sides := [-1.0, 1.0]
	_shuffle(c, sides)
	var placed := 0
	for sg: float in sides:
		if placed >= (2 if double else 1):
			break
		var t := bed.t + sg * (bed.w * 0.5 + tam.x * 0.5 + 0.03)
		var it := _wall_item(o, obj, tam, bed.side, t, 0.0)
		if _fits(o, it, tam, bed.side, t) and _commit(o, it):
			placed += 1
			if c.rng.randf() < 0.55:
				_on_host(c, o, it, "abajur")


static func _on_host(c: InteriorGen.Ctx, o: Occ, host: Item, obj: String) -> void:
	if not _objs.has(obj):
		return
	var k := "_host_%d" % o.items.size()
	o.keys[k] = host
	_place_on(c, o, obj, {"sobre": k})
	o.keys.erase(k)


# =================================================================== saída

static func _emit(c: InteriorGen.Ctx, o: Occ) -> void:
	for it: Item in o.items:
		var e := {"obj": it.obj, "andar": o.fi, "at": [snappedf(it.pos.x, 0.001), snappedf(it.pos.y, 0.001)], "rot": snappedf(fmod(it.rot + 360.0, 360.0), 0.1), "var": _variant(c, o, it.obj)}
		e["unidade"] = o.rm.unit
		if it.y > 0.001:
			e["y"] = snappedf(it.y, 0.001)
		if it.dono != "":
			e["dono"] = it.dono
		c.extras.append(e)


static func _shuffle(c: InteriorGen.Ctx, arr: Array) -> void:
	## Embaralha com a semente do prédio (Array.shuffle usa o sorteio global e o mesmo prédio
	## sairia diferente a cada vez).
	for i in range(arr.size() - 1, 0, -1):
		var j := c.rng.randi() % (i + 1)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
