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

## Cadeira dobrável de oficial ou técnico. Devolve o lugar de quem senta.
static func chair(b: Build, t: Transform3D, col := NAVY) -> Transform3D:
	var o := b.xf
	b.at(t)
	b.color(STEEL, 0.4)
	for x: float in [-0.2, 0.2]:
		b.cyl(Vector3(x, 0, 0.18), Vector3(x, 0.44, -0.16), 0.012, 5)
		b.cyl(Vector3(x, 0, -0.2), Vector3(x, 0.44, 0.14), 0.012, 5)
		b.cyl(Vector3(x, 0.44, -0.18), Vector3(x, 0.86, -0.24), 0.012, 5)
	b.color(col, 0.75)
	b.box(Vector3(0, 0.45, 0), Vector3(0.42, 0.035, 0.40))
	b.box(Vector3(0, 0.72, -0.225), Vector3(0.42, 0.24, 0.03), Basis(Vector3.RIGHT, -0.14))
	b.at(o)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, -0.02))


## Mesa de oficiais com saia, monitores, microfones e garrafas. w = largura. Devolve os lugares atrás dela.
## o: {"mon": quantos monitores, "col": cor da saia, "txt": faixa na frente (sem texto: só a listra), "cad": cadeiras}
static func table(b: Build, t: Transform3D, w := 3.0, o: Dictionary = {}) -> Array:
	var old := b.xf
	b.at(t)
	var col: Color = o.get("col", NAVY)
	var d := 0.75
	b.color(Color("#d9dbe2"), 0.5)
	b.box(Vector3(0, 0.74, 0), Vector3(w, 0.04, d))
	b.color(col, 0.85)
	b.box(Vector3(0, 0.36, d * 0.5 - 0.02), Vector3(w, 0.72, 0.03))
	b.box(Vector3(-w * 0.5 + 0.015, 0.36, 0), Vector3(0.03, 0.72, d))
	b.box(Vector3(w * 0.5 - 0.015, 0.36, 0), Vector3(0.03, 0.72, d))
	b.color(o.get("faixa", CORAL), 0.6)
	b.box(Vector3(0, 0.62, d * 0.5), Vector3(w, 0.10, 0.012))
	b.color(GOLD, 0.6)
	b.box(Vector3(0, 0.555, d * 0.5), Vector3(w, 0.02, 0.012))
	var n := maxi(1, int(o.get("cad", int(w / 0.85))))
	var mon := int(o.get("mon", n))
	var seats: Array = []
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w / n)
		if i < mon:
			# monitor virado para quem senta (atrás da mesa, em -Z)
			b.color(DARK, 0.4)
			b.box(Vector3(x, 0.77, 0.10), Vector3(0.20, 0.02, 0.14))
			b.box(Vector3(x, 0.86, 0.12), Vector3(0.03, 0.16, 0.03))
			b.box(Vector3(x, 1.02, 0.12), Vector3(0.46, 0.29, 0.03), Basis(Vector3.RIGHT, 0.10))
			b.color(Color(0.55, 0.78, 1.0), 0.3)
			b.glow = 1.4
			b.box(Vector3(x, 1.02, 0.102), Vector3(0.42, 0.25, 0.004), Basis(Vector3.RIGHT, 0.10))
			b.glow = 0.0
		else:
			b.color(Color("#f4f4ee"), 0.8)
			b.box(Vector3(x, 0.765, -0.05), Vector3(0.21, 0.006, 0.30), Basis(Vector3.UP, 0.2))
		# microfone e garrafa
		b.color(DARK, 0.5)
		b.cyl(Vector3(x + 0.28, 0.76, -0.12), Vector3(x + 0.28, 0.90, -0.20), 0.008, 5)
		b.ball(Vector3(x + 0.28, 0.91, -0.21), 0.022, 6)
		b.color(Color(0.75, 0.9, 1.0), 0.2)
		b.cyl(Vector3(x - 0.3, 0.76, -0.2), Vector3(x - 0.3, 0.93, -0.2), 0.028, 7)
		b.color(TEAL, 0.5)
		b.cyl(Vector3(x - 0.3, 0.93, -0.2), Vector3(x - 0.3, 0.955, -0.2), 0.016, 6)
		seats.append(chair(b, t * Transform3D(Basis.IDENTITY, Vector3(x, 0, -0.62)), col))
		b.at(t)
	b.at(old)
	return seats


## Banco de reservas com encosto. Devolve os lugares (um a cada 0,55 m).
static func bench(b: Build, t: Transform3D, w := 5.0, col := TEAL, cover := false) -> Array:
	var old := b.xf
	b.at(t)
	var n := maxi(1, int(w / 0.55))
	b.color(STEEL, 0.4)
	for i in int(w / 1.4) + 2:
		var x := -w * 0.5 + w * i / float(int(w / 1.4) + 1)
		b.box(Vector3(x, 0.22, 0), Vector3(0.05, 0.44, 0.42))
		b.box(Vector3(x, 0.66, -0.22), Vector3(0.05, 0.50, 0.04), Basis(Vector3.RIGHT, -0.16))
	var seats: Array = []
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w / n)
		b.color(col if i % 2 == 0 else col.darkened(0.18), 0.6)
		b.box(Vector3(x, 0.46, 0.0), Vector3(w / n - 0.04, 0.05, 0.42))
		b.box(Vector3(x, 0.74, -0.235), Vector3(w / n - 0.04, 0.34, 0.04), Basis(Vector3.RIGHT, -0.16))
		seats.append(t * Transform3D(Basis.IDENTITY, Vector3(x, 0.13, 0.0)))
	if cover:
		# cobertura curva de acrílico, como nos bancos de campo
		b.color(STEEL, 0.4)
		for x: float in [-w * 0.5 - 0.05, w * 0.5 + 0.05]:
			b.tube([Vector3(x, 0, -0.55), Vector3(x, 1.5, -0.6), Vector3(x, 2.0, -0.3), Vector3(x, 2.15, 0.45)], 0.03, 6)
		b.color(Color(0.72, 0.86, 0.95), 0.15)
		var pr := [Vector2(-0.6, 0.2), Vector2(-0.62, 1.5), Vector2(-0.3, 2.0), Vector2(0.45, 2.15)]
		for i in pr.size() - 1:
			var p: Vector2 = pr[i]
			var q: Vector2 = pr[i + 1]
			b.quad(Vector3(-w * 0.5, p.y, p.x), Vector3(-w * 0.5, q.y, q.x), Vector3(w * 0.5, q.y, q.x), Vector3(w * 0.5, p.y, p.x))
			b.quad(Vector3(w * 0.5, p.y, p.x - 0.02), Vector3(w * 0.5, q.y, q.x - 0.02), Vector3(-w * 0.5, q.y, q.x - 0.02), Vector3(-w * 0.5, p.y, p.x - 0.02))
	b.at(old)
	return seats


## Banquinho de canto.
static func stool(b: Build, t: Transform3D, col := CORAL) -> void:
	var old := b.xf
	b.at(t)
	b.color(STEEL, 0.4)
	for a: float in [0.0, TAU / 3.0, 2.0 * TAU / 3.0]:
		b.cyl(Vector3(cos(a) * 0.17, 0, sin(a) * 0.17), Vector3(cos(a) * 0.11, 0.44, sin(a) * 0.11), 0.012, 5)
	b.color(col, 0.6)
	b.cyl(Vector3(0, 0.44, 0), Vector3(0, 0.49, 0), 0.17, 12)
	b.at(old)


## Balde com toalha e garrafa.
static func bucket(b: Build, t: Transform3D, col := Color("#d8dbe2")) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.4)
	b.lathe(Vector3.ZERO, [[0.11, 0.0], [0.14, 0.28], [0.145, 0.29]], 12)
	b.color(Color("#f2f2ee"), 0.95)
	b.box(Vector3(0.06, 0.30, 0), Vector3(0.20, 0.03, 0.14), Basis(Vector3.FORWARD, 0.25))
	b.color(Color(0.75, 0.9, 1.0), 0.2)
	b.cyl(Vector3(-0.05, 0.1, 0.02), Vector3(-0.07, 0.40, 0.03), 0.03, 7)
	b.at(old)


## Caixa térmica de bebidas sobre uma mesa baixa.
static func cooler(b: Build, t: Transform3D, col := TEAL) -> void:
	var old := b.xf
	b.at(t)
	b.color(STEEL, 0.5)
	b.box(Vector3(0, 0.30, 0), Vector3(0.9, 0.04, 0.5))
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.2, 0.2]:
			b.cyl(Vector3(x, 0, z), Vector3(x, 0.3, z), 0.015, 5)
	b.color(col, 0.5)
	b.box(Vector3(-0.15, 0.50, 0), Vector3(0.48, 0.36, 0.36))
	b.color(Color("#f4f4f0"), 0.5)
	b.box(Vector3(-0.15, 0.70, 0), Vector3(0.50, 0.05, 0.38))
	b.color(Color(0.75, 0.9, 1.0), 0.2)
	for i in 4:
		b.cyl(Vector3(0.22 + 0.07 * (i % 2), 0.32, -0.1 + 0.1 * (i / 2)), Vector3(0.22 + 0.07 * (i % 2), 0.52, -0.1 + 0.1 * (i / 2)), 0.028, 6)
	b.at(old)


## Bolsa de equipamento no chão.
static func bag(b: Build, t: Transform3D, col := NAVY, L := 0.7) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.85)
	b.tube([Vector3(-L * 0.5, 0.15, 0), Vector3(-L * 0.42, 0.16, 0), Vector3(L * 0.42, 0.16, 0), Vector3(L * 0.5, 0.15, 0)], [0.08, 0.15, 0.15, 0.08], 8)
	b.color(col.lightened(0.5), 0.6)
	b.tube([Vector3(-L * 0.2, 0.28, 0), Vector3(0, 0.36, 0.02), Vector3(L * 0.2, 0.28, 0)], 0.012, 5)
	b.at(old)


## Escada de n degraus subindo para -Z (do chão em +Z até a altura h).
static func steps(b: Build, t: Transform3D, w: float, h: float, n := 4, col := Color("#30364f")) -> void:
	var old := b.xf
	b.at(t)
	var sh := h / n
	for i in n:
		b.color(col if i % 2 == 0 else col.lightened(0.06), 0.85)
		b.box(Vector3(0, sh * (i + 0.5) * 1.0 - sh * 0.0, (n - 1 - i) * 0.28 + 0.14), Vector3(w, sh * (i + 1) * 0.0 + sh, 0.28))
		if i > 0:
			b.box(Vector3(0, sh * i * 0.5, (n - 1 - i) * 0.28 + 0.14), Vector3(w, sh * i, 0.28))
	b.color(GOLD, 0.6)
	for i in n:
		b.box(Vector3(0, sh * (i + 1) + 0.002, (n - 1 - i) * 0.28 + 0.265), Vector3(w, 0.004, 0.03))
	b.at(old)


## Grade de contenção de metal de a até c (módulos de 2,2 m).
static func barrier(b: Build, a: Vector3, c: Vector3, h := 1.05) -> void:
	var old := b.xf
	b.at(Transform3D.IDENTITY)
	var L := a.distance_to(c)
	var n := maxi(1, int(roundf(L / 2.2)))
	b.color(STEEL.lightened(0.15), 0.35)
	for i in n:
		var p := a.lerp(c, i / float(n)) + (c - a).normalized() * 0.05
		var q := a.lerp(c, (i + 1.0) / n) - (c - a).normalized() * 0.05
		var up := Vector3.UP
		b.tube([p + up * 0.02, p + up * h, q + up * h, q + up * 0.02], 0.02, 5)
		b.cyl(p + up * 0.18, q + up * 0.18, 0.014, 5)
		for k in 9:
			var m := p.lerp(q, (k + 1.0) / 10.0)
			b.cyl(m + up * 0.18, m + up * h, 0.008, 4)
		var side := (c - a).normalized().cross(up) * 0.25
		for m: Vector3 in [p, q]:
			b.cyl(m - side + up * 0.02, m + side + up * 0.02, 0.016, 5)
	b.at(old)


## Poste de cordão (entrada de atletas) com fita até o próximo.
static func rope_posts(b: Build, pts: Array, col := CORAL) -> void:
	var old := b.xf
	b.at(Transform3D.IDENTITY)
	for i in pts.size():
		var p: Vector3 = pts[i]
		b.color(STEEL.lightened(0.2), 0.3)
		b.lathe(p, [[0.15, 0.0], [0.15, 0.02], [0.02, 0.05], [0.02, 0.92], [0.035, 0.95], [0.0, 0.98]], 10)
		if i + 1 < pts.size():
			var q: Vector3 = pts[i + 1]
			b.color(col, 0.7)
			b.tube([p + Vector3.UP * 0.9, p.lerp(q, 0.5) + Vector3.UP * 0.80, q + Vector3.UP * 0.9], 0.018, 5)
	b.at(old)


# ------------------------------------------------------------------ TV e imprensa

## Câmera de TV em tripé, virada para +Z da peça. h = altura da lente.
static func tv_cam(b: Build, t: Transform3D, h := 1.55, tilt := 0.0) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(DARK, 0.5)
	for a: float in [0.0, TAU / 3.0, 2.0 * TAU / 3.0]:
		b.cyl(Vector3(sin(a) * 0.45, 0, cos(a) * 0.45 - 0.1), Vector3(0, h - 0.22, -0.1), 0.02, 5)
	b.cyl(Vector3(0, h - 0.22, -0.1), Vector3(0, h - 0.10, -0.1), 0.05, 8)
	var r := Basis(Vector3.RIGHT, tilt)
	var c := Vector3(0, h, -0.1)
	b.color(Color("#262b3f"), 0.45)
	b.box(c + r * Vector3(0, 0.02, -0.05), Vector3(0.22, 0.24, 0.46), r)
	b.color(DARK, 0.3)
	b.tube([c + r * Vector3(0, 0.02, 0.18), c + r * Vector3(0, 0.02, 0.44), c + r * Vector3(0, 0.02, 0.56)], [0.075, 0.085, 0.10], 10)
	b.color(Color(0.25, 0.35, 0.6), 0.1)
	b.cyl(c + r * Vector3(0, 0.02, 0.56), c + r * Vector3(0, 0.02, 0.565), 0.085, 10)
	b.color(Color("#262b3f"), 0.45)
	b.box(c + r * Vector3(0.0, 0.22, -0.16), Vector3(0.16, 0.12, 0.20), r)       # visor
	b.cyl(c + r * Vector3(-0.12, -0.08, -0.2), c + r * Vector3(-0.30, -0.22, -0.62), 0.012, 5)
	b.color(CORAL, 0.4)
	b.glow = 1.6
	b.box(c + r * Vector3(0.0, 0.16, 0.19), Vector3(0.03, 0.02, 0.01), r)
	b.glow = 0.0
	b.at(old)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.75))


## Plataforma de câmera (praticável) com guarda-corpo e câmera em cima. Devolve o lugar do operador.
static func cam_tower(b: Build, t: Transform3D, h := 2.2, w := 2.0) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(STEEL, 0.45)
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-w * 0.5, w * 0.5]:
			b.cyl(Vector3(x, 0, z), Vector3(x, h + 1.0, z), 0.035, 6)
	for y: float in [h * 0.5, h + 0.5, h + 1.0]:
		for e: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
			if y > h and e[1] == 1 and e[3] == 1:
				continue
			b.cyl(Vector3(e[0] * w * 0.5, y, e[1] * w * 0.5), Vector3(e[2] * w * 0.5, y, e[3] * w * 0.5), 0.022, 5)
	b.cyl(Vector3(-w * 0.5, 0.1, -w * 0.5), Vector3(w * 0.5, h * 0.5, -w * 0.5), 0.018, 5)
	b.cyl(Vector3(-w * 0.5, 0.1, w * 0.5), Vector3(-w * 0.5, h * 0.5, -w * 0.5), 0.018, 5)
	b.color(Color("#3a4058"), 0.8)
	b.box(Vector3(0, h, 0), Vector3(w + 0.1, 0.06, w + 0.1))
	b.color(NAVY, 0.8)
	b.box(Vector3(0, h * 0.5 + 0.25, w * 0.5 + 0.02), Vector3(w, h - 0.5, 0.02))
	b.color(CORAL, 0.6)
	b.box(Vector3(0, h - 0.1, w * 0.5 + 0.035), Vector3(w, 0.12, 0.012))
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
		b.color(Color("#2a2f45"), 0.9)
		b.box(Vector3(0, 0.05, 0), Vector3(0.42, 0.10, 0.42))
		# teleobjetiva num monopé
		b.color(DARK, 0.4)
		b.cyl(Vector3(0.05, 0, 0.42), Vector3(0.05, 0.62, 0.40), 0.012, 5)
		b.color(Color("#e8e8ea"), 0.5)
		b.tube([Vector3(0.05, 0.66, 0.26), Vector3(0.05, 0.68, 0.50), Vector3(0.05, 0.69, 0.66)], [0.045, 0.06, 0.075], 8)
		b.color(DARK, 0.4)
		b.box(Vector3(0.05, 0.66, 0.2), Vector3(0.13, 0.10, 0.08))
		out.append(t * Transform3D(Basis.IDENTITY, Vector3(0, -0.22, 0)))
	b.at(old)
	return out


# ------------------------------------------------------------------ placares

## Placar físico em pé (painel de LED com moldura e pés). Devolve {no, face: Transform3D, w, h} para escrever com board_text.
static func scoreboard(parent: Node3D, t: Transform3D, w := 3.2, h := 1.6, feet := 1.4, title := "") -> Dictionary:
	var b := Build.new()
	b.at(t)
	b.color(DARK, 0.5)
	b.box(Vector3(0, feet + h * 0.5, -0.09), Vector3(w + 0.16, h + 0.16, 0.16))
	b.color(STEEL, 0.4)
	if feet > 0.05:
		for x: float in [-w * 0.36, w * 0.36]:
			b.cyl(Vector3(x, 0, -0.09), Vector3(x, feet, -0.09), 0.05, 8)
			b.box(Vector3(x, 0.03, -0.09), Vector3(0.5, 0.06, 0.7))
	b.color(Color(0.035, 0.05, 0.11), 0.25)
	b.glow = 0.35
	b.box(Vector3(0, feet + h * 0.5, 0.0), Vector3(w, h, 0.02))
	b.glow = 0.0
	b.color(CORAL, 0.5)
	b.glow = 1.2
	b.box(Vector3(0, feet + h - 0.04, 0.012), Vector3(w, 0.05, 0.004))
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


## Telão central pendurado no teto (cubo de quatro faces com anel de LED embaixo).
static func jumbotron(parent: Node3D, c: Vector3, s := 4.2, title := "JOGOS MUNDIAIS 2028") -> Array:
	var b := Build.new()
	b.color(DARK, 0.5)
	b.box(c, Vector3(s + 0.3, s * 0.62, s + 0.3))
	b.color(STEEL, 0.45)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.cyl(c + Vector3(x * s * 0.4, s * 0.31, z * s * 0.4), c + Vector3(x * s * 0.4, s * 0.31 + 6.0, z * s * 0.4), 0.03, 5)
	b.color(Color(0.06, 0.08, 0.16), 0.3)
	b.glow = 1.3
	b.ring(c + Vector3(0, -s * 0.31 - 0.25, 0), s * 0.62, 0.18, Vector3.UP, 28, 6)
	b.glow = 0.0
	b.color(CORAL, 0.5)
	b.glow = 1.5
	b.ring(c + Vector3(0, -s * 0.31 - 0.25, 0), s * 0.62, 0.19, Vector3.UP, 28, 3)
	b.glow = 0.0
	parent.add_child(b.node(null, false))
	var faces: Array = []
	for i in 4:
		var t := Transform3D(Basis(Vector3.UP, PI * 0.5 * i), c) * Transform3D(Basis.IDENTITY, Vector3(0, 0, s * 0.5 + 0.16))
		var fb := Build.new()
		fb.at(t)
		fb.color(Color(0.04, 0.06, 0.14), 0.25)
		fb.glow = 0.5
		fb.box(Vector3.ZERO, Vector3(s, s * 0.54, 0.02))
		fb.glow = 0.0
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
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = ppl[k][0]
		mm.instance_count = list.size()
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
