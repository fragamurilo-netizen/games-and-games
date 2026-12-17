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
var _grid: GridContainer
var _choices: VBoxContainer
var _first: Button


func setup(g: Node) -> void:
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.07, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.offset_left = 48
	card.offset_top = -380
	card.offset_right = 520
	card.offset_bottom = 380
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var title := Label.new()
	title.text = "Aurora OS"
	title.add_theme_font_size_override("font_size", 22)
	col.add_child(title)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_grid)
	var first: Button = null
	for pair in APPS:
		var b := Button.new()
		b.text = pair[1]
		b.custom_minimum_size = Vector2(136, 42)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_open.bind(String(pair[0])))
		_grid.add_child(b)
		if first == null:
			first = b
	_body = RichTextLabel.new()
	_body.custom_minimum_size = Vector2(420, 220)
	_body.bbcode_enabled = false
	_body.scroll_active = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)
	_choices = VBoxContainer.new()
	col.add_child(_choices)
	var back := Button.new()
	back.text = "Fechar"
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(hide_phone)
	col.add_child(back)
	_first = first
	visible = false


func toggle() -> void:
	if visible:
		hide_phone()
	else:
		show_phone()


func show_phone() -> void:
	visible = true
	_refresh_home()
	if _first:
		_first.grab_focus()


func hide_phone() -> void:
	visible = false
	open_app = ""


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
			return "Missão: %s\n%s\nToque de novo para marcar o GPS." % [row.get("nome", ""), row.get("onde", row.get("cidade", ""))]
		"role":
			return "Ninguém postou ainda hoje. Sua fama segue as estrelas: %d." % Game.wanted
		"banco":
			return "Banco Sol\nSaldo: R$ %d\nEstrelas na rua: %d\nPIX para um contato sai do saldo na hora." % [Game.money, Game.wanted]
		"camera":
			return "Galeria: %d foto(s).\nUma foto nova entra quando você abre a câmera." % photos.size()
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
	if app == "mapa" and game and game.missions and game.hud:
		game.hud.set_waypoint(game.missions.marker())
	elif app == "camera":
		photos.append("foto_%d" % photos.size())
	elif app == "rango" and Game.money >= 28:
		Game.add_money(-28)
		notify("Rango", "Pedido saiu da cozinha.")
	elif app == "ajustes":
		silent = not silent
	_body.text = text_for(app)
	_fill_choices()


func _fill_choices() -> void:
	if _choices == null:
		return
	for child in _choices.get_children():
		child.queue_free()
	if game == null or game.missions == null or game.missions.stage != "escolha":
		return
	for op in game.missions.current().get("opcoes", []):
		var b := Button.new()
		b.text = String(op["texto"])
		b.focus_mode = Control.FOCUS_ALL
		var oid := String(op["id"])
		b.pressed.connect(func() -> void: game.missions.choose(oid))
		_choices.add_child(b)


func _refresh_home() -> void:
	battery = maxf(battery - 0.01, 0.05)
	_body.text = "Hora %02d:%02d    bateria %.0f%%" % [Clock.hour(), int(Clock.minute_of_day()) % 60, battery * 100.0]


func current_mission() -> Dictionary:
	if game and game.missions:
		return game.missions.current()
	return {}
