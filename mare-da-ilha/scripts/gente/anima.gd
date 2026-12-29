class_name Anima
extends RefCounted
## Transforma o estado físico do surfista em pose. Nada aqui é clipe gravado: o tronco inclina pela
## gravidade aparente, os joelhos dobram pela carga, os braços compensam o giro. O jeito de cada
## atleta entra como números (base aberta, braços altos, quanto agacha, quanto torce o ombro).

const DEG := PI / 180.0
var s: Surfista
var c: Corpo
var alvo := Pose.new()
var atual := Pose.new()
var est := {}                      # estilo do atleta
var t := 0.0
var fase_nado := 0.0
var _golfinho := 0.0               # 0 nado de peito, 1 pernada de golfinho (correndo)
var _aux := Pose.new()
var _acl := Vector3.ZERO            # aceleração sentida, para o braço que fica para trás
var _bomba := 0.0                  # estica e encolhe para ganhar velocidade
var torce := 0.0                   # torção do tronco acumulada na curva (rad)
var _rol := 0.0
var _rolv := 0.0
var _comp := 0.4
var _gu := Vector3.UP
var _olho := Vector3(0, 0, 1)
var _tubo := 0.0
var _slide := 0.0
var _ar := 0.0
var comemora := 0                  # 0 nada, 1 punho, 2 braços abertos, 3 shaka, 4 mãos na cabeça, 5 soco na água, 6 aponta
var t_come := 0.0
var _primeira := true
var rolagem_prancha := 0.0         # graus aplicados na prancha (lido por quem desenha)
var arfagem_prancha := 0.0
var afunda := 0.0


func montar(su: Surfista, co: Corpo, estilo: Dictionary) -> void:
	s = su
	c = co
	est = estilo


func e(k: String, d: float) -> float:
	return float(est.get(k, d))


## Direção do mundo no espaço da prancha.
func _loc(b: Basis, v: Vector3) -> Vector3:
	return Vector3(v.dot(b.x), v.dot(b.y), v.dot(b.z))


## `b` = base da prancha já inclinada (X esquerda, Y deck, Z bico).
func passo(dt: float, b: Basis) -> void:
	t += dt
	if comemora > 0:
		t_come += dt
		if t_come > 2.6:
			comemora = 0
	var kc := 11.0
	var km := 9.0 * e("solto", 1.0)
	var kp := 18.0
	match s.estado:
		Surfista.SURFANDO:
			_em_pe(dt, b, 0.0)
		Surfista.VOANDO:
			_em_pe(dt, b, 1.0)
		Surfista.SUBINDO:
			_levanta(dt, b)
			kc = 26.0; km = 24.0; kp = 40.0
		Surfista.REMANDO:
			_deitado(dt, b)
			km = 26.0
		Surfista.SENTADO:
			_sentado(dt, b)
			kc = 5.0; km = 6.0; kp = 6.0
		Surfista.FURANDO:
			_joelhinho(dt, b)
			kc = 9.0; km = 14.0
		Surfista.NADANDO:
			_nado(dt, b)
			km = 18.0; kp = 16.0
		Surfista.MERGULHO:
			_mergulho(dt, b)
			km = 12.0; kp = 14.0
	if _primeira:
		_primeira = false
		atual.rumo(alvo, 1.0, 1.0, 1.0)
		atual.parar()
	else:
		atual.mola(alvo, dt, kc, km, kp)
	c.pose = atual


func reset() -> void:
	_primeira = true


# ------------------------------------------------------------------ em pé

func deck(z: float) -> float:
	var u := clampf(z / s.comp + 0.5, 0.02, 0.98)
	return Prancha3D.rocker_em(s.prancha, u) + Prancha3D.espessura_em(s.prancha, u)


func _em_pe(dt: float, b: Basis, ar: float) -> void:
	var a := alvo
	var g := 1.0 if s.goofy else -1.0
	var kf := 1 if s.goofy else 0
	var kb := 1 - kf
	var H := c.alt / 1.78
	var pl := c.perna
	# sinais suavizados: a pose segue a física com o atraso de um corpo de verdade
	var r0 := _rol
	_rol = lerpf(_rol, s.rolagem, 1.0 - exp(-dt * 9.0))
	_rolv = lerpf(_rolv, (_rol - r0) / maxf(dt, 1e-4), 1.0 - exp(-dt * 8.0))
	_comp = lerpf(_comp, clampf(s.compressao + e("agacha", 0.0) * 0.18, 0.0, 1.0), 1.0 - exp(-dt * 9.0))
	_tubo = lerpf(_tubo, 1.0 if s.no_tubo > 0.35 or s.cmd.tubo else 0.0, 1.0 - exp(-dt * 5.0))
	_slide = lerpf(_slide, clampf(s.deslize / 4.0, -1.0, 1.0), 1.0 - exp(-dt * 9.0))
	_ar = lerpf(_ar, ar, 1.0 - exp(-dt * 10.0))
	var peso := s.peso
	_acl = _acl.lerp(_loc(b, s.acel), 1.0 - exp(-dt * 7.0))
	# descendo a parede encolhe, subindo estica: é a bombada
	var linha := 1.0 - clampf(absf(_rol) * 2.0, 0.0, 1.0)
	_bomba = lerpf(_bomba, linha * clampf(s.vel.y * 0.42, -1.0, 1.0) * (1.0 - _tubo) * (1.0 - ar), 1.0 - exp(-dt * 6.0))
	_comp = clampf(_comp - _bomba * dt * 1.6, 0.0, 1.0)
	# gravidade aparente no espaço da prancha
	var ap := _loc(b, (s.acel + Vector3(0, 9.81, 0)) if ar < 0.5 else (b.y * 9.81 + Vector3(0, 4, 0)))
	if ap.length() < 1.0:
		ap = Vector3.UP
	ap = ap.normalized()
	ap = Vector3(clampf(ap.x, -0.62, 0.62), maxf(ap.y, 0.5), clampf(ap.z, -0.45, 0.45)).normalized()
	_gu = _gu.slerp(ap, 1.0 - exp(-dt * 9.0)).normalized()
	var lado_ponta := signf(_rol) * g            # + = curva para o lado do rosto (de frente)
	var curva := absf(_rol)
	var frontal := maxf(_rol * g, 0.0) * 1.0 if g > 0.0 else maxf(-_rol, 0.0)
	frontal = clampf(curva * (1.0 if _rol * -g > 0.0 else 0.0), 0.0, 1.0)   # rolagem + = direita = rosto do regular (g=-1)
	var costas := clampf(curva - frontal, 0.0, 1.0)
	# pés
	var larg := (0.355 + 0.06 * e("base_aberta", 0.0)) * H
	var zf := -0.245 + larg + 0.05 * peso
	var zb := -0.245 - larg + 0.02 * peso
	var tz := c.tornozelo + 0.004
	a.pe[kf] = Vector3(g * 0.005, deck(zf) + tz, zf)
	a.pe[kb] = Vector3(g * -0.01, deck(zb) + tz + 0.012, zb)
	var yf := g * (62.0 - 8.0 * e("aberto", 0.0)) * DEG
	var yb := g * 88.0 * DEG
	a.q_pe[kf] = Quaternion(Vector3.UP, yf)
	a.q_pe[kb] = Quaternion(Vector3.UP, yb)
	# quadril
	var cc := clampf(_comp + 0.25 * _tubo, 0.0, 1.0)
	var alt_q := lerpf(0.785, 0.47, cc) * pl / 0.86
	var pe_y := (float(a.pe[kf].y) + float(a.pe[kb].y)) * 0.5
	var frente_peso := clampf(-0.075 + 0.16 * peso + 0.10 * _tubo + 0.06 * e("frente", 0.0), -0.20, 0.24)
	var face := Vector3(g, 0, 0)
	var base := Vector3(0, pe_y, (zf + zb) * 0.5 + frente_peso * H)
	# agachado, o quadril senta para trás dos calcanhares e o peito vai para a frente dos dedos
	var atras := -(0.03 + 0.21 * cc) * (1.0 - 0.40 * frontal) + 0.04 * frontal - 0.05 * costas
	a.quadril = base + _gu * alt_q + face * atras * H
	# respira, e as pernas comem o que a água treme
	var treme := clampf(s.vel_rel / 10.0, 0.0, 1.0) * (1.0 - ar)
	a.quadril.y += 0.008 * sin(t * 1.9) + treme * (0.012 * sin(t * 9.1 + 1.0) + 0.008 * sin(t * 14.7))
	a.quadril.z += treme * 0.012 * sin(t * 3.7 + 2.0)
	# giro: ombros abrem a curva, o quadril vem atrás
	var alvo_t := -_rol * (0.62 + 0.25 * e("torce", 0.0)) - _rolv * 0.045
	torce = lerpf(torce, clampf(alvo_t, -0.95, 0.95), 1.0 - exp(-dt * 7.5))
	var abre := (30.0 + 12.0 * e("aberto", 0.0)) * DEG
	var yaw_q := g * (PI * 0.5 - abre * 0.85) + torce * 0.38 + _slide * 0.20
	var yaw_p := g * (-abre * 0.55) + torce * 0.75
	var incl := (13.0 + 27.0 * cc + 7.0 * frontal - 5.0 * costas) * DEG
	var ql := Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, _gu), 0.80)
	var tomba := (7.0 * peso - 2.0 + 6.0 * _tubo + 4.0 * _bomba) * DEG       # tronco pende para o bico
	a.q = ql * Quaternion(Vector3.RIGHT, tomba) * Quaternion(Vector3.UP, yaw_q) * Quaternion(Vector3.RIGHT, incl * 0.62)
	a.coluna = Quaternion(Vector3.UP, yaw_p * 0.45) * Quaternion(Vector3.RIGHT, incl * 0.42)
	a.peito = Quaternion(Vector3.UP, yaw_p * 0.55) * Quaternion(Vector3.RIGHT, incl * 0.16 + 4.0 * DEG)
	var qc := a.q * a.coluna * a.peito
	var pc := a.quadril + a.q * (c._r[2] - c._r[0])
	# joelhos: o da frente aponta para fora do bico, o de trás cai para dentro
	a.joelho[kf] = (Quaternion(Vector3.UP, yf) * Vector3(0, 0.1, 1) + Vector3(0, 0, 0.18 + 0.25 * _tubo)).normalized()
	a.joelho[kb] = (Quaternion(Vector3.UP, yb) * Vector3(0, 0.12, 1) + Vector3(0, 0, -0.06 + 0.26 * e("joelho", 0.5) + 0.10 * cc)).normalized()
	# calcanhar de trás descola quando o joelho cai para dentro, e o pé inclina com a borda
	var solta := clampf(cc * 0.5 + frontal * 0.5 - 0.35, 0.0, 0.5)
	a.q_pe[kb] = (a.q_pe[kb] as Quaternion) * Quaternion(Vector3.RIGHT, solta * 0.55)
	a.pe[kb] += Vector3(0, 0.055 * solta, 0)
	# braços, no quadro do peito: o da frente aponta a linha, o de trás equilibra
	var sf := 1.0 if kf == 0 else -1.0
	var abr := 1.0 + 0.18 * e("bracos_abertos", 0.0)
	var alto := 0.12 * e("bracos_altos", 0.0)
	var rr := braco_alc()
	var mf := Vector3(sf * 0.66 * abr, -0.02 + alto + 0.05 * sin(t * 1.3), 0.52)
	var mb := Vector3(-sf * 0.74 * abr, 0.02 + alto + 0.05 * sin(t * 1.1 + 2.0), 0.30)
	# cavada: mão de dentro perto da água, a de fora sobe puxando o giro
	mf = mf.lerp(Vector3(sf * 0.62, 0.18, 0.60), frontal * 0.8)
	mb = mb.lerp(Vector3(-sf * 0.52, lerpf(-0.12, -0.58, smoothstep(0.45, 0.95, frontal)), 0.58), minf(frontal * 1.2, 0.9))
	mf = mf.lerp(Vector3(sf * 0.80, 0.12, 0.10), costas * 0.8)
	mb = mb.lerp(Vector3(-sf * 0.40, 0.18, 0.72), costas * 0.75)
	# batida/rabeta: os braços jogam contra o giro
	var chi := clampf(_rolv * 0.10, -1.0, 1.0)
	mf += Vector3(0, 0.30, -0.10) * absf(chi)
	mb += Vector3(0, 0.34, 0.12) * absf(chi)
	if ar > 0.5:
		var sobe := clampf(s.t_ar * 3.0, 0.0, 1.0)
		mf = mf.lerp(Vector3(sf * 0.80, 0.42, 0.25), sobe)
		mb = mb.lerp(Vector3(-sf * 0.80, 0.50, 0.10), sobe)
	# bombeando: os braços puxam para cima junto com o corpo
	mf += Vector3(0, 0.22, 0.05) * _bomba
	mb += Vector3(0, 0.26, -0.05) * _bomba
	# o que o corpo acelera, o braço sente atrasado
	var inerc := _acl * -0.011
	inerc = inerc.limit_length(0.16)
	for k in 2:
		var m: Vector3 = mf if k == kf else mb
		var omb := pc + a.q * a.coluna * a.peito * (c._r[6 if k == 0 else 10] - c._r[2])
		a.mao[k] = omb + qc * (m.normalized() * minf(m.length(), 0.97) * rr) + inerc * (1.0 if k == kf else 1.3)
		a.cotovelo[k] = qc * Vector3(0.25 if k == 0 else -0.25, -0.75, -0.55)
		a.w_mao[k] = 0.0
		a.dedos[k] = 0.16 + 0.10 * sin(t * 0.7 + k)
	# tubo: de frente a mão de trás freia na parede; de costas segura a borda de fora ("pig dog")
	if _tubo > 0.02:
		var parede := _loc(b, Vector3(0, 0.25, -1.0))
		var de_frente := parede.x * g > 0.0
		var lx := signf(parede.x)
		if de_frente:
			var al := Vector3(lx * 0.66, a.quadril.y + 0.18, a.quadril.z - 0.32)
			a.mao[kb] = (a.mao[kb] as Vector3).lerp(al, _tubo)
			a.mao[kf] = (a.mao[kf] as Vector3).lerp(Vector3(lx * 0.26, a.quadril.y + 0.34, a.quadril.z + 0.86), _tubo)
			a.dedos[kb] = 0.05
		else:
			var u := (zf * 0.35 + zb * 0.65)
			var bx := Prancha3D.meia_largura(s.prancha, u / s.comp + 0.5)
			a.mao[kb] = (a.mao[kb] as Vector3).lerp(Vector3(-lx * (bx + 0.03), deck(u) + 0.03, u + 0.10), _tubo)
			a.dedos[kb] = lerpf(a.dedos[kb], 0.75, _tubo)
			a.mao[kf] = (a.mao[kf] as Vector3).lerp(Vector3(lx * 0.42, a.quadril.y + 0.30, a.quadril.z + 0.74), _tubo)
			a.joelho[kb] = (a.joelho[kb] as Vector3).lerp(Vector3(g * 0.35, -0.5, 0.95).normalized(), _tubo).normalized()
	if s.agarrando:
		var qual := int(e("pegada", 0.0))
		var bx2 := Prancha3D.meia_largura(s.prancha, 0.47)
		var z2 := (zf + zb) * 0.5
		var mao_k := kb if qual % 2 == 0 else kf
		var ladb := g if qual < 2 else -g
		if qual % 2 == 1:
			z2 += 0.22
		a.mao[mao_k] = Vector3(ladb * (bx2 + 0.02), deck(z2) + 0.02, z2)
		a.cotovelo[mao_k] = Vector3(ladb * 1.0, 0.5, 0.0)
		a.dedos[mao_k] = 0.85
	if comemora > 0:
		_festa(a, kf, kb, pc, qc, rr)
	# rosto olha para onde vai, antes do corpo chegar lá
	var v := s.vel.normalized() if s.vel.length() > 1.0 else s.frente
	var mira := (s.frente * 0.75 + v * 0.35 + s.direita() * _rol * 0.95)
	if s.altura_parede < 0.55 and curva > 0.25 and s.onda != null:
		mira += Vector3(0, 0.45 * curva, -0.45 * curva)
	if s.altura_parede > 0.62 and s.estado == Surfista.SURFANDO:
		mira += Vector3(0, -0.35, 0.25)
	if ar > 0.5:
		mira = s.vel * 0.12 + Vector3(0, -0.75, 0.0) + s.frente * 0.3
	_olho = _olho.slerp(_loc(b, mira).normalized(), 1.0 - exp(-dt * 8.0)).normalized() if _olho.dot(_loc(b, mira)) > -0.98 else _loc(b, mira).normalized()
	a.olhar = _olho
	a.cima = _gu.lerp(_loc(b, Vector3.UP), 0.7).normalized()
	a.boca = 0.12 + 0.35 * clampf(s.carga - 1.6, 0.0, 1.0)
	a.olhos = 0.15 * _tubo
	# prancha: inclina na borda, levanta o bico com peso atrás
	rolagem_prancha = _rol * (0.35 + 0.65 * absf(_rol)) * 46.0 * (1.0 - ar)
	arfagem_prancha = lerpf(4.5 - 3.5 * peso, 0.0, ar)
	afunda = 0.012 + 0.035 * curva


func braco_alc() -> float:
	return c.braco


func _festa(a: Pose, kf: int, kb: int, pc: Vector3, qc: Quaternion, rr: float) -> void:
	var k := smoothstep(0.0, 0.22, t_come) * (1.0 - smoothstep(2.1, 2.6, t_come))
	var bate := sin(t_come * 13.0) * exp(-t_come * 1.2)
	var up := Vector3.UP
	var d := [a.mao[0], a.mao[1]]
	match comemora:
		1:
			d[kb] = pc + (up * (0.86 + 0.10 * bate) + qc * Vector3(0, 0, 0.22)) * rr * 1.25
			a.dedos[kb] = 1.0
		2:
			for i in 2:
				d[i] = pc + (up * 0.75 + qc * Vector3(0.85 if i == 0 else -0.85, 0, 0.0)) * rr * 1.2
				a.dedos[i] = 0.05
		3:
			d[kf] = pc + (up * 0.72 + qc * Vector3(0.45 if kf == 0 else -0.45, 0, 0.45)) * rr * 1.1
			a.dedos[kf] = 0.6
		4:
			for i in 2:
				d[i] = c._p[4] + a.q * a.coluna * a.peito * Vector3(0.11 if i == 0 else -0.11, 0.16, 0.02)
				a.dedos[i] = 0.2
		5:
			d[kb] = pc + qc * Vector3(0.35 if kb == 0 else -0.35, -0.35 + 0.35 * bate, 0.5) * rr * 1.4
			a.dedos[kb] = 1.0
		6:
			d[kf] = pc + (up * 0.25 + Vector3(0, 0, 1)) * rr * 1.3
			a.dedos[kf] = 0.35
	for i in 2:
		a.mao[i] = (a.mao[i] as Vector3).lerp(d[i], k)
	a.sorriso = k
	a.boca = lerpf(a.boca, 0.8, k * (0.5 + 0.5 * sin(t_come * 9.0)))


# ------------------------------------------------------------------ deitado

func _base_deitado(ergue: float) -> void:
	var a := alvo
	var H := c.alt / 1.78
	var zq := -0.13 * H
	a.quadril = Vector3(0, deck(zq) + 0.105 * H, zq)
	a.q = Quaternion(Vector3.RIGHT, (90.0 - 4.0 - ergue * 6.0) * DEG)
	a.coluna = Quaternion(Vector3.RIGHT, (-9.0 - 15.0 * ergue) * DEG)
	a.peito = Quaternion(Vector3.RIGHT, (-8.0 - 14.0 * ergue) * DEG)
	a.olhar = Vector3(0, 0.10, 1)
	a.cima = Vector3(0, 1, -0.2)
	for k in 2:
		var x := 0.075 if k == 0 else -0.075
		a.pe[k] = Vector3(x, a.quadril.y + 0.05, zq - c.perna * 0.985)
		a.q_pe[k] = Quaternion(Vector3.RIGHT, 150.0 * DEG)
		a.joelho[k] = Vector3(x * 0.6, -1, 0.0)
		a.w_mao[k] = 0.0
	a.boca = 0.15 + 0.2 * (1.0 - s.energia)
	a.olhos = 0.0
	a.sorriso = 0.0


func _deitado(dt: float, b: Basis) -> void:
	var forca := s.remando_forca
	_base_deitado(0.55 + 0.25 * forca)
	var a := alvo
	var H := c.alt / 1.78
	var ombro_z := a.quadril.z + 0.47 * H
	var y0 := a.quadril.y
	var cansa := 1.0 - s.energia
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var f := fposmod(s.bracada + 0.5 * k, 1.0)
		var m := Vector3.ZERO
		var cot := Vector3(x * 0.8, 0.8, -0.2)
		if forca > 0.06:
			# entrada na frente, puxada funda junto da borda, saída no quadril, volta com cotovelo alto
			if f < 0.55:
				var u := f / 0.55
				var ang := lerpf(0.10, PI * 0.97, smoothstep(0.0, 1.0, u))
				m = Vector3(x * lerpf(0.30, 0.34, sin(ang)), y0 - 0.06 - 0.50 * sin(ang) * H, ombro_z + 0.56 * cos(ang) * H)
				cot = Vector3(x * 1.0, 0.75, 0.1)
				a.dedos[k] = 0.08
			else:
				var u := (f - 0.55) / 0.45
				var ang := PI * smoothstep(0.0, 1.0, u)
				m = Vector3(x * (0.36 + 0.10 * sin(ang)), y0 + (0.02 + (0.26 - 0.06 * cansa) * sin(ang)) * H, ombro_z - 0.54 * cos(ang) * H)
				cot = Vector3(x * 0.7, 1.0, -0.35)
				a.dedos[k] = 0.3
		else:
			m = Vector3(x * 0.25, y0 + 0.04, ombro_z + 0.16)
			cot = Vector3(x, 0.4, -0.6)
			a.dedos[k] = 0.5
		a.mao[k] = m
		a.cotovelo[k] = cot
	# o corpo gira um pouco para o lado do braço que puxa
	var giro := sin(s.bracada * TAU) * 11.0 * forca * DEG
	a.q = Quaternion(Vector3.BACK, giro) * a.q
	a.quadril.x = 0.016 * sin(s.bracada * TAU) * forca
	a.peito = Quaternion(Vector3.UP, sin(s.bracada * TAU + 0.6) * 9.0 * forca * DEG) * a.peito
	a.quadril.z += 0.014 * sin(s.bracada * TAU * 2.0) * forca
	for k in 2:
		a.pe[k] += Vector3(0.035 * sin(s.bracada * TAU + k), 0.07 * maxf(sin(s.bracada * TAU + PI * k), 0.0), 0) * forca
	var olha := Vector3(0, 0.12, 1)
	# checa a onda por cima do ombro quando ela vem
	if s.onda == null and s.frente.z > 0.3 and fposmod(t, 3.4) > 2.2:
		olha = Vector3(0.9 * s.mar.lado, 0.25, -0.05)
	elif s.onda != null and s.est != null and s.est.p < -0.9:
		olha = Vector3(0.35 * s.mar.lado, 0.0, 1)
	a.olhar = olha
	rolagem_prancha = s.rolagem * 14.0 + sin(s.bracada * TAU) * 4.0 * forca
	arfagem_prancha = 1.5
	afunda = 0.055


func _joelhinho(_dt: float, _b: Basis) -> void:
	var f := s.t_estado
	var emp := smoothstep(0.0, 0.25, f) * (1.0 - smoothstep(0.75, 1.15, f))
	_base_deitado(0.2 + 0.5 * emp)
	var a := alvo
	var H := c.alt / 1.78
	a.quadril += Vector3(0, 0.26, -0.10) * emp * H
	a.q = Quaternion(Vector3.RIGHT, lerpf(88.0, 108.0, emp) * DEG)
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		a.mao[k] = Vector3(x * 0.23, deck(0.25) - 0.01, 0.30)
		a.cotovelo[k] = Vector3(x * 0.6, 0.6, -0.9)
		a.dedos[k] = 0.8
	# um joelho empurra a rabeta, a outra perna sobe para trás
	a.pe[0] = (a.pe[0] as Vector3).lerp(Vector3(0.05, deck(-0.7) + 0.08, -0.78), emp)
	a.joelho[0] = Vector3(0.1, -1, 0.5)
	a.pe[1] = (a.pe[1] as Vector3).lerp(Vector3(-0.09, a.quadril.y + 0.34, -0.95), emp)
	a.olhar = Vector3(0, -0.25, 1)
	a.olhos = smoothstep(0.2, 0.5, f) * (1.0 - smoothstep(1.4, 1.7, f)) * 0.85
	a.boca = 0.0
	rolagem_prancha = 0.0
	arfagem_prancha = lerpf(-26.0 * smoothstep(0.0, 0.3, f), 20.0, smoothstep(0.8, 1.3, f)) * (1.0 - smoothstep(1.55, 1.9, f))
	afunda = 0.05


## Fica em pé num gesto só: empurra o peito, o quadril sobe em pico, os pés passam por baixo num arco
## e pousam na base; só então as mãos largam o deck e o corpo cede com o impacto.
func _levanta(dt: float, b: Basis) -> void:
	var f := clampf(s.t_estado / 0.62, 0.0, 1.0)
	var H := c.alt / 1.78
	s.compressao = 0.92
	_comp = 0.94
	_em_pe(dt, b, 0.0)
	var rp := rolagem_prancha
	_aux.rumo(alvo, 1.0, 1.0, 1.0)                 # chegada
	_base_deitado(0.55 + 0.75 * smoothstep(0.0, 0.25, f))
	var a := alvo
	var empurra := smoothstep(0.0, 0.26, f)
	a.quadril += Vector3(0, 0.10, -0.02) * empurra * H
	var no_deck := [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		no_deck[i] = Vector3(x * 0.21, deck(0.2) + 0.03, 0.20 * H)
		a.mao[i] = no_deck[i]
		a.q_mao[i] = Quaternion(Vector3.UP, x * -1.35)
		a.cotovelo[i] = Vector3(x * 0.40, 0.30, -1)
		a.dedos[i] = 0.05
	var q := smoothstep(0.20, 0.66, f)
	var pico := sin(PI * q)
	var pes_deitado := [a.pe[0], a.pe[1]]
	a.misturar(_aux, q)
	a.quadril += Vector3(0, 0.20 * pico, -0.05 * pico) * H
	a.q = Quaternion(Vector3.RIGHT, 0.32 * pico) * a.q
	var kf := 1 if s.goofy else 0
	for i in 2:
		var u := smoothstep(0.24, 0.60, f) if i != kf else smoothstep(0.27, 0.68, f)
		var arco := sin(PI * u)
		a.pe[i] = (pes_deitado[i] as Vector3).lerp(_aux.pe[i], u) + Vector3(0, (0.10 if i == kf else 0.16) * arco, 0)
		a.joelho[i] = (Vector3(0.25 if i == 0 else -0.25, -0.5, 1.0).lerp(_aux.joelho[i], u)).normalized()
		# a mão de trás sai primeiro, a da frente segura a linha até o pé pousar
		var m := smoothstep(0.50, 0.78, f) if i != kf else smoothstep(0.62, 0.90, f)
		a.mao[i] = (no_deck[i] as Vector3).lerp(_aux.mao[i], m) + Vector3((0.12 if i == 0 else -0.12), 0.06, 0) * sin(PI * m)
		a.cotovelo[i] = (Vector3((0.40 if i == 0 else -0.40), 0.30, -1).lerp(_aux.cotovelo[i], m)).normalized()
	a.olhar = Vector3(0, 0.02, 1).slerp(_aux.olhar, q) if _aux.olhar.z > -0.9 else _aux.olhar
	a.boca = 0.35 * pico
	rolagem_prancha = lerpf(s.rolagem * 10.0, rp, q)
	arfagem_prancha = lerpf(0.0, arfagem_prancha, q)
	afunda = lerpf(0.03, afunda, q) + 0.02 * smoothstep(0.55, 0.68, f) * (1.0 - smoothstep(0.7, 1.0, f))


# ------------------------------------------------------------------ sentado, nado

func _sentado(_dt: float, b: Basis) -> void:
	var a := alvo
	var H := c.alt / 1.78
	var zq := -0.24
	var ar_ := sin(t * 1.35)                          # respiração
	a.quadril = Vector3(0.014 * sin(t * 0.9), deck(zq) + 0.085 * H, zq)
	var bal := (4.0 * sin(t * 0.8) + 2.0 * sin(t * 1.31)) * DEG
	# o corpo compensa a prancha: o ombro fica no lugar e quem mexe é o quadril
	a.q = Quaternion(Vector3.RIGHT, (17.0 + 5.0 + 2.0 * sin(t * 0.9 + 0.5)) * DEG) * Quaternion(Vector3.BACK, bal)
	a.coluna = Quaternion(Vector3.RIGHT, (11.0 - 1.5 * ar_) * DEG) * Quaternion(Vector3.BACK, -bal * 0.5)
	a.peito = Quaternion(Vector3.RIGHT, (9.0 - 2.5 * ar_) * DEG) * Quaternion(Vector3.BACK, -bal * 0.6)
	# ciclo de coisas que se faz esperando: olha a série, mexe na água, passa a mão no cabelo, olha para o lado
	var ciclo := fposmod(t + e("solto", 1.0) * 3.0, 26.0)
	var agua := smoothstep(6.0, 7.0, ciclo) * (1.0 - smoothstep(11.0, 12.0, ciclo))
	var cabelo := smoothstep(15.0, 15.7, ciclo) * (1.0 - smoothstep(17.0, 17.9, ciclo))
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var rem := sin(t * 1.7 + k * PI)
		a.joelho[k] = Vector3(x * 0.75, 0.25, 1.0)
		a.pe[k] = a.quadril + Vector3(x * (0.34 + 0.05 * rem), -0.50 + 0.02 * cos(t * 1.7 + k * PI), 0.20 + 0.12 * rem) * H
		a.q_pe[k] = Quaternion(Vector3.UP, x * 0.35) * Quaternion(Vector3.RIGHT, 0.5 + 0.25 * cos(t * 1.7 + k * PI))
		var coxa := Vector3(x * 0.17, a.quadril.y + 0.105, zq + 0.36)
		var w := t * 2.1 + (0.0 if k == 0 else 1.4)
		var na_agua := Vector3(x * (0.44 + 0.07 * sin(w)), a.quadril.y - 0.10 + 0.03 * cos(w), zq + 0.26 + 0.16 * cos(w))
		a.mao[k] = coxa.lerp(na_agua, agua)
		a.cotovelo[k] = Vector3(x * 0.8, -0.3, -0.8)
		a.dedos[k] = lerpf(0.35, 0.10, agua)
		a.w_mao[k] = 0.0
	if cabelo > 0.0:
		var pc := a.quadril + a.q * (c._r[4] - c._r[0])
		var desliza := smoothstep(15.8, 17.2, ciclo)
		a.mao[1] = (a.mao[1] as Vector3).lerp(pc + a.q * Vector3(-0.09, 0.17 - 0.03 * desliza, 0.10 - 0.17 * desliza), cabelo)
		a.cotovelo[1] = (a.cotovelo[1] as Vector3).lerp(Vector3(-1.0, 0.5, 0.3), cabelo)
		a.dedos[1] = lerpf(a.dedos[1], 0.25, cabelo)
	var mar_ := _loc(b, Vector3(0.25 * sin(t * 0.23), 0.02, -1.0))
	a.olhar = mar_ if ciclo < 19.0 or ciclo > 24.0 else _loc(b, Vector3(s.mar.lado, 0.0, 0.15))
	a.cima = _loc(b, Vector3.UP)
	a.boca = 0.05 + 0.05 * maxf(ar_, 0.0)
	a.sorriso = 0.0
	if comemora > 0:
		_festa(a, 0, 1, a.quadril + Vector3(0, 0.30, 0), a.q * a.coluna * a.peito, c.braco)
	rolagem_prancha = 3.0 * sin(t * 1.1) + 1.5 * sin(t * 0.63)
	arfagem_prancha = 17.0 + 2.5 * sin(t * 0.9)
	afunda = 0.20 + 0.012 * sin(t * 1.2)


func _nado(dt: float, b: Basis) -> void:
	var a := alvo
	var H := c.alt / 1.78
	var anda := clampf(s.cmd.andar.length(), 0.0, 1.0)
	fase_nado = fposmod(fase_nado + dt * lerpf(0.55, 0.95, anda), 1.0)
	if anda > 0.1:
		# crawl com a cabeça para fora, como salva-vidas
		a.quadril = Vector3(0, -0.12, -0.05)
		var ro := sin(fase_nado * TAU) * 24.0 * DEG
		a.q = Quaternion(Vector3.BACK, ro) * Quaternion(Vector3.RIGHT, 80.0 * DEG)
		a.coluna = Quaternion(Vector3.RIGHT, -10.0 * DEG)
		a.peito = Quaternion(Vector3.RIGHT, -12.0 * DEG)
		a.olhar = Vector3(0, 0.15, 1)
		a.cima = Vector3.UP
		for k in 2:
			var x := 1.0 if k == 0 else -1.0
			var ang := TAU * fposmod(fase_nado + 0.5 * k, 1.0)
			a.mao[k] = Vector3(x * (0.24 + 0.06 * sin(ang)), -0.02 + 0.44 * sin(-ang) * H, 0.44 * H + 0.60 * cos(ang) * H)
			a.cotovelo[k] = Vector3(x * 0.8, 0.9, -0.2)
			a.dedos[k] = 0.08
			var pern := sin(t * 14.0 + PI * k)
			a.pe[k] = Vector3(x * 0.08, -0.20 + 0.13 * pern, a.quadril.z - c.perna * 0.96)
			a.joelho[k] = Vector3(0, -1, 0.1)
			a.q_pe[k] = Quaternion(Vector3.RIGHT, 160.0 * DEG)
	else:
		# boiando em pé: braços varrem a água, pernas em bicicleta
		a.quadril = Vector3(0, -0.72 * H + 0.03 * sin(t * 2.2), 0)
		a.q = Quaternion(Vector3.RIGHT, 12.0 * DEG)
		a.coluna = Quaternion.IDENTITY
		a.peito = Quaternion.IDENTITY
		a.olhar = Vector3(0.4 * sin(t * 0.4), 0.05, 1)
		a.cima = Vector3.UP
		for k in 2:
			var x := 1.0 if k == 0 else -1.0
			var w := t * 3.1 + PI * k
			a.mao[k] = Vector3(x * (0.42 + 0.16 * sin(t * 3.1)), -0.30, 0.26 + 0.10 * cos(t * 3.1))
			a.cotovelo[k] = Vector3(x, -0.6, -0.6)
			a.pe[k] = a.quadril + Vector3(x * 0.16, -0.66, 0.05) * H + Vector3(0, 0.12 * sin(w), 0.20 * cos(w))
			a.joelho[k] = Vector3(x * 0.3, 0.1, 1)
			a.q_pe[k] = Quaternion(Vector3.RIGHT, 0.6)
			a.dedos[k] = 0.05
	a.boca = 0.25 + 0.15 * sin(t * 3.0)
	a.olhos = 0.0
	rolagem_prancha = 0.0; arfagem_prancha = 0.0; afunda = 0.0


func _mergulho(dt: float, _b: Basis) -> void:
	var a := alvo
	var H := c.alt / 1.78
	var anda := clampf(s.vel.length() / 1.4, 0.0, 1.0)
	_golfinho = lerpf(_golfinho, 1.0 if s.cmd.correr and anda > 0.3 else 0.0, 1.0 - exp(-dt * 3.0))
	fase_nado = fposmod(fase_nado + dt * lerpf(lerpf(0.30, 0.62, anda), 1.35, _golfinho), 1.0)
	# nado de peito submerso: puxa até o quadril, recolhe e desliza, perna de sapo
	var f := fase_nado
	var puxa := smoothstep(0.0, 0.34, f) * (1.0 - smoothstep(0.42, 0.70, f))
	var chuta := smoothstep(0.36, 0.56, f) * (1.0 - smoothstep(0.56, 0.74, f))
	# golfinho: a onda nasce no peito, passa pelo quadril e estala nos pés
	var w := fase_nado * TAU
	var g := _golfinho
	a.quadril = Vector3(0, 0.055 * sin(w - 1.1) * g + 0.02 * sin(t * 1.1) * (1.0 - g), -0.05)
	a.q = Quaternion(Vector3.RIGHT, (88.0 + 13.0 * cos(w - 1.1) * g - 5.0 * puxa * (1.0 - g)) * DEG)
	a.coluna = Quaternion(Vector3.RIGHT, (-6.0 + 12.0 * cos(w - 0.2) * g - 5.0 * puxa * (1.0 - g)) * DEG)
	a.peito = Quaternion(Vector3.RIGHT, (-8.0 + 9.0 * cos(w + 0.6) * g - 5.0 * puxa * (1.0 - g)) * DEG)
	a.olhar = Vector3(0.35 * sin(t * 0.5) * (1.0 - g), -0.05, 1)
	a.cima = Vector3.UP
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var peito := Vector3(x * 0.07, 0.0, 1.04 * H).lerp(Vector3(x * 0.46, -0.12, 0.46 * H), smoothstep(0.0, 0.5, puxa)).lerp(Vector3(x * 0.20, -0.05, -0.02), smoothstep(0.5, 1.0, puxa))
		var flecha := Vector3(x * 0.045, 0.03 + 0.05 * sin(w + 0.9), 1.06 * H)
		a.mao[k] = peito.lerp(flecha, g)
		a.cotovelo[k] = Vector3(x, 0.3, -0.2)
		a.dedos[k] = 0.05
		var sapo := Vector3(x * 0.07, 0.02, a.quadril.z - c.perna * 0.98).lerp(Vector3(x * 0.30, 0.10, a.quadril.z - 0.42 * H), chuta)
		# as duas pernas juntas, com o joelho dobrando só na subida do pé
		var dobra := maxf(sin(w - 2.2), 0.0)
		var cauda := Vector3(x * 0.05, 0.02 + 0.20 * sin(w - 2.5), a.quadril.z - c.perna * (0.97 - 0.10 * dobra))
		# parado: pernas soltas, um pouco abertas
		var solto := Vector3(x * 0.16, -0.10 + 0.06 * sin(t * 1.6 + k * PI), a.quadril.z - c.perna * 0.90)
		a.pe[k] = solto.lerp(sapo, smoothstep(0.05, 0.4, anda)).lerp(cauda, g)
		a.joelho[k] = Vector3(x * 0.9, -0.7, 0.4).lerp(Vector3(x * 0.1, -1.0, 0.1), g).normalized()
		a.q_pe[k] = Quaternion(Vector3.RIGHT, (160.0 + 14.0 * cos(w - 2.9) * g) * DEG)
	a.boca = 0.0
	a.olhos = 0.35
	rolagem_prancha = 0.0; arfagem_prancha = 0.0; afunda = 0.0
