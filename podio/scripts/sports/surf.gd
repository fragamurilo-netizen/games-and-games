extends Sport
## Surfe na onda do Swellborn. Três ondas, valem as duas melhores notas.
## O surfista anda na parede: d = metros à frente da espuma, col = altura no perfil da onda (menor é mais alto).

const LIP := 92.0
const LOW := 196.0

var mar: AguaSurf
var a: Athlete
var board: Node3D
var o: AguaMar.Onda
var st := "espera"                 # espera, remando, onda, voo, caiu, nota
var st_t := 0.0
var wave := 0
var d := 6.0
var col := 130.0
var ang := 0.0                     # 0 ao longo da onda, + para cima, - para baixo (graus); 180 volta para a espuma
var v := 8.0
var goofy := false
var pos := Vector3.ZERO
var last_pos := Vector3.ZERO
var bas := Basis.IDENTITY
var lean := 0.0
var crouch := 0.0
var tube := 0.0
var tricks: Array = []
var sum := 0.0
var scores: Array = []
var air := {}
var flow := 0.0
var cut := 0.0                     # quanto já virou para trás
var rivals: Array = []
var pop_q := 0.0
var xb := 0.0
var fall := {}
var foam: MeshInstance3D
var wake: Array = []                 # rastro: [x, coluna, idade], preso à água
var spray: GPUParticles3D
var ride_t := 0.0
var alt := 0.0                     # variação de altura recente, para bombear


func _setup() -> void:
	intro_len = 6.0
	hype_base = 0.3
	var ceu := Stage.sky(self, str(ev["p"].get("hora", "dia")), -28.0)
	mar = AguaSurf.novo(self, str(ev["p"].get("pico", "snapper")), {"sol": ceu["sun"], "altura": float(ev["p"].get("altura", 2.3)), "semente": rng.randi() % 1000})
	mar.sozinho = false
	a = ath[me]
	for i in ath.size():
		ath[i].visible = i == me
	goofy = rng.randf() < 0.5
	board = Gear.surfboard(Person.col(P()["pais"], 0))
	add_child(board)
	_wake_node()
	spray = Fx.burst(self, "agua", 60)
	_beach()
	for i in people.size():
		if i == me:
			rivals.append(0.0)
			continue
		var two: Array = []
		for k in 5:
			two.append(clampf(rng.randfn(3.2 + 5.4 * power(i), 1.1), 1.0, 9.9))
		two.sort()
		rivals.append(snappedf(two[4] + two[3], 0.01) - byd(2.2, 0.9, 0.0))
	_seek(true)
	_pose_paddle(0.0)


## Praia com barracas, torre de juízes e público de pé.
func _beach() -> void:
	var b := Build.new()
	var x0 := mar.mar.lado * 40.0
	var z0 := mar.mar.praia_z(x0) + 24.0
	var y0 := mar.mar.chao(x0, z0)
	b.color(Color("#e8ecf4"), 0.6)
	for sx: float in [-3.0, 3.0]:
		for sz: float in [-2.0, 2.0]:
			b.cyl(Vector3(x0 + sx, y0 - 1.0, z0 + sz), Vector3(x0 + sx, y0 + 7.0, z0 + sz), 0.10, 8)
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(x0, y0 + 3.2, z0), Vector3(6.6, 0.25, 4.6))
	b.box(Vector3(x0, y0 + 4.0, z0 - 2.2), Vector3(6.6, 1.2, 0.12))
	b.color(Stage.CORAL, 0.7)
	b.box(Vector3(x0, y0 + 7.1, z0), Vector3(7.4, 0.22, 5.4))
	for i in 9:
		var x := x0 + (i - 4) * 13.0
		if absf(x - x0) < 6.0:
			continue
		var z := mar.mar.praia_z(x) + 27.0
		var y := mar.mar.chao(x, z)
		b.color([Stage.VIOLET, Stage.CORAL, Color("#17c3b2"), Color("#ffd23d")][i % 4], 0.8)
		var top := Vector3(x, y + 3.6, z)
		for k in 4:
			var p := Vector3(x + (2.2 if k in [0, 1] else -2.2), y + 2.3, z + (2.2 if k in [1, 2] else -2.2))
			var q := Vector3(x + (2.2 if k in [0, 3] else -2.2), y + 2.3, z + (2.2 if k in [0, 1] else -2.2))
			b.quad(p, top, top, q)
			b.quad(q, top, top, p)
			b.cyl(Vector3(p.x, y - 0.5, p.z), p, 0.04, 6)
	add_child(b.node())
	var seats: Array = []
	for i in 240:
		var x := x0 + rng.randf_range(-70, 70)
		var z := mar.mar.praia_z(x) + rng.randf_range(13, 22)
		seats.append(Transform3D(Basis(Vector3.UP, PI + rng.randf_range(-0.4, 0.4)), Vector3(x, mar.mar.chao(x, z) - 0.02, z)))
	Stage.crowd(self, seats, 1.0, 7, true)
	var pal: Array = []
	for i in 34:
		var x := x0 + (i - 17) * 9.0 + rng.randf_range(-3, 3)
		var z := mar.mar.praia_z(x) + rng.randf_range(34, 58)
		pal.append(Vector3(x, mar.mar.chao(x, minf(z, mar.mar.praia_z(x) + 60.0)) - 0.2, z))
	Stage.trees(self, pal, "palmeira", 3)


## Acha a próxima onda de série e adianta o mar até ela chegar perto.
func _seek(first := false) -> void:
	o = null
	var n := 0
	while o == null and n < 2000:
		mar.avancar(0.2)
		o = mar.proxima()
		n += 1
	while mar.mar.t < o.chegada - (6.5 if first else 5.0):
		mar.avancar(0.12)
	st = "remando"
	st_t = 0.0
	d = 5.0
	col = 118.0
	ang = -20.0
	v = 4.0
	tricks = []
	sum = 0.0
	tube = 0.0
	crouch = 0.0
	pop_q = 0.0
	air = {}
	fall = {}
	ride_t = 0.0
	cut = 0.0
	wake.clear()
	(foam.mesh as ImmediateMesh).clear_surfaces()
	_place(1.0)
	cam.cut(_cam_pos(), pos)


func _play() -> void:
	Sfx.loop("mar", 0.8)
	hud.say("Onda 1 de 3", "Valem as duas melhores notas", Hud.GOLD, 2.2)


func lado() -> float:
	return float(mar.mar.lado)


func _tick(dt: float) -> void:
	st_t += dt
	mar.avancar(dt)
	xb = mar.x_da_quebra(o)
	match st:
		"remando": _paddle(dt)
		"onda": _ride(dt)
		"voo": _fly(dt)
		"caiu": _fallen(dt)
		"nota":
			if st_t > 3.4:
				if wave >= 3:
					_close()
				else:
					_seek()
					hud.say("Onda %d de 3" % (wave + 1), "", Hud.GOLD, 1.8)
	_wake(dt)
	mar.seguir(pos)
	cam.to(_cam_pos(), pos + Vector3(lado() * (1.2 if st != "caiu" else 0.0), 0.35, 0), 40, 5.0)


func _intro_cam(u: float) -> void:
	mar.avancar(1.0 / 60.0)
	if mar.mar.t > o.chegada - 4.4:
		mar.mar.t -= 1.0 / 60.0
	_place(0.0)
	mar.seguir(pos)
	cam.to(pos + Vector3(lerpf(-9, 5, u) * lado(), lerpf(5.5, 2.6, u), lerpf(16, 9, u)), pos + Vector3(0, 0.3, 0), 42, 3.0)


func _cam_pos() -> Vector3:
	var side := lado()
	var p := pos + Vector3(side * 4.2, 1.9, 8.4)
	if st == "onda" and tube > 0.15:
		p = pos + Vector3(side * 6.4, 0.7, 3.6)
	elif st == "voo":
		p = pos + Vector3(side * 3.4, 0.6, 8.8)
	p.y = maxf(p.y, mar.mar.altura_em(p.x, p.z) + 0.7)
	return p


# ------------------------------------------------------------------ remada e drop

func _phase() -> float:
	return mar.mar.estado(o, pos.x).p


func _paddle(dt: float) -> void:
	_place(dt)
	var ph := _phase()
	_pose_paddle(dt)
	if Ctl.hit("a") and ph > -1.6:
		# melhor hora: a parede armada, pouco antes de cair
		var e := absf(ph + 0.42)
		pop_q = 1.0 - clampf(e / 0.9, 0.0, 1.0)
		var nm := "DROP PERFEITO!" if pop_q > 0.8 else ("Bom drop" if pop_q > 0.45 else ("Cedo" if ph < -0.42 else "Atrasado"))
		hud.pop(nm, Hud.TEAL if pop_q > 0.45 else Hud.WHITE)
		_start(pop_q)
	elif ph > 0.55:
		hud.pop("ATRASOU O DROP", Hud.CORAL)
		_wipe("caldo no drop")


func _start(q: float) -> void:
	st = "onda"
	st_t = 0.0
	v = lerpf(6.6, 10.0, q)
	ang = -48.0
	d = maxf(3.5, (pos.x - xb) * lado())
	if q > 0.45:
		_add("Drop", 0.5 + q * 0.7)
	a.play("pulo_fim", {"blend": 0.15, "loop": false})
	Sfx.play("mergulho", 0.4)


# ------------------------------------------------------------------ na parede

func _ride(dt: float) -> void:
	ride_t += dt
	var dir := Vector2(Ctl.dir.x * lado(), Ctl.dir.y)      # x positivo = para onde a onda corre
	var was := pos
	var ph := _phase()
	# rumo: o direcional aponta para onde a prancha vai na parede
	var want := 6.0
	if dir.length() > 0.25:
		want = rad_to_deg(atan2(dir.y, dir.x))
	var dif_a := wrapf(want - ang, -180, 180)
	# virar para trás passa sempre por baixo (cutback pela base) ou pelo lábio (batida)
	var rate := lerpf(120.0, 205.0, clampf(v / 12.0, 0, 1)) * (0.8 + 0.4 * float(P()["forca"]))
	var turn := clampf(dif_a, -rate * dt, rate * dt)
	ang = wrapf(ang + turn, -180, 180)
	lean = lerpf(lean, clampf(turn / maxf(dt, 0.001) / 180.0, -1, 1), 1.0 - exp(-dt * 9.0))
	var up := sin(deg_to_rad(ang))
	var fw := cos(deg_to_rad(ang))
	# energia: descer acelera, subir freia; perto da espuma a parede é mais em pé e empurra mais
	var hold := Ctl.held("x")
	crouch = move_toward(crouch, 1.0 if hold else 0.0, dt * 5.0)
	var power_ := lerpf(11.2, 5.6, smoothstep(3.0, 17.0, d)) - 2.0 * crouch
	v += (power_ - v) * dt * 1.05 - up * 4.6 * dt - absf(lean) * 0.8 * dt
	v = clampf(v, 3.4, 14.5)
	var m0 := mar.lugar(o, pos.x, maxf(col - 2.0, 80.0))["pos"] as Vector3
	var m1 := mar.lugar(o, pos.x, col + 2.0)["pos"] as Vector3
	var per := maxf(m0.distance_to(m1) / 4.0, 0.012)
	col -= up * v * 0.95 * dt / per
	var x := pos.x + fw * v * 1.12 * dt * lado()
	pos.x = x
	d = (x - xb) * lado()
	# cutback: virou para a espuma e voltou
	if fw < -0.35:
		cut = maxf(cut, -fw)
	elif fw > 0.3 and cut > 0.0:
		if cut > 0.55 and d < 9.0:
			_add("Cutback" if cut < 0.92 else "Cutback completo", (0.9 + v * 0.07) * (0.7 + 0.5 * cut))
		cut = 0.0
	# lábio
	if col < LIP:
		col = LIP
		if up > 0.45 and Ctl.held("b") and v > 7.2:
			_launch(up)
			return
		if up > 0.25:
			var near := 1.0 - smoothstep(2.5, 10.0, d)
			var val := (0.7 + v * 0.10 * up) * (0.75 + 0.6 * near)
			if Ctl.held("a") or Ctl.hit("a"):
				_add("Batida no lábio" if near > 0.45 else "Rasgada", val * 1.35)
				ang = -52.0
				v += 1.6
			else:
				_add("Rasgada", val * 0.7)
				ang = -30.0
			_burst(0.9)
			cam.shake = maxf(cam.shake, 0.18)
	if col > LOW:
		col = LOW
		if ang < 0.0:
			ang = move_toward(ang, 0.0, dt * 260.0)
			v -= dt * 2.0
	# tubo e espuma
	ph = _phase()
	if ph > 0.92 and ph < 2.0 and col > 104.0 and col < 178.0:
		if crouch > 0.5:
			tube += dt
			Ctl.rumble(0.15, 0.25, 0.05)
			if tube > 0.25 and int(tube * 10.0) % 10 == 3:
				hype = 0.9
		elif tube <= 0.0 and ph > 1.12:
			hud.pop("O LÁBIO PEGOU", Hud.CORAL)
			_wipe("lábio")
			return
	elif tube > 0.0 and ph <= 0.92:
		if tube > 0.45:
			_add("Tubo" if tube < 1.6 else "TUBO PROFUNDO", 1.6 + tube * 1.9)
			cheer(0.95)
		tube = 0.0
	if ph > 1.9 or d < -7.5:
		_wipe("espuma")
		return
	if d > 30.0 or ride_t > 16.0 or mar.mar.estado(o, pos.x).H < 1.0:
		note("fim d=%.1f v=%.1f t=%.1f H=%.1f ang=%.0f col=%.0f" % [d, v, ride_t, mar.mar.estado(o, pos.x).H, ang, col])
		_finish_wave(true)
		return
	_place(dt)
	_pose_ride(dt)
	var sp := pos.distance_to(was) / maxf(dt, 0.001)
	if absf(lean) > 0.75 and v > 8.0 and int(ride_t * 60.0) % 14 == 0:
		_burst(0.45)
	flow = lerpf(flow, sp, 0.05)


func _wake_node() -> void:
	foam = MeshInstance3D.new()
	foam.mesh = ImmediateMesh.new()
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.top_level = true
	foam.extra_cull_margin = 500.0
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D espuma : repeat_enable, filter_linear_mipmap;
void fragment() {
	float e = texture(espuma, UV).r * 0.65 + texture(espuma, UV * 2.7 + 0.3).r * 0.35;
	float borda = 1.0 - abs(UV2.x);
	ALBEDO = vec3(0.95, 0.98, 1.0);
	EMISSION = vec3(0.22, 0.25, 0.27);
	ROUGHNESS = 0.8;
	ALPHA = clamp(smoothstep(0.72 - 0.42 * COLOR.a, 1.0 - 0.36 * COLOR.a, e + 0.22 * borda) * smoothstep(0.0, 0.55, borda) * smoothstep(0.0, 0.25, COLOR.a), 0.0, 0.85);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("espuma", AguaTexturas.mar("espuma"))
	foam.material_override = m
	add_child(foam)


## O rastro sobe com a água da parede, por isso guarda a coluna e não a posição.
func _wake(dt: float) -> void:
	if not visible_anim() or st == "remando":
		return
	if st == "onda" and ride_t > 0.1 and (wake.is_empty() or absf(float(wake[-1][0]) - pos.x) > 0.22 or absf(float(wake[-1][1]) - col) > 2.5):
		wake.append([pos.x - bas.z.x * 0.6, col, 0.0, 0.5 + 0.5 * absf(lean)])
	for q: Array in wake:
		q[2] = float(q[2]) + dt
		q[1] = maxf(float(q[1]) - dt * 9.0, 84.0)
	while wake.size() > 0 and (float(wake[0][2]) > 1.7 or wake.size() > 46):
		wake.pop_front()
	var im := foam.mesh as ImmediateMesh
	im.clear_surfaces()
	if wake.size() < 3:
		return
	var ps: Array[Vector3] = []
	var ns: Array[Vector3] = []
	for q: Array in wake:
		var l := mar.lugar(o, float(q[0]), float(q[1]))
		ps.append(l["pos"])
		ns.append(l["normal"])
	# curva fechada: suaviza o caminho para a fita não dobrar em bico
	for _k in 3:
		var sm := ps.duplicate()
		for i in range(1, ps.size() - 1):
			sm[i] = ps[i] * 0.5 + (ps[i - 1] + ps[i + 1]) * 0.25
		ps = sm
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in ps.size():
		var dd := ps[mini(i + 1, ps.size() - 1)] - ps[maxi(i - 1, 0)]
		var s := dd.cross(ns[i])
		s = s.normalized() if s.length_squared() > 1e-9 else Vector3.RIGHT
		var age := float(wake[i][2]) / 1.7
		var w := 0.10 + 0.55 * age
		var al := float(wake[i][3]) * (1.0 - age) * smoothstep(0.0, 4.0, float(i)) * smoothstep(0.0, 3.0, float(ps.size() - 1 - i))
		for k: float in [-1.0, 1.0]:
			im.surface_set_normal(ns[i])
			im.surface_set_color(Color(1, 1, 1, al))
			im.surface_set_uv(Vector2(float(wake[i][0]) * 0.35, float(wake[i][1]) * 0.012 + k * w * 0.35))
			im.surface_set_uv2(Vector2(k, 0))
			im.surface_add_vertex(ps[i] + s * k * w + ns[i] * 0.05)
	im.surface_end()


func _burst(k: float) -> void:
	if not visible_anim():
		return
	spray.amount_ratio = clampf(k, 0.2, 1.0)
	Fx.at(spray, pos - bas.z * 0.6, (Vector3.UP * 1.2 - bas.z * 0.6 + Vector3(0, 0, -0.5)).normalized())
	Sfx.play("mergulho", 0.2 + 0.3 * k, 1.5)


func _launch(up: float) -> void:
	st = "voo"
	st_t = 0.0
	var h := clampf((v * up - 4.2) * 0.26, 0.45, 1.9)
	var T := 2.0 * sqrt(2.0 * h / 9.8) + 0.12
	air = {"h": h, "T": T, "giro": 0.0, "v": v, "grab": false, "y0": pos.y, "ang": ang}
	_burst(1.0)
	Sfx.play("vento_passa", 0.7)
	hype = 0.9


func _fly(dt: float) -> void:
	var T := float(air["T"])
	var u := st_t / T
	air["giro"] = float(air["giro"]) + Ctl.dir.x * lado() * 520.0 * dt
	if Ctl.held("x"):
		air["grab"] = true
	pos.x += lado() * float(air["v"]) * 0.80 * dt
	d = (pos.x - xb) * lado()
	col = lerpf(LIP, 112.0, u)
	var q := mar.lugar(o, pos.x, col)
	var g: Vector3 = q["pos"]
	pos = Vector3(pos.x, g.y + 0.05 + float(air["h"]) * 4.0 * u * (1.0 - u), g.z)
	_orient(dt, Vector3.UP, 12.0 * (1.0 - 2.0 * u), float(air["giro"]))
	_pose_air()
	if u < 1.0:
		return
	var turns := absf(float(air["giro"])) / 180.0
	var off := absf(turns - roundf(turns))
	st = "onda"
	st_t = 1.0
	if off > byd(0.36, 0.28, 0.22) or _phase() > 1.0:
		hud.pop("NÃO FECHOU O AÉREO", Hud.CORAL)
		_wipe("aéreo")
		return
	var n := int(roundf(turns)) * 180
	var nm := "Aéreo" if n == 0 else ("Aéreo reverse" if n == 180 else "Aéreo %d" % n)
	_add(nm + (" com grab" if air["grab"] else ""), 1.6 + float(air["h"]) * 1.1 + n / 180.0 * 1.15 + (0.5 if air["grab"] else 0.0))
	ang = -35.0
	v = float(air["v"]) * 0.92
	_burst(0.9)
	cam.shake = 0.22
	cheer(0.85)


func _add(nm: String, val: float) -> void:
	var key := nm.split(" ")[0]
	var rep := 0
	for q: Dictionary in tricks:
		if str(q["n"]).split(" ")[0] == key:
			rep += 1
	val *= pow(0.62, rep)
	tricks.append({"n": nm, "v": val})
	sum += val
	note("%s %.2f (nota %.2f)" % [nm, val, _score()])
	if nm != "Drop":
		hud.pop(nm.to_upper(), Hud.GOLD if val > 1.6 else Hud.WHITE)
		hype = maxf(hype, clampf(0.4 + val * 0.2, 0, 1))


func _score() -> float:
	return snappedf(minf(10.0, 10.4 * (1.0 - exp(-sum / 9.4))), 0.01)


func _wipe(why: String) -> void:
	note("caiu: " + why)
	st = "caiu"
	st_t = 0.0
	fall = {"p": pos, "v": Vector3(lado() * v * 0.5, 2.2, 2.0), "g": rng.randf_range(200, 420)}
	sum *= 0.72
	cam.shake = 0.45
	Sfx.play("mergulho", 0.9)
	Sfx.aww(0.7)
	_burst(1.0)


func _fallen(dt: float) -> void:
	fall["v"] = (fall["v"] as Vector3) + Vector3(0, -9.8, 0) * dt
	var p: Vector3 = fall["p"] + (fall["v"] as Vector3) * dt
	var w := mar.mar.altura_em(p.x, p.z)
	if p.y < w - 0.2:
		p.y = lerpf(p.y, w - 0.35 + 0.1 * sin(st_t * 5.0), 1.0 - exp(-dt * 5.0))
		fall["v"] = Vector3((fall["v"] as Vector3).x * 0.95, 0, 3.2 * exp(-st_t))
	fall["p"] = p
	pos = p
	a.transform = Transform3D(Basis(Vector3.UP, st_t * 2.0) * Basis(Vector3.RIGHT, deg_to_rad(minf(st_t * float(fall["g"]), 260.0))), p)
	a.set_rig({"hip": Vector3(0, 0.1, 0), "spine": Vector3(30, 0, 0), "al": Vector3(120, 60, 0), "ar": Vector3(80, 80, 0), "tl": Vector3(50, 20, 0), "tr": Vector3(10, 20, 0), "kl": 60.0, "kr": 40.0}, 0.2)
	board.position = board.position.lerp(p + Vector3(1.2, 0.2, 0.6), 1.0 - exp(-dt * 3.0))
	board.position.y = maxf(board.position.y, mar.mar.altura_em(board.position.x, board.position.z))
	board.rotate(Vector3(0.3, 1, 0.2).normalized(), dt * 2.0 * exp(-st_t))
	if st_t > 1.8:
		_finish_wave(false)


func _finish_wave(clean: bool) -> void:
	if clean and tube > 0.45:
		_add("Tubo", 1.4 + tube * 1.6)
	if clean:
		sum *= 1.04
	wave += 1
	scores.append(_score())
	st = "nota"
	st_t = 0.0
	var s := _score()
	hud.say(Sport.num(s), "Nota da onda %d" % wave, Hud.GOLD if s >= 7.0 else Hud.WHITE, 3.0)
	note("onda %d nota %.2f" % [wave, s])
	Sfx.play("ui_ok")
	if s >= 6.5:
		cheer(1.0 if s >= 8.0 else 0.8)


func total() -> float:
	var q := scores.duplicate()
	q.sort()
	q.reverse()
	var r := 0.0
	for i in mini(2, q.size()):
		r += float(q[i])
	return r


func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var val: float = total() if i == me else float(rivals[i]) * [0.0, 0.52, 0.86, 1.0][wave]
		rows.append({"p": people[i], "valor": snappedf(val, 0.01), "txt": Sport.num(val)})
	return rank(rows)


func _close() -> void:
	if phase != "play":
		return
	finish(_table(), 2.0)


# ------------------------------------------------------------------ corpo e prancha

func _place(dt: float) -> void:
	if st == "remando":
		pos.x = xb + lado() * d if st_t > 0.0 else mar.x_da_quebra(o) + lado() * d
	var q := mar.lugar(o, pos.x, col)
	# descola da parede pela normal: com só um ajuste vertical a rabeta afundava na parte em pé
	var up := (q["normal"] as Vector3).normalized() * (0.13 if st != "remando" else 0.05)
	pos = Vector3(pos.x, (q["pos"] as Vector3).y + maxf(up.y, 0.03), (q["pos"] as Vector3).z + up.z)
	if st == "remando":
		_orient(dt, q["normal"], 0.0, 0.0)
	else:
		_orient(dt, q["normal"], 0.0, 0.0)


## Prancha: bico no rumo escolhido, deitada na parede e inclinada na curva.
func _orient(dt: float, n: Vector3, pitch: float, spin: float) -> void:
	n = n.normalized()
	if n.y < 0.12:
		n = Vector3(n.x, 0.12, n.z).normalized()
	var along := Vector3(lado(), 0, 0)
	along = (along - n * along.dot(n)).normalized()
	var upw := along.cross(n) * lado()
	if upw.y < 0.0:
		upw = -upw
	var an := deg_to_rad(ang)
	var f := along * cos(an) + upw * sin(an)
	if st == "remando":
		f = Vector3(lado() * 0.35, 0, 1.0)
		f = (f - n * f.dot(n)).normalized()
	elif st in ["onda", "voo"]:
		# a onda também leva o surfista para a praia
		f = (f + Vector3(0, 0, 0.35)).normalized()
		f = (f - n * f.dot(n)).normalized()
	var b := Basis(n.cross(f).normalized(), n, f).orthonormalized()
	b = b * Basis(Vector3.UP, deg_to_rad(-spin * lado())) * Basis(Vector3.RIGHT, deg_to_rad(-pitch)) * Basis(Vector3.BACK, -lean * 0.55 * lado())
	bas = b if dt <= 0.0 or dt >= 1.0 else bas.slerp(b, 1.0 - exp(-dt * (16.0 if st == "voo" else 11.0))).orthonormalized()
	board.transform = Transform3D(bas, pos)


func _pose_paddle(dt: float) -> void:
	var ph := st_t * 1.7
	var up := bas.y
	a.transform = Transform3D(bas, pos + up * 0.06 - bas.z * 0.15)
	var s := sin(ph * TAU * 0.5)
	a.set_rig({"hip": Vector3(0, 0.10, -0.10), "rot": Vector3(84, 0, 0), "spine": Vector3(-24, 0, 6 * s), "head": Vector3(-40, 0, 0),
		"al": Vector3(150 - 70 * (0.5 + 0.5 * s), 24, 0), "ar": Vector3(150 - 70 * (0.5 - 0.5 * s), 24, 0), "el": 30.0 + 40 * maxf(0, -s), "er": 30.0 + 40 * maxf(0, s), "tl": Vector3(-4, 5, 0), "tr": Vector3(-4, 5, 0), "kl": 6.0, "kr": 6.0}, 0.15 if dt > 0.0 else 0.0)


## Base de surfe: de lado na prancha, joelhos dobrados e braços abertos.
func _body(low: float, tw: float, tilt: float, arms: Array) -> void:
	var g := -1.0 if goofy else 1.0
	var f := bas.z
	var up := (bas.y * 0.72 + Vector3.UP * 0.28).normalized()
	up = up.rotated(f, -lean * 0.30 * lado())
	var x := f * g
	x = (x - up * x.dot(up)).normalized()
	var z := x.cross(up)
	a.transform = Transform3D(Basis(x, up, z).orthonormalized(), pos + bas.y * 0.05 - f * 0.12)
	var hk := a.hip_h / 0.95
	var inv := a.transform.affine_inverse()
	var ft := pos + bas.y * 0.125 + f * 0.30
	var bk := pos + bas.y * 0.125 - f * 0.50
	var lf := inv * (bk if goofy else ft)
	var rf := inv * (ft if goofy else bk)
	a.set_rig({"hip": Vector3(-0.04 * g, lerpf(0.76, 0.46, low) * hk, -0.05), "rot": Vector3(0, 0, 0), "spine": Vector3(lerpf(24, 46, low), tw * g, tilt * g), "head": Vector3(-14, 58 * g, 0),
		"hl": arms[0], "hr": arms[1], "fl": lf, "fr": rf, "flf": Vector3(0.45 * g, 0, 1), "frf": Vector3(0.15 * g, 0, 1), "flp": Vector3(0.35, 0.2, 1), "frp": Vector3(-0.35, 0.2, 1)}, 0.10)


func _pose_ride(_dt: float) -> void:
	var g := -1.0 if goofy else 1.0
	var w := sin(ride_t * 2.3) * 0.05
	var low := clampf(0.30 + 0.45 * absf(lean) + 0.60 * crouch + (0.12 if v > 9.0 else 0.0), 0.0, 1.0)
	var tw := lean * 34.0
	var hf := Vector3(0.62 * g, 1.12 - 0.36 * low + w - lean * 0.12, 0.34)
	var hb := Vector3(-0.60 * g, 1.22 - 0.36 * low - w + lean * 0.12, 0.26)
	if crouch > 0.5:
		hf = Vector3(0.50 * g, 0.70, 0.46)
		hb = Vector3(-0.50 * g, 0.86, 0.10)
	_body(low, tw, lean * 10.0, [hf, hb] if not goofy else [hb, hf])


func _pose_air() -> void:
	var g := -1.0 if goofy else 1.0
	var hf := Vector3(0.55 * g, 1.30, 0.20)
	var hb := Vector3(-0.60 * g, 1.40, 0.05)
	if air.get("grab", false):
		hb = Vector3(-0.05 * g, 0.16, 0.26)
	_body(0.85, 18.0, 0.0, [hf, hb] if not goofy else [hb, hf])


# ------------------------------------------------------------------ tela e robô

func _hud(h: Hud) -> void:
	if phase != "play":
		return
	h.name_card(P(), Sport.num(total()), "Onda %d de 3" % mini(wave + 1, 3))
	if st in ["onda", "voo", "caiu"]:
		h.clock(Sport.num(_score()), "NOTA PARCIAL")
		h.bar(Rect2(h.W * 0.5 - 150, h.H - 104, 300, 14), v / 14.5, Hud.TEAL, Vector2(0.50, 1.0), Vector2(-1, -1), "Velocidade")
	elif scores.size() > 0:
		var s := ""
		for q: float in scores:
			s += ("  ·  " if s != "" else "") + Sport.num(q)
		h.clock(Sport.num(total()), s)
	if st == "remando":
		var ph := _phase()
		h.ring(remap(ph, -2.4, -0.42, 0.0, 1.0), absf(ph + 0.42) < 0.42, "a", "Suba na prancha")
	elif st == "onda":
		if tube > 0.1:
			h.text(Vector2(h.W * 0.5, h.H * 0.24), "NO TUBO  %s s" % Sport.num(tube, 1), 40, Hud.GOLD, "destaque", 0, 6)
		elif _phase() > 0.35 and crouch < 0.5:
			h.hint("{x} abaixa para entrar no tubo", h.H * 0.26, 26)
		h.hint("{dir} aponta a prancha  ·  {a} bate no lábio  {b} segure no topo: aéreo  {x} tubo", h.H - 44, 22)
	elif st == "voo":
		h.hint("{left}{right} gira  ·  {x} agarra a prancha", h.H - 44, 24)
	elif st == "nota" and wave > 0:
		var rows := _table()
		for i in rows.size():
			rows[i]["pos"] = i + 1
		h.board("Bateria", rows, h.W - 440, 150)


var _bt := 0.0
var _bup := false
var _bair := false
func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"remando":
			Ctl.bot_btn["a"] = _phase() > -0.55 + rng.randfn(0, 0.05)
		"onda":
			_bt -= dt
			if col > 172.0:
				if not _bup:
					_bair = rng.randf() < 0.22 and v > 8.5
				_bup = true
			elif ang < -20.0 and col < 120.0:
				_bup = false
			var u := Vector2(0.62, 0.8) if _bup else Vector2(0.62, -0.75)
			if d < 2.2:
				u = Vector2(1.0, 0.05)
			elif d > 10.0 and _bup and col < 150.0:
				u = Vector2(-0.8, 0.2)
			Ctl.bot_dir = Vector2(u.x * lado(), u.y)
			Ctl.bot_btn["a"] = not _bair
			Ctl.bot_btn["b"] = _bair
			Ctl.bot_btn["x"] = _phase() > 0.55
		"voo":
			var g := absf(float(air["giro"]))
			var tgt := 360.0 if float(air["T"]) > 0.95 else 180.0
			Ctl.bot_dir = Vector2(lado() if g < tgt - 8.0 else 0.0, 0)
			Ctl.bot_btn["x"] = true
