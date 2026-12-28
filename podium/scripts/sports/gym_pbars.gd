class_name GymPBars
extends GymSwing
## Barras paralelas (masculino): embalo em apoio, em suspensão e nas axilas, com piruetas na parada, largadas com retomada e
## saída. A lógica é a de GymSwing; o comprimento do pêndulo muda com o apoio.

const Bn := preload("res://scripts/athlete/bones.gd")
const BY := 2.022                  # palma em cima da barra (barra a 2,00 m do piso)
const BX := 0.24                   # metade da distância entre as barras

const LISTA := [
	["Embalo em apoio", "emb", [
		["Parada com meia pirueta", 0.2, 1.2, {"ap": "apoio", "tw": 180.0, "seg": 0.5}],
		["Parada com pirueta", 0.3, 1.0, {"ap": "apoio", "tw": 360.0, "seg": 0.5}],
		["Pirueta e meia num braço só", 0.4, 0.84, {"ap": "apoio", "tw": 540.0, "seg": 0.5}]]],
	["Suspensão", "emb", [
		["Balanço por baixo à parada", 0.2, 1.2, {"ap": "susp", "seg": 0.5, "sg": -1.0}],
		["Gigante à parada com meia pirueta", 0.4, 0.98, {"ap": "susp", "seg": 0.5, "tw": 180.0, "sg": -1.0}],
		["Gigante à parada com pirueta", 0.5, 0.82, {"ap": "susp", "seg": 0.5, "tw": 360.0, "sg": -1.0}]]],
	["Apoio nas axilas", "emb", [
		["Subida de trás à parada", 0.2, 1.2, {"ap": "braq", "seg": 0.5}],
		["Subida de trás à parada com pirueta", 0.4, 0.95, {"ap": "braq", "seg": 0.5, "tw": 360.0}],
		["Duplo mortal à frente e volta às axilas", 0.5, 0.8, {"ty": "larg", "ap": "braq", "sg": 1.0, "ac": 118.0, "req": 0.72, "need": 720.0, "T": 0.86, "sh": "gru", "a1": 670.0, "fim": "braq"}]]],
	["Largada", "larg", [
		["Largada com meia-volta à parada", 0.3, 1.1, {"ap": "apoio", "sg": -1.0, "ac": 98.0, "req": 0.55, "need": 360.0, "T": 0.62, "sh": "car", "tw": 180.0, "a1": -180.0, "fim": "parada", "seg": 0.5}],
		["Mortal afastado à parada", 0.4, 0.94, {"ap": "apoio", "sg": -1.0, "ac": 104.0, "req": 0.7, "need": 540.0, "T": 0.74, "sh": "afa", "a1": -540.0, "fim": "parada", "seg": 0.5}],
		["Duplo mortal carpado às axilas", 0.5, 0.8, {"ap": "apoio", "sg": -1.0, "ac": 104.0, "req": 0.8, "need": 720.0, "T": 0.88, "sh": "car", "a1": -770.0, "fim": "braq"}]]],
	["Saída", "said", [
		["Mortal carpado com pirueta", 0.3, 1.15, {"ap": "apoio", "sg": -1.0, "ac": 100.0, "req": 0.55, "need": 360.0, "T": 0.88, "sh": "est", "tw": 360.0}],
		["Duplo carpado", 0.4, 0.97, {"ap": "apoio", "sg": -1.0, "ac": 104.0, "req": 0.7, "need": 720.0, "T": 1.04, "sh": "car"}],
		["Duplo à frente com meia-volta", 0.6, 0.78, {"ap": "apoio", "sg": 1.0, "ac": 108.0, "req": 0.82, "need": 720.0, "T": 1.1, "sh": "gru", "tw": 180.0}]]],
]


static func lista(_k: String) -> Array:
	return LISTA


static func cenario(_s: Routine, b: Build) -> void:
	PropsGinastica.mat(b, Vector3(0, 0, 0), 6.0, 9.0, 0.2)
	PropsGinastica.mat(b, Vector3(1.9, 0.2, 0), 1.9, 4.0, 0.1, Color("#2a6ad0"))
	PropsGinastica.pbars(b, Transform3D.IDENTITY)


static func marca(_s: Routine) -> Array:
	return [Vector3(0, 0.2, 0.0), Vector3(-3.6, 0, 4.5), 0.0]


# ------------------------------------------------------------------ desenho

## Posição do corpo num apoio: S = meio dos ombros, th = ângulo do tronco, lg = ângulo das pernas (graus), hz = mãos à frente.
static func cfg(modo: String, gr: float, L: float, cp: float) -> Dictionary:
	var r := deg_to_rad(gr)
	match modo:
		"susp":
			# embaixo, as pernas vão à frente para não rasparem no colchão
			var perto := clampf(1.0 - absf(wrapf(gr, -180.0, 180.0)) / 88.0, 0.0, 1.0)
			return {"S": Vector3(0, BY - 0.02 - L * cos(r), -L * sin(r)), "th": gr, "lg": gr - 92.0 * smoothstep(0.0, 0.7, perto) - 40.0 * cp * (1.0 - perto), "hz": 0.0}
		"braq":
			return {"S": Vector3(0, BY + 0.075, -0.05 * sin(r)), "th": gr, "lg": gr - 70.0 * cp, "hz": 0.40}
	var dz := 0.27 * sin(r)
	return {"S": Vector3(0, BY + sqrt(L * L - dz * dz) * 0.985, dz), "th": gr, "lg": gr - 64.0 * cp, "hz": 0.0}


static func _mistura(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var t0 := float(a["th"])
	var t1 := float(b["th"])
	t0 += 360.0 * roundf((t1 - t0) / 360.0)
	var l0 := t0 + float(a["lg"]) - float(a["th"])
	return {"S": (a["S"] as Vector3).lerp(b["S"], w), "th": lerpf(t0, t1, w), "lg": lerpf(l0, b["lg"], w), "hz": lerpf(a["hz"], b["hz"], w)}


static func _poe(a: Athlete, c: Dictionary, yaw: float, tomba := 0.0, mao: Array = [], fecha := 0.9) -> void:
	var B := Basis(Vector3.UP, yaw)
	var th := deg_to_rad(float(c["th"]))
	var lg := deg_to_rad(float(c["lg"]))
	var S := c["S"] as Vector3
	var t := Vector3(sin(tomba) * -cos(th), -cos(th), -sin(th))
	var perna := Vector3(sin(tomba) * -cos(lg), -cos(lg), -sin(lg))
	var n := Vector3(0, -sin(th), cos(th))
	if mao.is_empty():
		for k in 2:
			var sg := 1.0 if k == 0 else -1.0
			mao.append([B * Vector3(sg * BX, BY, float(c["hz"])), B * Vector3(sg * 0.7, -0.75, 0.25), B * Vector3(-sg * 0.25, -1, 0)])
	GymDraw.corpo(a, B * S, B * t, B * (perna + Vector3(0.02, 0, 0)), B * (perna - Vector3(0.02, 0, 0)), B * n, mao, [fecha, fecha])


## Mãos que trocam de barra durante a pirueta na parada: uma apoia enquanto a outra passa.
static func _maos_giro(gr: float) -> Array:
	var out: Array = []
	for k in 2:
		var b := (gr + 90.0 * k) / 180.0
		var u := smoothstep(0.3, 0.95, b - floorf(b))
		var ang := deg_to_rad((floorf(b) + u) * 180.0 - 90.0 * k) if gr > 0.0 else 0.0
		var sg := 1.0 if k == 0 else -1.0
		var x := sg * BX * cos(ang)
		# parada, a mão está sempre em cima de uma barra; no caminho, passa por cima do vão
		out.append([Vector3(x, BY + 0.13 * sin(u * PI), -sg * 0.11 * sin(ang)), Basis(Vector3.UP, ang) * Vector3(sg * 0.7, -0.75, 0.25), Vector3(0, -1, 0)])
	return out


static func desenha(s: Routine, v: Routine.View, dt: float) -> void:
	var p := v.p as GymPBars
	var a := v.a
	var d := v.d
	var e := p.e
	var L := GymDraw.braco(a)
	var yaw := deg_to_rad(p.giro_t)
	a.layers = {}
	var novo := str(d.get("st", "")) != p.st
	var c := {}
	var tomba := 0.0
	match p.st:
		"ini", "sobe":
			var T0 := 2.2 if p.st == "ini" else 1.6
			var w := smoothstep(0.1, 0.55, p.tt / T0)
			if w < 1.0:
				a.ik = {}
				a.rotation = Vector3(0, yaw, 0)
				var alto: Vector3 = (cfg("susp", 0.0, L, 0.0)["S"] as Vector3) - Vector3(0, GymDraw.tronco(a), 0)
				a.position = Vector3(0, lerpf(0.2 + a.hip_h, alto.y, w), 0)
				var r := Moves.mix(Routine.R({"al": Vector3(160, 8, 0), "ar": Vector3(160, 8, 0)}), Routine.Air_open(), w)
				r["hip"] = Vector3.ZERO
				r["tl"] = Vector3(40.0 * w, 2, 0)
				r["tr"] = Vector3(40.0 * w, 2, 0)
				a.set_rig(r, 0.12)
				a.grip = [w, w]
				return
			c = cfg("susp", -18.0 * sin((p.tt / T0 - 0.55) * 5.0), L, 0.0)
		"desce":
			var u := smoothstep(0.0, 1.0, p.tt / float(e["td"]))
			var ap := str(e.get("ap", "susp"))
			var a0 := (88.0 if ap == "braq" else (84.0 if float(e["td"]) > 0.5 else 164.0)) * -float(e.get("sg", 1.0))
			c = _mistura(d.get("cf0", cfg("susp", 0.0, L, 0.0)), cfg(ap, a0, L, 0.0), u)
		"balanco":
			c = cfg(p.ap, rad_to_deg(p.th), L, p.cp)
		"pir", "segura":
			tomba = 0.21 * clampf(p.lean, -1.1, 1.1)
			var tq := p.tq
			c = {"S": Vector3(sin(tomba) * L, BY + L * 0.985, 0), "th": 180.0, "lg": 180.0, "hz": 0.0}
			var w := smoothstep(0.0, 0.25, tq)
			if d.has("cf1") and w < 1.0:
				c = _mistura(d["cf1"], c, w)
			if p.st == "pir":
				_poe(a, c, yaw + deg_to_rad(p.pirg), tomba, _giradas(_maos_giro(p.pirg), yaw))
				d["cf0"] = c
				return
		"perde":
			c = _mistura(d.get("cf0", cfg("apoio", 0.0, L, 0.0)), cfg("apoio", 0.0, L, 0.15), smoothstep(0.0, 1.0, p.tt))
		"voo":
			_d_voo(a, p, d, novo, L, yaw)
			return
		"saida":
			if novo:
				d["p0"] = a.position
			a.ik = {}
			var u := clampf(p.voo.t / p.voo.T, 0.0, 1.0)
			var p0: Vector3 = d["p0"]
			var sg := float(e["sg"])
			var gp := Vector3(lerpf(p0.x, 1.75, smoothstep(0.0, 1.0, u)), 0, p0.z)
			GymDraw.voa(v, gp, rad_to_deg(yaw), sg, p0.y - a.hip_h, 0.3, float(e["a0"]))
			d["endp"] = Vector3(1.75, 0.3, p0.z)
			return
		"queda":
			a.ik = {}
			if novo:
				d["lastp"] = a.position
			var fp: Vector3 = d["lastp"]
			var w := clampf(p.tt / 0.5, 0.0, 1.0)
			a.rotation = Vector3(0, yaw, 0)
			a.position = Vector3(fp.x * (1.0 - w), 0.2 + maxf(0.0, fp.y - a.hip_h - 0.2) * (1.0 - w * w), fp.z)
			a.set_rig(s._fall_rig(a, maxf(0.0, p.tt - 0.3), 50.0), 0.1)
			a.grip = [0.3, 0.3]
			d.erase("cf0")
			return
		_:
			GymDraw.pousa(s, v, d.get("endp", Vector3(1.75, 0.3, 0)), rad_to_deg(yaw), -1.0, dt)
			return
	_poe(a, c, yaw, tomba)
	if p.st != "segura":
		d["cf1"] = c
	if p.st != "desce":
		d["cf0"] = c


static func _giradas(m: Array, yaw: float) -> Array:
	var B := Basis(Vector3.UP, yaw)
	for g: Array in m:
		for j in 3:
			g[j] = B * (g[j] as Vector3)
	return m


## Largou e gira no ar entre as barras até pegar de novo.
static func _d_voo(a: Athlete, p: GymPBars, d: Dictionary, novo: bool, L: float, yaw: float) -> void:
	var e := p.e
	if novo:
		d["p0"] = a.position
	a.ik = {}
	var m := p.voo
	var u := clampf(m.t / m.T, 0.0, 1.0)
	var a0 := float(e["a0"])
	var a1 := float(e["a1"])
	var fr := m.ang / m.need
	var fim := cfg("apoio" if str(e["fim"]) == "parada" else "braq", a1, L, 0.0)
	var r1 := deg_to_rad(a1)
	var B := Basis(Vector3.UP, yaw)
	var p1 := B * ((fim["S"] as Vector3) + Vector3(0, -cos(r1), -sin(r1)) * GymDraw.tronco(a))
	var p0: Vector3 = d["p0"]
	var pos := p0.lerp(p1, u) + Vector3(0, 1.1 * m.T * m.T * 4.0 * u * (1.0 - u), 0)
	if p.fl_t > m.T:
		pos.y -= 3.0 * (p.fl_t - m.T)
	var r := Moves.mix(Routine.Air_open(), GymDraw.SHAPES[m.sh], maxf(m.fecho, 0.2 * sin(u * PI)))
	var br := smoothstep(0.05, 0.3, u) * (1.0 - smoothstep(0.75, 1.0, u)) * (1.0 - m.fecho)
	r["al"] = (r["al"] as Vector3).lerp(Vector3(40, 40, 0), br)
	r["ar"] = r["al"]
	r["rot"] = Vector3(lerpf(a0, a1, fr), 0, 0)
	r["roll"] = m.tw
	r["hip"] = Vector3.ZERO
	a.rotation = Vector3(0, yaw, 0)
	a.position = pos
	a.set_rig(r, 0.05)
	a.grip = [0.2, 0.2] if u < 0.85 else [0.7, 0.7]
	var cf := fim.duplicate()
	d["cf0"] = cf
	d["cf1"] = cf


static func camera(_s: Routine, v: Routine.View, cam: TvCam) -> void:
	var p := v.p
	var q := v.a.position
	if p.st in ["saida", "pousa", "fim"]:
		cam.to(Vector3(5.4, 1.9, 4.2), Vector3(lerpf(0.6, q.x, 0.8), lerpf(1.3, q.y, 0.6), 0), 42, 4.0)
	else:
		cam.to(Vector3(4.6, 2.7, 3.7), Vector3(0, lerpf(2.1, q.y, 0.32), 0), 42, 2.6)


static func painel(s: Routine, h: Hud, p: GymPBars) -> void:
	GymSwing.painel_embalo(s, h, p)
