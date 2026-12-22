extends VBoxContainer
## Aplicativo "Telas da equipe" no computador da chefia: a parede de monitores ao vivo, o recado que
## salta na tela de quem foi pego e a política de rede da firma. Regras em sim.pcs.
const UI := preload("res://scripts/ui/office_theme.gd")
const Document := preload("res://scripts/computer/live_document.gd")
const SCALE := 0.342
const EMPTY := {"mode": 0}

var _pc: ComputerSystem
var _overlay: DeskOverlay
var _cells: Array[Dictionary] = []
var _next := 0.0


func build(overlay: DeskOverlay, pc: ComputerSystem) -> void:
	_overlay = overlay
	_pc = pc
	name = "TelasDaEquipe"
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	var spy := _pc.sim.pcs
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	add_child(modes)
	for m: Array in [["Sem monitorar", false, false, "Ninguém é vigiado"], ["Monitorar e avisar", true, true, "Enrolam menos. Gostam menos de você"], ["Monitorar em segredo", true, false, "Ninguém sabe. Até alguém descobrir"]]:
		var b := overlay._button(modes, m[0], func() -> void:
			spy.monitor(m[1], m[2])
			overlay._refresh.call_deferred())
		b.toggle_mode = true
		b.set_pressed_no_signal(spy.watching == m[1] and spy.told == m[2])
		b.tooltip_text = m[3]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	if spy.watching:
		_wall()
	else:
		add_child(DeskOverlay._label("Com o monitoramento ligado, as telas de todo mundo aparecem aqui, ao vivo. Sem ele, só passando atrás da cadeira.", 20, UI.SOFT))
	add_child(DeskOverlay._plain("Rede da firma", 27, UI.GOLD, UI.TITLE))
	add_child(DeskOverlay._label("Bloquear faz render e irrita. Quem é de TI sempre dá um jeito.", 18, UI.SOFT))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	add_child(flow)
	for cat: String in spy.data.categorias:
		var b := overlay._button(flow, "", func() -> void:
			spy.block(cat, not cat in spy.blocked)
			overlay._refresh.call_deferred())
		b.text = ("Bloqueado:  " if cat in spy.blocked else "Liberado:  ") + str(spy.data.categorias[cat][0])
		b.toggle_mode = true
		b.set_pressed_no_signal(cat in spy.blocked)
	if not spy.catches.is_empty():
		add_child(DeskOverlay._plain("Últimos flagras", 27, UI.GOLD, UI.TITLE))
		for c: Dictionary in spy.catches.slice(0, 6):
			var who: Employee = _pc.sim.by_id.get(c.quem)
			if who != null:
				add_child(DeskOverlay._label("Dia %d, %s   ·   %s   ·   %s%s" % [c.dia, c.hora, who.apelido, spy.app(c.app).nome, "   ·   com foto" if c.prova else ""], 18, UI.TEXT))


func _wall() -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for e: Employee in _pc.sim.active_staff():
		if e.mesa == "":
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		grid.add_child(box)
		var frame := Button.new()
		frame.custom_minimum_size = Vector2(Document.SIZE) * SCALE
		frame.clip_contents = true
		frame.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		frame.tooltip_text = "Mandar um recado para a tela de " + e.apelido
		frame.pressed.connect(_poke.bind(e.id))
		box.add_child(frame)
		var doc := Document.new()
		doc.size = Document.SIZE
		doc.scale = Vector2.ONE * SCALE
		doc.clip_contents = true
		doc.mouse_filter = MOUSE_FILTER_IGNORE
		frame.add_child(doc)
		var line := HBoxContainer.new()
		box.add_child(line)
		var who := DeskOverlay._plain(e.apelido, 19, UI.TEXT, UI.TITLE)
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(who)
		var note := DeskOverlay._plain("", 16, UI.SOFT)
		line.add_child(note)
		_cells.append({"e": e, "doc": doc, "note": note, "frame": frame})
	_paint()


func _process(delta: float) -> void:
	_next -= delta
	if _next <= 0.0 and not _cells.is_empty():
		_paint()


func _paint() -> void:
	_next = 0.15
	var spy := _pc.sim.pcs
	for c: Dictionary in _cells:
		var e: Employee = c.e
		var row := _pc.work.screen_frame(e) if e.present() else EMPTY
		c.doc.refresh(row, _pc.work.portal, _pc.sim.clock_text())
		var s := spy.on(e)
		var away := not spy.at_desk(e)
		c.note.text = "fora da mesa" if away else (spy.app(s.app).nome if not s.is_empty() else ("vírus" if spy.ills.has(e.id) else "trabalhando"))
		c.note.add_theme_color_override("font_color", UI.SOFT if away else (UI.VERMILION if not s.is_empty() or spy.ills.has(e.id) else UI.MINT))
		c.doc.modulate.a = 0.35 if away else 1.0


func _poke(id: String) -> void:
	_overlay._set_feedback(_pc.sim.pcs.popup(id))
	_paint()
