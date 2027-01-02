extends SceneTree
## O médico da luta jogada: o que ele acha em cada rosto, a luz que o atleta tem de seguir, a parada no meio do round, a volta
## do banco e o fim dado no intervalo do boxe, que salvo e recarregado é o mesmo.
## godot --headless --path . --script res://tools/doctor_probe.gd

const Doctor := preload("res://scripts/systems/ring_doctor.gd")
const Match := preload("res://scripts/systems/boxing_match.gd")
const Bout := preload("res://scripts/systems/boxing_bout.gd")
const DT := 1.0 / 60.0
const NONE: Array[float] = [0.0, 0.0, 0.0, 0.0]

var checks := 0
var failures := 0


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA  ", text)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_faces()
	_answers()
	_lights()
	_played()
	_ring()
	_far_away()
	print("Médico · %d verificações · %d falhas" % [checks, failures])
	quit(mini(failures, 1))


func _doctor(number := 7, sport := "mma") -> Doctor:
	var d := Doctor.new()
	d.setup(sport, number)
	return d


func _cut(deep: float, wet: float, site := 0, sport := "mma") -> Dictionary:
	var sites := NONE.duplicate()
	var flows := NONE.duplicate()
	sites[site] = deep
	flows[site] = wet
	return Doctor.chart(sport, sites, flows, 0.0, NONE, 0.1)


## Um médico para quem o supercílio abriu neste lugar.
func _who_finds(place: String) -> Doctor:
	for n in 400:
		var d := _doctor(n)
		if d.spot(0, 0) == place:
			return d
	return null


# --- O rosto ------------------------------------------------------------------------------

func _faces() -> void:
	var d := _who_finds("")
	_check(not d.wants(d.find(0, _cut(0.12, 0.05))), "Corte raso não chama o médico")
	_check(not d.wants(d.find(0, Doctor.chart("mma", NONE, NONE, 0.5, [0.4, 0.5, 0.0, 0.0], 0.4))), "Inchaço pequeno não chama o médico")
	_check(d.wants(d.find(0, _cut(0.62, 0.1))), "Corte fundo chama o médico mesmo seco")
	var lid := _who_finds("palpebra")
	var deep := _cut(0.62, 0.1)
	_check(float(lid.find(0, deep).risk) > float(d.find(0, deep).risk) * 1.15, "O mesmo corte pesa mais quando desce para a pálpebra")
	_check(lid.find(0, deep).text == Doctor.TEXT.palpebra, "Ele diz que o corte desce para a pálpebra")
	var wet := d.find(0, _cut(0.45, 0.8))
	_check(wet.text == Doctor.TEXT.sangue and wet.lamp, "Sangue no olho pede a lanterna")
	_check(not d.find(0, _cut(0.62, 0.1)).lamp, "Corte seco se olha sem lanterna")
	_check(float(d.find(0, _cut(0.6, 0.3, 3)).risk) < float(d.find(0, _cut(0.6, 0.3, 0)).risk), "Boca preocupa menos do que supercílio")
	var shut := d.find(0, Doctor.chart("mma", NONE, NONE, 1.22, [0.8, 0.9, 0.0, 0.0], 0.4))
	_check(shut.kind == "olho" and shut.lamp and shut.text == Doctor.TEXT.fechado, "Olho fechado é achado de olho, com lanterna")
	var calm := Doctor.chart("mma", NONE, NONE, 0.0, NONE, 0.2, Vector2(1, 0.1))
	var hurt := Doctor.chart("mma", NONE, NONE, 0.0, NONE, 0.9, Vector2(2, 0.6))
	_check(not d.wants(d.find(0, calm)), "Uma queda com a cabeça boa não para a noite")
	_check(d.find(0, hurt).kind == "cabeca" and d.wants(d.find(0, hurt)), "Duas quedas e o atleta tonto chamam o médico")
	# O canto muda o que ele vê.
	_check(float(d.find(0, _cut(0.45, 0.10)).risk) < float(wet.risk) - 0.15, "Estancar o sangue baixa o risco do mesmo corte")


# --- A resposta ---------------------------------------------------------------------------

func _answers() -> void:
	var d := _who_finds("")
	var shut := d.find(0, Doctor.chart("mma", NONE, NONE, 1.18, [0.8, 0.9, 0.0, 0.0], 0.3))
	var good: Dictionary = d.judge(shut, 1.0)
	var bad: Dictionary = d.judge(shut, 0.0)
	_check(good.answer != Doctor.STOP and bad.answer == Doctor.STOP, "Com o olho quase fechado quem segue a luz continua e quem não segue para")
	_check(bad.why == "interrupção médica (olho fechado)" and String(bad.text) == Doctor.ANSWER[Doctor.STOP].olho, "A parada diz o motivo")
	_check(d.judge(shut, 0.4) == d.judge(shut, 0.4), "A mesma nota dá a mesma resposta")
	var dry := d.find(0, _cut(0.62, 0.1))
	_check(d.judge(dry, 0.0).answer == d.judge(dry, 1.0).answer, "Sem lanterna a nota da luz não pesa")
	# Depois do aviso ele tem menos paciência, e não volta pelo mesmo machucado.
	var again := _who_finds("")
	var mild := again.find(0, _cut(0.66, 0.05))
	again.keep(mild, {"answer": Doctor.GO, "text": ""}, 1, false)
	_check(not again.wants(mild), "Liberado, ele não volta a olhar o mesmo corte")
	_check(again.wants(again.find(0, _cut(0.82, 0.05))), "Se o corte abriu mais, ele volta")
	var warned := _who_finds("")
	var edge := (Doctor.LIMIT + Doctor.WARNED) * 0.5
	var f := {"side": 0, "kind": "corte", "risk": edge, "lamp": false, "text": "", "site": 0, "chart": {}}
	var calls := 0
	for n in 60:
		var w := _doctor(n)
		var first: int = w.judge(f, 1.0).answer
		w.keep(f, {"answer": Doctor.WATCH, "text": ""}, 1, false)
		calls += int(first == Doctor.WATCH and w.judge(f, 1.0).answer == Doctor.STOP)
	_check(calls > 30, "O aviso vira parada com o mesmo risco (%d de 60)" % calls)
	_check(warned.notes.is_empty() and again.notes.size() == 1, "Cada exame fica anotado uma vez")


# --- A luz --------------------------------------------------------------------------------

## Segue a luz com este atraso e este erro. Devolve a nota.
func _follow(c: Dictionary, lag: float, number: int, gain := 1.0) -> float:
	var x := Doctor.Light.new()
	x.setup(c, 1.0, number)
	var seen: Array[Vector2] = []
	while not x.over():
		seen.append(x.lamp(x.t))
		x.step(DT, seen[maxi(0, seen.size() - 1 - roundi(lag / DT))] * gain)
	return x.score()


func _lights() -> void:
	var fine := Doctor.chart("mma", NONE, NONE, 0.0, NONE, 0.1)
	var hurt := Doctor.chart("mma", NONE, NONE, 1.1, [0.8, 0.9, 0.0, 0.0], 0.9, Vector2(2, 0.5))
	var good := 1.0
	var slow := 0.0
	var still := 0.0
	var dizzy := 0.0
	for n in 20:
		good = minf(good, _follow(fine, 0.18, n))
		slow += _follow(fine, 0.60, n) / 20.0
		still = maxf(still, _follow(fine, 0.0, n, 0.0))
		dizzy += _follow(hurt, 0.18, n) / 20.0
	_check(good > 0.90, "Inteiro e com reação humana de 180 ms, a nota é alta (%.2f)" % good)
	_check(slow < good - 0.25, "Quem chega atrasado perde nota (%.2f)" % slow)
	_check(still < 0.20, "Ficar parado não passa no exame (%.2f)" % still)
	_check(dizzy < good - 0.08 and dizzy > 0.35, "A pancada atrapalha quem acompanha, sem tirar a chance (%.2f)" % dizzy)
	# A mesma luz em 30, 60 e 120 quadros.
	var marks := []
	for rate: float in [30.0, 60.0, 120.0]:
		var x := Doctor.Light.new()
		x.setup(hurt, 1.0, 3)
		while not x.over():
			x.step(1.0 / rate, x.lamp(x.t))
		marks.append(x.score())
	_check(absf(marks[0] - marks[2]) < 0.10 and absf(marks[1] - marks[2]) < 0.06, "A nota não muda com os quadros por segundo %s" % str(marks))
	var x := Doctor.Light.new()
	x.setup(hurt, 1.0, 2)
	x.at = Vector2(1, 0)
	var right := x.hidden()
	x.at = Vector2(-1, 0)
	_check(right > 0.5 and x.hidden() < 0.05, "A pálpebra inchada esconde a luz só do lado dela")
	_check(Doctor.daze(hurt) > Doctor.daze(fine) + 0.4, "Quedas e abalo turvam a vista")


# --- A luta jogada de MMA -----------------------------------------------------------------

func _engine(number: int, play := true) -> FightEngine:
	var w := GameWorld.new()
	w.rng.seed = number
	var a := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "boxe")
	var b := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "mma")
	var e := FightEngine.new()
	e.setup(a, b, 3, false, w.rng, {"narrate": true})
	e.play_rules = play
	return e


## Abre o supercílio direito com esta profundidade e joga o sangue no olho. Na luta jogada o machucado mora nas feridas.
func _open(e: FightEngine, i: int, deep: float, wet: float) -> void:
	var w: RefCounted = e.hurt.skin[i]
	var goal := deep / float(w.DEPTH[w.sport])
	if w.chief(0) < 0:
		w.strike("cotovelada", 0.7, 1.0, -1.0, false, 0.0, goal, -1, Vector2(0.36, 0.31))
	var n: int = w.chief(0)
	var now: Vector4 = w.cut_now[n]
	w.cut_now[n] = Vector4(maxf(now.x, goal), now.y, wet, now.w)
	w.eyes.x = wet
	w.fill(e.s[i])


func _played() -> void:
	var sim := _engine(3, false)
	sim.run_all()
	_check(sim.doctor == null, "A luta simulada não cria médico e segue com o sorteio dela")
	# O sangue no olho para o relógio, com a pessoa no comando.
	var e := _engine(4)
	e.begin_round()
	e.set_control(0)
	e.doctor.hands_on = true
	for i in 300:
		e.direct_step(1.0 / 30.0, Vector2(-1, 0))
	_check(not e.examining(), "Sem ferida ninguém para o round")
	var stopped := false
	for i in 30 * 60:
		_open(e, 0, 0.56, 0.9)
		e.direct_step(1.0 / 30.0, Vector2(-1, 0))
		if e.examining():
			stopped = true
			break
		if not e.round_live:
			break
	_check(stopped, "Sangue no olho por alguns segundos chama o médico no meio do round")
	if stopped:
		var at := e.t
		var found: Dictionary = e.doctor.call
		for i in 90:
			e.direct_step(1.0 / 30.0, Vector2(1, 0), "jab")
		_check(e.t == at, "O relógio fica parado durante o exame")
		_check(found.side == 0 and found.kind == "corte", "Ele olha quem está cortado")
		var answer := e.examined({"side": 0, "kind": "corte", "site": 0, "risk": 0.55, "text": "", "lamp": false, "chart": found.chart}, 1.0)
		_check(answer.answer == Doctor.GO and not e.examining() and not e.finished, "Liberado, a luta continua")
		_check(e.pos == "solto" and e.direct_range < -1.2, "Os dois recomeçam do meio, fora do alcance (%.2f)" % e.direct_range)
		var last: Dictionary = e.beats.back()
		_check(last.type == "medico" and last.shown and last.live and not last.stop, "O lance do exame sabe que a tela já mostrou")
		e.direct_step(1.0 / 30.0, Vector2.ZERO)
		_check(e.t > at, "O relógio volta a correr")
		for i in 30 * 60:
			_open(e, 0, 0.60, 0.9)
			e.direct_step(1.0 / 30.0, Vector2(-1, 0))
			if e.examining() or not e.round_live:
				break
		_check(not e.examining(), "Só uma parada médica por round")
	# A parada.
	var stop := _engine(5)
	stop.begin_round()
	stop.set_control(1)
	stop.doctor.hands_on = true
	stop.direct_step(1.0 / 30.0, Vector2.ZERO)
	stop.doctor.call = {"side": 1, "kind": "olho", "site": 0, "risk": 1.3, "text": "", "lamp": true, "chart": Doctor.athlete(stop, 1)}
	var over := stop.examined(stop.doctor.call, 0.2)
	_check(over.answer == Doctor.STOP and stop.finished and int(stop.result.winner) == 0 and stop.result.method == "TKO", "Quem não pode seguir perde por nocaute técnico")
	_check(String(stop.result.detail).begins_with("interrupção médica") and bool(stop.beats.back().medical), "O cartão diz que foi o médico")
	stop.direct_step(1.0 / 30.0, Vector2.ZERO)
	_check(not stop.round_live, "O round fecha depois da parada")
	# Entre os rounds, sem tela: o exame sai na hora. Com tela: espera por ela.
	for shown: bool in [false, true]:
		var k := _engine(6)
		k.begin_round()
		k.set_control(0)
		k.doctor.hands_on = shown
		k.t = k.round_s - 0.01
		k.direct_step(1.0 / 30.0, Vector2.ZERO)
		_open(k, 1, 0.84, 0.3)
		k.between_rounds()
		if shown:
			_check(k.doctor.notes.is_empty() and k.doctor.rounds(k) and not k.doctor.due[1].is_empty(), "Com a tela no comando, o médico espera o trabalho do canto")
			var before := float(k.doctor.due[1].risk)
			k.apply_corner(1)
			k.doctor.rounds(k)
			_check(k.doctor.due[1].is_empty() or float(k.doctor.due[1].risk) <= before, "O canto não piora o que ele vê")
		else:
			_check(k.doctor.notes.size() == 1 and int(k.doctor.notes[0].side) == 1, "Sem tela, o exame acontece sozinho no intervalo")


# --- O boxe -------------------------------------------------------------------------------

func _boxers(number: int) -> Array:
	var w := GameWorld.new()
	w.rng.seed = number
	return [FighterGenerator.make(w, "M77", 70.0, 26, false, "BRA", "boxe"), FighterGenerator.make(w, "M77", 70.0, 26, false, "USA", "boxe")]


func _fight(pair: Array, number: int, played := []) -> RefCounted:
	var m := Match.new()
	m.setup(pair[0], pair[1], 6, number, {"corner": true, "pro": true, "played": played})
	return m


## Um round jogado de mentira, com esta ferida no boxeador `side`.
func _record(m: RefCounted, side: int, deep: float, wet: float, swell: float, kd := 0) -> Dictionary:
	var rec := {"t": 180.0, "s": [], "b": [], "stop": {}}
	for i in 2:
		var body := []
		for key: String in Bout.BODY:
			body.append(snappedf(float(m.boxer(i).get(key)), 0.0001))
		for n in 12:
			body.append(0.0)
		if i == side:
			body[Bout.BODY.find("swell")] = swell
			body[Bout.BODY.find("cut")] = deep
			body[Bout.BODY.find("active")] = wet
			body[12] = 0.6
			body[13] = 0.7
			body[16] = deep
			body[20] = wet
		body.append(0)
		body.append(0)
		rec.b.append(body)
		var stats := {}
		for key: String in ["thrown", "landed", "kd", "clean", "power", "pressure", "counters", "blocked", "body"]:
			stats[key] = 0 if key != "power" else 0.0
		stats.thrown = 40
		stats.landed = 12 + i
		stats.kd = kd if i != side else 0
		rec.s.append(stats)
	return rec


func _ring() -> void:
	var pair := _boxers(21)
	var m := _fight(pair, 909)
	var orders: Array = m.open_round("equilibrado", "equilibrado")
	m.write(1, _record(m, 0, 0.60, 0.7, 0.3))
	_check(Bout.valid(m.record(1)), "O round de prova é um registro válido")
	m.play_round(orders, m.record(1))
	var e := Bout.engine(m, pair[0], pair[1], 2, 1)
	_check(e.doctor != null and e.doctor.sport == "boxe", "O ringue tem médico desde o começo")
	# O rosto que o médico vê é o que o boxeador leva para o round.
	for job: String in ["folego", "gelo", "corte"]:
		for care: Array in [[], _care()]:
			var twin := _fight(pair, 909)
			twin.open_round("equilibrado", "equilibrado")
			twin.write(1, m.record(1))
			twin.play_round(orders, twin.record(1))
			var seen: Dictionary = twin.boxer(0).mended(job, care)
			if not care.is_empty():
				twin.write(2, {"care": care})
			twin.open_round("equilibrado|movel|regular|" + job, "")
			var b: RefCounted = twin.boxer(0)
			var gap := absf(float(seen.swell) - b.swell)
			for site in 4:
				gap = maxf(gap, maxf(absf(seen.flows[site] - b.flows[site]), absf(seen.sites[site] - b.sites[site])))
			_check(gap < 0.0005, "Ele vê o rosto do próximo round (%s, %s): %.4f" % [job, "mão" if not care.is_empty() else "equipe", gap])
	var raw: Array = Bout.called(m, e.doctor, "folego", [])
	var dry: Array = Bout.called(m, e.doctor, "corte", _care())
	_check(raw.size() == 1 and int(raw[0].side) == 0, "O corte fundo leva o médico ao canto")
	_check(dry.is_empty() or float(dry[0].risk) < float(raw[0].risk), "A mão do cutman baixa o risco (%.2f para %.2f)" % [raw[0].risk, dry[0].risk if not dry.is_empty() else 0.0])
	# O fim no intervalo.
	var sheet: Dictionary = m.halt(0, "olho")
	_check(int(m.result.winner) == 1 and m.result.method == "TKO" and m.result.medical and int(m.result.round) == 1, "Quem não volta do banco perde por nocaute técnico no round que passou")
	_check(m.result.time == 180.0 and int(m.result.cards[0][0]) + int(m.result.cards[0][1]) >= 17, "O round completo entra nos cartões")
	var tail: Array = (sheet.beats as Array).slice(-3).map(func(b: Dictionary): return b.type)
	_check(tail == ["fim_round", "medico", "fim"] and sheet.end, "A noite segue do gongo ao médico e ao fim (%s)" % str(tail))
	_check(m.halt(1, "corte").is_empty() and m.run_round().is_empty(), "A luta acaba uma vez só")
	var rec: Dictionary = m.record(1)
	_check(Bout.valid(rec), "O registro com a parada é válido")
	for bad: Dictionary in [{"out": 2}, {"out": "0"}, {"why": "sorte"}]:
		_check(not Bout.valid(rec.merged(bad, true)), "Registro torto é recusado: %s" % str(bad))
	# A carreira vai para o arquivo em binário, que não perde casa decimal.
	var saved: Array = bytes_to_var(var_to_bytes(m.played))
	var again := _fight(pair, 909, saved)
	var back: Dictionary = again.run_round("equilibrado", "equilibrado")
	_check(again.result == m.result, "Recarregada do arquivo, a luta é a mesma")
	_check((back.beats as Array).slice(-3).map(func(b: Dictionary): return b.type) == tail, "A reprise mostra a mesma parada")
	_check(_fight(pair, 909).halt(0, "corte").is_empty(), "Luta sem round jogado não chama o médico")
	# Duas quedas: o médico quer ver os olhos.
	var k := _fight(pair, 911)
	var ordered: Array = k.open_round("equilibrado", "equilibrado")
	k.write(1, _record(k, 1, 0.0, 0.0, 0.2, 2))
	k.play_round(ordered, k.record(1))
	var eyes: Array = Bout.called(k, e.doctor, "folego", [])
	_check(eyes.size() == 1 and eyes[0].kind == "cabeca" and eyes[0].lamp and int(eyes[0].side) == 1, "Dois knockdowns levam a lanterna ao canto do rival")


## O cuidado de uma mão boa no supercílio.
func _care() -> Array:
	var c := Match.Cutman.new()
	c.setup(0.3, [0.6, 0.7, 0.0, 0.0], [0.6, 0.0, 0.0, 0.0], [0.7, 0.0, 0.0, 0.0], 0.6, 0.1)
	c.ice[0] = 0.8
	c.clot[0] = 1.0
	c.gel[0] = 0.7
	c.air = 0.5
	c.worked = true
	return c.care()


# --- Quem não joga ------------------------------------------------------------------------

func _far_away() -> void:
	# A conta da luta jogada não pode vazar para o mundo: o mesmo sorteio, com e sem o módulo na memória.
	var a := _engine(31, false)
	var b := _engine(31, false)
	a.run_all()
	b.run_all()
	_check(a.result == b.result and a.beats.size() == b.beats.size(), "A luta simulada continua igual a ela mesma")
	var boxed := _fight(_boxers(5), 77)
	boxed.run_all()
	_check(boxed.played.is_empty() and not boxed.result.is_empty(), "A noite de boxe simulada não passa pelo exame")
