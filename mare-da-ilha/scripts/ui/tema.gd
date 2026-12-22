class_name Tema
extends RefCounted
## Cores, letras e desenhos da interface. Cara de transmissão esportiva: tinta escura, algarismos
## grandes e estreitos, uma cor de ação só.

const TINTA := Color("#06131b")
const FUNDO := Color(0.024, 0.075, 0.106, 0.80)
const FUNDO2 := Color(0.04, 0.11, 0.15, 0.92)
const ESPUMA := Color("#f5f2ea")
const CINZA := Color("#9db1ba")
const LINHA := Color(0.96, 0.95, 0.92, 0.14)
const CORAL := Color("#ff5a36")
const SOL := Color("#ffb52e")
const LAGOA := Color("#22c7b8")
const PERIGO := Color("#ff3b4e")
const CAMISAS := {"vermelho": Color("#e5383b"), "azul": Color("#2a7de1"), "branco": Color("#f4f4f2"), "amarelo": Color("#ffc52e")}

static var _f := {}


static func fonte(n: String) -> Font:
	if _f.is_empty():
		for q: Array in [["num", "saira-extra-condensed-latin-800-normal"], ["num_m", "saira-extra-condensed-latin-700-normal"], ["num_l", "saira-extra-condensed-latin-500-normal"], ["tit", "saira-extra-condensed-latin-900-normal"],
				["cond", "barlow-condensed-latin-600-normal"], ["cond_m", "barlow-condensed-latin-500-normal"], ["cond_b", "barlow-condensed-latin-700-normal"],
				["txt", "barlow-latin-500-normal"], ["txt_l", "barlow-latin-400-normal"], ["txt_b", "barlow-latin-600-normal"]]:
			var ff := FontFile.new()
			ff.data = FileAccess.get_file_as_bytes("res://assets/fontes/%s.woff2" % q[1])
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff.generate_mipmaps = true
			ff.allow_system_fallback = true
			_f[q[0]] = ff
	return _f[n]


## Texto com alinhamento: ax 0 esquerda, 0.5 meio, 1 direita; y é a linha de base.
static func texto(c: CanvasItem, p: Vector2, s: String, f: String, tam: int, cor := ESPUMA, ax := 0.0, espaco := 0.0) -> float:
	var ff := fonte(f)
	var w := 0.0
	if espaco == 0.0:
		w = ff.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		c.draw_string(ff, p - Vector2(w * ax, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
		return w
	for ch in s:
		w += ff.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + espaco
	w -= espaco
	var x := p.x - w * ax
	for ch in s:
		c.draw_string(ff, Vector2(x, p.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
		x += ff.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + espaco
	return w


static func largura(s: String, f: String, tam: int) -> float:
	return fonte(f).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x


static var _cx := {}

static func caixa(c: CanvasItem, r: Rect2, cor := FUNDO, raio := 4.0, borda := Color.TRANSPARENT, esp := 1.0) -> void:
	var k := "%s|%s|%s|%s" % [cor.to_html(), raio, borda.to_html(), esp]
	if not _cx.has(k):
		var s := StyleBoxFlat.new()
		s.bg_color = cor
		s.set_corner_radius_all(int(raio))
		s.corner_detail = 6
		s.anti_aliasing = true
		if borda.a > 0.0:
			s.border_color = borda
			s.set_border_width_all(int(esp))
		_cx[k] = s
	c.draw_style_box(_cx[k], r)


## Botão do teclado ou do controle, com a cor certa. Devolve a largura usada.
static func tecla(c: CanvasItem, p: Vector2, acao: String, alt := 28.0) -> float:
	var t := Controle.tecla(acao)
	var h := alt
	if Controle.com_controle and t in ["A", "B", "X", "Y", "✕", "○", "□", "△"]:
		var cor: Color = {"A": Color("#6cc04a"), "B": Color("#e5383b"), "X": Color("#3b82f6"), "Y": Color("#ffc52e"), "✕": Color("#7aa7e8"), "○": Color("#f0707a"), "□": Color("#e39ad0"), "△": Color("#5fd3b3")}[t]
		var o := p + Vector2(h * 0.5, 0)
		c.draw_circle(o, h * 0.5, Color(0.02, 0.05, 0.07, 0.95), true, -1.0, true)
		c.draw_arc(o, h * 0.5 - 1.0, 0, TAU, 32, cor, 1.6, true)
		match t:
			"✕":
				c.draw_line(o + Vector2(-1, -1) * h * 0.17, o + Vector2(1, 1) * h * 0.17, cor, 2.4, true)
				c.draw_line(o + Vector2(1, -1) * h * 0.17, o + Vector2(-1, 1) * h * 0.17, cor, 2.4, true)
			"○":
				c.draw_arc(o, h * 0.20, 0, TAU, 24, cor, 2.4, true)
			"□":
				c.draw_rect(Rect2(o - Vector2(1, 1) * h * 0.17, Vector2(1, 1) * h * 0.34), cor, false, 2.4)
			"△":
				c.draw_polyline(PackedVector2Array([o + Vector2(0, -0.22) * h, o + Vector2(0.21, 0.14) * h, o + Vector2(-0.21, 0.14) * h, o + Vector2(0, -0.22) * h]), cor, 2.4, true)
			_:
				texto(c, o + Vector2(0, h * 0.20), t, "cond_b", int(h * 0.62), cor, 0.5)
		return h
	if t in ["▲", "▼"]:
		var o := p + Vector2(h * 0.5, 0)
		var a := h * 0.5
		c.draw_rect(Rect2(o + Vector2(-a * 0.33, -a), Vector2(a * 0.66, a * 2)), Color(0.1, 0.16, 0.2))
		c.draw_rect(Rect2(o + Vector2(-a, -a * 0.33), Vector2(a * 2, a * 0.66)), Color(0.1, 0.16, 0.2))
		c.draw_rect(Rect2(o + Vector2(-a * 0.33, -a if t == "▲" else a * 0.33), Vector2(a * 0.66, a * 0.67)), ESPUMA)
		return h
	var w := maxf(largura(t, "cond_b", int(h * 0.58)) + h * 0.55, h)
	caixa(c, Rect2(p + Vector2(0, -h * 0.5), Vector2(w, h)), Color(0.95, 0.94, 0.91, 0.96), 5)
	texto(c, p + Vector2(w * 0.5, h * 0.20), t, "cond_b", int(h * 0.58), TINTA, 0.5)
	return w


static func hms(s: float) -> String:
	var i := maxi(int(ceilf(s)), 0)
	return "%d:%02d" % [i / 60, i % 60]


static func sai(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = fonte("txt")
	t.default_font_size = 18
	return t
