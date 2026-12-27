class_name Ar
extends RefCounted
## O ar da prova: temperatura, umidade, altitude, densidade e vento. Um só para tudo que voa, corre, nada ou veleja.
## `Clima.prova(ev, semente)` sorteia o dia; quem não chama fica com o ar parado de 20 °C ao nível do mar.
## O vento cresce com a altura (perfil de potência) e vem em rajadas; `Ar.vento(p, t)` serve a qualquer ponto do mundo.

const RHO0 := 1.204                # kg/m³ a 20 °C, nível do mar

static var temp := 20.0            # °C
static var umid := 0.5             # 0 a 1
static var alt := 0.0              # m
static var rho := RHO0
static var base := Vector3.ZERO    # vento médio a 10 m do chão, m/s
static var rajada := 0.0           # quanto a rajada passa da média (0,3 = 30%)
static var rugoso := 0.16          # expoente do perfil: 0,11 mar aberto, 0,16 campo, 0,28 dentro de estádio
static var _f := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


static func calmo() -> void:
	temp = 20.0
	umid = 0.5
	alt = 0.0
	rho = RHO0
	base = Vector3.ZERO
	rajada = 0.0


## Densidade do ar úmido (kg/m³). O vapor pesa menos que o ar seco: dia quente e úmido solta mais a bola.
static func densidade(t: float, u: float, h: float) -> float:
	var p := 101325.0 * pow(1.0 - 2.25577e-5 * h, 5.25588)
	var vap := 610.78 * exp(17.27 * t / (t + 237.3)) * clampf(u, 0.0, 1.0)
	var k := t + 273.15
	return (p - vap) / (287.05 * k) + vap / (461.5 * k)


static func define(t: float, u: float, h: float, v := Vector3.ZERO, raj := 0.0, semente := 0) -> void:
	temp = t
	umid = u
	alt = h
	rho = densidade(t, u, h)
	base = v
	rajada = raj
	var r := RandomNumberGenerator.new()
	r.seed = semente + 991
	for i in 4:
		_f[i] = r.randf() * TAU


## Vento num ponto e instante. Quatro períodos que não se repetem juntos: 3 a 23 s, com a mancha andando com o vento.
static func vento(p: Vector3, t: float) -> Vector3:
	var s := base.length()
	if s < 0.01:
		return Vector3.ZERO
	var d := base / s
	var u := t - (p.x * d.x + p.z * d.z) / maxf(s, 1.0)
	var g := 0.42 * sin(u * 0.27 + _f[0]) + 0.28 * sin(u * 0.61 + _f[1]) + 0.18 * sin(u * 1.13 + _f[2]) + 0.12 * sin(u * 2.07 + _f[3])
	var gira := 0.16 * sin(u * 0.19 + _f[2]) + 0.07 * sin(u * 0.83 + _f[0])
	var h := pow(clampf(p.y, 0.5, 80.0) / 10.0, rugoso)
	return (base * (h * (1.0 + rajada * g))).rotated(Vector3.UP, gira * minf(1.0, rajada * 3.0))


## Sensação de calor para o corpo (índice de bulbo úmido aproximado, °C): acima de 23 a fadiga cresce, acima de 28 é perigoso.
static func wbgt() -> float:
	var e := umid * 6.105 * exp(17.27 * temp / (237.7 + temp))
	return 0.567 * temp + 0.393 * e + 3.94


## Quanto o esforço longo custa a mais neste ar (1 = dia ideal). Calor úmido e altitude pesam; prova curta quase não sente.
static func custo_longo() -> float:
	return 1.0 + 0.020 * maxf(0.0, wbgt() - 15.0) + 0.000055 * maxf(0.0, alt - 300.0)
