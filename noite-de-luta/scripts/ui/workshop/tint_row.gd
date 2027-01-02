class_name TintRow
extends OptionRow
## A linha de uma cor: a amostra à direita e, apertando, a página que troca a cor.

var tint := "#000000"


static func make(name_: String, hex: String, act: Callable, note := "") -> TintRow:
	var r := TintRow.new()
	r.kind = Kind.GO
	r.title = name_
	r.hint = note
	r.tint = hex
	r._act = act
	r._tell()
	return r


func set_value(now: Variant) -> void:
	tint = String(now)
	_tell()


func value() -> Variant:
	return tint


func value_name() -> String:
	return tint


func _draw() -> void:
	super._draw()
	var box := Rect2(size.x - 64.0, size.y * 0.5 - 17.0, 64.0, 34.0)
	draw_rect(box.grow(2.0), Color(UIColors.TEXT, 0.5))
	draw_rect(box, Color(tint))


func _value_box() -> Rect2:
	return Rect2(size.x - 230.0, 0.0, 150.0, size.y)
