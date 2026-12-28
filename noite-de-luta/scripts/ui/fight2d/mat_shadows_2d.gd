extends RefCounted
## Sombra dos dois bancos de luz no plano da lona. Cada osso projeta
## uma faixa com extremidades arredondadas. A penumbra e a densidade
## são calculadas nas DUAS juntas do segmento, antes de interpolar.
## Uma malha por palco, sem texturas de tela ou leitura de pixels.

const INK := Color("#132033")
const SEGMENTS := [
	["hip", "neck", 0.57], ["neck", "head", 0.41],
	["na_sh", "na_el", 0.20], ["na_el", "na_wr", 0.17],
	["fa_sh", "fa_el", 0.20], ["fa_el", "fa_wr", 0.17],
]
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
var _pitch := 0.3
var _unit := 1.0
var _beam := Vector2.ZERO
var _strength := 0.0


func cast(j: Dictionary, lane: float, yaw: float, pitch: float, fill: bool) -> void:
	_pitch = pitch
	_unit = j.U
	var gy := float(j.gy)
	# Projeção das direções key_l e top_l de StageFX sobre y = 0.
	for i in (2 if fill else 1):
		if i == 0:
			_beam = Vector2(0.34 + 0.52 * lane + 0.5 * yaw, -0.50 + 0.30 * yaw) / 0.80
			_strength = 0.365 if fill else 0.41
		else:
			_beam = Vector2(-0.46 + 0.42 * lane + 0.2 * yaw, -0.16) / 0.84
			_strength = 0.19
		for s: Array in SEGMENTS:
			_segment(j[s[0]], j[s[1]], gy, gy, s[2])
		for leg: String in ["nl", "fl"]:
			var floor_y := float(j.get(leg + "_gy", gy))
			var knee_y := lerpf(gy, floor_y, 0.54)
			var knee: Vector2 = j[leg + "_kn"]
			var ankle: Vector2 = j[leg + "_an"]
			_segment(j.hip, knee, gy, knee_y, 0.31)
			_segment(knee, ankle, knee_y, floor_y, 0.18)
			_segment(ankle, j[leg + "_toe"], floor_y, floor_y, 0.13)


func _segment(a: Vector2, b: Vector2, floor_a: float, floor_b: float, radius: float) -> void:
	# Trabalhar no plano da lona antes de encurtar a profundidade pela
	# câmera. Assim um membro paralelo ao piso não forma um borrão vertical.
	var height_a := maxf(0.0, floor_a - a.y)
	var height_b := maxf(0.0, floor_b - b.y)
	var p := Vector2(a.x, floor_a / _pitch) + _beam * height_a
	var q := Vector2(b.x, floor_b / _pitch) + _beam * height_b
	var delta := q - p
	var along := delta.normalized() if delta.length_squared() > 0.01 else Vector2.RIGHT
	var across := along.orthogonal()
	# Abertura proporcional à distância até a superfície receptora.
	# O feixe aberto distribui a energia num raio maior.
	var base := radius * _unit * 1.86
	var front := base + 0.15 * height_a
	var end := base + 0.15 * height_b
	var ca := Color(INK, _strength * base / front)
	var cb := Color(INK, _strength * base / end)
	p.y *= _pitch
	q.y *= _pitch
	along.y *= _pitch
	across.y *= _pitch
	var start := _points.size()
	_pair(p - along * front, across * front, ca)
	_pair(p, across * front, ca)
	_pair(q, across * end, cb)
	_pair(q + along * end, across * end, cb)
	# As pontas leem as duas metades da mesma mancha radial. O trecho
	# central repete apenas o diâmetro da textura e pode esticar livremente.
	if _uv.size() <= start:
		_uv.append_array(PackedVector2Array([Vector2.ZERO, Vector2.DOWN,
			Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0.5, 0), Vector2(0.5, 1),
			Vector2.RIGHT, Vector2.ONE]))
		for k in range(start, start + 6, 2):
			_indices.append_array(PackedInt32Array([k, k+1, k+2, k+2, k+1, k+3]))


func _pair(at: Vector2, half_width: Vector2, c: Color) -> void:
	_points.append(at - half_width)
	_points.append(at + half_width)
	_colors.append(c)
	_colors.append(c)


func flush(ci: CanvasItem, mask: Texture2D) -> void:
	var count := _points.size()
	if count == 0:
		return
	var full := count == _uv.size()
	var indices := _indices if full else _indices.slice(0, (count >> 3) * 18)
	var uv := _uv if full else _uv.slice(0, count)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), indices,
		_points, _colors, uv, PackedInt32Array(), PackedFloat32Array(), mask.get_rid())
	_points.clear()
	_colors.clear()
