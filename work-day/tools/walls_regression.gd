extends Node
## Verifica o controle de paredes e o retorno da câmera, sem render visual.

var game: Node
var rig: CameraRig
var failures := 0
var passes := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
		push_error("WALLS_FAIL: " + what)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	rig._input(e)


func _run() -> void:
	var c := "agencia"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			c = a.substr(10)
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(c)
	rig = game.rig
	rig.set_process(false)
	_check(CameraRig.cutaway_enabled and not rig.management_full_walls, "recorte padrão")
	rig._wall_button.button_pressed = true
	_check(rig.management_full_walls and not CameraRig.cutaway_enabled, "botão sobe paredes")
	_check(rig._port.visible and rig._wall_button.visible, "controle permanece acessível")
	rig.set_mode(CameraRig.Mode.TERCEIRA)
	_check(not CameraRig.cutaway_enabled and not rig._wall_button.visible, "terceira mantém paredes completas")
	_key(KEY_B)
	_check(rig.management_full_walls, "B não altera ajuste fora da gerencial")
	rig.set_mode(CameraRig.Mode.PRIMEIRA)
	_check(not CameraRig.cutaway_enabled, "primeira mantém paredes completas")
	_key(KEY_ESCAPE)
	_check(rig.is_management() and not CameraRig.cutaway_enabled and rig._wall_button.button_pressed, "preferência volta com a gerencial")
	_key(KEY_B)
	_check(CameraRig.cutaway_enabled and not rig._wall_button.button_pressed, "B devolve o recorte")
	rig.set_world_input_blocked(true)
	_key(KEY_B)
	_check(CameraRig.cutaway_enabled, "modal não altera preferência")
	rig.set_world_input_blocked(false)
	game.queue_free()
	await get_tree().process_frame
	_check(CameraRig.cutaway_enabled, "recorte estável ao encerrar")
	print("WALLS_REPORT ", JSON.stringify({"company": c, "passed": passes, "failed": failures, "display": DisplayServer.get_name()}))
	get_tree().quit(1 if failures else 0)
