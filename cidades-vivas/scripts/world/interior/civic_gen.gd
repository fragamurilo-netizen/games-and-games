class_name CivicGen
extends RefCounted
## Plantas dos prédios de serviço e das variações de prédio residencial (cap. 14.7, 23 e 45):
## escola, creche, faculdade, posto de saúde, UPA, hospital, bombeiros, delegacia, base e batalhão
## da PM, hotel, pousada, supermercado, atacarejo, prédio de salas comerciais, prédio de kitnets e
## prédio de alto padrão. Usa o mesmo contexto do InteriorGen (grade, cômodos, unidades) e deixa
## a mobília para o Furnisher, pelas regras de data/interiors/*.servicos.json.
##
## Quase tudo sai de um esqueleto só: um corredor no meio do lado comprido e duas faixas de salas,
## uma de cada lado. O porte vem do tamanho real do prédio no mapa; o padrão (público, particular,
## simples, luxo) vem da classe do bairro. Cada prédio sorteia a ordem, a largura e a mistura das
## salas pela própria semente, então duas escolas do mesmo tamanho nunca saem iguais.

const USOS := ["escola", "creche", "faculdade", "posto_saude", "upa", "hospital", "bombeiros", "delegacia",
	"base_policia", "batalhao", "hotel", "pousada", "supermercado", "atacarejo", "salas_comerciais",
	"kitnets", "apartamentos_alto", "rodoviaria", "aeroporto", "boxes", "torre_controle", "arquibancada",
	"centro_medico", "bilheteria", "veterinaria", "hangar", "recepcao_camping", "banheiros_camping"]

const C_VOID := InteriorGen.C_VOID
const C_ROOM := InteriorGen.C_ROOM
const C_WALL := InteriorGen.C_WALL
const C_DOOR := InteriorGen.C_DOOR
const C_MAIN := InteriorGen.C_MAIN
const C_WIN := InteriorGen.C_WIN
const C_BASC := InteriorGen.C_BASC
const C_VIT := InteriorGen.C_VIT
const C_MURO := InteriorGen.C_MURO
const C_GATE := InteriorGen.C_GATE
const C_HOLE := InteriorGen.C_HOLE
const C_GRADE := InteriorGen.C_GRADE

const SALAS_TENANTS := ["sala_advocacia", "sala_contabilidade", "sala_dentista", "sala_psicologia", "sala_imobiliaria",
	"sala_medica", "sala_estetica", "sala_seguros", "sala_engenharia", "sala_despachante"]


static func handles(uso: String) -> bool:
	return uso in USOS


# =================================================================== esqueleto: corredor e faixas

class CPlan:
	var fr: InteriorGen.Frame
	var body := Rect2i()
	var a := 0                 ## faixa A: v de 0 a a-1 (frente, ou lado direito quando o prédio é fundo)
	var b := 0                 ## faixa B: v de a+cw+2 até V-1
	var cw := 2
	var along_x := true
	var stair: Array = []      ## células da escada (iguais em todo andar)
	var stair_dir := "N"
	var well := Vector2i(-1, 0)  ## caixa de escada na faixa A: u inicial e largura
	var well_top_u := -1
	var well_band := 0

	func band_range(which: int) -> Vector2i:
		## u inicial e comprimento livres na faixa (a caixa de escada e a parede dela ficam de fora)
		if which != well_band or well.x < 0:
			return Vector2i(0, fr.U)
		if well.x == 0:
			return Vector2i(well.y + 1, fr.U - well.y - 1)
		return Vector2i(0, fr.U - well.y - 1)

	func v_b() -> int:
		return a + cw + 2


static func _plan(c: InteriorGen.Ctx, cw: int, single := false) -> CPlan:
	var p := CPlan.new()
	p.body = Rect2i(1, 1, c.w - 2, c.d - 2)
	p.along_x = p.body.size.x >= p.body.size.y
	p.fr = InteriorGen.Frame.new(p.body, InteriorGen.S if p.along_x else InteriorGen.E)
	p.cw = cw
	var V := p.fr.V
	if single or V < cw + 2 + 7:
		p.a = maxi(2, V - cw - 1)
		p.b = 0
		p.cw = V - p.a - 1
	else:
		p.a = (V - cw - 2) / 2
		# a faixa da frente fica um pouco maior quando o prédio é fundo (salas de frente para a rua)
		if V - cw - 2 - p.a >= p.a + 2 and c.rng.randf() < 0.5:
			p.a += 1
		p.b = V - cw - 2 - p.a
	var U := p.fr.U
	if c.nfl > 1 and U >= 8:
		# escada enclausurada numa ponta da faixa A: 7 células ao longo do corredor (pé, 5 degraus,
		# topo) encostadas na parede dele, com a fileira de trás livre para dar a volta no andar de cima
		# prédio fundo: a recepção fica na ponta da rua (u = 0), então a escada vai para o fundo
		var from_end := c.rng.randf() < 0.5 or not p.along_x
		p.well = Vector2i(U - 7 if from_end else 0, 7)
		# na faixa de trás quando ela existe (a da frente fica para recepção e salas de atendimento)
		p.well_band = 1 if p.b >= 2 else 0
		for k in 5:
			var u := (U - 2 - k) if from_end else (1 + k)
			p.stair.append(_ck(p, p.well_band, u, 0))
		var dv: Vector2i = p.stair[1] - p.stair[0]
		p.stair_dir = "E" if dv.x > 0 else ("W" if dv.x < 0 else ("S" if dv.y > 0 else "N"))
		p.well_top_u = (U - 7) if from_end else 6
	return p


static func _floor(c: InteriorGen.Ctx, fi: int, p: CPlan, items_a: Array, items_b: Array, corr_tipo := "circulacao", corr_unit := "publico") -> Dictionary:
	var g: InteriorGen.Grid = c.grids[fi]
	var fr := p.fr
	g.ring(p.body)
	var corr := c.add_room(corr_tipo, corr_unit, fi, fr.rect(0, p.a + 1, fr.U, p.cw))
	for u in fr.U:
		var ca := fr.cell(u, p.a)
		g.put(ca.x, ca.y, C_WALL)
		if p.b > 0:
			var cb := fr.cell(u, p.a + p.cw + 1)
			g.put(cb.x, cb.y, C_WALL)
	_well(c, fi, p, corr_unit)
	var made_a := _band(c, fi, p, corr, items_a, 0)
	var made_b := _band(c, fi, p, corr, items_b, 1)
	_win_room(c, fi, corr, 4)
	return {"corr": corr, "a": made_a, "b": made_b}


static func _well(c: InteriorGen.Ctx, fi: int, p: CPlan, unit: String) -> void:
	## Caixa de escada: cômodo próprio, porta para o corredor no lado do topo, buraco nos andares
	## de cima e a escada que sobe (o pé fica na ponta da caixa, como o nav.gd espera).
	if p.well.x < 0:
		return
	var g: InteriorGen.Grid = c.grids[fi]
	var wb := p.well_band
	var depth := p.a if wb == 0 else p.b
	var rm := c.add_room("escada", unit, fi, _rk(p, wb, p.well.x, p.well.y, 0, depth))
	var wu := p.well.x + p.well.y if p.well.x == 0 else p.well.x - 1
	for k in depth:
		var cl := _ck(p, wb, wu, k)
		g.put(cl.x, cl.y, C_WALL)
	var dc := _ck(p, wb, p.well_top_u, -1)
	g.put(dc.x, dc.y, C_DOOR)
	var s0: Vector2i = p.stair[0]
	if fi < c.nfl - 1:
		c.stairs.append({"andar": fi, "de": [s0.x, s0.y], "dir": p.stair_dir, "comp": 5, "larg": 0.95})
	if fi > 0:
		for cl: Vector2i in p.stair:
			g.put(cl.x, cl.y, C_HOLE)
	_win_room(c, fi, rm, 4)


static func _fit(fixed: Array, filler: Dictionary, total: int, max_fill := 99) -> Array:
	## Itens fixos e, no que sobrar, cópias do item de enchimento (salas de aula, quartos...).
	var used := 0
	for it: Dictionary in fixed:
		used += int(it.get("w", 4)) + 1
	var out := fixed.duplicate()
	var k := 0
	var fw := int(filler.get("w", 4))
	while used + fw + 1 <= total + 1 and k < max_fill:
		out.append(filler.duplicate())
		used += fw + 1
		k += 1
	return out


static func _band(c: InteriorGen.Ctx, fi: int, p: CPlan, corr: InteriorGen.Room, items: Array, which: int) -> Array:
	var depth := p.a if which == 0 else p.b
	if depth <= 0 or items.is_empty():
		return []
	var g: InteriorGen.Grid = c.grids[fi]
	var fr := p.fr
	var list := items.duplicate()
	var sizes: Array = []
	var br := p.band_range(which)
	while not list.is_empty():
		var wants: Array = []
		var mins: Array = []
		for it: Dictionary in list:
			wants.append(float(it.get("w", 4)) * (0.85 + c.rng.randf() * 0.3))
			mins.append(mini(int(it.get("min", 2)), br.y))
		sizes = InteriorGen._alloc(br.y, wants, mins)
		if not sizes.is_empty():
			break
		# não coube: sai o item de menor prioridade (o último que não é obrigatório)
		var drop := list.size() - 1
		for i in range(list.size() - 1, -1, -1):
			if not (list[i] as Dictionary).get("fixo", false):
				drop = i
				break
		list.remove_at(drop)
	var made: Array = []
	var u := br.x
	var prev: InteriorGen.Room = null
	for i in list.size():
		var it: Dictionary = list[i]
		var du: int = sizes[i]
		var rooms := _item(c, fi, p, corr, it, u, du, which, prev)
		if not rooms.is_empty():
			prev = rooms[0]
		made.append_array(rooms)
		u += du
		if i < list.size() - 1:
			var v0 := 0 if which == 0 else p.v_b()
			for k in depth:
				var cl := fr.cell(u, v0 + k)
				g.put(cl.x, cl.y, C_WALL)
			u += 1
	return made


static func _rk(p: CPlan, which: int, u0: int, du: int, k0: int, dk: int) -> Rect2i:
	## Retângulo na faixa medido a partir do corredor: k = 0 é a fileira encostada nele.
	if which == 0:
		return p.fr.rect(u0, p.a - k0 - dk, du, dk)
	return p.fr.rect(u0, p.v_b() + k0, du, dk)


static func _ck(p: CPlan, which: int, u: int, k: int) -> Vector2i:
	if which == 0:
		return p.fr.cell(u, p.a - 1 - k)
	return p.fr.cell(u, p.v_b() + k)


static func _item(c: InteriorGen.Ctx, fi: int, p: CPlan, corr: InteriorGen.Room, it: Dictionary, u0: int, du: int, which: int, prev: InteriorGen.Room) -> Array:
	var g: InteriorGen.Grid = c.grids[fi]
	var depth := p.a if which == 0 else p.b
	var unit := String(it.get("unit", "publico"))
	var out: Array = []
	var suite := String(it.get("suite", ""))
	var bw := 2 if du < 6 else 3
	var bd := 2 if depth < 7 else 3
	if suite != "" and du >= bw + 2 and depth >= bd + 3:
		# quarto com banheiro e entradinha: banheiro no canto do corredor, quarto do lado da janela
		var main := c.add_room(String(it["tipo"]), unit, fi, _rk(p, which, u0, du, bd + 1, depth - bd - 1))
		var bath := c.add_room(suite, unit, fi, _rk(p, which, u0, bw, 0, bd))
		var hall := c.add_room("entrada", unit, fi, _rk(p, which, u0 + bw + 1, du - bw - 1, 0, bd))
		for uu in range(u0, u0 + du):
			var cl := _ck(p, which, uu, bd)
			g.put(cl.x, cl.y, C_WALL)
		for k in bd:
			var cl := _ck(p, which, u0 + bw, k)
			g.put(cl.x, cl.y, C_WALL)
		# a divisa com o vizinho já vira parede agora (a porta da entradinha pode precisar dela)
		if u0 + du < p.fr.U:
			for k in depth:
				var cl := _ck(p, which, u0 + du, k)
				g.put(cl.x, cl.y, C_WALL)
		_copy_extra(main, it)
		if not InteriorGen._door_between(c, fi, corr, hall):
			# entradinha estreita perto de outra porta: abre no meio dela mesmo assim
			var cl := _ck(p, which, u0 + bw + 1 + (du - bw - 1) / 2, -1)
			if g.at(cl.x, cl.y) == C_WALL:
				g.put(cl.x, cl.y, C_DOOR)
		InteriorGen._door_between(c, fi, hall, main)
		InteriorGen._door_between(c, fi, hall, bath)
		main.parent = hall.id
		hall.parent = corr.id
		bath.parent = hall.id
		_win_room(c, fi, main, int(it.get("janelas", 2)))
		_win_room(c, fi, bath, 99, true)
		out = [main, bath, hall]
		return out
	var rm := c.add_room(String(it["tipo"]), unit, fi, _rk(p, which, u0, du, 0, depth))
	_copy_extra(rm, it)
	out.append(rm)
	if it.get("grade", false):
		# cela: grade de ferro no lado do corredor, porta de barras no meio
		var mid := u0 + du / 2
		for uu in range(u0, u0 + du):
			var cl := _ck(p, which, uu, -1)
			g.put(cl.x, cl.y, C_DOOR if uu == mid else C_GRADE)
		rm.parent = corr.id
	elif it.get("liga_anterior", false) and prev != null:
		InteriorGen._door_between(c, fi, prev, rm)
		rm.parent = prev.id
		if it.get("tambem_corredor", false):
			InteriorGen._door_between(c, fi, corr, rm)
	else:
		if not InteriorGen._door_between(c, fi, corr, rm):
			var cl := _ck(p, which, u0 + du / 2, -1)
			if g.at(cl.x, cl.y) == C_WALL or g.at(cl.x, cl.y) == C_MURO:
				g.put(cl.x, cl.y, C_DOOR)
		rm.parent = corr.id
		if it.get("dupla", false) and du >= 6:
			InteriorGen._door_between(c, fi, corr, rm)
	var every := int(it.get("janelas", 2))
	if every > 0:
		_win_room(c, fi, rm, every)
	return out


static func _copy_extra(rm: InteriorGen.Room, it: Dictionary) -> void:
	if it.has("loja"):
		rm.shop = String(it["loja"])
	for k in ["leitos", "papel", "programa"]:
		if it.has(k):
			rm.extra[k] = it[k]


static func _win_room(c: InteriorGen.Ctx, fi: int, rm: InteriorGen.Room, every: int, single := false) -> void:
	## Janelas em fileira nas paredes de fora (uma a cada `every` células), como nos prédios
	## públicos de verdade; banheiro ganha só um basculante.
	var g: InteriorGen.Grid = c.grids[fi]
	var need := String(InteriorGen._rd(c, rm.tipo).get("janela", "sim"))
	if need == "nao":
		return
	for sd: int in [InteriorGen.S, InteriorGen.N, InteriorGen.E, InteriorGen.W]:
		var cells := InteriorGen._edge_cells(c, fi, rm, sd)
		if cells.is_empty():
			continue
		if need == "basculante" or single:
			var cl: Vector2i = cells[cells.size() / 2]
			if g.at(cl.x, cl.y) == C_WALL:
				g.put(cl.x, cl.y, C_BASC)
			return
		var off := (cells.size() % every) / 2 if every < cells.size() else cells.size() / 2
		for i in cells.size():
			if (i - off) % every != 0 or i == 0 and cells.size() > 2 or i == cells.size() - 1 and cells.size() > 2:
				continue
			var cl: Vector2i = cells[i]
			if g.at(cl.x, cl.y) == C_WALL:
				g.put(cl.x, cl.y, C_WIN)


static func _front(p: CPlan, lobby: Dictionary, others: Array, rng: RandomNumberGenerator) -> Array:
	## Faixa da frente com a recepção: no meio quando o corredor corre paralelo à rua, na ponta
	## da frente quando o prédio é fundo.
	lobby["fixo"] = true
	if not p.along_x:
		return [lobby] + others
	var left: Array = []
	var right: Array = []
	for i in others.size():
		if i % 2 == (0 if rng.randf() < 0.5 else 1):
			left.append(others[i])
		else:
			right.append(others[i])
	left.reverse()
	return left + [lobby] + right


static func _main_door(c: InteriorGen.Ctx, lobby: InteriorGen.Room, wide := false) -> void:
	var g: InteriorGen.Grid = c.grids[0]
	var cells := InteriorGen._edge_cells(c, 0, lobby, InteriorGen.S)
	if cells.is_empty():
		return
	var mid := cells.size() / 2
	var cl: Vector2i = cells[mid]
	g.put(cl.x, cl.y, C_MAIN)
	if wide and cells.size() >= 4:
		var c2: Vector2i = cells[mid - 1]
		g.put(c2.x, c2.y, C_DOOR)
	# vidro dos dois lados da porta em prédio público com recepção grande
	for k in [mid - 2, mid + 1] if wide else []:
		if k >= 0 and k < cells.size():
			var cv: Vector2i = cells[k]
			if g.at(cv.x, cv.y) == C_WALL or g.at(cv.x, cv.y) == C_WIN:
				g.put(cv.x, cv.y, C_VIT)


static func _lobby_of(made: Array, tipo: String) -> InteriorGen.Room:
	for rm: InteriorGen.Room in made:
		if rm.tipo == tipo:
			return rm
	return null


static func _pick(c: InteriorGen.Ctx, arr: Array) -> Variant:
	return arr[c.rng.randi() % arr.size()]


static func _shuffle(c: InteriorGen.Ctx, arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := c.rng.randi() % (i + 1)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


static func _it(tipo: String, w: int, mn := 2, extra := {}) -> Dictionary:
	var d := {"tipo": tipo, "w": w, "min": mn}
	d.merge(extra)
	return d


static func _rich(c: InteriorGen.Ctx) -> bool:
	return c.cls == "A" or c.cls == "B"


# =================================================================== entrada

static func build(c: InteriorGen.Ctx, uso: String) -> void:
	c.cond_extra["predio"] = uso
	c.cond_extra["rede"] = String(c.spec.get("rede", "particular" if _rich(c) else "publica"))
	match uso:
		"escola", "faculdade":
			_school(c, uso)
		"creche":
			_creche(c)
		"posto_saude":
			_posto(c)
		"upa":
			_upa(c)
		"hospital":
			_hospital(c)
		"bombeiros":
			_bombeiros(c)
		"delegacia":
			_delegacia(c)
		"base_policia":
			_base_policia(c)
		"batalhao":
			_batalhao(c)
		"hotel":
			_hotel(c)
		"pousada":
			_pousada(c)
		"supermercado", "atacarejo":
			_market(c, uso)
		"salas_comerciais":
			_salas(c)
		"kitnets":
			_kitnets(c)
		"apartamentos_alto":
			_apartamentos_alto(c)
		"rodoviaria":
			_rodoviaria(c)
		"aeroporto":
			_aeroporto(c)
		"boxes":
			_boxes(c)
		"torre_controle":
			_control_tower(c)
		"arquibancada":
			_grandstand(c)
		"centro_medico":
			_track_medical(c)
		"bilheteria":
			_ticket_office(c)
		"veterinaria":
			_vet_hospital(c)
		"hangar":
			_hangar(c)
		"recepcao_camping":
			_camp_reception(c)
		"banheiros_camping":
			_camp_baths(c)


static func _wc_pair(c: InteriorGen.Ctx, unit := "publico") -> Array:
	return [_it("banheiro_publico", 3, 2, {"unit": unit, "janelas": 0}), _it("banheiro_publico", 3, 2, {"unit": unit, "janelas": 0})]


# =================================================================== escola e faculdade

static func _school(c: InteriorGen.Ctx, uso: String) -> void:
	c.kind = "escola"
	var rede := String(c.cond_extra["rede"])
	var faculdade := uso == "faculdade"
	var p := _plan(c, 3 if c.d >= 18 else 2)
	var aula_w := 7 if rede == "publica" else 6
	var aula := _it("sala_aula", aula_w, 5, {"janelas": 2, "dupla": true})
	if faculdade:
		aula = _it("sala_aula_faculdade", 8, 6, {"janelas": 2, "dupla": true})
	var classes := 0
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("recepcao", 6, 4, {"unit": "publico"})
			var adm: Array = [_it("secretaria", 5, 3, {"unit": "restrito"}), _it("diretoria", 4, 3, {"unit": "restrito"}),
				_it("sala_professores", 6, 4, {"unit": "restrito"})]
			if c.w >= 40:
				adm.append(_it("coordenacao", 4, 3, {"unit": "restrito"}))
			adm = _shuffle(c, adm)
			fa = _front(p, lobby, adm + _wc_pair(c), c.rng)
			fb = [_it("cozinha_industrial", 5, 3, {"unit": "restrito", "janelas": 2}), _it("refeitorio", 10, 6, {"liga_anterior": true, "tambem_corredor": true, "dupla": true}),
				_it("estoque", 3, 2, {"unit": "restrito", "janelas": 0})]
			if faculdade:
				fb = [_it("cozinha_industrial", 4, 3, {"unit": "restrito"}), _it("cantina", 9, 6, {"liga_anterior": true, "tambem_corredor": true})]
			var extra_b := [_it("biblioteca", 9, 6, {"dupla": true}), _it("almoxarifado", 3, 2, {"unit": "restrito", "janelas": 0})]
			if rede == "particular" or faculdade:
				extra_b.append(_it("auditorio", 12, 8, {"janelas": 0, "dupla": true}))
			if c.nfl == 1:
				# escola térrea (pequena, de bairro ou da roça): as salas de aula vêm antes da biblioteca,
				# e a primeira não sai nunca
				var a1 := aula.duplicate()
				a1["fixo"] = true
				var reserve := 10 if p.fr.U >= 44 else 0
				fb = _fit(fb + [a1], aula, p.fr.U - reserve, 8)
				fa = _fit(fa, aula, p.fr.U, 3)
				if reserve > 0:
					fb = fb + extra_b
			else:
				fb = fb + _shuffle(c, extra_b)
				fb = _fit(fb, aula, p.fr.U - 0, 3)
		else:
			var specials: Array = []
			if fi == 1:
				specials.append(_it("sala_informatica", 7, 5, {"dupla": true}))
				specials.append(_it("laboratorio", 7 if not faculdade else 9, 5))
				if rede == "particular" and not faculdade:
					specials.append(_it("sala_artes", 6, 4))
			if fi == 2 and faculdade:
				specials.append(_it("laboratorio", 9, 6))
				specials.append(_it("sala_reuniao", 5, 3, {"unit": "restrito"}))
			var wcs := _wc_pair(c)
			fa = _fit(_shuffle(c, wcs), aula, p.fr.U)
			fb = _fit(_shuffle(c, specials), aula, p.fr.U)
		var made := _floor(c, fi, p, fa, fb, "circulacao")
		for rm: InteriorGen.Room in made["a"] + made["b"]:
			if rm.tipo.begins_with("sala_aula"):
				classes += 1
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao")
			if lb:
				_main_door(c, lb, true)
	c.tags = ["escola", "faculdade" if faculdade else rede]
	c.hours = [7, 22] if faculdade or c.cls in ["C", "D", "E"] else [7, 18]
	c.days = [1, 2, 3, 4, 5]
	var prof := maxi(2, classes)
	c.jobs = [{"job": "diretor_escola", "vagas": 1}, {"job": "professor", "vagas": prof}, {"job": "secretario_escolar", "vagas": 1 + classes / 8},
		{"job": "merendeira", "vagas": 1 + classes / 10}, {"job": "inspetor_escolar", "vagas": 1 + classes / 8}, {"job": "servente", "vagas": 1 + classes / 6}]
	if faculdade:
		c.jobs = [{"job": "professor_universitario", "vagas": prof}, {"job": "secretario_escolar", "vagas": 2}, {"job": "bibliotecario", "vagas": 1}, {"job": "servente", "vagas": 2}]
	c.cond_extra["porte"] = "grande" if classes >= 14 else ("medio" if classes >= 7 else "pequeno")


static func _creche(c: InteriorGen.Ctx) -> void:
	c.kind = "escola"
	var p := _plan(c, 2, c.d < 14)
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("recepcao", 4, 3)
			fa = _front(p, lobby, _shuffle(c, [_it("diretoria", 3, 2, {"unit": "restrito"}), _it("bercario", 6, 4), _it("fraldario", 3, 2, {"liga_anterior": true})]), c.rng)
			fb = [_it("cozinha_industrial", 4, 3, {"unit": "restrito"}), _it("refeitorio", 6, 4, {"liga_anterior": true, "tambem_corredor": true}), _it("banheiro_infantil", 3, 2, {"janelas": 0})]
			var s1 := _it("sala_infantil", 5, 4, {"fixo": true})
			fb = _fit(fb + [s1], _it("sala_infantil", 5, 4), p.fr.U, 3)
		else:
			fa = _fit([_it("banheiro_infantil", 3, 2, {"janelas": 0})], _it("sala_infantil", 5, 4), p.fr.U, 4)
			fb = _fit([_it("sala_professores", 4, 3, {"unit": "restrito"})], _it("sala_infantil", 5, 4), p.fr.U, 3)
		var made := _floor(c, fi, p, fa, fb if p.b > 0 else [], "circulacao")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao")
			if lb:
				_main_door(c, lb)
	c.tags = ["escola", "creche"]
	c.hours = [7, 18]
	c.days = [1, 2, 3, 4, 5]
	c.jobs = [{"job": "diretor_escola", "vagas": 1}, {"job": "educadora_infantil", "vagas": 4}, {"job": "merendeira", "vagas": 1}, {"job": "servente", "vagas": 1}]


# =================================================================== saúde

static func _posto(c: InteriorGen.Ctx) -> void:
	c.kind = "saude"
	var p := _plan(c, 2)
	var cons := _it("consultorio", 3, 3, {"unit": "restrito"})
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("recepcao_saude", 7, 4)
			fa = _front(p, lobby, _shuffle(c, [_it("sala_vacina", 4, 3), _it("farmacia_posto", 4, 3, {"unit": "restrito"}), _it("curativo", 3, 3)]), c.rng)
			# o primeiro consultório não sai nunca, mesmo no posto pequeno
			var c1 := cons.duplicate()
			c1["fixo"] = true
			fb = [c1] + _shuffle(c, [_it("consultorio_odonto", 4, 3, {"unit": "restrito"}), _it("copa", 3, 2, {"unit": "restrito"})] + _wc_pair(c))
			fb = _fit(fb, cons, p.fr.U, 6)
		else:
			fa = _fit([_it("administracao", 5, 3, {"unit": "restrito"}), _it("sala_reuniao", 5, 3, {"unit": "restrito"})], cons, p.fr.U, 4)
			fb = _fit([_it("banheiro_publico", 3, 2, {"janelas": 0})], cons, p.fr.U, 5)
		var made := _floor(c, fi, p, fa, fb, "circulacao")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao_saude")
			if lb:
				_main_door(c, lb, true)
	c.tags = ["saude", "posto_saude", "sus"]
	c.hours = [7, 19]
	c.days = [1, 2, 3, 4, 5]
	c.jobs = [{"job": "medico", "vagas": 2}, {"job": "enfermeiro", "vagas": 2}, {"job": "tecnico_enfermagem", "vagas": 3}, {"job": "dentista", "vagas": 1},
		{"job": "recepcionista_saude", "vagas": 2}, {"job": "agente_saude", "vagas": 3}]


static func _upa(c: InteriorGen.Ctx) -> void:
	c.kind = "saude"
	var p := _plan(c, 3 if c.d >= 18 else 2)
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("recepcao_saude", 8, 5)
			fa = _front(p, lobby, _shuffle(c, [_it("triagem", 3, 3, {"unit": "restrito"}), _it("consultorio", 3, 3, {"unit": "restrito"}),
				_it("consultorio", 3, 3, {"unit": "restrito"}), _it("raio_x", 5, 4, {"unit": "restrito", "janelas": 0})] + _wc_pair(c)), c.rng)
			fb = [_it("sala_emergencia", 8, 5, {"unit": "restrito", "dupla": true}), _it("observacao", 10, 6, {"unit": "restrito", "dupla": true}),
				_it("farmacia_posto", 4, 3, {"unit": "restrito"}), _it("repouso_plantao", 4, 3, {"unit": "restrito"}), _it("copa", 3, 2, {"unit": "restrito"}),
				_it("expurgo", 2, 2, {"unit": "restrito", "janelas": 0})]
		else:
			fa = [_it("administracao", 6, 3, {"unit": "restrito"}), _it("repouso_plantao", 5, 3, {"unit": "restrito"}), _it("vestiario", 4, 3, {"unit": "restrito"})]
			fb = _fit([_it("rouparia", 3, 2, {"unit": "restrito"})], _it("observacao", 8, 5, {"unit": "restrito"}), p.fr.U, 3)
		var made := _floor(c, fi, p, fa, fb, "circulacao_saude")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao_saude")
			if lb:
				_main_door(c, lb, true)
	c.tags = ["saude", "upa", "sus", "emergencia"]
	c.hours = []
	c.jobs = [{"job": "medico", "vagas": 3}, {"job": "medico_noite", "vagas": 2}, {"job": "enfermeiro", "vagas": 3}, {"job": "tecnico_enfermagem", "vagas": 5},
		{"job": "recepcionista_saude", "vagas": 2}, {"job": "socorrista", "vagas": 2}, {"job": "seguranca", "vagas": 1}]


static func _hospital(c: InteriorGen.Ctx) -> void:
	c.kind = "saude"
	var rede := String(c.cond_extra["rede"])
	var p := _plan(c, 3 if c.d >= 18 else 2)
	var ward := _it("enfermaria", 5, 4, {"unit": "restrito", "suite": "banheiro"})
	if rede == "particular":
		ward = _it("quarto_internacao", 4, 4, {"unit": "restrito", "suite": "banheiro"})
	var beds := 0
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0 and c.nfl == 1:
			# hospital térreo (cidade pequena): pronto-socorro, centro cirúrgico e enfermarias no mesmo piso
			var lobby1 := _it("recepcao_saude", 7, 4)
			fa = _front(p, lobby1, _shuffle(c, [_it("pronto_socorro", 8, 5, {"unit": "restrito", "dupla": true, "fixo": true}), _it("triagem", 3, 3, {"unit": "restrito"}),
				_it("farmacia_posto", 3, 3, {"unit": "restrito"}), _it("posto_enfermagem", 3, 3, {"unit": "restrito"})] + _wc_pair(c)), c.rng)
			fb = _fit([_it("preparo_cirurgico", 3, 2, {"unit": "restrito", "janelas": 0, "fixo": true}),
				_it("centro_cirurgico", 6, 5, {"unit": "restrito", "liga_anterior": true, "janelas": 0, "fixo": true}),
				_it("raio_x", 4, 3, {"unit": "restrito", "janelas": 0}), _it("cozinha_industrial", 4, 3, {"unit": "restrito"}),
				_it("expurgo", 2, 2, {"unit": "restrito", "janelas": 0})], ward, p.fr.U, 8)
		elif fi == 0:
			var lobby := _it("recepcao_saude", 9, 5)
			fa = _front(p, lobby, _shuffle(c, [_it("pronto_socorro", 9, 6, {"unit": "restrito", "dupla": true}), _it("triagem", 3, 3, {"unit": "restrito"}),
				_it("consultorio", 3, 3, {"unit": "restrito"}), _it("farmacia_posto", 4, 3, {"unit": "restrito"})] + _wc_pair(c)), c.rng)
			fb = [_it("raio_x", 5, 4, {"unit": "restrito", "janelas": 0}), _it("sala_emergencia", 7, 5, {"unit": "restrito"}),
				_it("cozinha_industrial", 5, 3, {"unit": "restrito"}), _it("refeitorio", 7, 4, {"unit": "restrito", "liga_anterior": true, "tambem_corredor": true}),
				_it("administracao", 5, 3, {"unit": "restrito"}), _it("elevador", 2, 2, {"unit": "comum", "janelas": 0})]
		elif fi == 1:
			fa = [_it("preparo_cirurgico", 3, 2, {"unit": "restrito", "janelas": 0}), _it("centro_cirurgico", 6, 5, {"unit": "restrito", "liga_anterior": true, "janelas": 0}),
				_it("centro_cirurgico", 6, 5, {"unit": "restrito", "janelas": 0}), _it("uti", 12, 7, {"unit": "restrito", "dupla": true}),
				_it("vestiario", 4, 3, {"unit": "restrito"})]
			fb = _fit([_it("elevador", 2, 2, {"unit": "comum", "janelas": 0}), _it("posto_enfermagem", 4, 3, {"unit": "restrito"}), _it("expurgo", 2, 2, {"unit": "restrito", "janelas": 0})], ward, p.fr.U)
		else:
			fa = _fit([_it("posto_enfermagem", 4, 3, {"unit": "restrito"}), _it("rouparia", 2, 2, {"unit": "restrito", "janelas": 0})], ward, p.fr.U)
			fb = _fit([_it("elevador", 2, 2, {"unit": "comum", "janelas": 0}), _it("repouso_plantao", 4, 3, {"unit": "restrito"}), _it("expurgo", 2, 2, {"unit": "restrito", "janelas": 0})], ward, p.fr.U)
		var made := _floor(c, fi, p, fa, fb, "circulacao_saude")
		for rm: InteriorGen.Room in made["a"] + made["b"]:
			if rm.tipo in ["enfermaria", "quarto_internacao", "uti", "observacao"]:
				beds += 1
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao_saude")
			if lb:
				_main_door(c, lb, true)
	c.tags = ["saude", "hospital", "emergencia", rede]
	if rede == "publica":
		c.tags.append("sus")
	c.hours = []
	c.jobs = [{"job": "medico", "vagas": 3 + beds / 3}, {"job": "medico_noite", "vagas": 2 + beds / 5}, {"job": "enfermeiro", "vagas": 2 + beds / 3},
		{"job": "tecnico_enfermagem", "vagas": 4 + beds / 2}, {"job": "recepcionista_saude", "vagas": 2}, {"job": "cozinheiro", "vagas": 2}, {"job": "seguranca", "vagas": 2},
		{"job": "servente", "vagas": 2 + beds / 4}]
	c.cond_extra["porte"] = "grande" if beds >= 12 else "medio"


# =================================================================== bombeiros e polícia

static func _garage_front(c: InteriorGen.Ctx, rm: InteriorGen.Room, vehicle: String, n: int) -> void:
	## Portões largos na frente da garagem e as viaturas paradas na calçada, de frente para a rua.
	var g: InteriorGen.Grid = c.grids[0]
	var cells := InteriorGen._edge_cells(c, 0, rm, InteriorGen.S)
	if cells.is_empty():
		return
	var bays := clampi(cells.size() / 4, 1, maxi(1, n))
	var span := cells.size() / bays
	for k in bays:
		var c0 := k * span + (span - 3) / 2
		for j in 3:
			var i := c0 + j
			if i >= 0 and i < cells.size():
				var cl: Vector2i = cells[i]
				g.put(cl.x, cl.y, C_DOOR)
		var mid: Vector2i = cells[clampi(c0 + 1, 0, cells.size() - 1)]
		c.vehicles.append({"modelo": vehicle, "at": [float(mid.x) + 0.5, float(c.d) + 4.0], "rot": 180.0})


static func _bombeiros(c: InteriorGen.Ctx) -> void:
	c.kind = "servico"
	var p := _plan(c, 2)
	var big := c.w >= 18
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var bays := clampi((p.fr.U - 6) / 5, 1, 4)
			fa = [_it("recepcao", 3, 3, {"fixo": true}), _it("garagem_viaturas", 5 * bays, 5, {"unit": "restrito", "janelas": 0, "fixo": true})]
			if not p.along_x:
				fa = [_it("garagem_viaturas", 5 * bays, 5, {"unit": "restrito", "janelas": 0, "fixo": true}), _it("recepcao", 3, 3, {"fixo": true})]
			fb = _shuffle(c, [_it("vestiario_epi", 4, 3, {"unit": "restrito"}), _it("sala_radio", 4, 3, {"unit": "restrito"}), _it("comando", 3, 3, {"unit": "restrito"}),
				_it("banheiro", 3, 2, {"unit": "restrito", "janelas": 0}), _it("almoxarifado", 3, 2, {"unit": "restrito", "janelas": 0})])
			if c.nfl == 1:
				fb += [_it("alojamento", 5, 4, {"unit": "restrito"}), _it("cozinha", 4, 3, {"unit": "restrito"}), _it("refeitorio", 4, 3, {"unit": "restrito", "liga_anterior": true, "tambem_corredor": true})]
				if big:
					fb.append(_it("academia", 4, 3, {"unit": "restrito"}))
		else:
			fa = [_it("alojamento", 6, 4, {"unit": "restrito"}), _it("alojamento", 6, 4, {"unit": "restrito"}), _it("banheiro", 3, 2, {"unit": "restrito", "janelas": 0})]
			fb = [_it("cozinha", 4, 3, {"unit": "restrito"}), _it("refeitorio", 5, 3, {"unit": "restrito", "liga_anterior": true, "tambem_corredor": true}),
				_it("academia", 5, 3, {"unit": "restrito"}), _it("sala_reuniao", 4, 3, {"unit": "restrito"})]
		var made := _floor(c, fi, p, fa, fb, "circulacao", "restrito")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao")
			if lb:
				_main_door(c, lb)
			var gar := _lobby_of(made["a"], "garagem_viaturas")
			if gar:
				_garage_front(c, gar, "auto_bomba", 2)
	c.tags = ["bombeiros", "servico", "emergencia"]
	c.hours = []
	c.jobs = [{"job": "bombeiro", "vagas": 6 if big else 4}, {"job": "bombeiro_noite", "vagas": 4 if big else 3}, {"job": "telefonista_emergencia", "vagas": 1}]


static func _delegacia(c: InteriorGen.Ctx) -> void:
	c.kind = "servico"
	var p := _plan(c, 2)
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("plantao", 6, 4)
			fa = _front(p, lobby, _shuffle(c, [_it("cartorio", 5, 3, {"unit": "restrito"}), _it("sala_delegado", 4, 3, {"unit": "restrito"}), _it("banheiro_publico", 2, 2, {"janelas": 0})]), c.rng)
			var cells := maxi(2, mini(4, (p.fr.U - 12) / 4))
			fb = [_it("identificacao", 3, 2, {"unit": "restrito"}), _it("interrogatorio", 3, 3, {"unit": "restrito", "janelas": 0}), _it("armaria", 2, 2, {"unit": "restrito", "janelas": 0})]
			for k in cells:
				fb.append(_it("cela", 3, 3, {"unit": "cela", "grade": true, "janelas": 0, "fixo": k < 2}))
			fb.append(_it("copa", 3, 2, {"unit": "restrito"}))
		else:
			fa = _shuffle(c, [_it("investigacao", 7, 4, {"unit": "restrito"}), _it("sala_delegado", 4, 3, {"unit": "restrito"}), _it("arquivo", 4, 3, {"unit": "restrito"})])
			fb = _shuffle(c, [_it("investigacao", 6, 4, {"unit": "restrito"}), _it("estoque_provas", 3, 2, {"unit": "restrito", "janelas": 0}), _it("banheiro", 3, 2, {"unit": "restrito", "janelas": 0}),
				_it("copa", 3, 2, {"unit": "restrito"})])
		var made := _floor(c, fi, p, fa, fb, "circulacao", "restrito")
		if fi == 0:
			var lb := _lobby_of(made["a"], "plantao")
			if lb:
				_main_door(c, lb)
				# o plantão é público, o resto do térreo não
				(made["corr"] as InteriorGen.Room).unit = "restrito"
	c.tags = ["policia", "delegacia", "policia_civil"]
	c.hours = []
	c.jobs = [{"job": "delegado", "vagas": 1}, {"job": "escrivao", "vagas": 2}, {"job": "investigador", "vagas": 3}, {"job": "policial", "vagas": 2}, {"job": "policial_noite", "vagas": 2}]


static func _base_policia(c: InteriorGen.Ctx) -> void:
	c.kind = "servico"
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var g: InteriorGen.Grid = c.grids[0]
	c.nfl = 1
	c.grids.resize(1)
	g.ring(body)
	var fr := InteriorGen.Frame.new(body, InteriorGen.S)
	var back := clampi(fr.V / 3, 2, 4)
	var front := c.add_room("plantao", "publico", 0, fr.rect(0, 0, fr.U, fr.V - back - 1))
	for u in fr.U:
		var cl := fr.cell(u, fr.V - back - 1)
		g.put(cl.x, cl.y, C_WALL)
	var sizes := InteriorGen._alloc(fr.U, [4.0, 2.0, 2.5], [2, 1, 2])
	if sizes.is_empty():
		sizes = [fr.U]
	var tipos := ["sala_comando_base", "banheiro", "copa"]
	var u := 0
	var made: Array = [front]
	for i in sizes.size():
		var rm := c.add_room(tipos[i], "restrito", 0, fr.rect(u, fr.V - back, sizes[i], back))
		made.append(rm)
		u += int(sizes[i])
		if i < sizes.size() - 1:
			for v in back:
				var cl := fr.cell(u, fr.V - back + v)
				g.put(cl.x, cl.y, C_WALL)
			u += 1
	# portas só depois de todas as paredes (a divisa precisa existir para a porta caber)
	u = 0
	for i in sizes.size():
		if not InteriorGen._door_between(c, 0, front, made[i + 1]):
			var cl := fr.cell(u + int(sizes[i]) / 2, fr.V - back - 1)
			g.put(cl.x, cl.y, C_DOOR)
		u += int(sizes[i]) + 1
	_win_room(c, 0, front, 2)
	_main_door(c, front)
	c.tags = ["policia", "base_policia", "policia_militar"]
	c.hours = []
	c.jobs = [{"job": "policial_militar", "vagas": 2}, {"job": "policial_militar_noite", "vagas": 2}]


static func _batalhao(c: InteriorGen.Ctx) -> void:
	c.kind = "servico"
	var p := _plan(c, 3 if c.d >= 18 else 2)
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("plantao", 5, 4)
			fa = _front(p, lobby, [_it("garagem_viaturas", 12, 6, {"unit": "restrito", "janelas": 0, "fixo": true}), _it("sala_operacoes", 6, 4, {"unit": "restrito"}), _it("comando", 5, 3, {"unit": "restrito"})], c.rng)
			fb = _shuffle(c, [_it("armaria", 4, 3, {"unit": "restrito", "janelas": 0}), _it("alojamento", 8, 5, {"unit": "restrito"}), _it("vestiario", 5, 3, {"unit": "restrito"}),
				_it("cozinha_industrial", 4, 3, {"unit": "restrito"}), _it("refeitorio", 8, 5, {"unit": "restrito", "liga_anterior": true, "tambem_corredor": true}),
				_it("academia", 6, 4, {"unit": "restrito"}), _it("banheiro_publico", 3, 2, {"unit": "restrito", "janelas": 0})])
		else:
			fa = _fit([_it("sala_reuniao", 6, 4, {"unit": "restrito"}), _it("comando", 5, 3, {"unit": "restrito"})], _it("alojamento", 7, 5, {"unit": "restrito"}), p.fr.U, 3)
			fb = _fit([_it("banheiro_publico", 3, 2, {"unit": "restrito", "janelas": 0}), _it("arquivo", 4, 3, {"unit": "restrito"})], _it("administracao", 6, 4, {"unit": "restrito"}), p.fr.U, 3)
		var made := _floor(c, fi, p, fa, fb, "circulacao", "restrito")
		if fi == 0:
			var lb := _lobby_of(made["a"], "plantao")
			if lb:
				_main_door(c, lb)
			var gar := _lobby_of(made["a"], "garagem_viaturas")
			if gar:
				_garage_front(c, gar, "viatura_suv", 3)
	c.tags = ["policia", "batalhao", "policia_militar"]
	c.hours = []
	c.jobs = [{"job": "policial_militar", "vagas": 8}, {"job": "policial_militar_noite", "vagas": 6}, {"job": "comandante_pm", "vagas": 1}]


# =================================================================== hotel e pousada

static func _hotel(c: InteriorGen.Ctx) -> void:
	c.kind = "hotel"
	var luxo := c.cls == "A"
	var p := _plan(c, 2)
	var quarto := _it("quarto_hotel", 4 if not luxo else 5, 4, {"unit_hotel": true, "suite": "banheiro"})
	var n := 0
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("lobby_hotel", 9 if luxo else 6, 5)
			var others: Array = [_it("bagageiro", 2, 2, {"unit": "restrito", "janelas": 0}), _it("administracao", 4, 3, {"unit": "restrito"})] + _wc_pair(c)
			if luxo:
				others.append(_it("bar_hotel", 6, 4))
			fa = _front(p, lobby, _shuffle(c, others), c.rng)
			fb = [_it("cozinha_industrial", 4, 3, {"unit": "restrito"}), _it("restaurante", 9, 6, {"liga_anterior": true, "tambem_corredor": true, "dupla": true}),
				_it("rouparia", 3, 2, {"unit": "restrito", "janelas": 0})]
			if luxo:
				fb.append(_it("academia", 5, 4))
			if c.nfl > 2:
				fb.insert(0, _it("elevador", 2, 2, {"unit": "comum", "janelas": 0}))
		elif luxo and fi == c.nfl - 1 and c.nfl >= 3:
			# último andar: suítes maiores (presidencial nas pontas)
			var suite := _it("suite_hotel", 8, 6, {"unit_hotel": true, "suite": "banheiro"})
			fa = _fit([], suite, p.fr.U, 3)
			fb = _fit([_it("elevador", 2, 2, {"unit": "comum", "janelas": 0}), _it("rouparia", 2, 2, {"unit": "restrito", "janelas": 0})], suite, p.fr.U, 3)
		else:
			fa = _fit([], quarto, p.fr.U)
			var fixed: Array = [_it("rouparia", 2, 2, {"unit": "restrito", "janelas": 0})]
			if c.nfl > 2:
				fixed.insert(0, _it("elevador", 2, 2, {"unit": "comum", "janelas": 0}))
			fb = _fit(fixed, quarto, p.fr.U)
		# número do quarto: andar + sequência (101, 102...)
		var seq := 1
		for lst: Array in [fa, fb]:
			for it: Dictionary in lst:
				if it.get("unit_hotel", false):
					it["unit"] = "quarto_%d%02d" % [fi + 1 if fi > 0 else 0, seq]
					seq += 1
					n += 1
		var made := _floor(c, fi, p, fa, fb, "circulacao_hotel", "publico")
		if fi == 0:
			var lb := _lobby_of(made["a"], "lobby_hotel")
			if lb:
				_main_door(c, lb, true)
	c.tags = ["hotel", "luxo" if luxo else "simples"]
	c.hours = []
	c.jobs = [{"job": "recepcionista_hotel", "vagas": 2}, {"job": "recepcionista_hotel_noite", "vagas": 1}, {"job": "camareira", "vagas": 1 + n / 8},
		{"job": "cozinheiro", "vagas": 1 + (1 if luxo else 0)}, {"job": "gerente_hotel", "vagas": 1}, {"job": "seguranca", "vagas": 1}]
	if luxo:
		c.jobs.append({"job": "bartender", "vagas": 1})
	c.cond_extra["porte"] = "luxo" if luxo else "simples"
	c.extras_meta["diaria"] = 480 if luxo else (220 if c.cls == "B" else 130)


static func _pousada(c: InteriorGen.Ctx) -> void:
	c.kind = "hotel"
	var p := _plan(c, 2, c.d < 13)
	var quarto := _it("quarto_hotel", 4, 3, {"unit_hotel": true, "suite": "banheiro"})
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("lobby_hotel", 4, 3)
			if p.b > 0:
				fa = _front(p, lobby, [_it("cafe_pousada", 6, 4), _it("cozinha", 3, 3, {"unit": "restrito", "liga_anterior": true})], c.rng)
				fb = _fit([_it("lavanderia", 2, 2, {"unit": "restrito"})], quarto, p.fr.U, 3)
			else:
				# pousada pequena de uma faixa só: o café é servido na recepção; quartos ao lado
				lobby["w"] = 6
				lobby["min"] = 5
				var q1 := quarto.duplicate()
				q1["fixo"] = true
				fa = _fit([lobby, _it("cozinha", 3, 3, {"unit": "restrito", "liga_anterior": true}), q1], quarto, p.fr.U, 3)
		else:
			fa = _fit([], quarto, p.fr.U, 4)
			fb = _fit([], quarto, p.fr.U, 4)
		var seq := 1
		for lst: Array in [fa, fb]:
			for it: Dictionary in lst:
				if it.get("unit_hotel", false):
					it["unit"] = "quarto_%d%02d" % [fi + 1 if fi > 0 else 0, seq]
					seq += 1
		var made := _floor(c, fi, p, fa, fb if p.b > 0 else [], "circulacao_hotel", "publico")
		if fi == 0:
			var lb := _lobby_of(made["a"], "lobby_hotel")
			if lb:
				_main_door(c, lb)
	c.tags = ["hotel", "pousada"]
	c.hours = []
	c.jobs = [{"job": "recepcionista_hotel", "vagas": 1}, {"job": "camareira", "vagas": 1}, {"job": "cozinheiro", "vagas": 1}]
	c.cond_extra["porte"] = "pousada"
	c.extras_meta["diaria"] = 260 if _rich(c) else 150


# =================================================================== mercado

static func _market(c: InteriorGen.Ctx, uso: String) -> void:
	## Salão de vendas na frente inteira; atrás, estoque, câmara fria, produção (açougue e
	## padaria), administração, vestiário e a doca de descarga.
	c.kind = "comercio"
	c.nfl = 1
	c.grids.resize(1)
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var g: InteriorGen.Grid = c.grids[0]
	g.ring(body)
	var fr := InteriorGen.Frame.new(body, InteriorGen.S)
	var back := clampi(int(fr.V * 0.28), 4, 7)
	var sales := c.add_room("loja", "publico", 0, fr.rect(0, 0, fr.U, fr.V - back - 1))
	sales.shop = uso
	for u in fr.U:
		var cl := fr.cell(u, fr.V - back - 1)
		g.put(cl.x, cl.y, C_WALL)
	var items: Array
	if uso == "atacarejo":
		items = [{"tipo": "doca", "w": 10.0, "min": 5}, {"tipo": "estoque", "w": 8.0, "min": 4}, {"tipo": "escritorio_loja", "w": 4.0, "min": 3},
			{"tipo": "vestiario", "w": 4.0, "min": 3}, {"tipo": "copa", "w": 3.0, "min": 2}]
	else:
		items = [{"tipo": "estoque", "w": 7.0, "min": 3}, {"tipo": "camara_fria", "w": 3.0, "min": 2}, {"tipo": "producao_acougue", "w": 4.0, "min": 3},
			{"tipo": "producao_padaria", "w": 4.0, "min": 3}, {"tipo": "escritorio_loja", "w": 3.0, "min": 2}, {"tipo": "vestiario", "w": 3.0, "min": 2},
			{"tipo": "copa", "w": 3.0, "min": 2}]
		items = [items[0]] + _shuffle(c, items.slice(1))
	var sizes: Array = []
	while not items.is_empty():
		var wants: Array = []
		var mins: Array = []
		for it: Dictionary in items:
			wants.append(float(it["w"]))
			mins.append(int(it["min"]))
		sizes = InteriorGen._alloc(fr.U, wants, mins)
		if not sizes.is_empty():
			break
		items.pop_back()
	var u := 0
	var made: Array = [sales]
	for i in items.size():
		var rm := c.add_room(String(items[i]["tipo"]), "restrito", 0, fr.rect(u, fr.V - back, sizes[i], back))
		made.append(rm)
		u += int(sizes[i])
		if i < items.size() - 1:
			for v in back:
				var cl := fr.cell(u, fr.V - back + v)
				g.put(cl.x, cl.y, C_WALL)
			u += 1
	InteriorGen._connect(c, 0, made, sales)
	for rm: InteriorGen.Room in made.slice(1):
		_win_room(c, 0, rm, 4)
	# fachada: vitrine larga, duas portas (entrada e saída) e o portão da doca no fundo
	var front_cells := InteriorGen._edge_cells(c, 0, sales, InteriorGen.S)
	var n := front_cells.size()
	for i in n:
		var cl: Vector2i = front_cells[i]
		if i > 0 and i < n - 1:
			g.put(cl.x, cl.y, C_VIT)
	var d1 := n / 3
	var d2 := n - 1 - n / 3
	for k in [d1, d2]:
		var cl: Vector2i = front_cells[clampi(k, 0, n - 1)]
		g.put(cl.x, cl.y, C_MAIN if k == d1 else C_DOOR)
		if uso == "atacarejo":
			var c2: Vector2i = front_cells[clampi(k + 1, 0, n - 1)]
			g.put(c2.x, c2.y, C_DOOR)
	for rm: InteriorGen.Room in made:
		if rm.tipo == "doca" or (uso != "atacarejo" and rm.tipo == "estoque"):
			var bc := InteriorGen._edge_cells(c, 0, rm, InteriorGen.N)
			for j in mini(3, bc.size()):
				var cl: Vector2i = bc[bc.size() / 2 - 1 + j]
				g.put(cl.x, cl.y, C_DOOR)
			break
	var area := sales.area()
	c.tags = ["comercio", "mercado", uso]
	c.hours = [7, 22] if uso == "supermercado" else [7, 21]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "caixa_mercado", "vagas": 2 + area / 120}, {"job": "caixa_mercado_tarde", "vagas": 1 + area / 160}, {"job": "repositor", "vagas": 1 + area / 150},
		{"job": "acougueiro", "vagas": 1}, {"job": "padeiro", "vagas": 1 if uso == "supermercado" else 0}, {"job": "gerente_mercado", "vagas": 1},
		{"job": "seguranca", "vagas": 1}]
	if uso == "atacarejo":
		c.jobs.append({"job": "operador_empilhadeira", "vagas": 1 + area / 400})


# =================================================================== rodoviária e aeroporto

static func _shop(c: InteriorGen.Ctx, loja: String, w: int, mn := 4) -> Dictionary:
	## Loja do terminal: cada uma é uma unidade própria (loja_1, loja_2...), como nas salas comerciais.
	var n := int(c.get_meta("lojas_terminal", 0)) + 1
	c.set_meta("lojas_terminal", n)
	return _it("loja", w, mn, {"loja": loja, "unit": "loja_%d" % n})


static func _apron_doors(c: InteriorGen.Ctx, fi: int, p: CPlan, rm: InteriorGen.Room, every: int) -> void:
	## Portas para a plataforma (ônibus) ou para o pátio (avião) na parede do fundo da sala.
	var g: InteriorGen.Grid = c.grids[fi]
	var cells := InteriorGen._edge_cells(c, fi, rm, p.fr.grid_side("fundo"))
	for i in range(every / 2, cells.size(), every):
		var cl: Vector2i = cells[i]
		g.put(cl.x, cl.y, C_DOOR)


static func _name_rooms(made: Array, tipo: String, names: Array, setor: String, rng: RandomNumberGenerator) -> void:
	## Guichê e balcão de cada viação ou companhia aérea levam o nome dela no def.
	var pool := names.duplicate()
	var k := rng.randi() % maxi(1, pool.size())
	for rm: InteriorGen.Room in made:
		if rm.tipo == tipo and not pool.is_empty():
			rm.extra["empresa"] = String(pool[k % pool.size()])
			rm.extra["setor"] = setor
			k += 1


static func _travel_cfg() -> Dictionary:
	if FileAccess.file_exists("res://data/world/viagens.json"):
		return JSON.parse_string(FileAccess.get_file_as_string("res://data/world/viagens.json"))
	return {}


static func _rodoviaria(c: InteriorGen.Ctx) -> void:
	## Saguão comprido no meio; do lado da rua os guichês das viações, lanchonete, farmácia,
	## banca e guarda-volumes; do lado das plataformas a sala de embarque com as portas para os
	## ônibus. Em cima, restaurante e administração.
	c.kind = "servico"
	var p := _plan(c, clampi(p_cw(c, 8), 4, 10))
	var empresas: Array = _travel_cfg().get("rodoviaria", {}).get("empresas", ["Viação Costa Verde"])
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			var lobby := _it("saguao_rodoviaria", 10, 6)
			var guiches: Array = []
			for k in mini(4, empresas.size()):
				guiches.append(_it("guiche_viacao", 3, 3, {"janelas": 0}))
			fa = _front(p, lobby, guiches + _shuffle(c, [_shop(c, "lanchonete", 6), _shop(c, "farmacia", 5), _shop(c, "variedades", 5), _it("guarda_volumes", 4, 3, {"janelas": 0})]) + _wc_pair(c), c.rng)
			var emb := _it("sala_embarque_rodoviaria", 26, 10)
			emb["fixo"] = true
			fb = [emb, _shop(c, "lanchonete", 5), _it("administracao", 5, 3, {"unit": "restrito"}), _it("sala_motoristas", 4, 3, {"unit": "restrito"})] + _wc_pair(c)
		else:
			fa = [_shop(c, "restaurante", 12, 6), _it("administracao", 6, 3, {"unit": "restrito"}), _it("sala_reuniao", 4, 3, {"unit": "restrito"}), _it("copa", 3, 2, {"unit": "restrito"})] + _wc_pair(c)
			fb = [_shop(c, "acaiteria", 5), _shop(c, "lanchonete", 6), _it("almoxarifado", 4, 3, {"unit": "restrito"})] + _wc_pair(c)
		var made := _floor(c, fi, p, fa, fb, "saguao_rodoviaria")
		if fi == 0:
			var lb := _lobby_of(made["a"], "saguao_rodoviaria")
			if lb:
				_main_door(c, lb, true)
			_name_rooms(made["a"], "guiche_viacao", empresas, "rodoviaria", c.rng)
			var em := _lobby_of(made["b"], "sala_embarque_rodoviaria")
			if em:
				_apron_doors(c, 0, p, em, 5)
	c.tags = ["rodoviaria", "terminal"]
	c.hours = [0, 24]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "bilheteiro", "vagas": 4}, {"job": "seguranca", "vagas": 2}, {"job": "zelador", "vagas": 2}]


static func p_cw(c: InteriorGen.Ctx, want: int) -> int:
	## Largura do saguão: cabe no prédio deixando faixas de pelo menos 6 células.
	var V := mini(c.w, c.d) - 2
	return mini(want, maxi(3, V - 2 - 12))


static func _fill_shops(c: InteriorGen.Ctx, items: Array, total: int, kinds: Array, w: int) -> Array:
	## Completa a faixa com lojas de largura w (cada uma com unidade própria) até ocupar total.
	var used := 0
	for it: Dictionary in items:
		used += int(it.get("w", 4)) + 1
	var out := items.duplicate()
	var k := c.rng.randi() % kinds.size()
	while used + w + 1 <= total:
		out.append(_shop(c, String(kinds[k % kinds.size()]), w, mini(w, 4)))
		used += w + 1
		k += 1
	return out


static func _fill_rooms(items: Array, filler: Array, total: int) -> Array:
	## Completa a faixa com salas (sem unidade de loja) até ocupar total.
	var used := 0
	for it: Dictionary in items:
		used += int(it.get("w", 4)) + 1
	var out := items.duplicate()
	var k := 0
	while used + int(filler[k % filler.size()]["w"]) + 1 <= total:
		var f: Dictionary = (filler[k % filler.size()] as Dictionary).duplicate()
		out.append(f)
		used += int(f["w"]) + 1
		k += 1
	return out


static func _aeroporto(c: InteriorGen.Ctx) -> void:
	## Terminal de passageiros. Térreo: do lado da rua o salão de check-in (com a entrada),
	## lojas, locadora e a Polícia Federal; do lado do pátio a restituição de bagagem, a inspeção
	## de segurança e as salas de embarque com os portões. 1º andar: praça de alimentação, sala
	## VIP, mirante e mais portões. 2º: administração e centro de operações. As faixas são
	## completadas com lojas e salas de tamanho normal, para nenhum cômodo virar um galpão.
	c.kind = "servico"
	var p := _plan(c, clampi(p_cw(c, 10), 4, 12))
	var air: Dictionary = _travel_cfg().get("aeroporto", {})
	var empresas: Array = air.get("empresas", ["Atlântica Linhas Aéreas"])
	var U := p.fr.U
	var food := ["lanchonete", "restaurante", "acaiteria", "lanchonete", "pizzaria"]
	var retail := ["farmacia", "perfumaria", "papelaria", "loja_roupa", "joalheria", "otica", "lanchonete", "assistencia_celular", "loja_calcados"]
	var gate_w := clampi(U / 7, 18, 44)
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			var lobby := _it("checkin", clampi(U / 5, 14, 64), 8)
			var others := _shuffle(c, [_it("locadora_carros", 8, 4), _shop(c, "agencia_banco", 8), _it("policia_federal", 8, 4, {"unit": "restrito"}),
				_shop(c, "lanchonete", 10)]) + _wc_pair(c)
			others = _fill_shops(c, others, U - int(lobby["w"]) - 1 - p.band_range(0).x, retail, 10)
			fa = _front(p, lobby, others, c.rng)
			var bag := _it("restituicao_bagagem", clampi(U / 8, 14, 40), 8, {"fixo": true})
			var sec := _it("inspecao_seguranca", clampi(U / 20, 6, 16), 5, {"fixo": true})
			fb = [bag, sec]
			for k in 3 if U >= 200 else 1:
				fb.append(_it("sala_embarque_aeroporto", gate_w, 10, {"fixo": true}))
			fb = _fill_shops(c, fb + _wc_pair(c), U - 2, food + retail, 10)
		elif fi == 1:
			fa = [_it("sala_vip", 24, 8), _shop(c, "restaurante", 16, 8)] + _wc_pair(c)
			fa = _fill_shops(c, fa, U - 2, food, 12)
			fb = [_it("mirante", clampi(U / 6, 12, 40), 8)]
			for k in 2 if U >= 200 else 1:
				fb.append(_it("sala_embarque_aeroporto", gate_w, 10))
			fb = _fill_shops(c, fb + _wc_pair(c), U - 2, retail, 10)
		else:
			fa = [_it("centro_operacoes", 30, 8, {"unit": "restrito"}), _it("sala_reuniao", 8, 4, {"unit": "restrito"}), _it("copa", 6, 3, {"unit": "restrito"})] + _wc_pair(c)
			fa = _fill_rooms(fa, [_it("administracao", 12, 5, {"unit": "restrito"}), _it("sala_reuniao", 8, 4, {"unit": "restrito"})], U - 2)
			fb = [_it("mirante", clampi(U / 6, 12, 40), 8), _it("vestiario", 10, 3, {"unit": "restrito"}), _it("almoxarifado", 8, 3, {"unit": "restrito"})]
			fb = _fill_rooms(fb, [_it("administracao", 12, 5, {"unit": "restrito"}), _it("almoxarifado", 8, 3, {"unit": "restrito"})], U - 2)
		var made := _floor(c, fi, p, fa, fb, "saguao_aeroporto" if fi == 0 else "saguao_aeroporto_alto")
		if fi == 0:
			var lb := _lobby_of(made["a"], "checkin")
			if lb:
				_main_door(c, lb, true)
				# mais duas portas largas na fachada do check-in (táxi e estacionamento)
				var g: InteriorGen.Grid = c.grids[0]
				var cells := InteriorGen._edge_cells(c, 0, lb, p.fr.grid_side("frente"))
				for k in [cells.size() / 5, cells.size() * 4 / 5]:
					if k > 0 and k < cells.size() - 1:
						var cl: Vector2i = cells[k]
						g.put(cl.x, cl.y, C_DOOR)
						var c2: Vector2i = cells[k + 1]
						g.put(c2.x, c2.y, C_DOOR)
				lb.extra["empresa"] = String(empresas[0])
				lb.extra["setor"] = "aeroporto"
		for rm: InteriorGen.Room in made["b"]:
			if rm.tipo == "sala_embarque_aeroporto":
				if fi == 0:
					_apron_doors(c, 0, p, rm, 12)
				rm.extra["setor"] = "aeroporto"
				rm.extra["empresa"] = String(empresas[0])
	c.tags = ["aeroporto", "terminal"]
	c.hours = [0, 24]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "agente_aeroporto", "vagas": 10}, {"job": "agente_seguranca_aeroporto", "vagas": 6}, {"job": "policial_federal", "vagas": 2},
		{"job": "operador_bagagem", "vagas": 6}, {"job": "atendente_locadora", "vagas": 2}, {"job": "seguranca", "vagas": 3}, {"job": "zelador", "vagas": 4}]


# =================================================================== autódromo, zoológico e hangar

static func _venue_cfg() -> Dictionary:
	if FileAccess.file_exists("res://data/world/lugares.json"):
		return JSON.parse_string(FileAccess.get_file_as_string("res://data/world/lugares.json"))
	return {}


static func _wide_front(c: InteriorGen.Ctx, fi: int, p: CPlan, rm: InteriorGen.Room, frac: float) -> void:
	## Portão largo na fachada (box, hangar): a fração do meio da parede da frente vira porta.
	var g: InteriorGen.Grid = c.grids[fi]
	var cells := InteriorGen._edge_cells(c, fi, rm, p.fr.grid_side("frente"))
	var n := int(cells.size() * frac)
	var k0 := (cells.size() - n) / 2
	for i in range(k0, k0 + n):
		var cl: Vector2i = cells[i]
		g.put(cl.x, cl.y, C_DOOR)


static func _boxes(c: InteriorGen.Ctx) -> void:
	## Prédio dos boxes: no térreo, do lado da pista, um box por equipe (portão largo, elevador
	## de carro, pneus, ferramentas e o painel da equipe); atrás, telemetria e sala de cada
	## equipe. Em cima, hospitalidade, sala de imprensa e salas de reunião.
	c.kind = "servico"
	var p := _plan(c, 2)
	var teams: Array = _shuffle(c, _venue_cfg().get("equipes", ["Equipe Costa Verde"]))
	var U := p.fr.U
	var nbox := clampi(U / 11, 1, 24)
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			for k in nbox:
				fa.append(_it("box_equipe", 10, 6, {"unit": "box_%d" % (k + 1), "janelas": 0, "fixo": true}))
			fa = _fill_rooms(fa, [_it("almoxarifado", 6, 3, {"unit": "restrito"})], U - 2)
			for k in nbox:
				fb.append(_it("sala_telemetria" if k % 2 == 0 else "sala_equipe", 10, 4, {"unit": "box_%d" % (k + 1)}))
			fb += _wc_pair(c, "restrito")
		else:
			fa = [_it("hospitalidade", clampi(U / 3, 10, 60), 6), _it("sala_imprensa", 14, 6), _it("copa", 4, 2, {"unit": "restrito"})] + _wc_pair(c)
			fa = _fill_rooms(fa, [_it("hospitalidade", 14, 6)], U - 2)
			fb = [_it("sala_reuniao", 8, 4), _it("sala_comissarios", 8, 4, {"unit": "restrito"}), _it("vestiario", 8, 3, {"unit": "restrito"})] + _wc_pair(c)
			fb = _fill_rooms(fb, [_it("sala_reuniao", 8, 4), _it("sala_imprensa", 10, 5)], U - 2)
		var made := _floor(c, fi, p, fa, fb, "circulacao", "restrito" if fi == 0 else "publico")
		if fi == 0:
			var k := 0
			for rm: InteriorGen.Room in made["a"]:
				if rm.tipo == "box_equipe":
					_wide_front(c, 0, p, rm, 0.6)
					rm.extra["empresa"] = String(teams[k % teams.size()])
					rm.extra["setor"] = "equipe"
					k += 1
			for rm: InteriorGen.Room in made["b"]:
				if rm.unit.begins_with("box_"):
					var n := int(rm.unit.trim_prefix("box_")) - 1
					rm.extra["empresa"] = String(teams[n % teams.size()])
					rm.extra["setor"] = "equipe"
	c.tags = ["autodromo", "boxes", "grande"]
	c.hours = [7, 20]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "mecanico_corrida", "vagas": nbox * 3}, {"job": "engenheiro_pista", "vagas": maxi(1, nbox)},
		{"job": "seguranca", "vagas": 2}, {"job": "zelador", "vagas": 2}]


static func _control_tower(c: InteriorGen.Ctx) -> void:
	## Torre de controle. No autódromo: recepção no térreo, cronometragem e imprensa no meio,
	## direção de prova e comissários no último andar, com vista para a reta. No aeroporto:
	## controle de aproximação no meio e a cabine dos controladores de voo no alto.
	c.kind = "servico"
	var air := String(c.spec.get("lugar", "")) == "aeroporto"
	var p := _plan(c, 2)
	var U := p.fr.U
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			fa = _front(p, _it("recepcao", maxi(4, U / 3), 3), [_it("sala_comissarios", 5, 3, {"unit": "restrito"})], c.rng)
			fb = [_it("almoxarifado", 3, 2, {"unit": "restrito"})] + _wc_pair(c)
		elif fi == c.nfl - 1:
			fa = [_it("cabine_controle_aereo" if air else "direcao_prova", maxi(6, U - 8), 5, {"unit": "restrito", "fixo": true}),
				_it("sala_comissarios" if not air else "sala_reuniao", 5, 3, {"unit": "restrito"})]
			fb = [_it("sala_cronometragem" if not air else "sala_meteorologia", maxi(4, U / 2), 3, {"unit": "restrito"}), _it("copa", 3, 2, {"unit": "restrito"})]
		else:
			var mid := ("sala_cronometragem" if fi % 2 == 1 else "sala_imprensa") if not air else ("controle_aproximacao" if fi % 2 == 1 else "administracao")
			fa = [_it(mid, maxi(5, U - 6), 4, {"unit": "restrito"})]
			fb = [_it("sala_reuniao", 5, 3, {"unit": "restrito"})] + _wc_pair(c)
		var made := _floor(c, fi, p, fa, fb if p.b > 0 else [], "circulacao")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao")
			if lb:
				_main_door(c, lb)
	if air:
		c.tags = ["aeroporto", "torre_controle"]
		c.hours = [0, 24]
		c.days = [0, 1, 2, 3, 4, 5, 6]
		c.jobs = [{"job": "controlador_voo", "vagas": 6}, {"job": "meteorologista", "vagas": 1}, {"job": "vigilante", "vagas": 1}]
		return
	c.tags = ["autodromo", "torre_controle"]
	c.hours = [7, 20]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "diretor_prova", "vagas": 1}, {"job": "cronometrista", "vagas": 3}, {"job": "fiscal_pista", "vagas": 6},
		{"job": "recepcionista", "vagas": 1}]


static func _grandstand(c: InteriorGen.Ctx) -> void:
	## Embaixo da arquibancada: corredor comprido com lanchonetes, bares, banheiros e o posto
	## de primeiros socorros; nos andares de cima, os camarotes de frente para a pista.
	c.kind = "servico"
	var p := _plan(c, clampi(p_cw(c, 5), 3, 6))
	var U := p.fr.U
	var ncam := 0
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			fa = [_it("enfermaria", 8, 4, {"unit": "restrito"}), _it("administracao", 6, 3, {"unit": "restrito"})] + _wc_pair(c)
			fa = _fill_shops(c, fa, U - 2, ["lanchonete", "bar", "lanchonete", "acaiteria", "pizzaria"], 12)
			# do lado de fora só algumas lojas; o resto é banheiro, depósito e vestiário
			fb = _wc_pair(c) + [_it("almoxarifado", 6, 3, {"unit": "restrito"}), _it("vestiario", 8, 3, {"unit": "restrito"})]
			fb = _fill_shops(c, fb, mini(U - 2, 70), ["bar", "loja_roupa", "lanchonete"], 12)
			fb = _fill_shops(c, fb, U - 2, ["lanchonete", "bar", "acaiteria"], 14)
		else:
			fa = []
			var w := 16
			var room := U - 2
			while room >= w + 1:
				ncam += 1
				fa.append(_it("camarote", w, 6, {"unit": "camarote_%d" % ncam}))
				room -= w + 1
			fb = [_it("hospitalidade", clampi(U / 4, 10, 40), 6), _it("copa", 6, 3, {"unit": "restrito"})] + _wc_pair(c)
			fb = _fill_rooms(fb, [_it("hospitalidade", 18, 6)], U - 2)
		var made := _floor(c, fi, p, fa, fb, "circulacao_arquibancada")
		if fi == 0:
			# entradas nas duas pontas do corredor
			var cells := InteriorGen._edge_cells(c, 0, made["corr"], p.fr.grid_side("esq"))
			if not cells.is_empty():
				var cl: Vector2i = cells[cells.size() / 2]
				c.grids[0].put(cl.x, cl.y, C_MAIN)
			cells = InteriorGen._edge_cells(c, 0, made["corr"], p.fr.grid_side("dir"))
			if not cells.is_empty():
				var cr: Vector2i = cells[cells.size() / 2]
				c.grids[0].put(cr.x, cr.y, C_MAIN)
	c.tags = ["autodromo", "arquibancada", "grande"]
	c.hours = [7, 20]
	c.days = [0, 5, 6]
	c.jobs = [{"job": "seguranca", "vagas": 6}, {"job": "socorrista", "vagas": 2}, {"job": "garcom", "vagas": maxi(2, ncam)}, {"job": "zelador", "vagas": 4}]


static func _track_medical(c: InteriorGen.Ctx) -> void:
	## Centro médico do autódromo: emergência com dois leitos, raio-x e observação.
	c.kind = "servico"
	var p := _plan(c, 2)
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			fa = _front(p, _it("recepcao_saude", 5, 3), [_it("sala_emergencia", 8, 5, {"unit": "restrito"}), _it("consultorio", 4, 3)], c.rng)
			fb = [_it("raio_x", 5, 3, {"unit": "restrito"}), _it("observacao", 6, 4, {"unit": "restrito"}), _it("posto_enfermagem", 3, 2, {"unit": "restrito"})] + _wc_pair(c)
		else:
			fa = [_it("administracao", 6, 3, {"unit": "restrito"}), _it("repouso_plantao", 5, 3, {"unit": "restrito"})]
			fb = [_it("almoxarifado", 4, 3, {"unit": "restrito"}), _it("vestiario", 4, 3, {"unit": "restrito"})]
		var made := _floor(c, fi, p, fa, fb if p.b > 0 else [], "circulacao_saude")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao_saude")
			if lb:
				_main_door(c, lb, true)
	c.tags = ["autodromo", "saude", "centro_medico"]
	c.hours = [7, 20]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "medico", "vagas": 2}, {"job": "enfermeiro", "vagas": 2}, {"job": "socorrista", "vagas": 4}]


static func _ticket_office(c: InteriorGen.Ctx) -> void:
	## Bilheteria e entrada (zoológico ou autódromo): guichês e catracas, loja de lembranças,
	## guarda-volumes e banheiros.
	c.kind = "servico"
	var p := _plan(c, 2)
	var U := p.fr.U
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			fa = _front(p, _it("bilheteria", maxi(6, U / 2), 4), [_shop_room(c, "loja_lembrancas", maxi(4, U / 4))], c.rng)
			fb = [_it("guarda_volumes", 4, 3, {"janelas": 0}), _it("administracao", 4, 3, {"unit": "restrito"})] + _wc_pair(c)
		else:
			fa = [_it("administracao", maxi(5, U / 2), 3, {"unit": "restrito"}), _it("sala_reuniao", 4, 3, {"unit": "restrito"})]
			fb = [_it("copa", 3, 2, {"unit": "restrito"}), _it("almoxarifado", 4, 3, {"unit": "restrito"})]
		var made := _floor(c, fi, p, fa, fb if p.b > 0 else [], "circulacao")
		if fi == 0:
			var lb := _lobby_of(made["a"], "bilheteria")
			if lb:
				_main_door(c, lb, true)
				lb.extra["setor"] = String(c.spec.get("lugar", ""))
				lb.extra["empresa"] = String(c.spec.get("lugar_nome", c.name))
	c.tags = ["bilheteria", String(c.spec.get("lugar", ""))]
	c.hours = [8, 18]
	c.days = [0, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "bilheteiro", "vagas": 3}, {"job": "vendedor_loja", "vagas": 1}, {"job": "seguranca", "vagas": 2}]


static func _shop_room(_c: InteriorGen.Ctx, tipo: String, w: int) -> Dictionary:
	return _it(tipo, w, 4)


static func _vet_hospital(c: InteriorGen.Ctx) -> void:
	## Hospital veterinário do zoológico: consultórios, centro cirúrgico, quarentena, cozinha
	## onde a dieta de cada recinto é preparada e laboratório. Não é aberto ao público.
	c.kind = "servico"
	var p := _plan(c, 2)
	var U := p.fr.U
	for fi in c.nfl:
		var fa: Array
		var fb: Array
		if fi == 0:
			fa = _front(p, _it("recepcao", 4, 3, {"unit": "restrito"}), [_it("consultorio_veterinario", 5, 3, {"unit": "restrito"}),
				_it("consultorio_veterinario", 5, 3, {"unit": "restrito"}), _it("centro_cirurgico_veterinario", 6, 4, {"unit": "restrito"})], c.rng)
			fb = [_it("quarentena", maxi(6, U / 3), 4, {"unit": "restrito"}), _it("cozinha_animais", maxi(6, U / 4), 4, {"unit": "restrito"}),
				_it("laboratorio", 5, 3, {"unit": "restrito"}), _it("vestiario", 4, 3, {"unit": "restrito"})] + _wc_pair(c, "restrito")
		else:
			fa = [_it("open_space", maxi(6, U / 2), 4, {"unit": "restrito"}), _it("sala_reuniao", 5, 3, {"unit": "restrito"})]
			fb = [_it("administracao", 5, 3, {"unit": "restrito"}), _it("copa", 3, 2, {"unit": "restrito"}), _it("almoxarifado", 4, 3, {"unit": "restrito"})]
		var made := _floor(c, fi, p, fa, fb if p.b > 0 else [], "circulacao_saude", "restrito")
		if fi == 0:
			var lb := _lobby_of(made["a"], "recepcao")
			if lb:
				_main_door(c, lb)
	c.tags = ["zoologico", "veterinaria"]
	c.hours = [0, 24]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "veterinario", "vagas": 3}, {"job": "tratador", "vagas": 8}, {"job": "biologo", "vagas": 2}, {"job": "vigilante", "vagas": 1}]


static func _hangar(c: InteriorGen.Ctx) -> void:
	## Hangar de manutenção: o salão com portão largo para o pátio, plataformas, bancadas e
	## estantes; nos fundos, oficina de componentes, almoxarifado, vestiário e sala dos técnicos.
	c.kind = "servico"
	var V := mini(c.w, c.d) - 2
	var p := _plan(c, 2)
	# a faixa A (frente) fica com quase tudo; a B só com as salas dos fundos
	var U := p.fr.U
	var fa: Array = [_it("hangar_manutencao", U - 2, maxi(8, V / 2), {"unit": "restrito", "fixo": true})]
	var fb: Array = [_it("oficina_componentes", clampi(U / 4, 6, 20), 4, {"unit": "restrito"}), _it("almoxarifado", 8, 3, {"unit": "restrito"}),
		_it("vestiario", 6, 3, {"unit": "restrito"}), _it("sala_equipe", 8, 4, {"unit": "restrito"})] + _wc_pair(c, "restrito")
	fb = _fill_rooms(fb, [_it("almoxarifado", 8, 3, {"unit": "restrito"})], U - 2)
	var made := _floor(c, 0, p, fa, fb if p.b > 0 else [], "circulacao", "restrito")
	for rm: InteriorGen.Room in made["a"]:
		if rm.tipo == "hangar_manutencao":
			_wide_front(c, 0, p, rm, 0.7)
	for fi in range(1, c.nfl):
		_floor(c, fi, p, [_it("administracao", maxi(6, U / 2), 4, {"unit": "restrito"})], [_it("sala_reuniao", 6, 3, {"unit": "restrito"})] if p.b > 0 else [], "circulacao", "restrito")
	c.tags = ["aeroporto", "hangar", "grande"]
	c.hours = [0, 24]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "mecanico_aeronaves", "vagas": maxi(4, U / 6)}, {"job": "estoquista", "vagas": 1}, {"job": "vigilante", "vagas": 1}]


static func _camp_reception(c: InteriorGen.Ctx) -> void:
	## Recepção do camping: balcão onde se paga a diária, mapa das trilhas, venda de gelo,
	## lenha e mantimentos, e a sala do caseiro nos fundos.
	c.kind = "servico"
	var p := _plan(c, 2)
	var U := p.fr.U
	var fa := _front(p, _it("recepcao_camping", maxi(4, U / 2), 3), [_shop(c, "mercadinho", maxi(4, U / 3), 3)], c.rng)
	var fb: Array = [_it("almoxarifado", 3, 2, {"unit": "restrito"}), _it("copa", 3, 2, {"unit": "restrito"})] + _wc_pair(c)
	var made := _floor(c, 0, p, fa, fb if p.b > 0 else [], "circulacao")
	var lb := _lobby_of(made["a"], "recepcao_camping")
	if lb:
		_main_door(c, lb, true)
		lb.extra["setor"] = "camping"
		lb.extra["empresa"] = String(c.spec.get("lugar_nome", c.name))
	for fi in range(1, c.nfl):
		_floor(c, fi, p, [_it("alojamento", maxi(4, U / 2), 3, {"unit": "restrito"})], [_it("banheiro_publico", 3, 2, {"unit": "restrito", "janelas": 0})] if p.b > 0 else [], "circulacao", "restrito")
	c.tags = ["camping", "recepcao_camping"]
	c.hours = [7, 22]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "recepcionista", "vagas": 1}, {"job": "zelador", "vagas": 1}]


static func _camp_baths(c: InteriorGen.Ctx) -> void:
	## Bloco de banheiros do camping: masculino e feminino com chuveiros, e a área de lavar
	## louça e roupa no meio.
	c.kind = "servico"
	var p := _plan(c, 2)
	var U := p.fr.U
	var half := maxi(3, (U - 4) / 2)
	var fa: Array = [_it("vestiario", half, 3), _it("lavanderia", 3, 2)]
	var fb: Array = [_it("vestiario", half, 3), _it("almoxarifado", 3, 2, {"unit": "restrito"})]
	var made := _floor(c, 0, p, fa, fb if p.b > 0 else [], "circulacao")
	for side in ["esq", "dir"]:
		var cells := InteriorGen._edge_cells(c, 0, made["corr"], p.fr.grid_side(side))
		if not cells.is_empty():
			var cl: Vector2i = cells[cells.size() / 2]
			c.grids[0].put(cl.x, cl.y, C_MAIN)
	c.tags = ["camping", "banheiros"]
	c.hours = [0, 24]
	c.days = [0, 1, 2, 3, 4, 5, 6]
	c.jobs = [{"job": "servente", "vagas": 1}]


# =================================================================== salas comerciais

static func _salas(c: InteriorGen.Ctx) -> void:
	## Prédio de salas: cada sala é de um inquilino diferente (advogado, contador, dentista,
	## psicóloga, imobiliária...), com lavabo; no térreo, portaria e lojas.
	c.kind = "escritorio"
	var p := _plan(c, 2)
	var pool := _shuffle(c, SALAS_TENANTS)
	var k := 0
	for fi in c.nfl:
		var fa: Array = []
		var fb: Array = []
		if fi == 0:
			var lobby := _it("portaria", 4, 3)
			fa = _front(p, lobby, [_it("loja", 6, 4, {"loja": _pick(c, ["farmacia", "lanchonete", "loterica", "loja_roupa"]), "unit": "loja_1"}),
				_it("loja", 6, 4, {"loja": _pick(c, ["salao", "barbearia", "lanchonete", "farmacia"]), "unit": "loja_2"})], c.rng)
			fb = [_it("banheiro_publico", 2, 2, {"janelas": 0}), _it("estoque", 3, 2, {"unit": "restrito", "janelas": 0})]
			fb = _fit(fb, _it("sala_comercial", 5, 4, {"suite": "lavabo"}), p.fr.U, 3)
		else:
			fa = _fit([], _it("sala_comercial", 5, 4, {"suite": "lavabo"}), p.fr.U)
			fb = _fit([_it("copa", 2, 2, {"unit": "comum", "janelas": 0})], _it("sala_comercial", 5, 4, {"suite": "lavabo"}), p.fr.U)
		var seq := 1
		for lst: Array in [fa, fb]:
			for it: Dictionary in lst:
				if it["tipo"] == "sala_comercial":
					it["unit"] = "sala_%d%02d" % [fi + 1, seq]
					it["loja"] = pool[k % pool.size()]
					k += 1
					seq += 1
		var made := _floor(c, fi, p, fa, fb, "circulacao", "comum")
		if fi == 0:
			var lb := _lobby_of(made["a"], "portaria")
			if lb:
				_main_door(c, lb)
			for rm: InteriorGen.Room in made["a"]:
				if rm.tipo == "loja":
					var cells := InteriorGen._edge_cells(c, 0, rm, InteriorGen.S)
					for i in cells.size():
						var cl: Vector2i = cells[i]
						c.grids[0].put(cl.x, cl.y, C_MAIN if i == cells.size() / 2 else C_VIT)
	c.tags = ["escritorio", "salas"]
	c.hours = [8, 19]
	c.days = [1, 2, 3, 4, 5]
	c.jobs = [{"job": "porteiro", "vagas": 1}, {"job": "porteiro_noite", "vagas": 1}, {"job": "analista", "vagas": k}, {"job": "recepcionista", "vagas": maxi(1, k / 3)}]


# =================================================================== residenciais

static func _kitnets(c: InteriorGen.Ctx) -> void:
	## Prédio de kitnets e quitinetes: corredor comprido e portas lado a lado, cada uma com a vida
	## de quem mora (estudante, recém-separado, casal jovem, aposentado sozinho).
	c.kind = "apartamentos"
	var p := _plan(c, 2)
	var seed0 := int(c.spec.get("semente", 1))
	for fi in c.nfl:
		var g: InteriorGen.Grid = c.grids[fi]
		var fr := p.fr
		g.ring(p.body)
		var corr := c.add_room("hall", "comum", fi, fr.rect(0, p.a + 1, fr.U, p.cw))
		for u in fr.U:
			var ca := fr.cell(u, p.a)
			g.put(ca.x, ca.y, C_WALL)
			if p.b > 0:
				var cb := fr.cell(u, p.a + p.cw + 1)
				g.put(cb.x, cb.y, C_WALL)
		_well(c, fi, p, "comum")
		var k := 0
		for which in [0, 1]:
			var depth := p.a if which == 0 else p.b
			if depth < 3:
				continue
			var uw := 4 if depth >= 6 else 5
			var br := p.band_range(which)
			var n := maxi(1, (br.y + 1) / (uw + 1))
			var sizes := InteriorGen._alloc(br.y, _rep(float(uw), n), _rep(3, n))
			if sizes.is_empty():
				continue
			var u := br.x
			for i in n:
				var du: int = sizes[i]
				var rg := _rk(p, which, u, du, 0, depth)
				k += 1
				var unit := "%d%02d" % [fi + 1, k]
				# lado da porta (na grade) = lado do corredor
				var side: int
				if p.along_x:
					side = InteriorGen.N if which == 0 else InteriorGen.S
				else:
					side = InteriorGen.W if which == 0 else InteriorGen.E
				var hp := HouseholdPlan.make(seed0 * 131 + fi * 37 + k, c.cls, 1, c.region, true)
				c.units[unit] = {"plano": hp}
				var ufr := InteriorGen.Frame.new(rg, side)
				var eu := ufr.U / 2
				# até ~40 m² é quitinete de verdade (sala-quarto com a cozinha num canto)
				var made := InteriorGen.layout_unit(c, fi, rg, side, eu, hp, unit, {"kitnet": rg.get_area() < 40})
				var dcell := ufr.cell(eu, -1)
				if g.at(dcell.x, dcell.y) == C_WALL:
					g.put(dcell.x, dcell.y, C_DOOR)
				elif not made.is_empty():
					InteriorGen._door_between(c, fi, corr, made[0])
				InteriorGen._windows_all(c, fi, made)
				u += du
				if i < n - 1:
					for kk in depth:
						var v0 := 0 if which == 0 else p.v_b()
						var cl := fr.cell(u, v0 + kk)
						g.put(cl.x, cl.y, C_WALL)
					u += 1
		_win_room(c, fi, corr, 5)
	# porta da rua no corredor
	var g0: InteriorGen.Grid = c.grids[0]
	var corr0: InteriorGen.Room = null
	for rm: InteriorGen.Room in c.rooms:
		if rm.fi == 0 and rm.tipo == "hall":
			corr0 = rm
			break
	if corr0:
		var cells := InteriorGen._edge_cells(c, 0, corr0, InteriorGen.S)
		if cells.is_empty():
			# corredor paralelo à rua: abre um vão no apartamento da frente não dá; usa a ponta
			cells = InteriorGen._edge_cells(c, 0, corr0, InteriorGen.E) + InteriorGen._edge_cells(c, 0, corr0, InteriorGen.W)
		if not cells.is_empty():
			var cl: Vector2i = cells[cells.size() / 2]
			g0.put(cl.x, cl.y, C_MAIN)
	c.tags = ["apartamentos", "kitnets"]


static func _rep(v: Variant, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(v)
	return out


static func _apartamentos_alto(c: InteriorGen.Ctx) -> void:
	## Alto padrão: um apartamento por andar (dois nos prédios largos), hall social com elevador,
	## térreo com portaria, salão de festas e academia.
	c.kind = "apartamentos"
	var body := Rect2i(1, 1, c.w - 2, c.d - 2)
	var core_w := 3
	var cx0 := body.position.x + (body.size.x - core_w) / 2
	# núcleo com 7 fileiras: pé da escada, 5 degraus e o topo, todos dentro do hall
	var core := Rect2i(cx0, body.end.y - 8, core_w, 7)
	var stair_x := core.position.x
	var stair_z := core.end.y - 2
	var two := body.size.x >= 22
	var seed0 := int(c.spec.get("semente", 1))
	for fi in c.nfl:
		var g: InteriorGen.Grid = c.grids[fi]
		g.ring(body)
		g.ring(core)
		var hall := c.add_room("hall", "comum", fi, core)
		if fi < c.nfl - 1:
			c.stairs.append({"andar": fi, "de": [stair_x, stair_z], "dir": "N", "comp": 5, "larg": 1.0})
		if fi > 0:
			for k in 5:
				g.put(stair_x, stair_z - k, C_HOLE)
		if fi == 0:
			# térreo: portaria na frente, salão de festas e academia dos lados, estacionamento no fundo
			var left := Rect2i(body.position.x, body.position.y, cx0 - 1 - body.position.x, body.size.y)
			var right := Rect2i(core.end.x + 1, body.position.y, body.end.x - core.end.x - 1, body.size.y)
			for z in range(body.position.y, body.end.y):
				g.put(cx0 - 1, z, C_WALL)
				g.put(core.end.x, z, C_WALL)
			var top := Rect2i(cx0, body.position.y, core_w, core.position.y - 1 - body.position.y)
			if top.size.y >= 2:
				var gar := c.add_room("administracao", "comum", 0, top)
				InteriorGen._door_between(c, 0, hall, gar)
			var salao := c.add_room("salao_festas", "comum", 0, left)
			var acad := c.add_room("academia", "comum", 0, right)
			InteriorGen._door_between(c, 0, hall, salao)
			InteriorGen._door_between(c, 0, hall, acad)
			_win_room(c, 0, salao, 2)
			_win_room(c, 0, acad, 2)
			_win_room(c, 0, hall, 3)
			continue
		# nenhuma porta abre em cima do buraco da escada
		var guard: Array = []
		for k in 5:
			var gz := stair_z - k
			if g.at(stair_x - 1, gz) == C_WALL:
				g.put(stair_x - 1, gz, C_MURO)
				guard.append(Vector2i(stair_x - 1, gz))
		var regions: Array = []
		var full := Rect2i(body.position.x, body.position.y, body.size.x, core.position.y - 1 - body.position.y)
		for x in range(body.position.x, body.end.x):
			g.put(x, core.position.y - 1, C_WALL)
		var side_l := Rect2i(body.position.x, core.position.y, cx0 - 1 - body.position.x, body.end.y - core.position.y)
		var side_r := Rect2i(core.end.x + 1, core.position.y, body.end.x - core.end.x - 1, body.end.y - core.position.y)
		if two:
			# a divisa entre os dois apartamentos cai no meio do núcleo: os dois encostam no hall
			var lw := cx0 + 1 - full.position.x
			regions.append([Rect2i(full.position.x, full.position.y, lw, full.size.y), side_l])
			regions.append([Rect2i(full.position.x + lw + 1, full.position.y, full.size.x - lw - 1, full.size.y), side_r])
			for z in range(full.position.y, full.end.y):
				g.put(full.position.x + lw, z, C_WALL)
		else:
			regions.append([full, side_l, side_r])
		var k := 0
		for rr: Array in regions:
			k += 1
			var unit := "%d%02d" % [fi + 1, k]
			var hp := HouseholdPlan.make(seed0 * 97 + fi * 13 + k, "A", 4 if not two else 3, c.region, true)
			c.units[unit] = {"plano": hp}
			var rg: Rect2i = rr[0]
			var made := InteriorGen.layout_unit(c, fi, rg, InteriorGen.S, rg.size.x / 2 if not two else (rg.size.x - 3 if k == 1 else 2), hp, unit)
			# hall de serviço ao lado do núcleo vira escritório/dependência do apartamento
			for ei in range(1, rr.size()):
				var extra_r: Rect2i = rr[ei]
				if extra_r.size.x < 2:
					continue
				var dep := c.add_room("escritorio" if (k == 1 and ei == 1) else "dependencia", unit, fi, extra_r)
				var ok := false
				for rm: InteriorGen.Room in made:
					if InteriorGen._door_between(c, fi, rm, dep):
						ok = true
						break
				if not ok:
					InteriorGen._door_between(c, fi, hall, dep)
				_win_room(c, fi, dep, 3)
			# janelas só agora: antes disso a parede de baixo parecia de fora
			InteriorGen._windows_all(c, fi, made)
			# porta social: do hall do elevador para o apartamento
			var linked := false
			for rm: InteriorGen.Room in made:
				if rm.tipo in ["sala", "hall", "corredor", "sala_jantar"] and InteriorGen._door_between(c, fi, hall, rm):
					linked = true
					break
			if not linked:
				for rm: InteriorGen.Room in made:
					if InteriorGen._door_between(c, fi, hall, rm):
						linked = true
						break
			if not linked:
				# hall estreito com as duas portas sociais lado a lado: abre na coluna do apartamento
				var dx := cx0 if k == 1 else core.end.x - 1
				if g.at(dx, core.position.y - 1) == C_WALL and rg.has_point(Vector2i(dx, core.position.y - 2)):
					g.put(dx, core.position.y - 1, C_DOOR)
		for cl: Vector2i in guard:
			g.put(cl.x, cl.y, C_WALL)
	var g0: InteriorGen.Grid = c.grids[0]
	g0.put(core.position.x + 1, body.end.y, C_MAIN)
	g0.put(core.position.x + 1, core.end.y, C_DOOR)
	c.tags = ["apartamentos", "alto_padrao"]
	c.jobs = [{"job": "porteiro", "vagas": 1}, {"job": "porteiro_noite", "vagas": 1}, {"job": "zelador", "vagas": 1}]


# =================================================================== acabamentos

static func finishes(c: InteriorGen.Ctx) -> void:
	## Piso e parede de cada sala pelo tipo, pela rede (pública ou particular) e pela classe.
	var tab: Dictionary = Furnisher._ints.get("acabamentos", {}).get("servicos", {})
	if tab.is_empty():
		return
	var rede := String(c.cond_extra.get("rede", "publica"))
	var keep := {}
	for rm: InteriorGen.Room in c.rooms:
		if rm.ext or c.units.has(rm.unit):
			continue
		var e: Dictionary = tab.get(rm.tipo, {})
		if e.is_empty():
			continue
		var key := "particular" if rede == "particular" or c.cls in ["A", "B"] else "publica"
		var opts: Dictionary = e.get(key, e.get("publica", {}))
		# salas do mesmo tipo no mesmo prédio usam o mesmo piso (foi comprado de uma vez)
		var ck := rm.tipo
		if not keep.has(ck):
			var f := {}
			for k in ["piso", "parede"]:
				var arr: Array = opts.get(k, [])
				if not arr.is_empty():
					f[k] = arr[c.rng.randi() % arr.size()]
			if opts.has("barrado"):
				var b: Array = opts["barrado"]
				f["barrado"] = {"sup": b[c.rng.randi() % b.size()], "altura": float(opts.get("barrado_altura", 1.5))}
			keep[ck] = f
		for k in keep[ck]:
			rm.finish[k] = keep[ck][k]
