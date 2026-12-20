class_name LifeSystem
extends Node
## A vida interior dos moradores, por cima da rotina (SimWorld na fatia, RegionSim no mapa
## gerado). Aqui as pessoas percebem o que acontece em volta (ouvem e veem, com alcance, visão
## para a frente, sono e paredes no meio), sentem (medo, raiva, susto, curiosidade...), guardam
## na memória, formam opinião sobre quem fez e escolhem o que fazer conforme o jeito de cada uma:
## fugir, abaixar, olhar, filmar, chegar perto para ver, ligar para a polícia ou para o socorro,
## socorrer, mandar parar, proteger o filho, correr para um adulto. Também conversam na rua com
## quem conhecem, passam adiante o que viram (a fama do jogador corre de boca em boca), evitam
## ou cumprimentam o jogador pelo que sabem dele, correm da chuva e têm os acontecimentos do
## dia a dia (aumento, bronca, conta, gripe, briga em casa...). Tudo vem de data/life/vida.json.
##
## Regras que não mudam: criança nunca se aproxima do perigo nem enfrenta ninguém (só foge,
## abaixa, olha de longe ou corre para um adulto da casa); respostas "so_adulto" nunca são
## escolhidas por menor de 18. Aqui ninguém agride ninguém: qualquer dano continua passando
## pelo ActionGate (SimWorld.hurt).

signal reacted(p: Person, kind: String, response: String)
signal emergency_call(kind: String, pos: Vector3, caller: Person)

const CHILD_OK := ["fugir", "abaixar", "olhar", "ignorar", "procurar_responsavel", "afastar", "abrigar"]
const NO_INTERRUPT := ["nocaute", "caido_chao"]

var game: Node
var cfg: Dictionary = {}
var rng := RandomNumberGenerator.new()
var calls: Array = []                 # [{t, tipo, pos, por}]
var stats := {"estimulos": 0, "percebeu": 0, "respostas": {}, "conversas": 0, "rodas": 0, "cumprimentos": 0, "fofocas": 0, "chamados": 0, "eventos": 0}
var _t := 0.0
var _last_min := 0.0
var _reacting: Dictionary = {}        # id -> Person com reação em andamento
var _lines: Array = []                # falas marcadas: [segundo real, Person, texto, interlocutor, objetivo]
var _clock := 0.0
var _raining := false
var _place_cache := ""
var circles := preload("res://scripts/life/place_talk.gd").new()
var crowd := Crowd.new()               # desvio e encontrão de quem está na tela
var _seen: Array = []
var _event_count: Dictionary = {}     # resposta -> quantos já escolheram neste acontecimento


func setup(g: Node) -> void:
	game = g
	name = "Vida"
	rng.seed = int(DB.cfg("semente", 2026)) + 3301
	var f := FileAccess.open("res://data/life/vida.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())
	circles.setup(cfg.get("rodas", {}), rng.seed + 19)
	_last_min = Clock.minutes
	Bus.noise.connect(_on_noise)
	for w: SimWorld in worlds():
		w.life = self
		if w == game.sim:
			w.street_traffic = game.get("traffic") as Traffic
		w.person_died.connect(_on_death)


func worlds() -> Array:
	var out: Array = []
	if game.sim:
		out.append(game.sim)
	if game.get("region") != null and game.region:
		out.append(game.region)
	return out


func world_of(p: Person) -> SimWorld:
	return game.region if p.has_meta("regiao") and game.region else game.sim


func find(id: int) -> Person:
	if id >= RegionSim.ID0:
		return game.region.by_id.get(id) if game.get("region") != null and game.region else null
	if id >= 0 and game.sim and id < game.sim.people.size():
		return game.sim.people[id]
	return null


## A cabeça da pessoa (criada na primeira vez que alguém precisa dela).
func mind(p: Person) -> Mind:
	var now := Clock.minutes
	if p.mind == null:
		var m := Mind.new()
		m.axes = Mind.axes_for(p, cfg)
		p.mind = m
		p.mind_t = now
		_roll_days(p, m, true)
		return m
	var m2: Mind = p.mind
	if now - p.mind_t > 0.5:
		m2.decay(now - p.mind_t, cfg)
		p.mind_t = now
	return m2


func _pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()] if not a.is_empty() else ""


func line(key: String) -> String:
	return String(_pick((cfg.get("falas", {}) as Dictionary).get(key, [])))


# ------------------------------------------------------------------ acontecimentos

func _on_noise(pos: Vector3, radius: float, kind: String, source: Node) -> void:
	var by_player := false
	if game.player and source != null:
		by_player = source == game.player or source == game.player.vehicle
	stimulus(kind, pos, {"radius": radius, "by_player": by_player})


func _on_death(p: Person) -> void:
	stimulus("morte", p.pos, {"by_player": p.killed_by_player, "victim": p.id})


## Algo aconteceu em `pos`. opts: radius (alcance do som, se diferente do padrão), by_player,
## victim (id de quem sofreu: não reage como testemunha), victim_pos.
func stimulus(kind: String, pos: Vector3, opts: Dictionary = {}) -> void:
	kind = String((cfg.get("sinonimos", {}) as Dictionary).get(kind, kind))
	var sd: Dictionary = (cfg.get("estimulos", {}) as Dictionary).get(kind, {})
	if sd.is_empty():
		return
	stats["estimulos"] += 1
	var hear := float(opts.get("radius", sd.get("ouve", 0.0)))
	if float(sd.get("ouve", 0.0)) <= 0.0:
		hear = 0.0
	var see := float(sd.get("ve", 0.0))
	var reach := maxf(hear, see)
	if reach <= 0.0:
		return
	_place_cache = String(game.place_name(pos)) if game.has_method("place_name") else ""
	if _place_cache == "":
		_place_cache = "uma rua perto de casa"
	# quem está mais perto reage primeiro; cada resposta tem um teto por acontecimento (ninguém
	# precisa de trinta pessoas ligando para a polícia ao mesmo tempo)
	var who: Array = []
	for w: SimWorld in worlds():
		for p: Person in w.near(pos, reach):
			who.append([p.pos.distance_squared_to(pos), p, w])
	who.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_event_count = {}
	for e: Array in who:
		_perceive(e[2], e[1], kind, sd, pos, hear, see, opts)


func _perceive(w: SimWorld, p: Person, kind: String, sd: Dictionary, pos: Vector3, hear: float, see: float, opts: Dictionary) -> void:
	if p.state == Person.DEAD or p.state == Person.AWAY or p.state == Person.RIDE:
		return
	if p.id == int(opts.get("victim", -99)) or String(p.goal.get("act", "")) in NO_INTERRUPT:
		return
	var d := p.pos.distance_to(pos)
	var sleeping: bool = p.state == Person.ACT and String(p.goal.get("act", "")) == "dormir"
	var indoors := p.bid >= 0
	var saw := false
	if see > 0.0 and d <= see and not sleeping and (not indoors or d < 8.0):
		var to := pos - p.pos
		to.y = 0.0
		var fwd := Vector3(sin(p.yaw), 0, cos(p.yaw))
		saw = d < 8.0 or to.normalized().dot(fwd) > -0.2
	if saw and kind in ["morte", "arrombamento"] and game.get("consequences"):
		saw = game.consequences.sees(p, pos)
	var heard := hear > 0.0 and d <= hear * (0.35 if sleeping else 1.0) * (0.6 if indoors else 1.0)
	if not saw and not heard:
		return
	stats["percebeu"] += 1
	var now := Clock.minutes
	var m := mind(p)
	var reach := maxf(hear, see)
	var k := 1.0 - 0.6 * d / maxf(reach, 1.0)
	var by_player := bool(opts.get("by_player", false))
	if by_player and kind == "morte" and saw and game.get("consequences"):
		# Ver a vítima cair não basta para reconhecer o autor.
		by_player = game.consequences.sees(p, game.player.global_position)
	for e in sd.get("emocoes", {}):
		var amt := float(sd["emocoes"][e]) * k * (0.6 + 0.8 * m.axis("neuroticismo"))
		if e == "medo":
			amt *= 1.3 - m.axis("coragem")
		m.feel(e, amt)
	p.fear = maxf(p.fear, float(m.emo.get("medo", 0.0)))
	var md: Dictionary = sd.get("memoria", {})
	var text := String(md.get("texto_viu" if saw else "texto", ""))
	if text != "":
		text = text.format({"lugar": _place_cache})
		var key := "%s@%d,%d@%d" % [kind, roundi(pos.x / 30.0), roundi(pos.z / 30.0), int(now / 120.0)]
		var weight := float(md.get("peso", 0.4)) * (1.0 if saw else 0.7)
		if m.remember(now, key, text, weight, float(md.get("valencia", -0.3)), Mind.PLAYER if by_player and saw else -2, pos, saw):
			(m.mem[-1] as Dictionary)["conta"] = String(md.get("conta", "")).format({"lugar": _place_cache})
			p.remember(now, text)
			if weight >= 0.5 and w is RegionSim:
				(w as RegionSim).mark(p)
	if by_player and saw:
		m.shift_opinion(Mind.PLAYER, float(sd.get("opiniao", 0.0)) * (0.6 + 0.4 * k))
	if by_player and (saw or kind == "disparo"):
		w.crime_seen.emit(p, kind, pos)
	var found: Dictionary = {}
	var resp := _choose(w, p, m, sd, d, sleeping, indoors, by_player, found)
	if resp == "":
		return
	var rd: Dictionary = (cfg.get("respostas", {}) as Dictionary).get(resp, {})
	var pri := int(rd.get("prioridade", 1))
	if m.busy(now) and m.react_pri >= pri:
		return
	if p.state == Person.FLEE and pri < 5:
		return
	(stats["respostas"] as Dictionary)[resp] = int((stats["respostas"] as Dictionary).get(resp, 0)) + 1
	_event_count[resp] = int(_event_count.get(resp, 0)) + 1
	# Identificar o som da porta ou avistar só a vítima permite pedir ajuda,
	# mas não atribuir a autoria ao jogador.
	if not saw and kind == "arrombamento" or not by_player and kind == "morte":
		opts = opts.duplicate()
		opts["by_player"] = false
	_do(w, p, m, resp, rd, pos, opts, found)
	reacted.emit(p, kind, resp)


func _choose(w: SimWorld, p: Person, m: Mind, sd: Dictionary, d: float, sleeping: bool, indoors: bool, by_player: bool, found: Dictionary) -> String:
	var opts: Array = []
	var tot := 0.0
	var child := p.age < 13
	var minor := p.age < 18
	for r: Dictionary in sd.get("respostas", []):
		var id := String(r["id"])
		var wgt := float(r.get("crianca", 0.0)) if child else float(r.get("peso", 0.0))
		if child and not id in CHILD_OK:
			wgt = 0.0
		if minor and bool(r.get("so_adulto", false)):
			wgt = 0.0
		if wgt <= 0.0 or d < float(r.get("dist_min", 0.0)) or d > float(r.get("dist_max", 1e9)):
			continue
		if bool(r.get("sem_perigo", false)) and by_player:
			continue
		var cap := int(((cfg.get("respostas", {}) as Dictionary).get(id, {}) as Dictionary).get("teto", 0))
		if cap > 0 and int(_event_count.get(id, 0)) >= cap:
			continue
		if sleeping and not id in ["fugir", "abaixar", "ignorar"]:
			continue
		if indoors and id in ["aproximar", "socorrer", "repreender", "abrigar"]:
			continue
		if id == "proteger":
			var kid := _kin_near(w, p, 30.0, true)
			if kid == null:
				continue
			found["kin"] = kid
		elif id == "procurar_responsavel":
			var adult := _kin_near(w, p, 40.0, false)
			if adult == null:
				continue
			found["kin"] = adult
		elif id == "abrigar" and p.state != Person.ACT and p.state != Person.WALK:
			continue
		for ax in r.get("jeito", {}):
			wgt *= maxf(0.05, 1.0 + float(r["jeito"][ax]) * (m.axis(ax) - 0.5) * 2.0)
		# quem está dentro de casa não sai correndo para a rua: fica abaixado
		if indoors and id == "fugir" and d > 10.0:
			id = "abaixar"
		opts.append([id, wgt])
		tot += wgt
	if opts.is_empty():
		return ""
	var x := rng.randf() * tot
	for o: Array in opts:
		x -= float(o[1])
		if x <= 0.0:
			return o[0]
	return opts[-1][0]


func _kin_near(w: SimWorld, p: Person, radius: float, want_child: bool) -> Person:
	## Criança da casa por perto (para proteger) ou adulto da casa por perto (para correr até ele).
	var best: Person = null
	var bd := radius
	for o: Person in w.household_of(p):
		if o == p or o.state == Person.DEAD or o.state == Person.AWAY or o.state == Person.RIDE:
			continue
		if want_child != (o.age < 13) or (not want_child and o.age < 18):
			continue
		var d := o.pos.distance_to(p.pos)
		if d < bd and d > 1.5:
			bd = d
			best = o
	return best


# ------------------------------------------------------------------ respostas

func _do(w: SimWorld, p: Person, m: Mind, resp: String, rd: Dictionary, pos: Vector3, opts: Dictionary, found: Dictionary) -> void:
	var now := Clock.minutes
	if resp == "ignorar":
		return
	var dur: Array = rd.get("dura", [4, 8])
	var secs := rng.randf_range(float(dur[0]), float(dur[1]))
	var mins := secs * Clock.rate
	m.react = resp
	m.react_pri = int(rd.get("prioridade", 1))
	m.react_until = now + mins
	m.pending = {}
	_reacting[p.id] = p
	var say := String(rd.get("fala", ""))
	var away := p.pos - pos
	away.y = 0.0
	if away.length() < 0.2:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	away = away.normalized()
	var then := {"pose": String(rd.get("pose", "em_pe")), "label": String(rd.get("rotulo", "")), "mins": mins, "face": pos}
	match resp:
		"fugir":
			w.flee(p, pos)
			m.react_until = now + 25.0
		"afastar":
			_go(w, p, p.pos + away * float(rd.get("distancia", 14.0)), false, {}, String(rd.get("rotulo", "")))
			m.react_until = now + 12.0
		"abrigar":
			_shelter(w, p)
			m.react_until = now + 8.0
			say = "chuva" if rng.randf() < 0.3 else ""
		"aproximar":
			var ring: Array = rd.get("anel", [6, 10])
			var side := Vector3(-away.z, 0, away.x) * rng.randf_range(-3.0, 3.0)
			_go(w, p, pos + away * rng.randf_range(float(ring[0]), float(ring[1])) + side, false, then, "Indo ver o que aconteceu")
			m.react_until = now + mins + 40.0
			say = ""
			_say_later(p, line(String(rd.get("fala", ""))), rng.randf_range(4.0, 9.0))
		"socorrer":
			var vp: Vector3 = opts.get("victim_pos", pos)
			_go(w, p, vp + away * 1.1, true, then, "Correndo para socorrer")
			m.react_until = now + mins + 30.0
		"proteger":
			var kid: Person = found.get("kin")
			then["face"] = kid.pos
			_go(w, p, kid.pos + (p.pos - kid.pos).normalized() * 0.8, true, then, "Correndo até a criança")
			m.react_until = now + mins + 20.0
		"procurar_responsavel":
			var adult: Person = found.get("kin")
			_go(w, p, adult.pos + (p.pos - adult.pos).normalized() * 0.7, true, {"pose": "encolhido", "label": "Agarrado a um adulto", "mins": 8.0 * Clock.rate, "face": pos}, String(rd.get("rotulo", "")))
			m.react_until = now + 30.0
			say = "crianca_medo"
		_:
			_hold(w, p, then)
	if rd.has("chamado"):
		m.pending = {"tipo": String(rd["chamado"]), "pos": pos, "by_player": bool(opts.get("by_player", false))}
	if say != "":
		var txt := line(say)
		if txt != "":
			p.say(txt, 3.5)


## Para onde está e faz a pose da reação por um tempo (minutos de jogo em then.mins).
func _hold(w: SimWorld, p: Person, then: Dictionary) -> void:
	w._release(p)
	p.talk_to = -1
	p.path = PackedVector3Array()
	p.path_i = 0
	w.apply_then(p, then)


func _go(w: SimWorld, p: Person, target: Vector3, running: bool, then: Dictionary, label: String) -> void:
	w._release(p)
	p.talk_to = -1
	if w is RegionSim:
		var reg := w as RegionSim
		target.y = reg.data.height(target.x, target.z)
		p.goal = {"act": "reacao", "then": then}
		if p.pos.distance_to(target) < 45.0 or reg.graph == null:
			p.path = PackedVector3Array([target])
		else:
			p.path = reg.graph.walk_path(p.pos, target)
		p.path_i = 0
		p.state = Person.WALK
	else:
		w._set_goal(p, {"act": "reacao", "pos": target, "bid": -1, "floor": 0, "label": label, "then": then})
	p.running = running
	p.pose = "correr" if running else "andar"
	p.label = label


func _shelter(w: SimWorld, p: Person) -> void:
	## Na chuva, quem caminha apressa o passo. A agenda regional considera o serviço e as fachadas próximas.
	if p.bid >= 0:
		return
	if w is RegionSim and p.goal.get("act") in ["lugar", "ir"] and p.goal.has("place"):
		var place: Dictionary = p.goal.place
		if place.get("plantao", false) or place.get("abrigo", false):
			return
		if p.state == Person.ACT:
			# A agenda local decide se há um abrigo próximo ou se volta para casa.
			p.act_until = Clock.minutes
			return
	if p.state == Person.WALK:
		p.running = true
		return
	if w is RegionSim:
		var home := {"pos": p.get_meta("porta", p.pos), "nome": "casa", "dentro": true}
		p.goal = {"act": "ir", "place": home, "until": Clock.minutes + 50.0}
		var reg := w as RegionSim
		p.path = reg.graph.walk_path(p.pos, home["pos"]) if reg.graph else PackedVector3Array([home["pos"]])
		p.path_i = 0
		p.state = Person.WALK
		p.running = true
		p.label = "Fugindo da chuva"
	elif p.home_bid >= 0 and String(p.goal.get("act", "")) in ["passear", "esperar_livre", "tomar_sol", "nadar"]:
		w._release(p)
		w._go_home(p)
		p.running = true
		p.label = "Fugindo da chuva"


func _say_later(p: Person, text: String, secs: float, other: Person = null) -> void:
	if text != "":
		_lines.append([_clock + secs, p, text, other, p.goal])


func _call(p: Person, pend: Dictionary) -> void:
	var tipo := String(pend.get("tipo", "policia"))
	var pos: Vector3 = pend.get("pos", p.pos)
	calls.append({"t": Clock.minutes, "tipo": tipo, "pos": pos, "por": p.id})
	if calls.size() > 40:
		calls.pop_front()
	stats["chamados"] += 1
	emergency_call.emit(tipo, pos, p)
	if tipo == "policia" and bool(pend.get("by_player", false)) and game.get("crime") != null and game.crime:
		game.crime.reported(pos)


# ------------------------------------------------------------------ laço

func _process(delta: float) -> void:
	_clock += delta
	var i := 0
	while i < _lines.size():
		var e: Array = _lines[i]
		if _clock < float(e[0]):
			i += 1
			continue
		_lines.remove_at(i)
		var p: Person = e[1]
		if p.state in [Person.DEAD, Person.FLEE, Person.AWAY, Person.RIDE] or not is_same(p.goal, e[4]):
			continue
		var other: Person = e[3]
		if other != null and (other.state != Person.ACT or other.goal.get("act") != "conversar" or p.pos.distance_squared_to(other.pos) >= 16.0):
			continue
		p.say(String(e[2]), 3.5)
	_crowd_step(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var now := Clock.minutes
	_last_min = now
	# reações que acabaram: faz a ligação que estava pendente e libera a pessoa
	for id: int in _reacting.keys():
		var p: Person = _reacting[id]
		var m: Mind = p.mind
		if m == null or not p.alive():
			_reacting.erase(id)
			continue
		if now >= m.react_until:
			if not m.pending.is_empty() and p.state != Person.FLEE:
				_call(p, m.pending)
			m.clear_reaction()
			_reacting.erase(id)
	var seen := _on_screen()
	_seen = seen
	for p: Person in seen:
		var m := mind(p)
		if m.day_rolled < Clock.day():
			_roll_days(p, m, false)
	_rain(seen)
	_encounters(seen, now)
	_player_near(seen, now)


func _crowd_step(delta: float) -> void:
	if _seen.is_empty():
		return
	var pp := Vector3.INF
	if game.player and game.player.vehicle == null:
		pp = game.player.global_position
	crowd.step(minf(delta, 0.25), _seen, pp, self)


func _on_screen() -> Array:
	var out: Array = []
	if game.npcs == null:
		return out
	for id: int in game.npcs.bodies:
		var p := find(id)
		if p and p.alive() and p.state != Person.RIDE:
			out.append(p)
	return out


func _rain(seen: Array) -> void:
	var r: float = Weather.current.rain if Weather.current else 0.0
	var on := r > 0.35 if not _raining else r > 0.15
	if on and not _raining:
		var sd: Dictionary = (cfg.get("estimulos", {}) as Dictionary).get("chuva", {})
		for p: Person in seen:
			if p.bid >= 0 or p.state == Person.FLEE:
				continue
			var m := mind(p)
			if m.busy(Clock.minutes):
				continue
			var found: Dictionary = {}
			var w := world_of(p)
			var resp := _choose(w, p, m, sd, 0.0, false, false, false, found)
			if resp != "" and resp != "ignorar":
				(stats["respostas"] as Dictionary)[resp] = int((stats["respostas"] as Dictionary).get(resp, 0)) + 1
				_do(w, p, m, resp, (cfg.get("respostas", {}) as Dictionary).get(resp, {}), p.pos, {}, found)
	_raining = on


# ------------------------------------------------------------------ conversa na rua

func _free_to_talk(p: Person, m: Mind, now: float) -> bool:
	if not p.has_meta("regiao") or p.bid >= 0 or m.busy(now) or now < m.chat_cd or p.fear > 0.3:
		return false
	if p.line != "" or p.age < 5 or p.seat > 0.0 or p.goal.has("roda_ativa"):
		return false
	if p.goal.get("act") == "lugar":
		# Não distraia quem está jogando, trabalhando ou participando de uma roda.
		return p.state == Person.ACT and p.goal.faz in ["porta", "praca", "praia"] and not p.goal.place.get("junto", false)
	return p.state == Person.WALK and not p.running and not p.halt and p.goal.get("act") == "ir"


func _can_pause(p: Person, now: float) -> bool:
	# Trabalho, escola, compromissos e saídas em grupo admitem só aceno de passagem.
	# Trocar a meta de quem está num lugar também apagaria a postura e a hora de saída.
	if p.state != Person.WALK or _raining or p.is_child() or Intent.in_crossing(p):
		return false
	var place: Dictionary = p.goal.get("place", {})
	if place.get("junto", false) or (place.get("dentro", true) and place.get("nome") != "casa"):
		return false
	return float(p.goal.get("until", now)) - now >= 45.0 * Clock.rate


func _know(p: Person, q: Person, m: Mind) -> bool:
	if m.met.has(q.id) or m.opinion.has(q.id):
		return true
	if int(p.get_meta("predio", -1)) == int(q.get_meta("predio", -2)):
		return true
	var wa: Dictionary = p.get_meta("trabalho", {})
	var wb: Dictionary = q.get_meta("trabalho", {})
	if not wa.is_empty() and not wb.is_empty() and not wa.has("longe") and (wa["pos"] as Vector3).distance_to(wb["pos"]) < 1.0:
		return true
	# mesma rua: vizinhos se conhecem de vista
	return (p.get_meta("porta", Vector3.ZERO) as Vector3).distance_to(q.get_meta("porta", Vector3.INF)) < 60.0


func _encounters(seen: Array, now: float) -> void:
	crowd.regroup(seen)
	var count := circles.step(seen, now, _clock, _raining)
	stats["rodas"] += count
	stats["conversas"] += count
	var cc: Dictionary = cfg.get("conversa", {})
	var r2 := pow(float(cc.get("raio", 2.4)), 2.0)
	var free: Array = []
	for p: Person in seen:
		if _free_to_talk(p, p.mind, now):
			free.append(p)
	for i in free.size():
		var p: Person = free[i]
		var m: Mind = p.mind
		if now < m.chat_cd:
			continue
		for j in range(i + 1, free.size()):
			var q: Person = free[j]
			var n: Mind = q.mind
			if now < n.chat_cd or p.pos.distance_squared_to(q.pos) > r2:
				continue
			# criança conversa com criança; adulto, com adulto ou adolescente
			if (p.age < 13) != (q.age < 13):
				continue
			if (p.get_meta("familia", []) as Array).has(q.id):
				continue
			if now - float(m.met.get(q.id, -1e9)) < float(cc.get("espera_par", 900)):
				continue
			var known := _know(p, q, m)
			var extro := (m.axis("extroversao") + n.axis("extroversao")) * 0.5
			var chance := (float(cc.get("chance_conhecido", 0.75)) if known else float(cc.get("chance_estranho", 0.04))) * (0.5 + extro)
			# Uma tentativa por par e intervalo. Cruzar sem falar não cria amizade.
			var window := floori(now / maxf(1.0, float(cc.get("espera_par", 900))))
			var roll := hash(mini(p.id, q.id) * 257 + maxi(p.id, q.id) * 65537 + window)
			if float(posmod(roll, 10000)) * 0.0001 >= chance:
				continue
			m.met[q.id] = now
			n.met[p.id] = now
			var friendly := known and minf(m.opinion_of(q.id), n.opinion_of(p.id)) >= -0.3
			if friendly and _can_pause(p, now) and _can_pause(q, now) and rng.randf() >= 0.55:
				_chat(p, q, m, n, cc, now)
			else:
				_greet(p, q)
			break


func _greeting() -> String:
	if Clock.in_window(Clock.hour_f(), 18.5, 5.0):
		return "cumprimento_noite"
	return "cumprimento_tarde" if Clock.hour_f() >= 12.0 else "cumprimento"


func _greet(p: Person, q: Person) -> void:
	var key := _greeting()
	p.say(line(key), 2.5)
	_say_later(q, line(key), 0.9)
	var cd := float((cfg.get("conversa", {}) as Dictionary).get("espera", 45))
	(p.mind as Mind).chat_cd = Clock.minutes + cd * 0.3
	(q.mind as Mind).chat_cd = Clock.minutes + cd * 0.3
	stats["cumprimentos"] += 1


func _chat(p: Person, q: Person, m: Mind, n: Mind, cc: Dictionary, now: float) -> void:
	var dur: Array = cc.get("dura", [14, 40])
	var secs := rng.randf_range(float(dur[0]), float(dur[1]))
	var mins := secs * Clock.rate
	for pair: Array in [[p, q, m], [q, p, n]]:
		var a: Person = pair[0]
		var b: Person = pair[1]
		var am: Mind = pair[2]
		var w := world_of(a)
		_hold(w, a, {"pose": "conversar", "label": "Conversando com " + b.display_name(), "mins": mins, "face": b.pos})
		a.goal["act"] = "conversar"
		am.chat_cd = now + mins + float(cc.get("espera", 45))
		am.shift_opinion(b.id, 0.05)
	stats["conversas"] += 1
	# o que cada um conta: a lembrança que mais pesa e que o outro ainda não sabe
	var t := 0.0
	p.say(line(_greeting()), 2.5)
	t += 2.8
	var opened := false
	for pair: Array in [[p, q, m, n], [q, p, n, m]]:
		var a: Person = pair[0]
		var b: Person = pair[1]
		var am: Mind = pair[2]
		var bm: Mind = pair[3]
		var news := _news_for(am, bm, now)
		if news.is_empty() or b.age < 13:
			_say_later(a, line("papo" if not opened else "papo_resposta"), t, b)
			opened = true
			t += 3.4
			continue
		opened = true
		_say_later(a, line("fofoca").format({"texto": String(news["conta"])}), t, b)
		t += 4.2
		_say_later(b, line("fofoca_resposta"), t, a)
		t += 3.2
		_tell(a, am, b, bm, news, now)
	if t < secs - 3.0:
		_say_later(p, line("despedida"), secs - 2.0, q)


func _news_for(am: Mind, bm: Mind, now: float) -> Dictionary:
	var best: Dictionary = {}
	var bs := 0.2
	for mm: Dictionary in am.mem:
		if String(mm.get("conta", "")) == "" or bm.knows(String(mm["chave"])):
			continue
		var s := Mind.salience(mm, now)
		if s > bs:
			bs = s
			best = mm
	return best


func _tell(a: Person, am: Mind, b: Person, bm: Mind, news: Dictionary, now: float) -> void:
	## `a` conta para `b`: b passa a saber (de ouvir falar) e muda o que pensa de quem fez.
	var trust := 0.4 + 0.4 * bm.axis("amabilidade") + 0.3 * maxf(bm.opinion_of(a.id), 0.0)
	var who := int(news.get("quem", -2))
	bm.remember(now, String(news["chave"]), "Soube que " + String(news["conta"]), float(news["peso"]) * 0.6, float(news["val"]), who, news.get("pos", Vector3.INF), false)
	(bm.mem[-1] as Dictionary)["conta"] = String(news["conta"])
	b.remember(now, "Soube que " + String(news["conta"]))
	bm.feel("curiosidade", 0.3)
	if float(news["val"]) < -0.5:
		bm.feel("medo", 0.15 * (1.3 - bm.axis("coragem")))
	if who == Mind.PLAYER:
		bm.shift_opinion(Mind.PLAYER, 0.35 * float(news["val"]) * trust)
	stats["fofocas"] += 1
	var w := world_of(b)
	if w is RegionSim:
		(w as RegionSim).mark(b)
		(w as RegionSim).mark(a)


# ------------------------------------------------------------------ o jogador passando

func _player_near(seen: Array, now: float) -> void:
	if game.player == null or game.player.vehicle != null:
		return
	var pc: Dictionary = cfg.get("jogador", {})
	var pp: Vector3 = game.player.global_position
	var r := float(pc.get("raio", 5.0))
	for p: Person in seen:
		var m: Mind = p.mind
		if m == null or not m.opinion.has(Mind.PLAYER) or p.pos.distance_to(pp) > r:
			continue
		if m.busy(now) or p.state == Person.FLEE or now - float(m.met.get(Mind.PLAYER, -1e9)) < float(pc.get("espera", 60)):
			continue
		var op := m.opinion_of(Mind.PLAYER)
		if op <= float(pc.get("evita", -0.45)):
			m.met[Mind.PLAYER] = now
			p.say(line("evita_jogador"), 3.0)
			m.feel("medo", 0.3 * (1.3 - m.axis("coragem")))
			var w := world_of(p)
			if op < -0.75 and m.axis("coragem") < 0.55:
				_do(w, p, m, "fugir", (cfg["respostas"] as Dictionary).get("fugir", {}), pp, {}, {})
			elif p.bid < 0:
				_do(w, p, m, "afastar", (cfg["respostas"] as Dictionary).get("afastar", {}), pp, {}, {})
		elif op >= float(pc.get("gosta", 0.45)) and p.age >= 13:
			m.met[Mind.PLAYER] = now
			p.say(line("gosta_jogador"), 3.0)
			if p.state == Person.ACT and String(p.goal.get("act", "")) != "dormir":
				p.yaw = atan2(pp.x - p.pos.x, pp.z - p.pos.z)


## O jogador fez algo a esta pessoa (ajudou, deu dinheiro, ameaçou): muda a opinião e fica na memória.
func note_player(p: Person, delta: float, text: String, tell := "") -> void:
	var m := mind(p)
	m.shift_opinion(Mind.PLAYER, delta)
	var now := Clock.minutes
	if m.remember(now, "jogador@%d@%d" % [p.id, int(now / 30.0)], text, clampf(absf(delta) + 0.2, 0.2, 1.0), signf(delta), Mind.PLAYER, p.pos, true):
		(m.mem[-1] as Dictionary)["conta"] = tell
		p.remember(now, text)
	var w := world_of(p)
	if w is RegionSim:
		(w as RegionSim).mark(p)


# ------------------------------------------------------------------ o dia a dia

func _roll_days(p: Person, m: Mind, backfill: bool) -> void:
	## Sorteio fixo por pessoa e por dia (a mesma pessoa tem sempre o mesmo dia): quem acabou de
	## aparecer já chega com o que aconteceu ontem e hoje.
	var today := Clock.day()
	var from := maxi(m.day_rolled + 1, today - 1)
	for d in range(from, today + 1):
		var r := RandomNumberGenerator.new()
		r.seed = hash(p.id * 7 + d * 131 + 17)
		for ev: Dictionary in cfg.get("eventos", []):
			if r.randf() >= float(ev.get("chance", 0.0)) or not _event_fits(p, ev.get("precisa", {})):
				continue
			var t := minf(d * 1440.0 + r.randf_range(420.0, 1200.0), Clock.minutes)
			var fresh := pow(0.5, (Clock.minutes - t) / 720.0)
			if m.remember(t, "dia@%s@%d" % [ev["id"], d], String(ev["texto"]), float(ev.get("peso", 0.3)), float(ev.get("valencia", 0.0))):
				for e in ev.get("emocoes", {}):
					m.feel(e, float(ev["emocoes"][e]) * fresh)
				if not backfill:
					if ev.has("dinheiro"):
						p.money = maxi(p.money + r.randi_range(int(ev["dinheiro"][0]), int(ev["dinheiro"][1])), 0)
					for nk in ev.get("necessidades", {}):
						if p.needs.has(nk):
							p.needs[nk] = clampf(float(p.needs[nk]) + float(ev["necessidades"][nk]), 0.0, 1.0)
					stats["eventos"] += 1
			break
	m.day_rolled = today


func _event_fits(p: Person, need: Dictionary) -> bool:
	if bool(need.get("adulto", false)) and p.age < 18:
		return false
	if p.age < int(need.get("idade_min", 0)):
		return false
	if bool(need.get("emprego", false)) and (p.job == "" or p.job == "estudante" or p.job == "aposentado"):
		return false
	if bool(need.get("estudante", false)) and p.job != "estudante":
		return false
	if bool(need.get("mora_com", false)) and world_of(p).household_of(p).size() < 2:
		return false
	return true


## O acontecimento do dia da pessoa (o mesmo sorteio de _roll_days, sem mexer em nada): a agenda
## usa o campo "plano" dele (gripe deixa de cama, boa notícia leva a comemorar...).
func day_event(p: Person, d: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 7 + d * 131 + 17)
	for ev: Dictionary in cfg.get("eventos", []):
		if r.randf() >= float(ev.get("chance", 0.0)) or not _event_fits(p, ev.get("precisa", {})):
			continue
		return ev
	return {}


# ------------------------------------------------------------------ agenda de quem mora no mapa gerado

## Acrescenta à agenda do dia (RegionSim._plan) o que vem do jeito da pessoa: missa de domingo,
## caminhada cedo de quem é disciplinado, sair à noite de quem é extrovertido, futebol de domingo.
## Só entra se couber num intervalo em que a pessoa estaria em casa. Sorteio fixo por pessoa e dia.
func extend_plan(p: Person, day: int, out: Array, reg: RegionSim) -> void:
	var ag: Dictionary = cfg.get("agenda", {})
	if ag.is_empty():
		return
	var wd := (day + 1) % 7
	var axes: Dictionary
	if p.has_meta("eixos"):
		axes = p.get_meta("eixos")
	else:
		axes = Mind.axes_for(p, cfg)
		p.set_meta("eixos", axes)
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 53 + day * 389 + 5)
	var home: Dictionary = out[0][1]
	if String(home.get("nome", "")) != "casa":       # começa o dia no plantão
		home = {"pos": p.get_meta("porta", p.pos), "nome": "casa", "dentro": true}
	for k in ag:
		var it: Dictionary = ag[k]
		var roll := r.randf()
		var jit := r.randf()
		if it.has("dia") and int(it["dia"]) != wd:
			continue
		if it.has("dias") and not SimWorld._has_day(it["dias"], wd):
			continue
		var ages: Array = it.get("idade", [7, 99])
		if p.age < int(ages[0]) or p.age > int(ages[1]):
			continue
		if it.has("sexo") and String(it["sexo"]) != p.sex:
			continue
		if it.has("eixo") and float(axes.get(it["eixo"], 0.5)) < float(it.get("minimo", 0.6)):
			continue
		var chance := float(it.get("chance", 0.6))
		if p.age >= 60 and it.has("chance_idoso"):
			chance = float(it["chance_idoso"])
		if roll > chance:
			continue
		var dur: Array = it.get("dura", [40, 60])
		var t0 := float(it["inicio"]) + jit * 20.0 - 10.0
		var t1 := t0 + lerpf(float(dur[0]), float(dur[1]), jit)
		# só se estaria em casa nesse intervalo e nada começa no meio
		var at_home := true
		for e: Array in out:
			if float(e[0]) > t0 - 25.0 and float(e[0]) < t1 + 25.0:
				at_home = false
		# o último lugar antes de t0 precisa ser a casa
		var cur: Dictionary = home
		var ct := -1.0
		for e: Array in out:
			if float(e[0]) <= t0 and float(e[0]) >= ct:
				ct = float(e[0])
				cur = e[1]
		if not at_home or String(cur.get("nome", "")) != "casa":
			continue
		var place: Dictionary = {}
		if it.has("area"):
			var a := reg._nearest_area(home["pos"], String(it["area"]), float(it.get("raio", 900.0)))
			if not a.is_empty():
				place = reg._spot(a, r, String(it.get("rotulo", "Passeando")))
		elif it.has("predio"):
			place = _building_place(reg, home["pos"], String(it["predio"]), int(it.get("raio_celulas", 1)), r, String(it.get("rotulo", "")))
		if place.is_empty():
			continue
		out.append([t0, place])
		out.append([t1, home])


func _building_place(reg: RegionSim, home: Vector3, kind: String, cells: int, r: RandomNumberGenerator, label: String) -> Dictionary:
	var c := CostaVerde.cell_of(home)
	var best: Array = []
	var bd := INF
	var all: Array = []
	for dz in range(-cells, cells + 1):
		for dx in range(-cells, cells + 1):
			for o: Array in reg._work_in(c + Vector2i(dx, dz)):
				if o[1] != kind:
					continue
				all.append(o)
				var door := reg._door_by_id(int(o[0]))
				var d := door.distance_to(home)
				if d < bd:
					bd = d
					best = o
	if best.is_empty():
		return {}
	# comércio: qualquer um por perto; igreja: a mais próxima
	var pick: Array = all[r.randi() % all.size()] if kind == "comercio" else best
	return {"pos": reg._door_by_id(int(pick[0])), "nome": label, "dentro": true, "rotulo": {"igreja": "Na igreja", "comércio": "Num bar da vizinhança"}.get(label, "")}


# ------------------------------------------------------------------ para o dossiê

## Linhas a mais da ficha da pessoa: [[título, texto], ...].
func dossier(p: Person) -> Array:
	var out: Array = []
	if game and game.get("consequences"):
		out.append_array(game.consequences.dossier(p))
	var m := mind(p)
	var now := Clock.minutes
	var e := m.dominant()
	if e != "":
		out.append(["Sente", String((cfg.get("emocoes", {}).get(e, {}) as Dictionary).get("nome", e)).capitalize()])
	var top := m.top_memory(now)
	if not top.is_empty():
		out.append(["Pensa em", String(top["texto"])])
	var op := m.opinion_of(Mind.PLAYER)
	if op <= -0.6:
		out.append(["De você", "Tem medo de você"])
	elif op <= -0.2:
		out.append(["De você", "Não confia em você"])
	elif op >= 0.45:
		out.append(["De você", "Gosta de você"])
	elif op >= 0.15:
		out.append(["De você", "Vai com a sua cara"])
	return out
