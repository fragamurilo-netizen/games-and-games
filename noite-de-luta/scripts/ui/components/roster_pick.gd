class_name RosterPick
extends TapedButton
## O elenco de um lado da seleção de lutador. Com largura de sobra é uma lista, como o programa da noite: número,
## rosto e nome. Em pé, no celular, são fileiras de rostos com o nome embaixo. Os quadros são poucos e reaproveitados,
## então um elenco de cem nomes custa o mesmo que um de dez.
## Gira com direcional, teclado, roda do mouse, dedo ou toque.

signal picked(index: int)
signal confirmed
## Esquerda e direita (−1 ou 1) na lista: a tela decide o que troca.
signal stepped(direction: int)

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const FACE_TEXT := 25.0
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")

## 1 é a lista; mais que isso, a parede de rostos.
var cols := 1:
	set(v):
		if cols != v:
			cols = v
			_rebuild.call_deferred()
var index := 0
## A escolha já foi confirmada: o direcional não gira mais.
var locked := false:
	set(v):
		locked = v
		queue_redraw()
## O lado da vez: a fita da escolha é vermelha. No outro lado ela é branca.
var active := true:
	set(v):
		if active != v:
			active = v
			queue_redraw()
var _list: Array = []
var _names: PackedStringArray = []
var _world_of := Callable()
var _off := 0.0
var _goal := -1.0
var _speed := 0.0
var _faces: Array[Portrait] = []
var _held := PackedInt32Array()
## Rostos que ainda não estão à vista e podem ser os próximos: [mundo, atleta, lado]. Saem aos poucos,
## com a lista parada: quem foi escolhido e quem está à vista passam na frente.
var _ahead: Array = []
var _press := Vector2(-1, -1)
var _from := 0.0
var _moved := false


func _init() -> void:
	super()
	clip_contents = true
	size_flags_horizontal = Control.SIZE_FILL
	resized.connect(_rebuild)
	mouse_exited.connect(queue_redraw)
	pressed.connect(func():
		# O A do controle e o Enter chegam por aqui; dedo e mouse são tratados em `_gui_input`.
		if _press.x < 0.0:
			confirmed.emit())
	ready.connect(set_process.bind(false))


## `world_of(f)` devolve o mundo de onde o rosto deve ser lido.
func fill(list: Array, at: int, world_of: Callable) -> void:
	_list = list
	_world_of = world_of
	index = clampi(at, 0, maxi(0, list.size() - 1))
	# Dois Nurmagomedov no mesmo elenco: a inicial separa um do outro.
	var seen := {}
	for f: Fighter in list:
		seen[f.short_name()] = int(seen.get(f.short_name(), 0)) + 1
	_names.clear()
	for f: Fighter in list:
		var last := f.short_name()
		_names.append(("%s. %s" % [f.first.left(1), last] if int(seen[last]) > 1 and f.first != "" else last).to_upper())
	_held.fill(-1)
	_goal = -1.0
	_speed = 0.0
	_off = _shown(index, _off if cols > 1 else 0.0)
	_place()
	_tell()
	_ahead.clear()
	var seen_to := (int(_off / _cell().y) * cols + _faces.size()) if size.y > 8.0 else 0
	var pair := func(f: Fighter) -> Array: return [world_of.call(f), f]
	if cols == 1:
		# Na lista o rosto é menor que o do cartaz, que precisa do dele pronto para trocar na hora.
		prepare(list.slice(maxi(0, seen_to - _faces.size()), seen_to).map(pair), MatchPoster.BUST)
	prepare(list.slice(seen_to, seen_to + _faces.size()).map(pair), int(_face_side()))


## Pede estes rostos, [mundo, atleta], depois dos que estão à vista.
func prepare(people: Array, px := 0) -> void:
	for one: Array in people:
		_ahead.append([one[0], one[1], px if px > 0 else int(_face_side())])
	if not _ahead.is_empty():
		set_process(true)


func go(at: int) -> void:
	var target := clampi(at, 0, maxi(0, _list.size() - 1))
	if target == index or _list.is_empty():
		return
	index = target
	_speed = 0.0
	_goal = _shown(index, _off)
	if not Anim.on():
		_off = _goal
	set_process(true)
	_tell()
	queue_redraw()
	picked.emit(index)


func step(d: int) -> bool:
	if locked or index + d < 0 or index + d >= _list.size():
		return false
	Sfx.play("tab", -9.0)
	go(index + d)
	return true


func _tell() -> void:
	accessibility_name = (_list[index] as Fighter).display_name() if index < _list.size() else ""


## Chamado pelo controle. Na lista, cima e baixo giram e os lados trocam de organização; na parede, os quatro lados andam.
func pad_move(side: int) -> bool:
	if locked:
		return false
	match side:
		SIDE_TOP: return step(-cols)
		SIDE_BOTTOM: return step(cols) or (cols > 1 and index / cols < (_list.size() - 1) / cols and step(_list.size() - 1 - index))
		SIDE_LEFT:
			if cols > 1:
				return step(-1)
			stepped.emit(-1)
		SIDE_RIGHT:
			if cols > 1:
				return step(1)
			stepped.emit(1)
	return true


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		var side := -1
		for entry: Array in [[&"ui_up", SIDE_TOP], [&"ui_down", SIDE_BOTTOM], [&"ui_left", SIDE_LEFT], [&"ui_right", SIDE_RIGHT]]:
			if ev.is_action(entry[0]):
				side = entry[1]
		if side >= 0 and pad_move(side):
			accept_event()
		return
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					var from := _goal if _goal >= 0.0 else _off
					_goal = clampf(from + _cell().y * (-2.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 2.0), 0.0, _most())
					set_process(true)
				accept_event()
			MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_press = ev.position
					_from = _off
					_moved = false
					_speed = 0.0
					_goal = -1.0
				elif _press.x >= 0.0:
					var at := _press
					# O `pressed` do botão sai depois deste evento e não pode valer como confirmação.
					set_deferred(&"_press", Vector2(-1, -1))
					if _moved:
						set_process(true)
					else:
						_tap(at)
				accept_event()
	elif ev is InputEventMouseMotion:
		if _press.x < 0.0:
			queue_redraw()
			return
		var travel: float = ev.position.y - _press.y
		if absf(travel) > 12.0:
			_moved = true
		if _moved:
			_off = clampf(_from - travel, 0.0, _most())
			_speed = -ev.velocity.y
			_place()
		accept_event()


func _tap(at: Vector2) -> void:
	var item := _item_at(at)
	if item < 0:
		return
	if locked:
		confirmed.emit()
	if item != index:
		Sfx.play("tab", -9.0)
		go(item)
	elif not has_focus():
		picked.emit(index)
	grab_focus()


func _item_at(at: Vector2) -> int:
	var cell := _cell()
	var item := int((at.y + _off) / cell.y) * cols + clampi(int(at.x / cell.x), 0, cols - 1)
	return item if at.y >= 0.0 and item < _list.size() else -1


func _process(delta: float) -> void:
	if _press.x >= 0.0 and _moved:
		return
	if _goal >= 0.0:
		_off = lerpf(_off, _goal, 1.0 - exp(-delta * 18.0))
		if absf(_off - _goal) < 0.6:
			_off = _goal
			_goal = -1.0
	elif absf(_speed) > 12.0:
		_off = clampf(_off + _speed * delta, 0.0, _most())
		_speed = 0.0 if _off <= 0.0 or _off >= _most() else _speed * exp(-delta * 4.0)
	else:
		_speed = 0.0
		if not _ahead.is_empty() and Portraits.pending() < (1 if Figure.busy() else 4):
			var next: Array = _ahead.pop_front()
			Portraits.want(Portraits.spec_of(next[0], next[1]), int(next[2]))
		if _ahead.is_empty():
			set_process(false)
		return
	_place()


func _cell() -> Vector2:
	if cols == 1:
		return Vector2(size.x, 62.0 if size.y > 420.0 else 56.0)
	var w := size.x / cols
	return Vector2(w, w * 0.94 + FACE_TEXT)


func _rows() -> int:
	return ceili(_list.size() / float(cols))


func _most() -> float:
	return maxf(0.0, _rows() * _cell().y - size.y)


## A rolagem que deixa o atleta à vista, mexendo o mínimo a partir de `now`, com uma linha de folga.
func _shown(item: int, now: float) -> float:
	var h := _cell().y
	var top := int(item / float(cols)) * h
	var slack := h if size.y > h * 3.0 else 0.0
	return clampf(clampf(now, top + h + slack - size.y, top - slack), 0.0, _most())


func _rebuild() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	for p in _faces:
		p.queue_free()
	_faces.clear()
	var cell := _cell()
	var side := _face_side()
	for i in (ceili(size.y / cell.y) + 1) * cols:
		var p := Portrait.new()
		p.cutout = true
		p.zoom = 1.18
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.setup({}, int(side))
		add_child(p)
		_faces.append(p)
	_held.resize(_faces.size())
	_held.fill(-1)
	_off = _shown(index, _off)
	_place()


func _face_side() -> float:
	var cell := _cell()
	return cell.y if cols == 1 else minf(cell.x - 4.0, cell.y - FACE_TEXT)


func _place() -> void:
	queue_redraw()
	if _faces.is_empty():
		return
	var cell := _cell()
	var side := _face_side()
	var first := int(_off / cell.y) * cols
	for k in _faces.size():
		var item := first + k
		var slot := posmod(item, _faces.size())
		var p := _faces[slot]
		p.visible = item < _list.size()
		if not p.visible:
			continue
		if _held[slot] != item:
			_held[slot] = item
			var f: Fighter = _list[item]
			p.setup(Portraits.spec_of(_world_of.call(f), f), int(side))
			p.size = Vector2(side, side)
		var at := Vector2((item % cols) * cell.x, int(item / float(cols)) * cell.y - _off)
		p.position = (at + (Vector2(38, 0) if cols == 1 else Vector2((cell.x - side) * 0.5, 0))).round()


func _draw() -> void:
	if _list.is_empty() or size.x < 20.0:
		return
	var cell := _cell()
	var side := _face_side()
	var first := int(_off / cell.y) * cols
	var hover := _item_at(get_local_mouse_position()) if is_hovered() and _press.x < 0.0 and AppSettings.only_3d() else -1
	for item in range(first, mini(first + _faces.size(), _list.size())):
		var box := Rect2(Vector2((item % cols) * cell.x, int(item / float(cols)) * cell.y - _off), cell)
		var on := item == index
		var ink := UIColors.TEXT
		if cols == 1:
			var tape := box.grow_individual(0, -3, 0, -3)
			if on:
				var tint := UIColors.L_RED if active and not locked else UIColors.TEXT
				TapeBox.paint(get_canvas_item(), tape, tint, 7.0)
				ink = Color.WHITE if active and not locked else UIColors.BG
			elif item == hover:
				TapeBox.paint(get_canvas_item(), tape, HOVER, 7.0)
			var tag := Roster.tag(_list[item]).trim_prefix("#")
			if tag != "":
				write(tag, Rect2(box.position.x + 6, box.position.y, 30, cell.y), 21, 820.0, ink if on or tag != "C" else ChampBelt.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 84.0)
			var x := 38.0 + side + 8.0
			var mark := str((_list[item] as Fighter).level())
			write(mark, Rect2(box.end.x - 44, box.position.y, 34, cell.y), 18, 640.0, ink if on else UIColors.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 84.0)
			PosterLabel.print_line(self, Rect2(box.position + Vector2(x, 0), Vector2(box.size.x - x - 52.0, cell.y)), _names[item], 30, ink, 92.0)
			continue
		var plate := Rect2(box.position.x + 2, box.end.y - FACE_TEXT, cell.x - 4, FACE_TEXT - 3)
		if on:
			TapeBox.paint(get_canvas_item(), plate, UIColors.L_RED, 4.0, 0.0, 0.0, false)
			ink = Color.WHITE
		write(_names[item], plate.grow_individual(-4, 0, -4, 0), 17, 760.0, ink, HORIZONTAL_ALIGNMENT_CENTER, 80.0)
