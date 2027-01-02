class_name PersonRow
extends OptionRow
## A linha de uma pessoa dos bancos de rostos: a foto à direita e, apertando, a grade que troca.

var who := -1
var _bank := ""
var _part := ""
var _photo: Texture2D


static func make(f: Dictionary, now: int, act: Callable, note := "") -> PersonRow:
	var r := PersonRow.new()
	r.kind = Kind.GO
	r.title = DesignSpec.word(String(f.nome))
	r.hint = note
	r.values = [[0, I18n.t(String(f.get("vazio", "")))]]
	r._bank = f.banco
	r._part = f.k
	r._act = act
	r.custom_minimum_size.y = tall() + 22
	r.set_value(now)
	return r


func set_value(now: Variant) -> void:
	if int(now) == who and _photo != null:
		return
	who = int(now)
	_photo = FacePhotos.of(_bank, who, _part, _arrived.bind(who)) if who >= 0 else null
	_tell()


func _arrived(tex: Texture2D, id: int) -> void:
	if id == who:
		_photo = tex
		queue_redraw()


func value() -> Variant:
	return who


func value_name() -> String:
	return super.value_name() if who < 0 else ""


func _draw() -> void:
	super._draw()
	if who < 0:
		return
	var tall_ := size.y - 10.0
	var box := Rect2(size.x - tall_, 5.0, tall_, tall_)
	draw_rect(box, Color(UIColors.TEXT, 0.12))
	if _photo != null:
		draw_texture_rect(_photo, box, false)
