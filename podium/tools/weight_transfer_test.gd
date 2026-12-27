extends Node
## Exercita a transição entre deslocamento frontal, corte, corrida de
## costas e freada em três taxas de atualização, com o esqueleto real.
## bash tools/run.sh weight_transfer_test

const Bn := preload("res://scripts/athlete/bones.gd")
const ROUTE := [Vector3(0, 0, 6.2), Vector3(3.6, 0, 2.0), Vector3(-4.5, 0, 0.5),
	Vector3(0, 0, -2.4), Vector3.ZERO, Vector3(0, 0, 4.8), Vector3.ZERO]
var failures := 0


func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	for rate: int in [30, 60, 120]:
		for sex: String in ["m", "f"]:
			seed(880)
			Athlete.rv.seed = 880
			var a := Athlete.create({"sexo": sex, "altura": 1.89 if sex == "m" else 1.62},
				{"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3})
			add_child(a)
			a.set_process(false)
			_course(a, rate, sex)
			_pivot(a, rate)
			_twist(a, rate)
			a.free()
	print("Transferência de peso · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


func _course(a: Athlete, rate: int, sex: String) -> void:
	var dt := 1.0 / float(rate)
	var v := Vector3.ZERO
	var last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var was := [false, false]
	var count := 0
	var slip := 0.0
	var pushes := 0
	var worst := 0.0
	for target: Vector3 in ROUTE:
		for frame in rate:
			v = v.move_toward(target, 13.5 * dt)
			a.position += v * dt
			a.drive(v, target)
			a.advance(dt)
			for s in 2:
				var foot := a.bone_pos(28 + s)
				if not foot.is_finite():
					failures += 1
					return
				if a._heel_roll[s] > 0.02:
					pushes += 1
				if was[s] and a._lk_on[s]:
					var step := foot - last[s]
					var travel := Vector2(step.x, step.z).length()
					slip += travel
					worst = maxf(worst, travel)
					count += 1
				was[s] = a._lk_on[s]
				last[s] = foot
	var mean := slip / (dt * maxi(1, count))
	print("%s %d Hz · %d apoios, %d impulsões, %.3f m/s, deslocamento máximo %.3f m" % [sex, rate, count, pushes, mean, worst])
	if count < rate or pushes == 0 or mean > 0.12 or worst > 0.080:
		failures += 1


## Ao girar o calcanhar, o ponto de apoio continua centrado na ponta,
## independentemente das proporções do atleta e da orientação do pé.
func _pivot(a: Athlete, rate: int) -> void:
	var poses := a.fk(a.pose.hip * a.hip_h, a.pose.q[0])
	var q: Array[Quaternion] = poses.Q
	var p: PackedVector3Array = poses.P
	for s in 2:
		a._lk_on[s] = true
		var k := Bn.COXA_E if s == 0 else Bn.COXA_D
		var toe := 28 + s
		var d := (a.gp[toe] as Vector3) - (a.gp[k + 2] as Vector3)
		var goal := p[k] + Vector3.DOWN * (float(a.body.L.leg) + 0.012)
		q[k + 2] = Quaternion(Vector3.UP, 0.36 if s == 0 else -0.36)
		var point := goal + q[k + 2] * d
		var corrected := a._roll_over(s, k, toe, goal, q, p, 1.0 / float(rate))
		if corrected.y <= goal.y or point.distance_to(corrected + q[k + 2] * d) > 0.00001:
			failures += 1


## Pede a volta completa de uma palma no mesmo ponto. A antiga divisão
## de ±π fazia o antebraço inverter o giro em um único quadro.
func _twist(a: Athlete, rate: int) -> void:
	var dt := 1.0 / float(rate)
	a._adt = dt
	var arm := Bn.BRACO_D
	var fore := arm + 1
	var worst := 0.0
	var error := 0.0
	var base := a.fk(a.pose.hip * a.hip_h, a.pose.q[0])
	var target := (base.P[arm] as Vector3) + Vector3(-0.20, -0.24, 0.28)
	for frame in 2 * rate:
		var t := clampf(float(frame) / rate - 0.5, 0.0, 1.0)
		var g := {"pos": target, "polo": Vector3(-0.7, -0.4, -0.2), "bounded": true,
			"dedos": Vector3.BACK, "palma": Vector3.DOWN.rotated(Vector3.BACK, t * TAU), "palma_no_alvo": false}
		var f := a.fk(a.pose.hip * a.hip_h, a.pose.q[0])
		var old := a.sk.get_bone_pose_rotation(fore)
		a._limb(arm, g, 1.0, f.Q, f.P, true, false, true)
		for b in range(arm, arm + 3):
			a.sk.set_bone_pose_rotation(b, a.pose.q[b])
		if t > 0.0:
			worst = maxf(worst, old.angle_to(a.pose.q[fore]) / dt)
			var final := a.fk(a.pose.hip * a.hip_h, a.pose.q[0])
			error = maxf(error, target.distance_to(final.P[arm + 2]))
	print("Pronação até %.2f rad/s, desvio do punho %.3f mm" % [worst, 1000.0 * error])
	if worst > 15.1 or worst < 1.0 or error > 0.002:
		failures += 1
