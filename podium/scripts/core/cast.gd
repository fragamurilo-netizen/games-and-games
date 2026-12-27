class_name Cast
extends RefCounted
## Monta os atletas das provas, com os corpos gerados em paralelo.

static var stub := false            # testes sem tela: um corpo só para todos
static var _stub_built: Dictionary = {}
static var _lock := Mutex.new()
static var _cache: Dictionary = {}  # semente -> malha pronta


static func spec_of(p: Dictionary, sp: Dictionary) -> Dictionary:
	var s: Dictionary = (p["spec"] as Dictionary).duplicate()
	s.merge(sp, true)
	if str(s.get("sexo", "m")) == "f":
		# barba e bigode são só dos homens, mesmo numa ficha antiga ou editada à mão
		s.merge({"barba": 0.0, "barba_tipo": "", "barba_rala": 0.0, "barba_comp": 0.0}, true)
	return s


static func _key(s: Dictionary) -> int:
	# A malha de mãos e pés muda a partir de Alta. Uma revanche
	# depois de trocar a qualidade não pode usar a variante anterior.
	return (hash(JSON.stringify(s)) << 1) | int(Gfx.at(Gfx.ALTA))


## Gera em paralelo as malhas de uma lista de specs. Pode ser esperado quadro a quadro.
static func start(specs: Array) -> int:
	AthleteBody.warm_up()
	Clips.load_all()
	if stub:
		return -1
	var todo: Array = []
	var seen := {}
	for s: Dictionary in specs:
		var k := _key(s)
		if not _cache.has(k) and not seen.has(k):
			seen[k] = true
			todo.append([k, s])
	if todo.is_empty():
		return -1
	return WorkerThreadPool.add_group_task(func(i: int) -> void:
		var r := AthleteBody.build(todo[i][1])
		_lock.lock()
		_cache[todo[i][0]] = r
		_lock.unlock(), todo.size(), -1, true)


static func ready(id: int) -> bool:
	return id < 0 or WorkerThreadPool.is_group_task_completed(id)


static func wait(id: int) -> void:
	if id >= 0:
		WorkerThreadPool.wait_for_group_task_completion(id)


static func make(p: Dictionary, kind: String, away := false, portrait_seed := -1) -> Athlete:
	var k := Kits.make(kind, p, away)
	var s := spec_of(p, k[0])
	var built: Dictionary
	if stub:
		if _stub_built.is_empty():
			_stub_built = AthleteBody.build(s)
		built = _stub_built
	else:
		var h := _key(s)
		_lock.lock()
		built = _cache.get(h, {})
		if not built.is_empty():
			# A ordem do dicionário registra uso, independente da ordem
			# em que os trabalhadores terminaram de gerar os atletas.
			_cache.erase(h)
			_cache[h] = built
		_lock.unlock()
		if built.is_empty():
			built = AthleteBody.build(s)
			_lock.lock()
			_cache[h] = built
			_lock.unlock()
	var a := Athlete.create(s, k[1], built, portrait_seed)
	a.info = p
	# Os suplentes que entram entre as fases passam pela mesma preparação.
	if p.has("atr") and kind != "arbitro":
		a._fitness = Atributos.fitness(p, a.fitness())
	if not stub:
		Extras.wear(a, p, kind)
	return a


## Limpa corpos que não serão usados logo (chamado entre provas).
static func trim() -> void:
	_lock.lock()
	var limit := int(Gfx.pick([12, 18, 28, 36, 40]))
	if _cache.size() > limit:
		var keys := _cache.keys()
		for i in keys.size() - limit:
			_cache.erase(keys[i])
	_lock.unlock()
