class_name Obstacle
extends Sport
## Pista de obstáculos do pentatlo moderno (formato de 2028): dois atletas lado a lado, contra o relógio.
## Muro baixo, barras suspensas, trave de equilíbrio, muro alto e a rampa final.

const OB := [
	{"tipo": "muro", "z": 10.0, "h": 1.0},
	{"tipo": "barras", "z": 19.0, "n": 8, "gap": 0.8, "h": 2.32},
	{"tipo": "trave", "z": 32.0, "len": 7.0, "h": 0.45},
	{"tipo": "muro", "z": 45.0, "h": 1.7},
	{"tipo": "rampa", "z": 56.0, "h": 3.0, "len": 3.2},
]
const LANE := 1.5

var foe := 0
var run: Array = []                # [eu, rival]
var gun := 0.0
var state := "espera"
var sim: Array = []                # tempo de cada pessoa (-1 enquanto não correu)
var vtop := 7.0


func _casting() -> Array:
	_pick()
	return [[P(), str(ev.get("kit", "atletismo"))], [people[foe], str(ev.get("kit", "atletismo"))]]


func _pick() -> void:
	if foe != me and foe < people.size() and run.size() > 0:
		return
	var best := -1.0
	for i in people.size():
		if i != me and float(people[i]["forca"]) > best:
			best = float(people[i]["forca"])
			foe = i


func R(k: int) -> Athlete:
	return ath[k]


func _setup() -> void:
	intro_len = 5.5
	hype_base = 0.3
	Stage.sky(self, str(ev["p"].get("ceu", "dia")), 50.0)
	Stage.ground(self, "grama", Vector2(76, 116), Vector3(0, -0.02, 30))
	Stage.ground(self, "tartan_azul", Vector2(8.0, 70.0), Vector3(0, 0.0, 30.0))
	Stage.hills(self, 420, 60, Color("#5f7a48"), 3, "parque")
	Entorno.campo(self, Rect2(-38, -28, 76, 116), {"sd": 9, "vila": Vector3(-54, 0, 40)})
	Stage.stand(self, Vector3(-9, 0, -2), Vector3(-9, 0, 62), 12)
	Stage.stand(self, Vector3(9, 0, 62), Vector3(9, 0, -2), 12, {"seed": 6})
	Stage.boards(self, Vector3(-6.2, 0, 60), Vector3(-6.2, 0, 0), 0.9, 0)
	Stage.boards(self, Vector3(6.2, 0, 0), Vector3(6.2, 0, 60), 0.9, 1)
	Stage.lines(self, [["l", -3.2, 0.0, 3.2, 0.0], ["l", 0.0, 0.0, 0.0, 56.0]], 0.07, Color.WHITE, 0.012)
	var b := Build.new()
	var steel := Color("#c9ced8")
	for o: Dictionary in OB:
		var z := float(o["z"])
		var h := float(o["h"])
		match str(o["tipo"]):
			"muro":
				b.color(Stage.NAVY if h > 1.2 else Stage.CORAL, 0.6)
				b.box(Vector3(0, h * 0.5, z), Vector3(6.4, h, 0.24))
				b.color(Color("#f4f4f0"), 0.5)
				b.box(Vector3(0, h - 0.03, z), Vector3(6.4, 0.06, 0.26))
			"barras":
				var n := int(o["n"])
				var g := float(o["gap"])
				b.color(steel, 0.35)
				for sx: float in [-3.1, 0.0, 3.1]:
					for zz: float in [z - 0.5, z + (n - 1) * g + 0.5]:
						b.cyl(Vector3(sx, 0, zz), Vector3(sx, h + 0.25, zz), 0.06, 10)
					b.cyl(Vector3(sx, h + 0.25, z - 0.5), Vector3(sx, h + 0.25, z + (n - 1) * g + 0.5), 0.05, 10)
				b.color(Hud.GOLD, 0.4)
				for k in n:
					b.cyl(Vector3(-3.1, h, z + k * g), Vector3(3.1, h, z + k * g), 0.022, 10)
			"trave":
				var ln := float(o["len"])
				for sx: float in [-LANE, LANE]:
					b.color(Color("#b57c42"), 0.6)
					b.box(Vector3(sx, h - 0.05, z + ln * 0.5), Vector3(0.14, 0.10, ln))
					b.color(steel, 0.4)
					for zz: float in [z + 0.3, z + ln * 0.5, z + ln - 0.3]:
						b.box(Vector3(sx, (h - 0.1) * 0.5, zz), Vector3(0.5, h - 0.1, 0.08))
			"rampa":
				# parede curva: sobe correndo e agarra a borda
				var ln2 := float(o["len"])
				b.color(Stage.NAVY, 0.45)
				for k in 32:
					var u0 := k / 32.0
					var u1 := (k + 1) / 32.0
					b.quad(Vector3(-3.2, h * u0 * u0, z + ln2 * u0), Vector3(3.2, h * u0 * u0, z + ln2 * u0), Vector3(3.2, h * u1 * u1, z + ln2 * u1), Vector3(-3.2, h * u1 * u1, z + ln2 * u1))
				b.color(Color("#1b2a66"), 0.6)
				b.box(Vector3(0, h * 0.5, z + ln2 + 1.5), Vector3(6.4, h, 3.0))
				b.color(Stage.CORAL, 0.5)
				b.box(Vector3(0, h + 0.01, z + ln2 + 1.5), Vector3(6.4, 0.02, 3.0))
				b.color(Hud.GOLD, 0.4)
				for sx: float in [-LANE, LANE]:
					b.cyl(Vector3(sx, h, z + ln2 + 1.6), Vector3(sx, h + 1.0, z + ln2 + 1.6), 0.04, 8)
					b.ball(Vector3(sx, h + 1.06, z + ln2 + 1.6), 0.10, 12)
	add_child(b.node())
	Stage.label(self, "CHEGADA", Vector3(0, 1.6, 59.15), 0.6, Color.WHITE, Vector3(0, 180, 0))
	vtop = 6.6
	for k in 2:
		var i := me if k == 0 else foe
		run.append({"i": i, "x": -LANE if k == 0 else LANE, "z": -0.6, "v": 0.0, "drive": 0.0, "last": "", "mode": "run", "seg": 0, "t": 0.0, "T": 1.0, "k": 0, "lean": 0.0, "pen": 0.0, "done": -1.0, "q": 1.0,
			"skill": clampf(power(i), 0.3, 1.05), "tap": 0.0, "ph": rng.randf() * 6.0, "bz": 0.0, "y": 0.0})
		R(k).position = Vector3(float(run[k]["x"]), 0, -0.6)
		R(k).play("parado", {"from": k * 0.9})
	for i in people.size():
		sim.append(-1.0 if i == me or i == foe else snappedf(maxf(16.8, 23.5 - 6.0 * clampf(power(i), 0.3, 1.05) + rng.randfn(0.0, 0.7)), 0.01))


func _play() -> void:
	state = "pronto"
	gun = -1.6
	hud.say("PRONTOS", "", Hud.WHITE, 1.2)


func _tick(dt: float) -> void:
	gun += dt
	if state == "pronto":
		if gun >= 0.0:
			state = "corrida"
			Sfx.play("bipe_fino", 0.9)
			hud.pop("JÁ!", Hud.GOLD)
		_cams()
		return
	for k in 2:
		_one(k, dt)
	_cams()
	if float(run[0]["done"]) >= 0.0 and gun - float(run[0]["done"]) > 1.4:
		if float(run[1]["done"]) < 0.0:
			# o rival ainda está na pista: fecha o tempo dele pelo que falta
			run[1]["done"] = gun + (60.0 - float(run[1]["z"])) / 3.0
			sim[foe] = snappedf(float(run[1]["done"]), 0.01)
		finish(_rows(), 3.0)


func _rows() -> Array:
	var rows: Array = []
	for i in people.size():
		var tm := float(sim[i])
		rows.append({"p": people[i], "valor": tm if tm >= 0.0 else 9999.0, "txt": Sport.fmt_time(tm) if tm >= 0.0 else ""})
	return Sport.rank(rows, true)


# ------------------------------------------------------------------ cada atleta

func _one(k: int, dt: float) -> void:
	var r: Dictionary = run[k]
	var a := R(k)
	var mine := k == 0
	if float(r["pen"]) > 0.0:
		r["pen"] = float(r["pen"]) - dt
		a.position = Vector3(float(r["x"]), float(r["y"]), float(r["z"]))
		return
	match str(r["mode"]):
		"run": _run(k, r, a, dt, mine)
		"muro": _wall(r, a, dt)
		"barras": _bars(r, a, dt, mine)
		"trave": _beam(r, a, dt, mine)
		"rampa": _ramp(r, a, dt)
		"fim":
			r["t"] = float(r["t"]) + dt


func _run(k: int, r: Dictionary, a: Athlete, dt: float, mine: bool) -> void:
	# passadas: alternar esquerda e direita enche a força da corrida
	if mine:
		if Rhythm.one_button():
			if Rhythm.pulse():
				r["drive"] = minf(1.0, float(r["drive"]) + 0.25)
				r["last"] = "right" if r["last"] == "left" else "left"
		else:
			for key: String in ["left", "right"]:
				if Ctl.hit(key):
					r["drive"] = clampf(float(r["drive"]) + (0.25 if key != str(r["last"]) else -0.12), 0.0, 1.0)
					r["last"] = key
		r["drive"] = float(r["drive"]) * exp(-1.2 * dt)
	else:
		r["drive"] = move_toward(float(r["drive"]), 0.62 + 0.36 * float(r["skill"]), dt * 1.5)
	var top := vtop * (0.42 + 0.58 * float(r["drive"])) * (0.94 + 0.08 * float(r["skill"]))
	r["v"] = lerpf(float(r["v"]), top, 1.0 - exp(-1.6 * dt))
	r["z"] = float(r["z"]) + float(r["v"]) * dt
	r["y"] = 0.0
	a.position = Vector3(float(r["x"]), 0.0, float(r["z"]))
	a.rotation = Vector3.ZERO
	a.run_at(float(r["v"]))
	var seg := int(r["seg"])
	if seg >= OB.size():
		return
	var o: Dictionary = OB[seg]
	var gap := float(o["z"]) - float(r["z"])
	match str(o["tipo"]):
		"muro":
			var ideal := 1.15 + float(o["h"]) * 0.25
			var go := false
			if mine:
				if Ctl.hit("a") and gap < ideal + 3.5:
					r["q"] = clampf(1.0 - absf(gap - ideal) / (1.3 * Sport.ease_k()), 0.0, 1.0)
					go = true
					hud.pop("NO TEMPO" if float(r["q"]) > 0.7 else ("BOM" if float(r["q"]) > 0.35 else "FORA DE TEMPO"), Hud.GOLD if float(r["q"]) > 0.7 else Hud.WHITE)
				elif gap < 0.45:
					r["q"] = 0.0
					go = true
					hud.pop("PAROU NO MURO", Hud.CORAL)
			elif gap < ideal:
				r["q"] = clampf(rng.randfn(0.5 + 0.35 * float(r["skill"]), 0.18), 0.0, 1.0)
				go = true
			if go:
				r["mode"] = "muro"
				r["t"] = 0.0
				r["bz"] = float(r["z"])
				var base := 0.62 if float(o["h"]) < 1.2 else 1.05
				r["T"] = base + (0.55 if float(o["h"]) < 1.2 else 0.85) * (1.0 - float(r["q"])) + maxf(0.0, gap - 1.6) * 0.12
				Sfx.play("passo", 0.7, 0.8)
		"barras":
			if gap < 0.75:
				r["mode"] = "barras"
				r["t"] = 0.0
				r["k"] = 0
				r["tap"] = 0.25
				r["bz"] = float(r["z"])
		"trave":
			if gap < 0.25:
				r["mode"] = "trave"
				r["t"] = 0.0
				r["lean"] = 0.0
		"rampa":
			var ideal2 := 1.0
			var go2 := false
			if mine:
				if Ctl.hit("a") and gap < ideal2 + 3.0:
					r["q"] = clampf(1.0 - absf(gap - ideal2) / (1.2 * Sport.ease_k()), 0.0, 1.0) * clampf((float(r["v"]) / vtop - 0.45) / 0.4, 0.0, 1.0)
					go2 = true
				elif gap < 0.2:
					r["q"] = 0.0
					go2 = true
			elif gap < ideal2:
				r["q"] = clampf(rng.randfn(0.55 + 0.35 * float(r["skill"]), 0.2), 0.0, 1.0)
				go2 = true
			if go2:
				r["mode"] = "rampa"
				r["t"] = 0.0
				r["bz"] = float(r["z"])
				r["ok"] = float(r["q"]) > 0.3
				if mine:
					hud.pop("SUBIU!" if r["ok"] else "FALTOU IMPULSO", Hud.GOLD if r["ok"] else Hud.CORAL)
	if k == 0 and float(r["v"]) > 3.0 and int(gun * 60.0) % 14 == 0:
		Sfx.play("passo", 0.25, randf_range(0.9, 1.1))


## Passagem por cima de um muro: apoio das mãos, quadril por cima, pernas recolhidas.
func _over(r: Dictionary, a: Athlete, u: float, z0: float, z1: float, wz: float, h: float, y0 := 0.0, y1 := 0.0) -> void:
	var z := lerpf(z0, z1, smoothstep(0.0, 1.0, u))
	var gy := lerpf(y0, y1, smoothstep(0.45, 0.8, u))
	a.position = Vector3(float(r["x"]), 0.0, z)
	a.rotation = Vector3.ZERO
	var hh := a.hip_h
	var bump := pow(sin(PI * clampf(u, 0.0, 1.0)), 0.8)
	var peak := h + 0.40
	var hip_y := lerpf(lerpf(y0, y1, u) + hh, peak, bump) if peak > hh + maxf(y0, y1) else hh + gy + 0.25 * bump
	var tuck := smoothstep(0.08, 0.38, u) * (1.0 - smoothstep(0.62, 0.95, u))
	var rig := {"hip": Vector3(0, hip_y, 0), "rot": Vector3(42.0 * bump, 0, 0), "spine": Vector3(18.0 * bump, 0, 0), "head": Vector3(-24.0 * bump, 0, 0)}
	for s in 2:
		var x := 0.2 if s == 0 else -0.2
		var n := "l" if s == 0 else "r"
		var stand := Vector3(x * 0.6, gy + 0.085, 0.12 * (1.0 if s == 0 else -1.0))
		var up := Vector3(x * 0.9, hip_y - 0.36, 0.26 if s == 0 else 0.10)
		rig["f" + n] = stand.lerp(up, tuck)
		rig["f" + n + "p"] = Vector3(x * 2.0, 0.2, 1.0)
		if u > 0.14 and u < 0.74:
			rig["h" + n] = Vector3(x * 1.2, h + 0.03, wz - z)
			rig["h" + n + "p"] = Vector3(x * 4.0, -0.6, -1.0)
			rig["h" + n + "f"] = Vector3(0, 0.2, 1)
			rig["h" + n + "n"] = Vector3(0, -1, 0)
		else:
			rig["a" + n] = Vector3(40.0 if u < 0.5 else -20.0, 16, 0)
			rig["e" + n] = 50.0
	a.set_rig(rig, 0.1)


func _wall(r: Dictionary, a: Athlete, dt: float) -> void:
	var o: Dictionary = OB[int(r["seg"])]
	r["t"] = float(r["t"]) + dt / float(r["T"])
	var u := float(r["t"])
	_over(r, a, u, float(r["bz"]), float(o["z"]) + 1.15, float(o["z"]), float(o["h"]))
	if u >= 1.0:
		r["z"] = float(o["z"]) + 1.15
		_leave(r, 2.4 + 2.0 * float(r["q"]))
		Sfx.play("passo", 0.6, 0.85)


func _leave(r: Dictionary, v: float) -> void:
	r["mode"] = "run"
	r["seg"] = int(r["seg"]) + 1
	r["v"] = v
	r["y"] = 0.0
	r["drive"] = maxf(float(r["drive"]), 0.35)


func _bars(r: Dictionary, a: Athlete, dt: float, mine: bool) -> void:
	var o: Dictionary = OB[int(r["seg"])]
	var n := int(o["n"])
	var g := float(o["gap"])
	var hb := float(o["h"])
	r["t"] = float(r["t"]) + dt
	r["tap"] = float(r["tap"]) - dt
	var k := int(r["k"])
	var adv := false
	if mine:
		if float(r["tap"]) <= 0.0 and float(r["t"]) > 0.25:
			var want := "right" if k % 2 == 0 else "left"
			if Rhythm.one_button():
				adv = Rhythm.pulse()
			elif Ctl.hit(want):
				adv = true
			elif Ctl.hit("right") or Ctl.hit("left"):
				r["tap"] = 0.5
				hud.pop("ESCORREGOU", Hud.CORAL)
				Sfx.play("erro", 0.4)
	elif float(r["tap"]) <= 0.0 and float(r["t"]) > 0.25:
		adv = true
	if adv:
		r["k"] = k + 1
		k += 1
		r["tap"] = 0.17 if mine else rng.randf_range(0.36, 0.50) - 0.14 * float(r["skill"])
		Sfx.play("ferro", 0.3, randf_range(1.2, 1.4))
	if k >= n:
		r["z"] = float(o["z"]) + (n - 1) * g + 0.55
		_leave(r, 2.6)
		return
	# mão da frente na barra k, a de trás na anterior; o corpo balança embaixo
	var lead := float(o["z"]) + k * g
	var trail := float(o["z"]) + maxi(k - 1, 0) * g
	var tz := (lead + trail) * 0.5 - 0.05
	var enter := smoothstep(0.0, 0.25, float(r["t"]))
	r["z"] = lerpf(float(r["z"]), tz, 1.0 - exp(-dt * 9.0)) if enter >= 1.0 else lerpf(float(r["bz"]), tz, enter)
	a.position = Vector3(float(r["x"]), 0.0, float(r["z"]))
	a.rotation = Vector3.ZERO
	var reach := a.height() * 0.70
	var hip_y := lerpf(a.hip_h, hb - reach + a.hip_h * 0.0, enter)
	var sw := sin(float(r["t"]) * 7.0 + float(r["ph"])) * 10.0 * enter
	var rig := {"hip": Vector3(0, hip_y, 0), "rot": Vector3(sw, (10.0 if k % 2 == 0 else -10.0) * enter, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0)}
	var lz := lead if k % 2 == 1 else trail
	var rz := lead if k % 2 == 0 else trail
	if k == 0:
		lz = lead
		rz = lead
	for s in 2:
		var x := 0.21 if s == 0 else -0.21
		var nm := "l" if s == 0 else "r"
		rig["h" + nm] = Vector3(x, lerpf(a.height() * 1.1, hb - 0.02, enter), (lz if s == 0 else rz) - float(r["z"]))
		rig["h" + nm + "p"] = Vector3(x * 4.0, -0.3, -1.0)
		rig["h" + nm + "f"] = Vector3(0, 0.3, 1)
		rig["h" + nm + "n"] = Vector3(0, 0, 1)
		rig["f" + nm] = Vector3(x * 0.5, hip_y - a.hip_h * 0.80, -0.16 - sw * 0.012 + (0.10 if s == k % 2 else 0.0))
		rig["f" + nm + "p"] = Vector3(x, 0.0, 1.0)
		rig["f" + nm + "f"] = Vector3(0, -0.6, 0.8)
	a.grip = [1.0, 1.0]
	a.set_rig(rig, 0.1)


func _beam(r: Dictionary, a: Athlete, dt: float, mine: bool) -> void:
	var o: Dictionary = OB[int(r["seg"])]
	r["t"] = float(r["t"]) + dt
	var t := float(r["t"])
	var spd := 2.0 + 0.6 * float(r["skill"])
	if mine:
		var wob := 0.85 * sin(t * 1.9 + float(r["ph"])) + 0.55 * sin(t * 3.3)
		r["lean"] = float(r["lean"]) + (1.0 * float(r["lean"]) + wob * 0.9 + 2.8 * Ctl.dir.x) * dt / Sport.ease_k()
		spd = 2.9 * (1.0 - 0.75 * absf(float(r["lean"])))
		if absf(float(r["lean"])) >= 1.0:
			hud.pop("CAIU DA TRAVE", Hud.CORAL)
			Sfx.play("queda", 0.5)
			r["pen"] = 1.1
			r["z"] = maxf(float(o["z"]), float(r["z"]) - 1.6)
			r["lean"] = 0.0
			cam.shake = 0.25
			return
	else:
		r["lean"] = 0.35 * sin(t * 2.3 + float(r["ph"]))
	r["z"] = float(r["z"]) + spd * dt
	var up := smoothstep(0.0, 0.22, t)
	var endu := float(o["z"]) + float(o["len"])
	r["y"] = float(o["h"]) * up
	a.position = Vector3(float(r["x"]) + float(r["lean"]) * 0.05, float(r["y"]), float(r["z"]))
	a.rotation = Vector3(0, 0, -float(r["lean"]) * 0.24)
	a.run_at(spd)
	if float(r["z"]) >= endu:
		a.rotation = Vector3.ZERO
		_leave(r, 2.8)


func _ramp(r: Dictionary, a: Athlete, dt: float) -> void:
	var o: Dictionary = OB[int(r["seg"])]
	var z0 := float(o["z"])
	var h := float(o["h"])
	var ln := float(o["len"])
	r["t"] = float(r["t"]) + dt
	var t := float(r["t"])
	var ok := bool(r["ok"])
	var t_up := 0.62
	var top_u := 0.74 if ok else 0.52
	if t < t_up:
		# corrida parede acima
		var u := lerpf(maxf(0.0, (float(r["bz"]) - z0) / ln), top_u, sin(t / t_up * PI * 0.5))
		var zz := lerpf(float(r["bz"]), z0 + ln * top_u, sin(t / t_up * PI * 0.5))
		var uu := clampf((zz - z0) / ln, 0.0, 1.0)
		a.position = Vector3(float(r["x"]), h * uu * uu, zz)
		a.rotation = Vector3(-atan(2.0 * h * uu / ln) * 0.55, 0, 0)
		a.run_at(5.0)
		r["z"] = zz
		r["y"] = a.position.y
		return
	if not ok:
		# escorrega de volta e tenta de novo
		var d := (t - t_up) / 0.9
		var uu2 := lerpf(top_u, 0.0, clampf(d, 0.0, 1.0))
		a.position = Vector3(float(r["x"]), h * uu2 * uu2, z0 + ln * uu2 - 2.2 * clampf(d - 0.6, 0.0, 1.0) * 2.0)
		a.rotation = Vector3(-atan(2.0 * h * uu2 / ln) * 0.4, 0, 0)
		a.run_at(1.5)
		if d >= 1.35:
			r["z"] = a.position.z
			r["y"] = 0.0
			r["mode"] = "run"
			r["v"] = 1.0
			r["drive"] = 0.3
			a.rotation = Vector3.ZERO
			if a == R(0):
				Sfx.aww(0.4)
		return
	# agarra a borda e sobe
	var u2 := clampf((t - t_up) / 0.85, 0.0, 1.0)
	var zs := z0 + ln * top_u
	var ys := h * top_u * top_u
	_over(r, a, 0.14 + 0.86 * u2, zs, z0 + ln + 0.75, z0 + ln, h, ys, h)
	a.position.y = 0.0
	if u2 >= 1.0:
		r["z"] = z0 + ln + 0.75
		r["y"] = h
		r["mode"] = "fim"
		r["t"] = 0.0
		r["done"] = gun
		sim[int(r["i"])] = snappedf(gun, 0.01)
		note("chegou %d em %.2f" % [int(r["i"]), gun])
		a.position = Vector3(float(r["x"]), h, float(r["z"]))
		a.rotation = Vector3(0, PI, 0)
		a.play("parado", {"blend": 0.25})
		Sfx.play("buzina", 0.6)
		var pl := 1
		for x: float in sim:
			if x >= 0.0 and x < gun:
				pl += 1
		a.celebrate(pl, people.size(), 0.7)
		if a == R(0):
			hud.say(Sport.fmt_time(gun) + " s", "%dº tempo até aqui" % pl, Hud.GOLD if pl <= 3 else Hud.WHITE, 2.4)
			cheer(1.0 if pl <= 3 else 0.5)


# ------------------------------------------------------------------ câmera e tela

func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-7.0, -3.5, u), lerpf(4.5, 2.2, u), lerpf(8.0, -5.5, u)), Vector3(0, 1.2, lerpf(14.0, 3.0, u)), 42, 3.0)


func _chase() -> Array:
	if ath.is_empty() or phase == "intro":
		return []
	return [R(0).global_position, 0.0, 4.6, 2.4]


func _cams() -> void:
	var r: Dictionary = run[0]
	var p := R(0).position
	if str(r["mode"]) == "fim":
		cam.to(p + Vector3(1.6, 1.5, -5.0), p + Vector3(0.6, 1.2, 0), 34, 3.0)
	elif str(r["mode"]) == "trave":
		cam.to(Vector3(float(r["x"]) - 0.6, 2.5, p.z - 4.6), Vector3(float(r["x"]), 1.1, p.z + 2.5), 44, 4.0)
	else:
		cam.to(Vector3(-4.6, 2.7, p.z - 5.2), Vector3(0.2, 1.25 + p.y * 0.5, p.z + 3.0), 46, 4.5)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.board(str(ev["prova"]), _rows())
	h.clock(Sport.fmt_time(maxf(0.0, gun if float(run[0]["done"]) < 0.0 else float(run[0]["done"]))), "pista de obstáculos")
	var r: Dictionary = run[0]
	if float(r["done"]) >= 0.0 or state != "corrida":
		return
	h.bar(Rect2(h.W - 348, 150, 300, 10), clampf(float(r["z"]) / 59.0, 0, 1), Hud.CORAL)
	match str(r["mode"]):
		"run":
			h.bar(Rect2(h.W * 0.5 - 220, h.H - 130, 440, 16), float(r["drive"]), Hud.TEAL, Vector2(0.75, 1.0), Vector2(-1, -1), "Corrida")
			var tip := "Toque {r} para correr" if Rhythm.one_button() else "Alterne {left} {right} para correr"
			if int(r["seg"]) < OB.size():
				var o: Dictionary = OB[int(r["seg"])]
				var gap := float(o["z"]) - float(r["z"])
				if str(o["tipo"]) == "muro":
					var ideal := 1.15 + float(o["h"]) * 0.25
					if gap < ideal + 9.0:
						h.ring(1.0 - (gap - ideal) / 9.0, absf(gap - ideal) < 0.4, "a", "MURO")
					tip += "  ·  {a} passa o muro quando o anel fechar"
				elif str(o["tipo"]) == "rampa":
					if gap < 10.0:
						h.ring(1.0 - (gap - 1.0) / 9.0, absf(gap - 1.0) < 0.4, "a", "RAMPA")
					tip += "  ·  chegue rápido e aperte {a} ao pé da rampa"
			h.hint(tip, h.H - 50, 24)
		"barras":
			var want := "right" if int(r["k"]) % 2 == 0 else "left"
			var c := Vector2(h.W * 0.5, h.H - 220)
			h.draw_circle(c, 40, Color(Hud.NAVY, 0.7), true, -1, true)
			h.in_circle(c, "r" if Rhythm.one_button() else want, 26, Hud.GOLD if float(r["tap"]) <= 0.0 else Color(1, 1, 1, 0.4), 70)
			h.hint("Toque {r} em cada barra" if Rhythm.one_button() else "Alterne {right} {left}, uma mão de cada vez", h.H - 50, 24)
		"trave":
			var w := 360.0
			var c2 := Vector2(h.W * 0.5, h.H - 200)
			h.rect(Rect2(c2.x - w * 0.5, c2.y - 9, w, 18), Color(Hud.NAVY, 0.85), 9)
			h.rect(Rect2(c2.x - w * 0.12, c2.y - 9, w * 0.24, 18), Color(Hud.TEAL, 0.55), 9)
			h.draw_circle(c2 + Vector2(float(r["lean"]) * w * 0.5, 0), 14, Hud.GOLD if absf(float(r["lean"])) < 0.6 else Hud.CORAL, true, -1, true)
			h.hint("Trave: segure o equilíbrio com {left} {right}; no centro você anda mais rápido", h.H - 50, 24)
		_:
			pass


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "corrida":
		return
	var r: Dictionary = run[0]
	var f := int(gun * 60.0)
	match str(r["mode"]):
		"run":
			Ctl.bot_dir.x = -1.0 if (f / 7) % 2 == 0 else 1.0
			if int(r["seg"]) < OB.size():
				var o: Dictionary = OB[int(r["seg"])]
				var gap := float(o["z"]) - float(r["z"])
				if not has_meta("be") or int(get_meta("bn", -1)) != int(r["seg"]):
					set_meta("be", rng.randfn(0.0, 0.3))
					set_meta("bn", int(r["seg"]))
				if str(o["tipo"]) == "muro":
					Ctl.bot_btn["a"] = gap <= 1.15 + float(o["h"]) * 0.25 + float(get_meta("be"))
				elif str(o["tipo"]) == "rampa":
					Ctl.bot_btn["a"] = gap <= 1.0 + float(get_meta("be")) * 0.6
		"barras":
			if float(r["tap"]) <= 0.0 and f % 12 < 6:
				Ctl.bot_dir.x = 1.0 if int(r["k"]) % 2 == 0 else -1.0
		"trave":
			if absf(float(r["lean"])) > 0.12:
				Ctl.bot_dir.x = -signf(float(r["lean"]))
