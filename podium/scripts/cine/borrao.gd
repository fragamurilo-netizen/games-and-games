class_name Borrao
extends CompositorEffect
## Desfoque de movimento de câmera de verdade: enquanto a lente está aberta, o que corre na tela deixa rastro. Quem a
## câmera acompanha fica nítido e o fundo escorre, como numa transmissão. O tempo de exposição é fixo em segundos, então
## o rastro não depende dos quadros por segundo, e a câmera lenta do replay sai nítida.
## Shader em assets/shaders/borrao.glsl. Liga a partir da qualidade Alta (opção "Desfoque de movimento").

const NAMES := ["Desligado", "Suave", "Cinema"]
const EXPOSICAO := [0.0, 1.0 / 140.0, 1.0 / 60.0]     # segundos de lente aberta
const BLOCO := 20

static var nivel := 1
var _rd: RenderingDevice
var _sh: RID
var _pipe: RID
var _samp: RID
var _antes := Projection()
var _cam := Transform3D()
var _tem := false


static func ligado() -> bool:
	return nivel > 0 and Gfx.at(Gfx.ALTA) and RenderingServer.get_current_rendering_method() == "forward_plus" and DisplayServer.get_name() != "headless"


## Compositor para o cenário da prova, ou null quando o efeito está desligado.
static func compositor() -> Compositor:
	if not ligado():
		return null
	var c := Compositor.new()
	c.compositor_effects = [Borrao.new()]
	return c


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	access_resolved_color = true
	access_resolved_depth = true
	RenderingServer.call_on_render_thread(_build)


func _build() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var f := load("res://assets/shaders/borrao.glsl") as RDShaderFile
	_sh = _rd.shader_create_from_spirv(f.get_spirv())
	_pipe = _rd.compute_pipeline_create(_sh)
	var s := RDSamplerState.new()
	_samp = _rd.sampler_create(s)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		if _sh.is_valid():
			_rd.free_rid(_sh)        # leva junto o programa montado com ele
		if _samp.is_valid():
			_rd.free_rid(_samp)


func _tex(b: RenderSceneBuffersRD, nome: StringName, tam: Vector2i, formato: RenderingDevice.DataFormat) -> RID:
	if not b.has_texture(&"borrao", nome):
		var uso := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		b.create_texture(&"borrao", nome, formato, uso, RenderingDevice.TEXTURE_SAMPLES_1, tam, 1, 1, true, false)
	return b.get_texture_slice(&"borrao", nome, 0, 0, 1, 1)


func _render_callback(_tipo: int, rdt: RenderData) -> void:
	if _rd == null or not _pipe.is_valid():
		return
	var b := rdt.get_render_scene_buffers() as RenderSceneBuffersRD
	var cena := rdt.get_render_scene_data()
	if b == null or cena == null:
		return
	var tam := b.get_internal_size()
	if tam.x < 32 or tam.y < 32 or b.get_view_count() != 1:
		return
	var cam := cena.get_cam_transform()
	var agora := Projection.create_depth_correction(true) * cena.get_cam_projection() * Projection(cam.affine_inverse())
	var corte := not _tem or cam.origin.distance_to(_cam.origin) > 1.6 or cam.basis.z.angle_to(_cam.basis.z) > 0.16
	var volta := _antes * agora.inverse()
	_antes = agora
	_cam = cam
	_tem = true
	if corte:
		return          # corte de câmera não deixa rastro
	var dt := maxf(Engine.get_main_loop().root.get_process_delta_time(), 0.001)
	var obt := clampf(float(EXPOSICAO[clampi(nivel, 0, 2)]) / dt, 0.0, 1.0)
	var cor := b.get_color_layer(0)
	var prof := b.get_depth_layer(0)
	var vel := b.get_velocity_layer(0)
	if not vel.is_valid() or not cor.is_valid() or not prof.is_valid():
		return
	var tb := Vector2i((tam.x + BLOCO - 1) / BLOCO, (tam.y + BLOCO - 1) / BLOCO)
	var f16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	var t0 := _tex(b, &"bloco", tb, f16)
	var t1 := _tex(b, &"vizinho", tb, f16)
	var tmp := _tex(b, &"soma", tam, f16)
	var maximo := tam.y * (0.045 if nivel == 2 else 0.028)
	_pass(cor, prof, vel, t1, t0, 0, tb, tam, volta, obt, maximo)
	_pass(cor, prof, vel, t0, t1, 1, tb, tam, volta, obt, maximo)
	_pass(cor, prof, vel, t1, tmp, 2, tam, tam, volta, obt, maximo)
	_pass(tmp, prof, vel, t1, cor, 3, tam, tam, volta, obt, maximo)


func _pass(cor: RID, prof: RID, vel: RID, bloco: RID, saida: RID, modo: int, tam: Vector2i, cheio: Vector2i, volta: Projection, obt: float, maximo: float) -> void:
	var us: Array[RDUniform] = []
	for t: Array in [[0, cor], [1, prof], [2, vel], [3, bloco]]:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u.binding = t[0]
		u.add_id(_samp)
		u.add_id(t[1])
		us.append(u)
	var o := RDUniform.new()
	o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	o.binding = 4
	o.add_id(saida)
	us.append(o)
	var pc := PackedByteArray()
	pc.resize(96)
	for c in 4:
		for r in 4:
			pc.encode_float((c * 4 + r) * 4, volta[c][r])
	pc.encode_s32(64, tam.x)
	pc.encode_s32(68, tam.y)
	pc.encode_float(72, 1.0 / cheio.x)
	pc.encode_float(76, 1.0 / cheio.y)
	pc.encode_s32(80, modo)
	pc.encode_s32(84, int(Gfx.pick([7, 7, 9, 13, 19])))
	pc.encode_float(88, obt)
	pc.encode_float(92, maximo)
	var set0 := UniformSetCacheRD.get_cache(_sh, 0, us)
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe)
	_rd.compute_list_bind_uniform_set(l, set0, 0)
	_rd.compute_list_set_push_constant(l, pc, pc.size())
	_rd.compute_list_dispatch(l, (tam.x + 7) / 8, (tam.y + 7) / 8, 1)
	_rd.compute_list_end()
