extends Node
## Retratos do elenco: monta a pessoa num estúdio próprio (SubViewport com três luzes e fundo em
## degradê), fotografa e guarda. Um de cada vez, sem travar o jogo.
##   var studio := preload("res://scripts/reality/view/portrait.gd").new(); add_child(studio)
##   studio.request(looks, seed, Vector2i(256, 320), func(tex): botao.icon = tex)

const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Anim = preload("res://scripts/reality/view/avatar_animator.gd")
const SkinMat = preload("res://scripts/reality/view/avatar_skin.gd")
const Emotion = preload("res://scripts/reality/view/avatar_emotion.gd")

## Expressão da foto (nome de emoção do contrato) e intensidade.
var mood := "felicidade"
var mood_w := 0.46
## Giro do corpo (rad): 0 = quase de frente. Vale para os próximos pedidos (ficha, comparação).
var side := 0.0
## Enquadramento: 1 = cabeça e ombros, 0,6 = só o rosto.
var framing := 1.0
## Cor do fundo por pessoa: sorteada pela semente. Vazio = paleta do programa.
var backdrops: Array = ["#3a2a6d", "#1f5c6b", "#7a2f55", "#8a4a1f", "#24456e", "#3d6146"]

static var _cache: Dictionary = {}
var _queue: Array = []
var _now: Dictionary = {}
var _job: Avatar.Job
var _wait := 0
var _vp: SubViewport
var _cam: Camera3D
var _back: MeshInstance3D
var _body: Node3D
var _busy := false


## Pede o retrato. Se já existe devolve na hora (e chama `cb`); senão devolve null e `cb` recebe a
## textura quando ficar pronta. `full` true fotografa o corpo inteiro.
func request(looks: Dictionary, seed_v: int, size: Vector2i = Vector2i(256, 256), cb: Callable = Callable(), full := false) -> Texture2D:
	var key := hash([looks, seed_v, size, full, mood, mood_w, side, framing])
	if _cache.has(key):
		if cb.is_valid():
			cb.call(_cache[key])
		return _cache[key]
	for q: Dictionary in _queue + ([_now] if not _now.is_empty() else []):
		if q["key"] == key:
			if cb.is_valid():
				(q["cbs"] as Array).append(cb)
			return null
	_queue.append({"key": key, "looks": looks, "seed": seed_v, "size": size, "cbs": [cb] if cb.is_valid() else [], "full": full})
	set_process(true)
	return null


func pending() -> int:
	return _queue.size() + (0 if _now.is_empty() else 1)


static func clear_cache() -> void:
	_cache.clear()


func _ready() -> void:
	set_process(not _queue.is_empty())


func _exit_tree() -> void:
	if _job != null:
		_job.drop()
		_job = null


func _process(_dt: float) -> void:
	if _busy:
		return
	if _now.is_empty():
		if _queue.is_empty():
			set_process(false)
			return
		_now = _queue.pop_front()
		Wardrobe.data()
		_job = Avatar.Job.new()
		_job.looks = (_now["looks"] as Dictionary).duplicate(true)
		_job.start()
	if _job != null:
		if not _job.done():
			return
		_setup_studio()
		_place(_job.take())
		_job = null
		_wait = 0
		return
	_wait += 1
	if _wait < 4:
		return
	_busy = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if img == null or img.is_empty():
		img = Image.create(8, 8, false, Image.FORMAT_RGB8)      # sem tela: textura vazia, mas o pedido termina
	var size: Vector2i = _now["size"]
	if img.get_size() != size and img.get_width() > 8:
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[_now["key"]] = tex
	if is_instance_valid(_body):
		_body.queue_free()
		_body = null
	var cbs: Array = _now["cbs"]
	_now = {}
	_busy = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for cb: Callable in cbs:
		if cb.is_valid():
			cb.call(tex)


func _setup_studio() -> void:
	if _vp != null:
		return
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.mesh_lod_threshold = 0.0
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED      # só desenha na hora da foto
	add_child(_vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.05, 0.07)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.81, 0.91)
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	e.ambient_light_energy = 0.35 if compat else 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 0.96
	e.ssao_enabled = true
	e.ssao_radius = 0.12
	e.ssao_intensity = 1.4
	we.environment = e
	_vp.add_child(we)
	# principal (quente, do alto, com sombra), preenchimento (fria, fraca) e contraluz nos cabelos
	_light(Vector3(-1.15, 0.95, 1.7), 2.25, Color(1.0, 0.92, 0.83), true)
	_light(Vector3(1.6, 0.1, 1.5), 0.80, Color(0.8, 0.88, 1.0), false)
	_light(Vector3(0.95, 0.85, -1.4), 1.55, Color(1.0, 0.95, 0.9), true)
	_light(Vector3(-1.2, 0.6, -1.3), 0.95, Color(0.75, 0.85, 1.0), true)
	_cam = Camera3D.new()
	_cam.cull_mask = 0x7FFFF                # estúdio: sem a luz da casa (reality_luz.gdshaderinc)
	_cam.fov = 17.0
	_vp.add_child(_cam)
	_back = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(9, 9)
	_back.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.45, 0.47)
	g.fill_to = Vector2(0.57, 0.765)
	m.albedo_texture = g
	_back.material_override = m
	_vp.add_child(_back)


var _lights: Array = []


func _light(at: Vector3, energy: float, col: Color, shadow: bool) -> void:
	var l := SpotLight3D.new()
	l.light_color = col
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	l.light_energy = energy * ((0.49 if at.z < 0.0 else 0.77) if compat else 1.0)
	l.spot_range = 8.0
	l.spot_angle = 38.0
	l.spot_attenuation = 0.6
	l.light_specular = 0.18 if at.z > 0.0 else 0.31
	l.light_size = 0.19 if at.z > 0.0 else 0.32
	l.shadow_enabled = shadow
	l.shadow_opacity = 0.34 if compat else 0.74
	l.shadow_blur = 1.32
	l.shadow_bias = 0.048 if compat else 0.008
	l.shadow_normal_bias = 0.98 if compat else 0.48
	_vp.add_child(l)
	_lights.append([l, at])


func _place(built: Dictionary) -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_body = HumanBuilder.assemble(built)
	_vp.add_child(_body)
	SkinMat.apply(_body)
	var j: Dictionary = _body.get_meta("j")
	var full: bool = _now["full"]
	var seed_v := int(_now["seed"])
	var an := Anim.new()
	an.setup(_body.get_node("esqueleto"), j, seed_v)
	an.emo = Emotion.params(mood, mood_w)
	an.portrait = true
	an.snap_pose("em_pe")
	an.update(0.05)
	var mesh: MeshInstance3D = _body.get_node("esqueleto/malha")
	mesh.set_instance_shader_parameter("alive", Vector4.ZERO)
	var turn := 0.32 if posmod(seed_v, 2) == 0 else -0.32
	_body.rotation.y = turn
	var sk: Skeleton3D = _body.get_node("esqueleto")
	var hq := sk.get_bone_pose_rotation(HumanBuilder.CABECA)
	sk.set_bone_pose_rotation(HumanBuilder.CABECA, Quaternion(Vector3.UP, -turn * 0.73) * hq)
	sk.force_update_all_bone_transforms()
	var size: Vector2i = _now["size"]
	_vp.size = size * (2 if maxi(size.x, size.y) <= 768 else 1)
	var head := _body.transform * (sk.get_bone_global_pose(HumanBuilder.CABECA).origin)
	var hh := float(j.get("head_h", 0.23))
	var c := head + Vector3(0, hh * 0.19, hh * 0.25)
	if side != 0.0:
		_body.rotation.y = side
	var aspect := float(size.x) / float(size.y)
	var span := hh * 1.84 * framing / minf(1.0, aspect * 1.15)
	if full:
		c = Vector3(0, float(j["H"]) * 0.52, 0)
		span = float(j["H"]) * 1.16 / minf(1.0, aspect * 2.4)
	var dist := span * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
	_cam.position = c + Vector3(0, hh * 0.22, dist)
	_cam.look_at(c)
	if side == 0.0:
		var head_basis := (_body.transform * sk.get_bone_global_pose(HumanBuilder.CABECA)).basis.orthonormalized()
		for bone: int in [HumanBuilder.Bn.OLHO_E, HumanBuilder.Bn.OLHO_D]:
			var center := (_body.transform * sk.get_bone_global_pose(bone)).origin
			var aim := head_basis.inverse() * (_cam.position - center)
			var yaw := clampf(atan2(aim.x, aim.z), -0.24, 0.24)
			var pitch := clampf(-atan2(aim.y, Vector2(aim.x, aim.z).length()), -0.14, 0.14)
			sk.set_bone_pose_rotation(bone, Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch))
		sk.force_update_all_bone_transforms()
	for l: Array in _lights:
		var lamp: SpotLight3D = l[0]
		var at: Vector3 = (l[1] as Vector3) * (1.9 if full else 1.0)
		lamp.position = c + at
		lamp.look_at(c)
	_back.position = Vector3(c.x, c.y, -2.6)
	var base := Color.html(backdrops[posmod(seed_v, backdrops.size())])
	var grad: Gradient = ((_back.material_override as StandardMaterial3D).albedo_texture as GradientTexture2D).gradient
	grad.set_color(0, base.lerp(Color(0.61, 0.63, 0.67), 0.49))
	grad.set_color(1, base.darkened(0.81))
	((_back.mesh as QuadMesh)).size = Vector2.ONE * span * 3.4 * (dist + 2.6) / dist * 0.62
