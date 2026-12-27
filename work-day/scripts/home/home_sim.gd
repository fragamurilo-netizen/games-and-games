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
var boss_look := {}
var brief := {}
var messages := []
var life := {}
var morning := false
var evening := 0
var balance := 0
var ledger: Array = []
var stories: Array = []
var promises: Array = []
var today := {}
var target := ""
var last_action := ""
var last_member := ""
var _shower := {}  # minutos do relógio da casa, pode passar de 24 h


func after_work(sim: OfficeSim) -> void:
	## Copia apenas os dados públicos do dia. A casa não retém a simulação do escritório.
	boss_look = sim.boss.get("aparencia", {}).duplicate(true)
	boss_look["sexo"] = sim.boss.get("sexo", "m")
	var legal := int(sim.boss.get("legal_day", 0)) == sim.day
	brief = {"day": sim.day, "delivered": sim.report.get("entregues", []).size(),
		"late": sim.report.get("atrasados", []).size(), "departures": sim.report.get("saidas", []).size(),
		"cash": float(sim.money), "legal": str(sim.boss.get("legal_news", "")) if legal else "",
		"charge": int(sim.boss.get("legal_total", 0)) if legal else 0, "detained": legal and bool(sim.boss.get("detained", false))}
	brief.break_spending = sim.breaks.spent
	brief.taxi = sim.breaks.taxi
	messages.clear()
	if sim.ai.get("life") != null and sim.ai.get("life").has_method("message"):
		for e: Employee in sim.staff:
			var message: String = sim.ai.get("life").call("message", e)
			if not message.is_empty():
				messages.append({"from": e.nome, "text": message})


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
	life = JSON.parse_string(FileAccess.get_file_as_string("res://data/home_life.json"))
	balance = int(life.saldo)
	evening = 0
	day = 1
	hour = 19.0
	player_room = "V"
	morning = false
	_shower.clear()
	ledger.clear()
	stories.clear()
	promises.clear()
	log.clear()
	today.clear()
	brief.clear()
	messages.clear()
	boss_look = {"sexo": boss_sex}
	target = ""
	last_action = ""
	last_member = ""
	rng.seed = seed if seed != 0 else 77
	layout = OfficeLayout.new()
	layout.build(data)
	objects.setup_home(layout, data.get("objetos", {}))
	objects.occupants = _people_in
	objects.partner = _partner
	house = (data.get("casa_inicial", {}) as Dictionary).duplicate()
	family.clear()
	for m: Dictionary in data.get("familia", []):
		var fem := boss_sex == "f"
		var opposite := bool(m.get("sexo_oposto", false))
		family.append({"id": m["id"], "papel": m["papel"], "nome": str(m.get("nome_f" if fem and opposite else "nome_m", m["id"])),
			"idade": int(m.get("idade", 0)), "sexo": ("m" if fem else "f") if opposite else "m", "especie": str(m.get("especie", "gente")),
			"afeto": 60.0, "humor": 0.6, "fome": 0.3, "escola": 50.0, "rotina": m.get("rotina", []), "conversas": m.get("conversas", []),
			"sala": "", "falou_hoje": false, "memoria": "", "dias_juntos": 0})
	_place_family()


# ------------------------------------------------------------------ tempo

func arrive_home(at_hour: float, d: int) -> void:
	## O jogador chega em casa (depois do trabalho). A casa sujou desde ontem.
	if d <= evening:
		return
	day = d
	evening = d
	morning = false
	hour = at_hour
	target = ""
	last_action = ""
	last_member = ""
	today.clear()
	_open_evening()
	player_room = layout.room_at(layout.entrance_in)
	for m: Dictionary in family:
		m["falou_hoje"] = false
	_plan_shower()
	_place_family()
	changed.emit()


func _plan_shower() -> void:
	# O banho da noite acompanha inclusive uma volta mais tarde do jantar.
	# A variação por dia não consome o sorteio das conversas.
	var slot: Dictionary = life.banho.manha if morning else life.banho.noite
	var n := maxi(0, evening - 1)
	var interval := float(slot.intervalos[n % slot.intervalos.size()])
	var duration := float(slot.duracoes[n % slot.duracoes.size()])
	var start := maxf(hour * 60.0, float(slot.inicio)) + interval
	var limit := float(slot.limite)
	_shower = {"start":start, "duration":duration, "limit":limit,
		"state":"done" if start + duration > limit else "pending"}


func shower_occupant() -> String:
	if _shower.get("state") != "active":
		return ""
	var m := member("conjuge")
	return "conjuge" if int(m.get("idade",0)) >= 22 and m.get("sala") == "B" else ""


func bathroom_locked() -> bool:
	return not shower_occupant().is_empty()


func _shower_left() -> float:
	return maxf(0.0, float(_shower.start) + float(_shower.duration) - hour * 60.0)


func bathroom_message() -> String:
	if not bathroom_locked():
		return ""
	return str(life.banho.ocupado).format({"name":member("conjuge").nome, "minutes":maxi(1,ceili(_shower_left() - 0.00001))})


func wait_for_bathroom() -> bool:
	if not bathroom_locked():
		return false
	advance(_shower_left())
	changed.emit()
	return true


func _place_spouse(together: bool) -> void:
	if _shower.is_empty() or _shower.state == "done":
		return
	var m := member("conjuge")
	if int(m.get("idade",0)) < 22 or m.get("especie") != "gente":
		_shower.state = "done"
		return
	var now := hour * 60.0
	if now + 0.00001 < float(_shower.start):
		return
	if _shower.state == "pending":
		if player_room == "B" or together:
			# Ninguém entra durante o banho do jogador. Uma refeição em
			# família ou conversa já iniciada também termina primeiro.
			_shower.start = now + float(life.banho.folga)
			if float(_shower.start) + float(_shower.duration) > float(_shower.limit):
				_shower.state = "done"
			elif not _shower.get("deferred", false):
				_shower.deferred = true
				_log(str(life.banho.adiado).format({"name":m.nome}))
			return
		if _shower_left() <= 0.00001 or m.sala == "fora":
			# Uma atividade longa, como cozinhar, pode atravessar a janela inteira.
			_shower.state = "done"
			return
		_shower.state = "active"
		_log(str(life.banho.entrou).format({"name":m.nome}))
	if _shower_left() <= 0.00001:
		_shower.state = "done"
		_log(str(life.banho.saiu).format({"name":m.nome}))
		return
	m.sala = "B"


func _arrange_shower(topic: String, minutes: float, speech: Dictionary) -> void:
	var now := hour * 60.0 + minutes
	# O pedido de preferência reserva tempo para os 15 minutos do banho.
	var start := now if topic == "banho_agora" else now + float(life.banho.prioridade)
	if _shower.get("state") != "pending":
		speech.fala = life.banho.depois
	elif start + float(_shower.duration) > float(_shower.limit) or player_room == "B":
		speech.fala = life.banho.tarde
	else:
		_shower.start = start if topic == "banho_agora" else maxf(start, float(_shower.start))


func advance(minutes: float, together := false) -> void:
	if minutes <= 0.0:
		return
	hour += minutes / 60.0
	Campanha.pass_time(minutes, data.get("necessidades_por_hora", {}))
	for m: Dictionary in family:
		if m["especie"] == "cachorro":
			m["fome"] = clampf(float(m["fome"]) + 0.05 * minutes / 60.0, 0.0, 1.0)
	_place_family(together)


func _place_family(together := false) -> void:
	var h := fmod(hour, 24.0)
	for m: Dictionary in family:
		m["sala"] = "fora"
		for slot: Array in m["rotina"]:
			if h >= float(slot[0]) and h < float(slot[1]):
				m["sala"] = str(slot[2])
				break
	_place_spouse(together)


func sleep_until_morning() -> void:
	if morning:
		return
	for pledge: Dictionary in promises:
		_family_mod(pledge.owner, "afeto", -7)
		_remember(pledge.owner, "Ficou faltando cumprir o combinado de ontem. " + str(pledge.label) + ".")
		Campanha.apply_effects({"estresse": 0.04})
	promises.clear()
	for card: Dictionary in stories:
		if not card.has("reply"):
			_family_mod(card.pessoa, "afeto", -2)
			card.reply = "O assunto ficou para outra hora."
			_log(card.titulo + ". " + card.reply)
	var slept_hours := clampf(30.5 - hour, 0.0, 8.0)
	Campanha.pass_time(slept_hours * 60.0, data.necessidades_por_hora)
	## Fim do dia em casa: família ignorada esfria, a casa suja, o cachorro tem fome.
	for m: Dictionary in family:
		m.dias_juntos = int(m.dias_juntos) + 1 if m.falou_hoje else 0
		if not m["falou_hoje"]:
			m["afeto"] = clampf(float(m["afeto"]) - 4.0, 0.0, 100.0)
	for k: String in data.get("casa_por_dia", {}):
		house[k] = clampf(float(house.get(k, 0)) + float(data["casa_por_dia"][k]), 0.0, 100.0)
	if float(house.get("louca", 0)) > 8:
		_family_mod("conjuge", "afeto", -3)
	if float(house.get("grama", 0)) > 70:
		_log("A grama está alta e o vizinho comentou.")
	var dog := member("cachorro")
	if not dog.is_empty():
		_family_mod("cachorro", "fome", 0.4)
	if not dog.is_empty() and float(dog["fome"]) > 0.8:
		dog["afeto"] = clampf(float(dog["afeto"]) - 5.0, 0.0, 100.0)
		_log("%s ficou com fome e revirou o lixo." % dog["nome"])
	var rested := minf(1.0, 0.24 + slept_hours * 0.095)
	Campanha.apply_effects({"energia": rested - Campanha.need("energia"), "estresse": 0.06 if slept_hours < 6 else -0.08})
	morning = true
	_log("Descanso de %.1f horas. Energia ao acordar %d%%." % [slept_hours, roundi(rested * 100)])
	player_room = "Q"
	day += 1
	hour = 6.5
	_plan_shower()
	_place_family()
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
	if kind == "conjuge" and not bathroom_locked():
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
	if member_id == shower_occupant():
		return {"ok":false, "why":bathroom_message()}
	if m["sala"] == "fora":
		return {"ok": false, "why": "%s não está em casa agora" % m["nome"]}
	if not morning and hour >= 30.5:
		return {"ok": false, "why": "Amanheceu. Descanse antes de sair."}
	var arranging := member_id == "conjuge" and topic_id in ["banho_agora","banho_depois"]
	var key := member_id + "/" + topic_id
	if arranging:
		key += "/manha" if morning else "/noite"
		if today.has(key):
			return {"ok":false, "why":life.banho.hoje}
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
	if topic_id == "contar_trabalho" and not talk_provider.is_valid():
		if brief.get("legal", "") != "":
			res.fala = "Vou ficar com você. Mas isso também afeta o Theo e as contas da casa."
		elif int(brief.get("departures", 0)) > 0:
			res.fala = "Alguém saiu da equipe. Você já sabe como dividir o que ficou?"
		elif int(brief.get("delivered", 0)) > 0:
			res.fala = "Saiu a entrega! Agora deixa o telefone de lado um pouco."
	if today.has(key) and float(res.afeto) > 0:
		res.afeto = 0.0
		res.estresse = 0.0
		res.fala = "Já fizemos isso hoje." if m.especie != "cachorro" else ""
	target = ""
	last_member = member_id
	last_action = topic_id
	player_room = str(m["sala"])
	_family_mod(member_id, "afeto", float(res["afeto"]))
	if not today.has(key):
		_family_mod(member_id, "escola", float(topic.get("escola", 0)))
	today[key] = true
	_fulfill(topic_id)
	if bool(topic.get("passeio", false)):
		_family_mod(member_id, "fome", 0.05)
	m["falou_hoje"] = true
	Campanha.apply_effects({"estresse": float(res["estresse"]), "humor": float(res["afeto"]) * 0.01})
	var minutes := float(topic.get("min", 5))
	if arranging:
		_arrange_shower(topic_id, minutes, res)
	advance(minutes, member_id == "conjuge" and not arranging)
	if arranging and bathroom_locked():
		last_member = ""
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
	var reason := unavailable(v)
	if reason != "":
		return {"ok": false, "why": reason}
	for k: String in (v.get("precisa_casa", {}) as Dictionary):
		if float(house.get(k, 0)) < float(v["precisa_casa"][k]):
			return {"ok": false, "why": "não tem %s pronta" % k if k == "comida" else "falta %s" % k}
	var need_m := str(v.get("precisa_familia", ""))
	if need_m != "" and member(need_m).get("sala", "fora") == "fora":
		return {"ok": false, "why": "%s não está em casa" % member(need_m).get("nome", need_m)}
	var r := objects.perform(obj_id, verb_id)
	if not r["ok"]:
		return r
	target = obj_id
	last_action = verb_id
	last_member = ""
	player_room = str(o["room"])
	_fulfill(verb_id)
	today[verb_id] = true
	_log(r.name)
	if not r.fim_do_dia:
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
			if m["sala"] != "fora" and m.id != shower_occupant():
				_family_mod(m["id"], "afeto", 2.0)
				m["falou_hoje"] = true
	if r["fim_do_dia"]:
		sleep_until_morning()
	else:
		advance(float(r["minutes"]), bool(r.junta_familia) or r.partner == "conjuge")
	changed.emit()
	return r


func _log(t: String) -> void:
	log.append({"dia": day, "hora": hour, "texto": t})
	if log.size() > 60:
		log.pop_front()


func clock_text() -> String:
	var h := fmod(hour, 24.0)
	return "%02d:%02d" % [int(h), int(fmod(h * 60.0, 60.0))]


# ------------------------------------------------------------------ salvar

func to_save() -> Dictionary:
	var fam := []
	for m: Dictionary in family:
		fam.append({"id": m.id, "afeto": m.afeto, "humor": m.humor, "fome": m.fome, "escola": m.escola,
			"memoria": m.memoria, "dias_juntos": m.dias_juntos, "falou_hoje": m.falou_hoje})
	return {"casa": house, "familia": fam, "dia": day, "objetos": objects.to_save(), "hora": hour,
		"saldo": balance, "extrato": ledger, "noite": evening, "manha": morning, "eventos": stories,
		"promessas": promises, "hoje": today, "log": log, "sala": player_room, "recados": messages,
		"expediente": brief, "visual": boss_look, "rng": str(rng.state), "banho": _shower}.duplicate(true)


func from_save(d: Dictionary) -> void:
	house.merge(d.get("casa", {}), true)
	day = int(d.get("dia", day))
	for f: Dictionary in d.get("familia", []):
		var m := member(str(f.get("id", "")))
		if not m.is_empty():
			m.merge(f, true)
	objects.from_save(d.get("objetos", {}))

	hour = float(d.get("hora", hour))
	balance = int(d.get("saldo", balance))
	ledger = d.get("extrato", []).duplicate(true)
	evening = int(d.get("noite", 0))
	morning = bool(d.get("manha", false))
	stories = d.get("eventos", []).duplicate(true)
	promises = d.get("promessas", []).duplicate(true)
	today = d.get("hoje", {}).duplicate(true)
	log = d.get("log", []).duplicate(true)
	player_room = str(d.get("sala", player_room))
	messages = d.get("recados", []).duplicate(true)
	brief = d.get("expediente", {}).duplicate(true)
	boss_look = d.get("visual", boss_look).duplicate(true)
	rng.state = int(d.get("rng", str(rng.state)))
	if d.has("banho"):
		_shower = d.banho.duplicate(true)
	else:
		_plan_shower()
	target = ""
	last_action = ""
	last_member = ""
	_place_family()
	changed.emit()


func _post(title: String, amount: int) -> void:
	balance += amount
	ledger.push_front({"day": day, "title": title, "amount": amount})
	if ledger.size() > 24:
		ledger.pop_back()


func _open_evening() -> void:
	if int(brief.get("day", 0)) != day:
		brief.clear()
		messages.clear()
	_post("Renda da família", int(life.renda))
	_post("Moradia e contas", -int(life.despesas))
	if int(brief.get("break_spending",0)) > 0 or int(brief.get("taxi",0)) > 0:
		var receipts: Dictionary = DB._read("pausas.json", {})
		if int(brief.get("break_spending",0)) > 0:
			_post(receipts.expense, -int(brief.break_spending))
		if int(brief.get("taxi",0)) > 0:
			_post(receipts.taxi_title, -int(brief.taxi))
	var deliveries := int(brief.get("delivered", 0))
	if deliveries > 0 and float(brief.cash) > 0:
		_post("Prêmio por entregas", int(life.bonus_entrega) * deliveries)
	stories = [life.recados[(day - 1) % life.recados.size()].duplicate(true)]
	var scenario := ""
	if brief.get("legal", "") != "" or brief.get("detained", false):
		scenario = "legal"
		_family_mod("conjuge", "afeto", -6 if brief.detained else -3)
		Campanha.apply_effects({"estresse": 0.14})
	elif int(brief.get("late", 0)) > 0:
		scenario = "atraso"
	elif deliveries > 0:
		scenario = "entrega"
	if scenario != "":
		var note: Dictionary = life.escritorio[scenario].duplicate(true)
		note.id = scenario
		if scenario == "legal":
			note.texto = str(brief.legal) + "  " + str(note.texto)
			if int(brief.charge) > 0:
				note.texto += " O custo para a empresa foi de R$ %d." % int(brief.charge)
		stories.push_front(note)
	for story: Dictionary in stories:
		for choice: Dictionary in story.opcoes:
			choice.pessoa = story.pessoa


func _remember(id: String, text: String) -> void:
	var person := member(id)
	person.memoria = text
	_log("%s · %s" % [person.nome, text])


func _fulfill(activity: String) -> void:
	for pledge: Dictionary in promises.duplicate():
		if pledge.activity != activity:
			continue
		promises.erase(pledge)
		_family_mod(pledge.owner, "afeto", 8)
		_remember(pledge.owner, "Combinado cumprido! " + str(pledge.label) + ".")
		Campanha.apply_effects({"humor": 0.1, "estresse": -0.04})


func unavailable(v: Dictionary) -> String:
	var action := str(v.get("id", ""))
	if bathroom_locked() and (v.get("banheiro", false) or v.get("requer_familia") == "conjuge" or action == "jantar" or v.get("pessoa") == "conjuge"):
		return bathroom_message()
	if action == "trabalho" and not morning:
		return "Durma antes de voltar ao trabalho."
	if action == "dormir":
		return "Já amanheceu." if morning else ""
	if not morning and hour >= 30.5:
		return "Amanheceu. Descanse antes de sair."
	if action in ["licao", "a_dois", "jantar"] and today.has(action):
		return "Vocês já fizeram isso hoje."
	var stock := {"lavar_louca": "louca", "roupa": "roupa_suja", "cortar": "grama", "limpar": "sujeira_quintal"}
	if stock.has(action) and float(house[stock[action]]) <= 0:
		return "Já está em ordem."
	if int(v.get("custo", 0)) > balance:
		return "Saldo doméstico insuficiente."
	for k: String in ["precisa_casa", "casa"]:
		for item: String in v.get(k, {}):
			var amount := float(v[k][item]) if k == "precisa_casa" else -float(v[k][item])
			if item in ["racao", "comida", "ingredientes"] and amount > float(house.get(item, 0)):
				return "Falta %s." % {"racao": "ração", "comida": "comida pronta", "ingredientes": "ingrediente da feira"}[item]
	return ""


func _apply_choice(option: Dictionary, title: String, together := false) -> void:
	var amount := int(option.get("custo", 0))
	if amount > 0:
		_post(title, -amount)
	for key: String in option.get("casa", {}):
		house[key] = clampf(float(house.get(key, 0)) + float(option.casa[key]), 0.0, 100.0)
	advance(float(option.min), together)
	Campanha.apply_effects({"estresse": float(option.get("estresse", 0))})


func buy(id: String) -> bool:
	for item: Dictionary in life.compras:
		if item.id != id or unavailable(item) != "":
			continue
		_apply_choice(item, item.nome)
		_log(item.nome)
		changed.emit()
		return true
	return false


func decide(id: String, index: int) -> bool:
	for story: Dictionary in stories:
		if story.id != id or story.has("reply") or index < 0 or index >= story.opcoes.size() or morning:
			continue
		var option: Dictionary = story.opcoes[index]
		var m := member(story.pessoa)
		if m.sala == "fora" or m.id == shower_occupant() or unavailable(option) != "":
			return false
		story.reply = option.resposta
		last_action = "decide"
		last_member = m.id
		player_room = m.sala
		target = ""
		m.falou_hoje = true
		_family_mod(m.id, "afeto", float(option.get("afeto", 0)))
		_family_mod(m.id, "escola", float(option.get("escola", 0)))
		if option.has("promessa"):
			promises.append({"activity": option.promessa, "owner": m.id, "label": option.meta})
			if today.has(option.promessa):
				_fulfill(option.promessa)
		_apply_choice(option, story.titulo, m.id == "conjuge")
		_remember(m.id, story.reply)
		said.emit(m.id, story.reply)
		changed.emit()
		return true
	return false
