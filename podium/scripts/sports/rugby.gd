class_name Rugby
extends TeamSport
## Rugby 7. Passe só para trás ou para o lado, try levando a bola além da linha e conversão no pêndulo.
## No tackle a bola cai e os dois times disputam o ruck: apertar {a} depressa ajuda.

const RULES := {"n": 7, "HL": 50.0, "HW": 35.0, "gw": 2.8, "gh": 3.0, "gd": 1.0, "bola": "rugby", "modo": "braco", "run": 5.6, "sprint": 8.6, "passe": 14.0, "chute": 20.0,
	"alcance": 0.0, "area": 0.0, "min": 14, "gk": 0.0, "R": 0.10, "corpo": "forca", "kit": "rugby", "defesa": 0.0, "craque": 3, "roubo": 1.0, "cam": [9.5, 14.0, 36.0]}
const FORMA := [Vector2(-0.84, 0.40), Vector2(-0.55, 0.42), Vector2(-0.26, 0.44), Vector2(0.0, 0.47), Vector2(0.26, 0.44), Vector2(0.55, 0.42), Vector2(0.84, 0.40)]
const FUNDO := 10.0                # tamanho do in-goal
const PASS_E := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(20, -28, 0), "head": Vector3(-8, 50, 0), "hl": Vector3(-0.10, 0.98, 0.34), "hr": Vector3(-0.30, 0.94, 0.22), "fl": Vector3(0.18, 0.085, 0.24), "fr": Vector3(-0.18, 0.085, -0.20)}],
	[0.20, {"hip": Vector3(0, 0.84, 0.02), "spine": Vector3(18, 30, 0), "head": Vector3(-8, 30, 0), "hl": Vector3(0.62, 1.12, 0.36), "hr": Vector3(0.42, 1.10, 0.44), "fl": Vector3(0.20, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, -0.02)}],
	[0.45, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(20, 12, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.40, 1.0, 0.34), "hr": Vector3(-0.10, 1.0, 0.40), "fl": Vector3(0.18, 0.085, -0.12), "fr": Vector3(-0.18, 0.085, 0.20)}],
]
const PASS_D := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(20, 28, 0), "head": Vector3(-8, -50, 0), "hr": Vector3(0.10, 0.98, 0.34), "hl": Vector3(0.30, 0.94, 0.22), "fl": Vector3(0.18, 0.085, -0.20), "fr": Vector3(-0.18, 0.085, 0.24)}],
	[0.20, {"hip": Vector3(0, 0.84, 0.02), "spine": Vector3(18, -30, 0), "head": Vector3(-8, -30, 0), "hr": Vector3(-0.62, 1.12, 0.36), "hl": Vector3(-0.42, 1.10, 0.44), "fl": Vector3(0.18, 0.085, -0.02), "fr": Vector3(-0.20, 0.085, 0.10)}],
	[0.45, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(20, -12, 0), "head": Vector3(-8, 0, 0), "hr": Vector3(-0.40, 1.0, 0.34), "hl": Vector3(0.10, 1.0, 0.40), "fl": Vector3(0.18, 0.085, 0.20), "fr": Vector3(-0.18, 0.085, -0.12)}],
]
## Derrubado com a bola: cai de lado e estica os braços para trás.
const FALL := [
	[0.0, {"hip": Vector3(0, 0.80, 0), "spine": Vector3(24, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.20, 1.0, 0.36), "hr": Vector3(-0.20, 1.0, 0.36), "fl": Vector3(0.16, 0.085, 0.24), "fr": Vector3(-0.16, 0.085, -0.24)}],
	[0.24, {"hip": Vector3(0.05, 0.40, 0.30), "rot": Vector3(44, 0, 30), "spine": Vector3(20, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.40, 0.40, 0.86), "hr": Vector3(-0.10, 0.60, 0.80), "fl": Vector3(0.18, 0.10, -0.30), "fr": Vector3(-0.18, 0.20, -0.50)}],
	[0.42, {"hip": Vector3(0.10, 0.16, 0.50), "rot": Vector3(80, 0, 36), "spine": Vector3(8, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.42, 0.10, 1.20), "hr": Vector3(0.0, 0.16, 1.16), "fl": Vector3(0.20, 0.10, -0.34), "fr": Vector3(-0.10, 0.18, -0.36)}],
	[1.25, {"hip": Vector3(0.10, 0.16, 0.50), "rot": Vector3(80, 0, 36), "spine": Vector3(8, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.42, 0.10, 1.20), "hr": Vector3(0.0, 0.16, 1.16), "fl": Vector3(0.20, 0.10, -0.34), "fr": Vector3(-0.10, 0.18, -0.36)}],
	[1.8, {"hip": Vector3(0, 0.74, 0.20), "spine": Vector3(30, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.26, 0.9, 0.40), "hr": Vector3(-0.26, 0.9, 0.40), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, -0.10)}],
]
## Tackle: mergulha e abraça as pernas.
const HIT := [
	[0.0, {"hip": Vector3(0, 0.70, 0), "spine": Vector3(44, 0, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.40, 0.80, 0.50), "hr": Vector3(-0.40, 0.80, 0.50), "fl": Vector3(0.16, 0.085, 0.20), "fr": Vector3(-0.16, 0.085, -0.30)}],
	[0.20, {"hip": Vector3(0, 0.46, 0.30), "rot": Vector3(56, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.24, 0.62, 1.10), "hr": Vector3(-0.24, 0.62, 1.10), "fl": Vector3(0.18, 0.12, -0.44), "fr": Vector3(-0.18, 0.10, -0.60)}],
	[0.42, {"hip": Vector3(0, 0.18, 0.50), "rot": Vector3(84, 0, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.20, 0.26, 1.30), "hr": Vector3(-0.20, 0.26, 1.30), "fl": Vector3(0.18, 0.10, -0.36), "fr": Vector3(-0.18, 0.10, -0.40)}],
	[1.0, {"hip": Vector3(0, 0.18, 0.50), "rot": Vector3(84, 0, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.24, 0.12, 1.20), "hr": Vector3(-0.24, 0.12, 1.20), "fl": Vector3(0.18, 0.10, -0.36), "fr": Vector3(-0.18, 0.10, -0.40)}],
	[1.5, {"hip": Vector3(0, 0.74, 0.20), "spine": Vector3(30, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.26, 0.9, 0.40), "hr": Vector3(-0.26, 0.9, 0.40), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, -0.10)}],
]
const TRY := [
	[0.0, {"hip": Vector3(0, 0.70, 0), "spine": Vector3(36, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.10, 0.9, 0.40), "hr": Vector3(-0.10, 0.9, 0.40), "fl": Vector3(0.14, 0.085, 0.24), "fr": Vector3(-0.14, 0.085, -0.30)}],
	[0.22, {"hip": Vector3(0, 0.44, 0.30), "rot": Vector3(66, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.12, 0.40, 1.30), "hr": Vector3(-0.10, 0.40, 1.34), "fl": Vector3(0.16, 0.30, -0.50), "fr": Vector3(-0.16, 0.36, -0.54)}],
	[0.42, {"hip": Vector3(0, 0.16, 0.60), "rot": Vector3(84, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.12, 0.12, 1.66), "hr": Vector3(-0.10, 0.12, 1.70), "fl": Vector3(0.16, 0.12, -0.30), "fr": Vector3(-0.16, 0.16, -0.30)}],
	[1.3, {"hip": Vector3(0, 0.16, 0.60), "rot": Vector3(84, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.12, 0.12, 1.66), "hr": Vector3(-0.10, 0.12, 1.70), "fl": Vector3(0.16, 0.12, -0.30), "fr": Vector3(-0.16, 0.16, -0.30)}],
]

var ruck := {}                     # {s, k}: lado que levou o tackle e vantagem
var conv := {}                     # {s, x, a, done}


func _rules() -> void:
	C = RULES
	F = FORMA
	D = []
	has_gk = false
	gold_txt = "PONTO DE OURO"
	hint_on = "{dir} corre  ·  {a} passa para trás  {b} finta  {r} arranca  {x} chuta para a frente"
	hint_off = "{dir} corre  ·  {a} tackle  {b} troca de jogador  {r} arranca"


func _venue() -> void:
	Stage.sky(self, "dia", 35.0)
	Stage.ground(self, "mato", Vector2(700, 700), Vector3(0, -0.06, 0))
	Stage.ground(self, "grama", Vector2(HW * 2 + 14, (HL + FUNDO) * 2 + 8), Vector3.ZERO, {"gasto": [Vector4(0, -HL + 3.0, 7.0, 4.0), Vector4(0, HL - 3.0, 7.0, 4.0), Vector4(0, 0, 6.0, 3.5)]})
	var sx := HW + 7.5
	var sz := HL + FUNDO + 5.0
	Stage.stand(self, Vector3(sx, 0, -sz), Vector3(-sx, 0, -sz), 20, {"seed": 4})
	Stage.stand(self, Vector3(-sx, 0, -sz), Vector3(-sx, 0, sz), 18, {"seed": 5})
	Stage.stand(self, Vector3(sx, 0, sz), Vector3(sx, 0, -sz), 18, {"seed": 6})
	Stage.boards(self, Vector3(-sx, 0, -sz + 0.1), Vector3(sx, 0, -sz + 0.1), 1.0, 1)
	Stage.boards(self, Vector3(-sx + 0.1, 0, sz), Vector3(-sx + 0.1, 0, -sz), 1.0, 2)
	Stage.boards(self, Vector3(sx - 0.1, 0, -sz), Vector3(sx - 0.1, 0, sz), 1.0, 3)
	Stage.hills(self)
	Stage.skyline(self, Vector3(-120, 0, -330), 420)
	ArchOut.field_lights(self, sx, sz, 46.0, 18)
	var it: Array = [["r", -HW, -HL - FUNDO, HW, HL + FUNDO], ["l", -HW, -HL, HW, -HL], ["l", -HW, HL, HW, HL], ["l", -HW, 0.0, HW, 0.0], ["l", -HW, -HL + 22.0, HW, -HL + 22.0], ["l", -HW, HL - 22.0, HW, HL - 22.0]]
	for z: float in [-10.0, 10.0, -HL + 5.0, HL - 5.0]:
		var x := -HW + 1.0
		while x < HW - 1.0:
			it.append(["l", x, z, x + 2.0, z])
			x += 5.0
	Stage.lines(self, it, 0.10, Color.WHITE, 0.014)
	# postes em H com protetor e as bandeirinhas das linhas de gol e de fundo
	for s: float in [-1.0, 1.0]:
		PropsJogo.rugby_posts(self, s * HL)
		for x: float in [-HW, HW]:
			PropsJogo.corner_flag(self, Vector3(x, 0, s * HL), Color("#ff5a4e"), 1.2, 0.0 if x > 0 else PI)
			PropsJogo.corner_flag(self, Vector3(x, 0, s * (HL + FUNDO)), Color("#ff5a4e"), 1.2, 0.0 if x > 0 else PI)


# ------------------------------------------------------------------ andamento

func _kickoff(s: int) -> void:
	super._kickoff(s)
	ruck = {}
	conv = {}
	for m: Mover in all:
		var own_half := 0.5 - (0.12 if m.data["s"] == s else 0.16) - absf((m.data["base"] as Vector2).x) * 0.05
		m.p = W(m.data["s"], Vector2((m.data["base"] as Vector2).x * 0.9, own_half))
		m.go(m.p)
	# quem sofreu o ponto recebe: o outro time chuta do meio do campo e sobe junto para disputar a bola no alto
	var tk: Mover = M[1 - s][3]
	tk.p = Vector3(0, 0, -dz(1 - s) * 0.4)
	tk.go(tk.p)
	for m: Mover in M[s]:
		var b: Vector2 = m.data["base"]
		m.p = Vector3((1.0 if s == 0 else -1.0) * b.x * HW * 0.86, 0, -dz(s) * (13.0 + 9.0 * (1.0 - absf(b.x)) + (4.0 if int(m.data["i"]) % 2 == 0 else 0.0)))
		m.go(m.p)
	kick = {"s": 1 - s, "pos": tk.p, "m": tk, "tipo": "saida", "recebe": s}
	bp = tk.p + Vector3(0, 1.1, 0)
	ctl = tk if s == 1 else _nearest(0, Vector3(0, 0, -dz(0) * 20.0))


func _dead_ball(dt: float) -> void:
	super._dead_ball(dt)
	if st != "jogo" or not kick.has("recebe"):
		return
	# apito, chute alto e os dois times correm para o ponto da queda
	var s := int(kick["recebe"])
	kick.erase("recebe")
	var m: Mover = kick["m"]
	safe = 3.0
	var lado := 1.0 if rng.randf() < 0.5 else -1.0
	var alvo := Vector3(lado * rng.randf_range(0.18, 0.62) * HW, 1.2, -dz(s) * rng.randf_range(15.0, 23.0))
	var quem: Mover = null
	for o: Mover in M[s]:
		if quem == null or o.dist(alvo) < quem.dist(alvo):
			quem = o
	_release(m, alvo, "chute", func() -> void:
		var T := rng.randf_range(1.9, 2.4)
		bv = _launch_v(bp, alvo, T)
		_let_go(m)
		lock = 1.2
		rcv = quem
		safe = 0.0
		if s == 0:
			ctl = quem
		Sfx.play("chute", 0.9))


func _tick(dt: float) -> void:
	super._tick(dt)
	match st:
		"ruck": _ruck(dt)
		"try":
			if st_t > 2.4:
				_conversion()
		"conv": _kick_conv(dt)


func _in_net(_dt := 1.0 / 60.0) -> void:
	if st in ["ruck", "try"]:
		bv = Vector3.ZERO
	if st == "try":
		bp = (conv.from as Vector3).lerp(conv.touch, smoothstep(0.0, 0.38, st_t))


func _carry_limits() -> void:
	var s: int = own.data["s"]
	if absf(own.p.x) > HW + 0.1:
		_out_side(own.p, s)
	elif own.p.z * dz(s) > HL + 0.5:
		_try(own)
	elif own.p.z * dz(s) < -HL - FUNDO + 0.4:
		own.p.z = -dz(s) * (HL + FUNDO - 0.4)


func _end_line(from: Vector3) -> bool:
	if absf(from.z) < HL and absf(bp.z) >= HL and not shot.is_empty():
		var s := 0 if bp.z < 0.0 else 1
		if absf(bp.x) < 2.8 and bp.y > 3.0 and int(shot["s"]) == s:
			pts[s] += 3
			hud.say("DROP GOL!", name_of(P() if s == 0 else foe_p()), Hud.GOLD if s == 0 else Hud.CORAL, 2.0)
			cheer(0.9)
			_after_score(s)
			return true
	if absf(bp.z) > HL + FUNDO:
		var d := 0 if bp.z > 0.0 else 1
		_restart(d, Vector3(0, 0, -dz(d) * (HL - 20.0)), "saida22")
		return true
	return false


func _after_score(s: int) -> void:
	if golden or (tm >= T_all and pts[0] != pts[1]):
		st = "gol"
		st_t = 0.0
		shot = {"s": s}
		own = null
		after(1.4, func() -> void:
			if st == "gol":
				_end())
		return
	_kickoff(1 - s)
	_volta_ao_lugar()
	_sync_formation()


## A conversão e o reinício podem vir depois do passo dos jogadores.
## A nova formação precisa estar em cena já no quadro do corte.
func _sync_formation() -> void:
	for m: Mover in all:
		m.a.position = m.p
		m.a.rotation.y = m.yaw
	ball.position = bp


func _try(m: Mover) -> void:
	var s: int = m.data["s"]
	pts[s] += 5
	st = "try"
	st_t = 0.0
	own = null
	last = m
	bv = Vector3.ZERO
	pend = {}
	shot = {"s": s}
	conv = {"s": s, "x": clampf(m.p.x, -HW * 0.8, HW * 0.8), "a": 0.0, "ok": false, "t": -1.0}
	m.act(TRY, 0.0, -1.0)
	m.v = Vector3(0, 0, dz(s) * 5.0)
	m.go(m.p + Vector3(0, 0, dz(s) * 1.6), 5.0)
	conv["from"] = bp
	conv["touch"] = m.p + Vector3(0, 0.12, dz(s) * 2.0)
	note("try %d (%d a %d)" % [s, pts[0], pts[1]])
	hud.say("TRY!", "%s · %s" % [str(m.a.info.get("sobrenome", "")), name_of(P() if s == 0 else foe_p())], Hud.GOLD if s == 0 else Hud.CORAL, 2.0)
	if s == 0:
		cheer(1.0)
	else:
		Sfx.aww(0.7)
		hype = maxf(hype, 0.7)


# ------------------------------------------------------------------ conversão

func _conversion() -> void:
	if golden:
		_after_score(int(conv["s"]))
		return
	st = "conv"
	st_t = 0.0
	var s := int(conv["s"])
	var tk: Mover = M[s][3]
	var spot := Vector3(conv["x"], 0, dz(s) * (HL - 17.0))
	var aim := (goal_of(s) - spot).normalized()
	for m: Mover in all:
		m.release()
		m.y = 0.0
		if m != tk:
			m.p = Vector3((m.data["base"] as Vector2).x * HW * 0.8, 0, dz(s) * (HL - 28.0 if m.data["s"] == s else HL + 1.0))
			m.go(m.p)
			m.face = spot
	tk.p = spot - aim * 1.7 + aim.cross(Vector3.UP) * -0.35
	tk.go(tk.p)
	tk.face = goal_of(s)
	tk.yaw = atan2(aim.x, aim.z)
	conv["m"] = tk
	conv["spot"] = spot
	last = tk
	ctl = tk if s == 0 else ctl
	bp = spot + Vector3(0, 0.16, 0)
	bv = Vector3.ZERO
	_sync_formation()
	if draw_anim:
		_cams()
		cam.cut(cam.pos, cam.at, cam.zoom)


func _kick_conv(dt: float) -> void:
	var s := int(conv["s"])
	var tk: Mover = conv["m"]
	var spot: Vector3 = conv["spot"]
	if float(conv["t"]) < 0.0:
		bp = spot + Vector3(0, 0.16, 0)
		bv = Vector3.ZERO
		conv["a"] = sin(st_t * lerpf(2.6, 3.5, byd(0.0, 0.5, 1.0)))
		var go := false
		if s == 0:
			go = st_t > 0.5 and (Ctl.hit("a") or Ctl.hit("x")) or st_t > 7.0
		else:
			go = st_t > 1.3
			conv["a"] = rng.randfn(0, 0.42 - 0.22 * skill(tk))
		if go:
			conv["t"] = 0.0
			tk.go(spot, 4.0)
			tk.clip("chute", {"from": 0.42, "speed": 1.2, "blend": 0.12, "loop": false}, 0.85)
		return
	var was := float(conv["t"])
	conv["t"] = was + dt
	if was < 0.32 and float(conv["t"]) >= 0.32:
		var g := goal_of(s)
		var to := g + Vector3(float(conv["a"]) * -dz(s) * 7.5, 5.6, 0)
		var T := bp.distance_to(to) / 19.0
		bv = (to - bp) / T + Vector3.UP * 4.9 * T
		conv["ok"] = absf(to.x) < 2.75
		Sfx.play("chute", 0.9)
		conv["T"] = 0.32 + T
	if conv.has("T") and was < float(conv["T"]) and float(conv["t"]) >= float(conv["T"]):
		if conv["ok"]:
			pts[s] += 2
			hud.pop("CONVERTEU +2", Hud.GOLD if s == 0 else Hud.CORAL)
			if s == 0:
				cheer(0.8)
		else:
			hud.pop("PRA FORA", Hud.WHITE)
	if conv.has("T") and float(conv["t"]) > float(conv["T"]) + 1.0:
		_after_score(s)


# ------------------------------------------------------------------ tackle e ruck

func _press(_dt: float) -> void:
	if own == null or safe > 0.0:
		return
	for m: Mover in M[1 - int(own.data["s"])]:
		if own == null:
			return
		if m == ctl or float(m.data["cool"]) > 0.0 or float(m.data["stun"]) > 0.0:
			continue
		if m.dist(own.p) < 1.25:
			_tackle(m)


func _defend(m: Mover, _alt: bool) -> void:
	_tackle(m)


func _tackle(m: Mover, _slide := false) -> void:
	m.data["cool"] = 1.4
	var o := own
	var d := m.dist(o.p) if o != null else 9.0
	if m == ctl or d < 1.6:
		m.act(HIT, 0.0, -1.0)
		m.freeze = true
	if o == null or o.data["s"] == m.data["s"] or safe > 0.0:
		m.data["stun"] = 0.9
		return
	var ch := 0.70 * (1.0 - smoothstep(1.0, 2.3, d)) * (0.72 + 0.35 * skill(m))
	if float(o.data["burst"]) > 0.0:
		ch *= 0.30
	ch *= byd(0.84, 1.02, 1.12) if m.data["s"] == 1 else (byd(1.25, 1.05, 0.95) if m == ctl else 0.74)
	m.data["stun"] = 1.5
	if rng.randf() > ch:
		return
	# derrubou: bola no chão, disputa
	Sfx.play("queda", 0.7)
	cam.shake = maxf(cam.shake, 0.2)
	Ctl.rumble(0.7, 0.3, 0.18)
	o.act(FALL, 0.0, -1.0)
	o.body_fall((o.p - m.p).normalized() * 2.4 + o.v * 0.35, 1.9)
	o.data["stun"] = 1.9
	o.v *= 0.5
	o.go(o.p)
	pend = {}
	last = o
	own = null
	rcv = null
	charge = -1.0
	var s: int = o.data["s"]
	st = "ruck"
	st_t = 0.0
	ruck = {"s": s, "k": byd(0.86, 0.82, 0.76) if s == 0 else byd(0.84, 0.90, 0.95), "dur": rng.randf_range(1.25, 2.35)}
	bv = Vector3.ZERO
	# A mão leva a bola ao solo durante a queda, antes da disputa.
	ruck["from"] = bp
	ruck["to"] = Vector3(clampf(o.p.x, -HW + 0.6, HW - 0.6), float(C["R"]), o.p.z - dz(s) * 0.5)
	if m.data["s"] == 0:
		hud.pop("TACKLE!", Hud.TEAL)
	if s == 0 or ctl == null or float(ctl.data["stun"]) > 0.0:
		ctl = _nearest(0, bp)


func _ruck(dt: float) -> void:
	for m: Mover in all:
		for k: String in ["cool", "stun", "burst"]:
			m.data[k] = maxf(0.0, float(m.data[k]) - dt)
	tm += dt
	bv = Vector3.ZERO
	bp = (ruck.from as Vector3).lerp(ruck.to, smoothstep(0.0, 0.26, st_t))
	_ai_shape(dt)
	var s := int(ruck["s"])
	# dois do ataque protegem a bola, um ou dois da defesa contestam; o resto já arma as linhas
	var dentro: Array[Mover] = []
	for q in 2:
		for j in (2 if q == s or float(ruck["dur"]) > 1.8 else 1):
			var n: Mover = null
			for m: Mover in M[q]:
				if m in dentro or m.data.has("fora") or float(m.data["stun"]) > 0.35:
					continue
				if n == null or m.dist(bp) < n.dist(bp):
					n = m
			if n == null:
				continue
			dentro.append(n)
			var lx := (0.32 if j == 0 else -0.42) * (1.0 if q == 0 else -1.0)
			n.go(bp + Vector3(lx, 0, -dz(q) * (0.62 + 0.5 * j)), float(C["sprint"]))
			n.face = bp + Vector3(0, 0, dz(q))
			if n.dist(bp) < 1.4:
				n.stance = "baixa"
	if Ctl.hit("a"):
		ruck["k"] = float(ruck["k"]) + (0.014 if s == 0 else -0.020)
		Ctl.rumble(0.25, 0.0, 0.05)
	if st_t < float(ruck["dur"]) - 0.7 * maxf(0.0, float(ruck["k"]) - 0.9) * 4.0:
		return
	var win := s if rng.randf() < clampf(float(ruck["k"]), 0.4, 0.98) else 1 - s
	var g := _nearest(win, bp)
	if g.dist(bp) > 2.0 and st_t < 2.6:
		return
	for m: Mover in all:
		m.stance = "base"
		if m.data["s"] != win and m != g and (m.p.z - bp.z) * dz(win) < 2.5 and (m.p.z - bp.z) * dz(win) > -4.0:
			m.data["stun"] = maxf(float(m.data["stun"]), 0.5)
	if win != s:
		hud.pop("ROUBOU NO RUCK!", Hud.TEAL if win == 0 else Hud.CORAL)
	st = "jogo"
	gain(g)
	safe = 0.9
	g.data["dec"] = rng.randf_range(0.12, 0.35)
	g.data["base_ruck"] = 1.1            # quem tira a bola do ruck abre o jogo com um passe


# ------------------------------------------------------------------ passe e inteligência

func _option(m: Mover, dir := Vector3.ZERO, _quer := -1.0) -> Array:
	var s: int = m.data["s"]
	var best: Mover = null
	var bs := -1e9
	for o: Mover in M[s]:
		if o == m or float(o.data["stun"]) > 0.0:
			continue
		var v := o.p - m.p
		if v.z * dz(s) > -0.25:
			continue
		var d := Vector2(v.x, v.z).length()
		if d < 1.5 or d > 20.0:
			continue
		var sc := -d * 0.10 + minf(_lane(m, o.p), 2.5) * 0.4
		if dir != Vector3.ZERO and absf(dir.x) > 0.25:
			sc += 3.0 if signf(dir.x) == signf(v.x) else -3.0
		else:
			var free := 9.0
			for e: Mover in M[1 - s]:
				if (e.p.z - o.p.z) * dz(s) > -1.0:
					free = minf(free, e.dist(o.p))
			sc += free * 0.45
			if m.data.has("base_ruck"):
				sc -= absf(d - 9.0) * 0.14       # do ruck a bola sai para o primeiro da linha, não para o vizinho
			if o == tat.veio:
				sc -= 1.2
		if sc > bs:
			bs = sc
			best = o
	return [best, bs]


func _shoot(m: Mover, aim: float, pw: float, _head := false, _alto := "") -> void:
	var s: int = m.data["s"]
	var g := goal_of(s)
	_release(m, m.p + Vector3(0, 0, dz(s) * 5.0), "chute", func() -> void:
		var d := m.dist(g)
		var dir := (g + Vector3(aim * 9.0 * (1.0 if s == 0 else -1.0), 0, 0) - m.p) if d < 26.0 else Vector3(aim * 0.7, 0, dz(s))
		dir.y = 0.0
		bv = dir.normalized() * lerpf(9.0, 17.0, pw) + Vector3.UP * lerpf(4.0, 12.0, pw)
		_let_go(m)
		rcv = null
		shot = {"s": s, "T": 9.0, "t": 0.0, "to": g}
		stats["chutes"][s] += 1
		Sfx.play("chute", 0.8))


func _ai_owner(dt: float) -> void:
	if own == null or own == ctl or not pend.is_empty():
		return
	var m := own
	m.data["dec"] = float(m.data["dec"]) - dt
	_run_line(m)
	if float(m.data["dec"]) > 0.0:
		return
	m.data["dec"] = rng.randf_range(0.22, 0.4)
	var j := _joga(m)
	if j[0] != null:
		_pass(m, j[0])
	elif bool(j[1]):
		m.data["burst"] = 0.5


## Fixa e passa: o portador atrai o defensor e solta antes do contato para quem tem mais campo aberto. [para quem, finta].
func _joga(m: Mover) -> Array:
	var s := int(m.data["s"])
	var near := _livre(m, m.p)
	var o := _option(m)
	var alvo: Mover = o[0]
	if m.data.has("base_ruck"):
		m.data["base_ruck"] = float(m.data["base_ruck"]) - 0.3
		if float(m.data["base_ruck"]) <= 0.0:
			m.data.erase("base_ruck")
		if alvo != null and _lane(m, alvo.p) > 0.8 and rng.randf() < 0.72:
			m.data.erase("base_ruck")
			return [alvo, false]
	if alvo == null or prog(s, m.p) > 0.93:
		return [null, near < 2.6 and rng.randf() < 0.35 * skill(m)]
	var ganho := _livre(m, alvo.p) - near
	var quer := 0.0
	# corre primeiro: ganha metros, atrai o defensor e só então solta. Sem vantagem lá fora, entra no contato
	if own_t < 0.55 and near > 2.2:
		return [null, false]
	if near < 3.4:
		quer = 0.34 + 0.12 * clampf(ganho, -1.0, 4.0)
	elif near < 6.0:
		quer = 0.07 + 0.09 * clampf(ganho, -0.5, 5.0)
	elif near < 11.0 and ganho > 4.0:
		quer = 0.25
	if _lane(m, alvo.p) < 0.7:
		quer *= 0.35
	if rng.randf() < quer:
		return [alvo, false]
	return [null, near < 3.0 and rng.randf() < 0.42 * skill(m) + 0.10]


## Campo aberto à frente de um ponto: distância do primeiro defensor de pé que ainda está na frente.
func _livre(m: Mover, q: Vector3) -> float:
	var near := 16.0
	var z := dz(int(m.data["s"]))
	for o: Mover in M[1 - int(m.data["s"])]:
		if float(o.data["stun"]) <= 0.0 and (o.p.z - q.z) * z > -0.8:
			near = minf(near, Vector2((o.p.x - q.x) * 1.15, o.p.z - q.z).length())
	return near


func _ai_shape(_dt: float) -> void:
	var os := int(own.data["s"]) if own != null else (int(rcv.data["s"]) if rcv != null else (int(kick["s"]) if st == "parada" else (int(ruck.get("s", -1)) if st == "ruck" else -1)))
	var hold := own.p if own != null else bp
	for s in 2:
		var ord: Array = M[s].duplicate()
		ord.sort_custom(func(a: Mover, b: Mover) -> bool: return a.p.x < b.p.x)
		var free: Array = []
		for m: Mover in ord:
			if m == own or (m == ctl and s == 0 and st == "jogo") or m.busy():
				continue
			if float(m.data["stun"]) > 0.0:
				m.go(m.p)
				continue
			if own == null and st == "jogo" and (rcv == m or (rcv == null and chase[s] == m)):
				m.go(chase_p[s] if chase[s] == m else bp, float(C["sprint"]) * _pace(s))
				m.face = bp
				continue
			free.append(m)
		var n := free.size()
		if os == s or os < 0:
			# apoio em linha, sempre atrás da bola
			var left := 0
			for m: Mover in free:
				if m.p.x < hold.x:
					left += 1
			left = clampi(left, mini(n, int((hold.x + HW) / 8.0)) if hold.x < 0.0 else maxi(0, n - int((HW - hold.x) / 8.0)), n) if absf(hold.x) > HW * 0.35 else left
			for i in n:
				var m: Mover = free[i]
				var k := (left - i) if i < left else (i - left + 1)
				var width := 7.6 + 1.45 * side_plan(s)
				var x := hold.x + (-width if i < left else width) * k
				x = clampf(x, -HW + 1.5, HW - 1.5)
				# parado no ruck a linha fica funda, para receber em velocidade; com a bola andando, acompanha
				var fundo := (4.6 if st == "ruck" else 2.0) + (1.9 if st == "ruck" else 1.55) * k
				var to := Vector3(x, 0, clampf(hold.z - dz(s) * fundo, -HL - FUNDO + 1, HL + FUNDO - 1))
				m.go(to, lerpf(2.6, float(C["sprint"]) * _pace(s), smoothstep(1.0, 6.5, m.dist(to) + (own.v.length() * 0.45 if own != null else 0.0))))
				m.face = hold
			continue
		# defesa: linha à frente da bola, um na sobra, os mais perto no tackle
		if n == 0:
			continue
		var near: Array = free.duplicate()
		near.sort_custom(func(a: Mover, b: Mover) -> bool: return a.dist(hold) < b.dist(hold))
		var back: Mover = free[n / 2]
		for i in n:
			var m: Mover = free[i]
			var broke := (hold.z - m.p.z) * dz(1 - s) > 0.5
			var x := hold.x * 0.45 + (i - (n - 1) * 0.5) * 7.4
			# a linha espera atrás do ruck e sobe junta quando a bola sai
			var to := Vector3(clampf(x, -HW + 1, HW - 1), 0, hold.z + dz(1 - s) * (1.6 if st == "ruck" else 2.6))
			var top := float(C["run"]) * 1.1
			if own == null or m.dist(hold) > 16.0:
				top = lerpf(2.2, top, smoothstep(0.8, 4.5, m.dist(to)))
			if m == back and not broke:
				to = Vector3(hold.x * 0.8, 0, hold.z + dz(1 - s) * 13.0)
			var rk := near.find(m)
			if os >= 0 and own != null and (rk == 0 or (rk == 1 and m != back) or broke or m.dist(hold) < 4.0):
				var lead := clampf(m.dist(hold) / float(C["sprint"]) * 0.8, 0.0, 1.4)
				to = hold + own.v * lead + Vector3(0, 0, dz(1 - s) * 0.4)
				top = float(C["sprint"]) * _pace(s) * 0.98
			if st == "parada":
				to = Vector3(m.p.x, 0, hold.z + dz(1 - s) * maxf(7.0, (m.p.z - hold.z) * dz(1 - s)))
			to.z = clampf(to.z, -HL - 2, HL + 2)
			m.go(to, maxf(top, 3.0))
			m.face = hold


func _quality(_m: Mover) -> float:
	return 0.0


# ------------------------------------------------------------------ câmera, placar e robô

func _cams() -> void:
	if st == "conv":
		var s := int(conv["s"])
		var spot: Vector3 = conv["spot"]
		var aim := (goal_of(s) - spot).normalized()
		if float(conv["t"]) > 0.5:
			cam.to(spot - aim * 5.0 + Vector3(0, 3.2, 0), goal_of(s) + Vector3(0, 4.2, 0), 36, 4.0)
		else:
			cam.to(spot - aim * 6.4 + Vector3(0, 2.3, 0) + aim.cross(Vector3.UP) * 1.0, goal_of(s) + Vector3(0, 3.2, 0), 42, 5.0)
		return
	if st == "try":
		var w := last.p
		cam.to(w + Vector3(3.6, 1.5, 5.0), w + Vector3(0, 1.2, -1.0), 42, 3.6)
		return
	super._cams()


func _hud(h: Hud) -> void:
	super._hud(h)
	if phase != "play":
		return
	if st == "ruck":
		var k := clampf(float(ruck["k"]) if int(ruck["s"]) == 0 else 1.0 - float(ruck["k"]), 0.0, 1.0)
		h.bar(Rect2(h.W * 0.5 - 140, h.H * 0.70, 280, 18), k, Hud.TEAL if k > 0.5 else Hud.CORAL)
		h.hint("RUCK  ·  aperte {a} depressa", h.H * 0.70 - 40, 28)
	elif st == "conv" and int(conv["s"]) == 0 and float(conv["t"]) < 0.0:
		var c := Vector2(h.W * 0.5, h.H * 0.80)
		h.rect(Rect2(c.x - 220, c.y - 9, 440, 18), Color(Hud.NAVY, 0.8), 9)
		h.rect(Rect2(c.x - 78, c.y - 9, 156, 18), Hud.TEAL, 9)
		h.draw_circle(c + Vector2(float(conv["a"]) * 214.0, 0), 15, Hud.GOLD, true, -1, true)
		h.hint("CONVERSÃO  ·  {a} no meio da barra", h.H * 0.80 - 46, 28)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bq["t"] = float(_bq.get("t", 0.0)) - dt
	if st == "ruck":
		Ctl.bot_btn["a"] = int(st_t * 10.0) % 2 == 0
		return
	if st == "conv":
		Ctl.bot_btn["a"] = st_t > 1.0 and absf(float(conv["a"])) < 0.3
		return
	if st != "jogo" or ctl == null:
		return
	var m := ctl
	if own != m:
		super._bot(dt)
		return
	_run_line(m)
	var d := (m.goal - m.p).normalized()
	Ctl.bot_dir = Vector2(d.x, -d.z)
	Ctl.bot_btn["r"] = stam > 0.2
	if float(_bq["t"]) <= 0.0:
		_bq["t"] = 0.3
		var j := _joga(m)
		if j[0] != null:
			Ctl.bot_dir = Vector2(signf((j[0] as Mover).p.x - m.p.x), 0)
			Ctl.bot_btn["a"] = true
		elif bool(j[1]):
			Ctl.bot_btn["b"] = true
