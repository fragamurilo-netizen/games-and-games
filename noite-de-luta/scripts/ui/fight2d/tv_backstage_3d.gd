extends Node3D
## Os bastidores (4.63): o corredor de serviço por onde o atleta vem antes do túnel. Bloco pintado, piso polido, dutos e
## luminárias no teto, portas de vestiário, caixas de equipamento encostadas e o cartaz da noite. Fica embaixo da arena,
## fechado dos quatro lados, e só existe enquanto a câmera está lá.
##
## Medidas em unidades do palco. O corredor vai de -FAR a +NEAR no eixo X; quem entra anda para +X.

const FAR := 62.0
const NEAR := 15.0
const WIDE := 13.4
const TALL := 12.7
## Onde fica no mundo: fora do alcance de qualquer câmera da arena.
const PLACE := Vector3(-30.0, -96.0, 0.0)
const STEP := 9.0

var view: FightView3D
var _walls: Array[ShaderMaterial] = []
var _sign: StandardMaterial3D
var _door_word: Label3D
var _wall_word: Label3D
var _names: Array[Label3D] = []
var _board: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _who := -1


func setup(host: FightView3D) -> void:
	view = host
	position = PLACE
	var half := WIDE * 0.5
	_shell(0, Vector3(-FAR, 0, -half), Vector3(FAR + NEAR, 0, 0), Vector3(0, TALL, 0))
	_shell(0, Vector3(NEAR, 0, half), Vector3(-FAR - NEAR, 0, 0), Vector3(0, TALL, 0))
	_shell(0, Vector3(-FAR, 0, half), Vector3(0, 0, -WIDE), Vector3(0, TALL, 0))
	_shell(0, Vector3(NEAR, 0, -half), Vector3(0, 0, WIDE), Vector3(0, TALL, 0))
	_shell(1, Vector3(-FAR, 0, half), Vector3(FAR + NEAR, 0, 0), Vector3(0, 0, -WIDE))
	_shell(2, Vector3(-FAR, TALL, -half), Vector3(FAR + NEAR, 0, 0), Vector3(0, 0, WIDE))
	_ceiling(half)
	_doors(half)
	_gear(half)
	_lights()


func _paint(part: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/tv_backstage_3d.gdshader")
	m.set_shader_parameter("part", part)
	m.set_shader_parameter("lamps", Vector4(TALL - 0.5, STEP, 5.6, 0.5))
	m.set_shader_parameter("band", view._org.darkened(0.12))
	_walls.append(m)
	return m


## Um plano com o UV em unidades: `a` é o canto, `u` o comprimento, `h` a outra medida.
func _shell(part: int, a: Vector3, u: Vector3, h: Vector3) -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := u.cross(h).normalized()
	var long := u.length()
	var tall := h.length()
	# Fatias: a luz de ponto precisa de vértices quando o renderizador é o simples, e o bloco fica inteiro no UV.
	var cells := maxi(1, int(long / 6.0))
	for i in cells:
		var p := a + u * (float(i) / cells)
		var q := a + u * (float(i + 1) / cells)
		var x0 := long * i / cells
		var x1 := long * (i + 1) / cells
		for corner: Array in [[p, x0, 0.0], [q + h, x1, tall], [q, x1, 0.0], [p, x0, 0.0], [p + h, x0, tall], [q + h, x1, tall]]:
			t.set_normal(n)
			t.set_tangent(Plane(u.normalized(), 1.0))
			t.set_uv(Vector2(corner[1], corner[2]))
			t.add_vertex(corner[0])
	_put(t.commit(), _paint(part), Vector3.ZERO)


func _put(mesh: Mesh, mat: Material, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _pipe(radius: float, mat: Material, y: float, z: float, from := -FAR, to := NEAR) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = to - from
	tube.radial_segments = 14
	tube.rings = 1
	var mi := _put(tube, mat, Vector3((from + to) * 0.5, y, z))
	mi.rotation.z = PI * 0.5


func _ceiling(half: float) -> void:
	var tin := FightView3D._mat(Color("#8A8D90"), 0.42)
	tin.metallic = 0.55
	var dark := FightView3D._mat(Color("#25272B"), 0.6)
	_pipe(1.05, tin, TALL - 1.35, -half + 1.7)
	_pipe(0.20, FightView3D._mat(Color("#9C2A22"), 0.45), TALL - 0.85, half - 1.1)
	_pipe(0.15, tin, TALL - 1.15, half - 1.9)
	_pipe(0.15, dark, TALL - 1.15, half - 2.4)
	# Braçadeiras do duto e da tubulação.
	var x := -FAR + 3.0
	while x < NEAR:
		_put(ArenaSet._box(0.14, 2.3, 2.3), tin, Vector3(x, TALL - 1.35, -half + 1.7))
		_put(ArenaSet._box(0.10, 0.12, 2.2), dark, Vector3(x, TALL - 0.95, half - 1.7))
		x += 7.5
	var tube := view._lit(Color("#FFF6EA"))
	tube.vertex_color_use_as_albedo = false
	tube.albedo_color = Color(1.35, 1.28, 1.18)
	x = STEP * 0.5 - STEP * floorf((FAR - 2.0) / STEP)
	while x < NEAR - 2.0:
		_put(ArenaSet._box(6.0, 0.34, 1.3), dark, Vector3(x, TALL - 0.28, 0))
		_put(ArenaSet._box(5.6, 0.10, 0.9), tube, Vector3(x, TALL - 0.48, 0))
		x += STEP


func _doors(half: float) -> void:
	var slab := FightView3D._mat(Color("#39414B"), 0.45)
	var frame := FightView3D._mat(Color("#1B1D21"), 0.5)
	var steel := FightView3D._mat(Color("#B9BCC0"), 0.3)
	steel.metallic = 0.8
	var window := view._lit(Color("#DDE6EA"))
	window.vertex_color_use_as_albedo = false
	window.albedo_color = Color("#B8C4C8")
	for spot: Array in [[-13.0, -1.0], [-33.0, -1.0], [-24.0, 1.0], [-49.0, 1.0]]:
		var x: float = spot[0]
		var sd: float = spot[1]
		var z := sd * half
		_put(ArenaSet._box(5.0, 10.0, 0.24), frame, Vector3(x, 5.0, z))
		_put(ArenaSet._box(4.3, 9.6, 0.34), slab, Vector3(x, 4.8, z))
		_put(ArenaSet._box(0.16, 1.2, 0.52), steel, Vector3(x + 1.7, 4.6, z))
		_put(ArenaSet._box(0.62, 2.3, 0.37), window, Vector3(x - 1.1, 6.7, z))
	# A placa do vestiário: caixa de luz na cor do canto.
	_sign = view._lit(Color.WHITE)
	_sign.vertex_color_use_as_albedo = false
	_put(ArenaSet._box(4.6, 1.35, 0.30), _sign, Vector3(-13.0, 10.9, -half + 0.1))
	_door_word = view._print("", Vector3(-13.0, 10.9, -half + 0.27), Color.WHITE, 4.1, 0.95, self)
	# Porta dupla no fundo, com a saída acesa.
	for z: float in [-2.2, 2.2]:
		_put(ArenaSet._box(0.34, 9.8, 4.2), slab, Vector3(-FAR, 4.9, z))
		_put(ArenaSet._box(0.38, 2.4, 0.7), window, Vector3(-FAR, 6.8, z - signf(z) * 1.1))
	var way := view._lit(Color.WHITE)
	way.vertex_color_use_as_albedo = false
	way.albedo_color = Color("#1E9E58")
	_put(ArenaSet._box(0.3, 1.1, 3.4), way, Vector3(-FAR + 0.15, 10.9, 0))
	var word := view._print(I18n.t("SAÍDA"), Vector3(-FAR + 0.32, 10.9, 0), Color.WHITE, 2.8, 0.75, self)
	word.rotation.y = PI * 0.5
	# O caminho pintado na parede, grande, do lado de quem vê o rosto dele.
	_wall_word = view._print("", Vector3(-31.0, 7.6, half - 0.06), Color(1, 1, 1, 0.82), 15.0, 2.5, self)
	_wall_word.rotation.y = PI


## Caixas de equipamento, cabos, extintor e o cartaz da noite.
func _gear(half: float) -> void:
	var box := FightView3D._mat(Color("#15171B"), 0.5)
	var edge := FightView3D._mat(Color("#A9ADB2"), 0.34)
	edge.metallic = 0.75
	var put_case := func(at: Vector3, size: Vector3) -> void:
		_put(ArenaSet._box(size.x, size.y, size.z), box, at + Vector3.UP * size.y * 0.5)
		for y: float in [0.06, size.y * 0.66, size.y - 0.06]:
			_put(ArenaSet._box(size.x + 0.08, 0.14, size.z + 0.08), edge, at + Vector3.UP * y)
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.5, 0.5]:
				_put(ArenaSet._box(0.16, size.y, 0.16), edge, at + Vector3(sx * size.x, size.y * 0.5, sz * size.z))
	put_case.call(Vector3(-21.5, 0.3, -half + 1.35), Vector3(5.2, 3.3, 2.5))
	put_case.call(Vector3(-27.0, 0.3, -half + 1.25), Vector3(4.2, 5.2, 2.3))
	put_case.call(Vector3(-21.9, 3.6, -half + 1.35), Vector3(3.6, 1.9, 2.2))
	put_case.call(Vector3(-39.5, 0.3, half - 1.3), Vector3(5.6, 3.6, 2.4))
	put_case.call(Vector3(-42.0, 0.3, -half + 1.3), Vector3(6.0, 4.4, 2.4))
	put_case.call(Vector3(-5.0, 0.3, half - 1.25), Vector3(4.6, 3.0, 2.2))
	var rubber := FightView3D._mat(Color("#0B0B0D"), 0.75)
	_pipe(0.13, rubber, 0.13, half - 2.85)
	_pipe(0.13, rubber, 0.13, half - 3.15)
	var red := CylinderMesh.new()
	red.top_radius = 0.42
	red.bottom_radius = 0.42
	red.height = 2.5
	_put(red, FightView3D._mat(Color("#B3201C"), 0.3), Vector3(-17.6, 4.2, -half + 0.5))
	# Cartaz da noite, com a marca da casa e os dois nomes.
	_board = FightView3D._mat(Color("#0D0F14"), 0.5)
	_put(ArenaSet._box(6.4, 8.4, 0.16), _board, Vector3(-15.5, 6.4, half - 0.02))
	for line: Array in [[view._logo.to_upper(), 9.2, 1.2], ["", 6.9, 1.7], ["X", 5.5, 0.8], ["", 4.1, 1.7]]:
		var word := view._print(String(line[0]), Vector3(-15.5, line[1], half - 0.13), Color.WHITE, 5.4, line[2], self)
		word.rotation.y = PI
		_names.append(word)


func _lights() -> void:
	var count := 2 if view._quality.level == 0 else 4
	for i in count:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 19.0
		lamp.omni_attenuation = 0.9
		lamp.light_energy = 2.3
		lamp.light_color = Color("#FFF1DE")
		lamp.light_specular = 0.25
		lamp.position = Vector3(STEP * 0.5 - STEP * 1.9 * (i + 0.35), TALL - 1.9, 0)
		add_child(lamp)
		_lamps.append(lamp)


## Troca de atleta: a placa do vestiário, o caminho na parede e o cartaz.
func dress(who: int) -> void:
	if who == _who:
		return
	_who = who
	var tint := UIColors.CORNER_RED if who == 0 else UIColors.CORNER_BLUE
	_sign.albedo_color = tint.darkened(0.15)
	_fit(_door_word, I18n.t("CANTO VERMELHO") if who == 0 else I18n.t("CANTO AZUL"), 4.1, 0.95)
	_fit(_wall_word, (I18n.t("RINGUE") if view.brain.ring else I18n.t("OCTÓGONO")) + "  >>", 15.0, 2.5)
	var cast: Array = view.brain._wk.cast
	for i in 2:
		_fit(_names[1 + i * 2], String(cast[i].screen_name), 5.4, 1.7)


static func _fit(word: Label3D, text: String, wide: float, tall: float) -> void:
	word.text = text
	word.pixel_size = minf(tall / 100.0, wide / maxf(1.0, word.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 100).x))
