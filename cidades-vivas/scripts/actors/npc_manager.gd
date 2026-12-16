class_name NpcManager
extends Node3D
## Dá corpo às pessoas perto da câmera (e tira de quem ficou longe), poucas por quadro para não
## engasgar. Também esconde quem está num andar acima do recorte quando o jogador está dentro de
## um prédio, e marca quem está "na tela" (essas andam na velocidade normal).

const R_IN := 62.0
const R_OUT := 74.0
const MAX_BODIES := 70

var sim: SimWorld
var index: WorldIndex
var focus := Vector3.ZERO
var cut_bid := -1                 # prédio recortado (jogador dentro)
var cut_floor := -1
var bodies: Dictionary = {}       # id -> NpcBody
var _jobs: Dictionary = {}        # id -> corpo sendo montado em segundo plano
var _t := 0.0
const MAX_JOBS := 4               # corpos montando ao mesmo tempo
const SPAWN_PER_FRAME := 2        # corpos prontos que entram na cena por quadro


func setup(s: SimWorld, idx: WorldIndex) -> void:
	sim = s
	index = idx


func body_of(p: Person) -> NpcBody:
	return bodies.get(p.id)


func _process(delta: float) -> void:
	_finish_jobs()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.12
	sim.focus = focus
	var want: Array = []
	for p: Person in sim.people:
		var d := Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length()
		var show := p.state != Person.AWAY and d < (R_OUT if bodies.has(p.id) else R_IN)
		p.on_screen = show
		if show and not bodies.has(p.id):
			want.append([d, p])
		elif not show and bodies.has(p.id):
			(bodies[p.id] as NpcBody).queue_free()
			bodies.erase(p.id)
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# monta em segundo plano quem está mais perto primeiro; o corpo entra na cena quando fica pronto
	for w: Array in want:
		if bodies.size() + _jobs.size() >= MAX_BODIES or _jobs.size() >= MAX_JOBS:
			break
		var p: Person = w[1]
		if not _jobs.has(p.id):
			_jobs[p.id] = HumanBuilder.start(p.current_looks(), p.in_uniform)
	# recorte: quem está acima do andar visível some
	for id in bodies:
		var nb: NpcBody = bodies[id]
		var p := nb.person
		var hide := false
		if cut_bid >= 0:
			var b: Building = index.building(cut_bid)
			var local := b.world_xf().affine_inverse() * p.pos
			if absf(local.x) < b.plan.w * 0.5 and absf(local.z) < b.plan.d * 0.5:
				hide = b.plan.floor_at_height(p.pos.y - b.world_xf().origin.y) > cut_floor
		nb.hidden_by_cut = hide
		nb.visible = not hide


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
		if p == null or p.id != id or not p.on_screen or bodies.has(id) or bodies.size() >= MAX_BODIES:
			job.drop()
			continue
		var built := job.take()
		var nb := NpcBody.new()
		add_child(nb)
		nb.setup(p, sim, built, job.tag)
		bodies[id] = nb
		spawned += 1
		if spawned >= SPAWN_PER_FRAME:
			break


func _exit_tree() -> void:
	for id: int in _jobs:
		(_jobs[id] as HumanBuilder.BuildJob).drop()
	_jobs.clear()
