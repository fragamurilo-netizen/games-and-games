extends RefCounted
## Ações livres da chefia e a vida própria que elas criam: quem levou reage conforme o jeito de
## ser, a plateia ri, filma ou se irrita, o riso contagia, o rancor fica guardado e volta em forma
## de papel voando. Tudo aqui é regra; corpos, objetos e sons leem `visual`, `shots`, `marks` e o
## sinal `burst`. Conteúdo e números em data/zoeira.json.

signal burst(kind: String, at: Vector3, text: String)     # som, respingo e onomatopeia
signal performed(id: String, tally: Dictionary)           # {riu, irritou, dancou, acertou, revidou}

const BOSS := "_chefe"
const HIDDEN := ["banheiro", "chorar"]

var data: Dictionary = DB._read("zoeira.json", {})
var actions: Dictionary = {}
var chaos := 0.0
var combo := 0
var shots: Array[Dictionary] = []      # no ar: {id, what, from, to, start, flight, by, target, hit}
var marks: Array[Dictionary] = []      # no chão até o fim do dia: {id, what, at, yaw}
var stains: Dictionary = {}            # pessoa -> {kind, until}
var moods: Dictionary = {}             # pessoa -> {emo, until}: rosto que a última cena deixou
var war_until := -1.0
var _acts: Dictionary = {}             # pessoa -> gesto em curso
var _later: Array[Dictionary] = []     # reações com atraso: {at, call}
var _next: Dictionary = {}
var _count: Dictionary = {}
var _combo_until := -1.0
var _combo_ids: Array[String] = []
var _serial := 0
var _next_check := 0.0
var _next_mates := 0.0
var _next_dodge := 0.0
var _next_war := 0.0
var _war := [0, 0]
var _rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("zoeira|" + str(s.rng.seed) + "|" + str(s.company.id))
	for a: Dictionary in data.acoes:
		actions[a.id] = a


func new_day() -> void:
	shots.clear()
	marks.clear()
	stains.clear()
	moods.clear()
	_acts.clear()
	_later.clear()
	_next.clear()
	_count.clear()
	chaos = 0.0
	combo = 0
	war_until = -1.0
	_next_check = sim.abs_min + 8.0
	_next_mates = sim.abs_min + 40.0
	for e: Employee in sim.staff:
		var z: Dictionary = e.mente.get("zoeira", {})
		if not z.is_empty():
			z.rancor = maxf(0.0, float(z.rancor) + float(data.rancor.por_dia))
			z.hoje = 0


# ------------------------------------------------------------------ leitura

## Minutos do jogo que dura um trecho em segundos de animação.
func _min(seconds: float) -> float:
	return seconds / float(data.segundos_por_minuto)


func grudge(e: Employee) -> float:
	return float(e.mente.get("zoeira", {}).get("rancor", 0.0))


func _memo(e: Employee) -> Dictionary:
	if not e.mente.has("zoeira"):
		e.mente.zoeira = {"rancor": 0.0, "hoje": 0, "total": 0}
	return e.mente.zoeira


func level() -> int:
	var n := 0
	for i in data.caos.niveis.size():
		if chaos >= float(data.caos.niveis[i][0]):
			n = i
	return n


func level_name() -> String:
	return "Guerra de papel" if at_war() else str(data.caos.niveis[level()][1])


func at_war() -> bool:
	return war_until > sim.abs_min


## Bagunça tira o foco: multiplica os pontos do trabalho (1 = sem perda).
func focus() -> float:
	return 1.0 - maxf(0.0, chaos - 20.0) * float(data.caos.foco)


func visual(id: String) -> Dictionary:
	var a: Dictionary = _acts.get(id, {})
	if a.is_empty() or sim.abs_min < a.start:
		return {}
	var time: float = (sim.abs_min - a.start) * float(data.segundos_por_minuto)
	if time >= a.dur:
		return {}
	var at: Vector3 = a.at
	if a.who != "":
		at = position(a.who)
	return {"kind": a.kind, "time": time, "dur": a.dur, "style": a.style, "at": at, "holding": a.get("holding", ""), "from": a.start}


## Emoção que a cena deixou no rosto da pessoa por alguns minutos (briga, fofoca, vergonha).
func mood(id: String, emotion: String, minutes: float) -> void:
	moods[id] = {"emo": emotion, "until": sim.abs_min + minutes}


func mood_of(id: String) -> String:
	var m: Dictionary = moods.get(id, {})
	return m.emo if not m.is_empty() and m.until > sim.abs_min else ""


func position(id: String) -> Vector3:
	if id == BOSS:
		return sim.boss.pos
	var e: Employee = sim.by_id.get(id)
	return e.pos if e != null else Vector3.INF


func stain(id: String) -> String:
	var s: Dictionary = stains.get(id, {})
	return s.kind if not s.is_empty() and s.until > sim.abs_min else ""


func _seated(e: Employee) -> bool:
	return not e.moving and str(e.slot.get("pose", e.pose)) in ["sentado", "sentado_mesa", "sentado_alto", "sentado_reuniao", "comer", "relaxar"]


## Quem pode levar ou reagir: presente, fora do banheiro e sem outra cena em curso.
func reachable(e: Employee) -> bool:
	if e == null or e.status != "presente" or e.ocupado_chefe or e.mente.has("casualty") or e.sai_cedo:
		return false
	for id: String in HIDDEN:
		if e.doing(id):
			return false
	var room := sim.layout.room_at(e.pos)
	return room != "" and not OfficePerception._private_room(sim.layout, room)


func _clear(a: Vector3, b: Vector3) -> bool:
	return sim.layout.room_at(a) == sim.layout.room_at(b) or OfficePerception._barriers(sim.layout, a, b) == Vector2i.ZERO


## Alvo quando o jogador não escolheu ninguém: o mais perto, com preferência para a frente.
func nearest(max_dist: float) -> String:
	var best := ""
	var score := INF
	var forward := Vector3(sin(sim.boss.yaw), 0, cos(sim.boss.yaw))
	for e: Employee in sim.staff:
		if not reachable(e):
			continue
		var d := e.pos - (sim.boss.pos as Vector3)
		if d.length() > max_dist or not _clear(sim.boss.pos, e.pos):
			continue
		var s := d.length() * (1.0 if d.is_zero_approx() or forward.dot(d.normalized()) > 0.1 else 1.7)
		if s < score:
			score = s
			best = e.id
	return best


## "" se dá para fazer agora; senão o motivo.
func reason(id: String) -> String:
	var a: Dictionary = actions.get(id, {})
	var say: Dictionary = data.avisos
	if a.is_empty() or sim.day_over or sim.boss.get("offsite", false) or not sim.pending_event.is_empty() or sim.improv.released:
		return say.fechado
	if sim.response.serving():
		return say.policia
	if not sim.improv.active.is_empty() or not sim.confrontation.active.is_empty() or not sim.visit.guest.is_empty() or sim.boss.talking \
			or sim.boss.task.get("acao", "free") != "free" or sim.boss.task.has("service"):
		return say.ocupado
	if OfficePerception._private_room(sim.layout, sim.layout.room_at(sim.boss.pos)):
		return say.sozinho
	if sim.money < float(a.get("custo", 0)):
		return say.caixa
	if float(_next.get(id, -1.0)) > sim.abs_min:
		return "Respire um pouco antes de repetir."
	return ""


# ------------------------------------------------------------------ a chefia faz

## Começa uma ação livre. Contato com alguém longe faz a chefia andar até lá. "" se aceitou.
func perform(id: String, target := "") -> String:
	var why := reason(id)
	if why != "":
		return why
	var a: Dictionary = actions[id]
	if a.has("confronto"):
		return data.avisos.ocupado     # o jogo encaminha para o confronto, que tem regras próprias
	var e: Employee = sim.by_id.get(target)
	if target != "" and not reachable(e):
		return "Essa pessoa não está disponível."
	if a.alvo == "nao":
		e = null
	elif e == null:
		e = sim.by_id.get(nearest(7.5 if a.has("objeto") else 3.0))
		if e == null and a.alvo == "sim":
			return data.avisos.sem_alvo
	if e != null and a.grupo == "contato" and not _touch(e):
		sim.boss.task = {"acao": "free", "free": id, "alvo": e.id, "limit": sim.abs_min + 30.0}
		sim._boss_route(sim._spot_near(e))
		return ""
	if a.has("objeto") and e != null and not _clear(sim.boss.pos, e.pos):
		return data.avisos.longe
	_do(a, e)
	return ""


func _touch(e: Employee) -> bool:
	return not sim.boss.sentado and (sim.boss.pos as Vector3).distance_to(e.pos) <= float(data.alcance_contato) and _clear(sim.boss.pos, e.pos)


## A chefia chegou perto de quem procurava.
func arrive(task: Dictionary) -> void:
	sim.boss.task = {}
	sim.boss.moving = false
	sim.boss.pose = "em_pe"
	var e: Employee = sim.by_id.get(task.alvo)
	if not reachable(e) or reason(task.free) != "" or (sim.boss.pos as Vector3).distance_to(e.pos) > 2.1:
		sim._feed("A pessoa saiu de perto antes de você chegar.")
		return
	_do(actions[task.free], e)


func _gesture(who: String, kind: String, dur: float, style := 0, target := "", at := Vector3.INF, delay := 0.0, holding := "") -> void:
	_acts[who] = {"kind": kind, "start": sim.abs_min + _min(delay), "dur": dur, "style": style, "who": target, "at": at, "holding": holding}


func _face(e: Employee) -> void:
	var d: Vector3 = e.pos - sim.boss.pos
	if not d.is_zero_approx() and not sim.boss.sentado:
		sim.boss.yaw = atan2(d.x, d.z)


func _do(a: Dictionary, e: Employee) -> void:
	var id: String = a.id
	_next[id] = sim.abs_min + _min(float(a.dur)) * 0.7 + float(a.espera)
	_count[id] = int(_count.get(id, 0)) + 1
	var cost := float(a.get("custo", 0))
	if cost > 0.0:
		sim.money -= cost
		sim.report.custos += cost
	if e != null:
		_face(e)
	if sim.boss.sentado and a.grupo in ["corpo", "pesado"] and a.gesto != "jump":
		# Levanta ao lado da cadeira.
		var stand := sim.layout.slot_of_owner("mesa_chefe", "chefe")
		if not stand.is_empty() and (sim.boss.pos as Vector3).distance_to(stand.pos) < 0.5:
			sim.boss.pos = stand.approach
		sim.boss.sentado = false
		sim.boss.pose = "em_pe"
	if a.gesto in ["dance", "pee", "scare", "stagger"] and sim.boss.moving:
		sim.boss.moving = false
		sim.boss.task = {}
		sim.boss.pose = "em_pe"
	var target := e.id if e != null else ""
	var ahead: Vector3 = sim.boss.pos + Vector3(sin(sim.boss.yaw), 0, cos(sim.boss.yaw)) * 4.0
	_gesture(BOSS, a.gesto, float(a.dur), _rng.randi() % int(a.estilos), target, Vector3.INF, 0.0, a.get("objeto", ""))
	var line: String = a.falas[_rng.randi() % a.falas.size()]
	if line != "":
		sim._boss_say(line)
	burst.emit(a.som, sim.boss.pos, "")
	if a.gesto == "dance":
		_gather()
	_push_combo(id)
	_raise(float(a.caos))
	if a.has("objeto"):
		_launch(BOSS, a.objeto, target, ahead, float(a.impacto), a)
	else:
		_at(float(a.impacto), _strike.bind(id, target, {}))


## Agenda `call` para daqui a alguns segundos de animação.
func _at(seconds: float, call: Callable) -> void:
	_later.append({"at": sim.abs_min + _min(seconds), "call": call})


# ------------------------------------------------------------------ objetos no ar

func _launch(by: String, what: String, target: String, at: Vector3, delay: float, a := {}) -> void:
	_at(delay, _release_shot.bind(by, what, target, at, a))


func _release_shot(by: String, what: String, target: String, at: Vector3, a: Dictionary) -> void:
	var spec: Dictionary = data.objetos[what]
	var from := position(by) + Vector3.UP * 1.62
	var goal := position(target) if target != "" else at
	if not goal.is_finite():
		return
	var dist := Vector2(goal.x - from.x, goal.z - from.z).length()
	var chance := float(spec.acerto) - maxf(0.0, dist - 3.0) * 0.045
	var victim: Employee = sim.by_id.get(target)
	if victim != null and victim.moving:
		chance -= 0.16
	var hit := target != "" and _rng.randf() < chance
	if hit:
		goal.y = (1.18 if target != BOSS and _seated(victim) else 1.52) if what != "aviao" else 1.3
	else:
		# Erra por pouco, sem atravessar a parede.
		var side := Vector3(goal.z - from.z, 0, from.x - goal.x).normalized() * _rng.randf_range(0.45, 0.95) * (1 if _rng.randf() < 0.5 else -1)
		var wide := goal + side
		goal = wide if _clear(position(by), wide) and sim.layout.room_at(wide) != "" else goal
		goal.y = 0.05
	_serial += 1
	var flight := maxf(0.22, dist / float(spec.vel))
	var shot := {"id": _serial, "what": what, "from": from, "to": goal, "start": sim.abs_min, "flight": flight, "arc": float(spec.arco) * minf(1.0, dist / 4.0), "by": by, "target": target, "hit": hit}
	shots.append(shot)
	_at(flight, _land.bind(shot, a))


func _land(shot: Dictionary, a: Dictionary) -> void:
	shots.erase(shot)
	var spec: Dictionary = data.objetos[shot.what]
	var at: Vector3 = shot.to
	burst.emit(spec.impacto, at, _pop(spec.impacto) if shot.hit else "")
	if spec.fica:
		# Cai a um passo do alvo; café e torta deixam a mancha.
		var drop := at + (Vector3(_rng.randf_range(-0.35, 0.35), 0, _rng.randf_range(-0.35, 0.35)) if shot.hit else Vector3.ZERO)
		drop.y = 0.0
		mark(shot.what, drop)
	var id: String = shot.target
	if not shot.hit:
		id = _bystander(at, shot.by, shot.target)
		if id == "":
			if shot.by == BOSS and not a.is_empty():
				_strike(a.id, shot.target, {"miss": true})
			elif shot.target != "" and shot.target != BOSS:
				_react(sim.by_id[shot.target], "duck", shot.by)
			return
	if at_war():
		_war[1] += 1
	if spec.has("mancha"):
		stains[id] = {"kind": spec.mancha, "until": sim.abs_min + 24.0}
	if id == BOSS:
		_boss_hit(shot)
	elif shot.by == BOSS and not a.is_empty():
		_strike(a.id, id, {"wrong": id != shot.target})
	else:
		_mate_hit(shot, id)


## O arremesso que errou pode pegar em quem estava do lado.
func _bystander(at: Vector3, by: String, except: String) -> String:
	for e: Employee in sim.staff:
		if e.id != by and e.id != except and reachable(e) and Vector2(e.pos.x - at.x, e.pos.z - at.z).length() < 0.62:
			return e.id
	return ""


func mark(what: String, at: Vector3) -> void:
	if marks.size() >= 90:
		marks.pop_front()
	_serial += 1
	marks.append({"id": _serial, "what": what, "at": at, "yaw": _rng.randf() * TAU})


func clean(id: int) -> void:
	marks = marks.filter(func(m: Dictionary) -> bool: return m.id != id)


static func _pop(kind: String) -> String:
	return {"papel": "POC!", "creme": "SPLAFT!", "cafe": "SPLASH!", "metal": "CLANG!", "baque": "TUM!"}.get(kind, "")


# ------------------------------------------------------------------ reações

func _strike(id: String, target: String, info: Dictionary) -> void:
	## O instante em que a ação acontece: alvo, plateia, caos, memória e placar.
	var a: Dictionary = actions[id]
	var tally := {"id": id, "riu": 0, "irritou": 0, "dancou": 0, "acertou": 0, "alvo": target, "errou": info.get("miss", false)}
	var e: Employee = sim.by_id.get(target)
	if e != null and reachable(e):
		if info.get("miss", false):
			_react(e, "duck", BOSS)
			_score_tier(e, "media", a, 0.3)
		elif a.has("faixas"):
			if a.grupo == "contato" and not _touch(e):
				sim._feed("%s desviou no último instante." % e.apelido, "info", e.id)
				_react(e, "duck", BOSS)
				tally.errou = true
			else:
				tally.acertou = 1
				_count_reaction(tally, _hit_target(a, e))
	if a.has("som") and a.som in ["tapa", "baque", "palma"] and tally.acertou:
		burst.emit(a.som, (sim.boss.pos as Vector3).lerp(e.pos, 0.6) + Vector3.UP * 1.4, {"tapa": "PLAFT!", "baque": "TUM!", "palma": "CLAP!"}[a.som])
	elif a.som == "grito":
		burst.emit("onda", sim.boss.pos + Vector3.UP * 1.6, "")
	elif a.som == "pum":
		burst.emit("nuvem", sim.boss.pos + Vector3.UP * 0.9, "PRRRT!")
	if a.has("marca"):
		mark(a.marca, sim.boss.pos + Vector3(sin(sim.boss.yaw), 0, cos(sim.boss.yaw)) * 0.75)
	if a.get("alivia", false):
		Campanha.apply_effects({"bexiga": -0.8})
	_crowd(a, target, tally)
	performed.emit(id, tally)


func _tier(e: Employee, a: Dictionary, as_target: bool) -> String:
	var score := sim.formula(data.nota, {"base": float(a.base) * (1.0 if as_target or a.base > 0 else 0.62), "social": e.t("sociabilidade"),
		"simpatia": e.v("simpatia"), "humor": e.v("humor"), "estresse": e.v("estresse"), "disciplina": e.t("disciplina"),
		"orgulho": e.t("orgulho"), "alvo": 1.0 if as_target else 0.0, "rancor": grudge(e) / 100.0,
		"repetida": minf(4.0, float(_memo(e).hoje) if as_target else maxf(0.0, float(_count.get(a.id, 0)) - 1.0) * 0.6), "clima": chaos / 100.0}) + _rng.randf_range(-0.10, 0.10)
	return "boa" if score >= float(data.cortes.boa) else ("media" if score >= float(data.cortes.media) else "ruim")


func _pick(list: Array) -> String:
	return "" if list.is_empty() else str(list[_rng.randi() % list.size()])


func _score_tier(e: Employee, tier: String, a: Dictionary, share: float) -> void:
	for k: String in data.efeitos[tier]:
		e.add(k, float(data.efeitos[tier][k]) * share)


func _hit_target(a: Dictionary, e: Employee) -> String:
	var tier := _tier(e, a, true)
	var memo := _memo(e)
	memo.hoje = int(memo.hoje) + 1
	memo.total = int(memo.total) + 1
	_score_tier(e, tier, a, 1.0)
	var harm := float(a.get("agressao", 0.0))
	var delta := float(data.rancor[tier])
	if harm > 0.0:
		for k: String in data.efeitos.agressao:
			e.add(k, float(data.efeitos.agressao[k]) * harm)
		delta += float(data.rancor.agressao) * harm * (0.25 if tier == "boa" else 1.0)
		memo.agressoes = int(memo.get("agressoes", 0)) + 1
	if a.id == "tapinha":
		e.add("estresse", -5)
		delta -= 14.0
	memo.rancor = clampf(float(memo.rancor) + delta, 0.0, 100.0)
	e.registrar("zoeira_" + str(a.id), sim.abs_min)
	if tier != "media" or harm > 0.0:
		e.lembrar(sim.day, "%s: %s." % [a.nome, {"boa": "riu com a chefia", "media": "não gostou muito", "ruim": "ficou com raiva da chefia"}[tier]])
	var reaction := _pick(a.faixas[tier])
	_react(e, reaction, BOSS)
	if reaction == "annoyed" and a.id == "toca_aqui":
		sim._feed(e.apelido + ": " + str(data.no_vacuo), "info", e.id)
	var then := str(a.get("depois", {}).get(tier, ""))
	if then == "revide":
		var brave := e.t("temperamento") * 0.6 + e.t("orgulho") * 0.25 + e.t("sociabilidade") * 0.25 - e.v("medo") * 0.45
		if tier == "boa" or _rng.randf() < 0.25 + brave:
			_at(1.55, _strike_back.bind(e.id, a.grupo == "contato"))
		else:
			_at(1.6, _late_react.bind(e.id, "annoyed" if tier == "ruim" else "facepalm"))
	elif then != "":
		_at(1.5, _late_react.bind(e.id, then))
	_maybe_complain(e, memo)
	return "laugh" if tier == "boa" else ("annoyed" if tier == "ruim" else reaction)


func _maybe_complain(e: Employee, memo: Dictionary) -> void:
	if int(memo.get("agressoes", 0)) >= int(data.queixa.agressoes) and float(memo.rancor) >= float(data.queixa.rancor) and int(memo.get("queixa", -9)) != sim.day:
		if _rng.randf() < float(data.queixa.chance) + e.t("etica") * 0.3:
			memo.queixa = sim.day
			memo.agressoes = 0
			sim._complaint(e, false)


func _late_react(id: String, reaction: String) -> void:
	var e: Employee = sim.by_id.get(id)
	if reachable(e):
		_react(e, reaction, BOSS)


## O gesto, a fala e o som de uma reação. Quem está com outra pessoa só faz o gesto.
func _react(e: Employee, reaction: String, toward: String, delay := 0.0) -> void:
	if reaction == "" or not reachable(e):
		return
	var spec: Dictionary = data.reacoes[reaction]
	_gesture(e.id, reaction, float(spec.dur) * _rng.randf_range(0.9, 1.15), _rng.randi() % (4 if reaction == "dance" else 2), toward, Vector3.INF, delay)
	if not e.talking or reaction in ["flinch", "startle", "stagger"]:
		if delay <= 0.0 or _rng.randf() < 0.55:
			sim._say(e, _pick(spec.falas))
	if spec.has("som") and (delay <= 0.0 or _rng.randf() < 0.35):
		_at(delay, func() -> void: burst.emit(spec.som, e.pos + Vector3.UP * 1.5, ""))


static func _count_reaction(tally: Dictionary, reaction: String) -> void:
	if reaction in ["laugh", "clap", "jump", "highfive"]:
		tally.riu += 1
	elif reaction == "dance":
		tally.riu += 1
		tally.dancou += 1
	elif reaction in ["annoyed", "cry"]:
		tally.irritou += 1


func _crowd(a: Dictionary, target: String, tally: Dictionary) -> void:
	var senses := sim.perception.gather(sim.layout, sim.staff, sim.boss.pos, target)
	var reach := float(a.get("raio", data.alcance_visto))
	var joined := 0
	for id: String in senses:
		var e: Employee = sim.by_id[id]
		var d := e.pos.distance_to(sim.boss.pos)
		if not reachable(e) or d > reach or (senses[id] == "heard" and not a.get("ouvido", false)):
			continue
		if visual(id).get("kind", "") in ["throw", "stagger", "flinch"]:
			continue
		var tier := _tier(e, a, false)
		var reaction := _pick(a.plateia[tier])
		if reaction == "dance" and (e.moving or joined >= 9):
			reaction = "clap"
		_score_tier(e, tier, a, float(data.efeitos.plateia) * (1.0 if senses[id] == "seen" else 0.5))
		_count_reaction(tally, "annoyed" if tier == "ruim" and reaction != "" else reaction)
		if reaction == "dance":
			joined += 1
		_react(e, reaction, BOSS, 0.15 + d * 0.11 + _rng.randf() * 0.35)
	if not senses.is_empty():
		sim.perception.record(senses, sim.boss.pos, sim.abs_min, a.base < -0.3)
	sim.estilo = clampf(sim.estilo + (tally.riu - tally.irritou * 1.5) * 0.18, -100.0, 100.0)


## Riso pega em quem está ao lado. Só uma geração por vez, para não virar eco sem fim.
func _spread() -> void:
	for id: String in _acts.keys():
		var now := visual(id)
		if id == BOSS or now.get("kind", "") != "laugh" or _acts[id].get("spread", false) or now.time < 0.8:
			continue
		_acts[id].spread = true
		var source: Employee = sim.by_id[id]
		for e: Employee in sim.staff:
			if e == source or not reachable(e) or not visual(e.id).is_empty() or e.pos.distance_to(source.pos) > float(data.contagio.raio) or not _clear(e.pos, source.pos):
				continue
			if _rng.randf() < float(data.contagio.chance) * (0.4 + e.t("sociabilidade")) * (0.5 + e.v("humor")):
				_gesture(e.id, "laugh", 2.2, 0, source.id, Vector3.INF, 0.2)
				_acts[e.id].spread = true
				e.add("humor", 1.5)
				e.add_rel(id, "amizade", 0.4)


# ------------------------------------------------------------------ revide e vida própria

func _strike_back(id: String, contact: bool) -> void:
	var e: Employee = sim.by_id.get(id)
	if not reachable(e) or sim.boss.get("offsite", false):
		return
	var memo := _memo(e)
	var rage := float(memo.rancor) / 100.0
	sim._say(e, _pick(data.revide.falas))
	memo.rancor = maxf(0.0, float(memo.rancor) + float(data.rancor.por_revide) * 0.6)
	e.add("satisfacao", 2)
	if contact and e.pos.distance_to(sim.boss.pos) < 1.7 and not _seated(e):
		_gesture(e.id, "shove", 1.3, 0, BOSS)
		if not e.moving:
			var d: Vector3 = sim.boss.pos - e.pos
			e.yaw = atan2(d.x, d.z)
		_at(0.42, _boss_shoved.bind(e.id))
		return
	_throw_at(e, BOSS, data.revide.arma.com_raiva if rage > float(data.revide.arma.limite_raiva) else data.revide.arma.padrao)


func _boss_shoved(id: String) -> void:
	var e: Employee = sim.by_id[id]
	burst.emit("baque", (sim.boss.pos as Vector3) + Vector3.UP * 1.3, "TUM!")
	_gesture(BOSS, "stagger", 1.5, 0, id)
	sim._feed("%s empurrou você de volta." % e.apelido, "social", id)
	performed.emit("revide", {"id": "revide", "revidou": 1, "alvo": id})


func _throw_at(e: Employee, target: String, what: String) -> void:
	_gesture(e.id, "throw", 1.1, 0, target, Vector3.INF, 0.0, what)
	_launch(e.id, what, target, position(target), 0.42)


func _boss_hit(shot: Dictionary) -> void:
	var e: Employee = sim.by_id.get(shot.by)
	if visual(BOSS).get("kind", "") not in ["throw", "dance", "pee"]:
		_gesture(BOSS, "flinch", 1.7, 0, shot.by)
	if e == null:
		return
	e.add("humor", 4)
	e.add("medo", -3)
	if not at_war():
		sim._feed("%s acertou %s em você!" % [e.apelido, data.objetos[shot.what].nome], "social", e.id)
	_at(0.5, _late_react.bind(e.id, "laugh"))
	performed.emit("revide", {"id": "revide", "revidou": 1, "alvo": e.id})


func _mate_hit(shot: Dictionary, id: String) -> void:
	var e: Employee = sim.by_id.get(id)
	var by: Employee = sim.by_id.get(shot.by)
	if not reachable(e) or by == null:
		return
	_react(e, "flinch", shot.by)
	var friend := float(e.rel(by.id).get("amizade", 0.0))
	var good := friend > -10.0 and e.v("humor") + e.t("sociabilidade") > 0.75
	e.add("humor", 3 if good else -3)
	e.add_rel(by.id, "amizade", 1.5 if good else -2.0)
	if not at_war() and shot.get("reply", 0) == 0 and good and _rng.randf() < 0.6:
		_at(1.7, func() -> void:
			if reachable(e) and reachable(by):
				sim._say(e, _pick(data.colegas.respostas))
				_throw_at(e, by.id, "papel"))
	elif not good:
		_at(1.5, _late_react.bind(id, "annoyed"))


## Quem está guardando raiva aproveita quando a chefia dá sopa; colegas de bem brincam entre si.
func _initiative() -> void:
	if sim.boss.get("offsite", false) or sim.response.serving() or not sim.confrontation.active.is_empty():
		return
	for e: Employee in sim.staff:
		if grudge(e) < float(data.revide.rancor_minimo) or not reachable(e) or e.talking or not visual(e.id).is_empty():
			continue
		if e.pos.distance_to(sim.boss.pos) > 6.5 or not _clear(e.pos, sim.boss.pos):
			continue
		var chance := sim.formula(data.revide.chance, {"rancor": grudge(e) / 100.0, "temperamento": e.t("temperamento"), "medo": e.v("medo")})
		if _rng.randf() < chance:
			var memo := _memo(e)
			var angry := float(memo.rancor) / 100.0 > float(data.revide.arma.limite_raiva)
			memo.rancor = maxf(0.0, float(memo.rancor) + float(data.rancor.por_revide))
			sim._say(e, _pick(data.revide.falas_rancor))
			_throw_at(e, BOSS, data.revide.arma.com_raiva if angry else data.revide.arma.padrao)
			return


## Pode largar o que está fazendo agora, sem quebrar conversa, pedido ou pausa marcada.
func _idle(e: Employee) -> bool:
	return reachable(e) and not e.talking and not e.moving and not e.ocupado_chefe and visual(e.id).is_empty() \
		and e.act.get("id", "") in ["trabalhar", "celular", "cafe", "descansar", "enrolar"]


func _send(e: Employee, id: String, title: String, to: Vector3, minutes: float) -> void:
	sim._release(e)
	e.act = {"id": id, "nome": title, "onde": "chefe"}
	e.last_act = id
	e.act_left = minutes
	e.slot = {}
	sim._route(e, to)


## Lugar livre num anel em volta de um ponto.
func _ring_spot(center: Vector3, angle: float, radius: float) -> Vector3:
	for k in 8:
		var c := center + Vector3(sin(angle + k * 0.4), 0, cos(angle + k * 0.4)) * radius
		var cell := sim.layout.to_cell(c)
		if sim.layout.nav.is_in_boundsv(cell) and not sim.layout.nav.is_point_solid(cell) and _clear(c, center):
			return c
	return Vector3.INF


## A chefia dança e os mais animados saem da mesa para formar a roda.
func _gather() -> void:
	var here: Vector3 = sim.boss.pos
	var coming := 0
	for e: Employee in sim.staff:
		if e.doing("roda"):
			coming += 1
	for e: Employee in sim.staff:
		if coming >= int(data.roda.vagas):
			return
		var d := e.pos.distance_to(here)
		if not _idle(e) or d < 1.6 or d > float(data.roda.alcance) or grudge(e) > 25.0:
			continue
		if _rng.randf() > sim.formula(data.roda.chance, {"sociabilidade": e.t("sociabilidade"), "disciplina": e.t("disciplina"), "humor": e.v("humor"), "estresse": e.v("estresse")}):
			continue
		var to := _ring_spot(here, TAU * coming / float(data.roda.vagas) + 0.4, 1.7)
		if to == Vector3.INF:
			continue
		coming += 1
		sim._say(e, _pick(data.roda.falas))
		_send(e, "roda", "na roda com a chefia", to, float(data.roda.minutos))


## Quem já chegou na roda vira para o centro e dança ou bate palma.
func _floor_party() -> void:
	for e: Employee in sim.staff:
		if not e.doing("roda") or e.moving or not visual(e.id).is_empty():
			continue
		var to: Vector3 = sim.boss.pos - e.pos
		e.yaw = atan2(to.x, to.z)
		var dancing: bool = visual(BOSS).get("kind", "") == "dance" or _rng.randf() < 0.5
		_gesture(e.id, "dance" if dancing else "clap", 3.4, _rng.randi() % 4, BOSS)
		e.add("humor", 0.8)
		e.add("estresse", -0.8)


## Rancor alto ou muito medo: a pessoa arruma uma desculpa e sai de perto.
func _dodge() -> void:
	for e: Employee in sim.staff:
		if not _idle(e) or e.pos.distance_to(sim.boss.pos) > float(data.fuga.distancia):
			continue
		if grudge(e) < float(data.fuga.rancor) and e.v("medo") < float(data.fuga.medo):
			continue
		if _rng.randf() > 0.45 or not _clear(e.pos, sim.boss.pos):
			continue
		var away: Vector3 = e.pos - sim.boss.pos
		var to := _ring_spot(e.pos, atan2(away.x, away.z), 3.4)
		if to == Vector3.INF or to.distance_to(sim.boss.pos) < 3.0:
			continue
		sim._say(e, _pick(data.fuga.falas))
		_send(e, "fugir", "longe da chefia", to, float(data.fuga.minutos))
		return


func _mates() -> void:
	if _rng.randf() > float(data.colegas.chance) * (0.6 + chaos / 60.0):
		return
	var pool: Array[Employee] = []
	for e: Employee in sim.staff:
		if reachable(e) and not e.moving and not e.talking and visual(e.id).is_empty() and e.t("sociabilidade") + (1.0 - e.t("disciplina")) > 1.05 and e.v("humor") > 0.5 and e.v("estresse") < 0.6:
			pool.append(e)
	if pool.is_empty():
		return
	var by: Employee = pool[_rng.randi() % pool.size()]
	for e: Employee in sim.staff:
		var d := e.pos.distance_to(by.pos)
		if e != by and reachable(e) and not e.talking and d > 1.2 and d < 6.0 and float(by.rel(e.id).get("amizade", 0.0)) > 5.0 and _clear(e.pos, by.pos):
			sim._say(by, str(_pick(data.colegas.falas)).format({"nome": e.apelido}))
			_throw_at(by, e.id, "papel")
			_raise(1.0)
			return


# ------------------------------------------------------------------ caos, combo e guerra

func _raise(amount: float) -> void:
	if at_war():
		return
	chaos = clampf(chaos + amount * (1.0 + 0.12 * maxi(0, combo - 1)), 0.0, float(data.caos.maximo))
	if chaos >= float(data.caos.maximo):
		_start_war()


## Ações diferentes em sequência dão combo. Repetir a mesma mantém o combo, sem aumentar.
func _push_combo(id: String) -> void:
	if sim.abs_min > _combo_until:
		combo = 0
		_combo_ids.clear()
	if not id in _combo_ids:
		_combo_ids.append(id)
		combo = mini(int(data.combo.maximo), combo + 1)
	_combo_until = sim.abs_min + float(data.combo.janela)
	if combo >= 2:
		for e: Employee in sim.staff:
			if reachable(e) and e.pos.distance_to(sim.boss.pos) < 7.0:
				e.add("humor", float(data.combo.moral) * combo)


func _start_war() -> void:
	war_until = sim.abs_min + float(data.caos.guerra.minutos)
	_next_war = sim.abs_min
	_war = [0, 0]
	sim._feed(data.caos.guerra.aviso, "social")
	burst.emit("sirene", sim.boss.pos + Vector3.UP * 2.2, "GUERRA!")
	performed.emit("guerra", {"id": "guerra"})


func _battle() -> void:
	if sim.abs_min >= war_until:
		war_until = -1.0
		chaos = float(data.caos.guerra.sobra)
		for e: Employee in sim.staff:
			if reachable(e):
				e.add("humor", 7)
				e.add("estresse", -9)
				e.add("energia", -6)
				e.lembrar(sim.day, "Participou da guerra de papel.")
				if e.mente.has("zoeira"):
					e.mente.zoeira.rancor = float(e.mente.zoeira.rancor) * 0.6
		sim._feed(str(data.caos.guerra.fim).format({"n": _war[0], "m": _war[1]}), "bom")
		return
	if sim.abs_min < _next_war:
		return
	_next_war = sim.abs_min + float(data.caos.guerra.intervalo)
	var crowd: Array[Employee] = []
	for e: Employee in sim.staff:
		if reachable(e) and visual(e.id).get("kind", "") != "throw":
			crowd.append(e)
	if crowd.is_empty():
		return
	var by: Employee = crowd[_rng.randi() % crowd.size()]
	var pool: Array[String] = []
	if not sim.boss.get("offsite", false) and by.pos.distance_to(sim.boss.pos) < 8.0 and _clear(by.pos, sim.boss.pos):
		pool.append(BOSS)
	for e: Employee in crowd:
		if e != by and e.pos.distance_to(by.pos) < 7.5 and _clear(e.pos, by.pos):
			pool.append(e.id)
	if pool.is_empty():
		return
	_war[0] += 1
	_throw_at(by, pool[_rng.randi() % pool.size()], "papel")


func tick(dm: float) -> void:
	chaos = maxf(0.0, chaos - dm * float(data.caos.cai_por_minuto)) if not at_war() else chaos
	if sim.abs_min > _combo_until and combo > 0:
		combo = 0
		_combo_ids.clear()
	if not _later.is_empty():
		var due := _later.filter(func(x: Dictionary) -> bool: return x.at <= sim.abs_min)
		if not due.is_empty():
			_later = _later.filter(func(x: Dictionary) -> bool: return x.at > sim.abs_min)
			for x: Dictionary in due:
				x.call.call()
	for id: String in _acts.keys():
		var a: Dictionary = _acts[id]
		if sim.abs_min > a.start + _min(a.dur):
			_acts.erase(id)
	_spread()
	if war_until > 0.0:
		_battle()
		return
	if sim.abs_min >= _next_check:
		_next_check = sim.abs_min + float(data.revide.cada)
		_initiative()
	_floor_party()
	if sim.abs_min >= _next_dodge:
		_next_dodge = sim.abs_min + float(data.fuga.cada)
		_dodge()
	if sim.abs_min >= _next_mates:
		_next_mates = sim.abs_min + float(data.colegas.cada)
		_mates()


## Resumo para a ficha da pessoa. "" se não há nada marcante.
func mood_note(e: Employee) -> String:
	var g := grudge(e)
	if g >= 65.0:
		return "Está planejando a vingança."
	if g >= float(data.revide.rancor_minimo):
		return "Guarda mágoa das suas brincadeiras."
	if int(e.mente.get("zoeira", {}).get("total", 0)) >= 3 and g < 8.0:
		return "Entra na brincadeira."
	return ""
