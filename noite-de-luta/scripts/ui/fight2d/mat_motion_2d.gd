extends RefCounted
## Última passagem da transmissão lateral. Todos os valores de trabalho
## são juntas descartáveis em pixels da imagem. Nunca altera o rig.
const CombatMotion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const ShinContact := preload("res://scripts/ui/fight2d/shin_contact.gd")
const StanceActions := preload("res://scripts/ui/fight2d/stance_actions_2d.gd")

const GuardRead := preload("res://scripts/ui/fight2d/guard_read.gd")


static func _pulse(p: float, a: float, b: float, c: float) -> float:
	return smoothstep(a, b, p) * (1.0 - smoothstep(b, c, p))


## Solução geométrica para o punho ou a face de contato da luva.
## A extensão usa o comprimento medido do atleta e deixa a articulação
## do cotovelo ligeiramente flexionada. Não estica o braço num golpe curto.
static func _arm(j: Dictionary, r: Rig2D, arm: String, goal: Vector2, glove: float = 0.0) -> void:
	var shoulder: Vector2 = j[arm + "_sh"]
	var v := goal - shoulder
	var unit := float(j.U) * r.reach_k
	if v.length_squared() < 0.0001 * unit * unit:
		return
	var a := r.upper_arm * unit
	var b := r.forearm * unit + glove
	var axis := v.normalized()
	var dist := clampf(v.length(), maxf(absf(a-b) + 0.02*unit, (a+b)*0.244), (a+b)*0.998)
	var along := (a*a - b*b + dist*dist) / (2.0*dist)
	var height := sqrt(maxf(0.0, a*a - along*along))
	var elbow := shoulder + axis*along + Vector2(-axis.y,axis.x)*r.dir*height
	j[arm + "_el"] = elbow
	j[arm + "_wr"] = elbow + elbow.direction_to(shoulder + axis*dist) * (b-glove)


## Em apoio sobre o antepé, o calcanhar gira ao redor dos dedos.
## O ponto de contato não recebe o avanço da bacia nem o balanço do tórax.
static func _plant(j: Dictionary, r: Rig2D, side: String, weight: float, press: float, rear: bool) -> void:
	var u := float(j.U)
	var heel: Vector2 = j[side + "_an"]
	var ball: Vector2 = j[side + "_toe"]
	var floor_y := float(j.gy)
	var gap := (floor_y - maxf(heel.y, ball.y)) / u
	var release := clampf(float(r._free_w[side]) + float(r.hold[side]), 0.0, 1.0)
	var clearance := maxf(0.0, float(r.feet_up[side]) + float(r.feet_tap[side]))
	var contact := (1.0 - release) * (1.0 - smoothstep(0.02, 0.21, gap))
	contact *= 1.0 - smoothstep(0.006, 0.074, clearance)
	if contact < 0.001:
		return
	var axis := (ball - heel).normalized()
	var angle := clampf(asin(axis.y), -0.29, 0.93)
	var transfer := 0.136 * press if rear else -0.128 * press
	var pitch := clampf(angle + (transfer - 0.12 * weight) * contact, 0.0, 0.88)
	var tip := Vector2(ball.x, lerpf(ball.y, floor_y, contact))
	var pivot := tip - Vector2(r.dir*cos(pitch), sin(pitch)) * 0.55 * u
	if axis.y < 0.0:
		# O calcanhar de quem freia pode pousar primeiro.
		pivot = Vector2(heel.x, lerpf(heel.y, floor_y, contact))
		tip = pivot + axis * 0.55 * u
	var target := heel.lerp(pivot, contact)
	r._support_leg(j, side, target, u)
	# Fora da extensão anatômica, prevalece a solução original do rig.
	var miss := Vector2(j[side + "_an"]).distance_to(target) / u
	var lock := 1.0 - smoothstep(0.012, 0.23, miss)
	j[side + "_an"] = target.lerp(heel, 1.0-lock)
	j[side + "_toe"] = ball.lerp(tip, contact*lock)


## Janela de voo da técnica em fração do lance, seguida da altura em U.
## A parábola tem aceleração constante. A animação de contato continua
## soberana junto ao alvo. Na chegada o corpo cede sobre os joelhos.
const FLIGHT := {
	"joelhada_voadora": Vector3(0.165, 0.812, 1.09),
	"chute_frontal_salto": Vector3(0.236, 0.689, 0.39),
	"superman": Vector3(0.177, 0.762, 0.54),
	"gancho_gazela": Vector3(0.286, 0.663, 0.158),
}


static func _flight(r: Rig2D, j: Dictionary, cue: Dictionary) -> float:
	var arc: Vector3 = FLIGHT[cue.k]
	var p := float(cue.p)
	var t := clampf((p - arc.x) / (arc.y - arc.x), 0.0, 1.0)
	var u := float(j.U)
	var height := 4.0 * arc.z * t * (1.0-t)
	var diff := height - float(r.pose.get("y", 0.0)) / r.height_k
	var reach := smoothstep(0.025, 0.115, absf(p - float(cue.at)))
	var shift := clampf(diff, -0.21, 0.21) * reach * smoothstep(0.0,0.08,minf(t,1.0-t))
	var lowest := maxf(maxf(j.nl_an.y,j.fl_an.y),maxf(j.nl_toe.y,j.fl_toe.y))
	shift = maxf(shift, minf(0.0, (lowest-float(j.gy))/u))
	if absf(shift) > 0.00001:
		for key: String in j:
			if j[key] is Vector2:
				j[key] -= Vector2.DOWN * u * shift
	var elapsed := maxf(0.0, p - arc.y) / 0.052
	return 0.187 * sqrt(arc.z) * elapsed * exp(1.0-elapsed) * (1.0-smoothstep(0.91,1.0,p))


## A primeira luva parte da guarda mostrada, com o embalo do passo.
## Na saída, devolver o movimento aos poucos ao braço e ao ombro.
## Os joelhos continuam ligados aos pés, sem arrastar os apoios.
const SETTLE := 0.14


static func capture(rigs: Array, cue: Dictionary, clock: float, speed: Array) -> Dictionary:
	var both := []
	for i in 2:
		var r: Rig2D = rigs[i]
		var j := pose(r,rigs[1-i],Vector3(0,0,1),i,cue,clock)
		var points := [r.dir]
		for key: String in CombatMotion.TORSO:
			points.append(j[key])
		both.append(points)
	return {"origins":both, "velocity":Vector2(speed[0],speed[1]).clamp(Vector2(-4,-4),Vector2(4,4))}


static func _settle(frame: Dictionary, r: Rig2D, i: int, cue: Dictionary, lens: Vector3) -> void:
	var age := float(cue.guard_age)
	var phase := age/SETTLE
	if cue.type == "golpe":
		phase = maxf(phase,float(cue.p)/(0.72*float(cue.at)))
	if phase >= 1.0:
		return
	var prior := {}
	var exit_pose: Dictionary = cue.guard_exit
	if cue.has("reflection"):
		exit_pose = exit_pose.duplicate()
		exit_pose.reflection = cue.reflection
	CombatMotion.restore_exit(r,prior,exit_pose,i,lens)
	var velocity := float(exit_pose.velocity[i]) * (-1.0 if cue.has("reflection") else 1.0)
	var carry := Vector2.RIGHT * lens.z * velocity * age * (1.0-0.5*phase)
	for key: String in CombatMotion.TORSO:
		prior[key] += carry
	CombatMotion.bridge_joints(frame,prior,1.0-smoothstep(0.0,1.0,phase))
	for leg: String in ["nl","fl"]:
		if r.plant and float(r._free_w[leg]) < 0.005:
			var ankle: Vector2 = frame[leg+"_an"]
			r._support_leg(frame,leg,ankle,float(frame.U))
			frame[leg+"_an"] = ankle


## A perna da reposição contorna o outro atleta em profundidade.
## Na projeção de perfil, encolher os dois ossos no mesmo eixo e girar
## o pé junto ao tornozelo. Recortar só os dedos separava o pé da canela.
static func recovery(r: Rig2D, lens: Vector3) -> Dictionary:
	var frame := r.joints(lens.x,lens.y,lens.z)
	var u := float(frame.U)
	var hip: Vector2 = frame.hip
	for leg: String in ["fl","nl"]:
		var knee: Vector2 = frame[leg+"_kn"]
		var ankle: Vector2 = frame[leg+"_an"]
		var toe: Vector2 = frame[leg+"_toe"]
		if ankle.y <= lens.y and toe.y <= lens.y and knee.y <= lens.y:
			continue
		var axis := toe - ankle
		var pinch := minf(1.0,(lens.y-hip.y) / maxf(0.001*u,ankle.y-hip.y))
		if knee.y > lens.y-Rig2D.KNEE_R*u:
			pinch = minf(pinch,(lens.y-Rig2D.KNEE_R*u-hip.y) / maxf(0.001*u,knee.y-hip.y))
		pinch = maxf(0.0,pinch)
		knee.y = lerpf(hip.y,knee.y,pinch)
		ankle.y = lerpf(hip.y,ankle.y,pinch)
		# O pé gira sobre o maléolo até a bola encontrar a lona.
		if ankle.y + axis.y > lens.y:
			var distance := axis.length()
			axis.y = maxf(0.0,lens.y-ankle.y)
			var forward := signf(axis.x) if absf(axis.x)>0.04*u else r.dir
			axis.x = forward*sqrt(maxf(0.0,distance*distance-axis.y*axis.y))
		frame[leg+"_kn"] = knee
		frame[leg+"_an"] = ankle
		frame[leg+"_toe"] = ankle+axis
	return frame


## Tempo de combate gravado. O gesto tem a mesma fase na câmera lenta,
## com a imagem espelhada ou com o jogo pausado.
static func pose(r: Rig2D, opponent: Rig2D, lens: Vector3, i: int, cue: Dictionary, clock: float) -> Dictionary:
	var frame := _sample(r,opponent,lens,i,cue,clock)
	if cue.has("previous"):
		var w := CombatMotion.bridge_weight(cue)
		if w > 0.0:
			var old := _sample(r,opponent,lens,i,cue.previous,clock)
			CombatMotion.bridge_joints(frame,old,w)
			for side: String in ["nl","fl"]:
				if r.plant and float(r._free_w[side])<0.005:
					var ankle: Vector2 = frame[side+"_an"]
					r._support_leg(frame,side,ankle,float(frame.U))
					frame[side+"_an"] = ankle
			if old.has("expression_2d") and frame.has("expression_2d"):
				frame.expression_2d = Vector4(frame.expression_2d).lerp(old.expression_2d,w)
	elif cue.has("guard_exit") and not r.ko and r.grounded():
		_settle(frame,r,i,cue,lens)
	if cue.get("type")=="golpe" and int(cue.side)==i and cue.pos=="solto" and not r.boxing and not r.ko:
		if String(cue.code).ends_with("l") and cue.k in ["chute_alto","chute_corpo","chute_baixo","chute_costela","chute_medio_saida","chute_alto_frente","chute_baixo_frente"]:
			_roundhouse(r,frame,cue)
		if cue.has("tecnica") and String(cue.code).ends_with("l"):
			var active := (r.lead() if String(cue.code).begins_with("L") else r.rear())+"l"
			var leg := [ShinContact._flat(frame[active+"_kn"]),ShinContact._flat(frame[active+"_an"]),ShinContact._flat(frame[active+"_toe"])]
			CombatMotion.Variation.chamber(cue.tecnica, cue.p, cue.at, cue.hit or cue.defense=="check", r.dir, 0., ShinContact._flat(frame.hip),leg,frame.U)
			for n in 3:
				frame[active+["_kn","_an","_toe"][n]] = Vector2(leg[n].x,leg[n].y)
	return frame


## O joelho guia a saída do circular. O calcanhar passa dobrado por
## baixo da coxa até a extensão. O pé não cruza a lona quando o apoio
## muda de lado. A faixa de impacto é exclusiva da solução de contato.
static func _roundhouse(r: Rig2D, j: Dictionary, cue: Dictionary) -> void:
	var p := float(cue.p)
	var phase := p / float(cue.at)
	if phase > 0.727 and p < float(cue.at)+0.206:
		return
	var leg := (r.lead() if String(cue.code).begins_with("L") else r.rear())+"l"
	var u := float(j.U)
	var ankle: Vector2 = j[leg+"_an"]
	var toe: Vector2 = j[leg+"_toe"]
	var lift := _pulse(phase,0.054,0.325,0.727)
	var lead := leg == r.lead()+"l"
	if lift>0.0:
		var draw := smoothstep(0.086,0.663,phase)
		var high := 1.67 if cue.zone in ["leg","legs"] else 2.58
		var x := lerpf(0.46 if lead else -0.79,0.83,draw)
		var guide := Vector2(j.hip.x+x*r.dir*u,j.gy-(0.11+high*draw)*u)
		var gain := lift * (0.49 if lead else 0.67)
		var axis := ankle.direction_to(toe).slerp(Vector2(r.dir,draw*0.91).normalized(),gain)
		ankle = ankle.lerp(guide,gain)
		toe = ankle + axis*0.55*u
	var down := maxf(0.0,maxf(ankle.y,toe.y)-j.gy)
	if down>0.0 or lift>0.0:
		var target := ankle-Vector2.DOWN*down
		r._support_leg(j,leg,target,u)
		j[leg+"_toe"] = j[leg+"_an"]+(toe-ankle)


static func _sample(r: Rig2D, opponent: Rig2D, lens: Vector3, i: int, cue: Dictionary, clock: float) -> Dictionary:
	var action := String(cue.get("type",""))
	var m := CombatMotion.new()
	var j := m.planar(r, lens, i, cue) if action in ["golpe","queda"] or cue.has("check_lift") else r.joints(lens.x,lens.y,lens.z)
	if cue.is_empty() or r.ko or r.boxing or cue.pos != "solto":
		return j
	var landing := 0.0
	if action == "golpe" and int(cue.side) == i and FLIGHT.has(cue.k):
		landing = _flight(r, j, cue)
	if not r.grounded():
		return j
	if action not in ["","golpe","finta","estudo","move","pausa"] or (action == "golpe" and cue.code == ""):
		return j
	var u := float(j.U)
	var p := float(cue.p)
	var at := float(cue.at)
	var drive := _pulse(p, 0.0, at, at + 0.29) if action == "golpe" else 0.0
	var elevation := float(r.pose.get("step_lift",r.pose.get("y",0.0)))
	var rooted := 1.0 - smoothstep(0.01, 0.16, elevation)
	rooted *= 1.0 - smoothstep(0.0, 0.15, float(r.pose.get("fall_mix",0.0)))
	var style := GuardRead.stance(r)
	var home := GuardRead.home(r)
	var phase := GuardRead.phase(r,i,cue,clock)
	var read := GuardRead.read(r,opponent,cue,i,phase)
	var rhythm := 0.5 + 0.5 * sin(phase)
	var survey := read.x
	var tire := read.w
	var near := read.z
	var opponent_is_attacking := action == "golpe" and int(cue.side) != i
	var family := r.family()
	var grappler := family in ["bjj","wrestler","sambo","judo","sumo","greco"]
	var upright := smoothstep(1.66,2.8,(lens.y - float(j.hip.y))/u)
	var freedom := upright * rooted * (1.0 - drive)
	var survey_hand := GuardRead.range_hand(r,opponent,cue,i)
	var gesture := StanceActions.new()
	var space := freedom
	if action == "golpe":
		space *= 1.0-smoothstep(0.025,0.43,drive)
	gesture.sample(r,opponent,cue,i,phase,read,space)
	j["expression_2d"] = m.face if opponent_is_attacking else gesture.expression
	var level := survey * (1.0-near) if grappler else 0.0
	var breath := sin(clock * 2.77 + float(r.manner.phase)) * (0.021 + 0.043*tire)
	var lift := style.x + style.w * (rhythm - 0.5) * (1.0 - 0.63*tire) + 0.145*level
	var load := freedom * (lift + tire*0.091 + near*0.038 + landing)
	var lead := r.lead()
	var rear := r.rear()
	var front_leg := lead + "l"
	var back_leg := rear + "l"
	if m.check_lift > 0.0 and opponent_is_attacking and p > at and r.plant:
		# Ao baixar a canela do bloqueio, trazer o antepé para cima da
		# marca da passada antes do pouso. A parte final da descida é
		# vertical. Preservar o arco livre e o contato no alto da defesa.
		var toes: Vector2 = j[front_leg+"_toe"]
		var align := 1.0 - smoothstep(0.52,1.43,(lens.y-toes.y)/u)
		if align > 0.0:
			var anchor := lens.x + float(r.feet[front_leg])*lens.z + 0.55*r.dir*u
			var ankle: Vector2 = j[front_leg+"_an"]
			var knee: Vector2 = j[front_leg+"_kn"]
			var sole := ankle.direction_to(toes)*0.55*u
			# Misturar a cadeia inteira para o joelho acompanhar a
			# transferência da defesa para a base sem mudar de lado.
			r._support_leg(j,front_leg,Vector2(anchor,toes.y)-sole,u)
			j[front_leg+"_toe"] = toes.lerp(j[front_leg+"_an"]+sole,align)
			j[front_leg+"_kn"] = knee.lerp(j[front_leg+"_kn"],align)
			j[front_leg+"_an"] = ankle.lerp(j[front_leg+"_an"],align)
	# As duas pernas limitam a altura máxima do quadril. A bacia cede
	# quando a parte anterior da sola pousa depois do passo.
	var hip: Vector2 = j.hip
	var forward := (read.y - 0.107*r.leg_dmg + level*0.109) * freedom
	forward += gesture.shift.x
	load += gesture.shift.y
	hip += Vector2(forward*r.dir, load) * u
	for side: String in [front_leg, back_leg]:
		var ankle: Vector2 = j[side + "_an"]
		var length := (r.thigh_length + r.shin_length) * u * 0.996
		var dx := hip.x - ankle.x
		var max_y := sqrt(maxf(0.0, length*length - dx*dx))
		var need := maxf(0.0, ankle.y - max_y - hip.y)
		var support := 1.0 - smoothstep(0.16, 0.57, (lens.y-ankle.y)/u)
		hip.y += minf(0.105*u, need) * support * freedom
	var offset := hip - Vector2(j.hip)
	var bend := offset + Vector2((level*0.153 + 0.077*tire)*r.dir, breath + 0.062*tire) * freedom * u
	var spine: Vector2 = j.neck-j.hip
	var nape: Vector2 = j.head-j.neck
	var tilt := gesture.tilt*r.dir
	bend += spine.rotated(tilt)-spine
	var react := 0.0
	if opponent_is_attacking and cue.hit:
		# A força chega à caixa torácica depois de a cabeça começar a ceder.
		react = _pulse(p-at, 0.014, 0.13, 0.39) * upright * clampf(float(cue.quality),0.0,1.0)
		if cue.zone == "body":
			bend += Vector2(0.084*r.dir, 0.14) * u * react
		elif cue.zone in ["leg","legs"]:
			offset += Vector2(-0.127*r.dir, 0.131) * u * react
		else:
			bend += Vector2(-0.095*r.dir, 0.036) * u * react
	j.hip += offset
	j.waist += offset.lerp(bend, 0.42)
	j.neck += bend
	j.sh += bend
	j.head += bend + Vector2(-0.077*r.dir, 0.067) * near * freedom * u
	# De perfil o giro da cabeça quase não aparece: parte dele vira aceno.
	j.head += nape.rotated(tilt+(gesture.chin+gesture.crown.z+0.42*gesture.crown.x)*r.dir)-nape
	var press := clampf(0.5 + forward + m.load + gesture.transfer - 0.51*r.leg_dmg,0.0,1.0)
	var check := gesture.chamber*(1.0-smoothstep(0.016,0.19,float(r.feet_up[back_leg])))
	check *= 1.0-clampf(float(r._free_w[back_leg]),0.0,1.0)
	for sd: String in [lead, rear]:
		var front := sd == lead
		var arm := sd + "a"
		var ld := sd + "l"
		if not (front and m.check_lift>0.0) and not (sd == m.strike_side and m.part in ["l","k"]) and rooted > 0.92:
			var heel := float(m.load)
			if m.pivot_side != "":
				heel = m.heel_drive * (-1.42 if front else 1.42) if sd==m.pivot_side else 0.0
			_plant(j,r,ld,press if front else 1.0-press,heel+gesture.transfer,not front)
			if front and check > 0.001:
				# A ameaça levanta um só pé. A canela fecha sob a coxa
				# sem deslocar o apoio do outro lado do corpo.
				var foot: Vector2 = j[ld+"_an"]
				var target := foot + Vector2(-r.dir*0.128,-1.217)*u*check
				var foot_axis := foot.direction_to(j[ld+"_toe"])
				r._support_leg(j,ld,target,u)
				var toe_axis := foot_axis.lerp(Vector2(0.51*r.dir,0.86),check).normalized()
				j[ld+"_toe"] = j[ld+"_an"]+toe_axis*0.55*u
		if sd == m.strike_side and m.part in ["a","e"]:
			continue
		var wrist: Vector2 = j[arm + "_wr"]
		j[arm + "_sh"] += bend
		if front:
			j[arm + "_sh"] += gesture.shoulder*Vector2(r.dir,1.0)*u
		var high := style.y if front else -0.081
		var probe := 0.32*survey + style.z*(1.0-near) if front else 0.0
		var fatigue := (0.245 if front else 0.16) * tire
		var delta := Vector2(r.dir * (probe - 0.13*near), high + fatigue + 0.052*sin(phase + (0.0 if front else 0.86)))
		wrist += bend + delta * freedom * u
		wrist += (gesture.front if front else gesture.rear)*Vector2(r.dir,1.0)*u
		# Ao ver o golpe o atleta fecha o cotovelo e protege o lado
		# exposto. Quem só mede a distância mantém a mão da frente livre.
		var cover := (0.42 if front else 0.52) * near * freedom + react*0.36
		cover += gesture.shell
		if opponent_is_attacking:
			cover += (0.55 if m.blocked else 0.24) * drive
		elif m.strike_side != "":
			cover += 0.37 * drive
		if grappler:
			cover += (0.22 if front else 0.39) * near * freedom
		var height := 0.125 if cue.zone == "head" else 0.43
		var guard: Vector2 = j.head + Vector2((0.83 if front else 0.48)*r.dir,height)*u
		wrist += (guard-wrist).limit_length(1.06*u) * minf(0.91,cover)
		if m.balance > 0.0 and sd == m.strike_side:
			# No circular o braço abre como contrapeso. O chute de frente
			# pede as duas mãos altas para resistir ao contra-ataque.
			var swing: Vector2 = j[arm+"_sh"] + Vector2(-1.10*r.dir,1.63)*u
			var shield: Vector2 = j.head + Vector2(0.825*r.dir,0.25)*u
			wrist = wrist.lerp(shield if m.straight_kick else swing,m.balance*0.84)
		if m.brace > 0.0 and sd != m.strike_side:
			# Quem mira o corpo também precisa cobrir o próprio queixo.
			var reach := (0.562 if front else 0.458) + 0.055*m.kick
			var cheek: Vector2 = j.head + Vector2(reach*r.dir,0.151+0.093*m.kick)*u
			wrist = wrist.lerp(cheek,m.brace)
		if front and m.post>0.001 and m.part=="l":
			var post: Vector2 = j.head+Vector2(r.dir*1.74,0.16)*u
			wrist = wrist.lerp(post,m.post*(1.0-0.73*drive))
		if m.evade_cover > 0.0:
			var temple := m.evade_front if front else m.evade_rear
			var slot: Vector2 = j.head + Vector2(temple.x*r.dir,temple.y)*u
			wrist = wrist.lerp(slot,m.evade_cover)
		if opponent_is_attacking and m.block > 0.0 and m.defense != "check":
			# O desvio intercepta o ataque à distância. A guarda alta
			# protege o queixo e a baixa fecha o cotovelo nas costelas.
			var shield: Vector2 = j.head + Vector2((0.69 if front else 0.425)*r.dir,0.243)*u
			if front and m.defense == "parry":
				shield = j.head + Vector2(1.551*r.dir,0.223+0.263*m.redirect)*u
			elif front and m.zone == "body":
				shield = j[arm + "_sh"] + Vector2(0.772*r.dir,0.196)*u
			shield.x -= 0.124 * r.dir * u * m.reaction
			wrist = wrist.lerp(shield,m.block)
		var brow := float(j.head.y) - (0.21 if m.blocked else 0.105) * u
		if wrist.y < brow:
			wrist.y = lerpf(wrist.y, brow, 0.73 * freedom)
		if freedom>0.0 and (cue.has("read_a") or cue.get("measure",false)) and not cue.has("player"):
			# A altura de mira é a dos nós dos dedos. Ao medir pela
			# articulação do punho toda a luva tapava os olhos.
			var brow_line := float(j.head.y)+(0.179 if front else 0.249)*u
			var chin_line := float(j.head.x)+(0.684 if front else 0.392)*r.dir*u
			wrist.y += maxf(0.0,brow_line-wrist.y)*freedom*0.78
			wrist.x += maxf(0.0,(chin_line-wrist.x)*r.dir)*r.dir*freedom*0.74
			# Guarda longa ainda tem reserva de cotovelo. Sem isso a
			# soma de alcance, ritmo e passada já travava o braço antes
			# da sondagem e impedia a volta da luva quando terminava.
			if front:
				var reach := (r.upper_arm+r.forearm)*r.reach_k*u
				var origin: Vector2 = j[arm+"_sh"]
				var limit := 0.727 if family in ["thai","kick","karate","tkd"] else 0.654
				var reserve := smoothstep(limit-0.055,limit+0.219,origin.distance_to(wrist)/reach)
				wrist = wrist.lerp(guard,reserve*0.45*freedom)
			# A mão só mora baixa ou longe enquanto ninguém ataca.
			var rest := freedom*(1.0-minf(1.0,cover))*(1.0-near)
			wrist += (Vector2(home.x*r.dir,home.y) if front else Vector2(0.0,home.z))*u*rest
		if survey_hand.x>0.0:
			var goal := guard
			if front:
				var origin: Vector2 = j[arm+"_sh"]
				var reach := (r.upper_arm+r.forearm)*r.reach_k*u*survey_hand.y
				var rise := clampf(j.head.y+survey_hand.z*u-origin.y,-reach*0.75,reach*0.75)
				goal = origin+Vector2(r.dir*sqrt(reach*reach-rise*rise),rise)
			wrist = wrist.lerp(goal,survey_hand.x*freedom*(1.0 if front else 0.81))
		var show: Vector4 = gesture.hand_front if front else gesture.hand_rear
		if show.w > 0.0:
			wrist = wrist.lerp(j.head+Vector2(show.x*r.dir,show.y)*u,show.w)
		_arm(j, r, arm, wrist)
	return j


## A canela desacelera na guarda, o joelho ainda está alto. Recolher
## os segmentos por rotação em torno das articulações. Usar a projeção
## inteira do alvo até soltar a perna fazia o pé despencar na retirada.
static func _fold_high(r: Rig2D, j: Dictionary, cue: Dictionary) -> void:
	var past := float(cue.p)-float(cue.at)
	var stopped := not bool(cue.hit)
	var age := past / (0.314 if stopped else 0.362)
	if age <= 0.0 or age >= 1.0:
		return
	var leg := (r.lead() if String(cue.code).begins_with("L") else r.rear())+"l"
	var hip: Vector2 = j.hip
	var knee: Vector2 = j[leg+"_kn"]
	var ankle: Vector2 = j[leg+"_an"]
	var toe: Vector2 = j[leg+"_toe"]
	var arc := _pulse(age,0.0,0.286,1.0)
	var down := smoothstep(0.023,0.854,age)
	var turn := lerpf(-1.11,-0.24,down)
	var fold := lerpf(-0.78,1.47,down)
	var high := Vector2(r.dir*cos(turn),sin(turn))
	var low := Vector2(r.dir*cos(fold),sin(fold))
	var next := hip + (knee-hip).slerp(high*r.thigh_length*j.U,0.79*arc)
	var heel := next + (ankle-knee).slerp(low*r.shin_length*j.U,0.92*arc)
	j[leg+"_kn"] = next
	j[leg+"_an"] = heel
	j[leg+"_toe"] = heel + (toe-ankle).slerp(low*0.55*j.U,0.84*arc)


## A perspectiva do punho e a projeção do rosto ocorrem em planos
## diferentes. O último ajuste só fecha um golpe confirmado nas mãos.
static func contact(rigs: Array, drawings: Array, cue: Dictionary) -> void:
	if cue.get("type") != "golpe" or cue.pos != "solto":
		return
	_resolve(rigs,drawings,cue)
	if cue.k in ["chute_alto","chute_alto_frente"] and cue.get("side",-1) in [0,1]:
		var i := int(cue.side)
		var r: Rig2D = rigs[i]
		if not r.boxing and not drawings[i].is_empty() and (cue.hit or cue.get("defense","") in ["block","cover","shell"]):
			_fold_high(r,drawings[i],cue)
	if String(cue.code).ends_with("l") and cue.get("side",-1) in [0,1]:
		var n := int(cue.side)
		var actor: Rig2D = rigs[n]
		var drawing: Dictionary = drawings[n]
		if not drawing.is_empty() and not actor.boxing and not actor.ko:
			ShinContact.planar_flight(actor,drawing,cue)
	# Uma esquiva pode cruzar a projeção em câmera lateral mesmo
	# passando por outro plano. Não pintar contato nesse caso.
	if not cue.hit:
		return
	var i := int(cue.side)
	if i not in [0,1] or drawings[i].is_empty() or drawings[1-i].is_empty():
		return
	var r: Rig2D = rigs[i]
	var a: Dictionary = drawings[i]
	var d: Dictionary = drawings[1-i]
	var size := float(d.U)
	var dt := float(cue.p)-float(cue.at)
	if r.boxing or size<15.0 or dt < -0.218 or dt > 0.193 or cue.zone not in ["head","body"]:
		return
	if cue.k == "chute_giratorio" and cue.zone == "body":
		var limb := r.rear()+"l"
		var ankle: Vector2 = a[limb+"_an"]
		var foot: Vector2 = a[limb+"_toe"]-ankle
		var shin := (a[limb+"_kn"] as Vector2).direction_to(ankle)
		var down := shin.orthogonal()
		if down.y < 0.:
			down = -down
		var heel := (down-.15*shin).normalized()*foot.length()
		var push := smoothstep(-.2,0.,dt)*(1.-smoothstep(.015,.19,dt))
		a[limb+"_toe"] = ankle+foot.slerp(heel,push)
	var code := String(cue.code)
	var side := r.lead() if code.begins_with("L") else r.rear()
	var point: Vector2
	var limb: Vector2
	var broad := false
	match code.right(1):
		"a":
			point = FightStage2D._knuckles(r,a,side+"a")
			limb = a[side+"a_wr"]
		"l":
			point = a[side+"l_toe"]
			limb = Vector2(a[side+"l_an"]).lerp(a[side+"l_kn"],0.39)
			broad = true
		"e":
			point = a[side+"a_el"]
			limb = point.lerp(a[side+"a_wr"],0.34)
		"k":
			point = a[side+"l_kn"]
			limb = point.lerp(a[side+"l_an"],0.175)
			broad = true
		_:
			return
	# A sombra cai sobre a pele já posada. O alcance é o do segmento
	# projetado, sem força aplicada a nenhum dos dois esqueletos.
	var target: Vector2 = d.head if cue.zone=="head" else Vector2(d.neck).lerp(d.hip,0.45)
	var near := Geometry2D.get_closest_point_to_segment(target,point,limb)
	var cover := 1.0-smoothstep(0.433,1.217,near.distance_to(target)/size)
	cover *= _pulse(dt,-0.218,-0.012,0.193)
	if cover > 0.021:
		d["crossing_2d"] = Vector4(near.x,near.y,cover,1.31 if broad else 1.0)


static func _resolve(rigs: Array, drawings: Array, cue: Dictionary) -> void:
	var part := String(cue.code).right(1)
	if part not in ["a","l","k"]:
		return
	var defended: bool = not cue.hit and cue.get("defense","") in ["block","cover","parry","check","guard","shell"]
	if not cue.hit and not defended:
		if part == "a" and cue.zone == "head" and cue.get("defense","") in ["slip","roll","duck","esquiva"]:
			_through(rigs,drawings,cue)
		return
	if cue.k in ["jab_ombro", "jab_peito"]:
		return
	var t := float(cue.p) - float(cue.at)
	var release := 0.188 if cue.get("early_return",false) else 0.346
	# O tecido cede, a mão já sai. O jab não acompanha o rosto
	# durante o recuo. A defesa fecha o caminho de volta antes.
	var straight := String(cue.k).begins_with("jab") or String(cue.k).begins_with("direto")
	if straight:
		var seconds := maxf(0.24,float(cue.get("seconds",0.42)))
		release = minf(release,(0.096 if defended else 0.128)/seconds)
	var weight := _pulse(t, -0.324, 0.0, release) if part == "a" else _pulse(t, -0.16, 0.0, 0.125)
	var index := int(cue.side)
	if weight < 0.001 or index not in [0,1]:
		return
	var r: Rig2D = rigs[index]
	var j: Dictionary = drawings[index]
	var other: Dictionary = drawings[1-index]
	if j.is_empty() or other.is_empty() or r.boxing or r.ko:
		return
	if part != "a":
		ShinContact.planar(r,rigs[1-index],j,other,cue,weight)
		return
	var arm := (r.lead() if String(cue.code).begins_with("L") else r.rear()) + "a"
	var fist := r.hand_near if arm == "na" else r.hand_far
	var glove := (0.544 - 0.035*fist.z) * r.hand_size * float(j.U)
	var wrist: Vector2 = j[arm + "_wr"]
	var point := wrist + Vector2(j[arm + "_el"]).direction_to(wrist) * glove
	var center: Vector2 = other.head
	var radius := 0.422
	if cue.zone == "body":
		center = Vector2(other.neck).lerp(other.hip,0.45)
		radius = 0.536
	if defended:
		var foe: Rig2D = rigs[1-index]
		var lead := foe.lead()+"a"
		var palm := FightStage2D._knuckles(foe,other,lead)
		center = Geometry2D.get_closest_point_to_segment(point,other[lead+"_el"],palm)
		radius = 0.257 if cue.zone == "head" else 0.219
		# Numa aparada longa quem fecha o espaço é a mão que
		# defende. Aumentar o alcance do atacante simularia um acerto.
		if cue.defense == "parry":
			var meet := point + Vector2(r.dir*radius,0.09) * float(other.U)
			var current: Vector2 = other[lead+"_wr"]
			_arm(other,foe,lead,current + (meet-current).limit_length(0.83*float(other.U))*weight)
			palm = FightStage2D._knuckles(foe,other,lead)
			center = Geometry2D.get_closest_point_to_segment(point,other[lead+"_el"],palm)
	# A luva que ficou curta na projeção lateral precisa da mesma cadeia
	# de alcance da vista espacial. No bloqueio, a normal do antebraço
	# evita que a luva atravesse a guarda ao corrigir a altura.
	var shoulder: Vector2 = j[arm+"_sh"]
	var normal := center.direction_to(shoulder)
	if defended:
		var lead := (rigs[1-index] as Rig2D).lead()+"a"
		var axis := Vector2(other[lead+"_el"]).direction_to(other[lead+"_wr"])
		var outward := axis.orthogonal()
		if outward.dot(normal)<0.0:
			outward = -outward
		normal = normal.lerp(outward,0.82).normalized()
	elif cue.zone == "head":
		var lift := 0.51 if String(cue.k).begins_with("uppercut") else 0.06
		normal = normal.lerp(Vector2(-r.dir,lift).normalized(),0.59).normalized()
	var target := center + normal * radius * float(other.U)
	var unit := float(j.U)
	var reach := (r.upper_arm+r.forearm)*r.reach_k*unit + glove
	var line := target-shoulder
	var need := maxf(0.0,line.length()-reach*0.996)
	if need > 0.0:
		# O antepé permanece onde pousou. A bacia transmite o impulso,
		# o tronco inclina e a escápula termina o gesto. Fora dessa
		# margem a luva fica curta em vez de alongar o osso.
		var push := line.normalized()*minf(need,unit*0.87)*weight
		var transfer := push * 0.17
		var follow := push * 0.73
		j.hip += transfer
		j.waist += transfer.lerp(follow,0.44)
		for key in ["neck","head","sh"]:
			j[key] += follow
		var guard := "fa" if arm == "na" else "na"
		for key in ["_sh","_el","_wr"]:
			j[guard+key] += follow
		j[arm+"_sh"] += push
		for side in ["nl","fl"]:
			if float(r._free_w[side])<0.04:
				var heel: Vector2 = j[side+"_an"]
				r._support_leg(j,side,heel,unit)
				j[side+"_an"] = heel
	# Um erro ou esquiva já saiu antes desta passagem. Um acerto
	# tardio não arrasta o rosto nem fecha a distância depois da batida.
	if straight and t>0.0:
		# A luva perde pressão logo que o cotovelo dobra. Afastar antes
		# da cabeça acelerar evita arrastá-la até o fim da extensão.
		var pull := clampf(t/release,0.0,1.0)
		# A defesa carrega o antebraço até a espuma da luva ceder.
		# O acerto limpo já perdeu parte da pressão nesse instante.
		weight = 1.0-smoothstep(0.24,1.0,pull) if defended else lerpf(weight,(1.0-pull)*(1.0-pull),0.84)
		var pulse := smoothstep(0.0,0.92 if defended else 0.62,pull)
		target += target.direction_to(shoulder)*pulse*unit*0.22
	var correction := (target-point).limit_length(1.9*unit)
	_arm(j, r, arm, point + correction * weight, glove)
	if String(cue.k).begins_with("gancho") or String(cue.k).begins_with("overhand"):
		# O braço se abre em profundidade. Encurte a projeção na tela
		# e preserve a posição de contato dos nós dos dedos.
		wrist = j[arm+"_wr"]
		var elbow: Vector2 = j[arm+"_el"]
		var end := wrist + elbow.direction_to(wrist)*glove
		var level := Vector2(j[arm+"_sh"]).lerp(end,0.46)
		level.y = end.y + (-0.23 if cue.k=="overhand" else 0.19)*float(j.U)
		elbow = elbow.lerp(level,0.74*weight)
		j[arm+"_el"] = elbow
		j[arm+"_wr"] = end + end.direction_to(elbow)*glove


## A cabeça já saiu da linha, o direto atravessa o espaço que ela
## ocupava. Um jab que erra continua comprido até passar da esquiva.
static func _through(rigs: Array, drawings: Array, cue: Dictionary) -> void:
	var i := int(cue.side)
	var key := String(cue.k)
	if i not in [0,1] or not (key.begins_with("jab") or key.begins_with("direto")):
		return
	var t := float(cue.p)-float(cue.at)
	var extend := smoothstep(-0.224,-0.023,t)*(1.0-smoothstep(0.043,0.218,t))
	var r: Rig2D = rigs[i]
	var j: Dictionary = drawings[i]
	var defender: Dictionary = drawings[1-i]
	if extend <= 0.001 or j.is_empty() or defender.is_empty() or r.ko or r.boxing:
		return
	var arm := (r.lead() if String(cue.code).begins_with("L") else r.rear())+"a"
	var shoulder: Vector2 = j[arm+"_sh"]
	var wrist: Vector2 = j[arm+"_wr"]
	var u := float(j.U)
	var lane: Vector2 = defender.head - Vector2(0.0,0.84*float(defender.U))
	var fall := clampf((lane.y-shoulder.y)/maxf(1.35*u,absf(lane.x-shoulder.x)),-0.736,-0.129)
	var length := (r.forearm+r.upper_arm)*u*r.reach_k
	var reach := shoulder + Vector2(r.dir,fall).normalized()*length*0.991
	_arm(j,r,arm,wrist.lerp(reach,extend))
