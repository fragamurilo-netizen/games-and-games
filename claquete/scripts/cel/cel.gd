class_name Cel
extends RefCounted
## A interface de celular: tela em pé, uma coluna, dedo no lugar do mouse. As regras, os textos e os desenhos são os mesmos do
## computador; aqui ficam a medida da tela, o toque e a conta que faz qualquer tela larga caber numa coluna.

const LARGO := 412.0          ## largura de desenho num celular comum
const FOLGA := 14.0           ## quanto o dedo pode andar e ainda ser um toque
const SEGURA := 0.42          ## segundos com o dedo parado até aparecer a explicação
const MARGEM := 14
static var topo := 0.0        ## altura do entalhe e da barra do sistema, em pontos de desenho
static var pe := 0.0
static var segurou := false   ## este toque virou explicação: não vale como clique
static var _forca := Vector2(-1, -1)


## Diz se o jogo abre com a interface de celular. No computador, --celular serve para testar.
static func vale(args: Dictionary) -> bool:
	return OS.has_feature("mobile") or args.has("celular")


static func liga(janela: Window, args: Dictionary) -> void:
	Ui.cel = true
	if args.has("entalhe"):
		var v: PackedStringArray = String(args.entalhe).split(",")
		_forca = Vector2(float(v[0]), float(v[1]) if v.size() > 1 else 0.0)
	mede(janela)
	if not janela.size_changed.is_connected(mede.bind(janela)): janela.size_changed.connect(mede.bind(janela))


## Tela pequena desenha 412 pontos de largura. Tablet ganha mais pontos, em vez de letras gigantes.
static func mede(janela: Window) -> void:
	var px := Vector2(janela.size)
	if px.x < 10.0 or px.y < 10.0: return
	var largura := LARGO
	if OS.has_feature("mobile"):
		var dp := minf(px.x, px.y) / (maxf(120.0, DisplayServer.screen_get_dpi()) / 160.0)
		largura = clampf(dp, LARGO, 620.0) if dp > 560.0 else LARGO
	elif px.x / px.y > 0.62: largura = 580.0
	var base := Vector2i(int(largura), int(largura * 1.55))
	if janela.content_scale_size != base: janela.content_scale_size = base
	var k := minf(px.x / base.x, px.y / base.y) * janela.content_scale_factor
	Ui.nitidez = clampf(k, 1.5, 3.2)
	if _forca.x >= 0.0:
		topo = _forca.x
		pe = _forca.y
		return
	if not OS.has_feature("mobile"): return
	var r := DisplayServer.get_display_safe_area()
	topo = clampf(r.position.y / k, 0.0, 60.0)
	pe = clampf((px.y - r.end.y) / k, 0.0, 40.0)


## Altura do teclado do celular, em pontos de desenho. No computador, "teclado_falso" serve para testar.
static var teclado_falso := 0.0
static func teclado(c: Control) -> float:
	if teclado_falso > 0.0: return teclado_falso
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): return 0.0
	return DisplayServer.virtual_keyboard_get_height() * c.get_viewport_rect().size.y / maxf(1.0, c.get_window().size.y)


## Quanto a tela inteira precisa subir para o campo que está sendo escrito não ficar atrás do teclado.
static func sobe(jogo: Control) -> float:
	var t := teclado(jogo)
	if t <= 0.0: return 0.0
	var foco := jogo.get_viewport().gui_get_focus_owner()
	if not (foco is LineEdit or foco is TextEdit): return 0.0
	var fim := foco.get_global_rect().end.y - jogo.position.y
	return clampf(jogo.get_viewport_rect().size.y - t - 14.0 - fim, -t, 0.0)


## Tremor curto que confirma um comando importante.
static func treme(ms := 14) -> void:
	if OS.has_feature("mobile"): Input.vibrate_handheld(ms, 0.35)


## Peça tocável: escurece enquanto o dedo está nela e volta quando ele sai ou quando a tela começa a rolar.
static func aperta(p: Control, normal: StyleBox, fundo: StyleBox) -> void:
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: p.add_theme_stylebox_override("panel", fundo if e.pressed else normal)
		elif e is InputEventMouseMotion and Ui._dedo.distance_to(e.global_position) > FOLGA: p.add_theme_stylebox_override("panel", normal))


## Tira do conteúdo o que foi marcado com Ui.pe(), para prender no pé.
static func tira_pe(raiz: Node) -> Control:
	var v := raiz.find_children("*", "Control", true, false).filter(func(c): return c.has_meta("cel_pe") and not c.is_queued_for_deletion())
	if raiz.has_meta("cel_pe") or v.is_empty(): return null
	var c := Ui.coluna([], 7)
	for x in v:
		x.get_parent().remove_child(x)
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(x)
	return c


# ---------------------------------------------------------------- medida confortável

static func _texto(l: Label) -> float:
	var f := l.get_theme_font("font")
	return f.get_string_size(Fala.t(l.text.get_slice("\n", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x


## Largura em que a peça ainda fica boa de ler, que é maior que o mínimo do motor.
static func quer(no: Control) -> float:
	if not no.visible: return 0.0
	var dela := no.custom_minimum_size.x
	if no.has_meta("cel_quer"): return no.get_meta("cel_quer")
	if no is Label:
		if no.autowrap_mode != TextServer.AUTOWRAP_OFF: return maxf(dela, minf(_texto(no) + 2.0, 168.0))
		if no.clip_text: return maxf(dela, minf(_texto(no) + 2.0, 108.0))
		return no.get_combined_minimum_size().x
	if no is BoxContainer and not no.vertical:
		var n := 0
		var s := 0.0
		for c in no.get_children():
			if not c is Control or not c.visible: continue
			s += quer(c)
			n += 1
		return maxf(dela, s + maxi(0, n - 1) * no.get_theme_constant("separation"))
	if no is OptionButton: return maxf(dela, 128.0)
	if no.has_meta("cel_soma"):      # fileira de escolhas: quer caber inteira numa linha
		var s := 0.0
		for c in no.get_children(): s += c.get_combined_minimum_size().x
		return s + (no.get_child_count() - 1) * no.get_theme_constant("h_separation")
	if no is GridContainer:
		var cols := []
		cols.resize(no.columns)
		cols.fill(0.0)
		var i := 0
		for c in no.get_children():
			if not c is Control or not c.visible: continue
			cols[i % no.columns] = maxf(cols[i % no.columns], quer(c))
			i += 1
		var s := 0.0
		for x in cols: s += x
		return maxf(dela, s + (mini(i, no.columns) - 1) * no.get_theme_constant("h_separation"))
	if no is ScrollContainer and no.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED: return maxf(dela, 120.0)
	if no is Container:
		var m := 0.0
		for c in no.get_children(): if c is Control: m = maxf(m, quer(c))
		return maxf(dela, m + _margens(no))
	return no.get_combined_minimum_size().x


static func _margens(no: Control) -> float:
	if no is MarginContainer: return no.get_theme_constant("margin_left") + no.get_theme_constant("margin_right")
	if no is PanelContainer: return no.get_theme_stylebox("panel").get_minimum_size().x
	return 0.0


# ---------------------------------------------------------------- fazer caber

## Percorre a tela e arruma o que não cabe: linha vira coluna ou desce, grade perde colunas, lista de dentro para de rolar
## sozinha (a página inteira rola). Pode rodar de novo quando o conteúdo muda.
static func cabe(no: Control, w: float) -> void:
	if no.has_meta("cel_fixo"): return
	if no.custom_minimum_size.x > w:
		var antes := no.custom_minimum_size
		no.custom_minimum_size.x = floorf(w)
		if antes.y > 0.0 and (no is Retrato or no is Poster or no.has_meta("cel_forma")): no.custom_minimum_size.y = antes.y * w / antes.x
	if no is ScrollContainer:
		if not no.has_meta("cel_rola"):
			no.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			no.mouse_filter = Control.MOUSE_FILTER_PASS
			if no.custom_minimum_size.y > 0.0: no.custom_minimum_size.y = 0.0
		if no.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED: return
		for c in no.get_children(): if c is Control: cabe(c, w)
		return
	if no.has_meta("cel_soma"):
		no.custom_minimum_size.x = floorf(minf(quer(no), w))
		return
	if no is GridContainer: _grade(no, w)
	elif no is BoxContainer and not no.vertical and not no is HBoxContainer: _linha(no, w)
	elif no is HBoxContainer: _reparte(no, w)
	elif no is MarginContainer:
		for l in ["margin_left", "margin_right"]: if no.get_theme_constant(l) > 20: no.add_theme_constant_override(l, 14)
		for c in no.get_children(): if c is Control: cabe(c, w - _margens(no))
	elif no is Container:
		if no is PanelContainer: _estreita(no)
		for c in no.get_children(): if c is Control: cabe(c, w - _margens(no))
	elif no is Label:
		if no.autowrap_mode == TextServer.AUTOWRAP_OFF and not no.clip_text and no.get_combined_minimum_size().x > w: no.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif no is Button and no.get_combined_minimum_size().x > w:
		no.clip_text = true
		no.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		no.custom_minimum_size.x = floorf(w)


static func _estreita(p: PanelContainer) -> void:
	var s := p.get_theme_stylebox("panel")
	if s is StyleBoxFlat and s.content_margin_left > 20.0:
		s.content_margin_left = 16.0
		s.content_margin_right = minf(16.0, s.content_margin_right)


static func _linha(no: BoxContainer, w: float) -> void:
	if quer(no) <= w + 1.0:
		_reparte(no, w)
		return
	var fs := no.get_children().filter(func(c): return c is Control and c.visible)
	if fs.size() > 1 and fs.all(func(c): return c.has_meta("cel_num")):
		_numeros(no, fs, w)
		return
	# título comprido com um botãozinho ao lado: o título quebra e o botão continua no canto
	var textos := fs.filter(func(c): return c is Label)
	if textos.size() == 1 and fs.size() > 1:
		var resto := 0.0
		for c in fs: if c != textos[0] and not _vao(c): resto += quer(c) + no.get_theme_constant("separation")
		if resto < w * 0.45 and not fs.any(func(c): return c != textos[0] and c.size_flags_horizontal & Control.SIZE_EXPAND and not _vao(c)):
			for c in fs: if _vao(c): c.visible = false
			textos[0].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			textos[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
			return
	var miudos := fs.size() > 2 and not fs.any(func(c): return c.has_meta("cel_soma")) and fs.all(func(c): return (c is Button or c is PanelContainer or c is Label or c is TextureRect or _vao(c) or quer(c) < w * 0.45) and quer(c) < w * 0.62)
	if miudos and not no.has_meta("cel_coluna"):
		_desce(no, fs, w)
		return
	no.vertical = true
	for c in no.get_children():
		if not c is Control: continue
		if _vao(c):
			c.visible = false
			continue
		if not c is Button and not c is Retrato and not c is Poster and not c is TextureRect and c.size_flags_horizontal & Control.SIZE_SHRINK_CENTER == 0: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cabe(c, w)


## Números grandes com legenda: duas ou três colunas iguais, com a legenda quebrando embaixo.
static func _numeros(no: BoxContainer, fs: Array, w: float) -> void:
	var g := GridContainer.new()
	var maior := 0.0
	for c in fs: maior = maxf(maior, c.get_child(0).get_combined_minimum_size().x)
	g.columns = 3 if maior < (w - 24.0) / 3.0 and fs.size() not in [2, 4] else 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in fs:
		no.remove_child(c)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size.x = floorf((w - 12.0 * (g.columns - 1)) / g.columns)
		c.get_child(1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.add_child(c)
	g.set_meta("cel_fixo", true)
	no.add_child(g)


static func _vao(c: Control) -> bool:
	return c.get_class() == "Control" and c.get_script() == null and c.get_child_count() == 0 and c.size_flags_horizontal & Control.SIZE_EXPAND != 0 and c.custom_minimum_size.x < 1.0 and c.draw.get_connections().is_empty()


## Fileira de peças pequenas: em vez de empilhar, elas descem para a linha de baixo.
static func _desce(no: BoxContainer, fs: Array, w: float) -> void:
	var f := HFlowContainer.new()
	var sep := no.get_theme_constant("separation")
	f.add_theme_constant_override("h_separation", sep)
	f.add_theme_constant_override("v_separation", maxi(6, mini(sep, 10)))
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in fs:
		if _vao(c):
			c.visible = false
			continue
		no.remove_child(c)
		f.add_child(c)
		cabe(c, w)
	no.add_child(f)


## A linha coube: cada peça recebe a sua parte e se arruma dentro dela.
static func _reparte(no: Container, w: float) -> void:
	var fixo := 0.0
	var pesos := 0.0
	var n := 0
	for c in no.get_children():
		if not c is Control or not c.visible: continue
		n += 1
		if c.size_flags_horizontal & Control.SIZE_EXPAND: pesos += c.size_flags_stretch_ratio
		else: fixo += minf(quer(c), w)
	var livre := w - fixo - maxi(0, n - 1) * no.get_theme_constant("separation")
	for c in no.get_children():
		if not c is Control or not c.visible: continue
		var dela: float = livre * c.size_flags_stretch_ratio / pesos if c.size_flags_horizontal & Control.SIZE_EXPAND and pesos > 0.0 else quer(c)
		cabe(c, maxf(minf(quer(c), w), dela))


static func _grade(g: GridContainer, w: float) -> void:
	var sep := g.get_theme_constant("h_separation")
	while g.columns > 1 and quer(g) > w + 1.0: g.columns -= 1
	var cada := (w - sep * (g.columns - 1)) / g.columns
	for c in g.get_children():
		if not c is Control: continue
		if c is PanelContainer and c.size_flags_horizontal == Control.SIZE_FILL: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cabe(c, maxf(cada, quer(c)) if g.columns > 1 else w)


## Leva ao começo a rolagem que segura este nó, para uma aba nova não abrir pela metade.
static func ao_topo(no: Node) -> void:
	var p := no.get_parent() if no.is_inside_tree() else null
	while p:
		if p is ScrollContainer:
			p.scroll_vertical = 0
			return
		p = p.get_parent()
