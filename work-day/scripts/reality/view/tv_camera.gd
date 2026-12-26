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
var _fill := SpotLight3D.new()   # preenchimento fraco no eixo da câmera, sem sombra: abre o lado escuro do rosto
var _key := SpotLight3D.new()    # luz de retrato: modela o rosto como refletor de estúdio, só nas pessoas
var _rim := SpotLight3D.new()    # contraluz que separa o cabelo do fundo
var sight := preload("res://scripts/reality/view/sight.gd").new()
var _step := 0.0
var _boom := 3.0               # distância real da câmera de terceira pessoa
var _seen: Dictionary = {}     # conversa -> já mostrada (evita ficar preso)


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
	_fill.light_cull_mask = Body.BODY_LAYER
	_fill.spot_angle = 30.0
	_fill.spot_attenuation = 0.6
	_fill.light_specular = 0.12
	_fill.light_bake_mode = Light3D.BAKE_DISABLED
	_fill.light_color = Color("#ffe9d6")
	_fill.visible = false
	add_child(_fill)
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
	sight.avatars = av
	if sight.get_child_count() == 0:
		sight.setup(h)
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
	## A luz de rosto acompanha o eixo da câmera, do lado oposto ao da sombra. Vale o tamanho da pessoa no quadro, não a
	## distância: a câmera fixa do corredor fecha com lente longa e sem isto o rosto fica preto contra a parede clara.
	var tall := 2.0 * cam.position.distance_to(_look) * tan(deg_to_rad(cam.fov * 0.5))
	var on: float = clampf(1.0 - (tall - 2.1) / 4.4, 0.0, 1.0) if mode in [Mode.DIRETOR, Mode.SEGUIR, Mode.TERCEIRA] and _kind != "" else 0.0
	var night: float = house.get("_night") if house.get("_night") != null else 0.0
	# pele escura pede mais luz para ler o mesmo rosto; fotógrafo de TV compensa pessoa por pessoa
	var dark := 0.0
	if subject >= 0 and s != null and subject < s.cast.size():
		dark = clampf((float(s.cast[subject].looks.get("melanina", 0.4)) - 0.35) / 0.55, 0.0, 1.0)
	var e := lerpf(0.55, 0.85, night) * on * lerpf(1.0, 1.7, dark)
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


## Uma cena da casa em andamento (sim/situations.gd): abre no geral, corta para quem fala e volta ao geral
## de vez em quando para mostrar quem está ouvindo.
func _scene(r: Dictionary) -> bool:
	var sp := int(r["agora"])
	if not avatars.has(sp) or not s.cast[sp].in_house():
		return false
	var on: Array = [sp]
	var a := _head(sp)
	var near := -1
	for o: Variant in r["quem"]:
		var i := int(o)
		if i != sp and avatars.has(i) and s.cast[i].in_house() and _head(i).distance_to(a) < 5.0:
			on.append(i)
			if near < 0 or _head(i).distance_to(a) < _head(near).distance_to(a):
				near = i
	var new: bool = _scene_t0 != float(r["t0"])
	var lost := _kind != "" and _blocked()
	var turn := sp != _last_sp and _t > 1.6
	if not (new or _kind == "" or lost or turn or _t > 6.5):
		_hold()
		return true
	if new:
		_scene_t0 = float(r["t0"])
		_scene_n = 0
	_scene_n += 1
	_last_sp = sp
	var l: Array = []
	if on.size() > 1:
		var mid := Vector3.ZERO
		var wide := 0.0
		for i: int in on:
			mid += _head(i)
		mid /= on.size()
		for i: int in on:
			wide = maxf(wide, Vector2(_head(i).x - mid.x, _head(i).z - mid.z).length())
		if _scene_n % 4 == 1:
			l = _robots(r["sala"], on, mid, wide + 1.0)
		if _pick(l, "").is_empty():
			l = _options({"a": sp, "b": near, "room": s.cast[sp].room}, sp, _scene_n == 1)
	if _pick(l, "").is_empty():
		l = _solo_options(sp)
	var x := _pick(l, _kind)
	if x.is_empty():
		_fallback(sp, s.cast[sp].room)
	else:
		_use(x)
	_t = 0.0
	return true


var _scene_t0 := -1.0
var _scene_n := 0


func _director(dt: float) -> void:
	var r: Dictionary = s.acts.cenas.focus()
	if not r.is_empty():
		var now := worth(s.convs[conv_id]) if conv_id >= 0 and s.convs.has(conv_id) else 0.0
		if (_scene_t0 == float(r["t0"]) or float(r["forca"]) + 0.1 > now) and _scene(r):
			conv_id = -1
			_next = 0.6
			return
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
	elif subject >= 0 and s.cast[subject].in_house():
		_alone(subject)


func _alone(i: int) -> void:
	var h := _head(i)
	if _kind == "" or _blocked() or _kind != "robo" and _anchor.distance_to(h) > 1.8:
		var x := _pick(_solo_options(i), "")
		_anchor = h
		if x.is_empty():
			_fallback(i, s.cast[i].room)
		else:
			_use(x)
	else:
		_hold()


func _wander() -> void:
	## Sem conversa boa: passeia por quem está fazendo alguma coisa à vista.
	var l: Array = s.inside.filter(func(o: int) -> bool: return not (s.cast[o].act.get("id", "") in ["banho", "banheiro", "passar_mal"]))
	if l.is_empty():
		return
	# mais chance para quem está fazendo coisa que rende imagem
	var bv := -1.0
	for o: int in l:
		var a: Dictionary = s.cast[o].act
		var v := randf() + (0.5 if str(a.get("id", "")) in ["livre", "cena"] else 0.0) + (0.2 if s.cast[o].trip.is_empty() else 0.0) - (0.6 if a.get("id", "") in ["dormir", "cochilar"] else 0.0)
		if v > bv and o != subject:
			bv = v
			subject = o
	_next = randf_range(5.0, 8.0)
	_kind = ""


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


## Um plano possível: {k: tipo, pos, look, fov, nome, v: nota}. A nota premia rosto visível e quadro limpo.
func _shot(k: String, pos: Vector3, look: Vector3, fov: float, on: Array, name_: String, v: float) -> Dictionary:
	## `on` são as pessoas que precisam aparecer. Devolve {} se a lente bate em parede, móvel ou gente.
	if pos.y < 0.35 or pos.y > 2.85 and k != "robo":
		return {}
	for i: int in on:
		var h := _head(i)
		if not sight.sees(pos, h, on):
			return {}
		if k in ["dois", "solo"] and sight.open_to(h - Vector3(0, minf(0.42, h.y * 0.5), 0), pos) < 0.97:
			v -= 0.35
	var f := avatars[on[0]] as Node3D
	var to := pos - _head(on[0])
	to.y = 0.0
	if f != null and to.length() > 0.05:
		v += f.global_transform.basis.z.normalized().dot(to.normalized()) * 0.55        # de frente para quem importa
	if k != "robo" and layout != null and layout.room_at(pos) != layout.room_at(_head(on[0])):
		v -= 0.25
	if k != "robo":
		# móvel colado na lente come metade do quadro: melhor outro canto
		var fd := (look - pos).normalized()
		var rt := fd.cross(Vector3.UP).normalized()
		for sd: float in [-0.62, -0.30, 0.30, 0.62]:
			if sight.open_to(pos, pos + (fd + rt * sd).normalized() * minf(1.1, pos.distance_to(look) * 0.7)) < 1.0:
				v -= 0.26
	return {"k": k, "pos": pos, "look": look, "fov": fov, "nome": name_, "on": on, "v": v + randf() * 0.35}


func _pick(l: Array, not_kind: String) -> Dictionary:
	var best := {}
	for x: Dictionary in l:
		if not x.is_empty() and (best.is_empty() or float(x["v"]) - (0.45 if x["k"] == not_kind else 0.0) > float(best["v"]) - (0.45 if best["k"] == not_kind else 0.0)):
			best = x
	return best


func _use(x: Dictionary) -> void:
	_kind = x["k"]
	_pos = x["pos"]
	_look = x["look"]
	_fov = x["fov"]
	_shot_on = x["on"]
	_look_room = _head(_shot_on[0]) if not _shot_on.is_empty() else _look
	_shot_far = _pos.distance_to(_look_room)
	_name(x["nome"])
	_dof.dof_blur_far_enabled = _kind in ["ombro", "perto"]
	_dof.dof_blur_far_distance = _pos.distance_to(_look) + 1.6
	_dof.dof_blur_far_transition = 3.0
	_dof.dof_blur_amount = 0.06
	_cut = true
	_lost = 0.0


func _robots(room: String, on: Array, mid: Vector3, wide: float) -> Array:
	## Câmeras fixas da casa que enxergam a cena; de outro cômodo só se a vista estiver aberta.
	var out: Array = []
	for c: Dictionary in points:
		var p: Vector3 = c["pos"]
		var d := p.distance_to(mid)
		if d < 1.4 or d > 13.0:
			continue
		out.append(_shot("robo", p, mid - Vector3(0, 0.22, 0), clampf(rad_to_deg(2.0 * atan(wide / d)), 13.0, 50.0), on, c["nome"], (0.32 if c["sala"] == room else -0.1) - d * 0.03))
	return out


func _conversation(c: Dictionary) -> void:
	var sp: int = stage.speaker(c)
	if sp < 0:
		sp = c["a"]
	var lost := _kind != "" and _blocked()
	if _kind == "" or lost or (sp != _last_sp and _t > 2.2) or _t > 7.0:
		_last_sp = sp
		var x := _pick(_options(c, sp, _kind == ""), _kind)
		if x.is_empty():
			_fallback(sp, c["room"])
			return
		_t = 0.0 if _t > 2.2 or lost else _t
		_use(x)
	else:
		_hold()


func _options(c: Dictionary, sp: int, first: bool) -> Array:
	var lis: int = c["b"] if sp != c["b"] else c["a"]
	var a := _head(sp)
	var b := _head(lis)
	var mid := (a + b) * 0.5
	var ax := b - a
	ax.y = 0.0
	if ax.length() < 0.3:
		ax = Vector3(0.6, 0, 0)
	var dir := ax.normalized()
	var nm: String = s.space.room_name(c["room"])
	var wide: float = 0.85 + ax.length() * 0.5
	var l := _robots(c["room"], [sp, lis], mid, wide)
	var w := maxf(1.7, ax.length() * 1.2)
	for sd: float in [1.0, -1.0]:
		var n := Vector3(-dir.z, 0, dir.x) * sd
		for h: float in [0.02, 0.22]:
			l.append(_shot("dois", mid + n * w + Vector3(0, h, 0), mid - Vector3(0, 0.16, 0), 42.0, [sp, lis], nm, 0.55 if first else 0.35))
		l.append(_shot("dois", mid + (n + dir * 0.55).normalized() * w * 1.15 + Vector3(0, 0.08, 0), mid - Vector3(0, 0.14, 0), 40.0, [sp, lis], nm, 0.35))
		if first:
			continue
		# por cima do ombro de quem ouve: o próprio ouvinte fica na borda, desfocado
		for e: float in [0.40, 0.52]:
			var p := b + dir * 0.72 + n * e + Vector3(0, 0.12, 0)
			l.append(_shot("ombro", p, a - Vector3(0, 0.07, 0), 33.0, [sp], nm, 0.5) if not sight.person_between(p, a, [sp]) else {})
		for e: float in [0.35, 0.7]:
			var f := (dir + n * e).normalized()
			l.append(_shot("perto", a + f * 1.3 + Vector3(0, 0.02, 0), a - Vector3(0, 0.05, 0), 30.0, [sp], nm, 0.4))
	return l


func _solo_options(i: int) -> Array:
	## Uma pessoa fazendo alguma coisa: corpo inteiro ou meio corpo, de frente ou em três quartos.
	var h := _head(i)
	var nm: String = s.space.room_name(s.cast[i].room)
	var low := h.y < 1.05                       # sentado no chão, deitado, de cabeça para baixo
	var look := Vector3(h.x, maxf(0.35, h.y - (0.12 if low else 0.42)), h.z)
	var l := _robots(s.cast[i].room, [i], look, 1.15)
	var fw: Vector3 = (avatars[i] as Node3D).global_transform.basis.z if avatars.has(i) else Vector3.BACK
	fw.y = 0.0
	fw = fw.normalized() if fw.length() > 0.1 else Vector3.BACK
	for a: float in [0.0, 0.45, -0.45, 0.95, -0.95, 1.6, -1.6]:
		var d := fw.rotated(Vector3.UP, a)
		for r: float in [1.9, 2.7, 3.6]:
			l.append(_shot("solo", look + d * r + Vector3(0, 0.30 if not low else 0.55, 0), look, 40.0 if r > 2.0 else 44.0, [i], nm, 0.42 - absf(r - 2.7) * 0.08))
	return l


var _shot_on: Array = []
var _shot_far := 3.0
var _look_room := Vector3.ZERO      # onde a pessoa estava quando o plano abriu
var _lost := 0.0
var _check := 0.0
var _anchor := Vector3.INF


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
			# saiu do cômodo ou fechou a porta: não volta, corta já. Porta não segura o olhar do diretor, por isso a sala conta
			var far := h.distance_to(_pos)
			if _kind in ["solo", "dois"] and (far < 1.05 or far > _shot_far * 2.0 + 1.0):
				gone = true             # veio para cima da lente ou já vai longe
			gone = gone or out or not seen and layout != null and layout.room_at(h) != layout.room_at(_look_room)
		_lost = 9.0 if gone else (_lost + 0.2 if bad else 0.0)
	return _lost > 0.7


func _hold() -> void:
	## Mantém o plano e acompanha a cabeça com atraso, como operador.
	if _shot_on.is_empty():
		return
	var m := Vector3.ZERO
	for i: int in _shot_on:
		m += _head(i)
	m /= _shot_on.size()
	var drop: float = {"dois": 0.16, "ombro": 0.07, "perto": 0.05, "robo": 0.22, "solo": 0.12 if m.y < 1.05 else 0.42}.get(_kind, 0.2)
	_look = Vector3(m.x, maxf(0.35, m.y - drop), m.z)


func _fallback(i: int, _room: String) -> void:
	## Nenhum plano limpo: chega perto por onde der, encostando a câmera no que estiver livre.
	var h := _head(i)
	var best := Vector3.INF
	var bd := 0.0
	for k in 12:
		var d := Vector3(sin(k * TAU / 12.0), 0.10, cos(k * TAU / 12.0)).normalized()
		var p := sight.reach(h, h + d * 2.4)
		var v := p.distance_to(h) + d.dot((avatars[i] as Node3D).global_transform.basis.z) * 0.5
		if v > bd and not sight.person_between(p, h, [i]):
			bd = v
			best = p
	if best.is_finite():
		_use({"k": "perto", "pos": best, "look": h - Vector3(0, 0.1, 0), "fov": 44.0, "nome": s.space.room_name(s.cast[i].room), "on": [i], "v": 0.0})


func act(i: Dictionary) -> void:
	## Alguém fez uma coisa que vale mostrar: o diretor corta para lá, se nada melhor estiver no ar.
	if mode != Mode.DIRETOR:
		return
	var f := float(preload("res://scripts/reality/sim/acts.gd").by.get(i["id"], {}).get("forca", i.get("forca", 0.1)))
	var now := worth(s.convs[conv_id]) if conv_id >= 0 and s.convs.has(conv_id) else 0.0
	if f + (0.15 if i["alto"] else 0.0) > now * 0.75 and _t > 2.0:
		conv_id = -1
		subject = i["quem"]
		_kind = ""
		_t = 0.0
		_next = 5.0 + f * 6.0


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
