class_name WorldEditorBase
extends RefCounted
## O mundo do Editor do Mundo Real (3.48): uma carreira nova do Mundo real montada só para o
## editor, com cada atleta como ele entra no jogo (retrato, atributos, estilo, cartel e lutas) e
## com as edições salvas (`WorldEditorIndex.apply_edits`). Não é carreira: não vai para o save.
##
## Montar leva alguns segundos (no celular, mais): fica numa thread com as telas paradas, como a
## virada da semana, e o resultado fica na memória até uma carreira começar ou abrir.

const SEED := 2026

static var _w: GameWorld = null
static var _building := false
## Muda quando o mundo do editor é refeito (as telas guardam para saber se precisam remontar).
static var revision := 0


static func ready() -> bool:
	return _w != null and MirrorWorld.is_mirror(_w) != AppSettings.world_real


static func building() -> bool:
	return _building


static func world() -> GameWorld:
	return _w if ready() else null


## Solta o mundo do editor (memória): ao começar ou abrir uma carreira.
static func release() -> void:
	if not _building:
		_w = null


static func _make(real: bool) -> GameWorld:
	var keep := RealWorld.pending
	var mirror := MirrorWorld.pending
	MirrorWorld.pending = not real
	RealWorld.pending = true
	var w := WorldGenerator.generate(SEED, true, true)
	RealWorld.pending = keep
	MirrorWorld.pending = mirror
	return w


## Monta já, na thread que chamou (testes e ferramentas).
static func build_now() -> GameWorld:
	_w = _make(AppSettings.world_real)
	revision += 1
	_restore_flags()
	return _w


## Monta numa thread e espera sem travar a tela. Devolve o mundo (ou null se outro pedido já
## estava montando e terminou sem mundo).
static func build(tree: SceneTree) -> GameWorld:
	if ready():
		return _w
	if DisplayServer.get_name() == "headless":
		return build_now()
	if _building:
		while _building:
			await tree.process_frame
		return _w
	_building = true
	var ui := tree.root.get_node_or_null(^"/root/UIManager")
	if ui != null:
		ui.call(&"hold_screens", true)
	var real := AppSettings.world_real
	var out := [null]
	var id := WorkerThreadPool.add_task(func() -> void: out[0] = _make(real), true, "montar elencos")
	while not WorkerThreadPool.is_task_completed(id):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	_w = out[0]
	revision += 1
	_building = false
	_restore_flags()
	if ui != null:
		ui.call(&"hold_screens", false)
	return _w


## A carreira aberta continua com os nomes dela (o mundo do editor liga os nomes reais).
static func _restore_flags() -> void:
	var loop := Engine.get_main_loop()
	var gm: Node = (loop as SceneTree).root.get_node_or_null(^"/root/GameManager") if loop is SceneTree else null
	if gm != null and gm.get("world") != null:
		RealWorld.sync(gm.get("world"))


## Desfaz as edições de um atleta no mundo do editor: o mundo é refeito na próxima visita.
static func invalidate() -> void:
	if not _building:
		_w = null
		revision += 1
