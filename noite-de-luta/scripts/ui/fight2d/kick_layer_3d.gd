extends RefCounted
## Pernas do chute gravado (carateca, Carnegie Mellon; ver tools/captura) no corpo de cada atleta.
## A luta continua dona do instante, do alvo e do resultado: a gravação dá a subida do joelho, a virada
## do quadril sobre o pé de apoio e a volta. A perna inteira sobe ou desce até a altura do alvo.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const FOOT := 0.55


## Joelho, tornozelo e ponta de uma das pernas, e na que chuta também o lado para onde ela dobra. `drawn` é a perna do desenho, já no lugar da passada.
static func limb(r: Rig2D, kick: Dictionary, pair: Dictionary, ld: String, hip: Vector3, drawn: Array, u: float) -> Array:
	var a := r.thigh_length * u
	var b := r.shin_length * u
	var w := float(kick.w)
	var knee: Vector3
	var ankle: Vector3
	var toe: Vector3
	var front := Vector3.ZERO
	var motion: Motion = pair.motion
	var low: bool = kick.zone in ["leg","legs"]
	var high: bool = kick.zone == "head"
	var side_kick := motion.technique.begins_with("chute_lateral")
	var frontal: bool = kick.straight and not side_kick
	var side := 1.0 if ld == "nl" else -1.0
	if ld == kick.leg:
		var aim := _aim(kick, _target(kick, pair) - hip)
		var thigh := aim * (kick.thigh as Vector3)
		var shin := aim * (kick.shin as Vector3)
		# Primeiro erguer o joelho. No circular a canela fica atrás do
		# quadril por mais tempo, no teep o joelho aponta pelo centro.
		# Ao encostar, a captura volta a comandar o ponto de impacto.
		var chamber := motion.chamber * (1.0 - motion.contact)
		var height := -0.33 if low else (0.46 if high else 0.14)
		var lateral := 0.055 if frontal else (0.61 if high else 0.45)
		var tuck := -0.38 if frontal else (-0.17 if low else -0.29)
		if not motion.coming:
			# O bloqueio devolve a perna mais cedo. No vazio, o arco
			# continua e a subida do calcanhar fica para depois.
			if frontal or side_kick:
				var brake := 0.44 if motion.blocked else (0.24 if motion.landed else -0.14)
				chamber = clampf(chamber + brake * motion.return_arc * (1.0-motion.contact),0.0,1.0)
			else:
				# A tíbia começa a dobrar assim que a pressão diminui.
				# O bloqueio já antecipou a volta na curva da câmara.
				# Somar a ela outra devolução fazia o pé parar no ar.
				chamber = motion.chamber * (1.0-0.26*motion.contact)
			height -= 0.39 if low else (0.20 if frontal else 0.31)
			lateral *= 0.52 if frontal else 0.79
			tuck += 0.18 if low else 0.08
		# A abdução começa no quadril. A flexão do joelho leva
		# o calcanhar por fora antes da extensão e solta o alvo
		# para a solução de contato sem deslocar seu instante.
		var arc := motion.round_arc * (1.0-motion.contact)
		height += 0.38 * arc
		lateral += 0.43 * arc
		tuck -= 0.42 * arc
		var guide := Vector3(r.dir,height,side*lateral).normalized()
		var fold := Vector3(r.dir*tuck,-1.0,side*lateral*0.69).normalized()
		thigh = thigh.slerp(guide,chamber * (0.79 if motion.coming else 0.64)).normalized()
		var fold_gain := 0.64 if motion.coming else (0.65 if high and not frontal else 0.71)
		shin = shin.slerp(fold,chamber*fold_gain).normalized()
		if motion.coming:
			# Soltar a tíbia por último, sem alterar o instante do contato.
			var snap := motion.drive * (1.0-motion.drive) * (1.0-motion.contact)
			var late := 0.47 if low else (0.27 if frontal else 0.69)
			shin = shin.slerp(fold,snap*late + 0.235*arc).normalized()
		knee = hip + thigh*a
		ankle = knee + shin*b
		var instep := aim * (kick.foot as Vector3)
		var foot := Vector3(r.dir,0.21,0.0).normalized() if frontal else shin
		instep = instep.slerp(foot,0.47*chamber).normalized()
		toe = ankle + instep * FOOT * u
		# Esticada, a perna não diz para que lado dobra: quem diz é o peito do pé.
		front = instep.slide(hip.direction_to(ankle)) * 0.35 * u
	else:
		return support(r,kick,motion,ld,hip,drawn,u)

	knee = (drawn[0] as Vector3).lerp(knee, w)
	ankle = (drawn[1] as Vector3).lerp(ankle, w)
	toe = (drawn[2] as Vector3).lerp(toe, w)
	# Limitar a dobra depois da mescla com a passada. Mesmo duas
	# poses válidas podem encurtar demais o arco no ponto intermediário.
	# Distância mínima de 40% do alcance equivale a ~133° de flexão.
	var clearance := 0.05 + 0.35 * smoothstep(0.01,0.22,w) * (1.0-motion.contact)
	var bent := Motion.solve(hip, knee, ankle, knee - (hip + ankle) * 0.5 + front * w, a, b, clearance, 1.0)
	return [bent[0], bent[1], toe + (bent[1] as Vector3) - ankle, front * w]


## Apoio de um chute em pé. Os dedos ficam na marca da passada. O
## calcanhar sobe primeiro, gira com o joelho e só pousa depois de
## recolher a canela. A fase gravada dá o mesmo arco na reprise.
static func support(r: Rig2D, kick: Dictionary, motion: Motion, ld: String, hip: Vector3, drawn: Array, u: float) -> Array:
	var k := motion.technique
	if k in FightStage2D.SPINS or k == "chute_frontal_salto":
		return drawn
	var p := motion.leg_phase.x
	var at := motion.leg_phase.y
	if at <= 0.0 or p <= 0.0:
		return drawn
	var side := 1.0 if ld == "nl" else -1.0
	var ball: Vector3 = drawn[2]
	var heel: Vector3 = drawn[1]
	var knee: Vector3 = drawn[0]
	var phase := p / at
	var out := (p-at) / maxf(0.01,1.-at)
	var line := FightStage2D._straight_kick(k)
	var low := motion.zone in ["leg","legs"]
	var high := motion.zone == "head"
	var lateral := k.begins_with("chute_lateral")
	var feint := k.begins_with("chute_pergunta") or motion.variant == "chute_brasileiro"
	# Ângulo em relação ao adversário. No oblíquo a sola empurra na
	# linha do centro. No lateral, é o calcanhar que encara o alvo.
	var turn := 98.0 if low else (123.0 if high else 111.0)
	var pitch := 15.0 if low else (23.0 if high else 20.0)
	if line:
		turn = 28.0 if low else (39.0 if high else 34.0)
		pitch = 10.0 if low else 14.0
	elif lateral:
		turn = 120.0 if low else 129.0
		pitch = 14.0
	elif k == "chute_machado":
		turn = 65.0
		pitch = 10.0
	elif k in ["chute_interno","chute_baixo_dentro","chute_panturrilha_interno"]:
		turn = 62.0
	elif k.begins_with("chute_panturrilha"):
		turn = 82.0
	# O bloqueio interrompe o giro. Sem resistência a inércia abre
	# um pouco mais o quadril antes da recuperação.
	var caught := motion.blocked or motion.landed
	var start := 0.04 if motion.blocked else (0.09 if caught else 0.17)
	var finish := 0.78 if low else 0.90
	var open := smoothstep(0.08,0.94,phase)
	if feint:
		open = 0.31*smoothstep(0.08,0.55,phase) + 0.69*smoothstep(0.42,0.99,phase)
	var yaw := open * (1.-smoothstep(start,finish,out))
	var rise := smoothstep(0.015,0.73,phase)*(1.-smoothstep(start+.05,finish+.07,out))
	if not caught:
		turn += (3. if line else 13.) * smoothstep(0.,.16,out)
	var active := smoothstep(0.01,0.25,phase)*(1.-smoothstep(0.64,0.98,out))
	if active <= 0.:
		return drawn
	# Girar no plano da lona. Interpolar vetores opostos encurtaria o pé.
	var sole := heel.direction_to(ball)
	var from := atan2(sole.z*side,sole.x*r.dir)
	var heading := lerp_angle(from,deg_to_rad(turn),yaw)
	var flat := Vector3(r.dir*cos(heading),0.,side*sin(heading))
	var tilt := lerpf(asin(clampf(-sole.y,-1.,1.)),deg_to_rad(pitch),rise)
	var axis := flat*cos(tilt)+Vector3.DOWN*sin(tilt)
	# Se o atleta ainda estiver dando o passo, esperar a planta ficar
	# perto do piso antes de carregar o peso na base dos dedos.
	var a := r.thigh_length*u
	var b := r.shin_length*u
	var anchor := active*(1.-smoothstep(.03,.52,float(r._free_w[ld])))
	ball.y *= 1.-anchor*(1.-smoothstep(.03,.34,ball.y/u))
	heel = ball - axis*FOOT*u
	if not kick.is_empty():
		knee = knee.lerp(hip + Vector3(kick.brace_thigh)*a,float(kick.w))
	var pole := (knee-hip.lerp(heel,.5))/u
	pole = pole.lerp(flat*maxf(.55,pole.length()),.62*yaw)
	var held := Motion.solve(hip,knee,heel,pole,a,b,.05,1.)
	return [held[0],heel,ball]


## Quanto a perna gravada precisa virar para ir ao alvo desta luta. Com o pé no chão, nada.
static func _aim(kick: Dictionary, line: Vector3) -> Basis:
	var reach: Vector3 = kick.reach
	var axis := reach.cross(Vector3.UP).normalized()
	var had := atan2(reach.y, Vector2(reach.x, reach.z).length())
	var want := atan2(line.y, Vector2(line.x, line.z).length())
	var yaw := clampf(wrapf(atan2(-line.z, line.x) - atan2(-reach.z, reach.x), -PI, PI), -0.45, 0.45)
	var rise := float(kick.rise)
	return Basis(Vector3.UP, yaw * rise) * Basis(axis, clampf(want - had, -1.25, 0.45) * rise)


static func _target(kick: Dictionary, pair: Dictionary) -> Vector3:
	var zone := String(kick.zone)
	if zone == "head":
		return pair.head
	return pair.thigh if zone in ["leg", "legs"] else pair.chest


## Na cabeça, o chute de frente chega com a bola do pé, não com o
## tornozelo. O calcanhar segue atrás dos dedos, com a sola para o alvo.
static func _ball(r: Rig2D) -> Vector3:
	return Vector3(0.58 * r.dir, 0.815, 0.0).normalized()


static func _sole_target(r: Rig2D, pair: Dictionary, hip: Vector3) -> Vector3:
	var high: bool = pair.motion.zone=="head"
	var center: Vector3 = pair.aim.head if high else pair.aim.body
	var radius := 0.422 if high else 0.542
	var u := float(pair.joints.U)
	var skin := center + center.direction_to(hip) * (radius * float(pair.foe_u) + 0.091 * u)
	return skin - _ball(r) * (FOOT * 0.72 * u)


## O quadril avança durante a câmara sobre o pé de apoio. Só entra o
## alcance que falta à perna estendida, sem seguir o recuo do queixo.
static func thrust(r: Rig2D, pair: Dictionary, hip: Vector3) -> float:
	var m: Motion = pair.motion
	if not m.landed or m.zone not in ["head","body"] or not m.technique.begins_with("chute_frontal") or not pair.get("aim", {}).has("head"):
		return 0.0
	var delta := _sole_target(r, pair, hip) - hip
	var reach := (r.thigh_length + r.shin_length) * m.u * 0.988
	var forward := sqrt(maxf(0.0, reach * reach - delta.y * delta.y - delta.z * delta.z))
	var step := clampf(delta.x * r.dir - forward, 0.0, 1.40 * m.u)
	return step * m.drive * (1.0 - 0.85 * m.reaction) * r.dir


## A sola do chute de frente encosta no corpo: os últimos centímetros entram com o contato.
static func sole(r: Rig2D, kick: Dictionary, pair: Dictionary, hip: Vector3, leg: Array, motion: Motion, u: float) -> void:
	var sole_body: bool = motion.landed and motion.zone=="body" and motion.technique.begins_with("chute_frontal") and pair.get("aim",{}).has("body")
	if not (motion.landed or motion.blocked) or (motion.contact<=0.0 and (not sole_body or motion.coming)):
		return
	var focus := _target(kick, pair) - Vector3.RIGHT * r.dir * (0.43 + (0.30 if motion.blocked else 0.0)) * u
	var ankle: Vector3 = leg[1]
	var foot: Vector3 = leg[2] - ankle
	var fix := 0.63
	if motion.landed and motion.zone in ["head","body"] and motion.technique.begins_with("chute_frontal") and pair.get("aim", {}).has("head"):
		focus = _sole_target(r, pair, hip)
		foot = foot.normalized().slerp(_ball(r), motion.contact) * FOOT * u
		# Ao retirar a sola, dobrar o joelho antes de baixar o pé.
		# O corpo já começou a recuar, não persegui-lo com os dedos.
		if not motion.coming:
			focus += focus.direction_to(hip)*u*0.43*motion.return_arc
		fix = 1.04 if motion.zone=="head" else 1.39
	var goal := ankle + (focus - ankle).limit_length(fix * u) * motion.contact
	if sole_body:
		# No recolhimento a rotação do tornozelo pode empurrar a
		# planta para dentro da barriga. Projetar só a parcela que
		# atravessaria a superfície, sem prender o pé quando ele sai.
		var center: Vector3 = pair.aim.body
		var ball := goal+foot*0.72
		var radius := 0.542*float(pair.foe_u)+0.091*u
		var overlap := radius-center.distance_to(ball)
		if overlap>0.0:
			goal += center.direction_to(ball)*overlap*smoothstep(0.0,0.25,motion.travel)
	var knee: Vector3 = leg[0]
	var bent := Motion.solve(hip, knee, goal, knee - (hip + ankle) * 0.5, r.thigh_length * u, r.shin_length * u, 0.05, 1.0)
	leg[0] = bent[0]
	leg[1] = bent[1]
	leg[2] = (bent[1] as Vector3) + foot
