extends Node
## Assa o atlas de folhagem (assets/flora/folhas.png e folhas_n.png): cada galho é feito de folhas em
## 3D, com curva, nervura e brilho próprio, e fotografado de cima. 3x2 quadros:
## 0 mata, 1 amendoeira, 2 primavera florida, 3 folha miúda, 4 moita cheia (copa de longe),
## 5 folha de bananeira. A palma do coqueiro sai à parte (palma.png). Depois rode tools/flora/sangra.py.
var rng := RandomNumberGenerator.new()
var st: SurfaceTool

func _ready() -> void:
	rng.seed = 77
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in 4:
		_galho(q, Vector3((q % 3) * 2.0 - 2.0, 1.0 - (q / 3) * 2.0, 0))
	_moita(Vector3(0, -1, 0))
	_folha(Vector3(2.0, -1.97, 0), Vector3(0, 1, 0.05), Vector3(0, 0, 1), 1.98, 0.42, Color(0.10, 0.20, 0.035), 0.9, 46.0, 0.12)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_palma()
	var mp := st.commit()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float normal_ = 0.0;
varying vec3 loc; varying vec4 dado;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float r2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex() { loc = VERTEX; dado = CUSTOM0; }
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, UV.y);         // u.x -1..1 na largura, u.y 0..1 no comprimento
	bool lenha = dado.x > 1.5;
	float ax = abs(u.x);
	float sec = abs(fract((u.y - ax * 0.22) * dado.y) - 0.5) * 2.0;      // nervuras laterais
	float nerv = smoothstep(0.10, 0.02, ax), lat = smoothstep(0.80, 0.98, sec) * (1.0 - smoothstep(0.75, 1.0, ax));
	float gomo = (1.0 - sec);
	vec3 c = COLOR.rgb;
	float n = r2(u * vec2(3.0, 7.0) + dado.zw * 40.0) * 0.6 + r2(u * vec2(9.0, 21.0) + dado.zw * 17.0) * 0.4;
	c *= 0.78 + 0.44 * n;
	c = mix(c, c * vec3(1.45, 1.35, 1.10) + vec3(0.02, 0.025, 0.006), nerv * 0.75 + lat * 0.30);
	c *= mix(1.0, 0.86, smoothstep(0.25, 1.0, ax));
	c = mix(c, vec3(0.30, 0.20, 0.05), smoothstep(0.80, 1.0, max(ax, u.y)) * step(0.62, dado.z) * 0.55);
	c = mix(c, vec3(0.16, 0.09, 0.035), step(0.80, r2(u * vec2(5.0, 11.0) + dado.zw * 71.0)) * step(0.55, dado.w) * 0.6);
	if (lenha) c = COLOR.rgb * (0.6 + 0.8 * r2(vec2(u.x * 4.0, u.y * 60.0)));
	c *= mix(0.42, 1.0, smoothstep(-0.30, 0.24, loc.z));                 // folha de baixo na sombra das de cima
	if (!FRONT_FACING) c = c * vec3(1.05, 1.08, 1.0) + 0.012;
	vec3 N = normalize(NORMAL);
	if (!lenha) {
		vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), N)); vec3 B = cross(N, T);
		N = normalize(N + T * sign(u.x) * (nerv * 0.0 + lat * 0.15) + B * cos((u.y - ax * 0.22) * dado.y * 6.2832) * 0.20);
	}
	ALBEDO = normal_ > 0.5 ? pow(vec3(N.x, N.y, max(N.z, 0.05)) * 0.5 + 0.5, vec3(2.2)) : c;
}"""
	var mt := ShaderMaterial.new(); mt.shader = sh
	mi.material_override = mt
	var sv := SubViewport.new(); sv.size = Vector2i(3072, 2048); sv.transparent_bg = true; sv.msaa_3d = Viewport.MSAA_8X; sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv); sv.add_child(mi)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 4.0; cam.position = Vector3(0, 0, 5)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = e
	sv.add_child(cam); cam.current = true
	for k in 4:
		if k == 2:
			mi.mesh = mp; sv.size = Vector2i(512, 2048)
		mt.set_shader_parameter("normal_", float(k % 2))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png("/tmp/folhas_%d.png" % k)
	print("foto pronta")
	get_tree().quit()


## Uma folha: tira curva de largura variável. t = ponta para fora, up = face de cima.
func _folha(p: Vector3, d: Vector3, up: Vector3, comp: float, larg: float, cor: Color, forma: float, nerv: float, mole := 1.0) -> void:
	var dado := Color(0.0, nerv, rng.randf(), rng.randf())
	var lado := d.cross(up).normalized(); up = lado.cross(d).normalized()
	var cai := rng.randf_range(0.5, 1.5) * mole; var dobra := rng.randf_range(0.12, 0.5); var tor := rng.randf_range(-0.4, 0.4) * mole
	var ant := []
	var o := p; var dr := d
	var n := 9
	for i in n + 1:
		var t := float(i) / n
		var w := larg * pow(sin(PI * clampf(pow(t, forma) * 0.96 + 0.03, 0.0, 1.0)), 0.8) * (1.0 + 0.06 * sin(t * 19.0 + dado.b * 9.0))
		var l2 := lado.rotated(dr, tor * t); var u2 := l2.cross(dr).normalized()
		var fil := []
		for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			fil.append([o + l2 * w * k + u2 * absf(k) * w * dobra * 0.9, (u2 - l2 * signf(k) * dobra * 0.8).normalized(), Vector2(k * 0.5 + 0.5, t)])
		if i > 0:
			for k in 4:
				for v: Array in [ant[k], ant[k + 1], fil[k], ant[k + 1], fil[k + 1], fil[k]]:
					st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT); st.set_custom(0, dado); st.set_color(cor); st.set_uv(v[2]); st.set_normal(v[1]); st.add_vertex(v[0])
		ant = fil
		o += dr * comp / n
		dr = dr.rotated(lado, -cai / n).normalized()


func _pau(a: Vector3, b: Vector3, r0: float, r1: float, cor: Color) -> void:
	var d := (b - a).normalized(); var l := d.cross(Vector3(0, 0, 1)).normalized()
	for k in 4:
		var x0 := k / 4.0 * 2.0 - 1.0; var x1 := (k + 1) / 4.0 * 2.0 - 1.0
		var f := func(p: Vector3, r: float, x: float) -> Array: return [p + l * r * x + Vector3(0, 0, 1) * r * sqrt(1.0 - x * x), (l * x + Vector3(0, 0, 1) * sqrt(1.0 - x * x)).normalized(), Vector2(x * 0.5 + 0.5, 0.0 if p == a else 1.0)]
		var q := [f.call(a, r0, x0), f.call(a, r0, x1), f.call(b, r1, x0), f.call(b, r1, x1)]
		for i: int in [0, 1, 2, 1, 3, 2]:
			st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT); st.set_custom(0, Color(2, 0, 0, 0)); st.set_color(cor); st.set_uv(q[i][2]); st.set_normal(q[i][1]); st.add_vertex(q[i][0])


func _verde(q: int) -> Color:
	var v := rng.randf()
	match q:
		0: return Color(0.055, 0.115, 0.020).lerp(Color(0.13, 0.20, 0.035), v) if rng.randf() > 0.06 else Color(0.26, 0.24, 0.05)
		1: return Color(0.06, 0.13, 0.022).lerp(Color(0.15, 0.22, 0.035), v) if rng.randf() > 0.10 else Color(0.36, 0.085, 0.025).lerp(Color(0.40, 0.22, 0.04), rng.randf())
		2: return Color(0.05, 0.10, 0.022).lerp(Color(0.11, 0.17, 0.035), v)
		_: return Color(0.075, 0.125, 0.030).lerp(Color(0.17, 0.215, 0.055), v) if rng.randf() > 0.05 else Color(0.30, 0.27, 0.07)


func _galho(q: int, c: Vector3) -> void:
	# galho principal sai de baixo do quadro e abre em leque
	var pau := Color(0.10, 0.075, 0.05)
	var base := c + Vector3(0, -0.93, -0.12)
	var ramos := [[base, Vector3(0.0, 1.0, 0.06), 1.45, 0]]
	var i := 0
	while i < ramos.size():
		var r: Array = ramos[i]; i += 1
		var a: Vector3 = r[0]; var d: Vector3 = (r[1] as Vector3).normalized(); var L2: float = r[2]; var g: int = r[3]
		var ant := a
		var pts := [a]
		for k in 6:
			d = (d + Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.08, 0.10), rng.randf_range(-0.07, 0.07))).normalized()
			var b := ant + d * L2 / 6.0
			_pau(ant, b, 0.017 * (1.0 - k / 8.0) / (1 + g), 0.017 * (1.0 - (k + 1) / 8.0) / (1 + g), pau)
			ant = b; pts.append(b)
		if g == 0:
			for k in (7 if q != 1 else 6):
				var t := 0.12 + 0.78 * k / 6.0
				var o: Vector3 = (pts[int(t * 6)] as Vector3).lerp(pts[mini(int(t * 6) + 1, 6)], fmod(t * 6, 1.0))
				var s := 1.0 if k % 2 == 0 else -1.0
				ramos.append([o, Vector3(s * rng.randf_range(0.75, 1.1), rng.randf_range(0.25, 0.75), rng.randf_range(-0.12, 0.22)), lerpf(0.86, 0.42, t) * rng.randf_range(0.85, 1.05), 1])
		elif g == 1 and q in [0, 3]:
			for k in 3:
				var o: Vector3 = pts[2 + k]
				ramos.append([o, d + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.5, 0.8), 0.1), L2 * 0.45, 2])
		var nf: int = [[14, 24, 14], [8, 16, 0], [12, 20, 0], [20, 38, 26]][q][g]
		for k in nf:
			var t := rng.randf_range(0.25 if g else 0.35, 1.0)
			if q == 1 and g == 1:
				t = rng.randf_range(0.66, 1.0)          # roseta na ponta
			var j := mini(int(t * 6), 5)
			var o: Vector3 = (pts[j] as Vector3).lerp(pts[j + 1], t * 6 - j)
			var s := 1.0 if k % 2 == 0 else -1.0
			var dl := (d + d.cross(Vector3(0, 0, 1)) * s * rng.randf_range(0.5, 1.5) + Vector3(0, 0, rng.randf_range(0.0, 0.6))).normalized()
			var comp: float = [0.23, 0.36, 0.17, 0.125][q] * rng.randf_range(0.7, 1.15)
			var larg: float = comp * [0.23, 0.27, 0.30, 0.21][q]
			var up := (Vector3(0, 0, 1) + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.6), 0)).normalized()
			_folha(o, dl, up, comp, larg, _verde(q), [0.9, 1.5, 0.85, 0.95][q], [9.0, 11.0, 7.0, 6.0][q])
			if q == 2 and (g == 1 and rng.randf() < 0.75):
				# três brácteas por flor
				var co := Color(0.55, 0.035, 0.20).lerp(Color(0.72, 0.09, 0.36), rng.randf())
				for b in 3:
					var a2 := TAU * b / 3.0 + rng.randf()
					_folha(o + dl * 0.09 + Vector3(0, 0, 0.09), Vector3(cos(a2), sin(a2), 0.5).normalized(), Vector3(0, 0, 1), 0.085, 0.036, co, 0.9, 6.0)


## Copa cheia vista de longe: muita folha em volta de um miolo.
func _moita(c: Vector3) -> void:
	for i in 520:
		var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * 0.80 * (0.86 + 0.14 * sin(a * 5.0 + 1.0))
		var o := c + Vector3(cos(a) * r, sin(a) * r, rng.randf_range(-0.35, 0.25) - r * 0.2)
		var d := Vector3(cos(a + rng.randf_range(-1.1, 1.1)), sin(a + rng.randf_range(-1.1, 1.1)), rng.randf_range(0.0, 0.5)).normalized()
		_folha(o, d, (Vector3(0, 0, 1) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), 0)).normalized(), rng.randf_range(0.13, 0.20), 0.042, _verde(0), 0.9, 8.0)


## Palma de coqueiro: raque com folíolos compridos que caem. Quadro de 1 x 4.
func _palma() -> void:
	_pau(Vector3(0, -2.0, 0.02), Vector3(0, 1.75, 0.02), 0.028, 0.006, Color(0.26, 0.25, 0.08))
	for i in 92:
		var t := i / 91.0
		var comp := 0.60 * pow(sin(PI * clampf(0.14 + t * 0.80, 0.0, 1.0)), 0.55)
		for s: float in [-1.0, 1.0]:
			var a := 1.05 - 0.72 * t + rng.randf_range(-0.06, 0.06)
			var d := Vector3(s * sin(a), cos(a), rng.randf_range(-0.05, 0.12)).normalized()
			var c := Color(0.075, 0.135, 0.025).lerp(Color(0.16, 0.22, 0.045), rng.randf()) if rng.randf() > 0.05 else Color(0.32, 0.26, 0.09)
			_folha(Vector3(0, -1.72 + 3.46 * t, rng.randf_range(-0.03, 0.03)), d, (Vector3(0, 0, 1) + Vector3(s * 0.4, 0, 0)).normalized(), minf(comp, 0.47 / maxf(sin(a), 0.35)) * rng.randf_range(0.93, 1.04), 0.019, c, 0.62, 0.0, 0.35)
