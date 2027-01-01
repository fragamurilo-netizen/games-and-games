extends RefCounted
## Últimos centímetros dos chutes circulares e joelhadas. A vista
## lateral entrega pontos no plano XY e a câmera espacial entrega XYZ.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const FRACTION := 0.84


static func _uses_shin(key: String) -> bool:
	# Esses golpes têm alvos próprios na sola, calcanhar ou peito
	# do pé, e os de panturrilha já saem do palco na altura correta.
	return not FightStage2D._straight_kick(key) and not key.begins_with("chute_lateral") \
		and not key.begins_with("chute_panturrilha") and key not in ["chute_chicote","chute_machado","chute_voador"]


## Ajusta a rotação da coxa sobre o quadril para que a patela encontre
## a superfície. Interseção de duas esferas no plano do golpe.
static func _knee(origin: Vector3, bend: Vector3, center: Vector3, radius: float, length: float) -> Vector3:
	var ray := center-origin
	var distance := ray.length()
	if distance < 0.001:
		return bend
	var axis := ray/distance
	var across := (bend-origin).slide(axis)
	if across.length_squared() < 0.0001:
		return bend
	var along := clampf((length*length + distance*distance - radius*radius) / (2.0*distance),-length,length)
	return origin + axis*along + across.normalized()*sqrt(maxf(0.0,length*length-along*along))


## A canela toca no terço distal. Resolver só até ali e prolongar o
## segmento até o tornozelo evita usar o pé como se fosse uma luva.
static func _adjust(r: Rig2D, u: float, foe_u: float, hip: Vector3, leg: Array, surface: Dictionary,
		zone: String, defense: String, knee_first: bool, weight: float, travel: float = 0.0, flank: float = 0.0) -> void:
	var knee: Vector3 = leg[0]
	var ankle: Vector3 = leg[1]
	var toe: Vector3 = leg[2]
	var point := knee if knee_first else knee.lerp(ankle,FRACTION)
	var center: Vector3
	var radius: float
	var shield_axis := Vector3.ZERO
	if defense == "check":
		center = Geometry3D.get_closest_point_to_segment(point,surface.knee,surface.ankle)
		shield_axis = Vector3(surface.knee).direction_to(surface.ankle)
		radius = 0.173
	elif defense in ["block","cover","shell","guard"]:
		center = Geometry3D.get_closest_point_to_segment(point,surface.elbow,surface.wrist)
		radius = 0.218
	elif zone in ["leg","legs"]:
		center = Geometry3D.get_closest_point_to_segment(point,surface.knee,surface.hip)
		shield_axis = Vector3(surface.knee).direction_to(surface.hip)
		radius = 0.287
	elif zone == "head":
		center = surface.head
		radius = 0.424
	else:
		center = surface.body
		radius = 0.542
	var gap := radius*foe_u + (0.211 if knee_first else 0.153)*u
	var thigh := r.thigh_length*u
	var shin := r.shin_length*u
	if knee_first:
		var aim := _knee(hip,knee,center,gap,thigh)
		var goal := knee + (aim-knee).limit_length(0.36*u)*weight
		var next := hip + hip.direction_to(goal)*thigh
		leg[0] = next
		leg[1] += next-knee
		leg[2] += next-knee
		return
	var outward := center.direction_to(point)
	if point.distance_to(center) < 0.165*u:
		# Em canais quase coincidentes usar o lado de onde vem a
		# canela, para não saltar de uma face do joelho à outra.
		outward = center.direction_to(hip)
		if not shield_axis.is_zero_approx():
			outward = outward.slide(shield_axis).normalized()
	if flank != 0.0:
		# O circular chega pelo lado de quem chuta: a canela cruza o corpo e o pé passa por trás. Apontada para o
		# meio do alvo, a perna entraria nele pela ponta do pé.
		var run := knee.direction_to(ankle)
		var across := (Vector3.BACK * flank).slide(run)
		if not shield_axis.is_zero_approx():
			across = across.slide(shield_axis)
		if across.length_squared() > 0.04:
			across = across.normalized()
			outward = across
			if zone == "body" and defense == "":
				# O tronco é mais largo do que fundo.
				gap += 0.20 * foe_u
	# Enquanto a canela está perto da superfície a correção que
	# impede o atravessamento sobrevive à liberação do alvo. A perna
	# que já se afastou nunca volta a ser puxada para o corpo.
	var overlap := gap-point.distance_to(center)
	if overlap>0.0:
		weight = maxf(weight,smoothstep(0.0,0.24,travel))
	var target := center + outward*gap
	var filmed := leg.size() > 3
	var goal := point + (target-point).limit_length((0.98 if flank != 0.0 else 0.59)*u)*(1.0 if filmed else weight)
	var pole := (knee-hip).slide(hip.direction_to(point))/u
	if filmed:
		# Chute gravado: esticada, a perna dobra para o lado do peito do pé.
		pole += Vector3(leg[3]).slide(hip.direction_to(goal))/u
	elif surface.has("flat"):
		# A perna quase estendida não define o lado da dobradiça
		# com precisão. No plano o joelho dobra para a frente.
		var axis := hip.direction_to(goal)
		pole = Vector3(axis.y,-axis.x,0.0)*r.dir
	elif pole.length_squared() < 0.0001:
		pole = Vector3.UP + Vector3.RIGHT*r.dir*0.21
	var result := Motion.solve(hip,knee,goal,pole,thigh,shin*FRACTION,0.29,1.0)
	var foot := Vector3(result[0]) + Vector3(result[0]).direction_to(result[1])*shin
	var instep := (toe-ankle).normalized().lerp(Vector3(result[0]).direction_to(foot),0.5*weight)
	if filmed:
		# O joelho gravado dobra e estica por ângulo: a correção entra e sai do mesmo jeito, sem segurar a perna reta.
		var bend := hip.direction_to(knee).slerp(hip.direction_to(result[0]),weight)
		var drop := knee.direction_to(ankle).slerp(Vector3(result[0]).direction_to(foot),weight)
		leg[0] = hip + bend*thigh
		leg[1] = Vector3(leg[0]) + drop*shin
		leg[2] = Vector3(leg[1]) + (toe-ankle).normalized().lerp(drop,0.5*weight).normalized()*0.55*u
		return
	var transition := smoothstep(0.0,0.61,weight)
	leg[0] = knee.lerp(result[0],transition)
	leg[1] = ankle.lerp(foot,transition)
	leg[2] = toe.lerp(foot + instep.normalized()*0.55*u,transition)


## O travão encosta o calcanhar acima do joelho. Quando há defesa,
## a canela erguida intercepta a sola. O joelho de ataque se mantém
## destravado mesmo com a perna quase no limite de extensão.
static func _heel(r: Rig2D, u: float, foe_u: float, hip: Vector3, leg: Array,
		surface: Dictionary, checked: bool, weight: float) -> void:
	if weight < .001:
		return
	var knee: Vector3 = leg[0]
	var ankle: Vector3 = leg[1]
	var toe: Vector3 = leg[2]
	var joint: Vector3 = surface.knee
	var end: Vector3 = surface.ankle if checked else surface.hip
	var center := joint.lerp(end, .37 if checked else .34)
	var axis := joint.direction_to(end)
	var normal := center.direction_to(hip).slide(axis)
	if normal.length_squared() < .01:
		normal = Vector3.LEFT*r.dir
	var up := Vector3.DOWN if surface.has("flat") else Vector3.UP
	var instep := (up + Vector3.RIGHT*r.dir*.18).normalized()
	var goal := center + normal.normalized()*((.17 if checked else .185)*foe_u + .101*u) - instep*.075*u
	var target := ankle + (goal-ankle).limit_length(1.94*u)*weight
	var pole := (knee-hip).slide(hip.direction_to(ankle))/u
	var guide := up + Vector3.RIGHT*r.dir*.42
	var solved := Motion.solve(hip,knee,target,pole.lerp(guide,weight*.73),r.thigh_length*u,r.shin_length*u,.32,1.)
	leg[0] = solved[0]
	leg[1] = solved[1]
	leg[2] = leg[1] + ankle.direction_to(toe).slerp(instep,weight)*.55*u


static func spatial(r: Rig2D, pair: Dictionary, side: String, hip: Vector3, leg: Array) -> void:
	var motion: Motion = pair.motion
	if motion.part not in ["k","l"] or side != motion.strike_side or r.boxing:
		return
	var surface: Dictionary = pair.aim
	if not surface.has("knee"):
		return
	var weight := smoothstep(0.0,0.92,motion.contact)
	if motion.variant == "chute_travao":
		_heel(r,motion.u,pair.foe_u,hip,leg,surface,motion.blocked,weight)
		return
	if not _uses_shin(motion.technique):
		return
	_adjust(r,motion.u,pair.foe_u,hip,leg,surface,motion.zone,motion.defense if motion.blocked else "",motion.part=="k",weight,motion.travel,1.0 if side == "n" else -1.0)


static func _flat(p: Vector2) -> Vector3:
	return Vector3(p.x,p.y,0.0)


static func planar(r: Rig2D, enemy: Rig2D, j: Dictionary, foe: Dictionary, cue: Dictionary, weight: float) -> void:
	var key := String(cue.k)
	if not _uses_shin(key) and cue.get("tecnica","") != "chute_travao":
		return
	var lead := enemy.lead()
	var other := lead+"l"
	var arm := lead+"a"
	var active := (r.lead() if String(cue.code).begins_with("L") else r.rear()) + "l"
	var leg := [_flat(j[active+"_kn"]),_flat(j[active+"_an"]),_flat(j[active+"_toe"])]
	var surface := {"flat":true,"head":_flat(foe.head),"body":_flat(Vector2(foe.neck).lerp(foe.hip,0.45)),
		"hip":_flat(foe.hip),"knee":_flat(foe[other+"_kn"]),"ankle":_flat(foe[other+"_an"]),
		"elbow":_flat(foe[arm+"_el"]),"wrist":_flat(foe[arm+"_wr"])}
	if cue.get("tecnica","") == "chute_travao":
		_heel(r,j.U,foe.U,_flat(j.hip),leg,surface,not cue.hit,weight)
	else:
		_adjust(r,j.U,foe.U,_flat(j.hip),leg,surface,cue.zone,cue.defense if not cue.hit else "",String(cue.code).ends_with("k"),weight)
	for k in 3:
		var label: String = ["_kn","_an","_toe"][k]
		j[active+label] = Vector2(leg[k].x,leg[k].y)
