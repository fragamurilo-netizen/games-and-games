class_name PortraitPad
extends TilePad
## Grade em que cada opção aparece no próprio rosto: o penteado, a barba, o nariz como ficariam nele. Só os
## retratos à vista são feitos; os que saem da tela são soltos.

const Studio := preload("res://scripts/generation/studio_portrait.gd")
## O pedaço do retrato que cada campo mostra: ampliação e o centro do quadro.
const FRAMES := {"hs": [1.32, 0.5, 0.36], "bd": [2.0, 0.5, 0.47], "fs": [1.62, 0.5, 0.37], "cn": [2.5, 0.5, 0.50], "ex": [1.9, 0.5, 0.38], "es": [3.3, 0.5, 0.335],
	"bw": [3.3, 0.5, 0.315], "ns": [4.0, 0.5, 0.395], "mt": [4.0, 0.5, 0.455], "er": [3.1, 0.34, 0.37]}
## No retrato de estúdio o centro sai da malha deste rosto: os pontos que ficam no meio do quadro.
const SPOTS := {"es": [468, 473], "bw": [105, 334, 468, 473], "ns": [4, 168], "mt": [13, 14], "cn": [152, 17], "er": [234, 127], "bd": [0, 152], "ex": [4]}
## Escolher um destes troca o outro: a grade mostra o rosto já sem o que veio de foto.
const UNDOES := {"hs": "rosto_corte", "bd": "rosto_pelos"}
const NAME_H := 50.0

var _spec := {}
var _key := ""
var _frame: Array = [1.3, 0.5, 0.36]
var _scroll: ScrollContainer
var _at := -1
var _stale := true
## Botão -> o quadro onde entra o retrato.
var _holders := {}


## `spec`: o retrato do rosto da vez, no formato do PortraitCache.
static func on_face(f: Dictionary, now: Variant, column: float, spec: Dictionary, act: Callable) -> PortraitPad:
	# De frente: o recorte solto vira a cabeça para o lado, e o quadro perdia o centro.
	spec["press_side"] = 0
	var v := PortraitPad.new()
	v._spec = spec
	v._key = f.k
	v._frame = aim(f.k, spec)
	v._fill(f, now, column, act)
	v.set_process(true)
	return v


static func aim(key: String, spec: Dictionary) -> Array:
	var out: Array = (FRAMES.get(key, [1.3, 0.5, 0.36]) as Array).duplicate()
	if int((spec.look as Dictionary).get("rosto", 0)) != FaceDesign.BUILT or not SPOTS.has(key):
		return out
	var pts := HumanPortrait.studio_mesh(Studio.mesh_of(Studio.recipe(spec)), Studio.FRAMING, 1)
	var at := Vector2.ZERO
	for i: int in SPOTS[key]:
		at += pts[i]
	at /= SPOTS[key].size()
	out[1] = at.x
	out[2] = at.y
	return out


func _least(_drawn: bool, _named: bool) -> float:
	return 124.0


func _tile(op: Array, _drawn: bool, _named: bool, wide: float) -> void:
	var words := I18n.tc("visual", String(op[1]))
	var b := Button.new()
	b.theme_type_variation = "ChipButton"
	b.toggle_mode = true
	b.accessibility_name = words
	b.tooltip_text = words
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, roundf(wide + NAME_H))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	holder.position = Vector2(5, 5)
	holder.size = Vector2.ONE * (wide - 10.0)
	b.add_child(holder)
	var l := UIKit.label(words, "Caps")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override(&"line_spacing", -3)
	l.add_theme_font_size_override(&"font_size", 16)
	l.position = Vector2(5, wide - 4.0)
	l.size = Vector2(wide - 10.0, NAME_H)
	b.add_child(l)
	b.pressed.connect(_choose.bind(b, op[0]))
	_grid.add_child(b)
	_holders[b] = holder
	_tiles.append([b, op[0], (words + " " + String(op[1])).to_lower(), String(op[2]) if op.size() > 2 else ""])
	_mark(b, DesignSpec.same(op[0], _now))


func _mark(b: Button, on: bool) -> void:
	b.set_pressed_no_signal(on)
	(b.get_child(1) as Label).add_theme_color_override(&"font_color", Color("#17181c") if on else UIColors.MUTED)


func show_value(v: Variant) -> void:
	_now = v
	for it: Array in _tiles:
		_mark(it[0], DesignSpec.same(it[1], v))


func _sift() -> void:
	super._sift()
	_stale = true


## O rosto mudou por fora (Desfazer, Sortear): os retratos da grade saem de novo.
func show_face(spec: Dictionary) -> void:
	_spec = spec
	_spec["press_side"] = 0
	_frame = aim(_key, spec)
	for b: Button in _holders:
		for p in (_holders[b] as Control).get_children():
			_holders[b].remove_child(p)
			p.queue_free()
	_stale = true


func _process(_delta: float) -> void:
	if _scroll == null:
		var up := get_parent()
		while up != null and not up is ScrollContainer:
			up = up.get_parent()
		_scroll = up
	if _scroll == null or not is_visible_in_tree():
		return
	if _scroll.scroll_vertical == _at and not _stale:
		return
	_at = _scroll.scroll_vertical
	_stale = false
	var view := _scroll.get_global_rect()
	var near := view.grow(view.size.y * 0.35)
	var far := view.grow(view.size.y * 1.6)
	var made := 0
	for it: Array in _tiles:
		var b: Button = it[0]
		var holder: Control = _holders[b]
		var full := holder.get_child_count() > 0
		if not b.visible or not far.intersects(b.get_global_rect()):
			if full:
				holder.get_child(0).queue_free()
		elif not full and near.intersects(b.get_global_rect()):
			if made >= 2:
				# O resto entra nos próximos quadros.
				_stale = true
				return
			made += 1
			holder.add_child(_face(it[1], holder.size))


func _face(v: Variant, room: Vector2) -> Portrait:
	var spec := _spec.duplicate()
	spec.look = (_spec.look as Dictionary).duplicate()
	spec.look[_key] = v
	spec.look.erase(UNDOES.get(_key, ""))
	spec["temp"] = true
	var k := float(_frame[0])
	var p := Portrait.new()
	p.cutout = true
	p.setup(spec, 150 if k < 1.8 else 220)
	p.custom_minimum_size = Vector2.ZERO
	p.size = room * k
	p.position = Vector2(clampf(room.x * (0.5 - k * float(_frame[1])), room.x * (1.0 - k), 0.0), clampf(room.y * (0.5 - k * float(_frame[2])), room.y * (1.0 - k), 0.0))
	return p
