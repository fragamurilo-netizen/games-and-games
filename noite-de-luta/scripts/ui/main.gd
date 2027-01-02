extends Control
## Raiz da interface: área segura, navegação e relayout coalescido fora do sinal de resize.
const PCControls := preload("res://scripts/ui/pc_controls.gd")
var desktop: PCControls
var controller := preload("res://scripts/ui/controller_nav.gd").new()


@onready var safe_area: MarginContainer = $SafeArea
@onready var top_bar: TopBar = $SafeArea/Layout/TopBar
@onready var middle: HBoxContainer = $SafeArea/Layout/Middle
@onready var screen_host: Control = $SafeArea/Layout/Middle/ScreenHost
@onready var bottom_nav: BottomNav = $SafeArea/Layout/BottomNav
@onready var modal_host: Control = $Overlay/ModalHost
@onready var toast_host: VBoxContainer = $Overlay/ToastBox/ToastHost

var _safe := Rect2()
var _keyboard_up := false
## Altura do teclado em pontos da janela, para os testes. -1: a do aparelho.
static var keyboard_px := -1
var _shadow: TextureRect
var _fade: TextureRect
var _night: ColorRect
## Faixas pretas nas bordas que o sistema reserva (recorte da câmera, barras), coladas na barra
## de cima e na navegação, que são pretas nos menus desde a 1.67.
var _insets: Control
var _was_dark := false
## Tela de noite à vista (luta, gala, abertura): fundo de arena e barras transparentes. Fora dela
## (menus, claros ou escuros) as barras são pretas e as bordas do sistema também.
var _is_night := false
var _desktop_scale := -1
var _size_class := -1
var _live := false
var _lp_wanted := true
var _layout_pending := false
var _refresh_pending := false
var _last_landscape := false
var _guard_elapsed := 0.0
var _wake_pending := false
var _wake_timer: Timer
const GUARD_INTERVAL := 0.15
## 3.45: cada camada guardada pesa cerca de 0,5 MB (240 davam ~110 MB só de comandos de
## desenho no celular); 60 ainda cobrem as últimas fichas abertas.
const MOBILE_PORTRAIT_LAYERS := 60


func _ready() -> void:
	BootClock.mark("raiz")
	UIColors.set_dark(false)
	UIManager.register_main(self)
	_lp_wanted = OS.low_processor_usage_mode
	AppSettings.load_settings()
	if not PCControls.enabled():
		Engine.max_fps = AppSettings.frame_limit(OS.has_feature("mobile"))
	PerfPanel.sync(self)
	LabTuning.restore()
	if PCControls.enabled():
		desktop = PCControls.new()
		add_child(desktop)
	_configure_window()
	UILayout.viewport = get_viewport_rect().size
	$Background.color = UIColors.BG
	_add_night()
	_insets = Control.new()
	_insets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_insets.draw.connect(_draw_insets)
	add_child(_insets)
	move_child(_insets, _night.get_index() + 1)
	# O lugar dos avisos muda com a tela: ver place_toasts.
	toast_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	toast_host.alignment = BoxContainer.ALIGNMENT_BEGIN
	var tb := toast_host.get_parent() as MarginContainer
	tb.add_theme_constant_override(&"margin_left", 24)
	tb.add_theme_constant_override(&"margin_right", 24)
	add_child(TouchScroll.new())
	add_child(FrameLog.new())
	add_child(controller)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_shadow = _edge(Color(UIColors.BG, 0.9), Color(UIColors.BG, 0.0))
	_fade = _edge(Color(UIColors.BG, 0.0), Color(UIColors.BG, 0.92))
	_wake_timer = Timer.new()
	_wake_timer.one_shot = true
	_wake_timer.wait_time = 1.5
	_wake_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_wake_timer)
	_wake_timer.timeout.connect(_finish_wake)
	top_bar.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var cur := UIManager.current()
			if is_instance_valid(cur):
				cur.scroll_to_top())
	get_viewport().size_changed.connect(_update_layout)
	_update_safe_area()
	_update_layout()
	top_bar.back_pressed.connect(func(): UIManager.handle_back())
	top_bar.mail_pressed.connect(func(): UIManager.push("inbox"))
	top_bar.money_pressed.connect(UIManager.open_cash)
	top_bar.menu_pressed.connect(func(): UIManager.push("secoes"))
	bottom_nav.tab_selected.connect(_on_tab)
	GameManager.world_changed.connect(func(): UIManager.refresh_chrome())
	UIKit.install_switches()
	UIManager.goto("menu")
	BootClock.mark("menu montado")
	BootClock.after_first_frame(self)


## O fundo das telas escuras: preto de vinil, liso. 4.63: o clarão do refletor e os dois brilhos de canto saíram.
func _add_night() -> void:
	var r := ColorRect.new()
	r.name = "Night"
	r.color = UIColors.D_BG
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	move_child(r, $Background.get_index() + 1)
	_night = r


## Pinta de preto as bordas reservadas pelo sistema que encostam numa barra preta: em cima da barra
## superior, embaixo da navegação e, com o trilho lateral (deitado, tablet), à esquerda dele.
func _draw_insets() -> void:
	if _is_night:
		return
	var sz := _insets.size
	var s := _safe
	if top_bar.visible and s.position.y > 0.0:
		_insets.draw_rect(Rect2(0, 0, sz.x, s.position.y), UIColors.INK)
	if bottom_nav.visible:
		if s.size.y > 0.0:
			_insets.draw_rect(Rect2(0, sz.y - s.size.y, sz.x, s.size.y), UIColors.INK)
		if bottom_nav.vertical and s.position.x > 0.0:
			_insets.draw_rect(Rect2(0, 0, s.position.x, sz.y), UIColors.INK)


func _configure_window() -> bool:
	var window := get_tree().root
	if window.size.x <= 0 or window.size.y <= 0:
		return false
	var base := desktop.base_size() if desktop != null else UILayout.base_size_for(window.size, UILayout.is_tablet())
	var factor: float = UILayout.device_scale()
	var changed := false
	if window.content_scale_size != base:
		window.content_scale_size = base
		changed = true
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor
		changed = true
	return changed


func _edge(from: Color, to: Color) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 32
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = 5
	r.modulate.a = 0.0
	screen_host.add_child(r)
	return r


func _process(delta: float) -> void:
	var cur := UIManager.current()
	# A proteção roda a cada quadro (é barata: só a tela e o corpo dela); esperar o intervalo
	# deixava a tela nova aparecer "com zoom" por alguns quadros.
	_guard_layout(cur)
	_guard_elapsed += delta
	if _guard_elapsed >= GUARD_INTERVAL:
		_guard_elapsed = 0.0
		if OS.has_feature("mobile"):
			_trim_portrait_cache(MOBILE_PORTRAIT_LAYERS)
	var sc: ScrollContainer = cur.scroll() if is_instance_valid(cur) else null
	var top := 0.0
	var bottom := 0.0
	if is_instance_valid(sc) and sc.is_visible_in_tree():
		var area := Rect2(sc.get_global_rect().position - screen_host.global_position, sc.size)
		_shadow.position = area.position
		_shadow.size = Vector2(area.size.x, 26)
		_fade.position = Vector2(area.position.x, area.end.y - 56)
		_fade.size = Vector2(area.size.x, 56)
		var bar := sc.get_v_scroll_bar()
		top = 1.0 if top_bar.visible and sc.scroll_vertical > 4 else 0.0
		bottom = 1.0 if bar.max_value - bar.page - sc.scroll_vertical > 8 else 0.0
	_ease_alpha(_shadow, top)
	# O esmaecido no pé da lista fica só na noite: nos menus a lista corta seco na beira, como no
	# site (uma linha cortada ao meio já avisa que tem mais embaixo).
	_ease_alpha(_fade, bottom if _is_night else 0.0)


func _guard_layout(cur: BaseScreen) -> void:
	var vp := get_viewport_rect().size
	var lift := Vector2(0.0, -_covered(vp.y))
	if not size.is_equal_approx(vp) or not position.is_equal_approx(lift):
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		position = lift
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var up := DisplayServer.virtual_keyboard_get_height() > 0
		if _keyboard_up and not up:
			_relayout()
		_keyboard_up = up
	if not is_instance_valid(cur) or not cur.is_visible_in_tree() or cur.is_queued_for_deletion():
		return
	var host_w := screen_host.size.x
	# A tela é um Control simples: o mínimo dela não inclui o corpo (Body). layout_need olha só a
	# tela e os filhos diretos (mínimos em cache), sem percorrer a árvore.
	if host_w > 0.0 and (cur.size.x > host_w + 0.5 or UIKit.layout_need(cur) > host_w + 0.5):
		UIKit.fit_width(cur, host_w)
		var px := cur.position.x
		cur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cur.position.x = px
	if not cur.scale.is_equal_approx(Vector2.ONE):
		cur.scale = Vector2.ONE


## Quanto a tela sobe para o campo em que se escreve ficar acima do teclado do celular.
func _covered(tall: float) -> float:
	var keys := float(keyboard_px)
	if keys < 0.0:
		keys = float(DisplayServer.virtual_keyboard_get_height()) if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0.0
		# Há aparelho que já encolhe a janela: conta só o que o teclado ainda cobre.
		keys -= maxf(0.0, DisplayServer.screen_get_size().y - DisplayServer.window_get_size().y) if keys > 0.0 else 0.0
	if keys <= 0.0:
		return 0.0
	var field := get_viewport().gui_get_focus_owner()
	if not (field is LineEdit or field is TextEdit) or not is_ancestor_of(field):
		return 0.0
	var free := tall * (1.0 - keys / maxf(1.0, DisplayServer.window_get_size().y))
	var at := field.get_global_rect()
	# Um texto alto mostra a linha do cursor, não o fim da caixa.
	var low := at.end.y if field is LineEdit else minf(at.end.y, at.position.y + 120.0)
	return maxf(0.0, low - position.y + 20.0 - free)


func _relayout() -> void:
	_update_layout()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cur := UIManager.current()
	if is_instance_valid(cur):
		cur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ease_alpha(r: TextureRect, want: float) -> void:
	if not is_equal_approx(r.modulate.a, want):
		r.modulate.a = move_toward(r.modulate.a, want, 0.15)


func _on_tab(tab: String) -> void:
	UIManager.switch_area(tab)


## Resize pode ser emitido de novo quando a escala muda. Nunca reconstruir a árvore
## dentro desse sinal; agrupar notificações e aplicar depois que o viewport estabilizar.
func _update_layout() -> void:
	if _layout_pending or not is_inside_tree():
		return
	_layout_pending = true
	_apply_layout.call_deferred()


func _apply_layout() -> void:
	_layout_pending = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _configure_window():
		_update_layout()
		return
	UILayout.viewport = get_viewport_rect().size
	_update_safe_area()
	var sc := UILayout.size_class()
	var landscape := UILayout.is_landscape()
	var first := _size_class < 0
	var changed := sc != _size_class or landscape != _last_landscape
	if desktop != null:
		changed = changed or desktop.scale_index != _desktop_scale
		_desktop_scale = desktop.scale_index
	_size_class = sc
	_last_landscape = landscape
	if not changed:
		return
	var wide := sc != UILayout.COMPACT and desktop == null
	var target: Node = middle if wide else $SafeArea/Layout
	if bottom_nav.get_parent() != target:
		bottom_nav.reparent(target, false)
		if wide:
			target.move_child(bottom_nav, 0)
	bottom_nav.set_vertical(wide)
	if _insets != null:
		_insets.queue_redraw()
	if not first and not _refresh_pending:
		_refresh_pending = true
		_refresh_current_layout.call_deferred()


func _refresh_current_layout() -> void:
	_refresh_pending = false
	var cur := UIManager.current()
	if not is_instance_valid(cur) or cur.is_queued_for_deletion():
		return
	var sc := cur.scroll()
	var old_scroll := sc.scroll_vertical if is_instance_valid(sc) else 0
	if GameManager.turning or not UIManager.refresh_current():
		return
	if is_instance_valid(sc):
		sc.set_deferred("scroll_vertical", old_scroll)


func safe_margins() -> Rect2:
	return _safe


func _update_safe_area() -> void:
	var win_size := Vector2(DisplayServer.window_get_size())
	var vp_size := get_viewport_rect().size
	var top := 0.0
	var bottom := 0.0
	var left := 0.0
	var right := 0.0
	if OS.has_feature("mobile") and win_size.x > 0.0 and win_size.y > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area()).intersection(Rect2(Vector2.ZERO, win_size))
		if safe.has_area():
			var k := vp_size / win_size
			top = maxf(0.0, safe.position.y * k.y)
			left = maxf(0.0, safe.position.x * k.x)
			bottom = maxf(0.0, (win_size.y - safe.end.y) * k.y)
			right = maxf(0.0, (win_size.x - safe.end.x) * k.x)
	_safe = Rect2(left, top, right, bottom)
	if is_instance_valid(toast_host):
		# Os avisos passam por cima da barra do topo (como uma notificação), sem cobrir o conteúdo.
		var tbox := toast_host.get_parent() as MarginContainer
		var side := maxi(16, int((vp_size.x - 760.0) * 0.5))
		tbox.add_theme_constant_override(&"margin_top", int(top) + 10)
		tbox.add_theme_constant_override(&"margin_left", int(left) + side)
		tbox.add_theme_constant_override(&"margin_right", int(right) + side)
		place_toasts()
	for entry in [[&"margin_top", top], [&"margin_bottom", bottom], [&"margin_left", left], [&"margin_right", right]]:
		var value := int(entry[1])
		if safe_area.get_theme_constant(entry[0]) != value:
			safe_area.add_theme_constant_override(entry[0], value)
	if _insets != null:
		_insets.queue_redraw()


## Onde os avisos aparecem. Nos menus, logo acima do rodapé ou da navegação: no alto eles tapavam
## o título e o botão de voltar. Na noite e com janela aberta, no alto.
func place_toasts() -> void:
	var tbox := toast_host.get_parent() as MarginContainer
	var cur := UIManager.current()
	var low := not _is_night and not UIManager.has_modal() and is_instance_valid(cur) and cur.scroll() != null
	toasts_low = low
	toast_host.size_flags_vertical = Control.SIZE_SHRINK_END if low else Control.SIZE_SHRINK_BEGIN
	toast_host.alignment = BoxContainer.ALIGNMENT_END if low else BoxContainer.ALIGNMENT_BEGIN
	var below := 0
	if low:
		var sc := cur.scroll()
		below = int(maxf(0.0, get_viewport_rect().size.y - (screen_host.global_position.y + sc.global_position.y - cur.global_position.y + sc.size.y))) + 12
	tbox.add_theme_constant_override(&"margin_bottom", below)


## Os avisos estão embaixo (menus) ou no alto (noite, janela aberta).
var toasts_low := false


func apply_chrome(screen: BaseScreen, can_go_back: bool) -> void:
	# Menus claros; telas de noite no escuro, com a barra de cima no mesmo tom.
	var dark := UIManager.is_dark(screen)
	var night := UIManager.is_night(screen)
	_is_night = night
	$Background.color = UIColors.BG
	# O clarão e os cantos coloridos são da noite. Os menus no modo escuro ficam no preto chapado,
	# como as faixas pretas do site.
	if _night != null:
		_night.visible = night
	top_bar.night = night
	# O tema escuro vale para tudo o que fica por cima da tela: barras, janelas e avisos.
	var th: Theme = UIManager.dark_theme() if dark else null
	theme = th
	# A camada de cima (janelas e avisos) é um CanvasLayer: não herda o tema da raiz.
	modal_host.theme = th
	(toast_host.get_parent() as Control).theme = th
	if dark != _was_dark:
		_was_dark = dark
		bottom_nav.set_vertical(bottom_nav.vertical)
	for pair in [[_shadow, 0.9, 0.0], [_fade, 0.0, 0.92]]:
		var r: TextureRect = pair[0]
		if r != null:
			var g: Gradient = (r.texture as GradientTexture2D).gradient
			g.set_color(0, Color(UIColors.BG, pair[1]))
			g.set_color(1, Color(UIColors.BG, pair[2]))
	if _shadow != null and not night:
		# Nos menus a barra de cima é preta: o conteúdo que passa por baixo dela ganha uma sombra
		# curta, em vez de sumir num degradê da cor do papel.
		var sg: Gradient = (_shadow.texture as GradientTexture2D).gradient
		sg.set_color(0, Color(0, 0, 0, 0.22))
		sg.set_color(1, Color(0, 0, 0, 0.0))
	var team: Team = GameManager.user_team() if GameManager.has_career() else null
	if team != null:
		UIColors.apply_colors(team.color1, team.color2)
	else:
		UIColors.apply_colors(null, null)
	if desktop != null:
		top_bar.hide()
		bottom_nav.hide()
		desktop.header.sync(screen, can_go_back)
		desktop.restore_focus.call_deferred(screen)
		place_toasts.call_deferred()
		return
	top_bar.visible = screen.show_top
	# Celular deitado: a altura é curta, a barra superior encolhe.
	top_bar.custom_minimum_size.y = 72 if UILayout.is_landscape() and not UILayout.is_tablet() else 92
	bottom_nav.visible = screen.show_nav and GameManager.has_career()
	if screen.show_top:
		top_bar.set_state(screen.screen_title, screen.screen_subtitle, can_go_back, team, screen.show_money)
		top_bar.hush(screen.title_on_page(), false)
		var count := 0
		if team != null:
			count = preload("res://scripts/systems/athlete_career.gd").pending(GameManager.world) if GameManager.world.role == "atleta" else Inbox.pending(GameManager.world).size()
		top_bar.set_mail(team != null and screen.show_nav, count)
		top_bar.set_menu(GameManager.has_career() and screen.show_nav and not UIManager.is_night(screen))
	place_toasts.call_deferred()
	bottom_nav.set_role(GameManager.world.role if GameManager.has_career() else "empresario")
	bottom_nav.select(UIManager.area)
	bottom_nav.sync_key(GameManager.world if GameManager.has_career() else null, screen)
	bottom_nav.queue_redraw()
	if _insets != null:
		_insets.queue_redraw()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		# São somente comandos de desenho regeneráveis, nunca dados da carreira.
		_trim_portrait_cache(0)
		RealPhotos.trim_images()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		UIManager.handle_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if not _wake_pending:
			_wake_pending = true
			_wake_render.call_deferred()
		_relayout()


func _trim_portrait_cache(limit: int) -> void:
	# Cache de três camadas por retrato, originalmente limitado a 720 camadas.
	# FIFO mantém o contrato do PortraitView e evita manter retratos antigos sem limite útil.
	while PortraitView._cmd_cache_order.size() > limit:
		PortraitView._cmd_cache.erase(PortraitView._cmd_cache_order.pop_front())
	if limit == 0:
		PortraitView._cmd_cache.clear()


func _wake_render() -> void:
	_wake_pending = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	OS.low_processor_usage_mode = false
	_redraw_all(get_tree().root)
	_wake_timer.start()


func _finish_wake() -> void:
	OS.low_processor_usage_mode = _lp_wanted and not _live


func set_live(on: bool) -> void:
	_live = on
	OS.low_processor_usage_mode = _lp_wanted and not on and (not is_instance_valid(_wake_timer) or _wake_timer.is_stopped())


func _redraw_all(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for child in n.get_children():
		_redraw_all(child)


## Última entrada foi teclado/controle: só então a rolagem acompanha o foco.
var _keys_nav := false


## Toque e clique não deixam foco em botão (o contorno de foco é só para teclado e controle).
func _input(event: InputEvent) -> void:
	if desktop != null and event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_keys_nav = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		_keys_nav = false
	if controller.handle(event):
		get_viewport().set_input_as_handled()
		return
	var tap: bool = (event is InputEventMouseButton and not event.pressed) or (event is InputEventScreenTouch and not event.pressed)
	if event is InputEventMouseButton and event.pressed:
		_press_at = event.position
	if tap:
		_explain_disabled(event.position)
		_drop_button_focus.call_deferred()
		# Um toque (não um arrasto de rolagem) que não levou a outra tela pode ter mudado alguma
		# coisa: as telas guardadas se remontam quando voltarem a aparecer.
		if event is InputEventMouseButton and (event.position as Vector2).distance_to(_press_at) < 24.0:
			_after_tap.call_deferred(Engine.get_process_frames())
	if event is InputEventScreenTouch and not event.pressed:
		# Tela de toque não tem "passar por cima": sem isto a linha tocada ficava acesa até o
		# próximo toque, porque o mouse emulado continua parado onde o dedo saiu.
		_clear_hover.call_deferred()


var _press_at := Vector2.ZERO


## Toque num botão travado: o motivo (o texto de ajuda do botão) aparece num aviso. No celular
## não existe "parar o mouse em cima", então o motivo ficava escondido.
func _explain_disabled(at: Vector2) -> void:
	if desktop != null or UIManager.has_modal() and not _in_modal(at):
		return
	var c := get_viewport().gui_get_hovered_control()
	var b := c as BaseButton
	if b == null or not b.disabled or b.tooltip_text.strip_edges() == "" or not b.get_global_rect().has_point(at):
		return
	UIManager.toast(I18n.t(b.tooltip_text))


func _in_modal(at: Vector2) -> bool:
	var c := get_viewport().gui_get_hovered_control()
	return c != null and modal_host.is_ancestor_of(c) and c.get_global_rect().has_point(at)


func _after_tap(frame: int) -> void:
	if UIManager.nav_frame < frame:
		GameManager.rev += 1


func _clear_hover() -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(-10000, -10000)
	e.global_position = e.position
	get_viewport().push_input(e, true)


## Navegando por teclado, a lista rola até o item focado (as rolagens não seguem o foco sozinhas:
## no toque isso movia a lista sob o dedo e o toque se perdia).
func _on_focus_changed(c: Control) -> void:
	if not _keys_nav or c == null:
		return
	var n: Node = c.get_parent()
	while n != null:
		if n is ScrollContainer:
			(n as ScrollContainer).ensure_control_visible(c)
			return
		n = n.get_parent()


func _drop_button_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f is BaseButton:
		f.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		UIManager.handle_back()
		get_viewport().set_input_as_handled()
