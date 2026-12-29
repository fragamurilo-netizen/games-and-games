class_name Prancha3D
extends Node3D
## Prancha feita das medidas: contorno, rocker, espessura, borda, côncavo, quilhas, deck antiderrapante
## e arte. Origem no centro, no fundo; bico em +Z, deck em +Y.

const CAUDAS := ["squash", "round", "swallow", "pin", "square"]
var ficha := {}
var malha: MeshInstance3D
var mat: ShaderMaterial
var quilhas: MeshInstance3D


## Meia largura em u (0 rabeta .. 1 bico), em metros.
static func meia_largura(f: Dictionary, u: float) -> float:
	var w := float(f.get("largura", 0.475)) * 0.5
	var bico := float(f.get("bico", 0.62))            # largura a 30 cm do bico / largura máxima
	var rab := float(f.get("rabeta", 0.74))
	var meio := 0.52
	var cauda := str(f.get("cauda", "squash"))
	var r := 0.0
	if u > meio:
		var t := (u - meio) / (1.0 - meio)
		var ex := lerpf(1.75, 3.4, clampf((bico - 0.5) / 0.4, 0.0, 1.0))
		r = pow(maxf(1.0 - pow(t, ex), 0.0), lerpf(0.86, 0.5, clampf((bico - 0.55) / 0.4, 0.0, 1.0)))
	else:
		var t := (meio - u) / meio
		var fim := 0.0
		match cauda:
			"squash": fim = 0.52
			"square": fim = 0.60
			"swallow": fim = 0.56
			"round": fim = 0.0
			"pin": fim = 0.0
		var corpo := 1.0 - (1.0 - rab) * pow(t, 2.0) * 1.35
		r = corpo
		var ini := 0.90 if cauda in ["squash", "square", "swallow"] else 0.62
		if t > ini:
			var k := (t - ini) / (1.0 - ini)
			var base := 1.0 - (1.0 - rab) * pow(ini, 2.0) * 1.35
			if fim > 0.0:
				r = lerpf(corpo, base * fim / 0.6 * 0.72, pow(k, 2.4)) 
			else:
				r = corpo * sqrt(maxf(1.0 - pow(k, 2.0 if cauda == "round" else 1.45), 0.0))
	return w * r


static func rocker_em(f: Dictionary, u: float) -> float:
	var k := float(f.get("rocker", 0.5))
	var nb := lerpf(0.095, 0.150, k) * float(f.get("comprimento", 1.83)) / 1.83
	var nr := lerpf(0.045, 0.072, k) * float(f.get("comprimento", 1.83)) / 1.83
	return nb * pow(maxf((u - 0.45) / 0.55, 0.0), 2.6) + nr * pow(maxf((0.45 - u) / 0.45, 0.0), 2.2)


static func espessura_em(f: Dictionary, u: float) -> float:
	var e := float(f.get("espessura", 0.060))
	return e * (0.16 + 0.84 * pow(maxf(sin(PI * clampf(0.06 + u * 0.90, 0.0, 1.0)), 0.0), 0.62))


func montar(f: Dictionary) -> void:
	ficha = f
	for c in get_children():
		c.queue_free()
	var L := float(f.get("comprimento", 1.83))
	var swallow := str(f.get("cauda", "squash")) == "swallow"
	var NU := 64
	var NV := 28       # volta inteira na seção
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	for i in NU + 1:
		var u := 0.5 - 0.5 * cos(PI * float(i) / NU)
		var mw := maxf(meia_largura(f, u), 0.0008)
		var th := espessura_em(f, u)
		var ro := rocker_em(f, u)
		for k in NV + 1:
			var a := TAU * float(k) / NV
			# superelipse assimétrica: deck abaulado, borda 60/40, fundo com côncavo
			var cx := cos(a); var sy := sin(a)
			var x := signf(cx) * pow(absf(cx), 0.72)
			var y := 0.0
			if sy >= 0.0:
				y = lerpf(0.40, 1.0, pow(sy, 0.85))
			else:
				y = lerpf(0.40, 0.0, pow(-sy, 0.42)) 
				y += 0.07 * (1.0 - x * x) * smoothstep(0.1, 0.35, u) * smoothstep(0.95, 0.7, u)     # côncavo
			var z := (u - 0.5) * L
			if swallow and u < 0.09:
				z += 0.0
				z -= (0.09 - u) * L * 0.0
				z += (1.0 - absf(x)) * (0.09 - u) / 0.09 * 0.10
			v.append(Vector3(x * mw, ro + y * th, z))
			uv.append(Vector2(x * mw / 0.6 + 0.5, u))
			uv2.append(Vector2(1.0 if sy >= 0.0 else 0.0, y))
	for i in NU:
		for k in NV:
			var a := i * (NV + 1) + k
			idx.append_array([a, a + 1, a + NV + 1, a + 1, a + NV + 2, a + NV + 1])
	# tampas
	for lado in 2:
		var b := v.size()
		var lin := 0 if lado == 0 else NU
		var c := Vector3.ZERO
		for k in NV: c += v[lin * (NV + 1) + k]
		v.append(c / NV); uv.append(Vector2(0.5, float(lado))); uv2.append(Vector2(1, 0.5))
		for k in NV:
			var a := lin * (NV + 1) + k
			if lado == 0: idx.append_array([b, a + 1, a])
			else: idx.append_array([b, a, a + 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		st.set_uv(uv[i]); st.set_uv2(uv2[i]); st.set_smooth_group(0); st.add_vertex(v[i])
	for i in idx.size() / 3:
		st.add_index(idx[i * 3]); st.add_index(idx[i * 3 + 2]); st.add_index(idx[i * 3 + 1])
	st.generate_normals()
	st.generate_tangents()
	malha = MeshInstance3D.new()
	malha.mesh = st.commit()
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/prancha.gdshader")
	malha.material_override = mat
	malha.name = "malha"
	add_child(malha)
	pintar(f)
	_quilhas(L)


func pintar(f: Dictionary) -> void:
	var a: Dictionary = f.get("arte", {})
	mat.set_shader_parameter("cor1", Color.html(str(a.get("cor1", "#f4f1ea"))))
	mat.set_shader_parameter("cor2", Color.html(str(a.get("cor2", "#e2572b"))))
	mat.set_shader_parameter("cor3", Color.html(str(a.get("cor3", "#16324f"))))
	mat.set_shader_parameter("desenho", int(a.get("desenho", 1)))
	mat.set_shader_parameter("pad_cor", Color.html(str(a.get("pad", "#1b1b1d"))))
	mat.set_shader_parameter("pad_frente", bool(a.get("pad_frente", false)))
	mat.set_shader_parameter("comp", float(f.get("comprimento", 1.83)))
	mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
	mat.set_shader_parameter("numero", int(a.get("numero", 0)))


func molhar(m: float) -> void:
	if mat != null:
		mat.set_shader_parameter("molhada", m)


func _quilhas(L: float) -> void:
	var n := int(ficha.get("n_quilhas", 3))
	var tam := lerpf(0.095, 0.130, float(ficha.get("quilha", 0.5)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lista: Array = []
	var zt := -0.5 * L
	match n:
		1: lista = [[0.0, zt + 0.22, tam * 1.75, 0.0, 0.0]]
		2: lista = [[0.135, zt + 0.20, tam * 1.15, 4.0, 6.0], [-0.135, zt + 0.20, tam * 1.15, -4.0, -6.0]]
		4: lista = [[0.135, zt + 0.28, tam, 3.5, 6.0], [-0.135, zt + 0.28, tam, -3.5, -6.0], [0.095, zt + 0.14, tam * 0.85, 2.0, 4.0], [-0.095, zt + 0.14, tam * 0.85, -2.0, -4.0]]
		_: lista = [[0.125, zt + 0.28, tam, 3.5, 6.0], [-0.125, zt + 0.28, tam, -3.5, -6.0], [0.0, zt + 0.09, tam, 0.0, 0.0]]
	for q: Array in lista:
		var u := (float(q[1]) + 0.5 * L) / L
		var tr := Transform3D(Basis(Vector3.UP, deg_to_rad(-float(q[3]))) * Basis(Vector3.BACK, deg_to_rad(-float(q[4]))), Vector3(float(q[0]), rocker_em(ficha, u) + 0.004, float(q[1])))
		_aleta(st, tr, float(q[2]))
	st.generate_normals()
	quilhas = MeshInstance3D.new()
	quilhas.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(str((ficha.get("arte", {}) as Dictionary).get("quilha", "#20242a")))
	m.roughness = 0.28
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quilhas.material_override = m
	add_child(quilhas)


func _aleta(st: SurfaceTool, tr: Transform3D, h: float) -> void:
	# base, profundidade, varredura e perfil de folha
	var N := 10; var K := 8
	var base := h * 0.98
	var P: Array = []
	for i in N + 1:
		var t := float(i) / N
		var c := base * (1.0 - 0.72 * pow(t, 1.55)) * (1.0 if t < 0.96 else 0.55)
		var rec := h * 0.62 * pow(t, 1.45)
		var lin: Array = []
		for k in 2 * K:
			var x := 0.5 - 0.5 * cos(PI * float(k) / K)
			var esp := 0.0065 * (1.0 - 0.72 * t) * 4.0 * (0.30 * sqrt(x) - 0.126 * x - 0.35 * x * x + 0.28 * x * x * x - 0.10 * x * x * x * x)
			lin.append(tr * Vector3(esp * (1.0 if k < K else -1.0), -h * t, base * 0.5 - rec - x * c))
		P.append(lin)
	for i in N:
		for k in 2 * K:
			var k2 := (k + 1) % (2 * K)
			for q: Vector3 in [P[i][k], P[i][k2], P[i + 1][k], P[i][k2], P[i + 1][k2], P[i + 1][k]]:
				st.add_vertex(q)
