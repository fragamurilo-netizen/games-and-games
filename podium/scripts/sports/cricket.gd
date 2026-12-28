extends BatGame
## Críquete T20 encurtado: boleador contra batedor, corridas entre as estacas e campo ao vivo.
## Estacas do batedor na origem, as do boleador em x = 20,12; o lado da mão direita do batedor (off) é +Z.
## Cada equipe rebate um turno de poucos overs (seis bolas válidas cada) e a segunda persegue o alvo.
## Empate leva ao super over, como no regulamento.

const PL := 20.12                   # distância entre as estacas
const RUN := 17.68                  # de linha a linha
const HX := 1.55                    # onde o taco encontra a bola
const BX := 1.0                     # o batedor fica aqui
const CX := 10.0                    # centro do campo
const ROPE := 64.0
const LEAD := 0.20
const BTN := ["a", "b", "x", "y"]
# nome, velocidade (m/s), curva no ar (m/s², + sai para o off), desvio no quique (graus), quique
const PACE := [["RÁPIDA", 38.5, 0.0, 0.0, 0.56], ["CURVA PARA FORA", 36.0, 5.0, 1.0, 0.54], ["CURVA PARA DENTRO", 36.0, -5.0, -1.0, 0.54], ["LENTA", 28.5, 0.0, -1.5, 0.52]]
const SPIN := [["RETA COM GIRO", 24.5, 0.0, 0.0, 0.62], ["GIRO PARA FORA", 22.5, -1.2, 5.5, 0.66], ["GIRO PARA DENTRO", 23.0, 1.2, -5.5, 0.66], ["FLUTUADA", 19.5, 0.0, -2.0, 0.70]]

## Boleio com o braço esticado: salto, apoio de trás, passada, soltura no alto e saída por cima da perna da frente.
const BOWL := [
	[0.0, {"hip": Vector3(0, 0.98, 0), "rot": Vector3(-4, -20, 0), "spine": Vector3(-2, -14, 0), "head": Vector3(0, 30, 0), "hl": Vector3(0.12, 1.62, 0.36), "hr": Vector3(-0.10, 1.34, 0.34), "fl": Vector3(0.14, 0.44, 0.30), "fr": Vector3(-0.12, 0.16, -0.26), "flf": Vector3(0, -0.4, 1), "frf": Vector3(-0.4, -0.7, 0.7)}],
	[0.16, {"hip": Vector3(-0.02, 0.92, -0.06), "rot": Vector3(-8, -52, 0), "spine": Vector3(-8, -24, -6), "head": Vector3(0, 68, 0), "hl": Vector3(0.16, 2.02, 0.34), "hr": Vector3(-0.36, 1.00, -0.22), "fl": Vector3(0.12, 0.50, 0.52), "fr": Vector3(-0.14, 0.085, -0.10), "flf": Vector3(0.1, 0.2, 1), "frf": Vector3(-1, 0, 0.3)}],
	[0.28, {"hip": Vector3(0, 0.90, 0.06), "rot": Vector3(-2, -44, 0), "spine": Vector3(-8, -18, 0), "head": Vector3(0, 58, 0), "hl": Vector3(0.24, 1.60, 0.66), "hr": Vector3(-0.46, 1.16, -0.62), "hrp": Vector3(-0.4, -0.6, -0.6), "fl": Vector3(0.12, 0.14, 0.72), "fr": Vector3(-0.14, 0.10, -0.32), "flf": Vector3(0.1, 0.4, 1), "frf": Vector3(-0.8, -0.3, 0.6)}],
	[0.36, {"hip": Vector3(0.02, 0.92, 0.10), "rot": Vector3(2, -22, 4), "spine": Vector3(0, -10, 8), "head": Vector3(2, 30, 0), "hl": Vector3(0.34, 1.18, 0.42), "hr": Vector3(-0.38, 1.98, -0.34), "hrp": Vector3(-0.6, 0.2, -0.6), "fl": Vector3(0.11, 0.085, 0.60), "fr": Vector3(-0.14, 0.16, -0.40), "flf": Vector3(0, 0, 1), "frf": Vector3(-0.3, -0.7, 0.6)}],
	[0.42, {"hip": Vector3(0.04, 0.94, 0.14), "rot": Vector3(6, 4, 6), "spine": Vector3(12, 4, 12), "head": Vector3(-2, -6, 0), "hl": Vector3(0.36, 0.96, 0.10), "hr": Vector3(-0.10, 2.16, 0.26), "hrp": Vector3(-0.8, 0.2, 0.0), "fl": Vector3(0.11, 0.085, 0.42), "fr": Vector3(-0.14, 0.24, -0.34), "flf": Vector3(0, 0, 1), "frf": Vector3(0, -0.9, 0.4)}],
	[0.54, {"hip": Vector3(0.05, 0.92, 0.16), "rot": Vector3(14, 34, 4), "spine": Vector3(38, 18, 6), "head": Vector3(-22, -36, 0), "hl": Vector3(0.40, 1.06, -0.34), "hr": Vector3(0.24, 0.92, 0.66), "fl": Vector3(0.10, 0.085, 0.12), "fr": Vector3(-0.18, 0.34, 0.06), "flf": Vector3(0, 0, 1), "frf": Vector3(-0.1, -0.7, 0.7)}],
	[0.74, {"hip": Vector3(0.02, 0.86, 0.10), "rot": Vector3(12, 36, 0), "spine": Vector3(40, 16, 0), "head": Vector3(-28, -36, 0), "hl": Vector3(0.40, 1.12, -0.30), "hr": Vector3(0.36, 0.72, 0.10), "fl": Vector3(0.12, 0.16, -0.30), "fr": Vector3(-0.12, 0.085, 0.42), "flf": Vector3(0, -0.6, 0.8), "frf": Vector3(-0.1, 0, 1)}],
	[1.05, {"hip": Vector3(0, 0.86, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.28, 1.02, 0.30), "hr": Vector3(-0.24, 0.98, 0.32), "fl": Vector3(0.18, 0.085, 0.24), "fr": Vector3(-0.18, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
const REL := 0.42                   # instante da soltura no boleio
## Sinais do árbitro.
const SIGN := {
	"fora": {"hip": Vector3(0, 0.95, 0), "head": Vector3(-4, 0, 0), "hr": Vector3(-0.24, 2.02, 0.16), "hrf": Vector3(0, 1, 0), "hrn": Vector3(0, 0, 1), "hl": Vector3(0.24, 0.84, 0.06), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0)},
	"seis": {"hip": Vector3(0, 0.95, 0), "head": Vector3(-6, 0, 0), "hr": Vector3(-0.26, 2.06, 0.06), "hl": Vector3(0.26, 2.06, 0.06), "hrf": Vector3(0, 1, 0), "hlf": Vector3(0, 1, 0), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0)},
	"larga": {"hip": Vector3(0, 0.95, 0), "hr": Vector3(-0.86, 1.46, 0.06), "hl": Vector3(0.86, 1.46, 0.06), "hrf": Vector3(-1, 0, 0), "hlf": Vector3(1, 0, 0), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0)},
}

var maxov := 2
var maxw := 3
var inn := 0                        # 0 primeiro turno, 1 segundo
var first := 0                      # quem rebate primeiro
var super_ := 0                     # super overs já jogados
var balls := 0                      # bolas válidas no turno
var wk := [0, 0]
var bt := [0, 1]                    # batedor em jogo e parceiro (índices)
var nexti := 2
var score_of := {}                  # índice do batedor -> [corridas, bolas]
var over_log: Array = []
var fours := [0, 0]
var clubs: Array[Node3D] = []
var gear := {}
var wickets: Array = []             # [nó, estacas, travessas, tempo da queda, sentido]
var pit := {}
var wind := 0.0
var wind_rel := 1.5
var pt_t := 0.0
var aimp := Vector2(6.0, 0.1)       # comprimento e linha
var sw := {}
var ai := {}
var ptd := -1.0
var free_hit := false
var noball := false
var run := {"n": 0, "s": 0.0, "v": 0.0}
var bound := false
var caught := false
var play_done := 0.0
var last_k := 0
var last_len := 6.0
var ball_txt := ""
var ev_runs := 0
var legal := true
var out_who := -1
var pz := -0.42                     # linha do corpo do batedor
var sig := ""
var sig_t := 0.0
var bot := {}
var menu_dir := Vector2.ZERO        # última direção escolhida
var bowled_end := false


func _side(p: Dictionary, fora: bool) -> Array:
	var f := fora and swap_kit(p)
	var out: Array = [[p, "cricket", f]]
	for m: Dictionary in Roster.mates(p, 10, "equipe"):
		out.append([m, "cricket", f])
	return out


func _extra() -> Array:
	var u := P().duplicate()
	u["num"] = 1
	return [[u, "arbitro"]]


func _setup() -> void:
	vthrow = 30.0
	vrun = 6.5
	maxov = [1, 2, 3][clampi(Save.opt("dur"), 0, 2)]
	maxw = [2, 3, 4][clampi(Save.opt("dur"), 0, 2)]
	hype_base = 0.3
	intro_len = 5.0
	_split()
	Venues.cricket(self, CX, ROPE, PL, str(ev["p"].get("ceu", "dia")))
	for e in 2:
		var w := Gear.wicket()
		add_child(w[0])
		(w[0] as Node3D).position = Vector3(PL * e, 0, 0)
		w.append_array([-1.0, 1.0])
		wickets.append(w)
	_ball_setup("cricket")
	for i in 2:
		var c := Gear.bat("cricket", Color("#22252e") if i == 0 else Color("#c8202c"))
		add_child(c)
		clubs.append(c)
	_dress(home)
	_dress(away)
	Gear.helmet(ath[-1], "bone", Color("#f2f2ee"))
	_place_intro()


func _swapped() -> void:
	_dress(away)


func _dress(l: Array) -> void:
	for a: Athlete in l:
		if Cast.stub:
			gear[a] = {}
			continue
		var c: Color = a.kit.get("top_col", Color("#1c3a78"))
		var g := {"bone": [Gear.helmet(a, "bone", c)], "bat": [Gear.helmet(a, "cricket", (a.kit.get("bot_col", c) as Color).darkened(0.35))], "guarda": []}
		g["bat"].append_array(Gear.leg_pads(a, Color("#f2f2ee")))
		if l.find(a) == 1:
			g["guarda"] = [Gear.mitt(a, 0, "guarda"), Gear.mitt(a, 1, "guarda")]
		gear[a] = g


func _wear(a: Athlete, what: String) -> void:
	var g: Dictionary = gear.get(a, {})
	if g.is_empty():
		return
	for n: Node3D in g["bone"]:
		n.visible = what != "bat"
	for n: Node3D in g["guarda"]:
		n.visible = what == "guarda"
	for i in (g["bat"] as Array).size():
		(g["bat"][i] as Node3D).visible = what == "bat" or (what == "guarda" and i > 0)
	a.grip = [0.3, 0.3]


func _place_intro() -> void:
	for side in [home, away]:
		for a: Athlete in side:
			a.play("parado", {"from": rng.randf() * 2.0})
	first = 0 if rng.randf() < 0.5 else 1
	_innings()
	_anim(0.0)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-20, -4.5, u), lerpf(16.0, 2.3, u), lerpf(-14.0, 0.8, u)), Vector3(lerpf(20, 10, u), 1.0, 0), 46, 3.0)


# ------------------------------------------------------------------ andamento

func _match() -> void:
	if log_txt.is_empty() and st == "pausa":
		_announce_innings()
		return
	inn = 0
	super_ = 0
	fours = [0, 0]
	wk = [0, 0]
	first = 0 if rng.randf() < 0.5 else 1
	_innings()


func overs() -> int:
	return 1 if super_ > 0 else maxov


func wmax() -> int:
	return 2 if super_ > 0 else maxw


func target() -> int:
	return pts[1 - bat_side] + 1 if inn == 1 else 0


func left() -> int:
	return overs() * 6 - balls


func _innings() -> void:
	bat_side = first if inn == 0 else 1 - first
	balls = 0
	bt = [0, 1]
	nexti = 2
	score_of = {0: [0, 0], 1: [0, 0]}
	over_log = []
	free_hit = false
	wk[bat_side] = 0
	pts[bat_side] = 0
	note("== turno %d de %s" % [inn, "nós" if ours() else "eles"])
	for i in 11:
		var a: Athlete = team(bat_side)[i]
		_wear(a, "bat")
		_bench(a, i)
	_field()
	_reset_ball()
	st = "pausa"
	st_t = 1.5
	if live:
		_announce_innings()


func _announce_innings() -> void:
	var nm := "SUPER OVER" if super_ > 0 else ("PRIMEIRO TURNO" if inn == 0 else "ALVO: %d" % target())
	hud.say(nm, "VOCÊS REBATEM" if ours() else "VOCÊS BOLEIAM", Hud.TEAL if ours() else Hud.GOLD, 1.7)


func spin() -> bool:
	return super_ == 0 and (balls / 6) % 2 == 1


func PT() -> Array:
	return SPIN if spin() else PACE


## Lugares do campo: off em +Z. Boleador, guarda-estacas e nove homens.
func _spots() -> Array:
	var kx := -3.2 if spin() else -7.5
	return [Vector3(PL, 0, 0.9), Vector3(kx, 0, 0.35), Vector3(kx + 0.5, 0, 2.6), Vector3(3, 0, 29), Vector3(21, 0, 28), Vector3(43, 0, 13),
		Vector3(64, 0, -24), Vector3(17, 0, -28), Vector3(-4, 0, -55), Vector3(-34, 0, 30), Vector3(46, 0, 47)]


func _field() -> void:
	D.clear()
	var dt: Array = team(1 - bat_side)
	# o boleador muda a cada over e troca de lugar com quem estava na posição dele
	var o := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var b: int = [0, 3, 5, 4][(balls / 6) % 4]
	o[b] = 0
	o[0] = b
	var sp := _spots()
	for i in 11:
		var a: Athlete = dt[o[i]]
		_wear(a, "guarda" if i == 1 else "campo")
		a.visible = true
		var m := Mover.new(a, sp[i], -PI / 2)
		m.stance = "baixa" if i in [2, 3, 4, 7] else "base"
		m.data["i"] = i
		m.data["vel"] = vrun + (0.5 if i > 5 else 0.0) + (minf(0.0, lv() - 0.7) if ours() else 0.0)
		m.face = Vector3.ZERO
		D.append(m)


func _bench(a: Athlete, i: int) -> void:
	var g := 2.35 + i * 0.02
	a.position = Vector3(CX + cos(g) * (ROPE + 2.6), 0, -sin(g) * (ROPE + 2.6))
	a.rotation.y = atan2(-cos(g), sin(g))
	a.play("parado", {"from": i * 0.4})


func batter(k := 0) -> Athlete:
	return team(bat_side)[bt[k]]


func _hold_bat(k: int, stance: bool) -> void:
	var c := clubs[k]
	var a := batter(k)
	if stance:
		if c.get_parent() != a:
			c.get_parent().remove_child(c)
			a.add_child(c)
	elif c.get_parent() == a or c.get_parent() == self or not a.is_ancestor_of(c):
		c.get_parent().remove_child(c)
		Gear.to_hand(a, 1, c, Vector3(-90, 90, 0))


func _reset_ball() -> void:
	var sp := _spots()
	for m: Mover in D:
		m.release()
		var i := int(m.data["i"])
		m.p = sp[i]
		m.v = Vector3.ZERO
		m.goal = sp[i]
		m.y = 0.0
		m.face = Vector3.ZERO if i != 1 else Vector3(PL, 0, 0)
		m.yaw = atan2(-sp[i].x, -sp[i].z)
	var b: Mover = D[0]
	b.p = Vector3(PL - 0.9 + (3.6 if spin() else 9.5), 0, 0.62)
	b.goal = b.p
	b.yaw = -PI / 2
	b.face = Vector3(0, 0, 0.6)
	_show_field()
	ath[-1].position = Vector3(PL + 1.5, 0, -0.55)
	ath[-1].rotation.y = -PI / 2
	pz = -0.42
	batter(0).visible = true
	batter(1).visible = true
	batter(0).position = Vector3(BX, 0, pz)
	batter(0).rotation.y = 0.0
	batter(1).position = Vector3(PL - 1.35, 0, -1.7)
	batter(1).rotation.y = -PI / 2
	_hold_bat(0, true)
	_hold_bat(1, false)
	for w: Array in wickets:
		w[3] = -1.0
		_wicket_pose(w)
	sw = {}
	ai = {}
	pit = {}
	run = {"n": 0, "s": 0.0, "v": 0.0}
	holder = null
	thr = {}
	pend = {}
	take = {}
	barred = {}
	bound = false
	caught = false
	noball = false
	legal = true
	ev_runs = 0
	out_who = -1
	ball_txt = ""
	sig = ""
	bowled_end = false
	lt = 0.0
	menu_dir = Vector2.ZERO
	trail.clear()


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	if not live and st == "fim":
		_anim(dt)
		return
	st_t -= dt
	match st:
		"pausa":
			_put_ball(hand(D[0]))
			if st_t <= 0.0:
				st = "sinal"
				st_t = 1.5 if ours() else 0.0
				pt_t = 0.0
				aimp = Vector2(6.2, 0.12)
		"sinal":
			_signal(dt)
		"gesto":
			_windup(dt)
		"voo":
			_flight(dt)
		"vivo":
			_live(dt)
		"morta":
			_dead_step(dt)
			if st_t <= 0.0:
				_next_ball()
	if ours() and st in ["sinal", "gesto", "voo"] and sw.is_empty():
		if Ctl.dir.length() > 0.45:
			menu_dir = Ctl.dir.normalized()
		elif st == "sinal":
			menu_dir = Vector2.ZERO
	_anim(dt)
	_camera(dt)


func _signal(dt: float) -> void:
	_put_ball(hand(D[0]))
	pt_t += dt
	if ours():
		if st_t <= 0.0:
			var k := _ai_pick()
			_start(k, _ai_target(k), rng.randfn(0.0, lerpf(0.11, 0.045, lv())))
		return
	aimp = (aimp + Vector2(Ctl.dir.y * 7.0, Ctl.dir.x * 0.9) * dt).clamp(Vector2(1.3, -0.55), Vector2(12.0, 0.95))
	for i in 4:
		if Ctl.hit(BTN[i]) and pt_t > 0.15:
			_start(i, aimp, 0.0)
			return


func _ai_pick() -> int:
	var x := rng.randf()
	if left() <= 6 and x < 0.30:
		return 3
	return 0 if x < 0.40 else (1 if x < 0.66 else (2 if x < 0.85 else 3))


func _ai_target(k: int) -> Vector2:
	var x := rng.randf()
	var L := rng.randf_range(5.4, 7.4)          # comprimento bom
	if x < 0.22 + 0.15 * float(left() <= 6):
		L = rng.randf_range(1.6, 2.6)           # nos pés
	elif x > 0.84 and not spin():
		L = rng.randf_range(9.0, 10.8)          # curta
	elif x > 0.70:
		L = rng.randf_range(3.2, 5.0)
	if spin():
		L = minf(L, 6.0)
	var z := rng.randf_range(-0.06, 0.36)
	if k == 1:
		z = rng.randf_range(0.0, 0.25)
	elif k == 2:
		z = rng.randf_range(0.10, 0.45)
	return Vector2(L, z)


func _start(k: int, tgt: Vector2, scat: float) -> void:
	pit = {"k": k, "tgt": tgt, "scat": scat, "spin": spin()}
	ptd = -1.0
	st = "gesto"
	wind = 0.0
	wind_rel = 1.35 if spin() else 1.75
	var m: Mover = D[0]
	m.face = null
	m.go(Vector3(PL - 1.6, 0, 0.62), 3.6 if spin() else 6.4)
	Sfx.play("passo", 0.4)


## Corrida e boleio. Na nossa vez, o segundo toque na soltura dá precisão; tarde demais é bola irregular.
func _windup(dt: float) -> void:
	var w0 := wind
	wind += dt
	var m: Mover = D[0]
	var ta := wind_rel - REL
	if w0 < ta and wind >= ta:
		m.act(BOWL, 0.0, 1.05)
		m.goal = Vector3(PL - 3.4, 0, 0.75)
		m.top = 3.0
	_put_ball(hand(m))
	if not ours() and ptd < 0.0 and wind > 0.4 and (Ctl.hit("a") or Ctl.hit(BTN[int(pit["k"])])):
		ptd = wind
	if wind >= wind_rel + (0.0 if ours() or ptd >= 0.0 else 0.15):
		_release()


func _release() -> void:
	var tgt: Vector2 = pit["tgt"]
	var d: Array = PT()[int(pit["k"])]
	var spd: float = d[1]
	var sc := 0.0
	if ours():
		sc = absf(float(pit["scat"])) * 2.2 + lerpf(0.10, 0.03, lv())
		spd *= lerpf(0.94, 1.0, minf(1.0, lv())) * Atributos.k(foe_p(), "velocidade_bola", 0.03)
		noball = rng.randf() < lerpf(0.03, 0.008, lv())
	else:
		var e := absf(ptd - wind_rel) if ptd >= 0.0 else 0.5
		var q := clampf(1.0 - e / (0.24 * ease_k()), 0.0, 1.0)
		sc = lerpf(0.34, 0.03, q)
		spd *= lerpf(0.92, 1.04, q)
		pit["q"] = q
		# passou da linha: tocou claramente depois da soltura
		noball = ptd < 0.0
		hud.pop("PERFEITO" if q > 0.75 else ("BOM" if q > 0.4 else "SEM CONTROLE"), Hud.TEAL if q > 0.75 else (Hud.WHITE if q > 0.4 else Hud.CORAL))
	tgt += Vector2(rng.randfn(0, 1) * sc * 3.2, rng.randfn(0, 1) * sc * 0.62)
	tgt = tgt.clamp(Vector2(1.2, -1.0), Vector2(13.0, 1.5))
	pit["len"] = tgt.x
	var rel := hand(D[0]) if draw_anim else Vector3(PL - 1.9, 2.12, 0.38)
	pit["rel"] = rel
	var P1 := Vector3(tgt.x, 0.036, tgt.y)
	var T1 := Vector2(rel.x - P1.x, rel.z - P1.z).length() / (spd * 0.97)
	var ac := Vector3(0, -9.81, float(d[2]))
	var v := (P1 - rel - ac * 0.5 * T1 * T1) / T1
	var vl := v + ac * T1
	var rr: float = d[4]
	var v2 := Vector3(vl.x * 0.87, minf(-vl.y * rr, 6.4), vl.z * 0.87).rotated(Vector3.UP, deg_to_rad(float(d[3]) * rng.randf_range(0.7, 1.2)))
	var tk := byd(2.0, 1.72, 1.48) * (1.0 + (ease_k() - 1.0) * 0.35)
	if spin():
		tk *= 0.80
	if not ours():
		tk = 1.35 if not spin() else 1.1
	pit.merge({"T1": T1, "v": v, "a": ac, "P": P1, "v2": v2, "tk": tk, "kmh": spd * 3.6, "F": (T1 + (P1.x - HX) / absf(v2.x)) * tk}, true)
	pt_t = 0.0
	st = "voo"
	trail.clear()
	Sfx.play("vento_passa", 0.25, 1.4)
	if noball:
		hud.say("BOLA IRREGULAR", "Pisou além da linha: +1 e a próxima é livre", Hud.TEAL if ours() else Hud.CORAL, 1.3)
	if not ours():
		_ai_swing()


func ball_at(tt: float) -> Vector3:
	var u := tt / float(pit["tk"])
	var T1: float = pit["T1"]
	if u <= T1:
		return (pit["rel"] as Vector3) + (pit["v"] as Vector3) * u + (pit["a"] as Vector3) * 0.5 * u * u
	u -= T1
	var q := (pit["P"] as Vector3) + (pit["v2"] as Vector3) * u + Vector3(0, -4.905, 0) * u * u
	q.y = maxf(q.y, 0.036)
	return q


## Tempo em que a bola passa por um x depois do quique.
func t_at(x: float) -> float:
	return (float(pit["T1"]) + ((pit["P"] as Vector3).x - x) / absf((pit["v2"] as Vector3).x)) * float(pit["tk"])


func wide_ball() -> bool:
	var z := ball_at(t_at(BX)).z
	return z > 0.92 or z < -0.62


func hits_stumps() -> bool:
	var q := ball_at(t_at(0.0))
	return absf(q.z) < 0.15 and q.y < 0.76


## Direção natural de cada bola, em graus: 0 é reto, 90 é o off, -90 é a perna.
func natural() -> float:
	var z := ball_at(float(pit["F"])).z
	var L: float = pit["len"]
	var az := (z - 0.10) * 150.0
	if L > 7.8:
		az = -72.0 if z < 0.34 else 82.0        # curta: puxa para a perna ou corta
	return clampf(az, -80.0, 85.0)


func _flight(dt: float) -> void:
	var a0 := pt_t
	pt_t += dt
	var F: float = pit["F"]
	_put_ball(ball_at(pt_t), 14.0)
	trail.push(bp, cam.global_position)
	var tq := float(pit["T1"]) * float(pit["tk"])
	if a0 < tq and pt_t >= tq:
		Sfx.play("quique", 0.6, 1.1)
		Fx.at(fx, Vector3(bp.x, 0.03, bp.z))
	if ours():
		if sw.is_empty() and pt_t > 0.05:
			for b: String in ["a", "b", "x"]:
				if Ctl.hit(b):
					_swing(pt_t + LEAD, _want(), b)
					break
	elif not ai.is_empty() and sw.is_empty() and pt_t >= float(ai["tc"]) - LEAD:
		_swing(float(ai["tc"]), float(ai["az"]), str(ai["b"]))
	if not sw.is_empty() and sw["made"] and pt_t >= F:
		_contact()
		return
	# passou pelo batedor: estacas, perna ou guarda-estacas
	if not bowled_end and pt_t >= t_at(0.05) and (hits_stumps() or bool(sw.get("inside", false))):
		_missed()
		return
	if pt_t >= t_at((_spots()[1] as Vector3).x + 0.6):
		holder = D[1]
		Sfx.play("soco", 0.7, 1.3)
		if wide_ball() and sw.is_empty():
			legal = noball
			ev_runs = 1
			_sig("larga")
			hud.pop("BOLA LARGA +1", Hud.TEAL if ours() else Hud.CORAL)
			ball_txt = "L"
		else:
			ball_txt = "•"
			hud.pop("ERROU A BOLA" if not sw.is_empty() else "DEIXOU PASSAR", Hud.WHITE)
		_dead(0.9)


func _want() -> float:
	if menu_dir == Vector2.ZERO:
		return natural()
	return rad_to_deg(atan2(menu_dir.x, menu_dir.y))


## Não acertou e a bola ia nas estacas.
func _missed() -> void:
	if noball or free_hit:
		ball_txt = "•"
		_break(0, -1.0)
		hud.pop("BOLA LIVRE: NÃO VALE", Hud.WHITE)
		_dead(1.2)
		return
	var pad := not sw.is_empty() and not bool(sw.get("inside", false)) and rng.randf() < 0.35 and (pit["P"] as Vector3).z > -0.16
	if pad:
		Sfx.play("soco", 0.6, 0.8)
		bp = ball_at(t_at(0.9))
		_put_ball(Vector3(1.2, 0.05, bp.z + 0.1))
		_wicket(0, "PERNA NA FRENTE", "A bola ia nas estacas")
	else:
		_break(0, -1.0)
		_wicket(0, "NAS ESTACAS!", str(PT()[int(pit["k"])][0]).capitalize())
	bowled_end = true
	_dead(2.4)


func _break(e: int, dir: float) -> void:
	var w: Array = wickets[e]
	if w[3] < 0.0:
		w[3] = 0.0
		w[4] = dir
		Sfx.play("trave", 0.8, 1.7)
		cam.shake = maxf(cam.shake, 0.3)


func _wicket(k: int, txt: String, sub := "") -> void:
	out_who = k
	wk[bat_side] += 1
	ball_txt = "W"
	note("wicket: " + txt)
	_sig("fora")
	_reage_defesa(1.0, 0.85)
	var fora := batter(k)
	after(0.35, func() -> void: Reage.lance(fora, -0.9))
	hud.say(txt, sub, Hud.CORAL if ours() else Hud.TEAL, 1.7)
	if ours():
		Sfx.aww(0.8)
	else:
		cheer(1.0)


func _sig(s: String) -> void:
	sig = s
	sig_t = 1.8


func _ai_swing() -> void:
	var L := lv()
	var k: int = pit["k"]
	var F: float = pit["F"]
	var stp := hits_stumps()
	if wide_ball() and rng.randf() < 0.75:
		return
	var need_rate := 1.4
	if inn == 1 and left() > 0:
		need_rate = float(target() - pts[bat_side]) / left()
	var bias := 0.0
	var sg := lerpf(0.076, 0.050, L)
	if k != last_k:
		bias = clampf((float(PT()[k][1]) - float(PT()[last_k][1])) * 0.0042, -0.05, 0.04)
	else:
		sg *= 0.88
	if absf(float(pit["len"]) - last_len) < 0.8:
		sg *= 0.9
	sg += 0.014 * float(pit.get("q", 0.5)) + (0.014 if float(pit["len"]) < 2.7 else 0.0) + absf(float(PT()[k][3])) * 0.002
	var b := "a"
	var loft := clampf(0.18 + (need_rate - 1.2) * 0.22 + (0.10 if left() <= 6 else 0.0), 0.10, 0.75)
	if rng.randf() < loft:
		b = "b"
	elif stp and need_rate < 1.4 and rng.randf() < 0.12:
		b = "x"
	ai = {"tc": F + bias * rng.randf_range(0.2, 1.0) + rng.randfn(0, sg), "az": _gap(38.0) if rng.randf() < 0.35 + 0.5 * L else natural() + rng.randfn(0, 32), "b": b}


## Direção com mais espaço entre os defensores, perto da natural da bola.
func _gap(spread: float) -> float:
	var nat := natural()
	var best := nat
	var bs := -99.0
	for i in 6:
		var az := nat + rng.randfn(0, spread)
		var near := 60.0
		for m: Mover in D:
			if int(m.data["i"]) < 2:
				continue
			var r := (m.p - Vector3(BX, 0, 0)).length()
			near = minf(near, absf(wrapf(az - rad_to_deg(atan2(m.p.z, m.p.x - BX)), -180, 180)) * (1.0 if r < 45.0 else 1.6))
		var sc := near - absf(az - nat) * 0.35
		if sc > bs:
			bs = sc
			best = az
	return best


## tc: instante em que o taco chega na bola; az: direção; b: "a" rasteira, "b" pelo alto, "x" defesa.
func _swing(tc: float, az: float, b: String) -> void:
	var F: float = pit["F"]
	var w := (0.082 * ease_k() * byd(1.3, 1.0, 0.85)) if ours() else 0.078
	if b == "x":
		w *= 1.7
	if float(pit["len"]) < 2.7:
		w *= 0.86
	var e := (tc - F) / w
	var z := ball_at(F).z
	var reach := z < 1.15 and z > -0.75
	sw = {"tc": tc, "err": e, "b": b, "az": az, "made": absf(e) < 1.75 and reach, "z": z, "y": ball_at(F).y}
	# contato só de borda pode ir para dentro, nas próprias estacas
	if sw["made"] and absf(e) > 1.3 and rng.randf() < 0.15 and not hits_stumps() and z < 0.35:
		sw["made"] = false
		sw["inside"] = true
	sw["anim"] = F if sw["made"] else tc
	sw["pull"] = float(sw["y"]) > 0.95 or (absf(az) > 55.0 and float(sw["y"]) > 0.62)
	Sfx.play("vento_passa", 0.5, 1.1)


func _contact() -> void:
	var e: float = sw["err"]
	var b: String = sw["b"]
	var L: float = pit["len"]
	var sk := power(me) if ours() else lv()
	var tq := clampf(1.0 - pow(absf(e) / 1.25, 2.0), 0.0, 1.0)
	var df := absf(wrapf(float(sw["az"]) - natural(), -180.0, 180.0))
	var mt := 1.0 - 0.62 * pow(clampf(df / 140.0, 0.0, 1.0), 1.4)
	var lk := 0.62 if L < 2.7 else (1.0 if L < 5.2 else (0.86 if L < 7.8 else 0.93))
	var q := tq * mt
	var az := float(sw["az"]) + e * 24.0 + rng.randfn(0, 4.0)
	var el := 0.0
	var sp := 0.0
	var edge_hit := absf(e) > 1.12 and b != "x"
	if b == "x":
		sp = rng.randf_range(2.5, 7.0)
		el = -14.0
		az = clampf(az, -60.0, 60.0)
	elif edge_hit:
		if e > 0.0:
			az = rng.randf_range(148.0, 186.0)            # raspou atrás, para o guarda-estacas
			sp = rng.randf_range(14.0, 22.0)
			el = rng.randf_range(-6.0, 16.0)
		else:
			az += rng.randf_range(-20.0, 60.0)            # bateu na ponta e subiu
			sp = rng.randf_range(11.0, 19.0)
			el = rng.randf_range(32.0, 66.0)
	elif b == "b":
		sp = (33.5 + sk * 6.0) * lerpf(0.52, 1.0, q) * lerpf(lk, 1.0, 0.45)
		el = 33.0 + (1.0 - q) * rng.randf_range(-14.0, 26.0) + rng.randfn(0, 3.0)
	else:
		sp = (31.0 + sk * 5.0) * lerpf(0.30, 1.0, q) * lk
		el = lerpf(12.0, -3.0, q) + rng.randfn(0, 3.0)
	if b != "x" and not edge_hit:
		var loft := side_plan(0 if ours() else 1)
		el += 8.0 * loft
		sp *= 1.0 + 0.055 * loft
	sw["edge"] = edge_hit
	sw["q"] = q
	var A := deg_to_rad(az)
	var E := deg_to_rad(el)
	bp = ball_at(float(pit["F"]))
	_launch(bp, Vector3(cos(A) * cos(E), sin(E), sin(A) * cos(E)) * sp, clampf(el / 32.0, -0.3, 1.0) * 1000.0)
	lt = 0.0
	press = -9.0
	play_done = 0.0
	st = "vivo"
	run["s"] = 0.0 if b == "x" else 0.10         # o parceiro já saiu da linha e o batedor vem no embalo do golpe
	holder = null
	trail.clear()
	Sfx.play("taco", lerpf(0.4, 1.0, q), 0.85)
	cam.shake = maxf(cam.shake, 0.08 + q * 0.2)
	note("rebatida %s v=%.0f el=%.0f az=%.0f q=%.2f e=%.2f" % [b, sp, el, az, q, e])
	if ours():
		hud.pop("DE RASPÃO" if edge_hit else ["CEDO", "NO TEMPO", "TARDE"][0 if e < -0.5 else (2 if e > 0.5 else 1)], Hud.TEAL if absf(e) <= 0.5 else (Hud.CORAL if edge_hit else Hud.WHITE))
	_plan(0.24 if edge_hit else 0.34)
	hype = maxf(hype, 0.4 + q * 0.35)
	_covers()


## Quem não vai na bola cobre as estacas.
func _covers() -> void:
	var f: Mover = take["m"] if not take.is_empty() else null
	var c0: Mover = D[1] if f != D[1] else D[2]
	var c1: Mover = D[0] if f != D[0] else D[5]
	c0.go(Vector3(-0.55, 0, 0.1), 6.2)
	c1.go(Vector3(PL + 0.55, 0, 0.1), 6.0)
	c0.face = bp
	c1.face = bp


# ------------------------------------------------------------------ bola viva

func _edge(a: Vector3, b: Vector3) -> String:
	var c := Vector2(CX, 0)
	if Vector2(b.x, b.z).distance_to(c) > ROPE and Vector2(a.x, a.z).distance_to(c) <= ROPE:
		return "fora"
	return ""


func _live(dt: float) -> void:
	_defend(dt)
	if st != "vivo":
		return
	if edge < 90.0 and not bound and lt > edge:
		bound = true
		_boundary()
		return
	_running(dt)
	if st != "vivo":
		return
	if ours() and Ctl.hit("b") and not bound and lt > 0.3:
		_call_run()
	_auto_run()
	if not caught and holder != null and pend.is_empty() and float(run["s"]) >= float(run["n"]) - 0.001 and hold_t < 0.15:
		play_done += dt
		if play_done > 0.25:
			_end_play()
	else:
		play_done = 0.0
	if lt > 15.0:
		_end_play()


## Segundos para completar a corrida n.
func need(n: int) -> float:
	var s := float(run["s"])
	var tv := maxf(0.0, n - ceilf(s + 0.001)) * 0.45
	return (n - s) * RUN / (vrun + 0.25) + (1.0 - float(run["v"]) / (vrun + 0.25)) * 0.40 + tv


func danger() -> float:
	return minf(eta(Vector3(0, 0, 0)), eta(Vector3(PL, 0, 0)))


func _auto_run() -> void:
	if sw["b"] == "x" or int(lt * 60.0) % 4 != 0 or lt < 0.15 or bound:
		return
	var s := float(run["s"])
	var n := int(run["n"])
	if n >= 3 or s < n - 0.35:
		return
	if not take.is_empty() and take["air"] and holder == null and take["m"] in [D[1], D[2]]:
		return
	var mg := 0.42 if ours() else lerpf(0.5, 0.22, lv())
	if inn == 1 and not ours() and left() <= 3:
		mg -= 0.15
	if need(n + 1) + mg < danger():
		run["n"] = n + 1


## O jogador pede mais uma corrida, por conta e risco.
func _call_run() -> void:
	if float(run["s"]) < float(run["n"]) - 0.5 or int(run["n"]) >= 3:
		return
	run["n"] = int(run["n"]) + 1
	hud.pop("CORRE!", Hud.GOLD)
	Sfx.play("ui_ok", 0.6)


func _running(dt: float) -> void:
	var s := float(run["s"])
	var n := float(run["n"])
	if n < 1.0 or s >= n - 0.0001:
		run["v"] = move_toward(float(run["v"]), 0.0, 14.0 * dt)
		return
	run["v"] = move_toward(float(run["v"]), vrun + 0.25, 9.0 * dt)
	var s2 := minf(n, s + float(run["v"]) * dt / RUN)
	if floorf(s2 + 0.0001) > floorf(s + 0.0001):
		run["v"] = float(run["v"]) * 0.15
		if not (caught):
			hud.pop("+1", Hud.GOLD if ours() else Hud.CORAL)
			Sfx.play("ok", 0.35)
	run["s"] = s2


## Quem está correndo para a ponta e: 0 o rebatedor, 1 o parceiro.
func who_to(e: int) -> int:
	var g := ceili(float(run["s"]) + 0.001)
	return 0 if (g % 2 == 1) == (e == 1) else 1


func _choose() -> Dictionary:
	if caught or bound or float(run["s"]) >= float(run["n"]) - 0.001:
		return {}
	var e := 0 if holder.dist(Vector3.ZERO) < holder.dist(Vector3(PL, 0, 0)) else 1
	if not ours() and Ctl.dir.length() > 0.6:
		e = 0 if Ctl.dir.y < 0.0 else 1
	var p := Vector3(PL * e, 0, 0)
	var m: Mover = D[0] if e == 1 else D[1]
	if m == holder and holder.dist(p) > 5.0:
		m = D[5] if e == 1 else D[2]
	if holder.dist(p) < 3.0:
		m = holder
	return {"p": p + Vector3(-0.5 if e == 0 else 0.5, 0, 0.1), "m": m, "key": e}


func _arrived(key: Variant) -> void:
	var e := int(key)
	hold_t = 0.2
	if float(run["s"]) < float(run["n"]) - 0.0001:
		var frac := ceilf(float(run["s"]) + 0.001) - float(run["s"])
		_break(e, 1.0 if e == 1 else -1.0)
		if frac * RUN > 0.35 and int(run["n"]) > 0:
			var k := who_to(e)
			ev_runs = int(floorf(float(run["s"]) + 0.001))
			_wicket(k, "ELIMINADO NA CORRIDA", "Faltou %s m" % num(frac * RUN, 1))
			_dead(2.4)
		else:
			hud.pop("CHEGOU A TEMPO!", Hud.TEAL if ours() else Hud.CORAL)


func _picked(air: bool, m: Mover) -> void:
	if not air:
		return
	if noball or free_hit:
		hud.pop("BOLA LIVRE: NÃO ELIMINA", Hud.WHITE)
		return
	caught = true
	run["n"] = float(run["s"])
	_wicket(0, "PEGOU NO AR!", str(m.a.info.get("sobrenome", "")))
	ev_runs = 0
	_dead(2.4)


func _boundary() -> void:
	var six := edge_air
	ev_runs = 6 if six else 4
	fours[bat_side] += 1
	note("limite %d" % ev_runs)
	_sig("seis" if six else "larga")
	_reage_defesa(-0.6 if six else -0.4, 0.5)
	Reage.leve(batter(0), 0.9 if six else 0.5)
	Reage.lance(batter(1), 0.8 if six else 0.4)
	hud.say("SEIS!" if six else "QUATRO!", str(batter(0).info.get("sobrenome", "")), Hud.GOLD if ours() else Hud.CORAL, 1.7)
	if ours():
		cheer(1.0 if six else 0.85)
	else:
		Sfx.cheer(0.5)
	if six and ours():
		cam.shake = 0.5
	_dead(2.3 if six else 1.8)


func _end_play() -> void:
	if st != "vivo":
		return
	ev_runs = int(floorf(float(run["s"]) + 0.001))
	if ev_runs == 0 and sw["b"] == "x":
		hud.pop("DEFENDEU", Hud.WHITE)
	_dead(0.75)


func _dead(sec: float) -> void:
	st = "morta"
	st_t = sec
	last_k = int(pit["k"]) if not pit.is_empty() else 0
	last_len = float(pit.get("len", 6.0))
	var n := ev_runs + (1 if noball else 0)
	pts[bat_side] += n
	var sc: Array = score_of[bt[0]]
	if legal and not noball:
		balls += 1
		sc[1] += 1
	if ball_txt != "L":
		sc[0] += ev_runs
	if ball_txt == "":
		ball_txt = str(ev_runs) if ev_runs > 0 else "•"
	if noball:
		ball_txt = "I" + (str(ev_runs) if ev_runs > 0 else "")
	over_log.append(ball_txt)
	note("bola %d.%d: %s  placar %d/%d" % [balls / 6, balls % 6, ball_txt, pts[bat_side], wk[bat_side]])


func _dead_step(dt: float) -> void:
	if holder != null:
		_put_ball(hand(holder))
	elif bound:
		lt += dt
		_put_ball(at(lt), 9.0)
		trail.push(bp, cam.global_position)
	elif not pit.is_empty() and bowled_end == false and sw.is_empty():
		pass
	if out_who < 0 and not bound:
		_running(dt)


func _next_ball() -> void:
	free_hit = noball or (free_hit and not legal)
	var swap := ev_runs % 2 == 1 and ball_txt != "L"
	if out_who >= 0:
		var old := batter(out_who)
		_bench(old, nexti)
		for c in clubs:
			if old.is_ancestor_of(c):
				c.get_parent().remove_child(c)
				add_child(c)
		if wk[bat_side] < wmax() and nexti < 11:
			bt[out_who] = nexti
			score_of[nexti] = [0, 0]
			nexti += 1
	if swap:
		_swap_ends()
	var won: bool = inn == 1 and pts[bat_side] >= target()
	if won or wk[bat_side] >= wmax() or left() <= 0:
		_end_innings()
		return
	if balls % 6 == 0 and legal and not noball and balls > 0:
		_swap_ends()
		over_log = []
		_field()
		hud.say("NOVO OVER", ("Boleador de giro" if spin() else "Boleador rápido"), Hud.WHITE, 1.1)
		_reset_ball()
		st = "pausa"
		st_t = 1.0
		return
	_reset_ball()
	if free_hit:
		hud.pop("BOLA LIVRE", Hud.GOLD)
	st = "sinal"
	st_t = 1.0
	pt_t = 0.0
	aimp = Vector2(6.2, 0.12)


func _swap_ends() -> void:
	bt = [bt[1], bt[0]]
	clubs.reverse()


func _end_innings() -> void:
	for c in clubs:
		c.get_parent().remove_child(c)
		add_child(c)
		c.position = Vector3(0, -3, 0)
	if inn == 0:
		inn = 1
		_innings()
		return
	if pts[0] == pts[1]:
		if super_ >= 2:
			# regra de desempate final: mais bolas no limite; se ainda igual, moeda
			_final(fours[0] > fours[1] if fours[0] != fours[1] else rng.randf() < 0.5, "%d a %d nos limites" % [fours[0], fours[1]])
			return
		super_ += 1
		inn = 0
		first = bat_side
		_innings()
		return
	var w := 0 if pts[0] > pts[1] else 1
	var by := ""
	if w == bat_side:
		var r: int = wmax() - int(wk[w])
		by = "por %d eliminações de sobra" % r if r > 1 else "por uma eliminação de sobra"
	else:
		var r := absi(pts[0] - pts[1])
		by = "por %d corridas" % r if r > 1 else "por uma corrida"
	_final(w == 0, "%d a %d, %s" % [pts[0], pts[1], by])


func _final(win: bool, txt: String) -> void:
	st = "fim"
	over(win, txt)


# ------------------------------------------------------------------ corpos

func _wicket_pose(w: Array) -> void:
	var x: float = w[3]
	var dir: float = w[4]
	for i in 3:
		var s: Node3D = w[1][i]
		var k: float = smoothstep(0.0, 0.35, x) * [0.5, 1.0, 0.35][i] if x >= 0.0 else 0.0
		s.rotation = Vector3((i - 1) * 0.25 * k, 0, -dir * k * 1.1)
	for i in 2:
		var b: Node3D = w[2][i]
		var p := Vector3(0, 0.718, (i - 0.5) * 0.0955)
		if x >= 0.0:
			p += Vector3(dir * (2.2 + i), 0, (i - 0.5) * 2.2) * minf(x, 0.9)
			p.y = maxf(0.01, 0.718 + 3.4 * x - 4.9 * x * x)
			b.rotation = Vector3(x * 9.0, x * 7.0, 0) if p.y > 0.02 else b.rotation
		else:
			b.rotation = Vector3.ZERO
		b.position = p


func _anim(dt: float) -> void:
	for w: Array in wickets:
		if w[3] >= 0.0:
			w[3] += dt
			_wicket_pose(w)
	for m: Mover in D:
		var i := int(m.data["i"])
		if i == 1 and st in ["sinal", "gesto", "voo"] and draw_anim:
			var r := CROUCH.duplicate()
			var up := smoothstep(0.0, 0.5, pt_t) if st == "voo" else 0.0
			r["hip"] = (r["hip"] as Vector3).lerp(Vector3(0, 0.62, -0.10), up)
			r["hr"] = Vector3(-0.08, 0.55, 0.50)
			r["hl"] = Vector3(0.08, 0.55, 0.50)
			if st == "voo":
				var q := ball_at(t_at(m.p.x + 0.5))
				var c := m.a.to_local(Vector3(m.p.x + 0.5, clampf(q.y, 0.25, 1.7), clampf(q.z, -0.8, 1.2)))
				r["hl"] = (r["hl"] as Vector3).lerp(c + Vector3(0.06, 0, 0), up)
				r["hr"] = (r["hr"] as Vector3).lerp(c - Vector3(0.06, 0, 0), up)
			m.a.position = m.p
			m.yaw = rotate_toward(m.yaw, PI / 2, 7.0 * dt)
			m.a.rotation.y = m.yaw
			m.a.set_rig(r, 0.15)
			continue
		if st == "morta" and m.v.length() > 0.1 and not bound:
			m.go(m.p, 1.0)
		m.step(dt, draw_anim)
	if not draw_anim or st == "fim":
		return
	_anim_umpire(dt)
	_anim_batters(dt)


func _anim_umpire(dt: float) -> void:
	var u: Athlete = ath[-1]
	if sig != "":
		sig_t -= dt
		u.set_rig(SIGN[sig], 0.25)
		if sig_t <= 0.0:
			sig = ""
	else:
		u.run_at(0.0)


func _anim_batters(dt: float) -> void:
	var s := float(run["s"])
	var going := float(run["n"]) > 0.0
	if going and (sw.is_empty() or lt > 0.42):
		for k in 2:
			_hold_bat(k, false)
			_anim_runner(k, s, dt)
		return
	# parceiro atento, sai um passo junto com a soltura
	var b := batter(1)
	var ready := PL - 1.35 - (1.1 * smoothstep(0.0, 0.8, pt_t) if st in ["voo", "vivo"] else 0.0)
	var x0 := b.position.x
	b.position.x = move_toward(x0, ready, 2.6 * dt)
	b.run_at(absf(b.position.x - x0) / maxf(dt, 0.001))
	if st == "morta" and out_who == 0:
		batter(0).run_at(0.0)
		_hold_bat(0, false)
		return
	_hold_bat(0, true)
	var tk := 0.0
	if st == "voo":
		tk = 0.24 * smoothstep(0.0, float(pit["F"]) * 0.55, pt_t)
	if not sw.is_empty():
		var now := pt_t if st == "voo" else float(pit["F"]) + (lt if st == "vivo" else 9.0)
		tk = clampf(0.47 + now - float(sw["anim"]), 0.24, 1.55)
		if sw["b"] == "x":
			tk = minf(tk, 0.49)
	var pull := bool(sw.get("pull", false))
	var goal := float(sw.get("z", 0.0)) - (0.95 if pull else 0.42) if not sw.is_empty() else -0.42
	if st in ["voo", "vivo"]:
		pz = lerpf(pz, clampf(goal, -1.25, 0.45), 0.16)
	var step := Vector3(BX - (0.30 if pull else 0.0), 0, pz)
	batter(0).position = batter(0).position.move_toward(step, 3.6 * dt)
	var yaw := deg_to_rad(clampf(-float(sw.get("az", 0.0)) * 0.30, -24.0, 24.0)) if not sw.is_empty() and not pull else 0.0
	batter(0).rotation.y = lerp_angle(batter(0).rotation.y, yaw, 0.2)
	if pull:
		_bat_pose(batter(0), clubs[0], Strokes.BAT, tk, 0.48, float(sw.get("y", 0.9)), 0.98)
	else:
		_bat_pose(batter(0), clubs[0], Strokes.CRICKET, tk, 0.47, clampf(float(sw.get("y", 0.35)), 0.05, 0.8), 0.32)


func _anim_runner(k: int, s: float, dt: float) -> void:
	var a := batter(k)
	var i := int(floorf(s))
	var f := s - i
	var fwd := (i + k) % 2 == 0           # indo para a ponta do boleador
	if s >= float(run["n"]) - 0.0001 and s > 0.0:
		fwd = (i - 1 + k) % 2 == 0
		f = 1.0
	var x := lerpf(1.22, PL - 1.22, f if fwd else 1.0 - f)
	var z := -1.35 if k == 0 else 1.25
	# Ao cruzar o parceiro, muda de faixa sem trocar de lugar num quadro.
	var before := a.position
	a.position = before.move_toward(Vector3(x, 0, z), (vrun + 1.5) * dt)
	a.rotation.y = rotate_toward(a.rotation.y, PI / 2 if fwd else -PI / 2, 10.0 * dt)
	a.run_at(before.distance_to(a.position) / maxf(dt, 0.001))


# ------------------------------------------------------------------ câmera e tela

func _chase() -> Array:
	if phase == "intro" or st == "vivo" or D.is_empty() or (st == "morta" and bound):
		return []
	return [Vector3(-1.4, 0, 0.35), PI / 2, 2.6, 2.1] if ours() else [D[0].p, -PI / 2, 4.6, 2.6]


func _camera(_dt: float) -> void:
	if st == "vivo" or (st == "morta" and not sw.is_empty() and sw["made"]):
		if lt < 0.12 and st == "vivo":
			return
		var back := bp.x < -2.0
		var q := Vector3(bp.x, minf(bp.y, 26.0) * 0.55, bp.z)
		var far := Vector2(bp.x - 8.0, bp.z).length()
		var k := clampf(far / 60.0, 0.0, 1.0)
		if back:
			cam.to(Vector3(27.0 + bp.x * 0.2, 9.0 + k * 5.0, bp.z * 0.3), q.lerp(Vector3(4, 0, 0), 0.3), lerpf(44, 32, k), 4.0)
		else:
			cam.to(Vector3(-13.0 + bp.x * 0.32, 8.5 + k * 7.0, bp.z * 0.40), q.lerp(Vector3(PL * 0.6, 0, 0), 0.25 if far < 40.0 else 0.0), lerpf(50, 33, k), 4.0)
		return
	if ours():
		var c := Vector3(-3.7, 2.05, 0.62)
		var l := Vector3(9.0, 0.75, 0.10)
		_delivery_camera(c, l, 43)
	else:
		var c := Vector3(PL + 21.0, 7.0, 1.0)
		var l := Vector3(4.0, 0.7, 0.05)
		_delivery_camera(c, l, 14)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var s := ["%d/%d" % [pts[0], wk[0]], "%d/%d" % [pts[1], wk[1]]]
	if inn == 0 and D.size() > 0:
		s[1 - bat_side] = "-"
	h.score(P(), foe_p(), s[0], s[1], "CRÍQUETE", NAMES[stage])
	_panel(h)
	if not draw_anim:
		return
	if st in ["sinal", "gesto", "voo"]:
		_radar(h)
	if ours():
		if st == "voo" and sw.is_empty():
			var F: float = pit["F"]
			if pt_t / F > byd(0.05, 0.16, 0.32) and pt_t < float(pit["T1"]) * float(pit["tk"]):
				_spot(h, pit["P"], Hud.CORAL)
			if dif < 2:
				var w := (F - LEAD - pt_t) / 0.45
				var c := spt(ball_at(F))
				if w > -0.25:
					h.draw_arc(c, 13, 0, TAU, 24, Hud.WHITE, 3, true)
					h.draw_arc(c, 15 + 62 * maxf(w, 0.0), 0, TAU, 40, Hud.TEAL if absf(w) < 0.20 else Color(Hud.WHITE, 0.8), 5, true)
		if st in ["sinal", "gesto", "voo"]:
			h.hint("{dir} direção  ·  {a} rasteira  {b} pelo alto  {x} defende  ·  aperte quando a bola chegar")
		elif st == "vivo" and not bound:
			h.hint("{b} pede mais uma corrida")
	else:
		if st == "sinal":
			_spot(h, Vector3(aimp.x, 0.03, aimp.y), Hud.GOLD)
			var t_ := "{dir} mira"
			for i in 4:
				t_ += "  ·  {%s} %s" % [BTN[i], str(PT()[i][0]).to_lower()]
			h.hint(t_, -1.0, 25.0)
		elif st == "gesto":
			_spot(h, Vector3((pit["tgt"] as Vector2).x, 0.03, (pit["tgt"] as Vector2).y), Color(Hud.GOLD, 0.6))
			h.ring(1.0 - (wind_rel - wind) / 0.6, absf(wind - wind_rel) < 0.09, "a", "SOLTE", Vector2(h.W * 0.5, h.H - 190))
			h.hint("{a} no instante da soltura")
		elif st == "vivo" and holder == null and thr.is_empty() and pend.is_empty() and not take.is_empty():
			var m: Mover = take["m"]
			h.ring(1.0 - (float(take["t"]) - lt) / 0.6, absf(float(take["t"]) - lt) < 0.15, "a", "", spt(m.p + Vector3(0, 2.4, 0)))
			h.hint("{a} pega na hora certa  ·  segure {up} ou {down} para escolher as estacas")
	if st == "morta" and pit.has("kmh") and (sw.is_empty() or not sw["made"]):
		h.clock("%d km/h" % int(pit["kmh"]), str(PT()[mini(int(pit["k"]), 3)][0]) if spin() == bool(pit["spin"]) else "")


## Marca no chão onde a bola vai quicar.
func _spot(h: Hud, p: Vector3, col: Color) -> void:
	var pts_ := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		pts_.append(spt(Vector3(p.x + cos(a) * 0.42, 0.03, p.z + sin(a) * 0.17)))
	h.draw_colored_polygon(pts_.slice(0, 28), Color(col, 0.28))
	h.draw_polyline(pts_, col, 3.0, true)


## Campo visto de cima com os defensores, para achar os buracos.
func _radar(h: Hud) -> void:
	var c := Vector2(h.W - 132, 176)
	var R := 104.0
	h.draw_circle(c, R + 8, Color(Hud.NAVY, 0.80), true, -1, true)
	h.draw_circle(c, R, Color("#2f6a34"), true, -1, true)
	h.draw_arc(c, R * 0.43, 0, TAU, 40, Color(1, 1, 1, 0.25), 1.5, true)
	var k := R / ROPE
	var m := func(p: Vector3) -> Vector2: return c + Vector2(p.z, -(p.x - CX)) * k
	h.draw_line(m.call(Vector3.ZERO), m.call(Vector3(PL, 0, 0)), Color("#d8bf8a"), 5.0)
	if ours() and menu_dir != Vector2.ZERO:
		var o: Vector2 = m.call(Vector3.ZERO)
		var d := Vector2(menu_dir.x, -menu_dir.y)
		h.draw_colored_polygon(PackedVector2Array([o, o + d.rotated(-0.16) * R * 0.8, o + d.rotated(0.16) * R * 0.8]), Color(Hud.GOLD, 0.45))
	for q: Mover in D:
		h.draw_circle(m.call(q.p), 5, Hud.CORAL if ours() else Hud.GOLD, true, -1, true)
	h.draw_circle(m.call(Vector3(BX, 0, 0)), 4, Hud.WHITE, true, -1, true)


## Over, bolas do over, alvo e batedores.
func _panel(h: Hud) -> void:
	var o := Vector2(48, 40)
	h.rect(Rect2(o, Vector2(318, 150)), Color(Hud.NAVY, 0.90), 10)
	h.text(o + Vector2(18, 28), "%s %d.%d DE %d" % ["OVER", balls / 6, balls % 6, overs()], 26, Hud.WHITE, "numero", -1)
	if free_hit:
		h.text(o + Vector2(300, 28), "BOLA LIVRE", 20, Hud.GOLD, "texto_forte", 1)
	var n := over_log.size()
	for i in mini(n, 9):
		var s: String = over_log[n - mini(n, 9) + i]
		var c := o + Vector2(32 + i * 32, 62)
		h.draw_circle(c, 14, Hud.CORAL if s == "W" else (Hud.GOLD if s in ["4", "6"] else Hud.NAVY2), true, -1, true)
		h.text(c, s, 18, Hud.NAVY if s in ["4", "6"] else Hud.WHITE, "numero")
	if inn == 1:
		var r := maxi(0, target() - int(pts[bat_side]))
		h.text(o + Vector2(18, 94), "Faltam %d em %d bolas" % [r, left()], 21, Hud.GOLD, "texto_forte", -1)
	else:
		h.text(o + Vector2(18, 94), "Eliminações: %d de %d" % [wk[bat_side], wmax()], 21, Hud.WHITE, "texto_forte", -1)
	var sc: Array = score_of.get(bt[0], [0, 0])
	h.text(o + Vector2(18, 124), "%s  %d (%d)" % [str(batter(0).info.get("sobrenome", "")), sc[0], sc[1]], 21, Color(1, 1, 1, 0.8), "texto", -1, 0, 285)


# ------------------------------------------------------------------ robô

func _bot(dt: float) -> void:
	Ctl.bot_dir = Vector2.ZERO
	Ctl.bot_btn = {}
	if ours():
		if st in ["sinal", "gesto"]:
			bot = {}
		if st == "voo" and sw.is_empty():
			if bot.is_empty():
				var want := _gap(35.0)
				var b := "b" if rng.randf() < (0.30 if inn == 0 else clampf(float(target() - pts[bat_side]) / maxf(left(), 1) * 0.2, 0.12, 0.7)) else "a"
				bot = {"e": rng.randfn(0.0, 0.055), "az": deg_to_rad(want), "b": b, "go": not wide_ball()}
			Ctl.bot_dir = Vector2(sin(bot["az"]), cos(bot["az"]))
			if bot["go"] and pt_t >= float(pit["F"]) - LEAD - dt + float(bot["e"]):
				Ctl.bot_btn = {bot["b"]: true}
		elif st == "vivo" and rng.randf() < 0.002:
			Ctl.bot_btn = {"b": true}
	else:
		if st == "sinal":
			if not bot.has("t"):
				var k := _ai_pick()
				bot = {"t": _ai_target(k), "k": k, "e": rng.randfn(0, 0.07)}
			var d: Vector2 = (bot["t"] as Vector2) - aimp
			Ctl.bot_dir = Vector2(d.y * 7.0, d.x * 1.2).limit_length(1.0)
			if pt_t > 0.3 and int(pt_t * 60.0) % 4 == 0 and (absf(d.x) < 0.3 and absf(d.y) < 0.06 or pt_t > 1.6):
				Ctl.bot_btn = {BTN[int(bot["k"])]: true}
		elif st == "gesto":
			if bot.has("e") and wind >= wind_rel + float(bot["e"]) - dt:
				Ctl.bot_btn = {"a": true}
				bot = {}
		elif st == "vivo" and not take.is_empty() and holder == null:
			if absf(float(take["t"]) - lt) < dt and rng.randf() < 0.75:
				Ctl.bot_btn = {"a": true}
		elif st in ["morta", "pausa"]:
			bot = {}
