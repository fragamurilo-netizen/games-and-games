extends Node
## Confere a cinemática real dos ossos, com as proporções do jogo.
## godot --headless --path . -- --tool=passos_test

const B = preload("res://scripts/actors/human_builder.gd")
const DT := 1.0 / 120.0
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", message)


func _run() -> void:
	var walker := Person.new()
	walker.state = Person.WALK
	_check(is_equal_approx(NpcBody.step_speed(walker, 0.65 * DT, DT), 0.65), "a passada não acompanhou o piso lento")
	_check(is_equal_approx(NpcBody.step_speed(walker, 4.0, DT), SimWorld.WALK), "um empurrão acelerou o passo")
	_check(is_zero_approx(NpcBody.step_speed(walker, 0.0, DT)), "andando sem sair do lugar")
	for body in [{"altura": 1.72, "idade": 30}, {"altura": 1.26, "idade": 8}, {"altura": 1.56, "idade": 74, "sexo": "f"}]:
		var j := B.proportions(body)
		var sk := B.make_skeleton(j)
		add_child(sk)
		var anim := HumanAnimator.new()
		anim.setup(sk, j, 278)
		for speed in [0.54, 1.25, 1.55, 2.55, 3.6, 4.4]:
			_gait(anim, "andar" if speed < 2.6 else "correr", speed)
		_gait(anim, "esgueirar", 0.87)
		_actions(anim)
		sk.free()
	for sample in [0, 3, 7]:
		var model := B.instantiate(preload("res://tools/preview_people.gd").PEOPLE[sample])
		add_child(model)
		for grade in [0.0, 0.16, -0.18]:
			_ramp(model, grade)
		_ramp(model, 0.12, true)
		model.free()
	print("passos_test: ", "ok" if _fails == 0 else "%d falha(s)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _gait(a: HumanAnimator, pose: String, speed: float) -> void:
	a.speed = speed
	a.lod = 0
	a.set_pose(pose, 0.01)
	# Mede a velocidade constante depois da aceleração. _ramp cobre a transição.
	for i in 48:
		a.update(DT)
	var min_y := INF
	var max_slip := 0.0
	var contact := 0
	var prev_on := false
	var prev_at := Vector3.ZERO
	var swing := 0.0
	var bob := 0.0
	var buffer := a._cur_rot
	var peak := 0.0
	var prev_rot := a.sk.get_bone_pose_rotation(B.CANELA_E)
	for i in 240:
		var old_root := a._cur_root
		a.update(DT)
		var rot := a.sk.get_bone_pose_rotation(B.CANELA_E)
		peak = maxf(peak, rad_to_deg(rot.angle_to(prev_rot)))
		prev_rot = rot
		var foot := a.sk.get_bone_global_pose(B.PE_E)
		var heel := foot * Vector3(0.0, -a._ankle, -0.029 * a.H)
		var toe := foot * Vector3(0.0, -a._ankle, 0.11 * a.H)
		var y := minf(toe.y, heel.y)
		min_y = minf(min_y, y)
		swing = maxf(swing, y)
		bob = maxf(bob, absf(a._cur_root.y - old_root.y))
		var on := a._phase > a._stance * 0.21 and a._phase < a._stance * 0.66
		if prev_on and on:
			var slip := foot.origin - prev_at + Vector3.BACK * DT * speed
			max_slip = maxf(max_slip, slip.length())
			contact += 1
		prev_at = foot.origin
		prev_on = on
	var tag := "%.2f m, %s a %.2f m/s" % [a.H, pose, speed]
	print("%s | sola mínima %.1f mm, elevação %.1f mm, deslize máximo %.2f mm, quadril %.2f mm/quadro, joelho %.2f°/quadro" % [tag, min_y * 1000, swing * 1000, max_slip * 1000, bob * 1000, peak])
	_check(min_y > -0.003 and min_y < 0.003, "%s, sola perdeu contato" % tag)
	_check(swing > 0.01, "%s, arrasta o pé" % tag)
	_check(max_slip < 0.002 and contact >= 6, "%s, desliza no apoio" % tag)
	_check(peak < 18.0 and bob < 0.025, "%s, mudança brusca na passada" % tag)
	_check(is_same(buffer, a._cur_rot) and buffer.size() == B.Bn.MAIN, "alocou outro vetor por quadro")


func _actions(a: HumanAnimator) -> void:
	a.speed = 0.0
	a.set_pose("escutar")
	var nod := 0.0
	for i in 180:
		a.update(DT)
		nod = maxf(nod, a.sk.get_bone_pose_rotation(B.CABECA).get_angle())
	_check(nod > 0.09 and a._jaw == 0.0, "ouvinte não sinalizou que está escutando")
	a.set_pose("em_pe_falando")
	var voice := 0.0
	var gesture := 0.0
	for i in 180:
		a.update(DT)
		voice = maxf(voice, a._jaw)
		gesture = maxf(gesture, a.sk.get_bone_pose_rotation(B.MAO_E).get_angle())
	_check(voice > 2.0 and gesture > 0.1, "fala sem articulação ou gesto")
	a.lod = 3
	a.set_pose("andar")
	var phase := a._phase
	var expected := phase
	for i in 100:
		a.speed = 0.8 + i * 0.018
		a.update(DT)
		expected = fposmod(expected + DT * a.speed / a._stride, 1.0)
	_check(is_equal_approx(a._phase, expected), "o LOD perdeu distância da passada")
	_check(a._jaw == 0.0, "fala congelou ao se afastar")
	a.lod = 0
	a.speed = 0.0
	a.play_action("soco")
	for i in 30:
		a.update(DT)
	var finger := B.Bn.finger(1, 2, 1)
	_check(a.sk.get_bone_pose_rotation(finger).get_angle() > 0.9, "punho não fechou")
	a.set_pose("em_pe")
	for i in 90:
		a.update(DT)
	_check(a.sk.get_bone_pose_rotation(finger).get_angle() < 0.01, "punho não abriu")
	var rag: Array = []
	rag.resize(B.Bn.TOTAL)
	rag.fill(Quaternion.IDENTITY)
	a.set_pose_from("caido", rag, Vector3.ZERO)
	for pose in ["caido", "levantar_costas", "levantar_brucos", "sentado", "pedalar", "em_pe"]:
		a.set_pose(pose)
		for i in 45:
			a.update(1.0 / 20.0)
		_check(a.sk.get_bone_global_pose(B.CABECA).is_finite(), "posição inválida em " + pose)


## Sobe ou desce em diagonal. Acelera até correr e volta a andar sem
## perder a fase de apoio. Mede ambos os pés no plano da ladeira.
func _ramp(model: Node3D, grade: float, flee := false) -> void:
	model.rotation.y = 0.79
	model.position = Vector3.ZERO
	var a := HumanAnimator.new()
	a.setup(model.get_node("esqueleto"), model.get_meta("j"), 467)
	var direction := model.basis.z
	var low := 0.0
	var error := 0.0
	var peak := 0.0
	var prev := Quaternion.IDENTITY
	var steps := 0
	for i in 420:
		var t := i * DT
		a.speed = 1.5 + 2.7 * (smoothstep(0.5, 1.6, t) - smoothstep(1.9, 3.0, t))
		if flee:
			a.speed = SimWorld.RUN if i >= 106 and i < 238 else SimWorld.WALK
		a.set_pose("correr" if a.speed > 2.6 else "andar", 0.3)
		model.position += (direction + Vector3.UP * grade) * a.speed * DT
		a.update(DT)
		var knee := a.sk.get_bone_pose_rotation(B.CANELA_E)
		if i >= 60:
			peak = maxf(peak, rad_to_deg(knee.angle_to(prev)))
			for bone in [B.PE_E, B.PE_D]:
				var foot := a.sk.get_bone_global_pose(bone)
				var heel := foot * Vector3(0.0, -a._ankle, -0.029 * a.H)
				var toe := foot * Vector3(0.0, -a._ankle, 0.11 * a.H)
				var h := minf(heel.y - grade * heel.z, toe.y - grade * toe.z)
				low = minf(low, h)
				var phase := fposmod(a._phase + (0.5 if bone == B.PE_D else 0.0), 1.0)
				if phase < a._stance:
					error = maxf(error, absf(h))
					steps += 1
		prev = knee
	var label := "HM08 %.2f m, rampa %.0f%%" % [a.H, grade * 100.0]
	if flee:
		label += ", fuga"
	print("%s | apoio %.1f mm, sola mínima %.1f mm, joelho %.2f°/quadro" % [label, error * 1000, low * 1000, peak])
	_check(steps > 120 and low > -0.003 and error < 0.003, label + ", perdeu contato na transição")
	_check(peak < 18.0, label + ", salto no joelho durante a transição")
