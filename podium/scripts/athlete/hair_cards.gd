class_name HairCards
extends RefCounted
## Penteados em fitas de fios (assets/humanos/makehuman/cabelos, por tools/content/gerar_cabelo.py). As fitas são presas
## aos triângulos da cabeça, então acompanham o rosto de cada um; o desenho dos fios é de fios.gdshader.

const Bn = preload("res://scripts/athlete/bones.gd")

## Penteados que balançam (HairSim). fitas: [quantas, pontos por fita] do rabo ou da trança, que são as últimas do arquivo.
## solto: altura em que o cabelo se solta da cabeça, a partir do olho e num corpo de 1,75 m; ponta: só o fim da fita.
## limite: até onde o cabelo solto sai do lugar, em partes da distância até a raiz.
## rigidez: puxão de volta à forma, da raiz à ponta; segura: parte do peso que o penteado já aguenta em repouso.
const SWING := {
	"rabo": {"fitas": [190, 13], "pontos": 6, "ar": 0.17, "dobra": 26.0, "grossura": 0.020, "rigidez": [0, 230, 70, 18, 6, 2], "segura": [0, 0.9, 0.6, 0.25, 0.05, 0]},
	"rabo_alto": {"fitas": [190, 13], "pontos": 6, "ar": 0.17, "dobra": 26.0, "grossura": 0.020, "rigidez": [0, 230, 70, 18, 6, 2], "segura": [0, 0.9, 0.6, 0.25, 0.05, 0]},
	"tranca": {"fitas": [45, 34], "pontos": 6, "ar": 0.075, "dobra": 130.0, "grossura": 0.013, "rigidez": [0, 260, 90, 30, 10, 4], "segura": [0, 0.9, 0.6, 0.25, 0.05, 0]},
	"longo": {"solto": -0.030, "pontos": 5, "ar": 0.15, "grossura": 0.006, "limite": 0.80, "rigidez": [0, 480, 200, 85, 45], "segura": [0, 1, 1, 0.9, 0.8]},
	"chanel": {"solto": 0.005, "pontos": 4, "ar": 0.09, "grossura": 0.004, "limite": 0.42, "rigidez": [0, 640, 400, 280], "segura": [0, 1, 1, 1]},
	"medio": {"solto": 0.045, "pontos": 3, "ar": 0.07, "grossura": 0.004, "limite": 0.30, "rigidez": [0, 520, 340], "segura": [0, 1, 1]},
	"nago": {"ponta": 0.79, "pontos": 3, "ar": 0.06, "grossura": 0.004, "limite": 0.60, "rigidez": [0, 300, 160], "segura": [0, 0.8, 0.5]},
}


## Cortes curtos, cachos e coques. O miolo fica preso ao couro e a
## superfície responde com três molas. Valores em N/kg/m, mm e arrasto.
const SPRINGS := {
	"taper_baixo":Vector3(3700, 6, 0.08), "risca_curva":Vector3(2970, 7, 0.11), "franja_partida":Vector3(2080, 9, 0.14),
	"afro_taper":Vector3(2020, 10, 0.11), "cachos_moicano":Vector3(1570, 15, 0.16), "coque_no":Vector3(2110, 10, 0.08),
	"topo_plano":Vector3(1950, 10, 0.13), "afro_lateral":Vector3(1050, 16, 0.19),
	"cachos_laterais":Vector3(1150, 16, 0.15), "coque_leque":Vector3(1650, 12, 0.12),
	"ivy":Vector3(3400, 6, 0.10), "frances":Vector3(3150, 6, 0.11), "quiff":Vector3(1860, 11, 0.15),
	"crop": Vector3(3500, 5, 0.10), "pompa": Vector3(2170, 9, 0.14),
	"burst": Vector3(1490, 13, 0.15), "franja_cacheada": Vector3(1140, 16, 0.18),
	"coques_duplos": Vector3(1450, 12, 0.12), "cortina": Vector3(1670, 11, 0.15),
	"moicano": Vector3(2450, 8, 0.12), "crespo_fade":Vector3(1630, 11, 0.14), "halo":Vector3(860, 18, 0.19),
	"curto": Vector3(4700, 3, 0.09), "social": Vector3(4100, 4, 0.10),
	"franjinha": Vector3(2450, 8, 0.14), "escovado": Vector3(2800, 7, 0.12),
	"coque": Vector3(1900, 10, 0.08), "coque_baixo": Vector3(2250, 8, 0.08),
	"afro": Vector3(960, 17, 0.17), "cacheado": Vector3(1300, 14, 0.16),
	"crespo_alto": Vector3(1120, 16, 0.17), "crespo_curto": Vector3(2350, 8, 0.13),
}


## Uma mola para cada têmpora e outra no topo. Amostra o centro dos
## próprios fios para levar em conta o corte e o volume escolhido pelo jogador.
static func _springs(style: String, cut: String, pos: PackedVector3Array, cu: PackedFloat32Array, hd: Vector3, scale: float) -> Dictionary:
	var cfg: Vector3 = SPRINGS.get(cut, SPRINGS[style])
	var bun := style == "coque" or style == "coque_baixo"
	var nodes := PackedVector3Array()
	var sums := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	var mass := PackedFloat32Array([0, 0, 0])
	for i in range(0, pos.size(), 2):
		var q := (pos[i] + pos[i + 1]) * 0.5
		var d := (q - hd) / scale
		var j := i * 4
		var free := smoothstep(0.02, 0.93, cu[j + 1]) * lerpf(0.33, 1.0, cu[j + 2])
		if cut == "coques_duplos":
			free = smoothstep(0.116, 0.177, d.y) * smoothstep(0.013, 0.052, absf(d.x))
		elif bun:
			free = smoothstep(0.093, 0.144, -d.z)
		var side := clampf(1.0 + d.x / (0.04 if bun else 0.074), 0.0, 2.0)
		var weight := 1.0 + roundf(free * 4000.0) + 0.49 * side
		cu[j + 3] = weight
		cu[j + 7] = weight
		var group := roundi(side)
		sums[group] += q * free
		mass[group] += free
	var center := hd + Vector3.UP * 0.08 * scale
	for c in 3:
		var tip := sums[c] / mass[c] if mass[c] > 0.001 else center + Vector3.UP * 0.09 * scale
		nodes.append(tip - (tip - center).normalized() * 0.06 * scale)
		nodes.append(tip)
	return {"rabo": false, "curto": true, "correntes": 3, "pontos": 2, "ar": cfg.z,
		"grossura": 0.0, "limite": cfg.y / 60.0, "rigidez": PackedFloat32Array([0, cfg.x]),
		"segura": PackedFloat32Array([0, 1]), "nos": nodes}


static var _st: Dictionary = {}
static var _blob: PackedStringArray = []             # um caminho por arquivo: cada penteado é lido do disco quando alguém o usa
static var _ref_h := 1.0
static var _mutex := Mutex.new()


## A corrente que move o penteado pertence ao molde. Medir no primeiro
## atleta a vestir o penteado faria a ordem de montagem mudar os demais.
static var _base := PackedVector3Array()
static var _eye := 0.0
static var _center := Vector3.ZERO


static func warm_up(P: PackedVector3Array, J: Dictionary) -> void:
	_base = P
	_eye = (J["l-eye"] as Vector3).y
	_center = (J["head"] as Vector3) + Vector3(0, 0.03, 0)


## Altura, bico central, entradas e irregularidade. Pele e fios usam a
## mesma curva em torno da testa. Ângulo assinado diferencia as têmporas.
static func line_profile(spec: Dictionary) -> Vector4:
	var genes: Dictionary = spec.get("genes", {})
	var p: Dictionary = spec.get("retrato", {})
	var peak := float(genes.get("testa", 0.0))
	var recess := smoothstep(23.0, 40.0, float(spec.get("idade", 25)))
	var temples := 0.002 + 0.008 * recess + 0.003 * float(p.get("costeleta", 0.0))
	if spec.get("sexo", "m") == "f":
		temples *= 0.42
	return Vector4(float(p.get("implantacao", 0.0)), peak, temples, float(p.get("fase", 0.0)))


static func line_shift(angle: float, shape: Vector4) -> float:
	var a := absf(angle)
	var peak := (0.005 * shape.y - 0.0025) * exp(-pow(angle / 0.18, 2.0))
	var corners := shape.z * exp(-pow((a - 0.69) / 0.19, 2.0))
	return shape.x + peak + corners + 0.0015 * sin(7.0 * angle + shape.w) + 0.0008 * sin(17.0 * angle - shape.w)


## Mesma implantação na derme e nas mechas. A curva mede a altura
## em relação aos olhos, no modelo de 1,75 m, e contorna as orelhas.
static func hairline(theta: float, shape: Vector4) -> float:
	var th := absf(theta)
	var line := 0.0625 + 0.0047 * exp(-pow((th - 0.62) / 0.19, 2.0))
	line += line_shift(theta, shape)
	line = lerpf(line, -0.004, smoothstep(0.81, 1.23, th))
	line = lerpf(line, 0.008, smoothstep(1.3, 1.55, th))
	return lerpf(line, -0.074, smoothstep(1.75, 2.4, th))


static func fade(spec: Dictionary) -> float:
	var p: Dictionary = spec.get("retrato", {})
	var k := float(p.get("degrade", 0.45))
	match str(spec.get("cabelo", "")):
		"degrade", "moicano", "crespo_fade", "crop", "burst": return 1.0
		"curto4", "topete", "maquina", "pompa", "ivy", "quiff": return 0.52 + 0.42 * k
		"topo_plano", "frances", "taper_baixo", "afro_taper": return 0.64 + 0.32 * k
		"risca_curva", "cachos_moicano": return 0.57 + 0.36 * k
		"curto1", "curto2", "curto3", "raspado", "cortina": return 0.16 + 0.58 * k
	return 0.0


## Cada par de vértices é uma seção da mecha. O par inteiro se move
## junto, mantendo a largura do fio e a continuidade até a ponta.
static func _comb(pos: PackedVector3Array, fio: PackedFloat32Array, style: String, spec: Dictionary, hd: Vector3, eye: float, u: float) -> void:
	var p: Dictionary = spec.get("retrato", {})
	var cut := str(spec.get("cabelo", style))
	var profile := line_profile(spec)
	var part := float(p.get("risca", 0.0))
	var wave := float(p.get("onda", 0.0))
	var size := float(p.get("volume", 0.0))
	var phase := profile.w
	var coil := style == "afro" or style == "cacheado"
	var tied := style in ["rabo", "rabo_alto", "tranca", "coque", "coque_baixo"]
	var bob := style == "chanel"
	var crop := cut == "pixie"
	var waves := cut == "bob_ondas" or cut == "ondulado"
	var quiff := style == "escovado" or cut == "degrade"
	var neat := style == "social" or style == "curto" or style == "franjinha" or quiff
	var tail := style in ["rabo", "rabo_alto", "tranca"]
	var origin := Vector3(hd.x, eye, hd.z + 0.01 * u)
	var amp := (0.008 + 0.003 * wave) if waves else (0.0018 + 0.0015 * wave)
	var lift := 0.004 + 0.006 * size
	var sweep := 0.014 * part
	var root := 0.0
	var lock := 0.0
	for i in range(0, pos.size(), 2):
		var f := i * 3
		var t := fio[f + 1]
		var k := fio[f]
		var v := ((pos[i] + pos[i + 1]) * 0.5 - origin) / u
		var delta := Vector3.ZERO
		if i == 0 or k != fio[f - 6]:
			var theta := atan2(v.x, v.z)
			var forehead := (1.0 - smoothstep(0.84, 1.21, absf(theta))) * (1.0 - smoothstep(0.067, 0.105, v.y))
			root = (line_shift(theta, profile) + 0.005 * (k - 0.5)) * forehead
			lock = phase + theta * 3.0 + k * 1.9
		var shift := root * (1.0 - smoothstep(0.0, 0.56, t))
		# Separa as pontas de franja e as raízes junto à testa. Em cabelo
		# preso o fio nasce estreito e abre antes da primeira curvatura.
		if coil:
			# A base é opaca. As mechas externas são mais finas e o
			# último giro do cacho afila sem virar uma ponta triangular.
			var under := 1.0 - smoothstep(0.12, 0.28, fio[f + 2])
			var narrow := 0.108 + 0.038 * k - 0.061 * under
			var tip := (pos[i + 1] - pos[i]) * (narrow + 0.244 * smoothstep(0.59, 1.0, t))
			pos[i] += tip
			pos[i+1] -= tip
		else:
			var half := (pos[i + 1] - pos[i]) * 0.5
			# num fio de 28 cm preso no elástico, 19% seriam 5 cm de raiz rala na testa
			var narrow := (0.70 - 0.28 * k) * (1.0 - smoothstep(0.0, 0.03 if tied else 0.19, t))
			# As mechas de fora fecham em pontas, com o comprimento
			# variando por grupo. Abaixo delas o cabelo ainda cobre a pele.
			var shell := smoothstep(0.20, 0.81, fio[f+2])
			narrow += (0.30 + 0.41 * shell) * smoothstep(0.70 + 0.15*k, 1.0, t)
			pos[i] += half * narrow
			pos[i + 1] -= half * narrow
		delta.y += shift
		delta.z -= 0.32 * shift
		var free := smoothstep(0.0, 0.6, t)
		var crown := smoothstep(0.035, 0.126, v.y)
		var lateral := signf(v.x) * smoothstep(0.025, 0.071, absf(v.x))
		if coil:
			# Cachos em famílias. As pontas vizinhas seguem o mesmo
			# volume, com pequenas diferenças de curvatura entre elas.
			var roll := sin(lock + t * (7.6 + 2.8 * wave))
			var coil_size := smoothstep(0.12,0.40, fio[f + 2]) * free
			var spread := (v - Vector3(0, 0.04, -0.054)).normalized()
			# Grupos de cachos seguem a curvatura da cabeça. As pontas
			# fecham para dentro em ritmos diferentes em cada grupo.
			var ripple := 0.0038 * sin(69.0 * v.x + 28.0 * v.z + phase) + 0.0036 * cos(75.0 * v.y + lock)
			delta += spread * (ripple - 0.008 * smoothstep(0.73, 1.0, t)) * coil_size
			delta.y += (0.006 * part * v.x / 0.075 + 0.003 * roll) * free * crown
			delta.x += lateral * 0.0025 * roll * free
		elif tied:
			# Leve elevação nas raízes antes da amarração. A trança
			# lateral e o rabo continuam presos na origem da simulação.
			var front := smoothstep(-0.075, -0.014, v.z)
			delta.y += (lift + 0.0015 * sin(lock)) * front * crown * free
			delta.x += 0.6 * sweep * crown * front * free
			if tail:
				var loose := (1.0 - smoothstep(-0.148, -0.099, v.z))
				delta.x += loose * (0.016 * part + 0.005 * sin(v.y * 47.0 + lock))
				if cut == "tranca2":
					delta.x += 0.037 * loose
		elif bob or style == "medio" or style == "longo":
			# A risca expõe apenas o couro. As fitas vizinhas se cruzam
			# no topo, mesmo quando o volume eleva a raiz.
			var bridge := crown * (1.0 - smoothstep(0.011, 0.042, absf(v.x)))
			delta.x -= bridge * tanh(v.x * 220.0) * (0.009 + k * 0.009)
			delta.x += bridge * 0.008 * sin(430.0 * k)
			delta.y -= bridge * maxf(lift, 0.0) * 0.56
			var strand := sin(86.0 * v.y + lock)
			var roll := amp * (1.15 + strand)
			delta.x += 0.8 * sweep * crown + lateral * free * roll
			delta.y += (lift + 0.003 * strand) * crown
			delta.z += free * (0.004 * sin(75.0 * v.y + lock + 1.2) - 0.006 * absf(lateral))
			if bob:
				# Base reta, repicada ou mais curta na nuca.
				var back := 1.0 - smoothstep(-0.075, 0.025, v.z)
				var hem := 0.016 * part * signf(v.x) + 0.007 * (k - 0.5)
				if cut == "chanel2" or cut == "invertido":
					hem += 0.057 * back
				elif waves:
					hem += 0.022 * back + 0.010 * sin(lock)
				delta.y += hem * (1.0 - smoothstep(-0.115, -0.015, v.y))
			elif crop:
				delta.y += 0.036 * smoothstep(0.24, 1.0, t) * (1.0 - crown)
				delta.x += sweep * 0.7 * free
		elif neat:
			var fore := smoothstep(-0.023, 0.069, v.z)
			var crest := free * crown
			var tilt := 0.004 * sin(lock) + (0.016 * fore if quiff else 0.0)
			delta.y += crest * (lift + tilt + 0.007 * part * lateral)
			delta.x += crest * (sweep + (0.011 if cut == "curto4" else 0.0))
			delta.z -= crest * (0.009 if quiff else 0.003) * fore
			if style == "franjinha":
				delta.y += fore * free * (0.006 * sin(lock) + 0.009 * part * lateral)
		# As silhuetas partem da mesma implantação. Só as pontas livres
		# se afastam do couro; a nuca e a testa têm caimentos distintos.
		match cut:
			"taper_baixo":
				var front := smoothstep(-0.04, 0.078, v.z)
				var wave_top := free * crown * (1.0 - 0.48 * absf(lateral))
				delta.y += wave_top * (0.006 + 0.013 * front + 0.003 * sin(lock))
				delta.x -= 0.006 * lateral * free * (1.0 - crown)
				delta.z += 0.009 * wave_top * front
			"risca_curva":
				# A risca arqueia entre a testa e o vértice. A implantação
				# continua fechada, a separação aumenta perto das pontas.
				var mirror := -1.0 if part < 0.0 else 1.0
				var ridge := 0.028 + 0.012 * sin(v.z*22.0) + 0.004 * part
				var split := tanh((v.x * mirror - ridge) / 0.009)
				var brush := free * crown
				delta.x += mirror * brush * (0.017 * split - 0.007)
				delta.y += brush * (0.016 - 0.014 * split + 0.003 * sin(lock))
				delta.z -= brush * (0.013 + 0.010 * cos(v.x*31.0))
			"franja_partida":
				var fore := free * smoothstep(0.005, 0.068, v.z)
				var split := tanh((v.x - 0.008*part) / 0.016)
				delta.x += fore * (0.024 * split + 0.005 * sin(lock))
				delta.y += fore * (0.037 - 0.047 * absf(split) + 0.003 * sin(7.0*t + lock))
				delta.z += 0.013 * fore * (1.0 - 0.45 * absf(split))
			"afro_taper":
				var rim := free * (1.0 - smoothstep(0.054, 0.134, v.y))
				var peak := free * crown * (1.0 - 0.72 * absf(lateral))
				delta.x -= 0.012 * lateral * rim
				delta.y += 0.016 * peak + 0.008 * rim + 0.003 * free * sin(lock)
				delta.z -= peak * 0.007
			"cachos_moicano":
				var ridge := 1.0 - smoothstep(0.016, 0.077, absf(v.x))
				var rear := 1.0 - smoothstep(-0.118, -0.043, v.z)
				delta.x -= free * lateral * (0.014 + 0.006 * rear)
				delta.y += free * (0.032 * ridge * crown - 0.027 * rear + 0.005 * sin(lock+t*8.0))
				delta.z += free * (0.015 * ridge - 0.027 * rear)
			"bob_curto":
				var lower := free * (1.0 - smoothstep(-0.071,0.015,v.y))
				var tucked := smoothstep(0.69, 1.0, t)
				delta.y += lower * (0.052 - 0.36 * (v.y + 0.095) + 0.004 * sin(lock))
				delta.x += lower * lateral * (0.007 - 0.017 * tucked)
				delta.z += 0.009 * lower * tucked
			"ondas_longas":
				var length := free * (1.0 - smoothstep(-0.16,0.053,v.y))
				var flow := 52.0 * v.y + phase + 0.75 * k + 1.7 * lateral
				delta.x += length * (0.009 * lateral + 0.016 * sin(flow))
				delta.y += length * (0.026 * k + 0.008 * sin(lock))
				delta.z += length * (0.014 * cos(flow) - 0.006)
			"ivy":
				var crest := free * crown * smoothstep(-0.086, 0.07, v.z)
				var side := -1.0 if part < 0.0 else 1.0
				delta.x += crest * side * (0.029 - 0.019 * absf(lateral))
				delta.y += crest * (0.013 - 0.016 * side * lateral)
				delta.z -= free * crown * (0.011 + 0.006 * cos(t * PI))
			"topo_plano":
				# Comprime as pontas ao plano do corte, sem mover as raízes.
				var plane := 0.150 + 0.010 * size + 0.002 * sin(lock) + 0.025 * v.z
				delta.y += (plane - v.y - delta.y) * free * smoothstep(0.09, 0.14, v.y) * 0.87
				# Só estreita as pontas que já ultrapassaram o alto da testa.
				# Comprimir a base também enterrava os cachos nas têmporas.
				var edge := free * smoothstep(0.109, 0.144, v.y)
				delta.x -= edge * lateral * (0.022 - 0.011 * crown)
				delta.z -= edge * 0.010 * smoothstep(0.023, 0.08, v.z)
			"afro_lateral":
				var side := -1.0 if part < 0.0 else 1.0
				var swept := smoothstep(-0.081, 0.081, v.x * side)
				delta.x += side * free * (0.020 + 0.006 * crown)
				delta.y += free * (0.010 * crown + 0.024 * (1.0 - swept) - 0.026 * swept)
			"frances":
				var fringe := free * smoothstep(0.018, 0.077, v.z)
				var line := 0.046 - 0.008 * absf(lateral) + 0.004 * sin(150.0 * v.x)
				delta.y += fringe * (line - v.y - delta.y) * (1.0 - smoothstep(0.044, 0.094, v.y))
				delta.x -= fringe * 0.009 * lateral
				delta.z += fringe * 0.007
			"quiff":
				var tuft := free * smoothstep(-0.015, 0.077, v.z) * (1.0 - 0.70 * absf(lateral))
				delta.y += tuft * (0.037 + 0.004 * sin(lock)) - 0.008 * free * crown
				delta.z += tuft * (0.023 * sin(PI * t) - 0.008 * t)
				delta.x += tuft * (0.014 * part - 0.012 * lateral)
			"cachos_laterais":
				var curl := free * absf(lateral) * smoothstep(-0.014, 0.060, v.z)
				delta.y -= curl * (0.042 + 0.008 * sin(lock + 8.0 * t))
				delta.x += lateral * curl * (0.008 + 0.004 * cos(lock + 8.0 * t))
				delta.z += curl * 0.018
			"chanel_a":
				var tips := free * (1.0 - smoothstep(-0.10, 0.004, v.y))
				var front := smoothstep(-0.112, 0.030, v.z)
				delta.y += tips * (0.073 - 0.132 * front)
				delta.x += tips * lateral * 0.007
				delta.z += tips * (0.006 + 0.022 * front)
			"shag":
				var ends := free * (1.0 - crown)
				var neck := 1.0 - smoothstep(-0.096, 0.024, v.z)
				delta.x += lateral * ends * (0.012 + 0.006 * sin(lock + 8.0 * t))
				delta.y -= ends * (0.043 * neck + 0.013 * sin(lock))
				delta.z -= ends * 0.013 * neck
			"camadas":
				var ends := smoothstep(0.23, 0.97, t) * (1.0 - smoothstep(-0.13, 0.0, v.y))
				var front := smoothstep(-0.117, 0.020, v.z)
				delta.y += ends * (0.016 + 0.108 * front + 0.034 * k)
				delta.x += ends * lateral * (0.012 + 0.006 * sin(27.0 * v.y + phase))
				delta.z -= ends * (0.019 - 0.032 * front)
			"coque_leque":
				var knot := smoothstep(0.097, 0.158, -v.z) * smoothstep(0.016, 0.102, v.y)
				delta.x += knot * (0.64 * v.x + 0.005 * sin(lock))
				delta.y += knot * (0.019 + 0.26 * absf(v.x))
				delta.z += knot * 0.012
			"crop":
				# Franja curta recortada em pequenos grupos acima das têmporas.
				var edge := free * smoothstep(0.025, 0.084, v.z)
				var section := sin(284.0 * v.x + phase + 1.2 * k)
				delta.x -= edge * (0.007 * lateral + 0.65 * sweep)
				delta.y += edge * (0.016 - 0.008 * absf(lateral) + 0.004 * section)
				delta.z += edge * (0.005 + 0.002 * section)
			"pompa":
				# Topo penteado para trás, com mais sustentação acima da testa.
				var bend := free * crown
				var roll := smoothstep(-0.063, 0.061, v.z) * (1.0 - 0.58 * absf(lateral))
				delta.y += bend * (0.031 * roll + 0.003 * sin(lock))
				delta.x += bend * (0.008 * part - 0.006 * lateral)
				delta.z -= bend * (0.018 + 0.022 * roll) * smoothstep(0.10, 0.92, t)
			"burst":
				# Arco baixo em volta das orelhas. Mais volume no topo e na nuca.
				var ear := free * absf(lateral) * (1.0 - smoothstep(0.024, 0.125, v.y))
				var neck := free * (1.0 - smoothstep(-0.120, -0.046, v.z))
				delta.x -= 0.011 * ear * lateral
				delta.y += 0.012 * free * crown - 0.032 * neck * (1.0 - crown)
				delta.z -= 0.016 * neck
			"franja_cacheada":
				var curls := free * smoothstep(0.008, 0.076, v.z)
				var turn := 11.0 * t + lock
				delta.x += curls * (0.012 * part + 0.006 * cos(turn))
				delta.y -= curls * (0.026 - 0.008 * absf(lateral) + 0.005 * sin(turn))
				delta.z += curls * (0.009 + 0.005 * cos(turn))
			"lob":
				# Long bob com a base inclinada até a clavícula e pontas viradas.
				var ends := smoothstep(0.28, 0.98, t) * (1.0 - smoothstep(-0.071, 0.037, v.y))
				var nape := 1.0 - smoothstep(-0.086, 0.022, v.z)
				delta.y -= ends * (0.093 - 0.038 * nape + 0.011 * part * lateral + 0.005 * sin(lock))
				delta.x += ends * lateral * (0.013 - 0.010 * smoothstep(0.84, 1.0, t))
				delta.z += ends * (0.008 - 0.015 * nape)
			"bixie":
				# Pixie alongado sobre uma têmpora e estreito na nuca.
				var ends := free * (1.0 - crown)
				var side := smoothstep(-0.06, 0.06, v.x * (-1.0 if part < 0.0 else 1.0))
				var fringe := smoothstep(-0.01, 0.072, v.z)
				delta.y += ends * (0.035 - 0.050 * side - 0.015 * fringe + 0.007 * sin(lock))
				delta.x += free * (0.020 * part * fringe - 0.009 * lateral * (1.0 - side))
				delta.z += free * fringe * 0.009
			"moicano":
				var ridge := 1.0 - smoothstep(0.006, 0.044, absf(v.x - part * 0.006))
				delta.y += free * crown * (ridge * (0.029 + 0.008 * size) - 0.014)
				delta.x -= free * crown * (v.x * 0.24 + sweep * 0.62)
				delta.z -= free * ridge * crown * 0.024
			"cortina":
				var front := smoothstep(0.021, 0.070, v.z)
				var divide := tanh((v.x + 0.005 * part + 0.004 * sin(lock)) * 110.0)
				var curtain := free * front
				delta.x += 0.014 * divide * curtain
				delta.y += (0.002 - 0.031 * absf(divide) + 0.008 * sin(lock + k * 6.0)) * curtain
				delta.z += (0.011 + 0.004 * sin(PI * t)) * curtain
			"mullet":
				var back := 1.0 - smoothstep(-0.083, -0.022, v.z)
				var ends := free * (1.0 - crown)
				delta.y += ends * (0.052 - 0.119 * back + 0.009 * cos(lock + 12.0 * k))
				# Mais que isto e a lateral entra no couro e aparece picotada.
				delta.x -= 0.006 * lateral * ends * (1.0 - back)
				delta.z -= ends * back * (0.012 + 0.009 * cos(7.0 * t + lock))
			"repicado":
				var ends := smoothstep(0.25, 0.97, t)
				var fall := 1.0 - smoothstep(-0.085, 0.028, v.z)
				# Só encurta o que pende. No alto da cabeça a ponta subia em pé junto da risca.
				delta.y += ends * (0.061 - 0.085 * fall + 0.026 * (k - 0.5)) * (1.0 - smoothstep(-0.10, 0.06, v.y))
				delta.x += lateral * ends * (0.008 + 0.009 * cos(13.0 * t + lock))
				delta.z -= (0.008 + 0.011 * sin(t * 10.0)) * ends
			"surf":
				var ends := smoothstep(0.06, 0.87, t)
				var flow := 36.0 * v.y + lock
				ends *= 1.0 - smoothstep(-0.10, 0.06, v.y)
				delta.x += ends * (0.004 * lateral + 0.007 * sin(flow))
				delta.y += ends * (0.065 + 0.033 * (k - 0.5))
				delta.z += ends * (0.009 * cos(flow) - 0.010)
			"crespo_fade":
				var peak := smoothstep(0.038, 0.117, v.y)
				delta.x -= lateral * 0.015 * free * (1.0 - peak)
				delta.y += free * peak * (0.014 - 0.007 * absf(lateral))
			"halo":
				var rim := free * smoothstep(-0.035, 0.048, v.y)
				delta.x += rim * (0.012 * lateral + 0.003 * cos(lock))
				delta.y += (0.025 * (1.0 - crown) - 0.012 * crown) * free
				delta.z -= free * (0.004 + 0.004 * sin(lock + t * 12.0))
		pos[i] += delta * u
		pos[i + 1] += delta * u
	# As fitas compridas têm mais distância entre amostras que o cabelo
	# curto. Arredonda as quinas sem puxar uma raiz nem misturar mechas.
	if style in ["longo", "chanel", "medio"] or coil:
		var previous := Vector3.ZERO
		for i in range(0, pos.size() - 2, 2):
			var mid := (pos[i] + pos[i+1]) * 0.5
			if i > 0 and fio[i*3-6] == fio[i*3] and fio[i*3] == fio[i*3+6]:
				var after := (pos[i+2] + pos[i+3]) * 0.5
				var smooth := (previous + after - 2.0 * mid) * (0.159 if coil else 0.16)
				pos[i] += smooth
				pos[i+1] += smooth
			previous = mid


# Fitas do acabamento em gerar_cabelo.py, separadas das camadas que
# assentam no crânio. A divisão é por fita inteira, inclusive na volta
# do cabelo que prende o elástico. Os índices dos três níveis não mudam.
const PAIRS := {"coques_duplos":Vector2i(150,16), "trancas_duplas":Vector2i(45,34), "rabos_duplos":Vector2i(190,13), "trancas_boxe":Vector2i(45,34)}
const LONG_TAILS := {"rabo_longo":0.145, "rabo_gomos":0.111, "tranca_longa":0.154, "trancas_boxe":0.143}


## O elástico e a implantação permanecem no lugar. Abre e afina cada
## seção do feixe ao redor da sua linha central, sem esticar a cabeça.
static func _extend_tail(pos: PackedVector3Array, cut: String, layout: Array, portrait: Dictionary, scale: float, back: Dictionary) -> void:
	var count := int(layout[0])
	var steps := int(layout[1])
	var first := pos.size() - count * steps * 2
	var chains := 2 if cut == "trancas_boxe" else 1
	var volume := float(portrait.get("volume", 0.0))
	var phase := float(portrait.get("fase", 0.0))
	var wave := float(portrait.get("onda", 0.0))
	var extra := float(LONG_TAILS[cut]) * scale * (1.0 + wave * 0.13)
	var chest: Vector3 = back.get("origin",Vector3.ZERO)
	for c in chains:
		var side := 1.0 if c == 1 else -1.0
		var clearance := PackedFloat32Array()
		clearance.resize(steps)
		for step in range(1, steps):
			var t := float(step) / float(steps - 1)
			var free := smoothstep(0.0, 0.36, t)
			var center := Vector3.ZERO
			var n := 0
			for strip in range(c, count, chains):
				var i := first + 2 * (strip * steps + step)
				center += pos[i] + pos[i+1]
				n += 2
			center /= float(n)
			var shift := Vector3(0.0, -extra * t * smoothstep(0.0, 0.33, t), -0.026 * scale * free)
			var width := 1.0 + volume * 0.12 * free
			var length_scale := 1.0
			match cut:
				"rabo_longo":
					# A ponta se reúne em ondas, com comprimentos irregulares.
					width *= 1.0 - 0.33 * smoothstep(0.57,1.0,t)
					shift.x += 0.015 * sin(8.6 * t + phase) * scale * free
					shift.z -= 0.009 * cos(8.6 * t + phase) * scale * free
				"rabo_gomos":
					# Amarrações discretas em dois pontos. A última seção
					# ganha folga para as fibras terminarem em alturas distintas.
					var tie := 0.5 + 0.5 * cos(t * TAU * 3.0)
					var ends := smoothstep(0.70, 1.0, t)
					width *= lerpf(1.0, 0.83 - 0.45 * tie, smoothstep(0.0, 0.21, t)) * (1.0 - 0.42 * ends)
					length_scale = 1.0 - 0.64 * free + 0.49 * ends
					shift.x += 0.004 * sin(5.0 * t + phase) * scale * free
					shift.z -= (0.014 + 0.022 * ends) * scale * free
				"tranca_longa":
					width *= 1.0 + free * (0.31 - 0.55 * t)
					shift.x += 0.013 * sin(5.0 * t + phase) * scale * free
				"trancas_boxe":
					width *= 1.0 + free * (0.22 - 0.40 * t)
					shift.x -= side * (0.020 + 0.006 * sin(8.0 * t + phase)) * scale * free
					shift.z -= 0.015 * scale * free
			for strip in range(c, count, chains):
				var i := first + 2 * (strip * steps + step)
				for j in range(i, i + 2):
					var d := pos[j] - center
					pos[j] = center + shift + d * Vector3(width, length_scale, width)
					if not back.is_empty() and t > 0.14:
						var p := pos[j] - chest
						var z := HairSim.back_depth(p.x,p.y,back.x,back.y0,back.y1,back.g)
						clearance[step] = maxf(clearance[step], p.z - z + 0.009 * scale)
		# Um obstáculo afasta o feixe inteiro. Espalha-se o deslocamento
		# sobre os vizinhos para não surgir uma dobra no trapézio.
		for step in range(steps - 2, 0, -1):
			clearance[step] = maxf(clearance[step],clearance[step+1] - 0.105 * scale / steps)
		for step in range(1, steps):
			clearance[step] = maxf(clearance[step],clearance[step-1] - 0.105 * scale / steps)
			if clearance[step] <= 0.0:
				continue
			for strip in range(c, count, chains):
				var i := first + 2 * (strip * steps + step)
				pos[i].z -= clearance[step]
				pos[i+1].z -= clearance[step]
		if cut == "rabo_gomos":
			for strip in count:
				for side_index in 2:
					var base := first + 2 * strip * steps + side_index
					var previous := pos[base]
					for step in range(1,steps - 1):
						var k := base + 2 * step
						var middle := pos[k]
						pos[k] += 0.16 * (previous + pos[k+2] - 2.0 * middle)
						previous = middle


static func _split(cut: String, pos: PackedVector3Array, fio: PackedFloat32Array, u: float, p: Dictionary) -> void:
	var layout: Vector2i = PAIRS[cut]
	var bun := cut == "coques_duplos"
	var first := pos.size() - layout.x * layout.y * 2
	var wrap := first if bun else first - 26 * 12 * 2
	var knot := Vector3.ZERO
	for strip in layout.x:
		var j := first + strip * layout.y * 2
		knot += (pos[j] + pos[j + 1]) * 0.5
	knot /= float(layout.x)
	# Cada metade busca um ponto na lateral da nuca. O centro de cada
	# coque fica acima e atrás da têmpora. O diâmetro varia com o volume.
	var volume := float(p.get("volume", 0.0))
	var wave := float(p.get("onda", 0.0))
	var spread := (0.058 if bun else 0.054) + 0.004 * volume
	var rise := 0.003 if bun else -0.019
	var forward := 0.058 if bun else 0.024
	var knot_shift := Vector3(spread, rise, forward) * u
	var side := 0.0
	for i in range(0, wrap, 2):
		var f := i * 3
		if i == 0 or fio[f] != fio[f - 6]:
			side = signf(pos[i].x + 0.0016 * sin(71.0 * fio[f]))
		var falloff := 1.0 - smoothstep(0.006, 0.078, pos[i].distance_to(knot) / u)
		var direction := Vector3(side, 1.0, 1.0)
		var pull := knot_shift * direction * (falloff * smoothstep(0.35, 1.0, fio[f + 1]))
		pos[i] += pull
		pos[i + 1] += pull
	for i in range(wrap, pos.size(), 2):
		var strip := (i - wrap) / 24 if i < first else (i - first) / (layout.y * 2)
		side = -1.0 if strip % 2 == 0 else 1.0
		var mount := knot + knot_shift * Vector3(side, 1.0, 1.0)
		var t := fio[i * 3 + 1] if i >= first else 0.0
		var size := 0.84 + 0.14 * volume
		var scale := Vector3.ONE * size
		if not bun:
			scale.y = 0.86 + 0.05 * side * wave
			var swing := smoothstep(0.0, 0.84, t)
			mount.x += side * (0.021 + 0.010 * sin(t * TAU + wave)) * swing * u
			mount.z -= (0.013 + 0.009 * sin(t * PI)) * swing * u
		# As voltas do coque atravessam também o miolo. Se todas dessem
		# a volta no mesmo eixo, apareceria um furo na vista de frente.
		var turn := Basis(Vector3.UP, sin(strip * 2.37) * 1.47) if bun else Basis.IDENTITY
		for j in range(i, i + 2):
			pos[j] = mount + turn * ((pos[j] - knot) * scale)


## Mede cada amarração pronta para que a variação de comprimento e
## a curvatura das costas entrem nos pesos do balanço.
static func _fitted_tails(cut: String, pos: PackedVector3Array, cu: PackedFloat32Array, sw: Dictionary, pin: PackedFloat32Array) -> Dictionary:
	var layout := Vector2i(sw.fitas[0], sw.fitas[1])
	var chains := 2 if PAIRS.has(cut) else 1
	var first := pos.size() - layout.x * layout.y * 2
	var nn := int(sw["pontos"])
	var nodes := PackedVector3Array()
	for c in chains:
		var path := PackedVector3Array()
		var lengths := PackedFloat32Array()
		for step in layout.y:
			var center := Vector3.ZERO
			var count := 0
			for strip in range(c, layout.x, chains):
				var i := first + (strip * layout.y + step) * 2
				center += (pos[i] + pos[i + 1]) * 0.5
				count += 1
			path.append(center / count)
			lengths.append(0.0 if step == 0 else lengths[-1] + path[-1].distance_to(path[-2]))
		var total := maxf(lengths[-1], 0.001)
		for strip in range(c, layout.x, chains):
			for step in layout.y:
				var i := first + (strip * layout.y + step) * 2
				var free := 1.0 if pin.is_empty() else minf(pin[i], pin[i+1])
				var grip := 1.0 + roundf(4000.0 * free * lengths[step] / total) + c * 0.49
				cu[i * 4 + 3] = grip
				cu[(i + 1) * 4 + 3] = grip
		var step := 1
		for j in nn:
			var at := total * j / (nn - 1)
			while step < layout.y - 1 and lengths[step] < at:
				step += 1
			var t := (at - lengths[step-1]) / maxf(0.0001, lengths[step] - lengths[step-1])
			nodes.append(path[step-1].lerp(path[step], t))
	return {"rabo":true, "correntes":chains, "pontos":nn, "ar":float(sw["ar"]) * 1.08, "dobra":sw["dobra"],
		"grossura":float(sw["grossura"]) * 0.83, "limite":9.0, "rigidez":PackedFloat32Array(sw["rigidez"]),
		"segura":PackedFloat32Array(sw["segura"]), "nos":nodes}


## As 17 carreiras do nagô acompanham o couro real em vez de terminar
## paralelas acima da nuca. A textura e os três níveis de detalhe mantêm
## a topologia do molde de gerar_cabelo.py (3 mechas de 4 fitas cada).
const ROWS := 17
const RIBBONS := 12
const STEPS := 44
const BRAID_END := 33


static func _cornrows(pos: PackedVector3Array, P: PackedVector3Array, hd: Vector3, eye: float, u: float, spec: Dictionary) -> void:
	if pos.size() != ROWS * RIBBONS * STEPS * 2:
		return
	var cap := PackedVector3Array()
	var skin: Dictionary = MhBase._parts["pele"]
	var ids: PackedInt32Array = skin["v"]
	var tri: PackedInt32Array = skin["tri"]
	var ears: PackedFloat32Array = MhBase._masks["orelhas"]
	for i in range(0, tri.size(), 3):
		var a := tri[i]
		if P[ids[a]].y < eye - 0.080 * u or ears[a] > 0.1:
			continue
		cap.append(P[ids[a]])
		cap.append(P[ids[tri[i + 1]]])
		cap.append(P[ids[tri[i + 2]]])
	var origin := Vector3(hd.x, eye + 0.019 * u, hd.z - 0.006 * u)
	var profile := line_profile(spec)
	var shape: Dictionary = spec.get("retrato", {})
	var long_braids: bool = spec.get("cabelo", "") == "nago_longo"
	var wave := float(shape.get("onda", 0.0))
	var size := float(shape.get("volume", 0.0))
	for row in ROWS:
		var s := 2.0 * row / (ROWS - 1) - 1.0
		var az := s * 1.32
		var edge := lerpf(hairline(az, profile), 0.003, smoothstep(1.13, 1.30, absf(az)))
		var front := Vector3(0.076 * sin(az), edge - 0.019, 0.087 * cos(az) + 0.010).normalized()
		var top := Vector3(sin(s * 1.50), cos(s * 1.50), -0.12).normalized()
		var back := Vector3(s * 1.22, -1.36 + 0.53 * s * s, -1.0).normalized()
		var guides := PackedVector3Array()
		# Onze intervalos de três passos. Os raios partem do interior
		# e param na superfície, ignorando as orelhas.
		for j in 12:
			var t := j / 11.0
			var dir := front.slerp(top, t * 2.0) if t <= 0.5 else top.slerp(back, t * 2.0 - 1.0)
			dir.x += wave * 0.09 * sin(TAU * t) * (1.0 - s * s)
			if long_braids:
				dir.x += 0.088 * sin(TAU * t * 2.0) * (1.0 - s * s)
			dir = dir.normalized()
			var point := origin + dir * (0.09 * u)
			for i in range(0, cap.size(), 3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(origin, dir, cap[i], cap[i + 1], cap[i + 2])
				if hit != null:
					point = hit
					break
			guides.append(point)
		var path := PackedVector3Array()
		for j in BRAID_END:
			var k := j / 3
			path.append(guides[k].cubic_interpolate(guides[k + 1], guides[maxi(0, k - 1)], guides[mini(11, k + 2)], (j % 3) / 3.0))
		path.append(guides[11])
		for j in range(BRAID_END + 1, STEPS):
			var t := float(j - BRAID_END) / (STEPS - 1 - BRAID_END)
			var tail := Vector3(-s * 0.014 * t, -0.099 + 0.016 * absf(s), -0.029 + 0.006 * sin(t * 3.0 + row))
			if long_braids:
				tail.y -= 0.104 + 0.014 * cos(row * 1.7)
				tail.z -= 0.022 + 0.007 * sin(row * 2.1)
				tail.x += 0.029 * s + 0.008 * sin(t * 5.0 + row)
			path.append(guides[11] + tail * (u * t))
		for j in STEPS:
			var t := float(j) / (STEPS - 1)
			var forward := (path[mini(j + 1, STEPS - 1)] - path[maxi(j - 1, 0)]).normalized()
			var n := (path[mini(j, BRAID_END)] - origin).normalized()
			var side := forward.cross(n).normalized()
			n = side.cross(forward).normalized()
			var size_k := (1.12 + 0.15 * size) * (0.34 + 0.66 * smoothstep(0.0, 0.21, t)) * (1.0 - 0.54 * smoothstep(0.78, 1.0, t))
			var sweep := 1.0 + 0.38 * sin(PI * t) * (1.0 - 0.34 * absf(s))
			var mid := path[j] + n * (0.0041 * size_k + 0.0008) * u
			for strand in 3:
				var a := j * 0.91 + strand * TAU / 3.0 + row * 0.24
				var weave := side * (0.0035 * sweep * sin(a)) + n * (0.0017 * sin(2.0 * a))
				for r in 4:
					var phi := r * PI * 0.5 + 0.31
					var radius := (side * cos(phi) + n * sin(phi)) * 0.0017
					var half := (n * cos(phi) - side * sin(phi)) * (0.0022 * u * size_k * sweep)
					var c := mid + (weave + radius) * (u * size_k)
					# A trança recolhe os fios de uma faixa do couro,
					# em vez de nascer inteira num único ponto escuro.
					if j < 3:
						var fan := 1.0 - smoothstep(0.0, 2.8, float(j))
						var group := (float(strand * 4 + r) - 5.5) / 5.5
						var rise := sin(17.0 * group + float(row)) * 0.0013
						c += (side * group * 0.0047 + forward * rise - n * 0.0012) * fan * u
						half *= 1.0 - 0.54 * fan
					var v := ((row * RIBBONS + strand * 4 + r) * STEPS + j) * 2
					pos[v] = c - half
					pos[v + 1] = c + half


static func has(style: String) -> bool:
	_open()
	return _st.has(style)


static func _open() -> void:
	_mutex.lock()
	if _st.is_empty():
		var all := {}
		for f: String in ["cabelos", "cabelos_afro"]:
			var d: Dictionary = MhBase._read_json(MhBase.DIR + f + ".json")
			if d.is_empty():
				continue
			_ref_h = float(d["altura"])
			for k: String in d["penteados"]:
				all[k] = d["penteados"][k]
				all[k]["arquivo"] = _blob.size()
			_blob.append(MhBase.DIR + f + ".bin")
		_st = all
	_mutex.unlock()


static func _cut(e: Dictionary, k: String) -> PackedByteArray:
	var s: Array = e[k]
	var f := FileAccess.open(_blob[int(e["arquivo"])], FileAccess.READ)
	f.seek(int(s[0]))
	return f.get_buffer(int(s[1]))


static func _vec2(f: PackedFloat32Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(f.size() / 2)
	for i in out.size():
		out[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return out


## O que não muda de pessoa para pessoa, lido uma vez por penteado.
static func _load(style: String) -> Dictionary:
	_open()
	_mutex.lock()
	var e: Dictionary = _st[style]
	if not e.has("pronto"):
		var n := int(e["n"])
		var bo := PackedInt32Array()
		var we := PackedFloat32Array()
		bo.resize(n * 4)
		we.resize(n * 4)
		for i in n:
			bo[i * 4] = Bn.CABECA
			we[i * 4] = 1.0
		var idx := {}
		for k: String in ["tri", "meio", "longe"]:
			var t := _cut(e, k).to_int32_array()
			for i in range(0, t.size(), 3):
				var x := t[i + 1]
				t[i + 1] = t[i + 2]
				t[i + 2] = x
			idx[k] = t
		e["pronto"] = {"n": n, "ref": _cut(e, "ref").to_int32_array(), "peso": _cut(e, "peso").to_float32_array(), "desl": _cut(e, "desl").to_float32_array(),
			"uv": _vec2(_cut(e, "uv").to_float32_array()), "fio": _cut(e, "fio").to_float32_array(), "bones": bo, "weights": we, "idx": idx}
	# Outra tarefa pode ampliar o registro com a corrente deste penteado.
	var source: Dictionary = e["pronto"]
	_mutex.unlock()
	return source


## Onde a corrente do penteado passa e quanto cada ponto das fitas a segue, medido uma vez por penteado.
## Devolve os vértices que marcam cada nó; "w" vai em CUSTOM0.w: parte inteira = ao longo da corrente, fração = entre correntes.
static func _chain(style: String, source: Dictionary) -> Dictionary:
	_mutex.lock()
	var e: Dictionary = _st[style]
	if not e.has("corrente"):
		var sw: Dictionary = SWING[style]
		var pos := PackedVector3Array()
		var n: int = source["n"]
		var ref: PackedInt32Array = source["ref"]
		var w: PackedFloat32Array = source["peso"]
		var off: PackedFloat32Array = source["desl"]
		pos.resize(n)
		for i in n:
			var a := i * 3
			pos[i] = _base[ref[a]] * w[a] + _base[ref[a + 1]] * w[a + 1] + _base[ref[a + 2]] * w[a + 2] + Vector3(off[a], off[a + 1], off[a + 2]) * (1.75 / _ref_h)
		if style == "nago":
			_cornrows(pos, _base, _center, _eye, 1.0, {})
		var nn := int(sw["pontos"])
		var cw := PackedFloat32Array()
		cw.resize(n)
		var marks: Array = []
		if sw.has("fitas"):
			var many := int(sw["fitas"][0])
			var S := int(sw["fitas"][1])
			var first := n - many * S * 2
			var path := PackedVector3Array()
			for k in S:
				var m := Vector3.ZERO
				for f in many:
					m += pos[first + (f * S + k) * 2] + pos[first + (f * S + k) * 2 + 1]
				path.append(m / (many * 2.0))
			var at := PackedFloat32Array([0.0])
			for k in range(1, S):
				at.append(at[k - 1] + path[k].distance_to(path[k - 1]))
			# As bordas têm de receber a mesma rotação, inclusive na curva
			# do elástico. Projetá-las separadamente podia abrir uma fita
			# entre dois elos da corrente, como um espinho na nuca.
			var offsets := PackedVector3Array()
			offsets.resize(n - first)
			for i in range(first, n, 2):
				var k := int((i - first) / 2) % S
				var grip := 1.0 + roundf(at[k] / maxf(at[S - 1], 0.0001) * 4000.0)
				cw[i] = grip
				cw[i+1] = grip
				offsets[i - first] = pos[i] - path[0]
				offsets[i + 1 - first] = pos[i + 1] - path[0]
			e["offsets"] = offsets
			for k in nn:
				# o nó fica entre dois passos das fitas
				var want := at[S - 1] * k / (nn - 1.0)
				var j := 1
				while j < S - 1 and at[j] < want:
					j += 1
				var a := PackedInt32Array()
				var b := PackedInt32Array()
				for f in range(0, many, 3):
					a.append(first + (f * S + j - 1) * 2)
					b.append(first + (f * S + j) * 2)
				marks.append([a, b, clampf((want - at[j - 1]) / maxf(at[j] - at[j - 1], 1e-6), 0.0, 1.0)])
			e["correntes"] = 1
		else:
			# cabelo solto: três correntes, dos lados e atrás, e cada fio entre as duas mais próximas
			var fio: PackedFloat32Array = e["pronto"]["fio"]
			var top := _eye + float(sw.get("solto", 0.0))
			var low := 1e9
			for q in pos:
				low = minf(low, q.y)
			low = lerpf(top, low, 0.93)
			var bag: Array = []
			for k in nn * 3:
				bag.append([])
			for i in n:
				var s := (top - pos[i].y) / (top - low)
				if sw.has("ponta"):
					s = (fio[i * 3 + 1] - float(sw["ponta"])) / (1.0 - float(sw["ponta"]))
				if s <= 0.0:
					continue
				var c := clampf(1.0 + atan2(pos[i].x - _center.x, _center.z - pos[i].z) / 1.35, 0.0, 2.0)
				cw[i] = 1.0 + round(minf(s, 1.0) * 4000.0) + minf(c * 0.49, 0.98)
				var k := roundf(s * (nn - 1))
				if absf(c - roundf(c)) < 0.3 and absf(s * (nn - 1) - k) < 0.2 and k < nn:
					(bag[int(roundf(c)) * nn + int(k)] as Array).append(i)
			for k in nn * 3:
				var a: Array = bag[k]
				var thin := PackedInt32Array()
				for i in range(0, a.size(), maxi(a.size() / 40, 1)):
					thin.append(a[i])
				marks.append([thin, thin, 0.0])
			e["correntes"] = 3
		e["w"] = cw
		e["marcas"] = marks
		e["corrente"] = true
	_mutex.unlock()
	return e


static func _mean(pos: PackedVector3Array, ids: PackedInt32Array) -> Vector3:
	var m := Vector3.ZERO
	for i in ids:
		m += pos[i]
	return m / maxf(ids.size(), 1.0)


## O nó do molde fica atrás do ponto mais fundo da cabeça. No alto, onde o crânio já curvou para a frente, o rabo e o
## coque pareciam soltos no ar. Traz o nó até o couro e recolhe junto a ponta dos fios que chegam nele.
static func _encosta(style: String, pos: PackedVector3Array, fio: PackedFloat32Array, u: float) -> void:
	var bun := style == "coque"
	var solto := pos.size() - (150 * 16 * 2 if bun else (190 * 13 + 26 * 12) * 2)
	var knot := Vector3.ZERO
	var fim := pos.size() if bun else solto + 26 * 12 * 2
	for i in range(solto, fim):
		knot += pos[i]
	knot = knot / float(fim - solto) + (Vector3(0, -0.004, 0.017) * u if bun else Vector3.ZERO)
	var leva := Vector3(0, -0.009, 0.021) * u
	for i in range(0, solto, 2):
		var perto := 1.0 - smoothstep(0.004, 0.066, ((pos[i] + pos[i + 1]) * 0.5).distance_to(knot) / u)
		var d := leva * (perto * smoothstep(0.35, 0.9, fio[i * 3 + 1]))
		pos[i] += d
		pos[i + 1] += d
	# O laço entra mais um pouco que os fios: a volta de cabelo cobre a emenda.
	for i in range(solto, pos.size()):
		pos[i] += leva + Vector3(0, -0.002, 0.006) * u


## Lateral de degradê: só o raspado. As pontas que descem do topo por baixo do couro furavam a têmpora em pontos
## soltos. Cada fio acaba numa altura um pouco diferente, senão o topo parece um boné.
static func _lateral_raspada(col: PackedColorArray, pos: PackedVector3Array, fio: PackedFloat32Array, hd: Vector3, eye: float, u: float, nuca := true) -> void:
	for i in pos.size():
		var y := (pos[i].y - eye) * u
		if y < 0.098:
			var az := absf(atan2(pos[i].x - hd.x, pos[i].z - hd.z - 0.010 / u))
			var fim := 0.052 + 0.030 * fposmod(sin(fio[i * 3] * 91.7) * 43.7, 1.0)
			var tint := col[i]
			var lado := smoothstep(0.66, 0.90, az) * (1.0 if nuca else 1.0 - smoothstep(1.98, 2.25, az))
			tint.a *= lerpf(1.0, smoothstep(fim, fim + 0.016, y), lado)
			col[i] = tint


## Superfície do penteado para o corpo P. H é a altura do atleta; casco, a altura do topo do capacete (0 = sem).
static func build(style: String, P: PackedVector3Array, J: Dictionary, H: float, color: Color, casco := 0.0, spec: Dictionary = {}, back: Dictionary = {}) -> Dictionary:
	var d := _load(style)
	var n: int = d["n"]
	var ref: PackedInt32Array = d["ref"]
	var w: PackedFloat32Array = d["peso"]
	var off: PackedFloat32Array = d["desl"]
	var fio: PackedFloat32Array = d["fio"]
	var k := H / _ref_h
	var portrait: Dictionary = spec.get("retrato", {})
	var volume := float(portrait.get("volume", 0.0))
	var cut := str(spec.get("cabelo", style))
	var stretch := Vector3.ONE
	if style == "afro" or style == "cacheado":
		stretch *= 1.0 + 0.20 * volume
		if cut == "crespo_curto":
			stretch *= Vector3(0.46, 0.61, 0.46)
		elif cut == "afro_taper":
			stretch *= Vector3(0.61, 0.86, 0.76)
		elif cut == "cachos_moicano":
			stretch *= Vector3(0.66, 1.03, 0.92)
		elif cut == "crespo_fade":
			stretch *= Vector3(0.47, 0.82, 0.58)
		elif cut == "burst":
			stretch *= Vector3(0.57, 1.06, 0.79)
		elif cut == "franja_cacheada":
			stretch *= Vector3(0.90, 0.92, 1.06)
		elif cut == "halo":
			stretch *= Vector3(1.04, 0.91, 1.0)
		elif cut == "crespo_alto":
			stretch *= Vector3(0.75, 1.50, 0.92)
	elif cut == "pixie":
		stretch *= 0.69
	elif cut == "degrade":
		stretch *= Vector3(1.03, 1.2, 1.0)
	var hd: Vector3 = J["head"]
	var center := hd + Vector3(0, 0.03, 0)
	var r := (casco - hd.y) * 0.48
	var o := hd + Vector3(0, r * 1.09, 0.012 - r * 0.20)
	var e := Vector3(1.05, 1.08, 1.27) * r
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var cu := PackedFloat32Array()
	pos.resize(n)
	nrm.resize(n)
	col.resize(n)
	col.fill(color)
	cu.resize(n * 4)
	for i in n:
		var a := i * 3
		var p := P[ref[a]] * w[a] + P[ref[a + 1]] * w[a + 1] + P[ref[a + 2]] * w[a + 2] + Vector3(off[a], off[a + 1], off[a + 2]) * stretch * k
		pos[i] = p
		cu[i * 4] = fio[a]
		cu[i * 4 + 1] = fio[a + 1]
		cu[i * 4 + 2] = fio[a + 2]
	if style in ["rabo", "rabo_alto", "tranca"]:
		# O comprimento solto pertence ao elástico. A cabeça de cada
		# pessoa ajusta a posição do nó, sem projetar a ponta dos fios
		# em triângulos diferentes do rosto ou do pescoço.
		var offsets: PackedVector3Array = _chain(style, d)["offsets"]
		var first := n - offsets.size()
		var step := 2 * int(SWING[style]["fitas"][1])
		var knot := Vector3.ZERO
		for i in range(first, n, step):
			knot += pos[i] + pos[i+1]
		knot /= 2.0 * int(SWING[style]["fitas"][0])
		for i in offsets.size():
			pos[first + i] = knot + offsets[i] * (H / 1.75)
	if style == "nago":
		_cornrows(pos, P, hd, (J["l-eye"] as Vector3).y, H / 1.75, spec)
	else:
		_comb(pos, fio, style, spec, hd, (J["l-eye"] as Vector3).y, H / 1.75)
	if style in ["rabo", "rabo_alto", "coque", "coque_baixo", "tranca"]:
		# Quando os fios são presos para trás, a camada de base só
		# ganha densidade depois da penugem. A máscara interpola ao
		# longo das fitas e segue a pessoa mesmo durante o balanço.
		var line := line_profile(spec)
		var eye := (J["l-eye"] as Vector3).y
		var u := 1.75 / H
		for i in n:
			var y := (pos[i].y - eye) * u
			if y > 0.093 or pos[i].z < hd.z:
				continue
			var az := atan2(pos[i].x - hd.x, pos[i].z - hd.z - 0.010 / u)
			var front := 1.0 - smoothstep(0.84, 1.42, absf(az))
			var above := y - hairline(az, line)
			var tint := color
			tint.a = lerpf(1.0, smoothstep(-0.002, 0.014, above), front)
			col[i] = tint
	elif style == "afro" or style == "cacheado":
		# A camada de base usa fitas largas. Dissolva só as que caem
		# sobre a testa. A máscara fica em repouso e acompanha a pele.
		var eye := (J["l-eye"] as Vector3).y
		var u := 1.75 / H
		for i in n:
			var y := (pos[i].y - eye) * u
			if y < 0.079:
				var az := absf(atan2(pos[i].x - hd.x, pos[i].z - hd.z - 0.010 / u))
				var front := 1.0 - smoothstep(0.68, 1.12, az)
				var line := (1.0 - smoothstep(0.045, 0.077, y)) * front
				var tint := color
				tint.a = 1.0 - line
				col[i] = tint
		if cut in ["crespo_fade","burst","afro_taper","cachos_moicano"]:
			_lateral_raspada(col, pos, fio, hd, eye, u, cut not in ["burst","cachos_moicano"])
	elif cut in ["degrade","moicano","taper_baixo"]:
		_lateral_raspada(col, pos, fio, hd, (J["l-eye"] as Vector3).y, 1.75 / H)
	if (style == "rabo_alto" or style == "coque") and not PAIRS.has(cut):
		_encosta(style, pos, fio, H / 1.75)
	if cut == "coque_no":
		# Torce o nó no próprio eixo depois de ajustar o elástico.
		# A origem comum mantém as voltas reunidas em qualquer cabeça.
		var first: int = n - PAIRS.coques_duplos.x * PAIRS.coques_duplos.y * 2
		var knot := Vector3.ZERO
		for i in range(first, n):
			knot += pos[i]
		knot /= float(n - first)
		var scale := H / 1.75
		for i in range(first, n):
			var rel := (pos[i] - knot) / scale
			var twist := clampf(rel.x * 18.0, -0.58, 0.58)
			rel = rel.rotated(Vector3.RIGHT, twist) * Vector3(1.23, 0.78, 1.06)
			rel.y += 0.008 + rel.x * 0.27 - 0.004 * cos(92.0 * rel.x)
			rel.z += 0.004
			pos[i] = knot + rel * scale
	if PAIRS.has(cut):
		_split(cut, pos, fio, H / 1.75, portrait)
	if LONG_TAILS.has(cut):
		_extend_tail(pos, cut, SWING[style]["fitas"], portrait, H / 1.75, back)
	var pin := PackedFloat32Array()
	if casco > 0.0:
		pin.resize(n)
		pin.fill(1.0)
		for i in n:
			# O capacete comprime as raízes. Solta o comprimento aos poucos
			# na borda inferior para não dobrar as pontas contra o pescoço.
			if pos[i].y > o.y - r * 0.80:
				var q := pos[i] - o
				var u := (q / e).length()
				pin[i] = 1.0 - smoothstep(-0.80, -0.46, q.y / r)
				if u > 1.0:
					pos[i] = pos[i].lerp(o + q / u, 1.0 - pin[i])
	# a normal mistura a da fita com a da cabeça, e a tangente segue o fio: a luz corre pelo volume do penteado
	var tg := PackedFloat32Array()
	tg.resize(n * 4)
	for i in range(0, n - 1, 2):
		var t := fio[i * 3 + 1]
		var i1 := i + 2 if t < 0.999 and i + 2 < n and fio[i*3] == fio[(i+2)*3] else i
		var i0 := i - 2 if i >= 2 and fio[i * 3] == fio[(i - 2) * 3] else i
		var along := (pos[i1] + pos[i1 + 1]) - (pos[i0] + pos[i0 + 1])
		var f := (pos[i + 1] - pos[i]).cross(along)
		if f.dot(pos[i] - center) < 0.0:
			f = -f
		var radial := ((pos[i] + pos[i+1]) * 0.5 - center).normalized()
		var v := (f.normalized() * 0.61 + radial * 1.72).normalized()
		along = (along - v * along.dot(v)).normalized()
		# Curvatura transversal das fitas. A luz percorre o feixe
		# quando a cabeça gira, preservando a tangente da fibra.
		var edge := along.cross(v)
		if edge.dot(pos[i+1] - pos[i]) < 0.0:
			edge = -edge
		edge *= 0.10 + 0.18 * fio[i*3+2]
		for q in [i, i + 1]:
			nrm[q] = (v - edge if q == i else v + edge).normalized()
			tg[q * 4] = along.x
			tg[q * 4 + 1] = along.y
			tg[q * 4 + 2] = along.z
			tg[q * 4 + 3] = 1.0
	var out := {}
	if SPRINGS.has(style) and Gfx.at(Gfx.ALTA) and casco <= 0.0:
		out = _springs(style, cut, pos, cu, hd, H / 1.75)
	elif (LONG_TAILS.has(cut) or cut in ["rabos_duplos", "trancas_duplas"]) and Gfx.at(Gfx.MEDIA):
		out = _fitted_tails(cut, pos, cu, SWING[style], pin)
	elif SWING.has(style) and Gfx.at(Gfx.MEDIA):
		var e2 := _chain(style, d)
		var sw: Dictionary = SWING[style]
		var cw: PackedFloat32Array = e2["w"]
		for i in n:
			var grip := cw[i]
			if casco > 0.0 and grip >= 1.0:
				var free := minf(pin[i], pin[i ^ 1])
				# A parte fracionária guarda a mistura das correntes laterais.
				grip -= roundf((floorf(grip) - 1.0) * (1.0 - free))
			cu[i * 4 + 3] = grip
		if int(e2["correntes"]) > 0:
			var nos := PackedVector3Array()
			var nn := int(sw["pontos"])
			var mk: Array = e2["marcas"]
			for q in mk.size():
				var m: Array = mk[q]
				if (m[0] as PackedInt32Array).is_empty() and q % nn >= 2:
					nos.append(nos[q - 1] * 2.0 - nos[q - 2])      # poucos fios chegam aqui: a corrente segue reta
					continue
				if (m[0] as PackedInt32Array).is_empty():
					m = mk[nn + q % nn]                            # lado sem fio solto: anda com o de trás
				nos.append(_mean(pos, m[0]).lerp(_mean(pos, m[1]), m[2]))
			out = {"rabo": sw.has("fitas"), "correntes": e2["correntes"], "pontos": sw["pontos"], "ar": sw["ar"], "dobra": sw.get("dobra", 0.0), "grossura": sw["grossura"], "limite": sw.get("limite", 9.0),
				"rigidez": PackedFloat32Array(sw["rigidez"]), "segura": PackedFloat32Array(sw["segura"]), "nos": nos}
	# O comprimento que sobra abaixo do casco ou da nuca muda a inércia,
	# mesmo quando a topologia de partida é a mesma.
	if not out.is_empty():
		match cut:
			"rabo_longo", "rabo_gomos":
				out.merge({"ar":0.22, "dobra":42.0, "grossura":0.024, "rigidez":PackedFloat32Array([0,275,110,36,12,5])},true)
			"tranca_longa", "trancas_boxe":
				out.merge({"ar":0.115, "dobra":147.0, "grossura":0.015, "rigidez":PackedFloat32Array([0,294,117,46,15,6])},true)
			"bob_curto":
				out.merge({"rigidez":PackedFloat32Array([0,632,398,218]), "limite":0.37, "ar":0.090},true)
			"ondas_longas":
				out.merge({"rigidez":PackedFloat32Array([0,513,239,128,74]), "limite":0.69, "ar":0.13},true)
			"chanel_a":
				out.merge({"rigidez":PackedFloat32Array([0,575,310,158]), "limite":0.50, "ar":0.12},true)
			"shag":
				out.merge({"rigidez":PackedFloat32Array([0,370,197]), "limite":0.48, "ar":0.11},true)
			"camadas":
				out.merge({"rigidez":PackedFloat32Array([0,525,265,145,67]), "limite":0.73, "ar":0.13},true)
			"lob":
				out.merge({"rigidez":PackedFloat32Array([0,540,274,124]), "limite":0.61, "ar":0.127},true)
			"bixie":
				out.merge({"rigidez":PackedFloat32Array([0,610,282]), "limite":0.36, "ar":0.091},true)
			"mullet":
				out.merge({"rigidez":PackedFloat32Array([0,390,215]), "limite":0.40, "ar":0.108},true)
			"repicado":
				out.merge({"rigidez":PackedFloat32Array([0,590,332,182]), "limite":0.56},true)
			"surf":
				out.merge({"rigidez":PackedFloat32Array([0,550,290,164,85]), "limite":0.68, "ar":0.126},true)
			"nago_longo":
				out.merge({"rigidez":PackedFloat32Array([0,223,83]), "limite":0.68, "ar":0.087},true)
	var idx: Dictionary = d["idx"]
	var top: String = Gfx.pick(["longe", "meio", "tri"])      # nos níveis baixos, menos camadas mesmo de perto
	var arr := AthleteBody._arrays(pos, nrm, d["uv"], idx[top], d["bones"], d["weights"])
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_CUSTOM0] = cu
	if top == "tri" and casco <= 0.0:
		_wisps(arr, float(portrait.get("fase", 0.0)), style == "afro" or style == "cacheado", H / 1.75, style in ["rabo", "rabo_alto", "coque", "coque_baixo", "tranca"])
	var lods := {}
	for q: Array in [[0.004, "meio"], [0.011, "longe"]]:
		if (idx[q[1]] as PackedInt32Array).size() < (idx[top] as PackedInt32Array).size():
			lods[q[0]] = idx[q[1]]
	return {"arrays": arr, "lods": lods, "mat": "fios", "balanco": out,
		"fmt": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT}


## Fios que escapam do penteado em close. Acompanham o balanço da
## mecha de onde saem e se curvam em torno dela. Os demais níveis de
## detalhe continuam usando os índices originais, sem esta camada.
static func _wisps(a: Array, phase: float, curl: bool, scale: float, tied := false) -> void:
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	# UVs, ossos, pesos e índices vieram do molde compartilhado por todos.
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV].duplicate()
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var cu: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var bo: PackedInt32Array = a[Mesh.ARRAY_BONES].duplicate()
	var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS].duplicate()
	var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX].duplicate()
	var ratio := 0.81 if curl else 0.47
	var size := pos.size()
	for i in range(0, size, 2):
		var k := cu[i * 4]
		if k >= ratio:
			continue
		var t := cu[i * 4 + 1]
		var side := (pos[i + 1] - pos[i]).normalized()
		var arc := phase + k * 130.0 + t * (13.0 + 6.8 * k if curl else 4.0)
		var loose := sin(t * 2.85) * scale
		var spread := (side * sin(arc) + normal[i] * (1.3 + cos(arc))) * loose * (0.0035 if curl else 0.0026)
		if curl:
			# A mecha externa tem a mesma ligação que o cacho, mas
			# abre mais uma volta fina em torno da sua própria tangente.
			var tangent := Vector3(tg[i*4], tg[i*4+1], tg[i*4+2])
			var wrap := normal[i].cross(tangent).normalized()
			var direction := wrap * sin(arc) + normal[i] * cos(arc)
			var loose_end := smoothstep(0.14, 0.36, cu[i*4+2])
			spread = (0.0035 * normal[i] + (0.0028 + 0.0023 * k) * direction) * loose * loose_end
			side = (side * 0.34 + wrap * cos(arc) - normal[i] * sin(arc)).normalized()
		else:
			# Fios que se soltam perto das têmporas ou escapam da
			# escova cruzam a mecha sem formar uma franja rígida.
			var along := Vector3(tg[i*4], tg[i*4+1], tg[i*4+2])
			var bow := sin(PI * t) * (0.0018 + 0.0026 * sin(67.0 * k)) * scale
			spread += (side * (0.83 + 0.47 * sin(arc)) + normal[i] * 0.52) * bow
			spread += along * (0.0016 * cos(arc * 1.3) * t * scale)
		if tied:
			# Cabelo puxado: os fios soltos acompanham a escova e só se levantam 1 ou 2 mm, sem ficar em pé na cabeça.
			spread = spread.slide(normal[i]) * 0.55 + normal[i] * (0.0004 + 0.0016 * sin(PI * t) * k / ratio) * scale
		var width := (0.00072 if curl else 0.00038) * (1.0 - 0.82 * t * t) * scale
		width *= 0.88 + 0.15 * sin(93.0 * k + phase)
		var center := (pos[i + 1] + pos[i]) * 0.5 + spread
		var j := pos.size()
		var tangent := Vector3(tg[i*4], tg[i*4+1], tg[i*4+2])
		var fiber_normal := normal[i]
		if i > 0 and cu[i * 4 - 8] == k:
			# A luz acompanha a dobra do fio secundário. A fita original
			# define a tangente apenas no início de cada mecha.
			var path := center - (pos[j-2] + pos[j-1]) * 0.5
			if path.length_squared() > 0.00000001:
				tangent = tangent.lerp(path.normalized(), 0.44).normalized()
				var face := side.cross(tangent).normalized()
				if face.dot(fiber_normal) < 0.0:
					face = -face
				fiber_normal = fiber_normal.lerp(face, 0.50).normalized()
				tangent = tangent.slide(fiber_normal).normalized()
			tri.append(j - 2)
			tri.append(j + 1)
			tri.append(j - 1)
			tri.append(j - 2)
			tri.append(j)
			tri.append(j + 1)
		for v in range(i, i + 2):
			pos.append(center + side * (width if v == i + 1 else -width))
			normal.append(fiber_normal)
			uv.append(uv[v])
			col.append(col[v])
			for q in range(v * 4, v * 4 + 4):
				tg.append(tg[q] if q % 4 == 3 else tangent[q % 4])
				bo.append(bo[q])
				we.append(we[q])
				cu.append(1.0 - k if q == v * 4 else cu[q])
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = normal
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_CUSTOM0] = cu
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_BONES] = bo
	a[Mesh.ARRAY_WEIGHTS] = we
	a[Mesh.ARRAY_INDEX] = tri
