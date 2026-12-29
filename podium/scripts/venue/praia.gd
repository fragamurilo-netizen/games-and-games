class_name Praia
extends Node3D
## Praia inteira em volta de uma quadra de areia: faixa que desce de verdade até a água, areia molhada, ondas que
## crescem, quebram e lambem a areia, enseada com morros e ilha, barcos ao largo, banhistas, guarda-sóis, posto de
## salvamento, calçadão com coqueiros e a cidade atrás. O mar fica em -Z.
## Uso: `Praia.make(self, {"livre": Vector2(17, 24)})`. `livre` é a meia largura e a meia profundidade da arena.

const COSTA := -40.0        # z onde a água para em repouso
const PLANO := -0.10        # altura da areia em volta da quadra
const NIVEL := -0.62        # altura do mar
const CORES := ["#e4483f", "#f2b632", "#1f8f8a", "#2d63b8", "#f2f0e6", "#ef7f3a"]

var mar: Sea
var _foco := Vector3(0, 0, COSTA - 16.0)
var _barcos: Array = []
var _t := 0.0


static func make(parent: Node3D, o: Dictionary = {}) -> Praia:
	var p := Praia.new()
	p.name = "Praia"
	parent.add_child(p)
	p._monta(o)
	return p


func _process(dt: float) -> void:
	if mar == null or not Sport.draw_anim or not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		# a malha fina fica na arrebentação em frente ao que a câmera vê
		var c := cam.global_position
		var alvo := Vector3(clampf(c.x - cam.global_basis.z.x * 45.0, -260.0, 260.0), 0, COSTA - 16.0)
		if _foco.distance_to(alvo) > 6.0:
			_foco = alvo
	mar.step(minf(dt, 0.1), _foco)
	_t += dt
	for b: Array in _barcos:
		var n: Node3D = b[0]
		var q: Vector3 = b[1]
		var ph := float(b[2])
		n.position = q + Vector3(sin(_t * 0.012 + ph) * float(b[3]), mar.h(q.x, q.z) * 0.6 + NIVEL, 0)
		n.rotation.z = sin(_t * 0.7 + ph) * 0.035
		n.rotation.x = sin(_t * 0.53 + ph * 2.0) * 0.022


## Altura da areia: plana na quadra, uma rampa que se acentua até a água e o fundo que continua descendo.
static func areia_y(x: float, z: float) -> float:
	var d := z - COSTA - 1.6 * sin(x * 0.021) - 0.7 * sin(x * 0.083 + 1.0)
	if d >= 20.0:
		return PLANO + 0.55 * smoothstep(75.0, 105.0, d)
	if d >= 0.0:
		return PLANO - (PLANO - NIVEL) * pow(1.0 - d / 20.0, 1.55)
	return NIVEL + d * 0.042 - 0.25 * smoothstep(-12.0, -20.0, d) + 0.30 * smoothstep(-22.0, -34.0, d)


func _monta(o: Dictionary) -> void:
	var livre: Vector2 = o.get("livre", Vector2(18, 24))
	var rg := RandomNumberGenerator.new()
	rg.seed = int(o.get("sd", 7))
	_areal(o)
	if not Sport.draw_anim:
		return
	mar = Sea.make(self, {"alt": 0.30, "comp": 24.0, "dir": 0.12, "vento": Vector2(0.8, 3.4), "corrente": Vector2.ZERO, "carneiros": 0.22, "mexida": 0.85,
		"fundo": Color("#0b4a6a"), "raso": Color("#2aa4a8"), "raio": 2600.0, "seed": 12, "absorve": Vector3(0.36, 0.085, 0.066), "turva": 0.075})
	mar.position.y = NIVEL
	mar.mat.set_shader_parameter("costa_z", COSTA)
	mar.mat.set_shader_parameter("costa_lado", -1.0)
	mar.mat.set_shader_parameter("avanco", 14.0)
	mar.mat.set_shader_parameter("arrebenta", float(o.get("onda", 0.95)))
	mar.step(0.0, _foco)
	Stage.verao(true)
	_enseada(rg)
	_gente(rg, livre)
	_calcadao(rg)
	_barcos_ao_largo(rg)


## Faixa de areia numa malha só, mais fina perto da água e do meio.
func _areal(o: Dictionary) -> void:
	var xs := PackedFloat32Array()
	var x := 0.0
	while x < 900.0:
		xs.append(x)
		x += 2.0 + x * 0.045
	xs.append(900.0)
	var cx := PackedFloat32Array()
	for i in range(xs.size() - 1, 0, -1):
		cx.append(-xs[i])
	cx.append_array(xs)
	var cz := PackedFloat32Array()
	var z := -130.0
	while z < 66.0:
		cz.append(z)
		z += 6.0 if z < -72.0 else (1.0 if z < -18.0 else 3.0)
	cz.append(66.0)
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	for zz in cz:
		for xx in cx:
			P.append(Vector3(xx, areia_y(xx, zz), zz))
			N.append(Vector3(areia_y(xx - 0.5, zz) - areia_y(xx + 0.5, zz), 1.0, areia_y(xx, zz - 0.5) - areia_y(xx, zz + 0.5)).normalized())
	var w := cx.size()
	for j in cz.size() - 1:
		for i in w - 1:
			var q := j * w + i
			I.append_array(PackedInt32Array([q, q + 1, q + w, q + 1, q + w + 1, q + w]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var ms := ArrayMesh.new()
	ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = ms
	mi.material_override = Stage.floor_mat("areia", {"col": o.get("cor", Color("#cbb48e")), "col2": o.get("cor2", Color("#b89e78")), "nivel_mar": NIVEL, "pisada": 1.0})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Morro que nasce do mar ou da planície: soma de cúpulas ([x, z, raio, altura, quina]) com a pedra marcada por ruído.
static func morro(parent: Node3D, c: Vector3, meia: Vector2, cupulas: Array, sd := 1, base := -8.0) -> MeshInstance3D:
	var no := FastNoiseLite.new()
	no.seed = sd
	no.frequency = 0.010
	no.fractal_octaves = 5
	no.fractal_gain = 0.48
	var nx := 120
	var nz := 80
	var P := PackedVector3Array()
	for j in nz + 1:
		for i in nx + 1:
			var x := lerpf(-meia.x, meia.x, i / float(nx))
			var z := lerpf(-meia.y, meia.y, j / float(nz))
			var y := 0.0
			for q: Array in cupulas:
				var dx := (x - float(q[0])) + 14.0 * no.get_noise_2d(x * 0.8 + 90.0, z * 0.8)
				var dz := (z - float(q[1])) + 14.0 * no.get_noise_2d(x * 0.8, z * 0.8 - 70.0)
				var r := sqrt(dx * dx + dz * dz) / float(q[2])
				# quina alta faz parede quase em pé e topo redondo, como pão de granito
				var h := float(q[3]) / (1.0 + pow(r, float(q[4])))
				y = maxf(y, h) + minf(y, h) * 0.12
			y *= 1.0 + 0.26 * no.get_noise_2d(x * 1.4, z * 1.4)
			var borda := maxf(absf(x) / meia.x, absf(z) / meia.y)
			y = lerpf(y, 0.0, smoothstep(0.72, 1.0, borda))
			P.append(Vector3(x, y + base, z))
	var w := nx + 1
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	for j in nz + 1:
		for i in w:
			var e := P[j * w + mini(i + 1, nx)] - P[j * w + maxi(i - 1, 0)]
			var f := P[mini(j + 1, nz) * w + i] - P[maxi(j - 1, 0) * w + i]
			var n := f.cross(e).normalized()
			N.append(n if n.y > 0.0 else -n)
	for j in nz:
		for i in nx:
			var q := j * w + i
			I.append_array(PackedInt32Array([q, q + 1, q + w, q + 1, q + w + 1, q + w]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var ms := ArrayMesh.new()
	ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = ms
	mi.material_override = Stage.mata_mat(Color("#5c7c46"), 3000.0)
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _enseada(rg: RandomNumberGenerator) -> void:
	Stage.skyline(self, Vector3(-60, 0, 205), 900, 44, 6, 46.0)
	if Stage.paisagem("mar", deg_to_rad(-130.0), 0.0):
		return      # costa de foto: serra com casario de um lado, mar aberto do outro
	Stage.skyline(self, Vector3(-640, 2, -300), 260, 16, 9, 38.0)
	# ponta esquerda alta, com um pão de granito; ponta direita baixa e comprida; ilha com farol no meio do mar
	morro(self, Vector3(-560, NIVEL, -610), Vector2(330, 250), [[40, 20, 62, 205, 3.4], [-70, -10, 95, 128, 2.6], [150, 50, 60, 74, 2.8], [-210, 20, 110, 160, 2.4], [215, 80, 45, 34, 2.6]], 4)
	morro(self, Vector3(690, NIVEL, -720), Vector2(420, 230), [[-240, 40, 70, 58, 2.6], [-110, 10, 90, 104, 2.4], [60, 0, 120, 150, 2.3], [250, -10, 130, 178, 2.2], [-330, 60, 40, 24, 2.6]], 9)
	morro(self, Vector3(130, NIVEL, -1180), Vector2(130, 80), [[-20, 0, 42, 40, 2.6], [36, 6, 34, 26, 2.5]], 21)
	var f := Build.new()
	f.color(Color("#eceae2"), 0.7)
	f.lathe(Vector3.ZERO, [[2.6, 0.0], [2.0, 9.0], [1.8, 13.0]], 14)
	f.color(Hud.CORAL, 0.6)
	f.cyl(Vector3(0, 4, 0), Vector3(0, 7, 0), 2.42, 14)
	f.color(Color("#2c3340"), 0.5)
	f.lathe(Vector3(0, 13.0, 0), [[2.5, 0.0], [2.5, 0.4], [1.2, 0.5], [1.2, 2.4], [1.6, 2.6], [0.0, 4.0]], 12)
	var fn := f.node(null, false)
	fn.position = Vector3(108, NIVEL + 34.0, -1180)
	add_child(fn)
	# serra atrás da cidade
	morro(self, Vector3(-420, 0, 640), Vector2(520, 260), [[-280, 0, 130, 210, 2.3], [-60, 40, 120, 165, 2.4], [160, 10, 100, 235, 2.9], [360, 40, 110, 120, 2.4]], 31)
	morro(self, Vector3(480, 0, 660), Vector2(480, 260), [[-260, 20, 110, 150, 2.4], [-20, 0, 130, 190, 2.4], [220, 10, 120, 240, 2.6]], 37)


## Quem foi à praia: grupos com guarda-sol, cadeira e canga, gente andando na beira e o posto de salvamento.
func _gente(rg: RandomNumberGenerator, livre: Vector2) -> void:
	var sois: Array = []
	for i in CORES.size():
		sois.append([])
	var pe: Array = []
	var sentada: Array = []
	var b := Build.new()
	var n: int = [26, 48, 84][Stage.quality]
	var feitos: Array = []
	var tent := 0
	while feitos.size() < n and tent < n * 14:
		tent += 1
		var perto := feitos.size() < n * 0.6
		var x := rg.randf_range(-1.0, 1.0) * (85.0 if perto else 330.0)
		var z := rg.randf_range(COSTA + 9.0, 34.0)
		if absf(x) < livre.x + 4.0 and z > -livre.y - 4.0:
			continue
		var p := Vector3(x, areia_y(x, z), z)
		var ok := true
		for q: Vector3 in feitos:
			if q.distance_squared_to(p) < 16.0:
				ok = false
				break
		if not ok:
			continue
		feitos.append(p)
		var k := rg.randi() % CORES.size()
		sois[k].append(Transform3D(Basis(Vector3.RIGHT.rotated(Vector3.UP, rg.randf() * TAU), rg.randf_range(0.03, 0.14)) * Basis(Vector3.UP, rg.randf() * TAU), p - Vector3.UP * 0.12))
		if absf(x) > 90.0:
			continue
		# canga ou cadeira de cada um, virada para o mar
		for e in 1 + rg.randi() % 3:
			var a := PI + rg.randf_range(-0.5, 0.5)
			var q := p + Vector3(rg.randf_range(-1.7, 1.7), 0, rg.randf_range(-0.9, 1.1))
			q.y = areia_y(q.x, q.z)
			var cor := Color.html(CORES[rg.randi() % CORES.size()])
			if rg.randf() < 0.5:
				sentada.append(Props.chair(b, Transform3D(Basis(Vector3.UP, a), q), cor))
			else:
				b.color(cor.lerp(Color.WHITE, 0.25), 0.95).mat("lona")
				b.box(q + Vector3.UP * 0.035, Vector3(0.95, 0.02, 1.75), Basis(Vector3.UP, a), 0.0)
				if rg.randf() < 0.45:
					pe.append(Transform3D(Basis(Vector3.UP, rg.randf() * TAU), q + Vector3(0.9, 0, 0)))
	for i in 34:
		var x := rg.randf_range(-150.0, 150.0)
		var z := COSTA + rg.randf_range(1.0, 9.0)
		pe.append(Transform3D(Basis(Vector3.UP, (PI * 0.5 if i % 2 else -PI * 0.5) + rg.randf_range(-0.5, 0.5)), Vector3(x, areia_y(x, z), z)))
	# banhistas com água na cintura
	for i in 16:
		var x := rg.randf_range(-110.0, 110.0)
		var z := COSTA - rg.randf_range(5.0, 15.0)
		pe.append(Transform3D(Basis(Vector3.UP, rg.randf() * TAU), Vector3(x, areia_y(x, z), z)))
	add_child(b.node())
	Props.people(self, sentada, true, 91)
	Props.people(self, pe, false, 92)
	for i in CORES.size():
		if sois[i].is_empty():
			continue
		var u := Build.new()
		PropsCampo.umbrella(u, Vector3.ZERO, Color.html(CORES[i]), 1.25)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = u.mesh()
		mm.instance_count = sois[i].size()
		for j in sois[i].size():
			mm.set_instance_transform(j, sois[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Build.material()
		add_child(mi)
	for x: float in [-46.0, 58.0, -170.0, 190.0]:
		_posto(Vector3(x, areia_y(x, COSTA + 13.0), COSTA + 13.0))
	# bandeiras de mar liberado e boias da área de banho
	var c := Build.new()
	for i in 13:
		var x := -150.0 + i * 25.0
		c.color(Hud.CORAL if i % 2 else Hud.GOLD, 0.5)
		c.ball(Vector3(x, NIVEL + 0.10, COSTA - 62.0 - 4.0 * sin(i * 1.7)), 0.34, 12)
	add_child(c.node(null, false))


## Posto de salvamento: cabine de madeira sobre pernas, com rampa, telhado e bandeira.
func _posto(p: Vector3) -> void:
	var b := Build.new()
	b.color(Color("#a88c66"), 0.85).mat("madeira")
	for q: Vector2 in [Vector2(-1.2, -1.0), Vector2(1.2, -1.0), Vector2(-1.2, 1.0), Vector2(1.2, 1.0)]:
		b.beam(Vector3(q.x * 1.12, -0.5, q.y * 1.12), Vector3(q.x, 1.9, q.y), 0.14, 0.14)
	b.beam(Vector3(-1.3, 0.3, 1.1), Vector3(1.2, 1.8, 1.0), 0.07, 0.10)
	b.beam(Vector3(1.3, 0.3, -1.1), Vector3(-1.2, 1.8, -1.0), 0.07, 0.10)
	b.box(Vector3(0, 1.96, 0.0), Vector3(3.4, 0.12, 3.0))
	for i in 9:
		b.box(Vector3(0, 1.80 - i * 0.215, 1.62 + i * 0.36), Vector3(1.0, 0.06, 0.38), Basis(Vector3.RIGHT, 0.52))
	b.color(Color("#f0ece0"), 0.75).mat("pintura")
	b.box(Vector3(0, 2.75, 0.45), Vector3(2.3, 1.5, 1.7))
	b.color(Hud.CORAL, 0.7).mat("pintura")
	b.box(Vector3(0, 2.35, 0.45), Vector3(2.34, 0.34, 1.74))
	b.box(Vector3(0, 3.62, 0.15), Vector3(3.2, 0.12, 2.9), Basis(Vector3.RIGHT, 0.07))
	b.color(Color("#26333f"), 0.3)
	b.box(Vector3(0, 2.95, -0.41), Vector3(1.6, 0.6, 0.05))
	b.color(Color("#d8dbe2"), 0.4)
	for sx: float in [-1.65, 1.65]:
		b.tube([Vector3(sx, 2.0, 1.4), Vector3(sx, 2.95, 1.4), Vector3(sx, 2.95, -1.45), Vector3(sx, 2.0, -1.45)], 0.025, 6)
	b.tube([Vector3(-1.65, 2.95, -1.45), Vector3(1.65, 2.95, -1.45)], 0.025, 6)
	b.cyl(Vector3(1.4, 3.6, 1.2), Vector3(1.4, 6.2, 1.2), 0.03, 6)
	b.color(Color("#2f9d5b"), 0.8).mat("lona")
	b.box(Vector3(1.88, 5.85, 1.2), Vector3(0.95, 0.62, 0.02), Basis(Vector3.UP, 0.18), 0.0)
	var n := b.node()
	n.position = p
	add_child(n)


## Calçadão de pedra em ondas, ciclovia, quiosques, postes, coqueiros e a primeira fila de prédios da avenida.
func _calcadao(rg: RandomNumberGenerator) -> void:
	var y := 0.52
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/calcadao.gdshader")
	var pm := PlaneMesh.new()
	pm.size = Vector2(1500, 9)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3(0, y, 70.0)
	add_child(mi)
	Stage.ground(self, "asfalto", Vector2(1500, 26), Vector3(0, y - 0.04, 87.5))
	Stage.ground(self, "concreto", Vector2(1500, 8), Vector3(0, y + 0.02, 104.0))
	Stage.ground(self, "mato", Vector2(1700, 420), Vector3(0, y - 0.10, 312.0))
	var b := Build.new()
	b.color(Color("#d9d4c8"), 0.9).mat("concreto")
	b.box(Vector3(0, y - 0.30, 65.7), Vector3(1500, 0.75, 0.5))
	b.box(Vector3(0, y + 0.02, 74.6), Vector3(1500, 0.16, 0.3))
	for i in 15:
		var x := -210.0 + i * 30.0
		# poste de duas luminárias
		b.color(Color("#5b636c"), 0.5).mat("metal_pintado")
		b.tube([Vector3(x, y, 73.4), Vector3(x, y + 9.0, 73.4)], [0.11, 0.06], 8)
		b.tube([Vector3(x, y + 8.6, 71.6), Vector3(x, y + 9.1, 73.4), Vector3(x, y + 8.6, 75.4)], 0.04, 6)
		b.color(Color("#f3f0e2"), 0.3)
		for dz: float in [-1.9, 2.1]:
			b.box(Vector3(x, y + 8.56, 73.4 + dz), Vector3(0.24, 0.08, 0.62))
	for x: float in [-120.0, -42.0, 38.0, 118.0]:
		_quiosque(b, Vector3(x, y, 70.4))
	add_child(b.node())
	var pal: Array = []
	for i in 62:
		var x := -300.0 + i * 9.8 + rg.randf_range(-1.6, 1.6)
		pal.append(Vector3(x, y - 0.1, 67.4 if i % 2 else 76.8))
	# alguns coqueiros soltos na areia, fora da arena
	for i in 22:
		var x := rg.randf_range(24.0, 150.0) * (1.0 if i % 2 else -1.0)
		var z := rg.randf_range(-20.0, 52.0)
		pal.append(Vector3(x, areia_y(x, z) - 0.1, z))
	Stage.trees(self, pal, "palmeira", 3)
	var moita: Array = []
	for i in 120:
		var x := rg.randf_range(-190.0, 190.0)
		if absf(x) < 22.0:
			x += signf(x) * 22.0
		var z := rg.randf_range(56.0, 64.0)
		moita.append(Vector3(x, areia_y(x, z) - 0.04, z))
	Stage.trees(self, moita, "capim", 6)
	_avenida(rg, y)


func _quiosque(b: Build, p: Vector3) -> void:
	b.color(Color("#e9e2d2"), 0.8).mat("pintura")
	b.box(p + Vector3(0, 0.55, 0), Vector3(4.2, 1.1, 2.6))
	b.color(Color("#1f8f8a"), 0.7).mat("pintura")
	b.box(p + Vector3(0, 1.13, 0), Vector3(4.6, 0.08, 3.0))
	b.color(Color("#7c6448"), 0.8).mat("madeira")
	for q: Vector2 in [Vector2(-2.0, -1.2), Vector2(2.0, -1.2), Vector2(-2.0, 1.2), Vector2(2.0, 1.2)]:
		b.cyl(p + Vector3(q.x, 1.1, q.y), p + Vector3(q.x, 2.7, q.y), 0.06, 7)
	b.color(Color("#b09a6a"), 0.95)
	b.lathe(p + Vector3(0, 2.62, 0), [[3.7, 0.0], [3.6, 0.14], [1.5, 1.15], [0.25, 1.75], [0.0, 1.8]], 14)


## Prédios da orla: janelas, varandas viradas para o mar, alturas e larguras irregulares.
func _avenida(rg: RandomNumberGenerator, y: float) -> void:
	var b := Build.new()
	var x := -330.0
	var tons := ["#d8d0c0", "#c4b8a6", "#e4ddd0", "#b9c0c4", "#cbb79c", "#dccdb8", "#a9b3ba", "#e8dcc8"]
	while x < 330.0:
		var w := rg.randf_range(16.0, 27.0)
		var andares := rg.randi_range(7, 14)
		var h := andares * 3.1 + 1.0
		var d := rg.randf_range(14.0, 20.0)
		var tom := Color.html(tons[rg.randi() % tons.size()])
		var t := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x + w * 0.5, y, 108.0 + d * 0.5))
		ArchCity.back_building(b, t, w, d, h, tom, rg)
		if rg.randf() < 0.75:
			var vao := rg.randi_range(1, 2)
			for f in range(1, andares):
				for k in vao:
					var lx := x + w * (k + 0.5) / vao
					var lw := w / vao - 2.4
					b.color(tom.lightened(0.18), 0.85)
					b.box(Vector3(lx, y + f * 3.1 + 0.02, 107.4), Vector3(lw, 0.16, 1.5), Basis.IDENTITY, 0.0)
					b.color(Color("#8fa6b0") if vao == 2 else tom.darkened(0.12), 0.3)
					b.box(Vector3(lx, y + f * 3.1 + 0.58, 106.7), Vector3(lw, 0.95, 0.06), Basis.IDENTITY, 0.0)
		x += w + (rg.randf_range(1.0, 3.0) if rg.randf() < 0.7 else 13.0)
	add_child(b.node(null, false))


func _barcos_ao_largo(rg: RandomNumberGenerator) -> void:
	for i in 9:
		var b := Build.new()
		var s := rg.randf_range(0.9, 1.6)
		b.color(Color("#f4f3ee"), 0.35)
		b.lathe(Vector3(0, 0.1, 0), [[0.0, -0.5], [0.9, -0.25], [1.25, 0.35], [1.2, 0.55], [0.0, 0.6]], 16, Vector3(3.6, 1.0, 1.0))
		b.color(Color("#a8844e"), 0.6)
		b.box(Vector3(-0.8, 0.85, 0), Vector3(2.6, 0.5, 1.3))
		b.color(Color("#c9ced6"), 0.3)
		b.cyl(Vector3(0.5, 0.5, 0), Vector3(0.5, 12.0, 0), 0.07, 7)
		b.cyl(Vector3(0.5, 1.7, 0), Vector3(-4.0, 1.7, 0.5), 0.05, 6)
		b.color(Color("#fbfaf4") if i % 3 else Color.html(CORES[i % CORES.size()]), 0.8).mat("lona")
		b.prism(PackedVector2Array([Vector2(0.4, 1.9), Vector2(0.4, 11.8), Vector2(-1.6, 6.6), Vector2(-3.9, 1.9)]), 0.02, 0.06)
		b.prism(PackedVector2Array([Vector2(0.7, 10.6), Vector2(4.2, 0.9), Vector2(1.0, 1.4)]), -0.05, -0.01)
		var n := b.node()
		n.scale = Vector3.ONE * s
		n.rotation.y = rg.randf_range(-0.7, 0.7) + (PI if i % 2 else 0.0)
		var p := Vector3(rg.randf_range(-420.0, 420.0), 0, -rg.randf_range(230.0, 640.0))
		add_child(n)
		_barcos.append([n, p, rg.randf() * TAU, 60.0])
