extends FieldEvent
## Pistola e carabina de ar 10 m, em formato de final: uma série curta e depois tiros de eliminação (o último sai a
## cada dois tiros, até sobrar o campeão). Os oito atiram ao mesmo tempo, cada um no seu posto.
## A mira é movida por três coisas que se leem: o balanço do corpo, a respiração (sobe e desce) e o batimento
## (um tranco a cada pulso). O gatilho tem dois estágios: segurar {a} prepara, soltar dispara.

const K := {
	"pistola": {"R": 0.0778, "sway": 1.45, "breath": 1.5, "beat": 1.0, "hold": 7.0, "bpm": 68.0, "jerk": 2.4, "pellet": 0.10},
	"carabina": {"R": 0.0228, "sway": 1.15, "breath": 1.9, "beat": 0.8, "hold": 10.0, "bpm": 62.0, "jerk": 1.7, "pellet": 0.14},
}
const X0 := -3.0                   # linha de tiro
const GAP := 1.6                   # distância entre postos
const SHOT_T := 25.0               # tempo por tiro

var kind := "pistola"
var kk: Dictionary = {}
var series := 4                    # tiros antes da primeira eliminação
var aimp := Vector2.ZERO           # para onde o atirador aponta, em anéis (0 = centro, 10 = borda)
var sway := Vector2.ZERO
var off := Vector2.ZERO            # soma de balanço, respiração e pulso
var st := "espera"
var st_t := 0.0
var rel := 0.0                     # relógio do tiro em andamento (o mesmo para todos)
var draw := 0.0
var up_t := 0.0                    # tempo com a arma no alto
var air := 1.0
var holding := false
var gasp := 0.0
var br_ph := 0.0
var hb_t := 0.0
var bpm := 66.0
var hb_s := 1.0
var trig := 0.0                    # tempo com o gatilho no primeiro estágio
var hits: Array = []
var last_hit := Vector2.ZERO
var last_score := 0.0
var jerked := false
var recoil := 0.0
var swt := 0.0
var guns: Array = []
var lane: Array = []               # posto de cada pessoa
var alive: Array = []
var out: Array = []                # eliminados, na ordem em que saíram
var r_fire: Array = []             # rivais: instante do tiro (-1 = já atirou)
var r_hit: Array = []
var r_draw: Array = []
var r_rec: Array = []
var mon: Array = []                # rótulos por pessoa: [monitor, placa]
var dots: Array = []               # marcas no alvo de cada um
var tgt: Array = []                # centro do alvo de cada pessoa
var tela: Array = []
var pend := -1.0                   # meu tiro à espera dos rivais
var tie: Array = []                # desempate em andamento: [eu, rival]
var ecg: PackedFloat32Array = PackedFloat32Array()
var seen: Array = []               # o robô enxerga a mira com atraso, como uma pessoa


func _setup() -> void:
	cam.locked = true
	kind = str(ev["p"]["tipo"])
	kk = K[kind]
	series = [3, 4, 5][clampi(Save.opt("dur"), 0, 2)]
	tries = series + 2 * (people.size() - 1)
	sum_mode = true
	unit = "pontos"
	dec = 1
	span = ev["p"]["faixa"]
	foul_chance = 0.0
	quiet = true
	wait_len = 1.6
	hype_base = 0.10
	swt = rng.randf() * 100.0
	ecg.resize(90)
	_range()
	for i in ath.size():
		var g := Gear.gun(kind, Person.col(str(people[i]["pais"]), 0))
		ath[i].add_child(g)
		guns.append(g)
		Protecao.tiro(ath[i], false, Person.col(str(people[i]["pais"]), 0))
		alive.append(true)
		r_fire.append(-1.0)
		r_hit.append(Vector2.ZERO)
		r_draw.append(0.0)
		r_rec.append(0.0)
		_rig(i, 0.0, 0.0)


func _lane_z(k: int) -> float:
	return (k - (people.size() - 1) * 0.5) * GAP


## Estande de final: linha de tiro com oito postos, alvos eletrônicos a 10 m, parede de fundo com para-balas e dois
## telões, e atrás dos atiradores os técnicos, o júri, as câmeras e a arquibancada.
func _range() -> void:
	var n := people.size()
	Stage.arena(self, 13, 10, 10, {"open": [3], "height": 11.0, "seat": Color("#2457c8"), "seat2": Color("#17c3b2")})
	Stage.sky(self, "interno", 60)
	Stage.ground(self, "concreto", Vector2(60, 44), Vector3.ZERO, {"col": Color("#4c5676"), "col2": Color("#465070")})
	# tapete da linha de tiro e corredor dos alvos
	Stage.ground(self, "lona", Vector2(3.4, n * GAP + 1.2), Vector3(X0 - 0.4, 0.012, 0), {"col": Color("#27304f"), "col2": Color("#232b48")})
	var items: Array = [["l", X0 + 0.42, -n * GAP * 0.5, X0 + 0.42, n * GAP * 0.5]]
	for k in n + 1:
		items.append(["l", X0 + 1.3, (k - n * 0.5) * GAP, X0 + 9.2, (k - n * 0.5) * GAP])
	Stage.lines(self, items, 0.05, Color("#ff5a4e"), 0.016)
	var b := Build.new()
	var hz := n * GAP * 0.5 + 1.4
	# parede de fundo: painéis, para-balas e viga de luz
	b.color(Color("#dfe2ea"), 0.8)
	b.box(Vector3(X0 + 10.75, 3.0, 0), Vector3(0.3, 6.0, hz * 2 + 6))
	b.color(Color("#3b4262"), 0.85)
	for k in int(hz * 2 / 1.2) + 1:
		b.box(Vector3(X0 + 10.57, 1.35, -hz + k * 1.2), Vector3(0.06, 1.9, 1.12))
	b.color(Stage.NAVY, 0.7)
	b.box(Vector3(X0 + 10.57, 2.42, 0), Vector3(0.08, 0.16, hz * 2))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(X0 + 10.56, 2.56, 0), Vector3(0.08, 0.06, hz * 2))
	b.color(Props.DARK, 0.5)
	b.box(Vector3(X0 + 9.5, 2.95, 0), Vector3(0.5, 0.12, hz * 2))
	b.color(Color(1.0, 0.97, 0.9), 0.3)
	b.glow = 2.6
	b.box(Vector3(X0 + 9.5, 2.88, 0), Vector3(0.36, 0.03, hz * 2 - 0.4))
	b.glow = 0.0
	b.color(Props.STEEL, 0.4)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(X0 + 9.5, 3.0, s * (hz - 0.2)), Vector3(X0 + 10.6, 3.6, s * (hz - 0.2)), 0.03, 6)
	# mureta baixa na frente dos alvos e laterais do corredor
	b.color(Color("#2b3150"), 0.8)
	b.box(Vector3(X0 + 9.3, 0.3, 0), Vector3(0.12, 0.6, hz * 2))
	for s: float in [-1.0, 1.0]:
		b.color(Color("#353c5c"), 0.85)
		b.box(Vector3(X0 + 5.4, 1.1, s * hz), Vector3(10.6, 2.2, 0.12))
		b.color(Stage.TEAL, 0.6)
		b.box(Vector3(X0 + 5.4, 2.24, s * hz), Vector3(10.6, 0.08, 0.14))
	# trilhos no teto do corredor (um par por posto)
	b.color(Props.STEEL, 0.4)
	for k in n:
		for dz: float in [-0.12, 0.12]:
			b.cyl(Vector3(X0 + 1.2, 2.75, _lane_z(k) + dz), Vector3(X0 + 9.5, 2.75, _lane_z(k) + dz), 0.012, 5)
	b.box(Vector3(X0 + 1.2, 2.78, 0), Vector3(0.08, 0.08, hz * 2))
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(X0 + 1.2, 0, s * hz), Vector3(X0 + 1.2, 2.8, s * hz), 0.04, 8)
	# postos e alvos
	var R := float(kk["R"])
	var fps: Array = []
	var cs: Array = []
	for k in n:
		var z := _lane_z(k)
		fps.append(PropsPrecisao.firing_point(b, Props.xf(Vector3(X0, 0, z), 90.0), GAP))
		var c := Vector3(X0 + 10.0, 1.4, z)
		cs.append(c)
		PropsPrecisao.e_target(self, b, Props.xf(c, -90.0), kind, R, char(65 + k))
		# cadeira e bolsa atrás de cada posto
		Props.chair(b, Props.xf(Vector3(X0 - 2.0, 0, z + 0.2), 90.0))
		Props.bag(b, Props.xf(Vector3(X0 - 1.9, 0, z - 0.45), 20.0 + k * 31.0), [Stage.NAVY, Stage.CORAL, Stage.TEAL][k % 3])
	# técnicos, júri e câmeras atrás
	var seats: Array = []
	for k in n:
		seats.append(Props.chair(b, Props.xf(Vector3(X0 - 4.2, 0, _lane_z(k) * 1.1), 90.0), Stage.TEAL))
		if k % 3 == 0:
			PropsPrecisao.scope(b, Props.xf(Vector3(X0 - 3.5, 0, _lane_z(k) * 1.1 + 0.5), 90.0), 1.05)
	Props.barrier(b, Vector3(X0 - 5.2, 0, -hz), Vector3(X0 - 5.2, 0, hz))
	add_child(b.node())
	Props.people(self, seats, true, 5)
	Props.officials(self, Props.xf(Vector3(X0 - 6.6, 0, 0), 90.0), 4.2, {"txt": "JÚRI"})
	Props.camera_crew(self, Props.xf(Vector3(X0 - 3.0, 0, hz - 0.6), 150.0))
	Props.camera_crew(self, Props.xf(Vector3(X0 + 0.2, 0, -hz + 0.5), 35.0))
	Props.camera_crew(self, Props.xf(Vector3(X0 - 7.4, 0, -6.0), 75.0), 1.8)
	# telões da final sobre os alvos
	for s: float in [-1.0, 1.0]:
		tela.append(Props.scoreboard(self, Props.xf(Vector3(X0 + 10.5, 3.15, s * 3.3), -90.0), 5.6, 2.5, 0.0, fase_txt("FINAL") + " · " + str(ev["prova"]).to_upper()))
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(X0 + 10.52, 2.42, 0), 0.13, Color.WHITE, Vector3(0, -90, 0))
	# cada um no seu posto: o jogador no meio
	var ks: Array = []
	for k in n:
		ks.append(k)
	var mine := n / 2 - 1
	ks.erase(mine)
	lane.resize(n)
	var q := 0
	for i in n:
		if i == me:
			lane[i] = mine
		else:
			lane[i] = ks[q]
			q += 1
	mon.resize(n)
	tgt.resize(n)
	dots.resize(n)
	for i in n:
		var k: int = lane[i]
		ath[i].position = Vector3(X0, 0, _lane_z(k))
		var fp: Dictionary = fps[k]
		var l1 := Stage.label(self, "", (fp["mon"] as Transform3D).origin, 0.085, Color("#9fe8ff"))
		l1.basis = (fp["mon"] as Transform3D).basis
		var l2 := Stage.label(self, char(65 + k) + "  " + str(people[i]["pais"]), (fp["placa"] as Transform3D).origin, 0.17, Color.WHITE)
		l2.basis = (fp["placa"] as Transform3D).basis
		l2.double_sided = false
		mon[i] = [l1, l2]
		tgt[i] = cs[k]
		dots[i] = []


## Pose de tiro de qualquer atirador. dr: 0 arma baixa, 1 apontada. rc: recuo.
func _rig(i: int, dr: float, rc: float) -> void:
	var a := ath[i]
	var g: Node3D = guns[i]
	var h := a.hip_h / 0.95
	if kind == "pistola":
		# lado direito para o alvo (+X): corpo virado para -Z, braço estendido, a outra mão no bolso
		a.rotation.y = PI
		var hr := Vector3(-0.72 * h, (1.44 - 0.52 * (1.0 - dr)) * h, 0.08)
		a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "spine": Vector3(0, -8, -4), "head": Vector3(0, -66, 0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0.03), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.4, 0, 1),
			"hr": hr, "hrp": Vector3(0, -1, 0), "hrf": Vector3(-1, -0.2, 0), "hrn": Vector3(0, -0.3, 1), "hl": Vector3(0.21, 0.93 * h, 0.1), "hlp": Vector3(1, 0, -0.5), "hlf": Vector3(-0.2, -0.8, 0.4), "hln": Vector3(-1, 0, 0)}, 0.25)
		a.grip = [0.4, 1.0]
		var d := Vector3(-1, -0.75 * (1.0 - dr), 0).normalized()
		var zb := Basis(Vector3.UP.cross(d).normalized(), d.cross(Vector3.UP.cross(d).normalized()), d)
		g.transform = Transform3D(zb * Basis(Vector3.RIGHT, -rc * 0.25), hr)
	else:
		# em pé, de lado para o alvo: quadril empurrado para a frente, tronco para trás e o cotovelo de apoio no quadril
		a.rotation.y = PI / 2
		var px := -0.55 * (1.0 - dr)
		var up := 1.39 * h
		var org := Vector3(-0.13, up, 0.17)
		var f := Vector3(0, sin(px), cos(px))
		g.transform = Transform3D(Basis(Vector3.RIGHT, -px), org + f * (-0.03 * rc))
		var x := g.transform
		var twist := 30.0
		a.set_rig({"hip": Vector3(0.0, a.hip_h * 0.985, 0.05 * dr), "rot": Vector3(0, -twist, 0), "spine": Vector3(-6 * dr, 0, 6 * dr), "head": Vector3(8, twist, 10), "fl": Vector3(0.12, 0.085, 0.24), "fr": Vector3(-0.16, 0.085, -0.16), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.6, 0, 1),
			"hl": x * Vector3(0.0, -0.045, 0.27), "hlp": Vector3(0.2, -1, -0.3), "hlf": Vector3(-0.3, 0.2, 1), "hln": Vector3(0, 1, 0), "hr": x * Vector3(-0.01, -0.03, -0.05), "hrp": Vector3(-1, -0.5, -0.2), "hrf": Vector3(0.4, 0.2, 1), "hrn": Vector3(1, 0.3, 0)}, 0.2)
		a.grip = [0.5, 0.8]


func _intro_cam(u: float) -> void:
	cam.tele = 1.0
	var p := A().position
	cam.to(p + Vector3(lerpf(-6.5, -4.2, u), lerpf(3.4, 2.4, u), lerpf(7.5, 4.6, u)), p + Vector3(3.5, 1.2, -1.5), 46, 3.0)


func _play() -> void:
	cam.tele = 1.0
	super._play()
	_screens()
	hud.say(fase_txt("FINAL"), "%d tiros, depois o último sai a cada dois tiros" % series, Hud.GOLD, 2.6)


func _alive_n() -> int:
	var c := 0
	for v: bool in alive:
		c += 1 if v else 0
	return c


## Colocação entre os que ainda atiram (1 = líder).
func _place(i: int) -> int:
	var p := 1
	for j in people.size():
		if j != i and alive[j] and best(j) > best(i):
			p += 1
	return p


## Depois de quantos tiros sai o próximo.
func _next_cut() -> int:
	var c := attempt + 1
	if c <= series + 2:
		return series + 2
	return c + ((c - series) % 2)


func _begin(n: int) -> void:
	st = "mira"
	st_t = 0.0
	rel = 0.0
	draw = 0.0
	up_t = 0.0
	trig = 0.0
	air = 1.0
	gasp = 0.0
	holding = false
	jerked = false
	pend = -1.0
	aimp = Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
	# pressão: perto do corte e no fim o pulso acelera
	var risk := 0.0
	if n >= series and _place(me) >= _alive_n() - 1:
		risk = 1.0
	bpm = float(kk["bpm"]) + 9.0 * risk + 16.0 * float(n) / tries + byd(-4.0, 0.0, 5.0)
	for i in people.size():
		r_fire[i] = -1.0
		if i != me and alive[i] and (tie.is_empty() or i in tie):
			r_fire[i] = rng.randf_range(3.2, 9.5) - 0.72 * athlete_plan(i)
			r_hit[i] = _rival_hit(i)
	if not tie.is_empty():
		hud.say("DESEMPATE", "Um tiro: o menor sai", Hud.CORAL, 2.0)
	elif n == series:
		hud.say("ELIMINAÇÃO", "O último sai a cada dois tiros", Hud.CORAL, 2.2)
	note("tiro %d" % (n + 1))


## Ponto de impacto de um rival, em anéis: o mesmo alvo e a mesma conta do jogador.
func _rival_hit(i: int) -> Vector2:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	var m := lerpf(float(span[0]), float(span[1]), u)
	var sg := (10.9 - m) / (0.98 * 1.2533)
	# A mira solta facilita a correção de deriva, com mais oscilação
	# vertical na hora de apertar o gatilho.
	var style := athlete_plan(i)
	# quem está na zona de corte sente o tiro
	if attempt >= series and _place(i) >= _alive_n() - 1:
		sg *= rng.randf_range(0.9, 1.3)
	return Vector2(rng.randfn(0, sg * (1.0 - 0.16 * style)), rng.randfn(0, sg * (1.0 + 0.16 * style)))


static func score_of(hit: Vector2) -> float:
	var s := snappedf(clampf(10.9 - hit.length() * 0.98, 0.0, 10.9), 0.1)
	return s if s >= 1.0 else 0.0


func _tick(dt: float) -> void:
	st_t += dt
	swt += dt
	recoil = maxf(0.0, recoil - dt * 4.0)
	if st in ["mira", "voo", "aguarda"]:
		rel += dt
	_rivals(dt)
	match st:
		"mira":
			_aim(dt)
		"voo":
			if st_t > 0.10:
				_land()
		"aguarda":
			var left := false
			for i in people.size():
				left = left or float(r_fire[i]) >= 0.0
			if not left and st_t > 0.5:
				_close_shot()
	_rig(me, draw, recoil)
	_cams()


func _aim(dt: float) -> void:
	# {x} baixa a arma: descansa o braço, recupera o ar e recomeça (o relógio não para)
	if Ctl.hit("x") and draw > 0.5:
		up_t = -1.6
		trig = 0.0
		Sfx.play("bipe_fino", 0.3, 0.8)
	var resting := up_t < 0.0
	draw = move_toward(draw, 0.0 if resting else 1.0, dt * (2.2 if resting else 1.5))
	up_t += dt
	if resting:
		air = minf(1.0, air + dt * 0.6)
		gasp = 0.0
		bpm = maxf(float(kk["bpm"]), bpm - dt * 3.0)
	# respiração: segurar {b} para o sobe e desce enquanto houver ar
	var want := Ctl.held("b") and not resting
	if want and not holding and air < 0.3:
		want = false
	if holding and air <= 0.0:
		want = false
		gasp = 2.0
		Sfx.play("vento_passa", 0.3, 0.7)
	holding = want
	gasp = maxf(0.0, gasp - dt)
	if holding:
		air = maxf(0.0, air - dt / 6.5)
		if air < 0.45:
			bpm += dt * 4.0
	else:
		air = minf(1.0, air + dt * 0.24)
		br_ph += dt * TAU * (0.30 if gasp <= 0.0 else 0.62)
	# pulso
	hb_t += dt
	if hb_t > 60.0 / bpm:
		hb_t = 0.0
		hb_s = -hb_s
	var pulse := exp(-hb_t * 9.0) * sin(hb_t * 22.0) * 1.7
	ecg.remove_at(0)
	ecg.append(pulse)
	# gatilho em dois estágios
	if Ctl.held("a") and draw > 0.95:
		trig += dt
	var k := byd(0.8, 1.0, 1.2) * (1.25 - 0.4 * float(P()["forca"]))
	var settle := 1.0 + 1.3 * clampf(1.0 - up_t / 1.6, 0.0, 1.0)
	var tired := maxf(0.0, up_t - float(kk["hold"])) * 0.16
	var focus := 0.86 if trig > 0.35 and trig < 2.6 else 1.0
	var shake := 1.0 + maxf(0.0, trig - 2.6) * 0.55
	var amp := (1.0 + 0.19 * game_plan) * float(kk["sway"]) * settle * (1.0 + tired) * focus * shake * k
	sway = Vector2(sin(swt * 0.83) + 0.55 * sin(swt * 1.93 + 1.0) + 0.16 * sin(swt * 6.1) * shake, sin(swt * 0.71 + 2.0) + 0.5 * sin(swt * 1.61) + 0.16 * sin(swt * 5.3 + 1.0) * shake) * amp
	var br := float(kk["breath"]) * k * (1.7 if gasp > 0.0 else 1.0)
	off = sway + Vector2(0.12 * br * sin(br_ph * 0.5), br * sin(br_ph)) + Vector2(0.28 * hb_s, 1.0) * pulse * float(kk["beat"]) * k * (1.0 + maxf(0.0, bpm - 80.0) / 60.0)
	aimp += Vector2(Ctl.aim.x, -Ctl.aim.y) * (1.0 + 0.30 * game_plan) * (9.0 if Ctl.human() else 1.0)
	aimp = aimp.limit_length(13.0)
	if Ctl.up("a") and trig > 0.0:
		jerked = trig < 0.35 / Sport.ease_k()
		_fire()
	elif st_t > SHOT_T:
		st = "aguarda"
		st_t = 0.0
		pend = 0.0
		last_score = 0.0
		hud.pop("TEMPO!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.4), 1.6)
		_hurry()


func _fire() -> void:
	recoil = 1.0
	st = "voo"
	st_t = 0.0
	var pl := float(kk["pellet"])
	last_hit = aimp + off + Vector2(rng.randfn(0, pl), rng.randfn(0, pl))
	if jerked:
		last_hit += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 1.0) * float(kk["jerk"])
	Sfx.play("pistola", 0.6, 1.0 if kind == "pistola" else 0.9)
	holding = false
	trig = 0.0
	_hurry()


## Depois do meu tiro, quem ainda não atirou dispara logo.
func _hurry() -> void:
	for i in people.size():
		if float(r_fire[i]) >= 0.0:
			r_fire[i] = minf(float(r_fire[i]), rel + rng.randf_range(0.3, 1.5))


func _land() -> void:
	st = "aguarda"
	st_t = 0.0
	var s := score_of(last_hit)
	last_score = s
	pend = s
	hits.append([last_hit, s])
	if hits.size() > 6:
		hits.remove_at(0)
	Sfx.play("alvo", 0.8)
	_dot(me, last_hit, s)
	var good := s >= 10.3
	hud.pop(Sport.num(s, 1), Hud.GOLD if good else (Hud.CORAL if s < 9.0 else Hud.WHITE), Vector2(hud.W * 0.5, hud.H * 0.4), 1.8)
	if jerked:
		hud.pop("PUXOU O GATILHO", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.48), 1.0)
	if good:
		cheer(0.4)
		Sfx.play("ok", 0.5)
	note("meu tiro %s" % Sport.num(s, 1))
	# o atirador segura a mira depois do disparo e só então olha o monitor
	after(0.7, func() -> void: Reage.leve(ath[me], _nota(s)))


func _nota(s: float) -> float:
	return 0.9 if s >= 10.7 else (0.4 if s >= 10.3 else (0.0 if s >= 9.4 else -0.7))


## Marca no alvo e no monitor de um posto.
func _dot(i: int, hit: Vector2, s: float) -> void:
	var b := Build.new()
	b.color(Hud.CORAL if i == me else Color("#ffb020"), 0.5)
	b.glow = 0.8
	PropsPrecisao.disc(b, 0.004 if kind == "pistola" else 0.0022, 0.0, 10)
	var nd := b.node(null, false)
	add_child(nd)
	var R := float(kk["R"])
	nd.transform = Props.xf((tgt[i] as Vector3) + Vector3(-0.012, hit.y * R / 10.0, hit.x * R / 10.0), -90.0)
	(dots[i] as Array).append(nd)
	if (dots[i] as Array).size() > 5:
		((dots[i] as Array).pop_front() as Node3D).queue_free()
	(mon[i][0] as Label3D).text = Sport.num(s, 1)


func _rivals(dt: float) -> void:
	for i in people.size():
		if i == me:
			continue
		r_rec[i] = maxf(0.0, float(r_rec[i]) - dt * 4.0)
		var tf := float(r_fire[i])
		var want := 1.0 if alive[i] and tf >= 0.0 and rel > tf - 2.6 else 0.0
		var d0 := float(r_draw[i])
		r_draw[i] = move_toward(d0, want, dt * (1.3 + 0.22 * athlete_plan(i)))
		if tf >= 0.0 and rel >= tf and float(r_draw[i]) > 0.97:
			r_fire[i] = -1.0
			r_rec[i] = 1.0
			Sfx.play("pistola", 0.22, rng.randf_range(0.9, 1.1))
			_dot(i, r_hit[i], score_of(r_hit[i]))
			Reage.leve(ath[i], _nota(score_of(r_hit[i])))
		if alive[i] and (d0 != float(r_draw[i]) or float(r_rec[i]) > 0.0):
			_rig(i, float(r_draw[i]), float(r_rec[i]))


## Fecha o tiro de todos: soma, desempate e eliminação.
func _close_shot() -> void:
	st = "espera"
	st_t = 0.0
	if not tie.is_empty():
		_close_tie()
		return
	done(pend)


func _rivals_try() -> void:
	for i in people.size():
		if i != me and alive[i]:
			marks[i].append(score_of(r_hit[i]))


func _advance() -> void:
	var c := attempt
	_screens()
	if c > series and (c - series) % 2 == 0:
		var low := _lowest()
		if low.size() > 1 and me in low:
			# empate no corte com o jogador: um tiro de desempate
			tie = [me, low[0] if low[0] != me else low[1]]
			next_attempt()
			return
		_drop(low[rng.randi() % low.size()])
		if phase != "play":
			return
	if _alive_n() <= 1:
		_end()
	else:
		next_attempt()


## Quem tem a menor soma entre os que ainda atiram (mais de um = empate).
func _lowest() -> Array:
	var lo := 1e9
	var who: Array = []
	for i in people.size():
		if alive[i]:
			var s := best(i)
			if s < lo - 0.04:
				lo = s
				who = [i]
			elif absf(s - lo) <= 0.04:
				who.append(i)
	return who


func _close_tie() -> void:
	var a := pend
	var b := score_of(r_hit[tie[1]])
	hud.pop("%s × %s" % [Sport.num(a, 1), Sport.num(b, 1)], Hud.GOLD if a > b else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.32), 1.6)
	if is_equal_approx(a, b):
		after(wait_len, next_attempt)
		return
	var loser: int = tie[1] if a > b else me
	tie = []
	after(wait_len, func() -> void:
		_drop(loser)
		if phase == "play":
			if _alive_n() <= 1:
				_end()
			else:
				next_attempt())


## Tira um atirador da final. Se for o jogador, o resto é resolvido sem ele ver.
func _drop(i: int) -> void:
	alive[i] = false
	out.append(i)
	var pl := _alive_n() + 1
	(mon[i][1] as Label3D).modulate = Color("#ff7a70")
	(mon[i][1] as Label3D).text = "%dº  %s" % [pl, people[i]["pais"]]
	if i != me:
		guns[i].visible = false
		ath[i].position.x = X0 - 1.25
		ath[i].rotation.y = PI / 2
		ath[i].play("parado", {"blend": 0.4, "from": i * 0.7})
		var pose := ath[i]
		after(0.5, func() -> void: Reage.lance(pose, 0.8 if pl <= 3 else -0.6))
		hud.say("%s ELIMINADO" % str(people[i]["sobrenome"]).to_upper(), "%dº lugar · %s" % [pl, _cut_txt()], Hud.WHITE, 2.0)
		if pl <= 3:
			cheer(0.6)
	else:
		hud.say("ELIMINADO", "%dº lugar" % pl, Hud.CORAL, 2.6)
		Sfx.aww(0.6)
		_sim_rest()
		_end(2.4)
	_screens()


## Fim da final: a arma fica na bancada e quem ainda estava no posto reage ao resultado em pé.
func _larga(i: int) -> void:
	if not guns[i].visible:
		return
	guns[i].visible = false
	ath[i].play("parado", {"blend": 0.4, "from": i * 0.7})


func _cut_txt() -> String:
	var n := _alive_n()
	return "restam %d" % n if n > 2 else ("decisão do ouro" if n == 2 else "fim")


## Sem o jogador: os outros seguem atirando até sobrar um.
func _sim_rest() -> void:
	var c := attempt
	while _alive_n() > 1:
		for i in people.size():
			if alive[i]:
				marks[i].append(score_of(_rival_hit(i)))
		c += 1
		if c > series and (c - series) % 2 == 0:
			var low := _lowest()
			var j: int = low[rng.randi() % low.size()]
			alive[j] = false
			out.append(j)


func _end(wait := 1.2) -> void:
	_screens()
	finish(standings(), wait)


func standings() -> Array:
	var rows: Array = []
	for i in people.size():
		if alive[i]:
			var b := best(i)
			rows.append({"p": people[i], "valor": b, "txt": Sport.num(b, 1), "i": i})
	rows = Sport.rank(rows)
	for k in range(out.size() - 1, -1, -1):
		var i: int = out[k]
		rows.append({"p": people[i], "valor": best(i), "txt": Sport.num(best(i), 1) if phase == "fim" or not alive[me] and _alive_n() <= 1 else "(%s)" % Sport.num(best(i), 1), "i": i})
	return rows


## Classificação nos telões da parede.
func _screens() -> void:
	if marks.is_empty():
		return
	var st2 := standings()
	for d: Dictionary in tela:
		for k in st2.size():
			var r: Dictionary = st2[k]
			var gone: bool = not alive[int(r["i"])]
			var col := Color("#8088a8") if gone else (Hud.GOLD if int(r["i"]) == me else Color.WHITE)
			var x := -0.26 if k < 4 else 0.24
			var y := 0.20 - (k % 4) * 0.155
			Props.board_text(d, "n%d" % k, "%d  %s" % [k + 1, r["p"]["pais"]], Vector2(x - 0.12, y), 0.105, col)
			Props.board_text(d, "s%d" % k, Sport.num(best(int(r["i"])), 1), Vector2(x + 0.12, y), 0.105, col)


func _cams() -> void:
	var p := A().position
	var sz := -1.0 if kind == "pistola" else 1.0
	if st in ["aguarda", "espera"] and st_t < 1.6 and pend >= 0.0:
		# a linha de tiro inteira, com os monitores
		cam.to(Vector3(X0 - 3.4, 2.5, p.z + 5.4 * sz), Vector3(X0 + 2.0, 1.3, p.z - 1.2 * sz), 46, 3.5)
	else:
		if st == "mira" and st_t < 0.05:
			cam.cut(p + Vector3(-2.5, 2.1, 1.25 * sz), p + Vector3(6.0, 1.15, -0.5 * sz), 46)
		cam.to(p + Vector3(-2.5, 2.1, 1.25 * sz), p + Vector3(6.0, 1.15, -0.5 * sz), 46, 4.0)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board(str(ev["prova"]), standings())
	h.clock("%d/%d" % [mini(attempt + 1, tries), tries], "DESEMPATE" if not tie.is_empty() else "TIRO")
	# aviso do corte
	var pl := _place(me)
	var last := attempt >= series - 1 and pl >= _alive_n()
	var lo := 1e9
	for i in people.size():
		if alive[i] and i != me:
			lo = minf(lo, best(i))
	var gap := best(me) - lo
	var msg := "Corte depois do tiro %d  ·  você: %dº de %d" % [_next_cut(), pl, _alive_n()]
	if attempt > 0:
		msg += "  ·  %s do último" % (("+" if gap >= 0.0 else "−") + Sport.num(absf(gap), 1))
	var w := h.text_w(msg, 22, "texto_forte") + 44
	var by := 48.0 + 50.0 + 41.0 * people.size() + 6.0
	h.slab(Rect2(48, by, w, 36), Color(Hud.CORAL if last else Hud.NAVY, 0.92), 10)
	h.text(Vector2(48 + 22, by + 18), msg, 22, Hud.WHITE, "texto_forte", -1)
	# luneta: o alvo ampliado
	var R := 190.0
	var c := Vector2(h.W - 290, h.H * 0.5 + 10)
	h.draw_circle(c, R + 44, Color(Hud.NAVY, 0.92), true, -1, true)
	h.draw_circle(c, R + 34, Color("#e8eaf2"), true, -1, true)
	for ring in range(1, 11):
		var rr := R * (11 - ring) / 10.0
		if kind == "carabina" and ring == 10:
			rr = R * 0.03
		var col := PropsPrecisao.ring_color(kind, ring)
		h.draw_circle(c, rr, col, true, -1, true)
		h.draw_arc(c, rr, 0, TAU, 64, Color(1, 1, 1, 0.4) if col.get_luminance() < 0.3 else Color(0, 0, 0, 0.4), 1.2, true)
	for k in hits.size():
		var q: Vector2 = c + Vector2(hits[k][0].x, -hits[k][0].y) * R / 10.0
		if q.distance_to(c) < R + 30:
			h.draw_circle(q, 7, Hud.NAVY, true, -1, true)
			h.draw_circle(q, 5, Hud.TEAL if k < hits.size() - 1 else Hud.CORAL, true, -1, true)
	if st == "mira" and acting:
		var a := aimp + off
		var q := c + (Vector2(a.x, -a.y) * R / 10.0).limit_length(R + 26)
		if draw > 0.9:
			var beat := hb_t < 0.22
			h.draw_arc(q, 17, 0, TAU, 32, Color.BLACK, 5, true)
			h.draw_arc(q, 17, 0, TAU, 32, Hud.CORAL if beat else (Hud.TEAL if trig > 0.35 else Color.WHITE), 3, true)
			h.draw_circle(q, 3.0, Hud.CORAL, true, -1, true)
		else:
			h.text(c + Vector2(0, R + 4), "ARMA BAIXA", 22, Hud.GOLD, "destaque", 0, 5)
		# relógio do tiro em volta da luneta
		h.draw_arc(c, R + 39, -PI / 2, -PI / 2 + TAU * clampf(1.0 - st_t / SHOT_T, 0, 1), 64, Hud.GOLD if st_t < SHOT_T - 6.0 else Hud.CORAL, 6, true)
	# painel do atirador: ar, pulso e gatilho
	var px := c.x - 210.0
	var py := c.y + R + 66.0
	h.slab(Rect2(px - 14, py - 16, 448, 104), Color(Hud.NAVY, 0.9), 12)
	h.text(Vector2(px, py + 4), "AR", 19, Hud.WHITE, "destaque", -1)
	h.bar(Rect2(px + 100, py - 3, 150, 14), air, Hud.TEAL if air > 0.3 else Hud.CORAL)
	h.text(Vector2(px + 268, py + 4), "PRESO" if holding else ("OFEGANTE" if gasp > 0.0 else "respirando"), 18, Hud.TEAL if holding else (Hud.CORAL if gasp > 0.0 else Hud.DIM), "texto_forte", -1)
	h.text(Vector2(px, py + 36), "PULSO", 19, Hud.WHITE, "destaque", -1)
	var pts := PackedVector2Array()
	for k in ecg.size():
		pts.append(Vector2(px + 100 + k * 150.0 / ecg.size(), py + 36 - ecg[k] * 11.0))
	h.draw_polyline(pts, Hud.CORAL, 2.0, true)
	h.text(Vector2(px + 268, py + 36), "%d bpm" % int(bpm), 18, Hud.WHITE if bpm < 84.0 else Hud.CORAL, "numero", -1)
	h.text(Vector2(px, py + 68), "GATILHO", 19, Hud.WHITE, "destaque", -1)
	h.bar(Rect2(px + 100, py + 61, 150, 14), clampf(trig / 3.2, 0, 1), Hud.TEAL, Vector2(0.11, 0.81))
	h.text(Vector2(px + 268, py + 68), "" if trig <= 0.0 else ("cedo: puxão" if trig < 0.35 else ("NO PONTO" if trig < 2.6 else "tremendo")), 18, Hud.TEAL if trig >= 0.35 and trig < 2.6 else Hud.CORAL, "texto_forte", -1)
	h.hint("{mouse} mira  ·  {b} prende o ar  ·  segure {a} e solte entre dois pulsos  ·  {x} baixa a arma", h.H - 50, 22)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_aim = Vector2.ZERO
	if st != "mira" or draw < 0.95:
		return
	# segue devagar a parte lenta do erro; o pulso e o tremor ele só espera passar
	seen.append(aimp + off)
	if seen.size() > 13:
		seen.remove_at(0)
	var cur: Vector2 = seen[0]
	var e := -(aimp + sway * 0.45 + Vector2(0, 0.88 * float(kk["breath"]) * sin(br_ph)))
	Ctl.bot_aim = Vector2(clampf(e.x * 0.12, -0.07, 0.07), -clampf(e.y * 0.12, -0.07, 0.07))
	Ctl.bot_btn["b"] = up_t > 1.4 and air > 0.05
	var tol := 1.25 + maxf(0.0, up_t - 3.0) * 0.3
	var calm := hb_t > 0.30
	if trig <= 0.0:
		Ctl.bot_btn["a"] = up_t > 2.0 and cur.length() < tol * 2.2
	else:
		Ctl.bot_btn["a"] = not (trig > 0.42 and calm and cur.length() < tol) and trig < 3.4
