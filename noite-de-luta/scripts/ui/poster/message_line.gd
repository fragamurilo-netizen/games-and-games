class_name MessageLine
extends TapedButton
## Uma mensagem que pede resposta: o assunto, a situação numa frase, o rosto de quem se trata e, na ponta, o que fazer
## e até quando.

const VERB_ROOM := 126.0

var title := ""
var note := ""
var verb := ""
var due := ""
var urgent := false
var _faces: Array[Portrait] = []


static func make(w: GameWorld, words: String, sub: String, people: Array, go: Callable) -> MessageLine:
	var l := MessageLine.new()
	l.title = words
	l.note = sub
	for id: Variant in people.slice(0, 2):
		var f := w.fighter(int(id))
		if f != null:
			var face := FightKit.cutout(w, f, 84, l._faces.size() == 1, 1.1)
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.custom_minimum_size = Vector2.ZERO
			l._faces.append(face)
	# O primeiro fica na frente.
	for i in range(l._faces.size() - 1, -1, -1):
		l.add_child(l._faces[i])
	l.accessibility_name = words
	l.accessibility_description = sub
	if go.is_valid():
		l.pressed.connect(func():
			Sfx.click()
			go.call())
	else:
		l.focus_mode = Control.FOCUS_NONE
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## O que o toque faz e o prazo.
func ask(action: String, until := "", hurry := false) -> MessageLine:
	verb = action
	due = until
	urgent = hurry
	accessibility_name = ": ".join([title, action, until].filter(func(x: String) -> bool: return x != ""))
	return self


func _init() -> void:
	super()
	custom_minimum_size.y = 74 if AppSettings.only_3d() else 92
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	resized.connect(_place)


func _end() -> float:
	return size.x - (VERB_ROOM if verb != "" else 0.0)


func _place() -> void:
	var side := size.y - 8.0
	var x := _end() - 8.0
	for i in range(_faces.size() - 1, -1, -1):
		x -= side * (1.0 if i == _faces.size() - 1 else 0.62)
		_faces[i].size = Vector2(side, side).round()
		_faces[i].position = Vector2(x, size.y - side - 3.0).round()


func _draw() -> void:
	if size.x < 40.0:
		return
	var on := _stuck() > 0.0
	if on or is_hovered():
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
	else:
		draw_rect(Rect2(0, size.y - 1.0, size.x, 1.0), UIColors.LINE)
	var ink := Color.WHITE if on else UIColors.TEXT
	var soft := Color(ink, 0.82) if on else UIColors.MUTED
	var pc := AppSettings.only_3d()
	var room := (_faces[0].position.x if not _faces.is_empty() else _end()) - 12.0
	var h := size.y
	write(title, Rect2(0, h * (0.14 if note != "" else 0.0), room, h * (0.40 if note != "" else 1.0)), 23 if pc else 26, 720.0, ink, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
	if note != "":
		write(clip(note, 18 if pc else 20, 480.0, 92.0, room), Rect2(0, h * 0.52, room, h * 0.34), 18 if pc else 20, 480.0, soft, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
	if verb == "":
		return
	var box := Rect2(size.x - VERB_ROOM, h * (0.14 if due != "" else 0.0), VERB_ROOM, h * (0.40 if due != "" else 1.0))
	write(verb.to_upper(), box, 20 if pc else 22, 820.0, ink, HORIZONTAL_ALIGNMENT_RIGHT, 78.0)
	if due != "":
		write(due, Rect2(size.x - VERB_ROOM, h * 0.52, VERB_ROOM, h * 0.34), 18 if pc else 19, 560.0, ink if on else (UIColors.ink(UIColors.RED) if urgent else UIColors.MUTED), HORIZONTAL_ALIGNMENT_RIGHT, 84.0)
