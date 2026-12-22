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
