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


## Compartilha a ativação filtrada do Rig2D (inclusive sua latência na
## volta à guarda). Poses de retrato não têm histórico: o encurtamento
## dos segmentos ainda recruta os ventres em isometria. Valores por
## lado anatômico, jamais por lado da câmera.
static func recruitment(r: Rig2D, side: int, elbow: float, knee: float, reach: float, support: float, lift: float) -> Vector4:
	if r.ko:
		return Vector4.ZERO
	var near := (side == 0) == (r.dir > 0.)
	var activity := Vector4.ZERO
	for k in 4:
		var name: String = Rig2D.MUSCLES[2*k + (0 if near else 1)]
		activity[k] = clampf(float(r.pose.get(name, 0.)), 0., 1.)
	var effort := clampf(r.effort,0.,1.)
	var tone := 1. - .31*clampf(r.winded,0.,1.)
	var posture := Vector4(
		elbow * (.64 + .25*effort),
		reach * (1. - .85*elbow) * (.69 + .29*effort),
		(.23 + .52*knee + .22*effort) * support + .52 * lift * (1. - knee),
		knee * (.38 + .32*lift + .24*effort))
	# Não somar duas vezes o mesmo esforço projetado em 2D e 3D.
	return activity + (Vector4.ONE - activity) * (posture * tone)


## Segunda camada, abaixo da pele. A massa muscular cede mais tarde,
## desloca a vizinhança e traciona a pele na direção da luva. O cálculo
## direto evita um estado por vértice que divergiria ao rebobinar.
## xy = compressão ampla e compensação periférica, z = cisalhamento,
## w = inverso da largura ao quadrado (dm). O rosto usa somente pulse.
static func deep_pulse(zone: String, age: float, power: float, fat: float, strength: float, brace: float) -> Vector4:
	if age <= 0. or age >= .18 or power <= 0. or zone == "head":
		return Vector4.ZERO
	var trunk := zone == "body"
	var calf := zone == "calf"
	var tone := clampf(.49*strength + .51*brace,0.,1.)
	var free := clampf(.46 + .54*fat - .43*tone,0.,1.)
	var mass := (.88 if calf else (1.16 if trunk else 1.)) * (.7 + .65*free)
	var omega := (48. if calf else (39. if trunk else 44.)) / sqrt(mass)
	var decay := 17. + 10.*tone
	var energy := clampf(power,0.,1.35) * (1. - smoothstep(.126,.18,age))
	var gain := (.071 if trunk else (.042 if calf else .056)) * energy * mass
	var sink := gain * sin(omega*age) * exp(-decay*age)
	var lag := maxf(0.,age-.009)
	var edge := .53 * gain * sin(omega*lag) * exp(-decay*lag)
	var shear := .76 * gain * sin(1.27*omega*age) * exp(-.84*decay*age)
	var width := (.73 if trunk else (.46 if calf else .57)) + .22*free + .94*age
	return Vector4(sink,edge,shear,1./(width*width))
