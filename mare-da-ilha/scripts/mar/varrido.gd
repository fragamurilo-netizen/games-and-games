class_name Varrido
extends Node
## A água na areia: simulação de água rasa na placa de vídeo (assets/shaders/varrido.glsl) numa faixa
## de 256 x 40 m presa à linha da praia. Entrega dois mapas aos materiais (mar e areia) e um resumo
## por metro quadrado à física do jogo. Sem placa (testes sem tela) fica desligada e o Mar usa a
## conta balística antiga.

const NX := 1024
const NZ := 160
const CEL := 0.25
const S0 := -14.0
const DT := 0.01                      # s por passo: a onda mais rápida anda menos de meia célula
const MAX_PASSOS := 6
const RX := NX / 4
const RZ := NZ / 4

var mar: Mar
var ligado := false
var tex_p: Texture2DRD
var tex_q: Texture2DRD
var x_esq := 0.0
var passos_max := MAX_PASSOS
var corpos: Array[Vector4] = []       # quem empurra a água: x, z, vx, vz (some a cada quadro)
var resumo := PackedFloat32Array()    # fundura, nível, vx, vz por m²
var resumo_x := 0.0
var _rd: RenderingDevice
var _sh: RID
var _pipe: RID
var _amostra: RID
var _livres: Array[RID] = []
var _set0: RID
var _set1: Array[RID] = []
var _buf_costa: RID
var _buf_alt: RID
var _buf_num: RID
var _buf_res: RID
var rd_p: RID
var rd_q: RID
var _qual := 0
var _resta := 0.0
var _t_mar := 0.0
var _conta_b := 0
var _lendo := false
var _ordem := ""
var _t_le := 0.0


func montar(m: Mar, relevo_tex: Texture2D) -> void:
	mar = m
	_rd = RenderingServer.get_rendering_device()
	if _rd == null or mar.aberto:
		return
	var f: RDShaderFile = load("res://assets/shaders/varrido.glsl")
	_sh = _rd.shader_create_from_spirv(f.get_spirv())
	_pipe = _rd.compute_pipeline_create(_sh)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	_amostra = _rd.sampler_create(ss)
	var c := costa_num()
	_buf_costa = _rd.storage_buffer_create(c.size(), c)
	_buf_alt = _rd.storage_buffer_create(2048 * 4)
	_buf_num = _rd.storage_buffer_create(264 + 24)
	_buf_res = _rd.storage_buffer_create(RX * RZ * 16)
	rd_p = _imagem(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, true)
	rd_q = _imagem(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, true)
	var a := [_imagem(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT), _imagem(RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)]
	var b := [_imagem(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT), _imagem(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)]
	var rel := RenderingServer.texture_get_rd_texture(relevo_tex.get_rid())
	_set0 = _rd.uniform_set_create([_u(0, [_buf_costa], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER), _u(1, [_buf_alt], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER),
		_u(2, [_buf_num], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER), _u(3, [_amostra, rel], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE),
		_u(4, [rd_p]), _u(5, [rd_q]), _u(6, [_buf_res], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER)], _sh, 0)
	for k in 2:
		_set1.append(_rd.uniform_set_create([_u(0, [a[k]]), _u(1, [b[k]]), _u(2, [a[1 - k]]), _u(3, [b[1 - k]])], _sh, 1))
	_livres.append_array([_pipe, _sh, _amostra, _buf_costa, _buf_alt, _buf_num, _buf_res, rd_p, rd_q, a[0], a[1], b[0], b[1]])
	tex_p = Texture2DRD.new(); tex_p.texture_rd_rid = rd_p
	tex_q = Texture2DRD.new(); tex_q.texture_rd_rid = rd_q
	ligado = true
	x_esq = _alvo_x()
	_t_mar = mar.t
	_numeros()
	_roda([[0, NX * 2, 0.0, 0.0], [2, 0, 0.0, 0.0]])


static func _u(b: int, ids: Array, tipo := RenderingDevice.UNIFORM_TYPE_IMAGE) -> RDUniform:
	var u := RDUniform.new()
	u.binding = b
	u.uniform_type = tipo
	for i: RID in ids:
		u.add_id(i)
	return u


func _imagem(fmt: int, mostra := false) -> RID:
	var f := RDTextureFormat.new()
	f.width = NX; f.height = NZ
	f.format = fmt as RenderingDevice.DataFormat
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	if mostra:
		f.usage_bits |= RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	return _rd.texture_create(f, RDTextureView.new())


## z da praia, largura até a quebra e recorte por coluna, para os cálculos na placa.
func costa_num() -> PackedByteArray:
	var c := PackedFloat32Array(); c.resize(Mar.N * 4)
	for i in Mar.N:
		c[i * 4] = mar.costa_z[i]
		c[i * 4 + 1] = maxf(mar.costa_z[i] - mar.quebra_z[i], 8.0)
		c[i * 4 + 2] = mar.recorte[i]
	return c.to_byte_array()


func _alvo_x() -> float:
	return (roundf(mar.foco.x / 16.0) * 16.0) - NX * CEL * 0.5


func faixa() -> Vector4:
	return Vector4(x_esq, S0, 1.0 / (NX * CEL), 1.0 / (NZ * CEL))


func _numeros() -> void:
	var q := PackedFloat32Array()
	var ordem := ""
	for k in 4:
		if k < mar.ondas.size() and mar.t - mar.ondas[k].chegada > 0.0:
			q.append_array([mar.ondas[k].zc, 0.0, 1.0, mar.t - mar.ondas[k].chegada])
			ordem += "%d," % mar.ondas[k].id
		else:
			q.append_array([-9999.0, 0.0, 0.0, 0.0])
			ordem += "-,"
	for k in 8:
		if k < corpos.size():
			var c := corpos[k]
			q.append_array([c.x, c.y, c.z, c.w])
		else:
			q.append_array([0.0, 0.0, 0.0, 0.0])
	q.append_array([x_esq, mar.x0, mar.dx, mar.areia_decl, mar.areia_topo, mar.prof_quebra, float(mar.pico.get("plato", 0.5)), mar.mare,
		mar.cb, mar.t, float(mar.mat.get_shader_parameter("chuva")) if mar.mat.get_shader_parameter("chuva") != null else 0.0, mar.linha_alta,
		S0, CEL, 1.0, float(mini(corpos.size(), 8))])
	var w := TAU / 23.0
	q.append_array([0.021, w, 0.035 + 0.012 * mar.altura, 0.0])
	var by := q.to_byte_array()
	_rd.buffer_update(_buf_num, 0, by.size(), by)
	if ordem != _ordem:
		_ordem = ordem
		var h := PackedFloat32Array()
		for k in 4:
			if k < mar.ondas.size() and mar.ondas[k].h.size() == Mar.N:
				h.append_array(mar.ondas[k].h)
			else:
				var z := PackedFloat32Array(); z.resize(Mar.N)
				h.append_array(z)
		var hb := h.to_byte_array()
		_rd.buffer_update(_buf_alt, 0, hb.size(), hb)


## Cada tarefa: [modo, desloca, dt, dt da espuma].
func _roda(tarefas: Array) -> void:
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe)
	_rd.compute_list_bind_uniform_set(cl, _set0, 0)
	for q: Array in tarefas:
		var pc := PackedByteArray(); pc.resize(16)
		pc.encode_s32(0, q[0]); pc.encode_s32(4, q[1]); pc.encode_float(8, q[2]); pc.encode_float(12, q[3])
		_rd.compute_list_bind_uniform_set(cl, _set1[_qual], 1)
		_rd.compute_list_set_push_constant(cl, pc, 16)
		_rd.compute_list_dispatch(cl, NX / 8, NZ / 8, 1)
		_rd.compute_list_add_barrier(cl)
		if q[0] != 2:
			_qual = 1 - _qual
	_rd.compute_list_end()


## Anda junto com o relógio do mar.
func passo() -> void:
	if not ligado:
		return
	var dt := clampf(mar.t - _t_mar, 0.0, 0.5)
	_t_mar = mar.t
	_resta = minf(_resta + dt, DT * (passos_max + 1))
	var n := mini(int(_resta / DT), passos_max)
	_resta -= n * DT
	var tar: Array = []
	var novo := _alvo_x()
	if absf(novo - x_esq) > 24.0:
		tar.append([0, int(roundf((novo - x_esq) / CEL)), 0.0, 0.0])
		x_esq = novo
	if n == 0 and tar.is_empty():
		return
	_numeros()
	corpos.clear()
	for i in n:
		_conta_b += 1
		var b := 0.0
		if _conta_b >= 4:
			b = DT * _conta_b
			_conta_b = 0
		tar.append([1, 0, DT, b])
	tar.append([2, 0, 0.0, 0.0])
	_roda(tar)
	if not _lendo and absf(mar.t - _t_le) > 0.05:
		_lendo = true
		_t_le = mar.t
		var xq := x_esq
		_rd.buffer_get_data_async(_buf_res, func(d: PackedByteArray) -> void:
			_lendo = false
			resumo = d.to_float32_array()
			resumo_x = xq)


## Fundura, nível e velocidade da água na faixa (vazio fora dela): x, s = z - praia.
func em(x: float, s: float) -> Vector4:
	var u := (x - resumo_x) - 0.5
	var v := (s - S0) - 0.5
	if resumo.is_empty() or u < 0.0 or v < 0.0 or u >= RX - 1.0 or v >= RZ - 1.0:
		return Vector4(0, -1e9, 0, 0)
	var i := int(u); var j := int(v)
	var fu := u - i; var fv := v - j
	var o := (j * RX + i) * 4
	var r := Vector4.ZERO
	for q: Array in [[o, (1.0 - fu) * (1.0 - fv)], [o + 4, fu * (1.0 - fv)], [o + RX * 4, (1.0 - fu) * fv], [o + RX * 4 + 4, fu * fv]]:
		var a: int = q[0]
		r += Vector4(resumo[a], resumo[a + 1], resumo[a + 2], resumo[a + 3]) * float(q[1])
	return r


func _exit_tree() -> void:
	if tex_p != null:
		tex_p.texture_rd_rid = RID(); tex_q.texture_rd_rid = RID()
	for s in _set1 + [_set0]:
		if s.is_valid() and _rd.uniform_set_is_valid(s):
			_rd.free_rid(s)
	for r in _livres:
		_rd.free_rid(r)
	_livres.clear(); ligado = false
