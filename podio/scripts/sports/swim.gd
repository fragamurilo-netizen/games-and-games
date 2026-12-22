extends Sport
## Natação em piscina de 50 m: livre, costas, peito, borboleta e medley.
## Saída, submerso, braçada no ritmo, virada e toque.

const LANE := 2.5
const Y := -0.12
const PAT := {
	"livre": ["left", "right", "left", "right", "left", "up"],
	"costas": ["left", "right"],
	"peito": ["down", "up"],
	"borboleta": ["down", "up"],
}
const FREQ := {"livre": 2.05, "costas": 1.75, "peito": 1.75, "borboleta": 1.9}

var strokes: Array = []            # nado de cada 50 m
var laps := 2
var run: Array = []
var gun := -1.0
var set_t := 0.0
var state := "prontos"
var rh: Rhythm
var my_q := 0.7
var breath := 1.0
var water: AguaPiscina
var fx: Array = []
var fem := false
var turn_q := 0.5
var vbase := 2.2
var turned := false


func _setup() -> void:
	fem = ev["sexo"] == "f"
	strokes = ev["p"]["nados"]
	laps = strokes.size()
	vbase = float(ev["p"]["vel"])
	water = Venues.pool(self, 50.0, 8 * LANE + 5.0, 2.4, {"agua": {"raias": range(9).map(func(k: int) -> float: return (k - 4) * LANE)}})
	water.sozinha = false
	_lanes()
	for i in people.size():
		run.append({"lane": [3, 4, 2, 5, 1, 6, 0, 7][(i - me + 8) % 8], "s": 0.0, "v": 0.0, "done": -1.0, "react": rng.randf_range(0.6, 0.72), "sub": 0.0, "ph": rng.randf(), "mode": "bloco", "mt": 0.0, "lap": 0, "y": 0.75})
		var f := Fx.burst(self, "agua", 46)
		f.one_shot = false
		f.explosiveness = 0.1
		f.lifetime = 0.55
		fx.append(f)
		Gear.goggles(ath[i])
		_block(i, false)
	_plan()
	intro_len = 5.0


func _lane_z(i: int) -> float:
	return (float(run[i]["lane"]) - 3.5) * LANE


func _lanes() -> void:
	for k in 9:
		var b := Build.new()
		var z := (k - 4) * LANE
		var n := 125
		for i in n:
			var x := -24.8 + 49.6 * (i + 0.5) / n
			var c := Color("#e8332e") if absf(x) > 20.0 else ([Color("#2457c8"), Color("#ffffff"), Color("#ffc83d")][0 if k in [0, 8] else (2 if k in [3, 4, 5] else (1 if i % 2 else 0))] as Color)
			b.color(c, 0.4)
			b.tube([Vector3(x - 0.17, Y + 0.01, z), Vector3(x + 0.17, Y + 0.01, z)], 0.055, 6)
		add_child(b.node(null, false))
	var d := Build.new()
	d.color(Color("#123a78"), 0.6)
	for k in 8:
		var z := (k - 3.5) * LANE
		d.box(Vector3(0, -2.39, z), Vector3(46, 0.02, 0.25))
		for s: float in [-1.0, 1.0]:
			d.box(Vector3(23.0 * s, -2.39, z), Vector3(0.25, 0.022, 1.0))
			d.box(Vector3(24.98 * s, -0.9, z), Vector3(0.03, 0.9, 0.25))
	for k in 8:
		var z := (k - 3.5) * LANE
		d.color(Color("#f2f4f8"), 0.5)
		d.box(Vector3(-25.45, 0.36, z), Vector3(0.75, 0.72, 0.6))
		d.color(Hud.CORAL, 0.5)
		d.box(Vector3(-25.42, 0.735, z), Vector3(0.72, 0.03, 0.55), Basis(Vector3.FORWARD, 0.12))
	add_child(d.node())
	for k in 8:
		Stage.label(self, str(k + 1), Vector3(-25.84, 0.4, (k - 3.5) * LANE), 0.45, Hud.NAVY, Vector3(0, -90, 0), "numero")


func _plan() -> void:
	var r: Array = ev["p"]["faixa"]
	for i in people.size():
		if i == me:
			continue
		var tt := lerpf(float(r[0]), float(r[1]), clampf((power(i) - 0.35) / 0.65, 0, 1.05)) + rng.randfn(0.0, 0.12)
		run[i]["k"] = 1.0
		# duas correções bastam para bater o tempo planejado
		var k := 1.0
		for _n in 6:
			k *= _sim(i, k) / tt
		run[i]["k"] = k * 0.982


func _sim(i: int, k: float) -> float:
	var s := 0.0
	var tt := float(run[i]["react"])
	while s < laps * 50.0 and tt < 400.0:
		s += _ai_speed(s, k) * 0.03
		tt += 0.03
	return tt


func _ai_speed(s: float, k: float) -> float:
	var d := fposmod(s, 50.0)
	var lap := int(s / 50.0)
	var v := vbase * k * _factor(lap)
	if d < 13.0:
		v *= lerpf(1.55 if lap == 0 else 1.28, 1.0, smoothstep(2.0, 13.0, d))
	elif d > 48.8 and lap < laps - 1:
		v *= 0.75
	return v * (1.0 - 0.035 * lap / maxf(1.0, laps - 1.0))


func _factor(lap: int) -> float:
	return {"livre": 1.0, "costas": 0.905, "peito": 0.8, "borboleta": 0.95}[strokes[mini(lap, laps - 1)]] / ({"livre": 1.0, "costas": 0.905, "peito": 0.8, "borboleta": 0.95}[strokes[0]] if ev["p"].get("um", true) else 1.0)


func _dir(lap: int) -> float:
	return 1.0 if lap % 2 == 0 else -1.0


func _x(s: float) -> float:
	var lap := int(minf(s, laps * 50.0 - 0.001) / 50.0)
	var d := s - lap * 50.0
	return (-25.0 + d) if lap % 2 == 0 else (25.0 - d)


func _block(i: int, ready: bool) -> void:
	var a := ath[i]
	var h := a.hip_h / 0.95
	if strokes[0] == "costas":
		# dentro da água, mãos na barra
		a.position = Vector3(-24.65, Y, _lane_z(i))
		a.rotation.y = -PI / 2
		a.set_rig({"hip": Vector3(0, -0.12 if not ready else 0.12, -0.32), "rot": Vector3(-8 if not ready else 6, 0, 0), "spine": Vector3(12, 0, 0), "hl": Vector3(0.22, 0.5, 0.18), "hr": Vector3(-0.22, 0.5, 0.18), "hlp": Vector3(0.6, -1, 0), "hrp": Vector3(-0.6, -1, 0), "hlf": Vector3(0, 0.4, 1), "hrf": Vector3(0, 0.4, 1), "hln": Vector3(0, -1, 0.2), "hrn": Vector3(0, -1, 0.2),
			"fl": Vector3(0.13, -0.32, 0.22), "fr": Vector3(-0.13, -0.32, 0.22), "flf": Vector3(0, 0.8, 0.6), "frf": Vector3(0, 0.8, 0.6), "flp": Vector3(0.3, 1, 0), "frp": Vector3(-0.3, 1, 0)}, 0.35)
		return
	a.position = Vector3(-25.3, 0.76, _lane_z(i))
	a.rotation.y = PI / 2
	if not ready:
		a.play("parado", {"blend": 0.3})
		return
	a.set_rig({"hip": Vector3(0, 0.74 * h, -0.26), "rot": Vector3(100, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(0.16, 0.03, 0.2), "hr": Vector3(-0.16, 0.03, 0.2), "hlp": Vector3(0.6, 0, -1), "hrp": Vector3(-0.6, 0, -1), "hlf": Vector3(0, -1, 0.4), "hrf": Vector3(0, -1, 0.4), "hln": Vector3(0, -0.2, -1), "hrn": Vector3(0, -0.2, -1),
		"fl": Vector3(0.11, 0.075, 0.08), "fr": Vector3(-0.11, 0.15, -0.36), "flf": Vector3(0, -0.1, 1), "frf": Vector3(0, -0.6, 1)}, 0.4)


func _intro_cam(u: float) -> void:
	var z := _lane_z(me)
	cam.to(Vector3(lerpf(-19.5, -21.0, u), lerpf(2.8, 1.7, u), z + lerpf(7, 2.2, u)), Vector3(-25.2, 1.45, z), 40, 3.0)


func _play() -> void:
	set_t = rng.randf_range(1.6, 2.7)
	hud.say("ÀS SUAS MARCAS", "Espere o sinal", Hud.WHITE, 1.3)
	Sfx.crowd(0.1)
	for i in people.size():
		_block(i, true)
	_new_rhythm(0)


func _new_rhythm(lap: int) -> void:
	var st: String = strokes[mini(lap, laps - 1)]
	var pat: Array = PAT[st]
	rh = Rhythm.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": pat[i % pat.size()]}, _judge, FREQ[st])
	rh.window = 0.2
	rh.perfect = 0.065


func _judge(n: Dictionary, q: float, g: String) -> void:
	my_q = lerpf(my_q, q, 0.17)
	if n["k"] == "up" and strokes[int(run[me]["lap"])] == "livre":
		breath = minf(1.0, breath + 0.5) if q > 0.0 else breath
	Sfx.play("bracada", 0.55 if q > 0 else 0.3, rng.randf_range(0.9, 1.1))
	if g in ["ruim", "perdeu"]:
		my_q = maxf(0.15, my_q - 0.02)


func _tick(dt: float) -> void:
	if state == "prontos":
		hype = 0.02
		set_t -= dt
		if Ctl.hit("a") and set_t > 0.0:
			Sfx.play("erro")
			hud.say("SAIU ANTES", "Penalidade na largada", Hud.CORAL, 1.4)
			run[me]["pena"] = 0.35
			set_t = rng.randf_range(1.6, 2.4)
		if set_t <= 0.0:
			state = "prova"
			gun = 0.0
			Sfx.play("bipe_fino")
			hud.say("JÁ!", "", Hud.GOLD, 0.6)
			hype = 0.6
	else:
		gun += dt
		hype_base = 0.4 + 0.45 * clampf(float(run[me]["s"]) / (laps * 50.0), 0, 1)
		for i in people.size():
			_swim(i, dt)
		_wakes(dt)
		if float(run[me]["done"]) > 0.0 and (gun > float(run[me]["done"]) + 3.2 or run.all(func(r: Dictionary) -> bool: return float(r["done"]) > 0.0)):
			finish(_order(true), 1.6)
	_cams()


func _swim(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var mine := i == me
	r["mt"] += dt
	if r["mode"] == "bloco":
		var go := false
		if mine:
			go = Ctl.hit("a") or gun > 1.3
			if go:
				r["react"] = gun + float(r.get("pena", 0.0))
				var q := clampf(1.0 - (gun - 0.16) / 0.35, 0, 1)
				r["dive"] = q
				hud.pop("REAÇÃO %s s" % Sport.num(gun, 2), Hud.TEAL if q > 0.7 else Hud.GOLD)
		else:
			go = gun > float(r["react"]) - 0.45
			r["dive"] = 0.8
		if not go:
			return
		r["mode"] = "voo"
		r["mt"] = 0.0
		_dive_anim(i)
		return
	if r["mode"] == "voo":
		var u := float(r["mt"]) / 0.62
		if not mine:
			r["s"] = maxf(0.0, 3.4 * u * 0.8)
		else:
			r["s"] = 3.2 * u
		_place(i)
		if u >= 1.0:
			r["mode"] = "sub"
			r["mt"] = 0.0
			r["v"] = vbase * (1.62 + 0.12 * float(r["dive"]))
			Fx.at(fx[i], Vector3(_x(float(r["s"])), Y, _lane_z(i)))
			if mine or i == 1:
				Sfx.play("mergulho", 0.7)
		return
	if r["mode"] == "fim":
		return
	if r["mode"] == "vira":
		if float(r["mt"]) > 0.62:
			r["mode"] = "sub"
			r["mt"] = 0.0
			r["v"] = vbase * _factor(int(r["lap"])) * (1.12 + 0.36 * (turn_q if mine else 0.7))
			if mine:
				_new_rhythm(int(r["lap"]))
				my_q = maxf(my_q, 0.6)
		_place(i)
		return
	var lap := int(r["lap"])
	var d := float(r["s"]) - lap * 50.0
	if mine:
		_me(r, d, lap, dt)
	else:
		r["v"] = _ai_speed(float(r["s"]), float(r["k"]))
		if r["mode"] == "sub" and d > 11.5:
			r["mode"] = "nado"
		r["ph"] += dt * float(FREQ[strokes[lap]]) * 0.5 * (0.92 + 0.02 * i)
	r["s"] += float(r["v"]) * dt
	d = float(r["s"]) - lap * 50.0
	var lim := 49.75 if lap < laps - 1 else 50.0
	if d >= lim:
		if lap < laps - 1:
			r["lap"] = lap + 1
			r["s"] = (lap + 1) * 50.0 + 0.3
			r["mode"] = "vira"
			r["mt"] = 0.0
			if mine:
				turned = false
				Sfx.play("mergulho", 0.4, 1.2)
		else:
			r["done"] = gun - (d - 50.0) / maxf(1.0, float(r["v"])) - float(r.get("toque", 0.0)) + float(r.get("pena", 0.0))
			r["mode"] = "fim"
			_touch(i)
	_place(i)


func _me(r: Dictionary, d: float, lap: int, dt: float) -> void:
	var st: String = strokes[lap]
	if r["mode"] == "sub":
		# submerso: rápido no começo, perde força; subir na hora certa conserva a velocidade
		var base := vbase * _factor(lap)
		r["v"] = lerpf(float(r["v"]), base * 0.78, 1.0 - exp(-dt * 0.55))
		breath = maxf(0.0, breath - dt * 0.05)
		if Ctl.hit("a") or d > 14.8:
			var e := absf(d - 11.5)
			var q := clampf(1.0 - (e - 0.8) / 4.0, 0, 1)
			if d > 14.8:
				q = 0.1
			hud.pop("SUBIDA PERFEITA" if q > 0.95 else ("BOA SUBIDA" if q > 0.4 else ("CEDO DEMAIS" if d < 11.5 else "TARDE DEMAIS")), Hud.TEAL if q > 0.95 else (Hud.GOLD if q > 0.4 else Hud.CORAL))
			r["v"] = maxf(float(r["v"]), base * (0.8 + 0.25 * q))
			r["mode"] = "nado"
			rh.pos = 0.0
			Sfx.play("bracada", 0.8, 0.8)
		return
	rh.step(dt)
	breath = clampf(breath - dt * (0.055 if st == "livre" else 0.02), 0, 1)
	var tired := 0.10 * (1.0 - breath) if st == "livre" else 0.0
	var prog := (float(r["s"])) / (laps * 50.0)
	tired += 0.05 * prog * (1.3 - my_q)
	var top := vbase * _factor(lap) * (0.785 + 0.22 * my_q) * (0.982 + 0.03 * float(P()["forca"])) * (1.0 - tired) * byd(1.03, 1.0, 0.985)
	r["v"] = lerpf(float(r["v"]), top, 1.0 - exp(-dt * 1.6))
	r["ph"] = (rh.pos + 0.0) * 0.5
	var left := 50.0 - d
	if lap < laps - 1:
		if Ctl.hit("a") and left < 6.0 and not turned:
			turned = true
			turn_q = clampf(1.0 - maxf(0.0, absf(left - 0.9) - 0.25) / 1.8, 0, 1)
			hud.pop("VIRADA PERFEITA" if turn_q > 0.95 else ("BOA VIRADA" if turn_q > 0.45 else "VIRADA RUIM"), Hud.TEAL if turn_q > 0.95 else (Hud.GOLD if turn_q > 0.45 else Hud.CORAL))
		elif not turned and left < 0.35:
			turn_q = 0.0
	elif Ctl.hit("a") and left < 5.0 and not r.has("toque"):
		var q := clampf(1.0 - maxf(0.0, absf(left - 0.7) - 0.2) / 1.6, 0, 1)
		r["toque"] = 0.09 * q - 0.03
		hud.pop("TOQUE PERFEITO" if q > 0.95 else ("BOM TOQUE" if q > 0.4 else "DESLIZOU"), Hud.TEAL if q > 0.95 else Hud.GOLD)


func _touch(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	run[i]["place"] = pos
	if pos == 1:
		cheer(1.0)
	if i == me:
		var better := 1
		for r: Dictionary in run:
			if float(r["done"]) > 0.0 and float(r["done"]) < float(run[me]["done"]):
				better += 1
		hud.say("%dº LUGAR" % better, Sport.fmt_time(run[me]["done"]), Hud.GOLD if better <= 3 else Hud.WHITE, 2.4)
		Sfx.play("bipe_fino", 0.5)
	var a := ath[i]
	a.set_rig({"hip": Vector3(0, -0.72, 0), "rot": Vector3(-6, 0, 0), "al": Vector3(20, 70, 0), "el": 40.0, "ar": Vector3(150 if pos == 1 else 20, 20 if pos == 1 else 70, 0), "er": 15.0 if pos == 1 else 40.0, "tl": Vector3(30, 6, 0), "kl": 40.0, "tr": Vector3(10, 6, 0), "kr": 30.0}, 0.4)


func _dive_anim(i: int) -> void:
	var a := ath[i]
	if strokes[0] == "costas":
		a.play_keys([[0.0, {"rot": Vector3(-30, 180, 0), "al": Vector3(60, 30, 0), "ar": Vector3(60, 30, 0), "tl": Vector3(60, 5, 0), "kl": 60.0, "tr": Vector3(60, 5, 0), "kr": 60.0}],
			[0.3, {"rot": Vector3(-80, 180, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(178, 10, 0), "ar": Vector3(178, 10, 0), "tl": Vector3(-6, 3, 0), "kl": 20.0, "tr": Vector3(-6, 3, 0), "kr": 20.0}],
			[0.62, {"rot": Vector3(-108, 180, 0), "spine": Vector3(-10, 0, 0), "al": Vector3(178, -6, 0), "ar": Vector3(178, -6, 0), "tl": Vector3(4, 2, 0), "kl": 6.0, "tr": Vector3(4, 2, 0), "kr": 6.0}]], {"blend": 0.08})
		a.rotation.y = PI / 2
	else:
		a.play_keys([[0.0, {"rot": Vector3(72, 0, 0), "spine": Vector3(5, 0, 0), "al": Vector3(110, 10, 0), "ar": Vector3(110, 10, 0), "tl": Vector3(50, 3, 0), "kl": 60.0, "tr": Vector3(10, 3, 0), "kr": 40.0}],
			[0.28, {"rot": Vector3(86, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(10, 0, 0), "al": Vector3(176, 2, 0), "ar": Vector3(176, 2, 0), "tl": Vector3(0, 2, 0), "kl": 6.0, "tr": Vector3(-8, 2, 0), "kr": 10.0}],
			[0.62, {"rot": Vector3(118, 0, 0), "spine": Vector3(6, 0, 0), "head": Vector3(12, 0, 0), "al": Vector3(178, -6, 0), "ar": Vector3(178, -6, 0), "tl": Vector3(2, 1, 0), "kl": 4.0, "tr": Vector3(2, 1, 0), "kr": 4.0}]], {"blend": 0.08})


func _place(i: int) -> void:
	if not Sport.draw_anim:
		return
	var r: Dictionary = run[i]
	var a := ath[i]
	var lap := int(r["lap"])
	var x := _x(float(r["s"]))
	var z := _lane_z(i)
	var st: String = strokes[lap]
	var fwd := PI / 2 * _dir(lap)
	match r["mode"]:
		"voo":
			var u := clampf(float(r["mt"]) / 0.62, 0, 1)
			var h0 := 0.76 + a.hip_h * 0.85 if strokes[0] != "costas" else 0.15
			var y := lerpf(h0, Y - 0.35, u) + (1.4 if strokes[0] != "costas" else 2.2) * u * (1 - u) * 0.75
			a.position = Vector3(x - 0.3, y - a.hip_h, z)
		"sub":
			var mt := float(r["mt"])
			var dep := 0.75 * smoothstep(0.0, 0.5, mt) * (1.0 - smoothstep(7.5, 11.5, float(r["s"]) - lap * 50.0))
			a.position = Vector3(x, Y - 0.22 - dep, z)
			a.rotation.y = fwd
			a.set_rig(Moves.golfinho(mt * 2.1, st == "costas"), 0.2)
			(fx[i] as GPUParticles3D).emitting = false
		"nado":
			a.position = Vector3(x, Y - 0.07, z)      # o corpo flutua um pouco abaixo da linha da água
			a.rotation.y = fwd
			var ph := float(r["ph"])
			var rig: Dictionary
			match st:
				"livre":
					var br := maxf(0.0, sin(TAU * (ph / 3.0) - 1.2)) if fposmod(ph, 3.0) > 2.0 else 0.0
					rig = Moves.crawl(ph + 0.3, 1.0, br)
				"costas": rig = Moves.costas(ph + 0.4)
				"peito": rig = Moves.peito(fposmod(ph + 0.1, 1.0))
				_: rig = Moves.borboleta(fposmod(ph + 0.2, 1.0))
			a.set_rig(rig, 0.3)
			var f: GPUParticles3D = fx[i]
			f.emitting = true
			f.global_position = Vector3(x - _dir(lap) * 0.75, Y, z)
		"vira":
			var u := clampf(float(r["mt"]) / 0.62, 0, 1)
			var wall := 25.0 * _dir(lap - 1)
			a.position = Vector3(wall - _dir(lap - 1) * (0.55 + 0.25 * sin(PI * u)), Y - 0.35, z)
			a.rotation.y = PI / 2 * _dir(lap - 1)
			var k := smoothstep(0.0, 0.75, u)
			a.set_rig({"hip": Vector3.ZERO, "rot": Vector3(90 + 180 * k, 0, 0), "spine": Vector3(60 * sin(PI * k), 0, 0), "al": Vector3(lerpf(20, 175, k), 10, 0), "ar": Vector3(lerpf(20, 175, k), 10, 0), "tl": Vector3(110 * sin(PI * minf(k * 1.15, 1)) + 70 * k * (1 - smoothstep(0.75, 1.0, u)), 5, 0), "kl": 100.0 * sin(PI * minf(k, 0.9)), "tr": Vector3(110 * sin(PI * minf(k * 1.15, 1)) + 70 * k * (1 - smoothstep(0.75, 1.0, u)), 5, 0), "kr": 100.0 * sin(PI * minf(k, 0.9))}, 0.1)
			(fx[i] as GPUParticles3D).emitting = u < 0.4
		"fim":
			a.position = Vector3(x - _dir(lap) * 0.45, Y, z)
			(fx[i] as GPUParticles3D).emitting = false


func _wakes(dt: float) -> void:
	if not Sport.draw_anim:
		return
	for i in people.size():
		var r: Dictionary = run[i]
		var dr := _dir(int(r["lap"]))
		var p := Vector3(_x(float(r["s"])), Y, _lane_z(i))
		var era: String = r.get("era", "bloco")
		if r["mode"] == "nado":
			water.nadador(p, Vector3(dr * float(r["v"]), 0, 0))
			# duas entradas de mão por ciclo no livre e nas costas, uma nos outros
			var n := int(floorf(float(r["ph"]) * (2.0 if strokes[int(r["lap"])] in ["livre", "costas"] else 1.0)))
			if n != int(r.get("br", -1)):
				r["br"] = n
				water.bracada(p + Vector3(dr * 0.75, 0, 0.22 * (1 if n % 2 else -1)))
		if era != r["mode"]:
			if era == "voo":
				water.bate(p, 1.5, 0.45)
			elif r["mode"] == "vira":
				water.bate(p, 0.8)
			elif r["mode"] == "fim":
				water.bate(p, 0.5)
			r["era"] = r["mode"]
	water.avancar(dt)


func _cams() -> void:
	var r: Dictionary = run[me]
	var z := _lane_z(me)
	var x := _x(float(r["s"]))
	var dr := _dir(int(r["lap"]))
	if state == "prontos":
		cam.to(Vector3(-21.5, 1.5, z + 3.6), Vector3(-25.0, 1.1, z), 42, 2.5)
	elif r["mode"] in ["bloco", "voo"]:
		cam.to(Vector3(-19.0, 1.5, z + 5.5), Vector3(-23.0, 0.7, z), 46, 5.0)
	elif r["mode"] == "sub":
		cam.to(Vector3(x + dr * 2.6, 3.6, z + 5.2), Vector3(x + dr * 0.8, -0.4, z + 0.4), 44, 6.0)
	elif r["mode"] == "fim":
		cam.to(Vector3(x - dr * 3.6, 1.4, z + 1.8), Vector3(x, 0.0, z), 40, 2.5)
	else:
		var left := 50.0 * laps - float(r["s"])
		if left < 12.0:
			cam.to(Vector3(25.0 * dr - dr * 6.0, 4.6, z + 9.0), Vector3(25.0 * dr - dr * 4.5, -0.1, z), 46, 2.2)
		else:
			cam.to(Vector3(x + dr * 4.4, 3.0, z + 6.2), Vector3(x + dr * 1.0, -0.1, z + 0.35), 44, 9.0)


func _order(final := false) -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = run[i]
		if final and float(r["done"]) < 0.0:
			r["done"] = gun + (laps * 50.0 - float(r["s"])) / maxf(1.4, float(r["v"]))
		var dn := float(r["done"]) > 0.0
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 5000.0 - float(r["s"]), "txt": Sport.fmt_time(r["done"]) if dn else ""})
	return Sport.rank(rows, true)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	h.clock(Sport.fmt_time(maxf(0.0, gun if float(r["done"]) < 0.0 else float(r["done"]))), str(ev["prova"]))
	if state == "prontos":
		h.hint("Espere o sinal e aperte {a}", -1, 34)
		return
	h.board(str(ev["prova"]), _order())
	if r["mode"] == "bloco":
		h.hint("{a} SALTAR!", -1, 44)
	elif r["mode"] == "sub":
		var d := float(r["s"]) - int(r["lap"]) * 50.0
		h.ring((d - 3.0) / 8.5, absf(d - 11.5) < 0.9, "a", "SUBA")
		h.hint("{a} para subir quando o anel fechar", h.H - 50, 26)
	elif r["mode"] == "nado":
		rh.draw(h, h.H - 128)
		var left := 50.0 - (float(r["s"]) - int(r["lap"]) * 50.0)
		var last := int(r["lap"]) == laps - 1
		var idl := 0.7 if last else 0.9
		if left < 7.0 and not turned:
			h.ring(1.0 - (left - idl) / 6.0, absf(left - idl) < 0.3, "a", "TOQUE" if last else "VIRE")
		h.hint({"livre": "Alterne {left} {right} e respire com {up}", "costas": "Alterne {left} {right} no ritmo", "peito": "{down} puxa, {up} desliza", "borboleta": "{down} ondula, {up} braçada"}[strokes[int(r["lap"])]] + "  ·  {a} na parede", h.H - 50, 24)
		if strokes[int(r["lap"])] == "livre":
			h.bar(Rect2(h.W - 348, 210, 300, 14), breath, Hud.TEAL if breath > 0.35 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego")
	h.bar(Rect2(h.W - 348, 168, 300, 10), float(r["s"]) / (laps * 50.0), Hud.CORAL)


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova":
		return
	var r: Dictionary = run[me]
	var d := float(r["s"]) - int(r["lap"]) * 50.0
	match r["mode"]:
		"bloco": Ctl.bot_btn["a"] = gun > 0.2
		"sub": Ctl.bot_btn["a"] = d > 11.2
		"nado":
			rh.bot(0.8, rng)
			Ctl.bot_btn["a"] = 50.0 - d < (0.8 if int(r["lap"]) == laps - 1 else 1.0)
