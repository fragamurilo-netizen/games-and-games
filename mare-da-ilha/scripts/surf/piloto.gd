class_name Piloto
extends RefCounted
## IA que surfa com as mesmas regras do jogador: escolhe a onda, rema, dropa, lê a parede e
## encaixa manobras do repertório do atleta (estilo em data/surfistas.json).

static var BAIXO := 0.26       # altura da linha sob um lábio curto; no tubo largo fica mais alta, longe de onde ele cai
static var RETO := 1.35
static var GANHO := 7.0         # firmeza no leme dentro do tubo: folga ali é cabeça no lábio
static var TP := 0.80          # fase prevista no fim da manobra até a qual ainda vale subir
static var SOBRA := 0.8          # quanto o lábio pode ganhar dele por segundo antes de desistir da parede
static var OMBRO := 12.0
var s: Surfista
var alvo: Mar.Onda = null
var ajuste_z := -3.0
var linha := 0                # variação de posição no pico
var t_fase := 0.0
var fase_entrada := -0.35      # quanto a onda já armou quando ele fica em pé (0 = vertical)
var _passa := -1               # onda que ele já viu que não alcança: deixa passar
var _p_id := -1
var _p_ant := 0.0
var _p_seg := 0.6
var fase := "linha"           # linha, cavar, subir, bater, voltar, tubo
var rng := RandomNumberGenerator.new()
var pode_ir: Callable = func(_o: Mar.Onda) -> bool: return true
var _t_pop := 0.0
var _querer := {}


func ligar(sf: Surfista, semente := 1) -> void:
	s = sf
	rng.seed = semente
	_querer = s.ficha.get("estilo", {})


func gosta(k: String, d := 0.5) -> float:
	return float(_querer.get(k, d))


## Onde esperar: um pouco fora de onde a série quebra, no começo da parede.
func pico_z() -> float:
	return s.mar.z_pico + ajuste_z - s.mar.altura * 1.2 + s.mar.cb * absf(x_pico()) / float(s.mar.pico.get("corrida", 7.0)) * 0.6


func passo(dt: float) -> void:
	var c := s.cmd
	c.levantar = false; c.furar = false; c.sentar = false; c.tubo = false; c.agarrar = false
	c.remar = 0.0; c.lado = 0.0; c.peso = 0.0; c.girar = 0.0
	t_fase += dt
	match s.estado:
		Surfista.TERRA:
			c.andar = Vector2(0, -1); c.correr = true
		Surfista.NADANDO, Surfista.MERGULHO:
			c.andar = Vector2(0, 1); c.subir = true
		Surfista.SENTADO:
			_esperar(dt)
		Surfista.REMANDO:
			_remar(dt)
		Surfista.SURFANDO:
			_surfar(dt)
		Surfista.VOANDO:
			var falta := s.giro_ar
			c.girar = float(_querer.get("_giro", 0.0))
			if absf(falta) > float(_querer.get("_giro_max", 0.0)):
				c.girar = 0.0
			c.agarrar = s.t_ar > 0.15 and gosta("aereo") > 0.6


func _virar_para(d: Vector3, k := 2.4) -> float:
	var r := s.direita()
	var x := d.dot(r)
	if d.dot(s.frente) < -0.1:
		return 1.0 if x >= 0.0 else -1.0
	return clampf(x * k, -1.0, 1.0)


func _esperar(dt: float) -> void:
	_escolher()
	var longe := absf(s.pos.z - pico_z()) > 7.0 or absf(s.pos.x - x_pico()) > 9.0
	if alvo != null or longe:
		s.cmd.remar = 1.0


func x_pico() -> float:
	# onda cavada se pega no fundo do pico; a gorda, mais no ombro, com parede aberta pela frente
	var fundo := smoothstep(2.0, 2.4, float(s.mar.pico.get("tipo", 1.6)))
	return (lerpf(OMBRO, 3.0, fundo) + linha * 5.0) * s.mar.lado


func _escolher() -> void:
	if alvo != null:
		if alvo.zc > s.pos.z + 6.0 or alvo not in s.mar.ondas or not pode_ir.call(alvo):
			alvo = null
		return
	for o in s.mar.ondas:
		var falta := s.pos.z - o.zc
		if falta > 14.0 and falta < 95.0 and o.forca > float(_querer.get("exigencia", 0.8)) and o.id != _passa and pode_ir.call(o) \
				and s.mar.quando(o, s.pos.x, fase_entrada) - s.mar.t > 0.8:      # a que já vem quebrando se fura, não se rema
			alvo = o
			return


func _remar(dt: float) -> void:
	var c := s.cmd
	_escolher()
	var m := s.mar
	# fura a onda que já quebrou à frente
	for o in m.ondas:
		var d := s.pos.z - o.zc
		if d > 0.0 and d < 6.5 and o != alvo:
			var e := m.estado(o, s.pos.x)
			if e.p > 0.25 and s.frente.z < 0.2 and e.H * e.A > 0.5:
				c.furar = d < 3.5 + m.cb * 0.35
				c.remar = 1.0
				return
	if alvo != null:
		# onde e quando esta onda fica em pé neste ponto da linha
		var t_ent := m.quando(alvo, s.pos.x, fase_entrada)
		var z_ent := m.z_da_crista(t_ent - alvo.chegada) + alvo.forca * m.altura * 0.45
		var falta := t_ent - m.t
		var praia := Vector3(0.12 * m.lado, 0, 1).normalized()
		if falta < -1.6 or (falta > 3.0 and absf(z_ent - s.pos.z) > falta * 1.7 + 4.0):
			alvo = null
			return
		# faltou remar para fora: a onda quebraria antes de chegar nele. Deixa passar e fura
		if falta > 0.5 and falta < 5.2 and s.pos.z - z_ent > 3.0 + falta * 0.5:
			_passa = alvo.id
			alvo = null
			return
		if falta > 5.2:
			# ajusta a posição: rema para fora ou deixa vir
			var dz := z_ent - 5.0 - s.pos.z
			var dirp := Vector3(x_pico() - s.pos.x, 0, dz)
			if absf(dz) > 1.5:
				c.lado = _virar_para(dirp.normalized())
				c.remar = 1.0 if s.frente.dot(dirp.normalized()) > 0.2 else 0.2
			return
		c.lado = _virar_para(praia)
		c.remar = 1.0 if s.frente.z > 0.3 and falta < 3.4 else 0.0
		if s.onda == alvo and s.pegou():
			_t_pop += dt
			if _t_pop > 0.05:
				c.levantar = true
				_t_pop = 0.0
				fase = "cavar"
				t_fase = 0.0
		return
	# volta ao pico pelo canal, longe da zona de impacto
	var xp := x_pico()
	var zp := pico_z()
	var fora := s.pos.z < zp + 10.0
	var al := Vector3(xp - s.pos.x, 0, zp - s.pos.z)
	if not fora:
		var canal := (float(m.pico.get("alcance", 130.0)) * 0.55) * m.lado
		al.x = (canal - s.pos.x) * smoothstep(zp + 6.0, zp + 40.0, s.pos.z) + al.x * 0.3
		al.z = minf(al.z, -absf(al.x) * 0.5)
	if al.length() < 3.0:
		c.sentar = true
		return
	c.lado = _virar_para(al.normalized())
	c.remar = 0.85 if s.frente.dot(al.normalized()) > 0.3 else 0.3


func _surfar(dt: float) -> void:
	var c := s.cmd
	var m := s.mar
	if s.onda == null:
		return
	var l := float(m.lado)
	var e := s.est
	var h := s.altura_parede
	var v := s.vel_rel
	# quanto a parede à frente já está em pé
	var ef := m.estado(s.onda, s.pos.x + l * 7.0)
	var atras := m.estado(s.onda, s.pos.x - l * 4.0)
	var cav := e.cam
	# leitura da onda: quanto a fase muda por metro para a frente e por segundo parado, e onde ele
	# estaria nela depois de uma manobra, que custa quase um segundo de corrida
	var por_m := (e.p - ef.p) / 7.0
	var vx := s.vel.x * l
	if _p_id == s.onda.id and dt > 0.0:
		_p_seg = lerpf(_p_seg, clampf((e.p - _p_ant) / dt + por_m * vx, 0.0, 4.0), minf(dt * 6.0, 1.0))
	else:
		_p_seg = 0.6
	_p_id = s.onda.id
	_p_ant = e.p
	var depois := e.p + (_p_seg - por_m * 3.5) * 0.9
	var corrida := _p_seg - por_m * maxf(vx, 0.0)      # > 0: o lábio está ganhando dele
	var quer := s.rumo_para(0.45)
	var baixo := lerpf(BAIXO, 0.34, smoothstep(1.3, 1.7, cav))
	match fase:
		"cavar":
			# desce a face e cava apontando para a parede
			quer = s.rumo_para(0.12, 1.0, 5.0) if t_fase < 0.55 else s.rumo_para(0.45)
			if t_fase > 1.0 or h < 0.20:
				fase = "linha"; t_fase = 0.0
		"linha":
			c.peso = 0.9 if e.p > -0.5 or v < 6.0 else 0.35
			if e.p < -1.0 and v > 4.5:
				fase = "voltar"; t_fase = 0.0
			elif t_fase > 0.45 and v > 5.0 and ef.p < 0.2 and (depois < TP or cav > 1.65):
				if cav > 1.65 and e.p > -0.35 and rng.randf() < 0.55 + gosta("tubo") * 0.4:
					fase = "tubo"
				else:
					fase = "subir"
				t_fase = 0.0
			if ef.p > 0.55:           # seção fechando à frente: acelera por baixo
				quer = s.rumo_para(0.22); c.peso = 1.0
			elif depois > TP:          # o lábio já vem: corre para a parede aberta antes de subir
				quer = s.rumo_para(0.34); c.peso = 1.0
		"subir":
			quer = s.rumo_para(0.98, 1.0, 5.5)
			c.peso = 0.2
			if e.p > 0.55:            # chegou tarde, o teto fechou: desce e corre
				fase = "tubo" if cav > 1.4 else "linha"; t_fase = 0.0
			elif h > 0.74 or t_fase > 1.2:
				fase = "bater"; t_fase = 0.0
				_querer["_ar"] = rng.randf() < gosta("aereo") * 0.45 and v > 6.5
				_querer["_giro"] = -l if rng.randf() < 0.75 else 0.0
				# nem todo giro sai redondo: quem é menos aerialista erra mais o ponto de parar
				_querer["_giro_max"] = (3.3 if rng.randf() < 0.5 else 6.1) + rng.randfn(0.0, 1.25 * (1.45 - s.at("aereo")))
		"bater":
			if _querer.get("_ar", false) and t_fase < 0.35:
				quer = s.rumo_para(1.2, 1.0, 7.0); c.levantar = true; c.peso = 0.3
			else:
				# com folga joga a rabeta e desce; com o lábio chegando a batida sai correndo na linha
				var aperto := smoothstep(-0.10, 0.25, e.p)
				quer = s.rumo_para(lerpf(0.15, 0.38, aperto), lerpf(0.25, 1.0, aperto), 9.0)
				c.peso = lerpf(-0.75 * (0.5 + gosta("forca") * 0.6), 0.5, aperto)
				if h < 0.55 or t_fase > 0.9:
					fase = "cavar" if aperto < 0.5 else "linha"; t_fase = 0.3
		"voltar":
			# passou da parede: cutback até perto da espuma
			quer = s.rumo_para(0.5, -1.0, 3.0)
			c.peso = -0.45
			if (s.frente.x * l < -0.45 and t_fase > 0.7) or t_fase > 1.6 or atras.p > 0.7:
				fase = "cavar"; t_fase = 0.3
		"tubo":
			c.tubo = true
			# quanto mais o lábio cobre, mais baixa a linha: a cabeça precisa caber debaixo dele
			quer = s.rumo_para(lerpf(0.34, baixo, smoothstep(0.35, 0.65, e.p)))
			# espera o lábio cobrir, foge antes de fechar
			if e.p < 0.05:
				c.peso = -0.5
			elif e.p > 0.62:
				c.peso = 1.0
			else:
				c.peso = 0.25
			if e.p < -0.6 or t_fase > 7.0:
				fase = "subir"; t_fase = 0.0
	# lábio em cima da cabeça: agacha e protege, mesmo sem ter vindo pelo tubo
	if e.p > 0.42 and e.p < 1.7:
		c.tubo = true
		if fase in ["linha", "cavar"]:
			quer = s.rumo_para(baixo); c.peso = 1.0
	# a espuma alcançou: vira de bico para a praia, aguenta o tranco e encerra a onda em pé
	# ou a seção fechou e não há tubo para passar: melhor sair pela frente do que levar o lábio na cabeça
	if (e.p > RETO and h < 0.62) or (cav < 1.5 and e.p > 0.45 and corrida > SOBRA) or (fase == "reto" and e.p > 0.45):
		if fase != "reto":
			fase = "reto"; t_fase = 0.0
		c.tubo = false
		c.peso = 0.0
		var praia := Vector3(0.25 * l, 0, 1.0)
		quer = (praia - s.normal * praia.dot(s.normal)).normalized()
		c.sentar = t_fase > 1.5
	elif fase == "reto":
		fase = "linha"; t_fase = 0.0
	c.lado = _virar_para(quer, lerpf(2.6, GANHO, smoothstep(0.25, 0.55, e.p)))
