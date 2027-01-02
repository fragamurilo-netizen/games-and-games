class_name ArenaSet
extends RefCounted
## Peças fixas em volta do octógono: mesas dos jurados e da transmissão, monitores e os
## fotógrafos na beira da grade. Tudo em poucas malhas de instâncias, na régua do prédio (`ArenaBowl`).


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
		strips.append([dir * (out - 0.5) + Vector3.UP * (table - 0.4), org.darkened(0.55), a])
		for n in 4:
			var at := dir * out + along * ((n - 1.5) * 3.1)
			if n % 2 == 0 or k % 2 == 0:
				monitors.append([at + Vector3.UP * (table + 0.62), Color("#0A0B0E"), a + rng.randf_range(-0.2, 0.2)])
				faces.append([at + Vector3.UP * (table + 0.62) + dir * 0.08, Color("#3E5470"), a])
			seats.append([at + dir * 2.4 + Vector3.UP * ground, a, rng.randf_range(ArenaBowl.CROWD.x, ArenaBowl.CROWD.y), 0.0])
			if (n + k) % 2 == 0:
				hats.append([at + Vector3.UP * (table + 0.12) + along * 0.55, Color("#C9CCD2"), a])
	var dark := FightView3D._mat(Color.WHITE, 0.55)
	dark.vertex_color_use_as_albedo = true
	dark.vertex_color_is_srgb = true
	var glow: StandardMaterial3D = view._lit(Color.WHITE)
	glow.vertex_color_is_srgb = true
	view._cluster(view._hall, _box(12.6, 0.14, 2.6), dark, tops)
	view._cluster(view._hall, _box(12.6, 3.4, 0.08), dark, fronts)
	view._cluster(view._hall, _box(12.4, 0.16, 0.04), glow, strips)
	view._cluster(view._hall, _box(2.3, 1.35, 0.12), dark, monitors)
	if level > 0:
		view._cluster(view._hall, _box(2.1, 1.18, 0.02), glow, faces)
		view._cluster(view._hall, _box(0.9, 0.04, 0.7), dark, hats)
	return seats


## Ângulo de cada um em volta da jaula (0 é o lado da câmera principal), coluna na folha de imagens e
## onde fica: 0 debruçado na plataforma, com os pés no piso; 1 em pé no praticável; 2 em pé na passarela.
const PRESS := [
	[151.0, 0, 0], [156.0, 2, 0], [163.5, 4, 0], [174.0, 1, 0], [180.5, 3, 0], [189.0, 0, 0], [194.5, 4, 0], [204.0, 2, 0], [209.0, 1, 0],
	[329.0, 3, 0], [335.0, 1, 0], [351.0, 2, 0], [358.0, 0, 0], [8.0, 4, 0], [22.0, 3, 0], [28.0, 1, 0],
	[64.0, 2, 0], [70.0, 4, 0], [113.0, 1, 0], [119.0, 3, 0], [241.0, 0, 0], [247.0, 4, 0], [294.0, 2, 0], [299.5, 1, 0],
	[167.0, 5, 1], [345.0, 6, 1], [73.5, 6, 1], [253.5, 5, 1], [198.5, 7, 2], [105.0, 7, 2], [285.0, 7, 2],
	# Cantos: treinador e auxiliar de cada lado da escada, a médica na beira e seguranças de costas para o corredor.
	[79.0, 10, 0], [83.5, 10, 0], [259.0, 9, 0], [263.5, 9, 0], [218.0, 8, 0], [142.0, 11, 0], [313.0, 11, 0], [47.0, 11, 0]]


## Fotógrafos, cinegrafistas e fiscais. Uma malha só, com a mesma luz que vaza da lona.
static func press(view: FightView3D, out: float, ground: float, sides: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/fight2d/press_3d.gdshader")
	mat.set_shader_parameter("people", preload("res://assets/corpo3d/imprensa.png"))
	mat.set_shader_parameter("still", float(AppSettings.reduce_motion))
	var quad := QuadMesh.new()
	# A célula tem 8,8 unidades de altura e a pessoa ocupa 7,5: esticada até 1,78 m na escala do palco.
	var tall := 9.75
	quad.size = Vector2(tall * 136.0 / 256.0, tall)
	quad.center_offset = Vector3(0, tall * 0.5 - 0.08, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var stools := []
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = PRESS.size()
	var half := PI / sides
	for i in PRESS.size():
		var spot: Array = PRESS[i]
		var a := deg_to_rad(float(spot[0]))
		# A beira da plataforma é um polígono: a distância cresce na direção das quinas.
		var edge := out / cos(wrapf(a, -half, half))
		var place := int(spot[2])
		var r: float = [edge + 0.95, edge - 1.5, edge - 1.1][place]
		var y: float = [ground - rng.randf_range(0.15, 0.75), 1.15, 0.0][place]
		var at := Vector3(sin(a) * r, y, cos(a) * r)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a + PI).scaled_local(Vector3.ONE * rng.randf_range(0.96, 1.03)), at))
		mm.set_instance_color(i, Color(1.0, 0.985, 0.96) * ([0.50, 0.60, 0.66][place] * rng.randf_range(0.82, 1.12)))
		mm.set_instance_custom_data(i, Color(float(spot[1]) / 12.0, rng.randf(), rng.randf(), 0.0))
		if place == 1:
			stools.append([Vector3(at.x, 0.55, at.z), Color("#101115"), a])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.extra_cull_margin = 2.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view._hall.add_child(mmi)
	var steel := FightView3D._mat(Color.WHITE, 0.6)
	steel.vertex_color_use_as_albedo = true
	steel.vertex_color_is_srgb = true
	view._cluster(view._hall, _box(2.6, 1.1, 2.2), steel, stools)
	return mat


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
	m.set_shader_parameter("marks", PcAssets.take("imagem/lona.png", "res://assets/arena/lona.png"))
	m.set_shader_parameter("folds", PcAssets.take("imagem/lona_dobra.png", "res://assets/arena/lona_dobra.png"))
	m.set_shader_parameter("weave", preload("res://assets/arena/lona_trama.png"))
	return m


## Alto e Ultra integram a luz até o primeiro sólido. O Equilibrado
## preserva o facho leve de borda suave, sem copiar a profundidade.
static func beam_material(tint: Color, radii: Vector2, volume: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if volume:
		m.shader = preload("res://scripts/ui/fight2d/shaft_volume.gdshader")
		m.set_shader_parameter(&"radii", radii)
		# Depois do foco, antes do alambrado, vapor e clarões da plateia.
		m.render_priority = -116
	else:
		m.shader = preload("res://scripts/ui/fight2d/beam_3d.gdshader")
	m.set_shader_parameter(&"tint", tint)
	return m


static func beam_mesh(radii: Vector2, volume: bool) -> CylinderMesh:
	var cone := CylinderMesh.new()
	cone.top_radius = radii.x
	cone.bottom_radius = radii.y
	cone.height = 1.0
	cone.radial_segments = 22 if volume else 14
	cone.cap_top = volume
	cone.cap_bottom = volume
	cone.rings = 0
	return cone


## Y mede a distância real da lente ao alvo. Um facho inclinado fica
## mais comprido sem alterar a seção circular nas duas extremidades.
static func aim_beam(source: Vector3, target: Vector3) -> Transform3D:
	var up := source - target
	var x := up.cross(Vector3.FORWARD).normalized()
	return Transform3D(Basis(x, up, x.cross(up).normalized()), (source + target) * .5)
