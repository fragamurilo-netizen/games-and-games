class_name Tenista
extends RefCounted
## O corpo de quem joga com raquete (tênis, mesa, badminton e squash): arma o golpe assim que a bola sai da raquete do outro, corre com a raquete pronta, planta os pés,
## bate no instante exato e volta para o meio. Quem chama é `RacketSport._pose`; aqui não há regra de jogo, só movimento.

const Bn := preload("res://scripts/athlete/bones.gd")
const SAQUES := {"tenis": "saque", "mesa": "m_saque", "badminton": "b_saque", "squash": "s_saque"}
const ESPERAS := {"tenis": "direita", "mesa": "m_direita", "badminton": "b_alto", "squash": "s_direita"}      # o primeiro quadro é a posição de pronto
const SAIDA := {"tenis": 0.44, "mesa": 0.20, "badminton": 0.30, "squash": 0.34}      # depois disto o golpe cede lugar à corrida

var a: Athlete
var i := 0
var kind := "tenis"
var _dz := 0.0                      # 0 a 1: quanto o corpo está na pose de quem desliza (saibro)
var _dz_alvo := 0.0
var modo := ""                       # anda, espera, corre, golpe, saque
var n := ""                          # golpe em curso
var de := ""                         # golpe anterior, enquanto um vira o outro
var mix := 1.0
var tc := 9.0                        # tempo em relação à batida
var bola := Vector3.ZERO             # onde a bola é batida (mundo)
var alvo := Vector3.ZERO             # o mesmo no espaço do atleta, congelado depois da batida
var bateu := false
var pernas: Pernas
var torce := 0.0                     # quanto o tronco gira a mais que o quadril durante a corrida (graus)
var yaw := 0.0
var frente := 0.0                    # giro de quem olha a rede
var avanco := 0.0                    # metros para a frente que o golpe andou e a prova precisa somar à posição
var _arm := Vector2.ZERO
var _w_ik := 0.0
var _plant_in := 1.0
var _agora := false
var _pende := Vector2.ZERO           # quanto o tronco pende para a bola durante a corrida (graus: para a frente, para o lado)


func _init(p_a: Athlete, p_i: int, p_kind := "tenis") -> void:
	a = p_a
	i = p_i
	kind = p_kind
	pernas = Pernas.new(11 + i * 17)


func k() -> float:
	return a.hip_h / 0.95


## Sem confirmação ainda existe tempo para pedir a batida. Desacelera
## junto à bola com a mesma tangente nas duas pontas. Os pés continuam
## no tempo da trajetória e a janela dos comandos é a da simulação.
static func swing_time(eta: float, ready: bool) -> float:
	const RESERVE := 0.012
	if ready or eta >= 2.0 * RESERVE:
		return maxf(eta, 0.0)
	var lead := maxf(eta, 0.0)
	return RESERVE + lead * lead / (4.0 * RESERVE)


func nome_saque() -> String:
	return SAQUES[kind]


## Posição de pronto do esporte.
func _pronto() -> Dictionary:
	var e: String = ESPERAS[kind]
	return Golpe.quadro(e, Golpe.inicio(e), k())


## Qual golpe serve para a bola que chega, no esporte deste corpo. btn: o botão já escolhido, se houver.
func qual(hp: Vector3, lado: float, voleio: bool, btn: String, longe := 0.0) -> String:
	var d := lado > 0.0
	match kind:
		"mesa":
			if btn == "b":
				return "m_corte_d" if d else "m_corte_e"
			return "m_direita" if d else "m_esquerda"
		"badminton":
			if hp.y > 1.85:
				return "b_smash" if btn == "x" else "b_alto"
			if hp.y > 1.15:
				return "b_meia_d" if d else "b_meia_e"
			return "b_baixa_d" if d else "b_baixa_e"
		"squash":
			if hp.y > 1.90:
				return "s_alto"
			if hp.y > 1.22:
				return "s_voleio_d" if d else "s_voleio_e"
			return "s_direita" if d else "s_esquerda"
	return escolhe(hp, lado, voleio, btn == "b", longe)


## Os golpes do tênis.
static func escolhe(hp: Vector3, lado: float, voleio: bool, corte: bool, longe := 0.0) -> String:
	if hp.y > (2.0 if voleio else 2.1):
		return "smash"
	if voleio:
		return "voleio_d" if lado > 0.0 else "voleio_e"
	if lado > 0.0:
		return "direita_cortada" if corte or longe > 0.75 else "direita"
	return "cortada" if corte or longe > 0.6 or hp.y > 1.55 else "esquerda"


func arma(novo: String) -> void:
	if novo == n:
		return
	de = n if modo in ["corre", "golpe"] and n != "" and tc < 0.0 else ""
	mix = 0.0 if de != "" else 1.0
	n = novo


## Um passo de animação.
## d: p (posição), v (velocidade), base (giro de quem olha a rede), estado (anda, espera, bola, saque), falta (s até a batida),
##    ponto (onde bate, mundo), preciso (velocidade que ainda falta para chegar), sai (0..1 saltinho do outro bater)
func passo(d: Dictionary, dt: float) -> void:
	var p: Vector3 = d["p"]
	var v: Vector3 = d["v"]
	var base: float = d["base"]
	var est: String = d["estado"]
	var sp := v.length()
	a.position = p
	frente = base
	_dz_alvo = float(d.get("desliza", 0.0))
	if mix < 1.0:
		mix = minf(1.0, mix + dt / 0.16)
	# A passada e o golpe usam pesos diferentes para a empunhadura.
	# Começa o apoio com a contribuição que a mão já tinha na corrida.
	_plant_in = _w_ik if modo == "corre" else minf(1.0, _plant_in + dt / 0.10)
	# O ponto pode acabar no meio da preparação, antes de bate().
	# O braço termina o gesto por inércia durante a volta à posição.
	var cancelled := est in ["anda", "espera"] and not bateu and tc < 0.0
	for hand: String in ["mao_d", "mao_e"]:
		if cancelled and a.ik.has(hand):
			var grip: Dictionary = a.ik[hand]
			grip["w"] = move_toward(float(grip["w"]), 0.0, dt / 0.12)
			if float(grip["w"]) > 0.0:
				continue
		a.ik.erase(hand)
	var before := a.hip_offset.rotated(Vector3.UP, a.rotation.y)
	a.hip_offset *= exp(-dt * 8.0)
	match est:
		"saque":
			modo = "saque"
			tc = float(d["tc"])
			_golpe(dt, v, base, d)
			return
		"bola":
			tc = -float(d["falta"])
			bola = d["ponto"]
			bateu = false
			# parado ou chegando: pés no chão e o golpe de corpo inteiro. Longe ainda: corre com a raquete armada.
			var planta := sp < 1.1 or (tc > -0.34 and float(d["preciso"]) < 3.0)
			if modo == "golpe" and (sp < 2.2 or tc > -0.45):
				planta = true
			if modo == "corre" and tc > -0.17 and sp > 2.0:
				planta = false
			if _dz_alvo > 0.0 and tc > -0.30:
				planta = true      # chega deslizando: o golpe sai com os dois pés no chão
			if kind == "mesa":
				planta = true      # em volta da mesa são só passos curtos, nunca uma corrida
			if planta and tc > Golpe.inicio(n) - 0.05:
				modo = "golpe"
				_golpe(dt, v, base, d)
			elif sp > 0.5:
				modo = "corre"
				_corre(dt, v, base, float(d.get("chega", -tc)))
				a.hip_offset = before.rotated(Vector3.UP, -yaw).move_toward(a.hip_offset, dt * 7.5)
			else:
				modo = "espera"
				_espera(dt, v, base, d)
			return
	if n != "" and bateu:
		# no quadro da batida a bola está na raquete; o tempo do golpe só anda a partir do próximo
		tc = tc + dt if not _agora else 0.0
		if _agora and modo == "corre":
			# O último passo ocorre entre bate() e a pose. Congela o alvo
			# em relação à posição em que o atleta realmente bateu.
			alvo = Basis(Vector3.UP, -base) * (bola - a.position)
		_agora = false
		var sai: float = SAIDA[kind] if n != "saque" else 0.55
		if tc < Golpe.fim(n) and not (tc > sai and (sp > (1.3 if kind != "mesa" else 9.0) and _dz_alvo <= 0.0 or n == "saque")):
			if modo == "corre" and tc < 0.34:
				_corre(dt, v, base)
				a.hip_offset = before.rotated(Vector3.UP, -yaw).move_toward(a.hip_offset, dt * 7.5)
			else:
				modo = "golpe"
				_golpe(dt, v, base, d)
			return
		if n == "saque":
			avanco = 0.55 * k()
			a.position = p + Basis(Vector3.UP, base) * Vector3(0, 0, avanco)
		n = ""
		bateu = false
	if est == "anda":
		modo = "anda"
		_anda(dt, v, base)
	elif sp > 0.5 or (modo == "desloca" and sp > 0.25):
		modo = "desloca"
		_desloca(dt, v, base)
	else:
		modo = "espera"
		_espera(dt, v, base, d)


## A raquete encontrou (ou furou) a bola agora.
func bate(ponto: Vector3) -> void:
	bola = ponto
	bateu = true
	_agora = true
	tc = 0.0
	# no referencial do golpe: a posição do atleta, de frente para a rede, ainda que ele esteja correndo de lado
	alvo = Transform3D(Basis(Vector3.UP, frente), a.position).affine_inverse() * bola


func _quadro(t: float) -> Dictionary:
	var r := Golpe.quadro(n, t, k())
	if mix < 1.0 and de != "":
		var o := Golpe.quadro(de, t, k())
		var w := smoothstep(0.0, 1.0, mix)
		for c: String in r:
			if c == "q":
				r[c] = (o[c] as Quaternion).slerp(r[c], w)
			elif r[c] is Vector3:
				r[c] = (o[c] as Vector3).lerp(r[c], w)
			elif r[c] is Vector2:
				r[c] = (o[c] as Vector2).lerp(r[c], w)
	return r


func _golpe(dt: float, v: Vector3, base: float, d: Dictionary) -> void:
	# Na passada lateral o estabilizador da cabeça guarda o olhar
	# no espaço do corredor. Ao plantar para golpear, a nova frente
	# é a da rede. Transporta o olhar para esse referencial antes
	# de amortecer, evitando a inversão do giro perto de meia volta.
	var change := Quaternion(Vector3.UP, angle_difference(base, a.rotation.y))
	# A passada adicional da corrida também muda de referencial. Sem
	# isso, plantar depois de correr de costas invertia o avanço da bacia.
	a.hip_offset = change * a.hip_offset
	if a.acabamento._cab_w > 0.0:
		a.acabamento._cab = (change * a.acabamento._cab).normalized()
	yaw = base
	a.rotation.y = base
	# o giro que o tronco trazia da corrida se desfaz dentro do golpe
	if tc < -0.12 or bateu:
		_destorce(dt * 2.0)
	else:
		torce = 0.0
		_pende = Vector2.ZERO
		_destorce(dt)
	var r := _quadro(tc)
	if modo != "saque" or tc > -0.4:
		if not bateu:
			# onde o corpo vai estar quando a bola chegar
			var q := a.position + v * minf(-minf(tc, 0.0), 0.30) * 0.55
			alvo = (Transform3D(Basis(Vector3.UP, base), q)).affine_inverse() * bola
		Golpe.ajusta(r, n, tc, alvo, k())
		# Na esquerda baixa tomada junto ao corpo, o deslocamento até
		# a peteca levaria o punho de volta por dentro do ombro. Abre
		# o arco só após a batida e reencontra a recuperação original.
		if n == "b_baixa_e" and bateu and tc > 0.0 and tc < 0.18:
			var clearance := Vector3(1, 0, 1).normalized()
			var inward := (Golpe.contato(n, k()) - alvo).dot(clearance)
			var arc := smoothstep(0.0, 0.055, tc) * (1.0 - smoothstep(0.055, 0.18, tc))
			var close := smoothstep(0.20, 0.48, inward / k())
			r["hr"] = (r["hr"] as Vector3) + clearance * (0.14 * k() * arc * close)
	if modo == "saque" and d.has("mao"):
		r["hl"] = d["mao"]
	Golpe.maos(r)
	var pivo := smoothstep(-0.32, -0.12, tc) * (1.0 - smoothstep(0.32, 0.5, tc))
	_pes(dt, r, v, 0.0, pivo)
	a.set_rig(r, 0.14 if modo != "saque" else 0.2)
	# a marionete amacia giros muito rápidos, e a chicotada do braço é um deles: perto da batida a mão vai direto ao alvo
	var w := smoothstep(-0.34, -0.17, tc) * (1.0 - smoothstep(0.34, 0.46, tc))
	if modo != "saque" and tc < 0.0:
		w = minf(w, maxf(_plant_in, smoothstep(-0.19, -0.055, tc)))
	_maos_no_alvo(r, Transform3D.IDENTITY, w, float(r["w2"]) > 0.20)
	a.grip = [0.35 if float(r["w2"]) < 0.4 else (0.86 if (r["two"] as Vector2).x < 0.18 else 0.5), 1.0]
	_olha(d)


## Corre com a raquete armada. As pernas vêm da captura; o tronco gira para o golpe e o braço leva a raquete.
func _corre(dt: float, v: Vector3, base: float, eta := 0.0) -> void:
	pernas.solta()
	var sp := v.length()
	# de lado para a rede, virado para onde corre; perto da batida o peito abre
	var para := wrapf(atan2(v.x, v.z) - base, -PI, PI) if sp > 0.6 else 0.0
	var lim := 1.15 if tc < -0.3 else 0.85
	var quer := clampf(para, -lim, lim) * smoothstep(1.0, 2.6, sp)
	if absf(para) > 2.3:
		# Na corrida de costas a velocidade oscila entre +π e −π.
		# Conserva o lado da passada e abre o peito antes da batida.
		var current := angle_difference(base, yaw)
		quer = signf(current if absf(para) > 2.65 and absf(current) > 0.18 else para) * 1.9
		var open := smoothstep(-0.35, -0.06, tc) * (1.0 - smoothstep(0.08, 0.31, tc))
		quer *= 1.0 - 0.87 * open
	yaw = lerp_angle(yaw, base + quer, 1.0 - exp(-dt * 11.0))
	a.rotation.y = yaw
	var rel := wrapf(yaw - base, -PI, PI)
	var t := maxf(tc, -0.62) if tc < 0.0 else tc
	var r := _quadro(t)
	var giro_t := (r["rot"] as Vector3).y + (r["spine"] as Vector3).y
	if tc > -0.4:
		var previsao := clampf(eta, 0.0, 0.30)
		var q := a.position + v * previsao
		if not bateu:
			alvo = (Transform3D(Basis(Vector3.UP, base), q)).affine_inverse() * bola
		Golpe.ajusta(r, n, tc, alvo, k())
	Golpe.maos(r)
	a.guard = r
	a.guard_w = 1.0
	a.crouch = 0.04
	a.drive(v, v, 0.78 * (signf(rel) if absf(rel) > 0.05 else 1.0))
	# o peito precisa olhar para giro_t; o quadril já está em rel
	var falta := clampf(giro_t - rad_to_deg(rel), -62.0, 62.0)
	torce = lerpf(torce, falta, 1.0 - exp(-dt * (9.0 if tc < -0.12 else 26.0)))
	# bola longe do corpo na corrida: o tronco se joga na direção dela
	var perto := smoothstep(-0.30, -0.06, tc) * (1.0 - smoothstep(0.08, 0.34, tc))
	var dif := Basis(Vector3.UP, -rel) * (alvo - Golpe.contato(n, k()))
	_pende = Vector2(clampf(dif.z * 34.0 - dif.y * 34.0, -8.0, 48.0), clampf(-dif.x * 34.0, -26.0, 26.0)) * perto
	_tronco()
	# e o corpo todo chega um passo adiante quando nem assim a raquete alcança
	var ombro := a.bone_pos_local(Bn.BRACO_D) - a.hip_offset
	var lon := Vector3(dif.x, 0, dif.z)
	a.hip_offset = lon.normalized() * clampf(lon.length() - 0.08, 0.0, 0.95) * perto if lon.length() > 0.01 else Vector3.ZERO
	# bola rasteira: quem chega correndo afunda no passo, com o joelho de trás perto do chão
	a.hip_offset.y = clampf(dif.y * 0.52, -0.40, 0.0) * perto
	if perto > 0.0:
		# Antecipa o alcance pela posição do ombro e pelo tamanho real
		# do braço. A última passada cobre a sobra, sem esticar o osso
		# nem alterar o arco da raquete ou a orientação da empunhadura.
		var fim := Golpe.quadro(n, 0.0, k())
		Golpe.ajusta(fim, n, 0.0, alvo, k())
		var ate := Basis(Vector3.UP, -rel) * (fim["hr"] as Vector3) - ombro - a.hip_offset
		var cotovelo: Vector3 = a.gp[Bn.ANTEBRACO_D]
		var raio := cotovelo.distance_to(a.gp[Bn.BRACO_D]) + cotovelo.distance_to(a.gp[Bn.MAO_D])
		var sobra := (ate - ate.limit_length(raio)).limit_length(0.17 * k())
		sobra.y = clampf(sobra.y, -0.05, 0.04)
		a.hip_offset += sobra * perto
	var w := smoothstep(-0.16, -0.03, tc) * (1.0 - smoothstep(0.05, 0.26, tc))
	_maos_no_alvo(r, a.transform.affine_inverse() * Transform3D(Basis(Vector3.UP, base), a.position), w, float(r["w2"]) > 0.20)
	a.grip = [0.35, 1.0]
	a.look = bola if tc < 0.1 else null


func _maos_no_alvo(r: Dictionary, x: Transform3D, w: float, duas: bool) -> void:
	# Depois do contato, a raquete já está saindo da trajetória da bola.
	# Plantar os pés ao fim da corrida não deve puxar o braço de volta.
	if bateu and tc > 0.0:
		w = minf(w, _w_ik)
	_w_ik = w
	if w <= 0.0:
		return
	a.ik["mao_d"] = {"pos": x * (r["hr"] as Vector3), "w": w, "polo": x.basis * (r["hrp"] as Vector3), "dedos": x.basis * (r["hrf"] as Vector3), "palma": x.basis * (r["hrn"] as Vector3)}
	if duas:
		# A mão de apoio acompanha a troca de cortada para esquerda.
		var support := w * smoothstep(0.20, 0.90, float(r["w2"]))
		a.ik["mao_e"] = {"pos": x * (r["hl"] as Vector3), "w": support, "polo": x.basis * (r["hlp"] as Vector3), "dedos": x.basis * (r["hlf"] as Vector3), "palma": x.basis * (r["hln"] as Vector3)}


## Espera e volta ao meio: raquete na frente do corpo, de lado ou de frente conforme o caminho.
func _desloca(dt: float, v: Vector3, base: float) -> void:
	_destorce(dt)
	pernas.solta()
	var para := wrapf(atan2(v.x, v.z) - base, -PI, PI)
	var quer := 0.0
	if v.length() > 3.2:
		quer = clampf(para, -1.0, 1.0) * 0.8
	yaw = lerp_angle(yaw, base + quer, 1.0 - exp(-dt * 9.0))
	a.rotation.y = yaw
	var r := _pronto()
	Golpe.maos(r)
	a.guard = r
	a.guard_w = 1.0
	a.crouch = 0.06
	a.drive(v, v, 0.78)
	a.grip = [0.5, 1.0]


func _anda(dt: float, v: Vector3, base: float) -> void:
	_destorce(dt)
	var sp := v.length()
	if sp > 0.45:
		pernas.solta()
		yaw = lerp_angle(yaw, atan2(v.x, v.z), 1.0 - exp(-dt * 5.0))
		a.rotation.y = yaw
		a.guard_w = move_toward(a.guard_w, 0.0, dt * 3.0)
		a.crouch = 0.0
		a.drive(v, v, 0.0)
		a.grip = [0.3, 1.0]
	else:
		_espera(dt, v, base, {})


func _destorce(dt: float) -> void:
	if absf(torce) < 0.4:
		torce = 0.0
		for b: int in [Bn.COLUNA, Bn.PEITO, Bn.PESCOCO]:
			a.layers.erase(b)
		return
	torce *= exp(-dt * 9.0)
	_pende *= exp(-dt * 9.0)
	_tronco()


func _tronco() -> void:
	a.layers[Bn.COLUNA] = Vector3(_pende.x * 0.6, torce * 0.5, -_pende.y * 0.6)
	a.layers[Bn.PEITO] = Vector3(_pende.x * 0.4, torce * 0.5, -_pende.y * 0.4)
	a.layers[Bn.PESCOCO] = Vector3(-_pende.x * 0.5, -torce * 0.35, 0)


func _espera(dt: float, v: Vector3, base: float, d: Dictionary) -> void:
	_destorce(dt)
	yaw = lerp_angle(yaw, base, 1.0 - exp(-dt * (13.0 if d.get("vivo", false) else 5.0)))
	a.rotation.y = yaw
	var r: Dictionary
	if d.has("rig"):
		r = d["rig"]
	else:
		r = _pronto()
	if d.has("sai") and float(d["sai"]) >= 0.0:
		# saltinho no instante em que o outro bate; cai com a base aberta para sair a qualquer lado
		var u := float(d["sai"])
		r["hip"] = (r["hip"] as Vector3) + Vector3(0, 0.085 * sin(u * PI) - 0.06 * smoothstep(0.55, 1.0, u), 0)
		for c: String in ["fl", "fr"]:
			r[c] = (r[c] as Vector3) + Vector3((0.09 if c == "fl" else -0.09) * u, 0.075 * maxf(0.0, sin(u * PI * 1.25)), 0)
	Golpe.maos(r)
	_pes(dt, r, v, 1.0 if d.get("vivo", false) else 0.45, 0.0)
	a.set_rig(r, 0.2)
	a.grip = [0.5 if float(r["w2"]) > 0.5 else 0.3, 1.0]


func _olha(d: Dictionary) -> void:
	# olho parado no ponto da batida até a bola sair, como quem treina para isso
	if bateu and tc < 0.14 or not bateu and tc > -0.10:
		a.look = bola
	elif d.has("olho"):
		a.look = d["olho"]


## Pés no chão com passos de verdade; no golpe o pé pivota na ponta.
func _pes(dt: float, r: Dictionary, v: Vector3, vivo: float, pivo: float) -> void:
	if not pernas.ligado():
		pernas.comeca(a)
	pernas.salto = 0.030 * vivo
	pernas.hz = 1.8 * lerpf(0.72, 1.0, vivo)
	var df: Vector3 = r["flf"]
	var dg: Vector3 = r["frf"]
	_dz = move_toward(_dz, _dz_alvo, dt / (0.10 if _dz_alvo > _dz else 0.22))
	pernas.desliza = _dz_alvo
	if _dz > 0.001 and v.length() > 0.3:
		# deslizada: o pé do lado para onde vai abre e risca o chão, o outro arrasta a ponta, e a bacia desce entre os dois
		var rumo := Basis(Vector3.UP, -a.rotation.y) * v.normalized()
		var esq := ((r["fl"] as Vector3) - (r["fr"] as Vector3)).dot(rumo) > 0.0
		var abre := smoothstep(0.0, 1.0, _dz)
		var fr := "fl" if esq else "fr"
		var tr := "fr" if esq else "fl"
		r[fr] = (r[fr] as Vector3) + rumo * 0.26 * abre
		# o pé de trás vem arrastando a ponta: calcanhar alto, bico no chão
		var atras := (r[tr] as Vector3) - rumo * 0.12 * abre
		atras.y = lerpf(atras.y, 0.115, abre)
		r[tr] = atras
		r["hip"] = (r["hip"] as Vector3) + Vector3(0, -0.085, 0) * abre - rumo * 0.03 * abre
		r[fr + "f"] = Pernas._vira(r[fr + "f"], Vector3(rumo.x, -0.05, rumo.z), 0.45 * abre)
		var bico: Vector3 = r[tr + "f"]
		r[tr + "f"] = Pernas._vira(bico, Vector3(bico.x, -0.62 * Vector2(bico.x, bico.z).length(), bico.z), abre)
		df = r["flf"]
		dg = r["frf"]
	# A prévia da partida monta a pose antes de entrar na árvore.
	var frame := a.global_transform if a.is_inside_tree() else a.transform
	pernas.passo(dt, frame, v, r["fl"], r["fr"], df, dg)
	var inv := frame.affine_inverse()
	r["fl"] = pernas.pe(0, inv)
	r["fr"] = pernas.pe(1, inv)
	r["flf"] = Pernas._vira(pernas.ponta(0, inv), df, pivo)
	r["frf"] = Pernas._vira(pernas.ponta(1, inv), dg, pivo)
	r["hip"] = (r["hip"] as Vector3) + pernas.quadril * (0.3 + 0.7 * vivo)
	if vivo > 0.3:
		_arm = _arm.lerp(Vector2(pernas.quadril.x * 1.3, pernas.quadril.y * 1.5), 1.0 - exp(-dt * 10.0))
		for h: String in ["hl", "hr"]:
			r[h] = (r[h] as Vector3) + Vector3(_arm.x, _arm.y, 0)
