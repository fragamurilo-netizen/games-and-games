extends MeshInstance3D
## Edredom de quem está deitado: malha única que cai sobre o corpo, do ombro aos pés, com dobras e barra virada.
## Sobe dos pés até o ombro quando a pessoa se ajeita e depois fica parado, acompanhando só o contorno.

const COLS := ["#c9d3e6", "#e7d3c1", "#9fb9b3", "#d9b8c4", "#b7a6cf", "#e4dcc8", "#8fa6c4", "#cfa98a"]
const Z0 := -0.33          # altura do ombro, medida a partir do quadril (a cabeça fica em -Z)
const Z1 := 0.99
const HALF := 0.56

static var _shape: ArrayMesh
var k := 0.0


func _init() -> void:
	if _shape == null:
		_shape = _make()
	mesh = _shape
	layers = HumanBuilder.BODY_LAYER
	visible = false


func tint(seed_v: int) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(COLS[posmod(seed_v, COLS.size())])
	m.roughness = 0.94
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	material_override = m


func step(on: bool, height: float, dt: float, snap: bool) -> void:
	k = (1.0 if on else 0.0) if snap else move_toward(k, 1.0 if on else 0.0, dt / (1.1 if on else 0.5))
	visible = k > 0.02
	if not visible:
		return
	var e := smoothstep(0.0, 1.0, k)
	# cresce a partir dos pés
	scale = Vector3(1.0, lerpf(0.55, 1.0, e), maxf(0.05, e))
	position = Vector3(0.0, height, Z1 * (1.0 - e))


static func _height(x: float, z: float) -> float:
	var v := (z - Z0) / (Z1 - Z0)
	# ombro e quadril altos, cintura e joelho um pouco mais baixos, volume dos pés no fim
	var ridge := 0.335 - 0.10 * smoothstep(0.35, 0.85, v) + 0.035 * exp(-pow((v - 0.93) / 0.06, 2.0)) - 0.02 * exp(-pow((v - 0.18) / 0.08, 2.0))
	var u := absf(x) / HALF
	var h := ridge * pow(maxf(0.0, 1.0 - pow(u, 2.6)), 0.75)
	# dobras longas que saem do corpo para a beira
	h += 0.011 * sin(x * 23.0 + z * 9.0) * smoothstep(0.15, 0.6, u) * (1.0 - smoothstep(0.85, 1.0, u))
	h += 0.007 * sin(z * 31.0 - x * 12.0) + 0.004 * sin(z * 57.0 + x * 40.0)
	return maxf(0.012, h) * (1.0 - 0.75 * smoothstep(0.96, 1.0, v))


static func _make() -> ArrayMesh:
	const NX := 44
	const NZ := 56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in NZ + 1:
		var z := lerpf(Z0, Z1, float(j) / NZ)
		for i in NX + 1:
			var x := lerpf(-HALF, HALF, float(i) / NX)
			var fold := 1.0 - smoothstep(0.075, 0.085, z - Z0)       # barra do lençol virada, mais clara e mais grossa
			var y := _height(x, z) + 0.012 * fold
			var e := 0.004
			var n := Vector3(_height(x - e, z) - _height(x + e, z), 2.0 * e, _height(x, z - e) - _height(x, z + e)).normalized()
			st.set_normal(n)
			st.set_color(Color(1, 1, 1).lerp(Color(1.18, 1.18, 1.18), fold))
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, y, z))
	for j in NZ:
		for i in NX:
			var a := j * (NX + 1) + i
			for q: int in [a, a + 1, a + NX + 1, a + 1, a + NX + 2, a + NX + 1]:
				st.add_index(q)
	return st.commit()
