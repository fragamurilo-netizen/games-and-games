class_name Bilhete
extends PanelContainer
## Uma saída possível, em forma de ingresso: o canhoto traz o número da tecla, o corpo diz o que acontece, quanto custa,
## quanto demora e o que está em jogo.

const TOM := {"custo": Color("a02f1e"), "ganho": Color("23683a"), "tempo": Color("24567a"), "risco": Color("6a3a94"), "": Color("5d4d38")}
const PAPEL := Color("f7f0df")
static var CANHOTO: float:
	get: return 42.0 if Ui.cel else 54.0
var numero := ""
var titulo := ""
var cor := Color("a02f1e")
var vale := true
var acao := Callable()
var _sobre := false
var _t := 0.0


## fichas: [[ícone, texto, tom], ...]
static func novo(numero_: String, titulo_: String, fichas: Array, nota: String, cor_: Color, acao_: Callable, vale_ := true) -> Bilhete:
	var b := Bilhete.new()
	b.numero = numero_
	b.titulo = titulo_
	b.cor = cor_
	b.acao = acao_
	b.vale = vale_
	var s := StyleBoxEmpty.new()
	s.content_margin_left = CANHOTO + (13.0 if Ui.cel else 16.0); s.content_margin_right = 13 if Ui.cel else 16
	s.content_margin_top = 13; s.content_margin_bottom = 13
	b.add_theme_stylebox_override("panel", s)
	var t := Ui.fixa(Ui.rot(titulo_, 18, Pecas.TINTA_PAPEL, true, true), Pecas.TINTA_PAPEL)
	t.add_theme_constant_override("line_spacing", -1)
	var c := Ui.coluna([t], 7)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	if fichas:
		var f := Ui.fluxo([], 5)
		for x in fichas: f.add_child(ficha(x[0], x[1], x[2]))
		c.add_child(f)
	if nota != "": c.add_child(Ui.fixa(Ui.rot(nota, 14, Pecas.CINZA_PAPEL, false, true), Color("5d5240")))
	b.add_child(c)
	Ui._soltar(c)
	b.focus_mode = Control.FOCUS_NONE if Ui.cel else Control.FOCUS_ALL
	if Ui.cel:
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.set_meta("cel_fixo", true)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND if vale_ else CURSOR_FORBIDDEN
	b.set_meta("acao", acao_)
	b.tooltip_text = "" if vale_ else "Falta dinheiro para esta saída"
	for x in [[b.mouse_entered, true], [b.mouse_exited, false], [b.focus_entered, true], [b.focus_exited, false]]: x[0].connect(b._muda.bind(x[1]))
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	return b


static func ficha(icone: String, txt: String, tom: String) -> PanelContainer:
	var c: Color = TOM.get(tom, TOM[""])
	var s := Ui.caixa(Color(c, 0.13), 3, 3)
	s.content_margin_left = 7; s.content_margin_right = 8
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s)
	var l := Ui.linha([], 5)
	if icone != "":
		var i := TextureRect.new()
		i.texture = Icone.tex(icone, 15, c)
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i.custom_minimum_size = Vector2(15, 15)
		i.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(i)
	l.add_child(Ui.fixa(Ui.rot(txt, 14, c, true), c))
	p.add_child(l)
	return p


func _muda(sim: bool) -> void:
	_sobre = sim and vale
	if sim: Sons.toque("passa")
	if Ui.calmo or not is_inside_tree():
		_t = float(_sobre)
		queue_redraw()
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float):
		_t = v
		scale = Vector2.ONE * (1.0 + 0.022 * v)
		queue_redraw(), _t, float(_sobre), 0.13)


func _gui_input(e: InputEvent) -> void:
	if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
		accept_event()
		usa()


func usa() -> void:
	if not vale:
		Sons.toque("nega")
		return
	Sons.toque("escolhe")
	acao.call()


func _draw() -> void:
	var v := _contorno()
	var papel := PAPEL.lerp(Color.WHITE, _t * 0.8) if vale else Color("b9b0a0")
	draw_set_transform(Vector2(3, 5.0 + 3.0 * _t))
	draw_colored_polygon(v, Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(v, papel)
	# canhoto na cor do assunto
	var c := (cor.lightened(0.12 * _t) if vale else Color("857b6c"))
	var e := PackedVector2Array()
	for p in v: e.append(Vector2(minf(p.x, CANHOTO), p.y))
	draw_colored_polygon(e, c)
	var y := 13.0
	while y < size.y - 10.0:
		draw_line(Vector2(CANHOTO, y), Vector2(CANHOTO, y + 5.0), papel.darkened(0.12), 2.0)
		y += 10.0
	var f := Ui.titulo
	var tam := 32 if Ui.cel else 40
	var w := f.get_string_size(Fala.t(numero), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(f, Vector2((CANHOTO - w) * 0.5, size.y * 0.5 + tam * 0.36), Fala.t(numero), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("fff8e8") if Ui.contraste(Color("fff8e8"), c) > 2.6 else Pecas.TINTA_PAPEL)
	if has_focus():
		v.append(v[0])
		draw_polyline(v, Ui.AMARELO, 3.0, true)


## Cantos redondos e dois piques onde o canhoto destaca.
func _contorno() -> PackedVector2Array:
	var v := PackedVector2Array()
	var q := 7.0
	var pique := 8.0
	var arco := func(c: Vector2, de: float, ate: float, r: float, n: int) -> void:
		for i in n + 1: v.append(c + Vector2.from_angle(lerpf(de, ate, i / float(n))) * r)
	arco.call(Vector2(q, q), PI, PI * 1.5, q, 5)
	arco.call(Vector2(CANHOTO, 0), PI, 0.0, pique, 8)
	arco.call(Vector2(size.x - q, q), -PI * 0.5, 0.0, q, 5)
	arco.call(Vector2(size.x - q, size.y - q), 0.0, PI * 0.5, q, 5)
	arco.call(Vector2(CANHOTO, size.y), 0.0, -PI, pique, 8)
	arco.call(Vector2(q, size.y - q), PI * 0.5, PI, q, 5)
	return v
