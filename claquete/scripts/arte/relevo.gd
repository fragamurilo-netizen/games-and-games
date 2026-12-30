class_name Relevo
extends RefCounted
## Escultura do rosto em 2D: um mapa de alturas (crânio, órbitas, nariz, maçãs, lábios, queixo, rugas) iluminado ponto a ponto,
## com sombra projetada, oclusão, brilho da pele e o vermelho que a luz ganha ao atravessar a borda da sombra.
## A forma é montada no espaço do rosto, metade só, e depois levada para o ângulo da cena. O traço fino continua no vetor.

const NX := 56          ## meia largura do molde: o rosto é simétrico, o resto espelha
const NY := 144
const ATRAS := 7        ## colunas a mais de cada lado, da orelha para a nuca
const AREA := Rect2(-0.92, -1.08, 1.84, 2.24)
const MALHA := 72.0     ## pontos por unidade na conta da luz; a pintura sai quatro vezes maior

## Luzes de cena: [direção da principal (x é multiplicado pelo lado da luz), força, cor, preenchimento, cor, contraluz, cor]
const CENAS := {
	"retrato": [Vector3(0.7, -0.5, 0.6), 1.04, "fff1e2", 0.24, "d6dae4", 0.42, "ffd9b0"],
	"estudio": [Vector3(0.58, -0.56, 0.68), 0.98, "fff5ea", 0.28, "ece9ec", 0.22, "ffffff"],
	"drama": [Vector3(0.82, -0.42, 0.4), 1.12, "ffe6c4", 0.13, "8fa6cc", 0.42, "a8c6f0"],
	"noite": [Vector3(0.7, -0.35, 0.5), 0.84, "bcd2ff", 0.13, "3f4f8a", 0.55, "ff9a5a"],
	"quente": [Vector3(0.66, -0.36, 0.62), 1.04, "ffd9a0", 0.24, "b98a9a", 0.4, "ffb46a"],
	"terror": [Vector3(0.25, 0.75, 0.55), 0.95, "d8f0c8", 0.08, "4a6a6a", 0.3, "7ab0a8"]}

var r: Rosto
var m := PackedFloat32Array()     ## altura em cada ponto do espaço do rosto
var cor := PackedColorArray()     ## cor da pele em cada ponto; no alfa, o brilho
var larg := PackedFloat32Array()  ## meia largura do rosto em cada linha
var pelo := PackedFloat32Array()  ## quanto o cabelo rente cobre o couro em cada ponto, posto pelo penteado
var pelo_cor := Color.BLACK


func _init(rosto: Rosto) -> void:
	r = rosto
	_esculpe()
	_silhueta()
	r = null                      # quem guarda a escultura é o rosto: se ela guardasse o rosto de volta, nenhum dos dois sairia da memória


## O perfil do lado de lá num rosto virado: arcada, órbita, maçã, boca e queixo aparecem no contorno. Um ponto por linha do molde.
var longe := PackedVector2Array()


func _silhueta() -> void:
	if absf(r.sy) < 0.06: return
	var d := signf(r.sy)
	var xs := PackedFloat32Array(); xs.resize(NY)
	var za := PackedFloat32Array(); za.resize(NY)
	for j in NY:
		var melhor := -9.0
		for i in range(4, NX):
			var x := _xs[i] * larg[j]
			var z := m[j * NX + i]
			var v := x * r.cy + z * absf(r.sy)
			if v > melhor:
				melhor = v
				za[j] = z * r.cy - x * absf(r.sy)
		xs[j] = melhor
	for volta in 3:                                            # o contorno não treme com os poros nem com as rugas
		for j in range(1, NY - 1): xs[j] = xs[j] * 0.5 + (xs[j - 1] + xs[j + 1]) * 0.25
		for j in range(1, NY - 1): za[j] = za[j] * 0.5 + (za[j - 1] + za[j + 1]) * 0.25
	longe.resize(NY)
	for j in NY: longe[j] = Vector2(xs[j] * d, r._y(-1.0 + 2.0 * j / (NY - 1.0)) * r.cp - za[j] * r.sp)


func borda_longe(y: float) -> Vector2:
	var q := clampf((y + 1.0) * 0.5, 0.0, 0.99999) * (NY - 1.0)
	return longe[int(q)].lerp(longe[int(q) + 1], q - int(q))


static func _g(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var a := (x - cx) / rx
	var b := (y - cy) / ry
	var q := a * a + b * b
	return exp(-q) if q < 14.0 else 0.0


## Coluna do molde -> fração da meia largura. As colunas se apertam perto da borda, onde a cabeça vira depressa.
static func _faz_colunas() -> PackedFloat32Array:
	var t := PackedFloat32Array()
	for i in NX:
		var u := float(i) / (NX - 1.0)
		t.append(1.25 * u - 0.25 * u * u * u)
	return t


static var _xs := _faz_colunas()


## O caminho de volta: fração da meia largura -> coluna.
static func _col(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	var u := t / 1.25
	for k in 3: u += (t - 1.25 * u + 0.25 * u * u * u) / (1.25 - 0.75 * u * u)
	return u * (NX - 1.0)


static func _ombro(v: float) -> float:
	return v if v < 0.7 else 0.7 + 0.29 * (1.0 - exp(-(v - 0.7) / 0.29))


## Soma um volume oval, só na janela em que ele existe. Perto do meio do rosto o gêmeo do outro lado também conta.
func _bolha(cx: float, cy: float, rx: float, ry: float, alto: float, giro := 0.0) -> void:
	if absf(alto) < 0.0005: return
	var co := cos(giro)
	var se := sin(giro)
	var ax := 2.35 * sqrt(rx * rx * co * co + ry * ry * se * se)
	var ay := 2.35 * sqrt(rx * rx * se * se + ry * ry * co * co)
	var j0 := maxi(int((cy - ay + 1.0) * 0.5 * (NY - 1)), 0)
	var j1 := mini(int((cy + ay + 1.0) * 0.5 * (NY - 1)) + 1, NY - 1)
	for lado in ([1.0, -1.0] if cx > 0.0 and cx < ax else [1.0]):
		var c: float = cx * lado
		var s: float = se * lado
		for j in range(j0, j1 + 1):
			var y := -1.0 + 2.0 * j / (NY - 1.0) - cy
			var pw := larg[j]
			if c + ax < 0.0: continue
			var i0 := int(_col((c - ax) / pw))
			var i1 := mini(int(_col((c + ax) / pw)) + 1, NX - 1)
			var o := j * NX
			for i in range(i0, i1 + 1):
				var x := _xs[i] * pw - c
				var a := (x * co + y * s) / rx
				var b := (y * co - x * s) / ry
				var q := a * a + b * b
				if q < 5.6: m[o + i] += alto * (exp(-q) - 0.0037)


## Vinco (alto negativo) ou cordão (positivo) ao longo de uma linha. A largura afina nas pontas.
func _sulco(p: PackedVector2Array, w: float, alto: float) -> void:
	if absf(alto) < 0.0006: return
	var c := Rect2(p[0], Vector2.ZERO)
	for v in p: c = c.expand(v)
	c = c.grow(w * 2.4)
	var j0 := maxi(int((c.position.y + 1.0) * 0.5 * (NY - 1)), 0)
	var j1 := mini(int((c.end.y + 1.0) * 0.5 * (NY - 1)) + 1, NY - 1)
	var n := p.size() - 1
	for j in range(j0, j1 + 1):
		var y := -1.0 + 2.0 * j / (NY - 1.0)
		var pw := larg[j]
		var i0 := int(_col(c.position.x / pw))
		var i1 := mini(int(_col(c.end.x / pw)) + 1, NX - 1)
		var o := j * NX
		for i in range(i0, i1 + 1):
			var v := Vector2(_xs[i] * pw, y)
			var perto := 9.0
			var t := 0.0
			for k in n:
				var ab := p[k + 1] - p[k]
				var u := clampf((v - p[k]).dot(ab) / maxf(ab.length_squared(), 0.00001), 0.0, 1.0)
				var d := (v - p[k] - ab * u).length_squared()
				if d < perto:
					perto = d
					t = (k + u) / n
			var ww := w * (0.55 + 0.45 * sin(PI * clampf(t, 0.04, 0.96)))
			var q := perto / (ww * ww)
			if q < 5.6: m[o + i] += alto * (0.35 + 0.65 * sin(PI * clampf(t, 0.06, 0.94))) * exp(-q)


func _esculpe() -> void:
	var p := r.p
	var ex := r.ex
	var masc := 1.0 - r.fem
	var ny := r.nariz_y
	var nw := r.nariz_w
	var by := r.boca_y
	var ox := r.olho_x
	var v := r.velho
	var gd := r.gord
	var ido: float = p.get("idoso", 0.0)
	var cri: float = p.get("crianca", 0.0)
	var sor := maxf(ex.get("sorriso", 0.0), 0.0)
	var cenho := maxf(ex.get("cenho", 0.0), 0.0)
	var espanto := maxf(ex.get("sobr", 0.0), 0.0)
	var abre: float = ex.get("abre", 0.0)
	var magro := clampf(0.35 - gd, 0.0, 0.9) * (1.0 - cri)
	var cheio := maxf(gd, 0.0)
	m.resize(NX * NY)
	larg.resize(NY)
	# Volume de base: a testa é redonda, o meio do rosto é mais chapado e vira depressa para o lado, o queixo fecha para baixo.
	for j in NY:
		var y := -1.0 + 2.0 * j / (NY - 1.0)
		var w := maxf(r.meia(y), 0.05)
		larg[j] = w
		var zc := Rosto.frente(y)
		var e := 2.15 + (0.55 + 0.25 * masc) * exp(-pow((y - 0.25) / 0.42, 2.0))
		for i in NX:
			m[j * NX + i] = zc * sqrt(1.0 - pow(_xs[i], e))
	_nariz(ny, nw, masc, cri)
	# Testa e têmporas
	_bolha(0.23, -0.47, 0.2, 0.15, 0.02 + 0.01 * r.fem)
	_bolha(0.0, -0.33, 0.3, 0.06, -0.003 - 0.008 * masc)                          # o degrau entre a testa e a arcada
	_bolha(r.meia(-0.26) * 0.97, -0.27, 0.12, 0.19, -0.03 - 0.035 * ido - 0.02 * magro)
	# Arcada, órbita e pálpebras
	var fundo: float = p.olho_fundo
	_bolha(ox - 0.05, -0.205, 0.17, 0.05, 0.02 + 0.026 * masc + 0.012 * fundo - 0.012 * cri, 0.12)
	_bolha(ox + 0.14, -0.15, 0.08, 0.06, 0.014 + 0.012 * masc, 0.5)
	_bolha(0.0, -0.2, 0.085, 0.06, 0.012 * masc + 0.006)
	_bolha(ox - 0.02, -0.088, 0.17, 0.062, -0.05 - 0.024 * fundo - 0.012 * v - 0.02 * ido + 0.022 * maxf(-float(p.palpebra), 0.0) + 0.02 * cri)
	_bolha(0.125, -0.045, 0.055, 0.085, -0.05 - 0.012 * fundo)                       # canto de dentro, junto da raiz do nariz
	_bolha(ox + 0.005, 0.0, 0.135, 0.088, 0.062)                                      # o globo do olho empurra as pálpebras
	_bolha(ox + 0.005, 0.066, 0.115, 0.03, 0.01 + 0.012 * sor)
	_bolha(ox - 0.05, 0.13, 0.13, 0.036, -0.012 * (1.0 - 0.55 * r.fem) - 0.03 * v - 0.014 * float(p.get("bolsa", 0.0)), 0.28)
	_bolha(ox - 0.01, 0.085, 0.105, 0.034, 0.012 * v + 0.022 * float(p.get("bolsa", 0.0)))
	# Maçã, bochecha e a cova embaixo dela
	_bolha(0.41, 0.17, 0.17, 0.1, 0.034 + 0.03 * p.zigoma - 0.012 * cheio, -0.32)
	_bolha(0.32, 0.29 - 0.04 * sor, 0.13, 0.115, 0.014 + 0.05 * sor + 0.026 * cheio + 0.02 * p.bochecha + 0.034 * cri)
	_bolha(0.45, 0.48 - 0.04 * ido, 0.12, 0.17, -0.05 * magro - 0.018 * v - 0.045 * ido + 0.03 * cheio, -0.25)
	_bolha(r.meia(0.55) * 0.86, 0.55, 0.085, 0.16, 0.018 * masc + 0.02 * p.mandibula + 0.012 * cheio, 0.2)
	# Do nariz à boca
	var sul: float = 0.014 + 0.028 * v + 0.022 * ido + 0.034 * sor + 0.014 * float(p.get("sulco", 0.0)) + 0.01 * cheio
	sul *= 1.0 - 0.38 * r.fem * (1.0 - clampf(v, 0.0, 1.0))
	_sulco(PackedVector2Array([Vector2(nw * 0.98, ny - 0.085), Vector2(nw + 0.05 + 0.02 * sor, ny + 0.03), Vector2(0.265 + 0.03 * sor, by - 0.075), Vector2(0.292 + 0.03 * sor, by + 0.03 + 0.05 * v)]), 0.036, -sul * (1.0 - 0.75 * cri))
	_bolha(0.0, by - 0.01, 0.25, 0.16, 0.036)                                         # arcada dos dentes
	_bolha(0.034, by - 0.115, 0.017, 0.055, 0.008)                                    # as duas quinas do filtro
	_bolha(0.0, by - 0.115, 0.019, 0.055, -0.013)
	# Lábios
	var bw: float = r.boca_w
	var sup: float = r.labio_s
	var inf: float = r.labio_i
	var ab: float = r.boca_ab
	_bolha(0.0, by - sup * 0.45, 0.05, sup * 0.62, 0.02)
	_bolha(bw * 0.42, by - sup * 0.42, bw * 0.38, sup * 0.55, 0.021)
	_bolha(bw * 0.27, by + ab + inf * 0.5, bw * 0.4, inf * 0.52, 0.034)
	_bolha(0.0, by + ab * 0.5, bw * 0.95, 0.014 + ab * 0.5, -0.026)
	_bolha(bw * 1.05, by - r.boca_canto + 0.006, 0.034, 0.045, -0.022 - 0.014 * sor)
	_bolha(0.0, by + ab + inf + 0.042, 0.13, 0.034, -0.032)
	# Queixo
	_bolha(0.0, 0.855, 0.15 + 0.035 * p.queixo_larg + 0.025 * masc - 0.03 * float(p.get("queixo_ponta", 0.0)), 0.085, 0.05 + 0.014 * p.queixo_larg)
	if masc > 0.5: _bolha(0.085, 0.89, 0.06, 0.055, 0.012 + 0.008 * p.queixo_larg)
	_bolha(0.0, 0.89, 0.017, 0.06, -0.034 * float(p.get("furo", 0.0)))
	_bolha(0.36, by + 0.005, 0.028, 0.05, -0.03 * float(p.get("covinha", 0.0)) * clampf(0.3 + sor, 0.0, 1.0))
	# O tempo: papada do maxilar, marionete, testa e pés de galinha
	_bolha(0.37, 0.77, 0.1, 0.085, 0.03 * ido + 0.016 * maxf(v - 0.3, 0.0) + 0.02 * cheio)
	_sulco(PackedVector2Array([Vector2(0.255, by + 0.06), Vector2(0.285, by + 0.16), Vector2(0.262, by + 0.26)]), 0.026, -0.02 * maxf(v - 0.3, 0.0) - 0.024 * ido)
	var testa := clampf(v * 0.7 - 0.12 + espanto * 0.4, 0.0, 0.9) * (1.0 - cri)
	if testa > 0.05:
		for k in 3:
			var y := -0.34 - 0.088 * k
			_sulco(PackedVector2Array([Vector2(0.0, y + 0.006), Vector2(0.2, y - 0.012 - 0.03 * espanto), Vector2(0.37 - 0.04 * k, y + 0.022)]), 0.021, -0.013 * testa * (1.0 - 0.16 * k))
	if cenho + v * 0.6 > 0.32:
		_sulco(PackedVector2Array([Vector2(0.052, -0.265), Vector2(0.056, -0.19), Vector2(0.044, -0.125)]), 0.02, -0.016 * clampf(cenho + 0.5 * v - 0.12, 0.0, 1.0))
		_bolha(0.095, -0.2, 0.04, 0.05, 0.014 * cenho)
	if v > 0.3 or sor > 0.55:
		for k in 3: _sulco(PackedVector2Array([Vector2(ox + 0.18, 0.0 + (k - 1) * 0.02), Vector2(ox + 0.235, (k - 1) * 0.05), Vector2(ox + 0.29, 0.01 + (k - 1) * 0.095)]), 0.016, -0.011 * clampf(v + 0.35 * sor - 0.3, 0.0, 1.0))
	if ido > 0.2:
		for k in 3: _sulco(PackedVector2Array([Vector2(0.38 + k * 0.055, 0.34), Vector2(0.4 + k * 0.05, 0.5), Vector2(0.37 + k * 0.045, 0.68)]), 0.02, -0.012 * ido)
	if abre > 0.3: _bolha(0.3, by, 0.05, 0.15, -0.02 * abre)
	# A pele nunca é lisa: ondas miúdas, iguais para a mesma pessoa
	var gr := 0.0016 + 0.0022 * v + 0.002 * ido
	var des := int(p.semente) % 997
	for i in m.size(): m[i] += gr * _ruido[(i * 7 + des) % 4096] if i % NX < NX - 8 else 0.0


## O nariz sai de um dorso com as duas paredes, a bolinha da ponta, as asas com o seu sulco e o plano de baixo, que fica na sombra.
func _nariz(ny: float, nw: float, masc: float, cri: float) -> void:
	var p := r.p
	var ar: float = 0.02 * p.nariz_arreb
	var ponta: float = p.nariz_ponta
	var curva: float = p.get("nariz_curva", 0.0)
	var yp := ny - 0.078 - ar
	var alto: float = 0.175 + 0.022 * ponta + 0.014 * masc - 0.045 * cri
	var raiz: float = 0.03 + 0.024 * p.nariz_ponte + 0.008 * masc
	var pw: float = 0.05 + 0.011 * p.nariz_ponte + 0.005 * masc
	var j0 := maxi(int((-0.26 + 1.0) * 0.5 * (NY - 1)), 0)
	var j1 := mini(int((ny + 0.1 + 1.0) * 0.5 * (NY - 1)) + 1, NY - 1)
	for j in range(j0, j1 + 1):
		var y := -1.0 + 2.0 * j / (NY - 1.0)
		var t := clampf((y + 0.13) / (yp + 0.13), 0.0, 1.0)
		var h := lerpf(raiz, alto, pow(t, 1.2)) + 0.032 * curva * exp(-pow((t - 0.42) / 0.24, 2.0))
		h *= smoothstep(-0.25, -0.07, y) * (1.0 - smoothstep(yp + 0.012, ny + 0.055 - ar, y))
		if h < 0.0005: continue
		var pt := lerpf(pw, pw + 0.02 + 0.008 * ponta, t)
		var pl := larg[j]
		for i in mini(int(_col(pt * 5.6 / pl)) + 1, NX):
			var x := _xs[i] * pl
			var a := x / pt
			var b := x / (pt * 2.25)
			m[j * NX + i] += h * (0.6 * exp(-pow(a, 2.4) * 0.8) + 0.4 * exp(-b * b))
	_bolha(0.0, yp + 0.008, 0.074 + 0.01 * ponta, 0.07, 0.04 + 0.02 * ponta)
	if float(p.get("nariz_fenda", 0.0)) > 0.0: _bolha(0.0, yp + 0.005, 0.012, 0.05, -0.02 * float(p.nariz_fenda))
	_bolha(nw * 0.73, ny - 0.048, 0.05 + 0.012 * p.nariz_larg, 0.052, 0.078)            # asa
	_sulco(PackedVector2Array([Vector2(nw * 0.72, ny - 0.135), Vector2(nw * 1.04, ny - 0.1), Vector2(nw * 1.13, ny - 0.04), Vector2(nw * 1.0, ny + 0.015)]), 0.02, -0.03)
	_bolha(nw * 0.5, ny - 0.105, 0.035, 0.03, -0.012)                                  # separa a ponta da asa
	_bolha(nw * 0.45, ny + 0.004 - ar * 0.4, 0.04, 0.018, -0.045)                      # narina
	_bolha(0.0, ny + 0.004, 0.02, 0.028, 0.02)                                         # columela
	_bolha(0.13, 0.12, 0.05, 0.12, -0.012)                                             # parede do nariz encontra a bochecha


static var _ruido := _faz_ruido()


## Ruído macio de 64 x 64, pronto desde a carga porque várias threads leem ao mesmo tempo.
static func _faz_ruido() -> PackedFloat32Array:
	var rn := RandomNumberGenerator.new()
	rn.seed = 97
	var v := PackedFloat32Array(); v.resize(4096)
	for i in 4096: v[i] = rn.randf_range(-1.0, 1.0)
	v = _alisa(v, 64, 64)
	var fraco := _alisa(_alisa(_alisa(v, 64, 64), 64, 64), 64, 64)
	for i in 4096: v[i] = v[i] * 1.1 + fraco[i] * 2.4
	return v


## A cor de cada ponto: sangue nas maçãs, no nariz e no queixo, testa mais amarela, olheira, barba feita, lábios. No alfa vai o brilho.
func _tinge() -> void:
	var p := r.p
	var pele := r.pele
	var escura: float = clampf(float(p.pele), 0.0, 1.0)
	var ver := Color(0.86, 0.34, 0.27).lerp(Fisico.sombra(pele, 0.5), 0.2 + escura * 0.65)
	var ama := Color(pele.r * 1.0, pele.g * 0.985, pele.b * 0.9)
	var olheira := Fisico.sombra(pele, 0.75).lerp(Color("5c4658"), 0.32 * (1.0 - escura))
	var barba_az := Fisico.cor_cabelo(p).lerp(Color("4a4f5c"), 0.45)
	var fio: float = 0.0 if r.fem > 0.5 else (0.2 if p.get("barba", "") == "" else 0.34)
	fio *= clampf((float(p.idade) - 17.0) / 10.0, 0.0, 1.0) * (1.0 - 0.6 * float(p.get("gris", 0.0)))
	var ido: float = p.get("idoso", 0.0)
	var cansa: float = 0.12 * (1.0 - 0.8 * p.get("crianca", 0.0)) + 0.26 * r.velho + 0.12 * ido + 0.25 * float(p.get("olheira", 0.0)) + 0.1 * escura
	var cora := 1.0 + 0.35 * r.fem - 0.45 * escura
	var brilho := float(p.get("brilho", 1.0))
	var ny := r.nariz_y
	var by := r.boca_y
	var ox := r.olho_x
	var lab := r.labio
	var firme: float = r.labio_forca
	var des := int(p.semente) % 613
	cor.resize(NX * NY)
	for j in NY:
		var y := -1.0 + 2.0 * j / (NY - 1.0)
		var pw := larg[j]
		var na_boca := absf(y - by - r.boca_ab * 0.5) < r.boca_ab + 0.16
		for i in NX:
			var x := _xs[i] * pw
			var rd := _ruido[(i / 2 + (j / 2) * 64 + des) % 4096]
			var c := pele.lerp(ama, 0.4 * smoothstep(-0.12, -0.45, y))
			var sang := 0.26 * _g(x, y, 0.39, 0.25, 0.2, 0.15) + 0.0
			if y > -0.1:
				sang += 0.26 * _g(x, y, 0.0, ny - 0.06, 0.1, 0.085) + 0.16 * _g(x, y, r.nariz_w * 0.8, ny - 0.02, 0.06, 0.06) + 0.1 * _g(x, y, 0.0, 0.86, 0.19, 0.1)
			sang += 0.05 * rd * (1.0 + ido * 2.4)
			c = c.lerp(ver, clampf(sang * cora, 0.0, 0.42))
			if y > -0.22 and y < 0.26:
				c = c.lerp(olheira, clampf(cansa * (_g(x, y, ox - 0.035, 0.105, 0.14, 0.05) + 0.85 * _g(x, y, ox - 0.01, -0.06, 0.16, 0.055) + 0.6 * _g(x, y, 0.13, 0.0, 0.05, 0.07)), 0.0, 0.7))
			if ido > 0.0: c = c.lerp(ver, clampf(ido * (0.03 + 0.05 * rd + 0.12 * _g(x, y, 0.36, 0.27, 0.16, 0.1) + 0.12 * _g(x, y, 0.06, ny - 0.03, 0.09, 0.07)), 0.0, 0.3))
			if fio > 0.0 and y > 0.25:
				var zona := smoothstep(0.42, 0.6, y + 0.24 * smoothstep(0.34, 0.6, x)) * (1.0 - 0.8 * _g(x, y, 0.0, by + 0.01, 0.2, 0.085)) + 0.8 * _g(x, y, 0.0, by - 0.1, 0.21, 0.045)
				c = c.lerp(barba_az, fio * clampf(zona * (1.0 + 0.12 * rd), 0.0, 1.0))
			var b := 0.42 + 0.75 * _g(x, y, 0.0, 0.05, 0.2, 0.62) + 0.45 * _g(x, y, 0.41, 0.12, 0.19, 0.12) + 0.35 * _g(x, y, 0.0, -0.45, 0.32, 0.2)
			if na_boca:
				var q := r.na_boca(x, y)          # 0 fora, 1 no meio do lábio, com a borda macia
				if q > 0.0:
					c = c.lerp(lab, q * firme)
					b = lerpf(b, 1.15, q)
			if pelo.size():
				var k := pelo[j * NX + i]
				if k > 0.0:
					k = minf(k * (1.0 + 0.22 * rd), 1.0)
					c = c.lerp(pelo_cor, k)
					b *= 1.0 - 0.7 * k
			cor[j * NX + i] = Color(c.r, c.g, c.b, b * brilho * (1.0 + 0.16 * rd) * (1.0 - 0.55 * smoothstep(0.62, 0.95, y)))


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


static func _alisa_cor(v: PackedColorArray, w: int, h: int) -> PackedColorArray:
	var t := v.duplicate()
	for j in h:
		for i in range(j * w + 1, j * w + w - 1):
			t[i] = (v[i - 1] + v[i + 1]) * 0.25 + v[i] * 0.5
	var s := t.duplicate()
	for i in range(w, w * (h - 1)):
		s[i] = (t[i - w] + t[i + w]) * 0.25 + t[i] * 0.5
	return s


## Desfoque largo: encolhe pela média, alisa na grade pequena e amplia em curva. Sem bloco e sem repique na borda.
static func _borra(v: PackedFloat32Array, w: int, h: int, vezes: int, passadas := 1) -> PackedFloat32Array:
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RF, v.to_byte_array())
	for i in vezes: im.shrink_x2()
	var pw := im.get_width()
	var ph := im.get_height()
	var q := im.get_data().to_float32_array()
	for i in passadas: q = _alisa(q, pw, ph)
	im = Image.create_from_data(pw, ph, false, Image.FORMAT_RF, q.to_byte_array())
	im.resize(w, h, Image.INTERPOLATE_CUBIC)
	return im.get_data().to_float32_array()


static func _borra_cor(v: PackedColorArray, w: int, h: int, vezes: int) -> PackedColorArray:
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, v.to_byte_array())
	for i in vezes: im.shrink_x2()
	var pw := im.get_width()
	var ph := im.get_height()
	var q := im.get_data().to_float32_array()
	var c := PackedColorArray(); c.resize(pw * ph)
	for i in pw * ph: c[i] = Color(q[i * 4], q[i * 4 + 1], q[i * 4 + 2], 1.0)
	c = _alisa_cor(c, pw, ph)
	im = Image.create_from_data(pw, ph, false, Image.FORMAT_RGBAF, c.to_byte_array())
	im.resize(w, h, Image.INTERPOLATE_CUBIC)
	q = im.get_data().to_float32_array()
	var s := PackedColorArray(); s.resize(w * h)
	for i in w * h: s[i] = Color(q[i * 4], q[i * 4 + 1], q[i * 4 + 2], 1.0)
	return s


static var _poro: Image
static var _tranca := Mutex.new()


## Poros e variação miúda da pele, iguais para todos e misturados por cima. O grão também esconde degraus de cor.
static func poros() -> Image:
	_tranca.lock()
	if _poro == null:
		var rn := RandomNumberGenerator.new()
		rn.seed = 41
		var w := 552
		var h := 672
		var v := PackedFloat32Array(); v.resize(w * h)
		for i in v.size(): v[i] = rn.randf_range(-0.55, 0.55)
		for k in 7400:                                              # poro: ponto escuro com a borda clara do lado da luz
			var x := rn.randi_range(1, w - 3)
			var y := rn.randi_range(1, h - 3)
			var f := rn.randf_range(0.5, 1.3)
			v[y * w + x] -= f
			v[y * w + x + 1] -= f * 0.6
			v[(y + 1) * w + x + 1] += f * 0.7
		v = _alisa(v, w, h)
		var b := PackedByteArray(); b.resize(w * h * 4)
		for i in v.size():
			var a := clampf(absf(v[i]) * 0.17, 0.0, 0.14)
			var c := 255 if v[i] > 0.0 else 30
			b[i * 4] = c if v[i] > 0.0 else 70
			b[i * 4 + 1] = int(c * 0.92) if v[i] > 0.0 else 12
			b[i * 4 + 2] = int(c * 0.86) if v[i] > 0.0 else 8
			b[i * 4 + 3] = int(a * 255.0)
		_poro = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)
	_tranca.unlock()
	return _poro


## Quanto cada ponto fica encoberto pelo que está entre ele e a luz. Uma varredura só, a partir do lado da luz, leva o topo da
## sombra de vizinho em vizinho: custa o mesmo para sombra curta ou comprida.
static func _sombras(zs: PackedFloat32Array, w: int, h: int, passo: float, lp: Vector3, tampa := PackedFloat32Array()) -> PackedFloat32Array:
	var s := PackedFloat32Array(); s.resize(w * h)
	var t := zs.duplicate()                                   # altura da sombra que chega a cada ponto
	if tampa.size() == w * h:                                 # o cabelo faz sombra na testa e no rosto sem fazer parte da pele
		for q in w * h: if tampa[q] > t[q]: t[q] = tampa[q]
	if absf(lp.x) >= absf(lp.y):
		var sx := 1 if lp.x > 0.0 else -1
		var dy := lp.y / absf(lp.x)
		var dz := lp.z / absf(lp.x) * passo
		for c in range(1, w):
			var i := w - 1 - c if sx > 0 else c
			for j in h:
				var fy := clampf(j + dy, 0.0, h - 1.001)
				var k := int(fy)
				fy -= k
				var o := k * w + i + sx
				var v := t[o] + (t[o + w] - t[o]) * fy - dz
				var q := j * w + i
				s[q] = v - zs[q]
				if v > t[q]: t[q] = v
	else:
		var sy := 1 if lp.y > 0.0 else -1
		var dx := lp.x / absf(lp.y)
		var dz := lp.z / absf(lp.y) * passo
		for c in range(1, h):
			var j := h - 1 - c if sy > 0 else c
			for i in w:
				var fx := clampf(i + dx, 0.0, w - 1.001)
				var k := int(fx)
				fx -= k
				var o := (j + sy) * w + k
				var v := t[o] + (t[o + 1] - t[o]) * fx - dz
				var q := j * w + i
				s[q] = v - zs[q]
				if v > t[q]: t[q] = v
	return s


## Ilumina uma superfície: alturas zs, cor da pele al (r, g, b por ponto) e brilho br por ponto. a0 e a1 são o começo e o fim
## da superfície em cada linha; fora deles a cor da borda se repete, para o recorte vetorial nunca pegar um degrau.
static func ilumina(zs: PackedFloat32Array, w: int, h: int, passo: float, al: PackedFloat32Array, br: PackedFloat32Array, a0: PackedInt32Array, a1: PackedInt32Array, cena: String, lado: float, escuro: float) -> Image:
	var c := PackedColorArray(); c.resize(w * h)
	for q in w * h: c[q] = Color(al[q * 3], al[q * 3 + 1], al[q * 3 + 2], br[q])
	return acende(zs, w, h, passo, c, a0, a1, cena, lado, escuro)


## O mesmo, com a cor e o brilho (no alfa) já juntos em cada ponto.
static func acende(zs: PackedFloat32Array, w: int, h: int, passo: float, pele: PackedColorArray, a0: PackedInt32Array, a1: PackedInt32Array, cena: String, lado: float, escuro: float, vezes := 4, tampa := PackedFloat32Array(), vale := PackedByteArray()) -> Image:
	var c: Array = CENAS.get(cena, CENAS.estudio)
	var lp: Vector3 = Vector3(c[0].x * lado, c[0].y, c[0].z).normalized()
	var fp: float = c[1]
	var cp_ := Color(c[2])
	var ce := Color(c[4]) * float(c[3])
	var cc := Color(c[6]) * float(c[5])
	var lf := Vector3(-0.75 * lado, -0.12, 0.65).normalized()
	var meio := (lp + Vector3(0, 0, 1)).normalized()
	var nivel := maxi(roundi(log(0.055 / passo) / log(2.0)), 1)              # o mesmo raio de desfoque em qualquer malha
	var volta := _borra(zs, w, h, nivel, 2)
	var perto := _alisa(_alisa(zs, w, h), w, h)
	var som_ := _sombras(zs, w, h, passo, lp, tampa)
	for q in w * h: som_[q] = 1.0 - 0.8 * smoothstep(0.004, 0.075, som_[q])
	som_ = _alisa(_alisa(som_, w, h), w, h)
	var lz := PackedColorArray(); lz.resize(w * h)
	var es := PackedFloat32Array(); es.resize(w * h)
	var lim := 1.0 / (passo * 2.0)
	var quente := Color(1.0, 0.42, 0.28) * (0.13 * (1.0 - escuro * 0.55))
	var rebate := Color(1.0, 0.82, 0.68) * 0.2
	var ceu := Color(0.97, 0.99, 1.04) * 0.17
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
			if gt > 0.9:
				var gk := (0.9 + 1.3 * tanh((gt - 0.9) / 1.3)) / gt
				gx *= gk
				gy *= gk
			var nz := 1.0 / sqrt(gx * gx + gy * gy + 1.0)
			var n := Vector3(gx * nz, gy * nz, nz)
			var som := som_[q]
			var z := zs[q]
			var oc := clampf(1.0 - maxf(0.0, volta[q] - z) * 5.2 - maxf(0.0, perto[q] - z) * 20.0, 0.34, 1.0)
			var nl := n.dot(lp)
			var dif := pow(clampf((nl + 0.18) / 1.18, 0.0, 1.0), 1.25) * som * fp
			var fr := 1.0 - nz
			var tras := fr * fr * fr * clampf(-n.x * lado * 1.3 + 0.05, 0.0, 1.0) * clampf(1.0 - n.y * 1.6, 0.0, 1.0) * 3.2
			var term := exp(-pow((nl * som - 0.1) / 0.17, 2.0))
			lz[q] = cp_ * (dif * 1.05) + ce * (clampf(n.dot(lf) * 0.62 + 0.38, 0.0, 1.0) * oc) + ceu * (oc * (0.8 - 0.35 * n.y)) + cc * tras + quente * term + rebate * (clampf(n.y, 0.0, 1.0) * (0.35 + 0.65 * oc))
			var nh := maxf(n.dot(meio), 0.0)
			es[q] = (pow(nh, 14.0) * 0.1 + pow(nh, 58.0) * 0.21) * som * fp * oc * (0.75 + 1.0 * escuro + 1.6 * fr)
		for i in range(0, e): lz[j * w + i] = lz[j * w + e]
		for i in range(f + 1, w): lz[j * w + i] = lz[j * w + f]
	# A luz entra na pele e se espalha, mais no vermelho do que no azul: é o que tira a cara de plástico.
	var es_l := _borra_cor(lz, w, h, maxi(nivel - 1, 1))
	var ks := Color(0.6, 0.34, 0.2, 0.0)
	var kd := Color(0.4, 0.66, 0.8, 0.0)
	var b := PackedColorArray(); b.resize(w * h)
	for j in h:
		var e := maxi(a0[j], 0)
		var f := mini(a1[j], w - 1)
		var o := j * w
		for i in range(e, f + 1):
			var q := o + i
			var pl := pele[q]
			var lu := lz[q] * kd + es_l[q] * ks
			var v := pl * lu
			var fd := clampf(0.82 - lu.g, 0.0, 0.62)          # na sombra a pele fica mais vermelha e saturada, não cinza
			v = Color(v.r * (1.0 + 0.2 * fd), v.g * (1.0 - 0.13 * fd), v.b * (1.0 - 0.3 * fd))
			# Ombro de filme no maior canal: o claro comprime sem perder a cor.
			var mx := maxf(v.r, maxf(v.g, v.b))
			if mx > 0.7: v *= _ombro(mx) / mx
			var x := minf(es[q] * pl.a, 0.8)
			b[q] = Color(v.r + (1.0 - v.r) * x * cp_.r, v.g + (1.0 - v.g) * x * cp_.g, v.b + (1.0 - v.b) * x * cp_.b, 1.0)
		for i in range(0, e): b[o + i] = b[o + e]
		for i in range(f + 1, w): b[o + i] = b[o + f]
	if not vale.is_empty(): _estende(b, vale, w, h, a0, a1)
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, b.to_byte_array())
	im.resize(w * vezes, h * vezes, Image.INTERPOLATE_CUBIC)
	im.convert(Image.FORMAT_RGBA8)
	return im


## Onde o recorte passa do molde (queixo inclinado, contorno medido em foto), a pele continua a cor do ponto de molde mais perto, na direção do meio do rosto.
static func _estende(b: PackedColorArray, vale: PackedByteArray, w: int, h: int, a0: PackedInt32Array, a1: PackedInt32Array) -> void:
	var bom := vale.duplicate()
	for j in h:
		for i in range(maxi(a0[j], 0), mini(a1[j], w - 1) + 1):
			var q := j * w + i
			if vale[q] and ((j > 1 and not (vale[q - w] and vale[q - 2 * w])) or (j < h - 2 and not (vale[q + w] and vale[q + 2 * w]))): bom[q] = 0
	var alvo := Vector2(w * 0.5, (0.35 - AREA.position.y) / AREA.size.y * h)
	var de := b.duplicate()
	for j in h:
		for i in w:
			var q := j * w + i
			if bom[q]: continue
			var v := Vector2(i, j)
			var passo := (alvo - v).normalized() * 0.5
			for k in 60:
				v += passo
				var x := int(v.x)
				var y := int(v.y)
				if x < 0 or y < 0 or x > w - 2 or y > h - 2: continue
				var o := y * w + x
				if bom[o] and bom[o + 1] and bom[o + w] and bom[o + w + 1]:
					b[q] = de[o].lerp(de[o + 1], v.x - x).lerp(de[o + w].lerp(de[o + w + 1], v.x - x), v.y - y)
					break


const OW := 34
const OH := 60


## Molde da orelha vista de lado: a esquerda encosta no rosto. Hélice, anti-hélice em Y, concha, trago, antitrago e lóbulo.
static func _faz_orelha() -> PackedFloat32Array:
	var v := PackedFloat32Array(); v.resize(OW * OH)
	var fios := [[[[0.3, 0.44], [0.2, 0.34], [0.14, 0.2], [0.27, 0.07], [0.5, 0.035], [0.77, 0.09], [0.92, 0.25], [0.95, 0.44], [0.86, 0.62], [0.72, 0.76]], 0.075, 0.105],
		[[[0.47, 0.75], [0.64, 0.64], [0.7, 0.5], [0.66, 0.36], [0.55, 0.2]], 0.075, 0.075], [[[0.66, 0.38], [0.5, 0.3], [0.33, 0.27]], 0.05, 0.05], [[[0.42, 0.76], [0.52, 0.72]], 0.06, 0.05]]
	for j in OH:
		for i in OW:
			var q := Vector2((i + 0.5) / OW, (j + 0.5) / OH)
			var h := 0.1
			for f in fios:
				var perto := 9.0
				for k in f[0].size() - 1:
					var a := Vector2(f[0][k][0], f[0][k][1])
					var ab := Vector2(f[0][k + 1][0], f[0][k + 1][1]) - a
					var u := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
					perto = minf(perto, ((q - a - ab * u) * Vector2(1.0, 1.5)).length())
				h = maxf(h, 0.1 + float(f[2]) * exp(-pow(perto / float(f[1]), 2.0)) * 1.0)
			h -= 0.15 * _g(q.x, q.y, 0.42, 0.53, 0.19, 0.145) + 0.07 * _g(q.x, q.y, 0.3, 0.64, 0.1, 0.07)
			h += 0.08 * _g(q.x, q.y, 0.13, 0.56, 0.085, 0.075) + 0.075 * _g(q.x, q.y, 0.37, 0.9, 0.22, 0.12)
			h += 0.05 * (1.0 - q.x)
			v[j * OW + i] = h
	return _alisa(v, OW, OH)


static var _molde_orelha := _faz_orelha()


## A orelha iluminada. inclina: quanto a aba abre para fora, de 0 (de lado) a 1 (de frente); l: lado do rosto.
static func orelha(r: Rosto, l: float, inclina: float, cena: String) -> Image:
	var zs := _molde_orelha.duplicate()
	var c := PackedColorArray(); c.resize(OW * OH)
	var sangue := Color(0.86, 0.32, 0.25).lerp(Fisico.sombra(r.pele, 0.5), 0.25 + float(r.p.pele) * 0.6)
	var base := r.pele.lerp(sangue, 0.17)
	for j in OH:
		for i in OW:
			var k := j * OW + i
			var fundo := clampf((0.12 - zs[k]) * 5.0, 0.0, 0.6)
			c[k] = Color(base.lerp(Fisico.sombra(base, 1.0), fundo), 0.55)
			zs[k] = zs[k] * 1.15 - inclina * 0.16 * i / OW
	if l < 0.0:
		for j in OH:
			for i in OW / 2:
				var a := j * OW + i
				var b := j * OW + OW - 1 - i
				var z := zs[a]; zs[a] = zs[b]; zs[b] = z
				var t := c[a]; c[a] = c[b]; c[b] = t
	var a0 := PackedInt32Array(); a0.resize(OH); a0.fill(0)
	var a1 := PackedInt32Array(); a1.resize(OH); a1.fill(OW - 1)
	return acende(zs, OW, OH, 0.5 / OH, c, a0, a1, cena, r.luz, clampf(1.0 - r.pele.get_luminance() * 1.25, 0.0, 1.0))


## A pele pintada, no quadro AREA da tela do rosto.
func pinta(rosto: Rosto, cena := "estudio") -> Image:
	r = rosto
	if cor.is_empty(): _tinge()
	var malha: float = r.malha
	var w := roundi(AREA.size.x * malha)
	var h := roundi(AREA.size.y * malha)
	var passo := AREA.size.x / w
	var escuro := clampf(1.0 - r.pele.get_luminance() * 1.25, 0.0, 1.0)
	var a0 := PackedInt32Array(); a0.resize(h); a0.fill(w)
	var a1 := PackedInt32Array(); a1.resize(h); a1.fill(-1)
	# Onde começa e termina o rosto em cada linha, pelo mesmo contorno do recorte.
	var cont := r.contorno()
	for i in cont.size():
		var a := cont[i]
		var b := cont[(i + 1) % cont.size()]
		var n := int(absf(b.y - a.y) / passo * 2.0) + 1
		for k in n + 1:
			var v := a.lerp(b, float(k) / n)
			var j := clampi(int((v.y - AREA.position.y) / passo), 0, h - 1)
			var i_ := (v.x - AREA.position.x) / passo
			a0[j] = mini(a0[j], int(floorf(i_)) - 1)
			a1[j] = maxi(a1[j], int(ceilf(i_)) + 1)
	var topo := 0
	while topo < h - 1 and a1[topo] < a0[topo] + 5: topo += 1
	var fundo := h - 1
	while fundo > 0 and a1[fundo] < a0[fundo] + 5: fundo -= 1
	for j in h:
		if j < topo: a0[j] = a0[topo]; a1[j] = a1[topo]
		if j > fundo: a0[j] = a0[fundo]; a1[j] = a1[fundo]
	# Onde o contorno corre deitado, uma linha pode acabar muito antes da vizinha: o ponto ficaria sem vizinho e sem inclinação.
	var b0 := a0.duplicate()
	var b1 := a1.duplicate()
	for j in range(2, h - 2):
		for k in range(-2, 3):
			b0[j] = mini(b0[j], a0[j + k] + 1)
			b1[j] = maxi(b1[j], a1[j + k] - 1)
	a0 = b0
	a1 = b1
	var z1 := PackedFloat32Array(); z1.resize(w * NY)
	var c1 := PackedColorArray(); c1.resize(w * NY)
	var v1 := PackedByteArray(); v1.resize(w * NY)            # 1 onde há molde de verdade, 0 onde a borda foi esticada
	var vs := PackedByteArray(); vs.resize(w * h)
	_gira(z1, c1, v1, w, passo)
	var zs := PackedFloat32Array(); zs.resize(w * h)
	var al := PackedColorArray(); al.resize(w * h)
	_ergue(z1, c1, v1, zs, al, vs, w, h, passo)
	zs = _alisa(zs, w, h)
	var im := acende(zs, w, h, passo, al, a0, a1, cena, r.luz, escuro, 4, r.tampa, vs)
	im.blend_rect(poros(), Rect2i(0, 0, w * 4, h * 4), Vector2i.ZERO)
	r = null
	return im


## Vira o molde para o lado. Cada linha é percorrida do lado de cá para o de lá: a coluna que cai para trás de outra já passada
## está escondida (a bochecha atrás do nariz) e não é desenhada.
func _gira(z1: PackedFloat32Array, c1: PackedColorArray, v1: PackedByteArray, w: int, passo: float) -> void:
	var cy := r.cy
	var sy := r.sy
	var d := -1 if sy < 0.0 else 1
	var x0 := AREA.position.x + passo * 0.5
	var lateral := PackedVector2Array()                       # da orelha para trás, em fração da largura e da profundidade
	for k in ATRAS:
		var a := (k + 1.0) / ATRAS * PI * 0.48
		lateral.append(Vector2(cos(a), -sin(a)))
	var total := NX * 2 - 1 + ATRAS * 2
	var xa := PackedFloat32Array(); xa.resize(total)
	var za := PackedFloat32Array(); za.resize(total)
	var ca := PackedInt32Array(); ca.resize(total)
	for j in NY:
		var y := -1.0 + 2.0 * j / (NY - 1.0)
		var lg := larg[j]
		var o := j * NX
		var tras_ := lerpf(Rosto.nuca(y), 0.12, smoothstep(0.62, 0.97, y))
		for k in ATRAS:
			var v := lateral[ATRAS - 1 - k]
			xa[k] = -d * lg * v.x; za[k] = tras_ * v.y; ca[k] = o + NX - 1
			v = lateral[k]
			xa[total - ATRAS + k] = d * lg * v.x; za[total - ATRAS + k] = tras_ * v.y; ca[total - ATRAS + k] = o + NX - 1
		for i in NX:
			var x := _xs[i] * lg
			var z := m[o + i]
			var e := ATRAS + NX - 1 - i
			xa[e] = -d * x; za[e] = z; ca[e] = o + i
			e = ATRAS + NX - 1 + i
			xa[e] = d * x; za[e] = z; ca[e] = o + i
		var i := 0 if d > 0 else w - 1
		var l := j * w
		var xp := 0.0
		var zp := 0.0
		var cp_ := Color()
		var cheio := false
		var ini := 0                                          # a borda de cá é o ponto mais para fora: antes dele é nuca, que não se vê
		var menor := 9.0
		for k in ATRAS + 12:
			var x := (xa[k] * cy + za[k] * sy) * d
			if x < menor:
				menor = x
				ini = k
		for k in range(ini, total):
			var x := (xa[k] * cy + za[k] * sy) * d
			if cheio and x <= xp: continue
			var z := za[k] * cy - xa[k] * sy
			var c := cor[ca[k]]
			while i >= 0 and i < w:
				var t := (x0 + i * passo) * d
				if t > x: break
				if not cheio:                                 # antes da borda: a altura despenca e a cor repete
					z1[l + i] = z - (x - t) * 1.4
					c1[l + i] = c
				else:
					var f := (t - xp) / (x - xp)
					z1[l + i] = zp + (z - zp) * f
					c1[l + i] = cp_.lerp(c, f)
					v1[l + i] = 1
				i += d
			cheio = true
			xp = x
			zp = z
			cp_ = c
		while i >= 0 and i < w:
			z1[l + i] = zp - ((x0 + i * passo) * d - xp) * 1.4
			c1[l + i] = cp_
			i += d


## Inclina a cabeça e leva as linhas do molde para as da pintura, com o mesmo cuidado com o que fica escondido.
func _ergue(z1: PackedFloat32Array, c1: PackedColorArray, v1: PackedByteArray, zs: PackedFloat32Array, al: PackedColorArray, vs: PackedByteArray, w: int, h: int, passo: float) -> void:
	var cp := r.cp
	var sp := r.sp
	var d := -1 if sp > 0.0 else 1                             # de cima para baixo, ou ao contrário quando o rosto sobe
	var y0 := AREA.position.y + passo * 0.5
	var ys := PackedFloat32Array(); ys.resize(NY)
	for j in NY: ys[j] = r._y(-1.0 + 2.0 * j / (NY - 1.0)) * cp
	for i in w:
		var j := 0 if d > 0 else h - 1
		var yp := 0.0
		var zp := 0.0
		var cp_ := Color()
		var vp := 0
		var cheio := false
		var ini := 0                                          # como no giro: começa na linha mais para fora, o que vem antes está escondido
		var menor := 99.0
		for n in 30:
			var k := n if d > 0 else NY - 1 - n
			var y := (ys[k] - z1[k * w + i] * sp) * d
			if y < menor:
				menor = y
				ini = n
		for n in range(ini, NY):
			var k := n if d > 0 else NY - 1 - n
			var q := k * w + i
			var z := z1[q]
			var y := (ys[k] - z * sp) * d
			if cheio and y <= yp: continue
			var c := c1[q]
			while j >= 0 and j < h:
				var t := (y0 + j * passo) * d
				if t > y: break
				if not cheio:
					zs[j * w + i] = z - (y - t) * 1.4
					al[j * w + i] = c
				else:
					var f := (t - yp) / (y - yp)
					zs[j * w + i] = zp + (z - zp) * f
					al[j * w + i] = cp_.lerp(c, f)
					vs[j * w + i] = vp & v1[q]
				j += d
			cheio = true
			yp = y
			zp = z
			cp_ = c
			vp = v1[q]
		while j >= 0 and j < h:
			zs[j * w + i] = zp - ((y0 + j * passo) * d - yp) * 1.4
			al[j * w + i] = cp_
			j += d
