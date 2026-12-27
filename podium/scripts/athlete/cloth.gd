class_name Cloth
extends Node
## Física das roupas na placa de vídeo (assets/shaders/cloth.glsl). Cada peça solta vira partículas
## que seguem o corpo, sentem gravidade, vento e velocidade, e devolvem a forma pronta numa textura
## que o shader do uniforme lê. Sem placa (testes sem tela) ou longe da câmera, a roupa só acompanha o corpo.

const LaceMotion := preload("res://scripts/athlete/lace_motion.gd")
const STRIDE := 64                  # vec4 por atleta no buffer de ossos
const MAX := 48
const FAR := 38.0
static var on := true
static var wind := Vector3(0.6, 0.0, 0.3)
static var _me: Cloth
static var _rd: RenderingDevice
static var _shader := RID()
static var _pipe := RID()
static var _bones := RID()
static var _set1 := RID()
static var _adj: Dictionary = {}    # peça -> [vizinhos, pesos]
static var _list: Array = []        # atletas com roupa solta
static var _time := 0.0
static var _late: Array = []        # [atleta, peças] vestidos em segundo plano, à espera da linha principal
static var _lock := Mutex.new()


## Segue exatamente os pesos da malha do judogi, inclusive na rotação
## do ombro. A posição de repouso independe da mão que faz a pegada.
static func _grip_point(a: Athlete, key: String) -> Vector3:
	var marks: Dictionary = a.body.get("L", {})
	if not marks.has(key):
		# A simulação simplificada pode reusar um corpo sem quimono.
		if key == "gi_lapel":
			return a.bone_xf(AthleteBody.Bn.PEITO) * (Vector3(0.055, 0.088, 0.147) * (a.height() / 1.75))
		var elbow := a.bone_xf(AthleteBody.Bn.ANTEBRACO_D)
		return elbow.origin.lerp(a.bone_pos(AthleteBody.Bn.MAO_D), 0.30) + elbow.basis * Vector3(-0.045, 0.0, 0.066) * (a.height() / 1.75)
	var tp: Dictionary = Garment._topo[Garment.GiBelt.TAG]
	var skin: PackedByteArray = tp["skin"]
	var rest: Vector3 = marks[key + "_rest"]
	var j := int(marks[key]) * 8
	var p := Vector3.ZERO
	var total := 0.0
	for k in 4:
		var w := float(skin[j + 4 + k])
		if w > 0.0:
			var b := skin[j + k]
			p += (a.bone_xf(b) * (rest - (a.gp[b] as Vector3))) * w
			total += w
	return p / maxf(total, 1.0)


static func lapel(a: Athlete) -> Vector3:
	return _grip_point(a, "gi_lapel")


static func sleeve(a: Athlete) -> Vector3:
	return _grip_point(a, "gi_sleeve")


## Centros das palmas em coordenadas da arena. Soltar com força zero.
static func grip(a: Athlete, lapel_hand: Vector3, sleeve_hand: Vector3, strength: float) -> void:
	if a.cloth.is_empty() or not (a.body["L"] as Dictionary).has("gi_lapel"):
		return
	var w := clampf(strength, 0.0, 1.0) if is_finite(strength) else 0.0
	if w == 0.0 or not lapel_hand.is_finite() or not sleeve_hand.is_finite():
		a.cloth.erase("grip")
		return
	a.cloth["grip"] = [lapel_hand, sleeve_hand, w]


## O último componente leva o índice do vértice e metade da força.
## As mãos podem passar perto do adversário sem prendê-lo na projeção.
static func _pin(pc: PackedByteArray, at: int, a: Athlete, key: String, hand: Vector3, w: float) -> float:
	var u := a.height() / 1.75
	var delta := hand - _grip_point(a, key)
	w *= 1.0 - smoothstep(0.090 * u, 0.178 * u, delta.length())
	if w <= 0.002:
		return 0.0
	delta = delta.limit_length(0.054 * u)
	pc.encode_float(at, delta.x)
	pc.encode_float(at + 4, delta.y)
	pc.encode_float(at + 8, delta.z)
	pc.encode_float(at + 12, 1.0 + float(a.body["L"][key]) + w * 0.5)
	return w


## Água externa (chuva, respingo, saída da água). O suor vem de Athlete._exert
## e a roupa aquática conserva a umidade mínima definida pelo traje.
static func set_wetness(a: Athlete, amount: float) -> void:
	var water := clampf(amount, 0.0, 1.0) if is_finite(amount) else 0.0
	if is_equal_approx(float(a.body.get("cloth_water", 0.0)), water):
		return
	a.body["cloth_water"] = water
	for m: ShaderMaterial in a.body.get("kits", []):
		m.set_shader_parameter("cloth_water", water)


static func available() -> bool:
	if not on or DisplayServer.get_name() == "headless":
		return false
	if _pipe.is_valid():
		return true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		on = false
		return false
	var f: RDShaderFile = load("res://assets/shaders/cloth.glsl")
	_shader = _rd.shader_create_from_spirv(f.get_spirv())
	if not _shader.is_valid():
		on = false
		return false
	_pipe = _rd.compute_pipeline_create(_shader)
	_bones = _rd.storage_buffer_create(MAX * STRIDE * 16)
	_set1 = _rd.uniform_set_create([_u(0, _bones)], _shader, 1)
	return true


static func _u(b: int, r: RID, t := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER) -> RDUniform:
	var u := RDUniform.new()
	u.binding = b
	u.uniform_type = t
	u.add_id(r)
	return u


## Liga a física nas peças soltas de um corpo montado. mats: material de cada peça.
static func dress(a: Athlete, pieces: Array) -> void:
	if (pieces.is_empty() and not LaceMotion.applies(a.spec)) or not on or DisplayServer.get_name() == "headless":
		return
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		# a placa de vídeo só aceita estes pedidos da linha principal: ficam para o primeiro quadro em cena
		_lock.lock()
		_late.append([a, pieces])
		_lock.unlock()
		_wake.call_deferred()
		return
	if not available():
		return
	_wake()
	_dress(a, pieces)


static func _wake() -> void:
	if (_me == null or not is_instance_valid(_me)) and Engine.get_main_loop() is SceneTree:
		_me = Cloth.new()
		_me.process_priority = 1000
		_me.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)


static func _dress(a: Athlete, pieces: Array) -> void:
	var ps: Array = []
	for pc: Dictionary in pieces:
		var kind: String = pc["topo"]
		var tp: Dictionary = Garment._topo[kind]
		var n: int = tp["n"]
		if not _adj.has(kind):
			_adj[kind] = [_buf(tp["adj"]), _buf(tp["skin"])]
		var rows := int(ceil(n / 128.0))
		var fmt := RDTextureFormat.new()
		fmt.width = 128
		fmt.height = rows * 2
		fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		var tex := _rd.texture_create(fmt, RDTextureView.new())
		var own: Array = [_buf(pc["sim"])]
		for k in 3:
			own.append(_rd.storage_buffer_create(n * 16))
		own.append(_rd.storage_buffer_create(n * 32))
		var st := _rd.uniform_set_create([_u(0, own[0]), _u(1, _adj[kind][1]), _u(2, _adj[kind][0]), _u(3, own[1]), _u(4, own[2]), _u(5, own[3]), _u(6, own[4]),
			_u(7, tex, RenderingDevice.UNIFORM_TYPE_IMAGE)], _shader, 0)
		var t2 := Texture2DRD.new()
		t2.texture_rd_rid = tex
		var m: ShaderMaterial = pc["mat"]
		m.set_shader_parameter("cloth_tex", t2)
		m.set_shader_parameter("cloth_rows", rows)
		m.set_shader_parameter("cloth_on", 0.0)
		# Um mesmo conjunto pode misturar malha, cetim e saia plissada.
		var fabric: Vector3 = a.spec.get("tecido", Vector3(1.0, 1.0, 0.69))
		if kind == "saia":
			fabric = Vector3(0.88, 1.22, 0.23)
		elif kind == "baixo_s":
			if int(a.kit.get("design", 0)) == Kits.Cut.BOXING:
				fabric = Vector3(0.89, 1.06, 0.19)
			else:
				fabric.z *= 0.32
		var shorts := kind == "baixo_s" and float(a.spec.get("perna", 0.3)) < 0.6
		var shirt := kind.begins_with("cima_s") and not bool(a.spec.get("por_dentro", false))
		ps.append({"shorts": shorts, "shirt": shirt, "judogi": kind == Garment.GiBelt.TAG and a.body["L"].has("gi_lapel"), "fabric": fabric, "n": n, "rows": rows, "set": st, "own": own, "tex": tex, "t2": t2, "mat": m})
	a.cloth = {"p": ps, "fresh": true, "live": false, "dt": 0.0, "last": 1.0 / 60.0, "o": Vector3.ZERO, "b": Basis.IDENTITY}
	if LaceMotion.applies(a.spec):
		a.cloth["laces"] = LaceMotion.new()
	_list.append(a)


static func _buf(b: PackedByteArray) -> RID:
	return _rd.storage_buffer_create(b.size(), b)


static func release(a: Athlete) -> void:
	_list.erase(a)
	_lock.lock()
	_late = _late.filter(func(q: Array) -> bool: return is_instance_valid(q[0]) and q[0] != a)
	_lock.unlock()
	if a.cloth.is_empty():
		return
	for p: Dictionary in a.cloth["p"]:
		(p["mat"] as ShaderMaterial).set_shader_parameter("cloth_on", 0.0)
		(p["t2"] as Texture2DRD).texture_rd_rid = RID()
		_rd.free_rid(p["set"])
		for r: RID in p["own"]:
			_rd.free_rid(r)
		_rd.free_rid(p["tex"])
	a.cloth = {}


## O simulador vive na raiz até o fim da sessão. A ordem de saída dos
## atletas não é garantida. Retire as referências particulares antes de
## devolver os pesos compartilhados e a tubulação de computação à GPU.
func _exit_tree() -> void:
	if _me != self:
		return
	for actor in _list.duplicate():
		if is_instance_valid(actor):
			release(actor)
	_list.clear()
	_lock.lock()
	_late.clear()
	_lock.unlock()
	if is_instance_valid(_rd):
		for pair: Array in _adj.values():
			for id: RID in pair:
				if id.is_valid():
					_rd.free_rid(id)
		for id: RID in [_set1, _bones, _pipe, _shader]:
			if id.is_valid():
				_rd.free_rid(id)
	_adj.clear()
	_set1 = RID()
	_bones = RID()
	_pipe = RID()
	_shader = RID()
	_rd = null
	_me = null
	_time = 0.0


func _process(_dt: float) -> void:
	tick()


## Um passo da física para todos, com o tempo que cada atleta andou desde o último.
static func tick() -> void:
	HairSim.tick()
	if not _late.is_empty() and available():
		_lock.lock()
		_late = _late.filter(func(q: Array) -> bool: return is_instance_valid(q[0]))   # cenário abandonado antes de entrar
		var now := _late.filter(func(q: Array) -> bool: return (q[0] as Node).is_inside_tree())
		_late = _late.filter(func(q: Array) -> bool: return not (q[0] as Node).is_inside_tree())
		_lock.unlock()
		for q: Array in now:
			_dress(q[0], q[1])
	if _list.is_empty() or not _pipe.is_valid():
		return
	var cam := (Engine.get_main_loop() as SceneTree).root.get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	var data := PackedFloat32Array()
	var run: Array = []
	for a: Athlete in _list:
		var c: Dictionary = a.cloth
		if not a.is_inside_tree():
			continue
		var near := cam != null and a.is_visible_in_tree() and a.global_position.distance_to(eye) < FAR * (1.0 if not c["live"] else 1.15) * (45.0 / maxf(cam.fov, 8.0)) and run.size() < MAX
		if near != bool(c["live"]):
			c["live"] = near
			c["fresh"] = true
			for p: Dictionary in c["p"]:
				(p["mat"] as ShaderMaterial).set_shader_parameter("cloth_on", 1.0 if near else 0.0)
		var laces: LaceMotion = c.get("laces")
		var close := near and laces != null and a.global_position.distance_to(eye) * cam.fov < 630.0
		if laces != null and not close:
			laces.sleep(a.body["shoe"])
		if not near:
			c["dt"] = 0.0
			continue
		var dt := float(c["dt"])
		if dt <= 0.0 and not c["fresh"]:
			continue
		c["dt"] = 0.0
		dt = clampf(dt, 1.0 / 240.0, 1.0 / 25.0)
		var x := a.sk.global_transform
		var hip := x * a.sk.get_bone_pose_position(0)
		if hip.distance_to(c["o"]) > 0.9 or x.basis.z.dot((c["b"] as Basis).z) < 0.3:
			c["fresh"] = true               # corte de cena: começa de novo no lugar certo
		c["o"] = hip
		c["b"] = x.basis
		if close:
			laces.tick(a, dt, x, c["fresh"])
		if c["p"].is_empty():
			c["last"] = dt
			c["fresh"] = false
			continue
		# Conserva o amortecimento por segundo mesmo com quadros irregulares.
		var ratio := clampf(dt / float(c["last"]), 0.3, 3.0) * exp(-0.907 * dt)
		run.append([a, dt, run.size(), ratio])
		_pack(a, x, data)
	if run.is_empty():
		return
	_rd.buffer_update(_bones, 0, data.size() * 4, data.to_byte_array())
	_time += float(run[0][1])
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe)
	_rd.compute_list_bind_uniform_set(cl, _set1, 1)
	# Só a etapa muda nas passagens. Monta o bloco uma vez por peça.
	var jobs := []
	for r: Array in run:
		var a: Athlete = r[0]
		var water := maxf(float(a.kit.get("wet", 0.0)), float(a.body.get("cloth_water", 0.0)))
		for p: Dictionary in a.cloth["p"]:
			var fabric: Vector3 = p["fabric"]
			var pc := PackedByteArray()
			pc.resize(112)
			pc.encode_u32(0, p["n"])
			pc.encode_u32(4, int(r[2]) * STRIDE)
			pc.encode_u32(12, 1 if a.cloth["fresh"] else 0)
			pc.encode_float(16, wind.x)
			pc.encode_float(20, wind.y)
			pc.encode_float(24, wind.z)
			pc.encode_float(28, r[1])
			pc.encode_float(32, r[3])
			pc.encode_float(36, fmod(_time, 500.0))
			pc.encode_float(40, p["rows"])
			# A malha do obi vem depois da última partícula do casaco.
			var coat := int(Garment._topo["cima_s"]["n"]) if p["judogi"] else 0
			if p["shorts"]:
				coat = 0x80000000
			elif p["shirt"]:
				coat = 0x40000000
			pc.encode_u32(44, coat)
			pc.encode_float(48, fabric.x)
			pc.encode_float(52, fabric.y)
			pc.encode_float(56, fabric.z)
			pc.encode_float(60, water)
			# O mapa de contato usa as medidas do próprio molde. Desta
			# forma a manga permanece solta enquanto as costas umedecem.
			pc.encode_float(64, clampf(a.suor, 0.0, 1.0))
			pc.encode_float(68, float(a.body["L"]["crotch"]))
			pc.encode_float(72, float(a.body["L"]["torso"]))
			pc.encode_float(76, a.height() / 1.75)
			pc.encode_float(92, 0.0)
			pc.encode_float(108, 0.0)
			if p["judogi"]:
				var pull := Vector2.ZERO
				if a.cloth.has("grip"):
					var hold: Array = a.cloth["grip"]
					pull.x = _pin(pc, 80, a, "gi_lapel", hold[0], hold[2])
					pull.y = _pin(pc, 96, a, "gi_sleeve", hold[1], hold[2])
				if pull != p.get("pull", Vector2.ZERO):
					p["pull"] = pull
					(p["mat"] as ShaderMaterial).set_shader_parameter("gi_pull", pull)
			jobs.append([p["set"], pc, ceili(int(p["n"]) / 64.0)])
	# Mais voltas de ajuste dos fios: a barra e as pregas param de esticar como elástico numa freada.
	var steps := PackedInt32Array([0])
	for k in Gfx.pick([3, 4, 5, 7, 9]):
		steps.append_array([1, 2])
	steps.append(3)
	for s: int in steps:
		for job: Array in jobs:
			job[1].encode_u32(8, s)
			_rd.compute_list_bind_uniform_set(cl, job[0], 0)
			_rd.compute_list_set_push_constant(cl, job[1], job[1].size())
			_rd.compute_list_dispatch(cl, job[2], 1, 1)
		_rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()
	for r: Array in run:
		var c: Dictionary = (r[0] as Athlete).cloth
		c["fresh"] = false
		c["last"] = r[1]


static func _row(d: PackedFloat32Array, m: Transform3D) -> void:
	var b := m.basis
	var o := m.origin
	d.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])


## 19 ossos no mundo, o inverso do atleta e as cápsulas das coxas.
static func _pack(a: Athlete, x: Transform3D, d: PackedFloat32Array) -> void:
	var gp: Array = a.gp
	var W: Array[Transform3D] = []
	for i in 19:
		var par: int = AthleteBody.Bn.PARENTS[i]
		var l := a.sk.get_bone_pose(i)
		W.append(x * l if par < 0 else W[par] * l)
		_row(d, W[i].translated_local(-(gp[i] as Vector3)))
	_row(d, x.affine_inverse())
	var u := a.height() / 1.75
	# coxas medidas num corpo de atleta; mais largas que isso, em pé, empurravam a barra da camisa para fora. Com o joelho
	# erguido entra o calção: a camisa tem de passar por cima dele
	var over := 0.005 + 0.013 * clampf(float(a.spec.get("folga_baixo", 0.0)), 0.0, 1.2)
	var layered := (a.body["L"] as Dictionary).has("gi_support")
	var support := float(a.body["L"].get("gi_support", 0.097))
	var up := W[0].basis.y
	for b: int in [13, 16]:
		var f := smoothstep(0.04, 0.45, 1.0 - W[b].basis.y.dot(up)) * over * (0.44 if layered else 1.0)
		for q: Array in [[b, support], [b + 1, 0.082]]:
			var p := W[q[0]].origin
			d.append_array([p.x, p.y, p.z, (float(q[1]) + f) * u])
