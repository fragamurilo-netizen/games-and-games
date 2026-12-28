extends RefCounted
## Dinâmica em metros e segundos. O atleta pode comprimir, cortar a neve ou derrapar.
## A inclinação real da pista fornece o trabalho da gravidade, inclusive na saída.
const Line = preload("res://scripts/sports/winter_line.gd")

var course: Line
var s := 0.0
var x := 0.0
var speed := 0.0
var vx := 0.0
var peak := 0.0
var clock := 0.0
var done := -1.0
var next := 0
var misses := 0
var last_clear := 0.0
var splits := PackedFloat32Array()
var incidents := 0
var slip := 0.0
var edge := 0.0
var lean := 0.0
var tuck := 0.0
var brake := 0.0
var fatigue := 0.0
var plan := 0.0
var push := 0.0
var line := 0.0
var balance := 0.0
var energy := 0.0
var resistance := 0.0
var lane := 0.0
var style := 0.0
var grip_ratio := 0.0
var powder := 0.0
var pressure := 1.0


func _init(path: Line, offset: float, technique: float, reaction: float, control: float, stability: float, stamina: float, personality: float) -> void:
	course = path
	lane = offset
	plan = technique
	push = reaction
	line = control
	balance = stability
	energy = stamina
	style = personality
	resistance = clampf(0.58 + line * 0.46, 0.6, 1.08)


func start(reaction: float) -> void:
	speed = (2.45 if course.board else 2.75) + push * 1.15 + reaction * 1.25


## A punição entra na classificação, nunca no relógio da animação.
func since_finish() -> float:
	return maxf(0.0, clock + misses * Line.PENALTY - done) if done >= 0.0 else 0.0


func width_speed() -> float:
	return minf(speed * 0.71, course.lateral)


## A IA procura uma curva tangente pelo lado interno das portas. Atraso de leitura,
## confiança e erro de antecipação afetam a trajetória, nunca o resultado já medido.
func guide() -> float:
	var ahead := (0.30 if course.board else 0.22) + 0.12 * line - 0.04 * fatigue
	if course.panels:
		ahead += 0.06 * smoothstep(12.0, 32.0, speed)
	var aim := s + speed * ahead
	var k := next
	if k < course.gates.size() and aim > course.gates[k].x:
		k += 1
	var prev := course.gates[k-1] if k > 0 else Vector3.ZERO
	var goal := course.gates[k] if k < course.gates.size() else Vector3(course.finish, 0, 0)
	var free := 0.25 if course.board else 0.34
	var u := clampf((aim - prev.x) / (goal.x - prev.x), 0, 1)
	var before := prev.y - signf(prev.y) * prev.z * free
	var target := goal.y - signf(goal.y) * goal.z * free
	var miss := sin(aim * 0.32 + style) * (1.08 - line)
	var px := lerpf(before, target, u * u * (3 - 2 * u)) + miss
	var dx := 6.0 * u * (1.0 - u) * (target - before) * speed / (goal.x - prev.x)
	return clampf((dx + (px - x - vx * ahead * 0.58) * 3.55) / maxf(width_speed(), 0.1), -1, 1)


func advance(dt: float, steer: float, compact: bool, stop: bool) -> void:
	# Integração limitada para não saltar de borda a 20/30 Hz. Os tempos são
	# interpolados no plano exato de cada porta, inclusive se o pé cruzar em curva.
	var ticks := maxi(1, ceili(dt * 120.0 - 0.00001))
	for j in ticks:
		_integrate(dt / ticks, steer, compact, stop)


func _integrate(h: float, steer: float, compact: bool, stop: bool) -> void:
	clock += h
	if done >= 0:
		edge = move_toward(edge, 0, h * 4.0)
		lean = move_toward(lean, 0, h * 2.5)
		brake = move_toward(brake, minf(1, speed * 0.35), h * 4.0)
		tuck = move_toward(tuck, 0, h * 3.0)
		speed = maxf(0, speed - h * (10.8 if course.panels else 6.8))
		vx = move_toward(vx, 0, h * 19.0)
		s += speed * h
		x = clampf(x + vx * h, -course.limit, course.limit)
		return
	slip = maxf(0, slip - h * (0.87 + 0.33 * balance))
	brake = move_toward(brake, 1.0 if stop else 0.0, h * 4.8)
	tuck = move_toward(tuck, 1.0 if compact and not stop and slip <= 0 else 0.0, h * 3.8)
	var response := (4.35 if course.board else 6.4) * (0.88 + 0.19 * balance - 0.14 * plan)
	edge = move_toward(edge, steer if slip < 0.48 else 0.0, h * response)
	var slope := atan(course.gradient(s))
	var gravity := 9.81 * sin(slope)
	var normal := 9.81 * cos(slope)
	powder = course.powder(s,x,next)
	# A flexão das pernas absorve parte da carga vertical. Manter a
	# pressão contínua em vez de trocar a aderência ao passar a crista.
	var vertical := speed * speed * course.curvature(s)
	var weight := clampf(1.0 + 0.48 * vertical / normal, 0.54, 1.52)
	pressure = lerpf(pressure, weight, 1.0 - exp(-h * 12.0))
	normal *= pressure
	var grip := (1.64 if course.board else 1.95) * (0.91 + 0.17 * resistance)
	grip *= 1.0 - 0.12 * powder
	grip *= 1.0 - 0.12 * plan - 0.14 * fatigue - 0.22 * tuck + 0.11 * brake
	grip *= 1.0 - 0.62 * slip
	var demand := (edge * width_speed() - vx) * (5.9 if course.board else 7.3)
	var force := clampf(demand, -grip * normal, grip * normal)
	grip_ratio = absf(force) / (grip * normal)
	var projection := clampf(force * 0.047 + 0.31 * edge, -1.0, 1.0)
	lean = lerpf(lean, projection, 1.0 - exp(-h * 9.0))
	var skid := clampf((absf(demand) - grip * normal) / 35.0, 0, 1)
	# A postura baixa diminui o arrasto, mas aumenta a distância para trocar de borda.
	var drag := course.drag * (1.06 - 0.09 * line - 0.07 * plan)
	drag *= 1.0 - 0.33 * tuck + 0.65 * brake + 0.14 * fatigue
	var friction := 0.033 + powder * (0.032 + 0.024 * absf(edge))
	var loss := friction * normal + drag * speed * speed + brake * 7.0 + slip * 7.5
	loss += (0.48 + 0.14 * absf(vx)) * absf(edge) + 1.6 * skid
	fatigue = clampf(fatigue + h * (0.02 * grip_ratio + 0.008 * tuck - 0.0055 * plan - 0.005 * energy), 0, 1)
	var old_s := s
	var old_x := x
	var old_v := speed
	var old_vx := vx
	vx += force * h
	# O ganho de velocidade transversal consome parte do embalo longitudinal.
	var transfer := maxf(0.0, (vx * vx - old_vx * old_vx) * 0.5 / maxf(speed, 3.0))
	speed = maxf(2.35, speed + (gravity - loss) * h - transfer * 0.26)
	peak = maxf(peak, Vector2(vx, speed).length())
	x += (old_vx + vx) * 0.5 * h
	s += (old_v + speed) * 0.5 * cos(slope) * h
	if absf(x) > course.limit:
		var side := signf(x)
		x = side * course.limit
		if slip < 0.1:
			incidents += 1
			slip = 1.0
			speed = maxf(2.35, speed * 0.61)
		# A borda absorve a velocidade que chega de fora da curva.
		# Um toque de raspão não pode lançar o atleta de volta a 1,7 m/s.
		if vx * side > 0.0:
			vx = -vx * lerpf(0.34, 0.18, brake)
	if next < course.gates.size():
		var gate := course.gates[next]
		if s >= gate.x:
			var u := (gate.x - old_s) / (s - old_s)
			last_clear = gate.z - absf(lerpf(old_x, x, u) - gate.y)
			if last_clear < 0:
				misses += 1
			elif last_clear < 0.14:
				slip = maxf(slip, 0.24)
			next += 1
			splits.append(clock - h * (1.0 - u) + misses * Line.PENALTY)
	if s >= course.finish:
		done = clock - h * (s - course.finish) / (s - old_s) + misses * Line.PENALTY
