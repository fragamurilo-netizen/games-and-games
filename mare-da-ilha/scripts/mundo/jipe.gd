class_name Jipe
extends Node3D
## Jipe da ilha. Suspensão por roda, atrito que muda no chão (estrada, grama, areia fofa, areia molhada,
## água), marca de pneu na areia, poeira e batida. Frente em +Z, esquerda em +X, y = 0 onde o pneu toca.
## Modos: parado, rodando sozinho na estrada, ou na mão do jogador (Sessao).

enum { PARADO, ESTRADA, JOGADOR }
const RODAS := [Vector2(0.77, 1.21), Vector2(-0.77, 1.21), Vector2(0.77, -1.21), Vector2(-0.77, -1.21)]
const RAIO := 0.363
const EIXOS := 2.42
const MASSA := 1440.0
const MOLA := 34000.0
const AMORT := 4200.0
const BANCO := Vector3(0.407, 0.283, -0.139)     # chão do lugar do motorista
const ASSENTO := 0.39
const FUNDO_MAX := 0.75                          # daqui em diante o motor não entra na água

var mundo: Mundo
var mar: Mar
var modo := PARADO
var pos := Vector3.ZERO                          # y = altura do corpo
var rumo := 0.0
var vel := Vector2.ZERO                          # no plano (x, z)
var volante := 0.0                               # rad na roda da frente
var acelera := 0.0                               # -1 .. 1
var vira := 0.0                                  # -1 (direita) .. 1 (esquerda)
var freio_mao := false
var pancada := 0.0                               # força da última batida, para câmera e som
var sentido := 1.0
var fundo := 0.0                                 # água embaixo (m)
var solo := "terra"
var _vy := 0.0
var _arf := 0.0; var _varf := 0.0                # arfagem (nariz sobe +)
var _rol := 0.0; var _vrol := 0.0                # rolagem (esquerda sobe +)
var _gira := 0.0
var _anda := 0.0
var _t := 0.0
var _presa := 0.0
var _re := 0.0
var _perto: Array[Vector3] = []                  # troncos e postes em volta (x, z, raio)
var _nos: Array[Node3D] = []
var _po: Array[GPUParticles3D] = []
var _respinga: GPUParticles3D
var _som: AudioStreamPlayer3D
var _freio: StandardMaterial3D
var _farol: StandardMaterial3D
var _luz: SpotLight3D
var _giro := 0.7                                 # rotação do motor
var motorista: HumanAnimator = null


func montar(m: Mundo, x: float, z: float, ang: float, cor: Color, pranchas := 0) -> void:
	mundo = m
	mar = m.mar
	rumo = ang
	var mats := _materiais(cor)
	var corpo := _peca("res://assets/veiculos/jipe_corpo.res", mats)
	add_child(corpo)
	for i in 4:
		var n := Node3D.new()
		n.add_child(_peca("res://assets/veiculos/jipe_roda.res", mats))
		add_child(n)
		_nos.append(n)
	# rack no teto
	var p := Obra.new()
	for zz: float in [-0.15, -1.15]:
		p.barra("metal", Vector3(-0.62, 1.93, zz), Vector3(0.62, 1.93, zz), 0.022, Color(0.06, 0.06, 0.06))
		for s: float in [-1.0, 1.0]:
			p.barra("metal", Vector3(s * 0.58, 1.78, zz), Vector3(s * 0.58, 1.93, zz), 0.02, Color(0.06, 0.06, 0.06))
	var rk := MeshInstance3D.new(); rk.mesh = p.malha(); add_child(rk)
	for k in pranchas:
		var pr := Prancha3D.new()
		add_child(pr)
		pr.montar(Dados.surfistas[(k * 5 + 3) % Dados.surfistas.size()]["prancha"])
		pr.transform = no_teto(-0.27 + 0.54 * k)
	for i in 2:
		_po.append(_poeira(Color(0.62, 0.50, 0.38), 0.9, false))
		_po[i].position = Vector3(0.77 * (1 if i == 0 else -1), 0.12, -1.45)
	_respinga = _poeira(Color(0.90, 0.95, 0.97), 0.13, true)
	_respinga.position = Vector3(0, 0.15, 1.2)
	_luz = SpotLight3D.new()
	_luz.position = Vector3(0, 0.85, 2.05); _luz.rotation = Vector3(-0.09, PI, 0)
	_luz.spot_range = 38.0; _luz.spot_angle = 34.0; _luz.light_energy = 5.0; _luz.light_color = Color(1.0, 0.92, 0.78); _luz.visible = false
	add_child(_luz)
	# sombra de contato: escurece o chão embaixo do carro
	var de := Decal.new()
	de.size = Vector3(2.5, 1.2, 4.6)
	var gt := GradientTexture2D.new(); var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(0, 0, 0, 0.78), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0)]); gg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gt.gradient = gg; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64
	de.texture_albedo = gt
	de.position.y = -0.2; de.upper_fade = 0.05; de.lower_fade = 0.05; de.cull_mask = 1
	for vi in find_children("*", "VisualInstance3D", true, false):
		if not vi is Light3D:
			(vi as VisualInstance3D).layers = 1 << 5 | 1
	add_child(de)
	_som = AudioStreamPlayer3D.new()
	_som.bus = "Fx" if AudioServer.get_bus_index("Fx") >= 0 else "Master"
	_som.unit_size = 5.0; _som.max_distance = 160.0; _som.stream = Som.de("motor")
	add_child(_som)
	por(x, z, ang)


func por(x: float, z: float, ang: float) -> void:
	rumo = ang; vel = Vector2.ZERO; _vy = 0.0; _arf = 0.0; _rol = 0.0; _varf = 0.0; _vrol = 0.0
	pos = Vector3(x, chao(x, z), z)
	for i in 160:
		_suspende(0.0125, 0.0, 0.0)
	_mostra(0.0)


## Prancha virada no teto, bico para a frente; x = deslocamento lateral.
static func no_teto(x: float) -> Transform3D:
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(x, 2.03, -0.62))


static func _peca(f: String, mats: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(f)
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, mats.get((mi.mesh as ArrayMesh).surface_get_name(i), mats["fosco"]))
	return mi


func _materiais(cor: Color) -> Dictionary:
	var pint := ShaderMaterial.new()
	pint.shader = load("res://assets/shaders/lataria.gdshader")
	pint.set_shader_parameter("cor", cor)
	pint.set_shader_parameter("ruido", Texturas.mar("ruido"))
	var d := {"pintura": pint}
	for k: Array in [["fosco", 0.85, 0.0], ["brilho", 0.28, 0.0], ["metal", 0.35, 0.85]]:
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = true; s.roughness = k[1]; s.metallic = k[2]
		d[k[0]] = s
	var v := StandardMaterial3D.new()
	v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; v.albedo_color = Color(0.05, 0.08, 0.08, 0.34); v.roughness = 0.04; v.metallic_specular = 0.8
	v.cull_mode = BaseMaterial3D.CULL_DISABLED
	d["vidro"] = v
	_freio = StandardMaterial3D.new(); _freio.albedo_color = Color(0.40, 0.02, 0.02); _freio.roughness = 0.2; _freio.emission_enabled = true; _freio.emission = Color(1, 0.06, 0.03)
	_farol = StandardMaterial3D.new(); _farol.albedo_color = Color(0.85, 0.88, 0.9); _farol.roughness = 0.08; _farol.emission_enabled = true; _farol.emission = Color(1, 0.93, 0.8)
	_freio.emission_energy_multiplier = 0.0; _farol.emission_energy_multiplier = 0.0
	d["freio"] = _freio; d["farol"] = _farol
	return d


func _poeira(c: Color, tam: float, agua: bool) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 40 if not agua else 160
	g.lifetime = 1.8 if not agua else 0.7
	g.local_coords = false
	g.emitting = false
	g.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 10, 24))
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.12, 0.05, 0.2) if not agua else Vector3(1.0, 0.04, 0.35)
	p.direction = Vector3(0, 0.5, -1) if not agua else Vector3(0, 1, 0.4)
	p.spread = 24.0 if not agua else 48.0
	p.initial_velocity_min = 0.6 if not agua else 1.2; p.initial_velocity_max = 2.2 if not agua else 3.8
	p.gravity = Vector3(0.3, 0.35, -0.6) if not agua else Vector3(0, -9.0, 0)
	p.damping_min = 0.8; p.damping_max = 1.6
	p.scale_min = tam * (0.5 if not agua else 0.2); p.scale_max = tam
	var cs := CurveTexture.new(); var cu := Curve.new()
	cu.add_point(Vector2(0, 0.25)); cu.add_point(Vector2(1, 1.0)); cu.max_value = 1.0; cs.curve = cu
	if not agua:
		p.scale_curve = cs
	var gr := GradientTexture1D.new(); var gd := Gradient.new()
	gd.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.34 if not agua else 0.6), Color(c, 0.0)]); gd.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	gr.gradient = gd
	p.color_ramp = gr
	g.process_material = p
	var q := QuadMesh.new(); q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true; m.roughness = 1.0; m.metallic_specular = 0.0
	var rt := GradientTexture2D.new(); var rg := Gradient.new()
	rg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)]); rg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	rt.gradient = rg; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(1.0, 0.5); rt.width = 64; rt.height = 64
	m.albedo_texture = rt
	m.render_priority = 4                    # depois do mar, que é transparente
	m.proximity_fade_enabled = not agua; m.proximity_fade_distance = 0.4
	q.material = m
	g.draw_pass_1 = q
	add_child(g)
	return g


# ------------------------------------------------------------------ chão

func chao(x: float, z: float) -> float:
	return mar.chao(x, z)


## Aderência e resistência do chão debaixo do jipe.
func _piso() -> Array:
	var s := pos.z - mar.praia_z(pos.x)
	if s < mar.linha_alta - 0.6:
		solo = "molhada"
		return [0.72, 0.35]
	if mundo.relevo != null and mundo.relevo.na_estrada(pos.x, pos.z, 3.2):
		solo = "terra"
		return [0.80, 0.22]
	if s < 40.0:
		solo = "fofa"
		return [0.50, 1.25]
	solo = "grama"
	return [0.62, 0.55]


# ------------------------------------------------------------------ passo

func passo(dt: float) -> void:
	if dt <= 0.0 or (modo == PARADO and vel.length_squared() < 0.0001 and _t > 1.0):
		return
	_t += dt
	if modo == ESTRADA:
		_piloto(dt)
	elif modo == PARADO:
		acelera = 0.0; freio_mao = true
	if fposmod(_t, 0.4) < dt:
		_olha_em_volta()
	pancada = move_toward(pancada, 0.0, dt * 3.0)
	var n := clampi(ceili(dt / 0.0125), 1, 12)
	for i in n:
		_dirige(dt / n)
	_mostra(dt)
	_marcas(dt)
	if motorista != null:
		motorista.update(dt)


func frente() -> Vector2:
	return Vector2(sin(rumo), cos(rumo))


func _dirige(h: float) -> void:
	var f := frente(); var l := Vector2(f.y, -f.x)          # l = esquerda (+X do carro)
	var vf := vel.dot(f); var vl := vel.dot(l)
	var pi := _piso()
	var mu: float = pi[0]
	fundo = maxf(mar.altura_em(pos.x, pos.z) - chao(pos.x, pos.z), 0.0) if pos.z - mar.praia_z(pos.x) < mar.linha_alta + 6.0 else 0.0
	# volante: menos ângulo quanto mais rápido
	var alvo := vira * lerpf(0.60, 0.13, clampf(absf(vf) / 18.0, 0.0, 1.0))
	volante = move_toward(volante, alvo, h * (1.7 if absf(alvo) > absf(volante) else 3.0))
	# motor, freio, resistência do chão e da água, ladeira
	var a := 0.0
	if acelera > 0.0:
		a = acelera * (minf(5.2, 46.0 / maxf(vf, 1.0)) if vf >= -0.3 else 9.0) * clampf(1.2 - vf / 21.0, 0.0, 1.0)
	elif acelera < 0.0:
		a = acelera * (9.0 if vf > 0.4 else 3.0 * clampf(1.0 + vf / 5.5, 0.0, 1.0))
	a = clampf(a, -mu * 9.8, mu * 9.8 * 0.75)
	if fundo > 0.35 and a > 0.0:
		a *= clampf((FUNDO_MAX - fundo) / 0.4, 0.0, 1.0)
	var res: float = float(pi[1]) + 0.010 * vf * vf * 0.35 + fundo * (0.8 + 1.7 * absf(vf)) + (mu * 9.8 * 0.7 if freio_mao else 0.0)
	if acelera == 0.0 and not freio_mao:
		res += 0.9
	a -= 9.8 * sin(_arf) * (0.0 if freio_mao and absf(vf) < 0.2 else 1.0)
	vf += a * h
	vf = move_toward(vf, 0.0, res * h)
	# curva: o pneu segura até o limite do chão; passou disso, escorrega
	var g := vf * tan(volante) / EIXOS
	var lim := mu * 9.8 / maxf(absf(vf), 0.5)
	rumo = wrapf(rumo + clampf(g, -lim, lim) * h, -PI, PI)
	var solta := freio_mao and absf(vf) > 3.0
	vl = move_toward(vl * exp(-h * (2.0 if solta else 7.5) * mu), 0.0, mu * (2.0 if solta else 6.0) * h)
	f = frente(); l = Vector2(f.y, -f.x)
	var antes := vel
	vel = f * vf + l * vl
	pos.x += vel.x * h; pos.z += vel.y * h
	_limites(h)
	_bate()
	_anda += vf * h
	_gira += vf * h / RAIO
	_giro = lerpf(_giro, 0.62 + clampf(absf(vf) * [0.22, 0.13, 0.085, 0.066][clampi(int(absf(vf) / 4.2), 0, 3)], 0.0, 1.1) + maxf(acelera, 0.0) * 0.14, 1.0 - exp(-h * 7.0))
	var ac := (vel - antes) / h
	_suspende(h, clampf(ac.dot(f), -10.0, 8.0), clampf(g * vf, -8.0, 8.0))


## Cada roda empurra o corpo com mola e amortecedor. Só empurra: no salto ela fica pendurada.
func _suspende(h: float, af: float, al: float) -> void:
	var f := frente(); var l := Vector2(f.y, -f.x)
	var fy := 0.0; var tp := 0.0; var tr := 0.0
	var pre := MASSA * 9.8 / (4.0 * MOLA)
	for i in 4:
		var w: Vector2 = RODAS[i]
		var q := Vector2(pos.x, pos.z) + l * w.x + f * w.y
		# o pneu é redondo: passa por cima do relevo miúdo
		var y := (chao(q.x, q.y) * 2.0 + chao(q.x + f.x * 0.2, q.y + f.y * 0.2) + chao(q.x - f.x * 0.2, q.y - f.y * 0.2)) * 0.25
		var cy := pos.y + sin(_arf) * w.y + sin(_rol) * w.x
		var cv := _vy + _varf * w.y + _vrol * w.x
		var x := y - cy + pre
		var fo := maxf(x * MOLA - cv * AMORT, 0.0) if x > 0.0 else 0.0
		if x > pre + 0.14:                       # batente
			fo += (x - pre - 0.14) * MOLA * 6.0
		fy += fo; tp += fo * w.y; tr += fo * w.x
	_vy += (fy / MASSA - 9.8) * h
	_varf += (tp + MASSA * af * 0.55) / 1900.0 * h
	_vrol += (tr - MASSA * al * 0.42) / 720.0 * h
	_vy = clampf(_vy, -9.0, 6.0)
	pos.y += _vy * h
	_arf = clampf(_arf + _varf * h, -0.75, 0.75); _rol = clampf(_rol + _vrol * h, -0.6, 0.6)
	var c := chao(pos.x, pos.z)
	if pos.y < c - 0.30:
		pos.y = c - 0.30; _vy = maxf(_vy, 0.0)


## Fim do mapa de perto e água funda.
func _limites(_h: float) -> void:
	var ant := Vector2(pos.x, pos.z)
	pos.x = clampf(pos.x, -395.0, 395.0)
	pos.z = minf(pos.z, 585.0)
	if mar.altura_em(pos.x, pos.z) - chao(pos.x, pos.z) > FUNDO_MAX and vel.y < 0.0 or pos.z < mar.praia_z(pos.x) - 9.0:
		pos.z = maxf(pos.z, mar.praia_z(pos.x) - 9.0)
		vel.y = maxf(vel.y, 0.0); vel *= 0.9
	if ant != Vector2(pos.x, pos.z):
		vel *= 0.8


func _olha_em_volta() -> void:
	_perto.clear()
	var cen := mundo.cenario
	for o: Vector3 in cen.postes:
		if absf(o.x - pos.x) < 26.0 and absf(o.y - pos.z) < 26.0:
			_perto.append(Vector3(o.x, o.y, 0.12 if o.z < 2.0 else 1.5))
	for o: Vector3 in cen.troncos:
		if absf(o.x - pos.x) < 26.0 and absf(o.y - pos.z) < 26.0:
			_perto.append(o)


func _bate() -> void:
	var f := frente()
	for k: float in [1.15, 0.0, -1.15]:
		var c := Vector2(pos.x, pos.z) + f * k
		var r := 0.92
		for o in _perto:
			_separa(c, Vector2(o.x, o.y), r + o.z)
		for j in mundo.cenario.jipes:
			if j != self:
				for q: float in [1.1, 0.0, -1.1]:
					_separa(c, Vector2(j.pos.x, j.pos.z) + j.frente() * q, r * 2.0)
		if mundo.cenario.vivos != null:
			for p in mundo.cenario.vivos.gente:
				if p.alto == 0.0:
					_separa(c, p.p, r + 0.3)
		for s: Array in mundo.cenario.solidos:
			var d := c - Vector2(s[0], s[1])
			if d.length_squared() > 150.0:
				continue
			d = d.rotated(float(s[4]))              # rotação Y do nó = giro contrário no plano (x, z)
			var m := Vector2(clampf(d.x, -float(s[2]), float(s[2])), clampf(d.y, -float(s[3]), float(s[3])))
			if m == d:                              # entrou: sai pelo lado mais perto
				var fx := float(s[2]) - absf(d.x); var fz := float(s[3]) - absf(d.y)
				m = Vector2(signf(d.x) * float(s[2]), d.y) if fx < fz else Vector2(d.x, signf(d.y) * float(s[3]))
				_empurra((m - d).normalized().rotated(-float(s[4])), (m - d).length() + r)
			elif m.distance_to(d) < r:
				_empurra((d - m).normalized().rotated(-float(s[4])), r - m.distance_to(d))


func _separa(c: Vector2, o: Vector2, r: float) -> void:
	var d := c - o; var L := d.length()
	if L < r:
		_empurra(d / L if L > 0.001 else -frente(), r - L)


func _empurra(n: Vector2, q: float) -> void:
	pos.x += n.x * q; pos.z += n.y * q
	var v := vel.dot(n)
	if v < 0.0:
		if -v > 1.5 and pancada < 0.05:
			pancada = clampf(-v / 9.0, 0.15, 1.0)
		vel -= n * v * 1.15


# ------------------------------------------------------------------ sozinho na estrada

## Vai e volta pela estrada, para se há alguém na frente e dá ré se ficar preso.
func _piloto(dt: float) -> void:
	var rel := mundo.relevo
	freio_mao = false
	if pos.x * sentido > Relevo.ESTRADA_X - 9.0:
		sentido = -sentido
	var x := pos.x + sentido * 7.5
	var alvo := Vector2(x, mar.praia_z(x) + rel.estrada_r) - Vector2(pos.x, pos.z)
	var e := wrapf(atan2(alvo.x, alvo.y) - rumo, -PI, PI)
	var vf := vel.dot(frente())
	var quer := lerpf(6.4, 2.2, clampf(absf(e) / 0.7, 0.0, 1.0))
	if _livre_ate() < 9.0:
		quer = 0.0
	if _re > 0.0:
		_re -= dt
		acelera = -0.6; vira = -signf(e)
		return
	vira = clampf(e * 1.8, -1.0, 1.0)
	acelera = clampf((quer - vf) * 0.6, -1.0, 0.7)
	_presa = _presa + dt if quer > 1.0 and absf(vf) < 0.3 else 0.0
	if _presa > 2.5:
		_presa = 0.0; _re = 2.2


## Distância livre à frente, contando gente, o jogador a pé e outros jipes.
func _livre_ate() -> float:
	var f := frente(); var l := Vector2(f.y, -f.x); var m := 99.0
	var ve: Array[Vector2] = []
	if mundo.cenario.vivos != null:
		for p in mundo.cenario.vivos.gente:
			ve.append(p.p)
	for j in mundo.cenario.jipes:
		if j != self:
			ve.append(Vector2(j.pos.x, j.pos.z))
	ve.append_array(mundo.a_pe)
	for q in ve:
		var d := q - Vector2(pos.x, pos.z)
		if absf(d.dot(l)) < 1.9 and d.dot(f) > 0.0:
			m = minf(m, d.dot(f))
	return m


# ------------------------------------------------------------------ o que se vê e se ouve

func _mostra(dt: float) -> void:
	var b := Basis(Vector3.UP, rumo) * Basis(Vector3.RIGHT, -_arf) * Basis(Vector3.BACK, _rol)
	global_transform = Transform3D(b, pos)
	for i in 4:
		var w: Vector2 = RODAS[i]
		var q := global_transform * Vector3(w.x, 0, w.y)
		var c := clampf(chao(q.x, q.z) - q.y, -0.16, 0.14)
		var gi := Basis(Vector3.UP, volante if i < 2 else 0.0) * Basis(Vector3.RIGHT, _gira)
		if w.x < 0.0:
			gi = gi * Basis(Vector3.UP, PI)
		_nos[i].transform = Transform3D(gi, Vector3(w.x, RAIO + c - (0.035 if solo == "fofa" else 0.012), w.y))
	if dt <= 0.0:
		return
	var v := vel.length()
	var ligado := modo != PARADO
	_freio.emission_energy_multiplier = 3.0 if ligado and (acelera < -0.05 and vel.dot(frente()) > 0.3 or freio_mao) else (0.6 if ligado and mundo.dia < 0.5 else 0.0)
	_farol.emission_energy_multiplier = 4.0 if ligado and mundo.dia < 0.6 else 0.0
	_luz.visible = ligado and mundo.dia < 0.6
	var seco: bool = solo != "molhada" and mundo.cond.get("chuva", 0.0) < 0.3
	for g in _po:
		g.emitting = seco and v > 2.2 and pos.y < chao(pos.x, pos.z) + 0.4
		g.amount_ratio = clampf(v / 12.0, 0.15, 1.0) * (0.45 if solo == "grama" else 1.0)
	_respinga.emitting = fundo > 0.04 and v > 1.0
	_respinga.amount_ratio = clampf(v / 7.0, 0.1, 1.0)
	if fundo > 0.02 and v > 0.4 and mar.varrido != null and mar.varrido.ligado and mar.varrido.corpos.size() < 7:
		mar.varrido.corpos.append(Vector4(pos.x + sin(rumo) * 1.2, pos.z + cos(rumo) * 1.2, vel.x * 1.4, vel.y * 1.4))
	if ligado != _som.playing and _som.is_inside_tree():
		_som.playing = ligado
	_som.pitch_scale = clampf(_giro, 0.4, 2.2) * clampf(Engine.time_scale, 0.4, 1.0)
	_som.volume_db = -13.0 + 7.0 * maxf(acelera, 0.0) + minf(v, 14.0) * 0.25


## Trilho na areia e grama amassada.
func _marcas(_dt: float) -> void:
	for w: Vector2 in [RODAS[0], RODAS[1]]:
		var q := transform * Vector3(w.x, 0, w.y * 0.2)
		mundo.pisam.append(Vector4(q.x, q.z, 1.15, 0.9))
	var ar := mundo.areia
	if ar == null or not ar.ligado or absf(_anda) < 0.24:
		return
	var passo_ := _anda
	_anda = 0.0
	if pos.z - mar.praia_z(pos.x) > 45.0 or Vector2(pos.x, pos.z).distance_to(ar.centro) > 12.0 or fundo > 0.05:
		return
	for i in 4:
		var w: Vector2 = RODAS[i]
		var q := transform * Vector3(w.x, 0, w.y)
		ar.rodar(q, rumo + (volante if i < 2 else 0.0), 0.105, maxf(absf(passo_) * 0.75, 0.2), 0.045 if solo == "fofa" else 0.020, fposmod(_gira * RAIO, 0.5))


## Põe alguém no banco: corpo pronto com o animador do jogo.
func sentar(no: Node3D, an: HumanAnimator) -> void:
	if no.get_parent() != null:
		no.get_parent().remove_child(no)
	add_child(no)
	no.transform = Transform3D(Basis.IDENTITY, BANCO)
	an.seat_h = ASSENTO
	an.speed = 0.0
	an.snap_pose("dirigir")
	motorista = an


## Lugar livre ao lado da porta do motorista.
func porta() -> Vector3:
	for s: float in [1.75, -1.75]:
		var q := transform * Vector3(s, 0, 0.1)
		if chao(q.x, q.z) > mar.altura_em(q.x, q.z) - 0.4:
			return q
	return transform * Vector3(1.75, 0, 0.1)
