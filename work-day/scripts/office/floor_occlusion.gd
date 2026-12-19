extends MultiMeshInstance3D
## Gera o mapa de contato do piso a partir da planta que está em uso.
## Um canal de 8 bits, com mipmaps, compartilhado por todas as salas do andar.

const DENSITY := 20
var _width: int
var _height: int
var _pixels := PackedByteArray()


func bake(layout: OfficeLayout) -> ImageTexture:
	_width = layout.W * DENSITY
	_height = layout.D * DENSITY
	_pixels.resize(_width * _height)
	_pixels.fill(255)
	for wall: Dictionary in layout.walls:
		var a: Vector2 = wall.a
		var b: Vector2 = wall.b
		var glass: bool = wall.kind in ["vidro", "fachada"]
		_stamp((a + b) * 0.5, (a - b).abs() * 0.5, 0.24 if glass else 0.46, 0.40 if glass else 0.62)
	for f: Dictionary in layout.furniture:
		var xf: Transform3D = f.xf
		for block: Array in f.def.get("bloqueia", []):
			var bounds := xf * AABB(Vector3(block[0], 0, block[1]), Vector3(block[2] - block[0], 0, block[3] - block[1]))
			var mid := bounds.get_center()
			var half := Vector2(bounds.size.x, bounds.size.z) * 0.5
			var open_base: bool = f.recipe in ["baia", "estacao", "mesa_diretor", "mesa_reuniao", "mesa_redonda", "sinuca"]
			_stamp(Vector2(mid.x, mid.z), half * 0.9, 0.40 if open_base else 0.28, 0.50 if open_base else 0.66)
	for slot: Dictionary in layout.slots:
		if slot.pose in ["sentado", "sentado_mesa", "sentado_reuniao"]:
			_stamp(Vector2(slot.pos.x, slot.pos.z), Vector2.ONE * 0.085, 0.40, 0.40)
	var image := Image.create_from_data(_width, _height, false, Image.FORMAT_L8, _pixels)
	_pixels.clear()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A sombra diminui suavemente na distância à caixa, sem cantos quadrados no halo.
## Usa o máximo da oclusão para evitar emendas pretas entre baias adjacentes.
func _stamp(center: Vector2, half: Vector2, radius: float, amount: float) -> void:
	center = center * DENSITY - Vector2.ONE * 0.5
	half *= DENSITY
	radius *= DENSITY
	var margin := half + Vector2.ONE * radius
	var x0 := maxi(0, floori(center.x - margin.x))
	var x1 := mini(_width, ceili(center.x + margin.x))
	var y0 := maxi(0, floori(center.y - margin.y))
	var y1 := mini(_height, ceili(center.y + margin.y))
	for y in range(y0, y1):
		var dy := maxf(0.0, absf(y - center.y) - half.y)
		var row := y * _width
		for x in range(x0, x1):
			var dx := maxf(0.0, absf(x - center.x) - half.x)
			var edge := sqrt(dx * dx + dy * dy)
			var weight := maxf(0.0, 1.0 - edge / radius)
			_pixels[row + x] = mini(_pixels[row + x], roundi(255 * (1.0 - amount * weight * weight)))

## O contato difuso das pessoas segue a posição visual dos corpos. Uma única
## malha instanciada atende o elenco inteiro, inclusive no nível sem SSAO.
func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0, 0.26, 0.7, 1])
	g.colors = PackedColorArray([Color(0.036, 0.03, 0.05, 0.50), Color(0.036, 0.03, 0.05, 0.34),
		Color(0.036, 0.03, 0.05, 0.06), Color(0.036, 0.03, 0.05, 0.0)])
	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.gradient = g
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = texture
	mat.render_priority = -8
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.92, 0.75)
	plane.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = plane


func _process(_dt: float) -> void:
	var actors := get_tree().get_nodes_in_group("work_day_workers")
	if actors.size() > multimesh.instance_count:
		multimesh.instance_count = nearest_po2(actors.size())
	var count := 0
	for actor: Node3D in actors:
		if not actor.is_visible_in_tree() or actor.get_parent() != get_parent().get_parent():
			continue
		var xf := global_transform.affine_inverse() * actor.global_transform
		if absf(xf.origin.y) > 0.10:
			continue
		xf.origin.y = 0.011
		multimesh.set_instance_transform(count, xf)
		count += 1
	multimesh.visible_instance_count = count
