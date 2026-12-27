class_name SailRace
extends Sport
## Vela: bote de uma pessoa e windsurf com fólio. Largada em linha, barla-sota (portão de cima e chegada) e
## regras de verdade: não dá para velejar contra o vento, rajada empurra, quem fica atrás pega vento sujo e
## boreste tem preferência sobre bombordo.
## {left}{right} leme, {up}{down} peso do corpo para fora, {a} vira de bordo sozinho (de novo no anel: virada perfeita),
## {b} bombeia a vela e, antes da largada, segura o barco.

const POLAR := {
	"bote": [[0, 0.0], [25, 0.02], [35, 0.30], [43, 0.50], [60, 0.58], [90, 0.66], [120, 0.70], [145, 0.66], [165, 0.60], [180, 0.56]],
	"prancha": [[0, 0.0], [35, 0.10], [45, 0.85], [52, 1.12], [70, 1.35], [100, 1.50], [130, 1.45], [145, 1.25], [160, 0.75], [180, 0.45]],
}
const CLS := {
	"bote": {"W": 7.0, "D": 190.0, "up": 43.0, "down": 162.0, "turn": 0.95, "tau": 1.9, "heel": 26.0, "r": 2.3, "K": 8.0},
	"prancha": {"W": 8.0, "D": 420.0, "up": 53.0, "down": 142.0, "turn": 1.0, "tau": 1.5, "heel": 24.0, "r": 1.7, "K": 5.0},
}
const GATE := 12.0
const LINE := 34.0

var tipo := "bote"
var Q: Dictionary
var D := 190.0
var sea: Sea
var run: Array = []
var gun := -20.0
var phi0 := 0.0
var fem := false
var cam_y := 0.0
var early := false
var last_place := 99
var buoys: Array = []
var _bt := 0.0
var _plan := 1.0
var _said := -1


func _setup() -> void:
	tipo = str(ev["p"]["tipo"])
	Q = CLS[tipo]
	D = float(Q["D"])
	fem = ev["sexo"] == "f"
	var sky := str(ev["p"].get("ceu", "dia"))
	Stage.sky(self, sky, 60.0)
	sea = Sea.make(self, {"alt": 0.42 if tipo == "bote" else 0.34, "comp": 21.0, "dir": PI, "vento": Vector2(0, -float(Q["W"])), "carneiros": 0.75, "mexida": 1.0,
		"fundo": Color("#0a344e"), "raso": Color("#23858f")})
	phi0 = rng.randf() * TAU
	for i in 7:
		sea.gusts.append(_new_gust(rng.randf_range(-40.0, D + 60.0)))
	_world()
	for i in people.size():
		run.append(_boat(i))
		# A apresentação já respeita o bordo de largada de cada barco.
		run[i]["hd"] = wind_from(run[i]["p"]) + deg_to_rad(float(Q["up"])) * float(run[i]["tk"])
		run[i]["slack"] = 0.6
		_place(i, 0.0)
	intro_len = 6.0
	hype_base = 0.2


func _new_gust(z: float) -> Vector4:
	var k := rng.randf_range(0.26, 0.42) if rng.randf() < 0.68 else rng.randf_range(-0.30, -0.18)
	var w := 60.0 if tipo == "bote" else 110.0
	return Vector4(rng.randf_range(-w, w), z, rng.randf_range(14, 26) * (1.0 if tipo == "bote" else 1.7), k)


# ------------------------------------------------------------------ cenário

func _world() -> void:
	var far := Node3D.new()
	add_child(far)
	far.position = Vector3(0, -6, D * 0.5)
	Stage.hills(far, 900.0, 150.0, Color("#5f7f66"), 11)
	Stage.skyline(self, Vector3(560, 0, D * 0.3), 420, 46, 6)
	Stage.ground(self, "areia", Vector2(60, 900), Vector3(500, 0.3, D * 0.3))
	var b := Build.new()
	# cais com arquibancada ao lado da chegada
	b.color(Color("#b9b3a6"), 0.9)
	b.box(Vector3(63, 0.0, -6), Vector3(24, 2.4, 62))
	b.color(Hud.NAVY, 0.6)
	b.box(Vector3(50.8, 0.85, -6), Vector3(0.3, 0.8, 62))
	# lancha da comissão numa ponta da linha, mastro com a bandeira laranja
	b.color(Color("#f2f4f7"), 0.35)
	b.at(Transform3D(Basis.IDENTITY, Vector3(LINE + 4.0, -0.25, 0)))
	Gear.hull(b, 11.0, 3.6, 1.35, true, 1.5)
	b.box(Vector3(0, 2.0, -0.8), Vector3(2.2, 1.3, 3.4))
	b.color(Color("#1c2c40"), 0.12)
	b.box(Vector3(0, 2.25, 0.92), Vector3(2.0, 0.65, 0.06), Basis(Vector3.RIGHT, -0.3))
	b.color(Color("#d8dce6"), 0.4)
	b.cyl(Vector3(0, 2.6, -1.4), Vector3(0, 6.6, -1.4), 0.04, 8)
	b.color(Color("#ff7a1f"), 0.6)
	b.box(Vector3(0.0, 6.1, -1.95), Vector3(0.03, 0.8, 1.05))
	b.at(Transform3D.IDENTITY)
	add_child(b.node())
	Stage.stand(self, Vector3(55, 1.2, 22), Vector3(55, 1.2, -34), 11, {"base": 0.8})
	var cd := ["BRA", "USA", "AUS", "GBR", "NED", "FRA", "ITA", "NZL", "ESP", "GER"]
	Stage.flags(self, Vector3(52.0, 1.2, -36), Vector3(0, 0, 6.2), cd, 8.0)
	for q: Array in [[-LINE, 0.0, Color("#ff7a1f")], [-GATE, D, Color("#ffd21f")], [GATE, D, Color("#ffd21f")]]:
		var bb := Build.new()
		bb.color(q[2], 0.5)
		bb.lathe(Vector3(0, -0.35, 0), [[0.0, 0.0], [0.95, 0.05], [1.0, 0.5], [0.96, 1.3], [0.82, 2.1], [0.0, 2.3]], 18)
		bb.color(Color.WHITE, 0.5)
		bb.lathe(Vector3(0, 0.55, 0), [[1.005, 0.0], [1.015, 0.0], [1.0, 0.45], [0.985, 0.45]], 18)
		var n := bb.node()
		add_child(n)
		buoys.append([n, float(q[0]), float(q[1])])
	# barcos de apoio assistindo
	var rg := RandomNumberGenerator.new()
	rg.seed = 9
	for i in 12:
		var c := Build.new()
		c.color(Color("#f4f6f8"), 0.4)
		Gear.hull(c, 6.5, 2.4, 0.9, true, 1.5)
		c.color(Color("#2a3446"), 0.5)
		c.box(Vector3(0, 1.3, -0.6), Vector3(1.3, 0.8, 1.6))
		c.color([Hud.CORAL, Hud.TEAL, Hud.GOLD][i % 3], 0.5)
		c.box(Vector3(0, 0.98, 2.0), Vector3(1.2, 0.12, 1.4))
		var n := c.node()
		add_child(n)
		n.rotation.y = rg.randf() * TAU
		var side := -1.0 if i % 2 else 1.0
		buoys.append([n, side * (rg.randf_range(80, 105) + (0.0 if tipo == "bote" else 75.0)), rg.randf_range(30.0, D)])


## Pano da vela: frente (testa) no mastro, UV x para trás e y para cima.
static func _cloth(H: float, foot: float, rake: float, head: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 12
	var nv := 18
	for j in nv + 1:
		var v := j / float(nv)
		var ch := lerpf(foot, head, pow(v, 1.12)) + foot * 0.13 * sin(PI * v)
		for i in nu + 1:
			var u := i / float(nu)
			st.set_uv(Vector2(u, v))
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(Vector3(0, v * H, -rake * v * H - u * ch - 0.04))
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			for w: int in [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]:
				st.add_index(w)
	return st.commit()


func _boat(i: int) -> Dictionary:
	var cod := str(people[i]["pais"])
	var c := Person.col(cod, 0)
	var c2 := Person.col(cod, 1)
	var n := Node3D.new()
	add_child(n)
	var b := Build.new()
	var rig := Node3D.new()
	n.add_child(rig)
	var s := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/vela.gdshader")
	m.set_shader_parameter("bandeira", Stage.flag_tex(cod))
	s.material_override = m
	rig.add_child(s)
	var r := Build.new()
	if tipo == "bote":
		b.color(Color("#f4f5f7"), 0.28)
		Gear.hull(b, 4.2, 1.42, 0.40, false, 1.35)
		# convés e cockpit
		_deck(b, c)
		b.color(Color("#d9dee6"), 0.4)
		b.box(Vector3(0, 0.08, -2.02), Vector3(0.24, 0.55, 0.05))
		b.box(Vector3(0, -0.45, -2.08), Vector3(0.03, 0.8, 0.22))
		b.box(Vector3(0, -0.5, 0.0), Vector3(0.03, 0.95, 0.34))
		rig.position = Vector3(0, 0.42, 0.95)
		r.color(Color("#c9ced8"), 0.3)
		r.cyl(Vector3.ZERO, Vector3(0, 5.9, -0.25), 0.03, 8)
		r.cyl(Vector3(0, 0.62, -0.03), Vector3(0, 0.58, -2.62), 0.026, 8)
		s.mesh = _cloth(5.05, 2.45, 0.042, 0.12)
		s.position = Vector3(0, 0.78, -0.03)
		m.set_shader_parameter("cor", Color("#f5f6f8"))
		m.set_shader_parameter("cor2", c)
		m.set_shader_parameter("quadro", Vector4(0.14, 0.50, 0.62, 0.60))
	else:
		b.color(c, 0.3)
		Gear.hull(b, 2.25, 0.92, 0.15, true, 1.0)
		b.color(c2, 0.4)
		b.box(Vector3(0, 0.185, -0.35), Vector3(0.4, 0.02, 0.9))
		b.color(Color("#1b1f27"), 0.3)
		b.box(Vector3(0, -0.45, -0.72), Vector3(0.022, 0.95, 0.13))
		b.box(Vector3(0, -0.92, -0.45), Vector3(0.05, 0.05, 1.0))
		b.box(Vector3(0, -0.92, -0.08), Vector3(0.90, 0.016, 0.13))
		b.box(Vector3(0, -0.92, -0.92), Vector3(0.44, 0.014, 0.09))
		rig.position = Vector3(0, 0.18, 0.18)
		r.color(Color("#20242c"), 0.3)
		r.cyl(Vector3.ZERO, Vector3(0, 4.95, -0.62), 0.024, 8)
		for sg: float in [-1.0, 1.0]:
			r.tube([Vector3(0, 1.42, -0.12), Vector3(0.24 * sg, 1.42, -0.55), Vector3(0.25 * sg, 1.40, -1.2), Vector3(0, 1.36, -2.12)], 0.016, 7)
		s.mesh = _cloth(4.7, 1.95, 0.125, 0.55)
		s.position = Vector3(0, 0.22, -0.02)
		m.set_shader_parameter("cor", c)
		m.set_shader_parameter("cor2", c2)
		m.set_shader_parameter("filme", 1.0)
		m.set_shader_parameter("quadro", Vector4(0.16, 0.44, 0.56, 0.54))
	n.add_child(b.node())
	rig.add_child(r.node())
	var a := ath[i]
	a.get_parent().remove_child(a)
	n.add_child(a)
	Gear.vest(a, [Hud.CORAL, Color("#f2f4f7"), Hud.GOLD, Hud.TEAL][i % 4])
	if tipo != "bote":
		Gear.helmet(a, "skate", c2)
	var slot := i - (people.size() - 1) * 0.5
	var k := 0.945 + 0.065 * clampf((power(i) - 0.35) / 0.65, 0.0, 1.05) if i != me else 0.968 + 0.024 * float(P()["forca"]) + byd(0.03, 0.0, -0.012)
	return {"n": n, "rig": rig, "mat": m, "p": Vector2(-slot * 6.2, -30.0 if tipo == "bote" else -62.0), "hd": -0.7, "v": 1.2, "heel": 0.0, "hike": 0.4, "side": 1.0, "E": 1.0, "leg": 0, "done": -1.0, "k": k,
		"pen": 0.0, "auto": 0.0, "to": 0.0, "roll": 0.0, "perf": 0.0, "tk": -1.0 if rng.randf() < 0.65 else 1.0, "tt": rng.randf_range(0, 8), "aim": rng.randf_range(-7.0, 7.0), "over": 0.0, "down": 0.0, "pump": 0.0, "W": 7.0, "a": 0.0,
		"late": rng.randf_range(0.0, 1.6) * (1.4 - power(i)), "dirty": 0.0, "wet": 0.0, "wob": rng.randf() * TAU, "turn": 0.0, "slack": 0.0, "bp": false}


func _deck(b: Build, c: Color) -> void:
	var L := 4.2
	var w := func(z: float) -> float:
		var u := z / L + 0.5
		return 0.71 * pow(maxf(0.0, 1.0 - pow(absf(u * 2.0 - 1.0), 1.35 * 1.6)), 0.75)
	var y := 0.43
	var n := 18
	for i in n:
		var z0 := (i / float(n) - 0.5) * L
		var z1 := ((i + 1) / float(n) - 0.5) * L
		var w0: float = w.call(z0)
		var w1: float = w.call(z1)
		b.color(Color("#fafbfc") if z0 < 1.2 else c, 0.35)
		var open := z0 > -1.55 and z1 < 0.62
		if not open:
			b.quad(Vector3(w0, y, z0), Vector3(w1, y, z1), Vector3(-w1, y, z1), Vector3(-w0, y, z0))
			continue
		for sg: float in [-1.0, 1.0]:
			var a0 := Vector3(w0 * sg, y, z0)
			var a1 := Vector3(w1 * sg, y, z1)
			var c0 := Vector3(0.36 * sg, y - 0.02, z0)
			var c1 := Vector3(0.36 * sg, y - 0.02, z1)
			var d0 := Vector3(0.30 * sg, 0.14, z0)
			var d1 := Vector3(0.30 * sg, 0.14, z1)
			if sg > 0:
				b.quad(a0, a1, c1, c0)
				b.quad(c0, c1, d1, d0)
			else:
				b.quad(a1, a0, c0, c1)
				b.quad(c1, c0, d0, d1)
		b.quad(Vector3(0.30, 0.14, z0), Vector3(0.30, 0.14, z1), Vector3(-0.30, 0.14, z1), Vector3(-0.30, 0.14, z0))


# ------------------------------------------------------------------ vento e física

## De onde o vento vem (0 = do portão de cima). Oscila devagar, como numa raia de verdade.
func wind_from(p: Vector2) -> float:
	return deg_to_rad(9.0) * sin(sea.t * TAU / 38.0 + phi0) + deg_to_rad(4.0) * sin(sea.t * TAU / 17.0 + p.x * 0.012 + phi0 * 2.0)


func wind_at(p: Vector2) -> float:
	return float(Q["W"]) * (1.0 + sea.gust(p.x, p.y))


func polar(deg: float) -> float:
	var t: Array = POLAR[tipo]
	for i in range(1, t.size()):
		if deg <= float(t[i][0]):
			return lerpf(float(t[i - 1][1]), float(t[i][1]), (deg - float(t[i - 1][0])) / (float(t[i][0]) - float(t[i - 1][0])))
	return float(t[-1][1])


## Quanto peso para fora equilibra o barco agora.
func need(r: Dictionary) -> float:
	var g := pow(float(r["W"]) / float(Q["W"]), 2.0)
	var a := absf(rad_to_deg(float(r["a"])))
	return clampf(0.52 * g * lerpf(1.0, 0.25, smoothstep(70.0, 160.0, a)) * smoothstep(15.0, 38.0, a), 0.0, 1.0)


func _move(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var p: Vector2 = r["p"]
	var W := wind_at(p) * (1.0 - float(r["dirty"]))
	r["W"] = W
	var phi := wind_from(p)
	var a := wrapf(float(r["hd"]) - phi, -PI, PI)
	r["a"] = a
	var deg := absf(rad_to_deg(a))
	if float(r["down"]) > 0.0:
		# barco virado: a pessoa sobe na bolina e desvira
		r["down"] = float(r["down"]) - dt
		r["v"] = maxf(0.0, float(r["v"]) - dt * 2.5)
		r["heel"] = lerpf(float(r["heel"]), 1.45 if float(r["down"]) > 1.4 else 0.1, 1.0 - exp(-dt * 3.0))
		r["over"] = 0.0
		return
	var fin := float(r["done"]) > 0.0
	# leme
	var st := 0.0
	var want_hike := float(r["hike"])
	if i == me and not fin:
		st = Ctl.dir.x * -1.0
		want_hike = clampf(want_hike + Ctl.dir.y * dt * 1.25, 0.0, 1.0)
		want_hike = lerpf(want_hike, need(r), 1.0 - exp(-dt * byd(1.6, 0.45, 0.0)))
		_me_tack(r, a, deg, dt)
		if st != 0.0:
			r["auto"] = 0.0
	else:
		st = _brain(i, r, p, phi, a, deg, dt)
		want_hike = lerpf(want_hike, need(r) + 0.10 * sin(gun * 1.1 + i * 2.0) * (1.2 - power(i)), 1.0 - exp(-dt * 2.4))
	var rate := float(Q["turn"])
	if float(r["auto"]) > 0.0:
		var e := wrapf(phi + float(r["to"]) - float(r["hd"]), -PI, PI)
		# gira pelo lado que passa a proa (cambada) ou a popa (jaibe) pelo vento
		st = float(r["dirt"]) * 1.25
		r["auto"] = float(r["auto"]) - dt
		if absf(e) < 0.08:
			r["auto"] = 0.0
			st = 0.0
	elif st == 0.0 and deg > float(Q["up"]) - 9.0 and deg < float(Q["up"]) + 13.0 and int(r["leg"]) == 0 and gun > 0.0 and i == me:
		# no contravento o barco procura sozinho o melhor ângulo quando o vento roda
		st = clampf(wrapf(phi + signf(a) * deg_to_rad(float(Q["up"])) - float(r["hd"]), -PI, PI) * 2.0, -0.4, 0.4)
	elif deg < 20.0 and float(r["v"]) < 0.9:
		st = signf(a) * 0.6 if a != 0.0 else 0.6      # parado contra o vento: a proa cai
	r["turn"] = lerpf(float(r["turn"]), st, 1.0 - exp(-dt * 6.0))
	var trim := athlete_plan(i)
	var grip := clampf(0.45 + float(r["v"]) / 3.0, 0.45, 1.0) * (1.0 - 0.17 * trim)
	r["hd"] = wrapf(float(r["hd"]) + float(r["turn"]) * rate * grip * dt, -PI, PI)
	r["hike"] = want_hike
	# equilíbrio
	var w := -signf(a) if a != 0.0 else 1.0
	r["side"] = move_toward(float(r["side"]), w, dt * (2.1 if tipo == "bote" else 2.6))
	var bal := need(r) - want_hike * absf(float(r["side"]))
	var tgt := deg_to_rad(float(Q["heel"])) * bal * 1.9 + deg_to_rad(3.0)
	r["heel"] = lerpf(float(r["heel"]), tgt, 1.0 - exp(-dt * 2.6))
	var err := maxf(0.0, absf(float(r["heel"]) - deg_to_rad(3.0)) - deg_to_rad(4.0))
	var eff := 1.0 - 0.42 * clampf(err / deg_to_rad(24.0), 0.0, 1.0)
	if float(r["heel"]) > deg_to_rad(33.0) and i == me:
		r["over"] = float(r["over"]) + dt
		if float(r["over"]) > 1.6 * ease_k():
			r["down"] = 4.2 if tipo == "bote" else 3.4
			hud.pop("VIROU!", Hud.CORAL)
			Sfx.play("mergulho", 1.0)
			Sfx.aww(0.7)
			cam.shake = 0.5
			return
	else:
		r["over"] = maxf(0.0, float(r["over"]) - dt * 2.0)
	# velocidade: curva polar da classe, com a onda ajudando na descida
	var tv := polar(deg) * W * eff * float(r["k"]) * (1.0 + 0.035 * trim)
	var pump := false
	if i == me and not fin:
		pump = Ctl.held("b") and gun > 0.0 and float(r["E"]) > 0.02
		r["slack"] = move_toward(float(r["slack"]), 1.0 if Ctl.held("b") and gun <= 0.0 else 0.0, dt * 2.5)
	elif gun > 0.0:
		pump = float(r["bp"])
		r["slack"] = move_toward(float(r["slack"]), 0.0, dt * 2.0)
	if pump:
		tv *= 1.13
		r["E"] = maxf(0.0, float(r["E"]) - dt * 0.12)
		r["pump"] = float(r["pump"]) + dt * 1.9
	else:
		r["E"] = minf(1.0, float(r["E"]) + dt * 0.035)
	if float(r["perf"]) > 0.0:
		r["perf"] = float(r["perf"]) - dt
		tv *= 1.10
	if float(r["pen"]) > 0.0:
		r["pen"] = float(r["pen"]) - dt
		tv *= 0.45
	if fin:
		tv *= 0.45
	tv *= 1.0 - 0.96 * float(r["slack"])
	var dirv := Vector2(sin(float(r["hd"])), cos(float(r["hd"])))
	var slope := (sea.h(p.x + dirv.x, p.y + dirv.y) - sea.h(p.x - dirv.x, p.y - dirv.y)) * 0.5
	var tau := float(Q["tau"]) * (1.7 if tv < float(r["v"]) else 1.0)
	r["v"] = maxf(0.0, lerpf(float(r["v"]), tv, 1.0 - exp(-dt / tau)) - slope * (1.9 if tipo == "bote" else 0.5) * dt * clampf(float(r["v"]), 0, 1))
	p += dirv * float(r["v"]) * dt
	# deriva para o lado de baixo no contravento
	var lee := Vector2(-sin(phi), -cos(phi))
	p += lee * dt * 0.10 * (1.0 - smoothstep(60.0, 120.0, deg)) * minf(float(r["v"]), 1.0)
	r["p"] = p


## Cambada e jaibe automáticos do jogador, com o anel do tempo certo.
func _me_tack(r: Dictionary, a: float, deg: float, dt: float) -> void:
	if float(r["auto"]) > 0.0:
		r["roll"] = float(r["roll"]) + dt
		var cross := deg if float(r["jaibe"]) < 0.5 else 180.0 - deg
		if Ctl.hit("a") and float(r["roll"]) > 0.15 and float(r["rolled"]) < 0.5:
			r["rolled"] = 1.0
			if cross < 16.0 * ease_k():
				r["perf"] = 3.2
				r["v"] = float(r["v"]) * 1.0 + 0.5
				hud.pop("VIRADA PERFEITA", Hud.GOLD)
				cheer(0.45)
			else:
				hud.pop("CEDO" if signf(a) == float(r["from"]) else "TARDE", Hud.WHITE, Vector2(-1, -1), 0.8)
	elif Ctl.hit("a") and gun > -12.0:
		_turn_over(r, a, deg)
		r["roll"] = 0.0
		r["rolled"] = 0.0
		Sfx.play("vento_passa", 0.7)


func _turn_over(r: Dictionary, a: float, deg: float) -> void:
	var s := signf(a) if a != 0.0 else 1.0
	r["from"] = s
	r["jaibe"] = 1.0 if deg > 92.0 else 0.0
	var t := clampf(deg, float(Q["up"]), 90.0) if deg <= 92.0 else clampf(deg, 95.0, float(Q["down"]))
	r["to"] = -s * deg_to_rad(t)
	r["dirt"] = -s if deg <= 92.0 else s
	r["auto"] = 4.5


## Rival: sente a rodada do vento, escolhe o bordo, calcula a layline e desvia. Devolve o leme.
func _brain(i: int, r: Dictionary, p: Vector2, phi: float, a: float, deg: float, dt: float) -> float:
	r["tt"] = float(r["tt"]) + dt
	var leg := int(r["leg"])
	var hd := float(r["hd"])
	if float(r["done"]) > 0.0:
		return clampf(wrapf(PI * 0.86 - hd, -PI, PI), -0.5, 0.5)
	if gun < float(r["late"]) * 0.0 and p.y < -1.0:
		# antes do tiro: segura o barco para cruzar a linha em cima da hora
		var left := -gun + float(r["late"])
		var vz := maxf(0.4, polar(float(Q["up"])) * float(Q["W"]) * cos(deg_to_rad(float(Q["up"]))))
		var gap := (-p.y - 1.5) / vz
		r["slack"] = move_toward(float(r["slack"]), 1.0 if gap < left else 0.0, dt * 3.0)
		if absf(p.x) > 24.0:
			r["tk"] = -signf(p.x)
	var tgt := Vector2(float(r["aim"]), D + 5.0) if leg == 0 else Vector2(float(r["aim"]), -8.0)
	var br := atan2(tgt.x - p.x, tgt.y - p.y)
	var tk := float(r["tk"])
	var go := br
	if leg == 0:
		var up := deg_to_rad(float(Q["up"]) + (0.0 if i % 2 else 1.5))
		var b := wrapf(br - phi, -PI, PI)
		if absf(b) < up:
			var lay := tk * b < -up + deg_to_rad(3.0)
			var header := tk * phi > deg_to_rad(5.0) and float(r["tt"]) > 12.0 + 6.0 * (1.0 - power(i)) and tgt.y - p.y > 45.0
			var lim := (52.0 if tipo == "bote" else 95.0)
			var out := tk * p.x > lim
			if (lay or header or out) and float(r["tt"]) > 3.0 and gun > 2.0:
				tk = -tk
				r["tt"] = 0.0
			go = phi + tk * up
	else:
		var dn := PI - deg_to_rad(float(Q["down"]))
		var b := wrapf(br - phi - PI, -PI, PI)
		if absf(b) < dn:
			if tk * b < -dn + deg_to_rad(3.0) and float(r["tt"]) > 3.0 or float(r["tt"]) > (16.0 + i % 4) and tgt.distance_to(p) > 60.0:
				tk = -tk
				r["tt"] = 0.0
			go = phi + PI + tk * dn
	r["tk"] = tk
	r["bp"] = float(r["E"]) > 0.75 or bool(r["bp"]) and float(r["E"]) > 0.15
	# regra: quem está com o vento por bombordo desvia de quem está com ele por boreste
	for j in run.size():
		if j == i:
			continue
		var o: Dictionary = run[j]
		var d: Vector2 = (o["p"] as Vector2) - p
		var L := d.length()
		var lim := float(Q["r"]) * 3.6
		if L < lim:
			var rel := wrapf(atan2(d.x, d.y) - hd, -PI, PI)
			if absf(rel) < 1.0:
				var give := a < 0.0 and float(o["a"]) > 0.0 or L < lim * 0.55 or signf(a) == signf(float(o["a"]))
				if give:
					go += -signf(rel if rel != 0.0 else 1.0) * 0.42 * (1.0 - L / lim) * 1.6
	var e := wrapf(go - hd, -PI, PI)
	# para trocar de bordo no contravento passa sempre pela proa, na descida pela popa
	if leg == 1 and deg < 100.0:
		e = signf(a if a != 0.0 else 1.0) * absf(e)
	elif leg == 0 and absf(e) > 1.1:
		e = -signf(a) * absf(e)
	return clampf(e * 3.0, -1.15, 1.15)


func _meet() -> void:
	var rr := float(Q["r"])
	for i in run.size():
		var r: Dictionary = run[i]
		var dirt := 0.0
		for j in run.size():
			if i == j:
				continue
			var o: Dictionary = run[j]
			var d: Vector2 = (o["p"] as Vector2) - (r["p"] as Vector2)
			var L := d.length()
			var phi := wind_from(r["p"])
			var up := Vector2(sin(phi), cos(phi))
			var along := d.dot(up)
			if along > 1.0 and along < 17.0 and absf(d.dot(Vector2(up.y, -up.x))) < 1.6 + along * 0.13:
				dirt = maxf(dirt, 0.20 * (1.0 - along / 19.0))
			if j > i and L < rr and L > 0.01:
				var push := d / L * (rr - L) * 0.5
				r["p"] = (r["p"] as Vector2) - push
				o["p"] = (o["p"] as Vector2) + push
				if (i == me or j == me) and gun > 0.0:
					_touch(run[me], run[j if i == me else i])
		r["dirty"] = lerpf(float(r["dirty"]), dirt, 0.08)


func _touch(m: Dictionary, o: Dictionary) -> void:
	if float(m["pen"]) > -4.0 and float(m["pen"]) != 0.0 or float(m["done"]) > 0.0 or float(m["down"]) > 0.0:
		return
	cam.shake = 0.3
	Sfx.play("skate_bate", 0.7, 0.6)
	var ma := float(m["a"])
	var oa := float(o["a"])
	if ma < 0.0 and oa > 0.0:
		m["pen"] = 3.6
		hud.pop("PENALIDADE: boreste tem preferência", Hud.CORAL, Vector2(-1, -1), 0.8)
		Sfx.play("apito", 0.8)
	elif ma > 0.0 and oa < 0.0:
		o["pen"] = 3.6
		m["pen"] = -1.0
		hud.pop("Preferência sua: rival punido", Hud.TEAL, Vector2(-1, -1), 0.8)
	else:
		m["pen"] = -1.0


# ------------------------------------------------------------------ prova

func _intro_cam(u: float) -> void:
	var p: Vector2 = run[me]["p"] if not run.is_empty() else Vector2.ZERO
	cam.to(Vector3(p.x + lerpf(26, 8, u), lerpf(9, 2.4, u), p.y + lerpf(-16, 6.5, u)), Vector3(p.x, 1.6, p.y), 44, 2.5)


func _play() -> void:
	gun = -16.0
	hud.say("LARGADA EM LINHA", "Cruze a linha laranja só depois do sinal", Hud.GOLD, 2.6)


func _tick(dt: float) -> void:
	var was := gun
	gun += dt
	for g in sea.gusts.size():
		var q := sea.gusts[g]
		q.y -= dt * float(Q["W"]) * 0.62
		if q.y < -70.0:
			q = _new_gust(D + 70.0)
		sea.gusts[g] = q
	if was < 0.0:
		for s: int in [5, 4, 3, 2, 1]:
			if was < -s and gun >= -s:
				Sfx.play("bipe")
		if gun >= 0.0:
			Sfx.play("buzina", 0.8)
			hud.say("JÁ!", "", Hud.GOLD, 0.8)
			for i in run.size():
				if (run[i]["p"] as Vector2).y > 0.3:
					run[i]["pen"] = 5.0
					if i == me:
						early = true
						hud.pop("LARGOU ANTES: penalidade", Hud.CORAL)
	for i in run.size():
		var r: Dictionary = run[i]
		var p0: Vector2 = r["p"]
		_move(i, dt)
		if gun < 0.0 and i != me and (r["p"] as Vector2).y > -0.6:
			r["p"] = Vector2((r["p"] as Vector2).x, -0.6)
		_legs(i, r, p0)
	_meet()
	var me_p: Vector2 = run[me]["p"]
	sea.step(dt, Vector3(me_p.x, 0, me_p.y))
	for i in run.size():
		_place(i, dt)
	for q: Array in buoys:
		(q[0] as Node3D).position = Vector3(float(q[1]), sea.h(float(q[1]), float(q[2])) - 0.1, float(q[2]))
		var nn := sea.normal(float(q[1]), float(q[2]), 1.2)
		(q[0] as Node3D).rotation.x = nn.z
		(q[0] as Node3D).rotation.z = -nn.x
	var m: Dictionary = run[me]
	var pl := _order_idx().find(me) + 1
	if gun > 12.0 and pl < last_place and pl <= 3 and float(m["done"]) < 0.0:
		cheer(0.55)
	last_place = pl
	var W := float(m["W"]) / float(Q["W"])
	Sfx.loop("vento", clampf(0.10 + 0.32 * (W - 0.6), 0.05, 0.4), 0.8 + 0.3 * W)
	Sfx.loop("corredeira", 0.05 + 0.03 * float(m["v"]), 0.8 + 0.04 * float(m["v"]))
	hype_base = 0.2 + (0.5 * smoothstep(D * 0.6, 0.0, me_p.y) if int(m["leg"]) == 1 else 0.0)
	if float(m["done"]) > 0.0 and gun > float(m["done"]) + 4.0 or gun > 330.0:
		Sfx.stop_loops()
		finish(_rows(true), 1.2)
	_cams(dt)


func _legs(i: int, r: Dictionary, p0: Vector2) -> void:
	var p: Vector2 = r["p"]
	if float(r["done"]) > 0.0 or gun < 0.0:
		return
	if int(r["leg"]) == 0 and p0.y < D and p.y >= D:
		if absf(p.x) < GATE + (3.0 if i != me else 0.0):
			r["leg"] = 1
			r["tt"] = 0.0
			r["tk"] = 1.0 if i % 2 else -1.0
			r["aim"] = clampf(-float(r["aim"]) * 1.6, -20.0, 20.0)
			if i == me:
				var pl := _order_idx().find(me) + 1
				hud.say("PORTÃO DE CIMA", "Passou em %dº. Agora com o vento a favor até a chegada" % pl, Hud.GOLD if pl <= 3 else Hud.WHITE, 2.4)
				Sfx.play("sino", 0.7)
				cheer(0.6)
		elif i == me:
			hud.pop("Passe ENTRE as boias amarelas", Hud.CORAL)
	elif int(r["leg"]) == 1 and p0.y > 0.0 and p.y <= 0.0:
		if absf(p.x) < LINE + 2.0:
			r["done"] = gun
			var pos := 0
			for q: Dictionary in run:
				if float(q["done"]) > 0.0:
					pos += 1
			r["fim_t"] = 0.0
			r["nota"] = 1.0 if pos == 1 else (0.5 if pos <= 3 else -0.4)
			note("chega %d" % pos)
			if pos == 1:
				cheer(1.0)
				Sfx.play("buzina", 0.6)
			if i == me:
				hud.say("%dº LUGAR" % pos, Sport.fmt_time(gun * float(Q["K"]), 0), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)
		elif i == me:
			hud.pop("A chegada fica entre a boia laranja e a lancha", Hud.CORAL)


## Com o resultado no ar os barcos continuam velejando e o mar continua vivo.
func _after(dt: float) -> void:
	super._after(dt)
	if not draw_anim:
		return
	gun += dt
	for i in run.size():
		_move(i, dt)
	var me_p: Vector2 = run[me]["p"]
	sea.step(dt, Vector3(me_p.x, 0, me_p.y))
	for i in run.size():
		_place(i, dt)
	_cams(dt)


func _prog(r: Dictionary) -> float:
	var y: float = (r["p"] as Vector2).y
	return y if int(r["leg"]) == 0 else 2.0 * D - y


func _order_idx() -> Array:
	var o: Array = range(run.size())
	o.sort_custom(func(a: int, b: int) -> bool:
		var da := float(run[a]["done"])
		var db := float(run[b]["done"])
		if da > 0.0 or db > 0.0:
			return da > 0.0 and (db < 0.0 or da < db)
		return _prog(run[a]) > _prog(run[b]))
	return o


# ------------------------------------------------------------------ corpo e barco

func _place(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if not draw_anim:
		return
	var p: Vector2 = r["p"]
	var n: Node3D = r["n"]
	var side := float(r["side"])
	var hd := float(r["hd"])
	var v := float(r["v"])
	var foil := smoothstep(4.6, 7.4, v) if tipo == "prancha" else 0.0
	r["fly"] = lerpf(float(r.get("fly", 0.0)), foil, 1.0 - exp(-dt * 2.2))
	foil = float(r["fly"])
	var y := sea.h(p.x, p.y)
	var nn := sea.normal(p.x, p.y, 1.6 if tipo == "bote" else 1.0)
	var up := nn.slerp(Vector3.UP, 0.35 + 0.6 * foil)
	var f := Vector3(sin(hd), 0, cos(hd))
	f = (f - up * f.dot(up)).normalized()
	var B := Basis(up.cross(f), up, f)
	var heel := float(r["heel"]) * side
	if tipo == "prancha":
		heel = -absf(float(r["hike"])) * 0.16 * side * foil + float(r["heel"]) * 0.35 * side
	var trim := -0.02 - 0.035 * smoothstep(2.5, 5.0, v) * (1.0 - foil)
	n.transform = Transform3D(B * Basis(Vector3.RIGHT, trim) * Basis(Vector3.BACK, heel), Vector3(p.x, y - (0.12 if tipo == "bote" else 0.05) + 0.62 * foil + 0.05 * foil * sin(gun * 1.7 + i), p.y))
	# espuma
	var d := Vector3(sin(hd), 0, cos(hd))
	var q := Vector3(p.x, 0, p.y)
	if v > 0.8 and dt > 0.0:
		if tipo == "bote":
			var k := clampf(v / 4.5, 0.2, 1.0)
			sea.foam(q - d * 2.2, 0.55, 0.55 * k + 0.2)
			var sx := Vector3(d.z, 0, -d.x)
			if v > 2.0:
				sea.foam(q + d * 0.9 + sx * 0.75, 0.34, 0.75 * k)
				sea.foam(q + d * 0.9 - sx * 0.75, 0.34, 0.75 * k)
		else:
			sea.foam(q - d * 1.0, lerpf(0.55, 0.42, foil), 0.7)
	# vela: abre conforme o ângulo do vento
	var a := float(r["a"])
	var deg := absf(rad_to_deg(a))
	var rig: Node3D = r["rig"]
	var luff := maxf(1.0 - smoothstep(16.0, 34.0, deg), float(r["slack"]) * 0.8)
	var open := lerpf(9.0, 82.0 if tipo == "bote" else 52.0, smoothstep(38.0, 175.0, deg))
	open = lerpf(open, minf(deg, 80.0), float(r["slack"])) + (4.0 * sin(float(r["pump"]) * TAU) if float(r["pump"]) > 0.0 and Ctl.held("b") and i == me else 0.0)
	if float(r["down"]) > 0.0:
		luff = 0.6
	var by := -side * deg_to_rad(open)       # retranca para o lado de baixo
	var rake := 0.0
	var tilt := 0.0
	if tipo == "prancha":
		tilt = side * (0.10 + 0.24 * float(r["hike"]))
		rake = -0.10 * foil
	rig.rotation = Vector3.ZERO
	rig.basis = Basis(Vector3.BACK, -tilt) * Basis(Vector3.RIGHT, rake) * Basis(Vector3.UP, -by)
	var m: ShaderMaterial = r["mat"]
	m.set_shader_parameter("barriga", -side * (0.34 if tipo == "bote" else 0.24) * clampf(float(r["W"]) / float(Q["W"]), 0.6, 1.3))
	m.set_shader_parameter("bate", clampf(luff, 0.0, 1.0))
	_body(i, r, rig, side)


func _body(i: int, r: Dictionary, rig: Node3D, side: float) -> void:
	var a := ath[i]
	var k := a.hip_h / 0.95
	var hk := float(r["hike"]) * absf(side)
	var cross := 1.0 - absf(side)
	if tipo == "bote":
		var yaw := -side * PI * 0.5
		a.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(side * lerpf(0.10, 0.56, absf(side)), 0.30, -0.62))
		var s := signf(side) if side != 0.0 else 1.0
		var out := lerpf(0.0, 0.42, hk)
		var lean := lerpf(6.0, 74.0, hk) * (1.0 - cross)
		# mão da vela na frente do peito, mão do leme na cana (popa = X local -side)
		var ch := Vector3(0, 0.12 + 0.50 * k * cos(deg_to_rad(lean)), -out - 0.50 * k * sin(deg_to_rad(lean)))
		var till := Vector3(-s * 0.34, 0.26 + 0.05 * hk, 0.10 - out * 0.6)
		var sheet := ch + Vector3(s * 0.10, 0.02 + 0.03 * sin(gun * 5.0), 0.34)
		var g := {"hip": Vector3(0, 0.12 + 0.16 * cross, -out), "rot": Vector3(-lean + 30.0 * cross, 0, 0), "spine": Vector3(lerpf(4, 16, hk) + 24.0 * cross, 0, 0), "head": Vector3(lerpf(0, 26, hk), -s * 34.0 * (1.0 - cross), 0),
			"fl": Vector3(0.10, -0.08, 0.46 * k), "fr": Vector3(-0.10, -0.08, 0.46 * k), "flf": Vector3(0, 0.55, 0.8), "frf": Vector3(0, 0.55, 0.8), "flp": Vector3(0.15, 1, 0.2), "frp": Vector3(-0.15, 1, 0.2),
			"hlp": Vector3(0.7, -0.6, -0.3), "hrp": Vector3(-0.7, -0.6, -0.3), "hlf": Vector3(0, 0.2, 1), "hrf": Vector3(0, 0.2, 1), "hln": Vector3(0, -1, 0.2), "hrn": Vector3(0, -1, 0.2)}
		g["hl"] = sheet if s > 0.0 else till
		g["hr"] = till if s > 0.0 else sheet
		if float(r["down"]) > 0.0:
			g["hip"] = Vector3(0, 0.55, -0.1)
			g["rot"] = Vector3(10, 0, 0)
		_festeja(a, r, g, 0 if s > 0.0 else 1)
		a.set_rig(g, 0.18)
		return
	# windsurf: em pé na borda, pendurado na retranca
	var s := signf(side) if side != 0.0 else 1.0
	var yaw := -side * PI * 0.5
	var lean := lerpf(4.0, 30.0, hk) * (1.0 - cross)
	var o := Vector3(side * 0.34, 0.17, -0.52)
	a.transform = Transform3D(Basis(Vector3.UP, yaw), o)
	var inv := a.transform.affine_inverse()
	var hf := inv * (rig.transform * Vector3(0.20 * s, 1.42, -0.52))
	var hb := inv * (rig.transform * Vector3(0.25 * s, 1.41, -1.02))
	var bx := -sin(deg_to_rad(lean)) * 0.92 * k
	var by := cos(deg_to_rad(lean)) * 0.90 * k - 0.10 * hk
	if float(r["pump"]) > 0.0 and i == me and Ctl.held("b"):
		by -= 0.10 * absf(sin(float(r["pump"]) * TAU))
	var g := {"hip": Vector3(0, by, bx), "rot": Vector3(-lean * 0.8, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(lean * 0.6, s * 40.0 * (1.0 - cross), 0),
		"fl": Vector3(0.24, 0.09, 0.02), "fr": Vector3(-0.24, 0.09, 0.02), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.4, 0.3, 1), "frp": Vector3(-0.4, 0.3, 1),
		"hlp": Vector3(0.6, -0.8, -0.3), "hrp": Vector3(-0.6, -0.8, -0.3), "hlf": Vector3(0, 0.3, 1), "hrf": Vector3(0, 0.3, 1), "hln": Vector3(0, -1, 0.1), "hrn": Vector3(0, -1, 0.1)}
	g["hl"] = hf if s > 0.0 else hb
	g["hr"] = hb if s > 0.0 else hf
	if float(r["down"]) > 0.0:
		g["hip"] = Vector3(0, 0.3, -0.7)
		g["rot"] = Vector3(-60, 0, 0)
	_festeja(a, r, g, 1 if s > 0.0 else 0)
	a.set_rig(g, 0.2)


## Cruzada a linha, uma mão continua no barco e a outra fica livre para a reação.
func _festeja(a: Athlete, r: Dictionary, g: Dictionary, mao: int) -> void:
	a.grip = [0.9, 0.9]
	if not r.has("fim_t"):
		return
	r["fim_t"] = float(r["fim_t"]) + get_process_delta_time()
	if float(r["nota"]) >= 0.4:
		Reage.punho_no_ar(a, g, mao, float(r["fim_t"]), 0.3, 3.0 if float(r["nota"]) >= 0.7 else 1.4)
	else:
		Reage.desanimo(g, float(r["fim_t"]))


# ------------------------------------------------------------------ câmera, placar e robô

func _cams(dt: float) -> void:
	var r: Dictionary = run[me]
	var p: Vector2 = r["p"]
	var want := float(r["hd"])
	cam_y = lerp_angle(cam_y, want, 1.0 - exp(-dt * 1.7)) if gun > -15.5 else want
	var d := Vector3(sin(cam_y), 0, cos(cam_y))
	var sx := Vector3(d.z, 0, -d.x)
	var q := Vector3(p.x, sea.h(p.x, p.y) * 0.4 + (0.6 * float(r.get("fly", 0.0))), p.y)
	if float(r["done"]) > 0.0:
		cam.to(q + d * 7.5 + sx * 4.0 + Vector3.UP * 2.2, q + Vector3.UP * 1.6, 44, 2.0)
		return
	var w := float(r["side"])
	var back := 8.6 if tipo == "bote" else 7.6
	cam.to(q - d * back + sx * w * 2.6 + Vector3.UP * 3.7, q + d * 7.0 + sx * w * 0.6 + Vector3.UP * 1.7, 52 + float(r["v"]) * (1.2 if tipo == "bote" else 0.7), 6.0)


func _chase() -> Array:
	if run.is_empty() or phase == "intro":
		return []
	var p: Vector2 = run[me]["p"]
	return [Vector3(p.x, sea.h(p.x, p.y), p.y), cam_y, 6.0, 2.4]


func _rows(final := false) -> Array:
	var rows: Array = []
	var o := _order_idx()
	var lead := _prog(run[o[0]])
	var last := 0.0
	for i: int in o:
		var r: Dictionary = run[i]
		var dn := float(r["done"])
		if final and dn < 0.0:
			dn = maxf(last + 0.4, gun + (2.0 * D - _prog(r)) / (float(Q["W"]) * 0.52))
		last = maxf(last, dn)
		var g := lead - _prog(r)
		rows.append({"p": people[i], "valor": dn * float(Q["K"]), "txt": Sport.fmt_time(dn * float(Q["K"]), 0) if dn > 0.0 else ("+%d m" % int(g) if g > 1.0 else "")})
	return rows


func _hud(h: Hud) -> void:
	if phase == "intro" or run.is_empty():
		return
	var r: Dictionary = run[me]
	var dn := float(r["done"])
	if gun < 0.0:
		h.clock("%d" % int(ceilf(-gun)), "Largada")
	else:
		h.clock(Sport.fmt_time((gun if dn < 0.0 else dn) * float(Q["K"]), 0), "Contra o vento" if int(r["leg"]) == 0 else "Com o vento a favor")
		h.board(str(ev["prova"]), _rows())
	if phase != "play" or dn > 0.0:
		return
	# rosa dos ventos: o barco aponta para cima, a fatia escura é onde não dá para velejar
	var c := Vector2(h.W - 150, 250)
	var a := float(r["a"])
	h.draw_circle(c, 84, Color(0.07, 0.10, 0.22, 0.72))
	var up := deg_to_rad(float(Q["up"]) - 6.0)
	var wa := a - PI * 0.5                      # direção de onde vem o vento na tela
	var pts := PackedVector2Array([c])
	for k in 13:
		var t := wa + lerpf(-up, up, k / 12.0)
		pts.append(c + Vector2(cos(t), sin(t)) * 80.0)
	h.draw_colored_polygon(pts, Color(Hud.CORAL, 0.42))
	h.draw_arc(c, 82, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0, true)
	var tip := c + Vector2(cos(wa), sin(wa)) * 30.0
	var tail := c + Vector2(cos(wa), sin(wa)) * 76.0
	var W := float(r["W"]) / float(Q["W"])
	var wc := Hud.GOLD if W > 1.12 else (Color(0.7, 0.8, 0.95) if W < 0.9 else Color.WHITE)
	h.draw_line(tail, tip, wc, 5.0, true)
	var nx := (tail - tip).normalized()
	var ny := Vector2(-nx.y, nx.x)
	h.draw_colored_polygon(PackedVector2Array([tip - nx * 12.0, tip + ny * 9.0 + nx * 6.0, tip - ny * 9.0 + nx * 6.0]), wc)
	h.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -22), c + Vector2(9, 4), c + Vector2(7, 20), c + Vector2(-7, 20), c + Vector2(-9, 4)]), Color.WHITE)
	h.text(c + Vector2(0, 112), "Vento %d nós" % int(float(r["W"]) * 1.94 * 1.2), 22, wc, "texto", 0, 4)
	# próxima marca
	var g := Vector3(0, 2.6, D if int(r["leg"]) == 0 else 0.0)
	if gun < 0.0:
		g = Vector3(clampf((r["p"] as Vector2).x, -LINE, LINE), 1.0, 0)
	if not cam.is_position_behind(g):
		var sp := cam.unproject_position(g) * (Vector2(h.W, h.H) / h.get_viewport_rect().size)
		sp = sp.clamp(Vector2(540, 130), Vector2(h.W - 330, h.H - 240))
		var dist := Vector2(g.x, g.z).distance_to(r["p"])
		h.draw_arc(sp, 17, 0, TAU, 24, Hud.GOLD, 3.0, true)
		h.text(sp + Vector2(0, -26), "%s  %d m" % ["Linha" if gun < 0.0 else ("Portão" if int(r["leg"]) == 0 else "Chegada"), int(dist)], 20, Hud.GOLD, "texto", 0, 4)
	var x := h.W * 0.5
	var nd := need(r)
	h.bar(Rect2(x - 330, h.H - 112, 310, 16), float(r["hike"]), Hud.TEAL if absf(nd - float(r["hike"])) < 0.16 else Hud.CORAL, Vector2(clampf(nd - 0.14, 0, 1), clampf(nd + 0.14, 0, 1)), Vector2(clampf(nd - 0.05, 0, 1), clampf(nd + 0.05, 0, 1)), "Peso para fora")
	h.bar(Rect2(x + 20, h.H - 112, 310, 16), float(r["E"]), Hud.TEAL if float(r["E"]) > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego  ·  %s nós" % Sport.num(float(r["v"]) * 1.94, 1))
	if float(r["auto"]) > 0.0 and float(r.get("rolled", 1.0)) < 0.5:
		var deg := absf(rad_to_deg(a))
		var cross := deg if float(r["jaibe"]) < 0.5 else 180.0 - deg
		var turned := signf(a) != float(r["from"])
		h.ring(clampf(1.0 - cross / 60.0, 0.0, 1.0) if not turned else 1.0, cross < 16.0 * ease_k(), "a", "Virada")
	if float(r["down"]) > 0.0:
		h.hint("Desvirando o barco", h.H - 50, 24)
	elif gun < 0.0:
		h.hint("{b} solta a vela e segura o barco  ·  {left}{right} leme  ·  cruze a linha no zero", h.H - 50, 23)
	else:
		h.hint("{left}{right} leme  ·  {a} vira de bordo  ·  {up}{down} peso para fora  ·  {b} bombeia", h.H - 50, 23)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0 or float(r["down"]) > 0.0:
		return
	_bt += dt
	var p: Vector2 = r["p"]
	var phi := wind_from(p)
	var a := float(r["a"])
	var deg := absf(rad_to_deg(a))
	var nd := need(r)
	Ctl.bot_dir.y = clampf((nd - float(r["hike"])) * 6.0, -1, 1) if absf(nd - float(r["hike"])) > 0.05 else 0.0
	if gun < 0.0:
		var vz := polar(float(Q["up"])) * float(Q["W"]) * cos(deg_to_rad(float(Q["up"])))
		Ctl.bot_btn["b"] = (-p.y - 0.8) / vz < -gun + 0.9
		if absf(rad_to_deg(wrapf(phi + signf(a) * deg_to_rad(float(Q["up"])) - float(r["hd"]), -PI, PI))) > 4.0:
			Ctl.bot_dir.x = -signf(wrapf(phi + signf(a) * deg_to_rad(float(Q["up"])) - float(r["hd"]), -PI, PI)) * 0.6
		return
	Ctl.bot_btn["b"] = float(r["E"]) > 0.6 or Ctl.held("b") and float(r["E"]) > 0.1
	if float(r["auto"]) > 0.0:
		var cross := deg if float(r["jaibe"]) < 0.5 else 180.0 - deg
		Ctl.bot_btn["a"] = cross < 9.0
		return
	var leg := int(r["leg"])
	var tgt := Vector2(0, D + 5.0) if leg == 0 else Vector2(0, -8.0)
	var br := atan2(tgt.x - p.x, tgt.y - p.y)
	var s := signf(a)
	var go := br
	if leg == 0:
		var up := deg_to_rad(float(Q["up"]))
		var b := wrapf(br - phi, -PI, PI)
		if absf(b) < up or signf(b) != s:
			if (s * b < -up + 0.03 or s * p.x > (48.0 if tipo == "bote" else 90.0) or s * phi > 0.10 and _bt > 14.0) and _bt > 3.0:
				Ctl.bot_btn["a"] = true
				_bt = 0.0
				return
			return
	else:
		var dn := PI - deg_to_rad(float(Q["down"]))
		var b := wrapf(br - phi - PI, -PI, PI)
		if absf(b) < dn:
			go = phi + PI + (-s) * dn
			if -s * b < -dn + 0.04 and _bt > 3.0:
				Ctl.bot_btn["a"] = true
				_bt = 0.0
				return
	var e := wrapf(go - float(r["hd"]), -PI, PI)
	if leg == 1 and deg < 70.0:
		e = s * absf(e)
	Ctl.bot_dir.x = clampf(-e * 3.0, -1, 1) if absf(e) > 0.03 else 0.0
