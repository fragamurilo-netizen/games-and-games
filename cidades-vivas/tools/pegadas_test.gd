extends Node
## godot --headless --path . -- --tool=pegadas_test
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		printerr("FALHA: ", description)
		failures += 1


func _run() -> void:
	var tracks := preload("res://scripts/world/sand_tracks.gd").new()
	tracks.set_physics_process(false)
	add_child(tracks)
	var normal := Vector3(0.12, 1.0, -0.17).normalized()
	var center := Vector3(108, 4, 112)
	for j in tracks.LIMIT * 3 + 1:
		var pos := center + Vector3.BACK * (j % 12) * 0.68
		tracks._stamp(pos, normal, Vector3.BACK, 1.0 if j % 2 else -1.0, 1.0, false)
	_check(tracks._next == 1 and tracks.multimesh.visible_instance_count == tracks.LIMIT, "Limite de instâncias")
	var xf := tracks.multimesh.get_instance_transform(0)
	# O servidor de desenho headless não devolve a matriz das instâncias.
	if DisplayServer.get_name() != "headless":
		_check(xf.basis.y.is_equal_approx(normal) and xf.basis.is_conformal(), "Passo na inclinação")
	tracks._erode(8, center, 0)
	_check(tracks.visible, "A areia secou depressa demais")
	tracks._erode(8, center, 1)
	_check(not tracks.visible and tracks._marks.is_empty(), "Chuva não apagou os passos")
	tracks._stamp(center, normal, Vector3.RIGHT, 1.0, 1.0, true)
	tracks._erode(0.1, Vector3.ZERO, 0)
	_check(not tracks.visible, "Marcas distantes ainda visíveis")
	print("Pegadas · %d falhas" % failures)
	get_tree().quit(1 if failures else 0)
