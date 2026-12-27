class_name Cast
extends RefCounted
## Monta os atletas das provas, com os corpos gerados em paralelo.
##
## Um corpo pronto pesa uns 18 MB em vetores na memória do computador, além da malha que vai para a placa de vídeo. Por isso
## ele sai do cache assim que o atleta é montado (`make`): sobram só os últimos, para a revanche e para ir e voltar no menu,
## até `guarda()` corpos conforme a memória da máquina. Quem faltar é gerado de novo.

static var stub := false            # testes sem tela: um corpo só para todos
static var _stub_built: Dictionary = {}
static var _lock := Mutex.new()
static var _cache: Dictionary = {}  # semente -> malha pronta, à espera de `make`
static var _usados: Dictionary = {} # os últimos já montados, do mais antigo ao mais novo
static var teto := -1               # quantos usados ficam guardados; -1 = pela memória da máquina


## Corpos já usados que ficam na memória: nenhum abaixo de 12 GB, os 8 de uma prova individual até 24 GB, um time acima disso.
static func guarda() -> int:
	if teto < 0:
		var gb := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
		teto = 0 if gb < 11.0 else (8 if gb < 23.0 else 24)
	return teto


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
		if seen.has(k):
			continue
		seen[k] = true
		_lock.lock()
		if _usados.has(k):              # volta a ser esperado: ninguém o descarta antes de `make`
			_cache[k] = _usados[k]
			_usados.erase(k)
		var tem := _cache.has(k)
		_lock.unlock()
		if not tem:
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
		built = _cache.get(h, _usados.get(h, {}))
		_lock.unlock()
		if built.is_empty():
			built = AthleteBody.build(s)
		_lock.lock()
		_cache.erase(h)
		_usados.erase(h)
		if guarda() > 0:
			_usados[h] = built
			while _usados.size() > teto:
				_usados.erase(_usados.keys()[0])
		_lock.unlock()
	var a := Athlete.create(s, k[1], built, portrait_seed)
	a.info = p
	# Os suplentes que entram entre as fases passam pela mesma preparação.
	if p.has("atr") and kind != "arbitro":
		a._fitness = Atributos.fitness(p, a.fitness())
	if not stub:
		Extras.wear(a, p, kind)
	return a


## Entre provas: o que foi gerado e ninguém usou (quem saiu no meio de uma troca de adversário) não fica para a próxima.
static func trim() -> void:
	_lock.lock()
	_cache.clear()
	_lock.unlock()


## Solta também os guardados (memória apertada, ou qualidade trocada: a malha muda com ela).
static func esvazia() -> void:
	_lock.lock()
	_cache.clear()
	_usados.clear()
	_lock.unlock()
