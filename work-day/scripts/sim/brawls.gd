class_name Brawls
extends RefCounted
## Conflito entre colegas, do cutucão ao soco. Uma cena por vez no andar: alguém vai tirar
## satisfação, o bate-boca esquenta ou esfria conforme o gênio de cada um, pode virar empurrão e
## briga, a turma do deixa-disso segura e sobra mágoa, machucado e assunto. A chefia pode entrar no
## meio, apostar ou levar um soco. Aqui só há regras: corpos e sons leem `sim.free`.
## Falas, motivos e números em data/ia/brigas.json.

signal changed                    # a cena começou, mudou de fase ou acabou
signal finished(row: Dictionary)

const ACT := "briga"
const BOSS := "_chefe"
const HURT := ["olho_roxo", "labio", "nariz"]
const BUSY := ["banheiro", "chorar", "visitar_rh", "agency_phase", "almocar", "almocar_fora", "fumar", "abordar_chefe", "office_visit"]

var data: Dictionary = DB._read("ia/brigas.json", {})
var fight: Dictionary = {}
var history: Array[Dictionary] = []
var _held := {}                   # pessoa -> papel na cena
var _today := 0
var _next := 0.0
var _card := {}                   # decisão da chefia esperando a hora
var _boiling := {}                # {id, until}: quem saiu da conversa querendo briga com a chefia
var _rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("briga|%s|%s" % [s.rng.seed, s.company.id])


func new_day() -> void:
	fight = {}
	_held.clear()
	_card = {}
	_boiling = {}
	_today = 0
	_next = sim.abs_min + 60.0 + _rng.randf() * 50.0
	for e: Employee in sim.staff:
		var bad: Dictionary = e.mente.get("atrito", {})
		if not bad.is_empty() and sim.day - int(bad.dia) > 6:
			e.mente.erase("atrito")
		if sim.day >= int(e.mente.get("ferido", {}).get("ate", 0)):
			e.mente.erase("ferido")


# ------------------------------------------------------------------ quem pode e por quê

func can(e: Employee) -> bool:
	if e == null or not sim.free.reachable(e) or e.talking or e.partner != null or sim.visit.guest == e.id:
		return false
	for key: String in ["waiting_for", "listener", "abordagem", "casualty"]:
		if e.mente.has(key):
			return false
	return e.idade >= 22 and not e.act.get("id", "") in BUSY and not sim.errands.busy(e) and not _held.has(e.id)


func grudge(e: Employee, o: Employee) -> float:
	var bad: Dictionary = e.mente.get("atrito", {})
	return float(bad.forca) if bad.get("com", "") == o.id else 0.0


## Mágoa que pode virar cobrança. `why` é um motivo de brigas.json.
func resent(e: Employee, o: Employee, why: String, force: float) -> void:
	var old: Dictionary = e.mente.get("atrito", {})
	if old.get("com", "") == o.id:
		force = minf(1.0, float(old.forca) + force * 0.6)
	elif not old.is_empty() and float(old.forca) > force:
		return
	e.mente.atrito = {"com": o.id, "forca": clampf(force, 0.0, 1.0), "dia": sim.day, "motivo": why}


func _vars(e: Employee, o: Employee) -> Dictionary:
	return {"temperamento": e.t("temperamento"), "sociabilidade": e.t("sociabilidade"), "disciplina": e.t("disciplina"), "orgulho": e.t("orgulho"),
		"etica": e.t("etica"), "ambicao": e.t("ambicao"), "empatia": e.t("empatia"), "estresse": e.v("estresse"), "energia": e.v("energia"), "humor": e.v("humor"),
		"medo": e.v("medo"), "respeito": e.v("respeito"), "amizade": float(e.rel(o.id).amizade) / 100.0 if o != null else 0.0, "atrito": grudge(e, o) if o != null else 0.6,
		"calor": float(fight.get("heat", 0.0)), "manha": float(sim.hour < 11.5), "almoco": float(sim.hour >= 11.5 and sim.hour < 14.5), "tarde": float(sim.hour >= 14.5),
		"prazo": sim._pressure(), "times": float(o != null and str(e.vida.get("time", "")) != "" and str(o.vida.get("time", "")) != "" and e.vida.time != o.vida.time)}


func _motive(id: String) -> Dictionary:
	for m: Dictionary in data.motivos:
		if m.id == id:
			return m
	return data.motivos[0]


## A faísca do dia: primeiro as mágoas guardadas, depois a implicância de quem está no limite.
func _spark() -> void:
	if _today >= int(data.ritmo.por_dia) or sim.hour < 9.4 or sim.hour > 17.3 or not _calm():
		return
	for a: Employee in sim.staff:
		var bad: Dictionary = a.mente.get("atrito", {})
		if float(bad.get("forca", 0.0)) < 0.4 or not can(a):
			continue
		var b: Employee = sim.by_id.get(bad.com)
		if can(b) and not _truce(a, b) and _rng.randf() < float(data.ritmo.cobrar) * float(bad.forca) * (0.12 + a.t("temperamento") * 0.8 + a.v("estresse") * 0.5 - a.v("medo") * 0.2):
			provoke(a, b, str(bad.get("motivo", "fofoca")), float(bad.forca) * 0.2)
			return
	var best: Array[Employee] = []
	var top := 0.62
	for a: Employee in sim.staff:
		if not can(a):
			continue
		for b: Employee in sim.staff:
			if a == b or not can(b) or a.pos.distance_to(b.pos) > 13.0 or _truce(a, b):
				continue
			var s := a.t("temperamento") * 0.5 + a.v("estresse") * 0.55 - float(a.rel(b.id).amizade) / 130.0 - a.t("empatia") * 0.15 + _rng.randf() * 0.3
			if s > top:
				top = s
				best = [a, b]
	if not best.is_empty() and _rng.randf() < float(data.ritmo.chance_dia) * (top - 0.4):
		provoke(best[0], best[1])


## Quem acabou de brigar se evita por uns dias antes de recomeçar.
func _truce(a: Employee, b: Employee) -> bool:
	for r: Dictionary in history:
		if sim.day - int(r.dia) < int(data.ritmo.tregua) and (r.a == a.id and r.b == b.id or r.a == b.id and r.b == a.id):
			return true
	return false


func _calm() -> bool:
	return fight.is_empty() and _card.is_empty() and sim.pending_event.is_empty() and sim.improv.active.is_empty() and not sim.improv.released \
		and sim.confrontation.active.is_empty() and not sim.response.serving() and not sim.free.at_war() and not sim.boss.get("offsite", false)


## `a` vai tirar satisfação com `b`. Motivo vazio sorteia um que faça sentido agora.
func provoke(a: Employee, b: Employee, motive := "", spur := 0.0) -> bool:
	if not fight.is_empty() or a == b or not can(a) or not can(b):
		return false
	if motive == "":
		var pool := []
		var total := 0.0
		for m: Dictionary in data.motivos:
			var w := maxf(0.0, sim.formula(str(m.peso), _vars(a, b)))
			total += w
			pool.append([w, m.id])
		var r := _rng.randf() * total
		for row: Array in pool:
			r -= row[0]
			motive = row[1]
			if r <= 0.0:
				break
	_begin(a, b.id, motive, spur, _vars(a, b))
	sim._say(a, _pick(["Ah, não. Hoje não.", "Eu vou lá.", "Agora ele(a) vai me ouvir.", "Chega. Eu vou resolver isso."]).replace("ele(a)", "ela" if b.sexo == "f" else "ele"))
	return true


## A pessoa parte para cima da chefia.
func against_boss(e: Employee, why := "") -> bool:
	if not fight.is_empty() or e.gone() or e.status != "presente" or sim.boss.get("offsite", false):
		return false
	_begin(e, BOSS, "chefe", 0.35, _vars(e, null))
	fight.why = why
	return true


## A pessoa revidou no grito. Se estiver no limite, levanta a mão quando a conversa acabar.
func simmer(e: Employee, sure := false) -> void:
	if sure:
		_boiling = {"id": e.id, "until": sim.abs_min + 25.0}
	elif e.t("temperamento") * 0.6 + e.v("estresse") * 0.5 - e.t("etica") * 0.25 - e.v("medo") * 0.2 > float(data.ritmo.explode) and _rng.randf() < 0.5:
		_boiling = {"id": e.id, "until": sim.abs_min + 25.0}


func _boil() -> void:
	if _boiling.is_empty():
		return
	var e: Employee = sim.by_id.get(_boiling.id)
	if e == null or e.gone() or sim.abs_min > float(_boiling.until):
		_boiling = {}
	elif not e.ocupado_chefe and not sim.boss.talking and fight.is_empty() and against_boss(e):
		_boiling = {}


func _begin(a: Employee, other: String, motive: String, spur: float, vars: Dictionary) -> void:
	var things: Array = data.coisas.get(motive, [])
	fight = {"a": a.id, "b": other, "motive": motive, "thing": _pick(things) if not things.is_empty() else "", "stage": "indo", "turn": 0, "next": sim.abs_min, "since": sim.abs_min,
		"heat": clampf(sim.formula(str(data.calor.inicio), vars) + spur, 0.05, 0.8), "hits": {a.id: 0, other: 0}, "blows": 0, "loud": false, "said": {}, "tries": 0, "goal": Vector3.INF,
		"boss": other == BOSS, "bet": "", "filmed": false, "yielded": "", "down": "", "used": {}, "dodge": -1.0}
	_today += 1
	_next = sim.abs_min + float(data.ritmo.intervalo)
	_hold(a, "a", "indo tirar satisfação com " + _name(other))
	_approach(a)
	changed.emit()


# ------------------------------------------------------------------ corpo de cada um

func _name(id: String) -> String:
	return sim.by_id[id].apelido if sim.by_id.has(id) else "a chefia"


func _at(id: String) -> Vector3:
	return sim.free.position(id)


func other(id: String) -> String:
	return fight.b if id == fight.a else fight.a


func holds(e: Employee) -> bool:
	return _held.has(e.id)


## Enquanto a cena dura, quem está nela só anda para onde a cena manda.
func update(e: Employee, dm: float) -> bool:
	if e.act.get("id", "") != ACT:
		_held.erase(e.id)
		return false
	if e.moving:
		sim._walk(e, dm)
	return true


func _hold(e: Employee, role: String, title: String) -> void:
	sim.errands.drop(e)
	sim._release(e)
	e.slot = {}
	e.act = {"id": ACT, "nome": title, "onde": ""}
	e.phase = "fazendo"
	e.act_left = 999.0
	_held[e.id] = role


func _stand(e: Employee) -> void:
	## Levanta ao lado da cadeira em que estava.
	if not sim.free._seated(e):
		return
	var spot: Dictionary = {}
	for s: Dictionary in sim.layout.slots:
		if (s.pos as Vector3).distance_squared_to(e.pos) < 0.04:
			spot = s
			break
	if not spot.is_empty():
		sim._route(e, spot.approach)
	e.pose = "em_pe"


func _approach(a: Employee) -> void:
	var to := _at(fight.b)
	fight.goal = to
	var from: Vector3 = a.pos - to
	var spot: Vector3 = sim.free._ring_spot(to, atan2(from.x, from.z), 1.0)
	sim._route(a, spot if spot.is_finite() else to)


func _turn_to(id: String, to: Vector3) -> void:
	var d := to - _at(id)
	if Vector2(d.x, d.z).length() < 0.05:
		return
	if sim.by_id.has(id):
		if not sim.by_id[id].moving:
			sim.by_id[id].yaw = atan2(d.x, d.z)
	elif not sim.boss.moving and not sim.boss.sentado:
		sim.boss.yaw = atan2(d.x, d.z)


## Empurra o corpo para trás sem atravessar mesa nem parede.
func _push(id: String, dist: float) -> void:
	var away := (_at(id) - _at(other(id)))
	away.y = 0.0
	away = away.normalized()
	for k: float in [1.0, 0.6, 0.3]:
		var to := _at(id) + away * dist * k
		if not sim.layout.nav.is_point_solid(sim.layout.to_cell(to)) and sim.layout.room_at(to) != "":
			if sim.by_id.has(id):
				sim.by_id[id].pos = to
			else:
				sim.boss.pos = to
			return


# ------------------------------------------------------------------ falas

func _pick(list: Array) -> String:
	return "" if list.is_empty() else str(list[_rng.randi() % list.size()])


## Uma fala ainda não dita nesta cena, já concordando com quem fala e com quem ouve.
func _line(list: Array, who: String, to: String) -> String:
	var fresh := list.filter(func(s: String) -> bool: return not fight.said.has(s))
	var line := _pick(fresh if not fresh.is_empty() else list)
	fight.said[line] = true
	return phrase(line, who, to)


func phrase(line: String, who: String, to: String) -> String:
	line = line.replace("{nome}", _name(to)).replace("{coisa}", str(fight.get("thing", ""))).replace("{a}", _name(fight.a) if not fight.is_empty() else "")
	var fem := _fem(to)
	var cut := RegEx.create_from_string("<(\\w*)\\|(\\w*)>")
	for m: RegExMatch in cut.search_all(line):
		line = line.replace(m.get_string(), m.get_string(2) if fem else m.get_string(1))
	line = OfficeSim.gtext(line, _fem(who))
	return line.left(1).to_upper() + line.substr(1)


func _fem(id: String) -> bool:
	return sim.by_id[id].sexo == "f" if sim.by_id.has(id) else sim.boss_fem()


func _speak(who: String, list: Array, gesture := "", dur := 1.9) -> void:
	var foe := other(who)
	_turn_to(who, _at(foe))
	if sim.by_id.has(who):
		var e: Employee = sim.by_id[who]
		sim._say(e, _line(list, who, foe))
		e.fala_ate = sim.abs_min + 1.9
		if gesture != "":
			sim.free._gesture(who, gesture, dur, _rng.randi() % 4, foe)
	elif not list.is_empty():
		sim._boss_say(_line(list, who, foe))


func _face(id: String, mood: String, minutes := 3.0) -> void:
	if sim.by_id.has(id):
		sim.free.mood(id, mood, minutes)


# ------------------------------------------------------------------ a cena

func tick() -> void:
	if fight.is_empty():
		_boil()
		_deal()
		if sim.abs_min >= _next:
			_next = sim.abs_min + float(data.ritmo.cada)
			_spark()
		return
	var a: Employee = sim.by_id.get(fight.a)
	var b: Employee = sim.by_id.get(fight.b)
	if not _still(a) or (not fight.boss and fight.stage != "indo" and not _still(b)) or (fight.boss and sim.boss.get("offsite", false)) or sim.response.serving():
		_close("interrompida")
		return
	match str(fight.stage):
		"indo":
			_arrive(a, b)
		"frente":
			if not a.moving and (b == null or not b.moving):
				var gap := a.pos.distance_to(_at(fight.b))
				if (gap < 0.62 or gap > 1.7) and fight.tries < 3:
					fight.tries += 1
					_approach(a)
				else:
					fight.stage = "bate_boca"
					fight.next = sim.abs_min
					changed.emit()
		"bate_boca":
			if sim.abs_min >= fight.next:
				_argue()
		"briga":
			if sim.abs_min >= fight.next:
				_blow()
		"separa":
			if sim.abs_min >= fight.next:
				_part()


func _still(e: Employee) -> bool:
	return e != null and e.status == "presente" and not e.gone() and not e.sai_cedo and not e.ocupado_chefe and not e.mente.has("casualty") and _held.has(e.id)


func _arrive(a: Employee, b: Employee) -> void:
	if sim.abs_min - float(fight.since) > float(data.ritmo.espera) or (b != null and (b.gone() or b.status != "presente")):
		sim._say(a, "Deixa. Depois eu resolvo isso.")
		_close("desistiu")
		return
	var gap := a.pos.distance_to(_at(fight.b))
	if gap > 2.3 or sim.layout.room_at(a.pos) != sim.layout.room_at(_at(fight.b)):
		if not a.moving or (fight.goal as Vector3).distance_to(_at(fight.b)) > 1.3:
			_approach(a)
		return
	if b != null:
		if not can(b):
			if not a.moving:
				a.yaw = atan2(b.pos.x - a.pos.x, b.pos.z - a.pos.z)
			return                    # espera a pessoa terminar o que está fazendo
		_hold(b, "b", "discutindo com " + a.apelido)
		_stand(b)
	else:
		sim.boss.moving = false
	a.act.nome = "discutindo com " + _name(fight.b)
	fight.stage = "frente"
	sim._feed("%s foi tirar satisfação com %s: %s." % [a.apelido, _name(fight.b) if b != null else "você", _motive(fight.motive).nome if b != null else "a paciência acabou"], "ruim", a.id)


func _wait(k := 1.0) -> void:
	var span: Array = data.ritmo.turno
	fight.next = sim.abs_min + _rng.randf_range(span[0], span[1]) * k


func _argue() -> void:
	var who: String = fight.a if int(fight.turn) % 2 == 0 else fight.b
	if fight.boss:
		_threat()
		return
	var e: Employee = sim.by_id[who]
	var o: Employee = sim.by_id[other(who)]
	var says: Dictionary = data.falas
	var why := _motive(fight.motive)
	var heat: float = fight.heat
	fight.turn += 1
	_wait()
	for id: String in [fight.a, fight.b]:
		_face(id, "irritado" if heat > 0.42 else "frustrado")
	if fight.turn > 4 or heat > 0.55:
		_crowd()
	# Alguém recua antes de piorar.
	if fight.turn > 3 and _rng.randf() < sim.formula(str(data.calor.ceder), _vars(e, o)):
		if fight.yielded == "":
			fight.yielded = who
			fight.heat = heat - 0.16
			_speak(who, says.cede, "facepalm" if _rng.randf() < 0.3 else "")
			_face(who, "envergonhado")
			return
		_speak(who, says.aceita)
		_face(who, "neutro")
		_close("paz")
		return
	if fight.yielded == o.id:
		# A outra pessoa decide se aceita a desculpa.
		if heat < 0.55 or _rng.randf() < 0.35 + e.t("empatia") * 0.5:
			_speak(who, says.aceita)
			_close("paz")
			return
		fight.yielded = "-"
	if fight.turn > int(data.ritmo.max_turnos):
		_speak(who, says.esfria)
		_close("frio")
		return
	fight.heat = clampf(heat + sim.formula(str(data.calor.turno), _vars(e, o)) * _rng.randf_range(0.6, 1.5), 0.0, 1.0)
	if heat >= float(data.calor.soco) and _rng.randf() < 0.6:
		_start_blows(who)
		return
	if heat >= float(data.calor.empurra) and _rng.randf() < 0.5:
		_speak(who, says.empurra)
		_shove(who)
		return
	var bank: Array = [why.abre, why.nega, why.aperta, why.volta][fight.turn - 1] if fight.turn <= 4 else []
	if bank.is_empty() or _rng.randf() < heat * 0.35 and fight.turn > 2:
		bank = says.irrita if heat < 0.4 else (says.insulto1 if heat < 0.56 else (says.insulto2 if heat < 0.76 else says.insulto3))
	_speak(who, bank, "argue" if fight.turn > 1 or heat > 0.3 else "", 2.4)
	if heat > 0.5 and not fight.loud:
		fight.loud = true
		sim.free.burst.emit("grito2", e.pos + Vector3.UP * 1.6, "")
		sim._feed("A discussão entre %s e %s dá para ouvir do outro lado do andar." % [e.apelido, o.apelido], "ruim", who)
		changed.emit()


func _shove(who: String) -> void:
	var foe := other(who)
	sim.free._gesture(who, "shove", 1.2, 0, foe)
	sim.free._at(0.42, func() -> void:
		if fight.is_empty():
			return
		sim.free.burst.emit("baque", _at(foe) + Vector3.UP * 1.3, "TUM!")
		sim.free._gesture(foe, "stagger", 1.3, 0, who)
		_push(foe, 0.34)
		_push(who, -0.2))
	fight.heat = minf(1.0, fight.heat + 0.12)
	fight.loud = true
	_helpers()
	_wait(1.1)
	changed.emit()


func _start_blows(who: String) -> void:
	fight.stage = "briga"
	fight.next = sim.abs_min + 0.5
	_speak(who, data.falas.empurra)
	_crowd()
	_helpers()
	sim._feed("%s e %s partiram para a briga!" % [_name(fight.a), _name(fight.b) if not fight.boss else "você"], "ruim", fight.a)
	sim.free.burst.emit("sirene", _at(who) + Vector3.UP * 2.1, "BRIGA!")
	changed.emit()


func _blow() -> void:
	var a: String = fight.a
	var b: String = fight.b
	var pull := 0.5
	if not fight.boss:
		var ea: Employee = sim.by_id[a]
		var eb: Employee = sim.by_id[b]
		var wa := 0.4 + ea.t("temperamento") + ea.v("energia") * 0.5
		pull = wa / (wa + 0.4 + eb.t("temperamento") + eb.v("energia") * 0.5)
	else:
		pull = 1.0
	var who := a if _rng.randf() < pull else b
	var foe := other(who)
	fight.blows += 1
	_close_in()
	_swing(who, ["punch", "punch", "slap", "shove"][_rng.randi() % 4])
	fight.next = sim.abs_min + _rng.randf_range(0.95, 1.45)
	if int(fight.blows) >= 9 or fight.down != "":
		fight.stage = "separa"
		fight.turn = 0
		fight.next = sim.abs_min + 1.6
	_face(foe, "irritado")


## Soco de longe não convence: os dois avançam até ficarem ao alcance do braço.
func _close_in() -> void:
	var gap := _at(fight.a).distance_to(_at(fight.b)) - float(data.ritmo.alcance_soco)
	if gap > 0.05:
		for id: String in [fight.a, fight.b]:
			if id != BOSS:
				_push(id, -gap * (1.0 if fight.boss else 0.5))


func _swing(who: String, kind: String) -> void:
	var foe := other(who)
	_turn_to(who, _at(foe))
	_turn_to(foe, _at(who))
	sim.free._gesture(who, kind, 1.05, _rng.randi() % 2, foe)
	var e: Employee = sim.by_id.get(who)
	var chance: float = sim.formula(str(data.calor.acerta), _vars(e, sim.by_id.get(foe))) if e != null else 0.72
	sim.free._at(0.42, _land.bind(who, foe, kind, _rng.randf() < chance))


func _land(who: String, foe: String, kind: String, hit: bool) -> void:
	if fight.is_empty() or fight.stage == "indo":
		return
	var at := _at(foe) + Vector3.UP * 1.5
	if foe == BOSS and sim.abs_min < float(fight.dodge):
		hit = false
	if not hit:
		sim.free._gesture(foe, "duck", 0.9, 0, who)
		if _rng.randf() < 0.5:
			_speak(foe, data.falas.erra)
		return
	fight.hits[who] += 1
	sim.free.burst.emit({"punch": "soco", "slap": "tapa", "shove": "baque"}[kind], at, {"punch": ["POW!", "SOC!", "BUM!"][_rng.randi() % 3], "slap": "PLAFT!", "shove": "TUM!"}[kind])
	_push(foe, 0.2)
	var drop: bool = kind == "punch" and foe != BOSS and fight.blows > 2 and _rng.randf() < float(data.calor.derruba) * (1.0 + float(fight.hits[who]) * 0.5)
	if drop:
		fight.down = foe
		sim.free._gesture(foe, "fall", 5.4, 0, who)
		sim.free.burst.emit("baque", _at(foe) + Vector3.UP * 0.4, "")
	else:
		sim.free._gesture(foe, "hurt" if kind == "punch" else ("flinch" if kind == "slap" else "stagger"), 1.2, _rng.randi() % 2, who)
	if sim.by_id.has(foe):
		var e: Employee = sim.by_id[foe]
		e.add("energia", -5)
		e.add("humor", -4)
		if drop or _rng.randf() < 0.45:
			sim._say(e, _line(data.falas.caiu if drop else data.falas.apanha, foe, who))
		if kind == "punch" and not e.mente.has("ferido") and _rng.randf() < 0.55:
			e.mente.ferido = {"tipo": HURT[_rng.randi() % 3], "ate": sim.day + 3, "por": who}
	else:
		_boss_hurt(who)
	if sim.by_id.has(who) and _rng.randf() < 0.3:
		sim._say(sim.by_id[who], _line(data.falas.bate, who, foe))


## Gente que gosta de paz corre para segurar cada um dos lados.
func _helpers() -> void:
	for side: String in [fight.a, fight.b]:
		if side == BOSS or fight.has("hold_" + side):
			continue
		var best: Employee = null
		var top := 0.5
		for e: Employee in sim.staff:
			if not can(e) or e.pos.distance_to(_at(side)) > float(data.ritmo.deixa_disso):
				continue
			var s := e.t("empatia") * 0.55 + e.t("etica") * 0.35 + float(e.rel(side).amizade) / 160.0 - e.v("medo") * 0.25 - e.t("excessos") * 0.2 + _rng.randf() * 0.25
			if s > top:
				top = s
				best = e
		if best == null:
			continue
		fight["hold_" + side] = best.id
		_hold(best, "segura", "separando a briga")
		_stand(best)
		var back := _at(side) - _at(other(side))
		var spot: Vector3 = sim.free._ring_spot(_at(side), atan2(back.x, back.z), 0.6)
		sim._route(best, spot if spot.is_finite() else _at(side))
		sim._say(best, phrase(_pick(data.falas.deixa_disso), best.id, side))


## Quem não ajuda, assiste: faz roda, filma, torce ou sai de perto.
func _crowd() -> void:
	var center := _at(fight.a).lerp(_at(fight.b), 0.5)
	var senses := sim.perception.gather(sim.layout, sim.staff, center, "")
	sim.perception.record(senses, center, sim.abs_min, true)
	var ring := 0
	for id: String in _held:
		ring += int(_held[id] == "olha")
	for id: String in senses:
		var e: Employee = sim.by_id[id]
		if _held.has(id) or not sim.free.reachable(e):
			continue
		var keen := e.t("sociabilidade") * 0.45 + e.t("excessos") * 0.45 + float(fight.heat) * 0.4 - e.t("disciplina") * 0.3 - e.v("medo") * 0.3
		if ring < 6 and sim.free._idle(e) and keen > 0.42 and e.pos.distance_to(center) < 9.0 and _rng.randf() < 0.5:
			var from := e.pos - center
			var spot: Vector3 = sim.free._ring_spot(center, atan2(from.x, from.z), 2.3 + _rng.randf() * 0.5)
			if spot.is_finite():
				ring += 1
				_hold(e, "olha", "assistindo à confusão")
				_stand(e)
				sim._route(e, spot)
				continue
		if e.moving or not sim.free.visual(id).is_empty():
			continue
		if _rng.randf() < 0.4:
			var act: String = "film" if e.t("excessos") + e.t("sociabilidade") > 1.15 else ("startle" if e.v("medo") > 0.4 else ("gossip" if _rng.randf() < 0.6 else "laugh"))
			sim.free._gesture(id, act, 3.0, 0, fight.a, Vector3.INF, _rng.randf() * 0.8)
			if not e.talking and _rng.randf() < 0.45:
				sim._say(e, phrase(_pick(data.falas.torcida), id, fight.a))
		_face(id, "surpreso" if e.t("empatia") > 0.5 else "entusiasmado", 4.0)
	for id: String in _held:
		if _held[id] == "olha" and not sim.by_id[id].moving:
			_turn_to(id, center)
			if sim.free.visual(id).is_empty():
				sim.free._gesture(id, ["film", "clap", "laugh", "shout", "gossip"][_rng.randi() % 5], 2.8, 0, fight.a)
				if _rng.randf() < 0.4:
					sim._say(sim.by_id[id], phrase(_pick(data.falas.torcida), id, fight.a))


## Turma do deixa-disso: segura, a pessoa esperneia, depois solta.
func _part() -> void:
	fight.turn += 1
	for side: String in [fight.a, fight.b]:
		var helper: Employee = sim.by_id.get(str(fight.get("hold_" + side, "")))
		if helper == null or side == BOSS:
			continue
		if not helper.moving and helper.pos.distance_to(_at(side)) < 1.5 and side != fight.down:
			var back := (_at(side) - _at(other(side))).normalized()
			var spot := _at(side) + back * 0.44
			if not sim.layout.nav.is_point_solid(sim.layout.to_cell(spot)):
				helper.pos = spot
			_turn_to(helper.id, _at(side))
			sim.free._gesture(helper.id, "hold", 2.6, 0, side)
			sim.free._gesture(side, "held", 2.5, 0, other(side))
			if _rng.randf() < 0.6:
				sim._say(helper, phrase(_pick(data.falas.segura), helper.id, side))
		if fight.turn == 1 and side != fight.down:
			sim._say(sim.by_id[side], phrase(_pick(data.falas.solta), side, other(side)))
	_wait(1.35)
	fight.heat = maxf(0.0, float(fight.heat) - 0.25)
	if fight.turn >= 3:
		_close("nocaute" if fight.down != "" else "separados")


# ------------------------------------------------------------------ contra a chefia

func _threat() -> void:
	var e: Employee = sim.by_id[fight.a]
	fight.turn += 1
	_face(e.id, "irritado", 6.0)
	_crowd()
	if fight.turn <= 2:
		_speak(e.id, data.chefe.ameaca, "argue", 2.4)
		_wait(1.25)
		return
	if fight.turn == 3 and float(fight.heat) < 0.62:
		_speak(e.id, data.chefe.recua)
		_close("frio")
		return
	_start_blows(e.id)
	sim._say(e, _line(data.chefe.ataca, e.id, fight.b))


func _boss_hurt(who: String) -> void:
	sim.boss.wound_until = sim.abs_min + float(sim.confrontation.data.wound_minutes)
	fight.hurt_boss = int(fight.get("hurt_boss", 0)) + 1
	Campanha.apply_effects({"energia": -6, "estresse": 6})
	if fight.boss and int(fight.hurt_boss) >= 3:
		fight.stage = "separa"
		fight.turn = 0
		_helpers()


## A chefia entra na cena. Devolve "" ou por que não deu.
func step_in(id: String) -> String:
	if fight.is_empty() or fight.stage == "indo":
		return "Ninguém está brigando agora."
	var gap := (sim.boss.pos as Vector3).distance_to(_at(fight.a))
	if sim.boss.get("offsite", false) or gap > (3.2 if id in ["separar", "conversar"] else 11.0):
		return "Chegue mais perto."
	if float(fight.used.get(id, -9999.0)) > sim.abs_min - (3.0 if id in ["separar", "gritar", "conversar"] else 999.0):
		return "Espere um instante."
	fight.used[id] = sim.abs_min
	var pair: Array = [sim.by_id[fight.a]] if fight.boss else [sim.by_id[fight.a], sim.by_id[fight.b]]
	var respect := 0.0
	for e: Employee in pair:
		respect += clampf(sim.formula(str(data.calor.separar), _vars(e, null)), 0.05, 0.95) / pair.size()
	match id:
		"separar":
			sim.boss.sentado = false
			sim.boss.pose = "em_pe"
			_turn_to(BOSS, _at(fight.a))
			sim._boss_say(_pick(["Para! Os dois! Agora!", "Chega! Cada um pro seu lado!", "Ninguém encosta em ninguém!"]))
			if _rng.randf() < respect + (0.35 if fight.get("shielded", false) else 0.0):
				_end_blows()
			else:
				fight.shielded = true
				sim.free.burst.emit("soco", (sim.boss.pos as Vector3) + Vector3.UP * 1.5, "OPA!")
				sim.free._gesture(BOSS, "hurt", 1.3, 0, fight.a)
				_boss_hurt(fight.a)
				sim._feed("Sobrou pra você. O soco era para %s." % _name(fight.b), "ruim", fight.a)
		"gritar":
			sim.free._gesture(BOSS, "shout", 1.8, 0, fight.a)
			sim.free.burst.emit("grito", (sim.boss.pos as Vector3) + Vector3.UP * 1.6, "CHEGA!")
			for e: Employee in pair:
				sim.free._gesture(e.id, "startle", 1.4, 0, BOSS, Vector3.INF, 0.3)
			if _rng.randf() < respect + 0.08:
				_end_blows()
			else:
				sim._say(pair[_rng.randi() % pair.size()], "Não se mete!")
		"conversar":
			sim._boss_say(_pick(["Ei. Olha pra mim. Respira.", "Eu quero ouvir os dois. Um de cada vez.", "Vocês são melhores que isso. Baixa a mão."]))
			fight.heat = maxf(0.0, float(fight.heat) - 0.2 - respect * 0.12)
			fight.calmed = int(fight.get("calmed", 0)) + 1
			if float(fight.heat) < 0.42 or int(fight.calmed) >= 3:
				_end_blows()
				fight.gentle = true
		"apostar":
			if sim.money < 50.0:
				return "O caixa não cobre nem a aposta."
			sim.money -= 50.0
			fight.bet = fight.a
			sim._boss_say("Cinquenta em %s!" % _name(fight.a))
			_rate(-3.0, 3.0)
		"filmar":
			fight.filmed = true
			sim.free._gesture(BOSS, "film", 3.2, 0, fight.a)
			_rate(-2.0, 0.0)
		"incentivar":
			sim.free._gesture(BOSS, "clap", 2.6, 0, fight.a)
			sim._boss_say("BRIGA! BRIGA! BRIGA!")
			fight.heat = minf(1.0, float(fight.heat) + 0.2)
			fight.cheered = true
			_rate(-5.0, 2.0)
		"desviar":
			fight.dodge = sim.abs_min + 1.1
			sim.free._gesture(BOSS, "duck", 1.0, 0, fight.a)
			fight.used.erase(id)
		"revidar":
			_swing(BOSS, "punch")
			fight.hit_back = true
			fight.used.erase(id)
			if _rng.randf() < 0.3 + (1.0 - pair[0].t("temperamento")) * 0.3:
				_end_blows()
		"recuar":
			sim._boss_say(_pick(["Calma. Eu errei. Eu errei.", "Tá. Desculpa. Abaixa a mão.", "Você tem razão. Vamos conversar."]))
			fight.sorry = true
			fight.heat = maxf(0.0, float(fight.heat) - 0.3)
			if _rng.randf() < 0.45 + pair[0].t("empatia") * 0.35:
				sim._say(pair[0], _line(data.chefe.recua, fight.a, fight.b))
				_end_blows()
	changed.emit()
	return ""


## Respeito de quem viu a chefia se comportar assim.
func _rate(respect: float, fun: float) -> void:
	for id: String in sim.perception.gather(sim.layout, sim.staff, sim.boss.pos, ""):
		sim.by_id[id].add("respeito", respect)
		sim.by_id[id].add("humor", fun)
	sim.estilo = clampf(sim.estilo + respect * 0.4, -100.0, 100.0)


func _end_blows() -> void:
	fight.by_boss = true
	if fight.stage == "bate_boca" and not fight.loud:
		_close("separados")
		return
	fight.stage = "separa"
	fight.turn = 1
	fight.next = sim.abs_min + 0.7


# ------------------------------------------------------------------ o que sobra

func _close(how: String) -> void:
	var f := fight
	fight = {}
	var a: Employee = sim.by_id.get(f.a)
	var b: Employee = sim.by_id.get(f.b)
	for id: String in _held.keys():
		var e: Employee = sim.by_id[id]
		_held.erase(id)
		if e.act.get("id", "") != ACT:
			continue
		e.act = {}
		if e.status != "presente" or e.gone():
			continue
		if id in [f.a, f.b] and e.mente.has("ferido") and f.blows > 0 and sim._available(e, DB.activities.banheiro):
			sim._start(e, DB.activities.banheiro)      # vai lavar o rosto
		elif not e.moving or how != "interrompida":
			e.moving = false
			sim._decide(e)
	changed.emit()
	if how in ["interrompida", "desistiu"] or a == null:
		return
	var physical: bool = int(f.blows) > 0
	var row := {"dia": sim.day, "hora": sim.clock_text(), "a": f.a, "b": f.b, "motivo": f.motive, "fim": how, "socos": int(f.hits[f.a]) + int(f.hits[f.b]), "venceu": "", "video": f.filmed or physical, "chefe": f.boss}
	if physical and f.hits[f.a] != f.hits[f.b]:
		row.venceu = f.a if int(f.hits[f.a]) > int(f.hits[f.b]) else f.b
	history.append(row)
	if history.size() > 30:
		history.pop_front()
	if not f.boss:
		_scars(a, b, f, how, physical)
		_scars(b, a, f, how, physical)
		if how == "paz":
			sim._feed("%s e %s se acertaram sozinhos." % [a.apelido, b.apelido], "bom", a.id)
		elif physical:
			sim._feed("A briga acabou%s. %s" % [" com %s no chão" % _name(f.down) if f.down != "" else "", "%s levou a pior." % _name(f.b if row.venceu == f.a else f.a) if row.venceu != "" else "Ninguém ganhou."], "ruim", a.id)
	if f.bet != "" and row.venceu != "":
		var won: bool = row.venceu == f.bet
		sim.money += 100.0 if won else 0.0
		sim._feed("Você %s a aposta." % ("ganhou" if won else "perdeu"), "bom" if won else "info")
	sim.free._raise(16.0 if physical else 6.0)
	if how != "paz":
		sim.rumors.start("briga_chefe" if f.boss else ("briga" if physical else "bate_boca"), f.a, {"com": f.b if not f.boss else "", "x": str(_motive(f.motive).nome),
			"forca": 0.95 if physical else 0.55, "sabem": sim.perception.gather(sim.layout, sim.staff, a.pos, "").keys()})
	finished.emit(row)
	if f.boss or physical or f.loud and how != "paz" and _rng.randf() < 0.55:
		_card = {"row": row, "at": sim.abs_min + 5.0, "f": f}


func _scars(e: Employee, o: Employee, f: Dictionary, how: String, physical: bool) -> void:
	var bad := 26.0 if physical else 11.0
	if how == "paz":
		e.add_rel(o.id, "amizade", 5.0)
		e.add("estresse", -8)
		e.mente.erase("atrito")
		e.mente.erase("peer_conflict")
	else:
		e.add_rel(o.id, "amizade", -bad)
		e.add("estresse", 12 if physical else 6)
		e.add("humor", -10 if physical else -5)
		e.mente.atrito = {"com": o.id, "forca": 0.55 if physical else 0.34, "dia": sim.day, "motivo": f.motive}
		e.mente.peer_conflict = {"other": o.id, "mediation": false}
	e.mente.briga = {"com": o.id, "dia": sim.day, "motivo": f.motive, "socos": physical, "fim": how, "comecou": e.id == f.a, "levou": int(f.hits[o.id]), "deu": int(f.hits[e.id])}
	e.lembrar(sim.day, "%s %s por causa de %s." % ["Saiu no soco com" if physical else ("Se entendeu com" if how == "paz" else "Bateu boca com"), o.apelido, _motive(f.motive).nome])
	NpcMind.remember(e, sim.day, sim.abs_min, "briga", 0.2 if how == "paz" else -0.7, 0.9 if physical else 0.6, true)
	if physical and int(f.hits[o.id]) > int(f.hits[e.id]) and _rng.randf() < 0.35 + e.t("etica") * 0.35:
		sim._feed("%s procurou o RH por causa da briga." % e.apelido, "ruim", e.id)
		sim.report.queixas += 1


## Hora de a chefia decidir. Vira um cartão com escolhas de verdade.
func _deal() -> void:
	if not _card.is_empty() and is_inf(sim._next_check):
		_card = {}          # dia sem eventos: cada um resolve a sua mágoa
	if _card.is_empty() or sim.abs_min < float(_card.at) or not sim.pending_event.is_empty() or sim.boss.get("offsite", false) or not sim.boss.task.is_empty() or sim.boss.talking or sim.day_over:
		return
	var row: Dictionary = _card.row
	var f: Dictionary = _card.f
	_card = {}
	var a: Employee = sim.by_id.get(row.a)
	var b: Employee = sim.by_id.get(row.b)
	if a == null or a.gone() or (not row.chefe and (b == null or b.gone())):
		return
	var words: Dictionary = data.evento if not row.chefe else data.evento_chefe
	var text: String = words.texto_forte if row.socos > 0 else words.texto_leve
	var fill := func(s: String) -> String: return OfficeSim.gtext(s.replace("{a}", a.apelido).replace("{b}", b.apelido if b != null else "").replace("{motivo}", str(_motive(row.motivo).nome)), a.sexo == "f")
	var picks := []
	for c: Dictionary in words.escolhas:
		if c.get("forte", false) and row.socos <= 0:
			continue
		picks.append({"texto": fill.call(c.texto), "efeitos": [], "resultado": fill.call(c.resultado), "fazer": _judge.bind(str(c.id), row, f)})
	sim.pending_event = {"id": "briga", "titulo": fill.call(words.titulo), "texto": fill.call(text), "roles": {"a": a, "b": b} if b != null else {"a": a}, "escolhas": picks, "oferta": {}, "quem": a.id, "cue": {}}
	sim.event_ready.emit(sim.pending_event)


func _judge(choice: String, row: Dictionary, f: Dictionary) -> void:
	var a: Employee = sim.by_id[row.a]
	var b: Employee = sim.by_id.get(row.b)
	var pair: Array = [a] if b == null else [a, b]
	match choice:
		"mediar":
			for e: Employee in pair:
				var o: Employee = b if e == a else a
				var good: bool = o == null or e.t("empatia") + e.v("respeito") * 0.8 + _rng.randf() * 0.4 > 0.75
				e.add("estresse", -8)
				e.add("respeito", 5)
				e.add("simpatia", 4)
				if o != null and good:
					e.add_rel(o.id, "amizade", 14)
					e.mente.erase("atrito")
					e.mente.erase("peer_conflict")
				e.lembrar(sim.day, "Você sentou para resolver a briga.")
			sim.estilo = minf(100.0, sim.estilo + 3.0)
		"advertir":
			for e: Employee in pair:
				sim.hr.warn(e, "briga no expediente")
		"culpado":
			sim.hr.suspend(a, 2, "briga no expediente")
			if b != null:
				b.add("respeito", 5)
		"demitir":
			for e: Employee in sim.active_staff():
				e.add("medo", 5)
				e.add("respeito", 3)
			a.mente.justa_causa = "agressão"
			sim._fire(a, true)
		"fingir":
			for e: Employee in sim.active_staff():
				e.add("respeito", -4)
			for e: Employee in pair:
				if e.mente.has("atrito"):
					e.mente.atrito.forca = 0.75
		"relevar":
			a.add("respeito", 8 if f.get("sorry", false) else -4)
			a.add("simpatia", 12)
			a.lembrar(sim.day, "Bateu em você e não foi mandado(a) embora.")
		"policia":
			for e: Employee in sim.active_staff():
				e.add("medo", 7)
			sim.hr.suspend(a, 5, "agressão à chefia")
			sim.reputacao = maxf(0.0, sim.reputacao - 4.0)
