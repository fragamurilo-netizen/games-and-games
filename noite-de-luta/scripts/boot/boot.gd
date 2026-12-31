extends Node
## Entrada do jogo sem imagem parada (4.25).
##
## Os autoloads puxam quase todo o código do jogo. Carregados do jeito comum, a engine compila
## tudo antes do primeiro quadro: eram cerca de dez segundos com a imagem de abertura parada, e
## parecia que o jogo tinha travado. Com o `override.cfg` da pasta do jogo, os cinco autoloads
## nascem com um script vazio (`autoload_stub.gd`), a cena de entrada é `scenes/boot.tscn` (vazia)
## e este nó, o último autoload, faz o resto:
##
## 1. Aponta os autoloads para os scripts de verdade nas configurações em memória, para o
##    compilador enxergar `GameManager.world` e companhia com os tipos certos.
## 2. Jogo normal: mostra a abertura com uma barra andando, compila os scripts numa thread,
##    troca o script de cada autoload, carrega `scenes/main.tscn` e sai de cena.
## 3. Ferramentas (`--script`), cena avulsa, sem tela ou gravação de filme: troca os scripts na
##    hora, antes de os nós entrarem na árvore. Fica igual ao que sempre foi.
##
## Sem o `override.cfg` (o editor não lê esse arquivo) nada disto roda e o jogo abre do jeito
## antigo. Este script não pode citar nenhuma classe do jogo: é ele que precisa abrir rápido.

const REAL := {
	"GameManager": "res://scripts/autoload/game_manager.gd",
	"AudioManager": "res://scripts/autoload/audio_manager.gd",
	"UIManager": "res://scripts/autoload/ui_manager.gd",
	"Portraits": "res://scripts/autoload/portraits.gd",
	"Store": "res://scripts/autoload/store.gd",
}
const STUB := "res://scripts/boot/autoload_stub.gd"
const MAIN := "res://scenes/main.tscn"
const PLACEHOLDER := "res://scenes/boot.tscn"
const SPLASH := "res://assets/brand/abertura.png"
const FONT := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"
const MEMO := "user://entrada.cfg"
const SETTINGS := "user://settings.cfg"
const WINDOW := "user://janela.cfg"
## A cor de `boot_splash/bg_color` (project.godot).
const BG := Color(0.054902, 0.054902, 0.062745)
const RED := Color("#D20A0A")
const WORDS := {"pt": "CARREGANDO", "en": "LOADING", "es": "CARGANDO", "de": "LADEN", "fr": "CHARGEMENT"}

## Os scripts de verdade já estão nos autoloads.
var live := false
## Marcos da entrada em ms desde que o processo abriu (lidos por BootClock).
var marks: Array = []

var _queue: Array[String] = []
var _loading := ""
var _held: Array = []
var _started := 0
var _expect := 9000.0
var _layer: CanvasLayer
var _view: Control
var _leaving := false


func _init() -> void:
	for k: String in REAL:
		ProjectSettings.set_setting("autoload/" + k, "*" + String(REAL[k]))
	if _direct():
		var nodes := _autoloads()
		for k: String in REAL:
			var n: Node = nodes[k]
			if n != null and _is_stub(n):
				n.set_script(load(REAL[k]))
		live = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if _reopen_plain():
		return
	if live:
		_leave_placeholder()
		return
	_started = Time.get_ticks_msec()
	var memo := ConfigFile.new()
	if memo.load(MEMO) == OK:
		_expect = clampf(float(memo.get_value("entrada", "ms", _expect)), 1500.0, 60000.0)
	_build_view()
	_first_frame()
	for k: String in REAL:
		_queue.append(String(REAL[k]))
	_queue.append(MAIN)
	_next()
	set_process(true)


## Opções → Computador → Imagem da luta: quem escolheu "Compatível" tem o jogo reaberto no
## renderizador do celular. A engine escolhe o renderizador antes de qualquer script, por isso a
## troca é uma segunda abertura; com `--rendering-method` na linha de comando nada acontece.
func _reopen_plain() -> bool:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" or "--rendering-method" in OS.get_cmdline_args():
		return false
	var cfg := ConfigFile.new()
	if cfg.load(WINDOW) != OK or not bool(cfg.get_value("tela", "imagem_compativel", false)):
		return false
	var args := PackedStringArray(["--rendering-method", "gl_compatibility"])
	args.append_array(OS.get_cmdline_args())
	OS.set_restart_on_exit(true, args)
	get_tree().quit()
	return true


## Troca na hora: ferramenta, cena avulsa aberta pelo editor, sem tela ou gravação de filme.
func _direct() -> bool:
	for a: String in OS.get_cmdline_args():
		if a == "--script" or a == "-s" or a == "--write-movie" or a.ends_with(".tscn") or a.ends_with(".scn"):
			return true
	return DisplayServer.get_name() == "headless"


func _autoloads() -> Dictionary:
	return {"GameManager": GameManager, "AudioManager": AudioManager, "UIManager": UIManager, "Portraits": Portraits, "Store": Store}


func _is_stub(n: Node) -> bool:
	var s: Script = n.get_script()
	return s != null and s.resource_path == STUB


## Sem tela e sem ferramenta, a cena de entrada é a vazia: passa para a de verdade.
func _leave_placeholder() -> void:
	await get_tree().process_frame
	var cur := get_tree().current_scene
	if cur != null and cur.scene_file_path == PLACEHOLDER:
		get_tree().change_scene_to_file(MAIN)


func _next() -> void:
	_loading = _queue.pop_front() if not _queue.is_empty() else ""
	if _loading != "":
		ResourceLoader.load_threaded_request(_loading)


func _process(_delta: float) -> void:
	if is_instance_valid(_view):
		_view.queue_redraw()
	if _loading == "" or _leaving:
		return
	var st := ResourceLoader.load_threaded_get_status(_loading)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var res: Resource = ResourceLoader.load_threaded_get(_loading) if st == ResourceLoader.THREAD_LOAD_LOADED else load(_loading)
	_held.append(res)
	var was := _loading
	if was == MAIN:
		_loading = ""
		_enter(res as PackedScene)
		return
	_next()
	if _loading == MAIN:
		_mark("scripts compilados")
		_swap()
		_mark("autoloads prontos")


## Cada autoload ganha o script de verdade e passa de novo pelo `_ready`, na ordem de sempre.
func _swap() -> void:
	var root := get_tree().root
	for k: String in REAL:
		var n := root.get_node_or_null(k)
		if n == null or not _is_stub(n):
			continue
		var idx := n.get_index()
		root.remove_child(n)
		n.set_script(load(REAL[k]))
		n.request_ready()
		root.add_child(n)
		root.move_child(n, idx)
	live = true


func _enter(scene: PackedScene) -> void:
	_leaving = true
	get_tree().change_scene_to_packed(scene)
	# O menu monta no quadro seguinte; a abertura só sai depois de ele ter sido desenhado.
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_mark("menu desenhado")
	var memo := ConfigFile.new()
	memo.set_value("entrada", "ms", Time.get_ticks_msec() - _started)
	memo.save(MEMO)
	if is_instance_valid(_layer):
		var tw := create_tween()
		tw.tween_property(_view, "modulate:a", 0.0, 0.14)
		tw.tween_callback(_layer.queue_free)
	_held.clear()
	set_process(false)


func _first_frame() -> void:
	await RenderingServer.frame_post_draw
	_mark("abertura na tela")


func _mark(what: String) -> void:
	marks.append([what, Time.get_ticks_msec()])


func _build_view() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_view = Control.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_view)
	var splash: Texture2D = load(SPLASH)
	var font: Font = load(FONT)
	var word := _word()
	_view.draw.connect(func() -> void:
		var sz := _view.size
		_view.draw_rect(Rect2(Vector2.ZERO, sz), BG)
		# Igual à imagem de abertura da engine: o quadrado inteiro no lado menor da tela, no meio.
		var side := minf(sz.x, sz.y)
		if splash != null:
			_view.draw_texture_rect(splash, Rect2((sz - Vector2(side, side)) * 0.5, Vector2(side, side)), false)
		var t := float(Time.get_ticks_msec() - _started)
		# A barra anda pelo tempo da última entrada neste aparelho e nunca para de se mexer: perto
		# do fim ela desacelera em vez de encostar.
		var k := t / _expect
		var p := k * 0.9 if k < 1.0 else 0.9 + 0.09 * (1.0 - exp(-(k - 1.0) * 1.5))
		if _leaving:
			p = 1.0
		var w := roundf(side * 0.46)
		var h := maxf(4.0, roundf(side * 0.009))
		var at := Vector2(roundf((sz.x - w) * 0.5), roundf(sz.y * 0.5 + side * 0.33))
		_view.draw_rect(Rect2(at, Vector2(w, h)), Color(1, 1, 1, 0.14))
		_view.draw_rect(Rect2(at, Vector2(w * p, h)), RED)
		# Um brilho curto corre pela parte cheia: mesmo com a barra quase parada, a tela está viva.
		var run := fmod(t / 900.0, 1.0)
		var gx := at.x + (w * p + 40.0) * run - 40.0
		var g0 := clampf(gx, at.x, at.x + w * p)
		var g1 := clampf(gx + 40.0, at.x, at.x + w * p)
		if g1 > g0:
			_view.draw_rect(Rect2(Vector2(g0, at.y), Vector2(g1 - g0, h)), Color(1, 1, 1, 0.45))
		if font != null and word != "":
			var fs := int(clampf(side * 0.046, 18.0, 34.0))
			var dots := ".".repeat(int(t / 400.0) % 4)
			var tw := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var base := Vector2(roundf((sz.x - tw) * 0.5), at.y + h + fs * 1.5)
			_view.draw_string(font, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.62))
			_view.draw_string(font, base + Vector2(tw + 2.0, 0.0), dots, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.62)))


func _word() -> String:
	var code := ""
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		code = String(cfg.get_value("jogo", "lang", ""))
	if code == "":
		code = OS.get_locale_language() if OS.has_feature("template") else "pt"
	return String(WORDS.get(code, WORDS["en"]))
