class_name Manner
extends RefCounted
## O jeito de cada um: o mesmo movimento gravado sai diferente em cada corpo. Porte, traço e semente do atleta mudam a
## inclinação do tronco, o balanço dos braços e dos ombros e a cabeça; o cansaço dobra o corpo, derruba os braços e
## pesa na respiração. A perna livre varia no ar. Apoios, mãos presas a objetos e bola conservam seus alvos.

const Bn := preload("res://scripts/athlete/bones.gd")

## Ajustes relativos à pessoa. O mesmo estilo sobre dois corpos preserva as
## diferenças de proporção, traço e gesto. Zero mantém as fichas antigas.
const STYLES := {"":"Natural", "curto":"Passo curto", "aberto":"Passada ampla", "potencia":"Potência",
	"leve":"Leveza", "cadenciado":"Cadenciado", "vertical":"Tronco ereto", "baixo":"Centro baixo"}
const AXES := ["cadencia", "joelho", "calcanhar", "inclinacao", "ombros", "impulso", "cotovelo", "arco"]
const PRESETS := {
	"curto":      [ 1.0, -0.6, -0.3,  0.2, -0.6, -0.5,  0.4, -0.4],
	"aberto":     [-0.9,  0.8,  0.5,  0.0,  0.8,  0.6, -0.5,  0.6],
	"potencia":   [ 0.3,  1.0,  0.6,  0.9,  0.6,  1.0,  0.8,  0.2],
	"leve":       [ 0.7,  0.5,  1.0, -0.3, -0.3,  0.0, -0.3, -0.2],
	"cadenciado": [-0.5, -0.3, -0.1,  0.3,  0.8,  0.4, -0.6, -0.8],
	"vertical":   [-0.3,  0.1, -0.5, -1.0, -0.5, -0.4, -0.3,  0.1],
	"baixo":      [ 0.6, -0.8, -0.7,  0.9,  0.5, -0.6,  0.5,  0.8],
}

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
var _recovery_profile := Vector3.ZERO
var _oxygen := 0.0            # esforço breve ainda perceptível na pausa
var _rest_time := 0.0
var recovery := 0.0           # peso da expiração sobre a malha
var breath := 0.0             # fase usada nos ombros, peito e abdome
var _w := 0.0
var _br := 0.0
var _set := false
var _step_delta := 0.0
var _step_rate := 0.0
var _tracking := false
var _velocity := Vector3.ZERO
var _incline := Vector3.ZERO
var _incline_rate := Vector3.ZERO
var _cut_load := Vector2.ZERO
var _cut_rate := Vector2.ZERO
var _loaded := false


## Tira o jeito do perfil. Sem perfil (figurante, teste) fica tudo neutro.
func read(info: Dictionary, spec: Dictionary) -> void:
	_set = true
	_recovery_profile = Vector3.ZERO
	_oxygen = 0.0
	_rest_time = 0.0
	recovery = 0.0
	breath = 0.0
	if info.is_empty():
		return
	# Taxa de entrada, taxa de dissipação e inclinação máxima da pausa.
	# O arremesso é breve. A suspensão e a escalada acumulam carga por mais tempo.
	var discipline := Person.Physique.discipline(str(info.get("modalidade", "")), str(info.get("prova_id", "")))
	match discipline:
		"peso", "arremesso", "dardo": _recovery_profile = Vector3(5.8, 0.52, 7.0)
		"ginastica", "escalada", "ritmica": _recovery_profile = Vector3(1.9, 0.29, 5.2)
		"trampolim", "saltos", "altura", "saltos_pista": _recovery_profile = Vector3(3.1, 0.61, 3.5)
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
	var motion: Dictionary = spec.get("movimento", {})
	if not motion.is_empty():
		_signature(motion)


func _signature(motion: Dictionary) -> void:
	var base: Array = PRESETS.get(str(motion.get("estilo", "")), [])
	var values := PackedFloat32Array()
	for i in AXES.size():
		var bias := float(base[i]) if not base.is_empty() else 0.0
		var trim := clampf(float(motion.get(AXES[i], 0.0)), -1.0, 1.0)
		values.append(lerpf(0.8 * bias, signf(trim), absf(trim)))
	if values.count(0.0) == values.size():
		return
	cadence = clampf(cadence + 0.048 * values[0], 0.93, 1.07)
	knee = clampf(knee + deg_to_rad(5.0) * values[1], -0.11, 0.15)
	heel = clampf(heel + deg_to_rad(6.0) * values[2], -0.14, 0.16)
	lean = clampf(lean + deg_to_rad(4.5) * values[3], -0.14, 0.17)
	sway = clampf(sway + 0.29 * values[4], 0.6, 1.5)
	swing = clampf(swing + 0.19 * values[5], 0.78, 1.28)
	bend = clampf(bend + 0.14 * values[6], 0.82, 1.19)
	arc = clampf(arc + deg_to_rad(5.0) * values[7], -0.14, 0.14)


## A caminhada gravada vem de queixo no peito. Quem anda olha uns metros à frente: o pescoço e a cabeça dividem o que falta.
func _olha(p: Pose, w: float) -> void:
	if w <= 0.01:
		return
	var tronco := p.q[0] * p.q[1] * p.q[2]
	var baixo := asin(clampf(-(tronco * p.q[3] * p.q[4] * Vector3.BACK).y, -1.0, 1.0)) - deg_to_rad(7.0) - chin * 0.5
	if baixo > 0.0:
		_x(p, Bn.PESCOCO, -minf(baixo, 0.8) * 0.45 * w)
		_x(p, Bn.CABECA, -minf(baixo, 0.8) * 0.55 * w)


static func _x(p: Pose, b: int, a: float) -> void:
	p.q[b] = p.q[b] * Quaternion(Vector3.RIGHT, a)


## Fase da maior separação dos joelhos com o direito à frente.
## Medida no primeiro harmônico do ciclo, antes de travar o pé.
const LEFT_SWING := {"andar": 0.47, "corrida_leve": 0.15, "corrida": 0.315}


## A escápula acompanha a extensão e o braço compensa a rotação da passada.
## Referências de movimento: PMC4899390 e PMC11929735. Os ângulos são
## ajustes para este esqueleto, cuja pose de repouso já abre os cotovelos.
func sprint(a: Athlete, speed: float, time := -1.0, mirrored := false, cycle := "corrida") -> void:
	if time < 0.0:
		time = a.clip_t
		mirrored = a.mirror
	var k := 0.96 * smoothstep(1.45, 2.90, speed)
	if k <= 0.001:
		return
	var beat := TAU * (time / Clips.length(cycle) - float(LEFT_SWING[cycle]) + 0.030)
	_tracking = false
	_pump(a, speed, cos(beat), -sin(beat), k, mirrored, 0.0)


## A busca de passadas troca de trecho ao frear ou mudar de direção.
## A fase dos braços vem dos joelhos, sem iniciar outro relógio.
func field_stride(a: Athlete, dt: float) -> void:
	var speed := a._dv.length()
	if dt <= 0.0 or speed < 0.65:
		_tracking = false
		return
	var p := a.pose
	var direction := Vector3(a._dv.x, 0.0, a._dv.y).normalized()
	var left := p.q[0] * p.q[Bn.COXA_E] * Vector3.DOWN
	var right := p.q[0] * p.q[Bn.COXA_D] * Vector3.DOWN
	var spread := lerpf(0.50, 1.19, smoothstep(1.4, 7.8, speed))
	var step := clampf((right - left).dot(direction) / spread, -1.0, 1.0)
	var rate := (step - _step_delta) / (dt * TAU * clampf(1.25 + 0.14 * speed, 1.25, 2.4))
	_step_rate = lerpf(_step_rate, clampf(rate, -1.0, 1.0), 1.0 - exp(-dt * 28.0)) if _tracking else 0.0
	_step_delta = step
	# O comando pode inverter em um quadro. O quadril precisa carregar o
	# apoio antes de devolver o peso, mesmo se o analógico já voltou.
	var target := Vector2(clampf((speed - a._dw.dot(a._dv.normalized())) / 5.0, 0.0, 1.0),
		clampf(a._dturn * 0.38 + direction.x * 0.59, -1.0, 1.0))
	if not _tracking or dt > 0.085:
		_cut_load = target
		_cut_rate = Vector2.ZERO
	else:
		var response := (32.0 if a._lk_on[0] or a._lk_on[1] else 23.0) * cadence
		var offset := _cut_load - target
		var momentum := _cut_rate + response * offset
		var damp := exp(-response * dt)
		_cut_load = target + (offset + momentum * dt) * damp
		_cut_rate = (_cut_rate - response * momentum * dt) * damp
	_tracking = true
	var brake := _cut_load.x
	var cut := _cut_load.y
	var forward := smoothstep(-0.24, 0.90, direction.z)
	var weight := smoothstep(0.85, 2.62, speed) * lerpf(0.49, 0.95, forward)
	var amplitude := lerpf(0.46, 1.0, forward) * (1.0 - 0.30 * brake)
	_pump(a, speed, step * amplitude, _step_rate * amplitude, weight, false, cut)
	# A base desce antes do giro. O peito mantém o alvo à vista.
	var crouch := (brake * 0.035 + absf(cut) * 0.018) * weight
	p.hip.y -= crouch
	p.q[Bn.COLUNA] = Quaternion(Vector3.UP, cut * 0.064 * weight) * p.q[Bn.COLUNA]
	p.q[Bn.PEITO] = Quaternion(Vector3.UP, cut * 0.046 * weight) * p.q[Bn.PEITO]
	p.q[Bn.PESCOCO] = Quaternion(Vector3.UP, -cut * 0.085 * weight) * p.q[Bn.PESCOCO]


func _pump(a: Athlete, speed: float, phase: float, rate: float, k: float, mirrored: bool, cut: float) -> void:
	var p := a.pose
	var sprinting := smoothstep(2.4, 10.8, speed / clampf(a.hip_h, 0.85, 1.12))
	var tired := smoothstep(0.26, 1.0, a.cansaco)
	var chest := p.q[0] * p.q[1] * p.q[2]
	for s in 2:
		if a.held[s] or a.ik.has("mao_e" if s == 0 else "mao_d"):
			continue
		var sg := 1.0 if s == 0 else -1.0
		var sign_phase := -sg if mirrored else sg
		var drive := sign_phase * phase
		var flex := sign_phase * (phase * cos(_lag) - rate * sin(_lag))
		var velocity := sign_phase * (rate * cos(_lag) + phase * sin(_lag))
		var sh := Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
		# No trote, mãos baixas e recuperação curta. No tiro, antebraço
		# abre na passagem junto ao quadril e reage no fim do recuo.
		var arc_size := lerpf(27.0, 54.0, sprinting) * (1.0 - 0.105 * tired)
		var upper := deg_to_rad(-19.0 + (arc_size + 4.0 * (swing - 1.0)) * drive - 2.8 * velocity)
		var elbow := deg_to_rad(87.0 + lerpf(9.0, 17.0, sprinting) * flex + 4.7 * velocity + 5.0 * drive * drive)
		# Protração da clavícula à frente, retração atrás. A elevação
		# pequena nos extremos mantém o pescoço solto na passagem.
		var reach := deg_to_rad(lerpf(3.0, 7.8, sprinting)) * (drive + 0.13 * velocity)
		var lift := deg_to_rad(1.2 + 2.1 * drive * drive + 0.8 * drive)
		p.q[sh] = p.q[sh] * Quaternion(Vector3.UP, -sg * reach * k) * Quaternion(Vector3.BACK, sg * lift * k)
		# O braço externo se abre na curva e contrabalança o quadril.
		var opening := deg_to_rad(2.8 - 1.6 * drive + 13.0 * maxf(-sg * cut, 0.0))
		var q := Quaternion(Vector3.BACK, sg * opening) * Quaternion(Vector3.RIGHT, -upper)
		# Perto do quadril, o cotovelo deixa espaço para a mão. Na
		# subida, os dedos se aproximam do esterno sem cruzar a linha.
		var inward := deg_to_rad(13.0 + 9.5 * drive) + arc * drive * 0.66
		var fore := Quaternion(Vector3.BACK, sg * opening * absf(cut)) * Quaternion(Vector3.RIGHT, -upper - elbow) * Quaternion(Vector3.BACK, -sg * inward)
		fore *= Quaternion(Vector3.UP, sg * (_roll + 0.071 * drive))
		var wrist := Quaternion(Vector3.RIGHT, deg_to_rad(3.0 - 4.2 * velocity)) * Quaternion(Vector3.BACK, sg * deg_to_rad(3.5 * flex))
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


## Nas arrancadas e cortes, o tronco se inclina na direção da aceleração.
## A referência é a quadra: virar só a cabeça ou trocar de orientação
## correndo reto não introduz força lateral. O pé que apoia já permite
## empurrar, no balanço permanece principalmente o embalo anterior.
func _transfer(a: Athlete, dt: float, active: bool, freedom: float) -> void:
	if not active or a.inertia._n < 2 or dt > 0.075:
		_loaded = false
		_incline = Vector3.ZERO
		_incline_rate = Vector3.ZERO
		return
	if dt <= 0.0001:
		return
	var basis := a.global_basis if a.is_inside_tree() else a.basis
	var speed := basis * Vector3(a._dv.x, 0.0, a._dv.y) if a.mode == 3 else a._nv
	speed.y = 0.0
	var acc := (speed - _velocity) / dt if _loaded else Vector3.ZERO
	_velocity = speed
	_loaded = true
	var load := 1.0 if a._lk_on[0] or a._lk_on[1] else 0.42
	var goal := acc.limit_length(14.0) * (0.012 * load * (1.0 - 0.17 * a.cansaco))
	# Mola criticamente amortecida em tempo contínuo. A desaceleração
	# inclina no sentido contrário sem reiniciar a passada nem a guarda.
	var omega := 24.0 * cadence
	var offset := _incline - goal
	var momentum := _incline_rate + offset * omega
	var decay := exp(-omega * dt)
	_incline = goal + (offset + momentum * dt) * decay
	_incline_rate = (_incline_rate - momentum * omega * dt) * decay
	var angle := _incline.length() * freedom
	if angle < 0.0002:
		return
	var axis := basis.inverse() * Vector3.UP.cross(_incline)
	var turn := Quaternion(axis.normalized(), angle)
	var q := a.pose.q
	var root := q[Bn.RAIZ]
	q[Bn.COLUNA] = root.inverse() * turn * root * q[Bn.COLUNA]
	var chest := root * q[Bn.COLUNA] * q[Bn.PEITO]
	# O labirinto estabiliza o olhar, o alvo explícito de IK vem depois.
	var counter := Quaternion.IDENTITY.slerp(turn.inverse(), 0.74)
	q[Bn.PESCOCO] = chest.inverse() * counter * chest * q[Bn.PESCOCO]


## A força isométrica já chega por strain e o giro dos membros por esforco.
## A pausa aparece quando o gesto acabou e o corpo inteiro está livre.
## A memória não depende da posição do atleta no mundo nem altera o fôlego da prova.
func _recover(a: Athlete, dt: float, available: bool, run: float) -> void:
	var rest := available and a.mode == 0 and a.clip == "parado" and not a._showing and run < 0.65
	if rest:
		rest = a.ik.is_empty() and a.layers.is_empty() and a.overlay == "" and a.emo_w < 0.01 and a.emo == "" and a.arfar <= 0.01
	var target := 0.0
	if not a._showing and a.mode != 4 and a._rise.is_empty() and (a.mode != 0 or a.clip != "parado"):
		target = smoothstep(0.18, 0.94, maxf(a.esforco, a.strain))
	var rate := _recovery_profile.x if target > _oxygen else _recovery_profile.y
	_oxygen = lerpf(_oxygen, target, 1.0 - exp(-dt * rate))
	_rest_time = _rest_time + dt if rest else 0.0
	recovery = _oxygen * smoothstep(0.0, 0.24, _rest_time) * (1.0 - smoothstep(0.35, 0.95, a.cansaco))
	if recovery < 0.001:
		recovery = 0.0
		return
	# O ar sai primeiro com a descida dos ombros. O novo ciclo enche
	# o peito rápido e solta o ar mais devagar. O ritmo cai com a carga.
	var phase := fposmod(_rest_time * 0.29 * _breath_rate + 0.36 * (1.0 - exp(-_rest_time * 1.9)) + 0.31, 1.0)
	breath = 2.0 * smoothstep(0.0, 0.35, phase) * (1.0 - smoothstep(0.40, 0.95, phase)) - 1.0


## on: se o movimento de agora aceita o jeito (corrida, caminhada, espera); arms: quanto os braços estão livres;
## run: velocidade (m/s); tired, pant: 0 a 1.
func step(a: Athlete, dt: float, on: bool, arms: float, run: float) -> void:
	if not _set and not a.info.is_empty():
		read(a.info, a.spec)
	_w = move_toward(_w, 1.0 if on else 0.0, dt * 3.5)
	var available: bool = on and not a.root_motion and not a.held[0] and not a.held[1] and not a.flinch.on
	if _recovery_profile.x > 0.0:
		_recover(a, dt, available, run)
	_transfer(a, dt, available and (a.mode == 3 or Athlete.LOCO.has(a.clip)), _w * arms)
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
	if recovery > 0.0:
		fwd += deg_to_rad(_recovery_profile.z) * recovery * w * (0.80 - 0.20 * breath)
	_x(p, Bn.COLUNA, fwd * 0.45)
	_x(p, Bn.PEITO, fwd * 0.55)
	_x(p, Bn.PESCOCO, -fwd * 0.55 + chin * 0.5 * w)
	p.q[Bn.CABECA] = p.q[Bn.CABECA] * Quaternion(Vector3.RIGHT, chin * 0.5 * w + deg_to_rad(5.0) * c) * Quaternion(Vector3.BACK, tilt * w)
	if on and run > 0.3:
		_olha(p, w * (1.0 - 0.55 * c) * (1.0 - smoothstep(2.4, 4.0, run)))
	# ombros: mais ou menos giro do peito
	var sk := 1.0 + (sway - 1.0) * w - 0.12 * c
	p.q[Bn.PEITO] = Quaternion.IDENTITY.slerp(p.q[Bn.PEITO], clampf(sk, 0.6, 1.5))
	# respiração: forte em quem cansou e parou
	var air := maxf(a.arfar, a.cansaco * 0.8)
	_br += dt * lerpf(0.27, 0.72, air) * _breath_rate
	var b := sin(_br * TAU) * (0.25 + air) * (0.35 + 0.65 * still) * w
	if recovery > 0.0:
		b = lerpf(b, 1.35 * breath * w, recovery)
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
