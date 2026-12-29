class_name Build
extends RefCounted
## Montador de malhas com cor no vértice (equipamentos, barreiras, traves, barcos, móveis...).
## Uso: var b := Build.new(); b.color("#8b93ad", 0.4).mat("metal_escovado"); b.box(...); b.tube(...); var no := b.node()
##
## Material: cada vértice leva uma classe (MATS), que o prop.gdshader pinta com relevo, aspereza e cor em escala
## fina (mapas triplanares de assets/texturas/mat_*.png), desgaste nas quinas e sujeira perto do chão.
## `color()` escolhe uma classe pelo palpite (cor e aspereza); `mat("nome")` marca a certa e vale até o próximo
## `color()`. Vidro e acrílico vão para uma superfície transparente à parte (vidro.gdshader).
## Geometria: caixas saem com chanfro pequeno de normal suave (`sharp = true` ou ch = 0 para canto vivo), tubos
## dobram em curva ou em meia-esquadria, e cilindros, tornos e esferas ganham segmentos conforme o raio e a
## qualidade (Stage.quality).

## Classes de material (o número vai em UV.y; a tabela de parâmetros está no prop.gdshader, na mesma ordem).
const MATS := {
	"auto": 0, "pintura": 1, "metal_pintado": 2, "metal_escovado": 3, "cromado": 4, "plastico": 5, "borracha": 6,
	"madeira": 7, "vinil": 8, "couro": 9, "tecido": 10, "lona": 11, "concreto": 12, "vidro": 13, "acrilico": 14,
	"led": 15, "polido": 16, "carpete": 17, "espuma": 18, "galvanizado": 19, "ferro": 20, "tela": 21,
}
const MAT_TEX := ["pintura", "escovado", "plastico", "borracha", "madeira", "vinil", "tecido", "concreto", "desgaste", "carpete", "espuma", "galvanizado"]

var st := SurfaceTool.new()
var st_t: SurfaceTool               # vidro e acrílico
var verde: SurfaceTool              # cartões de folhagem (Jardim)
var col := Color(1, 1, 1, 0.7)     # a = aspereza
var glow := 0.0
var occ := 0.0                      # oclusão pintada nos próximos vértices (0 nenhuma, 1 canto fechado)
var sharp := false                  # true: caixas de canto vivo
var xf := Transform3D.IDENTITY
var _n := 0
var _nt := 0
var _m := 1                         # classe de material em uso
var _ax := 0                        # direção do veio (0 qualquer, 1 x, 2 y, 3 z da malha)
var _e := 0.0                       # 1 nos vértices de quina (desgaste)
# Para a sombra de estruturas grandes: cada caixa e cada trecho de tubo guarda só a caixa que o envolve, e os vértices
# dessas peças (e das miudezas) ficam de fora da malha de sombra. O resto entra como está.
var _blocos: Array[Transform3D] = []
var _fora := PackedInt32Array()     # pares [do vértice, até o vértice)
const SOMBRA_SIMPLES := 18000       # vértices a partir dos quais a peça ganha malha de sombra própria
const SOMBRA_FINA := 0.05           # peça mais fina que isto não faz sombra que se veja a dezenas de metros

static var fora := 0.0              # 1 em cena ao ar livre (Stage.sky)
static var _mat: ShaderMaterial
static var _glass: ShaderMaterial
static var _tex: Dictionary = {}
static var _mats: Texture2DArray


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Textura de relevo com níveis para longe (assets/texturas, feitas por tools/content/gerar_texturas.py).
static func prepare_floor(event_id: String) -> void:
	# Executado uma vez na transição entre arenas. Não manter os dois
	# mapas de 1K e suas cadeias de mip em VRAM entre modalidades.
	var next := ""
	if Gfx.at(Gfx.ALTA):
		if event_id.begins_with("skate_") or event_id.begins_with("bmx_free"):
			next = "foto_concreto"
		elif event_id.begins_with("basq_") or event_id.begins_with("volei_"):
			next = "foto_taco"
	for name: String in ["foto_taco", "foto_concreto"]:
		if name != next:
			_tex.erase(name)
	if next != "":
		relief(next)


static func relief(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = ImageTexture.create_from_image(_img(n))
	return _tex[n]


static func _img(n: String) -> Image:
	var img := (load("res://assets/texturas/%s.%s" % [n, "webp" if n.begins_with("cor_") else "png"]) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if n.begins_with("cor_") and not Gfx.at(Gfx.ULTRA):
		img.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)      # 2K só no Ultra e no Cinematográfico
	# os níveis mais baixos poupam memória de vídeo com a metade do lado
	if Gfx.level < Gfx.ALTA and img.get_width() >= 1024 and not n.begins_with("foto_"):
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return img


## Mapas dos materiais numa textura em camadas (R, G normal; B aspereza; A cor e cavidade).
static func mats() -> Texture2DArray:
	if _mats == null:
		var imgs: Array[Image] = []
		for n: String in MAT_TEX:
			imgs.append(_img("mat_" + n))
		_mats = Texture2DArray.new()
		_mats.create_from_images(imgs)
	return _mats


static func material(tint := Color.WHITE) -> ShaderMaterial:
	if tint == Color.WHITE and _mat != null:
		_mat.set_shader_parameter("q", Stage.quality)
		_mat.set_shader_parameter("fora", fora)
		return _mat
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/prop.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("mats", mats())
	m.set_shader_parameter("q", Stage.quality)
	m.set_shader_parameter("fora", fora)
	if tint == Color.WHITE:
		_mat = m
	return m


## Material das superfícies de vidro e acrílico (transparente, com reflexo e borda polida).
static func glass() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = load("res://assets/shaders/vidro.gdshader")
	return _glass


## Palpite de classe para quem não marcou: pela cor e pela aspereza pedida.
static func guess(k: Color, rough: float) -> int:
	var mx := maxf(k.r, maxf(k.g, k.b))
	var mn := minf(k.r, minf(k.g, k.b))
	var sat := (mx - mn) / maxf(mx, 0.001)
	if rough <= 0.22:
		if mx > 0.7 and k.b >= k.r + 0.08 and sat < 0.5:
			return 14                                   # azul claro polido: acrílico, garrafa
		return 16
	# castanho (r > g > b, saturação média): madeira; quase preto e fosco: borracha
	if rough >= 0.45 and rough <= 0.86 and k.r - k.g > 0.07 and k.g - k.b > 0.09 and sat > 0.3 and sat < 0.7 and mx > 0.3 and mx < 0.88:
		return 7
	if rough >= 0.6 and mx < 0.16:
		return 6
	if rough <= 0.5:
		if sat < 0.26 and mx > 0.38 and mx < 0.9:
			return 3 if rough <= 0.42 else 19           # cinza: aço escovado ou galvanizado
		if mx >= 0.9 and sat < 0.12:
			return 2                                    # branco meio brilhante: metal pintado
		return 5
	if rough <= 0.66:
		return 5
	if rough < 0.82:
		return 1
	if sat < 0.14 and mx > 0.36 and mx < 0.86:
		return 12
	return 10


func color(c: Variant, rough := 0.7) -> Build:
	var k: Color = c if c is Color else Color.html(str(c))
	col = Color(k.r, k.g, k.b, rough)
	_m = guess(k, rough)
	return self


## Marca a classe de material da cor em uso (vale até o próximo color()).
func mat(nome: String) -> Build:
	_m = int(MATS.get(nome, 1))
	if _m == 0:
		_m = guess(col, col.a)
	return self


func at(t: Transform3D) -> Build:
	xf = t
	return self


func _v(p: Vector3, n: Vector3) -> void:
	var s := st
	if _m == 13 or _m == 14:
		if st_t == null:
			st_t = SurfaceTool.new()
			st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		s = st_t
		_nt += 1
	else:
		_n += 1
	s.set_color(col)
	s.set_uv(Vector2(glow, _m + _ax * 0.25))
	s.set_uv2(Vector2(_e, occ))
	s.set_normal((xf.basis * n).normalized())
	s.add_vertex(xf * p)


## Direção do veio (madeira, metal escovado) pela direção d, no espaço da peça.
func _grain(d: Vector3) -> void:
	var w := xf.basis * d
	var a := w.abs()
	_ax = 1 if a.x >= a.y and a.x >= a.z else (2 if a.y >= a.z else 3)


func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	_v(a, n)
	_v(b, n)
	_v(c, n)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(a, b, c)
	tri(a, c, d)


## Triângulo com normal por vértice; acerta o sentido pela média das normais.
func _trin(p0: Vector3, n0: Vector3, p1: Vector3, n1: Vector3, p2: Vector3, n2: Vector3) -> void:
	if (p2 - p0).cross(p1 - p0).dot(n0 + n1 + n2) < 0.0:
		_v(p0, n0)
		_v(p2, n2)
		_v(p1, n1)
	else:
		_v(p0, n0)
		_v(p1, n1)
		_v(p2, n2)


static func _q() -> int:
	return Stage.quality


## Segmentos em volta de uma peça redonda de raio r: no mínimo o pedido, mais conforme o tamanho e a qualidade.
static func segs_for(r: float, asked := 0) -> int:
	var q := _q()
	if q <= 0:
		return maxi(asked, 5)
	var a := 6
	if r >= 0.4:
		a = 36
	elif r >= 0.15:
		a = 28
	elif r >= 0.06:
		a = 20
	elif r >= 0.03:
		a = 14
	elif r >= 0.015:
		a = 10
	elif r >= 0.006:
		a = 8
	if q == 1:
		a = maxi(6, a * 3 / 4)
	return maxi(asked, a)


## Caixa com centro c e tamanho s; giro opcional. ch = chanfro (negativo: automático pelo tamanho; 0: canto vivo).
func box(c: Vector3, s: Vector3, r := Basis.IDENTITY, ch := -1.0) -> Build:
	var h := s * 0.5
	var mn := minf(s.x, minf(s.y, s.z))
	if ch < 0.0:
		ch = 0.0 if (sharp or _q() <= 0 or mn < 0.016) else minf(0.011, mn * 0.14)
		if (_m == 13 or _m == 14) and not sharp:
			ch = minf(0.006, mn * 0.3)          # vidro: sempre com a borda lapidada
	ch = minf(ch, mn * 0.45)
	var la := 0 if (s.x >= s.y and s.x >= s.z) else (1 if s.y >= s.z else 2)
	var ld := Vector3.ZERO
	ld[la] = 1.0
	_grain(r * ld)
	var de := _n
	_bloco(Transform3D(r * Basis.from_scale(s), c), s.x + s.y + s.z - minf(s.x, minf(s.y, s.z)) - s[la])
	var hi := Vector3(h.x - ch, h.y - ch, h.z - ch)
	for ax in 3:
		for sg: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var w := n.cross(u)
			var o := n * h[ax]
			var hu := u * hi[(ax + 1) % 3]
			var hw := w * hi[(ax + 2) % 3]
			var p := [o - hu - hw, o + hu - hw, o + hu + hw, o - hu + hw]
			var idx := [0, 2, 1, 0, 3, 2]
			for i: int in idx:
				_v(c + r * p[i], r * n)
	if ch > 0.0:
		_e = 1.0
		# 12 arestas: tira entre as bordas recuadas das duas faces vizinhas, com a normal de cada face
		for e in 3:
			var a1 := (e + 1) % 3
			var a2 := (e + 2) % 3
			for s1: float in [1.0, -1.0]:
				for s2: float in [1.0, -1.0]:
					var n1 := Vector3.ZERO
					n1[a1] = s1
					var n2 := Vector3.ZERO
					n2[a2] = s2
					var pa := Vector3.ZERO
					pa[a1] = s1 * h[a1]
					pa[a2] = s2 * hi[a2]
					var pb := Vector3.ZERO
					pb[a1] = s1 * hi[a1]
					pb[a2] = s2 * h[a2]
					var le := Vector3.ZERO
					le[e] = hi[e]
					_trin(c + r * (pa - le), r * n1, c + r * (pa + le), r * n1, c + r * (pb + le), r * n2)
					_trin(c + r * (pa - le), r * n1, c + r * (pb + le), r * n2, c + r * (pb - le), r * n2)
		# 8 cantos
		for sx: float in [1.0, -1.0]:
			for sy: float in [1.0, -1.0]:
				for sz: float in [1.0, -1.0]:
					var sgn := Vector3(sx, sy, sz)
					_trin(c + r * (sgn * Vector3(h.x, hi.y, hi.z)), r * Vector3(sx, 0, 0), c + r * (sgn * Vector3(hi.x, h.y, hi.z)), r * Vector3(0, sy, 0),
						c + r * (sgn * Vector3(hi.x, hi.y, h.z)), r * Vector3(0, 0, sz))
		_e = 0.0
	_tira(de)
	_ax = 0
	return self


## Caixa de cantos redondos de verdade (almofada, colchão, carcaça de aparelho): rad = raio, n = segmentos por quarto.
func rbox(c: Vector3, s: Vector3, rad: float, r := Basis.IDENTITY, n := 2) -> Build:
	var h := s * 0.5
	rad = minf(rad, minf(h.x, minf(h.y, h.z)) * 0.98)
	if _q() <= 0:
		n = 1
	var la := 0 if (s.x >= s.y and s.x >= s.z) else (1 if s.y >= s.z else 2)
	var ld := Vector3.ZERO
	ld[la] = 1.0
	_grain(r * ld)
	var de := _n
	_bloco(Transform3D(r * Basis.from_scale(s), c), s.x + s.y + s.z - minf(s.x, minf(s.y, s.z)) - s[la])
	var inner := h - Vector3(rad, rad, rad)
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		var cu: Array = []
		var cw: Array = []
		for k: Array in [[cu, a1], [cw, a2]]:
			var hh: float = h[k[1]]
			for i in n + 1:
				(k[0] as Array).append(-(hh - rad) - rad * tan(PI * 0.25 * (n - i) / n))
			for i in n + 1:
				(k[0] as Array).append((hh - rad) + rad * tan(PI * 0.25 * i / n))
		for sg: float in [1.0, -1.0]:
			var grid: Array = []
			for u: float in cu:
				var row: Array = []
				for w: float in cw:
					var p := Vector3.ZERO
					p[ax] = sg * h[ax]
					p[a1] = u
					p[a2] = w
					var q := p.clamp(-inner, inner)
					var nn := (p - q).normalized()
					row.append([q + nn * rad, nn])
				grid.append(row)
			for i in cu.size() - 1:
				for j in cw.size() - 1:
					var A: Array = grid[i][j]
					var B: Array = grid[i + 1][j]
					var C: Array = grid[i + 1][j + 1]
					var D: Array = grid[i][j + 1]
					_e = 0.0 if (i == n and j == n) else 0.6
					_trin(c + r * (A[0] as Vector3), r * (A[1] as Vector3), c + r * (B[0] as Vector3), r * (B[1] as Vector3), c + r * (C[0] as Vector3), r * (C[1] as Vector3))
					_trin(c + r * (A[0] as Vector3), r * (A[1] as Vector3), c + r * (C[0] as Vector3), r * (C[1] as Vector3), c + r * (D[0] as Vector3), r * (D[1] as Vector3))
	_e = 0.0
	_tira(de)
	_ax = 0
	return self


## Tubo por uma lista de pontos (raio r ou lista de raios), com tampas chanfradas. Nas dobras fortes, tubo fino
## curva (cano dobrado) e tubo grosso fecha em meia-esquadria. bend: 0 automático, < 0 nunca curva, > 0 raio da curva.
func tube(pts: Array, r: Variant, segs := 8, closed := false, bend := 0.0) -> Build:
	var P: Array = []
	var Rr: Array = []
	var m := pts.size()
	var de := _n
	for i in m:
		P.append(pts[i] as Vector3)
		Rr.append(float(r[i]) if r is Array else float(r))
	for i in (m if closed else m - 1):
		var a: Vector3 = P[i]
		var b: Vector3 = P[(i + 1) % m]
		var g := float(Rr[i]) + float(Rr[(i + 1) % m])
		if g >= SOMBRA_FINA and a.distance_squared_to(b) > 0.0001:
			var z := (b - a).normalized()
			var lado := z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).normalized()
			_bloco(Transform3D(Basis(lado * g * 0.9, z.cross(lado) * g * 0.9, b - a), (a + b) * 0.5), g)
	var rmax := 0.0
	for x: float in Rr:
		rmax = maxf(rmax, x)
	# curva nas dobras
	if m >= 3 and bend >= 0.0 and _q() > 0 and (bend > 0.0 or rmax <= 0.036):
		var P2: Array = []
		var R2: Array = []
		for i in m:
			var has_prev := closed or i > 0
			var has_next := closed or i < m - 1
			if not (has_prev and has_next):
				P2.append(P[i])
				R2.append(Rr[i])
				continue
			var a: Vector3 = P[(i - 1 + m) % m]
			var p: Vector3 = P[i]
			var b: Vector3 = P[(i + 1) % m]
			var d1 := (p - a).normalized()
			var d2 := (b - p).normalized()
			var ang := acos(clampf(d1.dot(d2), -1.0, 1.0))
			if ang < 0.42 or ang > 2.7:
				P2.append(p)
				R2.append(Rr[i])
				continue
			var br := bend if bend > 0.0 else maxf(float(Rr[i]) * 2.2, 0.025)
			var t := minf(br * tan(ang * 0.5), 0.45 * minf(a.distance_to(p), b.distance_to(p)))
			var k := clampi(int(ceilf(ang / 0.32)), 2, 6)
			var p0 := p - d1 * t
			var p1 := p + d2 * t
			for j in k + 1:
				var u := j / float(k)
				P2.append(p0.lerp(p, u).lerp(p.lerp(p1, u), u))
				R2.append(Rr[i])
		P = P2
		Rr = R2
	var n := P.size()
	segs = segs_for(rmax, segs)
	_grain((P[n - 1] as Vector3) - (P[0] as Vector3) if not closed else Vector3.RIGHT)
	var rings: Array = []
	var up := Vector3.UP
	var cap := 0.0 if (closed or _q() <= 0 or rmax < 0.018) else minf(0.005, rmax * 0.16)
	for i in n:
		var a: Vector3 = P[maxi(i - 1, 0)] if not closed else P[(i - 1 + n) % n]
		var b: Vector3 = P[mini(i + 1, n - 1)] if not closed else P[(i + 1) % n]
		var d := (b - a).normalized()
		if absf(d.dot(up)) > 0.95:
			up = Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.FORWARD
		var x := up.cross(d).normalized()
		var y := d.cross(x)
		up = y
		var rad: float = Rr[i]
		# meia-esquadria: estica o anel na direção de dentro da dobra
		var mv := Vector3.ZERO
		var mk := 0.0
		if (closed or (i > 0 and i < n - 1)):
			var d1 := ((P[i] as Vector3) - a).normalized()
			var d2 := (b - (P[i] as Vector3)).normalized()
			var cs := clampf(d1.dot(d2), -1.0, 1.0)
			if cs < 0.985:
				mv = (d2 - d1).normalized()
				mk = minf(1.0 / maxf(sqrt((1.0 + cs) * 0.5), 0.3) - 1.0, 1.6)
		var ends := 0 if closed else (-1 if i == 0 else (1 if i == n - 1 else 0))
		var subs: Array = [[0.0, rad, 0.0]]           # [deslocamento no eixo, raio, normal no eixo]
		if ends != 0 and cap > 0.0 and n >= 2:
			subs = [[0.0, rad - cap, 0.7 * ends], [-cap * ends, rad, 0.0]] if ends < 0 else [[-cap * ends, rad, 0.0], [0.0, rad - cap, 0.7 * ends]]
		for sb: Array in subs:
			var ring: Array = []
			for k in segs:
				var t := TAU * k / segs
				var nn := x * cos(t) + y * sin(t)
				var off := nn
				if mk > 0.0:
					off += mv * nn.dot(mv) * mk
				ring.append([(P[i] as Vector3) + d * float(sb[0]) + off * float(sb[1]), (nn + d * float(sb[2])).normalized()])
			rings.append(ring)
	var nr := rings.size()
	var last := nr if closed else nr - 1
	for i in last:
		var A: Array = rings[i]
		var B: Array = rings[(i + 1) % nr]
		_e = 1.0 if (cap > 0.0 and (i == 0 or i == nr - 2)) else 0.0
		for k in segs:
			var k2 := (k + 1) % segs
			for q: Array in [A[k], A[k2], B[k2], A[k], B[k2], B[k]]:
				_v(q[0], q[1])
	_e = 0.0
	if not closed:
		for e: Array in [[0, -1.0, 0], [nr - 1, 1.0, n - 1]]:
			var ring2: Array = rings[e[0]]
			var c: Vector3 = P[e[2]]
			for k in segs:
				var p: Vector3 = ring2[k][0]
				var p2: Vector3 = ring2[(k + 1) % segs][0]
				if e[1] > 0.0:
					tri(c, p2, p)
				else:
					tri(c, p, p2)
	_tira(de)
	_ax = 0
	return self


## Caixa que faz a sombra da peça; `g` é a segunda menor medida. Vidro deixa a luz passar.
func _bloco(t: Transform3D, g: float) -> void:
	if g >= SOMBRA_FINA and _m != 13 and _m != 14:
		_blocos.append(xf * t)


## Os vértices de `de` até aqui não entram na malha de sombra.
func _tira(de: int) -> void:
	if _n > de:
		_fora.append(de)
		_fora.append(_n)


func cyl(a: Vector3, b: Vector3, r: float, segs := 14) -> Build:
	return tube([a, b], r, segs)


## Sólido de revolução em volta de Y: perfil [[raio, y], ...] de baixo para cima.
func lathe(c: Vector3, prof: Array, segs := 20, scl := Vector3.ONE) -> Build:
	# normal de cada trecho do perfil; nos pontos em que o perfil dobra pouco, a normal é a média dos dois
	# trechos (superfície lisa, sem faixas); nas quinas de verdade, cada trecho fica com a sua
	# o perfil aceita [raio, y] ou Vector2(raio, y)
	var pf: Array = []
	for e: Variant in prof:
		if e is Vector2:
			pf.append([(e as Vector2).x, (e as Vector2).y])
		else:
			pf.append(e)
	prof = pf
	var m := prof.size()
	var rmx := 0.0
	for pr: Array in prof:
		rmx = maxf(rmx, float(pr[0]) * maxf(scl.x, scl.z))
	segs = segs_for(rmx, segs)
	var de := _n
	var sn: Array = []
	for i in m - 1:
		sn.append(Vector2(float(prof[i + 1][1]) - float(prof[i][1]), float(prof[i][0]) - float(prof[i + 1][0])).normalized())
	for i in m - 1:
		var r0 := float(prof[i][0])
		var y0 := float(prof[i][1])
		var r1 := float(prof[i + 1][0])
		var y1 := float(prof[i + 1][1])
		var na: Vector2 = sn[i]
		var nb: Vector2 = sn[i]
		if i > 0 and (sn[i - 1] as Vector2).dot(sn[i]) > 0.6:
			na = ((sn[i - 1] as Vector2) + (sn[i] as Vector2)).normalized()
		if i < m - 2 and (sn[i + 1] as Vector2).dot(sn[i]) > 0.6:
			nb = ((sn[i + 1] as Vector2) + (sn[i] as Vector2)).normalized()
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var p := [d0 * r0 + Vector3.UP * y0, d1 * r0 + Vector3.UP * y0, d1 * r1 + Vector3.UP * y1, d0 * r1 + Vector3.UP * y1]
			var nr := [d0 * na.x + Vector3.UP * na.y, d1 * na.x + Vector3.UP * na.y, d1 * nb.x + Vector3.UP * nb.y, d0 * nb.x + Vector3.UP * nb.y]
			for q: int in [0, 1, 2, 0, 2, 3]:
				_v(c + (p[q] as Vector3) * scl, (nr[q] as Vector3) / scl)
	if rmx < SOMBRA_FINA:
		_tira(de)
	return self


func ball(c: Vector3, r: float, segs := 14, scl := Vector3.ONE) -> Build:
	var prof: Array = []
	segs = segs_for(r * maxf(scl.x, maxf(scl.y, scl.z)), segs)
	var m := maxi(6, segs / 2)
	for i in m + 1:
		var t := -PI / 2 + PI * i / m
		prof.append([cos(t) * r, sin(t) * r])
	return lathe(c, prof, segs, scl)


## Anel deitado (raio R, espessura r) no plano com normal n.
func ring(c: Vector3, R: float, r: float, n := Vector3.UP, segs := 24, sides := 8) -> Build:
	var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized()
	var y := n.cross(x)
	segs = segs_for(R, segs)
	var pts: Array = []
	for i in segs:
		var t := TAU * i / segs
		pts.append(c + (x * cos(t) + y * sin(t)) * R)
	return tube(pts, r, sides, true, -1.0)


## Prisma: contorno (Vector2 no plano XY do xf) com espessura em Z.
func prism(poly: PackedVector2Array, z0: float, z1: float) -> Build:
	var idx := Geometry2D.triangulate_polygon(poly)
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
	var P := poly
	if area < 0.0:
		P = poly.duplicate()
		P.reverse()
		idx = Geometry2D.triangulate_polygon(P)
	for t in range(0, idx.size(), 3):
		var a := P[idx[t]]
		var b := P[idx[t + 1]]
		var c := P[idx[t + 2]]
		if (b - a).cross(c - a) < 0.0:
			var q := b
			b = c
			c = q
		tri(Vector3(a.x, a.y, z1), Vector3(c.x, c.y, z1), Vector3(b.x, b.y, z1))
		tri(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0))
	# lados: normal suave onde o contorno dobra pouco (peça curva), viva nas quinas
	var np := P.size()
	var en: Array = []
	for i in np:
		var e := P[(i + 1) % np] - P[i]
		en.append(Vector2(e.y, -e.x).normalized())
	for i in np:
		var a := P[i]
		var b := P[(i + 1) % np]
		var n0: Vector2 = en[i]
		var na := n0
		var nb := n0
		var pv: Vector2 = en[(i - 1 + np) % np]
		var nx: Vector2 = en[(i + 1) % np]
		if pv.dot(n0) > 0.78:
			na = (pv + n0).normalized()
		if nx.dot(n0) > 0.78:
			nb = (nx + n0).normalized()
		var A3 := Vector3(na.x, na.y, 0)
		var B3 := Vector3(nb.x, nb.y, 0)
		_trin(Vector3(a.x, a.y, z0), A3, Vector3(a.x, a.y, z1), A3, Vector3(b.x, b.y, z1), B3)
		_trin(Vector3(a.x, a.y, z0), A3, Vector3(b.x, b.y, z1), B3, Vector3(b.x, b.y, z0), B3)
	return self


# ------------------------------------------------------------------ perfis e miudezas para montar peças

## Tubo retangular (metalon) ou sarrafo de a até b, com seção w (de lado) por h (na direção de `up`).
func beam(a: Vector3, b: Vector3, w: float, h: float, up := Vector3.UP, ch := -1.0) -> Build:
	var d := b - a
	var L := d.length()
	if L < 0.0001:
		return self
	var z := d / L
	if absf(z.dot(up)) > 0.98:
		up = Vector3.RIGHT if absf(z.x) < 0.9 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	return box((a + b) * 0.5, Vector3(w, h, L), Basis(x, y, z), ch)


## Cantoneira (perfil em L) de a até b: abas w, espessura t; `up` é para onde aponta a aba em pé.
func angle(a: Vector3, b: Vector3, w := 0.04, t := 0.004, up := Vector3.UP) -> Build:
	var d := (b - a).normalized()
	var x := up.cross(d).normalized()
	beam(a + x * w * 0.5, b + x * w * 0.5, w, t, up, 0.0)
	return beam(a + up * w * 0.5, b + up * w * 0.5, t, w, up, 0.0)


## Chapa dobrada: perfil (linha em XY do xf) com espessura t, de z0 a z1. Dobras de normal suave.
func sheet(prof: PackedVector2Array, z0: float, z1: float, t := 0.004) -> Build:
	var out := PackedVector2Array()
	var n := prof.size()
	var back: Array = []
	for i in n:
		var a := prof[maxi(i - 1, 0)]
		var b := prof[mini(i + 1, n - 1)]
		var d := (b - a).normalized()
		var nn := Vector2(-d.y, d.x)
		out.append(prof[i] + nn * t * 0.5)
		back.append(prof[i] - nn * t * 0.5)
	back.reverse()
	for p: Vector2 in back:
		out.append(p)
	return prism(out, z0, z1)


## Parafuso sextavado com arruela, de cabeça para n. r = raio da cabeça.
func bolt(p: Vector3, n := Vector3.UP, r := 0.012) -> Build:
	var keep := col
	var km := _m
	n = n.normalized()
	var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized()
	var y := n.cross(x)
	var o := xf
	xf = xf * Transform3D(Basis(x, n, -y), p)
	_m = 19
	col = Color(0.62, 0.64, 0.68, 0.4)
	lathe(Vector3.ZERO, [[r * 1.5, 0.0], [r * 1.5, r * 0.14], [r * 1.35, r * 0.2]], 12)
	lathe(Vector3.ZERO, [[r, r * 0.2], [r, r * 0.72], [r * 0.8, r * 0.86], [0.0, r * 0.86]], 6)
	xf = o
	col = keep
	_m = km
	return self


## Rebite de cabeça redonda.
func rivet(p: Vector3, n := Vector3.UP, r := 0.006) -> Build:
	n = n.normalized()
	var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized()
	var y := n.cross(x)
	var o := xf
	xf = xf * Transform3D(Basis(x, n, -y), p)
	lathe(Vector3.ZERO, [[r, 0.0], [r * 0.92, r * 0.3], [r * 0.6, r * 0.55], [0.0, r * 0.66]], 8)
	xf = o
	return self


## Pé de borracha (ponteira) no fim de um tubo: p = ponto no chão, r = raio do tubo.
func foot(p: Vector3, r := 0.015, h := 0.03) -> Build:
	var keep := col
	var km := _m
	col = Color(0.07, 0.07, 0.08, 0.9)
	_m = 6
	lathe(p, [[r * 1.5, 0.0], [r * 1.55, h * 0.25], [r * 1.3, h * 0.8], [r * 1.15, h]], 10)
	col = keep
	_m = km
	return self


## Costura: pontos de linha ao longo do caminho, um tico acima da superfície (normal n).
func seam(pts: Array, n := Vector3.UP, step := 0.012, w := 0.0022) -> Build:
	var km := _m
	_m = 10
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var L := a.distance_to(b)
		var k := clampi(int(L / step), 1, 400 if _q() >= 2 else 120)
		var d := (b - a) / k
		var side := d.normalized().cross(n).normalized() * w * 0.5
		for j in k:
			var p := a + d * (j + 0.2)
			var q := a + d * (j + 0.8)
			var up := n * w * 0.45
			_v(p - side, n)
			_v(q + side + up, n)
			_v(q - side + up, n)
			_v(p - side, n)
			_v(p + side, n)
			_v(q + side + up, n)
	_m = km
	return self


## Friso (vinco, emenda ou debrum) ao longo de um caminho: tubinho achatado de normal suave.
func piping(pts: Array, r := 0.006, closed := false) -> Build:
	return tube(pts, r, 6, closed, -1.0)


func mesh() -> ArrayMesh:
	if st_t == null and verde == null:
		return st.commit()
	var m: ArrayMesh = st.commit() if _n > 0 else ArrayMesh.new()
	if _n > 0:
		m.surface_set_material(0, material())
	if st_t != null:
		st_t.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, glass())
	if verde != null:
		verde.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, Arvores.folha("folhas"))
	return m


func node(mat: Material = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	if mat != null or (st_t == null and verde == null):
		mi.material_override = mat if mat != null else material()
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif _n >= SOMBRA_SIMPLES and mi.get_aabb().get_longest_axis_size() > 9.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := MeshInstance3D.new()
		s.name = "Sombra"
		s.mesh = _malha_sombra(mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		s.material_override = _mat_sombra()
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.add_child(s)
	return mi


static var _sombra: StandardMaterial3D

static func _mat_sombra() -> StandardMaterial3D:
	if _sombra == null:
		_sombra = StandardMaterial3D.new()
		_sombra.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _sombra


## Estrutura grande vista pela luz: caixas de 12 triângulos no lugar de chanfros, tubos e parafusos.
func _malha_sombra(v: PackedVector3Array) -> ArrayMesh:
	var p := PackedVector3Array()
	var at := 0
	for i in range(0, _fora.size(), 2):
		# uma peça feita de outras (parafuso, viga) já foi tirada por dentro
		if _fora[i] > at:
			p.append_array(v.slice(at, _fora[i]))
		at = maxi(at, _fora[i + 1])
	p.append_array(v.slice(at))
	var ix := PackedInt32Array(range(p.size()))
	for t in _blocos:
		var o := p.size()
		var x := t.basis.x * 0.5
		var y := t.basis.y * 0.5
		var z := t.basis.z * 0.5
		var c := t.origin
		p.append_array([c - x - y - z, c + x - y - z, c + x + y - z, c - x + y - z, c - x - y + z, c + x - y + z, c + x + y + z, c - x + y + z])
		for i: int in FACES:
			ix.append(o + i)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


const FACES := [0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 1, 5, 0, 5, 4, 3, 6, 2, 3, 7, 6, 0, 4, 7, 0, 7, 3, 1, 2, 6, 1, 6, 5]


## Junta à malha de perto as versões mais simples, de longe: [[malha, erro em metros], ...]. O motor troca sozinho quando o
## erro cabe num pixel. As malhas têm de vir do Build, com uma superfície só.
static func com_longe(perto: ArrayMesh, longe: Array) -> ArrayMesh:
	var a := perto.surface_get_arrays(0)
	var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	a[Mesh.ARRAY_TANGENT] = null
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(n)) if a[Mesh.ARRAY_INDEX] == null else a[Mesh.ARRAY_INDEX]
	var lods := {}
	for q: Array in longe:
		var b := (q[0] as ArrayMesh).surface_get_arrays(0)
		var k := (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for i in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			var junta: Variant = a[i]
			junta.append_array(b[i])
			a[i] = junta
		lods[float(q[1])] = PackedInt32Array(range(n, n + k))
		n += k
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	return m


## Simplificações automáticas de uma malha (tronco, veículo) para quando ela está longe.
static func com_lods(m: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for i in m.get_surface_count():
		var st2 := SurfaceTool.new()
		st2.create_from(m, i)
		st2.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st2.commit_to_arrays(), [], {}, m.surface_get_material(i), "", m.surface_get_format(i) & ~0x3FF)
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()
