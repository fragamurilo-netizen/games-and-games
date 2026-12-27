extends Node
## A amplitude física não deve depender do relógio da tela.
## bash tools/run.sh muscle_motion_test
const Bn := preload("res://scripts/athlete/bones.gd")
var failures := 0


func _ready() -> void:
	seed(880)
	AthleteBody.warm_up()
	for id: String in ["fut_m", "basq_f"]:
		var ev := Roster.event(id)
		var a := Cast.make(Roster.person(ev, "BRA", 6), ev.kit, false, 6)
		add_child(a)
		a.set_process(false)
		a._flex_on = true
		var low := INF
		var high := 0.0
		for hz in [24, 30, 60, 120]:
			a._mass_samples = 0
			var dt := 1.0 / float(hz)
			var sum := 0.0
			for i in 2 * hz:
				# Mesmo apoio vertical de 3 Hz. Aceleração máxima de 14,2 m/s².
				a.position.y = 0.04 * sin(3.0 * TAU * dt * i)
				a.moved(dt)
				if i >= hz:
					sum += a._limb_off.length_squared() * 0.25
			var rms := 1000.0 * sqrt(sum / hz)
			print("%s %d Hz · amplitude eficaz %.3f mm" % [id, hz, rms])
			low = minf(low, rms)
			high = maxf(high, rms)
			# Um salto na reprodução não é uma aterrissagem.
			a.position.y += 2.0
			a.moved(dt)
			if not a._limb_off.is_zero_approx() or not a._mass_offset.is_zero_approx():
				failures += 1
		if low < 0.15 or high > low * 1.18:
			failures += 1
		_trunk(a)
		a.free()
	print("Resposta muscular · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


## Ao virar na quadra a tensão é relativa ao quadril. O próprio teste
## não move os ossos durante a medição, nem muda a mão do implemento.
func _trunk(a: Athlete) -> void:
	var values := []
	a.sk.set_bone_pose_rotation(Bn.COLUNA, Quaternion.IDENTITY)
	a.sk.set_bone_pose_rotation(Bn.PEITO, Quaternion(Vector3.UP, 0.48))
	var palm := a.palm(0)
	var toe := a.bone_pos(Bn.DEDOS_PE_D)
	AthleteBody.flex(a.body, values, 0.0, 0.86)
	var load: Vector4 = values[10]
	if load.z < 0.60 or load.w < 0.25 or palm != a.palm(0) or toe != a.bone_pos(Bn.DEDOS_PE_D):
		failures += 1
	a.rotation.y += 1.4
	AthleteBody.flex(a.body, values, 1.0 / 60.0, 0.86)
	if not load.is_equal_approx(values[10]):
		failures += 1
	a.sk.set_bone_pose_rotation(Bn.PEITO, Quaternion(Vector3.UP, -0.48))
	AthleteBody.flex(a.body, values, 1.0 / 60.0, 0.86)
	if values[10].z >= load.z or values[10].z <= 0.0:
		failures += 1
	for i in 25:
		AthleteBody.flex(a.body, values, 1.0 / 60.0, 0.86)
	if values[10].z > -0.60:
		failures += 1
	print("Torção filtrada %.3f a %.3f" % [load.z, values[10].z])
