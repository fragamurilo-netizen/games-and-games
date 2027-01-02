class_name SeatPoster
extends Control
## A casa da noite vista de cima, impressa em papel: o octógono no meio e uma cadeira para cada punhado de lugares.
## Vendida, ela sai em tinta cheia; vazia, só marca o papel. Trocar de cidade, de arena ou de preço enche e esvazia a
## arquibancada na hora, e a conta deixa de ser só um número.

const TIME := 0.45
## De dentro para fora, em fileiras: as cadeiras do piso, o vão da grade e cada lance de arquibancada com o corredor que
## vem depois dele. `cage` é o tamanho do octógono, `aisles` as escadas.
const HOUSES := {
	"ginasio": {"cage": 0.25, "floor": 2, "tiers": [[5, 0.0]], "aisles": 10},
	"arena": {"cage": 0.17, "floor": 4, "tiers": [[6, 1.5], [6, 0.0]], "aisles": 22},
	"estadio": {"cage": 0.11, "floor": 6, "tiers": [[6, 1.6], [4, 1.6], [5, 0.0]], "aisles": 30}}

var _city := ""
var _place := ""
var _date := ""
var _price := ""
var _crowd := 0
var _cap := 1
var _want := 0
var _kind := "arena"
var _second := Color("#B5100F")
var _plan: Plan
var _type: Control
var _tween: Tween
## O público que o número mostra enquanto a arquibancada enche.
var _count := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 420
	var m := ShaderMaterial.new()
	m.shader = FightPoster.SHEET
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"torn", Vector4(0, 8, 0, 11))
	material = m
	_plan = Plan.new()
	_plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plan)
	_type = Control.new()
	_type.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_type.draw.connect(_print)
	add_child(_type)
	resized.connect(func():
		m.set_shader_parameter(&"extent", size)
		_plan.position = Vector2(18, size.y * 0.275)
		_plan.size = Vector2(size.x - 36.0, size.y * 0.535)
		queue_redraw()
		_type.queue_redraw())


## `pr` é a conta da noite (`Org.projection`).
func set_night(w: GameWorld, ev: FightEvent, pr: Dictionary) -> SeatPoster:
	_second = FightPoster.inks(OrgLook.of_event(w, ev))["second"]
	_city = ev.city.to_upper()
	var home := Venue.place(w, ev)
	_place = home if home != "" else I18n.t(Venue.type_name(ev))
	_date = GameWorld.fight_date_text(ev.week, false, ev.weekday())
	_price = Fmt.money(float(pr.ticket))
	_crowd = int(pr.crowd)
	_cap = maxi(1, int(pr.capacity))
	_want = int(pr.demand)
	_kind = ev.venue if HOUSES.has(ev.venue) else "arena"
	accessibility_name = "%s, %s. %s %s" % [ev.city, _place, _said()[0], _said()[1]]
	_plan.second = _second
	_plan.house(_kind)
	var full := clampf(float(_crowd) / _cap, 0.0, 1.0)
	if _tween != null:
		_tween.kill()
	if not is_inside_tree() or AppSettings.reduce_motion or _count <= 0.0:
		_fill(full, _crowd)
		return self
	_tween = create_tween()
	_tween.set_parallel()
	_tween.tween_method(func(v: float): _fill(v, lerpf(0.0, _cap, v)), _plan.sold, full, TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(func(): _fill(full, _crowd))
	return self


func _fill(part: float, people: float) -> void:
	_plan.sold = part
	_count = maxf(1.0, people)
	_type.queue_redraw()


## O público e o que dizer dele.
func _said() -> Array:
	var part := float(_crowd) / _cap
	var head := I18n.t("de %s lugares") % Fmt.thousands(_cap)
	if _want > _cap * 1.12:
		return [head, I18n.t("%s ficam de fora") % Fmt.thousands(_want - _cap)]
	return [head, I18n.t("Casa cheia") if part >= 0.98 else (I18n.t("Bom público") if part >= 0.75 else (I18n.t("Lugares vazios") if part >= 0.55 else I18n.t("Casa vazia")))]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _print() -> void:
	if size.x < 80.0:
		return
	var pad := 20.0
	var room := size.x - pad * 2.0
	var ink := FightPoster.INK
	var big := size.y * 0.15
	_line(Rect2(pad, size.y * 0.045, room, big), _city, big * 1.28, ink, 118.0)
	var small := clampf(size.y * 0.048, 17.0, 34.0)
	var y := size.y * 0.215
	_line(Rect2(pad, y, room * 0.44, small), _place, small * 1.1, ink, 90.0)
	_line(Rect2(pad + room * 0.44, y, room * 0.56, small), "%s · %s" % [_date, _price], small * 1.1, _second, 90.0, HORIZONTAL_ALIGNMENT_RIGHT)
	# O número ocupa o pé inteiro; do outro lado, quantos cabem e o que dizer da casa.
	var said := _said()
	var foot := size.y * 0.1
	y = size.y * 0.838
	var wide := _line(Rect2(pad, y, room * 0.46, foot), Fmt.thousands(roundi(_count)), foot * 1.3, ink, 104.0)
	var rest := Rect2(pad + wide + 16.0, y, room - wide - 16.0, foot * 0.46)
	_line(rest, said[0], foot * 0.5, Color(ink, 0.8), 90.0, HORIZONTAL_ALIGNMENT_RIGHT)
	rest.position.y += foot * 0.54
	_line(rest, said[1], foot * 0.56, _second, 92.0, HORIZONTAL_ALIGNMENT_RIGHT)


func _line(box: Rect2, words: String, px: float, tint: Color, widest: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	return PosterLabel.print_line(_type, box, words.to_upper(), maxi(11, roundi(px)), tint, widest, side)


## A planta: milhares de cadeiras num desenho só. Encher muda a cor das que entram, sem refazer o resto.
class Plan extends Control:
	var second := Color("#B5100F")
	var sold := 0.0:
		set(v):
			v = clampf(v, 0.0, 1.0)
			_paint(sold, v)
			sold = v
			queue_redraw()
	var _kind := ""
	var _points := PackedVector2Array()
	var _tris := PackedInt32Array()
	var _tints := PackedColorArray()
	## As cadeiras na ordem em que são vendidas, e as que ficam no piso (segunda tinta).
	var _order := PackedInt32Array()
	var _near := PackedByteArray()
	var _cage := 20.0
	var _ramp := 8.0

	func _init() -> void:
		resized.connect(_lay)

	func house(kind: String) -> void:
		if kind != _kind:
			_kind = kind
			_lay()

	func _lay() -> void:
		if _kind == "" or size.x < 60.0 or size.y < 60.0:
			return
		var plan: Dictionary = HOUSES[_kind]
		var half := size * 0.5
		# Num salão muito largo a casa não vira um corredor.
		half.x = minf(half.x, half.y * 2.1)
		_cage = half.y * float(plan.cage)
		var deep := 0.0
		for t: Array in plan.tiers:
			deep += float(t[0]) + float(t[1])
		var rows := 1.4 + float(plan.floor) + 1.8 + deep
		var step := (half.y - _cage) / rows
		_ramp = maxf(step * 1.5, 9.0)
		_points.clear()
		_tris.clear()
		_near.clear()
		var keys := PackedFloat32Array()
		var dice := RandomNumberGenerator.new()
		dice.seed = 41
		# No piso, as cadeiras cercam a grade e acompanham o comprimento do salão.
		var stretch := maxf(0.0, half.x - half.y) * 0.72
		for i in int(plan.floor):
			var off := _cage + step * (1.4 + i)
			_ring(Vector2(off + stretch, off), off * 0.5, step, 4, keys, i * 0.35, dice, true)
		var inner := half - Vector2.ONE * deep * step
		var run := 0.0
		var row := 0
		for t: Array in plan.tiers:
			for i in int(t[0]):
				_ring(inner + Vector2.ONE * run * step, inner.y * 0.6 + run * step, step, int(plan.aisles), keys, 2.0 + row, dice, false)
				run += 1.0
				row += 1
			run += float(t[1])
		var n := keys.size()
		var list: Array = range(n)
		list.sort_custom(func(x: int, y: int) -> bool: return keys[x] < keys[y])
		_order = PackedInt32Array(list)
		_tints.resize(n * 4)
		_tints.fill(Color(FightPoster.INK, 0.17))
		_paint(0.0, sold)
		queue_redraw()

	## Uma fileira: cadeiras a cada passo ao longo de um retângulo de cantos redondos, com as escadas e a passarela abertas.
	func _ring(h: Vector2, bend: float, step: float, aisles: int, keys: PackedFloat32Array, far: float, dice: RandomNumberGenerator, floor_: bool) -> void:
		bend = minf(bend, minf(h.x, h.y))
		var sides := [2.0 * (h.x - bend), 2.0 * (h.y - bend)]
		var arc := bend * PI * 0.5
		var around: float = 2.0 * (sides[0] + sides[1]) + 4.0 * arc
		var count := maxi(8, floori(around / step))
		var each := around / count
		var stairs := around / aisles
		var seat := step * 0.36
		var mid := size * 0.5
		var c := h - Vector2.ONE * bend
		var from: Array[Vector2] = [Vector2(-c.x, -h.y), Vector2(h.x, -c.y), Vector2(c.x, h.y), Vector2(-h.x, c.y)]
		var along: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
		var out: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
		var turn: Array[Vector2] = [Vector2(c.x, -c.y), c, Vector2(-c.x, c.y), -c]
		for i in count:
			var s := (i + 0.5) * each
			if absf(fposmod(s + stairs * 0.5, stairs) - stairs * 0.5) < step * 0.62:
				continue
			var at := Vector2.ZERO
			var face := Vector2.UP
			for k in 4:
				var side: float = sides[k % 2]
				if s < side:
					at = from[k] + along[k] * s
					face = out[k]
					break
				s -= side
				if s < arc:
					var a := s / bend
					face = out[k] * cos(a) + along[k] * sin(a)
					at = turn[k] + face * bend
					break
				s -= arc
			if at.x > 0.0 and absf(at.y) < _ramp + seat:
				continue
			var p := mid + at
			var v := face * seat
			var u := Vector2(-face.y, face.x) * seat
			var first := _points.size()
			_points.append(p - u - v)
			_points.append(p + u - v)
			_points.append(p + u + v)
			_points.append(p - u + v)
			_tris.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
			_near.append(1 if floor_ else 0)
			# Perto vende antes, com um pouco de acaso para os buracos não fazerem um anel.
			keys.append(far + dice.randf() * 7.0)

	func _paint(from: float, to: float) -> void:
		var n := _order.size()
		if n == 0:
			return
		var a := roundi(from * n)
		var b := roundi(to * n)
		for k in range(mini(a, b), maxi(a, b)):
			var i := _order[k]
			var ink := Color(FightPoster.INK, 0.17)
			if b > a:
				ink = second if _near[i] == 1 else FightPoster.INK
			for q in 4:
				_tints[i * 4 + q] = ink

	func _draw() -> void:
		if _points.is_empty():
			return
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _tris, _points, _tints)
		var mid := size * 0.5
		var ring := PackedVector2Array()
		for i in 9:
			ring.append(mid + Vector2.from_angle(PI * 0.125 + i * PI * 0.25) * _cage)
		# A passarela, da grade até a boca do túnel.
		var end := mid.x + minf(size.x * 0.5, size.y * 0.5 * 2.1)
		for side: float in [-1.0, 1.0]:
			draw_line(Vector2(mid.x + _cage, mid.y + side * _ramp * 0.72), Vector2(end, mid.y + side * _ramp * 0.72), Color(FightPoster.INK, 0.55), 2.0)
		draw_colored_polygon(ring.slice(0, 8), FightPoster.INK)
		var mat := PackedVector2Array()
		for p in ring.slice(0, 8):
			mat.append(mid + (p - mid) * 0.84)
		draw_colored_polygon(mat, FightPoster.PAPER)
		draw_circle(mid, _cage * 0.34, second)
