extends Node3D
## Telão de fundo com o mesmo sinal da mesa de arbitragem. Não mantém
## relógio próprio e não desenha um segundo viewport da arena.
var _title: Node3D
var _clock: Label3D
var _names: Array[Label3D] = []
var _last_time := ""
var _last_names := ["",""]
var _logo := ""
var _strip := Vector2.ZERO
var _plates: Array[MeshInstance3D] = []


func _label(h: float, center: Vector2, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.font = UfcTv.heavy()
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = h / 96.0
	label.modulate = ink
	label.double_sided = false
	label.position = Vector3(center.x,center.y,.099)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)
	return label


func _fit(label: Label3D, caption: String, w: float, h: float) -> void:
	label.text = caption
	var width := label.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1.0,96).x
	label.pixel_size = minf(h/96.0,w/maxf(1.0,width))


func prepare(art: Texture2D, brand: String) -> void:
	_logo = brand if brand != "" else "CAGEPULSE MMA"
	if art != null:
		var image := Sprite3D.new()
		image.texture = art
		image.pixel_size = minf(7.8/art.get_width(), 2.65/art.get_height())
		image.position = Vector3(0,.28,.097)
		image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(image)
		_title = image
	else:
		var title := _label(1.40,Vector2(0,.28),Color("#CDD7EA"))
		_fit(title,_logo.to_upper(),9.45,1.40)
		_title = title
	_clock = _label(1.65,Vector2(0,.74),Color("#EFF1EF"))
	_clock.visible = false
	for i in 2:
		var nameplate := _label(.88,Vector2(-2.7+5.4*i,-.89),Color("#D1D9EB"))
		nameplate.visible = false
		_names.append(nameplate)


## Faixa de placar embaixo do telão: nomes nas pontas, assalto e relógio no meio.
func prepare_strip(brand: String, wide: float, tall: float) -> void:
	_strip = Vector2(wide, tall)
	_logo = brand if brand != "" else "CAGEPULSE MMA"
	var title := _label(tall * 0.5, Vector2.ZERO, Color("#CDD7EA"))
	_fit(title, _logo.to_upper(), wide * 0.7, tall * 0.62)
	_title = title
	_clock = _label(tall * 0.5, Vector2.ZERO, Color("#EFF1EF"))
	_clock.visible = false
	for i in 2:
		var plate := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(wide * 0.355, tall * 0.78)
		plate.mesh = quad
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = (UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE).darkened(0.42)
		plate.material_override = ink
		plate.position = Vector3(wide * 0.315 * (-1.0 if i == 0 else 1.0), 0, 0.03)
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plate.visible = false
		add_child(plate)
		_plates.append(plate)
		var name_label := _label(tall * 0.5, Vector2(plate.position.x, 0), Color("#E9EDF5"))
		name_label.visible = false
		_names.append(name_label)


func update_feed(score: Dictionary, live: bool, replay: bool) -> void:
	if not visible:
		return
	var match_on: bool = live and score.has("clock") and score.has("r") and not score.clock.is_empty()
	if _clock.visible != match_on:
		_clock.visible = match_on
		_title.visible = not match_on
		for label in _names:
			label.visible = match_on
		for plate in _plates:
			plate.visible = match_on
	if not match_on:
		return
	var signal_text := "REPLAY" if replay else "R%d     %s" % [int(score.r),score.clock]
	if _last_time != signal_text:
		if _strip.x > 0.0:
			_fit(_clock, signal_text, _strip.x * 0.25, _strip.y * 0.66)
		else:
			_fit(_clock,signal_text,9.25,1.65)
		_last_time = signal_text
	for side in 2:
		var caption := String(score.get("a" if side==0 else "b",""))
		if _last_names[side] != caption:
			if _strip.x > 0.0:
				_fit(_names[side], caption.to_upper(), _strip.x * 0.33, _strip.y * 0.58)
			else:
				_fit(_names[side],caption.to_upper(),4.86,.88)
			_last_names[side] = caption
