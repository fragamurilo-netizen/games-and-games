extends RefCounted
## Deslocamentos relativos à guarda, em unidades de cabeça. Os dois palcos
## amostram o mesmo lance. A chegada de cada golpe é fixada pela fita.
var pelvis := Vector2.ZERO
var chest := Vector2.ZERO
var chin := Vector2.ZERO
var hips := 0.0
var shoulders := 0.0
var lateral := 0.0
var lean := 0.0
var sweep := 0.0
var protect := 0.0
var draw := 0.0
var arc := 0.0
var post := 0.0
var brake := 0.0


static func _pulse(p: float, a: float, b: float, c: float) -> float:
	return smoothstep(a,b,p)*(1.-smoothstep(b,c,p))


## A bacia acelera enquanto a canela ainda está dobrada. Perto do
## impacto o braço da perna livre vai para trás e a outra mão se fecha.
## Aceleração, frenagem e recuperação têm tempos independentes.
func strike(r: Rig2D, cue: Dictionary, lead: bool, blocked: bool, fatigue: float) -> void:
	var k := String(cue.k)
	var at := float(cue.at)
	var phase := float(cue.p)/at
	var back := maxf(0.,(float(cue.p)-at)/(1.-at))
	var straight := FightStage2D._straight_kick(k)
	var side := k.begins_with("chute_lateral")
	var axe := k == "chute_machado"
	var low: bool = cue.zone in ["legs","leg"]
	var high: bool = cue.zone == "head"
	var roundhouse := not (straight or side or axe)
	var snap := r.family() in ["karate","tkd","savate"] or k.ends_with("chicote")
	var thai := r.family() in ["thai","kyokushin"]
	var switch := k.ends_with("_troca")
	var feint: bool = k.begins_with("chute_pergunta") or cue.get("tecnica","") == "chute_brasileiro"
	var missed: bool = not blocked and not cue.hit
	var linked := bool(cue.get("linked",false))
	var effort := (1.-.27*fatigue)*(.88 if lead and not switch else 1.)
	var start := .06 if switch else (.27 if feint else .15)
	var fold := .32 if blocked else (.61 if missed else (.39 if snap or linked else .48))
	fold += .071*fatigue
	var free := 1.-smoothstep(.025 if blocked else .088,fold,back)
	var load := _pulse(phase,0.,.26,.55)*effort
	var turn := _pulse(phase,start,.78 if feint else .65,1.)*effort
	var reach := smoothstep(.4 if not feint else .67,.995,phase)*free*effort
	var rise := _pulse(phase,.29,.78,1.21)*effort
	# Só a inércia leva o tronco além do plano do alvo. Na canelada
	# defendida a bacia já recua quando o joelho volta a dobrar.
	var flow := _pulse(back,0.,.22 if missed else .135,fold+.09)*effort
	flow *= .09 if blocked else (1. if missed else (.3 if snap else .55))
	brake = _pulse(back,0.,.135,.39)*effort if blocked else 0.
	var ground := _pulse(back,.36,.71,.955)*clampf(r.inertia,.83,1.21)
	ground *= .42 if linked else 1.
	protect = smoothstep(.06,.45,phase)*(1.-smoothstep(.28,.83,back))
	var reset := _pulse(back,.11,fold,.94)*effort
	var speed := .23 if low else .30
	draw = _pulse(phase,.16,.52 if not feint else .63,.947)
	draw += _pulse(back,.009 if blocked else (.153 if missed else .052),speed+(.11 if missed else 0.),fold+.32)
	draw *= 1. if straight or side else (.59 if axe else (.94 if snap else .80))
	pelvis = Vector2(-.068*load-.127*brake,.105*load+.082*ground)
	chest = Vector2(-.096*load-.149*brake,.075*load+.071*ground)
	chin = Vector2(.06*reach,.051*protect)
	if roundhouse:
		var width := (1. if high else (.79 if not low else .56))*(1. if thai else (.60 if snap else .78))
		arc = turn*width
		# O quadril abre enquanto o tórax segura a direção do olhar.
		hips = .41*arc+.165*reach+.267*flow-.205*brake-.118*reset
		shoulders = -.204*arc-.091*reach-.18*flow+.118*reset
		lateral = .215*arc+.091*rise*width
		lean = -.167*rise*width-.168*arc+.116*flow
		var dip := .107*reach if low else 0.
		pelvis += Vector2(.11*arc+.105*reach-.069*flow,dip-.194*rise*width+.079*flow)
		chest += Vector2(-.21*arc-.089*reach+.287*flow,dip-.177*rise*width+.08*flow)
		sweep = (.98 if thai else (.66 if snap else .85))*(1.-.24*fatigue)
		sweep *= smoothstep(.52 if feint else .28,.94,phase)*free
		if not lead:
			var frame := _pulse(phase,.089,.51,.99)+.54*_pulse(back,.047,.316,.69)
			post = frame*(.88 if thai else (.54 if r.family() in ["kick","dutch"] else .21))*effort
	elif side:
		# Calcanhar empurrado pela bacia de perfil, com o peito
		# tomando a direção oposta durante a extensão.
		hips = .289*turn+.225*reach-.19*reset
		shoulders = -.19*turn-.117*reach
		pelvis += Vector2(.14*reach,-.093*rise)
		chest += Vector2(-.15*turn-.24*reach+.112*flow,.107*reach)
		lean = -.155*reach
		sweep = .525*free*smoothstep(.32,.94,phase)
	elif axe:
		hips = .144*turn-.135*reach
		chest += Vector2(-.243*rise+.17*reach,-.133*rise+.093*reach)
		pelvis.y -= .092*rise
		sweep = .41*free*smoothstep(.24,.91,phase)
	else:
		# Frontal e oblíquo. Quadril atrás do calcanhar, mãos altas.
		# O travão tem deslocamento próprio no gesto de contenção.
		var thrust := .055 if cue.get("tecnica","") == "chute_travao" else (.142 if low else .214)
		pelvis += Vector2(thrust*reach-.134*reset,.078*reach if low else -.093*rise)
		chest += Vector2(-.167*turn-.128*reach+.13*reset,.069*reach)
		hips = -.082*turn+.067*reach-.092*reset
		shoulders = -.115*reach
		lean = -.084*reach


## A distância de um circular baixo se mede pela canela, não pelos dedos.
## Projetar a bacia apenas se o golpe chegou e a coxa está além do arco.
static func low_step(r: Rig2D, pair: Dictionary, socket: Vector3) -> float:
	var m = pair.motion
	if m.landed and String(m.technique) == "chute_machado" and m.zone == "head" and pair.get("aim", {}).has("head"):
		# O calcanhar cai por cima da cabeça: a bacia entra o que falta para a perna esticada chegar lá.
		var crown: Vector3 = pair.aim.head - socket
		var leg: float = (r.thigh_length + r.shin_length) * m.u * 0.90
		var short := crown.x * r.dir - sqrt(maxf(0.0, leg * leg - crown.y * crown.y - crown.z * crown.z))
		return clampf(short, 0.0, 0.70 * m.u) * r.dir * smoothstep(0.18, 0.96, m.travel)
	if not m.landed or m.zone not in ["legs","leg"] or not String(m.technique).begins_with("chute_baixo"):
		return 0.
	var target: Dictionary = pair.get("aim",{})
	if not target.has("knee") or not target.has("hip"):
		return 0.
	var outer: Vector3 = target.knee.lerp(target.hip,.39)
	var reach: float = (r.thigh_length+.81*r.shin_length)*m.u
	var delta := outer-socket
	var along := sqrt(maxf(0.,reach*reach-delta.y*delta.y-delta.z*delta.z))
	var shortage := maxf(0.,delta.x*r.dir-along-.11*float(pair.foe_u))
	return minf(.65*m.u,shortage)*r.dir*smoothstep(.18,.96,m.travel)
