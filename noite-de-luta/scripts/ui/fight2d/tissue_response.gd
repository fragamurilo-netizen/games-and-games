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


## X e Y são a fração da força que age na normal e a distância percorrida
## sobre a pele, em dm. Z alonga o contato e W regula a largura transversal.
static func contact(age: float, power: float, kind: String, technique: String, boxing: bool) -> Vector4:
	var glance := kind == "glance"
	var shin := technique.begins_with("chute") and not FightStage2D._straight_kick(technique) and not technique.begins_with("chute_lateral")
	var point := technique.begins_with("cotovel") or technique.begins_with("joelh")
	var normal := .37 if glance else (.70 if kind == "damped" else 1.)
	var width := .79 if point else (.88 if shin else (1.16 if boxing else 1.))
	# A luva grande distribui pressão, a canela deixa uma faixa e o
	# cotovelo uma depressão mais localizada. Acelerar o vídeo não altera a curva.
	var stretch := .76 if shin else (.34 if boxing else .18)
	var path := .19 if glance else (.062 if shin else .041)
	var slide := path * smoothstep(0.,.046,age) * clampf(power,0.,1.2)
	return Vector4(normal * (1.11 if point else (.86 if boxing else 1.)), slide,
		minf(.84,stretch + (.4 if glance else 0.)), width)


## A rotação da cabeça já é dada pela animação do pescoço. Aqui o ponto
## corre apenas pela curva da mandíbula, da maçã ou do tórax do molde.
static func surface(zone: String, pt: Vector2, flank: float, arc: float) -> Vector3:
	var angle := lerpf(.24,.89,arc) + .32 * (1. - smoothstep(.04,.53,pt.x))
	if zone == "head":
		var y := clampf(7.22 + pt.y*1.91,6.55,7.79)
		var jaw := 1. - smoothstep(6.57,7.08,y)
		var z := .73 * sin(angle) * (1. - .18*jaw)
		return Vector3(1.52 - .34*z - .53*z*z, y, flank*z)
	var y := clampf(3.4 + pt.y*2.1,2.12,5.18)
	var front := 1.48 + .1*smoothstep(2.25,3.50,y) - .45*smoothstep(3.81,5.1,y)
	return Vector3(.28 + (front - .28) * cos(angle), y, flank*1.35*sin(angle))
