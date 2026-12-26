extends Node
## Variação atlética sem vantagem líquida, contração, passada e gestos.
## bash tools/run.sh effort_test

const DT := 1.0 / 60.0
const Bn = preload("res://scripts/athlete/bones.gd")
var bad := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		bad += 1
		if bad <= 10:
			print("FALHA ", label)


func _ready() -> void:
	seed(2091)
	_profiles()
	AthleteBody.warm_up()
	for id: String in ["100m", "100m_f"]:
		var ev := Roster.event(id)
		var p := Roster.person(ev, "BRA", 18)
		var a := Cast.make(p, ev.kit)
		add_child(a)
		a.set_process(false)
		_movement(a)
		_muscle(a)
		_humidity(a)
		_reaction(a)
		a.free()
	print("Esforço: %d falhas" % bad)
	get_tree().quit(int(bad > 0))


func _profiles() -> void:
	var n := 0
	var lo := 1.0
	var hi := 1.0
	for ev: Dictionary in DB.sports:
		var types := {}
		for i in 12:
			var p := Roster.person(ev, "BRA", i)
			var fit := Person.Physique.fitness(p.spec)
			types[hash(fit)] = true
			var total := 0.0
			for x: float in fit.values():
				lo = minf(lo, x)
				hi = maxf(hi, x)
				total += x
			check(is_equal_approx(total, 6.0) and fit.is_read_only(), ev.id + " orçamento dos atributos")
			n += 1
		check(types.size() == 12, ev.id + " diversidade")
	check(lo >= 0.96 and hi <= 1.04 and hi - lo > 0.06, "limites")
	print("%d perfis, multiplicadores %.5f .. %.5f" % [n, lo, hi])


func _movement(a: Athlete) -> void:
	var m := Mover.new(a, Vector3.ZERO)
	m.go(Vector3(0, 0, 20))
	m.step(DT, false)
	check(is_equal_approx(m.v.z, m.acc * DT * float(a.fitness().acceleration)), "arrancada")
	var styles := {}
	for i in 10:
		var manner := Manner.new()
		manner.read({"visual": 101 + i}, a.spec)
		var again := Manner.new()
		again.read({"visual": 101 + i, "semente": i}, a.spec)
		check(manner.knee == again.knee and manner.arc == again.arc, "identidade persistente")
		styles[hash([manner.knee, manner.heel, manner.cadence, manner.arc])] = true
	check(styles.size() == 10, "passadas diferentes")
	# A velocidade visual varia sem que o passo mude a corrida calculada.
	for i in 90:
		a.run_at(8.0)
		a.position.z += DT * 8.0
		a.advance(DT)
	var rate := a.speed * a.stride_k * Clips.stride(a.clip) * a.hip_h / Clips.length(a.clip)
	check(is_equal_approx(rate, 8.0), "ritmo e amplitude incompatíveis")
	var leg := a.pose.q[Bn.COXA_E]
	a.ik["pe_e"] = {"pos": Vector3.ZERO}
	a.manner._stride(a, 1.0)
	check(leg.is_equal_approx(a.pose.q[Bn.COXA_E]), "alterou contato do pé")
	a.ik.clear()


func _muscle(a: Athlete) -> void:
	var last := []
	for i in 20:
		var flex := 0.2 + float(i) * 0.088
		a.sk.set_bone_pose_rotation(Bn.ANTEBRACO_E, Quaternion(Vector3.RIGHT, -flex))
		a.sk.set_bone_pose_rotation(Bn.CANELA_D, Quaternion(Vector3.RIGHT, flex))
		AthleteBody.flex(a.body, last, DT, 0.80)
		if i == 0:
			check(last[2] == Vector4.ZERO, "pico no primeiro quadro")
	var pull: Vector4 = last[2]
	check(pull.x > 0.45 and pull.w > 0.45 and absf(pull.y) < 0.01, "contração na flexão")
	for i in 20:
		var extend := 1.872 - float(i) * 0.088
		a.sk.set_bone_pose_rotation(Bn.ANTEBRACO_E, Quaternion(Vector3.RIGHT, -extend))
		a.sk.set_bone_pose_rotation(Bn.CANELA_D, Quaternion(Vector3.RIGHT, extend))
		AthleteBody.flex(a.body, last, DT, 0.9)
	var push: Vector4 = last[2]
	check(push.x < -0.45 and push.w < -0.45, "contração na extensão")
	AthleteBody.flex(a.body, last, 0.50)
	check(last[2] == Vector4.ZERO, "pico após salto no replay")
	print("Flexão e extensão ", pull, " ", push)


func _humidity(a: Athlete) -> void:
	a.set_wetness(1.4)
	check(a.body.skin.get_shader_parameter("wet") == 1.0, "água na pele")
	for kit: ShaderMaterial in a.body.kits:
		check(kit.get_shader_parameter("cloth_water") == 1.0, "água na roupa")
	a.set_wetness(0.0)
	a.suor = 0.0
	a.cansaco = 0.0
	a.esforco = 0.0
	for i in 180:
		a.strain = 1.0
		a._exert(DT)
	check(a.suor > 0.09 and a.body.skin.get_shader_parameter("wet") == 0.0, "suor independente")
	check(a.body.skin.get_shader_parameter("suor") == a.body.kits[0].get_shader_parameter("suor"), "suor na roupa e na pele")


func _reaction(a: Athlete) -> void:
	a.play("parado", {"blend": 0.0})
	a.info["traco"] = "timido"
	a.celebrate(1, 8)
	check(a._emo_seq[1][0] == "torcida", "gesto do vencedor")
	a.celebrate(4, 8, 0.97)
	check(a._emo_seq[0][0] == "lamento" and a._emo_seq[1][0] == "joelhos", "quase pódio")
	for left in [false, true]:
		a.info["mao"] = "E" if left else "D"
		a.emote_stop()
		for i in 30:
			a.advance(DT)
		a.emote("torcida")
		var hand_bone := Bn.MAO_E if left else Bn.MAO_D
		var prev := Vector3.ZERO
		var prev_q := Quaternion.IDENTITY
		var speed := 0.0
		var angle := 0.0
		for i in 150:
			a.advance(DT)
			var hand := a.bone_pos(hand_bone)
			var q := a.pose.q[hand_bone]
			if i > 30:
				speed = maxf(speed, prev.distance_to(hand) / DT)
				angle = maxf(angle, rad_to_deg(q.angle_to(prev_q)))
			prev = hand
			prev_q = q
		check(prev.y > a.bone_pos(hand_bone - 2).y and speed < 3.5 and angle < 15.0, "saudação descontínua")
		print("Saudação, punho %.3f m/s, giro %.2f°/quadro" % [speed, angle])
