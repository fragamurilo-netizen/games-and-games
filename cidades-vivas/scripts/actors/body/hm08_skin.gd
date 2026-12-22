extends RefCounted
## Superfície HM08 do MakeHuman. Cada entrada é o mesmo vértice do grupo body
## do OBJ oficial. Os moldes de referência nunca são adicionados à cena.

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const SKIN := preload("res://assets/characters/hm08.tres")
## Vértices do OBJ; depois deles vêm as cópias das costuras da textura.
const BASE := 13380
static var SIZE: int = (SKIN.get_meta("parts") as PackedByteArray).size()
const HEAD := 1
const HAND := 2
const FOOT := 3
const CAVITY := Color(0.2, 0.065, 0.06)


static func _indices(level: int, hide: PackedByteArray, shoes: bool) -> PackedInt32Array:
	var t: PackedInt32Array = SKIN.get_meta("fixed%d" % level).duplicate()
	if not shoes:
		t.append_array(SKIN.get_meta("feet%d" % level))
	var body: PackedInt32Array = SKIN.get_meta("body%d" % level)
	var cursor := t.size()
	t.resize(cursor + body.size())
	for k in range(0, body.size(), 3):
		var a := body[k]
		var b := body[k + 1]
		var c := body[k + 2]
		if hide[a] == 1 and hide[b] == 1 and hide[c] == 1:
			continue
		t[cursor] = a
		t[cursor + 1] = b
		t[cursor + 2] = c
		cursor += 3
	t.resize(cursor)
	return t


## `wear` recebe os cílios (fios com transparência, na superfície de dupla face).
static var _face_ids := PackedInt32Array()
static var _face_from := PackedInt32Array()
static var _face_ring := PackedInt32Array()


## Vértices da pele do rosto que podem ser alisados e os vizinhos de cada um. Ficam de fora
## as bordas: pálpebra, lábio por dentro e a emenda com o pescoço não saem do lugar.
static func _face_rings() -> void:
	var parts: PackedByteArray = SKIN.get_meta("parts")
	var atlas: PackedByteArray = SKIN.get_meta("atlas")
	var dup: PackedInt32Array = SKIN.get_meta("dup")
	var inside := PackedByteArray()
	inside.resize(BASE)
	for v in BASE:
		inside[v] = 1 if parts[v] == HEAD and atlas[v] == 1 else 0
	for k in dup.size():
		if atlas[BASE + k] != 1:
			inside[dup[k]] = 0
	var around: Dictionary = {}
	var tris: PackedInt32Array = SKIN.get_meta("fixed0")
	for t in range(0, tris.size(), 3):
		var corner := [tris[t], tris[t + 1], tris[t + 2]]
		for c in 3:
			if corner[c] >= BASE:
				corner[c] = dup[corner[c] - BASE]
		if inside[corner[0]] == 0 and inside[corner[1]] == 0 and inside[corner[2]] == 0:
			continue
		for c in 3:
			var a: int = corner[c]
			var b: int = corner[(c + 1) % 3]
			if not around.has(a):
				around[a] = {}
			if not around.has(b):
				around[b] = {}
			around[a][b] = true
			around[b][a] = true
	for v: int in around:
		if inside[v] == 0:
			continue
		var free := true
		for n: int in around[v]:
			if inside[n] == 0:
				free = false
				break
		if not free:
			continue
		_face_ids.append(v)
		_face_from.append(_face_ring.size())
		for n: int in around[v]:
			_face_ring.append(n)
	_face_from.append(_face_ring.size())


## Rosto de criança: a pele adulta, encolhida para o molde infantil, enruga entre os olhos e
## no dorso do nariz, e a criança fica de cara franzida. Alisa a malha em volta da linha dos
## olhos (quase nada no queixo, na boca e nas orelhas), na medida de
## `kid` (1 = criança pequena, 0 = adulto).
static func _soften_face(positions: PackedVector3Array, kid: float, eye_l: Vector3, eye_r: Vector3, hh: float) -> void:
	if _face_from.is_empty():
		_face_rings()
	var count := _face_ids.size()
	var pull := PackedFloat32Array()
	pull.resize(count)
	# as rugas ficam entre os olhos e logo abaixo deles; a sobrancelha, acima, fica quase como está
	eye_l.y -= 0.05 * hh
	eye_r.y -= 0.05 * hh
	var across := eye_r - eye_l
	var span := across.length_squared()
	var strength := 0.7 * minf(kid * 1.4, 1.0)
	var busy := PackedInt32Array()
	for k in count:
		var p := positions[_face_ids[k]]
		var along := clampf((p - eye_l).dot(across) / span, -0.4, 1.4)
		var away := p.distance_to(eye_l + across * along)
		pull[k] = strength * lerpf(1.0, 0.12, smoothstep(0.13 * hh, 0.27 * hh, away))
		if p.z < eye_l.z - 0.25 * hh:
			# atrás da orelha a malha já é lisa
			pull[k] = 0.0
		else:
			busy.append(k)
	var moved := PackedVector3Array()
	moved.resize(busy.size())
	for step in 8:
		for b in busy.size():
			var k := busy[b]
			var from := _face_from[k]
			var to := _face_from[k + 1]
			var mean := Vector3.ZERO
			for r in range(from, to):
				mean += positions[_face_ring[r]]
			var here := positions[_face_ids[k]]
			moved[b] = here + (mean / float(to - from) - here) * pull[k]
		for b in busy.size():
			positions[_face_ids[busy[b]]] = moved[b]
	var dup: PackedInt32Array = SKIN.get_meta("dup")
	for k in dup.size():
		positions[BASE + k] = positions[dup[k]]


static func build(src: MO, j: Dictionary, lk: Dictionary, head: Dictionary, joints: Array, hidden: PackedByteArray, wear: MO = null) -> MO:
	var o := MO.new()
	var ids: PackedInt32Array = SKIN.get_meta("ids")
	var mix: PackedVector3Array = SKIN.get_meta("mix")
	var rest: PackedVector3Array = SKIN.get_meta("rest")
	var parts: PackedByteArray = SKIN.get_meta("parts")
	var h: float = j["H"]
	var q: Dictionary = head["q"]
	var hh: float = q["hh"]
	var origin: Vector3 = q["origin"]
	var scale := h / 1.7
	var eye_l := Head.eye_center_m(q, 1)
	var eye_r := Head.eye_center_m(q, -1)
	var radius: float = q["rl"]
	var head_scale := hh / 0.2244
	var asymmetry: Vector3 = lk.get("assimetria", Vector3.ZERO)
	var sculpt := not asymmetry.is_zero_approx()
	var nose_y: float = q.y_tip
	var lip_y: float = q.y_st
	var shoes := not str(lk["shoe"].get("forma", "descalco")) in ["descalco", "chinelo", "sandalia"]
	var control := src.verts.slice(0, hidden.size() + (head["grid"] as PackedVector3Array).size())
	control.append_array(PackedVector3Array(joints))
	var positions := PackedVector3Array()
	positions.resize(SIZE)
	var hide := PackedByteArray()
	hide.resize(SIZE)
	# Os mapas têm tamanho conhecido. Grava direto nos vetores locais, sem
	# buscar ou atribuir as propriedades de MeshOut em cada canal do vértice.
	var uv := PackedVector2Array()
	uv.resize(SIZE)
	var uv2 := PackedVector2Array()
	uv2.resize(SIZE)
	var colors := PackedColorArray()
	colors.resize(SIZE)
	colors.fill(lk.skin)
	var top := PackedFloat32Array()
	top.resize(SIZE * 4)
	top.fill(-1.0)
	var bottom := top.duplicate()
	# Textura de pele: a camada vem do tom e do sexo, a mistura com a pele idosa vem da idade.
	var atlas: PackedByteArray = SKIN.get_meta("atlas")
	var skin_uv: PackedVector2Array = SKIN.get_meta("uv")
	var shade: PackedFloat32Array = SKIN.get_meta("shade")
	var layer: float = lk.get("skin_layer", 0.0)
	var mode: float = lk.get("skin_mode", 1.0)
	var fur := 8.0 * float(lk.get("fur_level", 0))
	var tex := PackedFloat32Array()
	tex.resize(SIZE * 4)
	var src_uv := src.uvs
	var src_uv2 := src.uv2s
	var src_colors := src.cols
	var src_top := src.lay_top
	var src_bottom := src.lay_bot
	for i in SIZE:
		var a := ids[3 * i]
		var b := ids[3 * i + 1]
		var c := ids[3 * i + 2]
		var w := mix[i]
		var part := parts[i]
		var p := control[a] * w.x + control[b] * w.y + control[c] * w.z
		p += rest[i] * (head_scale if part == HEAD else scale)
		positions[i] = p
		var k := i * 4
		tex[k] = skin_uv[i].x
		tex[k + 1] = skin_uv[i].y
		# camada da pele; na textura do corpo vai junto a quantidade de pelos (8 x nível)
		tex[k + 2] = layer + (4.0 if atlas[i] != 0 else fur)
		tex[k + 3] = mode
		if atlas[i] == 2:
			# Interior da boca e fundo das órbitas: carne escura, sem textura nem pintura do rosto.
			tex[k + 3] = 0.0
			colors[i] = CAVITY
			continue
		if part == HEAD:
			var local := (p - origin) / hh
			# A superfície da pálpebra precisa ficar por cima da córnea do jogo.
			var eye := eye_l if local.x >= 0.0 else eye_r
			var d := local - eye
			if d.z > 0.0 and d.length_squared() < radius * radius:
				local = eye + d.normalized() * radius
				positions[i] = origin + local * hh
			# Deslocamentos de poucos mm, sem mover a nuca nem abrir a costura do
			# pescoço. Mantém as coordenadas da pele para os lábios acompanharem a malha.
			if sculpt and local.z > 0.14 and local.y < 0.52:
				var front := smoothstep(0.14, 0.31, local.z)
				var nose := 1.0 - smoothstep(0.01, 0.12, Vector2(local.x, local.y - nose_y).length())
				var chin := 1.0 - smoothstep(0.05, lip_y, local.y)
				var mouth := (1.0 - smoothstep(0.01, 0.08, absf(local.y - lip_y))) * (1.0 - smoothstep(0.11, 0.21, absf(local.x)))
				var shift := Vector3(asymmetry.x * 0.023 * nose + asymmetry.y * 0.024 * chin,
					asymmetry.z * 0.014 * mouth * clampf(local.x * 10.0, -1.0, 1.0), 0)
				positions[i] += shift * hh * front
			uv[i] = Vector2(10, 0) if local.y > 0.04 else Vector2.ZERO
			# Face interna dos lábios: o alfa da cor leva a sombra de dentro da boca ao shader.
			colors[i].a = 1.0 - shade[i]
			uv2[i] = Vector2(atan2(local.x, local.z) * 0.3 * hh, -p.y)
			top[k] = local.x
			top[k + 1] = local.y
			top[k + 2] = local.z
			# Na emenda do pescoço um triângulo pode começar na camada de
			# roupa do torso. O alfa negativo indica que só há pele neste canto.
			top[k + 3] = -1.0
		elif part == HAND or part == FOOT:
			uv2[i] = Vector2(p.x + p.z, -p.y)
			hide[i] = 1 if shoes and part == FOOT else 0
		else:
			hide[i] = hidden[a]
			uv[i] = src_uv[a]
			uv2[i] = src_uv2[a] * w.x + src_uv2[b] * w.y + src_uv2[c] * w.z
			colors[i] = src_colors[a]
			for ch in 3:
				top[k + ch] = src_top[a * 4 + ch]
				bottom[k + ch] = src_bottom[a * 4 + ch]
			top[k + 3] = src_top[a*4+3] * w.x + src_top[b*4+3] * w.y + src_top[c*4+3] * w.z
			bottom[k + 3] = src_bottom[a*4+3] * w.x + src_bottom[b*4+3] * w.y + src_bottom[c*4+3] * w.z
	if float(q["kid"]) > 0.05:
		_soften_face(positions, float(q["kid"]), origin + eye_l * hh, origin + eye_r * hh, hh)
	o.verts = positions
	o.norms.resize(SIZE)
	o.norms.fill(Vector3.UP)
	o.smooth.resize(SIZE)
	o.smooth.fill(1)
	o.bones = SKIN.get_meta("bones").duplicate()
	o.weights = SKIN.get_meta("weights").duplicate()
	o.cols = colors
	o.uvs = uv
	o.uv2s = uv2
	o.lay_top = top
	o.lay_bot = bottom
	o.tex = tex
	o.idx = _indices(0, hide, shoes)
	o.lod1 = _indices(1, hide, shoes)
	o.lod2 = _indices(2, hide, shoes)
	for s: int in [1, -1]:
		var eye_look := lk
		if s == -1 and lk.has("olho_direito"):
			eye_look = lk.duplicate()
			eye_look.eye_col = lk.olho_direito
		Head._eye(o, q, j, eye_look, s, wear)
	o.normals_from_tris()
	# As cópias das costuras da textura dividem a normal com o vértice original.
	var dup: PackedInt32Array = SKIN.get_meta("dup")
	var normals := o.norms
	var total := normals.slice(0, BASE)
	for k in dup.size():
		total[dup[k]] += normals[BASE + k]
	for k in dup.size():
		var n := total[dup[k]].normalized()
		normals[dup[k]] = n
		normals[BASE + k] = n
	o.norms = normals
	return o
