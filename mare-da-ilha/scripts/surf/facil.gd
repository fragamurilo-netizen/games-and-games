class_name Facil
extends RefCounted
## Controle fácil. O jogador diz o que quer (pegar a onda, subir, descer, manobra, tubo) e aqui isso
## vira remada, borda e peso, com as mesmas regras de física da IA e do modo simulação.
##
## Entrada (`ent`): v = direção na tela (x direita, y cima); acao/acao_ja = botão de manobra;
## tubo; girar; mira = para onde a câmera olha; lado_tela = direita da câmera.

const SEGURA := 0.26              # segurar o botão por mais que isto pede aéreo

var s: Surfista
var piloto := Piloto.new()        # rema, espera e fura onda por nós
var quer_onda := false            # apertou "pegar onda"
var fase := "linha"               # linha, subir, bater, ar, voltar
var t_fase := 0.0
var tempo := 0.3                 # 0..1 quão bem a última manobra foi pedida (vale na nota)
var forte := 1.0                  # manobra pedida no tempo certo sai mais forte
var perfeito := false             # ficou em pé na hora boa
var _seg := 0.0                   # há quanto tempo o botão está apertado
var _ped := 0.0                   # pedido de manobra ainda válido (s)
var _t_janela := 0.0
var _giro := 0.0
var _ativo := 9.0                 # tempo sem o jogador mexer em nada na onda


func ligar(sf: Surfista) -> void:
	s = sf
	s.facil = true
	piloto.ligar(sf, 5)
	s.evento.connect(_evento)


func _evento(n: String, _d: Dictionary) -> void:
	match n:
		"em_pe":
			fase = "linha"
			t_fase = 0.0
			_ped = 0.0
			quer_onda = false
		"caiu":
			piloto.alvo = null          # caiu antes de ficar em pé? O pedido continua valendo para a próxima
		"fim", "largou":
			quer_onda = false
			piloto.alvo = null


## Segundos até a onda escolhida ficar em pé; 99 se ainda não há onda.
func falta() -> float:
	if not quer_onda:
		return 99.0
	if piloto.alvo == null:
		return 98.0
	return s.mar.quando(piloto.alvo, s.pos.x, piloto.fase_entrada) - s.mar.t


func passo(dt: float, ent: Dictionary) -> void:
	var c := s.cmd
	var v: Vector2 = ent["v"]
	_seg = _seg + dt if ent["acao"] else 0.0
	_ped = 0.55 if ent["acao_ja"] else maxf(_ped - dt, 0.0)
	t_fase += dt
	c.levantar = false; c.tubo = false; c.furar = false; c.agarrar = false; c.sentar = false
	c.remar = 0.0; c.lado = 0.0; c.peso = 0.0; c.girar = 0.0
	match s.estado:
		Surfista.SENTADO, Surfista.REMANDO:
			_na_agua(dt, v, ent)
		Surfista.SURFANDO:
			_na_onda(dt, v, ent)
		Surfista.VOANDO:
			_no_ar(v, ent)


# ------------------------------------------------------------------ esperando e remando

func _na_agua(dt: float, v: Vector2, ent: Dictionary) -> void:
	var c := s.cmd
	perfeito = false
	if ent["acao_ja"] and not quer_onda:
		quer_onda = true
		piloto.alvo = null
		_ped = 0.0
		return
	# mexeu na direção com vontade: o jogador assume a remada, menos com a onda já chegando
	if quer_onda and v.length() > 0.6 and falta() > 4.0:
		quer_onda = false
	if quer_onda:
		piloto.passo(dt)
		c.levantar = false
		if s.pegou():
			# a janela abre: apertou, levantou. Se deixar passar, levanta sozinho
			_t_janela += dt
			if _ped > 0.0 or ent["acao_ja"]:
				perfeito = _t_janela < 0.45
				c.levantar = true
			elif _t_janela > 0.75 or s.est.p > 0.10:
				c.levantar = true
		else:
			_t_janela = 0.0
			if s.estado == Surfista.REMANDO and _fura_sozinho():
				piloto.alvo = null          # quebrou antes da hora: passa por baixo e espera a próxima
		return
	if _fura_sozinho():
		return
	if v.length() > 0.2:
		var fr: Vector3 = ent["mira"]
		var di: Vector3 = ent["lado_tela"]
		var w := Vector3(fr.x, 0, fr.z).normalized() * v.y + Vector3(di.x, 0, di.z).normalized() * v.x
		c.lado = piloto._virar_para(w.normalized())
		c.remar = v.length() if s.frente.dot(w.normalized()) > 0.1 else 0.3


## Passa por baixo do espumeiro sem precisar de botão.
func _fura_sozinho() -> bool:
	var m := s.mar
	for o in m.ondas:
		var d := s.pos.z - o.zc
		if d > 0.0 and d < 4.0 + m.cb * 0.35:
			var e := m.estado(o, s.pos.x)
			if e.p > (0.6 if o == piloto.alvo else 0.25) and e.H * e.A > 0.5:
				s.cmd.furar = true
				return true
	return false


# ------------------------------------------------------------------ na onda

func _vai_para(f: String) -> void:
	fase = f
	t_fase = 0.0


func _na_onda(dt: float, v: Vector2, ent: Dictionary) -> void:
	var c := s.cmd
	if s.onda == null or s.est == null:
		return
	var m := s.mar
	var l := float(m.lado)
	var e := s.est
	var h := s.altura_parede
	var vel := s.vel_rel
	var ef := m.estado(s.onda, s.pos.x + l * 7.0)
	var atras := m.estado(s.onda, s.pos.x - l * 4.0)
	# a parede fica de um lado da tela: virar para ela é subir
	var px := -(ent["lado_tela"] as Vector3).z
	var sobe := clampf(v.y + (v.x * signf(px) if absf(px) > 0.35 else 0.0), -1.0, 1.0)
	var quer := s.frente
	_ativo = 0.0 if ent["acao"] or ent["tubo"] or v.length() > 0.4 else _ativo + dt
	s.merito = lerpf(lerpf(0.24, 1.0, tempo), 0.24, smoothstep(1.2, 3.0, _ativo))
	if e.p > 0.75 and _ped > 0.0 and not s.no_tubo > 0.3:
		_ped = maxf(_ped, 0.3)              # atrás da onda: guarda o pedido até chegar na parede limpa
	elif _ped > 0.0 and fase in ["linha", "voltar"]:
		_ped = 0.0
		# o segredo da manobra: descer primeiro e pedir lá de baixo, com velocidade
		tempo = 0.65 * smoothstep(0.52, 0.24, h) + 0.35 * smoothstep(6.0, 10.0, vel)
		forte = 1.0 + 0.35 * tempo
		_vai_para("voltar" if v.y < -0.5 or e.p < -1.0 else "subir")
	match fase:
		"linha":
			var alt := 0.45 + 0.45 * sobe
			c.peso = 0.9 if vel < 7.5 or e.p > -0.4 else 0.45
			if ent["tubo"] or s.no_tubo > 0.3:
				c.tubo = true
				alt = 0.34 + 0.10 * sobe
				c.peso = -0.5 if e.p < 0.05 else (1.0 if e.p > 0.62 else 0.25)
			elif absf(sobe) < 0.3 and ef.p > 0.55:
				alt = 0.22; c.peso = 1.0        # seção fechando: passa por baixo
			elif e.p < -1.15 and vel > 4.0 and sobe > -0.6:
				_vai_para("voltar")             # passou da parede: volta para a força da onda
			quer = s.rumo_para(alt, 1.0, 5.5)
		"subir":
			quer = s.rumo_para(0.98, 1.0, 6.0)
			c.peso = 0.35
			if h > 0.74 or t_fase > 1.2:
				# continua segurando quando chega no lábio: decola
				if _seg > SEGURA and vel > 4.5:
					_giro = v.x if absf(v.x) > 0.3 else -l
					_vai_para("ar")
				else:
					_vai_para("bater")
		"ar":
			quer = s.rumo_para(1.2, 1.0, 7.5)
			c.levantar = true
			c.peso = 0.3
			if t_fase > 0.5:
				_vai_para("bater")
		"bater":
			quer = s.rumo_para(0.15, 0.25, 9.0)
			c.peso = -0.8 * minf(forte, 1.2)
			if h < 0.5 or t_fase > 0.8:
				_vai_para("linha")
		"voltar":
			quer = s.rumo_para(0.5, -1.0, 3.0)
			c.peso = -0.45
			if (s.frente.x * l < -0.45 and t_fase > 0.7) or t_fase > 1.6 or atras.p > 0.7:
				_vai_para("linha")
	c.lado = piloto._virar_para(quer, 2.6)


# ------------------------------------------------------------------ no ar

func _no_ar(v: Vector2, ent: Dictionary) -> void:
	var c := s.cmd
	c.agarrar = ent["tubo"] or s.t_ar > 0.18
	c.girar = float(ent["girar"])
	if absf(c.girar) < 0.1:
		c.girar = v.x if absf(v.x) > 0.3 else 0.0
	# segurando o botão a prancha gira sozinha; perto da água ela se alinha (Surfista._voar)
	if absf(c.girar) < 0.1 and ent["acao"]:
		c.girar = _giro
	fase = "linha"
