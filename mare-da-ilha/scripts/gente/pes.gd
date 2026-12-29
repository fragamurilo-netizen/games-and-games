class_name Pes
extends RefCounted
## O pé que pisa fica onde pisou. A caminhada vem do HumanAnimator; aqui cada pé que toca o chão é
## preso no lugar por cinemática inversa, acompanha o relevo da areia, deixa pegada e empurra a água.

const Bn = preload("res://scripts/actors/body/bones.gd")
var preso := [false, false]
var lugar := [Vector3.ZERO, Vector3.ZERO]      # tornozelo no mundo, no instante em que tocou
var peso := [0.0, 0.0]
var _desce := 0.0
var _ant := [Vector3.ZERO, Vector3.ZERO]
var _novo := true


func soltar() -> void:
	preso = [false, false]
	peso = [0.0, 0.0]
	_novo = true


## Chamar depois do HumanAnimator, com corpo._p e corpo._g já lidos do esqueleto.
func passo(dt: float, c: Corpo, mar: Mar, v: float) -> void:
	var tr := c.global_transform
	var inv := tr.affine_inverse()
	var mundo := mar.get_parent() as Mundo
	var pesado := 1.0 + 0.12 * v
	var alvo := [Vector3.ZERO, Vector3.ZERO]
	var falta := 0.0
	for k in 2:
		var pe := Bn.PE_E if k == 0 else Bn.PE_D
		var p := tr * c._p[pe]
		var alto := maxf(c._p[pe].y - c._r[pe].y, 0.0)        # quanto o clipe levantou o pé
		var dedo := tr.basis * (Basis(c._g[pe]) * Vector3(0, 0, 1))
		var rumo := atan2(dedo.x, dedo.z)
		var limite := 0.030 + 0.012 * v
		if not preso[k] and alto < limite * 0.8:
			preso[k] = true
			lugar[k] = p
			if v > 0.1 or _novo:
				if mundo != null and mundo.areia != null:
					var f := p + Vector3(sin(rumo), 0, cos(rumo)) * 0.055 * c.alt / 1.78
					mundo.areia.pisar(f, rumo, k == 0, 0.047 * c.alt / 1.78, 0.128 * c.alt / 1.78, pesado)
		elif preso[k] and (alto > limite or Vector2(p.x - lugar[k].x, p.z - lugar[k].z).length() > 0.30):
			preso[k] = false
		peso[k] = move_toward(peso[k], 1.0 if preso[k] else 0.0, dt * (14.0 if preso[k] else 7.0))
		var q := p.lerp(Vector3(lugar[k].x, p.y, lugar[k].z), peso[k] if v > 0.1 else peso[k] * 0.85)
		var chao := mar.chao(q.x, q.z)
		q.y = chao + c._r[pe].y + alto - 0.012
		alvo[k] = q
		falta = minf(falta, chao - tr.origin.y)
		# canela dentro d'água: arrasta, levanta espuma
		if mar.varrido != null and mar.varrido.ligado and dt > 0.0 and not _novo:
			var vp: Vector3 = (p - _ant[k]) / dt
			if vp.length() < 12.0:
				mar.varrido.corpos.append(Vector4(p.x, p.z, vp.x, vp.z))
		_ant[k] = p
	_novo = false
	_desce = lerpf(_desce, clampf(falta, -0.16, 0.0), 1.0 - exp(-dt * 10.0))
	# o quadril desce o que falta para a perna de baixo alcançar
	c._p[0].y += _desce
	c.sk.set_bone_pose_position(0, c._p[0])
	for k in 2:
		var cx := Bn.COXA_E if k == 0 else Bn.COXA_D
		var p0 := c._p[cx] + Vector3(0, _desce, 0)
		var polo := (c._g[cx] * Vector3(0, 0, 1) + c._g[cx + 1] * Vector3(0, 0, 0.6)).normalized()
		var t := inv * (alvo[k] as Vector3)
		var ik := c._dois_ossos(cx, cx + 1, cx + 2, p0, t, polo, Vector3(0, 0, 1))
		# sola deitada na ladeira quando apoiada
		var gp: Quaternion = c._g[cx + 2]
		if peso[k] > 0.0:
			var a: Vector3 = alvo[k]
			var fr := tr.basis * (Basis(gp) * Vector3(0, 0, 1)); fr.y = 0.0; fr = fr.normalized() * 0.12
			var sobe := atan2(mar.chao(a.x + fr.x, a.z + fr.z) - mar.chao(a.x - fr.x * 0.4, a.z - fr.z * 0.4), 0.168)
			gp = gp * Quaternion(Vector3.RIGHT, -clampf(sobe, -0.45, 0.45) * peso[k])
		c.sk.set_bone_pose_rotation(cx, c._g[0].inverse() * (ik[0] as Quaternion))
		c.sk.set_bone_pose_rotation(cx + 1, (ik[0] as Quaternion).inverse() * (ik[1] as Quaternion))
		c.sk.set_bone_pose_rotation(cx + 2, (ik[1] as Quaternion).inverse() * gp)
