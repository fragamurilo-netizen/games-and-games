extends Control
## A torre do Arcade: um andar por rival, o chefe no alto. O andar da vez fica aceso.
const Arcade := preload("res://scripts/systems/arcade_run.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const GOLD := Color("#FFCF4A")
const RED := Color("#EF1934")
var _run: Arcade
var _faces: Array[Portrait] = []
var _step := 84.0


func _init(run: Arcade, step := 84.0) -> void:
	_run = run
	_step = step
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = step * run.state.floors.size() + step * 0.35
	for i in run.state.floors.size():
		var p := FightKit.portrait(Roster.world(), run.rival(i), int(_height(i)))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(p)
		_faces.append(p)
	resized.connect(_place)


func _height(i: int) -> float:
	return _step * (1.28 if i == _run.state.floors.size() - 1 else 0.92)


func _box(i: int) -> Rect2:
	var last: int = _run.state.floors.size() - 1
	# A torre afina para cima.
	var inset := size.x * 0.13 * float(i) / maxf(1.0, last)
	var h := _height(i)
	var y := 0.0 if i == last else size.y - _step * (i + 1) + (_step - h) * 0.5
	return Rect2(inset, y, size.x - inset * 2.0, h)


func _place() -> void:
	for i in _faces.size():
		var r := _box(i)
		_faces[i].position = r.position + Vector2(52, 0)
		_faces[i].size = Vector2.ONE * r.size.y
		var beaten: bool = i < int(_run.state.floor)
		_faces[i].modulate = Color(0.42, 0.43, 0.47) if beaten else Color.WHITE
	queue_redraw()


func _draw() -> void:
	var big := Fonts.condensed(760)
	var small := Fonts.ui(620, 88)
	for i in _faces.size():
		var r := _box(i)
		var row: Dictionary = _run.state.floors[i]
		var now: bool = i == int(_run.state.floor) and not _run.state.over
		var beaten: bool = i < int(_run.state.floor)
		var boss: bool = row.rule == "chefe"
		var k := 10.0
		var base := Color("#5E0F1C") if now else (Color("#3A2C0E") if boss else Color("#1A1D25"))
		draw_polygon(PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(k, 0), Vector2(r.position.x, r.end.y)]),
			PackedColorArray([base, base.darkened(0.35), base.darkened(0.35), base]))
		if now or boss:
			var edge := RED if now else GOLD
			draw_polyline(PackedVector2Array([r.position + Vector2(k, 1), Vector2(r.end.x - 1, r.position.y + 1), r.end - Vector2(k, 1), Vector2(r.position.x + 1, r.end.y - 1), r.position + Vector2(k, 1)]), edge, 3.0, true)
		draw_string(big, Vector2(r.position.x + 8, r.get_center().y + 11), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 42, 32, GOLD if boss else (Color("#7C818C") if beaten else Color.WHITE))
		var x := r.position.x + 60 + r.size.y
		var room := r.end.x - x - 22
		var f := _run.rival(i)
		var title := f.display_name().to_upper()
		var px := 29 if boss else 25
		while px > 17 and big.get_string_size(title, 0, -1, px).x > room:
			px -= 1
		var color := Color("#7C818C") if beaten else Color.WHITE
		draw_string(big, Vector2(x, r.get_center().y - 2), title, 0, room, px, color)
		var line := String(row.org)
		if beaten:
			line = I18n.t("Vencido")
		elif row.rule != "":
			line = I18n.t(Arcade.RULES[row.rule][0]) + "  ·  " + line
		draw_string(small, Vector2(x, r.get_center().y + 23), line, 0, room, 18, GOLD if row.rule != "" and not beaten else Color("#AEB4C0"))
		if beaten:
			draw_line(Vector2(x, r.get_center().y - 11), Vector2(x + minf(room, big.get_string_size(title, 0, -1, px).x), r.get_center().y - 11), RED, 3.0)


## Onde está o andar da vez, para a tela rolar até ele.
func focus_y() -> float:
	return _box(mini(int(_run.state.floor), _faces.size() - 1)).position.y
