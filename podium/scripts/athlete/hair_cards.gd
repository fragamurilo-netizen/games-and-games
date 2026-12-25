class_name HairCards
extends RefCounted
## Penteados em fitas de fios (assets/humanos/makehuman/cabelos, por tools/content/gerar_cabelo.py). As fitas são presas
## aos triângulos da cabeça, então acompanham o rosto de cada um; o desenho dos fios é de fios.gdshader.

const Bn = preload("res://scripts/athlete/bones.gd")

static var _st: Dictionary = {}
static var _blob := PackedByteArray()
static var _ref_h := 1.0
static var _mutex := Mutex.new()


static func has(style: String) -> bool:
	_open()
	return _st.has(style)


static func _open() -> void:
	_mutex.lock()
	if _st.is_empty():
		var d: Dictionary = MhBase._read_json(MhBase.DIR + "cabelos.json")
		_blob = FileAccess.get_file_as_bytes(MhBase.DIR + "cabelos.bin")
		_ref_h = float(d["altura"])
		_st = d["penteados"]
	_mutex.unlock()


static func _cut(s: Array) -> PackedByteArray:
	return _blob.slice(int(s[0]), int(s[0]) + int(s[1]))


static func _vec2(f: PackedFloat32Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(f.size() / 2)
	for i in out.size():
		out[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return out


## O que não muda de pessoa para pessoa, lido uma vez por penteado.
static func _load(style: String) -> Dictionary:
	_open()
	_mutex.lock()
	var e: Dictionary = _st[style]
	if not e.has("pronto"):
		var n := int(e["n"])
		var bo := PackedInt32Array()
		var we := PackedFloat32Array()
		bo.resize(n * 4)
		we.resize(n * 4)
		for i in n:
			bo[i * 4] = Bn.CABECA
			we[i * 4] = 1.0
		var idx := {}
		for k: String in ["tri", "meio", "longe"]:
			var t := _cut(e[k]).to_int32_array()
			for i in range(0, t.size(), 3):
				var x := t[i + 1]
				t[i + 1] = t[i + 2]
				t[i + 2] = x
			idx[k] = t
		e["pronto"] = {"n": n, "ref": _cut(e["ref"]).to_int32_array(), "peso": _cut(e["peso"]).to_float32_array(), "desl": _cut(e["desl"]).to_float32_array(),
			"uv": _vec2(_cut(e["uv"]).to_float32_array()), "fio": _cut(e["fio"]).to_float32_array(), "solto": _cut(e["solto"]).to_float32_array() if e.has("solto") else PackedFloat32Array(), "bones": bo, "weights": we, "idx": idx}
	_mutex.unlock()
	return e["pronto"]


## Superfície do penteado para o corpo P. H é a altura do atleta; casco, a altura do topo do capacete (0 = sem).
static func build(style: String, P: PackedVector3Array, J: Dictionary, H: float, color: Color, casco := 0.0) -> Dictionary:
	var d := _load(style)
	var n: int = d["n"]
	var ref: PackedInt32Array = d["ref"]
	var w: PackedFloat32Array = d["peso"]
	var off: PackedFloat32Array = d["desl"]
	var fio: PackedFloat32Array = d["fio"]
	var k := H / _ref_h
	# corrente da física: o meio das fitas soltas em cada altura (HairMotion). De capacete o cabelo fica preso
	var sol: PackedFloat32Array = d["solto"]
	var move := casco <= 0.0 and not sol.is_empty()
	var nos := PackedVector3Array()
	var cnt := PackedInt32Array()
	nos.resize(HairMotion.N)
	cnt.resize(HairMotion.N)
	var hd: Vector3 = J["head"]
	var center := hd + Vector3(0, 0.03, 0)
	var r := (casco - hd.y) * 0.48
	var o := hd + Vector3(0, r * 1.09, 0.012 - r * 0.20)
	var e := Vector3(1.10, 1.12, 1.34) * r
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var cu := PackedFloat32Array()
	pos.resize(n)
	nrm.resize(n)
	col.resize(n)
	col.fill(color)
	cu.resize(n * 4)
	for i in n:
		var a := i * 3
		var p := P[ref[a]] * w[a] + P[ref[a + 1]] * w[a + 1] + P[ref[a + 2]] * w[a + 2] + Vector3(off[a], off[a + 1], off[a + 2]) * k
		if casco > 0.0 and p.y > o.y - r * 0.20:
			var q := p - o
			var u := (q / e).length()
			if u > 1.0:
				p = o + q / u
		pos[i] = p
		cu[i * 4] = fio[a]
		cu[i * 4 + 1] = fio[a + 1]
		cu[i * 4 + 2] = fio[a + 2]
		if move and sol[i] > 0.0:
			cu[i * 4 + 3] = sol[i]
			var c := roundi((sol[i] - (2.0 if sol[i] > 1.5 else 0.0)) * (HairMotion.N - 1))
			nos[c] += p
			cnt[c] += 1
	# a normal mistura a da fita com a da cabeça, e a tangente segue o fio: a luz corre pelo volume do penteado
	var tg := PackedFloat32Array()
	tg.resize(n * 4)
	for i in range(0, n - 1, 2):
		var t := fio[i * 3 + 1]
		var i1 := i + 2 if t < 0.999 and i + 2 < n else i
		var i0 := i - 2 if t > 0.001 and i >= 2 else i
		var along := pos[i1] - pos[i0]
		var f := (pos[i + 1] - pos[i]).cross(along)
		if f.dot(pos[i] - center) < 0.0:
			f = -f
		var v := (f.normalized() * 0.8 + (pos[i] - center).normalized() * 1.6).normalized()
		along = (along - v * along.dot(v)).normalized()
		for q in [i, i + 1]:
			nrm[q] = v
			tg[q * 4] = along.x
			tg[q * 4 + 1] = along.y
			tg[q * 4 + 2] = along.z
			tg[q * 4 + 3] = 1.0
	var idx: Dictionary = d["idx"]
	var top: String = Gfx.pick(["longe", "meio", "tri"])      # nos níveis baixos, menos camadas mesmo de perto
	var arr := AthleteBody._arrays(pos, nrm, d["uv"], idx[top], d["bones"], d["weights"])
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_CUSTOM0] = cu
	var lods := {}
	for q: Array in [[0.004, "meio"], [0.011, "longe"]]:
		if (idx[q[1]] as PackedInt32Array).size() < (idx[top] as PackedInt32Array).size():
			lods[q[0]] = idx[q[1]]
	for i in HairMotion.N:
		if cnt[i] == 0:
			nos = PackedVector3Array()
			break
		nos[i] /= float(cnt[i])
	return {"arrays": arr, "lods": lods, "mat": "fios", "nos": nos, "estilo": style,
		"fmt": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT}
