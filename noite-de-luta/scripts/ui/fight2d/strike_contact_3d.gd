extends RefCounted
## O corpo que recebe o ataque é posado primeiro. A projeção seguinte
## conhece a posição final da guarda sem reler o esqueleto nem atrasar
## a colisão por um quadro. Os dois dicionários só vivem neste instante.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
## Da junta do cotovelo até a ponta que bate, em alturas de cabeça.
const ELBOW_TIP := 0.17
## Quanto o tronco entra para a cotovelada alcançar, e quanto a ponta do cotovelo é levada até o alvo.
const ELBOW_LEAN := 0.85
const ELBOW_FIX := 0.9


static func prepare(pair: Array) -> int:
	for i in pair.size():
		var motion: Motion = pair[i].motion
		if maxf(motion.contact, motion.travel) <= 0.001 or motion.part not in ["a","l","k","e"] or pair[i].grapple:
			continue
		# A cotovelada só procura o alvo quando entra limpa: na guarda e no vento ela segue o desenho do palco.
		if motion.part == "e" and not motion.landed:
			continue
		var surface := {}
		if not (motion.landed or motion.blocked):
			if motion.part == "a":
				pair[i].past = surface
				pair[1-i].receive = surface
				return 1-i
			continue
		pair[i].aim = surface
		pair[1-i].receive = surface
		return 1-i
	return 0


## Uma mão contra um rosto não termina no centro do rosto. A direção da
## normal vem da técnica. Um bloqueio interrompe o golpe na parte externa
## da guarda. A aparada recebe o punho antes de levá-lo para fora da linha.
static func _point(m: Motion, surface: Dictionary, shoulder: Vector3, tip: Vector3, flank: Vector3, u: float, mitt: bool) -> Vector3:
	if m.blocked:
		var wrist: Vector3 = surface.wrist
		var elbow: Vector3 = surface.elbow
		var palm := wrist + elbow.direction_to(wrist)*(0.393 if mitt else 0.323)*u
		var shield := Geometry3D.get_closest_point_to_segment(tip,elbow,palm)
		var normal := shield.direction_to(shoulder)
		var pad := (0.256 if m.zone=="head" else 0.217)*u
		if mitt:
			pad += 0.045*u*smoothstep(0.0,0.51,0.51-shield.distance_to(palm)/u)
		var spot := shield + normal*pad
		# Golpe quase alinhado com o antebraço: a luva para na lateral dele, sem entrar na guarda.
		var near := Geometry3D.get_closest_point_to_segment(spot,elbow,palm)
		if near.distance_to(spot) < pad*0.98:
			var side := normal.slide(elbow.direction_to(palm))
			if side.length() > 0.05:
				spot = near + near.direction_to(near.lerp(spot,0.5) + side*pad*0.5)*pad
		return spot
	if m.technique == "jab_ombro":
		var deltoid: Vector3 = surface.shoulder
		return deltoid + deltoid.direction_to(shoulder)*0.284*u
	if m.technique == "jab_peito":
		var chest: Vector3 = surface.chest
		return chest + chest.direction_to(shoulder)*0.523*u
	var high := m.zone == "head"
	var center: Vector3 = surface.head if high else surface.body
	var outward := center.direction_to(shoulder)
	if m.hook:
		if not high and m.technique.begins_with("gancho"):
			# O gancho de corpo sobe por baixo das costelas. O ombro
			# está acima do alvo e não é a direção de onde vem a luva.
			var axis := center.direction_to(surface.chest)
			outward = (outward + flank * 0.89).slide(axis) - axis * 0.40
		else:
			outward += flank * 0.705
	elif m.rising:
		outward += Vector3.DOWN * 0.726
		if m.variant == "soco_bolo":
			outward += flank*.43
	elif m.hammer:
		outward += Vector3.UP * 0.357 + flank * 0.18
	elif high:
		outward.y = lerpf(outward.y,0.007,0.51)
	outward += flank * m.glance*0.48
	var radius := 0.422 if high else 0.536
	return center + outward.normalized() * u * radius


## Quanto o corpo precisa entrar junto com o soco gravado. O braço tem o comprimento dele: quando a
## gravação deixa o ombro longe do alvo, quem fecha a distância é o quadril e o tronco, como na
## transferência de peso de verdade. O soco que errou não ganha esse empurrão.
static func lunge(r: Rig2D, pair: Dictionary, shoulder: Vector3) -> Vector3:
	var m: Motion = pair.motion
	if m.part == "e":
		return _elbow_step(r, pair, shoulder)
	if m.part != "a" or not (pair.get("aim", {}) as Dictionary).has("wrist"):
		return Vector3.ZERO
	var u := m.u
	var flank := Vector3.BACK if m.strike_side == "n" else Vector3.FORWARD
	var target := _point(m, pair.aim, shoulder, pair.aim.wrist, flank, float(pair.foe_u),r.boxing)
	var reach := (r.upper_arm + r.forearm) * u * r.reach_k + (0.629 if r.boxing else 0.44) * clampf(r.hand_size, 0.93, 1.12) * u
	# O gancho e o uppercut chegam com o cotovelo dobrado.
	var straight := m.landed and not m.blocked and m.technique in ["jab", "direto"]
	reach *= 0.80 if m.hook or m.rising else (1.0 if straight else 0.965)
	var line := target - shoulder
	var flat := sqrt(maxf(0.0, reach * reach - line.y * line.y))
	# Na curta distância o direto pode sair com o cotovelo quase
	# fechado. Frear a passada antes do contato preserva espaço para
	# projetar o antebraço. As solas continuam nos apoios da gravação.
	var brake := .62 * u if straight else (.50 * u if m.landed and not m.blocked and (m.hook or m.rising) else .0)
	var lack := clampf(absf(line.x) - sqrt(maxf(0.0, flat * flat - line.z * line.z)), -brake, 1.15 * u)
	return Vector3(signf(line.x) * lack * m.travel, 0.0, 0.0)


## Raio do alvo da cotovelada, do centro da cabeça ou do tronco até a ponta do cotovelo.
static func _elbow_radius(m: Motion, foe_u: float) -> float:
	return (0.422 if m.zone == "head" else 0.536) * foe_u + ELBOW_TIP * m.u


## A cotovelada só alcança o que o braço de cima alcança. Quando o ombro fica longe, o tronco entra junto.
static func _elbow_step(r: Rig2D, pair: Dictionary, shoulder: Vector3) -> Vector3:
	var m: Motion = pair.motion
	var surface: Dictionary = pair.get("aim", {})
	if not m.landed or not surface.has("head"):
		return Vector3.ZERO
	var center: Vector3 = surface.head if m.zone == "head" else surface.body
	var reach := r.upper_arm * m.u * r.reach_k + _elbow_radius(m, float(pair.foe_u))
	var line := center - shoulder
	var flat := sqrt(maxf(0.0, reach * reach - line.y * line.y))
	var lack := clampf(absf(line.x) - sqrt(maxf(0.0, flat * flat - line.z * line.z)), 0.0, ELBOW_LEAN * m.u)
	return Vector3(signf(line.x) * lack * maxf(m.travel, smoothstep(0.0, 0.5, m.contact)), 0.0, 0.0)


## A ponta do cotovelo termina na superfície do alvo, pelo lado de onde vinha. O ombro cede um pouco e o antebraço
## acompanha dobrado, do mesmo tamanho.
static func elbow(r: Rig2D, pair: Dictionary, side: String, chain: Array) -> void:
	var m: Motion = pair.motion
	if m.part != "e" or side != m.strike_side or not m.landed:
		return
	var surface: Dictionary = pair.get("aim", {})
	if not surface.has("head"):
		return
	var u := m.u
	var shoulder: Vector3 = chain[0]
	var tip: Vector3 = chain[1]
	var wrist: Vector3 = chain[2]
	var center: Vector3 = surface.head if m.zone == "head" else surface.body
	var from := center.direction_to(tip) if center.distance_squared_to(tip) > 0.000001 else center.direction_to(shoulder)
	var target := center + from * _elbow_radius(m, float(pair.foe_u))
	var force := smoothstep(0.0, 0.91, m.contact)
	if not m.coming and maxf(m.contact, m.through) > 0.0:
		# Depois da batida a cabeça recua: o cotovelo solta em vez de seguir o rosto.
		force = maxf(m.contact, m.through)
		target += target.direction_to(shoulder) * 0.26 * u * m.reaction * (1.0 - m.through)
	var end := tip + (target - tip).limit_length(ELBOW_FIX * u) * force
	var a := r.upper_arm * u * r.reach_k
	var need := shoulder.distance_to(end) - a
	shoulder += shoulder.direction_to(end) * clampf(need, -0.149 * u, 0.149 * u)
	end = shoulder + shoulder.direction_to(end) * a
	chain[0] = shoulder
	chain[1] = end
	chain[2] = wrist + (end - tip)


## O acolchoamento da luva fechada de boxe vai até 0,67 da altura
## da cabeça. Só a parte macia cede no impacto.
static func _padding(r: Rig2D, side: String, u: float) -> float:
	var hand := r.hand_near if side == "n" else r.hand_far
	var pressure := clampf(hand.z,0.0,1.0)
	if r.boxing:
		return (0.67 - 0.041*pressure)*clampf(r.hand_size,0.95,1.13)*u
	return 0.463*(1.0-0.093*pressure)*clampf(r.hand_size,0.93,1.12)*u


## O soco que errou passa rente: a luva e o antebraço contornam a cabeça que saiu da linha.
static func pass_by(r: Rig2D, pair: Dictionary, side: String, chain: Array) -> void:
	var m: Motion = pair.motion
	var surface: Dictionary = pair.past
	if m.part != "a" or side != m.strike_side or not surface.has("head"):
		return
	var u := m.u
	var glove := _padding(r,side,u)
	var head: Vector3 = surface.head
	var room := (0.663 if r.boxing else 0.56) * float(pair.foe_u)
	var elbow: Vector3 = chain[1]
	var wrist: Vector3 = chain[2]
	var line := elbow.direction_to(wrist)
	var close := Geometry3D.get_closest_point_to_segment(head, elbow, wrist + line * glove)
	var gap := close - head
	if gap.length() >= room:
		return
	# Abre para o lado em que o braço já passava, sem esticar nem encolher o soco.
	var out := gap.slide(line)
	if out.length() < 0.04 * u:
		out = (Vector3.BACK if side == "n" else Vector3.FORWARD).slide(line)
	var goal := wrist + out.normalized() * (room - gap.length()) * 1.12
	var a := r.upper_arm*u*r.reach_k
	var b := r.forearm*u*r.reach_k
	var locked := Motion.solve(chain[0], elbow, goal, elbow - (chain[0] as Vector3).lerp(wrist, 0.5), a, b, 0.1, 1.0)
	chain[1] = locked[0]
	chain[2] = locked[1]


## O comprimento do antebraço inclui provisoriamente o acolchoamento
## comprimido. Depois da solução o punho recua exatamente essa parcela.
static func punch(r: Rig2D, pair: Dictionary, side: String, chain: Array) -> void:
	var m: Motion = pair.motion
	if m.part != "a" or side != m.strike_side:
		return
	var surface: Dictionary = pair.aim
	if not surface.has("wrist"):
		return
	var u := m.u
	var flank := Vector3.BACK if side == "n" else Vector3.FORWARD
	var glove := _padding(r,side,u)
	var shoulder: Vector3 = chain[0]
	var elbow: Vector3 = chain[1]
	var wrist: Vector3 = chain[2]
	var tip := wrist + elbow.direction_to(wrist)*glove
	var target := _point(m,surface,shoulder,tip,flank,float(pair.foe_u),r.boxing)
	var force := smoothstep(0.0,0.91,m.contact)
	# Depois da batida a cabeça recua por inércia. Soltar a mão desde o
	# primeiro quadro da reação, para que ela não siga o queixo e depois
	# volte inteira de uma vez. A guarda, por sua vez, amortece a parada.
	if not m.coming and m.landed and maxf(m.contact, m.through) > 0.0:
		force = maxf(m.contact, m.through)
		var release := (0.38 if m.hook or m.hammer else 0.26) * u * m.reaction * (1.0 - m.through)
		target += target.direction_to(shoulder) * release
	if not r.boxing and not m.coming and m.contact>0.0 and not (m.hook or m.hammer or m.rising):
		var spring := (0.31 if m.blocked else 0.216)*m.return_arc*(1.0-m.through)
		target += target.direction_to(shoulder)*spring*u
	# O soco gravado já sai da guarda com o caminho corrigido: a distância entre onde a gravação
	# acertaria e onde está o alvo entra aos poucos, sem puxão no último quadro.
	var led: Array = pair.get("led", [])
	if not led.is_empty():
		var hit: Vector3 = shoulder + (led[0] as Vector3)*r.upper_arm*u*r.reach_k + (led[1] as Vector3)*(r.forearm*u*r.reach_k + glove)
		tip += (target-hit).limit_length(1.9*u)*m.travel*float(led[2])
		if m.coming:
			force = lerpf(force, pow(force, 7.0), float(led[2]))
	# A ponta do acolchoamento percorre um arco maior que o punho,
	# sobretudo quando o uppercut sobe por dentro da guarda.
	var correction := 0.923*u
	if r.boxing:
		correction += maxf(0.0,glove-0.45*u)
	elif m.landed and m.technique in ["jab","direto"]:
		# A troca de base pode deixar a mão gravada no plano do outro
		# ombro. Encaminhá-la até o alvo da simulação durante a extensão.
		# A solução do cotovelo abaixo ainda limita o alcance anatômico.
		var across := tip.distance_to(target)
		correction = lerpf(correction,maxf(correction,across),smoothstep(0.54,0.94,m.travel))
	var end := tip + (target-tip).limit_length(correction)*force
	var a := r.upper_arm*u*r.reach_k
	var b := r.forearm*u*r.reach_k
	var pole := (elbow-shoulder.lerp(wrist,0.5))/u
	var intent := flank*0.82 + Vector3.DOWN*0.29 if m.hook else Vector3.DOWN + flank*0.29
	if m.hook:
		# Manter cotovelo e punho num plano quase horizontal. O flanco
		# orienta a dobra mesmo quando o braço aponta para a câmera.
		intent = flank + Vector3.UP*(0.152 if m.zone=="head" else -0.308)
	elif m.hammer:
		intent = flank*0.63 + Vector3.UP*0.832
	var rotate := 0.86 if m.hook or m.hammer else 0.45
	if m.technique in ["jab", "direto"]:
		# A pronação eleva a ponta do cotovelo no fim do direto.
		# A mão chega pela frente, sem subir da cintura como no upper.
		var turn := smoothstep(.37, .95, m.travel)
		intent = intent.lerp(flank * .91 + Vector3.DOWN * .41, turn)
		rotate = lerpf(rotate, .79, turn)
	pole = pole.lerp(intent,rotate*force)
	# A escápula permite uma pequena protração. Além desse limite,
	# o alcance real do braço prevalece, inclusive em guarda oposta.
	var extra := clampf(shoulder.distance_to(end)-(a+b+glove)*0.995,0.0,0.149*u)
	# No uppercut muito curto, a luva fechada precisa de espaço entre
	# queixo e ombro. Recolher a escápula em vez de atravessar o rosto.
	if r.boxing:
		var folded := maxf(absf(a-b-glove)+0.003,(a+b+glove)*0.245)
		extra -= clampf(folded-shoulder.distance_to(end),0.0,0.181*u)
	shoulder += shoulder.direction_to(end)*extra*force
	var locked := Motion.solve(shoulder,elbow,end,pole,a,b+glove,0.244,1.0)
	var hinge: Vector3 = locked[0]
	var solved := hinge + hinge.direction_to(locked[1])*b
	var weight := maxf(smoothstep(0.0,0.38,maxf(m.contact,m.through)), 0.0 if led.is_empty() else float(led[2]) * smoothstep(0.0, 0.2, m.travel))
	chain[0] = shoulder
	chain[1] = elbow.lerp(hinge,weight)
	chain[2] = wrist.lerp(solved,weight)
	if weight > 0.0 and weight < 1.0:
		# No meio da mistura os ossos encolheriam: o braço é resolvido de novo até o punho misturado.
		var spot: Vector3 = chain[2]
		var whole := Motion.solve(shoulder,chain[1],spot,(chain[1] as Vector3)-(shoulder+spot)*0.5,a,b,0.1,1.0)
		chain[1] = whole[0]
		chain[2] = whole[1]


## Deslizamento da escápula sobre as costelas, antes da solução
## de braço. O ombro de ataque protege o queixo enquanto o punho
## sai, o do lado oposto fecha o cotovelo contra as costelas.
static func shoulder_slide(r: Rig2D, m: Motion, side: String, socket: Vector3, head: Vector3) -> Vector3:
	if m.part != "a" or m.upright < 0.1 or m.punch_guard <= 0.0 or r.boxing:
		return socket
	var u := m.u
	var send := float(m.strike_side == side)
	var roll := m.punch_guard * (1.0 - m._blend) * m.upright
	var aim := smoothstep(0.17,0.88,m.travel)
	var high := clampf((head.y-socket.y)/u - 0.264,0.0,0.35)
	var shrug := 0.149 if not m.hook else 0.115
	# No upper o ombro afunda ao carregar e sobe junto com a mão.
	var rise := (minf(high,shrug) * aim - (0.099 if m.rising else 0.035)*m.setup_arc) if send > 0.0 else 0.048*aim
	var glide := (0.078*aim-0.041*m.setup_arc) if send > 0.0 else -0.051*aim
	var fold := -0.040*aim*(1.0 if side=="n" else -1.0)
	return socket + Vector3(r.dir*glide,rise,fold)*u*roll*(1.0-0.24*r.winded)


## Repor o comprimento real dos dois ossos após a mistura da captura
## com a guarda. A mão que não golpeia protege a face no arranque e
## relaxa junto com o ombro, sem interferir em bloqueios e aparadas.
static func fit_guard(r: Rig2D, m: Motion, side: String, root: Vector3, elbow: Vector3, wrist: Vector3, head: Vector3) -> Array:
	var u := m.u
	var pole := (elbow - root.lerp(wrist, 0.5)) / u
	if m.survey.x>0.0:
		var front := side==r.lead()
		var flank := Vector3.BACK if side=="n" else Vector3.FORWARD
		# A luva cobre a maçã do rosto, o punho fica à altura
		# do queixo. Enviar o punho aos olhos faria o cotovelo
		# escapar para a frente e deixaria as costelas livres.
		var target := head + u*(Vector3(0.296*r.dir,-0.535,0.0)+flank*0.603)
		if front:
			var span := (r.upper_arm+r.forearm)*r.reach_k*u*m.survey.y
			var rise := clampf(head.y-m.survey.z*u-root.y,-span*0.71,span*0.71)
			var lane := clampf(head.z+(m.survey.w+flank.z*0.42)*u-root.z,-span*0.58,span*0.58)
			var along := sqrt(maxf(0.0,span*span-rise*rise-lane*lane))
			target = root+Vector3(r.dir*along,rise,lane)
		var amount := m.survey.x*m.upright*(1.0 if front else 0.81)
		wrist = wrist.lerp(target,amount)
		var tuck := Vector3.DOWN+flank*0.26 if front else Vector3.DOWN*1.19+flank*0.133-Vector3.RIGHT*r.dir*0.331
		pole = pole.lerp(tuck,amount)
	if m.weave_guard > 0.0:
		var flank := Vector3.BACK if side=="n" else Vector3.FORWARD
		var shell := head + u*(Vector3(r.dir*(0.506 if side==r.lead() else 0.309),-0.345,0.0)+flank*0.516)
		wrist = wrist.lerp(shell,m.weave_guard*0.93)
		pole = pole.lerp(Vector3.DOWN+flank*0.203,m.weave_guard*0.77)
	var gate := m.brace if side != m.strike_side and m.block <= 0.0 else 0.0
	if m._blend > 0.0:
		var prior: Motion = m._prior
		var hold := prior.brace if side != prior.strike_side and prior.block <= 0.0 else 0.0
		gate = lerpf(gate,hold,m._blend)
	if gate > 0.001:
		var flank := Vector3.BACK if side == "n" else Vector3.FORWARD
		var front := Vector3.RIGHT * r.dir
		gate = minf(gate,1.0)
		var cheek := head + u * (front * (0.57 if side == r.lead() else 0.36) + flank * 0.51 - Vector3.UP * (0.34 + 0.11 * r.winded))
		# Contra a mão aberta da guarda comprida o lado livre sai de
		# mais longe. Recolher cedo antes de descobrir a têmpora.
		var fold := m.punch_guard*(1.0-m._blend) if not r.boxing else 0.0
		var room := 0.49 + 0.47*fold
		wrist += (cheek - wrist).limit_length(room * u) * gate
		pole = pole.lerp(Vector3.DOWN + flank * 0.23 - front * 0.21, 0.42 * gate)
	if m.post>0.001 and side==r.lead() and m.part=="l":
		var flank := Vector3.BACK if side=="n" else Vector3.FORWARD
		var cover := head + u*(Vector3(1.72*r.dir,-0.22,0.0)+flank*0.49)
		wrist = wrist.lerp(cover,m.post)
		pole = pole.lerp(Vector3.DOWN+flank*0.38,m.post)
	return Motion.solve(root, elbow, wrist, pole, r.upper_arm * u * r.reach_k, r.forearm * u * r.reach_k, 0.10, 1.0)


## A gravação fornece o gesto individual. O alvo e a altura são os da
## luta. Conduzir o punho antes da colisão e recolhê-lo sem acompanhar
## a cabeça em recuo. O braço que equilibra o chute deixa a canela livre.
static func path(r: Rig2D, pair: Dictionary, side: String, arm: Array, head: Vector3) -> void:
	var m: Motion = pair.motion
	if side != m.strike_side or r.boxing or pair.grapple:
		return
	var w := maxf(m.balance,maxf(m.setup_arc,m.to_guard))*(1.0-m._blend)*(1.0-m.through)
	if w < 0.001 and m.wind_line.w == 0.0:
		return
	var root: Vector3 = arm[0]
	var elbow: Vector3 = arm[1]
	var wrist: Vector3 = arm[2]
	var u := m.u
	var flank := Vector3.BACK if side=="n" else Vector3.FORWARD
	var front := Vector3.RIGHT*r.dir
	var target := wrist
	var pole := (elbow-root.lerp(wrist,0.5))/u
	var bend := Vector3.DOWN + flank*0.215
	if m.part == "l":
		if m.balance <= 0.0:
			return
		w = m.balance*(1.0-m._blend)
		if m.straight_kick:
			target = head + (front*0.791 + flank*0.52 + Vector3.DOWN*0.246)*u
		else:
			target = root + (-front*1.15 + flank*0.934 + Vector3.DOWN*1.72)*u
			bend = flank*0.468 - front + Vector3.DOWN*0.37
	elif m.part == "a":
		if m.setup_arc > 0.0:
			var high := m.zone=="head"
			var slot := Vector3(1.742, -0.116 if high else -0.843, 0.48)
			var strength := 0.493
			if m.hook:
				slot = Vector3(1.473,-0.187 if high else -1.04,1.29)
				bend = flank + Vector3.DOWN*0.281
				strength = 0.796
			elif m.rising:
				slot = Vector3(0.866,-1.214 if high else -1.96,0.651)
				strength = 0.634
			elif m.hammer:
				slot = Vector3(1.084,0.558,1.11)
				bend = flank + Vector3.UP*0.321
				strength = 0.907
			target = head + (front*slot.x+Vector3.UP*slot.y+flank*slot.z)*u
			w *= strength
		else:
			target = head + (front*(0.729 if m.lead else 0.422) + flank*0.465 + Vector3.DOWN*0.27)*u
			# A mão que acabou de errar atravessa a linha por mais tempo.
			if not m.landed and not m.blocked:
				target -= flank*u*0.455*m.return_arc
	else:
		return
	var goal := wrist.lerp(target,w)
	var hinge := pole.lerp(bend,w)
	if m.wind_line.w > 0.:
		# Preservar o arco também quando o trecho de captura substitui o braço.
		var line := m.wind_line
		var weight := line.w*(1.0-m._blend)*(1.0-m.through)
		var guide := head + (front*line.x + Vector3.UP*line.y + flank*line.z)*u
		goal = goal.lerp(guide,weight)
		hinge = hinge.lerp(Vector3.DOWN + flank*(.89 if m.rising else .46),weight)
	var lock := Motion.solve(root,elbow,goal,hinge,r.upper_arm*r.reach_k*u,r.forearm*r.reach_k*u,0.16,1.0)
	arm[1] = lock[0]
	arm[2] = lock[1]
