class_name GolfeVoo
extends RefCounted
## Saída do taco, voo e quique da bola de golfe sobre `Bola` e `Piso`. O alcance de cada taco continua o da tabela do
## jogo, medido em ar calmo a 20 °C: a velocidade de saída sai daí, e o vento, o frio e a altitude mudam o resto sozinhos.

## Por taco, na ordem de Golf.CLUBS: ângulo de saída (graus) e giro para trás (rpm), entre as médias do PGA Tour e da LPGA.
const SAIDA := [[12.4, 2650.0], [11.2, 3400.0], [13.2, 4700.0], [16.2, 6000.0], [20.4, 7600.0], [25.4, 8900.0], [32.0, 9800.0]]
const PISO := {"green": "green", "colar": "fairway", "fairway": "fairway", "tee": "fairway", "rough": "rough", "areia": "areia", "ob": "rough"}
const PONTOS := 7
static var _vel := {}              # [ângulo, rpm, voo cheio] -> velocidades para frações do voo


## Velocidade que faz a bola voar `voo` metros no plano, em ar calmo. O giro acompanha a velocidade da batida.
static func velocidade(ang: float, rpm: float, cheio: float, voo: float) -> float:
	var k := "%.1f %.0f %.1f" % [ang, rpm, cheio]
	if not _vel.has(k):
		var guarda := Ar.rho
		Ar.rho = Ar.RHO0
		var t := PackedFloat32Array([0.0])
		for i in range(1, PONTOS + 1):
			var alvo := cheio * 1.15 * pow(i / float(PONTOS), 2.0)
			var lo := t[i - 1]
			var hi := 95.0
			for n in 12:
				var m := (lo + hi) * 0.5
				if _alcance(ang, rpm * m / 60.0, m) < alvo:
					lo = m
				else:
					hi = m
			t.append((lo + hi) * 0.5)
		Ar.rho = guarda
		_vel[k] = t
	var q: PackedFloat32Array = _vel[k]
	var u := sqrt(clampf(voo / (cheio * 1.15), 0.0, 1.0)) * PONTOS
	var j := mini(int(u), PONTOS - 1)
	return lerpf(q[j], q[j + 1], u - j)


static func _alcance(ang: float, rpm: float, v: float) -> float:
	var a := deg_to_rad(ang)
	return (Bola.voo("golfe", Vector3.ZERO, Vector3(cos(a), sin(a), 0) * v, Vector3(0, 0, rpm * TAU / 60.0), Vector3.ZERO, 0.0, 0.05)["p"] as Vector3).x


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
	var v := velocidade(ang, rpm * (1.0 if tipo != 3 else 2.5), cheio, voo)
	var a := deg_to_rad(ang)
	var w := rpm * (1.0 if tipo != 3 else 2.5) * v / 60.0 * TAU / 60.0
	return [d * (v * cos(a)) + Vector3.UP * (v * sin(a)), (d.cross(Vector3.UP) * cos(torce) + Vector3.UP * sin(torce)) * w]


## Um passo no ar. `alt` = altura sobre o chão: perto dele o vento é mais fraco.
static func voa(p: Vector3, v: Vector3, w: Vector3, vento: Vector3, alt: float, h: float) -> Array:
	return Bola.passo("golfe", p, v, w, vento * pow(clampf(alt, 0.3, 60.0) / 10.0, 0.16), h)


static func quica(v: Vector3, w: Vector3, n: Vector3, lie: String) -> Array:
	return Bola.quica("golfe", v, w, n, Piso.de(str(PISO.get(lie, "fairway"))))
