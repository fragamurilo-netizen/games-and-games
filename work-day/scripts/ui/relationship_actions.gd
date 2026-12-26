extends RefCounted
## Ações da ficha. Enviar uma escolha inicia uma aproximação, sem abrir uma janela modal.
const UI := preload("res://scripts/ui/office_theme.gd")


static func build(hud: Hud, root: VBoxContainer, e: Employee) -> void:
	var bonds := hud.sim.bonds
	var b := bonds.state(e)
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UI.box(Color("173941"), 6, Color("2c5456"), 10, 9))
	root.add_child(summary)
	var box := VBoxContainer.new()
	summary.add_child(box)
	box.add_child(hud._label("VÍNCULOS   ·   " + str(bonds.data.status[b.stage]), 16, UI.MINT))
	var detail: String = b.last
	if b.offer != "":
		detail = bonds.data.outcomes["invite_" + str(b.offer)][2]
	elif e.mente.has("peer_note"):
		detail = e.mente.peer_note
	if detail != "":
		box.add_child(hud._label(detail, 15, UI.PAPER))
	var group: String = hud.get_meta(&"bond_tab", "")
	var row := HBoxContainer.new()
	box.add_child(row)
	var labels := {"friend": "Amizade", "romance": "Interesse", "repair": "Limites"}
	for section: String in labels:
		var show_section := false
		for key: String in bonds.data.actions:
			if bonds.data.actions[key][0] == section and bonds.visible(e, key):
				show_section = true
				break
		if not show_section:
			continue
		var btn := Button.new()
		btn.name = "BondTab_" + section
		btn.text = labels[section]
		btn.tooltip_text = bonds.data.groups[section]
		btn.add_theme_font_size_override("font_size", 16)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_color_override("font_color", UI.GOLD if group == section else UI.PAPER)
		btn.add_theme_stylebox_override("normal", UI.box(UI.WELL if group == section else Color("245052"), 4, Color.TRANSPARENT, 6, 6))
		btn.pressed.connect(func() -> void:
			hud.set_meta(&"bond_tab", "" if group == section else section)
			hud._fill_panel(true))
		row.add_child(btn)
	for key: String in bonds.data.actions:
		var item: Array = bonds.data.actions[key]
		var response := key in ["accept_offer", "decline_offer", "protect", "deescalate"]
		if (item[0] != group and not response) or not bonds.visible(e, key):
			continue
		var why := bonds.reason(e, key)
		var btn := Button.new()
		btn.name = "Bond_" + key
		btn.text = item[1]
		btn.tooltip_text = str(item[2]) + ("" if why == "" else "\n" + why)
		btn.disabled = why != ""
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_color_override("font_color", Color("ffb3a6") if key == "insist" else UI.PAPER)
		btn.add_theme_stylebox_override("normal", UI.box(Color("653a3c") if key == "insist" else Color("23484e"), 4, Color.TRANSPARENT, 9, 6))
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void:
			if key == "insist" and not btn.has_meta(&"warning"):
				btn.set_meta(&"warning", true)
				btn.text = "Confirmar insistência · gera queixa"
				return
			hud.action_request.emit(e.id, key))
		box.add_child(btn)
