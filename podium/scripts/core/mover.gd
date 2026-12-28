class_name Mover
extends RefCounted
## Um jogador em quadra ou campo: corre para um lugar, olha para um ponto, salta e faz ações.
## Ações são quadros-chave de marionete (com a mão indo ao ponto de contato) ou movimentos capturados.

## A direção do joelho acompanha a ponta do pé. A altura de cada
## tornozelo vem do esqueleto do atleta, na montagem da postura.
const FT := {"fl": Vector3(0.255, 0, 0.045), "fr": Vector3(-0.255, 0, -0.035),
	"flp": Vector3(0.18, 0, 1), "frp": Vector3(-0.18, 0, 1),
	"flf": Vector3(0.22, 0, 1), "frf": Vector3(-0.22, 0, 1)}
## Espera em quadra e campo. Palmas e cotovelos têm direções próprias.
## A orientação da mão muda antes do contato com a bola.
const STANCE := {
	"base": {
		"hip": Vector3(0, 0.875, -0.035), "spine": Vector3(18, 0, 0), "head": Vector3(-14, 0, 0),
		"hl": Vector3(0.31, 0.94, 0.32), "hr": Vector3(-0.28, 0.90, 0.27),
		"hlp": Vector3(0.62, -0.75, -1), "hrp": Vector3(-0.62, -0.75, -1),
		"hlf": Vector3(-0.28, -0.46, 1), "hrf": Vector3(0.27, -0.57, 1),
		"hln": Vector3(-1, 0, 0), "hrn": Vector3(1, 0, 0)},
	"baixa": {
		"hip": Vector3(0, 0.755, -0.115), "spine": Vector3(36, 0, 0), "head": Vector3(-28, 0, 0),
		"hl": Vector3(0.145, 0.77, 0.49), "hr": Vector3(-0.145, 0.77, 0.47),
		"hlp": Vector3(0.75, -1, -0.7), "hrp": Vector3(-0.75, -1, -0.7),
		"hlf": Vector3(-0.4, -0.29, 1), "hrf": Vector3(0.4, -0.29, 1),
		"hln": Vector3(-0.9, 0.6, 0), "hrn": Vector3(0.9, 0.6, 0)},
	"rede": {
		"hip": Vector3(0, 0.885, -0.018), "spine": Vector3(9, 0, 0), "head": Vector3(-10, 0, 0),
		"hl": Vector3(0.285, 1.535, 0.36), "hr": Vector3(-0.285, 1.535, 0.36),
		"hlp": Vector3(0.46, -1, -0.6), "hrp": Vector3(-0.46, -1, -0.6),
		"hlf": Vector3(0.12, 1, 0.18), "hrf": Vector3(-0.12, 1, 0.18),
		"hln": Vector3(-0.26, 0, 1), "hrn": Vector3(0.26, 0, 1)},
	"marca": {
		"hip": Vector3(0, 0.82, -0.085), "spine": Vector3(22, 4, 0), "head": Vector3(-17, -4, 0),
		"hl": Vector3(0.70, 1.31, 0.33), "hr": Vector3(-0.665, 0.94, 0.35),
		"hlp": Vector3(0.5, -1, -0.8), "hrp": Vector3(-0.5, -1, -0.7),
		"hlf": Vector3(0.75, 0.64, 0.8), "hrf": Vector3(-0.68, -0.28, 1),
		"hln": Vector3(-0.4, 0, 1), "hrn": Vector3(0.65, 0.3, 1)},
	"goleiro": {
		"hip": Vector3(0, 0.805, -0.06), "spine": Vector3(26, 0, 0), "head": Vector3(-20, 0, 0),
		"hl": Vector3(0.415, 0.915, 0.475), "hr": Vector3(-0.415, 0.915, 0.475),
		"hlp": Vector3(0.75, -1, -0.6), "hrp": Vector3(-0.75, -1, -0.6),
		"hlf": Vector3(0.22, -0.65, 1), "hrf": Vector3(-0.22, -0.65, 1),
		"hln": Vector3(-0.8, 0.35, 1), "hrn": Vector3(0.8, 0.35, 1)},
}

var a: Athlete
var _fit: Dictionary
var p := Vector3.ZERO
var v := Vector3.ZERO
var y := 0.0                       # altura do salto
var yaw := 0.0
var goal := Vector3.ZERO
var top := 5.5
var acc := 16.0
var face: Variant = null           # ponto para onde o corpo olha parado
var stance := "base"
var _stance := ""
var _ready_pose: Dictionary = {}
var _from_pose: Dictionary = {}
var _stance_t := 1.0
var k := -1.0                      # tempo da ação
var k_end := 0.0
var k_spd := 1.0
var keys: Array = []
var ct: Variant = null             # ponto de contato no mundo
var ct_t := 0.35
var ct_off := [Vector3.ZERO, Vector3.ZERO]
var hands := 2                     # 1 só a direita, 2 as duas
var clip_t := 0.0                  # tempo que resta de um movimento capturado
var lance: Lance = null            # gesto gravado em curso: ele leva o corpo (scripts/anim/lance.gd)
var _gesto_y := false                 # a altura de agora veio de um gesto gravado
var posa := ""                     # gesto gravado que serve de espera, no lugar da postura (bola segura nas mãos)
var freeze := false                # não anda durante a ação
var turn := 12.0
var data := {}
## Corpo com peso (desligado por padrão): arranca devagar, freia, perde velocidade na curva e inclina.
var inert := false
var grip_v := 11.0                 # quanto segura na curva (m/s²)
var pace := 1.0                    # uns correm mais que outros
var slide := false                 # desloca de lado olhando para `face` (marcação)
var _ln := Vector2.ZERO
var _j0 := -1.0
var _jt := 0.0
var _jh := 0.0
var _ph := Athlete.rv.randf()
var _yv := 0.0                     # giro do corpo (rad/s)
var _spin := 0.0                   # impulso do giro livre, antes do filtro da captura
var _fall_t := -1.0                # queda em curso (body_fall)
var _fall_len := 1.8
var _fall_pose := PackedVector3Array()
var _fall_delay := 0.0
var _impact_t := -1.0
var _impact := Vector3.ZERO
var _load := Vector3.ZERO
var _fall_push := Vector3.ZERO
var _still := 1.0                  # tempo parado
## Para onde os olhos vão (Vector3 no mundo). Sem isso, a cabeça segue o contato da ação ou o ponto de `face`.
var watch: Variant = null
var _life := Athlete.rv.randf() * 20.0
var _who := Athlete.rv.randf()                # jeito de cada um respirar e balançar
var par: Mover = null             # com quem está num gesto a dois (Interacao): olha para ele
var solto := false                 # longe da bola: em pé e à vontade em vez da guarda (scripts/anim/vida.gd)
var gaze := true                   # falso: a cabeça fica como o movimento manda
var _dip := 0.0                    # quadril que desce ao aterrissar e se prepara antes do salto (m)
var _land_t := -1.0
var _land_d := 0.0
var _air_y := 0.0
## Pé de apoio preso no chão durante uma ação (chute, arremesso, golpe): o ponto do mundo onde o pé pousou.
var _pin: Array = [null, null]
var _pin_w := [0.0, 0.0]
var _pin_off := [Vector3.ZERO, Vector3.ZERO]
var _pin_k := -1.0
var apoios := Apoios.new()         # pés plantados na espera e no passo curto


func _init(p_a: Athlete, pos: Vector3, p_yaw := 0.0) -> void:
	a = p_a
	_fit = a.fitness()
	p = pos
	goal = pos
	yaw = p_yaw
	a.position = p
	a.rotation.y = yaw


## Outro atleta assume este lugar em quadra (substituição), vindo de onde ele estava esperando.
func troca_corpo(novo: Athlete, pos: Vector3) -> void:
	# O posto e o destino tático continuam. O contato, o apoio, o salto
	# e a inércia são do jogador que foi para o banco.
	release()
	apoios.vivo = false
	_j0 = -1.0
	_land_t = -1.0
	_air_y = 0.0
	_dip = 0.0
	_gesto_y = false
	_fall_t = -1.0
	_fall_pose.clear()
	_impact_t = -1.0
	_load = Vector3.ZERO
	_ln = Vector2.ZERO
	_spin = 0.0
	_yv = 0.0
	_still = 1.0
	_stance = ""
	_ready_pose = {}
	_from_pose = {}
	par = null
	ct = null
	a = novo
	_fit = a.fitness()
	p = pos
	v = Vector3.ZERO
	y = 0.0
	a.position = p
	a.rotation.y = yaw


func go(to: Vector3, speed := 5.5) -> void:
	goal = Vector3(to.x, 0, to.z)
	top = speed


func at_goal(r := 0.25) -> bool:
	return Vector2(p.x - goal.x, p.z - goal.z).length() < r


## Ação por quadros-chave. contact no mundo; ct_time = tempo do contato na trilha.
func act(kk: Array, from := 0.0, end := -1.0, contact: Variant = null, ct_time := 0.35, spd := 1.0) -> void:
	keys = kk
	lance = null
	_pin = [null, null]
	_pin_w = [0.0, 0.0]
	_pin_k = from
	k = from
	k_end = end if end > 0.0 else float(kk[-1][0])
	ct = contact
	ct_t = ct_time
	k_spd = spd
	clip_t = 0.0


## Contato sem queda. Impulso em m/s no mundo, altura relativa do golpe.
## A perna recebe a carga e o tronco reage. Não altera o controle de jogo.
func contact(push: Vector3, high := 0.63, spin := 0.0) -> void:
	if not push.is_finite() or push.length_squared() < 0.001 or a.fallen():
		return
	var k := clampf(push.length() / (2.2 * float(_fit.balance)), 0.0, 1.1)
	a.shove(push, k, clampf(high, 0.0, 1.0), clampf(spin, -1.0, 1.0))
	var local := Basis(Vector3.UP, -yaw) * push.normalized()
	_impact = Vector3(local.x * 0.052, -lerpf(0.100, 0.048, clampf(high, 0.0, 1.0)), local.z * 0.040) * k
	_impact_t = 0.0


## Só a imagem: durante a ação ou o atordoamento em curso o corpo cai com física, empurrado para push (m/s, mundo),
## fica no chão e levanta a tempo. total: segundos entre cair e estar de pé. Não muda onde o jogador está nem o que pode fazer.
func body_fall(push: Vector3, total := 1.8) -> void:
	_fall_t = 0.0
	_fall_len = maxf(total, 0.20)
	_fall_push = push
	# Nos primeiros instantes o pé ainda segura o corpo. Guarda a pose
	# para a simulação herdar a velocidade dos membros na perda de apoio.
	_fall_delay = minf(0.083, _fall_len * 0.10) if not air() and not a.fallen() else 0.0
	_fall_pose.clear()
	if _fall_delay > 0.0:
		_fall_pose = a.fk(a.pose.hip * a.hip_h, a.pose.q[0])["P"]
		var side := (Basis(Vector3.UP, -yaw) * push).x
		contact(push, 0.35, clampf(-0.26 * side, -0.48, 0.48))


## Um passo da queda. Devolve true enquanto o corpo está por conta dela.
func _falling(dt: float) -> bool:
	if _fall_t < 0.0:
		return false
	var elapsed := _fall_t
	_fall_t += dt
	if _fall_t < _fall_delay:
		return false
	if elapsed < _fall_delay or elapsed == 0.0:
		a.tumble(_fall_push, 1.0, _fall_pose, elapsed)
		_fall_pose.clear()
		_impact_t = -1.0
		_load = Vector3.ZERO
	var up := minf(1.15, _fall_len * 0.55)
	# precisou andar antes da hora: levanta já
	if _fall_t > 0.7 and v.length() > 1.2:
		_fall_len = minf(_fall_len, _fall_t + 0.75)
		up = 0.75
	if a.mode == 4 and _fall_t >= _fall_len - up:
		a.rise(maxf(_fall_len - _fall_t, 0.6))
	if _fall_t >= _fall_len:
		_fall_t = -1.0
		return false
	return true


func clip(c: String, o: Dictionary, dur: float) -> void:
	k = -1.0
	lance = null
	clip_t = dur
	a.play(c, o)


## Gesto gravado de corpo inteiro. o: ver Lance.novo.
func gesto(n: String, o := {}) -> Lance:
	k = 0.0
	keys = []
	clip_t = 0.0
	ct = null
	k_spd = 1.0
	lance = Lance.novo(n, p, yaw, v, a.hip_h, o)
	# Só a captura de corpo inteiro assume a trajetória dos pés.
	if not lance.tronco:
		_j0 = -1.0
	return lance


## Um passo do gesto gravado: o caminho, o giro e o salto são os da captura.
func _gesticula(dt: float, anim: bool) -> void:
	var L := lance
	var segue := L.anda(dt)
	k += dt
	var q := L.passo()
	if dt > 0.0:
		v = Vector3(q.x, 0, q.z) / dt
	p += Vector3(q.x, 0, q.z)
	goal = p
	yaw = L.giro(L.t)
	y = L.altura(L.t)
	_gesto_y = y > 0.02
	_spin = 0.0
	_yv = 0.0
	_dip = 0.0
	_land_t = -1.0
	_air_y = 0.0
	_ln = _ln.lerp(Vector2.ZERO, 1.0 - exp(-dt * 9.0))
	a.position = Vector3(p.x, p.y + y, p.z)
	a.rotation = Vector3(_ln.x, yaw, -_ln.y)
	if gaze:
		a.look = watch
	if anim:
		a.mostra(L)
	if not segue:
		lance = null
		k = -1.0
		y = 0.0
		freeze = false
		v = v.limit_length(4.5)


func busy() -> bool:
	return k >= 0.0 or clip_t > 0.0


func release() -> void:
	k = -1.0
	lance = null
	clip_t = 0.0
	freeze = false


## Salto com o ponto mais alto (h) daqui a tc segundos.
func leap(h: float, tc: float) -> void:
	_jh = h
	_jt = tc
	_j0 = 0.0


func air() -> bool:
	return y > 0.02


func dist(q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()


func step(dt: float, anim := true) -> void:
	if par != null:
		face = par.p
		watch = par.p + Vector3.UP * par.a.height() * 0.92
	if anim and (lance == null or not lance.tronco):
		a.sobrepoe(null)
	if lance != null and lance.tronco:
		# o gesto é só dos braços e do tronco: as pernas continuam na corrida
		k += dt
		var vive := lance.anda(dt)
		if anim:
			a.sobrepoe(lance if vive else null)
		if not vive:
			lance = null
			k = -1.0
	elif lance != null:
		if _fall_t < 0.0 or not anim:
			_gesticula(dt, anim)
			return
		# derrubado no meio do gesto: a queda assume
		lance = null
		k = -1.0
	# gesto gravado interrompido no ar (outra ação entrou por cima): cai dali em vez de ficar suspenso
	if _j0 < 0.0 and y > 0.02 and _gesto_y:
		leap(y, 0.0)
	_gesto_y = false
	# salto
	if _j0 >= 0.0:
		_j0 += dt
		var up := sqrt(2.0 * _jh / 9.8)
		var u := _j0 - _jt
		y = maxf(0.0, _jh - 4.9 * u * u) if absf(u) < up else 0.0
		if u > up:
			_j0 = -1.0
			y = 0.0
		elif u < -up:
			# prepara o salto: dobra joelho e quadril no último quarto de segundo antes de sair do chão
			var pre := clampf(1.0 - (-up - u) / 0.25, 0.0, 1.0)
			_dip = -minf(0.05 + _jh * 0.12, 0.16) * sin(PI * 0.5 * pre)
	if y <= 0.02 and _air_y > 0.12:
		# aterrissagem: quanto mais alto caiu, mais o joelho e o quadril cedem
		_land_t = 0.0
		_land_d = clampf(_air_y * 0.22 + 0.03, 0.04, 0.17)
	_air_y = maxf(_air_y, y) if y > 0.02 else 0.0
	if _land_t >= 0.0:
		_land_t += dt
		# A primeira compressão é mais rápida que a extensão. A volta
		# amortece até velocidade zero, em vez de cortar a senoide no fim.
		var lt := _land_t / (0.082 + _land_d * 0.22)
		_dip = -_land_d * lt * exp(1.0 - lt) * (1.0 - smoothstep(0.20, 0.52, _land_t))
		if _land_t >= 0.52:
			_land_t = -1.0
	elif _j0 < 0.0 or y > 0.02:
		_dip = move_toward(_dip, 0.0, dt * 0.6)
	# andar
	var d := Vector3(goal.x - p.x, 0, goal.z - p.z)
	var want := d.normalized() * minf(top, d.length() * 5.0) if d.length() > 0.04 and not freeze else Vector3.ZERO
	var v0 := v
	# Aceleração e frenagem variam entre atletas. Mantemos o tempo das
	# ações com contato marcado, os saltos e a velocidade final de cada prova.
	var free := not busy() and not freeze and _j0 < 0.0
	var start := acc * (float(_fit.acceleration) if free else 1.0)
	var brake := acc * (float(_fit.balance) if free else 1.0)
	var agility := float(_fit.agility) if free else 1.0
	if inert:
		if y <= 0.02:
			var L := d.length()
			want = d.normalized() * minf(top * pace, sqrt(2.0 * brake * 0.75 * L)) if L > 0.06 and not freeze else Vector3.ZERO
			_push(want, dt, start, brake, agility)
	elif y <= 0.02:
		var rate := start if want.length_squared() > v.length_squared() else brake
		v = v.move_toward(want, rate * dt)
	p += v * dt
	var agindo := k >= 0.0 and lance == null
	if agindo:
		k += dt * k_spd
		if k >= k_end:
			k = -1.0
			freeze = false
	elif clip_t > 0.0:
		clip_t -= dt
		if clip_t <= 0.0:
			freeze = false
	var sp := v.length()
	var want_yaw := yaw
	var running := sp > (3.7 if slide and face != null else 2.2) and not agindo and clip_t <= 0.0 and y <= 0.02
	if running:
		want_yaw = atan2(v.x, v.z)
	elif face != null:
		var f: Vector3 = (face as Vector3) - p
		if Vector2(f.x, f.z).length() > 0.15:
			want_yaw = atan2(f.x, f.z)
	var yaw0 := yaw
	if free:
		_pivot(want_yaw, sp, agility, dt)
	else:
		# Contato marcado e gesto técnico têm instante próprio.
		_spin = 0.0
		yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-dt * turn * agility))
	if dt > 0.0:
		_yv = lerpf(_yv, wrapf(yaw - yaw0, -PI, PI) / dt, 1.0 - exp(-dt * 30.65))
	a.position = Vector3(p.x, p.y + y, p.z)
	if dt > 0.0 and (inert or _ln.length_squared() > 1e-7 or (v - v0).length() > 0.02):
		# sem `inert` o corpo também inclina ao arrancar, frear e fazer curva, só que menos
		_tilt((v - v0) / dt * (1.0 if inert else 0.6), dt)
	else:
		a.rotation.y = yaw
	if gaze:
		var w: Variant = watch
		if w == null and k >= 0.0 and ct != null:
			w = ct
		if w == null and face != null and not running:
			w = (face as Vector3) + Vector3(0, 1.2 if (face as Vector3).y < 0.3 else 0.0, 0)
		if w != null and dist(w as Vector3) < 0.6:
			w = null
		a.look = w
	var plantado := false
	if not anim:
		apoios.vivo = false
		_fall_t = -1.0
		_impact_t = -1.0
		_load = Vector3.ZERO
		return
	if _impact_t >= 0.0:
		_impact_t += dt
		var compression := _impact_t / 0.091
		_load = _impact * compression * compression * exp(2.0 - 2.0 * compression)
		if _impact_t > 0.54:
			_impact_t = -1.0
			_load = Vector3.ZERO
	if _falling(dt):
		pass
	elif agindo and k >= 0.0:
		var rk := _pose_keys(dt)
		_sink(rk)
		a.set_rig(rk, 0.08)
	elif clip_t > 0.0:
		pass
	elif posa != "" and y <= 0.02 and sp < 0.7:
		_still = 0.0
		a.espera(posa, dt)
	elif y <= 0.02 and (_moving(sp, dt) or a.acervo != null):
		# corrida, freada, curva e passo de lado saem do movimento gravado; quem anda devagar mantém os braços da espera
		a.guard = _prepare(dt)
		a.guard_w = 0.0 if solto else (0.85 if stance in ["marca", "goleiro", "rede"] else 0.5) * (1.0 - smoothstep(1.2, 4.2, sp)) if not running else 0.0
		a.crouch = -minf(_dip + _load.y, 0.0) if solto else {"baixa": 0.08, "marca": 0.05, "goleiro": 0.05}.get(stance, 0.0) * (1.0 - smoothstep(1.5, 4.5, sp)) - minf(_dip + _load.y, 0.0)
		# Em velocidade de caminhada o braço ganha liberdade conforme cresce a passada.
		# A guarda esportiva continua mais alta que a dos atletas em trânsito.
		if a.acervo != null:
			# o acervo próprio (drible, marcação) já traz os braços e a base baixa
			a.guard_w = 0.0 if a.acervo.bola > 0 else 0.28
			a.crouch = -minf(_dip + _load.y, 0.0)
		elif not running and stance in ["base","baixa"] and sp<2.8:
			var swing := smoothstep(0.32,1.6,sp)*(1.0-smoothstep(1.9,2.8,sp))
			a.guard_w *= 1.0-(0.39+_who*0.32)*swing
		a.drive(v, want, _yv)
	elif solto and y <= 0.02 and _impact_t < 0.0 and absf(_dip) < 0.004:
		# em pé de verdade: peso numa perna, braços caídos, e as reações por cima
		if a.mode != 0 or a.clip != "parado":
			a.guard_w = 0.0
			a.crouch = 0.0
			a.play("parado", {"blend": 0.34, "from": fposmod(_life, 3.0)})
	else:
		var r := _prepare(dt)
		r.merge(FT)
		var scale := a.hip_h / 0.95
		r["fl"] = Vector3(FT.fl.x * scale, (a.gp[Athlete.Bn.PE_E] as Vector3).y, FT.fl.z * scale)
		r["fr"] = Vector3(FT.fr.x * scale, (a.gp[Athlete.Bn.PE_D] as Vector3).y, FT.fr.z * scale)
		if y > 0.02:
			_flight_pose(r)
		else:
			_shuffle(r, dt)
			plantado = true
		_sink(r)
		a.set_rig(r, 0.16)
	apoios.vivo = apoios.vivo and plantado


## A bacia leva alguns quadros para ganhar giro e frear. Em corrida
## rápida o rumo acompanha a curva. A cabeça ainda antecipa o alvo.
func _pivot(target: float, speed: float, agility: float, dt: float) -> void:
	if dt <= 0.0:
		return
	var angle := angle_difference(yaw, target)
	# Um alvo que oscila atrás da nuca não deve inverter o pé de impulso.
	if absf(angle) > 3.0 and angle * _spin < -0.5:
		angle += signf(_spin) * TAU
	var fast := smoothstep(1.2, 6.6, speed)
	var limit := lerpf(8.3, 4.5, fast) * agility
	var desired := angle * (1.0 - exp(-dt * turn * agility)) / dt
	var before := _spin
	_spin = move_toward(_spin, clampf(desired, -limit, limit), dt * lerpf(91.0, 58.0, fast) * agility)
	var travel := 0.5 * (before + _spin) * dt
	if travel * angle > 0.0 and absf(travel) >= absf(angle):
		yaw += angle
		_spin = 0.0
	else:
		yaw += travel


## Na troca entre defesa e bloqueio, dobra o joelho e abre os braços
## gradualmente. Os pés ficam onde estavam durante a mudança de guarda.
func _prepare(dt: float) -> Dictionary:
	if _stance != stance:
		_stance = stance
		_from_pose = _ready_pose
		_stance_t = 1.0 if _from_pose.is_empty() else 0.0
	var to: Dictionary = STANCE[stance]
	if _stance_t < 1.0:
		_stance_t = minf(1.0, _stance_t + dt / 0.30)
		var w := smoothstep(0, 1, _stance_t)
		_ready_pose = {}
		for key: String in to:
			_ready_pose[key] = (_from_pose[key] as Vector3).lerp(to[key], w)
	else:
		_ready_pose = to
	var r := _ready_pose.duplicate()
	_scale(r)
	r["open_hands"] = 1.0 if stance in ["marca", "rede", "goleiro"] else 0.45
	return r


## Está se deslocando ou virando no lugar? Depois de parar, a freada gravada ainda termina antes da postura de espera.
func _moving(sp: float, dt: float) -> bool:
	# Na guarda, o passo curto é dos pés plantados: a corrida gravada só entra quando há velocidade para ela
	# e devolve o corpo à base assim que freia. Solto em campo, quem anda devagar segue no movimento gravado.
	var livre := solto or a.acervo != null
	var corre := a.mode == 3
	var limite := 0.45 if livre else (0.85 if corre else 1.25)
	var vira := absf(_yv)
	if sp > limite or livre and (vira > 1.3 and sp > 0.05 or vira > 2.2):
		_still = 0.0
		return true
	_still += dt
	return corre and _still < (0.32 if livre else 0.07)


## Salto livre entre gestos técnicos. Os pés saem juntos, o pé de
## arranque recolhe primeiro e ambos se preparam para amortecer a queda.
func _flight_pose(r: Dictionary) -> void:
	var local := Basis(Vector3.UP, -yaw) * v
	var split := clampf(local.z * 0.036, -0.155, 0.155)
	var rise := smoothstep(0.02, 0.36, y)
	var lift := rise * a.hip_h
	var falling := y < _air_y - 0.0001
	for i in 2:
		var key := "fl" if i == 0 else "fr"
		var sign_side := 1.0 if i == 0 else -1.0
		var rear := sign_side * split < 0.0
		var target: Vector3 = r[key]
		target.x *= 1.0 - 0.27 * rise
		target.y += lift * (0.14 if rear else 0.078)
		target.z += lift * (sign_side * split - (0.095 if rear else 0.038))
		r[key] = target
		r[key+"f"] = Vector3(sign_side * 0.14, -rise * (0.15 if falling else 0.37), 1.0)
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, 0.022 * lift, 0.0)


## Desce o quadril da marionete (os pés ficam no chão e os joelhos dobram).
func _sink(r: Dictionary) -> void:
	if (absf(_dip) > 0.002 or _impact_t >= 0.0) and r.has("hip") and y <= 0.02:
		# Pés e alvos de contato permanecem no lugar. A bacia recua para
		# distribuir o impacto pela cadeia do quadril, joelhos e tornozelos.
		var settle := _dip + _load.y
		r["hip"] = (r["hip"] as Vector3) + _load + Vector3(0, _dip, 0.32 * settle)
		r["spine"] = (r.get("spine", Vector3.ZERO) as Vector3) + Vector3(-settle * 83.0, 0, 0)
		r["head"] = (r.get("head", Vector3.ZERO) as Vector3) + Vector3(settle * 38.0, 0, 0)


func _scale(r: Dictionary) -> void:
	var s := a.hip_h / 0.95
	for n: String in ["hip", "hl", "hr", "fl", "fr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) * s


func _pose_keys(dt: float) -> Dictionary:
	var r := Athlete.sample_keys(keys, k).duplicate()
	_scale(r)
	if ct != null:
		var w := 1.0 - smoothstep(0.0, 0.16, absf(k - ct_t))
		var c := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, p.y + y, p.z)).affine_inverse() * (ct as Vector3)
		if c.length() < 3.2:
			for s in 2:
				if s == 0 and hands == 1:
					continue
				var n := "hl" if s == 0 else "hr"
				r[n] = (r[n] as Vector3).lerp(c + (ct_off[s] as Vector3), w)
	if y <= 0.02:
		_shuffle(r, dt, false)
	_pins(r, dt)
	return r


## Pé que a trilha põe no chão fica onde pousou no mundo, mesmo com o corpo ainda andando (o apoio do chute, a
## passada do arremesso, a base do golpe). Solta quando a trilha levanta o pé ou quando o corpo já foi longe demais.
func _pins(r: Dictionary, dt: float) -> void:
	var s := a.hip_h / 0.95
	var x := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, p.y + y, p.z))
	var free := bool(r.get("livre", false))
	for i in 2:
		var n := "fl" if i == 0 else "fr"
		if not r.has(n):
			continue
		var f: Vector3 = r[n]
		var down := f.y < 0.115 * s and y <= 0.02 and not free
		if down and _pin[i] == null and k > _pin_k + 0.02:
			_pin[i] = x * Vector3(f.x, 0.0, f.z)
		if not down:
			_pin[i] = null
		if _pin[i] != null:
			var w: Vector3 = x.affine_inverse() * (_pin[i] as Vector3)
			var off := Vector3(w.x - f.x, 0.0, w.z - f.z)
			if off.length() > 0.5 * s:
				# o corpo passou do pé: ele sai do chão e volta para a trilha
				_pin[i] = null
			else:
				_pin_off[i] = off
		_pin_w[i] = move_toward(float(_pin_w[i]), 1.0 if _pin[i] != null else 0.0, dt * (30.0 if _pin[i] != null else 7.0))
		if float(_pin_w[i]) > 0.0:
			r[n] = f + (_pin_off[i] as Vector3) * float(_pin_w[i])


## Passos curtos enquanto se ajusta sem correr.
func _shuffle(r: Dictionary, dt: float, steps := true) -> void:
	var l := Basis(Vector3.UP, yaw).inverse() * v
	var sp := Vector2(l.x, l.z).length() if steps else 0.0
	var fr := 1.2 + sp * (1.1 if not inert else 0.7)
	_ph += dt * fr
	var ph := _ph * TAU
	if steps:
		var t := a.hip_h / 0.95
		var x := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0, p.z))
		if not apoios.vivo:
			apoios.assume(x * a.bone_pos_local(Athlete.Bn.PE_E), x * a.bone_pos_local(Athlete.Bn.PE_D), yaw)
		var pes: Array[Vector3] = [r["fl"], r["fr"]]
		apoios.passo(x, yaw, pes, v, t, dt, _spin)
		var volta := x.affine_inverse()
		for i in 2:
			var key := "fl" if i == 0 else "fr"
			var w := volta * apoios.at[i]
			r[key] = Vector3(w.x, pes[i].y + float(apoios.alto[i]), w.z)
			var gira := Basis(Vector3.UP, clampf(wrapf(float(apoios.rumo[i]) - yaw, -PI, PI), -0.9, 0.9))
			var ponta: Vector3 = gira * (FT[key + "f"] as Vector3)
			var k_ := float(apoios.u[i])
			if k_ >= 0.0:
				# sai pela ponta, chega pelo calcanhar
				ponta.y = -0.55 * sin(PI * clampf(k_ * 1.6, 0.0, 1.0)) + 0.20 * smoothstep(0.62, 0.95, k_)
			r[key + "f"] = ponta
			r[key + "p"] = gira * (FT[key + "p"] as Vector3)
	var am := clampf(sp / 1.8, 0.0, 1.0)
	var d := Vector3(l.x, 0, l.z).normalized() * minf(sp / (TAU * fr) * 1.15, 0.26) if sp > 0.1 else Vector3.ZERO
	# parado não é estátua: respira, passa o peso de uma perna à outra e, na espera, quica de leve na ponta dos pés
	_life += dt
	var still := (1.0 - am) * (0.2 if k >= 0.0 else 1.0)
	var br := sin(_life * TAU * (0.28 + 0.06 * _who) + _who * 9.0)
	var sway := sin(_life * TAU * (0.11 + 0.03 * _who) + _who * 4.0)
	var transfer := apoios.peso() if steps else 0.0
	if steps and absf(transfer) > 0.001:
		# O peso vai para o pé que ficou no chão e os braços andam em oposição.
		r["hip"] = (r["hip"] as Vector3) + Vector3(0.030 * transfer, -0.012 * absf(transfer), 0.0)
		transfer *= 0.35 + 0.65 * am
		r["spine"] = (r.get("spine", Vector3.ZERO) as Vector3) + Vector3(0, 4.1 * transfer, 2.0 * transfer)
		var travel := clampf(l.z * 0.060, -0.075, 0.075) * -transfer
		for side in 2:
			var key := "hl" if side == 0 else "hr"
			if r.has(key) and not a.held[side]:
				r[key] = (r[key] as Vector3) + Vector3(-0.20 * d.x, 0.007 * absf(transfer), travel if side == 0 else -travel)
	var ready := 1.0 if stance in ["base", "baixa", "goleiro", "marca"] else 0.35
	var bounce := maxf(0.0, sin(_life * TAU * (1.5 + 0.3 * _who))) * 0.014 * ready * still
	r["hip"] = (r["hip"] as Vector3) + Vector3(sway * 0.022 * still, sin(_ph * 5.0) * 0.006 * still + bounce - 0.006 * ready * still, 0)
	r["spine"] = (r.get("spine", Vector3.ZERO) as Vector3) + Vector3(1.6 * br, 2.5 * sway, -1.5 * sway) * still
	r["head"] = (r.get("head", Vector3.ZERO) as Vector3) + Vector3(-1.0 * br, 0, 0) * still
	for n: String in ["hl", "hr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) + Vector3(0, 0.012 * br + bounce * 0.6, 0.008 * br) * still


## Muda a velocidade como um corpo de verdade: a arrancada enfraquece perto do máximo e a curva depende do atrito.
func _push(want: Vector3, dt: float, start: float, brake: float, agility: float) -> void:
	var sp := v.length()
	if sp < 0.6:
		v = v.move_toward(want, start * dt)
		return
	var f := v / sp
	var dv := want - v
	var al := dv.dot(f)
	var side := dv - f * al
	al = clampf(al, -brake * 1.1 * dt, start * lerpf(1.0, 0.45, clampf(sp / 8.0, 0.0, 1.0)) * dt)
	v += f * al + side.limit_length(grip_v * dt * agility)


## O tronco inclina para onde o corpo acelera, com o pé no chão.
func _tilt(ac: Vector3, dt: float) -> void:
	var l := Basis(Vector3.UP, yaw).inverse() * ac
	var w := Vector2(clampf(l.z * 0.016, -0.16, 0.16), clampf(l.x * 0.022, -0.22, 0.22)) if y <= 0.02 and k < 0.0 and clip_t <= 0.0 else Vector2.ZERO
	_ln = _ln.lerp(w, 1.0 - exp(-dt * 9.0))
	a.rotation = Vector3(_ln.x, yaw, -_ln.y)
