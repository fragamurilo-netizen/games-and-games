extends Sport
## Golfe: três buracos. Mira, escolhe o taco, força e precisão em três toques; no green, o putt.

const CLUBS := [["Driver", 236.0, 15.0], ["Madeira 3", 208.0, 17.0], ["Ferro 4", 180.0, 21.0], ["Ferro 6", 156.0, 25.0], ["Ferro 8", 132.0, 30.0], ["Pitching wedge", 106.0, 37.0], ["Sand wedge", 74.0, 47.0]]
# buraco: par, distância, desvio do green, obstáculos
const HOLES := [
	{"par": 3, "len": 148.0, "off": 0.0, "agua": [[70, 0, 26, 40]], "areia": [[136, -15, 7, 5], [152, 14, 6, 6]], "fw": []},
	{"par": 4, "len": 332.0, "off": 34.0, "agua": [[235, -28, 40, 14]], "areia": [[205, 34, 9, 6], [318, 14, 7, 5], [338, 48, 6, 6]], "fw": [[140, 2, 95, 17], [262, 18, 64, 16]]},
	{"par": 5, "len": 448.0, "off": -30.0, "agua": [[392, -8, 14, 30]], "areia": [[210, 24, 9, 6], [440, -46, 6, 7], [446, -13, 6, 5]], "fw": [[150, 0, 108, 18], [318, -14, 72, 18]]},
]
var hole := 0
var H: Dictionary = {}
var root: Node3D
var ball: Node3D
var trail: Trail
var bp := Vector3.ZERO
var bv := Vector3.ZERO
var flag := Vector3.ZERO
var strokes := 0
var st := "espera"
var st_t := 0.0
var club := 0
var aimang := 0.0
var pow := 0.0
var meter := 0.0
var err := 0.0
var an := 0.0
var swing_on := false
var stick: Node3D
var stick_kind := -1
var card: Array = []               # por pessoa: diferença para o par em cada buraco
var wind := Vector3.ZERO
var lie := "tee"
var greens: PackedVector2Array
var polys: Array = []              # [tipo, polígono]
var slope := Vector2.ZERO
var from := Vector3.ZERO
var land_cam := Vector3.ZERO
var fx_sand: GPUParticles3D
var fx_water: GPUParticles3D
var putt_max := 10.0
var spin := 0.0
var bounced := false


func _setup() -> void:
	cam.locked = true
	intro_len = 5.0
	hype_base = 0.08
	Stage.sky(self, "dia", 40.0)
	Stage.ground(self, "mato", Vector2(1600, 1600), Vector3(200, 0, 0), {"col": Color("#4f8f45"), "col2": Color("#478540")})
	Stage.hills(self, 760, 90, Color("#6d9a62"))
	ball = Gear.ball("golfe", 1.6)
	add_child(ball)
	trail = Trail.new(0.10, Color(1, 1, 1, 0.75), 40)
	add_child(trail)
	fx_sand = Fx.burst(self, "poeira", 30)
	fx_water = Fx.burst(self, "agua", 50)
	for i in ath.size():
		card.append([])
		if i != me:
			ath[i].visible = false
	_load_hole(0)


func _blob(cx: float, cz: float, rx: float, rz: float, sd: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 36:
		var a := TAU * i / 36.0
		var k := 1.0 + 0.10 * sin(a * 2.0 + sd) + 0.08 * sin(a * 3.0 + sd * 1.7)
		out.append(Vector2(cx + cos(a) * rx * k, cz + sin(a) * rz * k))
	return out


func _load_hole(n: int) -> void:
	hole = n
	H = HOLES[n]
	if root != null:
		root.queue_free()
	root = Node3D.new()
	add_child(root)
	polys = []
	var L: float = H["len"]
	var off: float = H["off"]
	flag = Vector3(L + rng.randf_range(-5, 5), 0.10, off + rng.randf_range(-4, 4))
	for f: Array in H["fw"]:
		var p := _blob(f[0], f[1], f[2], f[3], n + 1)
		polys.append(["fairway", p])
		Stage.patch(root, "grama", p, 0.03 + 0.012 * polys.size(), {"col": Color("#6cb854"), "col2": Color("#63ad4d")})
	var col := _blob(L, off, 19, 16, n + 4)
	polys.append(["fairway", col])
	Stage.patch(root, "grama", col, 0.075, {"col": Color("#6cb854"), "col2": Color("#63ad4d")})
	greens = _blob(L, off, 14.5, 12, n + 4)
	Stage.patch(root, "grama", greens, 0.10, {"col": Color("#8fd873"), "col2": Color("#86cf6b")})
	for w: Array in H["agua"]:
		var p := _blob(w[0], w[1], w[2], w[3], n + 7)
		polys.append(["agua", p])
		var big := _blob(w[0], w[1], w[2] + 1.6, w[3] + 1.6, n + 7)
		Stage.patch(root, "areia", big, 0.05, {"col": Color("#c9b98a"), "col2": Color("#bfae80")})
		var m := Stage.patch(root, "grama", p, 0.09)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#2f86b8")
		sm.roughness = 0.08
		sm.metallic_specular = 0.9
		m.material_override = sm
	for w: Array in H["areia"]:
		var p := _blob(w[0], w[1], w[2], w[3], n + 2)
		polys.append(["areia", p])
		Stage.patch(root, "areia", p, 0.115)
	# árvores fora da linha de jogo
	var tr: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 40 + n
	for i in 260:
		var x := r.randf_range(-30, L + 90)
		var side := -1.0 if i % 2 == 0 else 1.0
		var mid := lerpf(0.0, off, clampf(x / L, 0, 1))
		var z := mid + side * r.randf_range(36, 95)
		if _surface(Vector3(x, 0, z)) == "rough" and Vector2(x - L, z - off).length() > 32:
			tr.append(Vector3(x, 0, z))
	Stage.trees(root, tr, "arvore", n + 2)
	Stage.stand(root, Vector3(L + 30, 0, off + 16), Vector3(L + 30, 0, off - 16), 9, {"seed": n})
	var b := Build.new()
	b.color(Color("#7fc862"), 0.9)
	b.box(Vector3(0, 0.04, 0), Vector3(9, 0.08, 7))
	b.color(Stage.CORAL, 0.6)
	for s: float in [-2.6, 2.6]:
		b.ball(Vector3(0.4, 0.14, s), 0.09)
	b.color(Color.WHITE, 0.5)
	b.cyl(flag, flag + Vector3(0, 2.4, 0), 0.02, 8)
	b.color(Color("#12141a"), 1.0)
	b.cyl(flag + Vector3(0, -0.05, 0), flag + Vector3(0, 0.006, 0), 0.085, 20)
	b.color(Hud.CORAL, 0.8)
	b.tri(flag + Vector3(0, 2.4, 0), flag + Vector3(0, 1.85, 0), flag + Vector3(0.0, 2.12, 0.85))
	b.tri(flag + Vector3(0, 2.4, 0), flag + Vector3(0.0, 2.12, 0.85), flag + Vector3(0, 1.85, 0))
	root.add_child(b.node())
	slope = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.03, 0.12)
	wind = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.5, byd(2.5, 4.0, 5.5))
	bp = Vector3(0, 0.10, 0)
	strokes = 0


func _surface(p: Vector3) -> String:
	var v := Vector2(p.x, p.z)
	if absf(p.x) < 4.5 and absf(p.z) < 3.5:
		return "tee"
	if not greens.is_empty() and Geometry2D.is_point_in_polygon(v, greens):
		return "green"
	for i in range(polys.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(v, polys[i][1]):
			return polys[i][0]
	return "rough"


func _gy(s: String) -> float:
	return {"tee": 0.08, "green": 0.10, "fairway": 0.075, "areia": 0.115, "agua": 0.09}.get(s, 0.0) as float


func _intro_cam(u: float) -> void:
	cam.to(Vector3(flag.x - 26 - 10 * u, 11 - 4 * u, flag.z + 18), flag + Vector3(0, 1, 0), 42, 3.0)


func _play() -> void:
	_start_hole()


func _start_hole() -> void:
	hud.say("BURACO %d" % (hole + 1), "Par %d · %d m" % [H["par"], int(H["len"])], Hud.GOLD, 2.4)
	_address()


func _putting() -> bool:
	return lie == "green"


func _dist() -> float:
	return Vector2(flag.x - bp.x, flag.z - bp.z).length()


func _address() -> void:
	st = "mira"
	st_t = 0.0
	lie = _surface(bp)
	aimang = atan2(flag.z - bp.z, flag.x - bp.x)
	var d := _dist()
	pow = 0.0
	meter = 0.0
	swing_on = false
	an = 0.0
	if _putting():
		putt_max = clampf(ceilf(d * 1.7 + 1.0), 3.0, 40.0)
	else:
		club = CLUBS.size() - 1
		for i in CLUBS.size():
			if float(CLUBS[i][1]) * _lie_k() >= d - 4.0:
				club = i
		if lie != "tee" and club == 0:
			club = 1
		if float(CLUBS[club][1]) * _lie_k() < d - 4.0:
			club = 1 if lie != "tee" else 0
	bp.y = _gy(lie) + 0.03
	ball.position = bp
	trail.clear()
	_make_stick()
	_stance()
	A().play("parado") if false else null
	cam.cut(_back(4.6, 1.9), _ahead(18.0, 0.6), 44)


func _lie_k() -> float:
	return {"rough": 0.82, "areia": 0.62}.get(lie, 1.0) as float


func _dir() -> Vector3:
	return Vector3(cos(aimang), 0, sin(aimang))


func _back(b: float, h: float) -> Vector3:
	return bp - _dir() * b + Vector3(0, h, 0) + Vector3(-sin(aimang), 0, cos(aimang)) * -0.55


func _ahead(d: float, h: float) -> Vector3:
	return bp + _dir() * d + Vector3(0, h, 0)


func _make_stick() -> void:
	var k := 2 if _putting() else (0 if club < 2 else 1)
	if k == stick_kind:
		return
	stick_kind = k
	if stick != null:
		stick.queue_free()
	var b := Build.new()
	var L := 0.98 if k == 0 else 0.92
	b.color(Color("#22252d"), 0.8)
	b.cyl(Vector3(0, 0, -0.08), Vector3(0, 0, 0.2), 0.013, 8)
	b.color(Color("#d8dce4"), 0.25)
	b.cyl(Vector3(0, 0, 0.2), Vector3(0, 0, L), 0.006, 6)
	if k == 0:
		b.color(Color("#1a1c24"), 0.25)
		b.ball(Vector3(-0.02, 0.035, L), 0.05, 14, Vector3(0.9, 1.25, 0.7))
	elif k == 1:
		b.box(Vector3(0, 0.03, L + 0.01), Vector3(0.018, 0.085, 0.045), Basis(Vector3(0, 1, 0), 0.4))
	else:
		b.box(Vector3(0, 0.02, L), Vector3(0.03, 0.11, 0.028))
	stick = b.node()
	A().add_child(stick)


func _stance() -> void:
	var a := A()
	a.rotation.y = -aimang
	var z := a.basis.z
	var k := a.hip_h / 0.95
	# ponta do taco no endereçamento
	var reach := (0.36 + 0.545 * 0.94) * k
	a.position = Vector3(bp.x, _gy(lie), bp.z) - z * (reach + 0.02) - a.basis.x * 0.05
	_anim()


func _anim() -> void:
	var a := A()
	var r: Dictionary
	if _putting() or (stick_kind == 2 and st == "voo"):
		r = Athlete.sample_keys(Strokes.GOLF, 0.0).duplicate()
		var s := sin(an) * 0.34
		r["hl"] = (r["hl"] as Vector3) + Vector3(s * 0.45, absf(s) * 0.05, 0)
		r["club"] = (r["club"] as Vector3) + Vector3(s, absf(s) * 0.2, 0)
		r["spine"] = Vector3(44, s * 20, 3)
	else:
		r = Athlete.sample_keys(Strokes.GOLF, an)
	r = Strokes.fix(a, r)
	a.set_rig(r, 0.15)
	a.grip = [1.0, 1.0]
	Strokes.place(stick, r)


func _tick(dt: float) -> void:
	st_t += dt
	match st:
		"mira":
			var turn := (0.10 if not _putting() else 0.16) * (1.0 + minf(st_t, 1.0))
			aimang += Ctl.dir.x * dt * turn
			if not _putting():
				if Ctl.hit("up"):
					club = maxi(club - 1, 0 if lie == "tee" else 1)
					_make_stick()
				if Ctl.hit("down"):
					club = mini(club + 1, CLUBS.size() - 1)
					_make_stick()
			_stance()
			cam.to(_back(4.6 if not _putting() else 3.2, 1.9 if not _putting() else 1.5), _ahead(18.0 if not _putting() else 4.0, 0.6 if not _putting() else 0.0), 44, 6.0)
			if Ctl.hit("a") and st_t > 0.4:
				st = "forca"
				st_t = 0.0
		"forca":
			meter = minf(1.0, st_t / byd(1.45, 1.25, 1.05))
			pow = meter
			an = -meter * 1.2 if _putting() else 0.75 * ease(meter, 0.6)
			_anim()
			if (Ctl.hit("a") and st_t > 0.12) or meter >= 1.0:
				st = "volta"
				st_t = 0.0
				set_meta("an0", an)
		"volta":
			var T := byd(0.80, 0.66, 0.54) * lerpf(0.75, 1.0, pow)
			meter = lerpf(pow, 0.0, st_t / T)
			var u := clampf(st_t / T, 0, 1)
			an = lerpf(float(get_meta("an0")), 0.0, u) if _putting() else (lerpf(float(get_meta("an0")), 1.0, u * u))
			_anim()
			if (Ctl.hit("a") and st_t > 0.15) or meter < -0.14:
				err = clampf(meter, -0.14, 0.2)
				if absf(err) < 0.016:
					err = 0.0
				_strike()
		"voo":
			an += dt * (3.5 if _putting() or stick_kind == 2 else 1.0)
			if stick_kind == 2:
				an = minf(an, 1.0)
			_anim()
			_fly(dt)
		_:
			an += dt if stick_kind != 2 else 0.0
			_anim()


func _strike() -> void:
	strokes += 1
	st = "voo"
	st_t = 0.0
	from = bp
	bounced = false
	spin = 0.0
	an = 1.0 if not _putting() else 0.0
	var d := _dir()
	if _putting():
		var dist := putt_max * pow
		var a := err * 0.35
		bv = d.rotated(Vector3.UP, a) * sqrt(2.0 * 0.62 * maxf(dist, 0.05))
		Sfx.play("golfe", 0.35, 1.2)
		return
	var c: Array = CLUBS[club]
	var carry := float(c[1]) * _lie_k() * maxf(pow, 0.06) * (1.0 - absf(err) * 0.9)
	carry *= 1.0 + rng.randfn(0.0, 0.012 if lie in ["tee", "fairway"] else 0.05)
	var th := deg_to_rad(float(c[2]))
	var v := sqrt(carry * 9.8 / sin(2.0 * th))
	var dd := d.rotated(Vector3.UP, err * 0.55)
	bv = dd * v * cos(th) + Vector3(0, v * sin(th), 0)
	spin = err * 9.0
	Sfx.play("golfe", 0.9)
	if err == 0.0 and pow > 0.5:
		hud.pop("PERFEITO!", Hud.GOLD)
		Sfx.play("perfeito", 0.6)
	elif absf(err) > 0.08:
		hud.pop("TORTA!", Hud.CORAL)
	if lie == "areia":
		Fx.at(fx_sand, bp)
	land_cam = Vector3.ZERO


func _fly(dt: float) -> void:
	var gy := _gy(_surface(bp)) + 0.03
	var air := bp.y > gy + 0.02 or bv.y > 0.5
	if air:
		bv.y -= 9.8 * dt
		bv += wind * dt * 0.35
		bv += Vector3(-bv.z, 0, bv.x).normalized() * -spin * dt * (0.0 if bounced else 1.0)
	bp += bv * dt
	var s := _surface(bp)
	gy = _gy(s) + 0.03
	if bp.y <= gy:
		bp.y = gy
		if s == "agua":
			Fx.at(fx_water, bp)
			Sfx.play("mergulho_limpo", 0.6)
			hud.say("NA ÁGUA", "Uma tacada de penalidade", Hud.CORAL, 2.0)
			Sfx.aww(0.6)
			strokes += 1
			st = "parou"
			bp = from
			after(2.0, _next_shot)
			return
		if bv.y < -1.2:
			var k := {"green": 0.32, "fairway": 0.42, "tee": 0.4, "rough": 0.22, "areia": 0.05}[s] as float
			bv.y = -bv.y * k
			var f := {"green": 0.62 - float(CLUBS[club][2]) * 0.009, "fairway": 0.66, "tee": 0.6, "rough": 0.4, "areia": 0.08}[s] as float
			bv.x *= f
			bv.z *= f
			if s == "areia":
				Fx.at(fx_sand, bp)
			Sfx.play("quique", 0.3, 1.4)
			bounced = true
		else:
			bv.y = 0.0
			var h := Vector2(bv.x, bv.z)
			var fr := {"green": 0.62, "fairway": 2.6, "tee": 2.4, "rough": 6.0, "areia": 20.0}[s] as float
			if s == "green":
				h += slope * dt * clampf(h.length() / 1.2, 0.15, 1.0)
			h = h.move_toward(Vector2.ZERO, fr * dt)
			bv.x = h.x
			bv.z = h.y
			# buraco
			var hd := Vector2(flag.x - bp.x, flag.z - bp.z).length()
			if hd < byd(0.17, 0.14, 0.12) and h.length() < 2.3:
				_holed()
				return
			if h.length() < 0.03:
				st = "parou"
				ball.position = bp
				_say_result()
				after(1.7, _next_shot)
	ball.position = bp
	ball.rotation.x += dt * 9.0
	if stick_kind != 2:
		trail.push(bp, cam.position)
	# câmeras
	if stick_kind == 2:
		cam.to(bp - (flag - bp).normalized() * 2.2 + Vector3(0, 1.2, 0), bp.lerp(flag, 0.5), 42, 3.5)
	elif st_t < 1.1:
		cam.to(from - _dir() * 5.4 + Vector3(0, 2.2, 0), bp, 34, 8.0)
	else:
		if land_cam == Vector3.ZERO and (bv.y < 0.0 or st_t > 1.6):
			var tt := (bv.y + sqrt(maxf(0.0, bv.y * bv.y + 19.6 * bp.y))) / 9.8
			var L := bp + Vector3(bv.x, 0, bv.z) * tt
			var f := Vector3(bv.x, 0, bv.z).normalized()
			land_cam = Vector3(L.x, 0, L.z) + f * 17.0 + Vector3(-f.z, 0, f.x) * 7.0 + Vector3(0, 4.2, 0)
			cam.cut(land_cam, bp, 40)
		if land_cam != Vector3.ZERO:
			cam.to(land_cam, bp, clampf(900.0 / maxf(cam.pos.distance_to(bp), 12.0), 16, 46), 9.0)
		else:
			cam.to(from - _dir() * 5.4 + Vector3(0, 2.6, 0), bp, 24, 8.0)


func _say_result() -> void:
	var s := _surface(bp)
	var d := _dist()
	if stick_kind == 2:
		return
	var nm := {"green": "NO GREEN", "fairway": "NA PISTA", "rough": "NO MATO", "areia": "NA AREIA", "tee": "CURTA"}[s] as String
	hud.say(nm, "%s m até a bandeira" % Sport.num(d, 1 if d < 30 else 0), Hud.GOLD if s == "green" else Hud.WHITE, 1.6)
	if s == "green":
		cheer(0.7 if d < 4 else 0.45)


func _next_shot() -> void:
	if strokes >= int(H["par"]) + 4:
		_close(int(H["par"]) + 5)
		return
	_address()


func _holed() -> void:
	bp = flag + Vector3(0, -0.12, 0)
	ball.position = bp
	Sfx.play("quique", 0.5, 0.7)
	_close(strokes)


func _close(n: int) -> void:
	st = "fim_buraco"
	var d := n - int(H["par"])
	card[me].append(d)
	var nm := "HOLE IN ONE!" if n == 1 else ({-3: "ALBATROZ!", -2: "EAGLE!", -1: "BIRDIE!", 0: "PAR", 1: "BOGEY", 2: "BOGEY DUPLO"}.get(d, "+%d" % d) as String)
	hud.say(nm, "%d tacadas" % n, Hud.GOLD if d < 0 else (Hud.WHITE if d == 0 else Hud.CORAL), 2.6)
	if d < 0:
		cheer(1.0)
	elif d > 0:
		Sfx.aww(0.5)
	for i in people.size():
		if i != me:
			var m := lerpf(0.75, -0.62, clampf((power(i) - 0.35) / 0.65, 0, 1)) - (0.25 if H["par"] == 5 else 0.0)
			card[i].append(clampi(roundi(m + rng.randfn(0, 0.62)), -2, 3))
	after(3.0, func() -> void:
		if hole >= HOLES.size() - 1:
			finish(_table(), 1.0)
		else:
			_load_hole(hole + 1)
			_start_hole())


func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var s := 0
		for v: int in card[i]:
			s += v
		if i == me and st not in ["fim_buraco"]:
			s += maxi(0, strokes - int(H["par"]))
		rows.append({"p": people[i], "valor": s - power(i) * 0.01, "txt": "PAR" if s == 0 else ("%+d" % s)})
	return Sport.rank(rows, true)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board(str(ev["prova"]), _table())
	h.clock("%d" % (hole + 1), "BURACO")
	h.text(Vector2(h.W - 60, 176), "Par %d · tacada %d" % [H["par"], strokes + (1 if st in ["mira", "forca", "volta"] else 0)], 24, Hud.WHITE, "destaque", 1, 6)
	h.text(Vector2(h.W - 60, 212), "%s m" % Sport.num(_dist(), 1 if _dist() < 30 else 0), 34, Hud.GOLD, "destaque", 1, 6)
	if st not in ["mira", "forca", "volta"]:
		return
	if _putting():
		# inclinação do green
		var c := Vector2(h.W - 130, 350)
		h.draw_circle(c, 56, Color(Hud.NAVY, 0.85), true, -1, true)
		var v := slope.rotated(-aimang - PI / 2)
		_arrow(h, c, v.normalized() * 40.0, Hud.TEAL)
		h.text(c + Vector2(0, 88), "INCLINAÇÃO %s" % Sport.num(slope.length() * 30.0, 1), 20, Hud.WHITE, "destaque", 0, 5)
	else:
		var c := Vector2(h.W - 130, 350)
		h.draw_circle(c, 56, Color(Hud.NAVY, 0.85), true, -1, true)
		var v := Vector2(wind.x, wind.z).rotated(-aimang - PI / 2)
		_arrow(h, c, v.normalized() * 40.0, Hud.TEAL)
		h.text(c + Vector2(0, 88), "VENTO %s m/s" % Sport.num(wind.length(), 1), 20, Hud.WHITE, "destaque", 0, 5)
		h.text(Vector2(h.W * 0.5, h.H - 168), "%s · até %d m" % [CLUBS[club][0], int(float(CLUBS[club][1]) * _lie_k())], 28, Hud.WHITE, "destaque", 0, 7)
	# medidor
	var w := 720.0
	var r := Rect2(h.W * 0.5 - w * 0.5, h.H - 130, w, 26)
	h.rect(r.grow(5), Color(Hud.NAVY, 0.9), 10)
	var x0 := r.position.x + w * 0.14
	var ww := w * 0.86
	h.rect(Rect2(x0 - ww * 0.05, r.position.y, ww * 0.10, 26), Color(Hud.TEAL, 0.5), 4)
	h.rect(Rect2(x0 - ww * 0.016, r.position.y, ww * 0.032, 26), Hud.GOLD, 3)
	var need := _dist() / (putt_max if _putting() else float(CLUBS[club][1]) * _lie_k())
	if need < 1.0:
		h.rect(Rect2(x0 + ww * need - 3, r.position.y - 8, 6, 42), Hud.CORAL, 3)
	if st != "mira":
		h.rect(Rect2(x0, r.position.y + 8, ww * pow, 10), Color(1, 1, 1, 0.5), 4)
		h.rect(Rect2(x0 + ww * meter - 4, r.position.y - 6, 8, 38), Color.WHITE, 3)
	var tip := "{left}{right} mira  ·  {up}{down} troca o taco  ·  {a} começa a tacada"
	if _putting():
		tip = "{left}{right} mira  ·  {a} começa o putt"
	h.hint({"mira": tip, "forca": "{a} na força certa", "volta": "{a} na faixa dourada"}[st], h.H - 50, 24)


func _arrow(h: Hud, c: Vector2, v: Vector2, col: Color) -> void:
	var n := v.normalized()
	var s := Vector2(-n.y, n.x)
	h.draw_line(c - v, c + v * 0.6, col, 7, true)
	h.draw_colored_polygon(PackedVector2Array([c + v, c + v * 0.35 + s * 17, c + v * 0.35 - s * 17]), col)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var need := _dist() / (putt_max if _putting() else float(CLUBS[club][1]) * _lie_k())
	if _putting():
		need += 0.03
	else:
		need = need * 0.96
	match st:
		"mira":
			Ctl.bot_btn["a"] = st_t > 0.8
			if _putting():
				var side := slope.dot(Vector2(-sin(aimang), cos(aimang)))
				Ctl.bot_dir.x = -signf(side) if st_t < absf(side) * 0.9 else 0.0
		"forca":
			Ctl.bot_btn["a"] = meter >= minf(need, 0.99) - 0.008
		"volta":
			Ctl.bot_btn["a"] = meter <= 0.02 + rng.randf() * 0.01
