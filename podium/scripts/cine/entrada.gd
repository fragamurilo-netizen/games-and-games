class_name Entrada
extends RefCounted
## Entrada em cena, entre a vista aérea e o retrato do atleta do jogador:
##   "fila"  esportes de time: os dois times caminham lado a lado, formam a fila de frente para a câmera principal e a
##           lente percorre os rostos do seu time, com a escalação ao lado;
##   "raias" provas em raias: a câmera corre pela frente dos finalistas, um nome de cada vez.
## Só move os corpos durante a apresentação e devolve cada um ao lugar em que a prova o deixou.

const TIMES := ["team", "basket", "volley", "rugby", "flag"]
const EM_RAIAS := ["race_track", "swim"]
const CHEGA := 3.3                 # segundos do plano de frente, com os dois times andando
const RIVAL := 1.72                # tempo do retrato da outra seleção
const FREIO := 0.54                # duração dos dois últimos apoios
const RECUO := 4.4                 # de onde a fila sai

var tipo := ""
var dur := 0.0
var foco := -1                     # quem está no centro do quadro (índice em gente)
var gente: Array[Athlete] = []     # quem a câmera percorre, na ordem
var _sp: Sport
var _g: Array = []                 # {a, xf, de, ate, yaw, lag, chegou}
var _frente := Vector3.RIGHT
var _lado := Vector3.BACK
var _centro := Vector3.ZERO
var _bola: Node3D
var _virou := false
var rival: Athlete
var rival_shot := false
var _net := false
var _pan := Vector3.ZERO
var _pan_started := false


## Prepara a cena. Falso quando a prova não tem uma entrada própria ou o jogador pediu menos movimento.
func begin(s: Sport) -> bool:
	_sp = s
	if Hud.calm:
		return false
	var sc := str(s.ev.get("script", ""))
	if sc in TIMES and s is Duel and str(s.ev.get("kit", "")) != "polo":
		return _fila(s as Duel, sc)
	if sc in EM_RAIAS:
		return _raias(s)
	return false


# ------------------------------------------------------------------ times

func _fila(d: Duel, sc: String) -> bool:
	if d.home.size() < 2 or d.away.size() < 2:
		return false
	tipo = "fila"
	var vao := 0.86
	var rede := sc == "volley"
	# No 3×3 a linha de saída fica em z=0, com a grade logo atrás.
	# A meia quadra e a grua compartilham o centro da área de jogo.
	var center := Vector3(0,0,-d.HL * 0.5) if d is Basket and d.half else Vector3.ZERO
	_net = rede
	_frente = Vector3.BACK if rede else Vector3.RIGHT
	_lado = Vector3.LEFT if rede else Vector3.BACK
	for lado in 2:
		var time: Array[Athlete] = []
		for a: Athlete in (d.home if lado == 0 else d.away):
			if is_instance_valid(a) and a.visible and str(a.info.get("tipo", "")) != "tecnico":
				time.append(a)           # o técnico fica no banco
		var n := time.size()
		if n < 2:
			return false
		for i in n:
			var a := time[i]
			var ate := Vector3.ZERO
			if rede:
				# no vôlei cada time se alinha na própria quadra, de frente para a câmera da linha de fundo
				ate = Vector3(((n - 1) * 0.5 - i) * vao, 0, 3.4 if lado == 0 else -3.0)
			else:
				# lado a lado no centro: o capitão perto do árbitro, os outros abrindo a fila
				ate = center + Vector3(0, 0, (1.15 + i * vao) * (-1.0 if lado == 0 else 1.0))
			_entra(a, ate, 0.05 + 0.16 * absf(sin(i * 2.3 + lado)))
		if lado == 0:
			gente.assign(time)
		else:
			rival = time[0]
			for candidate: Athlete in time:
				if is_same(candidate.info,d.foe_p()):
					rival = candidate
					break
	# árbitros no meio da fila
	var k := 0
	for a in d.ath:
		if not a in d.home and not a in d.away and is_instance_valid(a) and str(a.info.get("tipo", "")) != "tecnico" and k < 1 and not rede:
			_entra(a, center, 0.0)
			k += 1
	var b: Variant = d.get("ball")
	if b is Node3D and is_instance_valid(b):
		_bola = b
		_virou = _bola.visible
		_bola.visible = false
	_centro = Vector3(0, 0, 3.4) if rede else center
	# começa na ponta de fora e termina no capitão
	gente.reverse()
	dur = CHEGA + RIVAL + clampf(gente.size() * 0.40, 2.2, 3.7)
	return true


func _entra(a: Athlete, ate: Vector3, lag: float) -> void:
	if not is_instance_valid(a) or not a.visible:
		return
	var y := a.position.y
	ate.y = y
	# No vôlei as duas fileiras chegam pelas laterais, cada uma na
	# própria meia quadra. Antes a primeira fileira atravessava a rede.
	var offset := -_frente*RECUO if not _net else Vector3(signf(ate.z)*3.85,0,-1.72)
	var heading := atan2(-offset.x,-offset.z)
	# Os companheiros dividem a trajetória, sem marchar no mesmo pé.
	# A fase é fixa por atleta e não altera os sorteios da partida.
	var phase := fposmod(_g.size()*0.382+posmod(int(a.info.semente),101)*0.0017,1.0)
	_g.append({"a":a,"xf":a.transform,"de":ate+offset,"ate":ate,"yaw":heading,
		"stride":offset.length(),"lag":lag,"chegou":false,"phase":phase,"started":false,
		"look":a.look,"ik":a.ik.duplicate(true)})
	a.emote_stop()
	a.ik.clear()
	a.look = null
	a.position = ate+offset
	a.rotation = Vector3(0,heading,0)


# ------------------------------------------------------------------ raias

func _raias(s: Sport) -> bool:
	if s.ath.size() != s.people.size() or s.ath.size() < 4:
		return false
	var v: Array[Athlete] = []
	for a in s.ath:
		if is_instance_valid(a) and a.is_visible_in_tree() and a.is_inside_tree():
			v.append(a)
	if v.size() < 4:
		return false
	var f := v[0].global_basis.z
	_frente = Vector3(f.x, 0, f.z).normalized()
	_lado = Vector3.UP.cross(_frente).normalized()
	var o := v[0].global_position
	for a in v:
		# só vale quando estão mesmo lado a lado: nas largadas escalonadas a câmera atravessaria alguém
		if absf((a.global_position - o).dot(_frente)) > 0.9:
			return false
	v.sort_custom(func(a: Athlete, b: Athlete) -> bool: return a.global_position.dot(_lado) < b.global_position.dot(_lado))
	tipo = "raias"
	gente = v
	dur = clampf(v.size() * 0.74, 3.6, 6.0)
	return true


# ------------------------------------------------------------------ andamento

func step(t: float, dt: float) -> void:
	if tipo != "fila":
		return
	for e: Dictionary in _g:
		var a: Athlete = e["a"]
		if not is_instance_valid(a):
			continue
		if t<float(e.lag):
			continue
		if not e.started:
			e.started = true
			a.play("andar",{"blend":0.17,"from":float(e.phase)*Clips.length("andar")})
		var u := t-float(e.lag)
		var span := CHEGA-0.21
		var brake := clampf((u-span+FREIO)/FREIO,0,1)
		# Integral da velocidade decrescente. A cadência e a posição da
		# raiz usam a mesma curva até o último apoio.
		var speed := float(e.stride)/(span-FREIO*0.5)
		var progress := (minf(span,u)-0.5*FREIO*brake*brake)/(span-FREIO*0.5)
		a.position = (e.de as Vector3).lerp(e.ate,progress)
		a.rotation.y = lerp_angle(e.yaw,atan2(_frente.x,_frente.z),smoothstep(0.66,1.0,progress))
		if u<span:
			a.run_at(speed*(1.0-brake))
		elif not e["chegou"]:
			e["chegou"] = true
			a.play("parado", {"blend": 0.34})
			_pose(a)
	if dt < 0.0:
		return


## Na fila cada um espera o hino do seu jeito: parado, mão no peito, olhos fechados, soltando os ombros.
func _pose(a: Athlete) -> void:
	var tr := str(a.info.get("traco", "calmo"))
	a.face.mood = {"calmo": "sereno", "explosivo": "garra", "showman": "feliz", "brincalhao": "feliz", "emotivo": "emocionado"}.get(tr, "concentrado")
	a.face.mood_k = 0.55
	match tr:
		"emotivo": a.emote_seq([["torcida", 1.05, 0.96], ["ceu", 2.2, 0.55], ["", 3.0]])
		"explosivo": a.emote_seq([["soltar", 1.6, 0.8], ["", 4.0]])
		"focado": a.emote_seq([["foco", 6.0, 0.9]])
		"showman": a.emote_seq([["", 1.0], ["aceno", 2.4, 0.9], ["", 3.0]])
		"brincalhao": a.emote_seq([["", 0.8], ["aplauso", 1.6, 0.7], ["", 3.0]])
		_: a.emote("")


## Enquadra o instante t (0 a dur). Os nomes acompanham `foco`.
func camera(cam: TvCam, t: float, dt: float) -> void:
	if tipo == "fila":
		_cam_fila(cam, t, dt)
	else:
		_percorre(cam, t / dur, dt, 3.0, 0.66)


func _cam_fila(cam: TvCam, t: float, dt: float) -> void:
	var chega := CHEGA
	rival_shot = false
	if t < chega:
		# de frente e baixo: a fila inteira vem na direção da lente
		foco = -1
		var u := smoothstep(0.0, 1.0, t / chega)
		var alvo := _centro - _frente * lerpf(3.4, 0.0, u) + Vector3.UP * lerpf(1.25, 1.12, u)
		var p := _centro + _frente * lerpf(5.6, 6.6, u) + _lado * lerpf(4.2, -1.4, u) + Vector3.UP * lerpf(0.75, 1.5, u)
		if _net:
			alvo = _centro + Vector3(3.85*(1.0-u),1.05,-1.72*(1.0-u))
			p = alvo + _frente*lerpf(8.1,6.1,u)+_lado*lerpf(2.4,-0.7,u)+Vector3.UP*lerpf(1.1,0.22,u)
		else:
			# Em campos grandes recua para caberem as duas seleções.
			var width := 1.65+(gente.size()-1)*0.86
			var viewport := cam.get_viewport().get_visible_rect().size
			var aspect := viewport.x/maxf(1.0,viewport.y)
			var safe := width*1.15/(tan(deg_to_rad(20.5))*aspect)
			p += _frente*maxf(0.0,safe-(p-alvo).dot(_frente))
		cam.foco = p.distance_to(alvo)
		cam.abertura = 0.8
		cam.mao = 0.85
		cam.place(p, alvo, 41.0, dt)
		return
	if t<chega+RIVAL and is_instance_valid(rival):
		rival_shot = true
		foco = -1
		var u := smoothstep(chega,chega+RIVAL,t)
		var head := _rosto(rival)
		var aim := head-Vector3.UP*0.18+_lado*0.15
		var eye := aim+_frente*lerpf(2.40,2.09,u)+_lado*lerpf(-0.74,-0.32,u)+Vector3.UP*0.08
		cam.foco = eye.distance_to(head)
		cam.abertura = 1.20
		cam.mao = 0.46
		cam.place(eye,aim,29.0,dt)
		return
	_percorre(cam, (t-chega-RIVAL)/(dur-chega-RIVAL), dt, 2.5, 0.60)


## A lente corre de um rosto ao outro a uma distância fixa, com as pontas suaves.
func _percorre(cam: TvCam, u: float, dt: float, dist: float, quadro: float) -> void:
	var n := gente.size()
	var x := smoothstep(-0.10, 1.06, clampf(u, 0, 1)) * (n - 1)
	x = clampf(x, 0.0, n - 1.001)
	var i := int(x)
	foco = clampi(roundi(x), 0, n - 1)
	var p0 := _rosto(gente[i])
	var p1 := _rosto(gente[mini(i + 1, n - 1)])
	var alvo := p0.lerp(p1, x-i)-Vector3.UP*0.16
	# A grua não copia cada oscilação vertical da cabeça. Mantém espaço
	# para a escalação à esquerda e passa pelos olhos na altura média.
	if _pan_started:
		alvo.y = lerpf(_pan.y,alvo.y,1.0-exp(-dt*9.0))
	if tipo=="fila":
		alvo += _lado*0.22
	_pan = alvo
	_pan_started = true
	var p := alvo + _frente * dist - _lado * dist * 0.34 + Vector3.UP * 0.05
	cam.foco = p.distance_to(alvo)
	cam.abertura = 1.5
	cam.mao = 0.7
	cam.place(p, alvo, clampf(rad_to_deg(2.0 * atan(quadro / p.distance_to(alvo))), 12.0, 40.0), dt)


func _rosto(a: Athlete) -> Vector3:
	return (a.bone_pos(Athlete.Bn.OLHO_E) + a.bone_pos(Athlete.Bn.OLHO_D)) * 0.5


## Nome na tarja: quem está em quadro agora.
func atual() -> Dictionary:
	return gente[foco].info if foco >= 0 and foco < gente.size() and is_instance_valid(gente[foco]) else {}


## Devolve todos ao lugar de antes. Vale também quando a abertura é pulada no meio.
func end() -> void:
	for e: Dictionary in _g:
		var a: Athlete = e["a"]
		if is_instance_valid(a):
			a.transform = e["xf"]
			a.look = e.look
			a.ik = e.ik
			a.emote_stop()
			a.play("parado", {"blend": 0.0})
	_g.clear()
	if is_instance_valid(_bola):
		_bola.visible = _virou
	_bola = null
	gente.clear()
	_pan_started = false
	rival_shot = false
	rival = null
	foco = -1
	tipo = ""
