extends RefCounted


var rings: Array[Dictionary] = []
var _basin := Rect2()
var _lights: Material
var _tile: ShaderMaterial
var _surface: ShaderMaterial
var _spray := MultiMesh.new()
var _crowns := MultiMesh.new()
var _previous := {}
var _wakes := PackedVector4Array()
var _ring_field := PackedVector4Array()
var _speeds := PackedVector3Array()


func build(h: Node3D, center: Vector3, size: Vector2, tile: ShaderMaterial, surface: ShaderMaterial) -> void:
	var half := size * 0.5
	var pos := Vector2(center.x, center.z)
	_basin = Rect2(pos - half, size).grow(-0.535)
	var bb: MeshBatch = h._furn_mb["P"]
	_lights = h.night_glow("#b2f7ff", 3.6)
	_tile = tile
	_surface = surface
	_make_spray(h)
	_make_crowns(h)
	_wakes.resize(8)
	_ring_field.resize(2)
	for mat: ShaderMaterial in [tile, surface]: mat.set_shader_parameter("metade", half)
	tile.set_shader_parameter("centro", pos)
	var inox := Mats.surface("inox")
	var grout := Mats.surface({"p": "liso", "a": "#524a42", "r": 0.55})
	var trim := Mats.surface("latao_escovado")
	for s: float in [-1, 1]:
		for i in 2:
			var side := Vector3.BACK if i == 0 else Vector3.RIGHT
			var across := Vector3.RIGHT if i == 0 else Vector3.BACK
			var dist := half.y if i == 0 else half.x
			var width := size.x if i == 0 else size.y
			bb.box_at(center + side * (dist + 0.394) * s + Vector3.UP * 0.002, across * (width + 0.82) + Vector3.UP * 0.004 + side * 0.028, grout)
			for k in 2:
				bb.box_at(center + side * (dist + 0.383 + 0.022 * k) * s + Vector3.UP * 0.005, across * (width + 0.81) + Vector3.UP * 0.004 + side * 0.004, inox)
			var n := ceili(width * 1.12)
			for k in n + 1:
				var at := center + side * (dist + 0.172) * s + across * (float(k) / n - 0.5) * width + Vector3.UP * 0.0305
				bb.box_at(at, across * 0.005 + side * 0.364 + Vector3.UP * 0.002, grout)
			var edge := center + side * (dist - 0.029) * s - Vector3.UP * 0.033
			bb.box_at(edge, across * width + side * 0.015 + Vector3.UP * 0.015, trim)
			bb.box_at(edge - Vector3.UP * 0.011, across * width + side * 0.011 + Vector3.UP * 0.008, _lights)
		for index in 3:
			var x := half.x * 0.66 * (index - 1)
			var p := center + Vector3(x, -0.57, (half.y - 0.002) * s)
			var tilt := Basis(Vector3.RIGHT, -s * PI / 2.0)
			bb.cyl(Transform3D(tilt, p), 0.112, 0.096, 0.025, inox, Color.WHITE, 24)
			bb.cyl(Transform3D(tilt, p + tilt.y * 0.025), 0.081, 0.077, 0.014, _lights, Color.WHITE, 24)
	for k in 2:
		var b := MeshBatch.new()
		var color := Color("#f95778" if k == 0 else "#ffae24").srgb_to_linear()
		var shell := Mats.surface({"p": "liso", "a": "#ffffff", "r": 0.22, "bump": 0, "v": 0})
		var strand := PackedVector3Array()
		var thickness := PackedFloat32Array()
		var colors := PackedColorArray()
		for j in 73:
			var a := TAU * j / 72.0
			strand.append(Vector3(cos(a), 0, sin(a)) * 0.38)
			thickness.append(0.117 + 0.002 * cos(a * 12.0))
			colors.append(color if j % 12 < 7 else Color("#fff6e1").srgb_to_linear())
		b.tube(strand, thickness, shell, Color.WHITE, 22, colors)
		var edge := PackedFloat32Array()
		edge.resize(73)
		edge.fill(0.0035)
		for side in [-1, 1]:
			var line := PackedVector3Array()
			for j in 73:
				var a := TAU * j / 72
				line.append(Vector3(cos(a), 0.0, sin(a)) * (0.38 + 0.118 * side))
			b.tube(line, edge, shell, Color("#ebd0b9").srgb_to_linear(), 6)
		for i in 6:
			var a := TAU * i / 6.0 + 0.165
			var radial := Vector3(cos(a), 0.0, sin(a))
			var tangent := Vector3(-sin(a), 0, cos(a))
			var support := radial * 0.451 + Vector3.UP * 0.09
			var handle := PackedVector3Array([support - tangent * 0.063, support - tangent * 0.056 + Vector3.UP * 0.029, support + tangent * 0.056 + Vector3.UP * 0.029, support + tangent * 0.063])
			b.tube(handle, PackedFloat32Array([0.011, 0.009, 0.009, 0.011]), shell, Color(0.98, 0.91, 0.81), 8)
		var cap := Transform3D(Basis.IDENTITY, Vector3(0.37, 0.11, 0))
		b.cyl(cap, 0.018, 0.011, 0.017, inox, Color.WHITE, 10)
		var node: MeshInstance3D = h._add(b.commit(), "Boia", h._lay("P"))
		var at := pos + (Vector2(-2.1, 0.3) if k == 0 else Vector2(2.9, -0.4))
		node.position = Vector3(at.x, -0.097, at.y)
		rings.append({"node": node, "home": at, "velocity": Vector2.ZERO, "tilt": 0.0})


func _make_crowns(h: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_coroa.gdshader")
	m.render_priority = 1
	var b := MeshBatch.new()
	for i in 56:
		var a := TAU * i / 56.0
		var end := a + TAU / 56.0
		var p := Vector3(cos(a), 0, sin(a))
		var q := Vector3(cos(end), 0, sin(end))
		for j in 3:
			var foot := Vector3.UP * (j / 3.0)
			var tip := foot + Vector3.UP / 3.0
			b.quad(p + foot, q + foot, q + tip, p + tip, (p + q).normalized(), m)
	_crowns.transform_format = MultiMesh.TRANSFORM_3D
	_crowns.use_custom_data = true
	_crowns.mesh = b.commit()
	_crowns.instance_count = 12
	_crowns.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.name = "Coroas"
	n.multimesh = _crowns
	n.layers = h._lay("P")
	n.visibility_range_end = 17.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(n)


func _make_spray(h: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#c5f3fa")
	m.roughness = 0.07
	m.emission_enabled = true
	m.emission = Color("#60929f")
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 3
	drop.radius = 0.009
	drop.height = 0.025
	drop.material = m
	for k in 42:
		var a := k * 2.39996
		var speed := 0.46 + 0.35 * cos(14.1 * k)
		var up := 2.2 + 1.18 * cos(k * 17.13)
		_speeds.append(Vector3(cos(a) * speed, up, sin(a) * speed))
	_spray.transform_format = MultiMesh.TRANSFORM_3D
	_spray.mesh = drop
	_spray.instance_count = _speeds.size() * 12
	_spray.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _spray
	node.layers = h._lay("P")
	node.name = "Respingos"
	node.visibility_range_end = 19.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(node)


func _sprays(impacts: PackedVector4Array) -> void:
	var k := 0
	var count := 0
	for impact in impacts:
		var age := impact.z
		if age > 0.72: continue
		var center := Vector3(impact.x, -0.103, impact.y)
		var phase := fposmod(impact.x * 1.735 + impact.y * 2.471, TAU)
		if age < 0.39:
			_crowns.set_instance_transform(count, Transform3D(Basis.IDENTITY, center))
			_crowns.set_instance_custom_data(count, Color(age / 0.39, phase, 0, 1))
			count += 1
		var rotate := Basis(Vector3.UP, phase)
		for base in _speeds:
			var velocity := rotate * base
			var at := center + age * (velocity - Vector3.UP * 4.905 * age)
			if at.y < -0.12: continue
			var v := velocity - Vector3.UP * 9.81 * age
			var stretch := 0.69 + v.length() * 0.21
			var orient := Basis(Quaternion(Vector3.UP, v.normalized()))
			var scale := 0.75 + 0.19 * sin(k * 8.23)
			var basis := orient * Basis.from_scale(Vector3(scale, stretch, scale))
			_spray.set_instance_transform(k, Transform3D(basis, at))
			k += 1
	_crowns.visible_instance_count = count
	if _spray.visible_instance_count != k:
		_spray.visible_instance_count = k


func lighting(sun: Vector4, tint: Color, cloud: float, _wet: float) -> void:
	for mat: ShaderMaterial in [_tile, _surface]:
		if mat == null: continue
		mat.set_shader_parameter("sol_direto", sun)
	_surface.set_shader_parameter("tom_sol", tint)
	_surface.set_shader_parameter("cobertura", cloud)


func theme(colors: Array[Color], on: bool) -> void:
	for mat: ShaderMaterial in [_tile, _surface]:
		if mat == null: continue
		mat.set_shader_parameter("festa", 1.0 if on else 0.0)
		if not colors.is_empty(): mat.set_shader_parameter("cor_festa", colors[0])


func _track(swimmers: Array, dt: float) -> void:
	if swimmers.is_empty() and _previous.is_empty(): return
	var next := {}
	for i in mini(8, swimmers.size()):
		var sample: Vector4 = swimmers[i]
		var pos := Vector2(sample.x, sample.y)
		var v := Vector2.ZERO
		if _previous.has(sample.w) and dt > 0.0:
			var prev: Vector4 = _previous[sample.w]
			var delta := pos - Vector2(prev.x, prev.y)
			if delta.length_squared() < 0.36:
				v = Vector2(prev.z, prev.w).lerp((delta / dt).limit_length(1.6), 1.0 - exp(-8.0 * dt))
		next[sample.w] = Vector4(pos.x, pos.y, v.x, v.y)
		var dir := v.normalized()
		_wakes[i] = Vector4(dir.x, dir.y, minf(v.length(), 1.0) * sample.z, 0.0)
	_previous = next
	_surface.set_shader_parameter("rastros", _wakes)


func step(t: float, dt: float, swimmers: Array, impacts: PackedVector4Array) -> void:
	if _surface == null: return
	_track(swimmers, dt)
	if not impacts.is_empty() or _spray.visible_instance_count > 0 or _crowns.visible_instance_count > 0:
		_sprays(impacts)
	var delta := clampf(dt, 0.0, 0.08)
	for i in rings.size():
		var ring := rings[i]
		var n: MeshInstance3D = ring.node
		var pos := Vector2(n.position.x, n.position.z)
		var desired: Vector2 = ring.home + 0.29 * Vector2(cos(t * 0.35 + i), sin(t * 0.41 - i))
		var force := (desired - pos) * 0.62
		for other in rings:
			if other.node == n: continue
			var delta_pos := pos - Vector2(other.node.position.x, other.node.position.z)
			if delta_pos.length_squared() < 1.1025:
				force += (delta_pos.normalized() if delta_pos.length_squared() > 0.001 else Vector2.LEFT) * maxf(1.055 - delta_pos.length(), 0.0) * 41.0
		for v: Vector4 in swimmers:
			var d := pos - Vector2(v.x, v.y)
			if d.length_squared() < 1.3:
				force += (d.normalized() if d.length_squared() > 0.001 else Vector2.RIGHT) * maxf(1.1 - d.length(), 0.0) * 17.0
		for v in impacts:
			var d := pos - Vector2(v.x, v.y)
			var impulse := exp(-4.0 * absf(d.length() - v.z)) * v.w
			force += d.normalized() * 2.0 * impulse
			ring.tilt = maxf(ring.tilt, 0.21 * impulse)
		ring.tilt *= exp(-delta * 2.6)
		var speed: Vector2 = ((ring.velocity + force * delta) * exp(-1.5 * delta)).limit_length(1.1)
		var target := pos + speed * delta
		pos = target.clamp(_basin.position, _basin.end)
		if pos.x != target.x: speed.x *= -0.48
		if pos.y != target.y: speed.y *= -0.48
		ring.velocity = speed
		_ring_field[i] = Vector4(pos.x, pos.y, speed.length(), ring.tilt)
		var bob := sin(pos.dot(Vector2(2.17, 0.76)) + t * 1.1)
		var swell := sin(pos.dot(Vector2(-1.45, 3.62)) + t * 1.7)
		n.position = Vector3(pos.x, -0.102 + 0.0085 * bob + 0.005 * swell, pos.y)
		n.rotation = Vector3(0.029 * bob, 0.27 * sin(0.45 * t) + i * 1.13, (0.032 + ring.tilt) * sin(t * 1.9 + i))
	_surface.set_shader_parameter("boias", _ring_field)
