extends Node3D
## Continuação da planta da recepção. Postes, bancos e floreiras bloqueiam a mesma grade A*.
var _mb := MeshBatch.new()
var _layout: OfficeLayout
var _colliders: Array[AABB] = []

func build(layout: OfficeLayout) -> Array[AABB]:
	_layout = layout
	var sidewalk := _mat("concreto", "#a7aaa3", "#92978e")
	var road := _mat("concreto", "#383d47", "#30353d")
	var paving := _mat("concreto", "#696a70", "#545b66")
	var pale := _mat("concreto", "#dbd3bd", "#aba391")
	var metal := _mat("liso", "#343c44", "#242c37")
	var timber := Mats.surface("nogueira_movel")
	var garden := _mat("grama", "#485947", "#62654c")
	var stone := _mat("concreto", "#778074", "#536150")
	var glass := Mats.glass(Color("#96b4bc"), 0.32)
	_box(Vector3(8, 0.006, 15), Vector3(16, 0.014, 6), sidewalk)
	_box(Vector3(8, 0.007, 21), Vector3(16, 0.014, 6), road)
	_box(Vector3(8, 0.009, 25.5), Vector3(16, 0.018, 3), sidewalk)
	_box(Vector3(8, 0.01, 28), Vector3(16, 0.02, 2), paving)
	for z: float in [17.89, 24.13]:
		_box(Vector3(8, 0.023, z), Vector3(16, 0.025, 0.16), pale)
	for x in range(1, 15, 3):
		if x != 10:
			_box(Vector3(x, 0.019, 21.0), Vector3(1.48, 0.007, 0.08), pale)
	for i in 7:
		_box(Vector3(11.8, 0.02, 18.55 + i * 0.82), Vector3(2.25, 0.008, 0.45), pale)
	for x in range(1, 16):
		_box(Vector3(x, 0.017, 15), Vector3(0.028, 0.007, 5.69), paving)
	for z: float in [13.2, 14.4, 15.6, 16.8, 24.6, 25.8]:
		_box(Vector3(8, 0.017, z), Vector3(15.98, 0.007, 0.028), paving)
	# A marquise encontra a soleira. Não há fachada falsa bloqueando quem sai.
	_box(Vector3(8, 2.96, 12.65), Vector3(15.9, 0.24, 1.48), metal)
	_sign("ACESSO  •  EMPRESAS", Vector3(11.91, 2.92, 13.41), 0.0043)
	var shelter := Vector3(4.3, 0, 16.65)
	for x: float in [-1.56, 1.56]:
		_solid(shelter + Vector3(x, 1.14, 0), Vector3(0.112, 2.28, 0.12), metal)
	_box(shelter + Vector3(0, 2.28, -0.27), Vector3(3.66, 0.12, 1.46), metal)
	_solid(shelter + Vector3(0, 1.26, 0.06), Vector3(3.08, 1.75, 0.052), glass)
	_solid(shelter + Vector3(0, 0.44, -0.30), Vector3(2.82, 0.10, 0.43), timber)
	for x: float in [-1.07, 1.07]:
		_box(shelter + Vector3(x, 0.23, -0.30), Vector3(0.12, 0.40, 0.28), metal)
	_sign("PARADA  •  CENTRO", shelter + Vector3(0, 2.15, -1.00), 0.0040, PI)
	_solid(Vector3(7.0, 0.71, 16.44), Vector3(0.072, 1.42, 0.075), metal)
	_box(Vector3(7.0, 1.56, 16.40), Vector3(0.76, 0.48, 0.11), pale)
	_sign("12  /  24", Vector3(7.0, 1.61, 16.33), 0.0037, PI)
	for x: float in [2.75, 7.7, 13.7]:
		_solid(Vector3(x, 0.16, 27.4), Vector3(2.62, 0.32, 1.72), stone)
		_box(Vector3(x, 0.326, 27.4), Vector3(2.48, 0.11, 1.57), garden)
		_box(Vector3(x, 1.42, 27.4), Vector3(0.21, 2.77, 0.26), timber)
		for off: Vector3 in [Vector3.ZERO, Vector3(-0.58, -0.35, 0.22), Vector3(0.66, 0.18, -0.23)]:
			var leaf := SphereMesh.new()
			leaf.radial_segments = 10
			leaf.rings = 5
			leaf.radius = 0.98
			leaf.height = 1.42
			var mesh := MeshInstance3D.new()
			mesh.mesh = leaf
			mesh.material_override = garden
			mesh.position = Vector3(x, 3.0, 27.4) + off
			add_child(mesh)
	for p: Vector3 in [Vector3(1.1, 0, 16.82), Vector3(14.8, 0, 16.82), Vector3(9.3, 0, 24.52)]:
		_solid(p + Vector3.UP * 1.55, Vector3(0.11, 3.10, 0.12), metal)
		_box(p + Vector3(0.0, 3.14, 0.27), Vector3(0.36, 0.12, 0.62), metal)
		var lamp := OmniLight3D.new()
		lamp.position = p + Vector3(0.0, 2.98, 0.26)
		lamp.light_color = Color("#ffe1b3")
		lamp.light_energy = 1.15
		lamp.omni_range = 7.0
		add_child(lamp)
	_box(Vector3(8, 0.17, 28.94), Vector3(16, 0.35, 0.12), stone)
	_context(sidewalk, road, metal, pale)
	var sky_fill := DirectionalLight3D.new()
	sky_fill.light_color = Color("#a5bcdb")
	sky_fill.light_energy = 0.23
	sky_fill.rotation_degrees = Vector3(-34.0, 32.0, 0.0)
	add_child(sky_fill)
	var bulk := MeshInstance3D.new()
	bulk.mesh = _mb.commit()
	add_child(bulk)
	_mb = null
	return _colliders

# Quarteirão de fundo: faz a rua continuar no enquadramento das câmeras baixas.
# Esses volumes são uma moldura da rua, não novos endereços acessíveis.
func _context(sidewalk: Material, road: Material, metal: Material, pale: Material) -> void:
	var park := _mat("concreto", "#66726a", "#565f59")
	var brick := _mat("tijolo", "#775a4d", "#674b43")
	var stone := _mat("concreto", "#898781", "#65696e")
	var plaster := _mat("concreto", "#cec0a2", "#978c76")
	var pane := _mat("liso", "#253246", "#283845")
	var soft_lit := Mats.surface({"p": "liso", "a": "#c8aa78", "e": 0.42, "ec": "#c09a70"})
	_box(Vector3(8, -0.46, 20), Vector3(128, 0.70, 111), park)
	_box(Vector3(8, -0.042, 21), Vector3(128, 0.06, 6), road)
	_box(Vector3(8, -0.040, 15), Vector3(98, 0.062, 6), sidewalk)
	_box(Vector3(8, -0.040, 26), Vector3(98, 0.062, 4), sidewalk)
	for x in range(-40, 55, 3):
		if x < 0 or x > 16:
			_box(Vector3(x, -0.003, 21.0), Vector3(1.5, 0.016, 0.08), pale)
	var street_blocks := [
		[-25.5, 15.0, 16.2, 3, brick], [-11.6, 11.0, 12.2, 2, stone],
		[1.9, 13.0, 17.3, 4, plaster], [14.3, 10.2, 16.2, 3, brick],
		[27.2, 13.3, 18.7, 4, stone], [42.7, 15.0, 17.8, 5, plaster],
	]
	for k in street_blocks.size():
		var row: Array = street_blocks[k]
		var cx := float(row[0])
		var width := float(row[1])
		var depth := float(row[2])
		var n := int(row[3])
		var shell: Material = row[4]
		var front := 32.0 + 0.4 * float(k % 2)
		var h := 3.25 + n * 2.56
		_box(Vector3(cx, h * 0.5, front + depth * 0.5), Vector3(width, h, depth), shell)
		_box(Vector3(cx, 3.08, front - 0.50), Vector3(width * 0.92, 0.20, 1.02), metal)
		_box(Vector3(cx, h + 0.13, front + depth * 0.5), Vector3(width + 0.21, 0.26, depth + 0.22), stone)
		for j in range(1, 5):
			var x := cx + width * (float(j) / 5.0 - 0.5)
			_box(Vector3(x, 1.38, front - 0.034), Vector3(width * 0.17, 2.21, 0.078), pane)
			for a in n:
				var y := 4.46 + a * 2.56
				_box(Vector3(x, y, front - 0.045), Vector3(1.39, 1.63, 0.08), metal)
				_box(Vector3(x, y, front - 0.092), Vector3(1.25, 1.44, 0.03),
					soft_lit if (j * 3 + a * 5 + k) % 7 < 3 else pane)
				_box(Vector3(x, y - 0.81, front - 0.16), Vector3(1.6, 0.085, 0.30), pale)
	# Blocos laterais deixam a moldura urbana presente quando a câmera vira.
	for x: float in [-19.5, 25.8]:
		_box(Vector3(x, 4.15, 8.9), Vector3(13.7, 8.3, 14.1), brick if x < 0.0 else stone)
		_box(Vector3(x, 2.96, 16.12), Vector3(12.5, 0.17, 1.29), metal)
		for col in 6:
			for level in 3:
				_box(Vector3(x - 5.4 + col * 2.16, 1.43 + level * 2.6, 15.985), Vector3(1.46, 1.62, 0.10),
					soft_lit if (col + level) % 3 == 0 else pane)
	# Laterais do lote: muretas só no passeio, sem fechar a rua decorativa.
	for x: float in [0.12, 15.87]:
		for z: float in [14.6, 26.0]:
			_solid(Vector3(x, 0.22, z), Vector3(0.24, 0.44, 2.62), stone)

func _mat(kind: String, a: String, b: String) -> Material:
	return Mats.surface({"p": kind, "a": a, "b": b, "s": 0.66, "r": 0.86})

func _box(p: Vector3, size: Vector3, mat: Material) -> void:
	_mb.box(Transform3D(Basis.IDENTITY, p), size, mat, Color.WHITE, true)

func _solid(p: Vector3, size: Vector3, mat: Material) -> void:
	_box(p, size, mat)
	_layout._block_rect(Transform3D(Basis.IDENTITY, p), Rect2(-size.x * 0.5, -size.z * 0.5, size.x, size.z))
	_colliders.append(AABB(p - size * 0.5, size))

func _sign(value: String, p: Vector3, scale_: float, turn := 0.0) -> void:
	var sign_ := Label3D.new()
	sign_.text = value
	sign_.font_size = 34
	sign_.pixel_size = scale_
	sign_.outline_size = 6
	sign_.modulate = Color("#fff3d6")
	sign_.position = p
	sign_.rotation.y = turn
	add_child(sign_)
