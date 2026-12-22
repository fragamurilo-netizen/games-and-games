extends Duel
## Boxe e taekwondo.

const BOX := {
	"a": {"c": "jab_e", "l": "mao_e", "reach": 1.16, "dmg": 4.0, "sta": 5.0, "sp": 1.6, "end": 0.60, "high": true},
	"b": {"c": "direto_d", "l": "mao_d", "reach": 1.20, "dmg": 7.5, "sta": 9.0, "sp": 1.4, "end": 0.70, "high": true},
	"x": {"c": "gancho_e", "l": "mao_e", "reach": 1.02, "dmg": 9.5, "sta": 12.0, "sp": 1.3, "end": 0.75, "high": true},
	"y": {"c": "uper_e", "l": "mao_e", "reach": 0.98, "dmg": 10.5, "sta": 13.0, "sp": 1.3, "end": 0.78, "high": false},
}
const TKD := {
	"a": {"c": "chute_frontal_d", "l": "pe_d", "reach": 1.55, "dmg": 2.0, "sta": 9.0, "sp": 1.7, "end": 1.15, "high": false, "pts": 2},
	"b": {"c": "chute_alto_d", "l": "pe_d", "reach": 1.50, "dmg": 3.0, "sta": 15.0, "sp": 1.75, "end": 1.55, "high": true, "pts": 3},
	"x": {"c": "chute_giro", "l": "pe_d", "reach": 1.55, "dmg": 4.0, "sta": 20.0, "sp": 1.25, "end": 1.25, "high": true, "pts": 5},
	"y": {"c": "jab_e", "l": "mao_e", "reach": 1.10, "dmg": 1.0, "sta": 5.0, "sp": 1.5, "end": 0.62, "high": false, "pts": 1},
}
var tkd := false
var AT: Dictionary = BOX
var F: Array = []
var rnd := 0
var clock := 40.0
var RL := 40.0
var st := "espera"
var st_t := 0.0
var cards := [0, 0]                # pontos dos juízes
var round_pts := [0.0, 0.0]
var count := 0.0
var rise := 0.0
var ax := Vector3(1, 0, 0)
var fx: GPUParticles3D
var lim := 2.7


func _setup() -> void:
	tkd = str(ev["p"]["tipo"]) == "tkd"
	AT = TKD if tkd else BOX
	RL = 34.0 if tkd else 40.0
	hype_base = 0.3
	intro_len = 5.0
	_split()
	Stage.sky(self, "interno", 60)
	if tkd:
		lim = 3.6
		Stage.arena(self, 13, 11, 15, {"open": [], "seat": Color("#17c3b2"), "seat2": Color("#2457c8")})
		Stage.ground(self, "tatame", Vector2(28, 24), Vector3.ZERO, {"col": Color("#2c4fa8"), "col2": Color("#2c4fa8")})
		var o := PackedVector2Array()
		for i in 8:
			o.append(Vector2.from_angle(TAU * (i + 0.5) / 8) * 4.33)
		Stage.patch(self, "tatame", o, 0.006, {"col": Color("#d8463c"), "col2": Color("#d8463c")})
	else:
		lim = 2.7
		Stage.arena(self, 12, 10, 16, {"seat": Color("#c8342c"), "seat2": Color("#2a2f55")})
		Stage.ground(self, "concreto", Vector2(26, 22), Vector3.ZERO, {"col": Color("#2a3154"), "col2": Color("#262c4c")})
		_ring()
	fx = Fx.burst(self, "suor", 24)
	_gear()
	_reset()


func _ring() -> void:
	var b := Build.new()
	b.color(Stage.NAVY, 0.8)
	b.box(Vector3(0, 0.45, 0), Vector3(7.6, 0.9, 7.6))
	b.color(Color("#5fb0e8"), 0.95)
	b.box(Vector3(0, 0.905, 0), Vector3(7.5, 0.02, 7.5))
	var cs := [Color("#d8303a"), Color("#f4f4f4"), Color("#2a5ad0"), Color("#f4f4f4")]
	var P4 := [Vector3(-3.15, 0, 3.15), Vector3(3.15, 0, 3.15), Vector3(3.15, 0, -3.15), Vector3(-3.15, 0, -3.15)]
	for i in 4:
		b.color(cs[i], 0.6)
		b.cyl(P4[i] + Vector3(0, 0.9, 0), P4[i] + Vector3(0, 2.35, 0), 0.06, 10)
		b.box(P4[i] * 0.96 + Vector3(0, 1.75, 0), Vector3(0.22, 1.05, 0.22), Basis(Vector3.UP, PI / 4))
		var q: Vector3 = P4[(i + 1) % 4]
		for k in 4:
			b.color([Color("#d8303a"), Color("#f4f4f4"), Color("#2a5ad0"), Color("#f4f4f4")][k], 0.6)
			var y := 1.30 + k * 0.30
			b.cyl(P4[i] * 0.95 + Vector3(0, y, 0), q * 0.95 + Vector3(0, y, 0), 0.02, 8)
	add_child(b.node())
	Stage.label(self, "PÓDIO 2028", Vector3(0, 0.922, 0), 1.0, Color(1, 1, 1, 0.55), Vector3(-90, 0, 0))


func _gear() -> void:
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		if tkd:
			Gear.helmet(a, "boxe", Color("#d8303a") if i == 0 else Color("#2a5ad0"))
			Gear.vest(a, Color("#d8303a") if i == 0 else Color("#2a5ad0"))
		else:
			for s in 2:
				var b := Build.new()
				b.color(Color("#d8303a") if i == 0 else Color("#2a5ad0"), 0.3)
				b.ball(Vector3(0, 0, 0), 0.075, 28, Vector3(0.95, 1.12, 1.25))
				b.color(Color("#f4f4f4"), 0.5)
				b.cyl(Vector3(0, 0, -0.05), Vector3(0, 0, -0.13), 0.048, 12)
				var n := b.node()
				var bi := 8 if s == 0 else 12
				var f := (a.palm_local(s)).normalized()
				var up := Vector3(0, 0, 1)
				a.attach(bi, n, Transform3D(Basis(up.cross(f).normalized(), f.cross(up.cross(f).normalized()), f), a.palm_local(s) * 1.05 - Vector3(0.02 if s == 1 else -0.02, 0, 0)))
				a.grip = [1.0, 1.0]


func _swapped() -> void:
	F.clear()
	var a := away[0]
	if tkd:
		Gear.helmet(a, "boxe", Color("#2a5ad0"))
		Gear.vest(a, Color("#2a5ad0"))
	else:
		_gear_one(a)
	_reset()


func _gear_one(a: Athlete) -> void:
	var keep := home[0]
	home[0] = a
	var c := away[0]
	away[0] = a
	# só o adversário novo recebe luvas azuis
	for s in 2:
		var b := Build.new()
		b.color(Color("#2a5ad0"), 0.3)
		b.ball(Vector3(0, 0, 0), 0.075, 28, Vector3(0.95, 1.12, 1.25))
		b.color(Color("#f4f4f4"), 0.5)
		b.cyl(Vector3(0, 0, -0.05), Vector3(0, 0, -0.13), 0.048, 12)
		var f := (a.palm_local(s)).normalized()
		var up := Vector3(0, 0, 1)
		var x := up.cross(f).normalized()
		a.attach(8 if s == 0 else 12, b.node(), Transform3D(Basis(x, f.cross(x), f), a.palm_local(s) * 1.05 - Vector3(0.02 if s == 1 else -0.02, 0, 0)))
	a.grip = [1.0, 1.0]
	home[0] = keep
	away[0] = c


func _fy() -> float:
	return 0.0 if tkd else 0.915


func _reset() -> void:
	F = []
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		F.append({"a": a, "pos": Vector3(-0.85 if i == 0 else 0.85, _fy(), 0), "st": "livre", "t": 0.0, "k": "", "hit": false, "hp": 100.0, "sta": 100.0, "kd": 0, "vel": Vector3.ZERO, "esq": 0.0, "contra": 0.0, "think": 0.4, "mv": Vector2.ZERO, "gd": false})
		a.play("guarda", {"blend": 0.1, "from": i * 0.2})
	_place()


func _place() -> void:
	for i in 2:
		var f: Dictionary = F[i]
		var o: Dictionary = F[1 - i]
		var a: Athlete = f["a"]
		a.position = f["pos"]
		var d: Vector3 = (o["pos"] as Vector3) - (f["pos"] as Vector3)
		if f["st"] != "queda":
			a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 0.35)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(-2.4 + u, _fy() + 1.5, 4.6 - u), Vector3(0, _fy() + 1.1, 0), 42, 3.0)


func _match() -> void:
	rnd = 0
	cards = [0, 0]
	_reset()
	_round()


func _round() -> void:
	rnd += 1
	clock = RL
	round_pts = [0.0, 0.0]
	st = "luta"
	st_t = 0.0
	for i in 2:
		F[i]["pos"] = Vector3(-0.9 if i == 0 else 0.9, _fy(), 0)
		F[i]["st"] = "livre"
		F[i]["sta"] = minf(100.0, float(F[i]["sta"]) + 45.0)
		F[i]["hp"] = minf(100.0, float(F[i]["hp"]) + 12.0)
		(F[i]["a"] as Athlete).play("guarda", {"blend": 0.2})
	hud.pop("ROUND %d" % rnd, Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.35), 1.8)
	Sfx.play("sino" if not tkd else "apito", 0.7)


func _tick(dt: float) -> void:
	st_t += dt
	match st:
		"luta":
			clock -= dt
			_player()
			_ai(dt)
			for i in 2:
				_step_f(i, dt)
			_sep()
			if clock <= 0.0:
				_end_round()
		"contagem":
			_counting(dt)
		_:
			for i in 2:
				_step_f(i, dt)
	_place()
	_cams()


func _start(i: int, k: String) -> bool:
	var f: Dictionary = F[i]
	if f["st"] != "livre" or float(f["sta"]) < 4.0:
		return false
	var m: Dictionary = AT[k]
	f["st"] = "golpe"
	f["k"] = k
	f["t"] = 0.0
	f["hit"] = false
	f["gd"] = false
	f["sta"] = maxf(0.0, float(f["sta"]) - float(m["sta"]) * (0.8 if not tkd else 1.5))
	var a: Athlete = f["a"]
	a.play(m["c"], {"blend": 0.07, "loop": false, "speed": float(m["sp"]) * lerpf(0.8, 1.0, float(f["sta"]) / 100.0)})
	a.clip_loop = false
	Sfx.play("vento_passa", 0.25, 1.5)
	return true


func _player() -> void:
	var f: Dictionary = F[0]
	f["mv"] = Vector2(Ctl.dir.x, Ctl.dir.y)
	f["gd"] = Ctl.held("l") and f["st"] == "livre"
	for k: String in ["a", "b", "x", "y"]:
		if Ctl.hit(k):
			_start(0, k)
	if Ctl.hit("r"):
		_dodge(0)


func _dodge(i: int) -> void:
	var f: Dictionary = F[i]
	if f["st"] == "livre" and float(f["sta"]) > 6.0:
		f["st"] = "esquiva"
		f["t"] = 0.0
		f["esq"] = 0.36
		f["sta"] = float(f["sta"]) - 5.0


func _ai(dt: float) -> void:
	var f: Dictionary = F[1]
	var o: Dictionary = F[0]
	var L := lv()
	f["think"] = float(f["think"]) - dt
	var d := (f["pos"] as Vector3).distance_to(o["pos"])
	if o["st"] == "golpe" and not o["hit"] and not o.has("visto"):
		o["visto"] = 1
		if rng.randf() < (0.16 + 0.42 * L if not tkd else 0.42 + 0.38 * L):
			if rng.randf() < 0.4:
				_dodge(1)
			else:
				f["gd"] = true
				f["think"] = maxf(float(f["think"]), 0.35)
	if o["st"] != "golpe":
		o.erase("visto")
	if float(f["think"]) > 0.0 or f["st"] != "livre":
		return
	f["gd"] = rng.randf() < 0.18
	f["think"] = rng.randf_range(0.18, 0.62) * lerpf(1.5, 0.72, L)
	var want := 1.28 if tkd else 0.98
	if d > want + 0.1:
		f["mv"] = Vector2(1, rng.randf_range(-0.4, 0.4))
	elif d < want - 0.22:
		f["mv"] = Vector2(-1, rng.randf_range(-0.6, 0.6))
	else:
		f["mv"] = Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1))
	if d < want + 0.22 and float(f["sta"]) > 18.0 and rng.randf() < (0.42 + 0.4 * L) * (0.45 if tkd else 1.0):
		var r := rng.randf()
		_start(1, "a" if r < 0.42 else ("b" if r < 0.72 else ("x" if r < 0.88 else "y")))


func _step_f(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	var o: Dictionary = F[1 - i]
	var a: Athlete = f["a"]
	f["t"] = float(f["t"]) + dt
	f["contra"] = maxf(0.0, float(f["contra"]) - dt)
	var d3: Vector3 = (o["pos"] as Vector3) - (f["pos"] as Vector3)
	d3.y = 0
	var dist := d3.length()
	var u := d3.normalized()
	var side := Vector3(-u.z, 0, u.x)
	var pos: Vector3 = f["pos"]
	a.ik = {}
	match f["st"]:
		"livre":
			f["sta"] = minf(100.0, float(f["sta"]) + dt * (5.0 if f["gd"] else 10.0))
			var mv: Vector2 = f["mv"]
			var sp := (1.35 if not tkd else 1.6) * (0.55 if f["gd"] else 1.0)
			f["vel"] = (f["vel"] as Vector3).lerp((u * mv.x * (1.0 if mv.x > 0 else 0.85) + side * mv.y * 0.7) * sp, 1.0 - exp(-dt * 9.0))
			pos += (f["vel"] as Vector3) * dt
			a.speed = 1.0 + (f["vel"] as Vector3).length() * 0.7
			if f["gd"]:
				var hd := a.to_local(a.bone_pos(4))
				a.ik = {"mao_e": {"pos": hd + Vector3(0.09, 0.02, 0.17), "w": 0.9}, "mao_d": {"pos": hd + Vector3(-0.09, 0.02, 0.17), "w": 0.9}}
			a.layers = {}
		"esquiva":
			f["esq"] = float(f["esq"]) - dt
			var w := sin(clampf(float(f["t"]) / 0.40, 0, 1) * PI)
			a.layers = {1: Vector3(-20.0 * w, 0, 14.0 * w), 2: Vector3(-12.0 * w, 0, 8.0 * w)}
			pos -= u * dt * 0.8
			if float(f["t"]) > 0.40:
				f["st"] = "livre"
				a.layers = {}
		"golpe":
			var m: Dictionary = AT[f["k"]]
			var pk := Clips.peak(m["c"], m["l"])
			var ct := a.clip_t
			var w := clampf(1.0 - absf(ct - pk) / 0.16, 0, 1)
			var op: Athlete = o["a"]
			var tgt := op.bone_pos(4) + Vector3(0, 0.08, 0) if m["high"] else op.bone_pos(2)
			tgt -= u * (0.13 if str(m["l"]).begins_with("mao") else 0.18)
			if dist < float(m["reach"]) + 0.25 and str(m["l"]).begins_with("mao"):
				a.ik = {m["l"]: {"pos": a.to_local(tgt), "w": smoothstep(0, 1, w)}}
			if ct < pk:
				pos += u * dt * (0.9 if dist > 0.85 else 0.0)
			if not f["hit"] and ct >= pk - 0.03:
				f["hit"] = true
				_impact(i, m, dist)
			if ct >= float(m["end"]):
				f["st"] = "livre"
				a.play("guarda", {"blend": 0.16})
		"dor":
			pos -= u * dt * 0.7 * maxf(0.0, 1.0 - float(f["t"]) * 3.0)
			if float(f["t"]) > (0.30 if not tkd else 0.42):
				f["st"] = "livre"
				a.play("guarda", {"blend": 0.15})
	if tkd:
		var p2 := Vector2(pos.x, pos.z).limit_length(lim)
		pos.x = p2.x
		pos.z = p2.y
	else:
		pos.x = clampf(pos.x, -lim, lim)
		pos.z = clampf(pos.z, -lim, lim)
	f["pos"] = pos


func _sep() -> void:
	var d: Vector3 = (F[1]["pos"] as Vector3) - (F[0]["pos"] as Vector3)
	var m := 0.72 if not tkd else 0.8
	if d.length() < m:
		var k := (m - d.length()) * 0.5
		var u := d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
		F[0]["pos"] = (F[0]["pos"] as Vector3) - u * k
		F[1]["pos"] = (F[1]["pos"] as Vector3) + u * k


func _impact(i: int, m: Dictionary, dist: float) -> void:
	var f: Dictionary = F[i]
	var o: Dictionary = F[1 - i]
	if dist > float(m["reach"]) or o["st"] == "queda":
		return
	if float(o["esq"]) > 0.0 and o["st"] == "esquiva":
		o["contra"] = 0.9
		if i == 1:
			hud.pop("ESQUIVOU!", Hud.TEAL)
		return
	var oa: Athlete = o["a"]
	var hp := oa.bone_pos(4 if m["high"] else 2)
	var pw := lerpf(0.8, 1.15, float(P()["forca"]) if i == 0 else lv()) * (byd(1.25, 1.0, 0.9) if i == 0 else byd(0.7, 0.95, 1.12)) * lerpf(0.55, 1.0, float(f["sta"]) / 100.0)
	if float(f["contra"]) > 0.0:
		pw *= 1.6
		if i == 0:
			hud.pop("CONTRAGOLPE!", Hud.GOLD)
	if o["gd"]:
		pw *= 0.22
		o["sta"] = maxf(0.0, float(o["sta"]) - 5.0)
	var full: bool = not o["gd"]
	Sfx.play("soco", 0.9 if full else 0.4, rng.randf_range(0.9, 1.15) * (0.85 if float(m["dmg"]) > 8 else 1.0))
	Fx.at(fx, hp)
	if tkd:
		if full:
			var g := int(m["pts"])
			pts[i] += g
			round_pts[i] += g
			hud.pop("+%d" % g, Hud.CORAL if i == 0 else Color("#6aa0ff"), Vector2(hud.W * (0.4 if i == 0 else 0.6), hud.H * 0.3), 1.6)
			cheer(0.25 + 0.15 * g)
	else:
		o["hp"] = float(o["hp"]) - float(m["dmg"]) * pw
		if full:
			round_pts[i] += 1.0 + float(m["dmg"]) * 0.1
			pts[i] += 1
		cheer(clampf(0.3 + float(m["dmg"]) * pw * 0.04, 0.2, 0.9)) if full and pw > 1.0 else null
	cam.shake = maxf(cam.shake, 0.12 * pw * (1.0 if full else 0.3))
	if full and o["st"] != "golpe" or full and float(m["dmg"]) * pw > 6.5:
		o["st"] = "dor"
		o["t"] = 0.0
		oa.play("golpe_rosto" if m["high"] else "golpe_corpo", {"blend": 0.05, "loop": false, "speed": 1.2})
		oa.clip_loop = false
	if not tkd and float(o["hp"]) <= 0.0:
		_down(1 - i)


func _down(i: int) -> void:
	var o: Dictionary = F[i]
	o["st"] = "queda"
	o["kd"] = int(o["kd"]) + 1
	var a: Athlete = o["a"]
	a.layers = {}
	a.ik = {}
	a.play("queda", {"blend": 0.1, "loop": false, "speed": 1.25})
	a.clip_loop = false
	Sfx.play("queda", 1.0)
	cheer(1.0)
	st = "contagem"
	st_t = 0.0
	count = 0.0
	rise = 0.0
	slow = 0.45
	round_pts[1 - i] += 8.0
	var w: Dictionary = F[1 - i]
	w["st"] = "livre"
	(w["a"] as Athlete).ik = {}
	(w["a"] as Athlete).play("guarda", {"blend": 0.2})
	hud.say("QUEDA!", name_of(P() if i == 0 else foe_p()), Hud.CORAL, 1.6)


func _counting(dt: float) -> void:
	if st_t > 0.5:
		slow = 1.0
	var i := 0 if F[0]["st"] == "queda" else 1
	var o: Dictionary = F[i]
	if st_t > 1.2:
		var c0 := int(count)
		count += dt * 1.25
		if int(count) != c0:
			Sfx.play("bipe", 0.3)
		if i == 0:
			rise = maxf(0.0, rise - dt * 0.12)
			if Ctl.hit("a"):
				rise += 0.085 / (0.7 + 0.45 * float(o["kd"]))
		else:
			rise += dt * lerpf(0.10, 0.24, lv()) / (0.55 + 0.35 * float(o["kd"]))
	if rise >= 1.0 and count < 10.0 and int(o["kd"]) < 3:
		o["hp"] = 42.0
		o["sta"] = 70.0
		o["st"] = "livre"
		(o["a"] as Athlete).play("guarda", {"blend": 0.5})
		st = "luta"
		hud.pop("LEVANTOU!", Hud.WHITE)
	elif count >= 10.0 or (int(o["kd"]) >= 3 and st_t > 1.6):
		st = "fim"
		Sfx.play("sino", 1.0)
		_win_pose(1 - i)
		over(i == 1, "Nocaute no round %d" % rnd)


func _win_pose(i: int) -> void:
	var a: Athlete = F[i]["a"]
	a.ik = {}
	a.layers = {}
	F[i]["st"] = "festa"
	a.play("comemorar_pulo", {"blend": 0.3, "loop": true})


func _end_round() -> void:
	Sfx.play("sino" if not tkd else "buzina", 0.8)
	for i in 2:
		F[i]["st"] = "livre"
		F[i]["gd"] = false
		F[i]["mv"] = Vector2.ZERO
		F[i]["vel"] = Vector3.ZERO
		(F[i]["a"] as Athlete).layers = {}
		(F[i]["a"] as Athlete).ik = {}
		(F[i]["a"] as Athlete).play("parado", {"blend": 0.4})
	var w := 0 if round_pts[0] >= round_pts[1] else 1
	if not tkd:
		cards[w] += 10
		cards[1 - w] += 9 if absf(round_pts[0] - round_pts[1]) < 14.0 else 8
	st = "pausa"
	st_t = 0.0
	if rnd >= 3:
		st = "fim"
		var a: int = pts[0] if tkd else cards[0]
		var b: int = pts[1] if tkd else cards[1]
		var win: bool = a > b or (a == b and round_pts[0] >= round_pts[1])
		_win_pose(0 if win else 1)
		over(win, "%d a %d" % [a, b] + ("" if tkd else " nos juízes"))
		return
	if tkd:
		hud.say("FIM DO ROUND %d" % rnd, "%d a %d" % [pts[0], pts[1]], Hud.WHITE, 1.8)
	else:
		hud.say("ROUND %d" % rnd, "%s a %s para %s" % ["10", "9", name_of(P() if w == 0 else foe_p())], Hud.WHITE, 1.8)
	after(2.6, _round)


func _cams() -> void:
	var a: Vector3 = F[0]["pos"]
	var b: Vector3 = F[1]["pos"]
	var d := (b - a)
	d.y = 0
	ax = ax.lerp(d.normalized(), 0.03).normalized()
	var c := (a + b) * 0.5
	var n := Vector3(-ax.z, 0, ax.x)
	if n.z < 0.0 and false:
		n = -n
	var R := 3.1 + maxf(0, d.length() - 1.2) * 0.8 if not tkd else 3.9 + maxf(0, d.length() - 1.4) * 0.8
	if st == "contagem":
		R *= 0.9
	cam.to(c + n * R + Vector3(0, 1.55, 0), c + Vector3(0, 1.0, 0), 36, 4.0)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var mm := maxf(0.0, clock) * (3.0 if not tkd else 120.0 / RL / 1.0) * (1.0 if tkd else 180.0 / RL / 3.0)
	h.score(P(), foe_p(), str(pts[0]) if tkd else str(cards[0]), str(pts[1]) if tkd else str(cards[1]), "%d:%02d" % [int(mm) / 60, int(mm) % 60], "%s · ROUND %d" % [NAMES[stage], maxi(rnd, 1)])
	for i in 2:
		var x := h.W * 0.5 - 470 if i == 0 else h.W * 0.5 + 110
		var f: Dictionary = F[i]
		if not tkd:
			h.rect(Rect2(x, 126, 360, 16), Color(Hud.NAVY, 0.85), 6)
			var w := 354.0 * clampf(float(f["hp"]) / 100.0, 0, 1)
			h.rect(Rect2(x + 3 + (354 - w if i == 0 else 0.0), 129, w, 10), Hud.CORAL if float(f["hp"]) < 35 else Hud.GOLD, 4)
		h.rect(Rect2(x, 146, 360, 10), Color(Hud.NAVY, 0.85), 5)
		var w2 := 354.0 * clampf(float(f["sta"]) / 100.0, 0, 1)
		h.rect(Rect2(x + 3 + (354 - w2 if i == 0 else 0.0), 148, w2, 6), Hud.TEAL, 3)
	if st == "contagem" and st_t > 1.2:
		h.text(Vector2(h.W * 0.5, h.H * 0.42), str(mini(int(count) + 1, 10)), 150, Hud.WHITE, "destaque", 0, 14)
		if F[0]["st"] == "queda":
			h.bar(Rect2(h.W * 0.5 - 200, h.H - 140, 400, 24), rise, Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "")
			h.hint("Aperte {a} sem parar para levantar", h.H - 60, 28)
	elif t < 26.0 and st == "luta":
		h.hint("{a} chute no colete  {b} chute na cabeça  {x} giro  {y} soco  {l} defesa  {r} esquiva" if tkd else "{a} jab  {b} direto  {x} gancho  {y} uper  {l} guarda  {r} esquiva", h.H - 46, 23)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "contagem":
		Ctl.bot_btn["a"] = int(t * 16) % 2 == 0
		return
	if st != "luta":
		return
	var d := (F[0]["pos"] as Vector3).distance_to(F[1]["pos"])
	var want := 1.3 if tkd else 0.98
	Ctl.bot_dir.x = 1.0 if d > want else (-0.6 if d < want - 0.25 else 0.0)
	Ctl.bot_dir.y = sin(t * 0.7) * 0.5
	if F[1]["st"] == "golpe" and not F[1]["hit"] and int(t * 7) % 3 != 0:
		Ctl.bot_btn["l"] = true
	elif d < want + 0.15 and int(t * 60) % 14 == 0 and float(F[0]["sta"]) > 20:
		Ctl.bot_btn[["a", "b", "a", "x", "b", "y"][int(t * 3) % 6]] = true
