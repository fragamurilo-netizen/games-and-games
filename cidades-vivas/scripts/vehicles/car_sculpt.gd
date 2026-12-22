class_name CarSculpt
## Dá volume à carroceria depois de montada. O VehicleBuilder desenha o carro com laterais retas
## e pontas planas; aqui cada vértice de fora passa pela mesma deformação suave, então farol,
## grade, para-choque, vinco, maçaneta e friso acompanham a chapa sem precisar saber da curva:
## - bico e traseira arqueados em planta, bico inclinado para trás e queixo recolhido;
## - lateral com ombro, porta côncava, soleira recolhida e para-lamas saltados sobre as rodas;
## - para-brisa e vidro traseiro curvos.
## O miolo (|x| menor que meia cabine) não anda para os lados: bancos e painel ficam no lugar.
## Cada modelo pode mudar os números em "escultura" na ficha.

const BASES := {
	"sedan": {"bico": 0.15, "cauda": 0.10, "queda": 0.07, "ombro": 0.026, "porta": 0.018, "soleira": 0.055, "paralama": 0.022, "vidro": 0.085},
	"hatch": {"bico": 0.16, "cauda": 0.10, "queda": 0.07, "ombro": 0.026, "porta": 0.016, "soleira": 0.050, "paralama": 0.022, "vidro": 0.085},
	"cupe": {"bico": 0.20, "cauda": 0.14, "queda": 0.10, "ombro": 0.034, "porta": 0.030, "soleira": 0.065, "paralama": 0.036, "vidro": 0.095},
	"suv": {"bico": 0.13, "cauda": 0.08, "queda": 0.05, "ombro": 0.024, "porta": 0.018, "soleira": 0.045, "paralama": 0.030, "vidro": 0.075},
	"picape": {"bico": 0.12, "cauda": 0.03, "queda": 0.04, "ombro": 0.018, "porta": 0.014, "soleira": 0.045, "paralama": 0.030, "vidro": 0.075},
	"perua": {"bico": 0.15, "cauda": 0.09, "queda": 0.07, "ombro": 0.024, "porta": 0.016, "soleira": 0.050, "paralama": 0.020, "vidro": 0.080},
	"minivan": {"bico": 0.17, "cauda": 0.08, "queda": 0.08, "ombro": 0.020, "porta": 0.014, "soleira": 0.045, "paralama": 0.018, "vidro": 0.095},
	"van": {"bico": 0.14, "cauda": 0.05, "queda": 0.06, "ombro": 0.012, "porta": 0.010, "soleira": 0.040, "paralama": 0.018, "vidro": 0.085},
}

var hl := 2.15          # meio comprimento
var hw := 0.88          # meia largura
var y_sill := 0.2
var y_belt := 0.85
var arch := 0.38
var zf := 1.3           # eixos
var zr := -1.3
var z_cf := 0.8         # base do para-brisa e do vidro traseiro, e o começo do teto
var z_cr := -1.2
var z_rf := 0.2
var z_rr := -0.8
var nose_y := 0.62
var k: Dictionary


func setup(sh: VehicleBuilder.CarShape, def: Dictionary, base: String) -> void:
	k = (BASES.get(base, BASES["sedan"]) as Dictionary).duplicate()
	k.merge(def.get("escultura", {}), true)
	hl = sh.L * 0.5
	hw = sh.W * 0.5
	y_sill = sh.y_bot0
	arch = sh.arch
	zf = sh.axles[0]
	zr = sh.axles[1]
	z_cf = sh.u_cf * sh.L
	z_cr = sh.u_cr * sh.L
	z_rf = float(sh.cab[1][0]) * sh.L
	z_rr = float(sh.cab[2][0]) * sh.L
	y_belt = sh.ytop((z_cf + z_cr) * 0.5)
	nose_y = sh.ytop(hl - 0.05)


## Quanto este ponto anda.
func shift(p: Vector3) -> Vector3:
	var ax := absf(p.x)
	var u := minf(ax / hw, 1.05)
	var d := Vector3.ZERO
	var u2 := u * u
	# pontas: arco em planta que começa depois da caixa de roda
	if p.z > 0.0:
		var t := smoothstep(zf + arch * 0.75, hl + 0.02, p.z)
		if t > 0.0:
			var lean := clampf((p.y - y_sill - 0.22) / maxf(nose_y - y_sill - 0.22, 0.05), 0.0, 1.3)
			var chin := clampf((y_sill + 0.16 - p.y) / 0.16, 0.0, 1.0)
			d.z -= t * (float(k["bico"]) * u2 + float(k["queda"]) * lean * lean + 0.05 * chin)
			d.x -= signf(p.x) * t * 0.030 * u2
	else:
		var t := smoothstep(zr - arch * 0.75, -hl - 0.02, p.z)
		if t > 0.0:
			var chin := clampf((y_sill + 0.18 - p.y) / 0.18, 0.0, 1.0)
			d.z += t * (float(k["cauda"]) * u2 + 0.05 * chin)
			d.x -= signf(p.x) * t * 0.028 * u2
	# vidros da frente e de trás e a chapa em volta, acima da cintura
	var above := smoothstep(y_belt - 0.14, y_belt - 0.01, p.y)
	if above > 0.0:
		var front := smoothstep(z_rf - 0.22, z_cf, p.z) * (1.0 - smoothstep(z_cf + 0.05, minf(z_cf + 0.55, hl), p.z))
		var back := (1.0 - smoothstep(z_cr, z_rr + 0.22, p.z)) * smoothstep(maxf(z_cr - 0.55, -hl), z_cr - 0.05, p.z)
		d.z += above * u2 * float(k["vidro"]) * (back * 0.8 - front)
	# lateral
	var side := smoothstep(0.62, 0.93, u)
	if side > 0.0:
		var r := clampf((p.y - y_sill) / maxf(y_belt - y_sill, 0.1), 0.0, 1.0)
		var df := (p.z - zf) / (arch * 1.35)
		var dr := (p.z - zr) / (arch * 1.35)
		var wheel := maxf(exp(-df * df * 1.4), exp(-dr * dr * 1.4))
		var out := -float(k["soleira"]) * pow(1.0 - minf(r / 0.40, 1.0), 1.5) * (1.0 - wheel * 0.8)
		out -= float(k["ombro"]) * smoothstep(0.74, 1.0, r)
		out -= float(k["porta"]) * exp(-pow((r - 0.44) / 0.17, 2.0)) * (1.0 - wheel)
		out += float(k["paralama"]) * wheel * (1.0 - smoothstep(0.62, 0.95, r))
		d.x += signf(p.x) * out * side
	return d


## Deforma as superfícies de uma MeshBatch ainda não fechada.
func batch(b: MeshBatch) -> void:
	for mat: Material in b._surfs:
		var s: Dictionary = b._surfs[mat]
		var smooth := _shiny(mat)
		var v: PackedVector3Array = s["v"]
		var n: PackedVector3Array = s["n"]
		_bend(v, n, smooth)
		s["v"] = v
		s["n"] = n


## O mesmo para uma peça solta que já virou malha.
func mesh(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var arr := MeshBatch.arrays_of(m, i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		_bend(v, n, _shiny(m.surface_get_material(i)))
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(i, m.surface_get_material(i))
		MeshBatch.keep_arrays(out, arr)
	return out


## A normal só importa onde há reflexo: tinta e vidro.
static func _shiny(mat: Material) -> bool:
	if mat == Mats.car_paint():
		return true
	var sm := mat as StandardMaterial3D
	return sm != null and sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


func _bend(v: PackedVector3Array, n: PackedVector3Array, smooth: bool) -> void:
	const E := 0.012
	for i in v.size():
		var p := v[i]
		var d := shift(p)
		if d == Vector3.ZERO:
			continue
		if smooth:
			# n' = n - grad(d . n), exato até primeira ordem
			var q := n[i]
			var base := d.dot(q)
			var g := Vector3(shift(p + Vector3(E, 0, 0)).dot(q) - base, shift(p + Vector3(0, E, 0)).dot(q) - base, shift(p + Vector3(0, 0, E)).dot(q) - base) / E
			n[i] = (q - g).normalized()
		v[i] = p + d
