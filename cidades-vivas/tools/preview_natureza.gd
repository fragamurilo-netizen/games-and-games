extends Node
## Mostruário das plantas, das pedras e dos chãos, sem carregar a cidade (abre em segundos).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan \
##     --resolution 1280x720 -- --tool=preview_natureza --out=/tmp/natureza
## --plantas=mata_alta,coqueiro escolhe as espécies (uma foto de cada, da altura dos olhos);
## --objetos=banco_praca,lixeira faz o mesmo com os objetos de data/objects;
## --longe mostra a malha de longe; --hora=16 muda o sol. Sem --plantas saem os grupos e os chãos.

const GROUPS := {
	"mata": ["mata_alta", "mata_media", "mata_escura", "embauba", "palmito", "samambaia_alta", "xaxim", "tronco_caido", "toco", "cipoal"],
	"cidade": ["arvore_rua", "ipe_amarelo", "ipe_roxo", "mangueira", "coqueiro", "bananeira", "arbusto", "horta", "capim_baixo"],
	"campo": ["araucaria", "pinus", "eucalipto", "cerrado_torto", "pequizeiro", "buriti", "acai", "arbusto_seco", "rocha", "capim_alto"],
	"baixas": ["soja", "cana", "bromelia", "taboa", "samambaia", "horta", "capim", "capim_serra", "mangue", "rocha"],
}
const FLOORS := {"grama": "#4c6b30/#8ea04d", "terra": "#7a5a3c/#8a6a48", "areia": "#d8c49a/#c4ab7c"}

var _out := "/tmp/natureza"
var _hour := 15.0
var _far := false
var _pick := PackedStringArray()
var _things := PackedStringArray()
var _rig: CameraRig
var _veg := Vegetation.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
		elif a.begins_with("--plantas="):
			_pick = a.substr(10).split(",", false)
		elif a.begins_with("--objetos="):
			_things = a.substr(10).split(",", false)
		elif a == "--longe":
			_far = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = _hour
	world.add_child(sky)
	_rig = CameraRig.new()
	world.add_child(_rig)
	_rig.set_process(false)
	_rig._apply(true)
	Atmosphere.build(world, sky)
	sky.update_sky()
	_veg.load_defs()
	var t0 := Time.get_ticks_usec()
	_veg.build_meshes()
	print("malhas em %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	for id: String in _veg.meshes:
		print("  %-16s longe %5d tri%s" % [id, _tris(_veg.meshes[id]), "  perto %5d tri" % _tris(_veg.near[id]) if _veg.near.has(id) else ""])
	var ground := MeshInstance3D.new()
	world.add_child(ground)
	if not _things.is_empty():
		_floor(ground, "grama")
		for id in _things:
			await _object(world, id)
	elif _pick.is_empty():
		for g: String in GROUPS:
			_floor(ground, "grama")
			await _photo(world, GROUPS[g], g, 5.5 if g != "baixas" else 1.8)
		for f: String in FLOORS:
			_floor(ground, f)
			_look(Vector3(0, 1.65, 3.0), Vector3(0, 0, 0))
			await _save("chao_" + f)
	else:
		_floor(ground, "grama")
		for id in _pick:
			await _photo(world, [id], id, 0.0)
	get_tree().quit()


func _tris(m: ArrayMesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		n += m.surface_get_array_index_len(i) / 3
	return n


func _floor(node: MeshInstance3D, pattern: String) -> void:
	var c := (FLOORS[pattern] as String).split("/")
	var b := MeshBatch.new()
	b.box_at(Vector3(0, -0.5, 0), Vector3(160, 1, 160), Mats.surface({"p": pattern, "a": c[0], "b": c[1]}))
	node.mesh = b.commit()


func _photo(world: Node3D, ids: Array, name_v: String, gap: float) -> void:
	var made: Array[Node3D] = []
	var tall := 1.0
	for i in ids.size():
		var id: String = ids[i]
		var mi := MeshInstance3D.new()
		mi.mesh = _veg.near[id] if _veg.near.has(id) and not _far else _veg.meshes[id]
		mi.position = Vector3((i - (ids.size() - 1) * 0.5) * gap, 0, -(i % 2) * gap * 0.7)
		mi.rotation.y = i * 1.3
		world.add_child(mi)
		made.append(mi)
		tall = maxf(tall, mi.mesh.get_aabb().end.y)
	var wide := gap * ids.size()
	var back := maxf(maxf(tall * 1.15, wide * 0.62), 2.0)
	_look(Vector3(back * 0.25, minf(1.7, tall * 1.3), back), Vector3(0, tall * 0.42, 0))
	await _save(name_v)
	for n in made:
		n.free()


func _object(world: Node3D, ask: String) -> void:
	## "id" enquadra o objeto inteiro; "id@altura:distância:giro" chega perto de um ponto dele.
	var id := ask.get_slice("@", 0)
	var mi := MeshInstance3D.new()
	mi.mesh = ObjectBuilder.mesh_for(id, 0, _far)
	world.add_child(mi)
	var box := mi.mesh.get_aabb()
	var size := maxf(box.size.y, Vector2(box.size.x, box.size.z).length() * 0.8)
	print("  %-22s %6d tri" % [id, _tris(mi.mesh)])
	if "@" in ask:
		var v := ask.get_slice("@", 1).split_floats(":")
		var turn := deg_to_rad(v[2] if v.size() > 2 else 30.0)
		_look(Vector3(sin(turn) * v[1], v[0] + v[1] * 0.12, cos(turn) * v[1]), Vector3(0, v[0], 0))
	else:
		_look(Vector3(size * 0.55, box.end.y * 0.55 + size * 0.35, size * 1.05 + 0.3), Vector3(0, box.get_center().y, 0))
	await _save(ask.replace("@", "_").replace(":", "_"))
	mi.free()


func _look(eye: Vector3, at: Vector3) -> void:
	_rig.cam.set_perspective(58.0, 0.1, 4000.0)
	_rig.cam.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(at)


func _save(nm: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
