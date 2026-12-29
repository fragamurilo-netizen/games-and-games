extends RefCounted
## Contatos do ciclista. Tudo em metros no espaço do quadro até a
## última transformação, que também acompanha o chicote no BMX.
const Bn = preload("res://scripts/athlete/bones.gd")


## Durante o voo, nivele os pedais pelo caminho mais curto. Guarde a
## fase nova para que a primeira pedalada comece no mesmo apoio.
static func coast(phase: float, dt: float) -> float:
	var flat := 0.25 + 0.5 * roundf((phase - 0.25) * 2.0)
	return move_toward(phase, flat, 1.45 * dt)


## O eixo do pedal passa logo atrás dos metatarsos. A posição do
## tornozelo depende do pé desta pessoa e do ângulo da plataforma.
static func contact(a: Athlete, side: int) -> Vector3:
	var ankle: Vector3 = a.gp[Bn.PE_E if side == 0 else Bn.PE_D]
	var toe: Vector3 = a.gp[Bn.DEDOS_PE_E if side == 0 else Bn.DEDOS_PE_D]
	return Vector3(toe.x - ankle.x, -ankle.y, (toe.z - ankle.z) * 0.91)


## Depois da linha, com a bicicleta no embalo. Quem vence solta o guidão, ergue o tronco e abre os braços; no pódio, um punho no ar;
## os outros deixam a cabeça cair e respiram. t: segundos desde a chegada; nota: de -1 a 1. Mexe no rig de `cycle` já pronto.
static func chegada(a: Athlete, r: Dictionary, t: float, nota: float) -> void:
	var k := a.hip_h / 0.95
	var hip: Vector3 = r["hip"]
	if nota >= 0.7:
		var w := smoothstep(0.25, 0.75, t) * (1.0 - smoothstep(3.6, 4.6, t))
		var abre := smoothstep(0.9, 1.6, t)
		var soco := maxf(0.0, sin((t - 0.6) * 5.6)) * (1.0 - smoothstep(1.4, 2.0, t))
		r["rot"] = (r["rot"] as Vector3).lerp(Vector3(6, 0, 0), w)
		r["spine"] = (r["spine"] as Vector3).lerp(Vector3(-5, 0, 0), w)
		r["head"] = (r["head"] as Vector3).lerp(Vector3(-13, 0, 0), w)
		r["hip"] = hip.lerp(hip + Vector3(0, 0, -0.05), w)
		for i in 2:
			var sg := 1.0 if i == 0 else -1.0
			var l := "hl" if i == 0 else "hr"
			r[l] = (r[l] as Vector3).lerp(hip + Vector3(sg * lerpf(0.34, 0.52, abre), 0.92 + 0.10 * soco - 0.06 * abre, 0.06) * k, w)
			r[l + "p"] = (r[l + "p"] as Vector3).lerp(Vector3(sg, -0.5, 0.1), w)
			r[l + "f"] = (r[l + "f"] as Vector3).lerp(Vector3(sg * 0.35, 1, 0), w)
			r[l + "n"] = (r[l + "n"] as Vector3).lerp(Vector3(0, 0, 1), w)
			a.grip[i] = lerpf(a.grip[i], 0.95 if abre < 0.5 else 0.15, w)
	elif nota >= 0.4:
		var w := smoothstep(0.5, 0.85, t) * (1.0 - smoothstep(1.6, 2.2, t))
		var soco := maxf(0.0, sin((t - 0.6) * 6.4))
		r["rot"] = (r["rot"] as Vector3).lerp((r["rot"] as Vector3) * 0.6, w)
		r["hr"] = (r["hr"] as Vector3).lerp(hip + Vector3(-0.32, 0.66 + 0.14 * soco, 0.24) * k, w)
		r["hrp"] = (r["hrp"] as Vector3).lerp(Vector3(-0.8, -0.8, -0.2), w)
		r["hrf"] = (r["hrf"] as Vector3).lerp(Vector3(0.1, 1, 0.1), w)
		r["hrn"] = (r["hrn"] as Vector3).lerp(Vector3(0.6, 0, -1), w)
		a.grip[1] = lerpf(a.grip[1], 1.0, w)
	else:
		var w := smoothstep(0.5, 1.4, t)
		r["head"] = (r["head"] as Vector3) + Vector3(34.0 + 3.0 * sin(t * 3.6), 0, 0) * w
		r["spine"] = (r["spine"] as Vector3) + Vector3(7.0 + 3.0 * sin(t * 3.6), 0, 0) * w


static func cycle(a: Athlete, phase: float, kind: String, stand: float, aero: float, frame := Basis.IDENTITY) -> Dictionary:
	var model: Dictionary = Gear.BIKES[kind]
	var r := Moves.bike(a, phase, model, stand, aero)
	var trail := kind in ["bmx", "mtb"]
	var stroke := sin(TAU * phase)
	var drive := smoothstep(0.0, 1.0, stand)
	var bar: Vector3 = model["bar"]
	var sway := stroke * (0.009 + 0.015 * drive)
	# Quadril sobre o selim no plano. Ao sair do selim, o ombro do
	# apoio avança e a cabeça compensa a pequena rotação do tórax.
	r.hip.x = sway
	r.hip.y -= 0.015 + 0.007 * absf(stroke)
	r.hip.z -= 0.115 * drive
	r.spine += Vector3(0.0, stroke * (1.25 + drive * 2.8), -stroke * (1.3 + drive * 3.2))
	r.head += Vector3(0.0, -r.spine.y * 0.68, -r.spine.z * 0.58)
	r.sh = Vector2(-2.0 + stroke * 1.8, -2.0 - stroke * 1.8)
	for i in 2:
		var sign_x := 1.0 if i == 0 else -1.0
		var foot := "fl" if i == 0 else "fr"
		var hand := "hl" if i == 0 else "hr"
		var platform := Gear.pedal(kind, phase, i)
		r[foot] = frame * (platform * (Vector3.UP * 0.009 - contact(a, i)))
		r[foot + "f"] = frame * platform.basis.z
		r[foot + "p"] = frame * Vector3(sign_x * (0.13 if trail else 0.075), 0.24, 1)
		# O guidão reto recebe a palma por cima. Na pista e na estrada
		# a mão entra na curva da barra conforme o ciclista se abaixa.
		var grip := Vector3((bar.x - 0.046) * sign_x, bar.y + 0.022, bar.z - 0.005)
		if not trail:
			var drop := smoothstep(0.24, 0.91, aero)
			grip = Vector3(bar.x * sign_x, bar.y + 0.069 - 0.148 * drop, bar.z + 0.022 + 0.039 * sin(PI * drop))
		r[hand] = frame * grip
		r[hand + "p"] = frame * Vector3(sign_x * (0.57 if trail else 0.29), -0.36, -0.88)
		r[hand + "f"] = frame * Vector3(-0.08 * sign_x, -0.52, 0.93)
		r[hand + "n"] = frame * Vector3(-sign_x * (0.18 if trail else 0.67), -0.92, -0.32)
		a.grip[i] = 0.82 if trail else 0.77
	return r


# ------------------------------------------------------------------ pista e contrarrelógio

## Os dois braços do extensor e os apoios de antebraço, no espaço da bicicleta.
static func extensor(kind: String) -> Node3D:
	var bar: Vector3 = Gear.BIKES[kind]["bar"]
	var g := Build.new()
	g.color(Color("#17191f"), 0.35)
	for s: float in [-1.0, 1.0]:
		g.tube([Vector3(0.085 * s, bar.y + 0.075, bar.z - 0.09), Vector3(0.06 * s, bar.y + 0.09, bar.z + 0.10), Vector3(0.045 * s, bar.y + 0.13, bar.z + 0.30)], 0.011, 8)
		g.cyl(Vector3(0.085 * s, bar.y + 0.045, bar.z - 0.06), Vector3(0.085 * s, bar.y + 0.085, bar.z - 0.06), 0.012, 8)
	g.color(Color("#2a2d35"), 0.85).mat("espuma")
	for s: float in [-1.0, 1.0]:
		g.box(Vector3(0.095 * s, bar.y + 0.094, bar.z - 0.07), Vector3(0.095, 0.018, 0.12), Basis.IDENTITY, 0.008)
	var n := g.node()
	n.name = "Extensor"
	return n


## Antebraços nos apoios, mãos juntas na ponta do extensor, cabeça baixa entre os ombros. k: 0 a 1.
static func clipe(a: Athlete, r: Dictionary, kind: String, k: float) -> void:
	var bar: Vector3 = Gear.BIKES[kind]["bar"]
	r["rot"] = (r["rot"] as Vector3) + Vector3(5.0 * k, 0, 0)
	r["head"] = (r["head"] as Vector3) + Vector3(-3.0 * k, 0, 0)
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0
		var h := "hl" if i == 0 else "hr"
		r[h] = (r[h] as Vector3).lerp(Vector3(0.050 * sx, bar.y + 0.135, bar.z + 0.235), k)
		r[h + "p"] = (r[h + "p"] as Vector3).lerp(Vector3(0.22 * sx, -1.0, -0.25), k)
		r[h + "f"] = (r[h + "f"] as Vector3).lerp(Vector3(-0.05 * sx, 0.18, 1.0), k)
		r[h + "n"] = (r[h + "n"] as Vector3).lerp(Vector3(-sx, -0.12, 0.0), k)
		a.grip[i] = lerpf(a.grip[i], 0.86, k)


## As mãos seguem o guidão virado.
static func vira(r: Dictionary, kind: String, ang: float) -> void:
	var e := Gear.eixo_direcao(kind)
	var o: Vector3 = e[0]
	var b := Basis(e[1] as Vector3, ang)
	for h: String in ["hl", "hr"]:
		r[h] = o + b * ((r[h] as Vector3) - o)
		r[h + "f"] = b * (r[h + "f"] as Vector3)
		r[h + "n"] = b * (r[h + "n"] as Vector3)
