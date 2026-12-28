class_name MaoNaBola
extends RefCounted
## O encontro da mão com a bola no vôlei. Nos últimos centésimos antes do toque as mãos fecham no lugar exato da bola,
## ela encosta na pele (nem atravessa, nem sobra ar), fica nos dedos o tempo que o gesto pede e sai junto com o
## movimento. A jogada não muda: a conta da bola é a mesma, só a imagem e a pose se acertam uma com a outra.

const Bn := preload("res://scripts/athlete/bones.gd")
const R := 0.105
## Quanto a mão começa a buscar antes, quanto a bola fica nela depois, e meia espessura da parte que toca.
const TEMPO := {"set": [0.16, 0.105], "dig": [0.09, 0.05], "atk": [0.05, 0.030], "saque": [0.05, 0.030], "bloqueio": [0.14, 0.035]}

var v: Volley
var _off := Vector3.ZERO           # correção da bola no instante do toque
var _t := 9.0                      # segundos desde o último toque
var _dur := 0.03
var _novo := false
var _quem: Mover
var _kd := ""
var _com: Array[Mover] = []        # quem está com a mão guiada
var _maos_antes := Vector3.ZERO
var _segura := Vector3.ZERO        # deslocamento das mãos desde o toque
var braco := 0.0                   # para onde a alavanca leva a mão de quem está no ar (-1 a 1)
var sobe := 0.0


func _init(jogo: Volley) -> void:
	v = jogo


## Chamado pela partida no exato quadro do toque, antes de a bola trocar de rumo.
func tocou(m: Mover, kd: String) -> void:
	if not v.draw_anim:
		return
	_quem = m
	_kd = kd
	_t = 0.0
	_dur = float(TEMPO[kd][1])
	_onde_tocou = v.bp
	_onde = v.bp
	_off = correcao(m.a, v.bp, kd)
	_maos_antes = _meio(m.a)
	_novo = true


## Quem está no ar com a pessoa no comando: a alavanca leva a mão para o lado e para a frente.
func comando(dt: float, no_ar: bool) -> void:
	var k := 1.0 - exp(-dt * 11.0)
	braco = lerpf(braco, clampf(Ctl.dir.x if absf(Ctl.dir.x) > absf(v._aim().x) else v._aim().x, -1.0, 1.0) if no_ar else 0.0, k)
	sobe = lerpf(sobe, clampf(Ctl.dir.y, -1.0, 1.0) if no_ar else 0.0, k)


## Guia as mãos para a bola que está chegando. Roda depois do passo dos atletas.
func guia(dt: float) -> void:
	_t += dt
	for m in _com:
		if is_instance_valid(m.a):
			m.a.ik.erase("mao_e")
			m.a.ik.erase("mao_d")
	_com.clear()
	if not v.draw_anim or v.st != "jogo":
		return
	if not v.nx.is_empty():
		var kd := str(v.nx["kind"])
		var falta := float(v.nx.get("t", 9.0)) - v.tb
		if kd == "set" and not v.nx.has("salva") and falta < TEMPO["set"][0]:
			_levanta(v.M[v.nx["s"]][v.nx["i"]], v.nx["pos"], smoothstep(float(TEMPO["set"][0]), 0.03, falta))
		elif kd == "bloqueio" and falta < TEMPO["bloqueio"][0]:
			_bloqueia(v.nx["m"], v._bpos(float(v.nx["t"])), smoothstep(float(TEMPO["bloqueio"][0]), 0.02, falta))
	if _t < 0.10 and _quem != null:
		var w := 1.0 - smoothstep(0.02, 0.10, _t)
		if _kd == "set":
			# os braços terminam de esticar atrás da bola
			_levanta(_quem, _onde + Vector3.UP * (0.9 * _t), w)
		elif _kd == "bloqueio":
			_bloqueia(_quem, _onde, w)
	# as mãos do bloqueio de quem joga obedecem à alavanca enquanto ele está no ar
	for b: Dictionary in v.blk[0]:
		var m: Mover = b["m"]
		if m == v.my_blk and b["on"] and m.air() and not m in _com:
			var c := m.p + Vector3(braco * ALCANCE, m.y + m.a.height() * 1.255, -0.36 - 0.10 * maxf(0.0, sobe))
			# A alavanca acompanha a subida das mãos e cede ao pousar. A altura
			# parte do limite de air() e libera o controle antes do ápice.
			# Se há bola chegando, o ajuste de contato acima tem prioridade.
			var reach := smoothstep(0.02, 0.29, m.y)
			_bloqueia(m, c + Vector3(0, 0, -0.10), 0.85 * reach, true)


const ALCANCE := 0.34              # quanto as mãos do bloqueio chegam para o lado (m)
var _onde := Vector3.ZERO


## Dez dedos: as mãos abertas dos dois lados e por baixo da bola, polegares para trás.
func _levanta(m: Mover, c: Vector3, w: float) -> void:
	if w <= 0.01 or c.distance_to(m.p + Vector3.UP * (m.y + m.a.height())) > 1.0:
		return
	var inv := m.a.global_transform.affine_inverse()
	var q := inv * c
	for s in 2:
		var x := 1.0 if s == 0 else -1.0
		m.a.ik["mao_e" if s == 0 else "mao_d"] = {"pos": q + Vector3(x * 0.128, -0.118, -0.050), "w": w, "polo": Vector3(x, -0.45, -0.25),
			"dedos": Vector3(-x * 0.30, 0.85, 0.42), "palma": Vector3(-x * 0.78, 0.50, 0.38)}
	_com.append(m)


## Mãos do bloqueio fechadas uma na outra na altura e no lado por onde a bola passa.
func _bloqueia(m: Mover, c: Vector3, w: float, livre := false) -> void:
	if w <= 0.01:
		return
	if not livre:
		_onde = c
	var inv := m.a.global_transform.affine_inverse()
	var q := inv * c
	var ombro := m.a.height() * 0.82
	q.x = clampf(q.x, -0.62, 0.62)
	q.y = clampf(q.y, ombro + 0.25, m.a.height() * 1.30)
	for s in 2:
		var x := 1.0 if s == 0 else -1.0
		m.a.ik["mao_e" if s == 0 else "mao_d"] = {"pos": q + Vector3(x * 0.105, -0.075, -R - 0.030), "w": w, "polo": Vector3(x, -0.3, -0.4),
			"dedos": Vector3(x * 0.12, 0.95, 0.30), "palma": Vector3(0, -0.28, 1.0)}
	_com.append(m)


# ------------------------------------------------------------------ bola

## Depois de resolvida a pose, a bola encosta na pele e acompanha a mão até soltar.
func encosta() -> void:
	if not v.draw_anim or v.st == "desafio":
		return
	var o := Vector3.ZERO
	if _t < 0.15 and _quem != null and is_instance_valid(_quem.a):
		if _novo:
			# a pose deste quadro já é a do toque: a conta final sai dela
			_novo = false
			_off = correcao(_quem.a, v.bp, _kd)
			_maos_antes = _meio(_quem.a)
		if _kd == "set" and _t < _dur:
			# presa nos dedos: a bola sobe com as mãos e vai ganhando o voo
			_segura = _meio(_quem.a) - _maos_antes
			var u := smoothstep(0.0, _dur, _t)
			o = (_onde_tocou + _off + _segura - v.bp) * (1.0 - u) + _off * u
		else:
			o = _off
		o *= 1.0 - smoothstep(_dur, _dur + 0.09, _t)
	elif v.st == "jogo" and not v.nx.is_empty() and str(v.nx["kind"]) in ["set", "dig", "atk", "bloqueio"]:
		# chegando: a correção já entra aos poucos, para o toque não dar um pulo
		var kd := str(v.nx["kind"])
		var falta := float(v.nx.get("t", 9.0)) - v.tb
		if falta < 0.08 and falta > -0.02:
			var m: Mover = v.nx["m"] if kd == "bloqueio" else v.M[v.nx["s"]][v.nx["i"]]
			if kd != "dig" or not v.nx.get("dive", false):
				o = correcao(m.a, v._bpos(float(v.nx["t"])), kd).limit_length(0.10) * (1.0 - smoothstep(0.0, 0.08, falta))
	v.ball.position = v.bp + o.limit_length(0.30)


var _onde_tocou := Vector3.ZERO


## Quanto a bola precisa andar para a superfície dela encostar na parte do corpo que toca.
static func correcao(a: Athlete, c: Vector3, kd: String) -> Vector3:
	var melhor := INF
	var perto := Vector3.ZERO
	var folga := 0.0
	for s in 2:
		if kd in ["atk", "saque"] and s == 0:
			continue
		var punho := a.bone_pos(Bn.MAO_E if s == 0 else Bn.MAO_D)
		var palma := a.palm(s)
		var q := Geometry3D.get_closest_point_to_segment(c, punho, punho + (palma - punho) * 2.0)
		var f := q.distance_to(c) - 0.018
		if f < melhor:
			melhor = f
			perto = q
			folga = f - R
		if kd in ["dig", "bloqueio"]:
			q = Geometry3D.get_closest_point_to_segment(c, a.bone_pos(Bn.ANTEBRACO_E if s == 0 else Bn.ANTEBRACO_D), punho)
			f = q.distance_to(c) - 0.035
			if f < melhor:
				melhor = f
				perto = q
				folga = f - R
	if c.distance_to(perto) < 0.01:
		return Vector3.ZERO
	return (perto - c).normalized() * folga


static func _meio(a: Athlete) -> Vector3:
	return (a.palm(0) + a.palm(1)) * 0.5
