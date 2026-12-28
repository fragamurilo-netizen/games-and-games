class_name GymRings
extends GymSwing
## Argolas (masculino): embalos à parada de mãos, força estática segurada por 2 segundos, embalo que termina em força e
## saída. A lógica é a de GymSwing; aqui ficam os elementos, os cabos que balançam e o desenho.

const Bn := preload("res://scripts/athlete/bones.gd")
const TOPO := 5.8                  # altura da estrutura
const CABO := 3.0                  # da estrutura à pegada: a argola fica a 2,80 m do piso
const VAO := 0.25                  # metade dos 50 cm entre os cabos

const LISTA := [
	["Embalo à parada", "emb", [
		["Gigante à parada, braços dobrados", 0.2, 1.2, {"seg": 2.0}],
		["Gigante à parada, braços retos", 0.3, 1.0, {"seg": 2.0}],
		["Dois gigantes à parada", 0.4, 0.86, {"seg": 2.0, "voltas": 2}]]],
	["Força estática", "forca", [
		["Cruz", 0.2, 1.2, {"p": "cruz", "peso": 0.92}],
		["Prancha", 0.3, 1.0, {"p": "planche", "peso": 1.06}],
		["Cruz invertida", 0.4, 0.85, {"p": "cruzinv", "peso": 1.2}]]],
	["Embalo para a força", "embf", [
		["Embalo à cruz", 0.3, 1.15, {"p": "cruz", "la": 70.0, "peso": 0.96}],
		["Embalo à prancha", 0.4, 0.98, {"p": "planche", "la": 92.0, "peso": 1.08}],
		["Embalo à prancha aberta", 0.5, 0.8, {"p": "maltesa", "la": 88.0, "peso": 1.24}]]],
	["Segunda força", "forca", [
		["Cruz com as pernas em esquadro", 0.3, 1.1, {"p": "esquadro", "peso": 1.0}],
		["Prancha aberta", 0.4, 0.92, {"p": "maltesa", "peso": 1.18}],
		["Cruz e subida à cruz invertida", 0.5, 0.78, {"p": "cruzinv", "peso": 1.3}]]],
	["Saída", "said", [
		["Duplo esticado", 0.3, 1.15, {"need": 720.0, "T": 1.08, "sh": "est", "req": 0.62, "ac": 112.0, "sg": -1.0}],
		["Duplo com dupla pirueta", 0.5, 0.92, {"need": 720.0, "T": 1.16, "sh": "gru", "tw": 720.0, "req": 0.78, "ac": 112.0, "sg": -1.0}],
		["Triplo grupado", 0.6, 0.74, {"need": 1080.0, "T": 1.24, "sh": "gru", "req": 0.95, "ac": 114.0, "sg": -1.0}]]],
]


static func lista(_k: String) -> Array:
	return LISTA


# ------------------------------------------------------------------ cenário

static func cenario(s: Routine, b: Build) -> void:
	PropsGinastica.mat(b, Vector3(0, 0, -0.6), 4.4, 12.0, 0.2)
	PropsGinastica.mat(b, Vector3(0, 0.2, 0.0), 2.6, 4.4, 0.1, Color("#2a6ad0"))
	PropsGinastica.landing_lines(b, Vector3(0, 0, 0.0), 1.3, 4.0, 0.302)
	PropsGinastica.rings(b, Transform3D.IDENTITY, false)
	var par: Array = []
	for i in 2:
		par.append(PropsGinastica.ring_unit(s, Vector3(VAO if i == 0 else -VAO, TOPO, 0), CABO))
	s.pecas = par


static func marca(_s: Routine) -> Array:
	return [Vector3(0, 0.3, 0.0), Vector3(-3.6, 0, 4.5), 0.0]


# ------------------------------------------------------------------ desenho

static func pose(n: String, dev := 0.0) -> Dictionary:
	match n:
		"cruz", "esquadro":
			var r := Routine.R({"spine": Vector3(-3, 0, 0), "head": Vector3(-4, 0, 0), "al": Vector3(4, 90.0 - dev, 0), "ar": Vector3(4, 90.0 - dev, 0), "el": 0.0, "er": 0.0, "tl": Vector3(-1, 0, 0), "tr": Vector3(-1, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0})
			if n == "esquadro":
				r["tl"] = Vector3(88, 1, 0)
				r["tr"] = Vector3(88, 1, 0)
			return r
		"cruzinv":
			return Routine.R({"rot": Vector3(180, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-24, 0, 0), "al": Vector3(4, 90.0 + dev, 0), "ar": Vector3(4, 90.0 + dev, 0), "el": 0.0, "er": 0.0, "tl": Vector3(-1, 0, 0), "tr": Vector3(-1, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0})
		"planche":
			return Routine.R({"rot": Vector3(90.0 - 0.35 * dev, 0, 0), "spine": Vector3(-2, 0, 0), "head": Vector3(-34, 0, 0), "al": Vector3(58.0 + 0.5 * dev, 14, 0), "ar": Vector3(58.0 + 0.5 * dev, 14, 0), "el": 0.0, "er": 0.0, "tl": Vector3(-1, 0, 0), "tr": Vector3(-1, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0})
		"maltesa":
			return Routine.R({"rot": Vector3(89.0 - 0.3 * dev, 0, 0), "spine": Vector3(-2, 0, 0), "head": Vector3(-30, 0, 0), "al": Vector3(10.0 + 0.6 * dev, 52, 0), "ar": Vector3(10.0 + 0.6 * dev, 52, 0), "el": 0.0, "er": 0.0, "tl": Vector3(-1, 0, 0), "tr": Vector3(-1, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0})
	var h := Routine.Air_open()
	if n == "parada":
		h["rot"] = Vector3(180, 0, 0)
		h["head"] = Vector3(-26, 0, 0)
	return h


## Prende as duas mãos nas argolas: o corpo fica pendurado no comprimento dos cabos, seja qual for a pose.
static func _nas_argolas(_s: Routine, a: Athlete, r: Dictionary, lado := 0.0, frente := 0.0, blend := 0.04) -> void:
	a.rotation = Vector3.ZERO
	r["hip"] = Vector3.ZERO
	var f := GymDraw.maos(a, r)
	var m: Array = f["m"]
	var meio: Vector3 = (m[0] + m[1]) * 0.5
	var alvo: Array = [Vector3.ZERO, Vector3.ZERO]
	var y := 0.0
	for k in 2:
		var d: Vector3 = m[k] - meio
		var x := lado + d.x - (VAO if k == 0 else -VAO)
		var z := frente + d.z
		y += TOPO - sqrt(maxf(0.2, CABO * CABO - x * x - z * z)) - d.y
	a.position = Vector3(lado, y * 0.5, frente) - meio
	for k in 2:
		alvo[k] = a.position + m[k]
	GymDraw.agarra(a, r, alvo, f, blend)


static func desenha(s: Routine, v: Routine.View, dt: float) -> void:
	var p := v.p as GymRings
	var a := v.a
	var d := v.d
	var e := p.e
	a.layers = {}
	var tr := p.trem if p.st == "segura" else 0.0
	var vib := sin(p.T * 47.0) * tr
	var livre := false
	match p.st:
		"ini", "sobe":
			# o técnico ergue o ginasta até as argolas
			var T0 := 2.2 if p.st == "ini" else 1.6
			var w := smoothstep(0.15, 0.7, p.tt / T0)
			if w >= 1.0:
				_nas_argolas(s, a, Routine.Air_open())
			else:
				var chao := Vector3(0, 0.3, 0)
				var r := Moves.mix(Routine.R({"al": Vector3(150, 8, 0), "ar": Vector3(150, 8, 0)}), Routine.Air_open(), w)
				_nas_argolas(s, a, r)
				var alto := a.position
				a.ik = {}
				a.position = Vector3(0, lerpf(chao.y + a.hip_h, alto.y, w), 0)
				r["hip"] = Vector3.ZERO
				a.set_rig(r, 0.1)
				livre = w < 0.97
		"desce", "perde":
			var u := smoothstep(0.0, 1.0, p.tt / maxf(0.2, float(e.get("td", 1.0)) if p.st == "desce" else 1.0))
			var r0: Dictionary = d.get("ult", pose("parada"))
			var alvo := Routine.Air_open()
			if p.st == "desce":
				alvo["rot"] = Vector3(-(84.0 if float(e["td"]) > 0.5 else 164.0) * float(e.get("sg", 1.0)), 0, 0)
				if absf((r0["rot"] as Vector3).x - (alvo["rot"] as Vector3).x) > 200.0:
					alvo["rot"] = Vector3((alvo["rot"] as Vector3).x + 360.0, 0, 0)
				if float(e["td"]) > 0.5:
					alvo["tl"] = Vector3(60.0 * sin(u * PI), 0, 0)
					alvo["tr"] = alvo["tl"]
			_nas_argolas(s, a, Moves.mix(r0, alvo, u))
		"balanco":
			var r := Routine.Air_open()
			var gr := rad_to_deg(p.th)
			r["rot"] = Vector3(gr, 0, 0)
			var chute := 16.0 * clampf(p.w / 5.0, -1.0, 1.0) * maxf(0.0, cos(p.th))
			r["tl"] = Vector3(96.0 * p.cp * (0.55 + 0.45 * cos(p.th)) - chute, 1, 0)
			r["tr"] = r["tl"]
			r["spine"] = Vector3(-3.0 - chute * 0.8 + 22.0 * p.cp, 0, 0)
			# perto da força, os braços já se abrem
			if str(e["t"]) == "embf" and p.th * p.w > 0.0:
				var la := float(e["la"])
				var w := smoothstep(la * 0.45, la, p.graus()) * 0.55
				var q := pose(str(e["p"]))
				if p.th < 0.0:
					q["rot"] = Vector3(gr, 0, 0)
				r = Moves.mix(r, q, w)
			_nas_argolas(s, a, r, 0.0, 0.26 * sin(p.th) * clampf(absf(p.w) / 3.0, 0.0, 1.0))
		"entra":
			var de: Dictionary = d.get("ult", pose("parada"))
			var w := smoothstep(0.05, 1.0, p.tt / 1.25)
			var q := pose(str(e["p"]))
			var r1 := de.duplicate()
			var x0 := (r1["rot"] as Vector3).x
			if x0 < -90.0:
				r1["rot"] = Vector3(x0 + 360.0, 0, 0)
			var r := Moves.mix(r1, q, w)
			_nas_argolas(s, a, r)
		"segura", "pir":
			var r := pose(p.tipo, p.fh + 1.4 * vib)
			if p.tipo == "parada":
				r["tl"] = Vector3(-10.0 * p.lean, 0, 0)
				r["tr"] = r["tl"]
				r["rot"] = Vector3(180.0 + 3.0 * vib, 0, 12.0 * p.lean)
				r["al"] = Vector3(176, 6.0 + 10.0 * absf(p.lean), 0)
				r["ar"] = r["al"]
			else:
				var tl: Vector3 = r["rot"]
				r["rot"] = tl + Vector3(0.8 * vib, 0, 7.0 * p.lean * (1.0 if p.tipo in ["cruz", "esquadro"] else 0.6))
				var al: Vector3 = r["al"]
				var ar: Vector3 = r["ar"]
				r["al"] = al + Vector3(0, 6.0 * p.lean + 1.2 * vib, 0)
				r["ar"] = ar + Vector3(0, -6.0 * p.lean - 1.0 * vib, 0)
				r["head"] = (r["head"] as Vector3) + Vector3(0, 0, 3.0 * vib)
			var w := smoothstep(0.0, 0.22, p.tq) if p.st == "segura" else 1.0
			if w < 1.0 and d.has("ult0"):
				var de: Dictionary = (d["ult0"] as Dictionary).duplicate()
				var x0 := (de["rot"] as Vector3).x
				var x1 := (r["rot"] as Vector3).x
				de["rot"] = Vector3(x0 + 360.0 * roundf((x1 - x0) / 360.0), 0, 0)
				r = Moves.mix(de, r, w)
			_nas_argolas(s, a, r, p.cab)
		"saida":
			livre = true
			if str(d.get("st", "")) != "saida":
				d["p0"] = a.position
				a.ik = {}
			GymDraw.sai(s, v, d["p0"], float(e["a0"]), -1.0, 0.3, 0.55)
		"pousa":
			livre = true
			GymDraw.pousa(s, v, d.get("endp", Vector3(0, 0.3, 0.5)), 0.0, -1.0, dt)
		"queda", "fim":
			livre = true
			GymDraw.pousa(s, v, d.get("endp", Vector3(0, 0.3, 0.5)), 0.0, -1.0, dt)
	if not livre:
		if p.st != "segura" or p.tq > 0.24:
			d["ult0"] = a.rig.duplicate()
		d["ult"] = a.rig.duplicate()
	_cabos(s, a, livre, dt, d)


## Cabos e argolas vão atrás das mãos; soltos, balançam sozinhos.
static func _cabos(s: Routine, a: Athlete, livre: bool, dt: float, d: Dictionary) -> void:
	var par: Array = s.pecas
	for k in 2:
		var n: Node3D = par[k]
		var topo := Vector3(VAO if k == 0 else -VAO, TOPO, 0)
		var alvo: Vector3
		var eixo := Vector3(0, 0, 1)
		if livre:
			var q: Array = d.get("solto%d" % k, [Vector3(0, -CABO, 0), Vector3.ZERO])
			var o: Vector3 = q[0]
			var vel: Vector3 = q[1]
			vel += (Vector3(0, -CABO, 0) - o) * 3.3 * dt - vel * 0.5 * dt
			o = (o + vel * dt).normalized() * CABO
			d["solto%d" % k] = [o, vel]
			alvo = topo + o
		else:
			var g: Dictionary = a.ik.get("mao_e" if k == 0 else "mao_d", {})
			alvo = a.position + (g["pos"] as Vector3) if g.has("pos") else topo + Vector3(0, -CABO, 0)
			var ant: Array = d.get("solto%d" % k, [alvo - topo, Vector3.ZERO])
			d["solto%d" % k] = [alvo - topo, ((alvo - topo) - (ant[0] as Vector3)) / maxf(dt, 0.004)]
			if Sport.draw_anim:
				eixo = a.bone_xf(Bn.MAO_E if k == 0 else Bn.MAO_D).basis.z
		PropsGinastica.ring_aim(n, topo, alvo, eixo)


static func camera(_s: Routine, v: Routine.View, cam: TvCam) -> void:
	var p := v.p
	var q := v.a.position
	if p.st in ["saida", "pousa", "fim", "queda"]:
		cam.to(Vector3(4.6, 1.9, 4.4), Vector3(0, lerpf(1.4, q.y, 0.6), 0.3), 44, 4.0)
	elif p.st in ["segura", "entra", "pir"]:
		cam.to(Vector3(1.5, 2.9, 5.6), Vector3(0, lerpf(2.8, q.y, 0.5), 0), 34, 2.4)
	else:
		cam.to(Vector3(5.2, 2.5, 4.2), Vector3(0, lerpf(2.7, q.y, 0.3), 0), 42, 2.6)


static func painel(s: Routine, h: Hud, p: GymRings) -> void:
	GymSwing.painel_embalo(s, h, p)
