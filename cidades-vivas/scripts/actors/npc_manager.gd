class_name NpcManager
extends Node3D
## Dá corpo às pessoas perto da câmera (e tira de quem ficou longe), poucas por quadro para não
## engasgar. A simulação continua mesmo nos interiores fechados sem malha visível.

const R_IN := 62.0
const R_OUT := 74.0
const MAX_BODIES := 88
const VIEW_LIMIT := 210.0
const CHECK_INTERVAL := 0.12
const HOLD_TIME := 1.2

var sim: SimWorld
var index: WorldIndex
var focus := Vector3.ZERO
var _observer_bid := -1
var _observer_floor := -1
var _observer_unit := ""
var bodies: Dictionary = {}       # id -> NpcBody
var _jobs: Dictionary = {}        # id -> corpo sendo montado em segundo plano
var _t := 0.0
var _last_focus := Vector3.INF
const MAX_JOBS := 4               # corpos montando ao mesmo tempo
const SPAWN_PER_FRAME := 2        # corpos prontos que entram na cena por quadro


func setup(s: SimWorld, idx: WorldIndex) -> void:
	sim = s
	index = idx


func body_of(p: Person) -> NpcBody:
	return bodies.get(p.id)


## Com a câmera inclinada, o fundo da rua continua na tela além do raio de simulação.
## A folga é em metros para proteger também os cantos ao girar e ao afastar o zoom.
static func keep_in_view(cam: Camera3D, pos: Vector3, center: Vector3, existing: bool) -> bool:
	if not is_instance_valid(cam) or not cam.is_inside_tree() or pos.distance_squared_to(center) > VIEW_LIMIT * VIEW_LIMIT:
		return false
	var torso := pos + Vector3.UP
	if cam.is_position_behind(torso):
		return false
	var rect := cam.get_viewport().get_visible_rect()
	var margin := (16.0 if existing else 8.0) * rect.size.y / maxf(cam.size, 1.0)
	return rect.grow(margin).has_point(cam.unproject_position(torso))


## No giro breve, mantém a mesma pessoa e o mesmo passo até a rua voltar à vista.
## As duas simulações compartilham a tolerância, cada uma com o próprio intervalo.
func retain_body(id: int, selected: bool, d2: float, elapsed: float) -> bool:
	var nb: NpcBody = bodies.get(id)
	if nb == null:
		return selected
	nb.outside_time = 0.0 if selected else nb.outside_time + elapsed
	return selected or (d2 <= VIEW_LIMIT * VIEW_LIMIT and nb.outside_time < HOLD_TIME)


func _process(delta: float) -> void:
	_finish_jobs()
	_t -= delta
	if _t > 0.0:
		return
	var elapsed := CHECK_INTERVAL - _t
	_t = CHECK_INTERVAL
	sim.focus = focus
	var cam := get_viewport().get_camera_3d()
	# Adianta a montagem na direção do carro, sem extrapolar viagens ou recargas.
	var lead := Vector3.ZERO
	if _last_focus.distance_squared_to(focus) < 12.0 * 12.0:
		lead = ((focus - _last_focus) * (0.8 / elapsed)).limit_length(25.0)
	_last_focus = focus
	var want: Array = []
	var reserve: Array = []
	var full := bodies.size() + _jobs.size() >= MAX_BODIES - MAX_JOBS
	for p: Person in sim.people:
		var d2 := Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length_squared()
		var has := bodies.has(p.id)
		var existing := has or _jobs.has(p.id)
		var radius := R_OUT if existing else R_IN
		var show := false
		if p.state != Person.AWAY and d2 <= VIEW_LIMIT * VIEW_LIMIT:
			show = d2 < radius * radius or p.pos.distance_squared_to(focus + lead) < R_IN * R_IN
			if not show:
				show = keep_in_view(cam, p.pos, focus, existing)
			if has:
				show = retain_body(p.id, show, d2, elapsed)
		p.on_screen = show
		# Interiores fechados distantes não disputam vagas com os pedestres. Perto da
		# porta mantemos o morador pronto para sair ou receber o jogador.
		var sleeping := show and p.bid >= 0 and d2 > 14.0 * 14.0 and not can_see(p.pos)
		if show and not existing and not sleeping:
			var near := d2 < 18.0 * 18.0 or (cam and cam.is_position_in_frustum(p.pos + Vector3.UP))
			want.append([d2 + (0.0 if near else VIEW_LIMIT * VIEW_LIMIT), p])
		elif full and has and show and not sleeping and cam and d2 > 32.0 * 32.0 and not keep_in_view(cam, p.pos, focus, true):
			reserve.append([d2, p.id])
		elif (not show or sleeping) and has:
			(bodies[p.id] as NpcBody).queue_free()
			bodies.erase(p.id)
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Se lotou, cede uma vaga para quem entrou em cena. Só libera corpos
	# fora da margem, começando pelo mais distante e sem desmontar a região.
	if not want.is_empty() and not reserve.is_empty():
		reserve.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w: Array in want:
		if _jobs.size() >= MAX_JOBS:
			break
		if bodies.size() + _jobs.size() >= MAX_BODIES:
			if reserve.is_empty() or float(w[0]) >= VIEW_LIMIT * VIEW_LIMIT:
				break
			var old_id := int(reserve.pop_back()[1])
			(bodies[old_id] as NpcBody).queue_free()
			bodies.erase(old_id)
		var p: Person = w[1]
		_jobs[p.id] = HumanBuilder.start(p.current_looks(), p.in_uniform)
	_refresh_visibility()


func set_observer(bid := -1, floor_i := -1, unit := "") -> void:
	if _observer_bid == bid and _observer_floor == floor_i and _observer_unit == unit:
		return
	_observer_bid = bid
	_observer_floor = floor_i
	_observer_unit = unit
	# Fechar o apartamento no mesmo quadro da saída, inclusive no teletransporte.
	_refresh_visibility()


func can_see(pos: Vector3) -> bool:
	var info := index.building_at(pos + Vector3.UP * 0.3)
	if not info["inside"]:
		return true
	var b: Building = info["building"]
	return b.bid == _observer_bid and info["floor"] == _observer_floor and info["unit"] == _observer_unit


func _refresh_visibility() -> void:
	for nb: NpcBody in bodies.values():
		_update_visibility(nb)


func _update_visibility(nb: NpcBody) -> void:
	nb.hidden_by_cut = not can_see(nb.person.pos)
	nb.visible = not nb.hidden_by_cut


## Põe na cena os corpos que acabaram de ser montados (poucos por quadro).
func _finish_jobs() -> void:
	if _jobs.is_empty():
		return
	var spawned := 0
	for id: int in _jobs.keys():
		var job: HumanBuilder.BuildJob = _jobs[id]
		if not job.done():
			continue
		_jobs.erase(id)
		var p: Person = sim.people[id] if id >= 0 and id < sim.people.size() else null
		if (p == null or p.id != id or not p.on_screen or p.state == Person.AWAY
				or bodies.has(id) or bodies.size() >= MAX_BODIES
				or p.pos.distance_squared_to(focus) > VIEW_LIMIT * VIEW_LIMIT):
			job.drop()
			continue
		var built := job.take()
		var nb := NpcBody.new()
		add_child(nb)
		nb.setup(p, sim, built, job.tag)
		_update_visibility(nb)
		bodies[id] = nb
		spawned += 1
		if spawned >= SPAWN_PER_FRAME:
			break


func _exit_tree() -> void:
	for id: int in _jobs:
		(_jobs[id] as HumanBuilder.BuildJob).drop()
	_jobs.clear()
