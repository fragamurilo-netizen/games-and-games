class_name FlagFootball
extends TeamSport
## Flag football 5x5. Quatro descidas para passar do meio e mais quatro para o touchdown.
## No ataque cada recebedor tem um botão. Na defesa é puxar a fita do cinto de quem está com a bola.

const RULES := {"n": 5, "HL": 22.9, "HW": 11.4, "gw": 1.0, "gh": 1.0, "gd": 1.0, "bola": "flag", "modo": "braco", "run": 5.2, "sprint": 7.4, "passe": 17.0, "chute": 20.0,
	"alcance": 0.0, "area": 0.0, "min": 40, "gk": 0.0, "R": 0.10, "corpo": "equipe", "kit": "futebol", "defesa": 0.0, "craque": 0, "roubo": 1.0, "cam": [6.6, 10.5, 40.0]}
const EZ := 9.1                    # zona final
## Rotas: pontos (x para fora, avanço em metros) a partir do alinhamento.
const ROUTES := {
	"reta": [Vector2(0.3, 24)], "slant": [Vector2(0, 3), Vector2(-9, 12)], "fora": [Vector2(0, 7), Vector2(6, 7.6)], "dentro": [Vector2(0, 8), Vector2(-11, 8.5)],
	"post": [Vector2(0, 9), Vector2(-6, 22)], "corner": [Vector2(-1, 8), Vector2(5, 17)], "volta": [Vector2(0, 8.5), Vector2(0.4, 6.4)], "curta": [Vector2(3.5, 1.5), Vector2(7, 3)],
}
const PLAYS := [["curta", "slant", "fora", "reta"], ["volta", "post", "corner", "slant"], ["dentro", "volta", "volta", "post"], ["curta", "corner", "slant", "fora"], ["slant", "reta", "dentro", "corner"]]
const BTN := ["", "b", "x", "a", "y"]

var off := 0                       # quem ataca
var los := 0.0                     # avanço (-HL no próprio gol, HL no do outro)
var down := 1
var half_ok := false               # já passou do meio
var conv := false
var play_n: Array = []
var wp: Array = [0, 0, 0, 0, 0]
var snap_t := 0.0
var thrown := false
var ribbons := {}
var said := ""


func _rules() -> void:
	C = RULES
	F = [Vector2(0, 0.3), Vector2(0, 0.35), Vector2(-0.8, 0.35), Vector2(0.45, 0.35), Vector2(0.85, 0.35)]
	D = []
	has_gk = false
	gold_txt = "PRORROGAÇÃO"
	hint_on = "{dir} corre  ·  {b} finta  {r} arranca"
	hint_off = "{dir} corre  ·  {a} puxa a fita  {x} salta na bola  {b} troca de jogador  {r} arranca"


func _venue() -> void:
	Stage.sky(self, "dia", 35.0)
	Stage.ground(self, "mato", Vector2(700, 700), Vector3(0, -0.06, 0))
	Stage.ground(self, "grama", Vector2(HW * 2 + 12, (HL + EZ) * 2 + 10), Vector3.ZERO)
	var sx := HW + 6.5
	var sz := HL + EZ + 5.5
	Stage.stand(self, Vector3(sx, 0, -sz), Vector3(-sx, 0, -sz), 16, {"seed": 4})
	Stage.stand(self, Vector3(-sx, 0, -sz), Vector3(-sx, 0, sz), 15, {"seed": 5})
	Stage.stand(self, Vector3(sx, 0, sz), Vector3(sx, 0, -sz), 15, {"seed": 6})
	Stage.boards(self, Vector3(-sx, 0, -sz + 0.1), Vector3(sx, 0, -sz + 0.1), 1.0, 1)
	Stage.boards(self, Vector3(-sx + 0.1, 0, sz), Vector3(-sx + 0.1, 0, -sz), 1.0, 2)
	Stage.boards(self, Vector3(sx - 0.1, 0, -sz), Vector3(sx - 0.1, 0, sz), 1.0, 3)
	Stage.hills(self)
	Stage.skyline(self, Vector3(-120, 0, -330), 420)
	ArchOut.field_lights(self, sx, sz, 46.0, 15)
	for s: float in [-1.0, 1.0]:
		var z0 := minf(s * HL, s * (HL + EZ))
		var z1 := maxf(s * HL, s * (HL + EZ))
		Stage.patch(self, "grama", PackedVector2Array([Vector2(-HW, z0), Vector2(HW, z0), Vector2(HW, z1), Vector2(-HW, z1)]), 0.006, {"col": Color("#5a35c0") if s < 0 else Color("#1a9f90"), "col2": Color("#5532b6") if s < 0 else Color("#189688"), "corte": 2})
		Stage.label(self, "JOGOS 2028" if s < 0 else "PODIUM", Vector3(0, 0.04, s * (HL + EZ * 0.5)), 3.4, Color(1, 1, 1, 0.92), Vector3(-90, 0 if s < 0 else 180, 0))
	var it: Array = [["r", -HW, -HL - EZ, HW, HL + EZ], ["l", -HW, -HL, HW, -HL], ["l", -HW, HL, HW, HL], ["l", -HW, 0.0, HW, 0.0]]
	for i in range(-4, 5):
		if i != 0:
			it.append(["l", -HW, i * 4.57, HW, i * 4.57])
	for i in range(-24, 25):
		for x: float in [-HW, -3.0, 3.0, HW]:
			it.append(["l", x - 0.3, i * 0.914, x + 0.3, i * 0.914])
	Stage.lines(self, it, 0.09, Color.WHITE, 0.014)
	var b := Build.new()
	b.color(Color("#ff7a2a"), 0.6)
	for x: float in [-HW, HW]:
		for z: float in [-HL - EZ, -HL, HL, HL + EZ]:
			b.box(Vector3(x, 0.23, z), Vector3(0.1, 0.46, 0.1))
	add_child(b.node())


func _movers() -> void:
	super._movers()
	ribbons.clear()
	for m: Mover in all:
		var b := Build.new()
		var c := Color("#ffd23d") if m.data["s"] == 0 else Color("#ff5a4e")
		b.color(Color("#1b2030"), 0.6)
		b.tube([Vector3(0.165, 0.03, 0), Vector3(0.11, 0.03, 0.12), Vector3(-0.11, 0.03, 0.12), Vector3(-0.165, 0.03, 0), Vector3(-0.11, 0.03, -0.13), Vector3(0.11, 0.03, -0.13), Vector3(0.165, 0.03, 0)], 0.016, 5)
		b.color(c, 0.7)
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(0.20 * sx, -0.16, 0.01), Vector3(0.012, 0.38, 0.05), Basis(Vector3.BACK, 0.10 * sx))
		var n := b.node()
		m.a.attach(0, n)
		ribbons[m] = n


# ------------------------------------------------------------------ descidas

func adv(s: int, z: float) -> float:
	return z * dz(s)


func _kickoff(s: int) -> void:
	super._kickoff(s)
	_series(s, -HL + 4.6)


func _series(s: int, at: float) -> void:
	off = s
	# no desempate, como no regulamento, cada posse já começa na linha de 10 jardas do adversário:
	# sem isso uma partida empatada podia ficar minutos sem ninguém marcar
	if golden:
		at = maxf(at, HL - 9.2)
	los = clampf(at, -HL + 1.0, HL - 1.0)
	down = 1
	half_ok = los >= 0.0
	conv = false
	_lineup()


func _lineup() -> void:
	st = "armar"
	st_t = 0.0
	own = null
	rcv = null
	shot = {}
	pend = {}
	thrown = false
	snap_t = 0.0
	charge = -1.0
	bv = Vector3.ZERO
	play_n = PLAYS[rng.randi() % PLAYS.size()]
	wp = [0, 0, 0, 0, 0]
	var g := dz(off)
	var spot := Vector3(0, 0.12, g * los)
	_return_ball(bp, spot)
	for m: Mover in all:
		m.release()
		m.stance = "base"
		m.data["stun"] = 0.0
		if ribbons.has(m):
			(ribbons[m] as Node3D).visible = true
		# Quem volta do fundo do campo acelera desde a mudança de descida.
		var line := _spot(m)
		m.go(line, clampf(m.dist(line) / 4.2, float(C["run"]), float(C["sprint"])))
		m.face = bp
	# na defesa começa com quem pressiona o lançador: assim nenhum recebedor fica sem marcação
	ctl = M[0][0]


## Lugar de cada um na formação.
func _spot(m: Mover) -> Vector3:
	var g := dz(off)
	var i: int = m.data["i"]
	var xs := [0.0, 0.0, -HW * 0.76, HW * 0.42, HW * 0.80]
	if m.data["s"] == off:
		return Vector3(xs[i], 0, g * (los - (5.0 if i == 0 else 0.7 if i == 1 else 0.4)))
	var deep := [6.4, 5.0, 4.2, 4.6, 4.2]
	return Vector3((2.0 if i == 0 else xs[i]), 0, g * minf(los + float(deep[i]), HL + EZ - 1.0))


func _tick(dt: float) -> void:
	super._tick(dt)
	match st:
		"armar":
			bv = Vector3.ZERO
			var moving := _returning()
			if not moving:
				bp = Vector3(0, 0.12, dz(off) * los)
			for m: Mover in all:
				m.face = bp
			var there := all.all(func(m: Mover) -> bool: return m.at_goal(0.8))
			if there and not moving and st_t > 1.0 and ((off == 0 and (Ctl.hit("a") or st_t > 7.0)) or (off == 1 and st_t > 1.8)):
				_snap()
		"morta":
			bv = Vector3.ZERO
			if st_t > 1.3:
				_next_down()
		"td":
			bv = Vector3.ZERO
			if st_t > 2.4:
				if golden or tm >= T_all and pts[0] != pts[1]:
					_end()
				else:
					conv = true
					los = HL - 4.6
					_lineup()


func _in_net(_dt := 1.0 / 60.0) -> void:
	pass


func _snap() -> void:
	st = "jogo"
	gain(M[off][0])
	last = own
	safe = 0.6
	snap_t = 0.0
	Sfx.play("vento_passa", 0.4)
	(own as Mover).data["dec"] = rng.randf_range(1.2, 1.9)


func _whistle(txt: String, at: float) -> void:
	if st != "jogo":
		return
	said = txt
	st = "morta"
	st_t = 0.0
	Sfx.play("apito", 0.6)
	rcv = null
	pend = {}
	own = null
	bv = Vector3.ZERO
	var turned: bool = last != null and last.data["s"] != off and txt == "FITA!"
	if conv:
		shot = {"prox": "troca"}
	elif turned:
		shot = {"prox": "roubo", "at": -at}
	else:
		if txt != "INCOMPLETO":
			los = clampf(at, -HL + 0.6, HL - 0.6)
		shot = {"prox": "desce"}
	hud.pop(txt, Hud.WHITE)


func _next_down() -> void:
	var nx: String = shot["prox"]
	shot = {}
	if tm >= T_all:
		if pts[0] != pts[1]:
			_end()
			return
		if not golden:
			golden = true
			hud.say(gold_txt, "Quem marcar vence", Hud.GOLD, 2.0)
	match nx:
		"troca":
			_series(1 - off, -HL + 4.6)
		"roubo":
			_series(1 - off, float(last.data.get("at", -HL + 4.6)))
		_:
			if not half_ok and los >= 0.0:
				half_ok = true
				down = 1
				hud.pop("PRIMEIRA DESCIDA", Hud.GOLD if off == 0 else Hud.WHITE)
			else:
				down += 1
			if down > 4:
				hud.pop("PERDEU A POSSE", Hud.CORAL if off == 0 else Hud.TEAL)
				_series(1 - off, -HL + 4.6)
			else:
				_lineup()


func _live(dt: float) -> void:
	snap_t += dt
	super._live(dt)
	if st != "jogo":
		return
	if own != null and own == M[off][0] and not thrown and snap_t > 7.0 and pend.is_empty():
		_whistle("DEMOROU", los)


## O tempo só acaba com a bola morta.
func _carry_limits() -> void:
	var s: int = own.data["s"]
	var a := adv(s, own.p.z)
	own.data["at"] = clampf(a, -HL + 1.0, HL - 1.0)
	if s == off and own.data["i"] == 0 and not thrown:
		own.p.z = dz(s) * minf(a, los - 0.6)
		own.p.x = clampf(own.p.x, -HW + 0.5, HW - 0.5)
		return
	if absf(own.p.x) > HW + 0.1:
		last = own
		_whistle("FITA!" if s != off else "SAIU", a)
	elif a > HL:
		_touchdown(own)


func _touchdown(m: Mover) -> void:
	var s: int = m.data["s"]
	var n := 1 if conv and s == off else (2 if conv else 6)
	pts[s] += n
	note("touchdown %d +%d (%d a %d)" % [s, n, pts[0], pts[1]])
	last = m
	own = null
	rcv = null
	pend = {}
	shot = {"s": s}
	st_t = 0.0
	hud.say("TOUCHDOWN!" if n == 6 else "CONVERTEU!", "%s · %s" % [str(m.a.info.get("sobrenome", "")), name_of(P() if s == 0 else foe_p())], Hud.GOLD if s == 0 else Hud.CORAL, 2.0)
	if s == 0:
		cheer(1.0)
	else:
		Sfx.aww(0.7)
	m.go(m.p + Vector3(0, 0, dz(s) * 2.0), 3.0)
	m.clip("comemorar_pulo", {"blend": 0.2, "loop": false}, 2.0)
	if conv:
		st = "morta"
		shot = {"prox": "troca", "s": s}
	else:
		st = "td"
		off = s


# ------------------------------------------------------------------ passe e recepção

func _pass_to(m: Mover, r: Mover) -> void:
	if thrown or not pend.is_empty():
		return
	_release(m, r.p, "passe", func() -> void:
		var spd := float(C["passe"])
		var d := m.dist(r.p)
		var to := r.p
		for i in 3:
			to = _future(r, m.dist(to) / spd + 0.10)
		var e := (0.20 + d * 0.030) * (1.4 - 0.8 * skill(m)) * (1.0 + 0.9 * _pressure(m))
		to += Vector3(rng.randfn(0, e), 0, rng.randfn(0, e))
		var from := bp
		var dd := Vector3(to.x - from.x, 0, to.z - from.z)
		var T := maxf(dd.length() / spd, 0.15)
		bv = dd / T + Vector3.UP * ((1.45 - from.y) / T + 4.9 * T)
		_let_go(m)
		thrown = true
		rcv = r
		shot = {}
		if m.data["s"] == 0:
			ctl = r
		Sfx.play("vento_passa", 0.7))


## Onde o recebedor estará daqui a tt segundos, seguindo a rota.
func _future(r: Mover, tt: float) -> Vector3:
	var p := r.p
	var i: int = r.data["i"]
	var w := int(wp[i])
	var left := tt * float(C["sprint"]) * 0.90
	while left > 0.0 and w < _route(i).size():
		var q := _way(r, w)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d > left:
			return p + (q - p).normalized() * left
		left -= d
		p = q
		w += 1
	return p


func _route(i: int) -> Array:
	return ROUTES[play_n[i - 1]] if i > 0 else []


func _way(r: Mover, w: int) -> Vector3:
	var i: int = r.data["i"]
	var s0 := _spot(r)
	var q: Vector2 = _route(i)[w]
	q.y *= 1.0 + 0.23 * side_plan(off)
	var out := signf(s0.x) if absf(s0.x) > 0.5 else 1.0
	return Vector3(clampf(s0.x + q.x * out, -HW + 0.8, HW - 0.8), 0, dz(off) * clampf(los + q.y, -HL, HL + EZ - 1.2))


func _take(m: Mover) -> void:
	if thrown and m.data["s"] == off:
		var ok := 0.97 - 0.42 * _pressure(m) + 0.06 * (skill(m) - 0.6)
		if rng.randf() > ok:
			lock = 1.0
			last = m
			rcv = null
			bv = Vector3(rng.randfn(0, 1.5), 1.0, rng.randfn(0, 1.5))
			hud.pop("DEIXOU CAIR", Hud.WHITE)
			return
		if m.data["s"] == 0:
			hud.pop("RECEBEU!", Hud.TEAL)
	elif thrown:
		if rng.randf() < 0.62:
			# espalma
			lock = 1.0
			last = M[off][0]
			rcv = null
			bv = Vector3(rng.randfn(0, 2), 2.0, rng.randfn(0, 2))
			hud.pop("DESVIOU!", Hud.TEAL if m.data["s"] == 0 else Hud.CORAL)
			return
		hud.pop("INTERCEPTOU!", Hud.TEAL if m.data["s"] == 0 else Hud.CORAL)
		cheer(0.8) if m.data["s"] == 0 else Sfx.aww(0.7)
	Sfx.play("quique", 0.3)
	gain(m)
	safe = 0.25


func _end_line(_from: Vector3) -> bool:
	if own == null and (bp.y <= float(C["R"]) + 0.03 or absf(bp.x) > HW + 3.0 or absf(bp.z) > HL + EZ + 2.0):
		last = M[off][0]
		_whistle("INCOMPLETO", los)
		return true
	return false


func _out_side(_p: Vector3, _s: int) -> void:
	pass


# ------------------------------------------------------------------ fitas

func _press(_dt: float) -> void:
	if own == null or safe > 0.0:
		return
	for m: Mover in M[1 - int(own.data["s"])]:
		if own == null:
			return
		if m == ctl or float(m.data["cool"]) > 0.0 or float(m.data["stun"]) > 0.0:
			continue
		if m.dist(own.p) < 1.2:
			_tackle(m)


func _defend(m: Mover, alt: bool) -> void:
	if alt:
		m.data["cool"] = 0.9
		m.leap(0.45, 0.22)
		m.act(Plays.BLOCK, 0.0, -1.0, null, 0.35, 1.2)
		if own == null and thrown and m.dist(bp) < 2.0 and bp.y < 3.0 and rng.randf() < 0.7:
			_take(m)
	else:
		_tackle(m)


func _tackle(m: Mover, _slide := false) -> void:
	m.data["cool"] = 1.0
	m.act(LUNGE, 0.0, -1.0, null, 0.35, 1.2)
	var o := own
	if o == null or o.data["s"] == m.data["s"] or safe > 0.0:
		m.data["stun"] = 0.4
		return
	var ch := 0.80 * (1.0 - smoothstep(0.9, 2.1, m.dist(o.p))) * (0.72 + 0.35 * skill(m))
	if float(o.data["burst"]) > 0.0:
		ch *= 0.30
	ch *= byd(0.75, 0.9, 1.0) if m.data["s"] == 1 else (byd(1.25, 1.12, 1.0) if m == ctl else 0.92)
	if rng.randf() > ch:
		m.data["stun"] = 0.9
		return
	if ribbons.has(o):
		(ribbons[o] as Node3D).visible = false
	last = o
	Ctl.rumble(0.4, 0.2, 0.12)
	_whistle("FITA!", adv(o.data["s"], o.p.z))
	o.go(o.p + o.v * 0.4)


# ------------------------------------------------------------------ inteligência

func _ai_shape(_dt: float) -> void:
	if st != "jogo":
		return
	var g := dz(off)
	var qb: Mover = M[off][0]
	for m: Mover in all:
		var s: int = m.data["s"]
		var i: int = m.data["i"]
		if m == own or m.busy() or (m == ctl and s == 0 and not (off == 0 and own == qb)):
			continue
		if m == ctl and own == qb and m == qb:
			continue
		if float(m.data["stun"]) > 0.0:
			m.go(m.p)
			continue
		if own == null and (rcv == m or (chase[s] == m and m.dist(bp) < 7.0)):
			m.go(chase_p[s] if chase[s] == m else bp, float(C["sprint"]) * _pace(s))
			m.face = bp
			continue
		if s == off and not (own != null and own.data["s"] != off):
			if i == 0:
				m.go(m.p)
				continue
			if own != null and own != qb:
				m.go(own.p + Vector3(signf(m.p.x - own.p.x) * 4.0, 0, g * -1.0), float(C["run"]))
				continue
			var w := int(wp[i])
			if w < _route(i).size():
				var q := _way(m, w)
				m.go(q + (q - m.p).normalized() * 1.0, float(C["sprint"]) * 0.90 * _pace(s))
				if m.dist(q) < 0.9:
					wp[i] = w + 1
			else:
				# rota acabou: procura espaço
				var q := _way(m, _route(i).size() - 1)
				m.go(q + Vector3(sin(t * 1.3 + i * 2.0) * 3.0, 0, cos(t * 0.9 + i) * 1.5), float(C["run"]) * 0.8)
			m.face = qb.p
			continue
		if s == off:
			# interceptou: o ataque vira defesa
			m.go(own.p + own.v * 0.3, float(C["sprint"]) * _pace(s))
			continue
		# defesa: um pressiona, um na sobra, os outros marcam homem a homem
		if own != null and (own != qb or own.data["s"] == s):
			if own.data["s"] == s:
				m.go(own.p + Vector3(signf(m.p.x - own.p.x + 0.01) * 3.0, 0, 0), float(C["run"]))
			else:
				var lead := clampf(m.dist(own.p) / float(C["sprint"]) * 0.75, 0.0, 1.2)
				m.go(own.p + own.v * lead + Vector3(0, 0, g * 0.3), float(C["sprint"]) * _pace(s))
			m.face = own.p
			continue
		if i == 0:
			m.go(qb.p, float(C["sprint"]) * 0.86 * _pace(s))
		else:
			var r: Mover = M[off][i]
			var gap := lerpf(2.1, 1.1, skill(m))
			var to := r.p + r.v * 0.22 + Vector3(0, 0, g * gap)
			m.go(to, float(C["sprint"]) * 0.93 * _pace(s))
			m.face = qb.p


func _gap(m: Mover) -> float:
	var q := _future(m, 0.5)
	var d := 9.0
	for e: Mover in M[1 - off]:
		d = minf(d, minf(e.dist(q), e.dist(m.p) + 0.3))
	return d


func _best() -> Array:
	var bs := -9.0
	var best: Mover = null
	for i in range(1, 5):
		var r: Mover = M[off][i]
		var o := _gap(r)
		var sc := minf(o, 4.0) + clampf((adv(off, _future(r, 0.7).z) - los) * 0.10, -0.5, 1.6)
		if absf(adv(off, r.p.z) - los) < 0.8:
			sc -= 1.0
		if sc > bs:
			bs = sc
			best = r
	return [best, bs]


func _ai_owner(dt: float) -> void:
	if own == null or own == ctl or not pend.is_empty():
		return
	var m := own
	if m == M[off][0] and not thrown:
		m.data["dec"] = float(m.data["dec"]) - dt
		var ru: Mover = M[1 - off][0]
		var away_v := m.p - ru.p
		if away_v.length() < 3.6:
			m.go(m.p + Vector3(signf(away_v.x + 0.01), 0, -dz(off) * 0.4) * 2.0, 4.4)
			m.face = m.p + Vector3(0, 0, dz(off) * 5.0)
		else:
			_bolso(m)
		if float(m.data["dec"]) <= 0.0:
			m.data["dec"] = 0.25
			var b := _best()
			if float(b[1]) > lerpf(3.3, 1.4, smoothstep(1.2, 4.0, snap_t)) or away_v.length() < 1.9:
				_pass_to(m, b[0])
		return
	_run_line(m)
	if _pressure(m) > 0.5 and float(m.data["cool"]) <= 0.0 and rng.randf() < dt * (0.6 + 1.6 * skill(m)):
		m.data["burst"] = 0.4
		m.data["cool"] = 2.0


## Lançador com a bola na mão: dá dois passos para trás depois do centro, arma a base e fica vivo nos pés, varrendo o campo com
## os olhos de um recebedor para o outro. Parado de verdade, ninguém fica.
func _bolso(m: Mover) -> void:
	var g := dz(off)
	var v := Vector3.ZERO
	if snap_t < 0.8:
		v = Vector3(0, 0, -g * 1.0 * (1.0 - smoothstep(0.45, 0.8, snap_t)))
	else:
		var u := snap_t - 0.8
		# mexe os pés no lugar: sair da base de verdade é com o direcional (ou quando o marcador chega)
		v = Vector3(0.62 * sin(u * 3.5), 0, g * 0.28 * sin(u * 2.4))
	m.go(m.p + v * 0.6, maxf(0.4, v.length()))
	var alvo: Mover = M[off][1 + int(snap_t / 0.65) % (M[off].size() - 1)]
	m.face = m.p + (alvo.p - m.p).normalized() * 3.0 + Vector3(0, 0, g * 3.0)
	m.watch = alvo.p + Vector3(0, 1.5, 0)


func _user(dt: float) -> void:
	if own != null and own == ctl and own == M[off][0] and not thrown:
		var d := _wdir()
		if pend.is_empty() and d.length() <= 0.2:
			_bolso(own)
		else:
			if pend.is_empty():
				own.go(own.p + d * 3.0, 4.6)
			own.face = own.p + Vector3(d.x * 1.5, 0, dz(0) * 5.0)
		for i in range(1, 5):
			if Ctl.hit(BTN[i]):
				_pass_to(own, M[0][i])
				return
		return
	super._user(dt)


func _pass(_m: Mover, _r: Mover, _lob := false) -> void:
	pass


func _shoot(_m: Mover, _aim: float, _pw: float, _head := false, _alto := "") -> void:
	pass


func _quality(_m: Mover) -> float:
	return 0.0


# ------------------------------------------------------------------ câmera, placar e robô

func _cams() -> void:
	if st == "td":
		var w := last.p
		last.face = w + Vector3(3.2, 0, 5.4)
		cam.to(w + Vector3(3.2, 1.9, 5.4), w + Vector3(0, 1.75, 0), 42, 3.4)
		return
	if off == 0 and (st == "armar" or (own != null and own == M[0][0])):
		var z := dz(0) * los
		cam.to(Vector3(bp.x * 0.3, 6.2, z + 15.5), Vector3(0, 0.4, z - 7.0), 44, 3.0)
		return
	super._cams()


func _hud(h: Hud) -> void:
	hint_on = "{dir} corre  ·  {b} finta  {r} arranca"
	hint_off = "{dir} corre  ·  {a} puxa a fita  {x} salta na bola  {b} troca de jogador  {r} arranca"
	if off == 0 and st in ["armar", "morta"]:
		hint_off = "{a} começa a jogada  ·  depois aperte o botão do recebedor livre"
	elif off == 0 and own == M[0][0] and not thrown:
		hint_on = "Aperte o botão do recebedor livre  ·  {dir} move no bolso"
	elif st == "armar":
		hint_off = "Prepare a defesa  ·  {a} puxa a fita de quem está com a bola"
	super._hud(h)
	if phase != "play" or not draw_anim:
		return
	var goal_y := "gol" if half_ok else "meio"
	var need := (HL - los if half_ok else -los) / 0.914
	var tx := "Conversão" if conv else "%dª descida  ·  %d jardas para o %s" % [down, maxi(1, roundi(need)), goal_y]
	tx = ("Ataque: " if off == 0 else "Defesa: ") + tx
	var w := h.text_w(tx, 24, "texto_forte") + 50
	h.slab(Rect2(h.W * 0.5 - w * 0.5, 112, w, 38), Color(Hud.NAVY, 0.85), 10)
	h.text(Vector2(h.W * 0.5, 132), tx, 24, Hud.GOLD if off == 0 else Hud.WHITE, "texto_forte")
	if off == 0 and (st == "armar" or (own != null and own == M[0][0] and not thrown)):
		for i in range(1, 5):
			var r: Mover = M[0][i]
			var c := _spt(r.p + Vector3(0, 2.25, 0))
			h.key(c + Vector2(-h.key_w(BTN[i], 34) * 0.5, -30), BTN[i], 34)
	# linha a alcançar
	if st in ["armar", "jogo"] and not half_ok:
		var a := _spt(Vector3(-HW, 0.02, 0))
		var b := _spt(Vector3(HW, 0.02, 0))
		if not cam.is_position_behind(Vector3.ZERO):
			h.draw_line(a, b, Color(Hud.GOLD, 0.8), 3.0, true)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bq["t"] = float(_bq.get("t", 0.0)) - dt
	if st == "armar":
		Ctl.bot_btn["a"] = off == 0 and st_t > 1.4 and int(st_t * 8.0) % 2 == 0
		return
	if st != "jogo" or ctl == null:
		return
	if own == ctl:
		if own == M[off][0] and not thrown:
			if float(_bq["t"]) <= 0.0 and snap_t > 1.0:
				_bq["t"] = 0.25
				var b := _best()
				if float(b[1]) > lerpf(3.3, 1.4, smoothstep(1.2, 4.0, snap_t)) or own.dist((M[1][0] as Mover).p) < 1.9:
					Ctl.bot_btn[BTN[(b[0] as Mover).data["i"]]] = true
			# escapa de quem vem puxar a fita
			var aw: Vector3 = own.p - (M[1][0] as Mover).p
			if aw.length() < 4.0 and Ctl.bot_btn.is_empty():
				Ctl.bot_dir = Vector2(signf(aw.x + 0.01), -0.4)
			return
		_run_line(own)
		var d := (own.goal - own.p).normalized()
		Ctl.bot_dir = Vector2(d.x, -d.z)
		Ctl.bot_btn["r"] = stam > 0.2
		Ctl.bot_btn["b"] = _pressure(own) > 0.6 and int(t * 6.0) % 2 == 0
		return
	super._bot(dt)
