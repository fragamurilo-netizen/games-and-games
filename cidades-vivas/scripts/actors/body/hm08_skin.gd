extends RefCounted
## Superfície HM08 do MakeHuman. Cada entrada é o mesmo vértice do grupo body
## do OBJ oficial. Os moldes de referência nunca são adicionados à cena.

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const SKIN := preload("res://assets/characters/hm08.tres")
const SIZE := 13380
const HEAD := 1
const HAND := 2
const FOOT := 3


static func _indices(level: int, hide: PackedByteArray, shoes: bool) -> PackedInt32Array:
	var t: PackedInt32Array = SKIN.get_meta("fixed%d" % level).duplicate()
	if not shoes:
		t.append_array(SKIN.get_meta("feet%d" % level))
	var body: PackedInt32Array = SKIN.get_meta("body%d" % level)
	for k in range(0, body.size(), 3):
		var a := body[k]
		var b := body[k + 1]
		var c := body[k + 2]
		if hide[a] == 1 and hide[b] == 1 and hide[c] == 1:
			continue
		t.append(a)
		t.append(b)
		t.append(c)
	return t


static func build(src: MO, j: Dictionary, lk: Dictionary, head: Dictionary, joints: Array, hidden: PackedByteArray) -> MO:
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
	var shoes := not str(lk["shoe"].get("forma", "descalco")) in ["descalco", "chinelo", "sandalia"]
	var control := src.verts.slice(0, hidden.size() + (head["grid"] as PackedVector3Array).size())
	control.append_array(PackedVector3Array(joints))
	var positions := PackedVector3Array()
	positions.resize(SIZE)
	var hide := PackedByteArray()
	hide.resize(SIZE)
	var smooth_n := PackedVector3Array()
	smooth_n.resize(SIZE)
	smooth_n.fill(Vector3.UP)
	var skin: Color = lk["skin"]
	o.add_bulk(positions, smooth_n, SKIN.get_meta("bones"), SKIN.get_meta("weights"), skin, 0)
	for i in SIZE:
		var a := ids[3 * i]
		var b := ids[3 * i + 1]
		var c := ids[3 * i + 2]
		var w := mix[i]
		var part := parts[i]
		var p := control[a] * w.x + control[b] * w.y + control[c] * w.z
		p += rest[i] * (head_scale if part == HEAD else scale)
		o.verts[i] = p
		var k := i * 4
		if part == HEAD:
			var local := (p - origin) / hh
			# A superfície da pálpebra precisa ficar por cima da córnea do jogo.
			var eye := eye_l if local.x >= 0.0 else eye_r
			var d := local - eye
			if d.z > 0.0 and d.length_squared() < radius * radius:
				local = eye + d.normalized() * radius
				o.verts[i] = origin + local * hh
			o.uvs[i] = Vector2(10, 0) if local.y > 0.04 else Vector2.ZERO
			o.uv2s[i] = Vector2(atan2(local.x, local.z) * 0.3 * hh, -p.y)
			o.lay_top[k] = local.x
			o.lay_top[k + 1] = local.y
			o.lay_top[k + 2] = local.z
			# Na emenda do pescoço um triângulo pode começar na camada de
			# roupa do torso. O alfa negativo indica que só há pele neste canto.
			o.lay_top[k + 3] = -1.0
		elif part == HAND or part == FOOT:
			o.uv2s[i] = Vector2(p.x + p.z, -p.y)
			hide[i] = 1 if shoes and part == FOOT else 0
		else:
			hide[i] = hidden[a]
			o.uvs[i] = src.uvs[a]
			o.uv2s[i] = src.uv2s[a] * w.x + src.uv2s[b] * w.y + src.uv2s[c] * w.z
			o.cols[i] = src.cols[a]
			for ch in 4:
				o.lay_top[k + ch] = src.lay_top[a * 4 + ch]
				o.lay_bot[k + ch] = src.lay_bot[a * 4 + ch]
			o.lay_top[k + 3] = src.lay_top[a*4+3] * w.x + src.lay_top[b*4+3] * w.y + src.lay_top[c*4+3] * w.z
			o.lay_bot[k + 3] = src.lay_bot[a*4+3] * w.x + src.lay_bot[b*4+3] * w.y + src.lay_bot[c*4+3] * w.z
	o.idx = _indices(0, hide, shoes)
	o.lod1 = _indices(1, hide, shoes)
	o.lod2 = _indices(2, hide, shoes)
	for s: int in [1, -1]:
		Head._eye(o, q, j, lk, s)
	o.normals_from_tris()
	return o
