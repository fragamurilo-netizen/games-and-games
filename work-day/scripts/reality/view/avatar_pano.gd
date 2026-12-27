extends Node
## Física das roupas na placa de vídeo (assets/shaders/reality_pano_fisica.glsl). Cada vértice do pano vira uma partícula
## presa aos vizinhos: segue o corpo, sente gravidade e movimento, e devolve a forma pronta numa textura que o material
## lê. Sem placa (testes sem tela), longe da câmera ou no nível Baixo, a roupa só acompanha o corpo.

const STRIDE := 64                  # vec4 por pessoa no buffer de ossos
const MAX := 24
const BONES := 19

static var on := true
static var far := 9.0               # metros com lente de 45 graus
static var rounds := 4              # voltas de ajuste dos fios
static var limit := 10              # pessoas ao mesmo tempo
static var _me: Node = null
static var _rd: RenderingDevice = null
static var _shader := RID()
static var _pipe := RID()
static var _pose := RID()
static var _set1 := RID()
static var _list: Array = []
static var _time := 0.0


## Nível gráfico (0 a 4): no Baixo a roupa só acompanha o corpo.
static func quality(q: int) -> void:
	limit = [0, 3, 6, 10, 14][clampi(q, 0, 4)]
	rounds = [2, 3, 4, 4, 5][clampi(q, 0, 4)]
	far = [0.0, 5.0, 7.0, 9.0, 14.0][clampi(q, 0, 4)]


static func available() -> bool:
	if not on or DisplayServer.get_name() == "headless":
		return false
	if _pipe.is_valid():
		return true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		on = false
		return false
	var f: RDShaderFile = load("res://assets/shaders/reality_pano_fisica.glsl")
	if f == null or f.get_spirv() == null:
		on = false
		return false
	_shader = _rd.shader_create_from_spirv(f.get_spirv())
	if not _shader.is_valid():
		on = false
		return false
	_pipe = _rd.compute_pipeline_create(_shader)
	_pose = _rd.storage_buffer_create(MAX * STRIDE * 16)
	_set1 = _rd.uniform_set_create([_u(0, _pose)], _shader, 1)
	return true


static func _u(b: int, r: RID, t := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER) -> RDUniform:
	var u := RDUniform.new()
	u.binding = b
	u.uniform_type = t
	u.add_id(r)
	return u


## Liga a física nas peças de um esqueleto. pieces: [{material, dados de avatar_tecido.particles, tecido: Vector3}].
## A memória na placa só é pedida quando a pessoa chega perto da câmera.
static func dress(sk: Skeleton3D, pieces: Array) -> void:
	if pieces.is_empty() or not available():
		return
	if (_me == null or not is_instance_valid(_me)) and Engine.get_main_loop() is SceneTree:
		_me = (load("res://scripts/reality/view/avatar_pano.gd") as GDScript).new()
		_me.process_priority = 1000
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)
	var c := {"sk": sk, "pecas": pieces, "p": [], "fresh": true, "live": false, "last": 1.0 / 60.0, "o": Vector3.ZERO, "z": Vector3.BACK}
	var inv: Array[Transform3D] = []
	for i in BONES:
		inv.append(sk.get_bone_global_rest(i).affine_inverse())
	c["inv"] = inv
	_list.append(c)
	sk.tree_exiting.connect(func() -> void: _sleep(c))
	sk.set_meta("pano", c)


static func _wake_up(c: Dictionary) -> void:
	for pc: Dictionary in c["pecas"]:
		var d: Dictionary = pc["dados"]
		var n: int = d["n"]
		var rows := ceili(n / 128.0)
		var fmt := RDTextureFormat.new()
		fmt.width = 128
		fmt.height = rows * 2
		fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		var tex := _rd.texture_create(fmt, RDTextureView.new())
		var own: Array = []
		for b: PackedByteArray in [d["sim"], d["skin"], d["adj"]]:
			own.append(_rd.storage_buffer_create(b.size(), b))
		for k in 3:
			own.append(_rd.storage_buffer_create(n * 16))
		own.append(_rd.storage_buffer_create(n * 32))
		var us: Array[RDUniform] = []
		for k in 7:
			us.append(_u(k, own[k]))
		us.append(_u(7, tex, RenderingDevice.UNIFORM_TYPE_IMAGE))
		var st := _rd.uniform_set_create(us, _shader, 0)
		var t2 := Texture2DRD.new()
		t2.texture_rd_rid = tex
		var m: ShaderMaterial = pc["material"]
		m.set_shader_parameter("pano_tex", t2)
		m.set_shader_parameter("pano_linhas", rows)
		m.set_shader_parameter("pano_on", 1.0)
		(c["p"] as Array).append({"n": n, "rows": rows, "set": st, "own": own, "tex": tex, "t2": t2, "mat": m, "d": d, "tecido": pc["tecido"]})
	c["live"] = true
	c["fresh"] = true


static func _sleep(c: Dictionary) -> void:
	for p: Dictionary in c["p"]:
		(p["mat"] as ShaderMaterial).set_shader_parameter("pano_on", 0.0)
		(p["mat"] as ShaderMaterial).set_shader_parameter("pano_tex", null)
		(p["t2"] as Texture2DRD).texture_rd_rid = RID()
		if _rd != null:
			_rd.free_rid(p["set"])
			for r: RID in p["own"]:
				_rd.free_rid(r)
			_rd.free_rid(p["tex"])
	(c["p"] as Array).clear()
	c["live"] = false


func _exit_tree() -> void:
	for c: Dictionary in _list:
		_sleep(c)
	_list.clear()
	if _rd != null:
		for id: RID in [_set1, _pose, _pipe, _shader]:
			if id.is_valid():
				_rd.free_rid(id)
	_set1 = RID()
	_pose = RID()
	_pipe = RID()
	_shader = RID()
	_me = null


func _process(dt: float) -> void:
	tick(dt)


## Um passo para quem está perto da câmera que desenha a cena.
static func tick(dt: float) -> void:
	if _list.is_empty() or not _pipe.is_valid():
		return
	_list = _list.filter(func(c: Dictionary) -> bool: return is_instance_valid(c["sk"]))
	var order: Array = []
	for c: Dictionary in _list:
		var sk: Skeleton3D = c["sk"]
		var d := INF
		if on and sk.is_inside_tree() and sk.is_visible_in_tree():
			var cam := sk.get_viewport().get_camera_3d()
			if cam != null:
				var hip := sk.global_transform * sk.get_bone_global_pose(0).origin
				d = hip.distance_to(cam.global_position) * cam.fov / 45.0
				if (cam.global_transform.affine_inverse() * hip).z > 1.2:
					d = INF
		order.append([d / (1.2 if c["live"] else 1.0), c])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var run: Array = []
	var data := PackedFloat32Array()
	for k in order.size():
		var c: Dictionary = order[k][1]
		var near: bool = float(order[k][0]) < far and k < mini(limit, MAX)
		if near != bool(c["live"]):
			if near:
				_wake_up(c)
			else:
				_sleep(c)
		if not near or dt <= 0.0 and not c["fresh"]:
			continue
		var step := clampf(dt, 1.0 / 240.0, 1.0 / 25.0)
		var sk: Skeleton3D = c["sk"]
		var x := sk.global_transform
		var hip := x * sk.get_bone_global_pose(0).origin
		if hip.distance_to(c["o"]) > 0.5 or x.basis.z.normalized().dot(c["z"]) < 0.3:
			c["fresh"] = true                  # corte de cena: começa de novo no lugar certo
		c["o"] = hip
		c["z"] = x.basis.z.normalized()
		var ratio := clampf(step / float(c["last"]), 0.3, 3.0) * exp(-0.907 * step)
		_pack(c, sk, x, data)
		run.append([c, step, run.size(), ratio])
	if run.is_empty():
		return
	var bytes := data.to_byte_array()
	_rd.buffer_update(_pose, 0, bytes.size(), bytes)
	_time += dt
	var jobs: Array = []
	for r: Array in run:
		var c: Dictionary = r[0]
		for p: Dictionary in c["p"]:
			var d: Dictionary = p["d"]
			var fabric: Vector3 = p["tecido"]
			var pc := PackedByteArray()
			pc.resize(112)
			pc.encode_u32(0, p["n"])
			pc.encode_u32(4, int(r[2]) * STRIDE)
			pc.encode_u32(12, 1 if c["fresh"] else 0)
			pc.encode_float(28, r[1])
			pc.encode_float(32, r[3])
			pc.encode_float(36, fmod(_time, 500.0))
			pc.encode_float(40, p["rows"])
			pc.encode_u32(44, 0x40000000 if d["cima"] else 0)
			pc.encode_float(48, fabric.x)
			pc.encode_float(52, fabric.y)
			pc.encode_float(56, fabric.z)
			pc.encode_float(60, float(c.get("agua", 0.0)))
			pc.encode_float(68, float(d["crotch"]))
			pc.encode_float(72, float(d["torso"]))
			pc.encode_float(76, float(d["u"]))
			jobs.append([p["set"], pc, ceili(int(p["n"]) / 64.0)])
	var steps := PackedInt32Array([0])
	for k in rounds:
		steps.append_array([1, 2])
	steps.append(3)
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe)
	_rd.compute_list_bind_uniform_set(cl, _set1, 1)
	for s: int in steps:
		for job: Array in jobs:
			job[1].encode_u32(8, s)          # sem "as": a conversão copiaria os bytes
			_rd.compute_list_bind_uniform_set(cl, job[0], 0)
			_rd.compute_list_set_push_constant(cl, job[1], 112)
			_rd.compute_list_dispatch(cl, job[2], 1, 1)
		_rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()
	for r: Array in run:
		r[0]["fresh"] = false
		r[0]["last"] = r[1]


static func _row(d: PackedFloat32Array, m: Transform3D) -> void:
	var b := m.basis
	var o := m.origin
	d.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])


## 19 ossos no mundo, o inverso do esqueleto e as cápsulas das coxas.
static func _pack(c: Dictionary, sk: Skeleton3D, x: Transform3D, d: PackedFloat32Array) -> void:
	var inv: Array = c["inv"]
	var W: Array[Transform3D] = []
	for i in BONES:
		W.append(x * sk.get_bone_global_pose(i))
		_row(d, W[i] * (inv[i] as Transform3D))
	_row(d, x.affine_inverse())
	var dd: Dictionary = (c["pecas"][0] as Dictionary)["dados"]
	var u: float = dd["u"]
	var up: Vector3 = W[0].basis.y.normalized()
	for b: int in [13, 16]:
		var f := smoothstep(0.04, 0.45, 1.0 - W[b].basis.y.normalized().dot(up)) * 0.012
		for q: Array in [[b, float(dd["coxa"])], [b + 1, 0.062]]:
			var p: Vector3 = W[q[0]].origin
			d.append_array([p.x, p.y, p.z, (float(q[1]) + f) * u])
