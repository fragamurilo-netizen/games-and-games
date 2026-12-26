extends RefCounted
## Buffer de vértices de um personagem (corpo, cabeça, mãos, pés, cabelo e roupa numa malha só,
## com pele de ossos). Cada parte escreve aqui; no fim `normals_from_tris` acerta as normais das
## partes lisas pelas faces (assim a mão emenda no pulso sem quina) e `lod_tris` junta os índices
## mais leves para longe.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var idx := PackedInt32Array()
## índices dos níveis de detalhe (1 = metade, 2 = um quarto); partes sem LOD repetem os da cheia
var lod1 := PackedInt32Array()
var lod2 := PackedInt32Array()
## vértices cuja normal sai das faces (o resto já vem com a normal certa)
var smooth := PackedByteArray()
## Camadas de roupa (só no corpo, material M_LAYERED): cor da peça de cima e da de baixo em rgb e a
## distância com sinal até a borda da peça em a (positiva = coberto). O shader corta a borda por
## pixel, então gola, manga e barra saem lisas em vez de seguir os triângulos.
var lay_top := PackedFloat32Array()
var lay_bot := PackedFloat32Array()
## Textura pronta (CUSTOM2): xy = coordenada, z = camada, w = 0 quando o vértice não usa textura.
## Na pele: z = camada da pele + 4 se é o recorte da cabeça, w = 1 + idade (0 jovem a 0,99 idosa)
## + 2 se é menor de idade. Nas peças de fios (cabelo, cílios): z = camada, w = 1.
## Quem não escreve aqui fica com zeros (`to_arrays` completa).
var tex := PackedFloat32Array()

const M_LAYERED := 8
## Formato extra da malha: CUSTOM0 e CUSTOM1 em float.
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)


func add(p: Vector3, n: Vector3, c: Color, mat: int, puv: Vector2, bw: Array, smooth_n := false) -> int:
	var i := verts.size()
	verts.append(p)
	norms.append(n.normalized() if n.length_squared() > 1e-12 else Vector3.UP)
	cols.append(c)
	uvs.append(Vector2(mat, 0))
	uv2s.append(puv)
	smooth.append(1 if smooth_n else 0)
	_no_layers()
	var tot := 0.0
	var n_b := mini(bw.size(), 4)
	for k in n_b:
		tot += float(bw[k][1])
	for k in 4:
		if k < n_b:
			bones.append(int(bw[k][0]))
			weights.append(float(bw[k][1]) / maxf(tot, 0.0001))
		else:
			bones.append(0)
			weights.append(0.0)
	return i


## Acrescenta um bloco de vértices de uma vez (mesma cor e material, normais lisas, sem camadas).
## Devolve o índice do primeiro. `bw` e `ww` têm 4 por vértice.
func add_bulk(V: PackedVector3Array, N: PackedVector3Array, bw: PackedInt32Array, ww: PackedFloat32Array, c: Color, mat: int) -> int:
	var i0 := verts.size()
	var n := V.size()
	verts.append_array(V)
	norms.append_array(N)
	bones.append_array(bw)
	weights.append_array(ww)
	var cc := PackedColorArray()
	cc.resize(n)
	cc.fill(c)
	cols.append_array(cc)
	var uu := PackedVector2Array()
	uu.resize(n)
	uu.fill(Vector2(mat, 0))
	uvs.append_array(uu)
	uu.fill(Vector2.ZERO)
	uv2s.append_array(uu)
	var sm := PackedByteArray()
	sm.resize(n)
	sm.fill(1)
	smooth.append_array(sm)
	var lt := PackedFloat32Array()
	lt.resize(n * 4)
	lt.fill(-1.0)
	lay_top.append_array(lt)
	lay_bot.append_array(lt)
	return i0


## Dados extras de um vértice (CUSTOM0 e CUSTOM1) sem mexer no material.
func set_custom(i: int, a: Color, b: Color) -> void:
	lay_top[i * 4] = a.r
	lay_top[i * 4 + 1] = a.g
	lay_top[i * 4 + 2] = a.b
	lay_top[i * 4 + 3] = a.a
	lay_bot[i * 4] = b.r
	lay_bot[i * 4 + 1] = b.g
	lay_bot[i * 4 + 2] = b.b
	lay_bot[i * 4 + 3] = b.a


## Liga o vértice `i` a uma textura pronta (CUSTOM2): coordenada e camada.
func set_tex(i: int, uv: Vector2, layer: float) -> void:
	if tex.size() < (i + 1) * 4:
		tex.resize((i + 1) * 4)
	tex[i * 4] = uv.x
	tex[i * 4 + 1] = uv.y
	tex[i * 4 + 2] = layer
	tex[i * 4 + 3] = 1.0


## Triângulos já prontos (índices deste buffer, frente horária) com os dois níveis de LOD.
func add_tris(full: PackedInt32Array, l1: PackedInt32Array, l2: PackedInt32Array) -> void:
	idx.append_array(full)
	lod1.append_array(l1)
	lod2.append_array(l2)


## Triângulo com o sentido acertado pela normal (frente do Godot = horário visto de fora).
func tri(a: int, b: int, c: int, lod := 3) -> void:
	var fn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	var an := norms[a] + norms[b] + norms[c]
	var t: PackedInt32Array
	if fn.dot(an) > 0.0:
		t = PackedInt32Array([a, c, b])
	else:
		t = PackedInt32Array([a, b, c])
	idx.append_array(t)
	if lod & 1:
		lod1.append_array(t)
	if lod & 2:
		lod2.append_array(t)


## Triângulo virado para o lado de `n` (borda de lâmina, onde as normais dos vértices brigam).
func tri_n(a: int, b: int, c: int, n: Vector3, lod := 3) -> void:
	var fn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	var t := PackedInt32Array([a, c, b]) if fn.dot(n) > 0.0 else PackedInt32Array([a, b, c])
	idx.append_array(t)
	if lod & 1:
		lod1.append_array(t)
	if lod & 2:
		lod2.append_array(t)


## Triângulo já no sentido certo (a, b, c anti-horário visto de fora).
func tri_ccw(a: int, b: int, c: int, lod := 3) -> void:
	var t := PackedInt32Array([a, c, b])
	idx.append_array(t)
	if lod & 1:
		lod1.append_array(t)
	if lod & 2:
		lod2.append_array(t)


## Grade de anéis (linhas de vértices, a última coluna pode repetir a primeira); `closed` fecha a volta.
## Monta também os LODs pulando linhas/colunas.
func grid(rows: Array, closed: bool, lod_ok := true, lod_mask := 3) -> void:
	var nr := rows.size()
	if nr < 2:
		return
	var nc: int = (rows[0] as PackedInt32Array).size()
	var ncol := nc if closed else nc - 1
	for r in nr - 1:
		var a: PackedInt32Array = rows[r]
		var b: PackedInt32Array = rows[r + 1]
		for c in ncol:
			var c1 := (c + 1) % nc
			tri(a[c], b[c], a[c1], 0)
			tri(a[c1], b[c], b[c1], 0)
	if lod_mask == 0:
		return
	if not lod_ok:
		_grid_lod(rows, closed, 1, 1, lod_mask)
		return
	if lod_mask & 1:
		_grid_lod(rows, closed, 2, 2, 1)
	if lod_mask & 2:
		_grid_lod(rows, closed, 4, 4, 2)


## Grade grande com o mesmo sentido em todos os triângulos (decidido uma vez pelo primeiro
## quadrado, como `tri` faria): bem mais rápida que `grid`. LODs pulando 2 e 4 linhas/colunas.
func grid_fast(rows: Array, closed: bool) -> void:
	var nr := rows.size()
	if nr < 2:
		return
	var nc: int = (rows[0] as PackedInt32Array).size()
	var r0: PackedInt32Array = rows[nr / 2 - 1] if nr > 2 else rows[0]
	var r1: PackedInt32Array = rows[nr / 2] if nr > 2 else rows[1]
	var a := r0[0]
	var b := r1[0]
	var c := r0[1]
	var fn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	var flip := fn.dot(norms[a] + norms[b] + norms[c]) > 0.0
	for lv in 3:
		var st := 1 << lv
		var rr := PackedInt32Array()
		for r in range(0, nr, st):
			rr.append(r)
		if rr[rr.size() - 1] != nr - 1:
			rr.append(nr - 1)
		var cc := PackedInt32Array()
		var sc := st
		if closed and (nc % sc != 0 or nc < sc * 3):
			sc = 1
		for k in range(0, nc, sc):
			cc.append(k)
		if not closed and cc[cc.size() - 1] != nc - 1:
			cc.append(nc - 1)
		var ncc := cc.size() if closed else cc.size() - 1
		var out := PackedInt32Array()
		out.resize((rr.size() - 1) * ncc * 6)
		var w := 0
		for i in rr.size() - 1:
			var ra: PackedInt32Array = rows[rr[i]]
			var rb: PackedInt32Array = rows[rr[i + 1]]
			for k in ncc:
				var c0 := cc[k]
				var c1 := cc[(k + 1) % cc.size()]
				var p0 := ra[c0]
				var p1 := rb[c0]
				var p2 := ra[c1]
				var p3 := rb[c1]
				if flip:
					out[w] = p0
					out[w + 1] = p2
					out[w + 2] = p1
					out[w + 3] = p2
					out[w + 4] = p3
					out[w + 5] = p1
				else:
					out[w] = p0
					out[w + 1] = p1
					out[w + 2] = p2
					out[w + 3] = p2
					out[w + 4] = p1
					out[w + 5] = p3
				w += 6
		if lv == 0:
			idx.append_array(out)
		elif lv == 1:
			lod1.append_array(out)
		else:
			lod2.append_array(out)


func _grid_lod(rows: Array, closed: bool, sr: int, sc: int, mask: int) -> void:
	var nr := rows.size()
	var nc: int = (rows[0] as PackedInt32Array).size()
	var rr: Array = []
	for r in range(0, nr, sr):
		rr.append(r)
	if rr[rr.size() - 1] != nr - 1:
		rr.append(nr - 1)
	var cc: Array = []
	if closed:
		if nc % sc != 0 or nc < sc * 3:
			sc = 1
		for c in range(0, nc, sc):
			cc.append(c)
	else:
		for c in range(0, nc, sc):
			cc.append(c)
		if cc[cc.size() - 1] != nc - 1:
			cc.append(nc - 1)
	var ncc := cc.size() if closed else cc.size() - 1
	for i in rr.size() - 1:
		var a: PackedInt32Array = rows[rr[i]]
		var b: PackedInt32Array = rows[rr[i + 1]]
		for k in ncc:
			var c0: int = cc[k]
			var c1: int = cc[(k + 1) % cc.size()]
			_tri_lod(a[c0], b[c0], a[c1], mask)
			_tri_lod(a[c1], b[c0], b[c1], mask)


func _tri_lod(a: int, b: int, c: int, mask: int) -> void:
	if a == b or b == c or a == c:
		return
	var fn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	var an := norms[a] + norms[b] + norms[c]
	var t := PackedInt32Array([a, c, b]) if fn.dot(an) > 0.0 else PackedInt32Array([a, b, c])
	if mask & 1:
		lod1.append_array(t)
	if mask & 2:
		lod2.append_array(t)


## Leque fechando um anel num ponto (ponta de dedo, topo de tubo).
func fan(ring: PackedInt32Array, tip: int, closed := true, lod_mask := 3) -> void:
	var n := ring.size()
	var m := n if closed else n - 1
	for k in m:
		tri(ring[k], tip, ring[(k + 1) % n], lod_mask)


## Normais das partes lisas pela média das faces em volta (pesadas pela área).
func normals_from_tris() -> void:
	var acc := PackedVector3Array()
	acc.resize(verts.size())
	var nt := idx.size() / 3
	for t in nt:
		var a := idx[t * 3]
		var b := idx[t * 3 + 1]
		var c := idx[t * 3 + 2]
		if smooth[a] == 0 and smooth[b] == 0 and smooth[c] == 0:
			continue
		# frente horária: a normal de fora é (c - a) x (b - a)
		var fnn := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		acc[a] += fnn
		acc[b] += fnn
		acc[c] += fnn
	for i in verts.size():
		if smooth[i] == 1 and acc[i].length_squared() > 1e-16:
			norms[i] = acc[i].normalized()


func _no_layers() -> void:
	for k in 4:
		lay_top.append(0.0)
		lay_bot.append(-1.0 if k == 3 else 0.0)


## Põe as camadas num vértice já criado. `code` = material de cima + 16 x material de baixo
## (+ 256 se a de baixo fica por cima, como camisa para dentro da calça).
func set_layers(i: int, code: int, top: Color, bot: Color) -> void:
	uvs[i] = Vector2(M_LAYERED, code)
	lay_top[i * 4] = top.r
	lay_top[i * 4 + 1] = top.g
	lay_top[i * 4 + 2] = top.b
	lay_top[i * 4 + 3] = top.a
	lay_bot[i * 4] = bot.r
	lay_bot[i * 4 + 1] = bot.g
	lay_bot[i * 4 + 2] = bot.b
	lay_bot[i * 4 + 3] = bot.a


func to_arrays() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = lay_top
	arrays[Mesh.ARRAY_CUSTOM1] = lay_bot
	tex.resize(verts.size() * 4)
	arrays[Mesh.ARRAY_CUSTOM2] = tex
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
