extends RefCounted
## Últimos centímetros dos chutes circulares e joelhadas. A vista
## lateral entrega pontos no plano XY e a câmera espacial entrega XYZ.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const FRACTION := 0.84
const WHIP := 0.52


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
		radius = 0.10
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
				gap += 0.31 * foe_u
			elif zone in ["leg","legs"] and defense == "":
				# Com o peito do pé alinhado, deixar a ponta passar
				# ao lado do músculo e o terço distal tocar a coxa.
				gap += .093 * foe_u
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
	if motion.technique == "chute_obliquo":
		_heel(r,motion.u,pair.foe_u,hip,leg,surface,motion.blocked,weight)
		return
	if not _uses_shin(motion.technique):
		return
	_adjust(r,motion.u,pair.foe_u,hip,leg,surface,motion.zone,motion.defense if motion.blocked else "",motion.part=="k",weight,motion.travel,1.0 if side == "n" else -1.0)


## O chicote bate com o peito do pé e recolhe: na volta o pé contorna as costelas em vez de varrer por dentro delas.
static func whip(r: Rig2D, pair: Dictionary, side: String, hip: Vector3, leg: Array) -> void:
	var m: Motion = pair.motion
	var surface: Dictionary = pair.aim
	var axe := m.technique == "chute_machado" and m.zone == "head" and surface.has("head")
	if m.technique != "chute_chicote" and not axe or side != m.strike_side or not m.landed or not surface.has("body"):
		return
	var u := m.u
	var ankle: Vector3 = leg[1]
	var foot: Vector3 = leg[2] - ankle
	var goal := ankle
	if axe:
		# A sola do machado cai na cabeça onde ela está, e não onde o desenho a esperava.
		var near := Geometry3D.get_closest_point_to_segment(surface.head, goal, goal + foot)
		var gap := (surface.head as Vector3).distance_to(near) - 0.24 * float(pair.foe_u) - 0.09 * u
		goal += near.direction_to(surface.head) * clampf(gap, 0.0, 0.6 * u) * smoothstep(0.0, 0.92, m.contact)
	for part: String in ([] if axe else ["body", "chest"]):
		var center: Vector3 = surface[part]
		var near := Geometry3D.get_closest_point_to_segment(center, goal, goal + foot)
		var overlap := WHIP * float(pair.foe_u) + 0.09 * u - center.distance_to(near)
		if overlap > 0.0 and overlap < 0.5 * u:
			goal += center.direction_to(near) * overlap * smoothstep(0.0, 0.25, m.travel)
	if goal.is_equal_approx(ankle):
		return
	var bent := Motion.solve(hip, leg[0], goal, (leg[0] as Vector3) - (hip + ankle) * 0.5, r.thigh_length * u, r.shin_length * u, 0.05, 1.0)
	leg[0] = bent[0]
	leg[1] = bent[1]
	leg[2] = (bent[1] as Vector3) + foot


static func _flat(p: Vector2) -> Vector3:
	return Vector3(p.x,p.y,0.0)


static func planar(r: Rig2D, enemy: Rig2D, j: Dictionary, foe: Dictionary, cue: Dictionary, weight: float) -> void:
	var key := String(cue.k)
	if not _uses_shin(key) and key != "chute_obliquo":
		return
	var lead := enemy.lead()
	var other := lead+"l"
	var arm := lead+"a"
	var active := (r.lead() if String(cue.code).begins_with("L") else r.rear()) + "l"
	var leg := [_flat(j[active+"_kn"]),_flat(j[active+"_an"]),_flat(j[active+"_toe"])]
	var surface := {"flat":true,"head":_flat(foe.head),"body":_flat(Vector2(foe.neck).lerp(foe.hip,0.45)),
		"hip":_flat(foe.hip),"knee":_flat(foe[other+"_kn"]),"ankle":_flat(foe[other+"_an"]),
		"elbow":_flat(foe[arm+"_el"]),"wrist":_flat(foe[arm+"_wr"])}
	if key == "chute_obliquo":
		_heel(r,j.U,foe.U,_flat(j.hip),leg,surface,not cue.hit,weight)
	else:
		_adjust(r,j.U,foe.U,_flat(j.hip),leg,surface,cue.zone,cue.defense if not cue.hit else "",String(cue.code).ends_with("k"),weight)
	for k in 3:
		var label: String = ["_kn","_an","_toe"][k]
		j[active+label] = Vector2(leg[k].x,leg[k].y)


## O tornozelo gira com a tíbia, inclusive quando o círculo passa
## no vazio. As soluções de contato anteriores só conhecem o alvo.
static func flight(r: Rig2D, m: Motion, side: String, hip: Vector3, leg: Array) -> void:
	if m.part != "l" or m.strike_side != side or r.boxing or m.leg_phase.y <= 0.:
		return
	_fold(r,m.technique,m.leg_phase.x,m.leg_phase.y,m.blocked,m.landed,hip,leg,m.u,false,1. if side=="n" else -1.)


static func _fold(r: Rig2D, key: String, p: float, at: float, blocked: bool, landed: bool,
		hip: Vector3, leg: Array, u: float, flat: bool, flank := 0.) -> void:
	if key in FightEngine.SPINNING or at <= 0. or at >= 1.:
		return
	var wind := p/at
	var release := (p-at)/(1.-at)
	var active := smoothstep(.22,.64,wind)*(1.-smoothstep(.38,.71,release))
	if active < .0001:
		return
	# Quando passa no vazio o quadril deixa a perna cruzar a linha
	# do rival. A volta se completa sem prender os dedos no rosto.
	if not flat and not landed and not blocked and key.begins_with("chute_alto"):
		var swing := smoothstep(.59,.96,wind)*(1.-smoothstep(.18,.68,release))
		var yaw := .30*r.dir*flank*swing
		for n in 3:
			leg[n] = hip + (Vector3(leg[n])-hip).rotated(Vector3.UP,yaw)
	var knee: Vector3 = leg[0]
	var ankle: Vector3 = leg[1]
	var toe: Vector3 = leg[2]
	var shin := knee.direction_to(ankle)
	var thigh := hip.direction_to(knee)
	var forward := Vector3.RIGHT*r.dir
	var up := Vector3.DOWN if flat else Vector3.UP
	var lateral := key.begins_with("chute_lateral")
	var linear := FightStage2D._straight_kick(key) or lateral
	# Na defesa, o pé já recolhe enquanto o joelho ainda está
	# apontado para o alvo. No ar a extensão acompanha o giro.
	var low := key.begins_with("chute_baixo") or key.begins_with("chute_panturrilha")
	var axe := key == "chute_machado"
	var snap := r.family() in ["karate","tkd","savate"] or key.ends_with("chicote")
	var set_up := smoothstep(.18,.52,wind)*(1.-smoothstep(.56,.91,wind))
	var withdraw := smoothstep(.00 if blocked else (.055 if landed else .18),.23 if blocked else .38,release)
	withdraw *= 1.-smoothstep(.38,.77,release)
	var recoil := (.41 if blocked else (.19 if landed else .06)) * withdraw
	var load := set_up * (.055 if low else (.179 if snap or linear else .094))
	if not axe and recoil+load > .0001:
		var direction := -up - forward*(.36 if linear else .17)
		var fold := shin.slerp(direction.normalized(),recoil+load).normalized()
		var flex := thigh.angle_to(fold)
		if flex > deg_to_rad(131.):
			fold = fold.slerp(thigh,1.-deg_to_rad(131.)/flex)
		leg[1] = knee + fold*knee.distance_to(ankle)
		toe += Vector3(leg[1])-ankle
		ankle = leg[1]
		shin = fold
	# O joelho define para onde os dedos podem virar. Quando ele
	# estica, a projeção da vertical mantém o sentido da dobra.
	var pole := thigh.slide(shin)
	var upright := up*shin.dot(forward)-forward*shin.dot(up)
	if flat:
		pole = upright
	else:
		pole += upright * (.41 if linear else .16)
	if pole.length_squared() < .00001:
		return
	pole = pole.normalized()
	# Ângulo entre canela e dedos. No lateral o calcanhar sai
	# primeiro. O circular fecha o peito do pé no fim do arco.
	var angle := .39 if snap else (.345 if low else .45)
	if linear:
		angle = 1.61 if lateral else (1.48 if key=="chute_obliquo" else 1.42)
	elif axe:
		angle = .87 + .59*smoothstep(.79,1.,wind)
	else:
		angle += .33 * set_up + .36 * withdraw
	var instep := shin*cos(angle) + pole*sin(angle)
	if key.begins_with("chute_corpo"):
		instep += Vector3.BACK*flank*.59*active
	var old := ankle.direction_to(toe)
	if key.begins_with("chute_frontal") and not flat and landed:
		# O alvo do frontal já foi resolvido na bola do pé.
		active *= 1.-smoothstep(.76,.98,wind)*(1.-smoothstep(.04,.33,release))
	var way := old.slerp(instep.normalized(),active).normalized()
	if not flat and not linear and not axe:
		# O tornozelo esticado ainda guarda um ângulo com a canela: reto, o pé batia pela ponta dos dedos.
		var least := (.50 if key.begins_with("chute_corpo") else .26)*active
		var away := way.slide(shin)
		if shin.angle_to(way) < least and away.length_squared() > .00001:
			way = shin*cos(least) + away.normalized()*sin(least)
	leg[2] = ankle + way*.55*u


static func planar_flight(r: Rig2D, j: Dictionary, cue: Dictionary) -> void:
	var side := (r.lead() if String(cue.code).begins_with("L") else r.rear())+"l"
	var leg := [_flat(j[side+"_kn"]),_flat(j[side+"_an"]),_flat(j[side+"_toe"])]
	var blocked: bool = not bool(cue.hit) and cue.get("defense","") in ["block","cover","guard","parry","check","shell"]
	_fold(r,cue.k,cue.p,cue.at,blocked,cue.hit,_flat(j.hip),leg,j.U,true)
	for n in 3:
		j[side+["_kn","_an","_toe"][n]] = Vector2(leg[n].x,leg[n].y)
