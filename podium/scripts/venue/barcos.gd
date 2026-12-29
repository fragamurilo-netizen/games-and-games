class_name Barcos
extends RefCounted
## Barcos de competição modelados por perfis: skiff de remo, caiaque de velocidade e caiaque de slalom, com cabine aberta, ferragens,
## remos e a identificação do país no casco. Em todos eles a proa é +Z, a quilha fica em y = 0 e a linha d'água perto de 0,09 m.

## Perfis de popa (u = 0) a proa (u = 1): b meia-boca na borda, k altura da quilha, s altura da borda, c abaulado do convés.
## v = [expoente lateral, expoente vertical] da seção: 1 é elipse, acima fecha em V, abaixo fica chato.
## cab = [centro z, meio comprimento, meia largura, quadratura] da cabine; aba = altura da borda da cabine.
const TIPOS := {
	"skiff": {"L": 8.2, "agua": 0.08, "v": [1.0, 1.0], "crista": 2.0, "cab": [-0.24, 0.84, 0.118, 4.0], "aba": 0.045,
		"b": [[0.0, 0.007], [0.06, 0.034], [0.2, 0.090], [0.35, 0.131], [0.5, 0.144], [0.65, 0.131], [0.8, 0.090], [0.93, 0.038], [1.0, 0.006]],
		"k": [[0.0, 0.125], [0.03, 0.060], [0.12, 0.014], [0.3, 0.0], [0.7, 0.0], [0.86, 0.012], [0.965, 0.058], [1.0, 0.150]],
		"s": [[0.0, 0.175], [0.2, 0.182], [0.4, 0.200], [0.6, 0.205], [0.8, 0.198], [1.0, 0.200]],
		"c": [[0.0, 0.006], [0.15, 0.040], [0.33, 0.066], [0.5, 0.050], [0.62, 0.070], [0.85, 0.045], [1.0, 0.006]]},
	"k1": {"L": 5.2, "agua": 0.09, "v": [1.22, 0.92], "crista": 1.25, "cab": [0.16, 0.47, 0.172, 2.6], "aba": 0.022,
		"b": [[0.0, 0.010], [0.08, 0.052], [0.25, 0.138], [0.42, 0.204], [0.5, 0.212], [0.6, 0.196], [0.75, 0.128], [0.9, 0.050], [1.0, 0.007]],
		"k": [[0.0, 0.085], [0.05, 0.028], [0.18, 0.0], [0.8, 0.0], [0.94, 0.016], [0.985, 0.060], [1.0, 0.130]],
		"s": [[0.0, 0.165], [0.2, 0.182], [0.4, 0.222], [0.55, 0.246], [0.75, 0.262], [1.0, 0.288]],
		"c": [[0.0, 0.010], [0.25, 0.034], [0.4, 0.040], [0.58, 0.078], [0.72, 0.066], [0.9, 0.030], [1.0, 0.006]]},
	"slalom": {"L": 3.5, "agua": 0.09, "v": [0.50, 1.10], "crista": 1.7, "cab": [0.10, 0.41, 0.212, 2.3], "aba": 0.024,
		"b": [[0.0, 0.022], [0.1, 0.112], [0.25, 0.222], [0.45, 0.298], [0.56, 0.300], [0.75, 0.212], [0.9, 0.105], [1.0, 0.022]],
		"k": [[0.0, 0.150], [0.12, 0.062], [0.3, 0.004], [0.7, 0.004], [0.86, 0.060], [1.0, 0.190]],
		"s": [[0.0, 0.168], [0.2, 0.152], [0.45, 0.200], [0.6, 0.205], [0.8, 0.165], [1.0, 0.206]],
		"c": [[0.0, 0.008], [0.2, 0.024], [0.38, 0.060], [0.5, 0.095], [0.64, 0.135], [0.8, 0.062], [1.0, 0.008]]},
	# monotipo de um tripulante: popa cortada, fundo quase chato, cabine autoesgotante
	"dinghy": {"L": 4.2, "agua": 0.16, "v": [0.55, 1.15], "crista": 2.2, "cab": [-0.62, 0.95, 0.345, 6.0], "aba": 0.016, "piso": 0.150, "modo": 1, "popa": true,
		"b": [[0.0, 0.520], [0.15, 0.620], [0.35, 0.698], [0.5, 0.708], [0.7, 0.605], [0.85, 0.392], [0.95, 0.178], [1.0, 0.016]],
		"k": [[0.0, 0.085], [0.2, 0.020], [0.4, 0.0], [0.7, 0.020], [0.85, 0.080], [0.95, 0.175], [1.0, 0.360]],
		"s": [[0.0, 0.352], [0.3, 0.366], [0.6, 0.382], [0.85, 0.410], [1.0, 0.436]],
		"c": [[0.0, 0.040], [0.5, 0.060], [0.8, 0.055], [1.0, 0.008]]},
	# skiff de dupla: casco estreito de fundo chato, convés aberto; as asas entram em props_agua.gd
	"skiff49": {"L": 4.9, "agua": 0.15, "v": [0.50, 1.15], "crista": 2.6, "cab": [0.0, 0.0, 0.0, 2.0], "aba": 0.0, "modo": 1, "popa": true,
		"b": [[0.0, 0.540], [0.2, 0.590], [0.45, 0.600], [0.65, 0.500], [0.82, 0.300], [0.94, 0.120], [1.0, 0.014]],
		"k": [[0.0, 0.060], [0.25, 0.010], [0.5, 0.0], [0.75, 0.020], [0.9, 0.080], [0.97, 0.170], [1.0, 0.330]],
		"s": [[0.0, 0.390], [0.4, 0.400], [0.7, 0.420], [1.0, 0.470]],
		"c": [[0.0, 0.012], [0.5, 0.020], [0.8, 0.035], [1.0, 0.006]]},
	# prancha com fólio: bico redondo e largo, popa cheia e cortada
	"prancha": {"L": 2.22, "agua": 0.07, "v": [0.34, 1.3], "crista": 3.0, "cab": [0.0, 0.0, 0.0, 2.0], "aba": 0.0, "modo": 2, "popa": true,
		"b": [[0.0, 0.390], [0.10, 0.455], [0.45, 0.475], [0.72, 0.455], [0.86, 0.375], [0.95, 0.235], [1.0, 0.030]],
		"k": [[0.0, 0.022], [0.3, 0.0], [0.7, 0.0], [0.86, 0.022], [0.95, 0.062], [1.0, 0.118]],
		"s": [[0.0, 0.118], [0.5, 0.150], [0.85, 0.156], [1.0, 0.160]],
		"c": [[0.0, 0.016], [0.5, 0.026], [0.85, 0.018], [1.0, 0.003]]},
	# casco em V do bote inflável de apoio
	"bote": {"L": 5.2, "agua": 0.20, "v": [0.85, 0.80], "crista": 2.0, "cab": [0.0, 0.0, 0.0, 2.0], "aba": 0.0, "modo": 3, "popa": true,
		"b": [[0.0, 0.780], [0.3, 0.800], [0.6, 0.780], [0.8, 0.600], [0.93, 0.300], [1.0, 0.030]],
		"k": [[0.0, 0.0], [0.5, 0.0], [0.75, 0.050], [0.9, 0.200], [1.0, 0.480]],
		"s": [[0.0, 0.400], [0.6, 0.420], [0.85, 0.500], [1.0, 0.560]],
		"c": [[0.0, 0.010], [0.8, 0.015], [1.0, 0.003]]},
	# lancha da comissão de regata
	"lancha": {"L": 11.0, "agua": 0.55, "v": [0.72, 0.85], "crista": 2.0, "cab": [0.0, 0.0, 0.0, 2.0], "aba": 0.0, "modo": 3, "popa": true,
		"b": [[0.0, 1.560], [0.3, 1.740], [0.55, 1.720], [0.75, 1.380], [0.9, 0.760], [1.0, 0.050]],
		"k": [[0.0, 0.060], [0.4, 0.0], [0.7, 0.060], [0.88, 0.350], [1.0, 1.250]],
		"s": [[0.0, 1.080], [0.4, 1.180], [0.75, 1.480], [1.0, 1.760]],
		"c": [[0.0, 0.030], [0.6, 0.070], [1.0, 0.010]]},
	# guarnições: duplo skiff, oito com timoneiro, K4 e canoa de um (scripts/sports/boat_crew.gd)
	"skiff2": {"L": 10.4, "agua": 0.09, "v": [1.0, 1.0], "crista": 2.0, "cab": [-0.27, 1.72, 0.130, 9.0], "aba": 0.045,
		"b": [[0.0, 0.007], [0.06, 0.040], [0.2, 0.110], [0.35, 0.160], [0.5, 0.176], [0.65, 0.160], [0.8, 0.110], [0.93, 0.046], [1.0, 0.006]],
		"k": [[0.0, 0.125], [0.03, 0.060], [0.12, 0.010], [0.3, -0.010], [0.7, -0.010], [0.86, 0.010], [0.965, 0.058], [1.0, 0.150]],
		"s": [[0.0, 0.175], [0.2, 0.185], [0.4, 0.200], [0.6, 0.205], [0.8, 0.198], [1.0, 0.200]],
		"c": [[0.0, 0.006], [0.15, 0.040], [0.33, 0.050], [0.5, 0.050], [0.62, 0.055], [0.85, 0.045], [1.0, 0.006]]},
	"oito": {"L": 17.9, "agua": 0.10, "v": [0.9, 1.0], "crista": 2.0, "cab": [-1.28, 5.95, 0.205, 16.0], "aba": 0.050,
		"b": [[0.0, 0.010], [0.06, 0.080], [0.15, 0.190], [0.3, 0.262], [0.5, 0.282], [0.7, 0.250], [0.85, 0.155], [0.95, 0.055], [1.0, 0.008]],
		"k": [[0.0, 0.140], [0.02, 0.060], [0.08, 0.000], [0.2, -0.060], [0.75, -0.060], [0.9, 0.000], [0.975, 0.058], [1.0, 0.160]],
		"s": [[0.0, 0.200], [0.2, 0.215], [0.5, 0.225], [0.8, 0.215], [1.0, 0.220]],
		"c": [[0.0, 0.006], [0.12, 0.045], [0.3, 0.050], [0.7, 0.050], [0.88, 0.045], [1.0, 0.006]]},
	"k4": {"L": 11.0, "agua": 0.10, "v": [1.15, 0.92], "crista": 1.4, "cab": [0.10, 2.10, 0.168, 12.0], "aba": 0.020,
		"b": [[0.0, 0.010], [0.08, 0.070], [0.2, 0.150], [0.35, 0.205], [0.5, 0.212], [0.65, 0.200], [0.8, 0.130], [0.92, 0.050], [1.0, 0.007]],
		"k": [[0.0, 0.085], [0.04, 0.020], [0.15, -0.015], [0.8, -0.015], [0.94, 0.010], [0.985, 0.060], [1.0, 0.130]],
		"s": [[0.0, 0.170], [0.2, 0.190], [0.4, 0.222], [0.6, 0.232], [0.8, 0.250], [1.0, 0.288]],
		"c": [[0.0, 0.010], [0.25, 0.034], [0.4, 0.036], [0.6, 0.040], [0.75, 0.055], [0.9, 0.030], [1.0, 0.006]]},
	"c1": {"L": 5.2, "agua": 0.09, "v": [1.05, 0.95], "crista": 1.6, "cab": [0.05, 1.18, 0.150, 5.0], "aba": 0.018,
		"b": [[0.0, 0.010], [0.08, 0.050], [0.25, 0.130], [0.42, 0.176], [0.55, 0.180], [0.7, 0.150], [0.85, 0.078], [0.95, 0.026], [1.0, 0.007]],
		"k": [[0.0, 0.110], [0.05, 0.028], [0.18, 0.0], [0.8, 0.0], [0.94, 0.016], [0.985, 0.070], [1.0, 0.170]],
		"s": [[0.0, 0.215], [0.2, 0.205], [0.5, 0.205], [0.8, 0.240], [1.0, 0.300]],
		"c": [[0.0, 0.010], [0.25, 0.030], [0.5, 0.020], [0.75, 0.050], [0.9, 0.030], [1.0, 0.006]]},
}
const LADOS := [1.0, -1.0]
static var _malhas := {}
static var _mats := {}


## Curva suave pelos pontos [u, valor] (Hermite com a inclinação média dos vizinhos).
static func perfil(p: Array, u: float) -> float:
	var n := p.size()
	var i := 0
	while i < n - 2 and u > float(p[i + 1][0]):
		i += 1
	var a: Array = p[i]
	var b: Array = p[i + 1]
	var h := float(b[0]) - float(a[0])
	var inc := (float(b[1]) - float(a[1])) / h
	var m0 := inc if i == 0 else 0.5 * (inc + (float(a[1]) - float(p[i - 1][1])) / (float(a[0]) - float(p[i - 1][0])))
	var m1 := inc if i == n - 2 else 0.5 * (inc + (float(p[i + 2][1]) - float(b[1])) / (float(p[i + 2][0]) - float(b[0])))
	var t := clampf((u - float(a[0])) / h, 0.0, 1.0)
	var t2 := t * t
	var t3 := t2 * t
	return (2 * t3 - 3 * t2 + 1) * float(a[1]) + (t3 - 2 * t2 + t) * h * m0 + (3 * t2 - 2 * t3) * float(b[1]) + (t3 - t2) * h * m1


## Meia largura da cabine em z (0 fora dela).
static func _boca(d: Dictionary, z: float) -> float:
	var c: Array = d["cab"]
	if float(c[1]) <= 0.0:
		return 0.0
	var q := absf(z - float(c[0])) / float(c[1])
	return 0.0 if q >= 1.0 else float(c[2]) * pow(1.0 - pow(q, float(c[3])), 1.0 / float(c[3]))


## Ponto do casco (v de 0 na quilha a 1 na borda) ou do convés (v de 1 na borda a 2 no eixo ou na cabine), do lado sg.
static func ponto(tipo: String, z: float, v: float, sg := 1.0) -> Vector3:
	var d: Dictionary = TIPOS[tipo]
	var u := clampf(z / float(d["L"]) + 0.5, 0.0, 1.0)
	var b := maxf(0.002, perfil(d["b"], u))
	var s := perfil(d["s"], u)
	if v <= 1.0:
		var k := minf(perfil(d["k"], u), s - 0.004)
		var t := (1.0 - v) * PI * 0.5
		return Vector3(sg * b * pow(maxf(0.0, cos(t)), float(d["v"][0])), s - (s - k) * pow(sin(t), float(d["v"][1])), z)
	var x := lerpf(b, minf(_boca(d, z), b * 0.94), v - 1.0)
	var cr := float(d["crista"])
	return Vector3(sg * x, s + perfil(d["c"], u) * (1.0 - pow(x / b, cr)), z)


## Meia largura do casco na altura y.
static func _largura(tipo: String, z: float, y: float) -> float:
	var d: Dictionary = TIPOS[tipo]
	var u := clampf(z / float(d["L"]) + 0.5, 0.0, 1.0)
	var s := perfil(d["s"], u)
	var k := minf(perfil(d["k"], u), s - 0.004)
	if y >= s:
		return 9.0
	var t := asin(pow(clampf((s - y) / (s - k), 0.0, 1.0), 1.0 / float(d["v"][1])))
	return perfil(d["b"], u) * pow(maxf(0.0, cos(t)), float(d["v"][0]))


static func _grade(st: SurfaceTool, g: Array, uv: Array, vira: bool) -> void:
	var n := g.size()
	var m := (g[0] as PackedVector3Array).size()
	var nor: Array = []
	for i in n:
		var l := PackedVector3Array()
		for j in m:
			var a: Vector3 = g[mini(i + 1, n - 1)][j] - g[maxi(i - 1, 0)][j]
			var b: Vector3 = g[i][mini(j + 1, m - 1)] - g[i][maxi(j - 1, 0)]
			var c := a.cross(b)
			l.append((-c if vira else c).normalized() if c.length_squared() > 1e-14 else Vector3.UP)
		nor.append(l)
	for i in n - 1:
		for j in m - 1:
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for t: int in ([0, 2, 1, 0, 3, 2] if not vira else [0, 1, 2, 0, 2, 3]):
				var e: Array = q[t]
				st.set_normal(nor[e[0]][e[1]])
				st.set_uv(uv[e[0]][e[1]])
				st.add_vertex(g[e[0]][e[1]])


## Casco, convés com a cabine aberta e o forro escuro por dentro.
static func casco(tipo: String) -> ArrayMesh:
	if _malhas.has(tipo):
		return _malhas[tipo]
	var d: Dictionary = TIPOS[tipo]
	var L: float = d["L"]
	var c: Array = d["cab"]
	var zs: Array[float] = []
	for i in 73:
		# mais estações nas pontas, onde a curva fecha
		var q := i / 72.0
		zs.append((lerpf(q, 0.5 - 0.5 * cos(q * PI), 0.55) - 0.5) * L)
	var tem_cab := float(c[2]) > 0.0
	if tem_cab:
		for i in 25:
			zs.append(float(c[0]) + float(c[1]) * cos(PI * i / 24.0) * 0.9999)
	zs.sort()
	var lim: Array[float] = []
	for z in zs:
		if lim.is_empty() or z - lim[-1] > 0.006:
			lim.append(z)
	lim[-1] = L * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sg: float in LADOS:
		for parte: Array in [[0.0, 1.0, 14], [1.0, 2.0, 7]]:
			var g: Array = []
			var uv: Array = []
			for z in lim:
				var l := PackedVector3Array()
				var lu := PackedVector2Array()
				for j in int(parte[2]) + 1:
					var v := lerpf(float(parte[0]), float(parte[1]), j / float(parte[2]))
					l.append(ponto(tipo, z, v, sg))
					lu.append(Vector2(z, v))
				g.append(l)
				uv.append(lu)
			_grade(st, g, uv, sg > 0.0)
		if d.get("popa", false):
			# espelho de popa: fecha o corte de trás, do convés à quilha
			var z := -L * 0.5
			var g: Array = []
			var uv: Array = []
			for i in 17:
				var p := ponto(tipo, z, 2.0 - i / 8.0, sg)
				g.append(PackedVector3Array([p, Vector3(0, p.y, z)]))
				uv.append(PackedVector2Array([Vector2(z, 0.98), Vector2(z, 0.98)]))
			_grade(st, g, uv, sg < 0.0)
	var m := st.commit()
	if not tem_cab:
		_malhas[tipo] = m
		return m
	# forro da cabine: desce da borda até perto do fundo
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sg: float in LADOS:
		var g: Array = []
		var uv: Array = []
		for i in 25:
			var z := float(c[0]) + float(c[1]) * cos(PI * i / 24.0) * 0.999
			var topo := ponto(tipo, z, 2.0, sg)
			var l := PackedVector3Array()
			var lu := PackedVector2Array()
			for j in 6:
				var t := j / 5.0
				var y := lerpf(topo.y, float(d.get("piso", 0.022)), minf(1.0, t * 1.7))
				var x := absf(topo.x) * (1.0 - t * t * t)
				l.append(Vector3(sg * minf(x, maxf(0.0, _largura(tipo, z, y) - 0.010)), y, z))
				lu.append(Vector2(z, t))
			g.append(l)
			uv.append(lu)
		_grade(st, g, uv, sg > 0.0)
	st.commit(m)
	_malhas[tipo] = m
	return m


static func pinta(tipo: String, c1: Color, c2: Color) -> ShaderMaterial:
	var ch := "%s%s%s" % [tipo, c1.to_html(), c2.to_html()]
	if _mats.has(ch):
		return _mats[ch]
	var d: Dictionary = TIPOS[tipo]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/barco.gdshader")
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("meio", float(d["L"]) * 0.5)
	m.set_shader_parameter("cabine", Vector2(float(d["cab"][0]) - float(d["cab"][1]), float(d["cab"][0]) + float(d["cab"][1])))
	m.set_shader_parameter("agua", float(d["agua"]))
	m.set_shader_parameter("modo", int(d.get("modo", 0)))
	_mats[ch] = m
	return m


## Só o casco pintado (barco no cavalete, na garagem ou no rack).
static func seco(tipo: String, c1: Color, c2: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = casco(tipo)
	var par := _cores(c1, c2)
	mi.set_surface_override_material(0, pinta(tipo, par[0], par[1]))
	if mi.mesh.get_surface_count() < 2:
		return mi
	var f := StandardMaterial3D.new()
	f.albedo_color = Color("#15171c") if not TIPOS[tipo].has("piso") else Color("#d9dde2")
	f.roughness = 0.8 if not TIPOS[tipo].has("piso") else 0.45
	f.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.set_surface_override_material(1, f)
	return mi


## A cor da frente não pode ser quase branca nem igual à outra: o barco some na água clara.
static func _cores(c1: Color, c2: Color) -> Array:
	var a := c1
	var b := c2
	if a.get_luminance() > 0.85:
		a = c2
		b = c1
	if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.35:
		b = Color("#f2f3f5") if a.get_luminance() < 0.6 else Color("#1b1f33")
	return [a, b]


## Borda da cabine: contorno fechado na altura do convés.
static func _contorno(tipo: String, sobe := 0.0, folga := 0.0) -> Array:
	var c: Array = TIPOS[tipo]["cab"]
	var pts: Array = []
	for k in 2:
		for i in 24:
			var t := PI * i / 24.0
			var z := float(c[0]) + (float(c[1]) * 0.999) * (cos(t) if k == 0 else -cos(t))
			var p := ponto(tipo, z, 2.0, 1.0 if k == 0 else -1.0)
			pts.append(p + Vector3(signf(p.x) * folga, sobe, 0))
	return pts


static func _aba(b: Build, tipo: String) -> void:
	var h: float = TIPOS[tipo]["aba"]
	var alto := _contorno(tipo, h, 0.006)
	b.color(Color("#1b1d23"), 0.35).mat("polido")
	# parede de laminado com espessura: um tubo por altura, encostados
	var voltas := maxi(1, int(h / 0.008))
	for i in voltas:
		b.tube(_contorno(tipo, h * i / float(voltas), 0.006 * i / float(voltas)), 0.0055, 6, true, -1.0)
	b.tube(alto, 0.0075, 7, true, -1.0)


## País no casco: sigla e bandeirinha dos dois lados, deitadas sobre a superfície. z = centro, v = altura no casco.
static func pais(n: Node3D, tipo: String, cod: String, z: float, v: float, alt: float, cor: Color) -> void:
	for sg: float in LADOS:
		for k in 2:
			# visto de fora a sigla vem antes da bandeira, dos dois lados
			var zz := z + (alt * 1.15 if k == 0 else -alt * 1.15) * sg
			var p := ponto(tipo, zz, v, sg)
			var ao := (ponto(tipo, zz + 0.05, v, sg) - ponto(tipo, zz - 0.05, v, sg)).normalized()
			var cima := (ponto(tipo, zz, minf(v + 0.08, 1.0 if v <= 1.0 else 2.0), sg) - ponto(tipo, zz, v - 0.08, sg)).normalized()
			var x := -ao * sg
			var nor := x.cross(cima).normalized()
			var base := Basis(x, nor.cross(x).normalized(), nor)
			if k == 0:
				var l := Stage.label(n, cod, Vector3.ZERO, alt * 1.25, cor)
				l.transform = Transform3D(base, p + nor * 0.006)
				l.double_sided = false
			elif ResourceLoader.exists("res://assets/flags/%s.svg" % cod):
				var q := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(alt * 1.35, alt * 0.9)
				q.mesh = qm
				var m := StandardMaterial3D.new()
				m.albedo_texture = Stage.flag_tex(cod)
				m.roughness = 0.3
				q.material_override = m
				q.transform = Transform3D(base, p + nor * 0.006)
				n.add_child(q)


## Placa com o número da raia, em pé no eixo do barco e legível dos dois lados.
static func numero(n: Node3D, p: Vector3, num: int, alt := 0.17) -> void:
	var b := Build.new()
	b.color(Color("#f6f7f9"), 0.45).mat("plastico")
	b.box(p + Vector3(0, alt * 0.5, 0), Vector3(0.005, alt, alt * 0.9))
	b.color(Color("#1b1d23"), 0.6).mat("borracha")
	b.box(p, Vector3(0.03, 0.014, alt * 0.5))
	n.add_child(b.node())
	for sg: float in LADOS:
		Stage.label(n, str(num), p + Vector3(sg * 0.0045, alt * 0.5, 0), alt * 0.95, Color("#12141b"), Vector3(0, 90.0 * sg, 0)).double_sided = false


## Caiaque de velocidade (K1) ou de slalom. O atleta senta em z = 0, virado para a proa.
static func caiaque(c1: Color, c2: Color, cod := "", slalom := false, raia := 0) -> Node3D:
	var tipo := "slalom" if slalom else "k1"
	var n := seco(tipo, c1, c2)
	var par := _cores(c1, c2)
	var b := Build.new()
	_aba(b, tipo)
	b.color(Color("#22252c"), 0.55).mat("plastico")
	if slalom:
		# alças de segurança nas pontas
		for s: float in LADOS:
			var z := s * 1.62
			var y := ponto(tipo, z, 2.0).y
			b.ring(Vector3(0, y + 0.018, z), 0.024, 0.005, Vector3.UP, 14, 6)
	else:
		# banco baixo e finca-pé, vistos pela cabine aberta; leme sob a popa
		b.rbox(Vector3(0, 0.055, -0.02), Vector3(0.29, 0.035, 0.26), 0.015)
		b.rbox(Vector3(0, 0.09, -0.13), Vector3(0.27, 0.07, 0.03), 0.012)
		b.color(par[1], 0.3).mat("polido")
		b.box(Vector3(0, -0.045, -2.1), Vector3(0.005, 0.10, 0.13))
		b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
		for z: float in [-0.52, 0.86]:
			b.bolt(ponto(tipo, z, 1.55, 1.0), Vector3(0.3, 1, 0).normalized(), 0.007)
			b.bolt(ponto(tipo, z, 1.55, -1.0), Vector3(-0.3, 1, 0).normalized(), 0.007)
	n.add_child(b.node())
	if slalom:
		n.add_child(_saia())
	if cod != "":
		var claro := (par[0] as Color).get_luminance() > 0.55
		pais(n, tipo, cod, 0.98 if not slalom else 0.88, 1.42 if not slalom else 1.45, 0.115 if not slalom else 0.12, Color("#14161d") if claro else Color.WHITE)
	if raia > 0:
		numero(n, Vector3(0, ponto(tipo, -0.95, 2.0).y, -0.95), raia)
	return n


## Saia de neoprene: fecha a cabine do slalom em volta da cintura.
static func _saia() -> MeshInstance3D:
	var alto := _contorno("slalom", 0.030, 0.012)
	var n := alto.size()
	var g: Array = []
	var uv: Array = []
	for i in n + 1:
		var p: Vector3 = alto[i % n]
		var ang := atan2(p.x, p.z - 0.0)
		var cintura := Vector3(sin(ang) * 0.172, 0.40, -0.01 + cos(ang) * 0.140)
		var l := PackedVector3Array()
		var lu := PackedVector2Array()
		for j in 12:
			var t := j / 11.0
			# pano esticado: sai quase plano da borda e sobe em curva até o tubo da cintura
			var h := smoothstep(0.0, 1.0, clampf((t - 0.45) / 0.55, 0.0, 1.0))
			var r := minf(1.0, t / 0.72)
			var q := p.lerp(Vector3(cintura.x, p.y + 0.035, cintura.z), r)
			q.y = lerpf(lerpf(p.y, p.y + 0.028, r), 0.40, h * h)
			l.append(q)
			lu.append(Vector2(i / float(n), t))
		g.append(l)
		uv.append(lu)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_grade(st, g, uv, false)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#17191f")
	m.roughness = 0.42
	m.rim_enabled = true
	m.rim = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi


## Skiff (1x). O remador senta de costas para a proa: pés em -Z. Devolve o barco com o filho "assento", que desliza no trilho.
static func skiff(c1: Color, c2: Color, cod := "", raia := 0) -> Node3D:
	var n := seco("skiff", c1, c2)
	var par := _cores(c1, c2)
	var b := Build.new()
	_aba(b, "skiff")
	# trilhos, travessas e finca-pé inclinado
	b.color(Color("#c4c9d3"), 0.3).mat("metal_escovado")
	for s: float in LADOS:
		b.beam(Vector3(0.095 * s, 0.150, -0.46), Vector3(0.095 * s, 0.158, 0.40), 0.022, 0.012)
	b.color(Color("#23262e"), 0.5).mat("plastico")
	for z: float in [-0.44, -0.03, 0.38]:
		b.box(Vector3(0, 0.140, z), Vector3(0.23, 0.014, 0.03))
	b.box(Vector3(0, 0.205, -0.735), Vector3(0.215, 0.27, 0.012), Basis(Vector3.RIGHT, -0.67))
	b.box(Vector3(0, 0.115, -0.655), Vector3(0.215, 0.05, 0.06), Basis(Vector3.RIGHT, -0.67))
	# quebra-mar em V no convés da proa
	b.color(par[1], 0.3).mat("polido")
	for s: float in LADOS:
		b.beam(Vector3(0.002 * s, 0.298, 0.88), Vector3(0.118 * s, 0.262, 0.66), 0.006, 0.062)
	# asa: braço único de carbono, de um pino ao outro por trás do remador
	var pino := Vector3(Moves.PINO.x, Moves.PINO.y, -Moves.PINO.z)
	b.color(Color("#1c1e25"), 0.3).mat("polido")
	var asa: Array = [Vector3(0.80, -0.045, 0.01) + Vector3(0, pino.y, pino.z), Vector3(0.70, 0.297, -0.20), Vector3(0.55, 0.300, 0.02), Vector3(0.38, 0.304, 0.21), Vector3(0.22, 0.310, 0.34), Vector3(0.10, 0.314, 0.395)]
	var volta: Array = []
	for p: Vector3 in asa:
		volta.push_front(Vector3(-p.x, p.y, p.z))
	b.tube(volta + [Vector3(0, 0.315, 0.405)] + (func() -> Array: var q := asa.duplicate(); q.reverse(); return q).call(), [0.013, 0.017, 0.021, 0.024, 0.025, 0.025, 0.025, 0.025, 0.025, 0.024, 0.021, 0.017, 0.013], 10)
	b.color(Color("#c4c9d3"), 0.3).mat("metal_escovado")
	b.box(Vector3(0, 0.290, 0.395), Vector3(0.26, 0.03, 0.035))
	for s: float in LADOS:
		var g := Vector3(pino.x * s, pino.y, pino.z)
		b.color(Color("#1c1e25"), 0.3).mat("polido")
		b.tube([g + Vector3(0, 0.062, 0), g + Vector3(-0.09 * s, 0.036, 0.10), Vector3(0.60 * s, 0.312, -0.045)], 0.007, 7)
		b.color(Color("#d3d7df"), 0.25).mat("cromado")
		b.cyl(g + Vector3(0, -0.07, 0), g + Vector3(0, 0.070, 0), 0.0075, 10)
		# forqueta: calço, abas e trava por cima do remo
		b.color(Color("#2a5fd0"), 0.5).mat("plastico")
		b.box(g + Vector3(0, -0.030, 0), Vector3(0.045, 0.012, 0.075))
		b.box(g + Vector3(0, 0, 0.036), Vector3(0.045, 0.068, 0.010))
		b.box(g + Vector3(0, 0, -0.036), Vector3(0.040, 0.068, 0.010))
		b.color(Color("#d3d7df"), 0.25).mat("metal_escovado")
		b.cyl(g + Vector3(0, 0.032, -0.041), g + Vector3(0, 0.032, 0.041), 0.004, 8)
	# bola de proa, obrigatória, e a quilha perto da popa
	b.color(Color("#f4f4f2"), 0.7).mat("borracha")
	b.ball(Vector3(0, 0.182, 4.105), 0.021, 14)
	b.color(par[1], 0.3).mat("polido")
	b.box(Vector3(0, -0.055, -1.75), Vector3(0.004, 0.12, 0.15))
	n.add_child(b.node())
	var a := Build.new()
	# banco de carbono com as duas conchas e as rodinhas
	a.color(Color("#1f2128"), 0.4).mat("polido")
	for s: float in LADOS:
		a.ball(Vector3(0.068 * s, 0.186, 0.0), 0.075, 16, Vector3(1.0, 0.16, 1.18))
	a.rbox(Vector3(0, 0.178, 0), Vector3(0.20, 0.014, 0.12), 0.006)
	a.color(Color("#e8eaee"), 0.5).mat("plastico")
	for s: float in LADOS:
		for z: float in [-0.07, 0.07]:
			a.cyl(Vector3(0.086 * s, 0.169, z), Vector3(0.104 * s, 0.169, z), 0.013, 12)
	var banco := a.node()
	banco.name = "assento"
	n.add_child(banco)
	if cod != "":
		var claro := (par[0] as Color).get_luminance() > 0.55
		pais(n, "skiff", cod, -1.75, 0.87, 0.072, Color("#14161d") if claro else Color.WHITE)
	if raia > 0:
		numero(n, Vector3(0, ponto("skiff", 3.55, 2.0).y, 3.55), raia, 0.15)
	return n


## Remo de skiff: pivô na origem, cabo para -X (dentro do barco), pá para +X. A concavidade da pá olha para a popa.
static func remo(c1: Color, c2: Color, lado := 1.0) -> Node3D:
	var par := _cores(c1, c2)
	var b := Build.new()
	# cano de carbono que afina até a pá, luva com o batente e punho de borracha
	b.color(Color("#1a1c22"), 0.28).mat("polido")
	b.tube([Vector3(-0.72, 0, 0), Vector3(-0.1, 0, 0), Vector3(0.7, 0, 0), Vector3(1.45, 0, 0), Vector3(1.62, 0.004, 0)], [0.0185, 0.0195, 0.0180, 0.0145, 0.0120], 12)
	b.color(Color("#2b2e37"), 0.6).mat("plastico")
	b.tube([Vector3(-0.17, 0, 0), Vector3(0.13, 0, 0)], 0.0225, 14)
	b.color(par[1], 0.45).mat("plastico")
	b.tube([Vector3(-0.045, 0, 0), Vector3(-0.026, 0, 0)], 0.044, 18)
	b.color(Color("#2f9e63"), 0.85).mat("borracha")
	b.tube([Vector3(-0.86, 0, 0), Vector3(-0.725, 0, 0)], 0.0180, 12)
	# pá de cutelo: borda de cima quase reta, barriga para baixo, ponta cortada, curva em colher
	var n := 14
	var up: Array = []
	var dn: Array = []
	for i in n + 1:
		var u := i / float(n)
		var x := 1.60 + 0.46 * u
		var hb := lerpf(0.012, 0.088, smoothstep(0.0, 0.42, u)) - 0.012 * smoothstep(0.86, 1.0, u)
		var lb := lerpf(0.012, 0.142, smoothstep(0.0, 0.50, u)) - 0.030 * smoothstep(0.82, 1.0, u)
		var cv := -lado * (0.050 * u * u)
		up.append(Vector3(x, hb, cv))
		dn.append(Vector3(x, -lb, cv))
	for i in n:
		var u0 := i / float(n)
		var u1 := (i + 1) / float(n)
		# pintura do país: campo, faixa e ponta
		var cor: Color = par[0] if u0 < 0.56 or u0 > 0.76 else par[1]
		b.color(cor, 0.3).mat("polido")
		var ant: Array = []
		for j in 7:
			var t := j / 6.0
			var pr := -lado * -0.014 * sin(PI * t)
			var a0 := (up[i] as Vector3).lerp(dn[i], t) + Vector3(0, 0, pr * smoothstep(0.0, 0.3, u0))
			var a1 := (up[i + 1] as Vector3).lerp(dn[i + 1], t) + Vector3(0, 0, pr * smoothstep(0.0, 0.3, u1))
			if j > 0:
				b.quad(ant[0], ant[1], a1, a0)
				b.quad(ant[0] + Vector3(0, 0, 0.004), a0 + Vector3(0, 0, 0.004), a1 + Vector3(0, 0, 0.004), ant[1] + Vector3(0, 0, 0.004))
			ant = [a0, a1]
	# nervura que segue do cano para dentro da pá
	b.color(Color("#1a1c22"), 0.3).mat("polido")
	b.tube([Vector3(1.58, 0.004, 0), Vector3(1.75, 0.0, -lado * 0.004), Vector3(1.93, -0.004, -lado * 0.024)], [0.0125, 0.0085, 0.003], 8)
	return b.node()
