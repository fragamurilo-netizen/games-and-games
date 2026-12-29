class_name GymPommel
extends GymPerf
## Cavalo com alças (masculino): um círculo que não pode parar. fi é para onde as pernas apontam, vistas de cima (0 frente,
## 90 esquerda do ginasta, que é a direita de quem vê na TV, 180 atrás, 270 o outro lado). Quando elas passam por um lado,
## a mão daquele lado sai do cavalo ({left} ou {right} da tela, segurado) e volta antes de o corpo precisar dela. Mão na hora empurra o círculo; mão atrasada bate na
## perna, tira velocidade, e sem velocidade não há círculo.

const Bn := preload("res://scripts/athlete/bones.gd")
const TOPO := 1.15                 # couro
const ALCA := 1.287                # palma em cima da alça
const VAO := 0.21                  # metade da distância entre as alças
const ENTRA := 45.0                # mão sai
const VOLTA := 135.0               # mão volta
const PERNA := 66.0                # a perna já está em cima da mão

const LISTA := [
	["Tesouras", "tes", [
		["Duas tesouras à frente", 0.2, 1.2, {"q": 2, "alt": 34.0}],
		["Três tesouras altas", 0.3, 1.0, {"q": 3, "alt": 44.0}],
		["Quatro tesouras até a altura do ombro", 0.4, 0.84, {"q": 4, "alt": 54.0}]]],
	["Círculos", "circ", [
		["Quatro círculos nas alças", 0.2, 1.2, {"vt": 4}],
		["Círculos de pernas abertas", 0.3, 1.0, {"vt": 4, "fl": 1}],
		["Pernas abertas com giro completo", 0.5, 0.82, {"vt": 4, "fl": 1, "gira": 360.0}]]],
	["Numa alça só", "circ", [
		["Dois círculos numa alça", 0.2, 1.15, {"vt": 2, "uma": 1}],
		["Três círculos numa alça", 0.3, 0.98, {"vt": 3, "uma": 1}],
		["Círculos com giro numa alça", 0.4, 0.82, {"vt": 3, "uma": 1, "gira": 360.0}]]],
	["Viagem", "viaj", [
		["Viagem das alças ao couro", 0.2, 1.15, {"vt": 3, "pas": 2}],
		["Viagem de ponta a ponta", 0.4, 0.95, {"vt": 4, "pas": 4}],
		["Viagem de ida e volta", 0.5, 0.8, {"vt": 7, "pas": 8}]]],
	["Saída", "said", [
		["Saída baixa com giro", 0.2, 1.15, {"wf": 1.2, "baixa": 1}],
		["Saída pela parada de mãos", 0.4, 0.95, {"tw": 0.0}],
		["Saída pela parada com giro e meio", 0.5, 0.8, {"tw": 540.0}]]],
]
## Onde ficam as mãos em cada parada da viagem, do lado direito ao esquerdo do cavalo (centro das duas).
const PONTOS := [-0.52, -0.26, 0.0, 0.26, 0.52]

var fi := 180.0
# om (da classe de cima): voltas por segundo
var alt := 0.5                     # altura do quadril, 0 a 1
var no_ar := [false, false]        # mão fora do cavalo (esquerda, direita)
var sobe_em := [-1.0, -1.0]        # fase em que cada mão saiu
var desce_em := [-1.0, -1.0]
var bateu := [false, false]
var mx := [VAO, -VAO]              # onde cada mão apoia, no comprimento do cavalo
var alvo_c := 0.0                  # centro pedido das mãos
var voltas := 0.0
var passos := 0
var sentido := 1
var seguidas := 0                  # batidas seguidas
var qs := 0.0                      # soma da qualidade das mãos
var qn := 0
var ult_q := 0.0
var abre := 0.0                    # pernas abertas
var gira := 0.0                    # giro do corpo sobre o cavalo (graus)
var ps := 0.0                      # tesoura: balanço lateral das pernas (graus, + esquerda)
var pv := 0.0
var troca := 0.0                   # 0 a 1: pernas trocando
var frente := 1.0                  # qual perna está à frente
var feitas := 0
var pico := 0.0
var fez := false


static func lista(_k: String) -> Array:
	return LISTA


func _comeca() -> void:
	om = 0.8


func _run(dt: float) -> void:
	match st:
		"ini", "monta":
			if tt >= (1.8 if st == "ini" else 1.4):
				if st == "ini":
					_next()
				_comeca_el()
		"tes":
			_tesoura(dt)
		"circ":
			_circulo(dt)
		"sobe":
			# o embalo do círculo vira altura
			if tt >= 0.8:
				_go("parada")
		"parada":
			_balance(dt, 1.25)
			if in_a and float(e.get("tw", 0.0)) > 0.0:
				gira += 400.0 * dt
			if absf(lean) >= 1.0:
				_ded("Perdeu a parada de mãos", 0.5)
				e["perdeu"] = 1
				_desce()
			elif (hit_b and tt > 0.2) or tt > 5.0:
				_desce()
		"desce":
			if tt >= 0.62:
				var tw := float(e.get("tw", 0.0))
				if tw > 0.0:
					var d := absf(gira - tw)
					if d > 90.0:
						e["v"] = maxf(0.1, float(e["v"]) - 0.2)
					_ded("Giro incompleto na parada", 0.0 if d <= 15.0 else (0.1 if d <= 30.0 else (0.3 if d <= 60.0 else 0.5)))
				vq = float(e["vq"])
				var er := (rng.randfn(0.0, 7.0) + (1.0 - vq) * 34.0 * (1.0 if rng.randf() < 0.5 else -1.0)) / float(e["wf"])
				_toca(er + lean * 26.0)
				_go("pousa")
		"pousa":
			var fimp := _pousa(dt)
			if bool(po["fim"]) and not e.has("conta"):
				e["conta"] = 1
				e["ok"] = grade < 4 and not e.has("perdeu")
				forma(vq)
			if fimp:
				_next()
		"queda":
			if tt >= 3.2:
				_next()
				if i < E.size():
					_go("monta")
		"fim":
			if tt >= 1.0:
				done = true


## Entra no elemento sem quebrar o círculo: só as contas recomeçam.
func _comeca_el() -> void:
	if i >= E.size():
		return
	voltas = 0.0
	passos = 0
	qs = 0.0
	qn = 0
	gira = 0.0
	fez = false
	feitas = 0
	if str(e["t"]) == "tes":
		ps = 8.0
		pv = 70.0
		pico = 0.0
		_go("tes")
		return
	if st != "circ":
		fi = 180.0
		om = 0.86
		alt = 0.55
		no_ar = [false, false]
		alvo_c = 0.0
		mx = [VAO, -VAO]
	if str(e["t"]) == "viaj":
		sentido = 1 if alvo_c <= 0.0 else -1
	_alvos()
	if st != "circ":
		_go("circ")


func _vao() -> float:
	return 0.055 if int(e.get("uma", 0)) == 1 else (0.17 if absf(alvo_c) > 0.01 else VAO)


func _alvos() -> void:
	if int(e.get("uma", 0)) == 1:
		alvo_c = VAO
	elif str(e["t"]) in ["circ", "said"]:
		alvo_c = 0.0


func _tesoura(dt: float) -> void:
	# balanço lateral: empurrar para o lado que já vai dá altura
	var ajuda := in_dir.x * signf(pv) if absf(pv) > 12.0 else 0.0
	pv += (-9.6 * ps - in_dir.x * 0.0) * dt
	pv += signf(pv) * ajuda * 86.0 * (0.85 + 0.3 * hab("forca")) * dt
	pv *= 1.0 - 0.16 * dt
	var v0 := pv
	ps += pv * dt
	pico = maxf(pico, absf(ps)) if absf(ps) > 14.0 else pico
	troca = move_toward(troca, 0.0, dt * 3.2)
	if hit_a and troca <= 0.0 and tt > 0.3:
		# as pernas trocam no ponto mais alto; antes ou depois, batem
		var alto := absf(ps)
		var lento := absf(pv) / maxf(1.0, 3.1 * float(e["alt"]))
		var q := clampf(1.0 - lento * 0.9, 0.0, 1.0)
		troca = 1.0
		frente = -frente
		feitas += 1
		ult_q = q
		qs += q * clampf(alto / float(e["alt"]), 0.3, 1.0)
		qn += 1
		_ev("mao", q)
		if q < 0.35 or alto < 16.0:
			_ded("Tesoura fora do alto", 0.1 if q > 0.15 else 0.3)
			pv *= 0.6
			_ev("raspa", q)
		_ded("Tesoura baixa", 0.0 if alto >= float(e["alt"]) * 0.86 else (0.1 if alto >= float(e["alt"]) * 0.6 else 0.3))
	if feitas >= int(e["q"]) and troca <= 0.35 and signf(v0) != signf(ps):
		_fecha()
		return
	if tt > 4.0 + 1.6 * int(e["q"]):
		_ded("Pausa longa", 0.3)
		_fecha()


## Meia volta de cada vez: 0 = lado esquerdo (pernas de 0 a 180), 1 = lado direito.
func _circulo(dt: float) -> void:
	var f0 := fi
	fi += om * 360.0 * dt
	voltas += om * dt
	alt = lerpf(alt, clampf((om - 0.48) / 0.52, 0.0, 1.0), dt * 1.8)
	var fl := int(e.get("fl", 0)) == 1
	abre = move_toward(abre, 1.0 if in_a and str(e["t"]) != "said" else 0.0, dt * 3.4)
	for k in 2:
		var f := fposmod(fi - 180.0 * k, 360.0)
		var quer: bool = in_dir.x > 0.35 if k == 0 else in_dir.x < -0.35
		if quer and not no_ar[k] and f < 170.0:
			no_ar[k] = true
			sobe_em[k] = f if f > 4.0 else 4.0
			_ev("solta_mao", k)
		elif not quer and no_ar[k]:
			_apoia(k, f)
		if no_ar[k] and f >= 176.0 and f < 300.0:
			# passou da hora: o corpo cai um pouco até a mão chegar
			_apoia(k, 176.0)
		if not no_ar[k] and not bateu[k] and desce_em[k] < 0.0 and f >= PERNA and f < 120.0:
			bateu[k] = true
			_raspa(k)
		if no_ar[k] and hit_b and str(e["t"]) == "viaj" and not e.has("andou%d" % int(voltas * 2.0)):
			e["andou%d" % int(voltas * 2.0)] = 1
			_viaja(k)
	var h0 := int(floor(f0 / 180.0))
	if int(floor(fi / 180.0)) != h0:
		_meia(posmod(h0, 2))
		if st != "circ":
			return
	fi = fposmod(fi, 360.0)
	var g := float(e.get("gira", 0.0))
	if g > 0.0:
		gira = g * clampf(voltas / float(e["vt"]), 0.0, 1.0)
	if om < 0.44:
		_cai("Círculo parou")
		return
	match str(e["t"]):
		"said":
			_saida()
		"viaj":
			if passos >= int(e["pas"]) and voltas >= 1.0:
				_fecha()
			elif voltas >= float(e["vt"]) + 2.0:
				_ded("Viagem incompleta", 0.3)
				e["falhou"] = 1
				_fecha()
		_:
			if voltas >= float(e["vt"]):
				_fecha()
			elif fl and voltas > 0.8 and abre < 0.5 and not e.has("fechou"):
				e["fechou"] = 1
				_ded("Pernas fechadas", 0.3)


func _apoia(k: int, f: float) -> void:
	no_ar[k] = false
	desce_em[k] = f
	mx[k] = alvo_c + (_vao() if k == 0 else -_vao())
	_ev("mao", ult_q)


func _viaja(k: int) -> void:
	passos += 1
	if passos > int(e["pas"]):
		return
	# cada duas mãos, o corpo anda uma casa
	if passos % 2 == 1:
		var n := PONTOS.size()
		var c := 0
		for j in n:
			if absf(float(PONTOS[j]) - alvo_c) < 0.02:
				c = j
		if c + sentido < 0 or c + sentido >= n:
			sentido = -sentido
		alvo_c = PONTOS[c + sentido]
	_ev("passa", k)


## Fim de meia volta: a mão que tinha de sair saiu e voltou na hora?
func _meia(k: int) -> void:
	var q := 0.0
	if sobe_em[k] >= 0.0:
		var folga: float = 34.0 * wk * float(e["wf"])
		var d: float = desce_em[k] if desce_em[k] >= 0.0 else 176.0
		q = clampf(1.0 - (absf(sobe_em[k] - ENTRA) + absf(d - VOLTA)) * 0.5 / folga, 0.0, 1.0)
	if bateu[k]:
		q = 0.0
	else:
		seguidas = 0
	ult_q = q
	qs += q
	qn += 1
	var custo := 0.072 + 0.022 * abre + (0.014 if int(e.get("uma", 0)) == 1 else 0.0) + 0.012 * cansa
	om = om * (1.0 - custo) + (0.086 + 0.006 * hab("rotacao")) * smoothstep(0.0, 0.9, q)
	om = minf(om, 1.16)
	cansa = minf(1.0, cansa + 0.014)
	for j: Array in [sobe_em, desce_em]:
		j[k] = -1.0
	bateu[k] = false


func _raspa(k: int) -> void:
	seguidas += 1
	om *= 0.80
	alt *= 0.8
	_ded("Perna bateu no cavalo", 0.1 if seguidas == 1 else 0.3)
	_ev("raspa", k)
	if seguidas >= 2 or om < 0.52:
		_cai("Bateu e parou")


func _saida() -> void:
	var baixa := int(e.get("baixa", 0)) == 1
	if voltas > 5.0:
		_ded("Pausa longa", 0.3)
		e["vq"] = 0.2
		_desce()
		return
	if hit_a and voltas > 0.4:
		# {a} com as pernas atrás: o círculo sobe
		var d := absf(wrapf(fi - 180.0, -180.0, 180.0))
		var q := clampf(1.0 - d / 80.0, 0.0, 1.0) * clampf((om - 0.45) / 0.4, 0.0, 1.0)
		if d > 80.0:
			_ded("Impulso fora do ponto", 0.1)
			_ev("cedo")
			return
		e["vq"] = q
		vq = q
		gira = 0.0
		no_ar = [false, false]
		mx = [VAO, -VAO]
		_ev("solta", "said")
		if baixa:
			_go("desce")
			return
		if q < 0.3:
			_ded("Subida sem embalo", 0.3)
		lean = (1.0 - q) * 0.62 * (1.0 if rng.randf() < 0.5 else -1.0)
		leanv = lean * 0.6
		_go("sobe")


func _desce() -> void:
	if not e.has("vq"):
		e["vq"] = 0.3
	_ev("solta", "said")
	_go("desce")


func _fecha() -> void:
	var q := qs / maxf(1.0, qn)
	e["f"] = q
	e["ok"] = not e.has("falhou")
	_ded("Ritmo e amplitude", 0.0 if q >= 0.78 else (0.1 if q >= 0.55 else 0.3))
	if str(e["t"]) != "tes":
		_ded("Quadril baixo", 0.0 if alt > 0.62 else (0.1 if alt > 0.4 else 0.3))
	forma(q)
	_ev("fecha", q)
	_next()
	_comeca_el()


func _cai(txt: String) -> void:
	falls += 1
	e["ok"] = false
	_ded("Queda", 1.0)
	seguidas = 0
	_ev("queda", 0)
	e["porque"] = txt
	_go("queda")


# ------------------------------------------------------------------ robô e rivais

func ai() -> Array:
	var a := false
	var b := false
	var d := Vector2.ZERO
	var h := clampf(hab("rotacao"), 0.0, 1.0)
	match st:
		"pousa":
			return [false, false, Vector2(_ai_pouso(), 0)]
		"tes":
			d.x = signf(pv) if absf(ps) < float(e["alt"]) * 1.05 else 0.0
			var lado := int(signf(ps)) + 2 * feitas
			if int(aip.get("tl", -99)) != lado:
				aip["tl"] = lado
				aip["te"] = absf(rng.randfn(0.0, lerpf(0.5, 0.12, h)))
			a = troca <= 0.0 and absf(ps) > float(e["alt"]) * 0.72 and absf(pv) < (0.12 + float(aip["te"])) * 3.1 * float(e["alt"]) and not in_a
		"circ":
			for k in 2:
				var f := fposmod(fi - 180.0 * k, 360.0)
				if f < 180.0:
					var id := int(floor(voltas * 2.0 + 0.001)) * 2 + k + i * 1000
					if int(aip.get("mi", -1)) != k + 10 * i or f < float(aip.get("mf", 0.0)):
						aip["mi"] = k + 10 * i
						var sg := lerpf(15.0, 4.5, h) * (3.0 if _falha("rotacao") else 1.0)
						aip["m0"] = ENTRA + rng.randfn(0.0, sg)
						aip["m1"] = VOLTA + rng.randfn(0.0, sg)
						aip["mb"] = rng.randf() < 0.86 + 0.13 * h
					aip["mf"] = f
					if f >= float(aip["m0"]) and f < float(aip["m1"]):
						d.x = 1.0 if k == 0 else -1.0
						b = str(e["t"]) == "viaj" and bool(aip["mb"]) and no_ar[k] and not in_b and passos < int(e["pas"])
			if int(e.get("fl", 0)) == 1:
				a = true
			elif str(e["t"]) == "said":
				if not aip.has("sa"):
					aip["sa"] = rng.randfn(0.0, lerpf(34.0, 9.0, h))
				var dd := wrapf(fi - 180.0 - float(aip["sa"]), -180.0, 180.0)
				a = voltas > 0.6 and dd >= 0.0 and dd < 30.0 and not in_a
		"parada":
			d.x = _ai_eq(0.7)
			var tw := float(e.get("tw", 0.0))
			if not aip.has("ge"):
				aip["ge"] = rng.randfn(0.0, lerpf(24.0, 6.0, h))
			a = tw > 0.0 and gira < tw + float(aip["ge"]) - 6.0
			b = not a and tt > 0.5 and not in_b
	return [a, b, d]


# ------------------------------------------------------------------ cenário e desenho

static func cenario(_s: Routine, b: Build) -> void:
	PropsGinastica.pommel(b, Transform3D.IDENTITY)
	PropsGinastica.mat(b, Vector3(0, 0, 0), 5.6, 5.6, 0.09)


static func marca(_s: Routine) -> Array:
	return [Vector3(0, 0.1, 1.15), Vector3(-3.6, 0, 4.5), PI]


static func _dir(graus: float, alto: float) -> Vector3:
	var f := deg_to_rad(graus)
	var e := deg_to_rad(alto)
	return Vector3(sin(f) * cos(e), sin(e), cos(f) * cos(e))


## Palma em cima da alça ou do couro, no ponto x do cavalo.
static func _mao(x: float, z: float, k: int, yaw: float) -> Array:
	var na_alca := absf(absf(x) - VAO) < 0.075 and absf(z) < 0.11
	var y := ALCA if na_alca else TOPO + 0.012
	var sg := 1.0 if k == 0 else -1.0
	# na alça a mão envolve o arco; no couro abre com os dedos para fora
	var fora := Basis(Vector3.UP, yaw) * (Vector3(sg * 0.7, -0.75, 0.38) if na_alca else Vector3(sg, -0.42, 0.4))
	return [Vector3(x, y, z), fora, Vector3(0, -1, 0), 1.0]


static func desenha(s: Routine, v: Routine.View, dt: float) -> void:
	var p := v.p as GymPommel
	var a := v.a
	var d := v.d
	var L := GymDraw.braco(a)
	a.layers = {}
	# mãos: cada uma vai do cavalo ao ar e volta
	var lv: Array = d.get("lv", [0.0, 0.0])
	var hx: Array = d.get("hx", [VAO, -VAO])
	for k in 2:
		var ar: bool = p.no_ar[k] and p.st == "circ"
		if p.st == "tes":
			ar = (p.ps > 26.0 and k == 0) or (p.ps < -26.0 and k == 1)
		elif p.st in ["circ", "sobe"] and absf(float(hx[k]) - float(p.mx[k])) > 0.03:
			ar = true          # troca de alça: a mão passa por cima, não escorrega
		lv[k] = move_toward(float(lv[k]), 1.0 if ar else 0.0, dt * 9.0)
		hx[k] = lerpf(float(hx[k]), float(p.mx[k]) if not ar else p.alvo_c + (p._vao() if k == 0 else -p._vao()) if not p.e.is_empty() else float(p.mx[k]), 1.0 - exp(-dt * 16.0))
	d["lv"] = lv
	d["hx"] = hx
	match p.st:
		"ini", "monta":
			# de frente para o cavalo, salta para o apoio com uma perna de cada lado
			var T0 := 1.8 if p.st == "ini" else 1.4
			var u := p.tt / T0
			var w := smoothstep(0.35, 0.95, u)
			var mao := [_mao(VAO, 0.0, 0, 0.0), _mao(-VAO, 0.0, 1, 0.0)]
			var S := Vector3(0, ALCA + L * 0.99, 0.0)
			var t := Vector3(0, -1, 0.02)
			if w <= 0.0:
				a.ik = {}
				a.position = Vector3(0, 0.1, -0.55)
				a.rotation = Vector3.ZERO
				a.set_rig(s._stand(a, 0.25 * smoothstep(0.1, 0.35, u), {"al": Vector3(62, 6, 0), "ar": Vector3(62, 6, 0), "el": 12.0, "er": 12.0}), 0.15)
				return
			var S0 := Vector3(0, 0.1 + a.hip_h * 1.5, -0.45)
			var tes := 0.62 * w
			var lado := sin(w * PI) * 0.8
			GymDraw.corpo(a, S0.lerp(S, w), t, Vector3(0.12 + lado, -1.0, tes), Vector3(-0.12, -1.0, -tes), Vector3(0, 0, 1), mao, [0.8, 0.8], 0.08)
			d["fr"] = 1.0
		"tes":
			var u := smoothstep(0.0, 1.0, p.troca)
			d["fr"] = lerpf(p.frente, -p.frente, u)
			var fr := float(d["fr"])
			var ang := p.ps * (1.0 if absf(p.ps) < 200.0 else 1.0)
			var sx := sin(deg_to_rad(ang))
			var S := Vector3(-0.24 * sx, ALCA + L * lerpf(0.99, 0.93, absf(sx)), 0.0)
			var t := Vector3(0.42 * sx, -1.0, 0.0)
			var base := Vector3(sx * 1.05, -cos(deg_to_rad(ang)), 0.0)
			# a perna que passa por cima sobe mais; na troca as duas se cruzam no alto
			GymDraw.corpo(a, S, t, base + Vector3(0.10, 0.08 * absf(sx), 0.52 * fr), base + Vector3(-0.10, 0.08 * absf(sx), -0.52 * fr), Vector3(0, 0, 1), _maos(p, hx, lv, 0.0), [0.85, 0.85])
		"circ":
			_d_circulo(a, p, d, hx, lv, L, 0.0)
		"sobe":
			_d_circulo(a, p, d, hx, lv, L, smoothstep(0.0, 1.0, p.tt / 0.8))
		"parada":
			_d_parada(a, p, L)
		"desce":
			var u := clampf(p.tt / 0.62, 0.0, 1.0)
			if str(d.get("st", "")) != "desce":
				d["d0"] = a.position
				d["r0"] = a.rig.duplicate()
			a.ik = {}
			var p0: Vector3 = d["d0"]
			var baixa := int(p.e.get("baixa", 0)) == 1
			var yf := 0.0 if baixa else fposmod(p.gira, 360.0)
			var chega := Vector3(0, 0.1, 1.05)
			a.position = p0.lerp(chega + Vector3(0, a.hip_h, 0), u) + Vector3(0, 0.42 * sin(u * PI), 0)
			var r := Routine.Air_open()
			r["al"] = Vector3(lerpf(150, 70, u), 22, 0)
			r["ar"] = r["al"]
			r["rot"] = Vector3(lerpf(80.0 if baixa else 180.0, 0.0, smoothstep(0.0, 0.92, u)), 0, 0)
			a.rotation_degrees = Vector3(0, yf + (180.0 * u if baixa else 0.0), 0)
			a.set_rig(r, 0.12)
			a.grip = [0.3, 0.3]
			d["endp"] = chega
			d["yawf"] = yf + (180.0 if baixa else 0.0)
			d["res"] = 0.0
			d["sgl"] = 1.0
		"queda":
			a.ik = {}
			if str(d.get("st", "")) != "queda":
				d["lastp"] = a.position
				d["qx"] = signf(sin(deg_to_rad(p.fi)))
			var fp: Vector3 = d["lastp"]
			var w := clampf(p.tt / 0.5, 0.0, 1.0)
			a.rotation_degrees = Vector3.ZERO
			var gp := Vector3(fp.x * 0.6, 0.1, -1.0)
			a.position = Vector3(lerpf(fp.x, gp.x, w), 0.1 + maxf(0.0, fp.y - a.hip_h - 0.1) * (1.0 - w * w), lerpf(fp.z, gp.z, w))
			a.set_rig(s._fall_rig(a, maxf(0.0, p.tt - 0.25), -50.0), 0.1)
			a.grip = [0.3, 0.3]
		_:
			GymDraw.pousa(s, v, d.get("endp", Vector3(0, 0.1, 1.05)), 0.0, 1.0, dt)


static func _maos(p: GymPommel, hx: Array, lv: Array, yaw: float) -> Array:
	var out: Array = []
	var c: float = (float(hx[0]) + float(hx[1])) * 0.5
	for k in 2:
		var x: float = float(hx[k]) - c
		var g := _mao(c + x * cos(yaw), -x * sin(yaw) * 0.62, k, yaw)
		var l := smoothstep(0.0, 1.0, float(lv[k]))
		var sg := 1.0 if k == 0 else -1.0
		g[0] = (g[0] as Vector3) + Basis(Vector3.UP, yaw) * Vector3(sg * 0.30, 0.30, 0.10) * l
		g[1] = (g[1] as Vector3).lerp(Basis(Vector3.UP, yaw) * Vector3(sg, 0.45, 0.4), l)
		g[3] = 1.0 - l
		out.append(g)
	return out


static func _d_circulo(a: Athlete, p: GymPommel, d: Dictionary, hx: Array, lv: Array, L: float, w: float) -> void:
	var yaw := deg_to_rad(p.gira) if float(p.e.get("gira", 0.0)) > 0.0 else 0.0
	var mao := _maos(p, hx, lv, yaw)
	var f := p.fi
	# peso na mão que ficou
	var c := (float(hx[0]) + float(hx[1])) * 0.5
	var px := (float(hx[1]) * float(lv[0]) + float(hx[0]) * float(lv[1]) + c * maxf(0.0, 1.0 - float(lv[0]) - float(lv[1]))) / maxf(1.0, float(lv[0]) + float(lv[1]))
	px = c + (px - c) * cos(yaw)
	var ld := _dir(f + rad_to_deg(yaw), 0.0)
	var baixo: float = ALCA if absf(absf(px) - VAO) < 0.1 else TOPO
	var inc := deg_to_rad(23.0)
	var S := Vector3(px, baixo + L * cos(inc) * 0.985, 0.0) - ld * L * sin(inc)
	var ep := lerpf(50.0, 38.0, p.alt)
	var t := (ld * cos(deg_to_rad(ep)) + Vector3.DOWN * sin(deg_to_rad(ep))).normalized()
	var sobe := lerpf(-9.0, 5.0, p.alt)
	var ab := 46.0 * p.abre
	# pernas abertas: a que vai na frente passa alta, a de trás baixa
	var pe := _dir(f + rad_to_deg(yaw) + ab, sobe + 20.0 * p.abre * sin(deg_to_rad(f + 40.0)))
	var pd := _dir(f + rad_to_deg(yaw) - ab, sobe - 20.0 * p.abre * sin(deg_to_rad(f - 40.0)))
	var fr := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	if w > 0.0:
		var S1 := Vector3(0, ALCA + L * 0.99, 0)
		S = S.lerp(S1, w)
		t = t.lerp(Vector3.UP, w).normalized()
		pe = pe.lerp(Vector3.UP, smoothstep(0.1, 0.9, w)).normalized()
		pd = pd.lerp(Vector3.UP, smoothstep(0.1, 0.9, w)).normalized()
	GymDraw.corpo(a, S, t, pe, pd, fr, mao, [lerpf(0.85, 0.3, float(lv[0])), lerpf(0.85, 0.3, float(lv[1]))])


static func _d_parada(a: Athlete, p: GymPommel, L: float) -> void:
	# cada mão pisa de meia em meia volta
	var yaw := deg_to_rad(p.gira)
	var mao: Array = []
	for k in 2:
		var b := (p.gira + 90.0 * k) / 180.0
		var ang := (floorf(b) + smoothstep(0.35, 0.95, b - floorf(b))) * 180.0 - 90.0 * k
		if p.gira <= 0.0:
			ang = 0.0
		var y := deg_to_rad(ang)
		var lev := sin(smoothstep(0.35, 0.95, b - floorf(b)) * PI) if p.gira > 0.0 else 0.0
		var sg := 1.0 if k == 0 else -1.0
		var g := _mao(sg * VAO * cos(y), -sg * VAO * 0.55 * sin(y), k, yaw)
		g[0] = (g[0] as Vector3) + Vector3(0, 0.10 * lev, 0)
		mao.append(g)
	var ln := clampf(p.lean, -1.1, 1.1)
	var up := Vector3(sin(ln * 0.24), cos(ln * 0.24), 0.0)
	GymDraw.corpo(a, Vector3(0, ALCA + L * 0.985, 0), up, up, up, Basis(Vector3.UP, yaw) * Vector3(0, 0, 1), mao, [0.85, 0.85])


static func camera(_s: Routine, v: Routine.View, cam: TvCam) -> void:
	var p := v.p
	var q := v.a.position
	if p.st in ["desce", "pousa", "fim"]:
		cam.to(Vector3(2.8, 1.7, 5.0), Vector3(0, 1.0, 0.8), 40, 3.4)
	else:
		cam.to(Vector3(2.0 + q.x * 0.4, 2.35, 4.7), Vector3(q.x * 0.5, 1.45, 0), 36, 2.4)


static func painel(s: Routine, h: Hud, p: GymPommel) -> void:
	var e := p.e
	var cx := h.W * 0.5
	match p.st:
		"tes":
			var r := Rect2(cx - 260, h.H - 156, 520, 22)
			h.rect(r.grow(6), Color(Hud.NAVY, 0.88), 10)
			var k := 260.0 / 75.0
			var al := float(e["alt"]) * 0.86 * k
			h.rect(Rect2(r.position.x, r.position.y, 260.0 - al, 22), Hud.GOLD, 4)
			h.rect(Rect2(cx + al, r.position.y, 260.0 - al, 22), Hud.GOLD, 4)
			h.draw_circle(Vector2(cx + clampf(p.ps, -75.0, 75.0) * k, r.position.y + 11), 14, Color.WHITE, true, -1, true)
			h.text(Vector2(cx, h.H - 184), "TESOURAS  %d DE %d" % [p.feitas, int(e["q"])], 24, Hud.WHITE, "destaque", 0, 5)
			h.hint("{left}{right} empurram para o lado do balanço  ·  {a} troca as pernas no ponto mais alto", h.H - 50, 23)
		"circ":
			_relogio(h, p, Vector2(cx, h.H - 214))
			var txt := ""
			var tot := float(e.get("vt", 1))
			match str(e["t"]):
				"viaj":
					txt = "VIAGEM  %d DE %d" % [mini(p.passos, int(e["pas"])), int(e["pas"])]
				"said":
					txt = "SAÍDA"
				_:
					txt = "VOLTA  %d DE %d" % [mini(int(p.voltas) + 1, int(tot)), int(tot)]
			h.text(Vector2(cx, h.H - 356), txt, 26, Hud.GOLD, "destaque", 0, 6)
			var dica := "{left} e {right}: tire a mão quando as pernas chegarem e devolva quando passarem"
			if str(e["t"]) == "viaj":
				dica = "{left} e {right} no ritmo  ·  com a mão no ar, {b} põe ela uma casa adiante"
			elif str(e["t"]) == "said":
				dica = "Mantenha o ritmo  ·  {a} com as pernas atrás sobe para a saída"
			elif int(e.get("fl", 0)) == 1:
				dica = "Segure {a} com as pernas abertas  ·  {left} e {right} no ritmo"
			h.hint(dica, h.H - 50, 23)
		"sobe", "parada":
			s._hud_eq(h, p)
			var tw := float(e.get("tw", 0.0))
			if tw > 0.0:
				h.bar(Rect2(cx - 260, h.H - 156, 520, 22), p.gira / tw / 1.2, Hud.TEAL, Vector2((tw - 30.0) / tw / 1.2, (tw + 30.0) / tw / 1.2), Vector2((tw - 15.0) / tw / 1.2, (tw + 15.0) / tw / 1.2), "GIRO NA PARADA")
			h.hint(("Segure {a} para girar  ·  " if tw > 0.0 else "") + "{left}{right} equilibra  ·  {b} desce", h.H - 50, 24)
		"queda":
			h.text(Vector2(cx, h.H - 150), "%s: 1 PONTO A MENOS" % str(e.get("porque", "Queda")).to_upper(), 30, Hud.CORAL, "destaque", 0, 6)


## O cavalo visto de cima: o ponteiro são as pernas, os arcos são a hora de cada mão ficar no ar.
static func _relogio(h: Hud, p: GymPommel, c: Vector2) -> void:
	var rad := 92.0
	h.draw_circle(c, rad + 18, Color(Hud.NAVY, 0.82), true, -1, true)
	h.draw_arc(c, rad, 0, TAU, 56, Color(1, 1, 1, 0.15), 7, true)
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var meio := 0.0 if k == 0 else PI
		var on: bool = p.no_ar[k]
		h.draw_arc(c, rad, meio - deg_to_rad(45), meio + deg_to_rad(45), 24, Color(Hud.GOLD, 1.0 if on else 0.55), 13, true)
		h.arrow(c + Vector2(x * (rad + 40), 0), "▶" if k == 0 else "◀", 15, Hud.GOLD if on else Hud.WHITE)
	h.rect(Rect2(c.x - 62, c.y - 11, 124, 22), Color("#b98a52"), 9)
	for k in 2:
		var x: float = float(p.mx[k]) / 0.8 * 62.0
		h.draw_circle(c + Vector2(x, 0), 8 if not p.no_ar[k] else 4, Color.WHITE if not p.no_ar[k] else Color(1, 1, 1, 0.5), true, -1, true)
	var f := deg_to_rad(p.fi)
	var o := Vector2(sin(f), cos(f))
	h.draw_line(c + o * 14.0, c + o * rad, Color.WHITE if p.ult_q > 0.4 else Hud.CORAL, 6, true)
	h.draw_circle(c + o * rad, 11, Color.WHITE, true, -1, true)
	h.bar(Rect2(c.x + 190, c.y - 80, 22, 160), clampf((p.om - 0.44) / 0.72, 0.0, 1.0), Hud.TEAL if p.om > 0.62 else Hud.CORAL, Vector2(0.45, 1.0), Vector2(-1, -1), "RITMO")
