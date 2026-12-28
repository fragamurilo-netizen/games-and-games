extends RefCounted
## Referências do molde em decímetros, com +X apontando para a frente.
## Os alvos da cabeça na luta continuam vindo exclusivamente de CombatMotion.


static func _bell(d: float, width: float) -> float:
	var t := d / width
	return exp(-t * t)


## Ajustes locais depois da calibração de perímetro. Não deslocar os ossos,
## o queixo medido na foto, as orelhas ou os vértices dos olhos.
static func sculpt(r: Rig2D, d: HumanData, p: PackedVector3Array, scan: bool) -> void:
	var pad := HumanShape.padding(r)
	var trap := clampf(float(r.face.get("trap",.35)),0.,1.)
	var tone := (.74 + .38 * trap) * (1. - .65 * pad)
	var throat := (.40 if r.fem else 1.) * tone
	for i in d.pos.size():
		var q := d.pos[i]
		var y := q.y
		var z := absf(q.z)
		if y < 5.0 or y > 6.66 or z > 1.36 or q.x > 1.39:
			continue
		var x := q.x
		var front := smoothstep(.07,.61,x)
		var skin := smoothstep(5.,5.31,y) * (1. - smoothstep(6.32,6.66,y))
		var sweep := skin * (1. - smoothstep(.71,1.02,x))
		# A nuca abre sobre o trapézio. O plano lateral afina entre a
		# inserção atrás da orelha e o encontro com a clavícula.
		var side := _bell(x-.265,.44) * _bell(z-.535,.31)
		var waist := _bell(y-5.963,.354) * side * sweep
		var base := _bell(y-5.93+.43*z,.324) * _bell(z-.857,.36) * (1.-front)
		var nape := _bell(y-6.073,.402) * (1.-smoothstep(-.38,.14,x))
		# Dois feixes, com o esternal mais vertical. Descer o leito
		# entre eles, sem desenhar um sulco na largura inteira do pescoço.
		var line := z - .164 - .45 * (y-5.355)
		var band := _bell(y-5.806,.485) * smoothstep(.03,.53,x)
		var cords := _bell(line,.135) + .43 * _bell(line-.187,.137)
		var channel := _bell(line+.18,.139) + .66 * _bell(line-.328,.179)
		var tendon := band * (.049 * cords - .032 * channel) * tone
		var glottis := _bell(z,.148) * (_bell(y-5.892,.145) - .29 * _bell(y-5.678,.12))
		var pit := _bell(z,.208) * _bell(y-5.328,.191)
		var inset := _bell(y-5.87,.546) * _bell(z,.43)
		var dx := sweep * (tendon - front * (.086*inset + .042*pit - .046*throat*glottis))
		dx -= sweep * (.051*nape + .059*base*trap)
		var dy := sweep * (.054 + .072*trap) * base
		var dz := -.057 * waist + sweep * (.033*tendon + .015*base)
		# Plano submentoniano: o fundo sobe antes de sair para o mento.
		if not scan and x > .55:
			var under := _bell(y-6.168-.46*z*z,.165) * _bell(z,.5) * _bell(x-.943,.263)
			var jaw := _bell(y-6.303-.42*z*z,.146) * _bell(z-.455,.166) * _bell(x-.949,.345)
			var lip := skin * tone * (1.-smoothstep(1.19,1.39,x))
			dx -= .060 * lip * under
			dy += lip * (.068 * under - .029 * jaw)
			dz += .037 * lip * jaw
		p[i] += Vector3(dx,dy,signf(q.z)*dz)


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
