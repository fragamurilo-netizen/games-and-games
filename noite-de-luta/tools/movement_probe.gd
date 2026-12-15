extends SceneTree
## godot --headless --path . --script res://tools/movement_probe.gd
## Entrada, freada e retorno em base, com troca do pé que conduz o passo.
## Mede a posição na lona antes da câmera, em U do palco.

var support := 0
var slipping := 0
var slide := 0.0
var hops := 0
var overlap := 0
var crossing := 0
var max_speed := 0.0
var max_floor := 0.0
var most_narrow := INF
var mesh_drift := 0.0
var mesh_total := 0.0
var rolls := 0
var steps := 0
var scrape := 0
var hover := 0
var lift := 0
var wrong_dir := 0
var backward_errors := 0
var lateral_steps := 0
var lateral_samples := 0
var lateral_drift := 0.0


func _drive(r: Rig2D, hz: int) -> void:
	var lead := r.lead() + "l"
	var rear := r.rear() + "l"
	var dt := 1.0 / hz
	r.plant = true
	r.pose = r.stance()
	r.reset_feet()
	var width := absf(float(r.feet[lead]) - float(r.feet[rear]))
	var prev := r.joints(0.0, 0.0, 1.0)
	var first := 0
	for i in hz * 6:
		var t := (i + 1) * dt
		var run := 3.7 * smoothstep(0.0, 0.88, t) - 5.8 * smoothstep(1.09, 2.48, t)
		run += 2.65 * smoothstep(2.83, 3.42, t) - 2.6 * smoothstep(3.45, 4.07, t)
		run += 2.05 * smoothstep(4.16, 4.65, t)
		r.px = r.dir * run
		var old := [r._fstep[lead].is_empty(), r._fstep[rear].is_empty()]
		r.step_feet(dt)
		var j := r.joints(0.0, 0.0, 1.0)
		if not r._fstep[lead].is_empty() and not r._fstep[rear].is_empty():
			overlap += 1
		if float(r.feet_up[lead]) > 0.008 and float(r.feet_up[rear]) > 0.008:
			hops += 1
		var base := (float(r.feet[lead]) - float(r.feet[rear])) * r.dir
		most_narrow = minf(most_narrow, base / width)
		if base < 0.27 * width:
			crossing += 1
		for side: String in [lead, rear]:
			var an: Vector2 = j[side + "_an"]
			var toe: Vector2 = j[side + "_toe"]
			var before: Vector2 = prev[side + "_toe"]
			var drift := absf(toe.x - before.x)
			max_speed = maxf(max_speed, drift * hz)
			var was_still: bool = old[0 if side == lead else 1]
			if was_still and r._fstep[side].is_empty():
				support += 1
				if drift > 0.002:
					slipping += 1
					slide += drift
				max_floor = maxf(max_floor, absf(toe.y))
				if absf(toe.y) > 0.002:
					hover += 1
			elif was_still:
				if first == 0 and side != lead:
					wrong_dir += 1
				first += 1
			if float(r.feet_up[side]) > 0.025:
				lift += 1
				if maxf(an.y, toe.y) >= -0.005:
					scrape += 1
		prev = j
	steps += r.steps_landed


## A guia do esqueleto pode estar parada enquanto a malha visível se move.
## Mede diretamente a bola do pé, com o calcanhar girando sobre ela.
func _pivot(r: Rig2D) -> void:
	var rear := r.rear() + "l"
	var lead := r.lead() + "l"
	r.plant = true
	r.pose = r.stance()
	r.free[lead] = true
	r.pose[lead + "_h"] = 87.0
	r.pose[lead + "_k"] = 33.0
	r.reset_feet()
	r._prep()
	r._ol = 0.75
	var first := 0.0
	for k in 61:
		var weight := smoothstep(0.0, 24.0, k) * (1.0 - smoothstep(36.0, 60.0, k))
		r.px = r.dir * 0.44 * weight
		r.pose[rear + "_pivot"] = weight
		r.pose["tw"] = 71.0 * weight
		r.step_feet(1.0 / 60.0)
		var j := r.joints(0.0, 0.0, 40.0)
		r._parts.clear()
		r._mp.clear()
		r._mc.clear()
		r._mu.clear()
		r._leg(j, rear, Vector2.ZERO, r.skin, 1.0, j.U)
		var ball := Rig2D._foot_surface(r._parts[rear + "p"], 0.54, 0.0) / 40.0
		if k == 0:
			first = ball.x
		mesh_drift = maxf(mesh_drift, absf(ball.x - first))
		mesh_total += absf(ball.x - first)
		rolls += 1


## Um recuo saindo de base estável deve começar pelo pé de trás.
func _retreat(r: Rig2D) -> void:
	r.plant = true
	r.pose = r.stance()
	r.reset_feet()
	for i in 36:
		r.px = -r.dir * 2.8 * smoothstep(0.0, 42.0, i)
		r.step_feet(1.0 / 60.0)
		if not r._fstep[r.rear() + "l"].is_empty():
			return
		if not r._fstep[r.lead() + "l"].is_empty():
			break
	backward_errors += 1


## Com o centro da câmera parado, a posição projetada de um metatarso
## em apoio deve continuar no mesmo ponto quando o corpo muda de plano.
func _circle(r: Rig2D) -> void:
	r.plant = true
	r.pose = r.stance()
	r.reset_feet()
	var lens := Vector3(2.6, 4.9, FightStage2D.CAM_D)
	var prev := {}
	for k in 181:
		var z := 1.13 * sin(k * TAU / 180.0)
		r.pose.orbit = z
		r.step_feet(1.0 / 60.0)
		var unit := 40.0 * lens.z / (lens.z - z)
		var ox := (40.0 - unit) * lens.x
		var j := r.joints(ox, (unit - 40.0) * lens.y, unit)
		r.project_feet(j, ox, unit, lens)
		for side: String in ["nl", "fl"]:
			if not r._fstep[side].is_empty():
				prev.erase(side)
				continue
			var toe: Vector2 = j[side + "_toe"]
			if prev.has(side):
				lateral_drift = maxf(lateral_drift, toe.distance_to(prev[side]) / 40.0)
				lateral_samples += 1
			prev[side] = toe
	lateral_steps += r.steps_landed


func _replay(w: GameWorld) -> bool:
	var stage := FightStage2D.new()
	stage.setup(w, FighterGenerator.make(w, "M77", 75.0), FighterGenerator.make(w, "M77", 75.0))
	var r: Rig2D = stage.rigs[0]
	r.pose.orbit = 0.24
	r.feet_depth.nl = 0.1
	r.feet_depth.fl = -0.2
	var a := stage._frame(1.0 / 60.0)
	r.feet_depth.nl = 0.4
	r.feet_depth.fl = -0.6
	var b := stage._frame(1.0 / 60.0)
	stage._apply_frame(a, b, 0.5, true)
	var ok := is_equal_approx(r.feet_depth.nl, 0.4) and is_equal_approx(r.feet_depth.fl, -0.25)
	for ft: Array in a.ft:
		ft.resize(12)
	stage._apply_frame(a)
	ok = ok and is_equal_approx(r.feet_depth.nl, 0.24) and is_equal_approx(r.feet_depth.fl, 0.24)
	stage.free()
	return ok


## A dupla entra na linha de fundo, inverte o passo lateral e sai
## para o centro. Medir o palco permite detectar trancos na passagem
## de um lance para outro que o teste isolado da perna não reproduz.
func _pressure(hz: int, ring: bool) -> bool:
	var world := GameWorld.new()
	world.rng.seed = 612
	var a := FighterGenerator.make(world, "M77", 78.0, 27, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 78.0, 27, false, "USA")
	a.base = "kickboxing"
	b.base = "muay_thai"
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.intro = false
	stage.ring = ring
	stage.st.merge({"space":0.45, "lane":0.23, "dist":1, "mover":0, "move":"cortar", "angle":-0.12}, true)
	var r: Rig2D = stage.rigs[1]
	var dt := 1.0 / hz
	var last := Vector2(r.px, 0.0)
	var velocity := Vector2.ZERO
	var peak := Vector2.ZERO
	var acceleration := Vector2.ZERO
	var edge := 0.0
	var contact := 1.0
	var left := INF
	var right := -INF
	var far := 0.0
	for tick in hz * 8:
		if tick == 2 * hz:
			stage.st.merge({"space":0.88, "lane":0.4, "dist":0, "cage":true}, true)
			stage._act = {"type":"move", "side":0, "b":{}, "p":0.0}
		elif tick == roundi(2.6 * hz):
			stage._act = {}
		elif tick == 3 * hz:
			stage.st.merge({"space":0.94, "lane":-0.47, "dist":2, "angle":-0.43}, true)
		elif tick == roundi(4.5 * hz):
			stage.st.merge({"space":0.86, "lane":0.5, "dist":1, "angle":-0.35, "move":"circular"}, true)
		elif tick == 6 * hz:
			stage.st.merge({"space":0.52, "lane":0.75, "angle":-0.44, "cage":false, "mover":1}, true)
			stage._act = {"type":"pausa", "side":0, "b":{}, "p":0.0}
		elif tick == roundi(6.5 * hz):
			stage._act = {}
		stage._time += dt
		stage._animate(dt)
		var point := Vector2(r.px, r.pose.orbit)
		var speed := (point - last) / dt
		peak = peak.max(speed.abs())
		acceleration = acceleration.max(((speed - velocity) / dt).abs())
		contact = minf(contact, r.support_factor())
		edge = maxf(edge, maxf(r.feet.nl, r.feet.fl))
		if stage.st.cage:
			left = minf(left, point.y)
			right = maxf(right, point.y)
			far = maxf(far, point.x)
		last = point
		velocity = speed
	var reverse := left < -0.55 and right > 0.25 and far > 12.0 and far - last.x > 2.5
	var smooth := peak.x < 7.0 and peak.y < 5.0 and acceleration.x < 43.0 and acceleration.y < 70.0
	var grounded := contact > 0.25 and edge < FightStage2D.ARENA and r.steps_landed > 20
	var valid := reverse and smooth and grounded
	print("%s %d Hz · velocidades %s · acelerações %s · apoio %.3f · borda %.3f · arco %.2f a %.2f · ok %s" %
		["Cordas" if ring else "Grade", hz, peak, acceleration, contact, edge, left, right, valid])
	stage.free()
	return valid


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 577
	for div: String in ["M120", "F52"]:
		for style: String in ["boxe", "muay_thai", "karate", "wrestling"]:
			var f := FighterGenerator.make(w, div, 75.0)
			f.base = style
			f.base2 = ""
			f.southpaw = div == "F52"
			for face: float in [-1.0, 1.0]:
				for hz: int in [30, 60, 120]:
					_drive(Rig2D.from_fighter(w, f, face), hz)
				_pivot(Rig2D.from_fighter(w, f, face))
				_retreat(Rig2D.from_fighter(w, f, face))
				_circle(Rig2D.from_fighter(w, f, face))
	print("apoios=", support, " deslizes=", slipping, " arrasto=", slide, " fora=", hover, " altura_max=", max_floor)
	print("passadas=", steps, " troca=", wrong_dir, " cruza=", crossing, " menor_base=", most_narrow, " pico=", max_speed)
	print("duplo=", overlap, " sem_apoio=", hops, " raspagem=", scrape, " no_ar=", lift)
	print("pivo=", rolls, " desvio_planta=", mesh_drift, " media=", mesh_total / maxf(1.0, rolls))
	var replay_ok := _replay(w)
	print("passos_laterais=", lateral_steps, " apoios_laterais=", lateral_samples, " deriva_lateral=", lateral_drift,
		" recuos_errados=", backward_errors, " replay=", replay_ok)
	var balance_ok := support > 15000 and steps >= 300 and lift >= 1000 and slipping == 0 and hover == 0 and scrape == 0
	var stride_ok := hops == 0 and overlap == 0 and crossing == 0 and most_narrow > 0.35 and max_speed < 25.0
	var turn_ok := wrong_dir == 0 and backward_errors == 0 and rolls > 900 and mesh_drift < 0.002
	var depth_ok := lateral_steps > 90 and lateral_samples > 1000 and lateral_drift < 0.001
	var pressure_ok := true
	var reduce := AppSettings.reduce_motion
	AppSettings.reduce_motion = false
	for hz: int in [30, 60, 120]:
		for ring in [false, true]:
			pressure_ok = _pressure(hz, ring) and pressure_ok
	AppSettings.reduce_motion = reduce
	quit(int(not (balance_ok and stride_ok and turn_ok and depth_ok and replay_ok and pressure_ok)))
