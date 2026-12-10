class_name PerfPanel
extends CanvasLayer
## Painel de medição (Opções › Tela): uma faixa pequena no alto da tela com quadros por
## segundo, memória e quanto demoraram a última virada de semana, a última gravação do save,
## a abertura da carreira e a montagem da última tela. Serve para medir o jogo num celular de
## verdade. Um toque copia os números (com o modelo do aparelho) para colar numa conversa.
##
## Texto técnico, sempre em português e sem tradução: é ferramenta de quem testa, não do jogo.

const LAYER := 120
static var _inst: PerfPanel = null

var _label: Label
var _acc := 0.0


## Liga ou desliga o painel conforme a opção salva. Chamado na abertura e pela tela de Opções.
static func sync(host: Node) -> void:
	if AppSettings.perf_panel and not is_instance_valid(_inst):
		_inst = PerfPanel.new()
		host.get_tree().root.add_child.call_deferred(_inst)
	elif not AppSettings.perf_panel and is_instance_valid(_inst):
		_inst.queue_free()
		_inst = null


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.72)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override(&"panel", sb)
	panel.position = Vector2(6, 6)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_on_input)
	_label = Label.new()
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.add_theme_font_size_override(&"font_size", 15)
	_label.add_theme_color_override(&"font_color", Color(1.0, 0.81, 0.05))
	panel.add_child(_label)
	add_child(panel)
	_refresh()


func _process(delta: float) -> void:
	_acc += delta
	if _acc >= 0.5:
		_acc = 0.0
		_refresh()


func _refresh() -> void:
	_label.text = text()


## As duas linhas do painel.
static func text() -> String:
	var gm := GameManager
	var mem := OS.get_static_memory_usage() / 1048576.0
	var l1 := "%d qps · %d MB · tela %s %d ms" % [Engine.get_frames_per_second(), int(mem), gm.last_screen, int(gm.last_screen_ms)]
	var save := "%d ms" % int(gm.last_save_ms)
	if gm.last_save_bg_ms > 0.0:
		save = "%d+%d ms" % [int(gm.last_save_ms), int(gm.last_save_bg_ms)]
	var l2 := "semana %d ms · save %s · %d KB · abrir %d ms" % [int(gm.last_week_ms), save, gm.save_kb, int(gm.last_load_ms)]
	return l1 + "\n" + l2


## O que vai para a área de transferência: o aparelho, a versão e os números.
static func report() -> String:
	var w := GameManager.world
	var lines := [
		"Noite de Luta %s · %s · %s" % [GameManager.app_version(), OS.get_name(), OS.get_model_name()],
		"CPU %s (%d núcleos) · GPU %s" % [OS.get_processor_name(), OS.get_processor_count(), RenderingServer.get_video_adapter_name()],
		"Tela %s · semana do jogo %s" % [str(DisplayServer.window_get_size()), GameWorld.week_short(w.week) if w != null else "-"],
		text(),
	]
	return "\n".join(lines)


func _on_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap:
		return
	DisplayServer.clipboard_set(report())
	UIManager.toast("Números copiados.")
	get_viewport().set_input_as_handled()
