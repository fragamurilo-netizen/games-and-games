class_name DateLine
extends TapedButton
## Uma linha da agenda: o dia grande como na folhinha da parede, o mês embaixo, e o que acontece. Compromissos do mesmo
## dia dividem o número: só o primeiro imprime a data.

const DAY := 84.0

var day := ""
var month := ""
var title := ""
var note := ""
var tint := Color(0, 0, 0, 0)


static func make(week: int, words: String, sub: String, go: Callable, dated := true, color := Color(0, 0, 0, 0)) -> DateLine:
	var l := DateLine.new()
	if dated:
		var d := GameWorld.date_of(week, 5)
		l.day = str(int(d["day"]))
		l.month = Fmt.month(int(d["month"]))
	l.title = words
	l.note = sub
	l.tint = color
	l.custom_minimum_size.y = 70 if AppSettings.only_3d() else 88
	l.accessibility_name = "%s: %s" % [GameWorld.fight_date_text(week, false), words]
	l.accessibility_description = sub
	if go.is_valid():
		l.pressed.connect(func():
			Sfx.click()
			go.call())
	else:
		l.focus_mode = Control.FOCUS_NONE
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _init() -> void:
	super()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	if size.x < 60.0:
		return
	var on := _stuck() > 0.0
	var box := Rect2(DAY - 10.0, 0, size.x - DAY + 10.0, size.y)
	if on or is_hovered():
		TapeBox.paint(get_canvas_item(), box.grow_individual(0, -3, 0, -3), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
	if day != "":
		write(day, Rect2(0, size.y * 0.06, DAY - 18.0, size.y * 0.58), roundi(size.y * 0.60), 900.0, tint if tint.a > 0.0 else UIColors.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
		write(month.to_upper(), Rect2(0, size.y * 0.64, DAY - 18.0, size.y * 0.24), roundi(size.y * 0.22), 700.0, UIColors.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
	var pc := AppSettings.only_3d()
	var ink := Color.WHITE if on else UIColors.TEXT
	var left := DAY + 4.0
	var room := size.x - left - 12.0
	if note == "":
		write(title, Rect2(left, 0, room, size.y), 22 if pc else 24, 700.0, ink, HORIZONTAL_ALIGNMENT_LEFT, 94.0)
		return
	write(title, Rect2(left, size.y * 0.14, room, size.y * 0.38), 22 if pc else 24, 700.0, ink, HORIZONTAL_ALIGNMENT_LEFT, 94.0)
	write(note, Rect2(left, size.y * 0.54, room, size.y * 0.30), 18 if pc else 20, 480.0, Color(ink, 0.8) if on else UIColors.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 94.0)
