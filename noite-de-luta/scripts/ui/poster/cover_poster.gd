class_name CoverPoster
extends FightPoster
## A capa de um modo: a foto do próprio jogo em duas tintas no alto e, no pé, a folha com o nome em tipo de madeira.

var _photo: InkPhoto
var _shot := "luta"


static func make(words: String, key: String, low := "") -> CoverPoster:
	var p := CoverPoster.new()
	p.title = words
	p.foot = low
	p._shot = key
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p._make()
	return p


## A foto de outro lugar que não as capas do jogo.
func show_photo(tex: Texture2D, at := Vector2(0.5, 0.4)) -> void:
	_photo.paste(tex, at, false)


func _cast() -> void:
	_photo = InkPhoto.new()
	_photo.torn = Vector4(torn.x, torn.y, torn.z, 0.0)
	_photo.paste(MenuShots.photo(_shot), MenuShots.focus(_shot), false)
	add_child(_photo)


func _wide() -> bool:
	return size.x > size.y * 1.3


func _place() -> void:
	if _type == null or size.x < 8.0 or size.y < 8.0:
		return
	super()
	_unit = clampf(size.x / 720.0 if _wide() else size.x / 556.0, 0.6, 1.5)
	_fold = roundf(size.y - (142.0 if foot != "" else 112.0) * _unit)
	_sheet.position = Vector2(0, _fold)
	_sheet.size = Vector2(size.x, size.y - _fold)
	_photo.size = Vector2(size.x, _fold + 6.0)
	for one: Control in [self, _sheet, _wear]:
		(one.material as ShaderMaterial).set_shader_parameter(&"fold", _fold)
	(_sheet.material as ShaderMaterial).set_shader_parameter(&"origin", _sheet.position)
	_type.queue_redraw()


func _draw_back() -> void:
	pass


func _draw_type() -> void:
	var u := _unit
	var pad := 20.0 * u
	var room := size.x - pad * 2.0
	_line(Rect2(pad, _fold + 9.0 * u, room, (82.0 if title.to_upper().contains("Ç") else 90.0) * u), title, 112.0, INK, 122.0)
	if foot != "":
		_line(Rect2(pad, _fold + 102.0 * u, room, 26.0 * u), foot, 27.0, _inks["second"], 82.0)
