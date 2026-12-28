class_name RegionSim
extends SimWorld
## A vida no mapa gerado da Costa Verde (fora da fatia feita à mão). Cada casa, sobrado, prédio,
## barraco e palafita das células em volta do jogador ganha a sua família de verdade (as mesmas
## regras de nome, aparência, roupa e jeito da SimWorld), sempre a mesma: a semente sai do número
## do prédio, então quem você encontrou ontem está lá de novo. Cada morador tem agenda própria do
## dia (trabalho num prédio que existe no mapa, escola, praça, comércio, campo de futebol, descanso)
## e anda pelas calçadas das ruas geradas (StreetGraph). Quem está dentro de casa ou do trabalho
## some da tela; quem trabalha longe sai andando pela borda e volta à noite. Agressão, assalto, fuga
## e morte usam as mesmas funções da SimWorld; os mortos e os feridos ficam guardados.

signal residents_ready(bid: int)

const ID0 := 1_000_000
const PER_BUILDING := 64
const DAY := 1440.0
const FAR_EVERY := 8                      ## quem está fora da tela é simulado um quadro a cada tantos
const RESIDENTIAL_KINDS := ["casa", "sobrado", "predio", "torre", "barraco", "bloco", "mansao", "chale", "enxaimel", "lamina", "sitio", "palafita"]

# Os moradores só ficam disponíveis quando o prédio inteiro está pronto. Se a câmera sair
# antes disso, descartar a tarefa não deixa uma família incompleta em by_id.
class BuildingJob:
	var cell: Vector2i
	var building: Dictionary
	var kind: String
	var active: bool
	var distance_sq: float
	var awake := 0
	var batch: FamilyBatch

class FamilyBatch:
	var random := RandomNumberGenerator.new()
	var nicks: Dictionary
	var count: int
	var index := 0
	var door: Vector3
	var address: String
	var residents: Array[Person] = []
	var options: Array = []
	var work_cell := 0
	var profile: Dictionary = {}          # perfil do bairro (vida.json: perfis_bairro)

# Grafo novo e suas faixas são calculados juntos. Nenhuma tarefa lê o grafo em uso,
# os carros ou os pedestres enquanto eles se movem.
class RoadJob:
	var center: Vector2i
	var graph := StreetGraph.new()
	var lanes: LaneNet
	var task := -1

	func build(data: WorldData, radius: int, traffic_cfg: Dictionary) -> void:
		var span := Vector2i(radius, radius)
		graph.build(data, center - span, center + span, data.pa_rect)
		if not traffic_cfg.is_empty():
			lanes = LaneNet.new()
			lanes.build(graph, traffic_cfg)

class RegionNav extends Nav:
	var region: RegionSim
	func path(a: Vector3, _a_bid: int, _a_fi: int, b: Vector3, _b_bid: int, _b_fi: int) -> PackedVector3Array:
		if region and region.graph:
			return region.graph.walk_path(a, b)
		var out := PackedVector3Array()
		out.append(b)
		return out

var game: Node
var costa: CostaVerde
var data: WorldData
var cfg: Dictionary = {}
var kinds: Array = []                     # nome do tipo de prédio por índice
var graph: StreetGraph
var lanes: LaneNet
var traffic_cfg: Dictionary = {}
var _road_job: RoadJob
var holder: Node3D
var by_id: Dictionary = {}                # id -> Person (todos que já existiram e importam)
var by_building: Dictionary = {}          # id do prédio -> Array[int] de moradores
var touched: Dictionary = {}              # id -> true (ferido, morto, assaltado: não esquece)
var _active_cells: Dictionary = {}        # Vector2i -> true (moradores rodando)
var _visiting: Dictionary = {}            # id -> morador ainda na cena, com a casa fora da área
var _warm: Dictionary = {}                # Vector2i -> true (famílias prontas, paradas)
var _jobs: Array[BuildingJob] = []
var _near: Array = []                     # quem está perto do foco (refeito em _bodies)
var _far_i := 0                          # rodízio de quem está longe
var _body_jobs: Dictionary = {}           # id -> HumanBuilder.BuildJob (corpo montando em outra thread)
const CELL_SLACK := 18.0          ## metros além da divisa antes de trocar a célula central
var _center := Vector2i(1 << 20, 0)
var _graph_center := Vector2i(1 << 20, 0)
var _body_t := 0.0
var _jump_frame := -1
var _priority: Array[Person] = []
var _street_elapsed := 0.0
var _catch_up := 0
var _opening := true                    # sob a tela de carga, a praça já pode receber seus grupos
var _passing_chance := 0.22
var _space: PhysicsDirectSpaceState3D
var _walk_clearance := preload("res://scripts/world/costa_verde/walk_clearance.gd").new()
var _jobs_near := {}
var _shops_near := {}
var _fronts: Dictionary = {}          # comércio mais perto de cada trecho de 24 m
var _doors_by_id: Dictionary = {}         # porta e cota da rua por prédio na região
var _nick_history: Dictionary = {}         # prédio -> contagem dos apelidos quando foi criado
var _homes: Dictionary = {}               # só prédios cujo centro pertence à célula
var _work_cache: Dictionary = {}          # Vector2i da célula -> Array de [id prédio, tipo]
var _area_cache: Dictionary = {}          # Vector2i -> Array de áreas
var _beach_cache: Dictionary = {}         # célula -> ponto de praia mais perto
var cost_ms := 0.0                        ## tempo médio do _process (para medir)
var routine: Routine                      ## agenda do dia de cada um (data/life/rotina.json)
var place_life: PlaceLife                 ## o que se faz no lugar ao ar livre, na tela
var home_life: HomeLife                   ## quem está dentro de um interior montado usa a mobília (HomeLife)
var lod_count := [0, 0]                   ## moradores no passo a passo (perto) e só na agenda (longe)


func setup_region(g: Node, cv: CostaVerde, parent3d: Node3D) -> void:
	game = g
	costa = cv
	data = cv.data
	name = "MoradoresDoEstado"
	var f := FileAccess.open("res://data/world/vida.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())
	kinds = data.meta.get("tipos_predio", [])
	rng.seed = int(DB.cfg("semente", 2026)) + 901
	routine = Routine.new()
	routine.setup(self)
	_passing_chance = float(routine.cfg.get("visivel_passando", 0.22)) * float(cfg.get("fluxo_pedestres", 1.0))
	place_life = PlaceLife.new()
	place_life.setup(self, routine.cfg)
	var rn := RegionNav.new()
	rn.region = self
	nav = rn
	holder = Node3D.new()
	holder.name = "MoradoresDoEstado"
	parent3d.add_child(holder)
	_last_min = Clock.minutes


func person(id: int) -> Person:
	return by_id.get(id)


# ------------------------------------------------------------------ células ativas

func _process(delta: float) -> void:
	if data == null:
		return
	var f: Vector3 = game.camera.focus if game.camera else Vector3.ZERO
	focus = f
	var c := CostaVerde.cell_of(f)
	if c != _center:
		# folga na divisa: quem fica andando em cima da linha entre duas células não remonta o
		# grafo e as células a cada quadro (era o que acontecia com a câmera tremendo na divisa)
		var cs := WorldData.CELL
		var old := Rect2(Vector2(_center.x * cs, _center.y * cs), Vector2(cs, cs)).grow(CELL_SLACK)
		if _center.x == 1 << 20 or not old.has_point(Vector2(f.x, f.z)):
			_center = c
			_refresh(c, true)
	elif _road_job:
		_update_graph(c, true)
	if not _body_jobs.is_empty():
		_finish_bodies()
	if not _jobs.is_empty():
		_drain(float(cfg.get("orcamento_familias_ms", 4.0)) * 1000.0)
	if home_life == null and game and game.get("interiors") is InteriorStreamer:
		home_life = HomeLife.new()
		home_life.setup(self, game.interiors)
	if home_life:
		home_life.update(delta)
	var now := Clock.minutes
	var dmin := clampf(now - _last_min, 0.0, 600.0)
	_last_min = now
	var mult := Clock.boost
	var t_us := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	# Dormir ou viajar de balsa pode adiantar o dia inteiro entre dois quadros.
	# Reconcilia primeiro quem já tem corpo e depois o bairro em lotes.
	if dmin >= 10.0:
		_jump_frame = frame
		_priority.clear()
		_catch_up = people.size()
		_far_i = 0
		_body_t = 0.0
	# perto (quem tem corpo ou está falando): passo a passo, todo quadro
	var n_near := 0
	for p: Person in _near:
		if p.state == Person.DEAD or not (p.on_screen or p.line_t > 0.0):
			continue
		_tick(p, delta, dmin, now, mult, frame)
		n_near += 1
	# longe: só a agenda, em rodízio, até acabar o orçamento do quadro (com o tempo acumulado)
	var n := people.size()
	var budget := float(cfg.get("orcamento_agenda_ms", 2.0)) * 1000.0
	# Uma volta a cada oito quadros em condições normais. Um salto de relógio pode
	# invalidar milhares de planos de uma vez. Mesmo então o limite de tempo prevalece.
	var target := n if _catch_up > 0 or dmin > 0.5 else ceili(n / float(FAR_EVERY))
	# Mesmo na volta de uma viagem longa, disperse o preparo das agendas.
	if _catch_up > 0:
		budget += 1800.0
	var done := 0
	var n_far := 0
	# Após uma viagem, as pessoas da rua atual têm preferência sobre
	# moradores a quilômetros dali. A mesma cota vale para as duas filas.
	while not _priority.is_empty():
		if n_far > 0 and Time.get_ticks_usec() - t_us >= budget:
			break
		var pending: Person = _priority.pop_back()
		if pending.sim_f < _jump_frame and _scheduled(pending):
			_settle_now(pending)
			n_far += 1
	while done < target:
		if (done > 0 or n_far > 0) and Time.get_ticks_usec() - t_us >= budget:
			break
		if _far_i >= n:
			_far_i = 0
		var p: Person = people[_far_i]
		_far_i += 1
		done += 1
		if p.state == Person.DEAD or p.on_screen or p.line_t > 0.0 or p.sim_f == frame:
			continue
		n_far += 1
		if p.state == Person.AWAY and now < p.act_until and p.fear <= 0.0:
			# Está dentro de um prédio, sem fala, medo nem troca de compromisso.
			p.sim_f = frame
			p.sim_t = now
			continue
		var dt := clampf((frame - p.sim_f) * delta, 0.0, 2.0) if p.sim_f > 0 else delta
		var dm := clampf(now - p.sim_t, 0.0, 600.0) if p.sim_t > 0.0 else dmin
		_tick(p, dt, dm, now, mult, frame)
	_catch_up = maxi(0, _catch_up - done)
	lod_count = [n_near, n_far]
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - t_us) / 1000.0, 0.05)
	_street_elapsed += delta
	_body_t -= delta
	if _body_t <= 0.0:
		_body_t = 0.08 if _opening else 0.15
		_bodies()
		_street_elapsed = 0.0


func _tick(p: Person, dt: float, dm: float, now: float, mult: float, frame: int) -> void:
	var skipped := p.sim_f < _jump_frame
	p.sim_t = now
	p.sim_f = frame
	if skipped and _scheduled(p):
		_settle_now(p)
		return
	if p.line_t > 0.0:
		p.line_t -= dt
		if p.line_t <= 0.0:
			p.line = ""
	p.fear = maxf(p.fear - dt * 0.05, 0.0)
	if home_life and HomeLife.busy_inside(p):
		# com corpo dentro de um interior: HomeLife move e escolhe; aqui só o fim do compromisso
		if now >= p.act_until:
			_leave_inside(p)
		return
	match p.state:
		Person.WALK, Person.FLEE:
			_step(p, dt * mult, dm)
		Person.ACT, Person.AWAY, Person.IDLE, Person.WAIT:
			if now >= p.act_until or p.state == Person.IDLE:
				_next(p)
			elif p.state == Person.ACT and String(p.goal.get("act", "")) == "lugar":
				if _weather_changed(p.goal.place):
					p.act_until = now
				elif p.on_screen or p.line_t > 0.0:
					place_life.tick(p, dt)


## O compromisso seguinte (ou o de agora, se o fim já passou) é no mesmo prédio em que a pessoa
## está com corpo (HomeLife)? Então estica o fim e ela continua lá dentro.
func stays_inside(p: Person) -> bool:
	var at := maxf(Clock.minutes, p.act_until) + 0.01
	var np := _rain_check(p, _now_place(p, at))
	var place: Dictionary = np[0]
	if float(np[1]) <= Clock.minutes or not place.get("dentro", true) or _place_building(p, place) != int(p.goal.get("site", -2)):
		return false
	var nm := String(place.get("nome", ""))
	home_life.stay(p, float(np[1]), String(place.get("rotulo", "Em casa" if nm == "casa" else p.label)))
	return true


## Até quando a pessoa fica no prédio em que está, somando os compromissos seguidos lá dentro
## (em casa das 18h à meia-noite e de novo da meia-noite às 6h é uma noite só).
func inside_until(p: Person) -> float:
	var site := int(p.goal.get("site", -2))
	var until := p.act_until
	for i in 6:
		var np := _now_place(p, until + 0.01)
		var place: Dictionary = np[0]
		if float(np[1]) <= until or not place.get("dentro", true) or place.get("longe", false) or _place_building(p, place) != site:
			break
		until = float(np[1])
	return until


## Fim do compromisso de quem está com corpo dentro de um prédio (HomeLife). Se o próximo é no
## mesmo prédio, continua lá dentro; senão espera chegar na porta e segue a agenda dali.
func _leave_inside(p: Person) -> void:
	if stays_inside(p):
		return
	if not home_life.ready_to_leave(p):
		return
	home_life.release(p)
	_next(p)


# ------------------------------------------------------------------ células: ativas e preparadas
# Ativa = os moradores rodam (raio_celulas em volta do foco). Preparada = as famílias já existem
# mas ninguém roda (um anel a mais, raio_preparo): quando você chega, só falta acordá-las. Criar
# família é caro (~1 ms por pessoa), então tudo entra numa fila e anda alguns ms por quadro, do
# prédio mais perto para o mais longe.

func _update_graph(c: Vector2i, allow_defer: bool) -> void:
	if _road_job:
		if allow_defer and not WorkerThreadPool.is_task_completed(_road_job.task):
			# Mudança para uma região sem cobertura (teleporte): monta agora.
			var move := (c - _graph_center).abs()
			if graph and maxi(move.x, move.y) <= 1:
				return
		WorkerThreadPool.wait_for_task_completion(_road_job.task)
		if _road_job.center == c:
			graph = _road_job.graph
			lanes = _road_job.lanes
			_graph_center = c
		_road_job = null
	if graph and c == _graph_center:
		return
	var radius := int(cfg.get("raio_grafo", 2))
	var step := (c - _graph_center).abs()
	var job := RoadJob.new()
	job.center = c
	# Ao cruzar a divisa, ainda temos duas células de vias adiante: usa-as até
	# terminar o grafo vizinho. Prime e saltos maiores exigem a região correta já.
	if allow_defer and graph and radius >= 2 and maxi(step.x, step.y) == 1:
		job.task = WorkerThreadPool.add_task(job.build.bind(data, radius, traffic_cfg), true, "vias_da_regiao")
		_road_job = job
		return
	job.build(data, radius, traffic_cfg)
	graph = job.graph
	lanes = job.lanes
	_graph_center = c


func _refresh(c: Vector2i, allow_defer := false) -> void:
	_walk_clearance.clear()
	_jobs_near.clear()
	_shops_near.clear()
	_fronts.clear()
	_doors_by_id.clear()
	# Só o último prédio pode estar em montagem. Ao trocar a ordem, recomeça esse prédio
	# com os apelidos de quem de fato foi criado, sem gastar apelidos ao cancelar.
	if not _jobs.is_empty():
		_jobs[-1].batch = null
	var r := int(cfg.get("raio_celulas", 1))
	var rw := maxi(int(cfg.get("raio_preparo", r + 1)), r)
	_update_graph(c, allow_defer)
	# Os índices de conveniência pertencem à vizinhança, inclusive o anel de preparo.
	# Em uma viagem longa não é preciso reter os prédios de todas as cidades visitadas.
	for cache: Dictionary in [_work_cache, _area_cache, _beach_cache]:
		for key: Vector2i in cache.keys():
			var dist := (key - c).abs()
			if maxi(dist.x, dist.y) > rw + 5:
				cache.erase(key)
	var want: Dictionary = {}
	var warm: Dictionary = {}
	for dz in range(-rw, rw + 1):
		for dx in range(-rw, rw + 1):
			var k := c + Vector2i(dx, dz)
			if absi(dx) <= r and absi(dz) <= r:
				want[k] = true
			else:
				warm[k] = true
	# Uma passagem pela fila, mesmo quando um salto troca as 25 células de uma vez.
	var remaining: Array[BuildingJob] = []
	for j: BuildingJob in _jobs:
		if j.active and want.has(j.cell):
			remaining.append(j)
		elif warm.has(j.cell) and not by_building.has(int(j.building["id"])):
			# Mesmo saindo do raio ativo com o prédio incompleto, termina o preparo.
			j.active = false
			remaining.append(j)
	_jobs = remaining
	# Cruzar a fronteira da célula da casa não encerra a viagem do morador.
	# Até sair da vista, guarda a família no anel de preparo e só simula o visitante.
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for p: Person in _near:
		var home := _home_cell(p)
		if want.has(home):
			continue
		var d2 := Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length_squared()
		if p.on_screen and p.state != Person.AWAY and game.npcs.retain_body(p.id, _in_range(cam, p.pos, d2, true), d2, 0.0):
			_visiting[p.id] = p
			warm[home] = true
		else:
			_visiting.erase(p.id)
			p.on_screen = false
			_drop_body(p.id)
	for k: Vector2i in _active_cells.keys():
		if not want.has(k):
			_deactivate(k, warm.has(k))
	for k: Vector2i in _warm.keys():
		if not want.has(k) and not warm.has(k):
			_forget(k)
	var order: Array = want.keys() + warm.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
	for k: Vector2i in order:
		if want.has(k) and not _active_cells.has(k):
			_activate(k)
		elif warm.has(k) and not _warm.has(k):
			_warm[k] = true
			_enqueue(k, false)
	_sort_jobs()
	people = people.filter(func(p: Person) -> bool: return _active_cells.has(_home_cell(p)) or _visiting.has(p.id))
	_near = _near.filter(func(p: Person) -> bool: return _active_cells.has(_home_cell(p)) or _visiting.has(p.id))
	_priority.clear()
	_far_i = 0


## Monta já (sem orçamento) as células ativas em volta de `pos`: para a abertura e o teletransporte.
func prime(pos: Vector3, radius := 1.0e9) -> void:
	_opening = _opening or pos.distance_squared_to(focus) > 250.0 * 250.0
	focus = pos
	_center = CostaVerde.cell_of(pos)
	_refresh(_center)
	var rest: Array[BuildingJob] = []
	for j: BuildingJob in _jobs:
		if j.active and j.distance_sq <= radius * radius:
			_job(j)
		else:
			rest.append(j)
	_jobs = rest


func _activate(k: Vector2i) -> void:
	_active_cells[k] = true
	_warm.erase(k)
	_enqueue(k, true)


func _enqueue(k: Vector2i, run: bool) -> void:
	## Põe na fila os prédios residenciais da célula; com `run`, os moradores também acordam.
	var homes: Array[int] = []
	_homes[k] = homes
	for b: Dictionary in data.buildings_in_cell(k.x, k.y):
		if CostaVerde.cell_of(Vector3(float(b["x"]), 0, float(b["z"]))) != k:
			continue
		if data.pa_rect.has_point(Vector2(float(b["x"]), float(b["z"]))):
			continue
		var kind: String = kinds[int(b["kind"])] if int(b["kind"]) < kinds.size() else ""
		if not kind in RESIDENTIAL_KINDS:
			continue
		homes.append(int(b["id"]))
		var j := BuildingJob.new()
		j.cell = k
		j.building = b
		j.kind = kind
		j.active = run
		_jobs.append(j)


func _sort_jobs() -> void:
	## Primeiro quem acorda (célula ativa), depois quem só se prepara; em cada grupo, o mais perto.
	## A fila fica de trás para a frente (o próximo é o último: pop_back não move o resto).
	for j: BuildingJob in _jobs:
		j.distance_sq = Vector2(float(j.building["x"]) - focus.x, float(j.building["z"]) - focus.z).length_squared()
	_jobs.sort_custom(func(a: BuildingJob, b: BuildingJob) -> bool:
		return b.active if a.active != b.active else a.distance_sq > b.distance_sq)


## Quantos prédios de célula ativa a menos de `radius` do foco ainda esperam as famílias.
func near_jobs(radius: float) -> int:
	# A tela de carga também espera as primeiras malhas já encomendadas.
	# O tempo máximo continua definido pela própria tela.
	var n := _body_jobs.size() if _opening and game.npcs.bodies.size() < NpcManager.MAX_JOBS * 3 else 0
	var r2 := radius * radius
	for i in range(_jobs.size() - 1, -1, -1):
		var j: BuildingJob = _jobs[i]
		if not j.active:
			break
		if Vector2(float(j.building["x"]) - focus.x, float(j.building["z"]) - focus.z).length_squared() <= r2:
			n += 1
	return n


func _drain(budget_us: float) -> void:
	var deadline := Time.get_ticks_usec() + int(budget_us)
	while not _jobs.is_empty() and Time.get_ticks_usec() < deadline:
		if not _job(_jobs[-1], deadline):
			break
		_jobs.pop_back()


func _job(j: BuildingJob, deadline := 0) -> bool:
	# Sem prazo, prime monta tudo de uma vez. Com prazo, retoma da família ou pessoa seguinte.
	if not (_active_cells if j.active else _warm).has(j.cell):
		return true
	var bid := int(j.building["id"])
	if not by_building.has(bid) and not _populate(j, deadline):
		return false
	if j.active:
		var ids: Array = by_building[bid]
		while j.awake < ids.size():
			if deadline and Time.get_ticks_usec() >= deadline:
				return false
			var p: Person = by_id[ids[j.awake]]
			j.awake += 1
			if _visiting.erase(p.id):
				continue  # ainda está em people, com o trajeto em andamento
			people.append(p)
			if p.state != Person.DEAD:
				_settle_now(p)
	return true


func _deactivate(k: Vector2i, keep_families := false) -> void:
	_active_cells.erase(k)
	if not keep_families:
		_forget(k)
		return
	_warm[k] = true


func _forget(k: Vector2i) -> void:
	## Sai do anel preparado: as famílias somem (voltam iguais, pela semente do prédio), menos as
	## que têm alguém marcado (ferido, morto, assaltado).
	_warm.erase(k)
	for bid: int in _homes.get(k, []):
		var ids: Array = by_building.get(bid, [])
		var keep := false
		for id: int in ids:
			if touched.has(id):
				keep = true
				break
		if not keep and not ids.is_empty():
			for id: int in ids:
				by_id.erase(id)
			by_building.erase(bid)
	_homes.erase(k)


func _home_cell(p: Person) -> Vector2i:
	return p.get_meta("cell", Vector2i(1 << 20, 0))


func _door_by_id(bid: int) -> Vector3:
	if not _doors_by_id.has(bid):
		_doors_by_id[bid] = _door(data.building(bid))
	return _doors_by_id[bid]


func _door(b: Dictionary) -> Vector3:
	var rot := float(b["rot"])
	var fwd := Basis(Vector3.UP, rot) * Vector3(0, 0, float(b["d"]) * 0.5 + 0.8)
	var x := float(b["x"]) + fwd.x
	var z := float(b["z"]) + fwd.z
	return Vector3(x, data.height(x, z), z)


func _populate(j: BuildingJob, deadline: int) -> bool:
	var bid := int(j.building["id"])
	if j.batch == null:
		j.batch = FamilyBatch.new()
		var fresh := j.batch
		fresh.random.seed = hash(bid * 7919 + int(DB.cfg("semente", 2026)))
		fresh.nicks = _nick_history.get(bid, _body_nicks).duplicate()
		var spec: Array = (cfg.get("familias", {}) as Dictionary).get(j.kind, [1, 1])
		fresh.count = int(spec[0])
		if spec.size() >= 3:
			fresh.count = clampi(int(j.building["floors"]) * int(spec[1]), 1, int(spec[2]))
		elif spec.size() == 2:
			fresh.count = fresh.random.randi_range(int(spec[0]), int(spec[1]))
		fresh.door = _door(j.building)
		fresh.address = _address(fresh.door)
		fresh.profile = profile_of(j.building)
		if is_office(j.building):
			fresh.count = 0                 # prédio de escritórios: ninguém mora lá
	var batch := j.batch
	# A primeira busca de empregos lê 81 células. Divide também esta parte, na mesma
	# ordem usada no sorteio, sem publicar uma lista de empregos incompleta.
	var c := CostaVerde.cell_of(batch.door)
	if not _jobs_near.has(c):
		while batch.work_cell < 81:
			if deadline and Time.get_ticks_usec() >= deadline:
				return false
			var i := batch.work_cell
			batch.options.append_array(_work_in(c + Vector2i(i % 9 - 4, i / 9 - 4)))
			batch.work_cell += 1
		_jobs_near[c] = batch.options
	while batch.index < batch.count and batch.residents.size() < PER_BUILDING:
		if deadline and Time.get_ticks_usec() >= deadline:
			return false
		_add_family(batch, j.cell, bid)
		batch.index += 1
	var ids: Array = []
	var district := data.building_district(j.building)
	for p: Person in batch.residents:
		p.set_meta("bairro_origem", district)
		by_id[p.id] = p
		ids.append(p.id)
	by_building[bid] = ids
	residents_ready.emit(bid)
	# O limite de apelidos altera quantos números aleatórios _nickname consome. Ao
	# voltar, repete a contagem da primeira visita e não reserva o apelido duas vezes.
	# Prédios compartilham a mesma tabela até que alguém ganhe um apelido novo.
	if not _nick_history.has(bid):
		_nick_history[bid] = _body_nicks
		if _body_nicks != batch.nicks:
			_body_nicks = batch.nicks
	j.batch = null
	return true


func _add_family(batch: FamilyBatch, cell: Vector2i, bid: int) -> void:
	var old_rng := rng
	var old_nicks := _body_nicks
	rng = batch.random
	_body_nicks = batch.nicks
	var fam := _family(rng, batch.profile)
	var unit := "casa" if batch.count == 1 else "%d" % (101 + batch.index)
	var fam_ids: Array = []
	if fam.size() + batch.residents.size() > PER_BUILDING:
		fam.resize(PER_BUILDING - batch.residents.size())
	for p: Person in fam:
		p.id = ID0 + bid * PER_BUILDING + batch.residents.size()
		p.home_bid = -1
		p.home_unit = unit
		p.household = -1
		p.pos = batch.door
		var renda: Array = batch.profile.get("renda", [20, 400])
		p.money = rng.randi_range(int(renda[0]), int(renda[1])) if p.is_adult() else rng.randi_range(0, 30)
		p.set_meta("perfil", String(batch.profile.get("nome", "padrao")))
		p.set_meta("regiao", true)
		p.set_meta("predio", bid)
		p.set_meta("porta", batch.door)
		p.set_meta("cell", cell)
		p.set_meta("endereco", batch.address)
		fam_ids.append(p.id)
		batch.residents.append(p)
	for p: Person in fam:
		p.set_meta("familia", fam_ids)
		_give_work(p, rng, batch.door)
	_body_nicks = old_nicks
	rng = old_rng


func _family(r: RandomNumberGenerator, prof: Dictionary = {}) -> Array:
	## Quem mora junto, pelo perfil do bairro (vida.json: perfis_bairro): casal com ou sem filhos,
	## casal de idosos, mãe ou pai criando sozinho, quem mora só e quem divide (república).
	var surname: String = _family_name()
	var out: Array = []
	var kids: Array = prof.get("filhos", [0, 3])
	var ages: Array = prof.get("idade_casal", [23, 66])
	var kind := _weighted_key(r, prof.get("tipos", {"casal": 58, "idosos": 14, "solo_filhos": 10, "sozinho": 14, "republica": 4}))
	match kind:
		"casal":
			var age_a := r.randi_range(int(ages[0]), int(ages[1]))
			var a := _person("m" if r.randf() < 0.5 else "f", age_a, surname, null, null)
			var b2 := _person("f" if a.sex == "m" else ("m" if r.randf() < 0.85 else "f"), clampi(age_a + r.randi_range(-6, 6), 19, 80), surname, null, null)
			out = [a, b2]
			if age_a < 55:
				for k in r.randi_range(int(kids[0]), int(kids[1])):
					var kage := clampi(age_a - r.randi_range(19, 36), 0, 17)
					out.append(_person("m" if r.randf() < 0.5 else "f", kage, surname, a, b2))
			if r.randf() < float(prof.get("avo", 0.12)):
				out.append(_person("f" if r.randf() < 0.7 else "m", r.randi_range(66, 88), _family_name(), null, null))
		"idosos":
			out = [_person("m", r.randi_range(64, 86), surname, null, null), _person("f", r.randi_range(60, 84), surname, null, null)]
		"solo_filhos":
			var age_a := r.randi_range(maxi(19, int(ages[0]) - 2), mini(52, int(ages[1])))
			var a := _person("f" if r.randf() < 0.8 else "m", age_a, surname, null, null)
			out = [a]
			for k in r.randi_range(maxi(1, int(kids[0])), maxi(1, int(kids[1]))):
				out.append(_person("m" if r.randf() < 0.5 else "f", clampi(age_a - r.randi_range(17, 30), 0, 17), surname, a, a))
			if r.randf() < float(prof.get("avo", 0.12)):
				out.append(_person("f" if r.randf() < 0.75 else "m", clampi(age_a + r.randi_range(20, 30), 56, 88), surname, null, null))
		"republica":
			for k in r.randi_range(2, 4):
				out.append(_person("m" if r.randf() < 0.5 else "f", r.randi_range(18, 30), surname if k == 0 else _family_name(), null, null))
		_:
			var a := _person("m" if r.randf() < 0.5 else "f", r.randi_range(maxi(19, int(ages[0]) - 4), mini(80, int(ages[1]) + 10)), surname, null, null)
			out = [a]
			if r.randf() < 0.3:
				out.append(_person("m" if r.randf() < 0.5 else "f", clampi(a.age + r.randi_range(-4, 4), 19, 45), _family_name(), null, null))
	return out


static func _weighted_key(r: RandomNumberGenerator, table: Dictionary) -> String:
	var total := 0.0
	for k: String in table:
		total += float(table[k])
	var x := r.randf() * total
	for k: String in table:
		x -= float(table[k])
		if x <= 0.0:
			return k
	return table.keys()[0] if not table.is_empty() else ""


## Perfil de quem mora no prédio, pelo estilo do bairro (o campo vale para sítio e celeiro).
## O "nome" é a chave usada.
func profile_of(b: Dictionary) -> Dictionary:
	var profiles: Dictionary = cfg.get("perfis_bairro", {})
	var kind: String = kinds[int(b["kind"])] if int(b["kind"]) < kinds.size() else ""
	var key := ""
	if kind in ["sitio", "celeiro"]:
		key = "campo"
	else:
		var d := data.building_district(b)
		key = String(d.get("estilo", ""))
	if not profiles.has(key):
		key = "padrao"
	var out: Dictionary = profiles.get(key, {}).duplicate()
	out["nome"] = key
	return out


const OFFICE_PLAN := "res://scripts/world/costa_verde/office_plan.gd"
var _office_plan: Object = null


## Prédio de escritórios (vida.json: escritorios, fração por estilo do bairro e tipo): gente trabalha, ninguém mora.
func is_office(b: Dictionary) -> bool:
	# Regra única com o fio dos prédios: quando existe o OfficePlan (planta de escritório), ele decide
	# (usa esta mesma regra do vida.json e acrescenta os prédios de vidro).
	if _office_plan == null and ResourceLoader.exists(OFFICE_PLAN):
		_office_plan = (load(OFFICE_PLAN) as GDScript).call("of", data, CivicPlan.of(data, InteriorStreamer.REGIONS))
	if _office_plan != null and not (_office_plan.get("by_id") as Dictionary).is_empty():
		return not (_office_plan.call("info", int(b["id"])) as Dictionary).is_empty()
	var oc: Dictionary = cfg.get("escritorios", {})
	var kind: String = kinds[int(b["kind"])] if int(b["kind"]) < kinds.size() else ""
	var estilo := String(data.building_district(b).get("estilo", ""))
	var share := float(oc.get("estilos", {}).get(estilo, {}).get(kind, 0.0))
	return share >= 1.0 or (share > 0.0 and float(posmod(hash(int(b["id"]) * 2654435761), 1000)) / 1000.0 < share)


func _person(sex: String, age: int, surname: String, pa: Person, pb: Person) -> Person:
	var p: Person = _make_person(sex, age, surname, pa, pb)
	people.pop_back()                     # _make_person acaba de colocar o novo morador no fim
	return p


func _address(door: Vector3) -> String:
	var nm := costa.place_name(door)
	var num := 10 + (absi(int(door.x * 7.0 + door.z * 13.0)) % 1990)
	return "%s, %d" % [nm, num] if nm != "" else "s/n"


func _give_work(p: Person, r: RandomNumberGenerator, home: Vector3) -> void:
	if p.age >= 6 and p.age < 18:
		var sc := _nearest_area(home, "escola", 2500.0)
		p.job = "estudante"
		if not sc.is_empty():
			p.set_meta("trabalho", {"pos": sc["pos"], "nome": "escola", "dentro": true})
			p.set_meta("turno", 0 if r.randf() < 0.5 else 1)
		return
	if p.age < 18 or p.age >= 68:
		p.job = "aposentado" if p.age >= 60 else ""
		return
	var prof: Dictionary = (cfg.get("perfis_bairro", {}) as Dictionary).get(String(p.get_meta("perfil", "padrao")), {})
	if r.randf() < float(prof.get("desemprego", 0.14)):
		p.job = "desempregado" if r.randf() < 0.6 else "do lar"
		return
	var c := CostaVerde.cell_of(home)
	var options: Array = _jobs_near[c]
	var emp: Dictionary = cfg.get("empregos", {})
	var office := false
	if not options.is_empty() and r.randf() < float(prof.get("local", 0.72)):
		var o: Array = _pick_workplace(options, r)
		var jobs: Array = emp.get(o[1], ["trabalhador"])
		p.job = jobs[r.randi() % jobs.size()]
		p.set_meta("trabalho", {"pos": _door_by_id(int(o[0])), "nome": String(o[1]), "dentro": true, "bid": int(o[0])})
		office = String(o[1]) == "escritorio"
	else:
		var far: Array = prof.get("longe", cfg.get("emprego_longe", ["trabalhador"]))
		p.job = far[r.randi() % far.size()]
		var ang := r.randf() * TAU
		var q := home + Vector3(cos(ang), 0, sin(ang)) * r.randf_range(1500.0, 4000.0)
		p.set_meta("trabalho", {"pos": q, "nome": "longe", "dentro": true, "longe": true})
	p.set_meta("entrada", r.randf_range(6.0, 9.5) * 60.0)
	p.set_meta("horas", r.randf_range(7.5, 9.5) * 60.0)
	p.set_meta("folga_sabado", r.randf() < 0.6)
	if office:
		# escritório: horário comercial, de segunda a sexta
		var oc: Dictionary = cfg.get("escritorios", {})
		var w: Array = oc.get("entrada", [7.75, 9.5])
		p.set_meta("entrada", r.randf_range(float(w[0]), float(w[1])) * 60.0)
		p.set_meta("horas", float(oc.get("horas", 9.0)) * 60.0)
		p.set_meta("folga_sabado", true)
	routine.assign_work(p)                # plantão noturno, ambulante (sorteio próprio)


## Sorteia o local de trabalho entre os de perto; prédio de escritórios pesa pelos andares.
func _pick_workplace(options: Array, r: RandomNumberGenerator) -> Array:
	var oc: Dictionary = cfg.get("escritorios", {})
	var per := float(oc.get("vagas_por_andar", 1.5))
	var cap := float(oc.get("vagas_max", 24))
	var total := 0.0
	var weights := PackedFloat32Array()
	for o: Array in options:
		var w := 1.0
		if String(o[1]) == "escritorio":
			w = clampf(float(data.building(int(o[0])).get("floors", 1)) * per, 1.0, cap)
		weights.append(w)
		total += w
	var x := r.randf() * total
	for i in options.size():
		x -= weights[i]
		if x <= 0.0:
			return options[i]
	return options[options.size() - 1]


func _work_in(c: Vector2i) -> Array:
	if _work_cache.has(c):
		return _work_cache[c]
	var out: Array = []
	var emp: Dictionary = cfg.get("empregos", {})
	var civic := CivicPlan.of(data, InteriorStreamer.REGIONS)
	var commerce := CommercePlan.of(data, civic)
	for b: Dictionary in data.buildings_in_cell(c.x, c.y):
		var kind: String = kinds[int(b["kind"])] if int(b["kind"]) < kinds.size() else ""
		# prédio de serviço (hospital, escola, delegacia...): emprego pelo uso, não pela caixa do mapa
		var ci := civic.info(int(b["id"]))
		if not ci.is_empty():
			kind = String(ci["uso"])
		else:
			# comércio de bairro (padaria, bar, oficina...): emprego pelo tipo da loja
			var shop := commerce.kind_of(int(b["id"]))
			if shop != "":
				kind = shop
			elif is_office(b):
				kind = "escritorio"
		if emp.has(kind) and CostaVerde.cell_of(Vector3(float(b["x"]), 0, float(b["z"]))) == c:
			out.append([int(b["id"]), kind])
	_work_cache[c] = out
	return out


func _areas_near(c: Vector2i) -> Array:
	if _area_cache.has(c):
		return _area_cache[c]
	var out: Array = []
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			for a: Dictionary in data.areas_in_cell(c.x + dx, c.y + dz):
				if CostaVerde.cell_of(Vector3(float(a["x"]), 0, float(a["z"]))) == c + Vector2i(dx, dz):
					out.append(a)
	_area_cache[c] = out
	return out


func _nearest_area(p: Vector3, tipo: String, max_d: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_d
	for a: Dictionary in _areas_near(CostaVerde.cell_of(p)):
		if not String(a["tipo"]).begins_with(tipo):
			continue
		var d := Vector2(float(a["x"]) - p.x, float(a["z"]) - p.z).length()
		if d < bd:
			bd = d
			best = a
	if best.is_empty():
		return {}
	var q := Vector3(float(best["x"]), 0, float(best["z"]))
	q.y = data.height(q.x, q.z)
	return {"pos": q, "area": best}


# ------------------------------------------------------------------ agenda

func _plan(p: Person, day: int) -> Array:
	## Lugares do dia: [[início em minutos do dia, lugar], ...]. Lugar = {pos, nome, dentro, longe?,
	## rotulo?, ida?, faz?, centro?, junto?, passo?}. Quem monta é a Routine (data/life/rotina.json).
	return routine.plan(p, day)


func _nearest_beach(p: Vector3, max_d: float) -> Dictionary:
	var c := CostaVerde.cell_of(p)
	var key := Vector2i(c.x, c.y)
	if not _beach_cache.has(key):
		var best: Dictionary = {}
		var bd := max_d
		for dz in range(-6, 7):
			for dx in range(-6, 7):
				for bp: Dictionary in data.beach_points_in_cell(c.x + dx, c.y + dz):
					var d := Vector2(float(bp["x"]) - p.x, float(bp["z"]) - p.z).length()
					if d < bd:
						bd = d
						best = bp
		_beach_cache[key] = best
	return _beach_cache[key]


func _beach_spot(bp: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var nn := Vector3(float(bp["nx"]), 0, float(bp["nz"]))
	var tt := Vector3(-nn.z, 0, nn.x)
	var q := Vector3(float(bp["x"]), 0, float(bp["z"])) + nn * float(bp["w"]) * r.randf_range(0.2, 0.75) + tt * r.randf_range(-60.0, 60.0)
	q.y = data.height(q.x, q.z)
	if q.y < 0.25:
		q = Vector3(float(bp["x"]), 0, float(bp["z"])) + nn * float(bp["w"]) * 0.5
		q.y = data.height(q.x, q.z)
	return {"pos": q, "nome": "Na praia", "dentro": false}


func _spot(a: Dictionary, r: RandomNumberGenerator, label: String) -> Dictionary:
	var ar: Dictionary = a["area"]
	var bas := Basis(Vector3.UP, float(ar["rot"]))
	var o := bas * Vector3(r.randf_range(-0.4, 0.4) * float(ar["w"]), 0, r.randf_range(-0.4, 0.4) * float(ar["d"]))
	var q: Vector3 = a["pos"] + o
	q.y = data.height(q.x, q.z)
	return {"pos": q, "nome": label, "dentro": false}


## Compartilha a busca da fachada entre as famílias da mesma quadra.
func shop_front(origin: Vector3) -> int:
	var tile := Vector2i(floori(origin.x / 24.0), floori(origin.z / 24.0))
	if _fronts.has(tile):
		return _fronts[tile]
	var center := Vector3(tile.x * 24.0 + 12.0, 0, tile.y * 24.0 + 12.0)
	var c := CostaVerde.cell_of(center)
	var best := -1
	var dist := INF
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for o: Array in _work_in(c + Vector2i(dx, dz)):
				if o[1] != "comercio":
					continue
				var door := _door_by_id(int(o[0]))
				var d := Vector2(door.x - center.x, door.z - center.z).length_squared()
				if d < dist:
					best = int(o[0])
					dist = d
	_fronts[tile] = best
	return best


func _errand(home: Vector3, r: RandomNumberGenerator) -> Dictionary:
	var c := CostaVerde.cell_of(home)
	if not _shops_near.has(c):
		var shops: Array = []
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for o: Array in _work_in(c + Vector2i(dx, dz)):
					if o[1] == "comercio" or o[1] == "posto":
						shops.append(o)
		_shops_near[c] = shops
	var best: Array = _shops_near[c]
	if best.is_empty():
		return {}
	var o: Array = best[r.randi() % best.size()]
	return {"pos": _door_by_id(int(o[0])), "nome": "comércio", "dentro": true, "bid": int(o[0])}


func _now_place(p: Person, now: float) -> Array:
	## [lugar de agora, minuto absoluto em que ele muda]
	var day := int(floor(now / DAY))
	var t := now - day * DAY
	var plan := _plan(p, day)
	var cur: Dictionary = plan[0][1]
	var until := (day + 1) * DAY
	for i in plan.size():
		if float(plan[i][0]) <= t:
			cur = plan[i][1]
			until = (day * DAY + float(plan[i + 1][0])) if i + 1 < plan.size() else (day + 1) * DAY
	if cur.has("bid") and cur.get("dentro", true) and routine.cfg.get("ronda", {}).has(p.job):
		var work: Dictionary = p.get_meta("trabalho", {})
		if cur.bid == work.get("bid") and cur.get("nome") == work.get("nome"):
			return routine.duty(p, cur, now, until)
	return [cur, until]


static func _scheduled(p: Person) -> bool:
	# Feridos, passageiros, pessoas em fuga e interações em curso têm sua
	# própria conclusão. Só a agenda comum pode pular etapas já encerradas.
	if not p.swim.is_empty() or not p.ride.is_empty():
		return false
	if p.state == Person.AWAY or p.state == Person.IDLE:
		return true
	return (p.state == Person.WALK or p.state == Person.ACT) and p.goal.get("act") in ["lugar", "ir", "conversar"]


func _settle_now(p: Person) -> void:
	## Ao entrar na área: põe a pessoa onde a agenda diz. Quem está saindo de casa agora já aparece
	## andando na calçada.
	p.sim_f = Engine.get_process_frames()
	p.sim_t = Clock.minutes
	p.goal = {}
	p.halt = false
	p.running = false
	p.pace = 1.0
	p.path.clear()
	p.path_i = 0
	p.line_t = 0.0
	p.line = ""
	if p.has_meta("travessia"):
		p.remove_meta("travessia")
	var np := _rain_check(p, _now_place(p, Clock.minutes))
	var place: Dictionary = np[0]
	if not p.on_screen and place.get("dentro", true) and _resume_trip(p, place):
		return
	if place.get("longe", false):
		p.state = Person.AWAY
		p.act_until = np[1]
		p.label = "No trabalho"
		return
	p.pos = place["pos"]
	_arrive_at(p, place, np[1])


## A agenda marca a saída. Ao carregar a quadra, refaz só as viagens recentes
## que podem estar na vizinhança, pelo mesmo percurso e passo da simulação distante.
func _resume_trip(p: Person, place: Dictionary) -> bool:
	if not graph or _rain_out():
		return false
	var day := floori(Clock.minutes / DAY)
	var plan := _plan(p, day)
	var minute := Clock.minutes - day * DAY
	for i in range(plan.size() - 1, 0, -1):
		var elapsed := minute - float(plan[i][0])
		if elapsed < 0.0:
			continue
		var previous: Dictionary = plan[i - 1][1]
		if elapsed > 9.0 or previous.get("longe", false) or plan[i][1] != place:
			return false
		var start: Vector3 = previous.pos
		var distance := elapsed * Routine.FAR_SPEED
		if start.distance_squared_to(focus) > (distance + NpcManager.VIEW_LIMIT) ** 2 or start.distance_to(place.pos) * 1.65 < distance:
			return false
		p.state = Person.AWAY if previous.get("dentro", true) else Person.ACT
		p.pos = start
		p.set_meta("predio_atual", _place_building(p, previous))
		_next(p)
		if p.state == Person.WALK:
			_step(p, 0.0, elapsed)
		return true
	return false


func _rain_out() -> bool:
	return Weather.current != null and Weather.current.rain > float(routine.cfg.get("chuva_fica_em_casa", 0.3))


func _storm() -> bool:
	return Weather.current != null and Weather.current.rain >= float(routine.cfg.get("chuva_recolher", 0.8))


func _weather_changed(place: Dictionary) -> bool:
	if place.get("plantao", false):
		return _storm()
	if place.get("abrigo", false):
		return _storm() or not _rain_out()
	return _rain_out()


func _rain_check(p: Person, np: Array) -> Array:
	var place: Dictionary = np[0]
	if place.get("dentro", true) or not _rain_out():
		return np
	if place.get("plantao", false):
		# Em temporal, o funcionário continua o turno dentro do prédio.
		return [p.get_meta("trabalho"), np[1]] if _storm() else np
	var until := minf(float(np[1]), Clock.minutes + 20.0)
	if not _storm():
		var front := routine.shelter(p, place)
		if not front.is_empty():
			return [front, until]
	var home := {"pos": p.get_meta("porta"), "nome": "casa", "dentro": true, "rotulo": routine.label("chuva", "Em casa")}
	return [home, until]


func _arrive_at(p: Person, place: Dictionary, until: float) -> void:
	p.act_until = until
	p.running = false
	p.path = PackedVector3Array()
	p.path_i = 0
	if place.get("dentro", true):
		p.set_meta("predio_atual", _place_building(p, place))
		p.state = Person.AWAY
		var nm := String(place.get("nome", ""))
		p.label = "Em casa" if nm == "casa" else ("Na escola" if nm == "escola" else ("No trabalho" if nm != "comércio" else "Fazendo compras"))
		if String(place.get("rotulo", "")) != "":
			p.label = String(place["rotulo"])
		p.in_uniform = false
	else:
		p.state = Person.ACT
		p.label = String(place.get("rotulo", place.get("nome", "Passeando")))
		p.seat = 0.0
		p.yaw = float(p.id % 628) / 100.0
		p.in_uniform = place.get("plantao", false)
		place_life.arrive(p, place, until)


func _place_building(p: Person, place: Dictionary) -> int:
	if not place.get("dentro", true) or place.get("longe", false):
		return -1
	return int(p.get_meta("predio", -1)) if place.get("nome") == "casa" else int(place.get("bid", -1))


func _entrance(id: int) -> PackedVector3Array:
	if id < 0 or not game or not game.get("interiors"):
		return PackedVector3Array()
	var b: Building = game.interiors.building_for(id)
	if b == null:
		return PackedVector3Array()
	if not b.entry_path.is_empty():
		return b.entry_path.duplicate()
	if b.has_meta("main_door_local"):
		return PackedVector3Array([b.entrance_world, b.world_xf() * b.get_meta("main_door_local")])
	return PackedVector3Array()


## Cada acesso tem seu próprio percurso, da base até a soleira. A escada
## em zigue-zague pode passar sobre si mesma. A altura vem do lance que
## a pessoa está percorrendo, nunca de um raio que pode atingir o de cima.
func _route(p: Person, target: Vector3, exit: PackedVector3Array, entry: PackedVector3Array) -> void:
	var start := p.pos
	p.path = PackedVector3Array()
	if not exit.is_empty():
		exit.reverse()
		p.pos = exit[0]
		start = exit[-1]
		p.path.append_array(exit)
		p.goal["descida"] = exit.size()
	var end := entry[0] if not entry.is_empty() else target
	p.path.append_array(graph.walk_path(start, end) if graph else PackedVector3Array([end]))
	if not entry.is_empty():
		p.goal["subida"] = entry.size() - 1
		p.path.append_array(entry.slice(1))
	p.path_i = 0


static func _on_steps(p: Person) -> bool:
	return p.path_i < p.path.size() and (p.path_i < int(p.goal.get("descida", 0)) or p.path_i >= p.path.size() - int(p.goal.get("subida", 0)))


func _next(p: Person) -> void:
	var np := _rain_check(p, _now_place(p, Clock.minutes))
	var place: Dictionary = np[0]
	p.halt = false
	p.gait = routine.gait(p, place, Clock.minutes)
	var target: Vector3 = place["pos"]
	if place.get("longe", false) and graph:
		# vai a pé até a borda da região no rumo do trabalho e some de vista
		var dir := (target - p.pos)
		dir.y = 0
		if dir.length() < 1.0:
			dir = Vector3(1, 0, 0)
		var edge := p.pos + dir.normalized() * minf(dir.length(), graph.bounds.size.x * 0.48)
		target = edge
	if Vector2(target.x - p.pos.x, target.z - p.pos.z).length() < 3.0:
		if p.state == Person.AWAY and place.get("plantao", false):
			p.pos = target
		_arrive_at(p, place, np[1])
		return
	# quem tem carro e vai longe vai dirigindo (Commuters)
	var rt: RegionTraffic = game.get("region_traffic") if game else null
	if rt and rt.commuters and rt.commuters.try_drive(p, place, float(np[1]), target):
		return
	# sem carro, quem trabalha longe pega o ônibus no abrigo ou chama um táxi (RoadService)
	if p.has_meta("ponto"):
		p.remove_meta("ponto")                 # cansou de esperar: vai a pé mesmo
	if rt and rt.service and rt.service.try_ride(p, place, float(np[1]), target):
		return
	var exit_id := int(p.get_meta("predio_atual", -1)) if p.state == Person.AWAY else -1
	p.set_meta("predio_atual", -1)
	var entry_id := _place_building(p, place)
	p.goal = {"act": "ir", "place": place, "until": np[1]}
	_route(p, target, _entrance(exit_id), _entrance(entry_id))
	if entry_id >= 0 and not p.goal.has("subida"):
		p.goal["destino_predio"] = entry_id
	p.state = Person.WALK
	p.running = _rain_out() and p.age < 70  # na chuva, apressado
	# quem só passa pela área que você vê aparece às vezes; os outros passam sem corpo, no passo
	# da agenda (senão a rua perto da câmera junta gente que nunca chega). Quem sai junto decide junto.
	var key := int(place["grupo"]) * 31 + int(Clock.minutes / DAY) if place.has("grupo") else p.id * 92821 + int(np[1])
	p.goal["fantasma"] = float(posmod(hash(key), 1000)) / 1000.0 >= _foot_flow(target, place)
	var nm := String(place.get("nome", ""))
	if place.has("ida"):
		p.label = String(place["ida"])
	else:
		p.label = "Voltando para casa" if nm == "casa" else ("Indo para a escola" if nm == "escola" else ("Indo trabalhar" if nm in ["longe"] or (cfg.get("empregos", {}) as Dictionary).has(nm) else "Saindo"))


## Sorteio único por viagem, sem ligar/desligar a pessoa quando a hora muda.
func _foot_flow(target: Vector3, place: Dictionary) -> float:
	var flow := _passing_chance
	var hour := fposmod(Clock.minutes, DAY) / 60.0
	var curve: Array = cfg.get("fluxo_a_pe_hora", [])
	for i in range(1, curve.size()):
		if hour <= float(curve[i][0]):
			var t := inverse_lerp(float(curve[i - 1][0]), float(curve[i][0]), hour)
			flow *= lerpf(float(curve[i - 1][1]), float(curve[i][1]), t)
			break
	if place.has("fachada") or place.has("area") or place.get("nome") in cfg.get("polos_a_pe", []):
		flow *= 1.25
	if graph:
		var access := graph._access(target)
		if not access.is_empty():
			var edge: Vector2i = access.edge
			flow *= float(cfg.get("fluxo_a_pe_via", {}).get(str(graph.cls_of(edge.x, edge.y)), 1.0))
	return clampf(flow, 0.0, 1.0)


func _ground_pace(p: Person) -> float:
	## Areia fofa, restinga e mangue seguram o passo de quem está na tela (a fatia já faz isso).
	if not p.on_screen or data == null:
		return 1.0
	var bio := data.biome_at(p.pos.x, p.pos.z)
	if bio == WorldData.AREIA:
		return 0.55
	if bio == WorldData.RESTINGA:
		return 0.72
	if bio == WorldData.MANGUE:
		return 0.45
	return 1.0


func _step(p: Person, delta: float, dmin := 0.0) -> void:
	if p.rising > 0.0:
		p.rising -= delta
		return
	if p.state == Person.FLEE and not p.has_meta("fuga_ok"):
		# Fuga longa usa as calçadas da região. A curta desvia da parede mais próxima.
		p.set_meta("fuga_ok", true)
		touched[p.id] = true
		var q: Vector3 = p.goal.get("pos", p.pos)
		p.path = graph.walk_path(p.pos, q) if graph and p.pos.distance_to(q) > 15.0 else PackedVector3Array([q])
		p.path_i = 0
	# na tela anda no passo de verdade; longe da vista a agenda manda (80 m por minuto de jogo)
	var rem := (RUN if p.running else WALK) * delta * (p.pace if p.on_screen else 1.0) * _ground_pace(p)   # pace: Crowd
	if p.on_screen:
		# O primeiro ponto de uma rota costuma ser o próprio pé. Não adie a
		# checagem da travessia até já ter saído do meio-fio.
		while p.path_i < p.path.size():
			var dest := p.path[p.path_i]
			if Vector2(dest.x - p.pos.x, dest.z - p.pos.z).length_squared() > 0.0025:
				break
			p.path_i += 1
		if p.goal.has("destino_predio") and p.path_i == p.path.size() - 1 and p.pos.distance_squared_to(p.path[-1]) < 400.0:
			# O prédio de destino pode ter sido montado durante a viagem.
			var entry := _entrance(int(p.goal.destino_predio))
			p.goal.erase("destino_predio")
			if not entry.is_empty():
				p.path.resize(p.path.size() - 1)
				p.path.append_array(entry)
				p.goal["subida"] = entry.size() - 1
		if graph and p.path_i < p.path.size() and not _on_steps(p):
			_walk_clearance.prepare(p, data)
	p.halt = p.on_screen and p.state == Person.WALK and not _on_steps(p) and (_car_blocks(p) or _browsing(p))
	if p.halt:
		rem = 0.0
		p.pace = 0.0                       # parado de pé, não andando no lugar
	if not p.on_screen:
		rem = maxf(rem * FAR_MULT, 80.0 * dmin * (2.5 if p.running else 1.0))
	elif dmin > 0.5 and not p.halt:
		rem = maxf(rem, 80.0 * dmin)       # o tempo pulou (dormir, esperar): recupera o atraso
	var stairs := _on_steps(p)
	while rem > 0.0 and p.path_i < p.path.size():
		stairs = _on_steps(p)
		var t := p.path[p.path_i]
		var d := t - p.pos
		if not stairs:
			d.y = 0
		var dist := d.length()
		if dist > 0.05:
			p.yaw = atan2(d.x, d.z)
		if dist <= rem:
			p.pos = t if stairs else Vector3(t.x, p.pos.y, t.z)
			p.path_i += 1
			rem -= dist
			if p.on_screen and p.state == Person.WALK and dmin <= 0.5 and Clock.boost <= 1.0:
				break  # Decide no meio-fio antes de consumir o restante do passo.
		else:
			p.pos += d / dist * rem
			rem = 0.0
	if not stairs:
		p.pos.y = _ground(p.pos, p.on_screen)
	_unstick(p, delta)
	if p.path_i >= p.path.size():
		if p.state == Person.FLEE:
			p.remove_meta("fuga_ok")
			p.state = Person.IDLE
			p.running = false
			return
		var g: Dictionary = p.goal
		if String(g.get("act", "")) == "lugar":
			place_life.reached(p)
		elif g.has("place"):
			var pl: Dictionary = g["place"]
			if pl.get("longe", false):
				p.state = Person.AWAY
				p.act_until = float(g["until"])
				p.label = "No trabalho"
			else:
				_arrive_at(p, pl, float(g["until"]))
		elif g.has("then"):
			apply_then(p, g["then"])
		else:
			p.state = Person.IDLE


## A espera é por trecho, nunca pela rota inteira. O verde dos carros
## impede iniciar a travessia. Quando a luz muda no meio do caminho, quem
## já entrou termina de atravessar e os motoristas cedem.
func _car_blocks(p: Person) -> bool:
	if game == null or p.path_i >= p.path.size():
		return false
	var rt: RegionTraffic = game.region_traffic
	if rt == null or rt.net == null:
		return false
	var nxt := p.path[p.path_i]
	var step := nxt - p.pos
	step.y = 0.0
	var meters := step.length()
	if meters < 0.4:
		return false
	var fwd := step / meters
	var status: Dictionary = p.get_meta("travessia", {})
	var net_id := rt.net.get_instance_id()
	if status.get("destino") != nxt or status.get("rede") != net_id:
		var arm := rt.net.crossing_arm(p.pos, nxt)
		status = {"destino": nxt, "rede": net_id, "via": arm, "inicio": p.pos, "direcao": fwd, "entrou": false,
			"espera": false, "pede": false, "abriu": false, "olhar": rt.time, "consulta": 0.0}
		p.set_meta("travessia", status)
		if arm.x >= 0:
			# Uma breve conferência dos dois lados, até na chuva.
			status.olhar += Intent.look_delay(p)
			p.set_meta("gesto_rua", "olhar_faixa")
			p.yaw = atan2(fwd.x, fwd.z)
	if rt.time < float(status.consulta):
		return bool(status.espera)
	status.consulta = rt.time + 0.09 + 0.008 * (absi(p.id) % 5)
	var arm: Vector2i = status.via
	# Abrir espaço de lado na calçada não equivale a já estar na pista.
	if arm.x >= 0 and (p.pos - Vector3(status.inicio)).dot(status.direcao) >= 0.8:
		status.entrou = true
	var entering := arm.x >= 0 and not bool(status.entrou)
	var pace := Intent.crossing_pace(p)
	var red := false
	if entering:
		var j: LaneNet.Junction = rt.net.junctions[arm.x]
		if j.ctrl == "semaforo":
			# Não iniciar nos últimos segundos, especialmente se a pessoa anda devagar.
			var margin := clampf(meters / pace * 0.35, 1.5, 3.0)
			red = not rt.net.pedestrian_green(j, arm.y, rt.time, margin)
		if red and not bool(status.espera):
			rt.stats.espera_no_sinal += 1
	# Mesmo que pare diante de um risco na outra faixa, o motorista ainda vê a intenção.
	status.pede = bool(status.entrou) or (entering and not red)
	var risk := rt.crossing_risk(p.pos, fwd, bool(status.espera), meters, pace)
	var stopped := red or risk != 0 or rt.time < float(status.olhar)
	if absi(risk) == 2 and not red and rt.time >= float(p.get_meta("susto_ate", -1.0)):
		rt.stats.sustos += 1
		p.set_meta("susto_ate", rt.time + 9.0)
		p.set_meta("gesto_rua", "recuo_faixa")
		p.set_meta("lado_rua", signi(risk))
		status.olhar = rt.time + 0.65
		if p.mind:
			var mind := p.mind as Mind
			mind.feel("susto", 0.48)
			mind.feel("estresse", 0.25)
			mind.remember(Clock.minutes, "susto_rua", _line("lembranca_travessia"), 0.42, -0.34, -2, p.pos)
		if p.is_adult() and p.line_t <= 0.0:
			p.say(_line("susto_travessia"), 2.2)
	if risk != 0 and not red:
		status.abriu = true
		p.yaw = atan2(fwd.x, fwd.z)
	if not stopped and bool(status.abriu):
		status.abriu = false
		if entering and p.is_adult() and rt.time > float(p.get_meta("susto_ate", -1.0)) and rt.driver_stopped(p.pos, fwd):
			p.set_meta("gesto_rua", "agradecer_faixa")
			if p.id % 3 == 0 and p.line_t <= 0.0:
				p.say(_line("agradecer_travessia"), 1.5)
	status.espera = stopped
	return stopped


func _browsing(p: Person) -> bool:
	## Adulto para um instante na calçada (vitrine, conversa que já acabou de começar). Não
	## trava a agenda: o caminho continua de onde parou.
	if p.age < 16 or p.running:
		return false
	var street: Dictionary = p.get_meta("travessia", {})
	if not street.is_empty() and street.via.x >= 0:
		return false
	var until := float(p.get_meta("vitrine", 0.0))
	var now := Time.get_ticks_msec() * 0.001
	if now < until:
		return true
	if p.id % 6 != 0:
		return false
	if int(now) % 23 != p.id % 23:
		return false
	p.set_meta("vitrine", now + 2.4)
	return true


func _unstick(p: Person, delta: float) -> void:
	## Se a rota não anda (quina, gente parada, ponto em cima de outro), pula o ponto.
	if p.state != Person.WALK or p.path_i >= p.path.size():
		p.set_meta("preso", 0.0)
		return
	if p.on_screen and (p.halt or p.pace < 0.12):
		p.set_meta("preso", 0.0)
		p.set_meta("px", p.pos.x)
		p.set_meta("pz", p.pos.z)
		return
	var sx := float(p.get_meta("px", p.pos.x))
	var sz := float(p.get_meta("pz", p.pos.z))
	# Meça o avanço acumulado desde o último marco. A pé a 60 Hz
	# nunca se percorrem 12 cm por quadro, então a regra antiga pulava
	# um ponto a cada 1,6 s mesmo andando normalmente.
	var moved := Vector2(p.pos.x - sx, p.pos.z - sz).length()
	var stall := float(p.get_meta("preso", 0.0)) + delta
	if moved > 0.12 or not p.has_meta("px") or stall > 1.6:
		if stall > 1.6 and moved <= 0.12 and not _on_steps(p):
			p.path_i += 1
		stall = 0.0
		p.set_meta("px", p.pos.x)
		p.set_meta("pz", p.pos.z)
	p.set_meta("preso", stall)


func _ground(q: Vector3, precise: bool) -> float:
	if precise:
		if _space == null and holder.is_inside_tree():
			_space = holder.get_world_3d().direct_space_state
		if _space:
			var rq := PhysicsRayQueryParameters3D.create(Vector3(q.x, q.y + 3.0, q.z), Vector3(q.x, q.y - 6.0, q.z), 1)
			var hit := _space.intersect_ray(rq)
			if hit:
				return (hit["position"] as Vector3).y
	return data.height(q.x, q.z)


# ------------------------------------------------------------------ corpos na tela

func _in_range(cam: Camera3D, pos: Vector3, d2: float, existing: bool) -> bool:
	var radius := NpcManager.R_OUT if existing else NpcManager.R_IN
	return d2 < radius * radius or (cam != null and d2 < NpcManager.VIEW_LIMIT * NpcManager.VIEW_LIMIT and NpcManager.keep_in_view(cam, pos, focus, existing))


func _bodies() -> void:
	var npcs: NpcManager = game.npcs
	var mine := 0
	for id in npcs.bodies:
		if int(id) >= ID0:
			mine += 1
	var want: Array = []
	var at_capacity := mine >= int(cfg.get("max_corpos", 60)) or npcs.bodies.size() >= NpcManager.MAX_BODIES
	var taken := {}
	var stalls := int(cfg.get("ambulantes_proximos", 4))
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var initial := _opening or _catch_up > 0
	if _opening and (not cam or not get_viewport().disable_3d) and near_jobs(150.0) == 0:
		_opening = false
	_near.clear()
	var jumped := _jump_frame == Engine.get_process_frames()
	var far2 := NpcManager.VIEW_LIMIT * NpcManager.VIEW_LIMIT
	for p: Person in people:
		if jumped and p.sim_f < _jump_frame and p.pos.distance_squared_to(focus) < 80.0 * 80.0:
			_priority.append(p)
		if p.state == Person.AWAY and not p.on_screen and p.line_t <= 0.0:
			continue
		var d2 := Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length_squared()
		if d2 > far2 and p.line_t <= 0.0 and not p.on_screen:
			# Além do alcance da câmera, sem corpo nem fala: nada a escolher (a maioria dos ~4 mil).
			continue
		var has := npcs.bodies.has(p.id)
		var queued := _body_jobs.has(p.id)
		var show := p.state != Person.AWAY and _in_range(cam, p.pos, d2, has or queued) and (has or queued or not _passing(p))
		if has and p.state != Person.AWAY:
			show = npcs.retain_body(p.id, show, d2, _street_elapsed)
		# Só quem tem corpo ou aguarda a malha precisa de chão preciso,
		# IA de travessia e um passo por quadro.
		p.on_screen = show and (has or queued)
		if p.on_screen or p.line_t > 0.0:
			_near.append(p)
		elif d2 < 80.0 * 80.0 and p.state == Person.ACT and p.goal.get("act") == "lugar" and p.sim_f >= _jump_frame:
			# A roda e o passeio continuam enquanto se prepara a malha.
			# Só postura e destino, na cadência menor da seleção de corpos.
			if Clock.minutes < p.act_until and not _weather_changed(p.goal.place):
				place_life.tick(p, _street_elapsed)
		if not show:
			if has:
				_drop_body(p.id)
				mine -= 1
			continue
		var tile := Vector2i(floori(p.pos.x / 1.15), floori(p.pos.z / 1.15))
		if has or queued:
			taken[tile] = true
			if p.goal.get("faz") == "vender":
				stalls -= 1
		elif not at_capacity and _body_jobs.size() < NpcManager.MAX_JOBS:
			# Uma família pode terminar de carregar com a praça já à vista.
			# Deixa o grupo entrar pelo caminho ou pelo limite da câmera.
			var meeting := float(p.get_meta("encontro_ate", -1.0)) > Clock.minutes
			if not meeting and not initial and cam and cam.is_position_in_frustum(p.pos + Vector3.UP):
				# Quem sai de uma porta pode entrar em cena. Um transeunte
				# ainda sem corpo não deve aparecer a meio caminho na tela.
				if p.goal.get("act") == "lugar" or (p.state == Person.WALK and (p.path.is_empty() or p.pos.distance_squared_to(p.path[0]) > 9.0)):
					continue
			# Um compromisso já confirmado ganha o próximo corpo disponível.
			var score := -1.0 if meeting else d2 * (0.67 if p.state == Person.WALK else 1.0)
			want.append([score, p, tile])
	for id: int in _visiting.keys():
		var visitor: Person = _visiting[id]
		if not visitor.on_screen:
			_visiting.erase(id)
			people.erase(visitor)
			_near.erase(visitor)
	var free := mini(int(cfg.get("max_corpos", 60)) - mine, NpcManager.MAX_BODIES - npcs.bodies.size() - npcs._jobs.size())
	var slots := mini(free, NpcManager.MAX_JOBS) - _body_jobs.size()
	if slots <= 0 or want.is_empty():
		return
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w: Array in want:
		if taken.has(w[2]):
			continue
		var p: Person = w[1]
		# Reserva vagas para chegadas no primeiro plano, sem expulsar ninguém.
		if free <= 10 and float(w[0]) > NpcManager.R_IN * NpcManager.R_IN:
			break
		if p.goal.get("faz") == "vender":
			if stalls <= 0:
				continue
			stalls -= 1
		taken[w[2]] = true
		if p.line_t <= 0.0:
			_near.append(p)
		p.on_screen = true
		_body_jobs[p.id] = HumanBuilder.start(p.current_looks(), p.in_uniform)
		slots -= 1
		free -= 1
		if slots == 0:
			break


func _passing(p: Person) -> bool:
	## Só passando (sem corpo): longe ainda do fim do caminho.
	if p.state != Person.WALK or not bool(p.goal.get("fantasma", false)) or p.path.is_empty():
		return false
	var end := p.path[p.path.size() - 1]
	return Vector2(end.x - p.pos.x, end.z - p.pos.z).length_squared() > NpcManager.R_OUT * NpcManager.R_OUT


func _finish_bodies() -> void:
	var npcs: NpcManager = game.npcs
	var spawned := 0
	for id: int in _body_jobs.keys():
		var job: HumanBuilder.BuildJob = _body_jobs[id]
		if not job.done():
			continue
		_body_jobs.erase(id)
		var p: Person = by_id.get(id)
		if p == null or not p.on_screen or p.state == Person.AWAY or npcs.bodies.has(id) or (not _active_cells.has(_home_cell(p)) and not _visiting.has(id)) or npcs.bodies.size() >= NpcManager.MAX_BODIES:
			if p and not npcs.bodies.has(id):
				p.on_screen = false
			job.drop()
			continue
		if not _on_steps(p) and p.bid < 0:
			p.pos.y = _ground(p.pos, true)
		var nb := NpcBody.new()
		holder.add_child(nb)
		nb.setup(p, self, job.take(), job.tag)
		npcs._update_visibility(nb)
		npcs.bodies[p.id] = nb
		spawned += 1
		if spawned >= NpcManager.SPAWN_PER_FRAME:
			break


func _exit_tree() -> void:
	if _road_job:
		WorkerThreadPool.wait_for_task_completion(_road_job.task)
		_road_job = null
	for id: int in _body_jobs:
		(_body_jobs[id] as HumanBuilder.BuildJob).drop()
	_body_jobs.clear()


func _drop_body(id: int) -> void:
	var npcs: NpcManager = game.npcs
	if npcs.bodies.has(id):
		var nb: NpcBody = npcs.bodies[id]
		if is_instance_valid(nb):
			nb.queue_free()
		npcs.bodies.erase(id)
		if by_id.has(id):
			(by_id[id] as Person).on_screen = false


# ------------------------------------------------------------------ o que a SimWorld chama

func kill(p: Person, by_player := true) -> void:
	touched[p.id] = true
	super.kill(p, by_player)
	for oid: int in p.get_meta("familia", []):
		var o: Person = by_id.get(oid)
		if o and o != p and o.state != Person.DEAD:
			o.remember(Clock.minutes, "Perdeu %s" % p.full_name())


func household_of(p: Person) -> Array:
	var out: Array = []
	for oid: int in p.get_meta("familia", []):
		if by_id.has(oid):
			out.append(by_id[oid])
	return out


func near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for p: Person in people:
		if p.state != Person.AWAY and p.pos.distance_to(pos) <= radius:
			out.append(p)
	return out


func mark(p: Person) -> void:
	## Assaltado, ferido, conversou com o jogador: não é esquecido ao sair da área.
	touched[p.id] = true


func family_text(p: Person) -> String:
	var tl: Array = []
	for oid: int in p.get_meta("familia", []):
		if oid == p.id or not by_id.has(oid):
			continue
		var o: Person = by_id[oid]
		var k := ""
		if o.age < 18 and p.age >= 18:
			k = "filho" if o.sex == "m" else "filha"
		elif p.age < 18 and o.age >= 18 and o.age - p.age >= 15:
			k = "pai" if o.sex == "m" else "mãe"
		elif absi(o.age - p.age) <= 15 and o.age >= 18 and p.age >= 18 and o.last == p.last:
			k = "cônjuge"
		elif o.age < 18 and p.age < 18:
			k = "irmão" if o.sex == "m" else "irmã"
		elif o.age >= 60 and p.age < 60:
			k = "avô" if o.sex == "m" else "avó"
		else:
			k = "mora junto"
		tl.append("%s (%s%s)" % [o.first, k, ", falecid" + ("o" if o.sex == "m" else "a") if not o.alive() else ""])
	return ", ".join(tl)


func scare_region(pos: Vector3, radius: float, kind: String, by_player := true) -> void:
	for p: Person in people:
		if p.state == Person.DEAD or p.state == Person.AWAY:
			continue
		if p.pos.distance_to(pos) > radius:
			continue
		touched[p.id] = true
		var brave := "corajoso" in p.traits
		p.fear = minf(p.fear + (0.5 if brave else 1.0), 1.0)
		if by_player:
			p.remember(Clock.minutes, "Viu um(a) %s" % kind)
		if HomeLife.busy_inside(p):
			continue        # dentro de casa: encolhe onde está (o corpo mostra o medo), não sai correndo pela parede
		if not brave or p.pos.distance_to(pos) < 6.0:
			flee(p, pos)
