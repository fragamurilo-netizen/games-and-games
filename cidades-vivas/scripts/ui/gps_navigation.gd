extends RefCounted
## Acompanha a projeção no trecho em curso, sem refazer uma rota estadual
## toda vez que o jogador avança ou o minimapa gira.
const Network := preload("res://scripts/ui/gps_network.gd")
enum Mode { AUTO, FOOT, CAR }
var network := Network.new()
var mode := Mode.AUTO
var line := PackedVector3Array()
var info := PackedInt32Array()
var left := PackedFloat32Array()
var target := Vector3.INF
var foot := false
var cursor := 0
var projection := Vector3.INF
var remaining := 0.0
var instruction := ""
var next_road := -1
var has_ferry := false
var _from := Vector3.INF
var _retry := 0
var _arrived := false


static func distance_text(distance: float) -> String:
	if distance >= 1000:
		return ("%.1f km" % (distance / 1000)).replace(".", ",")
	return "%d m" % maxi(1, roundi(distance))


func _reset() -> void:
	# Nova referência, pois a interface ainda pode estar desenhando a anterior.
	line = PackedVector3Array()
	info = PackedInt32Array()
	left = PackedFloat32Array()
	cursor = 0
	remaining = 0
	instruction = ""
	next_road = -1
	has_ferry = false
	projection = Vector3.INF
	_from = Vector3.INF
	_arrived = false


func update(p: Vector3, dest: Vector3, on_foot: bool) -> void:
	var answer := network.poll()
	if not dest.is_finite():
		if target.is_finite():
			_reset()
			target = Vector3.INF
		return
	var distance := Network._flat(dest - p).length()
	# No automático, viagens longas usam a malha rodoviária. Não trocar
	# para caminhada no meio de uma rodovia ao entrar no raio do destino.
	var walk := mode == Mode.FOOT or mode == Mode.AUTO and on_foot and distance < (3600 if foot and target == dest else 3000)
	if dest != target or walk != foot or (_arrived and distance > 14):
		_reset()
		target = dest
		foot = walk
	if distance < 10 or _arrived:
		if not _arrived:
			_reset()
			instruction = "Destino próximo"
			_arrived = true
		remaining = distance
		return
	if not answer.is_empty() and answer.target == dest and answer.foot == foot:
		_from = answer.from
		if answer.has("line"):
			line = answer.line
			left = answer.left
			info = answer.info
			cursor = 0
			for meta in info:
				if (meta & 15) == Network.FERRY:
					has_ferry = true
					break
		else:
			instruction = "Sem acesso viário"
	var moved := _from.is_finite() and Network._flat(p - _from).length() > 16
	var off_route := moved
	if not line.is_empty():
		off_route = _advance(p, distance) and moved
	if network.task == -1 and (not _from.is_finite() or (off_route and Time.get_ticks_msec() >= _retry)):
		_reset()
		instruction = "Recalculando…" if moved else "Calculando…"
		network.request(p, dest, foot)
		_retry = Time.get_ticks_msec() + 850


func _advance(p: Vector3, distance: float) -> bool:
	next_road = -1
	if line.size() == 1:
		instruction = "Siga até o ponto"
		remaining = distance
		return distance > left[-1] + 20
	var center := Network._flat(p)
	var best := INF
	var index := cursor
	var access := 0.0
	var limit := mini(cursor + 20, line.size()-1)
	for i in range(cursor, limit):
		if left[cursor] - left[i] > 180:
			break
		var a := line[i]
		var b := line[i+1]
		var dir := Network._flat(b-a)
		var t := clampf((center - Network._flat(a)).dot(dir)/maxf(0.001, dir.length_squared()), 0, 1)
		var q := a.lerp(b, t)
		var gap := Network._flat(p - q).length()
		var test := gap + minf(25.0, absf(p.y - q.y)) * 0.6
		if test < best or (test <= best + 0.05 and gap < 5):
			best = test
			access = gap
			projection = q
			index = i
	cursor = index
	var along := left[cursor+1] + Network._flat(projection - line[cursor+1]).length()
	remaining = along + access
	if along <= left[-1] + 9 and distance <= left[-1] + 18:
		instruction = "Siga até o ponto" if foot else "Conclua a pé"
		remaining = distance
		return false
	if access > 16:
		instruction = "Acesso a " + distance_text(access)
		next_road = info[cursor]
		return true
	if (info[cursor] & 15) == Network.FERRY:
		instruction = "Travessia de balsa"
		next_road = info[cursor]
		return false
	instruction = "A pé" if foot else "Siga em frente"
	next_road = info[cursor]
	for i in range(cursor+1, mini(info.size(), cursor+32)):
		var d := along - left[i]
		if d > 600:
			break
		if (info[i] & 15) == Network.FERRY:
			instruction = "Balsa em " + distance_text(d)
			next_road = info[i]
			break
		if d < 1 or (info[i] >> 8 == info[i-1] >> 8 and info[i] >> 8 != 0):
			continue
		var turn := Network._flat(line[i]-line[i-1]).angle_to(Network._flat(line[i+1]-line[i]))
		if absf(turn) < 0.60:
			continue
		var action := "Direita" if turn > 0 else "Esquerda"
		if absf(turn) > 2.6:
			action = "Retorno"
		instruction = action + " em " + distance_text(d)
		next_road = info[i]
		break
	return false


## A rota usa os mesmos símbolos nos dois mapas. O minimapa só percorre a
## vizinhança da câmera, mesmo em viagens de dezenas de quilômetros.
func draw_path(canvas: Control, screen: Callable, mini: bool) -> void:
	if line.size() < 2:
		return
	var points := PackedVector2Array()
	var direction := PackedVector2Array()
	var view := Rect2(Vector2.ZERO, canvas.size).grow(10)
	var a: Vector2 = screen.call(Network._flat(projection))
	var spacing := 56.0 if mini else 88.0
	var gap := spacing * 0.65
	for i in range(cursor, info.size()):
		if mini and left[cursor] - left[i] > 700:
			break
		var b: Vector2 = screen.call(Network._flat(line[i+1]))
		if (info[i] & 15) == Network.FERRY:
			_stroke(canvas, points)
			points.clear()
			canvas.draw_dashed_line(a, b, Color("0a1422"), 7.0, 10)
			canvas.draw_dashed_line(a, b, Color("6de4ce"), 4.0, 10)
		elif view.has_point(a) or view.has_point(b) or Rect2(a, b-a).abs().intersects(view):
			if points.is_empty():
				points.append(a)
			points.append(b)
			var length := a.distance_to(b)
			var dir := a.direction_to(b)
			while gap < length:
				var at := a + dir * gap
				if view.has_point(at):
					direction.append(at)
					direction.append(dir)
				gap += spacing
			gap -= length
		elif not points.is_empty():
			_stroke(canvas, points)
			points.clear()
		a = b
	_stroke(canvas, points)
	for j in range(0, direction.size(), 2):
		var p := direction[j]
		var v := direction[j+1]
		var normal := Vector2(-v.y, v.x)
		canvas.draw_polyline(PackedVector2Array([p-v*3+normal*3, p+v*2, p-v*3-normal*3]), Color.WHITE, 1.8, true)
	if view.has_point(a):
		canvas.draw_circle(a, 5, Color("201126"))
		canvas.draw_circle(a, 3, Color.WHITE)


static func _stroke(canvas: Control, pts: PackedVector2Array) -> void:
	if pts.size() >= 2:
		canvas.draw_polyline(pts, Color("210f24dc"), 8.2, true)
		canvas.draw_polyline(pts, Color("ff5d8f"), 5.0, true)
