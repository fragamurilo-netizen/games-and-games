extends "res://scripts/reality/view/house_props.gd"


const Life := preload("res://scripts/reality/view/house_life.gd")
var pool := preload("res://scripts/reality/view/house_billiards.gd").new()
var pieces: Array[Dictionary] = []
var by_key := {}
var drives := {}
var laundry: Array[MeshInstance3D] = []
var supply: Array[MeshInstance3D] = []
var blooms: Array[MeshInstance3D] = []
var cake: MultiMesh
var coffee: MeshInstance3D
var drip: MeshInstance3D
var pie: MeshInstance3D
var heat: MeshInstance3D
var fire := 0.0
var _time := 0.0
var _last_recipe := -1


func mount(c: Dictionary, batch: MeshBatch, title: String, origin := Vector3.ZERO) -> MeshInstance3D:
	var n: MeshInstance3D = c.casa._add(batch.commit(), title, c.casa._lay(c.room))
	n.transform = (c.xf as Transform3D).translated_local(origin)
	if title in ["Armario", "Saco", "Rede", "Forno"]:
		n.set_meta("ext", c.casa._is_ext(c.room))
		c.casa._furn_nodes.append(n)
	else:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 19.0
		n.visibility_range_end_margin = 2.0
	return n


func joint(c: Dictionary, batch: MeshBatch, kind: String, pivot := Vector3.ZERO) -> void:
	var n := mount(c, batch, kind, pivot)
	var d := {"n": n, "rest": n.transform, "kind": kind, "active": false, "phase": 0.0, "value": 0.0, "velocity": 0.0, "last": -1}
	pieces.append(d)
	if kind == "Forno":
		for spec: Array in Life.DB.read("objetos.json").vagas:
			if spec[0] == c.f.recipe and spec[1] == "forno":
				by_key[Life._key(c.xf * Vector3(spec[2], 0, spec[3]))] = [d]
	for v: Dictionary in c.f.def.vagas:
		var p: Vector3 = c.xf * Vector3(v.p[0], 0, v.p[1])
		var key := Life._key(p)
		if not by_key.has(key): by_key[key] = []
		by_key[key].append(d)


func update(s: RefCounted, screen: SubViewport) -> void:
	drives.clear()
	var state: Dictionary = {}
	var now := 0.0
	var occupants := {}
	for d in pieces: d.active = false
	if s != null:
		state = s.flags.get("casa_viva", {})
		now = float(s.now)
		for id: int in s.inside:
			var p: RefCounted = s.cast[id]
			if p.slot < 0 or not p.trip.is_empty() or p.conv >= 0 or p.act.is_empty(): continue
			var key := Life._key(s.space.slots[p.slot].pos)
			if pool.sides.has(key) and p.act.id == "sinuca":
				occupants[p.slot] = pool.sides[key]
			if not by_key.has(key): continue
			drives[p.slot] = by_key[key]
			for d: Dictionary in drives[p.slot]: d.active = true
	pool.players(occupants)
	fire = 1.0 if float(state.get("fogo", 0)) > now else 0.0
	screen.session(state, now, s)
	var oven := float(state.get("forno", 0))
	if pie != null:
		pie.visible = oven > 0
		heat.visible = oven > now
		pie.scale.y = lerpf(0.42, 1.0, clampf(1.0 - (oven - now) / 32.0, 0, 1))
	if cake != null:
		var recipe := clampi(int(state.get("receita", 0)), 0, 2)
		if recipe != _last_recipe:
			_last_recipe = recipe
			var tint := _cl(["#f7cc68", "#f39b3c", "#693623"][recipe])
			for i in 6: cake.set_instance_color(i, tint)
		cake.visible_instance_count = clampi(int(state.get("mesa", 0)), 0, 6)
	if drip != null:
		var end := float(state.get("cafe", 0))
		drip.visible = end > now
		coffee.visible = drip.visible or int(state.get("cups", 0)) > 0
		coffee.scale.y = clampf(1.0 - (end - now) / 5.0, 0.02, 1.0) if drip.visible else clampf(float(state.get("cups", 0)) / 4.0, 0.02, 1.0)
	for i in supply.size(): supply[i].visible = i < int(state.get("despensa", 0))
	for n in blooms: n.visible = float(state.get("flores", 0)) > now
	for i in laundry.size(): laundry[i].visible = i < int(state.get("roupas", 0))


func drive(slot: int, anim: Object, pose: String) -> void:
	if pool.player == slot and slot >= 0:
		pool.cue(anim.pose_t)
	if not drives.has(slot): return
	for d: Dictionary in drives[slot]:
		match d.kind:
			"Forno":
				if pose in ["fornada", "servir_bolo"]:
					d.value = maxf(d.value, clampf(anim.pose_t / 0.44, 0.0, 1.0))
			"Pedivela", "PedalD", "PedalE":
				if pose == "bicicleta": d.phase = anim.t * 7.4
			"Saco":
				if pose != "saco": continue
				var punch := floori(anim.t * 2.1 - 0.31)
				if punch != d.last and posmod(punch, 6) < 4: d.velocity += 0.48
				d.last = punch


func step(dt: float) -> void:
	_time += dt
	pool.step(dt)
	for d in pieces:
		var node: MeshInstance3D = d.n
		var rest: Transform3D = d.rest
		var a: float = d.phase
		if not d.active and d.value == 0.0 and d.kind != "Rede":
			if d.kind == "Saco":
				d.velocity = 0.0
				d.phase = 0.0
				d.last = -1
			continue
		d.value = move_toward(d.value, 1.0 if d.active else 0.0, dt * (2.37 if d.kind == "Forno" else 1.33))
		var w := smoothstep(0, 1, d.value)
		match d.kind:
			"Armario":
				node.transform = rest.translated_local(Vector3.LEFT * 0.648 * w)
			"Forno":
				node.transform = rest.rotated_local(Vector3.RIGHT, 1.49 * w)
			"Tambor":
				d.phase = fposmod(a + dt * 4.7 * w, TAU)
				node.transform = rest.rotated_local(Vector3.BACK, d.phase)
			"Rede":
				node.transform = rest.rotated_local(Vector3.RIGHT, sin(_time * 2.05 + rest.origin.x) * (0.022 + 0.047 * w))
			"Pedivela": node.transform = rest.rotated_local(Vector3.RIGHT, -a)
			"PedalD", "PedalE":
				var side := 1.0 if d.kind == "PedalD" else -1.0
				node.transform = rest.translated_local(Vector3(0, sin(a), cos(a)) * 0.155 * side)
			"Saco":
				var remaining := minf(dt, 0.25)
				while remaining > 0.0:
					var t := minf(remaining, 0.016)
					d.velocity -= (30.0 * a + 4.4 * d.velocity) * t
					a = clampf(a + d.velocity * t, -0.072, 0.115)
					remaining -= t
				d.phase = a
				node.transform = rest.rotated_local(Vector3.RIGHT, w * a)
			"Esteira":
				d.phase = fposmod(a + 2.26 * w * dt, 0.32)
				node.transform = rest.translated_local(Vector3.FORWARD * d.phase)


func equipment(c: Dictionary) -> void:
	var m := _s("metal_preto")
	var steel := _s("aluminio")
	var copper := _s("latao_escovado")
	var b := MeshBatch.new()
	var d := {"mb": b, "xf": Transform3D.IDENTITY}
	match c.f.forma:
		"r_esteira":
			for i in 4:
				for s: int in [-1, 1]:
					_box(d, s * 0.223, 0.165, -0.475 + 0.32 * i, Vector3(0.063, 0.001, 0.019), steel)
			joint(c, b, "Esteira")
			var panel := c.duplicate()
			panel.xf = _t(c, 0, 1.21, 0.831, 0, 0.45)
			_box(panel, 0, 0, -0.004, Vector3(0.475, 0.217, 0.002), _s("vidro_escuro"))
			for k in 21:
				var h := 0.06 + 0.035 * sin(k * 0.75) + 0.02 * cos(k * 0.41)
				_box(panel, k * 0.02 - 0.2, h * 0.5 - 0.075, -0.006, Vector3(0.013, h, 0.002), _glow("#63f0dc" if k < 14 else "#ffa947", 0.94))
			for i in 4:
				_rbox(panel, 0.107 * i - 0.163, 0.072, -0.007, Vector3(0.076, 0.019, 0.005), 0.002, _glow("#ffe8c6", 0.5))
			_rbox(panel, 0, -0.144, -0.012, Vector3(0.08, 0.04, 0.022), 0.008, _s("#b22414"))
		"r_bicicleta":
			_hcyl(c, 0, 0.2, -0.04, 0.087, 0.106, m)
			_hcyl(c, 0, 0.2, -0.04, 0.024, 0.133, steel)
			for s: int in [-1, 1]:
				_rbox(d, 0.064 * s, 0, 0.0775 * s, Vector3(0.017, 0.025, 0.178), 0.008, steel)
				_hcyl(d, s * 0.08, 0, s * 0.155, 0.011, 0.04, copper)
				var pedal := MeshBatch.new()
				pedal.rbox(Transform3D.IDENTITY, Vector3(0.068, 0.018, 0.124), 0.008, m)
				joint(c, pedal, "PedalD" if s > 0 else "PedalE", Vector3(0.102 * s, 0.189, -0.04))
			joint(c, b, "Pedivela", Vector3(0, 0.2, -0.04))
		"r_saco":
			var hide := _m(c, "corpo")
			_cyl(d, 0, -1.5, 0, 0.17, 0.17, 1.15, hide, Color.WHITE, 32)
			b.sphere(_t(d, 0, -0.35, 0), Vector3(0.17, 0.06, 0.17), hide, Color.WHITE, 6, 32, 0.0, 1.0)
			for y in [-1.49, -1.42, -0.84, -0.7, -0.39]:
				_cyl(d, 0, y, 0, 0.171, 0.171, 0.014, steel, Color.WHITE, 32)
			_cyl(d, 0, -0.8, 0, 0.173, 0.173, 0.085, _s("#f25c3a"), Color.WHITE, 32)
			for k in 4:
				var a := TAU * k / 4 + 0.7
				var start := Vector3(0.145 * sin(a), -0.37, 0.145 * cos(a))
				_tube(d, [start, Vector3.DOWN * 0.08], 0.008, steel)
				_tube(d, [Vector3.DOWN * 0.08, Vector3.ZERO], 0.012, m)
			joint(c, b, "Saco", Vector3(0, 2.25, 0))
		"r_lavadora":
			for i in 6:
				var a := i * TAU / 6
				b.sphere(_t(d, 0.091 * sin(a), 0.091 * cos(a), 0, 0, 0, -a), Vector3(0.051, 0.041, 0.008), _s("loucas"), _cl(ROUPAS[i * 3 % 10]).darkened(0.53), 6, 12)
			joint(c, b, "Tambor", Vector3(0, 0.46, 0.335))
			for i in 4:
				_box(c, 0.176 + i * 0.026, 0.8, 0.309, Vector3(0.016, 0.02, 0.007), steel)
			_box(c, -0.059, 0.795, 0.31, Vector3(0.034, 0.01, 0.005), _glow("#82f6a3"))
		"r_guarda_roupa":
			var wood := _m(c, "corpo")
			_rbox(d, 0, 1.14, 0.335, Vector3(0.65, 2.1, 0.022), 0.009, wood)
			for i in 11:
				_box(d, -0.29 + i * 0.058, 1.14, 0.351, Vector3(0.03, 2.08, 0.009), wood, Color(0.67, 0.67, 0.67))
			_box(d, 0.266, 1.15, 0.368, Vector3(0.02, 0.58, 0.028), copper)
			joint(c, b, "Armario")
			_rbox(c, -0.657, 1.14, 0.285, Vector3(0.645, 2.1, 0.022), 0.006, wood)
			for i in 4:
				var y := 0.17 + 0.443 * i
				_box(c, 0, y, 0, Vector3(0.627, 0.033, 0.53), wood)
				_box(c, 0, y + 0.017, 0.258, Vector3(0.61, 0.008, 0.011), copper)
				for j in 4:
					_rbox(c, sin(i + j) * 0.012, y + 0.063 + j * 0.083, 0, Vector3(0.45 - 0.019 * j, 0.082, 0.39), 0.037, _s("loucas"), _cl(ROUPAS[(i * 4 + j) % 10]))
			for x in [-0.67, -0.13]:
				_box(c, x, 2.39, 0.213, Vector3(0.034, 0.235, 0.012), _s("couro_preto"))
				_box(c, x, 2.39, 0.22, Vector3(0.045, 0.042, 0.01), copper)
			_tube(c, [Vector3(-0.535, 2.49, 0), Vector3(-0.52, 2.56, 0), Vector3(-0.28, 2.56, 0), Vector3(-0.265, 2.49, 0)], 0.017, _s("couro_preto"))


func flowering(c: Dictionary) -> void:
	if c.room not in ["G", "J", "S", "K"]: return
	var b := MeshBatch.new()
	Plants.flowers(b, Transform3D.IDENTITY, c.rng, 14, 0.63)
	var n := mount(c, b, "Flores", Vector3.UP * 0.43)
	n.visible = false
	blooms.append(n)


func line(c: Dictionary) -> void:
	for i in 3:
		var b := MeshBatch.new()
		var d := {"mb": b, "xf": Transform3D.IDENTITY}
		var mat := _s({"p": "tecido", "a": "#ffffff", "s": 0.24, "bump": 0.45})
		var primary := _cl(ROUPAS[(i * 4 + laundry.size() + 1) % 10])
		var h := 0.44 + 0.06 * i
		var band := _cl("#f7ebd0")
		for j in 16:
			var x := j * 0.024 - 0.18
			var z := 0.015 * sin(j * 1.15)
			var p0 := Vector3(x - 0.012, 0, z)
			var p1 := Vector3(x + 0.012, 0, 0.015 * sin((j + 1) * 1.15))
			var norm := (p1 - p0).cross(Vector3.UP).normalized()
			for ends in [[0.0, 0.81], [0.81, 0.85], [0.85, 0.88], [0.88, 0.9], [0.9, 1.0]]:
				var up := Vector3.DOWN * h * float(ends[0])
				var down := Vector3.DOWN * h * float(ends[1])
				var tint := band if ends[0] in [0.81, 0.88] else primary
				b.quad(p0 + up, p1 + up, p1 + down, p0 + down, norm, mat, tint)
				b.quad(p1 + up, p0 + up, p0 + down, p1 + down, -norm, mat, tint)
		for s in [-1, 1]:
			_rbox(d, s * 0.132, 0, 0.009, Vector3(0.015, 0.08, 0.034), 0.003, _s("mesa_carvalho"))
		var n := mount(c, b, "RoupaSecando", Vector3((i - 1) * 0.46, 0.955, 0.244))
		n.visible = false
		laundry.append(n)


func pantry(c: Dictionary) -> void:
	for s: int in [-1, 1]:
		var x := s * 0.47
		for j in range(-1, 2, 2):
			for i in 3:
				_rbox(c, x, 1.917 + i * 0.083, 0.179 * j, Vector3(0.871, 0.066, 0.018), 0.005, _m(c, "corpo"))
			_box(c, x + 0.426 * j, 2.0, 0, Vector3(0.021, 0.25, 0.37), _m(c, "corpo"))
		var b := MeshBatch.new()
		var d := {"mb": b, "xf": Transform3D.IDENTITY}
		var col := [_cl("#b82527"), _cl("#98ad36"), _cl("#ffac25"), _cl("#f06522")]
		for j in 8:
			_fruit(d, Vector3(-0.344 + j * 0.096, 0.21 + 0.019 * sin(j * 1.6), 0.03 * cos(j)), 0.065, col[supply.size() % 4], j)
		var n := mount(c, b, "Hortifruti", Vector3(x, 1.875, 0))
		supply.append(n)
		n.visible = false
	for i in 4:
		_box(c, 0, 0.565 + 0.42 * i, 0.194, Vector3(1.86, 0.012, 0.019), _glow("#ffd49a", 1.15))
		for x in [-0.71, -0.22, 0.29, 0.72]:
			_rbox(c, x, 0.168 + 0.42 * i, 0.237, Vector3(0.14, 0.059, 0.008), 0.003, _s("metal_preto"))
			_box(c, x, 0.169 + 0.42 * i, 0.242, Vector3(0.105, 0.011, 0.002), _s("loucas"))


func range_oven(c: Dictionary) -> void:
	var outer := _m(c, "corpo")
	var black := _s("metal_preto")
	var steel := _s("aluminio")
	for s: int in [-1, 1]:
		_box(c, s * 0.308, 0.951, 0.0, Vector3(0.044, 0.51, 0.64), outer)
		_box(c, s * 0.275, 0.951, 0.319, Vector3(0.022, 0.51, 0.012), steel)
	_rbox(c, 0, 0.349, 0, Vector3(0.66, 0.698, 0.64), 0.009, outer)
	_rbox(c, 0, 1.7, 0, Vector3(0.66, 1.0, 0.64), 0.009, outer)
	_box(c, 0, 0.95, -0.282, Vector3(0.59, 0.51, 0.074), black)
	_box(c, 0, 0.884, 0.043, Vector3(0.584, 0.014, 0.513), steel)
	for i in 2:
		_box(c, 0, 1.23 + i * 0.57, 0.324, Vector3(0.592, 0.053, 0.013), black)
		_box(c, 0, 1.23 + i * 0.57, 0.331, Vector3(0.097, 0.017, 0.003), _glow("#a3e5ca", 1.3))
		for s in [-1, 1]:
			(c.mb as MeshBatch).cyl(_t(c, 0.216 * s, 1.23 + i * 0.57, 0.331, 0, PI / 2), 0.022, 0.02, 0.023, steel, Color.WHITE, 14)
	var b := MeshBatch.new()
	var d := {"mb": b, "xf": Transform3D.IDENTITY}
	for s in [-1, 1]:
		_rbox(d, s * 0.267, 0.25, 0, Vector3(0.057, 0.492, 0.027), 0.008, black)
		_box(d, s * 0.202, 0.429, 0.018, Vector3(0.022, 0.03, 0.038), steel)
	for y in [0.058, 0.434]:
		_box(d, 0, y, 0, Vector3(0.483, 0.117, 0.026), black)
	_box(d, 0, 0.429, 0.047, Vector3(0.458, 0.021, 0.024), steel)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.17, 0.108, 0.091, 0.33)
	glass.roughness = 0.19
	_box(d, 0, 0.25, 0, Vector3(0.48, 0.262, 0.007), glass)
	joint(c, b, "Forno", Vector3(0, 0.703, 0.333))
	d.mb = MeshBatch.new()
	for y in [0.852, 1.117]:
		_box(d, 0, y, -0.228, Vector3(0.551, 0.018, 0.017), _glow("#ff7e1d", 2.7))
	heat = mount(c, d.mb, "Calor")
	heat.visible = false
	d.mb = MeshBatch.new()
	_cyl(d, 0, 0, 0, 0.14, 0.165, 0.072, black, Color.WHITE, 28)
	_cyl(d, 0, 0.071, 0, 0.164, 0.153, 0.02, _s("#ed9e51"), Color.WHITE, 28)
	d.mb.sphere(_t(d, 0, 0.089, 0), Vector3(0.154, 0.043, 0.154), _s("#c9712f"), Color.WHITE, 8, 28)
	pie = mount(c, d.mb, "Assadeira", Vector3(0, 0.891, 0.1))
	pie.visible = false


func serving(c: Dictionary) -> void:
	var porcelain := _s("loucas")
	_cyl(c, 1.93, 0.778, 0, 0.078, 0.045, 0.062, _s("latao_escovado"), Color.WHITE, 26)
	_cyl(c, 1.93, 0.84, 0, 0.153, 0.176, 0.016, porcelain, Color.WHITE, 32)
	_cyl(c, 1.93, 0.856, 0, 0.178, 0.178, 0.003, _s("latao_escovado"), Color.WHITE, 32)
	var b := MeshBatch.new()
	var mat := Life._mat(0.7)
	b.rbox(Transform3D.IDENTITY, Vector3(0.116, 0.076, 0.061), 0.007, mat)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3.UP * 0.038), Vector3(0.117, 0.012, 0.062), 0.005, mat, Color(0.63, 0.5, 0.33))
	cake = Life._batch(c.casa, "Bolo", b.commit(), 6, c.casa._lay(c.room))
	for i in 6: cake.set_instance_transform(i, _t(c, 1.93 + 0.063 * (-1 if i < 3 else 1), 0.897, 0.068 * (i % 3 - 1)))


func espresso(c: Dictionary) -> void:
	var body := _s("metal_preto")
	var trim := _s("latao_escovado")
	var china := _s("loucas")
	var d := c.duplicate()
	d.xf = _t(c, -1.154, 0.93, 0.049, PI + 0.22)
	_rbox(d, 0, 0.02, 0, Vector3(0.308, 0.04, 0.335), 0.013, body)
	_rbox(d, 0, 0.201, -0.109, Vector3(0.308, 0.363, 0.11), 0.023, body)
	_rbox(d, 0, 0.327, 0.046, Vector3(0.31, 0.125, 0.19), 0.023, body)
	_box(d, 0, 0.359, 0.144, Vector3(0.285, 0.009, 0.004), trim)
	for k in 4: _box(d, (k - 1.5) * 0.05, 0.32, 0.143, Vector3(0.031, 0.018, 0.006), _glow("#d6ffe0", 1.0))
	_cyl(d, 0, 0.38, -0.014, 0.094, 0.108, 0.09, _s("vidro_escuro"), Color.WHITE, 24)
	_cyl(d, 0, 0.47, -0.014, 0.107, 0.11, 0.016, trim, Color.WHITE, 24)
	_cyl(d, 0, 0.224, 0.06, 0.017, 0.023, 0.046, trim)
	_cyl(d, 0, 0.04, 0.06, 0.089, 0.095, 0.024, body, Color.WHITE, 24)
	_cyl(d, 0, 0.164, 0.06, 0.084, 0.069, 0.018, body, Color.WHITE, 24)
	_tube(d, [Vector3(0.07, 0.157, 0.06), Vector3(0.121, 0.145, 0.06), Vector3(0.121, 0.086, 0.06), Vector3(0.085, 0.06, 0.06)], 0.012, trim)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.78, 0.84, 0.88, 0.22)
	glass.roughness = 0.06
	_cyl(d, 0, 0.063, 0.06, 0.095, 0.084, 0.102, glass, Color.WHITE, 26)
	var batch := MeshBatch.new()
	batch.cyl(Transform3D.IDENTITY, 0.086, 0.081, 0.098, _s("#48291b"), Color.WHITE, 24)
	coffee = mount(d, batch, "Cafe", Vector3(0, 0.063, 0.06))
	coffee.visible = false
	batch = MeshBatch.new()
	batch.cyl(Transform3D.IDENTITY, 0.004, 0.006, 0.047, _s("#713219"), Color.WHITE, 8)
	drip = mount(d, batch, "Coando", Vector3(0, 0.181, 0.06))
	drip.visible = false
	for i in 3:
		var x := -0.531 + i * 0.133
		_cyl(d, x, 0, -0.14, 0.041, 0.056, 0.092, china, Color.WHITE, 20)
		_cyl(d, x, 0.092, -0.14, 0.051, 0.051, 0.002, china, _cl("#9a9081"), 20)
		_cyl(d, x, 0.073, -0.14, 0.055, 0.055, 0.006, trim, Color.WHITE, 20)
