class_name Hud
extends Control
## Grafismo de transmissão. Tudo desenhado por código, com as mesmas peças em todos os esportes.
## Regras: placa escura com um canto redondo (a curva do símbolo); placa clara só para quem é do jogador ou está escolhido;
## vermelho avisa, verde é a hora certa, ouro é o primeiro lugar. O que muda de valor ou de posição desliza até lá.
## Cada esporte desenha o seu em Sport._hud(h), chamado a cada quadro.

const NAVY := Brand.INK
const NAVY2 := Brand.INK2
const CORAL := Brand.RED
const GOLD := Brand.GOLD
const TEAL := Brand.GREEN
const VIOLET := Color("#8C6BE0")
const SILVER := Brand.SILVER
const BRONZE := Brand.BRONZE
const WHITE := Color("#FFFFFF")
const CHALK := Brand.CHALK
const DIM := Brand.DIM

static var F := {}
static var calm := false           # menus sem movimento
static var tips := 1               # linha de comandos: 0 sempre, 1 some depois de um tempo, 2 nunca
static var board_mode := 0         # classificação: 0 completa, 1 só os três primeiros e você, 2 escondida
static var plate := 0.92           # opacidade das placas
static var contrast := false       # alto contraste
static var voice := false          # lê menus e avisos em voz alta
static var _voice_id := ""
var commentary := ""
var caption_left := 0.0
var court_line := ""
var court_time := 0.0
var caption_y := 0.0
var captions: Array = []           # legendas dos sons: [texto, tempo]

var W := 1600.0
var H := 900.0
var sport: Node                    # quem desenha (tem _hud)
var time := 0.0
var _msgs: Array = []              # avisos no centro: {t, len, text, sub, color}
var _pops: Array = []              # textos que sobem: {t, text, color, pos}
var _flags := {}
var al := 1.0                      # opacidade de tudo que é desenhado a seguir (entrada das telas)
var _mem := {}                     # valores que deslizam: chave -> [valor, quadro em que foi usado]
var _frame := 0
var _dt := 0.016
var _tip := ["", 0.0]
var pop_y := 0.62                  # altura dos avisos curtos sem lugar marcado; quem joga no meio da tela sobe isto
static var _sb := StyleBoxFlat.new()
var clickables: Array = []         # [Rect2, id] do quadro atual (menus com mouse)


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("legendas")
	if F.is_empty():
		for n: String in ["cartaz", "titulo", "destaque", "numero", "texto", "texto_forte"]:
			F[n] = load("res://assets/fonts/%s.ttf" % n)


func _process(dt: float) -> void:
	time += dt
	_dt = dt
	for m: Dictionary in _msgs:
		m["t"] += dt
	_msgs = _msgs.filter(func(m: Dictionary) -> bool: return m["t"] < m["len"])
	for m: Dictionary in _pops:
		m["t"] += dt
	caption_left = maxf(0.0, caption_left - dt)
	court_time = maxf(0.0, court_time - dt)
	for c: Array in captions:
		c[1] += dt
	captions = captions.filter(func(c: Array) -> bool: return c[1] < 2.2)
	_pops = _pops.filter(func(m: Dictionary) -> bool: return m["t"] < 1.1)
	queue_redraw()


func _draw() -> void:
	W = size.x
	H = size.y
	al = 1.0
	_frame += 1
	if is_inside_tree() and H > 1.0:
		Brand.px = maxf(0.5, get_viewport().get_screen_transform().get_scale().y * get_global_transform_with_canvas().get_scale().y)
	if _frame % 240 == 0:
		for k: String in _mem.keys():
			if _frame - int(_mem[k][1]) > 240:
				_mem.erase(k)
	clickables.clear()
	caption_y = H - 151.0
	if sport != null and is_instance_valid(sport):
		sport._hud(self)
		if sport is Sport:
			(sport as Sport).arte.draw(sport, self)
	for m: Dictionary in _pops:
		var u := float(m["t"]) / 1.1
		var c: Color = m["color"]
		c.a = 1.0 - smoothstep(0.6, 1.0, u)
		var s := 34.0 * (1.0 + 0.35 * maxf(0.0, 1.0 - u * 7.0)) * float(m["k"])
		text((m["pos"] as Vector2) + Vector2(0, -60 * u), m["text"], s, c, "destaque", 0, 6)
	al = 1.0
	var narrator := caption_left > 0.0 and Sfx.captions
	if narrator or (court_time > 0.0 and is_instance_valid(sport) and sport is Duel and sport.chatting()):
		var line := commentary if narrator else court_line
		var width := minf(W * 0.80, text_w(line, 24, "texto_forte") + 46)
		var strip := Rect2((W - width) * 0.5, caption_y, width, 43)
		rect(strip, Color(0, 0, 0, 0.84), 6)
		draw_rect(Rect2(strip.position + Vector2(0,5),Vector2(4,33)), GOLD if narrator else WHITE)
		text(strip.get_center(), line, 24, WHITE, "texto_forte", 0, 0, width-32)
	for i in captions.size():
		var tw := text_w("[ %s ]" % captions[i][0], 24, "texto_forte") + 36
		rect(Rect2(W - 40 - tw, H * 0.42 + i * 42, tw, 36), Color(0, 0, 0, 0.82), 6)
		text(Vector2(W - 40 - tw * 0.5, H * 0.42 + i * 42 + 18), "[ %s ]" % captions[i][0], 24, WHITE, "texto_forte")
	if not _msgs.is_empty():
		_draw_msg(_msgs[-1])


# ------------------------------------------------------------------ avisos

## Fala um texto com a voz do sistema, se a opção estiver ligada.
static func speak(s: String) -> void:
	if not voice or DisplayServer.get_name() == "headless" or not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	if _voice_id == "":
		var l := DisplayServer.tts_get_voices_for_language("pt")
		if l.is_empty():
			return
		_voice_id = l[0]
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(s, _voice_id)


## O comentário fica acima dos controles até o fim da fala.
func subtitle(line: String, seconds: float) -> void:
	commentary = line
	caption_left = seconds


## Legenda de um som importante ("apito", "trave").
func caption(s: String) -> void:
	for c: Array in captions:
		if c[0] == s:
			c[1] = 0.0
			return
	captions.append([s, 0.0])


func say(t: String, sub := "", color := WHITE, dur := 1.8) -> void:
	speak(t + ". " + sub)
	_msgs.append({"t": 0.0, "len": dur, "text": t, "sub": sub, "color": color})


func pop(t: String, color := WHITE, pos := Vector2(-1, -1), k := 1.0) -> void:
	if color == GOLD:
		Ctl.rumble(0.35, 0.0, 0.09)
	elif color == CORAL:
		Ctl.rumble(0.0, 0.35, 0.14)
	if pos.x < 0:
		pos = Vector2(W * 0.5, H * pop_y)
	_pops.append({"t": 0.0, "text": t, "color": color, "pos": pos, "k": k})


func clear_msgs() -> void:
	_msgs.clear()
	_pops.clear()
	caption_left = 0.0
	court_time = 0.0


func _draw_msg(m: Dictionary) -> void:
	var t: float = m["t"]
	var out := 1.0 - smoothstep(float(m["len"]) - 0.25, float(m["len"]), t)
	var e := ease_out(clampf(t / 0.30, 0, 1)) * out
	var c: Color = m["color"]
	var tx := str(m["text"])
	var sz := minf(56.0, 56.0 * (W * 0.46) / maxf(1.0, text_w(tx, 56, "cartaz")))
	var w := maxf(text_w(tx, sz, "cartaz"), text_w(m["sub"], 26, "texto_forte")) + 120.0
	var hh := 108.0 if m["sub"] == "" else 146.0
	var y := H * 0.26
	if sport is Duel and not sport.live and sport.t-sport.table_since<5.2 and Hud.board_mode!=2:
		y = minf(H*0.16,H*0.407-hh-28)
	# faixa que abre do meio e some nas pontas; as três raias passam por baixo dela
	var col := Color(NAVY, 0.90 * e)
	var x0 := W * 0.5 - w * 0.5 * e
	var x1 := W * 0.5 + w * 0.5 * e
	grad(Rect2(x0 - 90, y, 90, hh), Color(NAVY, 0), col)
	draw_rect(Rect2(x0, y, x1 - x0, hh), col)
	grad(Rect2(x1, y, 90, hh), col, Color(NAVY, 0))
	for k in 3:
		var u := ease_out(clampf((t - 0.05 * k) / 0.45, 0, 1)) * out
		draw_rect(Rect2(x0 + (x1 - x0) * (1.0 - u) * 0.5, y + hh + 3 + k * 6, (x1 - x0) * u, 3), Color(Brand.LANES[k], u))
	if e > 0.4:
		c.a = (e - 0.4) / 0.6
		text(Vector2(W * 0.5, y + 54), tx, sz, c, "cartaz")
		if m["sub"] != "":
			text(Vector2(W * 0.5, y + 114), m["sub"], 26, Color(DIM.lightened(0.3), c.a), "texto_forte")


static func ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


# ------------------------------------------------------------------ peças

## Valor que desliza até `to` (posição de uma linha, largura de uma barra). A primeira vez já nasce no lugar.
func glide(k: String, to: float, speed := 14.0) -> float:
	var v := to
	if _mem.has(k) and _frame - int(_mem[k][1]) < 12 and not calm:
		v = lerpf(float(_mem[k][0]), to, 1.0 - exp(-speed * _dt))
		if absf(v - to) < 0.3 and absf(to) > 2.0:
			v = to
	_mem[k] = [v, _frame]
	return v


## Acende por um instante quando o texto guardado em k muda: 1 na hora da troca, 0 parado.
func changed(k: String, v: String, dur := 0.7) -> float:
	var q := "~" + k
	if not _mem.has(q) or _frame - int(_mem[q][1]) > 12:
		_mem[q] = [v, _frame, -9.0]
	elif str(_mem[q][0]) != v:
		_mem[q] = [v, _frame, time]
	_mem[q][1] = _frame
	return clampf(1.0 - (time - float(_mem[q][2])) / dur, 0.0, 1.0)


func _box(r: Rect2, c: Color, tl: float, tr: float, br: float, bl: float) -> void:
	_sb.bg_color = Color(c, c.a * al)
	_sb.draw_center = true
	_sb.set_border_width_all(0)
	_sb.corner_radius_top_left = int(tl)
	_sb.corner_radius_top_right = int(tr)
	_sb.corner_radius_bottom_right = int(br)
	_sb.corner_radius_bottom_left = int(bl)
	draw_style_box(_sb, r)


## Placa do jogo: três cantos vivos e um redondo, como a curva do símbolo. `curve` diz o tamanho da curva (0: canto vivo).
## Uma placa larga pedida em vermelho sai escura com um fio vermelho embaixo: cabeçalho ou aviso, sem pintar a tela.
func slab(r: Rect2, c: Color, curve := 14.0) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0:
		return
	var red := r.size.x > 40.0 and absf(c.r - CORAL.r) + absf(c.g - CORAL.g) + absf(c.b - CORAL.b) < 0.02
	var line_a := c.a
	if red:
		c = Color(NAVY2, c.a)
	c = _plate_col(c)
	var q := minf(curve * 1.5, minf(r.size.y * 0.5, r.size.x * 0.5))
	if r.size.x <= 14.0:
		q = 0.0
	_box(r, c, 0, q, 0, 0)
	if red:
		draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x, 4), Color(CORAL, line_a * al))


func _plate_col(c: Color) -> Color:
	if c.a > 0.5 and c.get_luminance() < 0.25:
		c.a = 1.0 if contrast else minf(1.0, c.a * plate / 0.92)
	if contrast and c.a > 0.5 and c.get_luminance() < 0.5:
		c = Color(c.darkened(0.35), 1.0)
	return c


func rect(r: Rect2, c: Color, radius := 8.0) -> void:
	if r.size.x < 0.5 or r.size.y < 0.5:
		return
	c = _plate_col(c)
	if radius >= 6.0:
		_box(r, c, 0, minf(radius * 1.5, minf(r.size.x, r.size.y) * 0.5), 0, 0)
	else:
		_box(r, c, radius, radius, radius, radius)


func frame(r: Rect2, c: Color, w := 2.0, radius := 8.0) -> void:
	_sb.draw_center = false
	_sb.border_color = Color(c, c.a * al)
	_sb.set_border_width_all(int(w))
	_sb.set_corner_radius_all(0)
	_sb.corner_radius_top_right = int(minf(radius * 1.5, minf(r.size.x, r.size.y) * 0.5))
	draw_style_box(_sb, r)


## Degradê: da esquerda para a direita, ou de cima para baixo com `down`.
func grad(r: Rect2, c0: Color, c1: Color, down := false) -> void:
	c0.a *= al
	c1.a *= al
	draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]),
		PackedColorArray([c0, c0 if down else c1, c1, c1 if down else c0]))


## Desenho da marca ou ícone ("i:Judô"), com h de altura e o canto de cima à esquerda em p. Devolve a largura.
func art(n: String, p: Vector2, h: float, c := WHITE) -> float:
	var t := Brand.tex(n, h)
	var w := Brand.width(n, h)
	if t != null:
		draw_texture_rect(t, Rect2(p, Vector2(w, h)), false, Color(c, c.a * al))
	return w


func icon(n: String, center: Vector2, h: float, c := WHITE) -> void:
	art("i:" + n, center - Vector2(h, h) * 0.5, h, c)


func text_w(s: String, sz: float, font := "texto") -> float:
	return (F[font] as Font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x


## Texto centrado na vertical em p. align: -1 esquerda, 0 centro, 1 direita. maxw encolhe a letra.
func text(p: Vector2, s: String, sz: float, c := WHITE, font := "texto", align := 0, outline := 0, maxw := 0.0) -> float:
	if s == "" or c.a * al <= 0.004:
		return 0.0
	c.a *= al
	var f: Font = F[font]
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	if maxw > 0.0 and w > maxw:
		sz = maxf(8.0, floorf(sz * maxw / w))
		w = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	var x := p.x - (w * 0.5 if align == 0 else (w if align > 0 else 0.0))
	var y := p.y + (f.get_ascent(int(sz)) - f.get_descent(int(sz))) * 0.5
	if contrast and c.get_luminance() > 0.3:
		c = Color(c.lerp(WHITE, 0.45), c.a)
		outline = maxi(outline, 7)
	if outline > 0:
		if c.get_luminance() < 0.55 and c.s < 0.25:
			c = Color(c.lightened(0.45), c.a)       # cinza com contorno some sobre a cena
		draw_string_outline(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), outline, Color(NAVY if not contrast else Color.BLACK, c.a * (0.85 if not contrast else 1.0)))
	draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), c)
	return w


## Texto com quebra de linha. Devolve a altura usada.
func para(p: Vector2, s: String, sz: float, w: float, c := WHITE, font := "texto") -> float:
	var f: Font = F[font]
	c.a *= al
	draw_multiline_string(f, p + Vector2(0, f.get_ascent(int(sz))), s, HORIZONTAL_ALIGNMENT_LEFT, w, int(sz), -1, c)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, int(sz)).y


func flag(cod: String, r: Rect2) -> void:
	if not _flags.has(cod):
		_flags[cod] = Stage.flag_tex(cod)
	draw_texture_rect(_flags[cod], r, false, Color(1, 1, 1, al))
	draw_rect(r, Color(0, 0, 0, 0.3 * al), false, 1.0)


## Largura do desenho de um comando.
func key_w(b: String, sz := 34.0) -> float:
	return glyph_w(Ctl.glyph(b), sz)


func glyph_w(g: Dictionary, sz: float) -> float:
	match str(g["k"]):
		"face", "alavanca", "seta": return sz
	return maxf(sz, text_w(g["t"], sz * 0.56, "texto_forte") + sz * 0.6)


## Tecla ou botão desenhado, com a borda esquerda em p. Devolve a largura.
func key(p: Vector2, b: String, sz := 34.0, on := false) -> float:
	return glyph(p, Ctl.glyph(b), sz, on)


func glyph(p: Vector2, g: Dictionary, sz := 34.0, on := false) -> float:
	var w := glyph_w(g, sz)
	var press := 3.0 if on else 0.0
	var c := Vector2(p.x + w * 0.5, p.y + press)
	match str(g["k"]):
		"face":
			draw_circle(c + Vector2(0, 3), sz * 0.5, Color(0, 0, 0, 0.45 * al), true, -1, true)
			draw_circle(c, sz * 0.5, Color(GOLD if on else NAVY2, al), true, -1, true)
			draw_arc(c, sz * 0.5 - 1.5, 0, TAU, 32, Color(1, 1, 1, 0.35 * al), 2.0, true)
			face(c, g, sz, NAVY if on else g["c"])
		"alavanca":
			draw_circle(c, sz * 0.5, Color(NAVY2, al), true, -1, true)
			draw_arc(c, sz * 0.5 - 1.5, 0, TAU, 32, Color(1, 1, 1, 0.55 * al), 2.0, true)
			var o := Vector2(Ctl.dir.x, -Ctl.dir.y) * sz * 0.16 if g["t"] == "L" else Vector2.ZERO
			draw_circle(c + o, sz * 0.31, Color(GOLD if on else CHALK, al), true, -1, true)
			text(c + o, g["t"], sz * 0.42, NAVY, "texto_forte")
		_:
			_box(Rect2(p.x, p.y - sz * 0.5 + 4, w, sz), Color(0, 0, 0, 0.5), 4, 4, 4, 4)
			var q := 4.0 if g["k"] != "ombro" else sz * 0.36
			_box(Rect2(p.x, p.y - sz * 0.5 + press, w, sz), GOLD if on else CHALK, q, q, 4, 4)
			if g["k"] == "seta":
				arrow(c, g["t"], sz * 0.27, NAVY)
			else:
				text(c, g["t"], sz * 0.56, NAVY, "texto_forte")
	return w


func arrow(c: Vector2, t: String, r: float, col: Color) -> void:
	var d := Vector2.from_angle({"◀": PI, "▶": 0.0, "▲": -PI / 2, "▼": PI / 2}[t])
	var s := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([c + d * r, c - d * r * 0.7 + s * r * 0.95, c - d * r * 0.7 - s * r * 0.95]), Color(col, col.a * al))


## Letra ou símbolo do botão redondo (cruz, bola, quadrado e triângulo no PlayStation).
func face(c: Vector2, g: Dictionary, sz: float, col: Color) -> void:
	var r := sz * 0.21
	var w := maxf(2.0, sz * 0.085)
	if not str(g["t"]) in ["cruz", "bola", "quadrado", "triangulo"]:
		text(c, g["t"], sz * 0.60, col, "texto_forte")
		return
	col.a *= al
	match str(g["t"]):
		"cruz":
			draw_line(c + Vector2(-r, -r), c + Vector2(r, r), col, w, true)
			draw_line(c + Vector2(-r, r), c + Vector2(r, -r), col, w, true)
		"bola":
			draw_arc(c, r * 1.1, 0, TAU, 28, col, w, true)
		"quadrado":
			draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), col, false, w, true)
		"triangulo":
			draw_polyline(PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r * 1.1, r * 0.75), c + Vector2(-r * 1.1, r * 0.75), c + Vector2(0, -r * 1.15), c + Vector2(r * 1.1, r * 0.75)]), col, w, true)


## Comando no centro de um círculo já desenhado (anéis e trilha de ritmo).
func in_circle(c: Vector2, b: String, sz: float, col: Color, maxw := 60.0) -> void:
	var g := Ctl.glyph(b)
	match str(g["k"]):
		"seta": arrow(c, g["t"], sz * 0.55, col)
		"face": face(c, g, sz * 1.9, col)
		_: text(c, g["t"], sz, col, "texto_forte", 0, 0, maxw)


## Linha de comandos: "Segure {a} para correr". Teclas entre chaves.
## Na opção automática ela aparece quando o comando muda e se recolhe depois de alguns segundos.
func hint(s: String, y := -1.0, sz := 30.0) -> void:
	if tips == 2 and sport is Sport:
		return
	var a0 := al
	if sport is Sport:
		var id := _digits.sub(s, "", true)
		if _tip[0] != id:
			_tip = [id, time]
		if tips == 1:
			al *= 1.0 - 0.62 * smoothstep(7.0, 8.0, time - float(_tip[1]))
	if y < 0.0:
		y = H - 52.0
	var w := hint_w(s, sz)
	if w > W - 120.0:
		sz *= (W - 120.0) / w
		w = hint_w(s, sz)
	var x := W * 0.5 - w * 0.5
	slab(Rect2(x - 30, y - sz * 0.92, w + 60, sz * 1.84), Color(NAVY, 0.84), 16)
	hint_at(Vector2(x, y), s, sz)
	al = a0


static var _digits := RegEx.create_from_string("[0-9,.]+")


## Pedaços de uma linha de comandos: [["k", tecla, largura], ["t", texto, largura], ...]
func _bits(s: String, sz: float) -> Array:
	var bits: Array = []
	var parts := s.split("{")
	for i in parts.size():
		var q: String = parts[i]
		if i > 0:
			var e := q.find("}")
			var b := q.substr(0, e)
			bits.append(["k", b, key_w(b, sz * 1.15) + 14.0])
			q = q.substr(e + 1)
		if q != "":
			bits.append(["t", q, text_w(q, sz, "texto_forte")])
	return bits


func hint_w(s: String, sz := 30.0) -> float:
	var w := 0.0
	for b: Array in _bits(s, sz):
		w += float(b[2])
	return w


## A mesma linha sem placa, começando em p.
func hint_at(p: Vector2, s: String, sz := 30.0, c := WHITE) -> void:
	for b: Array in _bits(s, sz):
		if b[0] == "k":
			key(p + Vector2(7, 0), b[1], sz * 1.15, Ctl.held(b[1]))
		else:
			text(p, b[1], sz, c, "texto_forte", -1)
		p.x += float(b[2])


## Barra com faixa boa: v 0..1, good [ini, fim], best [ini, fim].
func bar(r: Rect2, v: float, c := TEAL, good := Vector2(-1, -1), best := Vector2(-1, -1), label := "") -> void:
	rect(r.grow(5), Color(NAVY, 0.88), 5)
	draw_rect(r, Color(1, 1, 1, 0.13))
	var horiz := r.size.x > r.size.y
	var seg := func(a: float, b: float, col: Color) -> void:
		a = clampf(a, 0, 1)
		b = clampf(b, 0, 1)
		if b <= a:
			return
		if horiz:
			draw_rect(Rect2(r.position.x + r.size.x * a, r.position.y, r.size.x * (b - a), r.size.y), col)
		else:
			draw_rect(Rect2(r.position.x, r.end.y - r.size.y * b, r.size.x, r.size.y * (b - a)), col)
	if good.x >= 0.0:
		seg.call(good.x, good.y, Color(GOLD, 0.55))
	if best.x >= 0.0:
		seg.call(best.x, best.y, Color(TEAL, 0.95))
	if good.x < 0.0:
		seg.call(0.0, v, c)
	else:
		var u := clampf(v, 0, 1)
		if horiz:
			draw_rect(Rect2(r.position.x + r.size.x * u - 3, r.position.y - 6, 6, r.size.y + 12), WHITE)
		else:
			draw_rect(Rect2(r.position.x - 6, r.end.y - r.size.y * u - 3, r.size.x + 12, 6), WHITE)
	if label != "":
		if horiz:
			text(Vector2(r.position.x, r.position.y - 20), label, 21, WHITE, "texto_forte", -1, 5)
		else:
			text(Vector2(r.position.x + r.size.x * 0.5, r.end.y + 22), label, 20, WHITE, "texto_forte", 0, 5)


## Ponteiro em arco (força, equilíbrio). v 0..1; faixa boa entre good.x e good.y.
func dial(c: Vector2, rad: float, v: float, good := Vector2(0.4, 0.6), label := "") -> void:
	var a0 := PI * 1.15
	var a1 := PI * 1.85
	draw_arc(c, rad, a0, a1, 40, Color(NAVY, 0.85), 26, true)
	draw_arc(c, rad, a0, a1, 40, Color(1, 1, 1, 0.18), 16, true)
	draw_arc(c, rad, lerpf(a0, a1, good.x), lerpf(a0, a1, good.y), 24, TEAL, 16, true)
	var a := lerpf(a0, a1, clampf(v, 0, 1))
	var d := Vector2(cos(a), sin(a))
	draw_line(c + d * (rad - 26), c + d * (rad + 22), WHITE, 6, true)
	if label != "":
		text(c + Vector2(0, -rad * 0.55), label, 22, WHITE, "texto_forte", 0, 5)


## Cartão do atleta embaixo à esquerda.
func name_card(p: Dictionary, right := "", sub := "", x := 48.0, y := -1.0) -> void:
	if y < 0.0:
		y = H - 118.0
	var mine: bool = p["eu"]
	var w := maxf(310.0, text_w(str(p["sobrenome"]).to_upper(), 38, "destaque") + 130.0)
	if sub != "":
		w = maxf(w, text_w(sub, 19, "texto_forte") + 120.0)
	var rw := 0.0 if right == "" else text_w(right, 40, "numero") + 44.0
	slab(Rect2(x, y, w + rw, 70), Color(NAVY, 0.92), 16)
	flag(p["pais"], Rect2(x + 16, y + 15, 54, 40))
	text(Vector2(x + 86, y + 26), str(p["sobrenome"]).to_upper(), 38, WHITE, "destaque", -1)
	text(Vector2(x + 86, y + 53), sub if sub != "" else "%s · %s" % [p["nome"], p["pais"]], 19, DIM, "texto_forte", -1)
	if right != "":
		var k := changed("card", right, 0.5)
		_box(Rect2(x + w, y, rw, 70), CHALK.lerp(GOLD, k), 0, 24, 0, 0)
		text(Vector2(x + w + rw * 0.5, y + 35), right, 40, NAVY, "numero")
	if mine:
		draw_rect(Rect2(x, y + 70, w + rw, 4), Color(GOLD, al))


## Ficha na apresentação. Mede a história e a fala antes de desenhar para
## reservar espaço para o seletor de adversários e a faixa de comandos.
static func _profile_height(rows: Array, speech: String, width: float, font_size: int) -> Vector2:
	var body := 189.0
	var gap := 29.0 if rows.size() == 3 else 36.0
	for row: Array in rows:
		body += gap + (F["texto"] as Font).get_multiline_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, width - 44.0, font_size).y
	var voice := 24.0 + (F["destaque"] as Font).get_multiline_string_size(speech, HORIZONTAL_ALIGNMENT_LEFT, width - 40.0, font_size + 4).y
	return Vector2(body, voice)


func profile(p: Dictionary, x: float, y: float, w := 470.0, tag := "", ev: Dictionary = {}) -> float:
	var pr := Person.profile(p, ev)
	var technique := "Técnica"
	if not p.get("eu",false) and ev.has("id") and TelasProvas.PLANS.has(ev.get("script","")):
		var plan := Person.preference(p,ev)
		technique += "  ·  " + str(TelasProvas.choice(ev,plan)[0])
	var rows := [
		["História", pr["bio"]],
		["Motivação", pr["motivacao"]],
		[technique, pr["tecnica"]],
		["Jeito de competir  ·  %s" % pr["jeito"], "%s %s" % [pr["ritual"], pr["comemora"]]],
	]
	# Com a interface a 130%, a linha de personalidade acompanha a
	# história. Mantém biografia, motivação, técnica e a fala por inteiro.
	if H >= 848.0:
		rows.append(["Fora da prova", pr["curiosidade"]])
	var compact := H < 756.0
	if compact:
		rows.resize(3)
		rows[0] = ["História  ·  %s" % pr["jeito"], pr["bio"]]
	var speech := "“%s”" % pr["fala"]
	var sz := 19
	var heights := _profile_height(rows, speech, w, sz)
	while sz > 15 and y + heights.x + heights.y > H - 144.0:
		sz -= 1
		heights = _profile_height(rows, speech, w, sz)
	var mine: bool = p.get("eu", false)
	_box(Rect2(x, y, w, 90), CHALK if mine else _plate_col(Color(NAVY2, 0.96)), 0, 36, 0, 0)
	flag(p["pais"], Rect2(x + 21, y + 22, 62, 46))
	text(Vector2(x + 100, y + 34), str(p["sobrenome"]).to_upper(), 39, NAVY if mine else WHITE, "destaque", -1, 0, w - 218)
	text(Vector2(x + 100, y + 66), "%s · %s%s" % [p["nome"], pr["pais"], tag], 18, Color(NAVY, 0.75) if mine else DIM, "texto_forte", -1, 0, w - 214)
	level(Vector2(x + w - 108, y + 48), int(pr["estrelas"]), NAVY if mine else GOLD)
	rect(Rect2(x, y + 90, w, heights.x - 90), Color(NAVY, 0.93), 0)
	var games := Historico.manchete(p, ev)
	if games == "":
		games = "Estreia nos Jogos" if int(pr["jogos"]) == 1 else "%dª participação nos Jogos" % pr["jogos"]
	text(Vector2(x + 22, y + 111), "%s  ·  %d anos  ·  %s" % [pr["cidade"], pr["idade"], pr["nascimento"]], 18, WHITE, "texto_forte", -1, 0, w - 44)
	# Nas provas por categoria, exibe o limite oficial no lugar da estimativa.
	var weight := str(ev["prova"]) if str(ev.get("prova", "")).begins_with("Até ") else "%d kg" % pr["peso"]
	var measures := ("%.2f m  ·  %s  ·  %s" % [pr["altura"], weight, pr["mao"]]).replace(".", ",")
	text(Vector2(x + 22, y + 137), "%s  ·  %s" % [measures, games], 17, DIM, "texto", -1, 0, w - 44)
	rect(Rect2(x + 22, y + 159, w - 44, 1), Color(DIM, 0.32), 0)
	var yy := y + 171.0
	for row: Array in rows:
		text(Vector2(x + 22, yy + 10), row[0], sz, GOLD, "texto_forte", -1, 0, w - 44)
		yy += (29.0 if compact else 36.0) + para(Vector2(x + 22, yy + 24), row[1], sz, w - 44, WHITE)
	var box := Rect2(x, y + heights.x, w, heights.y)
	rect(box, Color(NAVY2, 0.96), 0)
	rect(Rect2(box.position, Vector2(4, heights.y)), TEAL, 0)
	para(box.position + Vector2(20, 12), speech, sz + 4, w - 40, WHITE, "destaque")
	return heights.x + heights.y


## A carreira do atleta nesta prova: medalhas, marca, ranking, quem treina e o que aconteceu em cada ano.
func career(p: Dictionary, x: float, y: float, w := 470.0, ev: Dictionary = {}) -> float:
	var f := Historico.de(p, ev)
	if f.is_empty():
		return 0.0
	var mine: bool = p.get("eu", false)
	var fim := H - 144.0
	_box(Rect2(x, y, w, 74), CHALK if mine else _plate_col(Color(NAVY2, 0.96)), 0, 36, 0, 0)
	flag(p["pais"], Rect2(x + 21, y + 17, 55, 40))
	text(Vector2(x + 92, y + 27), str(p["sobrenome"]).to_upper(), 33, NAVY if mine else WHITE, "destaque", -1, 0, w - 116)
	text(Vector2(x + 92, y + 55), Historico.manchete(p, ev), 17, Color(NAVY, 0.75) if mine else DIM, "texto_forte", -1, 0, w - 116)
	# a linha do tempo mostra os anos mais importantes que cabem, em ordem; o cartão termina onde ela termina
	var rh := 27.0
	var topo := y + 74.0 + 166.0 + (27.0 if str(f["marca"]) != "" else 0.0)
	var linhas := Historico.resumo(f["linha"], maxi(3, int((fim - topo - 8.0) / rh)))
	fim = minf(fim, topo + linhas.size() * rh + 10.0)
	rect(Rect2(x, y + 74, w, fim - y - 74), Color(NAVY, 0.94), 0)
	# medalhas em Jogos e em Mundiais
	var yy := y + 96.0
	for linha: Array in [["Jogos", ""], ["Mundiais", "m_"]]:
		text(Vector2(x + 22, yy + 8), linha[0], 19, GOLD if linha[1] == "" else WHITE, "texto_forte", -1)
		for k in 3:
			var n: int = f[str(linha[1]) + str(Historico.METAL[k])]
			var a0 := al
			al = a0 * (1.0 if n > 0 else 0.32)
			medal(Vector2(x + 150 + k * 78, yy + 8), k, 13)
			text(Vector2(x + 172 + k * 78, yy + 9), str(n), 24, WHITE, "numero", -1)
			al = a0
		if linha[1] == "":
			text(Vector2(x + w - 22, yy + 8), "%dº do mundo" % f["ranking"] if int(f["ranking"]) <= 60 else "Fora do top 60", 17, DIM, "texto_forte", 1)
		elif int(f["nacionais"]) > 0:
			text(Vector2(x + w - 22, yy + 8), "%d× no país" % f["nacionais"], 17, DIM, "texto_forte", 1)
		yy += 34.0
	yy += 4.0
	if str(f["marca"]) != "":
		text(Vector2(x + 22, yy + 8), "Melhor marca", 17, DIM, "texto_forte", -1)
		text(Vector2(x + 150, yy + 8), "%s  ·  %d%s" % [f["marca"], f["marca_ano"], "  ·  recorde nacional" if f.get("nacional", false) else ""], 19, WHITE, "texto_forte", -1, 0, w - 172)
		yy += 27.0
	text(Vector2(x + 22, yy + 8), "Clube", 17, DIM, "texto_forte", -1)
	text(Vector2(x + 150, yy + 8), f["clube"], 18, WHITE, "texto", -1, 0, w - 172)
	yy += 26.0
	text(Vector2(x + 22, yy + 8), "Treinadora" if f["tecnico_f"] else "Treinador", 17, DIM, "texto_forte", -1)
	text(Vector2(x + 150, yy + 8), f["tecnico"], 18, WHITE, "texto", -1, 0, w - 172)
	yy += 32.0
	rect(Rect2(x + 22, yy, w - 44, 1), Color(DIM, 0.32), 0)
	yy += 12.0
	var ano := 0
	rect(Rect2(x + 86, yy + 8, 2, rh * (linhas.size() - 1)), Color(DIM, 0.35), 0)
	for l: Array in linhas:
		if int(l[0]) != ano:
			ano = int(l[0])
			text(Vector2(x + 22, yy + 8), str(ano), 19, WHITE if int(l[3]) == 2 else DIM, "numero", -1)
		if int(l[2]) > 0:
			medal(Vector2(x + 87, yy + 8), int(l[2]) - 1, 10)
		else:
			draw_circle(Vector2(x + 87, yy + 8), 5.0, Color(GOLD if int(l[3]) == 2 else DIM, al))
		text(Vector2(x + 108, yy + 8), l[1], 18, WHITE if int(l[3]) > 0 or int(l[2]) > 0 else CHALK.darkened(0.12), "texto_forte" if int(l[3]) == 2 else "texto", -1, 0, w - 130)
		yy += rh
	return fim - y


## Nível de 1 a 5 em degraus que sobem.
func level(p: Vector2, n: int, c := GOLD) -> void:
	for i in 5:
		var hh := 10.0 + i * 6.0
		draw_rect(Rect2(p.x + i * 17, p.y - hh, 12, hh), Color(c, (1.0 if i < n else 0.2) * al))


func _para_h(s: String, sz: float, w: float) -> float:
	return (F["texto"] as Font).get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, int(sz)).y


## Classificação na lateral. rows: [{pos, p, txt}] já em ordem. As linhas deslizam quando alguém passa.
func board(title: String, rows: Array, x := 48.0, y := 48.0, maxn := 8, w := 390.0) -> void:
	if board_mode == 2 and sport is Sport:
		return
	_box(Rect2(x, y, w, 46), _plate_col(Color(NAVY2, 0.96)), 0, 21, 0, 0)
	text(Vector2(x + 18, y + 24), title, 25, WHITE, "destaque", -1, 0, w - 50)
	var yy := y + 48.0
	var shown := 0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var p: Dictionary = r["p"]
		var mine := bool(p.get("eu", false))
		if i >= maxn or (board_mode == 1 and sport is Sport and i > 2 and not mine):
			continue
		var id := "b%s%s%s" % [title, p["pais"], p.get("semente", p["sobrenome"])]
		var yr := glide(id, yy + shown * 40.0, 9.0)
		shown += 1
		var fg := NAVY if mine else WHITE
		draw_rect(Rect2(x, yr, w, 38), Color(CHALK, al) if mine else _plate_col(Color(NAVY, 0.86 * al)))
		if i == 0:
			draw_rect(Rect2(x, yr, 4, 38), Color(GOLD, al))
		var v := str(r.get("txt", ""))
		text(Vector2(x + 26, yr + 20), str(r.get("pos", i + 1)), 25, fg, "numero")
		flag(p["pais"], Rect2(x + 48, yr + 8, 30, 22))
		text(Vector2(x + 90, yr + 20), str(p["sobrenome"]) if not p.has("time") else str(p["time"]), 22, fg, "texto_forte", -1, 0, w - 90 - 24 - text_w(v, 25, "numero") - 12)
		text(Vector2(x + w - 16, yr + 20), v, 25, fg, "numero", 1)


## Placar de confronto no alto: a e b são pessoas ou times com "pais" e "nome curto".
func score(a: Dictionary, b: Dictionary, sa: String, sb: String, mid := "", sub := "", extra: Array = [], compact := false) -> void:
	var y := 34.0
	var cx := W * 0.5
	var mw := maxf(110.0, text_w(mid, 32, "numero") + 44.0)
	var nw := 148.0 if compact else 250.0
	var sw := maxf(76.0, maxf(text_w(sa, 40, "numero"), text_w(sb, 40, "numero")) + 28.0)
	var full := mw + (nw + sw) * 2.0
	if compact:
		cx = full * 0.5 + 42.0
	_box(Rect2(cx - full * 0.5, y, full, 58), _plate_col(Color(NAVY, 0.94)), 0, 28 if extra.is_empty() else 0, 0, 0)
	draw_rect(Rect2(cx - mw * 0.5, y, mw, 58), Color(NAVY2, al))
	text(Vector2(cx, y + 30), mid, 32, WHITE, "numero")
	for s: float in [-1.0, 1.0]:
		var p := a if s < 0 else b
		var v := sa if s < 0 else sb
		var x0 := cx + s * (mw * 0.5) + (-sw if s < 0 else 0.0)
		# o ponto novo acende o quadro em ouro
		draw_rect(Rect2(x0, y, sw, 58), Color(CHALK.lerp(GOLD, changed("sc%d" % int(s), v, 1.1)), al))
		text(Vector2(x0 + sw * 0.5, y + 30), v, 40, NAVY, "numero", 0, 0, sw - 8)
		var x1 := x0 - nw if s < 0 else x0 + sw
		flag(p["pais"], Rect2(x1 + (nw - 60 if s < 0 else 14), y + 12, 46, 34))
		var nm := str(p["pais"]) if compact else str(p.get("time", p.get("sobrenome", "")))
		text(Vector2(x1 + (nw - 74 if s < 0 else 74), y + 30), nm, 27, WHITE, "titulo", 1 if s < 0 else -1, 0, nw - (80 if compact else 104))
		if p.get("eu", false):
			draw_rect(Rect2(x1, y + 58, nw, 4), Color(GOLD, al))
		for i in extra.size():
			var ev: String = extra[i][0 if s < 0 else 1]
			var ex := x1 - 44 * (extra.size() - i) if s < 0 else x1 + nw + 2 + 44 * i
			_box(Rect2(ex, y, 42, 58), _plate_col(Color(NAVY2, 0.94)), 0, 20 if s > 0 and i == extra.size() - 1 else 0, 0, 0)
			text(Vector2(ex + 21, y + 30), ev, 26, WHITE, "numero")
	if sub != "":
		var w := text_w(sub, 20, "texto_forte") + 36
		draw_rect(Rect2(cx - w * 0.5, y + 58, w, 32), _plate_col(Color(NAVY, 0.88 * al)))
		text(Vector2(cx, y + 74), sub, 20, WHITE, "texto_forte")


## Quadro de tempo ou valor no canto superior direito.
func clock(v: String, sub := "", x := -1.0, y := 48.0) -> void:
	if x < 0.0:
		x = W - 48.0
	var w := maxf(text_w(v, 54, "numero"), text_w(sub, 20, "texto_forte")) + 52.0
	var hh := 72.0 + (32.0 if sub != "" else 0.0)
	_box(Rect2(x - w, y, w, hh), _plate_col(Color(NAVY, 0.92)), 0, 32, 0, 0)
	text(Vector2(x - w * 0.5, y + 38), v, 54, WHITE, "numero")
	if sub != "":
		text(Vector2(x - w * 0.5, y + 84), sub, 20, DIM.lightened(0.25), "texto_forte")


func medal(c: Vector2, i: int, r := 16.0) -> void:
	var k: Color = [GOLD, SILVER, BRONZE][i]
	draw_circle(c, r, Color(k, al), true, -1, true)
	draw_arc(c, r * 0.80, 0, TAU, 32, Color(k.darkened(0.45), al), maxf(1.2, r * 0.09), true)
	text(c + Vector2(0, r * 0.05), str(i + 1), r * 1.15, k.darkened(0.75), "numero")


## Anel que fecha: u vai de 0 (longe) a 1 (hora certa) e passa. ok acende quando está na hora.
func ring(u: float, ok: bool, b := "a", label := "", c := Vector2(-1, -1)) -> void:
	if u < 0.0 or u > 1.35:
		return
	if c.x < 0.0:
		c = Vector2(W * 0.5, H - 250)
	draw_circle(c, 42, TEAL if ok else Color(NAVY, 0.80), true, -1, true)
	draw_arc(c, 42, 0, TAU, 48, WHITE, 4, true)
	draw_arc(c, 42 + 95 * maxf(0, 1 - u), 0, TAU, 56, TEAL if ok else GOLD, 7, true)
	in_circle(c, b, 25, NAVY if ok else WHITE, 70)
	if label != "":
		text(c + Vector2(0, -70), label, 28, WHITE, "destaque", 0, 6)
