extends RefCounted
## Refina trechos do térreo pela cápsula física, sem mudar a planta nem liberar portas.
## A grade urbana continua escolhendo ruas/faixas. Esta busca local só desvia de
## geometria que a resolução de 1 m não representa. Somente propostas de trajetos
## completos podem ser reaproveitadas: cada segmento é revalidado no espaço atual.
## Nenhuma ocupação de célula é reaproveitada entre pedidos. Pessoas usam Crowd.
const STEP := 0.125
const RADIUS := 0.31
const HEIGHT := 1.75
const MAX_VISITS := 12000
const COARSE_VISITS := 1200
const MASK := 1 | 32 | 64
const DIRS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]
var _nav_id: int
var nav: RefCounted:
	get: return instance_from_id(_nav_id)
var space: PhysicsDirectSpaceState3D
var query := PhysicsShapeQueryParameters3D.new()
var last_report: Dictionary = {}
var _cache: Dictionary = {}
var _origin := Vector3.ZERO
var _step: float = STEP
const ROUTE_CAP := 64
var _proposals: Dictionary = {}
var _order: Array = []
var _pos_cache: Dictionary = {}
var wide_query := PhysicsShapeQueryParameters3D.new()
var _heap: Array = []

func setup(owner_nav: RefCounted) -> void:
	_nav_id = owner_nav.get_instance_id()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = HEIGHT
	query.shape = cap
	query.collision_mask = MASK # portas continuam decidindo acesso em Door.allowed.
	query.margin = 0.001
	var wide := CapsuleShape3D.new()
	wide.radius = .36
	wide.height = HEIGHT
	wide_query.shape = wide
	wide_query.collision_mask = MASK
	wide_query.margin = .001
	forget()
	
func forget() -> void:
	_proposals.clear()
	_order.clear()

func _remember(key: Array, path: PackedVector3Array, spans: PackedByteArray) -> void:
	if not _proposals.has(key):
		if _order.size() >= ROUTE_CAP:
			_proposals.erase(_order.pop_front())
		_order.append(key)
	_proposals[key] = [path.duplicate(), spans.duplicate()]

func _fresh_proposal(key: Array, start: Vector3, record_hit: bool = true) -> PackedVector3Array:
	if not _proposals.has(key): return PackedVector3Array()
	var proposal: Array = _proposals[key]
	var path: PackedVector3Array = proposal[0]
	var spans: PackedByteArray = proposal[1]
	var prev := start
	for k in path.size():
		var next := path[k]
		if (k == path.size()-1 and not clear(next,next)) or absf(nav.ground_height(next) - next.y) > .10 or not _clear_with(prev,next,wide_query if spans[k] else query):
			_proposals.erase(key)
			_order.erase(key)
			last_report.invalidated += 1
			return PackedVector3Array()
		prev=next
	if record_hit: last_report.hits += 1
	return path.duplicate()

func clear(a: Vector3, b: Vector3) -> bool:
	return _clear_with(a,b,query)

func _clear_with(a: Vector3, b: Vector3, q: PhysicsShapeQueryParameters3D) -> bool:
	if space == null: return false
	q.transform = Transform3D(Basis.IDENTITY, a + Vector3.UP * (HEIGHT * .5 + .005))
	q.motion = Vector3.ZERO
	if not space.intersect_shape(q, 1).is_empty(): return false
	if a == b: return true
	q.motion = b - a
	var cast := space.cast_motion(q)
	q.motion = Vector3.ZERO
	return cast.size() == 2 and cast[0] >= .99999

func repair(from: Vector3, route: PackedVector3Array) -> PackedVector3Array:
	last_report = {"repaired":0,"failed":false,"visits":0,"queries":0,"hits":0,"invalidated":0}
	if not is_instance_valid(nav.res.root) or not nav.res.root.is_inside_tree(): return route
	space = nav.res.root.get_world_3d().direct_space_state
	var out := PackedVector3Array()
	var a := from
	var i := 0
	while i < route.size():
		var b := route[i]
		# Escadas e ruas longas conservam o contrato existente, não são malha plana.
		if absf(a.y-b.y) > .10 or (not _near_building(a) and not _near_building(b)) or clear(a,b):
			out.append(b); a=b; i+=1; continue
		# Nunca use um waypoint ocupado como destino. Avance até o primeiro ponto
		# fisicamente livre; o A* encontra o corredor, em vez de mirar no rack.
		var j := i
		while j < route.size() and not clear(route[j],route[j]): j += 1
		if j == route.size():
			last_report.failed = true
			return PackedVector3Array()
		# Pontos da mesma chegada pertencem ao mesmo desvio local. Não force
		# o morador a visitar um ponto urbano que ficou atrás do móvel.
		while j+1 < route.size() and route[j+1].distance_to(a) < 18.0 and _near_building(route[j+1]) and clear(route[j+1],route[j+1]): j += 1
		b = route[j]
		var detour := _search(a,b)
		if detour.is_empty():
			last_report.failed = true
			return PackedVector3Array()
		out.append_array(detour)
		last_report.repaired += 1
		a=b; i=j+1
	return _portal_guides(from, out)

func _near_building(p: Vector3) -> bool:
	var c: Vector2i = nav.cell_of(p)
	return nav.in_grid(c) and int(nav.bid_map[c.y * nav.size.x + c.x]) >= 0

func _pos(c: Vector2i) -> Vector3:
	if _pos_cache.has(c): return _pos_cache[c]
	var p := _origin + Vector3(c.x * _step, 0, c.y * _step)
	p.y = nav.ground_height(p)
	_pos_cache[c] = p
	return p

func _free(c: Vector2i) -> bool:
	if not _cache.has(c):
		var p := _pos(c)
		_cache[c] = absf(p.y-_origin.y) < .10 and clear(p,p)
		last_report.queries += 1
	return bool(_cache[c])

func _push(c: Vector2i, score: float) -> void:
	var item := [score,c]
	_heap.append(item)
	var i := _heap.size()-1
	while i > 0:
		var parent := (i-1)/2
		if float(_heap[parent][0]) <= score: break
		_heap[i] = _heap[parent]; i=parent
	_heap[i]=item

func _pop() -> Vector2i:
	var result: Vector2i = _heap[0][1]
	var tail: Array = _heap.pop_back()
	if _heap.is_empty(): return result
	var i := 0
	while i*2+1 < _heap.size():
		var child := i*2+1
		if child+1 < _heap.size() and float(_heap[child+1][0]) < float(_heap[child][0]): child+=1
		if float(tail[0]) <= float(_heap[child][0]): break
		_heap[i]=_heap[child]; i=child
	_heap[i]=tail
	return result

func _search(a: Vector3, b: Vector3) -> PackedVector3Array:
	var key := [a,b] # orientação e extremos exatos; sem sincronizar/quantizar o mundo.
	var previous_path := _fresh_proposal(key,a)
	if not previous_path.is_empty(): return previous_path
	if not clear(a,a) or not clear(b,b):
		last_report["reason"] = "endpoint_occupied"
		return PackedVector3Array()
	var spent_before := int(last_report.visits)
	var coarse := _search_grid(a,b,.25,key,COARSE_VISITS)
	if not coarse.is_empty(): return coarse
	last_report.erase("reason")
	var budget := MAX_VISITS - (int(last_report.visits) - spent_before)
	var fine := _search_grid(a,b,STEP,key,budget)
	if not fine.is_empty(): return fine
	budget = MAX_VISITS - (int(last_report.visits) - spent_before)
	if budget <= 0: return PackedVector3Array()
	# Uma grade relativa à outra ponta pode achar um corredor estreito que a primeira perdeu.
	# Invertemos proposta, não direitos de passagem. Revalida todo o caminho.
	last_report.erase("reason")
	var reverse_key := [b,a]
	var reverse := _fresh_proposal(reverse_key,b)
	if reverse.is_empty(): reverse = _search_grid(b,a,STEP,reverse_key,budget)
	if reverse.is_empty(): return PackedVector3Array()
	var rev_spans: PackedByteArray = _proposals[reverse_key][1].duplicate()
	reverse = reverse.duplicate()
	reverse.insert(0,b); reverse.reverse(); reverse.remove_at(0)
	rev_spans.reverse()
	_remember(key,reverse,rev_spans)
	return _fresh_proposal(key,a,false)

func _search_grid(a:Vector3,b:Vector3,cell_step:float,key:Array,budget:int) -> PackedVector3Array:
	_step=cell_step
	_cache.clear(); _heap.clear(); _pos_cache.clear(); _origin=a
	var out := PackedVector3Array()
	last_report["search_from"] = str(a); last_report["search_to"] = str(b)
	if not _free(Vector2i.ZERO) or not clear(a,a) or not clear(b,b):
		last_report["reason"] = "endpoint_occupied"
		return out
	var target := Vector2((b-a).x,(b-a).z)/_step
	# Busca limitada. Falhar não vira uma linha reta através de parede.
	var margin_cells := ceili(3.0/_step)
	var minc := Vector2i(floor(minf(0,target.x))-margin_cells,floor(minf(0,target.y))-margin_cells)
	var maxc := Vector2i(ceil(maxf(0,target.x))+margin_cells,ceil(maxf(0,target.y))+margin_cells)
	var costs := {Vector2i.ZERO:0.0}
	var previous: Dictionary = {}
	var closed: Dictionary = {}
	_push(Vector2i.ZERO,target.length())
	var found := false
	var end := Vector2i.ZERO
	var visits := 0
	while not _heap.is_empty() and visits < budget:
		var c := _pop()
		if closed.has(c): continue
		closed[c]=true; visits+=1
		var cp := _pos(c)
		if Vector2(c).distance_to(target) <= 2.0 and clear(cp,b):
			found=true;end=c;break
		for d: Vector2i in DIRS:
			var n := c+d
			if n.x<minc.x or n.x>maxc.x or n.y<minc.y or n.y>maxc.y or closed.has(n) or not _free(n): continue
			if d.x!=0 and d.y!=0 and (not _free(c+Vector2i(d.x,0)) or not _free(c+Vector2i(0,d.y))): continue
			var cost := float(costs[c])+Vector2(d).length()
			if cost >= float(costs.get(n,INF)): continue
			# O nó atual já passou em _free (ou no teste inicial de origem).
			# A varredura continua obrigatória, inclusive nas diagonais.
			query.transform = Transform3D(Basis.IDENTITY, cp + Vector3.UP*(HEIGHT*.5+.005))
			query.motion = _pos(n)-cp
			var cast := space.cast_motion(query)
			query.motion = Vector3.ZERO
			if cast.size()!=2 or cast[0]<.99999: continue
			costs[n]=cost; previous[n]=c
			_push(n,cost+Vector2(n).distance_to(target))
	last_report.visits += visits
	if not found:
		last_report["reason"] = "visit_limit" if visits == budget else "no_connection"
		return out
	var points := PackedVector3Array([b])
	while end!=Vector2i.ZERO:
		points.append(_pos(end));end=previous[end]
	points.append(a);points.reverse()
	# Atalho somente com varredura física da cápsula inteira, não célula central.
	var i := 0
	var spans := PackedByteArray()
	while i < points.size()-1:
		var j := points.size()-1
		while j>i+1 and not _smooth_clear(points[i],points[j]): j-=1
		spans.append(1 if j>i+1 else 0)
		out.append(points[j]);i=j
	_remember(key,out,spans)
	return _fresh_proposal(key,a,false)

func _portal_guides(start: Vector3, route: PackedVector3Array) -> PackedVector3Array:
	# Passagem normal à folha evita raspar no batente ao arredondar uma esquina.
	# Só usa o centro quando há folga física nos dois lados. Um centro ocupado
	# (por exemplo, por móvel) nunca substitui o desvio já calculado.
	var out := PackedVector3Array()
	var a := start
	for b: Vector3 in route:
		var crosses: Array = []
		for building: Building in nav.res.buildings:
			for door: Door in building.doors:
				if absf(door.global_position.y-a.y) > .1: continue
				var normal := door.global_basis.z.normalized()
				var tangent := door.global_basis.x.normalized()
				var da := (a-door.global_position).dot(normal)
				var db := (b-door.global_position).dot(normal)
				if da*db >= 0.0 or absf(da-db) < .001: continue
				var t := da/(da-db)
				var crossing := a.lerp(b,t)
				if absf((crossing-door.global_position).dot(tangent)) > door.width*.5: continue
				var center := door.global_position
				center.y = nav.ground_height(center)
				var before := center+normal*signf(da)*minf(.6,absf(da)*.8)
				var after := center+normal*signf(db)*minf(.6,absf(db)*.8)
				if clear(before,center) and clear(center,after): crosses.append({"t":t,"before":before,"center":center,"after":after})
		crosses.sort_custom(func(x:Dictionary,y:Dictionary)->bool:return x.t<y.t)
		var prev := a
		for c: Dictionary in crosses:
			if clear(prev,c.before) and clear(c.after,b):
				out.append(c.before);out.append(c.center);out.append(c.after);prev=c.after
		out.append(b);a=b
	return out

func _smooth_clear(a: Vector3, b: Vector3) -> bool:
	# O controlador arredonda mudanças de direção. Um atalho tangente à
	# geometria não tem margem para essa curva, embora a linha ideal caiba.
	return _clear_with(a,b,wide_query)
