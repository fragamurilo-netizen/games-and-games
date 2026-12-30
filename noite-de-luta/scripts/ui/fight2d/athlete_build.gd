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
	var fat := clampf(float(f.get("body_fat",.16)),.04,.65)
	var muscle := clampf(float(f.get("muscle",.5)) / (.80 if r.fem else 1.),0.,1.)
	var bmi := kg / pow(cm * .01,2.)
	var frame := clampf(float(f.get("build",.5)),0.,1.)
	# Porte relativo à categoria. Fora do MMA usamos a massa habitual.
	var mid := (165. + .46 * (kg - 60.)) if r.fem else (180. + .47 * (kg - 81.))
	var length := (cm - float(CENTER.get(r.division_id,mid))) / 10.
	var index := (bmi - (22.5 if r.fem else 25.)) / 4.
	var mass := (bmi * (1. - fat) - (18.5 if r.fem else 21.5)) / 4.
	var stock := clampf(.61 * length - .39 * index + .24 * (.5-frame),-1.,1.)
	# O campo bf da ficha é um controle visual. FaceGen já o converte
	# para a escala de cada sexo antes de chegar ao rig.
	# Atleta de luta com 18% ainda mostra o músculo; a camada só cobre o corpo perto dos 30%.
	var pad := smoothstep(.172 if r.fem else .148,.35 if r.fem else .345,fat + .011*age)
	var lean := 1. - smoothstep(.150 if r.fem else .112,.250 if r.fem else .215,fat)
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


## Conserva a régua de fotos e os eixos alterados à mão. A solução conjunta
## de HumanFit compensa o peso nas demais medidas e na profundidade.
static func targets(r: Rig2D, values: PackedFloat32Array) -> void:
	if r.face.get("anatomy",{}).has("medida") or r.outfit not in ["","walk"]:
		return
	var b := profile(r)
	var elongated: float = b.longilineo
	var compact: float = b.compacto
	var strong: float = b.forte
	var soft: float = b.pad
	var dry: float = b.seco
	var a: Dictionary = r.face.anatomy
	var bones := float(a.get("shoulders",1.)) - 1.
	var wide := .015*compact + .029*strong - .041*elongated
	var mid: float = .047*compact - .024*dry - .034*elongated + .016*b.age
	var socket := values[0]
	var chest := values[1]
	var waist := values[2]
	var hips := values[3]
	var arm := values[4]
	var thigh := values[5]
	var calf := values[6]
	var neck := values[7]
	# A largura é raio em unidades de cabeça. Ombro mede a articulação,
	# sem o raio do braço. A cintura inclui os oblíquos e os flancos.
	if r.fem:
		socket = clampf(.46*socket + .54*(.641+.30*bones+wide),.618,.792)
		chest = clampf(.58*chest + .42*(.671+wide+.040*soft),.584,.808)
		hips = clampf(.48*hips + .52*(.752+.032*compact+.065*soft-.048*elongated),.661,.879)
		waist = clampf(.45*waist + .55*(.579+mid+.150*soft),.515,.818)
		waist = maxf(waist,hips*(.772+.063*soft+.019*compact))
		arm *= .907 + .048*strong - .025*elongated + .013*compact
		thigh *= .954 + .029*compact - .014*elongated
		neck *= .972 + .045*strong
	else:
		socket = clampf(.52*socket + .48*(.697+.34*bones+wide),.675,.886)
		chest = clampf(.51*chest + .49*(.778+wide+.075*soft+.048*b.lean_mass),.614,.954)
		hips = clampf(.71*hips + .29*(.694+.049*compact+.115*soft),.606,.92)
		waist = clampf(.51*waist + .49*(.636+mid+.232*soft),.545,1.01)
		waist = maxf(waist,chest*(.812+.16*soft+.031*compact-.012*dry))
		# A composição já inclui a massa magra. Reaplicá-la inteira a
		# braços e coxas faz o peso pesado ganhar o mesmo volume distal
		# de um atleta com o mesmo peso e pouca gordura.
		arm *= .973 + .036*strong + .018*compact - .034*elongated - .073*soft
		thigh *= .956 + .037*strong + .025*compact - .012*elongated - .031*soft
		neck *= .994 + .038*compact - .032*elongated
	calf *= .992 + .023*compact - .030*elongated
	# A largura da ficha é um raio médio. Pequenas diferenças ao quadrado
	# representam muito volume, sobretudo nas duas coxas. Moderar os extremos
	# progressivamente, sem igualar o atleta forte e o longilíneo.
	var fore := values[8] * arm / maxf(.01,values[4])
	var frame := clampf(float(r.face.get("build",.5)),0.,1.)
	var load := .014 * compact + .013 * strong + .009 * soft - .010 * elongated
	var upper_ref := (.176 if r.fem else .191) + .025 * frame + load + .014*strong
	var thigh_ref := (.349 if r.fem else .338) + .038 * frame + load
	var calf_ref := (.203 if r.fem else .211) + .022 * frame + .46 * load
	var fore_ref := (.151 if r.fem else .166) + .020 * frame + .48 * load + .005*strong
	arm = _taper(arm,upper_ref,.62)
	thigh = _taper(thigh,thigh_ref,.61 if r.fem else .59)
	calf = _taper(calf,calf_ref,.74 if r.fem else .62)
	fore = minf(_taper(fore,fore_ref,.53),arm*.89)
	# Compensar parte da seção no tronco e deixar o ajuste de massa
	# distribuir o restante em profundidade, sem engrossar as articulações.
	var recovery := maxf(0.,values[5]-thigh) + .54*maxf(0.,values[4]-arm)
	chest += minf(.049, .57*recovery)
	waist += minf(.032, .29*recovery)
	hips += minf(.018, .16*recovery)
	var desired := [socket,chest,waist,hips,arm,thigh,calf,neck,fore]
	var axes := ["shoulders","ribs","waist","hips","upper","lower","calves","neck_width","forearms"]
	for i in axes.size():
		if not r.body_edits.has(axes[i]):
			values[i] = desired[i]


static func _taper(radius: float, reference: float, gain: float) -> float:
	var extra := maxf(0.,radius-reference)
	return radius * .978 - extra * gain * smoothstep(0.,.030,extra)
