class_name Arvores
extends RefCounted
## Árvores, coqueiros, pinheiros, arbustos e capim dos cenários. Cada espécie tem algumas formas, montadas uma vez
## e repetidas em MultiMesh; tamanho, giro e tom mudam de pé em pé. O vento balança tronco e copa juntos
## (vento.gdshaderinc). Uso: `Arvores.planta(pai, pontos, "palmeira", semente)`; `Stage.trees` chama aqui.

const FORMAS := {"arvore": 4, "palmeira": 3, "pinheiro": 3, "arbusto": 3, "capim": 2, "pedra": 4, "tronco": 2}
const TEXTURA := {"arvore": "folhas", "palmeira": "palma", "pinheiro": "agulhas", "arbusto": "folhas", "capim": "capim"}
const OURO := 2.399963
## Árvores escaneadas (Poly Haven, CC0) fotografadas por tools/impostor_bake.gd: [arquivo, altura, lado do quadro, altura no jogo, tinta].
const PLANTAS := {
	"arvore": [["arv_jac", 19.32, 26.62, 10.5, Color(0.76, 0.98, 0.72)], ["arv_small", 4.53, 5.99, 8.2, Color(0.88, 0.98, 0.90)], ["arv_jac", 19.32, 26.62, 8.4, Color(0.62, 0.86, 0.66)],
		["arv_isl1", 5.01, 5.32, 8.6, Color(0.58, 0.88, 0.86)], ["arv_small", 4.53, 5.99, 9.6, Color(0.74, 0.90, 0.78)], ["arv_isl2", 3.39, 6.09, 6.6, Color(0.58, 0.88, 0.86)]],
	"pinheiro": [["arv_fir0", 18.84, 19.41, 13.0, Color(0.74, 0.92, 0.84)], ["arv_fir1", 14.0, 14.5, 10.5, Color(0.74, 0.92, 0.84)], ["arv_fir2", 14.43, 14.86, 11.5, Color(0.74, 0.92, 0.84)]],
	"arbusto": [["arv_sea0", 3.21, 5.67, 1.25, Color(0.74, 1.0, 0.70)], ["arv_sea1", 2.56, 4.06, 1.2, Color(0.74, 1.0, 0.70)], ["arv_sea2", 1.90, 2.52, 1.0, Color(0.74, 1.0, 0.70)]],
}

static var _malhas := {}
static var _folha := {}
static var _casca := {}
static var _atlas := {}


static var _dona := ""


## Solta as fotos de árvore da prova anterior. Repetir a mesma prova aproveita as que já estão prontas.
static func troca(dona: String) -> void:
	if dona == _dona:
		return
	_dona = dona
	_atlas.clear()
	for k: String in _folha.keys():
		if k.begins_with("arv_"):
			_folha.erase(k)


static func planta(parent: Node3D, pts: Array, kind := "arvore", sd := 1) -> void:
	if pts.is_empty():
		return
	if PLANTAS.has(kind) and Gfx.at(Gfx.MEDIA) and ResourceLoader.exists("res://assets/plantas/%s.webp" % PLANTAS[kind][0][0]):
		_fotos(parent, pts, kind, sd)
		return
	var nv := mini(int(FORMAS[kind]), maxi(1, pts.size() / 3))
	# bosque grande usa copas com menos cartões, um pouco maiores (2 fina, 1 média, 0 de longe)
	var fino := 0 if pts.size() > 420 or Stage.quality == 0 else (2 if Stage.quality >= 2 and pts.size() <= 160 else 1)
	for q in nv:
		var part: Array = []
		for i in range(q, pts.size(), nv):
			part.append(pts[i])
		_grupo(parent, part, kind, sd * 7 + q, q, fino)


static func _grupo(parent: Node3D, pts: Array, kind: String, sd: int, forma: int, fino: int) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = sd
	var xs: Array[Transform3D] = []
	for p: Vector3 in pts:
		var s := rg.randf_range(0.80, 1.30)
		var b := Basis(Vector3.UP, rg.randf() * TAU).scaled(Vector3(s, s * rg.randf_range(0.92, 1.15), s))
		xs.append(Transform3D(b, p))
	var m := malha(kind, forma, fino)
	var mat_b: Material = null if not TEXTURA.has(kind) else folha(str(TEXTURA[kind]))
	for q: Array in [[m[0], pedra() if kind == "pedra" else casca(kind)], [m[1], mat_b]]:
		if q[0] == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q[0]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = q[1]
		mi.extra_cull_margin = 1.0
		if kind == "capim":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


## Bosque de árvores escaneadas: um quadro por pé, virado para a câmera pelo shader, com luz, vento e sombra próprios.
static func _fotos(parent: Node3D, pts: Array, kind: String, sd: int) -> void:
	var formas: Array = PLANTAS[kind]
	var rg := RandomNumberGenerator.new()
	rg.seed = sd * 7 + 3
	var nv := mini(formas.size(), maxi(1, pts.size()))
	for f in nv:
		var e: Array = formas[f]
		var base := float(e[3]) / float(e[1])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _quadro(float(e[2]))
		var pes: Array = []
		for i in range(f, pts.size(), nv):
			pes.append(pts[i])
		mm.instance_count = pes.size()
		for i in pes.size():
			var k := base * rg.randf_range(0.78, 1.25)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rg.randf() * TAU).scaled(Vector3(k, k * rg.randf_range(0.93, 1.10), k)), pes[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _foto(e)
		mi.extra_cull_margin = 2.0
		parent.add_child(mi)


static func _quadro(l: float) -> ArrayMesh:
	var k := "quadro%.2f" % l
	if not _malhas.has(k):
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.subdivide_depth = 5
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
		m.custom_aabb = AABB(Vector3(-l * 0.6, 0, -l * 0.6), Vector3(l * 1.2, l, l * 1.2))
		_malhas[k] = m
	return _malhas[k]


## O atlas entra com o tamanho do nível gráfico e com níveis menores próprios (a importação do projeto não os gera).
static func _foto(e: Array) -> ShaderMaterial:
	var lado := int(Gfx.pick([192, 256, 384, 512, 512]))
	var k := "%s_%d_%s" % [e[0], lado, (e[4] as Color).to_html(false)]
	if not _folha.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/planta_foto.gdshader")
		for q: Array in [["cor", "", lado], ["nor", "_n", lado / 2]]:
			var kt := "%s%s_%d" % [e[0], q[1], lado]
			if _atlas.has(kt):
				m.set_shader_parameter(str(q[0]), _atlas[kt])
				continue
			var img := (load("res://assets/plantas/%s%s.webp" % [e[0], q[1]]) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			if img.get_width() > int(q[2]) * 8:
				img.resize(int(q[2]) * 8, int(q[2]) * 2, Image.INTERPOLATE_BILINEAR)
			img.generate_mipmaps()
			_atlas[kt] = ImageTexture.create_from_image(img)
			m.set_shader_parameter(str(q[0]), _atlas[kt])
		m.set_shader_parameter("quadro", float(e[2]))
		m.set_shader_parameter("alt", float(e[1]))
		m.set_shader_parameter("lado", float(lado))
		var c: Color = e[4]
		m.set_shader_parameter("tinta", Vector3(c.r, c.g, c.b) * 0.62)
		_folha[k] = m
	(_folha[k] as ShaderMaterial).set_shader_parameter("sol_dir", Stage.sol_dir)
	return _folha[k]


static func casca(kind: String) -> ShaderMaterial:
	var k := "coqueiro" if kind == "palmeira" else "comum"
	if not _casca.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/casca.gdshader")
		for e: Array in [["foto", "foto_casca.jpg"], ["foto_n", "foto_casca_n.png"]]:
			var img := (load("res://assets/texturas/" + str(e[1])) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			m.set_shader_parameter(e[0], ImageTexture.create_from_image(img))
		m.set_shader_parameter("aneis", 1.0 if k == "coqueiro" else 0.0)
		m.set_shader_parameter("claro", 2.1 if k == "coqueiro" else 1.45)
		_casca[k] = m
	return _casca[k]


static func pedra(molhada := 0.0) -> ShaderMaterial:
	var k := "pedra%.1f" % molhada
	if not _casca.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/pedra.gdshader")
		m.set_shader_parameter("foto", Build.relief("foto_rocha"))
		m.set_shader_parameter("molhada", molhada)
		_casca[k] = m
	return _casca[k]


static func folha(tex: String) -> ShaderMaterial:
	if not _folha.has(tex):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/folha.gdshader")
		m.set_shader_parameter("tex", Build.relief(tex))
		m.set_shader_parameter("escuro", 0.62 if tex == "palma" else 1.0)
		_folha[tex] = m
	return _folha[tex]


## [tronco, folhagem] da espécie. O tronco pode faltar (capim).
static func malha(kind: String, forma: int, fino := 2) -> Array:
	var k := "%s%d%s" % [kind, forma, ["l", "g", "f"][fino]]
	if not _malhas.has(k):
		if kind == "pedra":
			_malhas[k] = [_rocha(forma, fino), null]
			return _malhas[k]
		var rg := RandomNumberGenerator.new()
		rg.seed = 40 + forma * 13
		var b := Build.new()
		b.color("#6d543c", 0.95)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			"palmeira":
				_coqueiro(b, st, rg, forma)
			"pinheiro":
				_pinheiro(b, st, rg, forma, fino)
			"arbusto":
				_arbusto(b, st, rg, forma, fino)
			"capim":
				_capim(st, rg)
				b = null
			"tronco":
				# árvore caída, com tocos de galho
				b.tube([Vector3(-1.9, 0.20, 0), Vector3(-0.6, 0.24, 0.06), Vector3(0.9, 0.22, -0.04), Vector3(2.2, 0.17, 0.05)], [0.27, 0.25, 0.22, 0.16], 12)
				b.tube([Vector3(0.4, 0.3, 0), Vector3(0.7, 0.75, 0.22)], [0.07, 0.04], 7)
				b.tube([Vector3(-0.9, 0.3, 0), Vector3(-1.1, 0.58, -0.35)], [0.08, 0.05], 7)
				st = null
			_:
				_arvore(b, st, rg, forma, fino)
		_malhas[k] = [Build.com_lods(b.mesh()) if b != null else null, st.commit() if st != null else null]
	return _malhas[k]


static func _vert(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, c: Color, luz: float, w: float) -> void:
	st.set_color(Color(c.r, c.g, c.b, w))
	st.set_uv(uv)
	st.set_uv2(Vector2(luz, 0))
	st.set_normal(n)
	st.add_vertex(p)


## Cartão de folhas: centro c, eixos x e y, normal de sombra n, claridade l e balanço w.
static func _cartao(st: SurfaceTool, c: Vector3, x: Vector3, y: Vector3, n: Vector3, col: Color, l: float, w: float) -> void:
	var q := [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
	for i: int in [0, 1, 2, 0, 2, 3]:
		var e: Array = q[i]
		_vert(st, c + x * float(e[0]) + y * float(e[1]), n, Vector2(0.5 + 0.5 * float(e[0]), 0.5 - 0.5 * float(e[1])), col, l, w)


## Coqueiro: tronco fino que verga para um lado e volta a subir, e uma coroa de folhas inteiras em espiral. As novas
## ficam em pé no meio; as velhas são mais compridas, caem e dobram os folíolos para baixo.
static func _coqueiro(b: Build, st: SurfaceTool, rg: RandomNumberGenerator, forma: int) -> void:
	var H: float = [8.6, 9.8, 7.6][forma % 3]
	var verga: float = [0.55, 1.5, 2.3][forma % 3]
	var tr: Array = []
	var rr: Array = []
	var n := 26
	for i in n + 1:
		var u := i / float(n)
		tr.append(Vector3(verga * (1.0 - pow(1.0 - u, 1.8)), H * u, 0.22 * verga * sin(u * 2.6)))
		rr.append(lerpf(0.150, 0.095, u) + 0.17 * exp(-u * 16.0) + 0.018 * sin(u * 9.0))
	b.tube(tr, rr, 12)
	var top: Vector3 = tr[-1]
	var eixo: Vector3 = (tr[-1] - tr[-3]).normalized()
	# palmito, cachos de coco e bainhas secas
	b.tube([top - eixo * 0.05, top + eixo * 0.35, top + eixo * 0.75], [0.12, 0.10, 0.03], 9)
	for i in 9:
		var a := i * OURO
		var p := top + Vector3(cos(a), 0, sin(a)) * rg.randf_range(0.17, 0.30) + Vector3.DOWN * rg.randf_range(0.10, 0.42)
		b.ball(p, rg.randf_range(0.085, 0.115), 9, Vector3(1, 1.18, 1))
		b.cyl(top + Vector3.UP * 0.05, p + Vector3.UP * 0.08, 0.012, 4)
	var nf := 27
	for i in nf:
		var idade := i / float(nf - 1)                   # 0 a folha nova do meio, 1 a mais velha
		var a := i * OURO + rg.randf_range(-0.12, 0.12)
		var dv := Vector3(cos(a), 0, sin(a))
		var lado := Vector3(-dv.z, 0, dv.x)
		var seca := i == nf - 1 or (i == nf - 3 and forma == 1)
		var L := lerpf(2.7, 4.1, smoothstep(0.0, 0.45, idade)) * rg.randf_range(0.93, 1.06)
		var sobe := lerpf(1.42, -0.42, pow(idade, 0.82)) + rg.randf_range(-0.07, 0.07)
		var cai := lerpf(0.55, 1.50, smoothstep(0.0, 0.6, idade)) * (0.55 if seca else 1.0)
		var col := Color("#5d9040").lerp(Color("#86a044"), rg.randf() * 0.55).lerp(Color("#4d7a38"), 0.35 * idade)
		if seca:
			col = Color("#8c7a58")
		var dobra := lerpf(0.30, 0.95, idade)             # folíolos caídos dos dois lados da ráquis
		var gira := rg.randf_range(-0.30, 0.30)
		var p := top + eixo * lerpf(0.55, 0.0, idade) + dv * 0.07
		var pts: Array = []
		var ns := 10
		var passo := L / ns
		for k in ns + 1:
			var u := k / float(ns)
			var e := sobe - cai * pow(u, 1.25)
			var t := dv * cos(e) + Vector3.UP * sin(e)
			pts.append([p, t])
			p += t * passo
		for k in ns:
			for s: float in [-1.0, 1.0]:
				var q: Array = []
				for j in 2:
					var u := (k + j) / float(ns)
					var c: Vector3 = pts[k + j][0]
					var t: Vector3 = pts[k + j][1]
					var sd := lado.rotated(t, gira * u)
					var cima := sd.cross(t).normalized()
					if cima.y < 0.0 and absf(t.y) < 0.95:
						cima = -cima
					var fora := (sd * s * cos(dobra) - cima * sin(dobra)).normalized()
					var hw := 0.98 * (L / 4.1)
					var nr := (cima * 0.75 + fora * 0.30 + Vector3.UP * 0.25 + dv * 0.15 * u).normalized()
					var luz := clampf(0.42 + 0.58 * smoothstep(0.0, 0.35, u) - 0.22 * idade * (1.0 - u), 0.15, 1.0)
					q.append([c, nr, Vector2(0.5, 1.0 - u), luz * 0.85, u])
					q.append([c + fora * hw + t * 0.10, nr, Vector2(0.5 + 0.5 * s, 1.0 - u), luz, u])
				for ix: int in [0, 1, 3, 0, 3, 2]:
					var v: Array = q[ix]
					_vert(st, v[0], v[1], v[2], col, v[3], 1.5 * float(v[4]) * float(v[4]))


## Árvore adulta: raízes à mostra, galhos mestres que se dividem e tufos presos nas pontas, com vãos de céu entre eles.
static func _arvore(b: Build, st: SurfaceTool, rg: RandomNumberGenerator, forma: int, fino: int) -> void:
	# fuste, altura da copa, raio da copa, achatamento, cor
	var F: Array = [[2.6, 5.2, 3.5, 0.84, "#4a6c30"], [3.3, 6.2, 2.9, 1.10, "#5d7a38"], [2.3, 4.7, 4.1, 0.58, "#527134"], [2.1, 4.6, 2.5, 1.12, "#456a35"]][forma % 4]
	var fuste := float(F[0])
	var yc := float(F[1])
	var R := float(F[2])
	var ach := float(F[3])
	var base := Color.html(str(F[4]))
	var pe := Vector3(rg.randf_range(-0.12, 0.12), fuste, rg.randf_range(-0.12, 0.12))
	b.tube([Vector3(0, -0.15, 0), Vector3(0.0, 0.18, 0), Vector3(0.03, 0.7, 0.02), pe * Vector3(0.6, 0.55, 0.6), pe], [0.50, 0.34, 0.26, 0.215, 0.20], 12)
	for i in 5:
		var a := TAU * i / 5.0 + rg.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		b.tube([d * 0.10 + Vector3.UP * 0.55, d * 0.30 + Vector3.UP * 0.16, d * rg.randf_range(0.62, 0.95) - Vector3.UP * 0.06], [0.10, 0.095, 0.025], 7)
	var centro := Vector3(0, yc, 0)
	var tufos: Array = []                                # [centro, raio]
	var mestres := 5 + forma % 3
	for i in mestres:
		var a := TAU * i / mestres + rg.randf_range(-0.35, 0.35)
		var alto := rg.randf_range(-0.35, 0.75)
		var alvo := centro + Vector3(cos(a) * cos(alto), sin(alto) * ach, sin(a) * cos(alto)) * R * rg.randf_range(0.58, 0.80)
		var meio := pe.lerp(alvo, 0.5) + Vector3(0, -0.25 + rg.randf_range(-0.1, 0.2), 0)
		b.tube([pe - Vector3.UP * rg.randf_range(0.0, 0.5), meio, alvo], [0.135, 0.085, 0.035], 8)
		tufos.append([alvo, R * rg.randf_range(0.34, 0.44)])
		for j in 3:
			var d := (Vector3(rg.randfn(), rg.randfn() * 0.6 + 0.25, rg.randfn()) + (alvo - centro).normalized() * 0.9).normalized()
			var fim := alvo + d * R * rg.randf_range(0.26, 0.46)
			var solta := meio.lerp(alvo, rg.randf_range(0.4, 0.9))
			if fino > 0:
				b.tube([solta, fim], [0.045, 0.014], 5)
			tufos.append([fim, R * rg.randf_range(0.22, 0.34)])
	tufos.append([centro + Vector3(0, R * ach * 0.72, 0), R * 0.42])
	tufos.append([centro + Vector3(R * 0.2, R * ach * 0.25, -R * 0.15), R * 0.46])
	b.tube([pe, centro + Vector3(0, R * ach * 0.55, 0)], [0.13, 0.03], 7)
	var nc: int = [8, 15, 26][fino]
	var ampl: float = [1.70, 1.28, 1.0][fino]
	for q: Array in tufos:
		var c0: Vector3 = q[0]
		var r := float(q[1])
		var tom := base.lerp(Color("#84974c"), rg.randf() * 0.45)
		for i in nc:
			var dv := Vector3(rg.randfn(), rg.randfn() * 0.8 + 0.12, rg.randfn()).normalized()
			var c := c0 + dv * r * rg.randf_range(0.42, 1.0)
			var rel := (c - centro) / Vector3(R, R * ach, R)
			var nn := (rel.normalized() * 0.65 + dv * 0.45 + Vector3.UP * 0.35).normalized()
			var f := (dv * 0.8 + Vector3.UP * 0.35 + Vector3(rg.randfn(), rg.randfn(), rg.randfn()) * 0.45).normalized()
			var x := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized().rotated(f, rg.randf() * TAU)
			var y := f.cross(x)
			var sz := rg.randf_range(0.50, 0.80) * ampl
			var l := clampf(0.10 + 0.58 * smoothstep(0.25, 1.05, rel.length()) + 0.30 * (rel.y * 0.5 + 0.5) + 0.10 * dv.y, 0.10, 1.0)
			_cartao(st, c, x * sz, y * sz, nn, tom.lerp(Color("#7d9148"), rg.randf() * 0.25), l, 0.9)


## Pinheiro: galhos que descem embaixo e sobem perto da ponta, dois cartões cruzados por galho.
static func _pinheiro(b: Build, st: SurfaceTool, rg: RandomNumberGenerator, forma: int, fino: int) -> void:
	var H := 8.4 + forma * 1.5
	b.tube([Vector3(0, -0.1, 0), Vector3(0, 0.3, 0), Vector3(0, H * 0.5, 0), Vector3(0, H, 0)], [0.27, 0.19, 0.11, 0.015], 9)
	# galhos em espiral, sem andares marcados: cada um tem altura, comprimento e queda próprios
	var n: int = [60, 96, 176][fino]
	var larg := 1.85 + 0.25 * forma
	for i in n:
		var u := i / float(n - 1)
		var y := lerpf(0.75, H - 0.28, pow(u, 0.80)) + rg.randf_range(-0.16, 0.16) * (1.0 - u)
		var alt := clampf(y / H, 0.0, 1.0)
		var R := lerpf(larg, 0.24, pow(alt, 0.90)) * rg.randf_range(0.70, 1.14)
		var a := i * OURO + rg.randf_range(-0.25, 0.25)
		var inc := lerpf(-0.42, 0.66, alt) + rg.randf_range(-0.16, 0.14)
		var dv := Vector3(cos(a) * cos(inc), sin(inc), sin(a) * cos(inc))
		var sv := Vector3(-sin(a), 0, cos(a))
		var c := Vector3(0, y, 0) + dv * R * 0.50
		var col := Color("#48694a").lerp(Color("#6d8a58"), rg.randf() * 0.6)
		var l := lerpf(0.50, 1.0, alt) * rg.randf_range(0.80, 1.0)
		var nn := (dv * 0.60 + Vector3.UP * 0.70).normalized()
		for g: float in ([-0.40, 0.40] if fino == 2 else [0.0]):
			_cartao(st, c, sv.rotated(dv, g) * R * (0.50 if fino == 2 else 0.64), dv * R * 0.54, (nn + sv * g * 0.5).normalized(), col, l, 0.35)


## Arbusto baixo e redondo, de um metro.
static func _arbusto(b: Build, st: SurfaceTool, rg: RandomNumberGenerator, forma: int, fino: int) -> void:
	for i in 6:
		var a := TAU * i / 6.0 + rg.randf()
		b.tube([Vector3.ZERO, Vector3(cos(a) * 0.35, 0.55, sin(a) * 0.35)], [0.03, 0.01], 5)
	var base := Color.html(["#4c7034", "#617c3a", "#3f6638"][forma % 3])
	for i in [18, 30, 54][fino]:
		var dv := Vector3(rg.randfn(), absf(rg.randfn()) * 0.9, rg.randfn()).normalized()
		var c := Vector3(0, 0.28, 0) + dv * Vector3(0.66, 0.62, 0.66) * rg.randf_range(0.55, 1.0)
		var f := (dv + Vector3(rg.randfn(), rg.randfn(), rg.randfn()) * 0.4).normalized()
		var x := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized().rotated(f, rg.randf() * TAU)
		var sz := rg.randf_range(0.24, 0.38)
		_cartao(st, c, x * sz, f.cross(x) * sz, (dv + Vector3.UP * 0.5).normalized(), base.lerp(Color("#8a9a50"), rg.randf() * 0.4), clampf(0.25 + c.y * 0.85, 0.2, 1.0), 0.35)


## Moita de capim: quatro lâminas de textura cruzadas, abertas em cima.
static func _capim(st: SurfaceTool, rg: RandomNumberGenerator) -> void:
	for i in 5:
		var a := PI * i / 5.0 + rg.randf_range(-0.2, 0.2)
		var x := Vector3(cos(a), 0, sin(a))
		var f := Vector3(-x.z, 0, x.x) * rg.randf_range(-0.22, 0.22)
		var h := rg.randf_range(0.55, 0.80)
		var w := h * 0.95
		var col := Color("#7f8c52").lerp(Color("#a09a68"), rg.randf())
		for ix: int in [0, 1, 2, 0, 2, 3]:
			var e: Array = [[-1.0, 0.0], [1.0, 0.0], [1.0, 1.0], [-1.0, 1.0]][ix]
			_vert(st, x * w * float(e[0]) + (Vector3.UP * h + f) * float(e[1]), (Vector3.UP + x * 0.2 * float(e[0])).normalized(), Vector2(0.5 + 0.5 * float(e[0]), 1.0 - float(e[1])), col, 0.45 + 0.55 * float(e[1]), float(e[1]) * 1.2)


## Pedra de um metro: esfera cortada por planos (faces de fratura) e amassada por ruído, meio enterrada.
static func _rocha(forma: int, fino: int) -> ArrayMesh:
	var rg := RandomNumberGenerator.new()
	rg.seed = 90 + forma * 7
	var no := FastNoiseLite.new()
	no.seed = 5 + forma
	no.frequency = 0.9
	no.fractal_octaves = 4
	var cortes: Array = []
	for i in 9:
		cortes.append([Vector3(rg.randfn(), rg.randfn() * 0.7, rg.randfn()).normalized(), rg.randf_range(0.62, 0.92)])
	var esc := Vector3(rg.randf_range(0.75, 1.15), rg.randf_range(0.50, 0.80), rg.randf_range(0.70, 1.0)) * 0.62
	var na: int = [14, 22, 34][fino]
	var nb := na / 2
	var P := PackedVector3Array()
	for j in nb + 1:
		for i in na + 1:
			var a := TAU * (i % na) / na
			var e := PI * j / nb
			var d := Vector3(cos(a) * sin(e), cos(e), sin(a) * sin(e))
			var r := 1.0
			for c: Array in cortes:
				var k := d.dot(c[0])
				if k > 0.05:
					r = minf(r, float(c[1]) / k)
			r += 0.13 * no.get_noise_3dv(d * 1.6) + 0.05 * no.get_noise_3dv(d * 5.0)
			P.append(d * r * esc + Vector3(0, esc.y * 0.42, 0))
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	var w := na + 1
	for j in nb + 1:
		for i in w:
			var e1 := P[j * w + (i + 1) % na] - P[j * w + (i - 1 + na) % na]
			var e2 := P[mini(j + 1, nb) * w + i] - P[maxi(j - 1, 0) * w + i]
			var n := e1.cross(e2)
			var fora := P[j * w + i] - Vector3(0, esc.y * 0.42, 0)
			n = n.normalized() if n.length_squared() > 1e-10 else fora.normalized()
			N.append(n if n.dot(fora) > 0.0 else -n)
	for j in nb:
		for i in na:
			var q := j * w + i
			I.append_array(PackedInt32Array([q, q + 1, q + w, q + 1, q + w + 1, q + w]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
