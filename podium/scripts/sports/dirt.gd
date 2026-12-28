class_name DirtRace
extends Sport
## Corridas na terra: BMX racing (oito na mesma largada, lombadas, curvas inclinadas) e mountain bike (cross-country).
## O relevo empurra e segura: quem comprime na descida e alivia na subida ganha velocidade sem pedalar.
## {a} segurado comprime (bombeia), solto na crista salta. {b} pedala forte e gasta energia. {left}{right} muda de linha.

const Rider = preload("res://scripts/sports/rider_pose.gd")
const G := 9.8

var tipo := "bmx"
var c: Curve3D                     # traçado no plano
var L := 400.0
var W := 9.0                       # largura da pista
var prof := PackedFloat32Array()   # altura a cada 0,5 m
var bermk := PackedFloat32Array()  # inclinação da curva a cada 0,5 m
var frames: Array[Transform3D] = []
var run: Array = []                # {n, s, x, v, y, vy, ar, E, ph, done, ...}
var state := "prontos"
var gate_t := 0.0
var gun := 0.0
var gate: Node3D
var gate_q := 0.0
var bk := "bmx"
var heat := 0                      # bateria (BMX: semifinal e final)
var vmax := 13.0
var clockK := 1.0
var rocks: Array = []              # [s, x, raio] do mountain bike
var _stones := {}                  # setores de 4 m que alcançam uma roda
var laps := 1
var dust: Array = []
var last_place := 9
var _bt := 0.0
var _placed := 0


func _setup() -> void:
	tipo = str(ev["p"]["tipo"])
	bk = "bmx" if tipo == "bmx" else "mtb"
	var fem: bool = ev["sexo"] == "f"
	vmax = (13.6 if tipo == "bmx" else 9.6) * (0.93 if fem else 1.0)
	if tipo == "bmx":
		c = Venues.curve([Vector3(0, 0, 0), Vector3(38, 0, 0), Vector3(78, 0, 0), Vector3(96, 0, 12), Vector3(80, 0, 25), Vector3(40, 0, 25), Vector3(4, 0, 25), Vector3(-13, 0, 37), Vector3(4, 0, 49), Vector3(44, 0, 49), Vector3(86, 0, 49), Vector3(100, 0, 49)], 0.27)
		W = 9.0
		Stage.sky(self, "tarde", 60.0)
	else:
		c = Venues.curve([Vector3(0, 0, 0), Vector3(55, 0, 6), Vector3(105, 0, -12), Vector3(150, 0, 14), Vector3(170, 0, 62), Vector3(130, 0, 88), Vector3(84, 0, 74), Vector3(44, 0, 98), Vector3(-8, 0, 92), Vector3(-34, 0, 56), Vector3(-70, 0, 60), Vector3(-96, 0, 96), Vector3(-70, 0, 140), Vector3(-10, 0, 150), Vector3(70, 0, 146), Vector3(130, 0, 150)], 0.24)
		W = 5.4
		clockK = 48.0
		Stage.sky(self, "manha", 60.0)
	L = c.get_baked_length()
	_profile()
	_world()
	for i in people.size():
		var nd := Node3D.new()
		add_child(nd)
		ath[i].get_parent().remove_child(ath[i])
		nd.add_child(ath[i])
		var b := Gear.bike(bk, Person.col(people[i]["pais"], 0))
		nd.add_child(b)
		Gear.helmet(ath[i], "integral" if tipo == "bmx" else "bike", Person.col(people[i]["pais"], 0) if i % 2 else Color.WHITE)
		var d := Fx.burst(self, "poeira", 10)
		dust.append(d)
		run.append({"n": nd, "bike": b})
		_reset(i)
		_place(i, 0.0)
	hype_base = 0.35


func _reset(i: int) -> void:
	var r: Dictionary = run[i]
	var pw := power(i) if i != me else float(P()["forca"]) * 0.5 + 0.42
	r.merge({"s": -0.2, "x": (i - (people.size() - 1) * 0.5) * 1.02, "v": 0.0, "y": 0.0, "vy": 0.0, "ar": false, "at": 0.0, "E": 1.0, "ph": rng.randf(), "done": -1.0,
		"k": (0.962 if tipo == "mtb" or i == me else 0.969) + 0.05 * clampf((pw - 0.35) / 0.65, 0.0, 1.05) + rng.randfn(0, 0.006), "wx": 0.0, "gx": 0.0, "pump": 0.0, "low": 0.0, "down": 0.0, "react": rng.randf_range(0.02, 0.22), "tilt": 0.0, "whip": 0.0, "place": 0, "roll": 0.0, "draft":0.0, "brake":0.0, "pitch":0.0}, true)
	r.merge({"impact":0.0, "contact_t":1.0, "pitch_residual":0.0, "visual_whip":0.0,
		"stand":1.0, "grip_load":0.0, "jump":false}, true)
	if tipo == "mtb":
		r["s"] = -0.3 - (i / 4) * 2.2
		r["x"] = ((i % 4) - 1.5) * 1.15
	r["y"] = height(float(r["s"]), float(r["x"]))


# ------------------------------------------------------------------ relevo e pista

func _profile() -> void:
	var m := int(L * 2.0) + 24
	prof.resize(m)
	bermk.resize(m)
	var rg := RandomNumberGenerator.new()
	rg.seed = 11
	for i in m:
		var ahead := float(i) * 0.5
		var frame := Venues.road_xf(c,ahead)
		if ahead > L:
			frame.origin += frame.basis.z * (ahead-L)
		frames.append(frame)
	for i in m:
		var s := i * 0.5
		var h := 0.0
		if tipo == "bmx":
			# rampa de largada de 5 m
			h = 5.0 * (1.0 - smoothstep(2.0, 19.0, s))
		else:
			h = 9.0 * (0.5 - 0.5 * cos(TAU * s / L * 2.0)) + 2.2 * sin(s * 0.052) * smoothstep(10, 60, s) * (1.0 - smoothstep(L - 90.0, L - 50.0, s))
		prof[i] = h
		var a := frames[maxi(0, i - 6)].basis.z
		var b := frames[mini(m - 1, i + 6)].basis.z
		bermk[i] = clampf(a.signed_angle_to(b, Vector3.UP) / 6.0 * (6.4 if tipo == "bmx" else 1.8), -0.62, 0.62)
	if tipo == "bmx":
		# [começo, tipo, tamanho]
		for q: Array in [[25, "mesa", 9.0, 1.5], [40, "dupla", 8.0, 1.2], [54, "ondas", 4.4, 0.62, 4], [130, "mesa", 11.0, 1.7], [147, "dupla", 7.5, 1.15], [160, "ondas", 4.2, 0.55, 4], [226, "ondas", 4.0, 0.6, 5], [252, "mesa", 10.0, 1.5], [268, "dupla", 8.0, 1.2], [280, "ondas", 4.4, 0.5, 3]]:
			var s0 := float(q[0])
			var ln := float(q[2])
			var hh := float(q[3])
			match str(q[1]):
				"mesa": _bump(s0, ln * 0.4, 0.0, hh, ln * 0.25)
				"dupla":
					_bump(s0, ln * 0.42, 0.0, hh, 0.0)
					_bump(s0 + ln * 0.75, ln * 0.42, 0.0, hh * 0.9, 0.0)
				"ondas":
					for k in int(q[4]):
						_bump(s0 + k * ln, ln * 0.5, 0.0, hh, 0.0)
	else:
		for s0: float in [70.0, 128.0, 260.0, 345.0, 470.0, 560.0]:
			if s0 < L - 60.0:
				_bump(s0, 3.6, 0.0, 0.85, 1.6)
		for k in 6:
			_bump(300.0 + k * 4.2, 2.1, 0.0, 0.42, 0.0)
		var s := 44.0
		while s < L - 60.0:
			var stone := [s,rg.randf_range(-W * 0.42,W * 0.42),rg.randf_range(0.22,0.42)]
			rocks.append(stone)
			for sector in range(floori((s-0.85)*0.25),floori((s+0.85)*0.25)+1):
				_stones[sector] = stone
			s += rg.randf_range(9.0, 19.0)


## Lombada com subida e descida de `half` metros e topo plano de `flat`.
func _bump(s0: float, half: float, _z: float, h: float, flat: float) -> void:
	for i in prof.size():
		var s := i * 0.5 - s0
		var u := 0.0
		if s > 0.0 and s < half:
			u = s / half
		elif s >= half and s <= half + flat:
			u = 1.0
		elif s > half + flat and s < half * 2.0 + flat:
			u = 1.0 - (s - half - flat) / half
		if u > 0.0:
			prof[i] += h * (0.5 - 0.5 * cos(PI * u))


func _sam(a: PackedFloat32Array, s: float) -> float:
	var f := clampf(s * 2.0, 0.0, a.size() - 1.001)
	var i := int(f)
	return lerpf(a[i], a[i + 1], f - i)


func _frame(s: float) -> Transform3D:
	# A segunda fila do MTB ocupa a rampa antes do primeiro ponto da curva.
	if s < 0.0:
		var start := frames[0]
		start.origin += start.basis.z * s
		return start
	var f := clampf(s * 2.0, 0.0, frames.size() - 1.001)
	var i := int(f)
	return frames[i].interpolate_with(frames[i + 1], f - i)


func height(s: float, x: float) -> float:
	var k := _sam(bermk, s)
	# parede da curva: sobe para o lado de fora
	var e := maxf(0.0, x * signf(k) + W * 0.5) * absf(k)
	return _sam(prof, s) + e * (0.12 + (0.036 if tipo == "bmx" else 0.09) * maxf(0.0, x * signf(k) + W * 0.5))


## Altura da superfície, incluindo a lombada da pedra que os pneus atravessam.
## Os setores limitam a uma consulta por roda, mesmo nos percursos longos.
func _ground(s: float, x: float) -> float:
	var h := height(s,x)
	var sector := floori(s*0.25)
	if not _stones.has(sector):
		return h
	var rock: Array = _stones[sector]
	var radius := float(rock[2])
	var u := (s-float(rock[0]))/(radius*0.98 + 0.14)
	var v := (x-float(rock[1]))/(radius*1.16 + 0.04)
	return h + (radius*0.62-0.05)*(1.0-smoothstep(0.0,1.0,u*u+v*v))


## Encontra a reta de apoio dos dois pneus no perfil real, inclusive no talude.
## z e w são as alturas sob cada roda. O eixo dianteiro fica mais distante
## do movimento central, então a altura do quadro não é a média aritmética.
func _support(s: float, x: float, steer: float) -> Vector4:
	var model: Dictionary = Gear.BIKES[bk]
	var back := float(model.zr)
	var front := float(model.zf)
	var span := front - back
	var dx := sin(steer)
	var ds := cos(steer)
	var rear_y := 0.0
	var front_y := 0.0
	var theta := 0.0
	for pass_id in 2:
		var reach := cos(theta)
		rear_y = _ground(s+back*ds*reach,x+back*dx*reach)
		front_y = _ground(s+front*ds*reach,x+front*dx*reach)
		theta = atan2(front_y-rear_y,span*reach)
	return Vector4(lerpf(rear_y,front_y,-back/span),theta,rear_y,front_y)


## No voo a ponta mais baixa toca primeiro. A outra só desce à medida que
## o piloto absorve a rotação. Nenhuma das duas deve cortar o piso.
func _clearance(support: Vector4, theta: float) -> float:
	var wheel: Dictionary = Gear.BIKES[bk]
	var pitch := sin(theta)
	return maxf(support.z-float(wheel.zr)*pitch,support.w-float(wheel.zf)*pitch)


func _point(s: float, x: float, y: float) -> Vector3:
	var t := _frame(s)
	var q := t.origin - t.basis.x * x
	return Vector3(q.x, y, q.z)


func _strip(x0: float, x1: float, n: int, kind: String, fy: Callable, over: Dictionary = {}) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var behind := 10 if tipo == "mtb" else 2
	var m := int(L * 2.0) + 20 + behind
	for i in range(-behind,m-behind+1):
		for k in n + 1:
			var x := lerpf(x0, x1, k / float(n))
			st.add_vertex(_point(i * 0.5, x, float(fy.call(i * 0.5, x))))
	for i in m:
		for k in n:
			var q := i * (n + 1) + k
			for w: int in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]:
				st.add_index(w)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Stage.floor_mat(kind, over)
	add_child(mi)
	if kind == "mato":
		Stage.grass3d(mi, 0.16 if tipo != "bmx" else 0.05)


func _world() -> void:
	var terra := {"col": Color("#b98a5c"), "col2": Color("#a3744a")} if tipo == "bmx" else {"col": Color("#a47a50"), "col2": Color("#8a6440")}
	_strip(-W * 0.5 - 0.6, W * 0.5 + 0.6, 10, "terra", func(s: float, x: float) -> float: return height(s, clampf(x, -W * 0.5, W * 0.5)), terra)
	var edge := 2.6 if tipo == "bmx" else 9.0
	for sg: float in [-1.0, 1.0]:
		var a := sg * (W * 0.5 + 0.6)
		var b := sg * (W * 0.5 + 0.6 + edge)
		_strip(minf(a, b), maxf(a, b), 4, "mato", func(s: float, x: float) -> float:
			var u := clampf((absf(x) - W * 0.5 - 0.6) / edge, 0.0, 1.0)
			return lerpf(height(s, clampf(x, -W * 0.5, W * 0.5)), -0.25, smoothstep(0.0, 1.0, u)))
	var mid := c.sample_baked(L * 0.5)
	Stage.ground(self, "grama" if tipo == "bmx" else "mato", Vector2(1400, 1400), Vector3(mid.x, -0.22, mid.z))
	var hh := Node3D.new()
	add_child(hh)
	hh.position = Vector3(40, -4, 50)
	Stage.hills(hh, 520.0, 90.0, Color("#5f7f55"), 4, "cidade" if tipo == "bmx" else "serra")
	var fin := _frame(L - 14.0)
	fin.origin.y = _sam(prof, L - 14.0)
	Venues.arch(self, fin, "CHEGADA", W + 3.4, Hud.CORAL)
	var b := Build.new()
	if tipo == "bmx":
		# plataforma e portão
		b.color(Color("#3a4152"), 0.6)
		b.box(Vector3(-5.0, 2.45, 0), Vector3(8.0, 4.9, 12.0))
		b.color(Hud.CORAL, 0.6)
		b.box(Vector3(-1.05, 4.4, 0), Vector3(0.1, 1.0, 12.02))
		gate = Node3D.new()
		var g := Build.new()
		g.color(Color("#d8dce6"), 0.35)
		for i in 8:
			g.box(Vector3(0, 0.3, (i - 3.5) * 1.02), Vector3(0.05, 0.6, 0.9))
		gate.add_child(g.node())
		gate.position = Vector3(0.62, 5.0, 0)
		add_child(gate)
		for q: Array in [[Vector3(76, 0, -11.0), Vector3(20, 0, -11.0), 14], [Vector3(16, 0, 62.0), Vector3(80, 0, 62.0), 14]]:
			Stage.stand(self, q[0], q[1], q[2])
		Stage.skyline(self, Vector3(40, 0, -170), 380, 40, 5)
	else:
		var st := _frame(0.0)
		st.origin.y = _sam(prof, 0.0)
		Venues.arch(self, st, "LARGADA", W + 3.4, Hud.TEAL)
		for q: Array in rocks:
			b.color(Color("#8d8a84").darkened(randf() * 0.15), 0.95)
			var rp := _point(q[0], q[1], height(q[0], q[1]) - 0.05)
			b.ball(rp, float(q[2]), 9, Vector3(1.2, 0.62, 0.9))
			b.ball(rp + Vector3(0.24, -0.04, 0.15), float(q[2]) * 0.6, 8, Vector3(1.0, 0.7, 1.2))
	add_child(b.node())
	var rg := RandomNumberGenerator.new()
	rg.seed = 5
	var tr: Array = []
	for i in (90 if tipo == "bmx" else 900):
		var q := Vector3(rg.randf_range(-110, 190) if tipo == "mtb" else rg.randf_range(-60, 150), -0.2, rg.randf_range(-70, 210) if tipo == "mtb" else rg.randf_range(-60, 110))
		var near := c.get_closest_point(q)
		if Vector2(near.x - q.x, near.z - q.z).length() < W * 0.5 + (17.0 if tipo == "bmx" else 4.2) or (tipo == "bmx" and (q.z < -6.0 and q.z > -26.0 or q.z > 59.0 and q.z < 80.0)):
			continue
		tr.append(q)
	Stage.trees(self, tr, "arvore", 8)
	if tipo == "mtb" and draw_anim:
		_sub_bosque(rg, c)
	# público na beira da pista
	var seats: Array = []
	for i in range(8, int(L) - 4, 1):
		if tipo == "mtb" and sin(i * 0.09) < 0.35 and i < int(L) - 90:
			continue
		if tipo == "bmx" and i < 24:
			continue
		for sg: float in [-1.0, 1.0]:
			if rg.randf() < 0.45:
				continue
			var off := W * 0.5 + (3.9 if tipo == "bmx" else 1.9) + rg.randf() * 1.2
			var t := _frame(i)
			var pp := _point(i, sg * off, 0.0)
			var np := c.get_closest_point(pp)
			if Vector2(np.x - pp.x, np.z - pp.z).length() < W * 0.5 + 1.2:
				continue
			var u := clampf((off - W * 0.5 - 0.6) / edge, 0.0, 1.0)
			pp.y = lerpf(height(i, sg * W * 0.5), -0.25, smoothstep(0.0, 1.0, u)) + 0.42
			var fd := t.basis.x * sg
			seats.append(Transform3D(Basis(Vector3.UP, atan2(fd.x, fd.z)), pp))
	Stage.crowd(self, seats, 0.95, 4, true)


## O chão da mata ao lado da trilha: moitas, capim, pedras de vários tamanhos, troncos caídos e pinheiros entre as árvores.
func _sub_bosque(rg: RandomNumberGenerator, curva: Curve3D) -> void:
	var lotes := {"capim": [], "arbusto": [], "pedra": [], "tronco": [], "pinheiro": []}
	for i in [320, 800, 1700][Stage.quality]:
		var s := rg.randf_range(-3.0, L + 8.0)
		var sg := 1.0 if rg.randf() < 0.5 else -1.0
		var d := 1.3 + 22.0 * rg.randf() * rg.randf()
		var x := sg * (W * 0.5 + d)
		var p := _point(s, x, 0.0)
		var np := curva.get_closest_point(p)
		if Vector2(np.x - p.x, np.z - p.z).length() < W * 0.5 + 1.0:
			continue
		var u := clampf((d - 0.6) / 9.0, 0.0, 1.0)
		p.y = lerpf(height(s, sg * W * 0.5), -0.25, smoothstep(0.0, 1.0, u)) - 0.05
		var k := rg.randf()
		var tipo_p := "capim" if k < 0.62 else ("arbusto" if k < 0.80 else ("pedra" if k < 0.95 else ("tronco" if k < 0.965 and d > 4.0 else "pinheiro")))
		if tipo_p == "pinheiro" and d < 6.5 or tipo_p == "tronco" and d < 4.0:
			continue
		(lotes[tipo_p] as Array).append(p)
	for k: String in lotes:
		Stage.trees(self, lotes[k], k, 31)


# ------------------------------------------------------------------ prova

func _intro_cam(u: float) -> void:
	var q := _point(lerpf(24, 9, u), lerpf(-7, -3, u), 0.0)
	cam.to(q + Vector3.UP * (lerpf(8.5, 5.4, u) if tipo == "bmx" else lerpf(4.5, 2.0, u)), _point(0, 0, _sam(prof, 0.0) + 0.9), 46, 2.5)


func _play() -> void:
	_arm()


func _arm() -> void:
	state = "prontos"
	gun = 0.0
	_placed = 0
	gate_t = rng.randf_range(2.6, 3.9)
	gate_q = 0.0
	if tipo == "bmx":
		hud.say(fase_txt("SEMIFINAL" if heat == 0 else "FINAL"), "Aperte {a} quando o portão cair".replace("{a}", Ctl.label("a")), Hud.GOLD, 1.8)
		gate.rotation.z = 0.0
	else:
		hud.say("PREPARAR", "", Hud.WHITE, 1.4)


func _tick(dt: float) -> void:
	if state == "prontos":
		var was := gate_t
		gate_t -= dt
		if tipo == "bmx":
			for k: float in [1.2, 0.8, 0.4]:
				if was > k and gate_t <= k:
					Sfx.play("bipe")
			if Ctl.hit("a") and gate_t > 0.05 and gate_t < 1.0:
				gate_q = -1.0
				hud.pop("CEDO DEMAIS", Hud.CORAL)
		if gate_t <= 0.0:
			state = "prova"
			Sfx.play("buzina" if tipo == "bmx" else "tiro")
			if tipo == "bmx":
				run[me]["react"] = 0.45 if gate_q < 0.0 else 0.30
	elif state == "prova":
		gun += dt
		if tipo == "bmx":
			gate.rotation.z = lerpf(gate.rotation.z, -1.5, 1.0 - exp(-dt * 14.0))
			if gate_q == 0.0 and Ctl.hit("a"):
				gate_q = 1.0
				run[me]["react"] = minf(float(run[me]["react"]), gun)
				var r1 := gun
				if r1 < 0.22 * ease_k():
					hud.pop("LARGADA PERFEITA", Hud.GOLD)
					run[me]["v"] = 2.4
		var order := _order_idx()
		for i: int in order:
			_move(i, dt)
			_place(i, dt)
		var pl: int = order.find(me) + 1
		if pl < last_place and gun > 5.0:
			if pl <= 3:
				cheer(0.6)
			hud.pop("%dº" % pl, Hud.GOLD if pl <= 3 else Hud.WHITE, Vector2(-1, -1), 0.8)
		last_place = pl
		hype_base = 0.4 + 0.45 * smoothstep(0.55, 1.0, float(run[me]["s"]) / L)
		var v := float(run[me]["v"])
		Sfx.loop("roda", 0.0 if run[me]["ar"] else 0.1 + 0.03 * v, 0.55 + 0.04 * v)
		if float(run[me]["done"]) > 0.0 and gun > float(run[me]["done"]) + 3.2:
			_heat_over()
	_cams()


func _order_idx() -> Array:
	var o: Array = range(people.size())
	o.sort_custom(func(a: int, b: int) -> bool:
		var ra: Dictionary = run[a]
		var rb: Dictionary = run[b]
		var da := float(ra["done"])
		var db := float(rb["done"])
		if da > 0.0 and db > 0.0:
			return da < db
		if da > 0.0 or db > 0.0:
			return da > 0.0
		return float(ra["s"]) > float(rb["s"]))
	return o


## A proteção aerodinâmica exige alinhar as rodas sem tocar o adversário.
static func slipstream(gap: float, lateral: float) -> float:
	return smoothstep(0.65,1.52,gap) * (1.0 - smoothstep(1.65,6.8,gap)) * (1.0 - smoothstep(0.13,0.85,absf(lateral)))


func _move(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var s := float(r["s"])
	var x := float(r["x"])
	var v := float(r["v"])
	var was_airborne := bool(r["ar"])
	r["contact_t"] = minf(1.0,float(r["contact_t"])+dt)
	if gun < float(r["react"]) and s < 1.0:
		return
	if float(r["down"]) > 0.0:
		r["down"] = float(r["down"]) - dt
		if float(r["down"]) < 0.8 and ath[i].fallen():
			ath[i].rise(0.8)
		r["v"] = maxf(v - dt * 9.0, 0.0)
		r["s"] = s + float(r["v"]) * dt
		r["y"] = height(float(r["s"]), x)
		if float(r["down"]) <= 0.0:
			r["v"] = 2.0
		return
	if r.get("rola", false) and s >= L - 14.0:
		r["rola"] = false
	var fin: bool = float(r["done"]) > 0.0 and not r.get("rola", false)
	var pump := false
	var sprint := false
	if fin:
		r["wx"] = 0.0
	elif i == me:
		pump = Ctl.held("a")
		sprint = Ctl.held("b") and float(r["E"]) > 0.02
		r["wx"] = Ctl.dir.x * 3.2
		if r["ar"]:
			r["whip"] = lerpf(float(r["whip"]), Ctl.dir.x if Ctl.held("x") else 0.0, 1.0 - exp(-dt * 7.0))
	else:
		var b := _brain(i, r)
		pump = b[0]
		sprint = b[1]
	var h := height(s, x)
	var slope := (height(s + 0.4, x) - height(s - 0.4, x)) / 0.8
	var curv := (height(s + 0.9, x) + height(s - 0.9, x) - 2.0 * h) / 0.81
	r["low"] = lerpf(float(r["low"]), 1.0 if pump else 0.0, 1.0 - exp(-dt * 13.0))
	var lead := 0.0
	var draft := 0.0
	for q: Dictionary in run:
		lead = maxf(lead, float(q["s"]))
		if not q["ar"] and float(q["down"]) <= 0.0:
			draft = maxf(draft,slipstream(float(q["s"])-s,float(q["x"])-x))
	r["draft"] = lerpf(float(r["draft"]),draft if not r["ar"] else 0.0, 1.0-exp(-6.0*dt))
	var brake: bool = i == me and Ctl.held("l") and not fin and not r["ar"]
	r["brake"] = move_toward(float(r["brake"]),1.0 if brake else 0.0,dt*7.0)
	if brake:
		sprint = false
	var pitch := Ctl.dir.y if i == me else clampf(-slope,-0.55,0.55)
	r["pitch"] = lerpf(float(r["pitch"]),pitch if r["ar"] else 0.0,1.0-exp(-dt*9.0))
	var top := vmax * (1.0 + 0.0022 * clampf(lead - s, 0.0, 25.0)) * float(r["k"]) * (byd(1.025, 1.0 if tipo == "mtb" else 0.990, 0.985 if tipo == "mtb" else 0.976) if i == me else 1.0)
	if r["ar"]:
		r["at"] = float(r["at"]) + dt
		r["y"] = float(r["y"]) + (float(r["vy"]) - 0.5*G*dt) * dt
		r["vy"] = float(r["vy"]) - G * dt
	else:
		# terra: gravidade, pedal e bombeio
		var acc := -G * slope / sqrt(1.0 + slope * slope) * 0.62
		var gear := athlete_plan(i)
		var cad := clampf(1.0 - v / (top * 1.12 * (1.0 + 0.075 * gear)), 0.0, 1.0)
		cad *= 1.0 - 0.14 * gear
		acc += cad * (7.4 if tipo == "bmx" else 4.6) * (1.0 if not fin else 0.0)
		if sprint:
			acc += 1.9 if tipo == "bmx" else 1.5
			r["E"] = maxf(0.0, float(r["E"]) - dt * (0.13 if tipo == "bmx" else 0.085))
		else:
			r["E"] = minf(1.0, float(r["E"]) + dt * (0.02 if tipo == "bmx" else 0.032 - 0.03 * maxf(0.0, slope * 6.0)))
		# comprimir na descida e no vale empurra; comprimir na subida e na crista freia
		var good := clampf(-slope * 2.4, -1.0, 1.0)
		if absf(slope) > 0.06:
			var w := good if pump else -good * 0.35
			acc += w * (4.4 if tipo == "bmx" else 2.6)
			r["pump"] = lerpf(float(r["pump"]), clampf(w, 0, 1), 1.0 - exp(-dt * 6.0))
		acc -= v*v * (0.012 if tipo == "bmx" else 0.018) * (1.0-0.29*float(r["draft"])) + (0.7 if tipo == "mtb" else 0.3)
		acc -= float(r["brake"]) * 7.0
		if not sprint:
			r["E"] = minf(1.0,float(r["E"]) + 0.013 * float(r["draft"])*dt)
		if fin:
			acc -= 3.2
		v = maxf(0.6 if not fin else 0.0, v + acc * dt)
		# curva: quem entra por fora aproveita a parede
		var kk := _sam(bermk, s)
		if absf(kk) > 0.12 and tipo == "bmx":
			var outside := x * signf(kk) / (W * 0.5)
			v = minf(v, lerpf(10.6, 13.4, clampf(outside * 0.5 + 0.5, 0, 1)) + 0.6)
		var vy := slope * v
		var next := height(s + v * dt, x)
		# braços e pernas seguram a bicicleta no chão até certo ponto; comprimido segura mais
		var fall := h + (vy - lerpf(15.0, 34.0, float(r["low"])) * dt) * dt
		var jump := i == me and Ctl.up("a") and slope > -0.05 or i != me and bool(r.get("jump", false))
		if (curv < -0.02 and next < fall and v > 5.0) or jump:
			r["ar"] = true
			r["at"] = 0.0
			r["vy"] = clampf(vy * 0.62, -2.0, 3.6) + ((1.6 + 0.8 * float(r["low"])) if jump else 0.0)
			r["y"] = float(r["y"]) + 0.02
			r["jump"] = false
			r["low"] = 0.0
		else:
			r["y"] = next
			r["vy"] = vy
	r["v"] = v
	# lado
	r["gx"] = lerpf(float(r["gx"]), float(r["wx"]) * (0.35 if r["ar"] else 1.0), 1.0 - exp(-dt * 5.0))
	x = clampf(x + float(r["gx"]) * dt, -W * 0.5 + 0.4, W * 0.5 - 0.4)
	for j in people.size():
		if j == i or float(run[j]["down"]) > 0.0:
			continue
		var ds := float(run[j]["s"]) - s
		var dx := x - float(run[j]["x"])
		if absf(ds) < 1.5 and absf(dx) < 0.62 and absf(float(run[j]["y"]) - float(r["y"])) < 1.0:
			x += (signf(dx) if dx != 0.0 else (1.0 if i > j else -1.0)) * dt * 1.6
			if ds > 0.7 and v > float(run[j]["v"]):
				r["v"] = lerpf(v, float(run[j]["v"]), 0.12)
			if i == me and absf(float(r["gx"])) > 2.2 and fmod(gun, 0.4) < dt:
				Sfx.play("skate_bate", 0.4)
				cam.shake = maxf(cam.shake, 0.12)
	x = clampf(x, -W * 0.5 + 0.4, W * 0.5 - 0.4)
	r["x"] = x
	# pedras do mountain bike
	if tipo == "mtb" and not r["ar"]:
		for q: Array in rocks:
			if s < float(q[0]) and s + v * dt >= float(q[0]) and absf(x - float(q[1])) < float(q[2]) + 0.12:
				if v > 6.2 and rng.randf() < (0.35 if i == me else 0.12):
					_crash(i, "A PEDRA DERRUBOU")
				else:
					r["v"] = v * 0.62
					if i == me:
						hud.pop("PEDRA!", Hud.CORAL, Vector2(-1, -1), 0.8)
						cam.shake = 0.3
						Sfx.play("skate_bate", 0.9, 0.7)
	r["s"] = s + float(r["v"]) * dt / (1.0 + absf(slope) * 0.12)
	# Testar o contato depois de avançar nas duas direções. Usar a altura
	# anterior afundava o pneu nas subidas e o deixava suspenso nas descidas.
	var steer := atan2(float(r["gx"]),maxf(float(r["v"]),3.0))*0.6
	var contact := _support(float(r["s"]),x,steer)
	r["contact"] = contact
	if was_airborne and r["ar"] and float(r["y"]) <= _clearance(contact,float(r["tilt"])):
		_touch(i,r,contact.x,tan(contact.y))
	elif not r["ar"]:
		r["y"] = contact.x
	var advance_s := float(r["s"]) - s
	var distance := float(r["v"])*dt if was_airborne else Vector2(advance_s,float(r["gx"])*dt).length()/cos(contact.y)
	r["roll"] = float(r["roll"]) + distance
	if not fin and float(r["s"]) >= L - 14.0:
		r["done"] = maxf(gun, 0.01)
		_placed += 1
		r["place"] = _placed
		note("chega %d" % _placed)
		if _placed == 1:
			cheer(1.0)
		if i == me:
			hud.say("%dº LUGAR" % _placed, Sport.fmt_time(gun * clockK, 3 if clockK < 2.0 else 0), Hud.GOLD if _placed <= 3 else Hud.WHITE, 2.4)


func _touch(i: int, r: Dictionary, h: float, slope: float) -> void:
	var v := float(r["v"])
	var hit := slope * v - float(r["vy"])
	r["ar"] = false
	r["y"] = h
	var alignment := absf(float(r["tilt"]) - atan(slope))
	hit += 1.6 * smoothstep(0.09,0.60,alignment)
	var clean := hit < 2.6 and alignment < 0.44
	if hit > (11.0 if i == me else 13.0) or absf(float(r["whip"])) > 0.7:
		_crash(i, "QUEDA NA RECEPÇÃO")
		return
	r["v"] = v * (1.0 if clean else clampf(1.0 - (hit - 2.6) * 0.055, 0.7, 1.0)) + (0.45 if clean and slope < -0.08 and float(r["at"]) > 0.35 else 0.0)
	# A velocidade normal determina a compressão. A rotação residual
	# continua no primeiro pneu que encontrou a pista.
	r["contact_t"] = 0.0
	r["impact"] = clampf(hit*0.12,0.12,1.0)
	r["pitch_residual"] = clampf(float(r["tilt"])-atan(slope),-0.72,0.72)
	r["whip"] = 0.0
	if draw_anim:
		Fx.at(dust[i], _point(float(r["s"]) - 0.4, float(r["x"]), h))
	if i == me and float(r["at"]) > 0.35:
		note("salto %.2f s, impacto %.1f" % [float(r["at"]), hit])
		Sfx.play("skate_bate", clampf(0.3 + hit * 0.08, 0.3, 1.0), 0.75)
		if clean and slope < -0.08:
			hud.pop("RECEPÇÃO PERFEITA", Hud.TEAL, Vector2(-1, -1), 0.8)
		elif hit > 5.0:
			cam.shake = 0.35


func _crash(i: int, why: String) -> void:
	var r: Dictionary = run[i]
	r["down"] = 1.7
	r["fall_tilt"] = (r["n"] as Node3D).basis
	r["fall_bike"] = (r["bike"] as Node3D).transform
	r["visual_whip"] = 0.0
	r["ar"] = false
	r["whip"] = 0.0
	if draw_anim:
		ath[i].play("queda", {"blend": 0.08, "from": 0.4, "speed": 1.5})
	if i == me:
		hud.pop(why, Hud.CORAL)
		Sfx.play("queda", 0.9)
		Sfx.aww(0.7)
		cam.shake = 0.6


## Rival: bombeia nas descidas (melhor quem é mais forte), escolhe linha livre e ataca no fim.
func _brain(i: int, r: Dictionary) -> Array:
	var s := float(r["s"])
	var x := float(r["x"])
	var pw := power(i)
	var slope := (height(s + 1.0, x) - height(s + 0.2, x)) / 0.8
	var u := s / L
	var tx := sin(i * 2.1 + u * 5.0) * W * 0.28
	var kk := _sam(bermk, s + 5.0)
	if absf(kk) > 0.12 and tipo == "bmx":
		tx = signf(kk) * W * (0.05 + 0.30 * fmod(i * 0.37, 1.0))
	for j in people.size():
		var g := float(run[j]["s"]) - s
		if j != i and g > 0.0 and g < 4.5 and absf(float(run[j]["x"]) - x) < 0.8 and float(run[j]["v"]) < float(r["v"]) + 0.4:
			tx = float(run[j]["x"]) + (1.3 if x > float(run[j]["x"]) or float(run[j]["x"]) < -W * 0.3 else -1.3)
	if tipo == "mtb":
		for q: Array in rocks:
			var g := float(q[0]) - s
			if g > 0.0 and g < 9.0 and absf(tx - float(q[1])) < 0.9:
				tx = float(q[1]) + (1.0 if float(q[1]) < 0.0 else -1.0)
	r["wx"] = clampf((tx - x) * 1.8, -2.6, 2.6)
	# Enquanto há distância para atacar, economiza energia no vácuo.
	if u < 0.70 and float(r["E"]) < 0.64 and absf(kk) < 0.12 and tipo == "bmx":
		for q: Dictionary in run:
			var gap := float(q["s"]) - s
			if gap > 2.5 and gap < 5.6 and absf(float(q["x"]) - x) < 1.2 and float(q["v"]) >= float(r["v"])-0.2:
				r["wx"] = (float(q["x"])-x) * 1.4
				break
	var left := 1.0 - u
	var go := float(r["E"]) > 0.06 and (left < 0.35 or float(r["E"]) > left * 0.9 + 0.1 or gun < 2.5)
	return [slope < -0.05 and sin(gun * 3.0 + i * 4.0) < 0.15 + pw * 0.95, go]


## Depois do resultado as bicicletas seguem rolando na reta de chegada.
func _after(dt: float) -> void:
	super._after(dt)
	if not draw_anim or run.is_empty() or state == "troca":
		return
	gun += dt
	for i in people.size():
		if float(run[i]["s"]) < L + 40.0:
			_move(i, dt)
			_place(i, dt)


func _heat_over() -> void:
	Sfx.stop_loops()
	for i in people.size():
		if float(run[i]["done"]) < 0.0:
			run[i]["rola"] = true
			run[i]["done"] = gun + (L - 14.0 - float(run[i]["s"])) / maxf(5.0, float(run[i]["v"]))
	var o := _order_idx()
	if tipo == "bmx" and heat == 0 and not ev.has("fase"):
		var pl := o.find(me) + 1
		if pl <= 4:
			state = "troca"
			cine.next_match(_final_bmx)
			return
		hud.say("FORA DA FINAL", "Passam os quatro primeiros", Hud.CORAL, 2.0)
	var rows: Array = []
	for i: int in o:
		var tt := float(run[i]["done"]) * clockK
		rows.append({"p": people[i], "valor": tt, "txt": Sport.fmt_time(tt, 3 if clockK < 2.0 else 0)})
	finish(rows, 1.6)


func _final_bmx() -> void:
	cine.troca()
	heat = 1
	last_place = 9
	_arm()
	for i in people.size():
		_reset(i)
		_place(i, 0.0)
	_cams()
	cam.cut(cam.pos, cam.at, cam.zoom)


# ------------------------------------------------------------------ corpo

func _place(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var s := float(r["s"])
	var x := float(r["x"])
	var y := float(r["y"])
	var nd: Node3D = r["n"]
	var t := _frame(s)
	var f := t.basis.z
	var steer := atan2(float(r["gx"]),maxf(float(r["v"]),3.0))*0.6
	var yaw := atan2(f.x,f.z) - steer
	var contact: Vector4
	if dt <= 0 or float(r["down"]) > 0 or not r.has("contact"):
		contact = _support(s,x,steer)
		r["contact"] = contact
	else:
		contact = r["contact"]
	var sl := tan(contact.y)
	var elapsed := float(r["contact_t"])
	var tilt := contact.y
	if r["ar"]:
		tilt = clampf(atan2(float(r["vy"]), maxf(float(r["v"]), 1.0)) * 0.8 + 0.08 - 0.38 * float(r["pitch"]), -0.79, 0.83)
		tilt = lerpf(float(r["tilt"]),tilt,1.0-exp(-dt*5.0))
	elif elapsed < 0.16:
		tilt += float(r["pitch_residual"])*(1.0-smoothstep(0.0,0.16,elapsed))
	r["tilt"] = tilt
	var floor_y := _clearance(contact,tilt)
	var o := _point(s,x,maxf(y,floor_y) if r["ar"] else floor_y)
	var kk := _sam(bermk, s)
	var lean := kk * (0.9 if tipo == "bmx" else 1.4) * clampf(float(r["v"]) / vmax, 0, 1) - float(r["gx"]) * -0.05
	var B := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -float(r["tilt"])) * Basis(Vector3.BACK, -lean)
	nd.transform = Transform3D(B, o)
	if not draw_anim:
		return
	var a := ath[i]
	var bike: Node3D = r["bike"]
	if float(r["down"]) > 0.0:
		var left := float(r["down"])
		var start := 1.7 - left
		var flat := Basis(Vector3.UP, yaw)
		var fall := (r["fall_tilt"] as Basis).slerp(flat, smoothstep(0.0, 0.18, start))
		nd.basis = B.slerp(fall, smoothstep(0.0, 0.48, left))
		var side := Transform3D(Basis(Vector3.BACK, 1.45), Vector3(0.7, 0.15, 0.6))
		var loose := (r["fall_bike"] as Transform3D).interpolate_with(side, smoothstep(0.0, 0.32, start))
		bike.transform = Transform3D.IDENTITY.interpolate_with(loose, smoothstep(0.0, 0.68, left))
		return
	var whip := lerpf(float(r["visual_whip"]),float(r["whip"]),1.0-exp(-dt*22.0))
	r["visual_whip"] = whip
	bike.transform = Transform3D(Basis(Vector3.UP,whip*0.9) * Basis(Vector3.BACK,whip*0.7),Vector3.ZERO)
	var v := float(r["v"])
	var pedal: bool = not r["ar"] and absf(sl) < 0.16 and float(r["done"]) < 0.0 and v > 0.4
	r["ph"] = float(r["ph"]) + (v * dt / (4.6 if tipo == "bmx" else 4.0) if pedal else 0.0)
	var ph := float(r["ph"])
	if not pedal:
		ph = Rider.coast(ph, dt)
		r["ph"] = ph
	# Ao levantar do selim e ao comprimir, as mãos e os pés continuam nas
	# mesmas referências de guidão e pedais. A cabeça compensa o giro do quadro.
	var lift := 1.0 if tipo == "bmx" or not pedal or sl > 0.1 else 0.25
	r["stand"] = lerpf(float(r["stand"]),lift,1.0-exp(-dt*8.0))
	var rig := Rider.cycle(a,ph,bk,float(r["stand"]),0.3,bike.basis)
	var pulse := elapsed * (10.0 if tipo == "mtb" else 13.0)
	var landing := 0.0 if r["ar"] else float(r["impact"])*pulse*exp(1.0-pulse)
	var compress := 0.08 if r["ar"] else float(r["low"])
	r["grip_load"] = lerpf(float(r["grip_load"]),compress,1.0-exp(-dt*16.0))
	var lo := clampf(float(r["grip_load"])*0.84+landing*0.68,0,1)
	rig["head"] += Vector3(rad_to_deg(tilt)*0.48-8.5*lo,0,0)
	rig["sh"] += Vector2.ONE * (5.0 * landing)
	rig["hip"] += Vector3(0,-0.02,0.115*float(r["pitch"])-0.10*float(r["brake"]))
	var k := a.hip_h / 0.95
	rig["hip"] = (rig["hip"] as Vector3) + Vector3(0, -0.24 * lo, -0.16 * lo - 0.10 * maxf(0.0, -float(r["tilt"]))) * k
	rig["rot"] = (rig["rot"] as Vector3) + Vector3(14.0 * lo, 0, 0)
	# O quadro inclina em torno do movimento central, debaixo das
	# pernas. O quadril acompanha parte da torção, o olhar fica na pista.
	var pivot := Vector3.UP * float(Gear.BIKES[bk]["bb"])
	bike.position = pivot - bike.basis * pivot
	for joint: String in ["fl", "fr", "hl", "hr"]:
		rig[joint] += bike.position
	rig.rot += Vector3(0, 18.0 * whip, 12.0 * whip)
	rig.spine += Vector3(0, -8.0 * whip, -5.0 * whip)
	rig.head += Vector3(0, -9.0 * whip, -6.0 * whip)
	if float(r["done"]) > 0.0 and int(r["place"]) > 0 and not r["ar"]:
		r["fim_t"] = float(r.get("fim_t", 0.0)) + dt
		Rider.chegada(a, rig, float(r["fim_t"]), 1.0 if int(r["place"]) == 1 else (0.5 if int(r["place"]) <= 3 else -0.5))
	a.set_rig(rig, 0.16)
	Gear.spin(bike, bk, float(r["roll"]), ph)


# ------------------------------------------------------------------ câmera, placar e robô

func _cams() -> void:
	var r: Dictionary = run[me]
	var s := float(r["s"])
	var x := float(r["x"])
	var g := _sam(prof, maxf(0.0, s - 5.5))
	var y := maxf(float(r["y"]), g)
	if state == "prontos":
		cam.to(_point(3.6, x - 2.6, float(r["y"]) + 1.0), _point(0.4, x, float(r["y"]) + 0.9), 46, 2.5)
		return
	if float(r["done"]) > 0.0:
		cam.to(_point(s + 5.0, x - 2.2, y + 1.6), _point(s, x, y + 1.0), 42, 2.5)
		return
	var v := float(r["v"])
	var q := _point(maxf(0.0, s - 5.6), x * 0.82, maxf(height(maxf(0.0, s - 5.6), x) + 1.5, float(r["y"]) + 1.75))
	if s < 5.6:
		q -= _frame(0.0).basis.z * (5.6 - s)
	cam.to(q, _point(s + 6.0, x * 0.85, lerpf(float(r["y"]), _sam(prof, s + 6.0), 0.5) + 0.7), 52 + v * 0.55, 7.0)


func _chase() -> Array:
	if phase == "intro" or run.is_empty():
		return []
	var f := _frame(float(run[me]["s"])).basis.z
	return [(run[me]["n"] as Node3D).global_position, atan2(f.x, f.z), 3.4, 1.8]


func _rows() -> Array:
	var rows: Array = []
	var o := _order_idx()
	var lead := float(run[o[0]]["s"])
	for i: int in o:
		var dn := float(run[i]["done"])
		var g := lead - float(run[i]["s"])
		rows.append({"p": people[i], "valor": 0.0, "txt": Sport.fmt_time(dn * clockK, 2 if clockK < 2.0 else 0) if dn > 0.0 else ("+%s m" % Sport.num(g, 0) if g > 0.6 else "")})
	return rows


func _hud(h: Hud) -> void:
	if phase == "intro" or run.is_empty():
		return
	var r: Dictionary = run[me]
	var dn := float(r["done"])
	h.board(fase_txt("SEMIFINAL" if heat == 0 else "FINAL") if tipo == "bmx" else str(ev["prova"]), _rows())
	h.clock(Sport.fmt_time((gun if dn < 0.0 else dn) * clockK, 1 if clockK < 2.0 else 0), "%d%%" % int(100.0 * clampf(float(r["s"]) / (L - 14.0), 0, 1)))
	if phase != "play":
		return
	if state == "prontos":
		if tipo == "bmx":
			h.ring(clampf(1.0 - gate_t / 1.2, 0.0, 1.0), gate_t < 0.05, "a", "Portão")
		return
	if dn > 0.0:
		return
	var x := h.W * 0.5
	h.bar(Rect2(x - 310, h.H - 112, 290, 16), float(r["E"]), Hud.TEAL if float(r["E"]) > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Energia")
	h.bar(Rect2(x + 20, h.H - 112, 290, 16), float(r["v"]) / (vmax * 1.15), Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Velocidade  %d km/h" % int(float(r["v"]) * 3.6))
	if r["ar"]:
		h.hint("{up}{down} nivela a bicicleta  ·  {x} + {left}{right} chicote  ·  solte antes de pousar", h.H - 50, 23)
	else:
		h.hint("{a} comprime e solta para saltar  ·  {b} pedala forte  ·  {l} freia  ·  {left}{right} linha", h.H - 50, 23)
		if float(r["draft"]) > 0.25:
			h.text(Vector2(x,h.H-176),"VÁCUO  ·  %d%% menos arrasto" % roundi(float(r["draft"])*29),22,Hud.TEAL,"texto_forte",0,4)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	if state == "prontos":
		return
	if gate_q == 0.0 and tipo == "bmx":
		Ctl.bot_btn["a"] = gun > 0.12
		return
	var r: Dictionary = run[me]
	var s := float(r["s"])
	var x := float(r["x"])
	var slope := (height(s + 1.0, x) - height(s + 0.2, x)) / 0.8
	Ctl.bot_btn["a"] = slope < -0.05 and not r["ar"]
	if slope > -0.12 and slope < 0.02:
		Ctl.bot_btn["a"] = Ctl.held("a") and not r["ar"]
	var keep: Variant = r["wx"]
	Ctl.bot_btn["b"] = _brain(me, r)[1]
	Ctl.bot_dir.x = clampf(float(r["wx"]) / 3.2, -1, 1)
	r["wx"] = keep
