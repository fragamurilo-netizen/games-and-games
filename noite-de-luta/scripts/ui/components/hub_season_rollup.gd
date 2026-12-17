extends VBoxContainer
## Local disclosure for the two career hubs. Closing clears unconfirmed choices;
## opening mounts only the real season desk, not the hub or the fixed week actions.
signal expanded_changed(expanded: bool)

const DESK := preload("res://scripts/ui/season_desk.gd")
const STUDIO_PATH := "res://scripts/ui/studio/studio_ui.gd"

var _world: GameWorld
var _toggle: Button
var _panel: VBoxContainer
var _desk: VBoxContainer
var _reload: Callable
var _goal: String
var _event_id: int


func setup(w: GameWorld, expanded: bool, goal: String, event_id: int, reload: Callable) -> void:
	_world = w
	_reload = reload
	_goal = goal
	_event_id = event_id
	name = "HubSeasonRollup"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", UITokens.S1)
	var studio := load(STUDIO_PATH) as GDScript
	# A career may span several promotions. The desk is not the next event's brand.
	var scope: Dictionary = studio.scope()
	var summary: VBoxContainer = studio.card(self, scope)
	studio.apply_scope(summary, scope)
	var year_label := I18n.t("Temporada %d") % w.year()
	var goals := Season.items(w)
	var done := 0
	var progresses: Array = []
	for g: Dictionary in goals:
		var p := Season.progress(w, g)
		progresses.append(p)
		if bool(p.ok):
			done += 1
	var count := I18n.t("%d/%d metas") % [done, goals.size()] if not goals.is_empty() else Season.meter_short(w)
	var caption: Label = studio.badge(summary, scope, "%s · %s" % [year_label, count])
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not progresses.is_empty():
		var bars := UIKit.hbox(UITokens.S1)
		for p: Dictionary in progresses:
			var bar := UIKit.bar(float(p.frac), 1.0, UIColors.GREEN if p.ok else scope.accent, 6)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bars.add_child(bar)
		summary.add_child(bars)
	_toggle = studio.button(summary, scope, I18n.t("Decisões da temporada"), _toggle_panel, "secondary")
	_toggle.name = "HubSeasonToggle"
	_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_toggle.toggle_mode = true
	_toggle.accessibility_description = "%s · %s" % [year_label, count]
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override(&"separation", UITokens.S2)
	add_child(_panel)
	_set_open(expanded)


func _toggle_panel() -> void:
	Sfx.click()
	var expanded := _desk == null
	_set_open(expanded)
	expanded_changed.emit(expanded)


func _set_open(expanded: bool) -> void:
	_toggle.set_pressed_no_signal(expanded)
	_toggle.icon = UIKit.icon("up" if expanded else "down")
	if expanded:
		if _desk == null:
			_desk = DESK.new()
			_panel.add_child(_desk)
			_desk.setup(_world, _reload, _goal, _event_id)
		_panel.show()
	else:
		_panel.hide()
		if _desk != null:
			_panel.remove_child(_desk)
			_desk.queue_free()
			_desk = null


func _all_goals() -> Button:
	if _desk == null:
		return null
	# SeasonDesk keeps its own scenario/budget flow. This is its existing route.
	var label := I18n.t("Todas as metas")
	for child: Node in _desk.get_children():
		if child is Button and (child as Button).text == label:
			return child as Button
	return null


func focused_action() -> String:
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null:
		return ""
	if focus == _toggle:
		return "toggle"
	return "goals" if focus == _all_goals() else ""


func restore_action(screen: BaseScreen, action: String) -> void:
	if action.is_empty():
		return
	# Let UIManager restore the screen scroll first. Never steal focus from a modal
	# or a control the player has already focused after returning.
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(screen) or UIManager.current() != screen or is_queued_for_deletion():
			return
	if UIManager.has_modal():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and focus.is_visible_in_tree():
		return
	var target := _all_goals() if action == "goals" else _toggle
	if target == null or target.disabled or not target.is_visible_in_tree():
		return
	var sc := screen.scroll()
	if sc != null and not sc.get_global_rect().encloses(target.get_global_rect()):
		sc.ensure_control_visible(target)
	target.grab_focus()
