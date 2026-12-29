extends RefCounted
## Física de um ciclista de marcha única: potência no pedal, ar, rolamento, altura na pista e fôlego.
## Jogador e rivais passam pelas mesmas contas; o que muda de um para o outro são os atributos e as decisões.
const G := 9.81
const VL := 18.0
const VR := 28.333
const VOLTA := TAU * VR + 4.0 * VL
const BICI := 1.9                  # espaço que uma bicicleta ocupa no comprimento

var s := 0.0                       # metros andados na linha de medição
var x := 0.5                       # metros para fora da linha interna
var v := 0.0
var lado := 0.0                    # velocidade lateral
var m := 95.0                      # atleta e bicicleta
var cda := 0.215
var crr := 0.0021
var cp := 340.0                    # potência que dá para sustentar (W)
var w1 := 25000.0                  # reserva acima dela (J)
var w := 25000.0
var pmax := 2050.0
var dev := 9.6                     # metros por volta do pedal
var cad0 := 2.15                   # voltas do pedal por segundo de maior potência
var escala := 1.0                  # provas encurtadas: cada segundo gasta por vários
var pot := 0.0                     # potência que saiu no último passo
var abrigo := 0.0                  # parte do ar que a roda da frente tira (0 a 0,45)
var em_pe := 0.0                   # 1 fora do selim: mais força na arrancada, mais corpo no vento


## Perfil do atleta: velocista, perseguidor ou fundista de pista. forca e resist vêm dos atributos (0 a 1, média 0,65).
func corpo(tipo: String, fem: bool, forca: float, resist: float, aceler: float) -> void:
	var a := (forca - 0.65) / 0.35
	var b := (resist - 0.65) / 0.35
	var c := (aceler - 0.65) / 0.35
	match tipo:
		"velocista":
			m = 73.5 if fem else 94.5
			cda = 0.176 if fem else 0.198
			pmax = (1680.0 if fem else 2660.0) * (1.0 + 0.050 * a + 0.025 * c)
			cp = (235.0 if fem else 340.0) * (1.0 + 0.05 * b)
			w1 = (17800.0 if fem else 27800.0) * (1.0 + 0.06 * b)
			dev = 9.2 if fem else 9.8
			cad0 = 2.08 if fem else 2.17
		"perseguidor":
			m = 71.0 if fem else 87.0
			cda = 0.172 if fem else 0.192
			pmax = (1010.0 if fem else 1420.0) * (1.0 + 0.030 * a + 0.03 * c)
			cp = (310.0 if fem else 440.0) * (1.0 + 0.030 * b)
			w1 = (17500.0 if fem else 25000.0) * (1.0 + 0.05 * a)
			dev = 8.9 if fem else 9.6
			cad0 = 1.85
		_:
			m = 68.0 if fem else 82.0
			cda = 0.200 if fem else 0.225
			pmax = (900.0 if fem else 1290.0) * (1.0 + 0.040 * a + 0.03 * c)
			cp = (290.0 if fem else 415.0) * (1.0 + 0.035 * b)
			w1 = (16500.0 if fem else 23500.0) * (1.0 + 0.05 * a)
			dev = 7.9 if fem else 8.6
			cad0 = 1.95
	w = w1


## Força das pernas na roda, em newtons: cai em linha reta com a cadência, como na marcha única de verdade.
func pernas() -> float:
	var vmax := 2.0 * cad0 * dev
	var gas := 0.26 + 0.74 * clampf(w / w1, 0.0, 1.0)
	return maxf(0.0, 4.0 * pmax * gas / vmax * (1.0 - v / vmax)) * (1.0 + 0.09 * em_pe)


## Potência máxima agora, na velocidade em que está.
func teto() -> float:
	return pernas() * v


func folego() -> float:
	return clampf(w / w1, 0.0, 1.0)


func cadencia() -> float:
	return v / dev * 60.0


## Potência que mantém a velocidade alvo aqui.
func pede(alvo: float) -> float:
	return (0.5 * Ar.rho * cda * (1.0 - abrigo) * alvo * alvo + m * G * crr) * alvo / 0.975


## Um passo. quer: potência pedida (W). freia: resistência nos pedais (N), que a marcha única permite.
func anda(dt: float, quer: float, freia := 0.0, velodromo := true, vento := 0.0, rampa := 0.0) -> void:
	var p := quer
	if w <= w1 * 0.01:
		p = minf(p, cp * 0.95)
	var f := minf(p / maxf(v, 0.4), pernas()) if p > 0.0 else 0.0
	pot = f * v
	var k := raio(s) if velodromo else 0.0
	var peso := m * sqrt(G * G + pow(v * v * k, 2.0))
	var rel := v - vento
	var ar := 0.5 * Ar.rho * cda * (1.0 + 0.24 * em_pe) * (1.0 - abrigo) * rel * absf(rel)
	var atrito := peso * crr * clampf(v * 2.0, 0.0, 1.0)
	var acc := (f * 0.975 - ar - atrito - freia - m * G * rampa) / (m * 1.02)
	var h0 := altura(s, x) if velodromo else 0.0
	v = maxf(0.0, v + acc * dt)
	x += lado * dt
	s += v * dt / (1.0 + k * x * cos(inclina(s))) if velodromo else v * dt
	if velodromo:
		# descer da parte alta vira velocidade; subir cobra
		var dh := altura(s, x) - h0
		v = sqrt(maxf(v * v - 2.0 * G * dh * clampf(v / 2.0, 0.0, 1.0), 0.0))
	var gasto := pot - cp
	if gasto > 0.0:
		w = maxf(0.0, w - gasto * dt * escala)
	else:
		w = minf(w1, w - gasto * dt * escala * 0.55 * (1.0 - w / w1 * 0.5))


# ------------------------------------------------------------------ a pista de 250 m

## 0 na reta, 1 no meio da curva.
static func curva(q: float) -> float:
	var c := PI * VR
	var u := fposmod(q, VOLTA)
	if u < c:
		return sin(PI * u / c)
	if u > c + 2.0 * VL and u < 2.0 * c + 2.0 * VL:
		return sin(PI * (u - c - 2.0 * VL) / c)
	return 0.0


static func inclina(q: float) -> float:
	return deg_to_rad(lerpf(13.0, 42.0, pow(curva(q), 0.7)))


static func raio(q: float) -> float:
	return smoothstep(0.0, 0.25, curva(q)) / VR


static func altura(q: float, lat: float) -> float:
	return lat * sin(inclina(q))


## Quanto do ar a roda da frente tira, pela distância entre os eixos e pelo desvio lateral.
static func roda(dist: float, desvio: float) -> float:
	if dist <= 0.9:
		return 0.0
	var g := maxf(0.0, dist - BICI)
	return minf(0.42, 0.48 * exp(-g / 11.0)) * smoothstep(0.9, 1.7, dist) * (1.0 - smoothstep(0.25, 1.05, desvio))


## Ângulo do quadro em relação à pista: deitado para dentro pela velocidade, em pé quando quase para.
static func quadro(q: float, vel: float) -> float:
	return clampf(inclina(q) - atan(vel * vel * raio(q) / G), -0.45, 0.45)
