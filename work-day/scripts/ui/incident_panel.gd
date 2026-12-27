extends RefCounted
## O primeiro clique apenas abre o confronto. O segundo mostra o risco.
## A confirmação revalida o alvo e a navegação no momento de agir.
const UI := preload("res://scripts/ui/office_theme.gd")


static func entry(hud: Hud, parent: Control, e: Employee) -> void:
	var b := hud._button(parent, "Confronto…", func() -> void: show_choices(hud, e))
	b.name = "Confronto"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", UI.RED)
	b.add_theme_stylebox_override("normal", UI.box(Color("482b30"), 2, Color("914c41"), 12, 7))
	b.tooltip_text = "Ações físicas, reações e risco de intervenção policial"
	b.disabled = e.mente.has("casualty") or hud.sim.response.blocked()


static func show_choices(hud: Hud, e: Employee, chosen := "") -> void:
	var sim := hud.sim
	if sim.day_over or not sim.pending_event.is_empty() or sim.boss.get("offsite", false):
		return
	hud._choices.clear()
	hud._clear(hud._modal_box)
	hud._modal.add_theme_stylebox_override("panel", UI.housing(30, 28))
	hud._modal.set_meta("confrontation", true)
	var body := hud._modal_box
	var head := HBoxContainer.new()
	body.add_child(head)
	var stamp := hud._label("CONFRONTO     /     DIA %02d   %s" % [sim.day, sim.clock_text()], 19, UI.RED, false)
	stamp.add_theme_font_override("font", UI.NUMBERS)
	stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(stamp)
	var leave := hud._button(head, "Cancelar    Esc", cancel.bind(hud))
	leave.name = "Cancelar"
	var name := hud._label(e.nome, 40, UI.PAPER)
	name.add_theme_font_override("font", UI.TITLE)
	body.add_child(name)
	body.add_child(HSeparator.new())
	for item: Dictionary in sim.confrontation.actions:
		if not chosen.is_empty() and chosen != item.id:
			continue
		var plan := sim.confrontation.preview(item.id, e.id)
		var next := Button.new()
		body.add_child(next)
		next.name = ("Escolher_" if chosen.is_empty() else "Confirmar_") + item.id
		next.text = item.name if chosen.is_empty() else "Confirmar   /   " + str(item.name)
		next.disabled = not plan.reason.is_empty()
		next.alignment = HORIZONTAL_ALIGNMENT_LEFT
		next.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		next.add_theme_font_override("font", UI.TITLE)
		next.add_theme_font_size_override("font_size", 27)
		next.add_theme_stylebox_override("normal", UI.box(UI.LINE if chosen.is_empty() else Color("a53324"), 1, UI.RED, 14, 10))
		next.add_theme_stylebox_override("hover", UI.box(Color("913d32"), 1, UI.RED, 14, 10))
		next.add_theme_color_override("font_hover_color", UI.PAPER)
		next.pressed.connect(func() -> void:
			if chosen.is_empty():
				show_choices(hud, e, item.id)
			else:
				cancel(hud)
				hud.action_request.emit(e.id, "confrontation/" + str(item.id)))
		body.add_child(hud._label(item.description if not next.disabled else plan.reason, 20, UI.SOFT))
		if not chosen.is_empty():
			body.add_child(hud._label(item.risk, 24, UI.RED))
			body.add_child(hud._label("O expediente volta a correr em 1×. Esc cancela antes do impacto.", 19, UI.SOFT))
			hud._button(body, "Escolher outra ação", show_choices.bind(hud, e))
	if chosen.is_empty():
		body.add_child(hud._label("Colegas podem intervir, deixar a empresa ou chamar a polícia.", 20, UI.GOLD))
	hud._open_modal()
	leave.grab_focus()


static func cancel(hud: Hud) -> void:
	hud._modal.remove_meta("confrontation")
	hud._modal.hide()
