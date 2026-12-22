class_name InteriorGen
extends RefCounted
## Gerador de interiores (cap. 14.7 e 45). Recebe a forma real do prédio (largura, fundo, andares,
## janelas da fachada) e uma semente, e devolve uma planta no mesmo formato de data/buildings/*.json,
## que o BuildingBuilder levanta como qualquer prédio feito à mão. Como paredes de fora e de dentro
## saem da mesma planta, o prédio nunca é "maior por dentro" e toda janela dá num cômodo.
##
## Ordem (as sete camadas do cap. 45.1): prédio e época -> planta original pela família que mora
## -> reformas -> instalações -> mobília -> vida -> estado. Cada unidade tem a sua família
## (HouseholdPlan), e a planta sai dela: um quarto por grupo de cama, banheiro, cozinha, serviço.
##
## Nada de interior repetido: a semente é única por prédio e cada apartamento usa a sua; a
## estrutura (pilares, hall, escada, prumada) se repete andar a andar, a vida não.

const VERSION := 5               # mude quando o algoritmo mudar: invalida as plantas guardadas
const CACHE_DIR := "user://cache/interiores"
const RC_BASE := 0x4E00          # caracteres dos cômodos na planta em texto (fora do ASCII reservado)

enum { C_VOID, C_ROOM, C_WALL, C_DOOR, C_MAIN, C_WIN, C_BASC, C_VIT, C_MURO, C_GATE, C_HOLE, C_GRADE }
const CODE_CH := [" ", "?", "#", "D", "P", "W", "B", "V", "M", "G", "^", "X"]

# lados da grade (frente da rua = S = +z, última linha)
enum { S, N, E, W }

const PUBLIC := ["sala", "hall", "corredor", "recepcao", "loja", "salao", "nave", "open_space", "galpao", "academia"]
const SLEEP := ["quarto_casal", "quarto", "quarto_crianca", "quarto_idoso", "dependencia"]
const WET := ["banheiro", "lavabo", "cozinha", "lavanderia", "copa", "banheiro_publico", "cozinha_industrial"]


class Grid:
	var w := 0
	var d := 0
	var code := PackedInt32Array()
	var room := PackedInt32Array()

	func _init(w_: int, d_: int) -> void:
		w = w_
		d = d_
		code.resize(w * d)
		room.resize(w * d)
		room.fill(-1)

	func ok(x: int, z: int) -> bool:
		return x >= 0 and z >= 0 and x < w and z < d

	func at(x: int, z: int) -> int:
		return code[z * w + x] if ok(x, z) else C_VOID

	func rid(x: int, z: int) -> int:
		return room[z * w + x] if ok(x, z) else -1

	func put(x: int, z: int, c: int, r := -1) -> void:
		if ok(x, z):
			code[z * w + x] = c
			room[z * w + x] = r

	func wallish(x: int, z: int) -> bool:
		var c := at(x, z)
		return c == C_WALL or c == C_DOOR or c == C_MAIN or c == C_WIN or c == C_BASC or c == C_VIT or c == C_MURO or c == C_GATE or c == C_GRADE

	func fill_room(r: Rect2i, rid_: int) -> void:
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				put(x, z, C_ROOM, rid_)

	func ring(r: Rect2i, c := C_WALL) -> void:
		## Parede em volta do retângulo interno r (sem apagar aberturas que já existam).
		for x in range(r.position.x - 1, r.end.x + 1):
			for z in [r.position.y - 1, r.end.y]:
				if at(x, z) == C_VOID or at(x, z) == C_ROOM:
					put(x, z, c)
		for z in range(r.position.y, r.end.y):
			for x in [r.position.x - 1, r.end.x]:
				if at(x, z) == C_VOID or at(x, z) == C_ROOM:
					put(x, z, c)


class Room:
	var id := 0
	var tipo := ""
	var unit := ""
	var fi := 0
	var rect := Rect2i()          # células internas
	var ext := false
	var sleepers: Array = []      # índices dos moradores da unidade
	var bed := ""
	var finish := {}
	var shop := ""                # tipo de comércio (loja)
	var parent := -1              # cômodo por onde se entra
	var extra := {}

	func area() -> int:
		return rect.size.x * rect.size.y


class Ctx:
	var spec: Dictionary
	var rng := RandomNumberGenerator.new()
	var w := 0
	var d := 0
	var nfl := 1
	var grids: Array = []
	var rooms: Array = []
	var cls := "C"
	var era := "anos_90"
	var year := 1995
	var climate := "quente"
	var region := "litoral"
	var stairs: Array = []
	var units: Dictionary = {}    # unit -> {plano: HouseholdPlan, cond: Dictionary, reformas: Array}
	var forced: Dictionary = {}   # "fi:lado" -> {índice ao longo da face: true}
	var forced_door := -1
	var jobs: Array = []
	var extras: Array = []
	var kind := "residencia"
	var name := ""
	var tags: Array = []
	var hours: Array = []
	var days: Array = []
	var player_unit := ""
	var cond_extra: Dictionary = {}   # condições do prédio para as regras de mobília (predio, rede, porte)
	var vehicles: Array = []          # viaturas paradas na frente (bombeiros, batalhão)
	var extras_meta: Dictionary = {}  # dados de serviço (diária do hotel...)
	var looks: Dictionary = {}        # unidade -> {estilo, vars: {objeto: variação}} (mobília com a cara da família)

	func grid(fi: int) -> Grid:
		return grids[fi]

	func add_room(tipo: String, unit: String, fi: int, r: Rect2i, ext := false) -> Room:
		var rm := Room.new()
		rm.id = rooms.size()
		rm.tipo = tipo
		rm.unit = unit
		rm.fi = fi
		rm.rect = r
		rm.ext = ext
		rooms.append(rm)
		(grids[fi] as Grid).fill_room(r, rm.id)
		return rm


## Moldura canônica de uma região: u corre ao longo do lado da entrada, v vai da entrada para o
## fundo. Assim um único algoritmo serve para unidades com porta em qualquer lado.
class Frame:
	var r := Rect2i()
	var side := S
	var U := 0
	var V := 0

	func _init(r_: Rect2i, side_: int) -> void:
		r = r_
		side = side_
		U = r.size.x if side == S or side == N else r.size.y
		V = r.size.y if side == S or side == N else r.size.x

	func cell(u: int, v: int) -> Vector2i:
		match side:
			S:
				return Vector2i(r.position.x + u, r.end.y - 1 - v)
			N:
				return Vector2i(r.end.x - 1 - u, r.position.y + v)
			E:
				return Vector2i(r.end.x - 1 - v, r.end.y - 1 - u)
			_:
				return Vector2i(r.position.x + v, r.position.y + u)

	func rect(u0: int, v0: int, du: int, dv: int) -> Rect2i:
		var a := cell(u0, v0)
		var b := cell(u0 + du - 1, v0 + dv - 1)
		return Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1)

	func grid_side(cs: String) -> int:
		## Lado da grade que corresponde ao lado canônico ("frente", "fundo", "esq", "dir").
		var t := {S: {"frente": S, "fundo": N, "esq": W, "dir": E}, N: {"frente": N, "fundo": S, "esq": E, "dir": W},
			E: {"frente": E, "fundo": W, "esq": S, "dir": N}, W: {"frente": W, "fundo": E, "esq": N, "dir": S}}
		return t[side][cs]


# =================================================================== cache em disco

static var _data_tag := ""


static func _cache_path(spec: Dictionary) -> String:
	if _data_tag == "":
		# muda se qualquer dado ou código do gerador mudar
		var parts := PackedStringArray([str(VERSION)])
		for dir in ["res://data/interiors", "res://data/objects", "res://data/world/cidades", "res://scripts/world/costa_verde/cities"]:
			var da := DirAccess.open(dir)
			if da:
				var files := da.get_files()
				files.sort()
				for f in files:
					if not f.ends_with(".uid") and FileAccess.file_exists(dir + "/" + f):
						parts.append(FileAccess.get_md5(dir + "/" + f))
		for f in ["interior_gen.gd", "furnisher.gd", "household_plan.gd", "civic_gen.gd"]:
			var source: String = "res://scripts/world/interior/" + f
			if FileAccess.file_exists(source):
				parts.append(FileAccess.get_md5(source))
		parts.append(FileAccess.get_md5("res://data/objects.json"))
		_data_tag = "-".join(parts).md5_text().substr(0, 12)
	var key := (JSON.stringify(spec, "", true) + _data_tag).md5_text()
	return "%s/%s.json" % [CACHE_DIR, key]


static func cached(spec: Dictionary) -> Dictionary:
	var path := _cache_path(spec)
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func store(spec: Dictionary, def: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var f := FileAccess.open(_cache_path(spec), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(def))


# =================================================================== entrada

static func generate(spec: Dictionary) -> Dictionary:
	if Furnisher._ints.is_empty():
		Furnisher.prepare()
	var c := Ctx.new()
	c.spec = spec
	c.rng.seed = int(spec.get("semente", 1))
	c.w = maxi(4, int(spec.get("w", 10)))
	c.d = maxi(4, int(spec.get("d", 10)))
	c.nfl = maxi(1, int(spec.get("andares", 1)))
	c.cls = String(spec.get("classe", "C"))
	c.climate = String(spec.get("clima", "quente"))
	c.region = String(spec.get("regiao", "litoral"))
	c.name = String(spec.get("nome", ""))
	c.player_unit = String(spec.get("unidade_jogador", ""))
	_pick_era(c)
	for fi in c.nfl:
		c.grids.append(Grid.new(c.w, c.d))
	var forced: Dictionary = spec.get("janelas", {})
	for k in forced:
		var m := {}
		for i in forced[k]:
			m[int(i)] = true
		c.forced[k] = m
	c.forced_door = int(spec.get("porta", -1))
	var uso := String(spec.get("uso", "casa"))
	if uso == "apartamentos" and String(spec.get("padrao", "")) in ["kitnets", "alto"]:
		uso = "kitnets" if String(spec["padrao"]) == "kitnets" else "apartamentos_alto"
	if CivicGen.handles(uso):
		CivicGen.build(c, uso)
		_check_front(c)
		_finishes(c)
		CivicGen.finishes(c)
		Furnisher.furnish(c)
		return _to_def(c)
	match uso:
		"casa", "sobrado", "chale", "sitio", "mansao":
			_house(c, uso)
		"barraco", "palafita":
			_shack(c, uso)
		"apartamentos":
			_apartments(c)
		"loja", "academia":
			_shop_building(c)
		"escritorio":
			_offices(c)
		"redacao":
			_offices(c)
			c.tags.append(uso)
			c.cond_extra.merge({"predio": uso, "rede": "particular"}, true)
			c.hours = [6, 24]
			c.days = []
		"galpao":
			_warehouse(c)
		"igreja":
			_church(c)
		_:
			_house(c, "casa")
	_check_front(c)
	_finishes(c)
	Furnisher.furnish(c)
	return _to_def(c)


## Uma divisória ou o núcleo da escada pode terminar no eixo escolhido
## para a fachada. Desloca o vão até uma célula interna antes de mobiliar,
## para que a reserva de circulação acompanhe a porta real.
static func _check_front(c: Ctx) -> void:
	var g: Grid = c.grids[0]
	var z := c.d - 1
	for x in g.w:
		if g.at(x, z) != C_MAIN or g.at(x, z - 1) == C_ROOM:
			continue
		var best := -1
		var score := INF
		for i in range(1, g.w - 1):
			if g.at(i, z - 1) != C_ROOM or g.at(i, z) not in [C_WALL, C_WIN, C_VIT, C_BASC]:
				continue
			var room: Room = c.rooms[g.rid(i, z - 1)]
			var d := float(absi(i - x))
			if room.tipo not in PUBLIC and room.tipo not in ["entrada", "circulacao"]:
				d += g.w
			if g.at(i, z - 2) != C_ROOM:
				d += 2.0
			if d < score:
				score = d
				best = i
		if best >= 0:
			g.put(x, z, C_WALL)
			g.put(best, z, C_MAIN)


static func _pick_era(c: Ctx) -> void:
	var eras: Dictionary = Furnisher._ints.get("acabamentos", {}).get("epocas", {})
	var e := String(c.spec.get("epoca", ""))
	if e == "" or not eras.has(e):
		var pool := ["anos_50_70", "anos_70", "anos_90", "anos_2000", "recente"]
		match c.cls:
			"A":
				pool = ["anos_2000", "recente", "recente", "anos_70"]
			"B":
				pool = ["anos_70", "anos_90", "anos_2000", "recente"]
			"D":
				pool = ["conjunto", "anos_90", "autoconstrucao", "anos_70"]
			"E":
				pool = ["autoconstrucao", "autoconstrucao", "conjunto"]
		e = pool[c.rng.randi() % pool.size()]
	c.era = e
	var yrs: Array = eras.get(e, {}).get("anos", [1990, 2000])
	c.year = c.rng.randi_range(int(yrs[0]), int(yrs[1]))


# =================================================================== utilidades

static func _rd(c: Ctx, tipo: String) -> Dictionary:
	return Furnisher._ints.get("comodos", {}).get(tipo, {})


static func _cls_i(cls: String) -> int:
	return clampi("ABCDE".find(cls), 0, 4)


static func _target_area(c: Ctx, tipo: String) -> float:
	var a: Array = _rd(c, tipo).get("area", [8, 8, 8, 8, 8])
	return float(a[_cls_i(c.cls)]) if a.size() == 5 else 8.0


static func _forced_has(c: Ctx, fi: int, side: int, idx: int) -> bool:
	var k := "%d:%d" % [fi, side]
	if not c.forced.has(k):
		return false
	return (c.forced[k] as Dictionary).has(idx)


static func _facade_index(c: Ctx, side: int, cell: Vector2i) -> int:
	## Posição da célula ao longo da face (0 = começo da face, no sentido do shader da fachada).
	match side:
		S:
			return c.w - 1 - cell.x
		N:
			return cell.x
		E:
			return cell.y
		_:
			return c.d - 1 - cell.y


static func _bad_split(c: Ctx, fi: int, sides: Array, idx: int) -> bool:
	## Uma parede interna que encosta numa fachada não pode cair onde a fachada tem janela.
	for sd: int in sides:
		var cell := Vector2i.ZERO
		match sd:
			S:
				cell = Vector2i(idx, c.d - 1)
			N:
				cell = Vector2i(idx, 0)
			E:
				cell = Vector2i(c.w - 1, idx)
			W:
				cell = Vector2i(0, idx)
		if _forced_has(c, fi, sd, _facade_index(c, sd, cell)):
			return true
	return false


static func _alloc(total: int, wants: Array, mins: Array) -> Array:
	## Divide `total` células entre n itens (com n-1 paredes no meio) proporcional a `wants`,
	## respeitando os mínimos. Devolve [] se não couber.
	var n := wants.size()
	if n == 0:
		return []
	var avail := total - (n - 1)
	var need := 0
	for m in mins:
		need += int(m)
	if avail < need:
		return []
	var sw := 0.0
	for x in wants:
		sw += maxf(0.1, float(x))
	var out: Array = []
	var used := 0
	for i in n:
		var v := maxi(int(mins[i]), int(round(avail * maxf(0.1, float(wants[i])) / sw)))
		out.append(v)
		used += v
	# acerta o arredondamento tirando ou pondo no maior
	var guard := 0
	while used != avail and guard < 200:
		guard += 1
		var best := -1
		for i in n:
			if used > avail:
				if out[i] > mins[i] and (best < 0 or out[i] > out[best]):
					best = i
			else:
				if best < 0 or out[i] < out[best] or (out[i] == out[best] and float(wants[i]) > float(wants[best])):
					best = i
		if best < 0:
			return []
		out[best] += 1 if used < avail else -1
		used += 1 if used < avail else -1
	return out if used == avail else []


static func _nudge_splits(c: Ctx, fi: int, fr: Frame, sizes: Array, mins: Array, along_u: bool, fixed_v: int) -> Array:
	## Empurra as paredes entre itens (de uma faixa) para longe das janelas da fachada.
	if c.forced.is_empty():
		return sizes
	var s := sizes.duplicate()
	var pos := 0
	for i in s.size() - 1:
		pos += int(s[i])
		# a parede fica na coordenada canônica `pos` (u ou v)
		var tries := [0, 1, -1, 2, -2]
		for t: int in tries:
			var p := pos + t
			var a := int(s[i]) + t
			var b := int(s[i + 1]) - t
			if a < int(mins[i]) or b < int(mins[i + 1]):
				continue
			var cell := fr.cell(p, fixed_v) if along_u else fr.cell(fixed_v, p)
			var sides: Array = []
			if along_u:
				sides = [fr.grid_side("frente"), fr.grid_side("fundo")]
				var idx := cell.x if (fr.side == S or fr.side == N) else cell.y
				if not _bad_split(c, fi, sides, idx):
					s[i] = a
					s[i + 1] = b
					pos += t
					break
			else:
				sides = [fr.grid_side("esq"), fr.grid_side("dir")]
				var idx := cell.y if (fr.side == S or fr.side == N) else cell.x
				if not _bad_split(c, fi, sides, idx):
					s[i] = a
					s[i + 1] = b
					pos += t
					break
		pos += 1
	return s


# =================================================================== unidade residencial

static func _unit_program(c: Ctx, hp: HouseholdPlan, area: int, opts: Dictionary) -> Dictionary:
	## Cômodos que a família precisa, cortados até caber na área.
	var groups := hp.sleep_groups()
	var ci := _cls_i(c.cls)
	var prog := {"social": ["sala"], "cozinha": true, "banheiros": 1, "quartos": [], "lavanderia": ci <= 3 and not opts.get("quintal", false),
		"escritorio": ci <= 1 and c.rng.randf() < 0.55, "jantar": ci == 0 and c.rng.randf() < 0.6, "lavabo": ci == 0 and c.rng.randf() < 0.5,
		"dependencia": c.era == "anos_70" and ci <= 2 and c.rng.randf() < 0.7, "americana": false}
	for g: Dictionary in groups:
		prog["quartos"].append(g)
	if ci <= 1 and prog["quartos"].size() >= 2:
		prog["banheiros"] = 2
	# bebê dorme com os pais quando falta espaço ou dinheiro
	var budget := float(area)
	var est := _program_area(c, prog)
	var guard := 0
	while est > budget * 1.02 and guard < 12:
		guard += 1
		if prog["jantar"]:
			prog["jantar"] = false
		elif prog["lavabo"]:
			prog["lavabo"] = false
		elif prog["escritorio"]:
			prog["escritorio"] = false
		elif prog["dependencia"]:
			prog["dependencia"] = false
		elif int(prog["banheiros"]) > 1:
			prog["banheiros"] = 1
		elif _merge_sleep(prog):
			pass
		elif prog["lavanderia"]:
			prog["lavanderia"] = false
		elif not prog["americana"]:
			prog["americana"] = true
		else:
			break
		est = _program_area(c, prog)
	return prog


static func _program_area(c: Ctx, prog: Dictionary) -> float:
	var a := _target_area(c, "sala") + _target_area(c, "banheiro") * int(prog["banheiros"]) + _target_area(c, "corredor")
	if prog["cozinha"]:
		a += _target_area(c, "cozinha") * (0.7 if prog["americana"] else 1.0)
	for g: Dictionary in prog["quartos"]:
		a += _target_area(c, String(g["tipo"])) * (0.8 if String(g.get("cama", "")) == "berco" else 1.0)
	for k in ["lavanderia", "escritorio", "dependencia", "lavabo"]:
		if prog[k]:
			a += _target_area(c, k)
	if prog["jantar"]:
		a += _target_area(c, "sala_jantar")
	return a * 1.12   # paredes


static func _merge_sleep(prog: Dictionary) -> bool:
	## Junta dois grupos de cama num quarto só (irmãos dividindo, bebê com os pais).
	var q: Array = prog["quartos"]
	for i in q.size():
		if q[i].get("pode_com_pais", false):
			for j in q.size():
				if String(q[j]["tipo"]) == "quarto_casal":
					q[j]["membros"] = q[j]["membros"] + q[i]["membros"]
					q[j]["berco"] = true
					q.remove_at(i)
					return true
	for i in q.size():
		for j in range(i + 1, q.size()):
			var a: Dictionary = q[i]
			var b: Dictionary = q[j]
			if String(a["tipo"]) in ["quarto_crianca", "quarto"] and String(b["tipo"]) in ["quarto_crianca", "quarto"] and a["membros"].size() + b["membros"].size() <= 3:
				a["membros"] = a["membros"] + b["membros"]
				a["cama"] = "beliche" if a["membros"].size() == 2 else "beliche+1"
				q.remove_at(j)
				return true
	# último recurso: alguém dorme na sala (sofá-cama/colchão) — camas continuam = moradores
	if q.size() > 1:
		var last: Dictionary = q.pop_back()
		prog["dorme_na_sala"] = prog.get("dorme_na_sala", []) + last["membros"]
		return true
	return false


static func layout_unit(c: Ctx, fi: int, region: Rect2i, entry_side: int, entry_u: int, hp: HouseholdPlan, unit: String, opts := {}) -> Array:
	## Divide a região de uma moradia em cômodos. entry_side = lado da região onde fica a porta
	## de entrada (a célula da porta é marcada por quem chama); entry_u = posição dela ao longo
	## do lado (coordenada canônica u). Devolve os cômodos criados (o primeiro é o de entrada).
	var g: Grid = c.grids[fi]
	var fr := Frame.new(region, entry_side)
	var U := fr.U
	var V := fr.V
	var prog := _unit_program(c, hp, U * V, opts)
	var made: Array = []
	# kitnet: sala-quarto, cozinha num canto e banheiro
	if bool(opts.get("kitnet", false)) or U * V < 26 or U < 5 or V < 5:
		return _layout_kitnet(c, fi, fr, prog, hp, unit, entry_u)
	var back: Array = []      # [{tipo, area, grupo}]
	for gq: Dictionary in prog["quartos"]:
		back.append({"tipo": String(gq["tipo"]), "area": _target_area(c, String(gq["tipo"])), "grupo": gq})
	var wet: Array = []
	for k in int(prog["banheiros"]):
		wet.append({"tipo": "banheiro", "area": _target_area(c, "banheiro")})
	if prog["lavanderia"]:
		wet.append({"tipo": "lavanderia", "area": _target_area(c, "lavanderia")})
	if prog["dependencia"]:
		wet.append({"tipo": "dependencia", "area": _target_area(c, "dependencia")})
	if prog["escritorio"]:
		back.append({"tipo": "escritorio", "area": _target_area(c, "escritorio")})
	var kitchen := {"tipo": "cozinha", "area": _target_area(c, "cozinha")}
	# --- escolhe o arranjo
	var n_back := back.size() + wet.size() + 1
	var deep := V >= int(U * 1.25)
	var sala_a := _target_area(c, "sala") + (_target_area(c, "sala_jantar") if prog["jantar"] else 0.0)
	var front_items: Array = [{"tipo": "sala", "area": sala_a}]
	if prog["americana"] or n_back >= 5:
		front_items.append(kitchen)
		kitchen = {}
	var vs := clampi(int(round(sala_a / maxf(3.0, U * (0.6 if front_items.size() > 1 else 1.0)))), 3, maxi(3, V - 6))
	# arranjo com corredor longitudinal (lote fundo) ou transversal
	var back_rooms: Array = []
	if not kitchen.is_empty():
		back_rooms.append(kitchen)
	# molhados juntos (prumada): cozinha, lavanderia, banheiro lado a lado
	for wi in wet:
		back_rooms.append(wi)
	back_rooms.append_array(back)
	if c.rng.randf() < 0.5:
		back_rooms.reverse()
	var res: Array = []
	# apartamento raso e comprido (comum em prédio): corredor junto do hall, cômodos na fachada
	if V <= 8 and U >= 9 and back_rooms.size() >= 2:
		var rooms2: Array = back_rooms.duplicate()
		if front_items.size() > 1:
			rooms2.push_front(front_items[1])
		var guard := 0
		while res.is_empty() and guard < 6:
			guard += 1
			res = _front_corridor(c, fi, fr, sala_a, rooms2, unit, entry_u)
			if res.is_empty():
				_shrink(rooms2, prog)
	if not res.is_empty():
		pass
	elif back_rooms.size() <= 2 and V - vs - 1 >= 3:
		res = _bands(c, fi, fr, vs, front_items, back_rooms, false, unit, entry_u)
	elif deep and V - vs - 1 >= 6 and U >= 7:
		res = _side_corridor(c, fi, fr, vs, front_items, back_rooms, unit, entry_u)
	if res.is_empty() and V - vs - 3 >= 3:
		res = _bands(c, fi, fr, vs, front_items, back_rooms, true, unit, entry_u)
	if res.is_empty() and U >= 7 and V - vs - 1 >= 6:
		res = _side_corridor(c, fi, fr, vs, front_items, back_rooms, unit, entry_u)
	if res.is_empty():
		# não coube: aperta (some escritório, lavanderia, junta quartos) e tenta de novo, até kitnet
		var tries := 0
		while res.is_empty() and tries < 6:
			tries += 1
			_shrink(back_rooms, prog)
			if back_rooms.size() <= 3 and V - vs - 1 >= 3:
				res = _bands(c, fi, fr, vs, front_items, back_rooms, back_rooms.size() > 2, unit, entry_u)
			if res.is_empty() and V - vs - 3 >= 3:
				res = _bands(c, fi, fr, vs, front_items, back_rooms, true, unit, entry_u)
			if res.is_empty() and V - vs - 1 >= 6 and U >= 7:
				res = _side_corridor(c, fi, fr, vs, front_items, back_rooms, unit, entry_u)
		if res.is_empty():
			return _layout_kitnet(c, fi, fr, prog, hp, unit, entry_u)
	made = res
	for rm: Room in made:
		var gq: Dictionary = rm.extra.get("grupo", {})
		if not gq.is_empty():
			rm.sleepers = gq["membros"]
			rm.bed = String(gq["cama"])
			if gq.get("berco", false):
				rm.extra["berco"] = true
	var sala: Room = made[0]
	sala.extra["dorme_na_sala"] = prog.get("dorme_na_sala", [])
	if prog["jantar"]:
		sala.extra["com_jantar"] = true
	_connect(c, fi, made, sala)
	return made


static func _front_corridor(c: Ctx, fi: int, fr: Frame, sala_a: float, rooms: Array, unit: String, entry_u: int) -> Array:
	## Sala na entrada, de fora a fora; dos lados, um corredor de 1 m colado na parede da entrada
	## e os cômodos atrás dele, todos com janela para a fachada. Cozinha e banheiros de um lado
	## (prumada), quartos do outro, e se não couber divide como der.
	var U := fr.U
	var V := fr.V
	var g: Grid = c.grids[fi]
	var dv := V - 2
	if dv < 2:
		return []
	var ws := clampi(int(round(sala_a / float(V))), 3, maxi(3, U / 3))
	var su0 := clampi(entry_u - ws / 2, 0, U - ws)
	# lados: [0, su0-1) e [su0+ws+1, U)
	var spans := [[0, su0 - 1], [su0 + ws + 1, U]]
	var wet: Array = []
	var dry: Array = []
	for it: Dictionary in rooms:
		if String(it["tipo"]) in WET:
			wet.append(it)
		else:
			dry.append(it)
	# cada lado recebe uma lista; tenta molhados à esquerda/direita conforme o espaço
	var wa := int(spans[0][1]) - int(spans[0][0])
	var wb := int(spans[1][1]) - int(spans[1][0])
	var groups: Array = [[], []]
	var first := 0 if wa <= wb else 1
	groups[first] = wet.duplicate()
	groups[1 - first] = dry.duplicate()
	# equilibra: move do lado que não cabe para o outro
	for side in 2:
		var other := 1 - side
		while _cols_need(c, groups[side], dv) > maxi(0, int(spans[side][1]) - int(spans[side][0])) and not (groups[side] as Array).is_empty():
			groups[other].append((groups[side] as Array).pop_back())
	for side in 2:
		if _cols_need(c, groups[side], dv) > maxi(0, int(spans[side][1]) - int(spans[side][0])):
			return []
	# reserva: confere que nada foi marcado antes
	var sala := c.add_room("sala", unit, fi, fr.rect(su0, 0, ws, V))
	var made: Array = [sala]
	var rooms_made: Array = []
	for side in 2:
		var list: Array = groups[side]
		if list.is_empty():
			continue
		var a := int(spans[side][0])
		var b := int(spans[side][1])
		# parede entre a sala e o lado
		var wall_u := su0 - 1 if side == 0 else su0 + ws
		for v in V:
			var cl := fr.cell(wall_u, v)
			g.put(cl.x, cl.y, C_WALL)
		var wants: Array = []
		var mins: Array = []
		for it: Dictionary in list:
			wants.append(float(it["area"]) / dv)
			mins.append(maxi(_min_w(c, String(it["tipo"])), 2 if not String(it["tipo"]) in ["lavabo"] else 1))
		var sizes := _alloc(b - a, wants, mins)
		if sizes.is_empty():
			continue
		# a cozinha fica colada na sala (ordem: o que encosta na sala primeiro)
		if side == 0:
			list.reverse()
			sizes.reverse()
		var cor := c.add_room("corredor", unit, fi, fr.rect(a, 0, b - a, 1))
		made.append(cor)
		for u in range(a, b):
			var cl := fr.cell(u, 1)
			g.put(cl.x, cl.y, C_WALL)
		var u := a
		for i in list.size():
			var rm := _mk(c, fi, fr, list[i], unit, u, 2, int(sizes[i]), dv)
			rooms_made.append(rm)
			u += int(sizes[i])
			if i < list.size() - 1:
				for v in range(2, V):
					var cl := fr.cell(u, v)
					g.put(cl.x, cl.y, C_WALL)
				u += 1
		_door_between(c, fi, sala, cor)
		for rm: Room in rooms_made:
			if rm.unit == unit and rm.fi == fi and _shared_wall(c, fi, cor, rm).size() > 0 and not rm in made:
				_door_between(c, fi, cor, rm)
				made.append(rm)
				if rm.tipo == "cozinha" and _shared_wall(c, fi, sala, rm).size() > 0:
					_door_between(c, fi, sala, rm)
	return made


static func _cols_need(c: Ctx, list: Array, dv: int) -> int:
	var n := 0
	for it: Dictionary in list:
		n += maxi(maxi(_min_w(c, String(it["tipo"])), 2), int(round(float(it["area"]) / dv * 0.75)))
	return n + maxi(0, list.size() - 1)


static func _shrink(items: Array, prog: Dictionary) -> void:
	for k in ["escritorio", "dependencia", "lavanderia"]:
		for i in items.size():
			if String(items[i]["tipo"]) == k:
				items.remove_at(i)
				prog[k] = false
				return
	var nb := 0
	for it in items:
		if String(it["tipo"]) == "banheiro":
			nb += 1
	if nb > 1:
		for i in items.size():
			if String(items[i]["tipo"]) == "banheiro":
				items.remove_at(i)
				return
	# junta quartos de crianças
	var kids: Array = []
	for i in items.size():
		if String(items[i]["tipo"]) in ["quarto_crianca", "quarto"] and items[i].has("grupo"):
			kids.append(i)
	if kids.size() >= 2:
		var a: Dictionary = items[kids[0]]["grupo"]
		var b: Dictionary = items[kids[1]]["grupo"]
		a["membros"] = a["membros"] + b["membros"]
		a["cama"] = "beliche" if a["membros"].size() == 2 else "beliche+1"
		items.remove_at(kids[1])
		return
	# alguém passa a dormir na sala
	for i in range(items.size() - 1, -1, -1):
		if items[i].has("grupo") and String(items[i]["tipo"]) != "quarto_casal":
			prog["dorme_na_sala"] = prog.get("dorme_na_sala", []) + items[i]["grupo"]["membros"]
			items.remove_at(i)
			return


static func _min_w(c: Ctx, tipo: String) -> int:
	return maxi(1, int(_rd(c, tipo).get("min", 2)))


static func _mk(c: Ctx, fi: int, fr: Frame, it: Dictionary, unit: String, u0: int, v0: int, du: int, dv: int) -> Room:
	var rm := c.add_room(String(it["tipo"]), unit, fi, fr.rect(u0, v0, du, dv))
	if it.has("grupo"):
		rm.extra["grupo"] = it["grupo"]
	return rm


static func _bands(c: Ctx, fi: int, fr: Frame, vs: int, front: Array, back: Array, corridor: bool, unit: String, entry_u: int) -> Array:
	## Faixa da frente (sala e talvez cozinha) + [corredor] + faixa do fundo com os outros cômodos.
	var U := fr.U
	var V := fr.V
	var g: Grid = c.grids[fi]
	var vb0 := vs + (3 if corridor else 1)
	var depth := V - vb0
	if depth < 2:
		return []
	# larguras da faixa do fundo
	var wants: Array = []
	var mins: Array = []
	for it in back:
		wants.append(float(it["area"]) / maxf(2.0, depth))
		mins.append(maxi(_min_w(c, String(it["tipo"])), 2 if String(it["tipo"]) in SLEEP or String(it["tipo"]) == "cozinha" else 1))
	var sizes := _alloc(U, wants, mins)
	if sizes.is_empty():
		return []
	sizes = _nudge_splits(c, fi, fr, sizes, mins, true, V - 1)
	# sem corredor, todo cômodo do fundo tem de encostar na sala (sala ocupa a faixa toda)
	var fwants: Array = []
	var fmins: Array = []
	for it in front:
		fwants.append(float(it["area"]))
		fmins.append(3)
	var fsizes := _alloc(U, fwants, fmins) if front.size() > 1 else [U]
	if fsizes.is_empty():
		fsizes = [U]
		front = [front[0]]
	if front.size() > 1:
		fsizes = _nudge_splits(c, fi, fr, fsizes, fmins, true, 0)
	var made: Array = []
	var u := 0
	# a sala fica do lado da porta de entrada
	if front.size() > 1 and entry_u >= int(fsizes[0]):
		front.reverse()
		fsizes.reverse()
	var americana := front.size() > 1 and c.rng.randf() < 0.6
	for i in front.size():
		var du: int = fsizes[i]
		var rm := _mk(c, fi, fr, front[i], unit, u, 0, du, vs)
		made.append(rm)
		u += du
		if i < front.size() - 1:
			for v in vs:
				var cl := fr.cell(u, v)
				if americana:
					# cozinha americana: sem parede, só o balcão separa
					g.put(cl.x, cl.y, C_ROOM, rm.id)
				else:
					g.put(cl.x, cl.y, C_WALL)
			if americana:
				rm.extra["americana"] = true
			u += 1
	# parede entre frente e o resto
	for uu in U:
		var cl := fr.cell(uu, vs)
		g.put(cl.x, cl.y, C_WALL)
	if corridor:
		var cor := c.add_room("corredor", unit, fi, fr.rect(0, vs + 1, U, 1))
		made.append(cor)
		for uu in U:
			var cl := fr.cell(uu, vs + 2)
			g.put(cl.x, cl.y, C_WALL)
		# o corredor abre direto na sala (vão sem porta), perto da entrada
		var open_u := clampi(entry_u + (1 if entry_u < U / 2 else -1), 1, U - 2)
		if fr.cell(open_u, vs) != Vector2i(-99, -99):
			var oc := fr.cell(open_u, vs)
			if g.rid(fr.cell(open_u, vs - 1).x, fr.cell(open_u, vs - 1).y) == made[0].id or front.size() == 1:
				g.put(oc.x, oc.y, C_ROOM, cor.id)
				cor.parent = made[0].id
	u = 0
	for i in back.size():
		var du: int = sizes[i]
		var rm := _mk(c, fi, fr, back[i], unit, u, vb0, du, depth)
		made.append(rm)
		u += du
		if i < back.size() - 1:
			for v in range(vb0, V):
				var cl := fr.cell(u, v)
				g.put(cl.x, cl.y, C_WALL)
			u += 1
	return made


static func _side_corridor(c: Ctx, fi: int, fr: Frame, vs: int, front: Array, back: Array, unit: String, entry_u: int) -> Array:
	## Lote fundo: sala na frente e um corredor ao longo do fundo com cômodos dos dois lados.
	var U := fr.U
	var V := fr.V
	var g: Grid = c.grids[fi]
	var v0 := vs + 1
	var depth := V - v0
	# corredor numa posição que deixa duas faixas com largura de quarto (ou uma, encostado)
	var cu := -1
	var left_w := 0
	var right_w := 0
	if U >= 9:
		cu = clampi(int(U * 0.45), 3, U - 4)
		left_w = cu - 1
		right_w = U - cu - 2
	else:
		cu = 0
		right_w = U - 2
	# reparte os cômodos entre as faixas pela área
	var left: Array = []
	var right: Array = []
	var la := 0.0
	var ra := 0.0
	for it in back:
		if left_w > 0 and la / maxf(1.0, left_w) < ra / maxf(1.0, right_w):
			left.append(it)
			la += float(it["area"])
		else:
			right.append(it)
			ra += float(it["area"])
	var strips := [[left, 0, left_w], [right, cu + 2 if cu > 0 else 2, right_w]]
	var plans: Array = []
	for st in strips:
		var items: Array = st[0]
		if items.is_empty():
			plans.append([])
			continue
		var wants: Array = []
		var mins: Array = []
		for it in items:
			wants.append(float(it["area"]) / maxf(2.0, float(st[2])))
			mins.append(maxi(2, _min_w(c, String(it["tipo"]))))
		var sizes := _alloc(depth, wants, mins)
		if sizes.is_empty():
			return []
		var side_name := "esq" if int(st[1]) == 0 else "dir"
		sizes = _nudge_splits(c, fi, fr, sizes, mins, false, 0 if side_name == "esq" else U - 1)
		plans.append(sizes)
	var made: Array = []
	var fwants: Array = []
	var fmins: Array = []
	for it in front:
		fwants.append(float(it["area"]))
		fmins.append(3)
	var fsizes := _alloc(U, fwants, fmins) if front.size() > 1 else [U]
	if fsizes.is_empty():
		fsizes = [U]
		front = [front[0]]
	if front.size() > 1 and entry_u >= int(fsizes[0]):
		front.reverse()
		fsizes.reverse()
	var u := 0
	for i in front.size():
		var rm := _mk(c, fi, fr, front[i], unit, u, 0, fsizes[i], vs)
		made.append(rm)
		u += int(fsizes[i])
		if i < front.size() - 1:
			for v in vs:
				var cl := fr.cell(u, v)
				g.put(cl.x, cl.y, C_WALL)
			u += 1
	for uu in U:
		var cl := fr.cell(uu, vs)
		g.put(cl.x, cl.y, C_WALL)
	var cor := c.add_room("corredor", unit, fi, fr.rect(cu, v0, 1, depth))
	made.append(cor)
	var oc := fr.cell(cu, vs)
	g.put(oc.x, oc.y, C_ROOM, cor.id)
	cor.parent = made[0].id
	for sgn in [-1, 1]:
		var wu: int = cu + sgn
		if wu < 0 or wu >= U:
			continue
		for v in range(v0, V):
			var cl := fr.cell(wu, v)
			g.put(cl.x, cl.y, C_WALL)
	for si in 2:
		var items: Array = strips[si][0]
		if items.is_empty():
			continue
		var sizes: Array = plans[si]
		var su: int = strips[si][1]
		var sw: int = strips[si][2]
		var v := v0
		for i in items.size():
			var dv: int = sizes[i]
			var rm := _mk(c, fi, fr, items[i], unit, su, v, sw, dv)
			made.append(rm)
			v += dv
			if i < items.size() - 1:
				for uu in range(su, su + sw):
					var cl := fr.cell(uu, v)
					g.put(cl.x, cl.y, C_WALL)
				v += 1
	return made


static func _layout_kitnet(c: Ctx, fi: int, fr: Frame, prog: Dictionary, hp: HouseholdPlan, unit: String, entry_u: int) -> Array:
	## Quitinete / barraco de um cômodo: sala-quarto com cozinha num canto e banheiro.
	var U := fr.U
	var V := fr.V
	var g: Grid = c.grids[fi]
	var made: Array = []
	var bw := 2 if U >= 6 else 1
	var bd := 2 if V >= 6 else 1
	if U < 4 or V < 4 or U * V < 12:
		var only := c.add_room("sala", unit, fi, fr.rect(0, 0, U, V))
		only.extra["kitnet"] = true
		only.sleepers = range(hp.members.size())
		only.bed = "kitnet"
		return [only]
	var main := c.add_room("sala", unit, fi, fr.rect(0, 0, U, V - bd - 1))
	main.extra["kitnet"] = true
	made.append(main)
	var bu := 0 if entry_u >= U / 2 else U - bw
	for uu in U:
		var cl := fr.cell(uu, V - bd - 1)
		g.put(cl.x, cl.y, C_WALL)
	var bath := c.add_room("banheiro", unit, fi, fr.rect(bu, V - bd, bw, bd))
	made.append(bath)
	var rest_u := bw + 1 if bu == 0 else 0
	var rest_w := U - bw - 1
	if rest_w >= 2:
		var wall_u := bw if bu == 0 else U - bw - 1
		for v in range(V - bd, V):
			var cl := fr.cell(wall_u, v)
			g.put(cl.x, cl.y, C_WALL)
		var q := c.add_room("cozinha" if hp.members.size() > 1 else "quarto", unit, fi, fr.rect(rest_u, V - bd, rest_w, bd))
		made.append(q)
	else:
		var cl := fr.cell(bu, V - bd)
	main.sleepers = range(hp.members.size())
	main.bed = "kitnet"
	main.extra["dorme_na_sala"] = range(hp.members.size())
	_connect(c, fi, made, main)
	return made


# =================================================================== portas

static func _allowed(parent: String, child: String) -> bool:
	if child in ["quarto_casal", "quarto", "quarto_crianca", "quarto_idoso", "escritorio"]:
		return parent in ["sala", "corredor", "hall"]
	if child == "banheiro":
		return parent in ["corredor", "hall", "sala", "quarto_casal"]
	if child == "lavabo":
		return parent in ["sala", "hall", "corredor"]
	if child == "lavanderia":
		return parent in ["cozinha", "corredor", "quintal"]
	if child == "dependencia":
		return parent in ["lavanderia", "cozinha", "corredor"]
	if child == "cozinha":
		return parent in ["sala", "corredor", "hall", "sala_jantar"]
	if child == "corredor":
		return parent in ["sala", "hall", "corredor"]
	if child == "varanda":
		return parent in ["sala", "quarto_casal"]
	return true


static func _shared_wall(c: Ctx, fi: int, a: Room, b: Room) -> Array:
	## Células de parede entre dois cômodos onde cabe uma porta.
	var g: Grid = c.grids[fi]
	var out: Array = []
	var ra := a.rect
	var rb := b.rect
	# a em cima de b (parede na linha entre eles)
	for pair in [[ra, rb], [rb, ra]]:
		var p: Rect2i = pair[0]
		var q: Rect2i = pair[1]
		if p.end.y + 1 == q.position.y:
			var z := p.end.y
			for x in range(maxi(p.position.x, q.position.x), mini(p.end.x, q.end.x)):
				if g.at(x, z) == C_WALL and g.at(x - 1, z) == C_WALL and g.at(x + 1, z) == C_WALL:
					out.append(Vector2i(x, z))
		if p.end.x + 1 == q.position.x:
			var x := p.end.x
			for z in range(maxi(p.position.y, q.position.y), mini(p.end.y, q.end.y)):
				if g.at(x, z) == C_WALL and g.at(x, z - 1) == C_WALL and g.at(x, z + 1) == C_WALL:
					out.append(Vector2i(x, z))
	return out


static func _door_between(c: Ctx, fi: int, a: Room, b: Room) -> bool:
	var cand := _shared_wall(c, fi, a, b)
	if cand.is_empty():
		return false
	var g: Grid = c.grids[fi]
	# perto de uma ponta do trecho (deixa parede livre para móveis), longe de outra porta
	var best := Vector2i(-1, -1)
	var bs := -1e9
	for cl: Vector2i in cand:
		var near_door := false
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			var k := g.at(cl.x + dv.x, cl.y + dv.y)
			if k == C_DOOR or k == C_MAIN:
				near_door = true
		if near_door:
			continue
		var s := 0.0
		# distância às pontas da parede compartilhada
		var ends := 99
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var k2 := 1
			while g.at(cl.x + dv.x * k2, cl.y + dv.y * k2) == C_WALL and k2 < 20:
				k2 += 1
			ends = mini(ends, k2)
		s = -absf(ends - 1.6) + c.rng.randf() * 0.4
		if s > bs:
			bs = s
			best = cl
	if best.x < 0:
		return false
	g.put(best.x, best.y, C_DOOR)
	return true


static func _connect(c: Ctx, fi: int, made: Array, root: Room) -> void:
	## Liga todos os cômodos à entrada por portas, obedecendo à privacidade (quarto não abre na
	## cozinha, banheiro não abre na cozinha...). Quem já está ligado por vão (corredor) conta.
	var linked := {root.id: true}
	for rm: Room in made:
		if rm.parent >= 0 and linked.has(rm.parent):
			linked[rm.id] = true
	var changed := true
	var strict := true
	var guard := 0
	while guard < 40:
		guard += 1
		changed = false
		for rm: Room in made:
			if linked.has(rm.id):
				continue
			# tenta ligar a um cômodo já ligado (preferindo corredor, depois sala)
			var cands: Array = []
			for other: Room in made:
				if linked.has(other.id) and other.id != rm.id and (not strict or _allowed(other.tipo, rm.tipo)):
					cands.append(other)
			cands.sort_custom(func(a: Room, b: Room) -> bool: return _pref(a.tipo) > _pref(b.tipo))
			for other: Room in cands:
				if _door_between(c, fi, other, rm):
					linked[rm.id] = true
					rm.parent = other.id
					changed = true
					break
		if not changed:
			if strict:
				strict = false
				continue
			break
	for rm: Room in made:
		if not linked.has(rm.id):
			rm.extra["sem_acesso"] = true


static func _pref(t: String) -> int:
	match t:
		"corredor":
			return 5
		"hall":
			return 4
		"sala":
			return 3
		"cozinha":
			return 2
	return 0


# =================================================================== janelas

static func _windows_for(c: Ctx, fi: int, rm: Room, exterior_sides: Array) -> void:
	## Abre as janelas do cômodo nas paredes de fora. Com fachada já desenhada (Costa Verde), a
	## janela fica exatamente onde a fachada mostra; senão sai pelo tipo e tamanho do cômodo.
	var g: Grid = c.grids[fi]
	var need := String(_rd(c, rm.tipo).get("janela", "sim"))
	if rm.ext:
		return
	for sd: int in exterior_sides:
		var cells := _edge_cells(c, fi, rm, sd)
		if cells.is_empty():
			continue
		if not c.forced.is_empty():
			for cl: Vector2i in cells:
				if _forced_has(c, fi, sd, _facade_index(c, sd, cl)) and g.at(cl.x, cl.y) == C_WALL:
					g.put(cl.x, cl.y, C_BASC if need == "basculante" and rm.tipo != "cozinha" and c.cls in ["D", "E"] else C_WIN)
			continue
		if need == "nao":
			continue
		var n := 1
		var span := cells.size()
		var code := C_WIN
		if need == "basculante":
			code = C_BASC
			span = 1
		elif rm.tipo == "sala" and span >= 5:
			n = 2 if c.rng.randf() < 0.7 else 1
		elif rm.tipo in SLEEP and span >= 4 and _cls_i(c.cls) <= 2:
			n = 2
		elif span >= 3 and _cls_i(c.cls) <= 1:
			n = 2
		# janelas centradas no trecho do cômodo, em pares (janela de 2 m) quando cabe
		var mid := cells.size() / 2
		var picks: Array = []
		if n == 2 and cells.size() >= 2:
			picks = [mid - 1, mid] if cells.size() % 2 == 0 else [mid, mid + 1 if c.rng.randf() < 0.5 else mid - 1]
		else:
			picks = [mid]
		for i: int in picks:
			if i < 0 or i >= cells.size():
				continue
			var cl: Vector2i = cells[i]
			if g.at(cl.x, cl.y) == C_WALL:
				g.put(cl.x, cl.y, code)
		if rm.tipo != "sala" and rm.tipo != "loja":
			break   # um lado com janela basta para quarto, cozinha e banheiro


static func _edge_cells(c: Ctx, fi: int, rm: Room, sd: int) -> Array:
	## Células da parede de fora encostadas no cômodo, num lado.
	var g: Grid = c.grids[fi]
	var r := rm.rect
	var out: Array = []
	match sd:
		S:
			if r.end.y < c.d:
				for x in range(r.position.x, r.end.x):
					if _is_outer(c, fi, Vector2i(x, r.end.y), Vector2i(0, 1)):
						out.append(Vector2i(x, r.end.y))
		N:
			for x in range(r.position.x, r.end.x):
				if _is_outer(c, fi, Vector2i(x, r.position.y - 1), Vector2i(0, -1)):
					out.append(Vector2i(x, r.position.y - 1))
		E:
			for z in range(r.position.y, r.end.y):
				if _is_outer(c, fi, Vector2i(r.end.x, z), Vector2i(1, 0)):
					out.append(Vector2i(r.end.x, z))
		W:
			for z in range(r.position.y, r.end.y):
				if _is_outer(c, fi, Vector2i(r.position.x - 1, z), Vector2i(-1, 0)):
					out.append(Vector2i(r.position.x - 1, z))
	return out


static func _is_outer(c: Ctx, fi: int, cell: Vector2i, out_dir: Vector2i) -> bool:
	## Parede com o lado de fora (vazio ou área externa) logo depois.
	var g: Grid = c.grids[fi]
	if g.at(cell.x, cell.y) != C_WALL:
		return false
	var o := cell + out_dir
	if not g.ok(o.x, o.y):
		return true
	var k := g.at(o.x, o.y)
	if k == C_VOID:
		return true
	if k == C_ROOM:
		var r := g.rid(o.x, o.y)
		return r >= 0 and (c.rooms[r] as Room).ext
	return false


# =================================================================== programas de prédio

static func _house(c: Ctx, uso: String) -> void:
	## Casa no lote: jardim ou garagem na frente, quintal nos fundos, muro e portão.
	c.kind = "residencia"
	var two := uso == "sobrado" or c.nfl >= 2
	if uso == "sobrado":
		c.nfl = maxi(2, c.nfl)
		while c.grids.size() < c.nfl:
			c.grids.append(Grid.new(c.w, c.d))
	var yard := bool(c.spec.get("quintal", true))
	var fy := 0
	var by := 0
	if yard and c.d >= 12:
		fy = clampi(int(c.d * 0.2), 2, 5)
		by = clampi(int(c.d * 0.18), 2, 4)
	elif yard and c.d >= 9:
		by = 2
	var sx := 1 if yard and c.w >= 10 and c.rng.randf() < 0.5 else 0
	var body := Rect2i(1 + (sx if c.rng.randf() < 0.5 else 0), 1 + by, c.w - 2 - sx, c.d - 2 - by - fy)
	if body.size.x < 4 or body.size.y < 4:
		body = Rect2i(1, 1, c.w - 2, c.d - 2)
		fy = 0
		by = 0
	var g0: Grid = c.grids[0]
	var hp := HouseholdPlan.make(int(c.spec.get("semente", 1)) * 7 + 1, c.cls, _beds_hint(body.size.x * body.size.y * c.nfl), c.region)
	c.units["casa"] = {"plano": hp}
	# terreno: quintal/jardim (externos) ocupam o lote todo fora do corpo da casa
	var lot := Rect2i(1, 1, c.w - 2, c.d - 2)
	if yard and (fy > 0 or by > 0 or sx > 0):
		var outside := c.add_room("quintal", "casa", 0, lot, true)
		g0.ring(lot, C_MURO)
		if fy > 0:
			var front_y := Rect2i(1, body.end.y + 1, c.w - 2, c.d - 2 - body.end.y)
			if front_y.size.y > 0:
				var gar := c.rng.randf() < (0.6 if _cls_i(c.cls) <= 2 else 0.35)
				var fr := c.add_room("garagem" if gar else "jardim", "casa", 0, front_y, true)
		# portão no muro da frente
		var gx := clampi(c.w / 2 + c.rng.randi_range(-2, 2), 2, c.w - 3)
		g0.put(gx, c.d - 1, C_GATE)
	# corpo da casa
	for x in range(body.position.x - 1, body.end.x + 1):
		for z in range(body.position.y - 1, body.end.y + 1):
			g0.put(x, z, C_VOID)
	g0.ring(body)
	var entry_u := clampi(int(body.size.x * (0.3 + c.rng.randf() * 0.4)), 1, body.size.x - 2)
	if c.forced_door >= 0:
		entry_u = clampi(c.forced_door - body.position.x, 0, body.size.x - 1)
	var door := Vector2i(body.position.x + entry_u, body.end.y)
	if two:
		_sobrado(c, body, hp, entry_u)
		if c.forced_door >= 0:
			door.x = clampi(c.forced_door, body.position.x, body.end.x - 1)
	else:
		var made := layout_unit(c, 0, body, S, entry_u, hp, "casa", {"quintal": yard and by > 0})
		_windows_all(c, 0, made)
	g0.put(door.x, door.y, C_MAIN)
	_back_door(c, 0, body)
	_restore_yard(c)


static func _restore_yard(c: Ctx) -> void:
	## Depois de levantar a casa, as células externas que ficaram vazias voltam a ser quintal.
	var g0: Grid = c.grids[0]
	var yard_id := -1
	for rm: Room in c.rooms:
		if rm.ext and rm.tipo == "quintal":
			yard_id = rm.id
	if yard_id < 0:
		return
	for z in range(1, c.d - 1):
		for x in range(1, c.w - 1):
			if g0.at(x, z) == C_VOID:
				g0.put(x, z, C_ROOM, yard_id)
	# recalcula o retângulo de cada externo pelo que sobrou (para os móveis do quintal)
	for rm: Room in c.rooms:
		if not rm.ext:
			continue
		var best := Rect2i()
		var ba := 0
		# maior retângulo livre do cômodo externo (varredura simples por linhas)
		for z0 in range(1, c.d - 1):
			for x0 in range(1, c.w - 1):
				if g0.rid(x0, z0) != rm.id:
					continue
				var x1 := x0
				while g0.rid(x1 + 1, z0) == rm.id:
					x1 += 1
				var z1 := z0
				var okk := true
				while okk:
					for xx in range(x0, x1 + 1):
						if g0.rid(xx, z1 + 1) != rm.id:
							okk = false
							break
					if okk:
						z1 += 1
				var a := (x1 - x0 + 1) * (z1 - z0 + 1)
				if a > ba:
					ba = a
					best = Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)
		if ba > 0:
			rm.rect = best


static func _back_door(c: Ctx, fi: int, body: Rect2i) -> void:
	## Porta da cozinha (ou lavanderia) para o quintal dos fundos.
	var g: Grid = c.grids[fi]
	for rm: Room in c.rooms:
		if rm.fi != fi or not rm.tipo in ["cozinha", "lavanderia"]:
			continue
		for sd in [N, E, W]:
			var cells := _edge_cells(c, fi, rm, sd)
			for cl: Vector2i in cells:
				var o := cl + (Vector2i(0, -1) if sd == N else (Vector2i(1, 0) if sd == E else Vector2i(-1, 0)))
				var r := g.rid(o.x, o.y)
				if r >= 0 and (c.rooms[r] as Room).ext and g.at(cl.x, cl.y) == C_WALL and g.wallish(cl.x - (1 if sd == N else 0), cl.y - (0 if sd == N else 1)) \
						and g.wallish(cl.x + (1 if sd == N else 0), cl.y + (0 if sd == N else 1)):
					g.put(cl.x, cl.y, C_DOOR)
					return


static func _beds_hint(area: int) -> int:
	return clampi(area / 18, 1, 5)


static func _windows_all(c: Ctx, fi: int, made: Array) -> void:
	for rm: Room in made:
		_windows_for(c, fi, rm, [S, N, E, W])


static func _sobrado(c: Ctx, body: Rect2i, hp: HouseholdPlan, entry_u: int) -> void:
	## Dois andares: hall com escada encostada numa parede lateral; social embaixo, quartos em cima.
	var g0: Grid = c.grids[0]
	var g1: Grid = c.grids[1]
	var U := body.size.x
	var V := body.size.y
	var left := c.rng.randf() < 0.5
	var hx0 := body.position.x if left else body.end.x - 2
	var hall := Rect2i(hx0, body.position.y, 2, V)
	var rest := Rect2i(body.position.x + 3 if left else body.position.x, body.position.y, U - 3, V)
	if rest.size.x < 4 or V < 9:
		var made := layout_unit(c, 0, body, S, entry_u, hp, "casa")
		_windows_all(c, 0, made)
		c.nfl = 1
		c.grids.resize(1)
		return
	# térreo: hall + cozinha/sala/lavabo; em cima: quartos e banheiros
	var h0 := c.add_room("hall", "casa", 0, hall)
	var wx := hall.end.x if left else hall.position.x - 1
	for z in range(body.position.y, body.end.y):
		g0.put(wx, z, C_WALL)
	var sx := hx0 if left else hx0 + 1
	var z0 := body.end.y - 2
	# escada sobe do fundo da frente para trás (dir N), 5 degraus de 1 m
	c.stairs.append({"andar": 0, "de": [sx, z0], "dir": "N", "comp": 5, "larg": 0.95})
	# térreo social (sem quartos)
	var social := HouseholdPlan.new()
	var made0 := _social_floor(c, 0, rest, hp)
	# porta do hall para a sala
	for rm: Room in made0:
		if rm.tipo == "sala":
			_door_between(c, 0, h0, rm)
	_windows_all(c, 0, [h0] + made0)
	# andar de cima
	for x in range(body.position.x - 1, body.end.x + 1):
		for z in range(body.position.y - 1, body.end.y + 1):
			g1.put(x, z, C_VOID)
	g1.ring(body)
	var h1 := c.add_room("corredor", "casa", 1, hall)
	for z in range(body.position.y, body.end.y):
		g1.put(wx, z, C_WALL)
	for k in 5:
		g1.put(sx, z0 - k, C_HOLE)
	var up := _private_floor(c, 1, rest, hp, h1)
	_windows_all(c, 1, [h1] + up)
	# porta de entrada leva ao hall
	var door_u := hall.position.x + (1 if left else 0)
	c.forced_door = door_u


static func _social_floor(c: Ctx, fi: int, r: Rect2i, hp: HouseholdPlan) -> Array:
	var g: Grid = c.grids[fi]
	var fr := Frame.new(r, S)
	var vs := clampi(int(fr.V * 0.55), 3, fr.V - 3)
	var made: Array = []
	var sala := c.add_room("sala", "casa", fi, fr.rect(0, 0, fr.U, vs))
	made.append(sala)
	for u in fr.U:
		var cl := fr.cell(u, vs)
		g.put(cl.x, cl.y, C_WALL)
	var depth := fr.V - vs - 1
	var items: Array = [{"tipo": "cozinha", "area": _target_area(c, "cozinha")}]
	if fr.U >= 7:
		items.append({"tipo": "lavabo" if _cls_i(c.cls) <= 1 else "banheiro", "area": 3.0})
	if fr.U >= 10:
		items.append({"tipo": "lavanderia", "area": 4.0})
	var wants: Array = []
	var mins: Array = []
	for it in items:
		wants.append(float(it["area"]))
		mins.append(2)
	var sizes := _alloc(fr.U, wants, mins)
	if sizes.is_empty():
		sizes = [fr.U]
		items = [items[0]]
	var u := 0
	for i in items.size():
		var rm := _mk(c, fi, fr, items[i], "casa", u, vs + 1, sizes[i], depth)
		made.append(rm)
		u += int(sizes[i])
		if i < items.size() - 1:
			for v in range(vs + 1, fr.V):
				var cl := fr.cell(u, v)
				g.put(cl.x, cl.y, C_WALL)
			u += 1
	_connect(c, fi, made, sala)
	return made


static func _private_floor(c: Ctx, fi: int, r: Rect2i, hp: HouseholdPlan, hall: Room) -> Array:
	## Quartos e banheiros encostados no corredor da escada.
	var g: Grid = c.grids[fi]
	var groups := hp.sleep_groups()
	var items: Array = []
	for gq: Dictionary in groups:
		items.append({"tipo": String(gq["tipo"]), "area": _target_area(c, String(gq["tipo"])), "grupo": gq})
	items.append({"tipo": "banheiro", "area": _target_area(c, "banheiro")})
	var fr := Frame.new(r, S)
	var wants: Array = []
	var mins: Array = []
	for it in items:
		wants.append(float(it["area"]))
		mins.append(2)
	var sizes := _alloc(fr.V, wants, mins)
	while sizes.is_empty() and items.size() > 2:
		# junta os dois menores grupos de cama
		var merged := false
		for i in items.size():
			for j in range(i + 1, items.size()):
				if items[i].has("grupo") and items[j].has("grupo") and String(items[i]["tipo"]) != "quarto_casal" and String(items[j]["tipo"]) != "quarto_casal":
					items[i]["grupo"]["membros"] = items[i]["grupo"]["membros"] + items[j]["grupo"]["membros"]
					items[i]["grupo"]["cama"] = "beliche"
					items.remove_at(j)
					merged = true
					break
			if merged:
				break
		if not merged:
			items.remove_at(items.size() - 2)
		wants.resize(items.size())
		mins.resize(items.size())
		for i in items.size():
			wants[i] = float(items[i]["area"])
			mins[i] = 2
		sizes = _alloc(fr.V, wants, mins)
	if sizes.is_empty():
		sizes = [fr.V]
		items = [items[0]]
	sizes = _nudge_splits(c, fi, fr, sizes, mins.slice(0, sizes.size()), false, 0)
	var made: Array = []
	var v := 0
	for i in items.size():
		var rm := _mk(c, fi, fr, items[i], "casa", 0, v, fr.U, sizes[i])
		var gq: Dictionary = items[i].get("grupo", {})
		if not gq.is_empty():
			rm.sleepers = gq["membros"]
			rm.bed = String(gq["cama"])
		made.append(rm)
		v += int(sizes[i])
		if i < items.size() - 1:
			for u in fr.U:
				var cl := fr.cell(u, v)
				g.put(cl.x, cl.y, C_WALL)
			v += 1
	_connect(c, fi, [hall] + made, hall)
	return made


static func _shack(c: Ctx, uso: String) -> void:
	## Barraco ou palafita: cresce por andar; cada andar é a casa de uma família (o térreo da
	## avó, o primeiro do filho...). Escada interna estreita.
	c.kind = "residencia"
	c.era = "ribeirinha" if uso == "palafita" else "autoconstrucao"
	if _cls_i(c.cls) < 3:
		c.cls = "D"
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	for fi in c.nfl:
		var g: Grid = c.grids[fi]
		g.ring(body)
	var stair_ok := c.nfl > 1 and body.size.y >= 7 and body.size.x >= 4
	if not stair_ok:
		c.nfl = 1
		c.grids.resize(1)
	for fi in c.nfl:
		var g: Grid = c.grids[fi]
		var unit := "casa" if fi == 0 else "casa_%d" % (fi + 1)
		var hp := HouseholdPlan.make(int(c.spec.get("semente", 1)) * 13 + fi, c.cls, _beds_hint(body.size.x * body.size.y), c.region)
		c.units[unit] = {"plano": hp}
		var r := body
		if stair_ok:
			# coluna da escada encostada na parede leste, com 1 m de passagem
			r = Rect2i(body.position.x, body.position.y, body.size.x - 2, body.size.y)
			var col := Rect2i(body.end.x - 1, body.position.y, 1, body.size.y)
			var st := c.add_room("hall" if fi < c.nfl - 1 else "corredor", unit, fi, col)
			for z in range(body.position.y, body.end.y):
				g.put(body.end.x - 2, z, C_WALL)
			if fi < c.nfl - 1:
				c.stairs.append({"andar": fi, "de": [col.position.x, body.end.y - 2], "dir": "N", "comp": 5, "larg": 0.8, "material": "cimento_liso", "lateral": "reboco_sem_pintura"})
			if fi > 0:
				for k in 5:
					g.put(col.position.x, body.end.y - 2 - k, C_HOLE)
			var made := layout_unit(c, fi, r, S, r.size.x / 2, hp, unit)
			# liga a unidade à coluna da escada
			for rm: Room in made:
				if rm.tipo == "sala":
					_door_between(c, fi, st, rm)
					break
			_windows_all(c, fi, made)
		else:
			var made := layout_unit(c, fi, r, S, r.size.x / 2, hp, unit)
			_windows_all(c, fi, made)
	var g0: Grid = c.grids[0]
	var dx := body.end.x - 1 if stair_ok else body.position.x + body.size.x / 2
	if c.forced_door >= 0 and not stair_ok:
		dx = clampi(c.forced_door, body.position.x, body.end.x - 1)
	g0.put(dx, c.d - 1, C_MAIN)


static func _apartments(c: Ctx) -> void:
	## Prédio residencial: hall com escada e elevador no meio, apartamentos dos lados; a estrutura
	## se repete por andar (pilares, prumada), cada apartamento é outra casa por dentro.
	c.kind = "apartamentos"
	if c.nfl >= int(_office_cfg().get("elevador", {}).get("min_andares", 5)):
		c.cond_extra["elevador"] = true     # porta do elevador no hall de cada andar
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var core_w := 3 if c.w >= 14 else 2
	var cx0 := body.position.x + (body.size.x - core_w) / 2
	var core := Rect2i(cx0, body.position.y, core_w, body.size.y)
	var left := Rect2i(body.position.x, body.position.y, cx0 - 1 - body.position.x, body.size.y)
	var right := Rect2i(core.end.x + 1, body.position.y, body.end.x - core.end.x - 1, body.size.y)
	# dois apartamentos por lado só se cada um ainda tiver tamanho de casa (≥ 50 m² de célula)
	var split := body.size.y >= 16 and mini(left.size.x, right.size.x) * (body.size.y / 2) >= 50 and c.rng.randf() < 0.75
	var stair_x := core.position.x
	var stair_z := body.end.y - 2
	var shop_ground := bool(c.spec.get("loja_terreo", false))
	for fi in c.nfl:
		var g: Grid = c.grids[fi]
		g.ring(body)
		var hall := c.add_room("hall", "comum", fi, core)
		for z in range(body.position.y, body.end.y):
			g.put(core.position.x - 1, z, C_WALL)
			g.put(core.end.x, z, C_WALL)
		if fi < c.nfl - 1:
			c.stairs.append({"andar": fi, "de": [stair_x, stair_z], "dir": "N", "comp": 5, "larg": 0.95})
		if fi > 0:
			for k in 5:
				g.put(stair_x, stair_z - k, C_HOLE)
		var regions: Array = []
		for side_r: Rect2i in [left, right]:
			if side_r.size.x < 3:
				continue
			if split:
				var hz := side_r.size.y / 2
				regions.append(Rect2i(side_r.position.x, side_r.position.y, side_r.size.x, hz))
				regions.append(Rect2i(side_r.position.x, side_r.position.y + hz + 1, side_r.size.x, side_r.size.y - hz - 1))
				for x in range(side_r.position.x, side_r.end.x):
					g.put(x, side_r.position.y + hz, C_WALL)
			else:
				regions.append(side_r)
		var k := 0
		for rg: Rect2i in regions:
			k += 1
			var unit := "%d%02d" % [fi + 1, k]
			var entry_side := E if rg.position.x < core.position.x else W
			var fr := Frame.new(rg, entry_side)
			var eu := clampi(fr.U / 2 if not split else (fr.U - 2 if rg.position.y < body.position.y + 2 else 1), 0, fr.U - 1)
			if fi == 0 and shop_ground:
				var shop_r := c.add_room("loja", unit, fi, rg)
				shop_r.shop = _pick_shop(c)
				_door_between(c, fi, hall, shop_r)
				_windows_for(c, fi, shop_r, [S])
				continue
			var hp := HouseholdPlan.make(int(c.spec.get("semente", 1)) * 101 + fi * 17 + k, c.cls, _beds_hint(rg.size.x * rg.size.y), c.region, true)
			if unit == c.player_unit:
				hp = HouseholdPlan.make(7, c.cls, 1, c.region, false)
				hp.members = [{"papel": "morador", "sexo": "m", "idade": 30, "oficio": ""}]
				hp.kind = "sozinho"
				hp.pet = ""
				hp.vices = []
			c.units[unit] = {"plano": hp}
			var made := layout_unit(c, fi, rg, entry_side, eu, hp, unit)
			# porta do apartamento no hall
			var sala: Room = made[0]
			var dcell := fr.cell(eu, -1)
			if g.at(dcell.x, dcell.y) == C_WALL:
				g.put(dcell.x, dcell.y, C_DOOR)
			else:
				_door_between(c, fi, hall, sala)
			_windows_all(c, fi, made)
		_windows_for(c, fi, hall, [S, N])
	var g0: Grid = c.grids[0]
	g0.put(core.position.x + core_w / 2, c.d - 1, C_MAIN)


static func _pick_shop(c: Ctx) -> String:
	var shops := ["mercadinho", "farmacia", "salao", "barbearia", "lanchonete", "loja_roupa", "acougue", "loterica"]
	# o negócio do CommercePlan fica com a primeira loja do prédio; as outras salas do térreo sorteiam
	if c.spec.has("loja") and not c.has_meta("loja_usada"):
		c.set_meta("loja_usada", true)
		return String(c.spec["loja"])
	return shops[c.rng.randi() % shops.size()]


static func _shop_building(c: Ctx) -> void:
	## Comércio de rua: salão de vendas com vitrine, estoque, banheiro e copa nos fundos; casa do
	## dono em cima quando tem andar.
	c.kind = "comercio"
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var g0: Grid = c.grids[0]
	g0.ring(body)
	var gym: bool = c.spec.get("uso") == "academia"
	var shop := "academia" if gym else _pick_shop(c)
	if gym:
		c.cond_extra = {"predio": shop, "rede": c.spec.get("rede", "particular")}
	var V := body.size.y
	var back_d := clampi(int(V * 0.3), 2, 4) if V >= 7 else 0
	var main_r := Rect2i(body.position.x, body.position.y + (back_d + 1 if back_d > 0 else 0), body.size.x, V - (back_d + 1 if back_d > 0 else 0))
	var sales := c.add_room("academia" if gym else "loja", "publico", 0, main_r)
	sales.shop = shop
	var made: Array = [sales]
	if back_d > 0:
		for x in range(body.position.x, body.end.x):
			g0.put(x, main_r.position.y - 1, C_WALL)
		var items: Array = [{"tipo": "estoque", "area": 6.0}, {"tipo": "banheiro_publico", "area": 3.0}]
		if body.size.x >= 9:
			items.append({"tipo": "copa", "area": 4.0})
		# os fundos do programa (cozinha do restaurante, banho e tosa, consultório...), do mais importante
		# para o menos: o que não couber na largura fica de fora
		var fundos: Array = Furnisher._ints.get("programas", {}).get(shop, {}).get("fundos", [])
		if not fundos.is_empty():
			items = []
			for f: Dictionary in fundos:
				items.append(f.duplicate())
			while items.size() > 1 and float(body.size.x) < float(items.size()) * 2.0 + float(items.size() - 1):
				items.pop_back()
		var wants: Array = []
		var mins: Array = []
		for it in items:
			wants.append(float(it["area"]))
			mins.append(1)
		var fr := Frame.new(Rect2i(body.position.x, body.position.y, body.size.x, back_d), S)
		var sizes := _alloc(fr.U, wants, mins)
		if sizes.is_empty():
			sizes = [fr.U]
			items = [items[0]]
		var u := 0
		for i in items.size():
			var rm := _mk(c, 0, fr, items[i], "restrito" if items[i]["tipo"] != "banheiro_publico" else "publico", u, 0, sizes[i], back_d)
			made.append(rm)
			u += int(sizes[i])
			if i < items.size() - 1:
				for v in back_d:
					var cl := fr.cell(u, v)
					g0.put(cl.x, cl.y, C_WALL)
				u += 1
		_connect(c, 0, made, sales)
	# vitrine na frente inteira, porta no meio
	var dx := clampi(c.forced_door if c.forced_door >= 0 else body.position.x + body.size.x / 2, body.position.x, body.end.x - 1)
	for x in range(body.position.x, body.end.x):
		if x != dx and g0.at(x, body.end.y) == C_WALL and absi(x - dx) >= 1:
			g0.put(x, body.end.y, C_VIT)
	g0.put(dx, body.end.y, C_MAIN)
	_windows_all(c, 0, made.slice(1))
	c.jobs = _shop_jobs(shop, body.size.x * body.size.y)
	var prog: Dictionary = Furnisher._ints.get("programas", {}).get(shop, {})
	c.hours = prog.get("horario", [8, 19])
	c.days = prog.get("dias", [])
	c.tags = ["comercio", shop]
	# casa do dono no andar de cima (escada pelo fundo)
	if c.nfl > 1:
		var stx := body.end.x - 1
		var stz := main_r.end.y - 1
		for fi in range(1, c.nfl):
			var g: Grid = c.grids[fi]
			g.ring(body)
			var unit := "%d01" % (fi + 1)
			var hp := HouseholdPlan.make(int(c.spec.get("semente", 1)) * 31 + fi, c.cls, _beds_hint(body.size.x * body.size.y), c.region)
			c.units[unit] = {"plano": hp}
			var col := Rect2i(body.end.x - 1, body.position.y, 1, body.size.y)
			var cor := c.add_room("corredor", unit, fi, col)
			for z in range(body.position.y, body.end.y):
				g.put(body.end.x - 2, z, C_WALL)
			for k in 5:
				g.put(col.position.x, stz - k, C_HOLE)
			var r := Rect2i(body.position.x, body.position.y, body.size.x - 2, body.size.y)
			var up := layout_unit(c, fi, r, E, r.size.y / 2, hp, unit)
			for rm: Room in up:
				if rm.tipo == "sala":
					_door_between(c, fi, cor, rm)
					break
			_windows_all(c, fi, up)
			if fi < c.nfl - 1:
				c.stairs.append({"andar": fi, "de": [stx, stz], "dir": "N", "comp": 5, "larg": 0.9})
		c.stairs.push_front({"andar": 0, "de": [stx, stz], "dir": "N", "comp": 5, "larg": 0.9})


static func _shop_jobs(shop: String, area: int) -> Array:
	var p: Dictionary = Furnisher._ints.get("programas", {}).get(shop, {})
	return p.get("empregos", [])


static func _offices(c: Ctx) -> void:
	## Prédio de escritórios: núcleo (escada, elevador, hall) no meio; no térreo a portaria com
	## catraca e o quadro de empresas; em cada andar a empresa que o OfficePlan escolheu
	## (spec.empresas): o salão do setor (call center, secretaria jurídica, open space de TI...)
	## e, na faixa do fundo, as salas do setor (sala de advogado, consultório, servidores...).
	c.kind = "escritorio"
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var core_w := 3
	var cx0 := body.position.x + (body.size.x - core_w) / 2
	var core := Rect2i(cx0, body.position.y + body.size.y / 3, core_w, maxi(6, body.size.y / 3))
	var ocfg := _office_cfg()
	var setores: Dictionary = ocfg.get("setores", {})
	var empresas: Array = c.spec.get("empresas", [])
	var jobs := {}
	if c.nfl >= int(ocfg.get("elevador", {}).get("min_andares", 5)):
		c.cond_extra["elevador"] = true
	for fi in c.nfl:
		var g: Grid = c.grids[fi]
		g.ring(body)
		var emp := _company_at(empresas, fi)
		var sector: Dictionary = setores.get(String(emp.get("setor", "")), {})
		var salao := "open_space"
		if fi == 0:
			salao = "lobby_escritorio" if _rd(c, "lobby_escritorio").size() > 0 else "recepcao"
		elif not sector.is_empty():
			salao = String(sector.get("salao", "open_space"))
		var floor_r := c.add_room(salao, "publico" if fi == 0 else "escritorio_%d" % fi, fi, body)
		if not emp.is_empty():
			floor_r.extra["empresa"] = String(emp.get("nome", ""))
			floor_r.extra["setor"] = String(emp.get("setor", ""))
		g.ring(core)
		var hall := c.add_room("hall", "comum", fi, core)
		_door_between(c, fi, floor_r, hall)
		# a porta do núcleo dá para o salão do andar
		var dz := core.end.y
		g.put(core.position.x + 1, dz, C_DOOR)
		if fi < c.nfl - 1:
			c.stairs.append({"andar": fi, "de": [core.position.x, core.end.y - 1], "dir": "N", "comp": 5, "larg": 0.95})
		if fi > 0:
			for k in 5:
				g.put(core.position.x, core.end.y - 1 - k, C_HOLE)
		# salas fechadas na faixa do fundo: as do setor, ou diretoria, reunião, copa e banheiro
		var strip: Array = []
		if fi > 0:
			if sector.is_empty():
				strip = [{"tipo": "diretoria", "w": 4.0, "min": 3}, {"tipo": "sala_reuniao", "w": 4.0, "min": 3},
					{"tipo": "copa", "w": 2.0, "min": 2}, {"tipo": "banheiro_publico", "w": 1.5, "min": 1}]
			else:
				strip = (sector.get("faixa", []) as Array).duplicate()
		if body.size.y >= 12 and not strip.is_empty():
			var fr := Frame.new(Rect2i(body.position.x, body.position.y, body.size.x, 3), N)
			var sizes: Array = []
			while not strip.is_empty():
				var wants: Array = strip.map(func(it: Dictionary) -> float: return float(it.get("w", 3.0)))
				var mins: Array = strip.map(func(it: Dictionary) -> int: return int(it.get("min", 2)))
				sizes = _alloc(fr.U, wants, mins)
				if not sizes.is_empty():
					break
				strip.pop_back()
			if not sizes.is_empty():
				var bz := body.position.y + 3
				for x in range(body.position.x, body.end.x):
					if g.rid(x, bz) == floor_r.id:
						g.put(x, bz, C_WALL)
				var u := 0
				var made: Array = []
				for i in strip.size():
					var rm := _mk(c, fi, fr, {"tipo": strip[i]["tipo"]}, "escritorio_%d" % fi, u, 0, sizes[i], 3)
					if not emp.is_empty():
						rm.extra["empresa"] = String(emp.get("nome", ""))
						rm.extra["setor"] = String(emp.get("setor", ""))
					made.append(rm)
					u += int(sizes[i])
					if i < strip.size() - 1:
						for v in 3:
							var cl := fr.cell(u, v)
							if g.at(cl.x, cl.y) == C_ROOM:
								g.put(cl.x, cl.y, C_WALL)
						u += 1
				for rm: Room in made:
					_door_between(c, fi, floor_r, rm)
				_windows_all(c, fi, made)
				floor_r.rect = Rect2i(body.position.x, bz + 1, body.size.x, body.end.y - bz - 1)
		_windows_for(c, fi, floor_r, [S, N, E, W])
		# quem trabalha no andar: o quadro do setor vale por andar ocupado
		for jv: Array in sector.get("empregos", []):
			jobs[String(jv[0])] = int(jobs.get(String(jv[0]), 0)) + int(jv[1])
	var g0: Grid = c.grids[0]
	g0.put(body.position.x + body.size.x / 2, c.d - 1, C_MAIN)
	if not empresas.is_empty():
		jobs["porteiro"] = int(jobs.get("porteiro", 0)) + 2
		jobs["vigilante"] = int(jobs.get("vigilante", 0)) + 1
		for j: String in jobs:
			c.jobs.append({"job": j, "vagas": int(jobs[j])})
		c.hours = [6, 23]
		c.days = [1, 2, 3, 4, 5, 6]
	else:
		c.hours = [8, 19]
		c.days = [1, 2, 3, 4, 5]
	c.tags = ["escritorio"]


static func _company_at(empresas: Array, fi: int) -> Dictionary:
	for e: Dictionary in empresas:
		if fi >= int(e.get("de", 0)) and fi <= int(e.get("ate", -1)):
			return e
	return {}


static var _office_cfg_cache: Dictionary = {}


static func _office_cfg() -> Dictionary:
	if _office_cfg_cache.is_empty() and FileAccess.file_exists("res://data/world/escritorios.json"):
		_office_cfg_cache = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/escritorios.json"))
	return _office_cfg_cache


static func _warehouse(c: Ctx) -> void:
	c.kind = "comercio"
	c.nfl = 1
	c.grids.resize(1)
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var g: Grid = c.grids[0]
	g.ring(body)
	var main := c.add_room("galpao", "restrito", 0, body)
	if body.size.x >= 10 and body.size.y >= 8:
		var off := Rect2i(body.position.x, body.end.y - 4, 4, 4)
		for x in range(off.position.x, off.end.x + 1):
			g.put(x, off.position.y - 1, C_WALL)
		for z in range(off.position.y - 1, off.end.y):
			g.put(off.end.x, z, C_WALL)
		var o := c.add_room("escritorio_loja", "restrito", 0, off)
		_door_between(c, 0, main, o)
		main.rect = Rect2i(body.position.x, body.position.y, body.size.x, body.size.y - 5)
		_windows_for(c, 0, o, [S, W])
	var g0: Grid = c.grids[0]
	var dx := body.position.x + body.size.x / 2
	g0.put(dx, c.d - 1, C_MAIN)
	g0.put(dx - 1, c.d - 1, C_GATE)
	c.tags = ["galpao"]
	c.jobs = [{"job": "repositor", "vagas": 1}]
	c.hours = [7, 18]


static func _church(c: Ctx) -> void:
	c.kind = "comercio"
	c.nfl = 1
	c.grids.resize(1)
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var g: Grid = c.grids[0]
	g.ring(body)
	var nave := c.add_room("nave", "publico", 0, body)
	if body.size.y >= 10:
		var bz := body.position.y + 3
		for x in range(body.position.x, body.end.x):
			g.put(x, bz, C_WALL)
		var fr := Frame.new(Rect2i(body.position.x, body.position.y, body.size.x, 3), N)
		var sizes := _alloc(fr.U, [3.0, 1.0], [2, 1])
		if not sizes.is_empty():
			var a := _mk(c, 0, fr, {"tipo": "escritorio_loja"}, "restrito", 0, 0, sizes[0], 3)
			for v in 3:
				var cl := fr.cell(sizes[0], v)
				g.put(cl.x, cl.y, C_WALL)
			var b := _mk(c, 0, fr, {"tipo": "banheiro_publico"}, "publico", sizes[0] + 1, 0, sizes[1], 3)
			_door_between(c, 0, nave, a)
			_door_between(c, 0, nave, b)
		nave.rect = Rect2i(body.position.x, bz + 1, body.size.x, body.end.y - bz - 1)
	_windows_for(c, 0, nave, [E, W])
	c.grids[0].put(body.position.x + body.size.x / 2, c.d - 1, C_MAIN)
	c.tags = ["igreja"]
	c.hours = [7, 21]


# =================================================================== acabamentos e reformas

static func _finishes(c: Ctx) -> void:
	var ac: Dictionary = Furnisher._ints.get("acabamentos", {})
	var era: Dictionary = ac.get("epocas", {}).get(c.era, {})
	var reforms: Array = ac.get("reformas", [])
	# reformas por unidade: cada família mexeu na sua casa
	for u in c.units:
		var done: Array = []
		for rf: Dictionary in reforms:
			if c.year > int(rf.get("desde", 0)) and rf.has("classe") and not c.cls in rf["classe"]:
				continue
			var p := float(rf.get("p", 0.3)) * (1.0 if c.year < 2015 else 0.5)
			if String(rf["id"]) == "em_obra":
				p = float(rf.get("p", 0.05))
			if c.rng.randf() < p:
				done.append(String(rf["id"]))
		c.units[u]["reformas"] = done
		if "em_obra" in done:
			(c.units[u]["plano"] as HouseholdPlan).renovating = true
	var palette_seco: Array = era.get("seco", ["ceramica_bege"])
	var palette_mol: Array = era.get("molhado", ["ceramica_branca"])
	var palette_par: Array = era.get("parede", ["tinta_branca"])
	var palette_bar: Array = era.get("barrado", ["azulejo_branco"])
	var cls_seco: Array = ac.get("classe_seco", {}).get(c.cls, [])
	var cls_par: Array = ac.get("classe_parede", {}).get(c.cls, [])
	# cada unidade tem um piso "de origem" e uma cor de parede por cômodo
	var unit_floor := {}
	var unit_wet := {}
	var unit_bar := {}
	for rm: Room in c.rooms:
		var u := rm.unit
		var rf: Array = c.units.get(u, {}).get("reformas", [])
		if not unit_floor.has(u):
			var pool := palette_seco + cls_seco if c.rng.randf() < 0.5 else palette_seco
			unit_floor[u] = pool[c.rng.randi() % pool.size()]
			unit_wet[u] = palette_mol[c.rng.randi() % palette_mol.size()]
			unit_bar[u] = palette_bar[c.rng.randi() % palette_bar.size()]
		var f := {}
		if rm.ext:
			match rm.tipo:
				"jardim":
					f["piso"] = "grama"
				"garagem":
					f["piso"] = "cimento_quintal" if c.rng.randf() < 0.6 else "pedra_portuguesa"
				_:
					f["piso"] = "cimento_quintal" if _cls_i(c.cls) >= 2 else ("grama" if c.rng.randf() < 0.4 else "ceramica_rustica")
			rm.finish = f
			continue
		var wet := rm.tipo in WET
		f["piso"] = unit_wet[u] if wet else unit_floor[u]
		var walls_pool := palette_par + cls_par if not cls_par.is_empty() and c.rng.randf() < 0.6 else palette_par
		f["parede"] = walls_pool[c.rng.randi() % walls_pool.size()]
		if wet:
			f["barrado"] = {"sup": unit_bar[u], "altura": 2.85 if rm.tipo in ["banheiro", "lavabo", "banheiro_publico"] else 1.5}
			if rm.tipo in ["banheiro", "lavabo", "banheiro_publico"]:
				f["sem_rodape"] = true
		# rastro de reforma: piso novo só na sala, banheiro refeito
		if "piso_novo_sala" in rf and rm.tipo == "sala":
			f["piso"] = ["porcelanato", "porcelanato_grande", "laminado_claro"][c.rng.randi() % 3]
		if "banheiro_reformado" in rf and rm.tipo == "banheiro":
			f["piso"] = "porcelanato"
			f["barrado"] = {"sup": ["porcelanato_grande", "azulejo_metro", "pastilha_azul"][c.rng.randi() % 3], "altura": 2.85}
		if "pintura_nova" in rf and not wet:
			f["parede"] = ["tinta_off_white", "tinta_cinza_claro", "tinta_branca"][c.rng.randi() % 3]
		if "em_obra" in rf and c.rng.randf() < 0.35 and not wet:
			f["piso"] = "cimento_queimado"
			f["parede"] = "reboco_sem_pintura"
		# lojas e trabalho: piso e parede do programa
		var prog: Dictionary = Furnisher._ints.get("programas", {}).get(rm.shop, {}) if rm.shop != "" else {}
		if not prog.is_empty():
			f["piso"] = prog.get("piso", f["piso"])
			f["parede"] = prog.get("parede", f["parede"])
		match rm.tipo:
			"galpao", "estoque":
				f["piso"] = "piso_industrial"
				f["parede"] = "bloco_concreto" if c.rng.randf() < 0.5 else "tinta_cinza"
			"nave":
				f["piso"] = ["granilite", "ceramica_bege", "porcelanato"][c.rng.randi() % 3]
				f["parede"] = ["tinta_off_white", "tinta_branca", "tinta_azul_claro"][c.rng.randi() % 3]
			"open_space", "sala_reuniao", "diretoria", "recepcao":
				f["piso"] = ["carpete_cinza", "carpete_azul", "porcelanato", "piso_vinilico"][c.rng.randi() % 4]
				f["parede"] = ["tinta_off_white", "tinta_cinza_claro", "tinta_branca"][c.rng.randi() % 3]
			"hall", "corredor":
				if rm.unit == "comum":
					f["piso"] = ["granito_cinza", "granilite", "porcelanato", "ceramica_bege"][c.rng.randi() % 4]
		rm.finish = f


# =================================================================== saída

static func _to_def(c: Ctx) -> Dictionary:
	var chars := {}
	var comodos := {}
	var k := 0
	for rm: Room in c.rooms:
		var ch := String.chr(RC_BASE + k)
		k += 1
		chars[rm.id] = ch
		var rd := {"tipo": rm.tipo, "unidade": rm.unit}
		if rm.ext:
			rd["externo"] = true
		if rm.shop != "":
			rd["loja"] = rm.shop
		if rm.extra.has("empresa"):
			rd["empresa"] = rm.extra["empresa"]
			rd["setor"] = rm.extra["setor"]
		for key in rm.finish:
			rd[key] = rm.finish[key]
		var cr := _rd(c, rm.tipo)
		if cr.has("luz"):
			rd["luz"] = cr["luz"]
		comodos[ch] = rd
	var floors: Array = []
	for fi in c.nfl:
		var g: Grid = c.grids[fi]
		var rows: Array = []
		for z in c.d:
			var row := ""
			for x in c.w:
				var cd := g.at(x, z)
				if cd == C_ROOM:
					var r := g.rid(x, z)
					row += chars.get(r, "#")
				else:
					row += CODE_CH[cd]
			rows.append(row)
		floors.append(rows)
	var fac: Dictionary = (c.spec.get("fachada", {}) as Dictionary).duplicate()
	if not fac.has("parede"):
		fac["parede"] = ["reboco_creme", "reboco_branco", "reboco_terracota", "reboco_azul", "reboco_verde", "reboco_amarelo", "reboco_rosa", "reboco_salmao"][c.rng.randi() % 8]
	if not fac.has("tipo_telhado"):
		fac["tipo_telhado"] = "laje" if c.kind != "residencia" or c.rng.randf() < 0.4 else "telha"
	var fams := {}
	for u in c.units:
		fams[u] = (c.units[u]["plano"] as HouseholdPlan).to_dict()
		fams[u]["reformas"] = c.units[u].get("reformas", [])
	var out := {
		"id": String(c.spec.get("id", "gerado_%d" % int(c.spec.get("semente", 0)))),
		"nome": c.name if c.name != "" else _default_name(c),
		"tipo": c.kind,
		"andares": floors,
		"comodos": comodos,
		"mobilia": {},
		"mobilia_extra": c.extras,
		"escadas": c.stairs,
		"fachada": fac,
		"familias": fams,
		"gerado": {"semente": int(c.spec.get("semente", 0)), "epoca": c.era, "ano": c.year, "classe": c.cls, "uso": String(c.spec.get("uso", "casa"))},
	}
	if c.player_unit != "":
		out["unidade_jogador"] = c.player_unit
	if not c.jobs.is_empty():
		out["empregos"] = c.jobs
	if not c.hours.is_empty():
		out["horario"] = c.hours
	if not c.days.is_empty():
		out["dias"] = c.days
	if not c.tags.is_empty():
		out["tags"] = c.tags
	if not c.vehicles.is_empty():
		out["veiculos"] = c.vehicles
	for mk in c.extras_meta:
		out[mk] = c.extras_meta[mk]
	if c.cond_extra.has("predio"):
		out["gerado"]["predio"] = c.cond_extra["predio"]
		out["gerado"]["rede"] = c.cond_extra.get("rede", "")
	WorldCell.ARCHITECTURE.interior(out, c.spec)
	return out


static func _default_name(c: Ctx) -> String:
	match c.kind:
		"apartamentos":
			return "Edifício residencial"
		"comercio":
			return "Comércio"
		"escritorio":
			return "Edifício comercial"
		"escola":
			return "Escola"
		"saude":
			return "Unidade de saúde"
		"hotel":
			return "Hotel"
		"servico":
			return "Serviço público"
	return "Casa"


# =================================================================== assinatura (testes)

static func signature(def: Dictionary, unit := "") -> String:
	## Impressão digital de uma planta (ou de uma unidade): cômodos, paredes, acabamentos e móveis.
	## O teste de unicidade compara essas assinaturas.
	var parts: PackedStringArray = []
	var cm: Dictionary = def.get("comodos", {})
	for fl in def.get("andares", []):
		for row in fl:
			var s := ""
			for ch in String(row):
				if cm.has(ch):
					var rd: Dictionary = cm[ch]
					if unit != "" and String(rd.get("unidade", "")) != unit:
						s += "."
						continue
					s += String(rd.get("tipo", "?")).substr(0, 2)
				else:
					s += ch if unit == "" else "."
			parts.append(s)
	for e in def.get("mobilia_extra", []):
		parts.append("%s@%.1f,%.1f" % [e["obj"], float(e["at"][0]), float(e["at"][1])])
	return str(hash("|".join(parts)))
