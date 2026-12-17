class_name LensFx
extends CompositorEffect
## Filtro de lente (grão, vinheta, borda colorida, calor no asfalto, nitidez) rodando na GPU
## depois da cena e antes do tonemap. Os números vêm do `Atmosphere` a cada quadro.
## Shaders em `assets/shaders/post/`. Sem RenderingDevice (modo de compatibilidade) não roda.

var grain := 0.035
var vignette := 0.22
var chroma := 0.0025
var heat := 0.0
var sharpen := 0.25

var rd: RenderingDevice
var _sh_copy: RID
var _sh_lens: RID
var _pl_copy: RID
var _pl_lens: RID
var _sampler: RID
var _copy_tex: RID
var _copy_size := Vector2i.ZERO
var _ok := false


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	rd = RenderingServer.get_rendering_device()
	if rd:
		RenderingServer.call_on_render_thread(_setup)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in [_copy_tex, _sampler, _pl_copy, _pl_lens, _sh_copy, _sh_lens]:
			if r.is_valid():
				rd.free_rid(r)


func _load(path: String) -> RID:
	var f := load(path) as RDShaderFile
	if f == null:
		return RID()
	var spirv := f.get_spirv()
	if spirv == null or spirv.compile_error_compute != "":
		push_warning("lente: shader não compilou: %s" % path)
		return RID()
	return rd.shader_create_from_spirv(spirv)


func _setup() -> void:
	_sh_copy = _load("res://assets/shaders/post/lens_copy.glsl")
	_sh_lens = _load("res://assets/shaders/post/lens.glsl")
	if not _sh_copy.is_valid() or not _sh_lens.is_valid():
		return
	_pl_copy = rd.compute_pipeline_create(_sh_copy)
	_pl_lens = rd.compute_pipeline_create(_sh_lens)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = rd.sampler_create(ss)
	_ok = true


func _ensure_copy(size: Vector2i) -> void:
	if _copy_tex.is_valid() and size == _copy_size:
		return
	if _copy_tex.is_valid():
		rd.free_rid(_copy_tex)
	var tf := RDTextureFormat.new()
	tf.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	tf.width = size.x
	tf.height = size.y
	tf.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_copy_tex = rd.texture_create(tf, RDTextureView.new())
	_copy_size = size


func _render_callback(_type: int, render_data: RenderData) -> void:
	if not _ok:
		return
	var sb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if sb == null:
		return
	var size := sb.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	_ensure_copy(size)
	var gx := (size.x - 1) / 8 + 1
	var gy := (size.y - 1) / 8 + 1
	var pc_copy := PackedFloat32Array([size.x, size.y, 0.0, 0.0]).to_byte_array()
	var t := Time.get_ticks_msec() / 1000.0
	var pc_lens := PackedFloat32Array([size.x, size.y, t, grain, vignette, chroma, heat, sharpen]).to_byte_array()
	for view in sb.get_view_count():
		var color := sb.get_color_layer(view)
		var u0 := RDUniform.new()
		u0.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u0.binding = 0
		u0.add_id(color)
		var u1 := RDUniform.new()
		u1.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u1.binding = 1
		u1.add_id(_copy_tex)
		var set_copy := UniformSetCacheRD.get_cache(_sh_copy, 0, [u0, u1])
		var u2 := RDUniform.new()
		u2.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u2.binding = 1
		u2.add_id(_sampler)
		u2.add_id(_copy_tex)
		var set_lens := UniformSetCacheRD.get_cache(_sh_lens, 0, [u0, u2])
		var cl := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(cl, _pl_copy)
		rd.compute_list_bind_uniform_set(cl, set_copy, 0)
		rd.compute_list_set_push_constant(cl, pc_copy, pc_copy.size())
		rd.compute_list_dispatch(cl, gx, gy, 1)
		rd.compute_list_add_barrier(cl)
		rd.compute_list_bind_compute_pipeline(cl, _pl_lens)
		rd.compute_list_bind_uniform_set(cl, set_lens, 0)
		rd.compute_list_set_push_constant(cl, pc_lens, pc_lens.size())
		rd.compute_list_dispatch(cl, gx, gy, 1)
		rd.compute_list_end()
