extends Node
## Estúdio das fotos do catálogo de carros (celular e concessionária): frente, traseira e interior de
## cada modelo à venda, em assets/catalogo/<id>_frente.webp, _tras.webp e _interior.webp.
## Refaça quando mudar a lataria ou o interior de um modelo:
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 640x400 -- --tool=foto_catalogo
##   --modelos=sedan,cupe (sem isso, todos)  --parte=0/3 (um terço da lista, para rodar em paralelo)

const DIR := "res://assets/catalogo/"
const QUALITY := 0.82
const BACK := Color("#b4bfc5")

var _models := PackedStringArray()
var _part := Vector2i(0, 1)


var _env := Environment.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modelos="):
			_models = a.substr(10).split(",")
		if a.begins_with("--parte="):
			var p := a.substr(8).split("/")
			_part = Vector2i(int(p[0]), int(p[1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_run.call_deferred()


func _studio() -> void:
	var env := _env
	var sky := Sky.new()
	var sh := Shader.new()
	# teto de luz difusa: dois painéis compridos e o horizonte claro, para a lataria ter o que refletir
	sh.code = """shader_type sky;
void sky() {
	float up = EYEDIR.y;
	vec2 p = EYEDIR.xz / max(up, 0.05);
	float panel = smoothstep(0.62, 0.52, abs(abs(p.x) - 1.05)) * smoothstep(2.6, 2.2, abs(p.y)) * step(0.05, up);
	float wall = smoothstep(-0.1, 0.35, up) * 0.10 + 0.07;
	COLOR = vec3(0.78, 0.86, 0.95) * wall + vec3(1.0, 0.98, 0.95) * panel * 3.2;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = BACK
	env.fog_sky_affect = 1.0
	env.fog_light_energy = 1.0
	env.fog_depth_begin = 7.0
	env.fog_depth_end = 20.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 1.5
	sun.light_angular_distance = 3.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	floor_.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#59646a")
	fm.roughness = 0.42
	fm.metallic_specular = 0.6
	floor_.material_override = fm
	add_child(floor_)


func _run() -> void:
	_studio()
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	var ids: Array = CarCatalog.ids()
	var n := 0
	for i in ids.size():
		var id: String = ids[i]
		if (not _models.is_empty() and not id in _models) or i % _part.y != _part.x:
			continue
		var def: Dictionary = DB.vehicles[id]
		var v := Vehicle.new()
		v.setup(def, CarCatalog.colors(id)[0], {"placa": ""})
		add_child(v)
		v.set_physics_process(false)
		if v.two_wheels():
			await _moto(cam, v)
		else:
			await _car(cam, v)
		v.free()
		n += 1
	print("catálogo: %d modelos fotografados" % n)
	OS.kill(OS.get_process_id())   # sair pelo motor trava no vulkan por software


## Afasta a câmera até o carro inteiro caber no quadro, qualquer que seja o tamanho dele.
func _frame(cam: Camera3D, v: Vehicle, dir: Vector3, height: float, fov: float, fill := 0.95) -> void:
	cam.fov = fov
	cam.near = 0.05
	var h := float(v.def.alt)
	var mid := Vector3(0, h * 0.47, 0)
	var size := get_viewport().get_visible_rect().size
	var d := 3.0
	while d < 40.0:
		cam.position = Vector3(dir.x, 0, dir.z).normalized() * d + Vector3(0, height, 0)
		cam.look_at(mid)
		var fits := true
		for k in 8:
			var c := Vector3((-0.5 if k & 1 else 0.5) * (v.width + 0.1), h if k & 2 else 0.0, (-0.5 if k & 4 else 0.5) * v.length)
			var at := cam.unproject_position(c) / size - Vector2(0.5, 0.5)
			if absf(at.x) > fill * 0.5 or absf(at.y) > fill * 0.5:
				fits = false
		if fits:
			# o fundo some na névoa, mas nunca o próprio veículo
			_env.fog_depth_begin = d + v.length * 0.6
			_env.fog_depth_end = _env.fog_depth_begin + 14.0
			return
		d += 0.15


func _car(cam: Camera3D, v: Vehicle) -> void:
	v.steer = 0.55
	v.spin_wheels(0.0)
	_frame(cam, v, Vector3(0.80, 0, 1.0), 1.35, 28)
	await _shot(v.kind + "_frente")
	v.steer = 0.0
	v.spin_wheels(0.0)
	_frame(cam, v, Vector3(-0.85, 0, -1.0), 1.55, 28)
	await _shot(v.kind + "_tras")
	var eye := v.driver_eye()
	cam.near = 0.03
	cam.fov = 66
	cam.position = Vector3(0, eye.y - 0.01, eye.z - 0.16)
	cam.look_at(Vector3(0.04, eye.y - 0.40, eye.z + 0.65))
	var lamp := OmniLight3D.new()
	lamp.omni_range = 2.5
	lamp.light_energy = 0.55
	lamp.position = Vector3(0, eye.y + 0.08, eye.z + 0.1)
	add_child(lamp)
	await _shot(v.kind + "_interior")
	lamp.free()


func _moto(cam: Camera3D, v: Vehicle) -> void:
	_frame(cam, v, Vector3(1.0, 0, 0.85), 1.15, 28)
	await _shot(v.kind + "_frente")
	_frame(cam, v, Vector3(-1.0, 0, -0.9), 1.2, 28)
	await _shot(v.kind + "_tras")
	cam.fov = 44
	cam.position = Vector3(0.40, 1.62, -0.55)
	cam.look_at(Vector3(0, 1.0, 0.42))
	await _shot(v.kind + "_interior")


func _shot(nm: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(480, 300, Image.INTERPOLATE_LANCZOS)
	img.save_webp(ProjectSettings.globalize_path(DIR + nm + ".webp"), true, QUALITY)
