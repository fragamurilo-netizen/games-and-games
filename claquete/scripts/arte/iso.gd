class_name Iso
extends RefCounted
## Peças do mundo isométrico em metros. x cresce para baixo e à direita da tela, y para baixo e à esquerda, z para cima.
## A luz vem da esquerda: a face y (esquerda) é clara, a face x (direita) é escura.

const KX := 0.8165
const KY := 0.4082

var s: Svg
var e := 20.0          ## pixels por metro
var noite := false     ## na camada da noite só as luzes são desenhadas
var rng := RandomNumberGenerator.new()


func _init(folha: Svg, escala := 20.0, so_luz := false) -> void:
	s = folha
	e = escala
	noite = so_luz
	rng.seed = 3


static func proj(x: float, y: float, z: float, esc: float) -> Vector2:
	return Vector2((x - y) * KX, (x + y) * KY - z) * esc


func p(x: float, y: float, z := 0.0) -> Vector2:
	return Vector2((x - y) * KX, (x + y) * KY - z) * e


func _m(a: float, b: float, c: float, d: float, o: Vector2) -> void:
	s.abre('transform="matrix(%s %s %s %s %s)"' % [Svg.g(a), Svg.g(b), Svg.g(c), Svg.g(d), Svg.pt(o)])


## Abre um plano para desenhar em 2D, em metros*e: na parede y, u anda com x e v desce.
func na_y(x0: float, y: float, z1: float) -> void:
	_m(KX, KY, 0, 1, p(x0, y, z1))


## Na parede x, u anda do canto da frente (y1) para o fundo.
func na_x(x: float, y1: float, z1: float) -> void:
	_m(KX, -KY, 0, 1, p(x, y1, z1))


func no_chao(x: float, y: float, z := 0.0) -> void:
	_m(KX, KY, -KX, KY, p(x, y, z))


func poli(pts: Array, c, alfa := 1.0) -> void:
	if noite:
		return
	var v := PackedVector2Array()
	for q in pts:
		v.append(p(q[0], q[1], q[2] if q.size() > 2 else 0.0))
	if c is Color:
		s.pinta(Svg.reta(v), Color(c, c.a * alfa))
		s.traco(Svg.reta(v), Color(c.darkened(0.2), 0.5 * alfa * c.a), 0.6)
	else:
		s.forma(Svg.reta(v), c, alfa)


func face_y(x0: float, x1: float, y: float, z0: float, z1: float, c: Color) -> void:
	if noite:
		return
	var v := [p(x0, y, z0), p(x1, y, z0), p(x1, y, z1), p(x0, y, z1)]
	s.forma(Svg.reta(PackedVector2Array(v)), s.linear(p(x0, y, z1), p(x0, y, z0), [[0.0, c.lightened(0.05)], [1.0, c.darkened(0.1)]]))


func face_x(x: float, y0: float, y1: float, z0: float, z1: float, c: Color) -> void:
	if noite:
		return
	var v := [p(x, y1, z0), p(x, y0, z0), p(x, y0, z1), p(x, y1, z1)]
	var k := Color(c.r * 0.68, c.g * 0.69, c.b * 0.76)
	s.forma(Svg.reta(PackedVector2Array(v)), s.linear(p(x, y0, z1), p(x, y0, z0), [[0.0, k.lightened(0.04)], [1.0, k.darkened(0.12)]]))


func topo(x0: float, y0: float, x1: float, y1: float, z: float, c: Color) -> void:
	poli([[x0, y0, z], [x1, y0, z], [x1, y1, z], [x0, y1, z]], c)


func caixa(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, ct = null) -> void:
	face_y(x, x + w, y + d, z, z + h, c)
	face_x(x + w, y, y + d, z, z + h, c)
	topo(x, y, x + w, y + d, z + h, ct if ct != null else c.lightened(0.16))


## Sombra no chão, para a direita.
func sombra(x: float, y: float, w: float, d: float, h: float, forca := 0.26) -> void:
	if noite:
		return
	var k := minf(h * 0.42, 9.0)
	s.pinta(Svg.reta([p(x, y + d), p(x + w, y + d), p(x + w + k, y + d - k * 0.35), p(x + w + k, y - k * 0.35), p(x + w, y), p(x, y)]), Color(0.06, 0.09, 0.16, forca))


func cilindro(x: float, y: float, z: float, r: float, h: float, c: Color, topo_c = null) -> void:
	if noite:
		return
	var b := p(x, y, z); var t := p(x, y, z + h)
	var rx := r * 1.1547 * e; var ry := r * 0.5774 * e
	s.forma("M%sL%sA%s %s 0 0 0 %sL%sA%s %s 0 0 1 %sZ" % [Svg.pt(t + Vector2(-rx, 0)), Svg.pt(b + Vector2(-rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(b + Vector2(rx, 0)), Svg.pt(t + Vector2(rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(t + Vector2(-rx, 0))],
		s.linear(b - Vector2(rx, 0), b + Vector2(rx, 0), [[0.0, c.darkened(0.08)], [0.3, c.lightened(0.16)], [1.0, c.darkened(0.42)]]))
	s.pinta(Svg.oval(t, rx, ry), topo_c if topo_c != null else c.lightened(0.18))


func cone(x: float, y: float, z: float, r: float, h: float, c: Color) -> void:
	if noite:
		return
	var b := p(x, y, z); var t := p(x, y, z + h)
	var rx := r * 1.1547 * e; var ry := r * 0.5774 * e
	s.forma("M%sL%sA%s %s 0 0 0 %sZ" % [Svg.pt(t), Svg.pt(b + Vector2(-rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(b + Vector2(rx, 0))], s.linear(b - Vector2(rx, 0), b + Vector2(rx, 0), [[0.0, c.lightened(0.12)], [1.0, c.darkened(0.4)]]))


func bola(x: float, y: float, z: float, r: float, c: Color) -> void:
	if noite:
		return
	var o := p(x, y, z)
	s.forma(Svg.oval(o, r * e, r * e), s.radial(o + Vector2(-0.35, -0.4) * r * e, r * 1.5 * e, [[0.0, c.lightened(0.24)], [0.5, c], [1.0, c.darkened(0.42)]]))


## Telhado de duas águas com a cumeeira ao longo de x.
func telhado(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, beiral := 0.5) -> void:
	var b := beiral
	var m := y + d * 0.5
	poli([[x + w, y, z], [x + w, y + d, z], [x + w, m, z + h]], Color(0.82, 0.8, 0.76).darkened(0.25))
	poli([[x - b, y - b, z - b * 0.3], [x + w + b, y - b, z - b * 0.3], [x + w + b, m, z + h], [x - b, m, z + h]], c.darkened(0.3))
	poli([[x - b, y + d + b, z - b * 0.3], [x + w + b, y + d + b, z - b * 0.3], [x + w + b, m, z + h], [x - b, m, z + h]], c)
	if noite:
		return
	for i in 5:
		var t := (i + 1) / 6.0
		s.traco(Svg.reta([p(x - b, lerpf(y + d + b, m, t), lerpf(z, z + h, t)), p(x + w + b, lerpf(y + d + b, m, t), lerpf(z, z + h, t))], false), Color(0, 0, 0, 0.12), 1.0)


## Telhado em arco dos estúdios de som, cumeeira ao longo de x.
func arco(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, parede: Color) -> void:
	var n := 12
	var frente := []
	for i in n + 1:
		var a := PI * i / n
		frente.append([x + w, y + d * 0.5 + cos(a) * d * 0.5, z + sin(a) * h])
	poli(frente, Color(parede.r * 0.68, parede.g * 0.69, parede.b * 0.76))
	for i in range(n, 0, -1):
		var a := PI * i / n; var b := PI * (i - 1) / n
		var ya := y + d * 0.5 + cos(a) * d * 0.5; var yb := y + d * 0.5 + cos(b) * d * 0.5
		var lum := cos((a + b) * 0.5) * 0.5 + 0.5
		var k := c.darkened(0.34 * (1.0 - lum)).lightened(0.16 * lum * sin((a + b) * 0.5))
		poli([[x, ya, z + sin(a) * h], [x + w, ya, z + sin(a) * h], [x + w, yb, z + sin(b) * h], [x, yb, z + sin(b) * h]], k)
	if not noite:
		for i in range(1, int(w / 2.4)):
			var pts := PackedVector2Array()
			for j in range(0, n + 1):
				var a := PI * j / n
				pts.append(p(x + i * 2.4, y + d * 0.5 + cos(a) * d * 0.5, z + sin(a) * h))
			s.traco(Svg.curva(pts), Color(0, 0, 0, 0.13), 1.2)


## Desenhos chapados (para usar dentro de na_x, na_y e no_chao). Medidas em metros.
func r2(x: float, y: float, w: float, h: float, c: Color, r := 0.0) -> void:
	if not noite:
		s.pinta(Svg.ret(x * e, y * e, w * e, h * e, r * e), c)


func luz2(x: float, y: float, w: float, h: float, c: Color, r := 0.0) -> void:
	if noite:
		s.pinta(Svg.ret(x * e, y * e, w * e, h * e, r * e), c)


func janela(x: float, y: float, w: float, h: float, acesa := true, mold := Color("e9e4d8"), vidro := Color("6f93a8")) -> void:
	if noite:
		if acesa:
			s.pinta(Svg.ret(x * e, y * e, w * e, h * e), Color(1.0, rng.randf_range(0.74, 0.88), rng.randf_range(0.42, 0.62), 0.95))
			s.traco(Svg.reta([Vector2(x + w * 0.5, y) * e, Vector2(x + w * 0.5, y + h) * e], false), Color(0.35, 0.2, 0.08, 0.8), 0.07 * e)
		return
	r2(x - 0.1, y - 0.1, w + 0.2, h + 0.2, mold)
	s.forma(Svg.ret(x * e, y * e, w * e, h * e), s.linear(Vector2(x, y) * e, Vector2(x + w, y + h) * e, [[0.0, vidro.lightened(0.35)], [0.5, vidro], [1.0, vidro.darkened(0.35)]]))
	s.traco(Svg.reta([Vector2(x + w * 0.5, y) * e, Vector2(x + w * 0.5, y + h) * e], false), mold, 0.07 * e)


## Letreiros em outra língua, só para peças de divulgação: {"PALÁCIO": "PALACE"}.
static var troca_letreiro := {}


func texto(t: String, fonte: String, tam: float, x: float, y: float, c: Color, ancora := 0.5, brilha := false, espaco := 0.0) -> void:
	if noite and not brilha:
		return
	t = troca_letreiro.get(t, t)
	var d := Letras.caminho(t, fonte, tam * e, Vector2(x, y) * e, ancora, espaco)
	if noite:
		s.abre(s.filtro(0.12 * e)); s.pinta(d, Color(c, 0.9)); s.fecha()
	s.pinta(d, c)


func placa(t: String, fonte: String, tam: float, x: float, y: float, fundo: Color, c: Color, brilha := true) -> void:
	t = troca_letreiro.get(t, t)
	var w := Letras.largura(t, fonte, tam)
	r2(x - w * 0.5 - tam * 0.45, y - tam * 1.08, w + tam * 0.9, tam * 1.42, fundo, 0.1)
	texto(t, fonte, tam, x, y, c, 0.5, brilha)


# ---------------------------------------------------------------- objetos

func arvore(x: float, y: float, t := 1.0, c := Color("4f7d4a")) -> void:
	sombra(x - 0.5, y - 0.5, 1.4 * t, 1.4 * t, 5.0 * t, 0.2)
	cilindro(x, y, 0, 0.16 * t, 2.0 * t, Color("6d4c34"))
	for q in [[0.0, 0.0, 3.5, 1.5], [-0.7, 0.5, 3.0, 1.1], [0.8, -0.4, 3.1, 1.15], [0.1, 0.2, 4.6, 1.05]]:
		bola(x + q[0] * t, y + q[1] * t, q[2] * t, q[3] * t, c.lightened(rng.randf_range(-0.04, 0.07) + 0.03))


func palmeira(x: float, y: float, t := 1.0) -> void:
	if noite:
		return
	sombra(x - 0.3, y - 0.3, 0.8, 0.8, 8.0 * t, 0.16)
	var h := 7.0 * t
	var b := p(x, y); var m := p(x + 0.15, y - 0.1, h * 0.5); var c := p(x + 0.05, y, h)
	s.pinta(Svg.fita(Svg.quad(b, m, c), PackedFloat32Array([0.42 * e * t, 0.28 * e * t, 0.24 * e * t])), Color("8d7255"))
	for i in 9:
		s.traco(Svg.reta([b.lerp(c, i / 9.0) + Vector2(-0.14, 0) * e * t, b.lerp(c, i / 9.0) + Vector2(0.14, 0.05) * e * t], false), Color(0.3, 0.2, 0.12, 0.35), 1.3)
	for i in 11:
		var a := TAU * i / 11.0 + 0.2
		var d := Vector2(cos(a) * 2.5, sin(a) * 1.15) * e * t
		var pts := Svg.quad(c, c + d * 0.55 + Vector2(0, -1.0) * e * t, c + d + Vector2(0, 0.75) * e * t)
		s.pinta(Svg.fita(pts, PackedFloat32Array([0.12 * e * t, 0.62 * e * t, 0.5 * e * t, 1.0])), Color("3f7a47").lightened(0.16 if sin(a) < 0 else 0.0).darkened(0.1 * (i % 2)))


func poste(x: float, y: float, h := 4.6) -> void:
	if noite:
		var o := p(x, y, h)
		s.forma(Svg.oval(o, 2.6 * e, 2.6 * e), s.radial(o, 2.6 * e, [[0.0, Color(1, 0.86, 0.55, 0.75)], [0.25, Color(1, 0.8, 0.45, 0.28)], [1.0, Color(1, 0.75, 0.4, 0.0)]]))
		s.forma(Svg.oval(p(x, y), 3.6 * e, 1.8 * e), s.radial(p(x, y), 3.6 * e, [[0.0, Color(1, 0.85, 0.55, 0.38)], [1.0, Color(1, 0.8, 0.5, 0.0)]]))
		s.pinta(Svg.oval(o, 0.2 * e, 0.2 * e), Color(1, 0.97, 0.85))
		return
	s.traco(Svg.reta([p(x, y), p(x, y, h)], false), Color("2f3439"), 0.13 * e)
	cilindro(x, y, 0, 0.16, 0.4, Color("2f3439"))
	s.pinta(Svg.oval(p(x, y, h), 0.24 * e, 0.27 * e), Color("f4ecd2"))


func carro(x: float, y: float, c: Color, ao_longo_x := true, tipo := "sedan") -> void:
	var w := 4.3; var d := 1.8
	if tipo == "van":
		w = 5.4; d = 2.1
	elif tipo == "caminhao":
		w = 8.4; d = 2.5
	elif tipo == "limusine":
		w = 7.4; d = 1.9
	elif tipo == "carrinho":
		w = 2.4; d = 1.3
	var a := w if ao_longo_x else d
	var b := d if ao_longo_x else w
	sombra(x, y, a, b, 1.5, 0.28)
	for k in [0.18, 0.8]:
		var px: float = x + (w * k if ao_longo_x else d)
		var py: float = y + (d if ao_longo_x else w * k)
		if not noite:
			var o := p(px, py, 0.33)
			s.pinta(Svg.oval(o, 0.3 * e, 0.36 * e), Color("15171a")); s.pinta(Svg.oval(o, 0.14 * e, 0.17 * e), Color("8c949b"))
	match tipo:
		"caminhao":
			if ao_longo_x:
				caixa(x, y, 0.5, w * 0.72, d, 2.7, Color("eceae4")); caixa(x + w * 0.74, y + 0.1, 0.45, w * 0.26, d - 0.2, 1.9, c)
			else:
				caixa(x, y, 0.5, d, w * 0.72, 2.7, Color("eceae4")); caixa(x + 0.1, y + w * 0.74, 0.45, d - 0.2, w * 0.26, 1.9, c)
		"van":
			caixa(x, y, 0.4, a, b, 1.75, c)
		"carrinho":
			caixa(x, y, 0.3, a, b, 0.55, c); caixa(x + 0.1, y + 0.1, 1.75, a - 0.2, b - 0.2, 0.1, Color("f2f0ea"))
			if not noite:
				for q in [[0.15, 0.15], [a - 0.15, 0.15], [0.15, b - 0.15], [a - 0.15, b - 0.15]]:
					s.traco(Svg.reta([p(x + q[0], y + q[1], 0.8), p(x + q[0], y + q[1], 1.75)], false), Color("d5d8da"), 1.6)
		_:
			caixa(x, y, 0.35, a, b, 0.62, c)
			var i := 0.22 * w
			var cab := Color("7fa2b5")
			if ao_longo_x:
				caixa(x + i, y + 0.14, 0.97, w * 0.52, d - 0.28, 0.52, cab, c.lightened(0.1))
			else:
				caixa(x + 0.14, y + i, 0.97, d - 0.28, w * 0.52, 0.52, cab, c.lightened(0.1))
	if noite:
		var o := p(x + a, y + b * 0.5, 0.6) if ao_longo_x else p(x + a * 0.5, y + b, 0.6)
		s.forma(Svg.oval(o, 0.9 * e, 0.5 * e), s.radial(o, 0.9 * e, [[0.0, Color(1, 0.95, 0.8, 0.7)], [1.0, Color(1, 0.9, 0.7, 0.0)]]))


func trailer(x: float, y: float, c := Color("e7ebee")) -> void:
	sombra(x, y, 6.2, 2.3, 2.6)
	caixa(x, y, 0.45, 6.2, 2.3, 2.3, c)
	na_y(x, y + 2.3, 2.75)
	r2(0, 1.25, 6.2, 0.22, Color("b0203a"))
	janela(0.6, 0.45, 1.1, 0.65); janela(4.4, 0.45, 1.1, 0.65)
	r2(2.6, 0.35, 0.85, 1.85, Color("51606b"))
	var est := PackedVector2Array()
	for i in 10:
		est.append(Vector2(3.02, 0.95) * e + Vector2.from_angle(-PI / 2 + i * PI / 5) * (0.28 if i % 2 == 0 else 0.12) * e)
	if not noite:
		s.pinta(Svg.reta(est), Color("f5c542"))
	s.fecha()


func refletor(x: float, y: float, h := 3.2, graus := 0.0) -> void:
	if not noite:
		for a in [0.0, 2.1, 4.2]:
			s.traco(Svg.reta([p(x, y, h * 0.35), p(x + cos(a) * 0.6, y + sin(a) * 0.6)], false), Color("24282c"), 1.8)
		s.traco(Svg.reta([p(x, y, h * 0.2), p(x, y, h)], false), Color("2f3439"), 2.4)
		var o := p(x, y, h)
		s.em(o, 1.0, graus)
		s.pinta(Svg.ret(-0.42 * e, -0.3 * e, 0.7 * e, 0.6 * e, 0.08 * e), Color("24282c"))
		s.pinta(Svg.ret(0.24 * e, -0.36 * e, 0.12 * e, 0.72 * e), Color("fff3c9"))
		s.fecha()


func cone_transito(x: float, y: float) -> void:
	cone(x, y, 0, 0.22, 0.6, Color("e4652a"))


func caixote(x: float, y: float, t := 0.9, c := Color("a57b48")) -> void:
	caixa(x, y, 0, t, t, t, c)
	na_y(x, y + t, t); r2(0.08, t * 0.42, t - 0.16, 0.1, c.darkened(0.3)); s.fecha()


func banco(x: float, y: float) -> void:
	caixa(x, y, 0.35, 1.7, 0.45, 0.1, Color("8a5f38")); caixa(x, y - 0.05, 0.45, 1.7, 0.08, 0.5, Color("8a5f38"))


func canteiro(x: float, y: float, w: float, d: float) -> void:
	caixa(x, y, 0, w, d, 0.3, Color("c9c2b4"), Color("5d8a4e"))
	for i in int(w * d * 1.3):
		var q := p(x + rng.randf_range(0.2, w - 0.2), y + rng.randf_range(0.2, d - 0.2), 0.45)
		if not noite:
			s.pinta(Svg.oval(q, 0.13 * e, 0.13 * e), Color(["d9455a", "f2c230", "f4efe4", "c46ab0"][i % 4]))
