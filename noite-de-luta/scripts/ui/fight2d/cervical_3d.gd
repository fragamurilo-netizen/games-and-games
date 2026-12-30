extends RefCounted
## Referências do molde em decímetros, com +X apontando para a frente.
## Os alvos da cabeça na luta continuam vindo exclusivamente de CombatMotion.


## O pivô da cabeça fica à altura dos olhos e à frente da coluna. Distribuir
## o avanço entre tórax e olhar evita que a garganta recue ao encarar de lado.
static func studio_offset(rest: Vector3, length: float, chest: Basis, gaze: Basis) -> Vector3:
	var rise := lerpf(rest.y, length + .5, .445)
	var reach := clampf(rest.x * .86, .14, .30)
	return chest.y * (.38*rise) + gaze.y * (.62*rise) + (chest.x*.41 + gaze.x*.59) * reach


## Interpolar o giro pelo menor arco. Na mistura linear com o crânio e o
## tórax a seção encolhe. Compensar parte da perda no osso intermediário.
static func settle(qc: Quaternion, qh: Quaternion, low: Vector3, high: Vector3, length: float) -> Transform3D:
	var turn := 1. - absf(qc.dot(qh))
	var tuck := clampf((low-high).dot(qc * Vector3.UP) / maxf(length,.001),0.,.32)
	var reserve := minf(.113,.50*turn + .16*tuck)
	var mid := Basis(qc.slerp(qh,.5))
	var axis := mid.scaled_local(Vector3(1.+.72*reserve,1.,1.+reserve))
	# Curva suave da coluna cervical, preservando as duas extremidades.
	var origin := low.lerp(high,.5) - mid.x * (length * (.093*tuck + .041*turn))
	return Transform3D(axis,origin)
