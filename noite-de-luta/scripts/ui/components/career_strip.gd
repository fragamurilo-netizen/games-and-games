class_name CareerStrip
extends Control
## A carreira numa faixa: uma barra por luta, da primeira à última. Vitória sobe e derrota desce (a
## posição diz o resultado, não só a cor); a barra cheia é a luta que acabou antes do fim e a de
## meia altura foi para a decisão. O losango marca a noite que valia cinturão: cheio quando ganhou.
## Tocar numa barra escolhe a luta e avisa em `picked`.

signal picked(row: Dictionary)

const H := 190.0
const AXIS := 30.0
const BAR_MAX := 26.0

var rows: Array = []
var chosen := -1


func setup(list: Array) -> void:
	rows = list
	custom_minimum_size = Vector2(0, H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	name = "CareerStrip"
	queue_redraw()


func _step() -> float:
	return size.x / maxf(1.0, rows.size())


func _x(i: int) -> float:
	# Com poucas lutas as barras ficam juntas, à esquerda, em vez de espalhadas pela tela.
	return minf(_step(), BAR_MAX * 2.2) * (i + 0.5)


func _gui_input(e: InputEvent) -> void:
	var tap := e as InputEventMouseButton
	if tap == null or tap.button_index != MOUSE_BUTTON_LEFT or tap.pressed or rows.is_empty():
		return
	var i := clampi(int(tap.position.x / minf(_step(), BAR_MAX * 2.2)), 0, rows.size() - 1)
	chosen = i
	queue_redraw()
	picked.emit(rows[i])


func _draw() -> void:
	if rows.is_empty():
		return
	var font := get_theme_font(&"font", &"Label")
	var fs := UITokens.F_CAPTION
	var mid := (size.y - AXIS) * 0.5 + 4.0
	var tall := mid - 18.0
	var step := minf(_step(), BAR_MAX * 2.2)
	var bw := clampf(step - 3.0, 2.0, BAR_MAX)
	var last_label := -999.0
	var year := -1
	for i in rows.size():
		var r: Dictionary = rows[i]
		var x := _x(i)
		var y := int(r.date.year)
		if y != year:
			year = y
			if i > 0:
				draw_line(Vector2(x - step * 0.5, 8), Vector2(x - step * 0.5, size.y - AXIS), UIColors.SURFACE_3, 1.0)
			var text := str(y)
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := minf(x - step * 0.5, size.x - tw)
			if at > last_label + 12.0:
				draw_string(font, Vector2(at, size.y - 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIColors.MUTED)
				last_label = at + tw
	draw_line(Vector2(0, mid), Vector2(_x(rows.size() - 1) + step * 0.5, mid), UIColors.LINE, 1.0)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var x := _x(i)
		var res := String(r.res)
		var part := 0.55 if String(r.kind) == "dec" else 1.0
		if i == chosen:
			draw_rect(Rect2(x - step * 0.5, 4, step, size.y - AXIS), Color(UIColors.TEXT, 0.1))
		if res == "V":
			draw_rect(Rect2(x - bw * 0.5, mid - 1.0 - tall * part, bw, tall * part), UIColors.GREEN)
		elif res == "D":
			draw_rect(Rect2(x - bw * 0.5, mid + 1.0, bw, tall * part), UIColors.RED)
		else:
			draw_rect(Rect2(x - bw * 0.5, mid - 5.0, bw, 10.0), UIColors.DIM)
		if bool(r.get("belt", "") != ""):
			var c := Vector2(x, mid - 1.0 - tall * part - 9.0 if res != "D" else mid + 1.0 + tall * part + 9.0)
			var d := minf(7.0, maxf(4.0, step * 0.5))
			var p := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
			if res == "V":
				draw_colored_polygon(p, ChampBelt.GOLD)
			else:
				p.append(p[0])
				draw_polyline(p, ChampBelt.GOLD, 2.0, true)
