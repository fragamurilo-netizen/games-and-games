class_name Phone
extends Control
## Celular Aurora OS (cap. 31): os 21 aplicativos, com o que a cidade realmente tem
## agora (dinheiro, hora, missão, contatos da história, GPS, notícias do procurado).

const APPS := [
	["telefone", "Telefone"], ["mensagens", "Mensagens"], ["contatos", "Contatos"],
	["mapa", "Mapa"], ["role", "Rolê"], ["banco", "Banco Sol"], ["camera", "Câmera"],
	["corrida", "Corrida"], ["rango", "Rango"], ["bico", "Bico"], ["classificados", "Classificados"],
	["match", "Match"], ["noticias", "Notícias"], ["musica", "Música"], ["agenda", "Agenda"],
	["saude", "Saúde"], ["ingressos", "Ingressos"], ["placar", "Placar"], ["achar", "Achar"],
	["notas", "Notas"], ["ajustes", "Ajustes"],
]

var game: Node
var battery := 0.86
var silent := false
var notes := ""
var photos: Array[String] = []
var messages: Array[String] = []
var open_app := ""
var _body: RichTextLabel
var _notes: TextEdit
var _grid: GridContainer
var _choices: VBoxContainer
var _last_app: Button
var _title: Label
var _status: Label
var _back_button: Button
var _action: Button
var _was_paused := false
const FONT := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const HEAD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const ACTIONS := {"mapa": "Marcar no GPS", "camera": "Tirar foto", "rango": "Confirmar pedido   ·   R$ 28", "ajustes": "Silenciar notificações"}


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.49)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hide_phone())
	add_child(dim)
	var card := PanelContainer.new()
	card.name = "Aurora"
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.offset_left = 66
	card.offset_top = -460
	card.offset_right = 618
	card.offset_bottom = 460
	var skin := Hud.panel_style(30, Color("0b1221"), Color("445264"))
	skin.set_border_width_all(3)
	skin.content_margin_top = 24
	skin.content_margin_bottom = 20
	skin.shadow_size = 18
	card.add_theme_stylebox_override("panel", skin)
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	_status = _label("", FONT, 19, Color("b8c8dc"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)
	_title = _label("Aurora OS", HEAD, 42, Color("fcf8f5"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 9)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_grid)
	for pair in APPS:
		var b := _button("")
		b.custom_minimum_size = Vector2(154, 88)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = pair[1]
		b.pressed.connect(_open.bind(String(pair[0])))
		_grid.add_child(b)
		var icon := AppIcon.new()
		icon.app = String(pair[0])
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(icon)
		var caption := _label(pair[1], FONT, 19, Color("e8edf6"))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_top = -33
		caption.offset_bottom = -8
		b.add_child(caption)
		if _last_app == null:
			_last_app = b
	_body = RichTextLabel.new()
	_body.custom_minimum_size = Vector2(420, 200)
	_body.scroll_active = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_font_override("normal_font", FONT)
	_body.add_theme_font_size_override("normal_font_size", 23)
	_body.add_theme_constant_override("line_separation", 8)
	var paper := Hud.panel_style(16, Color("162033"))
	paper.shadow_size = 0
	paper.content_margin_top = 24
	_body.add_theme_stylebox_override("normal", paper)
	col.add_child(_body)
	_notes = TextEdit.new()
	_notes.accessibility_name = "Minhas notas"
	_notes.placeholder_text = "Escreva aqui. As notas ficam no salvamento da partida."
	_notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_notes.add_theme_font_override("font", FONT)
	_notes.add_theme_font_size_override("font_size", 23)
	_notes.add_theme_constant_override("line_spacing", 6)
	_notes.add_theme_stylebox_override("normal", paper)
	_notes.text_changed.connect(func() -> void: notes = _notes.text)
	col.add_child(_notes)
	_action = _button("")
	_action.pressed.connect(_perform_action)
	col.add_child(_action)
	_choices = VBoxContainer.new()
	col.add_child(_choices)
	_back_button = _button("Fechar")
	_back_button.pressed.connect(_back)
	col.add_child(_back_button)
	visible = false


func _label(text: String, font: Font, fs: int, tint: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", tint)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 50
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 21)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var active := state != "normal"
		var style := Hud.panel_style(12, Color("253449") if active else Color("182435"), Hud.ACCENT if active else Color("233448"))
		style.shadow_size = 0
		style.set_border_width_all(2 if active else 1)
		if state == "focus":
			style.draw_center = false
		b.add_theme_stylebox_override(state, style)
	return b


func toggle() -> void:
	if visible:
		hide_phone()
	else:
		show_phone()


func show_phone() -> void:
	if visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	battery = maxf(battery - 0.01, 0.05)
	_refresh_home()
	if game and game.missions and game.missions.stage == "escolha":
		_open("agenda")


func hide_phone() -> void:
	if not visible:
		return
	visible = false
	open_app = ""
	get_tree().paused = _was_paused


func _back() -> void:
	if open_app == "":
		hide_phone()
	else:
		_refresh_home()


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("pausar"):
		_back()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("celular"):
		if ev is InputEventKey and _notes.has_focus():
			return # O J faz parte da anotação.
		hide_phone()
		get_viewport().set_input_as_handled()


func notify(title: String, text: String) -> void:
	messages.append("%s — %s" % [title, text])
	if messages.size() > 40:
		messages.pop_front()
	if game and game.hud and not silent:
		game.hud.toast(title, "info")


func snapshot() -> Dictionary:
	return {"bateria": battery, "silencio": silent, "notas": notes, "fotos": photos.duplicate(), "mensagens": messages.duplicate()}


func restore(data: Dictionary) -> void:
	battery = float(data.get("bateria", battery))
	silent = bool(data.get("silencio", false))
	notes = String(data.get("notas", ""))
	photos.clear()
	for s in data.get("fotos", []):
		photos.append(String(s))
	messages.clear()
	for s in data.get("mensagens", []):
		messages.append(String(s))


func text_for(app: String) -> String:
	var row := current_mission()
	match app:
		"telefone":
			return "190 Polícia\n192 SAMU\n193 Bombeiros\n\nRô Bastos\nKaique Farol\nDelegado Aurélio Farias"
		"mensagens":
			var lines := "Rô: Cheguei. O 1104 está no seu nome.\n"
			for m in messages:
				lines += m + "\n"
			return lines
		"contatos":
			return "Rô Bastos · prima\nKaique Farol · morro\nAurélio Farias · delegado\nMarina Kato · jornalista\nAugusto Quintela · senador"
		"mapa":
			if row.is_empty():
				return "Nenhum destino de missão."
			return "Missão: %s\n%s\nMarque o local para ver a rota no minimapa." % [row.get("nome", ""), row.get("onde", row.get("cidade", ""))]
		"role":
			return "Ninguém postou ainda hoje. Sua fama segue as estrelas: %d." % Game.wanted
		"banco":
			return "Banco Sol\nSaldo: R$ %d\nEstrelas na rua: %d\nPIX para um contato sai do saldo na hora." % [Game.money, Game.wanted]
		"camera":
			return "Galeria   ·   %d registro(s)" % photos.size()
		"corrida":
			return "Corrida pede um carro de verdade da cidade. O táxi da rua (T) continua valendo."
		"rango":
			return "Pé na Areia · pastel e caldo\nBar do Cais · prato feito\nO entregador é um morador. O pedido desconta R$ 28."
		"bico":
			return "Vagas abertas nas lojas e nos prédios de serviço da cidade. Falar com o gerente no balcão."
		"classificados":
			return "Carro usado, kitnet, móvel de quem está de mudança. O anúncio usa o preço do mundo, não uma tabela falsa."
		"match":
			return "Só adultos. Perfil some se a pessoa já tem par ou é menor de 18."
		"noticias":
			return "Costa Verde, %s.\n%s" % [Clock.long_label() if Clock.has_method("long_label") else Clock.hour_f(), "A polícia procura alguém." if Game.wanted > 0 else "O dia segue sem manchete grande."]
		"musica":
			return "Rádios: Maré FM, Serra Azul, Rio Jaraqui, Eixo, Paulânia.\nToca no fone ou no carro."
		"agenda":
			if row.is_empty():
				return "Agenda vazia."
			return "Agora: %s\n%s" % [row.get("nome", ""), row.get("resumo", "")]
		"saude":
			var life := 100.0
			if game and game.player:
				life = game.player.health
			return "Vida %.0f\nBateria do aparelho %.0f%%" % [life, battery * 100.0]
		"ingressos":
			return "Paulânia Arena e o estádio da cidade anunciam jogo no fim de semana."
		"placar":
			return "Estadual ainda sem rodada fechada neste save. O placar enche quando o calendário rodar."
		"achar":
			return "Este aparelho está com você. Compartilhar a localização é uma escolha, não o padrão."
		"notas":
			return notes if notes != "" else "Caderno vazio. A primeira página cifrada aparece na missão 6."
		"ajustes":
			return "Silencioso: %s\nBateria %.0f%%" % ["ligado" if silent else "desligado", battery * 100.0]
		_:
			return ""


func _open(app: String) -> void:
	open_app = app
	for i in APPS.size():
		if APPS[i][0] == app:
			_title.text = APPS[i][1]
			_last_app = _grid.get_child(i)
			break
	_grid.visible = false
	_body.visible = app != "notas"
	_notes.visible = app == "notas"
	if _notes.visible:
		_notes.text = notes
	_body.text = text_for(app)
	_body.scroll_to_line(0)
	_back_button.text = "Voltar"
	_action.visible = ACTIONS.has(app) and (app != "mapa" or not current_mission().is_empty())
	_action.text = ACTIONS.get(app, "")
	if app == "ajustes" and silent:
		_action.text = "Ativar notificações"
	_fill_choices()
	if _notes.visible:
		_notes.grab_focus()
		_notes.set_caret_line(_notes.get_line_count() - 1)
		_notes.set_caret_column(_notes.get_line(_notes.get_caret_line()).length())
	elif _action.visible:
		_action.grab_focus()
	elif _choices.visible:
		(_choices.get_child(0) as Button).grab_focus()
	else:
		_back_button.grab_focus()


# Só confirmar executa uma ação. Consultar o preço ou o estado do GPS não altera a partida.
func _perform_action() -> void:
	match open_app:
		"mapa":
			if game and game.missions and game.hud:
				var marker: Vector3 = game.missions.marker()
				if marker == Vector3.INF:
					_body.text = "Esta missão ainda não tem um destino no mapa."
					return
				game.hud.set_waypoint(marker)
				_body.text = text_for("mapa").get_slice("\n", 0) + "\n\nDestino marcado no GPS."
		"camera":
			photos.append("foto_%d" % photos.size())
			_body.text = text_for("camera")
			return
		"rango":
			if Game.money < 28:
				_body.text = "Saldo insuficiente. O pedido custa R$ 28."
				return
			Game.add_money(-28)
			notify("Rango", "Pedido saiu da cozinha.")
			_body.text = "Pedido confirmado.\n\nSaldo   ·   R$ %d" % Game.money
		"ajustes":
			silent = not silent
			_update_status()
			_open("ajustes")
			return
	_action.visible = false
	_back_button.grab_focus()


func _fill_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	_choices.visible = false
	if open_app != "agenda" or game == null or game.missions == null or game.missions.stage != "escolha":
		return
	for op in game.missions.current().get("opcoes", []):
		var b := _button(String(op["texto"]))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var oid := String(op["id"])
		b.pressed.connect(func() -> void:
			game.missions.choose(oid)
			_refresh_home())
		_choices.add_child(b)
		_choices.visible = true


func _refresh_home() -> void:
	open_app = ""
	_grid.visible = true
	_notes.visible = false
	_body.visible = false
	_action.visible = false
	_choices.visible = false
	_title.text = "Aurora OS"
	_back_button.text = "Fechar"
	_update_status()
	_last_app.grab_focus()


func _update_status() -> void:
	_status.text = "%s     ·     %s     ·     Bateria %.0f%%" % [Clock.hhmm(), "Silencioso" if silent else "Som ligado", battery * 100.0]


func current_mission() -> Dictionary:
	if game and game.missions:
		return game.missions.current()
	return {}

## Desenhos vetoriais originais na escala lógica da interface.
class AppIcon extends Control:
	var app := ""
	var tint: Color

	func _draw() -> void:
		draw_set_transform(Vector2(size.x * 0.5, (size.y - 26.0) * 0.5), 0.0)
		tint = Color("7edace")
		match app:
			"mensagens", "contatos", "telefone", "match":
				tint = Color("ff9579")
			"mapa", "corrida", "musica", "achar", "ajustes":
				tint = Color("91bbff")
			"noticias", "rango", "agenda", "bico", "ingressos":
				tint = Color("ffc67d")
		match app:
			"telefone":
				draw_arc(Vector2(12, -12), 24, PI * 0.5, PI, 18, tint, 6.0, true)
				_path([-12,-11,-7,-7,-9,-3])
				_path([12,12,8,7,3,10])
			"mensagens":
				_path([-15,-10,15,-10,15,8,-2,8,-10,14,-10,8,-15,8,-15,-10])
				for x in [-7,0,7]: draw_circle(Vector2(x,-1),1.6,tint)
			"contatos", "role":
				draw_arc(Vector2(0,-7),6,0,TAU,20,tint,3,true)
				draw_arc(Vector2(0,13),11,PI,TAU,20,tint,3,true)
				if app=="role": _path([10,-4,14,-4,14,-8,14,0])
			"mapa":
				_path([-15,-9,-5,-14,5,-9,15,-14,15,9,5,14,-5,9,-15,14,-15,-9])
				_path([-5,-14,-5,9])
				_path([5,-9,5,14])
			"banco":
				_path([-16,-5,0,-14,16,-5,-16,-5])
				for x in [-10,0,10]: _path([x,-1,x,9])
				_path([-15,13,15,13])
			"camera":
				_path([-15,-8,-7,-8,-5,-12,5,-12,7,-8,15,-8,15,11,-15,11,-15,-8])
				draw_arc(Vector2(0,1),6,0,TAU,20,tint,3,true)
			"corrida":
				_path([-15,10,-15,0,-10,-10,10,-10,15,0,15,10,-15,10,-15,0,15,0])
				for x in [-9,9]: draw_circle(Vector2(x,5),2,tint)
			"rango":
				_path([-12,-14,-12,-4,-4,-4,-4,-14])
				_path([-8,-14,-8,14])
				_path([10,14,10,-14,5,-6,5,1,10,1])
			"match", "saude":
				_path([0,13,-13,0,-13,-8,-8,-12,-3,-11,0,-7,3,-11,8,-12,13,-8,13,0,0,13])
				if app == "saude": _path([-5,0,5,0,0,0,0,-5,0,5])
			"musica":
				_path([-7,7,-7,-10,11,-14,11,4])
				draw_circle(Vector2(-11,8),5,tint)
				draw_circle(Vector2(7,5),5,tint)
			"achar", "ajustes":
				draw_arc(Vector2.ZERO,10,0,TAU,32,tint,3,true)
				draw_circle(Vector2.ZERO,3.5,tint)
				var steps := 8 if app=="ajustes" else 4
				for i in steps:
					var d := Vector2.from_angle(i * TAU / steps)
					draw_line(d*10,d*16,tint,3,true)
			"ingressos":
				_path([-15,-9,15,-9,15,-4,11,0,15,4,15,9,-15,9,-15,4,-11,0,-15,-4,-15,-9])
				_path([5,-9,5,9])
			"placar":
				_path([-11,11,-11,1,-6,1,-6,11])
				_path([-3,11,-3,-13,3,-13,3,11])
				_path([6,11,6,-6,11,-6,11,11])
				_path([-16,13,16,13])
			_:
				_path([-13,-10,13,-10,13,12,-13,12,-13,-10])
				if app=="bico":
					_path([-6,-10,-6,-14,6,-14,6,-10])
					_path([-13,0,13,0])
				elif app=="agenda":
					for x in [-7,7]: _path([x,-15,x,-6])
					_path([-12,-3,12,-3])
				else:
					_path([-8,-4,7,-4])
					_path([-8,2,6,2])
					if app == "noticias": _path([-8,7,0,7])
					if app == "classificados": _path([10,-13,10,15])

	func _path(coords: Array) -> void:
		var p := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			p.append(Vector2(coords[i], coords[i+1]))
		draw_polyline(p, tint, 2.7, true)
