extends RefCounted
## Composição visual na montagem da malha. Os seis pesos são contínuos,
## sem sorteio e sem substituir altura, alcance ou categoria do atleta.
## As alturas são centros de transição no editor, em centímetros.
const CENTER := {
	"F52":161., "F57":165., "F61":168., "F66":171.,
	"M57":165., "M61":169., "M66":174., "M70":177.,
	"M77":181., "M84":185., "M93":188., "M120":191.
}

static func profile(r: Rig2D) -> Dictionary:
	var f := r.face
	var a: Dictionary = f.get("anatomy", {})
	var age := smoothstep(26., 47., float(f.get("age",28)))
	var cm := clampf(float(f.get("stature_cm",178.)),140.,225.)
	var kg := clampf(float(f.get("weight_kg",77.)),38.,180.)
	var fat := AthleteAnatomy.fight_fat(f)
	var muscle := clampf(float(f.get("muscle",.5)) / (.80 if r.fem else 1.),0.,1.)
	var bmi := kg / pow(cm * .01,2.)
	var frame := clampf(float(f.get("build",.5)),0.,1.)
	# Porte relativo à categoria. Fora do MMA usamos a massa habitual.
	var mid := (165. + .46 * (kg - 60.)) if r.fem else (180. + .47 * (kg - 81.))
	var length := (cm - float(CENTER.get(r.division_id,mid))) / 10.
	var index := (bmi - (22.5 if r.fem else 25.)) / 4.
	var mass := (bmi * (1. - fat) - (18.5 if r.fem else 21.5)) / 4.
	var stock := clampf(.61 * length - .39 * index + .24 * (.5-frame),-1.,1.)
	# Aqui vale a gordura do dia da luta (`fight_fat`), já na escala de cada sexo.
	# Atleta de luta com 18% ainda mostra o músculo; a camada só cobre o corpo perto dos 30%.
	var pad := smoothstep(.172 if r.fem else .148,.35 if r.fem else .345,fat + .011*age)
	var lean := 1. - smoothstep(.140 if r.fem else .095,.215 if r.fem else .170,fat)
	var force := smoothstep(.46,.92,muscle + .13*mass + .09*(frame-.5))
	var dry := lean * (.50 + .50*muscle) * (1. - .66*force)
	var strong := force * (1. - .84*pad)
	var heavy := pad * (.79 + .21*smoothstep(-.65,.85,index))
	var long := smoothstep(.12,.98,stock) * (1. - .58*heavy)
	var compact := smoothstep(.12,.98,-stock) * (1. - .82*heavy)
	var sport := (1. - maxf(dry,maxf(strong,heavy))) * (1. - maxf(long,compact))
	var total := dry + sport + strong + heavy + long + compact
	var w := Vector3(dry + .54*sport + .83*long + .36*compact,
			strong + .46*sport + .17*long + .64*compact,heavy) / total
	var cut := clampf(.24 + .46*muscle + .24*lean + .15*float(a.get("cuts",0.)) - .07*age,0.,1.) * (1. - pad)
	# A espessura da pele acompanha a definição real, até zero. O volume
	# do peitoral e do deltoide permanece na malha sob o tecido adiposo.
	# Massa magra por altura separa o peso da gordura do porte muscular.
	var lean_mass := smoothstep(-.90,1.16,mass)
	# O sinal da diferença entre lados vem da ficha. Nada do gerador
	# aleatório da carreira é consumido durante a montagem ou a reprise.
	var seed_id := int(f.get("texture_seed",f.get("ink_seed",0)))
	var side := sin(float(seed_id % 4093)*1.728)
	return {"seco":dry/total, "atletico":sport/total, "forte":strong/total,
			"pesado":heavy/total, "longilineo":long/total, "compacto":compact/total,
			"relief":w, "pad":pad, "cut":cut, "skin_cut":cut, "lean_mass":lean_mass, "side":side, "age":age,
			"core":clampf((1. - smoothstep(.08,.72,pad)) * (.74 + .30*lean + .24*float(a.get("cuts",0.))),0.,1.),
			"arms":clampf(.92 + .16*strong - .10*long + .72*(float(a.get("biceps",1.))-1.),.64,1.25),
			"legs":clampf(.92 + .14*compact + .87*(float(a.get("quads",1.))-1.),.64,1.24),
			"back":clampf(.88 + .20*strong + .10*compact + .82*(float(a.get("lats",1.))-1.),.64,1.24)}
