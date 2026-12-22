class_name LeisureScreens
extends RefCounted
## Sites, vídeos, jogos e janelas suspeitas desenhados dentro dos monitores da equipe. O texto vem
## de data/computer/na_tela.json, o placar vem do jogo em andamento (PcGames) e o tempo é o relógio
## do escritório: pausou o jogo, pausou a tela. Site adulto só existe como mancha borrada e tarja.

const UI := preload("res://scripts/ui/office_theme.gd")
const INK := Color("1c2430")
const MUTED := Color("5c6b78")
const PAPER := Color("fbfaf6")
const FLOOR := 468.0
const BRAND := {"rede": "2f5fb3", "crush": "2f5fb3", "video": "c4262e", "serie": "7a1f3d", "futebol": "0e7a43", "compras": "e2791b", "viagem": "0f8bb0",
	"aposta": "8c1230", "broker": "14305c", "vagas": "0d6e6e", "paquera": "d63a68", "grupo": "0f7a5b", "caso": "0f7a5b", "astral": "4b3a8f", "receita": "b5532a",
	"teoria": "30343c", "politica": "9b2c1f", "robo": "3d3f8f", "bolao": "1c6b45", "soneca": "c4262e", "emails": "583e81", "maquia": "1c6b45", "banco": "17324d", "adulto": "2b2030"}
const TILES := ["e9e3d3", "3aa7d9", "f2c230", "8e5bd0", "3b6fd0", "e98a25", "3fb469", "dc4545"]

var d: Control
var f: Dictionary
var t := 0.0           # minutos de jogo
var _skin := StyleBoxFlat.new()


func draw(host: Control, frame: Dictionary) -> void:
	d = host
	f = frame
	t = float(f.clock)
	if f.get("virus", false):
		_virus()
		return
	if f.tela == "recado":
		_notice()
		return
	var window: bool = str(f.url) == ""
	_box(0, 0, 832, FLOOR, PAPER)
	match str(f.tela):
		"feed": _feed()
		"video": _video()
		"serie": _series()
		"placar": _score()
		"loja": _shop()
		"viagem": _travel()
		"cartas": _cards()
		"minas": _mines()
		"cobra": _snake()
		"blocos": _blocks()
		"caca": _slot()
		"grafico": _chart()
		"vagas": _jobs()
		"cv": _resume()
		"freela": _freelance()
		"adulto": _blurred()
		"par": _match()
		"zap": _chat()
		"artigo": _article()
		"robo": _robot()
		"bolao": _pool()
		"soneca": _nap()
		"espia": _spy()
		"maquia": _cooked()
		"banco": _bank()
	if window:
		_window()
	else:
		_browser()
	_mouse()


# ------------------------------------------------------------------ traços

func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	d.draw_rect(Rect2(x, y, w, h), c)


func _round(x: float, y: float, w: float, h: float, c: Color, r := 10.0) -> void:
	_skin.bg_color = c
	_skin.set_corner_radius_all(int(minf(r, minf(w, h) * 0.5)))
	d.draw_style_box(_skin, Rect2(x, y, w, h))


func _dot(x: float, y: float, r: float, c: Color) -> void:
	d.draw_circle(Vector2(x, y), r, c, true, -1, true)


func _oval(x: float, y: float, rx: float, ry: float, c: Color, turn := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		pts.append(Vector2(x, y) + (Vector2(cos(TAU * i / 20.0) * rx, sin(TAU * i / 20.0) * ry)).rotated(turn))
	d.draw_colored_polygon(pts, c)


func _poly(points: Array, c: Color) -> void:
	d.draw_colored_polygon(PackedVector2Array(points), c)


func _line(a: Vector2, b: Vector2, c: Color, w := 3.0) -> void:
	d.draw_line(a, b, c, w, true)


func _t(text: String, x: float, y: float, px: int, c: Color, w := 400.0, font: Font = UI.FACE) -> void:
	d.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, w, px, c)


## Corta com reticências o que não cabe na aba.
func _fit(text: String, px: int, w: float) -> String:
	if UI.FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= w:
		return text
	while text.length() > 1 and UI.FACE.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		text = text.left(-1)
	return text.strip_edges() + "…"


func _mid(text: String, x: float, y: float, px: int, c: Color, w: float, font: Font = UI.TITLE) -> void:
	d.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, w, px, c)


func _wrap(text: String, x: float, y: float, px: int, step: float, c: Color, w: float, most := 9, font: Font = UI.FACE) -> float:
	var line := ""
	var rows := 0
	for word: String in text.split(" ", false):
		var next := line + " " + word if line != "" else word
		if line != "" and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
			_t(line, x, y + rows * step, px, c, w, font)
			rows += 1
			next = word
			if rows >= most:
				return y + rows * step
		line = next
	_t(line, x, y + rows * step, px, c, w, font)
	return y + (rows + 1) * step


func _brand() -> Color:
	return Color(BRAND.get(f.id, "3a4a58"))


func _heart(x: float, y: float, s: float, c: Color) -> void:
	_dot(x - s * 0.45, y - s * 0.2, s * 0.52, c)
	_dot(x + s * 0.45, y - s * 0.2, s * 0.52, c)
	_poly([Vector2(x - s * 0.93, y + s * 0.02), Vector2(x + s * 0.93, y + s * 0.02), Vector2(x, y + s)], c)


func _face(x: float, y: float, r: float, who: String) -> void:
	var hue := float(absi(hash(who)) % 100) / 100.0
	_dot(x, y, r, Color.from_hsv(hue, 0.46, 0.72))
	_mid(who.left(1).to_upper(), x - r, y + r * 0.42, int(r * 1.25), Color.WHITE, r * 2)


# ------------------------------------------------------------------ molduras

func _browser() -> void:
	_box(0, 0, 832, 35, Color("20303b"))
	# A aba do trabalho fica aberta ao lado, pronta para o Alt+Tab.
	_round(12, 7, 226, 40, Color("35495a"), 8)
	_t(_fit(str(f.get("aba", "Relatório")), 19, 198), 26, 28, 19, Color("b9c8d2"), 210)
	_round(246, 5, 262, 44, Color("e7ecef"), 8)
	_dot(266, 21, 8, _brand())
	_t(_fit(str(f.app), 20, 210), 282, 28, 20, INK, 224)
	for i in 3:
		_dot(766 + 22 * i, 18, 6, [UI.GOLD, UI.MINT, UI.RED][i])
	_box(0, 35, 832, 35, Color("e7ecef"))
	_round(98, 40, 612, 25, Color.WHITE, 12)
	_t(str(f.url), 114, 59, 18, MUTED, 560, UI.NUMBERS)
	for i in 3:
		_poly([Vector2(20 + i * 24, 53), Vector2(31 + i * 24, 45), Vector2(31 + i * 24, 61)] if i == 0 else [Vector2(31 + i * 24, 53), Vector2(20 + i * 24, 45), Vector2(20 + i * 24, 61)], Color("93a4af"))


func _window() -> void:
	_box(0, 0, 832, 35, _brand() if BRAND.has(f.id) else Color("254e70"))
	_t(str(f.app), 16, 26, 22, Color.WHITE, 560, UI.TITLE)
	for i in 3:
		_dot(766 + 22 * i, 18, 7, [UI.GOLD, UI.MINT, UI.RED][i])


func _mouse() -> void:
	if str(f.tela) in ["serie", "soneca", "placar"]:
		return
	var s := float(int(f.seed) % 97)
	var at := Vector2(420 + 250 * sin(t * 1.31 + s) * cos(t * 0.37 + s), 262 + 128 * sin(t * 0.93 + s * 1.7))
	var arrow: Array = [Vector2(0, 0), Vector2(1, 29), Vector2(8, 22), Vector2(15, 34), Vector2(22, 30), Vector2(15, 19), Vector2(26, 18)]
	for i in arrow.size():
		arrow[i] += at
	_poly(arrow, Color.WHITE)
	arrow.append(arrow[0])
	d.draw_polyline(PackedVector2Array(arrow), INK, 2.4, true)


# ------------------------------------------------------------------ cenas ilustradas

## Pequenos filmes dentro de um retângulo. `u` anda pelo relógio.
func _scene(kind: String, r: Rect2, u: float) -> void:
	var p := func(x: float, y: float) -> Vector2: return r.position + Vector2(x, y) * r.size
	var s := r.size.y
	var beat := sin(u * TAU)
	match kind:
		"gato":
			d.draw_rect(r, Color("e9c79a"))
			_box(r.position.x, p.call(0, 0.7).y, r.size.x, s * 0.05, Color("7a4a2b"))
			var k := fposmod(u * 0.5, 1.0)
			var cat: Vector2 = p.call(0.34, 0.5)
			_oval(cat.x, cat.y, s * 0.2, s * 0.17, Color("3b3b44"))
			_oval(cat.x - s * 0.24, cat.y - s * 0.02 + beat * s * 0.02, s * 0.14, s * 0.035, Color("3b3b44"), 0.7 + beat * 0.3)
			var head: Vector2 = cat + Vector2(s * 0.19, -s * 0.12)
			_dot(head.x, head.y, s * 0.115, Color("3b3b44"))
			_poly([head + Vector2(-s * 0.1, -s * 0.06), head + Vector2(-s * 0.07, -s * 0.19), head + Vector2(0, -s * 0.09)], Color("3b3b44"))
			_poly([head + Vector2(s * 0.1, -s * 0.06), head + Vector2(s * 0.08, -s * 0.19), head + Vector2(0, -s * 0.09)], Color("3b3b44"))
			_dot(head.x + s * 0.035, head.y - s * 0.01, s * 0.022, Color("e8e05a"))
			_dot(head.x + s * 0.085, head.y - s * 0.01, s * 0.022, Color("e8e05a"))
			var push := smoothstep(0.1, 0.45, k)
			_line(cat + Vector2(s * 0.12, s * 0.08), cat + Vector2(s * (0.26 + push * 0.12), s * 0.1), Color("3b3b44"), s * 0.06)
			var fall := maxf(0.0, k - 0.45) * 2.4
			var cup: Vector2 = p.call(0.56, 0.6) + Vector2(push * s * 0.32, fall * fall * s * 0.3)
			_poly([cup + Vector2(-s * 0.05, -s * 0.08).rotated(fall * 2), cup + Vector2(s * 0.05, -s * 0.08).rotated(fall * 2), cup + Vector2(s * 0.04, s * 0.08).rotated(fall * 2), cup + Vector2(-s * 0.04, s * 0.08).rotated(fall * 2)], Color("4f9fc4") if cup.y < r.end.y - s * 0.1 else Color("4f9fc4", 0.0))
			for i in 3:
				var glass: Vector2 = p.call(0.83 + 0.05 * i, 0.63)
				_box(glass.x - s * 0.03, glass.y - s * 0.07, s * 0.06, s * 0.14, Color("9ccbe0"))
		"bicho":
			d.draw_rect(r, Color("a8d8ea"))
			_box(r.position.x, p.call(0, 0.68).y, r.size.x, s * 0.32, Color("6cab4f"))
			var hop := absf(beat) * s * 0.08
			var c: Vector2 = p.call(0.2 + fposmod(u * 0.23, 0.62), 0.62) - Vector2(0, hop)
			_oval(c.x, c.y, s * 0.2, s * 0.1, Color("b97a3f"))
			for i in 4:
				_line(c + Vector2((i - 1.5) * s * 0.1, s * 0.06), c + Vector2((i - 1.5) * s * 0.1 + sin(u * TAU * 2 + i) * s * 0.05, s * 0.19), Color("8a5527"), s * 0.035)
			_dot(c.x + s * 0.2, c.y - s * 0.1, s * 0.09, Color("b97a3f"))
			_oval(c.x + s * 0.15, c.y - s * 0.1 + beat * s * 0.03, s * 0.035, s * 0.09, Color("6d4019"))
			_dot(c.x + s * 0.285, c.y - s * 0.09, s * 0.025, INK)
			_line(c + Vector2(-s * 0.19, -s * 0.03), c + Vector2(-s * 0.29, -s * 0.12 + sin(u * 30) * s * 0.04), Color("b97a3f"), s * 0.03)
		"praia":
			d.draw_rect(r, Color("f8c98b"))
			_dot(p.call(0.72, 0.36).x, p.call(0.72, 0.36).y, s * 0.13, Color("fff0bf"))
			_box(r.position.x, p.call(0, 0.5).y, r.size.x, s * 0.22, Color("2f8fb0"))
			for i in 4:
				var y: float = p.call(0, 0.53 + i * 0.045).y + sin(u * 3 + i) * s * 0.008
				_line(Vector2(r.position.x + s * 0.1 * (i + 1), y), Vector2(r.position.x + r.size.x * (0.35 + 0.15 * i), y), Color("bfe6ee"), s * 0.012)
			_box(r.position.x, p.call(0, 0.7).y, r.size.x, s * 0.3, Color("edd2a0"))
			_line(p.call(0.25, 0.88), p.call(0.28, 0.42), Color("6d4a2f"), s * 0.03)
			for i in 6:
				var a := PI + i * PI / 5.0
				_line(p.call(0.28, 0.42), p.call(0.28, 0.42) + Vector2(cos(a), sin(a) * 0.55 + 0.25) * s * 0.22, Color("3c7a45"), s * 0.03)
		"montanha":
			d.draw_rect(r, Color("9cc4dc"))
			_poly([p.call(0, 1), p.call(0.3, 0.3), p.call(0.62, 1)], Color("51677a"))
			_poly([p.call(0.38, 1), p.call(0.68, 0.18), p.call(1, 1)], Color("3f5468"))
			_poly([p.call(0.6, 0.4), p.call(0.68, 0.18), p.call(0.77, 0.4), p.call(0.7, 0.35), p.call(0.66, 0.42)], Color.WHITE)
			_box(r.position.x, p.call(0, 0.86).y, r.size.x, s * 0.14, Color("43734b"))
		"cidade":
			d.draw_rect(r, Color("2b2f55"))
			for i in 8:
				var h := 0.3 + 0.08 * float(absi(hash(i * 7)) % 6)
				var at: Vector2 = p.call(i / 8.0, 1.0 - h)
				_box(at.x, at.y, r.size.x / 8.6, h * s, Color("474d80"))
				for k in 3:
					_box(at.x + r.size.x * 0.02, at.y + s * 0.08 * (k + 1), r.size.x * 0.03, s * 0.035, Color("ffd97a") if (i + k + int(u)) % 3 else Color("5e659c"))
		"comida":
			d.draw_rect(r, Color("8d3f2c"))
			_oval(p.call(0.5, 0.68).x, p.call(0.5, 0.68).y, s * 0.42, s * 0.18, Color("f4efe4"))
			_oval(p.call(0.5, 0.62).x, p.call(0.5, 0.62).y, s * 0.29, s * 0.14, Color("e2a13c"))
			for i in 6:
				var a: Vector2 = p.call(0.5, 0.6) + Vector2(cos(i * 1.05) * s * 0.18, sin(i * 1.05) * s * 0.07)
				_dot(a.x, a.y, s * 0.045, [Color("b8362a"), Color("5c8f3b"), Color("f3dc8b")][i % 3])
			for i in 3:
				var x: float = p.call(0.4 + i * 0.1, 0).x
				for k in 4:
					var y: float = p.call(0, 0.42 - k * 0.07 - fposmod(u * 0.4, 0.07)).y
					_dot(x + sin(u * 4 + k + i) * s * 0.02, y, s * 0.018, Color(1, 1, 1, 0.5 - k * 0.1))
		"carro":
			d.draw_rect(r, Color("c9d7dd"))
			_box(r.position.x, p.call(0, 0.62).y, r.size.x, s * 0.38, Color("4a4f57"))
			for i in 6:
				var x := fposmod(i / 6.0 - u * 0.5, 1.0)
				_box(p.call(x, 0).x, p.call(0, 0.8).y, minf(r.size.x * 0.08, r.end.x - p.call(x, 0).x), s * 0.03, Color("f0e6b8"))
			var c: Vector2 = p.call(0.48 + 0.12 * sin(u * 2), 0.6)
			_round(c.x - s * 0.27, c.y - s * 0.08, s * 0.54, s * 0.15, Color("3f74b5"), s * 0.05)
			_poly([c + Vector2(-s * 0.17, -s * 0.07), c + Vector2(-s * 0.1, -s * 0.2), c + Vector2(s * 0.1, -s * 0.2), c + Vector2(s * 0.17, -s * 0.07)], Color("a9cbe2"))
			for x: float in [-0.16, 0.16]:
				_dot(c.x + x * s, c.y + s * 0.08, s * 0.06, INK)
		"festa":
			d.draw_rect(r, Color("2a1d45"))
			for i in 5:
				var a := sin(u * 2.4 + i * 1.7) * 0.6
				var top: Vector2 = p.call(0.1 + i * 0.2, 0)
				_poly([top, top + Vector2(sin(a - 0.1), cos(a - 0.1)) * s * 0.8, top + Vector2(sin(a + 0.1), cos(a + 0.1)) * s * 0.8], Color([Color("ff5d8f"), Color("5dd3ff"), Color("ffe25d")][i % 3], 0.35))
			for i in 5:
				_person(p.call(0.14 + i * 0.18, 0.96), s * 0.42, u + i * 0.3, Color.from_hsv(i * 0.19, 0.5, 0.75), true)
		"danca":
			d.draw_rect(r, Color("f1d7b0"))
			_box(r.position.x, p.call(0, 0.84).y, r.size.x, s * 0.16, Color("a5683f"))
			_person(p.call(0.4, 0.92), s * 0.72, u, Color("c0392b"), true)
			_person(p.call(0.72, 0.92), s * 0.45, u * 0.7, Color("3b7d5e"), false)
		"treino":
			d.draw_rect(r, Color("3a4149"))
			_box(r.position.x, p.call(0, 0.86).y, r.size.x, s * 0.14, Color("24292e"))
			var y := 0.3 + 0.16 * (0.5 + 0.5 * beat)
			_person(p.call(0.5, 0.92), s * 0.66, 0.0, Color("d8742c"), false)
			_line(p.call(0.24, y), p.call(0.76, y), Color("cfd6db"), s * 0.03)
			for x: float in [0.22, 0.28, 0.72, 0.78]:
				_box(p.call(x, 0).x - s * 0.025, p.call(0, y).y - s * 0.12, s * 0.05, s * 0.24, Color("111417"))
		"conserto":
			d.draw_rect(r, Color("bcd9d6"))
			_line(p.call(0.6, 0), p.call(0.6, 0.34), Color("8c9aa0"), s * 0.05)
			_oval(p.call(0.6, 0.36).x, p.call(0.6, 0.36).y, s * 0.13, s * 0.04, Color("8c9aa0"))
			for i in 14:
				var k := fposmod(u * 1.6 + i * 0.137, 1.0)
				var a := -0.9 + 1.8 * fposmod(i * 0.618, 1.0)
				var drop: Vector2 = p.call(0.6, 0.36) + Vector2(a * k * s * 0.55, k * k * s * 0.55)
				_dot(drop.x, drop.y, s * 0.018, Color("4d9ac2"))
			_person(p.call(0.36, 0.97), s * 0.66, u * 1.5, Color("54606b"), true)
		"gol":
			for i in 6:
				_box(p.call(i / 6.0, 0).x, r.position.y, r.size.x / 6.0 + 1, s, Color("3f8f46") if i % 2 else Color("4aa052"))
			d.draw_rect(Rect2(p.call(0.68, 0.2), Vector2(r.size.x * 0.24, s * 0.42)), Color.WHITE, false, s * 0.025)
			for i in 5:
				_line(p.call(0.68 + i * 0.05, 0.2), p.call(0.68 + i * 0.05, 0.62), Color(1, 1, 1, 0.4), 1.5)
			var k := fposmod(u * 0.6, 1.0)
			var keep: Vector2 = p.call(0.8, 0.6) + Vector2(-s * 0.1, -s * 0.12) * smoothstep(0.35, 0.7, k)
			_person(keep, s * 0.32, u, Color("e4c22f"), k > 0.4)
			_person(p.call(0.18, 0.92), s * 0.5, u * 2, Color("c0392b"), k < 0.3)
			var ball: Vector2 = p.call(lerpf(0.24, 0.84, smoothstep(0.15, 0.6, k)), 0.86 - sin(smoothstep(0.15, 0.6, k) * PI * 0.8) * 0.56)
			_dot(ball.x, ball.y, s * 0.04, Color.WHITE)
		"novela":
			d.draw_rect(r, Color("5a2338"))
			for i in 6:
				_box(p.call(i / 6.0, 0).x, r.position.y, r.size.x / 14.0, s, Color("73304a"))
			var zoom := 1.0 + 0.12 * fposmod(u * 0.4, 1.0)
			for side: int in [-1, 1]:
				var c: Vector2 = p.call(0.5 + side * 0.17, 0.52)
				var skin := Color("d8a07a") if side < 0 else Color("9c6543")
				_oval(c.x + side * s * 0.05, c.y - s * 0.06, s * 0.25 * zoom, s * 0.3 * zoom, Color("2a1a16") if side < 0 else Color("6b2d1a"))
				_oval(c.x, c.y, s * 0.19 * zoom, s * 0.26 * zoom, skin)
				_poly([c + Vector2(-side * s * 0.18, -s * 0.03), c + Vector2(-side * s * 0.25, s * 0.05), c + Vector2(-side * s * 0.16, s * 0.06)], skin)
				_oval(c.x - side * s * 0.09, c.y - s * 0.06, s * 0.035, s * 0.018, INK)
				_line(c + Vector2(-side * s * 0.15, -s * 0.13), c + Vector2(-side * s * 0.03, -s * 0.11), INK, s * 0.022)
				_oval(c.x - side * s * 0.09, c.y + s * 0.12, s * 0.05, s * (0.012 + 0.025 * absf(beat) * float(int(u * 2) % 2 == (0 if side < 0 else 1))), Color("8c2f2f"))
				_poly([c + Vector2(-s * 0.3, s * 0.5), c + Vector2(-s * 0.1, s * 0.24), c + Vector2(s * 0.1, s * 0.24), c + Vector2(s * 0.3, s * 0.5)], Color("23344f") if side < 0 else Color("d9c7a8"))
			var tear: Vector2 = p.call(0.5 + 0.17, 0.5) + Vector2(-s * 0.09, fposmod(u, 1.0) * s * 0.2)
			_oval(tear.x, tear.y, s * 0.014, s * 0.024, Color("bfe4f2"))
		"explosao":
			d.draw_rect(r, Color("39404c"))
			for i in 4:
				_box(p.call(0.08 + i * 0.24, 0).x, p.call(0, 0.35).y, r.size.x * 0.14, s * 0.65, Color("5b6472"))
			var k := fposmod(u * 0.7, 1.0)
			for i in 9:
				var a := i * 0.7
				var c: Vector2 = p.call(0.52, 0.62) + Vector2(cos(a), sin(a) * 0.7) * k * s * 0.32
				_dot(c.x, c.y, s * (0.1 + 0.08 * sin(k * PI)), [Color("ffcf4a"), Color("ff7b2d"), Color("d9362b")][i % 3])
			for i in 8:
				var c: Vector2 = p.call(0.52, 0.62) + Vector2(cos(i * 0.8 + 0.3), sin(i * 0.8 + 0.3)) * k * s * 0.5
				if r.grow(-4).has_point(c):
					_box(c.x, c.y, s * 0.035, s * 0.035, Color("22262d"))
			_person(p.call(0.2, 0.96), s * 0.5, u * 2, Color("161a20"), true)
		"foguete":
			d.draw_rect(r, Color("24356b"))
			var up: Vector2 = p.call(0.5, 0.75 - 0.45 * fposmod(u * 0.4, 1.0))
			_poly([up + Vector2(-s * 0.07, s * 0.12), up + Vector2(0, s * (0.24 + 0.04 * beat)), up + Vector2(s * 0.07, s * 0.12)], Color("ffb03a"))
			_oval(up.x, up.y, s * 0.08, s * 0.16, Color("eef2f5"))
			_poly([up + Vector2(-s * 0.05, -s * 0.1), up + Vector2(0, -s * 0.24), up + Vector2(s * 0.05, -s * 0.1)], Color("d9423a"))
			for i in 6:
				_mid("R$", p.call(0.08 + i * 0.15, 0).x, p.call(0, 0.25 + 0.12 * (i % 4)).y, int(s * 0.1), Color("f4d35e"), s * 0.2)
		"lua":
			d.draw_rect(r, Color("231d4a"))
			_dot(p.call(0.7, 0.4).x, p.call(0.7, 0.4).y, s * 0.2, Color("f5e9b8"))
			_dot(p.call(0.66, 0.36).x, p.call(0.66, 0.36).y, s * 0.17, Color("231d4a"))
			var stars: Array = [p.call(0.12, 0.3), p.call(0.22, 0.18), p.call(0.34, 0.34), p.call(0.3, 0.58), p.call(0.46, 0.7), p.call(0.55, 0.52)]
			d.draw_polyline(PackedVector2Array(stars), Color("8f86d1"), 2.0, true)
			for i in stars.size():
				_dot(stars[i].x, stars[i].y, s * (0.02 + 0.012 * sin(u * 5 + i)), Color("fff6cf"))
		"ovni":
			d.draw_rect(r, Color("111a2b"))
			_box(r.position.x, p.call(0, 0.84).y, r.size.x, s * 0.16, Color("23402d"))
			var c: Vector2 = p.call(0.5 + 0.08 * sin(u * 1.5), 0.28)
			_poly([c + Vector2(-s * 0.08, 0), c + Vector2(s * 0.08, 0), c + Vector2(s * 0.22, s * 0.58), c + Vector2(-s * 0.22, s * 0.58)], Color("bff7a0", 0.35))
			_oval(c.x, c.y - s * 0.04, s * 0.1, s * 0.1, Color("8fd3e6"))
			_oval(c.x, c.y, s * 0.24, s * 0.06, Color("9aa7b5"))
			var lift := 0.5 + 0.12 * sin(u * 2)
			_oval(c.x, r.position.y + s * lift, s * 0.07, s * 0.045, Color("c9ced4"))
			_dot(c.x + s * 0.07, r.position.y + s * (lift - 0.05), s * 0.03, Color("c9ced4"))
			_poly([c + Vector2(s * 0.09, s * (lift - 0.33)), c + Vector2(s * 0.13, s * (lift - 0.32)), c + Vector2(s * 0.09, s * (lift - 0.3))], Color("e89b3a"))
		_:
			d.draw_rect(r, Color("8fa3ad"))


func _person(foot: Vector2, h: float, u: float, shirt: Color, wild: bool) -> void:
	var swing := sin(u * TAU * 1.5) if wild else 0.12
	var skin := Color("c98d64")
	var hip := foot - Vector2(0, h * 0.42)
	var neck := foot - Vector2(swing * h * 0.05, h * 0.78)
	_line(hip, foot + Vector2(-h * 0.09 - swing * h * 0.06, 0), Color("2c3540"), h * 0.09)
	_line(hip, foot + Vector2(h * 0.09 - swing * h * 0.06, 0), Color("2c3540"), h * 0.09)
	_line(hip, neck, shirt, h * 0.19)
	var arm := h * 0.3
	_line(neck, neck + Vector2(-0.75, -0.6 * swing + 0.3).normalized() * arm, skin, h * 0.06)
	_line(neck, neck + Vector2(0.75, 0.6 * swing + 0.3).normalized() * arm, skin, h * 0.06)
	_dot(neck.x, neck.y - h * 0.13, h * 0.1, skin)
	_oval(neck.x, neck.y - h * 0.185, h * 0.1, h * 0.06, Color("33241c"))


# ------------------------------------------------------------------ sites

func _feed() -> void:
	_box(0, 70, 832, 398, Color("e4e8ee"))
	_box(0, 70, 832, 40, _brand())
	_t(str(f.app).to_lower(), 24, 101, 32, Color.WHITE, 200, UI.TITLE)
	for i in 4:
		_round(18, 128 + 46 * i, 150, 34, Color("d2dae6") if i else Color("bccbe3"), 8)
		_t(["Início", "Amigos", "Grupos", "Vender"][i], 48, 152 + 46 * i, 19, INK, 110)
		_dot(34, 145 + 46 * i, 7, _brand())
	var posts: Array = f.itens
	var tall := 356.0
	var roll := fposmod(t * 58.0 + 60.0 * float(int(f.seed) % 5), tall * posts.size())
	for i in 3:
		var n := floori(roll / tall) + i
		var y := 122.0 + n * tall - roll
		var post: Array = posts[n % posts.size()]
		if y > FLOOR:
			break
		_round(188, y, 456, tall - 18, Color.WHITE, 10)
		_face(216, y + 28, 17, post[0])
		_t(post[0], 244, y + 28, 22, INK, 330, UI.TITLE)
		_t("há %d min" % (3 + absi(hash(post[1])) % 50), 244, y + 47, 15, MUTED, 200)
		var next := _wrap(post[1], 206, y + 74, 19, 23, INK, 420, 3)
		_scene(post[2], Rect2(206, next - 10, 420, 178), t * 0.7 + n)
		_heart(218, y + tall - 42, 8, UI.VERMILION)
		_t("%d      %d comentários" % [post[3], post[4]], 236, y + tall - 34, 17, MUTED, 300)
	_box(0, 70, 832, 40, _brand())
	_t(str(f.app).to_lower(), 24, 101, 32, Color.WHITE, 200, UI.TITLE)
	_round(300, 77, 300, 26, Color(1, 1, 1, 0.24), 12)
	_t("Buscar no Fuxico", 318, 97, 17, Color("dbe4f4"), 260)
	_round(662, 126, 152, 128, Color.WHITE, 8)
	_t("Anúncio", 674, 147, 15, MUTED, 100)
	_scene("foguete", Rect2(674, 154, 128, 62), t)
	_t("Fique rico hoje", 674, 238, 17, INK, 130)


func _video() -> void:
	_box(0, 70, 832, 398, Color("181a1e"))
	var clip: Array = f.itens[int(f.item) % f.itens.size()]
	_scene(clip[1], Rect2(18, 82, 536, 268), t * 0.8)
	var length := 6.0
	var k := fposmod(t / length, 1.0)
	_box(18, 344, 536, 6, Color(1, 1, 1, 0.3))
	_box(18, 344, 536 * k, 6, Color("ff3b3b"))
	_dot(18 + 536 * k, 347, 6, Color("ff3b3b"))
	_wrap(clip[0], 20, 378, 22, 25, Color.WHITE, 530, 2, UI.TITLE)
	_face(34, 442, 14, clip[2])
	_t("%s   ·   %s de visualizações" % [clip[2], clip[3]], 58, 449, 18, Color("aeb6bf"), 420)
	_round(446, 428, 106, 28, Color("ff3b3b"), 14)
	_mid("INSCREVER", 446, 449, 18, Color.WHITE, 106)
	for i in 4:
		var other: Array = f.itens[(int(f.item) + i + 1) % f.itens.size()]
		var y := 82 + 95 * i
		_scene(other[1], Rect2(570, y, 118, 80), t * 0.4 + i)
		_wrap(other[0], 698, y + 17, 15, 17, Color("e3e7eb"), 124, 4)


func _series() -> void:
	_box(0, 70, 832, 398, Color.BLACK)
	var show: Array = f.itens[int(f.item) % f.itens.size()]
	_scene(show[1], Rect2(0, 92, 832, 322), t * 0.5)
	_t(str(show[0]), 20, 118, 22, Color(1, 1, 1, 0.85), 520, UI.TITLE)
	var lines: Array = show[2]
	var line: String = lines[int(t / 1.6) % lines.size()]
	_round(96, 366, 640, 36, Color(0, 0, 0, 0.72), 6)
	_mid(line, 96, 392, 24, Color("fff6c9"), 640, UI.FACE)
	_box(28, 436, 776, 5, Color("4a4a4a"))
	_box(28, 436, 776 * fposmod(t / 42.0 + 0.2, 1.0), 5, Color("e0385f"))


func _score() -> void:
	var g: Dictionary = f.jogo
	_box(0, 70, 832, 398, Color("0c3d26"))
	_scene("gol", Rect2(18, 164, 560, 252), t * 0.5)
	_round(18, 80, 796, 74, Color("0a2a1b"), 8)
	_t(str(g.casa), 38, 128, 27, Color.WHITE, 252, UI.TITLE)
	d.draw_string(UI.TITLE, Vector2(536, 128), str(g.fora), HORIZONTAL_ALIGNMENT_RIGHT, 258, 27, Color.WHITE)
	_round(300, 88, 230, 58, UI.GOLD, 8)
	_mid("%d  x  %d" % [g.gols[0], g.gols[1]], 300, 132, 42, INK, 230)
	_mid("%d'" % g.minuto, 590, 192, 34, UI.GOLD, 220)
	var says: Array = f.itens
	for i in 3:
		var n := int(t / 2.4) - i
		if n < 0:
			break
		_wrap(says[(n + int(f.seed)) % says.size()], 594, 224 + 66 * i, 17, 20, Color.WHITE if i == 0 else Color("8fb8a2"), 222, 3)
	if g.get("grito", false):
		_poly([Vector2(60, 330), Vector2(130, 226), Vector2(300, 210), Vector2(500, 236), Vector2(536, 320), Vector2(420, 372), Vector2(180, 380)], UI.VERMILION)
		_mid("GOOOL!", 70, 322, 76, Color.WHITE, 460)


func _shop() -> void:
	_box(0, 70, 832, 398, Color("f4f1ea"))
	_box(0, 70, 832, 42, _brand())
	_t("CARRINHO CHEIO", 20, 101, 30, Color.WHITE, 300, UI.TITLE)
	_round(676, 77, 138, 28, Color("fff3df"), 12)
	_t("Carrinho  %d" % (1 + int(t / 3.0) % 7), 692, 98, 19, INK, 120)
	var first := int(t / 5.0) * 3
	for i in 6:
		var item: Array = f.itens[(first + i + int(f.item)) % f.itens.size()]
		var x := 18 + 270 * (i % 3)
		var y := 124 + 170 * (i / 3)
		_round(x, y, 256, 160, Color.WHITE, 8)
		_product(item[2], Vector2(x + 54, y + 62), 38)
		_wrap(item[0], x + 108, y + 30, 18, 21, INK, 140, 3)
		_t("R$ " + str(item[1]), x + 108, y + 104, 25, Color("b0421c"), 140, UI.TITLE)
		_round(x + 12, y + 118, 232, 30, _brand() if int(t * 1.3) % 6 == i else Color("f2c48e"), 6)
		_mid("COMPRAR" if int(t * 1.3) % 6 == i else "Adicionar", x + 12, y + 141, 20, Color.WHITE if int(t * 1.3) % 6 == i else INK, 232)


func _product(kind: String, at: Vector2, s: float) -> void:
	match kind:
		"cadeira":
			_round(at.x - s * 0.55, at.y - s, s * 1.1, s * 1.1, Color("c0392b"), 9)
			_round(at.x - s * 0.7, at.y + s * 0.05, s * 1.4, s * 0.35, Color("22272e"), 6)
			_line(at + Vector2(0, s * 0.4), at + Vector2(0, s * 0.9), INK, 5)
			_line(at + Vector2(-s * 0.55, s * 0.95), at + Vector2(s * 0.55, s * 0.95), INK, 5)
		"forno":
			_round(at.x - s * 0.7, at.y - s * 0.8, s * 1.4, s * 1.7, Color("2f343b"), 14)
			_round(at.x - s * 0.45, at.y - s * 0.1, s * 0.9, s * 0.75, Color("515963"), 6)
			_dot(at.x, at.y - s * 0.45, s * 0.2, UI.MINT)
		"meia", "tenis":
			var c := Color("7a5cc0") if kind == "meia" else Color("2f86c0")
			_poly([at + Vector2(-s * 0.4, -s * 0.8), at + Vector2(s * 0.1, -s * 0.8), at + Vector2(s * 0.1, s * 0.1), at + Vector2(s * 0.8, s * 0.4), at + Vector2(s * 0.75, s * 0.75), at + Vector2(-s * 0.4, s * 0.75)] if kind == "meia" else [at + Vector2(-s * 0.8, -s * 0.2), at + Vector2(-s * 0.1, -s * 0.25), at + Vector2(s * 0.8, s * 0.25), at + Vector2(s * 0.8, s * 0.5), at + Vector2(-s * 0.8, s * 0.5)], c)
			_box(at.x - s * 0.8 if kind == "tenis" else at.x - s * 0.4, at.y + s * 0.5 if kind == "tenis" else at.y - s * 0.8, s * 1.6 if kind == "tenis" else s * 0.5, s * 0.16, Color.WHITE if kind == "meia" else Color("e8ecef"))
		"lua":
			_dot(at.x, at.y, s * 0.72, Color("f7eab0"))
			_dot(at.x - s * 0.2, at.y - s * 0.2, s * 0.14, Color("e2d190"))
			_dot(at.x + s * 0.28, at.y + s * 0.16, s * 0.1, Color("e2d190"))
		"massa":
			d.draw_arc(at, s * 0.6, 0.4, PI - 0.4 + PI, 24, Color("3e5a72"), s * 0.34, true)
		"caneca":
			_round(at.x - s * 0.5, at.y - s * 0.6, s, s * 1.2, Color("d8543f"), 7)
			d.draw_arc(at + Vector2(s * 0.5, 0), s * 0.32, -PI / 2, PI / 2, 14, Color("d8543f"), 7, true)
		"gelo":
			_round(at.x - s * 0.5, at.y - s * 0.9, s, s * 1.8, Color("d9e2e8"), 8)
			_line(at + Vector2(-s * 0.5, -s * 0.2), at + Vector2(s * 0.5, -s * 0.2), Color("93a4b0"), 3)
			_line(at + Vector2(s * 0.3, -s * 0.7), at + Vector2(s * 0.3, -s * 0.4), Color("6c7d89"), 5)
		"relogio":
			_box(at.x - s * 0.2, at.y - s, s * 0.4, s * 2, Color("333b45"))
			_round(at.x - s * 0.5, at.y - s * 0.5, s, s, INK, 10)
			_mid("4,1", at.x - s * 0.5, at.y + s * 0.2, int(s * 0.6), UI.RED, s)
		"violao":
			_dot(at.x - s * 0.15, at.y + s * 0.4, s * 0.5, Color("b9763a"))
			_dot(at.x + s * 0.05, at.y - s * 0.1, s * 0.36, Color("b9763a"))
			_dot(at.x - s * 0.08, at.y + s * 0.22, s * 0.14, INK)
			_line(at + Vector2(0, 0), at + Vector2(s * 0.5, -s), Color("5e3a1d"), 7)
		"capa":
			_oval(at.x, at.y, s * 0.8, s * 0.42, Color("f2c230"))
			_dot(at.x + s * 0.7, at.y - s * 0.35, s * 0.28, Color("b97a3f"))
			for x: float in [-0.5, -0.2, 0.25, 0.5]:
				_line(at + Vector2(x * s, s * 0.3), at + Vector2(x * s, s * 0.8), Color("8a5527"), 5)
		"faca":
			for i in 4:
				_line(at + Vector2(-s * 0.6 + i * s * 0.4, -s * 0.8), at + Vector2(-s * 0.6 + i * s * 0.4, s * 0.2), Color("aab4bc"), 6)
				_line(at + Vector2(-s * 0.6 + i * s * 0.4, s * 0.2), at + Vector2(-s * 0.6 + i * s * 0.4, s * 0.8), Color("7a4a2b"), 8)


func _travel() -> void:
	_box(0, 70, 832, 398, Color("e7f2f6"))
	_box(0, 70, 832, 44, _brand())
	_t("VoaLonge", 20, 103, 34, Color.WHITE, 240, UI.TITLE)
	_t("Para longe daqui     ·     só ida     ·     1 pessoa", 250, 100, 20, Color("d7eef5"), 560)
	var n := int(t / 4.0) + int(f.item)
	for i in 2:
		var trip: Array = f.itens[(n + i) % f.itens.size()]
		var x := 18 + 404 * i
		_round(x, 126, 390, 326, Color.WHITE, 10)
		_scene(trip[2], Rect2(x + 10, 136, 370, 186), t * 0.4 + i)
		_t(trip[0], x + 18, 354, 28, INK, 350, UI.TITLE)
		_t(trip[3], x + 18, 380, 18, MUTED, 350)
		_t(trip[1], x + 18, 432, 31, Color("b0421c"), 210, UI.TITLE)
		_round(x + 238, 402, 136, 38, _brand(), 8)
		_mid("SONHAR", x + 238, 429, 23, Color.WHITE, 136)


func _jobs() -> void:
	_box(0, 70, 832, 398, Color("eaf2f1"))
	_box(0, 70, 832, 44, _brand())
	_t("VagaJá", 20, 103, 34, Color.WHITE, 200, UI.TITLE)
	_round(220, 79, 430, 27, Color.WHITE, 12)
	_t(str(f.job), 238, 100, 18, INK, 380)
	var on := int(t / 3.2) % 3
	for i in 3:
		var job: Array = f.itens[(int(f.item) + i + int(t / 9.6)) % f.itens.size()]
		var y := 124 + 113 * i
		_round(18, y, 536, 104, Color.WHITE if i != on else Color("fff6dd"), 8)
		if i == on:
			_box(18, y + 8, 6, 88, UI.GOLD)
		_t(str(f.job), 40, y + 32, 25, INK, 340, UI.TITLE)
		_t(job[0], 40, y + 57, 19, _brand(), 330)
		_t(job[1], 40, y + 84, 17, MUTED, 370)
		_t("R$ " + _money(float(f.salario) * (1.14 + 0.13 * ((i + int(f.item)) % 4))), 396, y + 34, 23, Color("0f7a45"), 150, UI.TITLE)
		_round(418, y + 56, 122, 32, _brand() if i == on else Color("9ec6c2"), 7)
		_mid("ENVIAR", 418, y + 80, 20, Color.WHITE, 122)
	_round(572, 124, 242, 330, Color.WHITE, 8)
	_t("Seu perfil", 590, 154, 24, INK, 200, UI.TITLE)
	_face(622, 200, 26, str(f.user))
	_t(str(f.user), 660, 196, 21, INK, 146)
	_t("Hoje: R$ " + _money(float(f.salario)), 590, 254, 19, MUTED, 216)
	_t("Candidaturas", 590, 296, 19, INK, 160)
	_t(str(1 + int(f.item) % 6 + int(t / 6.0)), 762, 296, 22, _brand(), 50, UI.TITLE)
	_t("Entrevistas", 590, 328, 19, INK, 160)
	_t(str(int(f.item) % 3), 762, 328, 22, _brand(), 50, UI.TITLE)
	_round(590, 386, 206, 36, Color("d9ece9"), 8)
	_mid("Ocultar da firma atual", 590, 410, 18, _brand(), 206, UI.FACE)


static func _money(v: float) -> String:
	var s := str(roundi(v / 10.0) * 10)
	return s.left(-3) + "." + s.right(3) if s.length() > 3 else s


func _resume() -> void:
	_box(0, 35, 832, 433, Color("c9d3da"))
	_box(120, 48, 592, 420, Color.WHITE)
	_face(182, 104, 34, str(f.user))
	_t(str(f.user), 236, 98, 38, INK, 450, UI.TITLE)
	_t(str(f.job) + "   ·   disponível para ontem", 236, 128, 20, MUTED, 460)
	_box(146, 154, 540, 2, Color("b8c4cc"))
	var typed := maxf(0.0, t * 26.0)
	var y := 188.0
	for i in 6:
		var line: String = f.itens[(int(f.item) + i) % f.itens.size()]
		var part := line.left(int(typed))
		typed -= line.length()
		if part == "":
			break
		_dot(156, y - 6, 4, Color("0d6e6e"))
		y = _wrap(part, 172, y, 20, 24, INK, 506, 3) + 10
		if typed < 0 and int(t * 4.0) % 2 == 0:
			_box(172 + UI.FACE.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, y - 50, 3, 22, Color("0d6e6e"))
		if y > 440:
			break


func _freelance() -> void:
	var job: Array = f.itens[int(f.item) % f.itens.size()]
	_box(0, 35, 832, 433, Color("2b3644"))
	_box(36, 60, 540, 330, Color.WHITE)
	var k := clampf(t / 16.0, 0.05, 1.0)
	var c := Color.from_hsv(float(absi(hash(job[0])) % 100) / 100.0, 0.62, 0.72)
	_dot(306, 180, 76 * smoothstep(0.0, 0.3, k), c)
	if k > 0.2:
		_product("caneca" if "Bar" in job[0] else ("faca" if "Pizz" in job[0] else "capa"), Vector2(306, 182), 42)
	_mid(str(job[0]).left(int(k * 1.7 * str(job[0]).length())), 36, 318, 50, INK, 540)
	_mid(str(job[1]).to_upper() + "  ·  versão %d" % (3 + int(t / 5.0)), 36, 354, 21, MUTED, 540, UI.FACE)
	d.draw_rect(Rect2(150, 272, 312, 58), Color("3d8fe0"), false, 2)
	_t("Cliente de fora", 600, 90, 25, UI.GOLD, 220, UI.TITLE)
	_wrap(str(job[0]), 600, 122, 21, 24, Color.WHITE, 214, 2)
	_t("Combinado", 600, 196, 19, UI.SOFT, 200)
	_t("R$ " + _money(float(job[2])), 600, 234, 36, UI.MINT, 214, UI.TITLE)
	_t("Entrega: hoje, 18h", 600, 274, 19, UI.SOFT, 214)
	_box(600, 306, 204, 12, Color("47566a"))
	_box(600, 306, 204 * k, 12, UI.MINT)
	_t("%d%%" % int(k * 100), 600, 346, 24, Color.WHITE, 80, UI.NUMBERS)
	_box(36, 402, 768, 46, Color("1f2834"))
	_t("Beto: ficou bom! só muda a cor, a fonte, o tamanho e a ideia", 52, 432, 20, Color("b8d8c8"), 740)


## Nada aparece: só blocos de cor sem forma e a tarja.
func _blurred() -> void:
	_box(0, 70, 832, 398, Color("241a28"))
	var tones := [Color("6d4b5e"), Color("7a5a55"), Color("55415c"), Color("8a6a62"), Color("4a3a50"), Color("705063")]
	for y in 7:
		for x in 14:
			var n := absi(hash(Vector3i(x, y, int(t * 0.8) + int(f.seed) % 50)))
			_box(18 + x * 57, 82 + y * 53, 57, 53, tones[n % tones.size()].lerp(tones[(n / 7) % tones.size()], 0.5))
	_poly([Vector2(0, 196), Vector2(832, 156), Vector2(832, 286), Vector2(0, 326)], Color("120d14"))
	_round(66, 196, 96, 96, Color("d2334a"), 48)
	_mid("+18", 66, 260, 46, Color.WHITE, 96)
	_t("IMAGEM BORRADA", 184, 240, 48, Color.WHITE, 520, UI.TITLE)
	_t("Ainda bem. Tem gente trabalhando aqui perto.", 186, 274, 22, Color("d8c8cf"), 560)
	_round(176, 404, 480, 46, Color("f1e9ec"), 8)
	_t("Este site usa cookies. E a sua coragem.", 194, 433, 20, INK, 370)
	_round(568, 411, 78, 32, Color("d2334a"), 6)
	_mid("ACEITO", 568, 434, 19, Color.WHITE, 78)


func _match() -> void:
	_box(0, 70, 832, 398, Color("fbe9ee"))
	_box(0, 70, 832, 42, _brand())
	_t("Combina", 20, 102, 34, Color.WHITE, 240, UI.TITLE)
	var n := int(t / 2.2)
	var k := fposmod(t / 2.2, 1.0)
	var who: Array = f.itens[(n + int(f.item)) % f.itens.size()]
	var yes := absi(hash(n + int(f.seed))) % 3 != 0
	var slide := smoothstep(0.86, 1.0, k) * (260.0 if yes else -260.0)
	_round(270 + slide, 122, 292, 316, Color.WHITE, 16)
	var c := Color.from_hsv(float(who[2]), 0.34, 0.82)
	_round(284 + slide, 134, 264, 196, c, 10)
	_oval(416 + slide, 218, 42, 52, c.darkened(0.42))
	_poly([Vector2(330 + slide, 328), Vector2(366 + slide, 274), Vector2(466 + slide, 274), Vector2(502 + slide, 328)], c.darkened(0.42))
	_t(who[0], 292 + slide, 362, 28, INK, 250, UI.TITLE)
	_wrap(who[1], 292 + slide, 388, 18, 21, MUTED, 252, 2)
	_dot(196, 300, 40, Color.WHITE)
	_line(Vector2(180, 284), Vector2(212, 316), Color("7c8791"), 8)
	_line(Vector2(212, 284), Vector2(180, 316), Color("7c8791"), 8)
	_dot(636, 300, 40 + (6.0 if yes and k > 0.7 else 0.0), Color.WHITE)
	_heart(636, 300, 20, _brand())
	if yes and absi(hash(n * 31 + int(f.seed))) % 3 == 0 and k > 0.45:
		_round(214, 196, 404, 92, _brand(), 16)
		_mid("COMBINOU!", 214, 254, 58, Color.WHITE, 404)


func _chat() -> void:
	_box(0, 70, 832, 398, Color("e6ddd2"))
	_box(0, 70, 232, 398, Color.WHITE)
	_box(0, 70, 832, 42, _brand())
	_t("Zapinho", 18, 101, 30, Color.WHITE, 180, UI.TITLE)
	var talk: Array = f.papo
	_t(str(f.titulo), 252, 100, 24, Color.WHITE, 560, UI.TITLE)
	for i in mini(5, f.contatos.size()):
		var y := 124 + 64 * i
		if i == 0:
			_box(0, y - 8, 232, 60, Color("dff1ea"))
		_face(32, y + 22, 18, f.contatos[i])
		_t(f.contatos[i], 60, y + 18, 19, INK, 160, UI.TITLE)
		_t("digitando..." if i == int(t / 2.0) % 5 else "visto às %d:%02d" % [9 + i, (i * 17) % 60], 60, y + 40, 15, _brand() if i == int(t / 2.0) % 5 else MUTED, 160)
	var shown := mini(talk.size(), 2 + int(t / 0.9))
	var y := 430.0
	for i in range(shown - 1, -1, -1):
		var msg: Array = talk[i]
		var mine: bool = msg[0] == f.user
		var font: Font = UI.FACE
		var wide := minf(400.0, font.get_string_size(msg[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 4)
		var rows := ceili(font.get_string_size(msg[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x / 385.0)
		var tall := 23.0 * rows + (12.0 if mine else 32.0)
		y -= tall + 8
		if y < 116:
			break
		var x := 814.0 - wide - 26 if mine else 250.0
		_round(x, y, maxf(wide + 24, 96), tall, Color("cdeec7") if mine else Color.WHITE, 9)
		if not mine:
			_t(msg[0], x + 12, y + 19, 16, Color.from_hsv(float(absi(hash(msg[0])) % 100) / 100.0, 0.75, 0.5), 260, UI.TITLE)
		_wrap(msg[1], x + 12, y + (21 if mine else 40), 19, 23, INK, 402, 4)
	_round(246, 432, 572, 30, Color.WHITE, 14)
	_t("Mensagem" if int(t * 2) % 3 else "|", 264, 454, 18, MUTED, 300)


func _article() -> void:
	var a: Array = f.itens[int(f.item) % f.itens.size()]
	_box(0, 70, 832, 398, Color("faf7ef"))
	_box(0, 70, 832, 38, _brand())
	_t(str(f.app), 20, 99, 27, Color.WHITE, 760, UI.TITLE)
	var y := _wrap(a[0], 24, 144, 32, 35, INK, 540, 3, UI.TITLE)
	_scene(a[2], Rect2(24, y - 18, 244, 172), t * 0.5)
	_wrap(str(a[1]).format({"eu": f.user}), 284, y + 4, 18, 23, INK, 286, 9)
	_t("%d comentários, nenhum educado" % (90 + int(t) * 3), 24, 452, 18, MUTED, 520)
	_round(590, 122, 224, 332, Color("f1e7cf"), 8)
	_t("VOCÊ NÃO VAI ACREDITAR", 604, 150, 18, Color("b0421c"), 200, UI.TITLE)
	for i in 3:
		_scene(["comida", "gato", "foguete"][i], Rect2(604, 162 + 96 * i, 92, 74), t * 0.3 + i)
		_wrap(["Médicos odeiam este pão", "Ele abriu a geladeira e...", "Ganhe R$ 9 mil sem sair do elevador"][i], 706, 180 + 96 * i, 16, 18, INK, 102, 4)


func _robot() -> void:
	var a: Array = f.itens[int(f.item) % f.itens.size()]
	_box(0, 70, 832, 398, Color("f2f2fa"))
	_box(0, 70, 832, 40, _brand())
	_t("Robô Escriba", 60, 100, 28, Color.WHITE, 400, UI.TITLE)
	_round(22, 76, 28, 26, Color("cfd1f5"), 7)
	_dot(31, 88, 3, INK)
	_dot(41, 88, 3, INK)
	_round(330, 124, 484, 58, Color("dcdcf6"), 12)
	_wrap(a[0], 346, 149, 20, 23, INK, 450, 2)
	_round(20, 198, 600, 196, Color.WHITE, 12)
	var full: String = a[1]
	_wrap(full.left(int(maxf(0.0, t - 0.7) * 34.0)), 40, 230, 22, 27, INK, 560, 6)
	_round(20, 410, 200, 40, UI.GOLD if t > 6 else Color("d3d3e2"), 10)
	_mid("COPIAR E COLAR", 20, 438, 22, INK, 200)
	_t("Ninguém vai perceber.", 236, 436, 18, MUTED, 400)


func _pool() -> void:
	_box(0, 35, 832, 433, Color.WHITE)
	_box(0, 35, 832, 38, Color("d7e6df"))
	_t("BOLÃO DA FIRMA   ·   R$ 10 por cabeça   ·   quem ganha paga o churrasco", 18, 61, 20, Color("0d5a39"), 790, UI.TITLE)
	var names: Array = f.contatos
	for i in mini(9, names.size()):
		var y := 84 + 41 * i
		_box(0, y, 832, 40, Color("f3f8f5") if i % 2 else Color.WHITE)
		_box(0, y + 40, 832, 1, Color("c8d8cf"))
		_t(names[i], 24, y + 28, 21, INK, 220)
		var h := absi(hash(str(names[i]) + str(f.seed)))
		for k in 3:
			_mid("%d x %d" % [(h >> k * 3) % 4, (h >> (k * 3 + 6)) % 3], 260 + 130 * k, y + 29, 22, INK, 120, UI.NUMBERS)
		_t("pagou" if h % 3 else "DEVE", 688, y + 28, 20, Color("0f7a45") if h % 3 else Color("c0392b"), 120, UI.TITLE)


func _nap() -> void:
	_box(0, 70, 832, 398, Color.WHITE)
	for i in 9:
		_box(0, 82 + i * 40, 832, 1, Color("c4d2ca"))
		for k in 6:
			_box(24 + 134 * k, 94 + i * 40, 60 + (absi(hash(i * 11 + k)) % 50), 11, Color("a9bfb4"))
	_box(0, 440, 832, 28, Color(0, 0, 0, 0.82))
	_box(120, 452, 560, 4, Color("5b5b5b"))
	_box(120, 452, 560 * fposmod(t / 600.0 + 0.1, 1.0), 4, Color("ff3b3b"))
	_t("1:%02d:%02d" % [int(t) % 60, int(t * 60) % 60], 20, 460, 17, Color.WHITE, 96, UI.NUMBERS)
	_t("10:00:00", 700, 460, 17, Color.WHITE, 110, UI.NUMBERS)


func _spy() -> void:
	_box(0, 70, 832, 398, Color.WHITE)
	_box(0, 70, 832, 40, _brand())
	_t("Caixa de " + str(f.alvo), 20, 100, 28, Color.WHITE, 500, UI.TITLE)
	_round(610, 78, 204, 25, Color("d2334a"), 6)
	_mid("ACESSO DE ADMINISTRADOR", 610, 97, 17, Color.WHITE, 204)
	var on := int(t / 2.3) % 7
	for i in 7:
		var y := 114 + 50 * i
		_box(0, y, 832, 49, Color("f3effa") if i != on else Color("e2d6f5"))
		_face(32, y + 25, 15, str(f.contatos[i % f.contatos.size()]))
		_t(str(f.contatos[i % f.contatos.size()]), 60, y + 31, 20, INK, 150, UI.TITLE)
		_t(f.itens[(i + int(f.item)) % f.itens.size()], 220, y + 31, 20, INK if i == on else MUTED, 520)
		_t("%02d:%02d" % [8 + i, (i * 13) % 60], 752, y + 31, 17, MUTED, 70, UI.NUMBERS)


func _cooked() -> void:
	_box(0, 35, 832, 433, Color.WHITE)
	_box(0, 35, 832, 40, Color("d7e6df"))
	_t("fx   =MAIOR(meta ; verdade)", 18, 63, 21, Color("0d5a39"), 700, UI.NUMBERS)
	for i in 8:
		var y := 84 + 45 * i
		_box(0, y + 44, 832, 1, Color("c8d8cf"))
		_t("Semana %d" % (i + 1), 24, y + 31, 21, INK, 160)
		var real := 52 + absi(hash(i + int(f.seed))) % 30
		var fake: bool = t * 0.55 > i
		_t("%d%%" % real, 240, y + 31, 22, Color("c0392b") if real < 80 else INK, 80, UI.NUMBERS)
		if fake:
			_line(Vector2(236, y + 23), Vector2(296, y + 23), Color("c0392b"), 3)
			_t("%d%%" % (91 + absi(hash(i * 3)) % 8), 380, y + 31, 22, Color("0f7a45"), 80, UI.NUMBERS)
			_round(480, y + 10, 300, 24, Color("d9efe1"), 6)
			_t("arredondamento", 494, y + 28, 17, Color("0f7a45"), 260)
		elif int(t * 0.55) == i:
			d.draw_rect(Rect2(366, y + 3, 100, 38), Color("0f7a45"), false, 3)


func _bank() -> void:
	_box(0, 70, 832, 398, Color("eef1f4"))
	_box(0, 70, 832, 44, _brand())
	_t("Banco Discreto", 20, 103, 31, Color.WHITE, 300, UI.TITLE)
	_round(24, 132, 372, 122, Color("17324d"), 12)
	_t("Conta particular", 46, 166, 20, UI.SOFT, 300)
	_t("R$ ███.███,00", 46, 214, 32, UI.GOLD, 330, UI.NUMBERS)
	for i in 5:
		var y := 272 + 37 * i
		_box(24, y, 784, 34, Color.WHITE)
		_t(["Depósito", "Transferência recebida", "Depósito em espécie", "Taxa de silêncio", "Transferência recebida"][i], 44, y + 24, 19, INK, 380)
		_t("+ R$ " + _money(900 + absi(hash(i + int(f.seed))) % 7000), 640, y + 24, 19, Color("0f7a45"), 160, UI.NUMBERS)
	_round(420, 132, 388, 122, Color.WHITE, 12)
	_t("Origem", 440, 164, 19, MUTED, 200)
	_t("Não declarada", 440, 200, 30, INK, 340, UI.TITLE)
	_t("Última visita: ontem, 23h47", 440, 232, 18, MUTED, 340)


# ------------------------------------------------------------------ jogos

func _over(p: Dictionary, text: String) -> void:
	if int(p.over) <= 0:
		return
	_box(0, 208, 832, 92, Color(0, 0, 0, 0.82))
	_mid(text, 0, 268, 60, UI.GOLD, 832)


func _panel(p: Dictionary, x: float, w: float, tone: Color) -> void:
	_t("PONTOS", x, 84, 22, tone, w, UI.TITLE)
	_t(str(p.score), x, 126, 40, Color.WHITE, w, UI.NUMBERS)
	_t("RECORDE", x, 176, 22, tone, w, UI.TITLE)
	_t(str(maxi(int(p.best), int(f.get("recorde", 0)))), x, 214, 32, UI.GOLD, w, UI.NUMBERS)


func _snake() -> void:
	var p: Dictionary = f.play
	_box(0, 35, 832, 433, Color("16241b"))
	var c := 28.0
	var at := Vector2(52, 104)
	_box(at.x - 6, at.y - 6, PcGames.FIELD.x * c + 12, PcGames.FIELD.y * c + 12, Color("7fa35e"))
	for y in PcGames.FIELD.y:
		for x in PcGames.FIELD.x:
			if (x + y) % 2 == 0:
				_box(at.x + x * c, at.y + y * c, c, c, Color("8bb169"))
	var food: Vector2 = at + Vector2(p.food) * c + Vector2(c, c) * 0.5
	_dot(food.x, food.y, c * (0.38 + 0.05 * sin(t * 20)), Color("d9362b"))
	_line(food - Vector2(0, c * 0.3), food + Vector2(c * 0.12, -c * 0.55), Color("3c5e2a"), 4)
	for i in range(p.body.size() - 1, -1, -1):
		var q: Vector2 = at + Vector2(p.body[i]) * c
		_round(q.x + 1.5, q.y + 1.5, c - 3, c - 3, Color("22384a").lerp(Color("3f6f8f"), float(i) / maxf(1.0, p.body.size())), 8)
	var head: Vector2 = at + Vector2(p.body[0]) * c
	_dot(head.x + c * 0.32, head.y + c * 0.36, 4, Color.WHITE)
	_dot(head.x + c * 0.68, head.y + c * 0.36, 4, Color.WHITE)
	_t("PONTOS  %d" % p.score, 54, 78, 28, Color("cfe3b9"), 300, UI.TITLE)
	_t("RECORDE  %d" % maxi(int(p.best), int(f.get("recorde", 0))), 560, 78, 28, UI.GOLD, 260, UI.TITLE)
	_over(p, "FIM DE JOGO")


func _blocks() -> void:
	var p: Dictionary = f.play
	_box(0, 35, 832, 433, Color("141a2e"))
	var c := 25.0
	var at := Vector2(292, 40)
	_box(at.x - 5, at.y - 3, PcGames.WELL.x * c + 10, PcGames.WELL.y * c + 6, Color("0a0e1c"))
	for y in PcGames.WELL.y:
		for x in PcGames.WELL.x:
			var v: int = p.well[y][x]
			if v:
				_tile(at + Vector2(x, y) * c, c, Color(TILES[v]))
	if int(p.over) <= 0:
		for q: Array in PcGames.turned(p.shape, p.turn):
			if int(p.y) + int(q[1]) >= 0:
				_tile(at + Vector2(int(p.x) + int(q[0]), int(p.y) + int(q[1])) * c, c, Color(TILES[int(p.shape) + 1]))
	_panel(p, 40, 230, Color("8ea4e0"))
	_t("LINHAS", 40, 270, 22, Color("8ea4e0"), 200, UI.TITLE)
	_t(str(p.lines), 40, 308, 32, Color.WHITE, 200, UI.NUMBERS)
	_t("PRÓXIMA", 600, 84, 22, Color("8ea4e0"), 200, UI.TITLE)
	for q: Array in PcGames.turned(p.next, 0):
		_tile(Vector2(604 + int(q[0]) * 32, 106 + int(q[1]) * 32), 32, Color(TILES[int(p.next) + 1]))
	_over(p, "FIM DE JOGO")


func _tile(at: Vector2, c: float, tone: Color) -> void:
	_box(at.x + 1, at.y + 1, c - 2, c - 2, tone)
	_box(at.x + 1, at.y + 1, c - 2, c * 0.18, tone.lightened(0.35))
	_box(at.x + 1, at.y + c - 1 - c * 0.16, c - 2, c * 0.16, tone.darkened(0.3))


func _mines() -> void:
	var p: Dictionary = f.play
	_box(0, 35, 832, 433, Color("c3c9ce"))
	var c := 41.0
	var at := Vector2(88, 92)
	var tones := ["", "2452c4", "1f7a34", "c0302b", "1a2a7a", "7a1f1f", "0f7a7a", "222222", "666666"]
	for y in PcGames.MINES.y:
		for x in PcGames.MINES.x:
			var k := Vector2i(x, y)
			var q := at + Vector2(k) * c
			if p.open.has(k):
				_box(q.x, q.y, c - 1, c - 1, Color("e6eaed"))
				if int(p.open[k]) > 0:
					_mid(str(p.open[k]), q.x, q.y + 31, 30, Color(tones[p.open[k]]), c)
				continue
			var burst: bool = p.boom.x >= 0 and p.mine.has(k)
			_box(q.x, q.y, c - 1, c - 1, Color("8c98a3") if not burst else (Color("d9362b") if k == p.boom else Color("b9c1c8")))
			if burst:
				_dot(q.x + c * 0.5, q.y + c * 0.5, 11, INK)
			else:
				_box(q.x, q.y, c - 1, 4, Color("b7c1ca"))
				_box(q.x, q.y, 4, c - 1, Color("b7c1ca"))
				if p.flag.has(k):
					_line(q + Vector2(14, 8), q + Vector2(14, 34), INK, 3)
					_poly([q + Vector2(15, 7), q + Vector2(32, 14), q + Vector2(15, 21)], Color("d9362b"))
	_round(88, 46, 130, 38, INK, 6)
	_mid("%03d" % (PcGames.BOMBS - p.flag.size()), 88, 76, 32, Color("ff5a4a"), 130, UI.NUMBERS)
	_dot(416, 65, 19, UI.GOLD)
	_dot(409, 60, 3, INK)
	_dot(423, 60, 3, INK)
	d.draw_arc(Vector2(416, 66 if p.boom.x < 0 else 80), 9, 0.3 if p.boom.x < 0 else PI + 0.3, PI - 0.3 if p.boom.x < 0 else TAU - 0.3, 12, INK, 3, true)
	_round(614, 46, 130, 38, INK, 6)
	_mid("%03d" % (int(t * 7) % 999), 614, 76, 32, Color("ff5a4a"), 130, UI.NUMBERS)
	if int(p.over) > 0 and p.boom.x < 0:
		_over(p, "LIMPOU O CAMPO!")


func _card(x: float, y: float, card: int, up: bool) -> void:
	_round(x, y, 92, 122, Color("1b2a22"), 7)
	_round(x + 1, y + 1, 90, 120, Color("fdfcf7") if up else Color("a63a32"), 7)
	if not up:
		_round(x + 8, y + 8, 76, 106, Color("c25a4e"), 5)
		return
	var red := PcGames._red(card)
	var tone := Color("c0302b") if red else INK
	var rank: String = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "V", "D", "R"][card % 13]
	_t(rank, x + 8, y + 27, 27, tone, 40, UI.TITLE)
	_suit(card / 13, Vector2(x + 74, y + 17), 10, tone)
	_suit(card / 13, Vector2(x + 46, y + 76), 24, tone)


func _suit(kind: int, at: Vector2, s: float, tone: Color) -> void:
	match kind:
		1: _heart(at.x, at.y, s * 0.85, tone)
		2: _poly([at + Vector2(0, -s), at + Vector2(s * 0.7, 0), at + Vector2(0, s), at + Vector2(-s * 0.7, 0)], tone)
		0:
			_dot(at.x - s * 0.4, at.y + s * 0.15, s * 0.45, tone)
			_dot(at.x + s * 0.4, at.y + s * 0.15, s * 0.45, tone)
			_poly([at + Vector2(-s * 0.78, 0), at + Vector2(0, -s), at + Vector2(s * 0.78, 0)], tone)
			_poly([at, at + Vector2(s * 0.3, s), at + Vector2(-s * 0.3, s)], tone)
		_:
			for v: Vector2 in [Vector2(0, -0.45), Vector2(-0.45, 0.18), Vector2(0.45, 0.18)]:
				_dot(at.x + v.x * s, at.y + v.y * s, s * 0.42, tone)
			_poly([at, at + Vector2(s * 0.3, s), at + Vector2(-s * 0.3, s)], tone)


func _cards() -> void:
	var p: Dictionary = f.play
	_box(0, 35, 832, 433, Color("1f6b45"))
	if not p.stock.is_empty():
		_card(24, 46, 0, false)
	if not p.waste.is_empty():
		_card(130, 46, p.waste[-1], true)
	for i in 4:
		if int(p.home[i]) > 0:
			_card(394 + 106 * i, 46, i * 13 + int(p.home[i]) - 1, true)
		else:
			d.draw_rect(Rect2(394 + 106 * i, 46, 92, 122), Color("2f8a5b"), false, 3)
			_suit(i, Vector2(440 + 106 * i, 107), 20, Color("2f8a5b"))
	for i in 7:
		var pile: Array = p.piles[i]
		var gap := minf(26.0, 170.0 / maxf(1.0, pile.size()))
		for k in pile.size():
			_card(24 + 113 * i, 186 + k * gap, pile[k][0], pile[k][1])
	if int(p.over) > 0:
		_over(p, "VOCÊ VENCEU!" if int(p.home[0]) + int(p.home[1]) + int(p.home[2]) + int(p.home[3]) == 52 else "SEM JOGADAS")


func _slot() -> void:
	var p: Dictionary = f.play
	_box(0, 70, 832, 398, Color("5c0d22"))
	for i in 14:
		_dot(30 + i * 59, 84, 7, UI.GOLD if (i + int(t * 5)) % 2 else Color("a3601f"))
		_dot(30 + i * 59, 456, 7, UI.GOLD if (i + int(t * 5)) % 2 else Color("a3601f"))
	_mid("CAPIVARA DA SORTE", 0, 132, 44, UI.GOLD, 832)
	var turning := fposmod(t * PcGames.RATE.caca, 1.0) < 0.45
	for i in 3:
		var x := 146 + 184 * i
		_round(x, 152, 170, 170, Color("fff4d8"), 14)
		var icon: int = (int(t * 40) + i * 2) % 6 if turning and fposmod(t * PcGames.RATE.caca, 1.0) < 0.2 + 0.1 * i else p.reels[i]
		_lucky(PcGames.REELS[icon], Vector2(x + 85, 238), 60)
	_round(146, 338, 250, 60, Color("3a0615"), 10)
	_t("SALDO  R$ %d" % p.cash, 166, 378, 29, Color.WHITE if int(p.cash) > 30 else UI.RED, 224, UI.TITLE)
	_round(412, 338, 272, 60, UI.VERMILION if not turning else Color("a33a1f"), 30)
	_mid("GIRAR  (R$ %d)" % p.bet, 412, 379, 32, Color.WHITE, 272)
	var note := "GANHOU R$ %d!" % p.won if int(p.won) > int(p.bet) else ("QUASE! Tenta de novo!" if p.reels[0] == p.reels[1] else "A sorte está chegando")
	_mid(note if not turning else "...", 0, 438, 30, UI.GOLD if int(p.won) > int(p.bet) else Color("f0c9a0"), 832)


func _lucky(kind: String, at: Vector2, s: float) -> void:
	match kind:
		"capivara":
			_oval(at.x, at.y + s * 0.1, s * 0.75, s * 0.6, Color("8a5a34"))
			_round(at.x - s * 0.15, at.y - s * 0.35, s * 0.95, s * 0.72, Color("a06c40"), s * 0.25)
			_dot(at.x + s * 0.08, at.y - s * 0.4, s * 0.14, Color("8a5a34"))
			_dot(at.x + s * 0.25, at.y - s * 0.12, s * 0.07, INK)
			_dot(at.x + s * 0.7, at.y - s * 0.02, s * 0.07, INK)
			_dot(at.x + s * 0.02, at.y - s * 0.62, s * 0.2, Color("f29a2e"))
		"laranja":
			_dot(at.x, at.y, s * 0.62, Color("f08c22"))
			_oval(at.x + s * 0.2, at.y - s * 0.66, s * 0.26, s * 0.12, Color("3f8a3f"), -0.4)
		"sino":
			_poly([at + Vector2(-s * 0.6, s * 0.35), at + Vector2(-s * 0.3, -s * 0.5), at + Vector2(s * 0.3, -s * 0.5), at + Vector2(s * 0.6, s * 0.35)], Color("e8b32c"))
			_dot(at.x, at.y + s * 0.45, s * 0.16, Color("a87314"))
		"trevo":
			for i in 4:
				_dot(at.x + cos(i * PI / 2 + PI / 4) * s * 0.3, at.y + sin(i * PI / 2 + PI / 4) * s * 0.3, s * 0.32, Color("2f8f4a"))
			_line(at, at + Vector2(s * 0.2, s * 0.8), Color("2f8f4a"), 7)
		"moeda":
			_dot(at.x, at.y, s * 0.62, Color("d99a1c"))
			_dot(at.x, at.y, s * 0.5, Color("f5c84a"))
			_mid("$", at.x - s * 0.5, at.y + s * 0.34, int(s), Color("a8700f"), s)
		_:
			_mid("7", at.x - s, at.y + s * 0.62, int(s * 1.9), Color("d2272e"), s * 2)


func _chart() -> void:
	_box(0, 70, 832, 398, Color("0d1626"))
	var name: String = f.itens[int(f.item) % f.itens.size()]
	_t(name, 22, 106, 32, Color.WHITE, 260, UI.TITLE)
	var price := 0.0
	var last := 0.0
	var lows: Array = []
	for i in 34:
		var n := int(t * 0.9) + i
		var v := 160.0 + 58.0 * sin(n * 0.21 + int(f.seed) % 9) + 24.0 * sin(n * 0.67) + float(absi(hash(n)) % 22) + (n % 90) * 0.7
		lows.append(v)
	for i in 33:
		var a: float = lows[i]
		var b: float = lows[i + 1]
		var up := b < a
		var x := 24 + i * 17.0
		var c := Color("2fc68a") if up else Color("ea4b4b")
		_line(Vector2(x + 5, minf(a, b) + 66 - 12), Vector2(x + 5, maxf(a, b) + 66 + 12), c, 2)
		_box(x, minf(a, b) + 66, 11, maxf(4.0, absf(a - b)), c)
		price = 40.0 - b * 0.1
		last = 40.0 - a * 0.1
	_t("R$ %.2f" % price, 300, 106, 32, Color("2fc68a") if price >= last else Color("ea4b4b"), 200, UI.NUMBERS)
	_round(604, 88, 210, 366, Color("16243a"), 8)
	_t("Sua carteira", 620, 118, 22, UI.SOFT, 180, UI.TITLE)
	_t("%+.1f%%" % (-4.0 - float(int(f.seed) % 23) + 3.0 * sin(t * 0.4)), 620, 166, 38, Color("ea4b4b"), 190, UI.NUMBERS)
	_round(620, 200, 178, 48, Color("2fc68a"), 8)
	_mid("COMPRAR", 620, 234, 27, INK, 178)
	_round(620, 260, 178, 48, Color("ea4b4b"), 8)
	_mid("VENDER", 620, 294, 27, Color.WHITE, 178)
	_wrap("Dica do tubarão: compre na baixa. Está sempre na baixa.", 620, 346, 18, 22, Color("9db2c9"), 178, 5)


## O recado que a chefia manda da mesa dela.
func _notice() -> void:
	_box(0, 0, 832, FLOOR, Color("16323a"))
	var jump := absf(sin(t * 5.0)) * 8.0
	_round(96, 96 - jump, 640, 276, Color("081a1e"), 14)
	_round(90, 88 - jump, 640, 276, UI.PAPER, 14)
	_round(90, 88 - jump, 640, 58, UI.VERMILION, 14)
	_box(90, 122 - jump, 640, 24, UI.VERMILION)
	_t("MENSAGEM DA CHEFIA", 120, 132 - jump, 36, Color.WHITE, 580, UI.TITLE)
	_oval(200, 246 - jump, 62, 36, Color.WHITE)
	d.draw_arc(Vector2(200, 246 - jump), 62, PI, TAU, 28, INK, 6, true)
	_dot(200 + 24 * sin(t * 2.0), 246 - jump, 20, INK)
	_dot(206 + 24 * sin(t * 2.0), 240 - jump, 6, Color.WHITE)
	_t("Eu estou vendo", 296, 238 - jump, 46, INK, 420, UI.TITLE)
	_t("a sua tela, %s." % f.user, 296, 284 - jump, 40, INK, 420, UI.TITLE)
	_round(300, 306 - jump, 170, 42, UI.GOLD, 8)
	_mid("DESCULPA", 300, 336 - jump, 26, INK, 170)


func _virus() -> void:
	_box(0, 0, 832, FLOOR, Color("1b6fa8") if int(t * 6) % 7 else Color("0d4c78"))
	var wins: Array = f.janelas
	var n := mini(wins.size() * 2, 3 + int(t * 1.6))
	for i in n:
		var h := absi(hash(i * 97 + int(f.seed)))
		var x := 14 + h % 520
		var y := 12 + (h / 997) % 300
		var w: Array = wins[i % wins.size()]
		_box(x + 6, y + 6, 288, 128, Color(0, 0, 0, 0.4))
		_box(x, y, 288, 128, Color("f3efe2"))
		_box(x, y, 288, 30, [Color("c0302b"), Color("6c2fa8"), Color("0f7a45"), Color("d9791b")][i % 4])
		_t(w[0], x + 10, y + 24, 22, Color.WHITE, 230, UI.TITLE)
		_mid("X", x + 256, y + 24, 22, Color.WHITE, 28)
		_wrap(w[1], x + 14, y + 62, 20, 23, INK, 262, 2)
		_round(x + 90, y + 94, 108, 26, UI.GOLD if int(t * 8 + i) % 2 else UI.VERMILION, 5)
		_mid("CLIQUE!", x + 90, y + 114, 20, INK, 108)
