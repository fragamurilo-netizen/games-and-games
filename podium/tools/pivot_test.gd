extends Node
## Mede a meia-volta em marcação e o corte em corrida no Mover real.
## godot --headless --path . -- --tool=pivot_test

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _ready() -> void:
	AthleteBody.warm_up()
	Athlete.lod = false
	for rate: int in [30, 60, 120]:
		for sex: String in ["m", "f"]:
			Athlete.rv.seed = 880
			var a := Athlete.create({"sexo":sex, "altura":1.89 if sex == "m" else 1.62},
				{"top_sleeve":-1.0, "top_hem":-0.3, "bot_leg":0.3})
			add_child(a)
			a.set_process(false)
			pivot(a, rate, sex)
			cut(a, rate)
			a.free()
	print("Giro, corte e substituição · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


func pivot(a: Athlete, rate: int, sex: String) -> void:
	var dt := 1.0 / rate
	var m := Mover.new(a, Vector3.ZERO)
	m.inert = true
	m.stance = "marca"
	m.face = Vector3.BACK
	for frame in rate:
		m.step(dt)
		a.advance(dt)
	m.face = Vector3(0.01, 0, -4)
	var peak := 0.0
	var slip := 0.0
	var samples := 0
	var turn_time := 0.0
	var reverse := 0.0
	var max_twist := 0.0
	var last: Array[Vector3] = [a.bone_pos(28), a.bone_pos(29)]
	var planted := [false, false]
	for frame in rate:
		var old := m.yaw
		# Pequena oscilação do alvo atrás das costas.
		m.face.x = 0.01 if frame % 2 == 0 else -0.01
		m.step(dt)
		a.advance(dt)
		var angular := angle_difference(old, m.yaw) / dt
		peak = maxf(peak, absf(angular))
		reverse = maxf(reverse, -angular)
		if absf(angle_difference(m.yaw, PI)) > 0.07:
			turn_time += dt
		for side in 2:
			var toe := a.bone_pos(28 + side)
			var down := m.apoios.vivo and float(m.apoios.u[side]) < 0
			check(toe.is_finite(), "Pé inválido")
			if down:
				max_twist = maxf(max_twist, absf(angle_difference(m.apoios.rumo[side], m.yaw)))
				if planted[side]:
					var d := toe - last[side]
					slip += Vector2(d.x, d.z).length()
					samples += 1
			planted[side] = down
			last[side] = toe
	print("%s %d Hz · pico %.2f rad/s · volta %.3f s · apoio %.3f m/s · torção %.2f rad" %
		[sex, rate, peak, turn_time, slip / (dt * maxi(1, samples)), max_twist])
	check(samples >= rate / 2, "Poucos apoios na marcação")
	check(slip / (dt * maxi(1, samples)) < 0.17, "Deslize excessivo no giro")
	check(peak < 10.0 and reverse < 0.25, "Giro brusco ou invertido")
	check(turn_time > 0.31 and turn_time < 0.83, "Tempo da meia-volta")
	check(max_twist < 1.50, "Torção excessiva do apoio")
	m.contact(Vector3.RIGHT)
	m.leap(0.47, 0.32)
	m.body_fall(Vector3.LEFT)
	m.troca_corpo(a, Vector3(8, 0, 2))
	check(not m.apoios.vivo and m._j0 < 0 and m._fall_t < 0 and m._impact_t < 0, "Substituto herdou a ação de quem saiu")


func cut(a: Athlete, rate: int) -> void:
	var dt := 1.0 / rate
	var m := Mover.new(a, Vector3.ZERO)
	m.inert = true
	m.go(Vector3(0, 0, 40), 7.0)
	for frame in rate:
		m.step(dt, false)
	m.go(Vector3(-40, 0, 0), 7.0)
	var max_yaw := 0.0
	var top := 0.0
	for frame in rate * 2:
		var old := m.yaw
		m.step(dt, false)
		if m.v.length() > 5.0:
			max_yaw = maxf(max_yaw, absf(angle_difference(old, m.yaw)) / dt)
		top = maxf(top, m.v.length())
	check(top <= 7.05 and m.v.x < -6.0 and max_yaw < 6.5, "Corte em velocidade")
