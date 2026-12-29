class_name Tempo
extends Node3D
## Chuva, raio, gota na lente e a passagem para debaixo d'água.

signal trovao(distancia: float)

var mundo: Mundo
var chuva := 0.0
var lente: ColorRect
var _lente_mat: ShaderMaterial
var _gotas: Array[ShaderMaterial] = []
var _pingo: ShaderMaterial
var _raio: DirectionalLight3D
var _t_raio := 8.0
var _pulsos: Array = []
var _t := 0.0
var lamina := 0.0
var molha_lente := 0.0
var _sub := false
var _nevoa_seca := Vector4.ZERO
var escuro := 0.0
var rng := RandomNumberGenerator.new()


static func _malha(n: int) -> ArrayMesh:
	var v := PackedVector3Array(); v.resize(n * 6)
	var c := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in n:
		for k in 6:
			v[i * 6 + k] = Vector3(c[k].x, c[k].y, i)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))
	return m


func montar(m: Mundo, q: float) -> void:
	mundo = m
	chuva = q
	rng.randomize()
	var cl := CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	lente = ColorRect.new()
	lente.set_anchors_preset(Control.PRESET_FULL_RECT)
	lente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lente_mat = ShaderMaterial.new()
	_lente_mat.shader = load("res://assets/shaders/lente.gdshader")
	_lente_mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
	lente.material = _lente_mat
	lente.visible = false
	cl.add_child(lente)
	if q <= 0.02:
		return
	for k in 2:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/chuva.gdshader")
		mat.set_shader_parameter("caixa", [Vector3(22, 16, 22), Vector3(74, 34, 74)][k])
		mat.set_shader_parameter("grossura", [0.0021, 0.0034][k])
		mat.set_shader_parameter("forca", [0.50, 0.34][k])
		mat.set_shader_parameter("quantas", clampf(q * 1.1, 0.12, 1.0))
		_no(_malha([9000, 14000][k]), mat)
		_gotas.append(mat)
	_pingo = ShaderMaterial.new()
	_pingo.shader = load("res://assets/shaders/pingo.gdshader")
	_pingo.set_shader_parameter("quantas", clampf(q * 1.1, 0.12, 1.0))
	_pingo.set_shader_parameter("decl_areia", float(mundo.pico.get("areia_declive", 0.085)))
	_pingo.set_shader_parameter("mar_aberto", 1.0 if mundo.mar.aberto else 0.0)
	_no(_malha(2600), _pingo)
	if q > 0.65:
		_raio = DirectionalLight3D.new()
		_raio.light_color = Color(0.80, 0.86, 1.0)
		_raio.light_energy = 0.0
		_raio.shadow_enabled = false
		_raio.rotation = Vector3(-1.0, 0.6, 0)
		add_child(_raio)


func _no(m: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func passo(dt: float, cam: Camera3D, submersa: bool, perto_agua := 0.0) -> void:
	_t += dt
	var v: float = mundo.mar.vento
	var raj := 0.75 + 0.35 * sin(_t * 0.7) + 0.2 * sin(_t * 1.9)
	for g in _gotas:
		g.set_shader_parameter("quando", mundo.mar.t)
		g.set_shader_parameter("vento", Vector3(1.4, 0, -v) * raj * 0.6)
		g.set_shader_parameter("luz", mundo.luz_ar * 1.5)
	if _pingo != null:
		mundo.mar.copiar_para(_pingo)
		_pingo.set_shader_parameter("luz", mundo.luz_ar * 1.7)
	# raio
	if _raio != null:
		_t_raio -= dt
		if _t_raio <= 0.0:
			_t_raio = rng.randf_range(7.0, 20.0)
			_raio.rotation = Vector3(rng.randf_range(-1.2, -0.5), rng.randf() * TAU, 0)
			_pulsos = [[0.0, rng.randf_range(1.5, 3.2)], [0.09, rng.randf_range(0.6, 2.4)], [0.21, rng.randf_range(0.3, 1.4)]]
			trovao.emit(rng.randf_range(300.0, 3500.0))
		var e := 0.0
		for p: Array in _pulsos:
			p[0] -= dt
			if p[0] <= 0.0:
				e += float(p[1]) * exp(float(p[0]) * 16.0)
		_raio.light_energy = e
		mundo.ceu.set_shader_parameter("raio", e)
	# lente
	if submersa != _sub:
		_sub = submersa
		mundo.submergir(_sub)
		if not _sub:
			lamina = 1.0
			molha_lente = 1.0
	lamina = maxf(lamina - dt * 0.75, 0.0)
	molha_lente = maxf(molha_lente - dt * 0.14, 0.0)
	var alvo := clampf(maxf(chuva * 0.75, maxf(molha_lente * 0.8, perto_agua)), 0.0, 1.0) if not _sub else 0.0
	lente.visible = alvo > 0.01 or lamina > 0.01 or _sub or escuro > 0.01
	if lente.visible:
		_lente_mat.set_shader_parameter("gotas", alvo)
		_lente_mat.set_shader_parameter("lamina", lamina)
		_lente_mat.set_shader_parameter("fundo", 1.0 if _sub else 0.0)
		_lente_mat.set_shader_parameter("quando", _t)
		_lente_mat.set_shader_parameter("escuro", escuro)
		_lente_mat.set_shader_parameter("cor_agua", mundo.cor_fundo * 1.6)
		if _sub and cam != null:
			var s := cam.global_position + mundo.dir_sol * 50.0
			var u := cam.unproject_position(s) / Vector2(cam.get_viewport().get_visible_rect().size)
			_lente_mat.set_shader_parameter("sol_uv", u if not cam.is_position_behind(s) else Vector2(0.5, -0.6))
