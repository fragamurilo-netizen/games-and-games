extends Node3D
## O id da área determina a posição e o tipo do monumento em WorldCell.
## Só a praça carregada mais próxima ganha a simulação fina. Uma malha
## instanciada por parte móvel serve a todas as aves, mesmo em voo.

var cfg: Dictionary
var plaza := -1
var fountain := false
var flock_center := Vector3.ZERO
var flight := -1.0
var takeoffs := 0
var _axis := Vector3.BACK
var _side := Vector3.RIGHT
var _timer := 0.0
var _time := 0.0
var _next_flight := 0.0
var _next_sound := 0.0
var _count := 0
var _seed := 0.0
var _parts: Array[MultiMeshInstance3D] = []
var _homes := PackedVector3Array()
var bird_positions := PackedVector3Array()
var _bird: Dictionary
var _length := 0.0
var _travel := 0.0
var _water: MultiMeshInstance3D
var _motes: MultiMeshInstance3D
var _wings: AudioStreamPlayer
var _coo: AudioStreamPlayer
var _stream: AudioStreamPlayer


func setup(settings: Dictionary) -> void:
	cfg = settings
	_count = int(cfg.bando.quantidade)
	hide()


func leave() -> void:
	if plaza == -1:
		return
	plaza = -1
	flight = -1.0
	hide()
	for voice in [_wings, _coo, _stream]:
		if voice:
			voice.stop()


func settle(cv: CostaVerde, a: Dictionary) -> void:
	if plaza == int(a.id):
		return
	leave()
	plaza = int(a.id)
	_seed = fposmod(float(plaza) * 0.618, 1.0)
	_axis = Basis(Vector3.UP, float(a.rot)).z
	if int(plaza + Clock.day()) % 2 == 0:
		_axis = -_axis
	_side = Vector3.UP.cross(_axis)
	fountain = float(a.w) >= 34.0 and plaza % 3 == 1
	global_position = Vector3(a.x, cv.bed_height(a.x, a.z), a.z)
	# O caminho longitudinal não tem bancos. O bando muda de lado a cada dia.
	var half := float(a.d) * 0.5
	var start := clampf(half * 0.32, 5.8, 8.2)
	_length = minf(1.6, (half - start - 0.4) * 0.65)
	_travel = minf(10.0, half - start - _length - 1.1)
	flock_center = global_position + _axis * start
	flock_center.y = cv.bed_height(flock_center.x, flock_center.z) + 0.074
	_homes.clear()
	bird_positions.resize(_count)
	for i in _count:
		var fraction := float(i) / maxf(_count - 1.0, 1.0)
		var offset := _axis * (_length * (fraction * 2.0 - 1.0)) + _side * (0.56 * sin(2.5 * i + _seed))
		var h := flock_center + offset
		h.y = cv.bed_height(h.x, h.z) + 0.074
		_homes.append(h - global_position)
	_time = 0.0
	_timer = 0.0
	_next_flight = 0.0
	_next_sound = 1.7 + 4.0 * _seed
	show()


func _flock() -> void:
	if not _parts.is_empty():
		return
	_timer = 0.0
	_bird = AnimalBuilder._bird(cfg.ave)
	for mesh in [_bird.corpo, _bird.cabeca[1], _bird.asa_e[1], _bird.asa_d[1], _bird.pernas[0][1], _bird.pernas[1][1]]:
		var flock := _instances(mesh, _count)
		for i in _count:
			var col := Color("a9b2c9") if i % 3 == 0 else (Color("f3d4c8") if i % 3 == 1 else Color.WHITE)
			flock.multimesh.set_instance_color(i, col)
		_parts.append(flock)


func _instances(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
	return node


func _points(count: int, tone: Color, glow: float) -> MultiMeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tone
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = tone
	mat.emission_energy_multiplier = glow
	mat.roughness = 0.12
	var sphere := SphereMesh.new()
	sphere.height = 2.0
	sphere.radius = 1.0
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.material = mat
	_timer = 0.0
	var node := _instances(sphere, count)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _active(plan: Dictionary, hour: float, rain: float, wind: float) -> bool:
	return Clock.in_window(hour, plan.horario[0], plan.horario[1]) and rain < float(plan.chuva_maxima) and wind < float(plan.get("vento_maximo", 100.0))


func refresh(hour: float, rain: float, wind: float, wet: float) -> void:
	var day := _travel > 0.0 and _active(cfg.bando, hour, rain, wind)
	if day:
		_flock()
	else:
		flight = -1.0
		if _coo and _coo.playing:
			_coo.stop()
	for part in _parts:
		part.visible = day
	var spray := fountain and _active(cfg.chafariz, hour, rain, wind)
	if spray and not _water:
		_water = _points(96, Color("8bd5e4"), 0.19)
	if _water:
		_water.visible = spray
	if not spray and _stream and _stream.playing:
		_stream.stop()
	var glow := wet >= float(cfg.vagalumes.umidade_minima) and _active(cfg.vagalumes, hour, rain, wind)
	if glow and not _motes:
		_motes = _points(22, Color("d4ff6e"), 3.0)
	if _motes:
		_motes.visible = glow


func roosting() -> bool:
	return visible and not _parts.is_empty() and _parts[0].visible and flight < 0.0 and _time >= _next_flight


func flush(from: Vector3, radius: float) -> void:
	if not roosting() or from.distance_squared_to(flock_center) > radius * radius:
		return
	flight = 0.0
	takeoffs += 1
	_next_flight = _time + float(cfg.bando.espera)
	if not _wings:
		_wings = _voice(0)
	_play(_wings, 1.0)


func step(dt: float, listener: Vector3, wind: Vector2) -> void:
	if not visible:
		return
	_time += dt
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 1.0 / 30.0 if flight >= 0.0 else 1.0 / 21.0
	var hear := 1.0 - smoothstep(2.0, 22.0, listener.distance_to(flock_center))
	if _wings:
		_wings.volume_db = linear_to_db(hear * 0.32 + 0.0001)
	if not _parts.is_empty() and _parts[0].visible:
		if flight >= 0.0:
			# Curva de retorno depois do susto. A próxima revoada só
			# pode ocorrer depois do intervalo de descanso.
			flight = _time + float(cfg.bando.espera) - _next_flight
			if flight >= 8.2:
				flight = -1.0
		elif hear > 0.0 and _time >= _next_sound:
			if not _coo:
				_coo = _voice(1)
			_play(_coo, 0.92 + _seed * 0.15)
			_next_sound = _time + 7.0 + absf(sin(_time * 0.47)) * 9.0
		if _coo:
			_coo.volume_db = linear_to_db(hear * 0.22 + 0.0001)
		_animate_birds(listener)
	if _water and _water.visible:
		_jets(wind)
		var distance := listener.distance_to(global_position)
		if distance < 25.0 and DisplayServer.get_name() != "headless":
			if not _stream:
				_stream = _voice(2)
			if _stream and not _stream.playing:
				_play(_stream, 1.0)
		elif _stream and _stream.playing:
			_stream.stop()
		if _stream:
			_stream.volume_db = linear_to_db((1.0 - smoothstep(3.0, 25.0, distance)) * 0.36 + 0.0001)
	if _motes and _motes.visible:
		_dance()


func _animate_birds(listener: Vector3) -> void:
	for i in _count:
		var k := float(i) * 2.399 + _seed * 6.0
		var t := _time + k
		var local := _homes[i]
		var yaw := k + 0.67 * sin(0.81 * t)
		var flap := -1.23
		var peck := 0.0
		var walk := 0.0
		# Uma curva de ida e volta diferente para cada asa do bando.
		var f := clampf((flight - i * 0.055) / 7.7, 0.0, 1.0)
		var flying := f > 0.0 and f < 1.0
		if flying:
			var a := f * TAU
			var bend := 1.8 + 0.13 * i
			local += _axis * (0.5 * _travel * (1.0 - cos(a))) + _side * (bend * sin(a))
			local.y += (4.4 + 0.25 * i) * pow(sin(f * PI), 0.66)
			var course := _axis * (0.5 * _travel * sin(a)) + _side * (bend * cos(a))
			yaw = atan2(course.x, course.z)
			flap = 0.17 + 0.92 * sin(_time * 31.4 + k) * (0.42 + 0.58 * absf(cos(a)))
		else:
			peck = pow(maxf(0.0, sin(t * 3.4)), 4.0)
			walk = sin(t * 12.0) * (1.0 - peck)
			local += _axis * (sin(t * 1.3) * 0.11)
			local.y += absf(walk) * 0.009
			if roosting() and (global_position + local).distance_squared_to(listener) < 1.9:
				flush(listener, 4.0)
		bird_positions[i] = local
		var root := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, peck * 0.24), local)
		_parts[0].multimesh.set_instance_transform(i, root)
		_parts[1].multimesh.set_instance_transform(i, root * Transform3D(Basis(Vector3.RIGHT, peck * 1.46), _bird.cabeca[0]))
		for s in 2:
			var wing := _bird.asa_e[0] as Vector3 if s == 0 else _bird.asa_d[0] as Vector3
			var sign_s := 1.0 if s == 0 else -1.0
			# No chão a ponta da asa fica para trás, junto à cauda.
			var b := Basis(Vector3.UP, -sign_s * flap) if not flying else Basis(Vector3.BACK, sign_s * flap)
			_parts[2 + s].multimesh.set_instance_transform(i, root * Transform3D(b, wing))
			var leg := Basis(Vector3.RIGHT, 1.2 if flying else walk * sign_s * 0.29)
			_parts[4 + s].multimesh.set_instance_transform(i, root * Transform3D(leg, _bird.pernas[s][0]))


func _jets(wind: Vector2) -> void:
	# Tempo de queda a partir da borda da cuba. O vento desloca mais
	# as gotas que já perderam contato com o jato.
	for k in 8:
		var angle := TAU * k / 8.0 + _seed
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var push := Vector3(wind.x, 0, wind.y) * 0.052
		for i in 12:
			var t := fposmod(i / 12.0 + _time * 1.18 + 0.373 * k, 1.0)
			var point := dir * (1.12 + t * 1.58) + push * t * t
			point.y = 2.48 + 1.55 * t - 3.49 * t * t
			var tangent := (dir * 1.58 + push * 2.0 * t + Vector3.UP * (1.55 - 6.98 * t)).normalized()
			var b := Basis(Quaternion(Vector3.UP, tangent)).scaled_local(Vector3(0.029, 0.135 + 0.032 * t, 0.029))
			_water.multimesh.set_instance_transform(k * 12 + i, Transform3D(b, point))


func _dance() -> void:
	for i in 22:
		var phase := _time + i * 1.57
		var radius := 0.012 + 0.027 * pow(maxf(sin(phase * 2.9 + i * 0.12), 0.0), 2.0)
		var offset := _side * ((1.0 if i % 2 else -1.0) * (2.6 + 0.48 * (i % 6)) + sin(phase))
		offset += _axis * (2.5 + (i * 7 % 6) + sin(phase * 0.8 + 1.0))
		offset.y = 0.79 + 0.43 * sin(phase * 1.6)
		_motes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * radius), offset))


func _voice(kind: int) -> AudioStreamPlayer:
	if DisplayServer.get_name() == "headless":
		return null
	var node := AudioStreamPlayer.new()
	add_child(node)
	node.stream = sound(kind)
	return node


func _play(node: AudioStreamPlayer, pitch: float) -> void:
	if node:
		node.pitch_scale = pitch
		node.play()


static func sound(kind: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 11025
	var n := [6380, 8500, 9792][kind] as int
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 934 + kind
	var low := 0.0
	for i in n:
		var t := float(i) / stream.mix_rate
		var noise := r.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.31)
		var sample := 0.0
		match kind:
			0:
				sample = low * pow(absf(sin(19.9 * t)), 2.0) * (1.0 - t)
			1:
				var phase := 1490.0 * t + 10.0 * sin(t * 12.3)
				sample = (sin(phase) + 0.25 * sin(phase * 2.0)) * pow(absf(sin(8.2 * t)), 2.0) * 0.46
			2:
				sample = low * 0.47 + noise * 0.11
		if kind != 2:
			sample *= smoothstep(0.0, 0.04, t) * smoothstep(0.0, 0.07, float(n - i) / stream.mix_rate)
		bytes.encode_s16(i * 2, int(sample * 27000.0))
	if kind == 2:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = n
	stream.data = bytes
	return stream
