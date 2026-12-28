class_name Phone
extends Control
## Celular Aurora OS (cap. 31): os 22 aplicativos, com o que a cidade realmente tem
## agora (dinheiro, hora, missão, contatos da história, GPS, notícias do procurado).

const UI := preload("res://scripts/ui/aurora.gd")
const DAILY_APPS := ["bico", "rango", "saude", "academia"]
const LIFE_PAGES := {
	"role": ["outings", "Rolê", ""], "familia": ["family", "Família", "match"],
	"faculdade": ["college", "Faculdade", "bico"], "carreira": ["careers", "Carreiras", "bico"],
	"cuidados": ["grooming", "Cuidados pessoais", "saude"]
}
const EMERGENCY := {190: "Polícia", 192: "SAMU", 193: "Bombeiros"}
const APPS := [
	["telefone", "Telefone"], ["mensagens", "Mensagens"], ["contatos", "Contatos"],
	["mapa", "Mapa"], ["role", "Rolê"], ["banco", "Banco Sol"], ["camera", "Câmera"],
	["corrida", "Corrida"], ["rango", "Rango"], ["bico", "Bico"], ["classificados", "Classificados"],
	["carros", "Carros"],
	["match", "Match"], ["noticias", "Notícias"], ["musica", "Música"], ["agenda", "Agenda"],
	["saude", "Saúde"], ["ingressos", "Ingressos"], ["placar", "Placar"], ["achar", "Achar"],
	["notas", "Notas"], ["ajustes", "Ajustes"],
]

var game: Node
var store := CarStore.new()      ## app Carros: catálogo com fotos e compra
var _services := preload("res://scripts/ui/household_apps.gd").new()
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
var _symbol: AppIcon
var _emblem: Control
var _feedback: Label
var _summary: ServiceSummary
var _unread: Label
var _new_count := 0
const FONT := UI.BODY
const HEAD := UI.HEAD
const ACTIONS := {"mapa": "Marcar no GPS", "camera": "Tirar foto", "rango": "Confirmar pedido   ·   R$ 28", "ajustes": "Silenciar notificações"}


func setup(g: Node) -> void:
	game = g
	_services.game = g
	theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(UI.INK, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hide_phone())
	add_child(dim)
	var card := PanelContainer.new()
	card.name = "Aurora"
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.offset_left = 76
	card.offset_top = -487
	card.offset_right = 664
	card.offset_bottom = 487
	var skin := UI.panel(38, UI.INK, Color("557183"), 23, 24)
	skin.set_border_width_all(4)
	skin.shadow_size = 26
	card.add_theme_stylebox_override("panel", skin)
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	_status = UI.label("", FONT, 20, UI.DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 62
	col.add_child(row)
	_emblem = UI.Emblem.new()
	_emblem.custom_minimum_size.x = 50
	row.add_child(_emblem)
	_symbol = AppIcon.new()
	_symbol.header = true
	_symbol.custom_minimum_size.x = 50
	row.add_child(_symbol)
	_title = UI.label("Aurora OS", HEAD, 42)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title)
	var date := UI.label("", UI.MED, 21, UI.TEAL)
	date.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(date)
	visibility_changed.connect(func() -> void:
		if visible:
			date.text = Clock.date_label())
	col.add_child(UI.rule())
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 9)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_grid)
	for pair in APPS:
		var b := UI.button("")
		b.add_theme_stylebox_override("normal", UI.tile(Color("132538"), Color("20394d")))
		b.custom_minimum_size = Vector2(154, 76)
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
		var caption := UI.label(pair[1], FONT, 20, UI.TXT)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_top = -33
		caption.offset_bottom = -8
		b.add_child(caption)
		if pair[0] == "mensagens":
			_unread = UI.label("", UI.HEAD, 19, UI.INK)
			_unread.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_unread.offset_left = -41
			_unread.offset_right = -9
			_unread.offset_top = 7
			_unread.offset_bottom = 34
			_unread.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_unread.add_theme_stylebox_override("normal", UI.tile(UI.ACCENT, UI.ACCENT, 0, 0))
			b.add_child(_unread)
			_unread.hide()
		if _last_app == null:
			_last_app = b
	_summary = ServiceSummary.new()
	_summary.visible = false
	col.add_child(_summary)
	_body = RichTextLabel.new()
	_body.custom_minimum_size = Vector2(420, 200)
	_body.scroll_active = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_font_override("normal_font", FONT)
	_body.add_theme_font_size_override("normal_font_size", 23)
	_body.add_theme_constant_override("line_separation", 8)
	var paper := UI.panel(16, Color("132538"), UI.EDGE, 24, 18)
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
	store.setup(g)
	store.hide()
	col.add_child(store)
	_feedback = UI.label("", FONT, 22, UI.TEAL)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.hide()
	col.add_child(_feedback)
	_action = UI.button("", _perform_action, true)
	_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_action)
	_choices = VBoxContainer.new()
	col.add_child(_choices)
	_back_button = UI.button("Fechar", _back)
	col.add_child(_back_button)
	visible = false


func _daily(app: String) -> bool:
	return app in DAILY_APPS and game != null and "daily" in game and game.daily != null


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
	if open_app == "carros" and store.back():
		return
	if LIFE_PAGES.has(open_app) and LIFE_PAGES[open_app][2] != "":
		_open(LIFE_PAGES[open_app][2])
	elif open_app == "academia":
		_open("saude")
	elif open_app == "":
		hide_phone()
	else:
		_refresh_home()


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	Pad.note(ev)
	if _body.visible and (ev.is_action_pressed("ui_page_up", true) or ev.is_action_pressed("ui_page_down", true) or (ev is InputEventJoypadButton and ev.pressed and ev.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER])):
		var up: bool = ev.is_action_pressed("ui_page_up", true) or ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_LEFT_SHOULDER
		_body.get_v_scroll_bar().value += _body.size.y * (-0.75 if up else 0.75)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_cancel") or (InputMap.has_action("pausar") and ev.is_action_pressed("pausar")):
		_back()
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("celular") and ev.is_action_pressed("celular"):
		if ev is InputEventKey and _notes.has_focus():
			return # O J faz parte da anotação.
		hide_phone()
		get_viewport().set_input_as_handled()


func notify(title: String, text: String) -> void:
	messages.append("%s — %s" % [title, text])
	_new_count = mini(_new_count + 1, 40)
	if _unread:
		_unread.text = str(_new_count)
		_unread.show()
	if messages.size() > 40:
		messages.pop_front()
	if game and game.hud and not silent:
		game.hud.toast(title, "info")


func snapshot() -> Dictionary:
	return {"bateria": battery, "silencio": silent, "notas": notes, "fotos": photos.duplicate(), "mensagens": messages.duplicate(), "nao_lidas": _new_count}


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
	_new_count = clampi(int(data.get("nao_lidas", 0)), 0, messages.size())
	if _unread:
		_unread.text = str(_new_count)
		_unread.visible = _new_count > 0


func _page(app: String) -> Node:
	if not game or not LIFE_PAGES.has(app):
		return null
	return game.get(LIFE_PAGES[app][0])


func text_for(app: String) -> String:
	var page := _page(app)
	if page:
		return page.text_for()
	if _services.supports(app):
		if app == "noticias" and Weather.current:
			var feed: String = _services.text_for(app, open_app == app)
			if game.get("careers") and not game.careers.news.is_empty():
				feed = "\n\n".join(game.careers.news) + "\n\n" + feed
			return Weather.current.bulletin() + "\n\n" + feed
		return _services.text_for(app, open_app == app)
	if _daily(app):
		return game.daily.text_for(app)
	var row := current_mission()
	match app:
		"telefone":
			if game and game.get("crime"):
				var calls: String = game.crime.phone_status()
				return ("Chamados na região\n\n" + calls) if not calls.is_empty() else "Emergências\n\nEscolha a equipe para enviar ao seu endereço. Depois da ligação, feche o celular para acompanhar a chegada."
			return "190 Polícia\n192 SAMU\n193 Bombeiros\n\nRô Bastos\nKaique Farol\nDelegado Aurélio Farias"
		"mensagens":
			var lines := ""
			for i in range(messages.size() - 1, -1, -1):
				lines += messages[i] + "\n\n"
			return lines + "Rô — Cheguei. O 1104 está no seu nome."
		"contatos":
			return "Rô Bastos · prima\nKaique Farol · morro\nAurélio Farias · delegado\nMarina Kato · jornalista\nAugusto Quintela · senador"
		"mapa":
			if row.is_empty():
				return "Nenhum destino de missão."
			return "Missão: %s\n%s\nMarque o local para ver a rota no minimapa." % [row.get("nome", ""), row.get("onde", row.get("cidade", ""))]
		"role":
			return "Ninguém postou ainda hoje. Sua fama segue as estrelas: %d." % Game.wanted
		"banco":
			return "Saldo disponível   ·   R$ %s\n\nConta pessoal\n\nTransferências via Pix são debitadas no momento da confirmação." % UI.amount(Game.money)
		"camera":
			return "Galeria   ·   %d registro(s)" % photos.size()
		"corrida":
			return "Corrida pede um carro de verdade da cidade. O táxi da rua (T) continua valendo."
		"rango":
			return "Pé na Areia · pastel e caldo\nBar do Cais · prato feito\nO entregador é um morador. O pedido desconta R$ 28."
		"bico":
			return "Vagas abertas nas lojas e nos prédios de serviço da cidade. Falar com o gerente no balcão."
		"carros":
			return "%d veículos com foto, ficha técnica e entrega em casa." % CarCatalog.ids().size()
		"classificados":
			return "Carro usado, kitnet, móvel de quem está de mudança. O anúncio usa o preço do mundo, não uma tabela falsa."
		"match":
			if game and game.get("consequences"):
				return game.consequences.relationship_text()
			return "Só adultos. Perfil some se a pessoa já tem par ou é menor de 18."
		"noticias":
			return "Costa Verde, %s.\n%s" % [Clock.long_label() if Clock.has_method("long_label") else Clock.hour_f(), "A polícia procura alguém." if Game.wanted > 0 else "O dia segue sem manchete grande."]
		"musica":
			return "Rádios: Maré FM, Serra Azul, Rio Jaraqui, Eixo, Paulânia.\nToca no fone ou no carro."
		"agenda":
			if game and game.missions and game.missions.stage == "aviso":
				var call: Dictionary = DB.story.encerramento.cobranca
				return "%s\n\n%s" % [call.nome, call.aviso]
			if game and game.missions and not game.missions.history.is_empty():
				return "%s   ·   Desfechos\n\n%s" % [DB.story.titulo, game.missions.history_text()]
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
	if open_app != app and _page(app) and _page(app).has_method("begin"):
		_page(app).begin()
	if open_app != app and _services.supports(app):
		_services.begin(app)
	open_app = app
	_feedback.hide()
	_emblem.hide()
	_symbol.app = app
	_symbol.show()
	_symbol.queue_redraw()
	if app == "mensagens":
		_new_count = 0
		_unread.hide()
	for i in APPS.size():
		if APPS[i][0] == app:
			_title.text = APPS[i][1]
			_last_app = _grid.get_child(i)
			break
	if app == "academia":
		_title.text = "Academia"
	elif LIFE_PAGES.has(app):
		_title.text = LIFE_PAGES[app][1]
		if LIFE_PAGES[app][2] != "":
			_symbol.app = LIFE_PAGES[app][2]
	_grid.visible = false
	_body.visible = not app in ["notas", "carros"]
	store.visible = app == "carros"
	_notes.visible = app == "notas"
	if _notes.visible:
		_notes.text = notes
	var content := text_for(app)
	_summary.visible = app == "banco" or (_daily(app) and app != "academia")
	if _summary.visible:
		_summary.app = app
		_summary.stats.clear()
		if app == "banco":
			content = content.split("\n\n", true, 1)[-1]
		elif app == "saude" and "body" in game.daily:
			var d: Dictionary = game.daily.body
			_summary.stats = [game.player.health / 100.0, d.energia, d.saciedade, d.hidratacao]
			content = content.split("\n\n", true, 1)[-1]
		_summary.custom_minimum_size.y = 199 if not _summary.stats.is_empty() else 130
		_summary.queue_redraw()
	_body.bbcode_enabled = app in DAILY_APPS or app in ["mensagens", "telefone", "match"] or LIFE_PAGES.has(app) or _services.supports(app)
	if _body.bbcode_enabled:
		var paragraphs := content.replace("[", "[lb]").split("\n\n")
		if paragraphs.size() > 1:
			paragraphs[0] = "[color=#6de4ce][font_size=25]" + paragraphs[0] + "[/font_size][/color]"
		content = "\n\n".join(paragraphs)
	_body.text = content
	_body.scroll_to_line(0)
	_back_button.text = "Voltar"
	_action.visible = ACTIONS.has(app) and (app != "mapa" or not current_mission().is_empty())
	_action.text = ACTIONS.get(app, "")
	if _daily(app):
		_action.text = game.daily.action_for(app)
		_action.visible = not _action.text.is_empty()
	if app == "ajustes" and silent:
		_action.text = "Ativar notificações"
	if app == "match" and game and game.get("consequences") and game.consequences.invite >= 0:
		_action.text = "Marcar encontro no GPS"
		_action.show()
	_fill_choices()
	if store.visible:
		store.begin()
	elif _notes.visible:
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
	if _daily(open_app):
		var response: String = game.daily.perform(open_app)
		_open(open_app)
		_feedback.text = response
		_feedback.visible = not response.is_empty()
		return
	match open_app:
		"match":
			if game and game.get("consequences"):
				_feedback.text = game.consequences.locate_partner()
				_feedback.show()
			return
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


func _open_closet() -> void:
	hide_phone()
	game.open_closet()


func _life_action(key: String) -> void:
	var page := _page(open_app)
	if not page:
		return
	var message: String = page.perform(key)
	if visible and not open_app.is_empty():
		_open(open_app)
		_feedback.text = message
		_feedback.visible = not message.is_empty()


func _dial(number: int) -> void:
	var message: String = game.crime.dial(number)
	_open("telefone")
	_feedback.text = message
	_feedback.show()
	_back_button.grab_focus()


func _fill_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	_choices.visible = false
	var page := _page(open_app)
	if page:
		for option: Array in page.options():
			var button := UI.button(String(option[1]), _life_action.bind(String(option[0])))
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_choices.add_child(button)
		_choices.visible = _choices.get_child_count() > 0
		return
	if open_app == "telefone" and game and game.get("crime"):
		for number in EMERGENCY:
			_choices.add_child(UI.button("%d   ·   %s" % [number, EMERGENCY[number]], _dial.bind(number)))
		_choices.show()
		return
	for key in LIFE_PAGES:
		if LIFE_PAGES[key][2] == open_app and _page(key):
			_choices.add_child(UI.button(LIFE_PAGES[key][1], _open.bind(key)))
			_choices.show()
	if open_app == "saude" and _daily(open_app):
		var gym := UI.button("Academia e treinos", _open.bind("academia"))
		_choices.add_child(gym)
		_choices.move_child(gym, 0)
		if game.get("closet"):
			var clothes := UI.button("Trocar de roupa", _open_closet)
			_choices.add_child(clothes)
			_choices.move_child(clothes, 1)
		_choices.show()
		return
	if _services.supports(open_app):
		for option: Array in _services.options():
			var item := UI.button(String(option[1]), _service_action.bind(String(option[0])), option[0] == "confirmar")
			item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_choices.add_child(item)
			_choices.show()
		return
	if open_app != "agenda" or game == null or game.missions == null or game.missions.stage != "escolha":
		return
	for op in game.missions.current().get("opcoes", []):
		var b := UI.button(String(op["texto"]))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var oid := String(op["id"])
		b.disabled = not DialogueGraph.available(op, game.missions.choices)
		if b.disabled:
			b.text += " · " + String(op.get("motivo", ""))
		b.pressed.connect(func() -> void:
			game.missions.choose(oid)
			_refresh_home())
		_choices.add_child(b)
		_choices.visible = true


func _service_action(op: String) -> void:
	if op == "programa":
		_open("ingressos")
		return
	var message: String = _services.choose(op)
	_open(open_app)
	_feedback.text = message
	_feedback.visible = not message.is_empty()
	if op in ["anterior", "proximo"]:
		for b: Button in _choices.get_children():
			if b.text == ("Anterior" if op == "anterior" else "Próximo"):
				b.grab_focus()
				break


func _refresh_home() -> void:
	open_app = ""
	_emblem.show()
	_summary.hide()
	_symbol.hide()
	_feedback.hide()
	_grid.visible = true
	store.hide()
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

## Indicadores visuais dos serviços. As ofertas e as cobranças continuam no
## simulador. Ler as barras não consulta uma nova oferta de entrega.
class ServiceSummary extends Control:
	var app := ""
	var stats: Array = []

	func _draw() -> void:
		draw_style_box(UI.tile(Color("153342"), Color("286075")), Rect2(Vector2.ZERO, size))
		if stats.is_empty():
			var title := "SALDO DISPONÍVEL" if app == "banco" else "CARTEIRA"
			draw_string(UI.MED, Vector2(24, 36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.TEAL)
			draw_string(UI.HEAD, Vector2(24, 98), "R$ " + UI.amount(Game.money), HORIZONTAL_ALIGNMENT_LEFT, size.x - 130, 54, UI.TXT)
			var x := size.x - 111.0
			for i in 8:
				var a := Vector2(x + i * 10, 106)
				var height := 25 + i * 8
				draw_line(a, a - Vector2(0, height), Color(UI.TEAL, 0.16 + i * 0.06), 6.0)
			return
		var names := ["Vida", "Energia", "Saciedade", "Hidratação"]
		var colors := [UI.ACCENT, UI.GOLD, UI.TEAL, Color("82cbff")]
		for i in 4:
			var y := float(41 + 41 * i)
			var v := clampf(float(stats[i]), 0.0, 1.0)
			var col: Color = colors[i] if v > 0.2 else Color("ff807f")
			draw_string(UI.BODY, Vector2(20, y), names[i], HORIZONTAL_ALIGNMENT_LEFT, 140, 21, UI.TXT)
			var rail := Rect2(152, y - 14, size.x - 245, 10)
			draw_rect(rail, UI.INK)
			rail.size.x *= v
			draw_rect(rail, col)
			draw_string(UI.HEAD, Vector2(size.x - 83, y), "%d%%" % roundi(v * 100), HORIZONTAL_ALIGNMENT_RIGHT, 60, 24, col)


## Desenhos vetoriais originais na escala lógica da interface.
class AppIcon extends Control:
	var app := ""
	var tint: Color
	var header := false

	func _draw() -> void:
		var scale_factor := 1.18 if header else 1.0
		draw_set_transform(Vector2(size.x * 0.5, (size.y - (0.0 if header else 26.0)) * 0.5), 0.0, Vector2.ONE * scale_factor)
		tint = UI.TEAL
		match app:
			"mensagens", "contatos", "telefone", "match":
				tint = Color("ff9579")
			"mapa", "corrida", "musica", "achar", "ajustes":
				tint = Color("91bbff")
			"noticias", "rango", "agenda", "bico", "ingressos", "carros":
				tint = Color("ffc67d")
		draw_circle(Vector2.ZERO, 23, Color(tint, 0.13), true, -1, true)
		match app:
			"academia":
				_path([-16,0,16,0])
				for x in [-13,-9,9,13]:
					var h := 10 if absi(x) == 9 else 6
					draw_line(Vector2(x,-h), Vector2(x,h), tint, 3, true)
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
			"carros":
				_path([-17,7,-17,0,-11,-2,-6,-9,6,-9,11,-2,17,0,17,7,-17,7])
				_path([-9,-2,9,-2])
				for x in [-10,10]:
					draw_circle(Vector2(x,8),4.6,tint)
					draw_circle(Vector2(x,8),1.8,UI.INK)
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
