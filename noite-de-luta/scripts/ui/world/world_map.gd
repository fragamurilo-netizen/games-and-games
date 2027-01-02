class_name WorldMap
extends Control
## O mapa-múndi impresso: arrasta, aproxima e toca. Cada cidade mostra só o que interessa a quem olha: a fita vermelha é a casa
## do jogador, o ingresso é uma noite marcada, o carimbo é o que ele já viveu ali. De longe aparece o que pesa mais; de perto,
## tudo.

signal picked(place: WorldPlaces.Place)
signal moved
## O país tocado, longe de qualquer cidade (só no modo presidente).
signal land(nation: String)

const SHADER := preload("res://scripts/ui/world/mundo.gdshader")
const MAPA := preload("res://assets/ui/mundo/mapa.webp")
## O pedaço mais perto que se vê: uns 9 graus de longitude na tela.
const PERTO := 0.025

var places: Array[WorldPlaces.Place] = []
var world: GameWorld
## Centro do que se vê (unidades de Atlas) e quantas larguras de mundo cabem na tela.
var center := Vector2(0.38, 0.2)
var span := 0.5
var chosen: WorldPlaces.Place
## A parte da tela que vale para a câmera (0 a 1): o resto fica debaixo de um cartaz ou de uma folha.
var view := Rect2(0, 0, 1, 1):
	set(v):
		view = v
		_place()
## Só a casa e as cidades com nome: na viagem da semana quem fala é o cartaz.
var quiet := false
## Sem dedo: serve de capa (a Agenda) ou é levado pela viagem da semana.
var still := false
var torn := Vector4(0, 7, 0, 9)
var ties: Array = []
var _sheet: ColorRect
var _mat: ShaderMaterial
var _marks: Marks
var _touch := {}
var _drag := false
var _from := Vector2.ZERO
var _speed := Vector2.ZERO
var _tween: Tween

var _untouched := false
func _init() -> void:
	clip_contents = true
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"mapa", MAPA)
	_mat.set_shader_parameter(&"paper", FightPoster.PAPER)
	_mat.set_shader_parameter(&"ink", FightPoster.INK)
	_sheet = ColorRect.new()
	_sheet.material = _mat
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	_marks = Marks.new()
	_marks.map = self
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_marks)
	resized.connect(_place)
	set_process(false)


func setup(w: GameWorld, list: Array[WorldPlaces.Place]) -> WorldMap:
	world = w
	places = list
	places.sort_custom(func(a: WorldPlaces.Place, b: WorldPlaces.Place) -> bool: return a.weight() > b.weight())
	_marks.restock()
	_people()
	_place()
	return self


## A tinta da popularidade da liga sobre os países.
func _people() -> void:
	if not world.is_president():
		return
	Publico.abre(world)
	var table := Image.create_empty(256, 1, false, Image.FORMAT_R8)
	var codes := Atlas.paises()
	for i in codes.size():
		table.set_pixel(i, 0, Color(clampf((Publico.valor(world, codes[i]) - 8.0) / 84.0, 0.0, 1.0), 0, 0))
	_mat.set_shader_parameter(&"paises", load(Atlas.PAISES))
	_mat.set_shader_parameter(&"tinta", ImageTexture.create_from_image(table))
	_mat.set_shader_parameter(&"cor", ink_of(world))
	_mat.set_shader_parameter(&"povo", 1.0)


## A segunda tinta da liga; sem cor própria que apareça no papel, o vermelho.
static func ink_of(w: GameWorld) -> Color:
	var c: Color = FightPoster.inks(OrgLook.of(OrgLook.top_ident(w))).second
	return c if c != FightPoster.INK else UIColors.L_RED


## Abre com a próxima noite da casa e a casa na mesma vista, assim que houver tamanho. `first` ganha quando não cabe tudo.
func open_on(first: WorldPlaces.Place) -> WorldMap:
	var near: Array = [first] if first != null else []
	near.append_array(places.filter(func(p: WorldPlaces.Place) -> bool: return p.home and p != first))
	chosen = first
	_untouched = true
	var seat := func() -> void:
		# Enquanto ninguém mexe, a vista se refaz a cada tamanho: a primeira medida da coluna pode ser uma tirinha.
		if size.x > 8.0 and _untouched:
			var at := fit(near, 0.24, 1.5)
			jump(at[0], at[1])
			_untouched = true
	resized.connect(seat)
	seat.call()
	return self


## Abre num ponto, com a vista pedida, assim que houver tamanho.
func open_at(at: Vector2, wide: float) -> WorldMap:
	_untouched = true
	var seat := func() -> void:
		if size.x > 8.0 and _untouched:
			jump(at, wide)
			_untouched = true
	resized.connect(seat)
	seat.call()
	return self


## O mapa como capa de outra tela: parado, e o toque abre o mapa inteiro.
static func cover(w: GameWorld, tall: float) -> WorldMap:
	var all := WorldPlaces.all(w)
	var m := WorldMap.new()
	m.still = true
	m.setup(w, all)
	m.ties = ties_of(w, all)
	m.custom_minimum_size.y = tall
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.open_on(WorldPlaces.first(all))
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "CoverOverlay"
	tap.accessibility_name = I18n.t("Mapa do mundo")
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func() -> void:
		Sfx.click()
		UIManager.push("mapa"))
	m.add_child(tap)
	return m


# --- Câmera ------------------------------------------------------------------------------------

## O mais longe que se vê: o papel sempre cheio de mapa, nunca mais largo que o mundo.
func _widest() -> float:
	return minf(1.0, Atlas.altura() * size.x / maxf(1.0, size.y * view.size.y))


func _place() -> void:
	if size.x < 8.0:
		return
	span = clampf(span, PERTO, _widest())
	var tall := span * size.y / size.x
	var all := Atlas.altura()
	var half := tall * view.size.y * 0.5
	center.y = all * 0.5 if half * 2.0 >= all else clampf(center.y, half, all - half)
	center.x = fposmod(center.x, 1.0)
	_mat.set_shader_parameter(&"extent", size)
	_mat.set_shader_parameter(&"canto", center - Vector2(span, tall) * view.get_center())
	_mat.set_shader_parameter(&"vao", span)
	_mat.set_shader_parameter(&"torn", torn)
	_marks.lay()
	moved.emit()


func px(at: Vector2) -> Vector2:
	var d := at - center
	d.x -= roundf(d.x)
	return size * view.get_center() + d * size.x / span


func world_at(p: Vector2) -> Vector2:
	return center + (p - size * view.get_center()) * span / size.x


## Encaixa os lugares pedidos na tela, com folga. Devolve [centro, vão].
func fit(list: Array, least := 0.16, pad := 1.35) -> Array:
	if list.is_empty():
		return [center, span]
	var first: Vector2 = (list[0] as WorldPlaces.Place).at if list[0] is WorldPlaces.Place else list[0]
	var box := Rect2(first, Vector2.ZERO)
	for it: Variant in list:
		var p: Vector2 = (it as WorldPlaces.Place).at if it is WorldPlaces.Place else it
		p.x -= roundf(p.x - first.x)
		box = box.expand(p)
	var need := maxf(box.size.x / view.size.x, box.size.y * size.x / maxf(1.0, size.y * view.size.y))
	var wide := clampf(maxf(need * pad, least), PERTO, _widest())
	# Longe demais para caber tudo: o primeiro da lista fica sempre na tela.
	return [first + (box.get_center() - first).limit_length(wide * 0.28), wide]


func jump(to: Vector2, wide: float) -> void:
	_stop()
	center = to
	span = wide
	_place()


func fly(to: Vector2, wide: float, secs := 0.6) -> Tween:
	_stop()
	if not Anim.on() or not is_inside_tree():
		jump(to, wide)
		return null
	var a := center
	var sa := span
	to.x = a.x + (to.x - a.x) - roundf(to.x - a.x)
	# De longe a longe a câmera sobe no meio do caminho, como quem vê o avião passar.
	var far := clampf(a.distance_to(to) / maxf(0.02, maxf(sa, wide)), 0.0, 3.0)
	_tween = create_tween()
	_tween.tween_method(func(t: float) -> void:
		center = a.lerp(to, t)
		span = exp(lerpf(log(sa), log(wide), t)) * (1.0 + 0.55 * far * sin(t * PI))
		_place(), 0.0, 1.0, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return _tween


func _stop() -> void:
	_untouched = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_speed = Vector2.ZERO
	set_process(false)


func _zoom(k: float, at: Vector2) -> void:
	_stop()
	var before := world_at(at)
	span = clampf(span * k, PERTO, _widest())
	center += before - world_at(at)
	_place()


func _process(delta: float) -> void:
	_speed *= exp(-5.0 * delta)
	center -= _speed * delta * span / size.x
	_place()
	if _speed.length() < 8.0:
		set_process(false)


func _gui_input(e: InputEvent) -> void:
	if still:
		return
	if e is InputEventMagnifyGesture:
		_zoom(1.0 / maxf(0.2, e.factor), e.position)
		accept_event()
	elif e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
		else:
			_touch.erase(e.index)
	elif e is InputEventScreenDrag:
		if _touch.size() == 2 and _touch.has(e.index):
			var ids := _touch.keys()
			var a: Vector2 = _touch[ids[0]]
			var b: Vector2 = _touch[ids[1]]
			_touch[e.index] = e.position
			var c: Vector2 = _touch[ids[0]]
			var d: Vector2 = _touch[ids[1]]
			_drag = true
			_zoom(maxf(1.0, a.distance_to(b)) / maxf(1.0, c.distance_to(d)), (c + d) * 0.5)
			center -= ((c + d) - (a + b)) * 0.5 * span / size.x
			_place()
			accept_event()
		else:
			_touch[e.index] = e.position
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(0.86, e.position)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1.0 / 0.86, e.position)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_stop()
				_drag = false
				_from = e.position
				if e.double_click:
					_zoom(0.5, e.position)
					_drag = true
			elif not _drag:
				_tap(e.position)
			elif _speed.length() > 60.0:
				set_process(true)
			accept_event()
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and _touch.size() < 2:
		if not _drag and e.position.distance_to(_from) < 9.0:
			return
		_drag = true
		center -= e.relative * span / size.x
		_speed = e.velocity.limit_length(2600.0)
		_place()
		accept_event()


func _tap(at: Vector2) -> void:
	var p := _marks.hit(at)
	if p != null:
		choose(p)
	elif world != null and world.is_president():
		var nation := Atlas.pais_em(world_at(at))
		if nation != "":
			chosen = null
			_marks.queue_redraw()
			Sfx.click()
			land.emit(nation)


func choose(p: WorldPlaces.Place) -> void:
	chosen = p
	_marks.queue_redraw()
	if p != null:
		Sfx.click()
		picked.emit(p)


## O que vai por cima do papel. Quem pesa mais ocupa o lugar primeiro; quem não cabe vira ponto.
class Marks extends Control:
	const ALTO := 40.0
	var map: WorldMap
	## [retângulo, lugar, tipo (0 casa, 1 ingresso, 2 carimbo), ponto]
	var _spots: Array = []
	var _dots: Array = []
	var _taken: Array[Rect2] = []
	var _inks := {}
	## Por cidade: [o nome da noite, quem aparece].
	var _heads := {}
	var _faces := {}

	func restock() -> void:
		_inks.clear()
		_heads.clear()
		for k: String in _faces:
			(_faces[k] as Node).queue_free()
		_faces.clear()

	func hit(at: Vector2) -> WorldPlaces.Place:
		for s: Array in _spots:
			if (s[0] as Rect2).grow(6.0).has_point(at):
				return s[1]
		var best: WorldPlaces.Place = null
		var near := 30.0
		for d: Array in _dots:
			var far := (d[1] as Vector2).distance_to(at)
			if far < near:
				near = far
				best = d[0]
		return best

	## De longe, só o que tem noite, história ou é a casa. As academias aparecem de perto.
	func _shown(p: WorldPlaces.Place) -> bool:
		return p.home or not p.nights.is_empty() or not p.past.is_empty() or map.span < 0.14

	func _ink(ev: FightEvent) -> Color:
		if not _inks.has(ev.id):
			_inks[ev.id] = FightPoster.inks(OrgLook.of_event(map.world, ev)).get("block", FightPoster.INK)
		return _inks[ev.id]

	## Quem sai no ingresso: na noite da casa, o atleta dela; nas outras, a luta que vende a noite.
	func _head_of(p: WorldPlaces.Place) -> Array:
		var k := p.key()
		if not _heads.has(k):
			_heads[k] = WorldMap.head_of(map.world, p.next())
		return _heads[k]

	func lay() -> void:
		_spots.clear()
		_dots.clear()
		_taken.clear()
		if map.world == null or size.x < 8.0:
			return
		var seen := {}
		var view := Rect2(Vector2(-30, -30), size + Vector2(60, 60))
		for p in map.places:
			if not _shown(p):
				continue
			var at := map.px(p.at)
			if not view.has_point(at):
				continue
			if p.home:
				_seat_home(p, at)
			if map.quiet:
				if not p.nights.is_empty():
					_dots.append([p, at])
				continue
			if not p.mine.is_empty() or _big(p):
				if _seat_ticket(p, at):
					seen[p.key()] = true
				elif not p.home:
					_dots.append([p, at])
			elif p.home:
				pass
			elif int(p.past.get("n", 0)) > 0 and _seat_stamp(p, at):
				pass
			else:
				_dots.append([p, at])
		for k: String in _faces:
			(_faces[k] as Control).visible = seen.has(k)
		queue_redraw()

	func _big(p: WorldPlaces.Place) -> bool:
		return not p.nights.is_empty() and (map.span < 0.22 or p.nights.any(func(e: FightEvent) -> bool: return e.tier == 2))

	func _free(r: Rect2) -> bool:
		for t in _taken:
			if t.intersects(r):
				return false
		return true

	func _take(box: Rect2, p: WorldPlaces.Place, kind: int, at: Vector2) -> void:
		_taken.append(box)
		_spots.append([box, p, kind, at])

	func _inside(box: Rect2) -> Rect2:
		box.position = box.position.clamp(Vector2(5, 9), (size - box.size - Vector2(5, 9)).max(Vector2(5, 9)))
		return box

	func _seat_home(p: WorldPlaces.Place, at: Vector2) -> void:
		var wide := clampf(PosterLabel.span(_casa(), 21, 190.0, 92.0) + 26.0, 54.0, 216.0)
		var box := _inside(Rect2(at + Vector2(-wide * 0.5, 9.0), Vector2(wide, 27.0)))
		_take(box, p, 0, at)

	func _casa() -> String:
		return map.world.user_team().name.to_upper()

	func _seat_ticket(p: WorldPlaces.Place, at: Vector2) -> bool:
		var head := _head_of(p)
		var ours := not p.mine.is_empty()
		var who: Fighter = head[1] if ours else null
		var wide := ALTO + (ALTO if who != null else 0.0) + maxf(66.0, PosterLabel.span(head[0], 20, 140.0, 96.0)) + 16.0
		var shape := Vector2(wide, ALTO)
		for off: Vector2 in [Vector2(-wide * 0.5, -ALTO - 13.0), Vector2(13.0, -ALTO * 0.5), Vector2(-wide - 13.0, -ALTO * 0.5), Vector2(-wide * 0.5, 13.0), Vector2(13.0, -ALTO - 13.0), Vector2(-wide - 13.0, 13.0)]:
			var box := Rect2(at + off, shape)
			var held := _inside(box)
			# Encostado na borda, o ingresso desliza um pouco para dentro; longe demais do ponto, não vale.
			if held.position.distance_to(box.position) > (110.0 if ours else 30.0) or not _free(held.grow(2.0)) or held.has_point(at):
				continue
			_take(held, p, 1, at)
			if who != null:
				_seat_face(p.key(), who, held)
			return true
		return false

	func _seat_face(k: String, f: Fighter, box: Rect2) -> void:
		var face: Portrait = _faces.get(k)
		if face == null:
			face = Portrait.new()
			face.cutout = true
			face.inked = true
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.setup(Portraits.spec_of(map.world, f), 128)
			face.custom_minimum_size = Vector2.ZERO
			add_child(face)
			_faces[k] = face
		face.size = Vector2(ALTO, ALTO) * 1.22
		face.position = Vector2(box.position.x + ALTO - 2.0, box.end.y - face.size.y)

	func _seat_stamp(p: WorldPlaces.Place, at: Vector2) -> bool:
		var r := 17.0 + minf(9.0, float(p.past.get("n", 1)) * 1.2)
		var box := Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)
		if not _free(box):
			return false
		_take(box, p, 2, at)
		return true

	func _draw() -> void:
		# A primeira medida da coluna pode ser uma tirinha, menor que a beira rasgada.
		if map.world == null or minf(size.x, size.y) < 24.0:
			return
		for t: Array in map.ties:
			_tie(t[0], t[1], float(t[2]) if t.size() > 2 else 1.0)
		var said: Array[Rect2] = _taken.duplicate()
		for d: Array in _dots:
			var p: WorldPlaces.Place = d[0]
			# Na beira rasgada do papel não cabe tinta.
			if not Rect2(Vector2.ZERO, size).grow(-11.0).has_point(d[1]):
				continue
			var night := not p.nights.is_empty()
			draw_circle(d[1], 6.0 if night else 4.1, Color(FightPoster.PAPER, 0.9))
			draw_circle(d[1], 4.5 if night else 2.6, _ink(p.nights[0]) if night else FightPoster.INK)
			if map.quiet:
				_sign(p, d[1], said)
			elif map.span < 0.09 and (night or p.gyms.size() > 1):
				_name(p, d[1], said)
		if map.chosen != null:
			draw_arc(map.px(map.chosen.at), 12.0, 0.0, TAU, 40, FightPoster.INK, 2.5, true)
		for s: Array in _spots:
			if int(s[2]) == 2:
				_stamp(s[1], s[3], s[0])
		for s: Array in _spots:
			if int(s[2]) == 1:
				_ticket(s[1], s[3], s[0])
		for s: Array in _spots:
			if int(s[2]) == 0:
				_home(s[3], s[0])

	## Fita vermelha com o nome da casa: é onde se está.
	func _home(at: Vector2, box: Rect2) -> void:
		draw_circle(at, 7.5, FightPoster.PAPER)
		draw_circle(at, 5.5, UIColors.L_RED)
		TapeBox.paint(get_canvas_item(), box, UIColors.L_RED, 5.0, 0.0, 0.0, true)
		PosterLabel.print_line(self, Rect2(box.position + Vector2(13, 0), box.size - Vector2(26, 0)), _casa(), 21, Color.WHITE, 92.0, HORIZONTAL_ALIGNMENT_CENTER)

	## O ingresso da noite: o canhoto na cor da liga com o dia, quem luta e a cidade.
	func _ticket(p: WorldPlaces.Place, at: Vector2, box: Rect2) -> void:
		var ev := p.next()
		var ours := not p.mine.is_empty()
		var d := GameWorld.date_of(ev.week, ev.weekday())
		var ink := FightPoster.INK
		var band := _ink(ev)
		var high := box.size.y
		draw_line(at, at.clamp(box.position + Vector2(6, 2), box.end - Vector2(6, 2)), ink, 2.0, true)
		draw_circle(at, 5.0, FightPoster.PAPER)
		draw_circle(at, 3.6, ink)
		draw_rect(Rect2(box.position + Vector2(2, 3), box.size), Color(0, 0, 0, 0.28))
		draw_rect(box, FightPoster.PAPER.lightened(0.28))
		var stub := Rect2(box.position, Vector2(high, high))
		draw_rect(stub, band)
		var tone := Color.WHITE if band.get_luminance() < 0.45 else ink
		PosterLabel.print_line(self, Rect2(stub.position + Vector2(3, 3), Vector2(high - 6.0, 20)), str(int(d.day)), 25, tone, 100.0, HORIZONTAL_ALIGNMENT_CENTER)
		PosterLabel.print_line(self, Rect2(stub.position + Vector2(3, 24), Vector2(high - 6.0, 12)), Fmt.month(int(d.month)).to_upper(), 14, tone, 100.0, HORIZONTAL_ALIGNMENT_CENTER)
		var from := high + 8.0 + (high if _faces.has(p.key()) else 0.0)
		var room := Rect2(box.position + Vector2(from, 3), Vector2(box.size.x - from - 7.0, 20))
		PosterLabel.print_line(self, room, _head_of(p)[0], 20, ink, 96.0)
		_small(Atlas.nome(p.city), room.position + Vector2(0, 32.0), 14, Color(ink, 0.8), room.size.x)
		if ours:
			TapeBox.paint(get_canvas_item(), Rect2(box.position + Vector2(0, high - 1.0), Vector2(box.size.x, 5.0)), UIColors.L_RED, 2.0, 0.0, 0.0, false)

	## O carimbo do que já aconteceu ali: vitórias e derrotas da casa, torto, com a tinta gasta pelo tempo.
	func _stamp(p: WorldPlaces.Place, at: Vector2, box: Rect2) -> void:
		var won := int(p.past.get("v", 0))
		var lost := int(p.past.get("d", 0))
		var r := box.size.x * 0.5
		var old := clampf(1.0 - float(map.world.week - int(p.past.get("last", 0))) / 260.0, 0.35, 1.0)
		var tint := Color(Color("#12613F") if won > lost else FightPoster.INK, 0.9 * old)
		draw_set_transform(at, deg_to_rad(-14.0 + float(absi(hash(p.key())) % 28)))
		draw_circle(Vector2.ZERO, r, Color(FightPoster.PAPER, 0.72))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 44, tint, 2.6, true)
		draw_arc(Vector2.ZERO, r - 4.5, 0.0, TAU, 40, Color(tint, tint.a * 0.7), 1.0, true)
		PosterLabel.print_line(self, Rect2(-r + 5.0, -10.0, r * 2.0 - 10.0, 20.0), "%d-%d" % [won, lost] if won + lost > 0 else str(int(p.past.get("n", 1))), int(r * 1.05), tint, 90.0, HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(Vector2.ZERO)

	func _name(p: WorldPlaces.Place, at: Vector2, said: Array[Rect2]) -> void:
		var wide := minf(150.0, Fonts.cut(640.0, 88.0).get_string_size(Atlas.nome(p.city), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		var box := Rect2(at + Vector2(9, -10), Vector2(wide, 20))
		for t in said:
			if t.intersects(box):
				return
		said.append(box)
		_small(Atlas.nome(p.city), at + Vector2(9, 6), 16, Color(FightPoster.INK, 0.9), wide + 2.0)

	## Na viagem, a cidade em letra de cartaz ao lado do ponto.
	func _sign(p: WorldPlaces.Place, at: Vector2, said: Array[Rect2]) -> void:
		var words := Atlas.nome(p.city).to_upper()
		var px := 27 if p == map.chosen else 21
		var wide := PosterLabel.span(words, px, 260.0, 96.0)
		for off: Vector2 in [Vector2(14, -px * 0.5), Vector2(-wide - 14.0, -px * 0.5), Vector2(-wide * 0.5, 14), Vector2(-wide * 0.5, -px - 14.0)]:
			var box := Rect2(at + off, Vector2(wide, px))
			if (box.position.x > 4.0 and box.end.x < size.x - 4.0 or p != map.chosen) and not said.any(func(t: Rect2) -> bool: return t.intersects(box)):
				said.append(box)
				draw_rect(box.grow_individual(6, 3, 6, 3), Color(FightPoster.PAPER, 0.78))
				PosterLabel.print_line(self, box, words, px, FightPoster.INK, 96.0)
				return

	func _small(words: String, at: Vector2, px: int, tint: Color, room: float) -> void:
		var font := Fonts.cut(640.0, 88.0)
		if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			font = Fonts.cut(640.0, 66.0)
		draw_string(font, at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, room + 2.0, px, tint)

	## O caminho do avião da casa até a noite, pontilhado.
	func _tie(a: Vector2, b: Vector2, k: float) -> void:
		var line := Atlas.rota(a, b)
		# Sobre a tinta da popularidade o pontilhado vermelho some.
		var tint := Color(FightPoster.INK, 0.85) if map.world.is_president() else Color(UIColors.L_RED, 0.9)
		var walked := 0.0
		var total := 0.0
		var pts := PackedVector2Array([map.px(line[0])])
		for i in range(1, line.size()):
			var step := line[i] - line[i - 1]
			step.x -= roundf(step.x)
			pts.append(pts[i - 1] + step * size.x / map.span)
			total += pts[i - 1].distance_to(pts[i])
		for i in range(1, pts.size()):
			var n := maxi(1, int(pts[i - 1].distance_to(pts[i]) / 4.0))
			for j in n:
				walked += pts[i - 1].distance_to(pts[i]) / n
				if walked > total * k:
					return
				if fmod(walked, 13.0) < 7.5:
					draw_circle(pts[i - 1].lerp(pts[i], float(j) / n), 1.5, tint)


## Os voos da casa até as noites em que ela luta.
static func ties_of(w: GameWorld, list: Array[WorldPlaces.Place]) -> Array:
	var out: Array = []
	var t := w.user_team()
	if t == null or t.city == "":
		return out
	var home := Atlas.graus(t.city, t.nation)
	for p in list:
		if not p.mine.is_empty() and not p.home:
			out.append([home, Atlas.graus(p.city, p.nation)])
	return out


## O que se lê no ingresso de uma noite e quem aparece nele: [texto, atleta].
static func head_of(w: GameWorld, ev: FightEvent) -> Array:
	var b := WorldCity.star(w, ev)
	if b == null:
		return [short_name(w, ev), null]
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if w.is_user_fighter(fb) and not w.is_user_fighter(fa):
		var hold := fa
		fa = fb
		fb = hold
	var name_ := short_name(w, ev)
	var own := w.is_user_fighter(fa)
	# O evento numerado vale pelo número; os outros, por quem luta.
	if not own and name_.length() > 0 and name_.right(1).is_valid_int():
		return [name_, fa]
	return ["%s × %s" % [fa.short_name().to_upper(), fb.short_name().to_upper()], fa]


## O nome do evento curto, do jeito que se diz: "UFC 341", "LFA 212".
static func short_name(w: GameWorld, ev: FightEvent) -> String:
	return RealOrgs.title_of(w, ev, false).get_slice(" · ", 0).get_slice(":", 0).to_upper()
