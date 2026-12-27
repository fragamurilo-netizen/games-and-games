extends TextureRect
## Retrato frontal da pesagem. Desenha a malha de luta uma vez por troca de pose.
## Os dois cantos compartilham a linha do chão e a mesma escala em centímetros.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const WIDTH := 0.56


static func mount(stage: Control, w: GameWorld, pair: Array, guard: bool) -> void:
	var tallest := maxi(pair[0].height_cm, pair[1].height_cm)
	ArenaArt.shade(stage, 0.10, 0.42, true)
	stage.draw.connect(func():
		for i in 2:
			_draw_corner(stage, i, pair[i], guard))
	for i in 2:
		var portrait = new()
		portrait.name = "Pesagem" + str(i)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stage.add_child(portrait)
		var place := func():
			var h := minf(stage.size.y, stage.size.x * 0.49 / WIDTH)
			h *= clampf(float(pair[i].height_cm) / tallest, 0.74, 1.0)
			var x := stage.size.x * (0.265 if i == 0 else 0.735)
			portrait.size = Vector2(h * WIDTH, h)
			portrait.position = Vector2(x - h * WIDTH * 0.5, (stage.size.y - h) * 0.966)
		stage.resized.connect(place)
		place.call()
		portrait.ready.connect(portrait._render.bind(w, pair[i], i, guard), CONNECT_DEFERRED | CONNECT_ONE_SHOT)


static func _draw_corner(stage: Control, i: int, f: Fighter, guard: bool) -> void:
	var s := stage.size
	var x := s.x * (0.265 if i == 0 else 0.735)
	stage.draw_set_transform(Vector2(x, s.y * 0.958), 0, Vector2(1,0.138))
	for k in 10:
		stage.draw_circle(Vector2.ZERO, s.y * (0.245 - k * 0.018), Color(0.01,0.013,0.024,0.11))
	stage.draw_set_transform(Vector2.ZERO)
	var scale := minf(s.x * 0.095, s.y * 0.18)
	if scale < 28.0:
		return
	var gold := Color("#F1C780")
	var left := i == 0
	var origin := Vector2(12 if left else s.x - 12 - scale, s.y * 0.085)
	var size := maxi(15, roundi(scale * 0.30))
	var font := Fonts.condensed(700)
	var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
	var title := I18n.t("Nível").to_upper()
	stage.draw_string(font, origin + Vector2(0, size), title, align, scale, size, gold)
	stage.draw_string(Fonts.display(), origin + Vector2(0, size + scale * 0.84), str(f.level()), align, scale, int(scale * 0.84), Color.WHITE)
	if guard and s.x >= 530 and s.y >= 224:
		var stance := f.stance_name().to_upper()
		var start := Vector2(12 if left else s.x - 128, s.y - 16)
		stage.draw_string(font, start, stance, align, 116, 17, Color("#D4D8E1"))


## Mantém o comprimento de cada segmento mesmo com a perna de trás flexionada.
## O joelho resolve o triângulo quadril–tornozelo, com o eixo da ponta do pé.
static func _leg(b: Human3D, r: Rig2D, side: int, hip: Vector3, target: Vector3, toe: Vector3) -> void:
	var foot := Body3D.side_bone(side, Body3D.P_FOOT)
	var shin := Body3D.side_bone(side, Body3D.P_SHIN)
	b.pose_limb(foot, target, target + toe * float(b.rest_len[foot]), Vector3.UP)
	var ankle := b.at(foot, b.rests[shin].origin + b.rests[shin].basis.y * float(b.rest_len[shin]))
	var span := ankle - hip
	var n := span.normalized()
	var l := clampf(span.length(), absf(r.thigh_length - r.shin_length) + 0.01, r.thigh_length + r.shin_length - 0.001)
	var axis := (toe - n * n.dot(toe)).normalized()
	var k := (l*l + r.thigh_length*r.thigh_length - r.shin_length*r.shin_length) / (2.0*l)
	var knee := hip + n * k + axis * sqrt(maxf(0.0, r.thigh_length*r.thigh_length - k*k))
	b.pose_limb(Body3D.side_bone(side, 2), hip, knee, toe)
	b.pose_limb(Body3D.side_bone(side, 3), knee, ankle, toe)


static func _pose(b: Human3D, r: Rig2D, locks: HumanLocks, guard: bool, corner: int) -> float:
	var lead := -1.0 if r.southpaw else 1.0
	var turn := (0.32 * lead if guard else (0.09 if corner == 0 else -0.09))
	var basis := Basis(Vector3.UP, turn)
	var pitch := 0.155 if guard else 0.012
	var chest := basis * Basis(Vector3.BACK, -pitch)
	var reach := r.thigh_length + r.shin_length
	var hip := Vector3(0.0, 0.235 + reach * (0.916 if guard else 0.976), 0.0)
	var neck := hip + chest.y * r.torso_length
	var head := neck + Vector3(0.22 if guard else 0.074, 1, 0).normalized() * (r.neck_length + 0.5)
	var look := Basis(Vector3.BACK, -0.17 if guard else -0.018)
	b.pose_block(Body3D.B_PELVIS, hip, basis)
	b.pose_block(Body3D.B_CHEST, neck, chest)
	b.pose_block(Body3D.B_HEAD, head, look)
	if locks != null:
		locks.pose(r, head, look.x, look.y, 1.0, neck, hip)
	for i in 2:
		var sign_side := 1.0 if i == 0 else -1.0
		var front := sign_side == lead
		var joint := hip + basis.z * b.hw * sign_side
		var toe := Vector3(1, 0, sign_side * (0.07 if guard and front else 0.34)).normalized()
		var ankle := Vector3((0.30 if guard else 0.043) * lead * sign_side * reach, 0.0, sign_side * (b.hw + reach * (0.107 if guard else 0.063)))
		_leg(b, r, i, joint, ankle, toe)
		var shoulder := neck + chest * b.shoulder_offset(i, 1.0)
		var upper := Vector3(-0.035, -1, sign_side * (0.24 if front else 0.31))
		var fore := Vector3(0.23 if front else 0.33, -1, sign_side * 0.048)
		var hand := Vector3(0.40, 0.0, sign_side)
		var bend := Vector3(1, 0, sign_side * 0.32)
		if guard:
			var high := r.guard in ["boxe", "thai", "kick"]
			upper = Vector3((0.59 if high else 0.34) if front else 0.39, -1.0, sign_side * 0.065)
			fore = Vector3((0.40 if high else 0.80) if front else 0.27, 1.0, -sign_side * (0.34 if front else 0.28))
			hand = Vector3(0.90, -0.12, sign_side * 0.71)
			bend = Vector3(0.86, 0.44, sign_side * 0.08)
		var elbow := shoulder + upper.normalized() * r.upper_arm
		var wrist := elbow + fore.normalized() * r.forearm
		b.pose_limb(Body3D.side_bone(i, 0), shoulder, elbow, bend)
		b.pose_limb(Body3D.side_bone(i, 1), elbow, wrist, bend)
		b.pose_hand(i, hand.normalized(), 0.10 if guard or r.boxing else 0.44)
	b.settle(Vector3.INF, Vector3(40, head.y, 0))
	b.mood(0.0, 0.0, 0.0, 0.17 if guard else 0.06, 0.0, 0.0)
	return head.y + (0.96 if guard else 0.68)


func _render(w: GameWorld, f: Fighter, corner: int, guard: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var vp := SubViewport.new()
	vp.own_world_3d = true
	var h := 576 if OS.has_feature("mobile") else 850
	vp.size = Vector2i(roundi(h * WIDTH), h)
	vp.handle_input_locally = false
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var rig := Studio._studio_rig(w,f)
	var body := Node3D.new()
	vp.add_child(body)
	var model := Human3D.make(rig, body)
	var height := _pose(model, rig, HumanLocks.make(rig, body), guard, corner)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var env := ArenaLight.environment(2, Color("#94ADD2"), Color("#C2C1CA"))
	env.ambient_light_energy = 0.30
	env.tonemap_exposure = 1.28
	env.glow_enabled = false
	cam.environment = env
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = 11.2
	var d := 1.0 if corner == 0 else -1.0
	var target := Vector3.UP * (height * 0.505)
	var axis := Vector3(1.0, 0.032, d * (0.20 if guard else 0.092)).normalized()
	cam.look_at_from_position(target + axis * height * 0.545 / tan(deg_to_rad(cam.fov) * 0.5), target)
	cam.current = true
	_light(vp, Vector3(3.6,4.2,-1.7*d), Color("#FFF1DD"), 2.05)
	_light(vp, Vector3(2.1,1.0,3*d), Color("#D8E6FF"), 0.48)
	_light(vp, Vector3(-2.1,1.8,1.6*d), Color("#FF8A75") if corner==0 else Color("#82C0FF"), 2.35)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp) or not is_inside_tree():
		return
	var picture := vp.get_texture().get_image()
	if picture != null and not picture.is_empty():
		picture.generate_mipmaps()
		texture = ImageTexture.create_from_image(picture)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.queue_free()


func _light(vp: SubViewport, from: Vector3, tint: Color, power: float) -> void:
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.light_color = tint
	light.light_energy = power
	light.look_at_from_position(from, Vector3.ZERO)
