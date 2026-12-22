extends RefCounted
## Distribuição de tecidos no modelo, calculada uma vez por montagem.
## Os comprimentos e a estatura continuam pertencendo ao esqueleto.
## O treino desloca os volumes locais, sem recalcular a massa da ficha.
var contour: AthleteAnatomy.Contour
var age: float
var youth: float
var cut: float
var mass: float
var reach: float
var shoulders: float
var grip: float
var boxing: float
var kicks: float
var active: bool
var form: Dictionary


func _init(r: Rig2D) -> void:
	var face := r.face
	var stature := float(face.get("stature_cm",178.0))
	contour = AthleteAnatomy.Contour.new(face,stature)
	form = face.get("anatomy",{})
	active = r.outfit == "" or r.outfit == "walk"
	age = smoothstep(29.0,51.0,float(face.get("age",27)))
	youth = 1.0-smoothstep(18.0,25.0,float(face.get("age",27)))
	# Combinar peso em relação à altura com o peso absoluto impede que
	# dois atletas de mesmo IMC tenham exatamente o mesmo contorno.
	var division := clampf((float(face.get("weight_kg",77.0))-(67.0 if r.fem else 83.0))/34.0,-1.0,1.0)
	mass = 0.65*contour.bulk+0.35*division
	cut = clampf(contour.tone*(1.0-0.46*contour.soft)-0.095*age,0.0,1.0)
	var guard := r.guard.trim_prefix("mma_")
	var training := 0.62 if r.guard.begins_with("mma_") else 1.0
	grip = training if guard in ["wrestler","sambo","judo","greco","sumo"] else (0.76*training if guard == "bjj" else 0.0)
	boxing = training if guard == "boxe" else (0.56*training if guard in ["kick","dutch","thai"] else 0.0)
	kicks = training if guard in ["tkd","karate","capoeira","kyokushin","kick","thai","dutch"] else 0.0
	shoulders = clampf(float(form.get("shoulders",1.0)),0.87,1.14)
	reach = clampf((r.upper_arm+r.forearm-2.51)*3.2,-1.0,1.0)


func arm(t: float) -> float:
	var joint := exp(-pow((t-1.338)/0.189,2.0))
	var wrist := smoothstep(1.78,2.57,t)
	var peak := exp(-pow((t-0.707-float(form.get("bicep_peak",0.0)))/0.345,2.0))
	var deltoid := exp(-pow((t-0.189)/0.283,2.0))
	var lower := exp(-pow((t-1.741)/0.409,2.0))
	var lift := 0.041*mass+0.027*cut-0.024*reach-0.034*youth-0.025*age
	lift *= 1.0-wrist-joint
	lift += deltoid*(0.046*boxing+0.023*grip+0.31*(float(form.get("delts",1.0))-1.0))
	lift += peak*(0.036*grip+0.029*boxing+0.042*cut)
	lift += lower*(0.049*grip+0.56*(float(form.get("forearms",1.0))-1.0)-0.023)
	lift += wrist*(float(form.get("wrists",1.0))-1.0)*0.73
	return clampf(0.955+lift,0.816,1.127)


func leg(t: float) -> Vector3:
	var ankle := smoothstep(2.87,3.57,t)
	var lower := exp(-pow((t-2.48+float(form.get("calf_height",0.0))*2.1)/0.371,2.0))
	var thigh := exp(-pow((t-0.78)/0.647,2.0))
	var joint := exp(-pow((t-1.843)/0.255,2.0))
	var size := 0.966 + 0.029*mass + (0.026*cut-0.026*age)*(thigh+lower)
	size += 0.73*ankle*(float(form.get("ankles",1.0))-1.0)
	size += joint*(contour.joint-1.0)
	var calve := lower*((float(form.get("calves",1.0))-1.0)*0.77+0.057*kicks-0.013)
	var quads := thigh*((float(form.get("quads",1.0))-1.0)*0.57+0.049*kicks+0.021*grip)
	var rear := thigh*((float(form.get("hamstrings",1.0))-1.0)*0.73+0.041*grip)
	return Vector3(size+quads+0.22*calve,size+rear+calve,size+0.41*quads+0.34*rear+0.68*calve)
