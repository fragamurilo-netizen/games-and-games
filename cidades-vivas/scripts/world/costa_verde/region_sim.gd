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
var _warm: Dictionary = {}                # Vector2i -> true (famílias prontas, paradas)
var _jobs: Array[BuildingJob] = []
var _near: Array = []                     # quem está perto do foco (refeito em _bodies)
var _far_i := 0                          # rodízio de quem está longe
var _body_jobs: Dictionary = {}           # id -> HumanBuilder.BuildJob (corpo montando em outra thread)
var _center := Vector2i(1 << 20, 0)
var _graph_center := Vector2i(1 << 20, 0)
var _body_t := 0.0
var _space: PhysicsDirectSpaceState3D
var _jobs_near := {}
var _shops_near := {}
var _doors_by_id: Dictionary = {}         # porta e cota da rua por prédio na região
var _nick_history: Dictionary = {}         # prédio -> contagem dos apelidos quando foi criado
var _homes: Dictionary = {}               # só prédios cujo centro pertence à célula
var _work_cache: Dictionary = {}          # Vector2i da célula -> Array de [id prédio, tipo]
var _area_cache: Dictionary = {}          # Vector2i -> Array de áreas
var _beach_cache: Dictionary = {}         # célula -> ponto de praia mais perto
var cost_ms := 0.0                        ## tempo médio do _process (para medir)
var routine: Routine                      ## agenda do dia de cada um (data/life/rotina.json)
var place_life: PlaceLife                 ## o que se faz no lugar ao ar livre, na tela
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
		_center = c
		_refresh(c, true)
	elif _road_job:
		_update_graph(c, true)
	if not _body_jobs.is_empty():
		_finish_bodies()
	if not _jobs.is_empty():
		_drain(float(cfg.get("orcamento_familias_ms", 4.0)) * 1000.0)
	var now := Clock.minutes
	var dmin := clampf(now - _last_min, 0.0, 600.0)
	_last_min = now
	var mult := Clock.boost
	var t_us := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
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
	var target := n if dmin > 0.5 else ceili(n / float(FAR_EVERY))
	var done := 0
	var n_far := 0
	while done < target:
		if done > 0 and Time.get_ticks_usec() - t_us >= budget:
			break
		if _far_i >= n:
			_far_i = 0
		var p: Person = people[_far_i]
		_far_i += 1
		done += 1
		if p.state == Person.DEAD or p.on_screen or p.line_t > 0.0:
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
	lod_count = [n_near, n_far]
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - t_us) / 1000.0, 0.05)
	_body_t -= delta
	if _body_t <= 0.0:
		_body_t = 0.15
		_bodies()


func _tick(p: Person, dt: float, dm: float, now: float, mult: float, frame: int) -> void:
	p.sim_t = now
	p.sim_f = frame
	if p.line_t > 0.0:
		p.line_t -= dt
		if p.line_t <= 0.0:
			p.line = ""
	p.fear = maxf(p.fear - dt * 0.05, 0.0)
	match p.state:
		Person.WALK, Person.FLEE:
			_step(p, dt * mult, dm)
		Person.ACT, Person.AWAY, Person.IDLE, Person.WAIT:
			if now >= p.act_until or p.state == Person.IDLE:
				_next(p)
			elif p.state == Person.ACT and String(p.goal.get("act", "")) == "lugar":
				if _rain_out():
					p.act_until = now              # chuva: ninguém fica na praça; na próxima volta vai para casa
				elif p.on_screen:
					place_life.tick(p, dt)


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
	_jobs_near.clear()
	_shops_near.clear()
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
	# Só quem tem corpo de fato precisa ser retirado da árvore.
	for id: int in game.npcs.bodies.keys():
		if id >= ID0 and by_id.has(id) and not want.has(_home_cell(by_id[id])):
			_drop_body(id)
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
	people = people.filter(func(p: Person) -> bool: return _active_cells.has(_home_cell(p)))
	_near = _near.filter(func(p: Person) -> bool: return _active_cells.has(_home_cell(p)))
	_far_i = 0


## Monta já (sem orçamento) as células ativas em volta de `pos`: para a abertura e o teletransporte.
func prime(pos: Vector3, radius := 1.0e9) -> void:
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
	var n := 0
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
	for p: Person in batch.residents:
		by_id[p.id] = p
		ids.append(p.id)
	by_building[bid] = ids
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
	var fam := _family(rng)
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
		p.money = rng.randi_range(20, 400) if p.is_adult() else rng.randi_range(0, 30)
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


func _family(r: RandomNumberGenerator) -> Array:
	## Mesma lógica de casa da SimWorld (casal com filhos, casal de idosos, sozinho ou dividindo).
	var surname: String = _family_name()
	var out: Array = []
	var roll := r.randf()
	if roll < 0.58:
		var age_a := r.randi_range(23, 66)
		var a := _person("m" if r.randf() < 0.5 else "f", age_a, surname, null, null)
		var b2 := _person("f" if a.sex == "m" else ("m" if r.randf() < 0.85 else "f"), clampi(age_a + r.randi_range(-6, 6), 21, 80), surname, null, null)
		out = [a, b2]
		if age_a < 55:
			for k in r.randi_range(0, 3):
				var kage := clampi(age_a - r.randi_range(19, 36), 0, 17)
				out.append(_person("m" if r.randf() < 0.5 else "f", kage, surname, a, b2))
		if r.randf() < 0.12:
			out.append(_person("f" if r.randf() < 0.7 else "m", r.randi_range(66, 88), _family_name(), null, null))
	elif roll < 0.72:
		out = [_person("m", r.randi_range(64, 86), surname, null, null), _person("f", r.randi_range(60, 84), surname, null, null)]
	elif roll < 0.82:
		# mãe ou pai com filhos
		var age_a := r.randi_range(22, 50)
		var a := _person("f" if r.randf() < 0.8 else "m", age_a, surname, null, null)
		out = [a]
		for k in r.randi_range(1, 3):
			out.append(_person("m" if r.randf() < 0.5 else "f", clampi(age_a - r.randi_range(17, 30), 0, 17), surname, a, a))
	else:
		var a := _person("m" if r.randf() < 0.5 else "f", r.randi_range(19, 78), surname, null, null)
		out = [a]
		if r.randf() < 0.3:
			out.append(_person("m" if r.randf() < 0.5 else "f", clampi(a.age + r.randi_range(-4, 4), 19, 45), _family_name(), null, null))
	return out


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
	if r.randf() < 0.14:
		p.job = "desempregado" if r.randf() < 0.6 else "do lar"
		return
	var c := CostaVerde.cell_of(home)
	var options: Array = _jobs_near[c]
	var emp: Dictionary = cfg.get("empregos", {})
	if not options.is_empty() and r.randf() < 0.72:
		var o: Array = options[r.randi() % options.size()]
		var jobs: Array = emp.get(o[1], ["trabalhador"])
		p.job = jobs[r.randi() % jobs.size()]
		p.set_meta("trabalho", {"pos": _door_by_id(int(o[0])), "nome": String(o[1]), "dentro": true, "bid": int(o[0])})
	else:
		var far: Array = cfg.get("emprego_longe", ["trabalhador"])
		p.job = far[r.randi() % far.size()]
		var ang := r.randf() * TAU
		var q := home + Vector3(cos(ang), 0, sin(ang)) * r.randf_range(1500.0, 4000.0)
		p.set_meta("trabalho", {"pos": q, "nome": "longe", "dentro": true, "longe": true})
	p.set_meta("entrada", r.randf_range(6.0, 9.5) * 60.0)
	p.set_meta("horas", r.randf_range(7.5, 9.5) * 60.0)
	p.set_meta("folga_sabado", r.randf() < 0.6)
	routine.assign_work(p)                # plantão noturno, ambulante (sorteio próprio)


func _work_in(c: Vector2i) -> Array:
	if _work_cache.has(c):
		return _work_cache[c]
	var out: Array = []
	var emp: Dictionary = cfg.get("empregos", {})
	var civic := CivicPlan.of(data, InteriorStreamer.REGIONS)
	for b: Dictionary in data.buildings_in_cell(c.x, c.y):
		var kind: String = kinds[int(b["kind"])] if int(b["kind"]) < kinds.size() else ""
		# prédio de serviço (hospital, escola, delegacia...): emprego pelo uso, não pela caixa do mapa
		var ci := civic.info(int(b["id"]))
		if not ci.is_empty():
			kind = String(ci["uso"])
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
	return {"pos": _door_by_id(int(o[0])), "nome": "comércio", "dentro": true}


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
	return [cur, until]


func _settle_now(p: Person) -> void:
	## Ao entrar na área: põe a pessoa onde a agenda diz. Quem está saindo de casa agora já aparece
	## andando na calçada.
	var np := _rain_check(p, _now_place(p, Clock.minutes))
	var place: Dictionary = np[0]
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id + int(Clock.minutes))
	if place.get("longe", false):
		p.state = Person.AWAY
		p.act_until = np[1]
		p.label = "No trabalho"
		return
	p.pos = place["pos"]
	_arrive_at(p, place, np[1])
	# uma parte sai um pouco antes: rua com gente desde o primeiro minuto
	if place.get("dentro", true) and float(np[1]) - Clock.minutes < 35.0 and r.randf() < 0.6:
		var nxt: Dictionary = _now_place(p, float(np[1]) + 0.02)[0]
		if not nxt.get("junto", false):        # quem sai junto sai no mesmo minuto
			p.act_until = Clock.minutes + r.randf_range(0.0, 3.0)


func _rain_out() -> bool:
	return Weather.current != null and Weather.current.rain > float(routine.cfg.get("chuva_fica_em_casa", 0.3))


func _rain_check(p: Person, np: Array) -> Array:
	## Chovendo, ninguém vai para a praça, a praia ou a porta de casa: fica em casa e olha de novo
	## daqui a pouco. Quem já está na rua corre para casa (LifeSystem._shelter).
	var place: Dictionary = np[0]
	if place.get("dentro", true) or not _rain_out():
		return np
	var home := {"pos": p.get_meta("porta"), "nome": "casa", "dentro": true, "rotulo": routine.label("chuva", "Em casa")}
	return [home, minf(float(np[1]), Clock.minutes + 20.0)]


func _arrive_at(p: Person, place: Dictionary, until: float) -> void:
	p.act_until = until
	p.running = false
	p.path = PackedVector3Array()
	p.path_i = 0
	if place.get("dentro", true):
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
		if (String(place.get("faz", "")) == "praia" or p.label.begins_with("Na praia")) and not p.in_uniform:
			# roupa de praia (bermuda, short, regata); sem tirar a blusa mulher nem menor de idade
			var lk: Dictionary = p.looks.duplicate()
			_dress(lk, "praia")
			if lk.get("blusa", "") == "nenhuma" and (p.sex != "m" or p.age < 18):
				lk["blusa"] = "regata" if p.age >= 18 else "camiseta"
			lk["chinelo"] = true
			p.work_looks = lk
			p.in_uniform = true
		p.yaw = float(p.id % 628) / 100.0
		place_life.arrive(p, place, until)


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
		_arrive_at(p, place, np[1])
		return
	p.goal = {"act": "ir", "place": place, "until": np[1]}
	p.path = graph.walk_path(p.pos, target) if graph else PackedVector3Array([target])
	p.path_i = 0
	p.state = Person.WALK
	p.running = _rain_out() and p.age < 70  # na chuva, apressado
	# quem só passa pela área que você vê aparece às vezes; os outros passam sem corpo, no passo
	# da agenda (senão a rua perto da câmera junta gente que nunca chega). Quem sai junto decide junto.
	var key := int(place["grupo"]) * 31 + int(Clock.minutes / DAY) if place.has("grupo") else p.id * 92821 + int(np[1])
	p.goal["fantasma"] = float(posmod(hash(key), 1000)) / 1000.0 >= float(routine.cfg.get("visivel_passando", 0.25))
	var nm := String(place.get("nome", ""))
	if place.has("ida"):
		p.label = String(place["ida"])
	else:
		p.label = "Voltando para casa" if nm == "casa" else ("Indo para a escola" if nm == "escola" else ("Indo trabalhar" if nm in ["longe"] or (cfg.get("empregos", {}) as Dictionary).has(nm) else "Saindo"))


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
	if p.state == Person.FLEE and not p.has_meta("fuga_ok"):
		# fuga (da SimWorld): corre em linha reta para longe, não pelo caminho da fatia
		p.set_meta("fuga_ok", true)
		touched[p.id] = true
		var q: Vector3 = p.goal.get("pos", p.pos)
		p.path = PackedVector3Array([q])
		p.path_i = 0
	# na tela anda no passo de verdade; longe da vista a agenda manda (80 m por minuto de jogo)
	var rem := (RUN if p.running else WALK) * delta * (p.pace if p.on_screen else 1.0) * _ground_pace(p)   # pace: Crowd
	p.halt = p.on_screen and p.state == Person.WALK and (_car_blocks(p) or _browsing(p))
	if p.halt:
		rem = 0.0
		p.pace = 0.0                       # parado de pé, não andando no lugar
	if not p.on_screen:
		rem = maxf(rem * FAR_MULT, 80.0 * dmin * (2.5 if p.running else 1.0))
	elif dmin > 0.5 and not p.halt:
		rem = maxf(rem, 80.0 * dmin)       # o tempo pulou (dormir, esperar): recupera o atraso
	while rem > 0.0 and p.path_i < p.path.size():
		var t := p.path[p.path_i]
		var d := t - p.pos
		d.y = 0
		var dist := d.length()
		if dist > 0.05:
			p.yaw = atan2(d.x, d.z)
		if dist <= rem:
			p.pos = Vector3(t.x, p.pos.y, t.z)
			p.path_i += 1
			rem -= dist
		else:
			p.pos += d / dist * rem
			rem = 0.0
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


func _car_blocks(p: Person) -> bool:
	## Na faixa, espera o carro que vem na frente. Carro na faixa ao lado não para a calçada.
	if game == null or p.path_i >= p.path.size() or p.running:
		return false
	var nxt := p.path[p.path_i]
	var step := nxt - p.pos
	step.y = 0.0
	if step.length() < 0.4:
		return false
	var fwd := step / step.length()
	var rt: Variant = game.region_traffic
	if rt == null:
		return false
	var best_ahead := -1.0
	var best_lat := 99.0
	for c in rt.cars:
		var v: Vehicle = c.v
		if v == null:
			continue
		var rel := v.global_position - p.pos
		rel.y = 0.0
		var dist := rel.length()
		if dist > 20.0 or dist < 0.8 or absf(v.speed) < 0.9:
			continue
		var ahead := rel.dot(fwd)
		if ahead < 1.0:
			continue
		var lat := absf(rel.cross(fwd).y)
		if best_ahead < 0.0 or ahead < best_ahead:
			best_ahead = ahead
			best_lat = lat
	var waiting := bool(p.get_meta("espera_carro", false))
	var now := Intent.wait_for_car(waiting, best_ahead, best_lat)
	p.set_meta("espera_carro", now)
	return now


func _browsing(p: Person) -> bool:
	## Adulto para um instante na calçada (vitrine, conversa que já acabou de começar). Não
	## trava a agenda: o caminho continua de onde parou.
	if p.age < 16 or p.running:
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
	if p.on_screen and p.halt:
		p.set_meta("preso", 0.0)
		p.set_meta("px", p.pos.x)
		p.set_meta("pz", p.pos.z)
		return
	var sx := float(p.get_meta("px", p.pos.x))
	var sz := float(p.get_meta("pz", p.pos.z))
	var moved := Vector2(p.pos.x - sx, p.pos.z - sz).length()
	var stall := float(p.get_meta("preso", 0.0))
	stall = 0.0 if moved > 0.12 else stall + delta
	if stall > 1.6:
		p.path_i += 1
		stall = 0.0
	p.set_meta("preso", stall)
	p.set_meta("px", p.pos.x)
	p.set_meta("pz", p.pos.z)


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

func _bodies() -> void:
	var npcs: NpcManager = game.npcs
	var max_b := int(cfg.get("max_corpos", 60))
	var mine := 0
	for id in npcs.bodies:
		if int(id) >= ID0:
			mine += 1
	var want: Array = []
	var near_r := NpcManager.R_OUT * 1.5
	_near.clear()
	for p: Person in people:
		if p.state == Person.AWAY and not p.on_screen and p.line_t <= 0.0:
			continue
		var d := Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length()
		var has := npcs.bodies.has(p.id)
		var show := p.state != Person.AWAY and d < (NpcManager.R_OUT if has else NpcManager.R_IN) and (has or not _passing(p))
		p.on_screen = show
		if d < near_r or p.line_t > 0.0:
			_near.append(p)
		if show and not has:
			want.append([d, p])
		elif not show and has:
			_drop_body(p.id)
			mine -= 1
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# o corpo é montado em outra thread (HumanBuilder.start); entra na cena em _finish_bodies
	for w: Array in want:
		if mine + _body_jobs.size() >= max_b or _body_jobs.size() >= NpcManager.MAX_JOBS:
			break
		var p: Person = w[1]
		if not _body_jobs.has(p.id):
			_body_jobs[p.id] = HumanBuilder.start(p.current_looks(), p.in_uniform)


func _passing(p: Person) -> bool:
	## Só passando (sem corpo): longe ainda do fim do caminho.
	if p.state != Person.WALK or not bool(p.goal.get("fantasma", false)) or p.path.is_empty():
		return false
	var end := p.path[p.path.size() - 1]
	return Vector2(end.x - p.pos.x, end.z - p.pos.z).length() > 45.0


func _finish_bodies() -> void:
	var npcs: NpcManager = game.npcs
	var spawned := 0
	for id: int in _body_jobs.keys():
		var job: HumanBuilder.BuildJob = _body_jobs[id]
		if not job.done():
			continue
		_body_jobs.erase(id)
		var p: Person = by_id.get(id)
		if p == null or not p.on_screen or npcs.bodies.has(id) or not _active_cells.has(_home_cell(p)):
			job.drop()
			continue
		p.pos.y = _ground(p.pos, true)
		var nb := NpcBody.new()
		holder.add_child(nb)
		nb.setup(p, self, job.take(), job.tag)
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
		if not brave or p.pos.distance_to(pos) < 6.0:
			flee(p, pos)
