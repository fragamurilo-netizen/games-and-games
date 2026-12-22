class_name Mundo
extends Node3D
## Um pico montado: céu, sol, mar, fundo, praia, relevo real em volta e cenário.

var pico := {}
var cond := {}
var mar: Mar
var sol: DirectionalLight3D
var env: Environment
var ceu: ShaderMaterial
var fundo_mat: ShaderMaterial
var areia: Areia
var spray: Spray
var hora := 9.5


func montar(p: Dictionary, c := {}) -> void:
	pico = p
	cond = c
	hora = float(c.get("hora", p.get("hora", 9.5)))
	_ceu()
	mar = Mar.new()
	mar.name = "mar"
	add_child(mar)
	mar.montar(p, c)
	spray = Spray.new()
	mar.add_child(spray)
	spray.montar(mar)
	_fundo()
	areia = Areia.new()
	add_child(areia)
	areia.montar(self)
	luz(hora)


func _ceu() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var s := Sky.new()
	ceu = ShaderMaterial.new()
	ceu.shader = load("res://assets/shaders/ceu.gdshader")
	ceu.set_shader_parameter("ruido", Texturas.mar("ruido"))
	ceu.set_shader_parameter("nuvens", float(cond.get("nuvens", pico.get("nuvens", 0.42))))
	ceu.set_shader_parameter("turvo", float(pico.get("turvo", 1.0)))
	s.sky_material = ceu
	s.radiance_size = Sky.RADIANCE_SIZE_256
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 11.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.4
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if false else Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.000055 * float(pico.get("bruma", 1.0))
	env.fog_aerial_perspective = 0.85
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sol = DirectionalLight3D.new()
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 160.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sol.shadow_blur = 1.0
	sol.light_angular_distance = 0.5
	add_child(sol)


## Sol na hora `h` (0 a 24) para a latitude e a orientação da praia do pico.
func luz(h: float) -> void:
	hora = h
	var lat := deg_to_rad(float(pico.get("lat", -20.0)))
	var decl := deg_to_rad(float(pico.get("declinacao", 10.0)) * (1.0 if lat > 0.0 else -1.0))
	var ah := deg_to_rad((h - 12.0) * 15.0)
	var alt := asin(sin(lat) * sin(decl) + cos(lat) * cos(decl) * cos(ah))
	var az := atan2(-cos(decl) * sin(ah), cos(lat) * sin(decl) - sin(lat) * cos(decl) * cos(ah))  # do norte para leste
	var rumo := deg_to_rad(float(pico.get("rumo", 0.0)))    # para onde aponta +Z (da água para a areia), do norte p/ leste
	var r := az - rumo
	# frente +Z = rumo; direita de quem olha para +Z é -X
	var d := Vector3(-sin(r) * cos(alt), sin(alt), cos(r) * cos(alt)).normalized()
	sol.look_at_from_position(d * 100.0, Vector3.ZERO, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD)
	var y := d.y
	var cor := Color(exp(-0.045 / maxf(y + 0.06, 0.03) * 0.55), exp(-0.11 / maxf(y + 0.06, 0.03) * 0.55), exp(-0.27 / maxf(y + 0.06, 0.03) * 0.55))
	sol.light_color = cor
	sol.light_energy = 2.6 * smoothstep(-0.06, 0.10, y)
	sol.shadow_enabled = y > 0.0
	env.tonemap_exposure = lerpf(1.1, 0.62, smoothstep(0.0, 0.5, y))
	env.background_energy_multiplier = 1.0
	var sc := Vector3(cor.r, cor.g, cor.b) * smoothstep(-0.05, 0.12, y)
	mar.mat.set_shader_parameter("sol_dir", d)
	mar.mat.set_shader_parameter("sol_cor", sc)
	mar.mat.set_shader_parameter("ceu_cor", Vector3(0.42, 0.55, 0.72).lerp(Vector3(0.62, 0.42, 0.36), smoothstep(0.25, 0.0, y)) * lerpf(0.35, 1.0, smoothstep(-0.05, 0.35, y)))
	fundo_mat.set_shader_parameter("sol_dir", d)


func _fundo() -> void:
	fundo_mat = ShaderMaterial.new()
	fundo_mat.shader = load("res://assets/shaders/fundo.gdshader")
	var tx := {"areia_cor": "sand_03_diff_2k", "areia_nor": "sand_03_nor_gl_2k", "areia_arm": "sand_03_arm_2k", "molhada_cor": "damp_beach_sand_02_diff_2k", "molhada_nor": "damp_beach_sand_02_nor_gl_2k"}
	for k: String in tx:
		fundo_mat.set_shader_parameter(k, Texturas.de("res://assets/texturas/%s.jpg" % tx[k]))
	fundo_mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
	fundo_mat.set_shader_parameter("espuma", Texturas.mar("espuma"))
	fundo_mat.set_shader_parameter("costa_tex", mar.mat.get_shader_parameter("costa_tex"))
	fundo_mat.set_shader_parameter("x0", mar.x0)
	fundo_mat.set_shader_parameter("dx", mar.dx)
	fundo_mat.set_shader_parameter("coral", float(pico.get("coral", 0.0)))
	fundo_mat.set_shader_parameter("tinta", Mar._v3(pico.get("areia_tinta", [1, 1, 1])))
	# malha em x fino no meio e z fino perto da linha d'água
	var xs := PackedFloat32Array()
	var x := -float(Mar.N) * mar.dx * 0.5
	xs.append(-1400.0); xs.append(-700.0); xs.append(-400.0)
	while x <= Mar.N * mar.dx * 0.5:
		if x > -400.0 or mar.dx > 1.0:
			xs.append(x)
		x += 4.0
	xs.append(xs[xs.size() - 1] + 200.0); xs.append(xs[xs.size() - 1] + 700.0)
	var rs := PackedFloat32Array()    # distância à linha d'água
	var r := -420.0
	while r < 70.0:
		rs.append(r)
		r += 1.0 if r > -14.0 and r < 26.0 else 3.0
	var v := PackedVector3Array(); var idx := PackedInt32Array()
	for zr in rs:
		for xx in xs:
			var z := mar.praia_z(xx) + zr
			v.append(Vector3(xx, mar.chao(xx, z), z))
	var nx := xs.size()
	var nor := PackedVector3Array(); nor.resize(v.size())
	for j in rs.size():
		for i in nx:
			var a := v[j * nx + maxi(i - 1, 0)]; var b := v[j * nx + mini(i + 1, nx - 1)]
			var c := v[maxi(j - 1, 0) * nx + i]; var e := v[mini(j + 1, rs.size() - 1) * nx + i]
			nor[j * nx + i] = (e - c).cross(b - a).normalized()
			if j < rs.size() - 1 and i < nx - 1:
				var q := j * nx + i
				idx.append_array([q, q + 1, q + nx, q + 1, q + nx + 1, q + nx])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = nor; ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = fundo_mat; mi.name = "fundo"
	add_child(mi)


func _process(delta: float) -> void:
	ceu.set_shader_parameter("t", mar.t)
	fundo_mat.set_shader_parameter("t_mar", mar.t)
	fundo_mat.set_shader_parameter("molhado_ate", mar.frente_varrido(mar.foco.x) - mar.praia_z(mar.foco.x) if false else 7.0)
