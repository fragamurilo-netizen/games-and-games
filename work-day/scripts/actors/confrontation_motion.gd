extends RefCounted
## O contato acontece pelo relógio do encontro, inclusive ao pausar ou acelerar.
## Não sorteia acertos nem move a simulação. Os efeitos leem o mesmo intervalo.
const B = preload("res://scripts/actors/body/bones.gd")
var kind := ""
var role := ""
var outcome := ""
var reaction := ""
var fallen := false
var seated := false
var struck := false
var blood := false
var counter := false
var time := 0.0
var relative := 0.0
var counter_time := 0.0
var weight := 0.0
var distance := 0.0
var grip := 0.0
var kick := 0.0
var target := Vector3.ZERO
var yaw := 0.0
var gun_pitch := 0.0
var gun_roll := 0.0
var gun_yaw := 0.0
var _seat_target := false
var _other_height := 1.72
var _counter_hit := false


static func _pulse(t: float, start: float, peak: float, hold: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(hold, end, t))


func read(w: Worker, shot: Dictionary, rescue: Dictionary) -> void:
	kind = ""
	weight = 0.0
	grip = 0.0
	kick = 0.0
	fallen = false
	struck = false
	blood = false
	if shot.is_empty() and not rescue.get("down", false):
		return
	if shot.is_empty():
		kind = rescue.get("kind", "punch")
		role = "target"
		outcome = w.emp.mente.get("casualty", "critical")
		seated = HumanAnimator.is_seated_pose(w._pose)
		relative = 1.5 * float(rescue.elapsed)
		fallen = true
		struck = true
		blood = rescue.get("blood", true)
		weight = 1.0
		counter = false
	else:
		kind = shot.kind
		role = shot.role
		# No close o centro do corpo pode sair do enquadramento enquanto
		# as mãos continuam em primeiro plano. Preserve o detalhe até guardar.
		if kind == "shoot" and role == "boss" and is_instance_valid(Worker.view_cam):
			if Worker.view_cam.global_position.distance_squared_to(w.global_position) < 12.25:
				w.anim.lod = 0
				w.anim.face_on = true
		outcome = shot.outcome
		reaction = shot.reaction
		target = shot.position
		time = 1.5 * float(shot.elapsed)
		relative = time - 1.5 * float(shot.impact)
		counter = shot.get("counter", false)
		counter_time = time - 1.5 * float(shot.get("counter_at", 0.0))
		_counter_hit = shot.get("wound",false)
		_seat_target = shot.get("seated",false)
		_other_height = shot.get("target_height" if role == "boss" else "boss_height",1.72)
		seated = (role == "target" and _seat_target) or (role == "audience" and HumanAnimator.is_seated_pose(w._pose))
		var delta := target - w.global_position
		distance = shot.get("distance",delta.length())
		yaw = clampf(rad_to_deg(angle_difference(w._yaw, atan2(delta.x, delta.z))), -67,67)
		struck = role == "target" and shot.hit
		fallen = struck and outcome in ["critical", "fatal"]
		blood = struck and outcome in ["hurt", "critical", "fatal"]
		if role == "boss" and counter and counter_time >= 0.0:
			struck = true
			blood = _counter_hit
		var begin := 0.18 + w.anim._var * 0.28 if role == "audience" else 0.0
		weight = smoothstep(begin, begin + 0.26, time)
		if not fallen:
			weight *= smoothstep(0.0, 0.39, float(shot.duration) * 1.5 - time)
	_face(w.anim)


func _face(a: HumanAnimator) -> void:
	a.emo = a.emo.duplicate()
	var shock := _pulse(counter_time if role == "boss" and counter else relative, -0.06, 0.07, 0.25, 0.73)
	var fear := role == "audience" or (role == "target" and kind == "shoot")
	var eyes := 30.0 * shock if role != "audience" else -5.0
	if fallen:
		eyes = 31.0
		a.talking = false
	elif role == "boss" and not struck:
		eyes = 3.0
	a.emo.sobrancelha = lerpf(a._e("sobrancelha"), 0.86 if fear else -0.53, weight)
	a.emo.franze = lerpf(a._e("franze"), 0.45 if fear else 0.96, weight)
	a.emo.sorriso = lerpf(a._e("sorriso"), -0.82, weight)
	a.emo.palpebra = lerpf(a._e("palpebra"), eyes, weight)
	a.emo.boca_abre = (7.0 if fear else 1.1 + 9.0 * shock) * weight


func pose(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var base := r.duplicate()
	var offset := root
	if role == "audience":
		_witness(a, r, root)
	elif role == "boss":
		match kind:
			"punch":
				if counter and counter_time > -0.64:
					var blend := smoothstep(-0.64, -0.27, counter_time)
					var guard := _punch(a,r,root,relative)
					var before := r.duplicate()
					var back := _recoil(a,r,root,counter_time,not _counter_hit)
					offset = guard.lerp(back,blend)
					_mix(r,before,blend)
				else:
					offset = _punch(a,r,root,relative)
			"shoot":
				offset = _fire(a,r,root)
			"prank":
				offset = _prank(a,r,root)
	else:
		if kind == "prank":
			offset = _protest(a,r,root)
		else:
			offset = _recoil(a,r,root,relative,outcome == "miss")
			if fallen:
				offset = _fall(a,r,offset)
			elif counter and counter_time > -1.03:
				var blend := smoothstep(-1.03,-0.62,counter_time)
				var before := r.duplicate()
				offset = offset.lerp(_punch(a,r,root,counter_time),blend)
				_mix(r,before,blend)
	_mix(r, base, weight)
	return root.lerp(offset, weight)


static func _mix(r: Array, start: Array, t: float) -> void:
	if t >= 1.0:
		return
	for i in B.MAIN:
		r[i] = (start[i] as Quaternion).slerp(r[i], t)


func _torso(a: HumanAnimator, r: Array, pitch: float, twist: float, roll: float, head: float, face: float) -> void:
	r[B.COLUNA] = a.qx(pitch * 0.52) * a.qy(twist * 0.46)
	r[B.PEITO] = a.qx(pitch * 0.48) * a.qy(twist * 0.54) * a.qz(roll)
	r[B.PESCOCO] = a.qy((face - twist)*0.25) * a.qx(-0.34*pitch)
	r[B.CABECA] = a.qy((face - twist)*0.66) * a.qx(head - 0.66*pitch)
	a._eye_lead = a._eye_lead.lerp(Vector2(0.15*face,-0.35*head),weight)


func _wrist(a: HumanAnimator, r: Array, root: Vector3, s: int, point: Vector3, angle: float, flip := 0.0) -> void:
	a._reach_handle(r,root,s,root + point * a.H,1.0,a.qx(-angle) * a.qy(flip * s),smoothstep(0.69,0.88,point.y))


func _plant(a: HumanAnimator, r: Array, root: Vector3, push: float) -> void:
	for s: int in [1,-1]:
		var toes := B.DEDOS_PE_E if s == 1 else B.DEDOS_PE_D
		var angle := a.qy(10.0*s)
		var flex := push*8.0 if s < 0 else 0.0
		var foot := angle*a.qx(flex)
		var ball := a.sk.get_bone_rest(toes).origin
		var anchor := Vector3(0.081*a.H*s,float(a.j.get("ankle",0.07))+0.007,(0.047*s+0.053*push)*a.H)
		anchor += angle*ball - foot*ball
		a.support_motion.plant(a,r,root,s,anchor,foot,flex)


func _punch(a: HumanAnimator, r: Array, root: Vector3, t: float) -> Vector3:
	var wind := _pulse(t,-0.79,-0.37,-0.23,0.0)
	var hit := _pulse(t,-0.21,0.0,0.035,0.38)
	var follow := _pulse(t,-0.11,0.07,0.14,0.52)
	var low := _seat_target and role == "boss"
	var offset := root
	if not seated:
		offset += Vector3(0.024 * wind,-0.041 * wind - (0.115 if low else 0.044) * hit,0.13 * hit - 0.034 * wind)
		_plant(a,r,offset,hit)
	_torso(a,r,(27.0 if low else 13.0)*hit + 5.0*follow, -23*wind + 29*hit, -5*follow, 2.0 + (15.0 if low else 0.0), yaw)
	var reach := clampf((distance - 0.224 - offset.z) / a.H,0.20,0.44)
	var guard := Vector3(-0.097 - 0.04*wind,0.755,0.157 - 0.063*wind)
	var level := (_other_height - 0.114 - (0.326 if low else 0.0) - offset.y)/a.H
	var end := Vector3(-0.025,clampf(level,0.69,1.04),reach)
	_wrist(a,r,offset,-1,guard.lerp(end,hit),144 - 53*hit,-57*hit)
	_wrist(a,r,offset,1,Vector3(0.083,0.784-0.11*follow,0.155),149,-13)
	grip = 0.96
	return offset


func grip_offset(height: float) -> Vector3:
	return Vector3(0.032,-0.042*height,0.032)


func _fire(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	# A mão guia deixa a lateral do corpo. A outra alcança a primeira
	# durante a subida. O giro do punho antecede o recuo dos ombros.
	var draw := _pulse(relative,-1.17,-0.69,1.19,2.12)
	var support := _pulse(relative,-1.04,-0.52,0.95,1.76)
	var aim := _pulse(relative,-0.83,-0.32,0.56,1.43)
	var recoil := _pulse(relative,0.008,0.101,0.123,0.46)
	var blink := _pulse(relative,-0.01,0.04,0.08,0.18)
	var settle := _pulse(relative,0.19,0.36,0.44,0.68)
	kick = _pulse(relative,0.0,0.065,0.078,0.31)
	var offset := root + Vector3(0.018*aim,-0.024*aim,0.045*aim - 0.041*recoil)
	_plant(a,r,offset,0.64*aim)
	var low := 0.063 if _seat_target else 0.0
	var sight := (0.777 - low)*a.H + offset.y + 0.074
	var goal := _other_height*0.741 - (0.337 if _seat_target else 0.0)
	var elevation := clampf(rad_to_deg(atan2(sight-goal,maxf(0.51,distance-0.54))),-18,29)
	var drift := sin(time*4.61)*0.38 + sin(time*20.1)*0.19
	gun_pitch = lerpf(62.0,27.0,draw)*(1.0-aim) + (elevation+drift)*aim - 12.5*kick + 2.3*settle
	gun_yaw = -12.0*(1.0-draw) + 2.7*aim + 1.5*recoil + (8.0 if outcome=="miss" else 0.0)*aim
	gun_roll = -31.0*(1.0-draw) - 3.0*aim - 7.5*kick + 1.7*settle
	_torso(a,r,3.1+3.1*aim-7.2*recoil,-12.0*(1.0-draw)+9.0*aim-7.2*recoil,2.6*aim-3.3*recoil,9.5*(1.0-aim)+3.2*aim-4.0*recoil,yaw)
	r[B.OMBRO_D] = a.qz(-4.0*aim - 4.0*recoil)
	r[B.OMBRO_E] = a.qz(3.1*aim + 5.0*recoil)
	var ready := Vector3(-0.127,0.53,0.087).lerp(Vector3(-0.046,0.66,0.163),draw)
	var press := Vector3(-0.018,0.777-low,0.282)
	var point := ready.lerp(press,aim) + Vector3(-0.011*kick,0.039*kick+0.013*recoil-0.006*settle,-0.042*recoil)
	var support_angle := lerpf(52.0,100.0-gun_pitch,support)
	var right_basis := a.qx(gun_pitch-94.0)*a.qy(15.0)
	var left_basis := a.qx(-support_angle)*a.qy(-16.0)
	var handhold := right_basis*grip_offset(a.H)
	var orient := a.qy(gun_yaw)*a.qx(gun_pitch)*a.qz(gun_roll)
	var knuckle := a.sk.get_bone_rest(B.finger(1,2,0)).origin if a.sk.get_bone_count() >= B.TOTAL else Vector3(0,-0.09,0)
	var support_offset := handhold + orient*Vector3(0.039,-0.041,0.036) - left_basis*knuckle
	var left := Vector3(0.142,0.517,0.102).lerp(point+support_offset/a.H,support)
	_wrist(a,r,offset,-1,point,94.0-gun_pitch, -15.0)
	_wrist(a,r,offset,1,left,support_angle,-16.0)
	grip = 0.57 + 0.24*support + 0.035*blink
	a.emo.palpebra = 1.7 + 2.6*aim + 21.4*blink
	a.emo.franze = 0.41 + 0.51*aim
	a.talking = false
	return offset


func _gun_reaction(a: HumanAnimator,r: Array,root: Vector3,t: float,miss: bool) -> Vector3:
	var brace := _pulse(t,-0.86,-0.27,0.22,0.91)
	var jolt := _pulse(t,-0.33 if miss else 0.0,-0.04 if miss else 0.088,0.15,0.53)
	var curl := smoothstep(0.17,0.71,t)
	var offset := root
	if not seated:
		offset += Vector3((0.17 if miss else 0.041)*jolt,-(0.128 if miss else 0.043)*jolt-0.036*curl,-0.091*jolt-0.082*curl)
		_plant(a,r,offset,0.0)
	_torso(a,r,(19.0 if miss else -14.0)*jolt + 18*curl,-21*jolt+8*curl,(-18.0 if miss else -6.0)*jolt+6*curl, -16*jolt + 22*curl,yaw+30*jolt)
	r[B.OMBRO_E] = a.qz(7.0*brace+4*jolt)
	r[B.OMBRO_D] = a.qz(-8.0*brace-9*jolt)
	var right := Vector3(-0.129,0.604,0.149).lerp(Vector3(-0.159-0.057*jolt,0.794+0.035*jolt,0.145),brace)
	var left := Vector3(0.118,0.675,0.138).lerp(Vector3(0.148+0.04*jolt,0.774+0.066*jolt,0.218),brace)
	if not miss:
		right = right.lerp(Vector3(-0.044,0.723,0.125),curl)
		left = left.lerp(Vector3(0.066,0.651,0.143),curl)
	else:
		left = left.lerp(Vector3(0.067,0.845,0.128),curl)
	_wrist(a,r,offset,-1,right,111 + 42*brace,-11+53*curl)
	_wrist(a,r,offset,1,left,104 + 41*brace,11)
	grip = 0.1 + 0.29*curl
	return offset


func _recoil(a: HumanAnimator, r: Array, root: Vector3, t: float, miss: bool) -> Vector3:
	if kind == "shoot":
		return _gun_reaction(a,r,root,t,miss)
	var guard := _pulse(t,-0.45,-0.21,0.35,0.94)
	var shock := _pulse(t,-0.26 if miss else 0.0,-0.035 if miss else 0.083,0.2,0.57)
	var recover := smoothstep(0.23,0.71,t)
	var offset := root
	if not seated:
		offset += Vector3((0.21 if miss else 0.045) * shock,-(0.084 if miss else 0.036)*shock,-0.155*shock - 0.052*recover)
		_plant(a,r,offset,0.0)
	_torso(a,r,(15.0 if miss else -18.0)*shock + 14*recover, -28*shock, (-19.0 if miss else -8.0)*shock, -22*shock + 17*recover, yaw + 42*shock)
	_wrist(a,r,offset,1,Vector3(0.09+0.078*shock,0.637 + 0.167*guard,0.156),117 + 43*guard)
	var cover := 0.849
	_wrist(a,r,offset,-1,Vector3(-0.128 + 0.063*recover,0.61 + 0.153*guard + (cover-0.61)*recover,0.159 - 0.064*recover),122 + 33*recover)
	grip = 0.26
	return offset


func _fall(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var drop := smoothstep(0.11,0.94,relative)
	var buckle := _pulse(relative,0.10,0.44,0.52,0.97)
	var settle := _pulse(relative,0.88,1.01,1.02,1.25)
	var breath := 1.0 + sin(2.1 * a.t) if outcome == "critical" else 0.0
	var before := r.duplicate()
	if seated:
		# Uma pessoa na cadeira permanece apoiada na mesa.
		_torso(a,r,46 + breath,5,8,61,14)
		a._arm(r,1,7,19,65)
		a._arm(r,-1,16,21,76)
		_mix(r,before,drop)
		return root
	var hip := a._rest_root.y
	var end := Vector3(0.12,0.077*a.H-hip+0.027*settle,-0.177)
	r[B.RAIZ] = a.qx(-90.0 + 3.0*settle) * a.qy(7.5)
	_torso(a,r,0.9*breath,5,-3,3,31)
	a._leg(r,1,16+21*buckle,39+13*buckle,8,8)
	a._leg(r,-1,2,10,11,9)
	r[B.OMBRO_E] = Quaternion.IDENTITY
	r[B.OMBRO_D] = Quaternion.IDENTITY
	r[B.MAO_D] = a.qx(9)
	r[B.MAO_E] = a.qx(7)
	a._arm(r,1,0,45,8)
	a._arm(r,-1,3,38,13)
	_mix(r,before,drop)
	r[B.COLUNA] *= a.qx(19*buckle)
	r[B.COXA_E] *= a.qx(-24*buckle)
	r[B.CANELA_E] *= a.qx(39*buckle)
	r[B.COXA_D] *= a.qx(-32*buckle)
	r[B.CANELA_D] *= a.qx(52*buckle)
	grip = 0.19
	var offset := root.lerp(end,drop)
	if relative < 1.31:
		offset.y += _floor_correction(a,r,offset)
	return offset


# Projeta os principais pontos de apoio da queda. A altura de repouso varia
# entre corpos, por isso o contato vem do esqueleto depois da interpolação.
static func _floor_correction(a: HumanAnimator, r: Array, offset: Vector3) -> float:
	var chain: Array[Transform3D] = [Transform3D(Basis(r[B.RAIZ]),a._rest_root+offset)]
	var correction := 0.0
	for i in range(1,B.MAIN):
		var bone := chain[B.PARENTS[i]] * Transform3D(Basis(r[i]),a.sk.get_bone_rest(i).origin)
		chain.append(bone)
		var clearance := 0.05
		if i == B.PE_E or i == B.PE_D:
			clearance = float(a.j.get("ankle",0.067))
		elif i == B.CABECA:
			clearance = 0.098
		correction = maxf(correction,clearance-bone.origin.y)
	return correction


func _prank(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var t := relative
	var prep := _pulse(t,-1.25,-0.79,-0.65,-0.33)
	var hold := _pulse(t,-1.04,-0.53,1.41,2.25)
	var flinch := _pulse(t,1.45,1.87,2.15,2.73)
	var shrug := _pulse(t,2.07,2.54,2.96,3.56)
	var glance := sin(t*4.2)*hold
	var offset := root + Vector3(0.023*prep-0.026*flinch,-0.045*prep-0.024*hold,-0.043*flinch)
	_plant(a,r,offset,0.0)
	_torso(a,r,8*prep-5*hold+11*flinch,6*hold-10*flinch,3*glance,26*hold+14*flinch,yaw+8*glance-17*shrug)
	for side: int in [1,-1]:
		var delay := 0.037*glance*side
		var wrist := Vector3((0.15+0.12*shrug)*side,0.543+0.075*prep+0.035*hold+0.15*flinch+0.206*shrug+delay,0.061+0.082*shrug)
		_wrist(a,r,offset,side,wrist,65+61*shrug-7*side*glance,-33+76*shrug)
	grip = 0.26*hold
	return offset


func _protest(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var t := relative
	var miss := outcome == "miss"
	var start := -0.38 if miss else -0.09
	var flinch := _pulse(t,start,start+0.21,0.28,0.72)
	var retreat := _pulse(t,start,start+0.45,1.97,2.95)
	var look := _pulse(t,0.19,0.66,1.16,1.74)
	var shoo := _pulse(t,0.76,1.22,2.61,3.42)
	var beat := sin(t*10.7)*shoo
	var side := 0.16 if miss else 0.039
	var back := root
	if not seated:
		back += Vector3(side*retreat,-0.048*retreat-0.034*flinch,-0.179*retreat)
		# O pé mais próximo recua primeiro. Cada apoio chega ao chão antes de
		# o outro sair e depois volta ao ponto inicial, inclusive na esquiva.
		for s: int in [1,-1]:
			var delay := 0.21 if s == -1 else 0.0
			var step := _pulse(t,start+delay,start+delay+0.23,2.12+delay,2.47+delay)
			var lift := sin(PI*step)
			var ankle := Vector3(0.077*a.H*s+side*step,float(a.j.get("ankle",0.07))+0.007+0.092*lift,0.033*s-0.21*step)
			var foot := a.qy(9*s + 14*step)*a.qx(-12*lift)
			a.support_motion.plant(a,r,back,s,ankle,foot,0)
	_torso(a,r,-17*flinch+14*look+4*shoo,-22*flinch-12*shoo,7*flinch+3*beat,39*look-7*flinch,yaw+7*beat-13*flinch)
	_wrist(a,r,back,1,Vector3(0.145+0.085*beat,0.65+0.185*flinch+0.147*shoo,0.146+0.092*shoo),131+32*shoo+12*beat,32)
	_wrist(a,r,back,-1,Vector3(-0.158+0.061*look,0.68+0.14*flinch+0.077*look,0.171+0.026*beat),129+24*flinch,18)
	grip = 0.08+0.27*flinch
	return back


func _witness(a: HumanAnimator,r: Array,root: Vector3) -> void:
	var pulse := _pulse(relative,-0.12,0.17,0.62,1.74)
	var duck := reaction in ["cover","panic"]
	_torso(a,r, (27 if duck else -7)*pulse, yaw*0.36, 4, (22 if duck else 7)*pulse, yaw)
	if duck:
		for s: int in [1,-1]:
			_wrist(a,r,root,s,Vector3(0.114*s,0.774+0.099*pulse,0.101),148,-5)
	else:
		_wrist(a,r,root,1,Vector3(0.064,0.72+0.128*pulse,0.132-0.041*pulse),135)
