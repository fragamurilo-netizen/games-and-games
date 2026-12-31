extends RefCounted
## Reação física de quem apanha. Cada parte do corpo é um oscilador amortecido
## que soma um desvio à pose animada: o choque entra na cabeça, na costela ou na
## perna e passa às partes vizinhas com atraso, pelo pescoço, pelo ombro e pelo
## quadril. O desvio nunca volta para a mola da coreografia, então a guarda e o
## golpe seguinte continuam saindo do lugar certo.
##
## Nada aqui sorteia de novo a luta. A variação vem da semente visual do lance.

## [frequência em rad/s, amortecimento, limite negativo, limite positivo]
const CHANNELS := {
	"head": [21.0, 0.40, -82.0, 60.0],
	"spine": [14.0, 0.50, -17.0, 26.0],
	"rib": [15.0, 0.50, -1.1, 0.9],
	"torso": [10.5, 0.62, -24.0, 27.0],
	"tw": [12.0, 0.56, -38.0, 38.0],
	"x": [8.5, 0.86, -0.50, 0.34],
	"crouch": [9.5, 0.72, -0.10, 0.36],
	"na_s": [10.0, 0.58, -46.0, 34.0], "fa_s": [9.2, 0.58, -46.0, 34.0],
	"na_e": [11.0, 0.56, -62.0, 34.0], "fa_e": [10.2, 0.56, -62.0, 34.0],
	"nl_h": [11.0, 0.78, -26.0, 20.0], "fl_h": [11.0, 0.78, -26.0, 20.0],
	"nl_k": [11.5, 0.74, -14.0, 46.0], "fl_k": [11.5, 0.74, -14.0, 46.0],
	# Pele do rosto: achatamento na linha do golpe e arrasto do queixo.
	"flat": [46.0, 0.34, -0.10, 0.24], "drag": [38.0, 0.30, -0.24, 0.24],
	# O corpo inteiro que cede e demora a se recompor: a pancada estala em décimos, o peso leva meio segundo.
	"sink_head": [5.4, 0.86, -26.0, 24.0], "sink_torso": [4.6, 0.88, -13.0, 17.0], "sink_x": [4.4, 0.92, -0.24, 0.10],
	"sink_crouch": [5.0, 0.88, -0.04, 0.17],
}
const SINK := {"sink_head": "head", "sink_torso": "torso", "sink_x": "x", "sink_crouch": "crouch"}
const SKIN := ["flat", "drag"]
const ARMS := ["na_s", "na_e", "fa_s", "fa_e"]

var _pos := {}
var _vel := {}
## Impulsos ainda a caminho: [segundos que faltam, parte, amplitude].
var _late: Array = []
## Quem já está golpeando recolhe os braços da reação sem trancar o golpe.
var _arms := 1.0
## A queda assume o corpo e o desvio some aos poucos.
var _body := 1.0


func reset() -> void:
	_pos.clear()
	_vel.clear()
	_late.clear()
	_arms = 1.0
	_body = 1.0


func resting() -> bool:
	return _pos.is_empty() and _late.is_empty()


## Agenda o impulso cuja primeira crista chega a `amplitude` depois de `delay`.
func push(channel: String, amplitude: float, delay: float = 0.0) -> void:
	if absf(amplitude) < 0.001:
		return
	if delay > 0.0:
		_late.append([delay, channel, amplitude])
	else:
		_strike(channel, amplitude)


func _strike(channel: String, amplitude: float, age: float = 0.0) -> void:
	var spec: Array = CHANNELS[channel]
	var w := float(spec[0])
	var z := float(spec[1])
	var damped := sqrt(1.0 - z * z)
	# Crista de um oscilador em repouso que recebe velocidade v:
	# v / w * exp(-z / raiz(1 - z²) * acos(z)). Aqui se resolve para v.
	var peak := exp(-z / damped * acos(z)) / w
	var state := FightStage2D._damped(0.0, amplitude / peak, w, z, age)
	_vel[channel] = float(_vel.get(channel, 0.0)) + state.y
	_pos[channel] = float(_pos.get(channel, 0.0)) + state.x


func tick(dt: float, striking: bool, falling: bool) -> void:
	_arms = move_toward(_arms, 0.0 if striking else 1.0, dt * (13.0 if striking else 4.0))
	_body = move_toward(_body, 0.0 if falling else 1.0, dt * (9.0 if falling else 5.0))
	if dt <= 0.0 or resting():
		return
	for k: String in _pos:
		var spec: Array = CHANNELS[k]
		var w := float(spec[0])
		var z := float(spec[1])
		var x0 := float(_pos[k])
		var v0 := float(_vel[k])
		var state := FightStage2D._damped(x0, v0, w, z, dt)
		_pos[k] = state.x
		_vel[k] = state.y
	# O impulso atrasado atua somente na fração do quadro depois de
	# chegar à articulação. Em 30 Hz pescoço e joelhos já não arrancam
	# juntos por causa de arredondamento para a borda do quadro.
	for i in range(_late.size() - 1, -1, -1):
		_late[i][0] -= dt
		if _late[i][0] <= 0.0:
			_strike(_late[i][1], _late[i][2], -float(_late[i][0]))
			_late.remove_at(i)
	for k: String in _pos.keys():
		var spec: Array = CHANNELS[k]
		var x := float(_pos[k])
		var v := float(_vel[k])
		var low := float(spec[2])
		var high := float(spec[3])
		if x < low or x > high:
			# Fim do curso da articulação: o músculo segura, sem ricochete.
			x = clampf(x, low, high)
			v = 0.0
		var scale := high - low
		if absf(x) < scale * 0.002 and absf(v) < scale * 0.03:
			_pos.erase(k)
			_vel.erase(k)
		else:
			_pos[k] = x
			_vel[k] = v


## Soma o desvio à pose. Quem chama guarda a pose limpa para o próximo quadro.
func apply(pose: Dictionary) -> void:
	for k: String in _pos:
		if k in SKIN:
			continue
		var gain := _body * (_arms if k in ARMS else 1.0)
		var to: String = SINK.get(k, k)
		pose[to] = float(pose.get(to, 0.0)) + float(_pos[k]) * gain
	if _pos.has("head") or _pos.has("sink_head"):
		pose["head"] = clampf(float(pose.head), -96.0, 78.0)
	for k: String in ["nl_k", "fl_k"]:
		if _pos.has(k):
			pose[k] = maxf(float(pose[k]), 0.0)
	if _pos.has("crouch") or _pos.has("sink_crouch"):
		pose["crouch"] = clampf(float(pose.crouch), 0.0, 1.0)


## Achatamento e arrasto do rosto para o desenho da cabeça.
func skin() -> Vector2:
	return Vector2(float(_pos.get("flat", 0.0)), float(_pos.get("drag", 0.0)))


## Golpe no rosto. `axis.x` inclina a cabeça, `axis.y` gira os ombros.
func head_hit(power: float, axis: Vector2, front: String, salt: int) -> void:
	var back := "f" if front == "n" else "n"
	var a := _vary(salt, 0)
	var b := _vary(salt, 1)
	var heavy := smoothstep(0.55, 1.35, power)
	push("head", -(30.0 + 30.0 * heavy) * power * axis.x)
	push("tw", 19.0 * power * axis.y, 0.006)
	push("spine", -8.0 * power * absf(axis.x), 0.022)
	push("rib", -0.35 * power, 0.026)
	push("torso", -(2.5 + 2.0 * heavy) * power * axis.x, 0.050)
	push("x", -0.06 * power, 0.045)
	# Os braços ficam para trás do ombro que recuou e a guarda abre.
	push(front + "a_e", -(17.0 + 17.0 * heavy) * power * a, 0.030)
	push(front + "a_s", -(8.0 + 15.0 * heavy) * power * b, 0.044)
	push(back + "a_e", -(12.0 + 20.0 * heavy) * power * b, 0.046)
	push(back + "a_s", -(6.0 + 12.0 * heavy) * power * a, 0.060)
	# Os joelhos só cedem quando o choque desce pela coluna.
	push("crouch", (0.035 + 0.12 * heavy) * power, 0.078)
	push(back + "l_k", 14.0 * heavy * power * a, 0.090)
	push("sink_torso", -10.0 * heavy * power * axis.x, 0.060)
	push("sink_head", -15.0 * heavy * power * axis.x, 0.040)
	push("sink_x", -0.14 * heavy * power, 0.060)
	push("sink_crouch", 0.085 * heavy * power, 0.080)
	push("flat", minf(0.21, 0.07 + 0.10 * power))
	push("drag", clampf(-0.14 * power * signf(axis.x) - 0.05 * axis.y, -0.22, 0.22), 0.008)


## Golpe no tronco: o corpo dobra em volta do ponto atingido e o cotovelo
## desce para cobrir a costela.
func body_hit(power: float, turn: float, front: String, salt: int) -> void:
	var back := "f" if front == "n" else "n"
	var a := _vary(salt, 0)
	var heavy := smoothstep(0.6, 1.4, power)
	# O recuo local das costelas chega antes da bacia e da cabeça.
	# O ângulo de tronco do lance já leva o rosto à frente. Dissipar
	# a carga na coluna e no giro evita duplicar a flexão do quadril.
	push("spine", 9.0 * power)
	push("rib", -0.72 * power)
	push("tw", 14.0 * power * turn, 0.010)
	push("head", 8.0 * power, 0.036)
	push("x", -0.30 * power, 0.012)
	push("torso", 3.0 * power * a, 0.029)
	push("crouch", (0.05 + 0.08 * heavy) * power, 0.046)
	push(front + "a_s", -21.0 * power * a, 0.040)
	push(front + "a_e", 13.0 * power, 0.040)
	push(back + "a_s", -15.0 * power, 0.058)
	push(back + "l_k", 11.0 * heavy * power, 0.070)
	# O corpo quebra no quadril: a bacia vai para trás, o peito fecha por cima e os dois demoram a abrir.
	push("sink_x", -0.17 * heavy * power, 0.040)
	push("sink_torso", 12.0 * heavy * power, 0.050)
	push("sink_crouch", 0.10 * heavy * power, 0.060)


## Chute na perna da frente: o joelho cede e o corpo procura a outra perna.
func leg_hit(power: float, front: String, salt: int) -> void:
	var back := "f" if front == "n" else "n"
	var a := _vary(salt, 0)
	push(front + "l_k", 19.0 * power * a)
	push(front + "l_h", -13.0 * power, 0.006)
	push("tw", -9.0 * power, 0.020)
	push("torso", 9.0 * power, 0.034)
	push("head", 14.0 * power, 0.050)
	push("crouch", 0.065 * power, 0.040)
	push("x", -0.10 * power, 0.050)
	push(back + "l_k", 9.0 * power, 0.070)
	push(front + "a_s", -13.0 * power, 0.056)
	push(back + "a_e", -14.0 * power * a, 0.062)
	push("sink_crouch", 0.06 * power, 0.060)
	push("sink_torso", 5.0 * power, 0.060)


## Golpe parado na guarda: o antebraço cede contra o rosto e o tronco absorve.
func guard_hit(power: float, front: String, high: bool) -> void:
	var back := "f" if front == "n" else "n"
	push(front + "a_e", 13.0 * power)
	push(front + "a_s", (-7.0 if high else -4.0) * power, 0.004)
	push(back + "a_e", 7.0 * power, 0.012)
	push("head", (-13.0 if high else 5.0) * power, 0.016)
	push("torso", (-6.0 if high else 5.0) * power, 0.030)
	push("x", -0.09 * power, 0.024)
	push("crouch", 0.05 * power, 0.052)


## Depois da onda de choque vem a correção voluntária. O apoio recebe
## a carga, a mão próxima fecha a linha ferida e a cabeça volta sobre
## os quadris. O cansaço e a falta de base atrasam essa sequência.
func regain(zone: String, front: String, energy: float, balance: float, tired: float, axis: Vector2) -> void:
	var rear := "f" if front == "n" else "n"
	var loss := 1.0 - clampf(balance,0.0,1.0)
	var load := smoothstep(0.31,1.29,energy)
	var brace := load*(0.51+0.69*loss)
	var effort := load*(1.0-0.52*tired)
	var lag := 0.104+0.072*tired+0.039*loss
	if load <= 0.001:
		return
	match zone:
		"head":
			push(rear+"l_h",-11.0*brace,0.083)
			push("head",19.0*effort*axis.x,lag)
			push("spine",6.0*effort,lag+0.014)
			push("tw",-12.5*effort*axis.y,lag+0.049)
			push(front+"a_s",10.5*effort,lag)
			push(front+"a_e",16.0*effort,lag+0.019)
			push(rear+"a_e",13.0*effort,lag+0.052)
			push("torso",6.0*effort,lag+0.071)
		"body":
			# A cabeça volta a enxergar o rival antes de abrir o abdome.
			push("head",-13.0*effort,lag)
			push("rib",-0.37*brace,lag)
			push("spine",5.0*brace,lag+0.036)
			push(rear+"a_e",16.0*effort,lag)
			push(front+"a_s",-12.0*brace,lag+0.041)
			push("crouch",0.081*brace,lag+0.027)
		_:
			# Recolher o joelho sem simular uma checagem bem-sucedida.
			push("x",-0.141*brace,0.065)
			push(front+"l_k",11.0*brace,0.076)
			push(rear+"l_h",-10.0*brace,0.099)
			push("tw",8.0*effort,lag)
			push("head",-11.0*effort,lag+0.025)
			push(front+"a_e",14.0*effort,lag+0.064)
	push("x",0.109*effort,lag+0.121)


## No chão a lona segura a nuca: sobra o giro do pescoço e dos ombros.
func ground_hit(power: float, turn: float, salt: int) -> void:
	push("tw", 9.0 * power * turn)
	push("head", 12.0 * power * _vary(salt, 0))
	push("rib", -0.4 * power, 0.012)
	push("flat", minf(0.21, 0.08 + 0.10 * power))
	push("drag", 0.12 * power * turn, 0.008)


static func _vary(salt: int, n: int) -> float:
	return 0.80 + 0.40 * float((salt * (17 + 14 * n) + 7 * n) % 97) / 96.0
