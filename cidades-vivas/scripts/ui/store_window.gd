extends CanvasLayer
## Mesa da concessionária: a mesma vitrine do celular em tela grande, só com o que a loja vende.
## Aberta num carro do pátio, começa na ficha dele e oferece o test-drive.

const UI := preload("res://scripts/ui/aurora.gd")

var game: Node
var shops: Dealerships
var view: CarStore
var car: Vehicle            ## carro exposto que abriu a ficha (ou null)
var _screen: Control
var _was_paused := false


func setup(g: Node, d: Dealerships) -> void:
	game = g
	shops = d
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process_input(false)


func open(store: String, on: Vehicle = null) -> void:
	if visible:
		return
	car = on
	_was_paused = get_tree().paused
	get_tree().paused = true
	_screen = Control.new()
	_screen.theme = UI.theme()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	var dim := ColorRect.new()
	dim.color = Color(UI.INK, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(dim)
	var card := PanelContainer.new()
	card.name = "Balcao"
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_left = 150
	card.offset_right = -150
	card.offset_top = 60
	card.offset_bottom = -60
	card.add_theme_stylebox_override("panel", UI.panel(20, UI.INK, UI.EDGE, 30, 24))
	_screen.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var s := CarCatalog.store(store)
	var title := UI.label(String(s["nome"]), UI.HEAD, 46)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(UI.label(String(s["linha"]), UI.MED, 24, UI.TEAL))
	col.add_child(UI.rule())
	view = CarStore.new()
	view.trial = _trial
	view.setup(game, store, true)
	col.add_child(view)
	col.add_child(UI.button("Voltar", _back))
	show()
	set_process_input(true)
	view.begin()
	if car:
		view.open(car.kind)
		view.color = car.color


func close() -> void:
	if not visible:
		return
	hide()
	set_process_input(false)
	view = null
	car = null
	_screen.queue_free()
	get_tree().paused = _was_paused


func _back() -> void:
	if not view.back():
		close()


func _input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") or (InputMap.has_action("pausar") and ev.is_action_pressed("pausar")):
		_back()
		get_viewport().set_input_as_handled()


## Botão de test-drive na ficha: só para o modelo que está exposto nesta loja.
func _trial(model: String) -> Callable:
	var v := car if is_instance_valid(car) and car.kind == model else null
	if v == null:
		var s: Dealership = shops.shops.get(view.store)
		if s:
			for x: Variant in s.shown.values():
				if is_instance_valid(x) and (x as Vehicle).kind == model and (x as Vehicle).mode == Vehicle.PARKED and (x as Vehicle).has_meta("loja"):
					v = x
	if v == null:
		return Callable()
	return func() -> void:
		var said := shops.start_trial(v)
		if shops.trial.is_empty():
			view._say(said)
		else:
			close()
			game.hud.toast(said, "info")
