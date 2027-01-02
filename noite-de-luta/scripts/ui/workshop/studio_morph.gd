class_name StudioMorph
extends RefCounted
## Leva o atleta do criador de um corpo ao outro sem refazer a malha: as peças do corpo novo guardam a forma do anterior
## como mistura, e os ossos, os fios e o cabelo comprido saem de onde estavam. Uma régua inteira anda assim: o palco monta
## a ponta dela uma vez e `step` põe o corpo em qualquer ponto do caminho, no mesmo quadro em que o dedo passou.
##
## `record`, `between` e `weave` rodam na tarefa que montou o corpo; `step`, na linha principal.

const WAS := "antes"

var _shown: Array[MeshInstance3D] = []
var _ways := PackedInt32Array()
var _body: Human3D
var _model: Node3D
var _from: Array[Transform3D] = []
var _to: Array[Transform3D] = []
var _tall := Vector2.ONE
var _unit := Vector2.ONE
## Coque, rabo e tranças: peças soltas, que acompanham a cabeça.
var _loose: Array = []
var _home := Transform3D.IDENTITY
var at := 1.0
var _instead := {}


## A malha de mistura que está em `mi` entrou no lugar da `old`.
func stands_for(mi: MeshInstance3D, old: Mesh) -> bool:
	return _instead.get(mi) == old


## O que é preciso lembrar de um corpo pronto: as malhas, onde cada osso ficou, o tamanho e a cabeça dos fios.
static func record(model: Node3D) -> Dictionary:
	var b: Human3D = model.get_meta("body")
	return {"malhas": b.kept.map(func(it: Array) -> Array: return it[1]), "ossos": _bones(b), "base": b.rests, "altura": model.scale.y, "unidade": b.unit,
		"fios": b.strands.page if b.strands != null else PackedByteArray()}


## As poses de cada osso no espaço do corpo.
static func _bones(b: Human3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in b.skel.get_bone_count():
		var up := b.skel.get_bone_parent(i)
		var own := b.skel.get_bone_pose(i)
		out.append(out[up] * own if up >= 0 else own)
	return out


## O corpo que está no palco no meio do caminho entre dois.
static func between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	if is_equal_approx(t, 1.0) or a.is_empty():
		return b
	if is_zero_approx(t):
		return a
	var out := b.duplicate()
	out.malhas = []
	for i in (b.malhas as Array).size():
		var mid: Array = (b.malhas[i] as Array).duplicate()
		for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
			mid[kind] = _mixed(a.malhas[i][kind], b.malhas[i][kind], t)
		out.malhas.append(mid)
	out.ossos = []
	out.base = []
	for i in (b.ossos as Array).size():
		out.ossos.append(_mix(a.ossos[i], b.ossos[i], t))
		out.base.append(_mix(a.base[i], b.base[i], t))
	out.altura = lerpf(a.altura, b.altura, t)
	out.unidade = lerpf(a.unidade, b.unidade, t)
	if (a.fios as PackedByteArray).size() == (b.fios as PackedByteArray).size():
		var x: PackedFloat32Array = a.fios.to_float32_array()
		var y: PackedFloat32Array = b.fios.to_float32_array()
		for i in x.size():
			y[i] = lerpf(x[i], y[i], t)
		out.fios = y.to_byte_array()
	return out


static func _mixed(a: PackedVector3Array, b: PackedVector3Array, t: float) -> PackedVector3Array:
	var out := b.duplicate()
	for i in out.size():
		out[i] = a[i].lerp(b[i], t)
	return out


static func _mix(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x, t), a.basis.y.lerp(b.basis.y, t), a.basis.z.lerp(b.basis.z, t)), a.origin.lerp(b.origin, t))


## Dá para ir de um ao outro? Outro corte, outra luva ou outro penteado mudam as malhas, e aí a troca é direta.
static func fits(was: Dictionary, now: Dictionary) -> bool:
	if was.is_empty() or (was.malhas as Array).size() != (now.malhas as Array).size() or (was.ossos as Array).size() != (now.ossos as Array).size():
		return false
	for i in (now.malhas as Array).size():
		if (was.malhas[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != (now.malhas[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			return false
	return true


static func weave(was: Dictionary, now: Dictionary, model: Node3D) -> StudioMorph:
	if not fits(was, now):
		return null
	var b: Human3D = model.get_meta("body")
	var m := StudioMorph.new()
	m._body = b
	m._model = model
	for mi: MeshInstance3D in b._skinned:
		var mine := range(b.kept.size()).filter(func(i: int) -> bool: return b.kept[i][0] == mi.mesh)
		if mine.is_empty():
			continue
		var old := mi.mesh as ArrayMesh
		var fresh := ArrayMesh.new()
		# As expressões do rosto são diferenças somadas à base; nas outras malhas a mistura vai de uma forma à outra.
		var added := old.get_blend_shape_count() > 0
		fresh.blend_shape_mode = old.blend_shape_mode if added else Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for k in old.get_blend_shape_count():
			fresh.add_blend_shape(old.get_blend_shape_name(k))
		fresh.add_blend_shape(WAS)
		for n in mine.size():
			var here: Array = b.kept[mine[n]][1]
			var there: Array = was.malhas[mine[n]]
			var spot: PackedVector3Array = there[Mesh.ARRAY_VERTEX]
			if added:
				var own: PackedVector3Array = here[Mesh.ARRAY_VERTEX]
				spot = spot.duplicate()
				for v in spot.size():
					spot[v] -= own[v]
			fresh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, here, (b.kept[mine[n]][2] as Array) + [[spot, there[Mesh.ARRAY_NORMAL], null]], {}, Human3D.FMT)
			fresh.surface_set_material(n, old.surface_get_material(n))
		fresh.custom_aabb = old.custom_aabb
		m._instead[mi] = old
		mi.mesh = fresh
		m._shown.append(mi)
		m._ways.append(fresh.get_blend_shape_count() - 1)
	# A pose antiga, levada às juntas do corpo novo.
	var start: Array[Transform3D] = []
	for i in b.skel.get_bone_count():
		var up := b.skel.get_bone_parent(i)
		start.append((was.ossos[i] as Transform3D) * (was.base[i] as Transform3D).affine_inverse() * b.rests[i])
		m._from.append(start[up].affine_inverse() * start[i] if up >= 0 else start[i])
		m._to.append(b.skel.get_bone_pose(i))
	m._tall = Vector2(was.altura, model.scale.y)
	m._unit = Vector2(was.unidade, b.unit)
	m._home = now.ossos[Body3D.B_HEAD]
	for piece in model.get_children():
		if piece is MeshInstance3D:
			m._loose.append([piece, (piece as MeshInstance3D).transform])
	if b.strands != null:
		b.strands.remember(was.fios)
	return m


## `t` de 0 (o corpo de antes) a 1 (o novo). Um pouco além das pontas a forma segue na mesma direção.
func step(t: float) -> void:
	at = t
	if not is_instance_valid(_model):
		return
	for i in _shown.size():
		_shown[i].set_blend_shape_value(_ways[i], 1.0 - t)
	for i in _to.size():
		_body.skel.set_bone_pose(i, _mix(_from[i], _to[i], t))
	var head := _now(Body3D.B_HEAD)
	if _body.strands != null:
		_body.strands.seat(head * _body.rests[Body3D.B_HEAD].affine_inverse(), _now(Human3D.B_NECK) * _body.rests[Human3D.B_NECK].affine_inverse())
		_body.strands.blend(1.0 - t)
	var shift := head * _home.affine_inverse()
	for it: Array in _loose:
		(it[0] as MeshInstance3D).transform = shift * (it[1] as Transform3D)
	_model.scale = Vector3.ONE * lerpf(_tall.x, _tall.y, t)


func _now(bone: int) -> Transform3D:
	var up := _body.skel.get_bone_parent(bone)
	var own := _body.skel.get_bone_pose(bone)
	return _now(up) * own if up >= 0 else own


## Onde a cabeça está agora, em decímetros do molde, e quanto vale um deles.
func head() -> Vector3:
	return _now(Body3D.B_HEAD).origin / maxf(0.01, unit())


func unit() -> float:
	return lerpf(_unit.x, _unit.y, at)
