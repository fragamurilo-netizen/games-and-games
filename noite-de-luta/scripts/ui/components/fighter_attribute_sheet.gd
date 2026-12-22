extends VBoxContainer
## Folha da ficha. Apenas números esportivos; o mesmo CareerEdit do editor geral
## confere o alvo, os limites e o contexto no momento da revisão e da gravação.
const Art := preload("res://scripts/ui/components/attribute_art.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")

var _source: BaseScreen
var _world: GameWorld
var _actor: Fighter
var _slot: int
var _edit: Dictionary
var _raw := {}
var _step := 1
var _overall: Label
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
var _errors := {}
var _rows: VBoxContainer
var _status: Label
var _review_button: Button
var _review_layer: Control
var _receipt := ""


static func available(w: GameWorld, f: Fighter) -> bool:
	return w != null and w == GameManager.world and not GameManager.turning \
		and f != null and w.fighter(f.id) == f


func setup(source: BaseScreen, w: GameWorld, f: Fighter) -> bool:
	if source != UIManager.current() or not available(w, f):
		return false
	_source = source
	_world = w
	_actor = f
	_slot = GameManager.slot
	_edit = Edit.begin(w, "fighter", f.id)
	if _edit.is_empty():
		return false
	name = "FighterAttributesSheet"
	add_theme_constant_override(&"separation", 12)
	add_child(_heading(w, f))
	var groups: Array = []
	for i in Fighter.GROUPS.size():
		groups.append([str(i), Fighter.GROUPS[i][0]])
	add_child(UIKit.scroll_tabs(groups, "0", func(key: String): _render(int(key))))
	_rows = UIKit.vbox(8)
	add_child(_rows)
	_status = UIKit.label("", "Muted", true)
	_status.name = "AttributesStatus"
	add_child(_status)
	_review_button = UIKit.button(I18n.t("Revisar atributos"), "PrimaryButton", _review)
	add_child(_review_button)
	add_child(UIKit.button(I18n.t("Cancelar edição"), "GhostButton", UIManager.close_modal))
	_render(0)
	return true


func _heading(w: GameWorld, f: Fighter) -> HBoxContainer:
	var line := UIKit.hbox(10)
	var bg := Art.portrait_frame(UIColors.light)
	if bg != null:
		var mount := Control.new()
		# 63 × 112 mantém o 9:16 inteiro; nenhuma informação repousa sobre a arte.
		mount.custom_minimum_size = Vector2(63, 112)
		mount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mount.clip_contents = true
		mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mount.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var bust := FightKit.cutout(w, f, 61, false, 0.92)
		bust.belt = false
		bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mount.add_child(bust)
		bust.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		bust.offset_left = -30.5
		bust.offset_right = 30.5
		bust.offset_top = -77.0
		bust.offset_bottom = -2.0
		line.add_child(mount)
	var words := UIKit.vbox(4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UIKit.eyebrow(I18n.t("Editar atributos")))
	words.add_child(UIKit.label(f.display_name(), "H2", true))
	words.add_child(UIKit.label(I18n.t("Só vale nesta carreira. Resultados anteriores não mudam."), "Muted", true))
	line.add_child(words)
	return line


func _current() -> bool:
	return is_inside_tree() and is_instance_valid(_source) and _source == UIManager.current() \
		and int(_source.params.get("id", -1)) == _actor.id and _slot == GameManager.slot \
		and available(_world, _actor)


func _shift(key: String, amount: int, group: int) -> void:
	if not _errors.is_empty():
		_reply(I18n.t("Corrija os números destacados."))
		return
	Edit.shift_rating(_edit.draft, key, amount)
	for attr: String in Fighter.ATTRS:
		if key == "overall" or key == attr:
			_raw[attr] = Edit.display(attr, _edit.draft[attr])
	_render(group)


func _buttons(row: HBoxContainer, key: String, group: int) -> void:
	var title := Edit.label(key)
	row.add_child(UIKit.icon_button("minus", func(): _shift(key, -_step, group), I18n.t("Diminuir") + " · " + title))
	row.add_child(UIKit.icon_button("plus", func(): _shift(key, _step, group), I18n.t("Aumentar") + " · " + title))


func _render(group: int) -> void:
	UIKit.clear(_rows)
	_overall = UIKit.label("", "Section")
	_rows.add_child(_overall)
	_rows.add_child(Desk.rating_steps(I18n.t("Geral"), func(amount: int): _shift("overall", amount, group)))
	var potential := Edit.label("potential")
	_rows.add_child(UIKit.label("%s   %d → %d" % [potential, roundi(_actor.potential), roundi(_edit.draft.potential)], "Section"))
	_rows.add_child(Desk.rating_steps(potential, func(amount: int): _shift("potential", amount, group)))
	_rows.add_child(UIKit.segment([["1","± 1"],["5","± 5"],["10","± 10"]], str(_step), func(k: String): _step = int(k)))
	for key: String in Fighter.GROUPS[group][1]:
		if not _edit.original.has(key):
			continue
		var row := UIKit.hbox(8)
		var glyph := Art.icon(key, 32)
		if glyph != null:
			row.add_child(glyph)
		var column := UIKit.vbox(2)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(UIKit.label(Edit.label(key), "Body", true))
		var original := Edit.display(key, _edit.original[key])
		var detail := UIKit.label("", "Small", true)
		column.add_child(detail)
		row.add_child(column)
		var input := LineEdit.new()
		input.name = "Attr_" + key
		input.accessibility_name = Edit.label(key)
		input.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		input.select_all_on_focus = true
		input.max_length = 16
		input.custom_minimum_size = Vector2(88, UITokens.H_BUTTON)
		input.text = String(_raw.get(key, original))
		row.add_child(input)
		var band: Array = Edit.NUMBERS.get(key, [1, 100])
		var update := func():
			var invalid := _errors.has(key)
			detail.text = I18n.t("Use %s a %s") % [band[0], band[1]] if invalid else I18n.t("Atual: %s") % original
			detail.add_theme_color_override(&"font_color", UIColors.RED if invalid else UIColors.MUTED)
			input.accessibility_description = detail.text
		update.call()
		input.text_changed.connect(func(value: String):
			_capture(key, value)
			update.call())
		_buttons(row,key,group)
		_rows.add_child(row)
		_rows.add_child(UIKit.separator())
	_summary()


func _capture(key: String, value: String) -> void:
	if key not in Fighter.ATTRS or not _edit.original.has(key):
		return
	_raw[key] = value
	var checked: Variant = Edit._parse(key, value, null)
	if checked == null:
		_errors[key] = true
	else:
		_errors.erase(key)
		_edit.draft[key] = checked
	_summary()


func _summary() -> void:
	_overall.text = I18n.t("Geral") + "   %d → %d" % [_actor.level(),Edit.draft_level(_edit.draft)]
	var count := int(_edit.original.potential != _edit.draft.potential)
	for key: String in Fighter.ATTRS:
		if _edit.original.get(key) != _edit.draft.get(key):
			count += 1
	_review_button.disabled = count == 0 or not _errors.is_empty()
	_status.text = I18n.t("Corrija os números destacados.") if not _errors.is_empty() \
		else (I18n.t("%d alterações no rascunho") % count if count else I18n.t("Nenhum atributo alterado."))


func _fingerprint() -> String:
	return JSON.stringify([_edit.links, _edit.original, _edit.draft]).sha256_text()


func _check() -> Dictionary:
	if not _current():
		return {"error": I18n.t("A carreira mudou. Abra a ficha novamente."), "changes": {}}
	if not _errors.is_empty():
		return {"error": I18n.t("Corrija os números destacados."), "changes": {}}
	var result := Edit.preview(_world, _edit)
	for key: String in result.changes:
		if key != "potential" and key not in Fighter.ATTRS:
			return {"error": I18n.t("Campo indisponível para esta ficha."), "changes": {}}
	return result


func _reply(error: String) -> void:
	_status.text = error
	UIManager.toast(error)


func _review() -> void:
	if is_instance_valid(_review_layer):
		return
	var result := _check()
	if not result.error.is_empty():
		_reply(result.error)
		return
	if result.changes.is_empty():
		return
	var body := UIKit.vbox(9)
	body.name = "FighterAttributesReview"
	body.add_child(UIKit.label(I18n.t("Revisar atributos"), "H2", true))
	body.add_child(UIKit.label(_actor.display_name(), "Section", true))
	body.add_child(UIKit.label(I18n.t("Voltar mantém o rascunho."), "Muted", true))
	for key: String in result.changes:
		var card := UIKit.card()
		card.add_child(UIKit.label(Edit.label(key), "H3", true))
		card.add_child(UIKit.label(I18n.t("Antes: %s") % Edit.display(key, _edit.original[key]), "Small", true))
		card.add_child(UIKit.label(I18n.t("Depois: %s") % Edit.display(key, result.changes[key]), "Small", true))
		body.add_child(UIKit.card_panel(card))
	body.add_child(UIKit.button(I18n.t("Salvar atributos"), "PrimaryButton", _commit))
	body.add_child(UIKit.button(I18n.t("Continuar editando"), "GhostButton", UIManager.close_modal))
	_receipt = _fingerprint()
	_review_layer = UIManager.show_modal(body, true)


func _commit() -> void:
	if not is_instance_valid(_review_layer) or _receipt.is_empty():
		return
	var same := _receipt == _fingerprint()
	_receipt = ""
	UIManager.close_modal()
	if not same:
		_reply(I18n.t("A ficha mudou. Revise novamente."))
		return
	var check := _check()
	if not check.error.is_empty():
		_reply(check.error)
		return
	if check.changes.is_empty():
		return
	var result := Edit.apply(_world, _edit)
	if not result.error.is_empty():
		_reply(result.error)
		return
	GameManager.save_now()
	UIManager.close_modal()
	_source.refresh()
	UIManager.toast(I18n.t("Atributos salvos nesta carreira."))
