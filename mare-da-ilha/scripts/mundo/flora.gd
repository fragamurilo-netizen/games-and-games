class_name Flora
extends Node3D
## Coqueiros, árvores, arbustos e capim plantados na terra do pico. Malhas feitas aqui, em lotes por
## quadra para o motor descartar o que está fora da vista.

var rel: Relevo
var mar: Mar
var rng := RandomNumberGenerator.new()
static var _m := {}


static func _mat(tex: String, tinta: Vector3, vento: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/folha.gdshader")
	m.set_shader_parameter("tex", Texturas.de("res://assets/flora/%s.png" % tex))
	m.set_shader_parameter("tinta", tinta)
	m.set_shader_parameter("vento", vento)
	return m


static func _casca() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.albedo_texture = Texturas.de("res://assets/texturas/gravel_road_diff_1k.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.2, 0.5, 1.2)
	return m


static func _tubo(st: SurfaceTool, pts: Array, raios: Array, lados: int, cor: Color) -> void:
	for i in pts.size() - 1:
		for k in lados:
			var a0 := TAU * k / lados; var a1 := TAU * (k + 1) / lados
			var q := []
			for pr: Array in [[i, a0], [i + 1, a0], [i, a1], [i, a1], [i + 1, a0], [i + 1, a1]]:
				var n := Vector3(cos(pr[1]), 0, sin(pr[1]))
				st.set_color(cor * (0.85 + 0.15 * (pr[0] % 2)))
				st.set_normal(n)
				st.add_vertex((pts[pr[0]] as Vector3) + n * float(raios[pr[0]]))
			q.clear()


## Coqueiro: tronco curvo com anéis, coroa de palmas em arco (as velhas caem), cocos.
static func coqueiro(sem: int, alt: float, mf: Material, mc: Material, folhas := 19) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirc := r.randf() * TAU; var inc := r.randf_range(0.08, 0.32) * alt
	var pts := []; var rs := []
	for i in 13:
		var t := i / 12.0
		pts.append(Vector3(cos(dirc) * inc * t * t, alt * t - 0.4, sin(dirc) * inc * t * t))
		rs.append(lerpf(0.21, 0.115, pow(t, 0.6)) * (1.35 if i == 0 else 1.0))
	_tubo(st, pts, rs, 7, Color(0.62, 0.56, 0.48))
	var topo: Vector3 = pts[12]
	for i in 7:
		var a := r.randf() * TAU
		var c := topo + Vector3(cos(a) * 0.24, -0.22 - r.randf() * 0.2, sin(a) * 0.24)
		_tubo(st, [c + Vector3(0, -0.13, 0), c + Vector3(0, -0.06, 0), c + Vector3(0, 0.06, 0), c + Vector3(0, 0.13, 0)], [0.01, 0.11, 0.11, 0.01], 6, Color(0.45, 0.5, 0.2) if r.randf() < 0.5 else Color(0.5, 0.36, 0.2))
	var m := st.commit()
	m.surface_set_material(0, mc)
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in folhas:
		var a := TAU * i / folhas * 2.4 + r.randf_range(-0.2, 0.2)
		var velha := float(i) / folhas
		var ini := lerpf(1.25, -0.35, velha) + r.randf_range(-0.12, 0.12)
		var L := r.randf_range(3.6, 4.6)
		var p := topo + Vector3(0, 0.05, 0)
		var ang := ini
		var frente := Vector3(cos(a), 0, sin(a))
		var lado := Vector3(-sin(a), 0, cos(a))
		var seg := 8
		var ant := []
		for k in seg + 1:
			var t := float(k) / seg
			var dirv := frente * cos(ang) + Vector3.UP * sin(ang)
			var nor := (Vector3.UP * cos(ang) - frente * sin(ang))
			var larg := 0.62 * lerpf(0.7, 1.0, sin(PI * minf(t + 0.15, 1.0)))
			var cai := 0.30 + 0.35 * t
			var bord := [p - lado * larg - nor * larg * cai, p, p + lado * larg - nor * larg * cai]
			if k > 0:
				for q: Array in [[0, 1], [1, 2]]:
					var u0 := 0.5 * float(q[0]); var u1 := 0.5 * float(q[1])
					var va := (k - 1.0) / seg; var vb := t
					for w: Array in [[ant[q[0]], u0, va], [ant[q[1]], u1, va], [bord[q[0]], u0, vb], [ant[q[1]], u1, va], [bord[q[1]], u1, vb], [bord[q[0]], u0, vb]]:
						st.set_uv(Vector2(w[1], 1.0 - float(w[2])))
						st.set_color(Color(0.5 + 1.6 * float(w[2]), lerpf(1.0, 0.62, velha), 0))
						st.set_normal((nor + Vector3.UP * 0.4 + lado * (float(w[1]) - 0.5) * 0.9).normalized())
						st.add_vertex(w[0])
			ant = bord
			p += dirv * L / seg
			ang -= (0.17 + 0.06 * velha) * (1.0 + t)
	st.commit(m)
	m.surface_set_material(1, mf)
	return m


## Copa feita de cartões em volta de bolas; o miolo recebe menos luz.
static func arvore(sem: int, alt: float, copa: Vector3, n: int, mf: Material, mc: Material, tronco := true) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var m := ArrayMesh.new()
	if tronco:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tx := r.randf_range(-0.5, 0.5); var tz := r.randf_range(-0.5, 0.5)
		_tubo(st, [Vector3(0, -0.4, 0), Vector3(tx * 0.4, alt * 0.25, tz * 0.4), Vector3(tx, alt * 0.6, tz), Vector3(tx * 1.6, alt * 0.85, tz * 1.6)], [alt * 0.034, alt * 0.026, alt * 0.018, 0.03], 7, Color(0.42, 0.35, 0.28))
		for k in 4:
			var a := r.randf() * TAU
			var b := Vector3(tx * 0.8, alt * 0.5, tz * 0.8)
			_tubo(st, [b, b + Vector3(cos(a) * copa.x * 0.6, alt * 0.22, sin(a) * copa.z * 0.6)], [alt * 0.013, 0.02], 5, Color(0.42, 0.35, 0.28))
		st.commit(m)
		m.surface_set_material(0, mc)
	var st2 := SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cen := Vector3(0, alt - copa.y * 0.75, 0)
	var bolas := []
	for k in 7:
		var a := TAU * k / 7.0 + r.randf()
		bolas.append(cen + Vector3(cos(a) * copa.x * 0.52, r.randf_range(-0.35, 0.45) * copa.y, sin(a) * copa.z * 0.52))
	bolas.append(cen + Vector3(0, copa.y * 0.45, 0))
	for i in n:
		var c: Vector3 = bolas[i % bolas.size()]
		var d := Vector3(r.randfn(), r.randfn() * 0.8 + 0.15, r.randfn()).normalized()
		var p := c + d * copa * r.randf_range(0.30, 0.55)
		var s := r.randf_range(0.75, 1.25) * (copa.x + copa.y) * 0.24
		var u := d.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
		var fora := (p - cen) / copa
		var luz := clampf(0.30 + 0.55 * fora.length() + 0.32 * fora.y, 0.22, 1.0)
		var v := d.cross(u).normalized()
		var nx := (p - cen + Vector3(0, copa.y * 0.4, 0)).normalized()
		u = u.rotated(v, r.randf_range(-0.6, 0.6))
		for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			st2.set_uv(Vector2(q[0] * 0.5 + 0.5, 0.5 - q[1] * 0.5))
			st2.set_color(Color(clampf(p.y / maxf(alt, 1.0), 0.1, 1.0) * 0.9, luz, 0))
			st2.set_normal(nx)
			st2.add_vertex(p + (u * q[0] + v * q[1]) * s)
	st2.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, mf)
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
			st.set_normal(Vector3.UP)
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
	var mp := _mat("palma", tinta, ve)
	var mg := _mat("galho", tinta, ve)
	var mc := _mat("capim", Mar._v3(t.get("folha_seca", [1.0, 1.0, 1.0])), ve)
	var cas := _casca()
	var tipos := {
		"coqueiro": [coqueiro(1, 9.0, mp, cas), coqueiro(2, 11.5, mp, cas), coqueiro(3, 7.0, mp, cas)],
		"arvore": [arvore(4, 7.5, Vector3(3.4, 2.4, 3.4), 110, mg, cas), arvore(5, 9.5, Vector3(3.8, 3.2, 3.8), 130, mg, cas)],
		"arbusto": [arvore(6, 1.5, Vector3(1.4, 0.9, 1.4), 42, mg, cas, false), arvore(7, 1.0, Vector3(1.1, 0.7, 1.1), 34, mg, cas, false)],
		"mata": [arvore(14, 6.5, Vector3(3.6, 2.6, 3.6), 30, mg, cas, false), arvore(15, 8.5, Vector3(4.4, 3.4, 4.4), 34, mg, cas, false), arvore(16, 5.0, Vector3(3.0, 2.0, 3.0), 26, mg, cas, false)],
		"capim": [tufo(8, 0.55, mc), tufo(9, 0.8, mc)],
	}
	var plano: Dictionary = p.get("flora", {"coqueiro": 0.5, "arvore": 0.7, "arbusto": 1.0, "capim": 0.8})
	var ini := float(p.get("flora_inicio", 46.0))
	for k: String in ["coqueiro", "arvore", "arbusto", "mata", "capim"]:
		var dens := float(plano.get(k, float(t.get("verde", 0.8)) * float(plano.get("arvore", 0.0)) if k == "mata" else 0.0))
		if dens <= 0.0:
			continue
		var alcance: float = {"coqueiro": 260.0, "arvore": 640.0, "arbusto": 220.0, "mata": 1100.0, "capim": 90.0}[k]
		var n := int({"coqueiro": 260.0, "arvore": 1700.0, "arbusto": 1100.0, "mata": 11000.0, "capim": 2600.0}[k] * dens)
		_espalha(tipos[k], n, ini, alcance, k, livres)


func _espalha(malhas: Array, n: int, ini: float, alcance: float, tipo: String, livres: Array) -> void:
	var lotes := {}
	var lote := 280.0 if tipo == "mata" else 140.0
	var ru := FastNoiseLite.new(); ru.seed = 5; ru.frequency = 0.012
	var meia: float = {"capim": 170.0, "mata": 1300.0, "arvore": 800.0}.get(tipo, 420.0)
	if tipo == "mata":
		ini += 130.0
	for i in n:
		var x := rng.randf_range(-meia, meia)
		var u := rng.randf()
		var r := ini + (u * u if tipo in ["coqueiro", "arbusto"] else u) * alcance
		var z := mar.praia_z(x) + r
		if ru.get_noise_2d(x, z) < rng.randf_range(-0.5, 0.15):
			continue
		var fora := false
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
		if Vector2(gx, gz).length() / 6.0 > (0.95 if tipo in ["arbusto", "capim"] else 0.6):
			continue
		var e := rng.randf_range(0.75, 1.3)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(e, e * rng.randf_range(0.9, 1.12), e))
		var k := "%d|%d|%d" % [i % malhas.size(), floori(x / lote), floori(z / lote)]
		if not lotes.has(k):
			lotes[k] = []
		(lotes[k] as Array).append(Transform3D(b, Vector3(x, y - 0.05, z)))
	for k: String in lotes:
		var ts: Array = lotes[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malhas[int(k.get_slice("|", 0))]
		mm.instance_count = ts.size()
		for i in ts.size():
			mm.set_instance_transform(i, ts[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.extra_cull_margin = 4.0
		if tipo == "mata":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tipo == "capim":
			mi.visibility_range_end = 130.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif tipo == "arbusto":
			mi.visibility_range_end = 420.0
		add_child(mi)
