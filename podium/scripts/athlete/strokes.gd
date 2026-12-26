class_name Strokes
extends RefCounted
## Golpes com as duas mãos num cabo: golfe, beisebol, críquete e hóquei.
## Cada quadro é uma marionete com a chave extra "club": direção do cabo, da mão para a ponta.
## Atleta destro com o alvo em +X (ombro esquerdo para o alvo).

const FEET := {"fl": Vector3(0.25, 0.085, 0), "fr": Vector3(-0.25, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.1, 0, 1)}

const GOLF := [
	[0.0, {"hip": Vector3(0, 0.89, -0.10), "rot": Vector3(0, 0, 0), "spine": Vector3(40, 0, 3), "head": Vector3(8, 0, 0), "hl": Vector3(0.03, 0.80, 0.36), "club": Vector3(0.0, -0.80, 0.52), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.24, 0.085, 0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.38, {"hip": Vector3(-0.03, 0.89, -0.10), "rot": Vector3(0, -15, 0), "spine": Vector3(37, -30, 3), "head": Vector3(8, 40, 0), "hl": Vector3(-0.36, 0.88, 0.28), "club": Vector3(-0.95, -0.1, 0.1), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.24, 0.085, 0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.75, {"hip": Vector3(-0.05, 0.90, -0.08), "rot": Vector3(0, -38, 0), "spine": Vector3(24, -48, 6), "head": Vector3(4, 78, 0), "hl": Vector3(-0.36, 1.48, 0.02), "club": Vector3(0.62, 0.12, -0.72), "fl": Vector3(0.22, 0.10, 0), "fr": Vector3(-0.24, 0.085, 0), "flf": Vector3(0.1, -0.1, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.90, {"hip": Vector3(0.04, 0.88, -0.08), "rot": Vector3(0, 8, 0), "spine": Vector3(34, -34, 8), "head": Vector3(6, 30, 0), "hl": Vector3(-0.26, 0.98, 0.32), "club": Vector3(-0.72, 0.62, -0.18), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.24, 0.10, 0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(0.1, -0.1, 1)}],
	[1.0, {"hip": Vector3(0.08, 0.90, -0.08), "rot": Vector3(0, 30, 0), "spine": Vector3(38, -14, 12), "head": Vector3(6, -12, 0), "hl": Vector3(0.08, 0.80, 0.36), "club": Vector3(-0.04, -0.80, 0.52), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.22, 0.12, 0.02), "flf": Vector3(0.35, 0, 1), "frf": Vector3(0.4, -0.3, 0.8)}],
	[1.12, {"hip": Vector3(0.10, 0.92, -0.06), "rot": Vector3(0, 52, 0), "spine": Vector3(32, 6, 12), "head": Vector3(6, -30, 0), "hl": Vector3(0.46, 0.98, 0.34), "club": Vector3(0.92, -0.12, 0.25), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.18, 0.15, 0.04), "flf": Vector3(0.4, 0, 1), "frf": Vector3(0.7, -0.5, 0.6)}],
	[1.45, {"hip": Vector3(0.14, 0.95, -0.02), "rot": Vector3(0, 82, 0), "spine": Vector3(2, 24, 2), "head": Vector3(0, -14, 0), "hl": Vector3(0.26, 1.58, -0.10), "club": Vector3(-0.75, -0.35, -0.55), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.12, 0.19, 0.04), "flf": Vector3(0.6, 0, 1), "frf": Vector3(0.9, -0.8, 0.3)}],
	[2.6, {"hip": Vector3(0.14, 0.95, -0.02), "rot": Vector3(0, 84, 0), "spine": Vector3(0, 22, 0), "head": Vector3(0, -14, 0), "hl": Vector3(0.30, 1.50, -0.06), "club": Vector3(-0.70, -0.45, -0.55), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.12, 0.19, 0.04), "flf": Vector3(0.6, 0, 1), "frf": Vector3(0.9, -0.8, 0.3)}],
]
const BAT := [
	[0.0, {"hip": Vector3(-0.08, 0.84, 0), "rot": Vector3(0, -8, 0), "spine": Vector3(16, -18, 0), "head": Vector3(0, 80, 0), "hl": Vector3(-0.24, 1.32, 0.18), "club": Vector3(-0.25, 0.85, -0.45), "fl": Vector3(0.34, 0.085, 0), "fr": Vector3(-0.34, 0.085, 0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.26, {"hip": Vector3(-0.12, 0.83, 0), "rot": Vector3(0, -20, 0), "spine": Vector3(16, -28, 0), "head": Vector3(0, 98, 0), "hl": Vector3(-0.36, 1.36, 0.08), "club": Vector3(-0.05, 0.75, -0.65), "fl": Vector3(0.36, 0.16, 0.02), "fr": Vector3(-0.34, 0.085, 0), "flf": Vector3(0.4, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.40, {"hip": Vector3(0.02, 0.82, 0), "rot": Vector3(0, 20, 0), "spine": Vector3(16, -26, 4), "head": Vector3(4, 55, 0), "hl": Vector3(-0.14, 1.14, 0.32), "club": Vector3(-0.95, 0.30, -0.1), "fl": Vector3(0.46, 0.085, 0.0), "fr": Vector3(-0.32, 0.11, 0.02), "flf": Vector3(0.7, 0, 1), "frf": Vector3(0.3, -0.2, 1)}],
	[0.48, {"hip": Vector3(0.06, 0.83, 0), "rot": Vector3(0, 55, 0), "spine": Vector3(16, 0, 6), "head": Vector3(8, 0, 0), "hl": Vector3(0.24, 1.02, 0.46), "club": Vector3(0.25, -0.02, 0.95), "fl": Vector3(0.46, 0.085, 0.0), "fr": Vector3(-0.28, 0.14, 0.04), "flf": Vector3(0.8, 0, 1), "frf": Vector3(0.7, -0.5, 0.7)}],
	[0.58, {"hip": Vector3(0.08, 0.84, 0), "rot": Vector3(0, 78, 0), "spine": Vector3(12, 18, 4), "head": Vector3(4, -30, 0), "hl": Vector3(0.44, 1.18, 0.20), "club": Vector3(0.85, 0.15, -0.5), "fl": Vector3(0.46, 0.085, 0.0), "fr": Vector3(-0.26, 0.16, 0.05), "flf": Vector3(0.8, 0, 1), "frf": Vector3(0.9, -0.6, 0.5)}],
	[0.85, {"hip": Vector3(0.08, 0.88, 0), "rot": Vector3(0, 88, 0), "spine": Vector3(4, 34, 0), "head": Vector3(0, -34, 0), "hl": Vector3(0.24, 1.48, -0.16), "club": Vector3(-0.55, 0.25, -0.75), "fl": Vector3(0.46, 0.085, 0.0), "fr": Vector3(-0.24, 0.17, 0.05), "flf": Vector3(0.8, 0, 1), "frf": Vector3(0.9, -0.6, 0.4)}],
	[1.6, {"hip": Vector3(0.08, 0.90, 0), "rot": Vector3(0, 86, 0), "spine": Vector3(4, 28, 0), "head": Vector3(0, -30, 0), "hl": Vector3(0.24, 1.40, -0.14), "club": Vector3(-0.50, 0.10, -0.75), "fl": Vector3(0.46, 0.085, 0.0), "fr": Vector3(-0.24, 0.17, 0.05), "flf": Vector3(0.8, 0, 1), "frf": Vector3(0.9, -0.6, 0.4)}],
]
const CRICKET := [
	[0.0, {"hip": Vector3(-0.02, 0.82, -0.04), "rot": Vector3(0, 0, 0), "spine": Vector3(32, 0, 0), "head": Vector3(-6, 82, 0), "hl": Vector3(-0.06, 0.88, 0.30), "club": Vector3(-0.35, -0.9, -0.05), "fl": Vector3(0.18, 0.085, 0), "fr": Vector3(-0.2, 0.085, 0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.24, {"hip": Vector3(-0.04, 0.84, -0.04), "rot": Vector3(0, -12, 0), "spine": Vector3(24, -20, 0), "head": Vector3(-4, 100, 0), "hl": Vector3(-0.32, 1.16, 0.22), "club": Vector3(-0.62, 0.68, -0.2), "fl": Vector3(0.30, 0.16, 0.05), "fr": Vector3(-0.2, 0.085, 0), "flf": Vector3(0.6, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.40, {"hip": Vector3(0.18, 0.76, 0.02), "rot": Vector3(0, 20, 0), "spine": Vector3(34, -10, 8), "head": Vector3(4, 45, 0), "hl": Vector3(0.04, 0.92, 0.36), "club": Vector3(-0.75, -0.6, 0.05), "fl": Vector3(0.56, 0.085, 0.08), "fr": Vector3(-0.2, 0.11, 0), "flf": Vector3(0.9, 0, 0.6), "frf": Vector3(0.2, -0.2, 1)}],
	[0.47, {"hip": Vector3(0.24, 0.76, 0.02), "rot": Vector3(0, 32, 0), "spine": Vector3(36, 0, 10), "head": Vector3(6, 20, 0), "hl": Vector3(0.42, 0.86, 0.36), "club": Vector3(-0.05, -1.0, 0.12), "fl": Vector3(0.58, 0.085, 0.08), "fr": Vector3(-0.2, 0.13, 0), "flf": Vector3(0.9, 0, 0.6), "frf": Vector3(0.4, -0.3, 1)}],
	[0.58, {"hip": Vector3(0.26, 0.78, 0.02), "rot": Vector3(0, 50, 0), "spine": Vector3(26, 10, 8), "head": Vector3(0, -10, 0), "hl": Vector3(0.74, 1.12, 0.26), "club": Vector3(0.95, 0.1, 0.0), "fl": Vector3(0.58, 0.085, 0.08), "fr": Vector3(-0.18, 0.15, 0), "flf": Vector3(0.9, 0, 0.6), "frf": Vector3(0.7, -0.4, 0.8)}],
	[0.85, {"hip": Vector3(0.26, 0.82, 0.02), "rot": Vector3(0, 70, 0), "spine": Vector3(8, 20, 2), "head": Vector3(0, -20, 0), "hl": Vector3(0.52, 1.55, 0.02), "club": Vector3(-0.35, 0.6, -0.6), "fl": Vector3(0.58, 0.085, 0.08), "fr": Vector3(-0.16, 0.16, 0), "flf": Vector3(0.9, 0, 0.6), "frf": Vector3(0.9, -0.5, 0.6)}],
	[1.6, {"hip": Vector3(0.26, 0.84, 0.02), "rot": Vector3(0, 70, 0), "spine": Vector3(8, 18, 2), "head": Vector3(0, -20, 0), "hl": Vector3(0.52, 1.50, 0.04), "club": Vector3(-0.35, 0.5, -0.6), "fl": Vector3(0.58, 0.085, 0.08), "fr": Vector3(-0.16, 0.16, 0), "flf": Vector3(0.9, 0, 0.6), "frf": Vector3(0.9, -0.5, 0.6)}],
]
const HOCKEY := [
	[0.0, {"hip": Vector3(0, 0.76, -0.06), "spine": Vector3(48, 0, 0), "head": Vector3(-20, 10, 0), "hl": Vector3(-0.02, 0.86, 0.38), "club": Vector3(0.0, -0.78, 0.5), "fl": Vector3(0.22, 0.085, 0), "fr": Vector3(-0.24, 0.085, 0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.22, {"hip": Vector3(-0.05, 0.78, -0.06), "rot": Vector3(0, -25, 0), "spine": Vector3(40, -35, 0), "head": Vector3(-10, 60, 0), "hl": Vector3(-0.40, 1.02, 0.18), "club": Vector3(-0.85, 0.45, -0.25), "fl": Vector3(0.22, 0.085, 0), "fr": Vector3(-0.24, 0.085, 0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.36, {"hip": Vector3(0.08, 0.72, -0.04), "rot": Vector3(0, 25, 0), "spine": Vector3(50, -5, 8), "head": Vector3(-10, 0, 0), "hl": Vector3(0.10, 0.80, 0.38), "club": Vector3(0.0, -0.78, 0.5), "fl": Vector3(0.36, 0.085, 0), "fr": Vector3(-0.24, 0.12, 0), "flf": Vector3(0.6, 0, 1), "frf": Vector3(0.3, -0.3, 1)}],
	[0.50, {"hip": Vector3(0.12, 0.78, -0.02), "rot": Vector3(0, 60, 0), "spine": Vector3(34, 10, 6), "head": Vector3(-10, -20, 0), "hl": Vector3(0.54, 1.00, 0.24), "club": Vector3(0.9, 0.15, 0.1), "fl": Vector3(0.36, 0.085, 0), "fr": Vector3(-0.2, 0.15, 0), "flf": Vector3(0.7, 0, 1), "frf": Vector3(0.7, -0.5, 0.8)}],
	[1.0, {"hip": Vector3(0.10, 0.84, -0.02), "rot": Vector3(0, 50, 0), "spine": Vector3(24, 5, 2), "head": Vector3(-10, -10, 0), "hl": Vector3(0.40, 1.00, 0.26), "club": Vector3(0.6, -0.4, 0.3), "fl": Vector3(0.36, 0.085, 0), "fr": Vector3(-0.2, 0.13, 0), "flf": Vector3(0.7, 0, 1), "frf": Vector3(0.6, -0.4, 0.8)}],
]


## Amostra o golpe no tempo t, já na escala do atleta, com as duas mãos no cabo.
static func pose(a: Athlete, keys: Array, t: float, gap := 0.10) -> Dictionary:
	return fix(a, Athlete.sample_keys(keys, t), gap)


static func fix(a: Athlete, r: Dictionary, gap := 0.10) -> Dictionary:
	var k := a.hip_h / 0.95
	for n: String in ["hip", "hl", "fl", "fr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) * k
	var c := (r["club"] as Vector3).normalized()
	var hl: Vector3 = r["hl"]
	r["hr"] = hl + c * gap
	var yaw := atan2(hl.x, maxf(hl.z, 0.02))
	for s in 2:
		var n := Vector3(-1 if s == 0 else 1, 0, 0).rotated(Vector3.UP, yaw)
		n = (n - c * n.dot(c)).normalized()
		var f := c.cross(n) if s == 0 else n.cross(c)
		r["hlf" if s == 0 else "hrf"] = f
		r["hln" if s == 0 else "hrn"] = n
	r["club"] = c
	return r


## Espelha uma pose já acertada por fix(): canhoto, com o alvo em -X.
static func mirror(r: Dictionary) -> Dictionary:
	var out := {}
	const SWAP := {"hl": "hr", "hr": "hl", "fl": "fr", "fr": "fl"}
	for k: String in r:
		var n: String = k
		for pre: String in SWAP:
			if k.begins_with(pre):
				n = str(SWAP[pre]) + k.substr(2)
		if r[k] is Vector3:
			var v: Vector3 = r[k]
			# ângulos: inclinar para a frente fica, girar e tombar trocam de sinal
			out[n] = Vector3(v.x, -v.y, -v.z) if k in ["rot", "spine", "head"] else Vector3(-v.x, v.y, v.z)
		else:
			out[n] = r[k]
	return out


## Põe o taco (cabo na origem, ponta em +Z, face de batida em +X) nas mãos da pose r.
static func place(node: Node3D, r: Dictionary, roll := 0.0) -> void:
	var c: Vector3 = r["club"]
	var hl: Vector3 = r["hl"]
	var up := Vector3.UP if absf(c.y) < 0.95 else Vector3(1, 0, 0)
	var x := up.cross(c).normalized()
	if absf(c.y) > 0.5:
		x = Vector3(1, 0, 0)
		x = (x - c * x.dot(c)).normalized()
	node.transform = Transform3D(Basis(x, c.cross(x), c) * Basis(Vector3(0, 0, 1), roll), hl - c * 0.06)


# ------------------------------------------------------------------ uma mão (raquetes)

## Quadros com "rk" (direção da raquete) e "rf" (para onde a palma aponta). Contato em t = 0.35.
const LEGS := {"fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.085, -0.06), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
## Direita: base semiaberta (pés afastados, o peso carrega na perna de trás), giro de ombros com o braço esquerdo
## apontando a bola, raquete atrás com a cabeça alta; o quadril puxa o tronco e a batida sai à frente do corpo;
## a raquete termina por cima do ombro esquerdo, com o calcanhar de trás girando na ponta do pé.
const FOREHAND := [
	[0.0, {"hip": Vector3(0, 0.82, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.10, 1.04, 0.38), "hr": Vector3(-0.12, 1.02, 0.36), "rk": Vector3(0.25, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.28, 0.085, 0.04), "fr": Vector3(-0.28, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.18, {"hip": Vector3(-0.07, 0.78, -0.02), "rot": Vector3(0, -38, 0), "spine": Vector3(14, -42, 0), "head": Vector3(0, 64, 0), "hl": Vector3(0.02, 1.22, 0.48), "hr": Vector3(-0.58, 1.18, -0.30), "hrp": Vector3(-1, -0.2, -0.3), "rk": Vector3(-0.30, 0.80, -0.50), "rf": Vector3(-0.75, 0.0, 0.6), "fl": Vector3(0.24, 0.085, 0.20), "fr": Vector3(-0.32, 0.085, -0.06), "flf": Vector3(0.6, 0, 0.8), "frf": Vector3(-0.6, 0, 0.8)}],
	[0.35, {"hip": Vector3(-0.01, 0.82, 0.06), "rot": Vector3(2, 4, 0), "spine": Vector3(14, 8, 0), "head": Vector3(6, 0, 0), "hl": Vector3(0.30, 1.14, 0.24), "hr": Vector3(-0.50, 0.98, 0.44), "rk": Vector3(-1, 0.10, 0.12), "rf": Vector3(0, 0.05, 1), "fl": Vector3(0.24, 0.085, 0.20), "fr": Vector3(-0.30, 0.10, -0.04), "flf": Vector3(0.5, 0, 0.9), "frf": Vector3(-0.3, -0.3, 1)}],
	[0.52, {"hip": Vector3(0.03, 0.85, 0.10), "rot": Vector3(2, 32, 0), "spine": Vector3(10, 40, 0), "head": Vector3(4, -40, 0), "hl": Vector3(0.36, 1.18, 0.06), "hr": Vector3(0.28, 1.48, 0.26), "rk": Vector3(0.5, 0.45, -0.7), "rf": Vector3(0.6, -0.5, 0.4), "fl": Vector3(0.24, 0.085, 0.20), "fr": Vector3(-0.24, 0.16, 0.02), "flf": Vector3(0.5, 0, 0.9), "frf": Vector3(0.6, -0.7, 0.6)}],
	[0.85, {"hip": Vector3(0, 0.83, 0.04), "spine": Vector3(16, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.10, 1.06, 0.38), "hr": Vector3(-0.10, 1.04, 0.36), "rk": Vector3(0.25, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.28, 0.085, 0.06), "fr": Vector3(-0.28, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
]
## Esquerda de uma mão: o pé direito cruza à frente (base fechada), as costas quase viradas para a rede, a mão
## esquerda segura o colo da raquete atrás; a batida sai à frente do pé direito e o braço termina alto e aberto,
## com a mão esquerda abrindo para trás para segurar o giro.
const BACKHAND := [
	[0.0, {"hip": Vector3(0, 0.82, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.10, 1.04, 0.38), "hr": Vector3(-0.12, 1.02, 0.36), "rk": Vector3(0.25, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.28, 0.085, 0.04), "fr": Vector3(-0.28, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.18, {"hip": Vector3(0.05, 0.78, -0.02), "rot": Vector3(0, 42, 0), "spine": Vector3(16, 44, 0), "head": Vector3(0, -70, 0), "hl": Vector3(0.50, 1.12, -0.16), "hr": Vector3(0.44, 1.04, -0.04), "rk": Vector3(0.35, 0.7, -0.6), "rf": Vector3(0.6, 0.0, -0.8), "fl": Vector3(0.30, 0.085, -0.04), "fr": Vector3(-0.06, 0.085, 0.34), "flf": Vector3(0.8, 0, 0.6), "frf": Vector3(0.5, 0, 0.9)}],
	[0.35, {"hip": Vector3(0.0, 0.82, 0.06), "rot": Vector3(0, 18, 0), "spine": Vector3(12, 8, 0), "head": Vector3(6, -14, 0), "hl": Vector3(0.44, 1.02, -0.20), "hr": Vector3(0.36, 0.98, 0.50), "rk": Vector3(1, 0.10, 0.18), "rf": Vector3(0, 0.0, -1), "fl": Vector3(0.30, 0.10, -0.04), "fr": Vector3(-0.06, 0.085, 0.36), "flf": Vector3(0.7, -0.2, 0.8), "frf": Vector3(0.3, 0, 1)}],
	[0.52, {"hip": Vector3(-0.02, 0.85, 0.10), "rot": Vector3(-2, -4, 0), "spine": Vector3(4, -16, 0), "head": Vector3(4, 10, 0), "hl": Vector3(0.62, 1.10, -0.30), "hr": Vector3(-0.30, 1.50, 0.40), "rk": Vector3(-0.5, 0.8, 0.0), "rf": Vector3(-0.5, -0.3, -0.6), "fl": Vector3(0.28, 0.14, -0.02), "fr": Vector3(-0.06, 0.085, 0.36), "flf": Vector3(0.4, -0.5, 1), "frf": Vector3(0.2, 0, 1)}],
	[0.85, {"hip": Vector3(0, 0.83, 0.04), "spine": Vector3(16, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.10, 1.06, 0.38), "hr": Vector3(-0.10, 1.04, 0.36), "rk": Vector3(0.25, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.28, 0.085, 0.06), "fr": Vector3(-0.28, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
]
const SMASH := [
	[0.0, {"hip": Vector3(0, 0.90, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.12, 1.08, 0.40), "hr": Vector3(-0.12, 1.06, 0.36), "rk": Vector3(0.1, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.12, 0.085, 0.22), "fr": Vector3(-0.18, 0.085, -0.18), "flf": Vector3(-0.3, 0, 1), "frf": Vector3(-0.8, 0, 0.6)}],
	[0.20, {"hip": Vector3(-0.02, 0.84, -0.04), "rot": Vector3(0, -34, 0), "spine": Vector3(-14, -24, 4), "head": Vector3(-14, 40, 0), "hl": Vector3(0.14, 1.90, 0.30), "hr": Vector3(-0.46, 1.52, -0.26), "hrp": Vector3(-1, 0.3, -0.4), "rk": Vector3(0.1, -0.35, -0.9), "rf": Vector3(-0.5, 0.6, 0.3), "fl": Vector3(0.12, 0.085, 0.24), "fr": Vector3(-0.20, 0.085, -0.20), "flf": Vector3(-0.3, 0, 1), "frf": Vector3(-0.8, 0, 0.6)}],
	[0.35, {"hip": Vector3(0.02, 0.98, 0.06), "rot": Vector3(0, 0, 0), "spine": Vector3(-4, 6, 8), "head": Vector3(-16, 0, 0), "hl": Vector3(0.28, 1.20, 0.26), "hr": Vector3(-0.18, 2.02, 0.20), "hrp": Vector3(-1, 0.2, 0.2), "rk": Vector3(0.08, 1.0, 0.12), "rf": Vector3(0.0, -0.15, 1), "fl": Vector3(0.12, 0.14, 0.26), "fr": Vector3(-0.16, 0.18, -0.16), "flf": Vector3(0, -0.6, 1), "frf": Vector3(-0.2, -0.7, 1)}],
	[0.55, {"hip": Vector3(0.02, 0.86, 0.16), "rot": Vector3(0, 26, 0), "spine": Vector3(34, 18, 0), "head": Vector3(-8, -20, 0), "hl": Vector3(0.26, 1.02, 0.30), "hr": Vector3(0.26, 0.82, 0.52), "rk": Vector3(0.45, -0.6, 0.4), "rf": Vector3(0.5, -0.5, -0.5), "fl": Vector3(0.12, 0.085, 0.36), "fr": Vector3(-0.14, 0.18, -0.10), "flf": Vector3(0, 0, 1), "frf": Vector3(-0.1, -0.7, 1)}],
	[0.95, {"hip": Vector3(0, 0.86, 0.06), "spine": Vector3(16, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.10, 1.06, 0.38), "hr": Vector3(-0.10, 1.04, 0.36), "rk": Vector3(0.25, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
]


## Saque do tênis. De lado para a rede (ombro esquerdo à frente), as mãos se separam juntas: a esquerda sobe e solta
## a bola bem alta, a direita leva a raquete para trás e para cima (posição de troféu, joelhos dobrados e costas em
## arco); a raquete cai atrás das costas, as pernas empurram, o braço estica e bate no alto à frente, e a raquete
## termina do lado esquerdo do corpo, com a perna de trás subindo. Preparo de 0 a 0.35 (o esporte estica no tempo
## do saque), contato em 0.35.
const SERVE := [
	[0.0, {"hip": Vector3(0, 0.86, 0), "rot": Vector3(0, -62, 0), "spine": Vector3(10, -6, 0), "head": Vector3(-6, 60, 0), "hl": Vector3(0.10, 1.06, 0.40), "hr": Vector3(-0.06, 1.02, 0.36), "rk": Vector3(0.6, 0.3, 0.6), "rf": Vector3(0, 0.3, 1), "fl": Vector3(0.12, 0.085, 0.20), "fr": Vector3(-0.22, 0.085, -0.14), "flf": Vector3(0.7, 0, 0.7), "frf": Vector3(-0.1, 0, 1)}],
	[0.1, {"hip": Vector3(0, 0.84, -0.02), "rot": Vector3(0, -68, 0), "spine": Vector3(8, -10, 0), "head": Vector3(-14, 64, 0), "hl": Vector3(0.20, 1.36, 0.36), "hr": Vector3(-0.42, 0.78, -0.24), "rk": Vector3(-0.3, -0.6, -0.7), "rf": Vector3(-0.6, 0, 0.7), "fl": Vector3(0.12, 0.085, 0.20), "fr": Vector3(-0.22, 0.085, -0.14), "flf": Vector3(0.7, 0, 0.7), "frf": Vector3(-0.1, 0, 1)}],
	[0.2, {"hip": Vector3(0.02, 0.76, -0.04), "rot": Vector3(-6, -72, 0), "spine": Vector3(-18, -10, 4), "head": Vector3(-40, 62, 0), "hl": Vector3(0.16, 2.06, 0.34), "hr": Vector3(-0.44, 1.56, -0.26), "hrp": Vector3(-1, 0.3, -0.4), "rk": Vector3(-0.1, 0.9, -0.3), "rf": Vector3(-0.8, 0, 0.4), "fl": Vector3(0.12, 0.085, 0.20), "fr": Vector3(-0.08, 0.085, 0.02), "flf": Vector3(0.7, 0, 0.7), "frf": Vector3(0.4, 0, 1)}],
	[0.29, {"hip": Vector3(0.02, 0.86, 0.02), "rot": Vector3(-4, -54, 0), "spine": Vector3(-14, -4, 6), "head": Vector3(-44, 48, 0), "hl": Vector3(0.26, 1.42, 0.30), "hr": Vector3(-0.32, 1.60, -0.20), "hrp": Vector3(-1, 0.5, -0.2), "rk": Vector3(0.1, -0.9, -0.35), "rf": Vector3(-0.9, 0, -0.2), "fl": Vector3(0.12, 0.10, 0.20), "fr": Vector3(-0.08, 0.11, 0.02), "flf": Vector3(0.7, -0.3, 0.7), "frf": Vector3(0.4, -0.4, 1)}],
	[0.35, {"hip": Vector3(0.02, 0.98, 0.10), "rot": Vector3(8, -14, 0), "spine": Vector3(6, 6, 8), "head": Vector3(-40, 10, 0), "hl": Vector3(0.28, 1.16, 0.22), "hr": Vector3(-0.14, 2.24, 0.34), "hrp": Vector3(-1, 0.2, 0.3), "rk": Vector3(0.05, 1, 0.25), "rf": Vector3(0, -0.2, 1), "fl": Vector3(0.12, 0.16, 0.22), "fr": Vector3(-0.10, 0.22, -0.02), "flf": Vector3(0.6, -0.8, 0.6), "frf": Vector3(0.3, -0.8, 1)}],
	[0.5, {"hip": Vector3(0.02, 0.86, 0.30), "rot": Vector3(16, 16, 0), "spine": Vector3(32, 24, 0), "head": Vector3(-20, -14, 0), "hl": Vector3(0.26, 1.02, 0.14), "hr": Vector3(0.34, 1.02, 0.44), "rk": Vector3(0.5, -0.8, 0.1), "rf": Vector3(0.3, -0.3, -0.8), "fl": Vector3(0.12, 0.085, 0.40), "fr": Vector3(-0.18, 0.36, -0.18), "flf": Vector3(0.3, 0, 1), "frf": Vector3(0, -0.7, 0.5)}],
	[0.8, {"hip": Vector3(0, 0.85, 0.24), "spine": Vector3(16, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.10, 1.06, 0.60), "hr": Vector3(-0.10, 1.04, 0.58), "rk": Vector3(0.25, 0.8, 0.5), "rf": Vector3(1, 0, 0), "fl": Vector3(0.24, 0.085, 0.30), "fr": Vector3(-0.24, 0.085, 0.20), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
]


## Golpe de uma mão no tempo t. contact (opcional): ponto do atleta onde a raquete encontra a bola;
## L é a distância da palma ao centro da raquete.
static func one(a: Athlete, keys: Array, t: float, contact: Variant = null, L := 0.5) -> Dictionary:
	var r := Athlete.sample_keys(keys, t).duplicate()
	var k := a.hip_h / 0.95
	for n: String in ["hip", "hl", "hr", "fl", "fr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) * k
	var c := (r["rk"] as Vector3).normalized()
	if contact != null:
		var w := 1.0 - smoothstep(0.0, 0.17, absf(t - 0.35))
		var want: Vector3 = (contact as Vector3) - c * L
		r["hr"] = (r["hr"] as Vector3).lerp(want, w)
	var f0: Vector3 = r["rf"]
	var n := (f0 - c * f0.dot(c)).normalized()
	r["hrn"] = n
	r["hrf"] = n.cross(c)
	return r
