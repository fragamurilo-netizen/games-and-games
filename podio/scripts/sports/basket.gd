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
const RIM_R := 0.235               # raio do aro no centro do tubo
const TUBE := 0.014
## Desvio da mira (m) para cada chance de acerto, medido simulando 1500 arremessos por ponto com esta mesma física.
const AIM := [[1.0, 0.02], [0.9, 0.06], [0.79, 0.09], [0.65, 0.12], [0.48, 0.16], [0.36, 0.20], [0.25, 0.26], [0.19, 0.34], [0.12, 0.45], [0.03, 0.7]]
## Arremesso em suspensão (soltura em 0,62 s): joelhos dobram com a bola no peito, a bola sobe pela frente do rosto
## até acima da testa com o cotovelo embaixo dela, as pernas empurram e, no alto do salto, o braço estica e o punho
## quebra para baixo; a mão fica no alto até a queda. A mão esquerda só apoia do lado.
const JUMPER := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.14, 1.12, 0.30), "hr": Vector3(-0.10, 1.08, 0.32), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.22, {"hip": Vector3(0, 0.70, -0.02), "spine": Vector3(26, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.13, 1.08, 0.30), "hr": Vector3(-0.09, 1.04, 0.30), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.40, {"hip": Vector3(0, 0.94, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.04, 1.74, 0.22), "hr": Vector3(-0.12, 1.68, 0.20), "hrp": Vector3(-0.2, -0.3, 1), "hrf": Vector3(0, 0.4, -1), "hrn": Vector3(0, 1, 0.2), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.16, 0.10, 0.08), "fr": Vector3(-0.16, 0.10, -0.02), "flf": Vector3(0.1, -0.6, 1), "frf": Vector3(-0.1, -0.6, 1)}],
	[0.55, {"hip": Vector3(0, 0.96, 0.0), "spine": Vector3(-2, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.03, 2.02, 0.12), "hr": Vector3(-0.12, 1.98, 0.12), "hrp": Vector3(-0.2, -0.3, 1), "hrf": Vector3(0, 0.3, -1), "hrn": Vector3(0, 1, 0.3), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.16, 0.16, 0.02), "fr": Vector3(-0.14, 0.17, -0.04), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.62, {"hip": Vector3(0, 0.96, 0.0), "spine": Vector3(0, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.10, 1.98, 0.16), "hr": Vector3(-0.10, 2.24, 0.40), "hrp": Vector3(-0.2, -0.2, 1), "hrf": Vector3(0, -0.6, 1), "hrn": Vector3(0, -1, 0.2), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.16, 0.16, 0.02), "fr": Vector3(-0.14, 0.17, -0.04), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.80, {"hip": Vector3(0, 0.95, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.14, 1.86, 0.18), "hr": Vector3(-0.10, 2.20, 0.42), "hrf": Vector3(0, -0.8, 0.8), "hrn": Vector3(0, -1, -0.2), "fl": Vector3(0.17, 0.12, 0.06), "fr": Vector3(-0.15, 0.12, 0.0), "flf": Vector3(0, -0.6, 1), "frf": Vector3(0, -0.6, 1)}],
	[0.92, {"hip": Vector3(0, 0.76, 0.0), "spine": Vector3(14, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.22, 1.40, 0.24), "hr": Vector3(-0.10, 1.80, 0.40), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.25, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.26, 1.00, 0.32), "hr": Vector3(-0.26, 1.00, 0.32), "fl": Vector3(0.20, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Lance livre: o mesmo gesto sem o salto; sobe na ponta dos pés na soltura e segura a mão no alto.
const FREE_THROW := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.14, 1.10, 0.30), "hr": Vector3(-0.10, 1.06, 0.32), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.22, {"hip": Vector3(0, 0.72, -0.02), "spine": Vector3(22, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.13, 1.06, 0.30), "hr": Vector3(-0.09, 1.02, 0.30), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.42, {"hip": Vector3(0, 0.84, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.03, 1.88, 0.12), "hr": Vector3(-0.12, 1.84, 0.12), "hrp": Vector3(-0.2, -0.3, 1), "hrf": Vector3(0, 0.3, -1), "hrn": Vector3(0, 1, 0.3), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.55, {"hip": Vector3(0, 0.90, 0.02), "spine": Vector3(2, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.10, 1.84, 0.16), "hr": Vector3(-0.10, 2.12, 0.42), "hrp": Vector3(-0.2, -0.2, 1), "hrf": Vector3(0, -0.6, 1), "hrn": Vector3(0, -1, 0.2), "fl": Vector3(0.17, 0.12, 0.10), "fr": Vector3(-0.15, 0.12, 0.0), "flf": Vector3(0.1, -0.7, 1), "frf": Vector3(-0.1, -0.7, 1)}],
	[0.85, {"hip": Vector3(0, 0.86, 0.02), "spine": Vector3(6, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.16, 1.70, 0.20), "hr": Vector3(-0.10, 2.08, 0.42), "hrf": Vector3(0, -0.8, 0.8), "hrn": Vector3(0, -1, -0.2), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.1, {"hip": Vector3(0, 0.84, 0.0), "spine": Vector3(12, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.24, 1.10, 0.30), "hr": Vector3(-0.14, 1.40, 0.38), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
const CHEST := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.12, 1.24, 0.26), "hr": Vector3(-0.12, 1.24, 0.26), "fl": Vector3(0.16, 0.085, 0.14), "fr": Vector3(-0.16, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.17, {"hip": Vector3(0, 0.86, 0.08), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.11, 1.30, 0.66), "hr": Vector3(-0.11, 1.30, 0.66), "fl": Vector3(0.16, 0.085, 0.26), "fr": Vector3(-0.16, 0.10, -0.14), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.4, 1)}],
	[0.48, {"hip": Vector3(0, 0.84, 0.04), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.28, 1.05, 0.34), "hr": Vector3(-0.28, 1.05, 0.34), "fl": Vector3(0.18, 0.085, 0.16), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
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
var ft := {}                       # lance livre: {s, m, n, k, t, fase}
var scr_t := 2.0                   # próximo corta-luz
var _bp1 := Vector3.ZERO
var hoops: Array = []              # [nó, lado]
var clocks: Array = []             # cestas (PropsJogo.hoop), para o relógio de posse em cima da tabela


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
	# a cesta inteira (tabela, aro, rede de pano, braço, base e relógio de posse) vem de PropsJogo
	var h := PropsJogo.hoop(self, s, HL, RIM, {"meia": half, "posse": 12 if half else 24})
	(h["rede"] as HoopNet).src = func() -> Vector3: return bp
	hoops.append([h["no"], s])
	nets.append(h["rede"])
	clocks.append(h)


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
	if other and not half:
		poss[m.data["s"]] = 0.0
	lay = false
	m.data["mao"] = 1.0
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
	# relógio de posse em cima das tabelas, na mesma conta do placar da tela
	var full := 12.0 if half else 24.0
	for h: Dictionary in clocks:
		PropsJogo.hoop_clock(h, clampf(1.0 - float(poss[own.data["s"]]) / (12.0 if half else 15.0), 0.0, 1.0) * full if st == "jogo" and own != null and shot.is_empty() else full)
	if st == "ll":
		_ft_tick(dt)
	elif st == "jogo":
		_rebound()
	_bp1 = bp
	if st == "cesta" and st_t > 1.0:
		var s := int(shot["s"])
		if shot.has("falta"):
			_ft_start(s, shot["quem"], 1)
			return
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
	return shot.is_empty() or bool(shot.get("bateu", false)) and bp.y < RIM - 0.12 or bp.y < 2.2 and float(shot["t"]) > 0.6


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
		if _scored(_from):
			_basket(s)
			return true
		if shot.has("falta") and (shot.get("bateu", false) and bp.y < RIM - 0.25 or bp.y < 2.0):
			_ft_start(s, shot["quem"], int(shot["pts"]))
			return true
		if bp.y < 1.7:
			if s == 0 and not shot.get("bateu", false):
				hud.pop("NEM NO ARO", Hud.WHITE)
				Sfx.aww(0.4)
			shot = {}
			missed = true
			return false
		if absf(bp.z) < HL + 0.3 and (not half or bp.z < 0.5):
			return false
	if bp.z < -HL - 0.3 or bp.z > (0.5 if half else HL + 0.3):
		_restart(1 - int(last.data["s"]) if last != null else 0, bp, "lateral")
		return true
	return false


## A bola passou por dentro do aro, de cima para baixo?
func _scored(from: Vector3) -> bool:
	if shot.is_empty() or from.y < RIM or bp.y >= RIM:
		return false
	var g := goal_of(int(shot["s"]))
	var c := from.lerp(bp, (from.y - RIM) / maxf(from.y - bp.y, 1e-4))
	return Vector2(c.x - g.x, c.z - g.z).length() < RIM_R - 0.02


## Voo da bola em passos curtos, com aro, tabela e chão.
func _advance_ball(q: Array, dt: float) -> void:
	var n := maxi(1, int(ceilf(dt * 240.0 - 0.01)))
	var h := dt / n
	var p: Vector3 = q[0]
	var u: Vector3 = q[1]
	var R := float(C["R"])
	var kd: float = DRAG[kind]
	var free: bool = shot.get("livre", false)
	for i in n:
		var ac := -u * u.length() * kd + Vector3.DOWN * 9.8
		p += u * h + ac * h * h * 0.5
		u += ac * h
		if p.y < R:
			p.y = R
			if u.y < -1.0:
				u = Vector3(u.x * 0.94, -u.y * 0.74, u.z * 0.94)
			else:
				u = Vector3(u.x * exp(-h * 0.4), 0, u.z * exp(-h * 0.4))
		elif p.y > 2.6 and p.y < 4.3 and absf(p.z) > HL - 3.2 and not free:
			var o := _hit_hoop(p, u, R)
			p = o[0]
			u = o[1]
	q[0] = p
	q[1] = u


## Choque com o aro (tubo circular) e com a tabela.
func _hit_hoop(p: Vector3, u: Vector3, R: float) -> Array:
	var sg := signf(p.z)
	if half and sg > 0.0:
		return [p, u]
	var g := Vector3(0, RIM, sg * (HL - 1.575))
	var fl := Vector2(p.x, p.z - g.z)
	var hit := 0.0
	if fl.length() > 0.001:
		fl = fl.normalized() * RIM_R
		var c := g + Vector3(fl.x, 0, fl.y)
		var d := p - c
		if d.length() < R + TUBE:
			var nn := d.normalized()
			var vn := u.dot(nn)
			if vn < 0.0:
				u = (u - nn * vn * 1.55) * 0.96
				hit = -vn
			p = c + nn * (R + TUBE + 0.001)
	var bz := HL - 1.2
	var az := absf(p.z)
	if absf(p.x) < 0.9 + R * 0.6 and p.y > 2.9 - R * 0.6 and p.y < 3.95 + R * 0.6 and absf(az - bz) < R:
		var front := az < bz
		var vz := u.z * sg
		if front and vz > 0.0 or not front and vz < 0.0:
			hit = maxf(hit, absf(vz))
			u.z *= -0.68
		p.z = sg * (bz - R if front else bz + R)
	if hit > 0.0:
		_hit = maxf(_hit, hit)
	return [p, u]


var _hit := 0.0
func _free_ball(dt: float) -> void:
	_hit = 0.0
	super._free_ball(dt)
	if _hit > 0.4:
		if not shot.is_empty():
			shot["bateu"] = true
		Sfx.play("trave", clampf(_hit * 0.09, 0.12, 0.6))
		net_k = maxf(net_k, 0.15)


## Ninguém adivinha o rebote antes de a bola tocar no aro.
func _predict() -> void:
	var h0 := _hit
	super._predict()
	_hit = h0
	if not shot.is_empty() and not shot.get("bateu", false):
		chase = [null, null]


## A velocidade certa para cair no aro, resolvida com o mesmo voo do jogo.
func _launch_v(from: Vector3, to: Vector3, T: float, _spin := Vector3.ZERO) -> Vector3:
	bspin = Vector3.ZERO
	var v := (to - from) / T + Vector3.UP * 4.9 * T
	var kd: float = DRAG[kind]
	var n := maxi(8, int(T * 240.0))
	var h := T / n
	for it in 4:
		var p := from
		var u := v
		for i in n:
			var ac := -u * u.length() * kd + Vector3.DOWN * 9.8
			p += u * h + ac * h * h * 0.5
			u += ac * h
		v += (to - p) / T
	return v


## Rebote: quem está perto de onde a bola vai cair salta para pegar no alto.
func _rebound() -> void:
	if own != null or bp.y < 2.0 or rcv != null:
		return
	if not shot.is_empty() and not shot.get("bateu", false):
		return
	var tc := 0.28
	var q := bp + bv * tc + Vector3.DOWN * 4.9 * tc * tc
	if q.y < 2.25 or q.y > 3.0:
		return
	for m: Mover in all:
		if m.air() or m.busy() or float(m.data["cool"]) > 0.0 or m.dist(q) > 0.95 or (m == ctl and not Ctl.bot_on and dif > 0):
			continue
		m.data["cool"] = 0.7
		if rng.randf() < 0.45 + 0.5 * skill(m):
			_leap_ball(m, q, tc)


func _leap_ball(m: Mover, q: Vector3, tc: float) -> void:
	m.leap(clampf(q.y - 2.25, 0.25, 0.62), tc)
	m.act(Plays.REBOUND, 0.0, 0.6, q, 0.30, 1.05)
	m.data["blk"] = 0.5


func _user(dt: float) -> void:
	super._user(dt)
	# bola solta: saltar no rebote é com o jogador
	if own == null and ctl != null and rcv != ctl and not ctl.air() and float(ctl.data["cool"]) <= 0.0 and (Ctl.hit("a") or Ctl.hit("x")):
		ctl.data["cool"] = 0.7
		_leap_ball(ctl, bp + bv * 0.28 + Vector3.DOWN * 0.38, 0.28)


# ------------------------------------------------------------------ lance livre

func _ft_start(s: int, m: Mover, n: int) -> void:
	_stat("ll", s)
	ft = {"s": s, "m": m, "n": n, "k": 0, "t": 0.0, "fase": ""}
	st = "ll"
	st_t = 0.0
	hud.say("LANCE LIVRE", "%s · %d arremesso%s" % [m.a.info.get("sobrenome", ""), n, "s" if n > 1 else ""], Hud.GOLD if s == 0 else Hud.CORAL, 1.5)
	var g := goal_of(s)
	var back := -signf(g.z)
	for o: Mover in all:
		o.release()
		o.v = Vector3.ZERO
	# corredor: dois de quem defende perto da cesta, um de quem ataca, o resto atrás
	var k := [0, 0]
	for o: Mover in all:
		if o == m:
			continue
		var df: bool = int(o.data["s"]) != s
		var j: int = k[1 if df else 0]
		k[1 if df else 0] += 1
		var side := 1.0 if j % 2 == 0 else -1.0
		var q := Vector3(2.75 * side, 0, g.z + back * (1.0 if df else 2.0))
		if df and j > 1 or not df and j > 1:
			q = Vector3((1.6 + j * 0.9) * side, 0, g.z + back * (6.9 + (0.8 if df else 0.0)))
		o.data["ll"] = q
	_ft_next()


func _ft_next() -> void:
	var m: Mover = ft["m"]
	var g := goal_of(int(ft["s"]))
	var spot := Vector3(0, 0, g.z - signf(g.z) * 4.35)
	ft["fase"] = "mira"
	ft["t"] = 0.0
	shot = {}
	pend = {}
	charge = -1.0
	trail.clear()
	m.release()
	m.go(spot, 5.0)
	own = m
	own_t = 1.0
	last = m
	bv = Vector3.ZERO
	if int(ft["s"]) == 0:
		ctl = m


func _ft_tick(dt: float) -> void:
	ft["t"] = float(ft["t"]) + dt
	var u := float(ft["t"])
	var m: Mover = ft["m"]
	var s := int(ft["s"])
	var g := goal_of(s)
	for o: Mover in all:
		if o != m and o.data.has("ll"):
			o.go(o.data["ll"], 5.0)
			o.face = g
	match str(ft["fase"]):
		"mira":
			m.face = g
			if not m.at_goal(0.3) and u < 2.5:
				return
			if charge < 0.0 and pend.is_empty():
				if (Ctl.hit("x") or Ctl.hit("a") or u > 7.0) if s == 0 else u > 1.6:
					charge = 0.0
					m.yaw = atan2(g.x - m.p.x, g.z - m.p.z)
					m.act(FREE_THROW, 0.0, 1.1)
					ft["alvo"] = 0.72 + rng.randfn(0, 0.05 * (1.4 - skill(m)))
				return
			if pend.is_empty():
				charge = minf(charge + dt * charge_rate, 1.0)
				var held := Ctl.held("x") or Ctl.held("a")
				if (held and charge < 1.0) if s == 0 and u < 7.0 else charge < float(ft["alvo"]):
					return
				pend = {"t": maxf(0.0, (0.72 - charge) * 0.9), "pw": charge}
				charge = -1.0
				return
			pend["t"] = float(pend["t"]) - dt
			if float(pend["t"]) <= 0.0:
				var e := float(pend["pw"]) - 0.72
				pend = {}
				var p := 0.80 + 0.14 * skill(m)
				_launch(m, p, _time_for(4.35), false, 0.0 if absf(e) < byd(0.06, 0.045, 0.035) else e * 1.4)
				shot["pts"] = 1
				shot.erase("falta")
				ft["fase"] = "voo"
				ft["t"] = 0.0
		"voo":
			if _scored(_bp1):
				ft["k"] = int(ft["k"]) + 1
				if int(ft["k"]) >= int(ft["n"]):
					_ft_end()
					_basket(s)
				else:
					pts[s] += 1
					net_k = 1.0
					Sfx.play("rede")
					hud.pop("+1", Hud.GOLD if s == 0 else Hud.CORAL)
					bv = Vector3(0, -2.0, 0)
					shot = {}
					ft["fase"] = "fim"
					ft["t"] = 0.0
			elif shot.get("bateu", false) and bp.y < RIM - 0.10 or bp.y < 1.8:
				ft["k"] = int(ft["k"]) + 1
				if s == 0:
					Sfx.aww(0.4)
				if int(ft["k"]) >= int(ft["n"]):
					# errou o último: bola viva
					_ft_end()
					shot = {}
					path_t = 0.0
					st = "jogo"
				else:
					shot = {}
					ft["fase"] = "fim"
					ft["t"] = 0.0
		"fim":
			if u > 1.0:
				_ft_next()


func _ft_end() -> void:
	ft = {}
	for o: Mover in all:
		o.data.erase("ll")


func _time_for(d: float, deg := 46.0, h0 := 2.35) -> float:
	return sqrt(2.0 * maxf(d * tan(deg_to_rad(deg)) + RIM - h0, 0.4) / 9.8)


## Desvio da mira para a chance p de acerto.
func _sigma(p: float) -> float:
	for i in AIM.size() - 1:
		if p >= float(AIM[i + 1][0]):
			return remap(p, AIM[i + 1][0], AIM[i][0], AIM[i + 1][1], AIM[i][1])
	return 0.7


func _basket(s: int) -> void:
	var n := int(shot["pts"])
	pts[s] += n
	st = "cesta"
	st_t = 0.0
	net_k = 1.0
	shot["cesta"] = 0 if s == 0 or half else 1
	pend = {}
	rcv = null
	bv = Vector3(bv.x * 0.15, clampf(bv.y * 0.5, -3.0, -1.6), bv.z * 0.15)
	if shot.has("falta"):
		hud.pop("CESTA E FALTA!", Hud.GOLD if s == 0 else Hud.CORAL)
	note("cesta %d de %d (%d a %d)" % [s, n, pts[0], pts[1]])
	Sfx.play("rede")
	var big: bool = shot.get("enterrada", false)
	if shot.has("tipo"):
		_stat(str(shot["tipo"]) + "_ok", s)
	hud.pop("ENTERRADA!" if big else "+%d" % n, Hud.GOLD if s == 0 else Hud.CORAL, Vector2(-1, -1), 1.3 if big else 1.0)
	if s == 0:
		cheer(0.95 if big or n == 3 else 0.6)
	else:
		hype = maxf(hype, 0.55)
	if half and pts[s] >= 21:
		_end()
	elif pts[0] != pts[1] and (golden or tm >= T_all) and not shot.has("falta"):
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
	m.act(JUMPER, 0.0, 1.25)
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
		var bias := 0.0
		var base := lerpf(0.54, 0.36, smoothstep(3.0, 7.0, d)) - 0.10 * maxf(0.0, d - 7.4)
		base *= 0.80 + 0.40 * skill(m)
		base -= 0.18 * _pressure(m)
		var good := byd(0.075, 0.055, 0.04) if m == ctl else 0.045
		if e < good:
			base += 0.24 if m == ctl else 0.08
			if m == ctl:
				hud.pop("NO TEMPO!", Hud.TEAL)
		elif e > 0.13:
			if m == ctl:
				# soltou cedo, a bola fica curta; tarde, passa do aro
				bias = (pw - 0.72) * 1.5
				hud.pop("CEDO" if pw < 0.72 else "TARDE", Hud.WHITE)
			else:
				base -= 0.34
		_launch(m, clampf(base, 0.03, 0.95), _time_for(d), false, bias)}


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
		_launch(m, p, 0.10 if dunk else 0.55, dunk)}


func aim_at(from: Vector3, g: Vector3, p: float, bias: float) -> Vector3:
	var dir := (g - from) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3(0, 0, signf(g.z))
	var sg := _sigma(p)
	return g + Vector3.UP * RIM + dir * (rng.randfn(0, sg) + bias) + dir.cross(Vector3.UP) * rng.randfn(0, sg * 0.55)


func _launch(m: Mover, p: float, T: float, dunk := false, bias := 0.0) -> void:
	var s: int = m.data["s"]
	var n := _worth(m)
	var g := goal_of(s)
	var to := g + Vector3.UP * RIM
	if not draw_anim:
		bp = m.p + Vector3.UP * maxf(bp.y - m.p.y, 2.3 + m.y)
	var ok := false
	if dunk:
		ok = rng.randf() < p
		bp.y = maxf(bp.y, RIM + 0.16)
		if not ok:
			to += Vector3(rng.randf_range(-0.2, 0.2), 0.12, -signf(g.z) * RIM_R)
	else:
		# a mira erra um pouco; quem decide se cai é o choque com o aro e a tabela
		to = aim_at(bp, g, p, bias)
	bv = _launch_v(bp, to, T)
	_let_go(m)
	rcv = null
	shot = {"s": s, "T": T, "t": 0.0, "to": to, "pts": n, "enterrada": dunk and ok, "quem": m}
	if dunk and ok:
		shot["livre"] = true
	# contato no arremesso
	for o: Mover in M[1 - s]:
		if o.dist(m.p) < 0.95 and not half_ft() and rng.randf() < (0.13 if lay else 0.07) * (1.0 if o != ctl or o.air() else 0.3):
			shot["falta"] = true
			Sfx.play("apito", 0.7)
			break
	if st == "jogo":
		stats["chutes"][s] += 1
		_count(n, arc(m.p, s))
	note("arremesso %d de %.1f m (%.0f%%) %s" % [s, arc(m.p, s), p * 100, [bp, bv, to, T, bias]])
	Sfx.play("vento_passa", 0.4)


func half_ft() -> bool:
	return st == "ll"


func _count(n: int, d: float) -> void:
	var k := "tri" if n == (2 if half else 3) else ("perto" if d < 3.2 else "meia")
	shot["tipo"] = k
	_stat(k, int(shot["s"]))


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
		q = 0.22 * (1.0 - pr * 0.6)
	elif d > 6.8 and d < 7.7:
		q = 0.55 * (1.0 - pr * 0.7)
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
	var atk := int(own.data["s"]) if own != null else (int(shot["s"]) if not shot.is_empty() else -1)
	for m: Mover in all:
		# marcação desliza de lado, de frente para a bola
		m.slide = atk >= 0 and int(m.data["s"]) != atk
		if m.stance == "base" and m.slide:
			m.stance = "marca"
		elif m.stance == "marca" and not m.slide and float(m.data["scr"]) <= 0.0:
			m.stance = "base"
	if not shot.is_empty() and st == "jogo":
		_box_out()
	elif own != null and st == "jogo":
		_screen(dt)
	if half:
		for m: Mover in all:
			m.goal.z = minf(m.goal.z, -0.4)


## Arremesso no ar: a defesa bloqueia o caminho do rebote e os altos de quem ataca entram no garrafão.
func _box_out() -> void:
	var s := int(shot["s"])
	var g := goal_of(s)
	var top := float(C["sprint"]) * 0.9
	for m: Mover in all:
		if m == ctl or m.busy() or float(m.data["stun"]) > 0.0 or chase[int(m.data["s"])] == m:
			continue
		var i: int = m.data["i"]
		if int(m.data["s"]) == s:
			if i >= N_BIG():
				m.go(g + Vector3((1.5 if i % 2 == 0 else -1.5), 0, -signf(g.z) * 1.0), top)
			m.face = g
			continue
		var o: Mover = pairs.get(m)
		if o == null:
			o = m
		var v := (g - o.p) * Vector3(1, 0, 1)
		var L := v.length()
		m.go(o.p + v.normalized() * minf(0.9, maxf(L - 1.3, 0.0)), top)
		m.face = g


func N_BIG() -> int:
	return 1 if half else 3


## Corta-luz: um dos altos para ao lado de quem marca a bola e depois rola para a cesta.
func _screen(dt: float) -> void:
	scr_t -= dt
	var s: int = own.data["s"]
	var big: Mover = M[s][int(C["n"]) - 1]
	if big == own or big == ctl:
		return
	if float(big.data["scr"]) > 0.0:
		big.go(big.p)
		big.stance = "marca"
		if float(big.data["scr"]) < 0.08:
			big.data["scr"] = 0.0
			big.data["run"] = 1.6
		return
	if scr_t < -4.0:
		scr_t = rng.randf_range(2.0, 4.5)
	if scr_t > 0.0 or arc(own.p, s) < 5.0 or prog(s, own.p) < 0.5:
		return
	var d: Mover = _nearest(1 - s, own.p)
	if d.dist(own.p) > 2.6:
		return
	var side := 1.0 if own.p.x < 0.0 else -1.0
	var at := d.p + Vector3(side * 0.75, 0, dz(s) * 0.1)
	big.go(at, float(C["sprint"]))
	if big.dist(at) < 0.45:
		big.data["scr"] = 0.95
		big.v = Vector3.ZERO
		scr_t = rng.randf_range(4.0, 7.0)


func _bot_charge() -> float:
	return clampf(0.72 + rng.randfn(0, 0.07), 0.4, 0.98)


func _bot(dt: float) -> void:
	super._bot(dt)
	if st == "ll":
		if int(ft["s"]) == 0 and str(ft["fase"]) == "mira" and pend.is_empty() and float(ft["t"]) > 1.2:
			if charge < 0.0:
				_bq["ll"] = _bot_charge()
			Ctl.bot_btn["x"] = (charge < 0.0 and fmod(t, 0.2) < 0.1) or charge >= 0.0 and charge < float(_bq["ll"])
		return
	if half and clear_need and own == ctl and own != null and st == "jogo":
		Ctl.bot_btn = {}
		Ctl.bot_dir = Vector2(0, -1)


# ------------------------------------------------------------------ câmera e placar

func _cams() -> void:
	if st == "ll":
		var g := goal_of(int(ft["s"]))
		var b := -signf(g.z)
		cam.to(Vector3(2.6, 2.5, g.z + b * 8.4), g + Vector3(0, 2.2, 0), 42, 3.0)
		return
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
	if phase == "play" and st == "ll" and int(ft["s"]) == 0 and str(ft["fase"]) == "mira":
		h.hint("Segure {x} e solte na faixa verde", h.H - 90, 26)
	if phase == "play" and st == "jogo" and own != null:
		var lim := 12.0 if half else 15.0
		var r := clampf(1.0 - float(poss[own.data["s"]]) / lim, 0.0, 1.0) * (12.0 if half else 24.0)
		h.text(Vector2(h.W * 0.5, 132), "Posse %d" % ceili(r), 24, Hud.CORAL if r < 5.0 else Hud.WHITE, "texto_forte", 0, 5)
		if half and clear_need and own.data["s"] == 0:
			h.text(Vector2(h.W * 0.5, h.H * 0.26), "Leve a bola para fora do arco", 30, Hud.GOLD, "texto_forte", 0, 6)
