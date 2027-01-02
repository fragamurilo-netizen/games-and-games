extends Control
## O peso da entrada no camp até a balança, impresso na folha. O traço vermelho é o limite da categoria; na divisão sem
## teto ele não existe. A escala vertical sempre reserva ao menos 1 kg.
const INK := FightPoster.INK
var _values: Array[float] = []
var _limit := 0.0
var _over := false


func _init(training: Dictionary, weigh: Dictionary) -> void:
	_values.append(weigh.start)
	for entry: Dictionary in training.sessions:
		_values.append(entry.kg)
	_values.append(weigh.scale)
	_limit = weigh.limit
	_over = weigh.excess > 0
	custom_minimum_size.y = 190
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	accessibility_name = I18n.t("Peso por semana") + " · " + str(_values)


func _draw() -> void:
	PosterLabel.print_line(self, Rect2(0, 0, size.x, 30), I18n.t("Peso por semana").to_upper(), 27, INK, 96.0)
	var left := 52.0
	var top := 50.0
	var h := size.y - top - 34.0
	var step := (size.x - left - 30.0) / (_values.size() - 1)
	var low := floorf(_values.min() if _limit == 0 else minf(_limit, _values.min()))
	var high := maxf(low + 1, ceilf(_values.max()))
	var font := Fonts.cut(640.0, 84.0)
	for value: float in [low, high]:
		var y := top + h * ((high - value) / (high - low))
		draw_rect(Rect2(left, y, size.x - left, 1.0), Color(INK, 0.25))
		draw_string(font, Vector2(0, y + 6), str(int(value)), HORIZONTAL_ALIGNMENT_LEFT, 46, 19, Color(INK, 0.75))
	if _limit > 0:
		var y := top + h * (high - _limit) / (high - low)
		draw_dashed_line(Vector2(left, y), Vector2(size.x, y), UIColors.L_RED, 3.0, 10.0)
	var points := PackedVector2Array()
	for i in _values.size():
		var pt := Vector2(left + 8.0 + i * step, top + h * (high - _values[i]) / (high - low))
		points.append(pt)
		if i == 0 or i == _values.size() - 1 or _values.size() <= 10 or i % 2 == 0 and i < _values.size() - 2:
			var label := I18n.t("Início") if i == 0 else (I18n.t("Peso") if i == _values.size() - 1 else str(i))
			draw_string(font, Vector2(pt.x - 30, size.y - 6), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 18, Color(INK, 0.75))
	draw_polyline(points, INK, 4.0, true)
	for i in points.size():
		var last := i == points.size() - 1
		var r := 7.0 if last else 4.5
		draw_rect(Rect2(points[i] - Vector2(r, r), Vector2(r, r) * 2.0), UIColors.L_RED if last and _over else INK)
