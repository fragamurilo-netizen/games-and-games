class_name Cabelo
extends RefCounted
## Cabelo, chapéus e óculos. Cada penteado é uma linha de números; o desenho é um só.
## t volume em cima, l volume dos lados, c até onde desce (-0.1 orelha, 1 queixo, 2 peito, 3.2 cintura), w abertura na ponta,
## r risca em graus (99 sem risca), f franja, x textura (-1 usa a da pessoa), d degradê dos lados, p preso, g gênero (m f u), e época.

const PRESOS := ["coque", "coque_alto", "coque_m", "trancas", "rabo", "tras", "lambido", "raspado", "moicano", "nago", "tigela", "hime", "rolinhos", "capacete_60"]
const ESTILOS := {
	# curtos
	"raspado": {"t": 0.015, "l": 0.0, "c": -0.1, "r": 99, "d": 0.55, "g": "m", "e": [1940, 2100]},
	"militar": {"t": 0.05, "l": 0.01, "c": -0.1, "r": 99, "d": 0.7, "f": "tras", "g": "m", "e": [1940, 2100]},
	"social": {"t": 0.1, "l": 0.035, "c": -0.05, "r": -34, "d": 0.25, "g": "m", "e": [1920, 2100]},
	"lado": {"t": 0.15, "l": 0.045, "c": 0.0, "r": -30, "f": "lado_curto", "d": 0.2, "g": "m", "e": [1930, 2100]},
	"lambido": {"t": 0.05, "l": 0.02, "c": 0.0, "r": -26, "d": 0.0, "bri": 1.7, "g": "m", "e": [1910, 1955]},
	"tras": {"t": 0.12, "l": 0.05, "c": 0.02, "r": 99, "f": "tras", "g": "m", "e": [1930, 2100]},
	"topete": {"t": 0.2, "l": 0.02, "c": -0.08, "r": 99, "f": "topete", "d": 0.6, "g": "m", "e": [2005, 2100]},
	"pompadour": {"t": 0.3, "l": 0.05, "c": 0.05, "r": 99, "f": "topete", "bri": 1.5, "g": "m", "e": [1950, 1966]},
	"espetado": {"t": 0.13, "l": 0.03, "c": -0.08, "r": 99, "f": "espeto", "d": 0.3, "g": "m", "e": [1982, 2100]},
	"cesar": {"t": 0.07, "l": 0.025, "c": -0.06, "r": 99, "f": "curta", "d": 0.3, "g": "m", "e": [1990, 2100]},
	"franja_k": {"t": 0.17, "l": 0.05, "c": 0.02, "r": 99, "f": "caida", "d": 0.15, "g": "m", "e": [2005, 2100]},
	"cortina_k": {"t": 0.18, "l": 0.08, "c": 0.08, "r": 6, "f": "cortina_curta", "g": "m", "e": [1990, 2100]},
	"tigela": {"t": 0.12, "l": 0.1, "c": 0.12, "r": 99, "f": "reta", "g": "u", "e": [1960, 2100]},
	"moicano": {"t": 0.34, "l": 0.0, "c": -0.1, "r": 99, "f": "topete", "d": 0.85, "g": "m", "e": [1978, 2100]},
	"mullet": {"t": 0.17, "l": 0.07, "c": 1.35, "w": 0.86, "r": 99, "f": "caida", "tras": true, "g": "m", "e": [1978, 1994]},
	"cacheado_curto": {"t": 0.2, "l": 0.08, "c": 0.0, "r": 99, "x": 2, "d": 0.2, "g": "m", "e": [1920, 2100]},
	"crespo_curto": {"t": 0.09, "l": 0.04, "c": -0.05, "r": 99, "x": 3, "d": 0.45, "g": "m", "e": [1920, 2100]},
	"black": {"t": 0.42, "l": 0.36, "c": 0.3, "w": 1.0, "r": 99, "x": 3, "g": "u", "e": [1966, 2100]},
	"black_medio": {"t": 0.24, "l": 0.18, "c": 0.12, "w": 1.0, "r": 99, "x": 3, "g": "u", "e": [1964, 2100]},
	"nago": {"t": 0.03, "l": 0.01, "c": 0.0, "r": 99, "f": "nago", "g": "u", "e": [1970, 2100]},
	"dreads": {"t": 0.12, "l": 0.1, "c": 1.5, "w": 1.05, "r": 99, "p": "dreads", "x": 3, "g": "u", "e": [1972, 2100]},
	"medio_m": {"t": 0.14, "l": 0.09, "c": 0.62, "w": 0.94, "r": -16, "f": "cortina", "g": "m", "e": [1964, 2100]},
	"longo_m": {"t": 0.1, "l": 0.07, "c": 1.55, "w": 0.98, "r": 0, "f": "cortina", "g": "m", "e": [1966, 2100]},
	"coque_m": {"t": 0.05, "l": 0.01, "c": -0.05, "r": 99, "f": "tras", "p": "coque_alto", "d": 0.4, "g": "m", "e": [2010, 2100]},
	"calvo": {"t": 0.0, "l": 0.0, "c": -0.1, "r": 99, "careca": true, "g": "m", "e": [1900, 2100]},
	# femininos
	"melindrosa": {"t": 0.08, "l": 0.12, "c": 0.42, "w": 0.96, "r": 99, "f": "reta", "bri": 1.4, "vira": -0.16, "g": "f", "e": [1920, 1932]},
	"ondas_20": {"t": 0.08, "l": 0.1, "c": 0.4, "w": 1.0, "r": -32, "f": "lado", "x": 1, "ond": 1.7, "bri": 1.3, "g": "f", "e": [1922, 1940]},
	"diva_40": {"t": 0.17, "l": 0.17, "c": 1.5, "w": 1.08, "r": -34, "f": "lado", "x": 1, "ond": 1.5, "bri": 1.4, "g": "f", "e": [1936, 1960]},
	"rolinhos": {"t": 0.12, "l": 0.12, "c": 1.05, "w": 1.05, "r": 99, "f": "rolos", "x": 1, "g": "f", "e": [1940, 1952]},
	"ondas_50": {"t": 0.23, "l": 0.2, "c": 0.66, "w": 1.1, "r": -32, "f": "lado", "x": 1, "ond": 1.9, "bri": 1.25, "vira": -0.1, "g": "f", "e": [1934, 1966], "so": true},
	"repartido": {"t": 0.075, "l": 0.035, "c": 0.0, "r": 3, "bri": 1.5, "g": "m", "e": [1895, 1936], "so": true},
	"capacete_60": {"t": 0.42, "l": 0.19, "c": 0.62, "w": 1.02, "r": 99, "f": "lado", "vira": 0.2, "g": "f", "e": [1958, 1970]},
	"longo_70": {"t": 0.08, "l": 0.07, "c": 2.1, "w": 1.02, "r": 0, "f": "cortina", "g": "f", "e": [1966, 1980]},
	"farrah": {"t": 0.24, "l": 0.26, "c": 1.45, "w": 1.14, "r": 4, "f": "cortina", "x": 1, "ond": 1.4, "g": "f", "e": [1974, 1986]},
	"permanente": {"t": 0.32, "l": 0.36, "c": 1.35, "w": 1.12, "r": 99, "f": "caida", "x": 2, "g": "f", "e": [1980, 1993]},
	"longo_liso": {"t": 0.09, "l": 0.08, "c": 2.15, "w": 0.98, "r": 2, "f": "cortina", "g": "f", "e": [1965, 2100]},
	"longo_lado": {"t": 0.14, "l": 0.12, "c": 2.0, "w": 1.04, "r": -30, "f": "lado", "g": "f", "e": [1990, 2100]},
	"longo_ondas": {"t": 0.15, "l": 0.16, "c": 1.95, "w": 1.12, "r": -12, "f": "cortina", "x": 1, "ond": 1.4, "g": "f", "e": [1990, 2100]},
	"longo_cachos": {"t": 0.22, "l": 0.26, "c": 1.75, "w": 1.16, "r": -14, "f": "cortina", "x": 2, "g": "f", "e": [1970, 2100]},
	"hime": {"t": 0.1, "l": 0.09, "c": 2.3, "w": 0.96, "r": 99, "f": "reta", "bri": 1.4, "g": "f", "e": [1920, 2100]},
	"franja_veu": {"t": 0.13, "l": 0.12, "c": 1.75, "w": 1.04, "r": 99, "f": "veu", "x": 1, "ond": 0.8, "g": "f", "e": [2008, 2100]},
	"medio": {"t": 0.13, "l": 0.12, "c": 1.12, "w": 0.98, "r": -22, "f": "lado", "g": "f", "e": [1960, 2100]},
	"chanel": {"t": 0.12, "l": 0.13, "c": 0.78, "w": 1.0, "r": -24, "f": "lado", "vira": -0.12, "g": "f", "e": [1958, 2100]},
	"chanel_franja": {"t": 0.12, "l": 0.13, "c": 0.72, "w": 1.0, "r": 99, "f": "reta", "vira": -0.12, "g": "f", "e": [1920, 2100]},
	"pixie": {"t": 0.13, "l": 0.05, "c": 0.08, "r": -32, "f": "lado_curto", "g": "f", "e": [1953, 2100]},
	"cachos_curtos": {"t": 0.24, "l": 0.22, "c": 0.5, "w": 1.05, "r": 99, "f": "caida", "x": 2, "g": "f", "e": [1920, 2100]},
	"rabo": {"t": 0.05, "l": 0.02, "c": 0.0, "r": 99, "f": "tras", "p": "rabo", "g": "f", "e": [1950, 2100]},
	"coque": {"t": 0.05, "l": 0.02, "c": 0.0, "r": 0, "p": "coque_baixo", "g": "f", "e": [1900, 2100]},
	"coque_alto": {"t": 0.07, "l": 0.03, "c": 0.0, "r": 99, "f": "tras", "p": "coque_alto", "g": "f", "e": [1955, 2100]},
	"trancas": {"t": 0.06, "l": 0.05, "c": 0.1, "r": 0, "p": "trancas", "g": "f", "e": [1900, 2100]},
	"box": {"t": 0.08, "l": 0.07, "c": 2.2, "w": 1.0, "r": 0, "p": "dreads", "x": 3, "g": "f", "e": [1985, 2100]},
	"crespo_medio": {"t": 0.28, "l": 0.28, "c": 0.7, "w": 1.12, "r": 99, "x": 3, "g": "f", "e": [1966, 2100]},
}

var r: Rosto
var s: Svg
var e: Dictionary
var cor: Color
var esc: Color
var cla: Color
var tex := 0
var calv := 0.0
var cha := ""
var rng := RandomNumberGenerator.new()
var cen: Vector2
var lw := 0.0
var foto := []           ## contornos do cabelo medidos na foto livre, já no espaço do desenho
var _origem: Vector2
var _esc := Vector2.ONE
var _sobe := 1.0
var _tom := []           ## degradês dos fios, do mais fundo ao mais claro, com a faixa de brilho em volta da cabeça
var _lote := {}          ## fios à espera do traço: [tom, espessura] -> caminhos
var mechas: Madeixas     ## o cabelo de verdade, no desenho fino


static func sortear(sorte: RandomNumberGenerator, fem: float, textura: int, ano := 2027) -> String:
	var ops := []
	for k in ESTILOS:
		var q: Dictionary = ESTILOS[k]
		if q.has("careca") or q.has("so") or (q.g != "u" and q.g != ("f" if fem > 0.5 else "m")) or ano < q.e[0] or ano > q.e[1]:
			continue
		var x: int = q.get("x", -1)
		if (x == 3) != (textura == 3) or (x == 2) != (textura == 2 and x == 2):
			if not (textura == 3 and k in ["raspado", "militar", "calvo", "coque", "coque_alto", "nago"]):
				continue
		ops.append(k)
		# cabelo solto é o mais comum; preso ou lambido aparece menos
		if k not in PRESOS: ops.append_array([k, k])
	return ops[sorte.randi() % ops.size()] if ops.size() else "social"


func _init(rosto: Rosto, estilo := "") -> void:
	r = rosto
	s = r.s
	e = ESTILOS.get(estilo if estilo else r.p.cabelo, ESTILOS.social)
	cor = Fisico.cor_cabelo(r.p)
	var lu := cor.get_luminance()
	var k := lerpf(0.46, 0.7, smoothstep(0.35, 0.85, lu))
	esc = Color(cor.r * (k + 0.04), cor.g * k, cor.b * k)
	cla = cor.lerp(Color(1.0, 0.9, 0.76), 0.2 + 0.1 * cor.get_luminance())
	# grisalho de verdade começa em fios soltos: a mecha clara vira prata antes do resto
	var gr: float = r.p.get("gris", 0.0)
	if gr > 0.03: cla = cla.lerp(Color("dcdad6"), smoothstep(0.03, 0.4, gr) * 0.85)
	if r.p.get("mecha", "") != "": cla = Color(Fisico.CABELO.get(r.p.mecha, r.p.mecha))
	tex = e.get("x", int(r.p.textura) if int(r.p.textura) < 2 else 1)
	calv = 1.0 if e.has("careca") else float(r.p.get("calv", 0.0))
	cha = r.p.get("chapeu", "")
	rng.seed = int(r.p.semente) + 77
	cen = Vector2(-0.065 * r.sy, -0.24 * r.cp)
	lw = sqrt(pow(maxf(r.meia(-0.2), 0.58) * 1.02 * r.cy, 2) + pow(0.835 * r.sy, 2))

	if r.fino:
		mechas = Madeixas.new(r, e, int(e.get("x", int(r.p.textura))), calv, cha != "")
		mechas.semeia()
		return
	if r.p.has("linhas") and cha == "" and estilo == "" and calv < 0.35:
		_origem = r.pos(0, 0)
		var u := (r.pos(0, 1.0).y - _origem.y) * 0.01
		var igual := signf(r.sy) == signf(float(r.p.get("vira", 0.0))) or absf(r.sy) < 0.02
		_esc = Vector2(u if igual != bool(r.p.get("espelha", false)) else -u, u)
		var alto := 0
		for l in r.p.linhas:
			for i in range(2, l.size(), 2): alto = mini(alto, l[i])
		if alto < -60 and alto > -104: _sobe = 49.0 / (-alto - 55.0)
		for l in r.p.linhas:
			var pts := _da_foto(l, 1)
			if pts.size() > 4: foto.append(_corta_cantos(_sem_degrau(pts)))


## Pares de inteiros em centésimos da distância olhos-queixo viram pontos do desenho.
func _da_foto(v: Array, ini: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(ini, v.size() - 1, 2):
		var y := float(v[i + 1])
		if y < -55.0: y = -55.0 + (y + 55.0) * _sobe            # cabelo rente nunca fica abaixo do alto da cabeça
		pts.append(_origem + Vector2(v[i], y) * _esc)
	return pts


## A medida às vezes salta de lado na altura da bochecha e deixa um degrau reto na mecha. Ali, dentro do rosto, a linha é
## refeita em pontos próximos e relaxada até virar uma descida contínua; o resto do contorno fica como foi medido.
func _sem_degrau(p: PackedVector2Array) -> PackedVector2Array:
	var n := p.size()
	var tem := false
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		if absf(b.x - a.x) > 0.1 and absf(b.y - a.y) < absf(b.x - a.x) * 0.55 and _na_face((a + b) * 0.5) > 0.5: tem = true
	if not tem: return p
	var q := PackedVector2Array()
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		var k := maxi(1, ceili(a.distance_to(b) / 0.05))
		for t in k: q.append(a.lerp(b, float(t) / k))
	n = q.size()
	var peso := PackedFloat32Array()
	for v in q: peso.append(_na_face(v))
	for volta in 46:
		var z := q.duplicate()
		for i in n: if peso[i] > 0.0: z[i] = q[i].lerp((q[(i - 1 + n) % n] + q[(i + 1) % n]) * 0.5, peso[i])
		q = z
	return q


## 1 dentro do rosto, da altura dos olhos ao queixo; cai a zero nas bordas.
func _na_face(v: Vector2) -> float:
	var y := v.y - _origem.y
	var x := absf(v.x - _origem.x) / maxf(r.meia(clampf(y, -0.9, 0.9)), 0.1)
	return smoothstep(-0.3, 0.0, y) * (1.0 - smoothstep(0.75, 1.0, y)) * (1.0 - smoothstep(1.0, 1.35, x))


## Tira a quina das linhas medidas, que vêm em poucos pontos.
static func _corta_cantos(p: PackedVector2Array) -> PackedVector2Array:
	var q := PackedVector2Array()
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		if a.distance_to(b) < 0.05:
			q.append((a + b) * 0.5)
		else:
			q.append(a.lerp(b, 0.25))
			q.append(a.lerp(b, 0.75))
	return q


func _contorno_foto() -> String:
	var d := ""
	for c in foto: d += Svg.curva(c, true, 0.15)
	return d


## Preenchimento por trás da cabeça, de uma ponta à outra do cabelo, para não sobrar vão entre o rosto e as mechas.
func _miolo_foto() -> PackedVector2Array:
	var topo := 9.0
	var fim := [-9.0, -9.0]
	for c in foto:
		for v in c:
			topo = minf(topo, v.y)
			var l := 0 if v.x < _origem.x else 1
			if absf(v.x - _origem.x) > 0.3: fim[l] = maxf(fim[l], v.y)
	var baixo: float = maxf(minf(fim[0], fim[1]), -0.1)
	var esq := PackedVector2Array()
	var dir := PackedVector2Array()
	for i in 16:
		var y := lerpf(topo + 0.03, baixo, i / 15.0)
		var x0 := 9.0
		var x1 := -9.0
		for c in foto:
			for k in c.size():
				var a: Vector2 = c[k]
				var b: Vector2 = c[(k + 1) % c.size()]
				if (a.y <= y) == (b.y <= y): continue
				var x := lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
				x0 = minf(x0, x)
				x1 = maxf(x1, x)
		if x1 > x0:
			var some := 0.03 + (x1 - x0) * 0.3 * pow(i / 15.0, 5.0)   # arredonda a nuca em vez de cortar reto
			esq.append(Vector2(x0 + some, y - 0.05 * pow(i / 15.0, 5.0)))
			dir.append(Vector2(x1 - some, y - 0.05 * pow(i / 15.0, 5.0)))
	dir.reverse()
	esq.append_array(dir)
	return esq


## Direção do cabelo em cada ponto, tirada das mechas medidas: média das vizinhas, contada em ângulo dobrado.
func _campo_foto(caixa: Rect2, gx: int, gy: int) -> PackedVector2Array:
	var seg := []
	for m in r.p.mechas:
		var pts := _da_foto(m, 1)
		for i in pts.size() - 1:
			var d := pts[i + 1] - pts[i]
			if d.length() > 0.01: seg.append([(pts[i] + pts[i + 1]) * 0.5, Vector2.from_angle(d.angle() * 2.0) * minf(d.length(), 0.2)])
	var g := PackedVector2Array()
	for j in gy:
		for i in gx:
			var c := caixa.position + caixa.size * Vector2((i + 0.5) / gx, (j + 0.5) / gy)
			var v := Vector2(-0.0004, 0.0)
			for q in seg:
				var l: float = (c - q[0]).length_squared()
				v += q[1] / (0.0025 + l * l * 9.0)
			g.append(Vector2.from_angle(v.angle() * 0.5))
	return g


## Cabelo com o contorno e a direção dos fios da foto: a silhueta é a da pessoa, a pintura é do jogo.
func _frente_foto() -> void:
	var d := _contorno_foto()
	var caixa := Rect2(foto[0][0], Vector2.ZERO)
	for c in foto:
		for v in c: caixa = caixa.expand(v)
	var topo := caixa.position.y
	var baixo := caixa.end.y
	if r.fino:
		s.forma(d, s.linear(Vector2(0, topo), Vector2(0, maxf(baixo, topo + 0.9)), [[0.0, cor.lerp(esc, 0.35)], [0.4, esc.lerp(cor, 0.35)], [1.0, esc.darkened(0.15)]]))
	else:
		s.forma(d, s.linear(Vector2(0, topo), Vector2(0, maxf(baixo, topo + 0.9)), [[0.0, cor.lerp(cla, 0.55)], [0.3, cor.lerp(cla, 0.12)], [1.0, esc.lerp(cor, 0.55)]]))
	s.recorta(d)
	if not r.fino: s.suave(d, Color(esc.darkened(0.25), 0.42), 0.07, 4)
	if r.fino:
		var gx := 22
		var gy := 26
		var campo := _campo_foto(caixa, gx, gy)
		var cel := caixa.size / Vector2(gx, gy)
		var passo := 0.062
		var mechas := clampi(int(caixa.get_area() * 120.0), 170, 420)
		for i in mechas:
			var o := caixa.position + caixa.size * Vector2(rng.randf(), rng.randf())
			var tom := _sorte()
			var tam := rng.randi_range(8, 11 + int(caixa.size.y * 5.0))
			var eixo := PackedVector2Array([o])
			for sentido in [-1.0, 1.0]:
				var v := o
				var ant := Vector2.ZERO
				for k in tam / 2:
					var gi := Vector2i(((v - caixa.position) / cel).floor()).clamp(Vector2i.ZERO, Vector2i(gx - 1, gy - 1))
					var dir := campo[gi.y * gx + gi.x]
					if ant == Vector2.ZERO: dir *= sentido
					elif dir.dot(ant) < 0.0: dir = -dir
					if ant != Vector2.ZERO: dir = dir.lerp(ant, 0.35).normalized()
					v += dir * passo
					ant = dir
					if sentido < 0.0: eixo.insert(0, v)
					else: eixo.append(v)
			var lado := (eixo[-1] - eixo[0]).orthogonal().normalized()
			for f in 5:
				var pts := PackedVector2Array()
				var des := rng.randf_range(-0.034, 0.034)
				for k in eixo.size():
					var u := float(k) / (eixo.size() - 1)
					pts.append(eixo[k] + lado * des * (0.35 + sin(PI * u)))
				_fio(pts, clampi(tom + rng.randi_range(-1, 1), 0, 5), [0.007, 0.009, 0.011, 0.016, 0.023][f])
		_solta(0.9)
	for m in r.p.mechas:
		var pts := _da_foto(m, 1)
		if pts.size() < 3: continue
		var t: float = m[0] / 9.0
		var w := 0.05 + 0.035 * absf(t)
		var larg := PackedFloat32Array()
		for i in pts.size(): larg.append(w * sin(PI * (i + 0.35) / (pts.size() - 0.3)))
		if r.fino:
			s.pinta(Svg.fita(pts, larg), Color(cla.lightened(0.1) if t > 0.0 else esc.darkened(0.3), (0.2 if t > 0.0 else 0.34) * absf(t)))
			continue
		s.pinta(Svg.fita(pts, larg), Color(cla.lightened(0.1) if t > 0.0 else esc.darkened(0.08), 0.18 + (0.45 if t > 0.0 else 0.32) * absf(t)))
		for q in 3:
			var des := Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03))
			var fio := PackedVector2Array()
			for v in pts: fio.append(v + des)
			s.traco(Svg.curva(fio), Color(cla if (q + int(m[0])) % 3 == 0 else esc, 0.42), rng.randf_range(0.007, 0.016))
	s.borrao(Vector2(cen.x + 0.3 * r.luz, topo + 0.24), 0.42, 0.13, Color(cla.lerp(Color.WHITE, 0.2), 0.16 if r.fino else 0.3), 18.0 * r.luz)
	s.borrao(Vector2(cen.x - 0.75 * r.luz, topo + 0.8), 0.32, 0.7, Color(esc.darkened(0.45), 0.4))
	if r.fino: s.suave(d, Color(esc.darkened(0.5), 0.3), 0.05, 4)
	s.fecha()
	if r.fino:
		for c in foto: _soltos(c, 26, 0.17, 0.3)
	else:
		s.traco(d, Color(esc.darkened(0.25), 0.55), 0.012)


## Contorno do crânio com cabelo no ângulo pedido (graus, -90 é o topo).
func fora(ang: float, k := 1.0) -> Vector2:
	var q := deg_to_rad(ang)
	var alto := clampf(-sin(q), 0.0, 1.0)
	var topo: float = e.t * (1.0 - 0.75 * calv) * (0.12 if cha else 1.0)
	var v := lerpf(e.l, topo, pow(alto, 1.3)) * k
	var u := Vector2(cos(q) * (lw + v), sin(q) * (0.785 + v))
	if tex >= 2 and k > 0.5:
		u *= 1.0 + 0.028 * sin(ang * 0.31 + 2.0) + 0.02 * sin(ang * 0.83)
	return cen + u


## Linha onde o cabelo nasce. fi em graus: 0 no meio da testa, 90 na orelha. A calvície a empurra para cima.
func nasce(fi: float) -> Vector2:
	var q := absf(fi)
	var y: float = -0.615 - 0.05 * r.p.testa_alt
	if q < 38.0:
		y -= 0.05 * sin(q / 38.0 * PI) * (1.0 - r.fem * 0.6)
	elif q < 62.0:
		y = lerpf(y, -0.38, smoothstep(38.0, 62.0, q))
	elif q < 76.0:
		y = lerpf(-0.38, -0.14, smoothstep(62.0, 76.0, q))
	else:
		y = lerpf(-0.14, 0.02, smoothstep(76.0, 90.0, q))
	var rec := calv * (1.0 - smoothstep(52.0, 74.0, q)) * (0.75 + 0.55 * exp(-pow((q - 34.0) / 14.0, 2.0)))
	y = lerpf(y, -1.0, clampf(rec, 0.0, 0.97))
	var a := deg_to_rad(fi)
	var pt := r.proj(sin(a) * r.meia(y), y, cos(a) * Rosto.frente(y))
	if rec > 0.25:
		pt = pt.lerp(cen + (pt - cen).normalized() * maxf((pt - cen).length(), 0.7), rec * 0.5)
	return pt


func _ang(fi: float) -> float:
	return -90.0 + fi * 1.06


func _preench(topo: float, base: float) -> String:
	return s.linear(Vector2(0, topo), Vector2(0, base), [[0.0, cor.lerp(cla, 0.55)], [0.35, cor], [1.0, esc.lerp(cor, 0.35)]])


## Os seis tons de fio. O brilho é um anel em volta do alto da cabeça e se repete mais abaixo no cabelo comprido.
func _tons() -> void:
	if _tom.size(): return
	var c := cen + Vector2(-0.16 * r.luz, 0.36)
	var bri: float = e.get("bri", 1.0) * (0.85 if tex >= 2 else 1.0)
	var alvo := cla.lerp(Color(1.0, 0.96, 0.9), 0.22 + 0.2 * cor.get_luminance())
	for k in 6:
		var q := k / 5.0
		var b := esc.darkened(0.42).lerp(cor, minf(q * 1.7, 1.0)).lerp(cla, maxf(0.0, q - 0.55) * 0.8)
		var g := clampf((0.1 + 0.62 * q * q) * bri, 0.0, 0.9)
		_tom.append(s.radial(c, 3.2, [[0.0, b.darkened(0.12)], [0.2, b], [0.275, b.lerp(alvo, g * 0.55)], [0.312, b.lerp(alvo, g)], [0.35, b.lerp(alvo, g * 0.45)], [0.44, b], [0.54, b.darkened(0.14)], [0.63, b.lerp(alvo, g * 0.38)], [0.74, b], [1.0, b.darkened(0.2)]]))


func _fio(p: PackedVector2Array, tom: int, larg: float) -> void:
	var k := Vector2i(tom, int(larg * 500.0))
	if not _lote.has(k): _lote[k] = PackedStringArray()
	if larg < 0.012 or p.size() < 4:
		_lote[k].append(Svg.curva(p))
		return
	# Mecha grossa: folha comprida que afina nas duas pontas.
	var ida := PackedVector2Array([p[0]]); var volta := PackedVector2Array()
	for i in range(1, p.size() - 1):
		var g := (p[i + 1] - p[i - 1]).normalized().orthogonal() * larg * 0.62 * sin(PI * i / (p.size() - 1))
		ida.append(p[i] + g)
		volta.append(p[i] - g)
	ida.append(p[-1])
	volta.reverse()
	ida.append_array(volta)
	_lote[k].append(Svg.curva(ida, true))


## Traça os fios guardados, dos fundos para os claros. Um caminho só por tom deixa centenas de fios baratos.
func _solta(alfa := 1.0) -> void:
	_tons()
	var ks := _lote.keys()
	ks.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y > b.y))
	for k in ks:
		if k.y >= 6:
			s.corpo.append('<path d="%s" fill="%s" fill-opacity="%s"/>' % ["".join(_lote[k]), _tom[k.x], Svg.g(alfa * (0.62 + 0.05 * k.x))])
			continue
		s.corpo.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%s" stroke-linecap="round"/>' % ["".join(_lote[k]), _tom[k.x], Svg.f(k.y / 500.0), Svg.g(alfa * (0.62 + 0.05 * k.x))])
	_lote.clear()


## Tom sorteado: mais fundos e médios do que claros.
func _sorte() -> int:
	return clampi(int(rng.randfn(2.5, 1.35) + 0.5), 0, 5)


## Fios entre duas bordas com o mesmo número de pontos.
func _fios(a: PackedVector2Array, b: PackedVector2Array, n: int, forca := 1.0, onda := 0.0) -> void:
	if r.fino:
		# Mechas de fios vizinhos no mesmo tom: é o que separa cabelo de listra.
		for i in int(n * 1.7):
			var t := rng.randf_range(0.0, 1.0)
			var tom := _sorte()
			var fas := rng.randf() * TAU
			var ini := rng.randi_range(0, maxi(0, a.size() / 3))
			var junta := rng.randf_range(0.2, 1.0)
			for f in 4:
				var pts := PackedVector2Array()
				var dt := rng.randf_range(-0.045, 0.045)
				for k in range(ini, a.size()):
					var u := float(k) / (a.size() - 1)
					var v := a[k].lerp(b[k], clampf(t + dt * (1.0 - junta * u), -0.015, 1.015))
					if onda > 0.0: v.x += sin(k * 1.9 + fas) * onda * u
					pts.append(v)
				if pts.size() > 1: _fio(pts, clampi(tom + rng.randi_range(-1, 1), 0, 5), [0.007, 0.01, 0.014, 0.02][f])
		_solta(forca)
		return
	for i in n:
		var t := (i + rng.randf_range(0.1, 0.9)) / n
		var pts := PackedVector2Array()
		var ini := rng.randi_range(0, maxi(0, a.size() / 3 - 1))
		var fas := rng.randf() * TAU
		for k in range(ini, a.size()):
			var v := a[k].lerp(b[k], t)
			if onda > 0.0:
				v.x += sin(k * 1.9 + fas) * onda * (float(k) / a.size())
			pts.append(v)
		if pts.size() < 2:
			continue
		var c := (cla if i % 3 == 0 else esc) if i % 2 == 0 else cor.lerp(esc, 0.6)
		s.traco(Svg.curva(pts), Color(c, (0.42 if i % 3 == 0 else 0.5) * forca), rng.randf_range(0.008, 0.026))


func _cachos(d: String, area: Rect2, n: int, raio: float) -> void:
	s.recorta(d)
	for i in n * ((8 if raio < 0.05 else 4) if r.fino else 1):
		var c := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		_cacho(c, raio * rng.randf_range(0.6, 1.3))
	_solta(0.95)
	s.fecha()


## Um cacho: dois ou três fios paralelos que dão a volta juntos.
func _cacho(c: Vector2, q: float) -> void:
	var g := rng.randf() * TAU
	var tom := mini(_sorte(), 3 if tex == 3 else 5)
	var achata := rng.randf_range(0.55, 1.0)
	for f in 3 if r.fino else 1:
		var pts := PackedVector2Array()
		for k in 6:
			var t := g + k * 0.95
			pts.append(c + Vector2(cos(t), sin(t) * achata) * q * (1.0 - k * 0.1 - f * 0.17))
		_fio(pts, clampi(tom + f - 1, 0, 5), q * (0.17 if r.fino else 0.34))


## Contorno de cabelo cacheado ou crespo: cachinhos soltos ao longo da borda, sem linha dura.
func _borda_crespa(p: PackedVector2Array, q: float, por := 9) -> void:
	for i in p.size() - 1:
		for k in por:
			var v := p[i].lerp(p[i + 1], (k + rng.randf()) / por)
			_cacho(v + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)) * q, q * rng.randf_range(0.5, 1.0))
	_solta(0.9)


## Pontas de comprimentos diferentes, para o cabelo não acabar numa régua.
func _pontas(a: PackedVector2Array, b: PackedVector2Array, n: int) -> void:
	if not r.fino: return
	var m := mini(a.size(), b.size())
	var fim := a[-1].lerp(b[-1], 0.5)
	for i in n:
		var t := rng.randf_range(0.02, 0.98)
		var p0 := a[a.size() - 3].lerp(b[b.size() - 3], t)
		var p1 := a[-1].lerp(b[-1], t)
		var dir := (p1 - p0).normalized()
		var p2 := p1 + dir * rng.randf_range(0.03, 0.05 + 0.09 * minf(m, 3.0) * (1.0 - absf(t - 0.5) * 1.4)) + (fim - p1) * 0.3
		_fio(PackedVector2Array([p0, p0.lerp(p1, 0.55), p1, p1.lerp(p2, 0.6), p2]), _sorte(), rng.randf_range(0.009, 0.026))
	_solta(0.95)


## Fios que escapam da silhueta.
func _soltos(p: PackedVector2Array, n: int, comp_: float, desce := 0.0) -> void:
	if not r.fino: return
	for i in n:
		var k := rng.randi_range(1, p.size() - 2)
		var g := (p[k + 1] - p[k - 1]).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		if Rect2(-0.62, -0.62, 1.24, 1.9).has_point(p[k]): continue        # nada de fio solto por cima do rosto
		var o := (p[k] - cen).normalized()
		var a := p[k].lerp(p[k + 1], rng.randf()) - o * 0.02
		var l := comp_ * rng.randf_range(0.4, 1.0)
		_fio(Svg.quad(a, a + g * l * 0.5 + o * l * 0.13, a + g * l + o * l * rng.randf_range(-0.12, 0.16) + Vector2(0, desce * l), 4), _sorte(), 0.006)
	_solta(0.62)


func _borda_lateral(l: float, x_base: float, ate: float, abertura: float, z: float, n := 9) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var onda: float = [0.0, 0.05, 0.07, 0.03][tex] * e.get("ond", 1.0)
	for i in n:
		var t := float(i) / (n - 1)
		var y := lerpf(-0.3, ate, t)
		var x := x_base * lerpf(1.0, abertura, t * t)
		x += onda * sin(y * 5.2 + l) * smoothstep(0.0, 0.35, t)
		x += e.get("vira", 0.0) * pow(t, 4.0)
		pts.append(r.proj(l * x, y if y < 0.5 else y, z) if y <= 1.0 else Vector2(l * x + r.sy * z * 0.6, y))
	return pts


## Camada de trás: cabelo longo, coque e rabo de cavalo, desenhados antes do pescoço.
func tras() -> void:
	if mechas:
		mechas.desenha(0)
		return
	if e.get("p", "") == "trancas" and not foto.size():
		for l in [-1.0, 1.0]:
			if l * r.sy > 0.1: _tranca(_caminho_tranca(l), 0.2)
	if foto.size():
		s.pinta(Svg.curva(_miolo_foto(), true, 0.12), esc.darkened(0.28))
		s.pinta(_contorno_foto(), esc.darkened(0.28))
		return
	if e.c > 0.3 and calv < 0.8:
		var x: float = (lw + e.l) * 0.99
		var esq := _borda_lateral(-1.0, x, e.c, e.get("w", 1.0), -0.2)
		var dir := _borda_lateral(1.0, x, e.c, e.get("w", 1.0), -0.2)
		var pts := esq.duplicate()
		pts.reverse()
		for i in 9:
			pts.append(fora(-180.0 + i * 22.5, 0.9))
		pts.append_array(dir)
		var ult := dir[-1]
		var pri := esq[-1]
		for i in range(1, 6):
			pts.append(ult.lerp(pri, i / 6.0) + Vector2(0, 0.05 + 0.05 * (i % 2)))
		var d := Svg.curva(pts, true)
		s.forma(d, s.linear(Vector2(0, -0.6), Vector2(0, e.c), [[0.0, esc.darkened(0.25)], [1.0, esc.lerp(cor, 0.45)]]))
		s.recorta(d)
		_fios(esq, dir, 26, 0.8, 0.03 if tex == 1 else 0.0)
		s.fecha()
		if tex < 2: _pontas(esq, dir, 90)
		if tex >= 2:
			_cachos(d, Rect2(-x * 1.2, -0.6, x * 2.4, e.c + 0.7), 90, 0.075 if tex == 2 else 0.045)
	match e.get("p", ""):
		"coque_alto":
			_bolo(Vector2(cen.x - r.sy * 0.25, -1.14), 0.27)
		"coque_baixo":
			_bolo(r.proj(0.0, 0.18, -1.0) + Vector2(-0.34 * signf(r.sy + 0.01), 0.1), 0.24)
		"rabo":
			var l := -signf(r.sy + 0.01)
			var b := Vector2(cen.x + l * 0.5, -0.35)
			var p := PackedVector2Array([b, b + Vector2(l * 0.34, -0.02), b + Vector2(l * 0.5, 0.5), b + Vector2(l * 0.42, 1.25), b + Vector2(l * 0.3, 1.9)])
			var d := Svg.fita(p, PackedFloat32Array([0.16, 0.34, 0.42, 0.34, 0.04]))
			s.forma(d, _preench(-0.4, 1.5))
			s.recorta(d)
			var p2 := PackedVector2Array(); var p3 := PackedVector2Array()
			for v in p:
				p2.append(v + Vector2(-0.2, 0)); p3.append(v + Vector2(0.2, 0))
			_fios(p2, p3, 16)
			s.fecha()


func _bolo(c: Vector2, q: float) -> void:
	var d := Svg.oval(c, q, q * 0.86)
	s.forma(d, s.radial(c + Vector2(q * 0.3 * r.luz, -q * 0.35), q * 1.3, [[0.0, cla], [0.5, cor], [1.0, esc]]))
	for i in 7:
		s.traco(Svg.curva(Svg.quad(c + Vector2(-q * 0.85, q * (0.3 - i * 0.12)), c + Vector2(0, q * (0.95 - i * 0.3)), c + Vector2(q * 0.85, q * (0.25 - i * 0.12)), 4)), Color(esc if i % 2 else cla, 0.5), 0.018)


## Sombra que o cabelo faz na testa. Chamar com o rosto já pintado.
func sombra() -> void:
	if calv > 0.85 or mechas:
		return
	if foto.size():
		s.recorta(Svg.curva(r.contorno(), true))
		for c in foto:
			var des := PackedVector2Array()
			for v in c: des.append(v + Vector2(-0.02 * r.luz, 0.03))
			s.suave(Svg.curva(des, true, 0.15), r.sombra(0.95, 0.4), 0.08)
		s.fecha()
		return
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(nasce(-84.0 + i * 14.0) + Vector2(-0.02 * r.luz, 0.035))
	s.recorta(Svg.curva(r.contorno(), true))
	s.suave(Svg.curva(pts), r.sombra(0.95, 0.42), 0.085)
	s.fecha()


## Camada da frente: o casco, a franja, as laterais e o que estiver preso.
func frente() -> void:
	if mechas:
		mechas.desenha(1)
		return
	if foto.size():
		_frente_foto()
		return
	var curto: bool = e.c < 0.25
	if calv < 0.97 or not e.has("careca"):
		_casco(curto)
	if not curto and calv < 0.8 and not e.has("tras"):
		for l in [-1.0, 1.0]:
			_lateral(l)
	if calv < 0.55:
		_franja()
	match e.get("p", ""):
		"trancas":
			for l in [-1.0, 1.0]:
				if l * r.sy <= 0.1: _tranca(_caminho_tranca(l), 0.2)   # a do lado de lá fica atrás do rosto
		"dreads":
			_dreads()


func _caminho_tranca(l: float) -> PackedVector2Array:
	var longe: float = maxf(0.0, l * r.sy)
	var x: float = r.proj(l * 0.68, 0.12, -0.2 * longe).x
	return PackedVector2Array([Vector2(x, r.proj(l * 0.68, 0.12, 0.0).y), Vector2(x + l * 0.06, 0.8), Vector2(x + l * (0.14 + 0.2 * longe), 1.5), Vector2(x + l * (0.05 + 0.3 * longe), 2.35)])


func _casco(curto: bool) -> void:
	var a_e := PackedVector2Array(); var b_e := PackedVector2Array()
	var a_d := PackedVector2Array(); var b_d := PackedVector2Array()
	var risca: float = e.r if absf(e.r) < 90 else 0.0
	if r.sy > 0.05:
		risca = absf(risca) * (1.0 if e.get("inv", false) else -1.0)
	var fim := 92.0
	for i in 9:
		var t := i / 8.0
		var fe := lerpf(risca, -fim, t)
		var fd := lerpf(risca, fim, t)
		a_e.append(nasce(fe)); b_e.append(fora(_ang(fe * (1.0 + 0.1 * t))))
		a_d.append(nasce(fd)); b_d.append(fora(_ang(fd * (1.0 + 0.1 * t))))
	if curto:  # costeleta e a volta da orelha
		for par in [[a_e, b_e, -1.0], [a_d, b_d, 1.0]]:
			var l: float = par[2]
			var fim_y: float = 0.08 + e.c * 0.5
			par[0].append(r.proj(l * r.meia(0.1) * 0.93, fim_y, 0.12))
			par[1].append(r.proj(l * (r.meia(0.0) + e.l * 0.6), fim_y - 0.02, 0.0))
	var pts := a_e.duplicate()
	pts.reverse()
	pts.append_array(a_d.slice(1))
	var volta := b_d.duplicate()
	volta.reverse()
	volta.append_array(b_e.slice(1))
	var contorno := pts.duplicate()
	contorno.append_array(volta)
	var d := Svg.curva(contorno, true, 0.14)
	var deg: float = e.get("d", 0.0)
	if e.t < 0.03 and tex != 3:
		s.forma(d, Svg.hexa(cor.lerp(r.pele, 0.25)), 0.72)
	elif deg > 0.0:
		s.forma(d, s.linear(Vector2(0, -0.75), Vector2(0, 0.08), [[0.0, cor], [0.35, Color(cor.lerp(esc, 0.2), 1.0)], [1.0, Color(cor.lerp(esc, 0.4), 1.0 - deg)]]))
	else:
		s.forma(d, _preench(-1.1, 0.35))
	if calv > 0.85:
		return
	if deg <= 0.0 and tex < 2 and e.t >= 0.05: _soltos(b_e, 12, 0.16); _soltos(b_d, 12, 0.16)
	s.recorta(d)
	s.suave(Svg.curva(pts), Color(esc.darkened(0.35), 0.5 * (1.0 - deg * 0.6)), 0.06, 4)
	if tex < 2:
		var flu: String = e.get("f", "")
		if flu in ["tras", "topete", "espeto", "curta", "caida"] or absf(e.r) > 90:
			for i in 230 if r.fino else 0:
				var fi := lerpf(-90, 90, rng.randf())
				var p0 := nasce(fi).lerp(fora(_ang(fi), 0.9), rng.randf_range(0.0, 0.35))
				var p2 := fora(_ang(fi * 0.86 + rng.randf_range(-3, 3)), 1.02)
				_fio(Svg.quad(p0, p0.lerp(p2, 0.5) + Vector2(0.03 * signf(fi), -0.01), p2, 4), _sorte(), rng.randf_range(0.007, 0.02))
			_solta()
			for i in 0 if r.fino else 34:
				var fi := lerpf(-88, 88, (i + rng.randf()) / 34.0)
				var p0 := nasce(fi)
				var p2 := fora(_ang(fi * 0.86), 1.02)
				s.traco(Svg.curva(Svg.quad(p0, p0.lerp(p2, 0.5) + Vector2(0.03 * signf(fi), -0.01), p2, 4)), Color(cla if i % 3 == 0 else esc, 0.4), rng.randf_range(0.008, 0.024))
		else:
			_fios(a_e, b_e, 17); _fios(a_d, b_d, 17)
			s.traco(Svg.reta([a_e[0], b_e[0]], false), Color(esc.darkened(0.3), 0.55), 0.016)
		var bri: float = e.get("bri", 1.0) * (0.3 + 0.35 * (1.0 - cor.get_luminance())) * (0.4 if r.fino else 1.0)
		s.borrao(fora(-90.0 + 34.0 * r.luz, 0.4) + Vector2(0, 0.14), 0.34, 0.13, Color(cla.lerp(Color.WHITE, 0.25), 0.45 * bri), 24.0 * r.luz)
		s.borrao(fora(-90.0 - 38.0 * r.luz, 0.4) + Vector2(0, 0.16), 0.2, 0.08, Color(cla, 0.3 * bri), -26.0 * r.luz)
	s.borrao(fora(-90.0 - 75.0 * r.luz, 0.5), 0.3, 0.6, Color(esc.darkened(0.4), 0.45))
	s.fecha()
	if tex >= 2:
		_cachos(d, Rect2(-lw - 0.45, -1.5, lw * 2 + 0.9, 1.75), 170 if tex == 2 else 230, 0.062 if tex == 2 else 0.034)
		if r.fino and e.t > 0.03:
			_borda_crespa(b_e, 0.06 if tex == 2 else 0.034, 10 if tex == 2 else 18)
			_borda_crespa(b_d, 0.06 if tex == 2 else 0.034, 10 if tex == 2 else 18)
		elif e.t > 0.05:
			for i in 26:
				var q := fora(_ang(lerpf(-96, 96, i / 25.0)), 0.96)
				s.pinta(Svg.oval(q, 0.06 if tex == 2 else 0.045, 0.055 if tex == 2 else 0.04), cor.lerp(esc, rng.randf_range(0.1, 0.6)))


func _lateral(l: float) -> void:
	var dentro := PackedVector2Array([nasce(l * 50.0), nasce(l * 64.0)])
	var x_d := 0.63 if e.c < 1.2 else 0.66
	var n := 8
	for i in n:
		var t := (i + 1.0) / n
		var y := lerpf(-0.28, e.c, t)
		var onda: float = [0.0, 0.035, 0.05, 0.03][tex] * e.get("ond", 1.0) * sin(y * 5.2 + l * 1.4)
		var x: float = x_d - 0.05 * _pico(y, 0.55, 0.35) + onda + 0.6 * e.get("vira", 0.0) * pow(t, 4.0) + (0.1 * smoothstep(1.0, 2.0, y))
		dentro.append(r.proj(l * x, y, 0.16) if y <= 1.0 else Vector2(l * x + r.sy * 0.1, y))
	var fora_ := PackedVector2Array([fora(_ang(l * 58.0)), fora(_ang(l * 76.0))])
	var lado := _borda_lateral(l, lw + e.l, e.c, e.get("w", 1.0), 0.04, n)
	fora_.append_array(lado)
	var volta := fora_.duplicate()
	volta.reverse()
	var pts := dentro.duplicate()
	var a := dentro[-1]
	var b := fora_[-1]
	pts.append(a.lerp(b, 0.35) + Vector2(0, 0.07)); pts.append(a.lerp(b, 0.7) + Vector2(0, 0.03))
	pts.append_array(volta)
	var d := Svg.curva(pts, true, 0.15)
	s.traco(Svg.curva(dentro), Color(r.sombra(1.1), 0.22), 0.07)
	s.forma(d, s.linear(Vector2(0, -0.72), Vector2(0, maxf(e.c, 0.6)), [[0.0, Color(cor.lerp(esc, 0.2), 0.0)], [0.2, cor.lerp(esc, 0.12)], [0.42, cor.lerp(cla, 0.3 if l == r.luz else 0.05)], [0.75, cor.lerp(esc, 0.25)], [1.0, esc.lerp(cor, 0.5)]]))
	s.recorta(d)
	if tex < 2:
		_fios(dentro, fora_, 15, 1.0, 0.03 if tex == 1 else 0.0)
	s.suave(Svg.curva(dentro), Color(esc.darkened(0.3), 0.55), 0.07, 4)
	s.borrao(fora_[3].lerp(dentro[3], 0.45), 0.16, 0.34, Color(cla.lerp(Color.WHITE, 0.2), (0.3 if l == r.luz else 0.12) * (0.5 if r.fino else 1.0)))
	s.fecha()
	if tex < 2:
		_soltos(fora_, 22, 0.24, 0.6)
		_pontas(dentro, fora_, 34)
	if tex >= 2:
		var cx: float = l * (lw + e.l * 0.4) * 0.95
		_cachos(d, Rect2(cx - 0.45, -0.5, 0.9, e.c + 0.6), 80, 0.07 if tex == 2 else 0.04)
		if r.fino:
			_borda_crespa(lado, 0.07 if tex == 2 else 0.04, 9 if tex == 2 else 16)
			return
		for i in 9:
			var q := lado[mini(i, lado.size() - 1)]
			s.pinta(Svg.oval(q, 0.07, 0.075), cor.lerp(esc, rng.randf_range(0.15, 0.6)))


static func _pico(y: float, c: float, l: float) -> float:
	return exp(-pow((y - c) / l, 2.0))


func _mecha(p: PackedVector2Array, larg: float, clara := 0.0) -> void:
	var d := Svg.fita(p, PackedFloat32Array([larg * 0.7, larg, larg * 0.75, 0.008]))
	s.forma(d, s.linear(p[0], p[-1], [[0.0, cor.lerp(esc, 0.35)], [0.45, cor.lerp(cla, 0.25 + clara)], [1.0, cor.lerp(esc, 0.2)]]))
	if not r.fino:
		s.traco(Svg.curva(p), Color(esc, 0.45), 0.012)
		return
	var tom := _sorte()
	for i in 7:
		var x := (i / 6.0 - 0.5) * larg
		var pts := PackedVector2Array()
		for k in p.size():
			var u := float(k) / (p.size() - 1)
			pts.append(p[k] + Vector2(x * (1.0 - u * 0.85), 0))
		_fio(pts, clampi(tom + rng.randi_range(-1, 2), 0, 5), [0.012, 0.008][i % 2])
	_solta(0.85)


func _franja() -> void:
	match e.get("f", ""):
		"reta":
			var cima := PackedVector2Array(); var baixo := PackedVector2Array()
			for i in 11:
				var fi := lerpf(-60, 60, i / 10.0)
				cima.append(fora(_ang(fi * 0.8), 0.7).lerp(nasce(fi), 0.45))
				var x := lerpf(-0.6, 0.6, i / 10.0)
				baixo.append(r.pos(x, -0.225 - 0.05 * absf(x) + (0.018 if i % 2 else 0.0) + 0.1 * smoothstep(0.42, 0.6, absf(x)), 0.05))
			_painel(cima, baixo, 26)
		"veu":
			for i in 11:
				var x := lerpf(-0.42, 0.42, i / 10.0)
				var t := r.pos(x * 0.45, -0.78, 0.05)
				_mecha(Svg.quad(t, r.pos(x * 0.8, -0.5, 0.12), r.pos(x * 1.12 + rng.randf_range(-0.03, 0.03), -0.17 + 0.05 * absf(x) + rng.randf_range(-0.03, 0.03), 0.06), 4), 0.062, 0.1)
		"curta":
			for i in 15:
				var x := lerpf(-0.5, 0.5, i / 14.0)
				_mecha(PackedVector2Array([r.pos(x * 0.86, -0.74, 0.03), r.pos(x * 0.95, -0.6, 0.06), r.pos(x + rng.randf_range(-0.03, 0.03), -0.47 + rng.randf_range(-0.03, 0.03), 0.04)]), 0.1)
		"caida":
			var v: float = signf(rng.randf() - 0.5)
			for i in 12:
				var x := lerpf(-0.54, 0.5, i / 11.0)
				var alvo := r.pos(x + v * rng.randf_range(0.02, 0.12), -0.24 + rng.randf_range(-0.1, 0.05) + 0.1 * absf(x), 0.07)
				_mecha(Svg.quad(fora(_ang(x * 60.0), 0.55).lerp(nasce(x * 85.0), 0.3), r.pos(x * 0.92, -0.62, 0.16), alvo, 4), rng.randf_range(0.11, 0.17), 0.1 * (i % 2))
		"lado", "lado_curto":
			var l := -signf(e.r) if r.sy <= 0.05 else 1.0
			var curto: bool = e.f == "lado_curto"
			var ini: Vector2 = nasce(-l * absf(e.r)).lerp(fora(_ang(-l * absf(e.r)), 0.8), 0.45)
			var cima := PackedVector2Array(); var baixo := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				var fi := lerpf(-l * absf(e.r), l * 74.0, t)
				cima.append(nasce(fi).lerp(fora(_ang(fi * 0.92), 0.95), 0.5 - 0.35 * t))
				var x := l * lerpf(-0.3, 0.63, t)
				var y := lerpf(-0.63, -0.5 if curto else -0.3, sin(t * PI * 0.5)) + (0.22 if curto else 0.32) * pow(t, 3.0)
				baixo.append(r.pos(x, y, 0.06))
			cima[0] = ini
			baixo[0] = ini + Vector2(l * 0.02, 0.05)
			_painel(cima, baixo, 20, true)
		"cortina", "cortina_curta":
			var fim := 0.05 if e.f == "cortina" else -0.12
			for l in [-1.0, 1.0]:
				var cima := PackedVector2Array(); var baixo := PackedVector2Array()
				for i in 8:
					var t := i / 7.0
					var fi := lerpf(e.r if absf(e.r) < 90 else 0.0, l * 72.0, t)
					cima.append(nasce(fi).lerp(fora(_ang(fi * 0.92), 0.9), 0.4 - 0.25 * t))
					var x: float = l * lerpf(0.0, 0.645, pow(t, 0.8)) + (sin(deg_to_rad(e.r)) * 0.6 * (1.0 - t) if absf(e.r) < 90 else 0.0)
					baixo.append(r.pos(x, lerpf(-0.63, -0.36, smoothstep(0.0, 0.6, t)) + (fim + 0.36) * pow(t, 3.0), 0.06))
				_painel(cima, baixo, 13, true)
		"topete":
			var cima := PackedVector2Array(); var baixo := PackedVector2Array()
			var larg := 34.0 if float(e.get("d", 0.0)) > 0.8 else 58.0
			for i in 11:
				var t := i / 10.0
				var fi := lerpf(-larg, larg, t)
				baixo.append(nasce(fi) + Vector2(0, 0.012))
				cima.append(fora(_ang(fi * 0.98 + 7.0), 1.18) + Vector2(0.02 * sin(i * 2.4), -0.02 * (i % 2)))
			_painel(cima, baixo, 24)
			s.borrao(fora(-90 + 20 * r.luz, 0.8), 0.3, 0.12, Color(cla.lerp(Color.WHITE, 0.25), 0.35), 14 * r.luz)
		"espeto":
			for fila in 3:
				var n := 21 - fila * 2
				for i in n:
					var fi := lerpf(-74, 74, (i + rng.randf_range(0.2, 0.8)) / n)
					var b := nasce(fi).lerp(fora(_ang(fi), 0.9), 0.78 - 0.3 * fila)
					var p := fora(_ang(fi + rng.randf_range(-9, 9)), rng.randf_range(1.25, 1.75) - 0.42 * fila)
					_mecha(PackedVector2Array([b, b.lerp(p, 0.55) + Vector2(rng.randf_range(-0.02, 0.02), 0), p]), rng.randf_range(0.07, 0.11), 0.12 * (i % 2))
		"rolos":
			for l in [-1.0, 1.0]:
				_bolo(fora(-90 + 27 * l, 0.6), 0.25)
		"nago":
			for i in 9:
				var fi := lerpf(-66, 66, i / 8.0)
				var a := nasce(fi)
				var b := fora(_ang(fi * 0.7), 1.0)
				var eixo := Svg.quad(a, a.lerp(b, 0.5) + Vector2(signf(fi) * 0.03, 0), b, 9)
				s.pinta(Svg.fita(eixo, PackedFloat32Array([0.04, 0.085, 0.08, 0.05])), cor)
				for k in 9:
					var g := (eixo[k + 1] - eixo[k]).normalized() * 0.03
					var h := Vector2(-g.y, g.x)
					s.traco(Svg.curva(PackedVector2Array([eixo[k] + h * 1.2 - g, eixo[k] + g, eixo[k] - h * 1.2 - g])), Color(cla if k % 2 else esc, 0.65), 0.013)


func _painel(cima: PackedVector2Array, baixo: PackedVector2Array, n: int, corre := false) -> void:
	var volta := baixo.duplicate()
	volta.reverse()
	var d := Svg.curva(cima) + "L" + Svg.curva(volta).substr(1) + "Z"
	var m := cima.size() / 2
	s.traco(Svg.curva(baixo), Color(r.sombra(1.1), 0.25), 0.05)
	s.forma(d, s.linear(cima[m], baixo[m], [[0.0, Color(cor, 0.0)], [0.3, Color(cor, 0.9)], [0.5, cor.lerp(cla, 0.34)], [1.0, cor.lerp(esc, 0.3)]]))
	s.recorta(d)
	if tex >= 2:
		s.fecha()
		var caixa := Rect2(cima[0], Vector2.ZERO)
		for v in cima + baixo:
			caixa = caixa.expand(v)
		_cachos(d, caixa, 60, 0.055 if tex == 2 else 0.035)
		return
	if corre:
		_fios(cima, baixo, n, 0.9)
	elif r.fino:
		for i in n * 7:
			var k := rng.randf() * (cima.size() - 1)
			var j := mini(int(k), cima.size() - 2)
			var a := cima[j].lerp(cima[j + 1], k - j)
			var b := baixo[j].lerp(baixo[j + 1], k - j) + Vector2(rng.randf_range(-0.03, 0.03), 0)
			_fio(Svg.quad(a, a.lerp(b, 0.5) + Vector2(rng.randf_range(-0.02, 0.02), 0), b, 4), _sorte(), rng.randf_range(0.007, 0.018))
		_solta()
	else:
		for i in n:
			var k := (i + rng.randf()) / n * (cima.size() - 1)
			var j := mini(int(k), cima.size() - 2)
			s.traco(Svg.reta([cima[j].lerp(cima[j + 1], k - j), baixo[j].lerp(baixo[j + 1], k - j)], false), Color(cla if i % 3 == 0 else esc, 0.42), rng.randf_range(0.008, 0.022))
	s.fecha()


func _tranca(p: PackedVector2Array, larg: float) -> void:
	var n := 13
	for i in n:
		var k := i / float(n - 1) * (p.size() - 1)
		var j := mini(int(k), p.size() - 2)
		var c := p[j].lerp(p[j + 1], k - j)
		var q := larg * (1.0 - 0.45 * i / n)
		for l in [-1.0, 1.0]:
			s.forma(Svg.oval(c + Vector2(l * q * 0.24, 0), q * 0.4, q * 0.56), s.linear(c - Vector2(q * 0.5, 0), c + Vector2(q * 0.5, 0), [[0.0, cla.lerp(cor, 0.4)], [1.0, esc]]), 1.0, 'transform="rotate(%s %s)"' % [Svg.g(-28 * l), Svg.pt(c)])
	s.traco(Svg.reta([p[-1] - Vector2(larg * 0.25, 0.02), p[-1] + Vector2(larg * 0.25, -0.02)], false), Color("b3262e"), 0.05)


func _dreads() -> void:
	for i in 22:
		var l := -1.0 if i % 2 else 1.0
		var t := (i / 2) / 10.0
		var x: float = lerpf(lw + e.l, 0.6, t)
		var c: float = e.c * rng.randf_range(0.82, 1.05)
		var p := PackedVector2Array([fora(_ang(l * lerpf(78, 40, t)), 0.9), r.proj(l * x, 0.1, 0.05), Vector2(l * (x + 0.02) + rng.randf_range(-0.03, 0.03), c * 0.6), Vector2(l * (x - 0.02) + rng.randf_range(-0.06, 0.06), c)])
		s.pinta(Svg.fita(p, PackedFloat32Array([0.07, 0.085, 0.08, 0.04])), cor.lerp(esc, rng.randf_range(0.0, 0.55)))
		s.traco(Svg.curva(p), Color(cla, 0.35), 0.014, 'stroke-dasharray="3 5"')


static func _fechada(v: PackedVector2Array) -> PackedVector2Array:
	var q := v.duplicate()
	q.append(v[0])
	return q


static func _iguais(n: int, x: float) -> PackedFloat32Array:
	var q := PackedFloat32Array()
	q.resize(n)
	q.fill(x)
	return q


## Óculos por cima de tudo.
func oculos() -> void:
	var t: String = r.p.oculos
	if t == "":
		return
	var arm := Color({"redondo": "2b2420", "quadrado": "15171a", "aviador": "c9a44c", "gatinho": "5a1a26", "escuro": "101113", "fino": "8d9297", "tartaruga": "5f3a1f"}.get(t, "15171a"))
	if r.p.get("oculos_cor", "") != "": arm = Color(r.p.oculos_cor)
	var lente := Color(0.08, 0.1, 0.12, 0.86) if t in ["escuro", "aviador", "esportivo"] else Color(0.8, 0.9, 1.0, 0.13)
	if r.p.get("lente", "") != "": lente = Color(Color(r.p.lente), 0.5)
	var larg := 0.032 if t in ["quadrado", "tartaruga", "gatinho", "escuro", "grande"] else 0.016
	for l in [-1.0, 1.0]:
		var pts := []
		match t:
			"redondo": pts = [[-0.19, 0.0], [-0.13, -0.15], [0.0, -0.2], [0.13, -0.15], [0.19, 0.0], [0.13, 0.15], [0.0, 0.2], [-0.13, 0.15]]
			"aviador": pts = [[-0.2, -0.1], [-0.05, -0.145], [0.16, -0.13], [0.22, -0.03], [0.17, 0.15], [0.02, 0.21], [-0.13, 0.13]]
			"hexagonal": pts = [[-0.2, 0.0], [-0.115, -0.15], [0.085, -0.15], [0.19, 0.0], [0.085, 0.155], [-0.115, 0.155]]
			"meia_lua": pts = [[-0.17, 0.05], [0.0, 0.045], [0.18, 0.05], [0.14, 0.17], [0.0, 0.2], [-0.13, 0.17]]
			"grande": pts = [[-0.215, -0.12], [-0.1, -0.2], [0.13, -0.2], [0.24, -0.12], [0.22, 0.13], [0.1, 0.23], [-0.1, 0.22], [-0.21, 0.11]]
			"esportivo": pts = [[-0.23, -0.07], [0.0, -0.115], [0.26, -0.1], [0.28, -0.02], [0.14, 0.1], [-0.08, 0.1], [-0.2, 0.05]]
			"gatinho": pts = [[-0.2, -0.07], [0.0, -0.12], [0.27, -0.19], [0.23, 0.02], [0.1, 0.13], [-0.1, 0.13], [-0.19, 0.05]]
			_: pts = [[-0.2, -0.12], [-0.16, -0.14], [0.17, -0.14], [0.215, -0.11], [0.2, 0.08], [0.14, 0.13], [-0.13, 0.13], [-0.19, 0.08]]
		var c := PackedVector2Array()
		for v in pts:
			c.append(r.pos(l * (r.olho_x + 0.012 + v[0] * 0.96), 0.02 + v[1] * 0.96, 0.09))
		var d := Svg.curva(c, true)
		if r.fino:      # a armação faz sombra na pele e a lente pega um reflexo da janela
			var desce := PackedVector2Array()
			for v in c: desce.append(v + Vector2(-r.luz * 0.018, 0.035))
			s.suave(Svg.fita(_fechada(desce), _iguais(desce.size() + 1, larg * 1.5)), Color(Fisico.sombra(r.pele, 0.9), 0.5), 0.02, 3)
		s.pinta(d, lente)
		if r.fino:
			s.recorta(d)
			var m0 := c[0].lerp(c[c.size() / 2], 0.5)
			for k in 2: s.pinta(Svg.reta([m0 + Vector2(-0.02 + k * 0.1, -0.3), m0 + Vector2(0.05 + k * 0.08, -0.3), m0 + Vector2(-0.1 + k * 0.08, 0.3), m0 + Vector2(-0.17 + k * 0.1, 0.3)]), Color(1, 1, 1, 0.1 - 0.04 * k))
			s.fecha()
		if t == "hexagonal" or t == "meia_lua": d = Svg.reta(c) if t == "hexagonal" else d
		if t != "sobrancelha": s.traco(d, arm, larg)
		else:   # armação só em cima, fio fino embaixo
			s.traco(d, arm.lightened(0.45), 0.01)
			s.traco(Svg.curva(PackedVector2Array([c[7], c[0], c[1], c[2], c[3], c[4]])), arm, 0.05)
		if t in ["escuro", "aviador"]:
			s.recorta(d)
			s.pinta(Svg.reta([c[0] + Vector2(0.02, -0.1), c[0] + Vector2(0.12, -0.1), c[0] + Vector2(0.02, 0.3), c[0] + Vector2(-0.08, 0.3)]), Color(1, 1, 1, 0.13))
			s.fecha()
		if r.fino:
			var sobe := PackedVector2Array()
			for v in c: sobe.append(v + Vector2(r.luz * larg * 0.2, -larg * 0.24))
			s.traco(Svg.curva(sobe, true), arm.lightened(0.45), larg * 0.22)
			# A haste sai da quina de fora e some atrás da orelha; do lado que o rosto esconde, para na beira da pele.
			var quina := c[0]
			for v in c:
				if v.x * l > quina.x * l: quina = v
			quina.y = minf(quina.y, c[0].y + 0.02)
			var fim := r.proj(l * r.meia(0.0) * 1.02, -0.03, 0.02)
			var beira := r.borda(-0.03, l).x
			if fim.x * l > beira * l: fim.x = beira
			if fim.x * l > quina.x * l:
				s.traco(Svg.reta([quina + Vector2(0, 0.03), fim + Vector2(0, 0.035)], false), Color(Fisico.sombra(r.pele, 0.9), 0.35), larg)
				s.traco(Svg.reta([quina, fim], false), arm, maxf(larg * 0.95, 0.02))
		else: s.traco(Svg.reta([r.pos(l * 0.52, -0.05, 0.07), r.proj(l * r.meia(0.0), -0.04, 0.0)], false), arm, larg * 0.9)
	s.traco(Svg.curva(PackedVector2Array([r.pos(-0.115, -0.02, 0.1), r.pos(0, -0.055, 0.14), r.pos(0.115, -0.02, 0.1)])), arm, larg)


## Chapéus e coberturas. A aba é uma elipse na altura da testa; a copa sobe dela.
func chapeu() -> void:
	if cha == "":
		return
	var c := Color(r.p.get("chapeu_cor", "3a2a20"))
	var es := c.darkened(0.4)
	var cl := c.lightened(0.18)
	var by := -0.52 * r.cp - r.sp * 0.6
	var cx := cen.x + 0.12 * r.sy
	var w := lw + 0.07
	var copa := func(h: float, topo_l: float, amassa: float) -> String:
		return Svg.curva(PackedVector2Array([Vector2(cx - w, by), Vector2(cx - w * 0.98, by), Vector2(cx - w * 0.93, by - h * 0.55), Vector2(cx - w * topo_l, by - h), Vector2(cx - w * 0.2, by - h + amassa), Vector2(cx + w * 0.2, by - h + amassa),
			Vector2(cx + w * topo_l, by - h), Vector2(cx + w * 0.93, by - h * 0.55), Vector2(cx + w * 0.98, by), Vector2(cx + w, by), Vector2(cx, by + 0.12)]), true)
	var gr := s.linear(Vector2(cx - w, 0), Vector2(cx + w, 0), [[0.0, cl if r.luz < 0 else es], [0.5, c], [1.0, es if r.luz < 0 else cl]])
	var aba := func(rx: float, ry: float, dy: float, curva_: float) -> void:
		var d := Svg.curva(PackedVector2Array([Vector2(cx - rx, by + dy - curva_), Vector2(cx - rx * 0.6, by + dy + ry * 0.7), Vector2(cx, by + dy + ry), Vector2(cx + rx * 0.6, by + dy + ry * 0.7), Vector2(cx + rx, by + dy - curva_), Vector2(cx + rx * 0.55, by + dy - ry * 0.35), Vector2(cx, by + dy - ry * 0.5), Vector2(cx - rx * 0.55, by + dy - ry * 0.35)]), true)
		s.forma(d, s.linear(Vector2(0, by - ry), Vector2(0, by + ry), [[0.0, es], [0.6, c], [1.0, cl]]))
	match cha:
		"fedora", "cowboy", "palha", "cartola", "coco":
			var h: float = {"fedora": 0.72, "cowboy": 0.8, "palha": 0.5, "cartola": 1.12, "coco": 0.68}[cha]
			s.forma(copa.call(h, 0.62 if cha in ["fedora", "cowboy"] else 0.9 if cha == "cartola" else 0.72 if cha == "coco" else 0.86, 0.09 if cha in ["fedora", "cowboy"] else (-0.08 if cha == "coco" else 0.0)), gr)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(cx - w, by - 0.14), Vector2(cx, by - 0.03), Vector2(cx + w, by - 0.14), Vector2(cx + w, by + 0.02), Vector2(cx, by + 0.13), Vector2(cx - w, by + 0.02)]), true), Color(r.p.get("fita_cor", "15110f")))
			aba.call({"fedora": 1.22, "cowboy": 1.5, "palha": 1.15, "cartola": 1.08, "coco": 1.0}[cha], 0.17, 0.05, {"fedora": 0.03, "cowboy": 0.24, "palha": 0.0, "cartola": 0.06, "coco": 0.07}[cha])
		"bone":
			s.forma(copa.call(0.6, 0.6, -0.06), gr)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(cx - w * 0.72 + r.sy * 0.3, by + 0.02), Vector2(cx + r.sy * 0.5, by - 0.03), Vector2(cx + w * 0.72 + r.sy * 0.3, by + 0.02), Vector2(cx + w * 0.55 + r.sy * 0.55, by + 0.24), Vector2(cx + r.sy * 0.6, by + 0.29), Vector2(cx - w * 0.55 + r.sy * 0.5, by + 0.24)]), true), es)
		"quepe", "capitao":
			s.forma(copa.call(0.42, 1.12, 0.0), gr)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(cx - w, by - 0.12), Vector2(cx, by - 0.02), Vector2(cx + w, by - 0.12), Vector2(cx + w, by + 0.02), Vector2(cx, by + 0.12), Vector2(cx - w, by + 0.02)]), true), Color("c9a44c"))
			s.pinta(Svg.oval(Vector2(cx + r.sy * 0.5, by - 0.18), 0.1, 0.12), Color("e3bd55"))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(cx - w * 0.7, by + 0.06), Vector2(cx, by + 0.08), Vector2(cx + w * 0.7, by + 0.06), Vector2(cx + w * 0.4, by + 0.24), Vector2(cx, by + 0.27), Vector2(cx - w * 0.4, by + 0.24)]), true), Color("101113"))
		"gorro":
			s.forma(copa.call(0.66, 0.6, -0.08), gr)
			for i in 11:
				var x := cx - w + (i + 0.5) * w * 2 / 11
				s.traco(Svg.reta([Vector2(x, by - 0.1), Vector2(x, by + 0.08)], false), Color(es, 0.6), 0.03)
		"coroa", "tiara":
			var ouro := Color("e8c04f") if cha == "coroa" else Color("dfe6ec")
			var h := 0.42 if cha == "coroa" else 0.26
			var p := PackedVector2Array([Vector2(cx - w, by - 0.02)])
			for i in 5:
				var x := cx - w + (i + 0.5) * w * 2 / 5
				p.append(Vector2(x, by - h - 0.06 * sin((i + 0.5) / 5 * PI)))
				p.append(Vector2(x + w / 5, by - h * 0.42 + 0.05 * sin((i + 1.0) / 5 * PI)))
			p.append(Vector2(cx + w, by - 0.02)); p.append(Vector2(cx + w * 0.5, by + 0.09)); p.append(Vector2(cx - w * 0.5, by + 0.09))
			s.forma(Svg.reta(p), s.linear(Vector2(cx - w, 0), Vector2(cx + w, 0), [[0.0, ouro.lightened(0.25)], [0.45, ouro], [1.0, ouro.darkened(0.45)]]))
			for i in 5:
				s.pinta(Svg.oval(Vector2(cx - w + (i + 0.5) * w * 2 / 5, by - 0.06 + 0.06 * sin((i + 0.5) / 5 * PI)), 0.04, 0.045), Color(["b3202c", "2f5fb3", "2f8a5b"][i % 3]))
		"elmo", "capacete_mil":
			s.forma(copa.call(0.62, 0.62, -0.09), gr)
			if cha == "elmo":
				s.pinta(Svg.reta([Vector2(cx - 0.05 + r.sy * 0.7, by - 0.1), Vector2(cx + 0.05 + r.sy * 0.7, by - 0.1), Vector2(cx + 0.045 + r.sy * 0.75, by + 0.72), Vector2(cx - 0.045 + r.sy * 0.75, by + 0.72)]), c)
				s.traco(Svg.curva(PackedVector2Array([Vector2(cx - w, by), Vector2(cx, by + 0.11), Vector2(cx + w, by)])), cl, 0.06)
			else:
				aba.call(w * 1.1, 0.12, 0.04, -0.03)
		"turbante":
			for i in 6:
				var y := by + 0.02 - i * 0.12
				var k := w * (1.08 - 0.02 * i * i)
				s.forma(Svg.curva(PackedVector2Array([Vector2(cx - k, y - 0.1), Vector2(cx, y + 0.02 - 0.03 * i), Vector2(cx + k, y - 0.12), Vector2(cx + k * 0.8, y - 0.28), Vector2(cx, y - 0.24), Vector2(cx - k * 0.8, y - 0.26)]), true), s.linear(Vector2(cx - k, y), Vector2(cx + k, y), [[0.0, cl], [0.5, c.lerp(es, 0.15 * (i % 2))], [1.0, es]]))
			s.pinta(Svg.oval(Vector2(cx + r.sy * 0.6, by - 0.2), 0.06, 0.08), Color("e3bd55"))
		"hijab", "capuz":
			var fo := PackedVector2Array(); var de := PackedVector2Array()
			for i in 13:
				var fi := lerpf(-150, 150, i / 12.0)
				var a := deg_to_rad(fi - 90)
				fo.append(Vector2(cx, 0.02) + Vector2(cos(a) * (w + 0.16), sin(a) * (1.18 if cha == "hijab" else 1.3)))
				de.append(Vector2(r.sy * 0.32, 0.12) + Vector2(cos(a) * r.meia(0.1) * 0.93, sin(a) * (0.8 if cha == "hijab" else 0.86)))
			de.reverse()
			s.forma(Svg.curva(fo) + "L" + Svg.curva(de).substr(1) + "Z", gr)
			for i in 5:
				s.traco(Svg.curva(Svg.quad(fo[2 + i * 2], fo[2 + i * 2].lerp(Vector2.ZERO, 0.12) + Vector2(0.05, 0.05), de[de.size() - 3 - i * 2], 4)), Color(es, 0.4), 0.025)
		"capacete_esp":
			s.traco(Svg.oval(Vector2(cx * 0.4, 0.05), 1.12, 1.2), Color("e4e8ec"), 0.12)
			s.forma(Svg.oval(Vector2(cx * 0.4, 0.05), 1.08, 1.16), s.linear(Vector2(-1, -1), Vector2(1, 1), [[0.0, Color(0.75, 0.9, 1.0, 0.3)], [0.4, Color(0.75, 0.9, 1.0, 0.04)], [1.0, Color(0.1, 0.2, 0.35, 0.28)]]))
			s.traco(Svg.curva(PackedVector2Array([Vector2(-0.82, -0.45), Vector2(-0.62, -0.78), Vector2(-0.3, -0.98)])), Color(1, 1, 1, 0.75), 0.06)
