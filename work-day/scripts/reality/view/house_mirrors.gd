extends Node
## Espelhos da casa. Um SubViewport (dois no ultra) desenha a sala vista por trás do espelho mais
## próximo da câmera; os outros usam o reflexo da sonda. Câmera espelhada com frustum recortado no
## retângulo do espelho, então a imagem encaixa sem distorção.

const LAYER := 1 << 18        # o próprio vidro do espelho não entra no reflexo
const MAX_DIST := 10.0
var items: Array[Dictionary] = []   # {node, mat, xf, size}
var _views: Array[Dictionary] = []
var _count := 0
var _res := 720
var _wait := 0.0


func add(parent: Node3D, xf: Transform3D, size: Vector2, sala := {}) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_espelho.gdshader")
	if not sala.is_empty():
		for k: Array in [["sala_min", "min"], ["sala_max", "max"], ["cor_piso", "piso"], ["cor_parede", "parede"]]:
			m.set_shader_parameter(k[0], sala[k[1]])
	var right := xf.basis.z.cross(Vector3.UP).normalized()   # direita da câmera que olha para fora do espelho
	var c := xf.origin
	var h := size * 0.5
	var mb := MeshBatch.new()
	var a := c - right * h.x - Vector3.UP * h.y
	var b := c + right * h.x - Vector3.UP * h.y
	var d := c + right * h.x + Vector3.UP * h.y
	var e := c - right * h.x + Vector3.UP * h.y
	mb.quad(a, b, d, e, xf.basis.z, m, Color.WHITE, PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.set_instance_shader_parameter("building_id", 0.0)
	mi.set_instance_shader_parameter("base_y", 0.0)
	items.append({"node": mi, "mat": m, "c": c, "n": xf.basis.z.normalized(), "right": right, "size": size})


func setup(env: Environment, count: int, res: int) -> void:
	_res = res
	for v in _views:
		(v.vp as SubViewport).queue_free()
	_views.clear()
	for it in items:
		it.mat.set_shader_parameter("ativo", 0.0)
	_count = count
	for i in count:
		var vp := SubViewport.new()
		vp.size = Vector2i(res, res)
		vp.use_hdr_2d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.positional_shadow_atlas_size = 0
		vp.msaa_3d = Viewport.MSAA_2X
		vp.mesh_lod_threshold = 3.0
		var cam := Camera3D.new()
		cam.cull_mask = 0xFFFFF & ~LAYER
		var e: Environment = env.duplicate()
		e.ssao_enabled = false
		e.ssil_enabled = false
		e.ssr_enabled = false
		e.glow_enabled = false
		e.volumetric_fog_enabled = false
		e.adjustment_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 1.0
		cam.environment = e
		vp.add_child(cam)
		add_child(vp)
		_views.append({"vp": vp, "cam": cam, "item": -1})


## Mesma hora e mesmo tempo da câmera de verdade. Sem copiar a névoa, o espelho mostrava noite ao meio-dia.
func follow(env: Environment) -> void:
	for v in _views:
		var e: Environment = v.cam.environment
		for k: String in ["ambient_light_color", "ambient_light_energy", "background_energy_multiplier", "fog_enabled", "fog_mode", "fog_density",
				"fog_light_color", "fog_light_energy", "fog_sun_scatter", "fog_depth_begin", "fog_depth_end", "fog_depth_curve", "fog_sky_affect", "fog_aerial_perspective"]:
			e.set(k, env.get(k))


func _process(_dt: float) -> void:
	if _count == 0:
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var o := eye.global_position
	var fwd := -eye.global_transform.basis.z
	var near: Array = []
	for i in items.size():
		var it := items[i]
		var to: Vector3 = it.c - o
		var d := to.length()
		if -to.dot(it.n) < 0.12 or d > MAX_DIST + it.size.x or fwd.dot(to.normalized()) < 0.15:
			continue
		if not eye.is_position_in_frustum(it.c) and d > it.size.x:
			continue
		near.append([d - it.size.x * 0.5, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in _views.size():
		var v := _views[k]
		var want: int = near[k][1] if k < near.size() else -1
		if v.item != want:
			if v.item >= 0:
				items[v.item].mat.set_shader_parameter("ativo", 0.0)
			v.item = want
			(v.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if want >= 0 else SubViewport.UPDATE_DISABLED
			if want >= 0:
				var s: Vector2 = items[want].size
				var k2 := _res / maxf(s.x, s.y)
				(v.vp as SubViewport).size = Vector2i(maxi(64, int(s.x * k2)), maxi(64, int(s.y * k2)))
				items[want].mat.set_shader_parameter("imagem", (v.vp as SubViewport).get_texture())
				items[want].mat.set_shader_parameter("ativo", 1.0)
		if want < 0:
			continue
		var it := items[want]
		var n: Vector3 = it.n
		var dist: float = (o - it.c).dot(n)
		var mirrored := o - n * dist * 2.0
		var cam: Camera3D = v.cam
		cam.global_transform = Transform3D(Basis(it.right, Vector3.UP, -n), mirrored)
		var rel: Vector3 = it.c - mirrored
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.set_frustum(it.size.y, Vector2(rel.dot(it.right), rel.y), maxf(dist, 0.05), 60.0)
