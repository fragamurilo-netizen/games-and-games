class_name Surfing
extends FieldEvent
## Surfe em Teahupoo, com a água do Swellborn. Cada bateria dá quatro ondas; valem as duas melhores (0 a 10 cada),
## como no formato olímpico. {a} fica em pé na hora da queda. Na onda: {up} sobe, {down} desce, {left}{right} aperta
## ou solta o ritmo. No alto, {a} bate no lábio, {x} decola num aéreo. Perto da espuma, {b} se encolhe para o tubo.

const CREST := 98.0                # colunas da parede: crista, meio e cavado
const TROUGH := 196.0
const STANCE := {"hip": Vector3(0, 0.72, 0), "rot": Vector3(0, 78, 0), "spine": Vector3(22, -26, 0), "head": Vector3(-8, -40, 0), "hl": Vector3(0.30, 1.05, 0.62), "hr": Vector3(-0.30, 1.12, -0.52),
	"hlp": Vector3(0.26,-0.78,-0.55), "hrp": Vector3(-0.65,-0.64,0.30),
	"hlf": Vector3(0.56,-0.20,0.78), "hrf": Vector3(0.14,-0.22,-0.9),
	"hln": Vector3.DOWN, "hrn": Vector3.DOWN,
	"fl": Vector3(0.02, 0.10, 0.42), "fr": Vector3(0.0, 0.10, -0.42), "flf": Vector3(0.9, 0, 0.45), "frf": Vector3(1, 0, 0.05), "flp": Vector3(0.9, 0.2, 0.6), "frp": Vector3(0.9, 0.2, -0.3)}

var s: AguaSurf
var o: AguaMar.Onda
var board: Node3D
var foam: GPUParticles3D
var mode := "espera"               # espera, rema, onda, ar, caiu, fim
var saturation := 0.9
var mt := 0.0                      # tempo no modo
var x := 0.0
var col := 140.0
var vx := 0.0
var vc := 0.0                      # velocidade na coluna
var bal := 1.0                     # equilíbrio
var tube := 0.0                    # tempo de tubo nesta onda
var tube_now := 0.0
var moves: Array = []              # [{nome, nota, t}]
var ride := 0.0                    # tempo na onda
var trick := {}                    # manobra em andamento {nome, t, dur, dir}
var air_y := 0.0
var air_v := 0.0
var spin := 0.0
var lean := 0.0
var pop_q := 0.0
var paddle_phase := 0.0
var up := Vector3.UP
var fw := Vector3.RIGHT
var last_score := 0.0
var _bt := 0.0


func _setup() -> void:
	tries = 4
	sum_mode = true
	unit = "pontos"
	span = [5.2, 8.9]
	foul_chance = 0.0
	wait_len = 2.6
	hype_base = 0.2
	intro_len = 6.0
	var sk := Stage.sky(self, "manha", 150.0)
	(sk["env"] as Environment).fog_density = 0.0009
	s = AguaSurf.novo(self, "teahupoo", {"sol": sk["sun"], "altura": 2.9, "semente": rng.randi() % 1000, "respingo": 1.0 if draw_anim else 0.0})
	s.sozinho = false
	_scenery()
	board = _board(Person.col(P()["pais"], 0), Person.col(P()["pais"], 1))
	add_child(board)
	foam = Fx.burst(self, "agua", 70)
	for i in ath.size():
		ath[i].visible = i == me
	A().grip = [0.15, 0.15]
	x = 6.0 * s.mar.lado
	col = 118.0
	_advance_to(4.2)
	_place(0.0)


func _casting() -> Array:
	return [[P(), str(ev["kit"])]]


func A(_i := -1) -> Athlete:
	return ath[0]


## Barcos e a torre dos juízes.
func _scenery() -> void:
	Stage.paisagem("mar", deg_to_rad(-239.0), 0.0)
	var b := Build.new()
	for q: Array in [[Vector3(75, 0, -88), 0.4, "#f4f4f6"], [Vector3(98, 0, -100), -0.3, "#ff5a4e"], [Vector3(60, 0, -72), 1.2, "#ffc83d"], [Vector3(118, 0, -84), 0.1, "#17c3b2"]]:
		b.at(Transform3D(Basis(Vector3.UP, float(q[1])), q[0]))
		b.color(Color(q[2]), 0.4)
		Gear.hull(b, 7.5, 2.3, 1.0, true, 1.7)
		b.color(Color("#dfe6ee"), 0.4)
		b.box(Vector3(0, 1.7, -0.6), Vector3(1.6, 1.1, 2.0))
		b.color(Color("#26304a"), 0.2)
		b.box(Vector3(0, 1.8, 0.42), Vector3(1.4, 0.6, 0.06))
	b.at(Transform3D(Basis.IDENTITY, Vector3(88, 0, -64)))
	b.color(Color("#8a8f9c"), 0.5)
	for sx: float in [-2.5, 2.5]:
		for sz: float in [-2.0, 2.0]:
			b.cyl(Vector3(sx, -6, sz), Vector3(sx, 6, sz), 0.14, 8)
	b.color(Color("#f0f2f6"), 0.5)
	b.box(Vector3(0, 6.1, 0), Vector3(6.4, 0.25, 5.2))
	b.color(Hud.CORAL, 0.5)
	b.box(Vector3(0, 9.0, 0), Vector3(6.8, 0.2, 5.6))
	b.color(Color("#8a8f9c"), 0.5)
	for sx: float in [-2.9, 2.9]:
		for sz: float in [-2.3, 2.3]:
			b.cyl(Vector3(sx, 6, sz), Vector3(sx, 9, sz), 0.08, 6)
	add_child(b.node())


## Prancha de 1,85 m: proa em +Z, convés em y = 0,06.
func _board(c: Color, c2: Color) -> Node3D:
	var b := Build.new()
	var n := 18
	var ring := func(i: int, lift: float) -> Array:
		var u := i / float(n)
		var z := (u - 0.5) * 1.9
		var w := 0.245 * pow(maxf(sin(PI * pow(u, 0.86)), 0.0), 0.62)
		if i == 0:
			w = 0.09
		var rk := 0.10 * pow(maxf(u - 0.55, 0.0) / 0.45, 2.2) + 0.025 * pow(maxf(0.25 - u, 0.0) / 0.25, 2.0)
		return [Vector3(-w, rk + lift, z), Vector3(w, rk + lift, z), Vector3(0, rk + lift + (0.012 if lift > 0.03 else -0.008), z)]
	for i in n:
		var A0: Array = ring.call(i, 0.058)
		var B0: Array = ring.call(i + 1, 0.058)
		var A1: Array = ring.call(i, 0.0)
		var B1: Array = ring.call(i + 1, 0.0)
		b.color(Color("#fafafa") if i % 18 < 6 or i > 13 else c, 0.25)
		b.quad(A0[0], B0[0], B0[2], A0[2])
		b.quad(A0[2], B0[2], B0[1], A0[1])
		b.color(c2, 0.25)
		b.quad(A1[2], B1[2], B1[0], A1[0])
		b.quad(A1[1], B1[1], B1[2], A1[2])
		b.color(Color("#fafafa"), 0.25)
		b.quad(A1[0], B1[0], B0[0], A0[0])
		b.quad(A0[1], B0[1], B1[1], A1[1])
	b.color(Color("#20242f"), 0.4)
	for q: Array in [[-0.13, -0.62], [0.13, -0.62], [0.0, -0.80]]:
		b.tri(Vector3(q[0], 0.0, q[1] + 0.07), Vector3(q[0], -0.11, q[1] - 0.05), Vector3(q[0], 0.0, q[1] - 0.05))
		b.tri(Vector3(q[0], 0.0, q[1] - 0.05), Vector3(q[0], -0.11, q[1] - 0.05), Vector3(q[0], 0.0, q[1] + 0.07))
	return b.node()


# ------------------------------------------------------------------ onda

## Adianta o mar até faltarem `sec` segundos para a próxima onda de série quebrar no pico.
func _advance_to(sec: float) -> void:
	for i in 400:
		o = s.proxima()
		if o != null:
			break
		s.avancar(0.5)
	var wait := o.chegada + _peak_delay() - sec - s.mar.t
	if wait > 0.0:
		s.avancar(wait)


## Quanto depois da chegada o lábio cai no ponto da entrada.
func _peak_delay() -> float:
	return s.mar.quando(o, 6.0 * s.mar.lado, -0.45) - o.chegada


func _begin(_n: int) -> void:
	mode = "espera"
	mt = 0.0
	moves = []
	tube = 0.0
	tube_now = 0.0
	ride = 0.0
	trick = {}
	bal = 1.0
	air_y = 0.0
	x = 6.0 * s.mar.lado
	col = 118.0
	vx = 0.0
	vc = 0.0
	spin = 0.0
	if _n > 0:
		# A próxima onda ocorre em outro instante da bateria.
		_advance_to(4.2)
		_place(0.0)
		_tick_cam()
		cam.cut(cam.pos, cam.at, cam.zoom)
	A().visible = true
	board.visible = true


func _tick(dt: float) -> void:
	s.avancar(dt)
	mt += dt
	match mode:
		"espera": _paddle(dt)
		"onda", "ar": _ride(dt)
		"caiu", "fim":
			if mode == "caiu":
				col = minf(col + dt * 10.0, 205.0)
			vx = move_toward(vx, 0.0, dt * 5.0)
			x += vx * dt
	_place(dt)
	s.seguir(A().global_position)
	Sfx.loop("mar", 0.75 if mode != "onda" else 0.95, 1.0)


## Remando para a onda: {a} quando o anel fechar.
func _paddle(_dt: float) -> void:
	var left := s.mar.quando(o, x, -0.45) - s.mar.t
	var ok := 0.32 * ease_k()
	if Ctl.hit("a") and left < 1.4 or left < -ok:
		var e := absf(left)
		if e < ok:
			pop_q = 1.0 - e / ok
			mode = "onda"
			mt = 0.0
			vx = 5.4 + 1.6 * pop_q
			vc = 40.0
			bal = 0.75 + 0.25 * pop_q
			hud.pop("QUEDA PERFEITA" if pop_q > 0.6 else "DE PÉ", Hud.GOLD if pop_q > 0.6 else Hud.WHITE)
			Sfx.play("mergulho_limpo", 0.6)
			hype = maxf(hype, 0.5)
		else:
			_wipe("CEDO DEMAIS" if left > 0.0 else "PERDEU A ONDA")


func _gap() -> float:
	return (x - s.x_da_quebra(o)) * s.mar.lado


func _ride(dt: float) -> void:
	ride += dt
	var d := s.mar.lado
	var run := Ctl.dir.x * d           # para a frente da onda
	var gap := _gap()
	var e := s.mar.estado(o, x)
	if mode == "ar":
		air_v -= 9.8 * dt
		air_y += air_v * dt
		spin += float(trick["giro"]) * dt * 360.0 / float(trick["dur"])
		x += vx * d * dt
		if air_y <= 0.0:
			_land()
		return
	# descer a parede dá velocidade, subir gasta; bombear no ritmo da onda acelera
	var want := -Ctl.dir.y * 62.0
	if not trick.is_empty():
		want = float(trick["vc"])
	var was := vc
	vc = move_toward(vc, want, dt * (260.0 - 54.0 * game_plan))
	col += vc * dt
	if col < CREST or col > TROUGH:
		vc = 0.0
		col = clampf(col, CREST, TROUGH)
	vx += (vc * 0.055 + maxf(0.0, signf(want) * signf(want - was)) * 0.6 + run * 2.6) * dt
	var cruise := 7.4 + 0.6 * float(P()["forca"]) + 0.52 * game_plan
	vx += (cruise - vx) * dt * 0.42
	vx = clampf(vx, 3.0, 12.5)
	if col > 178.0:
		vx -= dt * 1.4            # no cavado a prancha perde a força da parede
	x += vx * d * dt
	lean = lerpf(lean, clampf(vc / 70.0, -1, 1), 1.0 - exp(-dt * 7.0))
	# tubo: encolhido, perto da quebra, no meio da parede
	var inside := gap < 3.4 and gap > -4.5 and col > 112.0 and col < 178.0 and e.p > -0.25
	if inside and Ctl.held("b"):
		tube += dt
		tube_now += dt
		hype = maxf(hype, 0.6 + 0.2 * tube_now)
		bal = minf(1.0, bal + dt * 0.15)
		if tube_now > 0.6 and tube_now - dt <= 0.6:
			hud.pop("NO TUBO!", Hud.TEAL)
			Sfx.cheer(0.6)
	else:
		if tube_now > 0.9:
			_score_move("Tubo", minf(4.2 + tube_now * 1.7, 9.6))
		tube_now = 0.0
		if gap < 1.0:
			bal -= dt * (1.0 - 0.30 * Ctl.aid(Ctl.Aid.BALANCE)) * (0.55 if Ctl.held("b") else 1.1) * byd(0.7, 1.0, 1.25) / ease_k()
	if gap < -5.0:
		bal -= dt * 2.0
	bal = minf(1.0, bal + dt * 0.10)
	if not trick.is_empty():
		trick["t"] = float(trick["t"]) + dt
		if float(trick["t"]) >= float(trick["dur"]):
			var q := float(trick["q"])
			if rng.randf() < 0.05 + 0.35 * clampf(0.45 - q, 0.0, 1.0):
				_wipe("PERDEU O PÉ")
				return
			_score_move(str(trick["nome"]), lerpf(3.0, 8.4, q))
			trick = {}
	elif Ctl.hit("a"):
		var top := 1.0 - smoothstep(CREST + 2.0, CREST + 34.0, col)
		var sp := smoothstep(6.0, 10.5, vx)
		if top > 0.25:
			var near := 1.0 - smoothstep(2.0, 14.0, gap)
			var nm: String = ["Batida", "Rasgada", "Floater"][0 if near > 0.55 else (1 if vc < -10.0 or moves.size() % 2 == 0 else 2)]
			trick = {"nome": nm, "t": 0.0, "dur": 0.62, "vc": 70.0, "giro": 1.0, "q": clampf(0.30 * top + 0.38 * sp + 0.32 * near, 0, 1)}
			vx *= 0.86
			_spray(1.0)
			cam.shake = 0.15
		else:
			trick = {"nome": "Cutback", "t": 0.0, "dur": 0.8, "vc": -30.0, "giro": -1.0, "q": clampf(0.2 + 0.4 * sp + 0.2 * smoothstep(5.0, 14.0, gap), 0, 0.75)}
			vx *= 0.68
			_spray(0.6)
	elif Ctl.hit("x"):
		if col < CREST + 16.0 and vx > 7.6:
			var g := 1.0 if absf(Ctl.dir.x) > 0.3 else 0.0
			mode = "ar"
			air_v = 3.0 + (vx - 7.0) * 0.55
			air_y = 0.02
			trick = {"nome": "Aéreo 360" if g > 0.0 else "Aéreo", "t": 0.0, "dur": 2.0 * air_v / 9.8, "vc": 0.0, "giro": g, "q": smoothstep(7.5, 11.0, vx)}
			_spray(1.0)
			Sfx.play("vento_passa", 0.8)
		else:
			hud.pop("PRECISA DE VELOCIDADE NO ALTO", Hud.WHITE, Vector2(-1, -1), 0.7)
	if bal <= 0.0:
		_wipe("ENGOLIDO PELA ESPUMA")
	elif gap > 34.0 or absf(x) > 84.0 or ride > 21.0 or e.H * e.A < 0.7:
		_finish_ride()


func _land() -> void:
	air_y = 0.0
	mode = "onda"
	mt = 0.0
	var q := float(trick["q"])
	var g := float(trick["giro"])
	var hold := absf(Ctl.dir.x) < 0.35 or g == 0.0
	var fail := 0.10 + 0.22 * g + (0.0 if hold else 0.35) - 0.12 * float(P()["forca"])
	if rng.randf() < fail * byd(0.6, 1.0, 1.25):
		_wipe("CAIU NA VOLTA")
		return
	_score_move(str(trick["nome"]), lerpf(5.4, 8.6, q) + 1.2 * g)
	trick = {}
	col = CREST + 14.0
	vc = 60.0
	spin = 0.0
	_spray(0.8)


func _score_move(n: String, v: float) -> void:
	# repetir a mesma manobra vale menos: o julgamento premia variedade
	var rep := 0
	for m: Dictionary in moves:
		if m["nome"] == n:
			rep += 1
	v *= pow(0.78, rep)
	moves.append({"nome": n, "nota": v, "t": t})
	note("%s %.1f" % [n, v])
	hud.pop("%s  %s" % [n.to_upper(), Sport.num(v, 1)], Hud.GOLD if v > 6.5 else Hud.WHITE)
	hype = maxf(hype, 0.4 + v * 0.06)
	if v > 6.5:
		Sfx.cheer(0.8)


## Nota da onda: a melhor manobra pesa mais, as outras somam cada vez menos, e completar ajuda.
func wave_score(done_ok: bool) -> float:
	var v: Array = moves.map(func(m: Dictionary) -> float: return m["nota"])
	v.sort()
	v.reverse()
	var r := 0.0
	var w := 0.80
	for q: float in v:
		r += q * w
		w *= 0.32
	return clampf((r + minf(ride, 14.0) * 0.06) * (1.0 if done_ok else 0.72) + (0.5 if done_ok else 0.2), 0.1, 10.0)


func _finish_ride() -> void:
	if tube_now > 0.9:
		_score_move("Tubo", minf(4.2 + tube_now * 1.7, 9.6))
	mode = "fim"
	mt = 0.0
	last_score = snappedf(wave_score(true), 0.01)
	Reage.leve(A(), 0.9 if last_score >= 7.0 else (0.4 if last_score >= 4.5 else -0.4))
	done(last_score, "Onda completa")


var _fall_start := Transform3D.IDENTITY
var _board_start := Transform3D.IDENTITY


func _wipe(why: String) -> void:
	_fall_start = A().transform
	_board_start = board.transform
	mode = "caiu"
	mt = 0.0
	trick = {}
	air_y = 0.0
	_spray(1.4)
	Sfx.play("mergulho", 0.9)
	Ctl.rumble(0.8, 0.8, 0.4)
	last_score = snappedf(wave_score(false), 0.01) if not moves.is_empty() else 0.2
	done(last_score, why)


func rival_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	# Prancha curta favorece a rasgada, prancha longa atravessa seções
	# rápidas. Todos disputam a mesma série de ondas.
	var passage := s.mar.quando(o, 22.0 * s.mar.lado, -0.45) - s.mar.quando(o, 6.0 * s.mar.lado, -0.45)
	var section := 1.0 - 2.0 * smoothstep(1.6, 2.8, passage)
	var fit := athlete_plan(i) * section
	return clampf(lerpf(float(span[0]), float(span[1]), u) + rng.randfn(-1.2 + 0.58 * fit, 1.5 - 0.24 * fit), 0.5, 9.9)


## Só as duas melhores ondas contam.
func best(i: int, upto := 99) -> float:
	var v: Array = (marks[i] as Array).slice(0, mini(upto, marks[i].size()))
	v = v.duplicate()
	v.sort()
	v.reverse()
	return (float(v[0]) if v.size() > 0 else 0.0) + (float(v[1]) if v.size() > 1 else 0.0)


func _spray(k: float) -> void:
	saturation = minf(1.0,saturation+0.22*k)
	Fx.at(foam, A().global_position, (up + fw * -0.4).normalized())
	Sfx.play("bracada", 0.5 * k)


# ------------------------------------------------------------------ corpo

func _place(dt: float) -> void:
	if o == null:
		return
	var a := A()
	saturation = 1.0 if mode in ["caiu","rema","espera"] else maxf(0.28,saturation-dt*0.021)
	if draw_anim and absf(saturation-float(a.body.get("cloth_water",0.0))) > 0.025:
		a.set_wetness(saturation)
	var d := float(s.mar.lado)
	var q := s.lugar(o, x, col)
	var n: Vector3 = q["normal"]
	if n.y < 0.0 and col > 110.0:
		n = -n
	n = n.lerp(Vector3.UP, 0.38).normalized()
	var p: Vector3 = q["pos"]
	if mode == "espera":
		# de bruços na prancha, remando para a areia
		var y := s.mar.altura_em(x, p.z)
		p = Vector3(x, maxf(y, p.y), p.z)
		up = up.slerp(Vector3.UP.lerp(n, 0.5).normalized(), 1.0 - exp(-13.4 * dt)) if dt > 0.0 else Vector3.UP.lerp(n, 0.5).normalized()
		fw = Vector3(d * 0.35, 0, 1).normalized()
		_basis(p, dt, 0.05)
		if draw_anim:
			paddle_phase = mt * 1.1
			a.grip = [0.09,0.09]
			a.set_rig(paddle_rig(paddle_phase,a.hip_h / 0.95), 0.2)
		return
	if mode == "caiu" and mt > 1.5 and draw_anim:
		# volta à tona ao lado da prancha, tira a água do rosto e fica boiando
		var tona := mt - 1.5
		var pz := p.z + 1.6
		var y := s.mar.altura_em(x, pz)
		a.transform = Transform3D(Basis(Vector3.UP, d * 0.7), Vector3(x, y - 0.75 * (1.0 - smoothstep(0.0, 0.4, tona)), pz))
		a.set_rig(Moves.boia(tona, -0.6, a.hip_h / 0.95), 0.3 if tona < 0.3 else 0.1)
		var by := s.mar.altura_em(x + d * 1.3, pz + 0.5)
		board.transform = board.transform.interpolate_with(Transform3D(Basis(Vector3.UP, d * 1.2) * Basis(Vector3.BACK, 0.05 * sin(mt * 2.0)), Vector3(x + d * 1.3, by + 0.03, pz + 0.5)), 0.08)
		return
	if mode == "caiu":
		var y := s.mar.altura_em(x, p.z + 1.0)
		var depth := Vector3(x, y - 0.3 - 0.3 * minf(mt, 1.0), p.z + 1.0)
		var fall := Transform3D(_fall_start.basis * Basis(Vector3.RIGHT, mt * 2.0), depth)
		var loose := Transform3D(Basis.from_euler(Vector3(0.6, mt, 1.2 + sin(mt * 3.0) * 0.3)), depth + Vector3(d * 1.2, 0.35, 0.8))
		a.transform = _fall_start.interpolate_with(fall, smoothstep(0.0, 0.46, mt))
		board.transform = _board_start.interpolate_with(loose, smoothstep(0.0, 0.54, mt))
		if draw_anim:
			a.set_rig({"hip": Vector3(0, 0.6, 0), "spine": Vector3(30, 0, 0), "al": Vector3(120, 50, 0), "ar": Vector3(80, 70, 0), "el": 40.0, "er": 30.0, "tl": Vector3(50, 20, 0), "tr": Vector3(20, 20, 0), "kl": 60.0, "kr": 30.0}, 0.25)
		return
	# na parede: a prancha encosta na água e aponta para onde anda
	var ahead := s.lugar(o, x + d * 0.6, clampf(col + vc * 0.12, 92.0, 206.0))
	var dir := ((ahead["pos"] as Vector3) - p)
	var tv := 0.0
	if not trick.is_empty() and mode == "onda":
		var u := clampf(float(trick["t"]) / float(trick["dur"]), 0, 1)
		tv = sin(PI * u) * 95.0 * float(trick["giro"])
	up = up.slerp(n, 1.0 - exp(-dt * 12.0)) if dt > 0.0 else n
	dir = (dir - up * dir.dot(up)).normalized()
	fw = fw.slerp(dir, 1.0 - exp(-dt * 10.0)).normalized() if dt > 0.0 and fw.dot(dir) > -0.95 else dir
	var f2 := fw.rotated(up, deg_to_rad((tv + spin) * d))
	var keep := fw
	fw = f2
	_basis(p + Vector3.UP * air_y, dt, 0.02)
	fw = keep
	if draw_anim:
		_stance(a, dt)


func _basis(p: Vector3, _dt: float, lift: float) -> void:
	var a := A()
	var z := (fw - up * fw.dot(up)).normalized()
	var b := Basis(up.cross(z).normalized(), up, z).orthonormalized()
	if mode in ["onda", "ar", "fim"]:
		b = b * Basis(Vector3(0, 0, 1), lean * 0.35 * s.mar.lado)
	board.transform = Transform3D(b, p + up * lift)
	a.transform = Transform3D(b, p + up * (lift + 0.05))


## Ancoragem no convés. O tronco fica apoiado e os braços contornam
## as bordas, sem a rotação do corpo nem a pernada do nado livre.
static func paddle_rig(phase: float, k: float) -> Dictionary:
	var r := {"hip":Vector3(0,0.145,-0.22)*k, "rot":Vector3(85,0,0),
		"spine":Vector3(-18,0,6.0*sin(TAU*phase)), "head":Vector3(-37,0,0)}
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var h := "hl" if i == 0 else "hr"
		var f := "fl" if i == 0 else "fr"
		var u := TAU * (phase + i*0.5)
		var pull := sin(u)
		var reach := cos(u)
		var over := maxf(0.0,-pull)
		r[h] = Vector3(side*(0.305+0.10*over),0.015-0.32*pull,(0.29+0.46*reach)*k)
		r[h+"p"] = Vector3(side*0.80,0.32 + 0.80*over,-0.42)
		r[h+"f"] = Vector3(0.15*side,-0.6-0.42*pull,0.70+0.22*reach)
		r[h+"n"] = Vector3(0.0,-1.0,-0.35)
		r[f] = Vector3(0.09*side,0.10,-1.15)*k
		r[f+"p"] = Vector3(0.14,-0.86,side*0.12)
		r[f+"f"] = Vector3(0,-0.50,-1.0)
		r[f+"n"] = Vector3(0,1.0,-0.50)
	return r


## A remada termina com as palmas nos bordos. A perna de trás
## encurta antes da dianteira. O relógio é o da onda, sem atrasar
## o controle da prancha nem repetir a subida na volta de um aéreo.
static func pop_rig(phase: float, k: float, u: float, standing: Dictionary) -> Dictionary:
	if u >= 1.0:
		return standing
	var r := paddle_rig(phase,k)
	# Levantar primeiro o peito. A rotação lateral espera até que
	# a mão de trás esteja prestes a perder o apoio.
	var press := smoothstep(0.23,0.78,u)
	var turn := smoothstep(0.46,0.91,u)
	var rise := smoothstep(0.63,1.0,u)
	var hip := Vector3(0.0,0.145+0.34*press,-0.22+0.18*press)*k
	r.hip = hip.lerp(standing.hip,rise)
	r.rot = Vector3(85.0-30.0*press,0,0).lerp(standing.rot,turn)
	r.spine = (r.spine as Vector3).lerp(standing.spine,turn)
	r.head = (r.head as Vector3).lerp(standing.head,turn)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var h := "hl" if i == 0 else "hr"
		var f := "fl" if i == 0 else "fr"
		var plant := smoothstep(0.0,0.27,u)
		var release := smoothstep(0.49+0.015*i,0.82+0.025*i,u)
		var palm := Vector3(0.181*side,0.034,0.165*k)
		var arm: Vector3 = r[h]
		# Retirar a mão da água antes de atravessar a borda da prancha.
		arm.y = lerpf(arm.y,palm.y,smoothstep(0.0,0.16,u)) + 0.09*sin(PI*plant)
		arm.x = lerpf(arm.x,palm.x,smoothstep(0.11,0.27,u))
		arm.z = lerpf(arm.z,palm.z,plant)
		r[h] = arm.lerp(standing[h],release) + Vector3(side*0.16,0,0)*sin(PI*release)
		r[h+"p"] = (r[h+"p"] as Vector3).lerp(Vector3(side*0.86,0.08,-0.8),plant).lerp(standing[h+"p"],release)
		var fingers := (r[h+"f"] as Vector3).lerp(Vector3(side*0.10,0,1),plant)
		var end: Vector3 = standing[h+"f"]
		# Ao abrir os braços a mão traseira gira pela lateral, evitando
		# atravessar a prancha com os dedos ou inverter o punho.
		var angle := lerpf(atan2(fingers.x,fingers.z),atan2(end.x,end.z)-TAU*i,release)
		r[h+"f"] = Vector3(sin(angle),lerpf(fingers.y/Vector2(fingers.x,fingers.z).length(),end.y/Vector2(end.x,end.z).length(),release),cos(angle))
		r[h+"n"] = (r[h+"n"] as Vector3).lerp(Vector3.DOWN,plant)
		var step := smoothstep(0.38-0.075*i,0.78-0.14*i,u)
		var foot: Vector3 = r[f]
		var swing := sin(PI*step)
		foot = foot.lerp(standing[f],step) + Vector3(0.08*side,0.16,0)*swing*k
		r[f] = foot
		r[f+"p"] = (r[f+"p"] as Vector3).lerp(standing[f+"p"],smoothstep(0.24,0.61,u))
		var yaw := (standing[f+"f"] as Vector3).signed_angle_to(Vector3.BACK,Vector3.UP)
		var orientation := Basis(Vector3.UP,-yaw*step) * Basis(Vector3.RIGHT,2.678*(1.0-step))
		r[f+"f"] = orientation.z
		r[f+"n"] = -orientation.y
	return r


func _stance(a: Athlete, _dt: float) -> void:
	var r := STANCE.duplicate()
	var k := a.hip_h / 0.95
	var low := 0.0
	if Ctl.held("b") and mode == "onda":
		low = 1.0
	elif not trick.is_empty():
		low = 0.35 + 0.4 * sin(PI * clampf(float(trick["t"]) / float(trick["dur"]), 0, 1))
	low = maxf(low, 1.0 - smoothstep(0.0, 0.7, mt) if mode == "onda" and ride < 1.0 else 0.0)
	var w := sin(t * 3.1) * 0.03
	r["hip"] = (Vector3(-0.02, lerpf(0.74, 0.44, low) + w * 0.4, 0) + Vector3(0, 0, lean * 0.06))
	r["spine"] = Vector3(lerpf(22, 44, low), -26 + lean * 16.0, 0)
	r["hl"] = Vector3(0.26 + lean * 0.12, lerpf(1.06, 0.62, low) + w, lerpf(0.60, 0.52, low))
	r["hr"] = Vector3(lerpf(-0.24, 0.30, low * 0.5) - lean * 0.18, lerpf(1.12, 0.80, low) - w, -0.52)
	for n: String in ["hip", "hl", "hr"]:
		r[n] = (r[n] as Vector3) * k
	if mode == "fim":
		# sai da onda em pé e agradece: os dois braços numa onda grande, um punho numa boa
		if last_score >= 7.0:
			Reage.punho_no_ar(a, r, 0, mt, 0.15, 2.2, true)
			Reage.punho_no_ar(a, r, 1, mt, 0.15, 2.2, true)
		elif last_score >= 4.5:
			Reage.punho_no_ar(a, r, 1, mt, 0.2, 1.3)
		else:
			Reage.desanimo(r, mt)
	else:
		a.grip = [0.2, 0.2]
	# onda para a direita: o surfista fica de frente para a parede do outro lado
	if s.mar.lado < 0:
		r["rot"] = Vector3(0, 102, 0)
	if mode == "onda" and ride < 0.80:
		var u := ride / lerpf(0.80,0.63,pop_q)
		if u < 1.0:
			r = pop_rig(paddle_phase,k,u,r)
			var grip := 0.20*smoothstep(0.55,0.9,u)
			a.grip = [grip,grip]
	a.set_rig(r, 0.18)


# ------------------------------------------------------------------ câmera, placar e robô

func _intro_cam(u: float) -> void:
	if s != null:
		# Esperar na ficha do atleta não pode consumir a primeira onda.
		s.seguir(Vector3(10, 0, s.mar.z_pico))
	var z := s.mar.z_pico if s != null else -150.0
	cam.to(Vector3(lerpf(70, 34, u), lerpf(9, 3.4, u), z + lerpf(52, 30, u)), Vector3(4, 1.5, z), 42, 2.0)


func _tick_cam() -> void:
	var a := A()
	var p := a.global_position
	var d := float(s.mar.lado)
	if mode == "espera":
		cam.to(p + Vector3(d * 9.0, 3.0, 9.0), p + Vector3(0, 0.6, -1.0), 44, 3.0)
	elif tube_now > 0.35:
		# dentro do tubo: à frente do surfista, olhando para trás
		cam.to(p + Vector3(d * 6.4, 0.9, 3.4), p + Vector3(-d * 0.6, 0.9, 0), 50, 3.5)
	else:
		cam.to(p + Vector3(d * 6.6, 2.0 + air_y * 0.3, 8.6), p + Vector3(d * 0.8, 0.9, -0.6), 44, 3.6)


func step(dt: float) -> void:
	if phase != "intro" and o != null:
		_tick_cam()
	if phase == "fim":
		s.avancar(dt)
	super.step(dt)


func _chase() -> Array:
	if phase == "intro" or o == null:
		return []
	return [A().global_position, PI * 0.5 * s.mar.lado, 4.8, 1.9]


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	draw_board(h)
	if phase != "play" or not mode in ["espera", "onda", "ar"]:
		h.name_card(P(), Sport.num(best(me), 2) if not marks.is_empty() else "")
	if phase != "play":
		return
	if mode == "espera":
		var left := s.mar.quando(o, x, -0.45) - s.mar.t
		h.ring(clampf(1.0 - left / 1.8, 0.0, 1.0), absf(left) < 0.32 * ease_k(), "a", "Fica em pé")
		h.hint("{a} quando o anel fechar", h.H - 52, 26)
	elif mode in ["onda", "ar"]:
		h.bar(Rect2(h.W * 0.5 - 150, h.H - 108, 300, 14), bal, Hud.TEAL if bal > 0.4 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Equilíbrio")
		var v := h.W - 300.0
		h.bar(Rect2(v, h.H - 108, 250, 14), (vx - 3.0) / 9.5, Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Velocidade")
		var gap := _gap()
		h.hint("{dir} sobe e desce  ·  no alto {a} batida, {x} aéreo  ·  {b} encolhe no tubo", h.H - 52, 24)
		if gap < 4.0 and tube_now <= 0.0:
			h.text(Vector2(h.W * 0.5, h.H - 165), "A onda fecha atrás de você: {b} tubo ou {r} acelere".replace("{b}", Ctl.label("b") + ":").replace("{r}", "▶"), 24, Hud.GOLD, "texto_forte", 0, 6)
	for i in moves.size():
		h.text(Vector2(h.W - 60, h.H * 0.40 + i * 32), "%s  %s" % [moves[i]["nome"], Sport.num(float(moves[i]["nota"]), 1)], 24, Hud.WHITE, "texto_forte", 1, 5)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	if mode == "espera":
		Ctl.bot_btn["a"] = s.mar.quando(o, x, -0.45) - s.mar.t < 0.06
		return
	if mode != "onda":
		return
	var d := float(s.mar.lado)
	var gap := _gap()
	if ride < 6.0 and attempt % 2 == 0:
		Ctl.bot_btn["b"] = gap < 3.4
		Ctl.bot_dir = Vector2(-d if gap > 2.4 else d, clampf((col - 142.0) / 20.0, -1, 1))
		return
	Ctl.bot_dir = Vector2(d if gap < 5.0 else (-d if gap > 11.0 else 0.0), 1.0 if fmod(_bt, 2.4) > 1.1 else -1.0)
	if col < CREST + 12.0 and trick.is_empty():
		Ctl.bot_btn["x" if vx > 8.6 and moves.size() % 3 == 2 else "a"] = true
