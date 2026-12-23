class_name Leque
extends Node3D
## Água que a prancha joga: leque da borda na curva, esteira da rabeta, respingo da remada e da queda.
## As gotas saem da borda que está na água com a velocidade da prancha.

var mar: Mar
var folha: GPUParticles3D      # leque de água com textura
var gotas: GPUParticles3D
var pm: Array[ShaderMaterial] = []
var mats: Array[ShaderMaterial] = []
var _forca := 0.0
var _pulso := 0.0
var _pulso_pos := Vector3.ZERO


func montar(m: Mar) -> void:
	mar = m
	folha = _emissor(420, 0.62, 0, 0.62, 2.4)
	gotas = _emissor(3200, 0.85, 2, 0.85, 0.0)


func _emissor(n: int, vida: float, tipo: int, opaco: float, cresce: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = vida
	p.randomness = 1.0
	p.local_coords = false
	p.fixed_fps = 0
	p.interpolate = false
	p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 30, 60))
	var a := ShaderMaterial.new()
	a.shader = load("res://assets/shaders/leque_proc.gdshader")
	a.set_shader_parameter("gota", tipo == 2)
	p.process_material = a
	pm.append(a)
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/spray.gdshader")
	m.set_shader_parameter("atlas", Texturas.mar("respingo"))
	m.set_shader_parameter("tipo", tipo)
	m.set_shader_parameter("cb", mar.cb)
	m.set_shader_parameter("opaco", opaco)
	m.set_shader_parameter("cresce", cresce)
	m.render_priority = 3
	q.material = m
	mats.append(m)
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Jato único (entrada na água, soco, mergulho).
func jato(p: Vector3, forca: float) -> void:
	_pulso = forca
	_pulso_pos = p


func passo(dt: float, s: Surfista, tr: Transform3D, forca: float) -> void:
	_forca = lerpf(_forca, forca, 1.0 - exp(-dt * 18.0))
	_pulso = move_toward(_pulso, 0.0, dt * 6.0)
	var ro := s.rolagem
	var ld := -signf(ro) if absf(ro) > 0.05 else (1.0 if s.deslize < 0.0 else -1.0)
	var rema := 0.0
	if s.estado == Surfista.REMANDO:
		rema = s.remando_forca
	for i in 2:
		var a := pm[i]
		a.set_shader_parameter("tr", tr)
		a.set_shader_parameter("vel", s.vel)
		a.set_shader_parameter("lado", ld)
		a.set_shader_parameter("forca", _forca)
		a.set_shader_parameter("esteira", clampf(s.vel_rel / 9.0, 0.0, 1.0) if s.estado in [Surfista.SURFANDO, Surfista.SUBINDO] else 0.0)
		a.set_shader_parameter("rema", rema)
		a.set_shader_parameter("bracada", s.bracada)
		a.set_shader_parameter("comp", s.comp)
		a.set_shader_parameter("pulso", _pulso)
		a.set_shader_parameter("pulso_pos", _pulso_pos)
		for k: String in ["sol_dir", "sol_cor", "ceu_cor"]:
			mats[i].set_shader_parameter(k, mar.mat.get_shader_parameter(k))
	global_position = tr.origin
	for p: GPUParticles3D in [folha, gotas]:
		p.global_transform = Transform3D(Basis.IDENTITY, tr.origin)
