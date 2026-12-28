class_name HumanAnimator
extends RefCounted
## Animação procedural do corpo gerado pelo HumanBuilder. Cada pose é uma função do tempo que dá a
## rotação de cada osso (e o deslocamento/rotação do quadril); a troca de pose é uma transição
## suave. O andar e a corrida usam fase ligada à velocidade (o pé não escorrega), com balanço de
## quadril, contra-rotação do tronco e braços. Poses de cena (sentar, deitar, banho, comer, mirar,
## socar, binóculo, celular...) usam os mesmos ossos. Tudo parametrizado para crescer fácil:
## uma pose nova é só mais um "match". Por cima (ou no lugar) da conta entram os movimentos gravados
## de MotionClips: data/movimentos.json diz que clipe cada pose, passo e gesto usa. As pernas de
## quem anda, espera ou senta continuam na conta, porque é ela que prende a sola no chão.

const B = preload("res://scripts/actors/human_builder.gd")

var sk: Skeleton3D
var j: Dictionary
var H := 1.72
var pose := "em_pe"
var speed := 0.0               # m/s (para o ciclo de passos)
var _moto: Dictionary = {}
var _moto_speed := 0.0
var _moto_steer := 0.0
var _wheel_center := Vector3.ZERO
var _wheel_grip := 0.175      # raio do aro onde as mãos ficam
var wheel_turn := 0.0         # quanto o volante está virado (rad, + = esquerda); as mãos vão junto
var _car_foot_z := 0.0
var _car_recline := 0.0
var _door_side := 1
var _door_seated := 0.0
var _door_reach := 0.0
var _door_lean := 0.0
var _mount_gap := 0.0
var _door_hands := {}
var _door_force := 0.0
var _door_driver := false
var seat_h := 0.46             # altura do assento quando sentado
var lie_h := 0.58              # altura do colchão quando deitado
var look := 0.0                # giro da cabeça (rad)
var pedestrian := false        # habilitado pelo NpcBody nas rotinas de rua dos adultos
var turn := 0.0                # rumo da próxima curva em relação ao corpo, em radianos
var dodge := 0.0               # desvio de ombro ao passar por alguém: -1 (esquerda) a 1 (direita)
var fight_style := ""
var fight_guard := ""
var fight_move := ""
var fight_phase := 0.0
var action := ""               # ação curta por cima da pose (soco, aceno)
var action_t := 0.0
var action_side := 1.0         # de que lado veio o golpe (cambalear, esbarrao)
var action_len := 0.6
## Arma na mão (GDD cap. 4.2): empunhadura da ficha ("pistola", "revolver", "fuzil", "smg",
## "espingarda", "faca", "facao", "machado", "machado_curto", "taco", "duas_maos_peso",
## "motosserra", "arremesso", "spray", "punho"); "" = mãos livres.
var hold := ""
var aiming := false
var aim_pitch := 0.0           # graus (+ = mira para cima)
var recoil := 1.0              # força do coice da arma atual (escala da ficha)
var limp := 0.0                # 0..1: perna ferida (manca)
var arm_hurt := 0.0            # 0..1: braço ferido (a mira treme)

## Duração das ações curtas por cima da pose (s).
const ACTION_LEN := {"olhar_faixa": 0.88, "recuo_faixa": 0.69, "agradecer_faixa": 0.78,
	"soco": 0.6, "cambalear": 0.6, "aceno": 0.6, "disparo": 0.18, "bombear": 0.55,
	"ferrolho": 0.8, "recarregar": 2.0, "corte": 0.5, "estocada": 0.38, "golpe_duplo": 0.85,
	"arremessar": 0.7, "serrar": 0.3, "reacao_cabeca": 0.5, "reacao_peito": 0.55, "reacao_barriga": 0.8,
	"reacao_costas": 0.55, "reacao_braco": 0.5, "reacao_perna": 0.7, "destravar": 0.9}
var t := 0.0
var pose_t := 0.0              # tempo desde que a pose atual começou (levantar, debruçar)
var lean_h := 1.0              # altura do apoio ao debruçar (parapeito, balcão)
var lean_off := 0.0            # quanto o quadril vai para a frente (+) ou para trás (-) até o apoio
## Bicicleta, skate e surf (ver BikeRide, SkateRide, SurfRide): quem anda põe aqui o estado.
var crank := 0.0               # ângulo do pedivela (rad); 0 = pedal esquerdo embaixo
var ride_bb := Vector3(0, 0.3, 0.15)   # movimento central no corpo (y, z) e raio do pedivela em x
var crank_r := 0.17
var bars := Vector3(0, 0.94, 0.58)     # pegada do guidão no corpo (y, z); x = meia largura
var ride_crouch := 0.0         # 0..1 o quanto dobra os joelhos (skate, surf, bike em pé)
var ride_lean := 0.0           # graus de inclinação do tronco para dentro da curva
var push_phase := 0.0          # 0..1 ciclo da remada do skate ou da braçada na prancha
var working := false           # agachado trabalhando (consertar) e não só escondido
var carrying := false          # segura um objeto com as duas mãos
var _rule: Dictionary = {}     # regra da pose em data/movimentos.json
var _mode := ""
var _clip: MotionClips.Clip
var _clip_t := 0.0
var _clip_rate := 1.0
var _clip_for := INF           # quanto dura antes de escolher outro
var _picks := 0
var _spoke := false
var _by_talk := false          # a regra tem clipes próprios para quem fala
var _seed := 0
var _enter: MotionClips.Clip   # sentar-se, antes da pose sentada
var _act: MotionClips.Clip     # gesto gravado
var _act_mode := ""
var _walk_clip: MotionClips.Clip
var _run_clip: MotionClips.Clip
var _surge := 0.0              # aceleração suavizada (m/s²): o corpo pende ao arrancar e ao frear
var _surge_speed := 0.0
var _wait_n := 0
var _wait_legs: Array = []
var _wait_root := Vector3.ZERO
var _wait_weight := 0.0
var _hands := Vector2.ZERO     # mão esquerda e direita: 0 solta, 1 punho
var _phase := 0.0
var _run := 0.0
var _stride := 1.3
var _stride_speed := -1.0
var _adjusting_stride := false
var _last_ground := Vector3.INF
var _grade := 0.0
var _slope := 0.0
var _sneaking := false
var _stance := 0.58
var _footprints: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _offsets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _planted := false
var _street_motion := false
const UPRIGHT := ["em_pe", "andar", "correr", "em_pe_falando", "conversar", "escutar", "celular"]
const SEATS := ["sentado", "sentado_mesa", "sentar_falando", "comer"]
const ENTER_RATE := 1.35       # o clipe de sentar roda um pouco mais rápido
const LEAVE_RATE := 1.25
const STREET_ACTIONS := ["", "olhar_faixa", "recuo_faixa", "agradecer_faixa"]
var _speed_scale := 1.0
var _age := 0.0
var _style := 1.0
var _ankle := 0.07
var _reach := 0.83
var _ankle_x := 0.08
var _rest_dx := 0.0
var _left_hip := Vector3.ZERO
var _right_hip := Vector3.ZERO
var _knee_at: Array[Vector3] = []
var _ankle_at: Array[Vector3] = []
var _heel := Vector3.ZERO
var _toe := Vector3.ZERO
var _thigh := 0.41
var _a2 := 0.0
var _b2 := 0.0
var _twice_ab := 0.0
var _rest_thigh := 0.0
var _rest_shin := 0.0
var _blend := 1.0
var _fade := 0.25
var _from_rot: Array = []
var _from_root := Vector3.ZERO
var _cur_rot: Array = []
var _cur_root := Vector3.ZERO
var _rest_root := Vector3.ZERO
var _var := 0.0                # variação pessoal (cada um mexe um pouco diferente)
## Rosto e mãos (camada por cima da pose): piscar, olhar, falar, sorriso e mão fechada.
var mouth := -1.0              # boca aberta pela voz que toca (0 a 1); -1 = mexe sozinha ao falar
var talking := false           # mexe a boca (além das poses de conversa)
var smile := 0.0               # -1 (bravo/triste) .. 1 (sorriso)
var face_on := true            # longe da câmera dá para desligar
## Nível de detalhe (quem chama escolhe pela distância e pela tela): 0 = todo quadro, com rosto e
## dedos; 1 = todo quadro, sem rosto; 2 = a cada 2 quadros; 3 = a cada 3; 4 = fora da tela, a cada
## 8. O tempo dos quadros pulados é somado, então passo, fala e ação não atrasam.
var lod := 0
const LOD_EVERY := [1, 1, 2, 3, 8]
const CALM := ["em_pe", "em_pe_falando", "conversar", "escutar", "celular", "telefone", "em_pe_usando", "cozinhar", "trabalhar",
	"sentado", "sentado_mesa", "sentar_falando", "sentado_alto", "comer", "deitado", "dormir", "reclinado", "encostado", "debrucado"]
## Tempo mínimo entre duas poses em cada nível: num monitor rápido, quem está longe não precisa
## de 144 poses por segundo.
const LOD_WAIT := [0.0, 0.0125, 0.025, 0.04, 0.1]
## Sem rosto, a camada do rosto e das mãos ainda roda quando a mão fecha (arma, soco, volante,
## guidão) ou o corpo está caído (olho fechado).
const HAND_POSES := ["brigar", "guarda", "car_transition", "montar", "car_driver", "dirigir", "pedalar", "pedalar_em_pe", "bike_parado", "moto", "moto_parada", "garupa",
	"morto", "morto_brucos", "desmaiado", "dormir", "deitado_dormindo", "agonia"]
var _lod_acc := 0.0
var _lod_n := 0
var _face_rested := true       # rosto voltou ao neutro quando a camada do rosto desligou
var _mouth_shown := 0.0        # último valor de boca aberta mandado ao shader
var _blink_in := 2.0
var _blink_t := -1.0
var _gaze := Vector2.ZERO
var _gaze_to := Vector2.ZERO
var _gaze_in := 1.0
const GRIP_ANGLES := [62.0, 78.0, 48.0]
var _grip := 0.0
var _jaw := 0.0
var _hand_a: Array = [Vector3.BACK, Vector3.BACK]
var _thumb_a: Array = [Vector3.BACK, Vector3.BACK]
var _face_rest: Dictionary = {}


func setup(skeleton: Skeleton3D, proportions: Dictionary, seed_v: int) -> void:
	sk = skeleton
	_mouth_shown = 0.0
	j = proportions
	H = float(j.get("H", 1.72))
	_rest_root = sk.get_bone_rest(B.RAIZ).origin
	_var = float(seed_v % 1000) / 1000.0
	t = _var * 10.0
	# As dimensões não mudam durante a caminhada. Mede uma vez no esqueleto
	# de cada pessoa, inclusive o pequeno avanço do joelho em repouso.
	_left_hip = sk.get_bone_rest(B.COXA_E).origin
	_right_hip = sk.get_bone_rest(B.COXA_D).origin
	var u := sk.get_bone_rest(B.CANELA_E).origin
	var v := sk.get_bone_rest(B.PE_E).origin
	_ankle = (_rest_root + _left_hip + u + v).y
	_knee_at = [u, sk.get_bone_rest(B.CANELA_D).origin]
	_ankle_at = [v, sk.get_bone_rest(B.PE_D).origin]
	_heel = Vector3(0, -_ankle, -0.029 * H)
	_toe = Vector3(0, -_ankle, 0.11 * H)
	_rest_dx = u.x + v.x
	_ankle_x = _left_hip.x + _rest_dx
	_rest_thigh = atan2(u.z, -u.y)
	_rest_shin = atan2(v.z, -v.y)
	_a2 = maxf(u.y * u.y + u.z * u.z, 0.0001)
	_b2 = maxf(v.y * v.y + v.z * v.z, 0.0001)
	_thigh = sqrt(_a2)
	_twice_ab = 2.0 * _thigh * sqrt(_b2)
	_reach = _thigh + sqrt(_b2)
	_speed_scale = sqrt(0.84 / _reach)
	_age = float(j.get("old", 0.0))
	_style = 0.97 + _var * 0.06 - _age * 0.10
	_phase = _var
	_cur_rot.resize(B.Bn.MAIN)
	_from_rot.resize(B.Bn.MAIN)
	for i in _cur_rot.size():
		_cur_rot[i] = Quaternion.IDENTITY
		_from_rot[i] = Quaternion.IDENTITY
	_blink_in = 1.0 + _var * 4.0
	_seed = absi(seed_v)
	MotionClips.warm()
	_pick_steps()
	_pick_clip()
	_lod_n = seed_v % 8            # espalha quem pula quadro (não todo mundo no mesmo quadro)
	if j.has("child_w"):
		var g := B.joint_positions(j)
		for k in 2:
			var hj: Dictionary = B.Hand.joints(j, g, 1 if k == 0 else -1)
			var hf: Dictionary = hj["frame"]
			_hand_a[k] = hf["A"] as Vector3
			var dt: Vector3 = ((hj["f"] as Array)[0]["d"] as Array)[0]
			_thumb_a[k] = dt.cross(-(hf["Nd"] as Vector3) - (hf["A"] as Vector3) * 0.6).normalized()
	for b: int in [B.Bn.BOCA_E, B.Bn.BOCA_D, B.Bn.SOBRANCELHA_E, B.Bn.SOBRANCELHA_D]:
		if b < sk.get_bone_count():
			_face_rest[b] = sk.get_bone_rest(b).origin


## O mesmo ajuste para jogador e pedestres. As medidas do esqueleto permanecem
## em metros. O banco abaixa no trilho e o encosto reclina para quem é alto.
func _fit_car(st: Dictionary) -> void:
	var hip := float(j.get("hip", H * 0.527))
	var torso := H - hip
	var ceiling := float(st["ceiling"])
	var height := float(st["h"])
	var hip_y := height + H * 0.055
	var room := ceiling - hip_y
	var drop := clampf(torso - room, 0.0, minf(0.095, height - 0.075))
	seat_h = height - drop
	_car_recline = clampf(rad_to_deg(acos(clampf((room + drop) / torso, 0.0, 1.0))), float(st.get("recline_min", 8.0)), float(st.get("recline_max", 28.0)))
	_car_foot_z = float(st["foot_z"])
	_wheel_center = st.get("wheel_center", Vector3.ZERO)
	_wheel_grip = float(st.get("wheel_r", 0.175))
	speed = 0.0


func sit_in_car(st: Dictionary) -> void:
	_fit_car(st)
	set_pose("car_driver" if st["papel"] == "motorista" else "car_passenger")
	# A transição a partir da pose em pé atravessaria o teto.
	_blend = 1.0


## Piloto ou garupa: `st` é o lugar do MotoBuilder (manoplas, pedaleiras e inclinação do tronco).
## Parado, o pé esquerdo vai ao chão; andando, o corpo acompanha a curva e baixa com a velocidade.
func ride_moto(st: Dictionary, moto_speed: float, steer_angle: float, blend := 0.2) -> void:
	_moto = st["moto"]
	seat_h = float(st["h"])
	_moto_speed = absf(moto_speed)
	_moto_steer = steer_angle
	speed = 0.0
	if String(st["papel"]) != "motorista":
		set_pose("garupa", blend)
	else:
		set_pose("moto" if _moto_speed > 1.2 else "moto_parada", blend)


## É o percurso pela porta que marca o tempo. Na saída, percorre as mesmas
## etapas ao contrário, mantendo o banco ajustado à altura deste ocupante.
## `lean`: tronco debruçado (graus). `hands`: mão (1 esquerda, -1 direita) -> [pulso, direção dos
## dedos, lado do polegar, peso, para onde o cotovelo dobra], no espaço do corpo.
func car_transition(st: Dictionary, side: float, seated: float, reach: float, force: float, lean := 0.0, hands := {}) -> void:
	_fit_car(st)
	_door_lean = lean
	_door_hands = hands
	_door_driver = st["papel"] == "motorista"
	_door_side = 1 if side >= 0.0 else -1
	_door_seated = clampf(seated, 0.0, 1.0)
	_door_reach = clampf(reach, 0.0, 1.0)
	_door_force = clampf(force, 0.0, 1.0)
	set_pose("car_transition")
	_blend = 1.0


## Montar na moto (0 em pé ao lado, 1 no selim) vindo de `side`; `gap`: metros até o meio da moto.
func mount_moto(st: Dictionary, side: float, seated: float, lean: float, hands: Dictionary, gap: float) -> void:
	_moto = st["moto"]
	seat_h = float(st["h"])
	_moto_speed = 0.0
	_moto_steer = 0.0
	_door_side = 1 if side >= 0.0 else -1
	_door_seated = clampf(seated, 0.0, 1.0)
	_door_lean = lean
	_door_hands = hands
	_mount_gap = absf(gap)
	speed = 0.0
	set_pose("montar")
	_blend = 1.0


## O esqueleto novo pode ter outras proporções. Mantém o ritmo e as
## pegadas da pessoa, mas usa as medidas novas ao resolver os joelhos.
func resume_walk(previous: HumanAnimator) -> void:
	pedestrian = true
	t = previous.t
	pose_t = previous.pose_t
	turn = previous.turn
	speed = previous.speed
	_phase = previous._phase
	_run = previous._run
	_stride = previous._stride
	_stride_speed = previous._stride_speed
	_adjusting_stride = true
	_grade = previous._grade
	_last_ground = previous._last_ground
	_footprints.assign(previous._footprints)
	_offsets.assign(previous._offsets)
	_planted = previous._planted
	_blend = 1.0


func set_pose(p: String, fade := 0.25) -> void:
	if p == pose:
		return
	# As duas velocidades já se misturam em _advance_gait. Interpolar os ossos
	# a partir da pose congelada interromperia o apoio do pé durante a troca.
	if (p == "andar" and pose == "correr") or (p == "correr" and pose == "andar"):
		pose = p
		return
	_last_ground = Vector3.INF
	_grade = 0.0
	_slope = 0.0
	_stride_speed = -1.0
	if pose.begins_with("skate") or pose.begins_with("surf") or pose in ["vigiar", "em_pe_vigia", "celular", "encostado", "debrucado"]:
		look = 0.0
	_from_rot.assign(_cur_rot)
	_from_root = _cur_root
	var stood := pose in UPRIGHT and fade > 0.05 and lod <= 1
	pose = p
	pose_t = 0.0
	# agachar e levantar mexem o corpo todo: em 0,2 s pareceria um pulo
	_fade = maxf(fade, 0.45 if fade > 0.05 and (p == "agachado" or _mode == "corpo") else 0.01)
	_blend = 0.0
	_picks = 0
	_pick_clip()
	_enter = MotionClips.clip("sentar") if stood and p in SEATS else null


## Troca de pose partindo de uma pose dada de fora (a do ragdoll quando ele desliga), para o
## corpo sair da física e entrar na animação sem pular.
func set_pose_from(p: String, rots: Array, root: Vector3, fade := 0.4) -> void:
	pose = p
	pose_t = 0.0
	for i in B.Bn.MAIN:
		_from_rot[i] = rots[i]
		_cur_rot[i] = rots[i]
	_from_root = root
	_cur_root = root
	_fade = maxf(fade, 0.01)
	_blend = 0.0
	_enter = null
	_picks = 0
	_pick_clip()


## O corpo andou `off` no chão sem a pose mudar de lugar (fim do levantar): desconta do quadril.
func shift_root(off: Vector3) -> void:
	_from_root -= off
	_cur_root -= off


## Duração das poses que acabam sozinhas.
static func pose_length(p: String) -> float:
	return {"levantar_costas": 1.7, "levantar_brucos": 1.9, "levantar_assento": 0.86}.get(p, 0.0)


## Onde o quadril termina no chão (frente do corpo) ao fim de uma pose de levantar.
static func getup_offset(p: String, H: float) -> float:
	return {"levantar_costas": 0.26 * H, "levantar_brucos": -0.06 * H}.get(p, 0.0)


## `side` (cambalear, esbarrao): de que lado veio o golpe, 1 = esquerda (+X), -1 = direita.
## `length`: duração da ação em s (padrão em ACTION_LEN).
func play_action(a: String, side := 1.0, length := -1.0) -> void:
	action = a
	action_t = 0.0
	action_side = side
	action_len = length if length > 0.0 else float(ACTION_LEN.get(a, 0.6))
	var rules := MotionClips.rules("acoes")
	var rule: Dictionary = rules.get(a, rules.get(a + ":" + hold, {}))
	_act = null
	if not rule.is_empty():
		_act = MotionClips.clip(rule["clipe"])
		_act_mode = rule["modo"]
		if length <= 0.0:
			action_len = float(rule.get("tempo", _act.length))


func update(delta: float) -> void:
	var every: int = LOD_EVERY[clampi(lod, 0, LOD_EVERY.size() - 1)]
	_advance_gait(delta)
	_lod_acc += delta
	_lod_n += 1
	var wait: float = LOD_WAIT[clampi(lod, 0, 4)]
	if lod == 1 and action == "" and _blend >= 1.0 and pose in CALM:
		wait = 0.025       # parado ou sentado, pequeno na tela: 30 poses por segundo bastam
	if _lod_n < every or _lod_acc < wait:
		return
	delta = minf(_lod_acc, 0.25)
	_lod_acc = 0.0
	_lod_n = 0
	t += delta
	pose_t += delta
	# as braçadas acompanham a velocidade de quem nada
	_clip_t += delta * (clampf(speed / 1.2, 0.7, 1.6) if _mode == "agua" and _picks > 0 else _clip_rate)
	# quem luta, está armado ou faz um gesto não muda de postura no meio
	if _clip_t > _clip_for or (_by_talk and talking != _spoke) or (_mode == "agua" and (speed < 0.35) != (_picks == 0)):
		if fight_style == "" and hold == "" and action == "":
			_next_clip()
	if _enter and pose_t * ENTER_RATE >= _enter.length:
		_enter = null
		_from_rot.assign(_cur_rot)
		_from_root = _cur_root
		_blend = 0.0
		_fade = 0.35
	_surge = lerpf(_surge, clampf((speed - _surge_speed) / maxf(delta, 0.001), -9.0, 9.0), minf(delta * 7.0, 1.0))
	_surge_speed = speed
	if action != "":
		action_t += delta
		if action_t > action_len:
			action = ""
	_street_motion = pedestrian and lod <= 1 and action in STREET_ACTIONS and fight_style == "" and hold == "" and not aiming and limp == 0.0
	if _planted and (not _street_motion or (pose != "andar" and pose != "correr")):
		_clear_steps()
	if pose == "andar" or pose == "correr" or pose == "esgueirar":
		_track_grade(delta)
	# Os 19 ossos do corpo têm um vetor fixo. Rosto e dedos são outra camada,
	# sem 41 reposições redundantes (inclusive nos modelos longe da câmera).
	var rots := _cur_rot
	rots.fill(Quaternion.IDENTITY)
	var root := _compute(pose, rots)
	if _blend < 1.0:
		_blend = minf(_blend + delta / _fade, 1.0)
		var k := smoothstep(0.0, 1.0, _blend)
		for i in rots.size():
			rots[i] = (_from_rot[i] as Quaternion).slerp(rots[i], k)
		root = _from_root.lerp(root, k)
	_cur_root = root
	for i in rots.size():
		sk.set_bone_pose_rotation(i, rots[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + root)
	if face_on and sk.get_bone_count() >= B.Bn.TOTAL:
		if lod == 0 or _grip > 0.0 or hold != "" or aiming or fight_style != "" or action == "soco" or pose in HAND_POSES:
			_face_layer(delta)
			_face_rested = false
		elif not _face_rested:
			_face_rest_pose()


## Rosto neutro (pálpebra aberta, olhar à frente, boca fechada) quando a camada do rosto desliga
## longe da câmera: a pose refaz o corpo a cada atualização, mas os ossos do rosto ficariam
## parados no meio de uma piscada ou de uma sílaba.
func _face_rest_pose() -> void:
	var Bn = B.Bn
	_face_rested = true
	for b: int in [Bn.PALPEBRA_E, Bn.PALPEBRA_D, Bn.OLHO_E, Bn.OLHO_D, Bn.MANDIBULA]:
		sk.set_bone_pose_rotation(b, Quaternion.IDENTITY)
	for b: int in _face_rest:
		sk.set_bone_pose_position(b, _face_rest[b] as Vector3)
	_jaw = 0.0
	_show_mouth(0.0)


## Avisa o shader de quanto a boca abriu: dentes e língua só clareiam com ela aberta
## (`mouth_open` em character.gdshaderinc). Só manda quando o valor muda de verdade.
func _show_mouth(amount: float) -> void:
	if absf(amount - _mouth_shown) < 0.05 and (amount > 0.0) == (_mouth_shown > 0.0):
		return
	_mouth_shown = amount
	var mesh := sk.get_node_or_null(^"malha") as MeshInstance3D
	if mesh != null:
		mesh.set_instance_shader_parameter(&"mouth_open", amount)


## Camada do rosto e das mãos: as pálpebras piscam, os olhos passeiam (e acompanham o giro da
## cabeça), a mandíbula e os cantos da boca mexem quando fala, a sobrancelha sobe e desce com o
## humor e os dedos fecham para socar ou segurar.
func _face_layer(delta: float) -> void:
	var Bn = B.Bn
	var dead := pose in ["morto", "morto_brucos", "desmaiado", "dormir", "deitado_dormindo", "agonia"]
	# piscar: a cada 2 a 6 s, 0,16 s fechando e abrindo; às vezes duas seguidas
	var lid := 0.0
	if dead:
		lid = 34.0 if pose != "agonia" else 18.0
	else:
		_blink_in -= delta
		if _blink_in <= 0.0 and _blink_t < 0.0:
			_blink_t = 0.0
			_blink_in = 2.0 + fposmod(t * 7.31 + _var * 13.0, 4.0)
			if fposmod(t * 3.7, 1.0) < 0.15:
				_blink_in = 0.3
		if _blink_t >= 0.0:
			_blink_t += delta
			var k := _blink_t / 0.16
			lid = 34.0 * sin(PI * minf(k, 1.0))
			if k >= 1.0:
				_blink_t = -1.0
		# olhar meio baixo quando vê o celular, lê ou está sentado cabisbaixo
		lid = maxf(lid, 6.0 if pose in ["celular", "ler", "sentar_celular"] else 0.0)
	var lq := qx(lid)
	sk.set_bone_pose_rotation(Bn.PALPEBRA_E, lq)
	sk.set_bone_pose_rotation(Bn.PALPEBRA_D, lq)
	# olhos: pulinhos (sacadas) para pontos perto, liderando o giro da cabeça
	_gaze_in -= delta
	if _gaze_in <= 0.0:
		_gaze_in = 0.6 + fposmod(t * 5.17 + _var * 7.0, 2.4)
		var a := fposmod(t * 12.9898 + _var * 78.233, TAU)
		var r := fposmod(t * 4.1414, 1.0)
		_gaze_to = Vector2(cos(a) * 11.0 * r, sin(a) * 5.0 * r - 1.5)
	var gaze := _gaze_to * (0.26 if pose == "escutar" or pose == "em_pe_falando" else 1.0)
	var tgt := gaze + Vector2(rad_to_deg(look) * 0.35, 0.0)
	if _street_motion and action == "" and (pose == "andar" or pose == "correr"):
		tgt.x = tgt.x * (1.0 - absf(turn)) + rad_to_deg(turn) * 0.24
	_gaze = _gaze.lerp(tgt, minf(delta * 22.0, 1.0))
	if dead:
		_gaze = Vector2.ZERO
	var eq := qy(_gaze.x) * qx(-_gaze.y + lid * 0.12)
	sk.set_bone_pose_rotation(Bn.OLHO_E, eq)
	sk.set_bone_pose_rotation(Bn.OLHO_D, eq)
	# boca: mandíbula abre e fecha nas sílabas, com pausas entre as palavras
	var speak := talking or pose in ["em_pe_falando", "conversar", "sentar_falando", "telefone"]
	var jaw := 0.0
	if mouth >= 0.0 and not dead:
		jaw = 9.0 * mouth          # a boca segue a voz que está tocando
	elif speak and not dead:
		var word := smoothstep(-0.95, -0.50, sin(pose_t * 4.6 + 0.35 * sin(t * 3.7)))
		jaw = (2.0 + 5.5 * absf(sin(t * 11.0 + 1.7 * sin(t * 3.1)))) * word
	elif dead:
		jaw = 9.0
	_jaw = lerpf(_jaw, jaw, minf(delta * 22.0, 1.0))
	sk.set_bone_pose_rotation(Bn.MANDIBULA, qx(_jaw))
	_show_mouth(smoothstep(0.3, 2.2, _jaw))
	# cantos da boca e sobrancelhas pelo humor (posição, em metros da cabeça)
	var hh: float = float(j.get("head_h", 0.23))
	var sm := clampf(smile, -1.0, 1.0)
	for side: int in [1, -1]:
		var bb: int = Bn.BOCA_E if side == 1 else Bn.BOCA_D
		if _face_rest.has(bb):
			var off := Vector3(0.006 * side * maxf(sm, 0.0), 0.008 * sm, -0.004 * maxf(sm, 0.0)) * hh
			sk.set_bone_pose_position(bb, (_face_rest[bb] as Vector3) + off)
		var sb: int = Bn.SOBRANCELHA_E if side == 1 else Bn.SOBRANCELHA_D
		if _face_rest.has(sb):
			var lift := 0.006 * sin(t * 1.3 + _var * 4.0) * (1.0 if speak else 0.3) - 0.008 * maxf(-sm, 0.0)
			sk.set_bone_pose_position(sb, (_face_rest[sb] as Vector3) + Vector3(0, lift * hh, 0))
	# mãos: punho no soco e na briga, pegada quando segura algo, solta no resto
	var grip := 0.0
	if fight_style != "" or action == "soco" or pose in ["brigar", "guarda"]:
		grip = 1.0
	elif hold != "" or aiming:
		grip = 0.75
	elif pose == "car_transition":
		grip = maxf(_door_reach * 0.56, _door_force * 0.93)
		if not _door_hands.is_empty():
			grip = maxf(grip, 0.5)
	elif pose in ["montar", "moto", "moto_parada", "pedalar", "pedalar_em_pe", "bike_parado"]:
		grip = 0.88
	elif pose == "garupa":
		grip = 0.35
	elif dead:
		grip = 0.15
	elif lod == 0 and _street_motion and pose in ["andar", "correr", "em_pe"]:
		# Dedos em repouso ficam levemente curvos. Na corrida a mão fecha
		# mais, sem chegar à tensão de um punho de luta.
		grip = (0.31 if pose == "correr" else 0.14) + 0.09 * _var
	elif lod == 0:
		grip = 0.10 + 0.08 * _var
	var want := Vector2(grip, grip)
	if hold == "" and not aiming and fight_style == "" and action != "soco":
		# a mão do movimento gravado fecha junto com o gesto
		if _act and action != "":
			var g := _act.grip[int(clampf(action_t / action_len, 0.0, 1.0) * (_act.frames - 1))]
			want = Vector2(want.x if _act_mode == "braco_d" else maxf(g.x, 0.1), maxf(g.y, 0.1))
		elif _clip:
			want = _clip.grip[int(_clip.at(_clip_t))].max(Vector2(0.1, 0.1))
	if _hands.distance_squared_to(want) < 0.0006:
		return
	_hands = _hands.move_toward(want, delta * 6.0)
	_grip = maxf(_hands.x, _hands.y)
	for k in 2:
		var s := 1 if k == 0 else -1
		var closed := _hands.x if k == 0 else _hands.y
		var ax: Vector3 = _hand_a[k]
		for f in range(1, 5):
			for sg in 3:
				var ang := deg_to_rad(GRIP_ANGLES[sg]) * closed
				sk.set_bone_pose_rotation(Bn.finger(s, f, sg), Quaternion(ax, -float(s) * ang))
		# polegar dobra por cima dos dedos
		var tax: Vector3 = _thumb_a[k]
		sk.set_bone_pose_rotation(Bn.finger(s, 0, 0), Quaternion(tax, 0.5 * closed))
		sk.set_bone_pose_rotation(Bn.finger(s, 0, 1), Quaternion(tax, 0.5 * closed))
		sk.set_bone_pose_rotation(Bn.finger(s, 0, 2), Quaternion(tax, 0.45 * closed))


# ------------------------------------------------------------------ movimentos gravados

## Lê o quadro `f` (fracionário) do clipe para `r` e devolve o quadril. `smooth` mistura os dois
## quadros vizinhos; longe da câmera o mais próximo basta.
func _sample(c: MotionClips.Clip, f: float, r: Array, smooth: bool) -> Vector3:
	var i := int(f)
	var k := f - i
	var a := i * 19
	var q := c.q
	if not smooth:
		for b in 19:
			r[b] = q[a + b]
		return _ground(r, c.root[i] * _reach, c.sole[i] * _reach)
	var n := (i + 1) % c.frames if c.loop else mini(i + 1, c.frames - 1)
	var e := n * 19
	for b in 19:
		r[b] = q[a + b].slerp(q[e + b], k)
	return _ground(r, c.root[i].lerp(c.root[n], k) * _reach, lerpf(c.sole[i], c.sole[n], k) * _reach)


## O clipe diz a que altura está a sola mais baixa. O quadril sobe ou desce até a desta pessoa
## ficar igual, com as pernas que ela tem: ninguém afunda nem flutua.
func _ground(r: Array, root: Vector3, sole: float) -> Vector3:
	var pelvis: Quaternion = r[B.RAIZ]
	var low := INF
	for s in 2:
		var b := B.COXA_E if s == 0 else B.COXA_D
		var g: Quaternion = pelvis * (r[b] as Quaternion)
		var y := (pelvis * (_left_hip if s == 0 else _right_hip)).y + (g * _knee_at[s]).y
		g *= r[b + 1]
		y += (g * _ankle_at[s]).y
		g *= r[b + 2]
		low = minf(low, y + minf((g * _heel).y, (g * _toe).y))
	root.y = sole - low - _rest_root.y
	return root


func _hash(k: int) -> int:
	return hash(_seed * 7919 + k * 104729) & 0x7fffffff


## O jeito de andar e de correr é da pessoa: muda com sexo, idade e um pouco de sorte.
func _pick_steps() -> void:
	var steps := MotionClips.rules("passos")
	var fem := float(j.get("fem", 0.0)) > 0.5
	var walk: Array = steps["mulher" if fem else "homem"]
	if float(j.get("age", 30.0)) < 12.0:
		walk = steps["crianca"]
	elif _age > 0.5:
		walk = steps["idoso"]
	var run: Array = steps["correr_mulher" if fem else "correr_homem"]
	_walk_clip = MotionClips.clip(walk[_hash(1) % walk.size()])
	_run_clip = MotionClips.clip(run[_hash(2) % run.size()])


## Escolhe o clipe da pose atual. "" na lista fica com a pose calculada.
func _pick_clip() -> void:
	_clip = null
	_clip_t = 0.0
	_clip_for = INF
	_mode = ""
	_by_talk = false
	var rules := MotionClips.rules("poses")
	_rule = rules.get(pose + "_trabalho" if working else pose, rules.get(pose, {}))
	if _rule.is_empty():
		return
	_mode = _rule["modo"]
	_clip_rate = float(_rule.get("ritmo", 1.0))
	_spoke = talking
	_by_talk = _rule.has("falando")
	var list: Array = _rule["clipes"]
	if _rule.has("criancas") and float(j.get("age", 30.0)) < 18.0:
		list = _rule["criancas"]
	elif _rule.has("falando") and talking:
		list = _rule["falando"]
	elif _rule.has("bravo") and smile < -0.35:
		list = _rule["bravo"]
	elif _rule.has("parado") and speed < 0.35:
		list = _rule["parado"]
	var h := _hash(_picks + 11)
	var name: String = list[(_picks if _rule.get("em_ordem", false) else h) % list.size()]
	var every := float(_rule.get("troca", 0.0)) * (0.7 + 0.6 * float(h % 97) / 97.0)
	if name != "":
		_clip = MotionClips.clip(name, _rule.get("espelho", false) and (h >> 9) % 2 == 1)
		_mode = String((MotionClips.spec["clipes"][name] as Dictionary).get("modo", _mode))
		if every > 0.0:
			_clip_for = _clip.length * ceilf(every / _clip.length)
		elif _clip.loop:
			_clip_t = _var * _clip.length
	elif every > 0.0:
		_clip_for = every


## Passa ao próximo clipe da mesma pose, com transição.
func _next_clip() -> void:
	_picks = 0 if _mode == "agua" and speed < 0.35 else _picks + 1
	var last := _clip
	_pick_clip()
	if last == _clip:
		return
	_from_rot.assign(_cur_rot)
	_from_root = _cur_root
	_blend = 0.0
	_fade = 0.7


## Põe um pedaço do clipe por cima da pose. O tronco conserva a direção que tem no clipe, seja
## qual for o giro da bacia desta pose; os braços vão presos ao peito.
func _overlay(r: Array, c: MotionClips.Clip, f: float, mode: String, weight: float) -> void:
	var i := int(f)
	var k := f - i
	var a := i * 19
	var e := ((i + 1) % c.frames if c.loop else mini(i + 1, c.frames - 1)) * 19
	var first := 1 if mode == "tronco" else (9 if mode == "braco_d" else 5)
	if first == 1:
		var torso := (c.q[a] * c.q[a + 1]).slerp(c.q[e] * c.q[e + 1], k)
		torso = (r[B.RAIZ] as Quaternion).inverse() * torso
		r[1] = torso if weight >= 1.0 else (r[1] as Quaternion).slerp(torso, weight)
		first = 2
	var q := c.q
	if weight >= 1.0 and lod > 0:
		for b in range(first, 13):
			r[b] = q[a + b]
	elif weight >= 1.0:
		for b in range(first, 13):
			r[b] = q[a + b].slerp(q[e + b], k)
	else:
		for b in range(first, 13):
			r[b] = (r[b] as Quaternion).slerp(c.q[a + b].slerp(c.q[e + b], k), weight)


## Bacia, tronco e braços do passo, na mesma fase dos pés. Entre andar e correr mistura os dois
## clipes; bem devagar o balanço encolhe para a pose média.
func _gait_upper(r: Array, amplitude: float, sneak: bool) -> void:
	var c := MotionClips.clip("passo_agachado") if sneak else _walk_clip
	var run := 0.0 if sneak else _run
	if run >= 1.0:
		c = _run_clip
		run = 0.0
	var f := _phase * c.frames
	var i := mini(int(f), c.frames - 1)
	var a := i * 19
	var e := ((i + 1) % c.frames) * 19
	var k := f - i
	var q := c.q
	if lod > 0:
		for b in 13:
			r[b] = q[a + b]
	else:
		for b in 13:
			r[b] = q[a + b].slerp(q[e + b], k)
	if run > 0.0:
		f = _phase * _run_clip.frames
		i = mini(int(f), _run_clip.frames - 1)
		a = i * 19
		for b in 13:
			r[b] = (r[b] as Quaternion).slerp(_run_clip.q[a + b], run)
	if amplitude < (0.98 if lod == 0 else 0.72):
		var still := c.rest()
		for b in 13:
			r[b] = still[b].slerp(r[b], amplitude)


func _carry(r: Array) -> void:
	var c := MotionClips.clip("passo_carregando")
	_overlay(r, c, minf(_phase * c.frames, c.frames - 1.0), "bracos", 1.0)


## Sentar-se: o corpo começa de pé na frente do assento e o quadril desce até a altura dele.
func _sit_down(r: Array, p: String, hip: float) -> Vector3:
	var seat := _sit(r, p, hip)
	var c := _enter
	var f := c.at(pose_t * ENTER_RATE)
	var root := _sample(c, f, r, true)
	var last := c.root[c.frames - 1] * _reach
	var u := smoothstep(0.35, 1.0, f / (c.frames - 1))
	root.x -= last.x
	root.z += seat.z - last.z
	return _feet_down(r, root, lerpf(root.y, seat.y, u))


## Levantar-se do assento: os pés ficam, o tronco vai à frente e o quadril sobe da altura dele.
func _stand_up(r: Array, hip: float) -> Vector3:
	var seat := _sit(r, "sentado", hip)
	var c := MotionClips.clip("levantar_assento")
	var f := c.at(pose_t * LEAVE_RATE)
	var root := _sample(c, f, r, true)
	var first := c.root[0] * _reach
	root.x -= first.x
	root.z += seat.z - first.z - seat_exit_offset(pose_t)
	return _feet_down(r, root, lerpf(seat.y, root.y, smoothstep(0.1, 0.7, f / (c.frames - 1))))


## O quadril vai para a altura `y` do assento e os joelhos se ajustam: a sola fica onde estava.
func _feet_down(r: Array, root: Vector3, y: float) -> Vector3:
	var pelvis: Quaternion = r[B.RAIZ]
	var inv := pelvis.inverse()
	for s in 2:
		var side := 1 if s == 0 else -1
		var b := B.COXA_E if s == 0 else B.COXA_D
		var hip := root + pelvis * (_left_hip if s == 0 else _right_hip)
		var g: Quaternion = pelvis * (r[b] as Quaternion)
		var foot: Vector3 = hip + g * _knee_at[s]
		g *= r[b + 1]
		foot += g * _ankle_at[s]
		var toe := g * (r[b + 2] as Quaternion) * Vector3.BACK
		hip.y += y - root.y
		_plant(r, side, hip, Vector3(atan2(-toe.y, Vector2(toe.x, toe.z).length()), foot.y, foot.z), inv,
			Vector3(foot.x - _ankle_x * side, atan2(toe.x, toe.z), 0))
	root.y = y
	return root


## Quanto o corpo já foi para a frente `time` segundos depois de começar a levantar. A pose desconta
## isto do quadril e quem move o corpo (SeatExit) soma na posição: a câmera acompanha sem pulo.
func seat_exit_offset(time := INF) -> float:
	var c := MotionClips.clip("levantar_assento")
	var hip := float(j.get("hip", 0.9))
	var whole := (c.root[c.frames - 1].z - c.root[0].z) * _reach - (hip - float(j.get("knee", 0.5))) * 0.1
	return whole * smoothstep(0.1, 1.0, time / pose_length("levantar_assento"))


## Na água: nadando, o corpo fica deitado logo abaixo da superfície; parado, em pé, só com a
## cabeça e os ombros de fora.
func _float(r: Array, hip: float) -> Vector3:
	var c := _clip
	_sample(c, c.at(_clip_t), r, lod == 0)
	_head(r)
	if _picks == 0:
		return Vector3(0, 0.06 - float(j.get("shoulder", H * 0.81)) + 0.03 * sin(t * 1.7), 0)
	return Vector3(0, 0.05 - hip + 0.02 * sin(t * 2.6), 0)


## Mostra um instante de um clipe, sem transição (ferramentas de conferência).
func show_clip(c: MotionClips.Clip, time: float) -> void:
	var root := _sample(c, c.at(time), _cur_rot, true)
	for i in _cur_rot.size():
		sk.set_bone_pose_rotation(i, _cur_rot[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + root)


# ------------------------------------------------------------------ ajudas

static func qx(deg: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg))


static func qy(deg: float) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(deg))


static func qz(deg: float) -> Quaternion:
	return Quaternion(Vector3.BACK, deg_to_rad(deg))


func _base() -> Array:
	var r: Array = []
	r.resize(B.Bn.MAIN)
	for i in r.size():
		r[i] = Quaternion.IDENTITY
	return r


func _arm(r: Array, side: int, fwd: float, out: float, elbow: float, twist := 0.0, inward := 0.0) -> void:
	## side 1 = esquerda, -1 = direita. fwd: levanta para frente (graus); out: abre para o lado;
	## elbow: dobra o cotovelo; inward: com o braço levantado, traz a mão para o meio do corpo.
	var b := B.BRACO_E if side == 1 else B.BRACO_D
	r[b] = qy(-inward * side) * qz(out * side) * qx(-fwd) * qy(twist * side)
	r[b + 1] = qx(-elbow)


func _leg(r: Array, side: int, fwd: float, knee: float, foot := 0.0, out := 0.0) -> void:
	var b := B.COXA_E if side == 1 else B.COXA_D
	r[b] = qz(out * side) * qx(-fwd)
	r[b + 1] = qx(knee)
	r[b + 2] = qx(foot)


func _breath(r: Array, amp := 1.0) -> void:
	var br := sin(t * 1.6 + _var * 6.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.2 * br * amp)
	r[B.PESCOCO] = r[B.PESCOCO] * qx(0.8 * br * amp)


func _head(r: Array, pitch := 0.0) -> void:
	r[B.CABECA] = r[B.CABECA] * qy(rad_to_deg(look)) * qx(pitch)


# ------------------------------------------------------------------ poses

func _compute(p: String, r: Array) -> Vector3:
	var root := Vector3.ZERO
	var hip := float(j.get("hip", 0.9))
	if _enter:
		return _sit_down(r, p, hip)
	if _clip and _mode == "corpo":
		root = _sample(_clip, _clip.at(_clip_t), r, lod == 0)
		_head(r, float(_rule.get("cabeca", 0.0)))
		return _finish(p, r, root)
	if _clip and _mode == "agua":
		return _float(r, hip)
	if p == "levantar_assento":
		return _stand_up(r, hip)
	match p:
		"car_transition":
			root = _through_door(r, hip)
			if _door_lean > 0.0:
				r[B.COLUNA] = r[B.COLUNA] * qx(_door_lean * 0.6)
				r[B.PEITO] = r[B.PEITO] * qx(_door_lean * 0.4)
				r[B.CABECA] = r[B.CABECA] * qx(_door_lean * 0.5)
			_place_hands(r, root, _door_hands)
			return root
		"montar":
			root = _swing_over(r, hip)
			_place_hands(r, root, _door_hands)
			return root
		"andar", "correr", "esgueirar":
			root = _locomotion(r, p)
		"sentado", "sentado_mesa", "sentar_falando", "sentado_alto", "dirigir", "car_driver", "car_passenger", "comer", "balanco":
			root = _sit(r, p, hip)
		"deitado", "dormir", "intimidade", "morto", "caido":
			root = _lie(r, p, hip)
		"caido_brucos", "morto_brucos":
			root = _prone(r, hip)
		"levantar_costas", "levantar_brucos":
			var rising := _getup(p, hip)
			r.assign(rising[0])
			return rising[1]
		"debrucado":
			root = _lean_over(r, hip)
		"encostado":
			root = _lean_back(r)
		"beirada":
			_stand(r)
			_arm(r, 1, 4, 8, 12)
			_arm(r, -1, 4, 8, 12)
			r[B.COLUNA] = r[B.COLUNA] * qx(10)
			_head(r, 32 + 4 * sin(t * 0.6))
		"empurrar":
			var pw := sin(t * 5.0) * 4.0
			_leg(r, 1, 26 + pw, 30, -10)
			_leg(r, -1, -18 - pw, 8, 18)
			r[B.COLUNA] = qx(22)
			_arm(r, 1, 80, 6, 35)
			_arm(r, -1, 80, 6, 35)
			root = Vector3(0, -0.03 * H, -0.05 * H)
			_head(r, -14)
		"reclinado":
			root = _lie(r, p, hip)
		"nadando":
			root = _swim(r)
		"agachado":
			_leg(r, 1, 75, 125, -45, 6)
			_leg(r, -1, 75, 125, -45, 6)
			r[B.COLUNA] = qx(28)
			r[B.PEITO] = qx(10)
			_arm(r, 1, 50, 10, 70)
			_arm(r, -1, 50, 10, 70)
			root = Vector3(0, -hip * 0.42, -0.06 * H)
			_head(r, -20)
		"em_pe_usando", "cozinhar", "trabalhar":
			root = _wait(r)
			var w := sin(t * 3.1 + _var * 5.0)
			var w2 := sin(t * 2.3 + 1.0)
			_arm(r, 1, 38 + 8 * w, 8, 70 + 10 * w2)
			_arm(r, -1, 40 - 8 * w2, 8, 68 + 12 * w)
			r[B.COLUNA] = r[B.COLUNA] * qx(6)
			_head(r, 18 - 14 * smoothstep(0.72, 0.95, sin(t * 0.7 + _var * 9.0)))
		"em_pe_falando", "conversar", "escutar":
			if _clip and p != "escutar":
				root = _wait(r)
			else:
				_conversation(r, p == "escutar")
		"cena_oferecer", "cena_indicar", "cena_baixar", "cena_acolher":
			_conversation(r, false)
			var reach := smoothstep(0.08, 0.63, pose_t) * (1.0 - smoothstep(1.65, 2.55, pose_t))
			if p == "cena_baixar":
				r[B.CABECA] = r[B.CABECA] * qx(19 * reach)
				r[B.COLUNA] = r[B.COLUNA] * qx(8 * reach)
			elif p == "cena_acolher":
				for side in [-1, 1]:
					_arm(r, side, 5 + 22 * reach, 7 + 34 * reach, 12 + 27 * reach, -18 * reach)
			elif p == "cena_indicar":
				r[B.PEITO] = r[B.PEITO] * qy(-18 * reach)
				r[B.CABECA] = r[B.CABECA] * qy(-16 * reach)
				_arm(r, -1, 8 + 63 * reach, 9 + 32 * reach, 20 - 12 * reach)
			else:
				_arm(r, -1, 5 + 36 * reach, 8, 18 + 24 * reach, -48 * reach, 18 * reach)
				r[B.CABECA] = r[B.CABECA] * qx(11 * reach)
		"em_pe_vigia", "vigiar":
			_stand(r)
			look = sin(t * 0.4 + _var * 4.0) * 0.9
			_arm(r, 1, -8, 12, 70, 40)
			_arm(r, -1, -8, 12, 70, 40)
			_head(r)
		"banho":
			_stand(r)
			var s1 := sin(t * 4.0)
			_arm(r, 1, 120 + 10 * s1, 30, 120)
			_arm(r, -1, 115 - 10 * s1, 30, 125)
			_head(r, -15)
		"celular", "telefone":
			root = _wait(r)
		"binoculo":
			_stand(r)
			_arm(r, 1, 62, 4, 112, 0, 28)
			_arm(r, -1, 62, 4, 112, 0, 28)
			_head(r, -6)
		"mirar":
			_stand(r)
			r[B.PEITO] = r[B.PEITO] * qy(-12)
			_arm(r, -1, 88, 2, 0, 0, 6)
			_arm(r, 1, 80, 0, 28, 0, 40)
			_head(r)
		"rendido":
			_stand(r)
			_arm(r, 1, 0, 160, 25)
			_arm(r, -1, 0, 160, 25)
			_head(r, 10)
		"encolhido":
			_leg(r, 1, 80, 130, -40, 5)
			_leg(r, -1, 80, 130, -40, 5)
			r[B.COLUNA] = qx(40)
			_arm(r, 1, 140, -20, 140)
			_arm(r, -1, 140, -20, 140)
			root = Vector3(0, -hip * 0.45, -0.05 * H)
			_head(r, 30)
		"exercicio", "malhar":
			var pull := 0.5 + 0.5 * sin(t * 2.2)
			_arm(r, 1, 175, 8, 110 * pull)
			_arm(r, -1, 175, 8, 110 * pull)
			_leg(r, 1, 10, 30, 20)
			_leg(r, -1, 6, 35, 20)
			root = Vector3(0, 0.25 + 0.28 * pull, 0)
		"dancar", "brincar":
			var b2 := t * 4.2
			_leg(r, 1, 10 * sin(b2), 20 + 15 * maxf(sin(b2), 0.0))
			_leg(r, -1, -10 * sin(b2), 20 + 15 * maxf(-sin(b2), 0.0))
			_arm(r, 1, 60 + 40 * sin(b2 * 0.5), 30, 60 + 30 * sin(b2))
			_arm(r, -1, 60 - 40 * sin(b2 * 0.5), 30, 60 - 30 * sin(b2))
			r[B.COLUNA] = qz(8 * sin(b2 * 0.5))
			root = Vector3(0.03 * H * sin(b2 * 0.5), -0.02 * H * absf(sin(b2)), 0)
			_head(r, 6 * sin(b2))
		"pular", "jogar_volei":
			var jp := absf(sin(t * 3.0))
			_leg(r, 1, 20 * (1.0 - jp), 40 * (1.0 - jp))
			_leg(r, -1, 20 * (1.0 - jp), 40 * (1.0 - jp))
			_arm(r, 1, 150 * jp + 20, 15, 30)
			_arm(r, -1, 150 * jp + 20, 15, 30)
			root = Vector3(0, jp * 0.35 - (1.0 - jp) * 0.06, 0)
		"taco":
			_stand(r)
			r[B.COLUNA] = qx(30)
			_arm(r, 1, 70, -10, 40)
			_arm(r, -1, 55, -10, 70 + 15 * sin(t * 1.5))
			_head(r, -25)
		"agonia":
			# ferido grave no chão: aperta o ferimento, dobra e estica as pernas, vira a cabeça
			root = _lie(r, "caido", hip)
			var w := sin(t * 0.9 + _var * 5.0)
			_arm(r, 1, 35, 10, 115, 0, 70)
			_arm(r, -1, 40 + 35 * maxf(sin(t * 0.45), 0.0), 25, 50 + 30 * w)
			_leg(r, 1, 30 + 25 * w, 45 + 35 * w, 10)
			_leg(r, -1, 10 - 8 * w, 15 + 10 * w, 15)
			r[B.CABECA] = qy(30 * sin(t * 0.35)) * qx(-10 - 8 * w)
			r[B.PEITO] = r[B.PEITO] * qx(-4 * absf(sin(t * 2.4)))
		"rastejar":
			root = _prone(r, hip)
			var a2 := t * 1.6
			_arm(r, 1, 150 + 25 * sin(a2), 30, 60 + 45 * maxf(sin(a2), 0.0))
			_arm(r, -1, 150 + 25 * sin(a2 + PI), 30, 60 + 45 * maxf(sin(a2 + PI), 0.0))
			_leg(r, 1, -4 + 12 * maxf(sin(a2 + PI), 0.0), 18 + 30 * maxf(sin(a2 + PI), 0.0), -30, 10)
			_leg(r, -1, 2, 6 + 10 * maxf(sin(a2), 0.0), -30, 3)
			r[B.CABECA] = qx(-25)
			root += Vector3(0.012 * H * sin(a2), 0, 0)
		"choque":
			# de pé, em choque: curvado, segura o toco ou o ferimento, treme
			_stand(r)
			var tr := sin(t * 31.0) * 1.6
			r[B.COLUNA] = qx(18 + tr)
			r[B.PEITO] = r[B.PEITO] * qx(10)
			_arm(r, 1, 45, 5, 105 + tr, 0, 65)
			_arm(r, -1, 40, 5, 100 - tr, 0, 60)
			_leg(r, 1, 12, 22)
			_leg(r, -1, 8, 18)
			_head(r, 20 + tr)
			root = Vector3(0, -0.035 * H, -0.02 * H)
		"montado", "montado_galope":
			# a cavalo: pernas abertas em volta do lombo, pés no estribo, mãos nas rédeas
			var gal := p == "montado_galope"
			var sw := sin(t * (6.0 if gal else 2.0)) * (3.0 if gal else 1.5)
			_leg(r, 1, 50 + sw - (12 if gal else 0), 78 + (22 if gal else 0), -14, 24)
			_leg(r, -1, 50 - sw - (12 if gal else 0), 78 + (22 if gal else 0), -14, 24)
			_arm(r, 1, 42 + (14 if gal else 0), 10, 72, 0, 10)
			_arm(r, -1, 42 + (14 if gal else 0), 10, 72, 0, 10)
			r[B.COLUNA] = qx(22 if gal else 4)
			r[B.PEITO] = qx(6 if gal else 0)
			root = Vector3(0, 0.04 * H if gal else 0.0, 0)
			_head(r, -10 if gal else 2)
		"pescar":
			# vara na frente, as duas mãos no cabo, olhando a boia
			_stand(r)
			_arm(r, -1, 48, 6, 62, 0, 18)
			_arm(r, 1, 30, 4, 78, 0, 30)
			r[B.COLUNA] = r[B.COLUNA] * qx(4)
			_head(r, 14 + 2 * sin(t * 0.7))
		"pescar_puxar":
			# brigando com o peixe: corpo para trás, vara alta, mão esquerda girando a manivela
			root = _wait(r)
			var crank := t * 9.0
			_arm(r, -1, 95 + 6 * sin(t * 3.0), 6, 40, 0, 12)
			_arm(r, 1, 55 + 10 * sin(crank), 14 + 8 * cos(crank), 80, 0, 24)
			r[B.COLUNA] = qx(-12)
			_head(r, 6)
		"escovar":
			# escovando o cavalo: braço direito em círculos na altura do lombo
			_stand(r)
			var c := t * 4.5
			_arm(r, -1, 70 + 18 * sin(c), 14 + 10 * cos(c), 35, 0, 8)
			_arm(r, 1, 50, 18, 40, 0, 6)
			r[B.COLUNA] = r[B.COLUNA] * qx(6)
			_head(r, 10)
		"fora":
			_stand(r)
		"pedalar", "pedalar_em_pe", "bike_parado", "bike_solto":
			root = _pedal(r, p)
		"moto", "moto_parada", "garupa":
			root = _motorcycle(r, p)
		"skate", "skate_remar", "skate_freio", "skate_ar":
			root = _skate(r, p)
		"surf_remar", "surf_sentado", "surf_em_pe", "surf_furar":
			root = _surf(r, p)
		"caldo":
			r[B.RAIZ] = qx(fmod(pose_t * 260.0, 360.0)) * qz(30.0 * sin(pose_t * 3.1))
			_arm(r, 1, 120 + 50 * sin(pose_t * 5.0), 60, 40)
			_arm(r, -1, 90 + 60 * sin(pose_t * 4.3 + 1.0), 70, 60)
			_leg(r, 1, 40 + 30 * sin(pose_t * 3.7), 70)
			_leg(r, -1, 20 + 30 * sin(pose_t * 4.1 + 2.0), 50)
			root = Vector3(0, -float(j.get("hip", 0.9)) * 0.5, 0)
		_:
			if p == "em_pe":
				root = _wait(r)
			else:
				_stand(r)
			_head(r)
	if _clip:
		if hold == "" and not aiming:
			_overlay(r, _clip, _clip.at(_clip_t), _mode, 1.0)
			if _mode == "tronco":
				_head(r)
	elif carrying and p == "em_pe":
		_carry(r)
	return _finish(p, r, root)


## Arma, perna ferida, luta, gestos e desvio de ombro, por cima de qualquer pose.
func _finish(p: String, r: Array, root: Vector3) -> Vector3:
	if hold != "" and p in ["em_pe", "andar", "correr", "esgueirar", "encolhido", "choque"]:
		_weapon_layer(r)
	if limp > 0.0 and p in ["andar", "correr", "esgueirar"]:
		var ph := sin(_phase * TAU)
		r[B.RAIZ] = r[B.RAIZ] * qz(7.0 * limp * ph)
		r[B.COLUNA] = r[B.COLUNA] * qz(-5.0 * limp * ph)
		root.y -= 0.025 * H * limp * maxf(ph, 0.0)
	# ações curtas por cima
	if fight_style != "" and p in ["em_pe", "andar", "esgueirar", "agachado", "correr", "guarda"] and hold == "" and action == "":
		return _fight_layer(r, root)
	if action != "" and _action_layer(r):
		return root
	if action == "soco":
		var k := sin(clampf(action_t / 0.35, 0.0, 1.0) * PI)
		_arm(r, -1, 20 + 70 * k, 6, 100 * (1.0 - k))
		r[B.PEITO] = r[B.PEITO] * qy(-20 * k)
	elif action == "cambalear":
		# encontrão forte: tronco joga para o lado oposto ao golpe, braços abrem para se equilibrar
		var k3 := sin(clampf(action_t / 0.6, 0.0, 1.0) * PI)
		r[B.COLUNA] = r[B.COLUNA] * qz(14 * k3 * action_side) * qx(-8 * k3)
		_arm(r, 1, 8 + 14 * k3, 6 + 34 * k3, 25 + 30 * k3)
		_arm(r, -1, 8 + 14 * k3, 6 + 34 * k3, 25 + 30 * k3)
		_head(r, 10 * k3)
	elif action == "esbarrao":
		# ombro com ombro: o ombro batido vai para trás (tronco gira para o lado do outro), o
		# corpo recua meio passo e se inclina para fora, a cabeça vira para quem bateu
		var s := action_side
		var k4 := sin(clampf(action_t / 0.5, 0.0, 1.0) * PI)
		var snap := k4 * k4 * (3.0 - 2.0 * k4)
		r[B.COLUNA] = r[B.COLUNA] * qy(22 * snap * s) * qz(7 * snap * s) * qx(-5 * snap)
		r[B.PEITO] = r[B.PEITO] * qy(12 * snap * s)
		r[B.CABECA] = r[B.CABECA] * qy(25 * snap * s)
		_arm(r, 1 if s > 0.0 else -1, 4 + 6 * snap, 6 + 10 * snap, 20 + 30 * snap)
		root += Vector3(-0.02 * H * snap * s, 0, -0.035 * H * snap)
	elif action == "lancar":
		# arremesso da vara: puxa por cima do ombro e solta para a frente
		var u := clampf(action_t / 0.6, 0.0, 1.0)
		var back := 1.0 - smoothstep(0.0, 0.35, u)
		var fwd := smoothstep(0.3, 0.7, u)
		_arm(r, -1, 150 * back + 60 * fwd, 8, 60 * back + 20 * fwd, 0, 14)
		_arm(r, 1, 120 * back + 40 * fwd, 10, 70, 0, 26)
		r[B.COLUNA] = r[B.COLUNA] * qx(-10 * back + 14 * fwd)
	elif action == "aceno":
		var k2 := sin(clampf(action_t / 0.6, 0.0, 1.0) * PI)
		_arm(r, -1, 30 * k2, 130 * k2, 40 + 30 * sin(action_t * 20.0))
	if absf(dodge) > 0.02 and pose in ["andar", "correr"]:
		# passa de lado (dodge > 0: desvia para a direita, o outro fica à esquerda, +X): o ombro
		# de dentro recua (tronco gira para o lado do outro), o corpo inclina para fora e a cabeça
		# olha quem está passando
		r[B.COLUNA] = r[B.COLUNA] * qy(20 * dodge) * qz(5 * dodge)
		r[B.PEITO] = r[B.PEITO] * qy(16 * dodge)
		r[B.CABECA] = r[B.CABECA] * qy(14 * dodge)
		var inner := 1 if dodge > 0.0 else -1
		_arm(r, inner, 6, 2, 25)                   # o braço de dentro vem junto ao corpo
	return root


## A mão que pontua a fala varia de pessoa para pessoa. Quem ouve mantém
## o olhar no outro e responde com um aceno breve, sem mexer a boca.
func _conversation(r: Array, listening: bool) -> void:
	_stand(r)
	var side := 1 if _var < 0.34 else -1
	var beat := pose_t * (2.85 + _var * 0.65)
	if listening:
		var nod := maxf(0.0, sin(beat - 1.5 - 0.75 * _var))
		r[B.CABECA] = qx(nod * nod * 6.5) * qz(side * 2.5)
		r[B.PESCOCO] = qx(-1.5)
		return
	var open := smoothstep(0.05, 0.42, pose_t)
	var accent := open * maxf(0.0, sin(beat))
	var follow := open * maxf(0.0, sin(beat - 1.8))
	var turn := side * (5.0 * accent - 3.0 * follow)
	r[B.PEITO] = r[B.PEITO] * qy(turn)
	r[B.CABECA] = qy(-turn * 0.72) * qx(3.0 * sin(beat + 0.5))
	var shoulder := B.OMBRO_E if side == 1 else B.OMBRO_D
	r[shoulder] = qz(4.0 * side * accent)
	_arm(r, side, 10.0 + 28.0 * accent, 6.0 + 9.0 * accent, 26.0 + 55.0 * accent, -10.0 * accent, 9.0 * accent)
	_arm(r, -side, 4.0 + 17.0 * follow, 5.0 + 6.0 * follow, 16.0 + 38.0 * follow)
	r[shoulder + 3] = qz(11.0 * side * accent) * qx(-6.0 * follow)


## Base lateral, guarda e transferência de peso. A janela do punho ou pé usa os
## mesmos ossos que o jogador vê e o mesmo relógio do Fighter.
func _fight_layer(r: Array, root: Vector3) -> Vector3:
	var u := fight_phase
	var k := smoothstep(0.12, 0.445, u) * (1.0 - smoothstep(0.5, 0.91, u))
	var prep := sin(PI * clampf(u / 0.33, 0.0, 1.0))
	var left := fight_move in ["jab", "cruzado", "rasteira", "bencao", "imobilizar", "empurrao"]
	var side := 1 if left else -1
	var low := fight_guard == "baixa"
	var cover := fight_guard != ""
	var ginga := sin(t * 4.3) * (1.0 - k) if fight_style == "capoeira" else 0.0
	var ready := (0.82 if fight_style == "boxe" else 0.6) if not cover else 1.0
	var upright := 0.04 if low else 0.0
	var footwork := pose in ["andar", "correr", "esgueirar"] and fight_move == ""
	var free_side := 0
	if not footwork:
		r[B.RAIZ] = Quaternion.IDENTITY
		root = Vector3(0.045 * ginga, -0.023 * H - upright - 0.014 * absf(ginga), 0.01)
	var bend := 10.0 + prep * 9.0 + (13.0 if low else 0.0)
	if fight_style == "jiu_jitsu":
		bend += 8.0
	r[B.COLUNA] = qz(-7 * ginga) * qx(bend)
	r[B.PEITO] = qy(-9 * (1.0 - k))
	_head(r, -bend * 0.48)
	for s: int in [1, -1]:
		_arm(r, s, (31 if low else 40) + ready * 10 - 15 * ginga * s, 10, (79 if low else 94) + 24 * ready, 0, 15)
	if fight_move == "":
		return root if footwork else _fight_feet(r, root, 0)
	var advance := k * H * 0.078
	root.z += advance - prep * 0.03
	match fight_move:
		"jab", "direto", "cruzado", "gancho", "uppercut":
			var hook := fight_move == "cruzado" or fight_move == "gancho"
			var rising := fight_move == "uppercut"
			var turn := 19.0 if not hook else 31.0
			var arc := 24.0 * prep + (14.0 * k if hook else 0.0)
			var swing := 12.0 * prep - turn * k
			r[B.PEITO] = qy(swing * side)
			r[B.CABECA] = qy(-swing * side * 0.85)
			_arm(r, side, 44 + 67 * k - prep * (42 if rising else 15), 9 + arc,
				107 - k * (65 if hook or rising else 101), 0, 10 - k * (38 if hook else 17))
			if rising:
				root.y -= prep * 0.14
				r[B.COLUNA] = qx(bend - k * 10)
		"cotovelo", "joelho":
			r[B.PEITO] = qy(k * 32 - prep * 14)
			if fight_move == "cotovelo":
				_arm(r, -1, 38 + k * 72, 8 + k * 39, 113 + k * 24, -60 * k, 5 - k * 21)
			else:
				free_side = -1
				_leg(r, -1, -7 + 137 * k, 16 + 115 * k, 28 * k)
				_arm(r, 1, 50 + k * 37, 12, 103 - 58 * k, 0, 12)
				r[B.COLUNA] = qx(bend - k * 17)
			root.z += k * 0.09
		"rasteira", "chute_baixo", "armada", "bencao", "martelo":
			free_side = side
			var high := fight_move == "armada"
			var sweep := fight_move == "rasteira"
			var angle := 140.0 if high else (114.0 if fight_move == "martelo" else 102.0)
			if sweep or fight_move == "chute_baixo":
				angle = 55.0 if sweep else 72.0
			var swing := 24.0 * prep - 13.0 * k
			var chamber := sin(PI * smoothstep(0.02, 0.45, u))
			r[B.RAIZ] = qy(360.0 * smoothstep(0.0, 0.45, u) if high else 0.0)
			r[B.COLUNA] = qz(side * 18 * k) * qx(bend - 24 * k)
			_leg(r, side, angle * k + 41 * chamber, 15 + 89 * chamber - 8 * k, 18 * k, 5)
			var thigh := B.COXA_E if left else B.COXA_D
			r[thigh] = qy(side * swing) * r[thigh]
			_arm(r, -side, 30, 11 + k * 55, 94 - k * 72)
			root.x -= side * k * 0.07
			if sweep:
				root.y -= 0.185 * k
		"empurrao", "puxada", "queda", "imobilizar":
			var down := fight_move == "queda"
			if down:
				root.y -= 0.26 * k
			r[B.COLUNA] = qx(bend + (34 if down else 8) * k)
			r[B.PEITO] = qy((-40 * k if fight_move == "imobilizar" else 0.0) * smoothstep(0.45, 0.75, u))
			for s: int in [1, -1]:
				_arm(r, s, 35 + k * (43 if down else 61), 12, 98 - 82 * k, 0, 14)
			if fight_move == "puxada":
				root.z -= 0.18 * sin(PI * smoothstep(0.48, 1.0, u))
	return _fight_feet(r, root, free_side)


## A sola de apoio conserva o lugar e a orientação enquanto o quadril avança
## ou gira. A perna que golpeia solta o apoio e o retoma no fim do arco.
func _fight_feet(r: Array, root: Vector3, free_side: int) -> Vector3:
	var pelvis: Quaternion = r[B.RAIZ]
	var inv := pelvis.inverse()
	var lead := _reach * 0.19
	var opening := _reach * 0.075
	var left := Vector3(0.0, _ankle, lead)
	var right := Vector3(0.0, _ankle, -lead)
	var hip_l := _rest_root + pelvis * _left_hip - Vector3.RIGHT * opening
	var hip_r := _rest_root + pelvis * _right_hip + Vector3.RIGHT * opening
	var lift := smoothstep(0.0, 0.24, fight_phase) * (1.0 - smoothstep(0.65, 0.98, fight_phase))
	for side: int in [1, -1]:
		if free_side == side and lift >= 0.99:
			continue
		var hip := hip_l if side == 1 else hip_r
		var dx := hip.x + root.x - _ankle_x * side
		var dz := hip.z + root.z - lead * side
		var limit := _ankle - hip.y + sqrt(maxf(0.001, _reach * _reach * 0.99 - dx * dx - dz * dz))
		root.y = _soft_min(root.y, limit)
	for side: int in [1, -1]:
		if free_side == side and lift >= 1.0:
			continue
		var hip := hip_l if side == 1 else hip_r
		var foot := left if side == 1 else right
		if free_side != side:
			_plant(r, side, hip + root, foot, inv)
			continue
		var b := B.COXA_E if side == 1 else B.COXA_D
		var thigh: Quaternion = r[b]
		var shin: Quaternion = r[b + 1]
		var ankle: Quaternion = r[b + 2]
		_plant(r, side, hip + root, foot, inv)
		r[b] = (r[b] as Quaternion).slerp(thigh, lift)
		r[b + 1] = (r[b + 1] as Quaternion).slerp(shin, lift)
		r[b + 2] = (r[b + 2] as Quaternion).slerp(ankle, lift)
	return root


func _stand(r: Array) -> void:
	var sway := sin(t * 0.7 + _var * 3.0)
	_leg(r, 1, 0, 2, 0, 2.5 + sway * 0.8)
	_leg(r, -1, 0, 2, 0, 2.5 - sway * 0.8)
	_arm(r, 1, 2 + sin(t * 0.9) * 1.5, 5, 10)
	_arm(r, -1, 2 - sin(t * 0.9) * 1.5, 5, 10)
	r[B.RAIZ] = qz(sway * 1.2)
	r[B.COLUNA] = qz(-sway * 0.8)
	_breath(r)


## Em pé sem apoio externo. A bacia repousa mais sobre uma perna e só muda
## de lado de tempos em tempos. As duas solas permanecem no chão.
func _wait(r: Array) -> Vector3:
	# O peso muda de perna devagar. Longe, as pernas valem por quatro atualizações.
	_wait_n = (_wait_n + 1) % 4 if lod > 0 else 0
	if _wait_n == 0 or _wait_legs.is_empty():
		_wait_pelvis(r)
		if lod > 0:
			_wait_legs = r.slice(13, 19)
			_wait_legs.append(r[B.RAIZ])
	else:
		for b in 6:
			r[13 + b] = _wait_legs[b]
		r[B.RAIZ] = _wait_legs[6]
	if _clip and _mode == "tronco" and hold == "":
		return _wait_root      # o clipe cobre da cintura para cima
	_wait_torso(r)
	return _wait_root


func _wait_pelvis(r: Array) -> void:
	var habit := _var * 2.0 - 1.0
	var cycle := t * (0.55 + _var * 0.22)
	var shift := 2.0 * smoothstep(-0.38, 0.38, sin(cycle)) - 1.0
	var weight := 0.8 * shift + 0.2 * habit
	var pelvis := qz(weight * 2.5)
	var root := Vector3(_ankle_x * 0.54 * weight, -_reach * 0.017, 0.0)
	var step := _reach * 0.055 * habit
	var inv := pelvis.inverse()
	r[B.RAIZ] = pelvis
	_plant(r, 1, _rest_root + root + pelvis * _left_hip, Vector3(0, _ankle, step), inv, Vector3(0.012, 0.16, 0))
	_plant(r, -1, _rest_root + root + pelvis * _right_hip, Vector3(0, _ankle, -step), inv, Vector3(-0.012, -0.16, 0))
	_wait_root = root
	_wait_weight = weight


func _wait_torso(r: Array) -> void:
	var habit := _var * 2.0 - 1.0
	var weight := _wait_weight
	# Breves olhares alternados, com pausas entre eles. A mão acompanha a
	# transferência de peso e fica relaxada enquanto a pessoa espera.
	var glance := sin(t * (0.8 + _var * 0.33) + 1.8) if action == "" else 0.0
	glance *= smoothstep(0.68, 0.96, absf(glance))
	r[B.COLUNA] = qz(-3.6 * weight) * qx(3.0 * _age)
	r[B.PEITO] = qy(4.5 * glance)
	r[B.CABECA] = qy((19.0 + 6.0 * habit) * glance) * qz(1.8 * weight)
	_arm(r, 1, 3.0 - 3.0 * weight, 5.0, 11.0 + 6.0 * habit)
	_arm(r, -1, 3.0 + 3.0 * weight, 5.0, 11.0 - 6.0 * habit)
	_breath(r)


## Cinemática da passada. A fase representa um ciclo de dois passos. A distância
## percorrida nos quadros pulados pelo LOD também entra na fase, mesmo se a velocidade mudou.
func _advance_gait(delta: float) -> void:
	if pose != "andar" and pose != "correr" and pose != "esgueirar":
		return
	var sneak := pose == "esgueirar"
	var v := maxf(0.0, speed)
	if v != _stride_speed or _adjusting_stride or _sneaking != sneak:
		# Uma fuga pode mudar a velocidade de um quadro para o outro. A fase
		# segue a distância real, mas o comprimento da passada muda aos poucos.
		var starting := _stride_speed < 0.0
		_stride_speed = v
		_sneaking = sneak
		var normalized := v * _speed_scale
		var target_run := 0.0 if sneak else smoothstep(1.95, 3.05, normalized)
		_run = target_run if starting else move_toward(_run, target_run, 3.6 * delta)
		var walk := clampf(0.42 + 0.87 * normalized, 0.45, 1.84)
		var jog := clampf(1.15 + 0.41 * normalized, 1.94, 3.06)
		var length := _reach * _style * lerpf(walk, jog, _run) * (0.76 if sneak else 1.0)
		_stride = length if starting else move_toward(_stride, length, _reach * 5.0 * delta)
		_adjusting_stride = _run != target_run or _stride != length
		_stance = lerpf(0.61 - 0.045 * smoothstep(0.3, 1.9, normalized), 0.31, _run)
	_phase = fposmod(_phase + delta * v / maxf(_stride, 0.1), 1.0)


## A altura já foi resolvida pela física do jogador ou pelo caminho do NPC.
## Estima a componente longitudinal da ladeira sem lançar raios por pé.
## Desconsidera teleportes, guias e degraus isolados.
func _track_grade(delta: float) -> void:
	if lod > 2 or not sk.is_inside_tree():
		_last_ground = Vector3.INF
		_grade = 0.0
		_slope = 0.0
		return
	var xf := sk.global_transform
	var move := xf.origin - _last_ground
	_last_ground = xf.origin
	var distance_sq := move.x * move.x + move.z * move.z
	if _planted and distance_sq >= 1.0:
		_clear_steps()
	var target := 0.0
	if distance_sq > 0.000004 and distance_sq < 1.0 and move.y * move.y < 0.25 * distance_sq:
		target = move.y * (move.x * xf.basis.z.x + move.z * xf.basis.z.z) / distance_sq
	_grade = lerpf(_grade, target, minf(delta * 16.0, 1.0))
	if absf(_grade) < 0.0001:
		_grade = 0.0
	_slope = atan(_grade)


## Trajetória do tornozelo. Durante o apoio o pé recua na velocidade do corpo.
## Calcanhar e ponta servem de pivô no início e no fim. Na volta, o pé ganha
## altura e passa pelo outro, chegando ao chão sem saltar de posição nem de velocidade.
## (x, y, z) = (inclinação do pé em radianos, altura, avanço).
func _foot_path(phase: float, strength: float) -> Vector3:
	var u := maxf(phase - _stance, 0.0) / (1.0 - _stance)
	# Na corrida o apoio começa mais perto do quadril. Antecipar o retorno no
	# ar evita esticar o joelho até o limite logo antes da aterrissagem.
	var curve := u * (1.0 - u)
	var swing := u * u * (3.0 - 2.0 * u) + 1.8 * curve * curve * (1.0 - 2.0 * u)
	var z := _stride * (lerpf(0.46, 0.40, _run) * _stance - phase + swing)
	var heel := lerpf(-0.16, -0.05, _run) * strength
	var toe := lerpf(0.32, 0.62, _run) * strength
	var pitch: float
	var lift := 0.0
	if phase < _stance:
		var contact := phase / _stance
		pitch = heel * (1.0 - smoothstep(0.0, 0.20, contact)) + toe * smoothstep(0.67, 1.0, contact)
	else:
		var peak := toe * 1.36
		pitch = lerpf(toe, peak, smoothstep(0.0, 0.20, u))
		pitch = lerpf(pitch, heel, smoothstep(0.20, 0.86, u))
		var arc := sin(u * PI)
		lift = _reach * arc * arc * strength * (0.065 + _run * (0.21 - 0.05 * u))
	var pivot := H * (0.11 if pitch >= 0.0 else -0.029)
	# O pivô fica no plano inclinado e o avanço em Z continua horizontal,
	# acompanhando a velocidade medida na projeção do chão.
	pitch -= _slope
	var c := cos(pitch)
	var s := sin(pitch)
	var y := z * _grade + _ankle * c + pivot * (sin(_slope) + s) + lift
	return Vector3(pitch, y, z + _ankle * s + pivot * (cos(_slope) - c))


func _clear_steps() -> void:
	_footprints.fill(Vector3.INF)
	_offsets.fill(Vector3.ZERO)
	_planted = false


## A passada retilínea já compensa o avanço. Ao virar, desviar ou frear,
## conserva também a posição e a direção da pegada no mundo. A marca é da
## sola plana para não anular o giro do tornozelo sobre calcanhar e ponta.
## O ajuste (x, giro, z) cede em curvas fechadas e se desfaz no ar.
func _foot_lock(i: int, phase: float, xf: Transform3D, yaw: float) -> Vector3:
	if phase >= _stance:
		_footprints[i] = Vector3.INF
		return _offsets[i] * (1.0 - smoothstep(_stance, lerpf(_stance, 1.0, 0.55), phase))
	var x := _ankle_x if i == 0 else -_ankle_x
	var z := _stride * (lerpf(0.46, 0.40, _run) * _stance - phase)
	var mark := _footprints[i]
	if mark == Vector3.INF:
		mark = xf * Vector3(x, 0.0, z)
		mark.y = yaw
		_footprints[i] = mark
		_offsets[i] = Vector3.ZERO
	else:
		var local := Vector3(mark.x - xf.origin.x, 0.0, mark.z - xf.origin.z) * xf.basis
		var limit := _ankle_x * 0.72
		var dx := clampf(local.x - x, -limit, limit)
		var dz := clampf(local.z - z, -_reach * 0.125, _reach * 0.125)
		_offsets[i] = Vector3(dx, clampf(angle_difference(yaw, mark.y), -0.36, 0.36), dz)
	return _offsets[i]


## Limite de altura do quadril para o pé não perder o chão na passada longa.
func _hip_limit(hip: Vector3, foot: Vector3) -> float:
	var dz := foot.z - hip.z
	return foot.y - hip.y + sqrt(maxf(0.0, _reach * _reach * 0.983 - dz * dz))


## Aproxima o limite aos poucos para o joelho não travar no fim do arco.
func _soft_min(x: float, y: float) -> float:
	var band := _reach * 0.095
	var u := maxf(0.0, 1.0 - absf(x - y) / band)
	return minf(x, y) - 0.25 * band * u * u


## Resolve a cadeia de dois ossos na direção do tornozelo. As duas inclinações
## originais do joelho são descontadas antes de aplicar as rotações. Compensa o
## balanço lateral e o giro da bacia, de modo que a sola continue no mesmo lugar.
func _plant(r: Array, side: int, hip: Vector3, foot: Vector3, inv: Quaternion, offset := Vector3.ZERO) -> void:
	var b := B.COXA_E if side == 1 else B.COXA_D
	var down := hip.y - foot.y
	var forward := foot.z - hip.z
	var dx := _ankle_x * side + offset.x - hip.x
	var local_dx := _rest_dx * side
	var vertical := sqrt(maxf(down * down + dx * dx - local_dx * local_dx, 0.0001))
	var tilt := atan2(dx, down) - atan2(local_dx, vertical)
	var d2 := vertical * vertical + forward * forward
	var d := sqrt(d2)
	var thigh := atan2(forward, vertical) + acos(clampf((_a2 + d2 - _b2) / (2.0 * _thigh * d), -1.0, 1.0))
	var knee := PI - acos(clampf((_a2 + _b2 - d2) / _twice_ab, -1.0, 1.0))
	var lateral := Quaternion(Vector3.BACK, tilt)
	var upper := lateral * Quaternion(Vector3.RIGHT, _rest_thigh - thigh)
	var bend := Quaternion(Vector3.RIGHT, knee + _rest_shin - _rest_thigh)
	r[b] = inv * upper
	r[b + 1] = bend
	var angle := Quaternion(Vector3.RIGHT, foot.x)
	if offset.y != 0.0:
		angle = Quaternion(Vector3.UP, offset.y) * angle
	r[b + 2] = (upper * bend).inverse() * angle


func _locomotion(r: Array, p: String) -> Vector3:
	var sneak := p == "esgueirar"
	var a := _phase * TAU
	var strength := smoothstep(0.0, 1.10, speed * _speed_scale) * (0.7 if sneak else 1.0)
	var weight := sin(a - 0.14)
	var amplitude := strength * (1.0 - 0.22 * _age)
	_gait_upper(r, amplitude, sneak)
	var pelvis: Quaternion = r[B.RAIZ]
	var left := _foot_path(_phase, strength)
	var right_phase := _phase + 0.5 if _phase < 0.5 else _phase - 0.5
	var right := _foot_path(right_phase, strength)
	var lock_l := Vector3.ZERO
	var lock_r := Vector3.ZERO
	var walking := _street_motion and not sneak
	if walking and sk.is_inside_tree():
		var xf := sk.global_transform
		var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
		lock_l = _foot_lock(0, _phase, xf, yaw)
		lock_r = _foot_lock(1, right_phase, xf, yaw)
		_planted = true
		left.z += lock_l.z
		right.z += lock_r.z
		left.y += lock_l.z * _grade
		right.y += lock_r.z * _grade
	var bob := 0.5 + 0.5 * cos(2.0 * a - 0.58)
	var drop := lerpf(0.018 + 0.051 * bob, 0.084 + 0.055 * cos(2.0 * a - 1.8), _run)
	var root := Vector3(weight * _reach * 0.033 * amplitude, -_reach * drop, 0)
	if sneak:
		root.y -= _reach * 0.21
	var hip_l := _rest_root + pelvis * _left_hip
	var hip_r := _rest_root + pelvis * _right_hip
	root.y = _soft_min(root.y, _soft_min(_hip_limit(hip_l, left), _hip_limit(hip_r, right)))
	var inv := pelvis.inverse()
	_plant(r, 1, hip_l + root, left, inv, lock_l)
	_plant(r, -1, hip_r + root, right, inv, lock_r)
	# Tronco e braços vêm do passo gravado desta pessoa. A idade curva as costas e o corpo pende
	# para a frente ao arrancar e para trás ao frear.
	var lean := _age * 5.0 - 11.0 * _run + clampf(_surge * 1.5, -9.0, 8.0) * (1.0 - _age * 0.5)
	r[B.COLUNA] = r[B.COLUNA] * qx(lean)
	if carrying:
		_carry(r)
	_head(r, -lean * 0.8 - (30.0 if sneak else 0.0))
	if walking:
		# A cabeça aponta primeiro para a próxima rua. O peito segue e o
		# corpo inclina para dentro, sobretudo na corrida. O desvio de ombro
		# tem preferência se outro morador estiver passando.
		if absf(turn) > 0.001 and action == "":
			var bend := rad_to_deg(turn) * strength * (1.0 - absf(dodge))
			r[B.PEITO] = r[B.PEITO] * qy(0.23 * bend) * qz(-bend * (0.07 + 0.09 * _run))
			r[B.CABECA] = r[B.CABECA] * qy(0.65 * bend)
	return root


## Resolve o cotovelo no plano do braço até o aro, sem alongar os ossos.
func _hold_wheel(r: Array, side: int, root: Vector3) -> void:
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	var shoulder := _rest_root + root
	var parent := Quaternion.IDENTITY
	for bone in [B.COLUNA, B.PEITO, arm - 1, arm]:
		shoulder += parent * sk.get_bone_rest(bone).origin
		parent *= r[bone]
	var upper := sk.get_bone_rest(arm + 1).origin
	var lower := sk.get_bone_rest(arm + 2).origin
	# Até um quarto de volta a mão vai com o aro; daí em diante ela escorrega por ele.
	var turn := clampf(wheel_turn, -1.25, 1.25)
	var a := 0.12 - side * turn
	# o aro é inclinado: subir nele também leva para a frente
	var up := Vector3(0, cos(0.52), sin(0.52))
	var into := Vector3(0, -sin(0.52), cos(0.52))
	var out := Vector3(side * cos(a), 0, 0) + up * sin(a)
	var along := Vector3(-side * sin(a), 0, 0) + up * cos(a)
	# a palma encosta por fora do aro e os dedos dão a volta por trás dele
	_reach_hand(r, side, shoulder, parent, upper, lower, _wheel_center + out * (_wheel_grip + 0.026) - into * 0.078, Vector3(side * 0.5, -1, 0))
	_set_hand(r, side, into - out * 0.10, along)


## Leva cada mão de `hands` (ver car_transition) ao ponto pedido, com o peso dela.
func _place_hands(r: Array, root: Vector3, hands: Dictionary) -> void:
	for side: int in hands:
		var h: Array = hands[side]
		var arm := B.BRACO_E if side == 1 else B.BRACO_D
		var before := r.slice(arm, arm + 3)
		_hand_to(r, side, root, h[0], (h[4] as Vector3) + Vector3(side * 0.35, 0, -0.1))
		_set_hand(r, side, h[1], h[2])
		for i in 3:
			r[arm + i] = (before[i] as Quaternion).slerp(r[arm + i], float(h[3]))


## Leva o pulso até `wrist` (no corpo) por cinemática inversa; o cotovelo dobra para `pole`.
func _hand_to(r: Array, side: int, root: Vector3, wrist: Vector3, pole: Vector3) -> void:
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	var shoulder := _rest_root + root
	var parent := Quaternion.IDENTITY
	for bone in [B.RAIZ, B.COLUNA, B.PEITO, arm - 1, arm]:
		if bone != B.RAIZ:
			shoulder += parent * sk.get_bone_rest(bone).origin
		if bone != arm:
			parent *= r[bone]
	_reach_hand(r, side, shoulder, parent, sk.get_bone_rest(arm + 1).origin, sk.get_bone_rest(arm + 2).origin, wrist, pole)


func _reach_hand(r: Array, side: int, shoulder: Vector3, parent: Quaternion, upper: Vector3, lower: Vector3, wrist: Vector3, pole: Vector3) -> void:
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	var axis := (wrist - shoulder).normalized()
	var distance := clampf(shoulder.distance_to(wrist), 0.05, upper.length() + lower.length() - 0.001)
	var along := (upper.length_squared() - lower.length_squared() + distance * distance) / (2.0 * distance)
	var bend := pole.slide(axis).normalized()
	var elbow := axis * along + bend * sqrt(maxf(0.0, upper.length_squared() - along * along))
	r[arm] = Quaternion(upper.normalized(), parent.inverse() * elbow.normalized())
	var forearm := parent * (r[arm] as Quaternion)
	r[arm + 1] = Quaternion(lower.normalized(), forearm.inverse() * (axis * distance - elbow).normalized())


func _through_door(r: Array, hip: float) -> Vector3:
	var k := _door_seated
	var side := _door_side
	var pull := _door_force
	var reach := maxf(_door_reach, pull)
	var duck := sin(PI * k)
	# O quadril baixa antes de passar pela coluna do carro. A cabeça acompanha
	# a inclinação e volta ao encosto depois que a perna de fora passou.
	var root := _sit(r, "car_driver" if _door_driver else "car_passenger", hip)
	var seated := r.duplicate()
	r.fill(Quaternion.IDENTITY)
	_stand(r)
	_head(r)
	var sit := smoothstep(0.0, 0.70, k)
	root *= sit
	root.z -= 0.046 * H * pull * (1.0 - sit)
	root.y -= 0.032 * H * pull * (1.0 - sit)
	for i in r.size():
		r[i] = (r[i] as Quaternion).slerp(seated[i], sit)
	# Ao passar da flexão para o encosto a coluna cruza a vertical. Inclinar
	# também para o lado mantém a cabeça dos mais altos sob a calha do teto.
	var tuck := (1.0 - smoothstep(0.70, 0.96, k)) * smoothstep(0.34, 0.60, k)
	var bend := 42.0 * duck * (1.0 - smoothstep(0.60, 0.89, k))
	r[B.COLUNA] = r[B.COLUNA] * qz(-side * _car_recline * tuck) * qx(bend + 9.0 * reach * (1.0 - k) - 18.0 * pull)
	r[B.PEITO] = r[B.PEITO] * qy(side * (14.0 * duck + 12.0 * pull)) * qz(-side * (10.0 * duck + 6.0 * reach))
	r[B.CABECA] = r[B.CABECA] * qx(-13.0 * duck + 12.0 * pull) * qy(side * reach * 15.0)
	# Um pé atravessa a soleira, o outro ainda sustenta o peso. Depois o
	# segundo recolhe sob o painel. A altura do pé depende do porte da pessoa.
	var ankle := float(j.get("ankle", 0.07))
	for s: int in [side, -side]:
		var step := smoothstep(0.30, 1.0, k) if s == side else smoothstep(0.0, 0.64, k)
		var lift := sin(PI * step)
		var foot := Vector3(0, lerpf(ankle, maxf(ankle, seat_h + H * 0.055 - _thigh), step) + 0.10 * H * lift,
			minf(_car_foot_z, _thigh * 1.44) * step - 0.12 * H * pull * s * side * (1.0 - sit))
		var leg := B.COXA_E if s == 1 else B.COXA_D
		var rest := r.slice(leg, leg + 3)
		_leg_ik(r, s, root, foot, 7.0 * lift, 4.0 + 13.0 * lift + 7.0 * pull)
		var weight := maxf(smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.90, 1.0, k)), pull)
		for i in 3:
			r[leg + i] = (rest[i] as Quaternion).slerp(r[leg + i], weight)
		# A mão do lado da porta vai da maçaneta ao puxador interno. No puxão
		# firme os dois cotovelos recuam e o tronco recebe a carga.
		var arm := B.BRACO_E if s == 1 else B.BRACO_D
		var upper: Quaternion = r[arm]
		var lower: Quaternion = r[arm + 1]
		var hand := maxf(reach, duck * 0.68) if s == side else maxf(pull, duck * 0.48)
		if s == side:
			_arm(r, s, 46.0 - 22.0 * pull, 8.0 + 53.0 * k, 19.0 + 51.0 * pull, 0.0, 12.0 - 31.0 * k)
		else:
			_arm(r, s, 43.0 - 17.0 * pull, 10.0, 34.0 + 38.0 * pull, 0.0, 11.0)
		r[arm] = upper.slerp(r[arm], hand)
		r[arm + 1] = lower.slerp(r[arm + 1], hand)
	return root


## Perna por cima da rabeta: o pé de apoio fica no chão, a outra perna sobe por trás, atravessa e
## desce do outro lado, com o tronco apoiado nas manoplas.
func _swing_over(r: Array, hip: float) -> Vector3:
	var k := _door_seated
	var root := _motorcycle(r, "moto_parada")
	var astride := r.duplicate()
	r.fill(Quaternion.IDENTITY)
	_stand(r)
	_head(r)
	var sit := smoothstep(0.34, 1.0, k)
	for i in r.size():
		r[i] = (r[i] as Quaternion).slerp(astride[i], sit)
	var up := sin(PI * smoothstep(0.0, 1.0, k))
	root = root * sit + Vector3(0, 0.05 * H * up * (1.0 - sit), 0)
	r[B.COLUNA] = r[B.COLUNA] * qx(24.0 * up + _door_lean * 0.6) * qz(-_door_side * 13.0 * up)
	r[B.PEITO] = r[B.PEITO] * qx(8.0 * up + _door_lean * 0.4)
	r[B.CABECA] = r[B.CABECA] * qx(-16.0 * up + _door_lean * 0.5)
	# apoio: a sola fica onde estava enquanto o quadril passa por cima do banco
	var ankle := float(j.get("ankle", 0.07))
	var hip_y := hip + root.y
	var wide := lerpf(_ankle_x + 0.03, 0.27, sit)
	_leg_ik(r, _door_side, root, Vector3(0, ankle, lerpf(0.0, 0.12, sit)), 0.0, rad_to_deg(atan2(wide - _ankle_x, maxf(hip_y - ankle, 0.2))))
	var leg := B.COXA_E if _door_side == 1 else B.COXA_D
	r[leg + 2] = ((r[leg] as Quaternion) * (r[leg + 1] as Quaternion)).inverse() * qy(_door_side * 7.0)
	# a perna que passa: abre e recua até o alto da rabeta, depois fecha do outro lado
	var other := B.COXA_D if _door_side == 1 else B.COXA_E
	var rest := r.slice(other, other + 3)
	var arc := smoothstep(0.04, 0.40, k) * (1.0 - smoothstep(0.62, 0.96, k))
	_leg(r, -_door_side, lerpf(-34.0, 30.0, smoothstep(0.4, 0.8, k)), 78.0, 22.0, lerpf(58.0, 62.0, k))
	for i in 3:
		r[other + i] = (rest[i] as Quaternion).slerp(r[other + i], arc)
	return root


func _sit(r: Array, p: String, hip: float) -> Vector3:
	var thigh := hip - float(j.get("knee", 0.5))
	_leg(r, 1, 88, 88, 0, 5)
	_leg(r, -1, 88, 88, 0, 5)
	var target_hip := seat_h + 0.055 * H
	if p == "sentado_alto":
		_leg(r, 1, 80, 60, 10, 4)
		_leg(r, -1, 80, 70, 10, 4)
	var root := Vector3(0, target_hip - hip, -thigh * 0.1)
	match p:
		"car_driver", "car_passenger":
			var driver := p == "car_driver"
			r[B.COLUNA] = qx(-_car_recline)
			_head(r, _car_recline * 0.75)
			# Crianças não precisam esticar as pernas até o piso. Adultos
			# apoiam os pés à frente do banco, sob o painel ou a fileira anterior.
			var ankle := float(j.get("ankle", 0.07))
			var foot := Vector3(0, maxf(ankle, target_hip - thigh), minf(_car_foot_z, thigh * 1.44))
			for side in [-1, 1]:
				_leg_ik(r, side, root, foot, 0.0, 4.0)
				if driver:
					_hold_wheel(r, side, root)
				else:
					_arm(r, side, 28, 9, 55)
		"sentado_mesa":
			_arm(r, 1, 48, 8, 78 + 6 * sin(t * 1.3))
			_arm(r, -1, 48, 8, 80 + 6 * sin(t * 1.1 + 1.0))
			r[B.COLUNA] = qx(6)
			_head(r, 12)
		"comer":
			var c := 0.5 + 0.5 * sin(t * 1.9)
			_arm(r, -1, 35 + 30 * c, 12, 80 + 60 * c)
			_arm(r, 1, 40, 8, 80)
			r[B.COLUNA] = qx(8)
			_head(r, 8 - 8 * c)
		"dirigir":
			_arm(r, 1, 52, 10, 48)
			_arm(r, -1, 52, 10, 48)
			_head(r)
		"balanco":
			var s := sin(t * 2.2)
			_arm(r, 1, 150, 10, 20)
			_arm(r, -1, 150, 10, 20)
			_leg(r, 1, 88 - 30 * s, 88 - 40 * s)
			_leg(r, -1, 88 - 30 * s, 88 - 40 * s)
			r[B.RAIZ] = qx(-12 * s)
		_:
			_arm(r, 1, 24, 10, 52)
			_arm(r, -1, 24, 10, 52)
			r[B.COLUNA] = qx(-4)
			_head(r)
	_breath(r)
	return root


func _lie(r: Array, p: String, hip: float) -> Vector3:
	var tilt := -90.0
	if p == "reclinado":
		tilt = -58.0
	r[B.RAIZ] = qx(tilt)
	var body_r := 0.075 * H
	var root := Vector3(0, lie_h + body_r - hip, 0)
	match p:
		"morto", "caido":
			_arm(r, 1, 10, 55, 15)
			_arm(r, -1, 20, 40, 35)
			_leg(r, 1, 6, 10, 20, 8)
			_leg(r, -1, -4, 25, 20, 4)
			r[B.CABECA] = qy(35) * qz(10)
			root = Vector3(0, 0.12 - hip, 0)
			return root
		"reclinado":
			_leg(r, 1, 50, 35)
			_leg(r, -1, 50, 40)
			_arm(r, 1, 20, 25, 70)
			_arm(r, -1, 10, 140, 120)
			root = Vector3(0, lie_h + 0.2 - hip, -0.05)
		"intimidade":
			_arm(r, 1, 30, 40, 70 + 10 * sin(t * 1.4))
			_arm(r, -1, 25, 30, 60 - 10 * sin(t * 1.2))
			_leg(r, 1, 8, 15 + 6 * sin(t * 1.3))
			_leg(r, -1, 4, 10)
			r[B.CABECA] = qy(30 * sin(t * 0.4 + _var))
		_:
			_arm(r, 1, 8, 10, 30)
			_arm(r, -1, 30, 8, 85)
			_leg(r, 1, 4, 12, 15)
			_leg(r, -1, 2, 6, 15)
			r[B.CABECA] = qy(18)
	var br := sin(t * 1.2 + _var * 4.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.5 * br)
	return root


func _swim(r: Array) -> Vector3:
	r[B.RAIZ] = qx(84)
	var a := t * 2.6
	_arm(r, 1, 90 + 90 * sin(a), 14, 20)
	_arm(r, -1, 90 + 90 * sin(a + PI), 14, 20)
	_leg(r, 1, 10 * sin(a * 2.0), 10)
	_leg(r, -1, 10 * sin(a * 2.0 + PI), 10)
	r[B.CABECA] = qx(-40)
	return Vector3(0, -float(j.get("hip", 0.9)) + 0.05, 0)


func _prone(r: Array, hip: float) -> Vector3:
	## De bruços: barriga no chão, cabeça para a frente (+Z), rosto virado de lado.
	r[B.RAIZ] = qx(90)
	_arm(r, 1, 150, 30, 70)
	_arm(r, -1, 20, 30, 20)
	_leg(r, 1, -4, 18, -30, 6)
	_leg(r, -1, 2, 6, -30, 3)
	r[B.CABECA] = qy(55)
	var br := sin(t * 1.2 + _var * 4.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.2 * br)
	return Vector3(0, 0.12 - hip, 0)


## Uma pose-chave do levantar: [rotações, quadril].
func _key(name: String, hip: float) -> Array:
	var r := _base()
	var root := Vector3.ZERO
	var knee_h := float(j.get("knee", 0.5))
	match name:
		"costas":
			_lie(r, "caido", hip)
			r[B.RAIZ] = qx(-90)
			_arm(r, 1, 10, 40, 20)
			_arm(r, -1, 10, 40, 20)
			_leg(r, 1, 4, 10, 15)
			_leg(r, -1, 4, 12, 15)
			r[B.CABECA] = Quaternion.IDENTITY
			root = Vector3(0, 0.12 - hip, 0)
		"sentar_chao":
			# senta no chão, pernas para a frente, mãos apoiadas atrás
			r[B.RAIZ] = qx(-18)
			r[B.COLUNA] = qx(10)
			_leg(r, 1, 95, 45, 10, 6)
			_leg(r, -1, 88, 70, 5, 6)
			_arm(r, 1, -35, 14, 8)
			_arm(r, -1, -35, 14, 8)
			_head(r, 10)
			root = Vector3(0, 0.1 - hip, 0)
		"ajoelhar":
			# um joelho no chão, o outro pé plantado na frente, mão no joelho
			r[B.COLUNA] = qx(22)
			r[B.PEITO] = qx(6)
			_leg(r, 1, 4, 92, -40)
			_leg(r, -1, 88, 92, 0, 4)
			_arm(r, 1, 30, 10, 30)
			_arm(r, -1, 55, 6, 40)
			_head(r, -8)
			root = Vector3(0, 0.06 + (hip - knee_h) - hip, 0)
		"agachar":
			_leg(r, 1, 55, 85, -30, 5)
			_leg(r, -1, 62, 95, -30, 5)
			r[B.COLUNA] = qx(30)
			_arm(r, 1, 40, 10, 40)
			_arm(r, -1, 40, 10, 40)
			_head(r, -10)
			root = Vector3(0, -hip * 0.3, -0.05 * H)
		"brucos":
			_prone(r, hip)
			_arm(r, 1, 150, 20, 90)
			_arm(r, -1, 150, 20, 90)
			r[B.CABECA] = qy(30)
			root = Vector3(0, 0.12 - hip, 0)
		"flexao":
			# empurra o chão: braços esticados embaixo do peito, peito sobe, quadril baixo
			r[B.RAIZ] = qx(72)
			r[B.COLUNA] = qx(-14)
			r[B.PEITO] = qx(-12)
			_arm(r, 1, 78, 12, 6)
			_arm(r, -1, 78, 12, 6)
			_leg(r, 1, -8, 10, -40)
			_leg(r, -1, -8, 10, -40)
			_head(r, -25)
			root = Vector3(0, 0.22 - hip, 0)
		"quatro":
			# de quatro: quadril volta para cima dos joelhos
			r[B.RAIZ] = qx(70)
			r[B.COLUNA] = qx(8)
			_leg(r, 1, 80, 100, -30)
			_leg(r, -1, 80, 100, -30)
			_arm(r, 1, 62, 10, 4)
			_arm(r, -1, 62, 10, 4)
			_head(r, -40)
			root = Vector3(0, 0.08 + (hip - knee_h) - hip, -0.1 * H)
		_:
			_stand(r)
	return [r, root]


func _getup(p: String, hip: float) -> Array:
	## Levantar de costas: deitado -> senta -> um joelho -> agacha -> em pé, indo para a frente.
	## De bruços: deitado -> flexão -> de quatro -> um joelho -> em pé.
	var keys: Array
	var times: Array
	var fwd := getup_offset(p, H)
	if p == "levantar_costas":
		keys = ["costas", "sentar_chao", "ajoelhar", "agachar", "em_pe"]
		times = [0.0, 0.45, 0.95, 1.3, 1.7]
	else:
		keys = ["brucos", "flexao", "quatro", "ajoelhar", "em_pe"]
		times = [0.0, 0.45, 0.85, 1.35, 1.9]
	var shift: Array = [0.0, 0.0, fwd * 0.75, fwd, fwd] if p == "levantar_costas" else [0.0, 0.0, fwd * 0.6, fwd, fwd]
	var i := 0
	while i < times.size() - 2 and pose_t > float(times[i + 1]):
		i += 1
	var k := clampf((pose_t - float(times[i])) / maxf(float(times[i + 1]) - float(times[i]), 0.01), 0.0, 1.0)
	k = smoothstep(0.0, 1.0, k)
	var a := _key(keys[i], hip)
	var b := _key(keys[i + 1], hip)
	var ra: Array = a[0]
	var rb: Array = b[0]
	var out: Array = []
	out.resize(ra.size())
	for n in ra.size():
		out[n] = (ra[n] as Quaternion).slerp(rb[n], k)
	var root := (a[1] as Vector3).lerp(b[1], k)
	root.z += lerpf(float(shift[i]), float(shift[i + 1]), k)
	return [out, root]


func _lean_over(r: Array, hip: float) -> Vector3:
	## Debruçado num parapeito ou balcão à frente: antebraços em cima, tronco inclinado,
	## peso numa perna, cabeça olhando para longe e de vez em quando para baixo.
	var sway := sin(t * 0.5 + _var * 3.0)
	_leg(r, 1, -6, 4, 6, 3)
	_leg(r, -1, 8, 16, 0, 2)
	var chest_y := float(j.get("chest", 1.2))
	var lean := clampf(rad_to_deg(acos(clampf((lean_h - hip * 0.95) / maxf(chest_y - hip, 0.1), -1.0, 1.0))) * 0.55, 12.0, 48.0)
	r[B.RAIZ] = qx(8) * qy(sway * 3.0)
	r[B.COLUNA] = qx(lean * 0.55)
	r[B.PEITO] = qx(lean * 0.35)
	_arm(r, 1, 62 - lean * 0.3, 16, 105, 0, 22)
	_arm(r, -1, 60 - lean * 0.3, 16, 110, 0, 26)
	look = sin(t * 0.25 + _var * 7.0) * 0.5
	_head(r, -lean * 0.7 + 18.0 * maxf(sin(t * 0.18 + _var), 0.0))
	_breath(r, 0.8)
	return Vector3(0, -0.01 * H, -0.05 * H + lean_off)


func _lean_back(r: Array) -> Vector3:
	## Encostado na parede de costas: quadril para a frente, um pé apoiado na parede,
	## braços cruzados ou mão no bolso, olhando o movimento.
	var sway := sin(t * 0.6 + _var * 2.0)
	r[B.RAIZ] = qx(-7)
	r[B.COLUNA] = qx(-3)
	_leg(r, 1, 6, 4, 0, 4)
	_leg(r, -1, 32, 78, -10, 8)
	if int(_var * 10.0) % 2 == 0:
		_arm(r, 1, 30, 4, 118, 0, 45)
		_arm(r, -1, 32, 4, 115, 0, 45)
	else:
		_arm(r, 1, -6, 10, 35, 30)
		_arm(r, -1, 2, 8, 12)
	look = sin(t * 0.3 + _var * 5.0) * 0.7
	_head(r, -4 + sway * 2.0)
	_breath(r)
	return Vector3(0, 0, 0.04 * H + lean_off)


# ------------------------------------------------------------------ armas

## Braços e tronco segurando a arma (por cima do andar, da corrida e do parado).
func _weapon_layer(r: Array) -> void:
	var pitch := clampf(aim_pitch, -50.0, 50.0)
	var shake := arm_hurt * 3.0 * sin(t * 17.0)
	match hold:
		"pistola", "revolver", "spray":
			if aiming:
				_arm(r, -1, 84 + pitch + shake, 0, 12, 0, 14)
				_arm(r, 1, 78 + pitch + shake, 0, 42, 0, 28)
				r[B.PEITO] = r[B.PEITO] * qy(-6)
				r[B.MAO_E] = qz(-25)
				_head(r, -pitch * 0.6)
			else:
				_arm(r, -1, 30, 4, 35, 0, 12)
		"fuzil", "smg", "espingarda":
			if aiming:
				_arm(r, -1, 48 + pitch * 0.8 + shake, -8, 98, 0, 30)
				_arm(r, 1, 74 + pitch + shake, 0, 32, 0, 42)
				r[B.PEITO] = r[B.PEITO] * qy(-18)
				r[B.COLUNA] = r[B.COLUNA] * qy(-6)
				r[B.CABECA] = r[B.CABECA] * qy(16) * qz(-6)
				_head(r, -pitch * 0.6)
			else:
				# arma atravessada no peito, cano para baixo
				_arm(r, -1, 22, -6, 80, 0, 22)
				_arm(r, 1, 42, 0, 72, 0, 48)
				r[B.PEITO] = r[B.PEITO] * qy(-8)
		"faca", "machado_curto", "punho":
			_arm(r, -1, 22, 6, 62, 0, 6)
		"facao", "taco":
			_arm(r, -1, 12, 8, 38, 0, 4)
		"machado", "duas_maos_peso", "motosserra":
			_arm(r, -1, 38, 0, 62, 0, 30)
			_arm(r, 1, 42, 0, 55, 0, 38)
		"arremesso":
			_arm(r, -1, 26, 8, 70, 0, 10)


## Gestos e ações de combate por cima da pose. Devolve true se tratou.
func _action_layer(r: Array) -> bool:
	var u := clampf(action_t / maxf(action_len, 0.01), 0.0, 1.0)
	if _act:
		var weight := smoothstep(0.0, 0.16, action_t) * smoothstep(0.0, 0.2, action_len - action_t)
		_overlay(r, _act, u * (_act.frames - 1), _act_mode, weight)
		return true
	var k := sin(u * PI)
	match action:
		"olhar_faixa":
			var turn := sin(u * TAU)
			r[B.PEITO] = r[B.PEITO] * qy(10 * turn)
			r[B.PESCOCO] = r[B.PESCOCO] * qy(15 * turn)
			r[B.CABECA] = r[B.CABECA] * qy(33 * turn) * qx(4 * k)
		"recuo_faixa":
			# Recolhe os ombros e protege o peito com as mãos. Os pés
			# continuam no meio-fio e o olhar acompanha o lado do carro.
			var flinch := smoothstep(0.0, 0.17, u) * (1.0 - smoothstep(0.28, 1.0, u))
			r[B.COLUNA] = r[B.COLUNA] * qx(-13.0 * flinch)
			r[B.PEITO] = r[B.PEITO] * qy(action_side * 15.0 * flinch)
			r[B.CABECA] = r[B.CABECA] * qy(action_side * 40 * k) * qx(12.0 * flinch)
			for side: int in [1, -1]:
				_arm(r, side, 8 + 29 * flinch, 5 + 16 * flinch, 18 + 80 * flinch, 0, 24 * flinch)
		"agradecer_faixa":
			# Sinal breve com a mão e a cabeça, ainda caminhando.
			var lift := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.56, 1.0, u))
			r[B.BRACO_D] = (r[B.BRACO_D] as Quaternion).slerp(qz(-32) * qx(-62), lift)
			r[B.ANTEBRACO_D] = (r[B.ANTEBRACO_D] as Quaternion).slerp(qx(-78), lift)
			r[B.CABECA] = r[B.CABECA] * qx(10 * k)
		"disparo":
			# coice: os braços sobem e voltam, o tronco cede
			var kick := (1.0 - u) * (1.0 - u) * recoil
			r[B.BRACO_D] = qx(-9.0 * kick) * r[B.BRACO_D]
			r[B.BRACO_E] = qx(-7.0 * kick) * r[B.BRACO_E]
			r[B.ANTEBRACO_D] = r[B.ANTEBRACO_D] * qx(-6.0 * kick)
			r[B.PEITO] = r[B.PEITO] * qx(-3.0 * kick)
			r[B.CABECA] = r[B.CABECA] * qx(-2.0 * kick)
		"bombear", "ferrolho", "destravar":
			if action == "bombear":
				_arm(r, 1, 74 - 18 * k, 0, 32 + 38 * k, 0, 42)
			else:
				_arm(r, -1, 60 + 14 * k, -8, 110 + 25 * k, 0, 40 + 20 * k)
		"recarregar":
			if hold == "revolver":
				# abre o tambor, vira o cano para cima, põe uma por uma
				_arm(r, -1, 55, 0, 95, 0, 40)
				_arm(r, 1, 45 + 10 * sin(action_t * 9.0), 0, 100, 0, 55)
				r[B.MAO_D] = qx(40)
				_head(r, 28)
			elif hold in ["espingarda"] and action_len > 1.5:
				# cartucho por cartucho no tubo
				_arm(r, -1, 48, -8, 98, 0, 30)
				var c := fmod(action_t, 0.55) / 0.55
				_arm(r, 1, 30 + 30 * c, 15 - 15 * c, 80, 0, 20 + 25 * c)
				_head(r, 22)
			else:
				# tira o carregador vazio, busca outro na cintura, encaixa, puxa o ferrolho
				var arm_fwd := 30.0
				var arm_in := 10.0
				var elb := 60.0
				if u < 0.3:
					var q := u / 0.3
					arm_fwd = lerpf(70.0, 5.0, q)
					arm_in = lerpf(40.0, 8.0, q)
					elb = lerpf(40.0, 75.0, q)
				elif u < 0.65:
					var q2 := (u - 0.3) / 0.35
					arm_fwd = lerpf(5.0, 62.0, q2)
					arm_in = lerpf(8.0, 42.0, q2)
					elb = lerpf(75.0, 70.0, q2)
				else:
					var q3 := (u - 0.65) / 0.35
					arm_fwd = 62.0 + 8.0 * sin(q3 * PI)
					arm_in = 42.0
					elb = 70.0 - 30.0 * sin(q3 * PI)
				if hold in ["fuzil", "smg", "espingarda"]:
					_arm(r, -1, 30, -6, 85, 0, 28)
				else:
					_arm(r, -1, 50, 0, 70, 0, 25)
				_arm(r, 1, arm_fwd, 0, elb, 0, arm_in)
				_head(r, 25)
		"corte":
			var e := smoothstep(0.0, 1.0, clampf((u - 0.25) / 0.45, 0.0, 1.0))
			var wind := smoothstep(0.0, 1.0, clampf(u / 0.25, 0.0, 1.0)) * (1.0 - e)
			_arm(r, -1, lerpf(35.0, 145.0, wind) * (1.0 - e) + 35.0 * e, lerpf(10.0, 45.0, wind) * (1.0 - e) - 15.0 * e, lerpf(60.0, 50.0, wind) * (1.0 - e) + 10.0 * e, 0, 45.0 * e)
			r[B.PEITO] = r[B.PEITO] * qy(28.0 * wind - 32.0 * e)
			r[B.COLUNA] = r[B.COLUNA] * qx(10.0 * e)
		"estocada":
			var e2 := smoothstep(0.25, 0.55, u) * (1.0 - smoothstep(0.7, 1.0, u))
			var pull := smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.25, 0.5, u))
			_arm(r, -1, 20.0 - 10.0 * pull + 68.0 * e2, 4, 95.0 * (1.0 - e2) + 5.0, 0, 12)
			r[B.PEITO] = r[B.PEITO] * qy(15.0 * pull - 20.0 * e2)
			r[B.COLUNA] = r[B.COLUNA] * qx(12.0 * e2)
		"golpe_duplo":
			var e3 := smoothstep(0.0, 1.0, clampf((u - 0.35) / 0.35, 0.0, 1.0))
			var up := smoothstep(0.0, 1.0, clampf(u / 0.35, 0.0, 1.0)) * (1.0 - e3)
			var f := 40.0 + 125.0 * up - 10.0 * e3
			_arm(r, -1, f, 5, 45.0 * up + 10.0, 0, 30)
			_arm(r, 1, f - 6.0, 5, 50.0 * up + 15.0, 0, 38)
			r[B.COLUNA] = r[B.COLUNA] * qx(-12.0 * up + 28.0 * e3)
			r[B.PEITO] = r[B.PEITO] * qx(-6.0 * up + 10.0 * e3)
		"serrar":
			r[B.COLUNA] = r[B.COLUNA] * qx(6.0 * sin(action_t * 40.0))
		"arremessar":
			var e4 := smoothstep(0.0, 1.0, clampf((u - 0.4) / 0.3, 0.0, 1.0))
			var back := smoothstep(0.0, 1.0, clampf(u / 0.4, 0.0, 1.0)) * (1.0 - e4)
			_arm(r, -1, 30.0 + 120.0 * back + 30.0 * e4, 35.0 * back, 95.0 * back + 15.0, 0, 20.0 * e4)
			_arm(r, 1, 50.0 + 20.0 * back, 10, 40)
			r[B.PEITO] = r[B.PEITO] * qy(35.0 * back - 30.0 * e4)
			r[B.COLUNA] = r[B.COLUNA] * qx(-8.0 * back + 14.0 * e4)
		"reacao_cabeca":
			r[B.CABECA] = r[B.CABECA] * qx(-30.0 * k) * qz(10.0 * k)
			r[B.PESCOCO] = r[B.PESCOCO] * qx(-12.0 * k)
			r[B.COLUNA] = r[B.COLUNA] * qx(-8.0 * k)
		"reacao_peito":
			r[B.PEITO] = r[B.PEITO] * qx(-16.0 * k) * qy(12.0 * k)
			r[B.COLUNA] = r[B.COLUNA] * qx(-6.0 * k)
			_arm(r, 1, 20 + 30 * k, 30 * k, 40 * k)
			_head(r, 12 * k)
		"reacao_barriga":
			r[B.COLUNA] = r[B.COLUNA] * qx(30.0 * k)
			r[B.PEITO] = r[B.PEITO] * qx(14.0 * k)
			_arm(r, 1, 40 * k, 0, 100 * k, 0, 65 * k)
			_arm(r, -1, 38 * k, 0, 95 * k, 0, 60 * k)
			_leg(r, 1, 18 * k, 30 * k)
			_leg(r, -1, 10 * k, 22 * k)
		"reacao_costas":
			r[B.PEITO] = r[B.PEITO] * qx(-22.0 * k)
			r[B.COLUNA] = r[B.COLUNA] * qx(-10.0 * k)
			_head(r, -18 * k)
			_arm(r, 1, -20 * k, 30 * k, 20 * k)
			_arm(r, -1, -20 * k, 30 * k, 20 * k)
		"reacao_braco":
			_arm(r, -1, 10 + 30 * k, 40 * k, 70 * k, 0, 30 * k)
			_arm(r, 1, 35 * k, 0, 100 * k, 0, 70 * k)
			r[B.PEITO] = r[B.PEITO] * qy(-18.0 * k)
		"reacao_perna":
			_leg(r, -1, 25 * k, 55 * k)
			r[B.RAIZ] = r[B.RAIZ] * qz(-8.0 * k)
			r[B.COLUNA] = r[B.COLUNA] * qx(14.0 * k)
		_:
			return false
	return true
# ------------------------------------------------------------------ bicicleta, skate e surf

## Perna por cinemática inversa no plano do corpo (y, z): leva o tornozelo até `foot` (no corpo),
## com o quadril já deslocado por `root`. Devolve o quanto faltou para alcançar (m).
func _leg_ik(r: Array, side: int, root: Vector3, foot: Vector3, foot_pitch := 0.0, out := 3.0) -> float:
	var a := float(j.get("hip", 0.9)) - float(j.get("knee", 0.5))
	var bl := float(j.get("knee", 0.5)) - float(j.get("ankle", 0.07))
	var hip_p := Vector3(0, float(j.get("hip", 0.9)), 0) + root
	var dy := foot.y - hip_p.y
	var dz := foot.z - hip_p.z
	var d0 := sqrt(dy * dy + dz * dz)
	var d := clampf(d0, 0.08, a + bl - 0.002)
	var phi := atan2(dz, -dy)
	var th1 := phi + acos(clampf((a * a + d * d - bl * bl) / (2.0 * a * d), -1.0, 1.0))
	var knee := PI - acos(clampf((a * a + bl * bl - d * d) / (2.0 * a * bl), -1.0, 1.0))
	_leg(r, side, rad_to_deg(th1), rad_to_deg(knee), foot_pitch - rad_to_deg(th1 - knee) * 0.6, out)
	return maxf(d0 - (a + bl), 0.0)


func _pedal(r: Array, p: String) -> Vector3:
	## Sentado no selim com os pés nos pedais (a perna segue o pedal por IK), tronco inclinado até
	## o guidão. Em pé ("pedalar_em_pe") o quadril sobe e o corpo balança com a pedalada; parado
	## um pé vai ao chão.
	var leg := float(j.get("hip", 0.9)) - float(j.get("ankle", 0.07))
	var low := ride_bb.y - crank_r
	var reach := sqrt(maxf(pow(leg * 0.985, 2.0) - pow(ride_bb.z, 2.0), 0.0))
	var hip_y := minf(seat_h + 0.03 * H, low + reach)
	var standing := p == "pedalar_em_pe"
	if standing:
		hip_y = low + leg * 0.97
	var root := Vector3(0, hip_y - float(j.get("hip", 0.9)), -0.02 if not standing else 0.08)
	if standing:
		root.x = 0.03 * sin(crank)
	for side: int in [1, -1]:
		var ang := crank + (0.0 if side == 1 else PI)
		var foot := Vector3(0, ride_bb.y - crank_r * cos(ang), ride_bb.z - crank_r * sin(ang))
		if p == "bike_parado" and side == -1:
			foot = Vector3(0, 0.06, ride_bb.z + 0.1)
			root.x = -0.04
		_leg_ik(r, side, root, foot, 0.0, 6.0)
	var lean := 32.0 if not standing else 38.0
	r[B.COLUNA] = qx(lean * 0.6) * qz(ride_lean * 0.3 + (6.0 * sin(crank) if standing else 0.0))
	r[B.PEITO] = qx(lean * 0.4)
	var arm_f := 62.0 if not standing else 52.0
	if p == "bike_solto":
		_arm(r, 1, 8, 12, 20)
		_arm(r, -1, 8, 12, 20)
	else:
		_arm(r, 1, arm_f, 14, 24, 0, 6)
		_arm(r, -1, arm_f, 14, 24, 0, 6)
	_head(r, -(lean - 6.0))
	_breath(r, 1.6)
	return root


func _motorcycle(r: Array, p: String) -> Vector3:
	## Sentado de pernas abertas em volta do tanque: pés nas pedaleiras, mãos nas manoplas (que
	## viram com o guidão) e o tronco inclinado conforme a moto e a velocidade.
	var hip := float(j.get("hip", 0.9))
	var ankle := float(j.get("ankle", 0.07))
	var peg: Vector3 = _moto["peg"]
	var grip: Vector3 = _moto["grip"]
	var rider := p != "garupa"
	var tuck := clampf((_moto_speed - 14.0) / 22.0, 0.0, 1.0) if rider else 0.0
	var lean := float(_moto["lean"]) + 14.0 * tuck
	var root := Vector3(0, seat_h + 0.045 * H - hip, -0.03)
	var hip_y := hip + root.y
	for side: int in [1, -1]:
		var foot := Vector3(0, peg.y + ankle * 0.92, peg.z - 0.075)
		var wide := absf(peg.x) + 0.01
		if p == "moto_parada" and side == 1:
			foot = Vector3(0, ankle, peg.z + 0.10 if peg.z < 0.1 else 0.16)
			wide = 0.27
		var out := rad_to_deg(atan2(wide - _ankle_x, maxf(hip_y - foot.y, 0.2)))
		_leg_ik(r, side, root, foot, 0.0, out)
		# sola na horizontal, seja qual for a dobra do joelho
		var thigh := B.COXA_E if side == 1 else B.COXA_D
		r[thigh + 2] = ((r[thigh] as Quaternion) * (r[thigh + 1] as Quaternion)).inverse() * qy(side * 7.0)
	r[B.COLUNA] = qx(lean * 0.55) * qz(ride_lean * 0.25)
	r[B.PEITO] = qx(lean * 0.45 + (5.0 if rider else 3.0))
	r[B.PESCOCO] = qx(-lean * 0.38)
	r[B.CABECA] = qx(-lean * 0.52 + 3.0) * qy(rad_to_deg(_moto_steer) * 0.35)
	_breath(r, 0.7)
	var turn := Basis(_moto["axis"], _moto_steer)
	var pivot: Vector3 = _moto["head"]
	for side: int in [1, -1]:
		var g := Vector3(side * grip.x, grip.y, grip.z)
		if rider:
			g = pivot + turn * (g - pivot)
			_hand_to(r, side, root, g + turn * Vector3(-side * 0.01, 0.022, -0.080), Vector3(side * 0.75, -0.7, -0.25))
			_set_hand(r, side, turn * Vector3(0, -0.25, 1.0), turn * Vector3(-side, 0, 0))
		else:
			_hand_to(r, side, root, g, Vector3(side * 0.8, -0.6, -0.3))
			_set_hand(r, side, Vector3(-side * 0.35, -0.1, 1.0), Vector3(-side * 0.2, 1.0, 0.2))
	return root


## Vira a mão no espaço do corpo: `fwd` é para onde os dedos apontam e `thumb` o lado do polegar.
func _set_hand(r: Array, side: int, fwd: Vector3, thumb: Vector3) -> void:
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	var parent := Quaternion.IDENTITY
	for bone in [B.RAIZ, B.COLUNA, B.PEITO, arm - 1, arm, arm + 1]:
		parent *= r[bone]
	var d0 := sk.get_bone_rest(arm + 2).origin.normalized()
	var a0 := (_hand_a[0 if side == 1 else 1] as Vector3).slide(d0).normalized()
	var d1 := fwd.normalized()
	var a1 := thumb.slide(d1).normalized()
	var turn := Basis(d1, a1, d1.cross(a1)) * Basis(d0, a0, d0.cross(a0)).transposed()
	r[arm + 2] = parent.inverse() * turn.get_rotation_quaternion()


func _skate(r: Array, p: String) -> Vector3:
	## De lado em cima do shape (o corpo já vem girado 90° pelo lugar do skate): pés abertos ao
	## longo da prancha, joelhos dobrados, braços para equilibrar. Remando, o pé de trás desce e
	## empurra o chão; no ar encolhe as pernas.
	var c := ride_crouch
	match p:
		"skate_ar":
			c = 1.0
		"skate_freio":
			c = 0.35
	var hip := float(j.get("hip", 0.9))
	var knee := 18.0 + 70.0 * c
	var fwd := 8.0 + 40.0 * c
	var drop := hip * (0.03 + 0.2 * c)
	_leg(r, 1, fwd, knee, -fwd * 0.6, 13.0)
	if p == "skate_remar":
		# o pé de trás (direito) vai ao chão atrás do shape e empurra
		var ph := push_phase * TAU
		var push := 0.5 - 0.5 * cos(ph)
		_leg(r, -1, 10.0 - 25.0 * sin(ph), 8.0 + 30.0 * (1.0 - push), 5.0, 14.0 + 22.0 * push)
		r[B.RAIZ] = qy(38) * qz(-4.0 * push)
		drop = hip * 0.06
	elif p == "skate_freio":
		_leg(r, -1, -6, 4, 10, 30)
		r[B.RAIZ] = qy(25)
	else:
		_leg(r, -1, fwd, knee, -fwd * 0.6, 13.0)
		r[B.RAIZ] = qz(-ride_lean * 0.25)
	r[B.COLUNA] = r[B.COLUNA] * qx(10.0 + 18.0 * c) * qz(ride_lean * 0.5)
	_arm(r, 1, 18 + 10 * c, 55 + 6 * sin(t * 1.3), 20)
	_arm(r, -1, 14 + 10 * c, 45 - 6 * sin(t * 1.1), 26)
	look = deg_to_rad(65.0)
	_head(r, 8)
	_breath(r)
	return Vector3(0, -drop, 0)


func _surf(r: Array, p: String) -> Vector3:
	var hip := float(j.get("hip", 0.9))
	match p:
		"surf_remar", "surf_furar":
			# deitado na prancha, braçada alternada por baixo dela, cabeça levantada
			var dive := p == "surf_furar"
			r[B.RAIZ] = qx(90.0 + (22.0 if dive else 0.0))
			var ph := push_phase * TAU
			if dive:
				_arm(r, 1, 95, 18, 70)
				_arm(r, -1, 95, 18, 70)
			else:
				_arm(r, 1, 95 + 80 * sin(ph), 16, 18 + 25 * maxf(cos(ph), 0.0))
				_arm(r, -1, 95 + 80 * sin(ph + PI), 16, 18 + 25 * maxf(cos(ph + PI), 0.0))
			_leg(r, 1, -6, 12 + 8 * sin(ph * 2.0), 30)
			_leg(r, -1, -6, 12 - 8 * sin(ph * 2.0), 30)
			r[B.PEITO] = qx(-12)
			r[B.CABECA] = qx(-40)
			return Vector3(0, 0.12 - hip, 0)
		"surf_sentado":
			_leg(r, 1, 55, 70, 10, 24)
			_leg(r, -1, 55, 70, 10, 24)
			_arm(r, 1, 18, 14, 50)
			_arm(r, -1, 18, 14, 50)
			r[B.COLUNA] = qx(-4)
			look = sin(t * 0.3) * 0.6
			_head(r, -4)
			_breath(r)
			return Vector3(0, 0.04 - hip, -0.02)
		_:
			# em pé de lado: base larga, joelhos dobrados, braço da frente apontando a linha
			var c := 0.45 + 0.5 * ride_crouch
			var knee := 30.0 + 70.0 * c
			var fwd := 14.0 + 40.0 * c
			_leg(r, 1, fwd, knee, -fwd * 0.6, 17.0)
			_leg(r, -1, fwd * 0.9, knee * 0.95, -fwd * 0.5, 17.0)
			r[B.RAIZ] = qz(-ride_lean * 0.3)
			r[B.COLUNA] = qx(12.0 + 22.0 * c) * qz(ride_lean * 0.6)
			_arm(r, 1, 30, 70 + 8 * sin(t * 1.7), 18)
			_arm(r, -1, 26, 40 - 8 * sin(t * 1.5), 34)
			look = deg_to_rad(70.0)
			_head(r, 6)
			return Vector3(0, -hip * (0.05 + 0.22 * c), 0)
