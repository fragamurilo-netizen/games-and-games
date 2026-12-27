class_name GolfeVoo
extends RefCounted
## Saída do taco, voo e quique da bola de golfe sobre `Bola` e `Piso`. O alcance de cada taco continua o da tabela do
## jogo, medido em ar calmo a 20 °C: a velocidade de saída sai daí, e o vento, o frio e a altitude mudam o resto sozinhos.

## Por taco, na ordem de Golf.CLUBS: ângulo de saída (graus) e giro para trás (rpm), entre as médias do PGA Tour e da LPGA.
const SAIDA := [[12.4, 2650.0], [11.2, 3400.0], [13.2, 4700.0], [16.2, 6000.0], [20.4, 7600.0], [25.4, 8900.0], [32.0, 9800.0]]
const PISO := {"green": "green", "colar": "fairway", "fairway": "fairway", "tee": "fairway", "rough": "rough", "areia": "areia", "ob": "rough"}
# Freio (m/s²) deste campo seco. A chuva aplica a mudança relativa de cada gramado.
const BRAKE := {"green": 0.62, "colar": 1.5, "fairway": 2.6, "tee": 2.4, "rough": 6.0, "areia": 20.0, "ob": 7.0}
const PONTOS := 10
static var _vel := {}              # [ângulo, rpm, voo cheio] -> velocidades para frações do voo


## Interpolação em raiz da força, com uma amostra exata a 100%. O giro acompanha o golpe,
## atingindo a rotação do taco a plena força. Calibra uma vez em ar padrão sem alterar o clima.
static func velocidade(ang: float, rpm: float, cheio: float, voo: float) -> float:
	var k := Vector3(ang, rpm, cheio)
	if not _vel.has(k):
		var t := PackedFloat32Array([0.0])
		for i in range(1, PONTOS + 2):
			var f := i / float(PONTOS)
			var alvo := cheio * f * f
			var lo := t[i - 1]
			var hi := lo + (t[i - 1] - t[i - 2] if i > 1 else sqrt(alvo * Bola.G / sin(2.0 * deg_to_rad(ang))))
			var x0 := _alcance(ang, rpm * f, lo)
			for n in 6:
				var x1 := _alcance(ang, rpm * f, hi)
				if absf(x1 - alvo) < 0.01 or absf(x1 - x0) < 0.0001:
					break
				var next := clampf(hi + (alvo - x1) * (hi - lo) / (x1 - x0), t[i - 1], 105.0)
				lo = hi
				x0 = x1
				hi = next
			t.append(hi)
		_vel[k] = t
	var q: PackedFloat32Array = _vel[k]
	var u := sqrt(clampf(voo / cheio, 0.0, 1.15)) * PONTOS
	var j := int(u)
	var pre := q[j - 1] if j > 0 else -q[1]
	var post := q[j + 2] if j < PONTOS else q[j + 1] * 2.0 - q[j]
	return cubic_interpolate(q[j], q[j + 1], pre, post, u - j)


static func _alcance(ang: float, rpm: float, v: float) -> float:
	var a := deg_to_rad(ang)
	return (Bola.voo("golfe", Vector3.ZERO, Vector3(cos(a), sin(a), 0) * v, Vector3(0, 0, rpm * TAU / 60.0), Vector3.ZERO, 0.0, 0.04, Ar.RHO0)["p"] as Vector3).x


## Tacada: d = direção no plano; `voo` = metros no ar; tipo 0 cheia, 1 punch, 2 flop, 3 chip; `torce` = inclinação do eixo
## do giro em radianos (positivo vira a bola para a esquerda de quem bate). Devolve [velocidade, giro].
static func sai(d: Vector3, taco: int, tipo: int, cheio: float, voo: float, torce: float, lie: String) -> Array:
	var ang := float(SAIDA[taco][0])
	var rpm := float(SAIDA[taco][1])
	match tipo:
		1:
			ang *= 0.52
			rpm *= 0.78
		2:
			ang = 52.0
			rpm = 8200.0
		3:
			ang = 24.0
			rpm = 4200.0
	# grama ou areia entre a face e a bola tiram giro; no mato a bola sai "voadora"
	rpm *= {"rough": 0.55, "areia": 0.75, "colar": 0.9}.get(lie, 1.0) as float
	var v := velocidade(ang, rpm, cheio, voo)
	var a := deg_to_rad(ang)
	var w := rpm * sqrt(clampf(voo / cheio, 0.0, 1.15)) * TAU / 60.0
	return [d * (v * cos(a)) + Vector3.UP * (v * sin(a)), (d.cross(Vector3.UP) * cos(torce) + Vector3.UP * sin(torce)) * w]


## Um passo no ar. `alt` = altura sobre o chão: perto dele o vento é mais fraco.
static func voa(p: Vector3, v: Vector3, w: Vector3, vento: Vector3, alt: float, h: float) -> Array:
	return Bola.passo("golfe", p, v, w, vento * pow(clampf(alt, 0.3, 60.0) / 10.0, 0.16), h)


static func quica(v: Vector3, w: Vector3, n: Vector3, lie: String, rain := 0.0) -> Array:
	return Bola.quica("golfe", v, w, n, Piso.de(str(PISO.get(lie, "fairway")), rain))


static func brake(lie: String, rain: float) -> float:
	var dry: float = BRAKE[lie]
	if rain <= 0.0:
		return dry
	var wet: float = Piso.P[PISO[lie]]["molhado"][2]
	return dry * lerpf(1.0, wet, rain)
