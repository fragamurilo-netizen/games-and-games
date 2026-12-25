class_name HairCards
extends RefCounted
## Penteados em fitas de fios (assets/humanos/makehuman/cabelos, por tools/content/gerar_cabelo.py). As fitas são presas
## aos triângulos da cabeça, então acompanham o rosto de cada um; o desenho dos fios é de fios.gdshader.

const Bn = preload("res://scripts/athlete/bones.gd")

## Penteados que balançam (HairSim). fitas: [quantas, pontos por fita] do rabo ou da trança, que são as últimas do arquivo.
## solto: altura em que o cabelo se solta da cabeça, a partir do olho e num corpo de 1,75 m; ponta: só o fim da fita.
## limite: até onde o cabelo solto sai do lugar, em partes da distância até a raiz.
## rigidez: puxão de volta à forma, da raiz à ponta; segura: parte do peso que o penteado já aguenta em repouso.
const SWING := {
	"rabo": {"fitas": [190, 13], "pontos": 6, "ar": 0.17, "dobra": 26.0, "grossura": 0.020, "rigidez": [0, 230, 70, 18, 6, 2], "segura": [0, 0.9, 0.6, 0.25, 0.05, 0]},
	"rabo_alto": {"fitas": [190, 13], "pontos": 6, "ar": 0.17, "dobra": 26.0, "grossura": 0.020, "rigidez": [0, 230, 70, 18, 6, 2], "segura": [0, 0.9, 0.6, 0.25, 0.05, 0]},
	"tranca": {"fitas": [45, 34], "pontos": 6, "ar": 0.075, "dobra": 130.0, "grossura": 0.013, "rigidez": [0, 260, 90, 30, 10, 4], "segura": [0, 0.9, 0.6, 0.25, 0.05, 0]},
	"longo": {"solto": -0.030, "pontos": 5, "ar": 0.15, "grossura": 0.006, "limite": 0.80, "rigidez": [0, 480, 200, 85, 45], "segura": [0, 1, 1, 0.9, 0.8]},
	"chanel": {"solto": 0.005, "pontos": 4, "ar": 0.09, "grossura": 0.004, "limite": 0.42, "rigidez": [0, 640, 400, 280], "segura": [0, 1, 1, 1]},
	"medio": {"solto": 0.045, "pontos": 3, "ar": 0.07, "grossura": 0.004, "limite": 0.30, "rigidez": [0, 520, 340], "segura": [0, 1, 1]},
	"nago": {"ponta": 0.79, "pontos": 3, "ar": 0.06, "grossura": 0.004, "limite": 0.60, "rigidez": [0, 300, 160], "segura": [0, 0.8, 0.5]},
}

static var _st: Dictionary = {}
static var _blob: Array[PackedByteArray] = []        # um por arquivo
static var _ref_h := 1.0
static var _mutex := Mutex.new()


static func has(style: String) -> bool:
	_open()
	return _st.has(style)


static func _open() -> void:
	_mutex.lock()
	if _st.is_empty():
		var all := {}
		for f: String in ["cabelos", "cabelos_afro"]:
			var d: Dictionary = MhBase._read_json(MhBase.DIR + f + ".json")
			if d.is_empty():
				continue
			_ref_h = float(d["altura"])
			for k: String in d["penteados"]:
				all[k] = d["penteados"][k]
				all[k]["arquivo"] = _blob.size()
			_blob.append(FileAccess.get_file_as_bytes(MhBase.DIR + f + ".bin"))
		_st = all
	_mutex.unlock()


static func _cut(e: Dictionary, k: String) -> PackedByteArray:
	var s: Array = e[k]
	return _blob[int(e["arquivo"])].slice(int(s[0]), int(s[0]) + int(s[1]))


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
			var t := _cut(e, k).to_int32_array()
			for i in range(0, t.size(), 3):
				var x := t[i + 1]
				t[i + 1] = t[i + 2]
				t[i + 2] = x
			idx[k] = t
		e["pronto"] = {"n": n, "ref": _cut(e, "ref").to_int32_array(), "peso": _cut(e, "peso").to_float32_array(), "desl": _cut(e, "desl").to_float32_array(),
			"uv": _vec2(_cut(e, "uv").to_float32_array()), "fio": _cut(e, "fio").to_float32_array(), "bones": bo, "weights": we, "idx": idx}
	_mutex.unlock()
	return e["pronto"]


## Onde a corrente do penteado passa e quanto cada ponto das fitas a segue, medido uma vez por penteado.
## Devolve os vértices que marcam cada nó; "w" vai em CUSTOM0.w: parte inteira = ao longo da corrente, fração = entre correntes.
static func _chain(style: String, pos: PackedVector3Array, eye_y: float, u: float, center: Vector3) -> Dictionary:
	_mutex.lock()
	var e: Dictionary = _st[style]
	if not e.has("corrente"):
		var sw: Dictionary = SWING[style]
		var n := pos.size()
		var nn := int(sw["pontos"])
		var cw := PackedFloat32Array()
		cw.resize(n)
		var marks: Array = []
		if sw.has("fitas"):
			var many := int(sw["fitas"][0])
			var S := int(sw["fitas"][1])
			var first := n - many * S * 2
			var path := PackedVector3Array()
			for k in S:
				var m := Vector3.ZERO
				for f in many:
					m += pos[first + (f * S + k) * 2] + pos[first + (f * S + k) * 2 + 1]
				path.append(m / (many * 2.0))
			var at := PackedFloat32Array([0.0])
			for k in range(1, S):
				at.append(at[k - 1] + path[k].distance_to(path[k - 1]))
			for i in range(first, n):
				var best := 1e9
				var s := 0.0
				for k in range(1, S):
					var d := path[k] - path[k - 1]
					var t := clampf((pos[i] - path[k - 1]).dot(d) / maxf(d.length_squared(), 1e-9), 0.0, 1.0)
					var q := pos[i].distance_squared_to(path[k - 1] + d * t)
					if q < best:
						best = q
						s = lerpf(at[k - 1], at[k], t)
				cw[i] = 1.0 + round(s / at[S - 1] * 4000.0)
			for k in nn:
				# o nó fica entre dois passos das fitas
				var want := at[S - 1] * k / (nn - 1.0)
				var j := 1
				while j < S - 1 and at[j] < want:
					j += 1
				var a := PackedInt32Array()
				var b := PackedInt32Array()
				for f in range(0, many, 3):
					a.append(first + (f * S + j - 1) * 2)
					b.append(first + (f * S + j) * 2)
				marks.append([a, b, clampf((want - at[j - 1]) / maxf(at[j] - at[j - 1], 1e-6), 0.0, 1.0)])
			e["correntes"] = 1
		else:
			# cabelo solto: três correntes, dos lados e atrás, e cada fio entre as duas mais próximas
			var fio: PackedFloat32Array = e["pronto"]["fio"]
			var top := eye_y + float(sw.get("solto", 0.0)) * u
			var low := 1e9
			for q in pos:
				low = minf(low, q.y)
			low = lerpf(top, low, 0.93)
			var bag: Array = []
			for k in nn * 3:
				bag.append([])
			for i in n:
				var s := (top - pos[i].y) / (top - low)
				if sw.has("ponta"):
					s = (fio[i * 3 + 1] - float(sw["ponta"])) / (1.0 - float(sw["ponta"]))
				if s <= 0.0:
					continue
				var c := clampf(1.0 + atan2(pos[i].x - center.x, center.z - pos[i].z) / 1.35, 0.0, 2.0)
				cw[i] = 1.0 + round(minf(s, 1.0) * 4000.0) + minf(c * 0.49, 0.98)
				var k := roundf(s * (nn - 1))
				if absf(c - roundf(c)) < 0.3 and absf(s * (nn - 1) - k) < 0.2 and k < nn:
					(bag[int(roundf(c)) * nn + int(k)] as Array).append(i)
			for k in nn * 3:
				var a: Array = bag[k]
				var thin := PackedInt32Array()
				for i in range(0, a.size(), maxi(a.size() / 40, 1)):
					thin.append(a[i])
				marks.append([thin, thin, 0.0])
			e["correntes"] = 3
		e["w"] = cw
		e["marcas"] = marks
		e["corrente"] = true
	_mutex.unlock()
	return e


static func _mean(pos: PackedVector3Array, ids: PackedInt32Array) -> Vector3:
	var m := Vector3.ZERO
	for i in ids:
		m += pos[i]
	return m / maxf(ids.size(), 1.0)


## Superfície do penteado para o corpo P. H é a altura do atleta; casco, a altura do topo do capacete (0 = sem).
static func build(style: String, P: PackedVector3Array, J: Dictionary, H: float, color: Color, casco := 0.0) -> Dictionary:
	var d := _load(style)
	var n: int = d["n"]
	var ref: PackedInt32Array = d["ref"]
	var w: PackedFloat32Array = d["peso"]
	var off: PackedFloat32Array = d["desl"]
	var fio: PackedFloat32Array = d["fio"]
	var k := H / _ref_h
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
	var out := {}
	if SWING.has(style) and Gfx.at(Gfx.ALTA):
		var e2 := _chain(style, pos, (J["l-eye"] as Vector3).y, H / 1.75, center)
		var sw: Dictionary = SWING[style]
		var cw: PackedFloat32Array = e2["w"]
		for i in n:
			cu[i * 4 + 3] = cw[i]
		if int(e2["correntes"]) > 0:
			var nos := PackedVector3Array()
			var nn := int(sw["pontos"])
			var mk: Array = e2["marcas"]
			for q in mk.size():
				var m: Array = mk[q]
				if (m[0] as PackedInt32Array).is_empty() and q % nn >= 2:
					nos.append(nos[q - 1] * 2.0 - nos[q - 2])      # poucos fios chegam aqui: a corrente segue reta
					continue
				if (m[0] as PackedInt32Array).is_empty():
					m = mk[nn + q % nn]                            # lado sem fio solto: anda com o de trás
				nos.append(_mean(pos, m[0]).lerp(_mean(pos, m[1]), m[2]))
			out = {"rabo": sw.has("fitas"), "correntes": e2["correntes"], "pontos": sw["pontos"], "ar": sw["ar"], "dobra": sw.get("dobra", 0.0), "grossura": sw["grossura"], "limite": sw.get("limite", 9.0),
				"rigidez": PackedFloat32Array(sw["rigidez"]), "segura": PackedFloat32Array(sw["segura"]), "nos": nos}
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
	return {"arrays": arr, "lods": lods, "mat": "fios", "balanco": out,
		"fmt": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT}
