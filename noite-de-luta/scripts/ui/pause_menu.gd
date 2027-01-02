class_name PauseMenu
extends Control
## A pausa da luta, no celular e no computador. A luta parada vira a foto do cartaz, impressa em duas tintas, e
## o menu ocupa a coluna ao lado (em pé, a parte de baixo). Golpes, números e ajustes abrem na própria coluna;
## nos gráficos a foto volta às cores da luta, para o ajuste aparecer na hora. Serve ao MMA e ao boxe.
##
## Quem abre passa: `stage` (Callable que devolve o Control com a luta), `head` (o que vai no alto: round e
## relógio), `lines`, `jump` (a `key` da linha ou da página que já abre), `hide` (o que some enquanto a pausa está na tela) e
## `closed`. Cada linha é um dicionário com `title` e um destes:
##   go    fecha a pausa e faz (`drop` = sem soltar a luta antes, para quem vai sair dela)
##   stay  faz sem fechar; o que devolver vira o nome da linha
##   lines outra lista de linhas, com `title` no alto
##   page  Callable(menu, aba) que monta uma página; `tabs` são as abas dela
## `tint` pinta o filete do corner ao lado do nome.

const PRINT := preload("res://scripts/ui/poster/pausa.gdshader")
const TORN := 38.0
const SLIDE_S := 0.18

var spec := {}
var _path: Array[Dictionary] = []
var _photo := ColorRect.new()
var _mat := ShaderMaterial.new()
var _board: Control
var _hint: Label
var _buttons: Array[PosterButton] = []
var _window := Rect2()
var _ink := 0.0
var _tw: Tween
var _done := false
var _seen: Array = []
var _hidden: Array[CanvasItem] = []


static func open(what: Dictionary) -> PauseMenu:
	var m := PauseMenu.new()
	m.spec = what
	m.name = "Pausa"
	# A luta deitada num celular em pé (boxe em tela cheia) leva o menu junto.
	var stage := m._stage()
	var turn := stage.get_global_transform().get_rotation() if stage != null else 0.0
	UIManager.show_cover(m)
	if absf(turn) > 0.1:
		var view := m.get_viewport_rect().size
		m.set_anchors_preset(Control.PRESET_TOP_LEFT)
		m.rotation = PI * 0.5
		m.position = Vector2(view.x, 0.0)
		m.size = Vector2(view.y, view.x)
	return m


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mat.shader = PRINT
	_photo.material = _mat
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_photo)


func _ready() -> void:
	for n: Variant in spec.get("hide", []):
		if is_instance_valid(n) and n is CanvasItem and (n as CanvasItem).visible:
			(n as CanvasItem).visible = false
			_hidden.append(n)
	_path = [{"title": "", "lines": spec.lines}]
	resized.connect(_build)
	for i in (spec.lines as Array).size():
		if String(spec.get("jump", "")) == "" or spec.lines[i].get("key", "") != spec.jump:
			continue
		_path[0]["at"] = i
		if spec.lines[i].has("lines"):
			_path.append({"title": spec.lines[i].title, "lines": spec.lines[i].lines})
		elif spec.lines[i].has("page"):
			_path.append(_page_of(spec.lines[i]))
	_build()


func _stage() -> Control:
	var ask: Callable = spec.stage
	if _done or not ask.is_valid():
		return null
	var s: Variant = ask.call()
	return s if is_instance_valid(s) else null


## Um ajuste pode trocar a vista ou o tamanho do palco com a pausa aberta: a foto acompanha.
func _process(_delta: float) -> void:
	var s := _stage()
	var now := [s.get_global_transform(), s.size] if s != null else []
	if now != _seen:
		_seen = now
		_aim()


func _exit_tree() -> void:
	_finish(true)


# --- Sair --------------------------------------------------------------------------------------

func leave(then := Callable(), resume := true) -> void:
	if _done:
		return
	_finish(resume)
	if UIManager.top_modal() == get_parent():
		UIManager.close_modal()
	if then.is_valid():
		then.call()


func _finish(resume: bool) -> void:
	if _done:
		return
	_done = true
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	var closed: Callable = spec.get("closed", Callable())
	if resume and closed.is_valid():
		closed.call()


## Voltar (Android, Esc, B do controle): uma página por vez; na primeira, a luta segue.
func step_back() -> bool:
	if _path.size() > 1:
		_path.pop_back()
		_build()
	else:
		leave()
	return true


func _input(event: InputEvent) -> void:
	if _done or UIManager.top_modal() != get_parent():
		return
	if event is InputEventKey and event.pressed and event.keycode in [KEY_UP, KEY_DOWN] and _nudge_text(1 if event.keycode == KEY_DOWN else -1):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventJoypadButton or not event.pressed:
		return
	match event.button_index:
		JOY_BUTTON_START:
			leave()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var at: Dictionary = _path.back()
			var tabs: Array = at.get("tabs", [])
			if tabs.size() < 2:
				return
			var i := 0
			for k in tabs.size():
				if tabs[k][0] == at.tab:
					i = k
			_turn_to(String(tabs[posmod(i + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), tabs.size())][0]))
		_:
			return
	get_viewport().set_input_as_handled()


## Página de leitura (golpes, números): cima e baixo rolam o texto, no teclado e no controle.
func _nudge_text(dir: int) -> bool:
	var back := get_viewport().gui_get_focus_owner()
	if back == null or back.name != &"Voltar" or not _path.back().has("page"):
		return false
	for sc: Node in _board.find_children("*", "ScrollContainer", true, false):
		if (sc as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and sc.get_child(0).size.y > (sc as Control).size.y + 2.0:
			var was := (sc as ScrollContainer).scroll_vertical
			(sc as ScrollContainer).scroll_vertical += dir * 90
			return (sc as ScrollContainer).scroll_vertical != was
	return false


# --- Quadro ------------------------------------------------------------------------------------

func _wide() -> bool:
	return size.x > size.y * 1.1


## A área do menu e o quadro da foto para a página da vez.
func _split(reading: bool) -> Array[Rect2]:
	if _wide():
		var col := clampf(size.x * (0.56 if reading else 0.40), 470.0 if reading else 380.0, 1040.0 if reading else 760.0)
		return [Rect2(0, 0, col, size.y), Rect2(col, 0, size.x - col, size.y)]
	var h := roundf(size.y * (0.24 if reading else 0.34))
	return [Rect2(0, h, size.x, size.y - h), Rect2(0, 0, size.x, h)]


func _build() -> void:
	if size.x < 50.0 or _done:
		return
	var at: Dictionary = _path.back()
	var reading := at.has("page")
	var parts := _split(reading)
	var old := _board
	_buttons.clear()
	_hint = null
	_board = MarginContainer.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	_board.position = parts[0].position
	_board.size = parts[0].size
	var safe: Rect2 = UIManager.main.safe_margins() if rotation == 0.0 else Rect2()
	var gutter := 24.0 if size.x < 760.0 else clampf(size.x * 0.042, 24.0, 84.0)
	_board.add_theme_constant_override(&"margin_left", roundi(gutter + safe.position.x))
	_board.add_theme_constant_override(&"margin_right", roundi(gutter * 0.7 if _wide() else gutter))
	_board.add_theme_constant_override(&"margin_top", roundi((16.0 if size.y < 620.0 else 36.0) + safe.position.y) if _wide() else 6)
	_board.add_theme_constant_override(&"margin_bottom", roundi((12.0 if size.y < 620.0 else 30.0) + safe.size.y))
	var v := UIKit.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(v)
	if reading:
		_reading(v, at)
	else:
		_list(v, at, parts[0].size)
	if is_instance_valid(old):
		old.queue_free()
	_slide(parts[1], 0.0 if reading and at.get("tab", "") == "graficos" else 1.0)
	_enter()


## Lista de linhas em letra de cartaz: a altura livre manda no tamanho.
func _list(v: VBoxContainer, at: Dictionary, room: Vector2) -> void:
	var lines: Array = at.lines
	var root := _path.size() == 1
	var free := room.y - _board.get_theme_constant(&"margin_top") - _board.get_theme_constant(&"margin_bottom")
	var most := 92.0 if AppSettings.only_3d() else (72.0 if _wide() else 84.0)
	var rows := lines.size() + 1.35
	var px := clampi(floori(free / rows / (PosterLabel.CAP + 0.36)), 30, int(most))
	if root:
		var head := PosterLabel.make(String(spec.get("head", I18n.t("Pausa"))), roundi(px * 0.8), UIColors.D_MUTED, 104.0)
		v.add_child(head)
	else:
		v.add_child(_title(String(at.title)))
	v.add_child(UIKit.gap(roundi(px * 0.16)))
	for i in lines.size():
		v.add_child(_line(lines[i], px, i))
	v.add_child(UIKit.spacer())
	_wire()


func _line(line: Dictionary, px: int, i: int) -> Control:
	var b := PosterButton.make(String(line.title), px, _press.bind(line, i))
	b.name = "Linha%d" % i
	b.spill = Vector2(14, 14)
	b.focus_entered.connect(_choose.bind(b))
	_buttons.append(b)
	b.set_meta(&"at", i)
	if not line.has("tint"):
		return b
	var row := UIKit.hbox(14)
	var mark := ColorRect.new()
	mark.color = line.tint
	mark.custom_minimum_size.x = 10
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UIKit.margin(mark, 0, 10, 0, 10))
	b.spill = Vector2(4, 14)
	row.add_child(b)
	return row


func _choose(b: PosterButton) -> void:
	for other in _buttons:
		other.chosen = other == b
	_path.back()["at"] = int(b.get_meta(&"at"))


func _wire() -> void:
	for i in _buttons.size():
		var b := _buttons[i]
		b.focus_neighbor_top = b.get_path_to(_buttons[posmod(i - 1, _buttons.size())])
		b.focus_neighbor_bottom = b.get_path_to(_buttons[posmod(i + 1, _buttons.size())])


func _press(line: Dictionary, i: int) -> void:
	_path.back()["at"] = i
	if line.get("back", false):
		step_back()
	elif line.has("lines"):
		_path.append({"title": line.title + "?" if line.get("ask", false) else line.title, "lines": line.lines})
		_build()
	elif line.has("page"):
		_path.append(_page_of(line))
		_build()
	elif line.has("stay"):
		var said: Variant = (line.stay as Callable).call()
		if said is String:
			line.title = said
			_buttons[i].title = said
	else:
		leave(line.get("go", Callable()), not line.get("drop", false))


# --- Páginas -----------------------------------------------------------------------------------

static func _page_of(line: Dictionary) -> Dictionary:
	var tabs: Array = line.get("tabs", [])
	return {"title": line.title, "page": line.page, "tabs": tabs, "tab": String(line.get("tab", tabs[0][0] if not tabs.is_empty() else ""))}


func _title(words: String) -> Control:
	var row := UIKit.hbox(14)
	var back := UIKit.icon_button("back", step_back, I18n.t("Voltar"))
	back.name = "Voltar"
	back.add_theme_stylebox_override(&"focus", TapeBox.make(UIColors.L_RED, 0, 0, 5.0))
	row.add_child(back)
	var t := PosterLabel.make(words, 44 if size.y > 620.0 else 38, UIColors.D_TEXT, 92.0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return UIKit.margin(row, -14, 0, 0, 0)


func _reading(v: VBoxContainer, at: Dictionary) -> void:
	v.add_child(_title(String(at.title)))
	var tabs: Array = at.tabs
	if tabs.size() > 1:
		v.add_child(_strip(tabs, String(at.tab)))
		v.add_child(UIKit.gap(8))
	var body: Control = (at.page as Callable).call(self, String(at.tab))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	v.add_child(sc)
	# A fita passa dos lados da linha: a rolagem não pode cortá-la.
	var inner := UIKit.margin(body, 14, 0, 14, 12)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inner)
	if body is OptionList:
		var list := body as OptionList
		if list.foot != null:
			v.add_child(UIKit.margin(list.foot, 14, 8, 14, 0))
		list.unfolded.connect(func(row: OptionRow):
			await get_tree().process_frame
			if not is_instance_valid(row) or not is_instance_valid(sc) or not row.opened:
				return
			var seen := row.kids.filter(func(k: OptionRow) -> bool: return k.visible)
			if not seen.is_empty():
				sc.ensure_control_visible(seen.back())
			sc.ensure_control_visible(row))
		_hint = UIKit.label("", "Small", true)
		_hint.custom_minimum_size.y = 62
		_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_hint.add_theme_color_override(&"font_color", UIColors.D_MUTED)
		v.add_child(UIKit.margin(_hint, 14, 0, 14, 0))
		list.hinted.connect(func(words: String):
			if is_instance_valid(_hint):
				_hint.text = words)


## Abas de uma página; se os nomes não cabem, a faixa rola.
func _strip(tabs: Array, now: String) -> Control:
	var font := get_theme_font(&"font", &"TabButton")
	var px := get_theme_font_size(&"font_size", &"TabButton")
	var need := 0.0
	for it: Array in tabs:
		need += font.get_string_size(I18n.t(String(it[1])).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0
	var room := _board.size.x - _board.get_theme_constant(&"margin_left") - _board.get_theme_constant(&"margin_right")
	return UIKit.scroll_tabs(tabs, now, _turn_to) if need > room else UIKit.tabs(tabs, now, _turn_to)


func _turn_to(tab: String) -> void:
	if _path.back().get("tab", "") == tab:
		return
	_path.back()["tab"] = tab
	_build.call_deferred()


# --- Foto --------------------------------------------------------------------------------------

func _enter() -> void:
	var at: Dictionary = _path.back()
	if at.has("page"):
		_focus_page.call_deferred()
	elif not _buttons.is_empty():
		var b := _buttons[clampi(int(at.get("at", 0)), 0, _buttons.size() - 1)]
		b.chosen = true
		b.grab_focus.call_deferred()
	if Anim.on():
		_board.modulate.a = 0.0
		var from := 18.0 if _path.size() > 1 else -18.0
		var x := _board.position.x
		_board.position.x = x + from
		var tw := _board.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_board, "modulate:a", 1.0, 0.1)
		tw.tween_property(_board, "position:x", x, 0.14)


## No dedo nada começa escolhido; com teclado ou controle, a primeira linha da página.
func _focus_page() -> void:
	if not is_instance_valid(_board):
		return
	for b: Node in _board.find_children("*", "OptionRow", true, false):
		if not DisplayServer.is_touchscreen_available() or UIManager.main.controller.active:
			(b as Control).grab_focus()
			return
		break
	var back := _board.find_child("Voltar", true, false) as Control
	if back != null:
		back.grab_focus()


func _slide(to: Rect2, ink: float) -> void:
	if _tw != null:
		_tw.kill()
	var first := not _window.has_area()
	if first:
		_window = to
	if not Anim.on():
		_window = to
		_ink = ink
		_aim()
		return
	var from := _window
	var from_ink := _ink
	_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_method(func(k: float):
		_window = Rect2(from.position.lerp(to.position, k), from.size.lerp(to.size, k))
		_ink = lerpf(from_ink, ink, k)
		_aim(), 0.0, 1.0, SLIDE_S)
	_aim()


## Diz ao shader onde fica o quadro e que pedaço da tela aparece nele: o palco inteiro, sem distorcer, centrado.
func _aim() -> void:
	var stage := _stage()
	var w := _window
	var wide := _wide()
	_mat.set_shader_parameter(&"window", Vector4(w.position.x, w.position.y, w.size.x, w.size.y))
	_mat.set_shader_parameter(&"torn", Vector4(TORN, 0, 0, 0) if wide else Vector4(0, 0, 0, TORN))
	_mat.set_shader_parameter(&"ink", _ink)
	if stage == null or stage.size.x < 4.0 or stage.size.y < 4.0 or w.size.x < 1.0 or w.size.y < 1.0:
		return
	var k := maxf(w.size.x / stage.size.x, w.size.y / stage.size.y)
	var xf := stage.get_global_transform()
	var view := get_viewport_rect().size
	var corner := xf * (stage.size * 0.5 - w.size * 0.5 / k)
	_mat.set_shader_parameter(&"from", corner / view)
	_mat.set_shader_parameter(&"along_x", xf.basis_xform(Vector2(1.0 / k, 0.0)) / view)
	_mat.set_shader_parameter(&"along_y", xf.basis_xform(Vector2(0.0, 1.0 / k)) / view)


# --- Páginas prontas ---------------------------------------------------------------------------

## As opções do jogo, iguais às do menu, com o que só vale na luta aberta.
static func options_line(live: Dictionary) -> Dictionary:
	return {"title": I18n.t("Opções"), "tabs": [["graficos", "Gráficos"], ["som", "Som"], ["controles", "Controles"], ["luta", "Luta"]],
		"page": func(_menu: PauseMenu, tab: String) -> Control:
			match tab:
				"som":
					return GameOptions.sound(live)
				"controles":
					return GameOptions.controls(live)
				"luta":
					return GameOptions.fight(live)
			return GameOptions.graphics(live)}


## A lista de golpes, aberta na posição em que a luta parou.
static func moves_line(tab: int, gamepad: bool, first := "") -> Dictionary:
	var tabs: Array = []
	for i: int in ControlGuide.chapters(first):
		tabs.append([str(i), ControlGuide.PAGES[i][0]])
	return {"title": I18n.t("Golpes"), "tabs": tabs, "tab": str(tab) if first == "" else String(tabs[0][0]),
		"page": func(_menu: PauseMenu, key: String) -> Control: return ControlGuide.page(int(key), gamepad)}


## Pergunta antes de largar a luta.
static func ask_line(title: String, yes: String, go: Callable, drop := true) -> Dictionary:
	return {"title": title, "ask": true, "lines": [{"title": yes, "go": go, "drop": drop}, {"title": I18n.t("Voltar"), "back": true}]}
