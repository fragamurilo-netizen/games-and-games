extends SceneTree
## Torcida da luta 3D: 24 pessoas em 5 poses (sentada, sentada atenta, de pé vibrando, de pé
## batendo palma ou filmando com o celular, e vaiando), fotografadas do próprio corpo humano do jogo em assets/corpo3d/torcida.png.
## xvfb-run -a -s "-screen 0 700x500x24" godot --path . --script res://tools/corpo3d/assar_torcida.gd

const COLS := 24
const ROWS := 5
const CELL := Vector2i(112, 152)


func _initialize() -> void:
	AppSettings.fight_quality = 2
	var vp := SubViewport.new()
	vp.size = CELL * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := ArenaLight.environment(1, Color("#84B2FF"), Color("#C8CCD2"))
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_energy = 0.4
	env.adjustment_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for l: Array in [[Vector3(-28, 75, 0), 0.62, Color("#FFF1E2")], [Vector3(-35, -110, 0), 0.5, Color("#9FC4FF")]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		sun.shadow_enabled = l[1] > 0.6
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(20, 6.25, 0), Vector3(0, 4.25, 0))
	var sheet := Image.create(CELL.x * COLS, CELL.y * ROWS, false, Image.FORMAT_RGBA8)
	var w := GameWorld.new()
	w.rng.seed = 77
	var shirts := ["#1C1E24", "#8B1E2B", "#C9CBD0", "#1F3558", "#2B2D33", "#5A6470", "#26303A", "#A98B62",
		"#101114", "#3F4A3C", "#D8D4CB", "#6E2A4A", "#22262E", "#1B4E5C", "#4A3B2E", "#30333C",
		"#B9BEC6", "#2C2F36", "#7A2222", "#E2E0DA", "#24406B", "#3A3D44", "#57606B", "#8C6A2F"]
	var nats := ["BRA", "USA", "NGA", "JPN", "GBR", "MEX", "USA", "BRA"]
	for c in COLS:
		var fem := c % 5 == 2
		var f := FighterGenerator.make(w, "F57" if fem else ["M70", "M84", "M77"][c % 3], 60.0, 24 + (c * 7) % 26, false, nats[c % nats.size()])
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.outfit = "walk"
		r.walk_top = [1, 2, 1][c % 3]
		r.tee_still = true
		r.shirt = Color(shirts[c]).lerp(Color("#4A4C52"), 0.3)
		r.trim = r.shirt.lightened(0.05)
		r.shorts = Color(["#22283A", "#16171B", "#3B3A38", "#2A3550"][c % 4])
		r.kit_cut = "board"
		r.kit_stripe = false
		r.kit_pattern = 0
		if c % 4 != 3 and (r.bald or bool(r.hair_shape.get("buzz", false))):
			r.bald = false
			r.hair_shape = HairShape.of([1, 2, 17, 19, 21, 8, 5][c % 7])
		r.height_k = 1.0
		var holder := Node3D.new()
		vp.add_child(holder)
		var b := Human3D.make(r, holder)
		b.cloth_mat.set_shader_parameter("cut", Vector4(2.02, 0.16, 0.0, -0.24))
		for row in ROWS:
			var phone := b.skel.get_parent().get_node_or_null("Celular")
			if phone != null:
				phone.free()
			_pose(b, r, row, c)
			for i in 3:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(c * CELL.x, row * CELL.y))
		holder.queue_free()
	sheet.fix_alpha_edges()
	sheet.save_png("res://assets/corpo3d/torcida.png")
	print("ok torcida ", sheet.get_size())
	quit()


func _pose(b: Human3D, r: Rig2D, row: int, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 11 + row
	var seated := row < 2
	var leg := r.thigh_length + r.shin_length
	var hip := Vector3(0, r.shin_length * 1.02 if seated else leg * 0.985, 0)
	var lean := rng.randf_range(0.05, 0.25) if seated else rng.randf_range(-0.06, 0.1)
	var side := rng.randf_range(-0.12, 0.12)
	var up := Vector3(lean, 1, side).normalized()
	var fw := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(-0.4, 0.4))
	fw = (fw - up * fw.dot(up)).normalized()
	var base := Basis(fw, up, fw.cross(up).normalized())
	b.pose_block(Body3D.B_PELVIS, hip, base)
	var neck := hip + up * r.torso_length
	b.pose_block(Body3D.B_CHEST, neck, base)
	var hu := (up + Vector3(0.05, 0.4, 0)).normalized()
	var hf := (Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(-0.45, 0.45)) + Vector3.DOWN * rng.randf_range(-0.05, 0.2))
	hf = (hf - hu * hf.dot(hu)).normalized()
	b.pose_block(Body3D.B_HEAD, neck + Human3D.Cervical.seat(b.head_offset(), hu, hf), Basis(hf, hu, hf.cross(hu).normalized()))
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var h0 := hip + base * Vector3(0, 0, z * b.hw)
		var knee := h0 + (Vector3(0.98, 0.05, z * rng.randf_range(0.1, 0.35)) if seated else Vector3(0.12, -1, z * 0.08)).normalized() * r.thigh_length
		var ankle := Vector3(knee.x + (rng.randf_range(-0.25, 0.1) if seated else -0.12), 0.0, knee.z + z * 0.05)
		b.pose_limb(Body3D.side_bone(s, 2), h0, knee, Vector3(0.3, 1, 0) if seated else Vector3.RIGHT)
		b.pose_limb(Body3D.side_bone(s, 3), knee, ankle, Vector3.RIGHT)
		b.pose_limb(Body3D.side_bone(s, 4), ankle, ankle + Vector3(0.55, 0, z * 0.12), Vector3.UP)
		var sh := neck + base * b.shoulder_offset(s, 1.0)
		var wr := Vector3.ZERO
		var pole := Vector3(-0.3, -1, z * 0.6)
		match row:
			0:
				wr = knee + Vector3(-0.55, 0.28, -z * 0.1)
			1:
				wr = neck + base * Vector3(0.75, -1.25 + (0.75 if seed_ % 3 == 0 else 0.0), z * (0.12 if seed_ % 2 == 0 else 0.7))
			2:
				# Braços em V, punho no alto, os dois punhos na altura da cabeça ou apontando.
				var high := base * Vector3(0.25, 2.15, z * rng.randf_range(0.95, 1.5))
				var rest := base * Vector3(0.25, -2.1, z * 1.35)
				match seed_ % 4:
					0:
						wr = neck + high
					1:
						wr = neck + (base * Vector3(0.3, 2.2, z * 1.05) if s == 0 else rest)
					2:
						wr = neck + base * Vector3(0.55, 1.0, z * 1.75)
					3:
						wr = neck + (base * Vector3(0.9, 1.75, z * 1.0) if s == 1 else rest)
				pole = Vector3(-0.1, -0.4, z)
			3:
				match seed_ % 4:
					0, 2:
						wr = neck + base * Vector3(1.0, -0.75, z * 0.14)
					1:
						wr = neck + (base * Vector3(1.25, 0.75, z * 0.75) if s == 0 else base * Vector3(0.2, -2.1, z * 1.3))
					3:
						wr = neck + base * Vector3(0.6, -0.95, z * 0.75)
			4:
				# Vaia: mãos em concha na boca, polegar para baixo ou braços abertos de reclamação.
				match seed_ % 3:
					0:
						wr = neck + base * Vector3(0.95, 0.22, z * 0.42)
					1:
						wr = neck + (base * Vector3(1.75, -0.10, z * 0.75) if s == 0 else base * Vector3(0.2, -2.1, z * 1.3))
					2:
						wr = neck + base * Vector3(0.95, -0.75, z * 1.95)
		var d := wr - sh
		var ua := r.upper_arm
		var fa := r.forearm
		var l := minf(d.length(), (ua + fa) * 0.985)
		wr = sh + d.normalized() * l
		var along := (ua * ua - fa * fa + l * l) / (2.0 * l)
		var n := d.normalized()
		pole = (pole - n * pole.dot(n)).normalized()
		var el := sh + n * along + pole * sqrt(maxf(0.0, ua * ua - along * along))
		b.pose_limb(Body3D.side_bone(s, 0), sh, el, (sh + wr) * 0.5 - el + Vector3(0.1, 0, 0))
		b.pose_limb(Body3D.side_bone(s, 1), el, wr, (sh + wr) * 0.5 - el + Vector3(0.1, 0, 0))
		b.pose_hand(s, Vector3(0.2, 0.2, z), 0.1 if row == 2 and seed_ % 4 != 0 else 0.75)
		if row == 3 and seed_ % 4 == 1 and s == 0:
			var phone := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.05, 0.62, 0.34)
			phone.mesh = box
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color("#0B0C10")
			phone.material_override = glass
			phone.position = wr + Vector3(0.25, 0.45, 0)
			phone.name = "Celular"
			b.skel.get_parent().add_child(phone)
	b.settle(Vector3.INF, Vector3(40, 3, 0))
	b.mood(0.0, [0.0, 0.1, 0.8, 0.4, 0.0][row], 0.0, 0.0, 0.1, [0.0, 0.2, 0.6, 0.6, 0.5][row])
