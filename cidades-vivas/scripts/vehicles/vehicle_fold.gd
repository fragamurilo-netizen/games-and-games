class_name VehicleFold
extends RefCounted
## Junta as peças opacas de cada malha de veículo numa superfície só, com um material único
## (assets/shaders/vehicle.gdshader). O VehicleBuilder monta cada parte com o seu material (pneu,
## aro, cromado, plástico, lataria, farol), o que dava ~57 chamadas de desenho por carro (mais as
## da sombra). Dobrado, o carro fica com uma por malha (mais o vidro): a cor de cada parte vai na
## cor do vértice, aspereza e metal no UV, verniz e brilho próprio no UV2. Freio e farol de cada
## carro continuam acendendo sozinhos, por parâmetro de instância (Parts.set_lights).
## Vidro, sirene e o que tiver textura ou transparência ficam como estavam.
## Roda no molde do VehicleCache, uma vez por modelo; as cópias herdam a malha pronta.

# O molde tem uma única cor sentinela. O canal de granulado também informa
# se o vértice deve usar a cor da instância (0,25 com granulado ou 0,75 sem).
const PAINT_META := "vf_pintura"
const MARK := Color(0.137, 0.871, 0.412)
const WHEEL_LOD := "vf_roda_distante" ## geometria simplificada no molde original
const LIGHTS_META := "vf_luzes"       ## malha dobrada que tem farol ou lanterna
static var _done := SharedCache.new()  ## id da malha original -> malha dobrada (rodas são divididas)
static var _mats := SharedCache.new()  ## duas faces? -> material
static var stats := {"malhas": 0, "superficies_antes": 0, "superficies_depois": 0}
static var _count := Mutex.new()
static var enabled := true             ## desligado, o molde fica como o VehicleBuilder montou (banco de prova)


static func material(two_sided := false) -> ShaderMaterial:
	return _mats.fetch(two_sided, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/vehicle_two_sided.gdshader" if two_sided else "res://assets/shaders/vehicle.gdshader")
		var paint := Mats.car_paint() as StandardMaterial3D
		m.set_shader_parameter("flakes", paint.roughness_texture)
		m.set_shader_parameter("flake_scale", paint.uv1_scale.x)
		return m)


static func is_folded(mat: Material) -> bool:
	return mat != null and mat in _mats.values()


## Dobra todas as malhas do visual (menos as que têm material_override, como a sirene).
static func fold_tree(root: Node, head: Material, brake: Material) -> void:
	if not enabled:
		return
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.material_override == null and mi.mesh is ArrayMesh:
			mi.mesh = fold_mesh(mi.mesh as ArrayMesh, head, brake)
	for c in root.get_children():
		fold_tree(c, head, brake)


## Nós com farol ou lanterna dobrados (recebem o liga/desliga por instância).
static func light_nodes(root: Node, out: Array = []) -> Array:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh and mi.mesh.has_meta(LIGHTS_META):
			out.append(mi)
	for c in root.get_children():
		light_nodes(c, out)
	return out


static func fold_mesh(mesh: ArrayMesh, head: Material, brake: Material) -> ArrayMesh:
	var key := mesh.get_instance_id()
	var known: ArrayMesh = _done.read(key)
	if known:
		return known
	var buckets: Array = [_bucket(), _bucket()]
	var keep: Array = []    # [arrays, material, nome]
	var lights := false
	for si in mesh.get_surface_count():
		var mat := mesh.surface_get_material(si)
		var arrays := MeshBatch.arrays_of(mesh, si)
		var spec := _spec(mat, head, brake)
		if spec.is_empty() or mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES or arrays[Mesh.ARRAY_INDEX] == null:
			keep.append([arrays, mat, mesh.surface_get_name(si)])
			continue
		if float(spec["e"]) < 0.0:
			lights = true
		_append(buckets[1 if spec["two"] else 0], arrays, spec)
	var out := ArrayMesh.new()
	var folded := 0
	for i in 2:
		var b: Dictionary = buckets[i]
		if (b["i"] as PackedInt32Array).is_empty():
			continue
		var near_indices: PackedInt32Array = b["i"]
		var lods := {}
		if i == 0 and mesh.has_meta(WHEEL_LOD):
			# O nível de detalhe é escolhido pelo tamanho projetado na tela.
			# Um único conjunto de vértices serve aos dois mapas de índices.
			var far_mesh: ArrayMesh = mesh.get_meta(WHEEL_LOD)
			b["i"] = PackedInt32Array()
			for si in far_mesh.get_surface_count():
				var spec := _spec(far_mesh.surface_get_material(si), head, brake)
				_append(b, MeshBatch.arrays_of(far_mesh, si), spec)
			lods[0.025] = b["i"]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b["v"]
		arr[Mesh.ARRAY_NORMAL] = b["n"]
		arr[Mesh.ARRAY_COLOR] = b["c"]
		arr[Mesh.ARRAY_TEX_UV] = b["uv"]
		arr[Mesh.ARRAY_TEX_UV2] = b["uv2"]
		arr[Mesh.ARRAY_INDEX] = near_indices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
		out.surface_set_material(out.get_surface_count() - 1, material(i == 1))
		folded += 1
	if folded == 0:
		return _done.store(key, mesh)
	for k: Array in keep:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, k[0])
		out.surface_set_material(out.get_surface_count() - 1, k[1])
		out.surface_set_name(out.get_surface_count() - 1, k[2])
	out.set_meta(PAINT_META, buckets[0].paint or buckets[1].paint)
	if lights:
		out.set_meta(LIGHTS_META, true)
	_count.lock()
	stats["malhas"] += 1
	stats["superficies_antes"] += mesh.get_surface_count()
	stats["superficies_depois"] += out.get_surface_count()
	_count.unlock()
	return _done.store(key, out)


static func clear() -> void:
	_done.clear()


static func _bucket() -> Dictionary:
	return {"paint": false, "v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
		"uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}


static func _append(b: Dictionary, arrays: Array, spec: Dictionary) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
	var cols: Variant = arrays[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var base: int = (b["v"] as PackedVector3Array).size()
	var albedo: Color = spec["albedo"]
	var lin := albedo.srgb_to_linear()
	var use_vc: bool = spec["vc"] and cols is PackedColorArray and (cols as PackedColorArray).size() == verts.size()
	var vc_srgb: bool = spec["vc_srgb"]
	var alpha := 0.0 if spec["flake"] else 1.0
	var uv := Vector2(spec["rough"], spec["metal"])
	var uv2 := Vector2(spec["cc"], spec["e"])
	var bv: PackedVector3Array = b["v"]
	var bn: PackedVector3Array = b["n"]
	var bc: PackedColorArray = b["c"]
	var bu: PackedVector2Array = b["uv"]
	var bu2: PackedVector2Array = b["uv2"]
	bv.append_array(verts)
	if normals is PackedVector3Array and (normals as PackedVector3Array).size() == verts.size():
		bn.append_array(normals)
	else:
		for k in verts.size():
			bn.append(Vector3.UP)
	var pc: PackedColorArray = cols if use_vc else PackedColorArray()
	var paint := false
	for k in verts.size():
		var c := albedo
		if use_vc:
			var v := pc[k]
			var vl := v.srgb_to_linear() if vc_srgb else v
			c = Color(lin.r * vl.r, lin.g * vl.g, lin.b * vl.b).linear_to_srgb()
		c.a = alpha
		if absf(c.r - MARK.r) < 0.004 and absf(c.g - MARK.g) < 0.004 and absf(c.b - MARK.b) < 0.004:
			c.a = 0.25 if alpha < 0.5 else 0.75
			paint = true
		bc.append(c)
		bu.append(uv)
		bu2.append(uv2)
	var bi: PackedInt32Array = b["i"]
	for k in idx.size():
		bi.append(idx[k] + base)
	if paint:
		b["paint"] = true
	b["v"] = bv
	b["n"] = bn
	b["c"] = bc
	b["uv"] = bu
	b["uv2"] = bu2
	b["i"] = bi


## O que o material vira dentro da superfície dobrada; vazio = não dá para dobrar (fica como está).
static func _spec(mat: Material, head: Material, brake: Material) -> Dictionary:
	if not mat is StandardMaterial3D:
		return {}
	var m := mat as StandardMaterial3D
	var paint := mat == Mats.car_paint()
	var lamp := VehicleBuilder.lamp_code(mat)
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return {}
	if m.cull_mode == BaseMaterial3D.CULL_FRONT or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return {}
	if m.next_pass != null or m.render_priority != 0 or m.no_depth_test or m.grow:
		return {}
	if m.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY:
		return {}
	for f: int in [BaseMaterial3D.FEATURE_NORMAL_MAPPING, BaseMaterial3D.FEATURE_RIM, BaseMaterial3D.FEATURE_ANISOTROPY,
			BaseMaterial3D.FEATURE_AMBIENT_OCCLUSION, BaseMaterial3D.FEATURE_HEIGHT_MAPPING,
			BaseMaterial3D.FEATURE_SUBSURFACE_SCATTERING, BaseMaterial3D.FEATURE_SUBSURFACE_TRANSMITTANCE,
			BaseMaterial3D.FEATURE_BACKLIGHT, BaseMaterial3D.FEATURE_REFRACTION, BaseMaterial3D.FEATURE_DETAIL]:
		if m.get_feature(f):
			return {}
	if not paint:
		if m.albedo_texture or m.roughness_texture or m.metallic_texture or m.emission_texture or m.uv1_triplanar:
			return {}
	var e := 0.0
	if lamp < 0.0:
		e = lamp
	elif m.emission_enabled:
		if mat == head:
			e = -1.0
		elif mat == brake:
			e = -2.0
		else:
			var ec := m.emission
			var ac := m.albedo_color
			if absf(ec.r - ac.r) > 0.01 or absf(ec.g - ac.g) > 0.01 or absf(ec.b - ac.b) > 0.01 or m.emission_energy_multiplier <= 0.0:
				return {}
			e = m.emission_energy_multiplier
	return {
		"albedo": Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b),
		"vc": m.vertex_color_use_as_albedo,
		"vc_srgb": m.vertex_color_is_srgb,
		"rough": m.roughness,
		"metal": m.metallic,
		"cc": m.clearcoat if m.clearcoat_enabled else 0.0,
		"e": e,
		"flake": paint,
		"two": m.cull_mode == BaseMaterial3D.CULL_DISABLED,
	}
