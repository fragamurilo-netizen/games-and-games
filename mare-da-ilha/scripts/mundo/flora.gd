class_name Flora
extends Node3D
## Coqueiros, árvores, arbustos e capim plantados na terra do pico. Malhas feitas aqui, em lotes por
## quadra para o motor descartar o que está fora da vista.

var rel: Relevo
var mar: Mar
var rng := RandomNumberGenerator.new()

const PAU := Color(0.24, 0.19, 0.14)


static func _mat(tex: String, tinta: Vector3, vento: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/folha.gdshader")
	m.set_shader_parameter("tex", Texturas.de("res://assets/flora/%s.png" % tex))
	m.set_shader_parameter("tex_n", Texturas.de("res://assets/flora/%s_n.png" % tex, true))
	m.set_shader_parameter("com_n", 1.0)
	m.set_shader_parameter("tinta", tinta)
	m.set_shader_parameter("vento", vento)
	return m


## Tubo afinando pelos pontos. mexe = quanto o vento leva cada ponto.
static func _tubo(st: SurfaceTool, pts: Array, raios: Array, lados: int, cor: Color, mexe: Array = []) -> void:
	var fio := 0.0
	var an := []
	for i in pts.size():
		var p: Vector3 = pts[i]
		var d := ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var x := d.cross(Vector3(0.13, 0.2, 0.97)).normalized()
		var y := x.cross(d)
		if i > 0:
			fio += p.distance_to(pts[i - 1])
		var a := []
		for k in lados + 1:
			var g := TAU * k / lados
			var n := x * cos(g) + y * sin(g)
			a.append([p + n * float(raios[i]), n, Vector2(float(k) / lados, fio), float(mexe[i]) if not mexe.is_empty() else 0.0])
		an.append(a)
	st.set_color(cor)
	for i in pts.size() - 1:
		for k in lados:
			for v: Array in [an[i][k], an[i][k + 1], an[i + 1][k], an[i][k + 1], an[i + 1][k + 1], an[i + 1][k]]:
				st.set_normal(v[1]); st.set_uv(v[2]); st.set_uv2(Vector2(v[3], 0)); st.add_vertex(v[0])


## Tira de folha comprida (palma, bananeira): nasce em p, sai na direção a, arqueia e tem as abas caídas.
static func _tira(st: SurfaceTool, p: Vector3, a: float, ini: float, comp: float, larg: float, arco: float, aba: float, uv: Rect2, sombra: float, seg := 8) -> void:
	var frente := Vector3(cos(a), 0, sin(a)); var lado := Vector3(-sin(a), 0, cos(a))
	var ang := ini; var ant := []
	for k in seg + 1:
		var t := float(k) / seg
		var dirv := frente * cos(ang) + Vector3.UP * sin(ang)
		var nor := Vector3.UP * cos(ang) - frente * sin(ang)
		var cai := aba * (0.5 + t)
		var bord := []
		for u: float in [-1.0, 0.0, 1.0]:
			bord.append([p + lado * larg * u * cos(cai) - nor * absf(u) * larg * sin(cai), (nor + lado * u * cai).normalized(), Vector2(uv.position.x + uv.size.x * (u * 0.5 + 0.5), uv.end.y - uv.size.y * t), t])
		if k > 0:
			for q in 2:
				for v: Array in [ant[q], ant[q + 1], bord[q], ant[q + 1], bord[q + 1], bord[q]]:
					st.set_uv(v[2]); st.set_color(Color(0.25 + 1.7 * float(v[3]), sombra, 0)); st.set_normal(v[1]); st.set_tangent(Plane(lado.x, lado.y, lado.z, 1.0)); st.add_vertex(v[0])
		ant = bord
		p += dirv * comp / seg
		ang -= arco / seg * (0.6 + 0.8 * t)


static func coqueiro(sem: int, alt: float, mf: Material, mc: Material, folhas := 24) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirc := r.randf() * TAU; var inc := r.randf_range(0.10, 0.34) * alt
	var pts := []; var rs := []; var mx := []
	for i in 15:
		var t := i / 14.0
		pts.append(Vector3(cos(dirc) * inc * (t * t * 1.4 - 0.4 * t * t * t), alt * t - 0.4, sin(dirc) * inc * (t * t * 1.4 - 0.4 * t * t * t)))
		rs.append(lerpf(0.165, 0.105, pow(t, 0.5)) + 0.13 * exp(-t * 16.0) + 0.05 * exp(-(1.0 - t) * 26.0))
		mx.append(t * t * 0.7)
	_tubo(st, pts, rs, 9, Color(0.40, 0.36, 0.30, 1.0), mx)
	var topo: Vector3 = pts[14]
	for i in 11:
		var a := r.randf() * TAU
		var c := topo + Vector3(cos(a) * 0.25, -0.12 - r.randf() * 0.28, sin(a) * 0.25)
		var v := Color(0.20, 0.27, 0.06, 0.0) if r.randf() < 0.6 else Color(0.30, 0.20, 0.06, 0.0)
		_tubo(st, [c + Vector3(0, -0.15, 0), c + Vector3(0, -0.10, 0), c, c + Vector3(0, 0.09, 0), c + Vector3(0, 0.14, 0)], [0.015, 0.085, 0.118, 0.085, 0.02], 7, v, [0.7, 0.7, 0.7, 0.7, 0.7])
	var m := st.commit()
	m.surface_set_material(0, mc)
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in folhas:
		var velha := float(i) / folhas
		_tira(st, topo + Vector3(0, 0.08, 0), TAU * i * 0.381966 + r.randf_range(-0.15, 0.15), lerpf(1.38, -0.62, pow(velha, 1.1)) + r.randf_range(-0.1, 0.1),
			r.randf_range(3.7, 4.7) * lerpf(0.75, 1.0, minf(velha * 4.0, 1.0)), 0.60, lerpf(0.9, 1.25, velha) + r.randf_range(-0.15, 0.2), lerpf(0.45, 0.95, velha), Rect2(0, 0, 1, 1), lerpf(1.0, 0.72, velha), 9)
	st.commit(m)
	m.surface_set_material(1, mf)
	return m


## Bananeira: touceira de folhas largas.
static func bananeira(sem: int, mf: Material, mc: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pes := []
	for k in 3:
		var a := r.randf() * TAU
		var b := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else r.randf_range(0.5, 0.9))
		var h := r.randf_range(1.5, 2.3) * (1.0 if k == 0 else 0.6)
		pes.append([b, h])
		_tubo(st, [b + Vector3(0, -0.2, 0), b + Vector3(0.02, h * 0.5, 0), b + Vector3(0.05, h, 0.03)], [0.15, 0.12, 0.07], 8, Color(0.22, 0.25, 0.10, 0.0), [0.0, 0.1, 0.3])
	var m := st.commit(); m.surface_set_material(0, mc)
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in pes:
		for i in 8:
			_tira(st, (p[0] as Vector3) + Vector3(0.05, float(p[1]) - 0.05, 0.03), TAU * i * 0.381966 + r.randf(), r.randf_range(0.75, 1.35), r.randf_range(1.5, 2.2) * (float(p[1]) / 2.0 + 0.2), 0.36, r.randf_range(1.3, 2.1), 0.32, Rect2(0.735, 0.507, 0.197, 0.486), 1.0, 8)
	st.commit(m); m.surface_set_material(1, mf)
	return m


## Ramo com folhas: cartão dobrado que nasce no galho e aponta para fora.
static func _ramo(st: SurfaceTool, p: Vector3, d: Vector3, cima: Vector3, tam: float, quadro: int, luz: float, mexe: float, n: Vector3, flor := 0.0) -> void:
	var lado := d.cross(cima).normalized()
	var up := lado.cross(d).normalized()
	var u0 := (quadro % 3) / 3.0; var v0 := (quadro / 3) * 0.5
	var meio := quadro == 4
	var fil := []
	for j in 3:
		var t := j / 2.0
		var o := p + d * tam * (t - (0.5 if meio else 0.0)) - up * tam * 0.16 * t * t
		var l := []
		for u: float in [-1.0, 0.0, 1.0]:
			l.append([o + lado * u * tam * 0.5 - up * absf(u) * tam * 0.10, Vector2(u0 + (u * 0.5 + 0.5) / 3.0, v0 + (1.0 - t) * 0.5), mexe * (0.7 + 0.5 * t)])
		fil.append(l)
	var nn := (n * 0.75 + up * 0.45).normalized()
	for j in 2:
		for k in 2:
			for v: Array in [fil[j][k], fil[j][k + 1], fil[j + 1][k], fil[j][k + 1], fil[j + 1][k + 1], fil[j + 1][k]]:
				st.set_uv(v[1]); st.set_color(Color(v[2], luz, flor)); st.set_normal(nn); st.set_tangent(Plane(lado.x, lado.y, lado.z, 1.0)); st.add_vertex(v[0])


## Árvore de verdade: tronco que abre em galhos grossos, cada ponta da copa ligada por um galho fino
## e coberta de ramos. fino = false é a mesma copa vista de longe, com menos ramos e maiores.
static func arvore(sem: int, alt: float, copa: Vector3, quadro: int, mf: Material, mc: Material, fino := true, andares := false) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var tr := SurfaceTool.new(); tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fo := SurfaceTool.new(); fo.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cen := Vector3(r.randf_range(-0.4, 0.4), alt - copa.y, r.randf_range(-0.4, 0.4))
	var forq := Vector3(cen.x * 0.5, alt * (0.62 if andares else 0.30), cen.z * 0.5)
	var rt := alt * 0.030
	var lados := 9 if fino else 5
	var torto := Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3))
	if andares:
		_tubo(tr, [Vector3(0, -0.4, 0), torto * 0.4 + Vector3(0, alt * 0.25, 0), forq, Vector3(cen.x, alt * 0.93, cen.z)], [rt * 1.5, rt, rt * 0.7, 0.03], lados, PAU, [0.0, 0.02, 0.2, 0.6])
	else:
		_tubo(tr, [Vector3(0, -0.4, 0), Vector3(0, 0.15, 0), torto + Vector3(0, alt * 0.16, 0), forq], [rt * 1.75, rt * 1.2, rt * 0.95, rt * 0.85], lados, PAU, [0.0, 0.0, 0.02, 0.06])
	# galhos grossos
	var gs := []
	var ng := 14 if andares else 6
	for k in ng:
		var a := TAU * k * 0.381966 + r.randf_range(-0.3, 0.3)
		if andares:
			var an := k / 5
			var y := alt * (0.42 + 0.22 * an)
			var raio: float = copa.x * float([1.0, 0.82, 0.52][mini(an, 2)])
			var b := Vector3(cen.x * 0.6, y, cen.z * 0.6)
			var f := b + Vector3(cos(a) * raio, raio * 0.13, sin(a) * raio)
			gs.append([b, b.lerp(f, 0.5) + Vector3(0, 0.12, 0), f, rt * 0.42])
		else:
			var el := 0.45 if k < 4 else 1.15
			var f := cen + Vector3(cos(a) * cos(el), sin(el) * 0.75 - 0.15, sin(a) * cos(el)) * copa * 0.66
			var b := forq + Vector3(0, r.randf_range(-0.05, 0.12) * alt * (1.0 if k else 0.0), 0)
			gs.append([b, b.lerp(f, 0.5) + Vector3(cos(a), -0.2, sin(a)) * copa.x * 0.10, f, rt * r.randf_range(0.42, 0.60)])
	for g: Array in gs:
		_tubo(tr, [g[0], g[1], g[2]], [g[3], float(g[3]) * 0.66, float(g[3]) * 0.28], 6 if fino else 3, PAU, [0.06, 0.2, 0.5])
	# pontas espalhadas por igual na casca da copa
	var pontas := []
	if andares:
		for g: Array in gs:
			for q in 5:
				var t := 0.40 + 0.15 * q
				var e := (g[2] as Vector3) - (g[0] as Vector3); var l2 := e.cross(Vector3.UP).normalized() * (1.0 if q % 2 == 0 else -1.0)
				var p := (g[0] as Vector3).lerp(g[2], t) + Vector3(0, 0.12, 0)
				pontas.append([p + (e.normalized() * 0.5 + l2 * r.randf_range(0.5, 0.9)) * copa.x * 0.24 * (1.25 - 0.5 * t), p])
			pontas.append([g[2], g[1]])
	else:
		var np := 58 if fino else 40
		for i in np:
			var y := 1.0 - 1.52 * (i + 0.5) / np
			var a := TAU * i * 0.381966 * 1.0
			var rr := sqrt(maxf(1.0 - y * y, 0.0))
			var fundo := r.randf_range(0.70, 1.0) if i % 4 else r.randf_range(0.35, 0.6)
			var calo := 0.86 + 0.20 * sin(a * 3.0 + sem) * rr + 0.10 * sin(y * 7.0 + a * 2.0)
			var p := cen + Vector3(cos(a) * rr, y, sin(a) * rr) * copa * 0.86 * fundo * calo
			var melhor: Array = gs[0]; var d0 := 1e9
			for g: Array in gs:
				var q := (g[1] as Vector3).lerp(g[2], 0.6)
				if q.distance_to(p) < d0:
					d0 = q.distance_to(p); melhor = g
			pontas.append([p, (melhor[1] as Vector3).lerp(melhor[2], r.randf_range(0.2, 0.95))])
	for q: Array in pontas:
		var p: Vector3 = q[0]; var b: Vector3 = q[1]
		if fino:
			_tubo(tr, [b, b.lerp(p, 0.5) + Vector3(0, -0.06, 0), p], [rt * 0.17, rt * 0.11, rt * 0.05], 3, PAU, [0.4, 0.6, 0.9])
		var fora := (p - cen) / copa
		var luz := clampf(0.34 + 0.52 * fora.length() + 0.28 * fora.y, 0.30, 1.0) if not andares else clampf(0.62 + 0.38 * r.randf(), 0.0, 1.0)
		var nx := (p - cen + Vector3(0, copa.y * (0.5 if not andares else 3.0), 0)).normalized()
		var d0 := (p - b).normalized()
		if not andares:
			d0 = (d0 * 0.4 + (p - cen).normalized() * 0.8).normalized()
		var n := 5 if fino else 2
		for k in n:
			var d := (d0 + Vector3(r.randf_range(-0.8, 0.8), r.randf_range(-0.45, 0.55) * (0.4 if andares else 1.0), r.randf_range(-0.8, 0.8))).normalized()
			var cima := ((Vector3.UP * (2.2 if andares else 0.7) + nx) + Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.6, 0.6))).normalized()
			var tam := (copa.x * 0.115 + 0.62) * r.randf_range(0.85, 1.25) * (1.0 if fino else 1.55)
			_ramo(fo, p - d * tam * 0.30, d, cima, tam, quadro if fino or r.randf() < 0.45 else (4 if quadro in [0, 3] else quadro), clampf(luz * r.randf_range(0.88, 1.08), 0.2, 1.0), clampf(p.y / alt, 0.1, 1.0), nx)
	var m := ArrayMesh.new()
	tr.commit(m); m.surface_set_material(0, mc)
	fo.commit(m); m.surface_set_material(1, mf)
	return m


## Arbusto: hastes saindo do chão cobertas de ramos. flor = quadro florido misturado.
static func arbusto(sem: int, tam: Vector3, quadro: int, mf: Material, n := 30, florido := false) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var fo := SurfaceTool.new(); fo.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a := TAU * i * 0.381966; var y := pow((i + 0.5) / n, 0.8)
		var rr := sqrt(maxf(1.0 - y * y * 0.95, 0.0)) * r.randf_range(0.55, 0.95)
		var p := Vector3(cos(a) * rr * tam.x, y * tam.y * 0.86, sin(a) * rr * tam.z)
		var nx := (p + Vector3(0, tam.y * 0.4, 0)).normalized()
		var d := (nx + Vector3(r.randf_range(-0.5, 0.5), r.randf_range(-0.1, 0.5), r.randf_range(-0.5, 0.5))).normalized()
		var t := (0.40 + tam.x * 0.28) * r.randf_range(0.85, 1.2)
		var fl := florido and r.randf() < 0.62 and y > 0.2
		_ramo(fo, p - d * t * 0.45, d, (Vector3.UP + nx + Vector3(r.randf_range(-0.7, 0.7), 0, r.randf_range(-0.7, 0.7))).normalized(), t, 2 if fl else quadro, clampf(0.45 + 0.6 * y, 0.0, 1.0), 0.15 + y * 0.35, nx, 1.0 if fl else 0.0)
	var m := fo.commit(); m.surface_set_material(0, mf)
	return m


## Copa da mata vista de longe: moitas cheias em volta de uma bola.
static func copa_longe(sem: int, alt: float, copa: Vector3, mf: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var fo := SurfaceTool.new(); fo.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cen := Vector3(0, alt - copa.y, 0)
	for i in 22:
		var y := 1.0 - 1.35 * (i + 0.5) / 22.0; var a := TAU * i * 0.381966; var rr := sqrt(maxf(1.0 - y * y, 0.0))
		var e := Vector3(cos(a) * rr, y, sin(a) * rr)
		var p := cen + e * copa * r.randf_range(0.66, 0.92)
		var d := e.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
		_ramo(fo, p, d, (e + Vector3(0, 0.3, 0)).normalized(), copa.x * r.randf_range(0.85, 1.15), 4, clampf(0.55 + 0.45 * y, 0.25, 1.0), clampf(p.y / alt, 0.1, 1.0) * 0.8, (e + Vector3(0, 0.35, 0)).normalized())
	var m := fo.commit(); m.surface_set_material(0, mf)
	return m


static func tufo(sem: int, h: float, mf: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := r.randf() * PI
		var u := Vector3(cos(a), 0, sin(a)) * h * 1.1
		var o := Vector3(r.randf_range(-0.4, 0.4), -0.04, r.randf_range(-0.4, 0.4)) * h
		for q: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(q[0] * 0.5 + 0.5, 1.0 - q[1]))
			st.set_color(Color(q[1] * 0.7, 0.55 + 0.45 * q[1], 0))
			st.set_normal(Vector3.UP); st.set_tangent(Plane(u.x, 0, u.z, 1.0))
			st.add_vertex(o + u * q[0] + Vector3(0, h * r.randf_range(0.85, 1.1) * q[1], 0))
	var m := st.commit()
	m.surface_set_material(0, mf)
	return m


func montar(r: Relevo, p: Dictionary, livres: Array) -> void:
	rel = r
	mar = r.mar
	rng.seed = hash(p["id"])
	var t: Dictionary = p.get("terra", {})
	var tinta := Mar._v3(t.get("folha", [1.0, 1.0, 1.0]))
	var ve := 0.5 + absf(float(p.get("vento", 3.0))) * 0.10
	var mp := _mat("palma", tinta * 1.25, ve)
	var mg := _mat("folhas", tinta * 1.25, ve)
	var cas := ShaderMaterial.new()
	cas.shader = load("res://assets/shaders/casca.gdshader")
	cas.set_shader_parameter("vento", ve)
	var mt := _mat("capim", Mar._v3(t.get("folha_seca", [1.0, 1.0, 1.0])), ve)
	mt.set_shader_parameter("com_n", 0.0)
	mt.set_shader_parameter("lado_px", 512.0)
	# cada tipo: [malha de perto, malha de longe]
	var tipos := {
		"coqueiro": [[coqueiro(1, 9.0, mp, cas), null], [coqueiro(2, 11.5, mp, cas), null], [coqueiro(3, 7.0, mp, cas), null], [coqueiro(5, 4.2, mp, cas, 16), null]],
		"capim": [[tufo(8, 0.55, mt), null], [tufo(9, 0.8, mt), null]],
		"arvore": [], "arbusto": [], "mata": [], "bananeira": [[bananeira(3, mg, cas), null], [bananeira(4, mg, cas), null]],
	}
	for a: Array in [[4, 7.5, Vector3(3.9, 2.6, 3.9), 0, false], [5, 9.8, Vector3(4.4, 3.5, 4.4), 3, false], [6, 6.6, Vector3(4.2, 2.6, 4.2), 1, true], [7, 5.2, Vector3(2.7, 1.9, 2.7), 0, false]]:
		(tipos["arvore"] as Array).append([arvore(a[0], a[1], a[2], a[3], mg, cas, true, a[4]), arvore(a[0], a[1], a[2], a[3], mg, cas, false, a[4])])
	for a: Array in [[6, Vector3(1.25, 1.15, 1.25), 0, false], [7, Vector3(0.95, 0.75, 0.95), 3, false], [8, Vector3(1.5, 1.7, 1.4), 1, false], [9, Vector3(1.35, 1.35, 1.35), 0, true]]:
		(tipos["arbusto"] as Array).append([arbusto(a[0], a[1], a[2], mg, 34, a[3]), arbusto(a[0], a[1] * 1.08, a[2], mg, 13, a[3])])
	for a: Array in [[14, 6.5, Vector3(3.6, 2.6, 3.6)], [15, 8.5, Vector3(4.4, 3.4, 4.4)], [16, 5.0, Vector3(3.0, 2.0, 3.0)]]:
		(tipos["mata"] as Array).append([copa_longe(a[0], a[1], a[2], mg), null])
	var plano: Dictionary = p.get("flora", {"coqueiro": 0.5, "arvore": 0.7, "arbusto": 1.0, "capim": 0.8})
	var ini := float(p.get("flora_inicio", 46.0))
	for k: String in ["coqueiro", "arvore", "arbusto", "bananeira", "capim", "mata"]:
		var pad := 0.0
		if k == "mata":
			pad = float(t.get("verde", 0.8)) * float(plano.get("arvore", 0.0))
		elif k == "bananeira":
			pad = float(plano.get("coqueiro", 0.0))
		var dens := float(plano.get(k, pad))
		if dens <= 0.0:
			continue
		var alcance: float = {"coqueiro": 260.0, "arvore": 640.0, "arbusto": 220.0, "bananeira": 90.0, "capim": 90.0, "mata": 1100.0}[k]
		var n := int({"coqueiro": 260.0, "arvore": 1700.0, "arbusto": 1100.0, "bananeira": 90.0, "capim": 2600.0, "mata": 11000.0}[k] * dens)
		_espalha(tipos[k], n, ini, alcance, k, livres)


func _espalha(malhas: Array, n: int, ini: float, alcance: float, tipo: String, livres: Array) -> void:
	var lotes := {}
	var lote: float = {"mata": 280.0, "arvore": 56.0, "arbusto": 40.0, "coqueiro": 110.0, "capim": 140.0}.get(tipo, 70.0)
	var ru := FastNoiseLite.new(); ru.seed = 5; ru.frequency = 0.012
	var meia: float = {"mata": 1300.0, "arvore": 800.0, "capim": 170.0, "bananeira": 200.0}.get(tipo, 420.0)
	if tipo == "mata":
		ini += 130.0
	for i in n:
		var x := rng.randf_range(-meia, meia)
		var u := rng.randf()
		var r := ini + (u * u if tipo in ["coqueiro", "arbusto"] else u) * alcance
		var z := mar.praia_z(x) + r
		if ru.get_noise_2d(x, z) < rng.randf_range(-0.5, 0.15):
			continue
		var fora := rel.na_estrada(x, z, 4.2 if tipo in ["arvore", "bananeira"] else 3.4)
		for l: Array in livres:
			if absf(x - float(l[0])) < float(l[2]) and absf(z - float(l[1])) < float(l[3]):
				fora = true
				break
		if fora:
			continue
		var y := rel.altura(x, z)
		if y < 2.2:
			continue
		var gx := rel.altura(x + 3.0, z) - rel.altura(x - 3.0, z)
		var gz := rel.altura(x, z + 3.0) - rel.altura(x, z - 3.0)
		if Vector2(gx, gz).length() / 6.0 > (1.0 if tipo in ["arbusto", "capim"] else 0.72):
			continue
		var e := rng.randf_range(0.75, 1.3)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(e, e * rng.randf_range(0.9, 1.12), e))
		var k := "%d|%d|%d" % [rng.randi() % malhas.size(), floori(x / lote), floori(z / lote)]
		if not lotes.has(k):
			lotes[k] = []
		(lotes[k] as Array).append(Transform3D(b, Vector3(x, y - 0.05, z)))
	var troca: float = {"arvore": 85.0, "arbusto": 48.0}.get(tipo, 0.0)
	for k: String in lotes:
		var par: Array = malhas[int(k.get_slice("|", 0))]
		var ts: Array = lotes[k]
		for lv in 2:
			if par[lv] == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = par[lv]
			mm.instance_count = ts.size()
			for i in ts.size():
				mm.set_instance_transform(i, ts[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.extra_cull_margin = 2.0
			if troca > 0.0:
				if lv == 0:
					mi.visibility_range_end = troca
				else:
					mi.visibility_range_begin = troca
			if tipo == "capim":
				mi.visibility_range_end = 130.0
			if tipo in ["mata", "capim"] or (tipo == "arbusto" and lv == 1):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if tipo == "arbusto" and lv == 1:
				mi.visibility_range_end = 420.0
			add_child(mi)
