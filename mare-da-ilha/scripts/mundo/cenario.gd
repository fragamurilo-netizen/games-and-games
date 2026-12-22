class_name Cenario
extends Node3D
## O que o povo põe na praia: palanque da competição, bandeiras, loja, quiosque, casas, guarda-sóis,
## torre de salva-vidas e a torcida. Tudo assentado no relevo.

var rel: Relevo
var mar: Mar
var rng := RandomNumberGenerator.new()
var loja := Vector3.ZERO
var quiosque := Vector3.ZERO
var lugares := {}                 # nome -> posição (o jogador interage perto)
var livres: Array = []            # [x, z, meia largura, meia fundura] sem mato
var gente: Array = []
static var _mats := {}


class Peca extends RefCounted:
	var st := {}
	func _s(m: String) -> SurfaceTool:
		if not st.has(m):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[m] = s
		return st[m]
	func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, cor: Color, uv := Vector2(1, 1)) -> void:
		var s := _s(m)
		var n := (c - a).cross(b - a).normalized()
		for q: Array in [[a, Vector2(0, 0)], [b, Vector2(uv.x, 0)], [c, uv], [a, Vector2(0, 0)], [c, uv], [d, Vector2(0, uv.y)]]:
			s.set_color(cor); s.set_normal(n); s.set_uv(q[1]); s.add_vertex(q[0])
	func caixa(m: String, t: Transform3D, tam: Vector3, cor: Color) -> void:
		var h := tam * 0.5
		var p := []
		for i in 8:
			p.append(t * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		for f: Array in [[4, 5, 7, 6], [1, 0, 2, 3], [5, 1, 3, 7], [0, 4, 6, 2], [6, 7, 3, 2], [0, 1, 5, 4]]:
			quad(m, p[f[0]], p[f[1]], p[f[2]], p[f[3]], cor)
	func bloco(m: String, c: Vector3, tam: Vector3, cor: Color, giro := 0.0) -> void:
		caixa(m, Transform3D(Basis(Vector3.UP, giro), c), tam, cor)
	func barra(m: String, a: Vector3, b: Vector3, r: float, cor: Color) -> void:
		var d := (b - a)
		var y := d.normalized()
		var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		caixa(m, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), Vector3(r * 2, d.length(), r * 2), cor)
	func malha() -> ArrayMesh:
		var out := ArrayMesh.new()
		for k: String in st:
			(st[k] as SurfaceTool).commit(out)
			out.surface_set_material(out.get_surface_count() - 1, Cenario.material(k))
		return out


static func material(k: String) -> Material:
	if _mats.has(k):
		return _mats[k]
	var m: Material
	match k:
		"madeira", "parede", "telhado", "pedra":
			var s := StandardMaterial3D.new()
			s.vertex_color_use_as_albedo = true
			s.albedo_texture = Texturas.de("res://assets/texturas/%s.jpg" % ("gravel_road_diff_1k" if k in ["pedra", "telhado"] else "dirty_concrete_diff_2k"))
			s.albedo_color = Color(1.7, 1.7, 1.7)
			s.uv1_triplanar = true
			s.uv1_world_triplanar = true
			s.uv1_scale = {"madeira": Vector3(0.25, 3.2, 0.25), "parede": Vector3(0.4, 0.4, 0.4), "telhado": Vector3(1.2, 1.2, 1.2), "pedra": Vector3(0.7, 0.7, 0.7)}[k]
			s.roughness = 0.85
			m = s
		"pano":
			var s := ShaderMaterial.new()
			s.shader = load("res://assets/shaders/pano.gdshader")
			m = s
		"metal":
			var s := StandardMaterial3D.new()
			s.vertex_color_use_as_albedo = true
			s.metallic = 0.75; s.roughness = 0.42
			m = s
		"vidro":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.05, 0.08, 0.10); s.metallic = 0.1; s.roughness = 0.06; s.metallic_specular = 0.8
			m = s
		_:
			var s := StandardMaterial3D.new()
			s.vertex_color_use_as_albedo = true
			s.roughness = 0.55
			m = s
	_mats[k] = m
	return m


func montar(r: Relevo, p: Dictionary, festa: bool) -> void:
	rel = r
	mar = r.mar
	rng.seed = hash(str(p["id"]) + "cen")
	var l := float(mar.lado)
	var c: Dictionary = p.get("cenario", {})
	if bool(c.get("sem_praia", false)):
		return
	var recuo := float(c.get("recuo", 34.0))
	if festa:
		_palanque(_chao(l * 26.0, recuo), PI)
		_bandeiras(l * 26.0, recuo - 12.0)
		_tendas(l * 26.0, recuo + 4.0)
	loja = _chao(-l * 30.0, recuo + 14.0)
	_loja(loja)
	quiosque = _chao(-l * 48.0, recuo + 8.0)
	_quiosque(quiosque)
	lugares["loja"] = loja + Vector3(0, 0, -4.4)
	lugares["quiosque"] = quiosque + Vector3(0, 0, -3.4)
	_salva_vidas(_chao(-l * 6.0, recuo - 14.0))
	_guarda_sois(int(c.get("guarda_sois", 16)), recuo - 12.0)
	_casas(int(c.get("casas", 12)), recuo + 34.0, str(c.get("estilo", "tropical")))
	_torcida(int(c.get("torcida", 60)) if festa else int(c.get("banhistas", 12)), recuo - 13.0, festa, l * 26.0)


func _chao(x: float, r: float) -> Vector3:
	var z := mar.praia_z(x) + r
	return Vector3(x, rel.altura(x, z) if rel.tem else mar.chao(x, z), z)


func _por(p: Peca, o: Vector3, giro := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = p.malha()
	mi.position = o
	mi.rotation.y = giro
	add_child(mi)
	return mi


func _palanque(o: Vector3, _g: float) -> void:
	livres.append([o.x, o.z, 14.0, 9.0])
	var p := Peca.new()
	var W := 13.0; var D := 6.5
	var andar := 2.7
	var met := Color(0.72, 0.74, 0.76); var pano := Color("#0d2a38")
	for ix in 6:
		for iz in 3:
			var x := -W * 0.5 + W * ix / 5.0; var z := -D * 0.5 + D * iz / 2.0
			p.barra("metal", Vector3(x, -1.0, z), Vector3(x, andar * 2 + 2.6, z), 0.035, met)
	for a in 3:
		var y := andar * a + (0.35 if a == 0 else 0.0)
		p.bloco("madeira", Vector3(0, y, 0), Vector3(W + 0.4, 0.12, D + 0.4), Color(0.60, 0.52, 0.42))
		if a > 0:
			for h: float in [0.55, 1.05]:
				p.barra("metal", Vector3(-W * 0.5, y + h, -D * 0.5), Vector3(W * 0.5, y + h, -D * 0.5), 0.025, met)
				p.barra("metal", Vector3(-W * 0.5, y + h, -D * 0.5), Vector3(-W * 0.5, y + h, D * 0.5), 0.025, met)
				p.barra("metal", Vector3(W * 0.5, y + h, -D * 0.5), Vector3(W * 0.5, y + h, D * 0.5), 0.025, met)
	for ix in 5:
		var x := -W * 0.5 + W * ix / 5.0
		p.barra("metal", Vector3(x, 0.3, D * 0.5), Vector3(x + W / 5.0, andar, D * 0.5), 0.022, met)
		p.barra("metal", Vector3(x, andar, D * 0.5), Vector3(x + W / 5.0, andar * 2, D * 0.5), 0.022, met)
	# painéis com a marca do circuito
	p.quad("pano", Vector3(-W * 0.5, andar - 0.15, -D * 0.5 - 0.1), Vector3(W * 0.5, andar - 0.15, -D * 0.5 - 0.1), Vector3(W * 0.5, 0.45, -D * 0.5 - 0.1), Vector3(-W * 0.5, 0.45, -D * 0.5 - 0.1), pano, Vector2(3, 1))
	p.quad("pano", Vector3(-W * 0.5, andar * 2 + 0.95, -D * 0.5 - 0.06), Vector3(W * 0.5, andar * 2 + 0.95, -D * 0.5 - 0.06), Vector3(W * 0.5, andar * 2 + 0.1, -D * 0.5 - 0.06), Vector3(-W * 0.5, andar * 2 + 0.1, -D * 0.5 - 0.06), Color("#ff5a36"), Vector2(4, 1))
	# cobertura
	var ty := andar * 2 + 2.6
	for s: float in [-1.0, 1.0]:
		p.quad("tinta", Vector3(-W * 0.5 - 0.6, ty + 0.9, 0), Vector3(W * 0.5 + 0.6, ty + 0.9, 0), Vector3(W * 0.5 + 0.6, ty - 0.1, s * (D * 0.5 + 0.7)), Vector3(-W * 0.5 - 0.6, ty - 0.1, s * (D * 0.5 + 0.7)), Color(0.93, 0.93, 0.92))
		p.quad("tinta", Vector3(W * 0.5 + 0.6, ty + 0.88, 0), Vector3(-W * 0.5 - 0.6, ty + 0.88, 0), Vector3(-W * 0.5 - 0.6, ty - 0.12, s * (D * 0.5 + 0.7)), Vector3(W * 0.5 + 0.6, ty - 0.12, s * (D * 0.5 + 0.7)), Color(0.75, 0.75, 0.75))
	# mesas dos juízes
	for i in 5:
		p.bloco("tinta", Vector3(-W * 0.36 + i * W * 0.18, andar * 2 + 0.8, -D * 0.28), Vector3(1.7, 0.06, 0.6), Color(0.92, 0.92, 0.9))
		p.bloco("vidro", Vector3(-W * 0.36 + i * W * 0.18, andar * 2 + 1.05, -D * 0.24), Vector3(0.55, 0.36, 0.03), Color.WHITE)
	for sx: float in [-1.0, 1.0]:
		p.bloco("vidro", Vector3(sx * (W * 0.5 + 0.2), andar + 1.4, -D * 0.5), Vector3(0.7, 1.4, 0.6), Color.WHITE)
	_por(p, o)


func _bandeiras(x0: float, r: float) -> void:
	var cores := [Color("#ff5a36"), Color("#0d2a38"), Color("#22c7b8"), Color("#ffb52e")]
	for i in 12:
		var o := _chao(x0 + (i - 5.5) * 5.2, r + sin(i * 2.1) * 1.2)
		var p := Peca.new()
		p.barra("metal", Vector3(0, -0.4, 0), Vector3(0.0, 4.4, 0), 0.022, Color(0.85, 0.85, 0.85))
		var cor: Color = cores[i % 4]
		p.quad("pano", Vector3(0.04, 4.35, 0), Vector3(0.95, 4.0, 0), Vector3(0.85, 0.9, 0), Vector3(0.04, 0.8, 0), cor, Vector2(0.4, 1))
		_por(p, o, 0.3)


func _tendas(x0: float, r: float) -> void:
	for i in 4:
		var x := x0 + (17.0 + i * 5.2) * (1.0 if i < 2 else -1.0) - (0.0 if i < 2 else -10.4)
		var o := _chao(x, r + 2.0)
		livres.append([o.x, o.z, 3.4, 3.4])
		var p := Peca.new()
		for sx: float in [-1.5, 1.5]:
			for sz: float in [-1.5, 1.5]:
				p.barra("metal", Vector3(sx, -0.5, sz), Vector3(sx, 2.3, sz), 0.03, Color(0.8, 0.8, 0.8))
		var cor: Color = [Color(0.94, 0.94, 0.93), Color("#0d2a38"), Color("#22c7b8"), Color("#ff5a36")][i]
		var c := Vector3(0, 3.25, 0)
		var q := [Vector3(-1.6, 2.3, -1.6), Vector3(1.6, 2.3, -1.6), Vector3(1.6, 2.3, 1.6), Vector3(-1.6, 2.3, 1.6)]
		for k in 4:
			var a: Vector3 = q[k]; var b: Vector3 = q[(k + 1) % 4]
			p.quad("tinta", b, a, c, c, cor)
			p.quad("tinta", a, b, c, c, cor.darkened(0.25))
			p.quad("tinta", b, a, a - Vector3(0, 0.32, 0), b - Vector3(0, 0.32, 0), cor.darkened(0.05))
			p.quad("tinta", a, b, b - Vector3(0, 0.32, 0), a - Vector3(0, 0.32, 0), cor.darkened(0.25))
		p.bloco("madeira", Vector3(0, 0.75, -1.1), Vector3(2.4, 0.05, 0.7), Color(0.9, 0.9, 0.88))
		_por(p, o)


func _telhado(p: Peca, c: Vector3, w: float, d: float, alt: float, beiral: float, cor: Color) -> void:
	var a := w * 0.5 + beiral; var b := d * 0.5 + beiral
	for s: float in [-1.0, 1.0]:
		var e0 := c + Vector3(-a, alt, 0); var e1 := c + Vector3(a, alt, 0)
		var f0 := c + Vector3(-a, -beiral * alt / (d * 0.5), s * b); var f1 := c + Vector3(a, -beiral * alt / (d * 0.5), s * b)
		if s < 0.0:
			p.quad("telhado", e0, e1, f1, f0, cor); p.quad("madeira", e1 - Vector3(0, 0.12, 0), e0 - Vector3(0, 0.12, 0), f0 - Vector3(0, 0.12, 0), f1 - Vector3(0, 0.12, 0), cor.darkened(0.4))
		else:
			p.quad("telhado", e1, e0, f0, f1, cor); p.quad("madeira", e0 - Vector3(0, 0.12, 0), e1 - Vector3(0, 0.12, 0), f1 - Vector3(0, 0.12, 0), f0 - Vector3(0, 0.12, 0), cor.darkened(0.4))
	for s: float in [-1.0, 1.0]:
		var x := c.x + s * w * 0.5
		p.quad("parede", Vector3(x, c.y, c.z - d * 0.5), Vector3(x, c.y + alt, c.z), Vector3(x, c.y + alt, c.z), Vector3(x, c.y, c.z + d * 0.5), Color(0.8, 0.78, 0.72))
		p.quad("parede", Vector3(x, c.y, c.z + d * 0.5), Vector3(x, c.y + alt, c.z), Vector3(x, c.y + alt, c.z), Vector3(x, c.y, c.z - d * 0.5), Color(0.8, 0.78, 0.72))


func _loja(o: Vector3) -> void:
	livres.append([o.x, o.z, 9.0, 8.0])
	var p := Peca.new()
	var mad := Color(0.66, 0.50, 0.36)
	p.bloco("madeira", Vector3(0, -0.2, -0.6), Vector3(11.0, 1.1, 8.6), Color(0.52, 0.42, 0.32))
	p.bloco("parede", Vector3(0, 1.85, 2.9), Vector3(9.6, 3.0, 0.2), Color(0.42, 0.62, 0.62))
	for s: float in [-1.0, 1.0]:
		p.bloco("parede", Vector3(s * 4.8, 1.85, 0.7), Vector3(0.2, 3.0, 4.6), Color(0.42, 0.62, 0.62))
		p.bloco("parede", Vector3(s * 3.9, 1.85, -1.6), Vector3(1.9, 3.0, 0.2), Color(0.42, 0.62, 0.62))
		p.bloco("vidro", Vector3(s * 3.9, 1.9, -1.72), Vector3(1.3, 1.3, 0.04), Color.WHITE)
	p.bloco("parede", Vector3(0, 3.1, -1.6), Vector3(6.2, 0.5, 0.2), Color(0.42, 0.62, 0.62))
	p.bloco("madeira", Vector3(0, 0.9, 1.0), Vector3(3.4, 1.0, 0.7), mad)
	_telhado(p, Vector3(0, 3.35, 0.4), 10.4, 6.4, 1.7, 1.3, Color(0.55, 0.50, 0.44))
	for i in 5:
		p.barra("madeira", Vector3(-4.8 + i * 2.4, 0.3, -4.4), Vector3(-4.8 + i * 2.4, 2.9, -4.4), 0.07, mad)
	# placa
	p.bloco("madeira", Vector3(0, 3.35, -4.7), Vector3(5.6, 0.9, 0.08), Color(0.20, 0.13, 0.09))
	_por(p, o)
	var l := Label3D.new()
	l.text = "SURF SHOP"
	l.font = Tema.fonte("tit"); l.font_size = 150; l.pixel_size = 0.0046; l.outline_size = 0
	l.modulate = Color(0.96, 0.93, 0.86); l.shaded = true
	l.position = o + Vector3(0, 3.35, -4.76); l.rotation.y = PI
	add_child(l)
	# pranchas na parede
	var k := 0
	for f: Dictionary in Dados.surfistas:
		if k >= 7:
			break
		var pr := Prancha3D.new()
		add_child(pr)
		pr.montar(f["prancha"])
		var x := -3.6 + k * 1.2
		pr.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0.12, -1).normalized(), Vector3(0, 1, 0.12).normalized()), o + Vector3(x, 1.35, 2.55))
		k += 1


func _quiosque(o: Vector3) -> void:
	livres.append([o.x, o.z, 6.0, 5.0])
	var p := Peca.new()
	p.bloco("madeira", Vector3(0, -0.2, 0), Vector3(6.4, 0.9, 5.0), Color(0.55, 0.45, 0.35))
	p.bloco("madeira", Vector3(0, 0.85, -1.3), Vector3(4.4, 1.15, 0.5), Color("#c7502f"))
	p.bloco("madeira", Vector3(0, 1.46, -1.4), Vector3(4.7, 0.07, 0.8), Color(0.72, 0.60, 0.46))
	p.bloco("parede", Vector3(0, 1.5, 1.6), Vector3(4.4, 2.5, 0.16), Color(0.93, 0.80, 0.52))
	for sx: float in [-2.2, 2.2]:
		for sz: float in [-1.5, 1.6]:
			p.barra("madeira", Vector3(sx, 0.2, sz), Vector3(sx, 2.8, sz), 0.08, Color(0.45, 0.35, 0.26))
	# palha
	var c := Vector3(0, 4.6, 0)
	for k in 12:
		var a0 := TAU * k / 12.0; var a1 := TAU * (k + 1) / 12.0
		var a := Vector3(cos(a0) * 3.9, 2.55, sin(a0) * 3.3); var b := Vector3(cos(a1) * 3.9, 2.55, sin(a1) * 3.3)
		p.quad("telhado", a, b, c, c, Color(0.66, 0.54, 0.34))
		p.quad("telhado", b, a, c, c, Color(0.30, 0.23, 0.15))
	for i in 4:
		var x := -1.7 + i * 1.15
		p.bloco("tinta", Vector3(x, 0.72, -2.4), Vector3(0.36, 0.05, 0.36), Color(0.95, 0.93, 0.88))
		p.barra("metal", Vector3(x, 0.2, -2.4), Vector3(x, 0.70, -2.4), 0.03, Color(0.7, 0.7, 0.7))
	_por(p, o)


func _salva_vidas(o: Vector3) -> void:
	var p := Peca.new()
	var a := Color("#f2c230")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			p.barra("madeira", Vector3(sx * 1.25, -0.8, sz * 1.25), Vector3(sx * 1.05, 2.2, sz * 1.05), 0.07, Color(0.88, 0.88, 0.85))
	p.bloco("madeira", Vector3(0, 2.25, 0), Vector3(3.1, 0.12, 3.1), Color(0.86, 0.85, 0.80))
	p.bloco("tinta", Vector3(0, 3.0, 0.5), Vector3(2.0, 1.4, 1.5), a)
	p.bloco("vidro", Vector3(0, 3.25, -0.27), Vector3(1.6, 0.65, 0.05), Color.WHITE)
	p.bloco("vidro", Vector3(-1.02, 3.25, 0.4), Vector3(0.05, 0.6, 1.0), Color.WHITE)
	p.bloco("vidro", Vector3(1.02, 3.25, 0.4), Vector3(0.05, 0.6, 1.0), Color.WHITE)
	p.bloco("tinta", Vector3(0, 3.78, 0.3), Vector3(2.7, 0.10, 2.4), Color(0.93, 0.93, 0.91))
	for i in 6:
		p.bloco("madeira", Vector3(0, 0.3 + i * 0.34, -1.6 + i * 0.05), Vector3(0.7, 0.05, 0.16), Color(0.86, 0.85, 0.8))
	p.barra("metal", Vector3(1.4, 2.2, 1.4), Vector3(1.4, 5.0, 1.4), 0.025, Color(0.9, 0.9, 0.9))
	p.quad("pano", Vector3(1.44, 4.95, 1.4), Vector3(2.4, 4.9, 1.4), Vector3(2.4, 4.3, 1.4), Vector3(1.44, 4.3, 1.4), Color("#d62828"), Vector2(0.4, 0.4))
	_por(p, o)


func _guarda_sois(n: int, r: float) -> void:
	for i in n:
		var x := rng.randf_range(-130.0, 130.0)
		if absf(x - 26.0 * mar.lado) < 18.0:
			continue
		var o := _chao(x, r + rng.randf_range(-7.0, 6.0))
		var p := Peca.new()
		var cor := Color.from_hsv(rng.randf(), rng.randf_range(0.45, 0.8), rng.randf_range(0.7, 0.95))
		var inc := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		p.barra("metal", Vector3(0, -0.3, 0), Vector3(0, 2.1, 0) + inc, 0.018, Color(0.9, 0.9, 0.9))
		var c := Vector3(0, 2.25, 0) + inc
		for k in 8:
			var a0 := TAU * k / 8.0; var a1 := TAU * (k + 1) / 8.0
			var q := cor if k % 2 == 0 else Color(0.95, 0.94, 0.9)
			var a := c + Vector3(cos(a0) * 1.15, -0.42, sin(a0) * 1.15); var b := c + Vector3(cos(a1) * 1.15, -0.42, sin(a1) * 1.15)
			p.quad("tinta", a, b, c, c, q); p.quad("tinta", b, a, c, c, q.darkened(0.35))
		p.bloco("tinta", Vector3(0.6, 0.02, 0.4), Vector3(0.8, 0.025, 1.8), Color.from_hsv(rng.randf(), 0.5, 0.85), rng.randf() * 0.5)
		if rng.randf() < 0.6:
			p.bloco("tinta", Vector3(-0.6, 0.18, 0.5), Vector3(0.5, 0.36, 0.34), Color(0.85, 0.2, 0.18) if rng.randf() < 0.5 else Color(0.15, 0.35, 0.7))
		_por(p, o, rng.randf() * TAU)


func _casas(n: int, r: float, estilo: String) -> void:
	var l := float(mar.lado)
	for i in n:
		var x := (-150.0 + 300.0 * (i + 0.5) / n) + rng.randf_range(-6.0, 6.0)
		if absf(x + l * 30.0) < 13.0:
			continue
		var o := _chao(x, r + rng.randf_range(0.0, 26.0) + (10.0 if i % 2 == 0 else 0.0))
		if o.y < 2.0:
			continue
		var dif := absf(rel.altura(o.x + 6, o.z) - rel.altura(o.x - 6, o.z)) if rel.tem else 0.0
		if dif > 5.0:
			continue
		livres.append([o.x, o.z, 9.5, 9.5])
		var w := rng.randf_range(8.0, 13.0); var d := rng.randf_range(7.0, 9.0)
		var and2 := rng.randf() < 0.55
		var p := Peca.new()
		var cor: Color
		if estilo == "tropical":
			cor = [Color(0.88, 0.86, 0.78), Color(0.62, 0.72, 0.66), Color(0.74, 0.66, 0.54), Color(0.55, 0.62, 0.68), Color(0.80, 0.70, 0.58)][rng.randi() % 5]
		else:
			cor = [Color(0.94, 0.93, 0.90), Color(0.90, 0.88, 0.83), Color(0.86, 0.80, 0.70)][rng.randi() % 3]
		var tel := Color(0.36, 0.32, 0.30) if estilo == "tropical" else Color(0.72, 0.38, 0.24)
		var pil := 1.0 if estilo == "tropical" else 0.2
		for sx: float in [-0.45, 0.0, 0.45]:
			for sz: float in [-0.45, 0.45]:
				p.barra("madeira", Vector3(sx * w, -3.0, sz * d), Vector3(sx * w, pil + 0.2, sz * d), 0.13, Color(0.5, 0.42, 0.34))
		if estilo != "tropical":
			p.bloco("pedra", Vector3(0, -1.2, 0), Vector3(w + 0.1, 3.0, d + 0.1), Color(0.7, 0.66, 0.6))
		var hs := 2.9 * (2.0 if and2 else 1.0)
		p.bloco("parede", Vector3(0, pil + hs * 0.5, 0.8), Vector3(w, hs, d - 1.6), cor)
		p.bloco("madeira", Vector3(0, pil + 0.0, -d * 0.5 + 0.2), Vector3(w + 0.6, 0.16, 3.0), Color(0.58, 0.47, 0.36))
		for a in (2 if and2 else 1):
			var y := pil + 1.45 + a * 2.9
			var nj := int(w / 2.6)
			for k in nj:
				var xx := -w * 0.5 + w * (k + 0.5) / nj
				p.bloco("vidro", Vector3(xx, y, -d * 0.5 + 1.56), Vector3(1.5, 1.7 if k % 2 == 0 else 1.1, 0.06), Color.WHITE)
				p.bloco("tinta", Vector3(xx, y + (0.9 if k % 2 == 0 else 0.6), -d * 0.5 + 1.55), Vector3(1.66, 0.09, 0.09), Color(0.95, 0.94, 0.92))
			p.barra("madeira", Vector3(-w * 0.5, y - 0.45, -d * 0.5 - 1.2), Vector3(w * 0.5, y - 0.45, -d * 0.5 - 1.2), 0.035, Color(0.92, 0.91, 0.88))
			if a == 1:
				p.bloco("madeira", Vector3(0, pil + 2.9, -d * 0.5 + 0.2), Vector3(w + 0.6, 0.14, 3.0), Color(0.58, 0.47, 0.36))
		for sx: float in [-0.5, 0.0, 0.5]:
			p.barra("madeira", Vector3(sx * w, -0.8, -d * 0.5 - 1.2), Vector3(sx * w, pil + hs, -d * 0.5 - 1.2), 0.06, Color(0.9, 0.89, 0.86))
		_telhado(p, Vector3(0, pil + hs, 0.0), w, d + 1.4, rng.randf_range(1.5, 2.4), 0.9, tel)
		_por(p, o, rng.randf_range(-0.12, 0.12))


# ------------------------------------------------------------------ gente na areia

static var _povo: Array = []

## Corpos de verdade congelados em poses de torcida, na versão leve da malha.
static func povo() -> Array:
	if not _povo.is_empty():
		return _povo
	var r := RandomNumberGenerator.new(); r.seed = 77
	var poses := ["em_pe", "bracos_cruzados", "aplaudir", "sentado", "acenar", "em_pe", "aplaudir", "sentado", "em_pe", "acenar"]
	var peles := ["#d9a582", "#b67c55", "#8a5a3c", "#e0b48f", "#c08a62", "#6e4530", "#cf9c78", "#a66f4a", "#e6bf9d", "#7d5138"]
	var cartoes := ["short04", "long01", "short01", "braid01", "short04", "ponytail01", "short01", "long01", "short04", "long01"]
	var blusas := ["nenhuma", "regata", "camiseta", "blusa_alca", "camiseta", "cropped", "nenhuma", "camiseta", "regata", "baby_look"]
	var cores := ["#ffffff", "#f4f4f2", "#2f6f8f", "#ff8a5c", "#e8e2d4", "#22b8a8", "#ffffff", "#f2c14e", "#37474f", "#d64550"]
	var baixos := ["boardshort", "short_jeans", "bermuda", "boardshort_curto", "boardshort", "short", "boardshort", "short", "bermuda", "boardshort_curto"]
	var cores2 := ["#12325c", "#5b7fa6", "#b9a27c", "#22223b", "#3f6b52", "#f3efe6", "#c4472d", "#3a3f4b", "#54606b", "#1e88a8"]
	for i in 10:
		var f := {"nome": "povo%d" % i, "sexo": "f" if i % 2 == 1 else "m", "idade": 19 + r.randi() % 26, "altura": r.randf_range(1.6, 1.72) if i % 2 == 1 else r.randf_range(1.70, 1.87), "pele": peles[i], "cabelo": "longo" if i % 2 == 1 else "curto", "cartao": cartoes[i],
			"cabelo_cor": ["#1e1510", "#6b4426", "#2a1a12", "#a8824e"][i % 4], "blusa": blusas[i], "cor_blusa": cores[i],
			"calca": baixos[i], "cor_calca": cores2[i], "calcado": "descalco", "corpo": {"musculo": r.randf_range(0.25, 0.6), "gordura": r.randf_range(0.2, 0.5)}}
		var b := HumanBuilder.build(f)
		var an := HumanAnimator.new()
		var no := HumanBuilder.assemble(b)
		(Engine.get_main_loop() as SceneTree).root.add_child(no)
		an.setup(b["skeleton"], b["j"], i * 31)
		an.seat_h = 0.12
		an.snap_pose(poses[i])
		an.update(0.7 + i)
		var mi: MeshInstance3D = (b["skeleton"] as Skeleton3D).get_node("malha")
		_povo.append(_congela(mi, b["skeleton"]))
		no.free()
	return _povo


## Aplica o esqueleto nos vértices e fica só com o nível de detalhe mais leve.
static func _congela(mi: MeshInstance3D, sk: Skeleton3D) -> ArrayMesh:
	sk.force_update_all_bone_transforms()
	var bt: Array[Transform3D] = []
	for i in sk.get_bone_count():
		bt.append(sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse())
	var out := ArrayMesh.new()
	var me: ArrayMesh = mi.mesh
	for s in me.get_surface_count():
		var a := me.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var q := b.size() / v.size()
		for i in v.size():
			var p := Vector3.ZERO; var m := Vector3.ZERO
			for k in q:
				var ww := w[i * q + k]
				if ww > 0.0:
					var t := bt[b[i * q + k]]
					p += (t * v[i]) * ww
					m += (t.basis * n[i]) * ww
			v[i] = p; n[i] = m.normalized()
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = a[Mesh.ARRAY_COLOR]; arr[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]; arr[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV2]
		for c: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arr[c] = a[c]
		arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "", me.surface_get_format(s) & ~(Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS))
		im.generate_lods(60.0, 25.0, [])
		var nl := im.get_surface_lod_count(0)
		if s == 0 and nl > 0:          # só o corpo perde detalhe; cabelo fica inteiro
			arr[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(0, mini(nl - 1, 1))
		print_verbose("povo sup %d: %d de %d indices" % [s, (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, me.surface_get_format(s) & ~(Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS))
		out.surface_set_material(out.get_surface_count() - 1, me.surface_get_material(s))
	return out


func _torcida(n: int, r: float, festa: bool, xc: float) -> void:
	if n <= 0:
		return
	var ms := povo()
	var ts := []
	for i in ms.size():
		ts.append([])
	for i in n:
		var x := rng.randfn(xc if festa else 0.0, 24.0 if festa else 60.0)
		var rr := r + rng.randf_range(-6.0, 5.0)
		if festa and absf(x - xc) < 8.0:
			rr = r + rng.randf_range(-6.0, -1.0)
		var o := _chao(x, rr)
		var g := PI + rng.randf_range(-0.5, 0.5)
		(ts[i % ms.size()] as Array).append(Transform3D(Basis(Vector3.UP, g).scaled(Vector3.ONE * rng.randf_range(0.93, 1.05)), o + Vector3(0, 0.0, 0)))
	for i in ms.size():
		if (ts[i] as Array).is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ms[i]
		mm.instance_count = (ts[i] as Array).size()
		for k in mm.instance_count:
			mm.set_instance_transform(k, ts[i][k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
