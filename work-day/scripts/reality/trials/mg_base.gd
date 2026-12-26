extends RefCounted
## Base dos minigames. `h` é o anfitrião (pincéis, som, partículas, teclado e mouse em tela virtual 1280x720).
## raw() devolve o desempenho bruto e `curve` (pontos bruto -> nota) calibra: jogador médio 0,5 a 0,65; ótimo 0,85+.
## bot(p, dt) joga sozinho com perícia p (0..1) usando as mesmas entradas do jogador.

const C_MAG := Color("ff2e7e")
const C_CYAN := Color("19e3ff")
const C_YEL := Color("ffc93c")
const C_GREEN := Color("3df08f")
const C_WHITE := Color("f4f6ff")
const C_DIM := Color("9aa5d6")
const C_PANEL := Color("161d40")
const C_LINE := Color("2c3670")
const C_DARK := Color("0a0e22")

var h
var rng := RandomNumberGenerator.new()
var title := ""
var hint := ""
var time_total := 40.0
var t := 0.0
var done := false
var dif := 0.5
var bonus := 0.5
var d := 0.5
var curve := [[0.0, 0.0], [1.0, 1.0]]


func setup() -> void: pass
func tick(_dt: float) -> void: pass
func key(_k: String, _down: bool) -> void: pass
func click(_p: Vector2, _down: bool) -> void: pass
func draw() -> void: pass
func raw() -> float: return 0.0
func bot(_p: float, _dt: float) -> void: pass
func hud() -> String: return ""
func summary() -> String: return ""


func score() -> float:
	var r := raw()
	if r <= curve[0][0]:
		return curve[0][1]
	for i in range(1, curve.size()):
		if r <= curve[i][0]:
			return remap(r, curve[i - 1][0], curve[i][0], curve[i - 1][1], curve[i][1])
	return curve[-1][1]


func held(a: String, b := "") -> bool:
	return h.held.get(a, false) or (b != "" and h.held.get(b, false))


## Número com vírgula, como se escreve aqui.
func num(x: float) -> String:
	return ("%.1f" % x).replace(".", ",")


func gauss(s: float) -> float:
	return rng.randfn(0.0, s)


## Boneco do participante. arms/legs: [ângulo esquerdo, direito] a partir do ombro/quadril, 0 = para baixo.
func person(p: Vector2, s: float, shirt: Color, lean := 0.0, arms := [0.4, -0.4], legs := [0.18, -0.18], bend := 0.0, skin := Color("c98a5e"), sad := false) -> void:
	h.push_xf(p, lean, Vector2(s, s))
	var hip := Vector2(0, -52 + bend * 14)
	var neck := hip + Vector2(0, -50)
	var pants := Color("28305f")
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var a: float = legs[i]
		var o := hip + Vector2(side * 8, 0)
		var knee := o + Vector2(sin(-a) * 26 + side * bend * 10, cos(a) * 26)
		var foot := Vector2(o.x + sin(-a) * 50, 0) if absf(a) < 0.8 else knee + Vector2(sin(-a) * 24, cos(a) * 24)
		h.limb(o, knee, 14, pants)
		h.limb(knee, foot, 12, pants.lightened(0.06))
		h.limb(foot + Vector2(0, -2), foot + Vector2(side * 7, -2), 9, C_WHITE)
	h.limb(hip + Vector2(0, -6), neck + Vector2(0, 8), 32, shirt)
	h.limb(neck + Vector2(-9, 6), neck + Vector2(9, 6), 20, shirt)
	h.draw_rect(Rect2(hip + Vector2(-15, -14), Vector2(30, 12)), shirt)
	h.limb(hip + Vector2(-8, 2), hip + Vector2(8, 2), 17, pants)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var a: float = arms[i]
		var o := neck + Vector2(side * 17, 6)
		var el := o + Vector2(sin(-a), cos(a)) * 22
		var ha := el + Vector2(sin(-a * 1.15), cos(a * 1.15)) * 22
		h.limb(o, el, 11, shirt.darkened(0.12))
		h.limb(el, ha, 9, skin)
	h.limb(neck, neck + Vector2(0, -8), 11, skin.darkened(0.15))
	var head := neck + Vector2(0, -24)
	h.disc(head, 17, skin)
	h.draw_arc(head + Vector2(0, -3), 14.5, PI * 1.02, PI * 1.98, 20, Color("2a1a14"), 9.0, true)
	h.disc(head + Vector2(-6, 0), 2.1, Color("161020"))
	h.disc(head + Vector2(6, 0), 2.1, Color("161020"))
	if sad:
		h.draw_arc(head + Vector2(0, 11), 4.5, PI * 1.1, PI * 1.9, 10, Color("7a2f2a"), 2.0, true)
	else:
		h.draw_arc(head + Vector2(0, 5), 5.0, PI * 0.12, PI * 0.88, 10, Color("7a2f2a"), 2.0, true)
	h.reset_xf()


func star(p: Vector2, r: float, c: Color, pts := 5, inner := 0.45, rot := 0.0) -> void:
	var v := PackedVector2Array()
	for i in pts * 2:
		var a := rot - PI / 2 + PI * i / pts
		v.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * inner))
	h.draw_colored_polygon(v, c)
	v.append(v[0])
	h.draw_polyline(v, c, 1.5, true)


## Símbolos desenhados por código, usados em cartas, alvos e caixas.
func icon(i: int, p: Vector2, r: float, c: Color) -> void:
	match i:
		0: star(p, r, c)
		1:
			h.disc(p, r * 0.52, c)
			for k in 8:
				var a := TAU * k / 8.0
				var v := Vector2(cos(a), sin(a))
				h.draw_line(p + v * r * 0.68, p + v * r, c, r * 0.16, true)
		2: # chave
			h.ring(p + Vector2(-r * 0.45, 0), r * 0.36, c, r * 0.2)
			h.draw_line(p + Vector2(-r * 0.1, 0), p + Vector2(r * 0.95, 0), c, r * 0.2, true)
			h.draw_line(p + Vector2(r * 0.85, 0), p + Vector2(r * 0.85, r * 0.42), c, r * 0.18, true)
			h.draw_line(p + Vector2(r * 0.5, 0), p + Vector2(r * 0.5, r * 0.34), c, r * 0.18, true)
		3: # coroa
			h.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.9, -0.45) * r, p + Vector2(-0.45, 0.1) * r, p + Vector2(0, -0.8) * r,
				p + Vector2(0.45, 0.1) * r, p + Vector2(0.9, -0.45) * r, p + Vector2(0.7, 0.65) * r, p + Vector2(-0.7, 0.65) * r]), c)
			for x: Vector2 in [Vector2(-0.9, -0.5), Vector2(0, -0.85), Vector2(0.9, -0.5)]:
				h.disc(p + x * r, r * 0.13, c)
		4: # coração
			var v := PackedVector2Array()
			for k in 40:
				var a := TAU * k / 40.0
				v.append(p + Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * r / 17.0)
			h.draw_colored_polygon(v, c)
		5: # lua
			var v := PackedVector2Array()
			for k in 25:
				var a := lerpf(-PI * 0.6, PI * 0.6, k / 24.0) + PI
				v.append(p + Vector2(cos(a), sin(a)) * r * 0.95)
			for k in 25:
				var a := lerpf(PI * 0.5, -PI * 0.5, k / 24.0) + PI
				v.append(p + Vector2(r * 0.28 + cos(a) * r * 0.62, sin(a) * r * 0.9))
			h.draw_colored_polygon(v, c)
		6: # raio
			h.draw_colored_polygon(PackedVector2Array([p + Vector2(0.25, -1) * r, p + Vector2(-0.6, 0.15) * r, p + Vector2(-0.05, 0.15) * r,
				p + Vector2(-0.25, 1) * r, p + Vector2(0.6, -0.2) * r, p + Vector2(0.08, -0.2) * r]), c)
		7: # gota
			var v := PackedVector2Array([p + Vector2(0, -r)])
			for k in 21:
				var a := lerpf(-0.25, PI + 0.25, k / 20.0)
				v.append(p + Vector2(cos(a) * r * 0.62, r * 0.32 + sin(a) * r * 0.62))
			h.draw_colored_polygon(v, c)
		8: # casa
			h.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.95, 0) * r, p + Vector2(0, -0.9) * r, p + Vector2(0.95, 0) * r]), c)
			h.draw_rect(Rect2(p + Vector2(-0.65, 0) * r, Vector2(1.3, 0.8) * r), c)
			h.draw_rect(Rect2(p + Vector2(-0.17, 0.25) * r, Vector2(0.34, 0.55) * r), C_DARK)
		9: # olho
			var v := PackedVector2Array()
			for k in 17:
				v.append(p + Vector2(lerpf(-1, 1, k / 16.0), -sin(PI * k / 16.0) * 0.62) * r)
			for k in range(1, 16):
				v.append(p + Vector2(lerpf(1, -1, k / 16.0), sin(PI * k / 16.0) * 0.62) * r)
			h.draw_colored_polygon(v, c)
			h.disc(p, r * 0.38, C_DARK)
			h.disc(p + Vector2(-0.1, -0.1) * r, r * 0.13, c)
		_:
			h.disc(p, r * 0.7, c)


## Plateia em silhueta no rodapé do palco.
func crowd(y: float, c: Color) -> void:
	for i in 34:
		var x := -40.0 + i * 41.0
		var b := absf(sin(h.life * 2.2 + i * 1.9)) * 5.0
		h.disc(Vector2(x, y - 14 - b), 13, c)
		h.disc(Vector2(x, y + 14 - b), 22, c)
	h.draw_rect(Rect2(-600, y + 14, 2500, 400), c)
