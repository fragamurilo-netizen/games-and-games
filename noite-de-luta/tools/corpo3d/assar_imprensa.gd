extends SceneTree
## Imprensa de beira de grade da luta 3D: cinco fotógrafos, dois cinegrafistas, um fiscal, a médica, dois
## treinadores e um segurança, cada um em dois momentos, fotografados do próprio corpo humano do jogo em assets/corpo3d/imprensa.png. Todo o
## equipamento é forma simples feita aqui, sem marca.
## xvfb-run -a -s "-screen 0 700x700x24" godot --path . --script res://tools/corpo3d/assar_imprensa.gd [-- --saida=/tmp/p.png]

const COLS := 12
const CELL := Vector2i(136, 256)
const TALL := 8.8 ## altura da célula, em unidades do palco

var _holder: Node3D


func _initialize() -> void:
	var path := "res://assets/corpo3d/imprensa.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="):
			path = a.substr(8)
	AppSettings.fight_quality = 3
	var vp := SubViewport.new()
	vp.size = CELL * 3
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := ArenaLight.environment(1, Color("#AEB6C4"), Color("#C8CCD2"))
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_energy = 0.30
	env.adjustment_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# Eles estão no escuro, de frente para a jaula acesa: a luz vem dela, de cima e da frente.
	for l: Array in [[Vector3(-34, 66, 0), 1.05, Color("#FFF4E6")], [Vector3(-20, 128, 0), 0.30, Color("#DDE6F6")], [Vector3(-46, -110, 0), 0.34, Color("#C9D6EE")]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		sun.shadow_enabled = l[1] > 0.6
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = TALL
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(20, TALL * 0.5 + 0.9, 0), Vector3(0, TALL * 0.5 - 0.1, 0))
	var sheet := Image.create(CELL.x * COLS, CELL.y * 2, false, Image.FORMAT_RGBA8)
	var w := GameWorld.new()
	w.rng.seed = 2931
	var shirts := ["#1B1C20", "#2A2D33", "#17181C", "#33363B", "#202327", "#16171A", "#191B1F", "#1D1F2A", "#C9D3D6", "#8E1A20", "#1C3F86", "#121317"]
	for c in COLS:
		var fem := c in [2, 8]
		var f := FighterGenerator.make(w, "F61" if fem else ["M77", "M84", "M70"][c % 3], 58.0, 29 + (c * 7) % 21, false, ["BRA", "USA", "GBR", "MEX", "JPN", "USA", "BRA", "USA", "USA", "BRA", "MEX", "USA"][c])
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.outfit = "walk"
		r.walk_top = 2 if c in [1, 4, 11] else 0
		r.shirt = Color(shirts[c])
		r.trim = r.shirt.lightened(0.04)
		r.shorts = Color(["#1A1B1F", "#23262C", "#2B2A28"][c % 3])
		r.kit_cut = "board"
		r.kit_stripe = false
		r.kit_pattern = 0
		r.kit_label = ""
		if r.bald or bool(r.hair_shape.get("buzz", false)):
			r.bald = false
			r.hair_shape = HairShape.of([1, 2, 17, 19][c % 4])
		r.height_k = 1.0
		_holder = Node3D.new()
		vp.add_child(_holder)
		var b := Human3D.make(r, _holder)
		b.cloth_mat.set_shader_parameter("cut", Vector4(2.02, 0.30, 0.0, -0.24))
		var gear := Node3D.new()
		_holder.add_child(gear)
		for row in 2:
			for n in gear.get_children():
				n.free()
			_pose(b, r, gear, c, row)
			for i in 4:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(c * CELL.x, row * CELL.y))
		_holder.queue_free()
	sheet.fix_alpha_edges()
	sheet.save_png(path)
	print("ok imprensa ", sheet.get_size())
	quit()


func _pose(b: Human3D, r: Rig2D, gear: Node3D, who: int, row: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = who * 17 + row * 5
	var leg := r.thigh_length + r.shin_length
	var video := who in [5, 6]
	var staff := who >= 7
	var hip := Vector3(0, leg * 0.985, 0)
	# Quem fotografa se debruça na beira da plataforma; quem filma fica ereto, com o peso no ombro.
	var lean := 0.10 if video else (0.02 if staff else rng.randf_range(0.22, 0.38))
	var side := rng.randf_range(-0.10, 0.10)
	var up := Vector3(lean, 1, side).normalized()
	var fw := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(-0.30, 0.30))
	fw = (fw - up * fw.dot(up)).normalized()
	var base := Basis(fw, up, fw.cross(up).normalized())
	b.pose_block(Body3D.B_PELVIS, hip, base)
	var neck := hip + up * r.torso_length
	b.pose_block(Body3D.B_CHEST, neck, base)
	var aim := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(-0.22, 0.22))
	aim = (aim + Vector3.DOWN * (0.03 if video else rng.randf_range(-0.12, 0.05))).normalized()
	var hu := (Vector3.UP + aim * 0.10).normalized()
	var hf := (aim - hu * aim.dot(hu)).normalized()
	var skull := Basis(hf, hu, hf.cross(hu).normalized())
	var head := neck + Human3D.Cervical.seat(b.head_offset(), hu, hf)
	b.pose_block(Body3D.B_HEAD, head, skull)
	var eye := head + skull * Vector3(0.60, 0.16, 0.0)
	var busy := row == 0 or video
	var rig := Basis(aim, Vector3.UP, aim.cross(Vector3.UP).normalized()).orthonormalized()
	var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	if video:
		# Câmera de ombro: corpo ao lado da cabeça, visor no olho, para-sol na frente.
		var spot := neck + rig * Vector3(0.35, 0.72, 0.66)
		_box(gear, spot + rig * Vector3(-0.35, 0.0, 0.0), rig, Vector3(2.2, 0.92, 0.56), Color("#24262B"))
		_box(gear, spot + rig * Vector3(-1.62, -0.03, 0.0), rig, Vector3(0.42, 0.80, 0.50), Color("#17181C"))
		_box(gear, spot + rig * Vector3(-0.25, 0.62, 0.0), rig, Vector3(1.35, 0.12, 0.14), Color("#101114"))
		_box(gear, spot + rig * Vector3(0.38, 0.74, 0.02), rig, Vector3(0.40, 0.30, 0.30), Color("#1D1F24"))
		_tube(gear, spot + rig * Vector3(1.16, 0.03, 0.0), rig, 0.33, 0.95, Color("#15161A"))
		_tube(gear, spot + rig * Vector3(1.72, 0.03, 0.0), rig, 0.45, 0.42, Color("#0D0E11"))
		_tube(gear, spot + rig * Vector3(1.94, 0.03, 0.0), rig, 0.34, 0.02, Color("#1C2639"))
		_box(gear, spot + rig * Vector3(0.62, 0.10, -0.44), rig, Vector3(0.56, 0.26, 0.30), Color("#0F1013"))
		_box(gear, spot + rig * Vector3(0.96, 0.58, 0.0), rig, Vector3(0.10, 0.10, 0.10), Color("#FF2A22"), true)
		hands = [spot + rig * Vector3(1.02, -0.42, 0.24), spot + rig * Vector3(1.24, -0.30, -0.42)]
		if row == 1:
			hands[1] = neck + base * Vector3(0.95, -1.75, -0.55)
	elif not staff:
		var spot := eye + rig * Vector3(0.40, -0.02, 0.0) if busy else neck + base * Vector3(1.28, -0.72, 0.0)
		var body := rig if busy else Basis(base.x, -0.25) * rig
		_box(gear, spot, body, Vector3(0.36, 0.52, 0.74), Color("#1A1B1F"))
		_box(gear, spot + body * Vector3(-0.02, 0.31, 0.0), body, Vector3(0.28, 0.16, 0.30), Color("#141518"))
		_tube(gear, spot + body * Vector3(0.52, -0.02, 0.0), body, 0.215, 0.82, Color("#D6D3CB") if who in [0, 3] else Color("#1C1D21"))
		_tube(gear, spot + body * Vector3(1.02, -0.02, 0.0), body, 0.275, 0.34, Color("#101114"))
		_tube(gear, spot + body * Vector3(1.20, -0.02, 0.0), body, 0.21, 0.02, Color("#1A2436"))
		if who in [1, 4]:
			_box(gear, spot + body * Vector3(0.02, 0.62, 0.0), body, Vector3(0.34, 0.42, 0.46), Color("#17181B"))
			_box(gear, spot + body * Vector3(0.20, 0.66, 0.0), body, Vector3(0.03, 0.26, 0.38), Color("#E9EDF2"))
		hands = [spot + body * Vector3(0.02, -0.14, 0.42), spot + body * Vector3(0.44, -0.28, -0.06)]
	else:
		hands = [neck + base * Vector3(0.62, -2.05, 0.10), neck + base * Vector3(0.62, -2.05, -0.10)]
		if row == 1 and who in [9, 10]:
			# Treinador gritando instrução: mãos em concha perto da boca.
			hands = [neck + base * Vector3(0.98, 0.16, 0.30), neck + base * Vector3(0.98, 0.16, -0.30)]
		elif row == 1:
			hands = [neck + base * Vector3(0.70, -1.25, -0.42), neck + base * Vector3(0.72, -1.05, 0.42)]
		# Credencial pendurada no peito.
		_box(gear, neck + base * Vector3(0.83, -1.18, 0.0), base, Vector3(0.03, 0.46, 0.34), Color("#D9DCE2"))
	if who == 8:
		# Luvas azuis e a bolsa da equipe médica.
		for h in hands:
			_box(gear, h, base, Vector3(0.34, 0.40, 0.30), Color("#2F6FB5"))
		_box(gear, hip + base * Vector3(0.10, -0.75, 1.02), base, Vector3(0.95, 0.80, 0.36), Color("#1F7A4C"))
		_box(gear, hip + base * Vector3(0.60, -0.75, 1.02), base, Vector3(0.03, 0.44, 0.13), Color("#F1F1EE"))
		_box(gear, hip + base * Vector3(0.60, -0.75, 1.02), base, Vector3(0.03, 0.13, 0.30), Color("#F1F1EE"))
	if who in [9, 10]:
		# Toalha no ombro.
		_box(gear, neck + base * Vector3(0.62, -0.55, 0.62), base, Vector3(0.12, 1.25, 0.46), Color("#E4E6E8"))
	if video or who in [3, 11]:
		# Fone de comunicação com a direção de TV.
		for z: float in [-0.52, 0.52]:
			_tube(gear, head + skull * Vector3(0.02, -0.06, z), skull * Basis(Vector3.UP, PI * 0.5), 0.23, 0.14, Color("#121317"))
		for k in 9:
			var a := PI * (k + 0.5) / 9.0
			_box(gear, head + skull * Vector3(-0.04, -0.02 + sin(a) * 0.66, cos(a) * 0.51), skull * Basis(Vector3.RIGHT, PI * 0.5 - a), Vector3(0.13, 0.06, 0.23), Color("#15161A"))
	if who in [0, 6]:
		_cap(gear, head, skull, Color("#15171C") if who == 6 else Color("#2A2E36"), who == 0)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var h0 := hip + base * Vector3(0, 0, z * b.hw)
		var knee := h0 + Vector3(0.12, -1, z * 0.10).normalized() * r.thigh_length
		var ankle := Vector3(knee.x - 0.12, 0.0, knee.z + z * 0.05)
		b.pose_limb(Body3D.side_bone(s, 2), h0, knee, Vector3.RIGHT)
		b.pose_limb(Body3D.side_bone(s, 3), knee, ankle, Vector3.RIGHT)
		b.pose_limb(Body3D.side_bone(s, 4), ankle, ankle + Vector3(0.55, 0, z * 0.12), Vector3.UP)
		var sh := neck + base * b.shoulder_offset(s, 1.0)
		var wr := hands[s] - rig * Vector3(0.10, 0.26, z * 0.06) if not staff else hands[s]
		var d := wr - sh
		var ua := r.upper_arm
		var fa := r.forearm
		var l := minf(d.length(), (ua + fa) * 0.985)
		wr = sh + d.normalized() * l
		var along := (ua * ua - fa * fa + l * l) / (2.0 * l)
		var n := d.normalized()
		var pole := Vector3(-0.05, -1, z * (0.45 if not staff else 0.75))
		pole = (pole - n * pole.dot(n)).normalized()
		var el := sh + n * along + pole * sqrt(maxf(0.0, ua * ua - along * along))
		b.pose_limb(Body3D.side_bone(s, 0), sh, el, (sh + wr) * 0.5 - el + Vector3(0.1, 0, 0))
		b.pose_limb(Body3D.side_bone(s, 1), el, wr, (sh + wr) * 0.5 - el + Vector3(0.1, 0, 0))
		b.pose_hand(s, Vector3(0.75, 0.5, z * 0.35), 0.25)
	b.settle(Vector3.INF, Vector3(40, 3, 0))
	b.mood(0.35 if busy and not staff else 0.0, 0.0, 0.05, 0.10, 0.1, 0.0)


func _shade(tint: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.62
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _put(parent: Node3D, mesh: Mesh, at: Vector3, turn: Basis, tint: Color, glow := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _shade(tint, glow)
	mi.transform = Transform3D(turn, at)
	parent.add_child(mi)


func _box(parent: Node3D, at: Vector3, turn: Basis, dims: Vector3, tint: Color, glow := false) -> void:
	var box := BoxMesh.new()
	box.size = dims
	_put(parent, box, at, turn, tint, glow)


## Cilindro deitado no eixo X local, o da lente.
func _tube(parent: Node3D, at: Vector3, turn: Basis, radius: float, length: float, tint: Color) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = length
	tube.radial_segments = 24
	_put(parent, tube, at, turn * Basis(Vector3.BACK, PI * 0.5), tint)


func _cap(parent: Node3D, head: Vector3, skull: Basis, tint: Color, back: bool) -> void:
	var dome := SphereMesh.new()
	dome.radius = 0.5
	dome.height = 0.5
	dome.is_hemisphere = true
	dome.radial_segments = 28
	_put(parent, dome, head + skull * Vector3(-0.09, 0.12, 0.0), skull * Basis.from_scale(Vector3(1.17, 0.98, 0.98)), tint)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.5
	brim.bottom_radius = 0.5
	brim.height = 0.05
	var way := -1.0 if back else 1.0
	_put(parent, brim, head + skull * Vector3(0.50 * way, 0.15, 0.0), skull * Basis(Vector3.BACK, -0.16 * way) * Basis.from_scale(Vector3(0.74, 1.0, 0.70)), tint.darkened(0.2))
