extends SceneTree
## godot --headless --path . --script res://tools/shorts_impact_3d_probe.gd
## Mede a reação do calção sem mover os ossos, depois isola a frenagem da
## coxa. Confere os dois painéis que chegam à malha, inclusive na reprise.

const Drape := Rig2D.DrapeMotion
var errors := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if errors < 8:
			push_error(label)
		errors += 1


func _motion(hz: int, kind: String, fabric: int, zone: String) -> Vector3:
	var r := Rig2D.new()
	r.kit_cut = kind
	r.kit_fabric = fabric
	var dt := 1.0 / hz
	r.secondary(dt)
	if zone != "kick":
		r.secondary_impact(1.13, zone)
	var peak := Vector3.ZERO
	var last := Vector4.ZERO
	for frame in 2 * hz:
		var t := frame * dt
		var bend := 0.0
		if zone == "kick":
			bend = smoothstep(0.06, 0.30, t) * (1.0 - smoothstep(0.33, 0.55, t))
		r.pose = {"nl_h":118.0 * bend, "nl_k":31.0 * bend, "tw":44.0 * bend}
		r.secondary(dt)
		last = Drape.strips(r.pose, "nl")
		var hem := float(r.pose.hem_nl)
		_check(last.is_finite() and absf(last.x) <= 0.141 and absf(last.y) <= 0.141, "Aba fora do limite")
		var tail := 0.0
		if t >= (0.57 if zone == "kick" else 0.075) and t < 0.8:
			tail = last.length()
		peak = peak.max(Vector3(absf(hem), absf(last.x-last.y), tail))
	_check(last.length() < 0.001 and absf(float(r.pose.hem_nl)) < 0.001, "Tecido sem repouso")
	return peak


func _replay() -> void:
	var r := Rig2D.new()
	r.dir = 1.0
	r.kit_cut = "medio"
	r.kit_fabric = 1
	var dress := HumanDress.new(Human3D.new(), r)
	var mat := dress.cloth()
	var mma: Vector4 = mat.get_shader_parameter("fabric")
	r.pose = {"front_gap_nl":-0.036, "back_gap_nl":0.036,
		"front_slip_nl":0.05, "back_slip_nl":-0.05, "dart_nl":-0.05}
	var saved := r.pose.duplicate()
	Drape.bind_panels(mat, r, 1.0, Vector4.ZERO, Vector4.ZERO, Vector3.UP)
	var edge: Vector4 = mat.get_shader_parameter("strip_a")
	_check(edge.is_equal_approx(Vector4(-0.036, 0.036, 0.05, -0.05)), "A média anulou os painéis opostos")
	_check(saved == r.pose, "Reprise mudou a simulação")
	r.dir = -1.0
	r.pose = Rig2D.swap_sides(saved)
	Drape.bind_panels(mat, r, 1.0, Vector4.ZERO, Vector4.ZERO, Vector3.UP)
	_check(edge == mat.get_shader_parameter("strip_a"), "Tiras invertidas na troca de câmera")
	_check(Drape.strips({}, "fl") == Vector4.ZERO, "Reprise antiga sem repouso")
	r.boxing = true
	var box: Vector4 = dress.cloth().get_shader_parameter("fabric")
	# O cetim brilha mais e espalha menos que a malha, sem virar espelho (4.63): a relação vale, não um número solto.
	_check(mma.x > box.x + 0.1 and box.y > mma.y * 1.25 and box.y < 0.46, "Cetim de boxe e malha de MMA")


func _initialize() -> void:
	_replay()
	for hz in [30, 60, 120]:
		var body := _motion(hz, "medio", 4, "body")
		var heavy := _motion(hz, "medio", 5, "body")
		var high := _motion(hz, "medio", 4, "head")
		var kick := _motion(hz, "medio", 4, "kick")
		var tight := _motion(hz, "vale", 4, "kick")
		_check(body.x > 0.008 and body.x > high.x * 1.6 and body.x > heavy.x, "Resposta à massa e à região")
		_check(body.y > 0.007 and body.z > 0.001, "Inércia após contato")
		_check(kick.y > tight.y * 2.0 and kick.z > 0.004, "Retorno após chute")
		print("%d Hz · pico da barra / diferença das abas / retorno · impacto %s · chute %s · compressão %s" % [hz, body, kick, tight])
	print("Calção 3D · %d verificações · %d erros" % [checks, errors])
	quit(int(errors > 0))
