class_name Vida
extends Node3D
## O fundo do mar para quem mergulha: recife ou pedra com alga, cardumes, tartaruga, raia e conchas
## para achar. O que a pessoa vê de perto entra no caderno e paga uma vez; concha paga sempre.

signal achou(texto: String, valor: int)

const ESPECIES := {
	"sargentinho": ["Sargentinho", 100], "cirurgiao": ["Cirurgião-azul", 150], "xareu": ["Xaréu", 150], "papagaio": ["Peixe-papagaio", 200],
	"sardinha": ["Sardinha", 100], "tartaruga": ["Tartaruga-verde", 300], "raia": ["Raia-chita", 300], "manta": ["Raia-manta", 500],
}
# comprimento (m), altura/comprimento, grossura/comprimento, desenho, cores, quantos, cardume (larg, alt, comp), velocidade
const PEIXES := {
	"sargentinho": [0.17, 0.50, 0.17, 0, Color(0.86, 0.74, 0.14), Color(0.02, 0.02, 0.03), Color(0.74, 0.80, 0.80), 46, Vector3(1.7, 0.9, 3.2), 0.55],
	"cirurgiao": [0.24, 0.52, 0.15, 2, Color(0.035, 0.13, 0.62), Color(0.008, 0.010, 0.03), Color(0.92, 0.70, 0.04), 26, Vector3(1.5, 0.8, 4.0), 0.70],
	"xareu": [0.62, 0.34, 0.15, 1, Color(0.20, 0.30, 0.34), Color(0.03, 0.03, 0.04), Color(0.72, 0.77, 0.78), 34, Vector3(2.2, 1.3, 7.0), 1.45],
	"papagaio": [0.42, 0.38, 0.19, 3, Color(0.05, 0.42, 0.40), Color(0.62, 0.20, 0.30), Color(0.16, 0.60, 0.46), 9, Vector3(2.4, 0.5, 5.0), 0.60],
	"sardinha": [0.15, 0.22, 0.13, 1, Color(0.10, 0.20, 0.27), Color(0.05, 0.07, 0.09), Color(0.78, 0.82, 0.83), 240, Vector3(1.9, 1.3, 5.5), 1.05],
}
var mundo: Mundo
var mar: Mar
var s: Surfista
var perto := ""                   # frase da ação ao alcance da mão, ou ""
var conchas: Array = []           # {no, pos}
var _mats: Array[ShaderMaterial] = []
var _cardumes: Array = []         # {k, mat, centro, raio, no}
var _bichos: Array = []           # {k, no, mat, rumo, t, vel, fase}
var _alvo_concha := {}
var _sombras: Array[MultiMeshInstance3D] = []
var _fundo := false
var _t := 0.0
var _tica := 0.0
var rng := RandomNumberGenerator.new()


func montar(m: Mundo, sf: Surfista) -> void:
	mundo = m
	mar = m.mar
	s = sf
	rng.seed = hash(str(m.pico.get("id", "")))
	var coral := float(m.pico.get("coral", 0.0))
	_recife(coral)
	var lista: Array = ["sargentinho", "cirurgiao", "papagaio", "xareu"] if coral > 0.6 else (["sargentinho", "papagaio", "sardinha", "xareu"] if coral > 0.05 else ["sardinha", "xareu", "sargentinho"])
	for i in lista.size():
		_cardume(lista[i], i)
	if str(m.pico.get("id", "")) != "nazare":
		_bicho("tartaruga")
	_bicho("manta" if str(m.pico.get("id", "")) in ["cloudbreak", "teahupoo", "uluwatu"] else "raia")
	rng.randomize()
	for i in 6:
		_concha(i)


## Ponto de areia ou laje com água de sobra em cima, perto do pico.
func _lugar(fundo_min: float, fundo_max: float, larg := 70.0) -> Vector3:
	var x := 0.0
	var z := 0.0
	var y := 0.0
	for k in 40:
		x = rng.randf_range(-larg, larg)
		z = mar.z_pico + rng.randf_range(-46.0, 34.0)
		y = mar.chao(x, z)
		if y < -fundo_min and y > -fundo_max:
			break
	return Vector3(x, y, z)


func _mat(sh: String) -> ShaderMaterial:
	var q := ShaderMaterial.new()
	q.shader = load("res://assets/shaders/%s.gdshader" % sh)
	q.set_shader_parameter("ruido", Texturas.mar("ruido"))
	q.set_shader_parameter("espuma", Texturas.mar("espuma"))
	_mats.append(q)
	return q


# ------------------------------------------------------------------ recife

func _recife(coral: float) -> void:
	var tons := [Color(0.52, 0.33, 0.17), Color(0.44, 0.36, 0.14), Color(0.50, 0.20, 0.25), Color(0.30, 0.26, 0.44), Color(0.55, 0.45, 0.27)]
	var pecas: Array = []             # malha, quantos, menor, maior, polipo
	if coral > 0.05:
		pecas.append([_cabeca(3), int(230 * coral) + 30, 0.35, 1.25, 1.0])
		pecas.append([_galhos(5), int(260 * coral) + 20, 0.35, 0.95, 1.0])
		pecas.append([_mesa(9), int(130 * coral), 0.45, 1.20, 1.0])
	pecas.append([_pedra(4), int(lerpf(110, 40, coral)), 0.4, 1.7, 0.0])
	pecas.append([_alga(6), int(lerpf(260, 50, coral)), 0.5, 1.5, 0.0])
	var ru := FastNoiseLite.new()
	ru.seed = 11
	ru.frequency = 0.045
	for k in pecas.size():
		var q: Array = pecas[k]
		var alga: bool = k == pecas.size() - 1
		var pos: Array[Transform3D] = []
		var cor: Array[Color] = []
		var tenta := 0
		while pos.size() < int(q[1]) and tenta < int(q[1]) * 14:
			tenta += 1
			var x := rng.randfn(0.0, 42.0)
			var z := mar.z_pico + rng.randfn(-12.0, 22.0)
			var y := mar.chao(x, z)
			if y > -1.7 or ru.get_noise_2d(x, z) < 0.02 + 0.10 * rng.randf():
				continue
			# nada passa de um quarto da água: a prancha tem que passar por cima
			var e := minf(rng.randf_range(q[2], q[3]) * lerpf(0.9, 1.9, smoothstep(3.0, 9.0, -y)), -y * 0.27)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.14, 0.14))
			pos.append(Transform3D(b.scaled(Vector3(e, e * rng.randf_range(0.8, 1.15), e)), Vector3(x, y - 0.04 * e, z)))
			var c: Color = tons[rng.randi() % tons.size()] if k < pecas.size() - 2 else (Color(0.20, 0.23, 0.07) if alga else Color(0.24, 0.22, 0.19))
			cor.append(c.lightened(rng.randf() * 0.16))
		if pos.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q[0]
		mm.instance_count = pos.size()
		for i in pos.size():
			mm.set_instance_transform(i, pos[i])
			mm.set_instance_color(i, cor[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mt := _mat("recife")
		mt.set_shader_parameter("polipo", q[4])
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not alga:
			_sombras.append(mi)
		add_child(mi)


## Superfície de revolução amassada por ruído: `f(u, a)` devolve o ponto.
static func _casca(nu: int, na: int, f: Callable, col := Color(1, 1, 1, 0)) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nu + 1:
		for k in na + 1:
			var p: Vector3 = f.call(float(i) / nu, TAU * (k % na) / na)
			st.set_color(col)
			st.set_uv(Vector2(float(k) / na, clampf(p.y, 0.0, 1.0)))
			st.set_smooth_group(0)
			st.add_vertex(p)
	for i in nu:
		for k in na:
			var a := i * (na + 1) + k
			for z: int in [a, a + 1, a + na + 1, a + 1, a + na + 2, a + na + 1]:
				st.add_index(z)
	st.generate_normals()
	return st.commit()


static func _ru(sem: int, fr: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sem
	n.frequency = fr
	return n


static func _cabeca(sem: int) -> ArrayMesh:
	var n := _ru(sem, 0.9)
	var n2 := _ru(sem + 1, 3.2)
	return _casca(12, 24, func(u: float, a: float) -> Vector3:
		var th := u * PI * 0.56
		var d := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
		return d * Vector3(0.62, 0.72, 0.62) * (1.0 + 0.45 * n.get_noise_3dv(d) + 0.16 * n2.get_noise_3dv(d)) + Vector3(0, 0.12, 0))


static func _pedra(sem: int) -> ArrayMesh:
	var n := _ru(sem, 0.7)
	var n2 := _ru(sem + 1, 2.6)
	n2.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	return _casca(12, 22, func(u: float, a: float) -> Vector3:
		var th := u * PI * 0.6
		var d := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
		return d * Vector3(0.85, 0.52, 0.62) * (1.0 + 0.7 * n.get_noise_3dv(d) + 0.22 * n2.get_noise_3dv(d)))


static func _mesa(sem: int) -> ArrayMesh:
	var n := _ru(sem, 1.1)
	return _casca(9, 26, func(u: float, a: float) -> Vector3:
		# tampo por cima, vira na borda e volta para o pé
		var borda := 0.85 * (1.0 + 0.28 * n.get_noise_2d(cos(a) * 1.6, sin(a) * 1.6))
		var r := 0.0
		var y := 0.0
		if u < 0.6:
			r = borda * u / 0.6
			y = 0.52 + 0.10 * pow(u / 0.6, 2.0) + 0.05 * n.get_noise_2d(cos(a) * r * 5.0, sin(a) * r * 5.0)
		else:
			var v := (u - 0.6) / 0.4
			r = lerpf(borda * 0.98, 0.13, minf(v * 1.7, 1.0))
			y = lerpf(0.58, 0.0, pow(v, 0.7))
		return Vector3(cos(a) * r, y, sin(a) * r))


static func _galhos(sem: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sem
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := [0]
	var cone := func(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
		var ez := (b - a).normalized()
		var ex := ez.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var ey := ez.cross(ex)
		var K := 5
		for i in 2:
			for k in K:
				var g := TAU * k / K
				var d := ex * cos(g) + ey * sin(g)
				var p := (a if i == 0 else b) + d * (ra if i == 0 else rb)
				st.set_color(Color(1, 1, 1, 0)); st.set_uv(Vector2(0, clampf(p.y * 1.2, 0.0, 1.0))); st.set_normal(d); st.add_vertex(p)
		st.set_color(Color(1, 1, 1, 0)); st.set_uv(Vector2(0, 1)); st.set_normal(ez); st.add_vertex(b + ez * rb * 1.2)
		var o: int = n[0]
		for k in K:
			var q := (k + 1) % K
			for z: int in [o + k, o + K + k, o + q, o + q, o + K + k, o + K + q, o + K + k, o + 2 * K, o + K + q]:
				st.add_index(z)
		n[0] = o + 2 * K + 1
	for i in 15:
		var az := TAU * i / 15.0 + r.randf_range(-0.2, 0.2)
		var ab := r.randf_range(0.1, 1.0)
		var d := Vector3(cos(az) * ab, 1.1, sin(az) * ab).normalized()
		var a := Vector3(cos(az), 0, sin(az)) * ab * 0.16
		var m := a + d * r.randf_range(0.26, 0.42)
		cone.call(a, m, 0.050, 0.038)
		for k in 3:
			var d2 := (d + Vector3(r.randf_range(-0.7, 0.7), r.randf_range(0.0, 0.5), r.randf_range(-0.7, 0.7))).normalized()
			cone.call(m, m + d2 * r.randf_range(0.18, 0.36), 0.036, 0.017)
	return st.commit()


static func _alga(sem: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sem
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for i in 13:
		var az := r.randf() * TAU
		var o := Vector3(r.randf_range(-0.28, 0.28), 0, r.randf_range(-0.28, 0.28))
		var lado := Vector3(cos(az), 0, sin(az))
		var fora := Vector3(-sin(az), 0, cos(az))
		var h := r.randf_range(0.55, 1.0)
		var E := 7
		for e in E + 1:
			var u := float(e) / E
			var g := 0.055 * (0.35 + sin(PI * minf(u * 0.9 + 0.12, 1.0)))
			var c := o + Vector3.UP * h * u + fora * (0.22 * u * u) + lado * 0.03 * sin(u * 9.0 + i)
			for lr: float in [-1.0, 1.0]:
				st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(lr, u * h)); st.set_normal((fora + Vector3.UP * 0.6 + lado * lr * 0.4).normalized())
				st.add_vertex(c + lado * lr * g)
		for e in E:
			var q := n + e * 2
			for z: int in [q, q + 1, q + 2, q + 1, q + 3, q + 2]:
				st.add_index(z)
		n += (E + 1) * 2
	return st.commit()


# ------------------------------------------------------------------ cardumes

static func _peixe(L: float, alto: float, gros: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var M := 10
	var N := 11
	for i in N + 1:
		var u := float(i) / N * 0.84
		var q := u / 0.84
		var h := alto * 0.5 * (pow(sin(PI * pow(q, 0.62)), 0.8) * 0.93 + 0.07 + 0.05 * q) * smoothstep(-0.02, 0.10, q + 0.02)
		var g := gros * 0.5 * pow(sin(PI * clampf(pow(q, 0.60), 0.0, 1.0)), 0.85) + gros * 0.05 * (1.0 - q)
		for k in M + 1:
			var a := TAU * k / M
			st.set_uv(Vector2(u, 0.5 + 0.5 * cos(a))); st.set_uv2(Vector2.ZERO)
			st.set_smooth_group(0)
			st.add_vertex(Vector3(sin(a) * g, cos(a) * h, 0.5 - u) * L)
	for i in N:
		for k in M:
			var a := i * (M + 1) + k
			for z: int in [a, a + M + 1, a + 1, a + 1, a + M + 1, a + M + 2]:
				st.add_index(z)
	var n := (N + 1) * (M + 1)
	# cauda em V, dorsal e anal: folhas finas
	var folhas := [
		[Vector3(0, alto * 0.05, -0.32), Vector3(0, alto * 0.42, -0.56), Vector3(0, alto * 0.05, -0.43)], [Vector3(0, -alto * 0.05, -0.32), Vector3(0, -alto * 0.42, -0.56), Vector3(0, -alto * 0.05, -0.43)],
		[Vector3(0, alto * 0.05, -0.32), Vector3(0, -alto * 0.05, -0.32), Vector3(0, 0, -0.44)],
		[Vector3(0, alto * 0.40, 0.22), Vector3(0, alto * 0.68, -0.06), Vector3(0, alto * 0.26, -0.20)], [Vector3(0, alto * 0.45, 0.05), Vector3(0, alto * 0.68, -0.06), Vector3(0, alto * 0.30, -0.14)],
		[Vector3(0, -alto * 0.42, 0.02), Vector3(0, -alto * 0.62, -0.12), Vector3(0, -alto * 0.24, -0.20)],
		[Vector3(gros * 0.45, -alto * 0.06, 0.20), Vector3(gros * 1.1, -alto * 0.20, 0.04), Vector3(gros * 0.45, -alto * 0.14, 0.14)], [Vector3(-gros * 0.45, -alto * 0.06, 0.20), Vector3(-gros * 1.1, -alto * 0.20, 0.04), Vector3(-gros * 0.45, -alto * 0.14, 0.14)]]
	for f: Array in folhas:
		for p: Vector3 in f:
			st.set_uv(Vector2(0.5 - p.z, 0.75)); st.set_uv2(Vector2(1, 0))
			st.add_vertex(p * L)
		for z in 3:
			st.add_index(n + z)
		n += 3
	st.generate_normals()
	return st.commit()


func _cardume(k: String, i: int) -> void:
	var d: Array = PEIXES[k]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _peixe(d[0], d[1], d[2])
	mm.instance_count = d[7]
	for q in int(d[7]):
		mm.set_instance_transform(q, Transform3D.IDENTITY)
		# mais denso no meio
		var v := Vector3(rng.randfn(0.0, 0.42), rng.randfn(0.0, 0.42), rng.randf_range(-1.0, 1.0)).clamp(Vector3.ONE * -1.2, Vector3.ONE * 1.2)
		mm.set_instance_custom_data(q, Color(v.x, v.y, v.z, rng.randf()))
	mm.custom_aabb = AABB(Vector3(-900, -40, -900), Vector3(1800, 60, 1800))
	var mt := _mat("peixe")
	for q: Array in [["comp", d[0]], ["desenho", d[3]], ["cor_a", d[4]], ["cor_b", d[5]], ["cor_c", d[6]], ["tamanho", d[8]], ["veloc", d[9]], ["sentido", 1.0 if i % 2 == 0 else -1.0]]:
		mt.set_shader_parameter(q[0], Vector3(q[1].r, q[1].g, q[1].b) if q[1] is Color else q[1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var c := {"k": k, "mat": mt, "no": mi, "raio": 7.0 + 3.0 * i, "i": i}
	_cardumes.append(c)
	_muda_cardume(c, mar.z_pico - 6.0, float(mar.lado) * 6.0, i)


## Cardume longe demais do mergulhador recomeça mais perto dele, fora da vista.
func _muda_cardume(c: Dictionary, z: float, x: float, i: int) -> void:
	var a := TAU * i / 4.0 + rng.randf_range(-0.5, 0.5)
	var r := 6.0 + 5.0 * i
	var melhor := Vector3(x, -999.0, z)
	for tenta in 14:
		var p := Vector3(x + cos(a) * r, 0, z + sin(a) * r - tenta * 2.0)
		# a roda inteira precisa caber na água
		var ch := -99.0
		for g in 6:
			ch = maxf(ch, mar.chao(p.x + cos(g * 1.05) * float(c["raio"]), p.z + sin(g * 1.05) * float(c["raio"])))
		if ch < -2.0:
			melhor = Vector3(p.x, maxf(lerpf(ch, 0.0, 0.42), ch + 1.0), p.z)
			break
	c["centro"] = melhor
	(c["mat"] as ShaderMaterial).set_shader_parameter("centro", melhor)
	(c["mat"] as ShaderMaterial).set_shader_parameter("raio", c["raio"])
	(c["no"] as Node3D).visible = melhor.y > -100.0


# ------------------------------------------------------------------ tartaruga e raia

static func _folha(st: SurfaceTool, n0: int, f: Callable, E: int, C: int, cor: Color) -> int:
	for i in E + 1:
		for k in C + 1:
			var q: Array = f.call(float(i) / E, float(k) / C)      # ponto, bate, atraso
			st.set_color(cor); st.set_uv(Vector2(float(k) / C, float(i) / E)); st.set_uv2(Vector2(q[1], q[2]))
			st.set_smooth_group(0)
			st.add_vertex(q[0])
	for i in E:
		for k in C:
			var a := n0 + i * (C + 1) + k
			for z: int in [a, a + 1, a + C + 1, a + 1, a + C + 2, a + C + 1]:
				st.add_index(z)
	return n0 + (E + 1) * (C + 1)


static func _tartaruga() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	# casco em gota, com quina; ventre claro
	for baixo in 2:
		n = _folha(st, n, func(u: float, v: float) -> Array:
			var a := TAU * v
			var r := sin(u * PI * 0.5)
			var z := cos(a) * r
			var larg := 0.40 * (1.0 - 0.16 * z)
			var alto := (0.21 if baixo == 0 else -0.09) * sqrt(maxf(1.0 - r * r, 0.0))
			return [Vector3(sin(a) * r * larg, alto, z * 0.52), 0.0, 0.0], 9, 26, Color(0.30, 0.22, 0.10, 1.0) if baixo == 0 else Color(0.62, 0.56, 0.38, 0.0))
	var pele := Color(0.20, 0.23, 0.15, 0.0)
	# cabeça e pescoço
	n = _folha(st, n, func(u: float, v: float) -> Array:
		var a := TAU * v
		var r := (0.075 if u < 0.35 else 0.095 * sqrt(maxf(1.0 - pow((u - 0.62) / 0.40, 2.0), 0.0)))
		return [Vector3(sin(a) * r * 0.92, 0.035 + cos(a) * r * 0.95, 0.44 + u * 0.33), 0.0, 0.0], 9, 14, pele)
	# nadadeiras da frente (remam) e de trás (leme)
	for lado: float in [1.0, -1.0]:
		n = _folha(st, n, func(u: float, v: float) -> Array:
			var c := 0.115 * (1.0 - pow(u, 2.4) * 0.80) * (0.75 + 0.6 * u * (1.0 - u) * 1.6)
			var x := 0.27 + 0.62 * u
			var z := 0.33 - 0.44 * pow(u, 1.5) + (0.5 - v) * 2.0 * c
			var g := 0.020 * (1.0 - u) * sin(PI * v)
			return [Vector3(lado * x, 0.01 + g - 0.05 * u, z), u * u * 1.0, 0.5 * u + 0.5 * v], 10, 6, pele)
		n = _folha(st, n, func(u: float, v: float) -> Array:
			var c := 0.075 * (0.8 + 0.5 * sin(PI * u))
			return [Vector3(lado * (0.20 + 0.20 * u), -0.01, -0.40 - 0.18 * u + (0.5 - v) * 2.0 * c), u * 0.25, 1.4], 5, 4, pele)
	st.generate_normals()
	return st.commit()


static func _raia(env: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for baixo in 2:
		n = _folha(st, n, func(u: float, v: float) -> Array:
			var x := u * 2.0 - 1.0
			var b := absf(x)
			var ataque := 0.30 - 0.36 * pow(b, 1.35) + 0.05 * exp(-b * b * 60.0)
			var fuga := -0.24 + 0.20 * sin(PI * minf(b * 1.05, 1.0)) - 0.03 * b
			ataque = maxf(ataque, fuga + 0.004)
			var g := 0.075 * exp(-b * b * 9.0) + 0.012 * (1.0 - b)
			g *= pow(sin(PI * clampf(v * 0.94 + 0.03, 0.0, 1.0)), 0.6)
			return [Vector3(x * 0.5, (g if baixo == 0 else -g * 0.55), lerpf(ataque, fuga, v)) * env, pow(b, 1.7), b * 1.5], 28, 9, Color(0.055, 0.075, 0.095, 1.0) if baixo == 0 else Color(0.78, 0.79, 0.77, 0.0))
	# rabo de chicote
	n = _folha(st, n, func(u: float, v: float) -> Array:
		var a := TAU * v
		var r := 0.012 * (1.0 - u * 0.85)
		return [Vector3(sin(a) * r, 0.01 + cos(a) * r, -0.20 - 0.72 * u) * env, 0.0, 0.0], 10, 6, Color(0.05, 0.06, 0.07, 0.0))
	st.generate_normals()
	return st.commit()


func _bicho(k: String) -> void:
	var mi := MeshInstance3D.new()
	var mt := _mat("bicho")
	if k == "tartaruga":
		mi.mesh = _tartaruga()
		mt.set_shader_parameter("tipo", 0)
		mt.set_shader_parameter("amp", 0.30)
	else:
		var env := 3.8 if k == "manta" else 1.7
		mi.mesh = _raia(env)
		mt.set_shader_parameter("tipo", 1)
		mt.set_shader_parameter("amp", env * 0.17)
	mi.material_override = mt
	mi.custom_aabb = AABB(Vector3(-3, -2, -4), Vector3(6, 4, 8))
	add_child(mi)
	var b := {"k": k, "no": mi, "mat": mt, "rumo": Vector3(1, 0, 0), "vel": 0.65 if k == "tartaruga" else 1.1, "fase": 0.0, "vira": 0.0, "t": 0.0, "alt": 1.2}
	mi.global_position = Vector3(float(mar.lado) * (12.0 + 5.0 * _bichos.size()), 0, mar.z_pico - 12.0 - 6.0 * _bichos.size())
	mi.global_position.y = lerpf(mar.chao(mi.global_position.x, mi.global_position.z), 0.0, 0.4)
	_bichos.append(b)


func _nada(b: Dictionary, d: float) -> void:
	var no: Node3D = b["no"]
	var p := no.global_position
	var ru: Vector3 = b["rumo"]
	b["t"] -= d
	if b["t"] <= 0.0:
		b["t"] = rng.randf_range(3.0, 8.0)
		b["vira"] = rng.randf_range(-0.35, 0.35)
		b["alt"] = rng.randf_range(0.7, 2.6)
	var vira: float = b["vira"]
	# fica na área do pico e longe do raso
	var casa := Vector3(s.pos.x, 0, minf(s.pos.z, mar.z_pico + 4.0)) - p
	casa.y = 0.0
	var longe := casa.length()
	if longe > 22.0 or mar.chao(p.x + ru.x * 5.0, p.z + ru.z * 5.0) > -2.0:
		var alvo := casa.normalized() if longe > 22.0 else Vector3(0.2, 0, -1).normalized()
		vira = clampf(ru.signed_angle_to(alvo, Vector3.UP), -0.7, 0.7)
	if longe > 70.0:
		no.global_position = Vector3(s.pos.x + rng.randf_range(-20, 20), p.y, minf(s.pos.z, mar.z_pico) - 22.0)
		return
	# mergulhador em cima: ela se afasta sem pressa
	var fuga := p - s.pos
	var medo := smoothstep(3.0, 1.2, fuga.length()) if s.estado == Surfista.MERGULHO else 0.0
	ru = ru.rotated(Vector3.UP, vira * d)
	if medo > 0.0:
		var ff := Vector3(fuga.x, 0, fuga.z)
		if ff.length() > 0.05:
			ru = (ru + ff.normalized() * medo * d * 2.0).normalized()
	b["rumo"] = ru
	var v: float = float(b["vel"]) * (1.0 + 1.6 * medo)
	var ch := mar.chao(p.x, p.z)
	var y := clampf(ch + float(b["alt"]), ch + 0.45, -0.7)
	var vy := clampf((y - p.y) * 0.4, -0.35, 0.35)
	p += (ru * v + Vector3(0, vy, 0)) * d
	no.global_position = p
	var f := (ru * v + Vector3(0, vy, 0)).normalized()
	b["rol"] = lerpf(float(b.get("rol", 0.0)), vira * 0.9, 1.0 - exp(-d * 1.5))
	no.global_basis = Basis.looking_at(-f, Vector3.UP) * Basis(Vector3.BACK, -float(b["rol"]))
	b["fase"] += d * (2.0 + 2.2 * medo) * (1.0 if b["k"] == "tartaruga" else 0.95)
	(b["mat"] as ShaderMaterial).set_shader_parameter("fase", b["fase"])


# ------------------------------------------------------------------ conchas

static var _malha_concha: ArrayMesh = null

static func _vieira() -> ArrayMesh:
	if _malha_concha != null:
		return _malha_concha
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lado: float in [1.0, -1.0]:
		_folha(st, 0 if lado > 0.0 else 9 * 45, func(u: float, v: float) -> Array:
			var a := (v - 0.5) * PI * 0.98
			var gomo := 0.5 + 0.5 * cos(a * 22.0)
			var r := u * (0.105 + 0.006 * gomo) * (1.0 - 0.10 * absf(v - 0.5) * 2.0)
			var bojo := sin(PI * minf(u * 0.86 + 0.06, 1.0)) * cos(a * 0.9)
			return [Vector3(sin(a) * r, lado * (0.034 * bojo + 0.0055 * gomo * u * bojo) + 0.05, cos(a) * r - 0.04), 0.0, 0.0], 8, 44, Color.WHITE)
	st.generate_normals()
	_malha_concha = st.commit()
	return _malha_concha


func _concha(i: int) -> void:
	var p := _lugar(1.8, 9.0, 34.0 + 6.0 * i)
	if i < 2:                     # as duas primeiras ficam onde ele espera a onda
		var x := float(mar.lado) * (4.0 + 5.0 * i)
		var z := mar.z_pico - 9.0 - 6.0 * i
		p = Vector3(x, mar.chao(x, z), z)
	var mi := MeshInstance3D.new()
	mi.mesh = _vieira()
	var m := StandardMaterial3D.new()
	m.albedo_color = [Color(0.93, 0.56, 0.40), Color(0.95, 0.82, 0.62), Color(0.78, 0.50, 0.72)][i % 3]
	m.roughness = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = m.albedo_color
	mi.material_override = m
	mi.position = p
	mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0.35)
	mi.scale = Vector3.ONE * 1.7
	add_child(mi)
	conchas.append({"no": mi, "pos": p, "mat": m})


func pegar() -> void:
	if _alvo_concha.is_empty():
		return
	(_alvo_concha["no"] as Node3D).queue_free()
	conchas.erase(_alvo_concha)
	_alvo_concha = {}
	perto = ""
	Perfil.d["conchas"] = int(Perfil.d.get("conchas", 0)) + 1
	var v := 80
	Perfil.ganhar(v)
	achou.emit("Concha" if not conchas.is_empty() else "Última concha deste pico", v)


# ------------------------------------------------------------------ passo

func passo(d: float, olho: Vector3) -> void:
	var na_agua := s.estado in [Surfista.MERGULHO, Surfista.NADANDO, Surfista.FURANDO, Surfista.CAINDO] or olho.y < 0.3
	_t = mar.t
	perto = ""
	# sombra de coral só custa quando dá para ver: com a câmera debaixo d'água
	if (olho.y < 0.0) != _fundo:
		_fundo = olho.y < 0.0
		for mi in _sombras:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _fundo else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _mats:
		m.set_shader_parameter("t", _t)
		m.set_shader_parameter("sol_dir", mundo.dir_sol)
	for c in _cardumes:
		(c["mat"] as ShaderMaterial).set_shader_parameter("susto", s.pos if s.estado == Surfista.MERGULHO else Vector3(0, -999, 0))
	for b in _bichos:
		_nada(b, d)
	if not na_agua:
		return
	_tica -= d
	if _tica <= 0.0:
		_tica = 0.25
		_ver(olho)
	if s.estado != Surfista.MERGULHO:
		return
	var md := 2.3
	_alvo_concha = {}
	for c: Dictionary in conchas:
		var q: float = (c["pos"] as Vector3).distance_to(s.pos)
		(c["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.10 + 0.35 * (0.5 + 0.5 * sin(_t * 3.0)) * smoothstep(14.0, 5.0, q)
		if q < md:
			md = q
			_alvo_concha = c
			perto = "Pegar a concha"


## O que passou perto entra no caderno; cardume que ficou para trás volta a aparecer na frente.
func _ver(olho: Vector3) -> void:
	for c in _cardumes:
		var ce: Vector3 = c["centro"]
		var h := Vector2(ce.x - s.pos.x, ce.z - s.pos.z).length()
		if h > 60.0:
			_muda_cardume(c, minf(s.pos.z, mar.z_pico + 6.0), s.pos.x, int(c["i"]))
		elif s.estado == Surfista.MERGULHO and _t_perto_do_anel(c) < 5.5:
			_anota(c["k"])
	if s.estado == Surfista.MERGULHO:
		for b in _bichos:
			if (b["no"] as Node3D).global_position.distance_to(s.pos) < 6.5:
				_anota(b["k"])


## Distância do mergulhador ao miolo do cardume, que corre a roda (mesma conta do shader).
func _t_perto_do_anel(c: Dictionary) -> float:
	var d: Array = PEIXES[c["k"]]
	var r: float = c["raio"]
	var a := (1.0 if int(c["i"]) % 2 == 0 else -1.0) * float(d[9]) * _t / r
	return ((c["centro"] as Vector3) + Vector3(cos(a) * r, 0, sin(a) * r)).distance_to(s.pos)


func _anota(k: String) -> void:
	var cad: Dictionary = Perfil.d["caderno"]
	if cad.has(k):
		return
	cad[k] = str(mundo.pico.get("id", ""))
	Perfil.ganhar(int(ESPECIES[k][1]))
	achou.emit("%s no caderno do mar" % ESPECIES[k][0], int(ESPECIES[k][1]))
