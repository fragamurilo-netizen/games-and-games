extends SceneTree
## Gente em 3D da plateia, parte 1 de 2: veste 16 pessoas com o próprio corpo humano do jogo, fotografa cada uma de
## frente e de costas com os braços abertos, grava a malha nessa pose e os ossos de 16 ações (sentar, palma, celular,
## vaia, pulo...). A parte 2 (`montar_plateia.py`) enxuga as malhas e monta os arquivos do celular e do computador.
##   xvfb-run -a -s "-screen 0 900x900x24" godot --path . --rendering-method gl_compatibility \
##     --script res://tools/corpo3d/assar_plateia.gd -- --pasta=/tmp/plateia
##   python3 tools/corpo3d/montar_plateia.py /tmp/plateia

const PEOPLE := 16
var _some := PEOPLE
const FRAMES := 24
const CLIPS := ["senta", "atento", "palma_s", "pe", "palma", "bracos", "punho", "celular", "grita", "cabeca", "pula",
	"estende", "palma_alta", "aponta", "vaia", "senta_cel"]
## Foto: metade da altura e da largura vistas, em U, e o tamanho em pontos.
const VIEW := Vector2(6.0, 8.57)
const SHOT := Vector2i(896, 1280)
## Cabeça de frente, de costas e dos dois lados, mais de perto.
const HEAD_VIEW := Vector2(2.1, 2.4)
const HEAD_SHOT := Vector2i(448, 512)
const FLOOR := -0.30
## [divisão, nação, idade, corte do catálogo de retratos (-1 fica o sorteado)]. Os oito primeiros também vão no celular.
const CAST := [["M77", "BRA", 31, -1], ["F57", "USA", 27, 339], ["M93", "NGA", 38, -1], ["F52", "JPN", 24, 338],
	["M120", "GBR", 46, 17], ["M70", "MEX", 22, 19], ["F66", "BRA", 35, 341], ["M84", "USA", 58, 21],
	["M66", "KOR", 29, 8], ["F57", "NGA", 30, 411], ["M105", "USA", 41, 5], ["F61", "FRA", 52, 340],
	["M77", "RUS", 34, 2], ["M70", "IND", 26, 1], ["F57", "SWE", 21, 365], ["M93", "ARG", 49, 19]]
## Roupa: [traje, manga (0,62 curta, 1,9 comprida)]. Todo mundo de camisa e calça: o traje `walk` virou camiseta solta do corpo
## (`Shirt3D`) e saía na foto sem camisa nenhuma.
const WEAR := [["ref", 0.62], ["suit", 1.9], ["ref", 0.62], ["ref", 0.62], ["suit", 1.9], ["ref", 0.62], ["suit", 1.9], ["ref", 0.62],
	["ref", 0.62], ["suit", 1.9], ["suit", 1.9], ["ref", 0.62], ["suit", 1.9], ["ref", 0.62], ["ref", 0.62], ["ref", 0.62]]

## Quem veste paletó com gravata.
const SUIT := [4, 10]

var _dir := "/tmp/plateia"
var _sheet := ""
var _stand := []
var _seen := [0, 1, 4, 5]
var _who := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pasta="):
			_dir = arg.trim_prefix("--pasta=")
		elif arg.begins_with("--so="):
			_some = int(arg.trim_prefix("--so="))
		elif arg.begins_with("--poses="):
			_sheet = arg.trim_prefix("--poses=")
		elif arg.begins_with("--quem="):
			_seen = Array(arg.trim_prefix("--quem=").split(",")).map(func(t: String) -> int: return int(t))
	DirAccess.make_dir_recursive_absolute(_dir)
	# No modo econômico a tela parada não é desenhada de novo e a espera pela foto nunca termina.
	OS.low_processor_usage_mode = false
	_run.call_deferred()


func _quality(hair: int) -> void:
	AppSettings.fight_quality = 1
	for phone in [true, false]:
		GraphicsOptions._mine[phone] = {"cabelo": hair, "corpo": 1}


func _rig(w: GameWorld, c: int, dyed: bool) -> Rig2D:
	var who: Array = CAST[c]
	var fem := String(who[0]).begins_with("F")
	if not _who.has(c):
		seed(900 + c)
		w.rng.seed = 900 + c
		_who[c] = FighterGenerator.make(w, who[0], 60.0, who[2], false, who[1])
		if int(who[3]) >= 0:
			_who[c].look["hs"] = who[3]
	var r := Rig2D.from_fighter(w, _who[c], 1.0)
	r.outfit = WEAR[c][0]
	r.shirt = Color("#FF0000") if dyed else Color("#B4B4B4")
	r.trim = r.shirt
	r.shorts = Color("#0000FF") if dyed else Color("#8C8C8C")
	r.kit_cut = "board"
	r.kit_stripe = false
	r.kit_pattern = 0
	r.height_k = 0.93 if fem else 1.0
	return r


## Camisa e calça em duas tintas lisas, sem faixa, cinto nem emblema.
func _wear(b: Human3D, r: Rig2D, c: int) -> void:
	var m := b.cloth_mesh.material_override as ShaderMaterial
	if r.outfit != "walk":
		m.set_shader_parameter("main_c", r.shorts)
		m.set_shader_parameter("top_c", r.shirt)
		m.set_shader_parameter("trim_c", r.shirt)
		m.set_shader_parameter("band_c", r.shorts)
		m.set_shader_parameter("upper", Vector4(2.0, float(WEAR[c][1]), 0.17, 1.0 if c in SUIT else 0.0))


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = SHOT * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# Quatro luzes iguais do alto, paradas: a mesma pele sai com a mesma cor nas quatro fotos e a emenda some.
	# A foto guarda a sombra de baixo do queixo e da dobra; o lado da luz fica por conta da arena.
	for yaw: float in [0.0, 90.0, 180.0, 270.0]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, yaw, 0)
		sun.light_energy = 0.26
		sun.light_specular = 0.0
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = VIEW.y
	vp.add_child(cam)
	RenderingServer.render_loop_enabled = false
	var w := GameWorld.new()
	if _sheet != "":
		await _poses(vp, cam, w)
		return
	var info := {"pessoas": [], "acoes": CLIPS, "quadros": FRAMES, "vista": [VIEW.x, VIEW.y], "piso": FLOOR, "foto": [SHOT.x, SHOT.y]}
	var crowns := []
	for c in _some:
		var t0 := Time.get_ticks_msec()
		var holder := Node3D.new()
		vp.add_child(holder)
		_quality(0)
		var r := _rig(w, c, false)
		var b := Human3D.make(r, holder)
		_open(b, r)
		var locks := _loose(r, holder)
		var rest: Array[Transform3D] = []
		for i in b.skel.get_bone_count():
			rest.append(b.skel.get_bone_global_pose(i))
		_dump(b, rest, "%s/%02d" % [_dir, c])
		var joints := PackedVector3Array()
		for t in rest:
			joints.append(t.origin)
		_bytes("%s/%02d_juntas.f32" % [_dir, c], joints.to_byte_array())
		if locks != null:
			_dump_locks(locks, "%s/%02d" % [_dir, c])
		var moves := PackedFloat32Array()
		for clip: String in CLIPS:
			for n in FRAMES:
				_act(b, r, clip, float(n) / FRAMES, c)
				for i in rest.size():
					var m := b.skel.get_bone_global_pose(i) * rest[i].affine_inverse()
					for row in 3:
						moves.append_array([m.basis.x[row], m.basis.y[row], m.basis.z[row], m.origin[row]])
		_bytes("%s/%02d_mov.f32" % [_dir, c], moves.to_byte_array())
		holder.queue_free()
		await process_frame
		# As fotos usam o cabelo fio por fio. Duas tintas de roupa dizem depois o que é camisa e o que é calça.
		for dye in 2:
			_quality(3)
			var stage := Node3D.new()
			vp.add_child(stage)
			var pr := _rig(w, c, dye == 1)
			var pb := Human3D.make(pr, stage)
			_wear(pb, pr, c)
			_open(pb, pr)
			_loose(pr, stage)
			if pb.strands != null:
				pb.strands.reach(900.0)
			for side in 6:
				# 0 e 1 corpo de frente e de costas; 2 a 5 cabeça: frente, costas, esquerda (+Z) e direita.
				var face := side >= 2
				var eye: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][side] * 20.0
				var aim := Vector3(0, FLOOR + VIEW.y * 0.5, 0)
				if face:
					aim = (_stand[0] as Vector3) + Vector3(0.0, -0.08, 0)
				cam.look_at_from_position(aim + eye, aim)
				cam.size = HEAD_VIEW.y if face else VIEW.y
				vp.size = (HEAD_SHOT if face else SHOT) * 2
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var size := HEAD_SHOT if face else SHOT
				img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
				img.save_png("%s/%02d_%s_%d.png" % [_dir, c, ["frente", "costas", "rosto", "nuca", "lado_e", "lado_d"][side], dye])
				if side == 2:
					crowns.append([aim.x, aim.y, aim.z])
			stage.queue_free()
			await process_frame
		info.pessoas.append({"ossos": rest.size(), "fem": r.fem, "terno": c in SUIT})
		print("pessoa ", c, " ", Time.get_ticks_msec() - t0, " ms")
	info["cabecas"] = crowns
	info["vista_cabeca"] = [HEAD_VIEW.x, HEAD_VIEW.y]
	var file := FileAccess.open(_dir + "/info.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(info))
	file.close()
	quit()


## Conferência das ações: uma linha por ação, três momentos de quatro pessoas.
func _poses(vp: SubViewport, cam: Camera3D, w: GameWorld) -> void:
	var cell := Vector2i(190, 230)
	vp.size = cell
	_quality(1)
	var out := Image.create(cell.x * 12, cell.y * CLIPS.size(), false, Image.FORMAT_RGBA8)
	out.fill(Color("#2C4358"))
	cam.look_at_from_position(Vector3(16, 11, 9), Vector3(0.5, 4.3, 0))
	cam.size = 11.0
	for who in 4:
		var c: int = _seen[who]
		var holder := Node3D.new()
		vp.add_child(holder)
		var r := _rig(w, c, false)
		var b := Human3D.make(r, holder)
		_wear(b, r, c)
		for k in CLIPS.size():
			for n in 3:
				_act(b, r, CLIPS[k], n * 0.29 + 0.04, c)
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				out.blend_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i((who * 3 + n) * cell.x, k * cell.y))
		holder.queue_free()
		await process_frame
	out.save_png(_sheet)
	quit()


## Cabelo comprido solto, no lugar em que a luta o penduraria.
func _loose(r: Rig2D, holder: Node3D) -> HumanLocks:
	var locks := HumanLocks.make(r, holder)
	if locks != null:
		locks.pose(r, _stand[0], _stand[1], _stand[2], 1.0, _stand[3], _stand[4])
	return locks


func _dump_locks(locks: HumanLocks, path: String) -> void:
	var out := PackedFloat32Array()
	var tris := PackedInt32Array()
	for mi: MeshInstance3D in [locks.loose] + locks.knots:
		if mi == null:
			continue
		var a: Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var base := out.size() / 14
		for i in v.size():
			var p := mi.transform * v[i]
			var q := (mi.transform.basis * n[i]).normalized()
			out.append_array([p.x, p.y, p.z, q.x, q.y, q.z, Body3D.B_HEAD, 0, 0, 0, 1, 0, 0, 0])
		for i: int in a[Mesh.ARRAY_INDEX]:
			tris.append(base + i)
	_bytes(path + "_solto.f32", out.to_byte_array())
	_bytes(path + "_solto.i32", tris.to_byte_array())


func _bytes(path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(data)
	file.close()


## Cada peça vestida, com a pele já levada aos braços abertos: posição, normal, quatro ossos, quatro pesos e triângulos.
func _dump(b: Human3D, pose: Array[Transform3D], path: String) -> void:
	var turn: Array[Transform3D] = []
	for i in pose.size():
		turn.append(pose[i] * b.skel.get_bone_global_rest(i).affine_inverse())
	var pieces := {"corpo": [b.mesh_i.mesh, 0], "cabeca": [b.head_mesh.mesh, 0], "roupa": [b.cloth_mesh.mesh, 0]}
	var extra := 0
	for mi: MeshInstance3D in b._skinned:
		if mi not in [b.mesh_i, b.head_mesh, b.cloth_mesh] and mi.material_override != b.eye_mat:
			pieces["cabelo%d" % extra] = [mi.mesh, 0]
			extra += 1
	for key: String in pieces:
		var a: Array = (pieces[key][0] as ArrayMesh).surface_get_arrays(pieces[key][1])
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / v.size()
		var out := PackedFloat32Array()
		for i in v.size():
			var p := Vector3.ZERO
			var q := Vector3.ZERO
			var ids := []
			for k in 4:
				var wt := weights[i * per + k]
				var id := bones[i * per + k]
				ids.append(id)
				if wt > 0.0:
					p += turn[id] * v[i] * wt
					q += turn[id].basis * n[i] * wt
			q = q.normalized()
			out.append_array([p.x, p.y, p.z, q.x, q.y, q.z])
			for k in 4:
				out.append(float(ids[k]))
			for k in 4:
				out.append(weights[i * per + k])
		_bytes("%s_%s.f32" % [path, key], out.to_byte_array())
		_bytes("%s_%s.i32" % [path, key], (a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())


# --- Poses -------------------------------------------------------------------------------------

static func _ik(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := c - a
	var l := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.992)
	var n := d.normalized()
	c = a + n * l
	var along := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	pole = (pole - n * pole.dot(n)).normalized()
	return [a + n * along + pole * sqrt(maxf(0.0, l1 * l1 - along * along)), c]


## Corpo, cabeça, pernas e braços de uma vez. `wrists` é [no quadro do tronco, a partir do pescoço, polo do cotovelo] por lado.
func _body(b: Human3D, r: Rig2D, hip: Vector3, lean: Vector2, yaw: float, look: Vector3, wrists: Array, seated: bool, open := 0.8, wide := 0.0) -> void:
	var up := Vector3(lean.x, 1, lean.y).normalized()
	var fw := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	fw = (fw - up * fw.dot(up)).normalized()
	var base := Basis(fw, up, fw.cross(up).normalized())
	var flat := Basis(Vector3.UP, yaw * 0.4)
	var low := base.slerp(flat, 0.55) if not seated else base.slerp(flat, 0.30)
	b.pose_block(Body3D.B_PELVIS, hip, low)
	var neck := hip + (low.y * 0.4 + up * 0.6).normalized() * r.torso_length
	b.pose_block(Body3D.B_CHEST, neck, base)
	var hu := (up + Vector3(0.02, 0.55, 0)).normalized()
	var hf := look.normalized()
	hf = (hf - hu * hf.dot(hu)).normalized()
	b.pose_block(Body3D.B_HEAD, neck + Human3D.Cervical.seat(b.head_offset(), hu, hf), Basis(hf, hu, hf.cross(hu).normalized()))
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var h0 := hip + low * Vector3(0, 0, z * b.hw)
		var ankle := Vector3(r.thigh_length * 0.93, 0.0, z * (b.hw * 1.25 + 0.12)) if seated else Vector3(-0.06, 0.0, z * (b.hw * 1.05 + 0.16 + wide))
		if not seated and hip.y > (r.thigh_length + r.shin_length) * 0.995:
			ankle.y = hip.y - (r.thigh_length + r.shin_length) * 0.985
		var leg := _ik(h0, ankle, r.thigh_length, r.shin_length, Vector3(0.9, 0.8 if seated else 0.0, z * 0.22))
		b.pose_limb(Body3D.side_bone(s, 2), h0, leg[0], Vector3(0.3, 1, 0) if seated else Vector3.RIGHT)
		b.pose_limb(Body3D.side_bone(s, 3), leg[0], leg[1], Vector3.RIGHT)
		b.pose_limb(Body3D.side_bone(s, 4), leg[1], leg[1] + Vector3(0.55, 0, z * 0.14), Vector3.UP)
		var sh := neck + base * b.shoulder_offset(s, 1.0)
		var arm := _ik(sh, neck + base * (wrists[s][0] as Vector3), r.upper_arm, r.forearm, base * (wrists[s][1] as Vector3))
		var mid: Vector3 = (sh + arm[1]) * 0.5 - arm[0] + Vector3(0.1, 0, 0)
		b.pose_limb(Body3D.side_bone(s, 0), sh, arm[0], mid)
		b.pose_limb(Body3D.side_bone(s, 1), arm[0], arm[1], mid)
		b.pose_hand(s, wrists[s][2] if (wrists[s] as Array).size() > 2 else Vector3(0.2, 0.2, z), open)
	b.settle(Vector3.INF, neck + look * 30.0)
	_stand = [neck + Human3D.Cervical.seat(b.head_offset(), hu, hf), hf, hu, neck, hip]


## Braços a 38 graus do corpo e pernas afastadas: nada cobre nada na foto de frente nem na de costas.
func _open(b: Human3D, r: Rig2D) -> void:
	var leg := r.thigh_length + r.shin_length
	var reach := (r.upper_arm + r.forearm) * 0.985
	var side := func(z: float) -> Array:
		var at := b.shoulder_offset(0 if z > 0.0 else 1, 1.0)
		return [at + Vector3(0.10, -cos(0.66) * reach, z * sin(0.66) * reach), Vector3(-1, 0, 0), Vector3(0.0, 0.3, z)]
	_body(b, r, Vector3(0, leg * 0.978, 0), Vector2.ZERO, 0.0, Vector3.RIGHT, [side.call(1.0), side.call(-1.0)], false, 0.7, 0.16)
	b.mood(0.0, 0.05, 0.0, 0.0, 0.0, 0.15)


func _act(b: Human3D, r: Rig2D, clip: String, t: float, luck: int) -> void:
	var leg := r.thigh_length + r.shin_length
	var w := sin(TAU * t)
	var c := cos(TAU * t)
	var own: Array[float] = [fposmod(luck * 0.37, 1.0), fposmod(luck * 0.61 + 0.2, 1.0), fposmod(luck * 0.83 + 0.5, 1.0)]
	var seated := clip in ["senta", "atento", "palma_s", "senta_cel"]
	var hip := Vector3(0, r.shin_length * 1.04 if seated else leg * 0.975, 0)
	var lean := Vector2(0.10 + 0.08 * own[0], 0.05 * (own[1] - 0.5)) if seated else Vector2(0.02, 0.0)
	var yaw := 0.0
	var look := Vector3(1, -0.04, 0.0)
	var down := func(z: float) -> Array: return [Vector3(0.18, -2.25, z * 1.28), Vector3(-0.6, -0.2, z * 0.5)]
	var waist := func(z: float) -> Array: return [Vector3(0.28, -1.95, z * 1.05), Vector3(-0.5, 0.0, z)]
	var left: Array = down.call(1.0)
	var right: Array = down.call(-1.0)
	var open := 0.8
	# Quatro palmas por volta.
	var clap := absf(sin(TAU * 2.0 * t))
	match clip:
		"senta":
			lean += Vector2(0.02 * w, 0.03 * c)
			look = Vector3(1, -0.06, 0.20 * sin(TAU * t + own[2] * 6.0))
			var knee := Vector3(r.thigh_length * 0.80, hip.y - r.torso_length, 0) # calculado a partir do pescoço
			knee.y = -r.torso_length + 0.42
			left = [knee + Vector3(0, 0.02 * w, 0.62), Vector3(-0.5, -0.4, 0.9)]
			right = [knee + Vector3(0, 0.02 * c, -0.62), Vector3(-0.5, -0.4, -0.9)]
			if own[0] > 0.55:
				left = [Vector3(0.62, -1.28, -0.42), Vector3(-0.1, -0.8, 1.0)]
				right = [Vector3(0.70, -1.12, 0.40), Vector3(-0.1, -0.8, -1.0)]
		"atento":
			lean = Vector2(0.50 + 0.03 * w, 0.04 * c)
			look = Vector3(1, 0.06 + 0.02 * c, 0.10 * w)
			var at := Vector3(1.02, -1.18, 0.0)
			left = [at + Vector3(0, 0.03 * w, -0.05), Vector3(0.0, -1.0, 0.55)]
			right = [at + Vector3(0.10, 0.06, 0.05), Vector3(0.0, -1.0, -0.55)]
			if own[1] > 0.5:
				# Queixo apoiado na mão.
				right = [Vector3(0.80, -0.10 + 0.02 * w, -0.14), Vector3(0.2, -1.0, -0.4)]
		"palma_s", "palma":
			var high: float = -0.80 if seated else (-0.55 + 0.45 * own[2])
			lean += Vector2(0.06 + 0.02 * w, 0.03 * c)
			look = Vector3(1, 0.03, 0.06 * w)
			left = [Vector3(1.02, high + 0.06 * clap, 0.13 + 0.42 * clap), Vector3(-0.2, -1.0, 0.9), Vector3(0.3, 0.4, 1)]
			right = [Vector3(1.02, high - 0.02 * clap, -0.13 - 0.42 * clap), Vector3(-0.2, -1.0, -0.9), Vector3(0.3, 0.4, -1)]
			hip.y -= 0.05 * clap if not seated else 0.0
		"pe":
			lean += Vector2(0.01 * w, 0.03 * c)
			hip += Vector3(0, -0.01, 0.07 * c)
			look = Vector3(1, -0.03, 0.16 * sin(TAU * t + own[0] * 6.0))
			match luck % 3:
				0:
					# Braços cruzados.
					left = [Vector3(0.66, -1.02, -0.50), Vector3(0.1, -1.0, 0.9)]
					right = [Vector3(0.78, -0.88, 0.48), Vector3(0.1, -1.0, -0.9)]
				1:
					left = waist.call(1.0)
					right = waist.call(-1.0)
		"bracos":
			var pump := 0.5 + 0.5 * sin(TAU * 2.0 * t)
			hip.y += 0.06 * pump - 0.06
			look = Vector3(1, 0.16, 0.08 * w)
			left = [Vector3(0.22 + 0.1 * own[0], 1.62 + 0.42 * pump, 1.10 + 0.25 * own[1]), Vector3(-0.1, -0.5, 1)]
			right = [Vector3(0.22 + 0.1 * own[1], 1.66 + 0.40 * (1.0 - pump if luck % 2 == 0 else pump), -1.10 - 0.25 * own[2]), Vector3(-0.1, -0.5, -1)]
			open = 0.15 if luck % 2 == 0 else 0.95
		"punho":
			var pump := pow(0.5 + 0.5 * sin(TAU * 2.0 * t), 1.5)
			lean += Vector2(0.05, -0.06)
			hip.y -= 0.05 * (1.0 - pump)
			look = Vector3(1, 0.10, 0.0)
			left = [Vector3(0.72 - 0.35 * pump, 0.62 + 1.45 * pump, 0.95 - 0.1 * pump), Vector3(-0.2, -0.6, 1)]
			right = waist.call(-1.0) if luck % 2 == 0 else down.call(-1.0)
			open = 0.05
		"celular", "senta_cel":
			lean += Vector2(0.02, 0.03 * w)
			look = Vector3(1, 0.05, 0.05 * w)
			var tall: float = 1.02 + 0.55 * own[1] if not seated else 0.35
			left = [Vector3(1.42, tall + 0.02 * w, 0.20 + 0.03 * c), Vector3(0.0, -1.0, 0.6), Vector3(0.2, 1, 0)]
			right = [Vector3(1.40, tall - 0.05 + 0.02 * w, -0.16 + 0.03 * c), Vector3(0.0, -1.0, -0.6), Vector3(0.2, 1, 0)] if luck % 3 == 0 else down.call(-1.0)
			if seated and luck % 3 != 0:
				right = [Vector3(r.thigh_length * 0.80, -r.torso_length + 0.42, -0.62), Vector3(-0.5, -0.4, -0.9)]
			open = 0.45
		"grita":
			lean = Vector2(0.16 + 0.04 * absf(w), 0.05 * c)
			look = Vector3(1, 0.06 + 0.05 * absf(w), 0.10 * c)
			left = [Vector3(0.94, 0.30, 0.46), Vector3(0.0, -0.9, 0.9), Vector3(1, 0.3, 0.4)]
			right = [Vector3(0.94, 0.30, -0.46), Vector3(0.0, -0.9, -0.9), Vector3(1, 0.3, -0.4)]
		"cabeca":
			lean = Vector2(-0.06 + 0.05 * w, 0.05 * c)
			look = Vector3(1, 0.02 - 0.06 * w, 0.18 * w)
			left = [Vector3(0.06, 1.42, 0.55), Vector3(0.25, 0.1, 1)]
			right = [Vector3(0.06, 1.42, -0.55), Vector3(0.25, 0.1, -1)]
		"pula":
			var hop := maxf(0.0, sin(TAU * 2.0 * t))
			hip.y += 0.85 * hop - 0.30 * maxf(0.0, -sin(TAU * 2.0 * t))
			look = Vector3(1, 0.10, 0.05 * w)
			left = [Vector3(0.25, 1.75 + 0.25 * hop, 1.0), Vector3(-0.1, -0.5, 1)]
			right = [Vector3(0.25, 1.80 + 0.20 * hop, -1.0), Vector3(-0.1, -0.5, -1)]
			open = 0.1
		"estende":
			lean = Vector2(0.34 + 0.05 * w, -0.04)
			yaw = -0.25
			look = Vector3(1, -0.08, 0.10 * c)
			left = [Vector3(2.45 + 0.12 * w, -0.25 + 0.22 * sin(TAU * 2.0 * t), 0.35 + 0.2 * c), Vector3(0, -1, 0.5), Vector3(0.2, 1, 0)]
			right = [Vector3(0.95, -1.75, -0.85), Vector3(-0.5, 0, -1)]
			open = 1.0
		"palma_alta":
			look = Vector3(1, 0.10, 0.06 * w)
			left = [Vector3(0.50, 1.72 - 0.25 * clap, 0.12 + 0.72 * clap), Vector3(-0.1, -0.4, 1)]
			right = [Vector3(0.50, 1.72 - 0.25 * clap, -0.12 - 0.72 * clap), Vector3(-0.1, -0.4, -1)]
			hip.y -= 0.05 * clap
		"aponta":
			lean = Vector2(0.10, 0.05)
			yaw = 0.25
			look = Vector3(1, 0.03, 0.12)
			left = [Vector3(2.5, 0.42 + 0.10 * w, 0.55 + 0.08 * c), Vector3(0, -1, 0.3)]
			right = down.call(-1.0)
			open = 0.25
		"vaia":
			var throw := pow(0.5 + 0.5 * sin(TAU * 2.0 * t), 1.2)
			lean = Vector2(0.12 + 0.05 * throw, 0.03 * c)
			look = Vector3(1, 0.02, 0.10 * w)
			if luck % 2 == 0:
				# Polegar para baixo, batendo.
				left = [Vector3(1.75, 0.10 - 0.30 * throw, 0.85), Vector3(0, -0.4, 1), Vector3(0, -1, 0.2)]
				open = 0.05
			else:
				# Abre os braços, reclamando.
				left = [Vector3(1.05, -0.60 + 0.55 * throw, 1.55), Vector3(-0.3, -1, 0.5)]
				right = [Vector3(1.05, -0.60 + 0.55 * throw, -1.55), Vector3(-0.3, -1, -0.5)]
	_body(b, r, hip, lean, yaw, look, [left, right], seated, open)
