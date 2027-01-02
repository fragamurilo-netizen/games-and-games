class_name LoadBars
extends Control
## Quanto os ajustes de agora pedem da placa de vídeo, do processador e da memória, em traços. Fica parado no pé da
## página de gráficos e anda a cada troca, para dar para ver o que cada item custa.

const STEPS := 12
const PARTS := ["Placa de vídeo", "Processador", "Memória"]

var _now: Array[float] = [0.0, 0.0, 0.0]
var _shown: Array[float] = [0.0, 0.0, 0.0]
var _tw: Tween
var _lit := false


func _init() -> void:
	custom_minimum_size.y = 46
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)


func show_load(now: Array[float]) -> void:
	var from := _shown.duplicate()
	_now = now
	if _tw != null:
		_tw.kill()
	if not _lit or not is_inside_tree() or not Anim.on():
		_lit = true
		_shown = now.duplicate()
		queue_redraw()
		return
	_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_method(func(k: float):
		for i in 3:
			_shown[i] = lerpf(from[i], _now[i], k)
		queue_redraw(), 0.0, 1.0, 0.22)


func _draw() -> void:
	var gap := 22.0
	var wide := (size.x - gap * 2.0) / 3.0
	if wide < 40.0:
		return
	var px := 15 if AppSettings.only_3d() else 17
	var font := Fonts.cut(600.0, 88.0)
	var ink := UIColors.D_TEXT
	for i in 3:
		var x := roundf(i * (wide + gap))
		draw_string(font, Vector2(x, 2.0 + px), I18n.t(PARTS[i]), HORIZONTAL_ALIGNMENT_LEFT, wide, px, UIColors.D_MUTED)
		var step := wide / STEPS
		var full := _shown[i] * STEPS
		for k in STEPS:
			var part := clampf(full - k, 0.0, 1.0)
			var box := Rect2(roundf(x + k * step), px + 12.0, roundf(step - 3.0), 9.0)
			draw_rect(box, Color(ink, 0.18))
			if part > 0.06:
				draw_rect(Rect2(box.position, Vector2(box.size.x * part, box.size.y)), ink)
