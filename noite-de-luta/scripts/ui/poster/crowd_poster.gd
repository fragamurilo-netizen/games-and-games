class_name CrowdPoster
extends FightPoster
## O cartaz dos inscritos: todos os rostos impressos na tinta da competição, com o nome embaixo de cada um e o título do
## torneio em tipo de madeira no pé. O atleta do jogador leva a fita no nome.

var people: Array = []
## O atleta do jogador, ou nulo.
var star: Fighter
## Em cima, à direita.
var tag := ""


static func make(w: GameWorld, list: Array, mine: Fighter, headline: String, look_: Dictionary, high: Array, low: String) -> CrowdPoster:
	var p := CrowdPoster.new()
	p.world = w
	p.people = list
	p.star = mine
	p.title = headline
	p.look = look_
	p.date = high[0]
	p.tag = high[1]
	p.foot = low
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p._make()
	return p


func _cast() -> void:
	for f: Fighter in people:
		_face(_faces.size(), world, f)
		_faces[-1].flip = _faces.size() % 2 == 0


## Quantos por linha: o retângulo mais próximo da folha.
func _columns() -> int:
	var n := people.size()
	if n <= 3:
		return maxi(1, n)
	var best := 1
	var gain := 0.0
	for c in range(2, n + 1):
		var r := ceili(float(n) / c)
		if c * r - n >= c:
			continue
		var side := minf(size.x / c, _room() / r)
		if side > gain + 0.5:
			gain = side
			best = c
	return best


func _room() -> float:
	return _fold - 58.0 * _unit


func _wide() -> bool:
	return size.x > size.y * 1.3


func _place() -> void:
	if _type == null or size.x < 8.0 or size.y < 8.0:
		return
	super()
	_unit = clampf(size.x / 720.0 if _wide() else size.x / 556.0, 0.6, 1.5)
	_fold = roundf(size.y - 142.0 * _unit)
	_sheet.position = Vector2(0, _fold)
	_sheet.size = Vector2(size.x, size.y - _fold)
	for one: Control in [self, _sheet, _wear]:
		(one.material as ShaderMaterial).set_shader_parameter(&"fold", _fold)
	(_sheet.material as ShaderMaterial).set_shader_parameter(&"origin", _sheet.position)
	for i in _faces.size():
		var box := _cell(i)
		# O busto acaba onde o nome começa: a tinta clara do ombro não pode cobrir a letra clara.
		var tall := box.size.y - 30.0 * _unit
		# Numa fileira só, os ombros se cobrem, como numa foto de elenco.
		var side := minf(box.size.x * (1.16 if _columns() < people.size() else 1.5), tall)
		_faces[i].size = Vector2(side, side).round()
		_faces[i].position = Vector2(box.get_center().x - side * 0.5, box.position.y + tall - side).round()
	_type.queue_redraw()


func _cell(i: int) -> Rect2:
	var cols := _columns()
	var rows := ceili(float(people.size()) / cols)
	var in_row := cols if i / cols < rows - 1 or people.size() % cols == 0 else people.size() % cols
	var w := (size.x - 20.0 * _unit) / cols
	var h := _room() / rows
	var left := (size.x - w * in_row) * 0.5
	return Rect2(left + w * (i % cols), 50.0 * _unit + h * (i / cols), w, h)


func _draw_back() -> void:
	pass


func _draw_type() -> void:
	var on: Color = _inks["on"]
	var u := _unit
	var pad := 20.0 * u
	var room := size.x - pad * 2.0
	_line(Rect2(pad, 13.0 * u, room * 0.62, 34.0 * u), date, 38.0, on, 96.0)
	_line(Rect2(pad + room * 0.62, 13.0 * u, room * 0.38, 34.0 * u), tag, 26.0, on, 82.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in people.size():
		var box := _cell(i)
		var name_ := (people[i] as Fighter).short_name().to_upper()
		var line := Rect2(box.position.x + 4.0, box.end.y - 27.0 * u, box.size.x - 8.0, 24.0 * u)
		var ink := on
		if people[i] == star:
			var wide := PosterLabel.span(name_, roundi(23.0 * u), line.size.x, 84.0) + 14.0 * u
			TapeBox.paint(_type.get_canvas_item(), Rect2(line.get_center().x - wide * 0.5, line.position.y, wide, line.size.y), UIColors.L_RED, 4.0 * u)
			ink = Color.WHITE
		_line(line, name_, 23.0, ink, 84.0, HORIZONTAL_ALIGNMENT_CENTER)
	_line(Rect2(pad, _fold + 8.0 * u, room, 90.0 * u), title, 112.0, INK, 122.0)
	_line(Rect2(pad, _fold + 102.0 * u, room, 26.0 * u), foot, 27.0, _inks["second"], 82.0)
