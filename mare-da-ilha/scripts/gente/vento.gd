class_name Vento
extends Node
## Vento, peso e água no cabelo e no calção, calculados na placa de vídeo (assets/shaders/vento.glsl).
## Cada Corpo registra as peças soltas; a cada quadro o corpo diz quanto tempo andou e em que ar ou
## água está, e a forma pronta volta numa textura que o material da peça lê. Sem placa (testes sem
## tela) ou longe da câmera, a peça só acompanha o corpo.

const PASSO := 80                   # vec4 por corpo no buffer de ossos
const MAX := 24
const LONGE := 32.0
const Bn = preload("res://scripts/actors/body/bones.gd")
static var ligado := true
static var _eu: Vento
static var _rd: RenderingDevice
static var _shader := RID()
static var _cano := RID()
static var _ossos := RID()
static var _set1 := RID()
static var _adj: Dictionary = {}    # cartão -> buffer de vizinhos (igual para todo mundo)
static var _lista: Array = []
static var _tempo := 0.0


static func pronto() -> bool:
	if not ligado or DisplayServer.get_name() == "headless":
		return false
	if _cano.is_valid():
		return true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		ligado = false
		return false
	var f: RDShaderFile = load("res://assets/shaders/vento.glsl")
	_shader = _rd.shader_create_from_spirv(f.get_spirv())
	if not _shader.is_valid():
		ligado = false
		return false
	_cano = _rd.compute_pipeline_create(_shader)
	_ossos = _rd.storage_buffer_create(MAX * PASSO * 16)
	_set1 = _rd.uniform_set_create([_u(0, _ossos)], _shader, 1)
	return true


static func _u(b: int, r: RID, t := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER) -> RDUniform:
	var u := RDUniform.new()
	u.binding = b
	u.uniform_type = t
	u.add_id(r)
	return u


static func _buf(b: PackedByteArray) -> RID:
	return _rd.storage_buffer_create(b.size(), b)


## Liga as peças de um corpo recém-montado. pecas: [{k: superfície, sim: {...}}]
static func vestir(c: Corpo, pecas: Array) -> void:
	if pecas.is_empty() or not pronto():
		return
	if _eu == null or not is_instance_valid(_eu):
		_eu = Vento.new()
		_eu.name = "Vento"
		_eu.process_priority = 1000
		_eu.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_eu)
	var ps: Array = []
	for pc: Dictionary in pecas:
		var sim: Dictionary = pc["sim"]
		var n: int = sim["n"]
		var nr: int = sim["nr"]
		var proprios: Array = [_buf((sim["rest"] as PackedFloat32Array).to_byte_array()), _buf((sim["lig"] as PackedInt32Array).to_byte_array()),
			_buf((sim["rend"] as PackedFloat32Array).to_byte_array())]
		var adj: RID
		var nome := str(sim.get("nome", ""))
		if nome != "" and _adj.has(nome):
			adj = _adj[nome]
		else:
			adj = _buf((sim["adj"] as PackedInt32Array).to_byte_array())
			if nome != "":
				_adj[nome] = adj
			else:
				proprios.append(adj)
		var pos: Array = []
		for k in 3:
			pos.append(_rd.storage_buffer_create(n * 16))
		pos.append(_rd.storage_buffer_create(n * 32))
		proprios.append_array(pos)
		var linhas := int(ceil(nr / 128.0))
		var fmt := RDTextureFormat.new()
		fmt.width = 128
		fmt.height = linhas * 2
		fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		var tex := _rd.texture_create(fmt, RDTextureView.new())
		var st := _rd.uniform_set_create([_u(0, proprios[0]), _u(1, proprios[1]), _u(2, adj), _u(3, pos[0]), _u(4, pos[1]), _u(5, pos[2]), _u(6, pos[3]),
			_u(7, proprios[2]), _u(8, tex, RenderingDevice.UNIFORM_TYPE_IMAGE)], _shader, 0)
		var t2 := Texture2DRD.new()
		t2.texture_rd_rid = tex
		var mats: Array = []
		var m: ShaderMaterial = (c.malha.mesh as ArrayMesh).surface_get_material(pc["k"]).duplicate()
		c.malha.set_surface_override_material(pc["k"], m)
		while m != null:
			mats.append(m)
			m.set_shader_parameter("solto_tex", t2)
			m.set_shader_parameter("solto_linhas", linhas)
			m.set_shader_parameter("solto_on", 0.0)
			if m.next_pass != null:
				m.next_pass = m.next_pass.duplicate()
			m = m.next_pass
		ps.append({"n": n, "nr": nr, "linhas": linhas, "set": st, "rids": proprios, "tex": tex, "t2": t2, "mats": mats, "cab": 1.0 if sim["cabelo"] else 0.0})
	c.solto_v = {"p": ps, "novo": true, "vivo": false, "dt": 0.0, "ult": 1.0 / 60.0, "o": Vector3.ZERO, "b": Basis.IDENTITY, "caps": _capsulas(c)}
	_lista.append(c)


static func largar(c: Corpo) -> void:
	_lista.erase(c)
	if c.solto_v.is_empty():
		return
	for p: Dictionary in c.solto_v["p"]:
		for m: ShaderMaterial in p["mats"]:
			m.set_shader_parameter("solto_on", 0.0)
			m.set_shader_parameter("solto_tex", null)
		(p["t2"] as Texture2DRD).texture_rd_rid = RID()
		_rd.free_rid(p["set"])
		for r: RID in p["rids"]:
			_rd.free_rid(r)
		_rd.free_rid(p["tex"])
	c.solto_v = {}


## Crânio, queixo, pescoço, ombros, costas e braços em cápsulas: [osso, a, b, raio a, raio b] no repouso.
static func _capsulas(c: Corpo) -> Array:
	var r := c._r
	var u := c.alt / 1.75
	var ol := (r[Bn.OLHO_E] + r[Bn.OLHO_D]) * 0.5
	var cr: Dictionary = c.medidas.get("cranio", {})
	var topo := float(cr.get("topo", ol.y + 0.115))
	var rx := float(cr.get("rx", 0.076)) - 0.002
	var zf := float(cr.get("zf", ol.z + 0.02))
	var zt := float(cr.get("zt", ol.z - 0.17))
	var cy := topo - rx - 0.002
	var pe := r[Bn.PESCOCO]
	var ca := r[Bn.CABECA]
	var be := r[Bn.BRACO_E]
	var bd := r[Bn.BRACO_D]
	var px := r[Bn.PEITO]
	var out: Array = [
		[Bn.CABECA, Vector3(0, cy, zf - rx - 0.004), Vector3(0, cy, zt + rx + 0.002), rx, rx],
		[Bn.CABECA, Vector3(0, cy - 0.03, zf - rx - 0.004), Vector3(0, ol.y - 0.085 * u, ol.z - 0.045), rx * 0.92, 0.046 * u],
		[Bn.PESCOCO, Vector3(0, ca.y + 0.02, ca.z), Vector3(0, pe.y - 0.01, pe.z), 0.052 * u, 0.060 * u],
		[Bn.PEITO, be.lerp(bd, 0.08) + Vector3(0, 0.005, 0), bd.lerp(be, 0.08) + Vector3(0, 0.005, 0), 0.052 * u, 0.052 * u],
		[Bn.PEITO, Vector3(be.x * 0.42, be.y - 0.05, be.z), Vector3(be.x * 0.40, px.y - 0.05, px.z), 0.098 * u, 0.092 * u],
		[Bn.PEITO, Vector3(bd.x * 0.42, bd.y - 0.05, bd.z), Vector3(bd.x * 0.40, px.y - 0.05, px.z), 0.098 * u, 0.092 * u],
		[Bn.COLUNA, Vector3(0, px.y, px.z), Vector3(0, r[0].y, r[0].z), 0.105 * u, 0.115 * u],
		[Bn.BRACO_E, be, r[Bn.ANTEBRACO_E], 0.048 * u, 0.040 * u],
		[Bn.BRACO_D, bd, r[Bn.ANTEBRACO_D], 0.048 * u, 0.040 * u]]
	return out


func _process(_dt: float) -> void:
	tique()


## Um passo para todos os corpos perto da câmera, com o tempo que cada um andou desde o último.
static func tique() -> void:
	if _lista.is_empty() or not _cano.is_valid():
		return
	var cam := (Engine.get_main_loop() as SceneTree).root.get_viewport().get_camera_3d()
	var olho := cam.global_position if cam != null else Vector3.ZERO
	var dados := PackedFloat32Array()
	var roda: Array = []
	for c: Corpo in _lista:
		var v: Dictionary = c.solto_v
		if not c.is_inside_tree():
			continue
		var perto := cam != null and c.is_visible_in_tree() and roda.size() < MAX \
			and c.global_position.distance_to(olho) < LONGE * (1.15 if v["vivo"] else 1.0) * (45.0 / maxf(cam.fov, 6.0))
		if perto != bool(v["vivo"]):
			v["vivo"] = perto
			v["novo"] = true
			for p: Dictionary in v["p"]:
				for m: ShaderMaterial in p["mats"]:
					m.set_shader_parameter("solto_on", 1.0 if perto else 0.0)
		if not perto:
			v["dt"] = 0.0
			continue
		var dt := float(v["dt"])
		if dt <= 0.0 and not v["novo"]:
			continue
		v["dt"] = 0.0
		var x := c.sk.global_transform
		var quadril := x * c.sk.get_bone_pose_position(0)
		if quadril.distance_to(v["o"]) > 0.6 + 26.0 * dt or x.basis.z.dot((v["b"] as Basis).z) < 0.0 or dt > 0.2:
			v["novo"] = true            # corte de cena: começa de novo no lugar certo
		v["o"] = quadril
		v["b"] = x.basis
		dt = clampf(dt, 1.0 / 480.0, 1.0 / 24.0)
		roda.append([c, dt, roda.size()])
		_empacota(c, x, dados)
	if roda.is_empty():
		return
	_rd.buffer_update(_ossos, 0, dados.size() * 4, dados.to_byte_array())
	_tempo += float(roda[0][1])
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _cano)
	_rd.compute_list_bind_uniform_set(cl, _set1, 1)
	for s: int in [0, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 3]:
		for r: Array in roda:
			var c: Corpo = r[0]
			var v: Dictionary = c.solto_v
			var a: Dictionary = c.ar
			var vento: Vector3 = a["vento"]
			var n: Vector3 = a["n"]
			var co: Vector3 = a["corrente"]
			for p: Dictionary in v["p"]:
				var b := PackedByteArray()
				b.resize(96)
				b.encode_u32(0, p["n"])
				b.encode_u32(4, int(r[2]) * PASSO)
				b.encode_u32(8, s)
				b.encode_u32(12, 1 if v["novo"] else 0)
				b.encode_float(16, vento.x)
				b.encode_float(20, vento.y)
				b.encode_float(24, vento.z)
				b.encode_float(28, r[1])
				b.encode_float(32, clampf(float(r[1]) / float(v["ult"]), 0.25, 4.0) * 0.992)
				b.encode_float(36, fmod(_tempo, 900.0))
				b.encode_float(40, p["linhas"])
				b.encode_float(44, p["cab"])
				b.encode_float(48, n.x)
				b.encode_float(52, n.y)
				b.encode_float(56, n.z)
				b.encode_float(60, n.dot(a["p"]))
				b.encode_float(64, co.x)
				b.encode_float(68, co.y)
				b.encode_float(72, co.z)
				b.encode_float(76, a["molhado"])
				b.encode_u32(80, p["nr"])
				b.encode_float(84, float(r[1]) * 60.0)
				_rd.compute_list_bind_uniform_set(cl, p["set"], 0)
				_rd.compute_list_set_push_constant(cl, b, 96)
				_rd.compute_list_dispatch(cl, int(ceil(float(p["nr"] if s == 3 else p["n"]) / 64.0)), 1, 1)
		_rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()
	for r: Array in roda:
		var v: Dictionary = (r[0] as Corpo).solto_v
		v["novo"] = false
		v["ult"] = r[1]


static func _linha(d: PackedFloat32Array, m: Transform3D) -> void:
	var b := m.basis
	var o := m.origin
	d.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])


## 19 ossos no mundo, o inverso do corpo e as cápsulas.
static func _empacota(c: Corpo, x: Transform3D, d: PackedFloat32Array) -> void:
	var W: Array[Transform3D] = []
	for i in Bn.MAIN:
		var par: int = Bn.PARENTS[i]
		var l := c.sk.get_bone_pose(i)
		W.append(x * l if par < 0 else W[par] * l)
		_linha(d, W[i].translated_local(-c._r[i]))
	_linha(d, x.affine_inverse())
	for q: Array in c.solto_v["caps"]:
		var t := W[q[0]].translated_local(-c._r[q[0]])
		var a: Vector3 = t * (q[1] as Vector3)
		var b: Vector3 = t * (q[2] as Vector3)
		d.append_array([a.x, a.y, a.z, q[3], b.x, b.y, b.z, q[4]])
	d.resize(d.size() + (PASSO - 60 - 18) * 4)
