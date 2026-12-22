extends SceneTree
## Cabeças 3D de frente, carecas e sem barba, com a malha de cada uma, para `tools/modelagem/rosto478.py`
## achar onde cada ponto do MediaPipe cai no molde.
## xvfb-run -a -s "-screen 0 800x800x24" godot --path . --resolution 700x700 --script res://tools/rosto478_dump.gd -- --out=PASTA [--n=16]
const FAR := 11.0
const FOV := 11.0


func _initialize() -> void:
	var n := 16
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="): n = int(a.substr(4))
		if a.begins_with("--out="): out = a.substr(6)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var list := []
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w): list.append(f)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#A9ADB5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#DDE4EE")
	env.ambient_light_energy = 0.55
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = FOV
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at_from_position(Vector3(3, 2.2, 0.8), Vector3.ZERO)
	var d := HumanData.get_one()
	_save(out.path_join("molde.bin"), d.pos.to_byte_array())
	var t := PackedInt32Array()
	for q in d.tris["head"]: t.append(d.rpos[q])
	_save(out.path_join("tris.bin"), t.to_byte_array())
	for i in n:
		var f: Fighter = list[(i * list.size()) / n]
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.height_k = 1.0
		r.bald = true
		r.beard_kind = HairShape.BD_NONE
		r.corner = r.skin
		var holder := Node3D.new()
		root.add_child(holder)
		var b := Human3D.make(r, holder)
		var eye: Vector3 = (b.shape_joints[d.joint_id["l-eye"]] + b.shape_joints[d.joint_id["r-eye"]]) * 0.5
		var aim := eye + Vector3(0, -0.12, 0)
		cam.look_at_from_position(aim + Vector3(FAR, 0, 0), aim)
		for k in 3: await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join("%02d.png" % i))
		_save(out.path_join("%02d.bin" % i), b.shape_pos.to_byte_array())
		_save(out.path_join("%02d.cam" % i), PackedVector3Array([aim]).to_byte_array())
		holder.free()
	quit()


func _save(path: String, data: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(data)
