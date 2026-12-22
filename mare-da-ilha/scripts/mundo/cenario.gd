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
var vivos: GentePraia = null      # quem anda e faz coisas (GentePraia)
var sois: Array = []              # onde há canga ao lado do guarda-sol
var postes: Array = []            # Vector3(x, z, raio) do que se contorna andando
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
	_barcos(int(c.get("barcos", 0)), int(c.get("jets", 0)))
	if bool(c.get("torre", false)):
		_torre_juiz()
	if bool(c.get("sem_praia", false)):
		return
	if bool(c.get("irmaos", false)):
		_irmaos()
	if bool(c.get("farol", false)):
		_farol(_alto(-900.0, -120.0, -200.0, 260.0) if not rel.tem else _promontorio())
	if bool(c.get("igreja", false)):
		_igreja(_alto(500.0, 1100.0, 40.0, 420.0))
	if bool(c.get("templo", false)):
		_templo(_alto(-260.0, -120.0, 90.0, 210.0))
	if bool(c.get("escada", false)):
		_escada(-l * 16.0)
	_predios(int(c.get("predios", 0)))
	_pedras(int(c.get("pedras", 0)))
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
	var sv := _chao(-l * 6.0, recuo - 14.0)
	_salva_vidas(sv)
	postes.append(Vector3(sv.x, sv.z, 2.2))
	lugares["salva_vidas"] = sv + Vector3(0, 0, -2.6)
	_guarda_sois(int(c.get("guarda_sois", 16)), recuo - 12.0)
	_casas(int(c.get("casas", 12)), recuo + 34.0, str(c.get("estilo", "tropical")))
	if festa:          # o fundo da torcida é parado; quem está na frente é gente viva
		_torcida(int(float(c.get("torcida", 60)) * 0.7), recuo - 12.0, festa, l * 26.0)


## Põe a gente que se mexe. Precisa do mundo pronto.
func povoar(m: Mundo, festa: bool) -> void:
	var c: Dictionary = mar.pico.get("cenario", {})
	if bool(c.get("sem_praia", false)) or int(c.get("banhistas", 12)) <= 0:
		return
	vivos = GentePraia.new()
	add_child(vivos)
	vivos.montar(self, m, [10, 16, 22, 26][clampi(int(Perfil.d.get("qualidade", 2)), 0, 3)], festa)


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
		var gi := rng.randf() * TAU
		_por(p, o, gi)
		postes.append(Vector3(o.x, o.z, 1.2))
		sois.append(Transform3D(Basis(Vector3.UP, gi), o))


func _casas(n: int, r: float, estilo: String) -> void:
	var l := float(mar.lado)
	for i in n:
		var x := (-150.0 + 300.0 * (i + 0.5) / n) + rng.randf_range(-6.0, 6.0)
		if absf(x + l * 30.0) < 13.0:
			continue
		var o := _chao(x, r + rng.randf_range(0.0, 26.0) + (10.0 if i % 2 == 0 else 0.0))
		if rel.estrada_r > 0.0:
			o = _chao(x, rel.estrada_r + 14.0 + rng.randf_range(0.0, 20.0) + (9.0 if i % 2 == 0 else 0.0))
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


# ------------------------------------------------------------------ marcos de cada lugar

## Ponto mais alto do relevo num retângulo.
func _alto(xa: float, xb: float, za: float, zb: float) -> Vector3:
	var m := Vector3(xa, -1e9, za)
	var x := xa
	while x <= xb:
		var z := za
		while z <= zb:
			var y := rel.altura(x, z)
			if y > m.y:
				m = Vector3(x, y, z)
			z += 12.0
		x += 12.0
	return m


## Ponta de terra alta mais perto do mar, à direita de quem olha para a praia.
func _promontorio() -> Vector3:
	return _alto(-260.0, -150.0, -30.0, 60.0)


func _barcos(n: int, jets: int) -> void:
	var l := float(mar.lado)
	var g := povo() if n + jets > 0 else []
	var ultimo := float(pico_v("alcance", 100.0))
	for i in n + jets:
		var j := i >= n
		# o canal fica depois do ombro, fora do caminho da onda
		var x := l * (minf(ultimo, 150.0) + 26.0 + (i % 4) * 11.0 + rng.randf_range(-3.0, 3.0))
		var z := mar.z_pico + 14.0 + (i / 4) * 16.0 + rng.randf_range(-6.0, 6.0) + mar.cb * mar._tb_base(x) * 0.35
		var b := Barco.new()
		add_child(b)
		b.montar(mar, Vector3(x, 0, z), PI + rng.randf_range(-0.7, 0.7) if not j else rng.randf() * TAU, j, rng, g)


func pico_v(k: String, d: Variant) -> Variant:
	return mar.pico.get(k, d)


## Torre de juízes fincada no recife.
func _torre_juiz() -> void:
	var l := float(mar.lado)
	var x := -l * 26.0
	var z := mar.praia_z(x) + 30.0
	var p := Peca.new()
	var y0 := mar.chao(x, z) - 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			p.barra("madeira", Vector3(sx * 3.4, y0, sz * 2.6), Vector3(sx * 2.5, 7.0, sz * 1.9), 0.13, Color(0.5, 0.42, 0.33))
		for k in 3:
			var h0 := 0.8 + k * 2.0
			p.barra("madeira", Vector3(-3.2 + k * 0.25, h0, sx * 2.45), Vector3(3.0 - k * 0.25, h0 + 1.9, sx * 2.25), 0.06, Color(0.5, 0.42, 0.33))
	p.bloco("madeira", Vector3(0, 7.0, 0), Vector3(6.6, 0.2, 5.0), Color(0.6, 0.5, 0.4))
	p.bloco("tinta", Vector3(0, 8.3, 0.9), Vector3(5.0, 2.3, 2.6), Color("#0d2a38"))
	p.bloco("vidro", Vector3(0, 8.6, -0.44), Vector3(4.4, 1.1, 0.06), Color.WHITE)
	p.quad("pano", Vector3(3.3, 7.0, -2.52), Vector3(-3.3, 7.0, -2.52), Vector3(-3.3, 5.7, -2.52), Vector3(3.3, 5.7, -2.52), Color("#ff5a36"), Vector2(3, 1))
	for s: float in [-1.0, 1.0]:
		p.quad("telhado", Vector3(-3.6, 10.6, 0.2), Vector3(3.6, 10.6, 0.2), Vector3(3.6, 9.4, 0.2 + s * 3.0), Vector3(-3.6, 9.4, 0.2 + s * 3.0), Color(0.6, 0.5, 0.33))
		p.quad("telhado", Vector3(3.6, 10.58, 0.2), Vector3(-3.6, 10.58, 0.2), Vector3(-3.6, 9.38, 0.2 + s * 3.0), Vector3(3.6, 9.38, 0.2 + s * 3.0), Color(0.35, 0.28, 0.2))
	_por(p, Vector3(x, 0, z))


static func _rocha(sem: int, seg: int, forma: Callable) -> ArrayMesh:
	var ru := FastNoiseLite.new(); ru.seed = sem; ru.frequency = 0.9; ru.fractal_octaves = 5
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var an := seg / 2
	for j in an + 1:
		var v := float(j) / an
		for i in seg + 1:
			var a := TAU * (i % seg) / seg
			var d := Vector3(cos(a) * sin(PI * v), cos(PI * v), sin(a) * sin(PI * v))
			var q: Vector3 = forma.call(d, ru)
			st.set_color(Color(1, 1, 1))
			st.set_uv(Vector2(float(i) / seg, v))
			st.add_vertex(q)
	for j in an:
		for i in seg:
			var a := j * (seg + 1) + i
			for q: int in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


static func mat_pedra(c: Color, esc := 0.12) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Texturas.de("res://assets/texturas/dirty_concrete_diff_2k.jpg")
	m.normal_enabled = true
	m.normal_texture = Texturas.de("res://assets/texturas/dirty_concrete_nor_gl_2k.jpg", true)
	m.normal_scale = 1.6
	m.albedo_color = c
	m.uv1_triplanar = true; m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * esc
	m.roughness = 0.9
	return m


## Morro Dois Irmãos: dois cones de basalto saindo da água, com mato no alto.
func _irmaos() -> void:
	var m := mat_pedra(Color(0.52, 0.44, 0.37), 0.045)
	var sh := ShaderMaterial.new()
	sh.shader = load("res://assets/shaders/penedo.gdshader")
	sh.set_shader_parameter("rocha", m.albedo_texture)
	sh.set_shader_parameter("rocha_n", m.normal_texture)
	sh.set_shader_parameter("ruido", Texturas.mar("ruido"))
	for i in 2:
		var alt: float = [52.0, 43.0][i]; var lar: float = [44.0, 40.0][i]
		var me := _rocha(31 + i, 96, func(d: Vector3, ru: FastNoiseLite) -> Vector3:
			var y := maxf(d.y, -0.25)
			var perfil := pow(1.0 - clampf(y, 0.0, 1.0), 0.86)
			var r := lar * (0.16 * sqrt(maxf(1.0 - y * y, 0.0)) + 0.84 * perfil) if y >= 0.0 else lar * 1.05
			var az := Vector2(d.x, d.z).normalized() if Vector2(d.x, d.z).length() > 1e-4 else Vector2.ZERO
			var n := ru.get_noise_3d(az.x * 1.6 + i * 9.0, y * 2.6, az.y * 1.6)
			var fen := absf(ru.get_noise_3d(az.x * 3.1, y * 0.9 + 5.0, az.y * 3.1))
			r *= 1.0 + n * 0.34 - fen * 0.30
			return Vector3(az.x * r, y * alt * (1.0 + n * 0.10), az.y * r * 0.85))
		var mi := MeshInstance3D.new()
		mi.mesh = me; mi.material_override = sh
		var x: float = [-300.0, -372.0][i]
		mi.position = Vector3(x, -1.0, [-46.0, -78.0][i])
		mi.rotation.y = i * 1.9
		add_child(mi)


func _farol(o: Vector3) -> void:
	# Forte de São Miguel Arcanjo: muralha, casa e o farolim vermelho
	var p := Peca.new()
	var mu := Color(0.80, 0.70, 0.55)
	p.bloco("pedra", Vector3(0, 1.5, 0), Vector3(30, 11, 24), mu)
	for i in 9:
		p.bloco("pedra", Vector3(-13.5 + i * 3.4, 7.5, -11.7), Vector3(1.7, 1.0, 0.6), mu)
		p.bloco("pedra", Vector3(-13.5 + i * 3.4, 7.5, 11.7), Vector3(1.7, 1.0, 0.6), mu)
	for i in 7:
		p.bloco("pedra", Vector3(-14.7, 7.5, -10 + i * 3.4), Vector3(0.6, 1.0, 1.7), mu)
	p.bloco("parede", Vector3(4, 9.5, 3), Vector3(12, 5, 9), Color(0.93, 0.91, 0.86))
	_telhado(p, Vector3(4, 12, 3), 12.4, 9.4, 2.0, 0.4, Color(0.66, 0.34, 0.22))
	var c := Vector3(-9, 7, -7)
	for k in 10:
		var a0 := TAU * k / 10.0; var a1 := TAU * (k + 1) / 10.0
		for q: Array in [[0.0, 6.4, 1.5, 1.25, Color("#c2311f")], [6.4, 6.8, 1.9, 1.9, Color(0.92, 0.92, 0.9)], [6.8, 8.6, 1.0, 1.0, Color(0.75, 0.85, 0.9)], [8.6, 9.6, 1.3, 0.05, Color("#c2311f")]]:
			p.quad("tinta", c + Vector3(cos(a0) * q[3], q[1], sin(a0) * q[3]), c + Vector3(cos(a1) * q[3], q[1], sin(a1) * q[3]), c + Vector3(cos(a1) * q[2], q[0], sin(a1) * q[2]), c + Vector3(cos(a0) * q[2], q[0], sin(a0) * q[2]), q[4])
	_por(p, o)
	livres.append([o.x, o.z, 22.0, 18.0])
	var luz := OmniLight3D.new()
	luz.position = o + Vector3(-9, 14.7, -7); luz.light_color = Color(1, 0.35, 0.25); luz.light_energy = 3.0; luz.omni_range = 40.0
	add_child(luz)


func _igreja(o: Vector3) -> void:
	# matriz branca de Nossa Senhora de Nazareth, no alto da pedra
	var p := Peca.new()
	var b := Color(1.0, 0.99, 0.96)
	p.bloco("pedra", Vector3(0, -2.5, 0), Vector3(26, 6, 40), Color(0.6, 0.56, 0.5))
	p.bloco("parede", Vector3(0, 5.4, 3), Vector3(12, 9.6, 26), b)
	p.bloco("parede", Vector3(0, 5.8, -11), Vector3(14, 10.6, 3), b)
	_telhado(p, Vector3(0, 10.2, 3), 12.6, 26.5, 3.2, 0.3, Color(0.70, 0.38, 0.25))
	p.bloco("parede", Vector3(-7.6, 8.2, -10.4), Vector3(4.6, 15.4, 4.6), b)
	for k in 4:
		var a := k * PI * 0.5
		var u := Vector3(cos(a), 0, sin(a)) * 2.3; var v := Vector3(-sin(a), 0, cos(a)) * 2.3
		p.quad("tinta", Vector3(-7.6, 19.0, -10.4), Vector3(-7.6, 19.0, -10.4), Vector3(-7.6, 15.9, -10.4) + u + v, Vector3(-7.6, 15.9, -10.4) + u - v, Color(0.90, 0.88, 0.84))
	p.barra("tinta", Vector3(0, 11.0, -11), Vector3(0, 14.0, -11), 0.10, b)
	p.barra("tinta", Vector3(-0.8, 13.0, -11), Vector3(0.8, 13.0, -11), 0.10, b)
	p.bloco("madeira", Vector3(0, 2.2, -12.55), Vector3(2.6, 3.6, 0.1), Color(0.16, 0.30, 0.45))
	for i in 3:
		p.bloco("vidro", Vector3(-4.0 + i * 4.0, 7.6, -12.55), Vector3(1.2, 2.0, 0.1), Color.WHITE)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			p.bloco("vidro", Vector3(s * 6.03, 6.0, -5 + i * 4.6), Vector3(0.1, 2.2, 1.2), Color.WHITE)
	_por(p, o)
	livres.append([o.x, o.z, 22.0, 26.0])


func _templo(o: Vector3) -> void:
	# Pura Luhur Uluwatu: meru de telhados empilhados na beira do penhasco
	var p := Peca.new()
	var pd := Color(0.62, 0.56, 0.47); var pal := Color(0.16, 0.13, 0.11)
	p.bloco("pedra", Vector3(0, -2.0, 0), Vector3(34, 6, 22), pd)
	for i in 12:
		p.bloco("pedra", Vector3(-16 + i * 2.9, 1.7, -10.7), Vector3(1.0, 1.5, 0.6), pd)
	for t: Array in [[Vector3(-6, 1, 0), 3], [Vector3(5, 1, 3), 2], [Vector3(12, 1, -3), 1]]:
		var c: Vector3 = t[0]
		p.bloco("pedra", c + Vector3(0, 0.9, 0), Vector3(4.6, 1.8, 4.6), pd)
		p.bloco("madeira", c + Vector3(0, 3.0, 0), Vector3(2.8, 2.6, 2.8), Color(0.55, 0.30, 0.18))
		for k in int(t[1]):
			var w := 3.6 - k * 0.75; var y := 4.2 + k * 2.0
			for q in 4:
				var a := q * PI * 0.5
				var u := Vector3(cos(a), 0, sin(a)); var v := Vector3(-sin(a), 0, cos(a))
				p.quad("telhado", c + Vector3(0, y + 1.7, 0) + u * 0.5 + v * 0.5, c + Vector3(0, y + 1.7, 0) + u * 0.5 - v * 0.5, c + Vector3(0, y, 0) + (u - v) * w, c + Vector3(0, y, 0) + (u + v) * w, pal)
				p.quad("telhado", c + Vector3(0, y + 1.6, 0) + u * 0.5 - v * 0.5, c + Vector3(0, y + 1.6, 0) + u * 0.5 + v * 0.5, c + Vector3(0, y - 0.05, 0) + (u + v) * w, c + Vector3(0, y - 0.05, 0) + (u - v) * w, pal)
			p.bloco("madeira", c + Vector3(0, y + 1.7, 0), Vector3(1.2, 0.9, 1.2), Color(0.5, 0.28, 0.17))
	_por(p, o)
	livres.append([o.x, o.z, 20.0, 14.0])


func _escada(x: float) -> void:
	# escadaria de madeira que desce a falésia até a areia
	var p := Peca.new()
	var a := _chao(x, 14.0); var mad := Color(0.62, 0.52, 0.40)
	var r := 14.0; var lado := 1.0; var ant := Vector3.ZERO
	for i in 10:
		r += 5.2
		var b := _chao(x + lado * 3.0, r) - a + Vector3(0, 0.5, 0)
		for k in 9:
			var q := ant.lerp(b, k / 9.0)
			p.bloco("madeira", q + Vector3(0, 0.05, 0), Vector3(1.8, 0.07, 0.5), mad)
		for s: float in [-0.9, 0.9]:
			p.barra("madeira", ant + Vector3(s, 1.0, 0), b + Vector3(s, 1.0, 0), 0.05, mad)
			p.barra("madeira", b + Vector3(s, -2.5, 0), b + Vector3(s, 1.05, 0), 0.06, mad)
		ant = b
		lado = -lado
	_por(p, a)
	livres.append([x, a.z + 26.0, 6.0, 32.0])


func _predios(n: int) -> void:
	for i in n:
		var x := rng.randf_range(-520.0, 420.0); var r := rng.randf_range(130.0, 430.0)
		var o := _chao(x, r)
		if o.y < 2.0:
			continue
		var w := rng.randf_range(16.0, 26.0); var d := rng.randf_range(14.0, 20.0); var nand := rng.randi_range(6, 24)
		var p := Peca.new()
		var c: Color = [Color(0.92, 0.91, 0.88), Color(0.82, 0.78, 0.70), Color(0.75, 0.80, 0.84), Color(0.88, 0.82, 0.76)][rng.randi() % 4]
		p.bloco("parede", Vector3(0, nand * 1.6 - 2.0, 0), Vector3(w, nand * 3.2 + 4.0, d), c)
		for a in nand:
			var y := 1.8 + a * 3.2
			p.bloco("vidro", Vector3(0, y + 0.2, -d * 0.5 - 0.02), Vector3(w * 0.94, 1.8, 0.1), Color.WHITE)
			p.bloco("tinta", Vector3(0, y - 1.05, -d * 0.5 - 0.8), Vector3(w * 0.98, 0.9, 1.6), c.lightened(0.2))
			for s: float in [-1.0, 1.0]:
				p.bloco("vidro", Vector3(s * (w * 0.5 + 0.02), y + 0.2, 0), Vector3(0.1, 1.5, d * 0.7), Color.WHITE)
		p.bloco("parede", Vector3(0, nand * 3.2 + 1.2, 0), Vector3(w * 0.35, 3.0, d * 0.4), c)
		_por(p, o, rng.randf_range(-0.2, 0.2))
		livres.append([o.x, o.z, w * 0.6, d * 0.8])


func _pedras(n: int) -> void:
	if n <= 0:
		return
	var ms := []
	for i in 3:
		ms.append(_rocha(50 + i, 28, func(d: Vector3, ru: FastNoiseLite) -> Vector3:
			var k := 1.0 + ru.get_noise_3dv(d * 0.8 + Vector3.ONE * i * 7.0) * 0.9
			k = lerpf(k, snappedf(k, 0.22), 0.45)
			return d * Vector3(1.0, 0.62, 0.8) * k))
	var t: Dictionary = mar.pico.get("terra", {})
	var c := Mar._v3(t.get("pedra", [0.3, 0.26, 0.2]))
	var mat := mat_pedra(Color(c.x * 2.0, c.y * 2.0, c.z * 2.0), 0.35)
	var l := float(mar.lado)
	for i in n:
		# amontoadas nas pontas da praia e no canto do pico, nunca na frente da onda
		var grupo := rng.randi() % 3
		var x: float = [-l * 78.0, l * 195.0, -l * 150.0][grupo] + rng.randfn(0.0, 22.0)
		if absf(x) < 58.0:
			continue
		var r := rng.randf_range(-9.0, 13.0)
		var e := rng.randf_range(0.5, 1.6) * (2.0 if rng.randf() < 0.22 else 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = ms[i % 3]; mi.material_override = mat
		mi.position = _chao(x, r) + Vector3(0, e * 0.12, 0)
		mi.scale = Vector3(e, e, e) * 1.2
		mi.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		add_child(mi)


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
		no.get_parent().remove_child(no)
		_moldes.append({"no": no, "j": b["j"]})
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


static var _moldes: Array = []

## Os mesmos corpos, ainda com esqueleto, para quem se mexe.
static func moldes() -> Array:
	povo()
	return _moldes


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
