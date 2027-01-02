@tool
class_name MeterBar
extends Control
## Barra impressa: o trilho, o que já está cheio e nada mais. A cor só muda quando quer dizer alguma coisa.

var value := 0.0:
	set(v):
		value = v
		queue_redraw()
var tint := Color(0, 0, 0, 0):
	set(v):
		tint = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(40, 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UIColors.LINE)
	draw_rect(Rect2(0, 0, roundf(size.x * clampf(value / 100.0, 0.0, 1.0)), size.y), tint if tint.a > 0.0 else UIColors.TEXT)
