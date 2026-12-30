extends Node
## Trajetória real das articulações, depois das correções de pele e de apoio.
## bash tools/run.sh limb_path_test
const Bn := preload("res://scripts/athlete/bones.gd")
const Throws := preload("res://scripts/sports/field_throw.gd")
var failures := 0


func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	for hz: int in [30, 60, 120]:
		seed(721)
		Athlete.rv.seed = 721
		var a := Athlete.create({"sexo": "f", "altura": 1.74},
			{"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3})
		add_child(a)
		a.set_process(false)
		_roll(a, hz)
		_throw(a, hz)
		_signal(a, hz)
		_cut(a, hz)
		_touch(a, hz)
		_swing(a, hz)
		a.free()
	print("Arcos de movimento · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


## A mão leva o implemento e o cotovelo não troca de lado junto à extensão.
func _throw(a: Athlete, hz: int) -> void:
	var sport := Throws.new()
	a.play_keys(sport._release_keys(a), {"blend": 0.0})
	sport.trail.free()
	sport.free()
	var dt := 1.0 / hz
	a.advance(dt)
	var start := a.palm(1)
	var distance := 0.0
	var speed := 0.0
	for i in hz / 2:
		var before := a.sk.get_bone_pose_rotation(Bn.ANTEBRACO_D)
		a.advance(dt)
		distance = maxf(distance, start.distance_to(a.palm(1)))
		speed = maxf(speed, before.angle_to(a.sk.get_bone_pose_rotation(Bn.ANTEBRACO_D)) / dt)
	print("%d Hz · peso, %.2f rad/s, palma percorreu %.2f m" % [hz, speed, distance])
	# a extensão do cotovelo de um arremessador passa de 28 rad/s; acima de 34 o braço estaria trocando de lado
	if not is_finite(speed) or speed > 34.0 or distance < 0.75:
		failures += 1


## Alterna as mãos e levanta a palma na direção oposta ao repouso.
func _signal(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	a.set_rig({"al":Vector3.ZERO, "ar":Vector3.ZERO, "el":15.0, "er":15.0}, 0.0)
	for side in 2:
		a.ik.clear()
		for i in hz / 2:
			a.advance(dt)
		var arm := Bn.BRACO_E if side == 0 else Bn.BRACO_D
		var sign_x := 1.0 if side == 0 else -1.0
		var target := a.bone_pos_local(arm) + Vector3(0.05 * sign_x, 0.46, 0.045)
		var key := "mao_e" if side == 0 else "mao_d"
		var speed := 0.0
		for i in hz / 2:
			var w := smoothstep(0.0, 0.32, dt * (i + 1))
			a.ik[key] = {"pos": target, "w": w, "polo": Vector3(0.8 * sign_x, -0.6, -0.3),
				"dedos": Vector3(0.1, 1.0, 0.12), "palma": Vector3.BACK}
			var before := a.sk.get_bone_pose_rotation(arm)
			a.advance(dt)
			speed = maxf(speed, before.angle_to(a.sk.get_bone_pose_rotation(arm)) / dt)
		var error := a.palm(side).distance_to(target)
		print("%d Hz · %s, braço %.2f rad/s, erro da palma %.2f mm" % [hz, key, speed, error * 1000.0])
		if not is_finite(speed) or speed > 24.0 or error > 0.003:
			failures += 1
	a.ik.clear()


## A inclinação acompanha a mudança de velocidade e volta ao repouso.
func _cut(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	for direction: float in [-1.0, 1.0]:
		var v := Vector3.ZERO
		var peak := 0.0
		for i in hz * 2:
			var target := Vector3.RIGHT * (4.0 * direction) if i >= hz / 2 and i < hz else Vector3.ZERO
			v = v.move_toward(target, dt * 11.0)
			a.position += v * dt
			a.drive(v, target)
			a.advance(dt)
			if i < hz:
				peak = maxf(peak, direction * a.manner._incline.x)
		var settled := a.manner._incline.length()
		print("%d Hz · corte %.0f, inclinação %.2f°, resto %.3f°" % [hz, direction, rad_to_deg(peak), rad_to_deg(settled)])
		if peak < 0.035 or peak > 0.17 or settled > 0.001:
			failures += 1


## O pé errado foi surpreendido com a bola no lado oposto da passada.
func _touch(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	var foot := a.bone_pos_local(Bn.PE_D)
	var target := Vector3(-0.11, 0.13, 0.38 if foot.z < 0.0 else -0.38)
	a.ik["pe_d"] = {"pos": target, "w": 0.94, "toque": true}
	var speed := 0.0
	for frame in hz / 5:
		a.advance(dt)
		var after := a.bone_pos_local(Bn.PE_D)
		speed = maxf(speed, foot.distance_to(after) / dt)
		foot = after
	a.ik.clear()
	var error := foot.distance_to(target)
	print("%d Hz · domínio, %.2f m/s, distância %.1f cm" % [hz, speed, error * 100.0])
	if not is_finite(speed) or speed > 22.0 or error > 0.12:
		failures += 1


## A cabeça da raquete percorre o arco todo, mesmo em câmera lenta.
## Plantar de costas para a rede não inverte o avanço da bacia.
func _swing(a: Athlete, hz: int) -> void:
	var dt := 0.387 / hz
	var last := Tenista.swing_time(0.12, true)
	var peak := 0.0
	for i in ceili(0.12 / dt):
		var lead := Tenista.swing_time(0.12 - (i + 1) * dt, true)
		peak = maxf(peak, last - lead)
		last = lead
	if peak > dt + 1e-6 or last > 1e-6 or Tenista.swing_time(-0.1, false) > 0.016:
		failures += 1
	var player := Tenista.new(a, 1)
	player.n = "esquerda"
	player.modo = "golpe"
	player.tc = -0.197
	a.rotation.y = 1.88
	a.hip_offset = Vector3(-0.109, -0.014, -0.116)
	var before := a.global_basis * a.hip_offset
	player._golpe(dt, Vector3.ZERO, 0.0, {})
	if before.distance_to(a.global_basis * a.hip_offset) > 0.001:
		failures += 1
	# A corrida já liberou a mão 344 ms após a rebatida. Ao parar,
	# a pose plantada não pode voltar a prender a palma ao alvo.
	player.bateu = true
	player.tc = 0.344
	player._maos_no_alvo({}, Transform3D.IDENTITY, 0.0, false)
	a.ik.clear()
	player._golpe(dt, Vector3.ZERO, 0.0, {})
	if a.ik.has("mao_d"):
		failures += 1
	player.bateu = false
	player.tc = -0.03
	player._golpe(dt, Vector3.ZERO, 0.0, {})
	if not a.ik.has("mao_d") or not is_equal_approx(a.ik["mao_d"]["w"], 1.0):
		failures += 1


## No rolamento, a mão se aproxima do ombro e o antebraço protege a cabeça.
func _roll(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	a.play("rolar", {"blend": 0.0, "speed": 1.15})
	var angle := 0.0
	for i in int(0.75 * hz):
		var before := a.sk.get_bone_pose_rotation(Bn.ANTEBRACO_E)
		a.advance(dt)
		if i > int(0.2 * hz):
			angle = maxf(angle, before.angle_to(a.sk.get_bone_pose_rotation(Bn.ANTEBRACO_E)))
	print("%d Hz · rolamento, maior giro do antebraço %.1f°" % [hz, rad_to_deg(angle)])
	if not is_finite(angle) or angle > deg_to_rad(60.0):
		failures += 1
