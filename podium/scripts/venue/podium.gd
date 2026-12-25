class_name Podium
## Palco da cerimônia de premiação: tablado com carpete, pódio de três degraus, painel de fundo com a marca,
## mastros, flores, mesa das medalhas e luz de palco. O centro do degrau do ouro fica em `o`, virado para +Z.

const H := [0.64, 0.44, 0.30]           # altura dos degraus: ouro, prata, bronze
const X := [0.0, -1.56, 1.56]
const W := 1.5
const D := 1.3
const FLOOR := 0.20                     # altura do tablado
const METAL := ["#e8b93c", "#c4c9d2", "#c07a45"]
const BRAND := ["#ff5a4e", "#f2c230", "#19b5a5", "#7a4fd6"]


## Onde fica o pé de quem sobe no degrau i (0 ouro, 1 prata, 2 bronze).
static func spot(o: Vector3, i: int) -> Vector3:
	return o + Vector3(X[i], FLOOR + H[i], 0.0)


static func build(parent: Node3D, o: Vector3, title := "") -> void:
	var b := Build.new()
	b.at(Transform3D(Basis.IDENTITY, o))
	_deck(b)
	for i in 3:
		_step(b, i)
	_backdrop(b)
	_poles(b)
	_table(b)
	_towers(b)
	parent.add_child(b.node())
	var fl := Build.new()
	fl.at(Transform3D(Basis.IDENTITY, o))
	var rg := RandomNumberGenerator.new()
	rg.seed = 2028
	for x: float in [-4.6, -3.3, 3.3, 4.6]:
		_planter(fl, Vector3(x, FLOOR, 2.55), 0.9, rg)
	for x: float in [-2.75, 2.75]:
		_planter(fl, Vector3(x, FLOOR, -0.15), 0.6, rg)
	for k in 8:
		if k != 3 and k != 4:
			_planter(fl, Vector3(-4.55 + k * 1.3, 0.0, 3.8), 1.0, rg, 0.22)
	parent.add_child(fl.node())
	_texts(parent, o, title)
	_lights(parent, o)


## Tablado: base, saia, carpete com borda, passadeira e dois degraus de acesso.
static func _deck(b: Build) -> void:
	b.color("#0f1533", 0.9)
	b.box(Vector3(0, FLOOR * 0.5, 0.3), Vector3(11.2, FLOOR, 6.6))
	b.color("#c9ccd6", 0.35)
	b.box(Vector3(0, FLOOR - 0.012, 0.3), Vector3(11.28, 0.024, 6.68))
	b.color("#1d2760", 0.98)
	b.box(Vector3(0, FLOOR + 0.004, 0.3), Vector3(10.9, 0.012, 6.3))
	# passadeira até o pódio, com friso dourado
	b.color("#b3263a", 0.98)
	b.box(Vector3(0, FLOOR + 0.011, 2.05), Vector3(2.3, 0.012, 2.8))
	b.color(METAL[0], 0.4)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(1.19 * s, FLOOR + 0.013, 2.05), Vector3(0.05, 0.014, 2.8))
	# degraus de acesso
	b.color("#0f1533", 0.9)
	b.box(Vector3(0, 0.05, 3.78), Vector3(3.2, 0.10, 0.36))
	b.color("#c9ccd6", 0.35)
	b.box(Vector3(0, 0.102, 3.94), Vector3(3.2, 0.012, 0.04))
	# faixa com as cores da marca na saia da frente
	for k in 44:
		b.color(BRAND[k % 4], 0.6)
		b.box(Vector3(-5.5 + (k + 0.5) * 0.25, FLOOR * 0.5, 3.605), Vector3(0.25, FLOOR * 0.55, 0.012))


## Um degrau do pódio: corpo com cantos arredondados, rodapé, tampo de metal com borda, friso de luz e
## painel na frente para o número.
static func _step(b: Build, i: int) -> void:
	var h: float = H[i]
	var x: float = X[i]
	var y0 := FLOOR
	var r := 0.11
	b.color("#f4f5f8", 0.55)
	b.box(Vector3(x, y0 + h * 0.5, -r * 0.5), Vector3(W, h, D - r))
	b.box(Vector3(x, y0 + h * 0.5, D * 0.5 - r * 0.5), Vector3(W - 2.0 * r, h, r))
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(x + s * (W * 0.5 - r), y0, D * 0.5 - r), Vector3(x + s * (W * 0.5 - r), y0 + h, D * 0.5 - r), r, 14)
	# rodapé escuro e recuado
	b.color("#141a3a", 0.6)
	b.box(Vector3(x, y0 + 0.03, 0.0), Vector3(W + 0.02, 0.06, D + 0.02))
	# painel frontal na cor da marca e moldura do número
	b.color(["#1d2760", "#1d2760", "#1d2760"][i], 0.55)
	b.box(Vector3(x, y0 + h * 0.5 + 0.015, D * 0.5 + 0.004), Vector3(W - 0.36, h - 0.17, 0.012))
	b.color(METAL[i], 0.28)
	b.box(Vector3(x, y0 + h - 0.065, D * 0.5 + 0.008), Vector3(W - 0.36, 0.014, 0.014))
	b.box(Vector3(x, y0 + 0.095, D * 0.5 + 0.008), Vector3(W - 0.36, 0.014, 0.014))
	# faixas laterais com as cores da marca
	for k in 4:
		b.color(BRAND[k], 0.5)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(x + s * (W * 0.5 + 0.004), y0 + 0.10 + (h - 0.2) * (k + 0.5) / 4.0, -0.1), Vector3(0.01, (h - 0.2) / 4.0, 0.5))
	# tampo: chapa de metal com borda chanfrada e tapete antiderrapante
	b.color(METAL[i], 0.25)
	b.box(Vector3(x, y0 + h + 0.012, 0.0), Vector3(W + 0.05, 0.024, D + 0.05))
	b.color(Color(METAL[i]).darkened(0.25), 0.3)
	b.box(Vector3(x, y0 + h - 0.008, 0.0), Vector3(W + 0.03, 0.016, D + 0.03))
	b.color("#262b45", 0.98)
	b.box(Vector3(x, y0 + h + 0.026, 0.0), Vector3(W - 0.22, 0.006, D - 0.22))


## Painel de fundo: estrutura de treliça, lona quadriculada com a marca, faixas diagonais e testeira.
static func _backdrop(b: Build) -> void:
	var z := -2.35
	var w := 10.4
	var top := 3.7
	b.color("#aeb3c0", 0.35)
	for s: float in [-1.0, 1.0]:
		for dz: float in [0.0, -0.45]:
			b.cyl(Vector3(s * (w * 0.5 + 0.12), FLOOR, z + dz - 0.1), Vector3(s * (w * 0.5 + 0.12), top + 0.45, z + dz - 0.1), 0.035, 8)
		for k in 9:
			var y := FLOOR + 0.2 + k * 0.45
			b.cyl(Vector3(s * (w * 0.5 + 0.12), y, z - 0.1), Vector3(s * (w * 0.5 + 0.12), y + 0.45, z - 0.55), 0.018, 5)
		b.box(Vector3(s * (w * 0.5 + 0.12), FLOOR + 0.02, z - 0.32), Vector3(0.5, 0.04, 0.9))
	Stage.truss(b, Vector3(-w * 0.5 - 0.12, top + 0.45, z - 0.1), Vector3(w * 0.5 + 0.12, top + 0.45, z - 0.1), 0.4, 0.03)
	# lona: quadros de dois tons
	var cols := 13
	var rows := 5
	var cw := w / cols
	var ch := (top - FLOOR - 0.5) / rows
	for cx in cols:
		for ry in rows:
			b.color("#18215a" if (cx + ry) % 2 == 0 else "#222d70", 0.92)
			b.box(Vector3(-w * 0.5 + (cx + 0.5) * cw, FLOOR + 0.5 + (ry + 0.5) * ch, z), Vector3(cw, ch, 0.03))
	# rodapé e testeira
	b.color("#0f1533", 0.8)
	b.box(Vector3(0, FLOOR + 0.25, z), Vector3(w, 0.5, 0.05))
	b.color("#ff5a4e", 0.6)
	b.box(Vector3(0, top + 0.02, z + 0.01), Vector3(w + 0.1, 0.46, 0.06))
	b.color(METAL[0], 0.3)
	b.box(Vector3(0, top - 0.225, z + 0.02), Vector3(w + 0.1, 0.03, 0.07))
	# faixas diagonais com as cores da marca nas pontas
	for s: float in [-1.0, 1.0]:
		for k in 4:
			b.color(BRAND[k], 0.6)
			var x := s * (w * 0.5 - 0.35 - k * 0.34)
			b.box(Vector3(x, FLOOR + 0.5 + (top - FLOOR - 0.73) * 0.5, z + 0.022), Vector3(0.17, (top - FLOOR - 0.73) * 1.04, 0.012), Basis(Vector3(0, 0, 1), s * -0.2))


## Três mastros atrás do painel, com base, roldana e ponteira.
static func _poles(b: Build) -> void:
	for i in 3:
		var x: float = X[i] * 1.75 - 1.12
		b.color("#dfe3ea", 0.3)
		b.tube([Vector3(x, 0, -5.5), Vector3(x, 4.0, -5.5), Vector3(x, 8.1, -5.5)], [0.05, 0.042, 0.03], 10)
		b.color("#8d93a3", 0.4)
		b.lathe(Vector3(x, 0, -5.5), [[0.0, 0.0], [0.22, 0.0], [0.22, 0.05], [0.09, 0.12], [0.06, 0.3], [0.0, 0.3]], 14)
		b.color(METAL[0], 0.25)
		b.ball(Vector3(x, 8.17, -5.5), 0.075, 12)
		b.color("#f2f2f2", 0.8)
		b.cyl(Vector3(x + 0.045, 0.9, -5.5), Vector3(x + 0.045, 8.0, -5.5), 0.005, 4)


## Mesa das medalhas, com toalha, bandeja e as caixas.
static func _table(b: Build) -> void:
	var c := Vector3(-4.1, FLOOR, 0.9)
	b.color("#f4f5f8", 0.95)
	b.box(c + Vector3(0, 0.40, 0), Vector3(1.3, 0.80, 0.62))
	b.color("#1d2760", 0.95)
	b.box(c + Vector3(0, 0.808, 0), Vector3(1.34, 0.016, 0.66))
	b.color(METAL[0], 0.3)
	b.box(c + Vector3(0, 0.74, 0.312), Vector3(1.3, 0.02, 0.006))
	b.color("#b9bcc6", 0.25)
	b.box(c + Vector3(0, 0.826, 0), Vector3(0.9, 0.014, 0.4))
	var o := b.xf.origin
	for k in 3:
		b.color("#141a3a", 0.5)
		b.box(c + Vector3(-0.28 + k * 0.28, 0.85, 0), Vector3(0.18, 0.035, 0.18))
	for k in 3:
		b.color(METAL[k], 0.25)
		b.at(Transform3D(Basis(Vector3.RIGHT, PI / 2), o + c + Vector3(-0.28 + k * 0.28, 0.872, 0)))
		b.lathe(Vector3.ZERO, [[0.0, -0.004], [0.05, -0.004], [0.054, 0.0], [0.05, 0.004], [0.0, 0.004]], 18)
	b.at(Transform3D(Basis.IDENTITY, o))


## Torres de luz dos dois lados do palco.
static func _towers(b: Build) -> void:
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 6.3, 0, 2.6)
		b.color("#3a3f52", 0.45)
		for dx: float in [-0.14, 0.14]:
			for dz: float in [-0.14, 0.14]:
				b.cyl(p + Vector3(dx, 0, dz), p + Vector3(dx, 5.2, dz), 0.022, 6)
		for k in 13:
			var y := k * 0.4
			b.cyl(p + Vector3(-0.14, y, -0.14), p + Vector3(0.14, y + 0.4, -0.14), 0.012, 4)
			b.cyl(p + Vector3(0.14, y, 0.14), p + Vector3(-0.14, y + 0.4, 0.14), 0.012, 4)
			b.cyl(p + Vector3(-0.14, y, 0.14), p + Vector3(-0.14, y + 0.4, -0.14), 0.012, 4)
			b.cyl(p + Vector3(0.14, y, -0.14), p + Vector3(0.14, y + 0.4, 0.14), 0.012, 4)
		b.box(p + Vector3(0, 0.03, 0), Vector3(0.7, 0.06, 0.7))
		b.box(p + Vector3(0, 5.25, 0), Vector3(1.5, 0.08, 0.12))
		b.color("#1a1c26", 0.4)
		for k in 4:
			var q := p + Vector3(-0.54 + k * 0.36, 5.05, 0)
			b.cyl(q + Vector3(0, 0.1, 0), q + Vector3(-s * 0.16, -0.06, -0.14), 0.085, 12)


## Vaso de flores. w: largura; h: altura do vaso.
static func _planter(b: Build, c: Vector3, w: float, rg: RandomNumberGenerator, h := 0.34) -> void:
	b.color("#e9e6de", 0.7)
	b.box(c + Vector3(0, h * 0.5, 0), Vector3(w, h, 0.3))
	b.color("#bdb8ab", 0.7)
	b.box(c + Vector3(0, h - 0.015, 0), Vector3(w + 0.03, 0.03, 0.33))
	b.color("#2c2118", 0.98)
	b.box(c + Vector3(0, h + 0.002, 0), Vector3(w - 0.05, 0.01, 0.25))
	var n := int(w * 46.0)
	for k in n:
		var p := c + Vector3(rg.randf_range(-0.5, 0.5) * (w - 0.08), h, rg.randf_range(-0.10, 0.10))
		var hh := rg.randf_range(0.07, 0.19)
		var lean := Vector3(rg.randf_range(-0.05, 0.05), 0, rg.randf_range(-0.05, 0.05))
		b.color(Color("#2f6b32").lerp(Color("#4f9440"), rg.randf()), 0.8)
		b.tube([p, p + Vector3(0, hh * 0.6, 0) + lean * 0.4, p + Vector3(0, hh, 0) + lean], [0.006, 0.005, 0.004], 4)
		for l in 2:
			var a := rg.randf() * TAU
			b.ball(p + Vector3(cos(a) * 0.03, hh * rg.randf_range(0.2, 0.75), sin(a) * 0.03), 0.034, 6, Vector3(1.0, 0.25, 0.55))
		var top := p + Vector3(0, hh, 0) + lean
		var fc: Color = [Color("#ff5a4e"), Color("#f2c230"), Color("#ffffff"), Color("#ff8fa3"), Color("#7a4fd6")][rg.randi() % 5]
		var pet := 5 + rg.randi() % 3
		b.color(fc.lerp(Color.WHITE, rg.randf() * 0.2), 0.85)
		for q in pet:
			var a := TAU * q / pet
			b.ball(top + Vector3(cos(a) * 0.014, 0.0, sin(a) * 0.014), 0.013, 6, Vector3(1.0, 0.5, 1.0))
		b.color("#f2c230" if fc != Color("#f2c230") else "#7a3b12", 0.8)
		b.ball(top + Vector3(0, 0.005, 0), 0.007, 6)


## Letras da testeira, da lona e dos degraus.
static func _texts(parent: Node3D, o: Vector3, title: String) -> void:
	var z := -2.35
	Stage.label(parent, "JOGOS MUNDIAIS 2028", o + Vector3(0, 3.72, z + 0.05), 0.30, Color.WHITE, Vector3.ZERO)
	if title != "":
		Stage.label(parent, title, o + Vector3(0, FLOOR + 0.25, z + 0.04), 0.20, Color(METAL[0]), Vector3.ZERO, "texto_forte")
	var cw := 10.4 / 13.0
	var ch := (3.7 - FLOOR - 0.5) / 5.0
	for cx in range(2, 11):
		for ry in 5:
			var p := o + Vector3(-5.2 + (cx + 0.5) * cw, FLOOR + 0.5 + (ry + 0.5) * ch, z + 0.022)
			if (cx + ry) % 2 == 0:
				Stage.label(parent, "PODIUM", p, 0.15, Color(1, 1, 1, 0.92), Vector3.ZERO)
			else:
				Stage.label(parent, "JOGOS\nMUNDIAIS\n2028", p, 0.075, Color(METAL[0]), Vector3.ZERO, "texto_forte")
	for i in 3:
		Stage.label(parent, str(i + 1), o + Vector3(X[i], FLOOR + H[i] * 0.5 + 0.01, D * 0.5 + 0.02), minf(0.46, H[i] * 0.72), Color(METAL[i]), Vector3.ZERO, "numero")


## Luz de palco: um foco por degrau, contraluz e os refletores acesos das torres.
static func _lights(parent: Node3D, o: Vector3) -> void:
	for i in 3:
		var sp := SpotLight3D.new()
		parent.add_child(sp)
		sp.position = o + Vector3(X[i] * 1.6, 6.2, 6.0)
		sp.basis = Basis.looking_at(o + Vector3(X[i], FLOOR + H[i] + 1.0, 0) - sp.position)
		sp.spot_range = 14.0
		sp.spot_angle = 16.0
		sp.spot_attenuation = 0.6
		sp.light_energy = 2.4 if i == 0 else 2.0
		sp.light_color = Color(1.0, 0.96, 0.88)
		sp.shadow_enabled = i == 0
	var rim := SpotLight3D.new()
	parent.add_child(rim)
	rim.position = o + Vector3(0, 4.6, -2.0)
	rim.basis = Basis.looking_at(o + Vector3(0, 1.2, 0.3) - rim.position)
	rim.spot_range = 9.0
	rim.spot_angle = 48.0
	rim.light_energy = 1.6
	rim.light_color = Color(0.72, 0.82, 1.0)
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1.0, 0.97, 0.9)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.95, 0.85)
	lm.emission_energy_multiplier = 3.0
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var d := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.075
			cm.bottom_radius = 0.075
			cm.height = 0.012
			cm.radial_segments = 12
			d.mesh = cm
			d.material_override = lm
			parent.add_child(d)
			var q := o + Vector3(s * 6.3 - 0.54 + k * 0.36, 5.05, 2.6)
			d.position = q + Vector3(-s * 0.165, -0.066, -0.145)
			d.basis = Basis.looking_at(Vector3(-s * 0.16, -0.16, -0.14))
			d.rotate_object_local(Vector3.RIGHT, PI / 2)
	# friso de luz embaixo do tampo de cada degrau
	for i in 3:
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(W - 0.4, 0.012, 0.012)
		d.mesh = bm
		d.material_override = lm
		parent.add_child(d)
		d.position = o + Vector3(X[i], FLOOR + H[i] - 0.03, D * 0.5 + 0.012)
