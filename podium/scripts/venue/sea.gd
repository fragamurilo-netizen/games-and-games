class_name Sea
extends Node3D
## Mar aberto, lago ou rio com ondas que os barcos sentem. `h(x, z)` devolve a mesma altura que o shader desenha.
## Uso: `var m := Sea.make(self, {...})`, depois `m.step(dt, foco)` todo quadro e `m.foam(p, raio, força)` no rastro.

const N := 512
const SIDE := 128.0

var waves: Array[Vector4] = []
var gusts: Array[Vector4] = []     # x, z, raio, força
var t := 60.0
var mat: ShaderMaterial
var body: MeshInstance3D
var _img: Image
var _tex: ImageTexture
var _dirty := true
var _wait := 0.0
var _current := Vector2.ZERO
var _life := 7.0


## o: alt (altura das ondas), comp (comprimento da maior), dir (para onde vão, em radianos, 0 = +Z), vento, corrente,
##    fundo, raso, carneiros, mexida, vida, raio.
static func make(parent: Node3D, o: Dictionary = {}) -> Sea:
	var s := Sea.new()
	parent.add_child(s)
	var rg := RandomNumberGenerator.new()
	rg.seed = int(o.get("seed", 4))
	var alt := float(o.get("alt", 0.3))
	var comp := float(o.get("comp", 18.0))
	var dir := float(o.get("dir", PI))
	for i in 7:
		var L := comp * pow(0.66, i)
		var a := dir + rg.randf_range(-0.75, 0.75) * (0.35 + 0.14 * i)
		var k := TAU / L
		s.waves.append(Vector4(sin(a) * k, cos(a) * k, alt * 0.30 * pow(0.68, i), sqrt(9.81 * k)))
	s.mat = ShaderMaterial.new()
	s.mat.shader = load("res://assets/shaders/mar_aberto.gdshader")
	s.mat.set_shader_parameter("ondas", s.waves)
	s.mat.set_shader_parameter("ruido", AguaTexturas.mar("ruido"))
	s.mat.set_shader_parameter("bolhas", AguaTexturas.mar("espuma"))
	s.mat.set_shader_parameter("marola", AguaTexturas.mar("marola"))
	s.mat.set_shader_parameter("rolo_t", AguaTexturas.mar("rolo"))
	s.mat.set_shader_parameter("lado", SIDE)
	for k: String in ["fundo", "raso", "carneiros", "mexida", "vida", "vento", "corrente", "absorve", "turva", "caixa"]:
		if o.has(k):
			s.mat.set_shader_parameter(k, o[k])
	# A camada superficial deriva com o vento. A corrente informada pelo
	# cenário, inclusive corrente nula, prevalece sobre a deriva.
	var wind: Vector2 = o.get("vento", Vector2(0.0,-6.0))
	s._current = o.get("corrente", wind * 0.018)
	s.mat.set_shader_parameter("corrente", s._current)
	s._life = maxf(0.10, float(o.get("vida", 7.0)))
	s.mat.set_shader_parameter("vida", s._life)
	# R e G guardam hora e intensidade. B e A identificam o bloco
	# de 128 m sem repetir a espuma na outra ponta da raia ou do lago.
	s._img = Image.create(N, N, false, Image.FORMAT_RGBAH)
	s._img.fill(Color(-1000, 0, 0))
	s._tex = ImageTexture.create_from_image(s._img)
	s.mat.set_shader_parameter("rastro", s._tex)
	s.body = MeshInstance3D.new()
	s.body.mesh = _grid(float(o.get("raio", 2600.0)))
	s.body.material_override = s.mat
	s.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.body.extra_cull_margin = 8.0
	s.add_child(s.body)
	s.step(0.0, Vector3.ZERO)
	return s


## Malha em anéis: 25 cm perto do foco, larga no horizonte. UV.x leva o tamanho da célula.
static func _grid(R: float) -> ArrayMesh:
	var seg := 168
	var rs := PackedFloat32Array([0.0])
	var r := 0.0
	while r < R:
		r += maxf(0.28, r * TAU / seg * 0.95)
		rs.append(r)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in rs.size():
		for j in seg:
			var a := TAU * (j + 0.5 * (i % 2)) / seg
			v.append(Vector3(sin(a), 0, cos(a)) * rs[i])
			uv.append(Vector2(maxf(0.28, rs[i] * TAU / seg), 0))
	var ix := PackedInt32Array()
	for i in rs.size() - 1:
		for j in seg:
			var j1 := (j + 1) % seg
			var a := i * seg + j
			var b := i * seg + j1
			var c := (i + 1) * seg + j
			var d := (i + 1) * seg + j1
			if i % 2 == 0:
				ix.append_array([a, b, c, b, d, c])
			else:
				ix.append_array([a, d, c, a, b, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var nn := PackedVector3Array()
	nn.resize(v.size())
	nn.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = nn
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func h(x: float, z: float) -> float:
	var y := 0.0
	for o in waves:
		y += o.z * 2.0 * (exp(sin(o.x * x + o.y * z - o.w * t) - 1.0) - 0.4658)
	return y


func normal(x: float, z: float, e := 0.7) -> Vector3:
	return Vector3(h(x - e, z) - h(x + e, z), 2.0 * e, h(x, z - e) - h(x, z + e)).normalized()


## Força do vento no ponto por causa das manchas (0 = vento médio).
func gust(x: float, z: float) -> float:
	var g := 0.0
	for q in gusts:
		var d := Vector2(x - q.x, z - q.y) / maxf(q.z, 0.1)
		g += q.w * exp(-d.length_squared() * 1.4)
	return g


## A posição acompanha a corrente, no mesmo referencial que o shader.
func foam(p: Vector3, r: float, k: float) -> void:
	if not Sport.draw_anim or r <= 0.0 or k <= 0.0:
		return
	var c := N / SIDE
	var ix := int(ceilf(r * c))
	var px := (p.x - _current.x * t) * c
	var pz := (p.z - _current.y * t) * c
	var cx := int(floorf(px))
	var cz := int(floorf(pz))
	for j in range(-ix, ix + 1):
		for i in range(-ix, ix + 1):
			var d := Vector2(cx + i + 0.5 - px, cz + j + 0.5 - pz).length() / (r * c)
			if d >= 1.0:
				continue
			var x := posmod(cx + i, N)
			var y := posmod(cz + j, N)
			var old := _img.get_pixel(x, y)
			var bx := floorf(float(cx + i) / N)
			var bz := floorf(float(cz + j) / N)
			var left := old.g * exp(-maxf(t - old.r, 0.0) / _life) if old.b == bx and old.a == bz else 0.0
			var f := k * (1.0 - d * d)
			if f > left:
				_img.set_pixel(x, y, Color(t, f, bx, bz))
				_dirty = true


func step(dt: float, focus: Vector3) -> void:
	t += dt
	_wait -= dt
	if not Sport.draw_anim:
		return
	body.position = Vector3(focus.x, 0, focus.z)
	mat.set_shader_parameter("hora", t)
	var g: Array[Vector4] = gusts.duplicate()
	g.resize(8)
	mat.set_shader_parameter("rajadas", g)
	if _dirty and _wait <= 0.0:
		_tex.update(_img)
		_dirty = false
		_wait = 0.03
