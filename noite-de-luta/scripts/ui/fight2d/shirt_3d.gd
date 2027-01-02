extends RefCounted
## A camiseta de pano. Frente, costas, mangas e gola são cortadas como as de verdade e costuradas numa malha só, solta em
## cima do corpo do atleta. Quem move o pano é o simulador do próprio motor, num espaço só dela; o corpo entra nele como
## treze sólidos tirados da pele deste atleta, posados a cada quadro. A conta é feita em metros e no quadril de quem veste:
## a volta da arena, os cortes de câmera e a posição no mapa não chegam ao tecido, só a aceleração deles.
## A malha de controle tem poucas centenas de pontos. O desenho é a superfície lisa que passa por eles (`shirt.gdshader`), e os
## pesos dessa superfície já vêm prontos em `FILE` (tools/modelagem/roupa).
const FILE := "res://data/world/camiseta3d.bin"
## As outras peças do mesmo molde: o roupão do pugilista e o moletom de manga comprida.
const FILES := {"": FILE, "roupao": "res://data/world/roupao3d.bin", "moletom": "res://data/world/moletom3d.bin"}
const SHADER := preload("res://scripts/ui/fight2d/shirt.gdshader")
const ShirtArt := preload("res://scripts/ui/fight2d/shirt_art.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
## Unidades da luta por metro.
const M := 3.85
## Pontos por linha das texturas.
const WIDE := 64
const ROW := 1024
## Quantas camisetas o simulador move ao mesmo tempo; as outras acompanham o esqueleto, já com o caimento assentado.
const LIVE := [3, 4, 8, 12]
## Folga entre a pele e o pano, em metros: a superfície lisa passa um pouco para dentro da malha de controle.
const AIR := 0.011
## Quanto o meio da boca da manga pode fugir do meio do braço, em metros, antes de ser um pano solto.
const SLIP := 0.11
## Altura da axila no molde, em metros a partir do quadril.
const ARMPIT := 0.40
## Calção ou calça por baixo, no quadril e na coxa.
const SHORTS := 0.016
const LOW := [Human3D.B_PELVIS, Human3D.B_WAIST, 5, 10]
const LEGS := [5, 10]

static var _books := {}
static var _lock := Mutex.new()
static var _weights := {}
static var _live := 0

# As tabelas de pose do boneco (as mesmas dele, não uma cópia). Guardar o boneco inteiro prenderia um no outro para sempre.
var _skel: Skeleton3D
var _world: Dictionary
var _rests: Array[Transform3D]
var _inv: Array[Transform3D]
var mesh_i: MeshInstance3D
var mat: ShaderMaterial
## Pontos da malha de controle no corpo em repouso, em metros.
var rest := PackedVector3Array()
var level := ""
var _space: RID
var _cloth: RID
var _rids: Array[RID] = []
var _solids: Array = []
var _pins := PackedInt32Array()
var _first := [0, 0]
var _rows := 0
var _ring := 0
var _shape: ArrayMesh
var _img_size := Vector2i.ZERO
var _tex: ImageTexture
var _origin := Vector3.ZERO
var _speed := Vector3.ZERO
var _was := {}
var _seen := 0
var _awake := false


## Qual peça é esta, pela chave de `FILES`.
var kind := ""
var _book := {}


func _open() -> Dictionary:
	if not _book.is_empty():
		return _book
	_lock.lock()
	if not _books.has(kind):
		var b := FileAccess.get_file_as_bytes(FILES[kind])
		var head := b.decode_s32(4)
		var info: Dictionary = JSON.parse_string(b.slice(16, 16 + head).get_string_from_utf8())
		_books[kind] = {"id": info.nomes, "onde": info, "tudo": b.slice(16 + head, 16 + head + b.decode_s32(12)).decompress(b.decode_s32(8), FileAccess.COMPRESSION_ZSTD)}
	_book = _books[kind]
	_lock.unlock()
	return _book


func _bytes(name: String) -> PackedByteArray:
	_open()
	return _bytes_free(name)


func _bytes_free(name: String) -> PackedByteArray:
	var b := _book
	var at: Array = b.onde[name]
	var size: int = {"u1": 1, "i1": 1, "i2": 2, "f2": 2, "f4": 4, "i4": 4}[at[0]]
	for n: float in at[1]:
		size *= int(n)
	return (b.tudo as PackedByteArray).slice(int(at[2]), int(at[2]) + size)


func _ints(name: String) -> PackedInt32Array:
	var raw := _bytes(name)
	var out := PackedInt32Array()
	out.resize(raw.size() / 2)
	for i in out.size():
		out[i] = raw.decode_u16(i * 2)
	return out


func _halves(name: String) -> PackedFloat32Array:
	var raw := _bytes(name)
	var out := PackedFloat32Array()
	out.resize(raw.size() / 2)
	for i in out.size():
		out[i] = raw.decode_half(i * 2)
	return out


func _points(name: String) -> PackedVector3Array:
	return _bytes(name).to_vector3_array()


## `still`: gente de fundo, que nunca chega perto da câmera. `crew`: quem trabalha no córner; duas vagas do simulador
## ficam sempre para os atletas.
static func make(b: Human3D, look := {}, still := false, crew := false) -> RefCounted:
	var s := new()
	s._make(b, look, still, crew)
	return s


func _make(b: Human3D, look: Dictionary, still: bool, crew: bool) -> void:
	kind = String(look.get("piece", ""))
	_skel = b.skel
	_world = b._world
	_rests = b.rests
	_inv = b._inv
	var grade := clampi(Quality.of("corpo"), 0, LIVE.size() - 1)
	var moves := Quality.of("pano")
	live = not still and moves > 0 and _live < int(LIVE[grade if moves == 2 else 0]) - (2 if crew else 0)
	level = ("" if kind == "" else kind + "_") + ("medio" if live and grade >= Quality.HIGH else "celular")
	_fit(b, float(look.get("length", 0.95)))
	_draw_mesh(b, int(_open().id.niveis[level][1]))
	dress(look)
	if live:
		_live += 1
		_solid(b.shape_pos)


## Move o pano de verdade. Falso: a malha segue os ossos, como a pele.
var live := true


## Veste ou guarda. Guardada, o pano para de custar.
func wear(on: bool) -> void:
	mesh_i.visible = on
	_awake = false
	if live:
		PhysicsServer3D.space_set_active(_space, on)


## O que o boneco veste: as cores da ficha dele e o que a cena pediu em `tee_look`.
static func look_of(r: Rig2D) -> Dictionary:
	var look := r.tee_look.duplicate()
	look.merge({"main": r.tee_cloth if r.tee else r.shirt, "trim": r.trim})
	if r.outfit == "suit":
		# O molde é o do moletom de manga comprida; lapela, botão e camisa por baixo são do desenho.
		return {"piece": "moletom", "length": 1.0, "main": r.shirt, "trim": r.trim, "jacket": 1 if r.duty == "locutor" else (0 if r.fem else 2)}
	if r.outfit == "walk" and not look.has("piece"):
		look["piece"] = r.cloth_piece()
	if String(look.get("piece", "")) != "":
		# O moletom para no alto da coxa, para o calção aparecer.
		look["length"] = 0.88 if look.piece == "moletom" else 1.0
	if String(look.get("last", "")) != "":
		look["sheet"] = ShirtArt.sheet(look)
	return look


## Cores, estampas e acabamento. `look`: {"main", "trim", "rib", "ink", "design", "seed", "sheet" (ShirtArt), "marks" (nomes),
## "worn", "damp"}.
func dress(look: Dictionary) -> void:
	var main: Color = look.get("main", Color("#17181C"))
	mat.set_shader_parameter("main_c", main)
	mat.set_shader_parameter("trim_c", look.get("trim", Color("#C8A040")))
	mat.set_shader_parameter("rib_c", look.get("rib", main))
	mat.set_shader_parameter("ink_c", look.get("ink", Color("#23252B") if main.get_luminance() > 0.45 else Color("#EDEBE4")))
	mat.set_shader_parameter("piece", 3 if look.has("jacket") else ["", "roupao", "moletom"].find(kind))
	mat.set_shader_parameter("neckwear", int(look.get("jacket", 0)))
	mat.set_shader_parameter("design", int(look.get("design", 0)))
	mat.set_shader_parameter("seed", float(posmod(int(look.get("seed", 0)), 97)) / 97.0)
	mat.set_shader_parameter("worn", float(look.get("worn", 0.25)))
	mat.set_shader_parameter("damp", float(look.get("damp", 0.0)))
	mat.set_shader_parameter("print_on", float(look.get("sheet") != null))
	if look.get("sheet") != null:
		mat.set_shader_parameter("prints", look.sheet)
	var names: Array = look.get("marks", [])
	if not names.is_empty():
		var sheet := KitBrands.sheet(names)
		mat.set_shader_parameter("marks", sheet.map)
		mat.set_shader_parameter("mark_size", sheet.size)


# --- O corte no corpo deste atleta ---------------------------------------------------------------

## Leva o molde do corpo médio para este. Da axila para cima e na manga, cada ponto anda o que a pele vizinha dele andou do
## corpo médio para este atleta. Da axila para baixo a camiseta é um tubo reto: quem manda é a parte mais larga do tronco.
## `length`: comprimento da axila à barra; 1 é o uniforme longo, 0,88 a camisa de treino.
func _fit(b: Human3D, length: float) -> void:
	var id: Dictionary = _open().id
	rest = _points(level + "_ponto")
	var share := _bytes(level + "_manga").to_float32_array()
	var near := _ints(level + "_pele")
	var pull := _halves(level + "_pele_peso")
	var mean := _points(level + "_media")
	var p := b.shape_pos
	var k := 1.0 / M
	var tall: float = b.joint_pos["l-shoulder"].y * k / float(id.juntas["0"]["l-shoulder"][1])
	var marks := _ints("regua")
	var flat := _points("regua_media")
	var wide := 0.0
	var deep := 0.0
	var mid := 0.0
	var mid0 := 0.0
	for i: int in [1, 2, 3, 4]:
		var q := i * 4
		var w := (p[marks[q + 2]].z - p[marks[q + 3]].z) * k / (flat[q + 2].z - flat[q + 3].z)
		var d := (p[marks[q]].x - p[marks[q + 1]].x) * k / (flat[q].x - flat[q + 1].x)
		# O meio do tronco mais estreito não aperta a camiseta.
		wide = maxf(wide, w * (1.0 if i != 2 else 0.86))
		deep = maxf(deep, d * (1.0 if i != 2 else 0.90))
		if i == 3:
			mid = (p[marks[q]].x + p[marks[q + 1]].x) * 0.5 * k
			mid0 = (flat[q].x + flat[q + 1].x) * 0.5
	var moved := PackedVector3Array()
	moved.resize(rest.size())
	for i in rest.size():
		var v := rest[i]
		var own := v - mean[i]
		for n in 8:
			own += p[near[i * 8 + n]] * (pull[i * 8 + n] * k)
		var trunk := 1.0 - minf(1.0, share[i * 2] * 4.0)
		var loose := (1.0 - smoothstep(0.30, 0.42, v.y)) * trunk
		own.x = lerpf(own.x, mid + (v.x - mid0) * deep, loose)
		own.z = lerpf(own.z, v.z * wide, loose)
		# A altura só obedece à pele no ombro e na gola: dali para baixo o pano não estica.
		own.y = lerpf(own.y, (v.y if v.y > ARMPIT else ARMPIT + (v.y - ARMPIT) * length) * tall, (1.0 - smoothstep(0.42, 0.54, v.y)) * trunk)
		moved[i] = own - v
	_ease(moved)
	for i in rest.size():
		rest[i] += moved[i]
	_sag = _points(level + "_caido")
	if not live:
		for i in rest.size():
			rest[i] += _sag[i]
	_bones = _bytes(level + "_osso")
	_pull = _halves(level + "_osso_peso")
	_pins = _ints(level + "_gola")
	if _open().onde.has(level + "_ante"):
		_fore = _bytes(level + "_ante").to_float32_array()
	var row := 0
	for i in range(0, share.size(), 2):
		if share[i] > 0.0:
			row = i / 2
			break
	# Mangas no fim da lista, uma fileira de cada vez: esquerda e direita.
	_first = [row, row + (rest.size() - row) / 2]
	_ring = 1
	while _ring < rest.size() - row and is_equal_approx(share[(row + _ring) * 2], share[row * 2]):
		_ring += 1
	_rows = (rest.size() - row) / 2 / _ring
	for i in _rows:
		_share.append(share[(row + i * _ring) * 2])


## O pano não copia o relevo do corpo: a diferença entre um corpo e outro passa para ele alisada pela trama.
func _ease(moved: PackedVector3Array) -> void:
	var quads := _ints(level + "_quadro")
	for pass_n in 4:
		var sum := PackedVector3Array()
		var count := PackedInt32Array()
		sum.resize(moved.size())
		count.resize(moved.size())
		for i in range(0, quads.size(), 4):
			var mid := moved[quads[i]] + moved[quads[i + 1]] + moved[quads[i + 2]] + moved[quads[i + 3]]
			for k in range(i, i + 4):
				sum[quads[k]] += mid
				count[quads[k]] += 4
		for i in moved.size():
			if count[i] > 0:
				moved[i] = sum[i] / count[i]


var _share := PackedFloat32Array()
var _fore := PackedFloat32Array()
## Quanto cada ponto desce e anda do corte até assentar no corpo parado.
var _sag := PackedVector3Array()
## Os quatro ossos que levam cada ponto, com os pesos da pele vizinha.
var _bones := PackedByteArray()
var _pull := PackedFloat32Array()


# --- O desenho -----------------------------------------------------------------------------------

func _draw_mesh(b: Human3D, count: int) -> void:
	_lock.lock()
	if not _weights.has(level):
		var raw := _bytes_free(level + "_peso")
		var tall := ceili(count * 16.0 / ROW)
		raw.resize(tall * ROW * 8)
		_weights[level] = ImageTexture.create_from_image(Image.create_from_data(ROW, tall, false, Image.FORMAT_RGBAH, raw))
	_lock.unlock()
	# A malha da camiseta viva só tem os pesos e o tecido aberto: é a mesma para todos os corpos.
	var m: ArrayMesh = _weights.get(level + "_malha") if live else null
	if m == null:
		m = _build_mesh(count)
		if live:
			_weights[level + "_malha"] = m
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("weights", _weights[level])
	_img_size = Vector2i(WIDE, ceili(rest.size() / float(WIDE)))
	_tex = ImageTexture.create_from_image(Image.create_empty(_img_size.x, _img_size.y, false, Image.FORMAT_RGBF))
	mat.set_shader_parameter("knots", _tex)
	mat.set_shader_parameter("knots_rest", ImageTexture.create_from_image(_picture(Transform3D(Basis.from_scale(Vector3.ONE * M), Vector3.ZERO) * rest)))
	mat.set_shader_parameter("wrinkles", _wrinkles())
	mat.set_shader_parameter("round_s", float(_open().id.niveis[level][3]))
	if not live:
		mat.set_shader_parameter("still", true)
		mesh_i = b._instance(m, mat)
		return
	mesh_i = MeshInstance3D.new()
	mesh_i.mesh = m
	mesh_i.material_override = mat
	mesh_i.layers = 2
	_skel.add_child(mesh_i)


func _build_mesh(count: int) -> ArrayMesh:
	var cloth := _bytes(level + "_uv").to_float32_array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	v.resize(count)
	n.resize(count)
	uv.resize(count)
	uv2.resize(count)
	for i in count:
		uv[i] = Vector2(cloth[i * 4], cloth[i * 4 + 1])
		uv2[i] = Vector2(cloth[i * 4 + 2], cloth[i * 4 + 3])
		n[i] = Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = _bytes_color(level + "_costura", count)
	arr[Mesh.ARRAY_INDEX] = _ints(level + "_tri")
	if not live:
		_freeze(arr, count)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	return m


## A conta do vértice feita uma vez só, com o caimento já assentado, e os ossos da pele vizinha.
func _freeze(arr: Array, count: int) -> void:
	var stencil := _bytes(level + "_peso")
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var grain := PackedFloat32Array()
	grain.resize(count * 4)
	var at := 0
	for i in count:
		var p := Vector3.ZERO
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for k in 16:
			var q := rest[int(stencil.decode_half(at))]
			p += q * stencil.decode_half(at + 2)
			a += q * stencil.decode_half(at + 4)
			b += q * stencil.decode_half(at + 6)
			at += 8
		v[i] = p * M
		n[i] = a.cross(b).normalized() * uv2[i].y
		a = a.normalized()
		grain[i * 4] = a.x
		grain[i * 4 + 1] = a.y
		grain[i * 4 + 2] = a.z
		grain[i * 4 + 3] = 1.0
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TANGENT] = grain
	var bones := PackedInt32Array()
	bones.resize(count * 4)
	var raw := _bytes(level + "_osso_d")
	for i in raw.size():
		bones[i] = raw[i]
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = _halves(level + "_osso_d_peso")


## Pontos no esqueleto posado, na unidade da luta, para a textura que o desenho lê.
func _show(at: PackedVector3Array) -> void:
	_tex.update(_picture(at))


func _picture(at: PackedVector3Array) -> Image:
	var raw := at.to_byte_array()
	raw.resize(_img_size.x * _img_size.y * 12)
	return Image.create_from_data(_img_size.x, _img_size.y, false, Image.FORMAT_RGBF, raw)


func _bytes_color(name: String, count: int) -> PackedColorArray:
	var raw := _bytes(name)
	var out := PackedColorArray()
	out.resize(count)
	for i in count:
		out[i] = Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3])
	return out


func _wrinkles() -> Texture2D:
	_lock.lock()
	if not _weights.has("ruga"):
		var side := int(_book.onde.ruga[1][0])
		var img := Image.create_from_data(side, side, false, Image.FORMAT_RGB8, _bytes_free("ruga"))
		img.generate_mipmaps()
		_weights["ruga"] = ImageTexture.create_from_image(img)
	_lock.unlock()
	return _weights["ruga"]


# --- O pano --------------------------------------------------------------------------------------

static var _hulls: Array = []


func _solid(skin: PackedVector3Array) -> void:
	var ps := PhysicsServer3D
	_space = ps.space_create()
	_rids.append(_space)
	ps.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8)
	ps.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
	ps.space_set_active(_space, true)
	var ids := _ints("casco")
	var from := _ints("casco_de")
	var bones := _bytes("casco_osso")
	for g in from.size() - 1:
		# Dois ossos: a bola do ombro e a dobra do quadril giram metade do que o braço e a coxa giram.
		var bone := Vector2i(bones[g * 2], bones[g * 2 + 1])
		var home := _rests[bone.y].origin
		var air := AIR + ((SHORTS if kind != "roupao" or bone.y not in LEGS else 0.032) if bone.y in LOW else 0.0)
		var pts := PackedVector3Array()
		var mid := Vector3.ZERO
		for i in range(from[g], from[g + 1]):
			pts.append((skin[ids[i]] - home) / M)
			mid += pts[-1] / float(from[g + 1] - from[g])
		for i in pts.size():
			pts[i] += (pts[i] - mid).normalized() * air
		var hull := ps.convex_polygon_shape_create()
		ps.shape_set_data(hull, pts)
		var solid := ps.body_create()
		ps.body_set_mode(solid, PhysicsServer3D.BODY_MODE_KINEMATIC)
		ps.body_add_shape(solid, hull)
		ps.body_set_collision_layer(solid, 1)
		ps.body_set_collision_mask(solid, 1)
		ps.body_set_param(solid, PhysicsServer3D.BODY_PARAM_FRICTION, 0.35)
		ps.body_set_state(solid, PhysicsServer3D.BODY_STATE_TRANSFORM, _bone(bone))
		ps.body_set_space(solid, _space)
		_solids.append([bone, solid, _bone(bone)])
		_rids.append(solid)
		_rids.append(hull)
	var quads := _ints(level + "_quadro")
	var tri := PackedInt32Array()
	for i in range(0, quads.size(), 4):
		var a := quads[i]
		var b := quads[i + 1]
		var c := quads[i + 2]
		var d := quads[i + 3]
		tri.append_array([a, b, c, a, c, d] if (i / 4) % 2 == 0 else [a, b, d, b, c, d])
	# A barra costurada não dobra sobre si: amarras que pulam uma fileira.
	tri.append_array(_ints(level + "_rija"))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = rest
	arr[Mesh.ARRAY_INDEX] = tri
	_shape = ArrayMesh.new()
	_shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cloth = ps.soft_body_create()
	_rids.append(_cloth)
	ps.soft_body_set_space(_cloth, _space)
	ps.soft_body_set_mesh(_cloth, _shape.get_rid())
	ps.soft_body_set_collision_layer(_cloth, 1)
	ps.soft_body_set_collision_mask(_cloth, 1)
	ps.soft_body_set_simulation_precision(_cloth, 8)
	ps.soft_body_set_total_mass(_cloth, 0.20)
	ps.soft_body_set_linear_stiffness(_cloth, 0.90)
	ps.soft_body_set_damping_coefficient(_cloth, 0.10)
	for i in _pins:
		ps.soft_body_pin_point(_cloth, i, true)


## Giro e lugar de um osso (ou do meio do caminho entre dois) em relação ao corpo em repouso, no espaço do pano.
func _bone(pair: Vector2i) -> Transform3D:
	var now: Transform3D = _world[pair.y]
	var turn := (now.basis * _rests[pair.y].basis.inverse()).orthonormalized()
	if pair.x != pair.y:
		turn = ((_world[pair.x] as Transform3D).basis * _rests[pair.x].basis.inverse()).orthonormalized().slerp(turn, 0.5)
	return Transform3D(turn, now.origin / M - _origin)


## A mesma transformação, para um ponto do corpo em repouso (em metros).
func _carry(bone: int) -> Transform3D:
	var t := _bone(Vector2i(bone, bone))
	return Transform3D(t.basis, t.origin - t.basis * (_rests[bone].origin / M))


## Ponto em repouso levado pelos ossos da pele vizinha.
func _on_skin(i: int, t: Dictionary, sag := 0.0) -> Vector3:
	var out := Vector3.ZERO
	var home := rest[i] + _sag[i] * sag
	for n in range(i * 4, i * 4 + 4):
		var w := _pull[n]
		if w < 0.004:
			break
		var bone := _bones[n]
		if not t.has(bone):
			t[bone] = _skin_bone(bone)
		out += (t[bone] as Transform3D) * home * w
	return out


## Transformação de um osso da pele, do corpo em repouso para a pose de agora, em metros no espaço do pano.
func _skin_bone(bone: int) -> Transform3D:
	var t := _skel.get_bone_global_pose(bone) * _inv[bone]
	return Transform3D(t.basis, t.origin / M - _origin)


## Onde a camiseta estaria se fosse pele: o começo de tudo e o ponto de volta depois de um corte de câmera.
func _skinned() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(rest.size())
	var t := {}
	for i in rest.size():
		out[i] = _on_skin(i, t, 1.0)
	return out


## Põe o pano em cima do corpo na pose de agora, parado.
func _drop() -> void:
	_origin = (_world[Human3D.B_PELVIS] as Transform3D).origin / M
	_speed = Vector3.ZERO
	var at := _skinned()
	for i in at.size():
		PhysicsServer3D.soft_body_move_point(_cloth, i, at[i])
	# Com o cinturão fechado, a volta do pano continua presa embaixo do couro.
	_cinched(at)
	for s: Array in _solids:
		s[2] = _bone(s[0])
		PhysicsServer3D.body_set_state(s[1], PhysicsServer3D.BODY_STATE_TRANSFORM, s[2])
	_remember()
	_paint(at)


## Onde o osso estará no próximo quadro se seguir como vem. Num giro grande demais para um quadro, fica onde está.
static func _ahead(was: Transform3D, now: Transform3D) -> Transform3D:
	var turn := was.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())
	return now if turn > 0.45 or was.origin.distance_to(now.origin) > 0.15 else was.interpolate_with(now, 2.0)


func _remember() -> void:
	_was = {}
	for bone: int in [Human3D.B_CHEST, Body3D.side_bone(0, Body3D.P_UARM), Body3D.side_bone(1, Body3D.P_UARM),
			Body3D.side_bone(0, Body3D.P_FARM), Body3D.side_bone(1, Body3D.P_FARM)]:
		_was[bone] = _carry(bone)


func _paint(at: PackedVector3Array) -> void:
	drawn = Transform3D(Basis.from_scale(Vector3.ONE * M), _origin * M) * at
	_show(drawn)


## Pontos do pano no último quadro, no esqueleto posado.
var drawn := PackedVector3Array()


## Depois de posar o corpo. A mesma cena pode posar duas vezes no quadro (a marcação do corredor e, por cima, o abraço do
## técnico, em outro lugar da arena): o pano espera a última pose antes de andar.
func follow(delta: float) -> void:
	if live and mesh_i.visible and not _asked:
		_asked = true
		_step.call_deferred(delta)


var _asked := false


## Lê o pano do último passo, leva-o até a pose de agora e entrega a pose ao próximo passo.
func _step(delta: float) -> void:
	_asked = false
	if not mesh_i.visible:
		return
	var tick := Engine.get_process_frames()
	if not _awake or tick - _seen > 12:
		_awake = true
		_seen = tick
		_drop()
		return
	_seen = tick
	var ps := PhysicsServer3D
	var at := PackedVector3Array()
	at.resize(rest.size())
	for i in at.size():
		at[i] = ps.soft_body_get_point_global_position(_cloth, i)
	var origin := (_world[Human3D.B_PELVIS] as Transform3D).origin / M
	var speed := (origin - _origin) / maxf(delta, 0.001)
	var push := ((speed - _speed) / maxf(delta, 0.001)).limit_length(14.0)
	if speed.length() > 12.0:
		_drop()
		return
	_speed = _speed.lerp(speed, 0.5)
	_origin = origin
	var g := Vector3.DOWN * 9.8 - push * 0.5
	ps.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY, g.length())
	ps.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, g.normalized())
	# O passo do simulador viu a pose do quadro anterior: o giro que o tronco e o braço fizeram desde então entra aqui.
	var was := _was
	_remember()
	var chest: Transform3D = _was[Human3D.B_CHEST] * (was[Human3D.B_CHEST] as Transform3D).affine_inverse()
	if _jumped(chest, was) or _slipped(at, was):
		_drop()
		return
	var out := chest * at.slice(0, _first[0])
	for s in 2:
		var bone := Body3D.side_bone(s, Body3D.P_UARM)
		var arm: Transform3D = _was[bone] * (was[bone] as Transform3D).affine_inverse()
		for r in _rows:
			var a: int = _first[s] + r * _ring
			out.append_array(chest.interpolate_with(arm, minf(1.0, _share[r] * 1.4)) * at.slice(a, a + _ring))
		if not _fore.is_empty():
			_bend(out, at, s, arm, (_was[Body3D.side_bone(s, Body3D.P_FARM)] as Transform3D) * (was[Body3D.side_bone(s, Body3D.P_FARM)] as Transform3D).affine_inverse())
	if not _fore.is_empty():
		_sleeved(out)
	_cinched(out)
	_paint(out)
	for s: Array in _solids:
		var now := _bone(s[0])
		# A coxa não tem essa correção: entra um passo adiantada, para a barra já sair da frente dela.
		ps.body_set_state(s[1], PhysicsServer3D.BODY_STATE_TRANSFORM, _ahead(s[2], now) if s[0].y in LEGS else now)
		s[2] = now
	var t := {}
	for i in _pins:
		ps.soft_body_move_point(_cloth, i, _on_skin(i, t))


## A cena trocou a pose de um quadro para o outro (em pé, e já de joelhos): nenhum pano acompanha isso sem rasgar.
func _jumped(chest: Transform3D, was: Dictionary) -> bool:
	if chest.basis.get_rotation_quaternion().get_angle() > 0.60:
		return true
	for s in 2:
		var bone := Body3D.side_bone(s, Body3D.P_UARM)
		if ((_was[bone] as Transform3D) * (was[bone] as Transform3D).affine_inverse()).basis.get_rotation_quaternion().get_angle() > 0.80:
			return true
	return false


## O braço saiu de dentro da manga, ou ela foi para o lado errado do ombro. O simulador não a põe de volta sozinho.
func _slipped(at: PackedVector3Array, was: Dictionary) -> bool:
	for s in 2:
		var arm: Transform3D = was[Body3D.side_bone(s, Body3D.P_UARM)]
		var a: int = _first[s] + (_rows - 1) * _ring if _fore.is_empty() else _first[s] + _rows / 3 * _ring
		var home := Vector3.ZERO
		var now := Vector3.ZERO
		for i in range(a, a + _ring):
			home += rest[i]
			now += at[i]
		if (now / _ring).distance_to(arm * (home / _ring)) > SLIP:
			return true
	return false


## Na manga comprida, do cotovelo para baixo quem leva o pano é o antebraço.
func _bend(out: PackedVector3Array, at: PackedVector3Array, s: int, arm: Transform3D, fore: Transform3D) -> void:
	for i in range(_first[s], _first[s] + _rows * _ring):
		if _fore[i] > 0.0:
			out[i] = (arm * at[i]).lerp(fore * at[i], _fore[i]) if _fore[i] < 1.0 else fore * at[i]


## Braço dentro da manga: a volta do pano que escapou para um lado do braço volta a ficar em torno dele. A folga é o que a manga
## tem de sobra; até ali ela pende como quer.
func _sleeved(out: PackedVector3Array) -> void:
	for s in 2:
		var arm: Transform3D = _was[Body3D.side_bone(s, Body3D.P_UARM)]
		var fore: Transform3D = _was[Body3D.side_bone(s, Body3D.P_FARM)]
		for r in range(_rows / 5, _rows):
			var a: int = _first[s] + r * _ring
			var home := Vector3.ZERO
			var now := Vector3.ZERO
			for i in range(a, a + _ring):
				home += rest[i]
				now += out[i]
			home /= _ring
			now /= _ring
			var wide := rest[a].distance_to(rest[a + _ring / 2]) * 0.5
			var off := now - (arm * home).lerp(fore * home, _fore[a])
			var slack := maxf(0.015, wide - 0.045)
			if off.length() > slack:
				var back := off.normalized() * (slack - off.length())
				for i in range(a, a + _ring):
					out[i] += back
					PhysicsServer3D.soft_body_move_point(_cloth, i, out[i])


# --- O cinturão por cima do pano ------------------------------------------------------------------

## Pontos presos embaixo do couro e, no corpo em repouso e em metros, de onde saem e aonde chegam.
var _held := PackedInt32Array()
var _held_from := PackedVector3Array()
var _held_to := PackedVector3Array()
var _tight := 0.0


## Pontos da frente e das costas com o caimento assentado, no corpo em repouso e na unidade da luta. As mangas ficam de fora.
func trunk() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(_first[0])
	for i in out.size():
		out[i] = (rest[i] + (_sag[i] if live else Vector3.ZERO)) * M
	return out


## Cintura fechada (`belt_prop.gd`): os pontos `ids` deixam de cair e vão para `to`, presos à coluna. `k` é o quanto o couro já
## apertou; em zero o pano volta a ser solto.
func cinch(k: float, ids := PackedInt32Array(), to := PackedVector3Array()) -> void:
	if not live:
		return
	if k <= 0.0:
		for i in _held:
			PhysicsServer3D.soft_body_pin_point(_cloth, i, false)
		_held = PackedInt32Array()
	elif _held.is_empty():
		_held = ids
		_held_to = to
		_held_from = PackedVector3Array()
		for i in ids:
			# Do caimento assentado: lido do pano em movimento, o ponto preso carregava a dobra daquele instante para a frente.
			_held_from.append(rest[i] + _sag[i])
			PhysicsServer3D.soft_body_pin_point(_cloth, i, true)
	_tight = k


func _cinched(at: PackedVector3Array) -> void:
	if _held.is_empty():
		return
	var now := _skin_bone(Human3D.B_WAIST)
	for n in _held.size():
		at[_held[n]] = now * _held_from[n].lerp(_held_to[n], _tight)
		PhysicsServer3D.soft_body_move_point(_cloth, _held[n], at[_held[n]])


## Medidas para a prancha de teste: o quanto as tramas esticam e o quanto o pano entra no corpo.
func measure() -> Dictionary:
	if not live:
		return {"mean": 1.0, "worst": 1.0, "hem": 0.0}
	var ps := PhysicsServer3D
	var at := PackedVector3Array()
	at.resize(rest.size())
	for i in at.size():
		at[i] = ps.soft_body_get_point_global_position(_cloth, i)
	var quads := _ints(level + "_quadro")
	var sum := 0.0
	var worst := 0.0
	for i in quads.size():
		var a := quads[i]
		var b := quads[i + 1 if i % 4 < 3 else i - 3]
		var r := at[a].distance_to(at[b]) / rest[a].distance_to(rest[b])
		sum += r
		worst = maxf(worst, r)
	var low := 0.0
	for i in _first[0]:
		low = minf(low, at[i].y)
	return {"mean": sum / quads.size(), "worst": worst, "hem": low}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and live and not _rids.is_empty():
		_live -= 1
		for i in range(_rids.size() - 1, -1, -1):
			PhysicsServer3D.free_rid(_rids[i])
