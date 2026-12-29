class_name SaqueVolei
extends RefCounted
## Entre um ponto e o saque seguinte, com alguém assistindo: a bola do ponto morre no chão e alguém a rola para fora, quem
## saca vai ao carrinho, pega outra, anda até o fundo, quica duas vezes e olha para a quadra. Ninguém atira a bola pelo ar.
## Um botão apressa. Com o robô vale o caminho curto de sempre.

const Bn := preload("res://scripts/athlete/bones.gd")

var v: Volley
var fase := ""                     # "", busca, leva, quica
var pressa := false
var _t := 0.0
var _k := 0.0
var _quiques := 0
var _virou := false
var _p0 := Vector3.ZERO
var _velha: MeshInstance3D         # a bola do ponto que acabou
var _vp := Vector3.ZERO
var _vv := Vector3.ZERO
var _vw := Vector3.ZERO
var _gari: Mover                   # quem tira a bola velha da quadra
var _chutou := false


func _init(jogo: Volley) -> void:
	v = jogo


static func vale() -> bool:
	return Reposicao.vale()


## Onde fica o carrinho de bolas do lado s.
func carrinho(s: int) -> Vector3:
	return v.W(s, Vector2(v.HW + (0.4 if v.beach else 0.6), v.HL + 2.4))


func monta(b: Build) -> void:
	for s in 2:
		var c := carrinho(s)
		PropsQuadra.ball_cart(b, Props.xf(c, 90.0 * s), Color("#f2d24a"), Color("#2a55c0"))


## Começa o caminho até o saque. Falso: a cobrança segue direto.
func comeca(m: Mover, primeiro: bool) -> bool:
	fase = ""
	pressa = false
	_virou = false
	_t = 0.0
	if not vale():
		return false
	if primeiro:
		fase = "quica"
		_quiques = 0
		return true
	_larga_velha()
	fase = "busca"
	v.bp = carrinho(v.server) + Vector3(0, 0.98, 0)
	return true


## A bola do ponto continua onde estava, com o movimento que tinha.
func _larga_velha() -> void:
	if _velha == null:
		_velha = v.ball.duplicate()
		v.add_child(_velha)
	_velha.visible = true
	_vp = v.bp
	_vv = v.pv
	_vw = v.bw
	_velha.transform = v.ball.transform
	_chutou = false
	_gari = null
	var d := INF
	for m: Mover in v.M[0] + v.M[1]:
		if m != v.M[v.server][v.srv] and m.dist(_vp) < d:
			d = m.dist(_vp)
			_gari = m


## A bola velha segue a física dela; o jogador mais perto a rola para fora quando ela sossega dentro da área de jogo.
func velha(dt: float) -> void:
	if _velha == null or not _velha.visible:
		return
	if v.st == "jogo" and (absf(_vp.x) > v.HW + 0.6 or absf(_vp.z) > v.HL + 0.6 or _t > 0.0 and v.rally > 1):
		_velha.visible = false
		return
	var q := [v.bp, v.pv, v.bw]
	v.bp = _vp
	v.pv = _vv
	v.bw = _vw
	v._loose_ball(dt)
	_vp = v.bp
	_vv = v.pv
	_vw = v.bw
	v.bp = q[0]
	v.pv = q[1]
	v.bw = q[2]
	_velha.position = _vp
	if _vw.length_squared() > 0.01:
		_velha.rotate(_vw.normalized(), minf(_vw.length(), 45.0) * dt)
	if _gari == null or _chutou or v.st != "saque":
		return
	var na_area := absf(_vp.x) < v.HW + 1.6 and absf(_vp.z) < v.HL + 2.6
	if not na_area:
		_gari = null
		return
	if _vv.length() < 3.0:
		var lado := signf(_vp.x) if absf(_vp.x) > 0.4 else 1.0
		var atras := _vp - Vector3(lado * 0.42, 0, 0)
		_gari.go(atras, clampf(1.4 + _gari.dist(atras) * 0.7, 1.6, 4.2))
		_gari.face = _vp
		if _gari.dist(atras) < 0.18:
			# rola com o pé para o lado de fora, sem levantar a bola
			_chutou = true
			_vv = Vector3(lado * 6.2, 0.3, signf(_vp.z) * 1.2)
			_vw = Vector3.UP.cross(_vv) / 0.11
			_gari.goal = v.W(int(_gari.data["s"]), v._home(int(_gari.data["s"]), int(_gari.data["i"])) if v.server != int(_gari.data["s"]) or v.beach else v._def(int(_gari.data["s"]), int(_gari.data["i"])))


## Leva a bola até a hora de lançar. Verdadeiro enquanto o saque ainda não pode começar.
func passo(m: Mover, dt: float) -> bool:
	if fase == "":
		return false
	_t += dt
	if not Ctl.bot_on and v.st_t > 0.15 and Ctl.hit("a"):
		pressa = true
	var lugar := v.W(v.server, Vector2(1.8, v.HL + (3.0 if not v.beach else 2.5)))
	match fase:
		"busca":
			var c := carrinho(v.server)
			var pe := c + v.W(v.server, Vector2(-0.62, 0.0))
			m.go(pe, 5.6 if pressa else clampf(1.5 + m.dist(pe) * 0.42, 1.6, 3.4))
			m.face = c
			v.bp = c + Vector3(0, 0.98, 0)
			if m.dist(pe) < 0.30 or _t > 9.0:
				fase = "leva"
				_t = 0.0
				_k = 0.0
				_p0 = v.bp
		"leva":
			_k = minf(1.0, _k + dt / 0.65)
			m.go(m.p if _k < 0.55 else lugar, 5.0 if pressa else 2.3)
			m.face = carrinho(v.server) if _k < 0.55 else lugar + v.W(v.server, Vector2(0, -6.0))
			var quer := _p0.lerp(_na_mao(m), smoothstep(0.35, 0.95, _k))
			v.bp = v.bp.move_toward(quer, (4.2 + m.v.length()) * dt)
			_segura(m, smoothstep(0.0, 0.35, _k), v.bp)
			if _k >= 1.0 and m.at_goal(0.30):
				fase = "quica"
				_t = 0.0
				_quiques = 0
		"quica":
			m.go(lugar, 2.0)
			m.face = m.p + v.W(v.server, Vector2(0, -6.0))
			var alto := _na_mao(m)
			var dur := 0.74
			var rumo := v.W(v.server, Vector2(0, -1.0))
			if not _virou and ((Basis(Vector3.UP, m.yaw) * Vector3.BACK).dot(rumo) < 0.99 or v.bp.distance_to(alto) > 0.05):
				# primeiro se vira para a quadra com a bola nas mãos
				v.bp = v.bp.move_toward(alto, 4.8 * dt)
				_segura(m, 1.0, v.bp)
				_t = 0.0
				return true
			_virou = true
			if pressa or _quiques >= 2:
				v.bp = v.bp.move_toward(alto, 4.5 * dt)
				_segura(m, 1.0, v.bp)
				if _t > 0.35 or pressa:
					fase = ""
					return false
				return true
			# solta com um empurrão, bate no piso e volta à palma: as duas metades têm o tempo da queda de verdade
			var u := _t / dur
			var chao := 0.107
			var h := alto.y - chao
			if v.beach:
				# na areia a bola não volta: gira nas mãos
				v.bp = v.bp.move_toward(alto, 4.5 * dt)
				_segura(m, 1.0, v.bp)
				if _t > 1.0:
					_quiques = 2
					_t = 0.0
				return true
			var a := 0.5 - absf(u - 0.5)
			var y := h * (1.0 - pow(clampf(a * 2.0, 0.0, 1.0), 1.55))
			var frente := v.W(v.server, Vector2(0, -0.10))
			v.bp = Vector3(alto.x, chao + y, alto.z) + frente * sin(PI * clampf(u, 0.0, 1.0))
			_segura(m, 1.0, Vector3(alto.x, maxf(v.bp.y, alto.y - 0.22), alto.z))
			if u >= 0.5 and u - dt / dur < 0.5:
				Sfx.play("quique", 0.45, 1.05)
			if u >= 1.0:
				_t = 0.0
				_quiques += 1
	return true


## Palma da mão esquerda à frente do corpo, com a bola em cima dela.
func _na_mao(m: Mover) -> Vector3:
	var k := m.a.hip_h / 0.95
	return m.p + Basis(Vector3.UP, m.yaw) * Vector3(0.06, 1.12 * k, 0.40 * k)


## As duas mãos na bola: a direita por cima, a esquerda por baixo.
func _segura(m: Mover, w: float, c: Vector3) -> void:
	if not v.draw_anim:
		return
	var q := m.a.global_transform.affine_inverse() * c
	m.a.ik["mao_e"] = {"pos": q + Vector3(0.050, -0.128, -0.075), "w": w, "polo": Vector3(0.8, -0.6, -0.5), "dedos": Vector3(-0.35, 0.10, 1), "palma": Vector3(-0.10, 1, 0.1)}
	m.a.ik["mao_d"] = {"pos": q + Vector3(-0.070, 0.122, -0.085), "w": w, "polo": Vector3(-0.9, 0.2, -0.5), "dedos": Vector3(0.30, -0.15, 1), "palma": Vector3(0.10, -1, 0.15)}


func solta_maos(m: Mover) -> void:
	m.a.ik.erase("mao_e")
	m.a.ik.erase("mao_d")
