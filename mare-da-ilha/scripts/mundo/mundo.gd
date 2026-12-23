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
var relevo: Relevo
var cenario: Cenario
var grama: Grama
var a_pe: Array[Vector2] = []           # surfistas em terra, de quem o jipe desvia
var pisam := PackedVector4Array()      # quem amassa a grama neste quadro: x, z, raio, força
var tempo: Tempo
var dir_sol := Vector3.UP
var luz_ar := Vector3.ONE           # luz média do ar, para gota e névoa
var cor_fundo := Vector3(0.05, 0.25, 0.3)
var hora := 9.5
var submerso := false
var adiantando := false          # relógio correndo sem desenhar: a água da areia espera
var _expo := 1.0
var _sol_cor := Color.WHITE
var _sol_forca := 1.0
var _fina: MeshInstance3D            # areia em 3D em volta da câmera
var _t_ceu := -9999.0
var _dia := 0.0
var dia := 1.0                     # 0 noite .. 1 sol alto
var festa := false                 # tem campeonato e torcida na areia
const OLHO := 1.75              # quanto o olho abre debaixo d'água
var passo_dia := 0.0            ## horas de jogo por segundo; 0 = tempo parado


## `conta` (0..1) avisa a tela de carregar; sem ela tudo acontece de uma vez.
func montar(p: Dictionary, c := {}, conta := Callable()) -> void:
	set_process(false)
	pico = p
	cond = c
	festa = bool(c.get("festa", false))
	hora = float(c.get("hora", p.get("hora", 9.5)))
	_ceu()
	await _respira(conta, 0.08)
	mar = Mar.new()
	mar.name = "mar"
	add_child(mar)
	mar.montar(p, c)
	await _respira(conta, 0.20)
	spray = Spray.new()
	mar.add_child(spray)
	spray.montar(mar)
	await _respira(conta, 0.26)
	areia = Areia.new()
	add_child(areia)
	if not mar.aberto:
		areia.gerar_relevo(self)
	if areia.relevo_tex != null:
		mar.varrido = Varrido.new()
		mar.add_child(mar.varrido)
		mar.varrido.montar(mar, areia.relevo_tex)
	_fundo()
	areia.montar(self)
	_liga_praia()
	if not bool(c.get("so_mar", false)):
		relevo = Relevo.new()
		add_child(relevo)
		relevo.carregar(p, mar)
		await _respira(conta, 0.34)
		relevo.montar()
		await _respira(conta, 0.50)
		mar.relevo = relevo if relevo.tem and not mar.aberto else null
		cenario = Cenario.new()
		add_child(cenario)
		cenario.montar(relevo, p, bool(c.get("festa", false)))
		relevo.plantar(cenario.livres)
		grama = Grama.new()
		add_child(grama)
		grama.montar(self)
		await _respira(conta, 0.64)
		var fl := Flora.new()
		add_child(fl)
		fl.montar(relevo, p, cenario.livres)
		cenario.troncos = fl.troncos
		cenario.povoar(self, bool(c.get("festa", false)))
		cenario.frota(self)
	await _respira(conta, 0.76)
	tempo = Tempo.new()
	add_child(tempo)
	tempo.montar(self, float(c.get("chuva", 0.0)))
	_molhar_tudo(float(c.get("chuva", 0.0)))
	luz(hora)
	set_process(true)


func _respira(conta: Callable, f: float) -> void:
	if conta.is_valid():
		conta.call(f)
		await get_tree().process_frame


func _ceu() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var s := Sky.new()
	ceu = ShaderMaterial.new()
	ceu.shader = load("res://assets/shaders/ceu.gdshader")
	ceu.set_shader_parameter("nuvem3d", Texturas.volume("nuvem3d"))
	ceu.set_shader_parameter("cobertura", Texturas.mar("cobertura"))
	ceu.set_shader_parameter("chuva", float(cond.get("chuva", 0.0)))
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
	env.fog_density = _nevoa()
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


## Direção do astro na hora `h` para a latitude do pico, no eixo do jogo (+Z = da água para a areia).
func _astro(h: float, decl: float) -> Vector3:
	var lat := deg_to_rad(float(pico.get("lat", -20.0)))
	var ah := deg_to_rad((h - 12.0) * 15.0)
	var alt := asin(sin(lat) * sin(decl) + cos(lat) * cos(decl) * cos(ah))
	var az := atan2(-cos(decl) * sin(ah), cos(lat) * sin(decl) - sin(lat) * cos(decl) * cos(ah))  # do norte para leste
	var r := az - deg_to_rad(float(pico.get("rumo", 0.0)))   # rumo de +Z; direita de quem olha para +Z é -X
	return Vector3(-sin(r) * cos(alt), sin(alt), cos(r) * cos(alt)).normalized()


## Cor do sol depois de atravessar o ar (y = altura do sol, km = altitude de quem recebe).
static func cor_sol(y: float, sobe := 0.0) -> Color:
	var m := 0.62 / maxf(y + 0.05 + sobe, 0.024)
	return Color(exp(-0.040 * m), exp(-0.125 * m), exp(-0.33 * m))


## Sol, lua, exposição e cor do ar na hora `h` (0 a 24, hora solar do lugar).
func luz(h: float) -> void:
	hora = fposmod(h, 24.0)
	var decl := deg_to_rad(float(pico.get("declinacao", 10.0)))
	var d := _astro(hora, decl)
	var dl := _astro(hora + 12.0 + float(cond.get("lua", 1.5)), -decl * 0.8)
	var y := d.y
	dia = smoothstep(-0.06, 0.10, y)
	var lua := smoothstep(-0.02, -0.16, y) * smoothstep(0.0, 0.15, dl.y)
	var fecha := float(cond.get("chuva", 0.0))
	var de_dia := y > -0.07
	var f := d if de_dia else dl
	if f.y < 0.012:
		f = Vector3(f.x, 0.012, f.z).normalized()
	sol.look_at_from_position(f * 100.0, Vector3.ZERO, Vector3.UP if absf(f.y) < 0.99 else Vector3.FORWARD)
	var cor := cor_sol(y)
	_sol_cor = cor if de_dia else Color(0.62, 0.76, 1.0)
	_sol_forca = (2.6 * dia if de_dia else 0.055 * lua) * lerpf(1.0, 0.10, fecha)
	_sol_na_agua()
	sol.shadow_enabled = sol.light_energy > 0.01
	# olho se acostuma: de noite abre, ao meio-dia fecha
	_expo = lerpf(lerpf(5.5, 0.80, smoothstep(-0.22, 0.02, y)), 0.58, smoothstep(0.02, 0.4, y)) * lerpf(1.0, 1.35, fecha)
	env.tonemap_exposure = _expo * (OLHO if submerso else 1.0)
	var sc := Vector3(cor.r, cor.g, cor.b) * dia * lerpf(1.0, 0.10, fecha)
	if not de_dia:
		sc = Vector3(0.62, 0.76, 1.0) * 0.022 * lua
	var cz := Vector3(0.42, 0.55, 0.72).lerp(Vector3(0.62, 0.42, 0.36), smoothstep(0.25, 0.0, y) * dia) * lerpf(0.004, 1.0, pow(smoothstep(-0.20, 0.35, y), 1.6))
	cz = cz.lerp(Vector3(0.5, 0.53, 0.56) * cz.length(), fecha * 0.8)
	dir_sol = f
	luz_ar = cz * 0.62 + sc * 0.22
	var ab := Mar._v3((pico.get("agua", {}) as Dictionary).get("absorve", [0.42, 0.075, 0.05])); var es := Mar._v3((pico.get("agua", {}) as Dictionary).get("espalha", [0.004, 0.030, 0.036]))
	cor_fundo = es / (ab + es * 1.4) * (sc * clampf(f.y * 1.4 + 0.08, 0.0, 1.0) * 0.62 + cz * 0.42)
	if cenario != null:
		Obra.clarear(dia * lerpf(1.0, 0.45, fecha))
		cenario.anoitecer((1.0 - smoothstep(-0.02, 0.10, y)) * 14.0 / (_expo * 5.0) if y < 0.10 else 0.0)
	mar.mat.set_shader_parameter("sol_dir", f)
	mar.mat.set_shader_parameter("sol_cor", sc)
	mar.mat.set_shader_parameter("ceu_cor", cz)
	fundo_mat.set_shader_parameter("sol_dir", f)
	fundo_mat.set_shader_parameter("dia", smoothstep(-0.02, 0.10, y))
	var alta := cor_sol(y, 0.035)
	ceu.set_shader_parameter("sol_dir", d)
	ceu.set_shader_parameter("lua_dir", dl)
	ceu.set_shader_parameter("sol_luz", Vector3(alta.r, alta.g, alta.b) * smoothstep(-0.075, 0.05, y))
	ceu.set_shader_parameter("lua_luz", 0.05 * lua)


## Tinta da areia do pico com a cor média levada para perto da areia de verdade: a foto usada de base é mais
## escura e mais alaranjada que areia de quartzo seca.
static func tinta_areia(pc: Dictionary) -> Vector3:
	var media := Vector3(0.1654, 0.1270, 0.0818)        # sand_03 em linear, já com o ganho do sombreador
	var c := media * Mar._v3(pc.get("areia_tinta", [1.4, 1.3, 1.15]))
	var l := c.dot(Vector3(0.2126, 0.7152, 0.0722))
	return Vector3(l, l, l).lerp(c, 0.66) * 1.14 / media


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
	fundo_mat.set_shader_parameter("tinta", tinta_areia(pico))
	# malha em x fino no meio e z fino perto da linha d'água
	var xs := PackedFloat32Array()
	var x := -float(Mar.N) * mar.dx * 0.5
	xs.append(-1400.0); xs.append(-700.0); xs.append(-400.0)
	while x <= Mar.N * mar.dx * 0.5:
		if x > -400.0 or mar.dx > 1.0:
			xs.append(x)
		x += 2.5
	xs.append(xs[xs.size() - 1] + 200.0); xs.append(xs[xs.size() - 1] + 700.0)
	var rs := PackedFloat32Array()    # distância à linha d'água
	var r := -420.0
	while r < (420.0 if mar.aberto else 70.0):
		rs.append(r)
		r += (12.0 if r > 70.0 else 3.0) if mar.aberto or r < -14.0 or r > 26.0 else 0.75
	var v := PackedVector3Array(); var idx := PackedInt32Array()
	var miudo := mar.areia_relevo          # esta malha é grossa: fica só com a forma grande
	mar.areia_relevo = PackedFloat32Array()
	for zr in rs:
		for xx in xs:
			var z := mar.praia_z(xx) + zr
			var yy := mar.chao(xx, z)
			# fora do trecho da praia quem manda é o relevo de verdade
			if zr > -6.0 and not mar.aberto:
				yy -= 9.0 * smoothstep(300.0, 380.0, absf(xx)) + 2.0 * smoothstep(48.0, 66.0, zr)
			v.append(Vector3(xx, yy, z))
	mar.areia_relevo = miudo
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
	if passo_dia != 0.0:
		_dia += delta
		if _dia > 0.25:
			luz(hora + _dia * passo_dia)
			_dia = 0.0
	# mexer no céu refaz o reflexo inteiro: quatro vezes por segundo basta (a nuvem anda menos de um pixel)
	if absf(mar.t - _t_ceu) > 0.25:
		_t_ceu = mar.t
		ceu.set_shader_parameter("t", mar.t)
	fundo_mat.set_shader_parameter("t_mar", mar.t)
	viver(delta)
	_anda_praia()


func _nevoa() -> float:
	return 0.000055 * float(pico.get("bruma", 1.0)) + 0.0016 * pow(float(cond.get("chuva", 0.0)), 1.4)


## Debaixo d'água o ar vira água: some o horizonte e a cor é a do pico.
func submergir(sim: bool) -> void:
	submerso = sim
	_sol_na_agua()
	mar.mat.set_shader_parameter("submersa", 1.0 if sim else 0.0)
	env.tonemap_exposure = _expo * (OLHO if sim else 1.0)     # o olho abre lá embaixo
	ceu.set_shader_parameter("mergulho", cor_fundo * 1.15 * 3.0 / OLHO if sim else Vector3.ZERO)
	var ab := Mar._v3((pico.get("agua", {}) as Dictionary).get("absorve", [0.42, 0.075, 0.05]))
	env.fog_density = clampf(0.95 * ab.y, 0.036, 0.095) if sim else _nevoa()
	env.fog_aerial_perspective = 0.0 if sim else 0.85
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color(cor_fundo.x, cor_fundo.y, cor_fundo.z).linear_to_srgb() if sim else Color(0.52, 0.55, 0.61)
	env.fog_light_energy = 1.15 * 3.0 / OLHO if sim else 1.15
	env.fog_sun_scatter = 0.0


## Alguns metros de água comem o vermelho e metade da luz: sem isso a pele estoura com o olho aberto.
func _sol_na_agua() -> void:
	sol.light_color = _sol_cor * (Color(0.58, 0.93, 1.0) if submerso else Color.WHITE)
	sol.light_energy = _sol_forca * (0.40 if submerso else 1.0)


## Chuva molha terra, casa, tenda e areia.
func _molhar_tudo(q: float) -> void:
	mar.mat.set_shader_parameter("chuva", q)
	fundo_mat.set_shader_parameter("chuva", q)
	if areia != null and areia.mat != null:
		areia.mat.set_shader_parameter("chuva", q)
	if relevo != null and relevo.mat != null:
		relevo.mat.set_shader_parameter("chuva", q)
	if grama != null:
		grama.molhar(q)
	RenderingServer.global_shader_parameter_set("cv_wet", q)
	for k: String in Cenario._mats:
		var m: Material = Cenario._mats[k]
		if m is StandardMaterial3D:
			var s := m as StandardMaterial3D
			if not s.has_meta("seco"):
				s.set_meta("seco", [s.roughness, s.albedo_color])
			var o: Array = s.get_meta("seco")
			s.roughness = lerpf(o[0], 0.22, q * 0.8)
			s.albedo_color = (o[1] as Color) * lerpf(1.0, 0.68, q) if k != "vidro" else o[1]


const FINA_R := 42.0

## Malha de 5 cm perto da câmera, abrindo até 42 m: pegada, monte e recorte são geometria de verdade.
func _malha_fina() -> void:
	var xs := PackedFloat32Array([0.0])
	var p := 0.05
	while xs[-1] < FINA_R:
		if xs[-1] > 3.6:
			p *= 1.075
		xs.append(minf(xs[-1] + p, FINA_R))
	var e := PackedFloat32Array()
	for i in range(xs.size() - 1, 0, -1):
		e.append(-xs[i])
	e.append_array(xs)
	var n := e.size()
	var v := PackedVector3Array(); v.resize(n * n)
	var idx := PackedInt32Array(); idx.resize((n - 1) * (n - 1) * 6)
	var o := 0
	for j in n:
		for i in n:
			v[j * n + i] = Vector3(e[i], 0, e[j])
			if i < n - 1 and j < n - 1:
				var q := j * n + i
				idx[o] = q; idx[o + 1] = q + 1; idx[o + 2] = q + n
				idx[o + 3] = q + 1; idx[o + 4] = q + n + 1; idx[o + 5] = q + n
				o += 6
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	m.custom_aabb = AABB(Vector3(-3000, -20, -3000), Vector3(6000, 40, 6000))
	_fina = MeshInstance3D.new()
	_fina.mesh = m
	_fina.name = "areia_fina"
	var mt := fundo_mat.duplicate() as ShaderMaterial
	mt.set_shader_parameter("fino", 1.0)
	_fina.material_override = mt
	areia.mat = mt
	add_child(_fina)


func _liga_praia() -> void:
	fundo_mat.set_shader_parameter("mar_aberto", 1.0 if mar.aberto else 0.0)
	for m: ShaderMaterial in [mar.mat, fundo_mat]:
		m.set_shader_parameter("linha_alta", mar.linha_alta)
		m.set_shader_parameter("areia_num", Vector4(mar.areia_decl, mar.areia_topo, mar.prof_quebra, float(pico.get("plato", 0.5))))
		if areia.relevo_tex != null:
			m.set_shader_parameter("relevo_t", areia.relevo_tex)
		if mar.varrido != null and mar.varrido.ligado:
			m.set_shader_parameter("varrido_p", mar.varrido.tex_p)
			m.set_shader_parameter("varrido_q", mar.varrido.tex_q)
	if mar.varrido != null and mar.varrido.ligado:
		_malha_fina()
		areia._envia()
		_anda_praia()


## Gente, carro e bicho da praia.
func viver(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cenario != null and cenario.vivos != null and cam != null:
		cenario.vivos.passo(dt, cam.global_transform)
	if cenario != null:
		for j in cenario.jipes:
			if j.modo != Jipe.JOGADOR:         # o do jogador anda com a sessão
				j.passo(dt)
	if grama != null and cam != null:
		grama.seguir(cam.global_position)
		grama.pisar(pisam)
		pisam = PackedVector4Array()


## A água corre com o relógio do mar e a areia fina acompanha quem olha.
func _anda_praia() -> void:
	if adiantando or mar.varrido == null or not mar.varrido.ligado:
		return
	mar.varrido.passo()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var c := cam.global_position if cam != null else mar.foco
	var fr := -cam.global_basis.z if cam != null else Vector3.ZERO
	var alvo := Vector2(c.x + fr.x * 2.0, c.z + fr.z * 2.0)
	alvo = (alvo / 0.8).round() * 0.8
	var perto := c.z > mar.praia_z(c.x) - FINA_R and c.y < 40.0
	_fina.visible = perto
	var fx := mar.varrido.faixa()
	for m: ShaderMaterial in [mar.mat, fundo_mat, areia.mat]:
		m.set_shader_parameter("varrido_faixa", fx)
	for m: ShaderMaterial in [fundo_mat, areia.mat]:
		m.set_shader_parameter("janela", Vector4(alvo.x, alvo.y, FINA_R, 1.0 if perto else 0.0))
	areia.mat.set_shader_parameter("t_mar", mar.t)
	areia.seguir(Vector3(c.x + fr.x * 3.0, 0, c.z + fr.z * 3.0))
