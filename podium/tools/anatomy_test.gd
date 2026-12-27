extends Node
## Geometria da mão, apoio pelo solado, pescoço e proteção no choque.
## bash tools/run.sh anatomy_test
const Bn := preload("res://scripts/athlete/bones.gd")
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		if bad < 10:
			print("FALHA ", what)


func _ready() -> void:
	seed(747)
	AthleteBody.warm_up()
	for id: String in ["100m", "100m_f"]:
		var ev := Roster.event(id)
		var a := Cast.make(Roster.person(ev, "BRA", 14), ev.kit, false, 216)
		add_child(a)
		a.set_process(false)
		_digits(a)
		_track(a)
		_impact(a)
		_walk(a)
		_replay(a)
		a.free()
	_fall()
	print("Anatomia: %d falhas" % bad)
	get_tree().quit(int(bad > 0))


func _digits(a: Athlete) -> void:
	var last := []
	for side in 2:
		var wrist := Bn.MAO_E if side == 0 else Bn.MAO_D
		var sign_x := 1 if side == 0 else -1
		var inv := a.bone_xf(wrist).affine_inverse()
		var mid := Bn.finger(sign_x, 2, 2)
		var little := Bn.finger(sign_x, 4, 2)
		var thumb := Bn.finger(sign_x, 0, 2)
		a._spread[side] = 1.0
		a._fingers(side, 0.0)
		var span := a.bone_pos(thumb).distance_to(a.bone_pos(little))
		AthleteBody.flex(a.body, last)
		var rest: float = last[6][side]
		a._spread[side] = 0.0
		a._fist[side] = 1.0
		a._fingers(side, 1.0)
		var tip := inv * a.bone_pos(thumb)
		var palm := inv * a.bone_pos(mid)
		AthleteBody.flex(a.body, last)
		check(last[6][side] > rest + 0.54, "os flexores não acompanharam a mão")
		check(a.bone_pos(thumb).distance_to(a.bone_pos(little)) < 0.77 * span, "oposição do polegar")
		check(tip.x * sign_x < palm.x * sign_x, "polegar preso dentro do punho")
		var z := INF
		for f in range(1, 5):
			var tip_z := (inv * a.bone_pos(Bn.finger(sign_x, f, 2))).z
			check(z - tip_z > 0.009, "dedos cruzados")
			z = tip_z
		a._fist[side] = 0.0
		a._fingers(side, 1.0)
		check(a.bone_pos(mid).distance_to(a.bone_xf(wrist) * palm) > 0.009, "sem espaço para o cabo")
		a._grip[side] = -1.0


func _track(a: Athlete) -> void:
	a.showcase()
	var speed := 0.0
	var prev := Quaternion.IDENTITY
	for i in 185:
		var center := a.bone_pos(Bn.CABECA)
		if i < 135:
			var goal := Vector3(2.0 if i < 45 else -2.0, 0.4, 2.0)
			a.look = center + (goal if i < 90 else Vector3.UP)
		else:
			a.look = center + Vector3.FORWARD
		a.advance(DT)
		var q := a.pose.q[Bn.PESCOCO] * a.pose.q[Bn.CABECA]
		if i > 0:
			speed = maxf(speed, q.angle_to(prev) / DT)
		if i in [44, 89]:
			var dir := a.bone_xf(Bn.CABECA).basis.z
			check(dir.angle_to((a.look as Vector3) - center) < 0.20, "não seguiu o alvo")
		check(q.is_finite() and q.angle_to(Quaternion.IDENTITY) < 1.42, "limite do pescoço")
		prev = q
	check(speed < 11.5 and a._look_l < 0.1, "transição do olhar")
	print("Giro máximo da cabeça %.2f rad/s" % speed)
	a.look = null


func _impact(a: Athlete) -> void:
	var m := Mover.new(a, Vector3.ZERO)
	for i in 60:
		m.step(DT)
		a.advance(DT)
	var start := a.bone_pos(Bn.RAIZ)
	var foot := a.bone_pos(Bn.DEDOS_PE_E)
	var dip := 0.0
	var slide := 0.0
	var guard := 0.0
	m.contact(Vector3(1.7, 0.0, 0.45), 0.38, -0.22)
	for i in 60:
		m.step(DT)
		a.advance(DT)
		dip = maxf(dip, start.y - a.bone_pos(Bn.RAIZ).y)
		slide = maxf(slide, a.bone_pos(Bn.DEDOS_PE_E).distance_to(foot))
		guard = maxf(guard, a._balance_hand.x - a._balance_hand.y)
	check(guard > 0.12 and dip > 0.025 and dip < 0.125, "absorção de impacto")
	check(slide < 0.006 and m.p.is_zero_approx(), "choque arrastou o apoio ou o jogador")


func _walk(a: Athlete) -> void:
	var lowest := INF
	var count := 0
	var peak := 0.0
	var unit := a.hip_h / 0.95
	for i in 150:
		a.position.z += DT * 1.4
		a.run_at(1.4)
		a.advance(DT)
		if i < 60:
			continue
		for s in 2:
			if not a._lk_on[s]:
				continue
			var ankle := Bn.PE_E if s == 0 else Bn.PE_D
			var ball := Bn.DEDOS_PE_E + s
			var heel := a.bone_xf(ankle) * Vector3(0, -(a.gp[ankle] as Vector3).y, -0.053 * unit)
			var tip := a.bone_xf(ball) * Vector3(0, -(a.gp[ball] as Vector3).y, 0.073 * unit)
			lowest = minf(lowest, minf(heel.y, tip.y))
			peak = maxf(peak, -a.pose.q[ball].get_euler().x)
			count += 1
	print("Solado estimado: %d apoios, mínimo %.2f mm, extensão máx. %.1f°" % [count, lowest * 1000, rad_to_deg(peak)])
	check(count > 30 and lowest > -0.008 and peak > 0.25 and peak < 0.94, "rolamento da sola")


## Na queda lateral, a inclinação do ator não pode inclinar a quadra.
func _fall() -> void:
	var ev := Roster.event("fut_f")
	var a := Cast.make(Roster.person(ev, "BRA", 19), ev.kit, false, 21)
	add_child(a)
	a.set_process(false)
	var m := Mover.new(a, Vector3.ZERO)
	m.inert = true
	var dt := 1.0 / 30.0
	for i in 90:
		if i == 30:
			m.contact(Vector3(1.7, 0, 0.45), 0.38, -0.22)
		if i == 60:
			m.go(Vector3(0, 0, 42), 5.7)
		m.step(dt)
		a.advance(dt)
	m.go(m.p, 0)
	m.body_fall(Vector3(2.1, 0, -2.85), 2.1)
	var low := INF
	var floor_t := 0.0
	for i in 90:
		m.step(dt)
		a.advance(dt)
		if a.fallen():
			floor_t += dt
			for s: int in [1, -1]:
				low = minf(low, a.bone_pos(Bn.finger(s, 2, 2)).y)
	check(floor_t > 0.5 and low >= -0.005 and not a.fallen(), "mãos no chão e recuperação")
	a.free()


## Mais de dez esqueletos. O ponteiro da prova fica na última pose
## enquanto o replay busca, interpola e volta ao quadro original.
func _replay(a: Athlete) -> void:
	var rec := Replay.new(a)
	rec._sks.resize(10)
	rec._sks.append(a.sk)
	var frames := []
	var midpoint: Array[Quaternion] = []
	for i in 3:
		var u := i * 0.5
		for s in 2:
			a._grip[s] = u
			a._spread[s] = 1.0 - u
			a._fist[s] = u
			a._point[s] = u * s
			a._fingers(s, u)
		if i == 1:
			for b in range(Bn.DEDOS_E, Bn.TOTAL):
				midpoint.append(a.sk.get_bone_pose_rotation(b))
		else:
			var frame := rec._grab()
			frame["t"] = u
			frames.append(frame)
	var clip := {"f": frames, "e": []}
	check(frames[0].hands.size() == 242 and frames[0].p[10].size() == 31, "tamanho do replay")
	var index := Bn.finger(-1, 1, 0)
	var live := a.sk.get_bone_pose_rotation(index)
	rec.begin(clip)
	rec.seek(clip, 0.5, 0.25, false)
	for b in range(Bn.DEDOS_E, Bn.TOTAL):
		check(a.sk.get_bone_pose_rotation(b).angle_to(midpoint[b - Bn.DEDOS_E]) < 0.006, "interpolação dos dedos")
	rec.seek(clip, 0.0, 0.25, false)
	check(a._point.y == 1.0, "replay alterou a mão da partida")
	rec.restore()
	check(live.is_equal_approx(a.sk.get_bone_pose_rotation(index)), "retorno sem perda")
	Replay.rec = null
