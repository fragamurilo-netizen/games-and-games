extends SceneTree
## godot --headless --path . --script res://tools/hair_motion_probe.gd
## Cada reprodução parte de uma pose gravada, sem o histórico das molas.

var failures := 0
var segments := 0
var floor_hits := 0
var worst := 0.0


func _check(ok: bool, detail: String) -> void:
	if not ok:
		if failures < 8:
			push_error(detail)
		failures += 1


func _make(cut: int, beard: int, fem: bool = false) -> Rig2D:
	var actor := Rig2D.new()
	actor.face = FaceGen.features(97123, 7, 29, {"hs": cut, "bd": beard, "fem": fem})
	actor.fem = fem
	actor.hair = actor.face.hair
	actor.beard = actor.face.beard_col
	actor._read_face()
	actor._prep_head()
	actor.pose = {}
	return actor


func _locks() -> void:
	var r := _make(7, 0)
	var copy := _make(7, 0)
	_check(r._hair_strands.size() > 5, "Faltaram as mechas soltas")
	for facing: float in [-1.0, 1.0]:
		r.dir = facing
		copy.dir = facing
		for frame in 96:
			var t := float(frame) / 96.0 * TAU
			r.pose = {"tail_root": sin(t) * 0.81, "tail_tip": sin(t - 0.47), "tail_end": sin(t - 0.79) * 1.29, "tail_split": 0.22 * cos(t)}
			r._bend_hair(0.0)
			copy.pose = Rig2D.blend({}, r.pose, 1.0)
			copy._bend_hair(0.0)
			var x := Vector2.from_angle(0.83 * cos(t)) * 26.0
			var basis := Transform2D(x * facing, x.orthogonal(), Vector2(0.0, 11.0))
			r._hair_floor = 38.0 if frame < 48 else INF
			copy._hair_floor = r._hair_floor
			for q in r._hair_strands.size():
				var path := r._lock_path(basis, q, 1.7)
				var link: Array = r._hair_strands[q]
				var length := (basis * (link[0] as Vector2)).distance_to(basis * (link[1] as Vector2))
				var total := 0.0
				_check(path == copy._lock_path(basis, q, 1.7), "Replay depende do quadro anterior")
				for i in range(1, path.size()):
					total += path[i].distance_to(path[i-1])
					_check(path[i].is_finite() and path[i].y <= r._hair_floor - 1.699, "Mecha abaixo da lona")
					if is_equal_approx(path[i].y, 36.3):
						floor_hits += 1
					segments += 1
				worst = maxf(worst, absf(total - length))
	_check(floor_hits > 0 and worst < 0.001, "Comprimento ou contato das mechas")
	print("%d elos, %d apoios, erro máximo %.7f px" % [segments, floor_hits, worst])


func _pony() -> void:
	var rig := _make(335, 0, true)
	_check(rig._pony_spine.size() == 10, "Rabo de cavalo sem curva")
	for frame in 40:
		var t := TAU * frame / 40.0
		var axis := Vector2.from_angle(0.58 * sin(t)) * 44.0
		var T := Transform2D(axis, axis.orthogonal(), Vector2.ZERO)
		var src := T * rig._pony_spine
		rig.pose = {"tail_root": sin(t) * 0.52, "tail_tip": sin(t - 0.49), "tail_end": sin(t - 0.64)}
		rig.pose.tail_whip = 0.36 * sin(t)
		rig.pose.tail_split = 0.19 * cos(t)
		rig._hair_floor = 58.0 if frame < 20 else INF
		rig._bend_hair(0.0)
		rig._bend_pony(T)
		_check(rig._pony_shift[0].is_zero_approx(), "Presilha se soltou")
		var tip := rig._pony_point(0.91,0.14) * rig._skull_scale
		var contact := rig._pony_point(0.0,0.14) * rig._skull_scale
		var tail := rig._hang_offset(T, tip)
		_check(tail.is_finite() and rig._hang_offset(T,contact).is_zero_approx(), "Encaixe da mecha externa")
		var split := rig.pose.duplicate()
		rig.pose.tail_split = 0.0
		rig.pose.tail_whip = 0.0
		if frame == 10:
			_check(tail.distance_to(rig._hang_offset(T,tip)) > 0.15, "Mechas externas rígidas")
		rig.pose = split
		for i in range(1, src.size()):
			var a := src[i-1] + rig._hang_offset(T, rig._pony_spine[i-1])
			var b := src[i] + rig._hang_offset(T, rig._pony_spine[i])
			_check(absf(a.distance_to(b) - src[i-1].distance_to(src[i])) < 0.0001, "Cauda esticada")
			_check(b.y <= rig._hair_floor, "Cauda atravessou a lona")


func _jaw() -> void:
	for style in [1, 3, 9, 19, 28, 45, 183]:
		var r := _make(4, style)
		var source := r._beard_tri
		_check(not source.is_empty(), "Barba ausente %d" % style)
		_check(r._beard_bind.size() == source.size() and r._fuzz.size() == r._fuzz_bind.size(), "Pesos de barba")
		var opened := r._beard_points(Transform2D.IDENTITY, source, r._beard_bind, Vector2.ZERO, 1.0)
		var jaw := r._jaw_mesh(source, 1.0)
		_check(opened != source, "Barba não acompanhou o maxilar")
		for i in jaw.size():
			_check(opened[i].is_equal_approx(jaw[i]), "Raiz se soltou do queixo")
		var t := Transform2D(Vector2(-36,0), Vector2(0,-36), Vector2.ZERO)
		r._hair_floor = 42.0
		var contact := r._beard_points(t, source, r._beard_bind, Vector2(10.0, 2.0), 0.6)
		for point in contact:
			_check(point.y <= r._hair_floor, "Barba atravessou a lona")


func _cohesion(rate: int) -> void:
	var dry := _make(22, 0, true)
	var wet := _make(22, 0, true)
	wet.sheen = 1.0
	var peak := Vector2.ZERO
	for i in rate * 2:
		var t := float(i) / rate
		var turn := 49.0 * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.15, 0.39, t))
		for a: Rig2D in [dry, wet]:
			a.pose = {"tw": turn}
			a.secondary(1.0 / rate)
		peak = peak.max(Vector2(dry.pose.tail_split, wet.pose.tail_split).abs())
	_check(peak.x > 0.01 and peak.y < peak.x * 0.77, "Separação com suor a %d Hz" % rate)
	_check(absf(wet.pose.tail_split) < 0.001, "Repouso a %d Hz" % rate)
	print("Pico de separação a %d Hz, seco %.4f, úmido %.4f" % [rate, peak.x, peak.y])


func _surface() -> void:
	var cut := _make(21, 0, true)
	var strip := cut._nape_hair
	_check(strip.size() > 0 and strip.size() % 2 == 0 and strip.size() == cut._nape_colors.size() and strip.size() == cut._nape_uv.size(), "Faixa da nuca incompleta")
	for i in range(16, strip.size(), 18):
		_check(strip[i] == strip[i - 1] and strip[i + 1] == strip[i + 2], "Emenda na nuca")
	_check(_make(22, 0, true)._nape_hair.is_empty(), "Faixa solta no rabo de cavalo")
	# Os vincos do waves devem ficar no corte rente nas duas vistas,
	# inclusive ao aplicar a máquina e os riscos opcionais do editor.
	for style in PortraitView.STYLE_P.size():
		if PortraitView.STYLE_P[style].get("tx", "") == "waves":
			var shape := HairShape.of(style)
			_check(shape.buzz and shape.waves, "Ondas sem corte rente %d" % style)
	for style in [25, 123, 13, 47, 22]:
		var rig := _make(style, 0, style in [13, 22])
		var copy := _make(style, 0, style in [13, 22])
		_check(not rig._woven.is_empty() and rig._woven.size() == rig._woven_col.size(), "Malha do corte %d" % style)
		_check(rig._woven == copy._woven and rig._woven_col == copy._woven_col, "Corte instável %d" % style)
		if rig.hair_shape.waves:
			_check(rig._main_tri.is_empty() and not rig._stub_tri.is_empty(), "Volume alto no waves %d" % style)
		for pt in rig._woven:
			_check(pt.is_finite(), "Mecha inválida %d" % style)
	var light := Vector2.UP
	_check(HairShape.strand_gloss(Vector2.RIGHT, light, 0.0) > HairShape.strand_gloss(Vector2.UP, light, 0.0), "Brilho longitudinal")


func _initialize() -> void:
	_surface()
	_locks()
	_pony()
	_jaw()
	for hz in [30, 60, 120]:
		_cohesion(hz)
	var bald := _make(11, 0)
	_check(bald._woven.is_empty() and bald._fuzz_bind.is_empty(), "Fios em perfil raspado")
	print("Falhas de movimento dos fios = %d" % failures)
	quit(1 if failures else 0)
