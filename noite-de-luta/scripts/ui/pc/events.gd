extends "res://scripts/ui/screens/org_events_screen.gd"
## Paginação por teclado ou mouse. Só o confronto escolhido pede a prévia
## completa e a projeção de receita, mesmo em carreiras de várias temporadas.
const PAGE := 5
var _rows: Array[PanelContainer] = []
var _detail: VBoxContainer


func _list(c: VBoxContainer, w: GameWorld, events: Array) -> void:
	if content_width() < 870:
		super._list(c, w, events)
		return
	_rows.clear()
	_chosen = clampi(_chosen, 0, events.size() - 1)
	var start := _chosen - _chosen % PAGE
	var stop := mini(start + PAGE, events.size())
	var spread := UIKit.hbox(36)
	c.add_child(spread)
	var list := UIKit.vbox(0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(list)
	_detail = UIKit.vbox(12)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_stretch_ratio = 1.15
	spread.add_child(_detail)
	for i in range(start, stop):
		var pick := _select.bind(w, events[i], i)
		var row := _entry(w, events[i], pick, true)
		var item := row.find_child("Tap", true, false) as Button
		item.focus_entered.connect(pick)
		if i == _chosen:
			item.name = "PCDefault"
		_rows.append(row)
		list.add_child(row)
	if events.size() > PAGE:
		var pager := UIKit.hbox(12)
		var previous := Index.action("Anterior", _jump.bind(start - PAGE))
		var following := Index.action("Próxima", _jump.bind(stop))
		previous.disabled = start == 0
		following.disabled = stop >= events.size()
		pager.add_child(previous)
		var page := Index.line("%d–%d  /  %d" % [start + 1, stop, events.size()], 19, UIColors.MUTED, "number")
		page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pager.add_child(page)
		pager.add_child(following)
		list.add_child(pager)
	_select(w, events[_chosen], _chosen)


func _select(w: GameWorld, ev: FightEvent, index: int) -> void:
	if _chosen == index and _detail.get_child_count() > 0:
		return
	_chosen = index
	for i in _rows.size():
		var row := _rows[i]
		var box := row.get_theme_stylebox(&"panel") as StyleBoxFlat
		box.bg_color = UIColors.SURFACE_2 if i == index % PAGE else Color.TRANSPARENT
		row.queue_redraw()
	UIKit.clear(_detail)
	var action := UIManager.push.bind("org_event", {"id":ev.id})
	_detail.add_child(_feature(w, ev, action))
	var button := Index.action("Montar card" if _view == "next" else "Ver resultados", action, false, 25)
	button.icon = UIKit.icon("forward")
	button.add_theme_color_override(&"font_color", UIColors.TEXT)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail.add_child(button)
