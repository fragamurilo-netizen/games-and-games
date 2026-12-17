extends RefCounted
## Proporções e esqueleto do corpo gerado. As alturas dos pontos do corpo (queixo, ombro, axila,
## peito, cintura, quadril, gancho, joelho, tornozelo, cotovelo, pulso) seguem tabelas por idade
## (um bebê tem a cabeça com 1/4 da altura; um adulto, 1/7,5) e mudam com o sexo na puberdade, com
## os genes da pessoa (perna, braço, pescoço, ombros, quadril) e com a idade (cifose do idoso).
## Tudo em metros, pés em y = 0, frente +Z, esquerda da pessoa +X.

const Bn = preload("res://scripts/actors/body/bones.gd")
const Anat = preload("res://scripts/actors/body/anatomy.gd")

const AGES := [1.0, 3.0, 6.0, 10.0, 14.0, 18.0]
## frações da altura por idade (masculino; o feminino ajusta pela puberdade)
const LM := {
	"chin": [0.755, 0.8, 0.82, 0.839, 0.854, 0.861],
	"neck": [0.735, 0.775, 0.795, 0.815, 0.828, 0.836],
	"shoulder": [0.71, 0.75, 0.773, 0.792, 0.805, 0.814],
	"armpit": [0.655, 0.695, 0.715, 0.735, 0.747, 0.755],
	"chest": [0.62, 0.655, 0.675, 0.695, 0.71, 0.718],
	"underbust": [0.595, 0.63, 0.648, 0.665, 0.68, 0.687],
	"ribs": [0.575, 0.605, 0.62, 0.638, 0.65, 0.655],
	"waist": [0.53, 0.56, 0.578, 0.592, 0.602, 0.606],
	"iliac": [0.49, 0.52, 0.54, 0.555, 0.563, 0.567],
	"hip": [0.44, 0.475, 0.497, 0.513, 0.522, 0.527],
	"crotch": [0.38, 0.415, 0.44, 0.458, 0.467, 0.47],
	"knee": [0.205, 0.24, 0.262, 0.276, 0.283, 0.285],
	"ankle": [0.048, 0.045, 0.043, 0.041, 0.04, 0.04],
	"elbow": [0.555, 0.585, 0.603, 0.617, 0.625, 0.63],
	"wrist": [0.41, 0.44, 0.458, 0.472, 0.48, 0.485],
	"acromion": [0.118, 0.114, 0.109, 0.107, 0.109, 0.111],
	"hip_x": [0.062, 0.058, 0.055, 0.053, 0.052, 0.05],
}


static func _lm(key: String, age: float) -> float:
	var v: Array = LM[key]
	if age <= AGES[0]:
		return v[0]
	for i in AGES.size() - 1:
		if age <= AGES[i + 1]:
			var t: float = (age - AGES[i]) / (AGES[i + 1] - AGES[i])
			t = t * t * (3.0 - 2.0 * t) * 0.35 + t * 0.65
			return lerpf(v[i], v[i + 1], t)
	return v[v.size() - 1]


## Gordura logo abaixo da pele (m) para a gordura g (0 a 1), relativa a um corpo "normal" (0,3).
static func fat(H: float, g: float, mult := 1.0) -> float:
	var f := func(x: float) -> float: return 0.045 * x * x + 0.02 * x
	return H * (float(f.call(g)) - float(f.call(0.3))) * mult


static func proportions(p: Dictionary) -> Dictionary:
	var H := float(p.get("altura", 1.72))
	var age := float(p.get("idade", 30))
	var fem := 1.0 if p.get("sexo", "m") == "f" else 0.0
	var d := Anat.derive(p)
	var b: Dictionary = d["corpo"]
	var fc: Dictionary = d["rosto"]
	var g := float(b["gordura"])
	var mu := float(b["musculo"])
	var fdev := fem * smoothstep(9.5, 16.5, age)
	var mdev := (1.0 - fem) * smoothstep(11.5, 18.5, age)
	var dev := fdev + mdev
	var old := smoothstep(55.0, 88.0, age)
	var kyph := clampf(float(b.get("postura", 0.1)) * 0.6 + old * 0.75, 0.0, 1.0)
	var j := {}
	j["H"] = H
	j["age"] = age
	j["fem"] = fem
	j["fdev"] = fdev
	j["mdev"] = mdev
	j["dev"] = dev
	j["kid"] = 1.0 - smoothstep(2.0, 13.0, age)
	j["baby"] = 1.0 - smoothstep(1.0, 4.0, age)
	j["mat"] = clampf((age - 4.0) / 14.0, 0.0, 1.0)
	j["old"] = old
	j["kyph"] = kyph
	j["wt"] = g
	j["mu"] = mu * clampf((age - 3.0) / 15.0, 0.25, 1.0)
	j["b"] = b
	j["f"] = fc
	j["textura"] = d["textura"]
	# alturas da tabela
	var y := {}
	for k: String in LM:
		y[k] = _lm(k, age)
	# o feminino adulto: gancho um pouco mais baixo, ombros estreitos, quadril largo
	y["crotch"] -= 0.005 * fem
	y["hip"] -= 0.004 * fem
	y["acromion"] -= 0.01 * fdev
	y["hip_x"] += 0.005 * fdev
	y["chin"] += 0.001 * fdev
	# genes: comprimento da perna (o tronco compensa), braço, pescoço, cabeça
	var lf := 1.0 + 0.025 * float(b["perna"])
	var hip0: float = y["hip"]
	var chin0: float = y["chin"]
	var hs := float(b["cabeca"])
	y["chin"] = 1.0 - (1.0 - chin0) * (1.0 + 0.035 * hs)
	for k: String in ["crotch", "hip", "knee"]:
		y[k] = float(y[k]) * lf
	for k: String in ["iliac", "waist", "ribs", "underbust", "chest", "armpit", "shoulder", "neck", "elbow", "wrist"]:
		var t := (float(y[k]) - hip0) / (chin0 - hip0)
		y[k] = lerpf(float(y["hip"]), float(y["chin"]), t)
	var ar := 1.0 + 0.035 * float(b["braco"])
	y["elbow"] = float(y["shoulder"]) - (float(y["shoulder"]) - float(y["elbow"])) * ar
	y["wrist"] = float(y["shoulder"]) - (float(y["shoulder"]) - float(y["wrist"])) * ar
	var ng := float(b["pescoco"])
	y["neck"] -= 0.007 * ng
	y["shoulder"] -= 0.005 * ng
	# cifose: ombros, pescoço e cabeça descem e vão para a frente
	for k: String in ["shoulder", "neck", "chin", "armpit"]:
		y[k] = float(y[k]) - 0.012 * kyph
	y["acromion"] *= 1.0 + 0.07 * float(b["ombros"])
	y["acromion"] += 0.006 * (mu - 0.35) * dev
	y["hip_x"] *= 1.0 + 0.06 * float(b["quadril"])
	for k: String in y:
		if k in ["acromion", "hip_x"]:
			j[k] = float(y[k]) * H
		else:
			j[k] = float(y[k]) * H
	j["head_h"] = H - float(j["chin"])
	j["sh_x"] = float(j["acromion"]) - 0.014 * H
	# gente gorda descansa os braços e as pernas mais abertos
	var hip_w := H * (0.1 + 0.011 * fdev) + fat(H, g, 0.6 + 1.1 * (1.0 - float(b["androide"]))) + 0.012 * H * float(b["quadril"])
	var waist_w := H * lerpf(0.088, 0.08, fdev) + fat(H, g, 0.8 + 0.7 * float(b["androide"]))
	var arm_r := 0.024 * H * (1.0 + maxf(g - 0.3, 0.0) * 0.8)
	j["elbow_x"] = maxf(float(j["sh_x"]) + 0.016 * H, waist_w + arm_r + 0.003 * H)
	j["wrist_x"] = maxf(float(j["sh_x"]) + 0.024 * H, hip_w + 0.016 * H)
	j["hip_x"] = float(j["hip_x"]) + 0.012 * H * maxf(g - 0.5, 0.0)
	# compatibilidade com quem já lia estas chaves
	j["bw"] = 1.0 + (g - 0.4) * 0.9
	j["bm"] = 1.0 + (float(j["mu"]) - 0.3) * 0.8
	j["child_w"] = lerpf(0.88, 1.0, float(j["mat"]))
	return j


## Posição de descanso (no corpo) dos 19 ossos principais.
static func joint_positions(j: Dictionary) -> Array:
	var H: float = j["H"]
	var k: float = j["kyph"]
	var sx: float = j["sh_x"]
	var g: Array = []
	g.resize(Bn.MAIN)
	g[Bn.RAIZ] = Vector3(0, float(j["hip"]) + 0.02 * H, 0)
	g[Bn.COLUNA] = Vector3(0, j["waist"], -0.008 * H)
	g[Bn.PEITO] = Vector3(0, j["chest"], (-0.004 + 0.012 * k) * H)
	g[Bn.PESCOCO] = Vector3(0, j["neck"], (-0.01 + 0.03 * k) * H)
	g[Bn.CABECA] = Vector3(0, float(j["chin"]) + 0.01 * H, (-0.004 + 0.042 * k) * H)
	for s: int in [1, -1]:
		var o := Bn.OMBRO_E if s == 1 else Bn.OMBRO_D
		var zs := (-0.006 + 0.018 * k) * H
		g[o] = Vector3(0.025 * H * s, float(j["shoulder"]) - 0.005 * H, zs)
		g[o + 1] = Vector3(sx * s, float(j["shoulder"]) - 0.014 * H, zs)
		g[o + 2] = Vector3(float(j["elbow_x"]) * s, j["elbow"], zs - 0.006 * H)
		g[o + 3] = Vector3(float(j["wrist_x"]) * s, j["wrist"], zs + 0.006 * H)
		var c := Bn.COXA_E if s == 1 else Bn.COXA_D
		var hx: float = j["hip_x"]
		g[c] = Vector3(hx * s, j["hip"], 0.0)
		g[c + 1] = Vector3(hx * 0.9 * s, j["knee"], 0.004 * H)
		g[c + 2] = Vector3(hx * 0.88 * s, j["ankle"], -0.004 * H)
	return g
