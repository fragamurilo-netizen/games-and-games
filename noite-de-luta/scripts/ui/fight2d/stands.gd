extends RefCounted
## Arquibancada em perspectiva. Cada fileira junta pessoas fotografadas de antemão
## (tools/bake_crowd.py), já com a luz do octógono e o desfoque da lente, em um lote só.
## Quem participa da reação levanta à parte: troca de pose e pula no próprio tempo.
const PEOPLE := preload("res://assets/arena/plateia.png")
const FOG := Color("#10172B")
const STEEL := Color("#AECAEB")
const BLACK := Color("#070B15")
## O atlas: oito pessoas, quatro poses. A cabeça tem 24 px de raio e fica a 35% da altura.
const CELL := Vector2(1.0 / 8.0, 1.0 / 4.0)
const SIZE := Vector2(128.0, 160.0) / 24.0
const HEAD := Vector2(0.5, 0.35)
enum Pose { SENTADO, DE_LADO, DE_PE, CELULAR }


class Fan:
	var pivot: Vector2
	var u: float
	var who: int
	var side: float
	var color: Color
	var phase: float
	var limit: float
	var tempo: float


var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _uvs := PackedVector2Array()
var mesh := ArrayMesh.new()
var phones := PackedVector3Array()
var applause: Array[Fan] = []
## Pessoas na frente da fileira. A de trás ocupa os vãos entre elas.
var count := 0
var _left := 0.0
var _right := 0.0
var _unit := 1.0
var _last := Vector2.INF
var _response := 0.0
var _delay := 0.0
var _active := false
var _pulses := PackedVector3Array()
var _stand_points := PackedVector2Array()
var _stand_colors := PackedColorArray()
var _stand_uvs := PackedVector2Array()
var _stand_links := PackedInt32Array()
var _deck_points := PackedVector2Array()
var _deck_colors := PackedColorArray()


func _photo(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, at: Vector2, u: float, who: int, pose: int, side: float, stretch: float, tint: Color) -> void:
	var size := SIZE * u
	var top := at - Vector2(0.0, HEAD.y * size.y * stretch)
	var half := size.x * 0.5
	var low := top + Vector2(0.0, size.y * stretch)
	points.append_array([top - Vector2(half, 0), top + Vector2(half, 0), low + Vector2(half, 0), low - Vector2(half, 0)])
	var a := Vector2(who, pose) * CELL + Vector2(0.002, 0.004)
	var b := a + CELL - Vector2(0.004, 0.008)
	if side < 0.0:
		var x := a.x
		a.x = b.x
		b.x = x
	uvs.append_array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	colors.append_array([tint, tint, tint.darkened(0.18), tint.darkened(0.18)])


func _person(at: Vector2, u: float, light: float, accent: Color, rng: RandomNumberGenerator, close: bool, front: bool) -> void:
	var who := rng.randi() % 8
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	# A fumaça do ginásio esfria e escurece quem está longe da luz do octógono.
	var tint := Color(0.17, 0.21, 0.33).lerp(Color(1.0, 0.95, 0.88), light)
	if rng.randf() < 0.14:
		tint = tint.lerp(accent.lightened(0.35) * light, 0.33)
	tint.a = 1.0
	var roll := rng.randf()
	if front and roll < (0.42 if close else 0.24):
		var fan := Fan.new()
		fan.pivot = at
		fan.u = u
		fan.who = who
		fan.side = side
		fan.color = tint
		fan.phase = rng.randf() * TAU
		fan.limit = rng.randf_range(0.03, 0.46)
		fan.tempo = rng.randf_range(5.8, 9.7)
		applause.append(fan)
		return
	var pose := Pose.DE_LADO if roll > 0.70 else Pose.SENTADO
	if roll > (0.80 if close else 0.90):
		pose = Pose.CELULAR
		# A lanterna do celular pisca de vez em quando.
		phones.append(Vector3(at.x + side * (1.18 if who % 2 == 1 else -1.18) * u, at.y - 0.62 * u, rng.randf() * 13.0))
	_photo(_points, _colors, _uvs, at, u, who, pose, side, 1.0, tint)
	var i := _points.size() - 4
	_indices.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


## Degraus na sombra e luz fraca do corredor, por baixo das pessoas.
func _deck(start: float, span: float, level: float, unit: float, light: float) -> void:
	var top := Vector2(start, level + unit * 0.4)
	var across := Vector2.RIGHT * span
	var down := Vector2.DOWN * unit
	var shade := BLACK.lerp(FOG, light * 0.5)
	var fade := Color(shade, 0.0)
	_deck_points = PackedVector2Array([top, top + across, top + across + down * 5.2, top + down * 5.2])
	_deck_colors = PackedColorArray([fade, fade, shade, shade])


func build(seed_v: int, span: float, level: float, unit: float, light: float, accent: Color, close: bool, _aisle: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	_points = PackedVector2Array()
	_colors = PackedColorArray()
	_uvs = PackedVector2Array()
	_indices = PackedInt32Array()
	phones.clear()
	applause.clear()
	_pulses.clear()
	_last = Vector2.INF
	_response = 0.0
	var n := clampi(roundi(span / (unit * 3.45)), 4, 40)
	var pitch := span / n
	count = n
	_unit = unit
	_delay = lerpf(0.24, 0.085, light)
	var start := -span * 0.092
	_left = start - 2.8 * unit
	_right = start + span + 2.8 * unit
	var pool := rng.randf_range(-PI, PI)
	_deck(start, span, level, unit, light)
	# Duas filas desencontradas: a de trás mais alta e mais escura, nos vãos da primeira.
	for rank in 2:
		var front := rank == 1
		var offset := 0.30 + 0.5 * rank
		for i in n:
			var seat := i + offset + rng.randf_range(-0.13, 0.13)
			var swell := cos(TAU * seat / n * 3.0 + pool)
			var y := level + (rng.randf_range(-0.40, 0.36) - 0.19 * swell - (0.0 if front else 2.05)) * unit
			var lum := clampf(light * (0.94 + 0.16 * swell + rng.randf_range(-0.09, 0.09)) * (1.0 if front else 0.80), 0.08, 0.95)
			_person(Vector2(pitch * seat + start, y), unit * rng.randf_range(0.9, 1.1) * (1.0 if front else 0.95), lum, accent, rng, close, front)
	if mesh.get_surface_count() > 0:
		mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	_points = PackedVector2Array()
	_colors = PackedColorArray()
	_uvs = PackedVector2Array()
	_indices = PackedInt32Array()


func _cheer(f: Fan, t: float) -> void:
	var up := smoothstep(f.limit, f.limit + 0.5, _response)
	var rhythm := f.tempo * t + f.phase
	var sway := sin(rhythm * 0.33)
	var at := f.pivot + Vector2(sway * (0.05 + 0.14 * up), -up * (0.62 + 0.24 * absf(sin(rhythm)))) * f.u
	var stretch := 1.0 + 0.006 * sin(rhythm * 0.21)
	# A pose muda em poucos quadros, com as duas fotos somadas no meio da subida.
	var stand := smoothstep(0.22, 0.52, up)
	if stand < 0.99:
		_photo(_stand_points, _stand_colors, _stand_uvs, at, f.u, f.who, Pose.SENTADO, f.side, stretch, Color(f.color, 1.0 - stand * stand))
	if stand > 0.01:
		_photo(_stand_points, _stand_colors, _stand_uvs, at, f.u, f.who, Pose.DE_PE, f.side, stretch, Color(f.color, minf(1.0, stand * 1.6)))


## O palco desenha até duas cópias da mesma fileira ao girar. Calcula
## a resposta e cada pulso de celular uma vez para o mesmo instante.
func _prepare(time: float, hype: float, flashes: bool) -> void:
	if _last == Vector2(time, hype) and _active == flashes:
		return
	var dt := time - _last.x
	if dt < 0.0 or dt > 0.75 or (not flashes and hype == 0.0):
		_response = hype
	else:
		_response = lerpf(_response, hype, 1.0 - exp(-dt / _delay))
	_last = Vector2(time, hype)
	_active = flashes
	_stand_points.clear()
	_stand_colors.clear()
	_stand_uvs.clear()
	for fan in applause:
		_cheer(fan, time)
	var quads := _stand_points.size() >> 2
	if _stand_links.size() != quads * 6:
		_stand_links.clear()
		for q in quads:
			var i := q * 4
			_stand_links.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	_pulses.clear()
	if flashes:
		for p in phones:
			var age := fposmod(time + p.z, 11.0)
			var hold := 0.073 + hype * 0.088
			if age < hold:
				_pulses.append(Vector3(p.x, p.y, 1.0 - smoothstep(0.012, hold, age)))


func draw(ci: CanvasItem, time: float, hype: float, flashes: bool, x0: float, x1: float) -> void:
	if _right < x0 or _left > x1:
		return
	_prepare(time, hype, flashes)
	ci.draw_polygon(_deck_points, _deck_colors)
	ci.draw_mesh(mesh, PEOPLE)
	if not _stand_points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _stand_links, _stand_points, _stand_colors,
			_stand_uvs, PackedInt32Array(), PackedFloat32Array(), PEOPLE.get_rid())
	for p in _pulses:
		if p.x + _unit < x0 or p.x - _unit > x1:
			continue
		var led := Vector2(p.x, p.y)
		ci.draw_circle(led, _unit * 0.9, Color(STEEL, 0.14 * p.z))
		ci.draw_circle(led, _unit * 0.24, Color(Color.WHITE, p.z))
