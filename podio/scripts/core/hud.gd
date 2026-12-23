class_name Hud
extends Control
## Grafismo de transmissão. Tudo desenhado por código, com as mesmas peças em todos os esportes.
## Cada esporte desenha o seu em Sport._hud(h), chamado a cada quadro.

const NAVY := Color("#0B1437")
const NAVY2 := Color("#15225a")
const CORAL := Color("#FF5A4E")
const GOLD := Color("#FFC83D")
const TEAL := Color("#17C3B2")
const VIOLET := Color("#6C3BD1")
const SILVER := Color("#C9D3E0")
const BRONZE := Color("#D08A4E")
const WHITE := Color("#FFFFFF")
const DIM := Color("#A9B5D6")

static var F := {}
static var contrast := false       # alto contraste
static var voice := false          # lê menus e avisos em voz alta
static var _voice_id := ""
var captions: Array = []           # legendas dos sons: [texto, tempo]

var W := 1600.0
var H := 900.0
var sport: Node                    # quem desenha (tem _hud)
var time := 0.0
var _msgs: Array = []              # avisos no centro: {t, len, text, sub, color}
var _pops: Array = []              # textos que sobem: {t, text, color, pos}
var _flags := {}
var clickables: Array = []         # [Rect2, id] do quadro atual (menus com mouse)


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("legendas")
	if F.is_empty():
		for n: String in ["titulo", "destaque", "numero", "texto", "texto_forte"]:
			F[n] = load("res://assets/fonts/%s.ttf" % n)


func _process(dt: float) -> void:
	time += dt
	for m: Dictionary in _msgs:
		m["t"] += dt
	_msgs = _msgs.filter(func(m: Dictionary) -> bool: return m["t"] < m["len"])
	for m: Dictionary in _pops:
		m["t"] += dt
	for c: Array in captions:
		c[1] += dt
	captions = captions.filter(func(c: Array) -> bool: return c[1] < 2.2)
	_pops = _pops.filter(func(m: Dictionary) -> bool: return m["t"] < 1.1)
	queue_redraw()


func _draw() -> void:
	W = size.x
	H = size.y
	clickables.clear()
	if sport != null and is_instance_valid(sport):
		sport._hud(self)
	for m: Dictionary in _pops:
		var u := float(m["t"]) / 1.1
		var c: Color = m["color"]
		c.a = 1.0 - smoothstep(0.6, 1.0, u)
		var s := 34.0 * (1.0 + 0.35 * maxf(0.0, 1.0 - u * 7.0)) * float(m["k"])
		text((m["pos"] as Vector2) + Vector2(0, -60 * u), m["text"], s, c, "destaque", 0, 6)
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
		pos = Vector2(W * 0.5, H * 0.62)
	_pops.append({"t": 0.0, "text": t, "color": color, "pos": pos, "k": k})


func clear_msgs() -> void:
	_msgs.clear()
	_pops.clear()


func _draw_msg(m: Dictionary) -> void:
	var t: float = m["t"]
	var e := ease_out(clampf(t / 0.22, 0, 1)) * (1.0 - smoothstep(float(m["len"]) - 0.25, float(m["len"]), t))
	var c: Color = m["color"]
	var tw := text_w(m["text"], 84, "destaque")
	var w := maxf(tw, text_w(m["sub"], 28, "texto_forte")) + 130.0
	var hh := 112.0 if m["sub"] == "" else 146.0
	var r := Rect2(W * 0.5 - w * 0.5 * e, H * 0.27, w * e, hh)
	slab(r, Color(NAVY, 0.9 * e), 26)
	slab(Rect2(r.position.x - 10 * e, r.position.y, 12, hh), Color(CORAL, e), 26)
	if e > 0.5:
		c.a = (e - 0.5) * 2.0
		text(Vector2(W * 0.5, r.position.y + 58), m["text"], 84, c, "destaque")
		if m["sub"] != "":
			text(Vector2(W * 0.5, r.position.y + 118), m["sub"], 28, Color(DIM, c.a), "texto_forte")


static func ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


# ------------------------------------------------------------------ peças

## Placa inclinada (a marca visual do jogo).
func slab(r: Rect2, c: Color, skew := 14.0) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0:
		return
	if contrast and c.a > 0.5:
		c = Color(c.darkened(0.25) if c.get_luminance() < 0.5 else c, 1.0)
	var s := minf(skew, r.size.x * 0.4) * r.size.y / 60.0 if r.size.y < 60.0 else minf(skew, r.size.x * 0.4)
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(s, 0), r.position + Vector2(r.size.x + s * 0.0, 0), r.end - Vector2(s, 0), r.position + Vector2(0, r.size.y)]), c)


func rect(r: Rect2, c: Color, radius := 8.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, r)


func frame(r: Rect2, c: Color, w := 2.0, radius := 8.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = c
	sb.set_border_width_all(int(w))
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, r)


func text_w(s: String, sz: float, font := "texto") -> float:
	return (F[font] as Font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x


## Texto centrado na vertical em p. align: -1 esquerda, 0 centro, 1 direita. maxw encolhe a letra.
func text(p: Vector2, s: String, sz: float, c := WHITE, font := "texto", align := 0, outline := 0, maxw := 0.0) -> float:
	if s == "":
		return 0.0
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
		draw_string_outline(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), outline, Color(NAVY if not contrast else Color.BLACK, c.a * (0.85 if not contrast else 1.0)))
	draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), c)
	return w


## Texto com quebra de linha. Devolve a altura usada.
func para(p: Vector2, s: String, sz: float, w: float, c := WHITE, font := "texto") -> float:
	var f: Font = F[font]
	draw_multiline_string(f, p + Vector2(0, f.get_ascent(int(sz))), s, HORIZONTAL_ALIGNMENT_LEFT, w, int(sz), -1, c)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, int(sz)).y


func flag(cod: String, r: Rect2) -> void:
	if not _flags.has(cod):
		_flags[cod] = Stage.flag_tex(cod)
	draw_texture_rect(_flags[cod], r, false)
	draw_rect(r, Color(0, 0, 0, 0.25), false, 1.0)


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
			draw_circle(c + Vector2(0, 3), sz * 0.5, Color(0, 0, 0, 0.45), true, -1, true)
			draw_circle(c, sz * 0.5, GOLD if on else Color("#1a1f33"), true, -1, true)
			draw_arc(c, sz * 0.5 - 1.5, 0, TAU, 32, Color(1, 1, 1, 0.35), 2.0, true)
			face(c, g, sz, NAVY if on else g["c"])
		"alavanca":
			draw_circle(c, sz * 0.5, Color("#1a1f33"), true, -1, true)
			draw_arc(c, sz * 0.5 - 1.5, 0, TAU, 32, Color(1, 1, 1, 0.55), 2.0, true)
			var o := Vector2(Ctl.dir.x, -Ctl.dir.y) * sz * 0.16 if g["t"] == "L" else Vector2.ZERO
			draw_circle(c + o, sz * 0.31, GOLD if on else Color("#f4f6ff"), true, -1, true)
			text(c + o, g["t"], sz * 0.42, NAVY, "texto_forte")
		_:
			rect(Rect2(p.x, p.y - sz * 0.5 + 4, w, sz), Color(0, 0, 0, 0.45), sz * 0.24)
			rect(Rect2(p.x, p.y - sz * 0.5 + press, w, sz), GOLD if on else Color("#f4f6ff"), sz * (0.24 if g["k"] != "ombro" else 0.42))
			if g["k"] == "seta":
				arrow(c, g["t"], sz * 0.27, NAVY)
			else:
				text(c, g["t"], sz * 0.56, NAVY, "texto_forte")
	return w


func arrow(c: Vector2, t: String, r: float, col: Color) -> void:
	var d := Vector2.from_angle({"◀": PI, "▶": 0.0, "▲": -PI / 2, "▼": PI / 2}[t])
	var s := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([c + d * r, c - d * r * 0.7 + s * r * 0.95, c - d * r * 0.7 - s * r * 0.95]), col)


## Letra ou símbolo do botão redondo (cruz, bola, quadrado e triângulo no PlayStation).
func face(c: Vector2, g: Dictionary, sz: float, col: Color) -> void:
	var r := sz * 0.21
	var w := maxf(2.0, sz * 0.085)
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
		_:
			text(c, g["t"], sz * 0.60, col, "texto_forte")


## Comando no centro de um círculo já desenhado (anéis e trilha de ritmo).
func in_circle(c: Vector2, b: String, sz: float, col: Color, maxw := 60.0) -> void:
	var g := Ctl.glyph(b)
	match str(g["k"]):
		"seta": arrow(c, g["t"], sz * 0.55, col)
		"face": face(c, g, sz * 1.9, col)
		_: text(c, g["t"], sz, col, "texto_forte", 0, 0, maxw)


## Linha de comandos: "Segure {a} para correr". Teclas entre chaves.
func hint(s: String, y := -1.0, sz := 30.0) -> void:
	if y < 0.0:
		y = H - 52.0
	var parts := s.split("{")
	var bits: Array = []
	var w := 0.0
	for i in parts.size():
		var q: String = parts[i]
		if i > 0:
			var e := q.find("}")
			var b := q.substr(0, e)
			var kw := key_w(b, sz * 1.15)
			bits.append(["k", b, kw])
			w += kw + 14.0
			q = q.substr(e + 1)
		if q != "":
			var tw := text_w(q, sz, "texto_forte")
			bits.append(["t", q, tw])
			w += tw
	var x := W * 0.5 - w * 0.5
	slab(Rect2(x - 40, y - sz * 0.95, w + 80, sz * 1.9), Color(NAVY, 0.78), 16)
	for b: Array in bits:
		if b[0] == "k":
			key(Vector2(x + 7, y), b[1], sz * 1.15, Ctl.held(b[1]))
			x += b[2] + 14.0
		else:
			text(Vector2(x, y), b[1], sz, WHITE, "texto_forte", -1)
			x += b[2]


## Barra com faixa boa: v 0..1, good [ini, fim], best [ini, fim].
func bar(r: Rect2, v: float, c := TEAL, good := Vector2(-1, -1), best := Vector2(-1, -1), label := "") -> void:
	rect(r.grow(5), Color(NAVY, 0.85), 8)
	rect(r, Color(1, 1, 1, 0.13), 5)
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
	var w := maxf(330.0, text_w(p["sobrenome"].to_upper(), 40, "destaque") + 150.0)
	if sub != "":
		w = maxf(w, text_w(sub, 20, "texto_forte") + 130.0)
	slab(Rect2(x, y, w, 68), Color(NAVY, 0.92), 14)
	slab(Rect2(x - 8, y, 12, 68), CORAL, 14)
	flag(p["pais"], Rect2(x + 26, y + 16, 48, 36))
	text(Vector2(x + 90, y + 26), str(p["sobrenome"]).to_upper(), 38, GOLD if p["eu"] else WHITE, "destaque", -1)
	text(Vector2(x + 90, y + 53), sub if sub != "" else "%s · %s" % [p["nome"], p["pais"]], 20, DIM, "texto_forte", -1)
	if right != "":
		var rw := text_w(right, 40, "numero") + 50.0
		slab(Rect2(x + w - 6, y, rw, 68), CORAL, 14)
		text(Vector2(x + w + rw * 0.5 - 6, y + 34), right, 40, WHITE, "numero")


## Ficha do atleta (Person.profile): nome, bandeira, nível em estrelas e as linhas do perfil. Devolve a altura usada.
func profile(p: Dictionary, x: float, y: float, w := 470.0, tag := "") -> float:
	var pr := Person.profile(p)
	var rows: Array = pr["linhas"]
	# mede primeiro, para o fundo ter a altura certa
	var hh := 112.0
	var lens: Array = []
	for r: Array in rows:
		var lh := maxf(26.0, _para_h(str(r[1]), 19, w - 196))
		lens.append(lh)
		hh += lh + 8.0
	slab(Rect2(x, y, w, 84), Color(NAVY2, 0.96), 16)
	slab(Rect2(x - 8, y, 12, 84), CORAL, 16)
	flag(p["pais"], Rect2(x + 26, y + 20, 58, 44))
	text(Vector2(x + 100, y + 30), str(p["sobrenome"]).to_upper(), 34, GOLD if p.get("eu", false) else WHITE, "destaque", -1, 0, w - 220)
	text(Vector2(x + 100, y + 60), "%s · %s%s" % [p["nome"], pr["pais"], tag], 19, DIM, "texto_forte", -1, 0, w - 220)
	for i in 5:
		var c := Vector2(x + w - 112 + i * 20, y + 30)
		draw_circle(c, 7.0, GOLD if i < int(pr["estrelas"]) else Color(1, 1, 1, 0.16))
	text(Vector2(x + w - 72, y + 60), "nível", 16, DIM, "texto_forte")
	rect(Rect2(x, y + 88, w - 22, hh - 92), Color(NAVY, 0.9), 0)
	var yy := y + 104.0
	for i in rows.size():
		text(Vector2(x + 24, yy + 12), str(rows[i][0]).to_upper(), 15, TEAL, "texto_forte", -1)
		para(Vector2(x + 168, yy), str(rows[i][1]), 19, w - 196, WHITE)
		yy += float(lens[i]) + 8.0
	return hh


func _para_h(s: String, sz: float, w: float) -> float:
	return (F["texto"] as Font).get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, int(sz)).y


## Classificação na lateral. rows: [{pos, p, txt}] já em ordem.
func board(title: String, rows: Array, x := 48.0, y := 48.0, maxn := 8, w := 390.0) -> void:
	slab(Rect2(x, y, w, 46), CORAL, 12)
	text(Vector2(x + 24, y + 23), title.to_upper(), 27, WHITE, "destaque", -1, 0, w - 50)
	var yy := y + 50.0
	for i in mini(maxn, rows.size()):
		var r: Dictionary = rows[i]
		var p: Dictionary = r["p"]
		var mine := bool(p.get("eu", false))
		var bg := Color(NAVY2 if mine else NAVY, 0.92 if mine else 0.82)
		slab(Rect2(x, yy, w, 38), bg, 12)
		if mine:
			slab(Rect2(x - 6, yy, 10, 38), GOLD, 12)
		text(Vector2(x + 28, yy + 19), str(r.get("pos", i + 1)), 25, GOLD if i == 0 else WHITE, "numero")
		flag(p["pais"], Rect2(x + 48, yy + 8, 30, 22))
		text(Vector2(x + 88, yy + 19), str(p["sobrenome"]) if not p.has("time") else str(p["time"]), 24, GOLD if mine else WHITE, "texto_forte", -1, 0, w - 88 - 24 - text_w(str(r.get("txt", "")), 25, "numero") - 12)
		text(Vector2(x + w - 20, yy + 19), str(r.get("txt", "")), 25, WHITE, "numero", 1)
		yy += 41.0


## Placar de confronto no alto: a e b são pessoas ou times com "pais" e "nome curto".
func score(a: Dictionary, b: Dictionary, sa: String, sb: String, mid := "", sub := "", extra: Array = []) -> void:
	var y := 34.0
	var cx := W * 0.5
	var mw := maxf(110.0, text_w(mid, 32, "numero") + 44.0)
	var nw := 250.0
	var sw := 76.0
	slab(Rect2(cx - mw * 0.5, y, mw, 56), Color(CORAL, 0.97), 0)
	text(Vector2(cx, y + 28), mid, 32, WHITE, "numero")
	for s: float in [-1.0, 1.0]:
		var p := a if s < 0 else b
		var x0 := cx + s * (mw * 0.5) + (-sw if s < 0 else 0.0)
		rect(Rect2(x0, y, sw, 56), WHITE, 0)
		text(Vector2(x0 + sw * 0.5, y + 28), sa if s < 0 else sb, 42, NAVY, "numero", 0, 0, sw - 8)
		var x1 := x0 - nw if s < 0 else x0 + sw
		rect(Rect2(x1, y, nw, 56), Color(NAVY, 0.92), 0)
		flag(p["pais"], Rect2(x1 + (nw - 62 if s < 0 else 14), y + 12, 44, 32))
		var nm := str(p.get("time", p.get("sobrenome", "")))
		text(Vector2(x1 + (nw - 76 if s < 0 else 72), y + 28), nm, 27, GOLD if p.get("eu", false) else WHITE, "texto_forte", 1 if s < 0 else -1, 0, nw - 90)
		for i in extra.size():
			var ev: String = extra[i][0 if s < 0 else 1]
			var ex := x1 - 46 * (extra.size() - i) if s < 0 else x1 + nw + 46 * i
			rect(Rect2(ex, y + 8, 42, 40), Color(NAVY2, 0.9), 4)
			text(Vector2(ex + 21, y + 28), ev, 26, WHITE, "numero")
	if sub != "":
		var w := text_w(sub, 21, "texto_forte") + 40
		rect(Rect2(cx - w * 0.5, y + 56, w, 30), Color(NAVY, 0.88), 0)
		text(Vector2(cx, y + 71), sub, 21, WHITE, "texto_forte")


## Quadro de tempo ou valor no canto superior direito.
func clock(v: String, sub := "", x := -1.0, y := 48.0) -> void:
	if x < 0.0:
		x = W - 48.0
	var w := maxf(text_w(v, 54, "numero"), text_w(sub, 21, "texto_forte")) + 54.0
	slab(Rect2(x - w, y, w, 68), Color(NAVY, 0.9), 14)
	text(Vector2(x - w * 0.5, y + 34), v, 54, WHITE, "numero")
	if sub != "":
		slab(Rect2(x - w, y + 70, w, 32), Color(CORAL, 0.95), 10)
		text(Vector2(x - w * 0.5, y + 86), sub, 21, WHITE, "texto_forte")


func medal(c: Vector2, i: int, r := 16.0) -> void:
	var k: Color = [GOLD, SILVER, BRONZE][i]
	draw_circle(c, r, k.darkened(0.28), true, -1, true)
	draw_circle(c, r * 0.8, k, true, -1, true)
	text(c, str(i + 1), r * 1.2, k.darkened(0.6), "numero")


## Anel que fecha: u vai de 0 (longe) a 1 (hora certa) e passa. ok acende quando está na hora.
func ring(u: float, ok: bool, b := "a", label := "", c := Vector2(-1, -1)) -> void:
	if u < 0.0 or u > 1.35:
		return
	if c.x < 0.0:
		c = Vector2(W * 0.5, H - 250)
	draw_circle(c, 40, Color(NAVY, 0.55), true, -1, true)
	draw_arc(c, 40, 0, TAU, 40, WHITE, 4, true)
	draw_arc(c, 40 + 95 * maxf(0, 1 - u), 0, TAU, 48, TEAL if ok else GOLD, 8, true)
	in_circle(c, b, 25, TEAL if ok else WHITE, 70)
	if label != "":
		text(c + Vector2(0, -70), label, 28, WHITE, "destaque", 0, 6)
