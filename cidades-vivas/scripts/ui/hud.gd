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

const ACCENT := Color("ff6b4a")
const ROUTE := Color("ff5d8f")
const TEAL := Color("3cc8c0")
const PANEL := Color(0.05, 0.06, 0.08, 0.78)
const TXT := Color(0.95, 0.95, 0.93)
const DIM := Color("cfd9e1")
const KIND_COL := {"crime": Color("ff4d5a"), "dinheiro": Color("58d68d"), "info": Color(0.9, 0.9, 0.9), "arma": Color("f5b041"), "missao": ACCENT}
const MAP_SIZE := Vector2(360, 214)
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
var _prompt_text := ""
var _pause_grid: GridContainer
var _pause_hint: Label
var _resume: Button
var _map_tick := 0.0
var _clock_tick := 0.0
var pause: Control
var intro: Control
var bubbles: Control
var dialogue: DialogueBox             # retrato + fala dos personagens da história
var waypoint := Vector3.INF           # destino marcado no mapa (botão direito no mapa M)
var route := PackedVector3Array()     # rota do GPS (mundo)
var route_len := 0.0
var _route_t := 0.0
var _route_from := Vector3.INF
var _bubble_pool: Array = []
var _money_shown := -1
var _dossier_id := -1


func setup(g: Node) -> void:
	game = g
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

static func panel_style(radius := 10, col := PANEL, border := Color(1, 1, 1, 0.07)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(1)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	s.anti_aliasing = true
	return s


func label(text: String, font: Font, size: int, col := TXT, shadow := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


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
	lbl_dist = label("", f_cond, 24, TXT, false)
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
	var clock_style := panel_style(7, Color("101926de"))
	clock_style.content_margin_top = 4
	clock_style.content_margin_bottom = 5
	clock_style.shadow_size = 3
	clock_panel.add_theme_stylebox_override("panel", clock_style)
	box.add_child(clock_panel)
	clock_panel.add_child(top)
	lbl_date = label("", f_med, 22, DIM, false)
	lbl_date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lbl_date)
	lbl_time = label("07:00", f_cond, 32, TXT, false)
	top.add_child(lbl_time)
	stars = Stars.new()
	stars.visible = false
	stars.custom_minimum_size = Vector2(420, 34)
	box.add_child(stars)
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_END
	mrow.add_theme_constant_override("separation", 10)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(mrow)
	lbl_money = label("R$ 0", f_cond, 38, TXT)
	lbl_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_money.pivot_offset = Vector2(200, 20)
	mrow.add_child(lbl_money)
	var wallet := Badge.new()
	wallet.kind = "carteira"
	wallet.custom_minimum_size = Vector2(30, 30)
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(wallet)
	ledger = VBoxContainer.new()
	_pin(ledger, Control.PRESET_CENTER_RIGHT, Vector2(-MARGIN - 420, -170), Vector2(420, 200))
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
	dossier.add_theme_stylebox_override("panel", panel_style(14))
	dossier.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dossier.position = Vector2(-446, -250)
	dossier.custom_minimum_size = Vector2(410, 0)
	dossier.visible = false
	dossier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dossier)
	dossier_body = VBoxContainer.new()
	dossier_body.add_theme_constant_override("separation", 4)
	dossier.add_child(dossier_body)


func _build_taxi() -> void:
	taxi_panel = PanelContainer.new()
	taxi_panel.add_theme_stylebox_override("panel", panel_style(14))
	taxi_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	taxi_panel.position = Vector2(36, -220)
	taxi_panel.custom_minimum_size = Vector2(430, 0)
	taxi_panel.visible = false
	root.add_child(taxi_panel)
	taxi_list = VBoxContainer.new()
	taxi_list.add_theme_constant_override("separation", 2)
	taxi_panel.add_child(taxi_list)


func _build_pause() -> void:
	pause = Control.new()
	pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause.visible = false
	root.add_child(pause)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause.add_child(bg)
	var col := VBoxContainer.new()
	_pin(col, Control.PRESET_CENTER, Vector2(-725, -475), Vector2(1450, 950))
	col.add_theme_constant_override("separation", 6)
	pause.add_child(col)
	var title := label("JOGO PAUSADO", f_cond, 68, TXT)
	col.add_child(title)
	var bar := ColorRect.new()
	bar.color = ACCENT
	bar.custom_minimum_size = Vector2(120, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(bar)
	var sub := label("CIDADES VIVAS    /    CONTROLES", f_med, 26, DIM)
	col.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	col.add_child(sp)
	_pause_grid = GridContainer.new()
	_pause_grid.columns = 4
	_pause_grid.add_theme_constant_override("h_separation", 22)
	_pause_grid.add_theme_constant_override("v_separation", 7)
	col.add_child(_pause_grid)
	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(0, 15)
	col.add_child(sp2)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	col.add_child(actions)
	_resume = _pause_action("Continuar", actions, toggle_pause)
	_pause_action("Salvar partida", actions, _save_from_pause)
	_pause_action("Celular", actions, _phone_from_pause)
	_pause_action("Mapa", actions, _map_from_pause)
	_pause_hint = label("", f_med, 23, TXT)
	col.add_child(_pause_hint)
	_fill_pause_keys()


func _pause_action(text: String, parent: HBoxContainer, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(236, 56)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", f_body)
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_stylebox_override("normal", panel_style(7, Color("192434")))
	for key in ["focus", "hover", "pressed"]:
		var style := panel_style(7, Color("462c30"), ACCENT)
		style.set_border_width_all(2)
		b.add_theme_stylebox_override(key, style)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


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
			["pad:lstick", "Andar / esterçar"], ["pad:rstick", "Mirar (no carro e no cavalo: girar a câmera)"],
			["pad:ls", "Correr (toque liga até soltar o analógico)"], ["pad:b", "Agachar (sem barulho)"],
			["pad:a", "Interagir / segure para arrombar"], ["pad:y", "Entrar, roubar ou sair do veículo / montar e desmontar"],
			["pad:rt", "Bater / atirar / acelerar"], ["pad:lt", "Mirar / frear e ré"],
			["pad:rb", "Freio de mão / pular / saltar"], ["pad:rb+pad:rstick", "A pé: girar e inclinar a câmera"],
			["pad:x", "Recarregar"], ["pad:lb", "Toque: próxima arma  ·  segure: roda de armas"],
			["pad:du", "Binóculo (analógico direito espia)"], ["pad:dd", "Modo de tiro / sirene (viatura)"],
			["pad:dl", "Chamar táxi"], ["pad:dr", "Buzina / assobiar para o cavalo"],
			["pad:rs", "Câmera de volta ao padrão"], ["pad:touch", "Câmera isométrica ou aberta (R1 + R3 também)"],
			["pad:back", "Mapa (△ teleporta, ✕ marca o GPS)"], ["pad:start", "Pausa"],
			["pad:ls+pad:b", "A cavalo: sobe e desce o andamento"], ["pad:dh", "Pescando: troca a isca"],
		]
		_pause_hint.text = "%s ou %s para voltar  ·  F10 para sair do jogo" % [Pad.label("start"), Pad.label("b")]
	else:
		keys = [
			["WASD", "Andar / dirigir"], ["Shift", "Correr"], ["C", "Agachar (sem barulho)"], ["E", "Interagir / segure para arrombar"],
			["F", "Entrar, roubar ou sair do veículo / montar e desmontar do cavalo"], ["T", "Chamar táxi"], ["B", "Binóculo (espiar e ver o dossiê)"], ["Q / R", "Girar a câmera (segure)"],
			["Roda", "Zoom"], ["Botão do meio", "Arrastar: girar e inclinar a câmera"], ["PgUp / PgDn", "Inclinar a câmera"], ["Home", "Câmera de volta ao padrão"], ["V", "Câmera isométrica ou aberta (vê o horizonte)"],
			["1 a 9", "Atalhos de arma"], ["Tab (segure)", "Roda de armas"], ["X", "Recarregar"], ["N", "Modo de tiro"], ["Clique", "Bater / atirar"], ["Botão dir.", "Mirar"],
			["Espaço", "Freio de mão / pular corrida"], ["H", "Buzina / assobiar para o cavalo"], ["G", "Sirene (viatura)"], ["M", "Mapa (clique marca, Enter teleporta)"],
			["Esc", "Pausa"], ["J", "Celular"], ["F5", "Salvar partida"], ["Shift / C", "A cavalo: sobe e desce o andamento"], ["E", "Na beira da água: pescar (1-4 isca)"],
		]
		_pause_hint.text = "Esc para voltar  ·  F10 para sair do jogo"
	for k: Array in keys:
		_pause_grid.add_child(_keycap(k[0]))
		var l := label(k[1], f_body, 22, DIM, false)
		l.custom_minimum_size = Vector2(490, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_pause_grid.add_child(l)


## O jogador trocou entre teclado e controle: refaz os ícones que estão na tela.
func on_pad_switched() -> void:
	set_prompt(_prompt_text)
	if pause.visible:
		_fill_pause_keys()
	if taxi_panel.visible:
		taxi_highlight(_taxi_pick)


## Destaca a linha escolhida no menu do táxi (controle: direcional ↑↓ e ✕).
func taxi_highlight(i: int) -> void:
	_taxi_pick = i
	var rows := taxi_list.get_children().slice(2)
	for r in rows.size():
		(rows[r] as CanvasItem).modulate = Color(1, 0.86, 0.35) if Pad.active and r == i else Color.WHITE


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
	var s := panel_style(4, Color(0.06, 0.07, 0.09, 0.84), Color(1, 1, 1, 0.10))
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 9
	s.shadow_size = 4
	if kind != "info":
		s.border_color = KIND_COL.get(kind, TXT)
		s.border_width_left = 4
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
			hb.add_child(label(kv[1].to_upper(), f_med, 23, TXT))
			hb.add_child(_keycap(Pad.prompt_key(kv[0])))
		else:
			hb.add_child(label(part, f_med, 22, DIM))
		prompt_box.add_child(hb)
		if i < parts.size() - 1:
			var sep := ColorRect.new()
			sep.color = Color(1, 1, 1, 0.14)
			sep.custom_minimum_size = Vector2(160, 1)
			sep.size_flags_horizontal = Control.SIZE_SHRINK_END
			prompt_box.add_child(sep)


## Marca (ou tira, com Vector3.INF) o destino do GPS.
func set_waypoint(p: Vector3) -> void:
	waypoint = p
	route = PackedVector3Array()
	route_len = 0.0
	_route_t = 0.0
	_route_from = Vector3.INF
	if p != Vector3.INF:
		toast("Destino marcado no GPS", "missao")


func gps_target() -> Vector3:
	if waypoint != Vector3.INF:
		return waypoint
	var p: Player = game.player
	if p.mode == Player.TAXI and p._taxi_dest != Vector3.ZERO:
		return p._taxi_dest
	return Vector3.INF


func _update_route(delta: float) -> void:
	var dest := gps_target()
	if dest == Vector3.INF:
		route = PackedVector3Array()
		route_len = 0.0
		return
	var pp: Vector3 = game.player.global_position
	if Vector2(pp.x - dest.x, pp.z - dest.z).length() < 12.0 and waypoint != Vector3.INF:
		set_waypoint(Vector3.INF)
		toast("Você chegou ao destino.", "missao")
		return
	_route_t -= delta
	if _route_t > 0.0 and _route_from != Vector3.INF and pp.distance_to(_route_from) < 18.0:
		_trim_route(pp, dest)
		return
	_route_t = 2.0
	_route_from = pp
	route = PackedVector3Array()
	var net: RoadNet = game.traffic.net if game.get("traffic") and game.traffic.get("net") else null
	if net:
		var hint := Vector3.ZERO
		var p: Player = game.player
		if p.mode == Player.DRIVE and is_instance_valid(p.vehicle):
			hint = p.vehicle.global_transform.basis.z
		var a := net.nearest_lane(pp, 90.0, hint)
		var b := net.nearest_lane(dest, 80.0)
		if int(a[0]) >= 0 and int(b[0]) >= 0:
			var path := net.find_path(int(a[0]), int(b[0]))
			if not path.is_empty():
				route.append(pp)
				for eid in path:
					var e: RoadNet.Edge = net.edges[eid]
					for q in e.pts:
						route.append(q)
				route.append(dest)
	if route.is_empty():
		route = PackedVector3Array([pp, dest])
	_trim_route(pp, dest)


## Corta o começo da rota que já ficou para trás e recalcula o que falta.
func _trim_route(pp: Vector3, dest: Vector3) -> void:
	if route.size() >= 3:
		var best := 0
		var bd := INF
		for i in mini(route.size(), 120):
			var d := Vector2(route[i].x - pp.x, route[i].z - pp.z).length_squared()
			if d < bd:
				bd = d
				best = i
		if best > 0:
			route = route.slice(best)
		route[0] = pp
	else:
		route = PackedVector3Array([pp, dest])
	route_len = 0.0
	for i in range(1, route.size()):
		route_len += Vector2(route[i].x - route[i - 1].x, route[i].z - route[i - 1].z).length()


func mark_taxi(t: Vehicle) -> void:
	map.taxi = t


func show_taxi_menu(open: bool, options: Array) -> void:
	taxi_panel.visible = open
	for c in taxi_list.get_children():
		taxi_list.remove_child(c)
		c.queue_free()
	if not open:
		return
	_taxi_pick = 0
	taxi_list.add_child(label("TÁXI  ·  para onde?", f_cond, 34, TXT, false))
	var bar := ColorRect.new()
	bar.color = Color("f4d03f")
	bar.custom_minimum_size = Vector2(70, 4)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	taxi_list.add_child(bar)
	var p: Player = game.player
	for i in options.size():
		var o: Dictionary = options[i]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.add_child(_keycap(str(i + 1)))
		hb.modulate = Color(1, 0.86, 0.35) if Pad.active and i == _taxi_pick else Color.WHITE
		hb.add_child(label(o["nome"], f_body, 24, TXT, false))
		var fare := 6 + int(p.global_position.distance_to(o["pos"]) * 0.035)
		var lf := label("R$ %d" % fare, f_med, 22, DIM, false)
		lf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hb.add_child(lf)
		taxi_list.add_child(hb)


func _input(ev: InputEvent) -> void:
	# com a caixa de fala aberta, interagir avança a fala (e não abre porta nem pega objeto)
	if dialogue and dialogue.visible and ev.is_action_pressed("interagir"):
		dialogue.advance()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pausar"):
		if taxi_panel.visible and game.player.mode == Player.TAXI:
			game.player._taxi_leave()
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
	elif pause.visible and ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B:
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("sair") and get_tree().paused:
		get_tree().quit()


func toggle_pause() -> void:
	pause.visible = not pause.visible
	if pause.visible:
		_fill_pause_keys()
		_resume.grab_focus()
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
		c.queue_free()
	var sim: SimWorld = game.sim
	var name_l := label(p.full_name().to_upper(), f_cond, 38, TXT, false)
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
	dossier_body.add_child(label(sub, f_med, 22, ACCENT, false))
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
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	for nd: Dictionary in DB.needs:
		grid.add_child(label(String(nd["nome"]), f_body, 18, DIM, false))
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(240, 8)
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
	vl.custom_minimum_size = Vector2(280, 0)
	hb.add_child(vl)
	dossier_body.add_child(hb)


func _bump_money() -> void:
	var tw := lbl_money.create_tween()
	lbl_money.scale = Vector2(1.08, 1.08)
	tw.tween_property(lbl_money, "scale", Vector2.ONE, 0.25)


# ------------------------------------------------------------------ quadro a quadro

func _process(delta: float) -> void:
	if game == null or game.player == null or get_tree().paused:
		return
	var p: Player = game.player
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
			lbl_ammo.text = "%.0f s em pé  ·  %d manobras%s" % [float(info["t"]), int(info["turns"]), ("  ·  TUBO" if p.surf.in_tube else "")]
		else:
			lbl_ammo.text = "Onda a %.1f m/s" % p.surf.wave_speed
	else:
		if p.has_method("weapon_label"):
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
	if _map_tick <= 0.0 or _route_t <= 0.0 and waypoint != Vector3.INF:
		_map_tick = 1.0 / (30.0 if driving else 18.0)
		lbl_place.text = game.place_name(p.global_position)
		_update_route(delta)
		map.route = route
		lbl_dist.visible = route_len > 0.0
		if lbl_dist.visible:
			lbl_dist.text = ("%.1f km" % (route_len / 1000.0)).replace(".", ",") if route_len >= 1000.0 else "%d m" % (int(route_len / 10.0) * 10)
			lbl_dist.reset_size()
		map.queue_redraw()
		map_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		if map_mat:
			var alert := Color(0, 0, 0, 0)
			if int(game.crime.wanted) > 0:
				alert = Color(1.0, 0.23, 0.29, 0.85) if (Time.get_ticks_msec() / 400) % 2 == 0 else Color(0.23, 0.48, 1.0, 0.85)
			map_mat.set_shader_parameter("alert", alert)
	else:
		_route_t -= delta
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
		pc.visible = true
		n += 1
	for i in range(n, _bubble_pool.size()):
		(_bubble_pool[i] as Control).visible = false


static func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


# ------------------------------------------------------------------ minimapa

class MiniMap:
	extends Control
	## Minimapa que gira com a câmera. Por baixo, o mapa do estado com as ruas, calçadas, prédios,
	## praças e matas desenhadas de perto (StateMap); por cima, carros, ônibus, polícia, ícones dos
	## serviços (hospital, delegacia, escola, mercado, hotel, bombeiros), nomes das ruas, rota do
	## GPS e marcas na borda para o destino e a casa quando ficam fora do quadro. Afasta o zoom
	## dirigindo rápido.
	const ZOOM_FOOT := 2.1
	const ZOOM_FAST := 1.0
	const POI := {
		"hospital": ["saude", Color("d64545")], "upa": ["saude", Color("d64545")], "posto_saude": ["saude", Color("e06767")],
		"delegacia": ["policia", Color("2f5fb3")], "batalhao": ["policia", Color("2f5fb3")], "base_policia": ["policia", Color("3d6fc4")],
		"bombeiros": ["fogo", Color("e0612f")], "escola": ["escola", Color("d39a22")], "creche": ["escola", Color("d39a22")],
		"faculdade": ["escola", Color("b9861c")], "hotel": ["cama", Color("8a5fb0")], "pousada": ["cama", Color("8a5fb0")],
		"supermercado": ["carrinho", Color("2e9e6a")], "atacarejo": ["carrinho", Color("2e9e6a")],
	}
	var game: Node
	var tex: ImageTexture
	var origin := Vector2.ZERO
	var scale_px := ZOOM_FOOT
	var taxi: Vehicle
	var route := PackedVector3Array()
	var _cells: Dictionary = {}       # Vector2i -> {"names": [[nome, a, b]], "pois": [[uso, pos]]}

	func build_image() -> void:
		var nav: Nav = game.nav
		var city: CityBuilder.Result = game.city
		var img := Image.create(nav.size.x, nav.size.y, false, Image.FORMAT_RGBA8)
		origin = nav.origin
		var c_land := Color("27302a")
		var c_hill := Color("2f3b2f")
		var c_sand := Color("8a7d5f")
		var c_water := Color("1d4a66")
		var c_block := Color("3b434d")
		var c_road := Color("858d98")
		var c_bld := Color("5b6573")
		var c_yard := Color("46505c")
		var c_cross := Color("c9cdd2")
		var tr := city.terrain
		for z in nav.size.y:
			for x in nav.size.x:
				var cc := Vector2i(x, z)
				var wp := nav.cell_pos(cc)
				var col := c_land
				var h := tr.height(wp.x, wp.z)
				if h < tr.sea_level - 0.05:
					col = c_water.lerp(Color("133447"), clampf((tr.sea_level - h) / 6.0, 0.0, 1.0))
				elif wp.z > tr.sand_z - 1.0:
					col = c_sand
				elif h > 2.5:
					col = c_hill
				var w := nav.grid.get_point_weight_scale(cc)
				if w > 5.0:
					col = c_road
				var bid := nav.bid_map[z * nav.size.x + x]
				if bid >= 0:
					col = c_bld if nav.grid.is_point_solid(cc) else c_yard
				img.set_pixel(x, z, col)
		for q in city.quadras:
			var rc: Rect2 = q["rect"]
			for z in range(int(rc.position.y - origin.y), int(rc.end.y - origin.y)):
				for x in range(int(rc.position.x - origin.x), int(rc.end.x - origin.x)):
					if x >= 0 and z >= 0 and x < nav.size.x and z < nav.size.y and nav.bid_map[z * nav.size.x + x] < 0:
						img.set_pixel(x, z, c_block)
		for cw: Rect2 in city.crosswalks:
			for z in range(int(cw.position.y - origin.y), int(cw.end.y - origin.y)):
				for x in range(int(cw.position.x - origin.x), int(cw.end.x - origin.x)):
					if x >= 0 and z >= 0 and x < nav.size.x and z < nav.size.y and nav.grid.get_point_weight_scale(Vector2i(x, z)) < 5.0 and nav.bid_map[z * nav.size.x + x] < 0:
						var on_road: bool = city.net.on_road(nav.cell_pos(Vector2i(x, z)))
						if on_road:
							img.set_pixel(x, z, c_cross)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)

	func _to_map(p: Vector3) -> Vector2:
		return Vector2(p.x - origin.x, p.z - origin.y)

	## Nomes de rua (trechos retos compridos) e serviços de uma célula do mapa grande; guardado.
	func _cell_info(cv: CostaVerde, k: Vector2i) -> Dictionary:
		if _cells.has(k):
			return _cells[k]
		var names: Array = []
		for rd: Dictionary in cv.data.roads_in_cell(k.x, k.y):
			var nm := String(rd["name"])
			if nm == "":
				continue
			var pts: PackedVector3Array = rd["pts"]
			var fl: PackedByteArray = rd["flags"]
			# junta pontos seguidos enquanto a via segue quase reta
			var i := 0
			while i < pts.size() - 1:
				if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0:
					i += 1
					continue
				var a := Vector2(pts[i].x, pts[i].z)
				var j := i + 1
				var dir := (Vector2(pts[j].x, pts[j].z) - a).normalized()
				while j + 1 < pts.size():
					var nd := (Vector2(pts[j + 1].x, pts[j + 1].z) - Vector2(pts[j].x, pts[j].z)).normalized()
					if nd.dot(dir) < 0.985:
						break
					j += 1
				var b := Vector2(pts[j].x, pts[j].z)
				if a.distance_to(b) > 24.0:
					names.append([nm, a, b])
				i = j
		var pois: Array = []
		var civic: CivicPlan = CivicPlan._shared if CivicPlan._shared_for == cv.data else null
		if civic:
			for bd: Dictionary in cv.data.buildings_in_cell(k.x, k.y):
				var uso := String(civic.info(int(bd["id"])).get("uso", ""))
				if POI.has(uso):
					pois.append([uso, Vector2(float(bd["x"]), float(bd["z"]))])
		var info := {"names": names, "pois": pois}
		_cells[k] = info
		if _cells.size() > 80:
			_cells.erase(_cells.keys()[0])
		return info

	func _draw() -> void:
		if tex == null or game.player == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("1b2026"))
		var cam: CameraRig = game.camera
		var f := cam.forward_flat()
		var ang := -PI * 0.5 - atan2(f.z, f.x)
		# zoom abre com a velocidade (dirigindo rápido dá para ver o próximo cruzamento)
		var kmh := 0.0
		var my_car: Vehicle = null
		if game.player.mode == Player.DRIVE and is_instance_valid(game.player.vehicle):
			my_car = game.player.vehicle
			kmh = absf(my_car.speed) * 3.6
		var zt := lerpf(ZOOM_FOOT, ZOOM_FAST, clampf((kmh - 25.0) / 70.0, 0.0, 1.0))
		scale_px = lerpf(scale_px, zt, 0.04)
		var c := size * 0.5 + Vector2(0, 26)
		var ppos: Vector3 = game.player.global_position
		var pp: Vector2 = _to_map(ppos)
		draw_set_transform(c, ang, Vector2(scale_px, scale_px))
		# o estado inteiro por baixo (mapa de Costa Verde + ruas, prédios e matas das células de perto)
		var costa: CostaVerde = game.get("costa")
		if costa:
			StateMap.draw_world(self, costa, Vector2(ppos.x, ppos.z), ppos)
		draw_texture(tex, -pp)
		# carros (na cor de cada um), estacionados e andando
		_draw_cars(pp, ppos, my_car)
		# pontos de ônibus
		for st: Dictionary in game.city.bus_stops:
			var sp := _to_map(st["pos"]) - pp
			draw_circle(sp, 2.4, Color(0, 0, 0, 0.45))
			draw_circle(sp, 1.8, Color("3cc8c0"))
		# polícia
		for car: Vehicle in game.crime.cars:
			if is_instance_valid(car):
				draw_circle(_to_map(car.global_position) - pp, 3.0, Color("2e86ff") if Engine.get_process_frames() % 30 < 15 else Color("ff4d5a"))
		for cop in game.crime.cops:
			if is_instance_valid(cop) and cop.alive():
				draw_circle(_to_map(cop.global_position) - pp, 1.8, Color("4d8dff"))
		if is_instance_valid(taxi):
			draw_circle(_to_map(taxi.global_position) - pp, 3.2, Color("f4d03f"))
		# rota do GPS: contorno escuro e linha rosa por cima, e o alfinete do destino
		if route.size() >= 2:
			var rp := PackedVector2Array()
			for q in route:
				rp.append(_to_map(q) - pp)
			draw_polyline(rp, Color(0.1, 0.02, 0.06, 0.55), 7.0 / scale_px, true)
			draw_polyline(rp, Hud.ROUTE, 4.6 / scale_px, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var to_screen := func(w: Vector2) -> Vector2: return c + (w - Vector2(ppos.x, ppos.z)).rotated(ang) * scale_px
		# nomes de rua e ícones dos serviços (sempre em pé, na tela)
		if costa and costa.ready_ok:
			_draw_street_names(costa, ppos, to_screen)
			_draw_pois(costa, ppos, to_screen)
		# casa e destino: no mapa ou presos na borda apontando para onde estão
		var home: Building = game.city.index.building(int(game.sim.player_home.get("bid", -1)))
		if home:
			_edge_marker(to_screen.call(Vector2(home.entrance_world.x, home.entrance_world.z)), "casa", Color("ff6b4a"))
		if route.size() >= 2:
			var dq: Vector3 = route[route.size() - 1]
			_edge_marker(to_screen.call(Vector2(dq.x, dq.z)), "destino", Hud.ROUTE)
		# jogador: seta na direção em que olha
		var yaw: float = game.player.rotation.y
		if my_car:
			yaw = my_car.rotation.y
		var wd := Vector2(sin(yaw), cos(yaw)).rotated(ang)
		var side := Vector2(-wd.y, wd.x)
		var tip := c + wd * 11.0
		var pts := PackedVector2Array([tip, c - wd * 7.0 + side * 7.0, c - wd * 3.0, c - wd * 7.0 - side * 7.0])
		draw_circle(c, 15.0, Color(1, 1, 1, 0.10))
		draw_colored_polygon(pts, Color.WHITE)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.6), 1.5, true)
		# pontos cardeais na borda (N em destaque)
		var rad := minf(size.x, size.y) * 0.5 - 16.0
		var font: Font = game.hud.f_cond
		for i in 4:
			var nm: String = ["N", "L", "S", "O"][i]
			var dirv := Vector2(0, -1).rotated(ang + i * PI * 0.5)
			var at := _clamp_to_frame(size * 0.5 + dirv * 400.0, 16.0)
			if i == 0:
				at = dirv * rad + size * 0.5
				draw_circle(at, 11.0, Color(0, 0, 0, 0.55))
				draw_string(font, at + Vector2(-5, 7), nm, HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color.WHITE)
			else:
				draw_circle(at, 8.0, Color(0, 0, 0, 0.35))
				var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(font, at + Vector2(-w * 0.5, 5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.75))
		# escala
		var m := 50.0 if scale_px > 1.5 else 100.0
		var bar := m * scale_px
		var b0 := Vector2(size.x - 18.0 - bar, 24.0)
		draw_line(b0, b0 + Vector2(bar, 0), Color(0, 0, 0, 0.5), 4.0)
		draw_line(b0, b0 + Vector2(bar, 0), Color(1, 1, 1, 0.85), 2.0)
		draw_line(b0 + Vector2(0, -4), b0 + Vector2(0, 2), Color(1, 1, 1, 0.85), 2.0)
		draw_line(b0 + Vector2(bar, -4), b0 + Vector2(bar, 2), Color(1, 1, 1, 0.85), 2.0)
		var mt := "%d m" % int(m)
		var mw := font.get_string_size(mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, b0 + Vector2(bar - mw, -6), mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.6))
		draw_string(font, b0 + Vector2(bar - mw, -6), mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.9))

	func _car_poly(v: Vehicle, pp: Vector2, grow: float) -> PackedVector2Array:
		var p := _to_map(v.global_position) - pp
		var bz := v.global_transform.basis.z
		var fw := Vector2(bz.x, bz.z).normalized()
		var sd := Vector2(-fw.y, fw.x)
		var hl := v.length * 0.5 + grow
		var hw := v.width * 0.5 + grow
		return PackedVector2Array([p + fw * hl + sd * hw, p + fw * hl - sd * hw, p - fw * hl - sd * hw, p - fw * hl + sd * hw])

	func _draw_cars(pp: Vector2, ppos: Vector3, mine: Vehicle) -> void:
		var list: Array = []
		var tr: Traffic = game.get("traffic")
		if tr:
			for v: Vehicle in tr.parked:
				list.append(v)
			for cr: Traffic.Car in tr.cars:
				list.append(cr.v)
		var rt: RegionTraffic = game.get("region_traffic")
		if rt:
			for rc: RegionTraffic.RCar in rt.cars:
				list.append(rc.v)
		var reach := 260.0 / scale_px * 2.1
		for v: Vehicle in list:
			if not is_instance_valid(v) or v == mine or v.is_police or v == taxi:
				continue
			var gp := v.global_position
			if absf(gp.x - ppos.x) > reach or absf(gp.z - ppos.z) > reach:
				continue
			draw_colored_polygon(_car_poly(v, pp, 0.35), Color(0, 0, 0, 0.5))
			var col := v.color
			if v.is_bus:
				col = Color("2f9e8f")
			elif v.is_taxi:
				col = Color("f4d03f")
			draw_colored_polygon(_car_poly(v, pp, 0.0), col)

	func _draw_street_names(cv: CostaVerde, ppos: Vector3, to_screen: Callable) -> void:
		var k0 := CostaVerde.cell_of(ppos)
		var here := Vector2(ppos.x, ppos.z)
		var cands: Array = []
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for e: Array in _cell_info(cv, k0 + Vector2i(dx, dz))["names"]:
					var a: Vector2 = e[1]
					var b: Vector2 = e[2]
					var q := Geometry2D.get_closest_point_to_segment(here, a, b)
					cands.append([q.distance_to(here), e[0], a, b])
		cands.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var font: Font = game.hud.f_med
		var used := {}
		var placed: Array = []
		var view := Rect2(Vector2(18, 18), size - Vector2(36, 36))
		for cd: Array in cands:
			if used.size() >= 4:
				break
			var nm: String = cd[1]
			if used.has(nm):
				continue
			var sa: Vector2 = to_screen.call(cd[2])
			var sb: Vector2 = to_screen.call(cd[3])
			# o pedaço do trecho que aparece no quadro
			var cut := _clip(sa, sb, view)
			if cut.is_empty():
				continue
			sa = cut[0]
			sb = cut[1]
			var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			if sa.distance_to(sb) < w + 12.0:
				continue
			var mid := (sa + sb) * 0.5
			var clash := false
			for pq: Vector2 in placed:
				if pq.distance_to(mid) < 60.0:
					clash = true
					break
			if clash or mid.distance_to(size * 0.5 + Vector2(0, 26)) < 22.0:
				continue
			var a := (sb - sa).angle()
			if a > PI * 0.5:
				a -= PI
			elif a < -PI * 0.5:
				a += PI
			draw_set_transform(mid, a, Vector2.ONE)
			draw_string_outline(font, Vector2(-w * 0.5, 5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.05, 0.06, 0.08, 0.75))
			draw_string(font, Vector2(-w * 0.5, 5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			used[nm] = true
			placed.append(mid)

	static func _clip(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
		## Recorta o segmento a-b no retângulo r (Liang-Barsky); vazio se fica todo fora.
		var t0 := 0.0
		var t1 := 1.0
		var d := b - a
		var p := [-d.x, d.x, -d.y, d.y]
		var q := [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y]
		for i in 4:
			if absf(p[i]) < 1e-6:
				if q[i] < 0.0:
					return PackedVector2Array()
				continue
			var t: float = q[i] / p[i]
			if p[i] < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
		if t0 > t1:
			return PackedVector2Array()
		return PackedVector2Array([a + d * t0, a + d * t1])

	func _draw_pois(cv: CostaVerde, ppos: Vector3, to_screen: Callable) -> void:
		var k0 := CostaVerde.cell_of(ppos)
		var view := Rect2(Vector2(10, 10), size - Vector2(20, 20))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for e: Array in _cell_info(cv, k0 + Vector2i(dx, dz))["pois"]:
					var sp: Vector2 = to_screen.call(e[1])
					if view.has_point(sp):
						_poi_icon(sp, POI[e[0]][0], POI[e[0]][1])

	func _poi_icon(p: Vector2, kind: String, col: Color) -> void:
		var w := Color(1, 1, 1, 0.96)
		draw_circle(p + Vector2(0.8, 1.2), 8.0, Color(0, 0, 0, 0.4))
		draw_circle(p, 7.5, col)
		draw_arc(p, 7.5, 0, TAU, 24, Color(1, 1, 1, 0.85), 1.3, true)
		match kind:
			"saude":
				draw_rect(Rect2(p - Vector2(1.3, 4.2), Vector2(2.6, 8.4)), w)
				draw_rect(Rect2(p - Vector2(4.2, 1.3), Vector2(8.4, 2.6)), w)
			"policia":
				var star := PackedVector2Array()
				for i in 10:
					var r := 4.6 if i % 2 == 0 else 1.9
					star.append(p + Vector2(0, -r).rotated(i * PI / 5.0))
				draw_colored_polygon(star, w)
			"fogo":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4.8), p + Vector2(3.4, 0.2), p + Vector2(2.4, 3.6),
					p + Vector2(-2.4, 3.6), p + Vector2(-3.4, 0.2), p + Vector2(-1.2, -1.6)]), w)
			"escola":
				draw_rect(Rect2(p + Vector2(-4.4, -3.0), Vector2(4.0, 6.0)), w)
				draw_rect(Rect2(p + Vector2(0.4, -3.0), Vector2(4.0, 6.0)), w)
			"cama":
				draw_rect(Rect2(p + Vector2(-4.6, -0.4), Vector2(9.2, 2.6)), w)
				draw_rect(Rect2(p + Vector2(-4.6, -2.8), Vector2(3.0, 2.2)), w)
				draw_rect(Rect2(p + Vector2(-4.6, 2.2), Vector2(1.2, 1.6)), w)
				draw_rect(Rect2(p + Vector2(3.4, 2.2), Vector2(1.2, 1.6)), w)
			"carrinho":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-4.4, -3.2), p + Vector2(4.4, -3.2), p + Vector2(3.2, 1.2), p + Vector2(-3.0, 1.2)]), w)
				draw_circle(p + Vector2(-2.2, 3.0), 1.1, w)
				draw_circle(p + Vector2(2.2, 3.0), 1.1, w)

	func _clamp_to_frame(sp: Vector2, inset: float) -> Vector2:
		var ctr := size * 0.5
		var d := sp - ctr
		var half := ctr - Vector2(inset, inset)
		var t := 1.0
		if absf(d.x) > 0.001:
			t = minf(t, half.x / absf(d.x))
		if absf(d.y) > 0.001:
			t = minf(t, half.y / absf(d.y))
		return ctr + d * t

	func _edge_marker(sp: Vector2, kind: String, col: Color) -> void:
		## Dentro do quadro: o alfinete (destino) ou a casinha (casa). Fora: preso na borda, com
		## uma ponta virada para onde está.
		var inside := Rect2(Vector2(12, 12), size - Vector2(24, 24)).has_point(sp)
		var at := sp if inside else _clamp_to_frame(sp, 14.0)
		if not inside:
			var dir := (sp - at).normalized()
			var sd := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([at + dir * 13.0, at + dir * 5.0 + sd * 6.0, at + dir * 5.0 - sd * 6.0]), col)
		if kind == "destino":
			if inside:
				draw_colored_polygon(PackedVector2Array([at, at + Vector2(-5, -9), at + Vector2(5, -9)]), col)
				at += Vector2(0, -12)
			draw_circle(at, 7.6, Color(0, 0, 0, 0.5))
			draw_circle(at, 6.4, col)
			draw_circle(at, 2.4, Color.WHITE)
		else:
			draw_circle(at, 7.6, Color(0, 0, 0, 0.5))
			draw_circle(at, 6.6, col)
			var wc := Color(1, 1, 1, 0.96)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.4), at + Vector2(4.4, -0.4), at + Vector2(-4.4, -0.4)]), wc)
			draw_rect(Rect2(at + Vector2(-3.0, -0.6), Vector2(6.0, 4.2)), wc)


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

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(-9, -1, 247, 63), Color("101926d9"))
		draw_rect(Rect2(-9, -1, 4, 63), Color("ff6b4a"))
		var low := health < 0.3
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008) if low else 1.0
		_row(Vector2(0, 8), "vida", health, Color("e8899b").lerp(Color("ff3b5c"), 1.0 if low else 0.0), pulse, 151.0)
		if diving:
			_row(Vector2(0, 34), "ar", breath, Color("a9dcf5") if breath > 0.25 else Color("ff4d5a"), 1.0, 151.0)
		else:
			_row(Vector2(0, 34), "folego", stamina, Color("9fd8e6") if stamina > 0.25 else Color("f5b041"), 1.0, 151.0)

	func _row(o: Vector2, kind: String, v: float, col: Color, alpha: float, w: float) -> void:
		var c := o + Vector2(10, 9)
		draw_circle(c, 10.0, Color(0, 0, 0, 0.55))
		_icon(c, kind, Color(1, 1, 1, 0.92))
		var r := Rect2(o + Vector2(28, 4), Vector2(w, 10))
		draw_string(font, o + Vector2(185, 16), "%d" % roundi(clampf(v, 0.0, 1.0) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 39, 21, col)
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
