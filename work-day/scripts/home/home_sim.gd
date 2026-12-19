class_name HomeSim
extends RefCounted
## A casa depois do expediente: a planta (mesmo formato do escritório), a família com rotina por
## hora (cônjuge, filho, cachorro), o estado da casa (comida, louça, grama, roupa suja) e tudo que
## o jogador faz lá dentro pelos objetos (InteractionSystem) e pelas conversas. Lógica pura, sem
## tela; o dia acaba quando o jogador dorme (signal slept).
##
## A IA dos NPCs pode trocar a conversa padrão por uma procedural ligando
##   talk_provider: Callable(member: Dictionary, topic: Dictionary) -> Dictionary
## que devolve {fala: String, afeto: float, estresse: float}.

signal slept
signal said(member_id: String, text: String)
signal changed

const DATA_PATH := "res://data/casa.json"

var data: Dictionary = {}
var layout: OfficeLayout
var objects := InteractionSystem.new()
var family: Array = []           # {id, papel, nome, idade, sexo, especie, afeto, humor, fome, escola, rotina, conversas, sala, falou_hoje}
var house: Dictionary = {}       # comida, louca, grama, roupa_suja, sujeira_quintal
var hour := 19.0
var day := 1
var player_room := "V"
var log: Array = []              # [{hora, texto}]
var rng := RandomNumberGenerator.new()
var talk_provider := Callable()


static var _rates: Dictionary = {}


static func rates() -> Dictionary:
	## Quanto as necessidades do jogador andam por hora (data/casa.json), também no escritório.
	if _rates.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if d is Dictionary:
			_rates = (d as Dictionary).get("necessidades_por_hora", {})
	return _rates


func setup(boss_sex := "m", seed := 0) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	data = d if d is Dictionary else {}
	rng.seed = seed if seed != 0 else 77
	layout = OfficeLayout.new()
	layout.build(data)
	objects.setup_home(layout, data.get("objetos", {}))
	objects.occupants = func(room: String) -> Array: return _people_in(room)
	objects.partner = func(kind: String) -> String: return _partner(kind)
	house = (data.get("casa_inicial", {}) as Dictionary).duplicate()
	family.clear()
	for m: Dictionary in data.get("familia", []):
		var fem := boss_sex == "f"
		var opposite := bool(m.get("sexo_oposto", false))
		family.append({"id": m["id"], "papel": m["papel"], "nome": str(m.get("nome_f" if fem and opposite else "nome_m", m["id"])),
			"idade": int(m.get("idade", 0)), "sexo": ("m" if fem else "f") if opposite else "m", "especie": str(m.get("especie", "gente")),
			"afeto": 60.0, "humor": 0.6, "fome": 0.3, "escola": 50.0, "rotina": m.get("rotina", []), "conversas": m.get("conversas", []),
			"sala": "", "falou_hoje": false})
	_place_family()


# ------------------------------------------------------------------ tempo

func arrive_home(at_hour: float, d: int) -> void:
	## O jogador chega em casa (depois do trabalho). A casa sujou desde ontem.
	day = d
	hour = at_hour
	player_room = layout.room_at(layout.entrance_in)
	for m: Dictionary in family:
		m["falou_hoje"] = false
	_place_family()
	changed.emit()


func advance(minutes: float) -> void:
	if minutes <= 0.0:
		return
	hour += minutes / 60.0
	Campanha.pass_time(minutes, data.get("necessidades_por_hora", {}))
	for m: Dictionary in family:
		if m["especie"] == "cachorro":
			m["fome"] = clampf(float(m["fome"]) + 0.05 * minutes / 60.0, 0.0, 1.0)
	_place_family()


func _place_family() -> void:
	var h := fmod(hour, 24.0)
	for m: Dictionary in family:
		m["sala"] = "fora"
		for slot: Array in m["rotina"]:
			if h >= float(slot[0]) and h < float(slot[1]):
				m["sala"] = str(slot[2])
				break


func sleep_until_morning() -> void:
	## Fim do dia em casa: família ignorada esfria, a casa suja, o cachorro tem fome.
	for m: Dictionary in family:
		if not m["falou_hoje"]:
			m["afeto"] = clampf(float(m["afeto"]) - 4.0, 0.0, 100.0)
	for k: String in data.get("casa_por_dia", {}):
		house[k] = clampf(float(house.get(k, 0)) + float(data["casa_por_dia"][k]), 0.0, 100.0)
	if float(house.get("louca", 0)) > 8:
		_family_mod("conjuge", "afeto", -3)
	if float(house.get("grama", 0)) > 70:
		_log("A grama está alta e o vizinho comentou.")
	var dog := member("cachorro")
	if not dog.is_empty() and float(dog["fome"]) > 0.8:
		dog["afeto"] = clampf(float(dog["afeto"]) - 5.0, 0.0, 100.0)
		_log("%s ficou com fome e revirou o lixo." % dog["nome"])
	Campanha.apply_effects({"energia": 1.0, "higiene": -0.2, "fome": 0.2})
	day += 1
	hour = 6.5
	slept.emit()


# ------------------------------------------------------------------ família

func member(id: String) -> Dictionary:
	for m: Dictionary in family:
		if m["id"] == id:
			return m
	return {}


func members_with_player() -> Array:
	return family.filter(func(m: Dictionary) -> bool: return m["sala"] == player_room)


func _people_in(room: String) -> Array:
	var out: Array = []
	for m: Dictionary in family:
		if m["sala"] == room and m["especie"] != "cachorro":
			out.append(m["id"])
	return out


func _partner(kind: String) -> String:
	if kind == "conjuge":
		var c := member("conjuge")
		if not c.is_empty() and c["sala"] != "fora" and float(c["afeto"]) >= 40.0:
			return "conjuge"
	return ""


func _family_mod(id: String, key: String, delta: float) -> void:
	var m := member(id)
	if m.is_empty():
		return
	var top := 100.0 if key in ["afeto", "escola"] else 1.0
	m[key] = clampf(float(m.get(key, 0.0)) + delta, 0.0, top)


func talk(member_id: String, topic_id: String) -> Dictionary:
	var m := member(member_id)
	if m.is_empty():
		return {"ok": false, "why": "não tem ninguém aqui com esse nome"}
	if m["sala"] == "fora":
		return {"ok": false, "why": "%s não está em casa agora" % m["nome"]}
	var topic: Dictionary = {}
	for t: Dictionary in m["conversas"]:
		if t["id"] == topic_id:
			topic = t
	if topic.is_empty():
		return {"ok": false, "why": "não dá para fazer isso com %s" % m["nome"]}
	if float(m["afeto"]) < float(topic.get("precisa_afeto", 0)):
		return {"ok": false, "why": "%s não está no clima" % m["nome"]}
	var res := {"fala": "", "afeto": float(topic.get("afeto", 0)), "estresse": float(topic.get("estresse", 0.0))}
	if talk_provider.is_valid():
		res.merge(talk_provider.call(m, topic), true)
	elif not (topic.get("falas", []) as Array).is_empty():
		var falas: Array = topic["falas"]
		res["fala"] = str(falas[rng.randi() % falas.size()])
	player_room = str(m["sala"])
	_family_mod(member_id, "afeto", float(res["afeto"]))
	_family_mod(member_id, "escola", float(topic.get("escola", 0)))
	if bool(topic.get("passeio", false)):
		_family_mod(member_id, "fome", 0.05)
	m["falou_hoje"] = true
	Campanha.apply_effects({"estresse": float(res["estresse"]), "humor": float(res["afeto"]) * 0.01})
	advance(float(topic.get("min", 5)))
	if str(res["fala"]) != "":
		said.emit(member_id, str(res["fala"]))
		_log("%s: \"%s\"" % [m["nome"], res["fala"]])
	changed.emit()
	return {"ok": true, "fala": res["fala"], "nome": m["nome"]}


# ------------------------------------------------------------------ objetos

func use(obj_id: String, verb_id: String) -> Dictionary:
	var o: Dictionary = objects.objects.get(obj_id, {})
	if o.is_empty():
		return {"ok": false, "why": "isso não existe aqui"}
	var v: Dictionary = {}
	for vv: Dictionary in (o["def"] as Dictionary).get("verbos", []):
		if vv["id"] == verb_id:
			v = vv
	for k: String in (v.get("precisa_casa", {}) as Dictionary):
		if float(house.get(k, 0)) < float(v["precisa_casa"][k]):
			return {"ok": false, "why": "não tem %s pronta" % k if k == "comida" else "falta %s" % k}
	var need_m := str(v.get("precisa_familia", ""))
	if need_m != "" and member(need_m).get("sala", "fora") == "fora":
		return {"ok": false, "why": "%s não está em casa" % member(need_m).get("nome", need_m)}
	var r := objects.perform(obj_id, verb_id)
	if not r["ok"]:
		return r
	player_room = str(o["room"])
	Campanha.apply_effects(r["effects"])
	for k: String in (r["casa"] as Dictionary):
		house[k] = clampf(float(house.get(k, 0)) + float(r["casa"][k]), 0.0, 100.0)
	for mid: String in (r["familia"] as Dictionary):
		var fx: Dictionary = r["familia"][mid]
		for k: String in fx:
			_family_mod(mid, k, float(fx[k]))
		if not member(mid).is_empty():
			member(mid)["falou_hoje"] = true
	if r["junta_familia"]:
		for m: Dictionary in family:
			if m["sala"] != "fora":
				_family_mod(m["id"], "afeto", 2.0)
				m["falou_hoje"] = true
	advance(float(r["minutes"]))
	if r["fim_do_dia"]:
		sleep_until_morning()
	changed.emit()
	return r


func _log(t: String) -> void:
	log.append({"hora": hour, "texto": t})
	if log.size() > 60:
		log.pop_front()


func clock_text() -> String:
	var h := fmod(hour, 24.0)
	return "%02d:%02d" % [int(h), int(fmod(h * 60.0, 60.0))]


# ------------------------------------------------------------------ salvar

func to_save() -> Dictionary:
	var fam := []
	for m: Dictionary in family:
		fam.append({"id": m["id"], "afeto": m["afeto"], "humor": m["humor"], "fome": m["fome"], "escola": m["escola"]})
	return {"casa": house.duplicate(), "familia": fam, "dia": day, "objetos": objects.to_save()}


func from_save(d: Dictionary) -> void:
	house.merge(d.get("casa", {}), true)
	day = int(d.get("dia", day))
	for f: Dictionary in d.get("familia", []):
		var m := member(str(f.get("id", "")))
		if not m.is_empty():
			m.merge(f, true)
	objects.from_save(d.get("objetos", {}))
