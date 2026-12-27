extends RefCounted


const Ink = preload("res://assets/shaders/reality_gravura.gdshader")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
var _task := -1
var _drawing: Array = []
var _print: MeshInstance3D


func start(p: Dictionary) -> void:
	if int(p.get("idade", 0)) < 22 or not Body.available(): return
	p.merge({"blusa": "nenhuma", "calca": "nenhuma", "calcado": "descalco", "intima": [], "acessorios": [],
		"cabeca": "", "cinto": false, "_sculpt": true}, true)
	_task = WorkerThreadPool.add_task(_draw.bind(p), false, "gravura do box")


func _draw(p: Dictionary) -> void:
	for sf: Dictionary in Body.build_arrays(p).surfaces:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
			arr[k] = sf.arrays[k]
		_drawing.append(arr)


func _join() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func show_on(model: MeshInstance3D, height: float, phase: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_join()
		var mesh := ArrayMesh.new()
		var material := ShaderMaterial.new()
		material.shader = Ink
		for arr: Array in _drawing:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		_drawing.clear()
		_print = MeshInstance3D.new()
		_print.mesh = mesh
		_print.skin = model.skin
		_print.layers = model.layers
		_print.skeleton = model.skeleton
		_print.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.get_parent().add_child(_print)
		_print.set_instance_shader_parameter("altura", height)
	if _print:
		model.visible = false
		_print.set_instance_shader_parameter("lavagem", phase)


func close(model: MeshInstance3D) -> void:
	_join()
	if is_instance_valid(_print):
		_print.visible = false
		_print.queue_free()
		model.visible = true
