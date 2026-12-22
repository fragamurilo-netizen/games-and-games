extends Sport
## Remo (skiff simples) e canoagem velocidade (K1). Remada no ritmo e arrancada na hora certa.

const LANE := 7.0
var kind := "remo"
var L := 300.0                     # metros percorridos no jogo
var K := 1.0                       # quantos metros da prova vale cada metro do jogo
var run: Array = []
var gun := -1.0
var set_t := 0.0
var state := "prontos"
var rh: Rhythm
var my_q := 0.7
var energy := 1.0
var rush := 0.0
var water: ShaderMaterial
var vbase := 5.0
var fem := false
var fx: GPUParticles3D
var fx2: GPUParticles3D


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	L = float(ev["p"]["dist"])
	K = float(ev["p"]["escala"])
	fem = ev["sexo"] == "f"
	vbase = float(ev["p"]["vel"])
	water = Venues.regatta(self, L, LANE, str(ev["p"].get("ceu", "manha")))
	fx = Fx.burst(self, "agua", 18)
	fx2 = Fx.burst(self, "agua", 18)
	var r: Array = ev["p"]["faixa"]
	for i in people.size():
		var c := Person.col(people[i]["pais"], 0)
		var c2 := Person.col(people[i]["pais"], 1)
		var n := Node3D.new()
		add_child(n)
		n.add_child(Gear.kayak(c, c2) if kind == "caiaque" else Gear.scull(c if c.get_luminance() < 0.85 else c2))
		var d := {"node": n, "lane": [3, 4, 2, 5, 1, 6, 0, 7][(i - me + 8) % 8], "s": 0.0, "v": 0.0, "done": -1.0, "ph": rng.randf() * 0.1, "rate": rng.randf_range(0.94, 1.06), "surge": rng.randf_range(0.6, 0.85)}
		if kind == "caiaque":
			var p := Gear.paddle()
			n.add_child(p)
			d["pad"] = p
		else:
			d["oars"] = []
			for s: float in [1.0, -1.0]:
				var o := Gear.oar(c)
				n.add_child(o)
				d["oars"].append(o)
		ath[i].get_parent().remove_child(ath[i])
		n.add_child(ath[i])
		if kind == "remo":
			ath[i].rotation.y = PI       # remador de costas para a proa
		else:
			ath[i].position.y = -0.07
		var tt := lerpf(float(r[0]), float(r[1]), clampf((power(i) - 0.35) / 0.65, 0, 1.05)) + rng.randfn(0.0, 0.25)
		d["avg"] = L * K / tt
		run.append(d)
		_place(i)
	intro_len = 6.0
	hype_base = 0.2


func _z(i: int) -> float:
	return (float(run[i]["lane"]) - 3.5) * LANE


func _place(i: int) -> void:
	var r: Dictionary = run[i]
	var n: Node3D = r["node"]
	var bob := sin(gun * 1.3 + i) * 0.015
	n.position = Vector3(float(r["s"]) - L, (-0.09 if kind == "caiaque" else -0.08) + bob, _z(i))
	n.rotation = Vector3(0, PI / 2, sin(gun * 1.7 + i * 2.0) * 0.012)
	if not Sport.draw_anim:
		return
	var a := ath[i]
	var ph := float(r["ph"])
	if kind == "caiaque":
		var rig := Moves.caiaque(a, ph)
		a.set_rig(rig, 0.2)
		var x: Vector3 = rig["pad_x"]
		var p: Node3D = r["pad"]
		var z := Vector3(0, 0, 1)
		var y := z.cross(x).normalized()
		p.transform = Transform3D(Basis(x, y, x.cross(y)), rig["pad_c"])
		n.rotation.x += 0.03 * sin(TAU * ph)
	else:
		var u := fposmod(ph, 1.0)
		var rig := Moves.remo(a, u)
		a.set_rig(rig, 0.2)
		var drive: float = rig["drive"]
		var sweep := lerpf(-0.9, 0.62, drive)
		var inwater := u < 0.4
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			var o: Node3D = r["oars"][k]
			o.position = Vector3(0.8 * s, 0.47, 0.05)
			var dip := -0.17 if inwater else 0.02
			o.rotation = Vector3(0 if inwater else 1.4, (0.0 if s > 0 else PI) + sweep * s, dip)
	return


func _intro_cam(u: float) -> void:
	var p := Vector3(-L, 0, _z(me))
	cam.to(p + Vector3(lerpf(11, 5.0, u), lerpf(4.0, 1.7, u), lerpf(9, 4.2, u)), p + Vector3(0.3, 0.6, 0), 42, 3.0)


func _play() -> void:
	set_t = rng.randf_range(1.6, 2.8)
	hud.say("ATENÇÃO", "Espere o sinal", Hud.WHITE, 1.3)
	rh = Rhythm.new(_note, _judge, 2.0)
	rh.window = 0.19


func _note(i: int) -> Dictionary:
	if kind == "caiaque":
		return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}
	return {"b": 1.0 + (i / 2) * 2.0 + (0.85 if i % 2 else 0.0), "k": "down" if i % 2 == 0 else "up"}


func _judge(n: Dictionary, q: float, _g: String) -> void:
	my_q = lerpf(my_q, q, 0.17)
	Sfx.play("remada", 0.6 if q > 0 else 0.35, 1.0 if n["k"] in ["left", "down"] else 1.12)
	var nd: Node3D = run[me]["node"]
	if kind == "caiaque":
		var s := 1.0 if n["k"] == "left" else -1.0
		Fx.at(fx, nd.global_transform * Vector3(0.75 * s, 0.15, 0.4))
	elif n["k"] == "down":
		Fx.at(fx, nd.global_transform * Vector3(2.3, 0.1, 1.2))
		Fx.at(fx2, nd.global_transform * Vector3(-2.3, 0.1, 1.2))


func _tick(dt: float) -> void:
	if state == "prontos":
		set_t -= dt
		if set_t <= 0.0:
			state = "prova"
			gun = 0.0
			Sfx.play("buzina", 0.6)
			hud.say("JÁ!", "", Hud.GOLD, 0.7)
	else:
		gun += dt
		var lead := 0.0
		for i in people.size():
			var r: Dictionary = run[i]
			if float(r["done"]) < 0.0:
				if i == me:
					_me(r, dt)
				else:
					_rival(i, r, dt)
				if float(r["s"]) >= L:
					r["done"] = (gun - (float(r["s"]) - L) / maxf(1.0, float(r["v"]))) * K
					_crossed(i)
			else:
				r["v"] = maxf(1.0, float(r["v"]) - dt * 0.8)
			r["s"] += float(r["v"]) * dt * (1.0 + (0.10 * sin(TAU * float(r["ph"]) * (2.0 if kind == "caiaque" else 1.0)) if float(r["done"]) < 0.0 else 0.0))
			lead = maxf(lead, float(r["s"]))
			_place(i)
		hype_base = 0.15 + 0.7 * smoothstep(L * 0.55, L, lead)
		_wakes()
		Sfx.loop("corredeira", 0.12 + 0.02 * float(run[me]["v"]), 0.8)
		if float(run[me]["done"]) > 0.0 and gun > float(run[me]["done"]) / K + 3.5:
			Sfx.stop_loops()
			finish(_order(true), 1.2)
	_cams()


func _me(r: Dictionary, dt: float) -> void:
	var want := 1.0 if Ctl.held("a") and energy > 0.02 else 0.0
	rush = move_toward(rush, want, dt * 1.5)
	var start := 1.0 - smoothstep(0.0, 6.0, gun)
	rh.freq = (float(ev["p"]["ritmo"]) + 0.55 * rush + 0.5 * start)
	rh.step(dt)
	energy = clampf(energy - dt * (0.052 * rush + 0.0035) * (1.25 - 0.4 * my_q) + dt * 0.006 * (1.0 - rush), 0, 1)
	var top := vbase * (0.775 + 0.2 * my_q) * (0.98 + 0.035 * float(P()["forca"])) * (1.0 + 0.085 * rush) * byd(1.03, 1.0, 0.985)
	if energy < 0.03:
		top *= 0.94
	r["v"] = lerpf(float(r["v"]), top, 1.0 - exp(-dt * 0.55))
	r["ph"] = (rh.pos + 0.75) * 0.5 if kind == "caiaque" else _row_ph(rh.pos)


## Fase da remada a partir da batida: entrada em b impar (1, 3...), fim em +0.85.
func _row_ph(p: float) -> float:
	var u := fposmod(p - 1.0, 2.0)
	var base := floorf((p - 1.0) / 2.0)
	return base + (u / 0.85 * 0.42 if u < 0.85 else 0.42 + (u - 0.85) / 1.15 * 0.58)


func _rival(i: int, r: Dictionary, dt: float) -> void:
	var u := float(r["s"]) / L
	var avg: float = r["avg"]
	var v := avg * (1.012 + (0.035 if u > float(r["surge"]) else -0.012) + (0.03 if u < 0.12 else 0.0) + 0.008 * sin(u * 20 + i))
	r["v"] = lerpf(float(r["v"]), v, 1.0 - exp(-dt * 0.7))
	r["ph"] += dt * float(ev["p"]["ritmo"]) * 0.5 * float(r["rate"]) * (1.15 if u > float(r["surge"]) else 1.0)


func _crossed(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	if pos == 1:
		cheer(1.0)
		Sfx.play("buzina", 0.5)
	if i == me:
		hud.say("%dº LUGAR" % pos, Sport.fmt_time(run[me]["done"]), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)


func _wakes() -> void:
	if not Sport.draw_anim:
		return
	var w := PackedVector4Array()
	for i in people.size():
		var x := float(run[i]["s"]) - L
		var v := clampf(float(run[i]["v"]) / 6.0, 0, 1)
		w.append(Vector4(x - 2.8, _z(i), 0.5 * v, 0.5))
		w.append(Vector4(x - 5.5, _z(i), 0.34 * v, 0.9))
	water.set_shader_parameter("wakes", w)
	water.set_shader_parameter("n_wakes", w.size())


func _cams() -> void:
	var r: Dictionary = run[me]
	var p := Vector3(float(r["s"]) - L, 0, _z(me))
	if state == "prontos":
		cam.to(p + Vector3(4.6, 1.6, 4.4), p + Vector3(0.2, 0.55, 0), 42, 2.5)
	elif float(r["done"]) > 0.0:
		cam.to(p + Vector3(5.5, 1.5, 3.4), p + Vector3(0, 0.6, 0), 40, 2.0)
	elif float(r["s"]) > L * 0.93:
		cam.to(Vector3(8.0, 5.5, p.z + 16), Vector3(-8.0, 0, p.z - 2.0), 44, 1.8)
	else:
		var u := smoothstep(0.0, 8.0, gun)
		var side := sin(gun * 0.12) * 1.0
		cam.to(p + Vector3(lerpf(4.0, -7.2 + side, u), lerpf(1.6, 3.5, u), lerpf(4.4, 6.8, u)), p + Vector3(lerpf(0.2, 3.2, u), 0.3, -0.8), 46, 3.5)


func _order(final := false) -> Array:
	var rows: Array = []
	var lead := 0.0
	for r: Dictionary in run:
		lead = maxf(lead, float(r["s"]))
	for i in people.size():
		var r: Dictionary = run[i]
		if final and float(r["done"]) < 0.0:
			r["done"] = (gun + (L - float(r["s"])) / maxf(1.4, float(r["v"]))) * K
		var dn := float(r["done"]) > 0.0
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 9000.0 - float(r["s"]), "txt": Sport.fmt_time(r["done"]) if dn else ("+%d m" % int((lead - float(r["s"])) * K) if lead - float(r["s"]) > 0.5 else "")})
	return Sport.rank(rows, true)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	h.clock(Sport.fmt_time(maxf(0.0, gun * K if float(r["done"]) < 0.0 else float(r["done"]))), "%d m de %d" % [int(clampf(float(r["s"]), 0, L) * K), int(L * K)])
	if state == "prontos":
		h.hint("Prepare-se: " + ("alterne {left} {right}" if kind == "caiaque" else "{down} puxa o remo, {up} volta"), -1, 34)
		return
	h.board(str(ev["prova"]), _order())
	h.bar(Rect2(h.W - 348, 168, 300, 10), float(r["s"]) / L, Hud.CORAL)
	if float(r["done"]) < 0.0:
		rh.draw(h, h.H - 128)
		h.bar(Rect2(h.W - 348, 218, 300, 16), energy, Hud.TEAL if energy > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Energia")
		h.hint(("Alterne {left} {right} no ritmo" if kind == "caiaque" else "{down} puxa, {up} volta") + "  ·  segure {a} para acelerar o ritmo", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state == "prova" and float(run[me]["done"]) < 0.0:
		rh.bot(0.8, rng)
		Ctl.bot_btn["a"] = float(run[me]["s"]) / L > 0.72
