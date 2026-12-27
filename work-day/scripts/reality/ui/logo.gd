extends Control
## Logotipo VIGIADOS desenhado por código: o "O" é um olho de câmera que segue o mouse e pisca.
## Também guarda as peças que as telas de menu dividem (botões com som, chaves, seletores, arquivos).

const K = preload("res://scripts/reality/ui/kit.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")

static var DIR := "user://vigiados/"      # os testes trocam por outra pasta
static var audio: Node = null

var px := 200.0
var _blink := 0.0
var _next := 3.0
var _look := Vector2.ZERO
var _t := 0.0


func _init(p_px := 200.0) -> void:
	px = p_px
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(_w("VIGIAD") + _w("S") + px * 0.62, px * 0.98)


func _w(s: String) -> float:
	return K.TITLE.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x


func _process(dt: float) -> void:
	_t += dt
	_next -= dt
	if _next < 0.0:
		_next = randf_range(2.5, 6.0)
		_blink = 1.0
	_blink = maxf(0.0, _blink - dt * 5.5)
	var c := Vector2(_w("VIGIAD") + px * 0.29, px * 0.545)
	_look = _look.lerp(((get_local_mouse_position() - c) / 700.0).limit_length(1.0), 1.0 - exp(-7.0 * dt))
	queue_redraw()


func _draw() -> void:
	var f := K.TITLE
	var base := px * 0.86
	var x2 := _w("VIGIAD") + px * 0.60
	var pulse := 0.85 + 0.15 * sin(_t * 1.7)
	for o: Array in [[34, 0.035], [20, 0.06], [9, 0.13]]:
		for q: Array in [["VIGIAD", 0.0], ["S", x2]]:
			draw_string_outline(f, Vector2(q[1], base), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), int(o[0] * px / 200.0), Color(K.PINK, o[1] * pulse))
	for q: Array in [["VIGIAD", 0.0], ["S", x2]]:
		draw_string(f, Vector2(q[1] + px * 0.022, base + px * 0.022), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), Color("8a0f45"))
		draw_string(f, Vector2(q[1], base), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), K.WHITE)
	eye(self, Vector2(_w("VIGIAD") + px * 0.29, px * 0.545), px * 0.31, _look, sin(_blink * PI), pulse)


## Olho de câmera: aro, lâminas do diafragma, íris e pupila. `shut` 0..1 fecha a pálpebra.
static func eye(ci: CanvasItem, c: Vector2, r: float, look := Vector2.ZERO, shut := 0.0, glow := 1.0) -> void:
	for i in 5:
		ci.draw_circle(c, r * (1.42 - i * 0.07), Color(K.CYAN, 0.028 * glow))
	ci.draw_circle(c, r, K.CYAN, true, -1.0, true)
	ci.draw_circle(c, r * 0.87, K.DEEP, true, -1.0, true)
	ci.draw_arc(c, r * 0.76, 0, TAU, 64, Color(K.CYAN, 0.35), r * 0.035, true)
	for i in 24:
		var d := Vector2.from_angle(i * TAU / 24.0)
		ci.draw_line(c + d * r * 0.69, c + d * r * (0.8 if i % 6 else 0.86), Color(K.CYAN, 0.7), r * 0.025, true)
	var p := c + look * r * 0.24
	ci.draw_circle(p, r * 0.52, K.PINK, true, -1.0, true)
	ci.draw_circle(p, r * 0.43, Color("7d0b3e"), true, -1.0, true)
	for i in 7:
		var a: float = i * TAU / 7.0 + look.x * 0.6
		ci.draw_line(p + Vector2.from_angle(a) * r * 0.43, p + Vector2.from_angle(a + 1.0) * r * 0.2, Color(K.PINK, 0.8), r * 0.03, true)
	ci.draw_circle(p, r * 0.2, K.DEEP, true, -1.0, true)
	ci.draw_circle(p + Vector2(-0.17, -0.2) * r, r * 0.09, K.WHITE, true, -1.0, true)
	if shut > 0.02:
		for s: float in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			var h := lerpf(r * 0.87, 0.0, shut)
			for i in 25:
				var a := PI * i / 24.0
				pts.append(c + Vector2(-cos(a), sin(a) * s) * r * 0.88)
			for i in 25:
				var a := PI * (24 - i) / 24.0
				pts.append(c + Vector2(-cos(a) * r * 0.88, sin(a) * s * h * 0.9))
			if h < r * 0.8:
				ci.draw_colored_polygon(pts, K.NIGHT)


# ------------------------------------------------------------------ peças comuns

static func sfx(id: String) -> void:
	if is_instance_valid(audio) and audio.has_method("play"):
		audio.play(id)


static func wire(b: BaseButton) -> BaseButton:
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(sfx.bind("passar"))
	b.pressed.connect(sfx.bind("clique"))
	return b


static func btn(txt: String, cb: Callable, size := 24, c := Color(0, 0, 0, 0)) -> Button:
	var b := K.button(txt, cb, size, c)
	wire(b)
	return b


static func dressed(b: Button, on: bool) -> void:
	## Estado escolhido / não escolhido de cartões e seletores.
	var a := K.box(K.PINK if on else Color(K.PANEL2, 0.85), 8, 2, K.PINK if on else K.LINE, 10)
	b.add_theme_stylebox_override("normal", a)
	var h := a.duplicate() as StyleBoxFlat
	h.border_color = K.WHITE if on else K.CYAN
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_hover_color", K.WHITE)


## Seletor de poucas opções lado a lado: opts = [[valor, texto]...].
static func seg(opts: Array, cur: Variant, cb: Callable, size := 22, cols := 0) -> Control:
	var h: Container = GridContainer.new() if cols > 0 else HBoxContainer.new()
	if cols > 0:
		(h as GridContainer).columns = cols
		h.add_theme_constant_override("h_separation", 8)
		h.add_theme_constant_override("v_separation", 8)
	else:
		h.add_theme_constant_override("separation", 8)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all: Array = []
	for o: Array in opts:
		var b := btn(str(o[1]), func() -> void: pass, size)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("v", o[0])
		dressed(b, typeof(o[0]) == typeof(cur) and o[0] == cur)
		all.append(b)
		b.pressed.connect(func() -> void:
			for x: Button in all:
				dressed(x, x == b)
			cb.call(o[0]))
		h.add_child(b)
	return h


class Switch extends Button:
	## Chave liga/desliga.
	var k := 0.0

	func _init(on := false, cb := Callable()) -> void:
		toggle_mode = true
		button_pressed = on
		k = 1.0 if on else 0.0
		custom_minimum_size = Vector2(64, 34)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for s: String in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		toggled.connect(func(v: bool) -> void:
			create_tween().tween_property(self, "k", 1.0 if v else 0.0, 0.16)
			if cb.is_valid():
				cb.call(v))

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var r := 17.0
		var y := size.y * 0.5
		var c := Color(K.LINE, 0.9).lerp(K.GREEN, k)
		draw_circle(Vector2(r, y), r, c, true, -1, true)
		draw_circle(Vector2(64 - r, y), r, c, true, -1, true)
		draw_rect(Rect2(r, y - r, 64 - r * 2, r * 2), c)
		draw_circle(Vector2(lerpf(r, 64 - r, k), y), 12.5, K.WHITE, true, -1, true)


static func sw(on: bool, cb: Callable) -> Switch:
	var s := Switch.new(on, cb)
	wire(s)
	return s


## Linha com nome, controle deslizante e valor. `fmt` recebe o número e devolve texto.
static func slider(txt: String, v: float, lo: float, hi: float, cb: Callable, fmt := Callable(), step := 0.01, name_w := 230) -> HBoxContainer:
	var h := K.hbox(14)
	var l := K.label(txt, 21, K.WHITE)
	l.custom_minimum_size.x = name_w
	l.clip_text = true
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(120, 30)
	s.scrollable = false
	s.name = "s"
	h.add_child(s)
	if fmt.is_valid():
		var o := K.label(str(fmt.call(v)), 20, K.CYAN)
		o.custom_minimum_size.x = 84
		o.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(o)
		s.value_changed.connect(func(x: float) -> void: o.text = str(fmt.call(x)))
	s.value_changed.connect(cb)
	return h


static func edit(txt: String, cb: Callable, size := 22, hint := "") -> LineEdit:
	var e := LineEdit.new()
	e.text = txt
	e.placeholder_text = hint
	e.add_theme_font_size_override("font_size", size)
	e.add_theme_color_override("font_color", K.WHITE)
	e.add_theme_color_override("font_placeholder_color", Color(K.SOFT, 0.6))
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(cb)
	return e


static func gap(w := 0.0, h := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


static func spring() -> Control:
	var c := gap()
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.size_flags_vertical = SIZE_EXPAND_FILL
	return c


static func margin(child: Control, x := 80, y := 44) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", x)
	m.add_theme_constant_override("margin_right", x)
	m.add_theme_constant_override("margin_top", y)
	m.add_theme_constant_override("margin_bottom", y)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(child)
	return m


## Cabeçalho das telas internas: voltar + título grande.
static func header(title: String, back: Callable) -> HBoxContainer:
	var h := K.hbox(22)
	var b := btn("Voltar", back, 24)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(b)
	h.add_child(K.label(title, 64, K.WHITE, K.TITLE))
	return h


## Janela por cima da tela. Devolve {root, box}; Esc fecha pelo `close` de quem abriu.
static func modal(host: Control, title: String, size: Vector2, close: Callable) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(K.DEEP, 0.82)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size = size
	p.add_theme_stylebox_override("panel", K.box(K.PANEL, 16, 2, K.LINE, 30))
	cc.add_child(p)
	var v := K.vbox(18)
	p.add_child(v)
	var h := K.hbox(16)
	h.add_child(K.label(title, 48, K.WHITE, K.TITLE))
	h.add_child(spring())
	var x := btn("Fechar", close, 24)
	x.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(x)
	v.add_child(h)
	host.add_child(root)
	x.grab_focus()
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.18)
	sfx("abrir")
	return {"root": root, "box": v}


# ------------------------------------------------------------------ arquivos

static func read(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		return fallback
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != typeof(fallback):
		return fallback
	return j.data


static func write(path: String, v: Variant) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(v, " "))
	return true


# ------------------------------------------------------------------ fichas

## Mesma semente que o jogo usa no corpo: a roupa do retrato é a roupa da casa.
static func seed_of(card: Dictionary) -> int:
	return hash(str(card["nome"]))


static func looks_of(card: Dictionary) -> Dictionary:
	return HM.dec(card["looks"])


static func dress(card: Dictionary) -> void:
	card["looks"] = Wardrobe.outfit(looks_of(card), seed_of(card), "casual")


static func ask_face(ctx: Dictionary, card: Dictionary, size: Vector2i, cb: Callable) -> void:
	var p: Variant = ctx.get("portrait")
	if p != null and is_instance_valid(p) and card.get("looks", {}) is Dictionary and not (card.get("looks", {}) as Dictionary).is_empty():
		p.request(looks_of(card), seed_of(card), size, cb)


class Photo extends Control:
	## Retrato com esqueleto de carregamento e cantos retos; troca com fusão quando a foto chega.
	var tex: Texture2D
	var k := 0.0
	var token := 0

	func _init(min_size := Vector2(200, 250)) -> void:
		custom_minimum_size = min_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func ask(ctx: Dictionary, card: Dictionary, px_size := Vector2i(320, 400), keep := false) -> void:
		token += 1
		var me := token
		if not keep:
			tex = null
			k = 0.0
		var w: WeakRef = weakref(self)
		preload("res://scripts/reality/ui/logo.gd").ask_face(ctx, card, px_size, func(t: Texture2D) -> void:
			var s: Variant = w.get_ref()
			if s != null and s.token == me:
				s.tex = t)

	func _process(dt: float) -> void:
		if tex != null and k < 1.0:
			k = minf(1.0, k + dt * 3.5)
			queue_redraw()
		elif tex == null:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if k < 1.0:
			var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004 + get_index() * 0.5)
			draw_rect(r, K.PANEL2.lerp(Color("26326a"), p))
			var c := Color(K.LINE, 0.55 + 0.25 * p)
			var u := minf(size.x, size.y)
			draw_circle(Vector2(size.x * 0.5, size.y * 0.42), u * 0.2, c, true, -1, true)
			draw_circle(Vector2(size.x * 0.5, size.y * 0.42 + u * 0.62), u * 0.36, c, true, -1, true)
		if tex != null:
			var ts := tex.get_size()
			var s := maxf(size.x / ts.x, size.y / ts.y)
			var src := size / s
			draw_texture_rect_region(tex, r, Rect2(Vector2((ts.x - src.x) * 0.5, (ts.y - src.y) * 0.35), src), Color(1, 1, 1, k))
