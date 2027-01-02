extends RefCounted
const Acting := preload("res://scripts/ui/fight2d/fight_acting.gd")
## Gesto de luta para a câmera lateral. Distâncias na escala da própria
## cabeça, rotações em radianos e tempos na fase do lance. Não há relógio
## extra, acumuladores entre quadros ou alteração da pose física.
var shift := Vector2.ZERO
var tilt := 0.0
var chin := 0.0
var front := Vector2.ZERO
var rear := Vector2.ZERO
var shoulder := Vector2.ZERO
var chamber := 0.0
var transfer := 0.0
var shell := 0.0
var expression := Vector4.ZERO
## Gesto de atuação (`fight_acting.gd`): onde cada mão vai em volta da cabeça e o quanto, e a cabeça em si
## (giro, tombo e aceno, em radianos).
var hand_front := Vector4.ZERO
var hand_rear := Vector4.ZERO
var crown := Vector3.ZERO
## Quanto a base já vem da gravação (câmera 3D), que tem a altura e o balanço dela: o agachado da escola não entra duas vezes.
var settled := 0.0


static func _pulse(p: float, start: float, full: float, end: float) -> float:
	return smoothstep(start,full,p)*(1.0-smoothstep(full,end,p))


## O pé que acaba de chegar recebe o peso antes do tronco voltar.
## A ponta do pé oposto pivota. Não avançar a sola já no chão.
func sample(r: Rig2D, foe: Rig2D, cue: Dictionary, i: int, cycle: float, read: Vector4, room: float) -> void:
	var school := r.family()
	var near := read.z
	var fatigue := read.w
	var action := String(cue.get("type",""))
	var actor := i == int(cue.side)
	var p := float(cue.p)
	var primary := r.lead()+"l"
	var back := r.rear()+"l"
	var step := clampf((float(r.feet_up[back])-float(r.feet_up[primary]))*3.4,-1.0,1.0)
	var load := clampf(1.0-0.52*fatigue-0.31*r.leg_dmg,0.39,1.0)
	var beat := sin(cycle+0.31)*load
	var rock := sin(cycle*0.5-0.67)*load
	var relaxed := (1.0-near)*load
	if cue.has("balance_a"):
		# Em movimento, o compasso dos apoios substitui o balanço
		# da guarda. A mão de trás não balança junto da dianteira.
		var stride: Vector4 = cue.balance_a if i==0 else cue.balance_b
		var effort := smoothstep(0.05,0.83,stride.length())
		beat = lerpf(beat,0.47*stride.z,effort)
		rock = lerpf(rock,0.33*stride.x-0.24*stride.y,effort)
		step = stride.z
	var drift := 0.52 if r.guard.begins_with("mma_") else 1.0
	var high := 1.0
	var wrestler := school in ["wrestler","bjj","sambo","judo","sumo","greco"]
	match school:
		"boxe":
			# Pêndulo curto e queixo ao lado do ombro, cotovelos juntos.
			var dip := maxf(0.0,rock)*near
			shift = Vector2(0.061*rock,0.045*beat+0.073*dip)
			tilt = 0.067*rock+0.042*dip
			chin = 0.056 + 0.042*dip
			front = Vector2(-0.08+0.102*rock,-0.052+0.042*beat)
			rear = Vector2(-0.128,-0.095)
			shell = 0.098*near
		"kick","dutch","kyokushin":
			# Mede a distância com o ombro, transfere peso para chutar.
			shift = Vector2(0.098*rock,0.028*beat)
			tilt = -0.034*beat
			front = Vector2(0.156*relaxed+0.102*beat,-0.045)
			rear = Vector2(-0.114,-0.039)
			shell = 0.19*near if school=="dutch" else 0.074*near
		"thai":
			# Base alta, mão de encontro aberta e peso na perna de trás.
			shift = Vector2(-0.123+0.034*rock,0.008*beat)
			tilt = -0.044
			front = Vector2(0.242+0.146*beat,-0.115)
			rear = Vector2(-0.08,-0.122)
			transfer = -0.26+0.104*beat
		"karate","tkd","capoeira":
			# A distância de entrada vem da troca de apoio, sem patinar.
			shift = Vector2(0.176*rock,0.058*beat)
			tilt = 0.038*rock
			front = Vector2(0.261+0.189*rock,0.145*relaxed)
			rear = Vector2(-0.144,0.132*relaxed)
			transfer = 0.271*rock
		_:
			if wrestler:
				shift = Vector2(0.054+0.08*rock,0.137+0.051*beat)
				tilt = 0.087+0.027*rock
				front = Vector2(0.25,0.243*relaxed)
				rear = Vector2(0.107,0.191*relaxed)
				high = 0.74
	shift += Vector2(0.081*step,0.061*absf(step))
	shift.y *= 1.0-settled
	tilt *= 1.0-0.8*settled
	transfer += 0.28*step
	if action == "finta":
		if actor and cue.get("measure",false):
			var press := smoothstep(0.0,0.31,p)*(1.0-smoothstep(0.56,0.9,p))*load
			var recoil := _pulse(p,0.57,0.79,1.0)
			shoulder += Vector2(0.142,-0.109)*press
			shift += Vector2(0.089*press-0.128*recoil,0.058*recoil)
			chin += 0.061*press
			transfer += 0.293*press-0.316*recoil
			rear += Vector2(-0.107,-0.09)*press
		elif actor:
			_feint(school,p,wrestler,load)
		else:
			_read_feint(r,foe,cue,p,near)
	elif action == "golpe":
		_react(cue,actor,p,high)
	elif cue.has("read_a"):
		_regroup(school, cue.read_a if i == 0 else cue.read_b, wrestler, step, rock)
	var strength := drift*room
	shift *= strength
	tilt *= strength
	chin *= strength
	front *= strength
	rear *= strength
	shoulder *= strength
	shell *= strength
	chamber *= strength
	transfer *= strength
	if cue.has("balance_a"):
		var stride: Vector4 = cue.balance_a if i==0 else cue.balance_b
		var follow: Vector4 = cue.follow_a if i==0 else cue.follow_b
		_follow_step(stride,follow,room*load,near,wrestler)
	if cue.has("read_a"):
		_spare(r, cycle, near, step, room)
	if not actor and action == "golpe" and not cue.hit and cue.zone == "head":
		_evade(school,cue,p,wrestler)
	if cue.has("acts") and action in ["","move","estudo","pausa"]:
		_act_out(Acting.pose(cue.acts[i]), room)
	expression.x = clampf(expression.x+0.23*near+0.08*absf(rock),0.0,1.0)
	expression.z = maxf(expression.z,(0.054+0.39*fatigue)*(0.5+0.5*sin(cycle*0.48)))


## O sentimento entra por cima do estilo: quem se protege de verdade larga o balanço da escola.
func _act_out(o: Acting.Pose, room: float) -> void:
	var busy := clampf(maxf(o.front.w,o.rear.w),0.0,1.0)*room
	front *= 1.0-busy
	rear *= 1.0-busy
	shoulder *= 1.0-0.7*busy
	hand_front = o.front*Vector4(1.0,1.0,1.0,room)
	hand_rear = o.rear*Vector4(1.0,1.0,1.0,room)
	# O tronco e a cabeça contam o gesto; a bacia quase não sai de cima dos pés.
	shift += o.shift*Vector2(0.4,0.85)*room
	tilt += o.tilt*room
	chin += o.chin*room
	shell = clampf(shell+o.shell*room*(1.0-busy),0.0,0.88)
	chamber = maxf(chamber,o.lift*room)
	crown = Vector3(o.shake,o.roll,o.nod)*room
	expression.x = maxf(expression.x,o.strain*room)
	expression.z = maxf(expression.z,o.gasp*room)
	expression.w = maxf(expression.w,o.ache*0.62*room)


## O lado que apoia começa a girar antes da clavícula. A luva da
## frente mede espaço no avanço e fecha no recuo. Na freada o quadril
## cede primeiro, depois o cotovelo, sem baixar a guarda de trás.
func _follow_step(base: Vector4, upper: Vector4, weight: float, near: float, wrestler: bool) -> void:
	var lag := (base-upper)*weight
	var press := upper.x*weight
	var curve := upper.y*weight
	var roll := upper.z*weight
	var stop := upper.w*weight
	var away := maxf(0.0,-press)
	var step_in := maxf(0.0,press)*(1.0-near)
	var reach := 0.31*step_in - 0.18*away - 0.20*stop
	var lower := 0.11 if wrestler else -0.09
	shift += Vector2(0.118*base.z+0.035*base.x,(0.094*base.w+0.039*absf(base.y))*(1.0-settled))*weight
	transfer += (0.29*base.z-0.13*base.y)*weight
	tilt += 0.047*press - 0.069*lag.z - 0.041*curve + 0.029*stop
	chin += 0.054*away + 0.04*stop
	shoulder += Vector2(0.115*roll+0.073*step_in,-0.065*roll-0.105*away+0.05*stop)
	front += Vector2(reach-0.161*lag.x+0.137*curve,lower*step_in-0.16*away-0.107*curve-0.21*lag.w)
	rear += Vector2(-0.12*step_in-0.062*curve,-0.086*absf(press)+0.074*roll-0.072*stop)
	# Entrada rápida em dois apoios. A perna de trás dispara,
	# a da frente recebe o peso e só então o tronco freia.
	var rush := smoothstep(0.42, 0.94, base.x) * (1.0 - near) * weight
	var catch := maxf(0.0, -lag.x) * weight
	var load := maxf(0.0, -base.z) * rush
	shift += Vector2(0.096*rush - 0.12*catch, 0.145*load + 0.09*catch)
	tilt += (0.086 if wrestler else 0.052)*rush - 0.084*catch
	transfer += 0.26*load - 0.19*catch
	shoulder += Vector2(-0.074*load, 0.086*load)
	front += Vector2(0.17*load - 0.09*catch, -0.11*rush)
	rear += Vector2(-0.08*rush, -0.16*load - 0.10*catch)
	shell = clampf(shell + 0.22*away + 0.12*stop,0.0,0.88)


## A marca pode durar o round inteiro mesmo depois de o susto passar.
## Evitar somar três deslocamentos completos num atleta muito castigado.
func _spare(r: Rig2D, cycle: float, near: float, step: float, room: float) -> void:
	var orbit := maxf(r.swelling, maxf(r.face_marks.x, r.face_marks.y))
	var temple := smoothstep(0.06, 0.68, orbit)*(0.46 + 0.54*near)
	var air := smoothstep(0.08, 0.83, maxf(r.winded, r.body_dmg*0.82))
	var leg := smoothstep(0.10, 0.76, maxf(r.sting, r.leg_dmg))
	if temple + air + leg <= 0.001:
		return
	# Depois de sentir a perna, testar a carga quando o pé de trás
	# está no chão. Na panturrilha a retirada de peso começa antes.
	var calf := clampf(r.calf_dmg / maxf(0.01, r.calf_dmg + r.thigh_dmg), 0.0, 1.0)
	var support := 1.0 - smoothstep(0.02, 0.16, float(r.feet_up[r.rear()+"l"]))
	var unload := leg*(0.61 + 0.39*support)*(0.86 + 0.14*sin(cycle*0.71 - 0.77*calf))
	var exhale := 0.5 + 0.5*sin(cycle*0.61 + 0.51)
	var brace := air*(0.58 + 0.42*exhale)
	var freedom := room / maxf(1.0, 0.59*(temple + brace + unload))
	# A mão de trás cobre a órbita. É o cotovelo dianteiro que desce
	# para a costela quando o rival continua na distância de ataque.
	rear += Vector2(-0.154*temple, -0.216*temple + 0.043*brace)*freedom
	front += Vector2(-0.216*brace - 0.105*temple, 0.319*brace - 0.086*temple)*freedom
	shoulder += Vector2(0.047*temple, 0.128*brace - 0.076*temple)*freedom
	chin += 0.061*temple*freedom
	shell = minf(0.88, shell + 0.19*temple*freedom)
	var shorten := maxf(0.0, step)*0.085
	shift += Vector2(-(0.122 + 0.068*calf + shorten)*unload, 0.088*brace+0.072*unload*(1.0-calf))*freedom
	transfer -= unload*0.379*freedom
	tilt += (0.071*brace+0.026*unload)*freedom
	expression.x += 0.17*temple
	expression.z = maxf(expression.z, 0.43*brace)


## Carrega a perna de apoio e recupera a guarda entre as trocas.
## A mesma leitura alimenta as duas câmeras, inclusive na reprise.
func _regroup(school: String, notice: Vector4, wrestler: bool, step: float, rock: float) -> void:
	var pressure := notice.x
	var high := notice.y
	var body := notice.z
	var leg := notice.w
	# Ao tomar um golpe, recolhe a mão que media a distância. O ombro
	# defende o queixo e o cotovelo volta à linha da costela.
	var caution := maxf(high,body)
	front *= 1.0 - caution
	front += Vector2(-0.32*high-0.22*body,-0.23*high+0.24*body)
	rear += Vector2(-0.18*caution,-0.19*high+0.113*body)
	shoulder += Vector2(0.081*caution,-0.177*high+0.145*body)
	shell += 0.63*high+0.22*body
	chin += 0.111*high
	tilt += 0.134*body-0.063*high
	shift += Vector2(-0.084*high-0.167*leg,0.146*body+0.052*high)
	transfer -= 0.37*leg
	expression.x += 0.41*pressure+0.38*caution
	# Perna sentida encurta a passada. O atleta não precisa levantar
	# a canela como se estivesse bloqueando um novo golpe.
	var read := pressure*(1.0-0.77*caution)*(1.0-0.43*leg)
	if wrestler:
		# Muda a altura da base, sem iniciar uma queda.
		shift += Vector2(-0.119,0.197)*read
		tilt += 0.119*read
		front += Vector2(0.12,0.274)*read
		rear += Vector2(0.092,0.137)*read
	elif school in ["karate","tkd","capoeira"]:
		shift.x -= 0.153*read
		transfer -= 0.37*read
		tilt -= 0.094*read
		front += Vector2(-0.217,-0.222)*read
	elif school in ["thai","kick"]:
		transfer -= 0.28*read
		shift.x -= 0.104*read
		front += Vector2(0.131,-0.195)*read
		rear += Vector2(-0.109,-0.164)*read
	else:
		# A mudança de apoio guia o pêndulo curto do boxeador.
		var roll := clampf(0.79*step+0.46*rock,-1.0,1.0)*read
		shift.y += 0.114*read+0.086*absf(roll)
		tilt += 0.093*roll
		shoulder += Vector2(0.102,-0.185)*read
		shell += (0.43 if school=="dutch" else 0.28)*read
		transfer += 0.335*roll


func _feint(school: String, p: float, wrestler: bool, load: float) -> void:
	var plant := _pulse(p,0.0,0.188,0.422)*load
	var show := _pulse(p,0.087,0.369,0.681)*load
	var reset := _pulse(p,0.351,0.656,1.0)*load
	var sink := _pulse(p,0.065,0.441,0.865)*load
	shift.y += 0.077*plant+0.079*reset
	transfer += 0.27*plant-0.174*reset
	expression.x = 0.398*show
	match school:
		"boxe":
			# O ombro ameaça um jab, o peso volta sob o queixo.
			shoulder += Vector2(0.122,-0.128)*show
			front += Vector2(0.637*show-0.289*reset,-0.148*show)
			tilt += 0.118*plant-0.065*reset
			shift += Vector2(0.126*show-0.153*reset,0.193*reset)
			shell += 0.443*reset
		"kick","dutch","kyokushin":
			# Toque duplo, falso início de chute e recolhimento.
			front += Vector2(0.271*plant+0.064*reset,0.21*show)
			rear.y -= 0.128*show
			shift.x -= 0.129*show
			tilt -= 0.094*show
			chamber = 0.68*_pulse(p,0.16,0.411,0.706)*load
		"thai":
			chamber = _pulse(p,0.095,0.396,0.796)*load
			shift.x -= 0.203*sink
			tilt -= 0.106*show
			front += Vector2(0.18,0.091)*show
			transfer -= 0.46*show
		"karate","tkd","capoeira":
			# Arranca e freia em tempos diferentes, deixando a mão
			# medir o espaço durante a retirada da cabeça.
			shift.x += 0.217*show-0.263*reset
			front += Vector2(0.391*show-0.141*reset,0.075*show)
			shoulder += Vector2(0.075,-0.064)*show
			tilt += 0.081*show-0.083*reset
			transfer += 0.393*show
		_:
			if wrestler:
				# Primeiro flexiona os joelhos. Só então as duas palmas
				# ameaçam a cintura e voltam à altura do adversário.
				shift += Vector2(0.189*show,0.453*sink)
				tilt += 0.166*sink
				front += Vector2(0.231,0.745)*sink
				rear += Vector2(0.281,0.554)*sink


func _read_feint(r: Rig2D, opponent: Rig2D, cue: Dictionary, p: float, near: float) -> void:
	# Ler o ombro e as pernas depois de a finta começar. Mesmo quem
	# não compra a ameaça mantém uma reação discreta no olhar.
	var alert := _pulse(p,0.151,0.399,0.744)
	expression.x = 0.47*alert
	if not cue.get("ok",false):
		return
	var lag := 0.067*clampf(r.winded+0.3*r.guard_load,0.0,1.0)
	var flinch := _pulse(p,0.21+lag,0.501+lag,0.912)*(0.79+0.21*near)
	match opponent.family():
		"wrestler","bjj","sambo","judo","greco","sumo":
			shift += Vector2(-0.271,0.205)*flinch
			tilt += 0.103*flinch
			front += Vector2(0.157,0.44)*flinch
			rear += Vector2(0.091,0.272)*flinch
		"thai","kick","dutch","kyokushin":
			shift += Vector2(-0.193,0.062)*flinch
			front.y += 0.197*flinch
			transfer -= 0.381*flinch
			shell += 0.236*flinch
		_:
			shift.x -= 0.159*flinch
			tilt -= 0.103*flinch
			shell += 0.648*flinch
			rear.y -= 0.095*flinch


## O desvio lateral visto de perfil precisa abrir espaço sob o braço.
## Começa nos joelhos e termina com a cabeça de volta ao eixo da base.
func _evade(school: String, cue: Dictionary, p: float, wrestler: bool) -> void:
	if cue.get("defense","") not in ["slip","roll","duck","esquiva"] or not String(cue.code).ends_with("a") or cue.has("heads"):
		return
	var at := float(cue.at)
	var sink := _pulse(p,maxf(0.0,at-0.269),at-0.027,minf(1.0,at+0.251))
	var pivot := _pulse(p,maxf(0.0,at-0.203),at+0.039,minf(1.0,at+0.286))
	var return_step := _pulse(p,at+0.033,at+0.183,minf(1.0,at+0.378))
	var roll := 0.12 if cue.defense != "slip" else 0.0
	shift.y += (0.263+roll)*sink
	transfer += 0.18*pivot-0.21*return_step
	chin += 0.065*pivot
	match school:
		"karate","tkd","capoeira":
			shift.x -= 0.29*sink
			tilt -= 0.128*pivot
			front += Vector2(0.194,0.128)*sink
		"thai","kick","dutch","kyokushin":
			shift.x -= 0.171*sink
			shell += 0.49*pivot
			shoulder.y -= 0.14*sink
		_:
			if wrestler:
				shift.y += 0.186*sink
				tilt += 0.123*pivot
				front += Vector2(0.19,0.421)*pivot
			else:
				tilt += 0.082*sink-0.093*return_step
				shift += Vector2(-0.181*sink+0.132*return_step,0.111*pivot)
				shell += 0.296*pivot


func _react(cue: Dictionary, actor: bool, p: float, high: float) -> void:
	var time := p-float(cue.at)
	var impulse := clampf(float(cue.get("impulse",0.51)),0.0,1.0)
	if actor:
		expression.x = 0.46*_pulse(time,-0.261,-0.045,0.177)
		expression.y = 0.687*_pulse(time,-0.157,0.005,0.196)
		expression.z = 0.541*_pulse(time,0.006,0.102,0.283)
		return
	var cover := _pulse(time,-0.248,-0.026,0.135)
	expression.x = 0.49*cover
	if cue.hit:
		expression.w = _pulse(time,0.0,0.057,0.185)*(0.56+0.44*impulse)
		expression.y = 0.773*expression.w
		expression.z = _pulse(time,0.051,0.183,0.409)*(0.293+0.555*impulse)
		var gather := _pulse(time,0.037,0.211,0.437)
		shell += 0.186*high*gather
		shift.y += 0.122*gather*impulse
	elif cue.get("defense","") in ["block","cover","parry","check"]:
		expression.y = 0.484*cover
		expression.w = 0.323*impulse*_pulse(time,0.0,0.057,0.202)
		expression.z = 0.218*_pulse(time,0.03,0.162,0.349)
