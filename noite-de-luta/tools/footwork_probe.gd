extends SceneTree
## godot --headless --path . --script res://tools/footwork_probe.gd
## Estressa a base de golpe, a freada e a volta em uma perna. Medições em
## unidades do palco (U), sem câmera, usando o mesmo percurso nos dois sentidos.

var support := 0
var slipping := 0
var moving := 0
var scraping := 0
var lone_steps := 0
var air_frames := 0
var max_drift := 0.0
var max_jump := 0.0
var max_floor := 0.0
var max_stretch := 0.0


func _drive(r: Rig2D, hz: int, one_foot: bool) -> void:
	var dt := 1.0 / hz
	var lead := r.lead() + "l"
	var rear := r.rear() + "l"
	r.plant = true
	r.px = 0.0
	r.pose = r.stance()
	r.free[lead] = one_foot
	r.slide_max = 1.2 if one_foot else 0.30
	if one_foot:
		r.pose[lead + "_h"] = 85.0
		r.pose[lead + "_k"] = 25.0
	r.reset_feet()
	var prev := r.joints(0.0, 0.0, 1.0)
	for i in hz * 3:
		var t := float(i + 1) * dt
		var phase := TAU * t / 1.5
		r.px = r.dir * (0.7 if one_foot else 1.1) * sin(phase)
		r.pose[rear + "_pivot"] = sin(phase) ** 2
		var old_n: bool = r._fstep.nl.is_empty()
		var old_f: bool = r._fstep.fl.is_empty()
		r.step_feet(dt)
		var j := r.joints(0.0, 0.0, 1.0)
		if one_foot:
			air_frames += 1
			if not r._fstep[rear].is_empty():
				lone_steps += 1
		for side: String in ["nl", "fl"]:
			if one_foot and side == lead:
				continue
			var hip: Vector2 = j.hip
			var kn: Vector2 = j[side + "_kn"]
			var an: Vector2 = j[side + "_an"]
			var toe: Vector2 = j[side + "_toe"]
			var old: Vector2 = prev[side + "_toe"]
			var uh: float = j.U
			max_stretch = maxf(max_stretch, maxf(absf(hip.distance_to(kn) - r.thigh_length * uh), absf(kn.distance_to(an) - r.shin_length * uh)))
			var drift := absf(toe.x - old.x)
			if (old_n if side == "nl" else old_f) and r._fstep[side].is_empty():
				support += 1
				max_drift = maxf(max_drift, drift)
				max_floor = maxf(max_floor, absf(toe.y))
				if drift > 0.002:
					slipping += 1
			if float(r.feet_up[side]) > 0.025:
				moving += 1
				if maxf(toe.y, an.y) >= -0.005:
					scraping += 1
			if hz == 60:
				max_jump = maxf(max_jump, drift)
		prev = j


## A câmera invertida troca o apoio e a trajetória sem tocar na base gravada.
func _replay(w: GameWorld) -> bool:
	var a := FighterGenerator.make(w, "M77", 72.0)
	var b := FighterGenerator.make(w, "M77", 72.0)
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	var r: Rig2D = stage.rigs[0]
	r.pose = r.stance()
	r.pose.nl_pivot = 0.54
	r.foot_pitch.nl = 0.10
	r.feet_tap.fl = 0.06
	var start := stage._frame(1.0 / 60.0)
	r.pose.nl_pivot = 0.76
	r.foot_pitch.nl = 0.04
	r.feet_tap.fl = 0.02
	var finish := stage._frame(1.0 / 60.0)
	stage._apply_frame(start, finish, 0.5, true)
	var mirrored := is_equal_approx(r.pose.fl_pivot, 0.65) and is_equal_approx(r.foot_pitch.fl, 0.07) and is_equal_approx(r.feet_tap.nl, 0.04)
	stage._apply_frame(start)
	var restored := is_equal_approx(r.pose.nl_pivot, 0.54) and is_equal_approx(r.foot_pitch.nl, 0.10) and is_equal_approx(r.feet_tap.fl, 0.06)
	stage.free()
	return mirrored and restored


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 238
	for div: String in ["M120", "F52"]:
		for style: String in ["boxe", "muay_thai", "karate", "wrestling"]:
			var f := FighterGenerator.make(w, div, 75.0)
			f.base = style
			f.base2 = ""
			f.southpaw = div == "F52"
			for face: float in [-1.0, 1.0]:
				for hz: int in [30, 60, 120]:
					var r := Rig2D.from_fighter(w, f, face)
					_drive(r, hz, false)
					_drive(r, hz, true)
	print("apoios=", support, " deslizes=", slipping, " deriva_max=", max_drift, " erro_solo=", max_floor)
	print("passo=", moving, " arrasto=", scraping, " apoio_unico=", air_frames, " sem_base=", lone_steps)
	print("pico_60hz=", max_jump, " erro_membros=", max_stretch)
	var replay_ok := _replay(w)
	print("replay_espelhado=", replay_ok)
	quit(int(not replay_ok or support < 10000 or moving < 1000 or slipping > 0 or scraping > 0 or lone_steps > 0 or max_floor > 0.002 or max_stretch > 0.002))
