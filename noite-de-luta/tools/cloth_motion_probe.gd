extends SceneTree
## godot --headless --path . --script res://tools/cloth_motion_probe.gd
## Amostra o mesmo chute em três taxas. O vídeo reconstrói o movimento
## apenas com a pose gravada, sem acesso às velocidades das molas.

var failures := 0
const CHANNELS := ["tail_whip", "beard_tip", "pocket_nl", "ripple_nl", "pocket_fl", "ripple_fl"]


func _check(ok: bool, note: String) -> void:
	if not ok:
		if failures < 6:
			push_error(note)
		failures += 1


func _new_actor(cut: String, wet: float) -> Rig2D:
	var r := Rig2D.new()
	r.face = FaceGen.features(3149, 1, 27, {"hs":7, "bd":9})
	r._read_face()
	r.kit_cut = cut
	r.kit_fabric = 1
	r.sheen = wet
	return r


func _sample(hz: int, cut: String, wet: float) -> Vector4:
	var dt := 1.0 / hz
	var r := _new_actor(cut, wet)
	var peak := Vector4.ZERO
	var prev := {}
	for step in 3 * hz:
		var t := dt * step
		var lift := smoothstep(0.093, 0.284, t) * (1.0 - smoothstep(0.32, 0.53, t))
		r.pose = {"nl_h":98.0 * lift, "nl_k":49.0 * lift, "fl_h":0.0, "fl_k":0.0,
			"torso":-28.0 * lift, "head":21.0 * lift, "tw":48.0 * lift, "spine":14.0 * lift}
		r.px = -1.09 * lift
		if step == roundi(0.21 * hz):
			r.secondary_impact(1.14, "head")
		r.secondary(dt)
		var p := r.pose
		peak = peak.max(Vector4(p.tail_whip, p.beard_tip, p.pocket_nl, p.ripple_nl).abs())
		_check(peak.is_finite() and p.pocket_nl >= 0.0, "Estado não físico")
		if step == int(0.26 * hz):
			var replay := Rig2D.blend(prev, p, 0.5)
			var twice := Rig2D.swap_sides(Rig2D.swap_sides(replay))
			for key in CHANNELS:
				var half := 0.5 * (float(p[key]) + float(prev[key]))
				_check(is_equal_approx(half, twice[key]), "Interpolação de " + key)
			_check(Rig2D.swap_sides(p).pocket_fl == p.pocket_nl, "Troca das pernas")
		prev = p
	for key in CHANNELS:
		_check(absf(r.pose[key]) < 0.001, "Repouso de " + key)
	r.pose = {"nl_h":52.0, "torso":60.0}
	r.secondary(dt)
	r.px += 8.0
	r.pose = {}
	r.secondary(dt)
	for key in CHANNELS:
		_check(absf(r.pose[key]) < 0.00001, "Resíduo após corte em " + key)
	return peak


func _jaw() -> void:
	var r := _new_actor("board", 0.34)
	r._prep_head()
	var mesh := r._beard_tri
	var t := Transform2D(Vector2(34, 0), Vector2(0,-34), Vector2.ZERO)
	var origin := t * mesh
	r.pose = {"beard_tip":0.38}
	var moved := r._beard_points(t, mesh, r._beard_bind, Vector2.ZERO, 0.0)
	_check(moved != origin and r._jaw_light(t, 0.1) != r._jaw_light(t, -0.3), "Volume e reflexo da barba")
	for i in mesh.size():
		if r._beard_bind[i].z == 0.0:
			_check(moved[i] == origin[i], "Raiz da barba solta")
	r.pose = {}
	_check(r._beard_points(t, mesh, r._beard_bind, Vector2.ZERO, 0.0) == origin, "Reprise antiga deformada")


func _initialize() -> void:
	# O tecido passo a passo é do nível alto: no médio ele anda a 30 por segundo (GraphicsOptions, "pano").
	AppSettings.fight_quality = 3
	_jaw()
	var reference := _sample(120, "board", 0.0)
	for hz in [30, 60, 120]:
		var peak := _sample(hz, "board", 0.0)
		var wet := _sample(hz, "board", 1.0)
		var tight := _sample(hz, "vale", 0.0)
		print("%d Hz · pontas, ar e ondulação · %s · úmido %s" % [hz, peak, wet])
		_check(peak.x > 0.052 and peak.y > 0.047 and peak.z > 0.028 and peak.w > 0.008, "Atraso e pressão insuficientes")
		_check(wet.x < peak.x and wet.z < peak.z, "Suor sem efeito")
		_check(tight.z < 0.25 * peak.z and tight.w < 0.29 * peak.w, "Compressão com folga")
		_check((peak - reference).length() < 0.12, "Dependência de quadros")
	print("Tecido e pontas · %d falhas" % failures)
	quit(1 if failures else 0)
