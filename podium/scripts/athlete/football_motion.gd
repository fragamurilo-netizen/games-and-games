extends RefCounted
## Gesto de campo, futsal e areia. A trajetória jogável não depende da câmera ou dos ossos desenhados.
const Bn := preload("res://scripts/athlete/bones.gd")


## Mantém o pé de apoio junto à bola e deixa o peito avançar sobre ele.
## No passe, abre o quadril e mostra a parte de dentro da chuteira.
static func strike_keys(passing: bool, left: bool) -> Array:
	var keys: Array = (Plays.PASS_IN if passing else Plays.KICK).duplicate(true)
	for pair: Array in keys:
		var t := float(pair[0])
		var r: Dictionary = pair[1]
		if t > 0.0 and t < 0.51:
			r.fl = Vector3(0.193 if passing else 0.183, 0.085, 0.236 if passing else 0.286)
			r.flf = Vector3(0.08, 0.0, 1.0)
			r.flp = Vector3(0.15, 0.2, 1.0)
		if is_equal_approx(t, 0.35):
			r.hip.z = 0.137 if passing else 0.162
			r.fr = Vector3(-0.108, 0.102, 0.13) if passing else Vector3(-0.094, 0.139, 0.166)
			r.frf = Vector3(-0.90,-0.12,0.74) if passing else Vector3(-0.05,-0.31,1.0)
			r.frp = Vector3(-0.65,0.12,0.85) if passing else Vector3(-0.10,0.25,1.0)
			r.hr = Vector3(-0.32,1.054,0.31) if passing else Vector3(-0.31,1.083,0.384)
		elif t > 0.35 and t < 0.51:
			r.fr = Vector3(-0.055,0.196,0.515) if passing else Vector3(0.018,0.57,0.942)
			r.hip.z = 0.21
			r.fl.y = 0.106
		elif t > 0.0 and t < 0.35:
			r.frf = Vector3(-0.75,-0.24,0.7) if passing else Vector3(-0.06,-0.87,-0.10)
		if left:
			for key in ["rot","spine","head"]:
				r[key] *= Vector3(1,-1,-1)
			r.hip.x *= -1.0
			for parts: Array in [["hl","hr"],["fl","fr"],["flf","frf"],["flp","frp"]]:
				var l: Variant = r.get(parts[0])
				var d: Variant = r.get(parts[1])
				r.erase(parts[0])
				r.erase(parts[1])
				if l is Vector3:
					r[parts[1]] = l * Vector3(-1,1,1)
				if d is Vector3:
					r[parts[0]] = d * Vector3(-1,1,1)
	return keys


static func strike_foot(m: Mover, target: Vector3, passing: bool, left: bool, remaining: float, radius: float) -> void:
	var w := 1.0 - smoothstep(0.025, 0.082, remaining)
	if w < 0.001:
		return
	var sg := 1.0 if left else -1.0
	# Reaproveita o ponto já plantado pelo Mover. A inércia da passada
	# anterior não deve levantar a sola nos últimos quadros do chute.
	var support := Bn.PE_D if left else Bn.PE_E
	var anchor := Vector3(-sg * 0.197, 0.0, 0.23 if passing else 0.28)
	var planted: Variant = m._pin[1 if left else 0]
	if planted is Vector3:
		var local := m.a.to_local(planted)
		anchor.x = -sg * clampf(-sg * local.x,0.145,0.25)
		anchor.z = clampf(local.z,-0.06,0.36)
	anchor.y = (m.a.gp[support] as Vector3).y + 0.007
	m.a.ik["pe_d" if left else "pe_e"] = {"pos":anchor,"polo":Vector3(-sg*0.14,0.1,1.0),"dedos":Vector3(-sg*0.09,0,1),"apoio":true,"w":w}
	var toe := Vector3(sg*0.77,-0.08,0.72) if passing else Vector3(sg*0.026,-0.31,1.0)
	var ankle := target - Vector3(0.0,0.0,radius + (0.109 if passing else 0.131))
	ankle.x += sg * (0.028 if passing else 0.0)
	ankle.y = 0.103 if passing else 0.134
	var pole := Vector3(sg * (0.77 if passing else 0.12),0.14,1.0)
	m.a.ik["pe_e" if left else "pe_d"] = {"pos":ankle,"polo":pole,"dedos":toe,"bounded":true,"w":w}


## A perna da finta descreve uma meia-lua. A bola fica no solo e o
## outro pé sustenta o peso antes de empurrar para o lado de saída.
static func cut_pose(m: Mover, c: Vector3, cut: Dictionary, radius: float) -> void:
	var u := clampf(float(cut.t)/float(cut.len),0.0,1.0)
	var side := float(cut.side)
	var s := side * sin(TAU * u) * sin(PI * u)
	var a := m.a
	a.layers[Bn.PEITO] = Vector3(5.0 * sin(PI * u), 13.0 * s, -8.5 * s)
	a.layers[Bn.BRACO_E] = Vector3(9.0 * s,0,12.0 * maxf(s,0.0))
	a.layers[Bn.BRACO_D] = Vector3(9.0 * s,0,12.0 * minf(s,0.0))
	m.data["cut_layer"] = true
	if not cut.get("pedal",false):
		return
	var phase := smoothstep(0.025,0.55,u)
	var arc := sin(PI*phase)
	var w := smoothstep(0.0,0.14,u) * (1.0-smoothstep(0.48,0.66,u))
	if w > 0.0:
		# O pé oposto planta à frente e sustenta a finta até a saída.
		# Limita o recuo quando o jogador já vinha em velocidade.
		var planted: Vector3 = cut.get("apoio",a.to_global(Vector3(-side * 0.178,0,0.171)))
		cut["apoio"] = planted
		var local := a.to_local(planted)
		local.x = -side * clampf(-side * local.x,0.136,0.231)
		local.z = clampf(local.z,-0.174,0.191)
		local.y = (a.gp[Bn.PE_D if side > 0.0 else Bn.PE_E] as Vector3).y + 0.005
		a.ik["pe_d" if side>0 else "pe_e"] = {"pos":local,"polo":Vector3(-side*0.14,0.1,1),"dedos":Vector3(-side*0.06,0,1),"apoio":true,"w":w}
		var target := Vector3(side * (0.026 + 0.236 * phase),0.095 + arc * (radius*2.0 + 0.04),c.z - 0.21 + 0.16*arc)
		var pole := Vector3(side * (0.17 + 0.22*arc),0.14,1.0)
		a.ik["pe_e" if side>0 else "pe_d"] = {"pos":target, "polo":pole, "dedos":Vector3(0,-0.07,1),"w":w,"bounded":true}


static func clear_cut(m: Mover) -> void:
	if m.data.erase("cut_layer"):
		for b: int in [Bn.PEITO, Bn.BRACO_E, Bn.BRACO_D]:
			m.a.layers.erase(b)
