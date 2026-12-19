class_name InteractionSystem
extends RefCounted
## Objetos com que o jogador mexe (janela, persiana, porta, computador, frigobar, cama, fogão,
## cortador de grama...) e a privacidade das salas. Tudo vem de data: os tipos e verbos de
## data/interacoes.json (escritório, estacionamento) e de data/casa.json (casa). Sem tela.
##
## Quem usa liga três consultas (Callable) para o sistema falar com o resto do jogo:
##   occupants(room: String) -> Array          ids de quem está na sala agora (sem o jogador)
##   witnesses(room: String, pos: Vector3) -> Dictionary   id -> "seen" | "heard" (IA dos NPCs)
##   partner(kind: String) -> String           id do par disponível ("caso", "conjuge") ou ""
## e escuta o sinal `performed(result)`: o resultado traz o verbo, os minutos, os efeitos nas
## necessidades, quem viu (seen_by), se foi flagrado, se há corte de cena e censura.

signal performed(result: Dictionary)
signal state_changed(obj_id: String, state: String)

const DATA_PATH := "res://data/interacoes.json"
const FLAGRA_PORTA_ABERTA := 0.2     # chance de alguém entrar se a porta só está fechada, sem trancar

var place := ""
var layout: OfficeLayout
var objects: Dictionary = {}         # id -> {id, kind, name, def, room, state, pos, approach, segs}
var rng := RandomNumberGenerator.new()
var occupants: Callable = func(_room: String) -> Array: return []
var witnesses: Callable = func(_room: String, _pos: Vector3) -> Dictionary: return {}
var partner: Callable = func(_kind: String) -> String: return ""

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = d if d is Dictionary else {}
	return _data


# ------------------------------------------------------------------ montagem

func setup_office(l: OfficeLayout) -> void:
	## Sala do chefe, arquivo e servidor do andar da empresa, conforme data/interacoes.json.
	place = "escritorio"
	layout = l
	objects.clear()
	var kinds: Dictionary = data().get("objetos", {})
	for spot: Dictionary in (data().get("lugares", {}) as Dictionary).get("escritorio", []):
		for room: String in rooms_for(str(spot.get("sala", ""))):
			for k: String in spot.get("objetos", []):
				if kinds.has(k):
					_add(k, kinds[k], room)


func setup_place(place_key: String, l: OfficeLayout, room: String) -> void:
	## Lugares avulsos (estacionamento com o carro): todos os objetos do lugar numa sala.
	place = place_key
	layout = l
	objects.clear()
	var kinds: Dictionary = data().get("objetos", {})
	for spot: Dictionary in (data().get("lugares", {}) as Dictionary).get(place_key, []):
		for k: String in spot.get("objetos", []):
			if kinds.has(k):
				_add(k, kinds[k], room)


func setup_home(l: OfficeLayout, kinds: Dictionary) -> void:
	## Casa: um objeto para cada móvel cuja receita tem entrada em casa.json "objetos".
	place = "casa"
	layout = l
	objects.clear()
	for f: Dictionary in l.furniture:
		var rid := str(f["recipe"])
		if kinds.has(rid):
			_add(rid, kinds[rid], l.room_at((f["xf"] as Transform3D).origin), f)


func rooms_for(role_key: String) -> Array:
	## Letras das salas que fazem um papel (sala do chefe, arquivo...) pelo nome em salas_por_papel.
	var names: Array = (data().get("salas_por_papel", {}) as Dictionary).get(role_key, [])
	var out: Array = []
	for letter: String in layout.rooms:
		if str((layout.rooms[letter] as Dictionary).get("nome", "")) in names:
			out.append(letter)
	return out


func _add(kind: String, def: Dictionary, room: String, furn: Dictionary = {}) -> Dictionary:
	var id := "%s:%s" % [room, kind]
	var n := 2
	while objects.has(id):
		id = "%s:%s_%d" % [room, kind, n]
		n += 1
	var estados: Array = def.get("estados", [])
	var o := {"id": id, "kind": kind, "name": str(def.get("nome", kind)), "def": def, "room": room,
		"state": str(def.get("inicial", estados[0] if not estados.is_empty() else "")),
		"pos": layout.room_center(room), "approach": layout.room_center(room), "segs": []}
	if not furn.is_empty():
		o["pos"] = (furn["xf"] as Transform3D).origin
		o["approach"] = o["pos"]
		for s: Dictionary in layout.slots:
			if int(s["furn"]) == layout.furniture.find(furn):
				o["approach"] = s["approach"]
				break
	else:
		_anchor(o)
	objects[id] = o
	return o


func _anchor(o: Dictionary) -> void:
	## Onde fica e por onde se chega a cada tipo de objeto do escritório.
	var room: String = o["room"]
	var kind: String = o["kind"]
	match kind:
		"porta":
			for d: Dictionary in layout.doors:
				if d["left"] == room or d["right"] == room:
					o["segs"].append([d["a"], d["b"]])
			if not (o["segs"] as Array).is_empty():
				var s: Array = o["segs"][0]
				var mid: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5
				o["pos"] = Vector3(mid.x, 0, mid.y)
				o["approach"] = _inside_near(room, o["pos"])
		"persiana", "janela":
			var want := ["vidro", "fachada"] if kind == "persiana" else ["fachada"]
			for w: Dictionary in layout.walls:
				if (w["left"] == room or w["right"] == room) and w["kind"] in want:
					o["segs"].append([w["a"], w["b"], w["kind"], w["left"] == room])
			if not (o["segs"] as Array).is_empty():
				var s: Array = o["segs"][0]
				var mid: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5
				o["pos"] = Vector3(mid.x, 0, mid.y)
				o["approach"] = _inside_near(room, o["pos"])
		"computador", "mesa_chefe", "frigobar", "sofa_chefe":
			var recipe: String = {"computador": "mesa_diretor", "mesa_chefe": "mesa_diretor", "frigobar": "frigobar", "sofa_chefe": "sofa"}[kind]
			for i in layout.furniture.size():
				var f: Dictionary = layout.furniture[i]
				if f["recipe"] == recipe and layout.room_at((f["xf"] as Transform3D).origin) == room:
					o["pos"] = (f["xf"] as Transform3D).origin
					o["approach"] = o["pos"]
					for s: Dictionary in layout.slots:
						if int(s["furn"]) == i:
							o["approach"] = s["approach"]
							break
					break


func _inside_near(room: String, p: Vector3) -> Vector3:
	## Ponto livre dentro da sala, perto de p (um passo para dentro da parede ou porta).
	var best := layout.room_center(room)
	var bd := INF
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var q := p + Vector3(dx * 0.35, 0, dz * 0.35)
			if layout.room_at(q) != room:
				continue
			var c := layout.to_cell(q)
			if layout.nav.is_point_solid(c):
				continue
			var d := q.distance_squared_to(p)
			if d > 0.15 and d < bd:
				bd = d
				best = q
	return best


# ------------------------------------------------------------------ consulta

func in_room(room: String) -> Array:
	var out: Array = []
	for o: Dictionary in objects.values():
		if o["room"] == room:
			out.append(o)
	return out


func find_kind(kind: String, room := "") -> Dictionary:
	for o: Dictionary in objects.values():
		if o["kind"] == kind and (room == "" or o["room"] == room):
			return o
	return {}


func is_reserved_room(room: String) -> bool:
	## A sala pode ficar reservada (tem porta que fecha ou é marcada assim)?
	var r: Dictionary = layout.rooms.get(room, {})
	if bool(r.get("externa", false)):
		return false
	if bool(r.get("reservada", false)):
		return true
	return not find_kind("porta", room).is_empty() or not find_kind("carro", room).is_empty()


func closed_enough(room: String) -> Dictionary:
	## {ok, why}: portas, persianas e janelas da sala no estado que tapa a vista e o som.
	if not is_reserved_room(room):
		return {"ok": false, "why": "aqui não dá para ter privacidade"}
	for o: Dictionary in in_room(room):
		var def: Dictionary = o["def"]
		var vis: Array = def.get("bloqueia_visao", [])
		var som: Array = def.get("bloqueia_som", [])
		if not vis.is_empty() and not o["state"] in vis:
			return {"ok": false, "why": "%s está %s" % [str(o["name"]).to_lower(), o["state"]]}
		if not som.is_empty() and not o["state"] in som:
			return {"ok": false, "why": "%s está %s" % [str(o["name"]).to_lower(), o["state"]]}
	return {"ok": true, "why": ""}


func is_private(room: String, allowed: Array = []) -> Dictionary:
	var c := closed_enough(room)
	if not c["ok"]:
		return c
	for who: Variant in occupants.call(room):
		if not str(who) in allowed:
			return {"ok": false, "why": "tem gente na sala"}
	return {"ok": true, "why": ""}


func verbs(obj_id: String) -> Array:
	## Verbos do objeto com {ok, why} já avaliados, para a interface mostrar ou esconder.
	var o: Dictionary = objects.get(obj_id, {})
	if o.is_empty():
		return []
	var out: Array = []
	for v: Dictionary in (o["def"] as Dictionary).get("verbos", []):
		var row := v.duplicate()
		var chk := check(o, v)
		row["ok"] = chk["ok"]
		row["why"] = chk["why"]
		out.append(row)
	return out


func check(o: Dictionary, v: Dictionary, partner_id := "") -> Dictionary:
	var de: Array = v.get("de", [])
	if not de.is_empty() and not o["state"] in de:
		return {"ok": false, "why": "%s já está %s" % [str(o["name"]).to_lower(), o["state"]], "partner": ""}
	var p := partner_id
	var need_p := str(v.get("requer_parceiro", v.get("requer_familia", "")))
	if need_p != "" and p == "":
		p = str(partner.call(need_p))
		if p == "":
			return {"ok": false, "why": "não tem ninguém com quem fazer isso aqui" if need_p == "caso" else "seu par não está aqui", "partner": ""}
	if bool(v.get("requer_privacidade", false)):
		var priv := is_private(o["room"], [p] if p != "" else [])
		if not priv["ok"]:
			return {"ok": false, "why": priv["why"], "partner": p}
	return {"ok": true, "why": "", "partner": p}


# ------------------------------------------------------------------ ação

func perform(obj_id: String, verb_id: String, partner_id := "") -> Dictionary:
	var o: Dictionary = objects.get(obj_id, {})
	if o.is_empty():
		return {"ok": false, "why": "objeto não existe"}
	var v: Dictionary = {}
	for vv: Dictionary in (o["def"] as Dictionary).get("verbos", []):
		if vv["id"] == verb_id:
			v = vv
	if v.is_empty():
		return {"ok": false, "why": "não dá para fazer isso aqui"}
	var chk := check(o, v, partner_id)
	if not chk["ok"]:
		return {"ok": false, "why": chk["why"]}
	if v.has("para"):
		o["state"] = str(v["para"])
		state_changed.emit(obj_id, o["state"])
	var r := {"ok": true, "why": "", "obj": obj_id, "kind": o["kind"], "room": o["room"], "verb": verb_id,
		"name": str(v.get("nome", verb_id)), "minutes": float(v.get("min", 0.0)), "effects": v.get("efeitos", {}),
		"cut": bool(v.get("corte_de_cena", false)), "censor": bool(v.get("censura", false)),
		"partner": chk["partner"], "seen_by": {}, "flagrado_por": "", "visto_como": str(v.get("visto_como", "")),
		"testemunha": v.get("testemunha", {}), "abre": str(v.get("abre", "")), "vai_para": str(v.get("vai_para", "")),
		"casa": v.get("casa", {}), "familia": v.get("familia", {}), "fim_do_dia": bool(v.get("fim_do_dia", false)),
		"junta_familia": bool(v.get("junta_familia", false))}
	if bool(v.get("requer_privacidade", false)):
		# privado, mas porta só encostada: alguém pode abrir sem bater
		var porta := find_kind("porta", o["room"])
		if not porta.is_empty() and porta["state"] != "trancada" and rng.randf() < FLAGRA_PORTA_ABERTA:
			var w: Dictionary = witnesses.call(o["room"], o["pos"])
			if not w.is_empty():
				r["flagrado_por"] = str(w.keys()[rng.randi() % w.size()])
				r["seen_by"] = {r["flagrado_por"]: "seen"}
				r["visto_como"] = str(v.get("flagra", "pegou o chefe numa situação constrangedora"))
	elif r["visto_como"] != "":
		r["seen_by"] = witnesses.call(o["room"], o["pos"])
	performed.emit(r)
	return r


# ------------------------------------------------------------------ salvar

func to_save() -> Dictionary:
	var st := {}
	for id: String in objects:
		st[id] = objects[id]["state"]
	return {"lugar": place, "estados": st}


func from_save(d: Dictionary) -> void:
	var st: Dictionary = d.get("estados", {})
	for id: String in st:
		if objects.has(id):
			objects[id]["state"] = str(st[id])
			state_changed.emit(id, objects[id]["state"])
