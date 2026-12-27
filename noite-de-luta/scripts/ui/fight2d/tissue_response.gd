extends RefCounted
## Resposta local ao contato em decímetros do molde. O evento guarda o
## instante e o ponto atingido. A avaliação direta é idêntica no replay,
## ao avançar quadro a quadro e ao mudar a taxa de desenho.


static func pulse(zone: String, time: float, power: float, fat: float, strength: float) -> Vector4:
	if time < 0.0 or time >= .18 or power <= 0.0:
		return Vector4.ZERO
	var head := zone == "head"
	var trunk := zone == "body"
	var pad := clampf(fat,0.,1.)
	var muscle := clampf(strength,0.,1.)
	var loose := (.25 + .75*pad) * (1. - .36*muscle)
	# Resposta amortecida a um impulso. O centro cede e a periferia
	# desloca parte do volume para fora, com um pequeno atraso.
	var omega := 68. if head else lerpf(56.,33.,loose)
	var decay := 32. if head else lerpf(25.,16.,loose)
	var depth := .051 if head else (.083 if trunk else .071) + .065*loose - .016*muscle
	var width := .32 if head else (.48 if trunk else .38) + .21*loose
	var gain := clampf(power,0.,1.37) * (1. - smoothstep(.124,.18,time))
	var spring := exp(-decay*time) * (cos(omega*time) + decay/omega*sin(omega*time))
	var lag := maxf(0.,time-.013)
	var crest := sin(omega*lag) * exp(-decay*lag) * gain * depth * (.34+.4*loose)
	var phase := width + time * (2.1 + 1.4*muscle)
	return Vector4(depth * spring * gain,1./(width*width),0. if head else crest,phase)
