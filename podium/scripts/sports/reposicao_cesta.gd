class_name ReposicaoCesta
extends Reposicao
## A bola parada do basquete com todas as etapas. Depois da cesta a bola passa pela rede, quica, alguém do outro time a pega
## com as duas mãos, pisa atrás da linha de fundo e repõe. Na lateral e na falta é igual, do lado de fora. O jogo começa
## na bola ao alto: o juiz lança, os dois pivôs saltam e quem chega primeiro desvia para o armador.

const FORA := 0.34                 # do pé até a linha, para quem repõe
const APITO := 2.3                 # segundos até o juiz lançar a bola ao alto
const VY := 5.75                   # velocidade da bola lançada pelo juiz
const TAPA := 0.80                 # do lançamento até o toque dos pivôs

var _junto := Vector3.INF           # lugar da bola no corpo de quem a segura
var vem := Vector3.ZERO            # como a bola vinha quando o lance morreu
var de_fora := false               # quem repõe está atrás da linha
var _w := 0.0                      # quanto as mãos já estão na bola
var _dt := 0.0
var _pivos: Array[Mover] = []
var _saltou := [false, false]
var _erro := [0.0, 0.0]            # quanto cada um errou o tempo do salto
var _hora := [0.0, 0.0]


func _b() -> Basket:
	return s as Basket


func comeca(tipo: String, tk: Mover, marca: Vector3, onde: Vector3, _saiu: bool) -> bool:
	fase = ""
	livre = 0.0
	pressa = false
	de_fora = false
	_t = 0.0
	_k = 0.0
	_w = 0.0
	if not vale() or not tipo in ["fundo", "lateral"]:
		return false
	quem = tk
	fase = "busca"
	s.bp = onde
	_marca = Vector3.INF
	if s.kind == "3x3":
		if tipo == "lateral":
			_marca = marca             # a bola volta ao jogo no alto do arco
	else:
		de_fora = true
		if tipo == "fundo" or absf(marca.z) > s.HL - 0.4 and absf(marca.x) < s.HW - 0.4:
			var x := marca.x if tipo != "fundo" else clampf(onde.x + signf(onde.x + 0.01) * 0.9, -3.4, 3.4)
			_marca = Vector3(signf(x + 0.001) * clampf(absf(x), 1.5, s.HW - 1.0), 0, signf(marca.z) * (s.HL + FORA))
		else:
			_marca = Vector3(signf(marca.x + 0.001) * (s.HW + FORA), 0, clampf(marca.z, -s.HL + 0.8, s.HL - 0.8))
		s.kick["pos"] = _marca
	return true


## Começo de período: quem tem a posse já espera na lateral, no meio da quadra.
func do_lado(tk: Mover, marca: Vector3) -> void:
	limpa()
	quem = tk
	livre = 0.0
	de_fora = true
	_marca = marca
	_k = 1.0
	_w = 1.0
	fase = "pronta"
	tk.p = marca
	tk.v = Vector3.ZERO
	tk.go(marca)
	s.bp = _colo()


func posto(p: Vector3) -> Vector3:
	return _marca if fase != "" and _marca != Vector3.INF else p


func olha() -> Vector3:
	if fase == "" or quem == null:
		return Vector3.INF
	if fase == "busca":
		return s.bp
	if fase == "leva" and quem.dist(_marca) > 0.9:
		return _marca
	return Vector3(quem.p.x * 0.35, 0, quem.p.z * 0.72)


## A bola nas duas mãos, na frente do peito.
func _colo() -> Vector3:
	var k := quem.a.hip_h / 0.95
	return quem.p + Basis(Vector3.UP, quem.yaw) * (Vector3(0, 1.14, 0.35) * k) + Vector3.UP * quem.y


func passo(dt: float) -> bool:
	if fase == "":
		return false
	_t += dt
	_dt = dt
	var m := quem
	var run := float(s.C["run"])
	match fase:
		"busca":
			_solta(dt)
			var d := m.dist(s.bp)
			var alvo := s.bp + vem * Vector3(1, 0, 1) * clampf(d / 5.0, 0.0, 0.7)
			alvo.y = 0.0
			var chega := alvo + (m.p - alvo).slide(Vector3.UP).limit_length(0.34)
			m.go(chega, clampf(1.8 + d * 0.8, 2.0, run * (1.0 if pressa else 0.88)))
			m.face = s.bp
			var alto := s.bp.y < 1.70
			if d < 0.56 and alto and _t > 0.2 or _t > 6.0:
				fase = "leva"
				_t = 0.0
				if _marca == Vector3.INF:
					_marca = Vector3(m.p.x, 0, m.p.z)
					s.kick["pos"] = _marca
		"leva":
			var d := m.dist(_marca)
			m.go(_marca, clampf(1.2 + d * 0.9, 1.4, run * 0.72) if _t > 0.18 else 0.6)
			m.face = olha()
			_segue(dt)
			if d < 0.17 or _t > 7.0 and d < 0.6:
				var para := (olha() - m.p).slide(Vector3.UP).normalized()
				if not de_fora or para.dot(Vector3(sin(m.yaw), 0, cos(m.yaw))) > 0.90 or _t > 8.0:
					fase = "pronta"
					livre = 0.0
		"pronta":
			livre += dt
			m.go(_marca, 1.4)
			m.face = olha()
			_segue(dt)
			return livre < 0.45 or _k < 1.0
	return true


## Do lugar em que a bola foi agarrada até o peito, no ritmo dos braços.
func _segue(dt: float) -> void:
	_k = move_toward(_k, 1.0, dt / 0.42)
	var antes := s.bp
	var u := smoothstep(0.0, 1.0, _k)
	s.bp = antes.lerp(_colo(), 1.0 if _k >= 1.0 else 1.0 - exp(-dt * lerpf(7.0, 34.0, u)))
	s.bp = antes + (s.bp - antes).limit_length((7.0 + quem.v.length()) * dt)


## A bola continua viva para a física: cai, quica e para nas placas.
func _solta(dt: float) -> void:
	var q := [s.bp, vem]
	var caia := vem.y < -0.8
	_b()._advance_ball(q, dt)
	s.bp = q[0]
	vem = q[1]
	vem *= Vector3(exp(-dt * 0.9), 1.0, exp(-dt * 0.9))
	if caia and vem.y > 0.3:
		Sfx.play("quique", clampf(vem.y * 0.09, 0.08, 0.5))
	for e in 2:
		var i := 0 if e == 0 else 2
		var lim := (s.HW if e == 0 else s.HL) + 1.5
		if absf(s.bp[i]) > lim:
			s.bp[i] = signf(s.bp[i]) * lim
			vem[i] *= -0.35


func maos() -> void:
	if fase == "alto":
		_maos_no_alto()
		return
	if fase == "" or quem == null:
		return
	var inv := Mount.world(quem.a).affine_inverse()
	if fase != "busca" and _k >= 1.0:
		# o corpo acabou de andar e virar: a bola vai junto e desliza até o peito no passo das mãos, sem salto
		var peito := inv * _colo()
		_junto = peito if _junto == Vector3.INF else _junto.move_toward(peito, _dt * 0.8)
		s.bp = Mount.world(quem.a) * _junto
	else:
		_junto = inv * s.bp
	var quer := 1.0
	if fase == "busca":
		quer = smoothstep(1.25, 0.60, quem.dist(s.bp)) * (1.0 if s.bp.y < 1.75 else 0.0)
	_w = move_toward(_w, quer, _dt / 0.16)
	var w := smoothstep(0.0, 1.0, _w)
	if w <= 0.01:
		return
	var q := inv * s.bp
	var r := float(s.C["R"])
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		quem.a.ik["mao_e" if i == 0 else "mao_d"] = {"pos": q + Vector3(x * r * 0.94, -r * 0.22, -r * 0.24), "w": w, "alcance": true, "polo": Vector3(x * 0.7, -0.75, -0.35),
			"dedos": Vector3(-x * 0.10, 0.30, 0.95), "palma": Vector3(-x * 0.93, 0.24, 0.26)}


## Com a pose deste quadro pronta, a bola fica entre as duas palmas.
func encosta() -> void:
	if not fase in ["leva", "pronta"] or _k < 1.0 or _w < 1.0 or quem == null:
		return
	var r := float(s.C["R"])
	var meio := (quem.a.palm(0) + quem.a.palm(1)) * 0.5 + quem.a.global_basis * Vector3(0, r * 0.22, r * 0.24)
	if meio.distance_to(s.bp) < 0.25:
		s.bp = meio
		s.ball.position = meio


## Quem joga apressou: a bola já está na mão de quem repõe, no lugar.
func corta() -> void:
	if pressa:
		return
	pressa = true
	if fase == "" or fase == "alto" or quem == null:
		return
	quem.release()
	if _marca == Vector3.INF:
		_marca = Vector3(s.bp.x, 0, s.bp.z)
	quem.p = _marca
	quem.v = Vector3.ZERO
	var f := olha() - quem.p
	quem.yaw = atan2(f.x, f.z)
	fase = "pronta"
	_k = 1.0
	livre = 0.3
	_junto = Vector3.INF
	s.bp = _colo()


func limpa() -> void:
	if quem != null and is_instance_valid(quem.a):
		quem.a.ik.erase("mao_e")
	super.limpa()
	de_fora = false
	_pivos.clear()


# ------------------------------------------------------------------ bola ao alto

## Os dois pivôs no círculo central, de frente um para o outro, e o juiz com a bola entre eles.
func ao_alto() -> void:
	limpa()
	fase = "alto"
	_t = 0.0
	livre = 0.0
	pressa = false
	_saltou = [false, false]
	_pivos = []
	var b := _b()
	for i in 2:
		var m: Mover = b.M[i][int(b.C["n"]) - 1]
		_pivos.append(m)
		m.p = Vector3(0.12 * (1.0 if i == 0 else -1.0), 0, -b.dz(i) * 0.52)
		m.v = Vector3.ZERO
		m.yaw = atan2(0.0, b.dz(i))
		m.go(m.p)
		m.face = Vector3.ZERO
		# cada um salta com um pequeno erro de tempo; quem tem a pessoa no comando depende dela
		_erro[i] = b.rng.randfn(0.0, 0.055)
		_hora[i] = APITO + TAPA - 0.40 + float(_erro[i])
	quem = null
	if not Ctl.bot_on:
		_hora[0] = APITO + TAPA - 0.17
		_erro[0] = 0.23
	b.ctl = _pivos[0]
	if b.refs.size() > 1:
		(b.refs[1]["a"] as Athlete).position = _juiz()
		(b.refs[1]["a"] as Athlete).rotation.y = -PI * 0.5
		(b.refs[0]["a"] as Athlete).position = Vector3(-b.HW - 0.7, 0, -5.0)
		if b.refs.size() > 2:
			(b.refs[2]["a"] as Athlete).position = Vector3(b.HW + 0.7, 0, 5.0)
	s.bp = _mao_do_juiz()


func _juiz() -> Vector3:
	return Vector3(0.98, 0, 0)


func _mao_do_juiz() -> Vector3:
	var sobe := smoothstep(APITO - 0.42, APITO, _t)
	var baixa := smoothstep(APITO - 0.85, APITO - 0.45, _t) * (1.0 - sobe)
	return Vector3(lerpf(0.60, 0.44, sobe), lerpf(1.32 - 0.22 * baixa, 1.78, sobe), 0)


## Um passo da bola ao alto. Verdadeiro quando ela já foi desviada.
func alto(dt: float) -> bool:
	var b := _b()
	_t += dt
	var v := _t - APITO
	for i in 2:
		var m := _pivos[i]
		m.go(m.p)
		m.face = Vector3(0, 0, 0) if absf(m.p.z) > 0.1 else m.face
		if i == 0 and not Ctl.bot_on and not _saltou[0] and v > -0.25 and (Ctl.hit("a") or Ctl.hit("x")):
			_erro[0] = v - (TAPA - 0.40)
			_hora[0] = _t
		if not _saltou[i] and _t >= float(_hora[i]):
			_saltou[i] = true
			m.leap(0.60 * float(m.a.fitness().power), 0.38)
	if v < 0.0:
		s.bp = _mao_do_juiz()
		return false
	if v - dt < 0.0:
		Sfx.play("apito", 0.6)
	var u := clampf(v / 0.62, 0.0, 1.0)
	s.bp = Vector3(0.44 * (1.0 - u), 1.78 + VY * v - 4.9 * v * v, 0)
	if v < TAPA:
		return false
	# quem salta na hora e alcança mais desvia para o armador
	var nota := [0.0, 0.0]
	for i in 2:
		var m := _pivos[i]
		nota[i] = m.a.height() * 1.6 + m.y * 0.8 - absf(float(_erro[i])) * 2.6 + b.rng.randf_range(-0.05, 0.05)
	var g := 0 if nota[0] >= nota[1] else 1
	var para: Mover = b.M[g][0]
	for m in _pivos:
		m.a.ik.erase("mao_d")
		m.a.ik.erase("mao_e")
	b.st = "jogo"
	b.st_t = 0.0
	b.own = null
	b.last = _pivos[g]
	b.rcv = para
	b.bv = b._launch_v(s.bp, para.p + Vector3.UP * 1.25, 0.72)
	b.safe = 1.0
	if g == 0:
		b.ctl = para
	Sfx.play("quique", 0.5)
	if not Ctl.bot_on:
		b.hud.pop("GANHOU A BOLA AO ALTO" if g == 0 else "PERDEU A BOLA AO ALTO", Hud.GOLD if g == 0 else Hud.WHITE)
	limpa()
	fase = ""
	return true


func _maos_no_alto() -> void:
	var v := _t - APITO
	for i in _pivos.size():
		var m := _pivos[i]
		if _saltou[i] and v > 0.0:
			# um braço só: a mão da frente vai na bola, a outra desce para subir mais
			var inv := Mount.world(m.a).affine_inverse()
			# O braço começa na impulsão. Usar só a altura concentrava
			# todo o giro do ombro nos primeiros centímetros da subida.
			var age := _t - float(_hora[i])
			var w := smoothstep(0.0, 0.265, minf(age, v)) * (1.0 - smoothstep(0.46, 0.72, age))
			var q := inv * s.bp + Vector3(0, -float(s.C["R"]), -0.02)
			var ombro := Vector3(-0.18, 0.82 * m.a.height(), 0.0)
			m.a.ik["mao_d"] = {"pos": ombro + (q - ombro).limit_length(0.40 * m.a.height()), "w": w, "alcance": true, "polo": Vector3(-0.7, 0.1, -0.4), "dedos": Vector3(0, 1, 0.15), "palma": Vector3(0.1, 0.35, 1)}
			m.a.ik["mao_e"] = {"pos": Vector3(0.40, 0.50 * m.a.height(), 0.06), "w": w * 0.8, "polo": Vector3(0.8, 0, -0.6)}
	var b := _b()
	if b.refs.size() > 1:
		var r: Athlete = b.refs[1]["a"]
		if v < 0.35:
			var inv := Mount.world(r).affine_inverse()
			var p := inv * (_mao_do_juiz() if v < 0.0 else Vector3(0.44, 1.78 + 0.16 * smoothstep(0.0, 0.1, v), 0)) + Vector3(0, -float(s.C["R"]) - 0.01, 0)
			r.ik["mao_d"] = {"pos": p, "w": 1.0 - smoothstep(0.1, 0.35, v), "polo": Vector3(-0.6, -0.8, -0.2), "dedos": Vector3(0, 0.1, 1), "palma": Vector3(0, 1, 0)}
		else:
			r.ik.erase("mao_d")
