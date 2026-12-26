extends RefCounted
## Corpo das ações livres (data/reality/livre.json): sentar no chão, flexão, bananeira, careta, dar bronca na câmera...
## Mesmo contrato de avatar_poses.gd: mexe nos giros `r` e devolve o quadril. As mãos vão por alvo (IK), e o ritmo
## muda com a pessoa (`_var`), para dois que fazem a mesma coisa nunca ficarem iguais.

const B = preload("res://scripts/actors/human_builder.gd")
const POSES := ["chao", "desmaio", "meditar", "ajoelhar", "flexao", "polichinelo", "alongar", "espreguicar", "pular", "bananeira", "correr_lugar", "careta", "dedo", "pose", "beijo_mao", "roer_unha",
	"agachado", "tossir", "tapar_ouvidos", "galinha", "guitarra", "reverencia", "cantar", "gritar", "discursar", "silencio", "palmas", "andar_leve", "andar_bravo", "pegar", "batucar", "arremessar", "regar",
	"escrever", "chutar", "escutar_porta", "cruzar", "consertar"]
## Corpo no chão (ou de cabeça para baixo): sem mania de postura, sem cambalear, entra e sai devagar.
const CHAO := ["chao", "desmaio", "meditar", "ajoelhar", "flexao", "bananeira", "agachado"]
## A cabeça já tem o que fazer: não persegue quem passa.
const SEM_OLHAR := ["desmaio", "meditar", "ajoelhar", "flexao", "bananeira", "agachado", "tapar_ouvidos", "escutar_porta", "correr_lugar"]


static func seg(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x)


## Vaivém suave: sobe até `a`, segura e desce depois de `b` (fração do ciclo).
static func hold(u: float, a: float, b: float) -> float:
	return smoothstep(0.0, a, u) * (1.0 - smoothstep(b, 1.0, u))


static func curls(a: Object, l: float, d: float) -> void:
	a.curl = Vector2(l, d)


## Perna por alvo, para quem está no chão. `toes` é para onde aponta o pé, `top` o peito do pé.
static func leg(a: Object, r: Array, root: Vector3, s: int, ankle: Vector3, pole: Vector3, toes: Vector3, top: Vector3) -> void:
	var up := B.COXA_E if s == 1 else B.COXA_D
	var thigh: Vector3 = a.sk.get_bone_rest(up + 1).origin
	var shin: Vector3 = a.sk.get_bone_rest(up + 2).origin
	var pel: Transform3D = a.fk(r, root, B.RAIZ)
	var base: Vector3 = pel * a.sk.get_bone_rest(up).origin
	var la := thigh.length()
	var lb := shin.length()
	var axis := base.direction_to(ankle)
	var d := clampf(base.distance_to(ankle), absf(la - lb) + 0.04, la + lb - 0.004)
	var along := (la * la - lb * lb + d * d) / (2.0 * d)
	var pv := pole.slide(axis).normalized()
	var knee := axis * along + pv * sqrt(maxf(0.0, la * la - along * along))
	var d1 := knee.normalized()
	var d2 := (axis * d - knee).normalized()
	var e := d2.slide(d1)
	e = e.normalized() if e.length() > 0.01 else -pv
	var x := d1.cross(e).normalized()
	var want := Basis(x, -d1, x.cross(-d1)).get_rotation_quaternion()
	var pq := pel.basis.get_rotation_quaternion()
	r[up] = pq.inverse() * want * Quaternion(thigh.normalized(), Vector3.DOWN)
	var low := pq * (r[up] as Quaternion)
	r[up + 1] = Quaternion(shin.normalized(), (low.inverse() * d2).normalized())
	low = low * (r[up + 1] as Quaternion)
	var z := toes.normalized()
	var y := top.slide(z).normalized()
	r[up + 2] = (low.inverse() * Basis(y.cross(z), y, z).get_rotation_quaternion()).normalized()


static func knee_at(a: Object, r: Array, root: Vector3, s: int) -> Vector3:
	return (a.fk(r, root, B.CANELA_E if s == 1 else B.CANELA_D) as Transform3D).origin


static func stand(a: Object, r: Array) -> Vector3:
	a._stand(r)
	a.support_motion.standing(a, r)
	var off: Vector3 = a._stand_off
	a._stand_off = Vector3.ZERO
	return off


static func compute(a: Object, r: Array, p: String) -> Vector3:
	var P: Script = a.Poses
	var G: Dictionary = P.G
	var H: float = a.H
	var v: float = a._var
	var t: float = a.t
	var pt: float = a.pose_t
	var hip := float(a.j.get("hip", 0.9))
	var kn := float(a.j.get("knee", 0.48))
	var ak := float(a.j.get("ankle", 0.07))
	var hand := int(a.style.get("mao", -1))
	var root := Vector3.ZERO
	match p:
		"chao", "meditar":
			# pernas cruzadas; para conversar, uma mão gesticula
			var zen := p == "meditar"
			root = Vector3(0, 0.058 * H - hip, 0)
			r[B.RAIZ] = a.qx(-5.0)
			r[B.COLUNA] = a.qx((2.0 if zen else 11.0) + 1.5 * sin(t * 0.5 + v * 5.0))
			r[B.PEITO] = a.qx(0.0 if zen else 6.0)
			r[B.CABECA] = a.qx(-1.0 if zen else -8.0)
			var top := 1 if v < 0.5 else -1
			for s: int in [1, -1]:
				leg(a, r, root, s, Vector3(-0.085 * s, 0.058 + (0.045 if s == top else 0.0), 0.29 if s == top else 0.24) * Vector3(H, 1, H) * Vector3(0.59, 1, 0.59), Vector3(s, 0.30, 0.55), Vector3(-0.85 * s, -0.1, 0.35), Vector3(0.1 * s, 0.75, 0.6))
			var guitar: bool = str(a.act_prop) == "violao"
			for s: int in [1, -1]:
				var kp := knee_at(a, r, root, s)
				if zen:
					a.reach(r, root, s, kp + Vector3(-0.02 * s, 0.055, -0.03), Vector3(0.35 * s, 0.1, 0.9), Vector3(0, 1, 0), Vector3(s, -0.6, -0.6))
				elif guitar:
					continue
				elif a.talking and s == hand:
					P.put(a, r, root, s, [0.13 + 0.03 * sin(t * 1.7), 0.275 + 0.025 * sin(t * 2.9), 0.20, -0.3, 0.45, 0.8, -0.5, 0.6, 0, 0.18])
				else:
					a.reach(r, root, s, kp + Vector3(-0.05 * s, 0.062, -0.05), Vector3(0.1 * s, -0.25, 0.95), Vector3(0, -1, 0), Vector3(s, -0.5, -0.7))
			curls(a, 0.3, 0.3)
			if guitar:
				var c := Vector3(0.05, 0.30 * H * 0.6 + 0.06, 0.20)
				var g := Transform3D(Basis(Vector3.BACK, 0.42) * Basis(Vector3.UP, -0.12), c)
				a.items.append(["violao", g])
				var chord := floorf(t * 0.5 + v * 7.0)
				a.reach(r, root, 1, g * Vector3(0.52 + 0.06 * sin(chord * 2.4), 0.02, 0.02), Vector3(0.1, 0.7, 0.65), Vector3(-0.2, 0.2, -1), Vector3(1, -0.8, 0.2))
				a.reach(r, root, -1, g * Vector3(-0.06, 0.05 * sin(t * 9.4), 0.075), Vector3(0.75, -0.6, 0.1), Vector3(0, 0, -1), Vector3(-1, 0.1, -0.4))
				curls(a, 0.62, 0.35)
				r[B.CABECA] *= a.qx(7.0 + 3.0 * sin(t * 4.7))
			if zen:
				curls(a, 0.35, 0.35)
				a.eyes_shut = 1.0
			a._breath(r, 1.5 if zen else 1.0)
		"desmaio":
			# de costas no chão, largado
			var vg: Dictionary = a.j.get("vg", {})
			r[B.RAIZ] = a.qx(-90)
			r[B.COLUNA] = a.qz(4.0 * (v - 0.5))
			r[B.CABECA] = a.qy(34.0 * (1 if v < 0.5 else -1)) * a.qx(6)
			root = Vector3(0, float(vg.get("costas", 0.075 * H)) + 0.012 - hip, 0)
			root.y = float(vg.get("costas", 0.075 * H)) + 0.012 - _rest_y(a)
			a._leg(r, 1, 4, 9, 38, 14)
			a._leg(r, -1, 26 if v < 0.6 else 5, 48 if v < 0.6 else 8, 12, 12)
			a._arm(r, 1, -2, 62 + 20 * v, 7)
			a._arm(r, -1, -2, 34 + 40 * v, 12)
			a.eyes_shut = 1.0 if str(a.act_prop) != "deitar_chao" else 0.0
			curls(a, 0.3, 0.3)
			a._breath(r, 1.2)
		"ajoelhar", "consertar":
			root = Vector3(0, (hip - kn) + 0.055 - hip, 0)
			for s: int in [1, -1]:
				a._leg(r, s, 2, 92, 36, 4)
			if p == "ajoelhar":
				r[B.COLUNA] = a.qx(6)
				r[B.PEITO] = a.qx(7)
				r[B.CABECA] = a.qx(20.0 + 2.0 * sin(t * 0.8))
				for s: int in [1, -1]:
					a.reach(r, root, s, Vector3(0.014 * s, 0.50 * H, 0.17), Vector3(-0.05 * s, 0.93, 0.25), Vector3(-s, 0, 0), Vector3(s, -0.8, -0.2))
				curls(a, 0.06, 0.06)
				a.eyes_shut = 0.9
			else:
				# ajoelhado, mexendo em alguma coisa na frente
				r[B.COLUNA] = a.qx(17.0 + 2.0 * sin(t * 1.3))
				r[B.PEITO] = a.qx(10)
				r[B.CABECA] = a.qx(12) * a.qz(6.0 * sin(t * 0.7))
				for s: int in [1, -1]:
					var w := sin(t * (4.6 if s == hand else 1.1) + s)
					a.reach(r, root, s, Vector3((0.09 + 0.02 * w) * s, 0.30 * H + 0.02 * w, 0.36 + 0.02 * sin(t * 3.1)), Vector3(-0.4 * s, -0.2, 0.9), Vector3(-0.6 * s, -0.7, 0), Vector3(s, -0.3, -0.6))
				curls(a, 0.55, 0.55)
			a._breath(r)
		"flexao":
			var u := pow(0.5 - 0.5 * cos(pt * 2.7), 0.85)
			var tired := smoothstep(4.0, 16.0, pt)
			var arm := 0.325 * H
			var sh := lerpf(arm, 0.125 * H, u)
			var body := 0.815 * H - ak
			var tilt := asin(clampf((sh - 0.085) / body, 0.0, 0.7))
			r[B.RAIZ] = a.qx(90.0 - rad_to_deg(tilt))
			r[B.COLUNA] = a.qx(-2.0 - 3.0 * tired * u)
			r[B.PESCOCO] = a.qx(-12)
			r[B.CABECA] = a.qx(-18.0 + 8.0 * tired)
			root = Vector3(0, 0.085 + sin(tilt) * (hip - ak) - _rest_y(a), -0.10 * H)
			for s: int in [1, -1]:
				a._leg(r, s, 0, 2, -52, 3)
				var sp: Transform3D = a.fk(r, root, B.OMBRO_E if s == 1 else B.OMBRO_D)
				a.reach(r, root, s, Vector3(0.135 * H * s, 0.012, sp.origin.z + 0.02), Vector3(-0.1 * s, 0, 1), Vector3(0, -1, 0), Vector3(s, 0.4, -0.9))
			curls(a, 0.03, 0.03)
			a.jaw_open = 5.0 * u + 3.0 * tired
			a._breath(r, 1.8)
		"polichinelo":
			var k := absf(sin(t * 3.6))
			var hop := 0.045 * H * sin(PI * fposmod(t * 3.6 / PI * 2.0, 1.0))
			root = Vector3(0, hop - 0.015 * H, 0)
			for s: int in [1, -1]:
				a.foot(r, root, s, lerpf(0.05, 0.17, k) * H * s, 0.0, hop, 14.0)
				a._arm(r, s, 0, lerpf(12.0, 158.0, k), lerpf(12.0, 26.0, k))
			curls(a, 0.1, 0.1)
			a._breath(r, 1.8)
			a.jaw_open = 4.0
		"alongar":
			root = stand(a, r)
			var c := pt / 5.2 + floorf(v * 3.0)
			var n := posmod(int(floor(c)), 3)
			var w := hold(c - floorf(c), 0.22, 0.80)
			match n:
				0:      # inclina para o lado com o braço por cima
					var s := 1 if posmod(int(c / 3.0), 2) == 0 else -1
					r[B.COLUNA] *= a.qz(17.0 * s * w)
					r[B.PEITO] *= a.qz(11.0 * s * w)
					r[B.CABECA] *= a.qz(8.0 * s * w)
					P.put(a, r, root, s, G["quadril"], w)
					var hd: Transform3D = a.fk(r, root, B.CABECA)
					a.reach(r, root, -s, hd * (Vector3(0.10 * s, 0.17, 0.02) * H), Vector3(0.95 * s, 0.25, 0), Vector3(0, -1, 0), Vector3(-s, 0.7, 0), w, false)
				1:      # mão no pé
					r[B.COLUNA] *= a.qx(44.0 * w)
					r[B.PEITO] *= a.qx(27.0 * w)
					r[B.CABECA] *= a.qx(18.0 * w)
					root += Vector3(0, -0.01, -0.09 * H) * w
					for s: int in [1, -1]:
						a.foot(r, root, s, 0.06 * H * s, 0.0)
						a.reach(r, root, s, Vector3(0.075 * s, 0.13 + 0.02 * sin(t * 1.6), 0.10), Vector3(0, -1, 0.25), Vector3(0, -0.2, -1), Vector3(s, 0, 0.5), w, false)
				2:      # braço cruzado no peito
					var s := 1 if posmod(int(c / 3.0), 2) == 0 else -1
					a.reach(r, root, s, Vector3(-0.20 * s, 0.785 * H, 0.16), Vector3(-1.0 * s, 0.02, -0.05), Vector3(0, 0, -1), Vector3(s, 0.1, 0.8), w, false)
					var el: Transform3D = a.fk(r, root, B.ANTEBRACO_E if s == 1 else B.ANTEBRACO_D)
					a.reach(r, root, -s, el.origin + Vector3(0, 0, 0.045), Vector3(0.4 * s, 0.85, -0.1), Vector3(0, 0, -1), Vector3(-s, -0.7, 0.2), w, false)
			a._breath(r, 1.3)
		"espreguicar":
			root = stand(a, r)
			var w := hold(fposmod(pt / 6.0, 1.0), 0.30, 0.72)
			r[B.COLUNA] *= a.qx(-9.0 * w) * a.qz(5.0 * sin(t * 1.1) * w)
			r[B.PEITO] *= a.qx(-9.0 * w)
			r[B.CABECA] *= a.qx(-15.0 * w)
			for s: int in [1, -1]:
				a.reach(r, root, s, Vector3((0.085 + 0.05 * w) * s, lerpf(0.80, 1.17, w), 0.02) * H, Vector3(-0.35 * s, 1, 0), Vector3(0, 0.3, 1), Vector3(s, 0.2, 0.1), seg(w, 0.0, 0.25), false)
			curls(a, 0.85 - 0.5 * w, 0.85 - 0.5 * w)
			a.eyes_shut = w
			a.jaw_open = 13.0 * hold(fposmod(pt / 6.0, 1.0), 0.45, 0.62)
			var up := 0.018 * H * w
			for s: int in [1, -1]:
				a.foot(r, root + Vector3(0, up, 0), s, 0.055 * H * s, 0.0, 0.0, 14.0 * w)
			root.y += up
		"pular":
			var c := fposmod(t * 1.35 + v, 1.0)
			var air := clampf((c - 0.30) / 0.52, 0.0, 1.0)
			var hop := 4.0 * air * (1.0 - air) * 0.17 * H
			var crouch := (1.0 - seg(c, 0.12, 0.32)) + seg(c, 0.82, 1.0)
			root = Vector3(0, hop - 0.075 * H * crouch - 0.008 * H, -0.015 * H)
			r[B.COLUNA] = a.qx(15.0 * crouch - 5.0 * air)
			r[B.CABECA] = a.qx(-9.0 * crouch)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.075 * H * s, -0.06 * hop, hop * 0.9, 34.0 * seg(hop, 0.0, 0.05))
				a._arm(r, s, lerpf(-34.0, 118.0, seg(c, 0.18, 0.42)) * (1.0 - 0.7 * seg(c, 0.55, 0.95)), 14.0 + 24.0 * air, 28.0)
			a.jaw_open = 6.0 * air
			a.laugh = maxf(a.laugh, 0.3)
		"bananeira":
			var wob := sin(t * 1.9 + v * 6.0) + 0.5 * sin(t * 4.3)
			var arm := 0.335 * H
			r[B.RAIZ] = a.qx(180.0 + 2.2 * wob)
			r[B.COLUNA] = a.qx(-5)
			r[B.PESCOCO] = a.qx(-14)
			r[B.CABECA] = a.qx(-20)
			root = Vector3(0, arm + (0.815 * H - hip) - _rest_y(a), 0)
			for s: int in [1, -1]:
				a._leg(r, s, -6.0 + 9.0 * sin(t * 1.3 + s) + 4.0 * wob, 14.0 + 10.0 * maxf(0.0, sin(t * 0.9 + s * 2.0)), 34, 7)
				var sp: Transform3D = a.fk(r, root, B.BRACO_E if s == 1 else B.BRACO_D)
				a.reach(r, root, s, Vector3(sp.origin.x * 1.05, 0.012, sp.origin.z - 0.03), Vector3(0.1 * signf(sp.origin.x), 0, -1), Vector3(0, -1, 0), Vector3(signf(sp.origin.x), 0.1, 0.4))
			curls(a, 0.03, 0.03)
		"correr_lugar":
			var keep: float = a.speed
			a.speed = 2.9
			root = a._locomotion(r, "correr")
			a.speed = keep
			a._breath(r, 1.8)
			a.jaw_open = 3.0
			curls(a, 0.6, 0.6)
		"careta":
			root = stand(a, r)
			var c := pt / 1.7 + v * 5.0
			var n := posmod(int(floor(c)), 3)
			var w := hold(c - floorf(c), 0.16, 0.86)
			r[B.COLUNA] *= a.qx(10.0 * w)
			r[B.CABECA] *= a.qx(-9.0 * w) * a.qz((17.0 if n == 1 else -9.0) * w)
			if n == 0:       # mãos de abano nas orelhas
				for s: int in [1, -1]:
					var hd: Transform3D = a.fk(r, root, B.CABECA)
					a.reach(r, root, s, hd * Vector3(0.105 * s, 0.05 + 0.012 * sin(t * 13.0 + s), 0.005), hd.basis * Vector3(0.45 * s, 0.9, 0.1 * sin(t * 13.0)), hd.basis * Vector3(0, 0, 1), Vector3(s, -0.6, 0), w, false)
				curls(a, 0.02, 0.02)
			elif n == 1:     # puxa a bochecha
				var hd: Transform3D = a.fk(r, root, B.CABECA)
				a.reach(r, root, hand, hd * Vector3(0.068 * hand, -0.035, 0.075), hd.basis * Vector3(-0.35 * hand, 0.85, -0.2), hd.basis * Vector3(-0.6 * hand, 0, -0.8), Vector3(hand, -0.8, 0.1), w, false)
			else:
				for s: int in [1, -1]:
					P.put(a, r, root, s, G["aberta"], w)
			a.jaw_open = (13.0 if n != 1 else 4.0) * w
			a.eyes_shut = 0.75 * w if n == 2 else 0.0
		"dedo":
			root = stand(a, r)
			var both := v > 0.6
			var bob := 0.018 * sin(t * 5.6)
			for s: int in [1, -1]:
				if s == hand or both:
					P.put(a, r, root, s, [0.10, 0.80, 0.26, -0.05, 1, 0.12, 0, 0.1, -1, -0.95], 1.0, Vector3(0, bob * s, 0.02 * sin(t * 2.8)))
				else:
					P.put(a, r, root, s, G["quadril"])
			a.lone = 2
			r[B.COLUNA] *= a.qx(3) * a.qy(-6.0 * hand)
			r[B.CABECA] *= a.qz(7.0 * hand) * a.qx(-5)
		"pose":
			root = stand(a, r)
			var c := pt / 2.6 + floorf(v * 4.0)
			var n := posmod(int(floor(c)), 4)
			var w := hold(c - floorf(c), 0.18, 0.92)
			root.x += 0.030 * H * w * (1 if n % 2 == 0 else -1)
			r[B.RAIZ] *= a.qz(-5.0 * w * (1 if n % 2 == 0 else -1))
			r[B.COLUNA] *= a.qz(8.0 * w * (1 if n % 2 == 0 else -1)) * a.qy(12.0 * w)
			r[B.CABECA] *= a.qz(-9.0 * w * (1 if n % 2 == 0 else -1)) * a.qx(-5.0 * w)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.055 * H * s, 0.05 if s == (1 if n % 2 == 0 else -1) else -0.02, 0.0, 8.0 if s == (1 if n % 2 == 0 else -1) else 0.0, 12.0)
			match n:
				0:
					P.put(a, r, root, 1, G["quadril"], w)
					var hd: Transform3D = a.fk(r, root, B.CABECA)
					a.reach(r, root, -1, hd * Vector3(-0.06, 0.06, -0.075), hd.basis * Vector3(0.7, -0.2, -0.6), hd.basis * Vector3(0.3, 0, 1), Vector3(-1, 0.5, 0), w, false)
				1:
					for s: int in [1, -1]:
						P.put(a, r, root, s, G["quadril"], w)
				2:      # muque
					for s: int in [1, -1]:
						a.reach(r, root, s, Vector3(0.185 * s, 0.95, 0.02) * H, Vector3(-0.55 * s, 0.75, 0.1), Vector3(-0.6 * s, -0.5, 0.1), Vector3(s, -0.35, 0.05), w, false)
					curls(a, 0.95, 0.95)
				3:      # dois dedos ao lado do rosto
					P.put(a, r, root, -1, [0.10, 0.90, 0.13, 0.15, 1, 0.1, 0, 0.1, 1, -0.9], w)
					P.put(a, r, root, 1, G["quadril"], w)
		"beijo_mao":
			root = stand(a, r)
			var u := fposmod(pt / 2.5, 1.0)
			var on := hold(u, 0.14, 0.88)
			var go := seg(u, 0.34, 0.56)
			var m: Vector3 = a.mouth_at(r, root)
			a.reach(r, root, hand, (m + Vector3(0.0, -0.01, 0.025)).lerp(Vector3(0.20 * hand, 0.84 * H, 0.42), go), Vector3(-0.25 * hand, 0.9, 0.1).lerp(Vector3(0.1 * hand, 0.35, 0.95), go), Vector3(0, 0, -1).lerp(Vector3(-0.2 * hand, 1, 0), go), Vector3(hand, -0.8, 0), on, false)
			P.put(a, r, root, -hand, G["quadril"], on)
			curls(a, 0.08, 0.08)
			r[B.CABECA] *= a.qx(4.0 * (1.0 - go) * on - 6.0 * go * on) * a.qz(5.0 * hand * on)
			a.eyes_shut = 0.9 * hold(u, 0.2, 0.38) * (1.0 - go)
		"roer_unha":
			root = stand(a, r)
			r[B.COLUNA] *= a.qx(7)
			r[B.PEITO] *= a.qx(5)
			r[B.CABECA] *= a.qx(9) * a.qy(11.0 * sin(t * 0.7 + v * 5.0))
			var m: Vector3 = a.mouth_at(r, root)
			a.reach(r, root, hand, m + Vector3(0.012 * hand, -0.012 + 0.004 * sin(t * 11.0), 0.004), Vector3(-0.45 * hand, 0.85, -0.25), Vector3(0, -0.2, -1), Vector3(0.5 * hand, -1, 0.3), 1.0, false)
			P.put(a, r, root, -hand, [-0.04, 0.60, 0.13, -0.95, 0.15, 0.1, 0, 0.1, -1, 0.3])
			curls(a, 0.66 if hand == 1 else a.curl.x, 0.66 if hand == -1 else a.curl.y)
			a.jaw_open = 1.4 + 1.2 * sin(t * 11.0)
		"agachado":
			# sentado no chão abraçando os joelhos
			root = Vector3(0, 0.058 * H - hip, -0.05)
			var sob := maxf(0.0, sin(t * 1.4 + v * 4.0)) * 1.5
			r[B.RAIZ] = a.qx(-7)
			r[B.COLUNA] = a.qx(27.0 + sob)
			r[B.PEITO] = a.qx(16)
			r[B.PESCOCO] = a.qx(12)
			r[B.CABECA] = a.qx(16)
			for s: int in [1, -1]:
				leg(a, r, root, s, Vector3(0.062 * s, 0.075, 0.205 * H), Vector3(0.12 * s, 1, 0.35), Vector3(0.1 * s, -0.12, 1), Vector3(0, 1, 0.1))
			for s: int in [1, -1]:
				var kp := knee_at(a, r, root, s)
				a.reach(r, root, s, Vector3(-0.055 * s, kp.y - 0.10, kp.z + 0.055), Vector3(-0.95 * s, -0.1, 0.05), Vector3(0, 0, -1), Vector3(s, -0.4, 0.1))
			curls(a, 0.35, 0.35)
			a._breath(r, 1.4)
		"tossir":
			root = stand(a, r)
			var u := fposmod(t * 0.62 + v, 1.0)
			var hit := 0.0
			for k: float in [0.18, 0.34, 0.48]:
				hit = maxf(hit, exp(-pow((u - k) / 0.045, 2.0)))
			r[B.COLUNA] *= a.qx(8.0 + 16.0 * hit)
			r[B.PEITO] *= a.qx(4.0 + 9.0 * hit)
			r[B.CABECA] *= a.qx(5.0 + 10.0 * hit)
			var m: Vector3 = a.mouth_at(r, root)
			a.reach(r, root, hand, m + Vector3(0.0, -0.012, 0.035), Vector3(-0.85 * hand, 0.4, 0), Vector3(0, 0.1, -1), Vector3(0.7 * hand, -0.9, 0.3), hold(u, 0.10, 0.70), false)
			P.put(a, r, root, -hand, G["peito"], hold(u, 0.10, 0.70))
			curls(a, 0.9 if hand == 1 else 0.2, 0.9 if hand == -1 else 0.2)
			a.eyes_shut = hit
			a.jaw_open = 9.0 * hit
		"tapar_ouvidos":
			root = stand(a, r)
			r[B.COLUNA] *= a.qx(9)
			r[B.PEITO] *= a.qx(6)
			r[B.CABECA] *= a.qx(9) * a.qy(9.0 * sin(t * 4.2) * seg(sin(t * 0.7), -0.2, 0.3))
			for s: int in [1, -1]:
				var hd: Transform3D = a.fk(r, root, B.CABECA)
				a.reach(r, root, s, hd * Vector3(0.088 * s, 0.018, -0.004), hd.basis * Vector3(-0.15 * s, 0.85, -0.45), hd.basis * Vector3(-s, 0, 0), Vector3(s, -0.45, 0.45), 1.0, false)
			curls(a, 0.06, 0.06)
			a.eyes_shut = 0.95
		"galinha":
			var c := fposmod(t * 1.5, 1.0)
			var flap := 0.5 + 0.5 * sin(t * 11.0)
			root = Vector3(0, -0.075 * H, -0.05 * H)
			r[B.COLUNA] = a.qx(25)
			r[B.PESCOCO] = a.qx(-10.0 + 21.0 * hold(c, 0.25, 0.5))
			r[B.CABECA] = a.qx(-17.0 + 9.0 * hold(c, 0.25, 0.5))
			for s: int in [1, -1]:
				var up := maxf(0.0, sin(t * 4.7 + (0.0 if s == 1 else PI)))
				a.foot(r, root, s, 0.07 * H * s, 0.05 * up, 0.10 * up, 14.0 * up, 15.0)
				a.reach(r, root, s, Vector3(0.095 * s, 0.66 * H + 0.02 * flap, 0.06), Vector3(-0.6 * s, 0.5, 0.2), Vector3(-0.3 * s, -0.8, -0.4), Vector3(s, 0.1 + 0.9 * flap, -0.2), 1.0, false)
			curls(a, 0.7, 0.7)
			a.jaw_open = 6.0 * hold(c, 0.2, 0.5)
		"guitarra":
			root = stand(a, r)
			var b := t * 4.9
			root.y -= 0.03 * H
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.115 * H * s, 0.05 * s, 0.0, 0.0, 14.0)
			r[B.COLUNA] *= a.qx(-9.0 + 5.0 * sin(b)) * a.qy(7.0 * sin(b * 0.25))
			r[B.PESCOCO] *= a.qx(8.0 * sin(b))
			r[B.CABECA] *= a.qx(14.0 * sin(b))
			var slide := 0.05 * sin(floorf(b / PI) * 1.9)
			a.reach(r, root, 1, Vector3(0.40 + slide, 0.70 * H + 0.4 * slide, 0.26), Vector3(0.1, 0.65, 0.6), Vector3(-0.3, 0.3, -1), Vector3(1, -0.8, 0), 1.0, false)
			a.reach(r, root, -1, Vector3(-0.03, 0.575 * H + 0.075 * sin(b * 2.0), 0.19), Vector3(0.75, -0.6, 0.15), Vector3(0, 0, -1), Vector3(-1, 0.05, -0.5), 1.0, false)
			curls(a, 0.55 + 0.2 * sin(b * 1.5), 0.45)
			a.jaw_open = 4.0 + 5.0 * maxf(0.0, sin(b * 0.5))
			a.eyes_shut = 0.6
		"reverencia":
			root = stand(a, r)
			var w := hold(fposmod(pt / 3.6, 1.0), 0.28, 0.66)
			r[B.COLUNA] *= a.qx(37.0 * w)
			r[B.PEITO] *= a.qx(18.0 * w)
			r[B.CABECA] *= a.qx(15.0 * w)
			root += Vector3(0, -0.035 * H, -0.085 * H) * w
			a.foot(r, root, hand, 0.055 * H * hand, 0.10 * w)
			a.foot(r, root, -hand, -0.075 * H * hand, -0.17 * w, 0.0, 26.0 * w, 22.0)
			var bl: Transform3D = a.fk(r, root, B.COLUNA)
			a.reach(r, root, hand, bl * Vector3(-0.02 * hand, 0.08, 0.17), bl.basis * Vector3(-0.95 * hand, 0.1, 0.1), bl.basis * Vector3(0, 0, -1), Vector3(hand, -0.3, 0), seg(w, 0.0, 0.4), false)
			a.reach(r, root, -hand, Vector3(-0.42 * hand, 0.80 * H, -0.05), Vector3(-0.9 * hand, 0.15, -0.2), Vector3(0, 1, 0.3), Vector3(-hand, -0.4, -0.5), seg(w, 0.0, 0.4), false)
			curls(a, 0.1, 0.1)
		"cantar":
			root = stand(a, r)
			var phr := 0.5 + 0.5 * sin(t * 0.9 + v * 6.0)
			r[B.RAIZ] *= a.qz(2.6 * sin(t * 2.1))
			r[B.COLUNA] *= a.qx(-4.0 - 6.0 * phr) * a.qz(-3.0 * sin(t * 2.1))
			r[B.CABECA] *= a.qx(-7.0 - 9.0 * phr) * a.qz(5.0 * sin(t * 1.05))
			var m: Vector3 = a.mouth_at(r, root)
			a.reach(r, root, hand, m + Vector3(0.015 * hand, -0.052, 0.085), Vector3(-0.35 * hand, 0.65, -0.2), Vector3(-0.8 * hand, 0, -0.5), Vector3(hand, -0.75, 0.2), 1.0, false)
			var low: Array = G["aberta"]
			var high: Array = G["cima"]
			var g: Array = []
			for n in 10:
				g.append(lerpf(low[n], high[n], seg(phr, 0.55, 0.95)))
			P.put(a, r, root, -hand, g)
			curls(a, 0.88 if hand == 1 else 0.12, 0.88 if hand == -1 else 0.12)
			a.jaw_open = (4.0 + 8.0 * phr) * (0.55 + 0.45 * sin(t * 5.3 + sin(t * 1.7) * 2.0))
			a.eyes_shut = seg(phr, 0.6, 0.95)
		"gritar":
			root = stand(a, r)
			var w := 0.45 + 0.55 * hold(fposmod(pt / 2.1, 1.0), 0.16, 0.72)
			r[B.COLUNA] *= a.qx(17.0 * w)
			r[B.PEITO] *= a.qx(6.0 * w)
			r[B.PESCOCO] *= a.qx(-6.0 * w)
			r[B.CABECA] *= a.qx(-15.0 * w) * a.qz(1.6 * sin(t * 23.0) * w)
			a.foot(r, root, hand, 0.075 * H * hand, 0.12)
			a.foot(r, root, -hand, -0.075 * H * hand, -0.10, 0.0, 8.0, 14.0)
			if v < 0.5:
				for s: int in [1, -1]:
					a.reach(r, root, s, Vector3(0.24 * s, 0.50 * H, -0.05), Vector3(0.1 * s, -0.9, 0.2), Vector3(-s, 0, 0), Vector3(s, -0.1, -0.8), 1.0, false)
				curls(a, 0.97, 0.97)
			else:      # mãos em concha na boca
				for s: int in [1, -1]:
					var m: Vector3 = a.mouth_at(r, root)
					a.reach(r, root, s, m + Vector3(0.058 * s, -0.005, 0.045), Vector3(-0.1 * s, 0.75, 0.6), Vector3(-s, 0, -0.1), Vector3(s, -0.75, 0.1), 1.0, false)
				curls(a, 0.2, 0.2)
			a.jaw_open = 15.0 * w
			a.eyes_shut = 0.55 * w
		"discursar":
			root = stand(a, r)
			r[B.COLUNA] *= a.qy(11.0 * sin(t * 0.55 + v * 3.0))
			r[B.CABECA] *= a.qy(16.0 * sin(t * 0.55 + v * 3.0)) * a.qx(-4.0 + 5.0 * maxf(0.0, sin(t * 3.1)))
			P.cycle(a, r, root, [["aberta", "aberta"], ["quadril", "aponta"], ["cima", "cima"], ["peito", "aberta"], ["corta", "corta"], ["aberta", "cima"]], 2.1, 1.0, Vector3(0, 0.03, 0.03))
		"silencio":
			root = stand(a, r)
			var u := fposmod(pt / 3.0, 1.0)
			var w := hold(u, 0.12, 0.90)
			var m: Vector3 = a.mouth_at(r, root)
			r[B.COLUNA] *= a.qx(6.0 * w)
			r[B.CABECA] *= a.qx(-3.0 * w)
			a.reach(r, root, hand, m + Vector3(0.0, 0.015, 0.018), Vector3(-0.12 * hand, 0.98, 0.05), Vector3(-0.85 * hand, 0, -0.3), Vector3(hand, -0.8, 0.3), w, false)
			P.put(a, r, root, -hand, G["pare"], w, Vector3(0, 0.02 * sin(t * 6.0), 0))
			curls(a, -0.92 if hand == 1 else 0.05, -0.92 if hand == -1 else 0.05)
		"palmas":
			root = stand(a, r)
			var beat := fposmod(t * 2.25, 1.0)
			var shut := exp(-pow((beat - 0.5) / 0.16, 2.0))
			var high := 0.5 + 0.5 * sin(t * 0.45 + v * 6.0)
			root.y += 0.012 * H * sin(t * 2.25 * TAU)
			for s: int in [1, -1]:
				a.reach(r, root, s, Vector3(lerpf(0.13, 0.008, shut) * s, lerpf(0.72, 1.02, seg(high, 0.45, 0.8)) * H, lerpf(0.26, 0.13, high)), Vector3(-0.1 * s, 0.85, 0.5), Vector3(-s, 0, 0), Vector3(s, -0.7, -0.1), 1.0, false)
			curls(a, 0.06, 0.06)
			r[B.CABECA] *= a.qx(-5.0 + 5.0 * shut)
			a.jaw_open = 3.0 * high
		"andar_leve":
			# assobiando, mãos para trás, balançando nos calcanhares
			root = stand(a, r)
			var k := sin(t * 1.6)
			root += Vector3(0, 0.008 * H * maxf(k, 0.0), 0.012 * k)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.055 * H * s, 0.0, 0.0, 9.0 * maxf(k, 0.0))
				P.put(a, r, root, s, G["costas"])
			r[B.CABECA] *= a.qz(7.0 * sin(t * 0.8)) * a.qx(-7)
			a.jaw_open = 1.8
		"andar_bravo", "cruzar":
			root = stand(a, r)
			P._crossed(a, r, root, 1.0)
			var huff := hold(fposmod(t / 4.2 + v, 1.0), 0.12, 0.34) * (1.0 if p == "andar_bravo" else 0.25)
			r[B.PEITO] *= a.qx(-6.0 * huff)
			r[B.CABECA] *= a.qx(-5.0 - 6.0 * huff) * a.qz(4.0 * hand)
			if p == "andar_bravo":
				var tap := maxf(0.0, sin(t * 8.5)) * seg(sin(t * 0.6), -0.1, 0.2)
				a.foot(r, root, hand, 0.075 * H * hand, 0.09, 0.0, -9.0 * tap, 18.0)
		"pegar":
			# estica, alcança, traz para perto
			root = stand(a, r)
			var u := fposmod(pt / 2.7, 1.0)
			var out := hold(minf(u / 0.72, 1.0), 0.40, 0.55)
			var has := seg(u, 0.30, 0.34)
			r[B.COLUNA] *= a.qx(12.0 * out) * a.qy(-9.0 * out * hand)
			var at := Vector3(0.11 * hand, 0.63 * H, 0.21).lerp(Vector3(0.05 * hand, 0.70 * H, 0.50), out)
			a.reach(r, root, hand, at, Vector3(-0.1 * hand, 0.12, 1), Vector3(-0.8 * hand, -0.4, 0), Vector3(hand, -0.9, -0.3), 1.0, false)
			P.put(a, r, root, -hand, G["solta"])
			curls(a, lerpf(0.12, 0.72, has) if hand == 1 else 0.26, lerpf(0.12, 0.72, has) if hand == -1 else 0.26)
			r[B.CABECA] *= a.qx(9.0 * out)
		"batucar":
			root = stand(a, r)
			r[B.COLUNA] *= a.qx(6)
			var pan: bool = str(a.act_prop) == "panela"
			for s: int in [1, -1]:
				var beat := maxf(0.0, sin(t * 11.5 + (0.0 if s == 1 else PI)))
				if pan:
					var at := Vector3(0.085 * s, 0.655 * H, 0.33)
					if s == hand:
						at += Vector3(0.06 * s * beat, 0.05 * beat, 0)
					a.reach(r, root, s, at, Vector3(-0.35 * s, 0.35, 0.85), Vector3(-0.8 * s, -0.3, 0), Vector3(s, -0.8, -0.2), 1.0, false)
				else:
					a.reach(r, root, s, Vector3(0.10 * s, 0.78 * H, 0.40 - 0.09 * beat), Vector3(-0.1 * s, 0.85, 0.35), Vector3(-0.1 * s, 0, 1), Vector3(s, -0.8, -0.1), 1.0, false)
			curls(a, 0.92, 0.92)
			if pan:
				a.items.append(["panela", -hand])
				a.items.append(["colher", hand])
				a.jaw_open = 7.0 * (0.5 + 0.5 * sin(t * 3.0))
			r[B.CABECA] *= a.qx(4.0 * sin(t * 5.75))
		"arremessar":
			root = stand(a, r)
			var u := fposmod(pt / 2.3, 1.0)
			var back := hold(minf(u / 0.42, 1.0), 0.6, 0.86)
			var fly := seg(u, 0.36, 0.46) * (1.0 - seg(u, 0.62, 0.95))
			r[B.COLUNA] *= a.qx(-7.0 * back + 14.0 * fly) * a.qy(hand * (-22.0 * back + 24.0 * fly))
			r[B.PEITO] *= a.qy(hand * (-9.0 * back + 10.0 * fly))
			root.z += 0.05 * fly - 0.03 * back
			a.foot(r, root, -hand, -0.07 * H * hand, 0.13)
			a.foot(r, root, hand, 0.075 * H * hand, -0.13, 0.0, 22.0 * fly, 16.0)
			var rest := Vector3(0.17 * hand, 0.55 * H, 0.10)
			var at := rest.lerp(Vector3(0.24 * hand, 0.98 * H, -0.12), back).lerp(Vector3(0.02 * hand, 0.80 * H, 0.56), fly)
			a.reach(r, root, hand, at, Vector3(-0.1 * hand, 0.8, -0.3).lerp(Vector3(0, -0.1, 1), fly), Vector3(0, 0, 1).lerp(Vector3(0, -1, 0.1), fly), Vector3(hand, -0.3, -0.3), maxf(back, fly), false)
			P.put(a, r, root, -hand, G["aberta"], back)
			var grip := lerpf(0.75, 0.05, seg(u, 0.38, 0.42)) if u < 0.9 else 0.3
			curls(a, grip if hand == 1 else a.curl.x, grip if hand == -1 else a.curl.y)
			if u < 0.40 and back > 0.05:
				a.items.append([{"quebrar_copo": "copo", "jogar_comida": "comida"}.get(str(a.act_prop), "almofada"), hand])
		"regar":
			root = stand(a, r)
			var sweep := sin(t * 0.9)
			r[B.COLUNA] *= a.qx(9) * a.qy(8.0 * sweep)
			r[B.CABECA] *= a.qx(12)
			a.reach(r, root, hand, Vector3(0.10 * hand + 0.06 * sweep, 0.60 * H, 0.33), Vector3(-0.1 * hand, -0.15, 1), Vector3(-hand, -0.1, 0), Vector3(hand, -0.6, -0.4), 1.0, false)
			P.put(a, r, root, -hand, G["quadril"])
			curls(a, 0.9 if hand == 1 else 0.22, 0.9 if hand == -1 else 0.22)
			a.items.append(["regador", hand])
		"escrever":
			root = stand(a, r)
			var line := fposmod(t * 0.16, 1.0)
			r[B.COLUNA] *= a.qx(5)
			a.reach(r, root, hand, Vector3(-hand * lerpf(-0.16, 0.12, line) * -1.0, 0.89 * H + 0.012 * sin(t * 9.0) - 0.02 * floorf(fposmod(t * 0.08, 1.0) * 3.0), 0.40 + 0.004 * sin(t * 13.0)), Vector3(-0.35 * hand, 0.45, 0.8), Vector3(-0.7 * hand, -0.5, 0.2), Vector3(hand, -0.8, -0.2), 1.0, false)
			P.put(a, r, root, -hand, G["solta"])
			curls(a, 0.62 if hand == 1 else 0.26, 0.62 if hand == -1 else 0.26)
			a.items.append(["batom_mao", hand])
			r[B.CABECA] *= a.qx(-3) * a.qz(4.0 * hand)
		"chutar":
			root = stand(a, r)
			var u := fposmod(pt / 2.2, 1.0)
			var back := hold(minf(u / 0.40, 1.0), 0.55, 0.85)
			var kick := seg(u, 0.34, 0.44) * (1.0 - seg(u, 0.54, 0.84))
			r[B.COLUNA] *= a.qx(9.0 * back - 9.0 * kick)
			a.foot(r, root, -hand, -0.03 * H * hand, 0.0)
			if back + kick > 0.02:
				a._leg(r, hand, -26.0 * back + 58.0 * kick, 62.0 * back * (1.0 - kick) + 12.0, 20.0 * kick, 4)
			for s: int in [1, -1]:
				a._arm(r, s, (24.0 if s == -hand else -24.0) * (kick - back), 20.0 + 24.0 * maxf(back, kick), 24.0)
		"escutar_porta":
			root = stand(a, r)
			root += Vector3(0, -0.035 * H, 0.03 * H)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.065 * H * s, 0.05 * s)
			r[B.COLUNA] *= a.qx(23) * a.qy(-16.0 * hand)
			r[B.PEITO] *= a.qx(6)
			r[B.CABECA] *= a.qx(-8) * a.qy(-22.0 * hand) * a.qz(8.0 * hand)
			var hd: Transform3D = a.fk(r, root, B.CABECA)
			a.reach(r, root, hand, hd * Vector3(0.10 * hand, 0.01, 0.012), hd.basis * Vector3(-0.1 * hand, 0.85, -0.4), hd.basis * Vector3(-0.35 * hand, 0, 0.9), Vector3(hand, -0.4, 0.2), 1.0, false)
			P.put(a, r, root, -hand, [0.10, 0.70, 0.30, 0, 1, 0.15, 0, 0, 1, 0.05])
			curls(a, 0.18, 0.18)
	if not p in CHAO and p != "correr_lugar" and p != "polichinelo" and p != "pular":
		a._breath(r)
	return root


## Altura do quadril no repouso do esqueleto: `root` é deslocamento em cima dela.
static func _rest_y(a: Object) -> float:
	return (a._rest_root as Vector3).y
