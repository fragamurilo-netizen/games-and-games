extends RefCounted
## Correção da projeção lateral apenas no corpo a corpo. Os alvos são
## lidos dos dois esqueletos no mesmo quadro antes de aplicar as poses.
## Usa exclusivamente a ficha do lance e os canais gravados no replay.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")


static func _envelope(t: float, start: float, full: float, release: float, end: float) -> float:
	return smoothstep(start,full,t)*(1.0-smoothstep(release,end,t))


static func prepare(targets: Array, rigs: Array, cue: Dictionary) -> void:
	var kind := String(cue.get("type",""))
	var stage := String(cue.get("pos",""))
	var entry := kind == "queda"
	if stage != "clinch" and stage != "chao" and not entry:
		return
	var p := float(cue.get("p",0.0))
	var actor := int(cue.get("side",-1))
	var low := entry and String(cue.get("td","")) in ["double","single"]
	var stopped := low and not bool(cue.get("ok",false))
	var drive := 0.0
	if low:
		# Na defesa bem-sucedida, a pressão na cintura persiste até
		# desencaixar a cabeça, além do impulso inicial da entrada.
		drive = _envelope(p,0.13,0.36,0.79,0.974) if stopped else _envelope(p,0.12,0.35,0.45,0.66)
	var squeeze := 1.0 if stage == "clinch" else 0.0
	if entry:
		squeeze = 0.0 if low else _envelope(p,0.0,0.17,0.46,0.69)
	var side := (rigs[0] as Rig2D).dir
	if low and actor in [0,1]:
		var shooter: Rig2D = rigs[actor]
		# A mesma saída de cabeça de CombatMotion. Não trocar para o
		# outro ombro quando a reação do defensor chegar ao ponto máximo.
		side = (1.0 if shooter.rear()=="n" else -1.0) * (1.0 if actor==0 else -1.0)
	for i in 2:
		var me: Dictionary = targets[i]
		var foe: Dictionary = targets[1-i]
		var rig: Rig2D = rigs[i]
		var u := float(me.joints.U)
		var sign_z := side if i==0 else -side
		var hands := maxf(rig.hand_near.y,rig.hand_far.y)
		var tie := squeeze * smoothstep(0.0,0.62,hands)
		var phases: Array = cue.get("inside", [])
		var inside: Vector3 = phases[i] if stage == "clinch" and phases.size() == 2 else Vector3.ZERO
		me["inside"] = inside
		if stage == "clinch" and not entry and cue.has("holder"):
			me["grip"] = cue.grip
			me["holder"] = i == int(cue.holder)
			me["pull"] = float(cue.pull)
			me["turn_grip"] = float(cue.get("turn_grip",0.0))
			me["wall_load"] = float(cue.get("wall_load",0.0))
		# O braço se solta primeiro. A testa continua apoiada no lado
		# oposto durante a passagem do cotovelo, inclusive na reprise.
		tie = maxf(tie, 0.86 * maxf(inside.x,inside.y))
		me["shoot"] = drive if actor == i else 0.0
		if low and not stopped and actor == i and cue.has("takedown"):
			# Os dois braços leem a mesma perna da frente no single.
			# Na dupla cada um envolve a coxa do próprio lado.
			var lead := (rigs[1-i] as Rig2D).lead()
			var lane := 0.45 if lead == "n" else -0.45
			var knee: Vector2 = foe.joints[lead + "l_kn"]
			var ankle: Vector2 = foe.joints[lead + "l_an"]
			var z := float(foe.pelvis.z) + lane*float(me.foe_u)
			me["pick_knee"] = Vector3(knee.x,-knee.y,z)
			me["pick_ankle"] = Vector3(ankle.x,-ankle.y,z)
			me["takedown"] = cue.takedown
			me["release_nape"] = smoothstep(0.34,0.48,p)
		me["penetration"] = low and actor == i and (stopped or p < 0.65)
		me["frame"] = drive if actor != i else 0.0
		me["fall"] = _envelope(p,0.16,0.35,0.47,0.70) if entry and not low and actor != i else 0.0
		var influence := maxf(tie,drive)
		me["brace"] = influence
		var lean := influence
		if stage == "clinch" or entry:
			var face: Vector2 = me.joints.head
			var line := Geometry2D.get_closest_point_to_segment(face,foe.joints.neck,foe.joints.hip)
			var gap := face.distance_to(line)
			var radius := u*0.44 + float(me.foe_u)*0.525
			var required := sqrt(maxf(0.0,radius*radius-gap*gap))
			var contact := 1.0-smoothstep(0.66,1.56,gap/u)
			# O encaixe do ombro pode persistir por alguns quadros depois
			# de a mão soltar a perna. Liberar o pescoço só quando há espaço.
			var hold := 1.0-smoothstep(0.925,1.0,p) if stopped else 1.0
			lean = maxf(lean, hold*smoothstep(0.17,0.66,required/u))
			# Se a cabeça já está fora do tronco, basta um pequeno apoio.
			# A clavícula e a cintura dividem a mudança de profundidade.
			var target := maxf(required,contact*0.39*u)
			target += (0.23 * inside.x + 0.12 * inside.y) * u * contact
			if low and i == actor:
				target = maxf(target,u*0.8*drive)
			var lane := sign_z * clampf(target + sign_z*(float(foe.pelvis.z)-float(me.pelvis.z)),0.0,1.025*u)
			var delta := (lane-float(me.slip))*lean
			me.slip += delta
			foe.head.z += delta
		me["lean"] = lean
		me["neck_z"] = float(me.pelvis.z)+float(me.slip)*lerpf(0.526,0.73,lean)
		var neck2: Vector2 = me.joints.neck
		foe["nape"] = Vector3(neck2.x,-neck2.y,me.neck_z)
		foe.chest.z = float(me.pelvis.z)+float(me.slip)*lerpf(0.36,0.51,lean)
		# A guarda só fecha depois que os quadris chegaram à lona.
		var closure := 0.0
		var half := stage == "chao" and String(cue.get("g","")) == "meia" and int(cue.get("top",-1)) == 1-i
		if half or me.guard:
			closure = 1.0-smoothstep(0.61,1.38,float(me.pelvis.y)/u)
			if entry:
				closure *= smoothstep(0.57,0.85,p)
			elif kind in ["repoe","passa","raspa"]:
				closure *= smoothstep(0.4,0.88,p)
			elif kind == "levanta":
				closure *= 1.0-smoothstep(0.0,0.29,p)
		if half:
			var near := float(foe.pelvis.z) >= float(me.pelvis.z)
			var knee: Vector2 = foe.joints["nl_kn" if near else "fl_kn"]
			me["hook"] = Vector3(knee.x,-knee.y,float(foe.pelvis.z)+(0.36 if near else -0.36)*float(me.foe_u))
		me["closure"] = closure


## Girar o cotovelo sobre o eixo ombro-pulso afasta o antebraço do
## tronco sem soltar a mão e preserva o comprimento dos dois ossos.
static func arm(r: Rig2D, pair: Dictionary, near: bool, chain: Array, head: Vector3) -> void:
	_grip(r,pair,near,chain,head)
	if not pair.has("nape"):
		return
	var elbow: Vector3 = chain[1]
	var surface := Geometry3D.get_closest_point_to_segment(elbow,pair.nape,pair.hips)
	var gap := elbow.distance_to(surface)
	var goal := 0.755*float(pair.foe_u)
	var frame := float(pair.get("frame",0.0))
	if gap >= goal and frame<=0.0:
		return
	var shoulder: Vector3 = chain[0]
	var axis := shoulder.direction_to(chain[2])
	if axis.is_zero_approx():
		return
	var center := shoulder+axis*(elbow-shoulder).dot(axis)
	var offset := elbow-center
	var speed := axis.cross(offset).dot((elbow-surface).normalized())
	var turn := clampf(maxf(0.0,goal-gap)*speed/(speed*speed+0.016),-0.76,0.76)
	var trial := center+offset.rotated(axis,turn)
	if trial.distance_squared_to(Geometry3D.get_closest_point_to_segment(trial,pair.nape,pair.hips)) > gap*gap:
		chain[1] = trial
	if frame>0.0:
		var skull: Vector3 = pair.head
		for step in 2:
			var close := Geometry3D.get_closest_point_to_segment(skull,shoulder,chain[1])
			var distance := close.distance_to(skull)
			var margin := float(pair.foe_u)*0.46 + float(pair.joints.U)*0.24
			if distance>=margin:
				break
			var slope := axis.cross(close-shoulder).dot(skull.direction_to(close))
			var amount := clampf((margin-distance)*slope/(slope*slope+0.021),-0.58,0.58)
			var test := center + (Vector3(chain[1])-center).rotated(axis,amount*frame)
			if Geometry3D.get_closest_point_to_segment(skull,shoulder,test).distance_to(skull)>distance:
				chain[1] = test


## Um cotovelo solto pode estourar o alcance na passagem do desenho
## lateral para a pose 3D. Resolver o par de ossos preserva as proporções.
static func _grip(r: Rig2D, pair: Dictionary, near: bool, chain: Array, head: Vector3) -> void:
	var motion: Motion = pair.motion
	var high_block := motion.block if motion.zone in ["head","body"] and motion.defense != "check" else 0.0
	var close := float(pair.get("brace",0.0))
	var falling := float(pair.get("fall",0.0))
	var amount := maxf(high_block,maxf(close,falling))
	if amount < 0.001:
		return
	var state := r.hand_near if near else r.hand_far
	var side := "n" if near else "f"
	if motion.strike_side == side and motion.part in ["a","e"]:
		return
	var u := float(pair.joints.U)
	var unit := 0.5*(u+float(pair.foe_u))
	var flank := Vector3.BACK if near else Vector3.FORWARD
	var front := Vector3.RIGHT*r.dir
	var shoulder: Vector3 = chain[0]
	var elbow: Vector3 = chain[1]
	var wrist: Vector3 = chain[2]
	var pole := (elbow-shoulder.lerp(wrist,0.5))/u
	var target := wrist
	var bend := pole
	if high_block > 0.0:
		# Antebraços verticais, luvas fechadas à frente das têmporas
		# e cotovelos recolhidos, sem tentar tocar a luva que errou.
		var lead := r.lead() == side
		target = head + (front*(0.599 if lead else 0.401) + flank*(0.39 if lead else 0.476) - Vector3.UP*0.197)*u
		bend = Vector3.DOWN + flank*0.177 + front*0.19
		if lead and motion.defense == "parry":
			# A palma sai da linha do queixo, intercepta a luva
			# estendida e a empurra de lado. A mão de trás cobre.
			target = head + (front*1.449 - Vector3.UP*(0.235+0.134*motion.redirect) + flank*(0.358-0.559*motion.redirect))*u
			bend = Vector3.DOWN + flank*0.392 + front*0.41
		elif motion.ribs > 0.0 and motion.ribs_arm == side:
			# No bloqueio baixo o braço dobra inteiro e desce: o cotovelo encosta no osso da bacia, o punho fica
			# na altura do queixo. A outra mão continua entre a têmpora e o adversário.
			target = shoulder + (front*0.42 - Vector3.UP*0.30 + flank*0.02)*u
			bend = Vector3.DOWN + front*0.05 + flank*0.06
		elif lead and motion.zone == "body" and motion.ribs <= 0.0:
			target = shoulder + (front*0.736 - Vector3.UP*0.256 - flank*0.231)*u
			bend = Vector3.DOWN + front*0.168 - flank*0.071
		target -= front*u*0.113*motion.reaction
	else:
		var neck: Vector3 = pair.nape
		var hips: Vector3 = pair.hips
		var foe_head: Vector3 = pair.head
		var grip := smoothstep(0.02,0.85,state.y)
		if float(pair.shoot)>0.0:
			# A mão fecha por trás da coxa e o cotovelo fica por fora.
			# O quadril está no centro do tronco. A luva precisa contornar
			# a largura da bacia e o tecido antes de a palma girar para dentro.
			var hook := hips + flank*float(pair.foe_u)*1.188 - (front*0.074 + Vector3.UP*0.467)*unit
			bend = flank*1.25 + Vector3.DOWN*0.42
			if pair.has("pick_knee") and pair.takedown in ["single","single_baixa","ankle_pick"]:
				var low: bool = pair.takedown != "single"
				var heel := near and low
				var joint: Vector3 = pair.pick_ankle if heel else pair.pick_knee
				hook = joint + (front*0.21 + flank*(0.25 if heel else 0.31) + Vector3.UP*(0.07 if near else 0.16))*unit
				bend = flank*0.89 + Vector3.DOWN*(0.17 if heel else 0.52)
				if pair.takedown == "ankle_pick" and not near:
					var collar := neck.lerp(foe_head,0.22) + (front*0.32 + flank*0.31)*unit
					hook = collar.lerp(wrist,pair.release_nape)
			target = wrist.lerp(hook,0.81+0.19*grip)
		elif float(pair.frame)>0.0 or falling>0.0:
			# Ao defender a entrada, o peso vai sobre a escápula, não
			# em direção à lona. A mão oposta trava a linha do pescoço.
			var brace := neck.lerp(hips,0.185 if near else 0.095)
			brace += (flank*0.472+Vector3.UP*0.408)*unit
			if falling > 0.0:
				brace = neck + (flank*0.653+front*0.028)*unit
			target = brace
			bend = flank*0.77 + Vector3.DOWN*0.772
			if pair.frame > 0.0:
				# A cabeça entra por fora da coxa. Nesse lado o cotovelo
				# abre antes de a palma pressionar a nuca. Deixar o
				# braço na vertical atravessava a orelha de quem entra.
				var outside := (foe_head-hips).dot(flank)/unit
				var room := smoothstep(0.08,0.48,outside)
				var cap := foe_head + (front*0.55 + flank*0.41 + Vector3.UP*0.11)*unit
				target = target.lerp(cap,room)
				bend = bend.lerp(flank*1.32 + front*0.55 + Vector3.UP*0.21,room)
		else:
			# A altura já resolvida pelo rig distingue o laço na nuca
			# do encaixe sob o braço. Respeitar a mão que solta a pegada.
			var high := smoothstep(-0.53,0.015,(wrist.y-neck.y)/unit)
			var nape := neck.lerp(foe_head,0.235) + (front*0.146 + flank*0.422)*unit
			var rib := hips.lerp(neck,clampf((wrist.y-hips.y)/maxf(unit,neck.y-hips.y),0.25,0.77))
			var under := rib + (front*0.086 + flank*0.79)*unit
			target = wrist.lerp(under.lerp(nape,high),grip*0.86)
			bend = pole.lerp(flank*lerpf(0.64,0.51,high)+Vector3.DOWN*0.912,grip*0.82)
			# A posição da palma em 2D não distingue um laço alto de um
			# braço que trava a clavícula. Usar o eixo do rival em 3D.
			if pair.has("grip") and grip > 0.0:
				var pressure := float(pair.pull)
				var leading := side == r.lead()
				var contact := target
				var axis := Vector3.DOWN
				if pair.holder and pair.grip == "nuca":
					# Palmas sobrepostas atrás do occipital, cotovelos fechados.
					contact = neck.lerp(foe_head,0.54 if leading else 0.39)
					contact += (front * 0.38 + flank * (0.24 - 0.07*pressure)) * unit
					axis += flank * 0.22 - front * 0.28
				elif pair.holder:
					# Sob a axila, o abraço desce até a lombar. Na grade uma
					# mão estabiliza acima do cotovelo para impedir o giro.
					var post: bool = pair.grip == "grade" and leading
					contact = hips.lerp(neck,0.78 if post else (0.42 if leading else 0.34))
					contact += (front * (0.05 if post else 0.46) + flank * (0.77 if post else 0.58 - 0.12*pressure)) * unit
					axis += flank * (0.94 if post else 0.68)
				else:
					# Enquadrar o peito com o antebraço e procurar espaço
					# para entrar por dentro sem espelhar a mão do adversário.
					contact = neck.lerp(hips,0.12 if leading else 0.30)
					contact += (flank * (0.64 if leading else 0.76) - front * 0.31) * unit
					axis += flank * (0.30 if leading else 0.87)
				# No giro, a mão de dentro sustenta a pegada. A outra
				# desce da axila à lombar ou fecha o cotovelo da nuca.
				var turn := float(pair.get("turn_grip",0.0))
				if pair.holder and pair.grip == "cintura" and not leading:
					contact += (front*0.133 - flank*0.18 - Vector3.UP*0.205)*unit*turn
					axis += (flank*0.24 + Vector3.UP*0.35)*turn
				elif pair.holder and pair.grip == "nuca":
					contact -= flank*0.081*unit*turn
					axis += (front*0.16 - flank*0.21)*turn
				elif not pair.holder and leading:
					contact += (Vector3.UP*0.22 - flank*0.15)*unit*turn
					axis -= front*0.18*turn
				if pair.grip == "grade":
					# Quando a lombar toca a grade acaba o espaço para
					# unir as mãos. Ganhar a axila e fechar o cotovelo no
					# flanco. O defensor passa por cima e trava a clavícula.
					var load := float(pair.wall_load)
					var pin := load*(0.78+0.22*pressure)
					if pair.holder:
						var hook_target := hips.lerp(neck,0.85 if leading else 0.52)
						hook_target += (flank*(0.73 if leading else 0.63)+front*(0.21 if leading else 0.09))*unit
						contact = contact.lerp(hook_target,pin)
						axis = axis.lerp(Vector3.DOWN*0.72+flank*1.18+front*0.42,pin)
					else:
						var clamp_arm := neck.lerp(hips,0.085 if leading else 0.24)
						clamp_arm += (flank*(0.49 if leading else 0.62)-front*(0.37 if leading else 0.04))*unit
						contact = contact.lerp(clamp_arm,load)
						axis = axis.lerp(flank*(0.52 if leading else 1.30)+Vector3.DOWN*0.55+front*0.51,pin)
				target = target.lerp(contact,grip * 0.87)
				bend = bend.lerp(axis,grip * 0.79)
			if grip < 0.5:
				var post := foe_head.lerp(neck,0.66) + flank*unit*0.54
				var near_head := 1.0-smoothstep(0.36,1.59,wrist.distance_to(post)/unit)
				target = target.lerp(post,0.6*near_head*(1.0-grip))
	# Na esgrima, a palma passa entre os peitos antes de contornar
	# o braço. O cotovelo abre só depois que a mão alcança a axila.
	var inside: Vector3 = pair.get("inside", Vector3.ZERO)
	if side == r.rear() and not inside.is_zero_approx() and high_block == 0.0:
		var nape: Vector3 = pair.nape
		var underarm: Vector3 = nape.lerp(pair.hips,0.29)
		var pocket := shoulder + (front*0.61 + Vector3.DOWN*0.72 - flank*0.17)*unit
		target = target.lerp(pocket,inside.x)
		target = target.lerp(underarm + (flank*0.57-front*0.29)*unit,inside.y)
		target = target.lerp(underarm + (flank*0.682+front*0.347+Vector3.UP*0.237)*unit,inside.z)
		bend = bend.lerp(Vector3.DOWN - flank*0.184,inside.x)
		bend = bend.lerp(Vector3.DOWN*0.37 + flank*0.95,inside.y*0.55 + inside.z*0.60)
	var reach := (1.0-clampf(state.z,0.0,1.0))*amount
	# Misturar alvo e polo antes da IK. Interpolar as juntas já
	# resolvidas encurtava o antebraço na entrada e saída da pegada.
	wrist += (target-wrist).limit_length(1.87*u)*reach*amount
	pole = pole.lerp(bend,reach*amount)
	var upper := r.upper_arm*u*r.reach_k
	var fore := r.forearm*u*r.reach_k
	var lock := Motion.solve(shoulder,elbow,wrist,pole,upper,fore,0.257,1.0)
	chain[1] = lock[0]
	chain[2] = lock[1]


## A lombar do adversário dá o alvo para os calcanhares. O joelho abre
## para o flanco e o tornozelo de cima passa por trás do outro.
static func guard(r: Rig2D, pair: Dictionary, near: bool, hip: Vector3, leg: Array) -> void:
	var weight := float(pair.get("closure",0.0))
	if weight <= 0.001:
		return
	var u := float(pair.joints.U)
	var knee: Vector3 = leg[0]
	var ankle: Vector3 = leg[1]
	var toe: Vector3 = leg[2]
	var pelvis: Vector3 = pair.hips
	var spine := Vector3(pair.nape) - pelvis
	var behind := Vector3(spine.y,-spine.x,0).normalized()*r.dir
	var side := Vector3.BACK if near else Vector3.FORWARD
	var level := 0.34 if near else 0.245
	var wrap := pelvis + spine*level + behind*(0.72*float(pair.foe_u)) - side*0.092*u
	var pole := side*1.07 + Vector3.UP*0.724
	var foot := behind*0.33 - side*0.63 - Vector3.UP*0.68
	if pair.has("hook"):
		# Na meia-guarda um calcanhar fica junto ao tatame e o outro
		# cruza a coxa presa. Usar o joelho do adversário como referência.
		var hook: Vector3 = pair.hook
		var outer := (hook.z > float(pair.pelvis.z)) == near
		var stride := Vector3.RIGHT*r.dir
		wrap = hook + stride*(0.19 if outer else 0.36)*u
		wrap.y = maxf(0.21*u,hook.y+0.42*u) if outer else 0.21*u
		wrap += side*(0.015 if outer else 0.55)*u
		pole = side*1.28 + Vector3.UP*(0.85 if outer else 0.29)
		foot = stride*0.66 - side*0.6 - Vector3.UP*(0.51 if outer else 0.06)
	var folded := Motion.solve(hip,knee,ankle.lerp(wrap,weight),pole,r.thigh_length*u,r.shin_length*u,0.34,1.0)
	var step: Vector3 = folded[1]
	var tip := step + foot.normalized()*0.55*u
	leg[0] = knee.lerp(folded[0],weight)
	leg[1] = step
	leg[2] = (toe+step-ankle).lerp(tip,weight)


## Entrada nas pernas. O ponto do joelho é o centro da articulação, não
## a pele da patela. Quando a canela deita, o peso passa ao antepé.
static func kneel(r: Rig2D, near: bool, u: float, stride: Array) -> void:
	var knee: Vector3 = stride[0]
	var ankle: Vector3 = stride[1]
	var toe: Vector3 = stride[2]
	var down := 1.0 - smoothstep(0.31, 0.93, knee.y/u)
	var rear := smoothstep(0.26, 0.97, (knee.x-ankle.x)*r.dir/u)
	var load := down*rear
	var pad := (0.283 + 0.048*clampf(r.leg_k - 0.85, 0.0, 0.65))*u
	knee.y = maxf(knee.y, pad)
	if load > 0.001:
		# Calcanhar alto, dedos dobrados na lona e tornozelo atrás do
		# joelho. O pé roda com a tíbia em vez de inverter na flexão.
		var lateral := 1.0 if near else -1.0
		var shin := Vector3(-r.dir, 0.0, 0.12*lateral).normalized()
		var heel := 0.486*u
		var length := r.shin_length*u
		var reach := sqrt(maxf(0.0, length*length - pow(heel - knee.y, 2.0)))
		var target := knee + shin*reach
		target.y = heel
		var axis := Vector3(0.49*r.dir, -0.825, 0.255*lateral).normalized()
		var facing := (toe-ankle).normalized().lerp(axis,load).normalized()
		ankle = ankle.lerp(target,load)
		toe = ankle + facing*0.55*u
	# Durante a troca de base o outro pé pode apontar verticalmente
	# para a lona. Limitar a flexão antes que o antepé vire do avesso.
	var direction := (toe-ankle).normalized()
	if direction.y < -0.65 and direction.x*r.dir < 0.41:
		var axis := Vector3(0.69*r.dir, -0.685, 0.23 if near else -0.23).normalized()
		var curl := 1.0-smoothstep(0.13, 0.41, direction.x*r.dir)
		toe = ankle + direction.lerp(axis,curl).normalized()*0.55*u
	var clearance := 0.023*u*smoothstep(0.36, 0.83, (ankle.y-toe.y)/(0.55*u))
	var lift := maxf(0.0, maxf(clearance-toe.y, -ankle.y))
	stride[0] = knee
	stride[1] = ankle + Vector3.UP*lift
	stride[2] = toe + Vector3.UP*lift


## Rolar o rádio acompanha o tipo e a fase do golpe. A mão fecha antes
## de tocar o alvo. Uma extensão de braço para aparar ou agarrar mantém
## o polegar livre e aponta a palma ao adversário, inclusive no replay.
static func hand_pose(r: Rig2D, pair: Dictionary, sd: String, axis: Vector3,
		outside: Vector3, front: Vector3, spread: float, impact: float) -> Array:
	var m: Motion = pair.get("motion")
	var lead := sd.begins_with(r.lead())
	# Abertura curta na guarda. O gesto de aparar, a pegada e o apoio
	# no chão continuam usando a abertura pedida pela ação.
	var ready := .155 if lead else .092
	var open := lerpf(ready, spread, smoothstep(.26, .86, spread))
	var back := (outside + front * (.91 if lead else .78)).normalized()
	var curl := .085
	var clench := impact
	if m != null:
		var grasp := r.hand_near.y if sd == "na" else r.hand_far.y
		var grip := maxf(float(pair.get("brace", 0.0)), grasp)
		if grip > 0.0:
			# Na entrada nas pernas, encostar o lado côncavo da mão
			# no flanco. O defensor apoia a palma sobre as costas.
			var press := float(pair.get("frame", 0.0))
			var side := Vector3.BACK if sd == "na" else Vector3.FORWARD
			var support := side.lerp(Vector3.UP, press*0.87)
			back = back.lerp(support, grip)
			open = lerpf(open, 0.47 + 0.35*press, grip)
			curl = lerpf(curl, 0.42 - 0.33*press, grip)
		if lead and m.defense == "parry":
			open = lerpf(open, 0.88, m.block)
			clench *= 1.0-m.block
			back = back.lerp(-Vector3.RIGHT*r.dir, m.block)
		elif m.block > 0.0:
			open = lerpf(open, 0.32, m.block)
		if m.strike_side == sd.left(1) and m.part == "a":
			var drive := maxf(m.contact, m.travel)
			clench = maxf(clench, smoothstep(0.02, 0.41, drive + m.windup*0.47))
			var roll := smoothstep(0.13, 0.95, drive)
			var knuckles := Vector3.UP
			if m.hook:
				knuckles = (outside*0.87 + Vector3.UP*0.47).normalized()
			elif m.rising:
				knuckles = (outside*0.55 + Vector3.RIGHT*r.dir).normalized()
			back = back.lerp(knuckles, roll)
	# Projeção perpendicular ao antebraço antes da torção. Se o punho
	# sobe vertical, continua havendo uma direção lateral para o dorso.
	back -= axis*axis.dot(back)
	if back.length_squared() < 0.04:
		back += outside*0.25
	return [back.normalized(), open*(1.0-clench), curl*(1.0-clench)]


## A passada registrada guarda onde o metatarso toca a lona. Uma mistura
## com a marcha e a correção de alcance podem deslocar a articulação.
## Recuperar esse ponto girando o calcâneo e ceder quando o pé está no ar.
static func plant(r: Rig2D, ld: String, m: Motion, hip: Vector3, knee: Vector3,
		ankle: Vector3, toe: Vector3, mark: Vector3, tracking: float, u: float) -> Array:
	if ld.begins_with(m.strike_side) and m.part in ["l", "k"]:
		# Mesmo o pé que vai chutar começa no apoio. Não trocar
		# o marcador da captura pela posição do tornozelo antes de
		# o joelho armar e a sola despregar.
		if m.coming and m.drive < 0.06 and not r.boxing:
			var release := maxf(float(r._free_w[ld]),maxf(m.chamber,m.windup))
			var firm := (1.0-smoothstep(0.015,0.56,release)) * tracking
			var slide := (mark-toe).limit_length(0.22*u)*firm
			if slide.length_squared()>0.000001:
				var pole := knee-(hip+ankle)*0.5
				var bend := Motion.solve(hip,knee,ankle+slide,pole,r.thigh_length*u,r.shin_length*u,0.1,1.0)
				return [bend[0],ankle+slide,toe+slide]
		# Na emenda da captura com a volta à guarda, o tornozelo pode
		# recuar demais e tocar a própria coxa. A perna fica livre para
		# atingir o alvo e só ganha limite depois do contato.
		if m.part=="l" and m.zone=="head" and not m.coming and not m.straight_kick:
			var span := (r.thigh_length+r.shin_length)*u
			var clearance := 0.405*(1.0-m.contact)
			if hip.distance_to(ankle) < clearance*span:
				var pole := knee-(hip+ankle)*0.5
				var pose := Motion.solve(hip,knee,ankle,pole,r.thigh_length*u,r.shin_length*u,clearance,1.0)
				toe += Vector3(pose[1])-ankle
				return [pose[0],pose[1],toe]
		return [knee, ankle, toe]
	var weight := 1.0-smoothstep(0.085,0.49,float(r._free_w[ld]))
	var contact := weight * (1.0-smoothstep(0.17,0.57,minf(ankle.y,toe.y)/u))
	if contact < 0.001 or knee.y < 0.51*u:
		return [knee, ankle, toe]
	var ray := (toe-ankle).normalized()
	var lift := clampf(-ray.y, -0.20, 0.81)
	var flat := Vector3(ray.x, 0.0, ray.z).normalized()
	var active := contact*smoothstep(0.52,1.04,knee.y/u)
	if m.kick < 0.01 and m.part not in ["l", "k"]:
		# Durante a troca de trecho de captura, o calcanhar pode ultrapassar
		# os dedos. O pé gira para o lado do lutador, sem trocar de ponta.
		var invert := 1.0-smoothstep(0.04,0.54,flat.x*r.dir)
		var yaw := Vector3(r.dir,0.0,0.66 if ld=="nl" else -0.66).normalized()
		flat = flat.lerp(yaw,invert*active).normalized()
	var leveled := flat*sqrt(maxf(0.0, 1.0-lift*lift)) - Vector3.UP*lift
	var axis := ray.lerp(leveled,active).normalized()
	# Na passagem para o chute o desenho reassume a perna, mas a
	# bola do pé de apoio mantém a marca até terminar a rotação.
	var grip := tracking
	if m.part in ["l","k"] and not r.boxing:
		grip = maxf(grip,1.0-smoothstep(0.02,0.115,mark.y/u))
	var pin := toe.lerp(mark, grip*weight)
	# O calcanhar fica livre para subir. Absorver pequenas oscilações
	# verticais do marcador enquanto o antepé está sob carga.
	var sole := minf(pin.y, pin.y-axis.y*0.55*u)
	var load := active*(1.0-smoothstep(0.045,0.17,sole/u))
	pin.y -= minf(sole,0.0) + maxf(sole,0.0)*load
	var heel := pin - axis*0.55*u
	var delta := (heel-ankle).limit_length((0.42+0.58*tracking)*u)
	if delta.length_squared() > 0.0000001:
		var pole := knee - (hip+ankle)*0.5
		var change := smoothstep(0.0,0.21,delta.length()/u)
		ankle += delta
		knee = Motion.solve(hip,knee,ankle,pole,r.thigh_length*u,r.shin_length*u,0.1,change)[0]
	toe = ankle + axis*0.55*u
	return [knee, ankle, toe]
