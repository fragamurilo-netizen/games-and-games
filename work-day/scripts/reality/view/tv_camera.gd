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
var _kind := ""
var _pos := Vector3(22, 20, 40)
var _look := Vector3(22, 0, 16)
var _fov := 45.0
var _side := 1.0
var _cut := false
var _drag := 0
var _dof := CameraAttributesPractical.new()
var _fill := SpotLight3D.new()   # preenchimento fraco no eixo da câmera, sem sombra: abre o lado escuro do rosto
var _key := SpotLight3D.new()    # luz de retrato: modela o rosto como refletor de estúdio, só nas pessoas
var _rim := SpotLight3D.new()    # contraluz que separa o cabelo do fundo
var sight := preload("res://scripts/reality/view/sight.gd").new()
var tv := preload("res://scripts/reality/view/tv_director.gd").new()
var vigia := false             # a imagem é de câmera de canto: a tela põe o acabamento dela
var _back := -1                # modo em que o jogador estava antes de uma apresentação
var _step := 0.0
var _boom := 3.0               # distância real da câmera de terceira pessoa


## Íris automática de câmera de estúdio: abre um pouco no cômodo escuro e fecha no claro. A faixa é
## curta de propósito, para a noite continuar noite e o quarto apagado continuar apagado.
static func iris(a: CameraAttributesPractical) -> void:
	a.auto_exposure_enabled = true
	a.auto_exposure_scale = 0.24
	a.auto_exposure_speed = 1.4
	a.auto_exposure_min_sensitivity = 158.0      # 0,198 de luz média: abre até 1,2 vez
	a.auto_exposure_max_sensitivity = 276.0      # 0,345: fecha até 0,7


func _ready() -> void:
	cam.near = 0.08
	cam.far = 900.0
	cam.fov = 45.0
	cam.attributes = _dof
	iris(_dof)
	add_child(cam)
	add_child(sight)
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
	_key.light_size = 0.19
	_key.light_specular = 0.55
	_key.light_color = Color("#fff0df")
	_key.shadow_bias = 0.02
	_key.shadow_normal_bias = 0.6
	_key.shadow_blur = 1.6
	_fill.light_cull_mask = Body.BODY_LAYER
	_fill.spot_angle = 30.0
	_fill.spot_attenuation = 0.6
	_fill.light_specular = 0.12
	_fill.light_bake_mode = Light3D.BAKE_DISABLED
	_fill.light_color = Color("#ffe9d6")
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
	layout = season.space.layout
	points = h.camera_points()
	sight.avatars = av
	tv.c = self
	tv.s = season
	tv.reset()
	_back = -1
	if sight.get_child_count() == 0:
		sight.setup(h)
	if layout != null:
		target = Vector3(layout.W * 0.5, 0, layout.D * 0.5)
		fly = target + Vector3(0, 7, 14)
	set_mode(mode)


func set_mode(m: int) -> void:
	if s != null and s.confined() and m not in [Mode.PRIMEIRA, Mode.TERCEIRA]:
		m = Mode.TERCEIRA
	mode = m as Mode
	_t = 0.0
	_cut = true
	_kind = ""
	if house != null:
		house.set_cutaway(mode == Mode.CIMA)
	vigia = false
	_dof.dof_blur_far_enabled = false
	_dof.dof_blur_near_enabled = false
	if mode == Mode.DIRETOR and tv.show.is_empty():
		tv.cur = {}
		tv.shot = {}
	if mode == Mode.TERCEIRA:
		pitch = -0.42        # na altura dos olhos, um pouco por cima do ombro
		dist = clampf(dist, 20.0, 26.0)
	if s != null and avatars.has(s.player) and is_instance_valid(avatars[s.player]):
		avatars[s.player].set_ghost(0.0)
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
	_step = dt
	match mode:
		Mode.DIRETOR: tv.step(dt)
		Mode.FIXA: _fixed(dt)
		Mode.SEGUIR: _follow(dt)
		Mode.CIMA: _top(dt)
		Mode.LIVRE: _fly(dt)
		Mode.TERCEIRA: _third(dt)
		Mode.PRIMEIRA: _first(dt)
	# no diretor a mola já está no braço (tv_director._rig): aqui só obedece
	var solta := _cut or mode == Mode.DIRETOR
	var k := 1.0 if solta else 1.0 - exp(-7.0 * dt)
	cam.position = cam.position.lerp(_pos, k)
	var cur := -cam.basis.z
	var want := (_look - cam.position).normalized()
	if want.length() > 0.5 and absf(want.y) < 0.999:
		var dir := want if solta else cur.slerp(want, 1.0 - exp(-6.0 * dt)) if cur.dot(want) > -0.98 else want
		cam.look_at(cam.position + dir)
	cam.fov = _fov if solta else lerpf(cam.fov, _fov, 1.0 - exp(-4.0 * dt))
	if mode in [Mode.DIRETOR, Mode.SEGUIR] and not _kind in ["geral", "vigia"]:
		# operador de verdade respira: balanço de fração de grau
		var a := deg_to_rad(cam.fov / 45.0 * 0.16)
		cam.rotate_object_local(Vector3.RIGHT, a * (sin(_t * 0.93) + 0.5 * sin(_t * 2.31 + 1.0)))
		cam.rotate_object_local(Vector3.UP, a * (sin(_t * 0.71 + 2.0) + 0.5 * sin(_t * 1.87)))
	_portrait(dt)
	_cut = false
	house.set_focus(target if mode == Mode.CIMA else Vector3(cam.position.x, 0, cam.position.z))


func _portrait(dt: float, replay := false) -> void:
	## A luz de rosto acompanha o eixo da câmera, do lado oposto ao da sombra. Vale o tamanho da pessoa no quadro, não a
	## distância: a câmera fixa do corredor fecha com lente longa e sem isto o rosto fica preto contra a parede clara.
	var tall := 2.0 * cam.position.distance_to(_look) * tan(deg_to_rad(cam.fov * 0.5))
	var on: float = clampf(1.0 - (tall - 2.1) / 4.4, 0.0, 1.0) if (replay or mode in [Mode.DIRETOR, Mode.SEGUIR, Mode.TERCEIRA]) and (replay or _kind != "") else 0.0
	var night: float = house.get("_night") if house.get("_night") != null else 0.0
	# pele escura pede mais luz para ler o mesmo rosto; fotógrafo de TV compensa pessoa por pessoa
	var dark := 0.0
	if subject >= 0 and s != null and subject < s.cast.size():
		dark = clampf((float(s.cast[subject].looks.get("melanina", 0.4)) - 0.35) / 0.55, 0.0, 1.0)
	var e := lerpf(0.50, 0.70, night) * on * lerpf(1.0, 2.0, dark)
	if _cut:
		_side = _free_side()
	_key.light_energy = e if _cut else lerpf(_key.light_energy, e, 1.0 - exp(-4.0 * dt))
	_rim.light_energy = _key.light_energy * 1.25
	_key.visible = _key.light_energy > 0.02
	_rim.visible = _key.visible
	_fill.visible = _key.visible
	_fill.light_energy = _key.light_energy * 0.32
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
		_fill.look_at_from_position(_look + (back + Vector3.UP * 0.12).normalized() * 2.4, _look, Vector3.UP)


## No plano por cima do ombro, quem está de costas taparia a luz: ela entra pelo outro lado.
func _free_side() -> float:
	var right := cam.global_transform.basis.x
	var axis := _look - cam.position
	var w := 0.0
	for i: int in avatars:
		var a: Node3D = avatars[i]
		if i == subject or not is_instance_valid(a) or not a.visible:
			continue
		var d := a.position - cam.position
		var f := d.dot(axis) / maxf(axis.length_squared(), 0.01)
		var x := (d - axis * f).dot(right)
		if f > 0.05 and f < 0.9 and absf(x) < 1.3:
			w += signf(x) * (1.3 - absf(x))
	return -signf(w) if absf(w) > 0.05 else _side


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


# ------------------------------------------------------------------ diretor virtual (tv_director.gd)

func worth(v: Dictionary) -> float:
	return tv.worth(v)


func act(i: Dictionary) -> void:
	if mode == Mode.DIRETOR:
		tv.act(i)


func on_event(e: Dictionary) -> void:
	if mode == Mode.DIRETOR:
		tv.event(e)


## Leva o diretor para esta conversa agora (fotos e botões da interface).
func watch(id: int) -> void:
	if s.convs.has(id):
		var v: Dictionary = s.convs[id]
		tv._open({"key": "c%d" % id, "v": 9.0, "who": v["who"], "room": v["room"], "calor": tv.calor_of(v), "conv": id})


## Uma apresentação pede a câmera: quem mostrar e como (ver _run_show). Vale até end_show(), em qualquer modo.
func show_people(who: Array, estilo: String, calor := 0.35, ritmo := 3.0) -> void:
	if tv.show.is_empty() and mode != Mode.DIRETOR:
		_back = mode
		set_mode(Mode.DIRETOR)
	if tv.show.get("who", []) == who and tv.show.get("estilo", "") == estilo:
		return
	tv.show = {"who": who, "estilo": estilo, "calor": calor, "ritmo": ritmo, "novo": true}


## O quadro aberto de um cômodo, com ou sem gente.
func show_place(sala: String) -> void:
	if tv.show.is_empty() and mode != Mode.DIRETOR:
		_back = mode
		set_mode(Mode.DIRETOR)
	tv.show = {"who": [], "estilo": "lugar", "sala": sala, "novo": true}


func end_show() -> void:
	if tv.show.is_empty():
		return
	tv.show = {}
	tv.cur = {}
	tv.shot = {}
	if _back >= 0:
		set_mode(_back)
	_back = -1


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


func _use(x: Dictionary) -> void:
	_kind = x["k"]
	_pos = x["pos"]
	_look = x["look"]
	_fov = x["fov"]
	_shot_on = x["on"]
	_shot_far = _pos.distance_to(_look)
	_name(x["nome"])
	_dof.dof_blur_far_enabled = false
	_cut = true
	_lost = 0.0


var _shot_on: Array = []
var _shot_far := 3.0        # distância do assunto quando o plano abriu
var _lost := 0.0
var _check := 0.0


func _blocked() -> bool:
	## O quadro atual perdeu o rosto? Só conta depois de um instante: gente passa na frente.
	_check -= _step
	if _check <= 0.0:
		_check = 0.2
		var bad := false
		var gone := false
		for i: int in _shot_on:
			var h := _head(i)
			var out: bool = avatars.has(i) and not (avatars[i] as Node3D).visible
			var seen := not out and sight.sees(_pos, h, _shot_on)
			bad = bad or not seen
			gone = gone or out
		_lost = 9.0 if gone else (_lost + 0.2 if bad else 0.0)
	return _lost > 0.7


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
	if h.y + off.y < 0.4:
		off.y = 0.4 - h.y
	_pos = sight.reach(h, h + off)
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


func _third(dt: float) -> void:
	if s.player < 0:
		return
	if s.cast[s.player].conv >= 0 and s.convs.has(s.cast[s.player].conv) and s.convs[s.cast[s.player].conv]["t0"] <= s.now:
		var c: Dictionary = s.convs[s.cast[s.player].conv]
		_dof.dof_blur_far_enabled = false
		var o: int = c["b"] if c["a"] == s.player else c["a"]
		var a := _head(s.player)
		var h := _head(o)
		# por cima do ombro do jogador, do lado que tiver vista; só troca de lado quando perde o rosto
		if _kind != "papo" or _blocked():
			var ax := a - h
			ax.y = 0.0
			ax = ax.normalized() if ax.length() > 0.1 else Vector3.BACK
			var best := {}
			for sd: float in [1.0, -1.0]:
				var n := Vector3(-ax.z, 0, ax.x) * sd
				for z: Array in [[0.95, 0.52, 0.16], [0.75, 0.75, 0.12], [0.35, 1.05, 0.10], [-0.35, 1.25, 0.08]]:
					var p: Vector3 = a + ax * z[0] + n * z[1] + Vector3(0, z[2], 0)
					var q := sight.reach(a + Vector3(0, 0.05, 0), p)
					# o rosto do outro limpo e o próprio jogador inteiro na borda: nada de batente entre a lente e o ombro
					if q.distance_to(p) > 0.3 or not sight.sees(q, h, [o]) or sight.open_to(q, a - Vector3(0, 0.12, 0)) < 0.985 or sight.open_to(q, a - Vector3(0, 0.45, 0)) < 0.97:
						continue
					var v: float = z[0] + randf() * 0.1
					if best.is_empty() or v > float(best["v"]):
						best = {"k": "papo", "pos": q, "look": h - Vector3(0, 0.1, 0), "fov": 42.0, "nome": label, "on": [o], "v": v}
			if best.is_empty():
				var q := sight.reach(a, a + (a - h).normalized() * 0.3 + Vector3(0, 0.45, 0))
				best = {"k": "papo", "pos": q, "look": h - Vector3(0, 0.1, 0), "fov": 50.0, "nome": label, "on": [], "v": 0.0}
			var cut := _cut or _kind != "papo"
			_use(best)
			_cut = cut and cam.position.distance_to(_pos) > 2.5
		_look = h - Vector3(0, 0.1, 0)
		return
	_kind = ""
	_dof.dof_blur_far_enabled = false
	# pivô um pouco acima e ao lado do ombro; o braço da câmera encolhe na hora e volta devagar
	var h := _head(s.player)
	h.y = maxf(h.y, 0.75)
	var pt := clampf(pitch * 0.5, -1.1, 0.35)
	var dir := Vector3(sin(yaw) * cos(pt), -sin(pt), cos(yaw) * cos(pt))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var want := clampf(dist * 0.12, 1.8, 5.0)
	var piv := sight.reach(h, h + right * 0.34 + Vector3(0, 0.10, 0), 0.10)
	var got := sight.reach(piv, piv + dir * want).distance_to(piv)
	_boom = minf(_boom, got) if got < _boom else lerpf(_boom, got, 1.0 - exp(-2.2 * dt))
	_pos = piv + dir * maxf(0.42, _boom)
	_look = piv - Vector3(0, 0.06, 0)
	_fov = lerpf(66.0, 55.0, clampf((_boom - 0.6) / 1.6, 0.0, 1.0))        # apertado, a lente abre
	if avatars.has(s.player):
		avatars[s.player].set_ghost(clampf((0.85 - _boom) / 0.35, 0.0, 1.0))


func _first(_dt: float) -> void:
	if s.player < 0:
		return
	var h := _head(s.player)
	var b := Basis.from_euler(Vector3(clampf(pitch + 0.6, -1.2, 1.2), yaw, 0))
	_pos = h - b.z * 0.16 + Vector3(0, 0.04, 0)
	_look = _pos - b.z
	_fov = 68.0
	_cut = true
