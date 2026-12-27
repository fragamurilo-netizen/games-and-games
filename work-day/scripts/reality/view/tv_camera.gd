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
var _exchange := -1
var _focus_id := -1
var _axis := 1.0
var _pos := Vector3(22, 20, 40)
var _look := Vector3(22, 0, 16)
var _fov := 45.0
var _side := 1.0
var _cut := false
var _drag := 0
var _dof := CameraAttributesPractical.new()
var _fill := SpotLight3D.new()
var _key := SpotLight3D.new()    # luz de retrato: modela o rosto como refletor de estúdio, só nas pessoas
var _rim := SpotLight3D.new()    # contraluz que separa o cabelo do fundo
var _dwell := 0.0
var _air: Dictionary = {}
var _last_show := ""
var _azimuth := 0.0
var _seen: Dictionary = {}     # conversa -> já mostrada (evita ficar preso)


func _ready() -> void:
	cam.near = 0.08
	cam.far = 500.0
	cam.fov = 45.0
	cam.attributes = _dof
	add_child(cam)
	cam.make_current()
	for l: SpotLight3D in [_key, _rim, _fill]:
		l.light_cull_mask = Body.BODY_LAYER
		l.spot_angle = 34.0
		l.spot_angle_attenuation = 1.4
		l.spot_attenuation = 0.8
		l.light_bake_mode = Light3D.BAKE_DISABLED
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
	_fill.light_specular = 0.06
	_fill.light_color = Color("#ffefdf")
	_fill.spot_angle = 58.0
	_fill.spot_angle_attenuation = 0.76
	_fill.spot_attenuation = 0.55
	_fill.spot_range = 9.0
	_key.light_size = 0.19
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
	conv_id = -1
	subject = -1
	_seen.clear()
	_air.clear()
	_last_show = ""
	layout = season.space.layout
	points = h.camera_points()
	if layout != null:
		target = Vector3(layout.W * 0.5, 0, layout.D * 0.5)
		fly = target + Vector3(0, 7, 14)
	set_mode(mode)


func set_mode(m: int) -> void:
	if s != null and s.confined() and m not in [Mode.PRIMEIRA, Mode.TERCEIRA]:
		m = Mode.TERCEIRA
	mode = m as Mode
	_exchange = -1
	_t = 0.0
	_next = 0.0
	_dwell = 0.0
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
	if s.confined(): return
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


func _portrait(dt: float, replay := false) -> void:
	## A luz de rosto só entra no plano fechado e acompanha o eixo da câmera, sempre do lado oposto ao da sombra.
	var d := cam.position.distance_to(_look)
	var on: float = clampf(1.0 - (d - 2.6) / 2.2, 0.0, 1.0) if replay or mode in [Mode.DIRETOR, Mode.SEGUIR, Mode.TERCEIRA] else 0.0
	var night: float = house.get("_night") if house.get("_night") != null else 0.0
	var broad := (1.0 - smoothstep(6.4, 12.0, d)) if mode not in [Mode.CIMA, Mode.LIVRE] or replay else 0.0
	var power := broad * lerpf(0.83, 0.6, night) * (1.0 - 0.54 * on)
	if _kind == "pista" and mode == Mode.DIRETOR: power *= 1.68
	_fill.light_energy = power if _cut else lerpf(_fill.light_energy, power, 1.0 - exp(-5.0 * dt))
	_fill.visible = _fill.light_energy > 0.015
	if _fill.visible:
		var src := _look + cam.global_basis * Vector3(-0.78, 1.18, 3.75)
		_fill.look_at_from_position(src, _look, Vector3.UP)
	var e := lerpf(0.82, 0.93, night) * on
	if _exchange >= 0 and mode == Mode.TERCEIRA:
		e *= 1.32
	if replay: e *= 1.7
	if _kind == "pista" and mode == Mode.DIRETOR: e += 0.38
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


func frame_replay(eye: Vector3, front: Vector3, angle: float, distance: float, partner: Vector3) -> void:
	_look = eye - Vector3.UP * 0.12
	var best := -INF
	for arc: float in [angle, -angle, 0.0, 1.05, -1.05, 1.38, -1.38]:
		var dir := front.rotated(Vector3.UP, arc)
		var end := clear_reach(eye, eye + dir * (distance + 0.32))
		var reach := clampf(eye.distance_to(end) - 0.32, 0.22, distance)
		var point := eye + dir * reach + Vector3.UP * 0.055
		var score := reach - 0.1 * absf(angle - arc)
		if partner.is_finite() and Geometry3D.get_closest_point_to_segment(partner, eye, point).distance_to(partner) < 0.42:
			score -= 1.0
		if score > best:
			best = score
			_pos = point
	cam.position = _pos
	cam.look_at(_look)
	cam.fov = clampf(rad_to_deg(2.0 * atan(0.455 / cam.position.distance_to(_look))), 31.0, 66.0)
	_cut = true
	_portrait(0.0, true)
	house.set_focus(_look)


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
	if stage.lights_out(c) or s.social.reserved(c.inter):
		return -9.0
	var v := float(d["forca"]) * (1.35 if not c["ok"] and d["cat"] in ["conflito", "romance"] else 1.0)
	v += {"romance": 0.25, "conflito": 0.35, "estrategia": 0.2, "fofoca": 0.18, "emocional": 0.15}.get(d["cat"], 0.0)
	if s.now < float(c["t0"]) or float(c["t1"]) - s.now < 1.5 or c["lines"].is_empty():
		v -= 1.0
	v += minf(0.13, (s.audience.seen[c.a] + s.audience.seen[c.b]) * 0.004)
	if c.get("marco", "") in ["versao", "encontro"] or c.get("clima", "") == "reparo": v += 0.16
	if c.a in s.nominated or c.b in s.nominated: v += 0.09
	v -= minf(0.48, (float(_air.get(c.a, 0.0)) + float(_air.get(c.b, 0.0))) * 0.018)
	v -= float(_seen.get(c["id"], 0.0)) * 0.02
	return v


func _public(i: int) -> bool:
	if i < 0 or i not in s.inside: return false
	var p: RefCounted = s.cast[i]
	if p.act.get("id", "") in ["banho", "banheiro", "passar_mal"]: return false
	if p.conv < 0 or not s.convs.has(p.conv): return true
	var c: Dictionary = s.convs[p.conv]
	return not stage.lights_out(c) and not s.social.reserved(c.inter)


func _director(dt: float) -> void:
	_dwell += dt
	var stale: bool = not _public(subject) if conv_id < 0 else not s.convs.has(conv_id) or not _public(s.convs[conv_id].a) or not _public(s.convs[conv_id].b)
	if _dwell >= _next or stale:
		for i: int in _air: _air[i] *= exp(-_dwell / 39.0)
		for k: int in _seen:
			if not s.convs.has(k): _seen.erase(k)
		var best := -1
		var bv := 0.12
		for k: int in s.convs:
			var c: Dictionary = s.convs[k]
			if not _public(c.a) or not _public(c.b): continue
			var v := worth(c) - (0.13 if k == conv_id else 0.0)
			if v > bv:
				bv = v
				best = k
		var show := ""
		if s.party != "": show = "%s/%s/%s" % [s.party, s.party_def.get("inicio", 0), s.party_def.get("ato", 0)]
		var floor_id := _candidate(true) if show != "" and show != _last_show and bv < 1.22 else -1
		if floor_id >= 0:
			best = -1
			_last_show = show
		conv_id = best
		_dwell = 0.0
		_t = 0.0
		_kind = ""
		_cut = true
		_dof.dof_blur_far_enabled = false
		_next = randf_range(9.0, 15.0)
		if best < 0:
			subject = floor_id if floor_id >= 0 else _candidate(false)
			_next = randf_range(5.0, 8.0)
			if _on_floor(subject):
				_kind = "pista"
				_azimuth = avatars[subject].rotation.y
		else:
			subject = -1
	if conv_id >= 0 and s.convs.has(conv_id):
		_seen[conv_id] = float(_seen.get(conv_id, 0.0)) + dt
		for i: int in s.convs[conv_id].who: _air[i] = float(_air.get(i, 0.0)) + dt
		_conversation(s.convs[conv_id])
	elif subject >= 0:
		_air[subject] = float(_air.get(subject, 0.0)) + dt
		if _kind == "pista" and _on_floor(subject) and _dance_shot(): return
		_kind = ""
		_track_point(subject)
	else:
		_pos = target + Vector3(4, 14, 20)
		_look = target
		_fov = 58
		_name("Casa")


func _on_floor(i: int) -> bool:
	if i < 0 or s.party == "" or not avatars.has(i) or not avatars[i].visible: return false
	var p: RefCounted = s.cast[i]
	return p.conv < 0 and p.room == "F" and p.act.get("id", "") in ["dj", "dancar"] and p.act.ini <= s.now


func _candidate(party_only: bool) -> int:
	var who := -1
	var best := -INF
	for i: int in s.inside:
		if not _public(i) or (party_only and not _on_floor(i)): continue
		var p: RefCounted = s.cast[i]
		var score := randf() * 0.58 - minf(0.72, 0.055 * float(_air.get(i, 0.0)))
		if p.act.has("dupla"): score += 0.23
		if _on_floor(i): score += 0.17
		if avatars.has(i) and avatars[i].visible and avatars[i].ready_body(): score += 1.6
		if score > best:
			who = i
			best = score
	return who


func _dance_shot() -> bool:
	var partner: int = s.cast[subject].act.get("dupla", -1)
	var anchor := _head(subject)
	var two := _on_floor(partner) and _public(partner) and anchor.distance_squared_to(_head(partner)) < 5.3
	if two: anchor = anchor.lerp(_head(partner), 0.5)
	var u := smoothstep(0.0, _next, _dwell)
	var angle := _azimuth + lerpf(-0.42, 0.53, u)
	var radius := (3.45 if two else 3.02) - 0.47 * u
	var eye := clear_reach(anchor, anchor + Vector3(sin(angle) * radius, 0.25 - 0.52 * u, cos(angle) * radius))
	if eye.distance_squared_to(anchor) < 3.5: return false
	_pos = eye
	_look = anchor - Vector3.UP * lerpf(0.64, 0.43, u)
	_fov = clampf(rad_to_deg(2 * atan((1.15 - 0.27 * u) / eye.distance_to(_look))), 32.0, 59.0)
	_name("Pista  ·  " + s.cast[subject].apelido)
	return true


func _best_point(p: Vector3, room: String) -> Dictionary:
	var best := {}
	var bv := INF
	for c: Dictionary in points:
		if c["sala"] != room:
			continue
		var d: float = c["pos"].distance_to(p)
		if d < 1.2 or clear_reach(p, c.pos).distance_squared_to(c.pos) > 0.0025:
			continue
		if d < bv:
			bv = d
			best = c
	return best


func _track_point(i: int) -> void:
	var h := _head(i)
	var c := _best_point(h, layout.room_at(h) if layout != null else s.cast[i].room)
	if c.is_empty():
		var front: float = avatars[i].rotation.y if avatars.has(i) else yaw
		var best := -INF
		for offset: float in [0.44, -0.44, 0.0, 1.25, -1.25, 2.18, -2.18, PI]:
			var candidate := clear_reach(h, h + Vector3(sin(front + offset) * 2.65, 0.38, cos(front + offset) * 2.65))
			var score := h.distance_to(candidate) - absf(offset) * 0.31
			if score > best:
				best = score
				_pos = candidate
		_look = h - Vector3(0.0, 0.22, 0.0)
		_fov = clampf(rad_to_deg(2.0 * atan(0.87 / maxf(0.8, _pos.distance_to(h)))), 30.0, 64.0)
		_name("Câmera móvel")
		return
	if _pos.distance_squared_to(c.pos) > 2.25: _cut = true
	_pos = c["pos"]
	_look = h - Vector3(0, 0.35, 0)
	_fov = clampf(rad_to_deg(2.0 * atan(1.5 / maxf(1.0, _pos.distance_to(h)))), 14.0, 48.0)
	_name(c["nome"])


func _conversation(c: Dictionary) -> void:
	var sp: int = stage.speaker(c)
	if sp < 0:
		sp = c["a"]
	if c.get("clima", "") in ["reparo", "tensao", "carinho", "cautela"] and c.who.size() == 2:
		var tail: bool = not c.lines.is_empty() and s.now > float(c.lines[-1].t) + 0.8
		var focus: int = (c.b if sp == c.a else c.a) if tail else sp
		if _kind == "" or (_t > 2.3 and (_last_sp != focus or _kind == "dois")):
			if _kind == "":
				_kind = "dois"
			else:
				if _last_sp != focus: _side = -_side
				_kind = "perto" if tail or c.clima == "reparo" or _kind == "ombro" else "ombro"
			_last_sp = focus
			_cut = true
			_t = 0.0
		_frame(c, _last_sp)
		return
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
	_dof.dof_blur_far_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility" and _kind in ["ombro", "perto"]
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
			_fov = 32.0 - (3.0 * smoothstep(0.15, 3.8, _t) if c.get("clima") == "reparo" else 0.0)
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


func _shoulder(head: Vector3, offset: Vector3) -> Vector3:
	var best := head + Vector3.UP * 0.7
	var score := -INF
	for arc: float in [0.0, 0.6, -0.6, 1.25, -1.25, 1.8, -1.8, PI]:
		var direction := offset.rotated(Vector3.UP, arc)
		var pos := clear_reach(head, head + direction)
		pos.y = clampf(pos.y, 0.3, 2.82)
		var room := head.distance_to(pos)
		var weight := minf(room, 1.45) - absf(arc) * 0.18
		for id: int in s.inside:
			if id == s.player or avatars[id].position.distance_squared_to(pos) > 5.0: continue
			var other := _head(id)
			if Vector2(pos.x - other.x, pos.z - other.z).length() < 0.42 and pos.y < other.y + 0.28:
				weight -= 1.5
		if weight > score:
			score = weight
			best = pos
		if weight >= 1.05: break
	if cam.position.distance_to(head) < 0.48 or cam.position.distance_to(best) > 3.0: _cut = true
	return best


func _coverage(c: Dictionary) -> bool:
	var a := _head(c.a)
	var b := _head(c.b)
	var ab := (b - a) * Vector3(1, 0, 1)
	if ab.length() < 0.58 or ab.length() > 2.8: return false
	var axis := ab.normalized()
	var normal := Vector3(-axis.z, 0, axis.x)
	if _exchange != c.id:
		_exchange = c.id
		_focus_id = -1
		var mid := a.lerp(b, 0.5)
		var pos := clear_reach(mid, mid + normal * 1.15)
		var neg := clear_reach(mid, mid - normal * 1.15)
		_axis = 1.0 if pos.distance_to(mid) >= neg.distance_to(mid) else -1.0
	var line: Dictionary = stage.line_now(c)
	var id: int = line.get("id", c.a)
	var elapsed: float = s.now - line.get("t", c.t0)
	var last: bool = not c.lines.is_empty() and line == c.lines[-1] and elapsed > 1.28
	if last: id = c.b if id == c.a else c.a
	if _focus_id != id and (_focus_id < 0 or elapsed > 0.08 or last):
		_cut = true
		_focus_id = id
	var subject_head := a if _focus_id == c.a else b
	var other := b if _focus_id == c.a else a
	var along := axis if _focus_id == c.a else -axis
	var flank := normal * _axis
	var move := smoothstep(0.1, 2.8, elapsed)
	var retreat := clampf(ab.length() + 0.47, 1.05, 1.62)
	var desired := subject_head + along * retreat + flank * (0.71 + 0.045 * move)
	desired.y += clampf((other.y - subject_head.y) * 0.31, -0.054, 0.13) + 0.052
	var anchor := clear_reach(subject_head, desired)
	if anchor.distance_to(subject_head) < 0.76: return false
	for i: int in s.inside:
		if i == _focus_id or not avatars.has(i): continue
		var point := _head(i)
		if point.distance_squared_to(subject_head) > 6.25: continue
		if Geometry3D.get_closest_point_to_segment(point, subject_head, anchor).distance_to(point) < 0.23: return false
	_pos = anchor
	_look = subject_head + along * 0.11 - Vector3.UP * 0.058
	var height := 0.76 if _focus_id == c.a else 0.68
	height -= 0.053 * move + (0.072 if last else 0.0)
	_fov = clampf(rad_to_deg(2.0 * atan(height * 0.5 / _pos.distance_to(_look))), 21.0, 48.0)
	_dof.dof_blur_far_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_dof.dof_blur_far_distance = _pos.distance_to(_look) + 0.46
	_dof.dof_blur_far_transition = 2.8
	return true


func _third(_dt: float) -> void:
	if s.player < 0:
		return
	if s.cast[s.player].conv >= 0 and s.convs.has(s.cast[s.player].conv) and s.convs[s.cast[s.player].conv]["t0"] <= s.now:
		var c: Dictionary = s.convs[s.cast[s.player].conv]
		if c.who.size() == 2 and c.get("clima", "") in ["cautela", "reparo", "tensao", "carinho"] and c.inter not in ["noite_juntos", "banho_espuma"] and c.get("t1", 0.0) - c.t0 > 3.0:
			if _coverage(c): return
		_dof.dof_blur_far_enabled = false
		var o: int = c["b"] if c["a"] == s.player else c["a"]
		var a := _head(s.player)
		var h := _head(o)
		var ax := (a - h)
		ax.y = 0
		var n := Vector3(-ax.z, 0, ax.x).normalized()
		_pos = _shoulder(a, ax.normalized() * 0.9 + n * 0.64 + Vector3(0, 0.18, 0))
		_look = h - Vector3(0, 0.1, 0)
		_fov = 42.0
		return
	if _exchange >= 0:
		_exchange = -1
		_cut = true
		_dof.dof_blur_far_enabled = false
	var h := _head(s.player)
	var pt := clampf(pitch * 0.5, -0.9, 0.35)
	var off := Vector3(sin(yaw) * cos(pt), -sin(pt), cos(yaw) * cos(pt)) * clampf(dist * 0.12, 1.8, 5.0)
	_pos = _shoulder(h, off)
	_pos.y = clampf(_pos.y, 0.3, 2.82)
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
