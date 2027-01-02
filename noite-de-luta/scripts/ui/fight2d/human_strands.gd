class_name HumanStrands
extends RefCounted
## Fio por fio: cabelo, barba e sobrancelha da luta 3D. As raízes são as mesmas para todo mundo (data/corpo3d/fios.bin,
## tools/corpo3d/assar_raizes.py), presas às faces da cabeça do molde. O shader lê a cabeça deste atleta numa textura
## pequena e decide, pelas mesmas regras do corte que a pele e as camadas usam (human_head.gdshaderinc), quem nasce,
## para onde vai e de que tamanho fica. Por isso um atleta novo não custa conta nenhuma na CPU.
## As raízes estão em ordem progressiva: de longe desenha-se só o começo da lista, com o fio mais largo.

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const SHADER := preload("res://scripts/ui/fight2d/human_strands.gdshader")
const PATH := "res://data/corpo3d/fios.bin"
## No computador a lista tem o dobro de raízes, com fio mais fino.
const PATH_PC := "imagem/fios.bin"
const WIDE := 64
const CHUNK := 1024
## As expressões que mexem onde há fio, na ordem das páginas da textura do molde.
const MOODS := ["open", "grit", "smile", "frown", "slit"]
## Grossura do fio (dm) com esta quantidade de fios; com mais ou com menos, ela acompanha.
const GIRTH := 0.0030
const USUAL := [24576, 12288, 3072]
enum Kind { HAIR, BEARD, BROW }
## Fios por nível dos ajustes (cabelo): [cabelo, barba, sobrancelha]. Zero é só a camada de sempre.
const PHONE := [[0, 0, 0], [5120, 2560, 1024], [12288, 6144, 2048], [20480, 10240, 3072]]
const DESKTOP := [[0, 0, 0], [10240, 5120, 2048], [28672, 14336, 4096], [49152, 24576, 6144]]
## Pedaços de cada fio: mais no cacho.
const ROWS := [3, 3, 4, 5]
const ROWS_CURL := [4, 5, 7, 8]

static var _roots: Array[ImageTexture] = []
## Quantas raízes a lista carregada tem, por tipo.
static var _full: Array[int] = []
static var _mould: ImageTexture
static var _rows := 0
static var _meshes := {}
static var _lock := Mutex.new()

var nodes: Array[MultiMeshInstance3D] = []
var materials: Array[ShaderMaterial] = []
var _kinds: Array[int] = []
var _counts: Array[int] = []
var _form: ImageTexture
## A cabeça deste atleta, guardada quando o criador de personagem pede (`Human3D.keep`).
var page := PackedByteArray()
var _share := 1.0


static func budget(kind: Kind) -> int:
	var table := PHONE if GraphicsOptions.handheld() or not ArenaRender.advanced() else DESKTOP
	return int(table[clampi(Quality.of("cabelo"), 0, 3)][kind])


## As tabelas que valem para todo mundo: as raízes e o molde da cabeça com as expressões.
static func _load(d: HumanData, tags: PackedColorArray) -> void:
	_lock.lock()
	if _roots.is_empty():
		var raw := PcAssets.bytes(PATH_PC)
		if raw.is_empty():
			raw = FileAccess.get_file_as_bytes(PATH)
		var at := 20
		for k in 3:
			var n := raw.decode_u32(8 + 4 * k)
			_full.append(n)
			_roots.append(ImageTexture.create_from_image(Image.create_from_data(256, n / 128, false, Image.FORMAT_RGBAF, raw.slice(at, at + n * 32))))
			at += n * 32
		var span: Array = d.info.parts["head"]
		var first := int(span[0])
		var n := int(span[1]) - first
		_rows = ceili(float(n) / WIDE)
		var page := WIDE * _rows * 4
		var data := PackedFloat32Array()
		data.resize(page * (1 + MOODS.size()))
		for i in n:
			var q := d.rpos[first + i]
			var p := d.pos[q]
			var t := i * 4
			data[t] = p.x
			data[t + 1] = p.y
			data[t + 2] = p.z
			data[t + 3] = tags[q].b
			# A nuca acompanha o pescoço, não a cabeça.
			var neck := 0.0
			for k in 4:
				if d.bones[q * 4 + k] != Body3D.B_HEAD:
					neck += d.weights[q * 4 + k]
			data[t + page + 3] = neck
		for k in MOODS.size():
			var e := d.delta("e:" + MOODS[k])
			var ids: PackedInt32Array = e[0]
			var off: PackedVector3Array = e[1]
			var move := {}
			for i in ids.size():
				move[ids[i]] = off[i]
			for i in n:
				var q := d.rpos[first + i]
				if move.has(q):
					var t := i * 4 + page * (k + 1)
					var v: Vector3 = move[q]
					data[t] = v.x
					data[t + 1] = v.y
					data[t + 2] = v.z
		_mould = ImageTexture.create_from_image(Image.create_from_data(WIDE, _rows * (1 + MOODS.size()), false, Image.FORMAT_RGBAF, data.to_byte_array()))
	_lock.unlock()


## CHUNK fios: x é o número do fio dentro do bloco, y a altura (0 raiz, 1 ponta) e z o lado.
static func _mesh(rows: int) -> ArrayMesh:
	if _meshes.has(rows):
		return _meshes[rows]
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var per := rows * 2 + 1
	v.resize(CHUNK * per)
	idx.resize(CHUNK * (rows * 2 - 1) * 3)
	var w := 0
	for s in CHUNK:
		var base := s * per
		for r in rows:
			v[base + r * 2] = Vector3(s, float(r) / rows, -.5)
			v[base + r * 2 + 1] = Vector3(s, float(r) / rows, .5)
		v[base + rows * 2] = Vector3(s, 1., 0.)
		for r in rows - 1:
			var a := base + r * 2
			for q: int in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
				idx[w] = q
				w += 1
		for q: int in [base + rows * 2 - 2, base + rows * 2 - 1, base + rows * 2]:
			idx[w] = q
			w += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3.ONE * -2., Vector3.ONE * 4.)
	_meshes[rows] = m
	return m


## O corte pede fio solto? Trança rente ao couro e cabeça raspada na zero ficam com a pele e as camadas.
static func wanted(r: Rig2D, kind: Kind) -> bool:
	if budget(kind) == 0 or (not r.duty in ["arbitro", "medico"] and r.outfit in ["ref", "polo", "suit"]):
		return false
	if kind == Kind.BEARD:
		return r.beard_kind != HairShape.BD_NONE
	if kind == Kind.BROW:
		# Na moça da placa a sobrancelha é a da maquiagem, lisa: o fio solto saía espetado entre os olhos.
		return r.outfit != "ring"
	if r.outfit == "ring" and r.face.has("corte"):
		# As mechas compridas cobrem o alto: o fio curto entre elas parecia cabelo raspado na risca.
		return false
	# Duas ou três tranças de mulher só puxam o cabelo para trás (`HumanDress.head_fields`): o couro não fica à mostra.
	return not r.bald and not r.hair_shape.is_empty() and int(HumanLocks.shape(r).get("rows", 0)) < (5 if r.fem else 1)


## Monta os fios deste atleta. `scalp` são os arrays da cabeça; os primeiros vértices são os do molde.
static func make(body: Human3D, dress: HumanDress, d: HumanData, scalp: Array) -> HumanStrands:
	var r := body.rig
	var kinds := []
	for kind: Kind in [Kind.HAIR, Kind.BEARD, Kind.BROW]:
		if wanted(r, kind):
			kinds.append(kind)
	if kinds.is_empty():
		return null
	_load(d, body._tags(d))
	var span: Array = d.info.parts["head"]
	var n := int(span[1]) - int(span[0])
	var h := HumanStrands.new()
	var v: PackedVector3Array = (scalp[Mesh.ARRAY_VERTEX] as PackedVector3Array).slice(0, n)
	var nn: PackedVector3Array = (scalp[Mesh.ARRAY_NORMAL] as PackedVector3Array).slice(0, n)
	v.resize(WIDE * _rows)
	nn.resize(WIDE * _rows)
	v.append_array(nn)
	if Human3D.keep:
		h.page = v.to_byte_array()
	h._form = ImageTexture.create_from_image(Image.create_from_data(WIDE, _rows * 2, false, Image.FORMAT_RGBF, v.to_byte_array()))
	for kind: Kind in kinds:
		h._add(body, kind, dress.strands(kind))
	return h


func has(kind: Kind) -> bool:
	return _kinds.has(kind)


func _add(body: Human3D, kind: Kind, m: ShaderMaterial) -> void:
	var count := mini(budget(kind), _full[kind])
	var level := clampi(Quality.of("cabelo"), 0, 3)
	var curly := kind == Kind.HAIR and bool(body.rig.hair_shape.get("curly", false))
	var rows: int = 2 if kind == Kind.BROW else (ROWS_CURL if curly else ROWS)[level]
	if kind != Kind.BROW:
		# Fio curto quase não faz curva: o que ele economiza em pedaços volta em quantidade, que é o que cobre o couro.
		var tall := float(body.rig.hair_shape.get("top", 0.1)) if kind == Kind.HAIR else body.rig.beard_length * 1.6
		if tall < 0.16:
			var short_rows := 2 if tall < 0.09 and not curly else maxi(2, rows - 1)
			count = mini(_full[kind], int(ceilf(count * (rows * 2.0 + 1.0) / (short_rows * 2.0 + 1.0) / CHUNK)) * CHUNK)
			rows = short_rows
	m.shader = SHADER
	m.set_shader_parameter("kind", int(kind))
	m.set_shader_parameter("roots", _roots[kind])
	m.set_shader_parameter("mould", _mould)
	m.set_shader_parameter("form", _form)
	m.set_shader_parameter("block", _rows)
	# Menos fios, cada um mais grosso: a cabeça continua coberta.
	m.set_shader_parameter("girth", GIRTH * pow(float(USUAL[kind]) / count, 0.6))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh(rows)
	mm.instance_count = count / CHUNK
	mm.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.layers = 2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(body.rest_pos[Body3D.B_HEAD] - Vector3.ONE * 2.0, Vector3.ONE * 4.0)
	body.skel.add_child(node)
	nodes.append(node)
	materials.append(m)
	_kinds.append(kind)
	_counts.append(mm.instance_count)


## No criador de personagem os fios nascem entre a cabeça de antes (`page` dela) e a deste atleta.
func remember(before: PackedByteArray) -> void:
	if page.is_empty() or before.size() != page.size():
		return
	_form = ImageTexture.create_from_image(Image.create_from_data(WIDE, _rows * 4, false, Image.FORMAT_RGBF, page + before))
	for m in materials:
		m.set_shader_parameter("form", _form)


func blend(before: float) -> void:
	if _form != null and _form.get_height() == _rows * 4:
		for m in materials:
			m.set_shader_parameter("was", before)


## Os fios seguem o osso da cabeça; a nuca, o do pescoço.
func seat(head: Transform3D, neck: Transform3D) -> void:
	var nape := Projection(head.affine_inverse() * neck)
	for i in nodes.size():
		nodes[i].transform = head
		if _kinds[i] != Kind.BROW:
			materials[i].set_shader_parameter("neck_turn", nape)


## Pesos na ordem de Human3D.EXPR.
func face(v: Array) -> void:
	for i in nodes.size():
		if _kinds[i] == Kind.BEARD:
			materials[i].set_shader_parameter("mood", Vector3(v[1], v[2], v[5]))
		elif _kinds[i] == Kind.BROW:
			materials[i].set_shader_parameter("mood", Vector3(v[3], v[4], 0.0))


## Suor e inércia (HairMotion).
func drift(damp: float, hair: HairMotion, chin: HairMotion) -> void:
	for i in nodes.size():
		var m := materials[i]
		m.set_shader_parameter("damp_k", damp)
		var motion := hair if _kinds[i] == Kind.HAIR else (chin if _kinds[i] == Kind.BEARD else null)
		if motion != null:
			m.set_shader_parameter("lag_mid", motion.mid)
			m.set_shader_parameter("lag_tip", motion.tip)


## Parte da lista que vale a pena desenhar nesta distância. `tall` é a altura da cabeça na imagem, em pontos.
func reach(tall: float) -> void:
	var share := clampf(tall / 300.0, 0.17, 1.0)
	if absf(share - _share) < 0.05 and (share < 1.0 or _share == 1.0):
		return
	_share = share
	for i in nodes.size():
		nodes[i].multimesh.visible_instance_count = maxi(1, ceili(_counts[i] * share))
		if _kinds[i] == Kind.BROW:
			nodes[i].visible = tall > 110.0
