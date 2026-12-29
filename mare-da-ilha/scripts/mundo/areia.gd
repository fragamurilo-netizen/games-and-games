class_name Areia
extends Node3D
## Areia que cede (assets/shaders/areia.glsl): mapa de 20 m com 2 cm por célula em volta de quem anda.
## O pé afunda com calcanhar, arco e dedos, a areia deslocada sobe na borda, o monte escorrega até o
## repouso (seca ~32 graus; molhada segura quase a pino) e a água que sobe apaga tudo.
## Também gera o relevo que se repete pela praia: montes, pegadas velhas e marolinha de vento.

const T := 1024
const CEL := 0.02
const RT := 1024                       # relevo que se repete
const TILE := 25.6

var centro := Vector2.ZERO
var mundo: Mundo
var ligado := false
var relevo_tex: Texture2D
var tex: Texture2DRD
var malha: MeshInstance3D
var mat: ShaderMaterial
var _rd: RenderingDevice
var _sh: RID
var _pipe: RID
var _sets: Array[RID] = []
var _imgs: Array[RID] = []
var _livres: Array[RID] = []
var _buf: RID
var _buf_costa: RID
var _qual := 0
var _fila: Array[PackedFloat32Array] = []
var _acorda := 0                       # quadros em que a areia ainda escorrega
var _t := 0.0
var _agua: Varrido
var _am: RID
var _rel_rd: RID


## Só o relevo: precisa existir antes da água, que corre por cima dele.
func gerar_relevo(m: Mundo) -> void:
	mundo = m
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var f: RDShaderFile = load("res://assets/shaders/areia.glsl")
	_sh = _rd.shader_create_from_spirv(f.get_spirv())
	_pipe = _rd.compute_pipeline_create(_sh)
	_rel_rd = _img(RT, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	for k in 2:
		_imgs.append(_img(T, RenderingDevice.DATA_FORMAT_R32_SFLOAT))
		_rd.texture_clear(_imgs[k], Color(0, 0, 0, 0), 0, 1, 0, 1)
	_buf = _rd.storage_buffer_create(64 * 16)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_am = _rd.sampler_create(ss)
	_livres.append_array([_pipe, _sh, _rel_rd, _imgs[0], _imgs[1], _buf, _am])
	_monta_sets(_rel_rd, _rel_rd, _buf)
	_roda([[0, 0, Vector2i.ZERO, RT]])
	var im := Image.create_from_data(RT, RT, false, Image.FORMAT_RGBAH, _rd.texture_get_data(_rel_rd, 0))
	mundo.mar.areia_relevo = _so_altura(im)
	im.generate_mipmaps()
	relevo_tex = ImageTexture.create_from_image(im)


## O que a física precisa: areia fofa e batida, lado a lado.
func _so_altura(im: Image) -> PackedFloat32Array:
	var d := im.duplicate() as Image
	d.convert(Image.FORMAT_RGF)
	return d.get_data().to_float32_array()


func _img(n: int, fmt: int) -> RID:
	var f := RDTextureFormat.new()
	f.width = n; f.height = n
	f.format = fmt as RenderingDevice.DataFormat
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return _rd.texture_create(f, RDTextureView.new())


func _monta_sets(p: RID, q: RID, costa: RID) -> void:
	for s in _sets:
		if _rd.uniform_set_is_valid(s):
			_rd.free_rid(s)
	_sets.clear()
	var sb := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	var st := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	# o relevo sai do conjunto depois de gerado (não se lê e escreve a mesma imagem)
	for k in 2:
		_sets.append(_rd.uniform_set_create([Varrido._u(0, [_rel_rd]), Varrido._u(1, [_imgs[k]]), Varrido._u(2, [_imgs[1 - k]]),
			Varrido._u(3, [costa], sb), Varrido._u(4, [_buf], sb), Varrido._u(5, [_am, p], st), Varrido._u(6, [_am, q], st)], _sh, 0))


func montar(m: Mundo) -> void:
	mundo = m
	if _rd == null or m.mar.aberto:
		return
	_agua = m.mar.varrido
	var c := _agua.costa_num()
	_buf_costa = _rd.storage_buffer_create(c.size(), c)
	_livres.append(_buf_costa)
	_monta_sets(_agua.rd_p, _agua.rd_q, _buf_costa)
	tex = Texture2DRD.new()
	tex.texture_rd_rid = _imgs[0]
	ligado = true
	_envia()


func _envia() -> void:
	tex.texture_rd_rid = _imgs[_qual]
	for a: ShaderMaterial in [mundo.fundo_mat, mat]:
		if a != null:
			a.set_shader_parameter("marca", tex)
			a.set_shader_parameter("marca_area", Vector4(centro.x, centro.y, 1.0 / (T * CEL), 1.0))


func _roda(tarefas: Array) -> void:
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe)
	for q: Array in tarefas:
		var pc := PackedByteArray(); pc.resize(64)
		pc.encode_s32(0, q[0]); pc.encode_s32(4, q[1])
		pc.encode_s32(8, (q[2] as Vector2i).x); pc.encode_s32(12, (q[2] as Vector2i).y)
		pc.encode_float(16, centro.x); pc.encode_float(20, centro.y); pc.encode_float(24, CEL); pc.encode_float(28, _t)
		if _agua != null:
			var fx := _agua.faixa()
			pc.encode_float(32, _agua.mar.x0); pc.encode_float(36, _agua.mar.dx); pc.encode_float(40, fx.x); pc.encode_float(44, fx.y)
			pc.encode_float(48, fx.z); pc.encode_float(52, fx.w); pc.encode_float(56, 1.0 if _agua.ligado else 0.0)
		_rd.compute_list_bind_uniform_set(cl, _sets[_qual], 0)
		_rd.compute_list_set_push_constant(cl, pc, 64)
		_rd.compute_list_dispatch(cl, int(q[3]) / 8, int(q[3]) / 8, 1)
		_rd.compute_list_add_barrier(cl)
		if q[0] != 0:
			_qual = 1 - _qual
	_rd.compute_list_end()


## Recentra quando quem anda chega perto da borda (as marcas que saem se perdem).
func seguir(p: Vector3) -> void:
	if not ligado:
		return
	var q := Vector2(p.x, p.z)
	if (q - centro).length() < T * CEL * 0.22:
		return
	var novo := (q / 0.16).round() * 0.16
	var d := ((novo - centro) / CEL).round()
	centro = novo
	_roda([[1, 0, Vector2i(d), T]])
	_envia()


## Pisa: rumo `ang` (rad, 0 = +Z), pé esquerdo ou direito, tamanho em metros e carga (1 = andando).
func pisar(p: Vector3, ang: float, esquerdo: bool, meia_larg := 0.048, meio_comp := 0.128, carga := 1.0) -> void:
	if not ligado or _fila.size() >= 30:
		return
	var s := p.z - mundo.mar.praia_z(p.x)
	var umida := smoothstep(mundo.mar.linha_alta + 0.6, mundo.mar.linha_alta - 1.2, s)
	var fundo := lerpf(0.056, 0.025, umida) * clampf(carga, 0.3, 1.8)
	_fila.append(PackedFloat32Array([p.x, p.z, ang, 1.0 if esquerdo else -1.0, meia_larg * lerpf(1.25, 1.06, umida), meio_comp, fundo, 0.0]))


## Marca comprida: rabeta arrastada, joelho, mão.
func riscar(p: Vector3, ang: float, a: float, b: float, fundo: float) -> void:
	if ligado and _fila.size() < 30:
		_fila.append(PackedFloat32Array([p.x, p.z, ang, 1.0, a, b, fundo, 1.0]))


## Pneu: trilho com desenho de cravo. fase = quanto a roda já andou, para os cravos emendarem.
func rodar(p: Vector3, ang: float, meia_larg: float, meio_comp: float, fundo: float, fase: float) -> void:
	if ligado and _fila.size() < 30:
		_fila.append(PackedFloat32Array([p.x, p.z, ang, fase, meia_larg, minf(meio_comp, 0.46), fundo, 2.0]))


func _process(delta: float) -> void:
	if not ligado:
		return
	_t += delta
	var tar: Array = []
	if not _fila.is_empty():
		var b := PackedFloat32Array()
		for f in _fila:
			b.append_array(f)
		var n := _fila.size()
		_fila.clear()
		var by := b.to_byte_array()
		_rd.buffer_update(_buf, 0, by.size(), by)
		tar.append([2, n, Vector2i.ZERO, T])
		_acorda = 10
	if _acorda > 0 or _t > 0.2:
		_acorda = maxi(_acorda - 1, 0)
		tar.append([3, 0, Vector2i.ZERO, T])
	if tar.is_empty():
		return
	_roda(tar)
	if int((tar[-1] as Array)[0]) == 3:
		_t = 0.0
	_envia()


func _exit_tree() -> void:
	if tex != null:
		tex.texture_rd_rid = RID()
	if _rd == null:
		return
	for s in _sets:
		if _rd.uniform_set_is_valid(s):
			_rd.free_rid(s)
	for r in _livres:
		_rd.free_rid(r)
	_livres.clear(); ligado = false
