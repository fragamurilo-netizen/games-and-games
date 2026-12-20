class_name HomeScreen
extends CanvasLayer
## A casa tem uma câmera própria. Focar um cômodo só muda o enquadramento.
## Tempo, dinheiro e o deslocamento do jogador dependem das ações de HomeSim.
signal done

const UI := preload("res://scripts/ui/office_theme.gd")
const HomeView := preload("res://scripts/home/home_view.gd")
const TABS := ["Hoje","Família","Cômodos","Compras","Celular"]
const ROOMS := ["S","Z","Q","F","B","A","J","G"]
const THINGS := {"ingredientes":"Ingredientes","comida":"Refeições","racao":"Ração","louca":"Louça","grama":"Grama","roupa_suja":"Roupa suja","sujeira_quintal":"Sujeira no quintal"}

var play := preload("res://scripts/ui/home_play.gd").new()
var home: HomeSim
var cut: SceneCut
var view: HomeView
var _bg: ColorRect
var _body: VBoxContainer
var _scroll: ScrollContainer
var _bar: HBoxContainer
var _clock: Label
var _funds: Label
var _feedback: Label
var _caption: Label
var _meters: HBoxContainer
var _quick: Button
var _msg := ""
var _room := ""
var _tab := "Hoje"
var _date := -1
var _confirm := false
var _office: Viewport
var _previous_disable := false


func _switch_world() -> void:
	if visible and is_inside_tree():
		if _office == null:
			_office = get_viewport()
			_previous_disable = _office.disable_3d
			_office.disable_3d = true
	else:
		_restore_office()


func _restore_office() -> void:
	if is_instance_valid(_office):
		_office.disable_3d = _previous_disable
	_office = null


func _exit_tree() -> void:
	_restore_office()


func _ready() -> void:
	layer = 25
	visibility_changed.connect(_switch_world)
	_switch_world()
	_bg = ColorRect.new()
	_bg.theme = UI.create()
	_bg.color = UI.INK
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	_bg.add_child(root)
	var ribbon := _panel(root,UI.PAPER,32,15)
	var head := _row(ribbon)
	_label(head,"FORA DO PONTO",38,UI.INK,UI.TITLE)
	_clock = _label(head,"",25,UI.INK,UI.NUMBERS)
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_funds = _label(head,"",23,UI.INK,UI.FACE)
	_quick = _button(head,"Dormir",_next)
	UI.primary(_quick)
	_quick.custom_minimum_size.x = 220
	var main := _row(root,0)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(left)
	var deck := _row(left)
	var home_button := _button(deck,"Casa inteira",_open_room.bind(""))
	home_button.icon = UI.icon(UI.Icon.PLAN)
	home_button.add_theme_constant_override("icon_max_width",28)
	_caption = _label(deck,"",22,UI.MINT,UI.FACE)
	_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view = HomeView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(view)
	view.room_selected.connect(_open_room)
	var text := _panel(left,Color("183c40"),24,16)
	text.custom_minimum_size.y = 82
	_feedback = _label(text,"",22,UI.PAPER,UI.FACE,true)
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var side := _panel(main,UI.WELL,26,24)
	side.custom_minimum_size.x = 622
	var notebook := _column(side,20)
	_bar = _row(notebook,7)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	notebook.add_child(_scroll)
	_body = _column(_scroll,14)
	var hud := _panel(root,Color("0d2226"),32,18)
	_meters = _row(hud,28)


func bind(h: HomeSim, scene_cut: SceneCut) -> void:
	home = h
	cut = scene_cut
	add_child(play)
	play.setup(self)
	home.changed.connect(refresh)
	home.said.connect(func(id: String, text: String) -> void: _msg = "%s    “%s”" % [home.member(id).get("nome",id),text])


func _panel(parent: Control, bg: Color, x: float, y: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(bg,0,Color.TRANSPARENT,x,y))
	parent.add_child(p)
	return p


func _row(parent: Control, gap := 18) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r


func _column(parent: Control, gap := 8) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation",gap)
	parent.add_child(c)
	return c


func _label(parent: Control, text: String, px := 20, tint := UI.TEXT, face: Font = UI.FACE, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font",face)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, action: Callable, why := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = why
	b.disabled = why != ""
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	b.custom_minimum_size.y = 44
	b.add_theme_font_size_override("font_size",19)
	parent.add_child(b)
	return b


func _divider() -> void:
	var line := ColorRect.new()
	line.color = UI.LINE
	line.custom_minimum_size.y = 2
	_body.add_child(line)


func _option(parent: Control, option: Dictionary, action: Callable, reason := "") -> void:
	var text := str(option.nome).replace(" (corte de cena)","").replace(" (corte de câmera)","")
	var info := "%d min" % int(option.get("min",5))
	if int(option.get("custo",0)) > 0:
		info = "R$ %d    %s" % [int(option.custo),info]
	var pair := _row(parent,6)
	var b := _button(pair,text,action,reason)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = text if reason == "" else reason
	_label(pair,info,16,UI.SOFT if reason == "" else UI.RED,UI.NUMBERS)


func _page(tab: String) -> void:
	_tab = tab
	_scroll.scroll_vertical = 0
	_confirm = false
	refresh()


func _open_room(id: String) -> void:
	_room = id
	view.focus(id)
	_page("Cômodos" if id != "" else "Hoje")


func refresh() -> void:
	if home == null or _body == null:
		return
	if view.home == null:
		view.setup(home)
	if _date != home.day:
		_date = home.day
		_room = ""
		_tab = "Hoje"
		view.focus("",true)
		_scroll.scroll_vertical = 0
		_confirm = false
		_msg = str(home.log.back().texto) if home.morning and not home.log.is_empty() else ""
		view.update_scene(true)
	else:
		view.update_scene()
	_clock.text = "   DIA %02d   %s" % [home.day,home.clock_text()]
	_funds.text = "Saldo da casa    R$ %d" % home.balance
	_quick.text = "Ir para o trabalho" if home.morning else ("Confirmar descanso" if _confirm else "Dormir")
	_caption.text = "Clique em um cômodo para ver de perto" if _room == "" else home.layout.room_name(_room)
	_feedback.text = _msg if _msg != "" else ("Café da manhã e saída pela garagem." if home.morning else "Você chegou. Antes de dormir, veja o que a família tem para contar.")
	StructurePanel._clear(_bar)
	StructurePanel._clear(_body)
	StructurePanel._clear(_meters)
	for tab: String in TABS:
		var b := _button(_bar,tab,_page.bind(tab))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if tab == _tab:
			UI.primary(b)
	for key: String in ["energia","fome","sede","higiene","bexiga","humor","estresse"]:
		var v := Campanha.need(key)
		var warning := v > 0.72 if key in ["fome","sede","bexiga","estresse"] else v < 0.3
		var slot := _column(_meters,4)
		var pair := _row(slot,8)
		_label(pair,key.capitalize(),19,UI.SOFT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(pair,"%d%%" % roundi(v*100),17,UI.RED if warning else UI.TEXT,UI.NUMBERS)
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.value = 100*v
		meter.custom_minimum_size.y = 7
		meter.add_theme_stylebox_override("fill",UI.box(UI.VERMILION if warning else UI.MINT,0,Color.TRANSPARENT,0,0))
		slot.add_child(meter)
	match _tab:
		"Hoje": _today()
		"Família": _people()
		"Cômodos": _rooms()
		"Compras": _budget()
		"Celular": _phone()


func _today() -> void:
	if home.morning:
		_label(_body,"Antes de sair",39,UI.PAPER,UI.TITLE)
		_label(_body,"O trajeto até o escritório leva 35 minutos.",20,UI.SOFT,UI.FACE,true)
		for key: String in ["agua","lanche","banho","escovar","usar"]:
			_shortcut(key)
	else:
		_label(_body,"À mesa de casa",39,UI.PAPER,UI.TITLE)
		for pledge: Dictionary in home.promises:
			_label(_body,"COMBINADO PARA HOJE",16,UI.GOLD,UI.NUMBERS)
			if pledge.activity == "passear":
				_button(_body,pledge.label,_talk.bind("cachorro","passear"))
			else:
				_shortcut(pledge.activity)
		for story: Dictionary in home.stories:
			var m := home.member(story.pessoa)
			var sheet := _column(_panel(_body,UI.PAPER,20,16),8)
			_label(sheet,m.nome.to_upper(),16,Color("96422f"),UI.NUMBERS)
			_label(sheet,story.titulo,30,UI.INK,UI.TITLE,true)
			_label(sheet,story.texto,20,UI.INK,UI.FACE,true)
			if story.has("reply"):
				_label(sheet,"“%s”" % story.reply,20,Color("734435"),UI.FACE,true)
				continue
			for i in story.opcoes.size():
				var choice: Dictionary = story.opcoes[i]
				_option(_body,choice,_decide.bind(story.id,i),"Fora de casa" if m.sala == "fora" else home.unavailable(choice))
	_divider()
	_label(_body,"Quem está em casa",28,UI.GOLD,UI.TITLE)
	for m: Dictionary in home.family:
		if m.sala != "fora":
			_button(_body,"%s    /    %s" % [m.nome,home.layout.room_name(m.sala)],_open_room.bind(m.sala))


func _shortcut(id: String) -> void:
	for obj: Dictionary in home.objects.objects.values():
		for verb: Dictionary in home.objects.verbs(obj.id):
			if verb.id == id:
				_option(_body,verb,_use.bind(obj.id,id),home.unavailable(verb) if verb.ok else verb.why)
				return


func _people() -> void:
	for m: Dictionary in home.family:
		var pair := _row(_body)
		_label(pair,m.nome + ("  ·  %d anos" % m.idade if m.especie == "gente" else ""),31,UI.PAPER,UI.TITLE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var absent: bool = m.sala == "fora"
		_button(pair,"Fora" if absent else home.layout.room_name(m.sala),_open_room.bind(m.sala),"Fora de casa" if absent else "")
		var status := "Afeto %d   /   %d dias juntos" % [int(m.afeto),int(m.dias_juntos)]
		if m.id == "cachorro":
			status += "   /   Fome %d%%" % roundi(100*m.fome)
		if m.id == "filho":
			status += "   /   Faculdade %d" % int(m.escola)
		_label(_body,status,18,UI.MINT)
		if m.memoria != "":
			_label(_body,m.memoria,19,UI.SOFT,UI.FACE,true)
		for topic: Dictionary in m.conversas:
			var reason := "Fora de casa" if absent else ("Precisa de mais afeto" if m.afeto < topic.get("precisa_afeto",0) else "")
			_option(_body,topic,_talk.bind(m.id,topic.id),reason)
		_divider()


func _rooms() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	_body.add_child(grid)
	for id: String in ROOMS:
		var b := _button(grid,home.layout.room_name(id),_open_room.bind(id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if id == _room:
			UI.primary(b)
	if _room != "":
		_label(_body,home.layout.room_name(_room),34,UI.PAPER,UI.TITLE)
		for obj: Dictionary in home.objects.in_room(_room):
			for verb: Dictionary in home.objects.verbs(obj.id):
				if verb.id in ["dormir","trabalho"]:
					_button(_body,verb.nome,_next,home.unavailable(verb))
				else:
					_option(_body,verb,_use.bind(obj.id,verb.id),home.unavailable(verb) if verb.ok else verb.why)
		for m: Dictionary in home.family:
			if m.sala == _room:
				_button(_body,"Conversar com " + m.nome,_page.bind("Família"))
	_divider()
	_supplies()


func _supplies() -> void:
	var list := GridContainer.new()
	list.columns = 2
	_body.add_child(list)
	for key: String in THINGS:
		var l := _label(list,"%s   %d" % [THINGS[key],int(home.house.get(key,0))],18,UI.SOFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _budget() -> void:
	_label(_body,"Despesas da casa",35,UI.PAPER,UI.TITLE)
	_supplies()
	for item: Dictionary in home.life.compras:
		_option(_body,item,_buy.bind(item.id),home.unavailable(item))
	_divider()
	_label(_body,"Extrato da família",27,UI.GOLD,UI.TITLE)
	for line: Dictionary in home.ledger:
		var pair := _row(_body)
		_label(pair,"D%02d" % line.day,16,UI.SOFT,UI.NUMBERS)
		_label(pair,line.title,19).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(pair,"%+d" % line.amount,18,UI.RED if line.amount < 0 else UI.MINT,UI.NUMBERS)


func _phone() -> void:
	_label(_body,"Recados do trabalho",35,UI.PAPER,UI.TITLE)
	if home.messages.is_empty():
		_label(_body,"Nenhuma mensagem no fim do expediente.",19,UI.SOFT)
	for msg: Dictionary in home.messages:
		_label(_body,msg.from,20,UI.MINT)
		_label(_body,msg.text,20,UI.TEXT,UI.FACE,true)
	_divider()
	_label(_body,"Diário da casa",30,UI.GOLD,UI.TITLE)
	for i in range(home.log.size()-1, -1,-1):
		var line: Dictionary = home.log[i]
		_label(_body,"D%02d   %s" % [line.get("dia",home.day),line.texto],19,UI.SOFT,UI.FACE,true)


func _next() -> void:
	if not home.morning and not _confirm:
		_confirm = true
		_msg = "Dormir agora? Faltam %d combinados. O que ficar pendente afeta o vínculo da família." % home.promises.size()
		refresh()
		return
	var obj := home.objects.find_kind("carro" if home.morning else "cama_casal")
	_use(obj.id,"trabalho" if home.morning else "dormir")


func _talk(id: String, topic: String) -> void:
	_confirm = false
	var m := home.member(id)
	_msg = "%s passou um tempo com você." % m.nome
	var result := home.talk(id,topic)
	if not result.ok:
		_feedback.text = result.why
	else:
		_room = home.player_room
		view.focus(_room)
		_caption.text = home.layout.room_name(_room)


func _use(id: String, action: String) -> void:
	if cut != null and cut.busy:
		return
	_confirm = false
	_msg = ""
	var result := home.use(id,action)
	if not result.ok:
		_feedback.text = result.why
		if play.visible:
			play.tell(result.why)
		return
	if result.vai_para == "escritorio":
		if play.visible and is_instance_valid(view.car):
			view.begin_drive()
		else:
			done.emit()
		return
	if play.visible:
		play.performed(result,action)
		if action == "banho":
			return
	if not result.fim_do_dia:
		_feedback.text = "%s    /    %d min" % [result.name, result.minutes]
		if not result.cut:
			_room = home.player_room
			view.focus(_room)
			_caption.text = home.layout.room_name(_room)
	if cut != null and (result.cut or result.fim_do_dia):
		cut.play("Boa noite." if result.fim_do_dia else "Mais tarde...", result.censor)


func _decide(id: String, i: int) -> void:
	_confirm = false
	if not home.decide(id,i):
		_feedback.text = "Essa opção ficou indisponível."


func _buy(id: String) -> void:
	_confirm = false
	_msg = "Compra registrada no extrato da família."
	if not home.buy(id):
		_feedback.text = "Confira o saldo da casa."
