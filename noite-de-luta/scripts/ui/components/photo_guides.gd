extends Control
## Arrastar um marcador muda a medida. Arrastar a imagem move a janela de trabalho.
signal edited
signal moved
signal editing_started
const Study := preload("res://scripts/generation/photo_reference.gd")
var study: Study
var texture: ImageTexture
var active := 0
var zoom := 1.0
var center: Vector2
var _drag := -1
var _offset := Vector2.ZERO
var _finger := -1
var _last := Vector2.ZERO
var _pending := false


func setup(model: Study, img_texture: ImageTexture, index: int, mag: float, focus: Vector2) -> void:
	study = model
	texture = img_texture
	active = index
	zoom = mag
	center = focus
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	queue_redraw()


func select(index: int) -> void:
	active = index
	_drag = -1
	if zoom > 1.01:
		center = _focus()
		moved.emit()
	queue_redraw()


func _focus() -> Vector2:
	return study._mid(active) if active < _pairs() else study.points[2 * _pairs() + active - _pairs()]


func magnify(mag: float) -> void:
	if zoom == 1.0 and mag > 1.0:
		center = _focus()
	zoom = mag
	if mag == 1.0:
		center = texture.get_size() * 0.5
	moved.emit()
	queue_redraw()


func _pairs() -> int:
	if study.profile:
		return Study.Profile.LABELS.size()
	return Study.BODY.size() if study.body else Study.HEAD.size()


func _scale_px() -> float:
	var wh := texture.get_size()
	return minf((size.x - 24) / wh.x, (size.y - 24) / wh.y) * zoom


func _origin() -> Vector2:
	var scale_px := _scale_px()
	var travel := ((texture.get_size() * scale_px - size) * 0.5).max(Vector2.ZERO)
	var pivot := texture.get_size() * 0.5
	return size * 0.5 - pivot * scale_px + ((pivot - center) * scale_px).clamp(-travel, travel)


func _slots() -> Array:
	return [2 * active, 2 * active + 1] if active < _pairs() else [_pairs() + active]


func _press(pos: Vector2) -> void:
	var origin := _origin()
	var factor := _scale_px()
	_last = pos
	_drag = -2
	_pending = true
	var nearest := 40.0
	for idx: int in _slots():
		var delta := origin + study.points[idx] * factor - pos
		if delta.length() < nearest:
			_drag = idx
			_offset = delta
			nearest = delta.length()
	if _drag == -2 and active >= _pairs() and Rect2(origin, texture.get_size() * factor).has_point(pos):
		_drag = _slots()[0]
		_offset = Vector2.ZERO
		_move(pos)


func _move(pos: Vector2) -> void:
	var factor := _scale_px()
	if _drag == -2:
		var pivot := texture.get_size() * 0.5
		var extent := (pivot - size * 0.5 / factor).max(Vector2.ZERO)
		center = (center - (pos - _last) / factor).clamp(pivot - extent, pivot + extent)
		moved.emit()
	elif _drag >= 0:
		var point := ((pos + _offset - _origin()) / factor).clamp(Vector2.ZERO, texture.get_size() - Vector2.ONE)
		if _pending and not point.is_equal_approx(study.points[_drag]):
			editing_started.emit()
			_pending = false
		study.points[_drag] = point
		if active < _pairs() and not _pending:
			study.confirmed[active] = true
		edited.emit()
	_last = pos
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			_press(event.position)
		elif event.index == _finger and not event.pressed:
			_finger = -1
			_drag = -1
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == _finger:
		_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _finger < 0:
		if event.pressed:
			_press(event.position)
		else:
			_drag = -1
			queue_redraw()
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and _finger < 0:
		_move(event.position)
	else:
		return
	accept_event()


func _draw() -> void:
	if study == null or texture == null:
		return
	var origin := _origin()
	var factor := _scale_px()
	draw_rect(Rect2(Vector2.ZERO, size), UIColors.D_SURFACE)
	draw_texture_rect(texture, Rect2(origin, texture.get_size() * factor), false)
	var accent := UIColors.D_GOLD
	# Marcas de orientação sobre a foto. A cruz segue o eixo das
	# pupilas ou dos ombros, sem reamostrar nem modificar a imagem.
	var axis := study.axis()
	var down := Vector2(-axis.y, axis.x)
	var pivot := origin + study._mid(0 if study.body or study.profile else 3) * factor
	var span := factor * study._length(0) * 0.61
	var trace := Color("#83E5D6", 0.67)
	draw_dashed_line(pivot - axis * span, pivot + axis * span, trace, 1.25, 5)
	if _drag >= 0:
		draw_dashed_line(pivot - down * size.y, pivot + down * size.y, trace, 1.0, 6)
	for i in _pairs():
		var a := origin + study.points[2 * i] * factor
		var b := origin + study.points[2 * i + 1] * factor
		if i != active:
			if study.tracked(i) and active < _pairs():
				draw_dashed_line(a, b, trace if study.confirmed.has(i) else Color(1, 1, 1, 0.39), 1.35, 7.0)
			continue
		draw_line(a, b, Color(0, 0, 0, 0.65), 4, true)
		draw_line(a, b, accent, 2, true)
	for idx: int in _slots():
		var pos := origin + study.points[idx] * factor
		draw_circle(pos, 12, Color(0, 0, 0, 0.78), false, 6.0, true)
		draw_circle(pos, 12, accent, false, 3.2, true)
		draw_circle(pos, 2.5, Color.WHITE, true, -1.0, true)
		if _drag != idx:
			continue
		# Lupa no lado oposto ao dedo, para posicionar nariz e pupilas.
		var lens := Vector2(71 if pos.x > size.x * 0.5 else size.x - 71, 71)
		var width := minf(116.0 / (factor * 2.4), minf(texture.get_width(), texture.get_height()))
		var src := (study.points[idx] - Vector2.ONE * width * 0.5).clamp(Vector2.ZERO, texture.get_size() - Vector2.ONE * width)
		var box := Rect2(lens - Vector2.ONE * 58, Vector2.ONE * 116)
		draw_rect(box.grow(3), UIColors.D_SURFACE)
		draw_texture_rect_region(texture, box, Rect2(src, Vector2.ONE * width))
		draw_rect(box, accent, false, 2)
		var cross := box.position + (study.points[idx] - src) * 116.0 / width
		draw_circle(cross, 7, accent, false, 2, true)
