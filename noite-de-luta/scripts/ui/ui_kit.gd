class_name UIKit
extends RefCounted
## Fábrica de widgets padronizados (mantém todas as telas com o mesmo visual).

static var _icons: Dictionary = {}


static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var path := "res://assets/icons/%s.svg" % name
		_icons[name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[name]


## Variações de título: sempre em caixa alta (letra de cartaz).
const HEADLINES := ["Title", "Screen", "Section", "H2", "Display"]


static func label(text: String, variation: String = "", wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = I18n.in_world(text)
	if variation != "":
		l.theme_type_variation = variation
		l.uppercase = variation in HEADLINES
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Título de uma linha que encolhe a letra até caber na largura (até `min_px`) antes de cortar com
## reticências: o nome da noite ("AZERBAIJÃO COMBAT 133"), o sobrenome no cartaz. O tamanho de
## partida é o do tema na primeira medida, com o rótulo já na tela.
static func fit_font(l: Label, min_px: int) -> Label:
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	var fit := func():
		if not is_instance_valid(l) or not l.is_inside_tree() or l.size.x <= 8.0:
			return
		if not l.has_meta(&"fit_max"):
			l.set_meta(&"fit_max", l.get_theme_font_size(&"font_size"))
		var top := int(l.get_meta(&"fit_max"))
		var font := l.get_theme_font(&"font")
		var txt := l.text.to_upper() if l.uppercase else l.text
		var fs := top
		while fs > min_px and font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x:
			fs -= 2
		fs = maxi(fs, min_px)
		if l.get_theme_font_size(&"font_size") != fs:
			l.add_theme_font_size_override(&"font_size", fs)
	l.resized.connect(fit)
	return l


## Botões que dividem uma linha: a largura de cada um segue a palavra, e a letra é uma só, a maior em que todas
## cabem inteiras (até `min_px`).
static func fit_row(row: BoxContainer, min_px: int) -> void:
	if not row.has_meta(&"fit_row"):
		row.set_meta(&"fit_row", min_px)
		row.resized.connect(_fit_row.bind(row))
	_fit_row.call_deferred(row)


static func _fit_row(row: BoxContainer) -> void:
	if not is_instance_valid(row) or not row.is_inside_tree() or row.size.x <= 8.0:
		return
	var least := int(row.get_meta(&"fit_row"))
	var gap := row.get_theme_constant(&"separation")
	var room := row.size.x + gap
	var list: Array[Button] = []
	for c: Node in row.get_children():
		if c.is_queued_for_deletion() or not c is Control:
			continue
		room -= gap
		if c is Button and (c as Button).text != "" and (c as Button).size_flags_horizontal & Control.SIZE_EXPAND:
			list.append(c)
		else:
			room -= (c as Control).get_combined_minimum_size().x
	var trims: Array[float] = []
	for b: Button in list:
		if not b.has_meta(&"fit_max"):
			b.set_meta(&"fit_max", b.get_theme_font_size(&"font_size"))
		b.clip_text = true
		var box := b.get_theme_stylebox(&"normal")
		var trim := box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT) + 2.0
		if b.icon != null:
			var most := b.get_theme_constant(&"icon_max_width")
			trim += (minf(b.icon.get_width(), most) if most > 0 else float(b.icon.get_width())) + b.get_theme_constant(&"h_separation")
		trims.append(trim)
		room -= trim
	var wides: Array[float] = []
	var less := 0
	while true:
		wides.clear()
		var sum := 0.0
		var low := true
		for b: Button in list:
			var fs := maxi(least, int(b.get_meta(&"fit_max")) - less)
			low = low and fs == least
			wides.append(b.get_theme_font(&"font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			sum += wides[-1]
		if sum <= room or low:
			break
		less += 1
	for i in list.size():
		var fs := maxi(least, int(list[i].get_meta(&"fit_max")) - less)
		if list[i].get_theme_font_size(&"font_size") != fs:
			list[i].add_theme_font_size_override(&"font_size", fs)
		list[i].size_flags_stretch_ratio = maxf(1.0, wides[i] + trims[i])


## Texto em caixa alta vira caixa normal, já traduzido ("EM CASA" -> "Em casa"). Siglas curtas
## (UEFA, MLS, VAR) ficam como estão. Quem usa desliga a tradução automática do nó.
static func soften(text: String) -> String:
	var t := text
	if t.length() <= 4 or t != t.to_upper() or t == t.to_lower():
		return t
	return t.substr(0, 1) + t.substr(1).to_lower()


static func colored(text: String, color: Color, variation: String = "", wrap: bool = false) -> Label:
	var l := label(text, variation, wrap)
	l.add_theme_color_override(&"font_color", color)
	return l


## Botões de chapa (o principal vermelho do rodapé e o preto dos cartões): letra de cartaz em
## caixa alta, sem ícone.
const PLATE_BUTTONS := ["PrimaryButton", "InkButton"]


static func button(text: String, variation: String = "", cb: Callable = Callable(), icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = I18n.in_world(text)
	if variation in PLATE_BUTTONS:
		# Caixa alta no texto em português: a tradução tem as chaves em maiúsculas também.
		b.text = b.text.to_upper()
	if variation != "":
		b.theme_type_variation = variation
	# O primário é só o texto; nos outros o ícone anda junto do texto, à esquerda (ícone colado na
	# borda com o texto centralizado solto no meio é cara de modelo pronto).
	if icon_name != "" and not variation in PLATE_BUTTONS:
		b.icon = icon(icon_name)
		b.expand_icon = false # largura limitada por icon_max_width do tema
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.click()
			cb.call())
	b.custom_minimum_size.y = (76 if variation == "PrimaryButton" else (UITokens.H_BUTTON if variation == "InkButton" else 68)) if variation != "ChipButton" else UITokens.H_CHIP_MIN
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	press_fx(b)
	return b


static func icon_button(icon_name: String, cb: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.icon = icon(icon_name)
	b.expand_icon = false
	b.custom_minimum_size = Vector2(64, 64)
	b.tooltip_text = tip
	b.accessibility_name = tip
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	press_fx(b, null, 0.9)
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.click()
			cb.call())
	return b


## Chip selecionável; com ButtonGroup vira um seletor exclusivo.
static func chip(text: String, pressed: bool, group: ButtonGroup, cb: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = "ChipButton"
	b.text = I18n.in_world(text)
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = pressed
	b.custom_minimum_size.y = UITokens.H_CHIP_MIN
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	press_fx(b, null, 0.94)
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			cb.call())
	return b


## Resposta ao toque: o alvo (o próprio botão, ou o card/linha que ele cobre) encolhe um
## pouco enquanto está pressionado e volta ao soltar ou quando o toque vira rolagem.
static func press_fx(b: BaseButton, target: Control = null, amount: float = 0.96) -> void:
	var t: Control = target if target != null else b
	b.button_down.connect(func(): _press_scale(t, amount))
	b.button_up.connect(func(): _press_scale(t, 1.0))
	b.mouse_exited.connect(func(): _press_scale(t, 1.0))
	# Sumiu no meio do toque (troca de tela, rolagem): volta ao tamanho normal na hora
	b.visibility_changed.connect(func(): _press_reset(t))


static func _press_scale(t: Control, s: float) -> void:
	if not is_instance_valid(t) or not t.is_inside_tree():
		return
	# Um único tween por alvo: apertar e soltar rápido não deixa dois brigando (e o alvo
	# nunca fica preso encolhido).
	var old: Variant = t.get_meta(&"press_tw") if t.has_meta(&"press_tw") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if is_equal_approx(t.scale.x, s):
		t.scale = Vector2(s, s)
		return
	t.pivot_offset = t.size / 2.0
	var tw := t.create_tween()
	tw.tween_property(t, "scale", Vector2(s, s), 0.07 if s < 1.0 else 0.12)
	t.set_meta(&"press_tw", tw)


static func _press_reset(t: Control) -> void:
	if not is_instance_valid(t):
		return
	var old: Variant = t.get_meta(&"press_tw") if t.has_meta(&"press_tw") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	t.scale = Vector2.ONE


## Garante que `root` caiba em `max_w`: textos de uma linha que empurram a largura mínima
## além da tela passam a cortar com "…" (o texto inteiro fica na dica). Sem isso a tela
## inteira ficava mais larga que o celular e parecia "com zoom".
static func fit_width(root: Control, max_w: float) -> void:
	var last := INF
	var stalls := 0
	for _i in 24:
		var need := layout_need(root)
		if need <= max_w + 0.5:
			return
		# 3.44: se três cortes seguidos não diminuíram a largura, quem está largo não é texto. Parar aqui
		# evita sair cortando rótulos e quebrando botões da tela inteira à toa (era o "espaço em
		# branco" no cartão Como luta: o botão Todos os atributos virava uma coluna sem letra).
		if need >= last - 0.5:
			stalls += 1
			if stalls >= 3:
				return
		else:
			stalls = 0
		last = need
		var worst: Control = null
		var worst_w := 0.0
		for n in root.find_children("*", "", true, false):
			if not (n is Label or n is Button) or not (n as Control).is_visible_in_tree():
				continue
			if n is Label:
				var l := n as Label
				if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
					continue
			else:
				var b := n as Button
				# Numa FlowContainer eles precisam do tamanho natural
				if b.clip_text or b.text == "" or b.autowrap_mode != TextServer.AUTOWRAP_OFF or b.get_parent() is FlowContainer:
					continue
			var w := (n as Control).get_combined_minimum_size().x
			if w > worst_w:
				worst_w = w
				worst = n
		if worst == null:
			return
		if worst is Button and not (worst.get_parent() is HBoxContainer):
			# Botão sozinho numa coluna: o texto quebra em linhas, ocupando a largura da coluna
			# (encolhido no começo, ele ficava com uma letra por linha).
			(worst as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(worst as Button).size_flags_horizontal = Control.SIZE_FILL
			continue
		if worst is Button:
			# Todos os botões da linha encolhem juntos (as abas continuam do mesmo tamanho)
			for sib in worst.get_parent().get_children():
				if sib is Button and (sib as Button).text != "":
					shrink_button(sib)
			continue
		var wl := worst as Label
		wl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wl.custom_minimum_size.x = minf(worst_w, max_w * 0.22)
		if wl.tooltip_text == "":
			wl.tooltip_text = wl.text


## Largura mínima que o conteúdo de `root` exige. Uma tela é um Control simples (não um
## container): o mínimo dela é 0 e quem cresce são os filhos ancorados (Body), então medimos eles.
static func layout_need(root: Control) -> float:
	var need := root.get_combined_minimum_size().x
	if root is Container:
		return need
	for ch in root.get_children():
		if ch is Control and (ch as Control).visible and not (ch as Control).top_level:
			need = maxf(need, (ch as Control).get_combined_minimum_size().x)
	return need


## Botão de linha que pode encolher (texto com "…") em vez de alargar a tela.
static func shrink_button(b: Button) -> void:
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if b.tooltip_text == "":
		b.tooltip_text = b.text


static var _switches_done := false


## Chaves de ligar e desligar (CheckButton) com desenho próprio: a desligada do Godot quase some
## no fundo escuro dos cartões. As texturas são feitas uma vez, com o triplo do tamanho, e
## entram no tema do projeto.
static func install_switches() -> void:
	if _switches_done:
		return
	_switches_done = true
	var th := ThemeDB.get_project_theme()
	if th == null:
		return
	# Um par para o tema claro (o do projeto) e outro para o escuro.
	for pair: Array in [[th, false], [Autoloads.dark_theme(), true]]:
		var t: Theme = pair[0]
		if t == null:
			continue
		for dis: bool in [false, true]:
			var suffix := "_disabled" if dis else ""
			var on := _switch_texture(true, dis, pair[1])
			var off := _switch_texture(false, dis, pair[1])
			for mirrored: String in ["", "_mirrored"]:
				t.set_icon("checked" + suffix + mirrored, "CheckButton", on)
				t.set_icon("unchecked" + suffix + mirrored, "CheckButton", off)


static func _switch_texture(on: bool, disabled: bool, dark: bool = false) -> Texture2D:
	var a := "0.45" if disabled else "1"
	var svg := ""
	if dark and not on:
		svg = "<svg xmlns='http://www.w3.org/2000/svg' width='60' height='34' viewBox='0 0 60 34' opacity='%s'><rect x='1.5' y='1.5' width='57' height='31' rx='15.5' fill='#2E2E2E' stroke='#6E6E6E' stroke-width='3'/><circle cx='17' cy='17' r='10' fill='#C4C4C4'/></svg>" % a
	# Ligado é a chapa vermelha com o pino branco; desligado, cinza (claro ou escuro).
	elif on:
		svg = "<svg xmlns='http://www.w3.org/2000/svg' width='60' height='34' viewBox='0 0 60 34' opacity='%s'><rect x='0' y='0' width='60' height='34' rx='17' fill='#D20A0A'/><circle cx='43' cy='17' r='12' fill='#FFFFFF'/></svg>" % a
	else:
		svg = "<svg xmlns='http://www.w3.org/2000/svg' width='60' height='34' viewBox='0 0 60 34' opacity='%s'><rect x='1.5' y='1.5' width='57' height='31' rx='15.5' fill='#E4E4E4' stroke='#B5B5B5' stroke-width='3'/><circle cx='17' cy='17' r='10' fill='#FFFFFF' stroke='#B5B5B5' stroke-width='2'/></svg>" % a
	var img := Image.new()
	if img.load_svg_from_string(svg, 3.0) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(60, 34))
	return tex


static func hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", sep)
	return h


static func vbox(sep: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", sep)
	return v


## Card com um VBox interno. Retorna o VBox (o card é o pai).
static func card(variation: String = "Card", sep: int = 10) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	var v := vbox(sep)
	p.add_child(v)
	return v


static func card_panel(v: VBoxContainer) -> PanelContainer:
	return v.get_parent() as PanelContainer


## Cor de fundo da faixa preta em montagem (o contorno de um texto sobre uma figura usa ela).
static var ink_bg := UIColors.INK


## Bloco de peso da tela (a luta da noite, a próxima luta, a capa do Combate, o topo da ficha):
## faixa preta, lisa, com o conteúdo montado na paleta escura. `build` recebe a
## coluna e a enche; a paleta volta a ser a de antes no fim. No modo escuro dos menus é a mesma
## faixa, em preto puro sobre o fundo quase preto.
static func ink_card(build: Callable, sep: int = 10) -> PanelContainer:
	var was_light := UIColors.light
	if was_light:
		UIColors.set_dark(true)
	var v := card("InkBand", sep)
	var p := card_panel(v)
	if was_light:
		p.theme = Autoloads.dark_theme()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK if was_light else Color("#000000")
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 18
	sb.content_margin_bottom = 20
	# 3.44: canto reto (o chanfro da 3.35 saiu de todos os blocos).
	p.add_theme_stylebox_override(&"panel", sb)
	ink_bg = sb.bg_color
	build.call(v)
	if was_light:
		UIColors.set_dark(false)
	return p


## 3.36: a tela do alambrado e o brilho vermelho por cima da faixa preta (ver tools/fundos.py). A
## camada é transparente, então a cor da faixa continua a do tema; o canto cortado de cima à direita
## (`cut`) fica de fora. A imagem cobre a faixa inteira presa no canto de cima à direita, onde está a
## luz, sem esticar.
const JAULA := "res://assets/ui/fundo_jaula.png"
const ARENA := "res://assets/ui/fundo_arena.png"


static func backdrop(panel: Control, path: String, cut: float = 0.0, anchor := Vector2(1, 0)) -> void:
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	if tex == null:
		return
	panel.draw.connect(func() -> void:
		var s := panel.size
		if s.x < 2.0 or s.y < 2.0:
			return
		var ts := tex.get_size()
		var k := maxf(s.x / ts.x, s.y / ts.y)
		var vis := Vector2(s.x / k / ts.x, s.y / k / ts.y)
		var o := Vector2((1.0 - vis.x) * anchor.x, (1.0 - vis.y) * anchor.y)
		var c := minf(cut, minf(s.x, s.y) * 0.5)
		var pts := PackedVector2Array([Vector2.ZERO, Vector2(s.x - c, 0), Vector2(s.x, c), s, Vector2(0, s.y)])
		var uvs := PackedVector2Array()
		for q: Vector2 in pts:
			uvs.append(o + Vector2(q.x / s.x * vis.x, q.y / s.y * vis.y))
		panel.draw_colored_polygon(pts, Color.WHITE, uvs, tex))


## Faixa preta inteira tocável (o campeão do ranking, a última luta): o conteúdo não pega toque e
## um botão transparente por cima de tudo chama `cb`, como numa linha de lista.
static func ink_link(build: Callable, cb: Callable, sep: int = 10) -> PanelContainer:
	var band := ink_card(build, sep)
	_ignore_mouse(band)
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.focus_mode = Control.FOCUS_ALL
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_meta("row_overlay", true)
	tap.pressed.connect(func():
		Sfx.click()
		cb.call())
	attach_row_overlay(band, tap)
	return band


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func gap(px: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Lista comprida montada aos poucos: as primeiras linhas na hora e o resto em blocos nos
## quadros seguintes. A tela abre logo e a rolagem já funciona enquanto o fim da lista chega.
## `make` recebe o índice e devolve a linha.
## Caixa de lista que vira grade em tela larga (PC e tablet): uma coluna no celular, `max_cols`
## quando o conteúdo tem largura para isso. As linhas entram na ordem de leitura e esticam sozinhas.
static func list_box(width: float, sep: int, max_cols: int = 2) -> Container:
	var cols := UILayout.columns_for(width, max_cols)
	if cols <= 1:
		return vbox(sep)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", maxi(sep, UITokens.S2))
	grid.add_theme_constant_override(&"v_separation", sep)
	grid.child_entered_tree.connect(func(n: Node):
		if n is Control:
			(n as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	return grid


static func fill_rows(parent: Node, count: int, make: Callable, first: int = 12, chunk: int = 8) -> void:
	for i in mini(count, first):
		parent.add_child(make.call(i))
	if count > first:
		_fill_more(parent, count, make, first, chunk)


static func _fill_more(parent: Node, count: int, make: Callable, from: int, chunk: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var i := from
	while i < count:
		await tree.process_frame
		if not is_instance_valid(parent) or parent.is_queued_for_deletion():
			return
		for k in chunk:
			if i >= count:
				break
			parent.add_child(make.call(i))
			i += 1


static func flag(code: String, w: int) -> FlagView:
	var v := FlagView.new()
	v.custom_minimum_size = Vector2(w, roundi(w / 1.5))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.code = code
	return v


static func bar(value: float, max_value: float, color: Color, h: int = 10) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.max_value = max_value
	pb.value = value
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, h)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	pb.add_theme_stylebox_override(&"fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = UIColors.SURFACE_3
	pb.add_theme_stylebox_override(&"background", bg)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pb


## Uma nota de 0 a 100, impressa: o trilho cinza e a parte cheia na cor do texto.
static func meter(v: float, h: int = 10) -> MeterBar:
	var c := MeterBar.new()
	c.custom_minimum_size.y = h
	c.value = v
	return c


## Título de grupo dentro de um bloco.
static func section(text: String) -> Label:
	return label(text, "H3")


static func separator() -> HSeparator:
	var s := HSeparator.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Bloco "valor grande + legenda pequena".
static func stat(value: String, caption: String, color: Color = UIColors.TEXT) -> VBoxContainer:
	var v := vbox(0)
	var l := label(value, "Stat")
	l.add_theme_color_override(&"font_color", UIColors.ink(color))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var c := label(caption, "Caps")
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(l)
	v.add_child(c)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func icon_rect(name: String, px: int, tint: Color = Color(0, 0, 0, 0)) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	# Sem cor definida, o ícone acompanha a cor do texto (branco no escuro, grafite no claro).
	t.modulate = tint if tint.a > 0.0 else UIColors.TEXT
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Linha "rótulo ........ valor".
static func kv(key: String, value: String, value_color: Color = UIColors.TEXT) -> HBoxContainer:
	var h := hbox(10)
	h.custom_minimum_size.y = 44
	var k := label(key, "Muted")
	h.add_child(k)
	# Número curto vai na letra de placar (3.36); frase continua na letra de leitura.
	var v := label(value, "Value" if value.length() <= 26 else "")
	v.add_theme_color_override(&"font_color", UIColors.ink(value_color))
	if value.length() > 26:
		# Valor longo quebra em linhas à direita em vez de alargar a tela.
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	elif key.length() > 30:
		# Nome longo também quebra, senão a coluna estreita do celular deitado passa por cima da vizinha.
		k.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		h.add_child(leader())
	h.add_child(v)
	return h


## Os pontinhos de programa impresso que levam o olho do nome ao valor.
static func leader() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tint := Color(UIColors.DIM, 0.5)
	c.draw.connect(func():
		var y := roundf(c.size.y * 0.5) + 6.0
		var x := c.size.x - 2.0
		while x >= 0.0:
			c.draw_rect(Rect2(roundf(x), y, 2.0, 2.0), tint)
			x -= 9.0)
	return c


static func margin(child: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override(&"margin_left", l)
	m.add_theme_constant_override(&"margin_top", t)
	m.add_theme_constant_override(&"margin_right", r)
	m.add_theme_constant_override(&"margin_bottom", b)
	m.add_child(child)
	return m


## Linha clicável que se ajusta ao conteúdo: painel + botão transparente por cima.
## toggle=true mantém o destaque de selecionado (use set_row_selected).
static func tap_row(inner: Control, cb: Callable, panel_variation: String = "RowPanel", toggle: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = panel_variation
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(inner)
	p.add_child(inner)
	var b := Button.new()
	b.theme_type_variation = "RowOverlay"
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.toggle_mode = toggle
	b.name = "Tap"
	b.set_meta("row_overlay", true)
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.click()
			cb.call())
	attach_row_overlay(p,b)
	return p


## Neutral selection behind content, aligned to the complete row including padding.
static func attach_row_overlay(p: PanelContainer, b: Button) -> void:
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(overlay)
	overlay.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var panel_ref: WeakRef = weakref(p)
	var overlay_ref: WeakRef = weakref(overlay)
	var button_ref: WeakRef = weakref(b)
	var fit := func():
		var panel: Control = panel_ref.get_ref()
		var layer: Control = overlay_ref.get_ref()
		var button: Control = button_ref.get_ref()
		if panel == null or layer == null or button == null: return
		button.position = -layer.position
		button.size = panel.size
	p.resized.connect(fit)
	overlay.resized.connect(fit)
	p.move_child(overlay,0)


static func set_row_selected(row: PanelContainer, selected: bool) -> void:
	var b := row.find_child("Tap", true, false) as Button
	if b != null:
		b.set_pressed_no_signal(selected)


static func _ignore_mouse(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)


## Estado do atleta, contrato e traço: o mesmo verde/vermelho chapado da forma V/D.
## Não usar para fase de evento, seleção, corner ou identificação de cinturão.
static func status_pill(text: String, positive: bool, font_size: int = 18) -> PanelContainer:
	return _flat_status_pill(text, UIColors.L_GREEN if positive else UIColors.L_LOSS, font_size)


## Informação neutra continua neutra; só benefício/alerta usa verde/vermelho.
static func state_pill(text: String, color: Color, font_size: int = 18) -> PanelContainer:
	if color in [UIColors.GREEN, UIColors.L_GREEN, UIColors.D_GREEN]:
		return status_pill(text, true, font_size)
	if color in [UIColors.RED, UIColors.ORANGE, UIColors.L_LOSS, UIColors.D_RED]:
		return status_pill(text, false, font_size)
	return _flat_status_pill(text, UIColors.L_DIM, font_size)


static func _flat_status_pill(text: String, fill: Color, font_size: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "StatusPill"
	p.set_meta(&"cage_status_pill", true)
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	p.add_theme_stylebox_override(&"panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, "Chip")
	l.uppercase = true
	l.add_theme_color_override(&"font_color", Color.WHITE)
	l.add_theme_font_size_override(&"font_size", maxi(font_size, 17))
	p.add_child(l)
	return p


## Mapeamento apenas visual. Nenhum efeito, valor ou traço do lutador é alterado.
static func trait_pill(key: String, font_size: int = 18) -> PanelContainer:
	var adverse := key in ["preguicoso", "encrenqueiro", "nervoso", "mercenario", "festeiro"]
	var benefit := key in ["humilde", "disciplinado", "frio", "guerreiro", "estrategista", "leal", "lider"]
	return state_pill(Persona.name_of(key), UIColors.RED if adverse else (UIColors.GREEN if benefit else UIColors.MUTED), font_size)


static var _pill_boxes: Dictionary = {}


## Estado escrito na cor dele ("Disponível", "Lesionado", o humor). Sem cápsula tingida atrás: a cor já
## diz o estado e o fundo só somava mais uma caixa na linha.
static func pill(text: String, color: Color, font_size: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	if not _pill_boxes.has("nu"):
		_pill_boxes["nu"] = StyleBoxEmpty.new()
	p.add_theme_stylebox_override(&"panel", _pill_boxes["nu"])
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, "Chip")
	l.add_theme_color_override(&"font_color", UIColors.readable_on(color, [UIColors.SURFACE_2], 4.5))
	l.add_theme_font_size_override(&"font_size", maxi(font_size, 18))
	p.add_child(l)
	return p


## "Agora" (Hoje, Ao vivo): um pedaço da fita vermelha, a mesma que marca onde a pessoa está no menu.
static func live_tag(text: String, font_size: int = 17) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", TapeBox.make(UIColors.L_RED, 11, 2, 4.0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, "Caps")
	l.add_theme_color_override(&"font_color", Color.WHITE)
	l.add_theme_font_size_override(&"font_size", maxi(font_size, 17))
	l.add_theme_font_override(&"font", Fonts.cut(760, 84))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


## Número em destaque num quadrinho tingido (o nível do lutador, a nota, a posição).
static func badge(text: String, color: Color, font_size: int = 24, min_w: int = 52) -> PanelContainer:
	var p := PanelContainer.new()
	var key := "b" + color.to_html(false)
	if not _pill_boxes.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = Color(color, 0.0)
		box.content_margin_left = 8
		box.content_margin_right = 8
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		box.anti_aliasing = true
		_pill_boxes[key] = box
	p.add_theme_stylebox_override(&"panel", _pill_boxes[key])
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = min_w
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, "Stat")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_color_override(&"font_color", UIColors.readable_on(color, [UIColors.SURFACE_2], 4.5))
	l.add_theme_font_size_override(&"font_size", roundi(font_size * 1.3))
	p.add_child(l)
	return p


## Container que quebra linha automaticamente (para listas de etiquetas).
static func flow(sep: int = 8) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override(&"h_separation", sep)
	f.add_theme_constant_override(&"v_separation", sep)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Na linha que quebra, botão (chip de filtro) fica com o texto inteiro e desce para a linha de
	# baixo; cortado com reticências ("Próx. ...", "Com m") ele sumia no celular.
	f.child_entered_tree.connect(func(n: Node):
		if n is Button:
			(n as Button).clip_text = false
			(n as Button).text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING)
	return f


# --- Sistema de design: componentes compostos -------------------------------------------

## Linha de apoio acima de um título ("Próxima luta"). 4.63: letra normal e neutra. O rótulo miúdo em
## caixa alta, espaçado e vermelho saiu do jogo inteiro: era o sinal mais claro de tela de modelo pronto.
static func eyebrow(text: String, color: Color = Color(0, 0, 0, 0)) -> Label:
	return _support(text, "Eyebrow", color)


static func kicker(text: String, color: Color = Color(0, 0, 0, 0)) -> Label:
	return _support(text, "Kicker", color)


static func _support(text: String, variation: String, color: Color) -> Label:
	var l := label(text, variation)
	if color.a > 0.0 and not is_house_red(color):
		l.add_theme_color_override(&"font_color", color)
	return l


## O vermelho da casa é da fita: marca a ação e onde a pessoa está. Num texto ele só vale como perda.
static func is_house_red(c: Color) -> bool:
	for r: Color in [UIColors.ACCENT, UIColors.INK_ACCENT, UIColors.L_RED, UIColors.D_ACCENT]:
		if Color(c, 1.0).is_equal_approx(r):
			return true
	return false


## Cabeçalho de seção com título e ação opcional à direita.
static func section_header(text: String, action: String = "", cb: Callable = Callable()) -> HBoxContainer:
	var h := hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.custom_minimum_size.y = 46
	var l := label(text, "Section")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	if action != "" and cb.is_valid():
		var b := Button.new()
		b.theme_type_variation = "TextButton"
		b.text = action
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func():
			Sfx.click()
			cb.call())
		h.add_child(b)
	return h


## Abas de uma tela: `items` = [[chave, texto], ...]; `cb` recebe a chave escolhida.
## Todas com a mesma largura, sublinhado na cor do clube na aba ativa.
static func tabs(items: Array, selected: String, cb: Callable) -> HBoxContainer:
	var h := hbox(0)
	var g := ButtonGroup.new()
	var made := {}
	for it: Array in items:
		var b := _tab_button(it, selected, g, cb)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Largura proporcional ao texto (+ respiro): "Histórico" não corta para "Lista" caber.
		b.size_flags_stretch_ratio = float(b.text.length() + 3)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		made[String(it[0])] = b
		h.add_child(b)
	TabStreak.wire(h, h, made, selected)
	return h


static func _tab_button(it: Array, selected: String, g: ButtonGroup, cb: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = "TabButton"
	b.text = I18n.t(String(it[1])).to_upper()
	b.toggle_mode = true
	b.button_group = g
	b.button_pressed = String(it[0]) == selected
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = UITokens.H_TAB if not UILayout.is_short() else 60
	var key: String = it[0]
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		cb.call(key))
	return b


## Seletor compacto: as opções dividem uma trilha só e a escolhida é a chapa cheia, com o traço
## vermelho. É filtro ou ajuste; as seções de uma tela são `tabs` (ver BaseScreen.sections).
static func segment(items: Array, selected: String, cb: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Segment"
	var h := hbox(2)
	var g := ButtonGroup.new()
	var made := {}
	for it: Array in items:
		var b := Button.new()
		b.theme_type_variation = "SegmentButton"
		b.text = I18n.t(String(it[1])).to_upper()
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = String(it[0]) == selected
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size.y = segment_height()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Rótulo bem mais longo que os outros ganha um pouco mais de largura ("Instantâneo" cortava
		# no tablet em duas colunas); os curtos continuam do mesmo tamanho entre si.
		b.size_flags_stretch_ratio = maxf(7.0, b.text.length()) / 7.0
		b.clip_text = true
		var key: String = it[0]
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			cb.call(key))
		made[key] = b
		h.add_child(b)
	p.add_child(h)
	TabStreak.wire(p, h, made, selected)
	return p


## Um ajuste por linha: o nome à esquerda e as opções à direita, no lugar de um título de seção
## com as opções embaixo.
static func setting(title: String, control: Control) -> HBoxContainer:
	var row := hbox(UITokens.S2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := fit_font(label(title, "H3"), 17)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 0.42
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


## Dedo no celular em pé e no tablet; no celular deitado e no PC a altura vale mais.
static func segment_height() -> int:
	return 48 if UILayout.is_short() or OS.has_feature("cage_pc") else 58


## Linha de menu: o nome em letra de cartaz e, embaixo, o que está valendo. A linha inteira é o toque,
## então não leva seta; o ícone só fica onde ele diz algo que o nome não diz (`icon_name` vazio = sem ícone).
static func menu_row(_icon_name: String, title: String, subtitle: String, cb: Callable, trailing: Control = null) -> PanelContainer:
	var h := hbox(16)
	var tv := vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := NamePlate.of(I18n.t(title), 25 if AppSettings.only_3d() else 28, 92.0)
	tv.add_child(t)
	if subtitle != "":
		var s := label(subtitle, "Meta")
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(s)
	h.add_child(tv)
	if trailing != null:
		trailing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(trailing)
	var row := tap_row(h, cb)
	row.custom_minimum_size.y = UITokens.H_ROW
	var tap := row.find_child("Tap", true, false) as Button
	t.watch(tap)
	tap.accessibility_name = I18n.t(title)
	if subtitle != "":
		tap.accessibility_description = I18n.t(subtitle)
	return row


## Atalho de duas colunas: o nome em letra de cartaz e uma linha de apoio, sob o fio grosso do programa.
static func shortcut_tile(_icon_name: String, title: String, subtitle: String, cb: Callable) -> PanelContainer:
	var v := vbox(2)
	var t := label(title, "H2")
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var s := label(subtitle if subtitle != "" else " ", "Meta")
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(s)
	var tile := tap_row(v, cb, "Card")
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tap := tile.find_child("Tap", true, false) as Button
	if tap != null:
		tap.accessibility_name = I18n.t(title)
		if subtitle != "":
			tap.accessibility_description = I18n.t(subtitle)
	return tile


## Grade de atalhos, dois por linha.
static func shortcut_grid(tiles: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override(&"h_separation", UITokens.S1)
	g.add_theme_constant_override(&"v_separation", UITokens.S1)
	for t: Control in tiles:
		g.add_child(t)
	return g


## Ícone de linha de menu. 3.44: solto e na cor do texto, sem o ladrilho chanfrado cinza nem o
## vermelho (ícone vermelho em quadradinho em toda linha era a cara de modelo pronto). O
## espaço continua o mesmo, para os títulos das linhas ficarem alinhados.
static func icon_tile(icon_name: String, px: int = 52, tint: Color = Color(0, 0, 0, 0)) -> Control:
	var t := Control.new()
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := icon_rect(icon_name, 0, tint if tint.a > 0.0 else UIColors.TEXT)
	ic.custom_minimum_size = Vector2.ZERO
	t.add_child(ic)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	var inset := px * 0.2
	ic.offset_left = inset
	ic.offset_top = inset
	ic.offset_right = -inset
	ic.offset_bottom = -inset
	return t


## Botão "?" que abre uma folha com a explicação. A regra sai do meio da tela e fica a um toque.
static func help(title: String, body: String) -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.text = "?"
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override(&"font_color", UIColors.DIM)
	b.add_theme_font_size_override(&"font_size", 24)
	b.tooltip_text = I18n.t(title)
	b.accessibility_name = I18n.t(title)
	b.pressed.connect(func():
		Sfx.click()
		var v := vbox(UITokens.S2)
		v.custom_minimum_size.x = 540
		v.add_child(label(title, "Section"))
		v.add_child(label(body, "Small", true))
		# UIKit também compila nas ferramentas sem os autoloads: chama o UIManager pelo nó.
		var um := b.get_node_or_null(^"/root/UIManager")
		if um != null:
			um.call(&"show_modal", v, true))
	return b


## Grupo de linhas de menu dentro de um único cartão, separadas por filetes.
static func menu_group(rows: Array) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	var v := vbox(0)
	for i in rows.size():
		var r: PanelContainer = rows[i]
		var clear := StyleBoxEmpty.new()
		clear.content_margin_left = 0
		clear.content_margin_right = 4
		clear.content_margin_top = 8
		clear.content_margin_bottom = 8
		r.add_theme_stylebox_override(&"panel", clear)
		if i > 0:
			var line := ColorRect.new()
			line.color = UITokens.HAIRLINE if not UIColors.light else UIColors.LINE
			line.custom_minimum_size.y = 1
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(line)
		v.add_child(r)
	p.add_child(v)
	return p


static func stat_tile(value: String, caption: String, color: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	var box := StyleBoxEmpty.new()
	box.set_content_margin_all(4)
	p.add_theme_stylebox_override(&"panel", box)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := vbox(2)
	var l := label(value, "Stat")
	l.add_theme_color_override(&"font_color", UIColors.ink(color) if color.a > 0.0 else UIColors.TEXT)
	v.add_child(fit_font(l, 20))
	var c := label(caption, "Caps")
	c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(c)
	p.add_child(v)
	return p


## Bloco de data do calendário do site: dia na cor da casa, mês e ano. `on_ink` é para a faixa preta.
## 3.36: data no formato do site do UFC ("13.12.26").
static func date_dots(week: int) -> String:
	var d := GameWorld.date_of(week, 5)
	return "%02d.%02d.%02d" % [int(d["day"]), int(d["month"]), int(d["year"]) % 100]


static func date_block(week: int, on_ink: bool = false, accent: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var d := GameWorld.date_of(week, 5)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(68, 0)
	var sb := StyleBoxFlat.new()
	if on_ink:
		sb.bg_color = Color(0, 0, 0, 0)
	else:
		sb.bg_color = UIColors.INK if UIColors.light else UIColors.SURFACE_3
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override(&"panel", sb)
	var v := vbox(-6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var day_ink := (UIColors.ON_INK if on_ink or UIColors.light else UIColors.TEXT) if accent.a <= 0.0 or is_house_red(accent) else accent
	var day := label(str(int(d["day"])), "Section")
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day.add_theme_color_override(&"font_color", day_ink)
	day.add_theme_font_size_override(&"font_size", 30)
	var mon := label(Fmt.month(int(d["month"])).to_upper(), "Caps")
	mon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ink_text := on_ink or UIColors.light
	mon.add_theme_color_override(&"font_color", UIColors.ON_INK if ink_text else UIColors.TEXT)
	var yr := label(str(int(d["year"])), "Caps")
	yr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	yr.add_theme_color_override(&"font_color", UIColors.ON_INK_MUTED if ink_text else UIColors.MUTED)
	v.add_child(day)
	v.add_child(mon)
	v.add_child(yr)
	p.add_child(v)
	return p


## Linha de agenda: data à esquerda, nome da noite e o detalhe. Usada nas listas de eventos.
static func agenda_row(week: int, title: String, subtitle: String, cb: Callable, faces: Control = null) -> PanelContainer:
	var h := hbox(12)
	h.add_child(date_block(week))
	if faces != null:
		faces.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(faces)
	var tv := vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := label(title, "H3")
	t.uppercase = true
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(fit_font(t, 16))
	if subtitle != "":
		var s := label(subtitle, "Small")
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(s)
	h.add_child(tv)
	var row := tap_row(h, cb)
	row.custom_minimum_size.y = 84
	var tap := row.find_child("Tap", true, false) as Button
	tap.accessibility_name = title
	if subtitle != "":
		tap.accessibility_description = subtitle
	return row


static func scroll_tabs(items: Array, selected: String, cb: Callable) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := hbox(0)
	var g := ButtonGroup.new()
	var sel: Button = null
	var made := {}
	for it: Array in items:
		var b := _tab_button(it, selected, g, cb)
		made[String(it[0])] = b
		h.add_child(b)
		sc.custom_minimum_size.y = b.custom_minimum_size.y
		if b.button_pressed:
			sel = b
	TabStreak.wire(h, h, made, selected)
	# O filete de baixo segue até a borda mesmo quando as abas não ocupam a largura toda.
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tail := Button.new()
	tail.theme_type_variation = "TabButton"
	tail.disabled = true
	tail.focus_mode = Control.FOCUS_NONE
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tail.custom_minimum_size = Vector2(0, sc.custom_minimum_size.y)
	h.add_child(tail)
	sc.add_child(h)
	if sel != null:
		# A aba ativa fica visível mesmo quando está no fim da lista.
		sel.ready.connect(func(): sc.ensure_control_visible.call_deferred(sel), CONNECT_ONE_SHOT)
	return sc


## Responsivo: coloca os cartões em `c` numa coluna (celular em retrato) ou distribui em
## colunas lado a lado (paisagem, tablet), sempre equilibrando a altura das colunas.
## `pinned` = quantos dos primeiros cartões ocupam a largura toda (o destaque da tela).
static func columns(c: Container, cards: Array, width: float, max_cols: int = 3, pinned: int = 0) -> void:
	# Nunca mais colunas que cartões (uma coluna vazia só estreitaria as outras)
	var n := mini(UILayout.columns_for(width, max_cols), maxi(1, cards.size() - pinned))
	var i := 0
	while i < mini(pinned, cards.size()):
		c.add_child(cards[i])
		i += 1
	if n <= 1:
		for k in range(i, cards.size()):
			c.add_child(cards[k])
		return
	var row := hbox(UITokens.S4)
	row.set_meta(&"columns", true)
	var cols: Array = []
	var load: Array = []
	for _k in n:
		var v := vbox(UITokens.S4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = 1.0
		row.add_child(v)
		cols.append(v)
		load.append(0.0)
	for k in range(i, cards.size()):
		var card: Control = cards[k]
		var best := 0
		for j in n:
			if load[j] < load[best] - 0.5:
				best = j
		(cols[best] as VBoxContainer).add_child(card)
		load[best] += _weight(card)
	c.add_child(row)


## Altura estimada de um cartão antes do layout (textos quebrados ainda não têm largura).
static func _weight(n: Node) -> float:
	var h := 40.0
	for ch in n.find_children("*", "", true, false):
		if ch is Label:
			h += 30.0 if (ch as Label).autowrap_mode == TextServer.AUTOWRAP_OFF else 48.0
		elif ch is Button:
			h += 60.0
		elif ch is Control and not (ch is Container) and (ch as Control).custom_minimum_size.y > 0:
			h += (ch as Control).custom_minimum_size.y * 0.6
	return h


static var _sized_icons: Dictionary = {}


## Ícone redimensionado para `px` (campos de texto e outros lugares que desenham a textura no
## tamanho original, sem escala).
static func icon_sized(name: String, px: int) -> Texture2D:
	var key := "%s@%d" % [name, px]
	if not _sized_icons.has(key):
		var tex := icon(name)
		if tex == null:
			return null
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
		_sized_icons[key] = ImageTexture.create_from_image(img)
	return _sized_icons[key]


## Grade de ladrilhos de número: 2 por linha no celular em retrato, todos lado a lado em
## telas largas.
static func stat_grid(tiles: Array, width: float) -> GridContainer:
	var g := GridContainer.new()
	g.columns = tiles.size() if UILayout.columns_for(width) > 1 or tiles.size() <= 3 else 2
	g.add_theme_constant_override(&"h_separation", 10)
	g.add_theme_constant_override(&"v_separation", 10)
	for t: Control in tiles:
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(t)
	return g


## Ação com uma linha de explicação. A escolhida ou recomendada ganha o fio cheio (`highlight`).
static func action_tile(_icon_name: String, title: String, subtitle: String, cb: Callable, highlight: bool = false) -> PanelContainer:
	var v := vbox(6)
	var t := label(title, "H2")
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	if subtitle != "":
		var s := label(subtitle, "Small", true)
		v.add_child(s)
	var row := tap_row(v, cb, "CardHighlight" if highlight else "Card")
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 112
	return row


## Estado vazio: ícone num círculo, título, explicação e (opcional) um botão para resolver.
static func empty_state(_icon_name: String, title: String, body: String, action: String = "", cb: Callable = Callable()) -> PanelContainer:
	return state_block("empty", title, body, action, cb)


## Estados de uma área da tela: "empty" (nada ainda), "error" (algo falhou) e "loading".
## Texto alinhado à esquerda, direto, sem ilustração. A ação, quando há, é um botão comum.
static func state_block(kind: String, title: String, body: String = "", action: String = "", cb: Callable = Callable()) -> PanelContainer:
	var p := PanelContainer.new()
	var sbx := StyleBoxEmpty.new()
	sbx.content_margin_top = 24
	sbx.content_margin_bottom = 24
	p.add_theme_stylebox_override(&"panel", sbx)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := vbox(8)
	var t := label(title, "H3", true)
	if kind == "error":
		t.add_theme_color_override(&"font_color", UIColors.RED)
	elif kind == "loading":
		t.add_theme_color_override(&"font_color", UIColors.MUTED)
	v.add_child(t)
	if body != "":
		v.add_child(label(body, "Muted", true))
	if action != "" and cb.is_valid():
		var btn := button(action, "GhostButton", cb)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(btn)
	p.add_child(v)
	return p


## Grade de ladrilhos com colunas fixas (2 no celular, mais em telas largas).
static func tile_grid(tiles: Array, cols: int = 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override(&"h_separation", UITokens.S3)
	g.add_theme_constant_override(&"v_separation", UITokens.S3)
	for t: Control in tiles:
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(t)
	return g


## Opções que merecem explicação (foco de treino, setor de captação...): uma linha para cada, com o nome e o que
## ela faz; a escolhida leva a fita. `items` = [[chave, título, subtítulo], ...].
## help_on_pick: a explicação só aparece na opção escolhida (listas longas ficam enxutas).
static func option_grid(items: Array, selected: String, cb: Callable, cols: int = 2, _check: bool = true, help_on_pick: bool = false) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", UITokens.S4)
	grid.add_theme_constant_override(&"v_separation", 0)
	for it: Array in items:
		var key := String(it[0])
		var on := key == selected
		var v := vbox(2)
		var t := label(String(it[1]), "H3")
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if on:
			# A escolhida leva a fita branca sob o nome, como em qualquer seletor do jogo.
			t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			t.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			t.add_theme_stylebox_override(&"normal", TapeBox.make(UIColors.TEXT, 12, 3, 5.0))
			t.add_theme_color_override(&"font_color", UIColors.BG)
		v.add_child(t)
		if it.size() > 2 and String(it[2]) != "" and (on or not help_on_pick):
			v.add_child(label(String(it[2]), "Small", true))
		var tile := tap_row(v, func(): cb.call(key), "CardFlat")
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(tile.find_child("Tap", true, false) as Button).accessibility_name = I18n.t(String(it[1]))
		grid.add_child(tile)
	return grid


## Um bloco pronto vira folha: sai o fio de cima e o título cresce.
static func as_sheet(panel: Control) -> Control:
	var first := panel if panel is PanelContainer or panel.get_child_count() == 0 else panel.get_child(0) as Control
	if first is PanelContainer:
		first.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	for l: Label in panel.find_children("*", "Label", true, false):
		if l.theme_type_variation == &"Section":
			l.theme_type_variation = &"Title"
			break
	panel.custom_minimum_size.x = maxf(panel.custom_minimum_size.x, 560.0)
	return panel


## Linha de comparação entre dois lados (estatísticas de jogo): valores nas pontas, o nome no
## meio e uma barra dividida na proporção, com o lado maior em destaque.
static func versus_row(caption: String, a_text: String, b_text: String, a_val: float, b_val: float) -> VBoxContainer:
	var v := vbox(4)
	var r := hbox(8)
	var total := a_val + b_val
	var a_win := a_val > b_val
	var b_win := b_val > a_val
	var a := label(a_text, "H3")
	a.custom_minimum_size.x = 90
	if a_win:
		a.add_theme_color_override(&"font_color", UIColors.ACCENT)
	r.add_child(a)
	var n := label(caption, "Caps")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(n)
	var b := label(b_text, "H3")
	b.custom_minimum_size.x = 90
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if b_win:
		b.add_theme_color_override(&"font_color", UIColors.ACCENT)
	r.add_child(b)
	v.add_child(r)
	var bars := hbox(4)
	var left := ColorRect.new()
	left.color = UIColors.ACCENT if a_win else UIColors.SURFACE_3
	left.custom_minimum_size.y = 6
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = maxf(0.05, a_val / total) if total > 0.0 else 1.0
	var right := ColorRect.new()
	right.color = UIColors.ACCENT if b_win else UIColors.SURFACE_3
	right.custom_minimum_size.y = 6
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = maxf(0.05, b_val / total) if total > 0.0 else 1.0
	bars.add_child(left)
	bars.add_child(right)
	v.add_child(bars)
	return v
