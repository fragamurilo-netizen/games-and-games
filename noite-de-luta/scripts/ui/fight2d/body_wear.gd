extends RefCounted
## O que a luta deixa no corpo do pescoço para baixo: a marca de cada golpe no
## ponto em que ele entrou e o sangue que desce do rosto, seca e mancha o calção.
## Só guarda o estado. O desenho fica no Rig2D, preso à anatomia que se mexe.

enum { TRUNK, THIGH, CALF, GUARD }
const LIMIT := 14
## Segundos até o vermelho do contato virar a cor funda do hematoma.
const SETTLE := 75.0

## X: zona, Y: altura na peça, Z: posição na largura, W: força (0 a 1).
var welts := PackedVector4Array()
var ages := PackedFloat32Array()
## Pescoço, peito, calção e respingos (0 a 1).
var blood := Vector4.ZERO
## Equimose já assentada por área. Se outro golpe entrar na mesma
## região, a contribuição vermelha nova se soma ao fundo arroxeado.
var mature := Vector4.ZERO
## Último contato de uma luva com sangue. XY é a posição na cabeça,
## Z a inclinação do golpe e W a massa residual. Não cria um corte.
var swipe := Vector4.ZERO
var swipe_age := 0.


func glove_print(at: Vector2, slope: float, amount: float) -> void:
	if amount <= .001:
		return
	var center := Vector2(clampf(at.x, .22, .74),clampf(at.y,-.54,.43))
	var old := Vector2(swipe.x,swipe.y)
	var buildup := swipe.w * (1. - smoothstep(.07,.27,old.distance_to(center)))
	swipe = Vector4(center.x,center.y,clampf(slope,-.94,.94),minf(1.,buildup + amount * 6.))
	swipe_age = 0.


func age_face(dt: float, marks: Vector4) -> void:
	if marks.x >= 0. and dt > 0.:
		mature = mature.lerp(marks, 1. - exp(-dt / 19.))



## Resíduo no tronco. X e Z descrevem a direção na seção elíptica da pele,
## Y é a altura relativa ao peito. O último componente guarda o volume.
const PRINT_LIMIT := 6
var prints := PackedVector4Array()
var print_ages := PackedFloat32Array()
## Deslocamento na pele em decímetros. XY registra a curva já aderida
## e ZW a cabeça líquida. No replay ambos pertencem ao quadro da luta.
var print_runs := PackedVector4Array()


func deposit(at: Vector3, amount: float, elapsed := 0.0) -> void:
	if amount < 0.001:
		return
	var direction := Vector2(at.x, at.z).normalized()
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	var p := Vector3(direction.x, clampf(at.y, -1.12, 1.03), direction.y)
	var slot := -1
	var least := INF
	for i in prints.size():
		var w := prints[i]
		var old := Vector3(w.x,w.y,w.z)
		if old.distance_squared_to(p) < .079:
			# Um segundo toque reumedece a borda sem deslocar a mancha inteira.
			p = old.lerp(p, .24 * amount / (amount + w.w))
			prints[i] = Vector4(p.x,p.y,p.z,minf(1.,w.w + amount * (1. - .55*w.w)))
			print_ages[i] = lerpf(print_ages[i],elapsed,minf(1.,amount*2./w.w))
			return
		var visible := w.w / (1. + print_ages[i] * .058)
		if visible < least:
			slot = i
			least = visible
	var mark := Vector4(p.x,p.y,p.z,minf(1.,amount))
	if prints.size() < PRINT_LIMIT:
		prints.append(mark)
		print_ages.append(elapsed)
		print_runs.append(Vector4.ZERO)
	elif amount >= least:
		prints[slot] = mark
		print_ages[slot] = elapsed
		print_runs[slot] = Vector4.ZERO


## Integra a componente tangente da gravidade ao longo da elipse do
## tronco. Inclinar-se redireciona só o líquido ainda móvel. Ao secar,
## a extremidade para no lugar, inclusive quando o atleta é derrubado.
func _run(i: int, dt: float, tilt: float, sweat: float) -> void:
	var m := prints[i]
	if m.w < .065 or dt <= 0.:
		return
	var wet := smoothstep(.065, .49, m.w)
	var life := 2.4 + 5.6 * wet
	var age := print_ages[i]
	if age >= life:
		return
	var path := print_runs[i]
	var elbow := Vector2(path.x, path.y)
	var tip := Vector2(path.z, path.w)
	var limit := .04 + 1.29 * wet
	var turn := m.z * cos(tip.x / 1.34) + m.x * sin(tip.x / 1.34)
	var gravity := Vector2(-turn * sin(tilt), -cos(tilt))
	var travel := elbow.length() + tip.distance_to(elbow)
	# Integral da frente móvel. Coagula da margem para o centro.
	var mobile := pow(1. - age / life, 2.) - pow(maxf(0., 1. - (age + dt) / life), 2.)
	var step := clampf(limit * mobile * (.82 + .42 * sweat), 0., maxf(0.,limit - travel))
	tip += gravity * step
	tip.x = clampf(tip.x, -.86, .86)
	tip.y = clampf(tip.y, -2.98 - 2.10 * m.y, 2.47 - 2.10 * m.y)
	if travel < .38 * limit:
		elbow = tip.limit_length(.38 * limit)
	print_runs[i] = Vector4(elbow.x, elbow.y, tip.x, tip.y)


func _age_prints(dt: float, between: bool, tilt: float, sweat: float) -> void:
	for i in range(prints.size()-1,-1,-1):
		if not between:
			_run(i, dt, tilt, sweat)
		print_ages[i] = minf(120.,print_ages[i] + dt)
		if between:
			# A toalha alcança melhor a parte alta do tronco. O tecido fica marcado.
			var w := prints[i]
			w.w = maxf(0.,w.w - dt * (.027 + .06 * smoothstep(-.8,.8,w.y)))
			if w.w < .001:
				prints.remove_at(i)
				print_ages.remove_at(i)
				print_runs.remove_at(i)
			else:
				prints[i] = w


func clear() -> void:
	prints.clear()
	print_ages.clear()
	print_runs.clear()
	welts.clear()
	ages.clear()
	blood = Vector4.ZERO
	mature = Vector4.ZERO
	swipe = Vector4.ZERO
	swipe_age = 0.


## Golpes repetidos no mesmo lugar aumentam a marca em vez de empilhar outra.
func mark(zone: int, level: float, side: float, amount: float) -> void:
	if amount < 0.05:
		return
	var weakest := -1
	for i in welts.size():
		var w := welts[i]
		if int(w.x) == zone and Vector2(w.y, w.z).distance_squared_to(Vector2(level, side)) < 0.030:
			w.y = lerpf(w.y, level, 0.3)
			w.z = lerpf(w.z, side, 0.3)
			w.w = minf(1.0, w.w + amount * (1.0 - 0.6 * w.w))
			welts[i] = w
			ages[i] *= 0.35
			return
		if weakest < 0 or w.w < welts[weakest].w:
			weakest = i
	if welts.size() >= LIMIT:
		if welts[weakest].w > amount:
			return
		welts.remove_at(weakest)
		ages.remove_at(weakest)
	welts.append(Vector4(zone, level, side, minf(amount, 1.0)))
	ages.append(0.0)


## Respingo que cai na pele ou no pano com o golpe em cima do corte.
func splash(amount: float) -> void:
	blood.w = minf(1.0, blood.w + amount)


func tick(dt: float, flow: float, between: bool, tilt := 0., sweat := 0.) -> void:
	_age_prints(dt, between, tilt, sweat)
	if swipe.w > 0.:
		swipe_age = minf(120.,swipe_age + dt)
		if between:
			swipe.w = move_toward(swipe.w,0.,dt * .21)
	for i in ages.size():
		ages[i] += dt
		if welts[i].w < 0.22:
			# O toque leve só avermelha e a pele volta ao normal.
			welts[i].w = maxf(0.0, welts[i].w - dt * 0.004)
	if between:
		# O córner limpa rosto, pescoço e peito. O pano não limpa.
		blood.x = move_toward(blood.x, 0.0, dt * 0.16)
		blood.y = move_toward(blood.y, 0.0, dt * 0.05)
		blood.w = move_toward(blood.w, 0.0, dt * 0.06)
		return
	if flow <= 0.02 or dt <= 0.0 or (blood.z >= 1.0 and blood.y >= 1.0 and blood.x >= 1.0):
		return
	# A frente líquida percorre primeiro o pescoço e depois o peito.
	# Em saltos longos dividimos o volume em porções pequenas para o
	# calção não absorver desde o instante em que o corte abriu.
	var volume := minf(48.0, dt * flow)
	var steps := ceili(volume * 8.0)
	var portion := volume / float(steps)
	for i in steps:
		var neck := blood.x
		blood.x = minf(1.0, neck + portion * 0.115)
		var chest := blood.y
		blood.y = minf(1.0, chest + portion * 0.075 * smoothstep(0.30, 0.75, (neck + blood.x) * 0.5))
		blood.z = minf(1.0, blood.z + portion * 0.045 * smoothstep(0.35, 0.85, (chest + blood.y) * 0.5))


func settled(i: int) -> float:
	return smoothstep(0.0, SETTLE, ages[i])


func snapshot() -> Array:
	return [welts.duplicate(), ages.duplicate(), blood, prints.duplicate(), print_ages.duplicate(), print_runs.duplicate(), mature, swipe, swipe_age]


func restore(state: Array) -> void:
	if state.size() < 3:
		clear()
		return
	welts = state[0].duplicate()
	ages = state[1].duplicate()
	blood = state[2]
	prints = state[3].duplicate() if state.size() >= 5 else PackedVector4Array()
	print_ages = state[4].duplicate() if state.size() >= 5 else PackedFloat32Array()
	print_runs = state[5].duplicate() if state.size() >= 6 else PackedVector4Array()
	print_runs.resize(prints.size())
	mature = state[6] if state.size() >= 7 else Vector4.ZERO
	swipe = state[7] if state.size() >= 9 else Vector4.ZERO
	swipe_age = float(state[8]) if state.size() >= 9 else 0.
