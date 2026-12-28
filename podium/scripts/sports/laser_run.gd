class_name LaserRun
extends Sport
## Corrida com tiro a laser, a etapa que fecha o pentatlo moderno. A largada é escalonada pelos pontos
## das outras etapas: quem cruza a chegada primeiro vence. A cada volta, cinco acertos no estande.
## p.atraso: segundos de espera de cada atleta na largada (na ordem de people).

const H := 11.0                    # meia reta
const R := 8.5                     # raio das curvas (eixo da pista)
const LEAD := 20.0                 # da largada ao estande
const STOPS := 4
const FIRE_Z := 4.6
const TARGET_Z := -5.4

var lap := 4.0 * H + TAU * R
var total := 0.0
var run: Array = []
var gun := 0.0
var state := "largada"
var gun_node: Node3D
var lamps: Array = []              # por raia: 5 materiais
var aim := Vector2.ZERO
var aim_t := 0.0
var lock := 0.0
var flash := 0.0
var order: Array = []


func _setup() -> void:
	intro_len = 5.5
	hype_base = 0.3
	total = LEAD + STOPS * lap
	Stage.sky(self, str(ev["p"].get("ceu", "tarde")), 35.0)
	Stage.ground(self, "grama", Vector2(124, 92), Vector3(0, -0.02, 4))
	Stage.hills(self, 420, 60, Color("#5f7a48"), 3, "parque")
	Entorno.campo(self, Rect2(-62, -42, 124, 92), {"sd": 5, "vila": Vector3(-76, 0, 20)})
	# pista oval de saibro em volta do estande de tiro
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 64:
		var u := lap * i / 64.0
		var o := _track(u, 2.0)
		var n := _track(u, -2.0)
		outer.append(Vector2(o.x, o.z))
		inner.append(Vector2(n.x, n.z))
	Stage.patch(self, "terra", outer, 0.0)
	Stage.patch(self, "grama", inner, 0.006)
	Stage.stand(self, Vector3(-26, 0, 17.5), Vector3(26, 0, 17.5), 12)
	Stage.stand(self, Vector3(27, 0, -17.5), Vector3(-27, 0, -17.5), 8, {"seed": 4})
	Stage.boards(self, Vector3(22, 0, 12.6), Vector3(-22, 0, 12.6), 0.9, 0)
	var tr: Array = []
	for i in 22:
		tr.append(Vector3(-40.0 + (i % 2) * 80.0 + sin(i * 1.7) * 4.0, 0, -30.0 + i * 3.0))
	Stage.trees(self, tr, "arvore", 3)
	var b := Build.new()
	# estande: mesa comprida, divisórias e os alvos de cinco luzes a dez metros
	b.color(Color("#e8e2d2"), 0.7)
	b.box(Vector3(0, 0.45, FIRE_Z - 0.75), Vector3(13.2, 0.9, 0.5))
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 0.92, FIRE_Z - 0.75), Vector3(13.4, 0.04, 0.6))
	b.box(Vector3(0, 1.0, TARGET_Z - 0.5), Vector3(13.4, 2.0, 0.12))
	for i in people.size():
		var x := _lane_x(i)
		b.color(Color("#f4f4f0"), 0.6)
		b.box(Vector3(x - 0.75, 0.75, FIRE_Z - 0.75), Vector3(0.04, 1.5, 1.2))
		b.color(Color("#15171c"), 0.5)
		b.box(Vector3(x, 1.45, TARGET_Z), Vector3(0.62, 0.42, 0.08))
		b.box(Vector3(x, 0.62, TARGET_Z), Vector3(0.06, 1.24, 0.06))
		b.color(Color("#f4f4f0"), 0.6)
		b.cyl(Vector3(x, 1.52, TARGET_Z + 0.045), Vector3(x, 1.52, TARGET_Z + 0.05), 0.085, 20)
		b.color(Color("#101114"), 0.6)
		b.cyl(Vector3(x, 1.52, TARGET_Z + 0.05), Vector3(x, 1.52, TARGET_Z + 0.055), 0.03, 16)
		Stage.label(self, str(i + 1), Vector3(x, 2.25, TARGET_Z - 0.42), 0.5, Color.WHITE, Vector3.ZERO)
		var row: Array = []
		for k in 5:
			var m := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.032
			sm.height = 0.064
			m.mesh = sm
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color("#3a0d0d")
			mt.emission_enabled = true
			mt.emission = Color("#ff3020")
			mt.emission_energy_multiplier = 0.6
			m.material_override = mt
			m.position = Vector3(x - 0.2 + k * 0.1, 1.33, TARGET_Z + 0.06)
			add_child(m)
			row.append(mt)
		lamps.append(row)
	# pórtico de chegada sobre a reta
	var g := _track(0.0, 0.0)
	for sz: float in [-2.3, 2.3]:
		b.color(Stage.CORAL, 0.6)
		b.box(Vector3(g.x, 1.7, g.z + sz), Vector3(0.16, 3.4, 0.16))
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(g.x, 3.3, g.z), Vector3(0.3, 0.6, 4.8))
	add_child(b.node())
	Stage.label(self, "CHEGADA", Vector3(g.x - 0.16, 3.3, g.z), 0.42, Color.WHITE, Vector3(0, -90, 0))
	Stage.lines(self, [["l", g.x, g.z - 2.0, g.x, g.z + 2.0], ["l", g.x - LEAD, g.z - 2.0, g.x - LEAD, g.z + 2.0]], 0.08, Color.WHITE, 0.012)
	gun_node = Gear.gun("pistola")
	A().add_child(gun_node)
	gun_node.visible = false
	var late: Array = ev["p"].get("atraso", [])
	for i in people.size():
		var w := float(late[i]) if i < late.size() else 0.6 * i
		var r := {"s": 0.0, "v": 0.0, "E": 1.0, "eff": 0.55, "st": "wait", "wait": w, "off": -1.2 + 2.4 * ((i * 3) % people.size()) / maxf(1.0, people.size() - 1.0), "stops": 0, "hits": 0, "t": 0.0,
			"done": -1.0, "vc": 5.25 + 0.75 * clampf(power(i), 0.3, 1.1), "p": 0.58 + 0.3 * clampf(power(i), 0.3, 1.05), "at": Vector3.ZERO, "from": Vector3.ZERO, "sprint": 0.0}
		run.append(r)
	# na espera, em fila atrás da linha: quem larga primeiro fica na frente
	var q := range(people.size())
	q.sort_custom(func(a: int, c: int) -> bool: return float(run[a]["wait"]) < float(run[c]["wait"]))
	for k in q.size():
		var i: int = q[k]
		run[i]["q"] = k
		_put(i)
		A(i).play("parado", {"from": k * 0.7})


func _lane_x(i: int) -> float:
	return (i - (people.size() - 1) * 0.5) * 1.55


## Ponto da pista a u metros do estande, off metros para fora do eixo.
func _track(u: float, off := 0.0) -> Vector3:
	u = fposmod(u, lap)
	var r := R + off
	if u < H:
		return Vector3(u, 0, r)
	u -= H
	if u < PI * R:
		var a := u / R
		return Vector3(H + sin(a) * r, 0, cos(a) * r)
	u -= PI * R
	if u < 2.0 * H:
		return Vector3(H - u, 0, -r)
	u -= 2.0 * H
	if u < PI * R:
		var a2 := u / R
		return Vector3(-H - sin(a2) * r, 0, -cos(a2) * r)
	u -= PI * R
	return Vector3(-H + u, 0, r)


func _put(i: int) -> void:
	var r: Dictionary = run[i]
	var a := A(i)
	var st := str(r["st"])
	if st == "wait":
		var k := int(r.get("q", i))
		a.position = _track(-LEAD - 0.5 - (k / 2) * 1.3, -0.8 + 1.6 * (k % 2))
		a.rotation.y = PI * 0.5
		return
	if st in ["in", "shoot", "out"]:
		return
	var u := float(r["s"]) - LEAD
	var p := _track(u, float(r["off"]))
	var f := _track(u + 0.6, float(r["off"])) - p
	a.position = p
	a.rotation.y = atan2(f.x, f.z)


func _play() -> void:
	gun = 0.0
	state = "corrida"
	Sfx.play("tiro", 0.8)
	hud.say("VALENDO", "Quem cruzar a chegada primeiro vence", Hud.WHITE, 1.8)


func _tick(dt: float) -> void:
	gun += dt
	flash = maxf(0.0, flash - dt * 4.0)
	for i in people.size():
		_one(i, dt)
	order = range(people.size())
	order.sort_custom(func(a: int, c: int) -> bool: return _prog(a) > _prog(c))
	_cams(dt)
	var r: Dictionary = run[me]
	if float(r["done"]) >= 0.0 and phase == "play" and gun - float(r["done"]) > 1.6:
		finish(_rows(), 3.0)


## Progresso para ordenar: quem terminou antes vem primeiro; depois, distância e tiros feitos.
func _prog(i: int) -> float:
	var r: Dictionary = run[i]
	if float(r["done"]) >= 0.0:
		return 1e6 - float(r["done"])
	return float(r["s"]) + (0.2 * int(r["hits"]) if str(r["st"]) == "shoot" else 0.0)


func _one(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var a := A(i)
	match str(r["st"]):
		"wait":
			r["wait"] = float(r["wait"]) - dt
			if float(r["wait"]) <= 0.0:
				r["st"] = "run"
				r["s"] = 0.0
				r["v"] = 2.0
				if i == me:
					hud.pop("VAI!", Hud.GOLD)
					Sfx.play("bipe_fino", 0.7)
			return
		"run":
			_running(i, r, dt)
			var nxt := LEAD + int(r["stops"]) * lap
			if int(r["stops"]) < STOPS and float(r["s"]) >= nxt:
				r["s"] = nxt
				r["st"] = "in"
				r["t"] = 0.0
				r["from"] = a.position
				r["at"] = Vector3(_lane_x(i), 0, FIRE_Z)
			elif float(r["s"]) >= total and float(r["done"]) < 0.0:
				r["done"] = gun
				r["st"] = "fim"
				r["s"] = total
				if i == me:
					var pl := order.find(me) + 1
					hud.say("%dº LUGAR" % pl, Sport.fmt_time(gun, 1) + " s", Hud.GOLD if pl <= 3 else Hud.WHITE, 2.6)
					cheer(1.0 if pl <= 3 else 0.5)
				a.celebrate(_place(i), people.size(), 0.9)
			_put(i)
			a.run_at(float(r["v"]))
		"in", "out":
			var to: Vector3 = r["at"]
			var fr: Vector3 = r["from"]
			var d := maxf(0.5, fr.distance_to(to))
			r["t"] = float(r["t"]) + dt * 4.2 / d
			var u := clampf(float(r["t"]), 0.0, 1.0)
			a.position = fr.lerp(to, u)
			var f := to - fr
			a.rotation.y = lerp_angle(a.rotation.y, atan2(f.x, f.z), 1.0 - exp(-dt * 10.0))
			a.run_at(4.2)
			if u >= 1.0:
				if str(r["st"]) == "in":
					r["st"] = "shoot"
					r["t"] = 0.0
					r["hits"] = 0
					r["next"] = 1.1
					_lamps(i)
					if i == me:
						aim_t = 0.0
						lock = 0.9
						hud.say("ESTANDE %d DE %d" % [int(r["stops"]) + 1, STOPS], "Cinco acertos para sair", Hud.WHITE, 1.4)
				else:
					r["st"] = "run"
					r["v"] = 3.5
		"shoot":
			_shooting(i, r, dt)
		"fim":
			# depois da chegada, desacelera e para
			r["v"] = move_toward(float(r["v"]), 0.0, dt * 2.2)
			r["s"] = float(r["s"]) + float(r["v"]) * dt
			if float(r["v"]) > 0.3 and not a.reacting():
				_put(i)
				a.run_at(float(r["v"]))


func _place(i: int) -> int:
	var n := 1
	for j in people.size():
		if j != i and float(run[j]["done"]) >= 0.0 and float(run[j]["done"]) < float(run[i]["done"]):
			n += 1
	return n


func _running(i: int, r: Dictionary, dt: float) -> void:
	var vc := float(r["vc"])
	var sprint := 0.0
	if i == me:
		r["eff"] = clampf(float(r["eff"]) + Ctl.dir.y * dt * 0.6, 0.0, 1.0)
		if Ctl.held("a") and float(r["E"]) > 0.03:
			sprint = 1.0
	else:
		# os rivais dosam: guardam fôlego para o estande e soltam tudo na última volta
		var last := int(r["stops"]) >= STOPS
		r["eff"] = move_toward(float(r["eff"]), 0.85 if last else (0.5 if float(r["E"]) > 0.35 else 0.2), dt * 0.5)
		sprint = 1.0 if last and total - float(r["s"]) < 45.0 and float(r["E"]) > 0.1 else 0.0
	r["sprint"] = move_toward(float(r["sprint"]), sprint, dt * 1.6)
	var want := vc * (1.0 + 0.028 * athlete_plan(i)) * (0.88 + 0.14 * float(r["eff"]) + 0.10 * float(r["sprint"]))
	if float(r["E"]) <= 0.03:
		want = minf(want, vc * 0.86)
	r["v"] = lerpf(float(r["v"]), want, 1.0 - exp(-dt * 1.3))
	var rel := float(r["v"]) / vc
	r["E"] = clampf(float(r["E"]) - dt * (pow(rel, 3.0) - 0.86) / 9.0, 0.0, 1.0)
	r["s"] = float(r["s"]) + float(r["v"]) * dt


func _shooting(i: int, r: Dictionary, dt: float) -> void:
	var a := A(i)
	r["t"] = float(r["t"]) + dt
	r["E"] = minf(1.0, float(r["E"]) + dt * 0.035)
	# de lado para o alvo, braço direito estendido
	a.position = r["at"]
	a.rotation.y = lerp_angle(a.rotation.y, -PI * 0.5, 1.0 - exp(-dt * 9.0))
	var h := a.height() / 1.75
	var up := smoothstep(0.0, 0.7, float(r["t"]))
	var hr := Vector3(-0.72 * h, (0.99 + 0.45 * up) * h, 0.08)
	a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "spine": Vector3(0, -8, -4), "head": Vector3(0, -66, 0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0.03), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.4, 0, 1),
		"hr": hr, "hrp": Vector3(0, -1, 0), "hrf": Vector3(-1, -0.2, 0), "hrn": Vector3(0, -0.3, 1), "hl": Vector3(0.21, 0.93 * h, 0.1), "hlp": Vector3(1, 0, -0.5), "hlf": Vector3(-0.2, -0.8, 0.4), "hln": Vector3(-1, 0, 0)}, 0.2)
	a.grip = [0.4, 1.0]
	if i == me:
		gun_node.visible = true
		var d := Vector3(-1, -0.6 * (1.0 - up), 0).normalized()
		var zb := Basis(Vector3.UP.cross(d).normalized(), d.cross(Vector3.UP.cross(d).normalized()), d)
		gun_node.transform = Transform3D(zb, hr)
		_my_shots(r, dt)
	else:
		r["next"] = float(r["next"]) - dt
		if float(r["next"]) <= 0.0:
			r["next"] = rng.randf_range(0.8, 1.25)
			if rng.randf() < float(r["p"]) - 0.25 * (1.0 - float(r["E"])):
				r["hits"] = int(r["hits"]) + 1
				_lamps(i)
	if int(r["hits"]) >= 5 or float(r["t"]) > 22.0:
		r["stops"] = int(r["stops"]) + 1
		r["st"] = "out"
		r["t"] = 0.0
		r["from"] = a.position
		r["at"] = _track(2.5, float(r["off"]))
		a.play("corrida_leve", {"blend": 0.25})
		if i == me:
			gun_node.visible = false
			hud.pop("ESTANDE LIMPO" if int(r["hits"]) >= 5 else "TEMPO ESGOTADO", Hud.GOLD if int(r["hits"]) >= 5 else Hud.CORAL)
			cheer(0.5)


## A mira balança mais quanto mais cansado se chega, e vai assentando com a respiração.
func _amp(r: Dictionary) -> float:
	return (1.25 + 2.3 * (1.0 - float(r["E"]))) * (0.62 + 0.38 * exp(-float(r["t"]) / 3.5)) / Sport.ease_k()


func _my_shots(r: Dictionary, dt: float) -> void:
	aim_t += dt
	lock = maxf(0.0, lock - dt)
	var k := _amp(r)
	aim = Vector2(sin(aim_t * 2.9 + 0.4) * 0.78 + sin(aim_t * 7.1) * 0.22, sin(aim_t * 4.3) * 0.62 + sin(aim_t * 9.7 + 1.0) * 0.2) * k
	if lock <= 0.0 and Ctl.hit("a"):
		Sfx.play("bipe_fino", 0.5, 1.4)
		if aim.length() <= 1.0:
			r["hits"] = int(r["hits"]) + 1
			lock = 0.55
			flash = 1.0
			_lamps(me)
			Sfx.play("ok", 0.5)
			hud.pop("ACERTOU", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.30), 0.8)
		else:
			lock = 0.85
			hud.pop("FORA", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.30), 0.8)
			Sfx.play("erro", 0.4)


func _lamps(i: int) -> void:
	var row: Array = lamps[i]
	for k in 5:
		var on := k < int(run[i]["hits"])
		var m: StandardMaterial3D = row[k]
		m.albedo_color = Color("#0d3a14") if on else Color("#3a0d0d")
		m.emission = Color("#30ff50") if on else Color("#ff3020")
		m.emission_energy_multiplier = 2.4 if on else 0.6


func _rows() -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = run[i]
		var tm := float(r["done"])
		if tm < 0.0:
			# quem ainda está na pista quando o jogador chega: tempo estimado pelo que falta
			tm = gun + maxf(0.0, float(r["wait"])) + (total - float(r["s"])) / maxf(4.0, float(r["vc"])) + (STOPS - int(r["stops"])) * 8.0 - (float(r["t"]) * 0.5 if str(r["st"]) == "shoot" else 0.0)
		rows.append({"p": people[i], "valor": tm, "txt": Sport.fmt_time(tm, 1)})
	return Sport.rank(rows, true)


func _after(dt: float) -> void:
	gun += dt
	for i in people.size():
		_one(i, dt)
	_cams(dt)
	super._after(dt)


func _intro_cam(u: float) -> void:
	var p := A().position
	cam.to(p + Vector3(lerpf(9.0, 5.0, u), lerpf(4.5, 2.0, u), lerpf(-9.0, -4.0, u)), p + Vector3(-1.5, 1.2, 0), 40, 3.0)


func _cams(_dt: float) -> void:
	var a := A()
	var r: Dictionary = run[me]
	var p := a.position
	match str(r["st"]):
		"wait":
			cam.to(p + Vector3(6.0, 2.4, -4.5), p + Vector3(1.5, 1.2, 0), 40, 3.0)
		"shoot":
			# por cima do ombro, olhando o alvo
			cam.to(p + Vector3(0.75, 1.72, 1.9), Vector3(p.x - 0.1, 1.45, TARGET_Z), 30, 5.0)
		"fim":
			var f := a.global_transform.basis.z
			cam.to(p + f * 5.5 + Vector3(0, 1.7, 0) + f.cross(Vector3.UP) * 1.5, p + Vector3(0, 1.2, 0), 36, 3.0)
		_:
			var f2 := a.global_transform.basis.z
			cam.to(p - f2 * 6.5 + Vector3(0, 2.7, 0) + Vector3.UP.cross(f2) * 1.6, p + f2 * 5.0 + Vector3(0, 0.9, 0), 46, 4.0)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var rows: Array = []
	for i: int in order:
		var r: Dictionary = run[i]
		var tx := ""
		if float(r["done"]) >= 0.0:
			tx = Sport.fmt_time(float(r["done"]), 1)
		elif str(r["st"]) == "wait":
			tx = "+" + Sport.fmt_time(maxf(0.0, float(r["wait"])), 1)
		elif str(r["st"]) == "shoot":
			tx = "tiro %d/5" % int(r["hits"])
		else:
			tx = "volta %d" % mini(STOPS, int(r["stops"]) + (0 if float(r["s"]) < LEAD else 0) + 0) if int(r["stops"]) > 0 else "largou"
		rows.append({"p": people[i], "txt": tx})
	h.board("Corrida com tiro a laser", rows)
	var m: Dictionary = run[me]
	h.clock(Sport.fmt_time(gun, 1), "estande %d de %d" % [mini(STOPS, int(m["stops"]) + 1), STOPS] if int(m["stops"]) < STOPS else "última volta")
	if float(m["done"]) >= 0.0:
		return
	match str(m["st"]):
		"wait":
			h.slab(Rect2(h.W * 0.5 - 250, h.H - 190, 500, 64), Color(Hud.NAVY, 0.92), 14)
			h.text(Vector2(h.W * 0.5, h.H - 158), "Você larga em " + Sport.fmt_time(maxf(0.0, float(m["wait"])), 1) + " s", 30, Hud.WHITE, "texto_forte")
			h.hint("A vantagem na largada vem dos pontos das outras etapas", h.H - 50, 24)
		"shoot":
			# o alvo de perto: acerta quando a mira está dentro do círculo escuro
			var c := Vector2(h.W * 0.5, h.H * 0.60)
			var rad := 54.0
			h.draw_circle(c, rad * 3.2, Color(0.96, 0.96, 0.94, 0.92), true, -1, true)
			h.draw_arc(c, rad * 3.2, 0, TAU, 64, Hud.NAVY, 5, true)
			h.draw_circle(c, rad, Color("#101114") if flash <= 0.0 else Color("#101114").lerp(Color("#30ff50"), flash), true, -1, true)
			var q := c + Vector2(aim.x, -aim.y) * rad
			var col := Hud.TEAL if aim.length() <= 1.0 else Hud.CORAL
			if lock > 0.0:
				col = Color(1, 1, 1, 0.45)
			h.draw_arc(q, 16, 0, TAU, 24, col, 4, true)
			h.draw_line(q - Vector2(26, 0), q + Vector2(26, 0), col, 3, true)
			h.draw_line(q - Vector2(0, 26), q + Vector2(0, 26), col, 3, true)
			for k in 5:
				h.draw_circle(Vector2(c.x - 100 + k * 50, c.y + rad * 3.2 + 34), 15, Color("#30ff50") if k < int(m["hits"]) else Color(0.5, 0.1, 0.1), true, -1, true)
			h.hint("{a} dispara quando a mira passar pelo círculo escuro  ·  cinco acertos liberam a saída", h.H - 50, 24)
		_:
			h.bar(Rect2(h.W * 0.5 - 220, h.H - 150, 440, 16), float(m["eff"]), Hud.TEAL, Vector2(0.35, 0.65), Vector2(-1, -1), "Ritmo")
			h.bar(Rect2(h.W * 0.5 - 220, h.H - 118, 440, 12), float(m["E"]), Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Fôlego")
			h.hint("{up}{down} ritmo  ·  segure {a} para arrancar  ·  chegar cansado ao estande faz a mira balançar", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var r: Dictionary = run[me]
	match str(r["st"]):
		"run":
			var last := int(r["stops"]) >= STOPS
			var want := 0.9 if last else 0.5
			Ctl.bot_dir.y = signf(want - float(r["eff"])) if absf(want - float(r["eff"])) > 0.05 else 0.0
			Ctl.bot_btn["a"] = last and total - float(r["s"]) < 40.0
		"shoot":
			Ctl.bot_btn["a"] = lock <= 0.0 and aim.length() < 0.72 and int(gun * 60.0) % 2 == 0
