extends Node3D
## Câmeras da transmissão: diretor virtual, câmeras fixas que acompanham (como as robóticas do estúdio),
## seguir alguém, vista de cima com recorte, voo livre e as do participante (terceira e primeira pessoa).

enum Mode { DIRETOR, FIXA, SEGUIR, CIMA, LIVRE, TERCEIRA, PRIMEIRA }
const Body = preload("res://scripts/actors/human_builder.gd")
const NAMES := ["Diretor automático", "Câmera fixa", "Seguir participante", "Casa vista de cima", "Câmera livre", "Terceira pessoa", "Primeira pessoa"]

signal shot_changed(nome: String)

var cam := Camera3D.new()
var mode := Mode.CIMA
var house: Node3D
var layout: OfficeLayout
var s: RefCounted
var stage: RefCounted
var avatars: Dictionary = {}
var points: Array = []
var point_i := 0
var subject := -1              # quem a câmera segue
var conv_id := -1              # conversa que o diretor escolheu
var label := ""
var yaw := 0.6
var pitch := -0.95
var dist := 26.0
var target := Vector3(22, 0, 16)
var fly := Vector3(22, 6, 30)
var blocked := false           # interface aberta: não gira nem anda
var _t := 0.0
var _next := 0.0
var _kind := ""
var _last_sp := -1
var _pos := Vector3(22, 20, 40)
var _look := Vector3(22, 0, 16)
var _fov := 45.0
var _side := 1.0
var _cut := false
var _drag := 0
var _dof := CameraAttributesPractical.new()
var _key := SpotLight3D.new()    # luz de retrato: modela o rosto como refletor de estúdio, só nas pessoas
var _rim := SpotLight3D.new()    # contraluz que separa o cabelo do fundo
var _seen: Dictionary = {}     # conversa -> já mostrada (evita ficar preso)


func _ready() -> void:
	cam.near = 0.08
	cam.far = 500.0
	cam.fov = 45.0
	cam.attributes = _dof
	add_child(cam)
	cam.make_current()
	for l: SpotLight3D in [_key, _rim]:
		l.light_cull_mask = Body.BODY_LAYER
		l.spot_angle = 34.0
		l.spot_angle_attenuation = 1.4
		l.spot_attenuation = 0.8
		l.light_bake_mode = Light3D.BAKE_DISABLED
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
	_key.light_size = 0.16
	_key.light_specular = 0.55
	_key.light_color = Color("#fff0df")
	_key.shadow_bias = 0.02
	_key.shadow_normal_bias = 0.6
	_key.shadow_blur = 1.6
	_rim.light_specular = 0.6
	_rim.shadow_bias = 0.02
	_rim.shadow_normal_bias = 0.6
	_rim.light_color = Color("#e4ecff")


func setup(season: RefCounted, st: RefCounted, h: Node3D, av: Dictionary) -> void:
	s = season
	stage = st
	house = h
	avatars = av
	layout = season.space.layout
	points = h.camera_points()
	if layout != null:
		target = Vector3(layout.W * 0.5, 0, layout.D * 0.5)
		fly = target + Vector3(0, 7, 14)
	set_mode(mode)


func set_mode(m: int) -> void:
	mode = m as Mode
	_t = 0.0
	_next = 0.0
	_cut = true
	_kind = ""
	if house != null:
		house.set_cutaway(mode == Mode.CIMA)
	_dof.dof_blur_far_enabled = false
	if mode == Mode.FIXA and not points.is_empty():
		_name(points[point_i]["nome"])
	else:
		_name(NAMES[mode])


func _name(n: String) -> void:
	if n != label:
		label = n
		shot_changed.emit(n)


func show_point(i: int) -> void:
	point_i = wrapi(i, 0, points.size())
	set_mode(Mode.FIXA)


func follow(p: int) -> void:
	subject = p
	set_mode(Mode.SEGUIR)
	_name("Seguindo " + s.cast[p].apelido)


func _unhandled_input(e: InputEvent) -> void:
	if blocked:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_drag = 1 if e.pressed else 0
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = 2 if e.pressed else 0
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(1.6, dist * 0.88)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(60.0, dist * 1.13)
	elif e is InputEventMouseMotion and _drag > 0:
		if _drag == 1:
			yaw -= e.relative.x * 0.005
			pitch = clampf(pitch - e.relative.y * 0.004, -1.5, 0.5)
		elif mode == Mode.CIMA:
			var b := Basis(Vector3.UP, yaw)
			target -= (b.x * e.relative.x + b.z * e.relative.y) * dist * 0.0016


func _process(dt: float) -> void:
	if house == null:
		return
	_t += dt
	match mode:
		Mode.DIRETOR: _director(dt)
		Mode.FIXA: _fixed(dt)
		Mode.SEGUIR: _follow(dt)
		Mode.CIMA: _top(dt)
		Mode.LIVRE: _fly(dt)
		Mode.TERCEIRA: _third(dt)
		Mode.PRIMEIRA: _first(dt)
	var k := 1.0 if _cut else 1.0 - exp(-7.0 * dt)
	cam.position = cam.position.lerp(_pos, k)
	var cur := -cam.basis.z
	var want := (_look - cam.position).normalized()
	if want.length() > 0.5 and absf(want.y) < 0.999:
		var dir := want if _cut else cur.slerp(want, 1.0 - exp(-6.0 * dt)) if cur.dot(want) > -0.98 else want
		cam.look_at(cam.position + dir)
	cam.fov = _fov if _cut else lerpf(cam.fov, _fov, 1.0 - exp(-4.0 * dt))
	if mode in [Mode.DIRETOR, Mode.SEGUIR] and _kind != "robo":
		# operador de verdade respira: balanço de fração de grau
		var a := deg_to_rad(cam.fov / 45.0 * 0.16)
		cam.rotate_object_local(Vector3.RIGHT, a * (sin(_t * 0.93) + 0.5 * sin(_t * 2.31 + 1.0)))
		cam.rotate_object_local(Vector3.UP, a * (sin(_t * 0.71 + 2.0) + 0.5 * sin(_t * 1.87)))
	_portrait(dt)
	_cut = false
	house.set_focus(target if mode == Mode.CIMA else Vector3(cam.position.x, 0, cam.position.z))


func _portrait(dt: float) -> void:
	## A luz de rosto só entra no plano fechado e acompanha o eixo da câmera, sempre do lado oposto ao da sombra.
	var d := cam.position.distance_to(_look)
	var on: float = clampf(1.0 - (d - 2.6) / 2.2, 0.0, 1.0) if mode in [Mode.DIRETOR, Mode.SEGUIR, Mode.TERCEIRA] else 0.0
	var night: float = house.get("_night") if house.get("_night") != null else 0.0
	var e := lerpf(0.55, 0.85, night) * on
	_key.light_energy = e if _cut else lerpf(_key.light_energy, e, 1.0 - exp(-4.0 * dt))
	_rim.light_energy = _key.light_energy * 1.25
	_key.visible = _key.light_energy > 0.02
	_rim.visible = _key.visible
	if not _key.visible:
		return
	_key.shadow_enabled = int(GraphicsQuality.current().get("limite_sombras_locais", 0)) > 0
	_rim.shadow_enabled = _key.shadow_enabled
	var back := (cam.position - _look).normalized()
	var side := Vector3.UP.cross(back).normalized() * _side
	var from := _look + (back * 0.80 + side * 0.85 + Vector3.UP * 0.72).normalized() * 2.1
	var behind := _look + (-back * 0.85 - side * 0.55 + Vector3.UP * 0.80).normalized() * 1.9
	_key.spot_range = 4.6
	_rim.spot_range = 3.8
	if from.distance_to(_look) > 0.1 and side.length() > 0.5:
		_key.look_at_from_position(from, _look, Vector3.UP)
		_rim.look_at_from_position(behind, _look, Vector3.UP)


func _head(i: int) -> Vector3:
	if avatars.has(i) and is_instance_valid(avatars[i]):
		return avatars[i].head_pos()
	return s.pos_at(s.cast[i]) + Vector3(0, 1.6, 0)


func clear_reach(from: Vector3, to: Vector3) -> Vector3:
	## Até onde a câmera pode recuar sem atravessar parede.
	if layout == null:
		return to
	var n := int(ceil(Vector2(from.x - to.x, from.z - to.z).length() / 0.15))
	var room := layout.room_at(from)
	var last := from
	for i in range(1, n + 1):
		var p := from.lerp(to, float(i) / n)
		var r := layout.room_at(p)
		if r != room:
			if layout._edge_kind(room, r) != "":
				return from.lerp(last, 0.9)
			room = r
		last = p
	return to


# ------------------------------------------------------------------ diretor virtual

func worth(c: Dictionary) -> float:
	## Quanto uma conversa interessa agora: força do que acontece, clima, gente conhecida, novidade.
	var d: Dictionary = preload("res://scripts/reality/sim/defs.gd").db().inter_by[c["inter"]]
	if stage.lights_out(c):
		return -9.0
	var v := float(d["forca"]) * (1.35 if not c["ok"] and d["cat"] in ["conflito", "romance"] else 1.0)
	v += {"romance": 0.25, "conflito": 0.35, "estrategia": 0.2, "fofoca": 0.18, "emocional": 0.15}.get(d["cat"], 0.0)
	if s.now < float(c["t0"]) or float(c["t1"]) - s.now < 1.5 or c["lines"].is_empty():
		v -= 1.0
	v += s.audience.seen[c["a"]] * 0.004 + s.audience.seen[c["b"]] * 0.004
	v -= float(_seen.get(c["id"], 0.0)) * 0.02
	return v


func _director(dt: float) -> void:
	if _t > _next or (conv_id >= 0 and not s.convs.has(conv_id)):
		var best := -1
		var bv := 0.12
		for k: int in s.convs:
			var v := worth(s.convs[k]) + (0.18 if k == conv_id else 0.0)
			if v > bv:
				bv = v
				best = k
		if best != conv_id or _t > _next:
			conv_id = best
			_t = 0.0
			_kind = ""
			_next = randf_range(9.0, 15.0)
			if best < 0:
				_wander()
	if conv_id >= 0 and s.convs.has(conv_id):
		_seen[conv_id] = float(_seen.get(conv_id, 0.0)) + dt
		_conversation(s.convs[conv_id])
	elif subject >= 0:
		_track_point(subject)


func _wander() -> void:
	## Sem conversa boa: passeia por quem está fazendo alguma coisa à vista.
	var l: Array = s.inside.filter(func(o: int) -> bool: return not (s.cast[o].act.get("id", "") in ["banho", "banheiro", "passar_mal"]))
	if l.is_empty():
		return
	subject = l[randi() % l.size()]
	_next = randf_range(5.0, 8.0)
	_cut = true


func _best_point(p: Vector3, room: String) -> Dictionary:
	var best := {}
	var bv := INF
	for c: Dictionary in points:
		if c["sala"] != room:
			continue
		var d: float = c["pos"].distance_to(p)
		if d < 1.2:
			continue
		if d < bv:
			bv = d
			best = c
	return best


func _track_point(i: int) -> void:
	var h := _head(i)
	var c := _best_point(h, s.cast[i].room)
	if c.is_empty():
		_orbit(i, 3.0)
		return
	_pos = c["pos"]
	_look = h - Vector3(0, 0.35, 0)
	_fov = clampf(rad_to_deg(2.0 * atan(1.5 / maxf(1.0, _pos.distance_to(h)))), 14.0, 48.0)
	_name(c["nome"])


func _conversation(c: Dictionary) -> void:
	var sp: int = stage.speaker(c)
	if sp < 0:
		sp = c["a"]
	if _kind == "" or (sp != _last_sp and _t > 2.2) or _t > 7.0:
		var opts := ["dois", "ombro", "perto", "robo"] if c["who"].size() <= 2 else ["robo", "dois", "perto"]
		if _kind == "":
			opts = ["robo", "dois"]
		opts.erase(_kind)
		_kind = opts[randi() % opts.size()]
		_side = 1.0 if randf() < 0.5 else -1.0
		_last_sp = sp
		if _t > 2.2:
			_t = 0.0
		_cut = true
		_frame(c, sp)
	elif _kind in ["robo", "perto"]:
		_frame(c, _last_sp)


func _frame(c: Dictionary, sp: int) -> void:
	var a := _head(sp)
	var lis: int = c["b"] if sp != c["b"] else c["a"]
	var b := _head(lis)
	var mid := (a + b) * 0.5
	var ax := b - a
	ax.y = 0.0
	if ax.length() < 0.3:
		ax = Vector3(0.6, 0, 0)
	var n := Vector3(-ax.z, 0, ax.x).normalized() * _side
	var room: String = c["room"]
	if _kind != "robo":
		_name(s.space.room_name(room))
	_dof.dof_blur_far_enabled = _kind in ["ombro", "perto"]
	match _kind:
		"dois":
			var w := maxf(1.9, ax.length() * 1.25)
			var p := mid + n * w + Vector3(0, 0.12, 0)
			var q := clear_reach(mid, p)
			if q.distance_to(mid) < 1.25:
				_side = -_side
				q = clear_reach(mid, mid - n * w + Vector3(0, 0.12, 0))
			if q.distance_to(mid) < 1.1:
				_kind = "robo"
				_frame(c, sp)
				return
			_pos = q
			_look = mid - Vector3(0, 0.18, 0)
			_fov = 42.0
		"ombro":
			var back := ax.normalized()
			var p := b + back * 0.75 + n * 0.42 + Vector3(0, 0.14, 0)
			var q := clear_reach(b, p)
			if q.distance_to(b) < 0.6:
				_kind = "robo"
				_frame(c, sp)
				return
			_pos = q
			_look = a - Vector3(0, 0.08, 0)
			_fov = 34.0
		"perto":
			var f := (ax.normalized() + n * 0.55).normalized()
			_pos = clear_reach(a, a + f * 1.35 + Vector3(0, 0.03, 0))
			if _pos.distance_to(a) < 0.8:
				_kind = "robo"
				_frame(c, sp)
				return
			_look = a - Vector3(0, 0.06, 0)
			_fov = 32.0
		_:
			var pt := _best_point(mid, room)
			if pt.is_empty():
				_kind = "dois"
				var p2 := clear_reach(mid, mid + n * 2.4 + Vector3(0, 0.5, 0))
				_pos = p2
				_look = mid
				_fov = 45.0
				return
			_pos = pt["pos"]
			_look = mid - Vector3(0, 0.25, 0)
			_fov = clampf(rad_to_deg(2.0 * atan((0.9 + ax.length() * 0.5) / maxf(1.0, _pos.distance_to(mid)))), 14.0, 50.0)
			_name(pt["nome"])
	_dof.dof_blur_far_distance = _pos.distance_to(a) + 1.6
	_dof.dof_blur_far_transition = 3.0
	_dof.dof_blur_amount = 0.06


# ------------------------------------------------------------------ outras câmeras

func _fixed(_dt: float) -> void:
	if points.is_empty():
		return
	var c: Dictionary = points[point_i]
	_pos = c["pos"]
	_look = c["look"]
	_fov = clampf(float(c["fov"]) * clampf(dist / 26.0, 0.35, 1.2), 14.0, 80.0)


func _orbit(i: int, r: float) -> void:
	var h := _head(i)
	var off := Vector3(sin(yaw) * cos(pitch * 0.35), -sin(pitch * 0.35), cos(yaw) * cos(pitch * 0.35)) * r
	_pos = clear_reach(h, h + off)
	_pos.y = clampf(_pos.y, 0.4, 2.7)
	_look = h - Vector3(0, 0.12, 0)
	_fov = 45.0


func _follow(_dt: float) -> void:
	if subject < 0 or not s.cast[subject].in_house():
		set_mode(Mode.DIRETOR)
		return
	if s.cast[subject].act.get("id", "") in ["banho", "banheiro", "passar_mal"]:
		_track_point(subject)
		return
	_orbit(subject, clampf(dist * 0.13, 1.4, 6.0))


func _top(dt: float) -> void:
	if not blocked:
		var b := Basis(Vector3.UP, yaw)
		var m := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") if s == null or s.player < 0 else Vector2.ZERO
		if Input.is_key_pressed(KEY_A): m.x -= 1
		if Input.is_key_pressed(KEY_D): m.x += 1
		if Input.is_key_pressed(KEY_W): m.y -= 1
		if Input.is_key_pressed(KEY_S): m.y += 1
		target += (b.x * m.x + b.z * m.y) * dt * dist * 0.7
		if Input.is_key_pressed(KEY_Q): yaw += dt * 1.4
		if Input.is_key_pressed(KEY_E) and (s == null or s.player < 0): yaw -= dt * 1.4
	var pt := clampf(pitch, -1.45, -0.45)
	var d := maxf(dist, 7.0)
	_pos = target + Vector3(sin(yaw) * cos(pt), -sin(pt), cos(yaw) * cos(pt)) * d
	_look = target
	_fov = 42.0


func _fly(dt: float) -> void:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	if not blocked:
		var v := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): v -= b.z
		if Input.is_key_pressed(KEY_S): v += b.z
		if Input.is_key_pressed(KEY_A): v -= b.x
		if Input.is_key_pressed(KEY_D): v += b.x
		if Input.is_key_pressed(KEY_E): v += Vector3.UP
		if Input.is_key_pressed(KEY_Q): v -= Vector3.UP
		fly += v * dt * (9.0 if Input.is_key_pressed(KEY_SHIFT) else 3.5)
	_pos = fly
	_look = fly - b.z
	_fov = 55.0


func _third(_dt: float) -> void:
	if s.player < 0:
		return
	if s.cast[s.player].conv >= 0 and s.convs.has(s.cast[s.player].conv) and s.convs[s.cast[s.player].conv]["t0"] <= s.now:
		var c: Dictionary = s.convs[s.cast[s.player].conv]
		var o: int = c["b"] if c["a"] == s.player else c["a"]
		var a := _head(s.player)
		var h := _head(o)
		var ax := (a - h)
		ax.y = 0
		var n := Vector3(-ax.z, 0, ax.x).normalized()
		_pos = clear_reach(a, a + ax.normalized() * 0.9 + n * 0.55 + Vector3(0, 0.18, 0))
		_look = h - Vector3(0, 0.1, 0)
		_fov = 42.0
		return
	var h := _head(s.player)
	var pt := clampf(pitch * 0.5, -0.9, 0.35)
	var off := Vector3(sin(yaw) * cos(pt), -sin(pt), cos(yaw) * cos(pt)) * clampf(dist * 0.12, 1.8, 5.0)
	_pos = clear_reach(h, h + off)
	_pos.y = clampf(_pos.y, 0.3, 2.9)
	_look = h
	_fov = 55.0


func _first(_dt: float) -> void:
	if s.player < 0:
		return
	var h := _head(s.player)
	var b := Basis.from_euler(Vector3(clampf(pitch + 0.6, -1.2, 1.2), yaw, 0))
	_pos = h - b.z * 0.16 + Vector3(0, 0.04, 0)
	_look = _pos - b.z
	_fov = 68.0
	_cut = true
