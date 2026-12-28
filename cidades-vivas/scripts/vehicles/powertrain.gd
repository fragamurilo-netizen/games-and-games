class_name Powertrain
extends RefCounted
## Motor, câmbio e tração de cada modelo (data/mecanica.json). O motor tem curva de torque e
## limite de giro; o câmbio troca sozinho conforme o giro e o pedal (o manual corta a força um
## instante, o automático quase não, o elétrico tem uma marcha só); a tração (dianteira, traseira
## ou integral) decide quanto do peso segura a arrancada e para que lado o carro escapa. A
## velocidade máxima e o teto de aceleração continuam vindo do catálogo (vel_max, acel): o
## arrasto do ar é calculado para o motor empatar com ele perto da máxima.

const CV := 735.5
const IDLE := 0.14                ## giro de marcha lenta, em fração do giro máximo

static var _data: Dictionary = {}

var cv := 100.0
var gears := 5
var redline := 6200.0
var kind := "flex"                ## flex, diesel, eletrico ou moto (curva de torque e som)
var cylinders := 4
var gearbox := "manual"           ## manual, automatico ou direto
var drive := "dianteira"          ## dianteira, traseira ou integral
var front_weight := 0.58          ## parte do peso no eixo da frente
var tire := 1.0                   ## aderência do pneu em relação ao de passeio
var rear_tire := 1.0              ## aderência de trás em relação à da frente (pneu traseiro mais largo)
var downforce := 0.0              ## aderência que o ar soma na velocidade máxima, em fração do pneu parado
var suspension := 1.0             ## firmeza: macia abaixo de 1, esportiva acima
var abs_brakes := true
var stability := 0.6              ## controle de estabilidade e tração (0 = carro antigo, sem ajuda)

var gear := 1
var rpm := IDLE                   ## 0..1 (1 = giro máximo)
var load := 0.0                   ## pedal que o motor sente (0..1), para o som
var shifting := 0.0               ## segundos que faltam da troca em andamento
var _tops := PackedFloat32Array() ## velocidade de cada marcha no giro máximo (m/s)
var _since_shift := 1.0
var _vmax := 40.0
var _power := 1.0                 ## W por kg, já com o fator do jogo
var _drag := 0.0                  ## arrasto do ar: m/s² por (m/s)²


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/mecanica.json"))
	return _data


## Ficha de um modelo: o padrão da classe, por cima o do perfil e por cima o do próprio modelo.
static func spec(def: Dictionary) -> Dictionary:
	var d := data()
	var out: Dictionary = (d["classes"] as Dictionary).get(def.get("classe", "carro"), {}).duplicate()
	out.merge((d["perfis"] as Dictionary).get(def.get("perfil", ""), {}), true)
	var id := String(def.get("carroceria_base", ""))
	if id != "":
		out.merge((d["modelos"] as Dictionary).get(id, {}), true)
	out.merge((d["modelos"] as Dictionary).get(def.get("id", ""), {}), true)
	return out


func setup(def: Dictionary, mass: float) -> void:
	var s := spec(def)
	cv = float(s.get("cv", cv))
	gears = int(s.get("marchas", gears))
	redline = float(s.get("giro_max", redline))
	kind = String(s.get("motor", kind))
	cylinders = int(s.get("cilindros", cylinders))
	gearbox = String(s.get("cambio", gearbox))
	drive = String(s.get("tracao", drive))
	front_weight = float(s.get("peso_frente", front_weight))
	tire = float(s.get("pneu", tire))
	rear_tire = float(s.get("pneu_tras", 1.0))
	downforce = float(s.get("pressao", 0.0))
	suspension = float(s.get("suspensao", suspension))
	abs_brakes = bool(s.get("abs", abs_brakes))
	stability = float(s.get("estabilidade", stability))
	_vmax = maxf(float(def.get("vel_max", 40.0)), 1.0)
	_power = cv * CV * float(data().get("potencia_jogo", 1.5)) / maxf(mass, 50.0)
	# marchas em progressão: a primeira curta, a última um pouco além da máxima
	var first := _vmax * float(s.get("primeira", 0.24))
	var last := _vmax * 1.02
	_tops.resize(gears)
	for i in gears:
		_tops[i] = last if gears == 1 else first * pow(last / first, float(i) / (gears - 1))
	_drag = maxf(_force(gears, _vmax) * 0.97 - 0.12, 0.05) / (_vmax * _vmax)


## Torque em fração do máximo, pelo giro.
func torque(x: float) -> float:
	match kind:
		"diesel":
			return maxf(1.0 - 1.15 * pow(x - 0.42, 2.0), 0.0)
		"moto":
			return maxf(1.0 - 1.3 * pow(x - 0.78, 2.0), 0.0)
	return maxf(1.0 - 1.35 * pow(x - 0.64, 2.0), 0.0)


## Aceleração (m/s²) que o motor dá na marcha `g` a `speed` m/s, com o pé no fundo.
func _force(g: int, speed: float) -> float:
	if kind == "eletrico":
		# torque cheio até a velocidade base e potência constante daí em diante
		return _power / maxf(speed, _vmax * 0.28)
	var top := _tops[g - 1]
	var x := clampf(speed / top, 0.32, 1.0)      # abaixo disso a embreagem patina e segura o giro
	return _power * torque(x) / (torque(1.0) * top)


## Resistência do ar e dos pneus (m/s²).
func resistance(speed: float) -> float:
	return 0.12 + _drag * speed * speed


## Quanto as asas multiplicam a aderência a `speed` m/s (cresce com o quadrado da velocidade).
func wing(speed: float) -> float:
	var x := minf(absf(speed) / _vmax, 1.0)
	return 1.0 + downforce * x * x


## Freio-motor com o pé fora do acelerador (m/s²): mais forte em marcha curta e giro alto.
func engine_brake(speed: float) -> float:
	if kind == "eletrico":
		return 1.7 * smoothstep(0.3, 3.0, speed)     # regeneração
	return 0.75 + 1.1 * clampf(speed / _tops[gear - 1], 0.0, 1.0)


## Velocidade depois de `delta` segundos com o pedal em `pedal` (0..1), sem passar de `cap` m/s²
## (o teto do catálogo) nem da máxima. O limite do pneu fica com o Chassis.
func push(speed: float, pedal: float, cap: float, delta: float) -> float:
	load = move_toward(load, pedal, delta * 6.0)
	_change_gear(speed, load, delta)
	if speed >= _vmax:
		return maxf(speed - (resistance(speed) + engine_brake(speed)) * delta, _vmax * load)
	var pull := minf(_force(gear, speed), cap) * load
	if shifting > 0.0:
		pull *= 0.0 if gearbox == "manual" else 0.45
	return clampf(speed + (pull - resistance(speed) - engine_brake(speed) * (1.0 - load) * smoothstep(0.0, 2.0, speed)) * delta, 0.0, _vmax)


## Sem acelerador: perde velocidade pelo ar, pelos pneus e pelo freio-motor.
func coast(speed: float, delta: float) -> float:
	load = move_toward(load, 0.0, delta * 8.0)
	_change_gear(absf(speed), 0.0, delta)
	return move_toward(speed, 0.0, (resistance(speed) + engine_brake(absf(speed))) * delta)


## Freando, de ré, no ar ou com o motor morto: só acompanha a velocidade.
func follow(speed: float, pedal: float, delta: float) -> void:
	load = move_toward(load, pedal, delta * 6.0)
	_change_gear(absf(speed), 0.0, delta)


func _change_gear(speed: float, pedal: float, delta: float) -> void:
	shifting = maxf(shifting - delta, 0.0)
	_since_shift += delta
	var x := speed / _tops[gear - 1]
	if _since_shift > 0.35:
		var up := lerpf(0.5, 0.965, pedal)
		if gear < gears and x > up:
			_shift(gear + 1)
		elif gear > 1:
			var lower := speed / _tops[gear - 2]
			if x < lerpf(0.24, 0.6, pedal) and lower < up * 0.92:
				_shift(gear - 1)
	x = speed / _tops[gear - 1]
	var target := maxf(x, IDLE)
	if pedal > 0.05 and gear == 1:
		target = maxf(target, lerpf(IDLE, 0.4, pedal))      # embreagem na arrancada
	rpm = lerpf(rpm, clampf(target, 0.0, 1.0), clampf(delta * 12.0, 0.0, 1.0))


func _shift(to: int) -> void:
	shifting = {"manual": 0.22, "automatico": 0.16, "direto": 0.0}.get(gearbox, 0.2)
	_since_shift = 0.0
	gear = to


## Parte do peso sobre as rodas de tração acelerando a `accel` m/s² (a traseira ganha peso).
func traction_share(accel: float, cg_over_base: float) -> float:
	var moved := clampf(accel / 9.8 * cg_over_base, -0.2, 0.2)
	match drive:
		"dianteira":
			return front_weight - moved
		"traseira":
			return 1.0 - front_weight + moved
	return 1.0


func label(speed: float) -> String:
	if speed < -0.4:
		return "R"
	if speed < 0.3 and load < 0.05:
		return "N"
	return "D" if gears == 1 else str(gear)
