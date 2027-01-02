class_name BaseScreen
extends Control
## Base de todas as telas. Cada tela declara como quer a barra superior e a navegação, e
## reconstrói seu conteúdo em refresh() a partir do GameWorld. O esqueleto (Body › Scroll ›
## Margin › Content e o rodapé fixo) é montado aqui, igual ao das telas do Mais Uma Rodada.

var screen_name: String = ""
var params: Dictionary = {}
var screen_title: String = ""
var screen_subtitle: String = ""
var show_top: bool = true
var show_nav: bool = true
## O caixa na barra de cima. A luta esconde até o resultado sair.
var show_money: bool = true

## A peça da página que já traz o nome impresso (o cartaz do atleta, o do evento). Enquanto ela aparece, a barra do
## alto não repete o nome; quando a rolagem passa por ela, o nome volta para a barra.
var big_title: Control
## Trocar de seção leva as abas para o alto (o cartaz sai da frente do assunto). A primeira seção fica onde está.
var strip_leads := false
## A coluna da peça grande, com a tela deitada (ver `beside`).
var look: LookColumn
var _look_share := 0.0
const SPLIT := 36

## Entrada animada dos cartões: vale na primeira vez que a tela aparece e sempre que alguém
## religar (o Início, depois de avançar a semana). `play_intro` consome.
var intro_pending := true
## Telas que montam o conteúdo aos poucos (a luta) desligam a entrada.
var intro_enabled := true
## Peças do esqueleto, guardadas por referência: uma tela pode mudar a rolagem e o rodapé de
## lugar (a luta, com o celular deitado, põe os dois numa coluna ao lado do palco).
var _scroll_node: ScrollContainer
var _margin_node: MarginContainer
var _content_node: VBoxContainer
var _footer_node: PanelContainer
var _footer_room: MarginContainer
var _footer_box: VBoxContainer

## Largura máxima do conteúdo em telas largas (o resto vira margem, centralizando).
## Falso para telas que cuidam da própria largura (a luta em duas colunas).
var fit_content := true
var max_content_width := 1100.0:
	set(v):
		if not is_equal_approx(v, max_content_width):
			max_content_width = v
			_fit_content_width()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body := VBoxContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override(&"separation", 0)
	add_child(body)
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14
	sc.follow_focus = false
	body.add_child(sc)
	_scroll_node = sc
	var m := MarginContainer.new()
	m.name = "Margin"
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override(&"margin_left", UITokens.GUTTER)
	m.add_theme_constant_override(&"margin_right", UITokens.GUTTER)
	m.add_theme_constant_override(&"margin_top", UITokens.S3)
	m.add_theme_constant_override(&"margin_bottom", UITokens.S6)
	sc.add_child(m)
	_margin_node = m
	var c := VBoxContainer.new()
	c.name = "Content"
	c.add_theme_constant_override(&"separation", UITokens.S4)
	m.add_child(c)
	_content_node = c
	var f := PanelContainer.new()
	f.name = "Footer"
	f.visible = false
	f.theme_type_variation = "BottomBar"
	body.add_child(f)
	var fr := MarginContainer.new()
	fr.name = "FooterRoom"
	f.add_child(fr)
	var fb := VBoxContainer.new()
	fb.name = "FooterBox"
	fb.add_theme_constant_override(&"separation", UITokens.S2)
	fb.child_order_changed.connect(_fit_footer.call_deferred)
	fr.add_child(fb)
	_footer_node = f
	_footer_room = fr
	_footer_box = fb
	sc.get_v_scroll_bar().value_changed.connect(func(_v: float):
		if is_instance_valid(look):
			look.settle()
		_sync_pinned()
		if is_instance_valid(big_title):
			UIManager.hush_title(self))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_content_width()


func _max_width() -> float:
	return max_content_width * UILayout.width_boost()


## Centraliza o conteúdo quando a tela é mais larga que `max_content_width`.
func _fit_content_width() -> void:
	var m := _margin_node
	if m == null or not fit_content:
		return
	var max_w := _max_width()
	var side := maxi(UITokens.GUTTER, int((size.x - max_w) * 0.5))
	if m.get_theme_constant(&"margin_left") != side:
		m.add_theme_constant_override(&"margin_left", side)
		m.add_theme_constant_override(&"margin_right", side)
	_fit_footer()


## Em pé, o rodapé ocupa a largura do conteúdo. Deitado e no computador, as ações têm o tamanho delas e param no
## canto direito, como nos menus de console.
func _fit_footer() -> void:
	if _footer_box == null or not fit_content:
		return
	var side := maxi(0, _margin_node.get_theme_constant(&"margin_left") - UITokens.GUTTER)
	_footer_room.add_theme_constant_override(&"margin_left", side)
	_footer_room.add_theme_constant_override(&"margin_right", side)
	var wide := size.x >= 1000.0 and size.x > size.y * 1.15
	_footer_box.size_flags_horizontal = Control.SIZE_SHRINK_END if wide else Control.SIZE_FILL
	_footer_box.custom_minimum_size.x = 0.0
	if wide:
		var n := 0
		for row: Node in _footer_box.get_children():
			n = maxi(n, 1 if row is BaseButton else row.get_children().filter(func(x: Node) -> bool: return x is BaseButton).size())
		_footer_box.custom_minimum_size.x = minf(size.x - 2.0 * (side + UITokens.GUTTER), 210.0 + 250.0 * maxi(1, n))


## Largura útil do conteúdo (para decidir quantas colunas cabem).
func content_width() -> float:
	var host := UILayout.viewport.x - UILayout.rail()
	var full := minf(host, _max_width()) - UITokens.GUTTER * 2
	return (full - SPLIT) / (1.0 + _look_share) if _look_share > 0.0 else full


## A peça grande e a página. Em pé, `head` abre o conteúdo e a página é o próprio conteúdo. Com a tela deitada e no
## computador ele ganha a coluna da esquerda, parado, e a página corre ao lado. `share` é a largura dele para 1 da página.
func beside(head: Control, share := 0.6) -> VBoxContainer:
	var c := content()
	if head == null:
		return c
	if not UILayout.side_by_side():
		c.add_child(head)
		return c
	_look_share = share
	var row := UIKit.hbox(SPLIT)
	look = LookColumn.new()
	look.size_flags_stretch_ratio = share
	row.add_child(look)
	look.put(head)
	var page := UIKit.vbox(c.get_theme_constant(&"separation"))
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(page)
	c.add_child(row)
	look.hold(_scroll_node, _margin_node)
	look.cover = _section_strip if is_instance_valid(_section_strip) and _strip_alone() else null
	return page


func setup(p: Dictionary) -> void:
	params = p


## O estado em que o conteúdo foi montado (ver `_stamp`).
var _built_stamp := ""


## Chamado sempre que a tela aparece (inclusive ao voltar de outra). Voltar a uma tela que já
## estava montada, sem nada ter mudado no mundo nem no formato da janela, não remonta nada: ela
## reaparece na hora.
func on_show() -> void:
	var st := _stamp()
	if st == _built_stamp and _content_node != null and _content_node.get_child_count() > 0:
		return
	var t0 := Time.get_ticks_usec()
	refresh()
	_built_stamp = _stamp()
	# Para o painel de medição (Opções): quanto a última tela levou para se montar.
	GameManager.last_screen_ms = (Time.get_ticks_usec() - t0) / 1000.0
	GameManager.last_screen = String(name)


func _stamp() -> String:
	var w := GameManager.world
	return "%d|%d|%s|%s" % [GameManager.rev, w.week if w != null else -1, UILayout.viewport, AppSettings.reduce_motion]


func on_hide() -> void:
	pass


## Reconstrói o conteúdo. Cada tela implementa o seu.
func refresh() -> void:
	queue_redraw()


func world() -> GameWorld:
	return GameManager.world


func content() -> VBoxContainer:
	return _content_node


## Limpa o conteúdo e o rodapé antes de reconstruir.
func reset() -> VBoxContainer:
	var c := content()
	UIKit.clear(c)
	_section_strip = null
	big_title = null
	look = null
	_look_share = 0.0
	_drop_pinned.call_deferred()
	if _footer_box != null:
		UIKit.clear(_footer_box)
	hide_footer()
	return c


## Responsivo: redistribui os filhos de `c` a partir de `start` em colunas em telas largas.
func columnize(c: Container, start: int = 0, max_cols: int = 2, pinned: int = 0) -> void:
	if UILayout.columns_for(content_width(), max_cols) <= 1:
		return
	var cards: Array = []
	for ch in c.get_children().slice(start):
		c.remove_child(ch)
		cards.append(ch)
	UIKit.columns(c, cards, content_width(), max_cols, pinned)


## Toca a entrada dos cartões do conteúdo (em colunas, na ordem de leitura), uma vez.
func play_intro() -> void:
	if not intro_pending:
		return
	intro_pending = false
	var c := content()
	if c == null or not intro_enabled:
		return
	var nodes: Array = []
	for ch in c.get_children():
		if not ch.has_meta(&"columns"):
			nodes.append(ch)
			continue
		var k := 0
		var more := true
		while more:
			more = false
			for col in ch.get_children():
				if k < col.get_child_count():
					nodes.append(col.get_child(k))
					more = true
			k += 1
	Anim.stagger(nodes)


## Seções da tela (3.92). As abas ficam no conteúdo; quando a rolagem passa por elas, uma cópia
## encosta embaixo da barra de cima, e trocar de seção dali volta ao começo da seção nova. Arrastar
## o conteúdo para o lado também troca (TouchScroll chama `swipe`). `cb` só guarda a escolha e
## remonta: a rolagem e o movimento são daqui.
var _section_strip: Control
var _strip_items: Array = []
var _strip_key := ""
var _strip_cb := Callable()
var _pinned: PanelContainer
var _pinned_for := ""


func sections(items: Array, selected: String, cb: Callable, parent: Container = null) -> Control:
	_strip_items = items
	_strip_key = selected
	_strip_cb = cb
	_section_strip = _section_tabs()
	(parent if parent != null else content()).add_child(_section_strip)
	if is_instance_valid(_pinned) and _pinned.visible:
		_build_pinned()
	_sync_pinned.call_deferred()
	return _section_strip


## Abas de largura cheia; se os nomes não cabem lado a lado, a faixa rola.
func _section_tabs() -> Control:
	var px := get_theme_font_size(&"font_size", &"TabButton")
	# Quase cabendo, a letra estreita um pouco antes de a faixa passar a rolar.
	for font: Font in [get_theme_font(&"font", &"TabButton"), Fonts.cut(600, 62)]:
		var wide: Array = _strip_items.map(func(it: Array) -> float:
			return font.get_string_size(I18n.t(String(it[1])).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0)
		if wide.reduce(func(sum: float, x: float) -> float: return sum + x, 0.0) > content_width():
			continue
		var strip := UIKit.tabs(_strip_items, _strip_key, pick_section)
		var all := strip.find_children("*", "Button", true, false)
		for i in mini(all.size(), wide.size()):
			all[i].add_theme_font_override(&"font", font)
			all[i].size_flags_stretch_ratio = wide[i]
		return strip
	return UIKit.scroll_tabs(_strip_items, _strip_key, pick_section)


func _section_index(key: String) -> int:
	for i in _strip_items.size():
		if String(_strip_items[i][0]) == key:
			return i
	return -1


func pick_section(key: String) -> void:
	if not _strip_cb.is_valid():
		return
	var dir := signi(_section_index(key) - _section_index(_strip_key))
	var pinned := is_instance_valid(_pinned) and _pinned.visible
	var y := _scroll_node.scroll_vertical
	_strip_cb.call(key)
	if dir != 0:
		enter_from(_section_strip, dir)
	# Quem trocou lá de baixo cai no começo da seção nova; quem trocou no alto não sai do lugar.
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_instance_valid(_section_strip):
			return
	if not pinned and strip_leads and _section_index(key) > 0 and _strip_alone():
		await lead_to_sections(Anim.on())
	else:
		_scroll_node.scroll_vertical = int(_strip_top()) if pinned else y
	_sync_pinned()


## Rola até as abas encostarem no alto.
func lead_to_sections(slide: bool) -> void:
	if not is_instance_valid(_section_strip) or not _section_strip.is_inside_tree():
		return
	if not slide:
		_scroll_node.scroll_vertical = int(_strip_top())
		return
	var tw := _scroll_node.create_tween()
	tw.tween_property(_scroll_node, "scroll_vertical", int(_strip_top()), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


## O nome da tela já está à vista na página.
func title_on_page() -> bool:
	if not is_instance_valid(big_title) or not big_title.is_inside_tree():
		return false
	# Na coluna parada, ele não sai da tela.
	if is_instance_valid(look) and look.is_ancestor_of(big_title):
		return true
	# Pela rolagem, e não pela posição na tela: o sinal da barra chega antes de o conteúdo andar.
	var foot := big_title.global_position.y - _margin_node.global_position.y + big_title.size.y
	return _scroll_node.scroll_vertical <= 0 or foot > _scroll_node.scroll_vertical + 40.0


## O que vem depois de `mark` no conteúdo chega do lado para onde se andou.
func enter_from(mark: Control, dir: int) -> void:
	if not Anim.on() or not is_instance_valid(mark) or mark.get_parent() == null:
		return
	var moving: Array = mark.get_parent().get_children().slice(mark.get_index() + 1).filter(func(n: Node) -> bool: return n is Control and n.visible).slice(0, 12)
	for n: Control in moving:
		n.modulate.a = 0.0
	await get_tree().process_frame
	for n: Variant in moving:
		if not is_instance_valid(n):
			continue
		var x: float = n.position.x
		n.position.x = x + dir * 28.0
		var tw: Tween = n.create_tween().set_parallel()
		tw.tween_property(n, "modulate:a", 1.0, 0.12)
		tw.tween_property(n, "position:x", x, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Seção vizinha (-1 anterior, 1 seguinte). Telas com outra ordem de folhear sobrescrevem.
func swipe(dir: int) -> bool:
	if not can_swipe(dir):
		return false
	pick_section(String(_strip_items[_section_index(_strip_key) + dir][0]))
	return true


func can_swipe(dir: int) -> bool:
	if not is_instance_valid(_section_strip):
		return false
	var at := _section_index(_strip_key) + dir
	return at >= 0 and at < _strip_items.size() and _section_index(_strip_key) >= 0


func has_swipe() -> bool:
	return is_instance_valid(_section_strip)


## O conteúdo acompanha o dedo, com freio, enquanto o arrasto lateral não se decide.
func swipe_follow(dx: float) -> void:
	if not is_instance_valid(_margin_node):
		return
	var pull := 0.35 if can_swipe(-signi(int(dx))) else 0.12
	_margin_node.position.x = clampf(dx * pull, -90.0, 90.0)


func swipe_release() -> void:
	if not is_instance_valid(_margin_node) or is_zero_approx(_margin_node.position.x):
		return
	if not Anim.on():
		_margin_node.position.x = 0.0
		return
	_margin_node.create_tween().tween_property(_margin_node, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Posição das abas dentro do conteúdo rolado.
func _strip_top() -> float:
	return _section_strip.global_position.y - _margin_node.global_position.y


func _build_pinned() -> void:
	if is_instance_valid(_pinned):
		_pinned.queue_free()
	_pinned = PanelContainer.new()
	_pinned.name = "PinnedSections"
	_pinned.z_index = 6
	var paper := StyleBoxFlat.new()
	paper.bg_color = UIColors.BG
	var side := _margin_node.get_theme_constant(&"margin_left") if _strip_alone() else 0
	paper.content_margin_left = side
	paper.content_margin_right = side
	_pinned.add_theme_stylebox_override(&"panel", paper)
	_pinned.add_child(_section_tabs())
	add_child(_pinned)
	_pinned_for = _pinned_sig()
	_place_pinned()


func _pinned_sig() -> String:
	return "%s|%s|%d|%s" % [_strip_items, _strip_key, int(size.x), UIColors.light]


func _place_pinned() -> void:
	_pinned.position = _scroll_node.global_position - global_position
	_pinned.size = Vector2(_scroll_node.size.x, 0)
	if not _strip_alone():
		# As abas moram numa coluna (o cartaz fica parado ao lado): a cópia ocupa só a coluna delas.
		_pinned.position.x = _section_strip.global_position.x - global_position.x
		_pinned.size.x = _section_strip.size.x


## As abas ocupam a largura da tela (o caso comum), sem outra coluna ao lado.
func _strip_alone() -> bool:
	return _section_strip.get_parent() == content()


func _sync_pinned() -> void:
	if not is_instance_valid(_section_strip) or not _section_strip.is_visible_in_tree():
		_drop_pinned()
		return
	# Abas fora da rolagem já estão sempre à vista.
	var past := _scroll_node.is_ancestor_of(_section_strip) and _scroll_node.scroll_vertical > _strip_top() + 4.0 and _scroll_node.scroll_vertical > 0
	if past and (not is_instance_valid(_pinned) or _pinned_for != _pinned_sig()):
		_build_pinned()
	if is_instance_valid(_pinned):
		_pinned.visible = past
		if past:
			_place_pinned()


func _drop_pinned() -> void:
	if not is_instance_valid(_section_strip) and is_instance_valid(_pinned):
		_pinned.queue_free()
		_pinned = null


## Área fixa na base da tela (o botão principal). Fica oculta até ser usada.
func footer() -> VBoxContainer:
	if _footer_node != null:
		_footer_node.visible = true
	return _footer_box


func hide_footer() -> void:
	if _footer_node != null:
		_footer_node.visible = false


func scroll() -> ScrollContainer:
	return _scroll_node


func scroll_to_top() -> void:
	var s := scroll()
	if s == null or s.scroll_vertical == 0:
		return
	var tw := s.create_tween()
	tw.tween_property(s, "scroll_vertical", 0, clampf(s.scroll_vertical / 4000.0, 0.15, 0.35)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
