extends Node
## Carreira em andamento: o mundo, começar, salvar e carregar, em três espaços de carreira.
##
## Salvar monta o mundo inteiro em texto, e isso pesa em celular fraco. Por isso as telas só
## avisam que há o que salvar (`save_now`); o arquivo é escrito de fato quando o jogador fica
## alguns segundos sem tocar na tela, na virada da semana e quando o app sai de cena.
##
## Desde a 1.33 o save é `carreira.sav`: a primeira linha é o resumo para o menu (JSON), a
## segunda é `NDL1 <tamanho>` ou `NDL2 <tamanho>` (históricos agrupados) e o resto é o mundo em JSON comprimido com zstd (cerca de um
## quinto do tamanho). Na linha principal só se monta o dicionário e uma cópia dele; o texto,
## a compressão e a escrita vão para outra thread (`_write_async`). Ao pausar ou fechar o app
## a escrita é feita na hora, inteira (`flush`). O `carreira.json` das versões antigas continua
## abrindo; a primeira gravação já sai no formato novo e apaga o antigo.
##
## Três espaços de carreira (`slot`, 1 a 3): o 1 é o `carreira.sav` de sempre (o das versões
## antigas, da exportação e do backup), os outros são `carreira_2.sav` e `carreira_3.sav`, cada um
## com a sua cópia de segurança. Tudo que lê ou grava o save usa o espaço atual; o menu escolhe
## o espaço (`use_slot`) e o `Continuar` abre o último jogado (`AppSettings.last_slot`).

signal world_changed
## A gravação da carreira falhou (o UIManager avisa o jogador).
signal save_failed

const Exhibition := preload("res://scripts/systems/exhibition_roster.gd")

const SAVE_PATH := "user://carreira.sav"
## Save das versões até a 1.32 (JSON puro, mesma primeira linha de resumo).
const LEGACY_PATH := "user://carreira.json"
## Cópia do save como ele estava antes de ser aberto por uma versão diferente do jogo (ou antes
## de importar outra carreira). Segue o formato do arquivo copiado.
const BACKUP_PATH := "user://carreira_anterior.sav"
const LEGACY_BACKUP := "user://carreira_anterior.json"
const SLOTS := 3
## Espaço de carreira em uso (1 a 3). Estático: as funções de arquivo também são.
static var slot := 1
## Marca da segunda linha do formato comprimido.
const MAGIC := "NDL1"
const ARCHIVE_MAGIC := "NDL2"
const MAX_RAW_BYTES := 128 * 1024 * 1024
## Tempo sem toque para escrever o que está pendente.
const SAVE_IDLE_MS := 2500
## Entre duas gravações por ociosidade, pelo menos este tempo (a virada de semana e a pausa do
## app gravam sempre).
const SAVE_GAP_MS := 15000

var world: GameWorld = null
## Sobe sempre que o mundo pode ter mudado (algo foi salvo, a semana virou, o jogador tocou em
## alguma coisa que não era só navegar). As telas guardadas comparam este número para saber se
## precisam se remontar ao voltar (BaseScreen.on_show).
var rev := 0
## A semana está sendo fechada em outra thread: ninguém lê nem grava o mundo até acabar.
var turning := false
var _dirty := false
var _last_touch := 0
var _last_write := -100000
## Semanas viradas que ainda não foram para o arquivo (no máximo uma fica esperando).
var _weeks_pending := 0
## Escrita em segundo plano (id da tarefa no WorkerThreadPool, -1 sem nenhuma).
var _task := -1
var _task_ms := 0.0
var _task_kb := 0

## Medições para o painel de Opções (PerfPanel), em milissegundos.
var last_week_ms := 0.0
var last_save_ms := 0.0
var last_save_bg_ms := 0.0
var last_load_ms := 0.0
var last_screen_ms := 0.0
var last_screen := ""
var save_kb := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func _input(event: InputEvent) -> void:
	if _dirty and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventKey):
		_last_touch = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_task()
	if not _dirty:
		if _task < 0:
			set_process(false)
		return
	var now := Time.get_ticks_msec()
	if not turning and _task < 0 and now - _last_touch >= SAVE_IDLE_MS and now - _last_write >= SAVE_GAP_MS:
		_write_async()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		flush()
	const ROSTER := "res://scripts/systems/exhibition_roster.gd"
	if what == NOTIFICATION_EXIT_TREE and ResourceLoader.has_cached(ROSTER):
		load(ROSTER).call(&"settle")
	if what == NOTIFICATION_PREDELETE:
		_wait_task()
		I18n.shutdown()


static func app_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))


func has_career() -> bool:
	return world != null


func user_team() -> Team:
	return world.user_team() if world != null else null


func start_career(w: GameWorld) -> void:
	WorldEditorBase.release()
	Exhibition.release()
	world = w
	RealWorld.sync(w)
	rev += 1
	_write()
	world_changed.emit()


func close_career() -> void:
	if world != null:
		_wait_task()
		_write()
	world = null
	RealWorld.sync(null)


# --- Espaços de carreira ----------------------------------------------------------------------

## Arquivo do save de um espaço (o 1 é o de sempre).
static func slot_path(n: int) -> String:
	return SAVE_PATH if n <= 1 else "user://carreira_%d.sav" % n


static func slot_backup(n: int) -> String:
	return BACKUP_PATH if n <= 1 else "user://carreira_%d_anterior.sav" % n


## O espaço tem carreira? (o 1 também com o JSON de antes da 1.33)
static func slot_used(n: int) -> bool:
	return FileAccess.file_exists(slot_path(n)) or (n <= 1 and FileAccess.file_exists(LEGACY_PATH))


## Resumo do save de um espaço ({} se vazio).
static func slot_summary(n: int) -> Dictionary:
	if not slot_used(n):
		return {}
	var p := slot_path(n)
	return save_summary(p if FileAccess.file_exists(p) else LEGACY_PATH)


## O primeiro espaço vazio, ou -1.
static func free_slot() -> int:
	for n in range(1, SLOTS + 1):
		if not slot_used(n):
			return n
	return -1


static func any_save() -> bool:
	for n in range(1, SLOTS + 1):
		if slot_used(n):
			return true
	return false


## Troca o espaço em uso (fora de uma carreira aberta). `remember` guarda como o último jogado.
func use_slot(n: int, remember: bool = true) -> void:
	_wait_task()
	slot = clampi(n, 1, SLOTS)
	if remember and AppSettings.last_slot != slot:
		AppSettings.last_slot = slot
		AppSettings.save_settings()


static func has_save() -> bool:
	return slot_used(slot)


## O arquivo do save que vale no espaço atual: o novo, ou (no espaço 1) o JSON de antes da 1.33.
static func save_path() -> String:
	var p := slot_path(slot)
	if slot > 1:
		return p
	return p if FileAccess.file_exists(p) or not FileAccess.file_exists(LEGACY_PATH) else LEGACY_PATH


static func has_backup() -> bool:
	return FileAccess.file_exists(slot_backup(slot)) or (slot <= 1 and FileAccess.file_exists(LEGACY_BACKUP))


static func backup_path() -> String:
	var p := slot_backup(slot)
	if slot > 1:
		return p
	return p if FileAccess.file_exists(p) or not FileAccess.file_exists(LEGACY_BACKUP) else LEGACY_BACKUP


## Põe a cópia de antes da atualização no lugar do save (Opções, no menu). A cópia continua
## guardada.
func restore_backup() -> bool:
	if world != null or not has_backup():
		return false
	_dirty = false
	var src := backup_path()
	var dst := LEGACY_PATH if src == LEGACY_BACKUP else slot_path(slot)
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(src), ProjectSettings.globalize_path(dst)) != OK:
		return false
	# O outro formato sairia na frente (ou ficaria para trás) na hora de abrir: fica só a cópia.
	if slot <= 1:
		_remove(LEGACY_PATH if dst == SAVE_PATH else SAVE_PATH)
	return true


## Resumo do save para o menu: {team, week, balance, date, app}. Os dois formatos começam
## com a mesma linha.
static func save_summary(path: String = "") -> Dictionary:
	var f := FileAccess.open(path if path != "" else save_path(), FileAccess.READ)
	if f == null:
		return {}
	var meta: Variant = JSON.parse_string(f.get_line())
	return meta if meta is Dictionary else {}


## Marca que há o que salvar. Não escreve na hora (ver o topo do arquivo).
func save_now() -> void:
	if world == null:
		return
	rev += 1
	_dirty = true
	_last_touch = Time.get_ticks_msec()
	set_process(true)


## Escreve agora o que estiver pendente, inteiro, na linha principal (pausa e saída do app,
## antes de uma luta).
func flush() -> void:
	_wait_task()
	if _dirty and not turning:
		_write()


func _meta() -> Dictionary:
	var t := world.user_team()
	var meta := {"team": t.name if t != null else "", "week": world.week, "balance": t.balance if t != null else 0.0,
		"date": GameWorld.week_text(world.week), "app": app_version(), "role": world.role}
	if MirrorWorld.is_mirror(world):
		meta["mirror"] = 1
	return meta


## Gravação inteira na hora.
func _write() -> bool:
	_dirty = false
	_weeks_pending = 0
	if world == null:
		return false
	var t0 := Time.get_ticks_usec()
	var bytes := encode(_meta(), world.to_dict())
	var stored := _store(bytes, slot_path(slot))
	if stored:
		save_kb = int(bytes.size() / 1024)
	last_save_ms = (Time.get_ticks_usec() - t0) / 1000.0
	last_save_bg_ms = 0.0
	_last_write = Time.get_ticks_msec()
	if not stored:
		_dirty = true
		set_process(true)
		save_failed.emit()
	return stored


## Gravação em segundo plano: a linha principal só monta o dicionário e uma cópia funda (o
## mundo continua mudando enquanto a outra thread escreve); texto, compressão e disco ficam
## na outra thread.
func _write_async() -> void:
	if world == null or _task >= 0:
		return
	_dirty = false
	_weeks_pending = 0
	var t0 := Time.get_ticks_usec()
	var meta := _meta()
	var path := slot_path(slot)
	var d := world.to_dict(false).duplicate(true)
	last_save_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_last_write = Time.get_ticks_msec()
	_task_ms = 0.0
	_task_kb = -1
	_task = WorkerThreadPool.add_task(func() -> void:
		var t1 := Time.get_ticks_usec()
		GameWorld.Archive.pack(d)
		var bytes := encode(meta, d)
		if _store(bytes, path):
			_task_kb = int(bytes.size() / 1024)
		_task_ms = (Time.get_ticks_usec() - t1) / 1000.0, false, "gravar a carreira")
	set_process(true)


func _finish_task() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	last_save_bg_ms = _task_ms
	if _task_kb >= 0:
		save_kb = _task_kb
	else:
		_dirty = true
		save_failed.emit()


## Toda tarefa do WorkerThreadPool precisa ser recolhida (sem isso o jogo aborta ao fechar).
func _wait_task() -> void:
	if _task >= 0:
		_finish_task()


## O arquivo do save em bytes: resumo, marca com o tamanho e o mundo comprimido.
static func encode(meta: Dictionary, d: Dictionary) -> PackedByteArray:
	var raw := JSON.stringify(d, "", false).to_utf8_buffer()
	if raw.size() > MAX_RAW_BYTES:
		return PackedByteArray()
	var marker := ARCHIVE_MAGIC if d.has(GameWorld.Archive.KEY) else MAGIC
	var out := (JSON.stringify(meta) + "\n" + marker + " " + str(raw.size()) + "\n").to_utf8_buffer()
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## Lê os bytes de um save (formato novo ou o JSON antigo): {meta, data} ou {} se não for um.
static func decode(bytes: PackedByteArray) -> Dictionary:
	var nl := bytes.find(10)
	if nl < 0:
		return {}
	var meta: Variant = JSON.parse_string(bytes.slice(0, nl).get_string_from_utf8())
	var rest := bytes.slice(nl + 1)
	var data: Variant = null
	var nl2 := rest.find(10)
	var head := rest.slice(0, nl2).get_string_from_utf8() if nl2 > 0 and nl2 < 32 else ""
	var archived := head.begins_with(ARCHIVE_MAGIC + " ")
	if archived or head.begins_with(MAGIC + " "):
		var size := int(head.get_slice(" ", 1))
		if size <= 0 or size > MAX_RAW_BYTES:
			return {}
		var raw := rest.slice(nl2 + 1).decompress(size, FileAccess.COMPRESSION_ZSTD)
		if raw.size() == size:
			data = JSON.parse_string(raw.get_string_from_utf8())
	else:
		data = JSON.parse_string(rest.get_string_from_utf8())
	if not (data is Dictionary) or not data.get("fighters") is Array:
		return {}
	if archived != data.has(GameWorld.Archive.KEY):
		return {}
	data = GameWorld.Archive.expand(data)
	if data.is_empty():
		return {}
	return {"meta": meta if meta is Dictionary else {}, "data": data}


## Lê um save do disco (qualquer formato).
static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return decode(FileAccess.get_file_as_bytes(path))


## Escreve num temporário e troca pelo save (o arquivo nunca fica pela metade). Roda também na
## thread da gravação em segundo plano: não toca no mundo.
static func _store(bytes: PackedByteArray, path: String = SAVE_PATH) -> bool:
	if bytes.is_empty():
		return false
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("não salvou: %s" % error_string(FileAccess.get_open_error()))
		return false
	var ok := f.store_buffer(bytes)
	f.flush()
	ok = ok and f.get_error() == OK and f.get_length() == bytes.size()
	f.close()
	if not ok or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		_remove(tmp)
		return false
	# O JSON antigo (só o do espaço 1) sai de cena assim que o novo existe.
	if path == SAVE_PATH and FileAccess.file_exists(LEGACY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY_PATH))
	return true


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func load_save() -> bool:
	_wait_task()
	WorldEditorBase.release()
	Exhibition.release()
	var t0 := Time.get_ticks_usec()
	var path := save_path()
	if not FileAccess.file_exists(path):
		return false
	var bytes := FileAccess.get_file_as_bytes(path)
	return _open_decoded(decode(bytes), bytes.size(), t0)


## O mesmo que `load_save`, com a leitura do arquivo, a descompressão e o JSON em outra thread:
## o aviso de "Abrindo a carreira" segue girando nessa parte (perto de metade da espera numa
## carreira longa). Use com `await`. Montar o mundo continua na linha principal.
func load_save_async() -> bool:
	_wait_task()
	WorldEditorBase.release()
	Exhibition.release()
	var t0 := Time.get_ticks_usec()
	var path := save_path()
	if not FileAccess.file_exists(path):
		return false
	var box := {"got": {}, "size": 0}
	var task := WorkerThreadPool.add_task(func() -> void:
		var bytes := FileAccess.get_file_as_bytes(path)
		box["size"] = bytes.size()
		box["got"] = decode(bytes), false, "abrir a carreira")
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return _open_decoded(box["got"], int(box["size"]), t0)


func _open_decoded(got: Dictionary, size: int, t0: int) -> bool:
	if got.is_empty():
		return false
	var meta: Dictionary = got["meta"]
	# Save de outra versão do jogo: guarda uma cópia do arquivo como estava antes de mexer nele.
	if String(meta.get("app", "")) != app_version() and not _backup_current():
		return false
	_dirty = false
	MirrorWorld.refit(got["data"])
	AthleteEdit.settle(got["data"])
	ModPacks.fit(got["data"])
	world = GameWorld.from_dict(got["data"])
	RealWorld.sync(world)
	# Saves antigos: monta o elenco do UFC e acerta o nome da organização já na abertura.
	Promotions.ensure(world)
	# A cópia do arquivo original já foi guardada acima.
	preload("res://scripts/systems/circuit_records.gd").refit(world)
	# Carreira de antes da 4.22: cada atleta recebe a foto de uma pessoa só dele.
	preload("res://scripts/generation/portrait_cast.gd").index_of(world)
	rev += 1
	last_load_ms = (Time.get_ticks_usec() - t0) / 1000.0
	save_kb = int(size / 1024)
	world_changed.emit()
	return true


## Copia o save de agora para a cópia de segurança (no formato dele).
static func _backup_current() -> bool:
	var src := save_path()
	if not FileAccess.file_exists(src):
		return true
	var dst := LEGACY_BACKUP if src == LEGACY_PATH else slot_backup(slot)
	var tmp := ProjectSettings.globalize_path(dst + ".tmp")
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(src), tmp) != OK or DirAccess.rename_absolute(tmp, ProjectSettings.globalize_path(dst)) != OK:
		_remove(tmp)
		return false
	if slot <= 1:
		_remove(LEGACY_BACKUP if dst == BACKUP_PATH else BACKUP_PATH)
	return true


func delete_save() -> void:
	_wait_task()
	_dirty = false
	_remove(slot_path(slot))
	if slot <= 1:
		_remove(LEGACY_PATH)


# --- Exportar e importar (Opções) ------------------------------------------------------------

## Grava a carreira salva num arquivo escolhido pelo jogador (no Android, um endereço
## content:// do seletor de arquivos). Com carreira aberta, grava antes o que estiver pendente.
func export_to(path: String) -> bool:
	if world != null:
		_wait_task()
		if not _write():
			return false
	# Arquivo de intercâmbio NDL1 com o histórico completo junto de cada
	# ficha. Versões anteriores podem ler sem conhecer o bloco interno.
	var got := read_file(save_path())
	if got.is_empty():
		return false
	var bytes := encode(got["meta"], got["data"])
	if bytes.is_empty():
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_buffer(bytes)
	f.close()
	return ok


## Troca a carreira salva pela de um arquivo exportado. A de antes vira a cópia de segurança
## (dá para voltar em Opções). Só no menu, sem carreira aberta. Devolve "" ou o motivo.
func import_from(path: String) -> String:
	if world != null:
		return "Feche a carreira antes de importar outra."
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "Não foi possível abrir o arquivo."
	if f.get_length() > MAX_RAW_BYTES:
		f.close()
		return "Este arquivo não é uma carreira do CagePulse MMA."
	var bytes := f.get_buffer(f.get_length())
	f.close()
	var got := decode(bytes)
	if got.is_empty():
		return "Este arquivo não é uma carreira do CagePulse MMA."
	if not _backup_current():
		return "Não foi possível gravar a carreira importada."
	if not _store(encode(got["meta"], got["data"]), slot_path(slot)):
		return "Não foi possível gravar a carreira importada."
	return ""


## Fecha a semana (as lutas do jogador já jogadas) e salva.
func advance_week() -> void:
	if FullCareer.locked(world):
		return
	var t0 := Time.get_ticks_usec()
	Career.advance_week(world)
	last_week_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_after_week()


## A mesma virada, com a conta em outra thread: a tela continua viva (o aviso de "fechando a
## semana" anima) em vez de congelar por alguns segundos em celular fraco. Usar com `await`.
## Enquanto dura, nada mais mexe no mundo: o aviso segura o toque e o salvamento espera.
## Várias semanas seguidas (o botão Adiantar): o arquivo é gravado uma vez só, no fim.
var batch := false


func advance_week_async() -> void:
	if turning or world == null or FullCareer.locked(world):
		return
	if DisplayServer.get_name() == "headless":
		advance_week()
		return
	_wait_task()
	turning = true
	var w := world
	# 3.45: enquanto a outra thread mexe no mundo, as telas param (sem _process, timers e tweens):
	# listas que montam aos poucos, a academia animada e os palcos liam o mundo no meio da conta,
	# e ler um Dictionary que a outra thread está aumentando pode derrubar o jogo no celular.
	var ui := get_node_or_null(^"/root/UIManager")
	if ui != null:
		ui.call(&"hold_screens", true)
	var t0 := Time.get_ticks_usec()
	var id := WorkerThreadPool.add_task(func() -> void: Career.advance_week(w), true, "virar a semana")
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	last_week_ms = (Time.get_ticks_usec() - t0) / 1000.0
	turning = false
	if ui != null:
		ui.call(&"hold_screens", false)
	_after_week()


func _after_week() -> void:
	rev += 1
	# A semana virada vai para o arquivo quando o jogador parar para ler a tela. Quem vira
	# semana atrás de semana sem parar grava (em segundo plano) a cada duas.
	_weeks_pending += 1
	if _weeks_pending >= 2 and not batch:
		_write_async()
	else:
		save_now()
		# A semana nova não espera o intervalo mínimo entre gravações.
		_last_write = -100000
	world_changed.emit()
