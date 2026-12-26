extends RefCounted
## Uma temporada inteira, sem tela: relógio por eventos, rotina, cerimônias, público, salvar e carregar.
## A tela só lê o estado daqui. Com a mesma semente e as mesmas escolhas, a edição se repete igual.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const Space = preload("res://scripts/reality/sim/space.gd")
const Social = preload("res://scripts/reality/sim/social.gd")
const Strategy = preload("res://scripts/reality/sim/strategy.gd")
const Audience = preload("res://scripts/reality/sim/audience.gd")
const Narrative = preload("res://scripts/reality/sim/narrative.gd")
const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const Ceremony = preload("res://scripts/reality/sim/ceremony.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")

signal happened(ev: Dictionary)
signal ceremony(kind: String, steps: Array)
signal prompted(pr: Dictionary)
signal day_done(d: int)

var seed_v := 1
var cfg: Dictionary = {}
var rng := RandomNumberGenerator.new()
var trng := RandomNumberGenerator.new()     # só para texto e enfeite: não muda a simulação
var cast: Array = []
var inside: Array = []                      # ids de quem está na casa
var now := 0.0
var events: Array = []
var infos: Dictionary = {}
var info_recent: Array = []
var convs: Dictionary = {}
var agenda: Array = []                      # {abs, etapa, k}
var plan: Array = []                        # paredões previstos por ciclo (quantos saem)
var cycle := 0
var cycle_len := 7
var lider := -1
var last_lider := -1
var immune: Array = []
var nominated: Array = []
var punished: Array = []
var secret: Array = []                      # {id, volta: abs}
var last_win: Dictionary = {}
var basic: Array = []                       # quem está na comida básica
var party := ""
var party_def: Dictionary = {}
var party_until := 0.0
var sujeira := 0.2
var comida_pronta := 0.3
var vote_heat := 0.0
var next_vote := 99999999.0
var flags: Dictionary = {}                  # poderes: voto_duplo, veto, voto_aberto
var out_order: Array = []                   # [{id, dia, pct, tipo}]
var results: Array = []                     # histórico de votações {dia, tipo, votos, pct, sai}
var trials: Array = []
var champion := -1
var finished := false
var player := -1
var prompt: Dictionary = {}
var text_on := false
var debug := false
var talk: RefCounted = null
var space: RefCounted
var social: RefCounted
var strat: RefCounted
var audience: RefCounted
var story: RefCounted
var cer: RefCounted
var acts: RefCounted
var stats := {"dec": 0, "conv": 0}
var _id := 100
var freq: Dictionary = {}                   # quantas vezes cada interação aconteceu
var worn: Dictionary = {}
var _day_evs: Array = []


# ------------------------------------------------------------------ começo

static func defaults() -> Dictionary:
	return (Defs.db().regras["padrao"] as Dictionary).duplicate()


func create(c: Dictionary, sd: int, cards: Array = [], player_ix := -1) -> void:
	cfg = defaults()
	cfg.merge(c, true)
	seed_v = sd
	rng.seed = hash([sd, "vigiados"])
	cfg["clima_seed"] = sd
	trng.seed = hash([sd, "texto"])
	_mods()
	cast = CastGen.new().make(int(cfg["participantes"]), str(cfg.get("tema", "anonimos")), rng, cards)
	audience.start()
	inside = range(cast.size())
	var beds: Array = []
	for s: Dictionary in space.by_tag["dormir"]:
		beds.append(s["i"])
	for p: RefCounted in cast:
		strat.choose_style(p)
		p.bed = beds[p.id % beds.size()]
		p.bedroom = space.slots[p.bed]["room"]
		p.room = "S"
		p.loc = space.entrance
	player = player_ix
	if player >= 0:
		cast[player].is_player = true
		cast[player].auto = false
	_arrive()
	_calendar()
	now = 9.0 * 60.0
	for p: RefCounted in cast:
		p.last_upd = now
		p.next = now + 5 + p.id * 4.0
	event("chegada", inside.duplicate(), "S", 0.6, {}, false)
	acts.cenas.begin()


func _arrive() -> void:
	## Todo mundo entra junto, mas cada um no seu espaço: espiral aberta a partir da porta, virados para dentro.
	var mid: Vector3 = space.entrance
	for p: RefCounted in cast:
		var k: int = p.id
		p.loc = space.stand_near(space.entrance, 0.55 + 0.52 * sqrt(float(k)), k * 2.39996)
		for t in 6:
			var clash := false
			for q: RefCounted in cast:
				if q.id < k and q.loc.distance_to(p.loc) < 0.62:
					clash = true
			if not clash:
				break
			p.loc = space.stand_near(space.entrance, 0.9 + 0.52 * sqrt(float(k)) + t * 0.45, k * 2.39996 + t * 1.1)
		var d: Vector3 = mid - p.loc
		p.yaw = atan2(d.x, d.z) if d.length() > 0.2 else 0.0


func _mods() -> void:
	space = Space.new()
	space.setup()
	space.host = weakref(self)
	social = Social.new()
	social.setup(self)
	strat = Strategy.new()
	strat.setup(self)
	audience = Audience.new()
	audience.setup(self)
	story = Narrative.new()
	story.setup(self)
	cer = Ceremony.new()
	cer.setup(self)
	acts = Acts.new()
	acts.setup(self)


func next_id() -> int:
	_id += 1
	return _id


func day() -> int:
	return int(now / 1440.0) + 1


func minute() -> float:
	return fmod(now, 1440.0)


func _calendar() -> void:
	## Acha o ritmo que cabe na duração: quantos paredões e quantos saem em cada um.
	var n := cast.size()
	var days := int(cfg["dias"])
	var need := n - int(cfg["finalistas"])
	cycle_len = 7
	for L: int in [7, 5, 4, 3]:
		cycle_len = L
		if int((days - 3.0 - (2 if L == 7 else 0)) / L) * 1.7 >= need:
			break
	var sch: Dictionary = Defs.db().regras["ciclos"][str(cycle_len)]
	var elim_day := 0
	for d: String in sch:
		for e: Array in sch[d]:
			if e[1] == "eliminacao":
				elim_day = int(d)
	var elims: Array = []
	for d in range(1, days):
		if (d - 1) % cycle_len + 1 == elim_day and d > 3:
			elims.append(d)
	if cycle_len != 7 and not elims.is_empty() and elims[0] < cycle_len:
		elims.pop_front()
	plan.clear()
	var left := need
	for i in elims.size():
		plan.append(0)
	# espalha: um por ciclo, dobrando onde faltar gente (de preferência no meio)
	var k := 0
	while left > 0 and k < 500:
		var order := range(plan.size())
		order.sort_custom(func(x: int, y: int) -> bool: return absf(x - plan.size() * 0.45) < absf(y - plan.size() * 0.45)) if k > 0 else order
		for i: int in order:
			if left > 0 and plan[i] < 1 + k:
				plan[i] += 1
				left -= 1
		k += 1
	# sobrando ciclos, os paredões vazios viram folga (falso paredão) e não ficam no fim
	if need < plan.size():
		plan.fill(0)
		for i in need:
			plan[int(floor((i + 1) * float(plan.size()) / need)) - 1] = 1
	agenda.clear()
	var ei := 0
	for d in range(1, days):
		var w := str((d - 1) % cycle_len + 1)
		for e: Array in sch.get(w, []):
			var st: String = e[1]
			if d < 3 and st != "festa":
				continue
			if st == "eliminacao" and (elims.is_empty() or not d in elims):
				continue
			if st == "festa" and (int(cfg["festas"]) == 0 or (int(cfg["festas"]) == 1 and int(w) > 4)):
				continue
			if (st == "imunidade" and not cfg["imunidade"]) or (st == "roda_verdade" and not cfg["roda_verdade"]) or (st == "banquete" and not cfg["banquete"]):
				continue
			if d >= days - 1 and st != "festa":
				continue
			agenda.append({"abs": (d - 1) * 1440.0 + float(e[0]), "etapa": st, "k": ei if st in ["paredao", "eliminacao"] else -1})
			if st == "eliminacao":
				ei += 1
	if not agenda.any(func(a: Dictionary) -> bool: return a["etapa"] == "festa" and a["abs"] < 1440.0):
		agenda.push_front({"abs": 1260.0, "etapa": "festa", "k": -1})
	# numeração dos paredões: cada formação aponta para a próxima eliminação
	for i in agenda.size():
		if agenda[i]["etapa"] == "paredao":
			agenda[i]["k"] = -1
			for j in range(i, agenda.size()):
				if agenda[j]["etapa"] == "eliminacao":
					agenda[i]["k"] = agenda[j]["k"]
					break
	agenda = agenda.filter(func(a: Dictionary) -> bool: return a["etapa"] != "paredao" or a["k"] >= 0)
	agenda.append({"abs": (days - 1) * 1440.0 + 1320.0, "etapa": "final", "k": -1})
	agenda.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["abs"] < y["abs"])
	_next_vote()


func _next_vote() -> void:
	next_vote = 99999999.0
	for a: Dictionary in agenda:
		if a["etapa"] == "paredao" and a["abs"] > now:
			next_vote = a["abs"]
			return


# ------------------------------------------------------------------ relógio

func run_until(t: float, max_steps := 2000000) -> void:
	## Avança o relógio até t, parando se o jogador precisa responder algo.
	while not finished and max_steps > 0:
		if not prompt.is_empty():
			return
		max_steps -= 1
		var bt := t
		var bp: RefCounted = null
		var bc: Dictionary = {}
		var kind := 0
		if cer.active:
			if cer.next < bt:
				bt = cer.next
				kind = 4
		elif not agenda.is_empty() and agenda[0]["abs"] < bt:
			bt = agenda[0]["abs"]
			kind = 3
		for o: int in inside:
			var p: RefCounted = cast[o]
			if p.conv < 0 and p.next < bt:
				bt = p.next
				bp = p
				kind = 1
		for k: int in convs:
			if convs[k]["t1"] < bt:
				bt = convs[k]["t1"]
				bc = convs[k]
				kind = 2
		if not cer.active and acts.next_abs() < bt:
			bt = acts.next_abs()
			kind = 5
		var nd := (floorf((now - 360.0) / 1440.0) + 1.0) * 1440.0 + 360.0      # virada do dia às 6h
		if nd <= bt and nd > now:
			now = nd
			_new_day()
			continue
		now = maxf(now, bt)
		if now > _sky_t:
			_sky_t = now + 10.0
			_sky()
		match kind:
			0:
				return
			1:
				_decide(bp)
			2:
				stats["conv"] += 1
				social.finish(bc)
			3:
				var a: Dictionary = agenda.pop_front()
				cer.begin(a)
			4:
				cer.step()
			5:
				acts.step()


func can_vote(p: RefCounted) -> bool:
	return p.in_house() and p.id != lider and now < next_vote and next_vote - now < 4320.0


var _wday := -1
var _wx := {}
var _sky_t := 0.0


func _weather_day(d: int) -> Dictionary:
	## O tempo do dia sai só da semente e do dia: não depende do que aconteceu na casa.
	if d == _wday:
		return _wx
	var r := RandomNumberGenerator.new()
	r.seed = hash([cfg.get("clima_seed", 1), "clima", d])
	var x := r.randf()
	_wday = d
	_wx = {"tipo": "sol", "nuvem": r.randf_range(0.0, 0.25), "ini": 0.0, "fim": 0.0, "forca": 0.0, "nevoa": 0.0}
	if x < 0.20:
		_wx["tipo"] = "nublado"
		_wx["nuvem"] = r.randf_range(0.55, 0.9)
	elif x < 0.36:
		_wx.merge({"tipo": "chuva", "nuvem": r.randf_range(0.7, 0.95), "ini": r.randf_range(480.0, 1080.0), "forca": r.randf_range(0.35, 0.7)}, true)
		_wx["fim"] = float(_wx["ini"]) + r.randf_range(90.0, 420.0)
	elif x < 0.43:
		_wx.merge({"tipo": "tempestade", "nuvem": 0.55, "ini": r.randf_range(900.0, 1260.0), "forca": 1.0}, true)
		_wx["fim"] = float(_wx["ini"]) + r.randf_range(50.0, 150.0)
	elif x < 0.52:
		_wx["tipo"] = "neblina"
		_wx["nevoa"] = r.randf_range(0.6, 1.0)
	return _wx


func weather() -> Dictionary:
	## {tipo, chuva 0..1, nuvem 0..1, nevoa 0..1} agora.
	var w := _weather_day(int(now / 1440.0))
	var m := minute()
	var rain := 0.0
	var cloud: float = w["nuvem"]
	if float(w["forca"]) > 0.0:
		rain = smoothstep(float(w["ini"]), float(w["ini"]) + 14.0, m) * (1.0 - smoothstep(float(w["fim"]) - 18.0, float(w["fim"]), m)) * float(w["forca"])
		cloud = lerpf(cloud, 1.0, smoothstep(float(w["ini"]) - 60.0, float(w["ini"]), m) * (1.0 - smoothstep(float(w["fim"]), float(w["fim"]) + 50.0, m)))
	var fog: float = float(w["nevoa"]) * smoothstep(240.0, 330.0, m) * (1.0 - smoothstep(500.0, 640.0, m))
	return {"tipo": w["tipo"], "chuva": rain, "nuvem": maxf(cloud, fog * 0.6), "nevoa": fog}


const OUTSIDE := ["sol", "nadar", "piscina_borda", "fumar", "ducha"]


func _sky() -> void:
	## Começou a chover: quem estava no sol ou na piscina corre para dentro.
	if float(weather()["chuva"]) < 0.25:
		return
	for o: int in inside:
		var p: RefCounted = cast[o]
		if p.conv < 0 and p.act.get("id", "") in ["sol", "nadar", "piscina_borda", "ducha"] and float(p.act["ate"]) > now + 3.0:
			p.act["ate"] = now + rng.randf_range(0.2, 2.5)
			p.next = p.act["ate"]


func _update(p: RefCounted) -> void:
	## Traz corpo e emoções até agora.
	var h: float = (now - p.last_upd) / 60.0
	if h <= 0.0:
		return
	p.last_upd = now
	var asleep: bool = p.act.get("id", "") in ["dormir", "cochilar"]
	for i in p.needs.size():
		var r: float = Defs.NEED_RATE[i]
		if asleep:
			r *= [0.45, 0.4, 0.0, 0.0, 0.5, 0.2, 0.0, 0.0, 0.0, 0.3, 0.3, 0.6, 0.0][i]
		match i:
			7: r *= 0.4 + p.t("extroversao") * 1.2
			8: r *= (1.6 - p.t("extroversao")) * (0.5 + inside.size() * 0.05)
			9: r *= 0.4 + p.t("apego") * 1.1
			10: r *= 0.3 + p.t("nec_aprovacao") * 0.8 + p.t("nec_atencao") * 0.7
			12: r *= 1.4 - p.t("res_pressao") * 0.8 + p.fatigue * 0.6
			0: r *= 1.25 if p.id in basic else 1.0
		p.needs[i] = clampf(p.needs[i] - r * h, 0.0, 1.0)
	for i in p.emo.size():
		var b: float = p.emo_base[i]
		match i:
			11: b += minf(0.35, day() * 0.004) * (0.4 + p.t("apego"))
			16: b += p.fatigue * 0.3 + vote_heat * 0.12
			18: b += p.fatigue * 0.35
			2: b += vote_heat * 0.18 * (1.2 - p.t("res_pressao")) + (0.15 if p.id in nominated else 0.0)
			12: b += (1.0 - p.needs[6]) * 0.25
			10: b += (1.0 - p.needs[7]) * 0.2 + (1.0 - p.needs[9]) * 0.12
		p.emo[i] = b + (p.emo[i] - b) * pow(0.5, h / Defs.EMO_HL[i])
	# corpo que pede gera irritação de causa clara
	if p.needs[0] < 0.2: p.feel(9, 0.03 * h, "fome")
	if p.needs[2] < 0.2: p.feel(16, 0.04 * h, "sono")
	if p.needs[8] < 0.15: p.feel(16, 0.025 * h, "falta_privacidade")
	p.drunk = maxf(0.0, p.drunk - 0.13 * h)
	p.sweat = maxf(0.0, p.sweat - 0.8 * h)
	p.hang = maxf(0.0, p.hang - 0.11 * h)
	if p.hang > 0.25:
		p.feel(16, 0.03 * h * p.hang, "ressaca")
		p.needs[1] = maxf(0.0, p.needs[1] - 0.05 * h * p.hang)
	if p.smoker and not asleep:
		p.nic = maxf(0.0, p.nic - 0.21 * h)
		if p.nic < 0.2:
			p.feel(16, 0.035 * h, "abstinencia")
			p.feel(3, 0.015 * h, "abstinencia")
	p.burn = maxf(0.0, p.burn - 0.014 * h)
	p.tan = maxf(0.0, p.tan - 0.0007 * h)


func crowd(r: String) -> int:
	var n := 0
	for o: int in inside:
		if cast[o].room == r:
			n += 1
	return n


# ------------------------------------------------------------------ decisão

func _decide(p: RefCounted) -> void:
	_update(p)
	if p.busy:
		p.next = now + 15.0
		return
	if not p.trip.is_empty() and now >= float(p.trip["t1"]) - 0.01:
		p.trip = {}
		if not p.act.is_empty() and now < float(p.act["ate"]):
			p.next = p.act["ate"]
			return
	_end_act(p)
	if not p.act.is_empty():
		return                 # o fim de uma coisa já puxou outra (passou mal no bar)
	if p.is_player and not p.auto and not cruise:
		p.next = now + 10.0
		if not acts.fila.is_empty():
			acts.next_order(p)
		return
	stats["dec"] += 1
	if acts.spontaneous(p):
		return
	var ua := best_activity(p)
	var us := {}
	if inside.size() > 1 and p.needs[2] > 0.12 and not (ua.get("id", "") == "dormir" and ua["u"] > 1.5):
		us = social.best_interaction(p)
	var soc = -9.0 if us.is_empty() else float(us["u"]) + (0.62 - p.needs[7]) * 0.95 - 0.12 + (0.12 if party != "" else 0.0)
	var pick_s: bool = soc + rng.randfn(0.0, 0.07) > float(ua["u"])
	if debug:
		p.log.append({"abs": now, "ativ": ua["id"], "u": snappedf(ua["u"], 0.01), "social": us.get("alts", []), "us": snappedf(soc, 0.01), "fez": us["def"]["id"] if pick_s else ua["id"]})
		if p.log.size() > 40:
			p.log.pop_front()
	if pick_s:
		social.start(p, cast[us["b"]], us["def"], us["ctx"])
	else:
		do_activity(p, ua["id"], ua["slot"])


func best_activity(p: RefCounted) -> Dictionary:
	var m := minute()
	var all: Array = []
	var wx := weather()
	var night = m > 1380.0 - (p.t("matinal") - 0.5) * 100.0 or m < 480.0 - (p.t("matinal") - 0.5) * 170.0
	for a: Dictionary in Defs.db().ativ:
		var id: String = a["id"]
		if m < a["hora"][0] or m > a["hora"][1]:
			continue
		if a["tag"] in ["dancar", "bar", "dj"] and party == "" or id == "passar_mal":
			continue
		if id == "fumar" and (not p.smoker or p.nic > 0.72 or float(wx["chuva"]) > 0.5):
			continue
		if id == "bar" and (not cfg["alcool"] or p.drunk > 0.75):
			continue
		var u := 0.04
		for x: Array in a["need_c"]:
			var lack: float = 1.0 - p.needs[x[0]]
			u += float(x[1]) * lack * lack * 1.5
		for x: Array in a["util_c"]:
			u += float(x[1]) * (p.tv[x[0]] - 0.4) * 0.8
		match id:
			"dormir":
				u = -0.6 + (1.0 - p.needs[2]) * 1.5 + (1.0 if night else -0.75) + (0.45 if m > 60 and m < 420 else 0.0) - (0.95 if party != "" else 0.0) - (0.25 if vote_heat > 0.6 else 0.0) + p.drunk * 0.4
				if p.needs[2] > 0.72 and not (m > 120 and m < 360):
					u -= 1.0
			"comer":
				u += (0.12 if (m > 690 and m < 840) or (m > 1140 and m < 1290) or (m > 480 and m < 600) else -0.12) + (comida_pronta - 0.4) * 0.2
				if p.needs[0] > 0.7: u -= 0.6
			"cozinhar":
				u += (1.0 - comida_pronta) * 0.45 + (p.skills["cozinha"] - 0.5) * 0.5 - (0.6 if comida_pronta > 0.7 else 0.0)
			"lavar_louca", "limpar":
				u += (sujeira - 0.35) * 0.7
			"banho", "ducha":
				u += -0.5 if p.needs[4] > 0.6 else 0.05
			"confessionario":
				u += -0.12 + p.emo[16] * 0.3 + p.emo[6] * 0.3 + p.emo[2] * 0.2 + vote_heat * 0.15 - (0.8 if now - float(p.recent.get(-1, -99999.0)) < 2000.0 else 0.0)
			"cama_pensando", "varanda":
				u += (1.0 - p.needs[8]) * 0.3 + p.emo[1] * 0.35 + p.emo[11] * 0.2 + p.emo[16] * 0.15
			"dancar":
				u += 0.35 + p.drunk * 0.3 - p.emo[1] * 0.4
			"bar":
				u += 0.05 - p.drunk * 0.5 + p.emo[16] * 0.15
			"treinar", "esteira", "nadar":
				if p.needs[3] < 0.3: u -= 0.4
				if party != "": u -= 0.5
			"fumar":
				u = -0.15 + (1.0 - p.nic) * 1.25 + p.emo[16] * 0.35 + p.drunk * 0.3
				for o: int in inside:
					if cast[o].act.get("id", "") == "fumar" and o != p.id and (p.rel[o] as PackedFloat32Array)[Defs.AFIN] > 0.0:
						u += 0.22          # a rodinha chama
			"sol", "piscina_borda":
				if party != "": u -= 0.5
		if party != "" and not a["tag"] in ["dancar", "bar", "dj", "dormir", "vaso"]:
			u -= 0.25
		if id in OUTSIDE and id != "fumar":
			u -= float(wx["chuva"]) * 3.0 + (float(wx["nuvem"]) * (0.7 if id == "sol" else 0.35)) + float(wx["nevoa"]) * 0.5
		var rc: float = now - float(p.recent.get(-100 - int(a.get("ix", 0)), -9999.0))
		if rc < 300.0 and id != "dormir":
			u -= 0.35 * exp(-rc / 120.0)
		u += rng.randf() * 0.16
		all.append([u, id, a["tag"]])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for x: Array in all:
		var sl = _slot_for(p, x[2])
		if sl >= 0:
			return {"id": x[1], "u": x[0], "slot": sl}
	return {"id": "varanda", "u": -1.0, "slot": -1}


func _slot_for(p: RefCounted, tag: String) -> int:
	if tag == "dormir":
		if p.id == lider and space.free_slot("dormir_lider", p.loc, rng) >= 0:
			return space.free_slot("dormir_lider", p.loc, rng)
		if p.bed >= 0 and (space.occ[p.bed] < 0 or space.occ[p.bed] == p.id):
			return p.bed
	if tag == "fumo":
		# fuma-se do lado de fora
		for r: String in (["F", "E", "G"] if party != "" else ["E", "G", "F"]):
			var out: int = space.free_slot("conversar", p.loc, rng, r)
			if out >= 0:
				return out
		return -1
	return space.free_slot(tag, p.loc, rng)


func do_activity(p: RefCounted, id: String, slot := -1) -> void:
	var a: Dictionary = Defs.db().ativ_by[id]
	if slot < 0:
		slot = _slot_for(p, a["tag"])
	if slot < 0:
		p.next = now + 5.0
		return
	var dur := rng.randf_range(a["dur"][0], a["dur"][1])
	if id == "dormir":
		# dorme até acordar descansado ou a produção acender a luz
		var wake = (floorf((now - 360.0) / 1440.0) + 1.0) * 1440.0 + 560.0 - (p.t("matinal") - 0.5) * 190.0 + rng.randf_range(-20, 40)
		dur = clampf(minf((1.0 - p.needs[2]) * 520.0 + 60.0, wake - now), 90.0, 600.0)
	_go(p, slot)
	p.act = {"id": id, "ate": now + _trip_left(p) + dur, "nome": a["nome"], "ini": now + _trip_left(p)}
	p.recent[-100 - int(a.get("ix", 0))] = now
	if a["outfit"] != "":
		p.outfit = a["outfit"]
	elif party == "" and p.outfit != "casual" and id != "escovar":
		p.outfit = "casual"
	p.next = p.act["ate"]


func _go(p: RefCounted, slot: int) -> void:
	var s: Dictionary = space.slots[slot]
	space.take(p, slot)
	_walk(p, s["pos"], s["room"], s["yaw"])


func _walk(p: RefCounted, to: Vector3, room: String, yaw: float) -> void:
	var from := pos_at(p)
	var t: float = space.walk_min(from, to) / pace(p)
	p.trip = {"de": from, "para": to, "t0": now, "t1": now + t} if t > 0.15 else {}
	p.loc = to
	p.room = room
	p.yaw = yaw


func pace(p: RefCounted) -> float:
	## Cada um tem o seu passo, e o dia manda nele: bravo anda duro e rápido, triste arrasta o pé, bêbado se enrola.
	var k: float = 0.84 + p.t("extroversao") * 0.12 + p.t("competitividade") * 0.12 - p.t("preguica") * 0.16 + p.needs[3] * 0.14
	k += p.emo[3] * 0.28 + maxf(p.emo[2], p.emo[16]) * 0.16 + maxf(p.emo[13], p.emo[17]) * 0.14 - p.emo[1] * 0.24 - p.emo[18] * 0.26 - p.emo[12] * 0.12
	return clampf(k * (1.0 - 0.25 * p.drunk), 0.62, 1.45)


func _trip_left(p: RefCounted) -> float:
	return 0.0 if p.trip.is_empty() else maxf(0.0, float(p.trip["t1"]) - now)


func _morning_after(p: RefCounted) -> void:
	## Acordaram na mesma cama: quem é de brincadeira vem zoar, quem é de fofoca quer saber.
	var w: int = p.night_with
	p.night_with = -1
	if w < 0 or cast[w].night_with != p.id:
		return
	for o: int in inside:
		var q: RefCounted = cast[o]
		if o != p.id and o != w and rng.randf() < 0.12 + q.t("humor") * 0.22 + q.t("fofoca") * 0.2:
			q.goal("piada", p.id if rng.randf() < 0.5 else w, "piada", 0.7, now)


func total_min(_p: RefCounted, a: Dictionary, frac: float) -> float:
	return (float(a["dur"][0]) + float(a["dur"][1])) * 0.5 * frac


func _sunbathe(p: RefCounted, mins: float, k: float) -> void:
	## Sol de verdade: bronzeia devagar, e quem esquece o protetor paga à noite. Pele clara queima antes.
	var sun := sin(clampf((minute() / 60.0 - 6.2) / 12.0, 0.0, 1.0) * PI) * (1.0 - 0.75 * float(weather()["nuvem"]))
	if sun <= 0.05:
		return
	var dose := mins / 60.0 * k * sun
	var mel := clampf(float(p.looks.get("melanina", 0.4)), 0.05, 1.0)
	p.tan = minf(1.0, p.tan + dose * 0.075 * (1.0 - p.tan))
	if rng.randf() > 0.38 + p.t("organizacao") * 0.45:
		var was: float = p.burn
		p.burn = minf(1.0, p.burn + dose * maxf(0.0, 0.62 - mel) * 0.95)
		if p.burn > 0.45 and was <= 0.45:
			p.feel(16, 0.14, "queimou_sol")
			p.feel(9, 0.12, "queimou_sol")
			p.needs[4] = maxf(0.0, p.needs[4] - 0.3)


func _sick(p: RefCounted) -> void:
	## Bebeu demais: corre para o banheiro, passa vergonha, e quem gosta vai cuidar.
	p.drunk = maxf(0.35, p.drunk - 0.35)
	p.feel(6, 0.3, "passou_mal")
	p.needs[4] = maxf(0.0, p.needs[4] - 0.4)
	var best := -1
	var bv := 0.28
	for o: int in inside:
		var q: RefCounted = cast[o]
		var v: float = (q.rel[p.id] as PackedFloat32Array)[Defs.AFIN] * 0.8 + q.t("empatia") * 0.4 - q.drunk * 0.4
		if o != p.id and v > bv:
			bv = v
			best = o
	if best >= 0:
		cast[best].goal("consolar", p.id, "consolar", 0.95, now)
		cast[best].next = minf(cast[best].next, now + rng.randf_range(1.0, 6.0))
	do_activity(p, "passar_mal")


func _train(p: RefCounted, id: String, frac: float) -> void:
	## Cada aparelho desenvolve uma coisa. O ganho diminui conforme a pessoa evolui e aparece nas provas.
	var kind := str(space.slots[p.slot]["pose"]) if p.slot >= 0 else ""
	var g: Dictionary = {"esteira": {"resistencia": 1.0}, "nadar": {"resistencia": 0.6, "natacao": 1.0}}.get(id, {"bicicleta": {"resistencia": 1.0}, "saco": {"agilidade": 0.6, "forca": 0.4, "coordenacao": 0.3}, "abdominal": {"equilibrio": 0.6, "forca": 0.4}}.get(kind, {"forca": 1.0}))
	for k: String in g:
		p.skills[k] = minf(0.98, float(p.skills.get(k, 0.4)) + 0.011 * frac * float(g[k]) * (1.05 - float(p.skills.get(k, 0.4))))
	p.fit = minf(1.0, p.fit + 0.016 * frac)
	if kind == "saco":
		p.emo[3] = maxf(0.0, p.emo[3] - 0.18 * frac)      # descontou no saco, não em alguém
	# de tempos em tempos o corpo muda de verdade
	if p.fit - p.fit_seen >= 0.10:
		var d: float = p.fit - p.fit_seen
		p.fit_seen = p.fit
		p.looks["musculo"] = clampf(float(p.looks.get("musculo", 0.35)) + d * 0.55, 0.0, 1.0)
		p.looks["peso"] = clampf(float(p.looks.get("peso", 0.4)) - d * 0.22 * maxf(0.0, float(p.looks.get("peso", 0.4)) - 0.3) * 3.0, 0.0, 1.0)
		p.look_rev += 1


func pos_at(p: RefCounted) -> Vector3:
	if p.trip.is_empty() or now >= float(p.trip["t1"]):
		return p.loc
	var f := (now - float(p.trip["t0"])) / maxf(0.01, float(p.trip["t1"]) - float(p.trip["t0"]))
	return space.along(p.trip["de"], p.trip["para"], f)[0]


func _end_act(p: RefCounted) -> void:
	if p.act.is_empty():
		return
	var id := str(p.act["id"])
	var a: Dictionary = Defs.db().ativ_by.get(id, {})
	var frac := 1.0
	if not a.is_empty():
		var total: float = float(p.act["ate"]) - float(p.act["ini"])
		frac = clampf((now - float(p.act["ini"])) / maxf(1.0, total), 0.0, 1.0)
		for x: Array in a["need_c"]:
			p.needs[x[0]] = clampf(p.needs[x[0]] + float(x[1]) * frac * (0.75 if p.id in basic and x[0] == 0 else 1.0), 0.0, 1.0)
	var was: Dictionary = p.act
	p.act = {}
	match id:
		"livre", "cena":
			acts.finish(p, was, clampf((now - float(was["ini"])) / maxf(0.5, float(was["ate"]) - float(was["ini"])), 0.0, 1.0))
		"dormir":
			p.needs[2] = clampf(p.needs[2] + frac * 0.2, 0.0, 1.0)
			if p.night_with >= 0:
				_morning_after(p)
			p.outfit = "casual"
			# acordou: o que bebeu ontem cobra hoje, mais de quem aguenta menos
			p.hang = clampf((p.peak - 0.38) * 1.5 * (1.3 - p.toler), 0.0, 1.0) if frac > 0.4 else p.hang
			if p.hang > 0.35:
				p.needs[3] = maxf(0.1, p.needs[3] - 0.35 * p.hang)
				p.needs[1] = maxf(0.05, p.needs[1] - 0.4 * p.hang)
				if p.peak > 0.85:
					p.feel(6, 0.22, "ressaca")      # vergonha do que lembra, e do que não lembra
			p.drunk = 0.0
			p.peak = 0.0
		"comer":
			sujeira = minf(1.0, sujeira + 0.035)
			comida_pronta = maxf(0.0, comida_pronta - 0.07)
			if p.id in basic: p.feel(9, 0.05, "comida_basica")
		"beliscar", "bar":
			sujeira = minf(1.0, sujeira + 0.012)
			if id == "bar":
				p.drunk = minf(1.0, p.drunk + rng.randf_range(0.12, 0.26) * (1.4 - p.toler * 0.8) * (1.0 + maxf(0.0, 0.4 - p.needs[0])))
				p.peak = maxf(p.peak, p.drunk)
				p.feel(17, 0.12, "festa")
				if p.drunk > 0.8 and rng.randf() < 0.3:
					event("bebedeira", [p.id], p.room, 0.5, {}, false)
				if p.drunk > 0.88 and rng.randf() < 0.45 * (1.2 - p.toler):
					_sick(p)
		"fumar":
			p.nic = minf(1.0, p.nic + 0.9 * frac)
			p.feel(16, -0.06, "cigarro")
		"cozinhar":
			comida_pronta = minf(1.0, comida_pronta + 0.45 + p.skills["cozinha"] * 0.4)
			sujeira = minf(1.0, sujeira + 0.1)
			if frac > 0.6:
				for o: int in inside:
					if o != p.id and rng.randf() < 0.5:
						cast[o].radd(p.id, Defs.AFIN, 0.012 * p.skills["cozinha"] * 2.0)
						cast[o].radd(p.id, Defs.RESP, 0.008)
				if p.skills["cozinha"] > 0.7 and rng.randf() < 0.25:
					event("cozinhou", [p.id], p.room, 0.25, {}, false)
		"lavar_louca", "limpar":
			sujeira = maxf(0.0, sujeira - 0.28 * frac)
			acts.clean(p.room)
			for o: int in inside:
				if o != p.id and cast[o].room == p.room:
					cast[o].radd(p.id, Defs.RESP, 0.012)
		"treinar", "esteira":
			p.sweat = 1.0
			_train(p, id, frac)
		"sol", "nadar", "piscina_borda":
			_sunbathe(p, total_min(p, a, frac), {"sol": 1.0, "piscina_borda": 0.6, "nadar": 0.45}[id])
			if id == "nadar":
				_train(p, id, frac * 0.5)
		"confessionario":
			p.recent[-1] = now
			confess(p)
	if id != "escovar" and id != "beber_agua" and sujeira > 0.75 and rng.randf() < 0.05:
		for o: int in inside:
			if cast[o].t("organizacao") > 0.6: cast[o].feel(9, 0.06, "casa_suja")


func confess(p: RefCounted, called := false) -> Dictionary:
	p.st["confess"] += 1
	p.feel(15, 0.15, "confessionario")
	var facts := facts_of(p, 4)
	var d := {"fatos": facts, "chamado": called, "alvo": p.vote_target if vote_heat > 0.2 else -1}
	if text_on and talk != null:
		d["pergunta"] = talk.question(p, facts, trng)
		d["txt"] = talk.confession(p, facts, trng)
	return event("confessionario", [p.id], "C", 0.25 + p.t("carisma") * 0.3 + p.emo_level() * 0.2, d, false)


func facts_of(p: RefCounted, k: int) -> Array:
	var l: Array = p.mem.duplicate()
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["forca"]) - (now - float(x["abs"])) / 9000.0 > float(y["forca"]) - (now - float(y["abs"])) / 9000.0)
	var out: Array = []
	for m: Dictionary in l.slice(0, k):
		var f := m.duplicate()
		f["nomes"] = (m["quem"] as Array).map(func(i: int) -> String: return cast[i].apelido)
		f["dia"] = int(float(m["abs"]) / 1440.0) + 1
		f["outros"] = (m["quem"] as Array).filter(func(i: int) -> bool: return i != p.id)
		out.append(f)
	return out


# ------------------------------------------------------------------ lugares de conversa

func place_pair(a: RefCounted, b: RefCounted, priv: bool) -> Dictionary:
	var pa := pos_at(a)
	_end_act(a)
	if priv and not (crowd(b.room) <= 2):
		var bs := -1
		var bv := INF
		for s: Dictionary in space.by_tag.get("conversar", []):
			if space.occ[s["i"]] >= 0:
				continue
			var v: float = crowd(s["room"]) * 3.0 + pa.distance_to(s["pos"]) * 0.18 + rng.randf() * 4.0
			if s["room"] in ["C", "X"] or (s["room"] == "L" and a.id != lider and b.id != lider):
				continue
			if v < bv:
				bv = v
				bs = s["i"]
		if bs >= 0:
			_end_act(b)
			_go(b, bs)
			space.leave(a)
			var q: Vector3 = spot(a, b.loc, 0.95, b.yaw)
			_walk(a, q, b.room, atan2(b.loc.x - q.x, b.loc.z - q.z))
			b.yaw = atan2(q.x - b.loc.x, q.z - b.loc.z)
			return {"room": b.room, "pos": b.loc, "t": maxf(now, now + maxf(_trip_left(a), _trip_left(b)))}
	# vai até a pessoa; se ela está sentada, tenta sentar por perto
	var sl := -1
	if b.slot >= 0 and space.slots[b.slot]["tag"] in ["sentar", "comer", "piscina_borda", "sol", "jogo"]:
		var bd := 2.4
		for s: Dictionary in space.by_tag[space.slots[b.slot]["tag"]]:
			if space.occ[s["i"]] < 0 and s["pos"].distance_to(b.loc) < bd:
				bd = s["pos"].distance_to(b.loc)
				sl = s["i"]
	if sl >= 0:
		_go(a, sl)
	else:
		space.leave(a)
		var q: Vector3 = spot(a, b.loc, 0.95, b.yaw)
		_walk(a, q, b.room, atan2(b.loc.x - q.x, b.loc.z - q.z))
		if b.slot < 0 or space.slots[b.slot]["tag"] == "conversar":
			b.yaw = atan2(q.x - b.loc.x, q.z - b.loc.z)
	return {"room": b.room, "pos": b.loc, "t": now + _trip_left(a)}


func place_bath(a: RefCounted, b: RefCounted) -> Dictionary:
	## Ducha do jardim: cada um no seu chuveiro, de roupa de banho.
	for q: RefCounted in [a, b]:
		_end_act(q)
	for q: RefCounted in [a, b]:
		var sl: int = space.free_slot("ducha", a.loc, rng)
		if sl < 0 or float(weather()["chuva"]) > 0.4:
			return place_pair(a, b, false)
		_go(q, sl)
		q.outfit = "banho"
	return {"room": a.room, "pos": a.loc, "t": now + maxf(_trip_left(a), _trip_left(b)) + 0.5}


func place_bed(a: RefCounted, b: RefCounted) -> Dictionary:
	## Os dois vão para a cama de quem convidou (ou para o quarto do líder).
	_end_act(a)
	_end_act(b)
	var two := _double_bed(a, b)
	if not two.is_empty():
		_go(a, two[0])
		_go(b, two[1])
		return {"room": a.room, "pos": a.loc, "t": now + maxf(_trip_left(a), _trip_left(b)) + 0.5}
	var bed: int = space.free_slot("dormir_lider", a.loc, rng) if lider in [a.id, b.id] else a.bed
	if bed < 0 or (space.occ[bed] >= 0 and space.occ[bed] != a.id):
		bed = space.free_slot("dormir", a.loc, rng, a.bedroom)
	if bed < 0:
		return place_pair(a, b, true)
	_go(a, bed)
	space.leave(b)
	_walk(b, space.stand_near(a.loc, 0.8, a.yaw), a.room, a.yaw)
	return {"room": a.room, "pos": a.loc, "t": now + maxf(_trip_left(a), _trip_left(b)) + 0.5}


func _double_bed(a: RefCounted, b: RefCounted) -> Array:
	## Duas vagas lado a lado na mesma cama, de preferência a de um dos dois.
	var best: Array = []
	var bv := INF
	var list: Array = (space.by_tag.get("dormir_lider", []) as Array).duplicate() if lider in [a.id, b.id] else []
	list.append_array(space.by_tag["dormir"])
	for x: Dictionary in list:
		if not space.occ[x["i"]] in [-1, a.id, b.id]:
			continue
		for y: Dictionary in list:
			if y["i"] == x["i"] or y["room"] != x["room"] or not space.occ[y["i"]] in [-1, a.id, b.id] or (x["pos"] as Vector3).distance_to(y["pos"]) > 1.0:
				continue
			var v: float = a.loc.distance_to(x["pos"]) * 0.05 + crowd(x["room"]) * 0.4
			v -= 3.0 if x["tag"] == "dormir_lider" else 0.0
			v -= 1.5 if x["i"] == a.bed or y["i"] == b.bed or x["i"] == b.bed or y["i"] == a.bed else 0.0
			if v < bv:
				bv = v
				best = [x["i"], y["i"]]
	return best


func send_away(p: RefCounted) -> void:
	## Sai do ambiente para respirar: outro cômodo, de preferência vazio.
	if p.conv >= 0 or p.busy or p.is_player and not p.auto:
		return
	var best := -1
	var bv := INF
	for s: Dictionary in space.by_tag.get("conversar", []):
		if space.occ[s["i"]] < 0 and s["room"] != p.room and not s["room"] in ["C", "X", "L"]:
			var v: float = crowd(s["room"]) * 2.0 + p.loc.distance_to(s["pos"]) * 0.12 + rng.randf() * 3.0
			if v < bv:
				bv = v
				best = s["i"]
	if best < 0:
		return
	_end_act(p)
	_go(p, best)
	p.act = {"id": "varanda", "ate": now + _trip_left(p) + rng.randf_range(6.0, 18.0), "nome": "Tomando um ar", "ini": now + _trip_left(p)}
	p.next = p.act["ate"]


func spot(who: RefCounted, at: Vector3, r: float, ang: float) -> Vector3:
	## Lugar em pé perto de alguém, sem ficar por cima de quem já está ali.
	var best := at
	var bv := -INF
	for k in 9:
		var a := ang + (k + 1) / 2 * 0.7 * (1 if k % 2 == 0 else -1)
		var q: Vector3 = space.stand_near(at, r if k < 6 else r + 0.35, a)
		var near := 9.0
		for o: int in inside:
			if o != who.id:
				near = minf(near, cast[o].loc.distance_to(q))
		var v := minf(near, 0.8) - k * 0.02
		if v > bv:
			bv = v
			best = q
		if near >= 0.75:
			return q
	return best


func join_circle(q: RefCounted, conv: Dictionary, place: Dictionary) -> void:
	if q.slot >= 0 and space.slots[q.slot]["tag"] in ["sentar", "comer", "jogo"] and q.loc.distance_to(place["pos"]) < 4.0:
		return
	_end_act(q)
	if conv["inter"] == "banho_espuma":
		var sl: int = space.free_slot("ducha", q.loc, rng)
		if sl >= 0:
			_go(q, sl)
			q.outfit = "banho"
			return
	space.leave(q)
	var k: int = conv["who"].find(q.id)
	var to: Vector3 = spot(q, place["pos"], 1.2, cast[conv["b"]].yaw + 0.9 * k * (1 if k % 2 == 0 else -1))
	_walk(q, to, conv["room"], atan2(place["pos"].x - to.x, place["pos"].z - to.z))


func queue_end(_c: Dictionary) -> void:
	pass


# ------------------------------------------------------------------ texto da conversa

const FILL := {"convivio": ["resposta", "papo", "pergunta", "historia", "riso", "concorda", "discorda", "muda_assunto"], "humor": ["riso", "piada", "ironia"], "emocional": ["desabafo", "consolo", "conselho", "silencio"],
	"conflito": ["rebate", "acusacao", "ironia", "grito", "interrompe"], "romance": ["flerte", "riso", "pergunta", "elogio"], "estrategia": ["estrategia", "duvida", "concorda", "pergunta"], "fofoca": ["reage_fofoca", "fofoca", "duvida", "ironia"]}
const LISTEN := ["resposta", "consolo", "conselho", "agradece", "rebate", "reage_fofoca", "reage_segredo", "aceita_voto", "aceita_alianca", "recusa_alianca", "flerte_aceita", "flerte_recusa", "aceita_desculpa", "recusa_desculpa", "duvida", "defesa_propria", "desconversa", "confronta_mentira", "aceita_quarto", "recusa_quarto", "aparta_reage"]


var cruise := false      # tempo sendo avançado: o participante do jogador come, dorme e conversa sozinho
var rich := false        # o jogo na tela liga: conversas com mais falas


func script_conv(c: Dictionary, d: Dictionary) -> void:
	if talk == null:
		return
	var a: RefCounted = cast[c["a"]]
	var b: RefCounted = cast[c["b"]]
	var moves: Array = (d["moves"] if c["ok"] else d["moves_no"]).duplicate()
	var dur: float = c["t1"] - c["t0"]
	# na tela a conversa precisa de fala o tempo todo; na simulação em massa basta o esqueleto
	var want := clampi(int(dur / (1.9 if rich else 2.4)), moves.size(), 18 if rich else 11)
	var fl: Array = FILL.get(d["cat"], FILL["convivio"])
	while moves.size() < want and (c["ok"] or rich and d["cat"] != "conflito" and moves.size() < 5) and d["id"] != "noite_juntos":
		moves.append(fl[trng.randi() % fl.size()])
	if d["cat"] == "convivio" and moves.size() > 6:
		moves[-1] = "despedida"
	var about: RefCounted = cast[c["about"]] if c["about"] >= 0 else null
	if about == null and c["info"] >= 0 and infos.has(c["info"]):
		about = cast[infos[c["info"]]["a"]]
	var mem: Dictionary = social_mem(a, b)
	var raining: bool = float(weather()["chuva"]) > 0.25
	var last := -1
	for i in moves.size():
		var mv := str(moves[i])
		var who: int = a.id if i % 2 == 0 else b.id
		if mv in LISTEN and i < d["moves"].size():
			who = b.id if last != b.id else (a.id if mv in ["conselho"] else b.id)
		if c["who"].size() > 2 and i > 1 and trng.randf() < 0.45:
			who = c["who"][trng.randi() % c["who"].size()]
		if who == last and i > 0:
			who = b.id if who == a.id else a.id
		var sp: RefCounted = cast[who]
		var to: RefCounted = b if who != b.id else a
		var x := {"a": sp, "b": to, "c": about, "topic": c["topic"], "mem": mem if i == 0 or mv == "recorda" else {}, "tone": c["tone"], "d": {"form": c["form"], "ok": c["ok"], "info": infos.get(c["info"], {}), "dia": day(), "hora": minute() / 60.0, "alvo": c["about"], "publico": 0, "chuva": raining},
			"first": i == 0, "group": c["who"].size() > 2}
		var txt: String = talk.line(mv, x, trng)
		if txt != "":
			c["lines"].append({"t": c["t0"] + dur * (i + 0.15) / moves.size(), "id": who, "para": to.id, "mv": mv, "txt": txt})
			last = who
	if rich:
		_listen_back(c, d)


const BACK := {"fofoca": "escuta_fofoca", "emocional": "escuta_triste", "conflito": "escuta_bravo", "estrategia": "escuta_jogo", "romance": "escuta_flerte"}
const CUT := ["Deixa eu falar! ", "Não, não, ", "Para! ", "Escuta aqui, ", "Eu não terminei! ", "Peraí, "]


func _listen_back(c: Dictionary, d: Dictionary) -> void:
	## Conversa de gente: quem ouve solta um "aham" no meio, e em briga um atropela o outro.
	var l: Array = c["lines"]
	var out: Array = []
	var hot: bool = d["cat"] == "conflito" and not c["ok"]
	for i in l.size():
		var x: Dictionary = l[i]
		var nxt: float = l[i + 1]["t"] if i + 1 < l.size() else c["t1"]
		var words: PackedStringArray = str(x["txt"]).split(" ")
		if hot and i + 1 < l.size() and words.size() > 7 and l[i + 1]["id"] != x["id"] and trng.randf() < 0.4:
			# interrompido: a frase morre no meio e a resposta vem por cima
			x["txt"] = " ".join(words.slice(0, int(words.size() * trng.randf_range(0.5, 0.75)))).trim_suffix(",").trim_suffix(".") + "..."
			l[i + 1]["t"] = lerpf(float(x["t"]), nxt, 0.55)
			if trng.randf() < 0.45:
				var nt := str(l[i + 1]["txt"])
				l[i + 1]["txt"] = CUT[trng.randi() % CUT.size()] + (nt if nt.begins_with(cast[x["id"]].apelido) else nt.left(1).to_lower() + nt.substr(1))
			out.append(x)
			continue
		out.append(x)
		if words.size() > 9 and trng.randf() < 0.42:
			var who: int = x["para"]
			if c["who"].size() > 2 and trng.randf() < 0.5:
				who = c["who"][trng.randi() % c["who"].size()]
			if who == x["id"]:
				continue
			var kind := str(BACK.get(d["cat"], "escuta")) if trng.randf() < 0.7 else "escuta"
			var t: String = talk.line(kind, {"a": cast[who], "b": cast[x["id"]], "c": null, "topic": c["topic"], "mem": {}, "tone": c["tone"], "d": {}, "first": false, "group": false}, trng)
			if t != "" and t != "Hum.":
				out.append({"t": lerpf(float(x["t"]), nxt, trng.randf_range(0.45, 0.7)), "id": who, "para": x["id"], "mv": "escuta", "txt": t})
	c["lines"] = out


func social_mem(a: RefCounted, b: RefCounted) -> Dictionary:
	var best := {}
	var bv := 0.25
	for m: Dictionary in a.mem:
		if b.id in m["quem"]:
			var v := float(m["forca"]) * exp(-(now - float(m["abs"])) / 14400.0)
			if v > bv:
				bv = v
				best = m.duplicate()
	if not best.is_empty():
		best["dia"] = int(float(best["abs"]) / 1440.0) + 1
	return best


# ------------------------------------------------------------------ acontecimentos e dia

func event(tipo: String, quem: Array, sala: String, forca: float, d: Dictionary, priv: bool, wit: Array = []) -> Dictionary:
	var e := {"id": next_id(), "abs": now, "dia": day(), "tipo": tipo, "quem": quem, "sala": sala, "forca": clampf(forca, 0.0, 1.2), "privado": priv, "d": d, "exib": 0.0, "roda": wit if wit.size() > 2 else []}
	events.append(e)
	_day_evs.append(e)
	happened.emit(e)
	return e


func _new_day() -> void:
	## 6h da manhã: fecha a edição do dia, o público reage, as relações assentam, planos novos.
	var aired: Array = audience.episode(_day_evs)
	story.day_end(aired)
	_day_evs.clear()
	var base_f := minf(0.6, day() * 0.0055)
	for o: int in inside:
		var p: RefCounted = cast[o]
		_update(p)
		p.st["dias"] += 1
		p.hist.append([day() - 1, snappedf(audience.popularity(o), 0.001), snappedf(p.mood(), 0.01), snappedf(p.emo[16], 0.01)])
		p.fatigue = lerpf(p.fatigue, clampf(base_f * (1.35 - p.t("res_pressao") * 0.8) + p.emo[16] * 0.3 + (0.15 if p.needs[2] < 0.35 else 0.0), 0.0, 1.0), 0.15)
		p.needs[12] = maxf(p.needs[12], 0.25)
		p.feel(11, 0.05 + 0.12 * p.t("apego") * rng.randf(), "saudade")
		social.compress(p)
		social.night(p)
	for o: int in inside:
		var p: RefCounted = cast[o]
		strat.daily(p)
		if (day() + o) % 7 == 0:
			strat.choose_style(p)
	sujeira = minf(1.0, sujeira + 0.08)
	comida_pronta *= 0.4
	_heat()
	if events.size() > 6000:
		events = events.slice(-4500)
	for k: int in infos.keys():
		if now - float(infos[k]["abs"]) > 20000.0 and infos[k]["tipo"] != "segredo":
			infos.erase(k)
	if cfg["desistencia"]:
		for o: int in inside.duplicate():
			var p: RefCounted = cast[o]
			if day() > 6 and p.fatigue > 0.5 and p.emo[16] > 0.62 and p.emo[1] > 0.4 and rng.randf() < 0.012 * (1.5 - p.t("res_pressao")) and not p.is_player and inside.size() > int(cfg["finalistas"]) + 2 and not cer.active:
				cer.quit(p)
				break
	for x: Dictionary in secret.duplicate():
		if now >= float(x["volta"]):
			cer.come_back(x)
	day_done.emit(day() - 1)


func _heat() -> void:
	var h := (next_vote - now) / 60.0
	vote_heat = 0.0 if h < 0 or h > 72 else clampf(1.0 - h / 72.0, 0.1, 1.0)


func remove(p: RefCounted, st: String) -> void:
	## Tira alguém da casa e mexe com quem fica.
	_update(p)
	if p.conv >= 0 and convs.has(p.conv):
		var c: Dictionary = convs[p.conv]
		convs.erase(p.conv)
		for o: int in c["who"]:
			cast[o].conv = -1
			cast[o].next = now + 1.0
	space.leave(p)
	p.status = st
	p.act = {}
	p.trip = {}
	inside.erase(p.id)
	if st != "secreto":
		p.out_day = day()
		if p.ally >= 0:
			strat.leave_ally(p, "")
		for o: int in inside:
			var q: RefCounted = cast[o]
			var r: PackedFloat32Array = q.rel[p.id]
			var close := maxf(0.0, r[Defs.AFIN]) * 0.6 + r[Defs.LEAL] * 0.3 + (0.6 if q.partner == p.id else 0.0)
			q.feel(1, close * 0.7, "saida:" + str(p.id))
			q.feel(10, close * 0.4, "saida:" + str(p.id))
			q.feel(15, clampf(r[Defs.RIVA] + r[Defs.RESS] * 0.5, 0.0, 0.6), "saida:" + str(p.id))
			if close > 0.35:
				social.remember(q, "eliminacao", [p.id], -0.7, 0.7, "", 1.0, -1, {}, 0.5, "S")
			if q.partner == p.id:
				q.partner = -1
			q.belief_vote.erase(p.id)
		p.partner = -1
		cast.filter(func(x: RefCounted) -> bool: return x.vote_target == p.id).map(func(x: RefCounted) -> void: x.vote_target = -1)
	if lider == p.id:
		lider = -1


# ------------------------------------------------------------------ jogador

func ask(tipo: String, texto: String, opcoes: Array, extra := {}) -> void:
	## Pausa a temporada até o jogador responder com answer().
	prompt = {"tipo": tipo, "texto": texto, "opcoes": opcoes}
	prompt.merge(extra)
	prompted.emit(prompt)


func answer(v: Variant) -> void:
	var pr := prompt
	prompt = {}
	cer.reply(pr, v)


func player_interact(target: int, inter: String, opt := {}) -> Dictionary:
	## O jogador começa uma interação do catálogo. Devolve {} se não dá agora.
	var p: RefCounted = cast[player]
	var b: RefCounted = cast[target]
	if p.conv >= 0 or p.busy or not social.available(b) or not Defs.db().inter_by.has(inter):
		return {}
	_update(p)
	return social.start(p, b, Defs.db().inter_by[inter], {}, opt)


func player_options(target: int, all := false) -> Array:
	## Interações que fazem sentido agora com essa pessoa, as melhores primeiro. `all` libera o que ainda não tem
	## clima: o jogador pode tentar, e a outra pessoa responde como responderia.
	var p: RefCounted = cast[player]
	var b: RefCounted = cast[target]
	var c: Dictionary = social.context(p, b)
	var out: Array = []
	var v: PackedFloat32Array = social.vec(p, b, c)
	for d: Dictionary in Defs.db().inter:
		if d["adulto"] and not cfg.get("adulto", true) or d["id"] == "apartar" or d["id"] == "jogar_bebida" and party == "":
			continue
		if all or d["cat"] != "romance" and d["id"] != "jogar" or social.allowed(d, v):
			if d["cat"] == "romance" and not CastGen.can_attract(p, b) and d["id"] != "chamar_dancar" and not all:
				continue
			if d["id"] in ["fofocar", "avisar"] and float(c["tem_novidade"]) <= 0.0:
				continue
			if d["id"] == "romper_alianca" and float(c["mesma_alianca"]) < 0.5 or d["id"] == "propor_alianca" and float(c["mesma_alianca"]) > 0.5:
				continue
			if d["id"] in ["chamar_dancar", "brindar"] and party == "" or d["id"] == "combinar_voto" and not can_vote(p) or d["id"] == "puxar_saco" and lider != target:
				continue
			out.append({"id": d["id"], "nome": d["nome"], "cat": d["cat"], "u": social.want(d, p, v) + float(d["base"])})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["u"] > y["u"])
	return out


func fight_of(id: int) -> Dictionary:
	## A briga em que a pessoa está agora, ou {}.
	var k: int = cast[id].conv
	if k < 0 or not convs.has(k):
		return {}
	var c: Dictionary = convs[k]
	return c if Defs.db().inter_by[c["inter"]]["cat"] == "conflito" and now >= float(c["t0"]) else {}


func player_break_up(id: int) -> Dictionary:
	## O jogador entra no meio: a discussão acaba ali e ele segura a pessoa escolhida.
	var c := fight_of(id)
	var p: RefCounted = cast[player]
	if c.is_empty() or p.conv >= 0 or p.busy or player in c["who"]:
		return {}
	var other: int = c["b"] if c["a"] == id else c["a"]
	_update(p)
	c["separado"] = true         # ninguém mais precisa entrar no meio
	social.finish(c)
	if not social.available(cast[id]):
		return {}
	return social.start(p, cast[id], Defs.db().inter_by["apartar"], {}, {"about": other})


func player_walk_out() -> void:
	## Larga a conversa no meio. Quem ficou falando sozinho sente, e sente mais se a conversa era séria.
	var p: RefCounted = cast[player]
	if p.conv < 0 or not convs.has(p.conv):
		return
	var c: Dictionary = convs[p.conv]
	var left: float = clampf((float(c["t1"]) - now) / maxf(0.5, float(c["t1"]) - float(c["t0"])), 0.0, 1.0)
	var deep: bool = Defs.db().inter_by[c["inter"]]["cat"] in ["emocional", "romance", "conflito"]
	for o: int in c["who"]:
		if o != player and left > 0.25:
			cast[o].radd(player, Defs.AFIN, -0.05 * left * (1.6 if deep else 1.0))
			cast[o].radd(player, Defs.RESS, 0.04 * left * (1.6 if deep else 0.6))
			cast[o].feel(9, 0.12 * left, "largou:" + str(player))
	social.finish(c)
	p.next = now + 5.0


func player_go(to: Vector3, room: String, yaw: float) -> void:
	var p: RefCounted = cast[player]
	if p.conv >= 0 or p.busy:
		return
	_end_act(p)
	space.leave(p)
	p.loc = to
	p.trip = {}
	p.room = room
	p.yaw = yaw


# ------------------------------------------------------------------ salvar

func to_dict() -> Dictionary:
	var E := HM._enc
	return {"v": 1, "seed": seed_v, "rng": str(rng.state), "trng": str(trng.state), "cfg": cfg, "now": now, "cast": cast.map(func(p: RefCounted) -> Dictionary: return p.to_dict()), "inside": inside,
		"events": E.call(events), "infos": E.call(infos), "info_recent": info_recent, "convs": E.call(convs), "agenda": agenda, "plan": plan, "cycle_len": cycle_len, "lider": lider, "last_lider": last_lider, "immune": immune,
		"nominated": nominated, "punished": punished, "secret": secret, "last_win": E.call(last_win), "basic": basic, "party": party, "party_def": party_def, "party_until": party_until, "sujeira": sujeira, "comida_pronta": comida_pronta,
		"vote_heat": vote_heat, "next_vote": next_vote, "flags": E.call(flags), "out_order": out_order, "results": E.call(results), "trials": E.call(trials), "champion": champion, "finished": finished, "player": player, "prompt": E.call(prompt),
		"id": _id, "freq": freq, "worn": worn, "groups": E.call(strat.groups), "aud": audience.to_dict(), "arcs": E.call(story.arcs), "days": E.call(story.days), "best": E.call(story.best), "day_evs": _day_evs.map(func(e: Dictionary) -> int: return e["id"]),
		"occ": Array(space.occ), "cer": E.call(cer.to_dict()), "acts": E.call(acts.to_dict()), "talk": talk.to_dict() if talk != null and talk.has_method("to_dict") else {}}


func from_dict(d: Dictionary) -> void:
	_mods()
	var D := HM.dec
	seed_v = int(d["seed"])
	cast.clear()
	for c: Dictionary in d["cast"]:
		var p := HM.new()
		p.from_dict(c)
		cast.append(p)
	for k: String in ["cfg", "inside", "events", "infos", "info_recent", "convs", "agenda", "plan", "immune", "nominated", "punished", "secret", "last_win", "basic", "party_def", "flags", "out_order", "results", "trials", "prompt", "freq", "worn"]:
		set(k, D.call(d[k]))
	for k: String in ["now", "party_until", "sujeira", "comida_pronta", "vote_heat", "next_vote"]:
		set(k, float(d[k]))
	for k: String in ["cycle_len", "lider", "last_lider", "champion", "player"]:
		set(k, int(d[k]))
	party = d["party"]
	finished = d["finished"]
	_id = int(d["id"])
	strat.groups = D.call(d["groups"])
	audience.from_dict(D.call(d["aud"]))
	story.arcs = D.call(d["arcs"])
	story.days = D.call(d["days"])
	story.best = D.call(d["best"])
	var ids: Array = D.call(d["day_evs"])
	_day_evs = events.filter(func(e: Dictionary) -> bool: return e["id"] in ids)
	space.occ = PackedInt32Array(d["occ"])
	cer.from_dict(D.call(d["cer"]))
	acts.from_dict(D.call(d.get("acts", {})))
	rng.state = str(d["rng"]).to_int()
	trng.state = str(d["trng"]).to_int()
	if talk != null and talk.has_method("from_dict"):
		talk.from_dict(d.get("talk", {}))


func save_file(path: String) -> bool:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "", false, true))
	return true


func load_file(path: String) -> bool:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return false
	from_dict(d)
	return true
