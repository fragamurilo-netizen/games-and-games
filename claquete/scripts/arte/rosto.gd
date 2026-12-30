class_name Rosto
extends RefCounted
## Motor de rostos em 2D. A cabeça é um volume de fatias (largura, frente, fundo) projetado no ângulo pedido: a mesma
## pessoa vira o rosto, inclina, muda de expressão e envelhece. Unidade: metade da altura da cabeça; origem entre os olhos.

const FY: Array[float] = [-1.0, -0.985, -0.94, -0.86, -0.74, -0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.56, 0.7, 0.82, 0.92, 0.98, 1.0]
## Larguras médias medidas em fotos (tools/pipeline/medir.py), entre homem e mulher.
const FA: Array[float] = [0.02, 0.148, 0.285, 0.424, 0.54, 0.616, 0.655, 0.662, 0.657, 0.65, 0.625, 0.585, 0.515, 0.42, 0.285, 0.155, 0.03]
const NIVEIS: Array[float] = [-0.45, -0.3, -0.15, 0.0, 0.16, 0.3, 0.45, 0.56, 0.68, 0.8, 0.9, 0.96]   ## alturas do contorno medido em gente real
const FF: Array[float] = [0.0, 0.17, 0.33, 0.48, 0.6, 0.685, 0.745, 0.772, 0.705, 0.7, 0.715, 0.728, 0.705, 0.7, 0.675, 0.62, 0.56]
const FB: Array[float] = [0.0, 0.17, 0.34, 0.52, 0.68, 0.8, 0.875, 0.9, 0.84, 0.6, 0.25, 0.1, 0.08, 0.08, 0.08, 0.08, 0.08]
const NT := 160          ## pontos das tabelas de largura e profundidade, de -1 a 1

var s: Svg
var p: Dictionary
var ex: Dictionary
var a: Array[float] = []
var escultura: Relevo                ## só no desenho fino
var tampa := PackedFloat32Array()    ## altura do cabelo por cima do rosto, na grade da pintura: serve para a sombra
var _ta := PackedFloat32Array()      ## meia largura do rosto em NT alturas, sem quina entre os pontos de FY
var cy := 1.0
var sy := 0.0
var cp := 1.0
var sp := 0.0
var luz := -1.0          ## de onde vem a luz: -1 esquerda de quem olha, 1 direita
var pele: Color
var gord := 0.0
var velho := 0.0
var fem := 0.0
var comp := 1.0          ## alongamento do queixo
var olho_x := 0.285      ## lugar de cada traço, para barba, óculos e rugas acompanharem
var nariz_y := 0.4
var nariz_w := 0.165
var boca_y := 0.6
var boca_w := 0.218      ## medidas da boca: o relevo, a cor e o traço usam as mesmas
var boca_ab := 0.0       ## vão entre os lábios
var boca_canto := 0.0    ## quanto os cantos sobem
var labio_s := 0.05
var labio_i := 0.07
var labio_arco := 1.0
var labio: Color
var labio_forca := 0.6
var fino := true         ## pele esculpida ponto a ponto; desligue em bonecos pequenos
var cena := "estudio"    ## jogo de luzes de Relevo.CENAS
var malha := 72.0        ## pontos por unidade na conta da pele; retrato pequeno pede menos
var rng := RandomNumberGenerator.new()


func _init(folha: Svg, ficha: Dictionary, op := {}) -> void:
	s = folha
	p = ficha if ficha.has("idade") else Fisico.em(ficha, op.get("idade", 32.0))
	var e = op.get("expr", "neutro")
	ex = Fisico.EXPRESSOES.get(e, {}) if e is String else e
	var ang := deg_to_rad(giro(p, op))
	cy = cos(ang); sy = sin(ang)
	ang = deg_to_rad(clampf(float(op.get("ergue", float(p.get("ergue", 0.0)) * 0.45)), -7.0, 9.0))      # a inclinação medida em foto é incerta: vale pela metade
	cp = cos(ang); sp = sin(ang)
	luz = op.get("luz", -1.0)
	fino = op.get("fino", true)
	cena = op.get("cena", "estudio")
	malha = op.get("malha", 72.0)
	pele = Fisico.cor_pele(p)
	gord = Fisico.gordura(p)
	velho = p.velho
	fem = p.get("fem_rosto", p.fem)
	rng.seed = int(p.semente)
	var masc := 1.0 - fem
	comp = 1.0 + 0.05 * p.queixo_alt + 0.025 * (masc - 0.5)
	var cri: float = p.get("crianca", 0.0)
	var ido: float = p.get("idoso", 0.0)
	comp -= 0.07 * cri
	olho_x = 0.28 + 0.01 * fem + 0.026 * p.olho_dist
	nariz_y = 0.4 + 0.032 * p.nariz_comp + 0.012 * velho + 0.014 * ido - 0.02 * cri
	nariz_w = 0.16 * (1.0 + 0.16 * p.nariz_larg + 0.05 * (1.0 - fem) + 0.05 * velho + 0.07 * ido - 0.1 * cri + 0.05 * maxf(gord, 0.0))
	boca_y = 0.605 + 0.026 * p.boca_alt - 0.028 * cri + 0.008 * ido
	var sor := maxf(ex.get("sorriso", 0.0), 0.0)
	var abre: float = ex.get("abre", 0.0)
	boca_w = 0.218 * (1.0 + 0.13 * p.boca_larg) * (1.0 + 0.2 * sor - 0.12 * abre * float(sor < 0.3))
	labio_s = 0.052 * (1.0 + 0.45 * p.labio_sup + 0.16 * fem - 0.42 * velho) * (1.0 - 0.3 * sor)
	labio_i = 0.073 * (1.0 + 0.42 * p.labio_inf + 0.14 * fem - 0.32 * velho) * (1.0 - 0.2 * sor)
	labio_arco = 1.0 + 0.6 * p.labio_arco
	boca_ab = 0.2 * abre + (0.056 * smoothstep(0.5, 0.9, sor) if abre == 0.0 else 0.0)
	boca_canto = 0.055 * float(ex.get("sorriso", 0.0)) - 0.001 + 0.012 * float(p.get("boca_canto", 0.0))
	var bat: float = clampf(p.batom, 0.0, 1.0)
	labio = pele.lerp(Color(0.66, 0.24, 0.22).lerp(Color(0.42, 0.2, 0.18), float(p.pele) * 0.8), 0.4 + 0.1 * fem).darkened(0.03 + 0.08 * p.pele)
	labio = labio.lerp(Color(p.get("batom_cor", "a8323c")), bat * 0.8)
	labio_forca = lerpf(0.72, 0.95, bat)
	var medido: Array = p.get("contorno", [])
	var ponta: float = p.get("queixo_ponta", 0.0)
	for i in FY.size():
		var y := FY[i]
		if medido.size() == NIVEIS.size():
			a.append(_medido(medido, i) + (_sino(y, 0.7, 0.15) * 0.03 * maxf(0.0, velho - 0.4) + _idade(y, ido) if FY[i] < 0.99 else 0.0))
			continue
		var w: float = FA[i] * (1.0 + 0.07 * p.cab_larg)
		w *= 1.0 + 0.06 * p.testa_larg * smoothstep(-0.05, -0.5, y)
		w += _sino(y, 0.16, 0.16) * 0.035 * p.zigoma
		w += _sino(y, 0.45, 0.2) * (0.05 * p.bochecha + 0.075 * gord + 0.02 * p.jovem)
		w += _sino(y, 0.68, 0.15) * (0.075 * p.mandibula + 0.05 * (masc - 0.5) - 0.028 * fem + 0.05 * maxf(gord, 0.0) + 0.04 * velho)
		w += _sino(y, 0.9, 0.09) * (0.06 * p.queixo_larg - 0.04 * ponta + 0.055 * (masc - 0.5) - 0.034 * fem + 0.03 * maxf(gord, 0.0))
		w += _idade(y, ido)
		if cri > 0.0: w = lerpf(w, INFANTIL[i] * (1.0 + 0.05 * p.cab_larg + 0.04 * float(p.bochecha) * _sino(y, 0.45, 0.25)), cri * 0.85)
		a.append(w if i > 0 and i < FY.size() - 1 else FA[i])
	_arredonda()
	_ta = tabela(a)
	if fino: escultura = Relevo.new(self)


## Contorno redondo de criança, nas mesmas alturas de FY.
const INFANTIL: Array[float] = [0.02, 0.155, 0.3, 0.445, 0.565, 0.645, 0.682, 0.69, 0.685, 0.68, 0.655, 0.6, 0.515, 0.4, 0.265, 0.145, 0.03]


## O que a velhice faz com o contorno: têmpora e bochecha afundam, a pele da mandíbula desce.
static func _idade(y: float, ido: float) -> float:
	return ido * (0.055 * _sino(y, 0.76, 0.1) - 0.022 * _sino(y, -0.28, 0.17) - 0.026 * _sino(y, 0.4, 0.16))


## Giro pedido pela cena ou, na falta dele, o da foto de onde vieram as medidas.
static func giro(ficha: Dictionary, op: Dictionary) -> float:
	var v := float(ficha.get("vira", 0.0))
	if not op.has("vira"): return v
	if not ficha.has("mechas") or op.get("fino", true): return float(op.vira)      # o cabelo de mechas gira com a cabeça
	return absf(v) * (signf(float(op.vira)) if float(op.vira) != 0.0 else signf(v))   # no boneco miúdo o cabelo medido só existe naquele ângulo: no máximo espelha


## Contorno medido, com o crânio completado por cima da linha do cabelo.
func _medido(m: Array, i: int) -> float:
	var y := FY[i]
	if y < -0.2:
		return FA[i] * lerpf(1.0, float(m[2]) / 0.659, 0.85)
	if y >= 0.96:
		return FA[i] * float(m[11]) / 0.2
	for k in NIVEIS.size() - 1:
		if y <= NIVEIS[k + 1]:
			return lerpf(m[k], m[k + 1], clampf((y - NIVEIS[k]) / (NIVEIS[k + 1] - NIVEIS[k]), 0.0, 1.0))
	return FA[i]


## A soma dos traços pode deixar calombo ou reentrância na bochecha e no maxilar. Aqui cada ponto é comparado com a corda dos
## vizinhos: o contorno desce sempre cheio, com a curva de um rosto, sem degrau.
func _arredonda() -> void:
	for volta in 10:
		var mexeu := false
		for i in range(5, FY.size() - 2):
			var dy := FY[i + 1] - FY[i - 1]
			var t := (FY[i] - FY[i - 1]) / dy
			var corda := lerpf(a[i - 1], a[i + 1], t)
			var vao := Vector2(a[i + 1] - a[i - 1], dy).length()
			var sobra := a[i] - corda
			var falta := vao * (0.02 if FY[i] > 0.1 else 0.0) - sobra
			var excede := sobra - vao * (0.13 if FY[i] > 0.75 else 0.095)
			if falta > 0.0015:
				a[i] += falta * 0.5
				a[i - 1] -= falta * 0.22 * float(i > 5)
				a[i + 1] -= falta * 0.22 * float(i < FY.size() - 3)
				mexeu = true
			elif excede > 0.0015:
				a[i] -= excede * 0.5
				a[i - 1] += excede * 0.2 * float(i > 5)
				a[i + 1] += excede * 0.2 * float(i < FY.size() - 3)
				mexeu = true
		if not mexeu: break


## Curva cúbica sem repique que passa por todos os pontos de FY.
static func _cubica(v: Array[float], y: float) -> float:
	var n := FY.size()
	if y <= FY[0]: return v[0]
	if y >= FY[n - 1]: return v[n - 1]
	var i := 0
	while y > FY[i + 1]: i += 1
	var h := FY[i + 1] - FY[i]
	var d := (v[i + 1] - v[i]) / h
	var da := (v[i] - v[i - 1]) / (FY[i] - FY[i - 1]) if i > 0 else d * 1.6
	var dd := (v[i + 2] - v[i + 1]) / (FY[i + 2] - FY[i + 1]) if i < n - 2 else d * 1.6
	var m0 := 0.0 if da * d <= 0.0 else 2.0 * da * d / (da + d)
	var m1 := 0.0 if dd * d <= 0.0 else 2.0 * dd * d / (dd + d)
	var t := (y - FY[i]) / h
	var t2 := t * t
	var t3 := t2 * t
	return v[i] * (2.0 * t3 - 3.0 * t2 + 1.0) + h * m0 * (t3 - 2.0 * t2 + t) + v[i + 1] * (3.0 * t2 - 2.0 * t3) + h * m1 * (t3 - t2)


static func tabela(v: Array[float]) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(NT + 1)
	for i in NT + 1: t[i] = _cubica(v, -1.0 + 2.0 * i / NT)
	return t


static var _tf := tabela(FF)      ## prontas desde a carga: várias threads leem ao mesmo tempo
static var _tb := tabela(FB)


static func _de(t: PackedFloat32Array, y: float) -> float:
	var q := clampf((y + 1.0) * 0.5, 0.0, 0.99999) * NT
	var i := int(q)
	return t[i] + (t[i + 1] - t[i]) * (q - i)


## Quanto o meio do rosto avança e a nuca recua em cada altura, sem contar o nariz.
static func frente(y: float) -> float:
	return _de(_tf, y)


static func nuca(y: float) -> float:
	return _de(_tb, y)


static func _sino(y: float, c: float, l: float) -> float:
	var t := (y - c) / l
	return exp(-t * t)


func _y(y: float) -> float:
	return y if y < 0.5 else 0.5 + (y - 0.5) * comp


func meia(y: float) -> float:
	return _de(_ta, y)


func proj(x: float, y: float, z: float) -> Vector2:
	var z1 := -x * sy + z * cy
	return Vector2(x * cy + z * sy, _y(y) * cp - z1 * sp)


## Ponto na pele: x para a direita de quem olha, y para baixo, dz para fora do rosto.
func pos(x: float, y: float, dz := 0.0) -> Vector2:
	var m := maxf(meia(y), 0.05)
	var q := minf(absf(x) / m, 1.0)
	return proj(x, y, frente(y) * sqrt(1.0 - pow(q, 2.3)) + dz)


func linha(pts: Array, dz := 0.0) -> PackedVector2Array:
	var r := PackedVector2Array()
	for v in pts:
		r.append(pos(v[0], v[1], dz + (v[2] if v.size() > 2 else 0.0)))
	return r


## Quanto o ponto está dentro dos lábios: 0 fora, 1 dentro, com a borda macia. Só o lado direito, porque a boca é simétrica no molde.
func na_boca(x: float, y: float) -> float:
	var u := x / boca_w
	if u >= 1.0: return 0.0
	var meio := boca_y - boca_canto * u * u
	var topo := meio - labio_s * forma_sup(u, labio_arco)
	var base := meio + boca_ab * pow(1.0 - u * u, 0.62) + labio_i * forma_inf(u)
	return smoothstep(topo - 0.012, topo + 0.012, y) * (1.0 - smoothstep(base - 0.016, base + 0.01, y)) * (1.0 - smoothstep(0.86, 1.0, u))


## Altura do lábio de cima ao longo da boca (0 no meio, 1 no canto): duas ondas e o arco no centro.
static func forma_sup(u: float, arco: float) -> float:
	var q := absf(u)
	return pow(1.0 - pow(minf(q, 1.0), 1.55), 0.95) * (1.0 + arco * (0.24 * exp(-pow((q - 0.2) / 0.13, 2.0)) - 0.16 * exp(-pow(q / 0.09, 2.0))))


static func forma_inf(u: float) -> float:
	return pow(1.0 - pow(minf(absf(u), 1.0), 2.3), 0.8)


func borda(y: float, lado: float) -> Vector2:
	if escultura and lado * sy > 0.0 and escultura.longe.size():
		# No alto da cabeça e embaixo do queixo os dois lados precisam se encontrar no mesmo ponto.
		return escultura.borda_longe(y).lerp(_borda(y, lado), maxf(smoothstep(0.72, 0.97, y), smoothstep(-0.7, -0.96, y)))
	return _borda(y, lado)


func _borda(y: float, lado: float) -> Vector2:
	var m := _cubica(a, y)
	var meio := 0.4 * smoothstep(0.62, 0.97, y)
	var fundo := _cubica(FF, y) - meio if lado * sy >= 0.0 else lerpf(_cubica(FB, y), 0.12, smoothstep(0.62, 0.97, y))
	if y > 0.9:
		fundo *= sqrt(maxf(0.0, 1.0 - pow((y - 0.9) / 0.1, 2.0)))
	return Vector2(meio * sy + lado * sqrt(m * m * cy * cy + fundo * fundo * sy * sy), _y(y) * cp - sp * smoothstep(0.45, 1.0, y) * 0.5)


func contorno(ini := -1.0) -> PackedVector2Array:
	var r := PackedVector2Array()
	var ys := []
	for i in 30:                       # mais pontos no alto da cabeça e no queixo, onde a curva fecha
		var y := -cos(PI * i / 29.0)
		if y >= ini: ys.append(y)
	for y in ys: r.append(borda(y, 1.0))
	ys.reverse()
	for y in ys: r.append(borda(y, -1.0))
	return r


func sombra(k: float, alfa := 1.0) -> Color:
	return Color(Fisico.sombra(pele, k), alfa)


func claro(k: float, alfa := 1.0) -> Color:
	return Color(Fisico.luz(pele, k), alfa)


## Tudo o que fica na frente: orelhas, pele, traços, barba. O cabelo vem em Cabelo.
func desenha() -> void:
	var perto := -signf(sy) if absf(sy) > 0.12 else 0.0
	for l in [-1.0, 1.0]:
		if l != perto and sy * l < 0.3:
			_orelha(l)
	_pele()
	if perto != 0.0:
		_orelha(perto)
	for l in [-1.0, 1.0]:
		if fino:
			var some: bool = l * sy > 0.2
			if some: s.recorta(Svg.curva(contorno(), true))
			Feicoes.olho(self, l)
			if some: s.fecha()
		else: _olho(l)
	if fino: Feicoes.nariz(self)
	else: _nariz()
	Pelos.barba(self)
	if fino: Feicoes.boca(self)
	else: _boca()
	Pelos.bigode(self)
	_rugas()
	for l in [-1.0, 1.0]:
		if fino:
			var some: bool = l * sy > 0.2
			if some: s.recorta(Svg.curva(contorno(), true))
			Feicoes.sobrancelha(self, l)
			if some: s.fecha()
		else: _sobrancelha(l)
	_marcas()


## Vinco da pele. Sobre a pele esculpida é sulco macio com um fio fino no fundo; no desenho simples é traço.
func _vinco(d: String, k: float, larg: float) -> void:
	k = clampf(k, 0.0, 0.75)
	if k <= 0.01: return
	if fino:
		s.suave(d, sombra(0.95, k * 0.42), larg * 1.2, 4)
		s.traco(d, sombra(1.15, k * 0.2), larg * 0.4)
	else:
		s.traco(d, sombra(1.0, k), larg)


func _pele() -> void:
	var c := Svg.curva(contorno(), true)
	s.recorta(c)
	if fino:
		s.pintura(escultura.pinta(self, cena), Relevo.AREA)
		s.fecha()
		return
	s.forma(Svg.ret(-2, -2, 4, 4), s.linear(Vector2(0, -0.9), Vector2(0, 1.0), [[0.0, claro(0.1)], [0.45, pele], [0.72, pele.lerp(Fisico.sombra(Color(pele.r, pele.g * 0.95, pele.b * 0.93), 0.1), 0.8)], [1.0, sombra(0.2)]]))
	# Lado da sombra e borda que arredonda o volume.
	var fim := borda(0.1, -luz).x
	s.forma(Svg.ret(-2, -2, 4, 4), s.linear(Vector2(fim * -0.05 + sy * 0.4, 0), Vector2(fim, 0.05), [[0.0, sombra(0.6, 0.0)], [0.55, sombra(0.6, 0.16)], [1.0, sombra(0.75, 0.52)]]))
	s.suave(c, sombra(0.75, 0.3), 0.13)
	s.borrao(pos(0.24 * luz, -0.42), 0.42, 0.24, claro(0.55, 0.42))
	for l in [-1.0, 1.0]:
		s.borrao(pos(0.4 * l, 0.17), 0.19, 0.12, claro(0.5, 0.36 if l == luz else 0.14), -18 * l)
		s.borrao(pos(0.38 * l, 0.33), 0.24, 0.17, Color(Color(0.86, 0.24, 0.2).lerp(sombra(0.5), p.pele * 0.8), 0.13 + 0.09 * fem - 0.08 * p.pele))
		if gord < 0.25:
			s.borrao(pos(0.5 * l, 0.5), 0.13, 0.27, sombra(0.8, 0.3 * (0.35 - gord) + 0.12 * velho), 28 * l)
		s.borrao(pos(0.62 * l, -0.28), 0.12, 0.3, sombra(0.7, 0.2))
	s.fecha()


func _orelha(l: float) -> void:
	var tam: float = 1.0 + 0.16 * p.orelha + 0.12 * velho + 0.12 * p.get("idoso", 0.0) + 0.06 * (1.0 - fem)
	var perfil := maxf(0.0, -sy * l)
	var b := proj(l * meia(0.08) * 0.97, 0.13, -0.04)
	var w: float = (0.1 + 0.05 * p.abano + 0.2 * perfil) * tam
	var h := 0.235 * tam
	if fino:
		_orelha_fina(l, tam, perfil)
		return
	var o := PackedVector2Array()
	for v in [[-0.25, -0.55], [0.35, -1.0], [0.95, -0.72], [1.05, -0.15], [0.72, 0.38], [0.42, 0.88], [0.0, 1.0], [-0.3, 0.6]]:
		o.append(b + Vector2(v[0] * w * l, v[1] * h))
	var d := Svg.curva(o, true)
	s.forma(d, s.linear(b + Vector2(-w * l, 0), b + Vector2(w * l, 0), [[0.0, sombra(0.5)], [1.0, sombra(0.12 if l == luz else 0.4)]]))
	s.traco(d, sombra(0.95, 0.18 if fino else 0.35), 0.012)
	var dentro := PackedVector2Array()
	for v in [[0.1, -0.5], [0.5, -0.72], [0.78, -0.35], [0.62, 0.08], [0.3, 0.38], [0.16, 0.62]]:
		dentro.append(b + Vector2(v[0] * w * l, v[1] * h))
	if fino:
		s.suave(Svg.curva(dentro), sombra(1.05, 0.5), 0.022, 4)
		s.borrao(b + Vector2(0.72 * w * l, -0.45 * h), w * 0.3, h * 0.3, claro(0.5, 0.28))
		s.borrao(b + Vector2(0.3 * w * l, 0.75 * h), w * 0.34, h * 0.16, Color(0.8, 0.35, 0.28, 0.2 * (1.0 - float(p.pele))))
	else:
		s.traco(Svg.curva(dentro), sombra(0.95, 0.45), 0.022)
	s.borrao(b + Vector2(0.25 * w * l, 0.05 * h), w * 0.45, h * 0.42, sombra(1.1, 0.45))
	if p.brinco > 0:
		var q := b + Vector2(0.15 * w * l, h * 1.0)
		if p.brinco == 1:
			s.pinta(Svg.oval(q, 0.028, 0.028), Color("f4e3b0"))
		elif p.brinco == 2:
			s.traco(Svg.oval(q + Vector2(0, 0.1), 0.075, 0.1), Color("e3bd55"), 0.022)
		else:
			s.traco(Svg.reta([q, q + Vector2(0, 0.2)], false), Color("dfe5ea"), 0.012)
			s.pinta(Svg.reta([q + Vector2(0, 0.14), q + Vector2(0.045, 0.22), q + Vector2(0, 0.31), q + Vector2(-0.045, 0.22)]), Color("bfe0ee"))


## Contorno da orelha no molde: a esquerda encosta no rosto.
const ORELHA := [[0.06, 0.24], [0.16, 0.08], [0.36, 0.0], [0.62, 0.01], [0.86, 0.12], [1.0, 0.33], [0.97, 0.53], [0.84, 0.7], [0.68, 0.85], [0.52, 0.97], [0.34, 1.0], [0.18, 0.95], [0.06, 0.83], [0.02, 0.62], [0.03, 0.42]]


## A orelha esculpida. De frente aparece estreita, aberta para fora; no rosto virado, a de cá mostra a aba inteira.
func _orelha_fina(l: float, tam: float, perfil: float) -> void:
	var y0 := -0.115 - 0.02 * (tam - 1.0)
	var alto := 0.5 * tam
	var a := proj(l * meia(0.1) * 0.975, 0.0, -0.01)
	var larg_o: float = (0.115 + 0.055 * p.abano + 0.27 * perfil) * tam
	var topo := proj(l * meia(0.0) * 0.975, y0, -0.05).y
	var canto := Vector2(a.x - 0.03 * l, topo)
	var o := PackedVector2Array()
	for v in ORELHA:
		var lob: float = 1.0 + 0.12 * p.get("lobulo", 0.0) * smoothstep(0.7, 1.0, v[1])
		o.append(canto + Vector2((v[0] * larg_o + 0.035 * (1.0 - v[1]) * (1.0 - perfil)) * l, v[1] * alto * lob))
	var d := Svg.curva(o, true)
	var im := escultura.orelha(self, l, 1.0 - perfil, cena)
	s.recorta(d)
	s.pintura(im, Rect2(canto.x + minf(0.0, l * (larg_o + 0.035)), canto.y, larg_o + 0.035, alto * 1.02))
	# A borda vira para trás e escurece; junto do rosto fica a sombra da cabeça.
	s.suave(d, sombra(1.0, 0.34), 0.016, 4)
	s.borrao(canto + Vector2(0.0, alto * 0.5), larg_o * 0.28, alto * 0.5, sombra(1.05, 0.32 if l == luz else 0.5))
	if l != luz: s.forma(d, Svg.hexa(sombra(0.9)), 0.24)
	s.fecha()
	_brincos(canto + Vector2(larg_o * 0.36 * l, alto * 0.93))


func _brincos(q: Vector2) -> void:
	if p.brinco <= 0: return
	if p.brinco == 1:
		s.borrao(q + Vector2(0.004, 0.012), 0.034, 0.03, sombra(1.1, 0.45))
		s.forma(Svg.oval(q, 0.024, 0.024), s.radial(q + Vector2(0.008 * luz, -0.009), 0.034, [[0.0, Color("fffdf4")], [0.45, Color("eee3cf")], [1.0, Color("a99878")]]))
	elif p.brinco == 2:
		s.traco(Svg.oval(q + Vector2(0, 0.1), 0.07, 0.1), Color("7f6220"), 0.021)
		s.traco(Svg.oval(q + Vector2(0, 0.1), 0.07, 0.1), Color("e3bd55"), 0.014)
		s.traco(Svg.curva(PackedVector2Array([q + Vector2(-0.062, 0.055), q + Vector2(-0.07, 0.1), q + Vector2(-0.06, 0.15)])), Color("fff3c8"), 0.007)
	else:
		s.traco(Svg.reta([q, q + Vector2(0, 0.17)], false), Color("dfe5ea"), 0.008)
		var g := q + Vector2(0, 0.22)
		s.forma(Svg.reta([g + Vector2(0, -0.07), g + Vector2(0.036, 0.01), g + Vector2(0, 0.07), g + Vector2(-0.036, 0.01)]), s.linear(g + Vector2(-0.03, -0.05), g + Vector2(0.03, 0.06), [[0.0, Color("f7fdff")], [0.45, Color("9ccfe2")], [1.0, Color("4e86a2")]]))
		s.traco(Svg.reta([g + Vector2(-0.036, 0.01), g + Vector2(0.036, 0.01)], false), Color(1, 1, 1, 0.8), 0.005)
		s.pinta(Svg.oval(q, 0.013, 0.013), Color("eef3f6"))


func _olho(l: float) -> void:
	var tam: float = 1.0 + 0.13 * p.olho_tam + 0.11 * fem
	var cx := olho_x
	var w := 0.147 * tam
	var pisca: float = clampf(ex.get("pisca", 0.0) + 0.1 * ex.get("sorriso", 0.0) * float(ex.get("sorriso", 0.0) > 0.0), 0.0, 1.0)
	var abre: float = (1.0 + 0.22 * p.olho_abre + 0.35 * ex.get("arregala", 0.0) - 0.14 * velho) * (1.0 - pisca)
	var hs := (0.069 + 0.006 * fem) * tam * abre
	var hi := 0.041 * tam * (1.0 - 0.75 * pisca)
	var dobra: float = p.palpebra
	var giro: float = 0.1 * p.olho_giro + 0.04 * fem - 0.05 * velho + 0.05 * maxf(0.0, -dobra)
	var q := func(u: float, v: float) -> Vector2:
		var x := u * w
		return pos(l * (cx + x * cos(giro) + v * sin(giro)), v - x * sin(giro), -0.02)
	var cima := PackedVector2Array([q.call(-1.0, 0.018), q.call(-0.66, -hs * 0.62), q.call(-0.12, -hs), q.call(0.45, -hs * 0.86), q.call(0.84, -hs * 0.38), q.call(1.04, 0.0)])
	var baixo := PackedVector2Array([q.call(1.04, 0.0), q.call(0.62, hi * 0.82), q.call(0.05, hi), q.call(-0.55, hi * 0.72), q.call(-1.0, 0.018)])
	# Cavidade, bolsa e pálpebra.
	var fundo: float = 0.26 + 0.14 * p.olho_fundo + 0.1 * velho - 0.1 * fem
	s.borrao(q.call(-0.55, -0.075), 0.17, 0.11, sombra(0.85, fundo * 1.25), 12 * l)
	s.borrao(q.call(0.1, -0.05), 0.24, 0.13, sombra(0.7, fundo))
	s.borrao(q.call(0.0, 0.1), 0.19, 0.07, Color(Fisico.sombra(pele, 0.7).lerp(Color("6b4a6a"), 0.25), 0.16 + 0.3 * velho))
	var make: float = p.sombra
	if make > 0.05:
		s.borrao(q.call(0.18, -hs * 1.1 - 0.02), 0.2, 0.085, Color(Color(p.get("sombra_cor", "5a3a3a")), minf(make, 1.0) * 0.6))
	var olho := Svg.curva(cima) + "L" + Svg.curva(baixo).substr(1) + "Z"
	if pisca < 0.93:
		s.recorta(olho)
		s.forma(Svg.oval(q.call(0, 0), 0.4, 0.3), s.linear(q.call(0, -hs), q.call(0, hi), [[0.0, Color("b9b2ac")], [0.45, Color("eae5df")], [1.0, Color("f4f0ea")]]))
		var olhar: Vector2 = ex.get("olhar", Vector2.ZERO)
		var ic: Vector2 = q.call(0, 0) + Vector2(olhar.x * 0.06 + sy * 0.014, olhar.y * 0.03 - 0.012)
		var r := 0.064 * tam
		var cor := Color(Fisico.OLHOS.get(p.olhos, p.olhos))
		s.forma(Svg.oval(ic, r, r), s.radial(ic + Vector2(0, r * 0.35), r * 1.25, [[0.0, cor.lightened(0.34)], [0.55, cor], [0.85, cor.darkened(0.45)], [1.0, cor.darkened(0.75)]]))
		s.pinta(Svg.oval(ic, r * 0.44, r * 0.44), Color("0b0807"))
		s.suave(Svg.curva(cima), Color(0.12, 0.05, 0.04, 0.55), 0.05, 4)
		s.pinta(Svg.oval(ic + Vector2(0.026 * luz, -0.026), r * 0.24, r * 0.24), Color(1, 1, 1, 0.95))
		s.pinta(Svg.oval(ic + Vector2(-0.024 * luz, 0.026), r * 0.12, r * 0.12), Color(1, 1, 1, 0.45))
		s.fecha()
		s.pinta(Svg.oval(q.call(-0.93, 0.014), 0.017, 0.013), Color(0.78, 0.42, 0.38, 0.75))
	# Cílios: fita escura que engrossa para fora.
	var cilio := Color("1a100d").lerp(pele, 0.1 if fem > 0.5 else 0.22)
	var gross := 0.024 + 0.012 * fem + 0.012 * minf(make, 1.0)
	var fio := cima.duplicate()
	if fem > 0.5:
		fio[5] = q.call(1.1 + 0.1 * minf(make, 1.0), -0.016 - 0.02 * make)
	s.pinta(Svg.fita(fio, PackedFloat32Array([0.006, gross * 0.8, gross, gross * 1.1, gross, 0.005])), cilio)
	if fem > 0.4 and pisca < 0.8:
		for i in 4:
			var t := 0.45 + 0.17 * i
			var r0: Vector2 = q.call(t, -hs * (1.0 - pow(maxf(t - 0.1, 0.0), 2.0)))
			s.traco(Svg.reta([r0, r0 + Vector2(l * (0.02 + 0.018 * i), -0.045 + 0.007 * i)], false), Color(cilio, 0.85), 0.01)
	s.traco(Svg.curva(baixo), Color(sombra(1.0).lerp(cilio, 0.35), 0.5 + 0.25 * minf(make, 1.0)), 0.011)
	# Dobra da pálpebra: some nos olhos sem prega, cai com a idade.
	if dobra > -0.45:
		var alt: float = 0.03 + 0.02 * dobra + 0.012 * p.olho_fundo
		var cai := 0.035 * velho
		s.traco(Svg.curva(PackedVector2Array([q.call(-0.86, -0.014 - alt * 0.4), q.call(-0.5, -hs * 0.7 - alt), q.call(0.0, -hs - alt), q.call(0.52, -hs * 0.84 - alt + cai * 0.6), q.call(1.08, -0.02 - alt * 0.3 + cai)])),
			sombra(1.05, 0.3 + 0.35 * clampf(dobra + 0.45, 0.0, 1.0)), 0.013 + 0.006 * velho)
	else:
		s.traco(Svg.curva(PackedVector2Array([q.call(-1.12, 0.045), q.call(-1.02, 0.0), q.call(-0.8, -hs * 0.45)])), sombra(1.0, 0.4), 0.012)
	if velho > 0.18 or gord > 0.7:
		var b := clampf(velho * 0.75 + maxf(0.0, gord - 0.7) * 0.4, 0.0, 0.8)
		s.traco(Svg.curva(PackedVector2Array([q.call(-0.95, 0.05), q.call(-0.35, 0.088 + 0.03 * velho), q.call(0.35, 0.09 + 0.03 * velho), q.call(0.92, 0.055)])), sombra(1.0, b * 0.55), 0.014)
		s.traco(Svg.curva(PackedVector2Array([q.call(-0.7, 0.05), q.call(-0.1, 0.066 + 0.02 * velho), q.call(0.6, 0.058)])), claro(0.5, b * 0.3), 0.016)


func _sobrancelha(l: float) -> void:
	var cor := Fisico.cor_cabelo(p).darkened(0.18).lerp(Color("2a1d17"), 0.35)
	if p.get("gris", 0.0) > 0.55:
		cor = Fisico.cor_cabelo(p).darkened(0.12)
	var y: float = -0.178 - 0.03 * p.sob_alt - 0.05 * ex.get("sobr", 0.0) + 0.016 * (1.0 - fem) + 0.012 * velho
	var arco: float = 0.03 + 0.025 * p.sob_arco + 0.018 * fem
	var giro: float = 0.02 * p.sob_giro
	var cenho: float = ex.get("cenho", 0.0) + 0.25 * clampf(-float(p.sob_giro), 0.0, 1.5) * -1.0     # sobrancelha caída sobe no meio
	if ex.get("torto", 0.0) > 0.0 and l == luz:
		y -= 0.045
	var x0: float = 0.112 + 0.02 * p.olho_dist - 0.03 * float(p.get("sob_dist", 0.0)) - 0.022 * maxf(cenho, 0.0)
	var pts := linha([[l * x0, y + 0.02 + 0.055 * cenho], [l * (x0 + 0.1), y - arco * 0.6 + 0.02 * cenho], [l * (x0 + 0.22), y - arco - 0.005 * cenho - giro], [l * (x0 + 0.33), y - arco * 0.35 - giro + 0.02], [l * (x0 + 0.4), y + 0.045 - giro]], 0.015)
	var g: float = (0.052 - 0.018 * fem) * (1.0 + 0.45 * p.sob_esp + 0.25 * velho * (1.0 - fem))
	s.pinta(Svg.fita(pts, PackedFloat32Array([g * 0.75, g * 1.1, g, g * 0.72, 0.006])), Color(cor, 0.78))
	for i in 11:
		var t := i / 11.0
		var k := t * (pts.size() - 1)
		var b := pts[int(k)].lerp(pts[mini(int(k) + 1, pts.size() - 1)], k - int(k))
		var h := g * (0.62 - 0.3 * t)
		s.traco(Svg.reta([b + Vector2(-l * 0.01, h), b + Vector2(l * (0.02 + 0.03 * t), -h)], false), Color(cor.darkened(0.25), 0.55), 0.009)


func _nariz() -> void:
	var y0 := nariz_y
	var w := nariz_w
	var pt_: float = 0.24 + 0.02 * p.nariz_ponta
	var ar: float = 0.02 * p.nariz_arreb
	var pw: float = 0.05 + 0.012 * p.nariz_ponte
	var l := -luz
	var plano := linha([[l * 0.1, -0.13, 0.02], [l * pw, 0.03, 0.05], [l * (pw + 0.005), 0.18, 0.12], [l * 0.07, y0 - 0.1, 0.19], [l * w * 0.96, y0 - 0.055, 0.09], [l * w * 0.9, y0 - 0.12, 0.05], [l * 0.115, 0.12, 0.0], [l * 0.14, -0.06, 0.0]])
	s.forma(Svg.curva(plano, true), s.linear(pos(l * 0.02, 0.2, 0.15), pos(l * 0.17, 0.24), [[0.0, sombra(0.85, 0.36)], [1.0, sombra(0.8, 0.05)]]))
	s.borrao(pos(l * 0.02, y0 + 0.06, 0.03), w * 1.0, 0.055, sombra(0.95, 0.36))
	if absf(sy) > 0.1:
		var d := signf(sy)
		s.traco(Svg.curva(linha([[d * 0.09, -0.12, 0.03], [d * 0.045, 0.02, 0.07], [d * 0.04, 0.2, 0.17], [d * 0.055, y0 - 0.09 - ar, pt_], [d * 0.04, y0 - 0.03 - ar, pt_]])), sombra(1.0, minf(absf(sy) * 1.3, 0.6)), 0.014)
	s.pinta(Svg.fita(linha([[luz * 0.012, -0.03, 0.06], [luz * 0.012, 0.12, 0.13], [luz * 0.014, y0 - 0.14, 0.2]]), PackedFloat32Array([0.012, 0.03, 0.024])), claro(0.5, 0.2))
	s.borrao(pos(luz * 0.018, y0 - 0.085 - ar, pt_), 0.062 + 0.012 * p.nariz_ponta, 0.055, claro(0.75, 0.62))
	for d in [-1.0, 1.0]:
		var longe := 1.0 - 0.55 * maxf(0.0, d * sy) * 2.0
		s.traco(Svg.curva(linha([[d * w * 0.74, y0 - 0.115, 0.09], [d * w * 1.0, y0 - 0.075, 0.06], [d * w * 1.02, y0 - 0.02, 0.05], [d * w * 0.76, y0 + 0.012, 0.08]])), sombra(1.1, 0.62), 0.015)
		var c := pos(d * w * 0.44, y0 - 0.002 - ar * 0.5, 0.14)
		s.pinta(Svg.oval(c, w * 0.24 * maxf(longe, 0.4), 0.0155 + 0.006 * p.nariz_arreb), Color(Fisico.sombra(pele, 1.3).lerp(Color("2a0f0a"), 0.45), 0.82), 'transform="rotate(%s %s)"' % [Svg.g(-14 * d), Svg.pt(c)])
	s.traco(Svg.curva(linha([[-w * 0.24, y0 + 0.014, 0.14], [0, y0 + 0.032 - ar, 0.18], [w * 0.24, y0 + 0.014, 0.14]])), sombra(1.05, 0.5), 0.013)


func _boca() -> void:
	var y := boca_y
	var sor: float = ex.get("sorriso", 0.0)
	var abre: float = ex.get("abre", 0.0)
	var w: float = 0.218 * (1.0 + 0.13 * p.boca_larg) * (1.0 + 0.24 * maxf(sor, 0.0) - 0.12 * abre * float(sor < 0.3))
	var sup: float = 0.052 * (1.0 + 0.45 * p.labio_sup + 0.24 * fem - 0.42 * velho) * (1.0 - 0.25 * maxf(sor, 0.0))
	var inf: float = 0.075 * (1.0 + 0.42 * p.labio_inf + 0.22 * fem - 0.32 * velho) * (1.0 - 0.2 * maxf(sor, 0.0))
	var ab := 0.2 * abre + (0.055 * smoothstep(0.55, 0.9, sor) if abre == 0.0 else 0.0)
	var canto := -0.062 * sor + 0.01
	var ce: float = canto - (0.03 * ex.get("torto", 0.0))
	var arco: float = 0.018 * (1.0 + 0.6 * p.labio_arco)
	var bat: float = clampf(p.batom, 0.0, 1.0)
	var lab := pele.lerp(Color(0.64, 0.2, 0.2), 0.34 + 0.12 * fem).darkened(0.05 + 0.12 * p.pele)
	lab = lab.lerp(Color(p.get("batom_cor", "a8323c")), bat * 0.8)
	var e := pos(-w, y + (ce if luz < 0 else canto), 0.0)
	var d := pos(w, y + (canto if luz < 0 else ce), 0.0)
	var topo := linha([[-w * 0.62, y - sup * 0.55 + canto * 0.45], [-w * 0.24, y - sup - arco * 0.5], [0, y - sup + arco * 0.5], [w * 0.24, y - sup - arco * 0.5], [w * 0.62, y - sup * 0.55 + canto * 0.45]], 0.03)
	var meio_s := linha([[-w * 0.55, y + canto * 0.38 - 0.002], [-w * 0.2, y - 0.006], [0, y + 0.007], [w * 0.2, y - 0.006], [w * 0.55, y + canto * 0.38 - 0.002]], 0.03)
	var meio_i := linha([[-w * 0.6, y + ab * 0.72 + canto * 0.38], [-w * 0.25, y + ab], [0, y + ab + 0.007], [w * 0.25, y + ab], [w * 0.6, y + ab * 0.72 + canto * 0.38]], 0.03)
	var base := linha([[-w * 0.58, y + ab + inf * 0.66 + canto * 0.2], [-w * 0.25, y + ab + inf], [w * 0.25, y + ab + inf], [w * 0.58, y + ab + inf * 0.66 + canto * 0.2]], 0.03)
	s.borrao(pos(0, y + ab + inf + 0.055), 0.17, 0.05, sombra(0.9, 0.34))
	if ab > 0.004:
		var dentro := PackedVector2Array([e])
		dentro.append_array(meio_s); dentro.append(d)
		var volta := meio_i.duplicate(); volta.reverse()
		var c := Svg.curva(dentro) + "L" + Svg.curva(PackedVector2Array([d]) + volta + PackedVector2Array([e])).substr(1) + "Z"
		s.recorta(c)
		s.pinta(Svg.ret(-1, 0, 2, 2), Color("3a0f10"))
		var dy := 0.045 + 0.02 * maxf(sor, 0.0)
		s.pinta(Svg.curva(linha([[-w, y + canto - 0.03], [-w * 0.5, y - 0.03], [0, y - 0.02], [w * 0.5, y - 0.03], [w, y + canto - 0.03], [w * 0.8, y + canto * 0.6 + dy * 0.6], [w * 0.3, y + dy], [-w * 0.3, y + dy], [-w * 0.8, y + canto * 0.6 + dy * 0.6]], 0.02), true), Color("f3ece2"))
		var vao: float = p.get("dentes", 0.0)
		if vao > 0.05:
			s.traco(Svg.reta([pos(0.0, y - 0.02, 0.03), pos(0.0, y + dy, 0.03)], false), Color("3a0f10"), 0.006 + 0.012 * vao)
		if ab > 0.09:
			s.borrao(pos(0, y + ab), w * 0.6, 0.06, Color(0.75, 0.3, 0.3, 0.9))
		s.fecha()
	var cs := PackedVector2Array([e]); cs.append_array(topo); cs.append(d)
	var vs := meio_s.duplicate(); vs.reverse()
	s.forma(Svg.curva(cs) + "L" + Svg.curva(PackedVector2Array([d]) + vs + PackedVector2Array([e])).substr(1) + "Z", s.linear(pos(0, y - sup), pos(0, y), [[0.0, lab.lightened(0.04)], [1.0, Fisico.sombra(lab, 0.32)]]))
	var ci := PackedVector2Array([e]); ci.append_array(meio_i); ci.append(d)
	var vi := base.duplicate(); vi.reverse()
	s.forma(Svg.curva(ci) + "L" + Svg.curva(PackedVector2Array([d]) + vi + PackedVector2Array([e])).substr(1) + "Z", s.linear(pos(0, y + ab), pos(0, y + ab + inf), [[0.0, Fisico.sombra(lab, 0.12)], [0.45, lab.lightened(0.09)], [1.0, Fisico.sombra(lab, 0.2)]]))
	s.borrao(pos(luz * 0.045, y + ab + inf * 0.5, 0.04), w * 0.34, inf * 0.3, Color(1, 0.93, 0.88, 0.32 + 0.3 * bat))
	var fio := PackedVector2Array([e]); fio.append_array(meio_s if ab <= 0.004 else meio_s); fio.append(d)
	s.pinta(Svg.fita(fio, PackedFloat32Array([0.006, 0.014, 0.017, 0.014, 0.006])), Color(Fisico.sombra(lab, 1.2).darkened(0.35), 0.85))
	for q in [e, d]:
		s.borrao(q, 0.035, 0.03, sombra(1.0, 0.45))


func _rugas() -> void:
	var v := velho
	var sor: float = maxf(ex.get("sorriso", 0.0), 0.0)
	for l in [-1.0, 1.0]:
		var nl := clampf(v * 0.85 + sor * 0.5 + maxf(gord, 0.0) * 0.12 - 0.06, 0.0, 0.8)
		if nl > 0.03:
			var c := Svg.curva(linha([[l * (nariz_w + 0.012), nariz_y - 0.035], [l * (nariz_w + 0.075 + 0.02 * sor), nariz_y + 0.045], [l * (0.285 + 0.03 * sor), boca_y - 0.05], [l * (0.29 + 0.03 * sor), boca_y + 0.04 + 0.03 * v]], 0.01))
			s.suave(c, sombra(0.9, nl * 0.3), 0.035, 3)
			_vinco(c, nl * 0.62, 0.013)
		if v > 0.45:
			_vinco(Svg.curva(linha([[l * 0.235, boca_y + 0.07], [l * 0.265, boca_y + 0.14], [l * 0.255, boca_y + 0.22]])), (v - 0.4) * 0.75, 0.013)
		if v > 0.2 or sor > 0.6:
			for i in 3:
				var g := (i - 1) * 0.045
				_vinco(Svg.curva(linha([[l * 0.46, 0.0 + g * 0.6], [l * 0.51, -0.004 + g * 1.3], [l * 0.555, 0.0 + g * 2.1]])), v * 0.5 + sor * 0.16 - 0.08 * absf(i - 1), 0.01)
		var ce: float = maxf(ex.get("cenho", 0.0), 0.0)
		if v > 0.35 or ce > 0.3:
			_vinco(Svg.curva(linha([[l * 0.045, -0.24], [l * 0.05, -0.17], [l * 0.038, -0.11]], 0.02)), v * 0.4 + ce * 0.45 - 0.05, 0.013)
	var testa: float = clampf(v * 0.7 - 0.12 + maxf(ex.get("sobr", 0.0), 0.0) * 0.35, 0.0, 0.62)
	if testa > 0.04:
		for i in 3:
			var y := -0.33 - 0.085 * i
			var m := 0.36 - 0.05 * i
			_vinco(Svg.curva(linha([[-m, y + 0.02], [-m * 0.5, y - 0.012], [0, y + 0.006], [m * 0.5, y - 0.014], [m, y + 0.018]])), testa * (0.75 - 0.14 * i), 0.012)
	var ido: float = p.get("idoso", 0.0)
	if ido > 0.12 and fino:   # pele fina: rugas miúdas nos olhos, nas bochechas e em volta da boca
		for l in [-1.0, 1.0]:
			for i in 5:
				var g := (i - 2) * 0.034
				_vinco(Svg.curva(linha([[l * 0.45, 0.02 + g * 0.7], [l * 0.53, 0.02 + g * 1.7], [l * (0.6 - 0.008 * absf(i - 2)), 0.03 + g * 2.9]])), ido * 0.42, 0.009)
			for i in 3: _vinco(Svg.curva(linha([[l * (0.17 + i * 0.045), 0.15 + i * 0.012], [l * (0.25 + i * 0.05), 0.2 + i * 0.03], [l * (0.36 + i * 0.03), 0.2 + i * 0.05]])), ido * 0.26, 0.008)
			for i in 3: _vinco(Svg.curva(linha([[l * (0.4 + i * 0.05), 0.36 + i * 0.02], [l * (0.415 + i * 0.05), 0.5], [l * (0.39 + i * 0.045), 0.66 - i * 0.02]])), ido * (0.4 - 0.08 * i), 0.012)
			_vinco(Svg.curva(linha([[l * 0.3, boca_y + 0.03], [l * 0.33, boca_y + 0.14], [l * 0.3, boca_y + 0.27]])), ido * 0.5, 0.014)
		for i in 7: _vinco(Svg.curva(linha([[(i - 3) * 0.045, boca_y - 0.1], [(i - 3) * 0.043, boca_y - 0.065], [(i - 3) * 0.041, boca_y - 0.04]])), ido * 0.4, 0.007)
		for i in 2: _vinco(Svg.curva(linha([[-0.3 + i * 0.05, -0.29 - i * 0.17], [0, -0.3 - i * 0.18], [0.3 - i * 0.05, -0.285 - i * 0.17]])), ido * 0.35, 0.009)
	if gord > 0.45 or v > 0.75:
		s.traco(Svg.curva(linha([[-0.24, 0.9], [-0.12, 0.965], [0, 0.98], [0.12, 0.965], [0.24, 0.9]])), sombra(0.9, 0.25), 0.02)


## O que só aquela pessoa tem: furo no queixo, covinhas, bolsas nos olhos.
func _sinais() -> void:
	var furo: float = p.get("furo", 0.0)
	if furo > 0.05:
		s.traco(Svg.curva(linha([[0.0, 0.875], [0.006, 0.915], [0.0, 0.955]], 0.02)), sombra(1.05, 0.55 * furo), 0.02)
		s.borrao(pos(0, 0.92, 0.01), 0.045, 0.05, sombra(0.9, 0.3 * furo))
	var cov: float = float(p.get("covinha", 0.0)) * clampf(0.35 + ex.get("sorriso", 0.0), 0.0, 1.0)
	if cov > 0.05:
		for l in [-1.0, 1.0]:
			s.traco(Svg.curva(linha([[l * 0.335, boca_y - 0.075], [l * 0.36, boca_y - 0.02], [l * 0.345, boca_y + 0.045]])), sombra(1.0, 0.6 * cov), 0.016)
	var bol: float = p.get("bolsa", 0.0)
	if bol > 0.05:
		for l in [-1.0, 1.0]:
			s.borrao(pos(l * olho_x, 0.115), 0.13, 0.045, sombra(0.8, 0.32 * bol))
			s.traco(Svg.curva(linha([[l * (olho_x - 0.13), 0.075], [l * (olho_x - 0.03), 0.135], [l * (olho_x + 0.08), 0.13], [l * (olho_x + 0.15), 0.085]])), sombra(1.0, 0.45 * bol), 0.014)


func _marcas() -> void:
	_sinais()
	if fino: Marcas.rosto(self)
	if p.sardas > 0.05:
		for i in (int(120 * p.sardas) + 20 if fino else 0):
			var x := rng.randfn(0.0, 0.2)
			var q := pos(clampf(x, -0.5, 0.5), rng.randfn(0.2, 0.07) - 0.1 * absf(x), 0.0)
			var t := rng.randf_range(0.0035, 0.0085)
			s.pinta(Svg.oval(q, t, t * 0.85), Color(0.58, 0.3, 0.17, rng.randf_range(0.14, 0.34)))
		for i in 0 if fino else int(34 * p.sardas) + 6:
			var x := rng.randf_range(-0.42, 0.42)
			var q := pos(x, rng.randf_range(0.08, 0.34) - 0.1 * absf(x), 0.0)
			s.pinta(Svg.oval(q, 0.011, 0.009), Color(0.55, 0.28, 0.14, 0.32))
	if p.pinta > 0:
		var o: Array = [[0.3, 0.5], [-0.32, 0.46], [0.24, 0.72], [-0.2, 0.3], [0.42, 0.2], [-0.12, 0.8], [0.16, 0.56], [-0.45, 0.1], [0.1, -0.35]][int(p.pinta) % 9]
		s.pinta(Svg.oval(pos(o[0], o[1]), 0.016, 0.016), Color(0.2, 0.1, 0.07, 0.8))
	if velho > 0.6:
		for i in int((velho - 0.6) * 16 + 14 * p.get("idoso", 0.0) * (1.3 - float(p.pele))):
			var q := pos(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.5, 0.35))
			s.borrao(q, rng.randf_range(0.02, 0.045), rng.randf_range(0.015, 0.03), Color(0.45, 0.25, 0.13, 0.3))
