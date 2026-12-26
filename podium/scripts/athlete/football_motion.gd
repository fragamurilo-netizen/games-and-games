extends RefCounted
## Gesto de campo, futsal e areia. A trajetória jogável não depende da câmera ou dos ossos desenhados.
const Bn := preload("res://scripts/athlete/bones.gd")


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
		# o corpo se inclina na largada: a altura do pé é contada do centro da bola, e não da raiz do atleta
		var target := Vector3(side * (0.026 + 0.236 * phase),0.095 + maxf(0.0,c.y - radius) + arc * (radius*2.0 + 0.04),c.z - 0.21 + 0.16*arc)
		var pole := Vector3(side * (0.17 + 0.22*arc),0.14,1.0)
		a.ik["pe_e" if side>0 else "pe_d"] = {"pos":target, "polo":pole, "dedos":Vector3(0,-0.07,1),"w":w,"bounded":true}


static func clear_cut(m: Mover) -> void:
	if m.data.erase("cut_layer"):
		for b: int in [Bn.PEITO, Bn.BRACO_E, Bn.BRACO_D]:
			m.a.layers.erase(b)
