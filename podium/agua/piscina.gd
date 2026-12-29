class_name AguaPiscina
extends MeshInstance3D
## Piscina com ondinhas simuladas na placa de vídeo: cada nadador abre esteira, a raia segura a onda,
## a borda devolve parte dela e a espuma fica onde o pé bateu.
##
##   var ag := AguaPiscina.nova(self, Vector2(50, 25), Vector3(0, -0.12, 0), {"sol": sol, "raias": [-10.0, -7.5]})
##   ag.nadador(pos, vel)            # todo quadro, para cada um que está na superfície
##   ag.bate(pos, 1.0)               # mergulho, virada, chegada
##   ag.olhar(camera, environment)   # todo quadro, se a câmera pode entrar na água

const MAX_FONTES := 96
const MAX_ANEIS := 24
var _aneis := PackedVector4Array()
var _cursor := 0
var _ativos := 0
var _ultimo := -INF
var _alterou := false
var _analitica := false
const CEL := 0.06
const PASSO := 1.0 / 120.0

var mat: ShaderMaterial
var t := 0.0
var tam := Vector2(50, 25)
var centro := Vector3.ZERO
var sol: DirectionalLight3D = null
var ceu := Color(0.45, 0.55, 0.65)      ## cor linear da luz que vem de cima e em volta
var forca_sol := 0.385                  ## quanto da energia da luz entra na água
var onda_vel := 1.25                    ## m/s das ondinhas
var amortece := 0.9                     ## 1/s
var espuma_dura := 1.5                  ## segundos
var borda := 0.10                       ## 0 devolve tudo, 1 engole tudo (calha)
var respingos := true
var sozinha := true                     ## false: quem usa chama avancar(dt)

var _grade := Vector2i.ZERO
var _fontes := PackedFloat32Array()
var _n := 0
var _passos: Array = []                 # fontes de curta duração: [x, z, raio, empurrão, espuma, bolha, resta]
var _resto := 0.0
var _vez := 0
var _raias := PackedFloat32Array()
var _rd: RenderingDevice
var _sh: RID
var _pipe: RID
var _tx: Array[RID] = []
var _set_le: Array[RID] = []
var _set_es: Array[RID] = []
var _set_b: RID
var _buf_f: RID
var _buf_r: RID
var _t2d: Array[Texture2DRD] = []
var _jatos: Array[GPUParticles3D] = []
var _jato := 0
var _gotas_mat: ShaderMaterial
var _sub := false
var _guarda := {}


static func nova(pai: Node3D, tamanho: Vector2, pos: Vector3, o := {}) -> AguaPiscina:
	var a := AguaPiscina.new()
	a.tam = tamanho
	a.position = pos
	a.sol = o.get("sol")
	a.ceu = o.get("ceu", a.ceu)
	a.respingos = bool(o.get("respingos", true))
	for z: float in o.get("raias", []):
		a._raias.append(z - pos.z + ceili(tamanho.y / CEL) * CEL * 0.5)
	pai.add_child(a)
	a._monta(o)
	return a


func _monta(o: Dictionary) -> void:
	var pm := PlaneMesh.new()
	pm.size = tam
	var malha_cel := float(o.get("malha", 0.14))
	pm.subdivide_width = clampi(int(tam.x / malha_cel), 1, 500)
	pm.subdivide_depth = clampi(int(tam.y / malha_cel), 1, 500)
	mesh = pm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.0
	mat = ShaderMaterial.new()
	mat.shader = load("res://agua/shaders/piscina.gdshader")
	for n: String in ["marola", "espuma", "ruido"]:
		mat.set_shader_parameter(n, AguaTexturas.mar(n))
	mat.set_shader_parameter("rolo_t", AguaTexturas.mar("rolo"))
	mat.set_shader_parameter("mexida", float(o.get("mexida", 0.35)))
	for k: String in ["absorve", "espalha", "causticas"]:
		if o.has(k):
			mat.set_shader_parameter(k, o[k])
	material_override = mat
	centro = Mount.world(self).origin
	_grade = Vector2i(ceili(tam.x / CEL), ceili(tam.y / CEL))
	mat.set_shader_parameter("area", Vector4(centro.x, centro.z, _grade.x * CEL, _grade.y * CEL))
	mat.set_shader_parameter("cel", CEL)
	mat.set_shader_parameter("nivel", centro.y)
	_fontes.resize(MAX_FONTES * 8)
	for i in 2:
		_t2d.append(Texture2DRD.new())
	var vazio := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBAH))
	mat.set_shader_parameter("ondinhas", vazio)
	_analitica = RenderingServer.get_rendering_device() == null
	if _analitica:
		_aneis.resize(MAX_ANEIS)
	else:
		RenderingServer.call_on_render_thread(_gpu_monta)
	if respingos:
		_gotas()
	luz()


# ------------------------------------------------------------------ uso

## Quem nada na superfície. `forca` 1 = ritmo de prova; `pes` = distância do centro do corpo aos pés.
func nadador(pos: Vector3, vel: Vector3, forca := 1.0, pes := 1.0) -> void:
	var v := Vector2(vel.x, vel.z)
	var rap := v.length()
	var d := v / maxf(rap, 0.01)
	var k := clampf(rap / 2.0, 0.0, 1.3) * forca
	var c := Vector2(pos.x, pos.z)
	fonte(c + d * 0.85, 0.26, 0.42 * k, 0.5 * k, 0.4 * k)                       # onda de proa
	fonte(c - d * 0.10, 0.34, -0.36 * k, 0.0, 0.3 * k)                          # cava ao longo do tronco
	if pes <= 0.0:
		return # Pernadas fornecidas pelos ossos de cada pé.
	var tr := t * TAU * 2.6
	var lado := Vector2(-d.y, d.x) * 0.11 * signf(sin(tr))
	fonte(c - d * pes + lado, 0.20, 1.1 * k * absf(sin(tr)), 6.5 * k, 5.0 * k)     # pernada
	fonte(c - d * (pes + 0.45), 0.30, 0.0, 1.6 * k, 2.6 * k)


## A saída submersa empurra água antes de a cabeça romper a superfície.
## A profundidade alarga e atenua a esteira. A espuma só nasce na subida.
func submerged(hip: Vector3, velocity: Vector3, kick: float, dt: float) -> void:
	if not hip.is_finite() or not velocity.is_finite() or dt <= 0.0:
		return
	var direction := Vector2(velocity.x, velocity.z)
	var speed := direction.length()
	var depth := maxf(0.0, centro.y - hip.y)
	if speed < 0.08 or depth >= 1.8:
		return
	direction /= speed
	var gain := minf(1.6, speed * 0.48) * exp(-1.96 * depth)
	var surface := 1.0 - smoothstep(0.12, 0.48, depth)
	var head := Vector2(hip.x, hip.z) + direction * 0.72
	var foot := Vector2(hip.x, hip.z) - direction * 0.91
	var energy := gain * (0.27 + 0.73 * clampf(kick, 0.0, 1.0))
	if _analitica:
		if fmod(t, 0.17) < dt:
			_anel(Vector3(foot.x, centro.y, foot.y), 0.21 * energy)
		return
	fonte(head, 0.26 + 0.24 * depth, 0.30 * gain, 0.38 * gain * surface, 0.83 * gain)
	fonte(foot, 0.22 + 0.17 * depth, -0.23 * energy, 1.6 * energy * surface, 4.5 * energy)


## O ponto pode atravessar a lâmina entre dois quadros. Interpola o
## instante de entrada para o jato não nascer já atrás do nadador.
## Retorna a intensidade de espuma junto ao pé, para o spray contínuo.
func contato(antes: Vector3, agora: Vector3, dt: float, mao: bool) -> float:
	if dt <= 0.0 or not antes.is_finite() or not agora.is_finite():
		return 0.0
	var desloc := agora - antes
	if desloc.length() > minf(0.95, dt * 18.0 + 0.02):
		return 0.0
	var vel := desloc / dt
	var h := agora.y - centro.y
	var fundo := 0.5 if mao else 0.34
	if antes.y > centro.y and h <= 0.0 and vel.y < -0.18:
		var ponto := antes.lerp(agora, (centro.y - antes.y) / desloc.y)
		var forca := clampf((-vel.y + 0.13*vel.length()) / 3.85, 0.11, 1.55)
		if mao:
			bracada(ponto, forca, vel)
		else:
			_passos.append([ponto.x,ponto.z,0.16,-0.57*forca,5.2*forca,6.1*forca,0.075])
			_anel(ponto, 0.31 * forca)
	if h > 0.024 or h < -fundo:
		return 0.0
	var sub := 1.0 - smoothstep(0.0, fundo, -h)
	var contato_k := 1.0 - smoothstep(-0.025, 0.024, h)
	var energia := clampf(vel.length()/3.3, 0.0, 1.4) * contato_k
	var impulso := clampf(vel.y * 0.21, -0.95, 0.95) * sub * contato_k
	fonte(Vector2(agora.x, agora.z), 0.13 if mao else 0.19, impulso,
		energia*sub*(2.4 if mao else 5.5), energia*(1.6+sub*3.3))
	return energia*sub


## Mão entrando na água.
func bracada(pos: Vector3, forca := 1.0, vel := Vector3.ZERO) -> void:
	_passos.append([pos.x, pos.z, 0.15, -0.9 * forca, 6.0 * forca, 6.0 * forca, 0.10])
	_espirra(pos, 0.35 * forca, 0.10, vel)


## Batida forte: saída do bloco, salto ornamental, virada, soco na água. `forca` 0,2 a 3.
func bate(pos: Vector3, forca := 1.0, raio := 0.40) -> void:
	_passos.append([pos.x, pos.z, raio, -2.2 * forca, 7.0 * forca, 8.0 * forca, 0.12])
	_passos.append([pos.x, pos.z, raio * 0.55, 1.6 * forca, 6.0 * forca, 4.0 * forca, 0.22])
	_espirra(pos, forca, raio)


## Fonte crua, vale por um quadro: raio em metros, empurrão em m/s, espuma e bolha por segundo.
func fonte(p: Vector2, raio: float, empurra: float, espuma := 0.0, bolha := 0.0) -> void:
	if _n >= MAX_FONTES:
		return
	var i := _n * 8
	# O arredondamento da malha pode acrescentar parte de uma célula.
	# Alinhar o centro da fonte com as coordenadas de uv_de no material.
	_fontes[i] = p.x - centro.x + _grade.x * CEL * 0.5
	_fontes[i + 1] = p.y - centro.z + _grade.y * CEL * 0.5
	_fontes[i + 2] = raio; _fontes[i + 3] = empurra
	_fontes[i + 4] = espuma; _fontes[i + 5] = bolha
	_n += 1


## Copia direção e cor da luz. Chamar de novo se a luz mudar.
func luz() -> void:
	var dir := Vector3(0.25, 0.9, 0.3).normalized()
	var cor := Color(1, 1, 1)
	if sol != null:
		dir = Mount.world(sol).basis.z
		cor = sol.light_color.srgb_to_linear() * sol.light_energy * forca_sol
	mat.set_shader_parameter("sol_dir", dir)
	mat.set_shader_parameter("sol_cor", Vector3(cor.r, cor.g, cor.b))
	mat.set_shader_parameter("ceu_cor", Vector3(ceu.r, ceu.g, ceu.b))
	if _gotas_mat != null:
		_gotas_mat.set_shader_parameter("sol_dir", dir)
		_gotas_mat.set_shader_parameter("sol_cor", Vector3(cor.r, cor.g, cor.b))
		_gotas_mat.set_shader_parameter("ceu_cor", Vector3(ceu.r, ceu.g, ceu.b))


## Troca para a vista de baixo d'água quando a câmera passa da superfície, e volta ao sair.
func olhar(cam: Camera3D, env: Environment) -> bool:
	var p := cam.global_position
	var sub := p.y < centro.y - 0.02 and absf(p.x - centro.x) < tam.x * 0.5 and absf(p.z - centro.z) < tam.y * 0.5
	if sub == _sub:
		return sub
	_sub = sub
	mat.set_shader_parameter("submersa", 1.0 if sub else 0.0)
	if env == null:
		return sub
	const CH := ["fog_enabled", "fog_mode", "fog_density", "fog_light_color", "fog_light_energy", "fog_sun_scatter", "fog_aerial_perspective", "fog_sky_affect", "fog_height_density"]
	if sub:
		for k: String in CH:
			_guarda[k] = env.get(k)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = 0.045
		env.fog_light_color = Color(0.16, 0.52, 0.70)
		env.fog_light_energy = 0.75
		env.fog_sun_scatter = 0.0
		env.fog_aerial_perspective = 0.0
		env.fog_sky_affect = 0.6
		env.fog_height_density = 0.0
	else:
		for k: String in _guarda:
			env.set(k, _guarda[k])
	return sub


func _process(dt: float) -> void:
	if sozinha:
		avancar(dt)


## Anda o tempo da água. Com `sozinha = false` dá para usar o relógio da prova (replay, câmera lenta).
func avancar(dt: float) -> void:
	if dt <= 0.0:
		return
	t += dt
	mat.set_shader_parameter("t", t)
	if _analitica:
		if _ativos > 0 and t - _ultimo > 1.3:
			_ativos = 0
			_cursor = 0
			mat.set_shader_parameter("n_aneis", 0)
		elif _alterou:
			mat.set_shader_parameter("velocidade", onda_vel)
			mat.set_shader_parameter("aneis", _aneis)
			mat.set_shader_parameter("n_aneis", _ativos)
		_alterou = false
		_n = 0
		_passos.clear()
		return
	var vivos: Array = []
	for p: Array in _passos:
		fonte(Vector2(p[0], p[1]), p[2], p[3], p[4], p[5])
		p[6] = float(p[6]) - dt
		if float(p[6]) > 0.0:
			vivos.append(p)
	_passos = vivos
	_resto += minf(dt, 0.05)
	var n := int(_resto / PASSO)
	_resto -= n * PASSO
	if n > 0:
		RenderingServer.call_on_render_thread(_gpu_passo.bind(_fontes.slice(0, maxi(_n, 1) * 8).to_byte_array(), _n, n))
		_n = 0
	elif _n > MAX_FONTES / 2:
		_n = 0


# ------------------------------------------------------------------ respingo

func _gotas() -> void:
	_gotas_mat = ShaderMaterial.new()
	_gotas_mat.shader = load("res://agua/shaders/gotas.gdshader")
	_gotas_mat.set_shader_parameter("atlas", AguaTexturas.mar("respingo"))
	for i in 14:
		var p := GPUParticles3D.new()
		p.emitting = false; p.one_shot = true; p.explosiveness = 0.86
		p.amount = 220; p.lifetime = 0.95; p.fixed_fps = 0; p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 8, 10))
		var pm := ShaderMaterial.new()
		pm.shader = load("res://agua/shaders/gotas_proc.gdshader")
		p.process_material = pm
		var q := QuadMesh.new()
		q.material = _gotas_mat
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.top_level = true
		add_child(p)
		_jatos.append(p)


## No renderizador de compatibilidade não há compute. O lote circular
## só sobe para a GPU quando uma batida realmente acontece.
func _anel(pos: Vector3, forca: float) -> void:
	if not _analitica:
		return
	_aneis[_cursor] = Vector4(pos.x, pos.z, t, forca)
	_cursor = (_cursor + 1) % MAX_ANEIS
	_ativos = mini(_ativos + 1, MAX_ANEIS)
	_ultimo = t
	_alterou = true


func _espirra(pos: Vector3, forca: float, raio: float, vel := Vector3.ZERO) -> void:
	_anel(pos,forca)
	if _jatos.is_empty():
		return
	var p := _jatos[_jato]
	_jato = (_jato + 1) % _jatos.size()
	p.global_position = Vector3(pos.x, centro.y + 0.02, pos.z)
	p.amount_ratio = clampf(0.25 + forca * 0.5, 0.1, 1.0)
	var pm := p.process_material as ShaderMaterial
	pm.set_shader_parameter("forca", forca)
	pm.set_shader_parameter("deriva", Vector3(vel.x, 0, vel.z).limit_length(4.2) * 0.43)
	pm.set_shader_parameter("raio", raio)
	pm.set_shader_parameter("nivel", centro.y)
	p.restart()
	p.emitting = true


# ------------------------------------------------------------------ placa de vídeo

func _gpu_monta() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var arq: RDShaderFile = load("res://agua/shaders/ondinhas.glsl")
	_sh = _rd.shader_create_from_spirv(arq.get_spirv())
	_pipe = _rd.compute_pipeline_create(_sh)
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.width = _grade.x; f.height = _grade.y
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	for i in 2:
		_tx.append(_rd.texture_create(f, RDTextureView.new()))
		_rd.texture_clear(_tx[i], Color(0, 0, 0, 0), 0, 1, 0, 1)
	for i in 2:
		_set_le.append(_liga([[RenderingDevice.UNIFORM_TYPE_IMAGE, 0, _tx[i]]], 0))
		_set_es.append(_liga([[RenderingDevice.UNIFORM_TYPE_IMAGE, 0, _tx[1 - i]]], 1))
	_buf_f = _rd.storage_buffer_create(MAX_FONTES * 32)
	var r := _raias.duplicate()
	if r.is_empty():
		r.append(-99.0)
	_buf_r = _rd.storage_buffer_create(r.size() * 4, r.to_byte_array())
	_set_b = _liga([[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, _buf_f], [RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, _buf_r]], 2)
	for i in 2:
		_t2d[i].texture_rd_rid = _tx[i]


func _liga(itens: Array, conj: int) -> RID:
	var us: Array[RDUniform] = []
	for q: Array in itens:
		var u := RDUniform.new()
		u.uniform_type = q[0]; u.binding = q[1]
		u.add_id(q[2])
		us.append(u)
	return _rd.uniform_set_create(us, _sh, conj)


func _gpu_passo(dados: PackedByteArray, nf: int, n: int) -> void:
	if _rd == null or _tx.is_empty():
		return
	_rd.buffer_update(_buf_f, 0, dados.size(), dados)
	var pc := PackedFloat32Array([CEL, PASSO, onda_vel, amortece, espuma_dura, borda, 0, 0]).to_byte_array()
	pc.encode_s32(24, nf); pc.encode_s32(28, _raias.size())
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe)
	for i in n:
		_rd.compute_list_bind_uniform_set(l, _set_le[_vez], 0)
		_rd.compute_list_bind_uniform_set(l, _set_es[_vez], 1)
		_rd.compute_list_bind_uniform_set(l, _set_b, 2)
		_rd.compute_list_set_push_constant(l, pc, 32)
		_rd.compute_list_dispatch(l, ceili(_grade.x / 8.0), ceili(_grade.y / 8.0), 1)
		_rd.compute_list_add_barrier(l)
		_vez = 1 - _vez
	_rd.compute_list_end()
	mat.set_shader_parameter.call_deferred("ondinhas", _t2d[_vez])


func _notification(o_que: int) -> void:
	if o_que != NOTIFICATION_PREDELETE or mat == null:
		return
	mat.set_shader_parameter("ondinhas", null)
	for q in _t2d:
		q.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(_gpu_solta.bind(_rd, _tx.duplicate(), [_buf_f, _buf_r, _sh]))


static func _gpu_solta(rd: RenderingDevice, tx: Array, outros: Array) -> void:
	if rd == null:
		return
	for r: RID in tx + outros:      # os conjuntos e o pipeline caem junto com o que usam
		if r.is_valid():
			rd.free_rid(r)
