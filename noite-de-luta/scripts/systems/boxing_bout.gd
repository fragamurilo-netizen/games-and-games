extends RefCounted
## Liga o round jogado no controle à luta do circuito de boxe. `BoxingMatch` continua dono do descanso, das papeletas e do
## resultado. O motor da luta jogada recebe os dois corpos como estão no gongo, e o que aconteceu volta num registro curto.
##
## O registro (`row.played`, um por round, vazio no round simulado) guarda o corpo dos dois, a estatística, o tempo e a
## interrupção. Com ele a carreira recarregada, a simulação do resto e a reprise dão sempre a mesma luta.

## O corpo de um boxeador na ordem do registro. Depois deles vêm as quatro marcas, os quatro cortes e os quatro fluxos.
const BODY := ["stamina", "effort", "shock", "head", "body", "cut", "bleed", "swell", "load", "active", "winded", "guard_low"]
const SIZE := 26
const GRAIN := 0.0001
const STOPS := ["KO", "TKO"]
const FALLS := ["", "em_pe", "corpo", "desaba", "cara", "costas"]
## O cuidado feito com a mão no intervalo: ferro gelado, cotonete com pressão, vaselina e fôlego. De 0 (nada) a 1 (perfeito).
const CARES := 4


# --- Do canto para o ringue ---------------------------------------------------------------

## O motor da luta jogada vestido de ringue. Serve para a luta inteira: cada round entra por `enter`.
static func engine(m: RefCounted, fa: Fighter, fb: Fighter, level: int, salt: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([m.seed_value, salt, "jogado"])
	var e := FightEngine.new()
	e.setup(fa, fb, m.rounds, false, rng, {"narrate": true, "timeline": false,
		"rules": {"boxing": true, "cage": false, "elbows": false, "round_s": m.limit, "strict": m.strictness()}})
	e.play_rules = true
	e.set_level(level)
	return e


## Começa no motor o round que `m.open_round` acabou de abrir, com o fôlego, os cortes e o inchaço que cada um trouxe.
static func enter(m: RefCounted, e: FightEngine, side: int) -> void:
	e.set_control(-1)
	e.round_no = m.round_no - 1
	e.begin_round()
	var styles := []
	var paces := []
	var downs := []
	var told := []
	for i in 2:
		var boxer: RefCounted = m.boxer(i)
		_dress(e.s[i], boxer)
		styles.append(boxer.style if boxer.plan == "equilibrado" else boxer.plan)
		paces.append(boxer.pace)
		downs.append(int(m.boxer(1 - i).total.get("kd", 0)))
		told.append(boxer.warning)
	e.boxe.brief(e, styles, paces, downs, told)
	e.set_control(side)


static func _dress(st: Dictionary, boxer: RefCounted) -> void:
	for key: String in ["rock", "fade", "opening", "flurry", "sting", "guard_read", "edema", "legs", "calf"]:
		st[key] = 0.0
	st.unans = 0
	st.guard_zone = ""
	st.st = boxer.stamina
	st.effort = boxer.effort
	st.shock = boxer.shock
	st.head = boxer.head * 2.5
	st.body = boxer.body
	st.cut = boxer.cut
	st.swell = boxer.swell
	st.guard_load = boxer.load
	st.winded = boxer.winded
	st.bleed = boxer.active
	st.peak = boxer.active
	st.source = boxer.source
	st.marks = boxer.marked.duplicate()
	st.sites = boxer.sites.duplicate()
	st.flows = boxer.flows.duplicate()


# --- Do ringue para o canto ---------------------------------------------------------------

## O round que acabou, pronto para guardar. Os números saem arredondados para a luta salva e a ao vivo serem a mesma.
static func pack(m: RefCounted, e: FightEngine) -> Dictionary:
	if e.finished:
		e.boxe.close(e)
	var rec := {"t": snappedf(minf(e.t, m.limit), 0.01), "s": [], "b": [], "stop": {}}
	for i in 2:
		var st: Dictionary = e.s[i]
		var boxer: RefCounted = m.boxer(i)
		var row := [st.st, st.effort, st.shock, float(st.head) / 2.5, st.body, st.cut, minf(1.0, maxf(float(st.bleed), float(boxer.bleed))),
			float(st.swell) + float(st.edema), st.guard_load, st.bleed, st.winded, lerpf(0.66, 0.02, e.boxe.hands[i])]
		row.append_array(st.marks)
		row.append_array(st.sites)
		row.append_array(st.flows)
		var body := []
		for value: float in row:
			body.append(snappedf(clampf(value, 0.0, 4.0), GRAIN))
		body.append(int(st.source))
		body.append(int(e.boxe.warned[i]))
		rec.b.append(body)
		var stats := {}
		for key: String in e.boxe.stats[i]:
			var value: Variant = e.boxe.stats[i][key]
			stats[key] = snappedf(value, GRAIN) if value is float else int(value)
		rec.s.append(stats)
	if e.finished:
		rec.stop = {"winner": int(e.result.winner), "method": String(e.result.method), "ko": "em_pe", "count": 0, "k": "", "z": "head"}
		var last: Dictionary = e.beats.back()
		if last.type == "fim":
			rec.stop.merge({"ko": String(last.get("ko", "em_pe")), "count": int(last.get("count", 0)), "k": String(last.get("k", "")), "z": String(last.get("z", "head"))}, true)
			rec.stop["medical"] = bool(last.get("medical", false))
	return rec


## Devolve aos dois boxeadores o corpo e os números do registro.
static func restore(m: RefCounted, rec: Dictionary) -> Dictionary:
	for i in 2:
		var boxer: RefCounted = m.boxer(i)
		var body: Array = rec.b[i]
		for n in BODY.size():
			boxer.set(BODY[n], float(body[n]))
		for n in 4:
			boxer.marked[n] = float(body[12 + n])
			boxer.sites[n] = float(body[16 + n])
			boxer.flows[n] = float(body[20 + n])
		boxer.source = int(body[24])
		boxer.warning = boxer.warning or bool(body[25])
		for key: String in boxer.stats:
			if rec.s[i].has(key):
				boxer.stats[key] = rec.s[i][key]
	var stop: Dictionary = (rec.stop as Dictionary).duplicate()
	if not stop.is_empty():
		if String(stop.get("k", "")).is_empty():
			stop.erase("k")
			stop.erase("z")
		if int(stop.get("count", 0)) == 0:
			stop.erase("count")
	return stop


## Os lances do round para o mapa de danos e a reprise, sem o sino e o encerramento, que são da partida.
static func reel(e: FightEngine, from: int) -> Array:
	var out := []
	for n in range(from, e.beats.size()):
		var b: Dictionary = e.beats[n]
		if b.type in ["round", "fim_round", "fim"]:
			continue
		out.append(b)
	return out


# --- O que pode estar no arquivo ----------------------------------------------------------

static func valid(rec: Variant, limit := 180.0) -> bool:
	if not rec is Dictionary:
		return false
	if rec.is_empty():
		return true
	if rec.has("care") and not _cared(rec.care):
		return false
	if not rec.has("b"):
		return rec.size() == int(rec.has("care"))
	if not rec.get("t") is float or not is_finite(rec.t) or rec.t < 0.0 or rec.t > limit:
		return false
	if not rec.get("b") is Array or rec.b.size() != 2 or not rec.get("s") is Array or rec.s.size() != 2 or not rec.get("stop") is Dictionary:
		return false
	for i in 2:
		if not rec.b[i] is Array or rec.b[i].size() != SIZE or not rec.s[i] is Dictionary or rec.s[i].size() > 48:
			return false
		for value: Variant in rec.b[i]:
			if not (value is float or value is int) or not is_finite(value) or value < 0.0 or value > 4.0:
				return false
		if not rec.b[i][24] is int or rec.b[i][24] > 3:
			return false
		for key: Variant in rec.s[i]:
			var value: Variant = rec.s[i][key]
			if not key is String or not (value is float or value is int) or not is_finite(value) or value < 0 or value > 100000:
				return false
		for key: String in ["thrown", "landed", "kd", "clean", "power", "pressure", "counters", "blocked", "body"]:
			if not rec.s[i].has(key):
				return false
	return _stopped(rec.stop)


static func _cared(care: Variant) -> bool:
	if not care is Array or care.size() != CARES:
		return false
	for value: Variant in care:
		if not (value is float or value is int) or not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return true


static func _stopped(stop: Dictionary) -> bool:
	if stop.is_empty():
		return true
	return stop.get("winner") in [0, 1] and stop.get("method") in STOPS and stop.get("ko", "") in FALLS and stop.get("medical", false) is bool \
		and stop.get("count", 0) is int and stop.get("count", 0) in range(0, 11) and stop.get("k", "") is String and stop.get("z", "") in ["", "head", "body"] \
		and (String(stop.get("k", "")).is_empty() or FightEngine.STRIKES.has(stop.k))
