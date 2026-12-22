class_name HomeLife
extends RefCounted
## Vida dentro dos prédios do mapa gerado. Na agenda (RegionSim), quem está em casa, no trabalho
## ou fazendo compras fica "dentro" (Person.AWAY), sem corpo. Quando o interior de verdade daquele
## prédio é montado perto do jogador (InteriorStreamer), essas pessoas ganham corpo lá dentro e
## usam a mobília certa da própria unidade: dormem na própria cama, tomam café, almoçam e jantam
## na mesa (alguém da casa cozinha antes), veem TV no sofá, as crianças brincam e estudam, os
## jovens ficam no computador. O banheiro é privado: a pessoa entra e some até sair (ninguém é
## mostrado tomando banho ou no vaso). No trabalho, o funcionário ocupa o posto de funcionário
## (balcão, caixa, prateleira, forno, mesa) e troca de posto ao longo do turno; o cliente compra
## e paga. Um pouco antes do compromisso seguinte a pessoa anda até a porta e a agenda segue
## dali (RegionSim._next leva para a rua pela escada da entrada).
## Horários, pesos e falas em data/life/casa.json.

const SCAN := 0.5
const ELEVATOR_FLOORS := 4

var reg: RegionSim
var streamer: InteriorStreamer
var cfg: Dictionary = {}
var sites: Dictionary = {}       # id do mapa -> {b, bid, mid, units, dwell, grids, stairs, beds, cook, talk_t, fresh}
var inside: Dictionary = {}      # id da pessoa -> Person (com corpo lá dentro ou no banheiro)
var stats := {"entraram": 0, "sairam": 0, "atividades": {}, "falas": 0, "banheiro": 0, "camas": 0, "postos": 0, "sem_mobilia": 0}
var _scan_t := 0.0
var _r := RandomNumberGenerator.new()


func setup(r: RegionSim, s: InteriorStreamer) -> void:
	reg = r
	streamer = s
	cfg = DB._read("life/casa.json", {})
	_r.seed = 4409
	s.built.connect(_on_built)
	s.dropped.connect(_on_dropped)
	for id: int in s.live:
		_on_built(s.live[id]["b"])


static func is_in(p: Person, map_id: int) -> bool:
	## Em casa (ou no prédio) para as outras regras: com ou sem corpo lá dentro.
	if int(p.get_meta("predio_atual", -1)) != map_id:
		return false
	return p.state == Person.AWAY or String(p.goal.get("act", "")) == "dentro"


static func busy_inside(p: Person) -> bool:
	return String(p.goal.get("act", "")) == "dentro"


# ------------------------------------------------------------------ prédios montados

func _map_id(b: Building) -> int:
	for id: int in streamer.live:
		if streamer.live[id]["b"] == b:
			return id
	return -1


func _on_built(b: Building) -> void:
	var mid := _map_id(b)
	if mid < 0 or b.plan == null:
		return
	sites[mid] = _make_site(mid, b)
	_scan(true)


func _on_dropped(b: Building) -> void:
	for mid: int in sites.keys():
		if sites[mid]["b"] != b:
			continue
		for pid: int in inside.keys():
			var p: Person = inside[pid]
			if int(p.goal.get("site", -1)) == mid:
				_to_away(p, false)
		sites.erase(mid)


func _make_site(mid: int, b: Building) -> Dictionary:
	var units := {}                  # unidade -> [uid]
	var all: Array = []
	for uid: int in b.object_uids:
		if uid < 0 or uid >= streamer.index.objects.size():
			continue
		var o: Dictionary = streamer.index.objects[uid]
		if int(o.get("building", -1)) != b.bid or (o["slots"] as Array).is_empty():
			continue
		all.append(uid)
		var u := String(o.get("unit", ""))
		if not units.has(u):
			units[u] = []
		units[u].append(uid)
	# Moradias: grupos de unidades com cama ("casa", "casa_2"... formam uma só; cada apartamento é um).
	var groups := {}
	for u: String in b.units:
		var beds: Array = b.units[u].get("beds", [])
		if beds.is_empty() and not _has_bed(units.get(u, [])):
			continue
		var key := "casa" if u.begins_with("casa") else u
		if not groups.has(key):
			groups[key] = []
		groups[key].append(u)
	var keys := groups.keys()
	# 101, 102... 201 em ordem de número (a ordem de texto poria 1001 antes de 101)
	keys.sort_custom(func(x: String, y: String) -> bool:
		var nx := int(x) if x.is_valid_int() else -1
		var ny := int(y) if y.is_valid_int() else -1
		return nx < ny if nx != ny else x < y)
	var dwell: Array = []
	for k: String in keys:
		var list: Array = []
		for u: String in groups[k]:
			list.append_array(units.get(u, []))
		dwell.append(list)
	var site := {"b": b, "bid": b.bid, "mid": mid, "units": units, "all": all, "dwell": dwell,
		"grids": {}, "stairs": [], "beds": {}, "talk_t": 0.0, "fresh": true}
	_build_grids(site)
	return site


func _has_bed(uids: Array) -> bool:
	for uid: int in uids:
		if "dormir" in (streamer.index.objects[uid]["activities"] as Array):
			return true
	return false


func _dwelling(p: Person, site: Dictionary) -> Array:
	## Os objetos da casa desta família (o apartamento certo do prédio).
	var dwell: Array = site["dwell"]
	if dwell.is_empty():
		return []
	var i := 0
	if p.home_unit != "casa" and p.home_unit.is_valid_int():
		i = int(p.home_unit) - 101
	return dwell[i] if i >= 0 and i < dwell.size() else []


# ------------------------------------------------------------------ caminhos dentro do prédio

func _build_grids(site: Dictionary) -> void:
	var b: Building = site["b"]
	var pl := b.plan
	var st_cells := {}
	var stairs: Array = []
	for st: Dictionary in b.def.get("escadas", []):
		var fi := int(st.get("andar", 0))
		var dv: Vector2i = BuildingBuilder.DIRS.get(st.get("dir", "N"), Vector2i(0, -1))
		var de: Array = st.get("de", [0, 0])
		var c0 := Vector2i(int(de[0]), int(de[1]))
		var comp := int(st.get("comp", 5))
		var cells: Array = []
		for k in comp:
			st_cells["%d:%d:%d" % [fi, c0.x + dv.x * k, c0.y + dv.y * k]] = true
			cells.append(c0 + dv * k)
		stairs.append({"fi": fi, "bottom": c0 - dv, "top": c0 + dv * comp, "cells": cells})
	site["stairs"] = stairs
	var grids := {}
	for fi in pl.floors.size():
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, pl.w, pl.d)
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for z in pl.d:
			for x in pl.w:
				var ok := Nav.walkable_kind(pl.kind(fi, x, z)) and not st_cells.has("%d:%d:%d" % [fi, x, z])
				g.set_point_solid(Vector2i(x, z), not ok)
		grids[fi] = g
	# móveis ocupam lugar (o ponto de chegada de cada vaga fica fora da peça)
	var inv := b.world_xf().affine_inverse()
	for uid: int in site["all"]:
		var o: Dictionary = streamer.index.objects[uid]
		var def: Dictionary = DB.objects.get(o["def"], {})
		var tam: Array = def.get("tam", [])
		if tam.size() < 2 or "piso" in o["tags"] or not def.get("bloqueia", true):
			continue
		var g: AStarGrid2D = grids.get(maxi(int(o["floor"]), 0))
		if g == null:
			continue
		var sx := float(tam[0]) * 0.5 - 0.2
		var sz := float(tam[1]) * 0.5 - 0.2
		if sx <= 0.05 or sz <= 0.05:
			continue
		var oxf: Transform3D = o["xf"]
		var oinv := oxf.affine_inverse()
		var lc := pl.local_to_cell(inv * oxf.origin)
		var r := int(ceil(maxf(sx, sz))) + 1
		for z in range(lc.y - r, lc.y + r + 1):
			for x in range(lc.x - r, lc.x + r + 1):
				if not g.region.has_point(Vector2i(x, z)):
					continue
				var wp := b.world_xf() * pl.cell_center(x, z)
				var lp := oinv * Vector3(wp.x, oxf.origin.y, wp.z)
				if absf(lp.x) < sx and absf(lp.z) < sz:
					g.set_point_solid(Vector2i(x, z), true)
	site["grids"] = grids


func _cell_world(site: Dictionary, fi: int, c: Vector2i) -> Vector3:
	var b: Building = site["b"]
	return b.world_xf() * (b.plan.cell_center(c.x, c.y) + Vector3(0, b.plan.floor_y(fi), 0))


func _cell_of(site: Dictionary, q: Vector3) -> Vector2i:
	var b: Building = site["b"]
	return b.plan.local_to_cell(b.world_xf().affine_inverse() * q)


func _free_near(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	if g.region.has_point(c) and not g.is_point_solid(c):
		return c
	for r in range(1, 5):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var q := c + Vector2i(dx, dz)
				if g.region.has_point(q) and not g.is_point_solid(q):
					return q
	return Vector2i(-1, -1)


func _leg(site: Dictionary, fi: int, a: Vector3, b: Vector3, out: PackedVector3Array) -> void:
	var g: AStarGrid2D = site["grids"].get(fi)
	if g == null:
		out.append(b)
		return
	var ca := _free_near(g, _cell_of(site, a))
	var cb := _free_near(g, _cell_of(site, b))
	if ca.x < 0 or cb.x < 0:
		out.append(b)
		return
	var ids := g.get_id_path(ca, cb, true)
	# puxa o caminho: só os cantos
	var last_dir := Vector2i(9, 9)
	for i in ids.size():
		if i == 0:
			continue
		var d: Vector2i = ids[i] - ids[i - 1]
		if d != last_dir and i > 1:
			out.append(_cell_world(site, fi, ids[i - 1]))
		last_dir = d
	if ids.size() > 1:
		out.append(_cell_world(site, fi, ids[ids.size() - 1]))
	out.append(b)


func path(site: Dictionary, from: Vector3, fa: int, to: Vector3, fb: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var cur := from
	var level := fa
	var guard := 0
	while level != fb and guard < 12:
		guard += 1
		var up := fb > level
		var st: Dictionary = {}
		for s: Dictionary in site["stairs"]:
			if int(s["fi"]) == (level if up else level - 1):
				st = s
		if st.is_empty():
			break
		var lower := int(st["fi"])
		var cells: Array = st["cells"]
		var y0 := (site["b"] as Building).plan.floor_y(lower)
		var y1 := (site["b"] as Building).plan.floor_y(lower + 1)
		if up:
			var foot := _cell_world(site, lower, st["bottom"])
			_leg(site, level, cur, foot, out)
			for k in cells.size():
				var w := _cell_world(site, lower, cells[k])
				w.y += (y1 - y0) * float(k + 1) / float(cells.size() + 1)
				out.append(w)
			cur = _cell_world(site, lower + 1, st["top"])
			out.append(cur)
			level += 1
		else:
			var head := _cell_world(site, lower + 1, st["top"])
			_leg(site, level, cur, head, out)
			for k in range(cells.size() - 1, -1, -1):
				var w := _cell_world(site, lower, cells[k])
				w.y += (y1 - y0) * float(k + 1) / float(cells.size() + 1)
				out.append(w)
			cur = _cell_world(site, lower, st["bottom"])
			out.append(cur)
			level -= 1
	_leg(site, level, cur, to, out)
	return out


# ------------------------------------------------------------------ quem entra

func update(dt: float) -> void:
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = SCAN
		_scan(false)
	for pid: int in inside.keys():
		var p: Person = inside.get(pid)
		if p:
			_tick(p, dt)


func _scan(_initial: bool) -> void:
	if sites.is_empty():
		return
	var now := Clock.minutes
	for p: Person in reg.people:
		if p.state != Person.AWAY or inside.has(p.id):
			continue
		var mid := int(p.get_meta("predio_atual", -1))
		if mid < 0 or not sites.has(mid) or now >= p.act_until or not p.alive():
			continue
		if not p.ride.is_empty() or p.away_until >= 1.0e11 or p.has_meta("filho_jogador"):
			continue
		_enter(p, sites[mid])
	for mid: int in sites:
		sites[mid]["fresh"] = false


func _role(p: Person, mid: int) -> String:
	if int(p.get_meta("predio", -1)) == mid:
		return "casa"
	var job: Dictionary = p.get_meta("trabalho", {})
	if int(job.get("bid", -2)) == mid:
		return "trabalho"
	return "cliente"


func _enter(p: Person, site: Dictionary) -> void:
	var b: Building = site["b"]
	var role := _role(p, int(site["mid"]))
	var fresh: bool = site["fresh"]
	p.goal = {"act": "dentro", "site": int(site["mid"]), "role": role, "sub": "", "t_end": 0.0,
		"volta": p.pos, "label": p.label}
	p.state = Person.ACT
	p.bid = int(site["bid"])
	p.floor_i = 0
	p.halt = false
	p.running = false
	p.path = PackedVector3Array()
	p.path_i = 0
	p.pos = b.entrance_inside if b.entrance_inside != Vector3.ZERO else b.world_xf().origin
	p.pose = "em_pe"
	p.seat = 0.0
	inside[p.id] = p
	stats["entraram"] += 1
	if not fresh and role == "casa":
		_chat(p, site, "chegar", true)
	_choose(p, site, fresh)


func _to_away(p: Person, keep_inside_flag: bool) -> void:
	## Volta a ser só a agenda (sem corpo), no ponto da porta.
	_release_slot(p)
	inside.erase(p.id)
	var back: Variant = p.goal.get("volta", p.get_meta("porta", p.pos))
	var lbl := String(p.goal.get("label", p.label))
	p.state = Person.AWAY
	p.bid = -1
	p.floor_i = 0
	p.pose = "em_pe"
	p.seat = 0.0
	p.path = PackedVector3Array()
	p.path_i = 0
	p.pos = back
	p.label = lbl
	if not keep_inside_flag:
		p.goal = {}
	stats["sairam"] += 1


func ready_to_leave(p: Person) -> bool:
	## A agenda pede a próxima saída: só depois de chegar na porta (ou se ninguém está vendo).
	return bool(p.goal.get("na_porta", false)) or not p.on_screen or not sites.has(int(p.goal.get("site", -1)))


func release(p: Person) -> void:
	_to_away(p, false)


func stay(p: Person, until: float, label: String) -> void:
	## O compromisso seguinte é no mesmo prédio: continua dentro, sem sair pela porta.
	p.act_until = until
	p.goal["label"] = label
	p.goal.erase("na_porta")
	if String(p.goal.get("sub", "")) == "sair":
		p.goal["t_end"] = 0.0


# ------------------------------------------------------------------ o que fazer agora

static func age_group(age: int) -> String:
	if age <= 12:
		return "crianca"
	if age <= 22:
		return "jovem"
	if age >= 65:
		return "idoso"
	return "adulto"


func _asleep_hours(p: Person) -> bool:
	var w: Array = cfg.get("sono", {}).get(age_group(p.age), [22.5, 6.0])
	var h := Clock.hour_f()
	var a := float(w[0])
	var z := float(w[1])
	return h >= a or h < z if a > z else (h >= a and h < z)


func _wake_minutes(p: Person) -> float:
	var w: Array = cfg.get("sono", {}).get(age_group(p.age), [22.5, 6.0])
	return fposmod(float(w[1]) - Clock.hour_f(), 24.0) * 60.0


func _meal_now() -> Dictionary:
	var h := Clock.hour_f()
	for m: Dictionary in cfg.get("refeicoes", []):
		if h >= float(m["de"]) and h < float(m["ate"]):
			return m
	return {}


func _meal_soon() -> Dictionary:
	var h := Clock.hour_f()
	for m: Dictionary in cfg.get("refeicoes", []):
		var lead := float(m.get("cozinha", 0)) / 60.0
		if lead > 0.0 and h >= float(m["de"]) - lead and h < float(m["de"]):
			return m
	return {}


func _cook_of(p: Person) -> int:
	## Quem cozinha hoje: um adulto da casa que está em casa, revezando por dia.
	var adults: Array = []
	for oid: int in p.get_meta("familia", [p.id]):
		var q: Person = reg.by_id.get(oid)
		if q and q.alive() and q.age >= 18 and is_in(q, int(q.get_meta("predio", -1))) and int(q.get_meta("predio_atual", -1)) == int(p.get_meta("predio", -2)):
			adults.append(oid)
	if adults.is_empty():
		return -1
	adults.sort()
	return adults[Clock.day() % adults.size()]


func _choose(p: Person, site: Dictionary, placed := false) -> void:
	var role := String(p.goal.get("role", "casa"))
	var now := Clock.minutes
	var margin := float(cfg.get("saida_antes", 10))
	if now >= p.act_until - margin and not reg.stays_inside(p):
		_go_door(p, site)
		return
	var pick: Dictionary
	match role:
		"casa":
			pick = _home_pick(p, site)
		"trabalho":
			pick = _work_pick(p, site)
		_:
			pick = _shop_pick(p, site)
	if pick.is_empty():
		# sem mobilia que sirva: fica de pé num cômodo da casa, à toa
		stats["sem_mobilia"] += 1
		pick = {"aid": "esperar_livre", "uid": -1, "si": -1, "mins": 15.0, "pos": _room_spot(p, site), "fi": 0}
	var mins := minf(float(pick["mins"]), maxf(reg.inside_until(p) - margin - now, 2.0))
	# a mesma coisa no mesmo lugar (dormindo, vendo TV): só continua, sem levantar e voltar
	if not bool(p.goal.get("walk", false)) and String(p.goal.get("sub", "")) == String(pick["aid"]) and int(p.goal.get("obj", -1)) == int(pick.get("uid", -1)) and int(pick.get("uid", -1)) >= 0 and int(p.goal.get("slot", -1)) == int(pick.get("si", -1)):
		p.goal["t_end"] = now + mins
		return
	_go(p, site, pick, mins, placed)


func _weighted(table: Dictionary) -> String:
	var total := 0.0
	for k: String in table:
		total += float(table[k])
	var x := _r.randf() * total
	for k: String in table:
		x -= float(table[k])
		if x <= 0.0:
			return k
	return table.keys()[0] if not table.is_empty() else ""


func _dur(aid: String) -> float:
	var d: Array = cfg.get("duracao", {}).get(aid, DB.activities.get(aid, {}).get("duracao", [10, 25]))
	return _r.randf_range(float(d[0]), float(d[1]))


func _find(uids: Array, aid: String, p: Person, role := "") -> Array:
	## [uid, vaga] livre para a atividade, mais perto de quem vai usar.
	var best: Array = []
	var bd := INF
	for uid: int in uids:
		var o: Dictionary = streamer.index.objects[uid]
		if not aid in (o["activities"] as Array):
			continue
		var si := _slot(o, role, p)
		if si < 0:
			continue
		var d := (o["pos"] as Vector3).distance_squared_to(p.pos) + absf(float(o["floor"]) - p.floor_i) * 40.0
		if d < bd:
			bd = d
			best = [uid, si]
	return best


func _home_pick(p: Person, site: Dictionary) -> Dictionary:
	var uids := _dwelling(p, site)
	if uids.is_empty():
		return {}
	var day := Clock.day()
	if p.age < 2:
		# bebê fica no berço (ou na cama) o tempo todo dentro de casa
		var crib := _bed_for(p, site, uids)
		if crib.is_empty():
			return {}
		return {"aid": "dormir" if _asleep_hours(p) else "cochilar", "uid": crib[0], "si": crib[1], "mins": 60.0}
	# dormir
	if _asleep_hours(p):
		var bed := _bed_for(p, site, uids)
		var sofa := false
		if bed.is_empty():
			bed = _find(uids, "cochilar", p)     # casa cheia: dorme no sofá
			sofa = true
		if not bed.is_empty():
			_chat(p, site, "deitar", false)
			return {"aid": "dormir", "uid": bed[0], "si": bed[1], "mins": _wake_minutes(p) + _r.randf_range(-10.0, 20.0), "nome": _label("sofa") if sofa else ""}
	# cozinhar antes da refeição
	var soon := _meal_soon()
	if not soon.is_empty() and _cook_of(p) == p.id and int(p.get_meta("cozinhou", -1)) != day * 10 + int(soon.get("cozinha", 0)):
		var stove := _find(uids, "cozinhar", p)
		if not stove.is_empty():
			p.set_meta("cozinhou", day * 10 + int(soon.get("cozinha", 0)))
			var until_meal := (float(soon["de"]) - Clock.hour_f()) * 60.0
			return {"aid": "cozinhar", "uid": stove[0], "si": stove[1], "mins": clampf(until_meal, 8.0, float(soon["cozinha"]))}
	# refeição na mesa
	var meal := _meal_now()
	var key := "%d:%s" % [day, String(meal.get("nome", ""))]
	if not meal.is_empty() and String(p.get_meta("refeicao", "")) != key:
		var aid := String(meal["act"])
		var seat := _find(uids, aid, p)
		if seat.is_empty():
			seat = _find(uids, "comer", p)
		if seat.is_empty():
			seat = _find(uids, "descansar", p)
		if not seat.is_empty():
			p.set_meta("refeicao", key)
			p.needs["fome"] = 1.0
			return {"aid": aid, "uid": seat[0], "si": seat[1], "mins": float(meal.get("min", 20)) + _r.randf_range(-4.0, 8.0)}
	# lição de casa (dia de semana)
	if p.age >= 6 and p.age <= 17 and not Clock.is_weekend():
		var h := Clock.hour_f()
		for w: Array in cfg.get("estudo", []):
			if h >= float(w[0]) and h < float(w[1]) and int(p.get_meta("estudou", -1)) != day * 100 + int(w[0]):
				var desk := _find(uids, "estudar", p)
				if not desk.is_empty():
					p.set_meta("estudou", day * 100 + int(w[0]))
					return {"aid": "estudar", "uid": desk[0], "si": desk[1], "mins": _dur("estudar")}
	# o resto do tempo
	var table: Dictionary = (cfg.get("lazer", {}).get(age_group(p.age), {}) as Dictionary).duplicate()
	if not _has_tag(uids, "tv"):
		table.erase("assistir_tv")
	var last := String(p.goal.get("sub", ""))
	if table.has(last) and table.size() > 1:
		table[last] = float(table[last]) * 0.25
	for i in 6:
		var aid := _weighted(table)
		if aid == "":
			break
		if aid == "banheiro":
			var spot := _bath_spot(p, site, uids)
			if not spot.is_empty():
				return {"aid": "banheiro", "uid": -1, "si": -1, "mins": _dur("banheiro"), "pos": spot[0], "fi": spot[1]}
			table.erase(aid)
			continue
		var got := _find(uids, aid, p)
		if not got.is_empty():
			return {"aid": aid, "uid": got[0], "si": got[1], "mins": _dur(aid)}
		table.erase(aid)
	var any := _find(uids, "descansar", p)
	if not any.is_empty():
		return {"aid": "descansar", "uid": any[0], "si": any[1], "mins": _dur("descansar")}
	return {}


func _slot(o: Dictionary, role: String, p: Person) -> int:
	## Vaga livre (ou a que a própria pessoa já ocupa) com o papel pedido.
	var slots: Array = o["slots"]
	for i in slots.size():
		var s: Dictionary = slots[i]
		var u := int(s["user"])
		if (u < 0 or u == p.id) and (role == "" or s["role"] == role or (role == "cliente" and s["role"] == "")):
			return i
	return -1


func _has_tag(uids: Array, tag: String) -> bool:
	for uid: int in uids:
		if tag in (streamer.index.objects[uid]["tags"] as Array):
			return true
	return false


func _bath_spot(p: Person, site: Dictionary, uids: Array) -> Array:
	## Porta do banheiro da casa (a pessoa entra e some até sair).
	for uid: int in uids:
		var o: Dictionary = streamer.index.objects[uid]
		if "usar_banheiro" in (o["activities"] as Array) or "banho" in (o["activities"] as Array):
			var occupied := false
			for qid: int in inside:
				var q: Person = inside[qid]
				if q != p and String(q.goal.get("sub", "")) == "banheiro" and int(q.goal.get("bath", -1)) == uid:
					occupied = true
			if occupied:
				continue
			var s: Dictionary = o["slots"][0]
			p.goal["bath"] = uid
			return [s["approach"], maxi(int(o["floor"]), 0)]
	return []


func _bed_for(p: Person, site: Dictionary, uids: Array) -> Array:
	## Cada um dorme sempre na mesma cama: o casal na de casal, criança pequena no berço.
	var beds: Dictionary = site["beds"]
	if beds.has(p.id):
		var got: Array = beds[p.id]
		var o: Dictionary = streamer.index.objects[got[0]]
		var u := int(o["slots"][got[1]]["user"])
		if u < 0 or u == p.id:
			return got
	var taken := {}
	for oid: int in beds:
		taken["%d:%d" % [beds[oid][0], beds[oid][1]]] = oid
	var partner := -1
	if p.age >= 18:
		for oid: int in p.get_meta("familia", []):
			var q: Person = reg.by_id.get(oid)
			if q and q != p and q.age >= 18 and absi(q.age - p.age) <= 18 and (p.relation_to(q.id) == "conjuge" or q.last == p.last) and beds.has(oid):
				partner = oid
				break
	var best: Array = []
	var bs := -INF
	for uid: int in uids:
		var o: Dictionary = streamer.index.objects[uid]
		if not "dormir" in (o["activities"] as Array):
			continue
		var tags: Array = o["tags"]
		for si in (o["slots"] as Array).size():
			var su := int(o["slots"][si]["user"])
			if taken.has("%d:%d" % [uid, si]) or (su >= 0 and su != p.id):
				continue
			var score := 0.0
			var double := "cama_casal" in tags
			# berço só para bebê; menor de idade nunca divide cama com adulto
			if "berco" in tags and p.age >= 3:
				continue
			if _shares_with_other_age(uid, si, p, beds):
				continue
			if p.age < 3:
				score += 6.0 if "berco" in tags else -2.0
			elif p.age < 18:
				score += -3.0 if double else 2.0
				score += -4.0 if "berco" in tags else 0.0
			else:
				score += 2.0 if double else 0.0
				score += -6.0 if "berco" in tags else 0.0
				if partner >= 0 and int(beds[partner][0]) == uid:
					score += 8.0
			if "sofa" in tags or "rede" in tags:
				score -= 3.0
			if score > bs:
				bs = score
				best = [uid, si]
	if not best.is_empty():
		beds[p.id] = best
		stats["camas"] += 1
	return best


func _shares_with_other_age(uid: int, si: int, p: Person, beds: Dictionary) -> bool:
	for oid: int in beds:
		if oid == p.id or int(beds[oid][0]) != uid or int(beds[oid][1]) == si:
			continue
		var q: Person = reg.by_id.get(oid)
		if q and (q.age >= 18) != (p.age >= 18):
			return true
	return false


func _work_pick(p: Person, site: Dictionary) -> Dictionary:
	## Funcionário: um posto de funcionário de verdade, trocando ao longo do turno.
	var all: Array = site["all"]
	var options: Array = []
	for uid: int in all:
		var o: Dictionary = streamer.index.objects[uid]
		var si := _slot(o, "funcionario", p)
		if si < 0 or String(o["slots"][si]["role"]) != "funcionario":
			continue
		for aid: String in o["activities"]:
			if DB.activities.get(aid, {}).get("trabalho", false):
				options.append([uid, si, aid])
				break
	var tcfg: Dictionary = cfg.get("trabalho", {})
	# pausa do café ou conversa no corredor, de vez em quando
	if _r.randf() < float(tcfg.get("pausa", 0.15)) and String(p.goal.get("sub", "")) != "" and not String(p.goal.get("sub", "")) in tcfg.get("pausas", []):
		for aid: String in tcfg.get("pausas", []):
			var got := _find(all, aid, p, "cliente")
			if not got.is_empty():
				var pm: Array = tcfg.get("pausa_min", [5, 12])
				return {"aid": aid, "uid": got[0], "si": got[1], "mins": _r.randf_range(float(pm[0]), float(pm[1]))}
	if options.is_empty():
		# sem posto de funcionário na planta (escritório ainda mobiliado como sala): trabalha sentado
		# na mesa ou no computador que houver
		for aid: String in tcfg.get("sem_posto", []):
			var got := _find(all, aid, p, "")
			if not got.is_empty():
				var tr0: Array = tcfg.get("troca", [40, 90])
				return {"aid": aid, "uid": got[0], "si": got[1], "mins": _r.randf_range(float(tr0[0]), float(tr0[1])), "nome": _label("trabalhando")}
		return {}
	var prev := int(p.goal.get("posto", -1))
	var pick: Array = options[_r.randi() % options.size()]
	for opt: Array in options:
		if int(opt[0]) == prev and _r.randf() < 0.35:
			pick = opt
	p.goal["posto"] = int(pick[0])
	stats["postos"] += 1
	var tr: Array = cfg.get("trabalho", {}).get("troca", [40, 90])
	return {"aid": pick[2], "uid": pick[0], "si": pick[1], "mins": _r.randf_range(float(tr[0]), float(tr[1]))}


func _shop_pick(p: Person, site: Dictionary) -> Dictionary:
	## Cliente: escolhe, depois paga no caixa; em bar e restaurante senta e consome.
	var all: Array = site["all"]
	var mins_t: Dictionary = cfg.get("trabalho", {}).get("cliente_min", {})
	var last := String(p.goal.get("sub", ""))
	var order: Array = ["pagar"] if last == "fazer_compras" else []
	order.append_array(["fazer_compras", "comer_fora", "tomar_cafe", "beber", "comprar_pao", "comprar_bebida", "esperar"])
	if last == "pagar":
		order.erase("fazer_compras")
	for aid: String in order:
		var got := _find(all, aid, p, "cliente")
		if got.is_empty():
			continue
		var o: Dictionary = streamer.index.objects[got[0]]
		if String(o["slots"][got[1]]["role"]) == "funcionario":
			continue
		var mm: Array = mins_t.get(aid, [5, 10])
		return {"aid": aid, "uid": got[0], "si": got[1], "mins": _r.randf_range(float(mm[0]), float(mm[1]))}
	return {}


func _room_spot(p: Person, site: Dictionary) -> Vector3:
	var b: Building = site["b"]
	var unit_name := p.home_unit
	for key: String in b.rooms:
		var rm: Dictionary = b.rooms[key]
		if String(rm.get("unit", "")) == unit_name or (unit_name == "casa" and String(rm.get("unit", "")).begins_with("casa")):
			if int(rm.get("floor", 0)) == 0 and rm.has("center"):
				return rm["center"]
	return b.entrance_inside


# ------------------------------------------------------------------ andar e usar

func _go(p: Person, site: Dictionary, pick: Dictionary, mins: float, placed: bool) -> void:
	_release_slot(p)
	var aid := String(pick["aid"])
	var uid := int(pick.get("uid", -1))
	var si := int(pick.get("si", -1))
	var target: Vector3 = pick.get("pos", p.pos)
	var fi := int(pick.get("fi", 0))
	if uid >= 0:
		var o: Dictionary = streamer.index.objects[uid]
		var s: Dictionary = o["slots"][si]
		s["user"] = p.id                 # reserva já na saída, para ninguém sentar no mesmo lugar
		target = s["approach"]
		fi = maxi(int(o["floor"]), 0)
	p.goal["sub"] = aid
	p.goal["obj"] = uid
	p.goal["slot"] = si
	p.goal["mins"] = mins
	p.goal["dest_fi"] = fi
	p.goal.erase("na_porta")
	var ad: Dictionary = DB.activities.get(aid, {})
	var nm := String(ad.get("nome", _label("a_toa")))
	if aid == "banheiro":
		nm = _label("banheiro")
	elif aid == "esperar_livre":
		nm = String(p.goal.get("label", _label("em_casa")))
	if String(pick.get("nome", "")) != "":
		nm = String(pick["nome"])
	p.goal["nome"] = nm
	if placed or not p.on_screen and Clock.boost > 1.0:
		p.pos = target
		p.floor_i = fi
		_arrive(p, site)
		return
	_route(p, site, target, fi)
	p.goal["walk"] = true
	p.goal["stuck"] = 0.0
	p.state = Person.WALK          # a multidão (Crowd) desvia e cede a passagem no corredor
	p.pose = "andar"
	p.seat = 0.0
	p.label = _label("indo") + nm.to_lower() if aid != "banheiro" else _label("indo_banheiro")


func _go_door(p: Person, site: Dictionary) -> void:
	_release_slot(p)
	var b: Building = site["b"]
	p.goal["sub"] = "sair"
	p.goal["obj"] = -1
	p.goal["walk"] = true
	p.goal["dest_fi"] = 0
	p.goal["t_end"] = INF
	if not p.on_screen:
		p.goal["na_porta"] = true
		return
	_route(p, site, b.entrance_inside, 0)
	p.goal["stuck"] = 0.0
	p.state = Person.WALK
	p.pose = "andar"
	p.seat = 0.0
	p.label = _label("saindo")


func _route(p: Person, site: Dictionary, target: Vector3, fi: int) -> void:
	## Em prédio de quatro andares ou mais, quem muda de andar vai de elevador: anda até o hall
	## da escada (onde fica o poço), some na subida ou descida e sai no andar certo.
	var b: Building = site["b"]
	p.goal.erase("elev")
	if b.plan.floors.size() >= ELEVATOR_FLOORS and fi != p.floor_i:
		var core := _core(site, p.floor_i)
		var land := _core(site, fi)
		if core.x != INF and land.x != INF:
			p.path = path(site, p.pos, p.floor_i, core, p.floor_i)
			p.path_i = 0
			p.goal["elev"] = {"fi": fi, "land": land, "to": target, "min": 0.6 + 0.25 * absi(fi - p.floor_i)}
			return
	p.path = path(site, p.pos, p.floor_i, target, fi)
	p.path_i = 0


func _core(site: Dictionary, fi: int) -> Vector3:
	## Pé da escada daquele andar (o hall de circulação).
	for st: Dictionary in site["stairs"]:
		if int(st["fi"]) == fi:
			return _cell_world(site, fi, st["bottom"])
		if int(st["fi"]) == fi - 1:
			return _cell_world(site, fi, st["top"])
	return Vector3(INF, 0, 0)


func _arrive(p: Person, site: Dictionary) -> void:
	var aid := String(p.goal["sub"])
	p.goal["walk"] = false
	p.state = Person.ACT
	p.path = PackedVector3Array()
	p.floor_i = int(p.goal.get("dest_fi", p.floor_i))
	var now := Clock.minutes
	if aid == "sair":
		p.goal["na_porta"] = true
		p.pose = "em_pe"
		return
	p.goal["t_end"] = now + float(p.goal.get("mins", 10.0))
	p.label = String(p.goal.get("nome", ""))
	var acts: Dictionary = stats["atividades"]
	acts[aid] = int(acts.get(aid, 0)) + 1
	if aid == "banheiro":
		# privado: some atrás da porta; ninguém é mostrado no banho ou no vaso
		p.state = Person.AWAY
		p.pose = "em_pe"
		p.needs["bexiga"] = 1.0
		p.needs["higiene"] = 1.0
		stats["banheiro"] += 1
		return
	var uid := int(p.goal.get("obj", -1))
	if uid < 0:
		p.pose = "em_pe"
		return
	var o: Dictionary = streamer.index.objects[uid]
	var s: Dictionary = o["slots"][int(p.goal["slot"])]
	var ad: Dictionary = DB.activities.get(aid, {})
	p.pos = s["use"]
	p.yaw = float(s["yaw"])
	p.pose = String(s.get("pose", ad.get("pose", "em_pe")))
	p.seat = float(s.get("seat", 0.0))
	for need: String in ad.get("efeitos", {}):
		p.needs[need] = clampf(float(p.needs.get(need, 0.5)) + float(ad["efeitos"][need]) * 0.3, 0.0, 1.0)
	match aid:
		"comer", "tomar_cafe":
			_chat(p, site, "jantar" if aid == "comer" else "cafe", false)
		"cozinhar":
			_chat(p, site, "cozinha", false)
		"assistir_tv":
			_chat(p, site, "tv", false)
		"estudar":
			if String(p.goal.get("role", "")) == "casa":
				_chat(p, site, "estudar", false)


func _release_slot(p: Person) -> void:
	var uid := int(p.goal.get("obj", -1))
	var si := int(p.goal.get("slot", -1))
	if uid < 0 or si < 0 or uid >= streamer.index.objects.size():
		return
	var slots: Array = streamer.index.objects[uid]["slots"]
	if si < slots.size() and int(slots[si]["user"]) == p.id:
		slots[si]["user"] = -1
	p.goal["obj"] = -1


func _tick(p: Person, dt: float) -> void:
	var site: Dictionary = sites.get(int(p.goal.get("site", -1)), {})
	if site.is_empty() or String(p.goal.get("act", "")) != "dentro" or not p.alive():
		if inside.has(p.id) and String(p.goal.get("act", "")) != "dentro":
			# outra regra tomou conta da pessoa (susto, briga, morte): solta a vaga e esquece
			_release_slot(p)
			inside.erase(p.id)
		return
	var now := Clock.minutes
	if p.goal.has("elev_until"):
		if now < float(p.goal["elev_until"]):
			return
		var ev: Dictionary = p.goal["elev"]
		p.goal.erase("elev_until")
		p.goal.erase("elev")
		p.state = Person.WALK
		p.floor_i = int(ev["fi"])
		p.pos = ev["land"]
		p.path = path(site, p.pos, p.floor_i, ev["to"], p.floor_i)
		p.path_i = 0
		return
	if bool(p.goal.get("walk", false)):
		if p.path_i >= p.path.size():
			if p.goal.has("elev"):
				# chegou no hall: entra no elevador (sem corpo até o outro andar)
				p.goal["elev_until"] = now + float(p.goal["elev"]["min"])
				p.state = Person.AWAY
				return
			_arrive(p, site)
			return
		if p.rising > 0.0:
			p.rising -= dt
			return
		var speed := float(cfg.get("passo", 1.05)) * p.gait * maxf(Clock.boost, 1.0) * clampf(p.pace, 0.35, 1.0)
		if not _seen(p):
			speed *= 6.0          # longe dos olhos (outro andar, sem corpo): o caminho anda no passo da agenda
		var step := speed * dt
		# empacou (alguém parado no caminho estreito): depois de uns segundos passa para o ponto seguinte
		var before := p.path_i
		p.goal["stuck"] = float(p.goal.get("stuck", 0.0)) + dt
		if float(p.goal["stuck"]) > 6.0:
			p.goal["stuck"] = 0.0
			p.pos = p.path[p.path_i]
			p.path_i += 1
		while step > 0.0 and p.path_i < p.path.size():
			var to := p.path[p.path_i]
			var d := p.pos.distance_to(to)
			var flat := Vector2(to.x - p.pos.x, to.z - p.pos.z)
			if flat.length() > 0.05:
				p.yaw = atan2(flat.x, flat.y)
			if d <= step:
				p.pos = to
				step -= d
				p.path_i += 1
			else:
				p.pos = p.pos.move_toward(to, step)
				step = 0.0
		if p.path_i != before:
			p.goal["stuck"] = 0.0
		var b: Building = site["b"]
		var loc := b.locate(p.pos)
		if int(loc.get("floor", -1)) >= 0:
			p.floor_i = int(loc["floor"])
		return
	var margin := float(cfg.get("saida_antes", 10))
	if String(p.goal.get("sub", "")) == "sair":
		if now < p.act_until - margin:
			_choose(p, site)      # o compromisso seguinte ficou para dentro de casa mesmo
		return
	var leaving := now >= p.act_until - margin
	if now >= float(p.goal.get("t_end", 0.0)) or leaving:
		if p.state == Person.AWAY:
			p.state = Person.ACT     # sai do banheiro
		_choose(p, site)
		return
	# conversa na mesa e na frente da TV, um de cada vez por casa
	if p.on_screen and String(p.goal.get("sub", "")) in ["comer", "tomar_cafe", "assistir_tv"]:
		site["talk_t"] = float(site["talk_t"]) - dt
		if float(site["talk_t"]) <= 0.0:
			var every: Array = cfg.get("conversa_cada", [25, 60])
			site["talk_t"] = _r.randf_range(float(every[0]), float(every[1]))
			_chat(p, site, "jantar" if p.goal.sub == "comer" else ("cafe" if p.goal.sub == "tomar_cafe" else "tv"), true)
	elif p.on_screen and String(p.goal.get("role", "")) == "trabalho" and String(p.goal.get("sub", "")) in ["trabalhar_balcao", "trabalhar_caixa", "trabalhar_bar"]:
		site["talk_t"] = float(site["talk_t"]) - dt
		if float(site["talk_t"]) <= 0.0:
			var every2: Array = cfg.get("conversa_cada", [25, 60])
			site["talk_t"] = _r.randf_range(float(every2[0]), float(every2[1]))
			_chat(p, site, "balcao", true)


func _label(key: String) -> String:
	return String(cfg.get("rotulos", {}).get(key, key))


func _seen(p: Person) -> bool:
	if not p.on_screen:
		return false
	var nb: Variant = reg.game.npcs.bodies.get(p.id) if reg.game and reg.game.get("npcs") else null
	return nb != null and is_instance_valid(nb) and not (nb as NpcBody).hidden_by_cut


func _chat(p: Person, site: Dictionary, key: String, force: bool) -> void:
	if not p.on_screen or p.line_t > 0.0:
		return
	if not force and _r.randf() > 0.35:
		return
	if not reg.has_company(p):
		return
	var options: Array = cfg.get("falas", {}).get(key, [])
	if options.is_empty():
		return
	# criança tem as falas dela (não pergunta da conta de luz)
	if p.age < 13 and cfg.get("falas", {}).has(key + "_crianca"):
		options = cfg.falas[key + "_crianca"]
	var text := String(options[_r.randi() % options.size()])
	p.say(text, 3.5)
	site["talk_t"] = maxf(float(site.get("talk_t", 0.0)), 8.0)
	stats["falas"] += 1
