extends RefCounted
## Monta o mundo das carreiras de boxe (14 anos de lutas semana a semana) numa linha de execução à parte, enquanto a
## pessoa cria o personagem. Os geradores de nome e de rosto guardam memória própria e não aguentam duas linhas ao mesmo
## tempo: quem precisar deles na tela antes de o mundo ficar pronto chama `borrow`.

var league: RefCounted
var _thread := Thread.new()
var _gate := Mutex.new()
var _part := 0.0
var _stop := false


func start(kind: GDScript, seed_value: int) -> void:
	league = kind.new()
	_thread.start(_run.bind(seed_value))


func _run(seed_value: int) -> void:
	_gate.lock()
	league.build(seed_value)
	_gate.unlock()
	while not _stop and _part < 1.0:
		_gate.lock()
		_part = league.warm(1)
		_gate.unlock()
		# Uma brecha para a tela entrar.
		OS.delay_usec(120)


## De 0 a 1.
func progress() -> float:
	return _part


func finished() -> bool:
	if _part < 1.0:
		return false
	if _thread.is_started():
		_thread.wait_to_finish()
	return true


func borrow(job: Callable) -> Variant:
	if not _thread.is_started():
		return job.call()
	_gate.lock()
	var out: Variant = job.call()
	_gate.unlock()
	return out


func cancel() -> void:
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()


func _notification(what: int) -> void:
	# Aqui não se chama método nenhum deste objeto: ele já está sendo apagado.
	if what == NOTIFICATION_PREDELETE:
		_stop = true
		if _thread.is_started():
			_thread.wait_to_finish()
