extends Node
## godot --headless --path . -- --tool=wake_test
## A lancha deixa a mesma esteira nos dois lados da janela da baía.

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error("esteira: " + what)
		_fails += 1


func _run() -> void:
	var host := Node3D.new()
	add_child(host)
	var terrain := Terrain.new()
	terrain.setup({"limites": [-65, 0, 65, 240]}, [])
	var ocean := Ocean.build(terrain, host, {"relevo": {"mar_area": [-64, 0, 64, 240]}})
	var sea := ShaderMaterial.new()
	sea.shader = load("res://assets/shaders/water_world.gdshader")
	ocean.connect_world_sea(sea)
	ocean.set_process(false)
	var boat := Node3D.new()
	host.add_child(boat)
	boat.global_position = Vector3(0, 0, 192)
	ocean.boat_step(boat, Vector3.ZERO, 0.1)
	_check(ocean._wake_count == 0, "motor parado deixando espuma")
	ocean.boat_step(boat, Vector3.BACK * 16.0, 0.1)
	ocean.boat_step(boat, Vector3.BACK * 16.0, 0.32)
	_check(ocean._wake_count == 3, "esteira descontínua com quadro longo")
	for i in range(1, ocean._wake_count):
		var gap: float = ocean.wakes[i].y - ocean.wakes[i - 1].y
		_check(absf(gap - 2.0) < 0.02, "espaçamento incorreto")
	ocean.boat_step(boat, Vector3.FORWARD * 8.0, 0.1)
	_check(ocean._wake_count == 4 and ocean.wakes[3].y > boat.global_position.z, "risco por baixo do casco na ré")
	ocean.boat_step(boat, Vector3.RIGHT * 12.0, 0.3)
	if DisplayServer.get_name() != "headless":
		# Força a compilação dos dois shaders sobre a emenda do mar.
		ocean.step(0.01)
		var surface := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(320, 80)
		surface.mesh = plane
		surface.material_override = sea
		host.add_child(surface)
		surface.position = Vector3(0, ocean.sea_level, 195)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 84
		host.add_child(camera)
		camera.position = Vector3(60, 50, 219)
		camera.look_at(Vector3(60, 0, 195))
		for frame in 3:
			await RenderingServer.frame_post_draw
	ocean.step(8.0)
	_check(ocean._wake_axis[0] == Vector2.DOWN and ocean._wake_axis[3] == Vector2.UP, "curva girou o rastro anterior")
	_check(ocean._wake_axis[ocean._wake_count - 1] == Vector2.RIGHT, "curva não deixou rastro")
	for key in ["wakes", "wake_count", "wake_bounds", "wake_axis"]:
		_check(sea.get_shader_parameter(key) == ocean.mat_near.get_shader_parameter(key), "materiais diferentes em " + key)
	ocean.add_wake(Vector3(12, 0, 190), 0.3)
	ocean.step(1.1)
	_check(ocean._wake_count == 1 and ocean._wake_axis[0] == Vector2.ZERO, "impacto herdou a direção da lancha")
	var bounds: Vector4 = sea.get_shader_parameter("wake_bounds")
	_check(bounds.x < 12 and bounds.z > 12 and bounds.y < 190 and bounds.w > 190, "impacto fora da região ativa")
	ocean.step(9.0)
	_check(sea.get_shader_parameter("wake_count") == 0, "rastro fantasma no mar regional")
	var pool := WaterBody.pool(host, Rect2(-10, 5, 8, 6), 1.0)
	var river := WaterBody.river(host, [[2, 5, 1, 3], [2, 15, 1, 3]])
	_check(pool.mat.get_shader_parameter("pool") and not river.mat.get_shader_parameter("pool"), "sedimento em piscina")
	host.queue_free()
	await get_tree().process_frame
	print("esteira: ", "tudo certo" if _fails == 0 else "%d falhas" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
