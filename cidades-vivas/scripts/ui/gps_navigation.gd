extends RefCounted
## Acompanha a projeção no trecho em curso, sem refazer uma rota estadual
## toda vez que o jogador avança ou o minimapa gira. Fala a próxima manobra de verdade
## (vire, mantenha-se, retorno, entre na rodovia, pegue a saída, siga por 2 km), calcula a
## chegada pelo tempo de cada via e, de carro, revê a rota a cada 40 s com o trânsito da hora:
## se houver caminho bem mais rápido, troca e avisa.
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
var eta := PackedFloat32Array()   ## segundos até o fim, em cada ponto da linha
var eta_left := 0.0               ## segundos até chegar (estimativa)
var notice := ""                  ## aviso para a tela (a HUD mostra e limpa)
## Fornece [direção do carro (x, z), [[posição x z, lentidão 0..1], ...]] na hora do pedido.
var probe: Callable
var _from := Vector3.INF
var _retry := 0
var _arrived := false
var _refresh_at := 0
var _refreshing := false
const REFRESH_MS := 40000
const BETTER_BY := 20.0           ## s: só troca de rota no meio do caminho se ganhar isso


static func eta_text(sec: float) -> String:
	if sec < 60.0:
		return "menos de 1 min"
	var m := roundi(sec / 60.0)
	if m < 60:
		return "%d min" % m
	return "%d h %02d min" % [m / 60, m % 60]


## Hora de chegada no relógio do jogo (que anda Clock.rate minutos por segundo).
func arrival_text() -> String:
	var at := fposmod(Clock.minute_of_day() + eta_left * Clock.rate, 1440.0)
	return "chega %02d:%02d" % [int(at / 60.0), int(at) % 60]


static func distance_text(distance: float) -> String:
	if distance >= 1000:
		return ("%.1f km" % (distance / 1000)).replace(".", ",")
	return "%d m" % maxi(1, roundi(distance))


func _reset() -> void:
	# Nova referência, pois a interface ainda pode estar desenhando a anterior.
	line = PackedVector3Array()
	info = PackedInt32Array()
	left = PackedFloat32Array()
	eta = PackedFloat32Array()
	eta_left = 0.0
	_refreshing = false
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
		var refresh := _refreshing
		_refreshing = false
		if refresh:
			# revisão com o trânsito: só troca se a rota nova chega bem antes
			if answer.has("line") and not line.is_empty() and float(answer.eta[0]) < eta_left - BETTER_BY:
				var gain := eta_left - float(answer.eta[0])
				_take(answer)
				notice = "Trânsito à frente: rota nova, %s mais rápida" % eta_text(gain)
		else:
			_from = answer.from
			if answer.has("line"):
				_take(answer)
			else:
				instruction = "Sem acesso viário"
	var moved := _from.is_finite() and Network._flat(p - _from).length() > 16
	var off_route := moved
	if not line.is_empty():
		off_route = _advance(p, distance) and moved
	var now := Time.get_ticks_msec()
	if network.task == -1 and (not _from.is_finite() or (off_route and now >= _retry)):
		_reset()
		instruction = "Recalculando…" if moved else "Calculando…"
		_request(p, dest)
		_retry = now + 850
	elif network.task == -1 and not foot and not line.is_empty() and now >= _refresh_at and remaining > 400.0:
		_refresh_at = now + REFRESH_MS
		_refreshing = true
		_request(p, dest)


func _request(p: Vector3, dest: Vector3) -> void:
	var heading := Vector2.ZERO
	var jam: Array = []
	if probe.is_valid() and not foot:
		var got: Array = probe.call()
		heading = got[0]
		jam = got[1]
	network.request(p, dest, foot, heading, jam)


func _take(answer: Dictionary) -> void:
	_from = answer.from
	line = answer.line
	left = answer.left
	info = answer.info
	eta = answer.get("eta", PackedFloat32Array())
	cursor = 0
	has_ferry = false
	for meta in info:
		if (meta & 15) == Network.FERRY:
			has_ferry = true
			break
	_refresh_at = Time.get_ticks_msec() + REFRESH_MS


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
	if eta.size() == line.size():
		var seg := maxf(left[cursor] - left[cursor+1], 0.01)
		eta_left = eta[cursor+1] + (eta[cursor] - eta[cursor+1]) * (along - left[cursor+1]) / seg + access / Network.WALK_SPEED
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
	var found := false
	for i in range(cursor+1, info.size()):
		var d := along - left[i]
		if d > 3000:
			break
		if (info[i] & 15) == Network.FERRY:
			instruction = "Balsa em " + distance_text(d)
			next_road = info[i]
			found = true
			break
		if d < 1:
			continue
		var act := _maneuver(i)
		if act == "":
			continue
		found = true
		next_road = info[i]
		if d > 900.0:
			# longe da próxima manobra: diga por quanto tempo seguir
			instruction = "Siga por " + distance_text(d)
			next_road = info[cursor]
		else:
			instruction = act + " em " + distance_text(d)
		break
	if not found and not foot and left[cursor + 1] > 900.0:
		instruction = "Siga por " + distance_text(along)
	return false


## Direção média da linha a partir do ponto i, para trás (-1) ou para a frente (+1), até "reach"
## metros (não se engana com a curva feita em vários pedacinhos).
func _dir_at(i: int, way: int, reach: float) -> Vector2:
	var p := Network._flat(line[i])
	var j := i
	var q := p
	while true:
		var k := j + way
		if k < 0 or k >= line.size():
			break
		q = Network._flat(line[k])
		j = k
		if q.distance_to(p) >= reach:
			break
	return (q - p) * way if q != p else Vector2.ZERO


static func _highway(meta: int) -> bool:
	var c := meta & 15
	return c == 3 or c == 4


## Manobra no ponto i da linha (entre o trecho i-1 e o trecho i), ou "" se é só seguir.
func _maneuver(i: int) -> String:
	var before := info[i-1]
	var after := info[i]
	var junction := (before & Network.JUNCTION) != 0
	var same_road := before >> 8 == after >> 8 and before >> 8 != 0
	if not foot:
		if _highway(before) and not _highway(after):
			return "Pegue a saída"
		if not _highway(before) and _highway(after):
			return "Entre na rodovia"
	if not junction and same_road:
		return ""
	var a := _dir_at(i, -1, 22.0)
	var b := _dir_at(i, 1, 22.0)
	if a == Vector2.ZERO or b == Vector2.ZERO:
		return ""
	var turn := a.angle_to(b)
	var side := "à direita" if turn > 0 else "à esquerda"
	var mag := absf(turn)
	if mag > 2.6:
		return "Faça o retorno"
	if mag > 0.75:
		return ("Vire " if not foot else "Dobre ") + side
	if mag > 0.3 and junction and not same_road:
		return "Mantenha-se " + side
	if not junction and not same_road and mag > 0.6:
		return ("Vire " if not foot else "Dobre ") + side
	return ""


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
