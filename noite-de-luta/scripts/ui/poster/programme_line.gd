class_name ProgrammeLine
extends TapedButton
## Uma linha do programa da noite: o nome, pontinhos e, na outra ponta, o que importa saber. Sem ícone e sem seta: a
## fita aparece quando ela é tocada ou escolhida no teclado e no controle.

var title := ""
var value := ""
## Segunda linha, menor.
var note := ""
## Cor do valor, quando ela quer dizer alguma coisa (dívida, prazo de hoje, cinturão vago).
var tint := Color(0, 0, 0, 0)
## Índice em maiúsculas; frase (o que espera decisão) em caixa normal.
var caps := true


static func make(name_: String, now: String, go: Callable, color := Color(0, 0, 0, 0)) -> ProgrammeLine:
	var l := ProgrammeLine.new()
	l.title = name_
	l.value = now
	l.tint = color
	return l._wire(go)


## Uma frase que pede decisão. `when` é o prazo ou a situação.
static func say(words: String, when: String, go: Callable, sub := "", color := Color(0, 0, 0, 0)) -> ProgrammeLine:
	var l := ProgrammeLine.new()
	l.title = words
	l.value = when
	l.note = sub
	l.tint = color
	l.caps = false
	return l._wire(go)


func _init() -> void:
	super()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _wire(go: Callable) -> ProgrammeLine:
	var pc := AppSettings.only_3d()
	custom_minimum_size.y = (64 if pc else 78) if note != "" else (48 if pc else 62)
	accessibility_name = title if value == "" else title + ": " + value
	accessibility_description = note
	if go.is_valid():
		pressed.connect(func():
			Sfx.click()
			go.call())
	else:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _draw() -> void:
	if size.x < 40.0:
		return
	var on := _stuck() > 0.0
	if on or is_hovered():
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
	var ink := Color.WHITE if on else UIColors.TEXT
	var pc := AppSettings.only_3d()
	var px := 22 if pc else (26 if caps else 24)
	var top := Rect2(0, 0, size.x, size.y)
	if note != "":
		top = Rect2(0, size.y * 0.10, size.x, size.y * 0.46)
		write(note, Rect2(0, size.y * 0.55, size.x, size.y * 0.34), 18 if pc else 20, 480.0, Color(ink, 0.78) if on else UIColors.MUTED)
	var words := title.to_upper() if caps else title
	var weight := 820.0 if caps else 660.0
	var wide := 84.0 if caps else 94.0
	var used := 0.0
	if value != "":
		var room := minf(size.x * (0.5 if caps else 0.34), maxf(60.0, size.x - 130.0))
		if caps:
			# Nome curto deixa a linha quase toda para o valor.
			room = maxf(room, minf(size.x * 0.72, size.x - Fonts.cut(weight, wide).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x - 40.0))
		var px_v := px - 3
		var shade := ink if on else (tint if tint.a > 0.0 else UIColors.MUTED)
		used = write(value, Rect2(top.end.x - room, top.position.y, room, top.size.y), px_v, 600.0, shade, HORIZONTAL_ALIGNMENT_RIGHT, 92.0) + 14.0
	var end := write(words, Rect2(top.position, Vector2(size.x - used, top.size.y)), px, weight, ink, HORIZONTAL_ALIGNMENT_LEFT, wide)
	if value == "" or note != "":
		return
	# Os pontinhos ligam o nome ao valor, na linha de base da letra.
	var y := roundf(top.get_center().y + px * PosterLabel.CAP * 0.5) - 1.0
	var x := end + 12.0
	var stop := size.x - used - 2.0
	var dot := Color(ink, 0.5) if on else Color(UIColors.DIM, 0.55)
	while x < stop:
		draw_rect(Rect2(roundf(x), y - 1.0, 2.0, 2.0), dot)
		x += 9.0
