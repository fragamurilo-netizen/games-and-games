class_name Props
extends RefCounted
## Mobília e gente de apoio dos locais de prova: mesa de oficiais, cadeiras, bancos, câmeras de TV, placares,
## escadas, grades e telão central. Tudo em Build (cor no vértice), para um esporte montar o entorno com poucas linhas.
##
## Uso:  var b := Build.new()
##       Props.table(b, Props.xf(Vector3(0, 0, -6), 0.0), 4.0)      # giro em graus; a frente da peça olha para +Z
##       add_child(b.node())
##       Props.people(self, Props.seats_of_table(...), true)

const NAVY := Color("#0B1437")
const CORAL := Color("#FF5A4E")
const GOLD := Color("#FFC83D")
const TEAL := Color("#17C3B2")
const STEEL := Color("#8b93ad")
const DARK := Color("#15192c")


## Transformação de uma peça: posição e giro em graus em volta de Y (0 = frente para +Z).
static func xf(p: Vector3, yaw_deg := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), p)


## Gira para olhar de `p` na direção de `alvo`.
static func facing(p: Vector3, alvo: Vector3) -> Transform3D:
	var d := alvo - p
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), p)


# ------------------------------------------------------------------ móveis

## Giro que deita o plano XY de um perfil no chão (x fica, y do perfil vira -z, a extrusão sobe em y).
static func _flat() -> Basis:
	return Basis(Vector3.RIGHT, -PI * 0.5)


## Garrafa de água de plástico com rótulo e tampa. p = base.
static func bottle(b: Build, p: Vector3, cap := TEAL, h := 0.2) -> void:
	var k := h / 0.2
	b.color(Color(0.78, 0.9, 1.0), 0.12).mat("acrilico")
	b.lathe(p, [[0.0, 0.0], [0.028 * k, 0.002], [0.031 * k, 0.012 * k], [0.031 * k, 0.125 * k], [0.027 * k, 0.14 * k], [0.013 * k, 0.172 * k], [0.013 * k, 0.185 * k]], 12)
	b.color(Color("#f4f6fa"), 0.55).mat("plastico")
	b.lathe(p, [[0.0318 * k, 0.05 * k], [0.0318 * k, 0.105 * k]], 12)
	b.color(cap, 0.5).mat("plastico")
	b.lathe(p, [[0.0155 * k, 0.178 * k], [0.0155 * k, 0.198 * k], [0.013 * k, 0.2 * k], [0.0, 0.2 * k]], 10)


## Cadeira dobrável de oficial ou técnico: tubo cromado dobrado, assento e encosto estofados. Devolve o lugar de quem senta.
static func chair(b: Build, t: Transform3D, col := NAVY) -> Transform3D:
	var o := b.xf
	b.at(t)
	for x: float in [-0.2, 0.2]:
		b.color(STEEL.lightened(0.1), 0.3).mat("cromado")
		# perna da frente sobe até o encosto; perna de trás cruza por baixo do assento
		b.tube([Vector3(x, 0.015, 0.2), Vector3(x, 0.44, -0.15), Vector3(x, 0.86, -0.25)], 0.011, 8)
		b.tube([Vector3(x, 0.015, -0.22), Vector3(x, 0.43, 0.15)], 0.011, 8)
		b.foot(Vector3(x, 0, 0.2), 0.011, 0.025)
		b.foot(Vector3(x, 0, -0.22), 0.011, 0.025)
		b.color(STEEL, 0.4).mat("galvanizado")
		b.rivet(Vector3(x + signf(x) * 0.012, 0.235, 0.018), Vector3(signf(x), 0, 0), 0.008)
	b.color(STEEL.lightened(0.1), 0.3).mat("cromado")
	b.cyl(Vector3(-0.2, 0.12, 0.115), Vector3(0.2, 0.12, 0.115), 0.008, 6)
	b.cyl(Vector3(-0.2, 0.12, -0.135), Vector3(0.2, 0.12, -0.135), 0.008, 6)
	b.tube([Vector3(-0.2, 0.86, -0.25), Vector3(-0.2, 0.9, -0.26), Vector3(0.2, 0.9, -0.26), Vector3(0.2, 0.86, -0.25)], 0.011, 8)
	b.color(col, 0.6).mat("vinil")
	b.rbox(Vector3(0, 0.455, 0.0), Vector3(0.41, 0.05, 0.39), 0.02)
	b.rbox(Vector3(0, 0.73, -0.232), Vector3(0.41, 0.22, 0.035), 0.016, Basis(Vector3.RIGHT, -0.16))
	b.color(col.lightened(0.35), 0.8)
	b.seam([Vector3(-0.185, 0.481, 0.175), Vector3(0.185, 0.481, 0.175), Vector3(0.185, 0.481, -0.175), Vector3(-0.185, 0.481, -0.175), Vector3(-0.185, 0.481, 0.175)], Vector3.UP, 0.014)
	b.at(o)
	# A pose sentada usa a âncora da arquibancada, 3 cm abaixo da
	# superfície. Aqui a almofada fica a 48 cm do piso.
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, -0.02))


## Monitor de mesa (tela virada para -Z da peça) com base, e teclado à frente. p = ponto na mesa.
static func monitor(b: Build, p: Vector3, tint := Color(0.55, 0.78, 1.0)) -> void:
	var r := Basis(Vector3.RIGHT, 0.10)
	b.color(DARK, 0.45).mat("plastico")
	b.rbox(p + Vector3(0, 0.008, 0.02), Vector3(0.22, 0.016, 0.15), 0.007)
	b.box(p + Vector3(0, 0.1, 0.035), Vector3(0.035, 0.19, 0.022), Basis(Vector3.RIGHT, 0.2))
	b.rbox(p + Vector3(0, 0.25, 0.03), Vector3(0.47, 0.29, 0.028), 0.01, r)
	b.rbox(p + Vector3(0, 0.25, 0.052), Vector3(0.2, 0.12, 0.03), 0.012, r)
	# vidro preto da tela e a imagem acesa por dentro
	b.color(Color(0.02, 0.025, 0.035), 0.1).mat("tela")
	b.box(p + r * Vector3(0, 0, -0.0148) + Vector3(0, 0.25, 0.03), Vector3(0.455, 0.275, 0.002), r, 0.0)
	b.color(tint, 0.3).mat("led")
	b.glow = 1.3
	b.box(p + r * Vector3(0, 0.004, -0.0162) + Vector3(0, 0.25, 0.03), Vector3(0.43, 0.245, 0.001), r, 0.0)
	b.glow = 0.0
	# teclado
	b.color(Color("#1c2030"), 0.55).mat("plastico")
	b.rbox(p + Vector3(0.0, 0.009, -0.17), Vector3(0.3, 0.014, 0.1), 0.005, Basis(Vector3.RIGHT, -0.05))
	b.color(Color("#2c3146"), 0.5).mat("plastico")
	for i in 4:
		b.box(p + Vector3(0.0, 0.0175, -0.137 - 0.021 * i), Vector3(0.28, 0.004, 0.016), Basis(Vector3.RIGHT, -0.05), 0.0)


## Microfone de mesa com haste flexível e espuma. p = ponto na mesa.
static func mic(b: Build, p: Vector3) -> void:
	b.color(DARK, 0.5).mat("metal_pintado")
	b.lathe(p, [[0.045, 0.0], [0.045, 0.008], [0.03, 0.016], [0.008, 0.02]], 14)
	b.tube([p + Vector3(0, 0.018, 0), p + Vector3(0, 0.09, -0.005), p + Vector3(0, 0.15, -0.05), p + Vector3(0, 0.17, -0.09)], 0.0045, 6, false, 0.05)
	b.color(Color("#101218"), 0.95).mat("espuma")
	b.ball(p + Vector3(0, 0.176, -0.105), 0.023, 10, Vector3(1, 1, 1.25))


## Mesa de oficiais com saia, monitores, microfones e garrafas. w = largura. Devolve os lugares atrás dela.
## o: {"mon": quantos monitores, "col": cor da saia, "txt": faixa na frente (sem texto: só a listra), "cad": cadeiras}
static func table(b: Build, t: Transform3D, w := 3.0, o: Dictionary = {}) -> Array:
	var old := b.xf
	b.at(t)
	var col: Color = o.get("col", NAVY)
	var d := 0.75
	# tampo laminado com fita de borda e pés dobráveis de tubo
	b.color(Color("#d9dbe2"), 0.45).mat("plastico")
	b.box(Vector3(0, 0.74, 0), Vector3(w, 0.032, d), Basis.IDENTITY, 0.006)
	b.color(Color("#2a2e3c"), 0.5).mat("borracha")
	b.box(Vector3(0, 0.74, 0), Vector3(w + 0.004, 0.02, d + 0.004), Basis.IDENTITY, 0.004)
	b.color(STEEL, 0.4).mat("metal_pintado")
	for x: float in [-w * 0.5 + 0.12, w * 0.5 - 0.12]:
		b.tube([Vector3(x, 0.72, -d * 0.5 + 0.06), Vector3(x, 0.02, -d * 0.5 + 0.06), Vector3(x, 0.02, d * 0.5 - 0.08), Vector3(x, 0.72, d * 0.5 - 0.08)], 0.014, 8)
	# saia de tecido com pregas na frente e nos lados
	b.color(col, 0.9).mat("tecido")
	var np := maxi(8, int(w / 0.06))
	var pf := PackedVector2Array()
	for i in np + 1:
		pf.append(Vector2(-w * 0.5 + w * i / np, -(d * 0.5 + 0.004) - (0.014 if i % 2 == 0 else 0.0)))
	b.at(t * Transform3D(_flat(), Vector3.ZERO))
	b.sheet(pf, 0.02, 0.724, 0.004)
	for sx: float in [-1.0, 1.0]:
		var ps := PackedVector2Array()
		var ns := maxi(4, int(d / 0.05))
		for i in ns + 1:
			ps.append(Vector2(sx * (w * 0.5 + 0.004 + (0.014 if i % 2 == 0 else 0.0)), -d * 0.5 + d * i / ns))
		b.sheet(ps, 0.02, 0.724, 0.004)
	b.at(t)
	# faixa da frente (lona impressa) e filete
	b.color(o.get("faixa", CORAL), 0.6).mat("lona")
	b.box(Vector3(0, 0.62, d * 0.5 + 0.013), Vector3(w, 0.10, 0.004), Basis.IDENTITY, 0.0)
	b.color(GOLD, 0.6).mat("lona")
	b.box(Vector3(0, 0.555, d * 0.5 + 0.013), Vector3(w, 0.02, 0.004), Basis.IDENTITY, 0.0)
	var n := maxi(1, int(o.get("cad", int(w / 0.85))))
	var mon := int(o.get("mon", n))
	var seats: Array = []
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w / n)
		if i < mon:
			monitor(b, Vector3(x, 0.756, 0.08))
		else:
			# prancheta com papel e caneta
			b.color(Color("#3a3f52"), 0.6).mat("plastico")
			b.box(Vector3(x, 0.759, -0.05), Vector3(0.23, 0.005, 0.32), Basis(Vector3.UP, 0.2), 0.0)
			b.color(Color("#f4f4ee"), 0.85).mat("pintura")
			b.box(Vector3(x, 0.7625, -0.05), Vector3(0.21, 0.003, 0.297), Basis(Vector3.UP, 0.2), 0.0)
			b.color(STEEL, 0.3).mat("cromado")
			b.box(Vector3(x, 0.766, -0.05) + Basis(Vector3.UP, 0.2) * Vector3(0, 0, -0.14), Vector3(0.09, 0.006, 0.02), Basis(Vector3.UP, 0.2), 0.002)
			b.color(Color("#1c4fa0"), 0.4).mat("plastico")
			b.cyl(Vector3(x + 0.14, 0.762, -0.1), Vector3(x + 0.16, 0.762, 0.03), 0.0045, 6)
		mic(b, Vector3(x + 0.28, 0.756, -0.12))
		bottle(b, Vector3(x - 0.3, 0.756, -0.2), TEAL)
		seats.append(chair(b, t * Transform3D(Basis.IDENTITY, Vector3(x, 0, -0.62)), col))
		b.at(t)
	b.at(old)
	return seats


## Banco de reservas com encosto: estrutura de metalon, conchas de plástico. Devolve os lugares (um a cada 0,55 m).
static func bench(b: Build, t: Transform3D, w := 5.0, col := TEAL, cover := false) -> Array:
	var old := b.xf
	b.at(t)
	var n := maxi(1, int(w / 0.55))
	b.color(STEEL, 0.4).mat("metal_pintado")
	var nl := int(w / 1.4) + 2
	for i in nl:
		var x := -w * 0.5 + 0.03 + (w - 0.06) * i / float(nl - 1)
		b.beam(Vector3(x, 0.0, 0.17), Vector3(x, 0.43, 0.12), 0.04, 0.04, Vector3.RIGHT)
		b.beam(Vector3(x, 0.0, -0.2), Vector3(x, 0.43, -0.15), 0.04, 0.04, Vector3.RIGHT)
		b.beam(Vector3(x, 0.41, 0.2), Vector3(x, 0.41, -0.2), 0.04, 0.04)
		b.beam(Vector3(x, 0.41, -0.2), Vector3(x, 0.93, -0.285), 0.04, 0.03, Vector3.RIGHT)
		b.box(Vector3(x, 0.006, 0.17), Vector3(0.09, 0.012, 0.09))
		b.box(Vector3(x, 0.006, -0.2), Vector3(0.09, 0.012, 0.09))
		b.bolt(Vector3(x + 0.03, 0.012, 0.17), Vector3.UP, 0.007)
		b.color(STEEL, 0.4).mat("metal_pintado")
	b.beam(Vector3(-w * 0.5, 0.425, 0.0), Vector3(w * 0.5, 0.425, 0.0), 0.05, 0.03)
	b.beam(Vector3(-w * 0.5, 0.7, -0.235), Vector3(w * 0.5, 0.7, -0.235), 0.03, 0.05)
	var seats: Array = []
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w / n)
		var sw := w / n - 0.05
		b.color(col if i % 2 == 0 else col.darkened(0.18), 0.5).mat("plastico")
		# concha: assento com a frente caída e encosto curvo
		b.rbox(Vector3(x, 0.462, 0.0), Vector3(sw, 0.04, 0.42), 0.018)
		b.rbox(Vector3(x, 0.452, 0.2), Vector3(sw, 0.035, 0.07), 0.016, Basis(Vector3.RIGHT, 0.5))
		b.rbox(Vector3(x, 0.72, -0.228), Vector3(sw, 0.36, 0.035), 0.016, Basis(Vector3.RIGHT, -0.16))
		b.rbox(Vector3(x, 0.50, -0.19), Vector3(sw, 0.035, 0.09), 0.016, Basis(Vector3.RIGHT, -0.9))
		seats.append(t * Transform3D(Basis.IDENTITY, Vector3(x, 0.13, 0.0)))
	if cover:
		# cobertura curva de acrílico em arcos de tubo, como nos bancos de campo
		var pr := [Vector2(-0.6, 0.02), Vector2(-0.63, 0.9), Vector2(-0.6, 1.45), Vector2(-0.47, 1.82), Vector2(-0.22, 2.05), Vector2(0.1, 2.14), Vector2(0.45, 2.16)]
		var na := maxi(2, int(w / 1.6) + 1)
		b.color(STEEL.lightened(0.1), 0.38).mat("metal_pintado")
		for i in na:
			var x := -w * 0.5 - 0.05 + (w + 0.1) * i / float(na - 1)
			var path: Array = []
			for q: Vector2 in pr:
				path.append(Vector3(x, q.y, q.x))
			b.tube(path, 0.026, 10, false, -1.0)
			b.box(Vector3(x, 0.006, -0.6), Vector3(0.12, 0.012, 0.12))
		for q: Vector2 in [pr[2], pr[6]]:
			b.cyl(Vector3(-w * 0.5 - 0.05, q.y, q.x), Vector3(w * 0.5 + 0.05, q.y, q.x), 0.018, 8)
		b.color(Color(0.72, 0.86, 0.95), 0.12).mat("acrilico")
		b.sharp = true
		for i in pr.size() - 1:
			var p: Vector2 = pr[i]
			var q: Vector2 = pr[i + 1]
			var cc := Vector3(0, (p.y + q.y) * 0.5, (p.x + q.x) * 0.5 - 0.03)
			var dz := Vector3(0, q.y - p.y, q.x - p.x)
			b.box(cc, Vector3(w, dz.length() + 0.004, 0.006), Basis(Vector3.RIGHT, atan2(dz.z, dz.y)))
		# fechamento lateral
		for sx: float in [-1.0, 1.0]:
			var poly := PackedVector2Array()
			for q: Vector2 in pr:
				poly.append(Vector2(q.x - 0.03, q.y))
			poly.append(Vector2(0.45, 0.9))
			poly.append(Vector2(0.1, 0.02))
			b.at(t * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(sx * (w * 0.5 + 0.05), 0, 0)))
			b.prism(poly, -0.003, 0.003)
		b.at(t)
		b.sharp = false
	b.at(old)
	return seats


## Banquinho de canto: pés cromados com aro de apoio e assento estofado.
static func stool(b: Build, t: Transform3D, col := CORAL) -> void:
	var old := b.xf
	b.at(t)
	b.color(STEEL.lightened(0.15), 0.25).mat("cromado")
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		b.tube([Vector3(cos(a) * 0.19, 0.012, sin(a) * 0.19), Vector3(cos(a) * 0.135, 0.42, sin(a) * 0.135)], 0.011, 8)
		b.foot(Vector3(cos(a) * 0.19, 0, sin(a) * 0.19), 0.011, 0.02)
	b.ring(Vector3(0, 0.16, 0), 0.168, 0.008, Vector3.UP, 20, 6)
	b.color(Color("#20232e"), 0.5).mat("plastico")
	b.lathe(Vector3.ZERO, [[0.0, 0.415], [0.16, 0.415], [0.165, 0.43]], 20)
	b.color(col, 0.55).mat("vinil")
	b.lathe(Vector3.ZERO, [[0.168, 0.43], [0.176, 0.445], [0.176, 0.47], [0.165, 0.487], [0.13, 0.495], [0.0, 0.497]], 20)
	b.color(col.lightened(0.3), 0.8)
	var sp: Array = []
	for i in 25:
		sp.append(Vector3(cos(TAU * i / 24.0) * 0.15, 0.4925, sin(TAU * i / 24.0) * 0.15))
	b.seam(sp, Vector3.UP, 0.012)
	b.at(old)


## Balde com alça, toalha e garrafa.
static func bucket(b: Build, t: Transform3D, col := Color("#d8dbe2")) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.4).mat("galvanizado")
	b.lathe(Vector3.ZERO, [[0.0, 0.012], [0.105, 0.012], [0.11, 0.0], [0.115, 0.004], [0.143, 0.275], [0.15, 0.278], [0.152, 0.288], [0.144, 0.29], [0.138, 0.28], [0.108, 0.02], [0.0, 0.02]], 20)
	for y: float in [0.09, 0.2]:
		b.ring(Vector3(0, y, 0), 0.115 + y * 0.105, 0.003, Vector3.UP, 20, 5)
	var hp: Array = []
	for i in 9:
		var a := PI * i / 8.0
		hp.append(Vector3(cos(a) * 0.15, 0.27 - sin(a) * 0.06, 0.1 * sin(a)))
	b.color(STEEL, 0.35).mat("cromado")
	b.tube(hp, 0.004, 6, false, -1.0)
	b.color(Color("#f2f2ee"), 0.95).mat("carpete")
	b.rbox(Vector3(0.075, 0.292, 0), Vector3(0.2, 0.035, 0.15), 0.014, Basis(Vector3.FORWARD, 0.25))
	b.rbox(Vector3(0.163, 0.2, 0), Vector3(0.03, 0.2, 0.14), 0.012, Basis(Vector3.FORWARD, -0.1))
	b.at(t * Transform3D(Basis(Vector3.FORWARD, 0.07), Vector3(-0.05, 0.1, 0.02)))
	bottle(b, Vector3.ZERO, CORAL, 0.3)
	b.at(old)


## Caixa térmica de bebidas sobre uma mesa baixa.
static func cooler(b: Build, t: Transform3D, col := TEAL) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#e6e6e0"), 0.5).mat("plastico")
	b.box(Vector3(0, 0.30, 0), Vector3(0.9, 0.035, 0.5), Basis.IDENTITY, 0.008)
	b.color(STEEL, 0.4).mat("metal_pintado")
	for x: float in [-0.38, 0.38]:
		b.tube([Vector3(x, 0.29, -0.2), Vector3(x, 0.015, -0.2), Vector3(x, 0.015, 0.2), Vector3(x, 0.29, 0.2)], 0.012, 8)
	b.color(col, 0.5).mat("plastico")
	b.rbox(Vector3(-0.15, 0.495, 0), Vector3(0.5, 0.35, 0.36), 0.03)
	b.color(Color("#f4f4f0"), 0.5).mat("plastico")
	b.rbox(Vector3(-0.15, 0.695, 0), Vector3(0.52, 0.06, 0.38), 0.022)
	b.rbox(Vector3(-0.15, 0.725, 0), Vector3(0.3, 0.02, 0.2), 0.008)
	# alças laterais e torneira
	for sx: float in [-1.0, 1.0]:
		var x := -0.15 + sx * 0.25
		b.tube([Vector3(x, 0.6, -0.09), Vector3(x + sx * 0.04, 0.57, -0.09), Vector3(x + sx * 0.04, 0.57, 0.09), Vector3(x, 0.6, 0.09)], 0.008, 6)
	b.color(Color("#d8d8d2"), 0.45).mat("plastico")
	b.cyl(Vector3(-0.15, 0.38, 0.18), Vector3(-0.15, 0.38, 0.225), 0.014, 8)
	b.box(Vector3(-0.15, 0.40, 0.22), Vector3(0.03, 0.03, 0.012))
	for i in 4:
		bottle(b, Vector3(0.24 + 0.075 * (i % 2), 0.318, -0.1 + 0.11 * (i / 2)), [TEAL, CORAL, GOLD, TEAL][i])
	b.at(old)


## Bolsa de equipamento no chão: lona, zíper, alças e ombreira.
static func bag(b: Build, t: Transform3D, col := NAVY, L := 0.7) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.85).mat("lona")
	var pts: Array = []
	var rr: Array = []
	for i in 9:
		var u := i / 8.0
		pts.append(Vector3(-L * 0.5 + L * u, 0.155, 0))
		rr.append(0.155 * pow(sin(PI * clampf(0.07 + 0.86 * u, 0.0, 1.0)), 0.28))
	b.tube(pts, rr, 16, false, -1.0)
	# zíper em cima e debrum nas pontas
	b.color(Color("#101218"), 0.6).mat("plastico")
	b.box(Vector3(0, 0.309, 0), Vector3(L * 0.78, 0.004, 0.012), Basis.IDENTITY, 0.0)
	b.color(STEEL, 0.3).mat("cromado")
	b.box(Vector3(L * 0.33, 0.314, 0), Vector3(0.022, 0.006, 0.01), Basis.IDENTITY, 0.002)
	b.color(col.lightened(0.45), 0.8).mat("tecido")
	for sx: float in [-1.0, 1.0]:
		b.ring(Vector3(sx * L * 0.36, 0.155, 0), 0.147, 0.004, Vector3.RIGHT, 20, 5)
	# duas alças de mão e a alça de ombro caída
	for sz: float in [-1.0, 1.0]:
		b.tube([Vector3(-L * 0.17, 0.25, sz * 0.105), Vector3(-L * 0.12, 0.33, sz * 0.05), Vector3(0, 0.355, sz * 0.03), Vector3(L * 0.12, 0.33, sz * 0.05), Vector3(L * 0.17, 0.25, sz * 0.105)], 0.009, 6, false, -1.0)
	b.tube([Vector3(-L * 0.4, 0.26, 0.05), Vector3(-L * 0.3, 0.18, 0.2), Vector3(-L * 0.05, 0.02, 0.24), Vector3(L * 0.2, 0.02, 0.22), Vector3(L * 0.36, 0.17, 0.17), Vector3(L * 0.4, 0.26, 0.05)], 0.008, 6, false, -1.0)
	b.at(old)


## Escada de n degraus subindo para -Z (do chão em +Z até a altura h): piso emborrachado e cantoneira no focinho.
static func steps(b: Build, t: Transform3D, w: float, h: float, n := 4, col := Color("#30364f")) -> void:
	var old := b.xf
	b.at(t)
	var sh := h / n
	for i in n:
		var z := (n - 1 - i) * 0.28 + 0.14
		b.color(col if i % 2 == 0 else col.lightened(0.06), 0.85).mat("pintura")
		b.box(Vector3(0, sh * (i + 1) * 0.5, z), Vector3(w, sh * (i + 1), 0.28), Basis.IDENTITY, 0.0)
		b.color(Color("#1a1c24"), 0.9).mat("borracha")
		b.box(Vector3(0, sh * (i + 1) + 0.003, z - 0.01), Vector3(w - 0.02, 0.006, 0.24), Basis.IDENTITY, 0.0)
		b.color(GOLD, 0.45).mat("metal_pintado")
		b.angle(Vector3(-w * 0.5, sh * (i + 1) + 0.006, z + 0.14), Vector3(w * 0.5, sh * (i + 1) + 0.006, z + 0.14), 0.03, 0.004, Vector3.DOWN)
	# laterais de chapa
	b.color(col.darkened(0.25), 0.5).mat("metal_pintado")
	for sx: float in [-1.0, 1.0]:
		var poly := PackedVector2Array([Vector2(n * 0.28 + 0.02, 0), Vector2(n * 0.28 + 0.02, sh + 0.03), Vector2(0.28, h + 0.03), Vector2(-0.0, h + 0.03), Vector2(0.0, 0)])
		b.at(t * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(sx * (w * 0.5 + 0.004), 0, 0)))
		b.prism(poly, -0.004, 0.004)
	b.at(old)


## Grade de contenção de metal galvanizado de a até c (módulos de 2,2 m) com pés chatos e engate.
static func barrier(b: Build, a: Vector3, c: Vector3, h := 1.05) -> void:
	var old := b.xf
	b.at(Transform3D.IDENTITY)
	var L := a.distance_to(c)
	var n := maxi(1, int(roundf(L / 2.2)))
	var dir := (c - a).normalized()
	var up := Vector3.UP
	var side := dir.cross(up)
	b.color(STEEL.lightened(0.15), 0.38).mat("galvanizado")
	for i in n:
		var p := a.lerp(c, i / float(n)) + dir * 0.05
		var q := a.lerp(c, (i + 1.0) / n) - dir * 0.05
		b.tube([p + up * 0.14, p + up * h, q + up * h, q + up * 0.14], 0.019, 8, false, 0.09)
		b.cyl(p + up * 0.2, q + up * 0.2, 0.014, 6)
		for k in 13:
			var m := p.lerp(q, (k + 1.0) / 14.0)
			b.cyl(m + up * 0.2, m + up * (h - 0.01), 0.0065, 6)
		# pés: barra chata atravessada, com um degrau
		for m: Vector3 in [p + dir * 0.12, q - dir * 0.12]:
			b.beam(m - side * 0.28 + up * 0.008, m + side * 0.28 + up * 0.008, 0.045, 0.012, up)
			b.cyl(m + up * 0.012, m + up * 0.2, 0.016, 8)
		# engate: gancho de um lado, olhal do outro
		b.tube([q + up * (h - 0.25), q + up * (h - 0.25) + dir * 0.07, q + up * (h - 0.33) + dir * 0.07], 0.007, 6)
		b.ring(p + up * (h - 0.3) - dir * 0.03, 0.02, 0.005, up, 10, 5)
	b.at(old)


## Poste de cordão (entrada de atletas) com corda de veludo até o próximo.
static func rope_posts(b: Build, pts: Array, col := CORAL) -> void:
	var old := b.xf
	b.at(Transform3D.IDENTITY)
	for i in pts.size():
		var p: Vector3 = pts[i]
		b.color(STEEL.lightened(0.25), 0.2).mat("cromado")
		b.lathe(p, [[0.0, 0.0], [0.16, 0.0], [0.165, 0.008], [0.16, 0.02], [0.09, 0.034], [0.03, 0.045], [0.024, 0.06], [0.024, 0.9], [0.03, 0.905], [0.03, 0.925], [0.024, 0.93], [0.03, 0.95], [0.036, 0.97], [0.03, 0.992], [0.0, 1.0]], 20)
		if i + 1 < pts.size():
			var q: Vector3 = pts[i + 1]
			var d := (q - p).normalized()
			var rope: Array = []
			for k in 11:
				var u := k / 10.0
				rope.append(p.lerp(q, u) + d * (0.04 - 0.08 * u) + Vector3.UP * (0.915 - 0.42 * u * (1.0 - u)))
			b.color(col, 0.95).mat("carpete")
			b.tube(rope, 0.017, 10, false, -1.0)
			b.color(GOLD.darkened(0.15), 0.3).mat("cromado")
			for e: Array in [[rope[0], rope[1]], [rope[10], rope[9]]]:
				var e0: Vector3 = e[0]
				b.cyl(e0, e0.lerp(e[1], 0.35), 0.02, 10)
				b.ring(e0 - d * 0.0, 0.016, 0.004, d, 10, 5)
	b.at(old)


# ------------------------------------------------------------------ TV e imprensa

## Câmera de TV em tripé, virada para +Z da peça. h = altura da lente.
static func tv_cam(b: Build, t: Transform3D, h := 1.55, tilt := 0.0) -> Transform3D:
	var old := b.xf
	b.at(t)
	var top := Vector3(0, h - 0.24, -0.1)
	# tripé de pernas duplas com estrela no chão e sapatas de borracha
	for i in 3:
		var a := TAU * i / 3.0
		var f := Vector3(sin(a) * 0.5, 0.0, cos(a) * 0.5 - 0.1)
		var sd := Vector3(cos(a), 0, -sin(a)) * 0.022
		var mid := f.lerp(top, 0.52)
		b.color(Color("#2a2d38"), 0.45).mat("metal_pintado")
		for s: float in [-1.0, 1.0]:
			b.cyl(mid + sd * s, top + sd * s * 1.6 - Vector3(0, 0.02, 0), 0.011, 8)
		b.color(STEEL, 0.35).mat("metal_escovado")
		b.cyl(f + Vector3(0, 0.03, 0), mid.lerp(top, 0.25), 0.009, 8)
		b.color(DARK, 0.5).mat("plastico")
		b.box(mid, Vector3(0.07, 0.035, 0.03), Basis(Vector3.UP, a))
		b.cyl(f * 0.98 + Vector3(0, 0.035, 0), Vector3(0, 0.05, -0.1), 0.007, 6)
		b.foot(f, 0.014, 0.035)
	b.color(DARK, 0.5).mat("plastico")
	b.lathe(Vector3(0, 0, -0.1), [[0.03, 0.035], [0.035, 0.05], [0.03, 0.065], [0.0, 0.065]], 12)
	# cabeça fluida
	b.color(Color("#1c1f2a"), 0.45).mat("metal_pintado")
	b.lathe(top, [[0.045, -0.03], [0.06, -0.01], [0.062, 0.04], [0.05, 0.06], [0.075, 0.07], [0.075, 0.1], [0.0, 0.1]], 16)
	var r := Basis(Vector3.RIGHT, tilt)
	var c := Vector3(0, h, -0.1)
	b.box(c + r * Vector3(0, -0.115, -0.03), Vector3(0.12, 0.03, 0.3), r)
	# corpo da câmera
	b.color(Color("#262b3f"), 0.5).mat("plastico")
	b.rbox(c + r * Vector3(0, 0.02, -0.06), Vector3(0.21, 0.24, 0.44), 0.022, r)
	b.color(Color("#1a1d2a"), 0.55).mat("plastico")
	b.rbox(c + r * Vector3(0.108, 0.02, -0.06), Vector3(0.012, 0.17, 0.3), 0.005, r)
	b.rbox(c + r * Vector3(-0.108, 0.02, -0.1), Vector3(0.012, 0.13, 0.22), 0.005, r)
	b.box(c + r * Vector3(0, 0.02, -0.29), Vector3(0.15, 0.16, 0.04), r)          # bateria
	b.color(STEEL, 0.4).mat("metal_escovado")
	b.tube([c + r * Vector3(0, 0.14, -0.2), c + r * Vector3(0, 0.185, -0.17), c + r * Vector3(0, 0.185, 0.07), c + r * Vector3(0, 0.14, 0.1)], 0.011, 8)   # alça
	# objetiva: tubo com anéis de foco de borracha, para-sol e vidro
	var zd := r * Vector3(0, 0, 1)
	var lens_o := c + r * Vector3(0, 0.02, 0.16)
	var lb := Basis(r * Vector3(1, 0, 0), zd, r * Vector3(0, -1, 0))
	var keep := b.xf
	b.at(t * Transform3D(lb, lens_o))
	b.color(Color("#15171f"), 0.4).mat("metal_pintado")
	b.lathe(Vector3.ZERO, [[0.06, 0.0], [0.072, 0.01], [0.072, 0.06], [0.076, 0.065], [0.076, 0.14], [0.072, 0.145], [0.078, 0.2], [0.084, 0.26]], 24)
	b.color(Color("#0c0d10"), 0.9).mat("borracha")
	b.lathe(Vector3.ZERO, [[0.0775, 0.075], [0.0785, 0.08], [0.0785, 0.13], [0.0775, 0.135]], 24)
	b.lathe(Vector3.ZERO, [[0.079, 0.16], [0.081, 0.165], [0.082, 0.19], [0.081, 0.195]], 24)
	b.color(Color("#101218"), 0.6).mat("plastico")
	b.lathe(Vector3.ZERO, [[0.084, 0.26], [0.108, 0.37], [0.112, 0.375], [0.108, 0.378], [0.1, 0.37], [0.08, 0.275]], 24)
	b.color(Color(0.06, 0.09, 0.2), 0.06).mat("tela")
	b.lathe(Vector3.ZERO, [[0.079, 0.272], [0.05, 0.283], [0.0, 0.287]], 24)
	b.color(Color(0.35, 0.2, 0.55), 0.06).mat("tela")
	b.lathe(Vector3.ZERO, [[0.03, 0.2865], [0.0, 0.2885]], 16)
	b.at(keep)
	# visor com tela e capuz
	b.color(Color("#262b3f"), 0.5).mat("plastico")
	b.rbox(c + r * Vector3(0.0, 0.225, -0.17), Vector3(0.17, 0.12, 0.16), 0.014, r)
	b.box(c + r * Vector3(0.0, 0.15, -0.12), Vector3(0.04, 0.05, 0.04), r)
	b.color(Color("#101218"), 0.9).mat("borracha")
	b.rbox(c + r * Vector3(0.0, 0.225, -0.265), Vector3(0.16, 0.11, 0.04), 0.012, r)
	b.color(Color(0.45, 0.7, 0.55), 0.3).mat("led")
	b.glow = 1.0
	b.box(c + r * Vector3(0.0, 0.225, -0.2515), Vector3(0.14, 0.085, 0.002), r, 0.0)
	b.glow = 0.0
	# manche com punho de borracha e cabo que desce para o chão
	b.color(STEEL, 0.4).mat("metal_escovado")
	b.cyl(c + r * Vector3(-0.09, -0.11, -0.12), c + r * Vector3(-0.27, -0.2, -0.52), 0.01, 8)
	b.color(Color("#0c0d10"), 0.9).mat("borracha")
	b.cyl(c + r * Vector3(-0.27, -0.2, -0.52), c + r * Vector3(-0.33, -0.23, -0.65), 0.017, 10)
	b.tube([c + r * Vector3(0.05, -0.06, -0.3), Vector3(0.1, h * 0.55, -0.42), Vector3(0.16, 0.04, -0.34), Vector3(0.5, 0.012, -0.5), Vector3(0.9, 0.012, -0.9)], 0.008, 6, false, 0.12)
	b.color(CORAL, 0.4).mat("led")
	b.glow = 1.8
	b.box(c + r * Vector3(0.0, 0.156, 0.165), Vector3(0.035, 0.018, 0.012), r, 0.003)
	b.glow = 0.0
	b.at(old)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.75))


## Plataforma de câmera (praticável de andaime) com guarda-corpo e câmera em cima. Devolve o lugar do operador.
static func cam_tower(b: Build, t: Transform3D, h := 2.2, w := 2.0) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(STEEL, 0.45).mat("galvanizado")
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-w * 0.5, w * 0.5]:
			b.cyl(Vector3(x, 0.02, z), Vector3(x, h + 1.05, z), 0.026, 10)
			b.box(Vector3(x, 0.008, z), Vector3(0.14, 0.016, 0.14))
			# braçadeiras nos nós
			for y: float in [h * 0.5, h - 0.06, h + 0.5, h + 1.0]:
				b.cyl(Vector3(x, y - 0.03, z), Vector3(x, y + 0.03, z), 0.034, 10)
	for y: float in [h * 0.5, h - 0.06, h + 0.5, h + 1.0]:
		for e: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
			if y > h and e[1] == 1 and e[3] == 1:
				continue
			b.cyl(Vector3(e[0] * w * 0.5, y, e[1] * w * 0.5), Vector3(e[2] * w * 0.5, y, e[3] * w * 0.5), 0.02, 8)
	b.cyl(Vector3(-w * 0.5, 0.1, -w * 0.5), Vector3(w * 0.5, h * 0.5, -w * 0.5), 0.016, 8)
	b.cyl(Vector3(-w * 0.5, 0.1, w * 0.5), Vector3(-w * 0.5, h * 0.5, -w * 0.5), 0.016, 8)
	b.cyl(Vector3(w * 0.5, 0.1, -w * 0.5), Vector3(w * 0.5, h * 0.5, w * 0.5), 0.016, 8)
	# piso de compensado em pranchas, com rodapé
	for i in 4:
		b.color(Color("#a8875a") if i % 2 == 0 else Color("#9c7c50"), 0.7).mat("madeira")
		b.box(Vector3((i - 1.5) * (w + 0.1) / 4.0, h, 0), Vector3((w + 0.1) / 4.0 - 0.006, 0.045, w + 0.1))
	b.color(Color("#3a4058"), 0.6).mat("metal_pintado")
	for e: Array in [[0.0, -w * 0.5, w, 0.02], [-w * 0.5, 0.0, 0.02, w], [w * 0.5, 0.0, 0.02, w]]:
		b.box(Vector3(e[0], h + 0.1, e[1]), Vector3(e[2], 0.15, e[3]))
	# faixa de lona na frente, presa com ilhoses
	b.color(NAVY, 0.8).mat("lona")
	b.box(Vector3(0, h * 0.5 + 0.2, w * 0.5 + 0.03), Vector3(w - 0.08, h - 0.5, 0.006), Basis.IDENTITY, 0.0)
	b.color(CORAL, 0.6).mat("lona")
	b.box(Vector3(0, h - 0.15, w * 0.5 + 0.035), Vector3(w - 0.08, 0.12, 0.006), Basis.IDENTITY, 0.0)
	b.color(STEEL.lightened(0.2), 0.3).mat("cromado")
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.5, h - 0.1]:
			b.ring(Vector3(sx * (w * 0.5 - 0.09), y, w * 0.5 + 0.034), 0.012, 0.004, Vector3(0, 0, 1), 10, 5)
	b.at(old)
	return tv_cam(b, t * Transform3D(Basis.IDENTITY, Vector3(0, h + 0.03, 0.35)), 1.5, 0.12)


## Fila de fotógrafos: almofadas no chão. Devolve os lugares (sentados no chão, olhando para +Z da linha).
static func photo_row(b: Build, a: Vector3, c: Vector3, n := 6, look := Vector3.ZERO) -> Array:
	var old := b.xf
	b.at(Transform3D.IDENTITY)
	var out: Array = []
	for i in n:
		var p := a.lerp(c, (i + 0.5) / n)
		var t := facing(p, look)
		b.at(t)
		b.color(Color("#2a2f45"), 0.9).mat("tecido")
		b.rbox(Vector3(0, 0.05, 0), Vector3(0.42, 0.10, 0.42), 0.035)
		# teleobjetiva branca num monopé
		b.color(Color("#1a1c22"), 0.45).mat("metal_pintado")
		b.cyl(Vector3(0.05, 0.02, 0.42), Vector3(0.05, 0.36, 0.41), 0.011, 8)
		b.color(STEEL, 0.35).mat("metal_escovado")
		b.cyl(Vector3(0.05, 0.36, 0.41), Vector3(0.05, 0.6, 0.40), 0.008, 8)
		b.foot(Vector3(0.05, 0, 0.42), 0.011, 0.025)
		b.color(Color("#1a1c22"), 0.5).mat("plastico")
		b.box(Vector3(0.05, 0.615, 0.40), Vector3(0.04, 0.03, 0.06))
		var lb := Basis(Vector3.RIGHT, Vector3(0, 0.075, 0.997).normalized(), Vector3(0, -0.997, 0.075).normalized())
		b.at(t * Transform3D(lb, Vector3(0.05, 0.665, 0.25)))
		b.color(Color("#e8e8ea"), 0.45).mat("metal_pintado")
		b.lathe(Vector3.ZERO, [[0.04, 0.0], [0.045, 0.01], [0.045, 0.1], [0.058, 0.2], [0.066, 0.3], [0.068, 0.36]], 20)
		b.color(Color("#101114"), 0.9).mat("borracha")
		b.lathe(Vector3.ZERO, [[0.047, 0.03], [0.047, 0.08]], 20)
		b.lathe(Vector3.ZERO, [[0.0625, 0.23], [0.0665, 0.29]], 20)
		b.color(Color("#14151a"), 0.6).mat("plastico")
		b.lathe(Vector3.ZERO, [[0.068, 0.36], [0.076, 0.365], [0.078, 0.45], [0.074, 0.45], [0.07, 0.37]], 20)
		b.color(Color(0.08, 0.12, 0.22), 0.06).mat("tela")
		b.lathe(Vector3.ZERO, [[0.068, 0.365], [0.0, 0.372]], 20)
		b.at(t)
		b.color(Color("#17181d"), 0.5).mat("plastico")
		b.rbox(Vector3(0.05, 0.665, 0.2), Vector3(0.14, 0.1, 0.075), 0.012)
		b.rbox(Vector3(0.05, 0.725, 0.2), Vector3(0.06, 0.03, 0.06), 0.008)
		b.rbox(Vector3(0.105, 0.66, 0.225), Vector3(0.035, 0.09, 0.05), 0.012)
		out.append(t * Transform3D(Basis.IDENTITY, Vector3(0, -0.22, 0)))
	b.at(old)
	return out


# ------------------------------------------------------------------ placares

## Placar físico em pé (painel de LED em módulos, moldura, pés com sapata). Devolve {no, face: Transform3D, w, h} para escrever com board_text.
static func scoreboard(parent: Node3D, t: Transform3D, w := 3.2, h := 1.6, feet := 1.4, title := "") -> Dictionary:
	var b := Build.new()
	b.at(t)
	var cy := feet + h * 0.5
	b.color(DARK, 0.5).mat("metal_pintado")
	b.rbox(Vector3(0, cy, -0.09), Vector3(w + 0.16, h + 0.16, 0.16), 0.02)
	# aletas de ventilação e caixa de ligação atrás
	b.color(Color("#0e1120"), 0.6).mat("metal_pintado")
	for i in 5:
		b.box(Vector3(0, cy + (i - 2) * h * 0.16, -0.172), Vector3(w * 0.7, 0.03, 0.012), Basis(Vector3.RIGHT, 0.5))
	b.box(Vector3(w * 0.3, feet + 0.2, -0.19), Vector3(0.3, 0.24, 0.06))
	if feet > 0.05:
		for x: float in [-w * 0.36, w * 0.36]:
			b.color(STEEL, 0.4).mat("metal_pintado")
			b.beam(Vector3(x, 0.02, -0.09), Vector3(x, feet + 0.02, -0.09), 0.09, 0.09, Vector3.RIGHT)
			b.box(Vector3(x, 0.012, -0.09), Vector3(0.5, 0.024, 0.7))
			b.beam(Vector3(x, 0.03, 0.2), Vector3(x, minf(feet, 0.55), -0.05), 0.04, 0.04, Vector3.RIGHT)
			b.beam(Vector3(x, 0.03, -0.38), Vector3(x, minf(feet, 0.55), -0.13), 0.04, 0.04, Vector3.RIGHT)
			for sx: float in [-0.2, 0.2]:
				for sz: float in [-0.3, 0.3]:
					b.bolt(Vector3(x + sx, 0.024, -0.09 + sz), Vector3.UP, 0.011)
		b.color(Color("#0c0d10"), 0.9).mat("borracha")
		b.tube([Vector3(w * 0.3, feet + 0.1, -0.2), Vector3(w * 0.33, 0.3, -0.24), Vector3(w * 0.36 + 0.1, 0.012, -0.36), Vector3(w * 0.5 + 0.6, 0.012, -0.5)], 0.011, 6, false, 0.15)
	# painel de LED em módulos (as emendas aparecem de perto)
	b.color(Color(0.035, 0.05, 0.11), 0.25).mat("led")
	b.glow = 0.35
	b.box(Vector3(0, cy, 0.0), Vector3(w, h, 0.02), Basis.IDENTITY, 0.0)
	b.glow = 0.0
	b.color(Color(0.01, 0.012, 0.02), 0.6).mat("plastico")
	var nm := maxi(2, int(roundf(w / 0.64)))
	for i in range(1, nm):
		b.box(Vector3(-w * 0.5 + w * i / nm, cy, 0.0102), Vector3(0.0025, h, 0.001), Basis.IDENTITY, 0.0)
	var nv := maxi(2, int(roundf(h / 0.64)))
	for i in range(1, nv):
		b.box(Vector3(0, feet + h * i / nv, 0.0102), Vector3(w, 0.0025, 0.001), Basis.IDENTITY, 0.0)
	b.color(CORAL, 0.5).mat("led")
	b.glow = 1.2
	b.box(Vector3(0, feet + h - 0.04, 0.012), Vector3(w, 0.05, 0.004), Basis.IDENTITY, 0.0)
	b.glow = 0.0
	var n := b.node(null, false)
	parent.add_child(n)
	var d := {"no": parent, "face": t * Transform3D(Basis.IDENTITY, Vector3(0, feet + h * 0.5, 0.016)), "w": w, "h": h, "lbl": {}}
	if title != "":
		board_text(d, "titulo", title, Vector2(0, 0.36), 0.12, GOLD)
	return d


## Escreve (ou troca) um texto do placar. pos em fração do painel (-0.5..0.5), size em fração da altura.
static func board_text(d: Dictionary, key: String, text: String, pos := Vector2.ZERO, size := 0.3, col := Color.WHITE) -> void:
	var lbl: Dictionary = d["lbl"]
	var l: Label3D = lbl.get(key)
	if l == null:
		l = Label3D.new()
		l.font = load("res://assets/fonts/destaque.ttf")
		l.shaded = false
		l.double_sided = false
		l.outline_size = 0
		l.render_priority = 1
		(d["no"] as Node3D).add_child(l)
		lbl[key] = l
	var f: Transform3D = d["face"]
	var hh := float(d["h"])
	l.transform = f * Transform3D(Basis.IDENTITY, Vector3(pos.x * float(d["w"]), pos.y * hh, 0))
	l.font_size = 96
	l.pixel_size = hh * size / 96.0
	l.modulate = col
	if l.text != text:
		l.text = text


## A grua pode subir acima do telão. Tire toda a estrutura do quadro
## nesse plano, inclusive o texto e os cabos que cortariam a quadra.
class OverheadScreen extends Node3D:
	var bottom := 0.0

	func _process(_dt: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			visible = to_local(cam.global_position).y < bottom


## Telão central pendurado no teto (cubo de quatro faces com anel de LED embaixo, treliça e cabos de aço).
static func jumbotron(venue: Node3D, c: Vector3, s := 4.2, title := "JOGOS MUNDIAIS 2028") -> Array:
	var parent := OverheadScreen.new()
	parent.bottom = c.y - 0.31 * s - 0.58
	venue.add_child(parent)
	var b := Build.new()
	b.color(DARK, 0.5).mat("metal_pintado")
	b.rbox(c, Vector3(s + 0.3, s * 0.62, s + 0.3), 0.05)
	b.color(Color("#0e1120"), 0.55).mat("metal_pintado")
	b.box(c + Vector3(0, s * 0.31 + 0.06, 0), Vector3(s * 0.9, 0.12, s * 0.9))
	b.box(c + Vector3(0, -s * 0.31 - 0.05, 0), Vector3(s * 0.96, 0.1, s * 0.96))
	# quadro de treliça em cima e cabos de aço com esticador
	b.color(STEEL, 0.45).mat("galvanizado")
	for sg: float in [-1.0, 1.0]:
		Stage.truss(b, c + Vector3(-s * 0.45, s * 0.31 + 0.44, sg * s * 0.4), c + Vector3(s * 0.45, s * 0.31 + 0.44, sg * s * 0.4), 0.3, 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var p := c + Vector3(x * s * 0.4, s * 0.31 + 0.44, z * s * 0.4)
			b.color(STEEL.lightened(0.1), 0.35).mat("galvanizado")
			b.cyl(p, p + Vector3(0, 6.0, 0), 0.014, 6)
			b.cyl(p + Vector3(0, 0.25, 0), p + Vector3(0, 0.55, 0), 0.03, 8)
			b.ring(p + Vector3(0, 0.02, 0), 0.04, 0.012, Vector3(1, 0, 0), 12, 6)
	b.color(Color(0.06, 0.08, 0.16), 0.3).mat("led")
	b.glow = 1.3
	b.ring(c + Vector3(0, -s * 0.31 - 0.25, 0), s * 0.62, 0.18, Vector3.UP, 40, 10)
	b.glow = 0.0
	b.color(CORAL, 0.5).mat("led")
	b.glow = 1.5
	b.ring(c + Vector3(0, -s * 0.31 - 0.25, 0), s * 0.62, 0.19, Vector3.UP, 40, 3)
	b.glow = 0.0
	# caixas de som nos cantos de baixo
	b.color(Color("#15171f"), 0.6).mat("plastico")
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		b.rbox(c + Vector3(cos(a) * s * 0.6, -s * 0.31 - 0.02, sin(a) * s * 0.6), Vector3(0.5, 0.36, 0.34), 0.03, Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.5))
	parent.add_child(b.node(null, false))
	var faces: Array = []
	for i in 4:
		var t := Transform3D(Basis(Vector3.UP, PI * 0.5 * i), c) * Transform3D(Basis.IDENTITY, Vector3(0, 0, s * 0.5 + 0.16))
		var fb := Build.new()
		fb.at(t)
		fb.color(Color(0.04, 0.06, 0.14), 0.25).mat("led")
		fb.glow = 0.5
		fb.box(Vector3.ZERO, Vector3(s, s * 0.54, 0.02), Basis.IDENTITY, 0.0)
		fb.glow = 0.0
		fb.color(Color(0.01, 0.012, 0.02), 0.6).mat("plastico")
		var nm := maxi(2, int(roundf(s / 0.64)))
		for k in range(1, nm):
			fb.box(Vector3(-s * 0.5 + s * k / nm, 0, 0.0102), Vector3(0.003, s * 0.54, 0.001), Basis.IDENTITY, 0.0)
		parent.add_child(fb.node(null, false))
		var d := {"no": parent, "face": t * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.016)), "w": s, "h": s * 0.54, "lbl": {}}
		board_text(d, "titulo", title, Vector2(0, 0.34), 0.13, GOLD)
		faces.append(d)
	return faces


## Escreve o mesmo texto nas quatro faces do telão.
static func jumbo_text(faces: Array, key: String, text: String, pos := Vector2.ZERO, size := 0.3, col := Color.WHITE) -> void:
	for d: Dictionary in faces:
		board_text(d, key, text, pos, size, col)


# ------------------------------------------------------------------ gente de apoio

## Pessoas de apoio (oficiais, técnicos, fotógrafos) nos lugares dados. Usa os corpos do público, sem torcer.
static func people(parent: Node3D, seats: Array, seated := true, sd := 23) -> void:
	if not Sport.draw_anim or seats.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var ppl := Stage._people()
	var by: Dictionary = {}
	for t: Transform3D in seats:
		var k := rng.randi() % ppl.size()
		if not by.has(k):
			by[k] = []
		by[k].append(t)
	for k: int in by:
		var list: Array = by[k]
		var mm := Stage.audience_instances(ppl[k][0], list.size())
		for i in list.size():
			var t: Transform3D = list[i]
			var s := rng.randf_range(0.96, 1.04)
			mm.set_instance_transform(i, Transform3D(t.basis.scaled(Vector3(s, s, s)), t.origin + Vector3.UP * (0.0 if seated else 0.30 * s)))
			# energia 1: nunca aplaude nem levanta; tom escuro de roupa
			mm.set_instance_custom_data(i, Color(rng.randf(), 1.0 * (1.0 if seated else -1.0), pow(rng.randf(), 1.5), rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ppl[k][1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mi)


## Mesa de oficiais completa, com gente sentada. Devolve os lugares.
static func officials(parent: Node3D, t: Transform3D, w := 3.0, o: Dictionary = {}) -> Array:
	var b := Build.new()
	var seats := table(b, t, w, o)
	parent.add_child(b.node())
	people(parent, seats, true, int(o.get("sd", 23)) + int(t.origin.x * 7.0) + int(t.origin.z * 3.0))
	return seats


## Câmera de TV com operador em pé atrás.
static func camera_crew(parent: Node3D, t: Transform3D, tower := 0.0) -> void:
	var b := Build.new()
	var op := cam_tower(b, t, tower) if tower > 0.1 else tv_cam(b, t)
	parent.add_child(b.node())
	people(parent, [op], false, 5 + int(t.origin.x * 3.0))


## Entorno padrão de ginásio: telão central, torres de câmera nos cantos, câmeras de chão e fotógrafos.
## hw, hd = meia largura e meia profundidade livres (as mesmas de Stage.arena). Devolve as faces do telão.
static func arena_kit(parent: Node3D, hw: float, hd: float, o: Dictionary = {}) -> Array:
	var H := float(o.get("height", 13.0 + float(o.get("rows", 14)) * 0.35))
	var faces := jumbotron(parent, Vector3(0, H - 5.2, 0), clampf(minf(hw, hd) * 0.42, 3.2, 5.0), str(o.get("title", "JOGOS MUNDIAIS 2028")))
	var b := Build.new()
	var ops: Array = []
	# câmeras nos quatro cantos, no chão, viradas para o centro
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(sx * (hw - 1.1), 0, sz * (hd - 1.1))
			ops.append(tv_cam(b, facing(p, Vector3.ZERO)))
	# câmera principal elevada no meio do lado de trás (a câmera do jogo fica do lado +Z)
	if bool(o.get("tower", true)):
		ops.append(cam_tower(b, facing(Vector3(0, 0, -(hd - 1.3)), Vector3.ZERO), 1.6, 1.8))
	parent.add_child(b.node())
	people(parent, ops, false, 9)
	return faces
