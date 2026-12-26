class_name ArenaSet
extends RefCounted
## Peças fixas em volta do octógono: mesas dos jurados e da transmissão, monitores e os
## fotógrafos na beira da grade. Tudo em poucas malhas de instâncias.


## Quatro mesas entre a grade e a primeira fila. Devolve os lugares sentados, no formato da torcida.
static func ringside(view: FightView3D, radius: float, org: Color, level: int, ground := -1.5) -> Array:
	var seats := []
	var tops := []
	var fronts := []
	var strips := []
	var monitors := []
	var faces := []
	var hats := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	var out := radius
	var table := ground + 3.5
	for k in 4:
		var a := PI * 0.5 * k + PI * 0.25
		var dir := Vector3(sin(a), 0, cos(a))
		var along := Vector3(dir.z, 0, -dir.x)
		tops.append([dir * out + Vector3.UP * table, Color("#16181D"), a])
		fronts.append([dir * (out - 0.46) + Vector3.UP * (table - 1.75), Color("#0B0C10"), a])
		strips.append([dir * (out - 0.5) + Vector3.UP * (table - 0.4), org, a])
		for n in 4:
			var at := dir * out + along * ((n - 1.5) * 3.1)
			if n % 2 == 0 or k % 2 == 0:
				monitors.append([at + Vector3.UP * (table + 0.62), Color("#0A0B0E"), a + rng.randf_range(-0.2, 0.2)])
				faces.append([at + Vector3.UP * (table + 0.62) + dir * 0.08, Color("#5C86B8"), a])
			seats.append([at + dir * 2.4 + Vector3.UP * ground, a, 0.74, 0.0])
			if (n + k) % 2 == 0:
				hats.append([at + Vector3.UP * (table + 0.12) + along * 0.55, Color("#C9CCD2"), a])
	var dark := FightView3D._mat(Color.WHITE, 0.55)
	dark.vertex_color_use_as_albedo = true
	dark.vertex_color_is_srgb = true
	var glow: StandardMaterial3D = view._lit(Color.WHITE)
	glow.vertex_color_is_srgb = true
	view._cluster(view._venue, _box(12.6, 0.14, 2.6), dark, tops)
	view._cluster(view._venue, _box(12.6, 3.4, 0.08), dark, fronts)
	view._cluster(view._venue, _box(12.4, 0.16, 0.04), glow, strips)
	view._cluster(view._venue, _box(2.3, 1.35, 0.12), dark, monitors)
	if level > 0:
		view._cluster(view._venue, _box(2.1, 1.18, 0.02), glow, faces)
		view._cluster(view._venue, _box(0.9, 0.04, 0.7), dark, hats)
	return seats


static func led_material(cells: Vector2, gain: float, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/led_3d.gdshader")
	m.set_shader_parameter("cells", cells)
	m.set_shader_parameter("gain", gain)
	m.set_shader_parameter("tint", tint)
	return m


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func canvas_material(level: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/canvas_3d.gdshader")
	m.set_shader_parameter("detail", 1.0 if level > 0 else 0.0)
	return m


static func beam_material(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/beam_3d.gdshader")
	m.set_shader_parameter("tint", tint)
	return m
