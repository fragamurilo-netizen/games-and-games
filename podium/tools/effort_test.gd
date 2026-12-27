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
	_throw()
	AthleteBody.warm_up()
	for id: String in ["100m", "100m_f"]:
		var ev := Roster.event(id)
		var p := Roster.person(ev, "BRA", 18)
		var a := Cast.make(p, ev.kit)
		add_child(a)
		a.set_process(false)
		_movement(a)
		_arm_swing(a)
		_muscle(a)
		_humidity(a)
		_reaction(a)
		_court(a)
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


## Verifica o ciclo completo no esqueleto, depois do amortecimento da
## pose. A mão chega à frente com a perna contrária e abre curso no tiro.
func _arm_swing(a: Athlete) -> void:
	var previous := 0.0
	for speed: float in [3.3, 6.0, 10.0]:
		a.run_at(speed)
		var period := Clips.length(a.clip) / a.speed
		var dt := period / 36.0
		var low := INF
		var high := -INF
		var phase := 0.0
		var elbow_min := PI
		var elbow_max := 0.0
		var wrist := 0.0
		for i in 108:
			a.run_at(speed)
			a.position.z += speed * dt
			a.advance(dt)
			if i < 72:
				continue
			var shoulder := a.bone_pos(Bn.BRACO_E)
			var elbow := a.bone_pos(Bn.ANTEBRACO_E)
			var hand := a.bone_pos(Bn.MAO_E)
			var angle := (shoulder - elbow).angle_to(hand - elbow)
			elbow_min = minf(elbow_min, angle)
			elbow_max = maxf(elbow_max, angle)
			wrist = maxf(wrist, a.pose.q[Bn.MAO_E].angle_to(Quaternion.IDENTITY))
			var forward := hand.z - shoulder.z
			low = minf(low, forward)
			high = maxf(high, forward)
			phase += (hand.z - a.bone_pos(Bn.MAO_D).z) * (a.bone_pos(Bn.CANELA_D).z - a.bone_pos(Bn.CANELA_E).z)
		check(phase > 0.0, "coordenação cruzada entre mãos e joelhos")
		check(high - low > previous + 0.015, "o arco dos braços cresce com a velocidade")
		check(elbow_min > deg_to_rad(50.0) and elbow_max < deg_to_rad(135.0), "flexão do cotovelo na corrida")
		check(wrist < deg_to_rad(24.0), "alinhamento do punho na corrida")
		previous = high - low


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


func _fila(a: Athlete) -> Array:
	return a._emo_seq.map(func(e: Array) -> String: return e[0])


## Cada traço comemora do seu jeito, o costume do país aparece e a mesma fila quase nunca se repete.
func _festas(a: Athlete) -> void:
	var antes := a.info.duplicate()
	var filas := {}
	var costume := 0
	for tr: String in ["calmo", "explosivo", "showman", "timido", "focado", "brincalhao", "frio", "emotivo"]:
		for sd in 12:
			a.info["traco"] = tr
			a.info["visual"] = sd * 131
			a.info["pais"] = ["JPN", "BRA", "IND", "USA", "ITA", "JAM"][sd % 6]
			a.celebrate(1, 8)
			var f := _fila(a)
			filas[str(f)] = true
			check(f.size() >= 3, tr + " fila curta")
			for i in f.size() - 1:
				check(f[i] != f[i + 1], tr + " gesto repetido em seguida")
			if a.info["pais"] == "JPN" and f.has("reverencia") or a.info["pais"] == "IND" and f.has("namaste"):
				costume += 1
	check(filas.size() >= 50, "festas parecidas demais: %d" % filas.size())
	check(costume >= 8, "costume do país: %d" % costume)
	a.info.merge(antes, true)


func _reaction(a: Athlete) -> void:
	a.play("parado", {"blend": 0.0})
	a.info["traco"] = "timido"
	a.celebrate(1, 8)
	check(_fila(a).has("torcida"), "gesto do vencedor")
	a.celebrate(4, 8, 0.97)
	check(_fila(a).slice(0, 3) == ["placar", "lamento", "joelhos"], "quase pódio")
	_festas(a)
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


## A troca de trecho em curva não deve soltar uma raquete nem
## inverter o punho. O peso de um apoio muda com a fase da passada.
func _court(a: Athlete) -> void:
	var dt := 1.0 / 60.0
	a.rotation = Vector3.ZERO
	var arc := 0.0
	var peak := 0.0
	var previous := Quaternion.IDENTITY
	var counter := 0.0
	for i in 192:
		var u := i / 192.0
		var velocity := Vector3(1.22 * sin(TAU * 2.0 * u), 0, 3.55 + sin(u * TAU) * 0.60)
		a.position += velocity * dt
		a.drive(velocity, velocity * (1.0 - 0.78 * smoothstep(0.84,1.0,u)), 1.42 * cos(u * TAU))
		a.advance(dt)
		var hand := a.pose.q[Bn.MAO_E]
		if i >= 35:
			peak = maxf(peak, previous.angle_to(hand))
			arc = maxf(arc, absf(a.bone_pos(Bn.MAO_E).z - a.bone_pos(Bn.MAO_D).z))
			counter += (a.bone_pos(Bn.MAO_E).z - a.bone_pos(Bn.MAO_D).z) * (a.bone_pos(Bn.CANELA_D).z - a.bone_pos(Bn.CANELA_E).z)
		previous = hand
	print("Curva · abertura %.3f m · variação máxima do punho %.2f° · oposição %.2f" % [arc,rad_to_deg(peak),counter])
	check(counter > 0.0 and arc < 1.48 and arc > 0.16, "passada cruzada na curva")
	check(peak < deg_to_rad(31.0), "punho na freada")
	a.held[1] = true
	var before := a.pose.q[Bn.MAO_D]
	a.manner.field_stride(a, dt)
	check(before == a.pose.q[Bn.MAO_D], "mão com equipamento")
	a.held[1] = false
	var mover := Mover.new(a,Vector3.ZERO)
	mover.leap(0.53,0.40)
	var rise := 0.0
	for i in 84:
		mover.step(dt)
		a.advance(dt)
		rise = maxf(rise,mover.y)
		check(a.pose.hip.is_finite(), "quadril no salto e na queda")
	check(rise > 0.50 and is_zero_approx(mover.y), "contato com o solo")


func _throw() -> void:
	var field := preload("res://scripts/sports/field_throw.gd")
	var origin := Vector3(2.4,1.85,0.08)
	var palm := Vector3(2.05,1.74,-0.12)
	var flight := FieldFly.start(origin, 15.0, 30.0, 0.0, 30.0)
	field.detach(flight, palm)
	check(field.implement_position(flight,0.0).is_equal_approx(palm), "a soltura começa na palma")
	check(field.implement_position(flight,0.16).is_equal_approx(origin), "fim da correção de envergadura")
	check(flight.p == origin, "a animação preserva a medição do lançamento")
