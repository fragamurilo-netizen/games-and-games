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
	var pad := smoothstep(.144 if r.fem else .115,.30 if r.fem else .297,fat + .011*age)
	var lean := 1. - smoothstep(.135 if r.fem else .093,.218 if r.fem else .175,fat)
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
	# Quem luta profissionalmente tem peito, ombro e costas desenhados mesmo com gordura por cima:
	# `skin_cut` põe esse piso só no material. A definição medida (`cut`) continua a da ficha.
	# O sinal da diferença entre lados vem da ficha. Nada do gerador
	# aleatório da carreira é consumido durante a montagem ou a reprise.
	var seed_id := int(f.get("texture_seed",f.get("ink_seed",0)))
	var side := sin(float(seed_id % 4093)*1.728)
	return {"seco":dry/total, "atletico":sport/total, "forte":strong/total,
			"pesado":heavy/total, "longilineo":long/total, "compacto":compact/total,
			"relief":w, "pad":pad, "cut":cut, "skin_cut":maxf(cut,.40 + .16*muscle - .13*pad), "side":side, "age":age,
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
	var wide := .021*compact + .034*strong - .033*elongated
	var mid: float = .055*compact - .032*dry - .036*elongated + .013*b.age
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
		socket = clampf(.46*socket + .54*(.671+.34*bones+wide),.618,.792)
		chest = clampf(.58*chest + .42*(.671+wide+.040*soft),.584,.808)
		hips = clampf(.48*hips + .52*(.769+.025*compact+.050*soft-.034*elongated),.661,.879)
		waist = clampf(.45*waist + .55*(.567+mid+.145*soft),.515,.818)
		waist = maxf(waist,hips*(.735+.082*soft))
		arm *= .914 + .057*strong - .045*elongated + .028*compact
		thigh *= .98 + .044*compact - .038*elongated
		neck *= .972 + .045*strong
	else:
		socket = clampf(.52*socket + .48*(.725+.33*bones+wide),.675,.886)
		chest = clampf(.66*chest + .34*(.747+wide+.079*soft),.614,.954)
		hips = clampf(.71*hips + .29*(.694+.049*compact+.115*soft),.606,.92)
		waist = clampf(.51*waist + .49*(.643+mid+.205*soft),.545,1.01)
		waist = maxf(waist,chest*(.787+.16*soft+.032*compact))
		arm *= 1. + .061*strong + .025*compact - .051*elongated - .026*soft
		thigh *= 1. + .04*strong + .046*compact - .042*elongated
		neck *= 1. + .052*compact - .035*elongated
		# Lutador de elite na transmissão: trapézio, ombro e braço pesam mais que a cintura.
		socket *= 1.022
		chest *= 1.028
		arm *= 1.085
		neck *= 1.105
		waist *= .985
	calf *= 1. + .03*compact - .047*elongated
	# A largura da ficha é um raio médio. Pequenas diferenças ao quadrado
	# representam muito volume, sobretudo nas duas coxas. Moderar os extremos
	# progressivamente, sem igualar o atleta forte e o longilíneo.
	var fore := values[8] * arm / maxf(.01,values[4])
	var frame := clampf(float(r.face.get("build",.5)),0.,1.)
	var load := .020 * compact + .012 * strong + .015 * soft - .012 * elongated
	var upper_ref := (.177 if r.fem else .201) + .028 * frame + load
	var thigh_ref := (.355 if r.fem else .342) + .044 * frame + load
	var calf_ref := (.203 if r.fem else .211) + .022 * frame + .46 * load
	var fore_ref := (.147 if r.fem else .161) + .017 * frame + .45 * load
	arm = _taper(arm,upper_ref,.55)
	thigh = _taper(thigh,thigh_ref,.60 if r.fem else .51)
	calf = _taper(calf,calf_ref,.74 if r.fem else .62)
	fore = minf(_taper(fore,fore_ref,.49),arm*.89)
	# Compensar parte da seção no tronco e deixar o ajuste de massa
	# distribuir o restante em profundidade, sem engrossar as articulações.
	var recovery := maxf(0.,values[5]-thigh) + .54*maxf(0.,values[4]-arm)
	chest += minf(.040, .51*recovery)
	waist += minf(.030, .32*recovery)
	hips += minf(.022, .23*recovery)
	var desired := [socket,chest,waist,hips,arm,thigh,calf,neck,fore]
	var axes := ["shoulders","ribs","waist","hips","upper","lower","calves","neck_width","forearms"]
	for i in axes.size():
		if not r.body_edits.has(axes[i]):
			values[i] = desired[i]


static func _taper(radius: float, reference: float, gain: float) -> float:
	var extra := maxf(0.,radius-reference)
	return radius * .978 - extra * gain * smoothstep(0.,.030,extra)
