class_name CarStore
extends VBoxContainer
## Vitrine de veículos com foto: lista por segmento, página do modelo (três fotos, cores, ficha
## técnica) e compra à vista ou financiada. É a mesma tela no celular e na mesa da concessionária;
## `store` limita ao que aquela loja vende e `wide` põe foto e ficha lado a lado.

const UI := preload("res://scripts/ui/aurora.gd")
const BATCH := 8            ## cartões montados por quadro

var game: Node
var store := ""
var wide := false
var model := ""             ## modelo aberto ("" = lista)
var segment := ""
var color := Color.WHITE
var pickup := false         ## retirar na loja em vez de receber em casa
var trial := Callable()     ## (modelo) -> Callable do test-drive, só no balcão da loja
var asking := ""            ## "avista" ou "financiar" esperando confirmação

var _chips: HBoxContainer
var _chip_box: ScrollContainer
var _list: ScrollContainer
var _grid: GridContainer
var _page: ScrollContainer
var _feedback: Label
var _photo: TextureRect
var _fill := 0
var _last := ""


func setup(g: Node, limit := "", big := false) -> void:
	game = g
	store = limit
	wide = big
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_chip_box = ScrollContainer.new()
	_chip_box.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chip_box.follow_focus = true
	_chip_box.custom_minimum_size.y = 58
	add_child(_chip_box)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 8)
	_chip_box.add_child(_chips)
	_list = ScrollContainer.new()
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.follow_focus = true
	add_child(_list)
	_grid = GridContainer.new()
	_grid.columns = 4 if wide else 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_list.add_child(_grid)
	_page = ScrollContainer.new()
	_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.follow_focus = true
	add_child(_page)
	_feedback = UI.label("", UI.BODY, 21, UI.TEAL)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.hide()
	add_child(_feedback)


## O que esta vitrine vende, do mais barato ao mais caro.
func stock(seg := "") -> Array:
	return CarCatalog.ids().filter(func(id: String) -> bool:
		return (store == "" or CarCatalog.store_of(id) == store) and (seg == "" or CarCatalog.segment(id) == seg))


func begin() -> void:
	model = ""
	segment = ""
	asking = ""
	pickup = store != ""
	_feedback.hide()
	_show_list()


## Volta um passo. Falso quando já está na lista (quem chamou fecha a tela).
func back() -> bool:
	if asking != "":
		asking = ""
		_show_page()
		return true
	if model != "":
		_last = model
		model = ""
		_feedback.hide()
		_show_list()
		return true
	return false


func _say(text: String) -> void:
	_feedback.text = text
	_feedback.visible = not text.is_empty()


# ------------------------------------------------------------------ lista

func _show_list() -> void:
	_page.hide()
	_chip_box.show()
	_list.show()
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	var names: Dictionary = CarCatalog.cfg()["segmentos"]
	var first: Button = null
	for seg: String in [""] + names.keys():
		if seg != "" and stock(seg).is_empty():
			continue
		var b := UI.button("Todos" if seg == "" else String(names[seg]), _pick_segment.bind(seg), seg == segment)
		b.custom_minimum_size.y = 46
		_chips.add_child(b)
		if seg == segment:
			first = b
	_fill_grid(first)


func _pick_segment(seg: String) -> void:
	segment = seg
	_last = ""
	_show_list()


func _fill_grid(chip: Button) -> void:
	_fill += 1
	var turn := _fill
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	if chip and is_inside_tree():
		chip.grab_focus()
		# a fileira ainda não tem medida neste quadro
		get_tree().process_frame.connect(func() -> void:
			if is_instance_valid(chip) and chip.is_inside_tree():
				_chip_box.ensure_control_visible(chip), CONNECT_ONE_SHOT)
	var ids := stock(segment)
	for i in ids.size():
		var card := _card(ids[i])
		_grid.add_child(card)
		if ids[i] == _last and is_inside_tree():
			card.grab_focus()
		if i % BATCH == BATCH - 1 and is_inside_tree():
			await get_tree().process_frame
			if turn != _fill:
				return


func _card(id: String) -> Button:
	var b := UI.button("", open.bind(id))
	b.add_theme_stylebox_override("normal", UI.tile(Color("132538"), Color("20394d"), 0, 0))
	b.custom_minimum_size = Vector2(0, 242 if not wide else 270)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	b.accessibility_name = "%s, R$ %s" % [CarCatalog.full_name(id), UI.amount(CarCatalog.price(id))]
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var ph := TextureRect.new()
	ph.texture = CarCatalog.photo(id)
	ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(ph)
	var nm := UI.label(CarCatalog.full_name(id), UI.MED, 23)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(nm)
	var year := "usado, %d" % CarCatalog.year(id) if CarCatalog.is_used(id) else "0 km"
	col.add_child(UI.label(year, UI.BODY, 18, UI.DIM))
	col.add_child(UI.label("R$ " + UI.amount(CarCatalog.price(id)), UI.HEAD, 26, UI.TEAL))
	return b


# ------------------------------------------------------------------ página do modelo

func open(id: String) -> void:
	model = id
	color = CarCatalog.colors(id)[0]
	asking = ""
	_say("")
	_show_page()


func _show_page() -> void:
	_list.hide()
	_chip_box.hide()
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	_page.show()
	var root: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 28 if wide else 10)
	_page.add_child(root)
	var left := _column(root)
	var right := _column(root) if wide else left
	_photos(left)
	_facts(right)
	_offer(right)


func _column(root: Control) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 10)
	root.add_child(c)
	return c


func _photos(col: VBoxContainer) -> void:
	_photo = TextureRect.new()
	_photo.texture = CarCatalog.photo(model)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.custom_minimum_size.y = 470 if wide else 300
	col.add_child(_photo)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var labels := {"frente": "Frente", "tras": "Traseira", "interior": "Painel"}
	for view: String in CarCatalog.VIEWS:
		var b := UI.button("", func() -> void: _photo.texture = CarCatalog.photo(model, view))
		b.accessibility_name = labels[view]
		b.custom_minimum_size.y = 130 if wide else 92
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", UI.tile(Color("132538"), Color("20394d"), 0, 0))
		b.clip_contents = true
		var t := TextureRect.new()
		t.texture = CarCatalog.photo(model, view)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		b.add_child(t)
		row.add_child(b)


func _facts(col: VBoxContainer) -> void:
	var title := UI.label(CarCatalog.full_name(model), UI.HEAD, 38)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	var s := CarCatalog.store(CarCatalog.store_of(model))
	var age := "Usado, ano %d" % CarCatalog.year(model) if CarCatalog.is_used(model) else "Zero quilômetro, ano %d" % CarCatalog.year(model)
	col.add_child(_text("%s  ·  %s" % [age, s["nome"]], 20, UI.DIM))
	col.add_child(UI.label("R$ " + UI.amount(CarCatalog.price(model)), UI.HEAD, 44, UI.TEAL))
	col.add_child(_text(String(CarCatalog.entry(model).get("texto", "")), 21, UI.TXT))
	# cores
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	for c: Color in CarCatalog.colors(model):
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(46, 46)
		b.accessibility_name = "Cor " + c.to_html(false)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := UI.tile(c, UI.EDGE if state in ["normal", "hover"] else UI.TXT, 0, 0)
			box.set_corner_radius_all(23)
			box.set_border_width_all(2 if state in ["normal", "hover"] else 5)
			b.add_theme_stylebox_override(state, box)
		b.add_theme_stylebox_override("focus", UI.focus_ring())
		b.button_pressed = c == color
		b.pressed.connect(func() -> void: color = c)
		row.add_child(b)
	col.add_child(_text("Cor", 19, UI.DIM))
	col.add_child(row)
	col.add_child(UI.rule())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	for line: Array in CarCatalog.specs(model):
		grid.add_child(UI.label(line[0], UI.BODY, 20, UI.DIM))
		grid.add_child(UI.label(line[1], UI.MED, 22))
	col.add_child(grid)
	col.add_child(UI.rule())


func _text(text: String, size_: int, tint: Color) -> Label:
	var l := UI.label(text, UI.BODY, size_, tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _orders() -> CarOrders:
	return game.household.market.orders if game and game.get("household") else null


func _offer(col: VBoxContainer) -> void:
	var price := CarCatalog.price(model)
	var q := CarOrders.quote(price)
	var focus: Button = null
	if asking != "":
		var what := "Pagar R$ %s à vista?" % UI.amount(price) if asking == "avista" else "Pagar R$ %s de entrada e %d parcelas de R$ %s na fatura do banco?" % [UI.amount(q["entrada"]), q["parcelas"], UI.amount(q["parcela"])]
		col.add_child(_text(what + (" Retirada no pátio da loja." if pickup else " Entrega na porta de casa."), 22, UI.TXT))
		focus = UI.button("Confirmar compra", _confirm, true)
		col.add_child(focus)
		col.add_child(UI.button("Cancelar", func() -> void: back()))
	else:
		col.add_child(_text("Saldo em conta: R$ %s" % UI.amount(Game.money), 20, UI.DIM))
		focus = UI.button("Comprar à vista  ·  R$ " + UI.amount(price), _ask.bind("avista"), true)
		col.add_child(focus)
		var fin := UI.button("Financiar  ·  R$ %s + %d × R$ %s" % [UI.amount(q["entrada"]), q["parcelas"], UI.amount(q["parcela"])], _ask.bind("financiar"))
		col.add_child(fin)
		if trial.is_valid():
			var drive: Callable = trial.call(model)
			if drive.is_valid():
				col.add_child(UI.button("Fazer test-drive", drive))
		var lot := _lot()
		if store == "":
			var way := UI.button("Receber: " + ("retirar na loja" if pickup else "entrega em casa"), func() -> void:
				pickup = not pickup
				_show_page())
			way.disabled = lot.is_empty()
			col.add_child(way)
			if not lot.is_empty():
				col.add_child(UI.button("Ver na loja (marcar no GPS)", _gps.bind(lot)))
	if is_inside_tree():
		focus.grab_focus.call_deferred()
		if asking == "":
			_top.call_deferred()


func _top() -> void:
	_page.scroll_vertical = 0


func _lot() -> Dictionary:
	if game == null or not game.get("costa") or game.costa == null:
		return {}
	return DealershipPlan.of(game.costa.data).lot(CarCatalog.store_of(model))


func _gps(lot: Dictionary) -> void:
	game.hud.set_waypoint_named(Vector3(lot["x"], lot["y"], lot["z"]), lot["nome"])
	_say("%s marcada no GPS." % lot["nome"])


func _ask(how: String) -> void:
	var orders := _orders()
	var no := orders.refusal(model, how == "financiar") if orders else "Compra indisponível."
	if no != "":
		_say(no)
		return
	asking = how
	_say("")
	_show_page()


func _confirm() -> void:
	var how := asking
	asking = ""
	var where := CarCatalog.store_of(model) if pickup else "casa"
	var result := _orders().order(model, color, how == "financiar", where)
	_show_page()
	_say(result)
