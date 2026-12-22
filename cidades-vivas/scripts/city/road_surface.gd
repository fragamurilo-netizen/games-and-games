class_name RoadSurface
extends RefCounted
## Malha do asfalto das ruas com coordenadas da própria rua (UV = lado e ao longo, UV2 = meia
## largura e vaga junto ao meio-fio, COLOR = largura da faixa, cruzamento e idade), que o shader
## rua.gdshader usa para pôr a trilha das rodas, a sarjeta, os remendos e as trincas no lugar
## certo. Também guarda os materiais de tinta gasta da sinalização horizontal.

static var _shader: Shader
static var _mats: Dictionary = {}

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _i := PackedInt32Array()


static func shader() -> Shader:
	if _shader == null:
		_shader = load("res://assets/shaders/rua.gdshader")
	return _shader


static func bind_asphalt(m: ShaderMaterial) -> void:
	Mats.bind_regions(m)
	const TEXTURES := "res://assets/textures/vias/"
	m.set_shader_parameter("asphalt_base", load(TEXTURES + "clean_asphalt_diff_1k.jpg"))
	m.set_shader_parameter("asphalt_aged", load(TEXTURES + "asphalt_04_diff_1k.jpg"))
	m.set_shader_parameter("asphalt_normal", load(TEXTURES + "clean_asphalt_nor_gl_1k.jpg"))
	m.set_shader_parameter("asphalt_rough", load(TEXTURES + "clean_asphalt_rough_1k.jpg"))


static func asphalt_mat() -> ShaderMaterial:
	if _mats.has("asfalto"):
		return _mats["asfalto"]
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("mode", 0)
	bind_asphalt(m)
	_mats["asfalto"] = m
	return m


static func paint_mat(col: Color, wear := 0.35) -> ShaderMaterial:
	## Tinta de faixa: furos onde gastou, sujeira de pneu. wear 0 = nova, 0,6 = quase apagada.
	var key := "tinta|%s|%.2f" % [col.to_html(), wear]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("mode", 1)
	m.set_shader_parameter("paint_color", col)
	m.set_shader_parameter("paint_wear", wear)
	_mats[key] = m
	return m


static func road_age(rd: RoadNet.Road) -> float:
	## Idade do asfalto da rua (0 recapeada agora, 1 velha), fixa pela semente e pelo id.
	var h := absi(hash(rd.id + str(DB.cfg("semente", 2026)))) % 1000
	var base := 0.35 + 0.55 * float(h) / 1000.0
	if rd.prio >= 3:
		base *= 0.7   # avenida principal é recapeada mais vezes
	return clampf(base, 0.0, 1.0)


func segment(rd: RoadNet.Road, t0: float, t1: float, y := 0.0) -> void:
	## Trecho da rua entre t0 e t1 (metros ao longo do eixo), na largura toda.
	var d := rd.dir()
	var right := Vector2(-d.y, d.x)
	var hw := rd.half
	var col := Color(clampf(rd.lw / 5.0, 0.0, 1.0), clampf(rd.median / 10.0, 0.0, 1.0), 0.0, road_age(rd))
	var uv2 := Vector2(hw, rd.park)
	# quebra o trecho em pedaços de até 20 m (precisão do UV e do relevo das trincas)
	var steps := maxi(1, ceili((t1 - t0) / 20.0))
	for k in steps:
		var ta := lerpf(t0, t1, float(k) / steps)
		var tb := lerpf(t0, t1, float(k + 1) / steps)
		var pa := rd.a + d * ta
		var pb := rd.a + d * tb
		var q := [pa - right * hw, pb - right * hw, pb + right * hw, pa + right * hw]
		var uvs := [Vector2(-hw, ta), Vector2(-hw, tb), Vector2(hw, tb), Vector2(hw, ta)]
		_quad(q, uvs, uv2, col, y)


func junction(rect: Rect2, age: float, y := 0.0) -> void:
	var q := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var uvs := []
	for p: Vector2 in q:
		uvs.append(p)
	_quad(q, uvs, Vector2(rect.size.x * 0.5, 0.0), Color(0.66, 0.0, 1.0, age), y)


func _quad(q: Array, uvs: Array, uv2: Vector2, col: Color, y: float) -> void:
	var base := _v.size()
	for k in 4:
		var p: Vector2 = q[k]
		_v.append(Vector3(p.x, y, p.y))
		_n.append(Vector3.UP)
		_c.append(col)
		_uv.append(uvs[k])
		_uv2.append(uv2)
	# frente para cima: Godot desenha a face da frente em sentido horário vista de cima
	var a := _v[base]
	var b := _v[base + 1]
	var c := _v[base + 2]
	if (b - a).cross(c - a).y > 0.0:
		_i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	else:
		_i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _i.is_empty():
		return mesh
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	arr[Mesh.ARRAY_INDEX] = _i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, asphalt_mat())
	return mesh
