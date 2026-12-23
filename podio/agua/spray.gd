class_name AguaSpray
extends Node3D
enum {RESPINGO, NEVOA, GOTA}
## Respingos e névoa da onda. Cada emissor lê os mesmos dados do mar na placa de vídeo.

var mar: AguaMar
var procs: Array[ShaderMaterial] = []
var mats: Array[ShaderMaterial] = []
var emis: Array[GPUParticles3D] = []
var qualidade := 1.0


func montar(m: AguaMar, q := 1.0) -> void:
	mar = m
	qualidade = q
	# modo, quantidade, vida, tipo de desenho, opacidade, crescimento, escala
	_emissor(0, 1100, 0.75, RESPINGO, 0.42, 1.2, 0.62)
	_emissor(1, 3400, 1.05, RESPINGO, 0.60, 1.7, 0.95)
	_emissor(2, 3600, 0.95, RESPINGO, 0.46, 1.4, 0.85)
	_emissor(1, 520, 1.7, NEVOA, 0.20, 3.6, 1.6)
	_emissor(4, 700, 1.7, NEVOA, 0.16, 3.2, 1.2)
	_emissor(3, 500, 0.9, NEVOA, 0.45, 3.5, 1.0)
	_emissor(5, 6500, 1.15, GOTA, 0.9, 0.0, 1.0)
	_emissor(6, 3000, 0.95, GOTA, 0.65, 0.0, 0.62)
	_emissor(7, 6500, 0.90, GOTA, 0.85, 0.0, 1.0)
	_emissor(8, 6500, 0.90, RESPINGO, 0.75, 1.3, 1.0)
	_emissor(9, 6000, 0.80, GOTA, 0.85, 0.0, 1.0)

func _emissor(modo: int, n: int, vida: float, tipo: int, opaco: float, cresce: float, esc: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = maxi(int(n * qualidade), 8)
	p.lifetime = vida
	p.explosiveness = 0.0
	p.randomness = 1.0
	p.fixed_fps = 0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-900, -30, -900), Vector3(1800, 80, 1800))
	var pm := ShaderMaterial.new()
	pm.shader = load("res://agua/shaders/spray_proc.gdshader")
	pm.set_shader_parameter("modo", modo)
	pm.set_shader_parameter("lado", float(mar.lado))
	pm.set_shader_parameter("escala", esc)
	pm.set_shader_parameter("corrida", float(mar.pico.get("corrida", 7.0)))
	for k: String in ["perfis", "costa_tex", "cb", "x0", "dx", "t_co", "t_bo", "mare", "vento", "fundo_ondas"]:
		pm.set_shader_parameter(k, mar.mat.get_shader_parameter(k))
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := ShaderMaterial.new()
	m.shader = load("res://agua/shaders/spray.gdshader")
	m.set_shader_parameter("atlas", AguaTexturas.mar("nevoa" if tipo == NEVOA else "respingo"))
	m.set_shader_parameter("tipo", tipo)
	m.set_shader_parameter("cb", mar.cb)
	m.set_shader_parameter("opaco", opaco)
	m.set_shader_parameter("cresce", cresce)
	m.render_priority = 2
	mats.append(m)
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	procs.append(pm)
	emis.append(p)


func _process(_d: float) -> void:
	for m in mats:
		for k: String in ["sol_dir", "sol_cor", "ceu_cor"]:
			m.set_shader_parameter(k, mar.mat.get_shader_parameter(k))
	var qb := mar.quebras()
	for pm in procs:
		pm.set_shader_parameter("quebras", qb)
		for k: String in ["linhas", "ondas", "n_ondas", "t_mar"]:
			pm.set_shader_parameter(k, mar.mat.get_shader_parameter(k))
		pm.set_shader_parameter("centro", mar.foco)
