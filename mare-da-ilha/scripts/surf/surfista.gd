class_name Surfista
extends Node3D
## Corpo e prancha na água. A prancha é um ponto de massa preso à superfície simulada da onda, com
## planeio, arrasto, borda e quilhas; a água que sobe a parede vem da simulação do perfil. Pegar a
## onda, perder a onda, voar no lábio e enterrar o bico saem dessa conta, não de botões.

signal evento(nome: String, dados: Dictionary)

enum { TERRA, REMANDO, SENTADO, FURANDO, SUBINDO, SURFANDO, VOANDO, CAINDO, NADANDO, MERGULHO }
const G := 9.81
const NOMES := ["terra", "remando", "sentado", "furando", "subindo", "surfando", "voando", "caindo", "nadando", "mergulho"]

var mar: Mar
var ficha := {}               # atleta (data/surfistas.json)
var prancha := {}             # ficha da prancha
var cmd := Comando.new()
var estado := REMANDO
var t_estado := 0.0
var pos := Vector3.ZERO       # centro da prancha (ou pés, em terra)
var vel := Vector3.ZERO
var frente := Vector3(0, 0, 1)
var normal := Vector3.UP
var onda: Mar.Onda = null
var col := -1.0
var est: Mar.Est = null
var rolagem := 0.0            # -1..1 inclinação na borda (+ = direita)
var compressao := 0.4         # 0 esticado .. 1 agachado
var peso := 0.0
var carga := 1.0              # força normal em g
var deslize := 0.0            # derrapagem lateral (m/s)
var equilibrio := 1.0
var folego := 1.0
var _saltou := false          # saiu do lábio por vontade (vale como aéreo); senão só descolou da parede
var _revira := 0.0            # rad que faltam para a prancha voltar de bico depois de pousar de rabeta
var teto := 0.0               # 0..1 quanto a parede debaixo da prancha passou da vertical
var no_tubo := 0.0            # 0..1 quanto está coberto
var t_tubo := 0.0
var vel_rel := 0.0
var altura_parede := 0.0      # 0 pé da onda .. 1 lábio
var bracada := 0.0
var giro_ar := 0.0            # radianos girados no ar
var t_ar := 0.0
var agarrando := false
var remando_forca := 0.0
var energia := 1.0            # cansaço da remada
var assist := 0.6             # 0 simulação .. 1 assistido
var goofy := false
var massa := 78.0
var dano: Dano
var id := 0
var humano := false
var facil := false            # controle fácil: perdoa mais, sem mudar a onda nem a prancha
var merito := 1.0             # controle fácil: manobra que saiu sem o jogador pedir vale menos
var embalo := 0.0             # 0..1 manobras emendadas dão velocidade
var longe := false            # largou a prancha de propósito: ela fica boiando em `boia`
var boia := Vector3.ZERO
var pos_prancha := Vector3.ZERO   # onde a prancha está de verdade (Atleta preenche)
var inclina := 0.0            # nado submerso: bico para cima ou para baixo (rad)
var prof := 0.0               # profundidade do corpo (m) no mergulho e no joelhinho
var agua_y := 0.0
var na_mao := true            # prancha debaixo do braço (terra)
var _n_ant := Vector3.UP
var _bico_t := 0.0
var _ult_borda := 0.0
var _t_livre := 0.0
var _vant := Vector3.ZERO
var _qd: Array = []           # ponto, tangentes, normal e velocidade da superfície neste passo
var _vw := Vector3.ZERO
var acel := Vector3.ZERO      # aceleração suavizada (para a animação)

# coeficientes da prancha (calculados pela ficha)
var k_atrito := 0.0095
var k_plan := 0.095
var raio_min := 2.0
var aderencia := 2.1
var vel_remada := 1.75
var estab := 1.0
var comp := 1.83


func montar(m: Mar, f: Dictionary, pr: Dictionary) -> void:
	mar = m
	ficha = f
	goofy = str(f.get("base", "regular")) == "goofy"
	massa = float(f.get("peso_kg", 74.0)) + 3.0
	dano = Dano.new()
	usar_prancha(pr)


## Medidas reais (m, litros) viram comportamento: comprida rema e tem velocidade, curta gira;
## volume boia; rocker solta a curva e segura a velocidade; quilha grande segura na parede.
func montar_prancha(pr: Dictionary) -> void:
	usar_prancha(pr)
	dano.reparar(int(pr.get("n_quilhas", 3)))


func usar_prancha(pr: Dictionary) -> void:
	prancha = pr
	comp = float(pr.get("comprimento", 1.83))
	var larg := float(pr.get("largura", 0.475))
	var vol := float(pr.get("volume", 28.0))
	var rock := float(pr.get("rocker", 0.5))       # 0 reta .. 1 muito curvada
	var quil := float(pr.get("quilha", 0.5))       # 0 pequena .. 1 grande
	var nq := int(pr.get("n_quilhas", 3))
	var razao := vol / maxf(massa * 0.36, 1.0)     # litros por quilo contra o ideal
	raio_min = lerpf(1.55, 4.6, clampf((comp - 1.65) / 1.25, 0.0, 1.0)) * lerpf(1.12, 0.88, rock)
	k_atrito = lerpf(0.0125, 0.0175, rock) * lerpf(1.0, 0.86, clampf((comp - 1.7) / 1.2, 0.0, 1.0))
	k_plan = lerpf(0.118, 0.082, clampf((larg - 0.44) / 0.12, 0.0, 1.0))
	aderencia = lerpf(1.75, 2.55, quil) * (0.72 if nq <= 1 else (0.9 if nq == 2 else 1.0))
	vel_remada = 1.62 + clampf(razao - 0.85, -0.2, 0.9) * 0.62 + (comp - 1.83) * 0.35
	estab = clampf(0.75 + (razao - 0.9) * 0.6 + (larg - 0.47) * 3.0, 0.5, 1.6)


func at(k: String, d := 0.75) -> float:
	return float((ficha.get("atributos", {}) as Dictionary).get(k, d))


func por(p: Vector3, f: Vector3, e: int) -> void:
	pos = p
	frente = f.normalized()
	vel = Vector3.ZERO
	onda = null
	col = -1.0
	_muda(e)


## Tira equilíbrio. No controle fácil o corpo perdoa quase tudo; o que é grave ainda derruba.
func _perde(q: float) -> void:
	equilibrio -= q * (0.34 if facil else 1.0)


func _muda(e: int) -> void:
	if e == estado and t_estado > 0.0:
		return
	estado = e
	t_estado = 0.0


func direita() -> Vector3:
	return frente.cross(normal).normalized()


# ------------------------------------------------------------------ passo

func passo(dt: float) -> void:
	t_estado += dt
	_vant = vel
	match estado:
		TERRA:
			_terra(dt)
		NADANDO, MERGULHO:
			_nadar(dt)
		CAINDO:
			_cair(dt)
		FURANDO:
			_furar(dt)
		VOANDO:
			_voar(dt)
		_:
			_agua(dt)
			if no_tubo < 0.5:          # de cabeça para fora, o fôlego volta
				folego = minf(folego + dt * 0.10, 1.0)
	acel = acel.lerp((vel - _vant) / dt, 1.0 - exp(-dt * 14.0))
	equilibrio = minf(equilibrio + dt * (0.55 if facil else 0.28) * (0.6 + at("equilibrio") * 0.8) * estab, 1.0)
	if estado in [SURFANDO, VOANDO] and equilibrio <= 0.0:
		cair("equilibrio")


## Superfície sob (x, z). Preenche onda, col, est. Devolve [P, Tc, Tx, n, Vs].
func _superficie(x: float, z: float, y: float) -> Array:
	var o := onda
	if o != null:
		est = mar.estado(o, x)
		if col >= 1.0 and col <= Perfis.COL - 2.0 and o in mar.ondas:
			return _quadro(x, col)       # a coluna é a coordenada: quem anda nela é a integração
		else:
			onda = null
			o = null
			col = -1.0
	if o == null:
		o = mar.onda_em(x, z)
		if o == null:
			est = null
			var h := mar.altura_em(x, z)
			var e := 0.6
			var gx := (mar.swell_fundo(x + e, z) - mar.swell_fundo(x - e, z)) * 0.6 / (2.0 * e)
			var gz := (mar.swell_fundo(x, z + e) - mar.swell_fundo(x, z - e)) * 0.6 / (2.0 * e)
			return [Vector3(x, h, z), Vector3(0, gz, 1), Vector3(1, gx, 0), Vector3(-gx, 1, -gz).normalized(), Vector3.ZERO]
		onda = o
		est = mar.estado(o, x)
		col = -1.0
	col = mar.coluna_perto(o, x, z, y, col, est)
	return _quadro(x, col)


func _quadro(x: float, c: float) -> Array:
	var P := mar.ponto(onda, x, c, est)
	var c0 := maxf(c - 1.5, 0.0)
	var c1 := minf(c + 1.5, Perfis.COL - 1.0)
	var Tc := (mar.ponto(onda, x, c1, est) - mar.ponto(onda, x, c0, est)) / (c1 - c0)
	var Tx := (mar.ponto(onda, x + 0.3, c) - P) / 0.3
	var t0 := mar.t
	mar.t = t0 + 0.02
	var zc := onda.zc
	onda.zc = mar.z_da_crista(mar.t - onda.chegada)
	var Vs := (mar.ponto(onda, x, c) - P) / 0.02
	mar.t = t0
	onda.zc = zc
	return [P, Tc, Tx, Tc.cross(Tx).normalized(), Vs]


func _agua(dt: float) -> void:
	var q := _superficie(pos.x, pos.z, pos.y)
	var P: Vector3 = q[0]
	var n: Vector3 = q[3]
	var Vs: Vector3 = q[4]
	agua_y = P.y
	pos = P
	var em_pe := estado == SURFANDO
	# a prancha não acompanha quina menor que ela: normal suavizada
	normal = normal.slerp(n, 1.0 - exp(-dt * 26.0)).normalized() if normal.dot(n) > -0.95 else n
	frente = (frente - normal * frente.dot(normal)).normalized()
	var r := direita()
	var vw := Vector3.ZERO
	var fase := -3.0
	if onda != null:
		vw = mar.vel_agua(onda, pos.x, col, est)
		fase = est.p
	altura_parede = clampf(1.0 - (col - Perfis.C_A) / float(Perfis.C_B - Perfis.C_A), 0.0, 1.0) if onda != null and col > Perfis.C_A else (1.0 if onda != null and fase > -1.5 and col > 50.0 else 0.0)
	_qd = q
	_vw = vw
	var u := vel - vw
	u -= normal * u.dot(normal)
	var uf := u.dot(frente)
	var us := u.dot(r)
	vel_rel = uf
	deslize = lerpf(deslize, us, 1.0 - exp(-dt * 12.0))
	var a := Vector3(0, -G, 0)
	var g_ef := clampf(carga, 0.2, 3.2)
	match estado:
		SURFANDO:
			_pilotar(dt, fase, uf)
			if _revira != 0.0:
				var g := minf(absf(_revira), dt * 8.5) * signf(_revira)
				frente = frente.rotated(normal, g)
				_revira = 0.0 if absf(_revira) <= dt * 8.5 else _revira - g
			# parede que passou da vertical: ninguém surfa no teto do tubo, o peso traz a prancha de volta
			# (antes de o lábio virar ainda é batida ou aéreo: aí a prancha pode passar da vertical)
			teto = smoothstep(0.10, -0.22, n.y) * smoothstep(0.28, 0.46, fase) if onda != null else 0.0
			if teto > 0.0:
				var desce: Vector3 = (q[1] as Vector3).normalized()
				a += desce * G * 2.2 * teto
				if frente.dot(desce) < 0.25:
					frente = (frente + desce * dt * 7.0 * teto).normalized()
			var hump := 1.0 + 2.2 * smoothstep(3.4, 1.6, absf(uf))        # abaixo disso não plana
			var freio := maxf(-peso, 0.0)
			var tr := k_plan * G * g_ef * 0.62 * hump * (1.0 + freio * 1.9) + k_atrito * uf * uf * (1.0 + 0.5 * absf(rolagem))
			if cmd.tubo:
				tr *= 1.45
			a -= frente * tr * signf(uf) * minf(absf(uf) / 0.6, 1.0)
			# bombear: estica e comprime a favor da parede
			var bomba := maxf(peso, 0.0) * (0.9 + 0.9 * at("velocidade")) * (1.0 + 0.45 * embalo) * smoothstep(11.5 + 2.0 * embalo, 5.0, uf) * (0.45 + 0.55 * altura_parede if onda != null else 0.2)
			a += frente * bomba
			# controle fácil: ficando para trás da onda, a prancha ganha um empurrão para a parede limpa
			if facil and onda != null and frente.x * mar.lado > 0.15:
				a += frente * 7.0 * (smoothstep(0.55, 1.15, fase) if cmd.tubo else smoothstep(0.20, 0.90, fase)) * smoothstep(15.0, 11.0, uf)
			# quilha e borda: seguram até o limite; depois a rabeta solta
			var lim := aderencia * G * minf(g_ef, 1.6) * (0.75 + 0.35 * at("curva"))
			if fase > 1.0 and col > Perfis.C_A - 6.0:
				lim *= 0.55
			if _revira != 0.0:
				lim *= 0.15           # quilhas soltas: a prancha escorrega enquanto termina o giro
			var as_ := clampf(us * (2.6 + absf(uf) * 1.5), -lim, lim)
			a -= r * as_
			if absf(us) > 2.4 and _revira == 0.0:
				_perde(dt * (absf(us) - 2.4) * 0.28 / (0.6 + at("equilibrio")))
			_rasto(us, uf)
		SUBINDO:
			a -= frente * (0.09 * G + 0.02 * uf * uf) * signf(uf)
			a -= r * clampf(us * 5.0, -14.0, 14.0)
			if t_estado > 0.62:
				_muda(SURFANDO)
				equilibrio = minf(equilibrio, 0.85)
				evento.emit("em_pe", {"altura": est.H if est != null else 0.0})
		SENTADO:
			a -= u * 1.6
			_virar_parado(dt, 1.3)
		REMANDO:
			# deitado: remada empurra até a velocidade de cruzeiro; planando na parede o arrasto cai
			var al := vel_remada * (0.85 + 0.3 * at("remada")) * lerpf(0.72, 1.0, energia)
			var forca := cmd.remar * 1.55 * maxf(1.0 - uf / (al * 1.75), 0.0)
			# controle fácil: a onda certa sempre embala quem rema para a praia
			if facil and onda != null and cmd.remar > 0.5 and frente.z > 0.3 and fase > -0.55 and fase < 0.5 and altura_parede > 0.3:
				forca += 4.0 * clampf((mar.cb * 0.7 - vel.z) / 2.0, 0.0, 1.0)
			remando_forca = lerpf(remando_forca, cmd.remar, 1.0 - exp(-dt * 6.0))
			energia = clampf(energia + dt * (0.035 if cmd.remar < 0.2 else -0.014 * (1.4 - at("remada"))), 0.15, 1.0)
			bracada = fposmod(bracada + dt * (0.35 + 0.75 * cmd.remar) * (1.0 if cmd.remar > 0.05 else 0.0), 1.0)
			var plan := smoothstep(2.4, 4.2, uf)
			var arr := lerpf(0.43 * uf * absf(uf), 0.10 * G + 0.026 * uf * uf, plan)
			a += frente * (forca - arr)
			a -= r * clampf(us * 4.0, -12.0, 12.0)
			_virar_parado(dt, 1.15 if uf < 3.0 else 0.7)
	# espumeiro empurra quem não furou
	if onda != null and fase > 0.95 and col > Perfis.C_A - 14.0 and col < Perfis.C_B + 6.0 and estado in [REMANDO, SENTADO, SUBINDO]:
		if estado != FURANDO:
			var forte := est.H * est.A * smoothstep(3.0, 1.4, fase)
			vel = vel.lerp(Vector3(0, 0, mar.cb * 0.95), dt * 3.5)
			if forte > 1.1 and not (facil and estado == SUBINDO) and t_estado > 0.35 and absf(vel.z - mar.cb) > 1.0:
				cair("espumeiro")
				return
	vel += a * dt
	# contato com a água: tira o que entra na superfície; o que sai é segurado só até certo ponto
	var wn := (vel - Vs).dot(n)
	# só o alto da parede solta a prancha: no meio dela a água segura
	var sucao := (lerpf(34.0, 5.0, smoothstep(0.62, 0.80, altura_parede)) if estado == SURFANDO and not cmd.tubo else 34.0) * dt
	var antes := wn
	if wn < 0.0 or wn < sucao or onda == null:
		vel -= n * wn
		carga = lerpf(carga, clampf(-antes / dt / G, 0.0, 6.0), 1.0 - exp(-dt * 16.0))
		_t_livre = 0.0
	else:
		vel -= n * sucao
		carga = lerpf(carga, 0.0, 1.0 - exp(-dt * 16.0))
		_t_livre += dt
	if em_pe and -antes > 5.5 + 3.0 * at("equilibrio"):
		_perde((-antes - 5.5) * 0.10)
	# anda sobre a superfície
	if onda != null:
		var Tc: Vector3 = q[1]
		var Tx: Vector3 = q[2]
		var vt := vel - Vs
		var g11 := Tc.dot(Tc)
		var g12 := Tc.dot(Tx)
		var g22 := Tx.dot(Tx)
		var b1 := vt.dot(Tc)
		var b2 := vt.dot(Tx)
		var det := maxf(g11 * g22 - g12 * g12, 1e-9)
		var dc := (b1 * g22 - b2 * g12) / det
		var dxx := (b2 * g11 - b1 * g12) / det
		if em_pe and teto > 0.75:
			dc = maxf(dc, 0.0)
		col = clampf(col + dc * dt, 0.0, Perfis.COL - 1.0)
		var nx := pos.x + dxx * dt
		var alvo := mar.ponto(onda, nx, col) + Vs * dt
		pos = pos.lerp(alvo, 1.0) if pos.distance_to(alvo) < 1.2 else alvo
		if col < 1.5 or col > Perfis.COL - 2.5:
			onda = null
			col = -1.0
	else:
		pos += vel * dt
		pos.y = P.y
	_transicoes(dt, fase, uf, n)


## Rumo da prancha para levar o corpo a uma altura da parede. A água sobe a face o tempo todo: para
## andar reto o bico tem que apontar um pouco para baixo, e quanto depende da velocidade.
## `sentido` = 1 para a frente da onda, -1 de volta à espuma; `pressa` em m/s parede acima ou abaixo.
func rumo_para(alt: float, sentido := 1.0, pressa := 5.0) -> Vector3:
	if onda == null or _qd.is_empty():
		return frente
	var ec: Vector3 = (_qd[1] as Vector3).normalized()
	var ex := normal.cross(ec)
	if ex.x * mar.lado < 0.0:
		ex = -ex
	var parede := est.H * est.A * 1.5
	var taxa := clampf((altura_parede - alt) * parede * 2.2, -pressa, pressa)
	var corre := (_vw - (_qd[4] as Vector3)).dot(ec)
	var sn := clampf((taxa - corre) / maxf(vel_rel, 2.5), -0.96, 0.96)
	return (ec * sn + ex * sqrt(1.0 - sn * sn) * sentido).normalized()


func _virar_parado(dt: float, k: float) -> void:
	var w := cmd.lado * k
	frente = (frente + direita() * w * dt).normalized()
	rolagem = lerpf(rolagem, cmd.lado * 0.3, 1.0 - exp(-dt * 5.0))


func _pilotar(dt: float, fase: float, uf: float) -> void:
	var lado := cmd.lado
	peso = lerpf(peso, cmd.peso, 1.0 - exp(-dt * 7.0))
	# assistência: sem comando, mantém a linha na altura boa da parede
	if absf(lado) < 0.12 and assist > 0.0 and onda != null and fase > -2.4 and fase < 1.0:
		var along := frente.x * mar.lado
		if along > -0.2:
			var quer := rumo_para(0.45 if not cmd.tubo else 0.34)
			lado = clampf(quer.dot(direita()) * 2.2, -0.75, 0.75) * assist
	var resp := 4.2 + 4.5 * at("curva")
	rolagem = lerpf(rolagem, lado, 1.0 - exp(-dt * resp))
	var raio := raio_min * lerpf(2.6, 1.0, clampf(0.45 - peso * 0.6, 0.0, 1.0)) * lerpf(1.15, 0.85, at("curva"))
	var k := rolagem * (0.35 + 0.65 * absf(rolagem)) / raio
	var w := clampf(k * maxf(absf(uf), 1.6), -5.2, 5.2)
	frente = (frente + direita() * w * dt).normalized()
	# corpo comprime na curva e estica na saída
	var alvo_c := 0.38 + 0.38 * absf(rolagem) + 0.25 * maxf(-peso, 0.0) + 0.18 * clampf(carga - 1.0, 0.0, 1.0)
	if cmd.tubo or no_tubo > 0.3:
		alvo_c = 0.95
	if cmd.levantar:
		alvo_c = 0.92
	compressao = lerpf(compressao, alvo_c, 1.0 - exp(-dt * 6.0))


func _rasto(us: float, uf: float) -> void:
	_ult_borda = absf(rolagem) * uf * uf / maxf(raio_min, 1.0) * 0.12 + absf(us) * 1.4


## Água jogada pela borda agora (0..~10), para o respingo e o som.
func leque() -> float:
	return _ult_borda if estado == SURFANDO else 0.0


func _transicoes(dt: float, fase: float, uf: float, n: Vector3) -> void:
	match estado:
		REMANDO:
			if cmd.furar:
				_muda(FURANDO)
				evento.emit("joelhinho", {})
			elif cmd.levantar and pegou():
				_dropar(_quadro(pos.x, col)[1])
				_muda(SUBINDO)
				evento.emit("drop", {"fase": fase, "altura": est.H})
			elif cmd.sentar and uf < 2.0:
				_muda(SENTADO)
			elif cmd.largar:
				largar()
				return
			_raso()
		SENTADO:
			if cmd.largar:
				largar()
				return
			if cmd.remar > 0.1 or cmd.furar:
				_muda(REMANDO)
			energia = minf(energia + dt * 0.05, 1.0)
		SURFANDO:
			_na_onda(dt, fase, uf, n)


## Solta a cordinha e mergulha; a prancha fica boiando por perto.
func largar() -> void:
	longe = true
	na_mao = false
	boia = Vector3(pos.x, 0, pos.z)
	pos_prancha = pos
	onda = null
	col = -1.0
	est = null
	vel = Vector3(frente.x, 0, frente.z).normalized() * 1.6 + Vector3(0, -1.6, 0)
	pos += Vector3(0, -0.35, 0)
	inclina = -0.8
	_muda(MERGULHO)
	evento.emit("largou", {})
	evento.emit("mergulhou", {})


## Sobe de volta na prancha que ficou boiando.
func montar_de_novo() -> void:
	var f := frente
	por(Vector3(pos_prancha.x, 0, pos_prancha.z), Vector3(f.x, 0, f.z), SENTADO)
	longe = false
	prof = 0.0
	inclina = 0.0
	normal = Vector3.UP
	equilibrio = 1.0
	evento.emit("montou", {})


## Joelhinho: afunda a prancha e passa por baixo; perto da superfície a espuma ainda arrasta.
func _furar(dt: float) -> void:
	prof = lerpf(prof, 1.25 if t_estado < 1.45 else -0.05, 1.0 - exp(-dt * 4.5))
	folego = maxf(folego - dt * 0.05, 0.0)
	onda = null
	col = -1.0
	est = null
	var turb := mar.turbulencia(pos.x, pos.z)
	var arr := turb * smoothstep(1.0, 0.25, prof)
	vel = vel.lerp(Vector3(frente.x, 0, frente.z).normalized() * 1.25 * (1.0 - arr) + Vector3(0, 0, mar.cb * 0.7) * arr, 1.0 - exp(-dt * 3.0))
	pos += Vector3(vel.x, 0, vel.z) * dt
	agua_y = mar.altura_em(pos.x, pos.z)
	pos.y = agua_y
	normal = normal.slerp(Vector3.UP, 1.0 - exp(-dt * 6.0)).normalized()
	frente = (frente - normal * frente.dot(normal)).normalized()
	if t_estado > 0.5 and prof < 0.45 and turb > 0.8:
		var o := mar.onda_em(pos.x, pos.z)
		if o != null and mar.estado(o, pos.x).H > 1.2 and absf(o.zc - pos.z) < 2.0:
			cair("espumeiro")
			return
	if t_estado > 1.9:
		prof = 0.0
		_muda(REMANDO)


## Dá para ficar em pé agora? Tem que estar na parede (não atrás da crista), com ela já inclinada,
## de bico para a praia e embalado. Cedo demais a onda passa por baixo; tarde demais o lábio leva.
func pegou() -> bool:
	if estado != REMANDO or onda == null or est == null:
		return false
	return normal.z > 0.30 and frente.z > 0.2 and est.p > -1.1 and est.p < 0.55 and col > Perfis.C_A + 5.0 and altura_parede > 0.25 and vel.z > mar.cb * lerpf(0.62, 0.45, assist)


## Primeiro empurrão: mãos na borda, prancha solta parede abaixo já apontando para a linha.
func _dropar(Tc: Vector3) -> void:
	var desce := Tc.normalized()
	var quer := (2.2 + 1.2 * at("drop")) * lerpf(0.75, 1.0, assist)
	var tem := (vel - Vector3(0, 0, mar.cb)).dot(desce)
	if tem < quer:
		vel += desce * (quer - tem)


func _raso() -> void:
	if mar.chao(pos.x, pos.z) > agua_y - 0.45 and pos.z > mar.praia_z(pos.x) - 14.0:
		_muda(TERRA)
		na_mao = true
		evento.emit("areia", {})


func _na_onda(dt: float, fase: float, uf: float, n: Vector3) -> void:
	# tubo: o lábio está por cima da cabeça?
	var cob := 0.0
	if onda != null and fase > 0.25 and fase < 1.9 and est.cam > 0.9:
		var ponta := mar.ponto(onda, pos.x, Perfis.C_A + 1.0, est)
		if col > Perfis.C_A + 6.0 and ponta.z > pos.z - 0.15 and ponta.y > pos.y - 0.4:
			cob = clampf((ponta.z - pos.z + 0.4) / 0.9, 0.0, 1.0) * smoothstep(0.25, 0.6, fase)
	no_tubo = lerpf(no_tubo, cob, 1.0 - exp(-dt * 8.0))
	if no_tubo > 0.5:
		if t_tubo == 0.0:
			evento.emit("tubo_entra", {})
		t_tubo += dt
		folego = maxf(folego - dt * 0.02, 0.2)
	elif t_tubo > 0.0 and no_tubo < 0.2:
		evento.emit("tubo_sai", {"tempo": t_tubo})
		t_tubo = 0.0
	# lábio na cabeça
	if onda != null and fase > 0.45 and fase < 1.7 and t_estado > 0.4 and col > Perfis.C_A + 6.0:
		var cab := pos + normal * (lerpf(1.55, 0.95, compressao))
		var c2 := mar.coluna_perto(onda, pos.x, cab.z, cab.y, Perfis.C_A + 4.0, est)
		var lp := mar.ponto(onda, pos.x, c2, est)
		if c2 < Perfis.C_A + 14.0 and lp.distance_to(cab) < 0.32:
			_perde(dt * (3.4 if not cmd.tubo else 1.6) * (0.5 + est.H * 0.4) * (1.25 - at("tubo") * 0.6))
			if equilibrio <= 0.0:
				cair("labio")
				return
	# engolido pelo espumeiro
	if onda != null and fase > 1.35 and col > Perfis.C_A - 4.0 and col < Perfis.C_B:
		var f := smoothstep(1.35, 1.9, fase) * est.H * est.A
		# de lado a espuma derruba; de bico para a praia ela só empurra
		f *= lerpf(1.0, 0.25, smoothstep(0.45, 0.88, frente.z))
		_perde(dt * clampf(f, 0.0, 3.0) * 0.55 / (0.5 + at("equilibrio")))
		vel = vel.lerp(Vector3(vel.x * 0.6, vel.y, mar.cb), dt * 1.8)
	# bico enterrado: a frente da prancha entra na água na transição
	_bico_t -= dt
	if onda != null and _bico_t <= 0.0:
		_bico_t = 0.05
		var b := pos + frente * comp * 0.46 + normal * (0.10 + 0.10 * float(prancha.get("rocker", 0.5)))
		var cb2 := mar.coluna_perto(onda, b.x, b.z, b.y, clampf(col + 6.0 * signf(frente.z), 0.0, 223.0))
		var sp := mar.ponto(onda, b.x, cb2)
		var fundo := (sp - b).dot(normal)
		if fundo > 0.22 and uf > 3.2 and frente.y < -0.25:
			_perde((fundo - 0.22) * (2.2 + peso * 1.4) * (1.3 - at("drop") * 0.7))
			if equilibrio <= 0.0:
				cair("bico")
				return
	# salto no lábio: com impulso, no alto da parede e antes de ele cair, a prancha sai por cima da crista
	if cmd.levantar and onda != null and t_estado > 0.4 and uf > 4.2 and altura_parede > 0.74 and fase > -1.0 and fase < 0.55 and n.y > -0.35 and vel.y > 0.3:
		t_ar = 0.0
		giro_ar = 0.0
		_muda(VOANDO)
		# a parede vira rampa: parte da velocidade ao longo dela vira altura, e o corpo segue com a onda
		vel.y += 0.9 + 1.5 * at("aereo") + 0.10 * (uf - 4.2)
		vel.z = maxf(vel.z, mar.cb + 0.5)
		normal = normal.slerp(Vector3.UP, 0.35).normalized()
		_saltou = true
		evento.emit("decola", {"vy": vel.y})
		return
	# voou?
	if _t_livre > 0.05 and vel.dot(n) > 0.5 and uf > 2.0 and (altura_parede > 0.66 or onda == null or _t_livre > 0.25):
		t_ar = 0.0
		giro_ar = 0.0
		_muda(VOANDO)
		_saltou = vel.y > 1.2 and n.y > -0.35
		if _saltou:
			if cmd.levantar:
				vel += Vector3.UP * (1.0 + 1.3 * at("aereo"))
			evento.emit("decola", {"vy": vel.y})
		return
	# saiu por trás, a onda acabou ou ele quis parar
	if (cmd.sentar and t_estado > 0.6) or onda == null or col < Perfis.C_A - 34.0 or (fase < -2.2 and uf < 2.4) or (uf < 1.0 and t_estado > 1.0 and _revira == 0.0):
		_t_livre += 0.0
		if t_estado > 0.6:
			evento.emit("fim", {"limpo": true})
			# com a espuma atrás ele deita e deixa ela levar; parar ali seria um caldo
			vel = Vector3(vel.x * 0.3, 0.0, mar.cb * 0.95) if onda != null and fase > 0.9 else vel * 0.4
			_muda(REMANDO)
			energia = maxf(energia, 0.6)
		return
	# chegou no raso
	if pos.z > mar.praia_z(pos.x) - 9.0:
		evento.emit("fim", {"limpo": true})
		_muda(REMANDO)


func _voar(dt: float) -> void:
	t_ar += dt
	vel.y -= G * dt
	vel *= 1.0 - 0.02 * dt
	var w := (cmd.girar if absf(cmd.girar) > 0.05 else cmd.lado) * (3.2 + 4.4 * at("aereo"))
	if facil:
		w = _alinha_pouso(w)
	giro_ar += w * dt
	agarrando = cmd.agarrar
	var eixo := normal.slerp(Vector3.UP, 1.0 - exp(-dt * 2.5)).normalized()
	normal = eixo
	frente = frente.rotated(normal, -w * dt)
	frente = (frente - normal * frente.dot(normal)).normalized()
	rolagem = lerpf(rolagem, 0.0, dt * 3.0)
	compressao = lerpf(compressao, 0.9 if agarrando else 0.6, 1.0 - exp(-dt * 8.0))
	pos += vel * dt
	# pousou?
	var o := mar.onda_em(pos.x, pos.z)
	var y := -1e9
	var c := -1.0
	var n := Vector3.UP
	var vs := Vector3.ZERO        # a parede anda para a praia: o tranco do pouso é contra ela
	if o != null:
		var e := mar.estado(o, pos.x)
		c = mar.coluna_perto(o, pos.x, pos.z, pos.y, -1.0, e)
		onda = o
		est = e
		var q := _quadro(pos.x, c)
		n = q[3]
		vs = q[4]
		if (pos - (q[0] as Vector3)).dot(n) < 0.0 and (vel - vs).dot(n) < 0.5:
			y = 1.0
	else:
		y = 1.0 if pos.y < mar.altura_em(pos.x, pos.z) else -1e9
	if t_ar > 0.12 and y > 0.0:
		_pousar(n, c, o, vs)
	elif t_ar > 4.0:
		cair("aereo")


## Ajuda do controle fácil: perto da água a prancha procura a direção em que o corpo está indo.
func _alinha_pouso(w: float) -> float:
	var h := pos.y - mar.altura_em(pos.x, pos.z)
	var cai := maxf(-vel.y, 0.5)
	if vel.y > 0.5 or h / cai > 0.55 or t_ar < 0.15:
		return w
	var vh := Vector3(vel.x, 0, vel.z)
	var fh := Vector3(frente.x, 0, frente.z)
	if vh.length() < 0.5 or fh.length() < 0.1:
		return w
	var ang := fh.signed_angle_to(vh, Vector3.UP)
	return clampf(-ang * 9.0, -9.0, 9.0)


func _pousar(n: Vector3, c: float, o: Mar.Onda, vs := Vector3.ZERO) -> void:
	var rel := vel - vs
	var bate := maxf(-rel.dot(n), 0.0)
	var vt := rel - n * rel.dot(n)
	var f := (frente - n * frente.dot(n)).normalized()
	var alinh := f.dot(vt.normalized()) if vt.length() > 1.0 else 1.0
	if facil and o != null and alinh < 0.8:
		# pousa de frente para a parede, já andando
		frente = f.slerp(vt.normalized(), 0.8).normalized() if alinh > -0.7 and vt.length() > 1.0 else vt.normalized() if vt.length() > 1.0 else f
		if frente.x * mar.lado < 0.25:
			frente = (Vector3(mar.lado, 0, 0.45) - n * Vector3(mar.lado, 0, 0.45).dot(n)).normalized()
		f = frente
		alinh = 1.0
	if facil and o != null:
		vel += f * maxf(6.5 - vel.dot(f), 0.0)
	var troca := alinh < -0.35       # caiu de rabeta: de "fakie", dá para salvar
	var custo := maxf(bate - 2.8, 0.0) * 0.20 + (1.0 - absf(alinh)) * 1.35 + (0.18 if troca else 0.0)
	custo *= 1.35 - 0.75 * at("aereo")
	normal = n
	frente = f
	col = c
	onda = o
	carga = clampf(1.0 + bate * 0.35, 1.0, 5.0)
	compressao = 1.0
	_t_livre = 0.0
	# pousou de rabeta (reverse): a prancha termina o giro escorregando na água
	_revira = f.signed_angle_to(vt.normalized(), n) if troca else 0.0
	if troca and absf(giro_ar) > 0.5 and signf(_revira) == signf(giro_ar):
		_revira -= TAU * signf(_revira)
	var d := {"tempo": t_ar, "giro": rad_to_deg(giro_ar), "agarrou": agarrando, "bate": bate}
	agarrando = false
	_perde(custo)
	if equilibrio <= 0.0:
		if _saltou:
			evento.emit("aereo_errado", d)
		cair("aereo" if _saltou else "equilibrio")
	else:
		_muda(SURFANDO)
		t_estado = 0.7
		if _saltou:
			evento.emit("aereo", d)


## Volta ao pico de carona no jet-ski (a tela cobre a viagem).
func carona(p: Vector3) -> void:
	por(p, Vector3(0, 0, -1), SENTADO)
	longe = false
	inclina = 0.0
	prof = 0.0
	normal = Vector3.UP
	energia = maxf(energia, 0.8)
	equilibrio = 1.0


# ------------------------------------------------------------------ queda, nado e mergulho

func cair(motivo: String) -> void:
	if estado == CAINDO:
		return
	var H := est.H * est.A if est != null else 0.6
	var forca := clampf(vel.length() * 0.05 + H * 0.16 * (1.6 if motivo in ["labio", "espumeiro"] else 1.0), 0.05, 1.4)
	var fundo := -mar.chao(pos.x, pos.z) + mar.mare
	t_tubo = 0.0
	no_tubo = 0.0
	_muda(CAINDO)
	equilibrio = 0.0
	prof = 0.3
	var d := dano.queda(forca, fundo, float(mar.pico.get("coral", 0.0)), motivo, prancha)
	evento.emit("caiu", {"motivo": motivo, "forca": forca, "dano": d})


## Caldo: o turbilhão segura embaixo por um tempo que cresce com a onda; o fôlego corre.
func _cair(dt: float) -> void:
	var H := 0.8
	var o := mar.onda_em(pos.x, pos.z)
	var turb := mar.turbulencia(pos.x, pos.z)
	if o != null:
		H = mar.estado(o, pos.x).H
	var alvo := Vector3(0, 0, mar.cb * 0.75 * turb)
	vel = vel.lerp(alvo + Vector3(sin(t_estado * 5.0), 0, cos(t_estado * 4.1)) * turb * 1.2, dt * 1.8)
	pos.x += vel.x * dt
	pos.z += vel.z * dt
	prof = lerpf(prof, clampf(0.5 + H * 0.35 * turb, 0.2, 2.6) if t_estado < 1.2 + H * 0.55 else -0.1, dt * 1.6)
	folego = maxf(folego - dt * (0.055 + 0.05 * turb) * (1.4 - 0.6 * at("folego")), 0.0)
	agua_y = mar.altura_em(pos.x, pos.z)
	pos.y = maxf(agua_y - maxf(prof, 0.0), mar.chao(pos.x, pos.z) + 0.15)
	if folego <= 0.0:
		dano.sofrer("folego", 0.10 * dt)
	if prof < 0.06 and t_estado > 1.0:
		if dano.quebrada or dano.solta:
			_muda(NADANDO)
		else:
			_muda(REMANDO)
			normal = Vector3.UP
			frente = Vector3(0, 0, -1) if pos.z < mar.praia_z(pos.x) - 30.0 else Vector3(0, 0, 1)
		equilibrio = 1.0
		evento.emit("voltou", {})


func _nadar(dt: float) -> void:
	agua_y = mar.altura_em(pos.x, pos.z)
	var chao := mar.chao(pos.x, pos.z)
	var alvo := Vector3(cmd.andar.x, 0, cmd.andar.y) * (2.1 if cmd.correr else 1.4)
	var fundo_agora := agua_y - pos.y
	# depois de um caldo o corpo pode estar virado: na água a frente é sempre na horizontal
	frente.y = 0.0
	frente = frente.normalized() if frente.length() > 0.05 else Vector3(0, 0, 1)
	if estado == MERGULHO:
		# embaixo d'água nada para onde olha: a pernada de golfinho rende mais que o crawl
		alvo = Vector3(cmd.andar.x, cmd.vertical, cmd.andar.y).limit_length(1.0) * (3.0 if cmd.correr else 2.0)
		alvo.y += (1.5 if cmd.subir else 0.0) - (1.5 if cmd.mergulhar else 0.0)
		if alvo.length() < 0.1 and fundo_agora < 1.5:
			alvo.y += 0.35                       # raso e parado o corpo boia
		var gasto := (0.010 if facil else 0.018) * (1.5 if cmd.correr else 1.0)
		folego = maxf(folego - dt * gasto * (1.5 - at("folego")), 0.0)
		if folego <= 0.0:
			alvo.y = 1.8
			dano.sofrer("folego", 0.06 * dt)
	elif cmd.mergulhar and agua_y - chao > 1.1:
		_muda(MERGULHO)
		vel.y = -1.8
		evento.emit("mergulhou", {})
	vel = vel.lerp(alvo, 1.0 - exp(-dt * 2.6))
	var hor := Vector2(vel.x, vel.z).length()
	inclina = lerpf(inclina, clampf(atan2(vel.y, maxf(hor, 0.5)), -1.25, 1.25) if estado == MERGULHO else 0.0, 1.0 - exp(-dt * 3.5))
	var turb := mar.turbulencia(pos.x, pos.z)
	var raso := clampf(1.0 - (agua_y - pos.y) / 2.5, 0.0, 1.0)
	pos += (vel + Vector3(0, 0, mar.cb * 0.6 * turb * raso)) * dt
	if alvo.length() > 0.2 and Vector2(alvo.x, alvo.z).length() > 0.1:
		var f := Vector3(alvo.x, 0, alvo.z).normalized()
		var ang := frente.signed_angle_to(f, Vector3.UP)
		frente = frente.rotated(Vector3.UP, ang * (1.0 - exp(-dt * 3.0))).normalized()
	normal = Vector3.UP
	if estado == NADANDO:
		pos.y = agua_y - 0.05
		folego = minf(folego + dt * 0.22, 1.0)
	else:
		pos.y = clampf(pos.y, chao + 0.45, agua_y)
		prof = agua_y - pos.y
		if prof < 0.08 and t_estado > 0.6:
			_muda(NADANDO)
			evento.emit("emergiu", {})
	bracada = fposmod(bracada + dt * 0.7, 1.0)
	if agua_y - chao < 0.85:
		if not longe:
			na_mao = not (dano.quebrada or dano.solta)
		inclina = 0.0
		_muda(TERRA)


## Finca a prancha na areia para andar e nadar livre, ou pega de volta.
func soltar_na_areia() -> void:
	if na_mao:
		longe = true
		na_mao = false
		boia = Vector3(pos.x, 0, pos.z)
		pos_prancha = pos
		evento.emit("largou", {})
	elif pode_montar():
		longe = false
		na_mao = true
		evento.emit("montou", {})


func pode_montar() -> bool:
	return longe and Vector2(pos_prancha.x - pos.x, pos_prancha.z - pos.z).length() < 2.6


func _terra(dt: float) -> void:
	var chao := mar.chao(pos.x, pos.z)
	agua_y = mar.altura_em(pos.x, pos.z)
	var fundo := maxf(agua_y - chao, 0.0)
	var v := (4.6 if cmd.correr else 1.75) * lerpf(1.0, 0.35, clampf(fundo / 0.8, 0.0, 1.0)) * dano.andar()
	var alvo := Vector3(cmd.andar.x, 0, cmd.andar.y) * v
	vel = vel.lerp(alvo, 1.0 - exp(-dt * 7.0))
	vel.y = 0.0
	pos += vel * dt
	pos.y = mar.chao(pos.x, pos.z)
	normal = Vector3.UP
	if alvo.length() > 0.2:
		var f := alvo.normalized()
		var ang := frente.signed_angle_to(f, Vector3.UP)
		frente = frente.rotated(Vector3.UP, clampf(ang, -dt * 7.0, dt * 7.0))
	folego = minf(folego + dt * 0.2, 1.0)
	energia = minf(energia + dt * 0.08, 1.0)
	if fundo > (0.75 if na_mao else 0.95):
		if na_mao and not longe and not dano.quebrada:
			_muda(REMANDO)
			frente = Vector3(vel.x, 0, vel.z).normalized() if vel.length() > 0.5 else Vector3(0, 0, -1)
			evento.emit("na_agua", {})
		else:
			_muda(NADANDO)
