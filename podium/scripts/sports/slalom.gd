class_name SlalomRace
extends Sport
## Canoagem slalom (caiaque contra o relógio, com portas verdes e vermelhas) e caiaque cross (quatro juntos).
## A água manda: a corrente carrega, o remanso atrás dos blocos sobe o rio e gira o barco na linha de encontro.
## A direção aponta a proa (para cima = rio abaixo), {a} rema forte, {b} segura e freia.

const DROPS := [[18.0, 0.6, 0.42], [37.0, -1.2, 0.34], [57.0, 0.4, 0.46], [79.0, 1.2, 0.40], [103.0, -0.6, 0.46], [122.0, 1.0, 0.36], [135.0, -1.4, 0.40], [160.0, 0.2, 0.48]]
const BLOCKS := [[28.0, 1.0, 2.7], [47.0, -1.0, 2.3], [66.0, 1.0, 2.3], [84.0, -1.0, 2.7], [111.0, 1.0, 2.2], [138.0, 1.0, 2.7], [150.0, -1.0, 2.2]]
const DOORS := [[13.0, -0.9, 1], [22.0, 0.9, 1], [32.2, 3.95, -1], [43.0, -0.4, 1], [53.0, 1.4, 1], [63.0, -1.3, 1], [75.0, 1.2, 1], [88.2, -3.95, -1], [99.0, 0.6, 1], [109.0, -1.2, 1], [119.5, 1.2, 1], [130.0, -0.6, 1], [142.2, 3.95, -1], [154.5, 0.5, 1], [164.5, -1.1, 1], [173.0, 0.4, 1]]
const CROSS := [[34.0, -2.0, 1], [60.0, 2.0, 1], [88.4, -3.8, -1], [116.0, 1.6, 1], [142.4, 3.8, -1], [166.0, -0.6, 1]]
const END := 181.0
const LEAD := 0.6                  # quanto a linha boa antecipa (s)

var tipo := "slalom"
var rp: Rapids
var run: Array = []                # um por barco em cena
var field: Array = []              # índices das pessoas em cena
var heat := 0                      # 0 passam dois; 1 vale medalha
var gun := -1.0
var set_t := 0.0
var state := "prontos"
var K := 1.0
var way: Array = []                # pontos do caminho ideal: [s, x, sentido, porta]
var times: Array = []              # tempo e punição de cada rival (slalom)
var mark: MeshInstance3D
var fx: GPUParticles3D
var out_rows: Array = []


func _setup() -> void:
	tipo = str(ev["p"]["tipo"])
	K = float(ev["p"].get("escala", 1.0))
	Stage.sky(self, str(ev["p"].get("ceu", "dia")), 40.0)
	rp = Rapids.new()
	rp.build(self, [Vector3(0, 0, 0), Vector3(30, 0, 4), Vector3(62, 0, -7), Vector3(94, 0, 3), Vector3(120, 0, 26), Vector3(116, 0, 58), Vector3(88, 0, 74), Vector3(50, 0, 66), Vector3(22, 0, 76)], DROPS, BLOCKS)
	rp.surface()
	var rg := RandomNumberGenerator.new()
	rg.seed = 8
	rp.scenery(rg)
	rp.hang(DOORS if tipo == "slalom" else CROSS)
	_world(rg)
	for g: Dictionary in rp.gates:
		var s := float(g["s"])
		var x := float(g["x"])
		var i := rp.gates.find(g)
		if int(g["d"]) > 0:
			way.append([s - 2.6, x, 1, i])
			way.append([s + 0.7, x, 1, i])
		else:
			var sd := signf(x)
			way.append([s - 2.6, x - sd * 2.9, 1, i])
			way.append([s + 2.3, x - sd * 0.1, 0, i])
			way.append([s - 1.5, x, -1, i])
	way.append([END + 6.0, 0.0, 1, -1])
	if tipo == "slalom":
		field = [me]
	else:
		var o: Array = range(people.size())
		o.erase(me)
		for i in range(o.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var sw: Variant = o[i]
			o[i] = o[j]
			o[j] = sw
		field = [me] + o.slice(0, 3)
		if ev.has("fase"):
			heat = int(ev["fase"]["final"])
	for i in people.size():
		ath[i].visible = field.has(i)
		if tipo == "slalom" and i != me:
			ath[i].position = Vector3(0, -50, 0)
	_launch()
	if tipo == "slalom":
		var r: Array = ev["p"]["faixa"]
		for i in people.size():
			var tt := lerpf(float(r[0]), float(r[1]), clampf((power(i) - 0.35) / 0.65, 0, 1.05)) + rng.randfn(0.0, 1.1)
			var pn := 0
			for k in 3:
				if rng.randf() < 0.36 - 0.22 * power(i):
					pn += 2
			if rng.randf() < 0.03:
				pn += 50
			times.append([tt, pn])
	fx = Fx.burst(self, "agua", 26)
	var mk := Build.new()
	mk.color(Hud.GOLD, 0.4)
	for k in 2:
		var z := -0.35 + k * 0.42
		mk.quad(Vector3(0, 0, z + 0.5), Vector3(0.62, 0, z), Vector3(0.62, 0, z - 0.2), Vector3(0, 0, z + 0.26))
		mk.quad(Vector3(0, 0, z + 0.26), Vector3(-0.62, 0, z - 0.2), Vector3(-0.62, 0, z), Vector3(0, 0, z + 0.5))
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(Hud.GOLD, 0.9)
	mm.emission_enabled = true
	mm.emission = Hud.GOLD
	mm.emission_energy_multiplier = 0.5
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.no_depth_test = false
	mark = mk.node(mm, false)
	add_child(mark)
	hype_base = 0.35


func _world(rg: RandomNumberGenerator) -> void:
	Stage.ground(self, "mato", Vector2(1400, 1400), Vector3(60, -4.6, 35), {"col": Color("#4f6b34"), "col2": Color("#7d8748")})
	var hh := Node3D.new()
	add_child(hh)
	hh.position = Vector3(60, -9, 35)
	Stage.hills(hh, 520.0, 100.0, Color("#5f7f55"), 6, "serra")
	var t := rp.frame(END)
	t.origin.y = rp.level(END) + 0.9
	Venues.arch(self, t, "CHEGADA", Rapids.HW * 2.0 + 3.2, Hud.CORAL)
	# plataforma da largada
	var b := Build.new()
	var f := rp.frame(0.0)
	b.at(Transform3D(f.basis, rp.point(0.0, 0.0, 0.0)))
	b.color(Hud.NAVY, 0.6)
	b.box(Vector3(0, -0.4, -2.2), Vector3(12.6, 2.8, 2.4))
	b.color(Hud.CORAL, 0.6)
	b.box(Vector3(0, 1.05, -1.0), Vector3(12.6, 0.12, 0.1))
	b.at(Transform3D.IDENTITY)
	add_child(b.node())
	var pts: Array = []
	for i in 260:
		var q := Vector3(rg.randf_range(-90, 210), -4.6, rg.randf_range(-110, 180))
		var np := rp.c.get_closest_point(q)
		if Vector2(np.x - q.x, np.z - q.z).length() < 23.0:
			continue
		pts.append(q)
	Stage.trees(self, pts, "arvore", 6)
	Stage.skyline(self, Vector3(60, -4, -260), 420, 34, 8)
	Stage.stand(self, Vector3(38, -3.4, 96), Vector3(74, -3.4, 90), 11, {"base": 1.4, "seed": 3})


func _launch() -> void:
	for q: Dictionary in run:
		(q["n"] as Node3D).queue_free()
	var old := run
	run = []
	for k in field.size():
		var i: int = field[k]
		var a := ath[i]
		var n := Node3D.new()
		add_child(n)
		a.get_parent().remove_child(a)
		n.add_child(a)
		a.visible = true
		a.transform = Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0))
		var c := Person.col(people[i]["pais"], 0)
		var c2 := Person.col(people[i]["pais"], 1)
		n.add_child(Barcos.caiaque(c, c2, people[i]["pais"], true))
		var pad := Gear.paddle()
		n.add_child(pad)
		if not a.has_meta("canoa"):
			a.set_meta("canoa", true)
			Gear.helmet(a, "skate", c2 if c2.get_luminance() > 0.2 else Color.WHITE)
			Gear.vest(a, c if c.get_luminance() < 0.8 else c2)
		run.append({"i": i, "n": n, "pad": pad, "s": 2.4 if tipo == "slalom" else 1.6, "x": 0.0 if tipo == "slalom" else (k - 1.5) * 2.3, "vs": 0.0, "vx": 0.0, "psi": 0.0, "w": 0.0, "ph": rng.randf(), "eff": 0.0, "E": 1.0, "wp": 0, "gate": 0,
			"pen": 0, "miss": 0, "touch": {}, "done": -1.0, "k": 1.0 if i == me else 0.875 + 0.11 * clampf((power(i) - 0.35) / 0.65, 0, 1.05), "roll": 0.0, "wt": 0.0, "err": rng.randf() * TAU, "lost": false, "steer": 0.0, "hit": 0.0})
		_place(run[-1], 0.0)
	if not old.is_empty():
		for i in people.size():
			if not field.has(i):
				ath[i].visible = false


# ------------------------------------------------------------------ física do barco

## want: vetor (rio abaixo, direita) com o rumo desejado e o esforço no tamanho.
func _move(r: Dictionary, want: Vector2, hard: bool, brake: bool, dt: float) -> void:
	var s := float(r["s"])
	var x := float(r["x"])
	var psi := float(r["psi"])
	var ax := Vector2(cos(psi), sin(psi))
	var nm := Vector2(-ax.y, ax.x)
	var bow := rp.flow(s + ax.x * 1.3, clampf(x + ax.y * 1.3, -5.4, 5.4))
	var stern := rp.flow(s - ax.x * 1.3, clampf(x - ax.y * 1.3, -5.4, 5.4))
	var mid := rp.flow(s, x)
	var fl := (bow + stern + mid * 2.0) * 0.25
	var eff := minf(want.length(), 1.0)
	var e := wrapf(atan2(want.y, want.x) - psi, -PI, PI) if eff > 0.1 else 0.0
	r["steer"] = clampf(e, -1.0, 1.0)
	# remada de volta gira; a diferença de corrente entre proa e popa também
	var tq := clampf(e * 9.0, -9.5, 9.5) * (0.55 + 0.45 * eff) if eff > 0.1 else 0.0
	var stroke := athlete_plan(int(r["i"]))
	tq *= 1.0 - 0.19 * stroke
	tq += (bow.dot(nm) - stern.dot(nm)) * 0.85
	r["w"] = float(r["w"]) + (tq - 3.6 * float(r["w"])) * dt
	r["psi"] = wrapf(psi + float(r["w"]) * dt, -PI, PI)
	var v := Vector2(float(r["vs"]), float(r["vx"]))
	var u := v - fl
	var ul := u.dot(ax)
	var un := u.dot(nm)
	var push := 0.0
	if eff > 0.1:
		var al := clampf(cos(e) * 1.25 - 0.1, 0.0, 1.0)
		push = (2.7 + 0.27 * stroke) * eff * al * float(r["k"])
		if hard and float(r["E"]) > 0.03:
			push *= 1.42
			r["E"] = maxf(0.0, float(r["E"]) - dt * 0.13)
	if not hard or eff <= 0.1:
		r["E"] = minf(1.0, float(r["E"]) + dt * 0.045)
	if brake:
		push = -2.3
	r["eff"] = lerpf(float(r["eff"]), clampf(absf(push) / 3.0 + absf(tq) * 0.05, 0.0, 1.3), 1.0 - exp(-dt * 5.0))
	ul += (push - 0.55 * ul - 0.13 * ul * absf(ul)) * dt
	un += -2.7 * un * dt
	v = fl + ax * ul + nm * un
	# descer a onda acelera, subir segura
	var gs := (rp.h(s + 0.6, x) - rp.h(s - 0.6, x)) / 1.2 + 0.03
	v.x -= clampf(gs, -0.5, 0.5) * 1.6 * dt
	s += v.x * dt
	x += v.y * dt
	# muros e blocos
	var lim := Rapids.HW - 0.32 - 0.9 * absf(sin(float(r["psi"])))
	if absf(x) > lim:
		if absf(v.y) > 1.0 and float(r["hit"]) <= 0.0:
			_bump(r, absf(v.y))
		x = signf(x) * lim
		v.y *= -0.25
	for b: Array in rp.blocks:
		var ds := s - float(b[0])
		var edge := Rapids.HW - float(b[2]) - 0.35
		if absf(ds) < 1.35 and x * float(b[1]) > edge:
			var pen_x := x * float(b[1]) - edge
			var pen_s := 1.35 - absf(ds)
			if float(r["hit"]) <= 0.0 and v.length() > 1.2:
				_bump(r, v.length())
			if pen_x < pen_s:
				x = float(b[1]) * edge
				v.y = -float(b[1]) * absf(v.y) * 0.3
			else:
				s = float(b[0]) + (1.35 if ds > 0.0 else -1.35)
				v.x = signf(ds) * absf(v.x) * 0.25
	r["hit"] = maxf(0.0, float(r["hit"]) - dt)
	r["s"] = clampf(s, 0.4, rp.L - 3.0)
	r["x"] = x
	r["vs"] = v.x
	r["vx"] = v.y
	r["roll"] = lerpf(float(r["roll"]), clampf(float(r["w"]) * 0.16 + un * 0.05, -0.5, 0.5), 1.0 - exp(-dt * 6.0))


func _bump(r: Dictionary, k: float) -> void:
	r["hit"] = 0.7
	if int(r["i"]) == me:
		cam.shake = clampf(0.1 + k * 0.09, 0.0, 0.5)
		Sfx.play("skate_bate", clampf(0.3 + k * 0.12, 0, 1), 0.7)
		Ctl.rumble(0.3, 0.3, 0.2)


## Caminho ideal: devolve o rumo que leva ao próximo ponto já contando com a corrente.
func _guide(r: Dictionary) -> Vector2:
	var s := float(r["s"])
	var x := float(r["x"])
	while int(r["wp"]) < way.size() - 1:
		var q: Array = way[r["wp"]]
		var near := Vector2(float(q[0]) - s, float(q[1]) - x).length() < (0.75 if int(q[2]) != 0 else 1.0)
		var past := int(q[2]) == 1 and s > float(q[0]) or int(q[2]) == -1 and s < float(q[0]) or int(q[2]) != 1 and s > float(q[0]) + 7.5
		if not near and not past:
			break
		r["wp"] = int(r["wp"]) + 1
	var w: Array = way[r["wp"]]
	var d := Vector2(float(w[0]) - s, float(w[1]) - x)
	var f := rp.flow(s, x)
	var v := Vector2(float(r["vs"]), float(r["vx"]))
	var vd := d.normalized() * 2.6
	if int(w[2]) == 1:
		# descendo: segue uma curva suave entre as portas, antecipando meio segundo
		if int(r.get("wpf", -1)) != int(r["wp"]):
			r["wpf"] = int(r["wp"])
			var q: Array = way[maxi(int(r["wp"]) - 1, 0)]
			r["from"] = Vector2(float(q[0]), float(q[1])) if int(r["wp"]) > 0 and int(q[2]) == 1 else Vector2(s, x)
		var a: Vector2 = r["from"]
		var sa := s + maxf(v.x, 0.5) * LEAD
		var span := maxf(float(w[0]) - a.x, 0.5)
		var u := clampf((sa - a.x) / span, 0.0, 1.0)
		var tx := lerpf(a.y, float(w[1]), u * u * (3.0 - 2.0 * u))
		var sl := (float(w[1]) - a.y) * 6.0 * u * (1.0 - u) / span
		vd.x = clampf(4.6 - 2.2 * absf(sl) - 1.1 * absf(tx - x), 1.4, 4.6)
		vd.y = clampf(sl * maxf(v.x, 0.8) + (tx - x) * 1.5, -2.8, 2.8)
	# corrige a velocidade que já tem e segura a deriva da corrente
	var go := (vd - v) * 1.7 + (vd - f) * 0.7
	return go.normalized() * clampf(go.length() / 2.2, 0.25, 1.0)


# ------------------------------------------------------------------ portas

func _doors(r: Dictionary, s0: float, x0: float) -> void:
	var s := float(r["s"])
	var x := float(r["x"])
	var mine := int(r["i"]) == me
	for gi in rp.gates.size():
		var g: Dictionary = rp.gates[gi]
		var gs := float(g["s"])
		if absf(s - gs) > 3.0:
			continue
		var gx := float(g["x"])
		# varas: distância até o casco e o corpo
		var t: Dictionary = r["touch"]
		if gi >= int(r["gate"]):
			for k in 2:
				var px := gx + (-Rapids.HALF if k == 0 else Rapids.HALF)
				var rel := Vector2(gs - s, px - x)
				var ax := Vector2(cos(float(r["psi"])), sin(float(r["psi"])))
				var al := clampf(rel.dot(ax), -0.32, 0.42)
				var dd := (rel - ax * al).length()
				if dd < 0.27:
					if absf(float(g["sv"][k])) < 0.4:
						g["sv"][k] = clampf(float(r["vs"]) * 0.8, -2.6, 2.6)
						if mine:
							Sfx.play("trave", 0.35, 1.5)
					if not t.has(gi):
						t[gi] = true
						if tipo == "slalom":
							r["pen"] = int(r["pen"]) + 2
							if mine:
								hud.pop("TOQUE NA VARA  +2 s", Hud.CORAL, Vector2(-1, -1), 0.9)
		if gi == int(r["gate"]) and (s0 - gs) * (s - gs) <= 0.0 and s0 != s:
			var u := (gs - s0) / (s - s0)
			var xx := lerpf(x0, x, u)
			if signf(s - s0) == float(g["d"]) and absf(xx - gx) < Rapids.HALF + 0.04:
				r["gate"] = gi + 1
				if mine:
					g["ok"] = 1
					if not t.has(gi):
						hud.pop("PORTA LIMPA" if tipo == "slalom" else "PORTA %d" % (gi + 1), Hud.TEAL, Vector2(-1, -1), 0.75)
						Sfx.play("ok", 0.5)
					if int(g["d"]) < 0:
						cheer(0.65)
	# passou direto: perde a porta quando já não dá para voltar
	while int(r["gate"]) < rp.gates.size() and s > float(rp.gates[r["gate"]]["s"]) + 11.0:
		r["gate"] = int(r["gate"]) + 1
		r["miss"] = int(r["miss"]) + 1
		if tipo == "slalom":
			r["pen"] = int(r["pen"]) + 50
		else:
			r["lost"] = true
		if mine:
			hud.pop("PORTA PERDIDA" + ("  +50 s" if tipo == "slalom" else ": vai para o fim da fila"), Hud.CORAL)
			Sfx.aww(0.6)


# ------------------------------------------------------------------ prova

func _intro_cam(u: float) -> void:
	var p := rp.point(lerpf(20, 9.0, u), lerpf(2.5, 1.0, u), rp.level(8.0) + lerpf(7.0, 2.2, u))
	cam.to(p, rp.point(2.4, 0.0, rp.level(2.0) + 0.7), 46, 2.6)


func _play() -> void:
	set_t = 2.2
	state = "prontos"
	gun = -1.0
	if tipo == "cross":
		hud.say(fase_txt("SEMIFINAL" if heat == 0 else "FINAL"), "Passam os dois primeiros" if heat == 0 else "Vale medalha", Hud.GOLD, 1.7)
	else:
		hud.say(fase_txt("DESCIDA ÚNICA"), "Verde desce, vermelha sobe. Toque +2 s, porta perdida +50 s", Hud.GOLD, 2.0)


func _tick(dt: float) -> void:
	rp.swing(dt)
	if state == "prontos":
		var was := set_t
		set_t -= dt
		for k: float in [1.6, 1.1, 0.6]:
			if was > k and set_t <= k:
				Sfx.play("bipe")
		if set_t <= 0.0:
			state = "prova"
			gun = 0.0
			Sfx.play("buzina", 0.7)
	else:
		gun += dt
		for r: Dictionary in run:
			var s0 := float(r["s"])
			var x0 := float(r["x"])
			var want := Vector2.ZERO
			var hard := false
			var brake := false
			var i := int(r["i"])
			if float(r["done"]) > 0.0:
				want = Vector2(0.3, -x0 * 0.1)
				brake = float(r["vs"]) > 1.0
			elif i == me:
				want = Vector2(-Ctl.dir.y, Ctl.dir.x)
				var help := _guide(r)
				if want.length() < 0.15:
					want = help * byd(0.45, 0.2, 0.0)
				else:
					# a mão do treinador: puxa um pouco para a linha boa
					var turn := wrapf(help.angle() - want.angle(), -PI, PI)
					if absf(turn) < 0.9:
						want = want.rotated(turn * byd(0.6, 0.35, 0.0))
				hard = Ctl.held("a")
				brake = Ctl.held("b")
			else:
				want = _guide(r).rotated(0.22 * sin(gun * 0.9 + float(r["err"])) * (1.25 - power(i)))
				hard = float(r["E"]) > 0.35 or s0 > END - 30.0
				if s0 < 6.0 and gun < 0.12 + 0.25 * (1.0 - power(i)):
					want = Vector2.ZERO
			_move(r, want, hard, brake, dt)
			_doors(r, s0, x0)
			if float(r["done"]) < 0.0 and float(r["s"]) >= END:
				r["done"] = gun
				_crossed(r)
		_contact(dt)
	var hulls: Array = []
	for r: Dictionary in run:
		_place(r, dt)
		if draw_anim:
			var fl := rp.flow(float(r["s"]), float(r["x"]))
			hulls.append([r["s"], r["x"], r["psi"], Vector2(float(r["vs"]) - fl.x, float(r["vx"]) - fl.y)])
	if draw_anim:
		rp.boats(hulls)
	var m: Dictionary = run[0]
	_mark(m)
	Sfx.loop("corredeira", 0.30, 0.95 + 0.05 * absf(float(m["vs"])))
	hype_base = 0.4 + 0.4 * smoothstep(END * 0.55, END, float(m["s"]))
	_cams()
	if float(m["done"]) > 0.0 and gun > float(m["done"]) + 3.4 or gun > 170.0:
		_over()


func _contact(_dt: float) -> void:
	for a in run.size():
		for b in range(a + 1, run.size()):
			var p: Dictionary = run[a]
			var q: Dictionary = run[b]
			var d := Vector2(float(q["s"]) - float(p["s"]), float(q["x"]) - float(p["x"]))
			var L := d.length()
			if L < 1.5 and L > 0.01:
				var k := (1.5 - L) * 0.5
				var n := d / L
				p["s"] = float(p["s"]) - n.x * k
				p["x"] = float(p["x"]) - n.y * k
				q["s"] = float(q["s"]) + n.x * k
				q["x"] = float(q["x"]) + n.y * k
				var rv := (Vector2(float(q["vs"]), float(q["vx"])) - Vector2(float(p["vs"]), float(p["vx"]))).dot(n)
				if rv < -0.6:
					p["vs"] = float(p["vs"]) + n.x * rv * 0.5
					p["vx"] = float(p["vx"]) + n.y * rv * 0.5
					q["vs"] = float(q["vs"]) - n.x * rv * 0.5
					q["vx"] = float(q["vx"]) - n.y * rv * 0.5
					if a == 0 and float(p["hit"]) <= 0.0:
						_bump(p, -rv)


func _total(r: Dictionary) -> float:
	return (float(r["done"]) if float(r["done"]) > 0.0 else gun) * K + int(r["pen"])


## A bordo, cada um reage ao que fez: no slalom conta a colocação com as punições; no cross, quem passa adiante festeja.
func _nota_fim(r: Dictionary) -> void:
	r["fim_t"] = 0.0
	if tipo == "slalom":
		var na_frente := 0
		for i in people.size():
			na_frente += int(i != me and float(times[i][0]) + int(times[i][1]) < _total(r))
		r["nota"] = 1.0 if na_frente == 0 else (0.5 if na_frente <= 2 else -0.5)
	else:
		var pos := _order().find(run.find(r))
		r["nota"] = -0.8 if r["lost"] else (1.0 if pos == 0 else (0.5 if pos == 1 else -0.5))


## O resultado saiu, a água não parou: os caiaques seguem no remanso da chegada.
func _after(dt: float) -> void:
	super._after(dt)
	if not draw_anim:
		return
	gun += dt
	rp.swing(dt)
	for r: Dictionary in run:
		if not is_instance_valid(r["n"]) or not is_instance_valid(ath[int(r["i"])]):
			continue
		var fim := float(r["done"]) > 0.0 or float(r["s"]) >= END
		_move(r, Vector2(0.3, -float(r["x"]) * 0.1) if fim else _guide(r), false, fim and float(r["vs"]) > 1.0, dt)
		if not r.has("fim_t") and float(r["s"]) >= END:
			_nota_fim(r)
		_place(r, dt)


func _crossed(r: Dictionary) -> void:
	_nota_fim(r)
	if int(r["i"]) != me:
		return
	if tipo == "slalom":
		var tt := _total(r)
		var pos := 1
		for i in people.size():
			if i != me and float(times[i][0]) + int(times[i][1]) < tt:
				pos += 1
		hud.say("%dº LUGAR" % pos, "%s  ·  %s" % [Sport.fmt_time(tt), "sem punição" if int(r["pen"]) == 0 else "punição +%d s" % int(r["pen"])], Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)
		cheer(1.0 if pos <= 3 else 0.7)
		Sfx.play("buzina", 0.5)
	else:
		var pos := _order().find(0) + 1
		hud.say("%dº LUGAR" % pos if not r["lost"] else "PORTA PERDIDA", "", Hud.GOLD if pos <= 2 else Hud.WHITE, 2.4)
		cheer(1.0 if pos == 1 else 0.6)


## Ordem no cross: quem perdeu porta vai para trás.
func _order() -> Array:
	var o: Array = range(run.size())
	o.sort_custom(func(a: int, b: int) -> bool:
		var p: Dictionary = run[a]
		var q: Dictionary = run[b]
		if bool(p["lost"]) != bool(q["lost"]):
			return not bool(p["lost"])
		var da := float(p["done"])
		var db := float(q["done"])
		if da > 0.0 or db > 0.0:
			return da > 0.0 and (db < 0.0 or da < db)
		return _prog(p) > _prog(q))
	return o


func _prog(r: Dictionary) -> float:
	var g := int(r["gate"])
	var up := g < rp.gates.size() and int(rp.gates[g]["d"]) < 0 and float(r["s"]) > float(rp.gates[g]["s"])
	return float(rp.gates[g]["s"]) - (float(r["s"]) - float(rp.gates[g]["s"])) * 0.3 if up else float(r["s"])


func _over() -> void:
	if state == "fim":
		return
	state = "fim"
	Sfx.stop_loops()
	if tipo == "slalom":
		var rows := _table(true)
		finish(rows, 1.2)
		return
	var o := _order()
	var ids: Array = []
	for k: int in o:
		ids.append(field[k])
	if ev.has("fase"):
		_send(ids)
		return
	if heat == 0:
		var rest: Array = []
		for i in people.size():
			if not field.has(i):
				rest.append(i)
		rest.sort_custom(func(a: int, b: int) -> bool: return power(a) + fposmod(a * 0.37, 0.2) > power(b) + fposmod(b * 0.37, 0.2))
		if ids.find(me) < 2:
			out_rows = [ids[2], rest[2], ids[3], rest[3]]
			var other: int = ids[0] if ids[0] != me else ids[1]
			field = [me, other, rest[0], rest[1]]
			heat = 1
			for g: Dictionary in rp.gates:
				g["ok"] = 0
			_launch()
			_intro_cam(1.0)
			_play()
			return
		var fin: Array = [ids[0], rest[0], ids[1], rest[1]]
		var low: Array = [ids[2], rest[2], ids[3], rest[3]]
		_send(fin + low)
		return
	_send(ids + out_rows)


func _send(ids: Array) -> void:
	var rows: Array = []
	for k in ids.size():
		rows.append({"p": people[ids[k]], "valor": float(k + 1), "txt": ["Ouro", "Prata", "Bronze"][k] if k < 3 and not (ev.has("fase") and not ev["fase"]["final"]) else "%dº" % (k + 1)})
	finish(rows, 1.2)


func _table(final := false) -> Array:
	var rows: Array = []
	for i in people.size():
		if i == me:
			if final or float(run[0]["done"]) > 0.0:
				rows.append({"p": people[i], "valor": _total(run[0]) + (0.0 if float(run[0]["done"]) > 0.0 else 200.0), "txt": Sport.fmt_time(_total(run[0])) + ("" if int(run[0]["pen"]) == 0 else " (%d)" % int(run[0]["pen"]))})
		else:
			var tt := float(times[i][0]) + int(times[i][1])
			rows.append({"p": people[i], "valor": tt, "txt": Sport.fmt_time(tt) + ("" if int(times[i][1]) == 0 else " (%d)" % int(times[i][1]))})
	rows = Sport.rank(rows, true)
	if not final and float(run[0]["done"]) < 0.0:
		rows.append({"p": people[me], "valor": 0.0, "txt": "descendo", "pos": "-"})
	return rows


# ------------------------------------------------------------------ corpo, câmera e placar

func _place(r: Dictionary, dt: float) -> void:
	r["ph"] = float(r["ph"]) + dt * (0.25 + 1.05 * float(r["eff"]))
	if not draw_anim:
		return
	var s := float(r["s"])
	var x := float(r["x"])
	var psi := float(r["psi"])
	var ax := Vector2(cos(psi), sin(psi))
	var y0 := rp.h(s + ax.x * 1.1, clampf(x + ax.y * 1.1, -5.4, 5.4))
	var y1 := rp.h(s - ax.x * 1.1, clampf(x - ax.y * 1.1, -5.4, 5.4))
	var l0 := rp.h(s - ax.y * 0.45, clampf(x + ax.x * 0.45, -5.4, 5.4))
	var l1 := rp.h(s + ax.y * 0.45, clampf(x - ax.x * 0.45, -5.4, 5.4))
	var f := rp.dir(s, psi)
	var bob := 0.03 * sin(gun * 4.3 + s) * (0.3 + rp.foam(s, x))
	var pit := atan2(y0 - y1, 2.2)
	r["pit"] = lerpf(float(r.get("pit", pit)), pit, 1.0 - exp(-dt * 9.0))
	r["yy"] = lerpf(float(r.get("yy", (y0 + y1) * 0.5)), (y0 + y1) * 0.5, 1.0 - exp(-dt * 13.0)) if dt > 0.0 else (y0 + y1) * 0.5
	var lat := atan2(l0 - l1, 0.9)
	var n: Node3D = r["n"]
	n.transform = Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)) * Basis(Vector3.RIGHT, -float(r["pit"])) * Basis(Vector3.BACK, -float(r["roll"]) - lat * 0.5), rp.point(s, x, float(r["yy"]) - 0.10 + bob))
	var a := ath[int(r["i"])]
	var ph := float(r["ph"])
	var rig := Moves.caiaque(a, ph, clampf(0.55 + float(r["eff"]) * 0.6, 0.4, 1.1))
	# inclina o tronco para dentro da curva e para a frente quando a proa sobe
	if r.has("fim_t"):
		r["fim_t"] = float(r["fim_t"]) + dt
		rig = Moves.fim_barco(a, float(r["fim_t"]), float(r["nota"]), true)
		a.grip = [0.9, 0.9]
	# pernas esticadas por baixo do convés, joelhos apoiados na borda da cabine
	for sg: float in [1.0, -1.0]:
		var l := "l" if sg > 0.0 else "r"
		rig["f" + l] = Vector3(sg * 0.13, 0.12, 0.86 * a.hip_h / 0.95)
		rig["f" + l + "p"] = Vector3(sg * 0.7, 1, 0)
	rig["rot"] = (rig["rot"] as Vector3) + Vector3(float(r["pit"]) * 40.0, 0, float(r["roll"]) * 26.0)
	a.set_rig(rig, 0.2)
	(r["pad"] as Node3D).transform = Moves.lugar_do_remo(a, rig)
	if int(r["i"]) == me and state == "prova" and dt > 0.0:
		var half := floorf(ph * 2.0)
		if half != float(r.get("half", 0.0)):
			r["half"] = half
			Sfx.play("remada", 0.30 + 0.3 * float(r["eff"]), rng.randf_range(0.95, 1.1))
			var sd := 1.0 if int(half) % 2 == 0 else -1.0
			Fx.at(fx, n.global_transform * Vector3(sd * 0.8, 0.12, 0.45))
		if pit < -0.22 and float(r.get("spl", 0.0)) < gun:
			r["spl"] = gun + 0.9
			Fx.at(fx, n.global_transform * Vector3(0, 0.25, 1.5), f + Vector3.UP)
			Sfx.play("bracada", 0.4, 0.9)


## Seta dourada na água mostrando o próximo ponto da linha boa.
func _mark(r: Dictionary) -> void:
	mark.visible = state == "prova" and float(r["done"]) < 0.0 and int(r["wp"]) < way.size() - 1
	if not mark.visible or not draw_anim:
		return
	if int(r["wp"]) < way.size() and int(way[r["wp"]][3]) >= 0 and int(way[r["wp"]][3]) < int(r["gate"]):
		while int(r["wp"]) < way.size() - 1 and int(way[r["wp"]][3]) < int(r["gate"]):
			r["wp"] = int(r["wp"]) + 1
	var w: Array = way[r["wp"]]
	var s := float(w[0])
	var x := float(w[1])
	var nx: Array = way[mini(int(r["wp"]) + 1, way.size() - 1)]
	var psi := atan2(float(nx[1]) - x, float(nx[0]) - s)
	if int(w[2]) == -1:
		psi = PI
	var f := rp.dir(s, psi)
	mark.transform = Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), rp.point(s, x, rp.h(s, x) + 0.34 + 0.05 * sin(gun * 5.0)))


func _cams() -> void:
	var r: Dictionary = run[0]
	var s := float(r["s"])
	var x := float(r["x"])
	var y := rp.level(s)
	if state == "prontos":
		cam.to(rp.point(7.2, 1.6, y + 1.9), rp.point(2.4, 0.0, y + 0.6), 44, 3.0)
		return
	if float(r["done"]) > 0.0:
		cam.to(rp.point(s + 5.5, x * 0.5 - 1.6, y + 1.9), rp.point(s, x, y + 0.7), 42, 2.0)
		return
	# rio acima do barco, olhando para baixo: a direção do controle é sempre a da tela
	var bs := maxf(-3.0, s - 5.6)
	var p := rp.point(maxf(0.0, bs), x * 0.72, maxf(rp.level(maxf(0.0, bs)), y) + 3.5)
	if bs < 0.0:
		p += rp.frame(0.0).basis.z * bs
	cam.to(p, rp.point(s + 3.6, x * 0.80, y + 0.15), 54, 5.0)


func _chase() -> Array:
	if phase == "intro" or run.is_empty():
		return []
	var r: Dictionary = run[0]
	var f := rp.dir(float(r["s"]), 0.0)
	return [(r["n"] as Node3D).global_position, atan2(f.x, f.z), 3.6, 2.0]


func _hud(h: Hud) -> void:
	if phase == "intro" or run.is_empty():
		return
	var r: Dictionary = run[0]
	if tipo == "slalom":
		h.board(str(ev["prova"]), _table())
		h.clock(Sport.fmt_time(maxf(0.0, gun if float(r["done"]) < 0.0 else float(r["done"])) * K, 1), "Punição +%d s" % int(r["pen"]))
	else:
		var rows: Array = []
		var o := _order()
		for k: int in o:
			var q: Dictionary = run[k]
			var g := _prog(run[o[0]]) - _prog(q)
			rows.append({"p": people[field[k]], "valor": 0.0, "txt": "porta perdida" if q["lost"] else (Sport.fmt_time(float(q["done"]) * K) if float(q["done"]) > 0.0 else ("+%d m" % int(g) if g > 1.0 else ""))})
		h.board(fase_txt("Semifinal" if heat == 0 else "Final"), rows)
		h.clock(Sport.fmt_time(maxf(0.0, gun if float(r["done"]) < 0.0 else float(r["done"])) * K, 1), "Passam 2" if heat == 0 else "")
	if phase != "play" or float(r["done"]) > 0.0:
		return
	var gi := int(r["gate"])
	if gi < rp.gates.size():
		var g: Dictionary = rp.gates[gi]
		var up := int(g["d"]) < 0
		h.slab(Rect2(h.W * 0.5 - 190, 34, 380, 52), Color("#c8302c") if up else Color("#1c8f4e"), 12)
		h.text(Vector2(h.W * 0.5, 60), "Porta %d de %d  ·  %s" % [gi + 1, rp.gates.size(), "SUBINDO" if up else "descendo"], 28, Hud.WHITE, "destaque")
		var gp := rp.point(float(g["s"]), float(g["x"]), rp.level(float(g["s"])) + 2.2)
		if not cam.is_position_behind(gp):
			var sp := cam.unproject_position(gp) * (Vector2(h.W, h.H) / h.get_viewport_rect().size)
			h.draw_arc(sp, 20 + 4.0 * sin(gun * 6.0), 0, TAU, 28, Hud.GOLD, 4.0, true)
	h.bar(Rect2(h.W * 0.5 - 150, h.H - 112, 300, 16), float(r["E"]), Hud.TEAL if float(r["E"]) > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Energia")
	h.hint("{up}{down}{left}{right} aponta a proa  ·  {a} rema forte  ·  {b} freia  ·  siga a seta dourada", h.H - 50, 23)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or run.is_empty() or float(run[0]["done"]) > 0.0:
		return
	var w := _guide(run[0])
	Ctl.bot_dir = Vector2(w.y, -w.x)
	Ctl.bot_btn["a"] = float(run[0]["E"]) > 0.4 or Ctl.held("a") and float(run[0]["E"]) > 0.08
