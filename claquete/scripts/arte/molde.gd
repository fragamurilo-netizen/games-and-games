class_name Molde
extends RefCounted
## O volume do corpo e da roupa. Enquanto a figura é desenhada em cores lisas, o molde anota o contorno de cada parte,
## a espessura de cada peça de pano e as pregas. No fim tudo vira um mapa de alturas, iluminado com a mesma luz do rosto,
## e a luz e a sombra entram por cima da cor, dentro do contorno.
## Camada 0: pernas, pescoço e tronco. Camada 1: braços e mãos, que passam na frente da cabeça.

const PELE := Color(1.0, 0.22, 0.0)
const PANO := Color(0.0, 0.05, 0.0)
const LA := Color(0.0, 0.0, 0.0)
const CETIM := Color(0.0, 0.62, 0.0)
const COURO := Color(0.0, 0.8, 0.35)          ## no pano, o azul é o quanto o brilho é duro
const METAL := Color(0.0, 1.0, 0.8)
const PRONTO := Color(1.0, 0.0, 1.0)          ## pele que já vem iluminada (pescoço e colo): só recebe sombra

class Camada:
	var alt := Svg.new()       ## espessura do pano: cada peça por cima sobe um degrau
	var mat := Svg.new()       ## do que é feito cada ponto
	var dob := Svg.new()       ## pregas e músculos: cinza médio é liso, claro sobe, escuro desce
	var partes := []           ## [contorno, alto, z no ponto A, z no ponto B, A, B]
	var contornos := PackedStringArray()

var camadas := [Camada.new(), Camada.new()]
var k := 0                     ## camada em uso
var material := PANO
var espessura := 0.2
var volume_feito := false      ## peito e barriga entram uma vez só, na primeira peça do tronco
var limites := Rect2()
var mudo := 0                  ## maior que zero: o que for desenhado não vira relevo (estampa, sombra pintada)
var _m := [Transform2D.IDENTITY]
var _dentro := 0               ## quantos recortes abertos
var _corta := []


func c() -> Camada: return camadas[k]


# ---------------------------------------------------------------- o que a folha de cores repassa

func forma(d: String, alfa: float) -> void:
	if mudo > 0 or alfa < 0.85: return
	if material.r < 0.5: c().alt.forma(d, "#ffffff", espessura)      # pele não tem espessura
	c().mat.pinta(d, material)
	if _dentro == 0: _contorna(d)


func traco(d: String, cor: Color, larg: float) -> void:
	if mudo > 0 or cor.a < 0.3: return
	if larg <= 0.05 or cor.get_luminance() < 0.12: c().alt.traco(d, Color(0, 0, 0, 0.4 * cor.a), maxf(larg, 0.03))
	else: c().alt.traco(d, Color(1, 1, 1, espessura), larg)


func recorta(d: String) -> void:
	for f in [c().alt, c().mat, c().dob]: f.recorta(d)
	_dentro += 1
	_corta.append(true)
	_m.append(_m[-1])


func em(pos: Vector2, escala: float, giro: float, espelho: bool) -> void:
	for f in [c().alt, c().mat, c().dob]: f.em(pos, escala, giro, espelho)
	_corta.append(false)
	_m.append(_m[-1] * Transform2D(deg_to_rad(giro), Vector2(-escala if espelho else escala, escala), 0.0, pos))


func matriz(t: Transform2D) -> void:
	for f in [c().alt, c().mat, c().dob]: f.matriz(t)
	_corta.append(false)
	_m.append(_m[-1] * t)


func grupo() -> void:
	for f in [c().alt, c().mat, c().dob]: f.abre()
	_corta.append(false)
	_m.append(_m[-1])


func fecha() -> void:
	for f in [c().alt, c().mat, c().dob]: f.fecha()
	if _corta.is_empty(): return
	if _corta.pop_back(): _dentro -= 1
	_m.pop_back()


# ---------------------------------------------------------------- volume

## Uma parte roliça do corpo: o contorno, o quanto ela é funda em relação à largura e a que distância está do meio do corpo.
func parte(d: String, alto := 1.0, za := 0.0, a := Vector2.ZERO, zb := INF, b := Vector2(0, 1)) -> void:
	c().partes.append([d, alto, za, za if zb == INF else zb, a, b, _m[-1]])
	c().alt.pinta(d, Color.BLACK)         # o que está embaixo não marca por cima
	if material.r < 0.5: c().dob.pinta(d, Color(0.5, 0.5, 0.5))


## Músculo, busto, joelho: uma bolha macia. Força negativa é cova.
func bolha(p: Vector2, rx: float, ry: float, forca: float, giro := 0.0) -> void:
	c().dob.borrao(p, rx, ry, Color(1, 1, 1, forca) if forca > 0.0 else Color(0, 0, 0, -forca), giro)


## Prega: crista clara e, do lado de baixo, o vale. As pontas somem no pano.
func prega(p: PackedVector2Array, larg: float, forca: float, lado := 1.0) -> void:
	p = _densa(p)
	var m := p.size()
	var ws := PackedFloat32Array()
	for i in m: ws.append(larg * pow(sin(PI * (0.03 + 0.94 * i / (m - 1.0))), 0.9))
	var q := PackedVector2Array()
	for i in m:
		var t := (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized()
		q.append(p[i] + Vector2(-t.y, t.x) * larg * 0.85 * lado)
	for k in 4:      # camadas cada vez mais finas: o perfil sai redondo, sem degrau
		var e := 1.25 - 0.3 * k
		var wk := PackedFloat32Array()
		for x in ws: wk.append(x * e)
		c().dob.pinta(Svg.fita(q, wk), Color(0, 0, 0, forca * 0.26))
		c().dob.pinta(Svg.fita(p, wk), Color(1, 1, 1, forca * 0.36))


static func _densa(p: PackedVector2Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	var m := p.size()
	for i in m - 1:
		for k in 4: r.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, m - 1)], k / 4.0))
	r.append(p[-1])
	return r


func sulco(p: PackedVector2Array, larg: float, forca: float) -> void:
	c().dob.suave(Svg.curva(p), Color(0, 0, 0, forca), larg, 4)


# ---------------------------------------------------------------- contorno

static var _pecas := RegEx.create_from_string("[MLC][^MLCZ]*|Z")


## Guarda o contorno sempre girando para o mesmo lado: a soma de todos vira um recorte só.
func _contorna(d: String) -> void:
	if d.contains("a") or d.contains("h"): return        # botão, bolso: já está dentro de uma peça maior
	var pts := PackedVector2Array()
	var tipos := PackedByteArray()                         # 1 reta, 3 curva
	var t: Transform2D = _m[-1]
	var pronto := PackedStringArray()
	for q in _pecas.search_all(d):
		var x := q.get_string()
		if x == "Z": continue
		var v := x.substr(1).split_floats(" ", false)
		if x[0] == "M" and pts.size():
			pronto.append(_fecha_contorno(pts, tipos))
			pts = PackedVector2Array()
			tipos = PackedByteArray()
		if x[0] == "M": tipos.append(0)
		else: tipos.append(3 if x[0] == "C" else 1)
		for i in range(0, v.size() - 1, 2): pts.append(t * (Vector2(v[i], v[i + 1]) / Svg.U))
	if pts.size() > 2: pronto.append(_fecha_contorno(pts, tipos))
	for v in pts: limites = limites.expand(v) if limites.has_area() else Rect2(v - Vector2.ONE * 0.05, Vector2.ONE * 0.1)
	c().contornos.append("".join(pronto))


static func _fecha_contorno(p: PackedVector2Array, tipos: PackedByteArray) -> String:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	var s := PackedStringArray()
	if a >= 0.0:
		var i := 0
		for t in tipos:
			if t == 0: s.append("M" + Svg.pt(p[i])); i += 1
			elif t == 1: s.append("L" + Svg.pt(p[i])); i += 1
			else: s.append("C" + Svg.pt(p[i]) + " " + Svg.pt(p[i + 1]) + " " + Svg.pt(p[i + 2])); i += 3
	else:
		var i := p.size() - 1
		s.append("M" + Svg.pt(p[i])); i -= 1
		for j in range(tipos.size() - 1, 0, -1):
			if tipos[j] == 1: s.append("L" + Svg.pt(p[i])); i -= 1
			else: s.append("C" + Svg.pt(p[i]) + " " + Svg.pt(p[i - 1]) + " " + Svg.pt(p[i - 2])); i -= 3
	return "".join(s) + "Z"


# ---------------------------------------------------------------- mapa de alturas

static func _canal(s: Svg, area: Rect2, w: int, h: int, fundo: Color) -> PackedFloat32Array:
	var f := Svg.new()
	f.defs = s.defs
	f.corpo = s.corpo.duplicate()
	f.corpo.insert(0, '<path d="%s" fill="%s"/>' % [Svg.ret(area.position.x, area.position.y, area.size.x, area.size.y), Svg.hexa(fundo)])
	var im := f.imagem(w * 2, h * 2, area, false)
	im.convert(Image.FORMAT_RF)
	im.shrink_x2()
	return im.get_data().to_float32_array()


static func _borra(v: PackedFloat32Array, w: int, h: int, vezes: int) -> PackedFloat32Array:
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RF, v.to_byte_array())
	if vezes > 1: im.resize(maxi(w >> vezes, 2), maxi(h >> vezes, 2), Image.INTERPOLATE_TRILINEAR)
	else: im.resize(maxi(int(w / 1.7), 2), maxi(int(h / 1.7), 2), Image.INTERPOLATE_LANCZOS)
	im.resize(w, h, Image.INTERPOLATE_CUBIC)
	return im.get_data().to_float32_array()


## Arredonda uma parte: a altura em cada ponto sai da distância às bordas, na linha e na coluna. Para um cilindro em
## qualquer ângulo a conta dá o círculo exato.
static func _infla(z: PackedFloat32Array, p: Array, area: Rect2, w: int, h: int, malha: float, sobe: bool) -> void:
	var f := Svg.new()
	if p[6] != Transform2D.IDENTITY: f.matriz(p[6])
	f.forma(p[0], "#ffffff")
	var im := f.imagem(w, h, area, false)
	var cx := im.get_used_rect()
	if cx.size.x < 1 or cx.size.y < 1: return
	im = im.get_region(cx)
	im.convert(Image.FORMAT_RGBA8)
	var b := im.get_data()
	var n := cx.size.x
	var m := cx.size.y
	var linha := PackedFloat32Array(); linha.resize(n * m)
	for j in m:
		var i := 0
		var o := j * n
		while i < n:
			if b[(o + i) * 4 + 3] < 8:
				i += 1
				continue
			var e := i
			while i < n and b[(o + i) * 4 + 3] >= 8: i += 1
			var x0 := e + 1.0 - b[(o + e) * 4 + 3] / 255.0
			var x1 := i - 1.0 + b[(o + i - 1) * 4 + 3] / 255.0
			for q in range(e, i): linha[o + q] = maxf((q + 0.5 - x0) * (x1 - q - 0.5), 0.02)
	var va: Vector2 = p[4]
	var eixo: Vector2 = p[5] - va
	var l2 := maxf(eixo.length_squared(), 0.0001)
	var alto: float = p[1] / malha
	var loc := PackedFloat32Array(); loc.resize(n * m)
	var cob := PackedFloat32Array(); cob.resize(n * m)
	for i in n:
		var j := 0
		while j < m:
			if linha[j * n + i] <= 0.0:
				j += 1
				continue
			var e := j
			while j < m and linha[j * n + i] > 0.0: j += 1
			var y0 := e + 1.0 - b[(e * n + i) * 4 + 3] / 255.0
			var y1 := j - 1.0 + b[((j - 1) * n + i) * 4 + 3] / 255.0
			for q in range(e, j):
				var a := linha[q * n + i]
				var d := maxf((q + 0.5 - y0) * (y1 - q - 0.5), 0.02)
				loc[q * n + i] = sqrt(a * d / (a + d)) * alto
				cob[q * n + i] = 1.0
	if n > 7 and m > 7:      # onde o contorno muda de repente a conta dá degrau: alisa, sem perder a borda
		var bl := _borra(loc, n, m, 1)
		var bc := _borra(cob, n, m, 1)
		bl = _borra(bl, n, m, 2 if mini(n, m) > 16 else 1)
		bc = _borra(bc, n, m, 2 if mini(n, m) > 16 else 1)
		for q in n * m: if cob[q] > 0.0: loc[q] = bl[q] / maxf(bc[q], 0.2)
	for q in m:
		var o := (cx.position.y + q) * w + cx.position.x - 1
		for i in n:
			o += 1
			if cob[q * n + i] == 0.0: continue
			var pos := area.position + Vector2(cx.position.x + i + 0.5, cx.position.y + q + 0.5) / malha
			var v: float = loc[q * n + i] + lerpf(p[2], p[3], clampf((pos - va).dot(eixo) / l2, 0.0, 1.0))
			if sobe and z[o] > v - 0.12:            # emenda macia com o que já estava ali
				var u := clampf((z[o] - v) / 0.12 * 0.5 + 0.5, 0.0, 1.0)
				z[o] = lerpf(v, z[o], u) + 0.03 * u * (1.0 - u)
			else: z[o] = v


## Amassado miúdo do pano: ondas finas, tortas e irregulares, prontas desde a carga porque várias threads leem ao mesmo tempo.
const RW := 192
static var _rugas := _faz_rugas()


static func _faz_rugas() -> PackedFloat32Array:
	var a := FastNoiseLite.new()
	a.seed = 14
	a.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	a.frequency = 0.022
	a.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	a.fractal_octaves = 3
	a.domain_warp_enabled = true
	a.domain_warp_amplitude = 24.0
	a.domain_warp_frequency = 0.012
	var im := a.get_seamless_image(RW, RW)
	im.convert(Image.FORMAT_RF)
	im.resize(RW / 2, RW / 2, Image.INTERPOLATE_LANCZOS)
	im.resize(RW, RW, Image.INTERPOLATE_CUBIC)
	return im.get_data().to_float32_array()


var claro := 0.0      ## o quanto o pano é claro: branco rebate luz dentro da própria dobra, e a sombra não suja


## Faz a luz das camadas. Devolve [imagem 0, imagem 1], no quadro area.
func ilumina(area: Rect2, malha: float, lado: float, pele: Color) -> Array:
	var w := maxi(int(area.size.x * malha), 8)
	var h := maxi(int(area.size.y * malha), 8)
	var z0 := PackedFloat32Array(); z0.resize(w * h)
	var saida := [null, null]
	var alturas := []
	var mats := []
	for n in 2:
		var ca: Camada = camadas[n]
		if ca.partes.is_empty():
			alturas.append(null); mats.append(null)
			continue
		if n == 1: z0 = z0.duplicate()
		for p in ca.partes: _infla(z0, p, area, w, h, malha, true)
		var esp := _canal(ca.alt, area, w, h, Color.BLACK)
		var dob := _canal(ca.dob, area, w, h, Color(0.5, 0.5, 0.5))
		for v in (2 if malha > 34.0 else 1): dob = _borra(dob, w, h, 1)
		var im := ca.mat.imagem(w, h, area, false)
		im.convert(Image.FORMAT_RGBA8)
		var b := im.get_data()
		var z := z0.duplicate()
		for q in w * h:
			if b[q * 4 + 3] < 3: continue
			z[q] += esp[q] * 0.2 + (dob[q] - 0.5) * 0.52
			if b[q * 4] < 90 and b[q * 4 + 1] < 235:      # pano: o amassado miúdo, mais fraco no couro
				var u := q % w / malha
				var v := q / w / malha
				var x := int((u * 0.82 + v * 0.34) * 34.0) % RW
				var y := int((v * 0.6 - u * 0.4) * 34.0 + RW * 8) % RW
				z[q] += (_rugas[y * RW + x] - 0.5) * 0.05
		alturas.append(z); mats.append(b)
	# O que tapa o quê: a altura de tudo junto, borrada em dois raios.
	var tudo: PackedFloat32Array = alturas[0] if alturas[0] != null else z0
	if alturas[1] != null and alturas[0] != null:
		tudo = tudo.duplicate()
		var z1: PackedFloat32Array = alturas[1]
		var m1: PackedByteArray = mats[1]
		for q in w * h: if m1[q * 4 + 3] > 100: tudo[q] = z1[q]
	elif alturas[1] != null: tudo = alturas[1]
	var nivel := maxi(roundi(log(malha * 0.16) / log(2.0)), 1)
	var perto := _borra(tudo, w, h, nivel)
	var longe := _borra(tudo, w, h, nivel + 2)
	# Sombra projetada de verdade: a luz varre o corpo inteiro, com a cabeça no caminho, e cada camada recebe o que caiu nela.
	var lp := luz(lado)
	var cab := tudo.duplicate()
	for j in h:
		var y := area.position.y + (j + 0.5) / malha
		if y > 1.12: break
		for i in w:
			var x := area.position.x + (i + 0.5) / malha
			var d := 1.0 - x * x / 0.46 - (y - 0.05) * (y - 0.05) / 1.08
			if d > 0.0: cab[j * w + i] = maxf(cab[j * w + i], 0.75 + 0.62 * sqrt(d))
	for n in 2:
		if alturas[n] == null: continue
		var som := Relevo._sombras(alturas[n], w, h, 1.0 / malha, lp, cab)
		for q in w * h: som[q] = smoothstep(0.1, 0.42, som[q])
		som = _borra(som, w, h, 2 if malha > 20.0 else 1)
		saida[n] = _acende(alturas[n], perto, longe, som, mats[n], w, h, malha, lado, pele, claro)
	return saida


static func luz(lado: float) -> Vector3: return Vector3((0.62 if lado > 0.0 else -0.62), -0.56, 0.66).normalized()


static func _acende(z: PackedFloat32Array, perto: PackedFloat32Array, longe: PackedFloat32Array, sombra: PackedFloat32Array, m: PackedByteArray, w: int, h: int, malha: float, lado: float, pele: Color, claro_: float) -> Image:
	var lp := luz(lado)
	var meio := (lp + Vector3(0, 0, 1)).normalized()
	var b := PackedByteArray(); b.resize(w * h * 4)
	var fe := PackedByteArray(); fe.resize(w * h)
	var lim := malha * 0.5
	var base := 0.37 * 0.9 + 0.95 * pow((lp.z + 0.12) / 1.12, 1.15)
	var sp := Color(pele.r * 0.42, pele.g * 0.2, pele.b * 0.16)          # a sombra da pele puxa para o vermelho
	for j in h:
		for i in w:
			var q := j * w + i
			var o := q * 4
			var a := m[o + 3]
			if a < 128: continue
			if i > 0 and i < w - 1 and j > 0 and j < h - 1 and (m[o - 1] < 128 or m[o + 7] < 128 or m[o + 3 - w * 4] < 128 or m[o + 3 + w * 4] < 128): continue      # a beirada copia o ponto de dentro
			fe[q] = 1
			var esq := q - 1 if i > 0 and m[o - 1] > 90 else q
			var dir := q + 1 if i < w - 1 and m[o + 7] > 90 else q
			var cim := q - w if j > 0 and m[o + 3 - w * 4] > 90 else q
			var bai := q + w if j < h - 1 and m[o + 3 + w * 4] > 90 else q
			var gx := (z[esq] - z[dir]) * lim * (1.0 if esq != q and dir != q else 2.0)
			var gy := (z[cim] - z[bai]) * lim * (1.0 if cim != q and bai != q else 2.0)
			var gt := sqrt(gx * gx + gy * gy)
			if gt > 1.1:
				var gk := (1.1 + 0.9 * tanh((gt - 1.1) / 0.9)) / gt
				gx *= gk; gy *= gk
			var nz := 1.0 / sqrt(gx * gx + gy * gy + 1.0)
			var nx := gx * nz
			var ny := gy * nz
			var zz := z[q]
			var oc := clampf(1.0 - maxf(0.0, perto[q] - zz - 0.01) * 1.9 - maxf(0.0, longe[q] - zz) * 0.55, 0.3, 1.0)
			var som := 1.0 - 0.74 * clampf(sombra[q], 0.0, 1.0)
			var nl := nx * lp.x + ny * lp.y + nz * lp.z
			var pr := m[o + 2] / 255.0
			var ep := m[o] / 255.0
			var lz: float = (0.37 * oc * (0.9 - 0.34 * ny) + 0.95 * pow(clampf((nl + 0.12) / 1.12, 0.0, 1.0), 1.15) * som) / base
			if ep < 0.5 and lz < 1.0: lz = lerpf(lz, 1.0, 0.42 * claro_)
			var fr := 1.0 - nz
			lz += fr * fr * 0.42 * clampf(-nx * signf(lp.x), 0.0, 1.0) * oc          # luz de volta na borda de lá
			if ep > 0.5 and pr > 0.0: lz = lerpf(lz, lerpf(1.0, oc * som, 0.75), pr)
			var br := m[o + 1] / 255.0
			var nh := maxf(nx * meio.x + ny * meio.y + nz * meio.z, 0.0)
			var es := fr * fr * 0.03 * oc if ep < 0.5 else 0.0            # a felpa do pano clareia o contorno
			if br > 0.02:
				if ep > 0.5: es = (pow(nh, 9.0) * 0.16 + pow(nh, 26.0) * 0.3) * br * som * oc * (1.0 - pr)
				else: es = (pow(nh, 9.0) * 0.16 * (1.0 - pr) + pow(nh, 26.0 + 60.0 * pr) * (0.3 + 0.35 * pr)) * br * som * oc
			var s := pow(maxf(lz, 0.0), 0.82)
			var esc_ := clampf(1.0 - s, 0.0, 0.93)
			var cl := clampf((s - 1.0) * 0.55, 0.0, 0.4) + es
			cl = minf(cl, 0.85)
			var ca := 1.0 - (1.0 - esc_) * (1.0 - cl)
			if ca <= 0.002: continue
			var pe := esc_ * (1.0 - cl) / ca
			var cs := sp if ep > 0.5 else Color(0.02, 0.02, 0.055)
			b[o] = int(255.0 * clampf(cs.r * pe + (1.0 - pe), 0.0, 1.0))
			b[o + 1] = int(255.0 * clampf(cs.g * pe + 0.975 * (1.0 - pe), 0.0, 1.0))
			b[o + 2] = int(255.0 * clampf(cs.b * pe + 0.925 * (1.0 - pe), 0.0, 1.0))
			b[o + 3] = int(255.0 * ca)
	_espalha(b, fe, w, h)
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)
	im.resize(w * 2, h * 2, Image.INTERPOLATE_CUBIC)
	return im


## A borda do contorno repete os pontos de dentro mais perto, para o recorte nunca pegar um ponto vazio.
static func _espalha(b: PackedByteArray, cheio: PackedByteArray, w: int, h: int) -> void:
	var frente := PackedInt32Array()
	for j in range(1, h - 1):
		for i in range(1, w - 1):
			var q := j * w + i
			if cheio[q] == 0 and (cheio[q - 1] or cheio[q + 1] or cheio[q - w] or cheio[q + w]): frente.append(q)
	for volta in 4:
		var nova := PackedInt32Array()
		for q in frente:
			if cheio[q]: continue
			var s := [0, 0, 0, 0]
			var n := 0
			for d in [-1, 1, -w, w, -w - 1, -w + 1, w - 1, w + 1]:
				var o: int = q + d
				if o < 0 or o >= w * h or cheio[o] != 1: continue
				n += 1
				for k in 4: s[k] += b[o * 4 + k]
			if n == 0: continue
			for k in 4: b[q * 4 + k] = s[k] / n
			cheio[q] = 2
		for q in frente:
			if cheio[q] != 2: continue
			cheio[q] = 1
			for d in [-1, 1, -w, w]:
				var o: int = q + d
				if o >= 0 and o < w * h and cheio[o] == 0: nova.append(o)
		frente = nova
