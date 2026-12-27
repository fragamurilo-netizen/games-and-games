class_name Reposicao
extends RefCounted
## A bola parada com as mesmas etapas de um jogo na televisão: a bola que saiu morre lá fora, alguém pega outra num dos
## cones em volta do campo, leva na mão até a marca, põe no chão, toma distância e só então o juiz apita. Os outros
## voltam ao lugar no trote. Quem joga pode apressar tudo com um botão. Só a imagem e o tempo de espera mudam: com o
## robô ou sem desenho a cobrança segue o caminho curto de sempre.

static var force := false          # testes: liga mesmo com o robô jogando

## Agacha com a bola, encosta no chão, ajeita e levanta.
const POE := [
	[0.0, {"hip": Vector3(0, 0.88, 0), "spine": Vector3(8, 0, 0), "head": Vector3(6, 0, 0), "hl": Vector3(0.12, 1.02, 0.34), "hr": Vector3(-0.12, 1.02, 0.34), "hlp": Vector3(0.7, -0.4, -0.6), "hrp": Vector3(-0.7, -0.4, -0.6), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, -0.14), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.52, {"hip": Vector3(0, 0.55, -0.10), "spine": Vector3(44, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.115, 0.17, 0.46), "hr": Vector3(-0.115, 0.17, 0.46), "hlp": Vector3(0.8, 0.2, -0.5), "hrp": Vector3(-0.8, 0.2, -0.5), "fl": Vector3(0.17, 0.085, 0.14), "fr": Vector3(-0.17, 0.12, -0.22), "flf": Vector3(0.25, 0, 1), "frf": Vector3(-0.25, -0.5, 1)}],
	[0.86, {"hip": Vector3(0, 0.56, -0.10), "spine": Vector3(43, 5, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.12, 0.20, 0.46), "hr": Vector3(-0.115, 0.22, 0.45), "hlp": Vector3(0.8, 0.2, -0.5), "hrp": Vector3(-0.8, 0.2, -0.5), "fl": Vector3(0.17, 0.085, 0.14), "fr": Vector3(-0.17, 0.12, -0.22), "flf": Vector3(0.25, 0, 1), "frf": Vector3(-0.25, -0.5, 1)}],
	[1.34, {"hip": Vector3(0, 0.88, 0), "spine": Vector3(5, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.30, 0.94, 0.14), "hr": Vector3(-0.30, 0.94, 0.14), "fl": Vector3(0.13, 0.085, 0.10), "fr": Vector3(-0.14, 0.085, -0.12), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.15, 0, 1)}],
]
const TOCA := 0.52                 # quando a bola encosta no chão
const SOLTA := 0.86                # quando as mãos saem dela
const LONGE := 16.0                # mais do que isto a transmissão encurta com um plano do cobrador
const ALCANCE := 0.46              # do corpo até a bola na hora de pôr no chão

var s: TeamSport
var fase := ""                     # "", busca, leva, poe
var quem: Mover
var livre := 0.0                   # segundos desde que a bola ficou pronta
var pressa := false
var _marca := Vector3.ZERO         # onde a bola tem de ficar
var _pega := Vector3.ZERO          # onde ela espera
var _mao := false                  # chega à marca ainda nas mãos (lateral cobrado com as mãos)
var _t := 0.0
var _k := 0.0                      # quanto a bola já está encaixada no braço
var _cones: Array = []             # {no, pos, volta}
var _longe := 0                    # 1: quem cobra vem de longe; 2: a câmera está no rosto dele e o percurso fica fora da tela


func _init(jogo: TeamSport) -> void:
	s = jogo


## Vale a versão completa? Só com alguém assistindo.
static func vale() -> bool:
	return Sport.draw_anim and (force or not Ctl.bot_on)


# ------------------------------------------------------------------ bolas em volta do campo

## Bolas de reserva em cones baixos, como nos torneios grandes: seis de cada lado e duas atrás de cada gol.
func cones() -> void:
	if s.kind != "futebol" or not Sport.draw_anim:
		return
	var campo := s.pitch == "campo"
	var x := s.HW + (2.3 if campo else 1.15)
	var lugares: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		for f: float in ([-0.94, -0.56, -0.2, 0.2, 0.56, 0.94] if campo else [-0.86, 0.0, 0.86]):
			lugares.append(Vector3(sx * x, 0, f * s.HL))
		for sz: float in [-1.0, 1.0]:
			lugares.append(Vector3(sx * (float(s.C["gw"]) + (2.6 if campo else 1.2)), 0, sz * (s.HL + (1.5 if campo else 0.9))))
	var b := Build.new()
	b.color(Color("#ff7a1a"), 0.7)
	b.tube([Vector3(0, 0.0, 0), Vector3(0, 0.012, 0)], 0.105, 14)
	b.tube([Vector3(0, 0.0, 0), Vector3(0, 0.075, 0)], 0.062, 14)
	var malha := b.node()
	for q in lugares:
		var no := Node3D.new()
		no.position = q
		var c := malha.duplicate()
		no.add_child(c)
		var bola := s.ball.duplicate()
		bola.position = Vector3(0, 0.075 + float(s.C["R"]) * 0.82, 0)
		no.add_child(bola)
		s.add_child(no)
		_cones.append({"no": no, "bola": bola, "pos": q + bola.position, "volta": -1.0})
	malha.free()


func _perto(p: Vector3) -> int:
	var melhor := -1
	var d := INF
	for i in _cones.size():
		var q: float = (_cones[i]["pos"] as Vector3).distance_to(p)
		if _cones[i]["volta"] < 0.0 and q < d:
			d = q
			melhor = i
	return melhor


# ------------------------------------------------------------------ começo de cada parada

## A bola saiu (ou morreu longe): quem cobra vai buscar outra no cone mais perto. Falso: não há o que buscar.
func comeca(tipo: String, tk: Mover, marca: Vector3, onde: Vector3, saiu: bool) -> bool:
	fase = ""
	livre = 0.0
	pressa = false
	_t = 0.0
	_k = 0.0
	if s.kind != "futebol" or not vale():
		return false
	_marca = Vector3(marca.x, 0, marca.z)
	_mao = tipo == "lateral" and s.pitch != "futsal" or tipo == "tiro" and s.pitch != "campo"
	if saiu:
		var i := _perto(marca if tipo != "tiro" else tk.p)
		if i < 0:
			return false
		_pega = _cones[i]["pos"]
		(_cones[i]["bola"] as Node3D).visible = false
		_cones[i]["volta"] = 14.0
	else:
		if onde.distance_to(_marca) < 0.9 and onde.y < 0.4 or onde.distance_to(_marca) > 14.0:
			return false               # já está no lugar, ou longe demais: ela volta rolando
		_pega = Vector3(onde.x, float(s.C["R"]), onde.z)
	quem = tk
	fase = "busca"
	_longe = 1 if tk.dist(_pega) > LONGE else 0
	s.bp = _pega
	return true


## Saída do meio: o cobrador chega com a bola debaixo do braço.
func do_meio(tk: Mover, marca: Vector3) -> void:
	fase = "leva"
	livre = 0.0
	pressa = false
	_t = 0.0
	_k = 1.0
	_mao = false
	quem = tk
	_marca = Vector3(marca.x, 0, marca.z)
	s.bp = _no_braco()


func leva() -> bool:
	return fase != ""


## Onde quem cobra tem de estar; p é o lugar de sempre.
func posto(p: Vector3) -> Vector3:
	return p


## Para onde ele olha enquanto espera (INF: para o campo).
func olha() -> Vector3:
	return Vector3.INF


## Ritmo de quem volta ao lugar com o jogo parado: trote se está longe, passo se está perto.
func ritmo(d: float) -> float:
	return clampf(1.0 + d * 0.30, 1.35, float(s.C["run"]) * (0.92 if pressa else 0.70))


# ------------------------------------------------------------------ andamento

func relogio(dt: float) -> void:
	if fase == "":
		livre += dt
	for c: Dictionary in _cones:
		if c["volta"] >= 0.0:
			c["volta"] -= dt
			if c["volta"] < 0.0:
				(c["bola"] as Node3D).visible = true


## Avança a bola nas mãos. Verdadeiro enquanto ela ainda não está pronta para a cobrança.
func passo(dt: float) -> bool:
	if fase == "":
		return false
	_t += dt
	var antes := s.bp
	var m := quem
	if m == null or m.data.has("fora"):
		_larga()
		return false
	match fase:
		"busca":
			var de := (m.p - _pega).slide(Vector3.UP)
			var pe := _pega + (de.normalized() if de.length() > 0.05 else Vector3.BACK) * 0.40
			m.go(pe, clampf(1.6 + m.dist(pe) * 0.45, 1.8, float(s.C["run"]) * (1.0 if pressa else 0.82)))
			m.face = _pega
			s.bp = _pega
			if _longe == 1 and _t > 1.1:
				_longe = 2
				s.corte.mostra(s, m, "NA COBRANÇA", 1.9)
			elif _longe == 2 and not s.corte.no_ar():
				_longe = 0
				if m.dist(pe) > LONGE * 0.7:
					m.p = pe + (m.p - pe).normalized() * LONGE * 0.6
					s.cam.cut(s.cam.pos, s.cam.at, s.cam.zoom)
			if m.dist(pe) < 0.22 or _t > 9.0 and m.dist(pe) < 0.8:
				fase = "leva"
				_t = 0.0
				if _pega.y < 0.3:
					m.act(POE.slice(1), 0.52, 1.2)
		"leva":
			var alvo := _marca
			if not _mao:
				var vem := (m.p - _marca).slide(Vector3.UP)
				alvo = _marca + (vem.normalized() if vem.length() > 0.05 else Vector3.BACK) * ALCANCE
			var livre_para_andar := not m.busy()
			m.go(alvo if livre_para_andar else m.p, clampf(1.3 + m.dist(alvo) * 0.45, 1.5, float(s.C["run"]) * (0.95 if pressa else 0.72)))
			m.face = _marca
			# do chão para as mãos e das mãos para debaixo do braço
			_k = move_toward(_k, 1.0, dt / 0.55)
			var para := _no_braco()
			var u := smoothstep(0.0, 1.0, _k)
			s.bp = s.bp.lerp(para, 1.0 if u >= 1.0 else 1.0 - exp(-dt * lerpf(5.0, 26.0, u)))
			if livre_para_andar and m.dist(alvo) < (0.30 if _mao else 0.14):
				_solta_braco(m)
				if _mao:
					fase = ""
					return false
				fase = "poe"
				_t = 0.0
				m.v = Vector3.ZERO
				m.act(POE)
		"poe":
			m.go(m.p)
			m.face = _marca
			var chao := Vector3(_marca.x, float(s.C["R"]), _marca.z)
			if _t < TOCA:
				var maos := (m.a.palm(0) + m.a.palm(1)) * 0.5 if s.draw_anim else chao
				s.bp = s.bp.lerp(maos.lerp(chao, smoothstep(TOCA * 0.55, TOCA, _t)), 1.0 - exp(-dt * 24.0))
			else:
				s.bp = s.bp.move_toward(chao, dt * 1.5)
			if _t >= 1.10:
				_larga()
				return false
	s.bp = antes + (s.bp - antes).limit_length(9.0 * dt)
	return true


func _larga() -> void:
	if quem != null:
		_solta_braco(quem)
	fase = ""
	livre = 0.0
	if not _mao:
		s.bp = Vector3(_marca.x, float(s.C["R"]), _marca.z)


## Quem joga apressou: a bola aparece no lugar e a transmissão corta para a cobrança.
func corta() -> void:
	if pressa:
		return
	pressa = true
	if fase == "":
		return
	var m := quem
	m.release()
	_larga()


func limpa() -> void:
	if quem != null and is_instance_valid(quem.a):
		_solta_braco(quem)
	fase = ""
	quem = null


# ------------------------------------------------------------------ mãos

func _no_braco() -> Vector3:
	var m := quem
	var k := m.a.hip_h / 0.95
	return m.p + Basis(Vector3.UP, m.yaw) * Vector3(-0.265 * k, 1.03 * k + m.y, 0.07)


## Mão direita por baixo e por fora da bola, cotovelo atrás: a bola fica presa contra o quadril.
func maos() -> void:
	if fase != "leva" or quem == null:
		return
	var m := quem
	var w := smoothstep(0.0, 1.0, _k)
	var k := m.a.hip_h / 0.95
	var r := float(s.C["R"])
	m.a.ik["mao_d"] = {"pos": Vector3(-0.265 * k - r * 0.62, 1.03 * k - r * 0.72, 0.11), "w": w, "polo": Vector3(-0.5, -0.1, -1), "dedos": Vector3(0.35, -0.12, 1), "palma": Vector3(0.75, 0.66, 0)}


func _solta_braco(m: Mover) -> void:
	m.a.ik.erase("mao_d")
