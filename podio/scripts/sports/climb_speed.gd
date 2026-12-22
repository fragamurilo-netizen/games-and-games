class_name ClimbSpeed
extends Duel
## Escalada de velocidade: 15 metros, parede padrão, dois lado a lado. Cada agarra tem uma direção: aperte a
## certa assim que puder. Errar escorrega. Quem bater no topo primeiro passa.

const X := [0.0, -0.42, 0.30, -0.10, 0.52, -0.30, 0.22, -0.55, 0.12, 0.60, -0.22, 0.34, -0.40, 0.18, -0.05]   # lugar lateral de cada agarra
const LANE := 1.75

var wall: ClimbWall
var route: Array[Vector2] = []
var me_c: Climber
var fo_c: Climber
var idx := [0, 0]                  # agarra já alcançada (eu, rival)
var next_t := 0.0                  # tempo até o rival mover
var slip := 0.0
var fslip := 0.0
var timer := -3.2
var state := "luzes"
var fin := [-1.0, -1.0]
var ropes: Array = []
var combo := 0
var buf := ""
var pad: Array = []
var early := false
var _bt := 0.0


func _setup() -> void:
	hype_base = 0.35
	intro_len = 6.0
	Stage.sky(self, "tarde", 20.0)
	wall = ClimbWall.new([[15.6, 5.0]])
	wall.build(self, -3.0, 3.0, Color("#d9dce4"), Color("#c3c8d4"), 1.4)
	Stage.ground(self, "concreto", Vector2(220, 220), Vector3(0, -0.02, 40))
	var b := Build.new()
	b.color(Color("#2457b8"), 0.8)
	b.box(Vector3(0, 0.12, 2.2), Vector3(7.0, 0.24, 4.2))
	var s := 1.75
	for i in X.size():
		route.append(Vector2(X[i], s))
		s += 0.92 if i < X.size() - 2 else 0.86
	for lane: float in [-LANE, LANE]:
		for i in route.size():
			wall.hold(b, lane + route[i].x, route[i].y, 3 if i % 3 == 1 else 0, Color("#d6242c"), (route[i].x) * 1.4, 1.35)
			wall.hold(b, lane + route[i].x * 0.4 + (0.45 if i % 2 else -0.45), route[i].y - 0.55, 2, Color("#d6242c"), 0.3, 1.1)
		var t := wall.at(lane, 15.15)
		b.color(Color("#22262f"), 0.5)
		b.box(t.origin + Vector3(0, 0, 0.05), Vector3(0.62, 0.34, 0.1))
		b.color(Hud.GOLD, 0.5)
		b.box(t.origin + Vector3(0, 0, 0.11), Vector3(0.5, 0.22, 0.03))
	b.color(Color("#6a7080"), 0.5)
	for x: float in [-3.4, 3.4]:
		b.box(Vector3(x, 8.2, -0.6), Vector3(0.35, 16.4, 0.35))
	add_child(b.node())
	Stage.stand(self, Vector3(-16, 0, 19), Vector3(16, 0, 19), 18, {})
	Stage.stand(self, Vector3(-9.5, 0, 0), Vector3(-9.5, 0, 14), 14, {})
	Stage.stand(self, Vector3(9.5, 0, 14), Vector3(9.5, 0, 0), 14, {})
	Stage.skyline(self, Vector3(0, 0, -120), 320, 40, 3)
	Stage.label(self, "VELOCIDADE", wall.at(0, 15.9).origin + Vector3(0, 0.35, 0.18), 0.55)
	for i in 2:
		ropes.append(ClimbWall.rope(self))
	_split()
	_swapped()


func _swapped() -> void:
	me_c = Climber.new(home[0], func(x: float, s: float) -> Transform3D: return wall.at(x - LANE, s))
	fo_c = Climber.new(away[0], func(x: float, s: float) -> Transform3D: return wall.at(x + LANE, s))
	for c: Climber in [me_c, fo_c]:
		c.stiff = 170.0
		c.holds = route.duplicate()
		for i in route.size():
			c.holds.append(Vector2(route[i].x * 0.4 + (0.45 if i % 2 else -0.45), route[i].y - 0.55))
	_ready_pose()


func _ready_pose() -> void:
	for c: Climber in [me_c, fo_c]:
		c.start(route[0] + Vector2(-0.12, 0.0), route[0] + Vector2(0.12, 0.0))
	_ropes()


func _match() -> void:
	idx = [0, 0]
	fin = [-1.0, -1.0]
	slip = 0.0
	fslip = 0.0
	timer = -4.2
	state = "luzes"
	combo = 0
	buf = ""
	early = false
	_ready_pose()


func _dir_of(i: int) -> String:
	if i >= route.size():
		return "up"
	var d := route[i].x - route[i - 1].x
	return "left" if d < -0.28 else ("right" if d > 0.28 else "up")


func _press() -> String:
	var d := Ctl.dir
	var now := ""
	if d.length() > 0.5:
		now = "left" if d.x < -0.55 and absf(d.x) >= absf(d.y) else ("right" if d.x > 0.55 and absf(d.x) >= absf(d.y) else ("up" if d.y > 0.5 else ""))
	var r := now if now != buf else ""
	if Ctl.hit("a") and r == "":
		r = "up"
	buf = now
	return r


func _tick(dt: float) -> void:
	timer += dt
	var pr := _press()
	if state == "luzes" and live:
		for k: float in [-2.0, -1.0]:
			if timer >= k and timer - dt < k:
				Sfx.play("bipe")
		if pr != "" and timer > -0.9 and timer < -0.03 and not early:
			early = true
			hud.pop("QUASE QUEIMOU", Hud.CORAL)
			slip = 0.35
		if timer >= 0.0:
			state = "prova"
			Sfx.play("bipe_fino")
			hud.say("JÁ!", "", Hud.GOLD, 0.6)
			next_t = 0.16
	elif state == "prova":
		_me(dt, pr)
		_foe(dt)
		if live and (fin[0] > 0.0 or fin[1] > 0.0) and (timer > maxf(fin[0], fin[1]) + 0.9 and fin[0] > 0.0 and fin[1] > 0.0 or timer > 25.0):
			var w: bool = fin[0] > 0.0 and (fin[1] < 0.0 or fin[0] < fin[1])
			over(w, "%s s contra %s s" % [Sport.num(fin[0], 2), Sport.num(fin[1], 2)])
			state = "fim"
	elif state == "fim":
		# desce na corda
		for c: Climber in [me_c, fo_c]:
			if c.body.y > 1.3:
				c.hang = 1.0
				for i in 2:
					c.h[i] -= Vector2(0, dt * 3.4)
					c.f[i] -= Vector2(0, dt * 3.4)
				c.body.y -= dt * 3.4
	for c: Climber in [me_c, fo_c]:
		c.step(dt)
		c.place()
	_ropes()
	_cams()


func _me(dt: float, pr: String) -> void:
	slip = maxf(0.0, slip - dt)
	if fin[0] > 0.0:
		return
	var i: int = idx[0] + 1
	var hand := i % 2
	if slip > 0.0 or me_c.busy(hand) and float(me_c._mv[hand]["u"]) < 0.55 or me_c.busy(1 - hand) and float(me_c._mv[1 - hand]["u"]) < 0.62:
		if pr != "":
			_keep = pr
		return
	if pr == "" and _keep != "":
		pr = _keep
	_keep = ""
	if pr == "":
		return
	if pr != _dir_of(i):
		slip = 0.42 / lerpf(1.0, ease_k(), 0.5)
		combo = 0
		me_c.vel += Vector2(0, -2.6)
		hud.pop("ESCORREGOU", Hud.CORAL)
		Sfx.play("passo", 0.8, 0.7)
		cam.shake = 0.2
		return
	combo += 1
	idx[0] = i
	var sp := (0.255 - 0.012 * minf(combo, 6)) * (1.06 if ev["sexo"] == "m" else 1.22)
	_go(me_c, i, sp)
	if i >= route.size():
		after(sp, _hit_top.bind(0))


var _keep := ""


func _go(c: Climber, i: int, dur: float) -> void:
	var to := route[i] if i < route.size() else Vector2(0, 15.12)
	c.grab(i % 2, to, dur)
	c.look = to + Vector2(0, 0.8)
	Sfx.play("passo", 0.5, 1.2)


func _foe(dt: float) -> void:
	if fin[1] > 0.0:
		return
	next_t -= dt
	if next_t > 0.0:
		return
	var i: int = idx[1] + 1
	idx[1] = i
	var L := lv()
	var per := lerpf(0.50, 0.305, clampf(L, 0, 1.05)) * (1.0 if ev["sexo"] == "m" else 1.16)
	if rng.randf() < lerpf(0.09, 0.02, L):
		next_t = 0.5
		fo_c.vel += Vector2(0, -2.6)
		idx[1] = i - 1
		return
	next_t = per * rng.randf_range(0.86, 1.14)
	_go(fo_c, i, minf(next_t, 0.30))
	if i >= route.size():
		next_t = 99.0
		after(0.28, _hit_top.bind(1))


func _hit_top(w: int) -> void:
	if fin[w] > 0.0:
		return
	fin[w] = maxf(timer, 0.01)
	Sfx.play("sino")
	if w == 0:
		cheer(0.9)
		note("topo em %.2f" % timer)


func _ropes() -> void:
	for i in 2:
		var c: Climber = [me_c, fo_c][i]
		var x := -LANE if i == 0 else LANE
		ClimbWall.span(ropes[i], c.world(c.body, 0.18), wall.at(x, 15.5).origin + Vector3(0, 0.3, 0.45))


func _cams() -> void:
	var y := maxf(1.6, (me_c.body.y + fo_c.body.y) * 0.5)
	var gap := absf(me_c.body.y - fo_c.body.y)
	if state == "luzes":
		cam.to(Vector3(-0.2, 2.3, 6.4), Vector3(0, 1.8, 0), 42, 3.0)
	else:
		var m := maxf(me_c.body.y - 1.6, 1.6)
		cam.to(Vector3(-LANE * 0.5, m + 0.6, 6.0 + gap * 0.7 + y * 0.09), Vector3(-LANE * 0.35, lerpf(m, y, 0.35) + 1.9, y * 0.087), 46, 5.0)


func _chase() -> Array:
	return []


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(7, 2.4, u), lerpf(12.5, 2.2, u), lerpf(13, 7.5, u)), Vector3(0, lerpf(9, 2.4, u), 0), 46, 2.5)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.score(P(), foe_p(), Sport.num(fin[0], 2) if fin[0] > 0.0 else "%d m" % int(maxf(me_c.h[0].y, me_c.h[1].y)), Sport.num(fin[1], 2) if fin[1] > 0.0 else "%d m" % int(maxf(fo_c.h[0].y, fo_c.h[1].y)), Sport.num(maxf(timer, 0.0), 2), NAMES[stage])
	if phase != "play" or not live:
		return
	if state == "luzes":
		for i in 3:
			var on := timer > -2.0 + i
			h.draw_circle(Vector2(h.W * 0.5 + (i - 1) * 70, h.H * 0.30), 24, (Hud.CORAL if i < 2 else Hud.TEAL) if on else Color(Hud.NAVY, 0.8))
		h.hint("Aperte a direção de cada agarra: {left} {up} {right}", h.H - 60, 28)
		return
	if fin[0] > 0.0:
		return
	# próximas direções, a primeira grande
	var x := h.W * 0.5 - 150.0
	for k in 5:
		var i: int = idx[0] + 1 + k
		if i > route.size():
			break
		var sz := 74.0 if k == 0 else 44.0
		h.slab(Rect2(x, h.H - 140 - sz * 0.5, sz + 16, sz + 12), Color(Hud.CORAL if slip > 0.0 and k == 0 else Hud.NAVY, 0.9 - 0.12 * k), 10)
		h.glyph(Vector2(x + 8, h.H - 134), Ctl.glyph(_dir_of(i)), sz, k == 0)
		x += sz + 30


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	if state != "prova" or fin[0] > 0.0:
		_bt = 0.0
		return
	var per := 0.40 - 0.06 * float(P()["forca"])
	if fmod(_bt, per) < per * 0.5:
		var d := _dir_of(idx[0] + 1)
		if _bd != "":
			d = _bd
		_bd = d
		Ctl.bot_dir = {"left": Vector2(-1, 0), "right": Vector2(1, 0), "up": Vector2(0, 1)}[d]
	else:
		_bd = ""


var _bd := ""
