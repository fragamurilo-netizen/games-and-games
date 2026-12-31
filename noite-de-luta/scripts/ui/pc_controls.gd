extends Node
## Janela e atalhos da edição para PC. Nenhum dado da carreira passa por este arquivo.
## Para testar pelo editor, use godot -- --pc.

const PREFS := "user://janela.cfg"
const SIZES := [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1360, 765)]
const SCREENS := {"menu": "menu", "free_fight": "quick_fight", "new_career": "career", "hub": "hub", "org_hub": "hub",
	"settings": "settings", "team": "team", "events": "events", "inbox": "inbox"}
const FRAME_LIMITS := [30, 60, 120, 0]
var header: Control
var _theme: Theme
var frame_index := 1
## Imagem da luta no PC: falso abre no Forward+ (padrão), verdadeiro reabre no GL do celular.
var plain_image := false
var _focused := true
const INITIAL := Vector2i(1280, 720)
const MINIMUM := Vector2i(960, 540)

var scale_index := 1
var _windowed := INITIAL
var _maximized := false
var _window: Window
var _delay: Timer


static func enabled() -> bool:
	return OS.has_feature("cage_pc") or (OS.has_feature("editor") and "--pc" in OS.get_cmdline_user_args())


func _ready() -> void:
	_window = get_window()
	var cfg := ConfigFile.new()
	cfg.load(PREFS)
	frame_index = clampi(int(cfg.get_value("tela", "fps", 1)), 0, FRAME_LIMITS.size() - 1)
	plain_image = bool(cfg.get_value("tela", "imagem_compativel", false))
	apply_frame_limit()
	_window.focus_entered.connect(func(): _focused = true; apply_frame_limit())
	_window.focus_exited.connect(func(): _focused = false; apply_frame_limit())
	header = load("res://scripts/ui/pc/header.gd").new()
	var layout: Node = UIManager.main.top_bar.get_parent()
	layout.add_child(header)
	layout.move_child(header, 0)
	scale_index = clampi(int(cfg.get_value("tela", "interface", 1)), 0, SIZES.size() - 1)
	_maximized = bool(cfg.get_value("tela", "maximizada", false))
	var rect := DisplayServer.screen_get_usable_rect(_window.current_screen)
	if rect.has_area():
		# Margem para barra de título, borda e barra de tarefas do Windows.
		var available := (rect.size - Vector2i(26, 58)).max(Vector2i(320, 240))
		_window.min_size = MINIMUM.min(available)
		var requested: Variant = cfg.get_value("tela", "tamanho", INITIAL)
		if requested is Vector2i:
			_windowed = requested
		_windowed = _windowed.clamp(_window.min_size, available)
		if _window.mode == Window.MODE_WINDOWED:
			_window.size = _windowed
			_window.position = rect.position + (rect.size - _windowed) / 2
		if bool(cfg.get_value("tela", "cheia", false)):
			_window.mode = Window.MODE_FULLSCREEN
		elif _maximized:
			_window.mode = Window.MODE_MAXIMIZED
	_delay = Timer.new()
	_delay.one_shot = true
	_delay.wait_time = 0.45
	add_child(_delay)
	_delay.timeout.connect(_save)
	_window.size_changed.connect(_delay.start.bind(0.45))


func _exit_tree() -> void:
	if is_instance_valid(_window):
		_save()


func _save() -> void:
	if _window.mode == Window.MODE_MINIMIZED:
		return
	if not fullscreen():
		_maximized = _window.mode == Window.MODE_MAXIMIZED
		if not _maximized:
			_windowed = _window.size
	var cfg := ConfigFile.new()
	cfg.set_value("tela", "interface", scale_index)
	cfg.set_value("tela", "fps", frame_index)
	cfg.set_value("tela", "imagem_compativel", plain_image)
	cfg.set_value("tela", "tamanho", _windowed)
	cfg.set_value("tela", "cheia", fullscreen())
	cfg.set_value("tela", "maximizada", _maximized)
	cfg.save(PREFS)


func base_size() -> Vector2i:
	return SIZES[scale_index]


func apply_frame_limit() -> void:
	Engine.max_fps = AppSettings.frame_limit(false, FRAME_LIMITS[frame_index]) if _focused else 20


func screen_path(real: String) -> String:
	return "res://scripts/ui/pc/%s.gd" % SCREENS[real]


func has_screen(real: String, params: Dictionary) -> bool:
	return SCREENS.has(real) and not params.get("painel_completo", false)


func restore_focus(screen: BaseScreen) -> void:
	if not is_instance_valid(screen) or screen != UIManager.current() or UIManager.has_modal():
		return
	if not screen.show_top or get_viewport().gui_get_focus_owner() != null:
		return
	var initial := screen.find_child("PCDefault", true, false) as Control
	if initial != null and initial.is_visible_in_tree():
		initial.grab_focus()


func search() -> void:
	UIManager.push("secoes")
	for item in UIManager.current().find_children("*", "LineEdit", true, false):
		if (item as LineEdit).is_visible_in_tree():
			(item as LineEdit).grab_focus()
			return


func fullscreen() -> bool:
	return _window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


func toggle_fullscreen() -> void:
	if fullscreen():
		_window.mode = Window.MODE_MAXIMIZED if _maximized else Window.MODE_WINDOWED
		if not _maximized:
			_window.size = _windowed
			_window.move_to_center()
	else:
		_save()
		_window.mode = Window.MODE_FULLSCREEN
	_delay.start()


func help() -> void:
	load("res://scripts/ui/pc/pc_kit.gd").controls()


func theme() -> Theme:
	if _theme == null:
		_theme = load("res://scripts/ui/pc/pc_kit.gd").game_theme(UIManager.dark_theme())
	return _theme


func add_options(card: VBoxContainer) -> void:
	card.add_child(UIKit.button(I18n.t("Alternar tela cheia  ·  F11"), "InkButton", toggle_fullscreen))
	card.add_child(UIKit.label(I18n.t("Tamanho da interface"), "Muted"))
	var options := [["0", I18n.t("Compacto")], ["1", I18n.t("Normal")], ["2", I18n.t("Grande")]]
	card.add_child(UIKit.segment(options, str(scale_index), func(k: String):
		scale_index = int(k)
		_save()
		UIManager.main._update_layout()))
	card.add_child(UIKit.button(I18n.t("Controles do PC  ·  F1"), "GhostButton", help))


func add_frame_options(card: VBoxContainer) -> void:
	card.add_child(UIKit.label(I18n.t("Limite de quadros por segundo"), "Muted"))
	card.add_child(UIKit.segment([["0", "30"], ["1", "60"], ["2", "120"], ["3", I18n.t("Livre")]], str(frame_index), func(k: String):
		frame_index = int(k)
		apply_frame_limit()
		_save()))
	# A imagem avançada (refletores com sombra, pele, névoa) só existe na exportação do PC. Trocar
	# vale na próxima abertura: é a engine que escolhe o renderizador antes de qualquer tela.
	if OS.has_feature("cage_pc") or ArenaRender.advanced():
		card.add_child(UIKit.label(I18n.t("Imagem da luta no computador"), "Muted"))
		card.add_child(UIKit.segment([["0", I18n.t("Avançada")], ["1", I18n.t("Compatível")]], "1" if plain_image else "0", func(k: String):
			plain_image = k == "1"
			_save()
			UIManager.toast(I18n.t("Vale na próxima vez que abrir o jogo."))))
		card.add_child(UIKit.label(I18n.t("Avançada pede placa de vídeo com Vulkan ou DirectX 12. Se a luta ficar lenta, escolha Compatível."), "Meta", true))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_XBUTTON1:
		UIManager.handle_back()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F11 or (event.alt_pressed and event.keycode == KEY_ENTER):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if event.alt_pressed or event.meta_pressed or event.shift_pressed:
		return
	if GameManager.turning or UIManager.has_modal() or UIManager.main.modal_host.get_child_count() > 0:
		return
	var current := UIManager.current()
	var focus := get_viewport().gui_get_focus_owner()
	if not is_instance_valid(current) or focus is LineEdit or focus is TextEdit:
		return
	var career := current.show_nav and GameManager.has_career()
	if event.ctrl_pressed:
		if not career or event.keycode != KEY_F:
			return
		search()
	elif event.keycode == KEY_F1:
		help()
	elif event.keycode == KEY_F2 and current.screen_name != "settings" and (current.screen_name == "menu" or career):
		UIManager.push("settings")
	elif event.keycode == KEY_I and career and current.screen_name != "inbox":
		UIManager.push("inbox")
	elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
		if not current.show_nav or not GameManager.has_career():
			return
		UIManager.switch_area(UIManager.tabs()[event.keycode - KEY_1])
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END]:
		var scroll := current.scroll()
		if not is_instance_valid(scroll) or not scroll.is_visible_in_tree():
			return
		match event.keycode:
			KEY_HOME: scroll.scroll_vertical = 0
			KEY_END: scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
			KEY_PAGEUP: scroll.scroll_vertical -= roundi(scroll.size.y * 0.85)
			KEY_PAGEDOWN: scroll.scroll_vertical += roundi(scroll.size.y * 0.85)
	else:
		return
	get_viewport().set_input_as_handled()
