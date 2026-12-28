extends Node
## Transições na pose que o esqueleto exibe, a 30, 60 e 120 Hz.
## bash tools/run.sh pose_continuity_test
const Bn := preload("res://scripts/athlete/bones.gd")
var failures := 0


func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	for hz: int in [30, 60, 120]:
		seed(512)
		Athlete.rv.seed = 512
		var a := Athlete.create({"sexo": "m", "altura": 1.80},
			{"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3})
		add_child(a)
		a.set_process(false)
		_guard(a, hz)
		_hop(a, hz)
		_base(a, hz)
		a.free()
	print("Continuidade da pose · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


## Liga e desliga a guarda sem um único quadro intermediário no comando.
## A mão precisa chegar à guarda, sair dela e, no fim, segurar um alvo
## firme no quadro em que ele é pedido, mesmo durante a transição.
func _guard(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	a.play("guarda", {"speed": 0.0, "blend": 0.0})
	for frame in hz:
		a.advance(dt)
	var low := a.bone_pos_local(Bn.MAO_E)
	var guard := a.bone_pos_local(Bn.CABECA) + Vector3(0.09, 0.02, 0.17)
	var high := low
	var peak := 0.0
	for frame in hz:
		if frame == 0:
			a.ik = {"mao_e": {"pos": guard, "w": 0.9}}
		if frame == hz / 2:
			high = a.bone_pos_local(Bn.MAO_E)
			a.ik.clear()
		var before := a.sk.get_bone_pose_rotation(Bn.BRACO_E)
		a.advance(dt)
		peak = maxf(peak, before.angle_to(a.sk.get_bone_pose_rotation(Bn.BRACO_E)) / dt)
	var release := low.distance_to(a.bone_pos_local(Bn.MAO_E))
	var target := a.bone_pos_local(Bn.BRACO_E) + Vector3(0.12, -0.15, 0.33)
	a.ik = {"mao_e": {"pos": guard, "w": 0.9}}
	a.advance(dt)
	a.ik = {"mao_e": {"pos": target}}
	a.advance(dt)
	var error := a.bone_pos_local(Bn.MAO_E).distance_to(target)
	a.ik.clear()
	print("%d Hz · guarda %.2f rad/s, percurso %.3f m, retorno %.3f m, pegada %.3f mm" % [hz, peak, low.distance_to(high), release, error * 1000.0])
	if peak > 32.0 or low.distance_to(high) < 0.08 or release > 0.035 or error > 0.001:
		failures += 1


## Troca curta entre corrida e salto. Depois de assentar, o corpo
## precisa alcançar a pose completa, inclusive a extensão do braço.
func _hop(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	a.play("corrida", {"blend": 0.0})
	for frame in hz:
		a.advance(dt)
	var key := {"al": Vector3(158, 18, 0), "el": 30.0, "spine": Vector3(50, -45, 0),
		"tl": Vector3(90, 2, 0), "kl": 24.0, "tr": Vector3(-25, 2, 0), "kr": 85.0}
	var bones := [Bn.BRACO_E, Bn.COXA_E, Bn.CANELA_D, Bn.PEITO]
	a.play_keys([[0.0, key], [0.5, key]], {"blend": 0.04})
	var peak := 0.0
	var torso := 0.0
	for frame in hz / 2:
		var last := a.pose.q.duplicate()
		a.advance(dt)
		for b: int in bones:
			var speed := (last[b] as Quaternion).angle_to(a.sk.get_bone_pose_rotation(b)) / dt
			peak = maxf(peak, speed)
			if b == Bn.PEITO:
				torso = maxf(torso, speed)
	var angle := Vector3.DOWN.angle_to(a.pose.q[Bn.BRACO_E] * Vector3.DOWN)
	print("%d Hz · salto %.2f rad/s, tronco %.2f rad/s, elevação %.1f°" % [hz, peak, torso, rad_to_deg(angle)])
	if peak > 36.0 or torso > 13.1 or angle < 2.35:
		failures += 1


## A origem da dupla e a do lutador podem diferir menos que um passo.
## O corpo fica no mesmo ponto ao separar os dois referenciais.
func _base(a: Athlete, hz: int) -> void:
	var dt := 1.0 / hz
	a.play("parado", {"blend": 0.0, "speed": 0.0})
	for frame in hz:
		a.advance(dt)
	var previous := a.bone_xf(Bn.RAIZ)
	a.muda_base(a.position + Vector3(0.24, 0.0, 0.08), 0.38)
	a.play("parado", {"blend": 0.32, "speed": 0.0})
	a.advance(dt)
	var current := a.bone_xf(Bn.RAIZ)
	var shift := previous.origin.distance_to(current.origin)
	var yaw := previous.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion())
	print("%d Hz · mudança de base %.1f mm, %.1f°" % [hz, shift * 1000.0, rad_to_deg(yaw)])
	if shift > 0.042 or yaw > 0.065:
		failures += 1
