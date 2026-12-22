class_name Spray
extends Node3D
## Respingos e névoa da onda. Cada emissor lê os mesmos dados do mar na placa de vídeo.

var mar: Mar
var procs: Array[ShaderMaterial] = []
var emis: Array[GPUParticles3D] = []
var qualidade := 1.0


func montar(m: Mar, q := 1.0) -> void:
	mar = m
	qualidade = q
	_emissor(0, 1500, 0.75, false, 0.85, 1.5, 0.8)
	_emissor(1, 2200, 1.05, false, 0.9, 2.4, 1.15)
	_emissor(2, 2600, 0.85, false, 0.8, 1.7, 0.95)
	_emissor(1, 500, 1.6, true, 0.34, 4.0, 1.7)
	_emissor(4, 700, 1.7, true, 0.20, 3.2, 1.2)
	_emissor(3, 500, 0.9, true, 0.55, 3.5, 1.0)


func _emissor(modo: int, n: int, vida: float, nevoa: bool, opaco: float, cresce: float, esc: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = maxi(int(n * qualidade), 8)
	p.lifetime = vida
	p.explosiveness = 0.0
	p.randomness = 1.0
	p.fixed_fps = 0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-900, -30, -900), Vector3(1800, 80, 1800))
	var pm := ShaderMaterial.new()
	pm.shader = load("res://assets/shaders/spray_proc.gdshader")
	pm.set_shader_parameter("modo", modo)
	pm.set_shader_parameter("lado", float(mar.lado))
	pm.set_shader_parameter("escala", esc)
	for k: String in ["perfis", "costa_tex", "cb", "x0", "dx", "t_co", "t_bo", "mare", "vento", "fundo_ondas"]:
		pm.set_shader_parameter(k, mar.mat.get_shader_parameter(k))
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/spray.gdshader")
	m.set_shader_parameter("atlas", Texturas.mar("nevoa" if nevoa else "respingo"))
	m.set_shader_parameter("nevoa", nevoa)
	m.set_shader_parameter("opaco", opaco)
	m.set_shader_parameter("cresce", cresce)
	m.render_priority = 2
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	procs.append(pm)
	emis.append(p)


func _process(_d: float) -> void:
	for pm in procs:
		for k: String in ["linhas", "ondas", "n_ondas", "t_mar"]:
			pm.set_shader_parameter(k, mar.mat.get_shader_parameter(k))
		pm.set_shader_parameter("centro", mar.foco)
