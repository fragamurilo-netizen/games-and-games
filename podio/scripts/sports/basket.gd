class_name Basket
extends TeamSport
## Basquete 5x5 e 3x3. No 3x3 os dois times atacam a mesma cesta e quem recupera a bola precisa sair do arco.
## O arremesso é no tempo: segure {x} e solte na faixa verde. Perto da cesta vira bandeja ou enterrada.

const RULES := {
	"basquete": {"n": 5, "HL": 14.0, "HW": 7.5, "gw": 0.23, "gh": 3.05, "gd": 1.0, "bola": "basquete", "modo": "mao", "run": 5.0, "sprint": 7.0, "passe": 13.5, "chute": 9.0,
		"alcance": 8.2, "area": 0.0, "min": 40, "gk": 0.0, "R": 0.12, "corpo": "alto", "kit": "basquete", "defesa": 0.88, "craque": 1, "roubo": 0.22, "cam": [6.4, 10.0, 38.0]},
	"3x3": {"n": 3, "HL": 11.0, "HW": 7.5, "gw": 0.23, "gh": 3.05, "gd": 1.0, "bola": "basquete", "modo": "mao", "run": 5.0, "sprint": 7.0, "passe": 13.5, "chute": 9.0,
		"alcance": 8.2, "area": 0.0, "min": 10, "gk": 0.0, "R": 0.12, "corpo": "alto", "kit": "basquete", "defesa": 0.92, "craque": 0, "roubo": 0.22, "cam": [5.2, 8.5, 38.0]},
}
const FORMS := {
	"basquete": [[Vector2(0.0, 0.66), Vector2(-0.62, 0.72), Vector2(0.62, 0.72), Vector2(-0.90, 0.90), Vector2(0.34, 0.90)],
		[Vector2(0.0, 0.26), Vector2(-0.48, 0.20), Vector2(0.48, 0.20), Vector2(-0.30, 0.12), Vector2(0.22, 0.12)]],
	"3x3": [[Vector2(0.0, 0.18), Vector2(-0.74, 0.50), Vector2(0.70, 0.58)], [Vector2(0.0, 0.46), Vector2(-0.40, 0.62), Vector2(0.40, 0.66)]],
}
const RIM := 3.05
const LAY := [
	[0.0, {"hip": Vector3(0, 0.80, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.16, 1.10, 0.36), "hr": Vector3(-0.14, 1.12, 0.36), "fl": Vector3(0.14, 0.085, 0.24), "fr": Vector3(-0.14, 0.085, -0.22)}],
	[0.22, {"hip": Vector3(0, 0.98, 0.04), "spine": Vector3(-4, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.22, 1.60, 0.36), "hr": Vector3(-0.12, 1.86, 0.30), "fl": Vector3(0.12, 0.06, -0.10), "fr": Vector3(-0.13, 0.52, 0.34), "frp": Vector3(-0.1, 0.4, 1)}],
	[0.38, {"hip": Vector3(0, 1.0, 0.04), "spine": Vector3(-2, -10, 0), "head": Vector3(-28, 0, 0), "hl": Vector3(0.40, 1.30, 0.30), "hr": Vector3(-0.10, 2.32, 0.34), "fl": Vector3(0.12, 0.05, -0.14), "fr": Vector3(-0.13, 0.46, 0.30), "frp": Vector3(-0.1, 0.4, 1)}],
	[0.85, {"hip": Vector3(0, 0.82, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.36, 0.98, 0.26), "hr": Vector3(-0.34, 1.10, 0.36), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, 0.0)}],
]
const DUNK := [
	[0.0, {"hip": Vector3(0, 0.76, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.16, 1.00, 0.34), "hr": Vector3(-0.16, 1.00, 0.34), "fl": Vector3(0.14, 0.085, 0.20), "fr": Vector3(-0.14, 0.085, -0.20)}],
	[0.24, {"hip": Vector3(0, 1.0, 0), "spine": Vector3(-16, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.10, 2.10, -0.06), "hr": Vector3(-0.10, 2.10, -0.06), "fl": Vector3(0.18, 0.40, -0.44), "fr": Vector3(-0.18, 0.46, -0.40)}],
	[0.40, {"hip": Vector3(0, 0.98, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.10, 2.10, 0.46), "hr": Vector3(-0.10, 2.10, 0.46), "fl": Vector3(0.20, 0.30, 0.16), "fr": Vector3(-0.20, 0.34, 0.20)}],
	[0.62, {"hip": Vector3(0, 0.96, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.14, 1.90, 0.52), "hr": Vector3(-0.14, 1.90, 0.52), "fl": Vector3(0.20, 0.22, 0.10), "fr": Vector3(-0.20, 0.22, 0.14)}],
	[1.0, {"hip": Vector3(0, 0.74, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.40, 1.0, 0.30), "hr": Vector3(-0.40, 1.0, 0.30), "fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.085, 0.0)}],
]

var half := false                  # 3x3, meia quadra
var clear_need := false            # quem recuperou ainda não saiu do arco
var nets: Array = []
var net_k := 0.0
var lay := false
var hoops: Array = []              # [nó, lado]


func _rules() -> void:
	half = kind == "3x3"
	C = RULES[kind]
	F = FORMS[kind][0]
	D = FORMS[kind][1]
	has_gk = false
	charge_rate = 1.0 / 0.92
	stand_shot = true
	drib = 0.55
	zone = Vector2(0.64, 0.80)
	gold_txt = "PRORROGAÇÃO"
	hint_on = "{dir} corre  ·  {a} passe  {x} segure e solte no verde  {y} por cima  {b} drible  {r} arranca"
	hint_off = "{dir} corre  ·  {a} rouba  {x} toco  {b} troca de jogador  {r} arranca"


func W(s: int, q: Vector2) -> Vector3:
	if half:
		return Vector3(q.x * HW, 0, _z3(q))
	return super.W(s, q)


## No 3x3 a quadra inteira fica entre z = -HL (fundo) e z = 0.
func _z3(q: Vector2) -> float:
	return -q.y * HL


func prog(s: int, p: Vector3) -> float:
	return clampf(-p.z / HL, 0.0, 1.0) if half else super.prog(s, p)


func dz(s: int) -> float:
	return -1.0 if half else super.dz(s)


func goal_of(s: int) -> Vector3:
	return Vector3(0, 0, dz(s) * (HL - 1.575))


func arc(p: Vector3, s: int) -> float:
	return Vector2(p.x, p.z - goal_of(s).z).length()


# ------------------------------------------------------------------ quadra

func _venue() -> void:
	if half:
		Stage.sky(self, "dia", 35.0)
		Stage.ground(self, "asfalto", Vector2(300, 300), Vector3(0, -0.05, 0))
		Stage.ground(self, "lona", Vector2(HW * 2 + 6, HL + 6), Vector3(0, 0, -HL / 2), {"col": Color("#e0603a"), "col2": Color("#d85a36")})
		Stage.ground(self, "lona", Vector2(HW * 2, HL), Vector3(0, 0.004, -HL / 2), {"col": Color("#2a4fa8"), "col2": Color("#274a9e")})
		var x := HW + 3.4
		Stage.stand(self, Vector3(x + 1, 0, -HL - 3.6), Vector3(-x - 1, 0, -HL - 3.6), 14, {"seed": 4})
		Stage.stand(self, Vector3(-x, 0, -HL - 3), Vector3(-x, 0, 8), 11, {"seed": 5})
		Stage.stand(self, Vector3(x, 0, 8), Vector3(x, 0, -HL - 3), 11, {"seed": 6})
		Stage.boards(self, Vector3(-x, 0, -HL - 3.5), Vector3(x, 0, -HL - 3.5), 0.9, 0)
		Stage.boards(self, Vector3(-x + 0.1, 0, 8), Vector3(-x + 0.1, 0, -HL - 3), 0.9, 1)
		Stage.boards(self, Vector3(x - 0.1, 0, -HL - 3), Vector3(x - 0.1, 0, 8), 0.9, 2)
		Stage.skyline(self, Vector3(0, 0, -190), 420)
	else:
		Stage.sky(self, "interno", 40.0)
		Stage.arena(self, HW + 4.0, HL + 4.0, 16, {"seat": Color("#7a3fd0"), "seat2": Color("#ff5a4e")})
		Stage.ground(self, "lona", Vector2(HW * 2 + 8, HL * 2 + 8), Vector3.ZERO, {"col": Color("#1c2c6a"), "col2": Color("#1b2a65")})
		Stage.ground(self, "madeira", Vector2(HW * 2, HL * 2), Vector3(0, 0.004, 0))
	var it: Array = [["r", -HW, -HL, HW, 0.0 if half else HL]]
	for s: float in ([-1.0] if half else [-1.0, 1.0]):
		var hz := s * (HL - 1.575)
		var a := 0.0 if s < 0 else 180.0
		it.append(["r", -2.45, s * HL, 2.45, s * (HL - 5.8)])
		it.append(["c", 0.0, s * (HL - 5.8), 1.8, 0.0, 360.0])
		it.append(["c", 0.0, hz, 6.75, 12.0 + a, 168.0 + a])
		for sx: float in [-6.6, 6.6]:
			it.append(["l", sx, s * HL, sx, s * (HL - 2.98)])
		it.append(["c", 0.0, hz, 1.25, a, 180.0 + a])
		Stage.patch(self, "lona", PackedVector2Array([Vector2(-2.45, minf(s * HL, s * (HL - 5.8))), Vector2(2.45, minf(s * HL, s * (HL - 5.8))), Vector2(2.45, maxf(s * HL, s * (HL - 5.8))), Vector2(-2.45, maxf(s * HL, s * (HL - 5.8)))]), 0.008,
			{"col": Color("#d84a3a") if half else Color("#2a3f9a"), "col2": Color("#cf4637") if half else Color("#273b91")})
		_hoop(s)
	if not half:
		it.append(["l", -HW, 0.0, HW, 0.0])
		it.append(["c", 0.0, 0.0, 1.8, 0.0, 360.0])
	Stage.lines(self, it, 0.05, Color.WHITE, 0.014)


func _hoop(s: float) -> void:
	var b := Build.new()
	var bz := s * (HL - 1.2)
	var hz := s * (HL - 1.575)
	b.color(Color("#1b2550"), 0.5)
	b.box(Vector3(0, 0.45, s * (HL + 1.9)), Vector3(1.1, 0.9, 1.7))
	b.cyl(Vector3(0, 0.6, s * (HL + 1.4)), Vector3(0, 3.3, s * (HL + 0.5)), 0.11, 10)
	b.cyl(Vector3(0, 3.3, s * (HL + 0.5)), Vector3(0, 3.35, bz + s * 0.06), 0.09, 10)
	b.color(Color("#f4f6fa"), 0.4)
	for q: Array in [[-0.9, 2.9, 0.9, 2.9], [-0.9, 3.95, 0.9, 3.95], [-0.9, 2.9, -0.9, 3.95], [0.9, 2.9, 0.9, 3.95], [-0.295, 3.05, 0.295, 3.05], [-0.295, 3.5, 0.295, 3.5], [-0.295, 3.05, -0.295, 3.5], [0.295, 3.05, 0.295, 3.5]]:
		b.cyl(Vector3(q[0], q[1], bz), Vector3(q[2], q[3], bz), 0.028, 6)
	b.color(Color("#ff5a1e"), 0.35)
	b.ring(Vector3(0, RIM, hz), 0.235, 0.014, Vector3.UP, 28, 8)
	b.box(Vector3(0, RIM - 0.02, s * (HL - 1.27)), Vector3(0.14, 0.05, 0.16))
	var hn := Node3D.new()
	add_child(hn)
	hoops.append([hn, s])
	hn.add_child(b.node())
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 1.05, 0.03)
	g.mesh = bm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.82, 0.92, 1.0, 0.24)
	m.roughness = 0.05
	g.material_override = m
	g.position = Vector3(0, 3.425, bz)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hn.add_child(g)
	var n := Build.new()
	n.color(Color("#fafafa"), 0.8)
	for i in 12:
		for dirx: float in [1.0, -1.0]:
			var pp: Array = []
			for j in 5:
				var a := TAU * (i + dirx * j * 0.5) / 12.0
				var r := lerpf(0.235, 0.135, smoothstep(0.0, 1.0, j / 4.0))
				pp.append(Vector3(cos(a) * r, -j * 0.105, sin(a) * r))
			n.tube(pp, 0.0045, 4)
	var nd := n.node(null, false)
	nd.position = Vector3(0, RIM, hz)
	hn.add_child(nd)
	nets.append(nd)


# ------------------------------------------------------------------ regras

func _kickoff(s: int) -> void:
	super._kickoff(s)
	if half:
		for m: Mover in all:
			var i: int = m.data["i"]
			var q: Vector2 = F[i] if m.data["s"] == s else D[i]
			m.p = Vector3(q.x * HW, 0, _z3(q))
			m.go(m.p)
			m.yaw = PI if m.data["s"] == s else 0.0
		var tk: Mover = M[s][0]
		tk.p = Vector3(0, 0, -1.4)
		tk.go(tk.p)
		bp = Vector3(0, 1.0, -1.6)
		kick = {"s": s, "pos": tk.p, "m": tk, "tipo": "saida"}
		clear_need = false


func gain(m: Mover) -> void:
	var other: bool = last == null or last.data["s"] != m.data["s"]
	super.gain(m)
	lay = false
	if half and other and st == "jogo":
		clear_need = arc(m.p, 0) < 6.9


func _tick(dt: float) -> void:
	super._tick(dt)
	net_k = move_toward(net_k, 0.0, dt * 1.8)
	for h: Array in hoops:
		(h[0] as Node3D).visible = not (float(h[1]) > 0.0 and cam.position.z > HL - 3.5)
	for i in nets.size():
		var n: Node3D = nets[i]
		var k := net_k if i == int(shot.get("cesta", 0)) else 0.0
		n.scale = Vector3(1.0 - 0.18 * k, 1.0 + 0.22 * sin(k * 9.0) * k, 1.0 - 0.18 * k)
		n.rotation = Vector3(sin(k * 14.0) * 0.22, 0, cos(k * 11.0) * 0.12) * k
	if st == "cesta" and st_t > 1.0:
		var s := int(shot["s"])
		_restart(1 - s, Vector3(1.1, 0, goal_of(s).z - signf(goal_of(s).z) * (2.2 if half else -1.4)), "fundo")
		clear_need = half
	if half and clear_need and own != null and arc(own.p, 0) > 6.95:
		clear_need = false
	# relógio de posse
	if st == "jogo" and own != null and shot.is_empty() and pend.is_empty() and charge < 0.0:
		if float(poss[own.data["s"]]) > (12.0 if half else 15.0):
			hud.pop("ESTOUROU O TEMPO", Hud.CORAL if own.data["s"] == 0 else Hud.TEAL)
			Sfx.play("apito")
			poss = [0.0, 0.0]
			_restart(1 - int(own.data["s"]), Vector3(HW, 0, own.p.z), "lateral")


func _restart(s: int, pos: Vector3, tipo: String) -> void:
	super._restart(s, pos, tipo)
	if half:
		bp.z = minf(bp.z, -0.6)
		(kick["pos"] as Vector3).z = bp.z
		kick["pos"] = Vector3(bp.x, 0, bp.z)
		clear_need = true


func _carry_limits() -> void:
	own.p.x = clampf(own.p.x, -HW + 0.15, HW - 0.15)
	own.p.z = clampf(own.p.z, -HL + 0.15, -0.2 if half else HL - 0.15)


func _in_net() -> void:
	pass


func _catchable() -> bool:
	return shot.is_empty()


## Bola no ar: toco, aro, cesta e saída de quadra.
func _end_line(_from: Vector3) -> bool:
	if not shot.is_empty():
		var s := int(shot["s"])
		var u := float(shot["t"])
		if u < 0.22 and not shot.get("visto", false):
			for m: Mover in M[1 - s]:
				if float(m.data["blk"]) > 0.0 and m.y > 0.12 and m.dist(bp) < 1.15:
					shot["visto"] = true
					if rng.randf() < (0.62 if m == ctl else 0.22) * (0.7 + 0.5 * skill(m)):
						last = m
						lock = 0.2
						bv = Vector3(rng.randfn(0, 2.5), 1.5, -bv.z * 0.6 + rng.randfn(0, 1.5))
						shot = {}
						path_t = 0.0
						Sfx.play("quique", 1.0)
						cam.shake = maxf(cam.shake, 0.25)
						hype = 0.95
						hud.pop("TOCO!", Hud.TEAL if m.data["s"] == 0 else Hud.CORAL)
						return true
		if u >= float(shot["T"]):
			if shot["certo"]:
				_basket(s)
			else:
				Sfx.play("trave", 0.55)
				bp = shot["to"]
				var o := bp - goal_of(s)
				o.y = 0.0
				bv = o.normalized() * rng.randf_range(1.2, 3.2) + Vector3(rng.randfn(0, 0.7), rng.randf_range(1.8, 3.4), -dz(s) * rng.randf_range(0.3, 1.6))
				shot = {}
				path_t = 0.0
				if s == 0:
					Sfx.aww(0.4)
			return true
		return true if u < float(shot["T"]) else false
	if bp.z < -HL - 0.3 or bp.z > (0.5 if half else HL + 0.3):
		_restart(1 - int(last.data["s"]) if last != null else 0, bp, "lateral")
		return true
	return false


func _basket(s: int) -> void:
	var n := int(shot["pts"])
	pts[s] += n
	st = "cesta"
	st_t = 0.0
	net_k = 1.0
	shot["cesta"] = 0 if s == 0 or half else 1
	pend = {}
	rcv = null
	bp = goal_of(s) + Vector3.UP * (RIM - 0.1)
	bv = Vector3(0, -2.2, 0)
	note("cesta %d de %d (%d a %d)" % [s, n, pts[0], pts[1]])
	Sfx.play("rede")
	var big: bool = shot.get("enterrada", false)
	hud.pop("ENTERRADA!" if big else "+%d" % n, Hud.GOLD if s == 0 else Hud.CORAL, Vector2(-1, -1), 1.3 if big else 1.0)
	if s == 0:
		cheer(0.95 if big or n == 3 else 0.6)
	else:
		hype = maxf(hype, 0.55)
	if half and pts[s] >= 21:
		_end()
	elif pts[0] != pts[1] and (golden or tm >= T_all):
		after(1.0, func() -> void:
			if st in ["cesta", "parada"]:
				_end())


# ------------------------------------------------------------------ arremesso

func _worth(m: Mover) -> int:
	var far := arc(m.p, m.data["s"]) > 6.75
	return (2 if far else 1) if half else (3 if far else 2)


func _charge_begin(m: Mover) -> void:
	if half and clear_need:
		charge = -1.0
		hud.pop("SAIA DO ARCO", Hud.WHITE)
		return
	if m.dist(goal_of(0)) < 3.0:
		charge = -1.0
		_layup(m, Ctl.held("r"))
		return
	_jumper(m)


func _jumper(m: Mover) -> void:
	var g := goal_of(m.data["s"])
	m.face = g
	m.yaw = atan2(g.x - m.p.x, g.z - m.p.z)
	m.go(m.p)
	m.clip("arremesso_basquete", {"from": 0.36, "speed": 1.05, "blend": 0.12, "loop": false}, 1.25)
	m.leap(0.26, 0.62)
	_contest(m)


## Quem marca de perto pula para o toco.
func _contest(m: Mover) -> void:
	for o: Mover in M[1 - int(m.data["s"])]:
		if o != ctl and o.dist(m.p) < 1.7 and not o.air() and rng.randf() < 0.35 + 0.4 * skill(o):
			after(rng.randf_range(0.18, 0.42), func() -> void: _jump_block(o))
			return


func _jump_block(o: Mover) -> void:
	if o.air() or own == o:
		return
	o.leap(0.48, 0.24)
	o.act(Plays.BLOCK, 0.0, -1.0, null, 0.35, 1.2)
	o.data["blk"] = 0.55


func _defend(m: Mover, alt: bool) -> void:
	if alt:
		m.data["cool"] = 0.9
		_jump_block(m)
	else:
		_tackle(m)


func _shoot(m: Mover, _aim: float, pw: float, _head := false) -> void:
	if half and clear_need:
		return
	var s: int = m.data["s"]
	if m.dist(goal_of(s)) < (3.0 if m == ctl else 2.7):
		_layup(m, rng.randf() < 0.5)
		return
	var wait := 0.0
	var e := 0.0
	if m == ctl:
		e = absf(pw - 0.72)
		wait = maxf(0.0, 0.55 - pw * 0.92)
	else:
		_jumper(m)
		wait = 0.62
		e = absf(rng.randfn(0, 0.075 * (1.45 - skill(m))))
	pend = {"m": m, "t": wait, "f": func() -> void:
		var d := arc(m.p, s)
		var base := lerpf(0.70, 0.50, smoothstep(3.0, 7.0, d)) - 0.10 * maxf(0.0, d - 7.4)
		base *= 0.80 + 0.40 * skill(m)
		base -= 0.18 * _pressure(m)
		var good := byd(0.075, 0.055, 0.04) if m == ctl else 0.045
		if e < good:
			base = maxf(base + 0.26, 0.62)
			if m == ctl:
				hud.pop("NO TEMPO!", Hud.TEAL)
		elif e > 0.13:
			base -= 0.34
			if m == ctl:
				hud.pop("CEDO" if pw < 0.72 else "TARDE", Hud.WHITE)
		_launch(m, clampf(base, 0.03, 0.95), 0.52 + d * 0.078)}


func _layup(m: Mover, run: bool) -> void:
	var s: int = m.data["s"]
	var g := goal_of(s)
	var dir := g - m.p
	dir.y = 0.0
	var dunk: bool = run and str(ev["sexo"]) == "m" and m.dist(g) < 2.9 and m.v.length() > 2.4 and skill(m) > 0.45
	m.face = g
	m.yaw = atan2(dir.x, dir.z)
	var stop := g - dir.normalized() * (0.55 if dunk else 0.75)
	var tt := 0.40 if dunk else 0.38
	m.v = (stop - m.p) / tt * 0.95
	m.go(stop, 6.0)
	m.act(DUNK if dunk else LAY, 0.0, -1.0)
	m.leap(0.92 if dunk else 0.50, tt)
	lay = true
	_contest(m)
	pend = {"m": m, "t": tt, "f": func() -> void:
		var p := (0.95 if dunk else 0.88) - (0.18 if dunk else 0.26) * _pressure(m) + 0.10 * (skill(m) - 0.6)
		_launch(m, p, 0.10 if dunk else 0.42, dunk)}


func _launch(m: Mover, p: float, T: float, dunk := false) -> void:
	var s: int = m.data["s"]
	var n := _worth(m)
	var ok := rng.randf() < p
	var to := goal_of(s) + Vector3.UP * RIM
	if not ok:
		var a := rng.randf() * TAU
		to += Vector3(cos(a), 0.12, sin(a)) * 0.27
		to.y = RIM + 0.10
	var from := bp
	bv = _launch_v(from, to, T)
	_let_go(m)
	rcv = null
	shot = {"s": s, "T": T, "t": 0.0, "to": to, "certo": ok, "pts": n, "enterrada": dunk and ok}
	stats["chutes"][s] += 1
	note("arremesso %d de %.1f m (%.0f%%)" % [s, arc(m.p, s), p * 100])
	Sfx.play("vento_passa", 0.4)


func _quality(m: Mover) -> float:
	if half and clear_need:
		return 0.0
	var s: int = m.data["s"]
	var d := arc(m.p, s)
	if d > 8.3 or absf(goal_of(s).z) < absf(m.p.z) - 0.6:
		return 0.0
	var pr := _pressure(m)
	var q := 0.0
	if d < 2.7:
		q = 0.9
	elif d < 6.2:
		q = 0.26 * (1.0 - pr * 0.6)
	elif d > 6.8 and d < 7.7:
		q = 0.40 * (1.0 - pr * 0.75)
	if m != ctl:
		q *= byd(1.0, 1.35, 1.6) if s == 1 else 1.2
	return clampf(q + smoothstep(3.2, 7.0, float(poss[s])) * 0.6, 0.0, 1.0)


## No 3x3 quem recupera a bola primeiro sai do arco.
func _ai_owner(dt: float) -> void:
	if half and clear_need and own != null and own != ctl and pend.is_empty():
		own.go(Vector3(own.p.x * 0.8, 0, -1.6), float(C["sprint"]))
		return
	super._ai_owner(dt)


func _ai_shape(dt: float) -> void:
	super._ai_shape(dt)
	if half:
		for m: Mover in all:
			m.goal.z = minf(m.goal.z, -0.4)


func _bot_charge() -> float:
	return clampf(0.72 + rng.randfn(0, 0.07), 0.4, 0.98)


func _bot(dt: float) -> void:
	super._bot(dt)
	if half and clear_need and own == ctl and own != null and st == "jogo":
		Ctl.bot_btn = {}
		Ctl.bot_dir = Vector2(0, -1)


# ------------------------------------------------------------------ câmera e placar

func _cams() -> void:
	if not half:
		if st == "cesta":
			var g := goal_of(int(shot["s"]))
			cam.to(Vector3(g.x + 4.4, 2.6, g.z + 6.4), g + Vector3(0, 2.3, 0), 40, 3.0)
			return
		super._cams()
		return
	var f := own.p if own != null else bp
	var c: Array = C["cam"]
	cam.to(Vector3(f.x * 0.45, float(c[0]), maxf(f.z, -6.0) * 0.5 + 6.4), Vector3(f.x * 0.55, 1.0, f.z * 0.5 - 4.4), float(c[2]), 2.6)


func _hud(h: Hud) -> void:
	super._hud(h)
	if phase == "play" and st == "jogo" and own != null:
		var lim := 12.0 if half else 15.0
		var r := clampf(1.0 - float(poss[own.data["s"]]) / lim, 0.0, 1.0) * (12.0 if half else 24.0)
		h.text(Vector2(h.W * 0.5, 132), "Posse %d" % ceili(r), 24, Hud.CORAL if r < 5.0 else Hud.WHITE, "texto_forte", 0, 5)
		if half and clear_need and own.data["s"] == 0:
			h.text(Vector2(h.W * 0.5, h.H * 0.26), "Leve a bola para fora do arco", 30, Hud.GOLD, "texto_forte", 0, 6)
