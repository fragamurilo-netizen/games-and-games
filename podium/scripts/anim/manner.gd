class_name Manner
extends RefCounted
## O jeito de cada um: o mesmo movimento gravado sai diferente em cada corpo. Porte, traço e semente do atleta mudam a
## inclinação do tronco, o balanço dos braços e dos ombros e a cabeça; o cansaço dobra o corpo, derruba os braços e
## pesa na respiração. A perna livre varia no ar. Apoios, mãos presas a objetos e bola conservam seus alvos.

const Bn := preload("res://scripts/athlete/bones.gd")

## traço: [tronco à frente (graus, + dobra), queixo (graus, + baixo), balanço dos ombros, balanço dos braços]
const TRAIT := {
	"calmo": [0.0, 0.0, 0.9, 0.95],
	"explosivo": [2.5, -1.0, 1.25, 1.12],
	"showman": [-3.0, -4.0, 1.35, 1.10],
	"timido": [2.5, 4.0, 0.75, 0.86],
	"focado": [1.5, 1.5, 0.85, 1.0],
	"brincalhao": [-1.5, -2.0, 1.25, 1.08],
	"frio": [-1.0, 0.0, 0.7, 0.92],
	"emotivo": [0.5, -1.0, 1.1, 1.05],
}

var lean := 0.0          # tronco (rad)
var chin := 0.0          # cabeça (rad)
var sway := 1.0          # giro do peito e dos ombros
var swing := 1.0         # braços
var wide := 0.0          # braços afastados do corpo (rad): costas largas e gente pesada
var bend := 1.0          # cotovelo
var tilt := 0.0          # cabeça de lado (rad)
var uneven := 0.0        # diferença entre os dois braços
var cadence := 1.0      # frequência da passada para a mesma velocidade
var knee := 0.0          # subida da coxa e recuperação do calcanhar (rad)
var heel := 0.0
var arc := 0.0           # mão perto ou longe da linha central
var gesture_rate := 1.0
var openness := 0.5      # amplitude de gestos dirigidos à arquibancada
var _lag := 0.10           # atraso do cotovelo em relação ao ombro
var _recovery := 0.0       # abertura do joelho na recuperação da passada
var _roll := 0.0           # pronação do antebraço
var _breath_rate := 1.0
var _w := 0.0
var _br := 0.0
var _set := false


## Tira o jeito do perfil. Sem perfil (figurante, teste) fica tudo neutro.
func read(info: Dictionary, spec: Dictionary) -> void:
	_set = true
	if info.is_empty():
		return
	var rg := RandomNumberGenerator.new()
	rg.seed = int(info.get("visual", info.get("semente", 7))) + 1213
	var t: Array = TRAIT.get(str(info.get("traco", "calmo")), TRAIT["calmo"])
	var fat := float(spec.get("gordura", 0.25))
	var mus := float(spec.get("musculo", 0.6))
	lean = deg_to_rad(1.4 * float(t[0]) + rg.randfn(0.0, 1.6))
	chin = deg_to_rad(1.3 * float(t[1]) + rg.randfn(0.0, 1.5))
	sway = clampf(float(t[2]) + rg.randfn(0.0, 0.10), 0.6, 1.5)
	swing = clampf(float(t[3]) + rg.randfn(0.0, 0.07), 0.8, 1.25)
	wide = deg_to_rad(clampf(maxf(mus - 0.7, 0.0) * 14.0 + maxf(fat - 0.35, 0.0) * 16.0 + rg.randfn(0.0, 1.2), -2.0, 9.0))
	bend = clampf(rg.randfn(1.0, 0.07), 0.85, 1.15)
	tilt = deg_to_rad(rg.randfn(0.0, 1.4))
	uneven = rg.randfn(0.0, 0.05)
	_br = rg.randf()
	var frame: Dictionary = spec.get("porte", {})
	var prop := float(frame.get("pernas", 0.0)) / 0.018
	var quad := float(frame.get("quadriceps", 0.0))
	cadence = clampf(rg.randfn(1.0 - 0.014 * prop, 0.023), 0.95, 1.05)
	knee = deg_to_rad(clampf(rg.randfn(17.0 * quad, 2.9), -3.5, 6.5))
	heel = deg_to_rad(clampf(rg.randfn(1.5 * prop, 3.7), -5.0, 6.5))
	arc = deg_to_rad(rg.randf_range(-4.8, 4.8))
	gesture_rate = clampf(rg.randfn(0.69 + 0.31 * float(t[2]), 0.073), 0.84, 1.17)
	openness = clampf(rg.randf_range(0.04, 0.94) + 0.70 * (float(t[2]) - 1.0), 0.0, 1.0)
	_breath_rate = rg.randf_range(0.91, 1.12)
	_lag = rg.randf_range(0.05, 0.26)
	_recovery = deg_to_rad(rg.randf_range(-0.5, 3.2) + 3.5 * quad)
	_roll = deg_to_rad(rg.randf_range(-4.0, 8.0))


static func _x(p: Pose, b: int, a: float) -> void:
	p.q[b] = p.q[b] * Quaternion(Vector3.RIGHT, a)


## Na captura de corrida a mão da frente fica na cintura. Em velocidade de
## pista, o cotovelo abre atrás e fecha à frente. O ponto alto coincide com
## a subida da coxa oposta no próprio clipe, inclusive no passo espelhado.
func sprint(a: Athlete, speed: float, time := -1.0, mirrored := false) -> void:
	if time < 0.0:
		time = a.clip_t
		mirrored = a.mirror
	var k := smoothstep(2.3, 5.6, speed) * 0.94
	if k <= 0.001:
		return
	var p := a.pose
	var beat := TAU * (time / Clips.length("corrida") - 0.52)
	var chest := p.q[0] * p.q[1] * p.q[2]
	for s in 2:
		if a.held[s] or a.ik.has("mao_e" if s == 0 else "mao_d"):
			continue
		var sg := 1.0 if s == 0 else -1.0
		var sign_phase := sg if mirrored else -sg
		var drive := sign_phase * sin(beat)
		var flex := sign_phase * sin(beat - _lag)
		var return_speed := sign_phase * cos(beat - _lag)
		var sh := Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
		var upper := deg_to_rad(-9.0 + (38.0 + 3.0 * swing) * drive - 2.0 * return_speed)
		var elbow := deg_to_rad(84.0 + 17.0 * flex + 2.6 * return_speed)
		# O braço passa por fora das costelas e a mão volta perto da linha
		# do rosto, sem cruzar o peito. Punho acompanha o antebraço.
		var lift := Quaternion(Vector3.BACK, sg * deg_to_rad(1.6 + 1.2 * drive) * k)
		p.q[sh] = p.q[sh] * lift
		var q := Quaternion(Vector3.BACK, sg * deg_to_rad(6.5)) * Quaternion(Vector3.RIGHT, -upper)
		var fore := Quaternion(Vector3.RIGHT, -upper - elbow) * Quaternion(Vector3.BACK, -sg * (deg_to_rad(12.0 + 6.0 * drive) + arc * drive * 0.68))
		# A palma gira com o rádio. O pulso acompanha com atraso
		# maior no retorno do braço e não quebra ao inverter o sentido.
		fore *= Quaternion(Vector3.UP, sg * (_roll + 0.071 * drive))
		var wrist := Quaternion(Vector3.RIGHT, deg_to_rad(4.0 - 4.2 * return_speed)) * Quaternion(Vector3.BACK, sg * deg_to_rad(3.5 * flex))
		p.q[sh + 1] = p.q[sh + 1].slerp((chest * p.q[sh]).inverse() * q, k)
		p.q[sh + 2] = p.q[sh + 2].slerp(q.inverse() * fore, k)
		p.q[sh + 3] = p.q[sh + 3].slerp(wrist, k)


## Calcula a folga do tênis pelo tornozelo e pela ponta, sem uma segunda
## solução de IK. Preserva a direção do pé ao variar coxa e panturrilha.
func _stride(a: Athlete, w: float) -> void:
	var p := a.pose
	for s in 2:
		if a._lk_on[s] or a.ik.has("pe_e" if s == 0 else "pe_d"):
			continue
		var i := Bn.COXA_E if s == 0 else Bn.COXA_D
		var toe := Bn.DEDOS_PE_E + s
		var root := p.q[0]
		var thigh := root * p.q[i]
		var shin := thigh * p.q[i + 1]
		var foot := shin * p.q[i + 2]
		var h := p.hip.y * a.hip_h + (root * ((a.gp[i] as Vector3) - (a.gp[0] as Vector3))).y
		h += (thigh * ((a.gp[i + 1] as Vector3) - (a.gp[i] as Vector3))).y
		h += (shin * ((a.gp[i + 2] as Vector3) - (a.gp[i + 1] as Vector3))).y
		var tip := h + (foot * ((a.gp[toe] as Vector3) - (a.gp[i + 2] as Vector3))).y
		var gap := minf(h - (a.gp[i + 2] as Vector3).y, tip - (a.gp[toe] as Vector3).y)
		var free := smoothstep(0.048, 0.19, gap / a.hip_h) * w
		if free < 0.001:
			continue
		var front := smoothstep(-0.18, 0.62, (thigh * Vector3.DOWN).z)
		var flex := (thigh * Vector3.DOWN).angle_to(shin * Vector3.DOWN)
		var lift := -knee * front * free
		var curl := heel * (1.0 - 0.55 * front) * free * smoothstep(0.24, 0.82, flex) * (1.0 - smoothstep(2.22, 2.53, flex))
		_x(p, i, lift)
		var opening := _recovery * free * smoothstep(0.6, 1.65, flex) * (1.0 - 0.35 * front)
		p.q[i] = Quaternion(Vector3.BACK, opening if s == 0 else -opening) * p.q[i]
		_x(p, i + 1, curl)
		p.q[i + 2] = (root * p.q[i] * p.q[i + 1]).inverse() * foot


## O acervo mistura peitorais voltados para cima e inclinações muito
## grandes da coluna. Na corrida, a caixa torácica acompanha a bacia.
## Corrige a inclinação no espaço do atleta e preserva giro e balanço.
func _balance(p: Pose, speed: float, w: float) -> void:
	var stride := smoothstep(2.5, 8.0, speed)
	var target := deg_to_rad(6.5 + 4.0 * stride) + lean * 0.45
	var root := p.q[0]
	var spine := root * p.q[1]
	var axis := spine * Vector3.UP
	var pitch := atan2(axis.z, axis.y)
	var lower := clampf((target - pitch) * 0.69, -0.26, 0.32) * w
	spine = Quaternion(Vector3.RIGHT, lower) * spine
	p.q[1] = root.inverse() * spine
	var chest := spine * p.q[2]
	axis = chest * Vector3.UP
	pitch = atan2(axis.z, axis.y)
	var upper := clampf((target - pitch) * 0.84, -0.37, 0.62) * w
	chest = Quaternion(Vector3.RIGHT, upper) * chest
	p.q[2] = spine.inverse() * chest
	# Olhar à frente, sem torcer o pescoço para compensar uma curvatura
	# extrema da captura. O alvo explícito da modalidade vem depois.
	var neck := chest * p.q[3]
	axis = neck * Vector3.UP
	var head := clampf(-atan2(axis.z, axis.y), -0.27, 0.27) * w * 0.72
	p.q[3] = chest.inverse() * Quaternion(Vector3.RIGHT, head) * neck


## on: se o movimento de agora aceita o jeito (corrida, caminhada, espera); arms: quanto os braços estão livres;
## run: velocidade (m/s); tired, pant: 0 a 1.
func step(a: Athlete, dt: float, on: bool, arms: float, run: float) -> void:
	if not _set and not a.info.is_empty():
		read(a.info, a.spec)
	_w = move_toward(_w, 1.0 if on else 0.0, dt * 3.5)
	# Durante a queda a simulação assume os braços e o apoio das mãos.
	# Reaplicar o balanço da corrida sobre essas rotações pode inverter o ombro.
	if _w <= 0.0 or a.mode == 4 or not a._rise.is_empty():
		return
	var p := a.pose
	var w := smoothstep(0.0, 1.0, _w)
	var c := smoothstep(0.15, 0.85, a.cansaco) * w
	var still := 1.0 - smoothstep(1.0, 4.0, run)
	if on and run > 2.4 and not a.root_motion and a.overlay == "" and _set:
		_stride(a, w * smoothstep(2.4, 7.2, run) * (1.0 - 0.42 * c))
	# tronco: o cansado dobra para a frente e o queixo cai, mas o olhar procura o horizonte
	var fwd := lean * w + deg_to_rad(8.0 + 4.0 * still) * c
	_x(p, Bn.COLUNA, fwd * 0.45)
	_x(p, Bn.PEITO, fwd * 0.55)
	_x(p, Bn.PESCOCO, -fwd * 0.55 + chin * 0.5 * w)
	p.q[Bn.CABECA] = p.q[Bn.CABECA] * Quaternion(Vector3.RIGHT, chin * 0.5 * w + deg_to_rad(5.0) * c) * Quaternion(Vector3.BACK, tilt * w)
	# ombros: mais ou menos giro do peito
	var sk := 1.0 + (sway - 1.0) * w - 0.12 * c
	p.q[Bn.PEITO] = Quaternion.IDENTITY.slerp(p.q[Bn.PEITO], clampf(sk, 0.6, 1.5))
	# respiração: forte em quem cansou e parou
	var air := maxf(a.arfar, a.cansaco * 0.8)
	_br += dt * lerpf(0.27, 0.72, air) * _breath_rate
	var b := sin(_br * TAU) * (0.25 + air) * (0.35 + 0.65 * still) * w
	_x(p, Bn.PEITO, deg_to_rad(-2.4) * b)
	_x(p, Bn.PESCOCO, deg_to_rad(1.8) * b)
	var running := 0.0
	if on and not a.root_motion and arms > 0.0:
		running = smoothstep(1.7, 3.6, run) * w * arms
		if a.mode == 3:
			running *= smoothstep(0.15, 0.9, a._dv.y / maxf(0.1, a._dv.length()))
		if running > 0.001:
			_balance(p, run, running * (1.0 - 0.2 * c))
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var sh: int = Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
		p.q[sh] = p.q[sh] * Quaternion(Vector3.BACK, sg * deg_to_rad(2.4) * b - sg * deg_to_rad(3.0) * c)
		var k := w * arms
		if k < 0.01 or a.held[s] or a.ik.has("mao_e" if s == 0 else "mao_d"):
			continue
		var up: int = sh + 1
		var wrist := arc * k * sg * (1.0 - still)
		p.q[up + 2] = p.q[up + 2] * Quaternion(Vector3.UP, wrist)
		var g := 1.0 + (swing + uneven * sg - 1.0) * k * (1.0 - 0.48 * running) - 0.14 * c * arms
		p.q[up] = Quaternion(Vector3.BACK, sg * (wide * k + deg_to_rad(2.4) * running + deg_to_rad(4.0) * c * arms)) * Quaternion.IDENTITY.slerp(p.q[up], g)
		p.q[up + 1] = Quaternion.IDENTITY.slerp(p.q[up + 1], 1.0 + (bend - 1.0) * k - 0.10 * c * arms)
