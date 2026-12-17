extends "res://tools/fight_strip.gd"
## godot --headless --path . --script res://tools/limb_probe.gd
## A dobra é medida na junta projetada, depois da IK, dos apoios e da
## correção de altura. O sinal anatômico independe do lado do atleta.

const SERIES := ["troca", "clinch", "chao", "ko", "trans", "golpes2", "golpes3"]
const STEP := 1.0 / 60.0

var _errors := 0
var _frames := 0
var _worst := 0.0


func _error_at(label: String) -> void:
	_errors += 1
	if _errors <= 12:
		printerr(label)


func _limbs(rig: Rig2D, last: Dictionary, label: String) -> void:
	var j := rig.joints(300.0, 600.0, 40.0)
	if last.get("dir", rig.dir) != rig.dir:
		last.clear() # A troca de lado espelha todas as coordenadas.
	last["dir"] = rig.dir
	for side: String in ["na", "fa", "nl", "fl"]:
		var arm := side.ends_with("a")
		var start: Vector2 = j[side + "_sh"] if arm else j.hip
		var mid: Vector2 = j[side + ("_el" if arm else "_kn")]
		var tip: Vector2 = j[side + ("_wr" if arm else "_an")]
		var a := (mid - start).normalized()
		var b := (tip - mid).normalized()
		if not a.is_normalized() or not b.is_normalized():
			_error_at("%s %s segmento degenerado" % [label, side])
			continue
		var angle := rad_to_deg(a.angle_to(b)) * rig.dir * (-1.0 if arm else 1.0)
		# Mantém os limites da regressão independentes do solver.
		if angle < -1.0 or angle > (153.1 if arm else 156.1):
			_error_at("%s %s dobra %.1f°" % [label, side, angle])
		if last.has(side):
			var prev: Array = last[side]
			var delta := rad_to_deg(maxf(absf(a.angle_to(prev[0])), absf(b.angle_to(prev[1]))))
			_worst = maxf(_worst, delta)
			if delta > 90.0:
				_error_at("%s %s giro %.1f° em um quadro" % [label, side, delta])
		last[side] = [a, b]


func _run_series(beats: Array, div: String, which: String) -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
	var b := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
	a.base = "boxe"
	b.base = "muay_thai"
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.size = Vector2(SW, SH)
	root.add_child(stage)
	await process_frame
	stage.set_process(false)
	for i in 50:
		stage._process(STEP)
	var last := [{}, {}]
	var after := 0.0
	var frame := 0
	while frame < 20000:
		if stage.idle():
			if beats.is_empty():
				after += STEP
				if after > 1.2:
					break
			elif beats[0].has("wait"):
				beats[0]["wait"] -= STEP
				if beats[0]["wait"] <= 0.0:
					beats.pop_front()
			else:
				stage.add_beat(beats.pop_front())
		# No replay a vinheta encobre o salto temporal entre tomadas.
		# Ainda se medem todas as dobras nos dois lados do corte.
		var take := stage.replay_take()
		var cut := stage.replay.has("pend")
		stage._process(STEP)
		if take != stage.replay_take() or (cut and not stage.replay.has("pend")):
			last = [{}, {}]
		for i in 2:
			_limbs(stage.rigs[i], last[i], "%s %s quadro %d atleta %d" % [which, div, frame, i])
		frame += 1
	if frame >= 20000:
		_error_at("%s %s não terminou" % [which, div])
	_frames += frame
	stage.queue_free()
	await process_frame


func _initialize() -> void:
	var cases := _cases()
	for which: String in SERIES:
		var beats: Array = cases.get(which, [])
		if beats.is_empty():
			_error_at("Série ausente " + which)
			continue
		for div: String in ["M77", "F57"]:
			await _run_series(beats.duplicate(true), div, which)
	print("Membros em %d quadros, giro máximo %.1f°, falhas %d" % [_frames, _worst, _errors])
	quit(0 if _errors == 0 and _frames > 0 else 1)
