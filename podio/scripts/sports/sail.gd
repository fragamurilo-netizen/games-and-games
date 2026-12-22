extends Sport
## Vela: dinghy ILCA e windsurfe iQFOiL. Vento vem de -Z. Largada, contravento até a boia, volta por bombordo
## e popa até a chegada. Rumo em graus a partir do vento de frente: positivo vai para +X.

const LEG := 250.0
const BEAT := 43.0
const K := 11.0                    # cada segundo do jogo vale K segundos da regata

var kind := "ilca"
var run: Array = []
var gun := -9.0
var wd := 0.0                      # rondada do vento, em graus
var wph := 0.0
var gusts: Array = []
var water: ShaderMaterial
var mark := Vector3(0, 0, -LEG)
var vbase := 7.4
var spray: GPUParticles3D
var auto_to := 0.0                 # cambada automática: rumo desejado
var auto_on := false
var stam := 1.0
var hike := 0.0
var surge := 0.0
var wave_t := 3.0                  # próxima onda de popa
var over := 0.0
var pen := 0.0
var cap := 0.0                     # tempo virado
var ch := 0.0                      # rumo da câmera


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	if kind == "iqfoil":
		vbase = 9.4
	intro_len = 6.0
	hype_base = 0.25
	Stage.sky(self, str(ev["p"].get("hora", "dia")), 205.0)
	water = Stage.water(self, Vector2(2600, 2600), Vector3(0, 0, -100), {"deep": Color("#0a3a5e"), "shallow": Color("#1f7a96"), "clarity": 0.0, "wave_h": 0.11, "wave_s": 0.55, "chop": 0.32, "flow": Vector2(0, 0.9)}, 12.0)
	spray = Fx.burst(self, "agua", 30)
	_scene()
	wph = rng.randf() * TAU
	for i in 6:
		gusts.append({"p": Vector2(rng.randf_range(-95, 95), rng.randf_range(-LEG - 60, 20)), "r": rng.randf_range(20, 38), "f": rng.randf_range(0.55, 1.0), "v": rng.randf_range(5.0, 7.5)})
	for i in people.size():
		run.append(_boat(i))
	_gusts(0.0)
	for i in run.size():
		_place(i, 1.0)


func _boat(i: int) -> Dictionary:
	var c := Person.col(people[i]["pais"], 0)
	if c.get_luminance() > 0.75:
		c = Person.col(people[i]["pais"], 1)
	var n := Node3D.new()
	add_child(n)
	var rig := Node3D.new()
	var d := {"node": n, "rig": rig, "i": i}
	var b := Build.new()
	if kind == "ilca":
		n.add_child(Gear.dinghy(c))
		rig.position = Vector3(0, 0, 0.85)
		b.color(Color("#c4c9d2"), 0.35)
		b.cyl(Vector3(0, 0.3, 0.02), Vector3(0, 5.95, -0.10), 0.032, 10)
		b.cyl(Vector3(0, 0.98, 0), Vector3(0, 0.90, -2.68), 0.026, 8)
		b.color(Color("#2a2e38"), 0.5)
		b.cyl(Vector3(0, 0.55, 0), Vector3(0, 0.96, -0.7), 0.012, 6)
		rig.add_child(b.node())
		var s := Gear.sail(4.85, 2.55, 1.06, str(people[i]["pais"]), c, 0.10)
		rig.add_child(s)
		d["sail"] = s
		var t := Build.new()
		t.color(Color("#e8ecf0"), 0.3)
		t.box(Vector3(0, -0.02, -0.08), Vector3(0.03, 0.75, 0.24))
		t.color(Color("#c4c9d2"), 0.4)
		t.cyl(Vector3(0, 0.40, -0.05), Vector3(0, 0.43, 0.95), 0.016, 8)
		var tn := t.node()
		tn.position = Vector3(0, 0, -2.12)
		n.add_child(tn)
		d["leme"] = tn
	else:
		n.add_child(_foil_board(c))
		rig.position = Vector3(0, 0.16, 0.30)
		b.color(Color("#1c2028"), 0.35)
		b.cyl(Vector3(0, 0.0, 0.0), Vector3(0, 4.9, -0.12), 0.022, 10)
		for s: float in [-1.0, 1.0]:
			b.tube([Vector3(0, 1.32, 0.04), Vector3(0.20 * s, 1.31, -0.45), Vector3(0.24 * s, 1.27, -1.15), Vector3(0.10 * s, 1.22, -1.95), Vector3(0, 1.21, -2.02)], 0.015, 7)
		rig.add_child(b.node())
		var s := Gear.sail(4.35, 2.05, 0.50, str(people[i]["pais"]), c, 0.17, 1.0)
		rig.add_child(s)
		d["sail"] = s
	n.add_child(rig)
	((d["sail"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("ph", i * 1.7)
	ath[i].get_parent().remove_child(ath[i])
	n.add_child(ath[i])
	Gear.vest(ath[i], c if kind == "ilca" else Color("#20242e"))
	var lane := [3, 4, 2, 5, 1, 6, 0, 7][(i - me + 8) % 8] as int
	var pw := power(i)
	d.merge({"x": (lane - 3.5) * 9.0 + (0.0 if i == me else rng.randf_range(-1.5, 1.5)), "z": 34.0 + (0.0 if i == me else rng.randf_range(-4, 6)), "hd": 50.0, "v": 3.0, "heel": 6.0, "sd": 1.0, "stage": -1, "done": -1.0,
		"k": 0.905 + 0.085 * pw + rng.randfn(0.0, 0.010), "tk": 1.0, "tt": rng.randf_range(9, 17), "lift": 0.0, "bm": 0.0, "luff": 0.0, "hk": 0.4, "fx": rng.randf_range(-14, 14), "ph": rng.randf() * 9.0})
	if i != me and rng.randf() < 0.45:
		d["tt"] = rng.randf_range(2.5, 6.0)
	return d


func _foil_board(c: Color) -> Node3D:
	var b := Build.new()
	var n := 18
	for i in n:
		var u0 := i / float(n)
		var u1 := (i + 1) / float(n)
		var w0 := 0.475 * pow(maxf(0.0, 1.0 - pow(u0, 3.0)), 0.6) * (0.88 + 0.12 * u0)
		var w1 := 0.475 * pow(maxf(0.0, 1.0 - pow(u1, 3.0)), 0.6) * (0.88 + 0.12 * u1)
		var z0 := (u0 - 0.5) * 2.2
		var z1 := (u1 - 0.5) * 2.2
		var r0 := 0.10 * pow(u0, 3.0)
		var r1 := 0.10 * pow(u1, 3.0)
		b.color(Color("#262b36") if u0 < 0.66 else c, 0.75 if u0 < 0.66 else 0.3)
		b.quad(Vector3(w0, 0.16, z0), Vector3(w1, 0.16, z1), Vector3(-w1, 0.16, z1), Vector3(-w0, 0.16, z0))
		b.color(c, 0.3)
		b.quad(Vector3(w0, 0.04 + r0, z0), Vector3(w1, 0.04 + r1, z1), Vector3(w1, 0.16, z1), Vector3(w0, 0.16, z0))
		b.quad(Vector3(-w0, 0.16, z0), Vector3(-w1, 0.16, z1), Vector3(-w1, 0.04 + r1, z1), Vector3(-w0, 0.04 + r0, z0))
		b.color(Color("#eef1f4"), 0.3)
		b.quad(Vector3(-w0, 0.04 + r0, z0), Vector3(-w1, 0.04 + r1, z1), Vector3(w1, 0.04 + r1, z1), Vector3(w0, 0.04 + r0, z0))
	b.color(Color("#15181f"), 0.3)
	b.box(Vector3(0, 0.10, -1.1), Vector3(0.83, 0.12, 0.02))
	b.box(Vector3(0, -0.40, -0.78), Vector3(0.022, 0.92, 0.13))
	b.cyl(Vector3(0, -0.86, -1.25), Vector3(0, -0.86, -0.30), 0.02, 8)
	b.ball(Vector3(0, -0.86, -0.42), 0.45, 14, Vector3(1.0, 0.03, 0.14))
	b.ball(Vector3(0, -0.85, -1.22), 0.22, 12, Vector3(1.0, 0.03, 0.14))
	for q: Array in [[0.24, -0.45], [-0.24, -0.45], [0.26, -0.90], [-0.26, -0.90]]:
		b.color(Hud.CORAL, 0.8)
		b.tube([Vector3(q[0] - 0.09, 0.16, q[1]), Vector3(q[0] - 0.05, 0.23, q[1]), Vector3(q[0] + 0.05, 0.23, q[1]), Vector3(q[0] + 0.09, 0.16, q[1])], 0.02, 6)
	return b.node()


func _scene() -> void:
	var b := Build.new()
	# boia de contravento e pontas da linha
	var mk := func(p: Vector3, c: Color, r: float, h: float) -> void:
		b.color(c, 0.45)
		b.lathe(p + Vector3(0, -0.3, 0), [[0.0, 0.0], [r, 0.02], [r, h], [r * 0.92, h + 0.12], [0.0, h + 0.16]], 22)
		b.color(Color.WHITE, 0.5)
		b.cyl(p + Vector3(0, h * 0.42, 0), p + Vector3(0, h * 0.58, 0), r * 1.012, 22)
	mk.call(mark, Color("#ff7a1a"), 1.0, 2.6)
	mk.call(Vector3(-38, 0, 0), Color("#ffd23d"), 0.8, 2.0)
	add_child(b.node())
	# barco da comissão, na ponta direita da linha, e barcos do público
	add_child(_launch(Vector3(42, 0, 1.0), 0.2, Color("#1b2a4a"), true))
	for q: Array in [[Vector3(78, 0, -30), 0.4], [Vector3(-74, 0, -14), -0.5], [Vector3(96, 0, -120), 0.1], [Vector3(-98, 0, -150), 2.9], [Vector3(20, 0, -LEG - 45), 1.6], [Vector3(-30, 0, -LEG - 52), 1.3]]:
		add_child(_launch(q[0], q[1], [Stage.CORAL, Color("#17c3b2"), Color("#f4f6f8")][rng.randi() % 3], false))
	Stage.hills(self, 900.0, 130.0, Color("#6d8a78"), 11)
	Stage.skyline(self, Vector3(-240, 1, -900), 760, 60, 5, 120.0)
	var g := Build.new()
	g.color(Color("#e3cf9f"), 0.95)
	g.box(Vector3(0, 0.6, -880), Vector3(1900, 1.6, 60))
	add_child(g.node())


## Lancha com gente a bordo.
func _launch(p: Vector3, yaw: float, c: Color, com: bool) -> Node3D:
	var b := Build.new()
	var L := 11.0
	b.color(Color("#f4f6f8"), 0.25)
	var n := 16
	for i in n:
		var u0 := i / float(n)
		var u1 := (i + 1) / float(n)
		var w0 := 1.7 * pow(maxf(0.0, 1.0 - pow(u0, 3.2)), 0.7)
		var w1 := 1.7 * pow(maxf(0.0, 1.0 - pow(u1, 3.2)), 0.7)
		var z0 := (u0 - 0.5) * L
		var z1 := (u1 - 0.5) * L
		var h0 := 1.1 + 0.6 * u0 * u0
		var h1 := 1.1 + 0.6 * u1 * u1
		for s: float in [1.0, -1.0]:
			var a := Vector3(w0 * 0.8 * s, -0.4, z0)
			var q := Vector3(w1 * 0.8 * s, -0.4, z1)
			var r := Vector3(w1 * s, h1, z1)
			var t0 := Vector3(w0 * s, h0, z0)
			var am := a.lerp(t0, 0.72)
			var qm := q.lerp(r, 0.72)
			b.color(Color("#f4f6f8"), 0.25)
			if s > 0:
				b.quad(a, q, qm, am)
			else:
				b.quad(a, am, qm, q)
			b.color(c, 0.3)
			if s > 0:
				b.quad(am, qm, r, t0)
			else:
				b.quad(am, t0, r, qm)
		b.color(Color("#d9c7a2"), 0.7)
		b.quad(Vector3(w0, h0 - 0.12, z0), Vector3(w1, h1 - 0.12, z1), Vector3(-w1, h1 - 0.12, z1), Vector3(-w0, h0 - 0.12, z0))
	b.color(c, 0.3)
	b.box(Vector3(0, 0.6, -L * 0.5), Vector3(3.2, 1.2, 0.05))
	b.color(Color("#f4f6f8"), 0.3)
	b.box(Vector3(0, 1.9, 0.9), Vector3(2.2, 1.7, 2.8))
	b.color(Color("#16202e"), 0.12)
	b.box(Vector3(0, 2.2, 0.95), Vector3(2.24, 0.6, 2.75))
	b.color(Color("#f4f6f8"), 0.3)
	b.box(Vector3(0, 2.8, 0.7), Vector3(2.5, 0.12, 3.6))
	b.color(Color("#c8ccd8"), 0.35)
	b.cyl(Vector3(0, 2.8, 0.2), Vector3(0, 6.4, 0.2), 0.035, 8)
	if com:
		b.color(Hud.CORAL, 0.6)
		b.box(Vector3(0.62, 5.8, 0.2), Vector3(1.2, 0.8, 0.02))
	var w := Node3D.new()
	w.add_child(b.node())
	w.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	var seats: Array = []
	for i in 7:
		seats.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3([-0.9, 0.0, 0.9][i % 3], 1.0, -4.4 + (i / 3) * 1.3)))
	Stage.crowd(w, seats, 1.0, 5 + int(absf(p.x)), true)
	return w


# ------------------------------------------------------------------ vento

func _gusts(dt: float) -> void:
	wph += dt
	wd = 7.0 * sin(wph * TAU / 31.0) + 3.0 * sin(wph * TAU / 13.0 + 1.0)
	var arr := PackedVector4Array()
	for g: Dictionary in gusts:
		var p: Vector2 = g["p"]
		p.y += float(g["v"]) * dt
		if p.y > 40.0 + float(g["r"]):
			p = Vector2(rng.randf_range(-95, 95), -LEG - 40.0 - rng.randf_range(0, 50))
			g["r"] = rng.randf_range(20, 38)
			g["f"] = rng.randf_range(0.55, 1.0)
		g["p"] = p
		arr.append(Vector4(p.x, p.y, g["r"], g["f"]))
	if draw_anim:
		water.set_shader_parameter("gusts", arr)
		water.set_shader_parameter("n_gusts", arr.size())


## Força do vento no ponto: 1 é a média, até 1,75 no meio da rajada.
func _wind(x: float, z: float) -> float:
	var f := 0.0
	for g: Dictionary in gusts:
		var q := (Vector2(x, z) - (g["p"] as Vector2)) / float(g["r"])
		q.y *= 0.72
		f = maxf(f, float(g["f"]) * smoothstep(1.0, 0.45, q.length()))
	return 0.95 + 0.75 * f + 0.06 * sin(wph * 1.7 + x * 0.05)


static func polar(twa: float) -> float:
	var a := absf(twa)
	var T := [[0.0, 0.0], [22.0, 0.08], [32.0, 0.42], [42.0, 0.80], [52.0, 0.90], [75.0, 1.05], [105.0, 1.16], [130.0, 1.12], [155.0, 0.98], [180.0, 0.90]]
	for i in T.size() - 1:
		if a <= float(T[i + 1][0]):
			return lerpf(T[i][1], T[i + 1][1], (a - float(T[i][0])) / (float(T[i + 1][0]) - float(T[i][0])))
	return 0.9


func twa(r: Dictionary) -> float:
	return wrapf(float(r["hd"]) - wd, -180, 180)


func _fwd(hd: float) -> Vector3:
	var h := deg_to_rad(hd)
	return Vector3(sin(h), 0, -cos(h))


# ------------------------------------------------------------------ prova

func _play() -> void:
	gun = -9.0
	Sfx.loop("mar", 0.35)
	Sfx.loop("vento", 0.3)
	hud.say("Largada em instantes", "Não cruze a linha antes da buzina", Hud.GOLD, 2.6)
	ch = 50.0


func _tick(dt: float) -> void:
	var g0 := gun
	gun += dt
	if g0 < 0.0 and gun >= 0.0:
		Sfx.play("buzina", 0.8)
		hud.say("LARGOU!", "", Hud.GOLD, 1.0)
		for i in run.size():
			var r: Dictionary = run[i]
			if float(r["z"]) < 0.0:
				if i == me:
					pen = 6.0
					hud.say("QUEIMOU A LARGADA", "Pênalti de velocidade", Hud.CORAL, 2.2)
					note("queimou a largada")
				else:
					r["z"] = 0.5
	elif g0 < 0.0 and int(floorf(g0)) != int(floorf(gun)) and gun > -4.0:
		Sfx.play("ui_move", 0.7)
	_gusts(dt)
	for i in run.size():
		if i == me:
			_me(run[i], dt)
		else:
			_rival(i, run[i], dt)
		_move(i, run[i], dt)
	_bump()
	for i in run.size():
		_place(i, dt)
	_wakes()
	_cams(dt)
	var r: Dictionary = run[me]
	hype_base = 0.2 + 0.5 * float(int(r["stage"]) >= 2)
	if float(r["done"]) > 0.0 and gun > float(r["done"]) / K + 3.2:
		Sfx.stop_loops()
		finish(_order(true), 1.2)
	elif gun > 260.0:
		finish(_order(true), 1.2)


func _me(r: Dictionary, dt: float) -> void:
	var a := twa(r)
	var w := _wind(r["x"], r["z"])
	var up := absf(a) < 88.0
	pen = maxf(0.0, pen - dt)
	if cap > 0.0:
		cap -= dt
		r["v"] = maxf(0.0, float(r["v"]) - dt * 6.0)
		if cap <= 0.0:
			hud.say("Desvirou!", "", Hud.WHITE, 1.0)
			over = 0.0
		return
	# leme
	var st := Ctl.dir.x
	if Ctl.hit("b") and not auto_on:
		auto_on = true
		var na := -a
		if absf(a) < 88.0:
			na = -signf(a) * BEAT
			Sfx.play("vento_passa", 0.6, 0.9)
		else:
			na = -signf(a) * maxf(absf(a), 150.0)
		auto_to = wd + na
		hud.pop("CAMBAR" if up else "JAIBE", Hud.WHITE)
	if auto_on:
		var e := wrapf(auto_to - float(r["hd"]), -180, 180)
		if not up and absf(e) > 1.0:              # jaibe passa pela popa
			e = wrapf(auto_to - float(r["hd"]), -180, 180)
		r["hd"] = wrapf(float(r["hd"]) + clampf(e, -78.0 * dt, 78.0 * dt), -180, 180)
		if absf(e) < 2.0 or absf(st) > 0.6:
			auto_on = false
	else:
		var rate := 46.0 * clampf(float(r["v"]) / 3.0, 0.55, 1.0)
		r["hd"] = wrapf(float(r["hd"]) + st * rate * dt, -180, 180)
		# ajuda: solto, o barco procura o melhor ângulo de contravento
		if absf(st) < 0.15 and absf(a) < 54.0 and absf(a) > 24.0:
			var e := signf(a) * BEAT - a
			r["hd"] = float(r["hd"]) + clampf(e, -1, 1) * dt * byd(26.0, 16.0, 9.0)
	# escora
	var want := 1.0 if up and Ctl.held("a") and stam > 0.0 else 0.0
	hike = move_toward(hike, want, dt * 3.2)
	if up:
		stam = clampf(stam - dt * (0.115 * hike * (1.2 - 0.4 * float(P()["forca"])) if want > 0.0 else -0.085), 0, 1)
	else:
		stam = minf(1.0, stam + dt * 0.10)
		_surf(r, dt)
	r["hk"] = hike
	var force := w * (1.0 if up else 0.45) * smoothstep(18.0, 40.0, absf(a))
	var tgt := 34.0 * (force - 0.62 - 0.78 * hike)
	r["heel"] = lerpf(float(r["heel"]), clampf(tgt, -14.0, 58.0), 1.0 - exp(-dt * 2.6))
	var h := float(r["heel"])
	var hf := 1.0 - 0.0085 * maxf(0.0, absf(h - 3.0) - 4.0)
	var top := vbase * polar(a) * (1.0 + 0.22 * (w - 0.95)) * hf * (0.965 + 0.05 * float(P()["forca"])) * byd(1.03, 1.0, 0.975) * (1.0 + 0.16 * surge) * (0.6 if pen > 0.0 else 1.0)
	if kind == "iqfoil" and absf(a) > 30.0:
		top *= 0.92 + 0.08 * float(r["lift"])
	r["v"] = move_toward(float(r["v"]), top, dt * (2.1 if top > float(r["v"]) else (1.5 if auto_on else 2.6)))
	r["luff"] = lerpf(float(r["luff"]), 1.0 - smoothstep(24.0, 36.0, absf(a)), 1.0 - exp(-dt * 6.0))
	# virar
	if h > 40.0 and up:
		over += dt
		Ctl.rumble(0.4, 0.3, 0.05)
		if over > byd(2.6, 1.9, 1.4):
			cap = 4.2
			hud.say("VIROU!", "Escore com {a} quando a rajada chegar".replace("{a}", Ctl.label("a")), Hud.CORAL, 2.4)
			note("virou")
			Sfx.play("mergulho", 0.9)
			Sfx.aww(0.6)
			Fx.at(spray, (r["node"] as Node3D).position, Vector3.UP)
	else:
		over = maxf(0.0, over - dt)
	Sfx.loop("vento", 0.2 + 0.25 * (w - 0.9), 0.9 + 0.2 * w)


## Na popa, a onda passa por baixo: apertar na hora faz o barco descer nela.
func _surf(_r: Dictionary, dt: float) -> void:
	surge = maxf(0.0, surge - dt * 0.42)
	wave_t -= dt
	if Ctl.hit("a"):
		var e := absf(wave_t)
		if e < 0.16:
			surge = 1.0
			hud.pop("NA ONDA!", Hud.GOLD)
			wave_t = 3.1
		elif e < 0.36:
			surge = maxf(surge, 0.6)
			hud.pop("Boa", Hud.TEAL)
			wave_t = 3.1
		elif wave_t < 1.4:
			hud.pop("Fora da hora", Hud.WHITE)
			wave_t = 3.1
	if wave_t < -0.40:
		wave_t = 2.7


func _rival(i: int, r: Dictionary, dt: float) -> void:
	var a := twa(r)
	var x := float(r["x"])
	var z := float(r["z"])
	var w := _wind(x, z)
	var goal := Vector3.ZERO
	match int(r["stage"]):
		-1, 0:
			goal = mark + Vector3(4.5 + (i % 3) * 1.6, 0, 1.0)
		1:
			goal = mark + Vector3(-6.0, 0, -4.5 - (i % 3) * 1.2)
		_:
			goal = Vector3(float(r["fx"]), 0, 8.0)
	var want := 0.0
	var brg := rad_to_deg(atan2(goal.x - x, -(goal.z - z)))
	var rel := wrapf(brg - wd, -180, 180)
	if gun < 0.0:
		# espera atrás da linha e acelera para cruzar na buzina
		var eta := z / maxf(1.0, float(r["v"]) * 0.68)
		want = wd + (BEAT if eta > -gun - 0.6 else 28.0) * 1.0
		r["tk"] = 1.0
	elif int(r["stage"]) <= 0:
		r["tt"] = float(r["tt"]) - dt
		var tk := float(r["tk"])
		if tk * rel >= BEAT - 1.0:
			want = brg
		else:
			if -tk * rel >= BEAT + 2.0 or tk * x > 88.0 or (float(r["tt"]) < 0.0 and z > mark.z + 45.0):
				r["tk"] = -tk
				r["tt"] = rng.randf_range(9.0, 18.0)
			want = wd + float(r["tk"]) * BEAT
	else:
		want = brg
	var e := wrapf(want - float(r["hd"]), -180, 180)
	r["hd"] = wrapf(float(r["hd"]) + clampf(e, -62.0 * dt, 62.0 * dt), -180, 180)
	var up := absf(a) < 88.0
	r["hk"] = lerpf(float(r["hk"]), clampf((w - 0.9) * 1.3, 0.15, 1.0) if up else 0.0, 1.0 - exp(-dt * 3.0))
	r["heel"] = lerpf(float(r["heel"]), clampf(34.0 * (w * (1.0 if up else 0.45) - 0.66 - 0.72 * float(r["hk"])), -6, 26) + 2.0, 1.0 - exp(-dt * 2.6))
	var top := vbase * polar(a) * (1.0 + 0.20 * (w - 0.95)) * float(r["k"]) * byd(0.965, 1.0, 1.025)
	r["v"] = move_toward(float(r["v"]), top, dt * (2.1 if top > float(r["v"]) else 2.0))
	r["luff"] = lerpf(float(r["luff"]), 1.0 - smoothstep(24.0, 36.0, absf(a)), 1.0 - exp(-dt * 6.0))


func _move(i: int, r: Dictionary, dt: float) -> void:
	var p0 := Vector3(r["x"], 0, r["z"])
	var p := p0 + _fwd(r["hd"]) * float(r["v"]) * dt
	if i == me:
		p.x = clampf(p.x, -125.0, 125.0)
		p.z = clampf(p.z, -LEG - 60.0, 70.0)
	r["x"] = p.x
	r["z"] = p.z
	match int(r["stage"]):
		-1:
			if gun >= 0.0 and p.z < 0.0:
				r["stage"] = 0
		0:
			if p0.z >= mark.z and p.z < mark.z:
				if p.x > mark.x and p.x < mark.x + 70.0:
					r["stage"] = 1
					if i == me:
						hud.pop("AGORA CONTORNE A BOIA", Hud.TEAL)
				elif i == me:
					hud.say("Lado errado da boia", "Deixe a boia à sua esquerda", Hud.CORAL, 2.4)
		1:
			if p0.x >= mark.x and p.x < mark.x and p.z < mark.z:
				r["stage"] = 2
				if i == me:
					var pos := _order_pos(me)
					hud.say("%dº na boia" % pos, "Agora de vento em popa até a chegada", Hud.GOLD if pos <= 3 else Hud.WHITE, 2.2)
					note("boia em %dº, %.1f s" % [pos, gun])
					wave_t = 3.0
		2:
			if p0.z < 0.0 and p.z >= 0.0:
				if absf(p.x - 2.0) < 40.0:
					r["stage"] = 3
					r["done"] = gun * K
					_crossed(i)
				elif i == me:
					hud.say("Fora da linha", "Volte e cruze entre a boia e o barco", Hud.CORAL, 2.2)
					r["z"] = -0.5
		3:
			r["v"] = maxf(1.5, float(r["v"]) - dt * 1.2)
	# encostar na boia custa velocidade
	var q := Vector3(p.x - mark.x, 0, p.z - mark.z)
	if q.length() < 2.0:
		q = q.normalized() * 2.0
		r["x"] = mark.x + q.x
		r["z"] = mark.z + q.z
		if i == me and pen <= 0.0:
			pen = 3.0
			hud.pop("TOCOU NA BOIA", Hud.CORAL)
			note("tocou na boia")


func _crossed(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	Sfx.play("buzina", 0.6)
	if i == me:
		cheer(1.0)
		hud.say("%dº LUGAR" % pos, Sport.fmt_time(run[me]["done"]), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)


func _bump() -> void:
	for i in run.size():
		for j in range(i + 1, run.size()):
			var a: Dictionary = run[i]
			var b: Dictionary = run[j]
			var d := Vector2(float(b["x"]) - float(a["x"]), float(b["z"]) - float(a["z"]))
			var l := d.length()
			if l < 3.2 and l > 0.01:
				d = d / l * (3.2 - l) * 0.10
				a["x"] = float(a["x"]) - d.x
				a["z"] = float(a["z"]) - d.y
				b["x"] = float(b["x"]) + d.x
				b["z"] = float(b["z"]) + d.y


# ------------------------------------------------------------------ barco e corpo

func _swell(x: float, z: float) -> float:
	return 0.16 * sin(z * 0.34 - wph * 1.5 + x * 0.05) + 0.06 * sin(z * 0.8 - wph * 2.6 + x * 0.3)


func _place(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var n: Node3D = r["node"]
	var a := twa(r)
	var sd := move_toward(float(r["sd"]), 1.0 if a > 0.0 else -1.0, dt * 2.4)
	r["sd"] = sd
	var v := float(r["v"])
	var foil := kind == "iqfoil"
	r["lift"] = move_toward(float(r["lift"]), 1.0 if foil and v > 5.2 else 0.0, dt * 1.1)
	var x := float(r["x"])
	var z := float(r["z"])
	var f := _fwd(r["hd"])
	var y0 := _swell(x + f.x * 1.6, z + f.z * 1.6)
	var y1 := _swell(x - f.x * 1.6, z - f.z * 1.6)
	var lift := float(r["lift"])
	var heel := float(r["heel"])
	if i == me and cap > 0.0:
		heel = 92.0 * smoothstep(0.0, 0.5, 4.2 - cap) * smoothstep(0.0, 0.9, cap)
	if foil:
		heel = clampf(heel * 0.35 - 7.0 * lift, -14, 95) if not (i == me and cap > 0.0) else heel
	var bs := Basis(Vector3.UP, PI - deg_to_rad(float(r["hd"])))
	var pitch := -atan2(y0 - y1, 3.2) * (1.0 - 0.7 * lift) - deg_to_rad(1.5 * clampf(v / vbase, 0, 1.2))
	# adernar para sotavento: vento por bombordo (sd > 0) inclina para -X local
	bs = bs * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, deg_to_rad(heel) * sd)
	n.transform = Transform3D(bs, Vector3(x, (y0 + y1) * 0.5 - 0.02 + lift * 0.62, z))
	if not draw_anim:
		return
	# vela: do contravento à popa a retranca abre
	var aa := absf(a)
	var boom := lerpf(9.0, 82.0, smoothstep(38.0, 172.0, aa)) * smoothstep(0.0, 30.0, aa)
	r["bm"] = lerpf(float(r["bm"]), boom * signf(sd) * minf(1.0, absf(sd) * 1.5), 1.0 - exp(-dt * 7.0))
	var bm := float(r["bm"])
	var rig: Node3D = r["rig"]
	var rake := Basis(Vector3.UP, deg_to_rad(bm))
	if foil:
		rake = Basis(Vector3.BACK, deg_to_rad(-9.0 * sd)) * Basis(Vector3.RIGHT, deg_to_rad(-6.0)) * rake
	rig.basis = rake
	var m := (r["sail"] as MeshInstance3D).material_override as ShaderMaterial
	m.set_shader_parameter("camber", -0.30 * clampf(bm / 9.0, -1, 1) * (1.0 + 0.3 * smoothstep(60.0, 150.0, aa)))
	m.set_shader_parameter("luff", maxf(float(r["luff"]), 1.0 - absf(sd)))
	if foil:
		_pose_foil(i, r, sd, bm)
	else:
		_pose_ilca(i, r, sd)
	if (heel > 18.0 or v > 6.5) and i == me and int(wph * 60.0) % 16 == 0 and lift < 0.5:
		Fx.at(spray, n.transform * Vector3(-0.4 * sd, 0.15, 1.5), (Vector3.UP + bs.x * -sd).normalized())


func _pose_ilca(i: int, r: Dictionary, sd: float) -> void:
	var a := ath[i]
	var hk := float(r["hk"]) if absf(twa(r)) < 88.0 else 0.0
	var k := absf(sd)
	var w := sin(wph * 1.9 + float(r["ph"])) * 0.02
	# sentado na borda, de frente para sotavento; ao cambar cruza o cockpit agachado
	a.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5 * sd), Vector3(0, 0, -0.62))
	var left_aft := sd < 0.0
	var out := lerpf(0.0, lerpf(0.52, 0.86, hk), k)
	var hip := Vector3(0, lerpf(0.44, lerpf(0.56, 0.50, hk), k) + w, -out)
	var back := lerpf(-4.0, -58.0, hk) * k
	var ln := lerpf(0.0, -0.62, hk) * k
	var aft := 1.0 if left_aft else -1.0
	var tiller := Vector3(aft * 0.42, lerpf(0.72, 0.70, hk), -out + 0.26 + ln * 0.35)
	var sheet := Vector3(-aft * 0.12, lerpf(0.86, 0.80, hk) + 0.05 * sin(wph * 2.7 + i), -out + 0.34 + ln * 0.30)
	a.set_rig({"hip": hip, "rot": Vector3(back, 0, 0), "spine": Vector3(lerpf(22, 14, hk), 0, 0), "head": Vector3(lerpf(4, 26, hk), aft * -34.0, 0),
		"hl": tiller if left_aft else sheet, "hr": sheet if left_aft else tiller,
		"fl": Vector3(0.15, 0.20, 0.02), "fr": Vector3(-0.15, 0.20, 0.02), "flf": Vector3(0.05, 0.25, 1), "frf": Vector3(-0.05, 0.25, 1), "flp": Vector3(0.12, 1, 0.4), "frp": Vector3(-0.12, 1, 0.4)}, 0.12)
	(r["leme"] as Node3D).rotation.y = 0.10 * sd


func _pose_foil(i: int, r: Dictionary, sd: float, bm: float) -> void:
	var a := ath[i]
	var hk := float(r["hk"])
	var k := absf(sd)
	var yaw := -PI * 0.5 * sd + deg_to_rad(bm) * 0.45
	a.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(0.20 * sd, 0.16, -0.62))
	var inv := a.transform.affine_inverse()
	var rig: Node3D = r["rig"]
	var s := signf(sd) if sd != 0.0 else 1.0
	var h0 := inv * (rig.transform * Vector3(0.21 * s, 1.31, -0.52))
	var h1 := inv * (rig.transform * Vector3(0.24 * s, 1.27, -1.12))
	var f0 := inv * Vector3(0.22 * s, 0.24, -0.42)
	var f1 := inv * Vector3(0.24 * s, 0.24, -0.92)
	var lf := s > 0.0                    # pé da frente é o esquerdo com vento por bombordo
	var lean := lerpf(12.0, 34.0, hk) * k
	var hp := Vector3(0, lerpf(0.92, 0.80, hk) * a.hip_h / 0.95, -lerpf(0.22, 0.50, hk) * k)
	a.set_rig({"hip": hp, "rot": Vector3(-lean, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(lean * 0.5, 40.0 * s, 0),
		"hl": h0 if lf else h1, "hr": h1 if lf else h0, "fl": f0 if lf else f1, "fr": f1 if lf else f0,
		"flf": Vector3(0.35 * s, 0, 1), "frf": Vector3(0.35 * s, 0, 1), "flp": Vector3(0.1, 0.2, 1), "frp": Vector3(-0.1, 0.2, 1)}, 0.12)


func _wakes() -> void:
	if not draw_anim:
		return
	var w := PackedVector4Array()
	for r: Dictionary in run:
		var f := _fwd(r["hd"])
		var v := clampf(float(r["v"]) / vbase, 0, 1.2) * (1.0 - 0.6 * float(r["lift"]))
		var p := Vector3(r["x"], 0, r["z"])
		var q := p - f * 2.8
		w.append(Vector4(q.x, q.z, 0.55 * v, 0.75))
		q = p - f * 5.4
		w.append(Vector4(q.x, q.z, 0.36 * v, 1.15))
	water.set_shader_parameter("wakes", w)
	water.set_shader_parameter("n_wakes", w.size())


func _intro_cam(u: float) -> void:
	_gusts(1.0 / 60.0)
	for i in run.size():
		_place(i, 1.0 / 60.0)
	var r: Dictionary = run[me]
	var p := Vector3(r["x"], 1.4, r["z"])
	cam.to(p + Vector3(lerpf(-12, -6.5, u), lerpf(3.0, 1.2, u), lerpf(-3, 6.0, u)), p + Vector3(0.6, 0.5, 0), 44, 3.0)


func _cams(dt: float) -> void:
	var r: Dictionary = run[me]
	var p := Vector3(r["x"], 0, r["z"])
	ch = ch + wrapf(float(r["hd"]) - ch, -180, 180) * (1.0 - exp(-dt * 2.2))
	var f := _fwd(ch)
	var side := Vector3(-f.z, 0, f.x)
	if float(r["done"]) > 0.0:
		cam.to(p + f * 9.0 + side * 5.0 + Vector3.UP * 2.0, p + Vector3.UP * 1.8, 44, 2.0)
	else:
		cam.to(p - f * 10.5 + side * -float(r["sd"]) * 2.6 + Vector3.UP * 4.3, p + f * 5.0 + Vector3.UP * 1.5, 52, 6.0)


# ------------------------------------------------------------------ classificação e tela

func _prog(r: Dictionary) -> float:
	match int(r["stage"]):
		-1:
			return -float(r["z"])
		0:
			return minf(-float(r["z"]), LEG - 0.1)
		1:
			return LEG + clampf(8.0 - (float(r["x"]) - mark.x), 0, 8)
		2:
			return LEG + 10.0 + clampf(LEG + float(r["z"]), 0, LEG)
	return LEG * 2.0 + 20.0


func _order_pos(i: int) -> int:
	var me_p := _prog(run[i])
	var n := 1
	for r: Dictionary in run:
		if _prog(r) > me_p:
			n += 1
	return n


func _order(final := false) -> Array:
	var rows: Array = []
	var lead := -99.0
	for r: Dictionary in run:
		lead = maxf(lead, _prog(r))
	for i in people.size():
		var r: Dictionary = run[i]
		if final and float(r["done"]) < 0.0:
			r["done"] = (gun + (LEG * 2.0 + 20.0 - _prog(r)) / 5.4) * K
		var dn := float(r["done"]) > 0.0
		var gap := lead - _prog(r)
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 90000.0 - _prog(r), "txt": Sport.fmt_time(r["done"]) if dn else ("+%d m" % int(gap) if gap > 0.5 else "")})
	return Sport.rank(rows, true)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	if gun < 0.0:
		h.clock("%.1f" % -gun, "PARA A LARGADA")
	else:
		h.clock(Sport.fmt_time(gun * K if float(r["done"]) < 0.0 else float(r["done"])), ["Largada", "Contravento", "Boia", "Popa", "Chegada"][int(r["stage"]) + 1])
		h.board(str(ev["prova"]), _order())
	if float(r["done"]) > 0.0:
		return
	_map(h)
	var a := absf(twa(r))
	h.bar(Rect2(h.W * 0.5 - 320, h.H - 112, 200, 14), float(r["v"]) / (vbase * 1.4), Hud.TEAL, Vector2(-1, -1), Vector2(-1, -1), "%.0f nós" % (float(r["v"]) * (1.05 if kind == "ilca" else 2.2)))
	if a < 88.0:
		h.bar(Rect2(h.W * 0.5 - 100, h.H - 112, 200, 14), clampf(remap(float(r["heel"]), -14, 50, 0, 1), 0, 1), Hud.CORAL if float(r["heel"]) > 26.0 else Hud.GOLD, Vector2(0.14, 0.38), Vector2(-1, -1), "Inclinação")
		h.bar(Rect2(h.W * 0.5 + 120, h.H - 112, 200, 14), stam, Hud.TEAL if stam > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego")
		if a < 33.0 and not auto_on and cap <= 0.0:
			h.hint("Muito contra o vento! Abra o rumo", h.H * 0.30, 28)
		h.hint("{left}{right} leme  ·  {b} camba  ·  segure {a} para escorar na rajada", h.H - 50, 24)
	else:
		if wave_t < 1.6:
			h.ring(remap(wave_t, 1.5, 0.0, 0.0, 1.0), absf(wave_t) < 0.18, "a", "Desça na onda")
		h.hint("{left}{right} leme  ·  {b} jaibe  ·  {a} na hora em que a onda chega", h.H - 50, 24)


## Mapa da raia com vento, rajadas, boia e barcos.
func _map(h: Hud) -> void:
	var R := Rect2(h.W - 268, 170, 220, 360)
	h.rect(R, Color(0.03, 0.10, 0.20, 0.72), 14)
	var sc := (R.size.y - 60.0) / (LEG + 50.0)
	var o := Vector2(R.position.x + R.size.x * 0.5, R.end.y - 44.0)
	var at := func(x: float, z: float) -> Vector2:
		return o + Vector2(clampf(x * sc, -104, 104), clampf(z * sc, -R.size.y + 50.0, 38.0))
	for g: Dictionary in gusts:
		var gp: Vector2 = g["p"]
		if gp.y > -LEG - 20.0 and gp.y < 24.0:
			h.draw_circle(at.call(gp.x, gp.y), float(g["r"]) * sc * 0.9, Color(0.35, 0.75, 1.0, 0.10 + 0.16 * float(g["f"])))
	h.draw_line(at.call(-38, 0), at.call(42, 0), Color(1, 1, 1, 0.8), 2.0, true)
	var mp: Vector2 = at.call(mark.x, mark.z)
	# linhas de chegada à boia
	for s: float in [-1.0, 1.0]:
		var d := deg_to_rad(wd + s * BEAT)
		h.draw_dashed_line(mp, mp + Vector2(-sin(d), cos(d)) * 105.0, Color(1, 0.82, 0.24, 0.55), 1.5, 6.0, true)
	h.draw_circle(mp, 5.0, Color("#ff7a1a"))
	for i in run.size():
		if i != me:
			h.draw_circle(at.call(run[i]["x"], run[i]["z"]), 3.4, Color(1, 1, 1, 0.85))
	var r: Dictionary = run[me]
	var q: Vector2 = at.call(r["x"], r["z"])
	var f := Vector2(sin(deg_to_rad(r["hd"])), -cos(deg_to_rad(r["hd"])))
	var pp := Vector2(-f.y, f.x)
	h.draw_colored_polygon(PackedVector2Array([q + f * 11.0, q - f * 7.0 + pp * 6.0, q - f * 7.0 - pp * 6.0]), Hud.GOLD)
	# seta do vento
	var c := Vector2(R.position.x + 30, R.position.y + 32)
	var w := Vector2(-sin(deg_to_rad(wd)), cos(deg_to_rad(wd)))
	var wp := Vector2(-w.y, w.x)
	h.draw_line(c - w * 15.0, c + w * 9.0, Color.WHITE, 3.0, true)
	h.draw_colored_polygon(PackedVector2Array([c + w * 18.0, c + w * 5.0 + wp * 7.0, c + w * 5.0 - wp * 7.0]), Color.WHITE)
	h.text(Vector2(R.position.x + 52, R.position.y + 40), "vento", 20, Color(1, 1, 1, 0.85))


var _btk := 1.0
var _btt := 11.0
func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0:
		return
	var x := float(r["x"])
	var z := float(r["z"])
	var a := twa(r)
	var goal := mark + Vector3(6.0, 0, 1.0)
	if int(r["stage"]) == 1:
		goal = mark + Vector3(-7.0, 0, -5.5)
	elif int(r["stage"]) == 2:
		goal = Vector3(0, 0, 8)
	var brg := rad_to_deg(atan2(goal.x - x, -(goal.z - z)))
	var rel := wrapf(brg - wd, -180, 180)
	var want := 0.0
	_btt -= dt
	if gun < 0.0:
		want = wd + (BEAT if z / maxf(1.0, float(r["v"]) * 0.68) > -gun - 0.2 else 26.0)
	elif int(r["stage"]) <= 0:
		var tk := signf(a)
		if tk * rel >= BEAT - 1.0:
			want = brg
		elif -tk * rel >= BEAT + 2.0 or _btt < 0.0 and z > mark.z + 45.0:
			_btt = 13.0
			Ctl.bot_btn["b"] = true
			return
		else:
			want = wd + tk * BEAT
	else:
		want = brg
	if auto_on:
		return
	var e := wrapf(want - float(r["hd"]), -180, 180)
	Ctl.bot_dir = Vector2(clampf(e / 6.0, -1, 1) if absf(e) > 1.5 else 0.0, 0)
	if absf(a) < 88.0:
		Ctl.bot_btn["a"] = _wind(x, z) > (0.98 if hike > 0.5 else 1.08) and stam > 0.05
	else:
		Ctl.bot_btn["a"] = wave_t < rng.randf_range(-0.05, 0.12)
