extends RefCounted
## Inércia do golpe na profundidade da luta 3D. A pose da transmissão é lateral e já recua o queixo e
## dobra o tronco; aqui entra o que só existe em volume: a cabeça que gira para longe do gancho, o
## queixo que sobe no uppercut, o tronco que torce e o corpo que sai da linha. Cada parte é uma mola
## com massa, chutada no instante do contato, então combinações somam e o corpo cansado volta devagar.
## Só mexe na malha mostrada, nunca na pose nem no resultado da luta.

const HEAD := 15.5 ## rad/s
const TRUNK := 9.5
const STEP := 6.2

## Cada mola: deslocamento em xyz. Cabeça e tronco em radianos (giro, queda lateral, queixo).
var head := [Vector3.ZERO, Vector3.ZERO]
var trunk := [Vector3.ZERO, Vector3.ZERO]
## Saída lateral do corpo todo, em alturas de cabeça.
var drift := [0.0, 0.0]
## O corpo que cede e demora a se recompor: inclinação do tronco em torno do quadril (radianos, positivo para a
## frente), bacia que recua e bacia que afunda (alturas de cabeça). A pancada estala em décimos, o peso leva meio segundo.
var slump := [Vector3.ZERO, Vector3.ZERO]
const SLUMP := 5.4
var _sv := [Vector3.ZERO, Vector3.ZERO]
var _hv := [Vector3.ZERO, Vector3.ZERO]
var _tv := [Vector3.ZERO, Vector3.ZERO]
var _dv := [0.0, 0.0]
var _p := 0.0
var _key := ""
## Propagação pelo pescoço, tórax e base. Cada entrada guarda os impulsos
## [atraso, lado, cabeça, tórax, deslocamento lateral] no tempo do lance.
var _late: Array = []


func clear() -> void:
	_late.clear()
	for i in 2:
		head[i] = Vector3.ZERO
		trunk[i] = Vector3.ZERO
		drift[i] = 0.0
		slump[i] = Vector3.ZERO
		_sv[i] = Vector3.ZERO
		_hv[i] = Vector3.ZERO
		_tv[i] = Vector3.ZERO
		_dv[i] = 0.0
	_p = 0.0
	_key = ""


## `cue` é a fase do lance mostrada agora (ao vivo ou na reprise).
func step(rigs: Array, cue: Dictionary, delta: float, slow: bool) -> void:
	var dt := delta
	if cue.get("type", "") == "golpe":
		var p := float(cue.p)
		var at := float(cue.at)
		var key := "%d%s%s" % [int(cue.side), cue.k, cue.zone]
		if key != _key or p < _p - 0.02:
			# O primeiro quadro visível às vezes coincide com o contato.
			# Uma entrada tardia no meio da retirada nunca repete o golpe.
			_p = 0.0 if p <= at else p
			_key = key
		if slow:
			# Na câmera lenta a mola anda no tempo do lance, não no do relógio.
			dt = clampf((p - _p) * float(cue.get("seconds", 0.42)), 0.0, delta)
		if _p < at and p >= at:
			# A mão pode chegar no final de um quadro. Conservar a cabeça
			# no ponto de contato até o instante em que recebe o impulso.
			var before := dt * clampf((at - _p) / (p - _p), 0.0, 1.0)
			_advance(rigs, before)
			dt -= before
			strike(rigs, cue)
		_p = p
	else:
		_key = ""
	_advance(rigs, dt)


func _advance(rigs: Array, dt: float) -> void:
	while dt > 0.000001:
		var h := dt
		for wave: Array in _late:
			h = minf(h, wave[0])
		for i in 2:
			_relax(i, rigs[i], h)
		dt -= h
		for n in range(_late.size() - 1, -1, -1):
			var wave: Array = _late[n]
			wave[0] -= h
			if wave[0] <= 0.000001:
				var i := int(wave[1])
				_hv[i] += wave[2]
				_tv[i] += wave[3]
				_dv[i] += wave[4]
				if wave.size() > 5:
					_sv[i] += wave[5]
				_late.remove_at(n)


## Reprise: o tranco que foi ao ar, lido da gravação da luta.
func play(tape: Array) -> void:
	for i in 2:
		head[i] = tape[i][1]
		trunk[i] = tape[i][2]
		drift[i] = tape[i][3]
		slump[i] = tape[i][6] if (tape[i] as Array).size() > 6 else Vector3.ZERO


func strike(rigs: Array, cue: Dictionary) -> void:
	var a := int(cue.side)
	if a < 0 or a > 1:
		return
	var foe: Rig2D = rigs[a]
	var r: Rig2D = rigs[1 - a]
	var landed := bool(cue.get("hit", false))
	var blocked := not landed and String(cue.get("defense", "")) in ["block", "cover", "guard", "check", "shell", "parry"]
	if not landed and not blocked:
		return
	var k := String(cue.k)
	var code := String(cue.get("code", ""))
	var limb := foe.lead() if code.begins_with("L") else foe.rear()
	# De que lado da câmera o golpe vem: o membro próximo ataca de z positivo.
	var from := 1.0 if limb == "n" else -1.0
	# A amplitude acompanha a energia transferida. Um toque leve não
	# tem o piso de 45% que fazia o queixo saltar até em golpes de medida.
	var transfer := clampf(float(cue.get("impulse",.49)),0.,1.35)
	if transfer <= .0:
		return
	var power := sqrt(transfer) * 1.11 * lerpf(.77,1.13,clampf(float(cue.get("quality",.65)),0.,1.))
	var arrival: Vector3 = cue.get("arrival",Vector3(0.,0.,r.support_factor()))
	var rise := clampf(arrival.x,-1.,1.)
	var lever := clampf(arrival.y*1.92,-1.,1.)
	var unstable := clampf(.72*(1.-arrival.z) + .55*float(cue.get("imbalance",.16)),0.,1.)
	var brace := lerpf(.89,1.19,unstable)
	var glance := String(cue.get("impact_kind","")) == "glance"
	if k.begins_with("jab"):
		power *= 0.62
	if glance:
		power *= .51
	elif cue.get("impact_kind","") == "damped":
		power *= .73
	if blocked:
		power *= 0.14 if cue.defense == "parry" else 0.32
	# Quem bate sente o mesmo tranco de antes: o ganho abaixo é só de quem recebe.
	var felt := power * (1.0 + 0.25 * r.winded) / clampf(r.inertia, 0.84, 1.22)
	if not blocked and not glance and String(cue.zone) == "head":
		# Golpe limpo e forte no rosto se lê de longe: a cabeça leva mais do tranco que no toque.
		power *= lerpf(1.0, 1.20, smoothstep(.45, 1.0, power))
	power *= (1.0 + 0.25 * r.winded) / clampf(r.inertia, 0.84, 1.22)
	var kick := k.begins_with("chute")
	var round_path := k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("cotovelada") or k.begins_with("backfist") or (kick and not FightStage2D._straight_kick(k))
	var over := k.begins_with("overhand")
	var rising := k.begins_with("uppercut") or k == "jab_ascendente" or k.begins_with("joelhada")
	var propagation := clampf(r.inertia, 0.86, 1.18)
	var drift_gain := brace * (.63 if glance else 1.)
	# O reflexo de estabilização do olhar chega depois da pancada.
	# Na perda de base a cabeça gira primeiro e o ombro carrega o
	# peso por mais tempo. No clinch essa rotação livre não existe.
	var free: bool = cue.get("pos","solto") == "solto" and not r.boxing
	var effort := smoothstep(.24,1.11,power)*(1.-.46*r.winded) if free else 0.0
	var lag := (.108+.052*r.winded+.029*unstable)*propagation
	match String(cue.zone):
		"head":
			var side := 1.0 if round_path else (0.75 if over else 0.30)
			var chin := -0.30 if round_path else (0.55 if over else -0.62)
			if rising:
				side = 0.22
				chin = -1.0
			if kick and round_path:
				power *= 1.18
			# Um golpe na mandíbula tem mais alavanca de extensão. Um
			# raspão gira mais do que empurra. A força entra ao longo
			# do contato, antes de chegar ao tórax e à base.
			chin = clampf(chin - .19*rise + .23*lever,-1.14,.86)
			if glance:
				side = maxf(.56,side)
				chin *= .52
			var neck := Vector3(from*r.dir*side*.95,from*side*.62,chin*.62)*power*HEAD*1.45
			_hv[1-a] += neck*.71
			_late.append([.011*propagation,1-a,neck*.29,Vector3.ZERO,0.])
			# O tronco acompanha a cabeça: vai para trás no direto e no uppercut, dobra no overhand.
			var turn := Vector3(from * r.dir * side * 0.34, from * side * 0.13, chin * 0.24) * power * TRUNK * 1.4
			_late.append([0.022*propagation, 1-a, Vector3.ZERO, turn*brace, 0.0])
			_late.append([0.049*propagation, 1-a, Vector3.ZERO, Vector3.ZERO, -from*side*power*0.30*STEP*drift_gain])
			if effort > 0.0:
				var look := Vector3(-from*r.dir*side*.28,-from*side*.16,-chin*.24)*HEAD*1.42*effort
				_late.append([lag,1-a,look,Vector3.ZERO,0.0])
				_late.append([lag+.068,1-a,Vector3.ZERO,-turn*.51*effort,from*side*.153*STEP*effort])
		"body":
			# O tronco fecha sobre o lado atingido e a cabeça vem junto, atrasada.
			# O golpe no centro comprime e recua. A costela gira. A pose
			# já flexiona a coluna, e ROCK também inclina o eixo inteiro.
			# Somar os três ângulos completos lançava o rosto no adversário.
			var arc := 1.0 if round_path else (0.48 if rising else 0.0)
			var fold := clampf(.25 - .087*lever + .061*rise,.09,.38)
			var pitch := fold * lerpf(0.31,0.48,arc) if free else fold
			var yaw := lerpf(0.147,0.327,arc) if free else 0.26
			var bend := Vector3(from*r.dir*yaw,-from*(.24 if round_path else .06),pitch)*power*TRUNK*1.4*brace
			_tv[1-a] += bend*.62
			_late.append([.016*propagation,1-a,Vector3.ZERO,bend*.38,0.])
			var nod := Vector3(0.0, -from*.14, pitch+.04) * power * HEAD * 1.2
			var step := -from * power * (0.30 if kick else 0.16) * STEP * drift_gain
			_late.append([0.026*propagation, 1-a, nod, Vector3.ZERO, step])
			if effort > 0.0:
				_late.append([lag,1-a,-nod*.72*effort,bend*.33*effort,0.0])
				_late.append([lag+.122,1-a,Vector3.ZERO,-bend*.49*effort,-step*.47*effort])
		_:
			# O pé cede primeiro. A perda de apoio na panturrilha demora
			# mais para chegar ao tórax do que a pancada na coxa.
			var calf := k.contains("panturrilha")
			var lean := Vector3(-from*r.dir*0.12, from*0.13, 0.10)*power*TRUNK*1.3
			_late.append([(0.053 if calf else 0.031)*propagation, 1-a, Vector3.ZERO, lean, 0.0])
			_dv[1 - a] -= from*power*0.22*STEP*(1.0 + 0.34*r.sting)*drift_gain
			if effort > 0.0:
				var check := Vector3(from*r.dir*.096,-from*.163,-.13)*HEAD*effort
				_late.append([lag,1-a,check,lean*.64*unstable,0.0])
				_late.append([lag+.077,1-a,Vector3.ZERO,-lean*.81*effort,from*.116*STEP*effort])
	if free:
		# Bater na cabeça joga o tronco para trás sobre a bacia; no corpo ele fecha para a frente e a bacia foge.
		var weight := smoothstep(.28, 1.25, power)
		var give := Vector3.ZERO
		match String(cue.zone):
			"head":
				give = Vector3(-.13, .09, .15) if not rising else Vector3(-.17, .05, .10)
			"body":
				give = Vector3(.24, .25, .20)
			_:
				give = Vector3(.09, .06, .12)
		# Crista de uma mola quase crítica: velocidade / (e * frequência).
		_late.append([.030*propagation, 1-a, Vector3.ZERO, Vector3.ZERO, 0.0, give*weight*brace*SLUMP*2.55])
	# Quem bate também sente a parada: o ombro segura o tranco.
	var recoil := clampf(.55 + 3.*float(cue.get("recoil",.15)),.55,2.)
	_tv[a] += Vector3(from * foe.dir * 0.05, 0.0, 0.03) * felt * TRUNK * recoil
	if free and blocked:
		var rebound := Vector3(-from*foe.dir*.18,from*.062,-.116)*TRUNK*recoil*power
		_late.append([.036*propagation,a,Vector3.ZERO,rebound,0.0])


func _relax(i: int, r: Rig2D, dt: float) -> void:
	var tired := clampf(r.winded + (0.5 if r.wince > 0.5 else 0.0), 0.0, 1.0)
	# Deslocamento e velocidade exatos para o intervalo restante entre
	# dois impulsos, inclusive quando caem no mesmo quadro de 30 Hz.
	var neck := HEAD*sqrt(lerpf(1.0, 0.72, tired))
	for axis in 3:
		var h := FightStage2D._damped(head[i][axis], _hv[i][axis], neck, 0.52*HEAD/neck, dt)
		head[i][axis] = h.x
		_hv[i][axis] = h.y
		var t := FightStage2D._damped(trunk[i][axis], _tv[i][axis], TRUNK, 0.62, dt)
		trunk[i][axis] = t.x
		_tv[i][axis] = t.y
		var s := FightStage2D._damped(slump[i][axis], _sv[i][axis], SLUMP*lerpf(1.0, 0.78, tired), 0.92, dt)
		slump[i][axis] = s.x
		_sv[i][axis] = s.y
	slump[i] = (slump[i] as Vector3).clamp(Vector3(-.26, -.05, -.03), Vector3(.40, .42, .34))
	var foot := FightStage2D._damped(drift[i], _dv[i], STEP*(0.78 - 0.14*r.sting), 1.0, dt)
	drift[i] = foot.x
	_dv[i] = foot.y
	head[i] = (head[i] as Vector3).clamp(Vector3(-1.05, -0.62, -0.75), Vector3(1.05, 0.62, 0.55))
	trunk[i] = (trunk[i] as Vector3).clamp(Vector3(-0.5, -0.34, -0.2), Vector3(0.5, 0.34, 0.34))
	drift[i] = clampf(drift[i], -0.55, 0.55)
