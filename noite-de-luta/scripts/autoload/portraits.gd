extends Node
## Retratos em textura. O PortraitView desenha cada rosto com dezenas de milhares de triângulos e
## leva de 200 a 700 ms para montar um (várias vezes isso em celular fraco); posto direto na tela,
## ele travava a abertura das listas e pesava em cada quadro da rolagem. Aqui cada retrato é
## montado uma vez, fora da tela e em outra thread, vira uma imagem e fica guardado na memória e
## em disco. As telas mostram a imagem com o `Portrait` (um quadrilátero).
##
## Primeiro busca na memória e no disco. Para os fictícios, uma thread
## monta os parâmetros de Studio e carrega as pranchas necessárias.
## Para um desenho sob medida, monta os triângulos de PortraitView.
## Um SubViewport renderiza o resultado uma vez e o envia ao cache.
##
## 1.75: o retrato aparece uma vez só, no tamanho e no enquadramento certos. Antes a tela mostrava
## na hora o mesmo rosto de outro tamanho (que tinha outro enquadramento: zoom fechado e pouca
## resolução) ou o desenho da versão anterior, e trocava pelo certo quando ficava pronto.

## Muda quando o desenho do retrato muda (os arquivos antigos deixam de valer).
const VERSION := 123
const SILHOUETTE := preload("res://assets/portrait/silhueta.svg")
const SILHOUETTE_KEY := -2
const Studio := preload("res://scripts/generation/studio_portrait.gd")
## No Android os arquivos ficam na pasta de cache do sistema, fora do `user://`: o backup do
## Android leva o `user://` inteiro e desiste se passar de 25 MB (e os retratos passam). O sistema
## pode limpar essa pasta quando faltar espaço; o retrato só é montado de novo.
static var DIR: String = _dir()
## Os arquivos de cada versão do desenho ficam numa pasta própria: a limpeza apaga as pastas das
## versões anteriores (e os arquivos soltos de antes da 1.75) de uma vez, em segundo plano.
static var VDIR: String = DIR.path_join("v%d" % VERSION)
const OLD_DIR := "user://cache/retratos"
## Tamanhos guardados: [lado em que o retrato é montado, lado da textura].
const SIZES := [[64, 144], [112, 256], [220, 512], [440, 1024]]
## Memória de textura que os retratos podem ocupar.
const BUDGET := 80 * 1024 * 1024
## 3.45: no celular o teto é menor (as telas do Mundo real já passam de 600 MB com os scripts).
static var budget: int = (48 if OS.has_feature("mobile") else 80) * 1024 * 1024
## Arquivos guardados em disco antes de apagar os mais antigos.
const DISK_MAX := 4000
## Um retrato novo fotografado por quadro, no máximo. Não fotografa logo depois de uma troca de
## tela (`NAV_QUIET` quadros, a transição) nem quando o quadro anterior já passou de `SLOW_FRAME`
## segundos; depois de `MAX_SKIP` quadros esperando, fotografa assim mesmo.
const RENDERS_PER_FRAME := 1
const NAV_QUIET := 10
const SLOW_FRAME := 0.03
const MAX_SKIP := 3
## Retratos lidos do disco que viram textura num quadro (o resto fica para o seguinte).
const LOADS_PER_FRAME := 12
## Com a tela em `hurry` aberta, quantos retratos novos saem por quadro.
const RENDERS_IN_HURRY := 2

class Job:
	var key := 0
	var bucket := 0
	var frame := 0
	var seq := 0
	var want := 0
	var keep := false
	## Camadas já assadas em triângulos (`PortraitBake`): a thread principal só as reproduz.
	var layers: Array = []
	var studio: Dictionary = {}
	var pages: Dictionary = {}
	var holds_slot := false
	var image: Image
	var save := false
	var path := ""
	## Retrato de passagem (as miniaturas do editor de visual): não vai para o disco.
	var temp := false
	var photograph := false
	## O arquivo da foto existe e não abriu (sendo trocado naquele instante, ou estragado).
	var unread := false
	## O que montar, quando o arquivo não está no disco (o PortraitView nasce, monta e some na
	## própria thread: fora da árvore, nada dele passa pela thread principal).
	var spec: Dictionary = {}

# As imagens de um retrato realista só existem até a foto. Uma pessoa por
# vez com as referências abertas evita que uma lista inteira as retenha.
var _page_slot := Semaphore.new()
# No tamanho das listas cada pessoa ocupa poucos megabytes: uma por thread e mais uma esperando a foto.
var _list_slot := Semaphore.new()

var _mem: Dictionary = {} # chave -> [textura, bytes]
var _order: Array = [] # chaves, da menos para a mais recente
var _bytes := 0
var _jobs: Dictionary = {} # chave -> Job (pedidos em andamento)
var _waiters: Dictionary = {} # chave -> Array de Portrait
var _threads: Array = []
var _sem := Semaphore.new()
var _lock := Mutex.new()
var _queue: Array = [] # esperando uma thread
var _done: Array = [] # prontos para a thread principal
var _exit := false
## Quadros seguidos sem fotografar por a tela estar ocupada (ver `MAX_SKIP`).
var _skipped := 0
## O último quadro passou do tempo: as threads esperam um pouco antes de montar o próximo.
var _slow := false
var _seq := 0
## A tela em que o retrato é o conteúdo (a seleção de lutador). Com ela à vista ninguém espera por um quadro mais folgado:
## a 30 quadros por segundo todo quadro parecia lento, e cada rosto perdia mais 150 ms.
var hurry: Control
var _rendering := 0
var _disk_ok := false
## Contadores para as sondas de desempenho.
var made := 0
var loaded := 0
var read_ms := 0.0
## Tempo da thread principal gasto aqui (fila, foto no SubViewport, textura) e o pior quadro.
var main_ms := 0.0
var main_worst_ms := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	# As tabelas preguiçosas do gerador nascem aqui, antes de qualquer thread precisar delas.
	FaceGen.features(1, 1, 25, {})
	_disk_ok = _cache_ready()
	_page_slot.post()
	# Celular de 8 núcleos: 3 montando ao mesmo tempo (eram 4, e os núcleos rápidos ficavam todos
	# ocupados: a tela engasgava enquanto as listas montavam os retratos).
	var n := clampi(int(OS.get_processor_count() * 0.5), 1, 3)
	for i in n:
		var t := Thread.new()
		t.start(_worker)
		_threads.append(t)
	for i in n + 1:
		_list_slot.post()
	if _disk_ok:
		_trim_task = WorkerThreadPool.add_task(_trim_disk, false, "retratos: limpar cache")


## A limpeza do cache em disco, que roda em outra thread: recolhida ao fechar.
var _trim_task := -1


func _exit_tree() -> void:
	# Cabeças e retratos montados em outra thread fora desta fila: encerrar antes de fechar.
	BodyView.drain()
	PortraitView.drain_async()
	HumanPortrait.drain()
	HumanPhoto.drain()
	preload("res://scripts/core/back_tasks.gd").drain()
	if _trim_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_trim_task)
		_trim_task = -1
	_exit = true
	for t: Thread in _threads:
		_sem.post()
		_page_slot.post()
		_list_slot.post()
	for t: Thread in _threads:
		# Abrir uma textura fora da linha principal espera resposta do vídeo: atende a fila até a thread acabar.
		while t.is_alive():
			RenderingServer.force_sync()
			OS.delay_msec(1)
		t.wait_to_finish()
	_threads.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		_trim_mem(budget / 4)


## Qual dos tamanhos guardados serve para um retrato de `px` na tela.
static func bucket_for(px: int) -> int:
	if px <= 84:
		return 0
	if px <= 150:
		return 1
	# O maior só serve ao ensaio de estúdio e à exportação em tela cheia.
	return 2 if px <= 320 else 3


## O que identifica um retrato: {seed, eth, age, look, trim, suit, accent}.
## Há o que mostrar dele? Quem só existe por foto, e ainda sem a foto no aparelho, é uma silhueta.
static func has_face(w: GameWorld, f: Fighter) -> bool:
	return not spec_of(w, f).get("photo_only", false) or RealPhotos.show_photo(f, w)


static func spec_of(w: GameWorld, f: Fighter, preview_style := "") -> Dictionary:
	var drawing := (AppSettings.portrait_style if preview_style == "" else preview_style) == "2d"
	var real := RealPhotos.real_identity(f, w)
	var saved := RealPhotos.show_photo(f, w)
	# Atleta real sem foto no aparelho: o modo Realista mostra o retrato medido
	# nas fotos dele (3.84). Sem medida, ou no modo 2D, continua a silhueta. O
	# caminho fica no pedido para a tela acompanhar o primeiro download.
	var scan := PortraitLikeness.key_for(f, w) if (real or Edition.faces) and not drawing else ""
	if real and ((not saved and scan.is_empty()) or (saved and not drawing and preview_style.is_empty())):
		var record := {"photo_only":true, "studio":true}
		if saved or RealPhotos.eligible(f, w):
			record["photo_path"] = RealPhotos.path_of(f)
			RealPhotos.bind_photo(record)
		return record
	var kit := Wardrobe.fight_kit(w,f)
	var spec := {"seed": f.face_seed, "eth": f.eth, "age": w.age_of(f) if w != null else 28, "look": RealPhotos.portrait_look(f, w),
		"trim": kit.trim, "gear": kit.color}
	# Mundo real com foto de verdade guardada no aparelho (1.80): o retrato é a foto.
	if not real and w != null and not f.injury.is_empty():
		var mark := _recovery(f, w.week)
		if mark.x != PortraitView.Recovery.NONE:
			# A imagem de uma fase dura poucas semanas. Mantém o cache
			# em memória sem enviar a textura de recuperação ao disco.
			spec["recovery"] = mark
			spec["temp"] = true
	# Pose e luz de estúdio para todo lutador desenhado (3.35.0), não só o elenco licenciado:
	# as telas das outras ligas mostram o mesmo recorte e a mesma luz das fotos oficiais.
	spec["studio"] = true
	# A preferência 2D desliga a foto somente na apresentação.
	if not drawing and preview_style.is_empty() and saved:
		spec["photo_path"] = RealPhotos.path_of(f)
		RealPhotos.bind_photo(spec)
	if spec.get("studio", false) and not spec.has("photo"):
		# A pose entra na chave do cache sem alterar o visual salvo do atleta.
		spec.look = spec.look.duplicate()
		spec.look["studio_pose"] = true
		# As réguas do corpo não chegam ao retrato: mexer nelas não refaz a imagem.
		spec.look.erase(Sculpt.BODY)
		# A mesma precisão do campo visual no save, inclusive nos 93 kg.
		if spec.look.has("wt"):
			spec.look.wt = snappedf(float(spec.look.wt), 0.001)
		if real or not scan.is_empty():
			# A seleção acontece na exibição e não grava peças no save.
			spec["roster"] = true
			if not scan.is_empty():
				spec["scan"] = scan
				if real and not saved and preview_style.is_empty():
					spec["photo_path"] = RealPhotos.path_of(f)
		if drawing:
			spec.look["fem"] = int(f.is_female())
		elif Studio.eligible(f, spec.look, real or not scan.is_empty()):
			# Masculino é o padrão de FaceGen. Não inventar um campo nas fichas antigas.
			if f.is_female() or spec.look.has("fem"):
				spec.look["fem"] = 1 if f.is_female() else 0
			spec["procedural"] = true
	return spec


## Somente lesões faciais documentadas. O prontuário não guarda o lado,
## então a foto usa um lado constante durante toda a mesma ocorrência.
static func _recovery(f: Fighter, week: int) -> Vector3i:
	var injury := f.injury
	if injury.get("part") != "rosto" or int(injury.get("weeks", 0)) <= 0 or not injury.has("w0"):
		return Vector3i.ZERO
	var start := int(injury.w0)
	var elapsed := week - start
	if elapsed < 0 or elapsed > 3:
		return Vector3i.ZERO
	var kind := PortraitView.Recovery.NONE
	match String(injury.get("key", "")):
		"corte": kind = PortraitView.Recovery.BROW
		"nariz": kind = PortraitView.Recovery.NOSE
		"orbita": kind = PortraitView.Recovery.ORBIT
		_: return Vector3i.ZERO
	var side := 1 if (hash([f.face_seed, start, kind]) & 1) == 0 else -1
	return Vector3i(kind, mini(elapsed + 1, 3), side)


static func key_of(spec: Dictionary, bucket: int) -> int:
	return key_v(spec, bucket, VERSION)


## A chave do mesmo retrato no desenho da versão `ver` (o nome do arquivo que ela gravou).
static func key_v(spec: Dictionary, bucket: int, ver: int) -> int:
	if spec.get("photo_only", false) and not spec.has("photo"):
		return SILHOUETTE_KEY
	var base := hash([ver, bucket, int(spec.get("seed", 0)), int(spec.get("eth", 0)), int(spec.get("age", 0)), spec.get("look", {}),
		bool(spec.get("suit", false)), spec.get("trim", Color.BLACK), spec.get("accent", Color.BLACK), spec.get("gear",Color("16161a")),
		String(spec.get("photo", ""))])
	if ver >= 79 and spec.get("procedural", false):
		base = hash([base, "estudio"])
		# A câmera frontal explícita e a ficha compartilham uma textura.
		if ver >= 106 and spec.has("press_side") and (ver < 110 or int(spec.press_side) != 0):
			base = hash([base, "cartaz", int(spec.press_side)])
		if ver >= 110:
			var mood := Studio.editorial_mood(spec)
			if mood != 0:
				base = hash([base, "expressao", mood])
		if ver >= 90 and spec.get("roster", false):
			base = hash([base, "elenco"])
		if ver >= 100 and spec.has("scan"):
			base = hash([base, spec.scan])
	if ver >= 58 and spec.has("recovery"):
		base = hash([base, spec.recovery])
	# A mesma chave serve ao disco e à fila de renderização. Guardar os
	# bits do molde acima do hash evita trocar duas pessoas de molde
	# distinto mesmo se os resumos de 32 bits coincidirem.
	if ver >= 85:
		var cast := int(spec.get("look",{}).get("studio_cast",0))
		base |= ((hash(cast) & 0x7fffffff) if ver >= 100 else (cast & 0x1fffffff)) << 32
	return base


## A textura, se já estiver na memória.
func texture(key: int) -> Texture2D:
	if key == SILHOUETTE_KEY:
		return SILHOUETTE
	if not _mem.has(key):
		return null
	if _order.is_empty() or int(_order.back()) != key:
		_order.erase(key)
		_order.append(key)
	return _mem[key][0]


## Pede um retrato para mostrar em `who` (um Portrait). Devolve a chave; a textura chega por
## `who._on_texture` quando não estava na memória.
func want(spec: Dictionary, px: int, who: Object = null) -> int:
	var bucket := bucket_for(px)
	if bucket == 3 and not spec.get("procedural", false):
		bucket = 2
	var key := key_of(spec, bucket)
	# O processo desativado não recolhe resultados nem libera as páginas.
	# Preservar a chave, sem iniciar trabalho que ninguém vai consumir.
	if key == SILHOUETTE_KEY or _mem.has(key) or process_mode == Node.PROCESS_MODE_DISABLED:
		return key
	if who != null:
		if not _waiters.has(key):
			_waiters[key] = []
		(_waiters[key] as Array).append(who)
	var job: Job = _jobs.get(key)
	_lock.lock()
	if job != null:
		job.want += 1 if who != null else 0
		job.keep = job.keep or who == null
		job.frame = maxi(job.frame, Engine.get_process_frames() if who != null else 0)
		_lock.unlock()
		return key
	job = Job.new()
	job.key = key
	job.bucket = bucket
	job.want = 1 if who != null else 0
	job.keep = who == null
	job.frame = Engine.get_process_frames() if who != null else 0
	_seq += 1
	job.seq = _seq
	job.path = VDIR.path_join("%d.webp" % key) if _disk_ok else ""
	job.temp = bool(spec.get("temp", false))
	job.spec = spec.duplicate() if spec.has("photo_path") else spec
	_jobs[key] = job
	_queue.append(job)
	_lock.unlock()
	_sem.post()
	set_process(true)
	return key


## Quem pediu saiu da tela antes de o retrato ficar pronto.
func release(key: int, who: Object) -> void:
	if _waiters.has(key):
		var lst: Array = _waiters[key]
		lst.erase(who)
		if lst.is_empty():
			_waiters.erase(key)
	var job: Job = _jobs.get(key)
	if job != null:
		_lock.lock()
		job.want = maxi(0, job.want - 1)
		_lock.unlock()


## Deixa prontos, sem pressa, retratos que o jogador deve ver logo (a equipe, os campeões).
func prewarm(w: GameWorld, fighters: Array, px: int = 72) -> void:
	for f: Fighter in fighters:
		if f != null:
			want(spec_of(w, f), px)


## Retratos (e cabeças das figuras de corpo inteiro) ainda sendo feitos em segundo plano.
func pending() -> int:
	return _jobs.size() + BodyView.pending + PortraitView.async_pending


func _view(spec: Dictionary, logical: int) -> PortraitView:
	var v := PortraitView.new()
	v.stage = false
	v.size = Vector2(logical, logical)
	if bool(spec.get("suit", false)):
		v.fight_body = false
		v.set_person(int(spec.get("seed", 1)), int(spec.get("eth", 1)), int(spec.get("age", 40)), spec.get("accent", Color("#C8102E")), spec.get("look", {}))
	else:
		var look: Dictionary = spec.get("look", {})
		v.athlete_portrait = not (look.has("geo") or look.has("scan") or look.has("scanb"))
		v.recovery = spec.get("recovery", Vector3i.ZERO)
		v.gear_trim = spec.get("trim", Color("#C8102E"))
		v.gear_color = spec.get("gear",Color("16161a"))
		v.set_face(int(spec.get("seed", 1)), int(spec.get("eth", 1)), int(spec.get("age", 28)), spec.get("look", {}))
	return v


# ---------------------------------------------------------------------------
# Threads
# ---------------------------------------------------------------------------

func _worker() -> void:
	while true:
		_sem.wait()
		if _exit:
			return
		_lock.lock()
		var job := _pick()
		_lock.unlock()
		if job == null:
			continue
		if job.save:
			if job.image != null:
				# Evita sangramento de cor entre olhos, cílios e pele quando
				# o jogo reabre uma miniatura. A ficha grande fica compacta.
				job.image.save_webp(job.path, job.image.get_width() > 144, 0.965)
			continue
		if job.want > 0 or job.keep:
			if job.spec.has("photo"):
				var photo := String(job.spec.photo).get_slice("#", 0)
				var px := int(SIZES[job.bucket][1])
				if job.spec.get("ranking_pose", false):
					job.image = RealPhotos.image_at(photo + ".pose.webp", px)
				if job.image == null and job.spec.get("bust", false):
					job.image = RealPhotos.image_at(photo + ".bust.webp", px)
				if job.image == null:
					job.image = RealPhotos.image_at(photo, px)
				job.photograph = job.image != null
				# Nunca montar um avatar se o arquivo real falhar na leitura.
				if not job.photograph and job.spec.get("photo_only", false):
					job.unread = true
					_lock.lock()
					_done.append(job)
					_lock.unlock()
					continue
			if job.image == null and _disk_ok and not job.temp and FileAccess.file_exists(job.path):
				var img := Image.load_from_file(job.path)
				if img != null and not img.is_empty() and img.get_width() == int(SIZES[job.bucket][1]):
					if img.get_format() != Image.FORMAT_RGBA8:
						img.convert(Image.FORMAT_RGBA8)
					job.image = img
			if job.image == null:
				# Tela engasgando: dá a vez à thread principal antes de montar mais um.
				var wait := 0
				while _slow and not _exit and wait < 6:
					OS.delay_msec(25)
					wait += 1
				if job.spec.get("procedural", false):
					job.studio = Studio.recipe(job.spec)
					job.studio["ink_mask"] = Studio.ink_for(job.studio)
					job.studio["ink_face"] = Studio.face_ink_for(job.studio)
					job.studio["mesh"] = Studio.mesh_of(job.studio)
					_slot_of(job).wait()
					if _exit:
						return
					job.holds_slot = true
					job.pages = Studio.load_pages(bool(job.spec.look.get("fem", 0)), job.studio, int(SIZES[job.bucket][1]))
					if job.pages.get("base_map") == null:
						job.studio.clear()
						_release_pages(job)
				if job.studio.is_empty():
					job.layers = _build(job)
		_lock.lock()
		_done.append(job)
		_lock.unlock()


func _slot_of(job: Job) -> Semaphore:
	return _list_slot if job.bucket <= 1 else _page_slot


func _release_pages(job: Job) -> void:
	if job.holds_slot:
		job.pages = {}
		job.holds_slot = false
		_slot_of(job).post()


## Monta o retrato num PortraitView solto (fora da árvore, nesta thread) e assa os comandos em
## listas de triângulos: o desenho na thread principal passa de ~1500 chamadas para ~25.
## Os primeiros desenhos da sessão saem um de cada vez, pelo mesmo motivo de Career._warm_fights.
var _build_turn := Mutex.new()
var _built := 0
const WARM_BUILDS := 16


func _build(job: Job) -> Array:
	if _built >= WARM_BUILDS:
		return _draw_layers(job)
	_build_turn.lock()
	var out := _draw_layers(job)
	_built += 1
	_build_turn.unlock()
	return out


func _draw_layers(job: Job) -> Array:
	var pv := _view(job.spec, int(SIZES[job.bucket][0]))
	var layers := pv.build_layers()
	pv.free()
	for l: Array in layers:
		l[1] = PortraitBake.bake(l[1])
	return layers


## O pedido mais recente primeiro e, dentro do mesmo quadro, na ordem em que a tela pediu (de
## cima para baixo). Gravar em disco fica para quando não há retrato esperando.
func _pick() -> Job:
	var best := -1
	for i in _queue.size():
		var j: Job = _queue[i]
		if j.save:
			if best < 0:
				best = i
			continue
		if best < 0 or (_queue[best] as Job).save:
			best = i
			continue
		var b: Job = _queue[best]
		var ja := j.want > 0
		var ba := b.want > 0
		if ja != ba:
			if ja:
				best = i
			continue
		if j.frame > b.frame or (j.frame == b.frame and j.seq < b.seq):
			best = i
	if best < 0:
		return null
	var out: Job = _queue[best]
	_queue.remove_at(best)
	return out


static func _dir() -> String:
	if OS.get_name() == "Android":
		var c := OS.get_cache_dir()
		if c.is_absolute_path() and c != "/":
			return c.path_join("retratos")
	return OLD_DIR


## Em uma falha de inicialização, abrir "" pode devolver a pasta de trabalho.
## Só os dois caminhos do aplicativo são válidos. Não seguir links sob eles.
static func _cache_root_allowed(path: String) -> bool:
	if path.is_empty() or (path != OLD_DIR and path != _dir()):
		return false
	if path == OLD_DIR:
		var user := DirAccess.open("user://")
		if user == null or user.is_link("cache"):
			return false
	var parent := DirAccess.open(path.get_base_dir())
	return parent == null or not parent.is_link("retratos")


static func _cache_ready() -> bool:
	if DIR != _dir() or VDIR != DIR.path_join("v%d" % VERSION) or not _cache_root_allowed(DIR):
		return false
	var root := DirAccess.open(DIR)
	if root != null and root.is_link(VDIR.get_file()):
		return false
	return DirAccess.make_dir_recursive_absolute(VDIR) == OK or DirAccess.dir_exists_absolute(VDIR)


static func _portrait_file(name: String) -> bool:
	return name.get_extension() == "webp" and name.get_basename().is_valid_int()


## Limpeza rasa. Arquivos alheios ao jogo e subpastas desconhecidas
## ficam intactos, inclusive se estiverem em um cache antigo.
static func _clear_previous(path: String, keep: String) -> void:
	if not _cache_root_allowed(path):
		return
	var root := DirAccess.open(path)
	if root == null:
		return
	for name in root.get_files():
		if _portrait_file(name) and not root.is_link(name):
			root.remove(name)
	for sub in root.get_directories():
		if sub == keep or not sub.begins_with("v") or not sub.substr(1).is_valid_int() or root.is_link(sub):
			continue
		var old := DirAccess.open(path.path_join(sub))
		if old == null:
			continue
		for name in old.get_files():
			if _portrait_file(name) and not old.is_link(name):
				old.remove(name)
		if old.get_files().is_empty() and old.get_directories().is_empty():
			root.remove(sub)


func _trim_disk() -> void:
	if not _cache_ready():
		return
	var root := DIR
	var version := VDIR
	if root != OLD_DIR:
		_clear_previous(OLD_DIR, "")
	_clear_previous(root, version.get_file())
	var d := DirAccess.open(version)
	if d == null:
		return
	var files := d.get_files()
	if files.size() <= DISK_MAX:
		return
	var rows: Array = []
	for name in files:
		if _portrait_file(name) and not d.is_link(name):
			rows.append([FileAccess.get_modified_time(version.path_join(name)), name])
	if rows.size() <= DISK_MAX:
		return
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for i in rows.size() - DISK_MAX * 3 / 4:
		d.remove(String(rows[i][1]))


# ---------------------------------------------------------------------------
# Thread principal
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _jobs.is_empty() and _rendering == 0:
		_slow = false
		set_process(false)
		return
	_slow = delta > SLOW_FRAME and not _hurrying()
	var t0 := Time.get_ticks_usec()
	_step()
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	main_ms += ms
	main_worst_ms = maxf(main_worst_ms, ms)


func _hurrying() -> bool:
	return is_instance_valid(hurry) and hurry.is_visible_in_tree()


func _step() -> void:
	# Fotografar agora? Não logo depois de trocar de tela nem com o quadro anterior lento (a
	# não ser que já tenha esperado `MAX_SKIP` quadros).
	var room := (RENDERS_IN_HURRY if _hurrying() else RENDERS_PER_FRAME) - _rendering
	if room > 0:
		var quiet := Engine.get_process_frames() - UIManager.nav_frame < NAV_QUIET
		if (quiet or _slow) and _skipped < MAX_SKIP:
			_skipped += 1
			room = 0
	var loads := LOADS_PER_FRAME
	while true:
		_lock.lock()
		var job: Job = null
		for i in _done.size():
			var j: Job = _done[i]
			var skipped := j.layers.is_empty() and j.studio.is_empty()
			if (j.image != null and loads > 0) or (j.image == null and (skipped or room > 0)):
				job = j
				_done.remove_at(i)
				break
		_lock.unlock()
		if job == null:
			break
		if job.unread:
			_unread(job)
		elif job.spec.get("photo_only", false) and not job.photograph:
			# 4.22: quem pediu saiu da tela antes de a foto abrir. Isso não é foto ausente: guardar a
			# silhueta aqui deixava o atleta sem rosto até o jogo fechar.
			_drop(job)
		elif job.image != null:
			loads -= 1
			loaded += 1
			_finish(job, job.image, false)
		elif job.layers.is_empty() and job.studio.is_empty():
			# Ninguém mais queria: o pedido some sem custo.
			_drop(job)
		else:
			room -= 1
			_skipped = 0
			_render(job)


## A foto não abriu. A silhueta aparece agora, sem ficar guardada: na próxima vez que o atleta for
## pedido o arquivo é lido de novo.
func _unread(job: Job) -> void:
	_jobs.erase(job.key)
	var lst: Array = _waiters.get(job.key, [])
	_waiters.erase(job.key)
	for who in lst:
		if is_instance_valid(who):
			who.call(&"_on_texture", SILHOUETTE)


func _drop(job: Job) -> void:
	_jobs.erase(job.key)
	if _waiters.has(job.key):
		# Alguém voltou a pedir enquanto o pedido era descartado: recomeça.
		var lst: Array = (_waiters[job.key] as Array).duplicate()
		_waiters.erase(job.key)
		for who in lst:
			if is_instance_valid(who):
				who.call(&"_retry")


## Fotografa o retrato montado: um SubViewport transparente desenhado uma vez.
func _render(job: Job) -> void:
	_rendering += 1
	var logical := float(SIZES[job.bucket][0])
	var px := int(SIZES[job.bucket][1])
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not job.studio.is_empty():
		vp.add_child(Studio.draw_at(px, job.studio, job.pages))
	else:
		var r := Replayer.new()
		r.layers = job.layers
		r.size = Vector2(logical, logical)
		r.scale = Vector2(px / logical, px / logical)
		vp.add_child(r)
		vp.add_child(photo_grade(px, Vector2.ZERO, job.spec))
	add_child(vp)
	await RenderingServer.frame_post_draw
	var img: Image = null
	if is_instance_valid(vp):
		var t0 := Time.get_ticks_usec()
		img = vp.get_texture().get_image()
		read_ms += float(Time.get_ticks_usec() - t0) / 1000.0
		vp.queue_free()
	_rendering -= 1
	job.layers = []
	_release_pages(job)
	if img == null or img.is_empty():
		_drop(job)
		return
	made += 1
	_finish(job, img, true)


## Revelação de foto por cima do retrato desenhado (1.37.0): microcontraste, curva em S, meios-tons
## menos saturados e grão fino, no lugar do acabamento liso de ilustração. `px` é o lado em pixels.
const GRADE := preload("res://assets/portrait/photo_grade.gdshader")


static func photo_grade(px: int, rect_size := Vector2.ZERO, spec: Dictionary = {}) -> ColorRect:
	var g := ColorRect.new()
	g.size = rect_size if rect_size != Vector2.ZERO else Vector2(px, px)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = GRADE
	# Referências do scanner e catálogos usam somente a revelação base.
	if not spec.is_empty() and not spec.get("suit", false):
		m.set_shader_parameter(&"skin_finish", true)
		m.set_shader_parameter(&"studio", spec.get("studio", false))
		m.set_shader_parameter(&"seed", float(int(spec.get("seed", 0)) & 1023) * 0.125)
	m.set_shader_parameter(&"radius_px", maxf(0.8, px * 0.006))
	# Miniatura: menos microcontraste (com poucos pixels ele vira serrilhado)
	m.set_shader_parameter(&"clarity", lerpf(0.3, 0.65, clampf((px - 144.0) / 368.0, 0.0, 1.0)))
	m.set_shader_parameter(&"grain", 0.012 if px < 200 else 0.02)
	if spec.get("studio", false) and not spec.get("suit", false):
		# O desenho de referência já tem luz de malha. Evita saturar
		# novamente a pele nas bochechas, na testa e na garganta.
		m.set_shader_parameter(&"contrast", 0.246)
		m.set_shader_parameter(&"saturation", 0.93)
		m.set_shader_parameter(&"grain", 0.009 if px < 200 else 0.013)
	g.material = m
	return g


func _finish(job: Job, img: Image, fresh: bool) -> void:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	if job.photograph:
		tex.set_meta(&"photograph", true)
	var bytes := img.get_width() * img.get_height() * 4
	_publish(job, tex, bytes)
	if fresh and _disk_ok and not job.temp:
		var s := Job.new()
		s.save = true
		s.image = img
		s.path = job.path
		_lock.lock()
		_queue.append(s)
		_lock.unlock()
		_sem.post()


func _publish(job: Job, tex: Texture2D, bytes: int) -> void:
	_mem[job.key] = [tex, bytes]
	_order.append(job.key)
	_bytes += bytes
	_jobs.erase(job.key)
	if _waiters.has(job.key):
		var lst: Array = _waiters[job.key]
		_waiters.erase(job.key)
		for who in lst:
			if is_instance_valid(who):
				who.call(&"_on_texture", tex)
	_trim_mem(budget)


func _trim_mem(limit: int) -> void:
	while _bytes > limit and _order.size() > 1:
		var k: int = _order.pop_front()
		if _mem.has(k):
			_bytes -= int(_mem[k][1])
			_mem.erase(k)


## Desenha as camadas gravadas de um retrato (dentro do SubViewport).
class Replayer extends Control:
	var layers: Array = []

	func _init() -> void:
		clip_contents = true

	func _draw() -> void:
		for l: Array in layers:
			PortraitView.replay_to(self, l[1])
