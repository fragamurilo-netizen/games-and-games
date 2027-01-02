extends RefCounted
## Segunda passagem da pose, sobre cópias das juntas para desenho 2D e malha 3D.
## A fase vem da jogada e não do relógio do renderizador. Pausa, câmera
## lenta e reprise podem pedir o mesmo instante sem acumular deslocamento.
## Todas as distâncias estão em unidades da altura da cabeça do atleta.
const GuardRead := preload("res://scripts/ui/fight2d/guard_read.gd")
const Gesture := preload("res://scripts/ui/fight2d/stance_actions_2d.gd")
const KickDynamics := preload("res://scripts/ui/fight2d/kick_dynamics.gd")
const Variation := preload("res://scripts/ui/fight2d/strike_variation.gd")

var twist := 0.0
var pelvis_turn := 0.0
var slip := 0.0
var shift := 0.0
var turn_head := 0.0
## Giro, tombo e aceno da cabeça pedidos pela atuação, em radianos.
var crown := Vector3.ZERO
var upright := 0.0
var strike_side := ""
var technique := ""
var variant := ""
var wind_line := Vector4.ZERO
var leg_phase := Vector2.ZERO
var part := ""
var zone := ""
var lead := false
var hook := false
var rising := false
var hammer := false
var straight_kick := false
var landed := false
var blocked := false
var windup := 0.0
var drive := 0.0
var contact := 0.0
## Janela comum aos dois corpos para soltar a inércia da guarda antes do
## encontro. Vale também para aparadas, desvios e golpes no vazio.
var exchange := 0.0
## O golpe ainda está indo: a mão não chegou ao alvo.
var coming := false
## Quanto do caminho até o alvo já foi feito, da saída da guarda até a volta.
var travel := 0.0
var recoil := 0.0
var return_arc := 0.0
var load := 0.0
var kick := 0.0
var pivot_side := ""
var heel_drive := 0.0
var transfer_side := 0.0
var brace := 0.0
var punch_guard := 0.0
var extend := 0.0
var guide := 0.0
var recover := 0.0
var evade_cover := 0.0
var weave_guard := 0.0
## Até onde a luva se corrige, no último trecho, para encostar na pele. No ringue a cabeça anda com os pés plantados, e o soco
## que a alcança vai buscá-la onde ela está.
var chase := 0.64
var evade_front := Vector3.ZERO
var evade_rear := Vector3.ZERO
var shrug := 0.0
## Preparação sem conhecer o desfecho do lance. As mãos saem em tempos diferentes.
var anticipate := Vector3.ZERO
var gather := 0.0
var cover := 0.0
var block := 0.0
var defense := ""
var redirect := 0.0
## Desvio local da luva da frente, em alturas de cabeça (avanço, queda, lateral).
var guard_shift := Vector3.ZERO
var reaction := 0.0
## Quanto a mão ou o cotovelo que acertou ainda empurra o alvo depois do contato, de 1 a 0. Um soco de verdade fica de 20
## a 60 milésimos na cabeça e anda junto com ela; a luva que saía no quadro seguinte parecia só encostar.
var through := 0.0
const THROUGH := Vector2(0.020, 0.052)
const THROUGH_OUT := 0.072
var glance := 0.0
var answer := 0.0
var alignment := 0.0
var front_guard := Vector3.ZERO
var survey := Vector4.ZERO
var back_guard := Vector3.ZERO
var shoot := 0.0
var sprawl := 0.0
var u := 1.0
var face := Vector4.ZERO
var grip := 0.0
var release_air := 0.0
## Canais de preparação, retorno e contrapeso comuns às duas câmeras.
var setup_arc := 0.0
var to_guard := 0.0
var balance := 0.0
var chamber := 0.0
var round_arc := 0.0
var shoulder_turn := 0.0
var hip_turn := 0.0
var check_lift := 0.0
## Defesa no corpo: o braço que cola o cotovelo na costela ("n" ou "f") e o quanto ele já desceu.
var ribs_arm := ""
var ribs := 0.0
## Vetores em alturas de cabeça, relativos ao olhar. X vai para a
## frente, Y para baixo, Z para fora, W pesa o alvo da própria mão.
var catch_front := Vector4.ZERO
var catch_rear := Vector4.ZERO
var counterweight := 0.0
## Braço de distância ao recarregar a perna de trás.
var post := 0.0
var yield_leg := 0.0
var _prior: RefCounted
var _blend := 0.0


static func bridge_weight(cue: Dictionary) -> float:
	# Soltar o braço anterior antes da aceleração final do próximo
	# golpe para não concentrar os dois movimentos no mesmo quadro.
	var w := 1.0-smoothstep(0.0,float(cue.at)*0.82,float(cue.p))
	return w*w


const TORSO := ["hip","waist","neck","sh","head","na_sh","na_el","na_wr","fa_sh","fa_el","fa_wr"]


## Onze pontos por atleta no último quadro mostrado. Os ângulos-alvo
## do golpe já mudaram quando a mão sai da guarda e não bastam para
## recuperar a posição de um braço ainda amortecido pelas molas.
static func exits(rigs: Array) -> Array:
	var both := []
	for r: Rig2D in rigs:
		var points := [r.dir]
		var j := r.joints(0.0,0.0,1.0)
		for key: String in TORSO:
			points.append(j[key])
		both.append(points)
	return both


static func restore_exit(r: Rig2D, j: Dictionary, cue: Dictionary, i: int, lens: Vector3) -> void:
	if not cue.has("origins"):
		return
	var points: Array = cue.origins[i]
	var mirror := float(points[0])*r.dir < 0.0
	var scale := Vector2(-lens.z if mirror else lens.z,lens.z)
	var offset := Vector2(lens.x,lens.y)
	if mirror:
		offset.x += float(cue.get("reflection",0.0))*lens.z
	for k in TORSO.size():
		var key: String = TORSO[k]
		if mirror and k>=5:
			key = ("f" if key.begins_with("n") else "n")+key.substr(1)
		j[key] = Vector2(points[k+1])*scale + offset


## A sola e a passada continuam nas mãos do rig. Transferir o gesto
## do tronco e dos braços até que a outra mão assuma a combinação.
static func bridge_joints(now: Dictionary, prior: Dictionary, w: float) -> void:
	for k in 5:
		var key: String = TORSO[k]
		now[key] = Vector2(now[key]).lerp(prior[key],w)
	for side: String in ["na","fa"]:
		var sh := side+"_sh"
		var el := side+"_el"
		var wr := side+"_wr"
		var upper: Vector2 = now[el]-now[sh]
		var lower: Vector2 = now[wr]-now[el]
		# Interpolar o ângulo de cada segmento em torno da própria
		# articulação evita encolher o antebraço no meio da passagem.
		now[sh] = Vector2(now[sh]).lerp(prior[sh],w)
		now[el] = now[sh] + upper.slerp(prior[el]-prior[sh],w)
		now[wr] = now[el] + lower.slerp(prior[wr]-prior[el],w)


func bridge_spatial(old: RefCounted, w: float) -> void:
	post = lerpf(post,old.post,w)
	shoulder_turn = lerpf(shoulder_turn,old.shoulder_turn,w)
	hip_turn = lerpf(hip_turn,old.hip_turn,w)
	_prior = old
	_blend = w
	twist = lerpf(twist,old.twist,w)
	pelvis_turn = lerpf(pelvis_turn,old.pelvis_turn,w)
	slip = lerpf(slip,old.slip,w)
	shift = lerpf(shift,old.shift,w)
	transfer_side = lerpf(transfer_side,old.transfer_side,w)
	turn_head = lerpf(turn_head,old.turn_head,w)
	cover = lerpf(cover,old.cover,w)
	alignment = lerpf(alignment,old.alignment,w)
	front_guard = front_guard.lerp(old.front_guard,w)
	back_guard = back_guard.lerp(old.back_guard,w)
	face = face.lerp(old.face,w)
	grip = lerpf(grip,old.grip,w)
	release_air = lerpf(release_air,old.release_air,w)


static func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(peak, end, t))


## Impulso com cauda amortecida. O cume tem derivada nula e o último
## trecho solta a pose antes de a fase do lance acabar. Sem memória de FPS.
static func _shock(age: float, peak: float) -> float:
	if age <= 0.0:
		return 0.0
	var t := age / peak
	return t*t*exp(2.0*(1.0-t))*(1.0-smoothstep(2.6,4.5,t))


## Quem recebe fecha a mandíbula antes de expirar. A pálpebra responde à
## pancada no rosto. Na costela, o ar sai antes de a expressão se contrair.
func _flinch(age: float, force: float, tired: float, guard: float) -> void:
	var effort := 0.49*guard
	if landed:
		var head := zone == "head"
		var body := zone == "body"
		var delay := 0.0 if head else (0.026 if body else 0.052)
		var eye := _shock(age-delay,0.045 if head else 0.068)*force
		var jaw := _shock(age-delay,0.034 if head else 0.051)*force
		var air := _shock(age-0.019,0.088+0.037*tired)*force
		face.x = maxf(effort,eye*0.69)
		face.y = 0.82*jaw
		face.z = air*(0.89 if body else (0.47 if head else 0.28))
		face.w = eye*(1.0 if head else (0.49 if body else 0.24))
		release_air = air*(1.12 if body else (0.69 if head else 0.41))
	elif blocked:
		var strain := _shock(age,0.048)*force
		face = Vector4(effort,0.47*guard,0.24*_shock(age,0.094)*force,0.31*strain)
	else:
		# A esquiva mantém os olhos no adversário.
		face = Vector4(effort,0.16*guard,0.0,0.0)
	face = face.clamp(Vector4.ZERO,Vector4.ONE)
	release_air = minf(release_air,1.0)


## A pista inicial é o movimento do rival. Antes de distinguir o alvo
## da vez, o atleta tende a repetir a cobertura que a troca exigiu.
## Um jab curto pode chegar antes do tempo de reação de quem está cansado.
static func read_start(observed: Vector4, p: float, at: float, seconds: float) -> Vector3:
	var learned := Vector3(observed.x, observed.y, observed.z)
	var habit := learned.length()
	var delay := lerpf(0.158, 0.085, observed.w) * (1.0 - 0.43*habit)
	var rise := smoothstep(delay, delay + 0.084, seconds*p)
	var release := 1.0 - smoothstep(0.67*at, at, p)
	var reflex := Vector3(0.36, 0.14, 0.08)*(1.0 - habit)
	return (learned + reflex)*rise*release


## O ombro dianteiro encurta o caminho até a têmpora. Para a costela
## desce só a mão desse lado, mantendo a outra próxima ao rosto.
func _shield(front: bool) -> Vector3:
	var high := anticipate.x
	var low := anticipate.y
	var pull := 0.68*anticipate.z
	var weight := high + low + pull
	var height := (0.085 if front else 0.129) + (0.71 if front else 0.088)*low/maxf(0.001,weight)
	return Vector3(0.636 if front else 0.384, height, weight*(0.87 if front else 0.72))


## Fração do recuo que cabe na base atual. Se a bacia já passou da
## sola traseira ou o pé está em voo, o joelho cede no lugar de deslizar.
func _rear_room(r: Rig2D, j: Dictionary) -> float:
	var rear := r.rear() + "l"
	var gap := (float(j.hip.x) - float(j[rear+"_an"].x)) * r.dir / u
	var sole := 1.0 - smoothstep(0.018, 0.225, float(r.feet_up[rear]))
	return smoothstep(0.08, 0.89, gap) * sole * (1.0 - float(r._free_w[rear]))


## Articular a resposta da cintura com os apoios que o atleta já tem.
## A inclinação vem da pose, da captura e do impulso. Quando a direção
## do pescoço já consome a margem de flexão, redistribuir o excesso em
## rotação em torno da bacia, sem alongar a coluna nem mudar os apoios.
func _limit_fold(r: Rig2D, j: Dictionary, weight: float) -> void:
	var axis: Vector2 = j.neck - j.hip
	var angle := atan2(axis.x * r.dir, -axis.y)
	var excess := maxf(0.0, angle - 0.22)
	if excess <= 0.0:
		return
	var correction := (0.21 * tanh(excess / 0.21) - excess) * r.dir * weight
	for key: String in TORSO:
		if key != "hip":
			j[key] = j.hip + (Vector2(j[key]) - Vector2(j.hip)).rotated(correction)


## Desloca o centro de massa antes do membro distal. O pé de apoio não
## recebe a translação da pelve. A flexão do joelho absorve a diferença.
func sample(r: Rig2D, j: Dictionary, i: int, cue: Dictionary) -> void:
	u = j.U
	if cue.is_empty() or r.ko:
		return
	var kind := String(cue.type)
	var p := clampf(float(cue.p), 0.0, 1.0)
	var active := int(cue.side) == i
	var depth := (float(j.gy) - float(j.hip.y)) / u
	var on_feet := smoothstep(1.25, 2.85, depth) * (1.0 - smoothstep(0.05, 0.45, float(r.pose.get("fall_mix", 0.0))))
	upright = on_feet if cue.pos == "solto" and kind in ["", "golpe", "move", "estudo", "finta", "pausa"] else 0.0
	var hip := Vector2.ZERO
	var chest := Vector2.ZERO
	var chin := Vector2.ZERO
	var protect_ribs := 0.0
	var turn := 1.0 if r.rear() == "n" else -1.0
	var k := String(cue.k)
	if i == int(cue.get("player", -1)):
		# A postura defensiva também desloca ombros e luvas em volume.
		# O contato usa a defesa resolvida pelo lance, sem somar as duas.
		var protect: Vector2 = cue.protect
		block = upright * protect.x
		cover = block
		zone = "head"
		var lane := clampf(float(cue.get("slip_side", 0.0)), -1.0, 1.0)
		var lean := (lane if not is_zero_approx(lane) else turn) * protect.y * upright
		slip = u * 0.37 * lean
		pelvis_turn = -0.15 * turn * lean
		if cue.has("weave"):
			# O pêndulo dura 340 ms. A bacia carrega o apoio de trás,
			# os joelhos cedem, o peito cruza por baixo da luva e a
			# cabeça reaparece por fora, já sobre o pé da frente.
			var arc := float(cue.weave)
			var enter := _pulse(arc,0.0,0.239,0.56)*upright
			var leave := _pulse(arc,0.385,0.743,1.0)*upright
			var low_arc := _pulse(arc,0.014,0.491,1.0)*upright
			var drive_in := _pulse(arc,0.132,0.662,1.0)*upright
			var side_arc := enter - leave
			transfer_side = turn * side_arc
			hip = Vector2(0.199*drive_in - 0.095*enter, 0.654*low_arc)
			chest = hip + Vector2(0.233*low_arc+0.096*leave,0.093*low_arc)
			chin = Vector2(-0.097*low_arc,0.068*low_arc)
			shift = u*turn*(0.126*enter-0.174*leave)
			slip = turn*u*(0.494*enter-0.589*leave)
			hip_turn = -0.178*side_arc
			shoulder_turn = 0.264*side_arc
			turn_head = -0.127*side_arc
			weave_guard = smoothstep(0.0,0.216,arc)*(1.0-smoothstep(0.784,1.0,arc))*upright
			evade_cover = weave_guard
			evade_front = Vector3(0.478,0.172,0.443)
			evade_rear = Vector3(0.339,0.128,0.493)
			cover = weave_guard
			shrug = 0.154*weave_guard
			grip = 0.62*weave_guard
			release_air = 0.28*leave
		var low := clampf(float(cue.get("low_guard", 0.0)), 0.0, 1.0) * upright
		if low > 0.0:
			# O antebraço da frente desce primeiro. A outra mão continua
			# perto do queixo enquanto o cotovelo fecha a lateral do tronco.
			ribs_arm = r.lead()
			ribs = low
			block = maxf(block, low)
			zone = "body"
			cover = block
			shoulder_turn += 0.10 * low * (1.0 if ribs_arm == "n" else -1.0)
			catch_front = Vector4(0.56, 0.74, 0.48, low * 0.89)
			catch_rear = Vector4(0.35, 0.37, 0.46, low * 0.76)
		sprawl = upright * float(cue.get("sprawl", 0.0))
		slip -= turn * u * 0.09 * sprawl
		pelvis_turn -= 0.13 * sprawl
	var held := []
	if cue.has("room") and i == int(cue.get("player", -1)):
		# O golpe do rival desenha a própria reação logo abaixo. A defesa que a pessoa já
		# segurava espera aqui e volta somada, cedendo o corpo à medida que a luva chega.
		held = [hip, chest, chin, shift, slip, transfer_side, hip_turn, shoulder_turn, pelvis_turn, turn_head, shrug,
			cover, evade_cover, grip, evade_front, evade_rear]
		hip = Vector2.ZERO
		chest = Vector2.ZERO
		chin = Vector2.ZERO
		shift = 0.0
		slip = 0.0
		transfer_side = 0.0
		hip_turn = 0.0
		shoulder_turn = 0.0
		pelvis_turn = 0.0
		turn_head = 0.0
		shrug = 0.0
		cover = 0.0
		block = 0.0
		ribs = 0.0
		evade_cover = 0.0
		grip = 0.0
		catch_front = Vector4.ZERO
		catch_rear = Vector4.ZERO
	if i == int(cue.get("check_side",-1)):
		check_lift = float(cue.check_lift) * upright
	# No giratório a rotação do corpo controla as duas pernas sem
	# preencher o código de membro dos chutes convencionais.
	if active and kind == "golpe" and cue.pos == "solto" and k in ["chute_giratorio","chute_meia_lua","chute_rodado"]:
		leg_phase = Vector2(p,float(cue.at))
	if kind == "golpe" and cue.code != "" and cue.pos != "chao":
		var code := String(cue.code)
		var at := float(cue.at)
		var dt := p - at
		exchange = smoothstep(-at * 0.86, -at * 0.26, dt) * (1.0 - smoothstep(0.055, 0.22, dt))
		var impact := _pulse(dt, -0.17, 0.0, 0.15)
		var quality := clampf(float(cue.quality), 0.0, 1.0)
		var power := lerpf(0.72, 1.0, quality) * on_feet
		if k.begins_with("jab"):
			power *= 0.68
		defense = String(cue.defense)
		zone = String(cue.zone)
		landed = bool(cue.hit)
		blocked = not landed and defense in ["block", "cover", "guard", "parry", "check", "shell"]
		var impulse := clampf(float(cue.get("impulse",0.49)),0.0,1.0)
		var instability := clampf(float(cue.get("imbalance",0.16)),0.0,1.0)
		var fatigue := clampf(0.74*r.winded+0.31*r.guard_load,0.0,1.0)
		var inertia := clampf(r.inertia,0.84,1.22)
		var cadence := clampf(float(cue.get("cadence",100))*0.01,0.88,1.37)
		# Em uma combinação os golpes têm durações diferentes. A
		# resposta mecânica nasce no contato e varia com massa e fadiga.
		var seconds := float(cue.get("seconds",0.42))
		var elapsed := dt*clampf(seconds/(0.42*inertia),0.68,1.47)
		var settle := elapsed/(1.0+0.231*fatigue)
		var resistance := clampf(float(cue.get("recoil",0.15)),0.0,1.0)
		var softness := clampf((1.0-at-dt)*12.0,0.0,1.0)
		softness = smoothstep(0.0,1.0,softness)
		# O impulso distingue dois golpes de mesma qualidade e massas
		# diferentes. No desvio, só uma fração do choque move o tronco.
		var grazed: bool = landed and cue.get("impact_kind","") == "glance"
		var damped: bool = landed and cue.get("impact_kind","") == "damped"
		power *= 0.76 + 0.57 * impulse
		var transfer := smoothstep(0.0,0.24,impulse)
		if grazed:
			glance = _pulse(elapsed,0.0,0.082,0.302)*on_feet*(0.61+0.39*impulse)*softness*transfer
		if blocked and defense == "parry":
			redirect = _pulse(dt,-0.078,0.063,0.245)*on_feet
		if landed or blocked:
			reaction = _pulse(elapsed,0.0,0.071,0.241)*impulse*on_feet
		if active:
			technique = k
			variant = String(cue.get("tecnica",""))
			leg_phase = Vector2(p,at)
			if variant != "":
				wind_line = Variation.swing(variant,p/at)
			lead = code.begins_with("L")
			strike_side = r.lead() if lead else r.rear()
			part = code.right(1)
			hook = k.begins_with("gancho") or k.begins_with("cruzado")
			rising = k.begins_with("uppercut") or k == "jab_ascendente"
			hammer = k.begins_with("overhand")
			straight_kick = FightStage2D._straight_kick(k) or k.begins_with("chute_lateral")
			var leg := part in ["l", "k"]
			var side := 1.0 if strike_side == "n" else -1.0
			var bridge := 0.62 if cue.pos == "clinch" else 1.0
			windup = _pulse(p, 0.0, at * 0.43, at * 0.86) * on_feet
			# No contragolpe a mão já estava em posição na defesa.
			# Evitar voltar até a guarda neutra antes de disparar.
			var reply := String(cue.get("intercept",""))
			if reply != "":
				answer = _pulse(p,0.0,at*0.285,at*0.91)*on_feet
				windup *= 0.41
			load = _pulse(p, at * 0.16, at * 0.83, at + 0.33) * power * bridge
			drive = _pulse(p, at * 0.39, at, at + (0.32 if leg else 0.23)) * on_feet
			contact = impact * on_feet
			coming = dt < 0.0
			if landed and not coming and part in ["a", "e"]:
				var hold := lerpf(THROUGH.x, THROUGH.y, impulse) * (0.72 if k.begins_with("jab") else 1.0) * (0.45 if grazed else 1.0)
				through = (1.0 - smoothstep(hold, hold + THROUGH_OUT, dt * seconds)) * on_feet
			travel = _pulse(p, at * 0.06, at, at + 0.26) * on_feet
			# A mão acelera por último, freia contra a guarda e volta
			# antes do corpo. No vazio o cotovelo demora mais a dobrar.
			var resisted := blocked or landed
			var release := 0.194 if grazed else (0.147 if resisted else 0.228)
			var rebound := _pulse(elapsed,0.002,0.084,0.221)*resistance
			recoil = _pulse(settle,0.009,release,0.417) * power
			if blocked:
				recoil += rebound*on_feet*1.17
			elif landed:
				recoil += rebound*on_feet*(0.19 if grazed else 0.52)
			recoil *= softness
			return_arc = _pulse(settle,0.01,release,0.39) * on_feet * softness
			grip = _pulse(dt,-0.139,0.0,0.175)*on_feet
			release_air = _pulse(elapsed,0.0,0.132,0.412)*on_feet*softness
			var delay := _pulse(p,at*0.27,at*0.616,at)
			windup += delay*(0.19*fatigue+0.46*(cadence-1.0))*on_feet
			kick = drive if leg else 0.0
			var direction := -1.0 if lead else 1.0
			# A rotação sai primeiro da bacia, depois chega à clavícula.
			# Cotovelo e gancho fecham um arco maior que o jab.
			var angle := 0.23 if hook or part == "e" else 0.132
			twist = direction * angle * (drive * power - windup * 0.53 - recoil * 0.26)
			pelvis_turn = direction * (0.155 if leg else 0.088) * (load - drive * 0.4)
			hip.x = 0.135 * load - 0.074 * windup - 0.045 * recoil
			hip.y = 0.091 * windup + 0.052 * load
			chest = hip + Vector2(0.102 * drive - 0.05 * recoil, 0.035 * drive)
			if leg:
				# Contrapeso do tronco e carga sobre o lado da perna plantada.
				chest.x -= 0.18 * kick
				if variant == "chute_travao":
					# Projetar o quadril por trás do calcanhar enquanto o
					# tronco fica sobre o pé de apoio.
					hip.x += .23 * drive
				shift = -side * 0.16 * load * u
				slip = side * 0.092 * kick * u
			else:
				# O jab em avanço pode ultrapassar a passada. Desenrolar
				# o apoio da frente antes de afundar a patela na lona.
				var front := r.lead() + "l"
				var behind := (float(j.hip.x) - float(j[front + "_an"].x)) * r.dir / u
				var step := smoothstep(-0.56, 0.37, behind) * _pulse(p, 0.0, at * 0.77, at + 0.32)
				step *= smoothstep(0.91, 1.91, depth) if cue.pos == "solto" else 0.0
				# O deslocamento vem da passada do rig. Não somar outra
				# passada à mesma sola depois que ela já recebeu a carga.
				var free := maxf(float(r._free_w[front]),smoothstep(0.012,0.123,float(r.feet_up[front])))
				var advance := minf(0.26, 1.04 + behind) * step * free
				j[front + "_an"].x += advance * r.dir * u
				j[front + "_toe"].x += advance * r.dir * u
				var lift := clampf(3.03 - depth, 0.0, 0.84) * step
				# Frear o avanço curto antes de o peito ultrapassar o
				# cotovelo. A passada sustenta o peso sem pousar o joelho.
				var brake := (0.73 if part == "e" else 0.23) * step
				brake += 0.158 * step * (1.0-free)
				hip.x -= brake
				chest.x -= brake * 1.11
				hip.y -= lift
				chest.y -= lift
				chin = Vector2(-0.065, 0.062) * drive
				slip = -side * 0.102 * drive * u
				if rising:
					hip.y += 0.11 * windup
					chest.y += 0.16 * windup - 0.098 * drive
				if hammer:
					chest.y += 0.113 * drive
			if cue.pos == "solto" and part in ["a","l"]:
				# O jab empurra da base de trás. O gancho gira no próprio
				# antepé e o chute no pé oposto ao da canela que sai.
				var jab := k.begins_with("jab")
				var opposite := "n" if strike_side == "f" else "f"
				pivot_side = opposite if leg else (r.rear() if jab else strike_side)
				var lever := 0.49 if jab else (0.58 if straight_kick else 1.0)
				var phase := p / maxf(0.01,at)
				if not r.boxing and (leg or hammer):
					# A base começa a girar antes do ombro. No vazio a rotação
					# atravessa a linha e custa mais tempo voltar à guarda.
					var linked := bool(cue.get("linked",false))
					var effort := (0.47 if jab else 1.0)*on_feet
					var timing := dt / (1.0+0.18*fatigue)
					var stop := 0.019 if resisted else 0.095
					var snap := 0.23 if linked or jab else (0.285 if resisted else 0.36)
					to_guard = smoothstep(stop,snap,timing)*(1.0-smoothstep(0.625,1.0,p))
					to_guard *= on_feet*(0.93 if resisted else 0.69)
					setup_arc = _pulse(phase,0.028,0.573,1.0)*on_feet
					var crank := _pulse(phase,0.15,0.745,1.17)
					var finish := _pulse(dt,-0.182,0.028 if resisted else 0.11,0.35)
					hip_turn = direction*effort*(0.156*crank-0.105*windup-0.19*to_guard)
					shoulder_turn = direction*effort*(0.095*finish-0.174*setup_arc-0.251*to_guard)
					if leg:
						balance = on_feet*smoothstep(0.19,0.925,phase)*(1.0-smoothstep(0.027,0.368,timing))
						chamber = _pulse(phase,0.175,0.53,0.918)*on_feet
						chamber += _pulse(timing,0.035,0.205,0.464)*on_feet*softness
						if k.begins_with("chute_") and k not in FightStage2D.SPINS and k != "chute_frontal_salto":
							var sequence := KickDynamics.new()
							sequence.strike(r,cue,lead,blocked,fatigue)
							chamber = sequence.draw*on_feet
							round_arc = sequence.arc*on_feet
							counterweight = sequence.sweep*on_feet
							post = sequence.post*on_feet
							hip += sequence.pelvis*on_feet
							chest += sequence.chest*on_feet
							chin += sequence.chin*on_feet
							hip_turn += direction*sequence.hips*on_feet
							shoulder_turn += direction*sequence.shoulders*on_feet
							shift -= side*u*sequence.lateral*on_feet
							slip += side*u*sequence.lean*on_feet
							# Absorver o choque da defesa com a mão livre já alta.
							var shield := sequence.protect*(.68+.25*sequence.brake)*on_feet
							var glove := Vector4(.423,.119,.49,shield)
							if lead:
								catch_rear = glove
							else:
								catch_front = glove
						chest.x -= 0.12*balance
						chin += Vector2(0.093,0.072)*balance
					else:
						# A esquiva curta acompanha o desenrolar da base.
						var dip := 0.11*effort*setup_arc
						hip.y += 0.53*dip
						chest += Vector2(-0.072*setup_arc, dip)
						chin += Vector2(-0.037,0.098)*effort*drive
						slip += side*(0.178*setup_arc-0.155*to_guard)*u

				heel_drive = lever * on_feet * smoothstep(0.045,0.61,phase)
				heel_drive *= 1.0-smoothstep(at*0.87,at+0.29,p)
				# Compressão, saída da bacia, rotação do ombro. Ceder
				# ao alvo original no impacto e absorver a volta da base.
				var coil := lever * windup
				var roll := lever * on_feet * _pulse(phase,0.22,0.615,1.0)
				var follow := lever * on_feet * _pulse(phase,0.42,0.78,1.0)
				var settle_back := lever * return_arc
				hip += Vector2(0.087*roll-0.094*coil,0.076*coil-0.044*roll+0.041*settle_back)
				chest += Vector2(0.061*follow-0.102*coil-0.055*settle_back,0.103*coil-0.088*follow)
				pelvis_turn += direction * (0.153*roll-0.083*coil)
				twist += direction * ((0.18 if hook else 0.125)*follow-0.146*coil)
				brace = smoothstep(0.045,0.715,phase)*(1.0-smoothstep(0.057,0.368,dt))
				brace *= on_feet * (0.84-0.21*fatigue)
				if part == "a":
					# A bacia sai do apoio motor e chega ao outro pé antes da luva.
					var push := (1.0 if pivot_side == "n" else -1.0)
					transfer_side = push*(0.33*coil-0.65*heel_drive-0.21*roll)
					shift += transfer_side*u*0.129
					# Após a pausa de impacto, soltar a projeção da luva
					# antes de o cotovelo dobrar. Manter a mão presa ao alvo
					# durante a reação da cabeça concentra a volta num quadro.
					contact *= 1.0-0.81*smoothstep(0.0,0.089,dt)
					# A luva sai da face por último e volta antes do tronco.
					recover = _pulse(settle,0.054,0.214 if resisted else 0.308,0.519)
					recover *= on_feet*softness*(0.54 if resisted else 0.375)
					if not hammer:
						var dip := _punch(cue,phase,settle,direction,fatigue,resisted,r.boxing)
						hip.y += dip*0.51
						chest += Vector2(-0.062*setup_arc+0.074*guide,dip)
						chin += Vector2(-0.037,0.098)*lever*drive
						slip += side*u*(0.155*setup_arc-0.137*to_guard)
						if not r.boxing:
							# Separar o giro do quadril do giro do ombro. A mão
							# acelera na segunda metade, o ombro fecha o queixo
							# e o joelho da frente absorve a frenagem.
							var effort := (0.45 if jab else 1.0)*(1.0-0.25*fatigue)
							var screw := _pulse(phase,0.18,0.625,1.0)*effort*on_feet
							var reach := _pulse(phase,0.49,0.832,1.0)*effort*on_feet
							var brake := _pulse(settle,0.019,0.192,0.425)*softness*effort*on_feet
							var thrust := (1.0 if resisted else 0.35)*brake
							hip_turn += direction*(0.198*screw-0.148*thrust)
							shoulder_turn += direction*((0.312 if hook else 0.191)*reach-0.125*thrust)
							hip += Vector2(0.081*screw-0.166*thrust,0.077*brake)
							chest += Vector2(0.128*reach-0.18*thrust,-0.124*screw if rising else 0.034*screw)
							slip -= side*u*(0.197*reach+0.158*brake)
							turn_head -= direction*0.157*reach
							transfer_side -= push*(0.146*screw-0.259*thrust)
			if cue.pos == "solto" and part == "a" and (not r.boxing or not hammer):
				# No vazio a rotação prossegue por uma fração do lance.
				# Frear no joelho da frente, recolher primeiro o cotovelo,
				# depois levar o queixo para fora da linha de resposta.
				var whiff := 0.0 if resisted else _pulse(settle, 0.0, 0.122, 0.374)*on_feet*softness
				var swing := whiff*(0.49 if not hook and not hammer and not rising else 1.0)
				var delay_back := 0.149 + fatigue*0.064 + (0.071 if not resisted else 0.0)
				gather = _pulse(settle, delay_back, delay_back+0.139, 0.648)*on_feet*softness
				gather *= 0.47 if cue.get("linked", false) else 1.0
				hip += Vector2(0.076*swing-0.075*gather, 0.108*swing+0.038*gather)
				chest += Vector2(0.174*swing-0.112*gather, 0.112*swing+0.051*gather)
				chin += Vector2(-0.054, 0.045)*gather
				twist += direction*(0.282*swing-0.146*gather)
				slip += side*u*(0.143*swing-0.206*gather)
				brace = maxf(brace, 0.61*gather)
				recover = maxf(recover, gather*(0.76 - 0.28*fatigue))
			if answer > 0.0:
				var down := 0.132 if reply == "roll" else 0.036
				var cross := -0.161 if reply in ["slip","roll"] else 0.089
				hip += Vector2(0.09,down)*answer
				chest += Vector2(0.125,down*1.22)*answer
				slip += turn * cross * u * answer
				twist -= direction * 0.133 * answer
			cover = _pulse(p, 0.0, at * 0.85, minf(1.0, at + 0.42)) * on_feet
		else:
			var evade := _pulse(dt, -minf(0.32, at), -0.02, 0.31) * on_feet
			var age := dt*seconds
			var hit_side := float(cue.get("flank", r.dir*turn*(1.0 if code.begins_with("L") else -1.0)))
			if cue.pos == "solto":
				var tension := _pulse(dt,-0.248,-0.026,0.135)*on_feet
				var strength := sqrt(impulse)*softness*on_feet
				if blocked:
					strength *= 0.37 if defense == "parry" else 0.83
				elif landed:
					strength *= 0.55 if grazed else (0.78 if damped else 1.0)
				_flinch(age/inertia,strength,fatigue,tension)
			if landed:
				# O contato oblíquo dissipa menos velocidade na direção do golpe.
				# Não reduzir o braço de quem bateu antes da colisão.
				power *= transfer * (0.32 if grazed else (0.71 if damped else 1.0))
				var head_hit := zone == "head"
				var low_hit := zone in ["leg","legs"]
				var shock := _shock(elapsed,0.078)*power*softness/inertia
				# O tórax recebe a carga diretamente na costela e só depois do
				# pescoço no direto. No chute baixo o quadril cede primeiro.
				var chest_peak := 0.147 if head_hit else (0.189 if low_hit else 0.082)
				var brace := _pulse(settle, chest_peak*0.23, chest_peak, 0.386) * power * (0.81 + instability*0.68) * softness
				var base := _pulse(settle,0.091,0.258,0.465)*power*softness
				if low_hit:
					base = _pulse(settle,0.0,0.097,0.36)*power*softness
				var absorb := base * instability
				grip = minf(1.0,shock*0.79)
				if cue.pos != "solto":
					release_air = _pulse(settle,0.053,0.19,0.427)*power*softness
				var rise := -0.137 if k.begins_with("uppercut") else (0.089 if k.begins_with("overhand") else -0.048)
				chin = Vector2(-0.158, rise) * shock if head_hit else Vector2.ZERO
				chest = Vector2(-0.119, 0.027 if head_hit else 0.146) * brace
				hip = Vector2(-0.048, 0.074) * base
				if low_hit:
					chest = Vector2(0.083,0.063) * brace
					hip = Vector2(-0.124,0.159) * base
					pelvis_turn = 0.125 * shock
				# O raspão arrasta pelo lado da luva. Ao recolher o queixo,
				# o atleta protege a face antes de recuperar a base.
				# O giro da cabeça é local, a saída de lado é da câmera.
				# Trocar base de quem foi atingido não muda o lado que
				# recebeu a pancada. Sem registro, presume bases iguais.
				var sweep := hit_side*r.dir
				var tuck := _pulse(settle,0.145,0.292,0.501)*power*softness
				if head_hit:
					chin += Vector2(0.053,0.072)*tuck
				# O queixo roda no gancho, recua quase reto no jab. Quando
				# a perna cede, a cabeça compensa com atraso sobre a base.
				var arc := k.begins_with("gancho") or k.begins_with("cruzado") or code.ends_with("e") or (code.ends_with("l") and not FightStage2D._straight_kick(k))
				var swing := 1.0 if arc else (0.71 if k.begins_with("overhand") else 0.35)
				var neck := shock if head_hit else _shock(elapsed-(0.12 if low_hit else 0.045),0.107)*power*softness
				turn_head = hit_side*((0.221*swing if head_hit else 0.041)*neck + 0.157*glance - 0.051*tuck)
				# A bacia cede sobre a perna carregada depois do tronco.
				# Na linha de cintura dobra o abdome, no rosto gira o eixo.
				hip += Vector2(-0.106,0.155+0.081*fatigue)*absorb
				chest += Vector2(-0.029 if head_hit else 0.089,0.044)*absorb
				twist += (0.112*neck*swing+0.194*glance)*sweep*turn
				pelvis_turn += 0.117*absorb*turn
				slip = -sweep * (neck * 0.137*swing + glance*0.147) * u
				cover = minf(1.0,maxf(0.58*brace,0.55*tuck))
				if damped:
					cover = maxf(cover,0.78*_pulse(settle,0.0,0.104,0.331)*on_feet*softness*transfer)
				if upright > 0.0 and not r.boxing and impulse > 0.0 and dt > 0.0:
					# A transferência dura mais que o tranco. A planta que
					# recebeu o peso muda a direção da correção seguinte.
					var arrival: Vector3 = cue.get("arrival",Vector3(0.0,0.0,r.support_factor()))
					var loss := clampf(0.66*(1.0-arrival.z)+0.69*instability,0.0,1.0)
					var force := minf(1.0,power*sqrt(impulse))*softness
					var delay := (0.073+0.065*fatigue+0.038*loss)*inertia
					var sink := _pulse(age,0.032,0.108+0.062*loss,0.347)*force
					var right := _pulse(age,delay,delay+0.095,delay+0.303)*force
					var recoil_side := (0.41+0.59*loss)*sink
					var free_side := (1.0-0.34*fatigue)*right
					if low_hit:
						yield_leg = _pulse(age,0.024,0.108,0.298)*force*(0.58+0.42*loss)
						transfer_side = turn*yield_leg
						shift += turn*u*0.316*yield_leg
						hip += Vector2(-0.247,-0.038)*yield_leg
						chest += Vector2(0.126,0.144)*recoil_side
						hip_turn -= 0.211*yield_leg
						shoulder_turn += 0.214*recoil_side
						catch_front = Vector4(0.91,0.286,0.52,0.78*right)
						catch_rear = Vector4(0.34,0.134,0.455,0.89*sink)
					elif head_hit:
						var room := _rear_room(r, j)
						var take := recoil_side * room
						hip += Vector2(-0.253*take,0.121*recoil_side-0.061*take)
						chest += Vector2(0.168,0.087)*free_side
						chin += Vector2(-0.028,0.136)*free_side
						transfer_side = -sweep*recoil_side
						slip -= sweep*u*(0.199*recoil_side-0.239*free_side)
						shoulder_turn -= sweep*turn*(0.247*recoil_side-0.309*free_side)
						hip_turn += sweep*turn*0.186*recoil_side
						# O choque abre a guarda. Proteger primeiro a têmpora
						# atingida e trazer a outra luva à mandíbula depois.
						var early := _pulse(age,delay-0.042,delay+0.063,delay+0.272)*force
						catch_front = Vector4(0.597,0.065,0.439,early if sweep!=turn else right)
						catch_rear = Vector4(0.32,0.018,0.523,right if sweep!=turn else early)
					else:
						# Fechar o cotovelo sobre as costelas, em vez de
						# erguer as duas luvas como após um direto.
						var pocket := _pulse(age,0.0,0.069*inertia,0.265)*force
						var foot := _rear_room(r, j)
						var retreat := (0.186+0.239*foot)*sink
						var roll := k.begins_with("gancho") or (k.begins_with("chute") and not FightStage2D._straight_kick(k))
						# O abdome cede ao golpe. A bacia segue a pressão até o
						# apoio traseiro. Uma base curta desce mais sobre o joelho.
						hip += Vector2(-retreat,(0.134-0.108*foot)*sink)
						# A costela recebe a carga antes da bacia, então dobra e volta primeiro.
						var fold := _pulse(age,0.018,0.084+0.048*loss,0.312)*force
						chest += Vector2(-(0.186+0.239*foot)*fold-0.198*pocket,0.142*fold)
						chin += Vector2(-0.099*pocket,-0.104*right)
						protect_ribs = smoothstep(0.0,0.058*inertia,age)*softness*on_feet*smoothstep(0.0,0.29,impulse)
						slip += sweep*u*((0.361 if roll else 0.135)*sink-0.071*right)
						hip_turn -= sweep*turn*0.133*sink
						shoulder_turn += sweep*turn*(0.279 if roll else 0.141)*sink
						transfer_side = turn*sink*(0.37+0.48*foot)
						# O cotovelo cobre a costela, a outra mão fica junto
						# à têmpora. Recolher o cotovelo antes de soltar o olhar.
						var close := minf(1.0,maxf(pocket*0.81,sink))
						var guard := minf(1.0,maxf(sink,right))
						catch_front = Vector4(0.46,0.82,0.444,close)
						catch_rear = Vector4(0.368,0.099,0.462,guard)
						if roll and sweep==turn:
							catch_front = Vector4(0.495,0.091,0.462,guard)
							catch_rear = Vector4(0.33,0.758,0.471,close)
					cover = maxf(cover,maxf(catch_front.w,catch_rear.w))
				if code.ends_with("l") and cue.pos=="solto":
					# Um golpe em linha carrega o calcanhar traseiro. A
					# canela lateral dobra a costela e gira o ombro atingido.
					var force := sqrt(impulse)*power*softness
					var linear := FightStage2D._straight_kick(k) or k.begins_with("chute_lateral")
					var catch := _shock(age/inertia,.079)*force
					var trailing := _shock(age/inertia,.146)*force
					if low_hit:
						hip += Vector2(-.117,.123)*catch
						chest += Vector2(.107,.088)*trailing
						hip_turn -= sweep*turn*.159*catch
					elif linear:
						var room := _rear_room(r,j)
						chest.x -= (.127+.202*room)*catch
						hip.x -= (.075+.168*room)*trailing
						hip.y += .153*(1.-room)*trailing
					else:
						slip -= sweep*u*.219*catch
						shoulder_turn += sweep*turn*.186*catch
						hip_turn += sweep*turn*.105*trailing
						if head_hit:
							turn_head -= sweep*turn*.204*catch
						else:
							chest.y += .148*catch
			elif blocked:
				block = evade
				cover = evade
				# A luva cede, o ombro acompanha e só então o apoio freia.
				# Aparar manda a mão rival para fora da linha do rosto.
				var load_in := impulse*on_feet*softness*(0.34 if defense=="parry" else 1.0)
				var give := _pulse(settle,0.029,0.131,0.317)*load_in
				if defense == "parry":
					guard_shift = Vector3(0.283,0.127,-0.398)*redirect
				elif defense != "check":
					var cushion := _shock(elapsed,0.066)*(0.081+0.161*impulse)*on_feet*transfer*softness
					var fold := 0.39 if zone == "body" else 0.14
					guard_shift = Vector3(-1.0,fold,0.18*hit_side*r.dir*turn)*cushion
				grip = 0.48*evade + 0.33*reaction
				release_air = _pulse(elapsed,0.025,0.12,0.279)*0.32*load_in
				chest = Vector2(-0.07, 0.061) * evade + Vector2(-0.143,0.056)*give
				hip = Vector2(-0.057,0.068)*_pulse(settle,0.068,0.213,0.389)*load_in
				twist = -0.148 * redirect + 0.079 * give
				if defense == "check" and code.ends_with("l"):
					# O joelho recebe o impacto; a bacia cede sobre a
					# outra perna antes de o pé da defesa descer.
					var stop := _shock(age,.067)*load_in
					hip += Vector2(-.132,.091)*stop
					hip_turn -= .215*stop
					shoulder_turn += .148*stop
					shift += turn*u*.194*stop
				if defense == "cover":
					chest += Vector2(0.104,0.081)*evade
					hip.y += 0.071*evade
				if zone == "body" and not r.boxing and defense in ["cover","block"]:
					# O tronco fecha de lado sobre o cotovelo: o ombro desce, a costela some atrás do braço.
					ribs_arm = String(cue.get("cover_arm",r.lead()))
					ribs = evade
					var toward := 1.0 if ribs_arm == "n" else -1.0
					slip += toward*u*0.27*evade
					shoulder_turn += toward*0.10*evade
					chest += Vector2(0.05,0.15)*evade
					chin += Vector2(0.03,0.09)*evade
					# O chute empurra o corpo inteiro para o outro lado antes de o apoio segurar.
					shift -= toward*u*(0.30 if k.begins_with("chute") else 0.13)*give
					slip -= toward*u*0.16*give
				if not r.boxing and upright > 0.0 and defense != "check":
					# Antebraços verticais na linha da cabeça, cotovelos
					# juntos sobre as costelas. A mão da frente conduz o
					# desvio lateral, sem abandonar a guarda da mão oposta.
					var head_line := zone=="head"
					var palm := defense=="parry"
					var h := 0.023 if head_line else 0.736
					var shell := smoothstep(-at*0.91,-at*0.14,dt)*(1.0-smoothstep(0.066,0.341,dt))*on_feet
					catch_front = Vector4(0.93 if palm else 0.607,h,0.321 if head_line else 0.456,shell*0.816)
					catch_rear = Vector4(0.391,h+0.064,0.439,shell*0.945)
					shrug += (0.132 if head_line else 0.044)*shell
					# Bloqueio sólido descarrega o peso na sola de trás.
					# Aparar devolve a luva para o lado sem sentar na base.
					var load_back := _pulse(dt*seconds,0.022,0.112,0.289)*load_in
					var room := _rear_room(r,j)
					hip += Vector2(-0.183*room,0.104-0.072*room)*load_back
					chest.x -= 0.148*load_back
					transfer_side = turn*0.74*load_back
					hip_turn += 0.164*give
					shoulder_turn -= 0.206*give
					slip += turn*u*(0.181*redirect-0.097*give)
					cover = maxf(cover,shell)
			elif defense in ["slip", "roll", "duck", "back", "pull", "lean", "legback", "esquiva"] and not cue.has("heads"):
				var lateral := float(r.pose.get("orbit", 0.0))
				var low := defense in ["duck", "roll", "esquiva"]
				# A curva de saída não pode trocar de lado instantaneamente
				# quando a passada lateral cruza o centro da câmera.
				var flank := turn if low else lerpf(turn,signf(lateral),smoothstep(0.07,0.63,absf(lateral)))
				slip = flank * (0.17 if low else 0.31) * u * evade
				hip.y = (0.136 if low else 0.057) * evade
				chest.y = (0.191 if low else 0.081) * evade
				chest.x = -0.146 * evade if defense in ["back", "pull"] else 0.0
				if defense == "lean" or defense == "legback":
					hip.x -= 0.14 * evade
					slip *= 0.37
					chest.x -= (0.198 if defense == "lean" else 0.091) * evade
				if cue.pos == "solto" and defense in ["slip","roll","esquiva"]:
					# O joelho recebe o peso antes da cabeça. No pêndulo a
					# saída passa de uma perna para a outra sob a guarda.
					transfer_side = _pulse(dt,-minf(0.361,at),-0.083,0.207)
					if defense == "roll":
						transfer_side -= _pulse(dt,-0.048,0.139,0.402)
					transfer_side *= flank*on_feet*softness
					shift += 0.135*transfer_side*u
					hip_turn -= turn*0.128*transfer_side
				cover = 0.49 * evade
				if cue.pos == "solto" and zone=="head" and not r.boxing:
					# O pé que suporta a saída recebe o peso enquanto o
					# ombro ainda passa sob o golpe. O queixo volta por
					# último, protegido pela mão do lado de saída.
					var dip := _pulse(dt,-minf(0.292,at),0.023,0.306)*on_feet
					var entry := _pulse(dt,-minf(0.328,at),-0.088,0.079)*on_feet
					var out := _pulse(dt,-0.054,0.128,0.378)*on_feet*softness
					var reset := _pulse(dt,0.069,0.232,0.453)*on_feet*softness
					var rolling := defense == "roll"
					var retreat := defense in ["lean","back","pull"]
					var family := r.family()
					var high := family in ["thai","kick"]
					var compact := family in ["boxe","thai"]
					if low:
						# Pêndulo: agachar antes de transferir a cabeça para
						# o outro lado. O mergulho reto não cruza o eixo.
						var weave := 0.19*entry
						if rolling:
							weave = _pulse(dt,-minf(0.264,at),-0.074,0.132)
							weave -= _pulse(dt,-0.091,0.167,0.419)
							weave *= on_feet*softness*0.89
						var sink := dip*(0.173 if rolling else 0.206)
						hip += Vector2(-0.074*entry+0.068*out,sink)
						chest += Vector2(-0.143*entry+0.054*weave, sink+0.038*dip)
						chin += Vector2(-0.052*dip,0.052*dip)
						slip += flank*u*(0.269*weave-0.079*out)
						twist += flank*(0.288*weave-0.054*dip)
						pelvis_turn -= flank*0.147*weave
						if rolling:
							# A cabeça sai do corredor antes de abrir os
							# joelhos. A cintura lidera a troca de lado.
							hip_turn -= turn*flank*(0.251*weave+0.126*out)
							shoulder_turn += turn*flank*(0.367*weave-0.109*out)
							shift += flank*u*(0.124*entry-0.174*out)
							slip += flank*u*(0.226*entry-0.269*out)
							chest += Vector2(-0.069*entry+0.149*out,0.176*dip)
							chin += Vector2(-0.105*dip,0.081*dip)
							hip.y += 0.143*dip
					elif retreat:
						# No recuo o quadril permanece sob a base, enquanto
						# a escápula volta à frente antes da cabeça.
						var pull := 0.124 if defense=="pull" else 0.076
						hip += Vector2(0.088*entry-0.083*out,0.074*out)
						chest += Vector2(-pull*dip + 0.125*reset,0.044*entry)
						chin = Vector2(0.046,0.106)*dip
						twist += turn*(0.121*out-0.113*entry)
						pelvis_turn += turn*0.097*out
					else:
						# A esquiva curta é uma rotação no plano transversal.
						# A lateral 2D lê o recuo do queixo e a subida do ombro.
						chest += Vector2(-0.087*entry+0.076*reset,0.039*dip)
						hip += Vector2(-0.032*dip,0.036*entry)
						chin = Vector2(-0.054,0.093)*dip
						slip += flank*u*(0.201*dip+0.118*out)
						twist += flank*(0.204*dip-0.093*reset)
						pelvis_turn -= flank*0.091*out
						shoulder_turn += flank*turn*0.216*dip
						hip_turn -= flank*turn*0.126*entry
						shift += flank*u*(0.149*entry+0.095*dip)
						chin += Vector2(-0.084,0.049)*dip
					# Uma esquiva bem-sucedida não deve parecer um bloqueio
					# por manter a luva estendida até o pé ou punho que errou.
					evade_cover = smoothstep(-minf(0.323,at),-0.053,dt)*(1.0-smoothstep(0.116,0.392,dt))
					evade_cover *= on_feet*softness*(0.938 - 0.107*fatigue)
					var reach := (0.552 if compact else 0.711) + (0.151*out if not retreat else 0.112*dip)
					var sink_hand := 0.138*dip if retreat else 0.0
					evade_front = Vector3(reach,(0.166 if high else 0.251)+0.118*fatigue+0.061*entry+sink_hand,0.432)
					evade_rear = Vector3(0.374,0.134+0.094*fatigue+0.053*out+0.57*sink_hand,0.491)
					shrug = (0.171 if family=="boxe" else 0.117)*(0.69*entry + 0.75*dip)
					cover = maxf(cover,0.673*evade_cover)
					grip = 0.39*evade_cover
					release_air = (0.21+0.16*fatigue)*out
			if cue.has("watch") and cue.pos == "solto" and p < at:
				anticipate = read_start(cue.watch, p, at, seconds)*on_feet
				var high := anticipate.x
				var low := anticipate.y
				var leg_line := anticipate.z
				hip += Vector2(-0.042*high - 0.173*leg_line, 0.087*low + 0.043*high)
				chest += Vector2(-0.109*high - 0.196*leg_line, 0.216*low + 0.093*high)
				chin += Vector2(0.035*low, 0.066*high)
				twist -= turn*(0.148*high + 0.103*low)
				slip -= turn*u*(0.122*high + 0.078*low)
				shift += turn*u*0.138*leg_line
				shrug += 0.153*high
				grip = maxf(grip, 0.45*anticipate.length())
	elif kind == "queda" and cue.td in ["double", "single"]:
		# A entrada baixa termina antes que a coreografia de chão assuma.
		var level := _pulse(p, 0.0, 0.19, 0.48) * smoothstep(0.66, 1.61, depth)
		var lock := _pulse(p, 0.08, 0.32, 0.58) * smoothstep(0.72, 1.67, depth)
		if active:
			shoot = lock
			hip = Vector2(-0.08 * level + 0.13 * lock, 0.21 * level)
			chest = Vector2(0.15 * lock, 0.272 * level)
			# A cabeça fica ao lado da cintura até a passagem para o
			# solo, inclusive quando o joelho da frente toca a lona.
			slip = turn * u * _pulse(p, 0.11, 0.35, 0.64) * 0.85
			# A passada da dupla empurra pelo centro. Na simples, a
			# cabeça fica por dentro e a bacia vira ao recolher a perna.
			var single: bool = cue.td == "single"
			var penetrate := _pulse(p,0.16,0.375,0.54) * lock
			pelvis_turn = 0.135*level + turn*penetrate*(0.29 if single else 0.08)
			twist -= turn*(0.192 if single else 0.1)*penetrate
			shift += turn*u*(0.268 if single else 0.073)*penetrate
			if cue.ok:
				hip += Vector2(0.18,-0.17)*penetrate
				chest += Vector2(0.16,-0.123)*penetrate
			else:
				chest += Vector2(-0.128,0.115)*penetrate
				chin.y += 0.085*penetrate
		else:
			sprawl = lock * (0.75 if bool(cue.ok) else 1.0)
			hip = Vector2(-0.208, 0.104) * sprawl
			chest = Vector2(0.072, 0.203) * sprawl
			slip = -turn * 0.097 * u * sprawl
			if not cue.ok:
				var stuff := _pulse(p,0.22,0.406,0.59) * sprawl
				hip += Vector2(-0.24,0.134)*stuff
				chest += Vector2(0.079,0.202)*stuff
				pelvis_turn -= turn*0.184*stuff
	if not held.is_empty():
		var stay := float(cue.room)
		hip += held[0] * stay
		chest += held[1] * stay
		chin += held[2] * stay
		shift += held[3] * stay
		slip += held[4] * stay
		transfer_side += held[5] * stay
		hip_turn += held[6] * stay
		shoulder_turn += held[7] * stay
		pelvis_turn += held[8] * stay
		turn_head += held[9] * stay
		shrug = maxf(shrug, held[10] * stay)
		cover = maxf(cover, held[11] * stay)
		if held[12] * stay > evade_cover:
			evade_cover = held[12] * stay
			evade_front = held[14]
			evade_rear = held[15]
		grip = maxf(grip, held[13] * stay)
	# Na vista 3D quem leva o corpo atrás da cabeça é `slip_3d.gd`, depois da captura.
	if cue.has("heads") and upright > 0.0 and not cue.get("slip3d", false):
		# Na luta de boxe jogada o lugar de cada cabeça vem do motor, em metros de um corpo de 1,78 m: x para a frente, y para
		# a própria esquerda e z para baixo. Os joelhos cedem, o tronco tomba a partir da bacia e os pés ficam.
		var place: Vector3 = cue.heads[i] / 0.215 * upright
		var gone := smoothstep(0.04, 0.16, (cue.heads[i] as Vector3).length()) * upright
		var fall := float(cue.over[i]) * upright
		var wing := clampf(place.y / 1.12, -1.0, 1.0)
		hip += Vector2(-0.16*place.x + 0.15*fall, 0.50*place.z + 0.10*fall)
		chest += Vector2(0.84*place.x + 0.48*fall, 0.88*place.z + 0.24*fall)
		chin += Vector2(0.16*place.x + 0.13*fall, 0.12*place.z + 0.10*fall)
		shift -= 0.22*r.dir*place.y*u
		slip -= 0.78*r.dir*place.y*u
		transfer_side -= 0.64*r.dir*wing
		twist -= 0.20*r.dir*wing
		shoulder_turn -= 0.18*turn*r.dir*wing
		chase = 1.30
		if not (active and kind == "golpe") and not blocked:
			# As luvas descem junto com a cabeça, rentes ao queixo.
			evade_cover = maxf(evade_cover, 0.74*gone)
			evade_front = Vector3(0.58,0.21,0.44)
			evade_rear = Vector3(0.38,0.14,0.49)
			cover = maxf(cover, 0.60*gone)
	if check_lift > 0.0:
		hip += Vector2(-0.29,-0.19)*check_lift
		chest += Vector2(-0.398,-0.035)*check_lift
		chin += Vector2(0.065,0.093)*check_lift
		cover = maxf(cover,check_lift*0.82)
		shift += turn*0.18*u*check_lift
	if hip.is_zero_approx() and chest.is_zero_approx() and chin.is_zero_approx():
		return
	var scale := Vector2(r.dir, 1.0) * u
	j.hip += hip * scale
	j.waist += hip.lerp(chest, 0.44) * scale
	j.neck += chest * scale
	j.head += (chest + chin) * scale
	j.sh += chest * scale
	for arm in ["na","fa"]:
		var anchored := drive if arm.left(1) == strike_side and part in ["a", "e"] else shoot
		j[arm + "_sh"] += chest * scale
		if shrug > 0.0 and arm.left(1)==r.lead():
			j[arm + "_sh"] += Vector2(0.346*shrug,-shrug)*scale
		j[arm + "_el"] += chest * scale * (1.0 - 0.57 * anchored)
		j[arm + "_wr"] += chest * scale * (1.0 - anchored)
	if protect_ribs > 0.0:
		_limit_fold(r,j,protect_ribs)


## Fase 1 é o contato já marcado pelo lance. O tronco sai primeiro,
## a escápula avança depois e a mão acelera no último trecho. Na saída
## usamos o tempo de recuperação do atleta, já corrigido por sua inércia.
func _punch(cue: Dictionary, phase: float, settle: float, direction: float, fatigue: float, resisted: bool, boxing: bool) -> float:
	var quick := lead and not hook and not rising
	var short_arc: bool = bool(cue.get("linked",false)) or cue.get("intercept","") != ""
	var effort := 0.46 if quick else (1.14 if hook else 1.0)
	var preparation := upright*(0.54 if short_arc else 1.0)
	var p := float(cue.p)
	var finish := upright*(1.0-smoothstep(0.69,1.0,p))
	var stop := 0.017 if resisted else 0.089
	# Soltar a luva, dobrar o cotovelo e então fechar a guarda.
	# O cansaço atrasa a recomposição, sem deslocar o contato.
	var snap := 0.239 if quick or short_arc else (0.248 if resisted else 0.346)
	snap += 0.048 * fatigue
	if not short_arc:
		# No gancho o retorno recolhe o cotovelo após o arco lateral.
		# O uppercut volta por dentro, pelo caminho mais curto.
		snap += 0.041 if hook else (-0.021 if rising else 0.0)
	if quick and resisted and not boxing:
		# A volta do jab parte do cotovelo. O ombro ainda fecha
		# o queixo enquanto o antepé de trás recompõe a distância.
		stop = 0.009
		snap *= 0.87
	var retract := smoothstep(stop,snap,settle)
	if resisted and not boxing and not hook and not rising:
		# O cotovelo já recolhe a força enquanto o ombro permanece alto.
		# A fração balística distribui a volta por mais quadros.
		# Se a mão parou no antebraço, a defesa amortece a saída.
		var pushback := 0.24 if blocked else 0.47
		var early := clampf(settle/snap,0.0,1.0)
		retract = lerpf(retract,early*(2.0-early),pushback)
	to_guard = retract*finish*(0.95 if resisted else 0.74)
	setup_arc = _pulse(phase,0.018,0.38 if quick else 0.47,0.94)*preparation
	var push_at := 0.535 if quick else (0.666 if rising else 0.62)
	var turn_at := 0.785 if quick else (0.882 if hook else 0.845)
	var thrust := _pulse(phase,0.09,push_at,1.0)*upright
	var rotation := _pulse(phase,0.36,turn_at,1.0)*upright
	var hold := smoothstep(0.47,1.0,phase)*(1.0-smoothstep(stop,snap,settle))*finish
	hip_turn = direction*effort*(0.206*thrust-0.088*setup_arc+0.104*hold-0.124*to_guard)
	shoulder_turn = direction*effort*(0.138*rotation-0.136*setup_arc+0.095*hold-0.183*to_guard)
	# A mão de guarda fecha antes de abrir a outra. O cotovelo oposto
	# protege a costela mesmo enquanto o tronco atravessa um erro.
	punch_guard = smoothstep(0.0,0.48,phase)*(1.0-smoothstep(snap*0.72,snap+0.237,settle))*finish
	brace = maxf(brace,punch_guard*((0.98 if boxing else 0.94)-0.18*fatigue))
	if not hook and not rising:
		extend = smoothstep(0.09 if quick else 0.30,0.864,phase)
		guide = _pulse(phase,0.022,0.51,0.962)*upright*(0.66 if quick else 0.79)
	recover = maxf(recover,to_guard*(0.71 if quick else 0.59))
	return setup_arc*effort*(0.267 if rising else (0.163 if hook else 0.098))


## Inclinação do tronco para o adversário de que quem está em guarda não passa para trás, em graus, e em quantos graus ela chega.
const LEAN := 5.0
const LEAN_SOFT := 5.0


## Quanto o pescoço precisa avançar para o tronco `line` (da bacia ao pescoço) não ficar a prumo nem cair para trás.
static func forward(line: Vector3, dir: float) -> float:
	var pitch := rad_to_deg(atan2(line.x * dir, line.y))
	var over := pitch - LEAN
	var want := LEAN + 0.5 * (over + sqrt(over * over + LEAN_SOFT * LEAN_SOFT))
	return line.y * (tan(deg_to_rad(want)) - tan(deg_to_rad(pitch))) if line.y > 0.0 and pitch > -40.0 else 0.0


## 1 em guarda, com as mãos no lugar ou fechadas, sem bater, esquivar nem levar golpe. O pêndulo entra com o tronco: nele continua.
func calm() -> float:
	var busy := maxf(maxf(windup, travel), maxf(recoil, maxf(reaction, evade_cover * (1.0 - weave_guard))))
	return upright * (1.0 - smoothstep(0.0, 0.5, busy))


## A guarda espacial usa os mesmos perfis e o compasso da passagem
## lateral. A mão da frente mede a distância, a outra protege o queixo.
## No contato a trajetória do golpe e do bloqueio assume o controle.
## `settled`: quanto a base já vem da gravação (`StanceActions.settled`).
func ready(r: Rig2D, other: Rig2D, i: int, cue: Dictionary, j: Dictionary = {}, settled := 0.0) -> void:
	if r.boxing or upright <= 0.001 or not r.grounded() or not cue.has("rhythm"):
		return
	survey = GuardRead.range_hand(r,other,cue,i)
	survey.x *= 1.0-weave_guard
	var style := GuardRead.stance(r)
	var beat := GuardRead.phase(r,i,cue,0.0)
	var read := GuardRead.read(r,other,cue,i,beat)
	var near := read.z
	var tire := read.w
	var loose := 1.0-near
	var family := r.family()
	var wrestler := family in ["bjj","wrestler","sambo","judo","sumo","greco"]
	var lower := read.x if wrestler else 0.0
	var range_hand := 0.84 + loose*(0.31+style.z) + read.x*0.424
	var lift := 0.38 + style.y + 0.235*tire - 0.087*near
	var travel := sin(beat)*style.w
	front_guard = Vector3(range_hand,-lift+travel-0.185*lower,0.421+loose*0.139)
	back_guard = Vector3(0.403+0.099*loose,-0.191-0.179*tire-0.286*lower-0.33*travel,0.522)
	alignment = upright * (1.0-block) * (1.0-0.8*reaction) * (1.0-sprawl)
	var idle := alignment * (1.0-maxf(cover,drive)) * (1.0-tire*0.63)
	var turn := 1.0 if r.rear()=="n" else -1.0
	slip += turn*u*idle*(read.y*0.69 + travel*0.57)
	twist += idle*(0.086*read.x + 0.032*sin(beat*0.54))
	if j.is_empty():
		return
	var action := Gesture.new()
	action.settled = settled
	action.sample(r,other,cue,i,beat,read,idle)
	if String(cue.type) != "golpe" or int(cue.side) == i or String(cue.code) == "":
		face = action.expression
	crown = action.crown
	if String(cue.type) not in ["","move","pausa","estudo","finta"]:
		return
	var scale := Vector2(r.dir,1.0)*u
	var weight := action.shift*scale
	var spine: Vector2 = j.neck-j.hip
	var tilt := action.tilt*r.dir
	var lean := weight + spine.rotated(tilt)-spine
	j.hip += weight
	j.waist += weight.lerp(lean,0.44)
	j.neck += lean
	j.sh += lean
	j.head += lean + Vector2(action.chin*r.dir,action.chin*0.47)*u
	var chamber := action.chamber*(1.0-smoothstep(0.016,0.19,float(r.feet_up[r.rear()+"l"])))
	chamber *= 1.0-clampf(float(r._free_w[r.rear()+"l"]),0.0,1.0)
	if chamber>0.001:
		var leg := r.lead()+"l"
		var ankle: Vector2 = j[leg+"_an"]
		var toes := ankle.direction_to(j[leg+"_toe"])
		r._support_leg(j,leg,ankle+Vector2(-0.123,-1.194)*scale*chamber,u)
		var axis := toes.lerp(Vector2(0.51*r.dir,0.86),chamber).normalized()
		j[leg+"_toe"] = j[leg+"_an"]+axis*0.55*u
	for s: String in [r.lead(),r.rear()]:
		var arm := s+"a"
		var front := s==r.lead()
		var reach := (action.front if front else action.rear)*scale
		j[arm+"_sh"] += lean + (action.shoulder*scale if front else Vector2.ZERO)
		j[arm+"_el"] += lean + reach*0.42
		j[arm+"_wr"] += lean + reach
	front_guard += Vector3(action.front.x,-action.front.y,-action.shell*0.13)
	back_guard += Vector3(action.rear.x,-action.rear.y,-action.shell*0.12)
	cover = maxf(cover,action.shell)
	if action.hand_front.w > catch_front.w:
		catch_front = action.hand_front
	if action.hand_rear.w > catch_rear.w:
		catch_rear = action.hand_rear
	pelvis_turn += action.transfer*0.11
	twist += 0.27*action.shoulder.x
	slip += turn*u*(0.23*action.transfer+action.tilt*0.7)


## Cinemática inversa no plano definido pela articulação e pelo polo.
## O comprimento mínimo preserva o volume entre bíceps e antebraço.
## Nunca esticar um osso para alcançar o adversário.
static func solve(origin: Vector3, bend: Vector3, tip: Vector3, pole: Vector3, a: float, b: float, minimum: float, weight: float) -> Array:
	if weight < 0.001:
		return [bend, tip]
	var ray := tip - origin
	if ray.length_squared() < 0.00001:
		return [bend, tip]
	var dir := ray.normalized()
	var distance := clampf(ray.length(), maxf(absf(a - b) + 0.002, (a + b) * minimum), (a + b) * 0.998)
	var axial := (distance * distance + a * a - b * b) / (2.0 * distance)
	var height := sqrt(maxf(0.0, a * a - axial * axial))
	var normal := pole.slide(dir)
	if normal.length_squared() < 0.0001:
		normal = (bend - origin).slide(dir)
	if normal.length_squared() < 0.0001:
		normal = dir.cross(Vector3.UP if absf(dir.y) < 0.91 else Vector3.RIGHT)
	var hinge := origin + dir * axial + normal.normalized() * height
	return [bend.lerp(hinge, weight), tip.lerp(origin + dir * distance, weight)]


func arm(r: Rig2D, pair: Dictionary, side: String, shoulder: Vector3, elbow: Vector3, wrist: Vector3, head: Vector3) -> Array:
	var hit_arm := side == strike_side and part in ["a", "e"]
	var forward := Vector3.RIGHT * r.dir
	var lateral := Vector3.BACK if side == "n" else Vector3.FORWARD
	var a := r.upper_arm * r.reach_k * u
	var b := r.forearm * r.reach_k * u
	var pole := (elbow - shoulder.lerp(wrist, 0.5)) / u
	var amount := maxf(upright, maxf(shoot, sprawl))
	var guard := 0.0
	if hit_arm:
		# O ombro cobre a mandíbula e projeta a luva. A mão descreve
		# um arco de fora para dentro, de baixo para cima no uppercut.
		var sweep := 0.62 if hook or part == "e" else (0.26 if hammer else 0.08)
		shoulder += (forward * 0.114 + Vector3.UP * 0.094) * u * drive
		wrist += lateral * (sweep * (windup + 0.53 * return_arc) + drive * (1.0 - contact) * sweep) * u
		wrist -= forward * u * (0.085 * windup + 0.166 * recoil)
		wrist += forward*u*0.17*answer
		if rising:
			wrist.y -= 0.26 * u * (windup + 0.48 * return_arc)
		if hammer:
			wrist.y += 0.175 * u * windup
		# Encurtar o raio do gancho, mantendo altura. O uppercut
		# carrega junto à costela. Soltar ambos antes do ajuste de contato.
		if setup_arc > 0.0 and part == "a" and (hook or rising):
			var pocket := shoulder + (forward*0.69+lateral*0.21+Vector3.DOWN*0.68)*u
			if hook:
				pocket = head + (forward*1.19+lateral*1.03+Vector3.DOWN*(0.13 if zone=="head" else 0.91))*u
			wrist = wrist.lerp(pocket,setup_arc*0.58)
		if guide > 0.0 or recover > 0.0:
			var home := head + (forward*0.445 + lateral*0.406 + Vector3.DOWN*0.158)*u
			if guide > 0.0:
				var line := forward + Vector3.UP*(0.375 if zone=="head" else -0.189) - lateral*0.123
				var start := home + forward*u*(0.615 if lead else 0.0)
				wrist = wrist.lerp(start.lerp(shoulder+line.normalized()*(a+b),extend),guide)
			wrist = wrist.lerp(home,recover)
		var arc := lateral * (1.0 if hook or part == "e" else 0.49) + Vector3.DOWN * (0.22 if hook else 0.86)
		if hook and not blocked and not landed and defense in ["roll","duck","esquiva","slip"]:
			# O gancho perdido sai tangente à guarda e volta em arco.
			# Em câmera lateral o punho não deve subir como num uppercut.
			var miss := shoulder + forward*u*1.69 + lateral*(0.76-0.96*return_arc)*u
			miss.y = head.y + 0.457*u
			wrist = wrist.lerp(miss,smoothstep(0.09,0.89,drive))
			arc.y = -0.087
		if hammer:
			arc.y = 0.33
		pole = pole.lerp(arc, drive * 0.86)
		if landed or blocked:
			var target: Vector3 = pair.head if zone == "head" else pair.chest
			var reach := (target - shoulder).normalized()
			var radius := (0.41 if zone == "head" else 0.515) * float(pair.foe_u)
			if blocked:
				radius += 0.36 * u
			if part == "e":
				var elbow_goal := shoulder + reach * a
				var fold := head + (forward * 0.51 - lateral * 0.28 + Vector3.DOWN * 0.2) * u
				var guard_wrist := elbow_goal + elbow_goal.direction_to(fold) * b
				# O braço dobra para a cotovelada durante todo o caminho do golpe, e não só nos quatro quadros em volta
				# do contato: com o punho colado no ombro, a troca rápida fazia o cotovelo andar mais de 30 cm num quadro.
				var folded := maxf(contact, travel)
				wrist = wrist.lerp(guard_wrist, folded)
				pole = pole.lerp((elbow_goal - shoulder) / u, folded)
			else:
				var normal := -reach
				if hook:
					normal = (normal + lateral * 0.72).normalized()
				elif rising:
					normal = (normal + Vector3.DOWN * 0.63).normalized()
				var padding := (0.53 if r.boxing else 0.369) * r.hand_size * u
				var surface := target + normal * (radius + padding)
				# Corrigir o último trecho, sem trazer um golpe curto
				# de outra posição da lona nem converter erro em acerto.
				wrist += (surface - wrist).limit_length(chase * u) * contact
		guard = recoil * 0.42 + 0.14 * upright * (1.0 - cover)
		amount = maxf(amount, drive)
	elif shoot > 0.0:
		var lock: Vector3 = pair.hips + lateral * 0.52 * u + forward * 0.28 * u
		lock.y -= 0.38 * u
		wrist += (lock - wrist).limit_length(0.64 * u) * shoot
		pole = pole.lerp(lateral * 0.74 - Vector3.UP * 0.49, shoot)
	elif sprawl > 0.0:
		var frame: Vector3 = pair.chest + lateral * u * 0.63
		wrist += (frame - wrist).limit_length(0.92 * u) * sprawl
	else:
		guard = cover * (0.82 if block > 0.0 else 0.54)
		guard += 0.14 * upright * (1.0 - guard)
	if guard > 0.0:
		var front := side == r.lead()
		var shelf := head + (lateral * 0.525 + forward * (0.648 if front else 0.375) + Vector3.DOWN * 0.26) * u
		if block > 0.0:
			shelf.y += (0.172 if zone == "head" else -0.374) * block * u
		wrist += (shelf - wrist).limit_length(0.83 * u) * guard
		pole = pole.lerp(Vector3.DOWN + lateral * 0.19, guard * 0.7)
	if alignment > 0.0:
		var front := side == r.lead()
		var profile := front_guard if front else back_guard
		var goal := head + (forward*profile.x + Vector3.UP*profile.y + lateral*profile.z)*u
		var adjust := alignment * (0.405 if front else 0.556)
		if hit_arm:
			# Esvanecer antes da armação e recuperar no fim do gesto,
			# sem desviar um soco que já está a caminho.
			adjust *= 1.0 - smoothstep(0.0,0.46,maxf(cover,drive))
		elif strike_side != "":
			adjust *= 1.0 - 0.67*kick
			goal.y += cover*0.108*u
		wrist += (goal-wrist).limit_length(1.02*u)*adjust
		pole = pole.lerp(Vector3.DOWN + lateral*0.228,adjust*0.47)
	if brace > 0.0 and side != strike_side:
		var cheek := head + (forward*(0.484 if side==r.lead() else 0.373) + lateral*0.507 + Vector3.DOWN*(0.142+0.076*kick))*u
		wrist = wrist.lerp(cheek,brace)
		pole = pole.lerp(Vector3.DOWN + lateral*0.337,brace*0.74)
	if evade_cover > 0.0:
		var temple := evade_front if side==r.lead() else evade_rear
		var slot := head+(forward*temple.x + Vector3.DOWN*temple.y + lateral*temple.z)*u
		wrist = wrist.lerp(slot,evade_cover)
		pole = pole.lerp(Vector3.DOWN + forward*0.16 + lateral*0.271,evade_cover*0.83)
	if counterweight > 0.0 and side == strike_side:
		var swing := shoulder + (forward*(-1.32+0.59*round_arc)+lateral*1.19+Vector3.DOWN*1.41)*u
		wrist = wrist.lerp(swing,counterweight*0.86)
		pole = pole.lerp(lateral*0.433-forward*0.721+Vector3.DOWN*0.39,counterweight)
	var shield_hand := catch_front if side==r.lead() else catch_rear
	if shield_hand.w > 0.0:
		var slot := head+(forward*shield_hand.x+Vector3.DOWN*shield_hand.y+lateral*shield_hand.z)*u
		wrist = wrist.lerp(slot,shield_hand.w)
		pole = pole.lerp(Vector3.DOWN+forward*0.09+lateral*0.14,shield_hand.w)
	if side == r.lead() and not guard_shift.is_zero_approx():
		wrist += u*(forward*guard_shift.x + lateral*guard_shift.z + Vector3.DOWN*guard_shift.y)
	if not anticipate.is_zero_approx():
		var target := _shield(side == r.lead())
		var guard_point := head+(forward*target.x + Vector3.DOWN*target.y + lateral*0.476)*u
		wrist = wrist.lerp(guard_point,target.z)
		pole = pole.lerp(Vector3.DOWN + lateral*0.193,target.z)
	pole += lateral * 0.096 * amount
	var chain := solve(shoulder, elbow, wrist, pole, a, b, 0.258, amount)
	return [shoulder, chain[0], chain[1]]


## Evitar que a guarda neutra da captura puxe a luva para baixo no
## instante em que ela está ocupada protegendo a têmpora ou o queixo.
func hand_task(r: Rig2D, side: String) -> float:
	if r.boxing:
		return 0.0
	var cover_hand := catch_front.w if side==r.lead() else catch_rear.w
	var weight := maxf(maxf(cover_hand,evade_cover),anticipate.length())
	if side != strike_side:
		weight = maxf(weight,brace)
	elif part == "l":
		weight = maxf(weight,counterweight)
	if _blend > 0.0:
		# A captura neutra não pode derrubar a luva no primeiro
		# quadro de uma combinação. A outra mão ainda cobre a face.
		weight = lerpf(weight, _prior.hand_task(r,side), _blend)
	return clampf(weight,0.0,1.0)


## A mão que acabou de bloquear pode ser a que vai contra-atacar.
## Misturar os alvos com a orientação anterior do cotovelo e resolver o
## comprimento novamente para não encurtar o braço na troca de função.
func bridge_arm(r: Rig2D, pair: Dictionary, side: String, start: Vector3, bend: Vector3, tip: Vector3, head: Vector3, arm_pose: Array) -> Array:
	var old: Array = _prior.arm(r,pair,side,start,bend,tip,head)
	if _blend >= 0.999:
		return old
	var shoulder := Vector3(arm_pose[0]).lerp(old[0],_blend)
	var elbow := Vector3(arm_pose[1]).lerp(old[1],_blend)
	var wrist := Vector3(arm_pose[2]).lerp(old[2],_blend)
	var pole := (elbow - shoulder.lerp(wrist,0.5))/u
	var chain := solve(shoulder,elbow,wrist,pole,r.upper_arm*r.reach_k*u,r.forearm*r.reach_k*u,0.258,1.0)
	return [shoulder,chain[0],chain[1]]


## O ajuste de alcance da captura às vezes levanta os dois pés.
## Descarregar apenas o apoio motor na lona enquanto o outro pé sai.
func plant_depth(r: Rig2D, ld: String, height: float) -> float:
	if pivot_side == "" or not ld.begins_with(pivot_side) or height <= 0.0:
		return 0.0
	var pressure := smoothstep(0.065,0.414,heel_drive)*upright
	pressure *= 1.0-smoothstep(0.017,0.53,float(r._free_w[ld]))
	return height * pressure * (1.0-smoothstep(0.316,0.626,height/u))


## O marcador da sola fica no piso. A malha prende a tíbia ao
## tornozelo acima dele. Distribuir esta diferença entre os dois ossos
## da perna, acompanhando o arco do calcanhar sem deslocar o antepé.
func support_knee(body: Human3D, r: Rig2D, s: int, ld: String, hip: Vector3, knee: Vector3, heel: Vector3, toe: Vector3) -> Vector3:
	var weight := upright * (1.0-smoothstep(0.058,0.51,minf(heel.y,toe.y)/u))
	if ld.begins_with(strike_side) and part in ["l","k"]:
		weight *= 1.0-maxf(drive,windup)
	if weight < 0.001:
		return knee
	var sole := heel.direction_to(toe)
	var height := float(body.joint_pos["l-ankle" if s==0 else "r-ankle"].y)-body.sole
	var ankle := heel + Vector3.UP.slide(sole).normalized()*height
	var length := (r.thigh_length+r.shin_length)*u
	var span := maxf(length-height,hip.distance_to(ankle)*1.003)
	var thigh := span * r.thigh_length*u/length
	var forward := Vector3.RIGHT*r.dir
	var pole := (knee-hip.lerp(heel,0.5))/u
	# Com a perna estendida o plano da dobra quase desaparece.
	# Guiar a patela na direção dos dedos ao retomar a flexão.
	pole += forward*0.118 + sole.slide(Vector3.UP)*(0.176+0.186*absf(transfer_side))
	return solve(hip,knee,ankle,pole,thigh,span-thigh,0.12,weight)[0]


## O pé gravado já traz flexão e torção. Conduzir a sola até o
## ângulo de impulso, sem somar outra elevação à que foi capturada.
func _push_off(r: Rig2D, side: String, heel: Vector3, toe: Vector3, support: float) -> Vector3:
	var axis := heel.direction_to(toe)
	var sign_z := 1.0 if side == "n" else -1.0
	var motor := side == pivot_side
	var jab := technique.begins_with("jab")
	var push := heel_drive*(2.0 if jab else 1.0)
	var weight := maxf(push,absf(transfer_side))*support
	if weight < 0.001:
		return heel
	var loaded := maxf(0.0,sign_z*transfer_side)
	var pitch := 0.094 + 0.132*maxf(0.0,-sign_z*transfer_side)
	var yaw := atan2(axis.z*sign_z,axis.x*r.dir)
	if motor:
		pitch = 0.345 if jab else 0.477
		yaw = 0.263 if jab else (-0.342 if hook else -0.151)
	else:
		pitch *= 1.0-loaded
		yaw = clampf(yaw,-0.27,0.69)
		if yield_leg > 0.0 and side==r.lead():
			# O calcanhar da perna golpeada cede para fora, sem
			# arrastar os dedos nem erguer a perna como numa checagem.
			pitch += 0.351*yield_leg
			yaw -= 0.512*yield_leg
	var target := Vector3(r.dir*cos(yaw),0.0,sign_z*sin(yaw))*cos(pitch) + Vector3.DOWN*sin(pitch)
	return toe - axis.lerp(target,minf(1.0,weight*0.88)).normalized()*0.55*u


func leg(r: Rig2D, pair: Dictionary, side: String, hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3) -> Array:
	var active := side == strike_side and part in ["l", "k"]
	var forward := Vector3.RIGHT * r.dir
	var lateral := Vector3.BACK if side == "n" else Vector3.FORWARD
	var pole := (knee - hip.lerp(ankle, 0.5)) / u
	var amount := maxf(upright, maxf(shoot, sprawl))
	if active:
		var open := 0.19 if straight_kick or part == "k" else 0.84
		var chamber := windup + 0.7 * return_arc + drive * (1.0 - contact)
		pole += (lateral * 0.1 + forward * 0.19) * (1.0 - drive)
		var sweep := lateral * u * chamber * open
		ankle += sweep
		toe += sweep
		pole = pole.lerp(Vector3.UP + lateral * open + forward * 0.235, 0.78 * drive)
		if (landed or blocked) and part == "l":
			var target: Vector3 = pair.head if zone == "head" else pair.chest
			if zone in ["legs", "leg"]:
				target = pair.thigh
			var pad := 0.43 if straight_kick else 0.24
			var tangent := lateral * (0.06 if straight_kick else 0.37)
			var focus := target + (tangent - forward * (pad + (0.3 if blocked else 0.0))) * u
			var dz := (focus - ankle).limit_length(0.63 * u) * contact
			ankle += dz
			toe += dz
		amount = maxf(amount, kick)
	else:
		# Girar o calcanhar em torno da bola do pé plantado. O pé que
		# atravessa a base continua seguindo a passada original.
		var support := 1.0 - clampf(float(r._free_w[side + "l"]), 0.0, 1.0)
		var push_foot := heel_drive if side==pivot_side else 0.0
		var transfer := load if pivot_side=="" else push_foot*1.41
		var pivot := (kick * 0.61 + transfer * 0.22) * support
		if part=="a" or absf(transfer_side)>0.001:
			ankle = _push_off(r,side,ankle,toe,support)
		elif pivot > 0.001:
			var pivot_angle := pivot * r.dir * lateral.z
			ankle = toe + (ankle - toe).rotated(Vector3.UP, pivot_angle)
			ankle.y += (0.104 * kick + 0.071 * transfer) * u * support
		if kick > 0.0:
			# Na saída de um chute manter o antepé na lona e o calcanhar móvel.
			var push := kick * (1.0 - smoothstep(0.08, 0.53, toe.y / u))
			var axis := (toe - ankle).normalized()
			axis.y = maxf(-0.56, axis.y)
			axis.x += 0.29 * r.dir
			ankle = ankle.lerp(toe - axis.normalized() * u * 0.55, push)
		pole += lateral * (0.1 + 0.15 * kick) + forward * 0.19
	var chain := solve(hip, knee, ankle, pole, r.thigh_length * u, r.shin_length * u, 0.22, amount)
	knee = chain[0]
	# Uma perna de apoio já está travada pelo rig no piso.
	if active:
		toe += Vector3(chain[1]) - ankle
		ankle = chain[1]
		if part == "l":
			# O peito do pé prolonga a canela no circular. No frontal
			# recolhem-se os dedos até que a sola se volte para a frente.
			var shin := (ankle - knee).normalized()
			var instep := Vector3.UP if straight_kick else (shin + lateral * 0.11).normalized()
			var axis := (toe - ankle).normalized().lerp(instep, drive * 0.89)
			toe = ankle + axis.normalized() * 0.55 * u
	return [knee, ankle, toe]


## A vista lateral mantém o contato já resolvido no plano da lona.
## Só a guarda e a preparação/recuperação podem afastar o punho.
func planar(r: Rig2D, lens: Vector3, i: int, cue: Dictionary) -> Dictionary:
	var j := r.joints(lens.x, lens.y, lens.z)
	restore_exit(r,j,cue,i,lens)
	var original := j.duplicate()
	sample(r, j, i, cue)
	if upright + shoot + sprawl <= 0.0:
		return j
	# Dissolver também a segunda passagem do IK nas pontas da ação.
	# Assim uma sequência começa e termina na guarda já desenhada.
	var envelope := smoothstep(0.0, 0.18, maxf(cover, maxf(shoot, sprawl)))
	envelope = maxf(envelope, smoothstep(0.0, 0.28, maxf(anticipate.length(),gather)))
	envelope = maxf(envelope,check_lift)
	if envelope <= 0.0:
		return j
	for side: String in ["n", "f"]:
		var ld := side + "l"
		if check_lift > 0.0 and side == r.lead():
			var base: Vector2 = j.hip
			var shin := shield(r,Vector3(base.x,-base.y,0),side,true)
			for index in 3:
				var key: String = ld+["_kn","_an","_toe"][index]
				j[key] = Vector2(j[key]).lerp(Vector2(shin[index].x,-shin[index].y),check_lift)
		elif not (side == strike_side and part in ["l", "k"]):
			var ankle: Vector2 = j[ld + "_an"]
			if yield_leg > 0.0 and side == r.lead():
				var toe: Vector2 = j[ld+"_toe"]
				var roll := (ankle-toe).rotated(0.421*r.dir*yield_leg)
				ankle = toe + roll
			r._support_leg(j, ld, ankle, u)
			j[ld + "_an"] = ankle
		elif part == "l":
			var ankle: Vector2 = j[ld + "_an"]
			if chamber > 0.0:
				# Coxa conduz, calcanhar dobra por baixo. Repetir a dobra na
				# saída para que a perna não volte esticada como um pêndulo.
				var knee: Vector2 = j[ld + "_kn"]
				var bend := chamber*(0.38 if zone in ["leg","legs"] else 0.64) + 0.16*round_arc
				# O apoio esvazia primeiro. Misturar a flexão só depois
				# de o pé perder carga, sem puxar o joelho no arranque.
				bend *= smoothstep(0.03,0.22,float(cue.p))
				var thigh := Vector2(j.hip).direction_to(knee)
				var shin_axis := knee.direction_to(ankle)
				var goal := Vector2(r.dir,-0.39 if straight_kick else -0.18-0.51*round_arc).normalized()
				var line := Vector2(-0.285*r.dir,1.0).normalized()
				knee = j.hip + thigh.slerp(goal,bend)*r.thigh_length*u
				var next := knee + shin_axis.slerp(line,bend+0.12*round_arc)*r.shin_length*u
				j[ld+"_toe"] += next-ankle
				j[ld+"_kn"] = knee
				j[ld+"_an"] = next
				ankle = next
			var shin := (ankle - Vector2(j[ld + "_kn"])).normalized()
			var instep := Vector2.UP if straight_kick else shin
			var axis := (Vector2(j[ld + "_toe"]) - ankle).normalized().lerp(instep, drive * 0.89)
			j[ld + "_toe"] = ankle + axis.normalized() * 0.55 * u
		var sd := side + "a"
		var shoulder: Vector2 = j[sd + "_sh"]
		var wrist: Vector2 = j[sd + "_wr"]
		var striking := side == strike_side and part in ["a", "e"]
		if striking and part == "e":
			var elbow: Vector2 = j[sd + "_el"]
			elbow = shoulder + shoulder.direction_to(elbow) * r.upper_arm * r.reach_k * u
			j[sd + "_el"] = elbow
			j[sd + "_wr"] = elbow + elbow.direction_to(wrist) * r.forearm * r.reach_k * u
			continue
		if striking:
			shoulder += Vector2(0.087 * r.dir, -0.097) * drive * u
			wrist.x += r.dir * 0.17 * answer * u
			wrist.x -= r.dir * (0.11 * windup + 0.17 * recoil) * u
			var arc := 0.60 if rising else (-0.19 if hammer else 0.04)
			wrist.y += arc * (windup + 0.53 * return_arc) * u
			if guide > 0.0 or recover > 0.0:
				var home: Vector2 = j.head + Vector2(r.dir*0.445,0.158)*u
				if guide > 0.0:
					var line := Vector2(r.dir,-0.375 if zone=="head" else 0.189)
					var start := home + Vector2(r.dir*0.615 if lead else 0.0,0.0)*u
					var full := (r.upper_arm+r.forearm)*r.reach_k*u
					wrist = wrist.lerp(start.lerp(shoulder+line.normalized()*full,extend),guide)
				wrist = wrist.lerp(home,recover)
			if hook and not landed and not blocked and defense in ["roll","duck","esquiva","slip"]:
				var miss := Vector2(shoulder.x+r.dir*u*1.61,float(j.head.y)-0.421*u)
				wrist = wrist.lerp(miss,smoothstep(0.09,0.89,drive))
			if setup_arc > 0.0:
				var gather_at: Vector2 = j.head + Vector2(1.52*r.dir,0.079 if zone=="head" else 0.61)*u
				if rising:
					gather_at = shoulder + Vector2(0.68*r.dir,1.24)*u
				elif hammer:
					gather_at = j.head + Vector2(1.23*r.dir,-0.61)*u
				elif hook:
					gather_at = j.head + Vector2(1.24*r.dir,0.147 if zone=="head" else 0.98)*u
				wrist = wrist.lerp(gather_at,setup_arc*(0.37 if lead and not hook else (0.78 if rising else 0.62)))
			if wind_line.w > 0.0:
				var line: Vector2 = j.head + Vector2(wind_line.x*r.dir,-wind_line.y)*u
				wrist = wrist.lerp(line,wind_line.w)
			if to_guard > 0.0:
				var back: Vector2 = j.head + Vector2((0.705 if lead else 0.49)*r.dir,0.183)*u
				wrist = wrist.lerp(back,to_guard*0.655)
		elif cover > 0.0:
			var front := side == r.lead()
			var shelf: Vector2 = j.head + Vector2((0.78 if front else 0.44) * r.dir, 0.26) * u
			if block > 0.0:
				shelf.y += (-0.16 if zone == "head" else 0.36) * block * u
			wrist += (shelf - wrist).limit_length(0.56 * u) * cover * 0.65
			if front:
				wrist += Vector2(guard_shift.x*r.dir,guard_shift.y)*u
		if not striking and punch_guard > 0.0:
			var cheek: Vector2 = j.head+Vector2((0.484 if side==r.lead() else 0.373)*r.dir,0.142)*u
			wrist = wrist.lerp(cheek,minf(brace,punch_guard))
		if counterweight > 0.0:
			if side==strike_side:
				var sweep := shoulder+Vector2((-1.187+0.486*round_arc)*r.dir,1.667)*u
				wrist = wrist.lerp(sweep,counterweight*0.914)
			else:
				wrist = wrist.lerp(j.head+Vector2(0.521*r.dir,0.147)*u,counterweight)
		if evade_cover > 0.0:
			var slot := evade_front if side==r.lead() else evade_rear
			wrist = wrist.lerp(j.head+Vector2(slot.x*r.dir,slot.y)*u,evade_cover)
		var shield_hand := catch_front if side==r.lead() else catch_rear
		if shield_hand.w > 0.0:
			wrist = wrist.lerp(j.head+Vector2(shield_hand.x*r.dir,shield_hand.y)*u,shield_hand.w)
			if side == r.lead():
				wrist += Vector2(guard_shift.x*r.dir,guard_shift.y)*u*shield_hand.w
		if not anticipate.is_zero_approx():
			var target := _shield(side == r.lead())
			wrist = wrist.lerp(j.head + Vector2(r.dir*target.x,target.y)*u, target.z)
		# A dobradiça do braço aponta para baixo no direto e para
		# trás em guarda alta. Usa o mesmo limite da malha espacial.
		var ray := wrist - shoulder
		var pole := Vector3(-ray.y, ray.x, 0.0) * r.dir
		var origin := Vector3(shoulder.x, shoulder.y, 0.0)
		var end := Vector3(wrist.x, wrist.y, 0.0)
		var chain := solve(origin, origin, end, pole, r.upper_arm * r.reach_k * u, r.forearm * r.reach_k * u, 0.258, 1.0)
		j[sd + "_sh"] = shoulder
		j[sd + "_el"] = Vector2(chain[0].x, chain[0].y)
		j[sd + "_wr"] = Vector2(chain[1].x, chain[1].y)
	if envelope < 1.0:
		for part_name: String in ["na_el","na_wr","na_sh","fa_el","fa_wr","fa_sh","nl_kn","fl_kn","nl_toe","fl_toe"]:
			j[part_name] = Vector2(original[part_name]).lerp(j[part_name], envelope)
	return j


## A canela sobe na frente da coxa. Na vista espacial o joelho abre
## para o lado da perna levantada e a ponta fica voltada para a lona.
func shield(r: Rig2D, hip: Vector3, side: String, flat: bool) -> Array:
	var outside := 0.0 if flat else (0.40 if side=="n" else -0.40)
	# Coxa na horizontal, canela de frente para o chute e a ponta do pé puxada para cima, longe da lona.
	var knee := hip + Vector3(0.89*r.dir,0.09,outside*1.3).normalized()*r.thigh_length*u
	var ankle := knee + Vector3(-0.21*r.dir,-0.95,-0.20*outside).normalized()*r.shin_length*u
	return [knee,ankle,ankle+Vector3(0.86*r.dir,-0.42,0.30*outside).normalized()*0.55*u]
