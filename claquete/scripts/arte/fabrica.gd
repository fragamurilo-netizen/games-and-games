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
var _visto := {}         ## chave -> quando foi pedida pela última vez, em milissegundos
var _meta := {}          ## chave -> dicionário extra (posição do canto, por exemplo)
var _espera := {}
var _tarefas := {}       ## chave -> id da tarefa em segundo plano
var _tick := 0
var _proxima_limpeza := 0
var _vazia: Image
signal pronta(chave: String)


func _ready() -> void:
	_vazia = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	_abre_gaveta()


## Recursos guardados em variáveis estáticas precisam sair antes dos servidores do motor, senão o jogo quebra ao fechar.
func _exit_tree() -> void:
	for t in _tarefas.values():
		WorkerThreadPool.wait_for_task_completion(t)
	_tarefas.clear()
	_tex.clear()
	_bases.clear()
	_tamanhos.clear()
	_uso.clear()
	_visto.clear()
	_espera.clear()
	_meta.clear()
	memoria = 0
	Retrato._grad = null
	CenaIso._soma = null
	Solar.limpa()
	Figurante._mat_sombra = null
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
	_visto[chave] = Time.get_ticks_msec()
	if _tex.has(chave):
		return _tex[chave]
	var t := ImageTexture.create_from_image(_vazia)
	_tex[chave] = t
	if ja or DisplayServer.get_name() == "headless":
		_guarda(chave, desenho.call())
		return t
	confere(desenho)
	_espera[chave] = true
	_enfileira(chave, desenho)
	if _tex.size() > LIMITE:
		_enxuga()
	return t


func _enfileira(chave: String, desenho: Callable) -> void:
	var fraca: WeakRef = weakref(_tex[chave])
	var retrato := chave.begins_with("b|")
	_tarefas[chave] = WorkerThreadPool.add_task(func():
		var t = fraca.get_ref()
		# Quem pediu este retrato já saiu da tela: passa a vez para os que ainda estão nela.
		if retrato and t != null and t.get_reference_count() <= 2: _desiste.call_deferred(chave, desenho)
		else: _guarda.call_deferred(chave, desenho.call()), false, chave)


func _desiste(chave: String, desenho: Callable) -> void:
	if _tarefas.has(chave):
		WorkerThreadPool.wait_for_task_completion(_tarefas[chave])
		_tarefas.erase(chave)
	if not _tex.has(chave): return
	if _em_uso(chave):      # voltou a ser pedido enquanto saía da fila
		_enfileira(chave, desenho)
		return
	_espera.erase(chave)
	_tex.erase(chave)
	_uso.erase(chave)
	_visto.erase(chave)


## O desenho roda em outra thread: se depender de uma tela, quebra quando ela fecha antes. Use função estática, RefCounted ou cópia local.
## Outro idioma: letreiros, capas e placas saem de novo. Retrato não tem letra e fica.
func esquece() -> void:
	for k in _tex.keys():
		if _espera.has(k) or k.begins_with("b|") or k.begins_with("i|"): continue
		memoria -= int(_tamanhos.get(k, 0))
		for d in [_tex, _tamanhos, _uso, _visto, _meta]: d.erase(k)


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


## Alguém além do cache segura a textura. Ler do dicionário já conta uma referência a mais nesta chamada.
func _em_uso(chave: String) -> bool: return _tex[chave].get_reference_count() > 2


func _enxuga() -> void:
	var agora := Time.get_ticks_msec()
	if agora < _proxima_limpeza: return
	_proxima_limpeza = agora + 3000
	var ks := _uso.keys()
	ks.sort_custom(func(a, b): return _uso[a] < _uso[b])
	for k in ks:
		if memoria <= BYTES_MAX * 0.85 and _tex.size() <= LIMITE * 0.85: break
		# Só o cache é dono desta imagem. Respeita as texturas visíveis, inclusive os metadados.
		# O que foi pedido há menos de dois minutos fica, mesmo acima do limite: uma plateia troca de pose o tempo todo.
		# Peça pequena também fica: há telas que só a desenham, sem guardar a textura.
		if _espera.has(k) or agora - int(_visto[k]) < 120000 or int(_tamanhos.get(k, 0)) < 262144 or _em_uso(k): continue
		memoria -= int(_tamanhos.get(k, 0))
		_tamanhos.erase(k)
		_tex.erase(k)
		_uso.erase(k)
		_visto.erase(k)
		_meta.erase(k)


# ---------------------------------------------------------------- pedidos comuns

## Busto ilustrado de uma ficha física.
func busto(ficha: Dictionary, op: Dictionary, w: int, h: int, tipo := "busto") -> ImageTexture:
	var chave := "b|%s%s|%s|%d|%d|%s" % [hash(ficha), "f" if ficha.has("linhas") else "", str(op), w, h, tipo]
	var q := quadro_de(tipo, op)
	if tipo != "inteiro" and maxf(w / q.size.x, h / q.size.y) <= BASE and not op.has("malha"):
		var molde := "b|%s%s|%s|base|%s" % [hash(ficha), "f" if ficha.has("linhas") else "", str(op), tipo]
		return textura(chave, func(): return recorta_base(_base(molde, ficha, op, tipo, q), w, h, q))
	return textura(chave, func(): return _do_disco(chave, func(): return pinta_busto(ficha, op, w, h, tipo)))


## Miniatura não é desenhada de novo a cada tamanho: sai toda de um retrato só, recortado e reduzido.
const BASE := 64.0       ## pontos por unidade do rosto
const BASES_MAX := 260
var _bases := {}
var _trava_bases := Mutex.new()


func _base(molde: String, ficha: Dictionary, op: Dictionary, tipo: String, q: Rect2) -> Image:
	_trava_bases.lock()
	var im: Image = _bases.get(molde)
	_trava_bases.unlock()
	if im: return im
	im = _do_disco(molde, func(): return pinta_busto(ficha, op, int(q.size.x * BASE), int(q.size.y * BASE), tipo))
	_trava_bases.lock()
	if _bases.size() >= BASES_MAX: for k in _bases.keys().slice(0, 40): _bases.erase(k)
	_bases[molde] = im
	_trava_bases.unlock()
	return im


## O mesmo enquadramento de pinta_busto: encostado no alto, centrado, cobrindo o cartão inteiro.
static func recorta_base(im: Image, w: int, h: int, q: Rect2) -> Image:
	var esc := maxf(w / q.size.x, h / q.size.y)
	var k := im.get_width() / q.size.x
	var dim := Vector2i((Vector2(w, h) / esc * k).round()).min(im.get_size())
	var r := im.get_region(Rect2i((im.get_width() - dim.x) / 2, 0, dim.x, dim.y))
	if r.get_size() != Vector2i(w, h): r.resize(w, h, Image.INTERPOLATE_LANCZOS)
	return r


static func quadro_de(tipo: String, op: Dictionary) -> Rect2:
	if tipo in ["retrato", "cartao"] and not op.has("solto"):
		return Rect2(-1.48, -1.41, 2.96, 3.73) if tipo == "retrato" else Rect2(-1.4, -1.24, 2.8, 3.9)      # no cartão o nome cobre o pé: o rosto fica mais alto
	return Corpo.quadro(tipo, 16.4)


## O desenho em si, em qualquer thread. Retrato passa pela sessão de fotos: cada pessoa com o seu giro, a sua luz e o seu fundo.
static func pinta_busto(ficha: Dictionary, op: Dictionary, w: int, h: int, tipo: String) -> Image:
	var s := Svg.new()
	var q := quadro_de(tipo, op)
	var dir := op.duplicate()
	if tipo in ["retrato", "cartao"] and not op.has("solto"): Figurino.Identidade.posar(ficha, dir)
	var esc := maxf(w / q.size.x, h / q.size.y)
	var vb := Rect2(-w / esc * 0.5, q.position.y, w / esc, h / esc)
	if not dir.has("malha"): dir.malha = clampf(esc * 0.62, 34.0, 72.0)      # retrato pequeno não precisa de tanta pele
	dir.malha_corpo = clampf(esc * (0.62 if tipo == "inteiro" else 0.42), 10.0, 40.0)
	dir.vista = vb
	if dir.has("fundo"): Figurino.Identidade.fundo(s, dir, vb)
	var c := Corpo.new(s, ficha, dir)
	if tipo == "inteiro":
		c.desenha()
	else:
		c.busto()
	if dir.has("fundo"):
		s.forma(Svg.ret(vb.position.x, vb.position.y, vb.size.x, vb.size.y), s.linear(Vector2(0, 0.92), Vector2(0, vb.end.y), [[0, Color(0.035, 0.04, 0.08, 0)], [1, Color(0.035, 0.04, 0.08, 0.52)]]))
	return s.imagem(w, h, vb)


# ---------------------------------------------------------------- gaveta de retratos

## Retrato pronto fica guardado no disco do jogador: na próxima vez que a pessoa aparece, abre na hora.
const GAVETA := "user://retratos"
const GAVETA_MAX := 5000
var _gaveta := ""


func _abre_gaveta() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("editor"): return      # em desenvolvimento o motor muda toda hora
	var versao := String(ProjectSettings.get_setting("application/config/version", "0"))
	_gaveta = GAVETA + "/" + versao
	DirAccess.make_dir_recursive_absolute(_gaveta)
	var pasta := _gaveta
	WorkerThreadPool.add_task(func(): _arruma(pasta), false, "gaveta")


## Joga fora os retratos de versões antigas e os mais velhos quando passa do limite.
static func _arruma(pasta: String) -> void:
	for d in DirAccess.get_directories_at(GAVETA):
		if GAVETA + "/" + d == pasta: continue
		for f in DirAccess.get_files_at(GAVETA + "/" + d): DirAccess.remove_absolute(GAVETA + "/" + d + "/" + f)
		DirAccess.remove_absolute(GAVETA + "/" + d)
	var fs := Array(DirAccess.get_files_at(pasta))
	if fs.size() <= GAVETA_MAX: return
	var idade := {}
	for f in fs: idade[f] = FileAccess.get_modified_time(pasta + "/" + f)
	fs.sort_custom(func(a, b): return idade[a] < idade[b])
	for f in fs.slice(0, fs.size() - GAVETA_MAX * 3 / 4): DirAccess.remove_absolute(pasta + "/" + f)


func _do_disco(chave: String, desenho: Callable) -> Image:
	if _gaveta == "": return desenho.call()
	var arq := _gaveta + "/" + chave.md5_text() + ".webp"
	if FileAccess.file_exists(arq):
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(arq)) == OK and not im.is_empty(): return im
	var nova: Image = desenho.call()
	if nova:
		var f := FileAccess.open(arq + "." + str(OS.get_thread_caller_id()), FileAccess.WRITE)
		if f:
			f.store_buffer(nova.save_webp_to_buffer(true, 0.92))
			f.close()
			DirAccess.rename_absolute(arq + "." + str(OS.get_thread_caller_id()), arq)      # só vira retrato quando está inteiro
	return nova


## Folha de quadros do boneco isométrico. Direções em graus do mapa.
func boneco(ficha: Dictionary, op: Dictionary, pose: String, fases: int, direcoes: Array, w: int, h: int) -> ImageTexture:
	return textura("i|%s|%s|%s|%d|%s|%d" % [hash(ficha) if ficha.has("retrato") else ficha.semente, str(op), pose, fases, str(direcoes), h], func():
		return Boneco.folha(ficha, op, pose, fases, direcoes, w, h))
