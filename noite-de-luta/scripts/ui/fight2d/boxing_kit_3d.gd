extends RefCounted
## Calçados e luvas fechadas compartilham a pele do esqueleto. O pé flexiona
## na base dos dedos. A canela guia o cano, sem levar o solado junto.

const MATERIAL := preload("res://scripts/ui/fight2d/boxing_kit_3d.gdshader")
enum { BOOT, SOLE, SHAFT, MITT, THUMB, CUFF }
const N := 20
var points := PackedVector3Array()
var normals := PackedVector3Array()
var indices := PackedInt32Array()
var coords := PackedVector2Array()
var tags := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()


func fit(body: Human3D, r: Rig2D) -> ShaderMaterial:
	for side in 2:
		_boot(body, side)
		# Desde a 4.38 o pugilista também entra de luva calçada.
		_glove(body, side, clampf(r.hand_size, 0.95, 1.13))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = points
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = indices
	arr[Mesh.ARRAY_TEX_UV] = coords
	arr[Mesh.ARRAY_TEX_UV2] = tags
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	var gear := ArrayMesh.new()
	gear.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = MATERIAL
	mat.set_shader_parameter("leather", r.glove)
	mat.set_shader_parameter("corner", r.corner)
	mat.set_shader_parameter("boot", r.boxing_boot)
	mat.set_shader_parameter("trim", r.piping_color())
	mat.set_shader_parameter("laces", Color("#ECEAE0") if r.boxing_boot.get_luminance() < 0.4 else Color("#343947"))
	body._instance(gear, mat).name = "Boxe"
	return mat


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


func _glove(body: Human3D, s: int, size: float) -> void:
	var hand := Human3D.B_HAND + s
	var t := body.rests[hand]
	t.basis = t.basis.scaled_local(Vector3.ONE * size)
	# O arco do dorso se fecha sobre os nós e retorna por baixo dos dedos.
	_shell(t, MITT, hand, hand, [
		[-.075,.03,.166,.18],[.0,.04,.191,.221],[.12,.062,.209,.266],
		[.235,.054,.249,.291],[.357,.035,.283,.31],[.462,.023,.28,.301],
		[.55,.021,.242,.273],[.618,.02,.177,.201],[.66,.018,.082,.101],[.67,.02,.005,.008]])
	var sign_s := 1.0 if s == 0 else -1.0
	var thumb := t.translated_local(Vector3(-.132,.0,.176 * sign_s))
	thumb.basis *= Basis(Vector3.RIGHT, -.15 * sign_s) * Basis(Vector3.BACK, .26)
	_shell(thumb, THUMB, hand, hand, [
		[.005,0,.045,.038],[.089,0,.106,.111],[.22,0,.119,.128],
		[.322,0,.109,.112],[.41,.025,.077,.082],[.446,.03,.01,.009]])
	_shell(t, CUFF, hand, Human3D.B_FTW + s, [
		[-.368,0,.178,.181],[-.355,0,.222,.232],[-.319,0,.225,.237],
		[-.285,0,.232,.244],[-.09,0,.224,.246],[-.065,0,.216,.237],
		[-.018,0,.224,.237],[.025,0,.202,.201]])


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
			CUFF: blend = .62 * (1.0 - smoothstep(-.37, -.04, y))
		for j in N + 1:
			var a := TAU * (float(j) / N - .5)
			var u := cos(a)
			var v := sin(a)
			if piece == SOLE or (piece == BOOT and u < 0.0):
				u = signf(u) * pow(absf(u), .46)
				v = signf(v) * pow(absf(v), .71)
			points.append(t * Vector3(row[1] + row[2] * u, y, row[3] * v))
			coords.append(Vector2(a, y))
			tags.append(Vector2(piece, u))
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
