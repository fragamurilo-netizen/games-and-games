class_name Relevo
extends Node3D
## Terra de verdade em volta do pico, em escala 1:1, a partir do modelo de elevação aberto.

const N := 512
var perto := PackedFloat32Array()
var longe := PackedFloat32Array()
var mar: Mar
var pico := {}
var mat: ShaderMaterial
var tem := false
var estrada_r := 0.0                      # metros da linha da praia até o meio da estrada; 0 = sem estrada
var alt_tex: ImageTexture                 # altura da malha de perto (a grama nasce exatamente nela)
var verde_tex: ImageTexture               # r: grama, g: estrada, b: terreiro
var area := Vector4.ZERO                  # x0, z0, 1/largura, 1/fundura
var _sulco := FastNoiseLite.new()
var _perto_y := PackedFloat32Array()
var _verde := PackedByteArray()
var _verde_n := Vector2i.ZERO
var _cel := Vector3.ZERO                  # colunas, linhas, passo

const ESTRADA_X := 205.0


func carregar(p: Dictionary, m: Mar) -> void:
	pico = p
	mar = m
	var f := "res://assets/relevo/%s.bin" % p.get("relevo", p["id"])
	if not FileAccess.file_exists(f):
		return
	var b := FileAccess.get_file_as_bytes(f).decompress_dynamic(N * N * 4 + 1024, FileAccess.COMPRESSION_DEFLATE)
	perto.resize(N * N); longe.resize(N * N)
	for i in N * N:
		perto[i] = b.decode_s16(i * 2) * 0.1
		longe[i] = b.decode_s16((N * N + i) * 2) * 0.1
	tem = true
	_sulco.seed = 11
	_sulco.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_sulco.frequency = 0.0085
	_sulco.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_sulco.fractal_octaves = 4
	_sulco.fractal_gain = 0.48
	var c: Dictionary = p.get("cenario", {})
	if int(c.get("casas", 12)) > 0 and not bool(c.get("sem_praia", false)):
		estrada_r = maxf(float(c.get("recuo", 34.0)) + 27.0, 64.0)


## Distância até o meio da estrada menor que d?
func na_estrada(x: float, z: float, d: float) -> bool:
	return estrada_r > 0.0 and absf(x) < ESTRADA_X + 6.0 and absf(z - mar.praia_z(x) - estrada_r) < d


static func _bi(a: PackedFloat32Array, u: float, v: float) -> float:
	u = clampf(u, 0.0, N - 1.001); v = clampf(v, 0.0, N - 1.001)
	var i := int(u); var j := int(v)
	var fu := u - i; var fv := v - j
	var k := j * N + i
	return lerpf(lerpf(a[k], a[k + 1], fu), lerpf(a[k + N], a[k + N + 1], fu), fv)


func bruto(x: float, z: float) -> float:
	if absf(x) < 2030.0 and z > -1000.0 and z < 3050.0:
		return _bi(perto, x / 8.0 + 256.0, (z + 1024.0) / 8.0)
	return _bi(longe, x / 80.0 + 256.0, (z + 20480.0) / 80.0)


## Altura da terra já casada com a praia do jogo.
func altura(x: float, z: float) -> float:
	var r := z - mar.praia_z(x)
	var decl := float(pico.get("areia_declive", 0.085))
	var topo := float(pico.get("areia_topo", 3.2))
	var pr := topo * (1.0 - exp(-maxf(r, 0.0) * decl / topo)) if r >= 0.0 else maxf(r * 0.12, -6.0)
	var h := bruto(x, z)
	# o modelo de elevação é liso: grotas e espigões entram conforme o morro sobe
	if h > 5.0 and r > 90.0:
		var am := smoothstep(5.0, 45.0, h) * smoothstep(90.0, 190.0, r)
		h += (_sulco.get_noise_2d(x, z) * 0.5 + 0.02) * (5.0 + minf(h, 160.0) * 0.085) * am
	if mar.aberto:
		return h if h > 1.0 and Vector2(x, z).length() > 900.0 else -8.0
	if h < 0.8:
		h = lerpf(-6.0, h, smoothstep(-2.0, 0.8, h))
	var dentro := float(pico.get("praia_funda", 60.0))
	var w := smoothstep(dentro, dentro + float(pico.get("praia_sobe", 90.0)), r)
	w = maxf(w, smoothstep(230.0, 380.0, absf(x)))
	# perto da areia a terra nunca afunda abaixo da berma
	var alvo := maxf(h, topo * 0.9) if r > 0.0 and absf(x) < 230.0 else h
	return lerpf(pr, alvo, w)


## Altura da malha que se vê (com o corte da estrada), lida nos mesmos triângulos.
func pisa(x: float, z: float) -> float:
	var u := (x - area.x) / _cel.z; var w := (z - area.y) / _cel.z
	if _perto_y.is_empty() or u < 0.0 or w < 0.0 or u >= _cel.x - 1.001 or w >= _cel.y - 1.001:
		return altura(x, z)
	var i := int(u); var j := int(w); var fu := u - i; var fw := w - j
	var nx := int(_cel.x); var k := j * nx + i
	var a := _perto_y[k]; var b := _perto_y[k + 1]; var c := _perto_y[k + nx]; var d := _perto_y[k + nx + 1]
	return a + (b - a) * fu + (c - a) * fw if fu + fw < 1.0 else d + (c - d) * (1.0 - fu) + (b - d) * (1.0 - fw)


## O chão que se vê e se pisa: a malha da terra ou a da praia, a que estiver por cima.
func solo(x: float, z: float) -> float:
	var y := pisa(x, z)
	var s := z - mar.praia_z(x)
	if s > 0.0 and s < 66.0 and absf(x) < 300.0:
		y = maxf(y, mar._areia(x, s) - 2.0 * smoothstep(48.0, 66.0, s))
	return y


## Mapa do que cresce onde: grama (r), estrada (g) e terreiro batido (b). Depois do cenário pronto.
func plantar(livres: Array) -> void:
	if not tem or area.z == 0.0:
		return
	const P := 2.0
	var w := int(1.0 / area.z / P); var hh := int(1.0 / area.w / P)
	var b := PackedByteArray(); b.resize(w * hh * 4)
	var ru := FastNoiseLite.new(); ru.seed = 9; ru.frequency = 0.03; ru.fractal_octaves = 2
	var c: Dictionary = pico.get("cenario", {})
	var ini := float(c.get("recuo", 34.0)) + 9.0
	for i in w:
		var x := area.x + (i + 0.5) * P
		var pz := mar.praia_z(x)
		for j in hh:
			var r := area.y + (j + 0.5) * P - pz
			if r < 18.0:
				continue
			var n := ru.get_noise_2d(x, r)
			var g := smoothstep(ini - 9.0, ini + 9.0, r + n * 22.0)
			if r > 90.0:
				g *= smoothstep(-0.75, -0.15, n)
			var e := 0.0
			if estrada_r > 0.0 and absf(x) < ESTRADA_X + 14.0:
				e = clampf(1.0 - absf(r - estrada_r) / 8.0, 0.0, 1.0) * smoothstep(ESTRADA_X + 14.0, ESTRADA_X, absf(x))
			var k := (j * w + i) * 4
			b[k] = int(g * 255.0); b[k + 1] = int(e * 255.0); b[k + 3] = 255
	for l: Array in livres:
		for j in range(int((l[1] - l[3] - area.y) / P), int((l[1] + l[3] - area.y) / P) + 1):
			for i in range(int((l[0] - l[2] - area.x) / P), int((l[0] + l[2] - area.x) / P) + 1):
				if i >= 0 and j >= 0 and i < w and j < hh:
					# batido no meio, com a grama voltando nos últimos metros
					var dx := float(l[2]) - absf(area.x + (i + 0.5) * P - float(l[0])); var dz := float(l[3]) - absf(area.y + (j + 0.5) * P - float(l[1]))
					var k := (j * w + i) * 4 + 2
					b[k] = maxi(b[k], int(255.0 * smoothstep(-0.5, 3.5, minf(dx, dz))))
	_verde = b; _verde_n = Vector2i(w, hh)
	verde_tex = ImageTexture.create_from_image(Image.create_from_data(w, hh, false, Image.FORMAT_RGBA8, b))


## Canto e passo da malha de perto, para quem lê alt_tex no sombreador.
func grade() -> Vector3:
	return Vector3(area.x, area.y, _cel.z)


## Nasce alguma grama a até `d` metros daqui? (os ladrilhos da grama perguntam)
func verde_perto(x: float, z: float, d: float) -> bool:
	const P := 2.0
	for j in range(maxi(int((z - d - area.y) / P), 0), mini(int((z + d - area.y) / P), _verde_n.y - 1) + 1):
		for i in range(maxi(int((x - d - area.x) / P), 0), mini(int((x + d - area.x) / P), _verde_n.x - 1) + 1):
			if _verde[(j * _verde_n.x + i) * 4] > 20:
				return true
	return false


func montar() -> void:
	if not tem:
		return
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/terra.gdshader")
	mat.set_shader_parameter("areia", Texturas.de("res://assets/texturas/sand_03_diff_2k.jpg"))
	mat.set_shader_parameter("rocha", Texturas.de("res://assets/texturas/dirty_concrete_diff_2k.jpg"))
	mat.set_shader_parameter("rocha_n", Texturas.de("res://assets/texturas/dirty_concrete_nor_gl_2k.jpg", true))
	mat.set_shader_parameter("chao_t", Texturas.de("res://assets/texturas/gravel_road_diff_1k.jpg"))
	mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
	mat.set_shader_parameter("areia_tinta", Mar._v3(pico.get("areia_tinta", [1.4, 1.3, 1.15])))
	mat.set_shader_parameter("praia_alt", float(pico.get("areia_topo", 3.2)) + 0.6)
	var t: Dictionary = pico.get("terra", {})
	for k: String in ["mata", "capim", "pedra"]:
		if t.has(k):
			mat.set_shader_parameter(k, Mar._v3(t[k]))
	mat.set_shader_parameter("rocha_em", float(t.get("rocha", 0.20)))
	mat.set_shader_parameter("verde", float(t.get("verde", 0.8)))
	_grade(-420.0, 420.0, -30.0, 610.0, 4.0, [])
	_grade(-2040.0, 2040.0, -1016.0, 3040.0, 20.0, [-400.0, 400.0, -10.0, 590.0])
	_grade(-20400.0, 20400.0, -20400.0, 20400.0, 170.0, [-1900.0, 1900.0, -900.0, 2900.0])


func _grade(xa: float, xb: float, za: float, zb: float, p: float, furo: Array) -> void:
	var nx := int((xb - xa) / p) + 1
	var nz := int((zb - za) / p) + 1
	var v := PackedVector3Array(); v.resize(nx * nz)
	var no := PackedVector3Array(); no.resize(nx * nz)
	var idx := PackedInt32Array()
	for j in nz:
		var z := za + j * p
		for i in nx:
			var x := xa + i * p
			var y := altura(x, z)
			if estrada_r > 0.0 and furo.is_empty() and absf(x) < ESTRADA_X + 12.0:
				# a estrada corta o terreno em nível, com barranco suave dos lados
				var de := absf(z - mar.praia_z(x) - estrada_r)
				if de < 11.0:
					y = lerpf(altura(x, mar.praia_z(x) + estrada_r), y, smoothstep(3.6, 11.0, de))
			if p < 6.0 and y < 0.5 and z < 12.0:
				y -= 1.5           # a praia fina de verdade é outra malha
			if furo.is_empty() and z - mar.praia_z(x) < 58.0 and absf(x) < 300.0:
				y -= lerpf(1.2, 0.0, smoothstep(40.0, 58.0, z - mar.praia_z(x)))
			v[j * nx + i] = Vector3(x, y, z)
	if furo.is_empty():
		var hs := PackedFloat32Array(); hs.resize(nx * nz)
		for k in v.size():
			hs[k] = v[k].y
		_perto_y = hs
		_cel = Vector3(nx, nz, p)
		area = Vector4(xa, za, 1.0 / (xb - xa), 1.0 / (zb - za))
		alt_tex = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, hs.to_byte_array()))
	for j in nz:
		for i in nx:
			var a := v[j * nx + maxi(i - 1, 0)]; var b := v[j * nx + mini(i + 1, nx - 1)]
			var c := v[maxi(j - 1, 0) * nx + i]; var e := v[mini(j + 1, nz - 1) * nx + i]
			no[j * nx + i] = (e - c).cross(b - a).normalized()
	for j in nz - 1:
		for i in nx - 1:
			var q := j * nx + i
			if v[q].y < -3.0 and v[q + 1].y < -3.0 and v[q + nx].y < -3.0 and v[q + nx + 1].y < -3.0:
				continue
			if not furo.is_empty():
				var x := v[q].x; var z := v[q].z
				if x > furo[0] and x + p < furo[1] and z > furo[2] and z + p < furo[3]:
					continue
			idx.append_array([q, q + 1, q + nx, q + 1, q + nx + 1, q + nx])
	# a grade grossa fica um pouco abaixo da fina na emenda
	if not furo.is_empty():
		for k in v.size():
			var x := v[k].x; var z := v[k].z
			if x > furo[0] - p * 2.0 and x < furo[1] + p * 2.0 and z > furo[2] - p * 2.0 and z < furo[3] + p * 2.0:
				v[k].y -= p * 0.10
	if idx.is_empty():
		return
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = no; ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat
	if p > 50.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
