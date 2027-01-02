extends RefCounted
## Calçados e luvas fechadas compartilham a pele do esqueleto. O pé flexiona
## na base dos dedos. A canela guia o cano, sem levar o solado junto.

const MATERIAL := preload("res://scripts/ui/fight2d/boxing_kit_3d.gdshader")
enum { BOOT, SOLE, SHAFT, GLOVE = 6 }
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
## Forma da luva, de tools/modelagem/boxe/luva.py: mitene, dedão, punho com cadarço e fita, punho com tira.
const SHAPE := "res://data/world/luva_boxe.bin"
const RELIEF := preload("res://assets/corpo3d/luva_boxe.webp")
const PAINT := preload("res://assets/corpo3d/luva_boxe_cor.webp")
## Sapatilha: relevo e pintura de tools/modelagem/boxe/bota.py. Cada peça ocupa uma faixa da folha.
const BOOT_RELIEF := preload("res://assets/corpo3d/bota_boxe.webp")
const BOOT_PAINT := preload("res://assets/corpo3d/bota_boxe_cor.webp")
const BANDS := {BOOT: Vector4(4.5, 379.5, -0.24, 0.903), SHAFT: Vector4(388.5, 827.5, 0.12, 0.925), SOLE: Vector4(836.5, 1019.5, -0.244, 0.915)}
## Tamanho da luva de cada peso, em onças, ao lado da de 10.
const OUNCES := {8: 0.955, 10: 1.0, 12: 1.045, 14: 1.085, 16: 1.125}
var points := PackedVector3Array()
var normals := PackedVector3Array()
var indices := PackedInt32Array()
var coords := PackedVector2Array()
var tags := PackedVector2Array()
var tangents := PackedFloat32Array()
static var _shape := []
var N := 28 if Quality.of("corpo") >= Quality.HIGH else 20
var bones := PackedInt32Array()
var weights := PackedFloat32Array()


## Só as luvas de treino, com tira, para quem bate saco, pera e manopla com a roupa da academia.
func bag_gloves(body: Human3D, r: Rig2D, oz := 16) -> MeshInstance3D:
	for side in 2:
		_glove(body, side, clampf(r.hand_size, 0.94, 1.05) * float(OUNCES[oz]), true)
	var mi := _mesh(body, r)
	mi.name = "Luvas de treino"
	return mi


func fit(body: Human3D, r: Rig2D) -> ShaderMaterial:
	for side in 2:
		_boot(body, side)
		# Desde a 4.40 o pugilista também entra de luva calçada.
		_glove(body, side, clampf(r.hand_size / 1.13, 0.94, 1.05) * float(OUNCES.get(r.glove_oz, 1.0)), r.glove_strap)
	var mi := _mesh(body, r)
	mi.name = "Boxe"
	return mi.material_override


func _mesh(body: Human3D, r: Rig2D) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = points
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = indices
	arr[Mesh.ARRAY_TEX_UV] = coords
	arr[Mesh.ARRAY_TEX_UV2] = tags
	arr[Mesh.ARRAY_TANGENT] = tangents
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	var gear := ArrayMesh.new()
	gear.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = MATERIAL
	mat.set_shader_parameter("leather", r.glove)
	mat.set_shader_parameter("relief", RELIEF)
	mat.set_shader_parameter("paint", PAINT)
	mat.set_shader_parameter("boot_relief", BOOT_RELIEF)
	mat.set_shader_parameter("boot_paint", BOOT_PAINT)
	mat.set_shader_parameter("panel", r.glove_panel if r.glove_panel.a > 0.5 else r.glove.darkened(0.12))
	mat.set_shader_parameter("welt", r.glove_trim if r.glove_trim.a > 0.5 else r.glove.darkened(0.4))
	mat.set_shader_parameter("thread", Color("#1A1A1E") if r.glove.get_luminance() > 0.62 else Color("#E9E5DA"))
	# Fita da cor do córner; na luva da mesma cor, fita branca.
	var same := Vector3(r.corner.r - r.glove.r, r.corner.g - r.glove.g, r.corner.b - r.glove.b).length() < 0.45
	mat.set_shader_parameter("tape", (Color("#E4E1D8") if r.glove.get_luminance() < 0.6 else Color("#1B1C21")) if same else r.corner)
	mat.set_shader_parameter("boot", r.boxing_boot)
	mat.set_shader_parameter("trim", r.piping_color())
	mat.set_shader_parameter("laces", Color("#ECEAE0") if r.boxing_boot.get_luminance() < 0.4 else Color("#343947"))
	return body._instance(gear, mat)


func _boot(body: Human3D, s: int) -> void:
	var foot := Body3D.side_bone(s, Body3D.P_FOOT)
	var shin := Body3D.side_bone(s, Body3D.P_SHIN)
	var toe := Human3D.B_BALL + s
	var t := body.rests[foot]
	var k := Vector3(body.unit / 0.39, body.rest_len[foot] / 0.475, body.unit / 0.39)
	t.basis = t.basis.scaled_local(k)
	# Contraforte, peito do pé, biqueira e sola com a frente levantada.
	_shell(t, BOOT, foot, toe, [
		[-.24,.20,.01,.01],[-.215,.22,.15,.118],[-.145,.24,.22,.182],
		[.0,.255,.232,.21],[.16,.22,.205,.204],[.30,.175,.16,.193],
		[.49,.15,.132,.228],[.65,.132,.112,.23],[.79,.13,.10,.183],
		[.865,.124,.077,.113],[.903,.124,.015,.01]])
	_shell(t, SOLE, foot, toe, [
		[-.244,.068,.012,.018],[-.209,.047,.047,.143],[-.135,.045,.045,.202],
		[.035,.043,.043,.209],[.21,.056,.041,.193],[.37,.048,.043,.214],
		[.49,.043,.043,.235],[.665,.045,.045,.239],[.807,.058,.043,.195],
		[.887,.081,.045,.117],[.915,.103,.014,.01]])
	# O cano segue a inclinação da tíbia de cada modelo.
	var up := -body.rests[shin].basis.y
	var front := t.basis.y.slide(up).normalized()
	var shaft := Basis(front, up, front.cross(up)).scaled_local(Vector3.ONE * k.x)
	var ankle: Vector3 = body.rest_pos[shin] - up * float(body.rest_len[shin])
	_shell(Transform3D(shaft, ankle - up * k.x * .27), SHAFT, foot, shin, [
		[.12,.02,.162,.15],[.23,.02,.218,.214],[.35,.014,.222,.215],
		[.46,.003,.208,.2],[.56,0,.211,.198],[.795,-.01,.235,.226],
		[.816,-.01,.248,.234],[.895,-.012,.259,.242],[.925,-.012,.246,.233],
		[.922,-.012,.17,.158],[.85,-.012,.135,.13]])


static func _pieces() -> Array:
	if _shape.is_empty():
		var raw := FileAccess.get_file_as_bytes(SHAPE)
		var at := 6
		for i in raw.decode_u16(4):
			var rows := raw.decode_u16(at)
			var cols := raw.decode_u16(at + 2)
			var n := rows * cols * 11
			var v := PackedFloat32Array()
			v.resize(n)
			for k in n:
				v[k] = raw.decode_half(at + 4 + k * 2)
			_shape.append([rows, cols, v])
			at += 4 + n * 2
	return _shape


## Luva no osso da mão. Os dois lados usam a mesma forma, espelhada. No Equilibrado a grade pula uma linha e uma coluna.
func _glove(body: Human3D, s: int, size: float, strap: bool) -> void:
	var hand := Human3D.B_HAND + s
	var t := body.rests[hand]
	var b := t.basis.orthonormalized()
	var side := 1.0 if s == 0 else -1.0
	var step := 1 if Quality.of("corpo") >= Quality.HIGH else 2
	var list := _pieces()
	for piece: Array in [list[0], list[1], list[3 if strap else 2]]:
		var rows: int = piece[0]
		var cols: int = piece[1]
		var v: PackedFloat32Array = piece[2]
		var cuff: bool = piece != list[0] and piece != list[1]
		var ys := range(0, rows, 1 if cuff else step)
		if ys.back() != rows - 1:
			ys.append(rows - 1)
		var xs := range(0, cols, step)
		if xs.back() != cols - 1:
			xs.append(cols - 1)
		var first := points.size()
		for y: int in ys:
			for x: int in xs:
				var k := (y * cols + x) * 11
				var at := Vector3(v[k], v[k + 1], v[k + 2] * side)
				points.append(t.origin + b * (at * size))
				normals.append(b * Vector3(v[k + 3], v[k + 4], v[k + 5] * side))
				var along := b * Vector3(v[k + 6], v[k + 7], v[k + 8] * side)
				tangents.append_array(PackedFloat32Array([along.x, along.y, along.z, -side]))
				coords.append(Vector2(v[k + 9], v[k + 10]))
				tags.append(Vector2(GLOVE, at.y))
				var blend := 0.62 * (1.0 - smoothstep(-0.37, -0.04, at.y)) if cuff else 0.0
				bones.append_array(PackedInt32Array([hand, Human3D.B_FTW + s, 0, 0]))
				weights.append_array(PackedFloat32Array([1.0 - blend, blend, 0, 0]))
		var w := xs.size()
		for j in ys.size() - 1:
			for i in w - 1:
				var id := first + j * w + i
				if s == 0:
					indices.append_array(PackedInt32Array([id, id + 1, id + w, id + 1, id + w + 1, id + w]))
				else:
					indices.append_array(PackedInt32Array([id, id + w, id + 1, id + 1, id + w, id + w + 1]))


## Cada seção define avanço, deslocamento dorsal e dois raios. A normal
## acompanha a curva entre seções, inclusive no encontro com a sola.
func _shell(t: Transform3D, piece: int, bone: int, other: int, rows: Array) -> void:
	var first := points.size()
	for i in rows.size():
		var row: Array = rows[i]
		var y := float(row[0])
		var blend := 0.0
		match piece:
			BOOT, SOLE: blend = smoothstep(.34, .61, y)
			SHAFT: blend = smoothstep(.25, .58, y)
		for j in N + 1:
			var a := TAU * (float(j) / N - .5)
			var u := cos(a)
			var v := sin(a)
			if piece == SOLE or (piece == BOOT and u < 0.0):
				u = signf(u) * pow(absf(u), .46)
				v = signf(v) * pow(absf(v), .71)
			points.append(t * Vector3(row[1] + row[2] * u, y, row[3] * v))
			var band: Vector4 = BANDS[piece]
			coords.append(Vector2((4.5 + 1015.0 * j / N) / 1024.0, lerpf(band.x, band.y, clampf((y - band.z) / (band.w - band.z), 0.0, 1.0)) / 1024.0))
			tags.append(Vector2(piece, u))
			var around := (t.basis * Vector3(-sin(a), 0, cos(a))).normalized()
			tangents.append_array(PackedFloat32Array([around.x, around.y, around.z, -1]))
			bones.append_array(PackedInt32Array([bone, other, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0 - blend, blend, 0, 0]))
	for i in rows.size():
		var base := first + i * (N + 1)
		for j in N + 1:
			var id := base + j
			var across := points[base + (j + 1) % N] - points[base + (j + N - 1) % N]
			var along := points[id + (N + 1 if i < rows.size() - 1 else 0)] - points[id - (N + 1 if i > 0 else 0)]
			normals.append(along.cross(across).normalized())
			if j < N and i < rows.size() - 1:
				indices.append_array(PackedInt32Array([id,id+1,id+N+1,id+1,id+N+2,id+N+1]))


## Não desenhar triângulos inteiramente cobertos pelo cano ou pela luva.
## A transição fica dentro da peça, inclusive quando o punho dobra na queda.
static func lining(body: Human3D, arr: Array, gloves: bool) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var covered := PackedByteArray()
	covered.resize(v.size())
	var cuff := body.sole + body.unit * 1.06
	for i in v.size():
		if v[i].y < cuff:
			covered[i] = 1
		elif gloves:
			var inside := 0.0
			for q in range(i * 4, i * 4 + 4):
				var hand := bs[q] >= Human3D.B_HAND and bs[q] < Human3D.B_BALL
				var finger := bs[q] >= Human3D.B_FING and bs[q] < Human3D.B_EYE
				if hand or finger:
					inside += ws[q]
			if inside > .5:
				covered[i] = 1
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var count := 0
	for i in range(0, idx.size(), 3):
		if covered[idx[i]] and covered[idx[i + 1]] and covered[idx[i + 2]]:
			continue
		for k in 3:
			idx[count + k] = idx[i + k]
		count += 3
	idx.resize(count)
	arr[Mesh.ARRAY_INDEX] = idx
