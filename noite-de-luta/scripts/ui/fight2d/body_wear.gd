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


func clear() -> void:
	welts.clear()
	ages.clear()
	blood = Vector4.ZERO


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


func tick(dt: float, flow: float, between: bool) -> void:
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
	return [welts.duplicate(), ages.duplicate(), blood]


func restore(state: Array) -> void:
	if state.size() < 3:
		clear()
		return
	welts = state[0].duplicate()
	ages = state[1].duplicate()
	blood = state[2]
