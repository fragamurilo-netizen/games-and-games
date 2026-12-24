extends Node
## godot --headless --path . -- --tool=acabamento_veiculos_test
## Confere os índices realmente entregues ao renderizador e o alcance dos faróis.

var _fails := 0
var _wheels := {}
var _near := 0
var _far := 0


func _check(ok: bool, info: String) -> void:
	if not ok:
		_fails += 1
		printerr(info)


func _check_wheel(mesh: ArrayMesh, id: String) -> void:
	if _wheels.has(mesh):
		return
	_wheels[mesh] = true
	_check(mesh.get_surface_count() == 1, id + " duplicou a chamada de desenho da roda")
	var surface := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var lods: Array = surface.get("lods", [])
	_check(lods.size() == 1, id + " roda sem LOD")
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_near += indices.size() / 3
	# O servidor empacota índices em 16 ou 32 bits conforme a malha.
	var index_size: int = surface.index_data.size() / indices.size()
	for lod: Dictionary in lods:
		var data: PackedByteArray = lod.index_data
		var count := data.size() / index_size
		_check(count > 0 and count * 4 < indices.size(), id + " redução insuficiente da roda")
		_far += count / 3
		var bounds := AABB()
		for n in count:
			var i := data.decode_u16(n * 2) if index_size == 2 else data.decode_u32(n * 4)
			if i >= verts.size():
				_check(false, id + " índice inválido no LOD")
				return
			bounds = bounds.expand(verts[i])
		var full := mesh.get_aabb()
		_check(absf(full.size.y - bounds.size.y) < 0.005 and absf(full.size.z - bounds.size.z) < 0.005, id + " diâmetro muda ao afastar")


func _check_sedan(mesh: ArrayMesh, def: Dictionary) -> void:
	# Entre os eixos do sedã, só as maçanetas cromadas chegam à borda
	# da porta. Confere o vão real na malha após a montagem.
	var first := INF
	var last := -INF
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var finish: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in verts.size():
		if verts[i].x < def.larg * 0.43 or absf(verts[i].z) >= def.entre_eixos * 0.5:
			continue
		if finish[i].y > 0.9 and finish[i].x < 0.2:
			first = minf(first, verts[i].z)
			last = maxf(last, verts[i].z)
	_check(last - first > 0.8 and first < -0.5, str(def.id) + " maçanetas sobre a mesma porta")


func _ready() -> void:
	var count := 0
	for def: Dictionary in DB.vehicles.values():
		if def.get("classe") != "carro" or def.has("carroceria_base"):
			continue
		var id := String(def.id)
		var p := VehicleCache.build(def, Color.WHITE)
		var other := VehicleCache.build(def, Color.BLACK)
		_check(p.body.mesh == other.body.mesh, id + " carroceria duplicada para outra cor")
		_check(p.light_nodes.size() >= 4 or def.get("cockpit", false), id + " faltam faróis ou lanternas")
		if def.get("perfil") == "sedan" and def.get("portas", 4) == 4:
			_check_sedan(p.body.mesh, def)
		for node: MeshInstance3D in p.light_nodes:
			if not node in p.loose.frente:
				continue
			var bounds := node.get_aabb()
			_check(bounds.is_finite() and bounds.has_volume(), id + " farol inválido")
			_check(bounds.position.z >= def.comp * 0.5 - 0.5 and bounds.end.z <= def.comp * 0.5 + 0.05, id + " farol fora da dianteira " + str(bounds))
		for wheel: Node3D in p.wheels:
			var mi := wheel.get_child(0) as MeshInstance3D
			_check_wheel(mi.mesh, id)
		p.root.free()
		other.root.free()
		count += 1
	_check(count > 0 and _far > 0, "Sem carros ou sem rodas")
	print("Acabamento · %d carrocerias · %d rodas únicas · %d triângulos perto e %d longe · %d falhas" % [count, _wheels.size(), _near, _far, _fails])
	get_tree().quit(1 if _fails else 0)
