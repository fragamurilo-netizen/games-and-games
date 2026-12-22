class_name SettingsMenu
extends PanelContainer
## Menu de opções em abas, o mesmo na abertura e na pausa: Imagem, Som, Jogo, Interface, Câmera
## e mira, Acessibilidade e Controles. As abas e os itens vêm de data/ui/opcoes.json; as opções
## ficam em user://opcoes.cfg (Preferences.OPTIONS_PATH). O preferences.gd continua dono de
## load_options(), apply_options() e store(); este menu só soma as chaves novas da interface.
## A aba Controles abre o painel de teclas da câmera (scripts/ui/controls_panel.gd) quando existir.

signal closed
signal changed(options: Dictionary)

const UI := preload("res://scripts/ui/aurora.gd")
const Preferences := preload("res://scripts/ui/preferences.gd")
const SPEC_PATH := "res://data/ui/opcoes.json"
const CONTROLS_PANEL := "res://scripts/ui/controls_panel.gd"
## chaves novas desta tela (as do preferences.gd têm o padrão de lá)
const HUD_DEFAULTS := {
	"hud_escala": 1.0, "hud_opacidade": 1.0, "hud_modo": "completo", "hud_minimapa": true, "hud_bussola": true,
}
const EXTRA_DEFAULTS := {
	"limite_quadros": "0", "mudo_sem_foco": true, "pausar_sem_foco": true, "escolher_volta": true,
	"ombro": "direito",
}

var in_game := false
var _options: Dictionary
var _spec: Array = []
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _tab := 0
var _scroll: ScrollContainer
var _help_title: Label
var _help: Label
var _hint: Label
var _picker: OptionButton          ## qualidade gráfica (recebe o foco ao abrir)
var _controls: Control
var _reset: Button
var _preview: Preferences.Reticle


static func spec() -> Array:
	if not FileAccess.file_exists(SPEC_PATH):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	return (d as Dictionary).get("abas", []) if d is Dictionary else []


## Todas as opções: as do preferences.gd mais as chaves novas, lidas do mesmo arquivo.
static func load_all() -> Dictionary:
	var o := Preferences.load_options()
	var cf := ConfigFile.new()
	var ok := cf.load(Preferences.OPTIONS_PATH) == OK
	for src: Dictionary in [HUD_DEFAULTS, EXTRA_DEFAULTS]:
		for k: String in src:
			if not o.has(k):
				o[k] = cf.get_value("opcoes", k, src[k]) if ok else src[k]
	return o


## Aplica o que vale fora da partida (janela, som, quadros) e o que o preferences.gd já aplicava.
static func apply_all(o: Dictionary, apply_quality := true) -> void:
	Preferences.apply_options(o, apply_quality)
	Engine.max_fps = int(String(o.get("limite_quadros", "0")))


func _ready() -> void:
	theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -700
	offset_right = 700
	offset_top = -420
	offset_bottom = 420
	add_theme_stylebox_override("panel", UI.panel(20, UI.INK, UI.EDGE, 34, 28))
	_options = load_all()
	_spec = spec()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	add_child(col)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 22)
	header.add_child(UI.brand("OPÇÕES"))
	header.add_spacer(false)
	_hint = UI.label("Alterações salvas automaticamente", UI.BODY, 20, UI.DIM)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_hint)
	col.add_child(header)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	# abas na esquerda
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 300
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)
	for i in _spec.size():
		var aba: Dictionary = _spec[i]
		var b := _tab_button(String(aba.get("nome", "")), String(aba.get("icone", "info")), i)
		side.add_child(b)
		_tabs.append(b)
	side.add_spacer(false)
	# página da aba e, embaixo, a explicação do item em foco
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	body.add_child(right)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 22)
	_scroll.add_child(pad)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(pages)
	for aba: Dictionary in _spec:
		var page := _page(aba)
		pages.add_child(page)
		_pages.append(page)
	var help := PanelContainer.new()
	help.add_theme_stylebox_override("panel", UI.tile(Color("0f2133"), UI.EDGE, 20, 12))
	help.custom_minimum_size.y = 108
	right.add_child(help)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	help.add_child(hv)
	_help_title = UI.label("", UI.HEAD, 26, UI.TEAL)
	hv.add_child(_help_title)
	_help = UI.label("", UI.BODY, 20, UI.DIM)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_help)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	var info := "A qualidade gráfica vale a partir da próxima partida." if in_game else "Setas ou direcional navegam  ·  Q e E trocam de aba"
	var note := UI.label(info, UI.BODY, 21, UI.DIM)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(note)
	footer.add_spacer(false)
	_reset = UI.button("Restaurar padrão da aba", _restore_tab)
	_reset.custom_minimum_size.x = 280
	footer.add_child(_reset)
	var back := UI.button("Voltar", close, true)
	back.custom_minimum_size.x = 220
	footer.add_child(back)
	col.add_child(footer)
	_select_tab(0)


func _tab_button(text: String, icon: String, index: int) -> Button:
	var b := UI.button(text, _select_tab.bind(index))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 58
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_constant_override("h_separation", 14)
	var g := HudIcons.Glyph.new(icon, UI.DIM, 26.0)
	g.position = Vector2(16, 16)
	b.add_child(g)
	b.set_meta("glyph", g)
	b.text = "        " + text
	b.focus_entered.connect(func() -> void: _show_help(text, "Enter abre a aba."))
	return b


func _page(aba: Dictionary) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	page.add_child(UI.label(String(aba.get("nome", "")).to_upper(), UI.HEAD, 34, UI.TEAL))
	page.add_child(UI.rule())
	for it: Dictionary in aba.get("itens", []):
		_item(page, it)
	if String(aba.get("id", "")) == "camera":
		_preview = Preferences.Reticle.new()
		_preview.options = _options
		_preview.custom_minimum_size.y = 120
		page.add_child(_preview)
	return page


func _item(page: VBoxContainer, it: Dictionary) -> void:
	var key := String(it.get("chave", ""))
	var title := String(it.get("nome", key))
	var c: Control
	match String(it.get("tipo", "")):
		"chave":
			var b := CheckButton.new()
			b.text = title
			b.button_pressed = bool(_options.get(key, it.get("padrao", false)))
			b.toggled.connect(func(on: bool) -> void: _set_opt(key, on))
			c = b
			page.add_child(b)
		"lista":
			var row := _row(page, title)
			var ob := OptionButton.new()
			ob.custom_minimum_size.x = 230
			var vals := _values(it)
			var cur := str(_options.get(key, it.get("padrao", "")))
			for v: String in vals:
				ob.add_item(String(vals[v]))
				if v == cur:
					ob.select(ob.item_count - 1)
			ob.item_selected.connect(func(i: int) -> void:
				var v: String = vals.keys()[i]
				_set_opt(key, v)
				_focus_help(it, v))
			ob.get_popup().theme = UI.theme()
			row.add_child(ob)
			c = ob
			if key == "qualidade":
				_picker = ob
				ob.name = "Qualidade"
		"faixa":
			var row := _row(page, title)
			var lo := float(it.get("min", 0.0))
			var hi := float(it.get("max", 1.0))
			var fmt := String(it.get("formato", "pct"))
			var val := float(_options.get(key, it.get("padrao", lo)))
			var value := UI.label(_fmt(fmt, val), UI.MED, 24, UI.GOLD)
			row.add_child(value)
			var sl := HSlider.new()
			sl.min_value = lo
			sl.max_value = hi
			sl.step = (hi - lo) / 100.0
			sl.value = val
			sl.custom_minimum_size = Vector2(300, 28)
			sl.value_changed.connect(func(x: float) -> void:
				value.text = _fmt(fmt, x)
				_set_opt(key, x))
			page.add_child(sl)
			c = sl
		"botao":
			var b := UI.button(title, _action.bind(String(it.get("acao", ""))), true)
			b.custom_minimum_size = Vector2(360, 58)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			page.add_child(b)
			c = b
			if String(it.get("acao", "")) == "controles" and not ResourceLoader.exists(CONTROLS_PANEL):
				b.disabled = true
				it = it.duplicate()
				it["ajuda"] = "%s Chega junto com a reforma da câmera e dos controles." % String(it.get("ajuda", ""))
	if c == null:
		return
	c.accessibility_name = title
	if not c is HSlider:
		c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, 47)
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.set_meta("key", key)
	c.set_meta("item", it)
	c.focus_entered.connect(func() -> void:
		_focus_help(it, str(_options.get(key, "")))
		_scroll.ensure_control_visible(c))
	c.mouse_entered.connect(func() -> void: _focus_help(it, str(_options.get(key, ""))))


func _values(it: Dictionary) -> Dictionary:
	if String(it.get("valores_de", "")) == "mira":
		var out := {}
		for k: String in HudCrosshair.COLORS:
			out[k] = k.capitalize()
		return out
	return it.get("valores", {})


func _row(page: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UI.label(text, UI.BODY, 22)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	page.add_child(row)
	return row


static func _fmt(fmt: String, x: float) -> String:
	match fmt:
		"dec":
			return ("%.2f" % x).replace(".", ",")
		"graus":
			return "%d°" % roundi(x)
		"x":
			return ("%.1f×" % x).replace(".", ",")
	return "%d%%" % roundi(x * 100.0)


func _focus_help(it: Dictionary, val: String) -> void:
	var notas: Dictionary = it.get("notas", {})
	var txt := String(notas.get(val, ""))
	if txt.is_empty():
		txt = String(it.get("ajuda", ""))
	elif it.has("ajuda"):
		txt += "  " + String(it["ajuda"])
	_show_help(String(it.get("nome", "")), txt)


func _show_help(title: String, text: String) -> void:
	_help_title.text = title.to_upper()
	_help.text = text


func _select_tab(i: int) -> void:
	_tab = clampi(i, 0, _pages.size() - 1)
	for k in _pages.size():
		_pages[k].visible = k == _tab
		var active := k == _tab
		var b := _tabs[k]
		b.add_theme_stylebox_override("normal", UI.tile(Color("154143"), UI.TEAL) if active else UI.tile(UI.TILE))
		b.add_theme_color_override("font_color", UI.TEAL if active else UI.TXT)
		(b.get_meta("glyph") as HudIcons.Glyph).set_kind((b.get_meta("glyph") as HudIcons.Glyph).kind, UI.TEAL if active else UI.DIM)
	_scroll.scroll_vertical = 0
	var aba: Dictionary = _spec[_tab] if _tab < _spec.size() else {}
	_reset.disabled = (aba.get("itens", []) as Array).all(func(it: Dictionary) -> bool: return String(it.get("chave", "")).is_empty())
	var first := _first_control(_pages[_tab]) if not _pages.is_empty() else null
	if first:
		_focus_help(first.get_meta("item"), str(_options.get(String(first.get_meta("key")), "")))


func _first_control(page: Control) -> Control:
	for c in page.get_children():
		if c.has_meta("item"):
			return c
		for cc in c.get_children():
			if cc is Control and cc.has_meta("item"):
				return cc
	return null


func _restore_tab() -> void:
	var aba: Dictionary = _spec[_tab]
	for it: Dictionary in aba.get("itens", []):
		var key := String(it.get("chave", ""))
		if not key.is_empty() and it.has("padrao"):
			_options[key] = it["padrao"]
	_save()
	# remonta a página com os valores de volta ao padrão
	var page := _page(aba)
	var old := _pages[_tab]
	old.add_sibling(page)
	old.queue_free()
	_pages[_tab] = page
	_select_tab(_tab)
	_hint.text = "Padrão de %s restaurado" % String(aba.get("nome", "")).to_lower()


func _action(id: String) -> void:
	if id == "controles" and ResourceLoader.exists(CONTROLS_PANEL):
		_controls = (load(CONTROLS_PANEL) as GDScript).new()
		if _controls.has_method("setup"):
			_controls.call("setup", _options)
		if _controls.has_signal("option_changed"):
			_controls.connect("option_changed", _set_opt)
		_controls.connect("closed", _controls_closed)
		get_parent().add_child(_controls)
		hide()
		if _controls.has_method("open"):
			_controls.call("open")


func _controls_closed() -> void:
	if is_instance_valid(_controls):
		_controls.queue_free()
	_controls = null
	show()
	_tabs[_tab].grab_focus()


func open() -> void:
	# a tecla V (ou o ombro na tecla K) pode ter mudado alguma opção depois que o menu foi montado
	var fresh := load_all()
	for k: String in ["visao", "ombro"]:
		if fresh.has(k) and fresh[k] != _options.get(k):
			_options[k] = fresh[k]
			_sync(k)
	show()
	_select_tab(0)
	if _picker:
		_picker.grab_focus()
	else:
		_tabs[0].grab_focus()


func _sync(key: String) -> void:
	for page in _pages:
		for c in page.find_children("*", "OptionButton", true, false):
			if c.get_meta("key", "") == key:
				var vals := _values(c.get_meta("item"))
				(c as OptionButton).select(vals.keys().find(str(_options[key])))


func close() -> void:
	hide()
	closed.emit()


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	# Q / E (ou LB / RB) trocam de aba
	var step := 0
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if (ev as InputEventKey).keycode == KEY_Q:
			step = -1
		elif (ev as InputEventKey).keycode == KEY_E:
			step = 1
	elif ev is InputEventJoypadButton and ev.pressed:
		if (ev as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif (ev as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	if step != 0:
		_select_tab(wrapi(_tab + step, 0, _pages.size()))
		_tabs[_tab].grab_focus()
		get_viewport().set_input_as_handled()


func _set_opt(key: String, val: Variant) -> void:
	_options[key] = val
	_save()
	apply_all(_options, not in_game)
	if _preview:
		_preview.queue_redraw()
	changed.emit(_options)


func _save() -> void:
	# parte do que já está no arquivo: outras telas (painel de controles) gravam chaves próprias
	var cf := ConfigFile.new()
	cf.load(Preferences.OPTIONS_PATH)
	for k: String in _options:
		cf.set_value("opcoes", k, _options[k])
	if cf.save(Preferences.OPTIONS_PATH) != OK:
		_hint.text = "Não foi possível salvar as opções neste dispositivo."
		_hint.add_theme_color_override("font_color", UI.ACCENT)
