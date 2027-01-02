extends RefCounted
## Coquilha, o protetor genital do boxe. Na luta vai por baixo do calção e só o cinto de couro aparece, dois dedos acima do cós; no
## treino e no sparring vai inteira por cima da roupa. É medida no calção do próprio atleta, em repouso, e segue a bacia.
## O relevo e a pintura vêm de tools/modelagem/boxe/coquilha.py e o material é o da luva.

const MATERIAL := preload("res://scripts/ui/fight2d/boxing_kit_3d.gdshader")
const RELIEF := preload("res://assets/corpo3d/coquilha_boxe.webp")
const PAINT := preload("res://assets/corpo3d/coquilha_boxe_cor.webp")
const Sheet := preload("res://scripts/ui/fight2d/boxing_headgear_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const GLOVE := 6
## Contorno de baixo: distância do cós em decímetros para cada volta a partir da frente. O mesmo de coquilha.py.
const DROP := [[0.0, 2.30], [0.30, 2.15], [0.50, 1.65], [0.72, 1.20], [1.2, 1.10], [2.2, 0.85], [3.1416, 0.70]]
const LEATHERS := ["#17181C", "#17181C", "#8E1519", "#E4E0D6", "#1D3A7C"]
const TURNS := 40
const ROWS := 15
## Altura da primeira linha da medida e passo, em decímetros do molde a partir da bacia.
const FLOOR := -1.2
const PITCH := 0.28

var _far := PackedFloat32Array()
var _line := PackedFloat32Array()
var _axis := Vector3.ZERO
var _u := 1.0


static func wear(body: Human3D, r: Rig2D, whole: bool) -> MeshInstance3D:
	return new()._make(body, r, whole)


static func drop(side: float) -> float:
	for i in DROP.size() - 1:
		if side <= float(DROP[i + 1][0]):
			return lerpf(float(DROP[i][1]), float(DROP[i + 1][1]), (side - float(DROP[i][0])) / (float(DROP[i + 1][0]) - float(DROP[i][0])))
	return float(DROP.back()[1])


## Raio do calção em cada volta e altura, e a linha do cós, que é mais baixa na frente.
func _measure(body: Human3D, whole: bool) -> void:
	_u = body.unit
	var arr := body.cloth_mesh.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var top: float = (body.cloth_mat.get_shader_parameter("cut") as Vector4).w
	_axis = Vector3(0.38 * _u, 0, 0)
	_far.resize(TURNS * ROWS)
	_line.resize(TURNS)
	var many := PackedFloat32Array()
	many.resize(TURNS)
	for i in v.size():
		# A parte 0 é o tronco e a 1 a perna; manga e forro ficam de fora.
		if c[i * 4] > 1.5 or (c[i * 4] < 0.5 and c[i * 4 + 1] < -0.62):
			continue
		var p := (v[i] - _axis) / _u
		var k := roundi((p.y - FLOOR) / PITCH)
		if k < 0 or k >= ROWS:
			continue
		var t := posmod(roundi(atan2(p.z, p.x) / TAU * TURNS), TURNS)
		_far[k * TURNS + t] = maxf(_far[k * TURNS + t], Vector2(p.x, p.z).length())
		if c[i * 4] < 0.5 and absf(c[i * 4 + 1] - top) < 0.05:
			_line[t] += p.y
			many[t] += 1.0
	for t in TURNS:
		_line[t] = _line[t] / many[t] if many[t] > 0.0 else 0.0
	for pass_i in 4:
		var line := _line.duplicate()
		var far := _far.duplicate()
		for t in TURNS:
			var a := _line[posmod(t - 1, TURNS)]
			var b := _line[posmod(t + 1, TURNS)]
			line[t] = (a + b + 2.0 * _line[t]) * 0.25 if a * b * _line[t] != 0.0 else maxf(maxf(a, b), _line[t])
			for k in ROWS:
				var total := 0.0
				var weight := 0.0
				for dk in range(-1, 2):
					for dt in range(-1, 2):
						var q := _far[clampi(k + dk, 0, ROWS - 1) * TURNS + posmod(t + dt, TURNS)]
						if q > 0.0:
							var w := 1.0 / (1.0 + 2.0 * (dk * dk + dt * dt))
							total += q * w
							weight += w
				if weight > 0.0:
					# A peça é rígida: passa por cima do vão entre as coxas em vez de entrar nele.
					far[k * TURNS + t] = maxf(_far[k * TURNS + t], total / weight) if whole and pass_i < 3 else total / weight
		_line = line
		_far = far


func _at(a: float, drop_by: float, gap: float) -> Vector3:
	var x := fposmod(a / TAU * TURNS, float(TURNS))
	var i := int(x) % TURNS
	var j := (i + 1) % TURNS
	var s := x - floorf(x)
	var h := lerpf(_line[i], _line[j], s) - drop_by
	var y := clampf((h - FLOOR) / PITCH, 0.0, ROWS - 1.001)
	var k := int(y)
	var far := lerpf(lerpf(_far[k * TURNS + i], _far[k * TURNS + j], s), lerpf(_far[(k + 1) * TURNS + i], _far[(k + 1) * TURNS + j], s), y - k)
	return _axis + Vector3(cos(a) * (far + gap), h, sin(a) * (far + gap)) * _u


func _make(body: Human3D, r: Rig2D, whole: bool) -> MeshInstance3D:
	_measure(body, whole)
	var fine := Quality.of("corpo") >= Quality.HIGH
	var cols := 72 if fine else 44
	var tool := Sheet.new()
	var rows := []
	var heights := []
	var cut := [[0.0, 0.05], [0.03, 0.17], [0.09, 0.25], [0.22, 0.29], [0.38, 0.31], [0.54, 0.31], [0.70, 0.28], [0.80, 0.235], [0.90, 0.215], [0.97, 0.16], [1.0, 0.05]]
	if not whole:
		cut = [[0.0, -0.04], [0.08, 0.02], [0.5, 0.04], [0.92, 0.03], [1.0, -0.06]]
	elif not fine:
		cut = [cut[0], cut[1], cut[2], cut[4], cut[6], cut[7], cut[9], cut[10]]
	for c: Array in cut:
		var row := PackedVector3Array()
		var v := float(c[0])
		for i in cols + 1:
			var a := TAU * (float(i) / cols - 0.5)
			var side := absf(a)
			if whole:
				# A concha da frente é mais funda que as asas, e o elástico das costas é fino.
				var cup := exp(-pow(side / 0.42, 2.0)) * smoothstep(0.03, 0.3, v) * (1.0 - smoothstep(0.55, 0.8, v))
				var thin := 1.0 - 0.45 * smoothstep(2.1, 2.5, side)
				row.append(_at(a, lerpf(drop(side), -0.16, v), 0.02 + float(c[1]) * thin + 0.20 * cup))
			else:
				row.append(_at(a, lerpf(0.10, -0.25, v), float(c[1])))
		rows.append(row)
		heights.append(v)
	tool._sheet(rows, heights, Rect2(4.5 / 1024.0, (4.5 if whole else 388.5) / 512.0, 1015.0 / 1024.0, (375.0 if whole else 119.0) / 512.0), true)
	var arr := tool.arrays(Human3D.B_PELVIS)
	if not whole:
		# O cinto fica acima do cós e dobra com a cintura.
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for i in range(0, bones.size(), 4):
			bones[i + 1] = Human3D.B_WAIST
			weights[i] = 0.55
			weights[i + 1] = 0.45
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	var gear := ArrayMesh.new()
	gear.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var hide := Color(LEATHERS[absi(hash([int(r.face.get("seed", 0)), "coquilha"])) % LEATHERS.size()])
	var m := ShaderMaterial.new()
	m.shader = MATERIAL
	m.set_shader_parameter("relief", RELIEF)
	m.set_shader_parameter("paint", PAINT)
	m.set_shader_parameter("leather", hide)
	m.set_shader_parameter("panel", hide.darkened(0.16))
	m.set_shader_parameter("welt", Color("#E4E0D6") if hide.get_luminance() < 0.5 else Color("#17181C"))
	m.set_shader_parameter("thread", Color("#E9E5DA") if hide.get_luminance() < 0.5 else Color("#1A1A1E"))
	m.set_shader_parameter("tape", Color("#232428"))
	var mi := body._instance(gear, m)
	mi.name = "Coquilha"
	return mi
