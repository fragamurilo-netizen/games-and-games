extends Node
## Oficina de imagens: desenha em segundo plano e guarda o que já fez. Quem pede recebe a textura na hora,
## transparente, e ela se preenche quando fica pronta.

const LIMITE := 900
const BYTES_MAX := 192 * 1024 * 1024
var memoria := 0
var pico := 0
var _tamanhos := {}
var _tex := {}           ## chave -> ImageTexture
var _uso := {}           ## chave -> última vez usada
var _meta := {}          ## chave -> dicionário extra (posição do canto, por exemplo)
var _espera := {}
var _tarefas := {}       ## chave -> id da tarefa em segundo plano
var _tick := 0
var _vazia: Image
signal pronta(chave: String)


func _ready() -> void:
	_vazia = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)


## Recursos guardados em variáveis estáticas precisam sair antes dos servidores do motor, senão o jogo quebra ao fechar.
func _exit_tree() -> void:
	for t in _tarefas.values():
		WorkerThreadPool.wait_for_task_completion(t)
	_tarefas.clear()
	_tex.clear()
	_tamanhos.clear()
	_uso.clear()
	_espera.clear()
	_meta.clear()
	memoria = 0
	Retrato._grad = null
	CenaIso._soma = null
	Letras._fontes.clear()
	Som.limpa()
	TocaTrailer._guarda.clear()
	TocaTrailer._bola = null
	Telao.limpa()
	Ui.limpa()
	Lustro.limpa()
	Sons.limpa()
	Trilha.eu = null
	Espelho.limpa()
	Decisao._mat = null


## desenho() -> Image, ou Dictionary {img, ...} quando há dados junto. Roda em outra thread.
func textura(chave: String, desenho: Callable, ja := false) -> ImageTexture:
	_tick += 1
	_uso[chave] = _tick
	if _tex.has(chave):
		return _tex[chave]
	var t := ImageTexture.create_from_image(_vazia)
	_tex[chave] = t
	if ja or DisplayServer.get_name() == "headless":
		_guarda(chave, desenho.call())
		return t
	confere(desenho)
	_espera[chave] = true
	_tarefas[chave] = WorkerThreadPool.add_task(func(): _guarda.call_deferred(chave, desenho.call()), false, chave)
	if _tex.size() > LIMITE:
		_enxuga()
	return t


## O desenho roda em outra thread: se depender de uma tela, quebra quando ela fecha antes. Use função estática, RefCounted ou cópia local.
func confere(desenho: Callable) -> void:
	if desenho.get_object() is Node and desenho.get_object() != self: printerr("SCRIPT ERROR: desenho preso a uma tela: ", desenho, " em ", desenho.get_object())


func _guarda(chave: String, r) -> void:
	_espera.erase(chave)
	if _tarefas.has(chave):
		WorkerThreadPool.wait_for_task_completion(_tarefas[chave])
		_tarefas.erase(chave)
	var im: Image = r.img if r is Dictionary else r
	if r is Dictionary:
		_meta[chave] = r
		r.erase("img")
	if _tex.has(chave) and im:
		_tex[chave].set_image(im)
		_tamanhos[chave] = im.get_data_size()
		memoria += _tamanhos[chave]
		pico = maxi(pico, memoria)
		if memoria > BYTES_MAX or _tex.size() > LIMITE: _enxuga()
	pronta.emit(chave)


func dados(chave: String) -> Dictionary:
	return _meta.get(chave, {})


func ocupada() -> bool:
	return not _espera.is_empty()


func _enxuga() -> void:
	var ks := _uso.keys()
	ks.sort_custom(func(a, b): return _uso[a] < _uso[b])
	for k in ks:
		if memoria <= BYTES_MAX * 0.85 and _tex.size() <= LIMITE * 0.85: break
		# Só o cache é dono desta imagem. Respeita as texturas visíveis, inclusive os metadados.
		if _espera.has(k) or _tex[k].get_reference_count() > 1: continue
		memoria -= int(_tamanhos.get(k, 0))
		_tamanhos.erase(k)
		_tex.erase(k)
		_uso.erase(k)
		_meta.erase(k)


# ---------------------------------------------------------------- pedidos comuns

## Busto ilustrado de uma ficha física.
func busto(ficha: Dictionary, op: Dictionary, w: int, h: int, tipo := "busto") -> ImageTexture:
	return textura("b|%s%s|%s|%d|%d|%s" % [hash(ficha), "f" if ficha.has("linhas") else "", str(op), w, h, tipo], func():
		var s := Svg.new()
		var q := Corpo.quadro(tipo, 16.4)
		var dir := op.duplicate()
		if (ficha.has("assimetria") or ficha.has("retrato")) and tipo == "retrato" and not op.has("solto"):
			Figurino.Identidade.posar(ficha, dir)
			q = Rect2(-1.48, -1.41, 2.96, 3.73)
		var esc := maxf(w / q.size.x, h / q.size.y)
		var vb := Rect2(-w / esc * 0.5, q.position.y, w / esc, h / esc)
		if dir.has("fundo"): Figurino.Identidade.fundo(s, dir, vb)
		var c := Corpo.new(s, ficha, dir)
		if tipo == "inteiro":
			c.desenha()
		else:
			c.busto()
		if dir.has("fundo"):
			s.forma(Svg.ret(vb.position.x, vb.position.y, vb.size.x, vb.size.y), s.linear(Vector2(0, 0.92), Vector2(0, vb.end.y), [[0, Color(0.035, 0.04, 0.08, 0)], [1, Color(0.035, 0.04, 0.08, 0.52)]]))
		return s.imagem(w, h, vb))


## Folha de quadros do boneco isométrico. Direções em graus do mapa.
func boneco(ficha: Dictionary, op: Dictionary, pose: String, fases: int, direcoes: Array, w: int, h: int) -> ImageTexture:
	return textura("i|%s|%s|%s|%d|%s|%d" % [hash(ficha) if ficha.has("retrato") else ficha.semente, str(op), pose, fases, str(direcoes), h], func():
		return Boneco.folha(ficha, op, pose, fases, direcoes, w, h))
