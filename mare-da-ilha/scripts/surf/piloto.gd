class_name Piloto
extends RefCounted
## IA que surfa com as mesmas regras do jogador: escolhe a onda, rema, dropa, lê a parede e
## encaixa manobras do repertório do atleta (estilo em data/surfistas.json).

var s: Surfista
var alvo: Mar.Onda = null
var linha := 0                # variação de posição no pico
var t_fase := 0.0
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
	return s.mar.z_pico - 9.0 - s.mar.altura * 2.0 + s.mar.cb * absf(x_pico()) / float(s.mar.pico.get("corrida", 7.0)) * 0.6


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
	return (3.0 + linha * 5.0) * s.mar.lado


func _escolher() -> void:
	if alvo != null:
		if alvo.zc > s.pos.z + 6.0 or alvo not in s.mar.ondas:
			alvo = null
		return
	for o in s.mar.ondas:
		var falta := s.pos.z - o.zc
		if falta > 14.0 and falta < 95.0 and o.forca > float(_querer.get("exigencia", 0.8)) and pode_ir.call(o):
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
	if alvo != null and s.pos.z > pico_z() + 9.0 and s.pos.z - alvo.zc > 25.0:
		alvo = null
	if alvo != null:
		var d := s.pos.z - alvo.zc
		var e := m.estado(alvo, s.pos.x)
		c.lado = _virar_para(Vector3(0.25 * m.lado, 0, 1).normalized())
		var tempo := d / maxf(m.cb - s.vel.z, 0.5)
		c.remar = 1.0 if tempo < 4.8 else 0.0
		if s.onda == alvo and s.vel_rel > 2.7 and s.normal.z > 0.14 and s.frente.z > 0.5:
			_t_pop += dt
			if _t_pop > 0.10:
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
	var quer := Vector3(l, 0, 0.0)
	match fase:
		"cavar":
			# desce a face e cava apontando para a parede
			quer = Vector3(l * 0.75, 0, 0.75) if h > 0.30 else Vector3(l * 0.95, 0, -0.25)
			if t_fase > 0.9 or h < 0.16:
				fase = "linha"; t_fase = 0.0
		"linha":
			var z := (0.45 - h) * 1.5
			quer = Vector3(l, 0, -z)
			c.peso = 0.9 if e.p > -0.5 or v < 6.0 else 0.35
			if e.p < -1.0 and v > 4.5:
				fase = "voltar"; t_fase = 0.0
			elif t_fase > 0.5 and v > 5.0 and ef.p < 0.2:
				if cav > 1.65 and e.p > -0.25 and rng.randf() < 0.55 + gosta("tubo") * 0.4:
					fase = "tubo"
				else:
					fase = "subir"
				t_fase = 0.0
			if ef.p > 0.55:           # seção fechando à frente: acelera por baixo
				quer = Vector3(l, 0, 0.35); c.peso = 1.0
		"subir":
			quer = Vector3(l * 0.45, 0, -0.9)
			c.peso = 0.2
			if h > 0.80 or t_fase > 1.0:
				fase = "bater"; t_fase = 0.0
				_querer["_ar"] = rng.randf() < gosta("aereo") * 0.45 and v > 6.0
				_querer["_giro"] = -l if rng.randf() < 0.75 else 0.0
				_querer["_giro_max"] = 3.3 if rng.randf() < 0.5 else 6.1
		"bater":
			if _querer.get("_ar", false) and t_fase < 0.35:
				quer = Vector3(l * 0.55, 0, -0.85); c.levantar = true; c.peso = 0.3
			else:
				quer = Vector3(l * 0.25, 0, 0.97)
				c.peso = -0.75 * (0.5 + gosta("forca") * 0.6)
				if s.frente.z > 0.62 or t_fase > 0.9:
					fase = "cavar"; t_fase = 0.25
		"voltar":
			# passou da parede: cutback até perto da espuma
			quer = Vector3(-l * 0.8, 0, 0.5)
			c.peso = -0.45
			if s.frente.x * l < -0.45 or t_fase > 1.4 or atras.p > 0.7:
				fase = "cavar"; t_fase = 0.3
		"tubo":
			c.tubo = true
			var z2 := (0.30 - h) * 1.4
			quer = Vector3(l, 0, -z2)
			# espera o lábio cobrir, foge antes de fechar
			if e.p < 0.05:
				c.peso = -0.5
			elif e.p > 0.62:
				c.peso = 1.0
			else:
				c.peso = 0.25
			if e.p < -0.6 or t_fase > 7.0:
				fase = "subir"; t_fase = 0.0
	quer = (quer - s.normal * quer.dot(s.normal)).normalized()
	c.lado = _virar_para(quer, 2.6)
