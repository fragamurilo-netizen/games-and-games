class_name Corte
extends RefCounted
## Planos fechados nas paradas dos esportes de time: quem errou o chute, quem sofreu ou fez a falta, o goleiro depois da
## defesa, o técnico na área dele. É a transmissão mostrando gente enquanto a bola não volta, e acaba antes de o jogo recomeçar.
##
## Só muda a câmera e o rosto. Nada aqui entra na conta da partida, e a escolha usa sorteio próprio.

const Bn = preload("res://scripts/athlete/bones.gd")
const FOLGA := 11.0                # segundos de jogo entre dois planos fechados
const ANGULOS := [0.42, -0.42, 0.80, -0.80, 0.12, 1.20, -1.20]

var quem: Mover
var tecnico: Athlete
var rotulo := ""
var t := -1.0                      # tempo no ar; negativo: nada no ar
var dur := 0.0
var falta: Array = []              # [quem fez, quem sofreu] da última falta
var _card := {}
var _parada := {}                  # a cobrança já examinada
var _marca := 0.0                  # quando entra
var _ultimo := -99.0
var _ang := 0.0
var _dist := 5.0
var _rel := 0.0
var _estado := ""
var _mira := Vector3.ZERO
var _alt := 0.1
var _rg := RandomNumberGenerator.new()


func no_ar() -> bool:
	return t >= 0.0


## Enquanto devolve true, a câmera do jogo não mexe na lente.
func step(s: TeamSport) -> bool:
	var dt := clampf(s.t - _rel, 0.0, 0.05)
	_rel = s.t
	var pode := _pode(s) and (s.st == "parada" or no_ar() and s.st == _estado)
	if not pode:
		if no_ar():
			_sai(s)
		return false
	if not no_ar():
		if not s.kick.has("m") or not s.kick.has("s"):
			return false
		if not is_same(s.kick, _parada):
			_parada = s.kick
			_escolhe(s)
		if (quem == null and tecnico == null) or s.st_t < _marca or s.st_t > _marca + 0.4:
			return false
		# com o cobrador já em cima da bola não dá tempo
		var tk: Mover = s.kick["m"]
		if _card.is_empty() and s.kick.has("pos") and str(s.kick["tipo"]) in ["tiro", "lateral"] and tk.dist(s.kick["pos"]) < 5.0:
			quem = null
			tecnico = null
			return false
		_entra(s)
	t += dt
	if t >= dur or quem != null and quem.data.has("fora"):
		_sai(s)
		return false
	_quadro(s, 1.0 - exp(-9.0 * dt))
	return true


func _pode(s: TeamSport) -> bool:
	return s.draw_anim and s.phase == "play" and s.live and TvCam.mode == 0 and bool(Save.opt("cortes")) and not TvCam.track_ball and not Hud.calm and not s.cam.subjective


## O letreiro do plano substitui o aviso central durante a advertência.
func covers_booking(s: TeamSport) -> bool:
	return is_instance_valid(s.official) and not no_ar() and _pode(s)


## Plano pedido pela modalidade (o cobrador do lance livre, por exemplo).
func mostra(s: TeamSport, m: Mover, motivo: String, d: float) -> void:
	if not _pode(s) or no_ar():
		return
	quem = m
	_card.clear()
	tecnico = null
	rotulo = motivo
	dur = d
	_entra(s)


func _escolhe(s: TeamSport) -> void:
	quem = null
	_card.clear()
	tecnico = null
	rotulo = ""
	var tipo := str(s.kick.get("tipo", ""))
	var lado := int(s.kick["s"])
	_marca = 1.40 if s.kick.has("espera") else 0.75
	dur = 1.55
	if not s.booking.is_empty() and s.t - float(s.booking.at) < 0.55 and is_instance_valid(s.official):
		# O plano mostra o juiz com o cartão erguido. O letreiro identifica
		# quem cometeu a infração, inclusive após uma vantagem.
		_card = s.booking.duplicate()
		tecnico = s.official
		rotulo = "SEGUNDO AMARELO" if _card.red else "CARTÃO AMARELO"
		_marca = 0.24
		dur = 1.38
	elif tipo == "penalti" and s.kind == "futebol":
		quem = s.kick.m
		rotulo = "VAI BATER O PÊNALTI"
		_marca = 0.58
		dur = 1.55
	elif tipo in ["falta", "penalti"] and falta.size() == 2:
		var autor: Mover = falta[0]
		_marca = 0.95
		if autor.data.has("fora"):
			return
		if tipo == "penalti":
			quem = autor
			rotulo = "FEZ A FALTA"
		elif s.t - _ultimo > FOLGA:
			var vitima := _rg.randf() < 0.55
			quem = falta[1] if vitima else autor
			rotulo = "SOFREU A FALTA" if vitima else "FEZ A FALTA"
	elif s.t - _ultimo < FOLGA:
		return
	elif tipo == "tiro" and s.last != null and int(s.last.data["s"]) != lado and not s.last.data["gk"]:
		quem = s.last
		rotulo = "FINALIZOU PARA FORA"
	elif tipo == "escanteio" and s.last != null and s.last.data["gk"]:
		quem = s.last
		rotulo = "FEZ A DEFESA"
	elif tipo == "escanteio" and s.kind == "futebol":
		quem = s.kick.m
		rotulo = "VAI COBRAR O ESCANTEIO"
		dur = 1.15
	elif tipo == "lateral" and _rg.randf() < 0.35:
		for g: Dictionary in s.staff:
			if int(g["s"]) == (0 if _rg.randf() < 0.6 else 1):
				tecnico = g["a"]
				rotulo = "TÉCNICO"
		dur = 1.35
	falta = []


func _entra(s: TeamSport) -> void:
	t = 0.0
	_estado = s.st
	_ultimo = s.t
	var a := quem.a if quem != null else tecnico
	if quem != null and a.can_react() and not a.reacting():
		match rotulo:
			"FINALIZOU PARA FORA":
				a.emote_seq([[["lamento", "cabeca", "quadril"][_rg.randi() % 3], dur + 0.5]])
				a.feel("frustrado", 0.9, dur + 1.0)
			"FEZ A DEFESA":
				a.emote_seq([[["punho", "aplauso"][_rg.randi() % 2], dur + 0.4]])
				a.feel("feliz", 0.6, dur + 0.6)
			"CARTÃO AMARELO", "FEZ A FALTA":
				a.emote_seq([[["reclama", "cabeca"][_rg.randi() % 2], dur + 0.4]])
				a.feel("frustrado", 0.8, dur + 0.8)
	_dist = 5.4 if quem != null else 6.2
	# lado em que ninguém passa na frente da lente
	var f := _rosto(a)
	var menor := INF
	for g: float in ANGULOS:
		var p := _lente(a, f, g)
		var custo := absf(g) * 0.3
		for m: Mover in s.all:
			if quem == m:
				continue
			var v := f - p
			var u := clampf((m.p - p).dot(v) / v.length_squared(), 0.0, 1.0)
			var d := Vector2(m.p.x - p.x - v.x * u, m.p.z - p.z - v.z * u).length()
			custo += maxf(0.0, 1.1 - d) * 3.0
		# fora da área de jogo há bancos e placas
		custo += maxf(0.0, absf(p.x) - s.HW - 1.0) + maxf(0.0, absf(p.z) - s.HL - 1.0)
		if custo < menor:
			menor = custo
			_ang = g
	s.cam.fechado = true
	_quadro(s, 1.0)


func _sai(s: TeamSport) -> void:
	t = -1.0
	quem = null
	tecnico = null
	s.cam.fechado = false
	s.cam.foco = -1.0
	s.cam.abertura = 1.0
	s.cam.cut(s.cam.pos, s.cam.at, s.cam.zoom)


## Quem está no chão depois da falta aparece no chão: a mira é a cabeça de verdade, puxada para o tronco.
func _rosto(a: Athlete) -> Vector3:
	return a.bone_pos(Bn.OLHO_E).lerp(a.bone_pos(Bn.PEITO), 0.22)


func _lente(a: Athlete, f: Vector3, g: float) -> Vector3:
	var w := a.global_rotation.y + g
	return Vector3(f.x + sin(w) * _dist, maxf(f.y - 0.06, a.global_position.y + 0.55), f.z + cos(w) * _dist)


func _quadro(s: TeamSport, k: float) -> void:
	var a := quem.a if quem != null else tecnico
	_mira = _mira.lerp(_rosto(a), k if _card.is_empty() else minf(k * 2.0, 1.0))
	var f := _mira
	if not _card.is_empty():
		f += Vector3.UP * 0.31
		if _card.red and s.t - float(_card.at) >= 0.72:
			rotulo = "CARTÃO VERMELHO"
	var g := _ang + (t / maxf(dur, 0.1) - 0.5) * 0.10
	var p := _lente(a, f, g)
	# da cintura para cima, com folga sobre a cabeça
	var z := rad_to_deg(2.0 * atan((0.62 if _card.is_empty() else 0.80) / _dist))
	s.cam.foco = p.distance_to(f)
	s.cam.abertura = 1.35
	var alvo := f - Vector3(0, a.height() * 0.08, 0)
	if k >= 1.0:
		s.cam.cut(p, alvo, z)
	else:
		s.cam.to(p, alvo, z, 5.0 if _card.is_empty() else 13.0)


## Nome embaixo da imagem, com o motivo do plano.
func hud(s: TeamSport, h: Hud) -> void:
	var u := smoothstep(0.08, 0.30, t) * smoothstep(0.0, 0.18, dur - t)
	if u <= 0.01:
		return
	var a := quem.a if quem != null else tecnico
	var lado := int(quem.data["s"]) if quem != null else (0 if s.staff.any(func(g: Dictionary) -> bool: return g["a"] == a and int(g["s"]) == 0) else 1)
	var i: Dictionary = s._ficha_de(quem) if quem != null else a.info
	if not _card.is_empty():
		i = _card.info
		lado = int(_card.player.data.s)
	var nome := str(i.get("sobrenome", "")).to_upper()
	if quem != null and str(i.get("num", "")) != "":
		nome = "%s  %s" % [str(i["num"]), nome]
	var pais := str((s.P() if lado == 0 else s.foe_p())["pais"])
	if nome.strip_edges() == "":
		nome = str((s.P() if lado == 0 else s.foe_p()).get("nome", pais)).to_upper()
	var reason := rotulo
	var ink := Hud.CHALK
	if not _card.is_empty():
		if s.kick.get("tipo") == "penalti":
			reason = "PÊNALTI · " + reason
		ink = Hud.CORAL if rotulo == "CARTÃO VERMELHO" else Hud.GOLD
	var w := maxf(h.text_w(nome, 36, "destaque"), h.text_w(reason, 20, "texto_forte")) + 118.0
	var o := Vector2(64.0 - (1.0 - u) * 50.0, h.H - 188.0)
	h.al = u
	h.slab(Rect2(o, Vector2(w, 84)), Color(Hud.NAVY, 0.93), 16)
	h.draw_rect(Rect2(o, Vector2(6, 84)), Color(Hud.GOLD if lado == 0 else Hud.TEAL, u))
	h.flag(pais, Rect2(o + Vector2(24, 24), Vector2(50, 36)))
	h.text(o + Vector2(92, 32), nome, 36, Hud.WHITE, "destaque", -1)
	h.text(o + Vector2(92, 64), reason, 20, ink, "texto_forte", -1)
	h.al = 1.0
