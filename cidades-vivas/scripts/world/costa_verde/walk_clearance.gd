extends RefCounted
## A* termina no eixo da rua. No último trecho até a porta, ou numa fuga,
## a linha reta pode atravessar o lote vizinho. Só corrige os segmentos
## próximos de pessoas que têm corpo, usando a planta real de cada prédio.

const CELL := 20.0
const LOOK := 22.0
var _cache: Dictionary = {}


class Wall:
	var origin: Vector3
	var basis: Basis
	var box: AABB
	var corners: PackedVector3Array

	func _init(b: Dictionary) -> void:
		origin = Vector3(b.x, 0, b.z)
		basis = Basis(Vector3.UP, b.rot)
		var half := Vector3(b.w * 0.5 + 0.25, 1, b.d * 0.5 + 0.25)
		box = AABB(-half, 2.0 * half)
		half += Vector3(0.32, 0, 0.32)
		for dir: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(origin + basis * Vector3(half.x * dir.x, 0, half.z * dir.y))

	func exterior(p: Vector3) -> Vector3:
		# Um ponto de passeio sorteado atrás da parede é trazido à face
		# mais próxima. A soleira e as escadas são tratadas à parte.
		var local := (Vector3(p.x, 0, p.z) - origin) * basis
		if not box.has_point(local):
			return p
		if box.end.x - absf(local.x) < box.end.z - absf(local.z):
			local.x = (box.end.x + 0.32) * (-1.0 if local.x < 0.0 else 1.0)
		else:
			local.z = (box.end.z + 0.32) * (-1.0 if local.z < 0.0 else 1.0)
		return origin + basis * local + Vector3.UP * p.y

	func hit(a: Vector3, b: Vector3) -> float:
		var local := (a - origin) * basis
		if box.has_point(local):
			return INF       # quem apareceu dentro do recuo pode sair
		var at: Variant = box.intersects_segment(local, (b - origin) * basis)
		return INF if at == null else local.distance_to(at)


func clear() -> void:
	_cache.clear()


func _near(at: Vector3, data: WorldData) -> Array:
	var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if not _cache.has(cell):
		var center := Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) * CELL
		var walls := []
		for b: Dictionary in data.nearby_buildings(center, LOOK + CELL * 0.71, 140.0):
			walls.append(Wall.new(b))
		_cache[cell] = walls
	return _cache[cell]


func prepare(p: Person, data: WorldData) -> void:
	var to := p.path[p.path_i]
	var check: Vector3 = p.get_meta("trecho_livre", Vector3.INF)
	if check == to and p.pos.distance_squared_to(p.get_meta("trecho_origem")) < 144.0:
		return
	var walls := _near(p.pos, data)
	if p.pos.distance_squared_to(to) < LOOK * LOOK:
		for wall: Wall in walls:
			to = wall.exterior(to)
		p.path[p.path_i] = to
	if not walls.is_empty():
		var via := avoid(p.pos, to, walls, p)
		p.path[p.path_i] = via[-1]
		for i in range(via.size() - 2, -1, -1):
			p.path.insert(p.path_i, via[i])
	p.set_meta("trecho_livre", p.path[p.path_i])
	p.set_meta("trecho_origem", p.pos)


func _backtrack(p: Person, corner: Vector3) -> bool:
	# Uma segunda casa pode bloquear o lado sugerido pela primeira.
	# Não aceite como desvio a mesma quina que acabou de deixar.
	if p:
		for i in range(maxi(0, p.path_i - 12), p.path_i):
			var back := p.path[i] - corner
			if back.x * back.x + back.z * back.z < 0.16:
				return true
	return false


func avoid(start: Vector3, target: Vector3, walls: Array, walker: Person = null) -> PackedVector3Array:
	var a := Vector3(start.x, 0, start.z)
	var b := Vector3(target.x, 0, target.z)
	var obstacle: Wall
	var distance := LOOK
	for wall: Wall in walls:
		var hit := wall.hit(a, b)
		if hit < distance:
			obstacle = wall
			distance = hit
	var via := PackedVector3Array()
	if not obstacle:
		return PackedVector3Array([target])
	# Candidatos visíveis por ambos os lados, inclusive duas quinas
	# consecutivas para passar da frente aos fundos.
	var best := INF
	for q in obstacle.corners:
		if obstacle.hit(a, q) != INF or a.distance_squared_to(q) < 0.01 or _backtrack(walker, q):
			continue
		var blocked := false
		for wall: Wall in walls:
			if wall != obstacle and wall.hit(a, q) != INF:
				blocked = true
				break
		if blocked:
			continue
		for r in obstacle.corners:
			if obstacle.hit(q, r) != INF or obstacle.hit(r, b) != INF or _backtrack(walker, r):
				continue
			var cost := a.distance_to(q) + q.distance_to(r) + r.distance_to(b)
			if cost < best:
				best = cost
				via = PackedVector3Array([q])
				if q != r:
					via.append(r)
	# Lotes contíguos podem fechar as quatro quinas. Nesse caso,
	# encerra o trecho antes da parede e retoma a rota desse ponto.
	if via.is_empty():
		var stop := a.move_toward(b, maxf(distance - 0.15, 0.0))
		return PackedVector3Array([stop + Vector3.UP * start.y])
	for i in via.size():
		via[i].y = start.y
	via.append(target)
	return via
