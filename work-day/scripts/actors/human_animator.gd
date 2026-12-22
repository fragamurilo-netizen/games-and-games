class_name HumanAnimator
extends RefCounted
## Animação procedural do corpo gerado pelo HumanBuilder. Cada pose é uma função do tempo que dá a
## rotação de cada osso (e o deslocamento/rotação do quadril); a troca de pose é uma transição
## suave. O andar e a corrida usam fase ligada à velocidade (o pé não escorrega), com balanço de
## quadril, contra-rotação do tronco e braços. Poses de cena (sentar, deitar, banho, comer, mirar,
## socar, binóculo, celular...) usam os mesmos ossos. Tudo parametrizado para crescer fácil:
## uma pose nova é só mais um "match".

const B = preload("res://scripts/actors/human_builder.gd")

var sk: Skeleton3D
var j: Dictionary
var H := 1.72
var pose := "em_pe"
var speed := 0.0               # m/s (para o ciclo de passos)
var _wheel_center := Vector3.ZERO
var _car_foot_z := 0.0
var _car_recline := 0.0
var seat_h := 0.46             # altura do assento quando sentado
var lie_h := 0.58              # altura do colchão quando deitado
var look := 0.0                # giro da cabeça (rad)
var dodge := 0.0               # desvio de ombro ao passar por alguém: -1 (esquerda) a 1 (direita)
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
const ACTION_LEN := {"soco": 0.6, "cambalear": 0.6, "aceno": 0.6, "disparo": 0.18, "bombear": 0.55,
	"ferrolho": 0.8, "recarregar": 2.0, "corte": 0.5, "estocada": 0.38, "golpe_duplo": 0.85,
	"arremessar": 0.7, "serrar": 0.3, "reacao_cabeca": 0.5, "reacao_peito": 0.55, "reacao_barriga": 0.8,
	"reacao_costas": 0.55, "reacao_braco": 0.5, "reacao_perna": 0.7, "destravar": 0.9}
var t := 0.0
const OBJECT_POSES := ["pull_drawer", "open_door", "write_board", "pool_shot", "read_book", "remote", "inspect", "tend_plant", "wash_hands", "brew"]
var hand_contacts := {}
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
var _phase := 0.0
var _blend := 1.0
var _fade := 0.25
var _from_pose := "em_pe"
var _from_rot: Array = []
var _from_root := Vector3.ZERO
var _cur_rot: Array = []
var _cur_root := Vector3.ZERO
var _rest_root := Vector3.ZERO
var _var := 0.0                # variação pessoal (cada um mexe um pouco diferente)
## Rosto e mãos (camada por cima da pose): piscar, olhar, falar, sorriso e mão fechada.
var talking := false           # mexe a boca (além das poses de conversa)
var social_yaw := 0.0
var social_speak := 0.0
var social_listen := 0.0
var social_mood := 0.0
var office_cup := false
var office_cup_sip := 0.0
var social_cue := ""
var social_cue_weight := 0.0
var social_cue_time := 0.0
var encounter := preload("res://scripts/actors/social_motion.gd").new()
var support_motion := preload("res://scripts/actors/support_motion.gd").new()
var break_motion := preload("res://scripts/actors/break_motion.gd").new()
var meal := preload("res://scripts/actors/meal_motion.gd").new()
var glance := preload("res://scripts/actors/office_glance.gd").new()
var confront := preload("res://scripts/actors/confrontation_motion.gd").new()
var improv := preload("res://scripts/actors/improv_motion.gd").new()
var free := preload("res://scripts/actors/free_motion.gd").new()
var screen := preload("res://scripts/actors/screen_motion.gd").new()   # corpo de quem enrola no computador
var smile := 0.0               # -1 (bravo/triste) .. 1 (sorriso)
## Expressão e linguagem corporal (NpcExpression.params): rosto, postura e jeito de andar.
var emo: Dictionary = {}
var _stand_off := Vector3.ZERO  # deslocamento do quadril ao trocar o apoio entre as pernas
var _support := 0.0             # -1 apoio na direita .. 1 apoio na esquerda (suavizado)
var _turn_lean := 0.0           # inclinação para dentro da curva ao andar
var _last_yaw := 0.0
var yaw_rate := 0.0             # rad/s de giro do corpo (o Worker informa)
var look_pitch := 0.0           # inclinação da cabeça para um alvo (rad, + = olha para baixo)
var face_on := true            # longe da câmera dá para desligar
## Nível de detalhe (quem chama escolhe pela distância e pela tela): 0 = todo quadro, com rosto e
## dedos; 1 = todo quadro, sem rosto; 2 = a cada 2 quadros; 3 = a cada 3; 4 = fora da tela, a cada
## 8. O tempo dos quadros pulados é somado, então passo, fala e ação não atrasam.
var lod := 0
const LOD_EVERY := [1, 1, 2, 3, 8]
## Sem rosto, a camada do rosto e das mãos ainda roda quando a mão fecha (arma, soco, volante,
## guidão) ou o corpo está caído (olho fechado).
const HAND_POSES := ["break_time", "brigar", "guarda", "car_driver", "dirigir", "pedalar", "pedalar_em_pe", "bike_parado",
	"morto", "morto_brucos", "desmaiado", "dormir", "deitado_dormindo", "agonia"]
var _lod_acc := 0.0
var _lod_n := 0
var _face_rested := true       # rosto voltou ao neutro quando a camada do rosto desligou
var _blink_in := 2.0
var _blink_t := -1.0
var _gaze := Vector2.ZERO
var _gaze_to := Vector2.ZERO
var _gaze_in := 1.0
var _grip := 0.0
## Escritório (Work Day): o que a pessoa está fazendo, cansaço e estresse mudam os gestos.
## prop é a saída: o que aparece na mão direita agora ("caneca", "copo", "celular", "cigarro").
var energy := 1.0
var stress := 0.0
var prop := ""
var finger_tap := 0.0          # 0..1, dedos batendo no teclado
var _prop_grip := 0.0
# Camada pessoal do expediente. Ciclo próprio, sem reiniciar a digitação
# quando muda a pressão de uma tarefa ou alguém passa pela mesa.
var _work_clock := 0.0
var _pause_index := -1
var _pause_kind := ""
var _pause_weight := 0.0
var _mouse := 0.0
var _eye_lead := Vector2.ZERO
var _accent := 0.0
var _hand_a: Array = [Vector3.BACK, Vector3.BACK]
var _thumb_a: Array = [Vector3.BACK, Vector3.BACK]
var _face_rest: Dictionary = {}
## Captura de movimento (MocapClips): de pé, conversando e andando o corpo segue clipes reais; as
## camadas daqui (emoção, olhar, gestos, xícara, rosto) vão por cima. Desligável para comparar.
static var mocap_on := true
var mocap: MocapClips = null
var _walk_k := 0.0             # mistura parado -> andar (suavizada no tempo)
const UPPER := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44,
	45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59]


func setup(skeleton: Skeleton3D, proportions: Dictionary, seed_v: int) -> void:
	sk = skeleton
	j = proportions
	H = float(j.get("H", 1.72))
	_rest_root = sk.get_bone_rest(B.RAIZ).origin
	_var = float(posmod(hash(str(seed_v)), 1000)) / 1000.0
	t = _var * 10.0
	support_motion.setup(_var)
	_work_clock = t
	_cur_rot.resize(B.BONE_NAMES.size())
	_from_rot.resize(B.BONE_NAMES.size())
	for i in _cur_rot.size():
		_cur_rot[i] = Quaternion.IDENTITY
		_from_rot[i] = Quaternion.IDENTITY
	_blink_in = 1.0 + _var * 4.0
	_lod_n = seed_v % 8            # espalha quem pula quadro (não todo mundo no mesmo quadro)
	if j.has("mh_hand"):
		# corpo MakeHuman: eixos da mão medidos na malha
		for k in 2:
			var hd: Dictionary = (j["mh_hand"] as Dictionary)[1 if k == 0 else -1]
			_hand_a[k] = hd["A"] as Vector3
			_thumb_a[k] = (hd["dt"] as Vector3).cross(-(hd["N"] as Vector3) - (hd["A"] as Vector3) * 0.6).normalized()
	elif j.has("child_w"):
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
	if sk.get_bone_count() >= B.Bn.TOTAL and MocapClips.available():
		mocap = MocapClips.new()
		mocap.setup(sk, float(j.get("hip", 0.9)))


## O mesmo ajuste para jogador e pedestres. As medidas do esqueleto permanecem
## em metros. O banco abaixa no trilho e o encosto reclina para quem é alto.
func sit_in_car(st: Dictionary) -> void:
	var hip := float(j.get("hip", H * 0.527))
	var torso := H - hip
	var ceiling := float(st["ceiling"])
	var height := float(st["h"])
	var hip_y := height + H * 0.055
	var room := ceiling - hip_y
	var drop := clampf(torso - room, 0.0, minf(0.095, height - 0.075))
	seat_h = height - drop
	_car_recline = clampf(rad_to_deg(acos(clampf((room + drop) / torso, 0.0, 1.0))), 8.0, 28.0)
	_car_foot_z = float(st["foot_z"])
	_wheel_center = st.get("wheel_center", Vector3.ZERO)
	speed = 0.0
	set_pose("car_driver" if st["papel"] == "motorista" else "car_passenger")
	# A transição a partir da pose em pé atravessaria o teto.
	_blend = 1.0


func set_pose(p: String, fade := 0.25) -> void:
	if p == pose:
		return
	if pose.begins_with("skate") or pose.begins_with("surf"):
		look = 0.0
	_from_pose = pose
	_from_rot = _cur_rot.duplicate()
	_from_root = _cur_root
	pose = p
	pose_t = 0.0
	_fade = maxf(fade, 0.01)
	_blend = 0.0


## Assento é uma família de poses: conversar/usar celular não obriga a levantar.
static func is_seated_pose(p: String) -> bool:
	return p in ["sentado", "sentado_mesa", "sentado_alto", "sentar_celular", "sentar_falando", "sentado_reuniao", "comer", "digitar", "sentado_celular", "relaxar", "chorar"]


## Primeira aparição e troca de aparência: aplica a pose antes de mostrar o corpo novo.
func snap_pose(p: String) -> void:
	pose = p
	_from_pose = p
	pose_t = 0.0
	_blend = 1.0
	var state := _compute(p)
	_cur_rot = state[0]
	_cur_root = state[1]
	_from_rot = _cur_rot.duplicate()
	_from_root = _cur_root
	for i in _cur_rot.size():
		sk.set_bone_pose_rotation(i, _cur_rot[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + _cur_root)


## Troca de pose partindo de uma pose dada de fora (a do ragdoll quando ele desliga), para o
## corpo sair da física e entrar na animação sem pular.
func set_pose_from(p: String, rots: Array, root: Vector3, fade := 0.4) -> void:
	pose = p
	pose_t = 0.0
	_from_rot = rots.duplicate()
	_from_root = root
	_cur_rot = rots.duplicate()
	_cur_root = root
	_fade = maxf(fade, 0.01)
	_blend = 0.0


## O corpo andou `off` no chão sem a pose mudar de lugar (fim do levantar): desconta do quadril.
func shift_root(off: Vector3) -> void:
	_from_root -= off
	_cur_root -= off


## Duração das poses que acabam sozinhas.
static func pose_length(p: String) -> float:
	return {"levantar_costas": 1.7, "levantar_brucos": 1.9}.get(p, 0.0)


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


func update(delta: float) -> void:
	var every: int = LOD_EVERY[clampi(lod, 0, LOD_EVERY.size() - 1)]
	# A descida do quadril é muito maior que o balanço de repouso.
	# Durante essa transição, mesmo longe, atualiza ao menos a cada dois quadros.
	if every > 2 and _blend < 1.0 and is_seated_pose(_from_pose) != is_seated_pose(pose):
		every = 2
	_lod_acc += delta
	_lod_n += 1
	if _lod_n < every:
		return
	delta = maxf(_lod_acc, 0.0) # o avanço rápido não perde tempo/fase a cada quadro
	_lod_acc = 0.0
	_lod_n = 0
	t += delta
	pose_t += delta
	support_motion.advance(self, delta)
	screen.update(self, delta)
	if pose == "digitar":
		_work_clock += delta * (0.78 + 0.26 * _e("focus", 0.5) + 0.31 * _e("tension") + 0.18 * _var)
	# inclinação para dentro da curva, proporcional a velocidade x giro
	var lean_to := clampf(-yaw_rate * speed * 4.0, -7.0, 7.0)
	_turn_lean = lerpf(_turn_lean, lean_to, 1.0 - exp(-6.0 * delta))
	var stride := 0.0
	var hip_h := float(j.get("hip", 0.9))
	if pose == "correr" or speed > 2.6:
		stride = hip_h * 2.7
	else:
		# passada cresce com a velocidade (quem anda devagar dá passos curtos) e com o ânimo
		stride = hip_h * lerpf(1.1, 1.65, clampf(speed / 1.6, 0.0, 1.0)) * _e("andar_vel", 1.0)
		if _mocap_ok() and pose == "andar":
			# ciclo do clipe na escala do corpo; devagar o passo encurta
			stride = MocapClips.cycle("andar") * float(j.get("hip", 0.9)) / 0.9015 \
				* lerpf(0.72, 1.05, clampf(speed / 1.4, 0.0, 1.0)) * _e("andar_vel", 1.0)
	_phase = fposmod(_phase + delta * speed / maxf(stride, 0.1), 1.0)
	_walk_k = move_toward(_walk_k, smoothstep(0.03, 0.45, speed) if pose == "andar" else 0.0, delta * 2.5)
	if action != "":
		action_t += delta
		if action_t > action_len:
			action = ""
	var tgt := _compute(pose)
	var rots: Array = tgt[0]
	var root: Vector3 = tgt[1]
	if _blend < 1.0:
		_blend = minf(_blend + delta / _fade, 1.0)
		var k := smoothstep(0.0, 1.0, _blend)
		for i in rots.size():
			rots[i] = (_from_rot[i] as Quaternion).slerp(rots[i], k)
		root = _from_root.lerp(root, k)
		if is_seated_pose(_from_pose) != is_seated_pose(pose):
			root = _chair_transition(rots, _from_root, tgt[1], _blend, is_seated_pose(pose))
	if pose in ["pull_drawer", "open_door"]:
		var contact := smoothstep(0.04, 0.31, pose_t) * (1.0 - smoothstep(1.12, 1.59, pose_t))
		for side: int in hand_contacts:
			_reach_handle(rots, root, side, hand_contacts[side], contact)
	_cur_rot = rots
	_cur_root = root
	for i in rots.size():
		sk.set_bone_pose_rotation(i, rots[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + root)
	if face_on and sk.get_bone_count() >= B.Bn.TOTAL:
		if lod == 0 or _grip > 0.0 or _prop_grip > 0.0 or hold != "" or aiming or action == "soco" or pose in HAND_POSES:
			_face_layer(minf(delta, 0.25))
			_face_rested = false
		elif not _face_rested:
			_face_rest_pose()
	elif not _face_rested:
		_face_rest_pose()


## Transferência de peso. Primeiro o tronco dobra, depois o quadril muda de
## altura e por último os ombros voltam. Avaliação por fase, sem integrar por FPS.
func _chair_transition(r: Array, start: Vector3, finish: Vector3, phase: float, sitting: bool) -> Vector3:
	var lean := smoothstep(0.0, 0.42, phase) * (1.0 - smoothstep(0.48, 1.0, phase))
	var lift := smoothstep(0.13 if sitting else 0.22, 0.83 if sitting else 0.94, phase)
	var root := start.lerp(finish, lift)
	root.z += H * (0.018 if sitting else 0.046) * lean
	if sitting:
		# Pequeno assentamento no estofado, sem alterar a altura final.
		root.y -= H * 0.006 * smoothstep(0.66, 0.83, phase) * (1.0 - smoothstep(0.83, 1.0, phase))
	r[B.COLUNA] *= qx((14.0 if sitting else 21.0) * lean)
	r[B.PEITO] *= qx(5.0 * lean)
	r[B.CABECA] *= qx(-12.0 * lean)
	# A interpolação simples entre ângulos enterra os tornozelos durante a flexão.
	# Resolve as duas pernas contra o piso, deixando entrar e sair o passo original.
	var weight := smoothstep(0.0, 0.18, phase) * (1.0 - smoothstep(0.82, 1.0, phase))
	if weight > 0.0 and pose != "sentado_alto" and _from_pose != "sentado_alto":
		var stance := lift if sitting else 1.0 - lift
		var thigh := float(j.get("hip", 0.9)) - float(j.get("knee", 0.5))
		var reach := thigh * 0.9 * smoothstep(0.0, 1.0, stance)
		var contact := r.duplicate()
		_seated_feet(contact, root, thigh, reach)
		for i in range(B.COXA_E, B.PE_D + 1):
			r[i] = (r[i] as Quaternion).slerp(contact[i], weight)
		if action.is_empty() and hold.is_empty():
			support_motion.brace(self, r, root, phase, sitting)
	return root


## Rosto neutro de longe, sem congelar no meio de uma piscada ou de uma sílaba.
func _face_rest_pose() -> void:
	var Bn = B.Bn
	_face_rested = true
	for b: int in [Bn.PALPEBRA_E, Bn.PALPEBRA_D, Bn.OLHO_E, Bn.OLHO_D, Bn.MANDIBULA, Bn.SOBRANCELHA_E, Bn.SOBRANCELHA_D]:
		sk.set_bone_pose_rotation(b, Quaternion.IDENTITY)
	for b: int in _face_rest:
		sk.set_bone_pose_position(b, _face_rest[b] as Vector3)
	# mandíbula suavizada e fala no shader da boca (nas versões que têm)
	if get("_jaw") != null:
		set("_jaw", 0.0)
	var mesh: Variant = get("_mesh")
	if mesh is MeshInstance3D:
		(mesh as MeshInstance3D).set_instance_shader_parameter("speech", 0.0)


## Camada do rosto e das mãos: as pálpebras piscam, os olhos passeiam (e acompanham o giro da
## cabeça), a mandíbula e os cantos da boca mexem quando fala, a sobrancelha sobe e desce com o
## humor e os dedos fecham para socar ou segurar.
func _face_layer(delta: float) -> void:
	var Bn = B.Bn
	var dead := (confront.fallen and confront.relative > 0.47) or pose in ["morto", "desmaiado", "dormir", "deitado_dormindo", "agonia"]
	# piscar: a cada 2 a 6 s, 0,16 s fechando e abrindo; às vezes duas seguidas
	var lid := 0.0
	if dead:
		lid = 34.0 if pose != "agonia" else 18.0
	else:
		_blink_in -= delta
		if _blink_in <= 0.0 and _blink_t < 0.0:
			_blink_t = 0.0
			_blink_in = (2.0 + fposmod(t * 7.31 + _var * 13.0, 4.0)) * (1.0 - 0.42 * _e("tension"))
			if fposmod(t * 3.7, 1.0) < 0.15:
				_blink_in = 0.3
		if _blink_t >= 0.0:
			_blink_t += delta
			var k := _blink_t / 0.16
			lid = 34.0 * sin(PI * minf(k, 1.0))
			if k >= 1.0:
				_blink_t = -1.0
		# olhar meio baixo quando vê o celular, lê ou está sentado cabisbaixo
		lid = maxf(lid, 6.0 if pose in ["celular", "ler", "sentar_celular", "sentado_celular", "digitar"] else 0.0)
	if not dead:
		# pálpebra pesada no cansaço e no tédio, olho arregalado no susto e na ansiedade
		lid = clampf(lid + (_e("palpebra") + screen.lid) * (1.0 - lid / 34.0), -8.0, 34.0)
	var lq := qx(lid)
	sk.set_bone_pose_rotation(Bn.PALPEBRA_E, lq)
	sk.set_bone_pose_rotation(Bn.PALPEBRA_D, lq)
	# olhos: pulinhos (sacadas) para pontos perto, liderando o giro da cabeça
	_gaze_in -= delta * _e("olhar_vaga", 1.0)
	if _gaze_in <= 0.0:
		_gaze_in = 0.6 + fposmod(t * 5.17 + _var * 7.0, 2.4)
		var a := fposmod(t * 12.9898 + _var * 78.233, TAU)
		var r := fposmod(t * 4.1414, 1.0)
		_gaze_to = Vector2(cos(a) * 11.0 * r, sin(a) * 5.0 * r - 1.5)
	var tgt := _gaze_to * clampf(_e("olhar_vaga", 1.0), 0.4, 1.6) + Vector2(rad_to_deg(look) * 0.35, -_e("olhar_baixo") - rad_to_deg(look_pitch) * 0.3)
	var eye_target := (tgt + _eye_lead).lerp(encounter.eyes + _gaze_to * 0.11, encounter.weight)
	_gaze = _gaze.lerp(eye_target, minf(delta * 22.0, 1.0))
	if dead:
		_gaze = Vector2.ZERO
	var eq := qy(_gaze.x) * qx(-_gaze.y + lid * 0.12)
	sk.set_bone_pose_rotation(Bn.OLHO_E, eq)
	sk.set_bone_pose_rotation(Bn.OLHO_D, eq)
	# boca: mandíbula abre e fecha nas sílabas, com pausas entre as palavras
	# Uma pessoa à escuta pode usar a mesma pose de quem fala.
	var speak := talking or pose == "telefone" or (pose in ["em_pe_falando", "sentar_falando"] and social_listen < 0.04 and not emo.has("office"))
	if encounter.weight > 0.01:
		speak = encounter.speaking
	elif improv.weight > 0.01 or confront.weight > 0.01:
		speak = talking
	var jaw := 0.0
	if speak and not dead:
		var word := smoothstep(-0.2, 0.4, sin(t * 2.1 + _var * 6.0) + 0.35 * sin(t * 3.7))
		jaw = (2.0 + 5.5 * absf(sin(t * 11.0 + 1.7 * sin(t * 3.1)))) * word
	elif dead:
		jaw = 9.0
	else:
		jaw = maxf(_e("boca_abre"), 0.0)
	if pose == "comer" and (meal.jaw > 0.01 or not speak):
		jaw = meal.jaw
	elif pose == "break_time":
		jaw = break_motion.jaw
	sk.set_bone_pose_rotation(Bn.MANDIBULA, qx(jaw))
	# cantos da boca e sobrancelhas pelo humor (posição, em metros da cabeça)
	var hh: float = float(j.get("head_h", 0.23))
	var sm := clampf(_e("sorriso") + smile * (0.35 if not emo.is_empty() else 1.0) + screen.grin, -1.0, 1.0)
	var wide := _e("boca_larga") - _e("tension") * 0.12
	if pose == "break_time":
		wide -= 0.53 * maxf(break_motion.inhale, break_motion.exhale)
	var brow := _e("sobrancelha")
	var furrow := _e("franze")
	var tilt := _e("inclina_sob")
	for side: int in [1, -1]:
		var bb: int = Bn.BOCA_E if side == 1 else Bn.BOCA_D
		if _face_rest.has(bb):
			# cantos da boca: sobem e abrem no sorriso, descem na tristeza, apertam na raiva
			# (o peso da pele no canto é ~0,7: os números já contam com isso)
			var ek := 1.0 if emo.is_empty() else 3.2
			var off := Vector3((0.006 * side * maxf(sm, 0.0) + 0.012 * side * wide) * ek, 0.008 * sm * ek, -0.004 * maxf(sm, 0.0) * ek) * hh
			sk.set_bone_pose_position(bb, (_face_rest[bb] as Vector3) + off)
		var sb: int = Bn.SOBRANCELHA_E if side == 1 else Bn.SOBRANCELHA_D
		if _face_rest.has(sb):
			var lift := 0.006 * sin(t * 1.3 + _var * 4.0) * (1.0 if speak else 0.3) - 0.008 * maxf(-sm, 0.0) * (0.0 if not emo.is_empty() else 1.0)
			lift += 0.034 * brow - 0.012 * furrow
			# Uma sobrancelha acompanha a ênfase, a outra reage menos.
			lift += _accent * (0.016 if (side == 1) == (_var < 0.5) else 0.006)
			# franzir: as duas sobrancelhas se aproximam; inclinar: a ponta de dentro sobe (preocupação)
			# ou desce (raiva)
			var inward := -float(side) * 0.02 * furrow
			sk.set_bone_pose_position(sb, (_face_rest[sb] as Vector3) + Vector3(inward * hh, lift * hh, 0))
			sk.set_bone_pose_rotation(sb, qz(-float(side) * tilt * 1.6))
	# mãos: punho no soco e na briga, pegada quando segura algo, solta no resto
	var grip := 0.0
	if action == "soco" or pose in ["brigar", "guarda"]:
		grip = 1.0
	elif pose in ["pull_drawer", "open_door"]:
		grip = 0.65 * smoothstep(0.19, 0.42, pose_t) * (1.0 - smoothstep(1.06, 1.5, pose_t))
	elif hold != "" or aiming:
		grip = 0.75
	elif dead:
		grip = 0.15
	_grip = move_toward(_grip, grip, delta * 6.0)
	_prop_grip = move_toward(_prop_grip, 0.7 if prop != "" else 0.0, delta * 5.0)
	for k in 2:
		var s := 1 if k == 0 else -1
		var ax: Vector3 = _hand_a[k]
		var g := _grip if s == 1 else maxf(_grip, _prop_grip)
		var gesture := encounter.weight if not (s == -1 and office_cup) else 0.0
		if gesture > 0.0:
			g = lerpf(g, encounter.curl[k], gesture)
		if improv.weight > 0.0 and not (s == -1 and office_cup):
			gesture = improv.weight
			g = lerpf(g, improv.grip[k], gesture)
		if free.weight > 0.0:
			gesture = free.weight
			g = lerpf(g, free.grip[k], gesture)
		if confront.weight > 0.0:
			gesture = confront.weight
			g = lerpf(g,confront.grip,gesture)
		if pose == "comer":
			gesture = 0.62
			g = meal.grip if s == -1 else 0.18
		if pose == "break_time" and s == -1:
			gesture = 1.0
			g = break_motion.grip
		if pose == "digitar" and emo.has("office"):
			g = maxf(maxf(g, 0.12 + _pause_weight * 0.11), screen.grip())
		for f in range(1, 5):
			# digitando: cada dedo bate no seu tempo, curvado sobre as teclas
			var tap := 0.0
			if finger_tap > 0.01:
				var clock := _work_clock if emo.has("office") else t
				tap = finger_tap * (0.17 + 0.19 * maxf(sin(clock * (13.0 + f * 2.3) + f * 1.7 + k * 0.9), 0.0))
			if pose == "digitar" and s == -1 and _mouse > 0.1 and f == 1:
				tap += 0.13 * _mouse * pow(maxf(sin(_work_clock * 7.5), 0.0), 6.0) * (1.0 - _pause_weight)
			# O indicador abre primeiro e o mínimo continua um pouco dobrado.
			var flex := g * (1.0 + gesture * (f - 2.5) * 0.16)
			if pose == "break_time" and break_motion.kind == "smoke" and s == -1 and f <= 2:
				flex = 0.04
			for sg in 3:
				var ang := deg_to_rad([62.0, 78.0, 48.0][sg]) * maxf(flex, tap)
				var finger_rotation := Quaternion(ax, -float(s) * ang)
				if sg == 0 and gesture > 0.0:
					# Aproxima os dedos na mão em repouso e abre a palma ao gesticular.
					var close := smoothstep(0.02, 0.17, g)
					finger_rotation = qx((2.5 - f) * (1.5 + 3.7 * close) * gesture) * finger_rotation
				sk.set_bone_pose_rotation(Bn.finger(s, f, sg), finger_rotation)
		# polegar dobra por cima dos dedos
		var tax: Vector3 = _thumb_a[k]
		var thumb := lerpf(_grip, g, gesture)
		if improv.kind == "game" and improv.role == "boss":
			thumb += 0.27 * sin(improv.time * 18.7 + k * 2.8) * gesture
		sk.set_bone_pose_rotation(Bn.finger(s, 0, 0), Quaternion(tax, 0.5 * thumb))
		sk.set_bone_pose_rotation(Bn.finger(s, 0, 1), Quaternion(tax, 0.5 * thumb))
		sk.set_bone_pose_rotation(Bn.finger(s, 0, 2), Quaternion(tax, 0.45 * thumb))
	# Uma digitação nunca deixa todos os dedos rígidos e sincronizados.
	if encounter.weight < 0.01 and pose in ["sentado_mesa", "sentar_celular"]:
		for side: int in [1, -1]:
			var index := 0 if side == 1 else 1
			var axis: Vector3 = _hand_a[index]
			for finger in range(1, 5):
				var curl := 0.14
				if pose == "sentado_mesa":
					curl += 0.22 * _typing_weight() * maxf(sin(t * (7.0 + finger * 0.7) + finger * 1.9 + side + _var * 6.0), 0.0)
				elif side == -1 and finger == 1:
					curl += 0.16 * maxf(sin(t * 4.0 + _var), 0.0)
				else:
					curl = 0.35
				for segment in 3:
					sk.set_bone_pose_rotation(Bn.finger(side, finger, segment), Quaternion(axis, -float(side) * curl * [0.8, 1.0, 0.6][segment]))


# ------------------------------------------------------------------ ajudas

static func qx(deg: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg))


static func qy(deg: float) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(deg))


func _e(k: String, def := 0.0) -> float:
	return float(emo.get(k, def))


static func qz(deg: float) -> Quaternion:
	return Quaternion(Vector3.BACK, deg_to_rad(deg))


func _base() -> Array:
	var r: Array = []
	r.resize(B.BONE_NAMES.size())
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
	# Respiração: o ritmo e a profundidade mudam com a emoção (ansioso respira curto e rápido,
	# cansado suspira fundo). Os ombros sobem um pouco a cada inspiração.
	var rate := 1.6 * _e("respira", 1.0)
	var depth := amp * _e("respira_amp", 1.0)
	var br := sin(t * rate + _var * 6.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.2 * br * depth)
	r[B.PESCOCO] = r[B.PESCOCO] * qx(0.8 * br * depth)
	var sh := maxf(br, 0.0) * 0.9 * depth
	r[B.OMBRO_E] = r[B.OMBRO_E] * qz(sh)
	r[B.OMBRO_D] = r[B.OMBRO_D] * qz(-sh)


func _head(r: Array, pitch := 0.0) -> void:
	r[B.CABECA] = r[B.CABECA] * qy(rad_to_deg(look)) * qx(pitch + rad_to_deg(look_pitch))


# ------------------------------------------------------------------ poses

func _office_reaction(r: Array, cue: String, w: float) -> void:
	# A cabeça antecede os ombros, que conduzem a mão. A ênfase termina
	# uma vez e dá lugar à espera, mesmo com o relógio da simulação parado.
	var elapsed := maxf(0.0, social_cue_time) * lerpf(0.90, 1.12, _var)
	var accent := smoothstep(0.0, 0.18, elapsed) * (1.0 - smoothstep(0.46, 1.48, elapsed))
	var reach := smoothstep(0.08, 0.42, elapsed) * (1.0 - smoothstep(0.95, 1.73, elapsed))
	var pulse := sin(elapsed * 2.7)
	var nod := smoothstep(0.0, 0.28, elapsed) * (1.0 - smoothstep(0.28, 0.56, elapsed))
	var free := pose in ["em_pe", "conversar", "em_pe_falando", "sentar_falando", "sentado", "sentado_mesa", "sentado_reuniao", "digitar"]
	match cue:
		"atento":
			r[B.CABECA] *= qx((2.0 + 7.0 * nod + pulse) * w)
			r[B.PEITO] *= qx(3.0 * w)
		"apreensivo", "hesitate":
			r[B.COLUNA] *= qx((4.0 + 3.0 * accent) * w)
			r[B.CABECA] *= qx((6.0 + 7.0 * accent) * w) * qz((4.0 + pulse) * w)
			r[B.OMBRO_E] *= qz(6.0 * reach * w)
			r[B.OMBRO_D] *= qz(-5.0 * reach * w)
			if free and cue == "hesitate":
				r[B.BRACO_E] = r[B.BRACO_E].slerp(qy(-32) * qx(-28), reach * w)
				r[B.ANTEBRACO_E] = r[B.ANTEBRACO_E].slerp(qx(-115), reach * w)
		"aliviado":
			r[B.PEITO] *= qx((-3.0 - 4.0 * accent + pulse) * w)
			r[B.CABECA] *= qx((-4.0 * accent + 3.0 * reach) * w)
			r[B.OMBRO_E] *= qz(-4.0 * reach * w)
			r[B.OMBRO_D] *= qz(4.0 * reach * w)
		"discorda":
			r[B.CABECA] *= qy((2.0 * pulse + sin(elapsed * 11.0) * 12.0 * accent) * w)
			r[B.PEITO] *= qy(-4.0 * reach * w)
		"surpreso":
			r[B.CABECA] *= qx((-3.0 - 9.0 * accent) * w)
			r[B.PEITO] *= qx(-5.0 * accent * w)
			r[B.OMBRO_E] *= qz(7.0 * accent * w)
			r[B.OMBRO_D] *= qz(-7.0 * accent * w)
		"explica", "idea", "stop":
			var stop := cue == "stop"
			r[B.CABECA] *= qx((4.0 * nod - 5.0 * accent + pulse) * w)
			r[B.PEITO] *= qy(-7.0 * reach * w) * qx((-4.0 if stop else 3.0) * reach * w)
			if free:
				var upper := 69.0 if stop else (48.0 if cue == "idea" else 38.0)
				var elbow := 33.0 if stop else (108.0 if cue == "idea" else 72.0)
				r[B.BRACO_E] = r[B.BRACO_E].slerp(qz(13) * qx(-upper - 4.0 * pulse), reach * w)
				r[B.ANTEBRACO_E] = r[B.ANTEBRACO_E].slerp(qx(-elbow), reach * w)
				r[B.MAO_E] *= qx((-52.0 if stop else -12.0) * reach * w)
		"weigh":
			var side := sin((elapsed - 0.18) * 5.4)
			r[B.CABECA] *= qz((2.0 + 6.5 * side * reach) * w)
			r[B.PEITO] *= qy(5.0 * side * reach * w)
			if free:
				for signum: int in [1, -1]:
					if signum == -1 and office_cup:
						continue
					var b := B.BRACO_E if signum == 1 else B.BRACO_D
					r[b] = r[b].slerp(qz(18 * signum) * qx(-37), reach * w)
					r[b + 1] = r[b + 1].slerp(qx(-74 - 15 * signum * side), reach * w)
					r[b + 2] *= qy(-44.0 * signum * reach * w)


func _compute(p: String) -> Array:
	prop = ""
	finger_tap = 0.0
	_eye_lead = Vector2.ZERO
	_accent = 0.0
	_pause_weight = 0.0
	_mouse = 0.0
	_stand_off = Vector3.ZERO
	var r := _base()
	var root := Vector3.ZERO
	var hip := float(j.get("hip", 0.9))
	match p:
		"andar", "correr", "esgueirar":
			if p == "andar" and speed <= 2.6 and _mocap_ok():
				root = _mocap_walk(r)
			else:
				root = _locomotion(r, p)
		"sentado", "sentado_mesa", "sentado_alto", "sentar_celular", "sentar_falando", "sentado_reuniao", "dirigir", "car_driver", "car_passenger", "comer", "balanco", "digitar", "sentado_celular", "relaxar", "chorar":
			root = _sit(r, p, hip)
		"deitado", "dormir", "intimidade", "morto", "caido":
			root = _lie(r, p, hip)
		"caido_brucos", "morto_brucos":
			root = _prone(r, hip)
		"levantar_costas", "levantar_brucos":
			return _getup(p, hip)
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
		"pull_drawer", "open_door", "write_board", "pool_shot", "read_book", "remote", "inspect", "tend_plant", "wash_hands", "brew":
			root = _use_object(r, p)
		"imprimir":
			_stand(r)
			var reach := smoothstep(0.1, 0.4, fposmod(t * 0.22 + _var, 1.0)) * (1.0 - smoothstep(0.6, 0.9, fposmod(t * 0.22 + _var, 1.0)))
			_arm(r, -1, 25 + 30 * reach, 8, 55 - 25 * reach, 0, 10)
			_arm(r, 1, 14, 8, 45)
			r[B.COLUNA] = r[B.COLUNA] * qx(5 * reach)
			_head(r, 14 + 8 * reach)
		"break_time":
			_stand(r)
		"beber", "fumar":
			_stand(r)
			_sip(r, p)
		"em_pe":
			_stand(r)
			if _mocap_ok():
				_mocap_upper(r, "parado")
			_idle_arms(r)
		"em_pe_usando", "cozinhar", "trabalhar":
			_stand(r)
			var w := sin(t * 3.1 + _var * 5.0)
			var w2 := sin(t * 2.3 + 1.0)
			_arm(r, 1, 38 + 8 * w, 8, 70 + 10 * w2)
			_arm(r, -1, 40 - 8 * w2, 8, 68 + 12 * w)
			r[B.COLUNA] = r[B.COLUNA] * qx(6)
			_head(r, 18)
		"em_pe_falando", "conversar":
			_stand(r)
			if _mocap_ok():
				_mocap_upper(r, "falando" if p == "em_pe_falando" or talking else "parado")
				if p == "conversar" and not talking:
					_listen(r)
			elif p == "conversar" and not talking:
				_listen(r)
			else:
				var g1 := sin(t * 1.7 + _var * 9.0)
				var g2 := sin(t * 2.3 + 2.0 + _var * 3.0)
				_arm(r, 1, 18 + 22 * maxf(g1, 0.0), 10, 30 + 55 * maxf(g1, 0.0), -10)
				_arm(r, -1, 14 + 26 * maxf(g2, 0.0), 10, 25 + 60 * maxf(g2, 0.0), -10)
				_head(r, 4 * sin(t * 2.9))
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
		"celular":
			_stand(r)
			_arm(r, -1, 25, 25, 150, 20)
			_arm(r, 1, 0, 6, 10)
			look = sin(t * 0.5) * 0.3
			_head(r, 8)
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
			_leg(r, 1, 14, 20, -6, 4)
			_leg(r, -1, -8, 6, 4, 4)
			var crank := t * 9.0
			_arm(r, -1, 95 + 6 * sin(t * 3.0), 6, 40, 0, 12)
			_arm(r, 1, 55 + 10 * sin(crank), 14 + 8 * cos(crank), 80, 0, 24)
			r[B.COLUNA] = qx(-12)
			root = Vector3(0, -0.02 * H, -0.03 * H)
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
			_stand(r)
			_head(r)
	if emo.has("office") and p in ["em_pe_falando", "conversar", "sentar_falando", "sentado_reuniao"]:
		_conversation_style(r)
	if absf(social_yaw) > 0.0001 or social_listen > 0.003 or social_speak > 0.003:
		var gaze_deg := rad_to_deg(social_yaw)
		var n := maxf(0.0, sin(t * 2.7 + _var * TAU))
		var nod := n * n * n * n
		r[B.CABECA] = r[B.CABECA] * qy(gaze_deg * 0.83) * qx(5.0 * social_listen * nod - social_mood * social_speak * 3.0)
		r[B.PESCOCO] = r[B.PESCOCO] * qy(gaze_deg * 0.17)
		if p in ["em_pe_falando", "conversar", "sentar_falando", "sentado_reuniao"] and social_speak > 0.003:
			var beat := (1.0 + sin(t * (3.0 + _var) + _var * 7.0)) * 0.5
			r[B.ANTEBRACO_E] = r[B.ANTEBRACO_E] * qx((-5.0 - 9.0 * beat) * social_speak)
			r[B.PEITO] = r[B.PEITO] * qx(-3.5 * social_mood * social_speak)
	if social_cue_weight > 0.003 and p != "andar":
		_office_reaction(r, social_cue, social_cue_weight)
	if office_cup and (is_seated_pose(p) or p in ["andar", "em_pe", "conversar", "em_pe_falando"]):
		_arm(r, -1, 31 + 37 * office_cup_sip, 10, 91 + 24 * office_cup_sip, 0, 8)
	if hold != "" and p in ["em_pe", "andar", "correr", "esgueirar", "encolhido", "choque"]:
		_weapon_layer(r)
	if limp > 0.0 and p in ["andar", "correr", "esgueirar"]:
		var ph := sin(_phase * TAU)
		r[B.RAIZ] = r[B.RAIZ] * qz(7.0 * limp * ph)
		r[B.COLUNA] = r[B.COLUNA] * qz(-5.0 * limp * ph)
		root.y -= 0.025 * H * limp * maxf(ph, 0.0)
	# ações curtas por cima
	if action != "" and _action_layer(r):
		return [r, root]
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
	_body_language(r, p)
	if p in ["em_pe", "em_pe_falando", "conversar"] and action.is_empty() and hold.is_empty() and sk.get_bone_count() >= B.Bn.TOTAL:
		support_motion.standing(self, r)
	if glance.weight > 0.0 and encounter.weight < 0.001:
		glance.pose(self, r)
	if p == "break_time" and not break_motion.kind.is_empty():
		break_motion.apply(self, r, root + _stand_off)
	elif p == "comer":
		meal.eat(self, r, root + _stand_off)
	elif p in ["beber", "brew"] and prop != "" and not office_cup:
		meal.drink(self, r, root + _stand_off, prop == "caneca")
	if p == "digitar" and emo.has("office") and action == "" and hold == "":
		_desk_hands(r, root)
	if encounter.weight > 0.001 and p in ["em_pe", "em_pe_falando", "conversar", "sentar_falando", "sentado", "sentado_mesa", "sentado_reuniao", "digitar"]:
		encounter.pose(self, r, root + _stand_off)
	if improv.weight > 0.001 and p in ["em_pe", "em_pe_falando", "sentar_falando"]:
		improv.pose(self, r, root + _stand_off)
	if free.weight > 0.001 and confront.weight <= 0.001:
		return [r, free.pose(self, r, root + _stand_off)]
	if confront.weight > 0.001 and (p in ["em_pe","sentar_falando"] or (p == "andar" and confront.role == "audience")):
		return [r,confront.pose(self,r,root + _stand_off)]
	return [r, root + _stand_off]


## Linguagem corporal por cima de qualquer pose acordada: a coluna curva no cansaço, o peito abre
## na confiança, os ombros sobem na tensão, a cabeça baixa na preocupação e tomba no tédio. Ao andar,
## o corpo inclina para dentro da curva e a cabeça vira antes do corpo.
func _body_language(r: Array, p: String) -> void:
	if emo.is_empty() or p in ["deitado", "dormir", "intimidade", "morto", "caido", "caido_brucos", "morto_brucos",
			"levantar_costas", "levantar_brucos", "nadando", "agonia", "desmaiado"]:
		return
	var seated := is_seated_pose(p)
	var k := 0.6 if seated else 1.0
	r[B.COLUNA] = r[B.COLUNA] * qx(_e("coluna") * k)
	r[B.PEITO] = r[B.PEITO] * qx(_e("peito") * k)
	var sh := _e("ombros")
	r[B.OMBRO_E] = r[B.OMBRO_E] * qz(sh)
	r[B.OMBRO_D] = r[B.OMBRO_D] * qz(-sh)
	r[B.CABECA] = r[B.CABECA] * qx(_e("cabeca") * (0.7 if seated else 1.0)) * qz(_e("inclina"))
	var restless := _e("inquieto")
	if restless > 0.05:
		# micro movimentos: ajeita o corpo, olha em volta rápido
		r[B.PESCOCO] = r[B.PESCOCO] * qy(sin(t * 3.3 + _var * 7.0) * 4.0 * restless)
		r[B.COLUNA] = r[B.COLUNA] * qz(sin(t * 2.1 + _var * 3.0) * 1.5 * restless)
	if p in ["andar", "correr", "esgueirar"]:
		r[B.RAIZ] = r[B.RAIZ] * qz(_turn_lean)
		r[B.COLUNA] = r[B.COLUNA] * qz(_turn_lean * 0.5)
		r[B.CABECA] = r[B.CABECA] * qy(clampf(-yaw_rate * 10.0, -18.0, 18.0))


# ------------------------------------------------------------------ escritório

## Braço misturado entre duas poses [fwd, out, elbow, twist, inward] (k 0..1).
func _arm_mix(r: Array, side: int, a: Array, b: Array, k: float) -> void:
	var v: Array = []
	for i in 5:
		v.append(lerpf(float(a[i]), float(b[i]), k))
	_arm(r, side, v[0], v[1], v[2], v[3], v[4])


## Janela de um gesto que se repete: devolve [tipo, peso 0..1]. Cada pessoa tem seu ritmo.
func _fidget(period: float, dur: float, kinds: int) -> Array:
	var per := period * (0.8 + 0.5 * _var)
	var tt := t + _var * 37.0
	var n := floori(tt / per)
	var ft := tt - n * per
	if ft > dur:
		return [-1, 0.0]
	var kind := int(fposmod(float(n) * 7.13 + _var * 11.0, float(kinds)))
	var w := smoothstep(0.0, 0.45, ft) * (1.0 - smoothstep(dur - 0.45, dur, ft))
	return [kind, w]


## Trabalhando sentado: digita em rajadas, vai ao mouse, e de tempo em tempo toma um gole, coça a
## cabeça, apoia o queixo, se espreguiça (cansado) ou esfrega os olhos (estressado).
func _type(r: Array) -> void:
	if emo.has("office"):
		_work_rhythm(r, emo.office)
		return
	var burst := smoothstep(-0.2, 0.3, sin(t * 0.55 + _var * 9.0) + 0.4 * sin(t * 1.7))
	var mouse := 1.0 - burst
	var tapl := sin(t * 17.0 + _var * 3.0) * burst
	var tapr := sin(t * 19.0 + 1.3) * burst
	var lt: Array = [46, 9, 82 + 2.5 * tapl, 0, 6]
	var rt: Array = [46 - 2 * mouse, 9 + 12 * mouse, 82 + 2.5 * tapr - 4 * mouse, 0, 6 - 6 * mouse]
	var lean := 6.0 - 4.0 * mouse
	var hp := 12.0
	look = sin(t * 0.37 + _var * 2.0) * 0.12
	finger_tap = burst
	var f := _fidget(13.0, 2.8, 6)
	var kind: int = f[0]
	var w: float = f[1]
	if kind == 3 and energy > 0.45:
		kind = 4
	if kind == 5 and stress < 0.55:
		kind = 2
	var lf: Array = lt
	var rf: Array = rt
	match kind:
		0:   # gole na caneca
			rf = [62, 10, 142, 0, 28]
			hp = 2.0
			prop = "caneca" if w > 0.05 else ""
		1:   # coça a cabeça
			rf = [150, 38, 150, 0, 10]
			hp = 16.0
		2:   # queixo na mão, pensando
			rf = [52, 4, 150, 0, 32]
			lean = 12.0
			hp = 6.0
		3:   # espreguiça
			lf = [168, 14, 18, 0, 0]
			rf = [168, 14, 18, 0, 0]
			lean = -10.0
			hp = -12.0
		4:   # olha em volta
			look = lerpf(look, sin(t * 1.1) * 0.8, w)
		5:   # esfrega os olhos
			lf = [64, 4, 150, 0, 34]
			rf = [64, 4, 150, 0, 34]
			hp = 24.0
			lean = 14.0
	if kind >= 0:
		finger_tap *= 1.0 - w
	_arm_mix(r, 1, lt, lf, w)
	_arm_mix(r, -1, rt, rf, w)
	r[B.COLUNA] = qx(lerpf(6.0 - 4.0 * mouse, lean, w))
	_head(r, lerpf(12.0, hp, w) + 1.5 * sin(t * 0.8))


## Decide no começo da pausa e mantém a escolha até o fim do movimento.
func _work_pause(profile: Dictionary, cycle: int) -> String:
	var turn := (cycle + floori(_var * 11.0)) % 4
	if profile.disguise or (profile.watched and _e("tension") > 0.36):
		return "check"
	if energy < 0.3 and turn % 2 == 0:
		return "stretch"
	if profile.headset and (turn == 0 or turn == 2 or profile.role == "phone" and turn == 3):
		return "headset"
	if profile.watch and (turn == 1 or profile.punctual and turn == 3):
		return "watch"
	if profile.glasses and turn == 2:
		return "glasses"
	if profile.coffee and turn % 2 == 1:
		return "coffee"
	if _e("tension") > 0.62:
		return "check" if turn % 2 else "temple"
	if profile.curious and turn == 0:
		return "check"
	if turn == 3:
		return "review" if _e("focus") > 0.6 else "stretch"
	match profile.role:
		"design": return "frame"
		"read": return "review"
		"lead", "phone": return "check" if not profile.quiet else "review"
		"keyboard": return "stretch" if turn == 1 else "review"
	return "temple" if turn == 2 else "review"


func _work_rhythm(r: Array, profile: Dictionary) -> void:
	var focus := _e("focus", 0.5)
	var nerves := _e("tension")
	var clock := _work_clock
	var phase := (clock + 26.0 * _var) / lerpf(8.6, 12.2, _var)
	var cycle := floori(phase)
	if cycle != _pause_index:
		_pause_index = cycle
		_pause_kind = _work_pause(profile, cycle)
	var u := phase - cycle
	var available := 1.0 - maxf(social_cue_weight, maxf(social_speak, social_listen))
	if office_cup:
		available = 0.0
	var glance := smoothstep(0.0, 0.036, u) * (1.0 - smoothstep(0.166, 0.256, u)) * available
	_pause_weight = smoothstep(0.012, 0.083, u) * (1.0 - smoothstep(0.18, 0.266, u)) * available
	var w := _pause_weight
	var role_offset := 0.38 if profile.role == "keyboard" else (-0.42 if profile.role in ["design", "read"] else 0.0)
	var rhythm := sin(clock * 0.98 + _var * 9.0) + 0.48 * sin(clock * 2.1) + focus * 0.43 + role_offset
	var burst := smoothstep(-0.28, 0.35, rhythm)
	_mouse = 1.0 - burst
	finger_tap = burst * (1.0 - w)
	_arm(r, 1, 28, 6, 72, 0, 19)
	_arm(r, -1, 28, 6, 72, 0, 18)
	var pitch := 3.0 + 4.5 * burst
	var lean := 5.5 + 4.0 * focus + 2.4 * burst
	var yaw := sin(clock * 0.85 + _var * TAU) * (7.0 if profile.role == "design" else 3.0)
	var tilt := 0.0
	# Os olhos vão primeiro, depois a cabeça. O olhar do Worker para o chefe
	# continua válido e não é sobrescrito no fim de cada quadro.
	var side := 1.0 if _var > 0.5 else -1.0
	match _pause_kind:
		"headset", "glasses", "temple":
			tilt = -7.0 * w
			pitch += (8.0 if _pause_kind == "temple" else 3.5) * glance
			_accent = 0.47 * glance
		"watch":
			pitch += 24.0 * glance
			yaw += 12.0 * w
			_eye_lead = Vector2(6, -8) * glance
		"coffee":
			prop = "caneca" if w > 0.05 else ""
			_arm_mix(r, -1, [28, 6, 72, 0, 18], [62, 10, 142, 0, 28], w)
			pitch -= 12.0 * w
		"check":
			yaw += side * 34.0 * w
			pitch -= 8.0 * w
			_eye_lead = Vector2(12.0 * side, 3.0) * glance
			r[B.PEITO] *= qy(side * 9.0 * w)
			_accent = (0.25 + nerves * 0.64) * glance
		"stretch":
			lean -= 16.0 * w
			pitch -= 10.0 * w
			r[B.OMBRO_E] *= qz(9.0 * w)
			r[B.OMBRO_D] *= qz(-9.0 * w)
		"frame":
			lean -= 10.0 * w
			tilt += 13.0 * side * w
			yaw += 8.0 * sin(clock * 2.6) * glance
		"review":
			var scan := sin(clock * 4.7 + _var * TAU)
			lean += 7.0 * w
			yaw += 7.0 * scan * w
			_eye_lead = Vector2(6.0 * scan, -2.0) * glance
	r[B.COLUNA] = qx(lean)
	r[B.CABECA] = qy(yaw) * qz(tilt)
	_head(r, pitch - 0.46 * lean)
	if screen.weight > 0.0:
		screen.pose(self, r)


## O posto padrão tem tampo a 75 cm e o teclado a 52 cm do assento.
## Mãos alcançam as teclas e o mouse em espaço do corpo. O círculo do
## cotovelo é o mesmo usado para puxadores, sem alongar as mãos.
func _desk_hands(r: Array, root: Vector3) -> void:
	var w := _pause_weight
	var mouse := _mouse
	var clock := _work_clock
	var free := 1.0 - maxf(social_cue_weight, maxf(social_speak, social_listen))
	for s: int in [1, -1]:
		if s < 0 and office_cup:
			continue
		var use_mouse := mouse if s < 0 else 0.0
		var tap := sin(clock * (14.0 if s == 1 else 17.0) + s) * finger_tap
		var lateral := (0.101 + 0.015 * sin(clock * 2.3 + s) + use_mouse * 0.19) * s
		var at := Vector3(lateral, 0.817 + tap * 0.004 - use_mouse * 0.009, 0.52 - H * 0.074 + 0.012 * cos(clock * 2.6 + s))
		var hand := qy(-s * (13.0 - 12.0 * use_mouse)) * qx(1.0 + tap * 1.7) * qz(90.0 * s) * qx(-90.0)
		var contact := free
		var to_head := 0.0
		if w > 0.0 and _pause_kind == "coffee" and s < 0:
			contact *= 1.0 - w
		elif w > 0.0 and _pause_kind == "watch" and s == 1:
			at = at.lerp(Vector3(0.045, seat_h + 0.48, 0.31), w)
			hand = hand.slerp(qy(-60) * qz(72) * qx(-90), w)
		elif w > 0.0 and _pause_kind in ["headset", "glasses", "temple"] and s == 1:
			var head := _rest_root + root
			var orientation: Quaternion = r[B.RAIZ]
			for bone: int in [B.COLUNA, B.PEITO, B.PESCOCO, B.CABECA]:
				head += orientation * sk.get_bone_rest(bone).origin
				orientation *= r[bone]
			var ear := _pause_kind == "headset"
			to_head = w
			var target := Vector3(0.074, -0.049, 0.037) if ear else Vector3(0.057, -0.039, 0.079)
			at = at.lerp(head + orientation * target * H, w)
			at.z += sin(PI * w) * 0.061
			hand = hand.slerp(orientation * qz(16) * qx(148 if ear else 163), w)
		if screen.weight > 0.0:
			var other := screen.hand(self, r, root, s)
			if not other.is_empty():
				at = at.lerp(other[0], screen.weight)
				hand = hand.slerp(other[1], screen.weight)
				to_head = lerpf(to_head, other[2], screen.weight)
		_reach_handle(r, root, s, at, contact, hand, to_head)


func _conversation_style(r: Array) -> void:
	var free := 1.0 - social_cue_weight
	var outgoing := _e("openness")
	var nerves := _e("tension")
	var confident := _e("confidence") * (1.0 - nerves)
	var pulse := 0.5 + 0.5 * sin(t * (3.3 + 0.75 * _var) + _var * 12.0)
	var speaking := social_speak * free
	var listening := social_listen * _e("listen") * free
	var beat := pulse * pulse * speaking
	_accent = beat * outgoing + listening * 0.42 * pulse
	r[B.COLUNA] *= qx(6.0 * listening - 4.0 * confident * speaking)
	r[B.CABECA] *= qz((6.0 if _var > 0.5 else -6.0) * listening) * qx(5.0 * pulse * listening)
	_eye_lead = Vector2(sin(t * 3.4) * 7.0, -6.0) * nerves * (1.0 - pulse) * free
	# Gestos de ênfase assimétricos. A caneca e as reações de evento têm prioridade.
	for s: int in [1, -1]:
		if s < 0 and office_cup:
			continue
		var upper := B.BRACO_E if s == 1 else B.BRACO_D
		var lead := 1.0 if (s == 1) == (_var < 0.5) else 0.48
		var lift := lead * beat * (0.4 + outgoing * 0.6)
		r[upper] *= qz(s * lift * (8.0 + 13.0 * confident)) * qx(-17.0 * lift)
		r[upper + 1] *= qx(-16.0 * lift)
		r[upper + 2] *= qy(s * 28.0 * lift) * qz(s * 12.0 * lift)


## De pé com copo ou cigarro: segura na altura do peito e leva à boca de tempo em tempo.
func _sip(r: Array, p: String) -> void:
	var per := 6.5 if p == "fumar" else 5.0
	var ft := fposmod(t + _var * 13.0, per)
	var k := smoothstep(0.0, 0.5, ft) * (1.0 - smoothstep(1.6, 2.2, ft))
	var hold: Array = [28, 10, 100, 0, 18] if p == "beber" else [14, 12, 96, 0, 14]
	_arm_mix(r, -1, hold, [58, 10, 146, 0, 30], k)
	if p == "fumar":
		_arm(r, 1, 30, 4, 100, 0, 44)   # braço cruzado embaixo
		prop = "cigarro"
	else:
		prop = "copo"
	_head(r, -4.0 * k + 3.0)


## Ouvindo numa conversa: braços cruzados ou soltos, balança a cabeça de vez em quando.
func _listen(r: Array) -> void:
	var cross := float(fposmod(_var * 17.0, 1.0) < 0.5)
	var arms: Array = [30, 12, 105, -67, 11] if cross > 0.5 else [4, 6, 14, 0, 0]
	_arm(r, 1, arms[0], arms[1], arms[2], arms[3], arms[4])
	_arm(r, -1, float(arms[0]) - 4.0, arms[1], float(arms[2]) + 4.0, arms[3], arms[4])
	var nod := maxf(sin(t * 0.8 + _var * 3.0), 0.0)
	_head(r, 4.0 + 7.0 * sin(t * 6.0) * smoothstep(0.85, 1.0, nod))


## Parado de pé: alterna entre braços soltos, cruzados, mãos para trás e olhar o relógio.
func _idle_arms(r: Array) -> void:
	var f := _fidget(9.0, 6.0, 4)
	var kind: int = f[0]
	var w: float = f[1]
	var rest: Array = [2, 5, 10, 0, 0]
	if _mocap_ok():
		# com o clipe: o gesto (cruzar os braços, mãos para trás, olhar o relógio) entra por cima
		if kind < 0 or kind == 3:
			if kind == 3:
				look = sin(t * 0.9) * 0.7 * w
			r[B.COLUNA] = r[B.COLUNA] * qx(5.0 * (1.0 - energy))
			return
		var tmp := r.duplicate()
		match kind:
			0:
				_arm(tmp, 1, 30, 12, 105, -67, 11)
				_arm(tmp, -1, 23, 11, 99, -69, 11)
			1:
				_arm(tmp, 1, -24, 8, 40, 0, -20)
				_arm(tmp, -1, -24, 8, 40, 0, -20)
			2:
				_arm(tmp, 1, 40, 8, 100, 0, 34)
				_arm(tmp, -1, 30, 8, 90, 0, 40)
				_head(r, 22 * w)
		for b: int in [B.OMBRO_E, B.BRACO_E, B.ANTEBRACO_E, B.MAO_E, B.OMBRO_D, B.BRACO_D, B.ANTEBRACO_D, B.MAO_D]:
			var target: Quaternion = tmp[b]
			if b == B.OMBRO_E or b == B.OMBRO_D or b == B.MAO_E or b == B.MAO_D:
				target = Quaternion.IDENTITY
			r[b] = (r[b] as Quaternion).slerp(target, w)
		r[B.COLUNA] = r[B.COLUNA] * qx(5.0 * (1.0 - energy))
		return
	match kind:
		0:
			_arm_mix(r, 1, rest, [30, 12, 105, -67, 11], w)
			_arm_mix(r, -1, rest, [23, 11, 99, -69, 11], w)
		1:
			_arm_mix(r, 1, rest, [-24, 8, 40, 0, -20], w)
			_arm_mix(r, -1, rest, [-24, 8, 40, 0, -20], w)
		2:
			_arm_mix(r, 1, rest, [40, 8, 100, 0, 34], w)
			_arm_mix(r, -1, rest, [30, 8, 90, 0, 40], w)
			_head(r, 22 * w)
		3:
			look = sin(t * 0.9) * 0.7 * w
	# cansaço pesa nos ombros
	r[B.COLUNA] = r[B.COLUNA] * qx(5.0 * (1.0 - energy))


func _stand(r: Array) -> void:
	# De pé ninguém fica igual a uma estátua: o peso vai para uma perna (a outra relaxa o joelho e
	# o pé sai um pouco), o quadril cai do lado livre e o tronco compensa. A troca de apoio vem a
	# cada 6 a 14 s, mais rápida em quem está inquieto, com um pequeno ajuste de equilíbrio.
	var restless := _e("inquieto")
	var side := support_motion.side
	_support = side
	var sway := sin(t * 0.7 + _var * 3.0) * 0.6 + sin(t * 1.9 + _var * 5.0) * 0.2 * (1.0 + restless * 2.0)
	var free_l := maxf(-side, 0.0)        # perna esquerda livre quando o apoio é na direita
	var free_r := maxf(side, 0.0)
	_leg(r, 1, 3.0 * free_l, 2 + 13.0 * free_l, -4.0 * free_l, 2.5 + sway * 0.6 - side * 1.4)
	_leg(r, -1, 3.0 * free_r, 2 + 13.0 * free_r, -4.0 * free_r, 2.5 - sway * 0.6 + side * 1.4)
	_arm(r, 1, 2 + sin(t * 0.9) * 1.5, 5, 10)
	_arm(r, -1, 2 - sin(t * 0.9) * 1.5, 5, 10)
	r[B.RAIZ] = qz(sway * 0.8 + side * 3.2)
	r[B.COLUNA] = qz(-sway * 0.6 - side * 2.0)
	r[B.PEITO] = qz(-side * 1.2)
	_stand_off = Vector3(side * 0.011 * H, -0.006 * H * absf(side), 0)
	# inquieto: balança no lugar e mexe o pé
	if restless > 0.05:
		var tap := maxf(sin(t * 9.0 + _var * 4.0), 0.0) * restless
		var foot_b := B.PE_E if side < 0.0 else B.PE_D
		r[foot_b] = r[foot_b] * qx(-14.0 * tap)
	_breath(r)


func _mocap_ok() -> bool:
	return mocap_on and mocap != null


## Tronco, braços, cabeça e dedos do clipe (as pernas e o apoio continuam os de _stand). Cada um
## começa o clipe num ponto e anda um pouco mais rápido ou devagar, para ninguém mexer igual.
func _mocap_upper(r: Array, clip: String) -> void:
	var rate := 0.85 + 0.3 * _var
	mocap.sample(clip, t * rate + _var * 17.0, r, 1.0, UPPER)
	# O clipe de pé foi gravado com o quadril dele. Ao usar o apoio próprio
	# do personagem, a inclinação de repouso desse quadril não acompanha o
	# tronco. Limita a extensão de cada vértebra, mantendo giro e balanço.
	for bone: int in [B.COLUNA, B.PEITO, B.PESCOCO, B.CABECA]:
		var pitch := (r[bone] as Quaternion).get_euler().x
		var range_rad := 0.11 if bone == B.CABECA else 0.067
		r[bone] *= Quaternion(Vector3.RIGHT, range_rad * tanh(pitch / range_rad) - pitch)


## Andar do clipe, no compasso da passada (o pé não escorrega). Parando, mistura com o parado.
func _mocap_walk(r: Array) -> Vector3:
	var clip := "andar_formal" if _var < 0.3 and MocapClips.has("andar_formal") else "andar"
	var len_c := MocapClips.length(clip)
	var k := _walk_k
	var root := Vector3.ZERO
	if k < 0.999:
		_stand(r)
		_mocap_upper(r, "parado")
	var rt := mocap.sample(clip, _phase * len_c, r, k)
	# o balanço do quadril do clipe é de quem anda a 1 m/s; mais rápido, o passo acelera e o
	# balanço lateral diminui
	var sway := lerpf(0.7, 0.4, clampf((speed - 1.0) / 0.8, 0.0, 1.0))
	root = root.lerp(Vector3(rt.x * sway, rt.y * 0.8, 0.0), k)
	_stand_off *= 1.0 - k
	# braço balança mais ou menos com o ânimo
	var arm := _e("andar_braco", 1.0)
	if absf(arm - 1.0) > 0.02:
		for b: int in [B.BRACO_E, B.BRACO_D]:
			r[b] = Quaternion.IDENTITY.slerp(r[b], clampf(arm, 0.3, 1.6))
	return root


func _locomotion(r: Array, p: String) -> Vector3:
	var run := p == "correr" or speed > 2.6
	var sneak := p == "esgueirar"
	var a := _phase * TAU
	var k := clampf(speed / (4.0 if run else 1.4), 0.0, 1.15)
	var th := (34.0 if run else 24.0) * k
	var kn_amp := (85.0 if run else 55.0) * k
	for side: int in [1, -1]:
		var ph := a + (0.0 if side == 1 else PI)
		var swing := sin(ph)
		var knee := 5.0 + kn_amp * pow(maxf(cos(ph + PI * 0.25), 0.0), 1.4)
		if run:
			knee += 20.0
		var foot := -knee * 0.25 + swing * 10.0
		_leg(r, side, th * swing + (10.0 if run else 0.0), knee + (30.0 if sneak else 0.0), foot, 1.5)
		# braço oposto à perna
		var arm_sw := -sin(ph) * (38.0 if run else 20.0) * k * _e("andar_braco", 1.0)
		var elbow := (85.0 if run else 14.0) + maxf(arm_sw, 0.0) * 0.6
		_arm(r, side, arm_sw + (10.0 if run else 0.0), 7.0, elbow)
	var twist := sin(a) * (10.0 if run else 6.0) * k
	r[B.RAIZ] = qy(twist) * qz(sin(a) * 2.0)
	r[B.PEITO] = qy(-twist * 1.4)
	r[B.COLUNA] = qx((14.0 if run else 3.0) + (22.0 if sneak else 0.0))
	_head(r, -((10.0 if run else 2.0) + (15.0 if sneak else 0.0)))
	var bob := -(0.012 if not run else 0.03) * H * pow(sin(a), 2.0) * _e("andar_balanco", 1.0)
	if run:
		bob += 0.03 * H * maxf(cos(2.0 * a), 0.0)
	var drop := -0.12 * H if sneak else 0.0
	return Vector3(sin(a) * 0.006 * H, bob + drop - (0.02 * H if run else 0.0), 0)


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
	var wrist := _wheel_center + Vector3(side * 0.175, -0.015, -0.065)
	var axis := (wrist - shoulder).normalized()
	var distance := clampf(shoulder.distance_to(wrist), 0.05, upper.length() + lower.length() - 0.001)
	var along := (upper.length_squared() - lower.length_squared() + distance * distance) / (2.0 * distance)
	var bend := Vector3(side * 0.3, -1, 0).slide(axis).normalized()
	var elbow := axis * along + bend * sqrt(maxf(0.0, upper.length_squared() - along * along))
	r[arm] = Quaternion(upper.normalized(), parent.inverse() * elbow.normalized())
	var forearm := parent * (r[arm] as Quaternion)
	r[arm + 1] = Quaternion(lower.normalized(), forearm.inverse() * (axis * distance - elbow).normalized())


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
			# Digitação em rajadas, pausa para ler a tela e uso do mouse.
			var typing := _typing_weight()
			var mouse := 1.0 - typing
			_arm(r, 1, 48, 8, 78 + 2 * typing * sin(t * 10.1 + _var))
			_arm(r, -1, 48 - 5 * mouse, 8 + 10 * mouse, 80 + 2 * typing * sin(t * 9.3 + 1.0))
			r[B.MAO_E] = qx(-6 + 2 * typing * sin(t * 12.0))
			r[B.MAO_D] = qx(-6 + 2 * typing * sin(t * 11.3 + 1.0)) * qy(4 * mouse * sin(t * 1.7))
			r[B.COLUNA] = qx(4 + 3 * typing)
			_head(r, 7 + 9 * typing)
		"sentar_celular":
			_arm(r, 1, 25, 8, 100, 0, 24)
			_arm(r, -1, 31, 10, 92 + 2 * sin(t * 4.0), 0, 30)
			r[B.COLUNA] = qx(8)
			r[B.MAO_E] = qx(-12)
			r[B.MAO_D] = qx(-10 + 3 * sin(t * 4.0))
			_head(r, 28)
		"sentar_falando", "sentado_reuniao":
			var speech := 1.0 if talking else 0.18
			var gesture := maxf(sin(t * 1.7 + _var * 9.0), 0.0) * speech
			_arm(r, 1, 30 + 12 * gesture, 10, 66 + 24 * gesture, 0, 12)
			_arm(r, -1, 28, 12 + 5 * gesture, 62)
			r[B.COLUNA] = qx(2)
			_head(r, 2 + 2 * sin(t * 2.0 + _var))
		"digitar":
			_type(r)
		"sentado_celular":
			var th := sin(t * 9.0) * maxf(sin(t * 0.7 + _var * 5.0), 0.0)
			_arm(r, 1, 30, 12, 118 + 3 * th, 0, 26)
			_arm(r, -1, 32, 12, 116 - 3 * th, 0, 26)
			r[B.COLUNA] = qx(10)
			look = sin(t * 0.3 + _var) * 0.1
			_head(r, 26)
			prop = "celular"
		"relaxar":
			# encosta, cruza as mãos atrás da cabeça e às vezes estica as pernas
			var k := smoothstep(-0.3, 0.3, sin(t * 0.25 + _var * 4.0))
			_arm_mix(r, 1, [24, 10, 52, 0, 0], [96, 88, 150, 0, 0], k)
			_arm_mix(r, -1, [24, 10, 52, 0, 0], [96, 88, 150, 0, 0], k)
			r[B.COLUNA] = qx(-12 - 4 * k)
			_leg(r, 1, 70, 40 + 20 * (1.0 - k), 10, 6)
			_leg(r, -1, 72, 45 + 20 * (1.0 - k), 10, 6)
			look = sin(t * 0.2 + _var) * 0.4
			_head(r, -10 * k)
		"chorar":
			var sob := sin(t * 7.0) * maxf(sin(t * 0.9), 0.0)
			_arm(r, 1, 70, 5, 148, 0, 36)
			_arm(r, -1, 70, 5, 148, 0, 36)
			r[B.COLUNA] = qx(24)
			r[B.PEITO] = qx(6 + 2.5 * sob)
			_head(r, 30)
		"comer":
			# Os braços encontram o prato após aplicar olhar e postura.
			_head(r, 1.0)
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
	if p in ["sentado_mesa", "sentado", "sentado_reuniao", "sentar_falando", "digitar", "sentar_celular"]:
		root = support_motion.seated(self, r, root)
	if is_seated_pose(p) and p != "sentado_alto":
		_seated_feet(r, root, thigh)
	_breath(r)
	return root


func _typing_weight() -> float:
	var phase := fposmod(t + _var * 8.0, 8.0)
	return smoothstep(0.15, 0.6, phase) * (1.0 - smoothstep(5.2, 6.1, phase))


func _seated_feet(r: Array, root: Vector3, thigh: float, reach := -1.0) -> void:
	# A perna se adapta à altura real da cadeira e à estatura, sem alongar ossos.
	var shin := float(j.get("knee", 0.5)) - float(j.get("ankle", 0.07))
	var dy := float(j.get("ankle", 0.07)) - float(j.get("hip", 0.9)) - root.y
	var dz := (thigh * 0.9 if reach < 0.0 else reach) - root.z
	var d := clampf(sqrt(dy * dy + dz * dz), 0.08, thigh + shin - 0.002)
	var hip_angle := atan2(dz, -dy) + acos(clampf((thigh * thigh + d * d - shin * shin) / (2.0 * thigh * d), -1.0, 1.0))
	var knee_angle := PI - acos(clampf((thigh * thigh + shin * shin - d * d) / (2.0 * thigh * shin), -1.0, 1.0))
	for side: int in [1, -1]:
		_leg(r, side, rad_to_deg(hip_angle), rad_to_deg(knee_angle), rad_to_deg(hip_angle - knee_angle), 3.0)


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


## Ações de combate (disparo, recarga, golpes, arremesso, reação ao tiro). Devolve true se tratou.
func _action_layer(r: Array) -> bool:
	var u := clampf(action_t / maxf(action_len, 0.01), 0.0, 1.0)
	var k := sin(u * PI)
	match action:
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


## O alvo é a posição do puxador já transformada pelo giro da porta ou curso da gaveta.
## Resolve cotovelo e punho em espaço local, sem esticar o braço de pessoas mais baixas.
func _reach_handle(r: Array, root: Vector3, side: int, at: Vector3, weight: float, hand: Variant = null, to_head := 0.0) -> void:
	if weight <= 0.0:
		return
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	var shoulder := _rest_root + root
	var parent: Quaternion = r[B.RAIZ]
	for bone: int in [B.COLUNA, B.PEITO, arm - 1, arm]:
		shoulder += parent * sk.get_bone_rest(bone).origin
		if bone != arm:
			parent *= r[bone]
	var upper := sk.get_bone_rest(arm + 1).origin
	var lower := sk.get_bone_rest(arm + 2).origin
	var a := upper.length()
	var b := lower.length() + (H * 0.052 if hand == null else 0.0)
	var axis := shoulder.direction_to(at)
	if axis.is_zero_approx():
		return
	var d := clampf(shoulder.distance_to(at), absf(a - b) + 0.01, a + b - 0.001)
	var along := (a * a - b * b + d * d) / (2.0 * d)
	# O cotovelo fica à frente da pessoa quando a mão sobe junto ao
	# rosto. O polo de um puxador levaria o antebraço para trás da cabeça.
	var pole := Vector3(side * 0.58, -1, lerpf(-0.55, 1.55, to_head)).slide(axis).normalized()
	var elbow := axis * along + pole * sqrt(maxf(0, a * a - along * along))
	var rot := Quaternion(upper.normalized(), parent.inverse() * elbow.normalized())
	var fore := Quaternion(lower.normalized(), (parent * rot).inverse() * (axis * d - elbow).normalized())
	r[arm] = (r[arm] as Quaternion).slerp(rot, weight)
	r[arm + 1] = (r[arm + 1] as Quaternion).slerp(fore, weight)
	if hand is Quaternion:
		# 'at' já é a posição do pulso. Compensa a rotação do braço para a
		# palma continuar paralela às teclas, mesmo quando a coluna se inclina.
		var wrist: Quaternion = (parent * rot * fore).inverse() * hand
		r[arm + 2] = (r[arm + 2] as Quaternion).slerp(wrist, weight)


func _use_object(r: Array, p: String) -> Vector3:
	_stand(r)
	var root := Vector3.ZERO
	var reach := smoothstep(0.0, 0.36, pose_t)
	var scan := sin(pose_t * 3.4)
	match p:
		"pull_drawer", "open_door":
			var low := false
			for point: Vector3 in hand_contacts.values():
				low = low or point.y < 0.75
			var pull := smoothstep(0.32, 1.08, pose_t)
			var lean := (14.0 if p == "pull_drawer" else 8.0) + (20.0 if low else 0.0)
			r[B.COLUNA] *= qx(lean - 6.0 * pull)
			r[B.PEITO] *= qy(scan * 4.0)
			_arm(r, -1, 45 - 26 * pull, 12, 29 + 45 * pull, 0, 12)
			_arm(r, 1, 8 + 18 * pull, 14, 33 + 21 * pull)
			root.z = -(0.13 if p == "pull_drawer" else 0.08) * pull
			if low:
				root.y = -0.16
				for side: int in [-1, 1]:
					_leg_ik(r, side, root, Vector3(side * 0.1, j.get("ankle", 0.08), 0.0))
			_head(r, 13 + scan * 3)
		"write_board":
			prop = "marker"
			var line := sin(pose_t * 7.3)
			r[B.PEITO] *= qy(scan * 7.0)
			_arm(r, -1, 71 + 8 * line, 9, 36 + 5 * line, 0, 14 + 16 * scan)
			r[B.MAO_D] = qz(14 * sin(pose_t * 12.0))
			_head(r, -5 + line * 2)
		"pool_shot":
			prop = "cue"
			var hit := smoothstep(0.64, 0.85, pose_t) - 0.65 * smoothstep(1.1, 1.65, pose_t)
			var aim := 1.0 - smoothstep(1.7, 2.45, pose_t)
			r[B.COLUNA] *= qx(34 * aim) * qy(-13 * aim)
			r[B.PEITO] *= qx(14 * aim)
			_arm(r, 1, 75 + 29 * aim, 8, 13, 0, 13)
			_arm(r, -1, 14 + 28 * hit, 12, 78 - 32 * hit)
			_head(r, -27 * aim)
		"read_book":
			prop = "book"
			var turn := pow(maxf(0.0, sin(2.5 * pose_t)), 6.0)
			_arm(r, 1, 21 + 6 * turn, 8, 76 + 13 * turn, 0, 14 + 23 * turn)
			_arm(r, -1, 22, 8, 76, 0, 13)
			_head(r, 27 + scan)
			r[B.CABECA] *= qy(4 * scan)
		"remote":
			prop = "remote"
			var press := reach * (1.0 - smoothstep(1.0, 1.7, pose_t))
			_arm(r, -1, 19 + 42 * press, 7, 64 - 32 * press, 0, 9)
			r[B.MAO_D] *= qx(8 * sin(pose_t * 9.0) * press)
			_head(r, -7.0)
		"inspect":
			_arm(r, -1, 34, 11, 129, 0, 35)
			_arm(r, 1, 19, 9, 89, 0, 49)
			r[B.CABECA] *= qy(scan * 9)
			_head(r, -4 + 6 * sin(pose_t * 1.5))
		"tend_plant":
			r[B.COLUNA] *= qx(14 + scan * 3.0)
			_arm(r, -1, 47 + scan * 12, 19, 42, 0, 10)
			_arm(r, 1, 36 - scan * 8, 9, 51 + scan * 8)
			_head(r, 15.0)
		"brew":
			var lift := smoothstep(1.75, 2.35, pose_t)
			var sip := smoothstep(2.38, 3.04, pose_t) * (1.0 - smoothstep(3.61, 4.12, pose_t))
			_arm(r, 1, 19, 12, 24)
			_arm_mix(r, -1, [46, 6, 34, 0, 19], [25, 10, 92, 0, 18], lift)
			if sip > 0:
				_arm_mix(r, -1, [25, 10, 92, 0, 18], [58, 10, 146, 0, 30], sip)
			if pose_t >= 1.8:
				prop = "caneca"
			r[B.COLUNA] *= qx(8 * (1 - lift))
			_head(r, 14 * (1 - lift) - 5 * sip)
		"wash_hands":
			r[B.COLUNA] *= qx(10)
			for side: int in [-1, 1]:
				var rub := side * sin(pose_t * 11.0)
				_arm(r, side, 38 + 4 * rub, 4, 52 - 3 * rub, 0, 25)
				r[B.MAO_E if side == 1 else B.MAO_D] = qz(rub * 16)
			_head(r, 25)
	return root
