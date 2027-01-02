extends SceneTree
## godot --headless --script res://tools/panel_lines_probe.gd
## Com vídeo, acrescente -- --out=PASTA, opcionalmente com --pc, para
## registrar o menu, a janela de comandos e a criação da carreira em tela.

var _errors := 0
var _out := ""
var _pc := false


func _initialize() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		printerr(what)


## A linha que o estilo desenha num lado. Papel rasgado (TornBox) e fita inteira (TapeBox) não têm linha; a fita da
## aba desenha só a tira de baixo.
func _edge(box: StyleBox, side: Side) -> float:
	if box is StyleBoxFlat:
		return (box as StyleBoxFlat).get_border_width(side)
	if box is TapeBox:
		return (box as TapeBox).strip if side == SIDE_BOTTOM else 0.0
	return 0.0 if box is TornBox else -1.0


func _fill(box: StyleBox) -> Color:
	return (box as StyleBoxFlat).bg_color if box is StyleBoxFlat else ((box as TapeBox).color if box is TapeBox else Color.TRANSPARENT)


func _styles(th: Theme, tag: String) -> void:
	for kind: String in ["CardHighlight", "Sheet", "InkBand"]:
		var box := th.get_stylebox("panel", kind)
		_check(box != null and is_zero_approx(_edge(box, SIDE_TOP)), tag + " / " + kind)
		_check(box != null and box.get_margin(SIDE_TOP) >= 12, tag + " / margem " + kind)
	for kind: String in ["Button", "GhostButton", "InkButton"]:
		var box := th.get_stylebox("normal", kind)
		# Contorno completo de um botão claro é permitido.
		_check(box != null and _edge(box, SIDE_TOP) >= 0.0 and is_equal_approx(_edge(box, SIDE_TOP), _edge(box, SIDE_LEFT)) and is_equal_approx(_edge(box, SIDE_BOTTOM), _edge(box, SIDE_RIGHT)), tag + " / " + kind)
	var ink := _fill(th.get_stylebox("normal", "InkButton"))
	_check(ink.a > 0.0 and ink != _fill(th.get_stylebox("normal", "GhostButton")), tag + " / opção ativa")
	_check(_edge(th.get_stylebox("focus", "Button"), SIDE_TOP) > 0.0, tag + " / foco")
	_check(_edge(th.get_stylebox("pressed", "TabButton"), SIDE_BOTTOM) > 0.0, tag + " / aba selecionada")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(key: String) -> void:
	await _frames(9)
	await RenderingServer.frame_post_draw
	var path := _out.path_join(("pc-" if _pc else "celular-") + key + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, path)


func _start() -> void:
	var kit := load("res://scripts/ui/pc/pc_kit.gd") as GDScript
	for file: String in ["dark_theme", "main_theme"]:
		var t := load("res://assets/theme/" + file + ".tres") as Theme
		_styles(t, file)
		_styles(kit.game_theme(t), "PC / " + file)
	var studio := load("res://scripts/ui/studio/studio_ui.gd") as GDScript
	var parent := VBoxContainer.new()
	var head: VBoxContainer = studio.header(parent, studio.scope(), "Circuito", "Organizações")
	for child in head.get_children():
		_check(not child is ColorRect, "Traço no cabeçalho da competição")
	parent.free()
	var date := UIKit.date_block(1)
	var stamp := date.get_theme_stylebox("panel") as StyleBoxFlat
	_check(stamp != null and stamp.border_width_top == 0, "Calendário")
	date.free()
	var section := UIKit.section_header("Agenda")
	_check(section.get_signal_connection_list("draw").is_empty(), "Cabeçalho com decoração")
	section.free()
	var options := UIKit.option_grid([["a", "Promessa"], ["b", "Pronto"]], "a", func(_key): pass, 2, false)
	var labels := options.find_children("*", "Label", true, false)
	_check(labels.size() == 2 and labels[0].has_theme_color_override("font_color") and not labels[1].has_theme_color_override("font_color"), "Seleção compacta do Scout")
	options.free()
	var commands: Control = kit._commands("Atalhos", [["F11", "Tela cheia"]])
	for node in commands.get_children():
		_check(not node is ColorRect, "Traço acima dos atalhos")
	commands.free()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		if arg == "--pc":
			_pc = true
	if _out != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_out)
		OS.low_processor_usage_mode = false
		AppSettings.load_settings()
		AppSettings.intro = false
		AppSettings.reduce_motion = true
		var main: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		var ui := root.get_node("UIManager")
		await _frames(8)
		await ui.screens_ready()
		await _shot("menu")
		if _pc:
			kit.controls()
		else:
			ui.current().call("_slots_sheet")
		await _shot("painel")
		ui.close_modal()
		await _frames(3)
		ui.push("new_career", {"slot": 1})
		await _shot("carreira")
		ui.back()
		await _frames(3)
		ui.push("settings")
		await _shot("opcoes")
		main.queue_free()
		await _frames(4)
		ui.stack.clear()
		ui.stacks.clear()
		ui.main = null
	print("Cartões e cabeçalhos • ", _errors, " falha(s)")
	quit(1 if _errors else 0)
