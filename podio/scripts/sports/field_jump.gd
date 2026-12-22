extends FieldEvent
## Salto em distância, triplo, em altura e com vara.
## Corrida no ritmo, tecla certa na tábua e ângulo do salto.

const Z := 29.5                    # corredor no gramado, paralelo à reta
const BOARD := 16.0                # x da tábua ou do ponto de impulso
var kind := "distancia"
var fem := false
var st := ""                       # corre, voa, areia, espera
var s := 0.0                       # distância até a tábua (negativa antes)
var v := 0.0
var q := 0.7
var rh: Rhythm
var fly := 0.0
var fly_len := 1.0
var v0 := Vector3.ZERO
var p0 := Vector3.ZERO
var ang := 0.0
var hold := 0.0
var hopping := 0
var hop_q := 1.0
var hop_from := 0.0
var bar_h := 2.05
var bar: Node3D
var bar_vel := Vector3.ZERO
var bar_fall := false
var tent_h := 0                    # tentativas na altura atual
var pole: MeshInstance3D
var clear_h := 0.0
var cleared: Array = []            # altura e vara: melhor de cada um
var out: Array = []
var run_len := 32.0
var phase_q := 0.0
var step2 := false
var land_x := 0.0
var pit: Sand
var sand: GPUParticles3D


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	fem = ev["sexo"] == "f"
	Venues.athletics(self, str(ev["p"].get("ceu", "dia")))
	span = ev["p"]["faixa"]
	var tart := {"distancia": 1.24, "triplo": 1.24, "altura": 0.0, "vara": 1.24}[kind] as float
	if kind == "altura":
		Stage.patch(self, "tartan", PackedVector2Array([Vector2(-12, 4), Vector2(18, 4), Vector2(18, 33), Vector2(-12, 33)]), 0.02)
	else:
		Stage.ground(self, "tartan", Vector2(62, tart), Vector3(BOARD - 31 + (0.0 if kind != "triplo" else 0.0), 0.02, Z))
		Stage.lines(self, [["r", BOARD - 62, Z - tart * 0.5, BOARD, Z + tart * 0.5]], 0.05, Color.WHITE, 0.024)
	if kind in ["distancia", "triplo"]:
		var px := BOARD + (2.0 if kind == "distancia" else 13.0 if not fem else 11.0)
		if kind == "triplo":
			Stage.ground(self, "tartan", Vector2(px - BOARD, 1.24), Vector3((px + BOARD) * 0.5, 0.02, Z))
		pit = Sand.make(self, Rect2(px, Z - 1.45, 9.5, 2.9), 0.04, 0.0, 26, {"res": 0.022, "ondula": 0.012})
		Stage.hole(self, Rect2(px, Z - 1.45, 9.5, 2.9))
		var b := Build.new()
		b.color(Color("#f2f2f2"), 0.7)
		for sg: float in [-1.0, 1.0]:
			b.box(Vector3(px + 4.75, 0.04, Z + sg * 1.5), Vector3(9.6, 0.1, 0.1))
		b.box(Vector3(px + 9.5, 0.04, Z), Vector3(0.1, 0.1, 3.1))
		b.box(Vector3(BOARD - 0.1, 0.022, Z), Vector3(0.2, 0.03, 1.24))
		b.color(Color("#25c06a"), 0.7)
		b.box(Vector3(BOARD + 0.06, 0.024, Z), Vector3(0.1, 0.035, 1.24))
		add_child(b.node())
		for m in range(4, 19):
			var x := BOARD + m
			if x > px + 0.4 and x < px + 9.4:
				Stage.label(self, str(m), Vector3(x, 0.32, Z - 1.75), 0.34, Color.WHITE, Vector3.ZERO, "numero")
				Stage.lines(self, [["l", x, Z - 1.6, x, Z - 1.45]], 0.05, Color.WHITE, 0.05)
	else:
		_build_bar()
	_judge_people()
	var a := A()
	for i in ath.size():
		if i != me:
			ath[i].position = Vector3(BOARD - 14 - i * 1.1, 0, Z - 7.0 - (i % 2))
			ath[i].rotation.y = 0.4 * (i % 3) - 0.3
			ath[i].play(["parado", "parado", "falando"][i % 3])
	a.position = Vector3(BOARD - 30, 0, Z)
	a.rotation.y = PI / 2
	intro_len = 6.0


func _judge_people() -> void:
	sand = GPUParticles3D.new()
	sand.emitting = false
	sand.one_shot = true
	sand.amount = 70
	sand.lifetime = 0.7
	sand.explosiveness = 0.95
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.7, 1, 0)
	pm.spread = 38
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.6
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.5
	pm.color = Color("#d8bd84")
	sand.process_material = pm
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, 0.035)
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	bm.material = mt
	sand.draw_pass_1 = bm
	add_child(sand)


func _build_bar() -> void:
	var b := Build.new()
	var w := 2.0 if kind == "altura" else 2.2
	var bx := BOARD + (1.0 if kind == "altura" else 0.9)
	var H := 2.7 if kind == "altura" else 6.6
	b.color(Color("#e8e8ee"), 0.4)
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(bx, H * 0.5, Z + sg * (w + 0.12)), Vector3(0.07, H, 0.07))
		b.box(Vector3(bx, 0.03, Z + sg * (w + 0.12)), Vector3(0.9, 0.05, 0.4))
	b.color(Color("#2457c8"), 0.85)
	b.box(Vector3(bx + 2.1, 0.36, Z), Vector3(3.6, 0.7, 5.6) if kind == "altura" else Vector3(4.6, 0.8, 6.4))
	b.color(Color("#1a3f98"), 0.85)
	b.box(Vector3(bx + 2.1, 0.75, Z), Vector3(3.5, 0.08, 5.5) if kind == "altura" else Vector3(4.5, 0.1, 6.3))
	add_child(b.node())
	var c := Build.new()
	for i in 10:
		c.color(Hud.CORAL if i % 2 else Color.WHITE, 0.5)
		c.cyl(Vector3(0, 0, lerpf(-w - 0.05, w + 0.05, i / 10.0)), Vector3(0, 0, lerpf(-w - 0.05, w + 0.05, (i + 1) / 10.0)), 0.017, 8)
	bar = c.node()
	add_child(bar)
	bar.position = Vector3(bx, bar_h, Z)
	if kind == "vara":
		pole = MeshInstance3D.new()
		pole.material_override = Build.material()
		add_child(pole)


func _intro_cam(u: float) -> void:
	var a := A()
	cam.to(a.position + Vector3(4.6, 1.5, lerpf(2.2, 0.8, u)), a.position + Vector3(0, 1.15, 0), 36, 3.0)


func _play() -> void:
	if kind in ["altura", "vara"]:
		for p: Dictionary in people:
			cleared.append(0.0)
			out.append(false)
			marks.append([])
		var lo := float(ev["p"]["inicio"])
		bar_h = lo
		tries = 99
		acting = true
		_begin(0)
	else:
		super._play()


func _begin(_n: int) -> void:
	st = "corre"
	run_len = 34.0 if kind != "altura" else 16.0
	s = -run_len
	v = 0.0
	q = 0.7
	hold = 0.0
	fly = 0.0
	hopping = 0
	step2 = false
	slow = 1.0
	var a := A()
	a.hip_offset = Vector3.ZERO
	a.hip_turn = Quaternion.IDENTITY
	a.layers = {}
	a.ik = {}
	a.play("parado", {"blend": 0.0})
	rh = Rhythm.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}, _judge, 2.6)
	if bar != null:
		bar_fall = false
		bar.position = Vector3(BOARD + (1.0 if kind == "altura" else 0.9), bar_h, Z)
		bar.rotation = Vector3.ZERO
	_place_run()
	hype = 0.35
	Sfx.play("palmas_ritmo", 0.5)


func _judge(_n: Dictionary, qq: float, g: String) -> void:
	q = lerpf(q, qq, 0.16)
	if g in ["ruim", "perdeu"]:
		q = maxf(0.15, q - 0.02)
	else:
		rh.pos += clampf(rh.last_err * rh.freq, -0.3, 0.3) * -0.2
	Sfx.play("passo", 0.5)


func _curve_pos(x: float) -> Vector3:
	# corrida em curva do salto em altura
	if kind != "altura" or x > 0.0:
		return Vector3(BOARD + x, 0, Z)
	var u := clampf(-x / 16.0, 0, 1)
	return Vector3(BOARD + x * 0.86, 0, Z - 7.5 * u * u * 1.0)


func _place_run() -> void:
	var a := A()
	var p := _curve_pos(s)
	a.position = p
	var n := _curve_pos(s + 0.2) - p
	a.rotation.y = atan2(n.x, n.z)


func top_speed() -> float:
	var m := {"distancia": 10.9, "triplo": 10.6, "altura": 7.9, "vara": 9.9}[kind] as float
	return m * (0.87 if fem else 1.0) * (0.66 + 0.34 * q) * (0.985 + 0.03 * float(P()["forca"]))


func _tick(dt: float) -> void:
	if pit != null:
		pit.track(ath, dt)
	if bar_fall and bar != null:
		bar_vel.y -= 9.8 * dt
		bar.position += bar_vel * dt
		bar.rotation.x += dt * 1.6
		if bar.position.y < 0.85:
			bar.position.y = 0.85
			bar_vel = Vector3.ZERO
			bar_fall = false
	match st:
		"corre":
			_run(dt)
		"voa":
			if kind == "vara":
				_vault(dt)
			elif kind == "altura":
				_flop(dt)
			else:
				_jump(dt)
		_:
			fly += dt
	_cams()


func _run(dt: float) -> void:
	v = lerpf(v, top_speed(), 1.0 - exp(-dt * 0.95))
	s += v * dt
	var a := A()
	rh.freq = clampf(v / (Clips.stride("corrida") * a.hip_h * 0.5), 2.2, 4.4)
	rh.step(dt)
	_place_run()
	a.run_at(v)
	if a.clip == "corrida":
		a.speed = 0.0
		a.clip_t = fposmod(rh.pos * 0.5 + 0.18, 1.0) * Clips.length("corrida")
	if kind == "vara":
		_carry()
	if kind == "altura":
		a.layers[0] = Vector3(0, 0, 0)
		a.hip_turn = Quaternion(Vector3.FORWARD, -0.22 * smoothstep(-9.0, -2.0, s))
	if Ctl.hit("a") and s > -9.0:
		_takeoff()
	elif s > 0.35 and kind in ["distancia", "triplo"]:
		st = "espera"
		a.run_at(4.0)
		done(-1.0)
	elif s > 0.6:
		st = "espera"
		a.play("parado")
		_miss("PASSOU DO PONTO")


func _takeoff() -> void:
	var a := A()
	st = "voa"
	fly = 0.0
	hold = 0.0
	ang = 0.0
	phase_q = clampf(1.0 - absf(s + 0.25) / 1.6, 0.0, 1.0)
	p0 = a.position
	Sfx.play("passo", 1.0, 0.8)
	if kind in ["distancia", "triplo"]:
		if s > 0.02:
			st = "espera"
			a.play("salto_corrida", {"loop": false})
			after(0.5, func() -> void: a.play("andar"))
			done(-1.0)
			return
		a.play_keys(_jump_keys(), {"blend": 0.1})
		_launch(21.0, 1.0)
	elif kind == "altura":
		a.hip_turn = Quaternion.IDENTITY
		a.play_keys(FLOP, {"blend": 0.12})
	else:
		a.ik = {}
		phase_q = clampf(1.0 - absf(s + 0.3) / 1.9, 0.0, 1.0)
		hud.pop("ENCAIXE PERFEITO" if phase_q > 0.75 else ("BOM ENCAIXE" if phase_q > 0.4 else "ENCAIXE RUIM"), Hud.TEAL if phase_q > 0.75 else Hud.GOLD)
		Sfx.play("barra", 0.7)


# ------------------------------------------------------------------ distância e triplo

func _launch(deg: float, k: float) -> void:
	var a := A()
	var r := deg_to_rad(deg)
	var vv := v * k
	v0 = Vector3(vv * cos(r) * 0.94, vv * sin(r) * 0.93, 0)
	p0 = a.position
	fly = 0.0
	# da altura do quadril em pé até o agachado na areia
	var drop := 0.42 if (kind == "distancia" or hopping == 2) else 0.05
	fly_len = (v0.y + sqrt(v0.y * v0.y + 2.0 * 9.81 * drop)) / 9.81


func _jump_keys() -> Array:
	var T := 0.86
	return [
		[0.0, {"rot": Vector3(-6, 0, 0), "spine": Vector3(-4, 0, 0), "al": Vector3(150, 20, 0), "el": 30.0, "ar": Vector3(-30, 20, 0), "er": 40.0, "tl": Vector3(-25, 2, 0), "kl": 12.0, "tr": Vector3(82, 2, 0), "kr": 85.0}],
		[T * 0.35, {"rot": Vector3(-12, 0, 0), "spine": Vector3(-16, 0, 0), "al": Vector3(172, 25, 0), "el": 15.0, "ar": Vector3(165, 25, 0), "er": 15.0, "tl": Vector3(-22, 5, 0), "kl": 70.0, "tr": Vector3(-10, 5, 0), "kr": 65.0}],
		[T * 0.72, {"rot": Vector3(8, 0, 0), "spine": Vector3(34, 0, 0), "al": Vector3(120, 12, 0), "el": 10.0, "ar": Vector3(120, 12, 0), "er": 10.0, "tl": Vector3(92, 6, 0), "kl": 40.0, "tr": Vector3(92, 6, 0), "kr": 40.0}],
		[T, {"rot": Vector3(-14, 0, 0), "spine": Vector3(48, 0, 0), "al": Vector3(70, 14, 0), "el": 8.0, "ar": Vector3(70, 14, 0), "er": 8.0, "tl": Vector3(104, 7, 0), "kl": 14.0, "tr": Vector3(104, 7, 0), "kr": 14.0}],
	]


func _jump(dt: float) -> void:
	var a := A()
	fly += dt
	var last := kind == "distancia" or hopping == 2
	if fly < 0.22 and hopping == 0:
		# segurar a tecla abre o ângulo: ideal perto de 21 graus
		if Ctl.held("a"):
			hold += dt
		var want := 13.0 + hold / 0.22 * 17.0
		var r := deg_to_rad(want)
		ang = want
		v0.y = v * sin(r) * 0.93
		v0.x = v * cos(r) * 0.94
		var drop := 0.42 if last else 0.05
		fly_len = (v0.y + sqrt(v0.y * v0.y + 2.0 * 9.81 * drop)) / 9.81
	a.key_speed = 0.86 / maxf(fly_len, 0.2)
	if not last and Ctl.hit("a") and fly > fly_len * 0.4:
		var e := absf(fly_len - fly)
		hop_q = clampf(1.0 - e / 0.22, 0.0, 1.0)
		step2 = true
		hud.pop("PERFEITO" if hop_q > 0.7 else ("BOM" if hop_q > 0.3 else "CEDO"), Hud.TEAL if hop_q > 0.7 else Hud.GOLD)
	var y := v0.y * fly - 4.905 * fly * fly
	a.position = p0 + Vector3(v0.x * fly, y, 0)
	if fly >= fly_len:
		if not last:
			hopping += 1
			a.position.y = 0.0
			Sfx.play("passo", 1.0, 0.7)
			var k := hop_q if step2 else 0.0
			step2 = false
			hop_q = 0.0
			v *= 0.93 + 0.062 * k
			a.play_keys(_jump_keys(), {"blend": 0.09})
			_launch(15.5 + 3.0 * k if hopping == 1 else 19.5 + 3.5 * k, 1.0)
			return
		a.position.y = -0.0
		land_x = a.position.x
		st = "areia"
		fly = 0.0
		a.play_keys([[0.0, {"hip": Vector3(0, 0.52, -0.1), "rot": Vector3(-20, 0, 0), "spine": Vector3(50, 0, 0), "al": Vector3(70, 14, 0), "ar": Vector3(70, 14, 0), "tl": Vector3(112, 8, 0), "kl": 60.0, "tr": Vector3(112, 8, 0), "kr": 60.0}],
			[0.3, {"hip": Vector3(0, 0.24, 0.35), "rot": Vector3(5, 0, 0), "spine": Vector3(45, 0, 0), "al": Vector3(80, 20, 0), "ar": Vector3(80, 20, 0), "tl": Vector3(112, 10, 0), "kl": 125.0, "tr": Vector3(112, 10, 0), "kr": 125.0}],
			[1.1, {"hip": Vector3(0, 0.95, 0.75), "rot": Vector3(10, 0, 0), "spine": Vector3(10, 0, 0), "al": Vector3(20, 10, 0), "ar": Vector3(20, 10, 0), "tl": Vector3(20, 3, 0), "kl": 20.0, "tr": Vector3(-5, 3, 0), "kr": 10.0}]], {"blend": 0.06})
		sand.position = Vector3(land_x + 0.35, 0.05, Z)
		sand.restart()
		if pit != null:
			for sg: float in [-1.0, 1.0]:
				pit.dent(Vector3(land_x + 0.42, 0, Z + sg * 0.11), PI * 0.5, 0.075, 0.14, 0.10, 0.4)
			pit.dent(Vector3(land_x + 0.80, 0, Z), PI * 0.5, 0.21, 0.34, 0.085, 0.55)
			pit.puff(Vector3(land_x + 0.5, 0, Z), Vector3(0.8, 0.9, 0.2).normalized())
			pit.puff(Vector3(land_x + 0.6, 0, Z), Vector3(0.8, 0.9, -0.2).normalized())
		Sfx.play("bracada", 0.9, 0.6)
		cam.shake = 0.35
		slow = 1.0
		# marca do calcanhar: pés à frente do quadril menos o desconto da tábua
		var d := land_x + 0.42 - BOARD
		after(0.5, func() -> void:
			done(d, "Ângulo %d°, tábua a %d cm" % [int(ang), int(absf(p0_board) * 100)] if kind == "distancia" else "Tábua a %d cm" % int(absf(p0_board) * 100))
			A().play("comemorar_pulo" if d > float(span[0]) else "parado", {"blend": 0.4}))
	elif fly > fly_len * 0.35 and last:
		slow = 0.55


var p0_board: float:
	get:
		return s


# ------------------------------------------------------------------ altura

const FLOP := [
	[0.0, {"rot": Vector3(-10, 0, 0), "spine": Vector3(-6, 0, 0), "al": Vector3(160, 15, 0), "ar": Vector3(150, 15, 0), "tl": Vector3(-12, 2, 0), "kl": 6.0, "tr": Vector3(95, 0, 0), "kr": 100.0}],
	[0.25, {"rot": Vector3(-25, 120, 0), "spine": Vector3(-12, 0, 0), "al": Vector3(150, 30, 0), "ar": Vector3(120, 40, 0), "tl": Vector3(10, 4, 0), "kl": 30.0, "tr": Vector3(60, 5, 0), "kr": 80.0}],
	[0.45, {"rot": Vector3(-82, 176, 0), "spine": Vector3(-38, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(20, 25, 0), "ar": Vector3(20, 25, 0), "tl": Vector3(-14, 14, 0), "kl": 80.0, "tr": Vector3(-14, 14, 0), "kr": 80.0}],
	[0.62, {"rot": Vector3(-112, 180, 0), "spine": Vector3(-10, 0, 0), "head": Vector3(25, 0, 0), "al": Vector3(30, 50, 0), "ar": Vector3(30, 50, 0), "tl": Vector3(60, 10, 0), "kl": 30.0, "tr": Vector3(60, 10, 0), "kr": 30.0}],
	[0.95, {"rot": Vector3(-98, 180, 0), "spine": Vector3(25, 0, 0), "head": Vector3(30, 0, 0), "al": Vector3(20, 70, 0), "ar": Vector3(20, 70, 0), "tl": Vector3(92, 12, 0), "kl": 30.0, "tr": Vector3(92, 12, 0), "kr": 30.0}],
]


func _flop(dt: float) -> void:
	var a := A()
	fly += dt
	if fly < 0.26 and Ctl.held("a"):
		hold += dt
	if fly >= 0.26 and hop_from == 0.0:
		hop_from = 1.0
	var hold_q := clampf(1.0 - absf(hold - 0.2) / 0.16, 0.0, 1.0)
	# altura do quadril no ponto mais alto
	var reach := (1.98 if not fem else 1.68) + 0.2 * phase_q + 0.13 * hold_q + 0.2 * (q - 0.5) + 0.05 * float(P()["forca"]) + byd(0.05, 0.0, -0.03)
	var base := a.hip_h
	var top := reach + 0.1 - base
	var tup := 0.45
	var u := fly / tup
	var y := top * (1.0 - (1.0 - u) * (1.0 - u))
	if u > 1.0:
		y = top - 4.905 * pow(fly - tup, 2.0)
	var x := lerpf(0.0, 1.0 - s, u) if u < 1.0 else (1.0 - s) + (fly - tup) * 3.0
	a.position = p0 + Vector3(x, y, lerpf(0.0, 0.0, u))
	a.rotation.y = lerp_angle(a.rotation.y, PI / 2, 0.2)
	if u > 0.55 and u < 1.5:
		slow = 0.4
	else:
		slow = 1.0
	if u >= 1.0 and not step2:
		step2 = true
		if reach < bar_h:
			bar_fall = true
			bar_vel = Vector3(1.2, 0.6, 0)
			Sfx.play("barra", 0.8, 1.4)
	if a.position.y + base < 1.0 and u > 1.2:
		a.position.y = 1.0 - base
		st = "colchao"
		Sfx.play("queda", 0.7)
		slow = 1.0
		_height_result(reach >= bar_h)
	hop_from = reach


# ------------------------------------------------------------------ vara

func _carry() -> void:
	var a := A()
	var u := smoothstep(-7.0, -0.5, s)
	var hr := Vector3(-0.28, lerpf(0.95, 1.75, u), lerpf(-0.25, 0.1, u))
	var hl := Vector3(0.12, lerpf(1.15, 1.75, u), lerpf(0.42, 0.62, u))
	a.ik = {"mao_d": {"pos": hr}, "mao_e": {"pos": hl}}
	a.grip = [1.0, 1.0]
	var g0 := a.transform * hr
	var g1 := a.transform * hl
	var d := (g1 - g0).normalized()
	_draw_pole([g0 - d * 0.35, g0 + d * 4.4])


func _draw_pole(pts: Array) -> void:
	var b := Build.new()
	b.color(Color("#ffd23d"), 0.35)
	b.tube(pts, 0.02, 7)
	pole.mesh = b.mesh()


func _vault(dt: float) -> void:
	# apoio na caixa (x = BOARD + 0.55); vara entorta e devolve; o corpo sobe pendurado
	var a := A()
	fly += dt
	var T := 1.45
	var u := fly / T
	var box := Vector3(BOARD + 0.55, 0.0, Z)
	var ring_t := 0.72
	if not step2 and u > 0.3 and Ctl.hit("a"):
		step2 = true
		hop_q = clampf(1.0 - absf(u - ring_t) / 0.2, 0.0, 1.0)
		hud.pop("IMPULSÃO PERFEITA" if hop_q > 0.75 else ("BOA IMPULSÃO" if hop_q > 0.35 else "FORA DE HORA"), Hud.TEAL if hop_q > 0.75 else Hud.GOLD)
	var hq := hop_q if step2 else 0.0
	var reach := (4.75 if not fem else 3.85) + 0.55 * phase_q + 1.0 * (q - 0.5) + 0.42 * hq + 0.12 * float(P()["forca"]) + byd(0.12, 0.0, -0.08)
	var L := reach * 0.84
	var hipw: Vector3
	var rig := {}
	var grip_pt: Vector3
	if u < 0.82:
		var k := u / 0.82
		var th := lerpf(deg_to_rad(38), deg_to_rad(91), smoothstep(0.0, 1.0, k))
		var bend := sin(PI * clampf(k * 1.05, 0, 1)) * 0.3
		var len := L * (1.0 - bend)
		grip_pt = box + Vector3(-cos(th) * len, sin(th) * len, 0)
		var inv := smoothstep(0.35, 0.95, k)
		var rot := lerpf(5.0, -168.0, inv)
		# quadril pendurado das mãos: vai de baixo para cima
		var ha := lerpf(-1.15, 0.72, smoothstep(0.3, 1.0, k))
		hipw = grip_pt + Vector3(lerpf(-0.45, 0.12, k) - 0.25 * sin(PI * inv), ha, 0)
		var tuck := sin(PI * inv)
		rig = {"rot": Vector3(rot, 0, 0), "spine": Vector3(28 * tuck, 0, 0), "tl": Vector3(lerpf(-10, 30, k) + 85 * tuck, 3, 0), "kl": lerpf(8, 4, k) + 35 * tuck, "tr": Vector3(lerpf(70, 20, k) + 60 * tuck, 3, 0), "kr": lerpf(80, 4, k)}
		var mid := box.lerp(grip_pt, 0.5) + Vector3(-sin(th) * 0.4, -0.2, 0).normalized() * bend * L * 1.15
		var pts: Array = []
		for i in 13:
			var w := i / 12.0
			pts.append(box * (1 - w) * (1 - w) + mid * 2 * w * (1 - w) + grip_pt * w * w)
		pts.append(grip_pt + (grip_pt - (pts[-2] as Vector3)).normalized() * 0.3)
		_draw_pole(pts)
	else:
		var tt := (u - 0.82) * T
		var top := reach + 0.12
		var start := L + 0.72
		var tup := 0.3
		var y := top - (top - start) * pow(1.0 - minf(tt / tup, 1.0), 2.0)
		if tt > tup:
			y = top - 4.905 * pow(tt - tup, 2.0)
		hipw = box + Vector3(lerpf(0.1, 0.42, minf(tt / tup, 1)) + maxf(0, tt - tup) * 1.5, y, 0)
		var over := smoothstep(0.0, tup * 1.2, tt)
		var fall := smoothstep(tup * 1.3, tup + 0.75, tt)
		# por cima da barra de barriga para baixo, depois cai de costas
		rig = {"rot": Vector3(lerpf(lerpf(-168, -262, over), -450, fall), 0, 0), "spine": Vector3(lerpf(10, 40, over) - 30 * fall, 0, 0), "tl": Vector3(lerpf(10, 60, over), 4, 0), "kl": 10.0 + 40 * fall, "tr": Vector3(lerpf(10, 60, over), 4, 0), "kr": 10.0 + 40 * fall,
			"al": Vector3(lerpf(120, 60, over), 20 + 40 * fall, 0), "ar": Vector3(lerpf(120, 60, over), 20 + 40 * fall, 0), "el": 20.0, "er": 20.0}
		# a vara cai para trás
		var pa := lerpf(PI / 2, PI * 0.85, clampf(tt * 0.9, 0, 1))
		_draw_pole([box, box + Vector3(cos(pa), sin(pa), 0) * (L + 0.3)])
		if tt > tup and not bar_fall and reach < bar_h and not has_meta("caiu"):
			set_meta("caiu", true)
			bar_fall = true
			bar_vel = Vector3(1.0, 0.4, 0)
			Sfx.play("barra", 0.8, 1.4)
	slow = 0.5 if u > 0.7 and u < 1.15 else 1.0
	a.position = Vector3(hipw.x, hipw.y - a.hip_h, hipw.z)
	a.rotation.y = PI / 2
	if u < 0.82:
		var inv2 := a.transform.affine_inverse()
		rig["hr"] = inv2 * (grip_pt + Vector3(0, 0.0, -0.02))
		rig["hl"] = inv2 * (grip_pt + Vector3(0.1, -0.42, 0.02))
	a.set_rig(rig, 0.12)
	if hipw.y < 1.05 and u > 1.0:
		st = "colchao"
		a.position.y = 1.0 - a.hip_h
		slow = 1.0
		Sfx.play("queda", 0.8)
		remove_meta("caiu") if has_meta("caiu") else null
		_height_result(reach >= bar_h)


# ------------------------------------------------------------------ altura e vara: regras

func _miss(note: String) -> void:
	hud.say(note, "", Hud.CORAL, 1.6)
	_height_result(false)


func _height_result(okk: bool) -> void:
	acting = false
	fly = 0.0
	if okk:
		cleared[me] = bar_h
		tent_h = 0
		hud.say(Sport.num(bar_h) + " m", "PASSOU!", Hud.GOLD, 2.0)
		cheer(clampf(inverse_lerp(float(span[0]), float(span[1]), bar_h) + 0.3, 0.3, 1.0))
		Sfx.play("perfeito", 0.6)
	else:
		tent_h += 1
		if hud._msgs.is_empty():
			hud.say("DERRUBOU", "%dª falha em %s m" % [tent_h, Sport.num(bar_h)], Hud.CORAL, 2.0)
		Sfx.aww(0.7)
	after(3.0, _next_height)


func _rival_height(i: int) -> void:
	# cada rival passa enquanto a altura está dentro do alcance dele hoje
	if out[i]:
		return
	if not people[i].has("alcance"):
		people[i]["alcance"] = lerpf(float(span[0]), float(span[1]), clampf((power(i) - 0.35) / 0.65 + rng.randfn(-0.05, 0.1), 0, 1.1))
	if bar_h <= float(people[i]["alcance"]):
		cleared[i] = bar_h
	else:
		out[i] = true


func _next_height() -> void:
	if tent_h == 0:
		for i in people.size():
			if i != me:
				_rival_height(i)
		var st1 := float(ev["p"]["passo"])
		bar_h = snappedf(bar_h + st1 * (1.0 if bar_h < float(span[1]) else 0.5), 0.01)
	elif tent_h >= 3:
		# acabou para o jogador; os outros seguem
		while out.count(true) < people.size() - 1:
			for i in people.size():
				if i != me:
					_rival_height(i)
			bar_h += float(ev["p"]["passo"])
			if bar_h > 9.0:
				break
		finish(_height_rows(), 0.6)
		return
	acting = true
	attempt += 1
	_begin(attempt)


func _height_rows() -> Array:
	var rows: Array = []
	for i in people.size():
		rows.append({"p": people[i], "valor": float(cleared[i]) + float(people[i]["forca"]) * 0.001, "txt": Sport.num(cleared[i]) if float(cleared[i]) > 0 else "sem marca"})
	return Sport.rank(rows)


# ------------------------------------------------------------------ câmera e grafismo

func _cams() -> void:
	var a := A()
	var p := a.position
	if st == "corre":
		var u := smoothstep(-20.0, -2.0, s)
		if kind == "altura":
			cam.to(Vector3(BOARD - 7.5, 2.4, Z + 9.5), Vector3(lerpf(p.x, BOARD, 0.5), 1.3, lerpf(p.z, Z, 0.5)), 44, 3.0)
		else:
			cam.to(p + Vector3(lerpf(-5.2, 3.2, u), lerpf(2.3, 1.9, u), lerpf(3.2, 6.6, u)), p + Vector3(lerpf(4.0, 1.6, u), 1.0, 0), 46, 4.0)
	elif kind in ["distancia", "triplo"]:
		var x := maxf(p.x, BOARD)
		if st == "areia" or st == "espera":
			cam.to(Vector3(x + 3.2, 1.5, Z + 4.4), Vector3(x + 0.2, 0.7, Z), 40, 3.0)
		else:
			cam.to(Vector3(x + 1.8, 1.7, Z + 6.6), Vector3(x + 0.8, 1.0, Z), 46, 7.0)
	elif kind == "altura":
		cam.to(Vector3(BOARD - 2.4, 2.3, Z + 5.0), Vector3(BOARD + 0.9, 1.55, Z), 44, 4.0)
	else:
		var y := p.y + a.hip_h
		cam.to(Vector3(BOARD - 4.8, 2.0 + y * 0.4, Z + 8.5), Vector3(BOARD + 0.6, maxf(1.4, y * 0.85), Z), 46, 5.0)


func _hud(h: Hud) -> void:
	if phase != "play":
		if phase == "fim":
			h.board(str(ev["prova"]), results)
		return
	if kind in ["altura", "vara"]:
		h.board(str(ev["prova"]), _height_rows())
		h.clock(Sport.num(bar_h) + " m", "Falhas: %d de 3" % tent_h)
	else:
		draw_board(h)
	if st == "corre":
		rh.draw(h, h.H - 128)
		h.ring(1.0 - (-s - 0.25) / 8.0, absf(s + 0.25) < 0.45, "a", "SALTE")
		h.hint({"distancia": "Alterne {left} {right} · {a} na tábua, segure um pouco para subir", "triplo": "Alterne {left} {right} · {a} na tábua e em cada apoio", "altura": "Alterne {left} {right} · {a} no ponto e segure meio segundo", "vara": "Alterne {left} {right} · {a} encaixa a vara, {a} de novo no alto"}[kind], h.H - 50, 24)
		h.bar(Rect2(h.W - 348, 250, 300, 14), v / (11.6 if kind != "altura" else 8.4), Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Velocidade %s km/h" % Sport.num(v * 3.6, 1))
	elif st == "voa":
		if kind in ["distancia", "altura"] and fly < 0.4:
			h.bar(Rect2(h.W * 0.5 - 180, h.H - 150, 360, 22), clampf(hold / 0.3, 0, 1), Hud.TEAL, Vector2(0.35, 0.95) if kind == "distancia" else Vector2(0.4, 0.95), Vector2(0.5, 0.72) if kind == "distancia" else Vector2(0.55, 0.8), "Segure {0}".format([Ctl.label("a")]))
		elif kind == "triplo" and hopping < 2 and fly_len > 0:
			h.ring(fly / fly_len, absf(fly - fly_len) < 0.09, "a", ["PASSO", "SALTO"][hopping])
		elif kind == "vara" and not step2:
			h.ring(fly / 1.45 / 0.72, absf(fly / 1.45 - 0.72) < 0.07, "a", "EMPURRE")


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	if st == "corre":
		rh.bot(0.8, rng)
		Ctl.bot_btn["a"] = s > -0.52
	elif st == "voa":
		match kind:
			"distancia": Ctl.bot_btn["a"] = hold < 0.12
			"altura": Ctl.bot_btn["a"] = hold < 0.19
			"triplo": Ctl.bot_btn["a"] = fly > fly_len - 0.03
			"vara": Ctl.bot_btn["a"] = fly / 1.45 > 0.7 and not step2
