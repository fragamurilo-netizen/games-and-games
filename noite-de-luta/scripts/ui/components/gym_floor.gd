extends Control
## Sala em perspectiva. O piso usa coordenadas contínuas e a câmera acompanha
## o treinador. O palco só resolve as poses do sparring, sem renderizar a arena.
const Session := preload("res://scripts/systems/gym_session.gd")
const H := 436.0
const CELL := 554.0
const ACTOR := 327.0
const X0 := 282.0
const NEAR := 407.0
const FAR := 346.0
const TICK := 1.0 / 25.0
const AREAS := ["Saco", "Tatame", "Força", "Banco", "Sala"]
const CLASSROOM := 4
const Classes := preload("res://scripts/systems/gym_classes.gd")

# Mesmos sons e instantes de contato da luta. Sem torcida nem comentários.
class TrainingMat extends FightStage2D:
	var playing := false

	func _sound(sound: String, db: float, chan: String = "fx", gap: float = 0.06, pitch: float = 0.0) -> bool:
		if not playing or chan not in ["hit", "lona", "passo", "vento", "sopro"] or float(_snd_ch.get(chan, 0.0)) > 0.0:
			return false
		_snd_ch[chan] = gap
		Sfx.play(sound, db - 4.0, pitch)
		return true


signal arrived(area: int)
signal addressed
signal complete

var w: GameWorld
var team: Team
var members := []
var actors := []
var coach: Rig2D
var helper: Rig2D
var teacher: Rig2D
var instructor := {}
var area := 0
var player := Vector2(111, 385)
var destination := player
var cam := X0
var walking := false
var spar := false
var paused := false
var show_pair := false
var _want := 0
var _talk := false
var _touch := Vector2.INF
var _time := 0.14
var _elapsed := 0.0
var _gait := 0.0
var _step := 0.0
var _waiting := 0.0
var _beats := []
var _played := 0
var _mat: TrainingMat
var _brand: Texture2D
var _camera_bias := 0.0
var _color := Color("#B1232C")
var _direction := 1.0
var _last_frame := 0.0


func setup(world: GameWorld, people: Array) -> void:
	w = world
	team = w.user_team()
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	_brand = GymLogo.texture(team, 192, 1)
	_color = team.color1.lerp(Color("#C81428"), 0.12)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, team.id, "professor"])
	coach = Rig2D.referee(rng)
	coach.dress_staff("tecnico")
	coach.shirt = _color
	coach.shorts = Color("#1B2029")
	coach.trim = team.color2
	helper = Rig2D.referee(rng, true)
	helper.dress_staff("auxiliar")
	helper.shirt = Color("#393F4B")
	helper.shorts = Color("#10171E")
	helper.dir = -1.0
	_mat = TrainingMat.new()
	var first := {}
	for member: Dictionary in team.staff:
		if not Classes.keys(member).is_empty() and (first.is_empty() or Classes.lead_block(world, member) == ""):
			first = member
			if Classes.lead_block(world, member) == "":
				break
	change_instructor(first)
	for i in AREAS.size():
		var person: Fighter = people[i] if i < people.size() else Session.visitor(w, null, i + 1)
		members.append(person)
		actors.append(_rig(person))


func _rig(f: Fighter) -> Rig2D:
	var r := Rig2D.from_fighter(w, f, 1.0)
	r.corner = _color
	r.rim_light = Color(1.0, 0.79, 0.54, 0.17)
	r.pose = r.stance()
	return r


func seat(f: Fighter) -> void:
	var previous := members.find(f)
	if previous >= 0:
		members[previous] = members[area]
		actors[previous] = actors[area]
	members[area] = f
	actors[area] = _rig(f)
	reset_pair()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_mat):
		_mat.free()


func _x(i: int) -> float:
	return X0 + CELL * i


func move_to(i: int, speak: bool = false) -> void:
	if spar:
		return
	_want = clampi(i, 0, AREAS.size() - 1)
	_talk = speak
	destination = Vector2(_x(_want) - 155.0, 377.0)
	walking = true
	if not Anim.on():
		_travel(1.0, true)
	queue_redraw()


func _tap(at: Vector2) -> void:
	if spar or show_pair:
		return
	var zoom := size.y / H
	var pt := Vector2(cam + (at.x - size.x * 0.5) / zoom, at.y / zoom)
	var slot := clampi(roundi((pt.x - X0) / CELL), 0, AREAS.size() - 1)
	var rel := pt.x - _x(slot)
	if pt.y < FAR:
		var talk := absf(rel + 27.0) < 114.0 and pt.y > 68.0
		if not talk and absf(rel) > 165.0:
			slot = clampi(slot + int(signf(rel)), 0, AREAS.size() - 1)
		move_to(slot, talk)
	else:
		_talk = false
		_want = slot
		destination = Vector2(clampf(pt.x, 70.0, _x(AREAS.size() - 1) + 210.0), clampf(pt.y, FAR, NEAR))
		walking = true
		if not Anim.on():
			_travel(1.0, true)
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	# Eventos de mouse emulados no Android e pistas de toque nativas não
	# disparam a ação em duplicidade. Arrastar verticalmente ainda rola a tela.
	if ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		if ev.pressed:
			_touch = ev.position
		else:
			if _touch.distance_to(ev.position) < 20.0:
				_tap(ev.position)
			_touch = Vector2.INF


func _travel(dt: float, snap: bool = false) -> void:
	if not walking:
		return
	var diff := destination - player
	if absf(diff.x) > 0.1:
		_direction = signf(diff.x)
	var prev := player
	var step := (310.0 + minf(diff.length() * 0.52, 380.0)) * dt
	player = destination if snap else player.move_toward(destination, step)
	_gait += prev.distance_to(player) * TAU / 170.0
	_step = minf(1.0, diff.length() / 30.0)
	cam = lerpf(cam, _x(_want), minf(1.0, step / maxf(0.001, diff.length())))
	if player == destination:
		walking = false
		_step = 0.0
		area = _want
		_direction = 1.0 if player.x < _x(area) else -1.0
		cam = _x(area)
		arrived.emit(area)
		if _talk:
			_talk = false
			addressed.emit()


func prepare(a: Fighter, b: Fighter) -> void:
	if show_pair and _mat.rigs.size() == 2 and _mat.has_meta("pair") and _mat.get_meta("pair") == [a.id, b.id]:
		return
	_mat.free()
	_mat = TrainingMat.new()
	_mat.setup(w, a, b, _color)
	_mat.set_meta("pair", [a.id, b.id])
	_mat.archive_clip = true
	_mat.intro = false
	_mat.time_scale = 1.12
	for i in 12:
		_mat._process(1.0 / 60.0)
	show_pair = true
	_camera_bias = 0.0
	queue_redraw()


func reset_pair() -> void:
	show_pair = false
	spar = false
	paused = false
	_beats.clear()
	queue_redraw()


func play_round(a: Fighter, b: Fighter, beats: Array) -> void:
	show_pair = false
	prepare(a, b)
	_beats = beats.duplicate()
	_played = 0
	spar = true
	_mat.playing = true
	paused = false
	_waiting = 0.12
	_last_frame = 0.0
	queue_redraw()


func finish_round() -> void:
	if not spar:
		return
	reset_pair()
	Sfx.play("sino_fim", -12.0)
	complete.emit()


func _sparring(dt: float) -> void:
	if not paused:
		if _mat.idle() and spar:
			_waiting -= dt
			if _waiting <= 0.0:
				if _played == _beats.size():
					finish_round()
					return
				var beat: Dictionary = _beats[_played]
				_last_frame = float(beat.t)
				_mat.add_beat(beat)
				_played += 1
				_waiting = 0.38 if _played == _beats.size() else 0.025
		var left := dt
		while left > 0.0001:
			var tick := minf(left, 1.0 / 45.0)
			_mat._process(tick)
			left -= tick
		var mid := (float(_mat.rigs[0].px) + float(_mat.rigs[1].px)) * 0.5
		_camera_bias = lerpf(_camera_bias, mid, 1.0 - exp(-9.0 * dt))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _mat == null:
		return
	if not walking and not spar and (not Anim.on() or not get_global_rect().intersects(get_viewport_rect())):
		return
	_elapsed += delta
	if _elapsed < TICK:
		return
	var dt := minf(floorf(_elapsed / TICK) * TICK, 0.12)
	_elapsed = fmod(_elapsed, TICK)
	_time += dt
	_travel(dt)
	if show_pair:
		_mat.playing = spar and get_global_rect().intersects(get_viewport_rect())
		_sparring(dt)
	queue_redraw()


func _shadow(x: float, y: float, width: float) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		points.append(Vector2(x + width * cos(a), y + width * 0.115 * sin(a)))
	draw_colored_polygon(points, Color(0.01, 0.015, 0.025, 0.33))


func _line(x: float, y: float, x1: float, y1: float, c: Color, thick: float = 1.0) -> void:
	draw_line(Vector2(x, y), Vector2(x1, y1), c, thick, true)


func _box(x: float, y: float, width: float, height: float, c: Color) -> void:
	draw_rect(Rect2(x, y, width, height), c)


func _caption(word: String, x: float, y: float, width: float, px: int, color: Color, centered: bool = false) -> void:
	var font := BrandLogo.font(850, 72)
	while px > 14 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	draw_string(font, Vector2(x, y), word, HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, width, px, color)


func _floor(center: float, extent: float) -> void:
	_box(center - extent, 0, 2 * extent, H, Color("#1A2129"))
	for i in 8:
		var yy := 260.0 + 9.5 * i + 1.85 * i * i
		var y1 := yy + 12 + 3.7 * i
		var bright := 1.0 - 0.054 * i
		_box(center - extent, yy, 2 * extent, y1 - yy + 1, Color("#5B626B").darkened(1.0 - bright))
		_line(center - extent, yy, center + extent, yy, Color("#232C37"), 1.4)
		_line(center - extent, yy + 1.5, center + extent, yy + 1.5, Color(1, 1, 1, 0.16))
	for i in range(-16, 40):
		var x := i * 68.0
		if absf(x - center) > extent + 84:
			continue
		var slope := (x - center) * 0.73
		_line(x, 261, x + slope, H, Color("#242D37"), 1.5)
		_line(x + 2, 261, x + slope + 2, H, Color(1, 1, 1, 0.10))
	_line(center - extent, 418, center + extent, 418, _color, 7)
	_line(center - extent, 427, center + extent, 427, Color("#BFBDB9"), 1.5)


func _wall(i: int) -> void:
	var mid := _x(i)
	var x := mid - CELL * 0.5
	var beam := Color("#111722")
	var face := Color("#3C444C")
	var accent := _color.lerp(Color("#191B21"), 0.40)
	_box(x, 0, CELL, 262, Color("#252B31"))
	for k in 14:
		var y := 18.0 * k
		_line(x, y, x + CELL, y, Color(0,0,0,0.24))
		for n in 12:
			var bx := x + n * 48.0 + (k % 2) * 24.0
			_line(bx, y, bx, y + 18, Color(0, 0, 0, 0.13))
	# Claraboias, cidade e travessas metálicas.
	for s in [-1, 1]:
		var wx: float = mid + s * 185 - 66
		_box(wx - 5, 48, 142, 93, beam)
		_box(wx, 52, 132, 84, Color("#7D919F"))
		for h in 7:
			_box(wx, 52 + h * 12, 132, 12, Color("#7395AC").lerp(Color("#F7CB95"), h * 0.137))
		for n in 11:
			var height := float(10 + (n * n * 9 + i * 3) % 31)
			_box(wx + 12 * n, 136 - height, 12, height, Color("#36475D", 0.75))
			if n % 3 == 1:
				_box(wx + 12 * n + 6, 141 - height, 2, 3, Color("#FFCA8A"))
		for j in 5:
			_box(wx + j * 33 - 1, 51, 3, 88, beam)
		_box(wx, 95, 132, 4, beam)
		_box(wx - 5, 140, 142, 5, face)
		_box(wx, 152, 132, 3, accent)
		draw_colored_polygon(PackedVector2Array([Vector2(wx+3,53),Vector2(wx+132,53),Vector2(wx+36,287),Vector2(wx-90,287)]), Color(1,0.85,0.65,0.045))
	_box(x, 33, CELL, 8, beam)
	_box(x, 15, CELL, 12, Color("#10151C"))
	for k in 3:
		var lx := mid + (k - 1) * 175
		_box(lx - 62, 24, 124, 7, Color("#77848D"))
		_box(lx - 58, 30, 116, 4, Color("#FFFADE"))
		draw_colored_polygon(PackedVector2Array([Vector2(lx-55,34),Vector2(lx+55,34),Vector2(lx+120,265),Vector2(lx-120,265)]),Color(0.94,0.97,1,0.04))
	if _brand != null:
		draw_texture_rect(_brand, Rect2(mid - 38, 54, 76, 76), false, Color(1,1,1,0.85))
	_caption(team.name.to_upper(), mid - 114, 149, 228, 20, Color("#EFE9DC"), true)
	_box(x, 163, CELL, 102, Color("#151B24"))
	for k in 14:
		var xx := x + k * (CELL / 14)
		_box(xx, 166, CELL / 14 - 2, 93, Color("#222B36"))
		_box(xx + 2, 168, 1.5, 87, Color(1,1,1,0.09))
		_box(xx, 167, CELL / 14 - 2, 6, accent)
	_box(x, 0, 16, 268, beam)
	_box(x + 1, 0, 3, 262, face)
	_box(x - 2, 149, 22, 116, _color.darkened(0.35))
	_box(x + 2, 154, 2, 106, Color(1,1,1,0.2))
	if i == 1:
		_cage(mid)
	elif i == 2:
		_rack(mid)
	elif i == 3:
		_bench(mid)
	elif i == CLASSROOM:
		_board(mid)
	if i < CLASSROOM:
		var section := ["ringue", "tatame", "fisico", "recup"]
		var level := Facilities.level(team, section[i])
		_box(mid - 242, 180, 52, 47, Color("#0E151E"))
		_caption("0%d" % (i + 1), mid - 240, 211, 48, 30, Color("#F4F5EE"), true)
		for n in 3:
			_box(mid - 236 + n * 14, 217, 11, 4, _color if n < level else Color("#404A55"))
		for n in level:
			_box(mid + 171 + n * 20, 34, 17, 37, _color.darkened(n * 0.11))
			_box(mid + 173 + n * 20, 36, 13, 1, Color("#E2C389"))
			_caption("★", mid + 171 + n * 20, 58, 17, 13, Color("#F8E3B0"), true)


func _cage(mid: float) -> void:
	var lc := Color(0.64,0.68,0.72,0.21)
	for n in 27:
		var x := mid - 224 + n * 15.0
		_line(x, 169, x+62, 272, lc)
		_line(x, 272, x+62, 169, lc)
	for dx: float in [-231.0, 226.0]:
		_box(mid + dx, 160, 14, 119, Color("#0E121B"))
		_box(mid + dx + 2, 175, 9, 52, _color)
	_box(mid - 232, 160, 472, 10, Color("#0C1018"))
	_box(mid - 232, 269, 472, 9, Color("#0C1018"))
	for n in 2:
		_line(mid-238, 300 + n * 70, mid + 236, 300 + n * 70, Color("#727A86"), 2)


func _rack(mid: float) -> void:
	for y in [199,232]:
		_line(mid + 95, y, mid + 226, y, Color("#808996"), 5)
		for n in 5:
			var x := mid + 108.0 + n * 26
			draw_circle(Vector2(x, y-8), 12, Color("#0D1219"))
			draw_circle(Vector2(x, y-8), 7, Color("#303640"))
			draw_circle(Vector2(x, y-8), 2.5, Color("#95989D"))
	for dx in [100,219]:
		_box(mid+dx, 203, 5, 72, Color("#14161A"))
	for n in 3:
		var x := mid - 196 + 36 * n
		draw_arc(Vector2(x, 246),9,PI,TAU,12, Color("#141820"),4)
		draw_circle(Vector2(x, 258), 15, Color("#13191F"))
		_box(x - 12, 250, 24, 3, _color)


func _bench(mid: float) -> void:
	for i in 3:
		var x := mid + 64 + i * 51
		_box(x, 88, 49, 184, Color("#4F5558"))
		_box(x+2, 91, 43, 177, Color("#343C46"))
		for n in 4:
			_box(x+10, 107+5*n, 23, 2, Color("#131A23"))
		_box(x+34, 161, 5, 19, Color("#B9BBB9"))
	for dx in [-97,84]:
		_box(mid + dx, 295, 11, 40, Color("#181E25"))
	_box(mid - 109, 286, 213, 14, Color("#573C31"))
	_box(mid - 109, 284, 213, 6, Color("#AC7957"))
	for i in 2:
		_box(mid + 59 + i*22, 244, 13, 40, Color("#AFD6DB",0.86))
		_box(mid + 61 + i*22, 239, 9, 6, _color)


func _bag(mid: float, swing: float) -> void:
	var x := mid + 79
	var cx := x + swing
	var col := _color.darkened(0.30)
	for dx: float in [-17.0,17.0]:
		_line(x, 27, cx+dx, 103, Color("#121B24"), 4)
		_line(x+1, 27, cx+dx+1, 103, Color("#B1B4B4"), 1.4)
	_shadow(cx, 308, 44)
	_box(cx-27, 102, 54, 174, Color("#15161D"))
	_box(cx-26, 105, 52, 135, col)
	_box(cx-20, 106, 4, 127, Color(1, 1, 1, 0.17))
	_box(cx-13, 106, 7, 127, Color(1, 1, 1, 0.065))
	_box(cx+10, 105, 13, 135, Color(0,0,0,0.24))
	for yy: float in [112.0, 232.0, 262.0]:
		_box(cx-26, yy, 52, 4, Color("#131820",0.76))
	for n in 17:
		_line(cx + 16, 110 + n * 7, cx + 19, 113 + n * 7, Color(1, 1, 1, 0.31), 1.4)
	_box(cx-24, 119, 48, 24, Color("#161A22"))
	_caption(team.short.to_upper(), cx-22, 138, 44, 19, Color("#EAE8DF"), true)


func _people(i: int) -> void:
	var mid := _x(i)
	var r: Rig2D = actors[i]
	if i == CLASSROOM:
		_lesson(mid, r)
		return
	var pose := r.stance()
	var origin := mid - 32.0
	var g := ACTOR
	var u := 29.0
	var f: Fighter = members[i]
	var rest := i == 3 or (w.is_user_fighter(f) and not Session.blocked(w, f).is_empty())
	var cycle := _time * (1.12 if i == 0 else 0.89)
	var p := fposmod(cycle, 1.0)
	if rest:
		pose.merge({"na_s":15.0, "fa_s":18.0, "na_e":19.0, "fa_e":20.0, "torso":3.0, "head":5.0*sin(_time*1.7)}, true)
		if i == 3:
			pose.merge({"nl_h":86.0, "nl_k":93.0, "fl_h":96.0, "fl_k":105.0, "torso":18.0, "na_s":29.0, "na_e":43.0, "fa_s":31.0, "fa_e":33.0}, true)
			origin = mid - 25
		if i == 0:
			_bag(mid, 1.8 * sin(_time))
	elif i in [0, 1]:
		var strikes := ["jab", "direto", "jab_finta", "gancho_pivo"]
		var key: String = strikes[int(cycle) % strikes.size()]
		var contact := FightStage2D._contact_time(key)
		_mat._keyed(pose, r, 1.0, _mat._strike_keys(key, r, "head", 1.0), p, true)
		var wobble := 13.0 * maxf(0.0, sin((p - contact) * 5.5)) if p > contact else 0.0
		if i == 0:
			_bag(mid, wobble)
		else:
			origin = mid - 71.0
			helper.pose = helper.stance()
			helper.pose.merge({"na_s":83.0, "na_e":107.0, "fa_s":70.0, "fa_e":125.0, "torso":7.0-wobble*0.4}, true)
			var x := mid + 83.0
			_shadow(x, g, 64)
			helper.draw(self, x, g, u)
			var hands := helper.joints(x, g, u)
			for key_hand in ["fa_wr", "na_wr"]:
				var pad: Vector2 = hands[key_hand] - Vector2(2, 4)
				draw_circle(pad, 12.5, Color("#16171B"), true, -1.0, true)
				draw_circle(pad, 10.0, _color, true, -1.0, true)
				draw_circle(pad, 7.0, Color("#30343D"), true, -1.0, true)
				draw_circle(pad, 3.0, Color("#EFE6CF"))
	else:
		var dip := pow(0.5 - 0.5 * cos(_time * 2.24), 1.5)
		pose.merge({"nl_h":12.0+71.0*dip, "nl_k":21.0+76*dip, "fl_h":6.0+63*dip, "fl_k":20.0+68*dip,
			"na_s":53.0+24.0*dip, "na_e":110.0, "fa_s":58.0+16*dip, "fa_e":105.0, "torso":6+27*dip, "crouch":0.0}, true)
	r.pose = pose
	if i == 2 and not rest:
		# O quadril recua enquanto os pés permanecem sob a mesma carga.
		var feet := r.joints(origin, g, u)
		origin += mid - 15.0 - (feet.nl_an.x + feet.fl_an.x) * 0.5
	_shadow(origin, g, 61)
	r.draw(self, origin, g, u)


func _avatar() -> void:
	var pos := player
	var u := lerpf(27.5, 33.0, (pos.y - FAR) / (NEAR - FAR))
	var swing := sin(_gait) * _step
	var stride := cos(_gait) * _step
	coach.dir = _direction
	coach.pose = {"na_s":11.0-22*swing,"fa_s":13.0+22*swing,"na_e":15.0+8*swing,"fa_e":16.0-8*swing,
		"nl_h":11.0+23*swing,"fl_h":-4.0-23*swing,"nl_k":9.0+31*maxf(0,-stride),"fl_k":9.0+31*maxf(0,stride),
		"torso":3.0+3*_step,"head":sin(_time*1.3)*2.0,"tw":7.0*stride,"x":0.0,"y":0.0,"rot":0.0}
	_shadow(pos.x, pos.y, 62.0)
	coach.draw(self, pos.x, pos.y, u)
	var y := (coach.joints(pos.x, pos.y, u).head as Vector2).y - 26.0
	draw_colored_polygon(PackedVector2Array([Vector2(pos.x-8,y-9),Vector2(pos.x+8,y-9),Vector2(pos.x,y)]),Color("#F7BF50"))
	_caption(I18n.t("VOCÊ"),pos.x-38,y-14,76,17,Color("#FFE7AF"),true)
	if walking:
		draw_arc(destination, 12.0, 0.0, TAU, 20, Color("#F7BF50"), 3.0, true)


func _draw() -> void:
	if _mat == null or size.x < 4 or size.y < 4:
		return
	var zoom := size.y / H
	var extent := size.x * 0.5 / zoom
	var center := _x(1) if show_pair else cam
	# O contorno do Rig2D repõe sua própria transformação ao terminar.
	var view := Transform2D(0.0, Vector2.ONE * zoom, 0.0, Vector2(size.x * 0.5 - zoom * center, 0))
	draw_set_transform_matrix(view)
	helper.view = view
	teacher.view = view
	coach.view = view
	_floor(center, extent)
	for i in AREAS.size():
		if absf(_x(i) - center) < extent + 0.5 * CELL:
			_wall(i)
	if show_pair:
		var origin := _x(1) - 32.5 * _camera_bias
		for rig: Rig2D in _mat.rigs:
			_shadow(origin + 32.5 * rig.px, 354.0, 72.0)
		for rig: Rig2D in _mat.rigs:
			rig.view = view
			rig.draw(self, origin, 354.0, 32.5)
		if spar:
			_box(center - extent + 10, 10, 86, 40, Color("#10131C", 0.92))
			_caption(Fmt.clock(maxf(0.0, Session.SECONDS - _last_frame)), center - extent + 10, 40, 86, 27, Color.WHITE, true)
			_box(center - extent, H - 10, 2 * extent * float(_played) / maxi(1, _beats.size()), 10, Color("#E93936"))
	else:
		for i in AREAS.size():
			if absf(_x(i) - cam) < extent + 183.0:
				actors[i].view = view
				_people(i)
		_avatar()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## O rosto, a roupa e a orientação de quem conduz a aula acompanham a
## pessoa escolhida na comissão. Não há sorteio da carreira para a sala.
func change_instructor(s: Dictionary) -> void:
	instructor = s
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([team.id, w.seed, "aulas"])
	teacher = Rig2D.referee(rng)
	if not s.is_empty():
		var look := {"staff_role": s.role, "fem": int(s.get("fem", false))}
		teacher.face = FaceGen.features(int(s.get("face", 1)), int(s.get("eth", 1)), int(s.get("age", 40)), look)
		teacher.skin = teacher.face.skin
		teacher.hair = teacher.face.get("hair", Color("#2A1D16"))
		teacher.beard = teacher.face.get("beard_col", teacher.hair)
		teacher._read_face()
	teacher.dress_staff("medico" if s.get("role", "") == "fisio" else "tecnico")
	teacher.shirt = Color("#323944") if s.get("role", "") != "fisio" else Color("#227879")
	teacher.shorts = Color("#171920")
	teacher.trim = _color
	teacher.dir = -1.0
	queue_redraw()


func _board(mid: float) -> void:
	var x := mid - 32.0
	var ink := Color("#202732")
	var light := Color("#DEE5E5")
	var lvl := Facilities.level(team, "video")
	for dx in [-84, 84]:
		_box(x + dx, 192, 7, 88, Color("#101318"))
		_box(x + dx - 9, 277, 25, 4, ink)
	_box(x - 139, 81, 278, 161, ink)
	_box(x - 136, 84, 272, 154, Color("#53646B"))
	_box(x - 134, 86, 268, 149, Color("#101B23") if lvl > 0 else Color("#21403D"))
	_box(x - 134, 86, 268, 24, _color.darkened(0.24))
	_caption(I18n.t("ANÁLISE TÁTICA"), x - 122, 104, 242, 17, light)
	var cx := x - 57.0
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var b := a + TAU / 8.0
		_line(cx + 54*cos(a), 172 + 54*sin(a), cx + 54*cos(b), 172 + 54*sin(b), light, 2.6)
	draw_arc(Vector2(cx, 172), 23, 0, TAU, 32, Color("#71858C"), 1.4, true)
	var cycle := _time * 1.45
	for i in 2:
		var tint := Color("#77CAFF") if i else Color("#FF5263")
		for p in 7:
			var phase := cycle - p * 0.11 + PI * i
			var xx := cx + (23 + 7 * cos(cycle)) * cos(phase)
			var yy := 172 + 20 * sin(phase)
			draw_circle(Vector2(xx, yy), 7.0 if p == 0 else 2.4, Color(tint, 1.0 - 0.12*p), true, -1, true)
	for y in 3:
		_box(x + 18, 127 + y*25, 81, 7, Color("#384B58"))
		_box(x + 18, 127 + y*25, 36 + 17 * y, 7, light if y else _color)
	if lvl > 0:
		_box(x + 18, 209, 85, 3, Color("#677882"))
		_box(x + 18, 209, fposmod(_time * 12.0, 85), 3, _color)
		_box(x + 17 + fposmod(_time * 12.0, 85), 206, 4, 9, light)
		_box(x + 121, 237, 4, 2, Color("#67D9A9"))


func _lesson(mid: float, r: Rig2D) -> void:
	var g := ACTOR
	var cycle := sin(_time * 1.8)
	teacher.pose = teacher.stance()
	teacher.pose.merge({"na_s": 62.0 + 14*cycle, "na_e": 18.0 - 8*cycle,
		"fa_s": 9.0, "fa_e": 49.0, "nl_h": 9.0, "fl_h": -3.0, "nl_k": 12.0,
		"fl_k": 8.0, "torso": 3.0, "head": 8*cycle}, true)
	teacher.talk = absf(sin(_time * 10.0)) * maxf(0.0, cycle)
	_shadow(mid + 109, g, 56)
	teacher.draw(self, mid + 109, g, 29)
	for dx in [-74, -18]:
		_box(mid + dx, 288, 6, 56, Color("#171B26"))
	_box(mid - 84, 286, 82, 8, Color("#7D503B"))
	_box(mid - 84, 284, 82, 3, Color("#D7A678"))
	r.pose = r.stance()
	r.pose.merge({"nl_h": 87.0, "nl_k": 94.0, "fl_h": 96.0, "fl_k": 104.0,
		"torso": 8.0, "na_s": 35.0, "na_e": 26.0, "fa_s": 32.0, "fa_e": 29.0,
		"head": -12.0 + sin(_time * 3.7) * 3.0}, true)
	_shadow(mid - 45, g, 58)
	r.draw(self, mid - 45, g, 29)
