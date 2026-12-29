class_name Relevo
extends RefCounted
## Escultura do rosto em 2D: um mapa de alturas (nariz, órbitas, maçãs, lábios, queixo) iluminado ponto a ponto, com sombra
## projetada, oclusão, brilho da pele e o vermelho que a luz ganha ao atravessar a borda da sombra. O traço fino continua no vetor.

const NX := 34          ## meia largura do mapa: o rosto é simétrico, o resto espelha
const NY := 84
const W := 112
const H := 136         ## a pintura sai quatro vezes maior
const AREA := Rect2(-0.92, -1.08, 1.84, 2.24)

## Luzes de cena: [direção da principal (x é multiplicado pelo lado da luz), força, cor, preenchimento, cor, contraluz, cor]
const CENAS := {
	"retrato": [Vector3(0.74, -0.42, 0.62), 0.96, "fff0e3", 0.25, "c3d4e8", 0.40, "ffd4a7"],
	"estudio": [Vector3(0.52, -0.5, 0.7), 0.88, "fff4e6", 0.29, "f0ebf0", 0.16, "ffffff"],
	"drama": [Vector3(0.82, -0.42, 0.4), 1.08, "ffe6c4", 0.13, "8fa6cc", 0.42, "a8c6f0"],
	"noite": [Vector3(0.7, -0.35, 0.5), 0.8, "bcd2ff", 0.13, "3f4f8a", 0.55, "ff9a5a"],
	"quente": [Vector3(0.66, -0.3, 0.62), 1.0, "ffd9a0", 0.24, "b98a9a", 0.4, "ffb46a"],
	"terror": [Vector3(0.25, 0.75, 0.55), 0.95, "d8f0c8", 0.08, "4a6a6a", 0.3, "7ab0a8"]}

var r: Rosto
var m := PackedFloat32Array()     ## altura em cada ponto do espaço do rosto
var larg := PackedFloat32Array()  ## meia largura do rosto em cada linha


func _init(rosto: Rosto) -> void:
	r = rosto
	_esculpe()


static func _g(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var a := (x - cx) / rx
	var b := (y - cy) / ry
	var q := a * a + b * b
	return exp(-q) if q < 14.0 else 0.0


static func _ombro(v: float) -> float:
	return v if v < 0.7 else 0.7 + 0.29 * (1.0 - exp(-(v - 0.7) / 0.29))


func _esculpe() -> void:
	var p := r.p
	var masc := 1.0 - r.fem
	var ny := r.nariz_y
	var nw := r.nariz_w
	var by := r.boca_y
	var ox := r.olho_x
	var v := r.velho
	var gd := r.gord
	var ido: float = p.get("idoso", 0.0)
	var cri: float = p.get("crianca", 0.0)
	var sor := maxf(r.ex.get("sorriso", 0.0), 0.0)
	var alt_n: float = 0.19 + 0.03 * p.nariz_ponta + 0.012 * masc
	var pw: float = 0.062 + 0.014 * p.nariz_ponte
	var ar: float = 0.02 * p.nariz_arreb
	var cheio_s: float = 0.03 * (1.0 + 0.5 * p.labio_sup) * (1.0 - 0.4 * v)
	var cheio_i: float = 0.042 * (1.0 + 0.45 * p.labio_inf) * (1.0 - 0.35 * v)
	var magro := clampf(0.35 - gd, 0.0, 0.9)
	m.resize(NX * NY)
	larg.resize(NY)
	for j in NY:
		var y := -1.0 + 2.0 * j / (NY - 1.0)
		var w := maxf(r.meia(y), 0.05)
		larg[j] = w
		var ff := r._amostra(Rosto.FF, y)
		# Perfil do dorso: nasce entre os olhos, cresce até a ponta e corta embaixo.
		var t := clampf((y + 0.12) / (ny - 0.07 + 0.12), 0.0, 1.0)
		var dorso := lerpf(0.035 + 0.02 * p.nariz_ponte, alt_n, pow(t, 1.25)) * smoothstep(-0.24, -0.06, y) * (1.0 - smoothstep(ny - 0.075 - ar, ny + 0.035 - ar, y))
		var dl := lerpf(pw, pw + 0.028, t)
		for i in NX:
			var x := w * i / (NX - 1.0)
			var q := float(i) / (NX - 1.0)
			var h := ff * sqrt(maxf(0.0, 1.0 - pow(q, 2.4)))
			h += dorso * exp(-pow(x / dl, 2.0) * 0.9)
			if y > 0.12 and y < 0.62:
				h += (0.05 + 0.018 * p.nariz_ponta) * _g(x, y, 0.0, ny - 0.075 - ar, 0.066, 0.062)
				h += 0.075 * _g(x, y, nw * 0.72, ny - 0.045, 0.05 + 0.012 * p.nariz_larg, 0.052)
				h -= 0.03 * _g(x, y, nw * 1.18, ny - 0.07, 0.03, 0.07)
			if y < 0.3:
				h -= (0.062 + 0.022 * p.olho_fundo + 0.012 * v + 0.022 * ido - 0.02 * cri) * _g(x, y, ox - 0.03, -0.055, 0.19, 0.105)
				h += 0.05 * _g(x, y, ox, 0.0, 0.118, 0.075)
				h += (0.022 + 0.026 * masc + 0.012 * p.olho_fundo) * _g(x, y, ox - 0.04, -0.2, 0.2, 0.06)
				h += 0.012 * masc * _g(x, y, 0.0, -0.2, 0.1, 0.07)
				h -= (0.018 + 0.04 * v) * _g(x, y, ox - 0.02, 0.115, 0.13, 0.035)
				h -= 0.03 * _g(x, y, w * 0.98, -0.3, 0.12, 0.2)
				h += 0.022 * _g(x, y, 0.22, -0.48, 0.24, 0.17)
			h += (0.034 + 0.03 * p.zigoma - 0.012 * maxf(gd, 0.0)) * _g(x, y, 0.42, 0.175, 0.17, 0.115)
			h += (0.02 + 0.05 * sor + 0.024 * maxf(gd, 0.0) + 0.02 * p.bochecha) * _g(x, y, 0.33, 0.31 - 0.03 * sor, 0.14, 0.12)
			h -= (0.055 * magro * (1.0 - cri) + 0.02 * v + 0.05 * ido) * _g(x, y, 0.46, 0.5 - 0.04 * ido, 0.13, 0.17)
			h -= 0.035 * ido * _g(x, y, 0.52, -0.2, 0.13, 0.17)
			h += 0.04 * cri * _g(x, y, 0.36, 0.36, 0.2, 0.19)
			if y > 0.25:
				# Sulco do nariz à boca, volume dos lábios, filtro e queixo.
				var sx := lerpf(nw + 0.02, 0.29 + 0.03 * sor, clampf((y - ny + 0.03) / 0.26, 0.0, 1.0))
				h -= ((0.012 + 0.03 * v) * (1.0 - 0.8 * cri) + 0.022 * ido + 0.028 * sor) * exp(-pow((x - sx) / 0.032, 2.0)) * smoothstep(ny - 0.06, ny + 0.03, y) * (1.0 - smoothstep(by - 0.02, by + 0.09, y))
				h += 0.034 * _g(x, y, 0.0, by, 0.24, 0.16)
				h += cheio_s * _g(x, y, 0.06, by - 0.032, 0.14, 0.03)
				h += cheio_i * _g(x, y, 0.0, by + 0.042, 0.125, 0.032)
				h -= 0.02 * _g(x, y, 0.0, by + 0.002, 0.2, 0.012)
				h -= 0.012 * _g(x, y, 0.0, by - 0.11, 0.022, 0.05)
				h -= (0.03 + 0.01 * v) * _g(x, y, 0.0, by + 0.125, 0.14, 0.036)
				h -= 0.016 * _g(x, y, 0.225, by + 0.01, 0.035, 0.045)
				h += (0.05 + 0.018 * p.queixo_larg + 0.014 * masc) * _g(x, y, 0.0, 0.86, 0.15 + 0.03 * masc, 0.09)
				h -= 0.03 * p.get("furo", 0.0) * _g(x, y, 0.0, 0.9, 0.02, 0.05)
				h += (0.02 * masc + 0.02 * p.mandibula) * _g(x, y, w * 0.86, 0.66, 0.1, 0.12)
				h -= (0.03 * v + 0.025 * ido) * _g(x, y, 0.27, 0.8, 0.03, 0.1)
				h += 0.035 * ido * _g(x, y, 0.39, 0.77, 0.1, 0.08)
			m[j * NX + i] = h


func alt(x: float, y: float) -> float:
	var fj := clampf((y + 1.0) * 0.5 * (NY - 1.0), 0.0, NY - 1.001)
	var j := int(fj)
	fj -= j
	var fi := minf(absf(x) / lerpf(larg[j], larg[j + 1], fj), 1.0) * (NX - 1.001)
	var i := int(fi)
	fi -= i
	var a := j * NX + i
	return (m[a] * (1.0 - fi) + m[a + 1] * fi) * (1.0 - fj) + (m[a + NX] * (1.0 - fi) + m[a + NX + 1] * fi) * fj


func _larg(y: float) -> float:
	return larg[clampi(int((y + 1.0) * 0.5 * (NY - 1.0) + 0.5), 0, NY - 1)]


## Suaviza uma grade de alturas na própria grade, para o cálculo em malha não deixar anéis.
static func _alisa(v: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var t := PackedFloat32Array(); t.resize(w * h)
	for j in h:
		var o := j * w
		t[o] = v[o]
		t[o + w - 1] = v[o + w - 1]
		for i in range(o + 1, o + w - 1):
			t[i] = v[i - 1] * 0.25 + v[i] * 0.5 + v[i + 1] * 0.25
	var s := t.duplicate()
	for i in range(w, w * (h - 1)):
		s[i] = t[i - w] * 0.25 + t[i] * 0.5 + t[i + w] * 0.25
	return s


## Desfoque largo feito pelo próprio motor: encolhe pela média e amplia. Sem repique nas bordas, que mudaria a cor da sombra.
static func _borra(im: Image, vezes: int) -> Image:
	var q := im.duplicate() as Image
	for i in vezes: q.shrink_x2()
	q.resize(im.get_width(), im.get_height(), Image.INTERPOLATE_BILINEAR)
	return q


static var _poro: Image
static var _tranca := Mutex.new()


## Poros e variação miúda da pele, iguais para todos e misturados por cima. O grão também esconde degraus de cor.
static func poros() -> Image:
	_tranca.lock()
	if _poro == null:
		var rn := RandomNumberGenerator.new()
		rn.seed = 41
		var w := W * 4
		var h := H * 4
		var v := PackedFloat32Array(); v.resize(w * h)
		for i in v.size(): v[i] = rn.randf_range(-0.55, 0.55)
		for k in 5200:                                              # poro: ponto escuro com a borda clara do lado da luz
			var x := rn.randi_range(1, w - 3)
			var y := rn.randi_range(1, h - 3)
			var f := rn.randf_range(0.5, 1.3)
			v[y * w + x] -= f
			v[y * w + x + 1] -= f * 0.6
			v[(y + 1) * w + x + 1] += f * 0.7
		v = _alisa(v, w, h)
		var b := PackedByteArray(); b.resize(w * h * 4)
		for i in v.size():
			var a := clampf(absf(v[i]) * 0.13, 0.0, 0.1)
			var c := 255 if v[i] > 0.0 else 30
			b[i * 4] = c if v[i] > 0.0 else 70
			b[i * 4 + 1] = int(c * 0.92) if v[i] > 0.0 else 12
			b[i * 4 + 2] = int(c * 0.86) if v[i] > 0.0 else 8
			b[i * 4 + 3] = int(a * 255.0)
		_poro = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)
	_tranca.unlock()
	return _poro


## Ilumina uma superfície: alturas zs, cor da pele al (r, g, b por ponto) e brilho br por ponto. a0 e a1 são o começo e o fim
## da superfície em cada linha; fora deles a cor da borda se repete, para o recorte vetorial nunca pegar um degrau.
static func ilumina(zs: PackedFloat32Array, w: int, h: int, passo: float, al: PackedFloat32Array, br: PackedFloat32Array, a0: PackedInt32Array, a1: PackedInt32Array, cena: String, lado: float, escuro: float) -> Image:
	var c: Array = CENAS.get(cena, CENAS.estudio)
	var lp: Vector3 = Vector3(c[0].x * lado, c[0].y, c[0].z).normalized()
	var fp: float = c[1]
	var cp_ := Color(c[2])
	var fe: float = c[3]
	var ce := Color(c[4])
	var fc: float = c[5]
	var cc := Color(c[6])
	var lf := Vector3(-0.75 * lado, -0.1, 0.65).normalized()
	var meio := (lp + Vector3(0, 0, 1)).normalized()
	var volta := _borra(Image.create_from_data(w, h, false, Image.FORMAT_RF, zs.to_byte_array()), 3).get_data().to_float32_array()
	var lz := PackedFloat32Array(); lz.resize(w * h * 3)
	var es := PackedFloat32Array(); es.resize(w * h)
	var som_ := PackedFloat32Array(); som_.resize(w * h)
	som_.fill(1.0)
	var dx := lp.x / maxf(absf(lp.x), absf(lp.y))
	var dy := lp.y / maxf(absf(lp.x), absf(lp.y))
	var dz := lp.z / maxf(absf(lp.x), absf(lp.y)) * passo
	for j in h:
		for i in range(maxi(a0[j], 0), mini(a1[j], w - 1) + 1):
			var z0 := zs[j * w + i] + 0.012
			var som := 0.0
			var d := 2.0
			while d < 20.0:
				var xi := int(i + dx * d + 0.5)
				var yj := int(j + dy * d + 0.5)
				if yj < 0 or yj >= h or xi < a0[yj] or xi > a1[yj]: break
				som = maxf(som, zs[yj * w + xi] - z0 - dz * d)
				d += 2.0
			som_[j * w + i] = 1.0 - minf(som * 11.0, 0.62)
	som_ = _alisa(_alisa(som_, w, h), w, h)
	var lim := 1.0 / (passo * 2.0)
	for j in h:
		var e := maxi(a0[j], 0)
		var f := mini(a1[j], w - 1)
		for i in range(e, f + 1):
			var q := j * w + i
			var ia := q - 1 if i > e else q
			var ib := q + 1 if i < f else q
			var ja := q - w if j > 0 and i >= a0[j - 1] and i <= a1[j - 1] else q
			var jb := q + w if j < h - 1 and i >= a0[j + 1] and i <= a1[j + 1] else q
			var gx := (zs[ia] - zs[ib]) * lim * (2.0 if ia == q or ib == q else 1.0)
			var gy := (zs[ja] - zs[jb]) * lim * (2.0 if ja == q or jb == q else 1.0)
			var gt := sqrt(gx * gx + gy * gy)
			var gk := tanh(gt / 1.8) * 1.8 / maxf(gt, 0.0001)
			var n := Vector3(gx * gk, gy * gk, 1.0).normalized()
			var som := som_[q]
			var oc := clampf(1.0 - maxf(0.0, volta[q] - zs[q]) * 6.0, 0.42, 1.0)
			var nl := n.dot(lp)
			var dif := pow(clampf((nl + 0.2) / 1.2, 0.0, 1.0), 1.15) * som * fp
			var ench := clampf(n.dot(lf) * 0.6 + 0.4, 0.0, 1.0) * fe * oc
			var amb := 0.2 * oc * (0.75 - 0.25 * n.y)
			var tras := pow(clampf(1.0 - n.z, 0.0, 1.0), 2.6) * clampf(-n.x * lado * 1.2 + 0.1, 0.0, 1.0) * clampf(1.0 - n.y * 1.8, 0.0, 1.0) * fc
			var reb := clampf(n.y, 0.0, 1.0) * 0.26 * (0.4 + 0.6 * oc)   # o peito e a roupa devolvem luz quente por baixo do queixo
			var term := exp(-pow((nl - 0.06) / 0.2, 2.0)) * 0.1 * (1.0 - escuro * 0.5)
			var q3 := q * 3
			lz[q3] = dif * cp_.r + ench * ce.r + amb + tras * cc.r + term + reb
			lz[q3 + 1] = dif * cp_.g + ench * ce.g + amb + tras * cc.g + term * 0.2 + reb * 0.8
			lz[q3 + 2] = dif * cp_.b + ench * ce.b + amb + tras * cc.b + term * 0.1 + reb * 0.68
			var nh := maxf(n.dot(meio), 0.0)
			es[q] = (pow(nh, 18.0) * 0.13 + pow(nh, 70.0) * 0.2) * som * fp * (0.7 + 0.9 * escuro) * br[q]
		for i in range(0, e):
			for k in 3: lz[(j * w + i) * 3 + k] = lz[(j * w + e) * 3 + k]
		for i in range(f + 1, w):
			for k in 3: lz[(j * w + i) * 3 + k] = lz[(j * w + f) * 3 + k]
	# A luz entra na pele e se espalha, mais no vermelho do que no azul: é o que tira a cara de plástico.
	var es_l := _borra(Image.create_from_data(w, h, false, Image.FORMAT_RGBF, lz.to_byte_array()), 2).get_data().to_float32_array()
	var b := PackedFloat32Array(); b.resize(w * h * 4)
	for j in h:
		var e := maxi(a0[j], 0)
		var f := mini(a1[j], w - 1)
		for i in range(e, f + 1):
			var q := j * w + i
			var k3 := q * 3
			var rr := al[k3] * lerpf(lz[k3], es_l[k3], 0.62)
			var gg := al[k3 + 1] * lerpf(lz[k3 + 1], es_l[k3 + 1], 0.34)
			var bb := al[k3 + 2] * lerpf(lz[k3 + 2], es_l[k3 + 2], 0.22)
			# Ombro de filme no maior canal: o claro comprime sem perder a cor.
			var mx := maxf(rr, maxf(gg, bb))
			var kk := _ombro(mx) / maxf(mx, 0.0001)
			var x := es[q]
			var k4 := q * 4
			b[k4] = 1.0 - (1.0 - rr * kk) * (1.0 - x * cp_.r)
			b[k4 + 1] = 1.0 - (1.0 - gg * kk) * (1.0 - x * cp_.g)
			b[k4 + 2] = 1.0 - (1.0 - bb * kk) * (1.0 - x * cp_.b)
			b[k4 + 3] = 1.0
		for i in w:
			if i >= e and i <= f: continue
			var o := (j * w + clampi(i, e, f)) * 4
			for k in 4: b[(j * w + i) * 4 + k] = b[o + k]
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, b.to_byte_array())
	im.resize(w * 4, h * 4, Image.INTERPOLATE_CUBIC)
	im.convert(Image.FORMAT_RGBA8)
	return im


## A pele pintada, no quadro AREA da tela do rosto.
func pinta(cena := "estudio") -> Image:
	var p := r.p
	var pele := r.pele
	var escuro := clampf(1.0 - pele.get_luminance() * 1.25, 0.0, 1.0)
	var ver := Color(0.84, 0.32, 0.26).lerp(Fisico.sombra(pele, 0.45), 0.25 + p.pele * 0.65)
	var olheira := Fisico.sombra(pele, 0.7).lerp(Color("5a4a66"), 0.3)
	var barba_az := Fisico.cor_cabelo(p).lerp(Color("4a4f5c"), 0.45)
	var fio: float = 0.0 if r.fem > 0.5 else (0.2 if p.get("barba", "") == "" else 0.34)
	fio *= clampf((float(p.idade) - 17.0) / 10.0, 0.0, 1.0) * (1.0 - 0.6 * float(p.get("gris", 0.0)))
	var ido: float = p.get("idoso", 0.0)
	var cansa: float = 0.12 * (1.0 - 0.8 * p.get("crianca", 0.0)) + 0.3 * r.velho + 0.12 * ido
	var cy := r.cy
	var sy := r.sy
	var cp := r.cp
	var sp := r.sp
	var passo := AREA.size.x / W
	var zs := PackedFloat32Array(); zs.resize(W * H)
	var al := PackedFloat32Array(); al.resize(W * H * 3)
	var br := PackedFloat32Array(); br.resize(W * H)
	var ys := PackedFloat32Array(); ys.resize(W * H)
	var a0 := PackedInt32Array(); a0.resize(H); a0.fill(W)
	var a1 := PackedInt32Array(); a1.resize(H); a1.fill(-1)
	# Onde começa e termina o rosto em cada linha, pelo mesmo contorno do recorte.
	var cont := r.contorno()
	for i in cont.size():
		var a := cont[i]
		var b := cont[(i + 1) % cont.size()]
		var n := int(absf(b.y - a.y) / passo * 2.0) + 1
		for k in n + 1:
			var v := a.lerp(b, float(k) / n)
			var j := clampi(int((v.y - AREA.position.y) / AREA.size.y * H), 0, H - 1)
			var i_ := (v.x - AREA.position.x) / passo
			a0[j] = mini(a0[j], int(ceilf(i_)) + 1)
			a1[j] = maxi(a1[j], int(floorf(i_)) - 2)
	var topo := 0
	while topo < H - 1 and a1[topo] < a0[topo] + 6: topo += 1
	var fundo := H - 1
	while fundo > 0 and a1[fundo] < a0[fundo] + 6: fundo -= 1
	for j in H:
		if j < topo: a0[j] = a0[topo]; a1[j] = a1[topo]
		if j > fundo: a0[j] = a0[fundo]; a1[j] = a1[fundo]
	var giros := 5 if absf(sy) > 0.04 or absf(sp) > 0.04 else 1
	for j in H:
		var ty := AREA.position.y + (clampi(j, topo, fundo) + 0.5) * AREA.size.y / H
		for i in range(maxi(a0[j], 0), mini(a1[j], W - 1) + 1):
			var tx := AREA.position.x + (i + 0.5) * passo
			var x := tx - sy * 0.55
			var y := ty / cp
			var z := 0.5
			for k in giros:
				var yr := y if y < 0.5 else 0.5 + (y - 0.5) / r.comp
				z = alt(x, clampf(yr, -1.0, 1.0)) - maxf(yr - 0.97, 0.0) * 1.3
				z -= maxf(absf(x) - _larg(yr), 0.0) * 0.85          # a lateral da cabeça continua a curva até a orelha
				x = lerpf(x, (tx - z * sy) / cy, 0.7)
				# Para inclinar, a altura entra sem degraus: na borda a conta exata salta de um lado para o outro.
				var zq := minf(absf(x) / _larg(yr), 1.3)
				y = lerpf(y, (ty + (minf(z, 0.8) * (1.0 - smoothstep(0.6, 1.0, zq)) + 0.62 * (1.0 - 0.45 * zq * zq) * smoothstep(0.6, 1.0, zq) - x * sy) * sp) / cp, 0.7)
			y = clampf(y if y < 0.5 else 0.5 + (y - 0.5) / r.comp, -1.0, 1.0)
			var q := j * W + i
			zs[q] = -x * sy + z * cy
			ys[q] = 1.0 if y > 0.5 and absf(x) > 0.9 * _larg(y) else y
			# Cor da pele: sangue nas maçãs, no nariz e no queixo; cansaço sob os olhos; sombra da barba feita.
			x = absf(x)
			var sang := 0.22 * _g(x, y, 0.4, 0.27, 0.2, 0.16) + 0.2 * _g(x, y, 0.0, r.nariz_y - 0.06, 0.13, 0.09) + 0.08 * _g(x, y, 0.0, 0.88, 0.2, 0.1)
			var c := pele.lerp(ver, clampf(sang * (1.0 + 0.4 * r.fem), 0.0, 0.4))
			if ido > 0.0:   # pele manchada: vasos no nariz e nas maçãs, tom que varia de um ponto a outro
				var mancha := sin(x * 23.0 + y * 9.0 + float(int(p.semente) % 97)) * sin(y * 19.0 - x * 7.0 + float(int(p.semente) % 31))
				c = c.lerp(ver, ido * (0.05 + 0.06 * mancha + 0.16 * _g(x, y, 0.36, 0.27, 0.16, 0.1) + 0.14 * _g(x, y, 0.06, r.nariz_y - 0.03, 0.09, 0.07)))
			c = c.lerp(olheira, cansa * _g(x, y, r.olho_x - 0.03, 0.1, 0.14, 0.05))
			if fio > 0.0 and y > 0.3:
				var zona := smoothstep(0.44, 0.62, y + 0.22 * smoothstep(0.35, 0.6, x)) * (1.0 - 0.75 * _g(x, y, 0.0, r.boca_y + 0.01, 0.19, 0.075)) + 0.7 * _g(x, y, 0.0, r.boca_y - 0.1, 0.2, 0.05)
				c = c.lerp(barba_az, fio * clampf(zona, 0.0, 1.0))
			al[q * 3] = c.r
			al[q * 3 + 1] = c.g
			al[q * 3 + 2] = c.b
			br[q] = float(p.get("brilho", 1.0)) * (1.0 - smoothstep(0.72, 0.9, ys[q])) * (0.5 + 0.8 * _g(x, y, 0.0, 0.0, 0.3, 0.6) + 0.5 * _g(x, y, 0.42, 0.14, 0.2, 0.14))
		# A lateral da cabeça: do fim do mapa até o contorno a pele vira num quarto de círculo.
		for l in [-1, 1]:
			var fim := maxi(a0[j], 0) if l < 0 else mini(a1[j], W - 1)
			var ym := ty / cp
			ym = clampf(ym if ym < 0.5 else 0.5 + (ym - 0.5) / r.comp, -1.0, 1.0)
			var xb: float = l * 0.82 * r.meia(ym)
			var i := int(roundf((xb * cy + alt(xb, ym) * sy - AREA.position.x) / passo - 0.5))
			var n: int = (fim - i) * l
			if n < 3 or i < 2 or i > W - 3: continue
			var ze := zs[j * W + i]
			var inc := clampf((zs[j * W + i - l * 2] - ze) / 2.0, -0.2 * passo, 0.55 * passo)
			for k in range(1, n + 1):
				var u: float = float(k) / (n + 1)
				zs[j * W + i + l * k] = ze - inc * k - n * passo * 0.75 * (1.0 - sqrt(1.0 - u * u))
		for i in W:                                                # fora do rosto a altura repete a borda, para o alisamento não puxar um degrau
			if i < a0[j] or i > a1[j]: zs[j * W + i] = zs[j * W + clampi(i, maxi(a0[j], 0), mini(a1[j], W - 1))]
	# O mesmo por baixo: do queixo até o contorno a pele vira para o pescoço.
	for i in W:
		var jf := fundo
		while jf > topo and (i < a0[jf] or i > a1[jf]): jf -= 1
		var js := jf
		while js > topo + 3 and ys[js * W + i] > 0.89 and i >= a0[js] and i <= a1[js]: js -= 1
		var n := jf - js
		if n < 2 or n > 40: continue
		var ze := zs[js * W + i]
		var inc := clampf((zs[(js - 2) * W + i] - ze) / 2.0, 0.0, 0.5 * passo)
		for k in range(1, H - js):
			var u := minf(float(k) / (n + 1), 1.0)
			zs[(js + k) * W + i] = ze - inc * k - n * passo * 0.9 * (1.0 - sqrt(1.0 - u * u))
	# No canto do maxilar as duas viradas se encontram e sobram caroços: ali o relevo é alisado com força.
	var liso := zs.duplicate()
	for k in 9: liso = _alisa(liso, W, H)
	for j in H:
		var ty := AREA.position.y + (j + 0.5) * AREA.size.y / H
		var desce := smoothstep(0.38, 0.6, ty / cp)
		if desce <= 0.0: continue
		var meio_x := (a0[j] + a1[j]) * 0.5
		var raio := maxf((a1[j] - a0[j]) * 0.5, 1.0)
		for i in W: zs[j * W + i] = lerpf(zs[j * W + i], liso[j * W + i], desce * maxf(smoothstep(0.5, 0.74, absf(i - meio_x) / raio), smoothstep(0.68, 0.8, ty / cp) * smoothstep(0.12, 0.26, absf((i + 0.5) * passo + AREA.position.x - r.pos(0.0, 0.8).x))))
	zs = _alisa(_alisa(zs, W, H), W, H)
	var im := ilumina(zs, W, H, passo, al, br, a0, a1, cena, r.luz, escuro)
	im.blend_rect(poros(), Rect2i(0, 0, W * 4, H * 4), Vector2i.ZERO)
	return im
