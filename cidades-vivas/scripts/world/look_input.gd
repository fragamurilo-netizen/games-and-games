class_name LookInput
extends Node
## Mouse da 1ª e da 3ª pessoa: prende o cursor durante o jogo e solta em qualquer tela que pare a
## partida (pausa, mapa, celular, conversa, guarda-roupa), na roda de armas e ao trocar de janela.

var rig: CameraRig
var _focused := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	Pad.capture_cursor(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func wanted() -> bool:
	if not _focused or not rig.is_perspective() or not rig.can_process() or get_tree().paused:
		return false
	var hud := _hud()
	return hud == null or not (hud.wheel and hud.wheel.visible)


func _hud() -> Hud:
	if rig._pl == null or rig._pl.game == null:
		return null
	return rig._pl.game.get("hud") as Hud


func _process(_delta: float) -> void:
	Pad.capture_cursor(wanted())


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Pad.captured and wanted():
		rig.look((ev as InputEventMouseMotion).relative)
