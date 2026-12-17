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
var holder: Node3D
var by_id: Dictionary = {}                # id -> Person (todos que já existiram e importam)
var by_building: Dictionary = {}          # id do prédio -> Array[int] de moradores
var touched: Dictionary = {}              # id -> true (ferido, morto, assaltado: não esquece)
var _active_cells: Dictionary = {}        # Vector2i -> true (moradores rodando)
var _warm: Dictionary = {}                # Vector2i -> true (famílias prontas, paradas)
var _queue: Dictionary = {}               # célula -> [[célula, prédio, tipo, acordar?, estado]] (de trás p/ frente)
var _order: Array = []                    # células na ordem em que a fila anda
var _near: Array = []                     # quem está perto do foco (refeito em _bodies)
var _far_i := 0                          # rodízio de quem está longe
var _body_jobs: Dictionary = {}           # id -> HumanBuilder.BuildJob (corpo montando em outra thread)
const CELL_SLACK := 18.0          ## metros além da divisa antes de trocar a célula central
var _center := Vector2i(1 << 20, 0)
var _graph_center := Vector2i(1 << 20, 0)
var _body_t := 0.0
var _space: PhysicsDirectSpaceState3D
var _work_cache: Dictionary = {}          # Vector2i da célula -> Array de [id prédio, tipo]
var _area_cache: Dictionary = {}          # Vector2i -> Array de áreas
var _beach_cache: Dictionary = {}         # célula -> ponto de praia mais perto
var cost_ms := 0.0                        ## tempo médio do _process (para medir)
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
			_refresh(c)
	if not _body_jobs.is_empty():
		_finish_bodies()
	if not _queue.is_empty():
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
	var min_n := ceili(n / float(FAR_EVERY * 16))  # ninguém fica mais de ~128 quadros (~2 s) parado
	var done := 0
	var n_far := 0
	while done < n:
		if _far_i >= n:
			_far_i = 0
		var p: Person = people[_far_i]
		_far_i += 1
		done += 1
		if p.state == Person.DEAD or p.on_screen or p.line_t > 0.0:
			continue
		var dt := clampf((frame - p.sim_f) * delta, 0.0, 2.0) if p.sim_f > 0 else delta
		var dm := clampf(now - p.sim_t, 0.0, 600.0) if p.sim_t > 0.0 else dmin
		_tick(p, dt, dm, now, mult, frame)
		n_far += 1
		if done >= min_n and Time.get_ticks_usec() - t_us > budget:
			break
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


# ------------------------------------------------------------------ células: ativas e preparadas
# Ativa = os moradores rodam (raio_celulas em volta do foco). Preparada = as famílias já existem
# mas ninguém roda (um anel a mais, raio_preparo): quando você chega, só falta acordá-las. Criar
# família é caro (~1 ms por pessoa), então tudo entra numa fila e anda alguns ms por quadro, do
# prédio mais perto para o mais longe.

func _refresh(c: Vector2i) -> void:
	var r := int(cfg.get("raio_celulas", 1))
	var rw := maxi(int(cfg.get("raio_preparo", r + 1)), r)
	var rg := int(cfg.get("raio_grafo", 2))
	if graph == null or (c - _graph_center).length() > 0.5:
		_graph_center = c
		graph = StreetGraph.new()
		graph.build(data, c - Vector2i(rg, rg), c + Vector2i(rg, rg), data.pa_rect)
	var want: Dictionary = {}
	var warm: Dictionary = {}
	for dz in range(-rw, rw + 1):
		for dx in range(-rw, rw + 1):
			var k := c + Vector2i(dx, dz)
			if absi(dx) <= r and absi(dz) <= r:
				want[k] = true
			else:
				warm[k] = true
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
	# ordem da fila: primeiro as células ativas, da mais perto para a mais longe; depois as
	# preparadas (25 células: ordenar por célula é barato; prédio por prédio custava ~0,2 s)
	_order = []
	for k: Vector2i in order:
		if want.has(k):
			_order.append(k)
	for k: Vector2i in order:
		if warm.has(k):
			_order.append(k)
	people = people.filter(func(p: Person) -> bool: return _active_cells.has(_home_cell(p)))
	_far_i = 0


## Monta já (sem orçamento) as células ativas em volta de `pos`: para a abertura e o teletransporte.
func prime(pos: Vector3, radius := 1.0e9) -> void:
	focus = pos
	_center = CostaVerde.cell_of(pos)
	_refresh(_center)
	for k: Vector2i in _order:
		if not _active_cells.has(k):
			continue
		var q: Array = _queue.get(k, [])
		var rest: Array = []
		for j: Array in q:
			if Vector2(float(j[1]["x"]) - pos.x, float(j[1]["z"]) - pos.z).length() <= radius:
				while not _job(j):
					pass
			else:
				rest.append(j)
		_queue[k] = rest


func _activate(k: Vector2i) -> void:
	_active_cells[k] = true
	_warm.erase(k)
	_unqueue(k)
	_enqueue(k, true)


func _unqueue(k: Vector2i) -> void:
	_queue.erase(k)


func _enqueue(k: Vector2i, run: bool) -> void:
	## Põe na fila os prédios residenciais da célula; com `run`, os moradores também acordam.
	var q: Array = []
	for b: Dictionary in data.buildings_in_cell(k.x, k.y):
		if CostaVerde.cell_of(Vector3(float(b["x"]), 0, float(b["z"]))) != k:
			continue
		if data.pa_rect.has_point(Vector2(float(b["x"]), float(b["z"]))):
			continue
		var kind: String = kinds[int(b["kind"])] if int(b["kind"]) < kinds.size() else ""
		if not kind in RESIDENTIAL_KINDS:
			continue
		q.append([k, b, kind, run])
	# do mais perto para o mais longe, de trás para a frente (pop_back)
	var fx := focus.x
	var fz := focus.z
	var keyed: Array = []
	for j: Array in q:
		keyed.append([Vector2(float(j[1]["x"]) - fx, float(j[1]["z"]) - fz).length_squared(), j])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	q.clear()
	for e: Array in keyed:
		q.append(e[1])
	_queue[k] = q


## Quantos prédios de célula ativa a menos de `radius` do foco ainda esperam as famílias.
func near_jobs(radius: float) -> int:
	var n := 0
	var r2 := radius * radius
	for k: Vector2i in _order:
		if not _active_cells.has(k):
			break
		for j: Array in _queue.get(k, []):
			if Vector2(float(j[1]["x"]) - focus.x, float(j[1]["z"]) - focus.z).length_squared() <= r2:
				n += 1
	return n


## Prédios esperando na fila (todas as células).
func queued() -> int:
	var n := 0
	for k in _queue:
		n += (_queue[k] as Array).size()
	return n


func _drain(budget_us: float) -> void:
	var t0 := Time.get_ticks_usec()
	var oi := 0
	while oi < _order.size() and Time.get_ticks_usec() - t0 < budget_us:
		var q: Array = _queue.get(_order[oi], [])
		if q.is_empty():
			oi += 1
			continue
		if _job(q.back()):
			q.pop_back()


## Faz um pedaço do prédio da fila (uma família, ou acordar os moradores). true = terminou.
func _job(j: Array) -> bool:
	var k: Vector2i = j[0]
	var b: Dictionary = j[1]
	var run := bool(j[3])
	# a célula pode ter saído do raio enquanto o prédio esperava na fila
	if run and not _active_cells.has(k):
		return true
	if not run and not _warm.has(k):
		return true
	var bid := int(b["id"])
	var ids: Array = by_building.get(bid, [])
	if ids.is_empty():
		if j.size() < 5:
			j.append(_populate_begin(b, String(j[2]), k))
		var st: Dictionary = j[4]
		if not _populate_step(st):
			return false
		ids = st["ids"]
		by_building[bid] = ids
	if not run:
		return true
	for id: int in ids:
		var p: Person = by_id[id]
		people.append(p)
		if p.state != Person.DEAD:
			_settle_now(p)
	return true


func _deactivate(k: Vector2i, keep_families := false) -> void:
	_active_cells.erase(k)
	_unqueue(k)
	for b: Dictionary in data.buildings_in_cell(k.x, k.y):
		for id: int in by_building.get(int(b["id"]), []):
			_drop_body(id)
	if keep_families:
		_warm[k] = true
	else:
		_forget(k)


func _forget(k: Vector2i) -> void:
	## Sai do anel preparado: as famílias somem (voltam iguais, pela semente do prédio), menos as
	## que têm alguém marcado (ferido, morto, assaltado).
	_warm.erase(k)
	_unqueue(k)
	for b: Dictionary in data.buildings_in_cell(k.x, k.y):
		var ids: Array = by_building.get(int(b["id"]), [])
		var keep := false
		for id: int in ids:
			_drop_body(id)
			if touched.has(id):
				keep = true
		if not keep and not ids.is_empty():
			for id: int in ids:
				by_id.erase(id)
			by_building.erase(int(b["id"]))


func _home_cell(p: Person) -> Vector2i:
	return p.get_meta("cell", Vector2i(1 << 20, 0))


func _door(b: Dictionary) -> Vector3:
	var rot := float(b["rot"])
	var fwd := Basis(Vector3.UP, rot) * Vector3(0, 0, float(b["d"]) * 0.5 + 0.8)
	var x := float(b["x"]) + fwd.x
	var z := float(b["z"]) + fwd.z
	return Vector3(x, data.height(x, z), z)


func _populate(b: Dictionary, kind: String, cell: Vector2i) -> Array:
	var st := _populate_begin(b, kind, cell)
	while not _populate_step(st):
		pass
	return st["ids"]


## Começa a montar as famílias de um prédio; `_populate_step` monta uma família por vez (um
## prédio alto tem até 16 e passaria do orçamento do quadro se fosse de uma vez só).
func _populate_begin(b: Dictionary, kind: String, cell: Vector2i) -> Dictionary:
	var bid := int(b["id"])
	var r := RandomNumberGenerator.new()
	r.seed = hash(bid * 7919 + int(DB.cfg("semente", 2026)))
	var spec: Array = (cfg.get("familias", {}) as Dictionary).get(kind, [1, 1])
	var n_fam := int(spec[0])
	if spec.size() >= 3:
		n_fam = clampi(int(b["floors"]) * int(spec[1]), 1, int(spec[2]))
	elif spec.size() == 2:
		n_fam = r.randi_range(int(spec[0]), int(spec[1]))
	var door := _door(b)
	return {"bid": bid, "r": r, "n_fam": n_fam, "fi": 0, "ids": [], "door": door, "addr": _address(door), "cell": cell}


func _populate_step(st: Dictionary) -> bool:
	var fi := int(st["fi"])
	var n_fam := int(st["n_fam"])
	if fi >= n_fam:
		return true
	var r: RandomNumberGenerator = st["r"]
	var ids: Array = st["ids"]
	var bid := int(st["bid"])
	var door: Vector3 = st["door"]
	var old_rng := rng
	rng = r
	var fam := _family(r)
	var unit := "casa" if n_fam == 1 else "%d" % (101 + fi)
	for p: Person in fam:
		if ids.size() >= PER_BUILDING:
			break
		p.id = ID0 + bid * PER_BUILDING + ids.size()
		p.home_bid = -1
		p.home_unit = unit
		p.household = -1
		p.pos = door
		p.money = r.randi_range(20, 400) if p.is_adult() else r.randi_range(0, 30)
		p.set_meta("regiao", true)
		p.set_meta("predio", bid)
		p.set_meta("porta", door)
		p.set_meta("cell", st["cell"])
		p.set_meta("endereco", st["addr"])
		ids.append(p.id)
		by_id[p.id] = p
	# família: guardada à parte (p.rel fica vazio para as telas e funções da fatia)
	var fam_ids: Array = []
	for p: Person in fam:
		fam_ids.append(p.id)
	for p: Person in fam:
		p.set_meta("familia", fam_ids)
	for p: Person in fam:
		_give_work(p, r, door)
	rng = old_rng
	st["fi"] = fi + 1
	return fi + 1 >= n_fam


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
	people.erase(p)                       # _make_person põe na lista; a lista daqui é a dos ativos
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
	var options: Array = []
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			options.append_array(_work_in(c + Vector2i(dx, dz)))
	var emp: Dictionary = cfg.get("empregos", {})
	if not options.is_empty() and r.randf() < 0.72:
		var o: Array = options[r.randi() % options.size()]
		var jobs: Array = emp.get(o[1], ["trabalhador"])
		p.job = jobs[r.randi() % jobs.size()]
		var b := data.building(int(o[0]))
		p.set_meta("trabalho", {"pos": _door(b), "nome": String(o[1]), "dentro": true})
	else:
		var far: Array = cfg.get("emprego_longe", ["trabalhador"])
		p.job = far[r.randi() % far.size()]
		var ang := r.randf() * TAU
		var q := home + Vector3(cos(ang), 0, sin(ang)) * r.randf_range(1500.0, 4000.0)
		p.set_meta("trabalho", {"pos": q, "nome": "longe", "dentro": true, "longe": true})
	p.set_meta("entrada", r.randf_range(6.0, 9.5) * 60.0)
	p.set_meta("horas", r.randf_range(7.5, 9.5) * 60.0)
	p.set_meta("folga_sabado", r.randf() < 0.6)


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
	## Lugares do dia: [[início em minutos do dia, lugar], ...]. Lugar = {pos, nome, dentro, longe?}.
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 31 + day * 977)
	var home := {"pos": p.get_meta("porta"), "nome": "casa", "dentro": true}
	var out: Array = [[0.0, home]]
	var wd := (day + 1) % 7                   # 0 = domingo (o dia 0 é uma segunda)
	var weekend := wd == 0 or wd == 6
	var work: Dictionary = p.get_meta("trabalho", {})
	var praca := _nearest_area(home["pos"], "praca", 900.0)
	var beach := _nearest_beach(home["pos"], 1400.0)
	# praia: fim de semana de manhã e à tarde; dia de semana, fim de tarde
	if not beach.is_empty() and r.randf() < (0.55 if weekend else 0.18):
		var t0 := (r.randf_range(8.5, 14.5) if weekend else r.randf_range(16.0, 17.3)) * 60.0
		var stay := r.randf_range(90, 240) if weekend else r.randf_range(45, 100)
		var bspot := _beach_spot(beach, r)
		var plan_b: Array = [[0.0, home]]
		if p.job == "estudante" and not work.is_empty() and not weekend:
			pass
		elif not (not weekend and p.age >= 18 and not work.is_empty()):
			plan_b.append([t0, bspot])
			plan_b.append([t0 + stay, home])
			return plan_b
	var campo := _nearest_area(home["pos"], "campo", 1200.0)
	if p.job == "estudante" and not work.is_empty() and not weekend:
		var t0 := 6.7 * 60.0 if int(p.get_meta("turno", 0)) == 0 else 12.6 * 60.0
		out.append([t0 + r.randf_range(-10, 10), work])
		out.append([t0 + 300.0 + r.randf_range(0, 20), home])
		if p.age >= 10 and not campo.is_empty() and r.randf() < 0.3:
			out.append([16.5 * 60.0 + r.randf_range(0, 60), _spot(campo, r, "Jogando bola")])
			out.append([18.3 * 60.0 + r.randf_range(0, 30), home])
	elif not work.is_empty() and p.age >= 18 and not (wd == 0 or (wd == 6 and bool(p.get_meta("folga_sabado", true)))):
		var t0 := float(p.get_meta("entrada", 480.0)) + r.randf_range(-12, 12)
		var travel := 25.0 if work.has("longe") else 10.0
		out.append([t0 - travel, work])
		out.append([t0 + float(p.get_meta("horas", 540.0)), home])
	elif p.age >= 60 and not praca.is_empty():
		out.append([8.0 * 60.0 + r.randf_range(0, 90), _spot(praca, r, "Na praça")])
		out.append([10.5 * 60.0 + r.randf_range(0, 60), home])
		if r.randf() < 0.5:
			out.append([16.0 * 60.0 + r.randf_range(0, 60), _spot(praca, r, "Na praça")])
			out.append([18.0 * 60.0 + r.randf_range(0, 40), home])
	elif p.age >= 18:
		var shop := _errand(home["pos"], r)
		if not shop.is_empty() and r.randf() < 0.7:
			out.append([9.5 * 60.0 + r.randf_range(0, 150), shop])
			out.append([out[-1][0] + r.randf_range(25, 70), home])
	# noite e fim de semana: praça, campo, comércio
	if p.age >= 14 and r.randf() < (0.45 if weekend else 0.25):
		var last: float = out[-1][0]
		var t := maxf(last + 40.0, (15.0 if weekend else 19.0) * 60.0 + r.randf_range(0, 90))
		var dest: Dictionary = {}
		if not campo.is_empty() and p.sex == "m" and p.age < 45 and r.randf() < 0.4:
			dest = _spot(campo, r, "Jogando bola")
		elif not praca.is_empty() and r.randf() < 0.6:
			dest = _spot(praca, r, "Na praça")
		else:
			dest = _errand(home["pos"], r)
		if not dest.is_empty() and t < 22.0 * 60.0:
			out.append([t, dest])
			out.append([minf(t + r.randf_range(60, 150), 23.5 * 60.0), home])
	if life:
		life.extend_plan(p, day, out, self)
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out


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
	var best: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for o: Array in _work_in(c + Vector2i(dx, dz)):
				if o[1] == "comercio" or o[1] == "posto":
					best.append(o)
	if best.is_empty():
		return {}
	var o: Array = best[r.randi() % best.size()]
	return {"pos": _door(data.building(int(o[0]))), "nome": "comércio", "dentro": true}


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
	var np := _now_place(p, Clock.minutes)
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
		p.act_until = Clock.minutes + r.randf_range(0.0, 3.0)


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
		p.label = String(place.get("nome", "Passeando"))
		if p.label == "Na praia" and not p.in_uniform:
			# roupa de praia (bermuda, short, regata); sem tirar a blusa mulher nem menor de idade
			var lk: Dictionary = p.looks.duplicate()
			_dress(lk, "praia")
			if lk.get("blusa", "") == "nenhuma" and (p.sex != "m" or p.age < 18):
				lk["blusa"] = "regata" if p.age >= 18 else "camiseta"
			lk["chinelo"] = true
			p.work_looks = lk
			p.in_uniform = true
		p.pose = "celular" if p.id % 4 == 0 else "em_pe"
		p.yaw = float(p.id % 628) / 100.0


func _next(p: Person) -> void:
	var np := _now_place(p, Clock.minutes)
	var place: Dictionary = np[0]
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
	# quem tem carro e vai longe vai dirigindo (Commuters)
	var rt: RegionTraffic = game.get("region_traffic") if game else null
	if rt and rt.commuters and rt.commuters.try_drive(p, place, float(np[1]), target):
		return
	p.goal = {"act": "ir", "place": place, "until": np[1]}
	p.path = graph.walk_path(p.pos, target) if graph else PackedVector3Array([target])
	p.path_i = 0
	p.state = Person.WALK
	p.running = false
	var nm := String(place.get("nome", ""))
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
	if p.on_screen and p.state == Person.WALK and (_car_blocks(p) or _browsing(p)):
		rem = 0.0
	if not p.on_screen:
		rem = maxf(rem * FAR_MULT, 80.0 * dmin * (2.5 if p.running else 1.0))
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
		if g.has("place"):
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
	if float(p.get_meta("vitrine", 0.0)) > Time.get_ticks_msec() * 0.001 or _car_blocks(p):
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
		var d := Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length()
		var has := npcs.bodies.has(p.id)
		var show := p.state != Person.AWAY and d < (NpcManager.R_OUT if has else NpcManager.R_IN)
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
