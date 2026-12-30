extends Control
## O traço azul vai da entrada no camp à balança. Na divisão sem teto
## não há linha de corte. A escala vertical sempre reserva ao menos 1 kg.
const BLUE := Color("#78ABFF")
const GOLD := Color("#EAC17B")
const MUTED := Color("#AEB7C6")
const RED := Color("#FF5260")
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
	custom_minimum_size.y = 145
	mouse_filter = MOUSE_FILTER_IGNORE
	accessibility_name = I18n.t("Peso por semana") + " · " + str(_values)


func _draw() -> void:
	var left := 57.0
	var h := size.y - 44.0
	var step := (size.x-left-32.0) / (_values.size()-1)
	var low := floorf(_values.min() if _limit == 0 else minf(_limit,_values.min()))
	var high := maxf(low+1,ceilf(_values.max()))
	var font := Fonts.condensed(600)
	var grid := Color("#394251")
	for value: float in [low,high]:
		var y := 13.0 + h * ((high-value)/(high-low))
		draw_line(Vector2(left,y),Vector2(size.x,y),grid,1.0)
		draw_string(font,Vector2(0,y+6),str(int(value)),HORIZONTAL_ALIGNMENT_LEFT,52,18,MUTED)
	if _limit > 0:
		var y := 13.0 + h * (high-_limit)/(high-low)
		draw_dashed_line(Vector2(left,y),Vector2(size.x,y),GOLD,2.0,8.0)
	var points := PackedVector2Array()
	for i in _values.size():
		var pt := Vector2(left+i*step,13.0 + h * (high-_values[i])/(high-low))
		points.append(pt)
		var label := str(i)
		if i == 0:
			label = I18n.t("Início")
		elif i == _values.size()-1:
			label = I18n.t("Peso")
		draw_string(font,Vector2(pt.x-28,size.y-4),label,HORIZONTAL_ALIGNMENT_CENTER,56,18,MUTED)
	draw_polyline(points,BLUE,3.0,true)
	for i in points.size():
		var last := i == points.size()-1
		var tint := (RED if _over else GOLD) if last else BLUE
		draw_circle(points[i],6.0 if last else 4.0,tint,true,-1,true)
