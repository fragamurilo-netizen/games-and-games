class_name AthleteAnatomy
extends RefCounted
## Marcos de um adulto em unidades de cabeça, compartilhados pela pesagem e pelo rig.
## Altura escala o esqueleto inteiro; envergadura resolve só o alcance entre os ombros.
const REFERENCE_HEADS := 7.25

# Larguras e volumes independentes, antes da escala de massa. Cada indivíduo mistura bases.
const BASES := [
	{"chest":0.79,"waist":0.58,"hips":0.66,"arm":0.22,"thigh":0.34,"calf":0.22,"neck":0.25},
	{"chest":0.89,"waist":0.65,"hips":0.72,"arm":0.28,"thigh":0.40,"calf":0.25,"neck":0.29},
	{"chest":0.98,"waist":0.78,"hips":0.80,"arm":0.33,"thigh":0.44,"calf":0.28,"neck":0.33},
	{"chest":0.97,"waist":0.94,"hips":0.88,"arm":0.34,"thigh":0.46,"calf":0.28,"neck":0.34},
]

const FEMALE_BASES := [
	{"chest":0.72,"waist":0.55,"hips":0.70,"arm":0.19,"thigh":0.35,"calf":0.21,"neck":0.23},
	{"chest":0.81,"waist":0.64,"hips":0.77,"arm":0.25,"thigh":0.42,"calf":0.25,"neck":0.26},
	{"chest":0.90,"waist":0.77,"hips":0.86,"arm":0.29,"thigh":0.46,"calf":0.27,"neck":0.29},
	{"chest":0.94,"waist":0.90,"hips":0.94,"arm":0.31,"thigh":0.49,"calf":0.28,"neck":0.31},
]

static func composition(face: Dictionary, height_cm: float) -> Dictionary:
	var a: Dictionary = face.anatomy
	var mus := clampf(float(face.get("muscle",0.5)),0,1)
	var fat := clampf(float(face.get("body_fat",0.16)),0.04,0.65)
	var frame := clampf(float(face.get("build",0.5)),0,1)
	var soft := smoothstep(0.15,0.55,fat)
	var weights := PackedFloat32Array([(1-mus)*(1-soft),mus*(1-soft),frame*mus*0.7,soft])
	var sum := 0.0
	for w in weights:
		sum += w
	var mass := float(face.get("weight_kg",77.0))
	var bmi := mass/pow(maxf(1.4,height_cm/100.0),2)
	var scale := clampf(sqrt(bmi/(22.0+mus*3.0+fat*4.0)),0.80,1.25)
	var out := {}
	var bases: Array = FEMALE_BASES if bool(face.get("fem",false)) else BASES
	for key: String in bases[0]:
		var value := 0.0
		for i in bases.size():
			value += float(bases[i][key])*weights[i]/maxf(0.001,sum)
		out[key] = value*scale
	out.chest *= a.chest
	out.waist *= a.abdomen
	out.hips *= a.hips
	out.arm *= a.upper
	out.thigh *= a.lower
	out.calf *= lerpf(1.0,float(a.lower),0.6)
	out["weights"] = weights
	return out

static func measure(face: Dictionary, height_cm: float, reach_cm: float) -> Dictionary:
	var a: Dictionary = face.anatomy
	var fem := bool(face.get("fem",false))
	var heads := clampf(REFERENCE_HEADS + (a.torso-1.0)*0.65,7.0,7.5)
	var neck := clampf(0.18+(a.neck-1.0)*0.16-float(face.get("trap",0))*0.035,0.12,0.23)
	var shoulder_y := 1.0+neck+0.12
	var shoulder_span := clampf((2.15 if fem else 2.3)*a.shoulders,1.85 if fem else 2.0,2.3 if fem else 2.5)
	var volumes := composition(face,height_cm)
	var arm_radius: float = volumes.arm
	var socket_span: float = shoulder_span-arm_radius*2.05
	var crotch := heads*0.5
	var hip := crotch-0.16
	var ankle := heads-0.20
	var leg := ankle-hip
	var thigh := leg*clampf(0.51+a.leg_split*0.12,0.48,0.54)
	var reach := heads*(reach_cm/height_cm if reach_cm>0 and height_cm>0 else 1.0)
	var arm := clampf((reach-socket_span)*0.5-0.30,2.05,2.85)
	var upper_arm := arm*clampf(0.53+a.arm_split*0.10,0.50,0.56)
	return {"heads":heads,"neck":neck,"shoulder_y":shoulder_y,"shoulder_span":shoulder_span,
		"socket_span":socket_span,"arm_radius":arm_radius,"crotch":crotch,"hip":hip,
		"waist":hip-0.78,"chest":shoulder_y+0.56,"ankle":ankle,"knee":hip+thigh,
		"torso":hip-1.0-neck,"thigh":thigh,"shin":leg-thigh,
		"upper_arm":upper_arm,"forearm":arm-upper_arm,"hand":0.30,"foot":1.0,
		"unit_cm":height_cm/heads,"volumes":volumes}
