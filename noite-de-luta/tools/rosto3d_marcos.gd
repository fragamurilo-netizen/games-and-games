extends SceneTree
## Acha na malha humana os marcos que o `FacePoints` lê nas fotos: fotografa cabeças 3D de frente,
## roda o mesmo leitor e guarda a posição média no molde.
## xvfb-run -a -s "-screen 0 800x800x24" godot --path . --resolution 700x700 --script res://tools/rosto3d_marcos.gd -- [--n=24] [--out=PASTA]
func _initialize() -> void:
	var n := 24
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
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at_from_position(Vector3(3, 2.2, 0.8), Vector3.ZERO)
	var d := HumanData.get_one()
	var front := PackedInt32Array()
	var seen := {}
	for q in d.tris["head"]:
		var v := d.rpos[q]
		if not seen.has(v) and d.pos[v].x > 0.2: front.append(v)
		seen[v] = true
	var sums := {}
	var used := 0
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
		for m in b.hair_mats: m.set_shader_parameter("hair_c", Vector4.ZERO)
		var eye: Vector3 = (b.shape_joints[d.joint_id["l-eye"]] + b.shape_joints[d.joint_id["r-eye"]]) * 0.5
		cam.size = 1.9
		cam.look_at_from_position(eye + Vector3(8, -0.12, 0), eye + Vector3(0, -0.12, 0))
		for k in 3: await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if out != "" : img.save_png(out.path_join("%02d.png" % i))
		var s := img.get_height() / 1.9
		var c := Vector2(img.get_width(), img.get_height()) * 0.5
		var faces := FaceFinder.find(img)
		var box: Rect2 = faces[0].rect if not faces.is_empty() else Rect2(c - Vector2(0.36, 0.30) * s, Vector2(0.72, 0.72) * s)
		if i < 2: print("caixa ", box, " ", faces)
		var pts := FacePoints.fit(img, box)
		var pose := []
		if pts.size() > 0:
			used += 1
			for k in pts.size():
				var at := Vector2(pts[k].x - c.x, c.y - pts[k].y) / s
				var want := Vector2(-at.x, eye.y - 0.12 + at.y)
				var best := -1
				var near := INF
				for v in front:
					var q := b.shape_pos[v]
					var dist := Vector2(q.z, q.y).distance_to(want) - 0.03 * q.x
					if dist < near:
						near = dist
						best = v
				if not sums.has(k): sums[k] = Vector3.ZERO
				sums[k] += d.pos[best]
			if out != "":
				for q in pts:
					img.fill_rect(Rect2i(int(q.x) - 2, int(q.y) - 2, 4, 4), Color.GREEN)
				img.save_png(out.path_join("%02d_p.png" % i))
		holder.free()
	print("usados ", used)
	var res := {}
	for id in FacePoints.I:
		var at: Vector3 = sums[FacePoints.I[id]] / used
		res[str(id)] = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]
	print("MARCOS ", JSON.stringify(res))
	quit()
