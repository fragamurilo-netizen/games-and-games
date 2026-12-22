class_name Hud
extends CanvasLayer
## Interface da partida. Visual próprio, limpo e discreto, que some do caminho e deixa a cidade
## aparecer: texto branco com sombra, painéis escuros translúcidos só onde precisa, tipografia
## Barlow (condensada nos números) e um acento coral do pôr do sol de Porto Aurora.
##   · canto de cima à esquerda: vida e fôlego (barrinhas finas com ícone) e, embaixo, as dicas
##     e avisos em caixas escuras
##   · em cima no meio: bússola em arco, com o destino marcado e a casa
##   · canto de cima à direita: hora e data, estrelas de procurado, dinheiro; as entradas e
##     saídas de dinheiro aparecem uma a uma logo abaixo, na direita
##   · canto de baixo à esquerda: ficha do veículo (só dirigindo), minimapa arredondado que gira
##     com a câmera, rota do GPS até o destino marcado e a distância que falta
##   · canto de baixo à direita: ações disponíveis empilhadas (texto + tecla) e, embaixo, a arma
##     com a munição ou o velocímetro quando está dirigindo
##   · mira no lugar do cursor com arma de fogo ou de arremesso (hud_crosshair.gd)
##   · roda de armas (segurar Tab), dossiê do binóculo, menu do táxi e pausa com os comandos

const UI := preload("res://scripts/ui/aurora.gd")
const Preferences := preload("res://scripts/ui/preferences.gd")
# Separado para que o HUD não retenha o grafo de scripts do trânsito ao encerrar.
const MiniMap := preload("res://scripts/ui/minimap.gd")
const ACCENT := UI.ACCENT
const ROUTE := MiniMap.ROUTE
const TEAL := UI.TEAL
const PANEL := UI.PANEL
const TXT := UI.TXT
const DIM := UI.DIM
const KIND_COL := {"crime": Color("ff4d5a"), "dinheiro": Color("58d68d"), "info": Color(0.9, 0.9, 0.9), "arma": Color("f5b041"), "missao": ACCENT}
const MAP_SIZE := Vector2(398, 246)
const MARGIN := 34.0

var game: Node
var f_cond: Font
var f_body: Font
var f_med: Font
var root: Control
var map: MiniMap
var map_mat: ShaderMaterial          ## borda do minimapa (pisca vermelho e azul com polícia atrás)
var map_view: SubViewport
var map_holder: Control
var lbl_place: Label
var lbl_dist: Label
var lbl_time: Label
var lbl_date: Label
var lbl_money: Label
var stars: Stars
var vitals: Vitals
var compass: Compass
var toasts: VBoxContainer
var ledger: VBoxContainer           # entradas e saídas de dinheiro (direita)
var prompt_box: VBoxContainer
var _hold_bar: ProgressBar
var weapon_box: VBoxContainer
var lbl_weapon: Label
var lbl_ammo: Label
var speedo: Speedometer
var car_card: PanelContainer
var lbl_car: Label
var lbl_car_sub: Label
var wheel: WeaponWheel
var crosshair: HudCrosshair           # mira na tela com arma de fogo ou de arremesso
var dossier: PanelContainer
var dossier_body: VBoxContainer
var taxi_panel: PanelContainer
var taxi_list: VBoxContainer
var _taxi_pick := 0
var _taxi_buttons: Array[Button] = []
var _prompt_text := ""
var _pause_grid: GridContainer
var _pause_hint: Label
var _resume: Button
var _preferences: Preferences
var _pause_body: HBoxContainer
var _pause_detail: Label
var _pause_tabs: Array[Button] = []
var _pause_section := 0
var _settings_button: Button
var _exit_button: Button
var _exit_prompt: PanelContainer
var _exit_cancel: Button
var _reduce_motion := false
var _map_tick := 0.0
var _clock_tick := 0.0
var pause: Control
var intro: Control
var bubbles: Control
var dialogue: DialogueBox             # retrato + fala dos personagens da história
var waypoint_name := ""               # nome do lugar, quando o destino veio de um ícone do mapa
var waypoint := Vector3.INF           # destino marcado no mapa (botão direito no mapa M)
var route := PackedVector3Array()     # rota do GPS (mundo)
var route_len := 0.0
var gps := preload("res://scripts/ui/gps_navigation.gd").new()
var _bubble_pool: Array = []
var _money_shown := -1
var _dossier_id := -1


func setup(g: Node) -> void:
	game = g
	gps.probe = _gps_probe
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_cond = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	f_med = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	f_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	bubbles = Control.new()
	bubbles.set_anchors_preset(Control.PRESET_FULL_RECT)
	bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bubbles)
	_build_map()
	_build_vitals()
	_build_compass()
	_build_status()
	_build_toasts()
	_build_prompt()
	_build_weapon()
	_build_dossier()
	_build_taxi()
	_build_pause()
	_build_intro()
	dialogue = DialogueBox.new()
	root.add_child(dialogue)
	dialogue.setup(f_cond, f_body, f_med)
	crosshair = HudCrosshair.new()
	root.add_child(crosshair)
	crosshair.setup(game, f_cond)
	wheel = WeaponWheel.new()
	root.add_child(wheel)
	wheel.setup(game, f_cond, f_med, f_body)
	Bus.money_changed.connect(func(_m: int) -> void: _bump_money())


# ------------------------------------------------------------------ peças

static func panel_style(radius := 12, col := PANEL, border := UI.EDGE) -> StyleBoxFlat:
	return UI.panel(radius, col, border)


func label(text: String, font: Font, size: int, col := TXT, shadow := true) -> Label:
	return UI.label(text, font, size, col, shadow)


## Põe um Control preso a um canto da tela, com deslocamento em pixels a partir dele.
func _pin(c: Control, preset: int, pos: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + sz.x
	c.offset_bottom = pos.y + sz.y


func _build_map() -> void:
	map_holder = Control.new()
	map_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(map_holder, Control.PRESET_BOTTOM_LEFT, Vector2(MARGIN, -MARGIN - MAP_SIZE.y), MAP_SIZE)
	root.add_child(map_holder)
	map_view = SubViewport.new()
	map_view.size = Vector2i(MAP_SIZE)
	map_view.transparent_bg = true
	map_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	map_holder.add_child(map_view)
	map = MiniMap.new()
	map.size = MAP_SIZE
	map.game = game
	map_view.add_child(map)
	map.build_image()
	var tr := TextureRect.new()
	tr.texture = map_view.get_texture()
	tr.size = MAP_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec2 size = vec2(360.0, 214.0);
uniform float radius = 16.0;
uniform vec4 border : source_color = vec4(1.0, 1.0, 1.0, 0.18);
uniform vec4 alert : source_color = vec4(0.0);
float sd_round(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = sd_round(p, size * 0.5 - 1.0, radius);
	vec4 c = texture(TEXTURE, UV);
	float inside = 1.0 - smoothstep(-0.8, 0.8, d);
	float edge = 1.0 - smoothstep(0.0, 1.4, abs(d + 1.2));
	vec3 rgb = mix(c.rgb, border.rgb, edge * border.a * 3.0);
	float ring = 1.0 - smoothstep(0.0, 7.0, abs(d + 4.0));
	rgb = mix(rgb, alert.rgb, ring * alert.a);
	float vig = smoothstep(0.0, -36.0, d);
	COLOR = vec4(rgb * mix(0.78, 1.0, vig), max(c.a, 0.93) * inside);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("size", MAP_SIZE)
	tr.material = m
	map_mat = m
	map_holder.add_child(tr)
	# distância até o destino (em cima, à esquerda, dentro do mapa)
	lbl_dist = label("", f_cond, 21, TXT, false)
	var distance_style := panel_style(5, Color("101926ed"), ROUTE)
	distance_style.content_margin_left = 10
	distance_style.content_margin_right = 10
	distance_style.content_margin_top = 2
	distance_style.content_margin_bottom = 3
	distance_style.border_width_left = 4
	distance_style.shadow_size = 3
	lbl_dist.add_theme_stylebox_override("normal", distance_style)
	lbl_dist.position = Vector2(10, 9)
	lbl_dist.visible = false
	map_holder.add_child(lbl_dist)
	# rua / lugar numa faixa escura embaixo do mapa
	lbl_place = label("", f_med, 21, TXT, false)
	var place_style := panel_style(6, Color("101926eb"))
	place_style.content_margin_top = 4
	place_style.content_margin_bottom = 5
	place_style.shadow_size = 2
	lbl_place.add_theme_stylebox_override("normal", place_style)
	lbl_place.position = Vector2(0, MAP_SIZE.y + 5)
	lbl_place.size = Vector2(MAP_SIZE.x, 36)
	lbl_place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_place.clip_text = true
	map_holder.add_child(lbl_place)
	map_holder.offset_top -= 40
	map_holder.offset_bottom -= 40
	# ficha do veículo, logo acima do mapa (só dirigindo)
	car_card = PanelContainer.new()
	var cs := panel_style(6, Color(0.05, 0.06, 0.08, 0.82))
	cs.content_margin_top = 6
	cs.content_margin_bottom = 7
	cs.content_margin_left = 14
	cs.content_margin_right = 14
	cs.shadow_size = 4
	car_card.add_theme_stylebox_override("panel", cs)
	car_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	car_card.position = Vector2(0, -70)
	car_card.custom_minimum_size = Vector2(220, 0)
	car_card.visible = false
	map_holder.add_child(car_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", -4)
	car_card.add_child(cv)
	lbl_car = label("", f_cond, 24, TXT, false)
	cv.add_child(lbl_car)
	lbl_car_sub = label("", f_med, 17, DIM, false)
	cv.add_child(lbl_car_sub)


func _build_vitals() -> void:
	vitals = Vitals.new()
	vitals.font = f_cond
	_pin(vitals, Control.PRESET_TOP_LEFT, Vector2(MARGIN, MARGIN - 6), Vector2(260, 70))
	root.add_child(vitals)


func _build_compass() -> void:
	compass = Compass.new()
	compass.hud = self
	_pin(compass, Control.PRESET_CENTER_TOP, Vector2(-230, 14), Vector2(460, 50))
	root.add_child(compass)


func _build_status() -> void:
	var box := VBoxContainer.new()
	_pin(box, Control.PRESET_TOP_RIGHT, Vector2(-MARGIN - 420, MARGIN - 10), Vector2(420, 200))
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clock_panel := PanelContainer.new()
	clock_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clock_style := panel_style(12, UI.PANEL)
	clock_style.content_margin_top = 4
	clock_style.content_margin_bottom = 5
	clock_style.shadow_size = 3
	clock_panel.add_theme_stylebox_override("panel", clock_style)
	box.add_child(clock_panel)
	clock_panel.add_child(top)
	lbl_date = label("", f_med, 22, DIM, false)
	lbl_date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lbl_date)
	lbl_time = label("07:00", f_cond, 34, TEAL, false)
	top.add_child(lbl_time)
	stars = Stars.new()
	stars.visible = false
	stars.custom_minimum_size = Vector2(420, 34)
	box.add_child(stars)
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_END
	mrow.add_theme_constant_override("separation", 10)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var balance := PanelContainer.new()
	balance.size_flags_horizontal = Control.SIZE_SHRINK_END
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance.add_theme_stylebox_override("panel", UI.tile(UI.PANEL, UI.EDGE, 16, 4))
	box.add_child(balance)
	balance.add_child(mrow)
	lbl_money = label("R$ 0", f_cond, 34, TXT, false)
	lbl_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_money.pivot_offset = Vector2(32, 20)
	mrow.add_child(lbl_money)
	var wallet := Badge.new()
	wallet.kind = "carteira"
	wallet.custom_minimum_size = Vector2(30, 30)
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(wallet)
	ledger = VBoxContainer.new()
	_pin(ledger, Control.PRESET_TOP_RIGHT, Vector2(-MARGIN - 420, MARGIN + 152), Vector2(420, 200))
	ledger.add_theme_constant_override("separation", 2)
	ledger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ledger)


func _build_toasts() -> void:
	toasts = VBoxContainer.new()
	_pin(toasts, Control.PRESET_TOP_LEFT, Vector2(MARGIN, MARGIN + 74), Vector2(480, 420))
	toasts.add_theme_constant_override("separation", 8)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)


func _build_prompt() -> void:
	prompt_box = VBoxContainer.new()
	_pin(prompt_box, Control.PRESET_BOTTOM_RIGHT, Vector2(-MARGIN - 520, -MARGIN - 470), Vector2(520, 200))
	prompt_box.alignment = BoxContainer.ALIGNMENT_END
	prompt_box.add_theme_constant_override("separation", 4)
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_box)


func _build_weapon() -> void:
	speedo = Speedometer.new()
	speedo.setup(f_cond, f_med, f_body)
	_pin(speedo, Control.PRESET_BOTTOM_RIGHT, Vector2(-MARGIN - 270, -MARGIN - 270), Vector2(270, 270))
	speedo.visible = false
	root.add_child(speedo)
	weapon_box = VBoxContainer.new()
	_pin(weapon_box, Control.PRESET_BOTTOM_RIGHT, Vector2(-MARGIN - 420, -MARGIN - 90), Vector2(420, 90))
	weapon_box.alignment = BoxContainer.ALIGNMENT_END
	weapon_box.add_theme_constant_override("separation", -6)
	weapon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(weapon_box)
	lbl_weapon = label("PUNHOS", f_cond, 32)
	lbl_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_box.add_child(lbl_weapon)
	lbl_ammo = label("", f_med, 22, DIM)
	lbl_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_box.add_child(lbl_ammo)


func _build_dossier() -> void:
	dossier = PanelContainer.new()
	dossier.add_theme_stylebox_override("panel", UI.panel(16, UI.PANEL, UI.EDGE, 22, 18))
	_pin(dossier, Control.PRESET_CENTER_RIGHT, Vector2(-608, 0), Vector2(570, 0))
	dossier.grow_vertical = Control.GROW_DIRECTION_BOTH
	dossier.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dossier.visible = false
	dossier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dossier)
	dossier_body = VBoxContainer.new()
	dossier_body.add_theme_constant_override("separation", 4)
	dossier.add_child(dossier_body)


func _build_taxi() -> void:
	taxi_panel = PanelContainer.new()
	taxi_panel.add_theme_stylebox_override("panel", UI.panel(18, UI.PANEL, UI.EDGE, 22, 22))
	_pin(taxi_panel, Control.PRESET_CENTER_LEFT, Vector2(62, 0), Vector2(584, 0))
	taxi_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	taxi_panel.visible = false
	root.add_child(taxi_panel)
	taxi_list = VBoxContainer.new()
	taxi_list.add_theme_constant_override("separation", 9)
	taxi_panel.add_child(taxi_list)


func _build_pause() -> void:
	pause = Control.new()
	pause.theme = UI.theme()
	pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause.visible = false
	root.add_child(pause)
	var bg := ColorRect.new()
	bg.color = Color(UI.INK, 0.74)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause.add_child(bg)
	_pause_body = HBoxContainer.new()
	_pin(_pause_body, Control.PRESET_CENTER, Vector2(-760, -422), Vector2(1520, 844))
	_pause_body.add_theme_constant_override("separation", 26)
	pause.add_child(_pause_body)
	var actions := _pause_column(430)
	actions.add_child(UI.brand("CIDADES VIVAS"))
	actions.add_child(UI.label("PAUSA", f_cond, 72))
	_pause_detail = UI.label("", f_body, 22, UI.TEAL)
	_pause_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_detail.custom_minimum_size.y = 64
	actions.add_child(_pause_detail)
	_resume = _pause_action("Continuar", actions, toggle_pause, true)
	_pause_action("Salvar partida", actions, _save_from_pause)
	_pause_action("Celular", actions, _phone_from_pause)
	_pause_action("Mapa", actions, _map_from_pause)
	_settings_button = _pause_action("Opções", actions, _show_settings)
	actions.add_spacer(false)
	_exit_button = _pause_action("Sair do jogo", actions, _confirm_exit)
	var col := _pause_column(0)
	col.add_child(UI.label("CONTROLES", f_cond, 46))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	col.add_child(tabs)
	for title in ["Geral", "Câmera e armas", "Veículos e lazer"]:
		var b := UI.button(title, _switch_section.bind(_pause_tabs.size()))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		_pause_tabs.append(b)
	col.add_child(UI.rule())
	_pause_grid = GridContainer.new()
	_pause_grid.columns = 2
	_pause_grid.add_theme_constant_override("h_separation", 26)
	_pause_grid.add_theme_constant_override("v_separation", 13)
	col.add_child(_pause_grid)
	col.add_spacer(false)
	col.add_child(UI.rule())
	_pause_hint = UI.label("", f_body, 21, DIM)
	col.add_child(_pause_hint)
	_preferences = Preferences.new()
	_preferences.in_game = true
	_preferences.visible = false
	_preferences.closed.connect(_hide_settings)
	_preferences.changed.connect(_apply_settings)
	pause.add_child(_preferences)
	_reduce_motion = bool(TitleScreen.load_options().reduzir_movimento)
	_build_exit_prompt()
	_fill_pause_keys()
	_switch_section(0)


func _pause_column(width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(18, UI.PANEL, UI.EDGE, 32, 30))
	if width == 0:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.custom_minimum_size.x = width
	_pause_body.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 15)
	panel.add_child(col)
	return col


func _pause_action(text: String, parent: VBoxContainer, callback: Callable, primary := false) -> Button:
	var b := UI.button(text, callback, primary)
	b.custom_minimum_size.y = 62
	b.add_theme_font_size_override("font_size", 24)
	parent.add_child(b)
	return b


func _show_settings() -> void:
	_pause_body.hide()
	_preferences.open()


func _hide_settings() -> void:
	_pause_body.show()
	_settings_button.grab_focus()


func _apply_settings(o: Dictionary) -> void:
	_reduce_motion = bool(o.reduzir_movimento)
	if is_instance_valid(crosshair):
		crosshair.apply_options(o)
	if is_instance_valid(dialogue):
		dialogue.apply_options(o)
	if game and game.camera:
		game.camera.mouse_sens = float(o.sens_camera)
		game.camera.invert_y = bool(o.inverter_y)
		game.camera.fov_first = float(o.campo_visao)
		game.camera.head_bob = float(o.balanco)
		game.camera.pad_sens = float(o.sens_controle)
		game.camera.aim_sens = float(o.sens_mira)
		game.camera.set_view(CameraRig.VIEWS.find(String(o.visao)))
	if game and is_instance_valid(game.player):
		game.player.apply_options(o)


func _build_exit_prompt() -> void:
	_exit_prompt = PanelContainer.new()
	_exit_prompt.add_theme_stylebox_override("panel", UI.panel(18, UI.INK, UI.EDGE, 30, 30))
	_pin(_exit_prompt, Control.PRESET_CENTER, Vector2(-347, -126), Vector2(694, 252))
	_exit_prompt.visible = false
	pause.add_child(_exit_prompt)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	_exit_prompt.add_child(col)
	col.add_child(UI.label("SAIR DO JOGO?", f_cond, 44))
	col.add_child(UI.label("O progresso desde o último salvamento será perdido.", f_body, 23, DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_exit_cancel = UI.button("Voltar", _cancel_exit, true)
	_exit_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_exit_cancel)
	var confirm := UI.button("Sair sem salvar", get_tree().quit)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(confirm)
	col.add_child(row)


func _confirm_exit() -> void:
	_pause_body.hide()
	_exit_prompt.show()
	_exit_cancel.grab_focus()


func _cancel_exit() -> void:
	_exit_prompt.hide()
	_pause_body.show()
	_exit_button.grab_focus()


func _switch_section(index: int) -> void:
	_pause_section = index
	for i in _pause_tabs.size():
		var active := i == index
		var b := _pause_tabs[i]
		b.add_theme_stylebox_override("normal", UI.tile(Color("154143"), TEAL) if active else UI.tile(UI.TILE))
		b.add_theme_color_override("font_color", TEAL if active else TXT)
	for control in _pause_grid.get_children():
		control.visible = control.get_meta("section") == index


func _save_from_pause() -> void:
	_pause_hint.text = "Partida salva." if SaveGame.write(game) else "Não foi possível salvar a partida."


func _phone_from_pause() -> void:
	if game.phone:
		toggle_pause()
		game.phone.show_phone()


func _map_from_pause() -> void:
	if game.state_map:
		toggle_pause()
		game.state_map.open()


## Lista de comandos da pausa: do teclado ou do controle, conforme o que está sendo usado.
func _fill_pause_keys() -> void:
	for c in _pause_grid.get_children():
		_pause_grid.remove_child(c)
		c.queue_free()
	var keys: Array
	if Pad.active:
		keys = [
			["pad:lstick", "Andar / esterçar"], ["pad:rstick", "Girar ↔  ·  Zoom ↕  ·  Com a mira, apontar"],
			["pad:ls", "Correr (toque liga até soltar o analógico)"], ["pad:b", "Agachar (sem barulho)"],
			["pad:a", "Interagir / segure para arrombar"], ["pad:y", "Entrar, roubar ou sair do veículo / montar e desmontar"],
			["pad:rt", "Golpe rápido / atirar / acelerar"], ["pad:lt", "Guarda / mirar / frear e ré"],
			["pad:rb", "Freio de mão / pular / saltar"], ["pad:rb+pad:rstick", "A pé: girar e inclinar a câmera"],
			["pad:x", "Golpe forte / recarregar"], ["pad:lb", "Toque: próxima arma  ·  segure: roda de armas"],
			["pad:du", "Binóculo (analógico direito espia)"], ["pad:dd", "Estilo de luta / modo de tiro / sirene"],
			["pad:dl", "Chamar táxi"], ["pad:dr", "Buzina / assobiar para o cavalo"],
			["pad:rs", "Toque para restaurar  ·  Segure e mova ↕ para inclinar"], ["pad:a", "No mapa, marcar ou limpar o destino no GPS"],
			["pad:back", "Mapa e GPS" + ("  ·  Ou pressione o touchpad" if Pad.style == "ps" else "")], ["pad:start", "Pausa"],
			["pad:ls+pad:b", "A cavalo: sobe e desce o andamento"], ["pad:dh", "Pescando: troca a isca"],
		]
		_pause_hint.text = "%s ou %s para voltar  ·  F10 para sair do jogo" % [Pad.label("start"), Pad.label("b")]
	else:
		keys = [
			["WASD", "Andar / dirigir"], ["Shift", "Correr"], ["C", "Agachar (sem barulho)"], ["E", "Interagir / segure para arrombar"],
			["F", "Entrar, roubar ou sair do veículo / montar e desmontar do cavalo"], ["T", "Chamar táxi"], ["B", "Binóculo (espiar e ver o dossiê)"], ["Q / R", "Girar a câmera (segure)"],
			["Roda ou +/−", "Zoom (o binóculo guarda uma ampliação própria)"], ["Botão do meio", "Arrastar: girar e inclinar a câmera"], ["PgUp / PgDn", "Inclinar a câmera"], ["Home", "Restaurar o ângulo isométrico"], ["Ctrl + roda", "Inclinar a câmera"],
			["1 a 9", "Atalhos de arma"], ["Tab (segure)", "Roda de armas"], ["X", "Golpe forte / recarregar"], ["N", "Estilo de luta / modo de tiro"], ["Clique", "Golpe rápido / atirar"], ["Botão dir.", "Guarda / mirar"],
			["Espaço", "Pular, transpor e escalar / freio de mão / pular corrida"], ["H", "Buzina / assobiar para o cavalo"], ["G", "Sirene (viatura)"], ["M", "Mapa (clique marca, Enter teleporta)"],
			["Esc", "Pausa"], ["J", "Celular"], ["F5", "Salvar partida"], ["Shift / C", "A cavalo: sobe e desce o andamento"], ["E", "Na beira da água: pescar (1-4 isca)"],
			["O", "Trocar de roupa"], ["V", "Trocar a câmera: isométrica, 3ª pessoa, 1ª pessoa"],
			["Z", "Trocar a ação sugerida"], ["K", "Trocar de ombro na 3ª pessoa (ou botão do meio)"],
		]
		_pause_hint.text = "Esc para voltar  ·  F10 para sair do jogo"
	# Os índices apontam para a lista do dispositivo ativo, sem perder comandos.
	var groups := [[0, 2, 3, 4, 12, 18, 17, 19], [1, 9, 10, 11, 13, 16], [5, 6, 7, 8, 14, 15, 20, 21]] if Pad.active else [[0, 1, 2, 3, 30, 19, 6, 22, 23, 24, 25, 28], [29, 31, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18], [4, 5, 20, 21, 26, 27]]
	for group in groups.size():
		for i: int in groups[group]:
			var k: Array = keys[i]
			var cap := _keycap(k[0] if Pad.active else Keymap.shown(k[0]))
			var l := label(k[1], f_body, 23, TXT, false)
			l.custom_minimum_size = Vector2(780, 32)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			for control: Control in [cap, l]:
				control.set_meta("section", group)
				control.visible = group == _pause_section
				_pause_grid.add_child(control)


## O jogador trocou entre teclado e controle: refaz os ícones que estão na tela.
func on_pad_switched() -> void:
	if dialogue and dialogue.visible:
		dialogue._update_hint()
	set_prompt(_prompt_text)
	if pause.visible:
		_fill_pause_keys()
	if taxi_panel.visible:
		taxi_highlight(_taxi_pick)


## Destaca a linha escolhida no menu do táxi (controle: direcional ↑↓ e ✕).
func taxi_highlight(i: int) -> void:
	_taxi_pick = i
	if i >= 0 and i < _taxi_buttons.size():
		_taxi_buttons[i].grab_focus()


func _build_intro() -> void:
	intro = Control.new()
	intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(intro)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.position = Vector2(-600, -150)
	col.size = Vector2(1200, 300)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_child(col)
	var t := label("PORTO AURORA", f_cond, 128, TXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var s := label("", f_med, 32, Color(1, 1, 1, 0.85))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.name = "sub"
	col.add_child(s)
	intro.modulate.a = 0.0


func show_intro(city_name: String, sub: String) -> void:
	(intro.get_child(0).get_child(0) as Label).text = city_name.to_upper()
	(intro.get_child(0).get_node("sub") as Label).text = sub
	var tw := create_tween()
	tw.tween_property(intro, "modulate:a", 1.0, 1.2)
	tw.tween_interval(3.0)
	tw.tween_property(intro, "modulate:a", 0.0, 1.5)


func _keycap(k: String) -> Control:
	if k.begins_with("pad:"):
		# botões do controle: "pad:a" ou vários juntos, "pad:ls+pad:b"
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for part in k.split("+"):
			hb.add_child(PadGlyph.make(part.trim_prefix("pad:"), f_cond, 30.0))
		return hb
	var pc := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.08)
	s.border_color = Color(1, 1, 1, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16 if k.length() <= 1 else 8)
	s.content_margin_left = 9 if k.length() <= 1 else 10
	s.content_margin_right = 9 if k.length() <= 1 else 10
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", s)
	var l := label(k, f_cond, 24, TXT, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc


# ------------------------------------------------------------------ API

# ------------------------------------------------------------------ API

func toast(text: String, kind := "info") -> void:
	# dinheiro entra na coluna da direita, embaixo do saldo
	if kind == "dinheiro":
		_ledger_line(text)
		return
	var pc := PanelContainer.new()
	var s := panel_style(9, UI.PANEL, UI.EDGE)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 9
	s.shadow_size = 4
	s.set_border_width_all(0)
	s.border_color = TEAL if kind == "info" else KIND_COL.get(kind, TXT)
	s.border_width_left = 5
	s.content_margin_left = 16
	pc.add_theme_stylebox_override("panel", s)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, f_body, 21, TXT, false)
	if text.length() > 40:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(420, 0)
	pc.add_child(l)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toasts.add_child(pc)
	pc.modulate.a = 0.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.2)
	tw.tween_interval(4.5)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)
	while toasts.get_child_count() > 4:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()


func _ledger_line(text: String) -> void:
	var col := Color("7ee0a1")
	var t := text
	if "−R$" in text or "-R$" in text:
		col = Color("ff8a80")
	var l := label(t, f_med, 24, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ledger.add_child(l)
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.25)
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)
	while ledger.get_child_count() > 4:
		var old := ledger.get_child(0)
		ledger.remove_child(old)
		old.queue_free()


## Mostra as ações disponíveis, empilhadas no canto de baixo à direita: texto e tecla.
## Formato: "F  Sair do veículo     E  Interagir" (dois espaços entre tecla e texto, cinco entre ações).
func set_prompt(text: String) -> void:
	_prompt_text = text
	_hold_bar = null
	for c in prompt_box.get_children():
		prompt_box.remove_child(c)
		c.queue_free()
	if text == "":
		return
	var parts := text.split("     ")
	for i in parts.size():
		var part := parts[i]
		var kv := part.split("  ", true, 1)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_END
		hb.add_theme_constant_override("separation", 12)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if kv.size() == 2:
			var hint := label(kv[1], f_body, 21, TXT, false)
			if hint.get_combined_minimum_size().x > 415:
				hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				hint.custom_minimum_size.x = 415
			hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hb.add_child(hint)
			hb.add_child(_keycap(Pad.prompt_key(kv[0])))
		else:
			hb.add_child(label(part, f_med, 22, DIM))
		var action := PanelContainer.new()
		action.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hold: bool = i == 0 and game and game.player and game.player.has_hold_prompt()
		var skin := UI.tile(Color(UI.INK, 0.92), UI.EDGE, 13, 7)
		if kv.size() == 2 and kv[0] in ["E", "F"]:
			skin.border_color = Color(ACCENT if hold else (TEAL if kv[0] == "E" else UI.GOLD), 0.85)
			skin.border_width_left = 4
			skin.border_width_right = 0
			skin.border_width_top = 0
			skin.border_width_bottom = 0
		action.add_theme_stylebox_override("panel", skin)
		action.size_flags_horizontal = Control.SIZE_SHRINK_END
		if hold:
			var stack := VBoxContainer.new()
			stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(hb)
			_hold_bar = ProgressBar.new()
			_hold_bar.custom_minimum_size.y = 5.0
			_hold_bar.max_value = 1.0
			_hold_bar.step = 0.0
			_hold_bar.show_percentage = false
			_hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_hold_bar.add_theme_stylebox_override("background", UI.tile(UI.EDGE, UI.EDGE, 0, 0))
			_hold_bar.add_theme_stylebox_override("fill", UI.tile(ACCENT, ACCENT, 0, 0))
			stack.add_child(_hold_bar)
			action.add_child(stack)
		else:
			action.add_child(hb)
		prompt_box.add_child(action)


## Marca (ou tira, com Vector3.INF) o destino do GPS.
func set_waypoint(p: Vector3) -> void:
	waypoint = p
	waypoint_name = ""
	_update_route()
	if p.is_finite():
		toast("Destino marcado no GPS", "missao")


## Destino que é um lugar do mapa (ícone): guarda o nome para o cartão da rota.
func set_waypoint_named(p: Vector3, nome: String) -> void:
	waypoint = p
	waypoint_name = nome
	_update_route()
	toast("GPS: %s" % nome, "missao")


func gps_target() -> Vector3:
	if waypoint.is_finite():
		return waypoint
	var p: Player = game.player
	if p.mode == Player.TAXI and p._taxi_dest != Vector3.ZERO:
		return p._taxi_dest
	return Vector3.INF


func gps_road() -> String:
	var meta := gps.next_road
	if meta < 0 or not game.get("costa"):
		return ""
	var id := meta >> 8
	if (meta & 15) == gps.Network.FERRY:
		return game.costa.data.meta.balsas[id].nome
	var names: Array = game.costa.data.road_names
	if id < names.size():
		return names[id]
	id -= names.size()
	var roads: Array = game.city.def.get("ruas", [])
	return roads[id].nome if id < roads.size() else ""


## Para o GPS: para onde o carro anda e onde o trânsito está parado agora (até 2 km), em
## células de 24 m. Um carro só parado é sinal fechado; fila de 2 ou mais é lentidão.
func _gps_probe() -> Array:
	var p: Player = game.player
	var heading := Vector2.ZERO
	if p.mode == Player.DRIVE and is_instance_valid(p.vehicle):
		var z := p.vehicle.global_transform.basis.z
		heading = Vector2(z.x, z.z).normalized() * (signf(p.vehicle.speed) if absf(p.vehicle.speed) > 2.0 else 1.0)
	var me := p.global_position
	var count := {}
	var cars: Array = []
	var rt = game.get("region_traffic")
	if rt:
		for rc in rt.cars:
			cars.append([rc.v, rc.spd, rc.v0])
	var tr = game.get("traffic")
	if tr:
		for cr in tr.cars:
			cars.append([cr.v, cr.spd, cr.v0])
	for c: Array in cars:
		var v: Vehicle = c[0]
		if not is_instance_valid(v) or float(c[1]) > 0.35 * maxf(float(c[2]), 4.0):
			continue
		var at := v.global_position
		if absf(at.x - me.x) > 2000.0 or absf(at.z - me.z) > 2000.0:
			continue
		var k := Vector2i(floori(at.x / 24.0), floori(at.z / 24.0))
		count[k] = int(count.get(k, 0)) + 1
	var jam: Array = []
	for k: Vector2i in count:
		if count[k] >= 2:
			jam.append([(Vector2(k) + Vector2(0.5, 0.5)) * 24.0, clampf((count[k] - 1) / 3.0, 0.0, 1.0)])
	return [heading, jam]


func _exit_tree() -> void:
	gps.network.finish()


func _update_route() -> void:
	if not game or not game.player:
		return
	var dest := gps_target()
	var pp: Vector3 = game.player.global_position
	if waypoint.is_finite() and Vector2(pp.x - dest.x, pp.z - dest.z).length() < 10.0:
		# O trabalho mantém a marca até a interação de retirada ou entrega.
		var daily: Variant = game.get("daily")
		if not daily or not dest.is_equal_approx(daily.marker()):
			waypoint = Vector3.INF
			dest = gps_target()
			toast("Você chegou ao destino.", "missao")
	gps.update(pp, dest, game.player.mode == Player.FOOT)
	route = gps.line
	route_len = gps.remaining
	if gps.notice != "":
		toast(gps.notice, "missao")
		gps.notice = ""


func mark_taxi(t: Vehicle) -> void:
	map.taxi = t


func show_taxi_menu(open: bool, options: Array) -> void:
	taxi_panel.visible = open
	_taxi_buttons.clear()
	for c in taxi_list.get_children():
		taxi_list.remove_child(c)
		c.queue_free()
	if not open:
		return
	_taxi_pick = 0
	taxi_list.add_child(UI.label("TÁXI", f_cond, 42, UI.GOLD))
	taxi_list.add_child(UI.label("Escolha o destino   ·   Tarifa estimada", f_body, 22, DIM))
	taxi_list.add_child(UI.rule())
	var p: Player = game.player
	for i in options.size():
		var o: Dictionary = options[i]
		var fare := 6 + int(p.global_position.distance_to(o["pos"]) * 0.035)
		var b := UI.button("%d    %s" % [i + 1, o.nome], p._taxi_go.bind(o))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		b.add_theme_constant_override("outline_size", 0)
		b.accessibility_name = "%s, cerca de %d reais" % [o.nome, fare]
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var s := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			s.content_margin_right = 108
			b.add_theme_stylebox_override(state, s)
		var amount := UI.label("R$ %d" % fare, f_cond, 25, TEAL)
		amount.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		amount.offset_left = -103
		amount.offset_right = -18
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(amount)
		b.focus_entered.connect(func() -> void:
			_taxi_pick = i
			p._taxi_pick = i)
		taxi_list.add_child(b)
		_taxi_buttons.append(b)
	taxi_list.add_child(UI.button("Sair do táxi", p._taxi_leave))
	taxi_highlight(0)


func _input(ev: InputEvent) -> void:
	if pause and pause.visible:
		if Pad.note(ev):
			_fill_pause_keys()
		if _preferences.visible:
			return
		if _exit_prompt.visible:
			if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("pausar"):
				_cancel_exit()
				get_viewport().set_input_as_handled()
			return
		if ev.is_action_pressed("salvar"):
			_save_from_pause()
			get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	if taxi_panel.visible and ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B:
		game.player._taxi_leave()
		get_viewport().set_input_as_handled()
		return
	# com a caixa de fala aberta, interagir avança a fala (e não abre porta nem pega objeto)
	if dialogue and dialogue.visible and ev.is_action_pressed("interagir"):
		dialogue.advance()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if get_tree().paused and not pause.visible:
		return
	if _preferences.visible:
		if ev.is_action_pressed("pausar"):
			_preferences.close()
			get_viewport().set_input_as_handled()
		return
	if _exit_prompt.visible:
		return
	if ev.is_action_pressed("pausar"):
		if taxi_panel.visible and game.player.mode == Player.TAXI:
			game.player._taxi_leave()
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
	elif pause.visible and ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B:
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("sair") and pause.visible:
		_confirm_exit()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	pause.visible = not pause.visible
	if pause.visible:
		pause.move_to_front()
		_pause_detail.text = "%s  ·  %s\nR$ %s" % [Clock.date_label(), Clock.hhmm(), _fmt(Game.money)]
		_fill_pause_keys()
		_resume.grab_focus()
	else:
		_exit_prompt.hide()
		_preferences.hide()
		_pause_body.show()
	get_tree().paused = pause.visible


func show_person(p: Person) -> void:
	if p == null:
		dossier.visible = false
		_dossier_id = -1
		return
	dossier.visible = true
	if _dossier_id == p.id and Engine.get_process_frames() % 20 != 0:
		return
	_dossier_id = p.id
	for c in dossier_body.get_children():
		dossier_body.remove_child(c)
		c.queue_free()
	var sim: SimWorld = game.sim
	dossier_body.add_child(UI.label("PERFIL DO MORADOR", f_med, 21, TEAL))
	var name_l := label(p.full_name().to_upper(), f_cond, 39, TXT, false)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dossier_body.add_child(name_l)
	var job_name := "Sem emprego" if p.age >= 18 else ("Estudante" if p.age >= 6 else "Criança")
	var jd: Dictionary = DB.jobs.get(p.job, {})
	if not jd.is_empty():
		job_name = String(jd.get("nome", p.job))
	if p.job == "" and p.age >= 62:
		job_name = "Aposentad" + ("o" if p.sex == "m" else "a")
	var region: RegionSim = game.region if p.has_meta("regiao") else null
	if p.has_meta("regiao") and jd.is_empty() and p.job != "" and p.job != "aposentado":
		job_name = p.job.capitalize() if p.job != "estudante" else "Estudante"
	var sub := "%d anos  ·  %s  ·  %.2f m" % [p.age, job_name, float(p.looks.get("altura", 1.7))]
	if p.nick != "":
		sub = "\"%s\"  ·  " % p.nick + sub
	var profile := label(sub, f_med, 23, ACCENT, false)
	profile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dossier_body.add_child(profile)
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.1)
	bar.custom_minimum_size = Vector2(0, 1)
	dossier_body.add_child(bar)
	var b: Building = game.city.index.building(p.home_bid) if p.home_bid >= 0 else null
	var home := "—"
	if b:
		home = b.display_name + ("" if p.home_unit == "casa" else " · ap %s" % p.home_unit)
	elif p.has_meta("endereco"):
		home = String(p.get_meta("endereco")) + ("" if p.home_unit == "casa" else " · ap %s" % p.home_unit)
	_row("Mora", home)
	var fam: Array = []
	var friends := 0
	for oid in p.rel:
		if oid < 0:
			continue
		var tipo: String = p.rel[oid]["tipo"]
		if tipo in ["conjuge", "filho", "filha", "pai", "mae", "irmao", "irma"]:
			var o: Person = sim.people[oid]
			var tl := {"conjuge": "cônjuge", "filho": "filho", "filha": "filha", "pai": "pai", "mae": "mãe", "irmao": "irmão", "irma": "irmã"}
			fam.append("%s (%s%s)" % [o.first, tl[tipo], ", falecid" + ("o" if o.sex == "m" else "a") if not o.alive() else ""])
		elif tipo == "amigo":
			friends += 1
	if region and p.has_meta("regiao"):
		var ft := region.family_text(p)
		if ft != "":
			fam = [ft]
	_row("Família", ", ".join(fam) if not fam.is_empty() else "mora sozinho" if p.sex == "m" else "mora sozinha")
	_row("Amigos", "%d  ·  conhece %d pessoas" % [friends, p.rel.size()])
	var tn: Array = []
	for t in p.traits:
		tn.append((DB.traits.get(t, {}) as Dictionary).get("nome", t))
	_row("Jeito", ", ".join(tn))
	_row("Humor", p.mood_label())
	_row("Agora", p.label)
	if game.get("life") != null and game.life:
		for extra: Array in game.life.dossier(p):
			_row(String(extra[0]), String(extra[1]))
	if p.money > 0 and p.is_adult():
		_row("Carteira", "R$ %d" % p.money)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	dossier_body.add_child(sp)
	dossier_body.add_child(UI.rule())
	dossier_body.add_child(UI.label("NECESSIDADES", f_med, 21, TEAL))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	for nd: Dictionary in DB.needs:
		grid.add_child(label(String(nd["nome"]), f_body, 18, DIM, false))
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(240, 10)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.max_value = 1.0
		pb.value = float(p.needs.get(nd["id"], 0.5))
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.08)
		bg.set_corner_radius_all(4)
		var fg := StyleBoxFlat.new()
		fg.bg_color = Color(String(nd.get("cor", "#ffffff")))
		fg.set_corner_radius_all(4)
		pb.add_theme_stylebox_override("background", bg)
		pb.add_theme_stylebox_override("fill", fg)
		grid.add_child(pb)
		grid.add_child(UI.label("%d%%" % roundi(pb.value * 100), f_med, 20, TXT))
	dossier_body.add_child(grid)
	if not p.memory.is_empty():
		_row("Lembra", String(p.memory[-1]["texto"]))


func _row(k: String, v: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var kl := label(k.to_upper(), f_med, 18, DIM, false)
	kl.custom_minimum_size = Vector2(92, 0)
	hb.add_child(kl)
	var vl := label(v, f_body, 20, TXT, false)
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vl.custom_minimum_size = Vector2(360, 0)
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vl)
	dossier_body.add_child(hb)


func _bump_money() -> void:
	if _reduce_motion:
		return
	var tw := lbl_money.create_tween()
	lbl_money.scale = Vector2(1.08, 1.08)
	tw.tween_property(lbl_money, "scale", Vector2.ONE, 0.25)


# ------------------------------------------------------------------ quadro a quadro

func _process(delta: float) -> void:
	if game == null or game.player == null or get_tree().paused:
		return
	var p: Player = game.player
	if _hold_bar:
		_hold_bar.value = p.hold_progress()
	_clock_tick -= delta
	if _clock_tick <= 0.0:
		_clock_tick = 0.15
		lbl_time.text = Clock.hhmm()
		lbl_date.text = Clock.date_label() + ("  ·  " + Weather.current.label() if Weather.current else "")
	if Game.money != _money_shown:
		_money_shown = Game.money
		lbl_money.text = "R$ " + _fmt(Game.money)
	if stars.level != game.crime.wanted or stars.searching != game.crime.searching:
		stars.level = game.crime.wanted
		stars.searching = game.crime.searching
		stars.visible = stars.level > 0
		stars.queue_redraw()
	# vida e fôlego
	var diving := p.swim.state == Swimmer.DIVE
	if vitals.health != p.health / 100.0 or vitals.health < 0.3 or vitals.stamina != p.swim.stamina or vitals.diving != diving or vitals.breath != p.swim.breath:
		vitals.health = p.health / 100.0
		vitals.stamina = p.swim.stamina
		vitals.diving = diving
		vitals.breath = p.swim.breath
		vitals.queue_redraw()
	var driving := p.mode == Player.DRIVE and is_instance_valid(p.vehicle)
	speedo.visible = driving
	weapon_box.visible = not driving and (p.mode == Player.FOOT or p.mode == Player.SURF)
	car_card.visible = driving
	if driving:
		var v: Vehicle = p.vehicle
		speedo.feed(v, delta / maxf(Engine.time_scale, 0.01))
		lbl_car.text = String(v.def.get("nome", "")).to_upper()
		var sub: Array = []
		var cls := String(v.def.get("classe", ""))
		if cls != "":
			sub.append(cls.capitalize())
		if v.is_police:
			sub.append("Viatura")
		elif v.is_taxi:
			sub.append("Táxi")
		sub.append("Lataria %d%%" % int(clampf(v.health, 0, 100)))
		lbl_car_sub.text = "  ·  ".join(sub)
		if v.ride is BikeRide:
			var br := v.ride as BikeRide
			lbl_car_sub.text = "Marcha %s  ·  %d rpm  ·  %d W" % [br.gear_label(), int(br.cadence), int(br.power)]
		elif v.ride is SkateRide and (v.ride as SkateRide).wobble > 0.2:
			lbl_car_sub.text = "Tremendo"
	elif p.mode == Player.SURF:
		# surf: a caixa da arma mostra a prancha, a velocidade e a onda
		lbl_weapon.text = "%s  ·  %d KM/H" % [(String(p.board.def.get("nome", "")).to_upper() if p.board else "PRANCHA"), int(p.surf.vel.length() * 3.6)]
		var info: Dictionary = p.surf.ride_info()
		if p.surf.state == SurfRide.STAND and not info.is_empty():
			var turns := int(info["turns"])
			var detail := "TUBO" if p.surf.in_tube else ("%d manobra%s" % [turns, "" if turns == 1 else "s"])
			lbl_ammo.text = "%.1f s  ·  %.0f m  ·  %s" % [float(info["t"]), float(info["dist"]), detail]
		elif p.surf.state == SurfRide.WIPEOUT or p.surf.duck:
			lbl_ammo.text = "Ar  ·  %d%%" % roundi(100.0 * clampf(p.surf.breath, 0.0, 1.0))
		elif p.surf.takeoff_ready():
			lbl_ammo.text = "%s  ·  Levante agora" % (Pad.label("rb") if Pad.active else Keymap.label("freio_mao"))
		elif p.surf.face_push > 0.15:
			lbl_ammo.text = "Reme forte para a praia"
		else:
			lbl_ammo.text = "Onda a %.1f m/s" % p.surf.wave_speed
	else:
		var fight := p.fight_info() if p.weapon == "punhos" and p.fighter.active > 0.0 else {}
		if not fight.is_empty():
			lbl_weapon.text = "%s   ·   NV. %d" % [String(fight.estilo).to_upper(), fight.nivel]
			var status := String(fight.golpe) if fight.golpe else String(fight.defesa)
			if status.is_empty():
				status = "Segure %s para defender" % (Pad.label("lt") if Pad.active else "o botão direito")
			if int(fight.combo) > 1:
				status += " ×%d" % fight.combo
			lbl_ammo.text = "%s   ·   Fôlego %d%%" % [status, roundi(100.0 * float(fight.folego))]
		elif p.has_method("weapon_label"):
			lbl_weapon.text = String(p.call("weapon_label")).to_upper()
			lbl_ammo.text = String(p.call("ammo_label"))
		else:
			lbl_weapon.text = String((DB.items.get(p.weapon, {}) as Dictionary).get("nome", p.weapon)).to_upper()
			lbl_ammo.text = "%d balas" % p.ammo if p.weapon == "pistola" else ""
	# ações ficam logo acima do velocímetro ou da arma
	var bottom := -MARGIN - (284.0 if driving else 100.0)
	prompt_box.offset_bottom = bottom
	prompt_box.offset_top = bottom - 240.0
	# O minimapa tem seu próprio viewport. Limitar tanto a lista de desenhos
	# quanto a renderização evita redesenhar o bairro inteiro em todo quadro.
	_map_tick -= delta
	if _map_tick <= 0.0:
		_map_tick = 1.0 / (30.0 if driving else 18.0)
		lbl_place.text = game.place_name(p.global_position)
		_update_route()
		lbl_dist.visible = gps.target.is_finite()
		if lbl_dist.visible:
			var label_text := gps.instruction
			if route_len > 0.0:
				label_text += "   ·   " + gps.distance_text(route_len)
				if gps.eta_left > 0.0:
					label_text += " · " + gps.arrival_text()
			if label_text != lbl_dist.text:
				lbl_dist.text = label_text
				lbl_dist.reset_size()
		map.queue_redraw()
		map_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		if map_mat:
			var alert := Color(0, 0, 0, 0)
			if int(game.crime.wanted) > 0:
				alert = Color(1.0, 0.23, 0.29, 0.85) if (Time.get_ticks_msec() / 400) % 2 == 0 else Color(0.23, 0.48, 1.0, 0.85)
			map_mat.set_shader_parameter("alert", alert)
	compass.queue_redraw()
	_update_bubbles()


func _bubble(i: int) -> PanelContainer:
	while _bubble_pool.size() <= i:
		var pc := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.98, 0.97, 0.94, 0.94)
		s.set_corner_radius_all(12)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 5
		s.content_margin_bottom = 6
		s.shadow_color = Color(0, 0, 0, 0.3)
		s.shadow_size = 5
		s.anti_aliasing = true
		pc.add_theme_stylebox_override("panel", s)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := label("", f_body, 19, Color(0.1, 0.11, 0.13), false)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		pc.add_child(l)
		bubbles.add_child(pc)
		_bubble_pool.append(pc)
	return _bubble_pool[i]


func _update_bubbles() -> void:
	var cam: Camera3D = game.camera.cam
	var n := 0
	for nb: NpcBody in game.npcs.bodies.values():
		var pr := nb.person
		if pr.line == "" or not nb.visible:
			continue
		var wp := nb.global_position + Vector3(0, nb.head_h + 0.35, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var pc := _bubble(n)
		(pc.get_child(0) as Label).text = pr.line
		pc.reset_size()
		pc.position = sp - Vector2(pc.size.x * 0.5, pc.size.y)
		pc.position.x = clampf(pc.position.x, 12.0, maxf(root.size.x - pc.size.x - 12, 12))
		if not root.get_rect().has_point(sp):
			pc.hide()
			continue
		pc.visible = true
		n += 1
	for i in range(n, _bubble_pool.size()):
		(_bubble_pool[i] as Control).visible = false


static func _fmt(v: int) -> String:
	return UI.amount(v)


class Stars:
	extends Control
	var level := 0
	var searching := false

	var _blink := false

	func _process(_d: float) -> void:
		var phase := searching and (Time.get_ticks_msec() / 350) % 2 == 0
		if phase != _blink:
			_blink = phase
			queue_redraw()

	func _draw() -> void:
		var r := 15.0
		var blink := searching and _blink
		for i in 5:
			var c := Vector2(size.x - r - i * (r * 2.3), size.y * 0.5)
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + k * PI / 5.0
				var rr := r if k % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			var filled := (4 - i) < level
			if filled and not blink:
				draw_colored_polygon(pts, Color(1, 1, 1, 0.97))
			elif level > 0:
				pts.append(pts[0])
				draw_polyline(pts, Color(1, 1, 1, 0.45 if not filled else 0.9), 2.0, true)


## Vida e fôlego: ícone à esquerda e barrinha fina (canto de cima à esquerda).
class Vitals:
	extends Control
	var font: Font
	var health := 1.0
	var stamina := 1.0
	var breath := 1.0
	var diving := false
	var _base := UI.tile(UI.PANEL)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(_base, Rect2(0, -5, 312, 77))
		var low := health < 0.3
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008) if low else 1.0
		_row(Vector2(0, 8), "vida", health, Color("e8899b").lerp(Color("ff3b5c"), 1.0 if low else 0.0), pulse, 151.0)
		if diving:
			_row(Vector2(0, 34), "ar", breath, Color("a9dcf5") if breath > 0.25 else Color("ff4d5a"), 1.0, 151.0)
		else:
			_row(Vector2(0, 34), "folego", stamina, Color("9fd8e6") if stamina > 0.25 else Color("f5b041"), 1.0, 151.0)

	func _row(o: Vector2, kind: String, v: float, col: Color, alpha: float, w: float) -> void:
		o += Vector2(14, 0 if kind == "vida" else 6)
		var c := o + Vector2(10, 9)
		draw_circle(c, 10.0, Color(0, 0, 0, 0.55))
		_icon(c, kind, Color(1, 1, 1, 0.92))
		var caption := "VIDA" if kind == "vida" else ("AR" if kind == "ar" else "FÔLEGO")
		draw_string(font, o + Vector2(29, 16), caption, HORIZONTAL_ALIGNMENT_LEFT, 66, 19, TXT)
		var r := Rect2(o + Vector2(94, 4), Vector2(w, 10))
		draw_string(font, o + Vector2(245, 16), "%d" % roundi(clampf(v, 0.0, 1.0) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 39, 21, col)
		draw_rect(r.grow(1.0), Color(0, 0, 0, 0.45))
		draw_rect(r, Color(col, 0.28))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)), Color(col, alpha))
		# marcas de quarto
		for i in range(1, 4):
			var x := r.position.x + r.size.x * i * 0.25
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.35), 1.0)

	func _icon(c: Vector2, kind: String, col: Color) -> void:
		match kind:
			"vida":
				# coração: dois círculos e um triângulo
				draw_circle(c + Vector2(-2.6, -1.5), 3.0, col)
				draw_circle(c + Vector2(2.6, -1.5), 3.0, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-5.4, -0.4), c + Vector2(5.4, -0.4), c + Vector2(0, 5.5)]), col)
			"folego":
				# raio
				draw_colored_polygon(PackedVector2Array([c + Vector2(1.5, -6), c + Vector2(-4, 1), c + Vector2(-0.5, 1), c + Vector2(-1.5, 6), c + Vector2(4, -1), c + Vector2(0.5, -1)]), col)
			"ar":
				draw_arc(c + Vector2(-1.5, 1.5), 3.2, 0, TAU, 16, col, 1.6, true)
				draw_arc(c + Vector2(3, -3), 1.8, 0, TAU, 12, col, 1.4, true)


## Bússola em arco no alto da tela: direção para onde a câmera olha, pontos cardeais e as
## marcas do destino (rosa) e de casa (coral).
class Compass:
	extends Control
	var hud: Hud
	const SPAN := deg_to_rad(150.0)
	const NAMES := ["N", "NE", "L", "SE", "S", "SO", "O", "NO"]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _bearing(d: Vector3) -> float:
		return atan2(d.x, -d.z)

	func _x_of(b: float, head: float) -> float:
		var rel := wrapf(b - head, -PI, PI)
		return size.x * 0.5 + rel / (SPAN * 0.5) * size.x * 0.5

	func _draw() -> void:
		if hud == null or hud.game == null or hud.game.player == null:
			return
		var cam: CameraRig = hud.game.camera
		var head := _bearing(cam.forward_flat())
		var cx := size.x * 0.5
		# arco fino: sobe no meio e cai nas pontas
		var pts := PackedVector2Array()
		for i in 49:
			var t := float(i) / 48.0
			var x := t * size.x
			pts.append(Vector2(x, 26.0 + pow(absf(t - 0.5) * 2.0, 2.0) * 8.0))
		draw_polyline(pts, Color(1, 1, 1, 0.30), 1.5, true)
		var f: Font = hud.f_cond
		for i in 8:
			var b := i * PI / 4.0
			var x := _x_of(b, head)
			if x < 8.0 or x > size.x - 8.0:
				continue
			var t := absf(x - cx) / (size.x * 0.5)
			var a := 1.0 - t * t
			var nm: String = NAMES[i]
			var fs := 23 if nm.length() == 1 else 19
			var col := Color(1, 1, 1, a * (1.0 if nm.length() == 1 else 0.7))
			if nm == "N":
				col = Color(Hud.ACCENT, a)
			var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string_outline(f, Vector2(x - w * 0.5, 20.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.78 * a))
			draw_string(f, Vector2(x - w * 0.5, 20.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		for i in 24:
			var x := _x_of(i * PI / 12.0, head)
			if x < 4.0 or x > size.x - 4.0 or i % 3 == 0:
				continue
			var y := 26.0 + pow(absf(x / size.x - 0.5) * 2.0, 2.0) * 8.0
			draw_line(Vector2(x, y - 3), Vector2(x, y + 3), Color(1, 1, 1, 0.25), 1.0)
		var pp: Vector3 = hud.game.player.global_position
		var home: Building = hud.game.city.index.building(int(hud.game.sim.player_home.get("bid", -1)))
		if home:
			_marker(_bearing(home.entrance_world - pp), head, Hud.ACCENT, false)
		var dest := hud.gps_target()
		if dest != Vector3.INF:
			_marker(_bearing(dest - pp), head, Hud.ROUTE, true)
		# seta do centro
		draw_colored_polygon(PackedVector2Array([Vector2(cx, 30), Vector2(cx - 7, 40), Vector2(cx + 7, 40)]), Color("f5c46b"))

	func _marker(b: float, head: float, col: Color, big: bool) -> void:
		var x := clampf(_x_of(b, head), 6.0, size.x - 6.0)
		var y := 38.0
		var r := 6.0 if big else 4.5
		draw_colored_polygon(PackedVector2Array([Vector2(x, y + r * 1.6), Vector2(x - r, y), Vector2(x, y - r), Vector2(x + r, y)]), col)


## Selinho redondo ao lado do dinheiro (carteira).
class Badge:
	extends Control
	var kind := "carteira"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 13.0, Color(0.08, 0.32, 0.22, 0.95))
		draw_arc(c, 13.0, 0, TAU, 32, Color(1, 1, 1, 0.25), 1.0, true)
		var r := Rect2(c + Vector2(-7, -5), Vector2(14, 10))
		draw_rect(r, Color(1, 1, 1, 0.95), false, 1.8)
		draw_rect(Rect2(c + Vector2(2, -1.5), Vector2(5, 3)), Color(1, 1, 1, 0.95))
