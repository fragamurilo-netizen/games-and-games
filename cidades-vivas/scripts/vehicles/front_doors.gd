extends RefCounted
## Recorta os triângulos da própria carroceria e do vidro no primeiro embarque.
## Cada malha (inclusive uma já amassada) guarda seu recorte. Carros fechados
## continuam com a malha única e não precisam de nós nem materiais adicionais.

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


func _unmount(parts: VehicleBuilder.Parts) -> void:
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


func _split(parts: VehicleBuilder.Parts) -> Array:
	var hinge := parts.front_door_hinge
	var roof := parts.front_door_roof
	var meshes := [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	for si in closed.get_surface_count():
		var mat := closed.surface_get_material(si)
		var glass: bool = mat is ShaderMaterial and mat.shader == preload("res://assets/shaders/vehicle_glass.gdshader")
		# No vidro o recorte vai até a calha. Na chapa, para na cintura
		# para deixar as colunas, o painel e o teto presos à carroceria.
		var surface := CutSurface.new()
		surface.split(closed.surface_get_arrays(si), meshes, mat,
			roof.x - 0.018 if glass else hinge.x * 0.84,
			parts.front_door_sill, roof.y + 0.012 if glass else hinge.y + 0.014,
			parts.front_door_rear + 0.012, hinge.z)
	for i in 2:
		_line_panel(meshes[i + 1], parts, 1.0 if i == 0 else -1.0)
	_line_cabin(meshes[0], parts)
	return meshes


## Pela porta aberta dá para ver sob a linha das janelas. O assoalho, as
## soleiras e os assentos só entram na malha usada durante a animação.
func _line_cabin(mesh: ArrayMesh, parts: VehicleBuilder.Parts) -> void:
	if parts.seats.is_empty():
		return
	var h := parts.front_door_hinge
	var floor_y: float = parts.seats[0].p.y
	var length := h.z - parts.front_door_rear
	var mid := h.z - length * 0.5
	var batch := MeshBatch.new()
	var trim := Mats.painted(Color("24262c"), 0.85)
	var fabric := Mats.painted(Color("3b424b"), 0.93)
	var steel := Mats.painted(Color("676e73"), 0.47, 0.55)
	batch.box_at(Vector3(0, floor_y - 0.03, mid), Vector3(h.x * 1.9, 0.065, length + 0.12), trim)
	for side: float in [-1.0, 1.0]:
		var sill := Vector3(side * h.x * 0.88, parts.front_door_sill - 0.012, mid)
		batch.rbox(Transform3D(Basis.IDENTITY, sill), Vector3(h.x * 0.18, 0.094, length + 0.02), 0.02, trim)
		batch.box_at(sill + Vector3.UP * 0.049, Vector3(0.063, 0.006, length * 0.73), steel)
	# As bases seguem a posição e a altura definidas no modelo, inclusive no banco corrido.
	for st: Dictionary in parts.seats:
		var feet: Vector3 = st.p
		if absf(feet.z - parts.seats[0].p.z) > 0.12:
			continue
		var height: float = st.h
		batch.box_at(feet + Vector3(0, height * 0.39, 0), Vector3(0.4, height * 0.78, 0.38), trim)
		batch.rbox(Transform3D(Basis.IDENTITY, feet + Vector3(0, height - 0.044, 0.045)), Vector3(0.48, 0.105, 0.51), 0.044, fabric)
		batch.rbox(Transform3D(Basis(Vector3.RIGHT, -0.18), feet + Vector3(0, height + 0.21, -0.205)), Vector3(0.48, 0.52, 0.102), 0.04, fabric)
	batch.commit(mesh)


## Forração, apoio de braço e puxador visíveis pelo lado de dentro.
func _line_panel(mesh: ArrayMesh, parts: VehicleBuilder.Parts, side: float) -> void:
	var h := parts.front_door_hinge
	var length := h.z - parts.front_door_rear - 0.045
	var height := h.y - parts.front_door_sill - 0.022
	var center := Vector3(side * h.x * 0.88, h.y - height * 0.5 - 0.022, h.z - length * 0.5 - 0.018)
	var batch := MeshBatch.new()
	batch.rbox(Transform3D(Basis.IDENTITY, center), Vector3(0.076, height, length), 0.027, Mats.painted(Color("292b30"), 0.8))
	batch.rbox(Transform3D(Basis.IDENTITY, center + Vector3(-side * 0.063, 0, 0)), Vector3(0.082, 0.068, length * 0.64), 0.025, Mats.painted(Color("414349"), 0.68))
	batch.rbox(Transform3D(Basis.IDENTITY, center + Vector3(-side * 0.05, height * 0.25, length * 0.19)), Vector3(0.032, 0.028, 0.14), 0.012, Mats.painted(Color("babcc0"), 0.24, 0.75))
	batch.commit(mesh)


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

	func split(arrays: Array, meshes: Array, mat: Material, x: float, y0: float, y1: float, z0: float, z1: float) -> void:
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
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TANGENT] = null  # o Godot recalcula para a nova contagem de vértices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uv
		if not uv2.is_empty():
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = fixed
		_add(meshes[0], arrays, mat)
		_panel_mesh(meshes[1], left, mat)
		_panel_mesh(meshes[2], right, mat)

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
