extends SceneTree
## A torcida responde à luta: vaia a parada, comemora a boa, agita-se no susto e julga cada round e o resultado.
##   godot --headless --path . --script res://tools/humor_torcida_probe.gd [-- --medir=8]
## Com --medir joga lutas inteiras do motor e conta o que a casa fez em cada uma, para afinar os limites.

var _bad := 0
var _seen := 0
var _w := GameWorld.new()


func _ok(good: bool, what: String) -> void:
	_seen += 1
	if not good:
		_bad += 1
		printerr("FALHA: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--medir="):
			for s in int(a.get_slice("=", 1)):
				_measure(s + 1)
			quit(0)
			return
	_boring()
	_tied()
	_brawl()
	_scares()
	_verdicts()
	_real()
	print("Humor da torcida — %d verificações, %d falhas." % [_seen, _bad])
	quit(int(_bad > 0))


func _stage(from := ["BRA", "USA"], where := "USA") -> FightStage2D:
	var fa := FighterGenerator.make(_w, "M77", 74.0, 0, false, from[0])
	var fb := FighterGenerator.make(_w, "M77", 72.0, 0, false, from[1])
	var st := FightStage2D.new()
	st.setup(_w, fa, fb)
	st.bout_info = {"event": "CagePulse 1", "nation": where}
	st.intro = false
	st.rock = [0.0, 0.0]
	st.event_shown.emit({"type": "round", "n": 1, "side": -1})
	return st


## Passa `secs` segundos com um lance `b` a cada `each` (0 = nenhum).
func _pass(st: FightStage2D, secs: float, each := 0.0, b := {}) -> void:
	var left := each
	for i in ceili(secs * 10.0):
		left -= 0.1
		if each > 0.0 and left <= 0.0:
			left = each
			st.event_shown.emit(b)
		st.mood.tick(0.1)
		st._rt += 0.1


func _did(st: FightStage2D, what: String) -> int:
	return int(st.mood.told.get(what, 0))


func _boring() -> void:
	var st := _stage()
	_pass(st, 25.0)
	_ok(_did(st, "vaia") == 0, "vinte e cinco segundos de estudo não são vaiados")
	_pass(st, 40.0)
	var n := _did(st, "vaia")
	_ok(n >= 2 and n <= 3, "um minuto parado é vaiado, sem virar laço (%d)" % n)
	_ok(st._rt < st.boo_until + 14.0, "a arquibancada vaia também na imagem")
	_ok(st.mood.level(0.0) < 0.12, "o burburinho murcha (%.2f)" % st.mood.level(0.0))
	st.event_shown.emit({"type": "queda", "ok": true, "side": 0})
	_ok(_did(st, "alivio") == 1 and st.mood.boos == 0, "quando alguém age, a casa responde e para de vaiar")
	st.mood.bell()
	_ok(_did(st, "round_ruim") == 1, "o round parado acaba em vaia")
	st.free()


func _tied() -> void:
	var st := _stage()
	st.st["pos"] = "clinch"
	_pass(st, 29.0)
	_ok(_did(st, "vaia") == 1, "amarrado na grade, a paciência é mais curta")
	st.free()


func _brawl() -> void:
	var st := _stage()
	_pass(st, 60.0, 1.6, {"type": "golpe", "k": "direto", "hit": true, "dmg": 0.5, "side": 0})
	_ok(_did(st, "vaia") == 0, "troca franca não é vaiada")
	_ok(_did(st, "troca") >= 2 and _did(st, "troca") <= 6, "a casa comemora a troca (%d)" % _did(st, "troca"))
	_ok(st.mood.level(0.0) > 0.4, "o burburinho fica alto entre um golpe e outro (%.2f)" % st.mood.level(0.0))
	st.mood.bell()
	_ok(_did(st, "round_bom") == 1, "o round bom acaba com a casa de pé")
	st.free()


func _scares() -> void:
	for home: bool in [false, true]:
		var st := _stage(["BRA", "USA"], "BRA" if home else "JPN")
		_pass(st, 5.0)
		st.rock = [0.7, 0.0]
		_pass(st, 1.0)
		_ok(_did(st, "susto") == int(home) and _did(st, "balancou") == int(not home), "cambaleio: susto se for o da casa, grito se não for")
		st.event_shown.emit({"type": "fin", "lock": true, "side": 1})
		_pass(st, 4.0)
		st.event_shown.emit({"type": "aperta", "side": 1})
		_ok(_did(st, "encaixe") >= 1, "finalização encaixada agita a casa")
		st.free()
	var cold := _stage()
	cold._between = true
	_pass(cold, 60.0)
	_ok(cold.mood.told.is_empty(), "no intervalo ninguém vaia")
	cold.free()


func _verdicts() -> void:
	for good: bool in [false, true]:
		var st := _stage()
		for r in 3:
			st.event_shown.emit({"type": "round", "n": r + 1, "side": -1})
			_pass(st, 40.0, 1.5 if good else 12.0, {"type": "golpe", "k": "direto", "hit": true, "dmg": 0.5, "side": r % 2})
			st.mood.bell()
		_ok(st.mood.notes.size() == 3, "três rounds, três notas (%d)" % st.mood.notes.size())
		st.mood.verdict()
		_ok(_did(st, "resultado_bom" if good else "resultado_ruim") == 1, "a leitura ouve %s" % ("a ovação" if good else "a vaia"))
		st.free()


## Lutas do motor: nem toda luta é vaiada, nem toda é ovacionada.
func _real() -> void:
	var notes: Array[float] = []
	for s in 10:
		notes.append_array(_measure(s + 1).notes)
	var low := 0
	var high := 0
	for n in notes:
		low += int(n < FightStage2D.CrowdMood.DULL)
		high += int(n > FightStage2D.CrowdMood.GREAT)
	_ok(notes.size() >= 8 and low < notes.size() * 0.5 and high < notes.size() * 0.6, "as lutas do motor se dividem: %d rounds, %d vaiados, %d ovacionados" % [notes.size(), low, high])


func _measure(seed_v: int) -> Dictionary:
	_w.rng.seed = seed_v
	var styles := ["boxe", "wrestling", "bjj", "muay_thai"]
	var fa := FighterGenerator.make(_w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(_w, "M77", 74.0, 0, false, "USA")
	fa.base = styles[seed_v % 4]
	fb.base = styles[(seed_v / 2) % 4]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	# Só o relógio da luta: cada lance chega à casa na hora dele, sem animar ninguém.
	var st := FightStage2D.new()
	st.setup(_w, fa, fb)
	st.bout_info = {"event": "CagePulse 1", "nation": "BRA"}
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.intro = false
	var bi := 0
	while not e.finished:
		e.begin_round()
		st._ended = false
		var clock := 0.0
		while clock < FightEngine.ROUND_S + 1.0:
			clock += 0.2
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				var b: Dictionary = e.beats[bi]
				bi += 1
				st.st["pos"] = String(b.get("pos", "solto"))
				if b.has("rock"):
					st.rock = (b.rock as Array).duplicate()
				if b.type == "fim":
					st._ended = true
				st.event_shown.emit(b)
			st._rt += 0.2
			st.mood.tick(0.2)
			if e.finished and bi >= e.beats.size():
				break
		if not e.finished or e.result.get("method", "") == "DEC":
			st.mood.bell()
		if e.finished or e.round_no >= e.rounds:
			break
		e.between_rounds()
		for i in 2:
			e.apply_corner(i)
	var out := {"notes": st.mood.notes.duplicate(), "told": st.mood.told.duplicate()}
	print("luta %d %s x %s: %s  notas %s  casa %s" % [seed_v, fa.base, fb.base, e.result.get("method", "?"), out.notes.map(func(n: float): return snappedf(n, 0.1)), out.told])
	st.free()
	return out
