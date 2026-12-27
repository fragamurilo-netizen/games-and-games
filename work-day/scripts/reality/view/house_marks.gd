extends Node3D
## O que as pessoas deixam pela casa: caco de copo, poça, travesseiro jogado, roupa, comida no chão e recado.
## Lê a lista da simulação (acts.marcas) e só mexe no que mudou. Cada coisa aparece aos poucos e some limpa.

const Props = preload("res://scripts/reality/view/avatar_props.gd")
const Kit = preload("res://scripts/reality/view/house_props.gd")
const ALCANCE := 26.0

static var _made: Dictionary = {}
var _nodes: Dictionary = {}          # chave -> {n, k}


func sync(marcas: Array, dt: float) -> void:
	var used := {}
	for m: Dictionary in marcas:
		var key := "%s%.3f%.2f" % [m["k"], m["abs"], (m["pos"] as Vector3).x]
		used[key] = true
		if not _nodes.has(key):
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(str(m["k"]), absi(hash(key)))
			mi.position = m["pos"]
			mi.rotation.y = float(absi(hash(key)) % 628) * 0.01
			mi.visibility_range_end = ALCANCE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m["k"] in ["travesseiro", "roupa"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m["k"] == "recado":
				mi.position.y += 1.52          # preso no vidro, na altura dos olhos
				mi.rotation.y = 0.0
			mi.scale = Vector3.ONE * 0.01
			add_child(mi)
			_nodes[key] = {"n": mi, "f": 0.0}
		var o: Dictionary = _nodes[key]
		if float(o["f"]) < 1.0:
			o["f"] = minf(1.0, float(o["f"]) + dt * (1.4 if m["k"] in ["agua", "comida"] else 5.0))
			(o["n"] as Node3D).scale = Vector3.ONE * maxf(0.01, smoothstep(0.0, 1.0, o["f"]))
	for key: String in _nodes.keys():
		if not used.has(key):
			(_nodes[key]["n"] as Node).queue_free()
			_nodes.erase(key)


	_t += dt
	if _t >= 0.4:
		_t = 0.0
		var g := get_parent()
		if g != null and g.get("s") != null and g.get("house") != null:
			live(g.s, g.house)


func clear() -> void:
	sync([], 0.0)
	for k: String in _uso.keys():
		(_uso[k]["n"] as Node).queue_free()
	_uso.clear()
	_ficou.clear()
	_antes.clear()
	_t = 0.0
	smoke({}, 0.0)


var _smoke: GPUParticles3D


## Fumaça da panela esquecida: {pos, ate} de acts.fumaca enquanto dura; vazio para de sair e o resto se desfaz.
func smoke(f: Dictionary, now: float) -> void:
	var on := not f.is_empty() and now < float(f.get("ate", 0.0))
	if not on:
		if _smoke != null:
			_smoke.emitting = false
		return
	if _smoke == null:
		_smoke = GPUParticles3D.new()
		_smoke.amount = 34
		_smoke.lifetime = 9.0
		_smoke.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
		_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.10
		m.direction = Vector3.UP
		m.spread = 14.0
		m.gravity = Vector3.ZERO
		m.initial_velocity_min = 0.42
		m.initial_velocity_max = 0.62
		m.damping_min = 0.065           # para rente ao forro
		m.damping_max = 0.085
		m.scale_min = 0.7
		m.scale_max = 1.2
		var c := Curve.new()
		c.add_point(Vector2(0.0, 0.18))
		c.add_point(Vector2(0.35, 0.65))
		c.add_point(Vector2(1.0, 1.0))
		var ct := CurveTexture.new()
		ct.curve = c
		m.scale_curve = ct
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.35
		m.turbulence_noise_scale = 2.2
		m.turbulence_influence_min = 0.03
		m.turbulence_influence_max = 0.08
		_smoke.process_material = m
		var q := QuadMesh.new()
		q.size = Vector2(1.7, 1.7)
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://assets/shaders/reality_fumo.gdshader")
		q.material = sm
		_smoke.draw_pass_1 = q
		_smoke.emitting = false
		add_child(_smoke)
	if not _smoke.emitting:
		_smoke.position = (f["pos"] as Vector3) + Vector3(0, 1.05, 0)
		_smoke.emitting = true


static func _glass() -> StandardMaterial3D:
	var m := Props._mat("#d8ecf2", 0.04)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.42
	m.metallic_specular = 0.9
	return m


## Poça: contorno irregular, borda fina, quase só reflexo.
static func _puddle(rng: RandomNumberGenerator, r: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var n := 40
	var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var ring: Array = []
	for i in n:
		var a := TAU * i / n
		var k := r * (1.0 + 0.22 * sin(a * 2.0 + ph[0]) + 0.13 * sin(a * 3.0 + ph[1]) + 0.07 * sin(a * 7.0 + ph[2]))
		ring.append(Vector3(cos(a) * k, 0.0, sin(a) * k))
	for i in n:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % n]
		var top := Vector3.UP * 0.0032
		for t: Array in [[Vector3.ZERO + top, Vector3.UP], [p * 0.93 + top, Vector3.UP], [q * 0.93 + top, Vector3.UP], [p * 0.93 + top, Vector3.UP], [p + Vector3.UP * 0.0012, (p.normalized() + Vector3.UP * 0.6).normalized()], [q * 0.93 + top, Vector3.UP],
			[q * 0.93 + top, Vector3.UP], [p + Vector3.UP * 0.0012, (p.normalized() + Vector3.UP * 0.6).normalized()], [q + Vector3.UP * 0.0012, (q.normalized() + Vector3.UP * 0.6).normalized()]]:
			st.set_normal(t[1])
			st.add_vertex(t[0])
	return st.commit()


static func _shard(rng: RandomNumberGenerator, size: float) -> Array:
	## Caco triangular com espessura, deitado e um pouco torto.
	var pr := PrismMesh.new()
	pr.size = Vector3(size * rng.randf_range(0.6, 1.3), size * rng.randf_range(0.7, 1.6), 0.0024)
	pr.left_to_right = rng.randf()
	return [pr, Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.28, 0.28), rng.randf() * TAU, 0.0))]


static func _mesh(k: String, seed_v: int) -> Mesh:
	var v := seed_v % 4
	var id := "%s%d" % [k, v]
	if _made.has(id):
		return _made[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var P: Array = []
	match k:
		"caco":
			var g := _glass()
			for i in 26:
				var d := sqrt(rng.randf()) * 0.34
				var a := rng.randf() * TAU
				var s := _shard(rng, rng.randf_range(0.008, 0.034) * (1.4 - d))
				P.append([s[0], Transform3D(s[1], Vector3(cos(a) * d, 0.006, sin(a) * d)), g])
			P.append([Props._cyl(0.031, 0.029, 0.012, 24), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.03, 0.007, 0.02)), g])
			_made[id] = Props._join(P)
		"agua", "bebida":
			var w := StandardMaterial3D.new()
			w.albedo_color = Color(0.62, 0.66, 0.70, 0.20) if k == "agua" else Color(0.50, 0.20, 0.06, 0.55)
			w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			w.roughness = 0.03
			w.metallic_specular = 0.85
			w.cull_mode = BaseMaterial3D.CULL_DISABLED
			_made[id] = _puddle(rng, rng.randf_range(0.24, 0.40), w)
		"comida":
			var sauce := Props._mat("#8f2f17", 0.18)
			P.append([_puddle(rng, 0.10, sauce), Transform3D.IDENTITY, sauce])
			var grains: Array = []
			for i in 90:
				var d := absf(rng.randfn(0.0, 0.13))
				var a := rng.randf() * TAU
				grains.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)), Vector3(cos(a) * d, 0.004, sin(a) * d)))
			P.append(Props._many(Props._grain(0.0022, 0.0085), grains, Props._mat("#f3ecd8", 0.6)))
			for i in 5:
				var a := rng.randf() * TAU
				P.append([Props._ball(1.0), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.026, 0.009, 0.016)), Vector3(cos(a) * 0.11, 0.008, sin(a) * 0.11)), Props._mat(["#7a4526", "#6fae3a", "#d5321f"][i % 3], 0.45)])
			_made[id] = Props._join(P)
		"travesseiro":
			_made[id] = _pillow(rng, Props._mat(["#efe9dd", "#d9a06b", "#8fb0b8", "#c9765a"][v], 0.95))
		"roupa":
			_made[id] = _cloth(rng, Props._mat(["#c9ccd2", "#35507a", "#a8433a", "#5f7f5a"][v], 0.95))
		"recado":
			P.append([Props._box(Vector3(0.076, 0.076, 0.0006)), Transform3D(Basis(Vector3.BACK, 0.06), Vector3.ZERO), Props._mat(["#ffe26b", "#ff9ecb", "#9fe08a", "#8fd3ff"][v], 0.9)])
			for i in 4:
				P.append([Props._box(Vector3(rng.randf_range(0.030, 0.056), 0.0022, 0.0008)), Transform3D(Basis(Vector3.BACK, 0.06), Vector3(-0.004, 0.022 - i * 0.013, -0.0006)), Props._mat("#23252e", 0.7)])
			_made[id] = Props._join(P)
		_:
			_made[id] = Props._ball(0.02)
	return _made[id]


## Travesseiro: caixa estufada, cantos em ponta e uma dobra no meio.
static func _pillow(rng: RandomNumberGenerator, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var n := 16
	var dent := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
	for side: float in [1.0, -1.0]:
		var off := 0 if side > 0.0 else (n + 1) * (n + 1)
		for j in n + 1:
			for i in n + 1:
				var u := Vector2(float(i) / n * 2.0 - 1.0, float(j) / n * 2.0 - 1.0)
				var puff := pow(maxf(0.0, (1.0 - pow(absf(u.x), 2.6)) * (1.0 - pow(absf(u.y), 2.6))), 0.55)
				var pinch := 1.0 - 0.07 * (1.0 - absf(u.x)) * absf(u.y) - 0.07 * (1.0 - absf(u.y)) * absf(u.x)
				var y := 0.075 * puff * (1.0 - 0.45 * exp(-u.distance_squared_to(dent) * 7.0))
				st.set_uv(u)
				st.add_vertex(Vector3(u.x * 0.31 * pinch, 0.078 + y * (side if side > 0.0 else -0.95), u.y * 0.21 * pinch))
		for j in n:
			for i in n:
				var a := off + j * (n + 1) + i
				var q := [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1] if side > 0.0 else [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]
				for z: int in q:
					st.add_index(z)
	st.generate_normals()
	return st.commit()


## Peça de roupa largada: pano amassado em volta de um monte baixo.
static func _cloth(rng: RandomNumberGenerator, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 3.4
	var rings := 14
	var n := 48
	for j in rings + 1:
		var f := float(j) / rings
		for i in n:
			var a := TAU * i / n
			var r := f * (0.23 + 0.07 * sin(a * 2.0 + rng.seed % 7) + 0.035 * sin(a * 5.0))
			var p := Vector2(cos(a), sin(a)) * r
			var fold := absf(noise.get_noise_2d(p.x * 3.0, p.y * 3.0))
			var y := 0.008 + 0.095 * (1.0 - f * f) * (0.35 + 1.5 * fold) + 0.018 * fold * (1.0 - f)
			st.add_vertex(Vector3(p.x, y if j < rings else 0.003, p.y))
	for j in rings:
		for i in n:
			var a := j * n + i
			var b := j * n + (i + 1) % n
			for z: int in [a, b, a + n, b, b + n, a + n]:
				st.add_index(z)
	st.generate_normals()
	return st.commit()


# ------------------------------------------------------------------ casa em uso

const ARRUMA := 150.0                # minutos de jogo até a cama desfeita ser arrumada, com a casa já de pé
const LARGA := 200.0                 # copo e prato esquecidos somem com a próxima louça ou depois disto
var _t := 0.0
var _uso: Dictionary = {}            # chave -> {n: MeshInstance3D, k}
var _ficou: Dictionary = {}          # chave -> {k, xf, abs, tag}: o que ficou de cada vaga usada
var _antes: Dictionary = {}          # pessoa -> [id do ato, vaga]
static var _feito: Dictionary = {}


## Lê a temporada (sujeira da casa, comida pronta, quem está em que vaga) e devolve à casa o rastro disso:
## cama desfeita depois de dormida, prato sujo no lugar de quem comeu, copo no balcão, louça e panela na pia, roupa no quarto.
func live(s: RefCounted, house: Node) -> void:
	var slots: Array = s.space.slots
	var now: float = s.now
	var lavou := false
	for p: RefCounted in s.cast:
		var id := str((p.act as Dictionary).get("id", "")) if p.in_house() else ""
		var vaga: int = p.slot if p.in_house() else -1
		var tag := str(slots[vaga]["tag"]) if vaga >= 0 and vaga < slots.size() else ""
		lavou = lavou or id in ["lavar_louca", "limpar"]
		var ant: Array = _antes.get(p.id, ["", -1])
		if int(ant[1]) >= 0 and (int(ant[1]) != vaga or str(ant[0]) != id):
			var velha: Dictionary = slots[ant[1]]
			var t := str(velha["tag"])
			if t.begins_with("dormir") and int(ant[1]) != vaga:
				_ficou["cama%d" % ant[1]] = {"k": "cama", "slot": ant[1], "abs": now}
			elif t == "comer" and str(ant[0]) == "comer":
				_ficou["prato%d" % ant[1]] = {"k": "prato", "slot": ant[1], "abs": now}
			elif t == "bar" and int(ant[1]) != vaga:
				_ficou["copo%d" % ant[1]] = {"k": "copo", "slot": ant[1], "abs": now}
		_antes[p.id] = [id, vaga]
	var hora := fposmod(now, 1440.0)
	for k: String in _ficou.keys():
		var f: Dictionary = _ficou[k]
		var idade := now - float(f["abs"])
		var i: int = f["slot"]
		var volta: bool = s.space.occ[i] >= 0
		if idade < 0.0 or (f["k"] == "cama" and (volta or idade > ARRUMA and hora > 540.0 and hora < 1320.0)) or (f["k"] != "cama" and (idade > LARGA or lavou and idade > 12.0)):
			_ficou.erase(k)
	var quer := {}
	for k: String in _ficou:
		var f: Dictionary = _ficou[k]
		quer[k] = [f["k"], _lugar(f["k"], slots[f["slot"]]), int(f["slot"])]
	mostrar(quer, house.layout.furniture, float(s.sujeira), float(s.comida_pronta))


## Onde a coisa fica, a partir da vaga usada.
static func _lugar(k: String, v: Dictionary) -> Transform3D:
	var p: Vector3 = v["pos"]
	var b := Basis(Vector3.UP, float(v["yaw"]))
	match k:
		"cama":
			return Transform3D(b, Vector3(p.x, 0.0, p.z))
		"prato":
			return Transform3D(b, Vector3(p.x, 0.773, p.z) + b.z * 0.44)
	return Transform3D(b, Vector3(p.x, 0.0, p.z) + b.z * 0.46 + b.x * 0.16)


## Põe em cena o que `quer` pede (chave -> [tipo, lugar, semente]) mais o que depende do nível de sujeira.
func mostrar(quer: Dictionary, moveis: Array, sujeira: float, comida: float) -> void:
	for f: Dictionary in moveis:
		var xf: Transform3D = f["xf"]
		match str(f["recipe"]):
			"r_bancada_pia":
				var n := clampi(int(ceil((sujeira - 0.12) * 5.0)), 0, 4)      # quatro alturas de pilha
				if n > 0:
					quer["pia"] = ["pia%d" % n, xf * Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.915, 0.02)), n]
				if sujeira > 0.55:
					quer["pia2"] = ["pia%d" % (n - 1), xf * Transform3D(Basis(Vector3.UP, 2.2), Vector3(0.55, 0.915, 0.02)), n]
			"r_bancada_fogao":
				if comida > 0.45:
					quer["panela"] = ["panela", xf * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.98, 0.915, 0.03)), 0]
			"r_mesa_centro":
				var n := clampi(int((sujeira - 0.2) * 5.0), 0, 3)
				if n > 0:
					quer["centro"] = ["centro%d" % n, xf, n]
			"r_guarda_roupa":
				var n := clampi(int((sujeira - 0.25) * 4.5), 0, 3)
				for i in n:
					quer["roupa%.0f_%d" % [xf.origin.x, i]] = ["roupa", xf * Transform3D(Basis(Vector3.UP, i * 2.1), Vector3([-0.55, 0.62, 0.10][i], 0.0, [0.50, 0.46, 0.62][i])), i + int(xf.origin.x)]
	for k: String in _uso.keys():
		if not quer.has(k) or _uso[k]["k"] != quer[k][0]:
			(_uso[k]["n"] as Node).queue_free()
			_uso.erase(k)
	for k: String in quer:
		if _uso.has(k):
			continue
		var q: Array = quer[k]
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh("roupa", int(q[2])) if q[0] == "roupa" else _peca(str(q[0]), int(q[2]) % 3)
		mi.transform = q[1]
		mi.visibility_range_end = ALCANCE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_uso[k] = {"n": mi, "k": q[0]}


## Contexto mínimo para usar as peças da casa (prato, copo, panela, pano) fora da montagem dela.
class Loja extends Node:
	var _shared: Dictionary = {}
	func shared(key: String, mat: Material) -> Material:
		if not _shared.has(key):
			_shared[key] = mat
		return _shared[key]
static var _loja: Loja


static func _peca(k: String, v: int) -> ArrayMesh:
	var id := "%s|%d" % [k, v]
	if _feito.has(id):
		return _feito[id]
	if _loja == null:
		_loja = Loja.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var mb := MeshBatch.new()
	var c := {"mb": mb, "xf": Transform3D.IDENTITY, "rng": rng, "casa": _loja, "f": {"mat": {}}}
	var em := func(x: float, y: float, z: float, a := 0.0, tomba := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tomba), Vector3(x, y, z))
	if k.begins_with("pia"):
		var n := int(k.right(1))
		var y := 0.003
		for i in n * 2 + 1:       # pilha que entorta, com sobra entre um prato e outro
			Kit._prato(c, em.call(-0.10 + rng.randf_range(-0.012, 0.012), y, rng.randf_range(-0.012, 0.012), rng.randf() * TAU, rng.randf_range(-0.05, 0.05)), [0.128, 0.118, 0.105][i % 3], Color(["#f6f3ec", "#dfe6e6", "#e9dcc4"][i % 3]))
			y += rng.randf_range(0.012, 0.019)
		_resto(c, em.call(-0.10, y - 0.006, 0.0), rng, 0.6)
		Kit._tigela(c, em.call(0.15, 0.004, 0.06, 0.4, 0.10), 0.085, 0.060, Color("#2f7f7a"))
		if n > 1:
			Kit._tigela(c, em.call(0.155, 0.032, 0.055, 1.1, -0.16), 0.080, 0.056, Color("#e8d9b8"))
			Kit._copo(c, em.call(0.12, 0.004, -0.11), 0.115, 0.032, "#e8c26a", 0.18)
		if n > 2:
			Kit._panela(c, em.call(0.0, 0.004, -0.30, 0.7), 0.105, 0.10, false)
			Kit._caneca(c, em.call(0.24, 0.004, -0.10, 2.0), Color("#d9583f"))
		if n > 3:
			Kit._copo(c, em.call(0.30, 0.004, 0.10), 0.125, 0.034, "#7a2434", 0.12)
			Kit._panela(c, em.call(0.36, 0.004, -0.27, 2.0), 0.13, 0.05, false)
		for i in n * 2:
			var a := rng.randf_range(-0.5, 0.5)
			mb.rbox(em.call(-0.06 + rng.randf_range(-0.04, 0.10), y + 0.004 + i * 0.002, rng.randf_range(-0.05, 0.05), a, 0.12), Vector3(0.013, 0.003, 0.17), 0.0014, Mats.surface("inox"), Color.WHITE, 1)
	elif k.begins_with("centro"):
		var n := int(k.right(1))
		for i in n * 2:
			var a := 0.9 + i * 1.05
			Kit._copo(c, em.call(-0.20 + cos(a) * 0.23, 0.0, sin(a) * 0.23).translated(Vector3(0, 0.378, 0)), 0.12, 0.033, ["#d98a2a", "", "#7a2434", "#e8c26a"][i % 4], 0.22)
		if n > 1:
			_resto(c, Transform3D(Basis.IDENTITY, Vector3(-0.22, 0.380, 0.0)), rng, 0.5)
	else:
		match k:
			"prato":
				Kit._prato(c, em.call(0, 0.021, 0, 0.3), 0.125, Color("#f6f3ec"))
				_resto(c, em.call(0, 0.030, 0), rng, 1.0)
				for i in 2:       # talher cruzado sobre o prato
					mb.rbox(em.call(0.02 + 0.022 * i, 0.044, 0.02, 0.7 + 0.12 * i, 0.10), Vector3(0.013, 0.0028, 0.18), 0.0013, Mats.surface("inox"), Color.WHITE, 1)
				Kit._trouxa(c, em.call(0.185, 0.006, 0.02), 0.045, Color("#e9dcc4"), 0.5)
				Kit._copo(c, em.call(0.155, 0.0, 0.13), 0.115, 0.033, ["#d98a2a", "#7a2434", "#e8c26a"][v], 0.20)
			"copo":
				Kit._copo(c, em.call(0, 1.10, 0), 0.115, 0.034, ["#d98a2a", "#7fc06a", "#c8405a"][v], 0.16)
				mb.rbox(em.call(0.11, 1.102, 0.03, 0.4), Vector3(0.10, 0.004, 0.10), 0.0015, Kit._pano(c), Kit._pc(Color("#efe4cf"), Kit.ALGODAO), 1)
			"panela":
				Kit._panela(c, Transform3D.IDENTITY, 0.12, 0.13, false)
				mb.cyl(em.call(0, 0.085, 0), 0.108, 0.108, 0.004, Mats.surface({"p": "reboco", "a": "#a8562a", "r": 0.35, "bump": 0.8}), Color.WHITE, 24)
				mb.tube(PackedVector3Array([Vector3(0.02, 0.09, 0.01), Vector3(0.13, 0.20, 0.06)]), PackedFloat32Array([0.010, 0.007]), Mats.surface("mesa_carvalho"), Color.WHITE, 8)
			"cama":
				_desfeita(c, rng, v)
	_feito[id] = mb.commit()
	return _feito[id]


## Resto de comida: molho espalhado, grão e casca.
static func _resto(c: Dictionary, xf: Transform3D, rng: RandomNumberGenerator, k: float) -> void:
	var mb: MeshBatch = c.mb
	var liso := Mats.surface({"p": "liso", "a": "#ffffff", "r": 0.28, "bump": 0, "v": 0.2})
	mb.sphere(xf * Transform3D(Basis.IDENTITY, Vector3(0.015, 0.0, -0.01)), Vector3(0.052, 0.0024, 0.036) * k, liso, Color("#8f3a1c").srgb_to_linear(), 4, 16)
	mb.sphere(xf * Transform3D(Basis.IDENTITY, Vector3(-0.028, 0.0004, 0.022)), Vector3(0.026, 0.0024, 0.020) * k, liso, Color("#7a4a22").srgb_to_linear(), 4, 14)
	for i in int(14 * k):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.01, 0.07) * k
		mb.sphere(xf * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * d, 0.003, sin(a) * d)), Vector3(0.0045, 0.0022, 0.0022), liso, Color(["#f3ecd8", "#6fae3a", "#f3ecd8", "#c8402a"][i % 4]).srgb_to_linear(), 4, 6)


## Cama desfeita: lençol repuxado com dobra funda, coberta embolada para o lado e travesseiro torto. Cabeça em -z.
static func _desfeita(c: Dictionary, rng: RandomNumberGenerator, v: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = rng.randi()
	n.frequency = 1.0
	var lado := -1.0 if v % 2 == 0 else 1.0
	const NX := 22
	const NZ := 30
	var cor := Color(["#ece4d4", "#d9a06b", "#8fb0a8"][v])
	for camada in 1:
		var p := PackedVector3Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for k in NZ + 1:
			var w := float(k) / NZ
			for i in NX + 1:
				var u := float(i) / NX * 2.0 - 1.0
				# coberta empurrada para o pé: a beirada mergulha no colchão, o miolo sobe em dobras compridas
				var x := lado * 0.05 + u * (0.36 + 0.05 * sin(w * 5.0 + v) + 0.03 * n.get_noise_1d(w * 14.0))
				var z := lerpf(-0.12, 0.90, w) + 0.10 * n.get_noise_1d(u * 3.0) + 0.05 * u * lado
				var m := pow(maxf(0.0, (1.0 - pow(absf(u), 5.0)) * (1.0 - pow(absf(w * 2.0 - 1.0), 5.0))), 0.45)
				var d := n.get_noise_2d(u * 1.1 - w * 0.8, w * 2.3 + 9.0)
				var dobra := pow(1.0 - minf(1.0, absf(d) * 1.7), 2.0)
				var y := lerpf(-0.05, 0.055 + 0.085 * dobra * (0.6 + 0.4 * w), m)
				p.append(Vector3(x, 0.565 + y, z))
				cols.append(Kit._pc(cor, Kit.LA, clampf(0.50 + 0.55 * dobra + 0.1 * m, 0.45, 1.0)))
				uvs.append(Vector2(x, z))
		Kit._grade(c.mb, p, NZ + 1, NX + 1, false, Kit._pano(c), cols, uvs, 1.0)
	Kit._stuffed(c, Transform3D(Basis(Vector3.UP, 0.5 * lado) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.12), Vector3(-lado * 0.06, 0.70, -0.56)), Vector3(0.58, 0.40, 0.15), Color("#f3ede0"), Kit.ALGODAO)
