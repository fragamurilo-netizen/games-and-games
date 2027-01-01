class_name HumanScan
extends RefCounted
## A forma do rosto real na cabeça 3D: 468 pontos medidos na foto do atleta (só números, sem imagem)
## puxam a malha até as proporções dele, com a profundidade do nariz, do queixo e das maçãs.
## `data/modelagem/malha478.bin` diz onde cada ponto cai no molde e `data/world/rostos3d.bin` guarda
## os rostos medidos. Os dois saem de `tools/modelagem/rosto478.py`.

const MESH := "res://data/modelagem/malha478.bin"
const FACES := "res://data/world/rostos3d.bin"
## Quanto do relevo da foto entra: a profundidade lida numa foto só é menos segura que o desenho de frente.
const DEPTH := 0.85
const PASSES := 5
const EYE_L := [362, 385, 387, 263, 373, 380]
const EYE_R := [33, 160, 158, 133, 153, 144]

## A linha da boca de um canto ao outro: o lábio de cima e, na mesma ordem, o ponto de baixo que encosta nele.
const LIP_UP := [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308]
const LIP_LOW := [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308]

static var _lock := Mutex.new()
static var _mesh := {}
static var _faces := {}


static func has(slug: String) -> bool:
	return slug != "" and _people().get("id", {}).has(slug)


static func _load_mesh() -> Dictionary:
	_lock.lock()
	if _mesh.is_empty():
		var b := FileAccess.get_file_as_bytes(MESH)
		if b.size() > 28 and b.slice(0, 4).get_string_from_ascii() == "CPM1":
			var n := b.decode_s32(4)
			var nv := b.decode_s32(8)
			var wide := b.decode_s32(12)
			var kw := b.decode_s32(16)
			var kf := b.decode_s32(20)
			var at := 28
			var sizes := [n * 12, n * 12, n * 12, n * 12, wide * 4, nv * 4,
				n * kw * 4, n * kw * 4, n * kf * 4, n * kf * 4, nv * kw * 4, nv * kw * 4, nv * kf * 4, nv * kf * 4]
			var parts := []
			for s: int in sizes:
				parts.append(b.slice(at, at + s))
				at += s
			_mesh = {"n": n, "nv": nv, "kw": kw, "kf": kf,
				"tri": parts[0].to_int32_array(), "bar": parts[1].to_float32_array(), "bias": parts[2].to_vector3_array(),
				"at": parts[3].to_vector3_array(), "pick": parts[4].to_int32_array(), "verts": parts[5].to_int32_array(),
				"pwi": parts[6].to_int32_array(), "pww": parts[7].to_float32_array(), "pfi": parts[8].to_int32_array(), "pfw": parts[9].to_float32_array(),
				"vwi": parts[10].to_int32_array(), "vww": parts[11].to_float32_array(), "vfi": parts[12].to_int32_array(), "vfw": parts[13].to_float32_array()}
	_lock.unlock()
	return _mesh


static func _people() -> Dictionary:
	_lock.lock()
	if _faces.is_empty():
		_faces = {"id": {}}
		var b := FileAccess.get_file_as_bytes(FACES)
		if b.size() > 20 and b.slice(0, 4).get_string_from_ascii() == "CPR1":
			var n := b.decode_s32(4)
			var count := b.decode_s32(8)
			var k := b.decode_s32(12)
			var head := b.decode_s32(16)
			var names: Array = JSON.parse_string(b.slice(20, 20 + head).get_string_from_utf8())
			var at := 20 + ((head + 3) & ~3)
			var id := {}
			for i in names.size():
				id[String(names[i])] = i
			_faces = {"n": n, "k": k, "id": id, "count": count, "mean": b.slice(at, at + n * 12).to_float32_array()}
			at += n * 12
			_faces["span"] = b.slice(at, at + k * 4).to_float32_array()
			at += k * 4
			_faces["top"] = b.slice(at, at + k * 4).to_float32_array()
			at += k * 4
			_faces["base"] = b.slice(at, at + k * n * 6)
			at += k * n * 6
			_faces["code"] = b.slice(at, at + count * k)
	_lock.unlock()
	return _faces


## Desvio de cada ponto em relação ao molde (dm), já de frente e na escala do molde.
static func offsets(slug: String) -> PackedVector3Array:
	var f := _people()
	if not f.id.has(slug):
		return PackedVector3Array()
	var n: int = f.n
	var k: int = f.k
	var row: int = f.id[slug]
	var out: PackedFloat32Array = (f.mean as PackedFloat32Array).duplicate()
	var base: PackedByteArray = f.base
	var code: PackedByteArray = f.code
	for c in k:
		var w := float(code.decode_s8(row * k + c)) * float(f.span[c]) * float(f.top[c])
		if w == 0.0:
			continue
		var at := c * n * 6
		for i in n * 3:
			out[i] += base.decode_s16(at + i * 2) * w
	return out.to_byte_array().to_vector3_array()


static func _on(m: Dictionary, p: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = m.n
	out.resize(n)
	var tri: PackedInt32Array = m.tri
	var bar: PackedFloat32Array = m.bar
	for i in n:
		out[i] = p[tri[i * 3]] * bar[i * 3] + p[tri[i * 3 + 1]] * bar[i * 3 + 1] + p[tri[i * 3 + 2]] * bar[i * 3 + 2]
	return out


## Mistura dos `k` vizinhos de cada ponto; o peso que falta até 1 fica parado.
static func _blend(ids: PackedInt32Array, wt: PackedFloat32Array, k: int, count: int, src: PackedVector3Array, rest: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(count)
	for i in count:
		var sum := Vector3.ZERO
		var tot := rest
		var at := i * k
		for q in k:
			var w := wt[at + q]
			if w <= 0.0:
				break
			sum += src[ids[at + q]] * w
			tot += w
		out[i] = sum / tot
	return out


## Leva a cabeça de `p` (dm) até os pontos `off` do atleta e acompanha com os olhos e as juntas deles.
static func apply(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, off: PackedVector3Array) -> void:
	var m := _load_mesh()
	if m.is_empty() or off.size() != int(m.n):
		return
	var n: int = m.n
	var now := _on(m, p)
	var at: PackedVector3Array = m.at
	# O rosto medido entra no lugar e no tamanho do rosto que a malha já tem: o corpo manda na escala.
	var want := PackedVector3Array()
	want.resize(n)
	var cw := Vector3.ZERO
	var cn := Vector3.ZERO
	off = off.duplicate()
	seal(off)
	for i in n:
		want[i] = at[i] + Vector3(off[i].x * DEPTH, off[i].y, off[i].z)
		cw += want[i]
		cn += now[i]
	cw /= n
	cn /= n
	var a := 0.0
	var b := 0.0
	for i in n:
		a += (now[i] - cn).dot(want[i] - cw)
		b += (want[i] - cw).length_squared()
	var s := a / b
	var left := PackedVector3Array()
	left.resize(n)
	for i in n:
		left[i] = cn + (want[i] - cw) * s - now[i]
	pull(d, p, j, now, left)


## Os dois lábios andam juntos na linha da boca: no molde eles se encostam, e puxar cada um pelo seu ponto abria uma fresta
## ou cruzava as duas bordas. Quem abre a boca é a expressão.
static func seal(move: PackedVector3Array) -> void:
	var line := PackedVector3Array()
	for k in LIP_UP.size():
		line.append((move[LIP_UP[k]] + move[LIP_LOW[k]]) * 0.5)
	for k in LIP_UP.size():
		var v := line[k]
		if k > 0 and k < LIP_UP.size() - 1:
			v = v * 0.5 + (line[k - 1] + line[k + 1]) * 0.25
		move[LIP_UP[k]] = v
		move[LIP_LOW[k]] = v


## Puxa a malha até que cada ponto de `now` ande `left`. Primeiro o conjunto da cabeça, com poucos pontos espalhados;
## depois o detalhe.
static func pull(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, now: PackedVector3Array, left: PackedVector3Array) -> void:
	var m := _load_mesh()
	var n: int = m.n
	var pick: PackedInt32Array = m.pick
	var wide := PackedVector3Array()
	wide.resize(pick.size())
	for turn in PASSES:
		var got := _blend(m.pwi, m.pww, m.kw, n, wide, 0.12)
		for i in pick.size():
			wide[i] += left[pick[i]] - got[pick[i]]
	var got_w := _blend(m.pwi, m.pww, m.kw, n, wide, 0.12)
	var fine := PackedVector3Array()
	fine.resize(n)
	var rest := PackedVector3Array()
	rest.resize(n)
	for i in n:
		rest[i] = left[i] - got_w[i]
	for turn in PASSES:
		var got := _blend(m.pfi, m.pfw, m.kf, n, fine, 0.10)
		for i in n:
			fine[i] += (rest[i] - got[i]) * 0.8
	var verts: PackedInt32Array = m.verts
	var lids := [_lids(d, p, j[d.joint_id["l-eye"]]), _lids(d, p, j[d.joint_id["r-eye"]])]
	var dw := _blend(m.vwi, m.vww, m.kw, verts.size(), wide, 0.12)
	var df := _blend(m.vfi, m.vfw, m.kf, verts.size(), fine, 0.10)
	for i in verts.size():
		p[verts[i]] += dw[i] + df[i]
	# Olhos e dentes são peças soltas dentro da cabeça: andam inteiros com a pálpebra e com a boca. O globo fica
	# na mesma proporção entre os dois cantos e entre as duas pálpebras. A média dos seis pontos não serve: na
	# foto os quatro da pálpebra escorregam para o nariz, e com ela o olhar entortava até 5 mm.
	var after := _on(m, p)
	for side: Array in [[EYE_L, "l-eye"], [EYE_R, "r-eye"]]:
		var e: Array = side[0]
		var c: Vector3 = j[d.joint_id[side[1]]]
		var depth := 0.0
		for i: int in e:
			depth += (after[i].x - now[i].x) / 6.0
		var across := (c.z - now[e[0]].z) / (now[e[3]].z - now[e[0]].z)
		var low := (now[e[4]].y + now[e[5]].y) * 0.5
		var up := (c.y - low) / ((now[e[1]].y + now[e[2]].y) * 0.5 - low)
		var to := Vector3(c.x + depth, lerpf((after[e[4]].y + after[e[5]].y) * 0.5, (after[e[1]].y + after[e[2]].y) * 0.5, up),
				lerpf(after[e[0]].z, after[e[3]].z, across))
		_shift(d, p, "eyes", to - c, signf(c.z))
		j[d.joint_id[side[1]]] = to
		_clear_globe(p, lids[0 if side[1] == "l-eye" else 1], to)
	var bite := (left[13] + left[14] + left[61] + left[291]) * 0.25
	for part: String in ["teeth", "tongue"]:
		_shift(d, p, part, bite, 0.0)


static var _mouth := {}


## Em volta da boca o que a malha andou é igualado entre os vizinhos do molde, dos dois lados da fresta: a linha dos
## lábios continua encostada e sem serrilha, e a forma deles segue a da foto.
static func calm_lips(d: HumanData, p: PackedVector3Array) -> void:
	_lock.lock()
	if _mouth.is_empty():
		var ids := PackedInt32Array()
		var seen := {}
		for q in d.tris["head"]:
			var v: int = d.rpos[q]
			if seen.has(v):
				continue
			seen[v] = true
			var a := d.pos[v]
			if a.x > 1.05 and absf(a.z) < 0.40 and a.y > 6.36 and a.y < 6.90:
				ids.append(v)
		var near: Array[PackedInt32Array] = []
		var wt: Array[PackedFloat32Array] = []
		for v in ids:
			var a := d.pos[v]
			var mine := PackedInt32Array()
			var w := PackedFloat32Array()
			for k in ids.size():
				# Para dentro da boca a distância conta menos: o avesso do lábio anda com a frente dele.
				var gap := (d.pos[ids[k]] - a) * Vector3(0.5, 1.0, 0.8)
				var far := gap.length_squared() / (2.0 * 0.034 * 0.034)
				if far < 4.5:
					mine.append(k)
					w.append(exp(-far))
			near.append(mine)
			wt.append(w)
		_mouth = {"ids": ids, "near": near, "wt": wt}
	_lock.unlock()
	var ids: PackedInt32Array = _mouth.ids
	var moved := PackedVector3Array()
	for v in ids:
		moved.append(p[v] - d.pos[v])
	for k in ids.size():
		var a := d.pos[ids[k]]
		var mask := smoothstep(0.40, 0.31, absf(a.z)) * smoothstep(6.36, 6.46, a.y) * smoothstep(6.90, 6.79, a.y)
		if mask <= 0.0:
			continue
		var sum := Vector3.ZERO
		var tot := 0.0
		var near: PackedInt32Array = _mouth.near[k]
		var wt: PackedFloat32Array = _mouth.wt[k]
		for q in near.size():
			sum += moved[near[q]] * wt[q]
			tot += wt[q]
		p[ids[k]] = d.pos[ids[k]] + moved[k].lerp(sum / tot, mask)


## Pele e cílio em volta de um olho e a distância deles até o centro do globo.
static func _lids(d: HumanData, p: PackedVector3Array, c: Vector3) -> Dictionary:
	var out := {}
	for part: String in ["head", "lash"]:
		for q in d.tris[part]:
			var v: int = d.rpos[q]
			if not out.has(v) and p[v].distance_squared_to(c) < 0.09:
				out[v] = p[v].distance_to(c)
	return out


## A pálpebra não pode ficar mais perto do centro do globo do que estava no molde. Num rosto largo o canto de fora
## afundava e o branco do olho aparecia por cima da pele.
static func _clear_globe(p: PackedVector3Array, lids: Dictionary, c: Vector3) -> void:
	for v: int in lids:
		var off := p[v] - c
		var far := off.length()
		var keep := minf(float(lids[v]), 0.175)
		if far < keep and far > 0.01:
			p[v] = c + off * (keep / far)


static func _shift(d: HumanData, p: PackedVector3Array, part: String, move: Vector3, side: float) -> void:
	var done := {}
	for q in d.tris[part]:
		var v: int = d.rpos[q]
		if done.has(v) or (side != 0.0 and signf(d.pos[v].z) != side):
			continue
		done[v] = true
		p[v] += move


# --- Pele --------------------------------------------------------------------------------------

const SKINS := "res://data/world/peles3d.bin"
## Quantos rostos prontos ficam na memória (os dois da luta, os da ficha e os de ida e volta).
const KEEP := 10
## Quanto da sombra larga da foto sai da pele, quanto do matiz medido fica e o alcance dessa conta.
const EVEN := 0.75
const HUE := 0.6
const BLUR := 3
## Contorno do rosto no detector: abaixo dele a foto mostra o pescoço, não a mandíbula.
const JAW := [454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234]
static var _jaw := PackedFloat32Array()
static var _skins := {}
static var _made := {}


static func _load_skins() -> Dictionary:
	_lock.lock()
	if _skins.is_empty():
		_skins = {"id": {}}
		var b := FileAccess.get_file_as_bytes(SKINS)
		if b.size() > 28 and b.slice(0, 4).get_string_from_ascii() == "CPS1":
			var n := b.decode_s32(4)
			var out := {"w": b.decode_s32(8), "h": b.decode_s32(12), "x0": b.decode_s32(16), "x1": b.decode_s32(20), "id": {}}
			var head := b.decode_s32(24)
			var names: Array = JSON.parse_string(b.slice(28, 28 + head).get_string_from_utf8())
			for i in names.size():
				out.id[String(names[i])] = i
			var at := 28 + ((head + 3) & ~3)
			for part: String in ["luz", "cor", "pelo"]:
				var size := b.decode_s32(at)
				var k := b.decode_s32(at + 4)
				var from := at
				at += 8
				var q := {"n": size, "k": k, "mean": b.slice(at, at + size * 4).to_float32_array()}
				at += size * 4
				q["span"] = b.slice(at, at + k * 4).to_float32_array()
				at += k * 4
				q["top"] = b.slice(at, at + k * 4).to_float32_array()
				at += k * 4
				q["base"] = b.slice(at, at + k * size)
				at += k * size
				q["code"] = b.slice(at, at + n * k)
				at += n * k
				at += (4 - (at - from) % 4) % 4
				out[part] = q
			out["tons"] = b.slice(at, at + n * 9)
			out["tem"] = b.slice(at + n * 9, at + n * 11)
			_skins = out
	_lock.unlock()
	return _skins


## Para cada coluna do mapa, a altura (0 a 1) da linha da mandíbula do molde.
static func _jaw_line(w: int) -> PackedFloat32Array:
	if _jaw.size() == w:
		return _jaw
	var line := PackedVector2Array()
	var at: PackedVector3Array = _load_mesh().at
	for id: int in JAW:
		var p := at[id]
		line.append(Vector2(0.5 - atan2(p.z, p.x - 0.45) / 3.5, (8.45 - p.y) / 2.5))
	var out := PackedFloat32Array()
	out.resize(w)
	for x in w:
		var u := (x + 0.5) / w
		var low := 0.0
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			if (a.x - u) * (b.x - u) <= 0.0 and a.x != b.x:
				low = maxf(low, lerpf(a.y, b.y, (u - a.x) / (b.x - a.x)))
		out[x] = low
	_jaw = out
	return out


static func _mix_of(q: Dictionary, row: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = (q.mean as PackedFloat32Array).duplicate()
	var size: int = q.n
	var k: int = q.k
	var base: PackedByteArray = q.base
	var code: PackedByteArray = q.code
	for c in k:
		var w := float(code.decode_s8(row * k + c)) * float(q.span[c]) * float(q.top[c])
		if absf(w) < 1e-5:
			continue
		var at := c * size
		for i in size:
			var v := base[at + i]
			out[i] += (v if v < 128 else v - 256) * w
	return out


## Tira da medida a sombra larga da luz do estúdio (bochecha e queixo escuros sob a testa clara): a
## arena já faz a sombra dela. Marcas, sobrancelha, lábio e pelo, que são desenho fino, ficam.
static func _even(light: PackedFloat32Array, fur: PackedFloat32Array, wide: int, h: int, half: int) -> void:
	var cw := wide / 4
	var ch := h / 4
	var sum := PackedFloat32Array()
	var tot := PackedFloat32Array()
	sum.resize(cw * ch)
	tot.resize(cw * ch)
	for y in ch * 4:
		for x in cw * 4:
			var v := light[y * wide + x]
			var at := ((y / 2) * half + x / 2) * 2
			var wt := clampf(1.0 - 1.6 * fur[at] - fur[at + 1], 0.02, 1.0) * clampf(1.0 + v * 0.8, 0.05, 1.0)
			sum[(y / 4) * cw + x / 4] += v * wt
			tot[(y / 4) * cw + x / 4] += wt
	for pass_i in 2:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var a := sum.duplicate()
			var b := tot.duplicate()
			for y in ch:
				for x in cw:
					var sa := 0.0
					var sb := 0.0
					for q in range(-BLUR, BLUR + 1):
						var at := clampi(y + step.y * q, 0, ch - 1) * cw + clampi(x + step.x * q, 0, cw - 1)
						sa += a[at]
						sb += b[at]
					sum[y * cw + x] = sa
					tot[y * cw + x] = sb
	for y in h:
		var fy := clampf((y - 1.5) / 4.0, 0.0, ch - 1.001)
		var y0 := int(fy)
		for x in wide:
			var fx := clampf((x - 1.5) / 4.0, 0.0, cw - 1.001)
			var i := y0 * cw + int(fx)
			var tx := fx - int(fx)
			var top := lerpf(sum[i] / tot[i], sum[i + 1] / tot[i + 1], tx)
			var low := lerpf(sum[i + cw] / tot[i + cw], sum[i + cw + 1] / tot[i + cw + 1], tx)
			light[y * wide + x] -= EVEN * lerpf(top, low, fy - y0)


## A pele medida do atleta: {tom, mapa (cor e alcance), pelo (barba e cabelo), barba, cabelo}. Vazio
## quando ele não foi medido. O mapa sai de umas 130 medidas; nenhuma foto vai no jogo.
## O cabelo cortado na máquina deixa o couro passar entre os fios, e a medida da foto lia esses pontos como
## pele: a frente da cabeça saía com buracos. Da linha da testa para cima o cabelo é contínuo, então o que
## já começou numa coluna não some mais adiante.
## Devolve a altura da linha em cada coluna do rosto, no mesmo formato do retrato, ou vazio se não há cabelo.
static func _close_crown(fur: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var line := PackedInt32Array()
	line.resize(w)
	line.fill(-1)
	for x in w:
		var run := 0
		for y in range(int(h * 0.30), -1, -1):
			run = run + 1 if fur[(y * w + x) * 2 + 1] > 120 else 0
			if run >= 2:
				line[x] = y + 1
				break
	for x in w:
		# Uma coluna sem fio entre duas que têm é falha da medida, não entrada na testa.
		var left := maxi(line[maxi(0, x - 1)], line[maxi(0, x - 2)])
		var right := maxi(line[mini(w - 1, x + 1)], line[mini(w - 1, x + 2)])
		var from := line[x] if line[x] >= 0 else (mini(left, right) if left >= 0 and right >= 0 else -1)
		var held := 0
		for y in range(from, -1, -1):
			var at := (y * w + x) * 2 + 1
			held = mini(maxi(held, fur[at]) + 28, 255)
			fur[at] = held
	var fringe := PackedFloat32Array()
	var found := 0
	for k in HumanPortrait.LW:
		var at := line[clampi(int((k + 0.5) * w / HumanPortrait.LW), 0, w - 1)]
		fringe.append(8.45 - 2.5 * (at + 1.0) / h if at >= 0 else 8.2)
		if at >= 0 and absi(k - HumanPortrait.LW / 2) < 5:
			found += 1
	return fringe if found >= 6 else PackedFloat32Array()


static func skin(slug: String) -> Dictionary:
	if slug == "":
		return {}
	var s := _load_skins()
	if not s.id.has(slug):
		return {}
	_lock.lock()
	var ready: Dictionary = _made.get(slug, {})
	_lock.unlock()
	if not ready.is_empty():
		return ready
	var row: int = s.id[slug]
	var w: int = s.w
	var h: int = s.h
	var x0: int = s.x0
	var wide: int = int(s.x1) - x0
	var light := _mix_of(s.luz, row)
	var tint := _mix_of(s.cor, row)
	var fur := _mix_of(s.pelo, row)
	var tones: PackedByteArray = s.tons
	var tone := Color8(tones[row * 9], tones[row * 9 + 1], tones[row * 9 + 2])
	var half := (wide + 1) / 2
	_even(light, fur, wide, h, half)
	var jaw := _jaw_line(w)
	var face := PackedByteArray()
	face.resize(w * h * 4)
	for y in h:
		for x in w:
			var o := (y * w + x) * 4
			var cx := clampi(x - x0, 0, wide - 1)
			var at := (y / 2) * half + cx / 2
			var k := exp(light[y * wide + cx])
			face[o] = clampi(int(255.0 * tone.r * k * exp(tint[at * 3] * HUE)), 0, 255)
			face[o + 1] = clampi(int(255.0 * tone.g * k * exp(tint[at * 3 + 1] * HUE)), 0, 255)
			face[o + 2] = clampi(int(255.0 * tone.b * k * exp(tint[at * 3 + 2] * HUE)), 0, 255)
			# Some na linha da mandíbula: dali para baixo a foto mostra a sombra do pescoço.
			var low := 1.0 - smoothstep(-0.035, 0.012, (y + 0.5) / h - jaw[x])
			var side := absf((x + 0.5) / w - 0.5)
			face[o + 3] = int(255.0 * low * (1.0 - smoothstep(0.17, 0.25, side)) * (1.0 - smoothstep(0.15, 0.45, fur[at * 2 + 1])))
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, face)
	# O dobro por interpolação cúbica: o desenho largo do rosto não mostra os quadrados.
	img.resize(w * 3, h * 3, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	var hw := w / 2
	var hh := (h + 1) / 2
	var hx := x0 / 2
	var down := PackedByteArray()
	down.resize(hw * hh * 2)
	for y in hh:
		for x in hw:
			var at := (y * half + clampi(x - hx, 0, half - 1)) * 2
			down[(y * hw + x) * 2] = clampi(int(fur[at] * 255.0), 0, 255)
			down[(y * hw + x) * 2 + 1] = clampi(int(fur[at + 1] * 255.0), 0, 255)
	var fringe := _close_crown(down, hw, hh)
	var out := {"tom": tone, "mapa": ImageTexture.create_from_image(img),
		"pelo": ImageTexture.create_from_image(Image.create_from_data(hw, hh, false, Image.FORMAT_RG8, down))}
	if not fringe.is_empty():
		out["franja"] = fringe
	if (s.tem as PackedByteArray)[row * 2] > 0:
		out["barba"] = Color8(tones[row * 9 + 3], tones[row * 9 + 4], tones[row * 9 + 5])
	if (s.tem as PackedByteArray)[row * 2 + 1] > 0:
		out["cabelo"] = Color8(tones[row * 9 + 6], tones[row * 9 + 7], tones[row * 9 + 8])
	_lock.lock()
	if _made.size() >= KEEP:
		_made.erase(_made.keys()[0])
	_made[slug] = out
	_lock.unlock()
	return out
