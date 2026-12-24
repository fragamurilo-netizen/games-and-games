extends RefCounted
## Recorta os triângulos da própria carroceria e do vidro no primeiro embarque.
## Cada malha (inclusive uma já amassada) guarda seu recorte. Carros fechados
## continuam com a malha única e não precisam de nós nem materiais adicionais.
## O forro é do CabinBuilder e gira junto com a porta.

const CACHE := &"front_door_panels"
const OPEN_ANGLE := deg_to_rad(67.0)

var closed: ArrayMesh
var panels: Array[MeshInstance3D] = []
var opening := Vector2.ZERO
var decals := {}  # letreiros de serviço fixados na porta


## Retorna true ao voltar à malha fechada.
func move(parts: VehicleBuilder.Parts, side: float, amount: float) -> bool:
	if not closed:
		_mount(parts)
	var index := 0 if side > 0.0 else 1
	opening[index] = amount
	var hinge := parts.front_door_hinge
	hinge.x *= side
	var turn := Basis(Vector3.UP, -side * OPEN_ANGLE * amount)
	var xf := Transform3D(turn, hinge - turn * hinge)
	panels[index].transform = xf
	if index < parts.door_cards.size():
		(parts.door_cards[index] as Node3D).transform = xf
	# O retrovisor continua sendo uma peça destacável por colisão.
	for piece: Node3D in parts.loose.get("esquerda" if side > 0.0 else "direita", []):
		if is_instance_valid(piece):
			piece.transform = xf
	for decal: Label3D in decals:
		var rest: Transform3D = decals[decal]
		if rest.origin.x * side > 0.0:
			decal.transform = xf * rest
	if opening != Vector2.ZERO:
		return false
	_unmount(parts)
	return true


## A oficina e as batidas deformam a malha inteira. Mantém o ângulo de
## cada dobradiça ao substituir a lataria no meio do embarque.
func replace_body(parts: VehicleBuilder.Parts, mesh: ArrayMesh) -> void:
	_unmount(parts)
	parts.body.mesh = mesh
	_mount(parts)
	move(parts, 1.0, opening.x)
	move(parts, -1.0, opening.y)


## Com a porta aberta o interior aparece de bem mais longe do que pelo vidro.
func _show_cabin(parts: VehicleBuilder.Parts, far: float) -> void:
	for n in parts.root.get_children():
		if not n.has_meta(&"cabine"):
			continue
		for g: Node in [n] + n.find_children("*", "MeshInstance3D", true, false):
			if g is MeshInstance3D:
				if n.name == &"interior_longe":
					(g as MeshInstance3D).visibility_range_begin = far
				else:
					(g as MeshInstance3D).visibility_range_end = far


## Estoura o vidro da porta: a malha inteira passa a não ter aquele vidro, e continua assim depois de
## fechar. Devolve a moldura {"at", "size"} no espaço da carroceria, ou {} se a porta não tem vidro.
func break_glass(parts: VehicleBuilder.Parts, side: float) -> Dictionary:
	if not closed:
		_mount(parts)
	var index := 0 if side > 0.0 else 1
	var cut: Array = closed.get_meta(CACHE)
	var box := AABB()
	var whole := ArrayMesh.new()
	for si in closed.get_surface_count():
		var mat := closed.surface_get_material(si)
		var arrays := closed.surface_get_arrays(si)
		if _is_glass(mat):
			var surface := CutSurface.new()
			_cut(surface, arrays, parts, true)
			var gone := surface.left if index == 0 else surface.right
			for i in gone:
				box = AABB(surface.vertices[i], Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(surface.vertices[i])
			var kept := surface.fixed.duplicate()
			kept.append_array(surface.right if index == 0 else surface.left)
			arrays = surface.packed(arrays, kept)
			if kept.is_empty():
				continue
		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		whole.surface_set_material(whole.get_surface_count() - 1, mat)
	if box.size.length() < 0.2:
		return {}
	var panel := ArrayMesh.new()
	var old: ArrayMesh = cut[index + 1]
	for si in old.get_surface_count():
		if not _is_glass(old.surface_get_material(si)):
			panel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, old.surface_get_arrays(si))
			panel.surface_set_material(panel.get_surface_count() - 1, old.surface_get_material(si))
	var next := cut.duplicate()
	next[index + 1] = panel
	whole.set_meta(CACHE, next)
	closed = whole
	panels[index].mesh = panel
	return {"at": box.get_center(), "size": Vector2(box.size.z, box.size.y)}


func _unmount(parts: VehicleBuilder.Parts) -> void:
	_show_cabin(parts, CabinBuilder.NEAR)
	parts.body.mesh = closed
	for panel in panels:
		panel.free()
	panels.clear()
	closed = null


func _mount(parts: VehicleBuilder.Parts) -> void:
	closed = parts.body.mesh
	if decals.is_empty():
		for child in parts.root.get_children():
			if child is Label3D and absf(child.position.x) > parts.front_door_hinge.x * 0.7:
				if child.position.z > parts.front_door_rear and child.position.z < parts.front_door_hinge.z:
					decals[child] = child.transform
	if not closed.has_meta(CACHE):
		closed.set_meta(CACHE, _split(parts))
	_show_cabin(parts, 90.0)
	var meshes: Array = closed.get_meta(CACHE)
	parts.body.mesh = meshes[0]
	for i in 2:
		var panel := MeshInstance3D.new()
		panel.name = "porta_esquerda" if i == 0 else "porta_direita"
		panel.mesh = meshes[i + 1]
		for key in [&"body_tint", &"dirt"]:
			var value: Variant = parts.body.get_instance_shader_parameter(key)
			if value != null:
				panel.set_instance_shader_parameter(key, value)
		parts.body.add_child(panel)
		panels.append(panel)


static func _is_glass(mat: Material) -> bool:
	return mat is ShaderMaterial and mat.shader == preload("res://assets/shaders/vehicle_glass.gdshader")


func _split(parts: VehicleBuilder.Parts) -> Array:
	var meshes := [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	for si in closed.get_surface_count():
		var mat := closed.surface_get_material(si)
		var arrays := closed.surface_get_arrays(si)
		var surface := CutSurface.new()
		_cut(surface, arrays, parts, _is_glass(mat))
		surface.emit(arrays, meshes, mat)
	return meshes


## No vidro o recorte vai até a calha. Na chapa, para na cintura para deixar as colunas, o painel e
## o teto presos à carroceria.
static func _cut(surface: CutSurface, arrays: Array, parts: VehicleBuilder.Parts, glass: bool) -> void:
	var hinge := parts.front_door_hinge
	var roof := parts.front_door_roof
	surface.split(arrays, roof.x - 0.018 if glass else hinge.x * 0.84,
		parts.front_door_sill, roof.y + 0.012 if glass else hinge.y + 0.014,
		parts.front_door_rear + 0.012, hinge.z)


## Divide só os triângulos de fronteira e interpola os atributos no corte.
## Os dois lados da costura usam exatamente os mesmos vértices.
class CutSurface:
	var vertices: PackedVector3Array
	var normals: PackedVector3Array
	var colors: PackedColorArray
	var uv: PackedVector2Array
	var uv2: PackedVector2Array
	var fixed := PackedInt32Array()
	var left := PackedInt32Array()
	var right := PackedInt32Array()

	func split(arrays: Array, x: float, y0: float, y1: float, z0: float, z1: float) -> void:
		vertices = arrays[Mesh.ARRAY_VERTEX]
		normals = arrays[Mesh.ARRAY_NORMAL]
		colors = arrays[Mesh.ARRAY_COLOR]
		uv = arrays[Mesh.ARRAY_TEX_UV]
		if arrays[Mesh.ARRAY_TEX_UV2] != null:
			uv2 = arrays[Mesh.ARRAY_TEX_UV2]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var planes := [Plane(Vector3.RIGHT, x), Plane(Vector3.UP, y0), Plane(Vector3.DOWN, -y1),
			Plane(Vector3.BACK, z0), Plane(Vector3.FORWARD, -z1)]
		for k in range(0, indices.size(), 3):
			var a := indices[k]
			var b := indices[k + 1]
			var c := indices[k + 2]
			var va := vertices[a]
			var vb := vertices[b]
			var vc := vertices[c]
			if (va.z < z0 and vb.z < z0 and vc.z < z0) or (va.z > z1 and vb.z > z1 and vc.z > z1) \
					or (absf(va.x) < x and absf(vb.x) < x and absf(vc.x) < x) \
					or (va.y > y1 and vb.y > y1 and vc.y > y1) or (va.y < y0 and vb.y < y0 and vc.y < y0):
				fixed.append(a)
				fixed.append(b)
				fixed.append(c)
				continue
			var positive := va.x + vb.x + vc.x > 0.0
			if (absf(va.x) >= x and absf(vb.x) >= x and absf(vc.x) >= x) \
					and (va.y >= y0 and vb.y >= y0 and vc.y >= y0 and va.y <= y1 and vb.y <= y1 and vc.y <= y1) \
					and (va.z >= z0 and vb.z >= z0 and vc.z >= z0 and va.z <= z1 and vb.z <= z1 and vc.z <= z1):
				var panel := left if positive else right
				panel.append(a)
				panel.append(b)
				panel.append(c)
				continue
			planes[0] = Plane(Vector3.RIGHT if positive else Vector3.LEFT, x)
			var poly := PackedInt32Array([a, b, c])
			for plane: Plane in planes:
				poly = _clip(poly, plane)
				if poly.is_empty():
					break
			_emit(poly, left if positive else right)

	func emit(arrays: Array, meshes: Array, mat: Material) -> void:
		_add(meshes[0], packed(arrays, fixed), mat)
		_panel_mesh(meshes[1], left, mat)
		_panel_mesh(meshes[2], right, mat)

	## Os atributos já cortados com estes índices, no lugar dos originais.
	func packed(arrays: Array, idx: PackedInt32Array) -> Array:
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TANGENT] = null  # o Godot recalcula para a nova contagem de vértices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uv
		if not uv2.is_empty():
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = idx
		return arrays

	func _clip(poly: PackedInt32Array, plane: Plane) -> PackedInt32Array:
		var inside := PackedInt32Array()
		var outside := PackedInt32Array()
		var has_outside := false
		var a := poly[-1]
		var d := plane.distance_to(vertices[a])
		for b in poly:
			var e := plane.distance_to(vertices[b])
			if d * e < 0.0:
				var t := d / (d - e)
				inside.append(vertices.size())
				outside.append(vertices.size())
				vertices.append(vertices[a].lerp(vertices[b], t))
				normals.append(normals[a].lerp(normals[b], t).normalized())
				colors.append(colors[a].lerp(colors[b], t))
				uv.append(uv[a].lerp(uv[b], t))
				if not uv2.is_empty():
					uv2.append(uv2[a].lerp(uv2[b], t))
			if e >= 0.0:
				inside.append(b)
			else:
				has_outside = true
			if e <= 0.0:
				outside.append(b)
			a = b
			d = e
		if has_outside:
			_emit(outside, fixed)
		return inside

	func _emit(poly: PackedInt32Array, out: PackedInt32Array) -> void:
		for i in range(2, poly.size()):
			out.append(poly[0])
			out.append(poly[i - 1])
			out.append(poly[i])

	func _panel_mesh(mesh: ArrayMesh, idx: PackedInt32Array, mat: Material) -> void:
		if idx.is_empty():
			return
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		out[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		out[Mesh.ARRAY_COLOR] = PackedColorArray()
		out[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
		if not uv2.is_empty():
			out[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
		var remap := {}
		for k in idx.size():
			var i := idx[k]
			if not remap.has(i):
				remap[i] = remap.size()
				out[Mesh.ARRAY_VERTEX].append(vertices[i])
				out[Mesh.ARRAY_NORMAL].append(normals[i])
				out[Mesh.ARRAY_COLOR].append(colors[i])
				out[Mesh.ARRAY_TEX_UV].append(uv[i])
				if not uv2.is_empty():
					out[Mesh.ARRAY_TEX_UV2].append(uv2[i])
			idx[k] = remap[i]
		out[Mesh.ARRAY_INDEX] = idx
		_add(mesh, out, mat)

	func _add(mesh: ArrayMesh, arrays: Array, mat: Material) -> void:
		if arrays[Mesh.ARRAY_INDEX].is_empty():
			return
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
