class_name Athlete
extends Node3D
## Um atleta em cena: corpo, uniforme e animação.
##
## A pose de cada quadro sai de uma destas fontes, com passagem suave entre elas:
##  * play("clipe")  movimento capturado (Clips), com velocidade, trecho e espelho;
##  * rig = {...}    marionete: quadril, tronco, mãos e pés colocados em metros (para remo,
##                   bicicleta, barra, natação...), direto ou por quadros-chave com play_keys().
## Depois entram os ajustes por cima (layers) e o encaixe de mãos e pés em alvos (ik).
## Pés em y = 0, frente +Z, esquerda +X.

const Bn = preload("res://scripts/athlete/bones.gd")
const HandPose := preload("res://scripts/athlete/hand_pose.gd")
const UPPER := [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
const ARMS := [5, 6, 7, 8, 9, 10, 11, 12]
## Movimentos de espera: o original vem com as pernas muito abertas e os braços arqueados.
## Valor: quanto os braços descem para o lado do corpo (0 deixa o gesto do movimento).
const STAND := {"parado": 1.0, "falando": 0.0}

signal clip_finished(name: String)

var spec: Dictionary = {}
var _fitness: Dictionary = {}
var kit: Dictionary = {}
var body: Dictionary = {}
var sk: Skeleton3D
var info: Dictionary = {}          # nome, país, atributos (Person)
var hip_h := 0.95                  # altura do quadril em pé (m)
var gp: Array = []                 # posição de repouso de cada osso

var pose := Pose.new()
var _tmp := Pose.new()
var inertia := Inertia.new()       # troca de movimento sem emenda
var flinch := Flinch.new()         # reação a pancadas
var manner := Manner.new()         # jeito próprio e cansaço no corpo
const Presentation := preload("res://scripts/anim/presentation.gd")
var _portrait_pose := false
var _presentation: Presentation
var condicao := Condicao.new()     # lesão que poupa uma parte e peso do momento
var rag: Ragdoll = null            # corpo caindo com física
var _rag_v := Vector3.ZERO
var _fall_q: Array[Quaternion] = []
var _rag_yaw := 0.0
var _push := Vector3.ZERO          # último empurrão (mundo), para a queda sair do lado certo
var _push_t := 9.0
var _balance_hand := Vector2.ZERO
var _push_height := 0.0
var _raiz := Transform3D.IDENTITY  # onde o atleta estava no quadro anterior
var _raiz_ok := false
var _rebase_pending := false       # troca deliberada do referencial, inclusive se for pequena
var _rise := {}                    # levantada em curso
var _snap_len := -1.0              # troca pedida, a fazer no próximo quadro (0 = corte seco, -1 = nenhuma)

var clip := "parado"
var clip_t := 0.0
var speed := 1.0
var clip_end := -1.0
var clip_loop := true
var mirror := false
var root_motion := false           # aplica o deslocamento horizontal do clipe no quadril
var paused := false
var _done := false

var mode := 0                      # 0 clipe, 1 marionete, 2 quadros-chave, 3 busca de movimento (drive), 4 queda com física (tumble), 5 gesto gravado (mostra)
var acervo: Steps = null           # acervo próprio da busca (quem dribla, quem marca); vazio = o de todos
var bola := Vector3.INF            # centro da bola que o movimento gravado leva, no espaço do atleta (INF = nenhuma)
var bola_maos := Vector2.ZERO      # quanto cada mão a toca
var bola_mao := 0.0                # mão pedida para o drible: 1 direita, -1 esquerda, 0 tanto faz
var bola_r := 0.12
var baixo := 0.0                    # quanto o acervo próprio deve procurar o corpo agachado (0 a 1)
var _bola_era := Vector3.INF
var _bola_v := Vector3.ZERO
var _bola_d := Vector3.ZERO        # o que falta para a bola chegar ao trecho novo, depois de uma troca
var _bola_dv := Vector3.ZERO
var _bola_solta := false
var _lance := ""                   # gesto mostrado agora
var _lance_t := 0.0
var _lance_m := false
var _lance_v := 1.0
var _lance_no_ar := false
var _acervo_era: Steps = null
var bola_mundo := Vector3.INF      # quem joga manda a bola para um ponto (a cravada no aro); as mãos vão junto
var _sobre: Lance = null           # gesto gravado só do tronco, por cima da corrida
var _sobre_w := 0.0
var _sobre_n := ""
var _sobre_t := 0.0
var _sobre_m := false
var rig: Dictionary = {}
var _keys: Array = []
var key_t := 0.0
var key_speed := 1.0
var keys_loop := false

var layers: Dictionary = {}        # osso -> Vector3 (graus) somado ao giro local
var hip_offset := Vector3.ZERO     # metros, somado ao quadril
var hip_turn := Quaternion.IDENTITY
var _floor_motion := false
var ik: Dictionary = {}            # "mao_e","mao_d","pe_e","pe_d" -> {pos, w, polo, dedos, palma} em espaço do atleta
var portrait_look: Variant = null
var _glance: Athlete
var _glance_left := 0.0
var look: Variant = null           # Vector3 no mundo para onde a cabeça olha
var _look_p := Vector3.ZERO        # ponto olhado, acompanhado com atraso (o olhar não salta)
var _look_w := 0.0
var _look_angle := Vector2.ZERO    # giro e abaixamento do queixo, em relação ao peito
var _look_speed := Vector2.ZERO
var _look_l := 0.0
var overlay := ""                  # clipe do tronco por cima do movimento das pernas
var overlay_t := 0.0
var overlay_speed := 1.0
var overlay_w := 0.0
var overlay_target := 0.0
var overlay_mirror := false
var _grip := [-1.0, -1.0]
var _fist := [0.0, 0.0]
var _point := Vector2.ZERO
var _spread := Vector2.ZERO      # -1 em descanso, +1 aberta para a bola
var _showing := false
var grip := [0.3, 0.3]             # dedos: 0 abertos, 1 fechados (esquerda, direita)
## Busca de movimento (Steps): o que o jogo pede e o trecho gravado que está tocando.
var _dv := Vector2.ZERO            # velocidade agora (m/s, espaço do atleta: x esquerda, y frente)
var _dw := Vector2.ZERO            # velocidade pedida
var _dturn := 0.0                  # giro da frente em 1/3 s (rad)
var _sf := 0.0                     # quadro do acervo
var _sm := false                   # espelhado
var _s_wait := 0.0                 # tempo até a próxima busca
var _straight := false
var _straight_t := 0.0
var _s_rate := 1.0
var _s_twist := 0.0                # pernas giradas em relação ao tronco para acertar a direção (rad)
var _s_last := Vector2.ZERO        # pedido na última busca
var guard: Dictionary = {}         # postura de braços da espera, misturada por cima de quem anda devagar
var guard_w := 0.0
var _guard_now := 0.0
var crouch := 0.0                  # quadril mais baixo na marcação (m)
var _brace := 0.0                 # flexão usada ao entrar e sair de uma corrida lateral
var _drop := 0.0                   # quadril que cede para o pé de apoio alcançar o chão (m)
var stride_k := 1.0                # passada alongada da corrida (1 = como foi gravada)
var cloth: Dictionary = {}         # física das roupas soltas (Cloth)
# reações por cima do movimento (emote, fidget, celebrate)
var _flex_on := Gfx.at(Gfx.ALTA) and DisplayServer.get_name() != "headless"
var _mass_samples := 0
var _mass_top := Vector3.ZERO
var _mass_base := Vector3.ZERO
var _upper_speed := Vector3.ZERO
var _lower_speed := Vector3.ZERO
var _mass_offset := Vector4.ZERO
var _mass_velocity := Vector4.ZERO
var _mass_sent := Vector4.ZERO
var acabamento := Acabamento.new()
var _alvo := [Vector3.ZERO, Vector3.ZERO]        # alvo da mão no quadro anterior, a velocidade dele e o que falta alcançar
var _alvo_v := [Vector3.ZERO, Vector3.ZERO]
var _alvo_d := [Vector3.ZERO, Vector3.ZERO]
var _alvo_dv := [Vector3.ZERO, Vector3.ZERO]
var _alvo_pulo := [0, 0]
var _cor := [Vector3.ZERO, Vector3.ZERO]          # acerto da palma da captura até a bola, a velocidade dele e o quanto a palma já a encara
var _cor_v := [Vector3.ZERO, Vector3.ZERO]
var _cor_w := [0.0, 0.0]
var _tomba := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _limb_y := Vector4.ZERO           # altura das coxas e das panturrilhas, para o balanço do músculo no impacto
var _limb_v := Vector4.ZERO
var _limb_off := Vector4.ZERO
var _limb_off_v := Vector4.ZERO
var _limb_sent := Vector4.ZERO
var _flex: Array = []              # ângulos, esforço e velocidade das articulações
var hair: HairSim = null           # movimento das mechas e dos cachos

var emo := ""
var emo_t := 0.0
var emo_w := 0.0
var emo_k := 1.0
var arfar := 0.0                   # 0 a 1: respiração pesada depois do esforço; passa sozinha
var leve: Dictionary = {}          # reação só de cabeça, por cima do gesto técnico (Reage.leve)
var festa := false                 # já reage ao resultado final (celebrate), não a uma tentativa nem à espera
var expr: Dictionary = {}          # rosto pedido: sorriso, boca, testa, olhos (AthleteBody.face)
var held := [false, false]         # mão ocupada (hold): a reação não mexe nesse braço
var _emo_next := ""
var _emo_seq: Array = []
var _emo_i := -1
var _emo_left := 0.0
var _emo_loop := false
var _emo_lift := 0.0
var _emo_path := {}
var _emo_grip := [-1.0, -1.0]
var _tronco := Vector2.ZERO            # giro e inclinação do peito atrás do olhar (rad)
var _tronco_v := Vector2.ZERO
var emo_forma: Array[String] = ["", ""]      # formato da mão no gesto (Maos.FORMAS) e a força dele
var emo_forca := [0.0, 0.0]
var maos := Maos.new()
var _pant_t := 0.0
var face := FaceRig.new()          # olhos, piscadas e expressões
var _face_on := true               # a primeira pose do rosto vale já no primeiro quadro
var _face_owed := 0.0
## Sorteio só do que se vê, separado do sorteio das provas: mexer na animação não muda resultado.
static var rv := RandomNumberGenerator.new()
var _face_n := 0
var _fase := 0.0          # atraso do primeiro passo, para os atletas não calcularem a pose todos no mesmo quadro
## Quanto o corpo trabalha agora e o que já cansou (0 a 1). `strain` é o que a prova pede além do que se vê (levantar
## peso parado, segurar a imobilização). `suor` vai para o material da pele.
var esforco := 0.0
var strain := 0.0
var cansaco := 0.0
var suor := 0.0
var sand := 0.0
var _suor_was := 0.0
var _flush_was := 0.0
## Pé travado no chão durante o apoio dos ciclos de andar e correr (não patina).
const LOCO := {"andar": true, "trote": true, "corrida_leve": true, "corrida": true, "sprint": true, "drible": true}
## Movimentos em pé no chão em que o pé de apoio também fica onde pisou quando o corpo é levado devagar (guarda,
## espera, golpes). Os outros (skate, cavalo, água, aparelhos) ficam como foram gravados.
const PLANT := {"guarda": true, "parado": true, "falando": true, "espada_parado": true, "espada_ataque": true, "agachado": true,
	"jab": true, "cruzado": true, "direto_d": true, "jab_e": true, "gancho_e": true, "cruzado_d": true, "uper_e": true,
	"golpe_corpo": true, "golpe_rosto": true, "defesa": true, "pegar": true}
var foot_lock := true
var breathe := true                # respiração sutil por cima da marionete (pose parada não vira estátua)
var _br_t := 0.0
var dip := Vector3.ZERO            # metros somados ao quadril por quem anima (aterrissagem, frenagem); não mexa de fora
var _adt := 0.0
var _carry_p := Vector3.ZERO
var _reach := Vector2.ZERO
var _reach_pose: Array = [[], []]
var _knee := Vector2.ZERO
var _knee_speed := Vector2.ZERO
var _knee_dt := Vector2.ZERO
var _heel_roll := Vector2.ZERO    # extensão pelo antepé, sem arrastar os dedos do lugar
var _lk_on := [false, false]       # pé travado agora
var _acerta := -1                  # pé que está dando um passinho para acertar a base de quem parou
var _acerta_t := 0.0
var _lk := [Vector3.ZERO, Vector3.ZERO]        # ponto travado no mundo
var _lk_off := [Vector3.ZERO, Vector3.ZERO]    # desvio aplicado ao pé (espaço do atleta)
var _lk_prev := [Vector3.ZERO, Vector3.ZERO]   # posição natural do pé no quadro anterior (espaço do atleta)
var _lk_vel := [Vector3.ZERO, Vector3.ZERO]    # velocidade desse desvio
var _lk_sv := [Vector3.ZERO, Vector3.ZERO]     # embalo com que o pé chegou ao chão (mundo)
var _lk_dr := [Vector3.ZERO, Vector3.ZERO]     # onde a planta foi desenhada (mundo)
var _lk_rt := [1.0, 1.0]           # tempo desde que o pé soltou
var _fl := 0.0                     # quanto o ciclo deixa o pé acima do chão (m)
var _fl_w := 0.0
var _sink := 0.0
var _nv := Vector3.ZERO            # velocidade do atleta no mundo (medida)
var _gpos_prev := Vector3.ZERO


## O estúdio de entrevista não consome os sorteios da próxima prova,
## nem desloca o revezamento de quadros dos atletas que já estão em cena.
func _init(portrait_seed := -1) -> void:
	if portrait_seed >= 0:
		_br_t = float(portrait_seed % 1000) * 0.01
	else:
		_face_n = rv.randi() % 3
		_fase = float(rv.randi() % 6) / 6.0
		_br_t = rv.randf() * 10.0


## Monta o atleta já com malha (rápido se `built` veio de AthleteBody.build em outra thread).
static func create(p_spec: Dictionary, p_kit: Dictionary, built: Dictionary = {}, portrait_seed := -1) -> Athlete:
	AthleteBody.warm_up()
	Clips.load_all()
	var a := Athlete.new(portrait_seed)
	a.spec = p_spec
	if built.is_empty():
		built = AthleteBody.build(p_spec)
	a.body = AthleteBody.assemble(built, p_spec)
	a.sk = a.body["skeleton"]
	a.add_child(a.sk)
	a.gp = a.body["bones"]
	a.hip_h = (a.gp[0] as Vector3).y
	a.dress(p_kit)
	Cloth.dress(a, a.body["pieces"])
	HairSim.dress(a, a.body["balanco"], a.body["fios"])
	a.face = FaceRig.new(portrait_seed if portrait_seed >= 0 else rv.randi())
	Clips.sample("parado", 0.0 if portrait_seed >= 0 else rv.randf() * 2.0, a.pose)
	a.clip_t = 0.0 if portrait_seed >= 0 else rv.randf() * 2.0
	a._apply()
	return a


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if not cloth.is_empty():
			Cloth.release(self)
		if hair != null:
			HairSim._drop(self)


func dress(k: Dictionary) -> void:
	kit = k
	AthleteBody.dress(body, k)
	# Trocar o traje da piscina por um seco também retira o piso de umidade.
	for material: ShaderMaterial in body.get("kits", []):
		material.set_shader_parameter("wet", float(k.get("wet", 0.0)))
	set_wetness(float(body.get("cloth_water", 0.0)))


## Água externa na pele, cabelo e uniforme. O suor continua localizado.
func set_wetness(amount: float) -> void:
	Cloth.set_wetness(self, amount)
	var wet := maxf(float(kit.get("wet", 0.0)), float(body.get("cloth_water", 0.0)))
	for part: String in ["skin", "fur", "fios", "shoe"]:
		var mat: ShaderMaterial = body.get(part)
		if mat != null:
			mat.set_shader_parameter("wet", wet)


## O contato com a areia deixa grãos na pele, nas roupas e no calçado.
## O esporte controla a remoção por lavagem e movimento.
func set_sand(amount: float) -> void:
	var value := clampf(amount, 0.0, 1.0) if is_finite(amount) else 0.0
	if is_equal_approx(sand, value):
		return
	sand = value
	for part: String in ["skin", "shoe"]:
		var mat: ShaderMaterial = body.get(part)
		if mat != null:
			mat.set_shader_parameter("sand_amount", sand)
	for mat: ShaderMaterial in body.get("kits", []):
		mat.set_shader_parameter("sand_amount", sand)


## Calculado uma vez a partir do corpo já personalizado. Também funciona
## nos suplentes sem malha e nos atletas simplificados das simulações.
func fitness() -> Dictionary:
	if _fitness.is_empty():
		_fitness = Person.Physique.fitness(spec)
	return _fitness


func height() -> float:
	return float(spec.get("altura", 1.75))


# ------------------------------------------------------------------ comandos

func _snap(blend: float) -> void:
	_snap_len = maxf(blend, 0.0)
	if mode == 4 and blend > 0.0:
		_snap_len = maxf(blend, 0.4)        # sair do chão nunca é de estalo


## Pose de prova do uniforme. Mesma fase a cada montagem, sem gestos que
## escondam o rosto ou o número ao comparar duas versões no editor.
func showcase() -> void:
	emote_stop()
	emo = ""
	emo_w = 0.0
	face.mood = "sereno"
	face.mood_k = 0.3
	play("parado", {"blend": 0.0})
	_showing = true
	advance(0.0)


## Retrato montado no mesmo esqueleto da disputa. A mudança de pose
## mantém a fase respiratória, sem começar de novo a captura de espera.
func present(index: int, event: Dictionary) -> void:
	if not _portrait_pose or _showing:
		play("parado", {"blend": 0.22})
		_portrait_pose = true
	emote(Presentation.photo(index, info, event))
	face.mood = "feliz" if index in [4, 5] else ("sereno" if index in [1, 2, 6] else "concentrado")
	face.mood_k = 0.44 if index in [4, 5] else 0.58
	expr = {"sorriso": 0.36, "boca": 0.10} if index in [4, 5] else {}
	if index in [1, 2, 4, 5]:
		expr["abertura"] = 0.21
		expr["testa"] = 0.075


## Toca um movimento capturado. o: {speed, blend, from, to, loop, mirror, root}
func play(c: String, o: Dictionary = {}) -> void:
	if not Clips.has(c):
		push_error("movimento inexistente: " + c)
		return
	_rise = {}
	_showing = false
	_portrait_pose = false
	if c == "comemorar_pulo":
		face.feel("euforia", 1.0, 3.5)
	if c == "queda" and is_inside_tree() and not o.has("filmada"):
		# quem cai cai com o peso do próprio corpo, para o lado em que foi empurrado
		clip = c
		clip_loop = false
		clip_t = 0.0
		tumble(_push if _push_t < 0.35 else _nv * 0.5 - global_basis.z * 0.8, float(o.get("awake", 1.0)))
		return
	_snap(float(o.get("blend", 0.2)))
	mode = 0
	clip = c
	clip_loop = bool(o.get("loop", Clips.meta[c]["laco"]))
	speed = float(o.get("speed", 1.0))
	clip_t = float(o.get("from", 0.0))
	clip_end = float(o.get("to", Clips.length(c)))
	mirror = bool(o.get("mirror", false))
	root_motion = bool(o.get("root", false))
	stride_k = 1.0
	_done = false


## Troca o ciclo de pernas sem perder a fase (andar, trotar, correr).
func locomote(c: String, spd: float) -> void:
	if mode != 0 or clip != c:
		var ph := 0.0
		if mode == 0 and clip_loop and Clips.stride(clip) > 0.5 and Clips.stride(c) > 0.5:
			ph = fposmod(clip_t / Clips.length(clip), 1.0)
			if Manner.LEFT_SWING.has(c) and Manner.LEFT_SWING.has(clip):
				# As tomadas não começam no mesmo pé. Alinha a perna
				# livre antes de transferir o embalo para o ciclo seguinte.
				ph = fposmod(ph + float(Manner.LEFT_SWING[c]) - float(Manner.LEFT_SWING[clip]) + (0.5 if mirror else 0.0), 1.0)
		play(c, {"blend": 0.22, "from": ph * Clips.length(c)})
	speed = spd


## Uma pequena faixa de transição conserva o pé de apoio. Sem
## histerese, oscilar em torno de 2,2 ou 5 m/s reiniciava a mistura.
static func gait(v: float, previous: String) -> String:
	if v < (0.20 if previous in ["andar","corrida_leve","corrida"] else 0.29):
		return "parado"
	if v < (2.02 if previous in ["corrida_leve","corrida"] else 2.32):
		return "andar"
	if v < (4.74 if previous == "corrida" else 5.14):
		return "corrida_leve"
	return "corrida"


## Escolhe andar, trote ou corrida pela velocidade (m/s) e acerta a passada para o pé não patinar.
func run_at(v: float) -> void:
	var c := gait(v,clip if mode == 0 else "")
	if c == "parado":
		if clip != "parado" or mode != 0:
			play("parado", {"blend": 0.25})
		speed = 1.0
		return
	var per := Clips.stride(c) * hip_h
	var ratio := v / per * Clips.length(c)
	if c == "andar":
		locomote(c, clampf(ratio, 0.4, 2.6))
		return
	# correr mais rápido é principalmente passada mais longa: o ritmo das pernas sobe pouco (como num velocista
	# de verdade, de uns 3 para uns 4,7 passos por segundo) e o resto vem da abertura das coxas
	var cad := minf(ratio, 1.15 + 0.57 * smoothstep(4.0, 10.5, v) if c == "corrida" else 1.0 + 0.25 * smoothstep(2.6, 5.0, v))
	# Frequência e largura de passo se compensam sem alterar a velocidade.
	cad *= manner.cadence
	var k := clampf(ratio / cad, 1.0, 1.55)
	locomote(c, clampf(ratio / k, 0.4, 2.6))
	stride_k = k


## Corre, freia, vira e anda de lado com movimento gravado de verdade (Steps). v: velocidade agora; want: velocidade
## que se quer (m/s, no mundo); turn: velocidade de giro do corpo (rad/s). A posição e o giro continuam sendo de quem
## chama: o corpo só mostra o esforço que leva até lá.
func drive(v: Vector3, want: Vector3, turn := 0.0) -> void:
	var b := global_basis.inverse() if is_inside_tree() else basis.inverse()
	var a := b * v
	var w := b * want
	_dv = Vector2(a.x, a.z)
	_dw = Vector2(w.x, w.z)
	_dturn = clampf(turn * 0.33, -2.2, 2.2)
	if mode != 3 or acervo != _acervo_era:
		_acervo_era = acervo
		manner._tracking = false
		_straight = false
		_snap(0.24)
		mode = 3
		_s_wait = 0.0
		_sf = -1.0
		_s_twist = 0.0
		_guard_now = guard_w


## Onde o corpo estará daqui a t segundos, em alturas de quadril, se a velocidade for da atual para a pedida.
func _ahead(t: float, top: float) -> Vector2:
	var k := 0.22
	var p := _dw * t + (_dv - _dw) * k * (1.0 - exp(-t / k))
	# quem vira leva a frente junto: o caminho faz a curva
	p = p / hip_h
	return p.limit_length(top * t)


## Em linha reta, a captura cíclica conserva a passada completa. A busca
## continua responsável pelo primeiro passo, pelas curvas e pela freada.
func _straight_run(sp: float, dt: float) -> bool:
	if _acervo_era != null:
		return false
	var direct := _dv.y > (3.68 if _straight else 4.35) and _dw.y > 2.75
	direct = direct and absf(_dv.x) < _dv.y * (0.29 if _straight else 0.16) and absf(_dturn) < (0.46 if _straight else 0.25)
	if not direct:
		if _straight:
			_straight = false
			_sf = -1.0
			_snap(0.22)
		return false
	var duration := Clips.length("corrida")
	if not _straight:
		# Escolhe a fase compatível com as duas pernas antes da troca.
		var score := INF
		for i in 12:
			var t := duration * i / 12.0
			Clips.sample("corrida", t, _tmp)
			var diff := 0.0
			for j in [Bn.COXA_E, Bn.COXA_D, Bn.CANELA_E, Bn.CANELA_D]:
				diff += 1.0 - absf(_tmp.q[j].dot(pose.q[j]))
			if diff < score:
				score = diff
				_straight_t = t
		_straight = true
		_sf = -1.0
		_snap(0.20)
	var ratio := sp * duration / (Clips.stride("corrida") * hip_h)
	var cadence := (1.15 + 0.57 * smoothstep(4.0, 10.5, sp)) * manner.cadence
	stride_k = clampf(ratio / cadence, 1.0, 1.55)
	_straight_t = fposmod(_straight_t + dt * ratio / stride_k, duration)
	Clips.sample("corrida", _straight_t, pose)
	pose.hip = Vector3(0, pose.hip.y, 0)
	if stride_k > 1.001:
		_stretch(stride_k)
	manner.sprint(self, sp, _straight_t, false)
	_guard_now = move_toward(_guard_now, 0.0, dt * 4.0)
	return true


func _step_drive(dt: float) -> void:
	var S := _acervo_era if _acervo_era != null else Steps.de("passos")
	var sp := _dv.length()
	if _straight_run(sp, dt):
		return
	var n := S.count
	_s_wait -= dt
	if _sf >= 0.0:
		_sf += dt * S.FPS * _s_rate
	var need := _sf < 0.0 or S.left(_sf) < 2.0
	if need or _s_wait <= 0.0 or ((_dw - _s_last).length() > 1.4 and _s_wait < 0.10):
		_s_wait = 0.14 + 0.05 * rv.randf()
		_s_last = _dw
		var cur := -1 if _sf < 0.0 else int(_sf) + (n if _sm else 0)
		var got: int
		if S.bola > 0 and cur < 0 and bola != Vector3.INF:
			# acabou de receber: começa por um trecho em que a bola está onde ela já está
			var bp := Vector3(bola.x, bola.y - bola_r, bola.z) / hip_h
			got = S.search(_ahead(0.1667, 6.4), _ahead(0.3333, 6.4), _ahead(0.5, 6.4), _dturn, cur, 0.0001, bp, _bola_v / hip_h, bola_mao, baixo)
		else:
			got = S.search(_ahead(0.1667, 6.4), _ahead(0.3333, 6.4), _ahead(0.5, 6.4), _dturn, cur, 0.0001 if need else 0.82, null, Vector3.ZERO, bola_mao, baixo)
		if got < 0:
			got = 0
		if cur < 0 or got != cur and (absi(got - cur) > 5 or need):
			if _sf >= 0.0:
				_snap(0.26)
			_sf = float(got % n)
			_sm = got >= n
			_bola_solta = true
	var st: Vector4 = S.stat[int(_sf) + (n if _sm else 0)]
	var cv := Vector2(st.x, st.y) * hip_h
	var cs := cv.length()
	# o trecho toca um pouco mais depressa ou devagar para bater com a velocidade; o que faltar vira passada maior
	var ratio := clampf(sp / cs, 0.3, 2.2) if cs > 0.5 and sp > 0.3 else 1.0
	_s_rate = lerpf(_s_rate, clampf(ratio, 0.8, 1.28), 1.0 - exp(-dt * 12.0))
	S.sample(_sf, pose, _sm)
	var k := ratio / _s_rate
	stride_k = lerpf(stride_k, clampf(k, 0.8, 1.5) if _dv.y > 1.5 and absf(_dv.x) < _dv.y else 1.0, 1.0 - exp(-dt * 10.0))
	if absf(stride_k - 1.0) > 0.02:
		_stretch(stride_k)
	# direção: as pernas giram o que falta e o tronco desfaz o giro
	var tw := 0.0
	if cs > 0.6 and sp > 0.6:
		tw = clampf(wrapf(atan2(_dv.x, _dv.y) - atan2(cv.x, cv.y), -PI, PI), -0.8, 0.8)
	_s_twist = lerpf(_s_twist, tw, 1.0 - exp(-dt * 9.0))
	if absf(_s_twist) > 0.01:
		pose.q[0] = Quaternion(Vector3.UP, _s_twist) * pose.q[0]
		pose.hip = Quaternion(Vector3.UP, _s_twist) * pose.hip
		pose.q[1] = Quaternion(Vector3.UP, -_s_twist * 0.5) * pose.q[1]
		pose.q[2] = Quaternion(Vector3.UP, -_s_twist * 0.5) * pose.q[2]
	# A guarda e o gesto técnico ainda prevalecem sobre os braços livres.
	if _acervo_era == null:
		manner.field_stride(self, dt)
	_guard_now = move_toward(_guard_now, guard_w if not guard.is_empty() else 0.0, dt * 4.0)
	if _guard_now > 0.02:
		solve_rig(guard, _tmp)
		pose.blend_bones(_tmp, _guard_now, ARMS)
	if S.bola > 0:
		var b := S.bola_em(_sf, _sm) * hip_h + Vector3(0, bola_r, 0)
		_leva_bola(Vector3(b.x, b.y, b.z), S.maos_em(_sf, _sm), dt)


## Mostra o gesto gravado L no instante em que ele está. Quem leva o corpo pelo mundo é o Mover.
func mostra(L: Lance) -> void:
	if mode != 5 or _lance != L.nome or L.idade < 0.03 and L.t < _lance_t:
		_snap(0.20)
		_bola_solta = true
	mode = 5
	_lance = L.nome
	_lance_v = L.ritmo if L.t < L.marco else L.ritmo2
	_lance_t = L.t
	_lance_m = L.mirror
	_lance_no_ar = L.altura(L.t) > 0.02


## Espera gravada (bola segura nas mãos): o trecho vai e volta sem emenda.
func espera(n: String, dt: float) -> void:
	Lance.load_all()
	if mode != 5 or _lance != n:
		_snap(0.26)
		_bola_solta = true
		_lance_t = 0.0
		_br_t = 0.0
	mode = 5
	_lance = n
	_lance_m = false
	_lance_no_ar = false
	_br_t += dt
	var d := Lance.duracao(n) - 0.1
	var era := _lance_t
	_lance_t = 0.05 + pingpong(_br_t * 0.8, maxf(d, 0.1))
	_lance_v = (_lance_t - era) / maxf(dt, 0.001)


## Põe os braços e o tronco do gesto L por cima do que as pernas fazem; vazio solta aos poucos.
func sobrepoe(L: Lance) -> void:
	_sobre = L
	if L == null:
		return
	_sobre_n = L.nome
	_sobre_t = L.t
	_sobre_m = L.mirror


func _step_sobre(dt: float) -> void:
	_sobre_w = move_toward(_sobre_w, 1.0 if _sobre != null else 0.0, dt / (0.10 if _sobre != null else 0.22))
	if _sobre_w <= 0.0:
		return
	Lance.sample(_sobre_n, _sobre_t, _tmp, _sobre_m)
	pose.blend_bones(_tmp, smoothstep(0.0, 1.0, _sobre_w), UPPER)
	if _sobre != null:
		var w := _sobre.maos(_sobre_t)
		if w.x + w.y > 0.0:
			var b := Lance.ponto(_sobre_n, _sobre_t, 7, _sobre_m) * hip_h
			_leva_bola(b, w, dt)


## A bola chegou às mãos: o movimento que vem continua de onde ela está.
func pega_bola(p: Vector3, v: Vector3) -> void:
	bola = global_transform.affine_inverse() * p
	_bola_era = bola
	_bola_v = global_basis.inverse() * v
	_bola_solta = true
	bola_maos = Vector2.ZERO


func _step_lance(dt: float) -> void:
	Lance.sample(_lance, _lance_t, pose, _lance_m)
	var w := Vector2(Lance.dado(_lance, _lance_t, 10), Lance.dado(_lance, _lance_t, 11))
	if _lance_m:
		w = Vector2(w.y, w.x)
	if bola_mundo != Vector3.INF:
		bola = global_transform.affine_inverse() * bola_mundo
		_bola_era = bola
		_bola_d = Vector3.ZERO
		bola_maos = w.max(bola_maos)
	elif w.x + w.y > 0.0:
		_leva_bola(Lance.ponto(_lance, _lance_t, 7, _lance_m) * hip_h, w, dt)
	else:
		larga_bola()


## A bola segue o movimento gravado. Numa troca de trecho ela não pula: leva o embalo que tinha e alcança o lugar novo.
func _leva_bola(b: Vector3, w: Vector2, dt: float) -> void:
	if _bola_solta:
		_bola_solta = false
		_bola_d = _bola_era + _bola_v * dt - b if _bola_era != Vector3.INF else Vector3.ZERO
		if _bola_d.length() > 1.6:
			_bola_d = Vector3.ZERO
		_bola_dv = Vector3.ZERO
	if _bola_d != Vector3.ZERO and dt > 0.0:
		var y := 22.0
		var j := _bola_dv + _bola_d * y
		var e := exp(-y * dt)
		_bola_d = (_bola_d + j * dt) * e
		_bola_dv = (_bola_dv - j * y * dt) * e
		if _bola_d.length_squared() < 1e-6:
			_bola_d = Vector3.ZERO
	bola = b + _bola_d
	bola.y = maxf(bola.y, bola_r - (position.y if _lance_no_ar else 0.0))
	bola_maos = w
	if dt > 0.0 and _bola_era != Vector3.INF:
		_bola_v = ((bola - _bola_era) / dt).limit_length(14.0)
	_bola_era = bola


func larga_bola() -> void:
	bola = Vector3.INF
	bola_maos = Vector2.ZERO
	_bola_era = Vector3.INF
	_bola_v = Vector3.ZERO
	_bola_d = Vector3.ZERO


## As mãos encostam na bola que o movimento leva: cada palma vai do lugar em que a captura a pôs até a superfície, mexendo
## o mínimo no braço gravado. O tamanho da bola e o do braço mudam de atleta para atleta; o gesto, não.
func _maos_na_bola(hip: Vector3, q0: Quaternion) -> void:
	var f := fk(hip, q0)
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var solto := bola == Vector3.INF
	for s in 2:
		var c: int = Bn.MAO_E if s == 0 else Bn.MAO_D
		if ik.has("mao_e" if s == 0 else "mao_d"):
			# o jogo já tem outro lugar para essa mão
			_cor_w[s] = 0.0
			_cor[s] = Vector3.ZERO
			_cor_v[s] = Vector3.ZERO
			continue
		var w := 0.0 if solto else bola_maos[s]
		var palma := P[c] + Q[c] * palm_local(s)
		var n := Q[c] * Vector3(-1 if s == 0 else 1, 0, 0)
		var dir := n
		var quer := Vector3.ZERO
		if w > 0.01:
			var d := bola - palma
			# a palma olha para a bola, sem perder a inclinação da captura
			dir = (d.normalized() + n * 0.55).normalized() if d.length() > 0.03 else n
			if dir.dot(n) < -0.2:
				dir = n
			quer = bola - dir * (bola_r + 0.004) - palma
			var l := quer.length()
			if bola_mundo != Vector3.INF:
				quer = quer.limit_length(0.7)
			elif mode == 3:
				# no drible, bola longe da palma é bola que já saiu
				quer *= (1.0 - smoothstep(0.07, 0.17, l))
			else:
				quer = quer.limit_length(0.24)
			quer *= w
		# o acerto entra e sai como mola: quando a bola deixa a mão, o braço segue a captura em vez de correr atrás dela
		if _adt > 0.0:
			var y := 26.0
			var x: Vector3 = (_cor[s] as Vector3) - quer
			var j: Vector3 = (_cor_v[s] as Vector3) + x * y
			var e := exp(-y * _adt)
			_cor[s] = quer + (x + j * _adt) * e
			_cor_v[s] = ((_cor_v[s] as Vector3) - j * y * _adt) * e
			_cor_w[s] = lerpf(float(_cor_w[s]), w, 1.0 - exp(-_adt * 16.0))
			if solto and float(_cor_w[s]) < 0.01:
				_cor_w[s] = 0.0
		var cw := float(_cor_w[s])
		var tomba := Quaternion.IDENTITY
		if cw > 0.02 and n.dot(dir) > -0.9:
			tomba = Quaternion(n, dir)
			var ang := tomba.get_angle()
			if ang > 0.01:
				tomba = Quaternion(tomba.get_axis().normalized(), minf(ang, 0.55) * cw)
			_tomba[s] = (_tomba[s] as Quaternion).slerp(tomba, 1.0 - exp(-_adt * 24.0))
		else:
			_tomba[s] = (_tomba[s] as Quaternion).slerp(Quaternion.IDENTITY, 1.0 - exp(-_adt * 24.0))
		_ajeita_braco(Bn.BRACO_E if s == 0 else Bn.BRACO_D, P[c] + (_cor[s] as Vector3), _tomba[s], Q, P)


## Leva o punho a um ponto perto de onde a captura o pôs: abre ou fecha o cotovelo no eixo que ele já tem, gira o braço
## inteiro até o alvo e conserva o giro do antebraço. A mão guarda a direção que tinha, mais a inclinação pedida.
func _ajeita_braco(a: int, alvo: Vector3, tomba: Quaternion, Q: Array[Quaternion], P: PackedVector3Array) -> void:
	var b := a + 1
	var c := a + 2
	var S := P[a]
	var up := P[b] - S
	var lo := P[c] - P[b]
	var l1 := up.length()
	var l2 := lo.length()
	var to := alvo - S
	var full := (l1 + l2) * 0.9995
	var dist := to.length()
	if dist < 0.05:
		return
	var soft := full * 0.03
	var antes := (P[c] - S).length()
	if dist > full - soft and dist > antes:
		dist = maxf(antes, full - soft * exp(-(dist - full + soft) / soft))
	dist = clampf(dist, absf(l1 - l2) + 0.03, full)
	var now := acos(clampf(up.dot(lo) / (l1 * l2), -1.0, 1.0))
	var want := acos(clampf((dist * dist - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
	var axis := up.cross(lo)
	# quase esticado, o produto vetorial perde a direção: vale o eixo do cotovelo
	var osso := Q[a] * Vector3.LEFT
	axis = osso if axis.length() < 0.02 * l1 * l2 else axis.normalized()
	if axis.dot(osso) < 0.0 and now < 0.25:
		axis = osso
	var dobra := Quaternion(axis, want - now)
	var lo2 := dobra * lo
	var d0 := (up + lo2).normalized()
	var gira := Quaternion(d0, to.normalized()) if d0.dot(to.normalized()) > -0.99 else Quaternion.IDENTITY
	var qa := gira * Q[a]
	var qb := gira * dobra * Q[b]
	pose.q[a] = (Q[Bn.PARENTS[a]].inverse() * qa).normalized()
	pose.q[b] = (qa.inverse() * qb).normalized()
	pose.q[c] = (qb.inverse() * tomba * Q[c]).normalized()


## Usa a marionete: r fica valendo a cada quadro até outra ordem (ver Rig em pose_rig).
func set_rig(r: Dictionary, blend := 0.2) -> void:
	if mode != 1:
		_snap(blend)
		mode = 1
	rig = r


## Quadros-chave da marionete: [[tempo, {rig}], ...], passagem cúbica entre eles.
func play_keys(keys: Array, o: Dictionary = {}) -> void:
	_snap(float(o.get("blend", 0.2)))
	mode = 2
	_keys = keys
	key_t = float(o.get("from", 0.0))
	key_speed = float(o.get("speed", 1.0))
	keys_loop = bool(o.get("loop", false))
	_done = false


func keys_length() -> float:
	return float(_keys[-1][0]) if not _keys.is_empty() else 0.0


func is_done() -> bool:
	return _done


## Movimento de tronco e braços por cima das pernas.
func play_overlay(c: String, o: Dictionary = {}) -> void:
	overlay = c
	overlay_t = float(o.get("from", 0.0))
	overlay_speed = float(o.get("speed", 1.0))
	overlay_mirror = bool(o.get("mirror", false))
	overlay_target = 1.0


func stop_overlay() -> void:
	overlay_target = 0.0


# ------------------------------------------------------------------ quadro a quadro

## A pose inteira (passada, apoio, mãos, acabamento) custa caro, e ninguém distingue 120 poses calculadas por segundo de 60.
## Cada atleta calcula no ritmo que o tamanho dele na tela pede. Nos quadros do meio, `_segue` leva cada osso adiante na mesma
## velocidade: o movimento sai contínuo em qualquer taxa de quadros, sem atraso e sem o pé patinar. Bem de perto, tudo é calculado.
static var lod := true
const RITMO_LOD := [[8.0, 0.0], [38.0, 1.0 / 60.0], [80.0, 1.0 / 30.0], [INF, 1.0 / 20.0]]      # [até esta distância, intervalo]
const FORA_DO_QUADRO := 1.0 / 20.0
var _owed := 0.0
var _passo_dt := 0.0               # quanto durou o último passo calculado
var _seg_de: Array[Quaternion] = []
var _seg_ate: Array[Quaternion] = []
var _seg_h0 := Vector3.ZERO
var _seg_h1 := Vector3.ZERO
var _seg_ok := false

func _process(dt: float) -> void:
	tick(dt)


func tick(dt: float) -> void:
	_owed += dt
	if lod and not paused and mode != 4 and _rise.is_empty() and _snap_len < 0.0 and not flinch.on:
		var espera := _intervalo()
		# meio quadro de folga: a 60 Hz quem pede 1/60 é calculado sempre
		if espera > 0.0 and _seg_ok:
			if _owed < espera * (1.0 - _fase) - dt * 0.5:
				_segue(_owed / _passo_dt)
				return
			_fase = 0.0
	elif _owed <= dt * 1.5:
		_seg_ok = false
	advance(_owed)
	_guarda_passo(_owed)
	_owed = 0.0


func _intervalo() -> float:
	var far := _cam_dist()
	if not _cam_ok:
		return 0.0
	var solto := (mode == 3 or mode == 0 and clip_loop) and ik.is_empty() and overlay == ""
	if solto and far > 8.0 and is_instance_valid(_cam_n) and _cam_n.is_inside_tree() and not _cam_n.is_position_in_frustum(global_position + Vector3(0, 1, 0)):
		return FORA_DO_QUADRO
	for r: Array in RITMO_LOD:
		if far <= r[0]:
			# gesto, golpe e mão com alvo mudam de velocidade depressa: nunca menos que 60 por segundo
			return r[1] if solto else minf(r[1], 1.0 / 60.0)
	return 0.0


func _guarda_passo(dt: float) -> void:
	var troca := _seg_de
	_seg_de = _seg_ate
	_seg_ate = troca
	if _seg_ate.size() != 19:
		_seg_ate.resize(19)
	_seg_h0 = _seg_h1
	_seg_h1 = sk.get_bone_pose_position(0)
	for i in 19:
		_seg_ate[i] = sk.get_bone_pose_rotation(i)
	_seg_ok = dt > 0.0 and dt < 0.12 and _seg_de.size() == 19 and _seg_h0.distance_squared_to(_seg_h1) < 0.04
	_passo_dt = dt


## Adianta a pose f passos além da última calculada.
func _segue(f: float) -> void:
	f = minf(f, 2.0)
	sk.set_bone_pose_position(0, _seg_h1 + (_seg_h1 - _seg_h0) * f)
	for i in 19:
		var de := _seg_de[i]
		var ate := _seg_ate[i]
		var c := de.dot(ate)
		if c < 0.0:
			de = -de
			c = -c
		# giro grande num passo só é corte de pose, não movimento: o osso espera
		if c < 0.985 or c > 0.9999999:
			continue
		sk.set_bone_pose_rotation(i, (ate + (ate - de) * f).normalized())


func advance(dt: float) -> void:
	_adt = dt if not paused else 0.0
	if not paused:
		_step(dt)
	_apply()
	moved(dt)


## O corpo andou dt segundos: roupa e cabelo acompanham no próximo passo. Quem põe a pose por fora (replay) chama também.
func moved(dt: float) -> void:
	if not cloth.is_empty():
		cloth["dt"] = float(cloth["dt"]) + dt
	if hair != null:
		hair.dt += dt
	if _flex_on:
		var detail := 1.0 - smoothstep(20.0, 24.0, _cam_dist())
		if detail > 0.0:
			AthleteBody.flex(body, _flex, dt, maxf(esforco, strain), acabamento.ar, detail)
			if int(spec.get("idade", 0)) >= 18:
				_surface_motion(dt, detail)
		elif not _flex.is_empty():
			# O material continua visível depois do corte de detalhe.
			# Não congele a última contração sobre a próxima passada.
			var mi := body["mesh"] as MeshInstance3D
			for key: StringName in [&"dobra", &"forca", &"impulso", &"carga", &"pegada", &"torso_load", &"inercia_corpo", &"balanco"]:
				mi.set_instance_shader_parameter(key, Vector4.ZERO)
			_flex.clear()
			_mass_samples = 0
			_mass_sent = Vector4.ZERO
			_limb_sent = Vector4.ZERO


## Aceleração medida no esqueleto depois dos contatos. Uma mola com
## amortecimento crítico filtra o atraso da massa do tronco e da bacia.
## Não há oscilador periódico nem dependência do relógio global.
func _surface_motion(dt: float, detail := 1.0) -> void:
	var top := bone_pos(Bn.PEITO)
	var base := bone_pos(Bn.RAIZ)
	if dt <= 0.0001 or dt > 0.090 or base.distance_squared_to(_mass_base) > 1.0:
		_mass_samples = 0
	_limb_motion(dt, detail)
	if _mass_samples == 0:
		_mass_offset = Vector4.ZERO
		_mass_velocity = Vector4.ZERO
		_mass_samples = 1
	else:
		var upper := (top - _mass_top) / dt
		var lower := (base - _mass_base) / dt
		if _mass_samples > 1:
			# Subtraia as velocidades no mundo antes de projetá-las no
			# novo referencial. Uma virada por si só não é um impacto.
			var inv := global_basis.orthonormalized().transposed()
			var chest := inv * (_upper_speed - upper)
			var hip := inv * (_lower_speed - lower)
			var omega := 35.0
			# quem tem mais gordura desloca mais; o corpo seco quase não se mexe
			var solto := _maciez(0.13, 0.36)
			var teto := 0.0024 + 0.010 * maxf(0.0, solto - 0.13)
			var target := (Vector4(chest.x, chest.y, hip.x, hip.y) * (solto / (dt * omega * omega))).clampf(-teto, teto)
			var delta := _mass_offset - target
			var j := _mass_velocity + omega * delta
			var decay := exp(-omega * dt)
			_mass_offset = target + (delta + j * dt) * decay
			_mass_velocity = (_mass_velocity - j * omega * dt) * decay
		_upper_speed = upper
		_lower_speed = lower
		_mass_samples = 2
	_mass_top = top
	_mass_base = base
	var offset := _mass_offset * detail
	if offset.distance_squared_to(_mass_sent) > 1.6e-9 or (_mass_samples == 1 and _mass_sent != Vector4.ZERO):
		_mass_sent = offset
		(body["mesh"] as MeshInstance3D).set_instance_shader_parameter(&"inercia_corpo", _mass_sent)


## Quanto a massa cede: gordura da ficha mais o ajuste "Balanço do corpo" do editor.
func _maciez(seco: float, mole: float) -> float:
	var g := clampf(float(spec.get("gordura", 0.3)), 0.0, 1.0)
	return lerpf(seco, mole, g) * (1.0 + 0.75 * clampf(float(spec.get("balanco", 0.0)), -1.0, 1.0))


## Coxas e panturrilhas soltas do osso por uma mola fraca (uns 10 Hz, pouco amortecida): no impacto do pé o músculo desce,
## engrossa embaixo e volta em dois ou três balanços. Quem tem mais gordura balança mais; o músculo contraído, menos.
func _limb_motion(dt: float, detail := 1.0) -> void:
	var y := Vector4.ZERO
	for s in 2:
		var leg := Bn.COXA_E if s == 0 else Bn.COXA_D
		var knee := bone_pos(leg + 1).y
		y[s] = (bone_pos(leg).y + knee) * 0.5
		y[s + 2] = (knee + bone_pos(leg + 2).y) * 0.5
	if _mass_samples == 0 or dt <= 0.0001 or dt > 0.090:
		_limb_v = Vector4.ZERO
		_limb_off = Vector4.ZERO
		_limb_off_v = Vector4.ZERO
	else:
		var v := (y - _limb_y) / dt
		if _mass_samples > 1:
			var soft := _maciez(0.17, 0.44)
			var push := ((_limb_v - v) / dt).clampf(-70.0, 70.0) * soft
			# Solução fechada de x″ + 34x′ + 4200x = força. Um quadro
			# de 24 Hz não zera o balanço nem injeta energia na mola.
			var target := push / 4200.0
			var delta := _limb_off - target
			var freq := sqrt(4200.0 - 17.0 * 17.0)
			var decay := exp(-17.0 * dt)
			var c := decay * cos(freq * dt)
			var s := decay * sin(freq * dt) / freq
			_limb_off = (target + delta * (c + 17.0 * s) + _limb_off_v * s).clampf(-0.007, 0.007)
			_limb_off_v = _limb_off_v * (c - 17.0 * s) - delta * (4200.0 * s)
		_limb_v = v
	_limb_y = y
	var offset := _limb_off * detail
	if offset.distance_squared_to(_limb_sent) > 4e-9 or (_mass_samples == 0 and _limb_sent != Vector4.ZERO):
		_limb_sent = offset
		(body["mesh"] as MeshInstance3D).set_instance_shader_parameter(&"balanco", _limb_sent)


func _step(dt: float) -> void:
	_floor_motion = false
	if mode == 4 or not _rise.is_empty():
		_fall_q.assign(pose.q)
	match mode:
		0:
			clip_t += dt * speed * (condicao.ritmo if LOCO.has(clip) else 1.0)
			if not clip_loop and clip_t >= clip_end:
				clip_t = clip_end
				if not _done:
					_done = true
					clip_finished.emit(clip)
			Clips.sample(clip, clip_t, pose, mirror)
			if not root_motion:
				pose.hip.x = 0.0
				pose.hip.z = 0.0
			if STAND.has(clip):
				_stand(float(STAND[clip]))
			elif stride_k > 1.001 and (clip == "corrida" or clip == "corrida_leve"):
				_stretch(stride_k)
			if clip in ["corrida", "corrida_leve"] and not root_motion:
				manner.sprint(self, _stride_speed(), clip_t, mirror, clip)
		1:
			solve_rig(_breath(rig, dt), pose)
		2:
			key_t += dt * key_speed
			var total := keys_length()
			if key_t >= total:
				if keys_loop:
					key_t = fposmod(key_t, maxf(total, 0.01))
				else:
					key_t = total
					if not _done:
						_done = true
						clip_finished.emit("keys")
			solve_rig(_breath(sample_keys(_keys, key_t, keys_loop), dt), pose)
		3:
			_step_drive(dt)
		4:
			_step_rag(dt)
		5:
			_step_lance(dt)
	if _sobre_w > 0.0 or _sobre != null:
		_step_sobre(dt)
	elif bola != Vector3.INF and mode != 5 and (mode != 3 or _acervo_era == null or _acervo_era.bola == 0):
		larga_bola()
	if overlay != "":
		overlay_t += dt * overlay_speed
		if not bool(Clips.meta[overlay]["laco"]) and overlay_t > Clips.length(overlay) - 0.15:
			overlay_target = 0.0
		overlay_w = move_toward(overlay_w, overlay_target, dt * 7.0)
		if overlay_w > 0.0:
			Clips.sample(overlay, overlay_t, _tmp, overlay_mirror)
			pose.blend_bones(_tmp, smoothstep(0.0, 1.0, overlay_w), UPPER)
		elif overlay_target <= 0.0:
			overlay = ""
	if not _rise.is_empty():
		_step_rise()
	_carry(dt)
	_manner(dt)
	_push_t += dt
	_balance_hand = Vector2.ZERO
	if flinch.on and mode != 4:
		flinch.step(pose, dt)
		if _push_t < 0.60 and _rise.is_empty():
			_protect()
	_emo_step(dt)
	for b: int in layers:
		var e: Vector3 = layers[b]
		pose.q[b] = pose.q[b] * Quaternion.from_euler(e * (PI / 180.0))
	if not leve.is_empty():
		Reage.passo_leve(self, dt)


## Em apresentações e treinos na esteira a raiz pode ficar parada.
## A passada gravada conserva sua velocidade mesmo sem deslocamento.
func _stride_speed() -> float:
	if mode == 3:
		return _dv.length()
	if mode == 0 and clip in ["corrida", "corrida_leve"] and not root_motion:
		return absf(speed) * stride_k * Clips.stride(clip) * hip_h / Clips.length(clip)
	return Vector2(_nv.x, _nv.z).length()


## O jeito do atleta entra na corrida, na caminhada e na espera; nos gestos técnicos, não (a mão tem hora e lugar).
func _manner(dt: float) -> void:
	var on := (mode == 3 or mode == 0 and (LOCO.has(clip) or STAND.has(clip)) and clip != "drible") and _rise.is_empty()
	manner.step(self, dt, on, (1.0 - _guard_now) * (1.0 - overlay_w) * (0.0 if mode == 0 and STAND.has(clip) else 1.0) * (1.0 - emo_w), _stride_speed())
	condicao.passo(self, dt, on and not flinch.on, _stride_speed() if mode == 3 or LOCO.has(clip) else 0.0)


## Passa de um movimento para outro levando o embalo do corpo. Além das trocas pedidas, pega as que ninguém pediu:
## uma marionete que muda de postura de um quadro para o outro também assenta com inércia, sem tranco.
func _carry(dt: float) -> void:
	if dt <= 0.0:
		return
	var moved := not _rebase_pending and is_inside_tree() and (global_position - _carry_p).length() > 1.2
	if is_inside_tree():
		_carry_p = global_position
	# Quem troca o referencial de repente (a dupla que passa a girar em volta de outro ponto, quem ataca vira o dono
	# da cena) não gira nem escorrega na tela: só o que o corpo lembra é reescrito.
	var raiz := global_transform.orthonormalized() if is_inside_tree() else transform.orthonormalized()
	if not moved and _raiz_ok:
		var d := raiz.affine_inverse() * _raiz
		var giro := d.basis.get_rotation_quaternion()
		if _rebase_pending or 2.0 * acos(clampf(absf(giro.w), 0.0, 1.0)) > 0.6 or d.origin.length() > maxf(0.30, 16.0 * dt):
			inertia.rebase(giro, d.origin / hip_h)
	_rebase_pending = false
	_raiz = raiz
	_raiz_ok = true
	if moved or _snap_len == 0.0:
		_reach = Vector2.ZERO
		_clear_support()
		acabamento.esquece()
		inertia.reset()
	elif _snap_len > 0.0:
		var now: Pose = null
		if mode == 3 and _sf >= 1.0:
			var S := _acervo_era if _acervo_era != null else Steps.de("passos")
			S.sample(maxf(0.0, _sf - dt * S.FPS * _s_rate), _tmp, _sm)
			now = Pose.new()
			S.sample(_sf, now, _sm)
		if mode == 5 and _lance_t > 0.0:
			Lance.sample(_lance, _lance_t - dt * _lance_v, _tmp, _lance_m)
			now = Pose.new()
			Lance.sample(_lance, _lance_t, now, _lance_m)
		if mode == 0 and clip_t > 0.0 and not STAND.has(clip):
			# a velocidade do movimento novo, para a diferença entre os dois embalos também morrer aos poucos
			Clips.sample(clip, clip_t - dt * speed, _tmp, mirror)
			now = Pose.new()
			Clips.sample(clip, clip_t, now, mirror)
			if not root_motion:
				_tmp.hip = Vector3(0, _tmp.hip.y, 0)
				now.hip = Vector3(0, now.hip.y, 0)
		inertia.start(pose, now, _tmp, dt, _snap_len)
	elif (mode == 1 or mode == 2) and not _floor_motion and not inertia.on and inertia.jolt(pose, dt):
		inertia.start(pose, null, null, dt, 0.16)
	_snap_len = -1.0
	if inertia.on:
		inertia.apply(pose, dt)
	if not _floor_motion and mode != 4 and _rise.is_empty():
		var running := mode == 0 and LOCO.has(clip) and not root_motion
		var action := mode == 2 or mode == 5 or mode == 0 and not running
		var guarding := mode == 3 or mode == 1 and rig.has("open_hands")
		inertia.ease_limbs(pose, dt, running or (mode == 3 and _straight), guarding, action)
	if (mode == 4 or not _rise.is_empty()) and not _fall_q.is_empty():
		_settle_fall(dt)
	inertia.store(pose, dt)


## Peito que sobe e desce e ombros que acompanham, devagar; mais forte com `arfar`. Entra no rig antes de resolver
## as mãos e os pés, que continuam nos seus alvos.
func _breath(r: Dictionary, dt: float) -> Dictionary:
	if not breathe or dt <= 0.0:
		return r
	_br_t += dt * lerpf(0.27, 0.6, arfar)
	var b := sin(_br_t * TAU)
	var k := 1.0 + 1.5 * arfar
	var o := r.duplicate()
	o["spine"] = (r.get("spine", Vector3.ZERO) as Vector3) + Vector3(-1.2 * b * k, 0, 0)
	o["head"] = (r.get("head", Vector3.ZERO) as Vector3) + Vector3(0.9 * b * k, 0, 0)
	var sh: Vector2 = r.get("sh", Vector2.ZERO)
	o["sh"] = sh + Vector2(1.0, 1.0) * (0.9 * b * k)
	return o


## Alonga a passada da corrida gravada: coxas abrem mais, calcanhar sobe mais, braços balançam mais e o tronco inclina.
func _stretch(k: float) -> void:
	var e := k - 1.0
	for b: int in [Bn.COXA_E, Bn.COXA_D]:
		pose.q[b] = Quaternion.IDENTITY.slerp(pose.q[b], k)
		pose.q[b + 1] = Quaternion.IDENTITY.slerp(pose.q[b + 1], 1.0 + 0.22 * e)
	for b: int in [Bn.BRACO_E, Bn.BRACO_D]:
		pose.q[b] = Quaternion.IDENTITY.slerp(pose.q[b], 1.0 + 0.45 * e)
	pose.q[Bn.COLUNA] = pose.q[Bn.COLUNA] * Quaternion(Vector3.RIGHT, deg_to_rad(7.0 * e))
	pose.q[Bn.PESCOCO] = pose.q[Bn.PESCOCO] * Quaternion(Vector3.RIGHT, deg_to_rad(-5.0 * e))


## Postura de espera natural: pés na largura do quadril, joelhos quase retos e braços soltos ao lado do corpo.
## Mantém o balanço e a respiração do movimento original.
func _stand(arms: float) -> void:
	var u := hip_h / 0.95
	# A perna de apoio não muda com o balanço. O quadril passa parte do
	# peso à perna livre e os ombros compensam, sem arrastar os tênis.
	var sem := int(info.get("visual", info.get("semente", 0)))
	var boa := condicao.perna_boa()        # quem poupa uma perna espera sempre apoiado na outra
	var wl := sem % 2 == 0 if boa < 0 else boa == 0
	var cp := (0.58 + float((sem / 2) % 5) * 0.105) if not info.is_empty() else 0.0
	var phase := clip_t * (0.85 + float(sem % 11) * 0.022) + float(sem % 37)
	# Ninguém fica dez segundos na mesma perna. De tempos em tempos a perna solta volta para baixo do quadril, o peso passa
	# por cima dela e só então a outra se solta: dois passinhos curtos, com o pé fora do chão.
	var wsg := 1.0 if wl else -1.0
	var solto := Vector2(0.0 if wl else 1.0, 1.0 if wl else 0.0)     # quanto cada perna está livre (esquerda, direita)
	var alto := Vector2.ZERO
	if cp > 0.0 and not _showing and not _portrait_pose and boa < 0:
		var dura := 7.5 + float((sem / 3) % 9) * 1.1
		var vez := floorf(clip_t / dura)
		if int(vez) % 2 == 1:
			wsg = -wsg
			solto = Vector2(solto.y, solto.x)
		var troca := clampf((clip_t - vez * dura - dura + 1.35) / 1.35, 0.0, 1.0)
		if troca > 0.0:
			var chega := smoothstep(0.0, 0.40, troca)
			var sai := smoothstep(0.62, 1.0, troca)
			var era := 0 if solto.x > 0.5 else 1
			solto[era] = 1.0 - chega
			solto[1 - era] = sai
			alto[era] = sin(PI * clampf(troca / 0.40, 0.0, 1.0))
			alto[1 - era] = sin(PI * clampf((troca - 0.62) / 0.38, 0.0, 1.0))
			wsg *= 1.0 - 2.0 * smoothstep(0.24, 0.80, troca)
	var settle := cp * (0.74 + 0.26 * sin(phase))
	var tilt := wsg * settle
	pose.hip.x += tilt * 0.052 * u / hip_h
	if _showing or _portrait_pose:
		# Conserva só a oscilação da captura. A cabeça fica de frente
		# inclusive quando o editor mostra o atleta de perfil.
		for b: int in [0, 1, 2, 3, 4, 5, 9]:
			pose.q[b] = Quaternion.IDENTITY.slerp(pose.q[b], 0.15)
	pose.q[0] = pose.q[0] * _eul(Vector3(0, wsg * 4.0 * cp, -4.0 * tilt))
	pose.q[1] = pose.q[1] * _eul(Vector3(0, -wsg * 2.0 * cp, 3.5 * tilt))
	pose.q[2] = pose.q[2] * _eul(Vector3(0, -wsg * 3.0 * cp, 2.5 * tilt))
	pose.q[4] = pose.q[4] * _eul(Vector3(0, wsg * cp, -1.8 * tilt))
	if arms > 0.0 and not _showing and not _portrait_pose:
		# o movimento de espera gravado vem cabisbaixo e de ombros caídos: atleta espera de peito aberto e queixo alto
		pose.q[Bn.PEITO] = pose.q[Bn.PEITO] * Quaternion(Vector3.RIGHT, deg_to_rad(-4.0 * arms))
		pose.q[Bn.PESCOCO] = pose.q[Bn.PESCOCO] * Quaternion(Vector3.RIGHT, deg_to_rad(-7.0 * arms))
		pose.q[Bn.CABECA] = pose.q[Bn.CABECA] * Quaternion(Vector3.RIGHT, deg_to_rad(-5.0 * arms))
	var f := fk(pose.hip * hip_h, pose.q[0])
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var goal: Array = []
	var gira_pe := Vector2.ZERO
	var drop := INF
	var calcanhar := 0.012 + 0.020 * float(sem % 5 - 2) if sem % 5 > 2 and cp > 0.0 and not _showing and not _portrait_pose else 0.0
	for s in 2:
		var left := s == 0
		var a: int = Bn.COXA_E if left else Bn.COXA_D
		var sg := 1.0 if left else -1.0
		var len := ((gp[a + 1] as Vector3) - (gp[a] as Vector3)).length() + ((gp[a + 2] as Vector3) - (gp[a + 1] as Vector3)).length()
		var width := absf((gp[a] as Vector3).x) + 0.042 * u
		var t := Vector3(sg * width, (gp[a + 2] as Vector3).y, -0.047 * cp * u)
		var free := float(solto[s])
		# a perna solta vai um pouco à frente e para fora, com o joelho relaxado; em parte das pessoas o calcanhar sobe
		t += Vector3(sg * 0.040, 0.0, 0.14) * cp * free * u
		# o pé gira em volta da base dos dedos, que não sai do lugar: o tornozelo sobe e avança
		var sola: Vector3 = (gp[Bn.DEDOS_PE_E if left else Bn.DEDOS_PE_D] as Vector3) - (gp[a + 2] as Vector3)
		var ang := asin(clampf((calcanhar * free + 0.012 * float(alto[s])) * u / sola.z, 0.0, 0.7))
		var rumo := Vector3(sg * (0.14 + 0.17 * cp * free), 0, 1).normalized()
		t += rumo * (sola.z * (1.0 - cos(ang)) - sola.y * sin(ang)) + Vector3(0, 0.034 * float(alto[s]) * u - sola.y * (cos(ang) - 1.0) + sola.z * sin(ang), 0)
		gira_pe[s] = ang
		var hz := Vector2(t.x - P[a].x, t.z - P[a].z).length()
		var reach := len * lerpf(0.995, 1.02, cp * free)
		drop = minf(drop, t.y + sqrt(maxf(reach * reach - hz * hz, 0.01)) - P[a].y)
		goal.append(t)
	# quadril na altura em que a perna mais esticada quase fecha o joelho
	pose.hip.y += drop / hip_h
	f = fk(pose.hip * hip_h, pose.q[0])
	P = f["P"]
	Q = f["Q"]
	for s in 2:
		var left := s == 0
		var sg := 1.0 if left else -1.0
		var fo := 0.17 * cp * float(solto[s])
		var bico := tan(gira_pe[s]) * Vector2(sg * (0.14 + fo), 1.0).length()
		_limb(Bn.COXA_E if left else Bn.COXA_D, {"pos": goal[s], "polo": Vector3(sg * (0.10 + fo), 0, 1), "dedos": Vector3(sg * (0.14 + fo), -bico, 1), "apoio": true}, 1.0, Q, P, false, left)
		if bico > 0.001:
			var dedo := Bn.DEDOS_PE_E if left else Bn.DEDOS_PE_D
			pose.q[dedo] = pose.q[dedo] * Quaternion(Vector3.RIGHT, -gira_pe[s])
	if arms <= 0.0:
		return
	for s in 2:
		var left := s == 0
		var a: int = Bn.BRACO_E if left else Bn.BRACO_D
		var sg := 1.0 if left else -1.0
		var len := ((gp[a + 1] as Vector3) - (gp[a] as Vector3)).length() + ((gp[a + 2] as Vector3) - (gp[a + 1] as Vector3)).length()
		var loose := settle * float(solto[s])
		var spread := 0.095 if _showing else 0.062
		var forward := 0.055 + 0.050 * loose + 0.012 * sin(phase + sg)
		var t := P[a] + Vector3(sg * spread * u, 0.0, forward * u)
		# a mão passa por fora do quadril, que em muita gente é mais largo que o ombro
		var hipx := absf(P[Bn.COXA_E if left else Bn.COXA_D].x - P[0].x) + 0.116 * u
		# A barra abre em volta das coxas. Abre espaço para os dedos livres.
		if not held[s]:
			var ease := clampf(float(spec.get("folga_baixo", 0.0)), 0.0, 1.5)
			hipx += (0.098 if spec.has("saia") else 0.048 + 0.038 * ease) * u
			hipx += 0.025 * u if _showing else 0.0
		t.x = P[0].x + sg * maxf(absf(t.x - P[0].x), hipx)
		# O cotovelo não trava ao afastar o punho de uma roupa mais larga.
		var reach := len * (0.987 - 0.008 * loose)
		t.y -= sqrt(maxf(0.01, reach * reach - t.distance_squared_to(P[a])))
		# punho solto na linha do antebraço: dedos para baixo e um pouco à frente, palma virada para a coxa
		_limb(a, {"pos": t, "polo": Vector3(sg * 0.42, 0.0, -1), "palma_no_alvo": false,
			"dedos": Vector3(sg * 0.035, -1.0, 0.27), "palma": Vector3(-sg, 0.0, -0.35)}, arms, Q, P, true, left)


# ------------------------------------------------------------------ reações

## Reação por cima do movimento (em pé, andando ou trotando): braços, tronco, cabeça e pulinhos.
## n: "" (nenhuma), quadril, joelhos, cabeca, bracos, punho, aceno, aplauso, soltar, pulinhos, alongar, ceu, peito,
## lamento, foco, dedo, torcida, pede, aponta, reclama, enxuga, explica, escuta, placar, beijo, rosto, boca, cruz, escudo,
## ouvido, biceps, namaste, reverencia, nuca, chora, danca, legal, paz, shaka, coracao, silencio. k: intensidade.
func emote(n: String, k := 1.0) -> void:
	festa = false
	_emo_seq = []
	_emo_next = n
	emo_k = k


## Fila de reações: [[nome, segundos, intensidade, rosto], ...]. Com loop, recomeça do início.
func emote_seq(seq: Array, loop := false) -> void:
	festa = false
	_emo_seq = seq
	_emo_i = -1
	_emo_left = 0.0
	_emo_loop = loop


func emote_stop() -> void:
	festa = false
	_emo_seq = []
	_emo_next = ""
	expr = {}


func reacting() -> bool:
	return not _emo_seq.is_empty() or _emo_next != ""


## As reações valem por cima da espera em pé, da caminhada e do trote; nos outros movimentos ficam guardadas.
func can_react() -> bool:
	return overlay == "" and mode == 3 and _guard_now < 0.05 or mode == 0 and overlay == "" and (STAND.has(clip) or clip == "andar" or clip == "corrida_leve" or clip == "corrida")


## Espera antes da prova com o jeito de cada um (o traço do perfil): uns soltam os braços, uns saltitam,
## uns acenam para a torcida, uns fecham os olhos e se concentram.
func fidget(featured := false) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = int(info.get("visual", info.get("semente", 7))) + 31
	var base: Array = {
		"calmo": [["", 2.6], ["quadril", 3.2], ["alongar", 3.0], ["", 2.0]],
		"explosivo": [["pulinhos", 2.2], ["soltar", 2.0], ["peito", 1.5], ["", 1.2]],
		"showman": [["aceno", 2.6], ["aplauso", 1.8], ["pulinhos", 1.6], ["dedo", 1.8]],
		"timido": [["", 2.8], ["soltar", 2.2], ["aceno", 1.5, 0.7], ["quadril", 2.4]],
		"focado": [["foco", 3.4], ["soltar", 2.0], ["quadril", 2.6], ["pulinhos", 1.4]],
		"brincalhao": [["aceno", 2.2], ["pulinhos", 1.8], ["soltar", 2.0], ["aplauso", 1.6]],
		"frio": [["quadril", 4.0], ["", 3.0], ["alongar", 2.6]],
		"emotivo": [["ceu", 2.4], ["foco", 2.6], ["soltar", 2.0], ["peito", 1.4]],
	}.get(str(info.get("traco", "calmo")), [["", 3.0], ["soltar", 2.0]])
	var seq: Array = []
	if featured:
		# A câmera tem 2,6 segundos. O gesto da ficha precisa caber nesse plano.
		var nature := str(info.get("traco", "calmo"))
		base = {
			"calmo": [["quadril", 2.8], ["alongar", 2.1]],
			"explosivo": [["pulinhos", 0.94], ["peito", 1.70], ["soltar", 1.8]],
			"showman": [["aceno", 1.2], ["aplauso", 1.7], ["dedo", 1.5]],
			"timido": [["soltar", 1.55], ["aceno", 1.2, 0.65], ["", 2.4]],
			"focado": [["foco", 1.3], ["soltar", 1.45], ["quadril", 2.2]],
			"brincalhao": [["aceno", 1.6], ["pulinhos", 1.26], ["aplauso", 1.9]],
			"frio": [["quadril", 3.4], ["", 2.6]],
			"emotivo": [["ceu", 1.4], ["peito", 1.5], ["foco", 1.7]]
		}.get(nature, base)
	var costume := Tradicoes.antes(str(info.get("pais", "")), str(info.get("traco", "calmo")), rg)
	if not costume.is_empty():
		# O costume do lugar entra logo no começo, sem tirar o gesto da ficha.
		base = base.duplicate()
		base.insert(1, costume)
	var from := 0 if featured else rg.randi() % base.size()
	for j in base.size():
		var e: Array = (base[(from + j) % base.size()] as Array).duplicate()
		e[1] = float(e[1]) * (rg.randf_range(0.96, 1.04) if featured else rg.randf_range(0.8, 1.25))
		seq.append(e)
	if not held[0] and not held[1] and not Hud.calm and not str(info.get("modalidade", "")).is_empty():
		var style := Presentation.sport(info, Roster.event(str(info.get("prova_id", ""))))
		var key := int(info.get("visual", info.get("semente", 0)))
		if featured:
			seq[0][1] = minf(float(seq[0][1]), 1.20)
		seq.insert(1 if featured else posmod(key, 3), [style, 2.38 + 0.12 * posmod(key, 4)])
	expr = {"sorriso": 0.5} if str(info.get("traco", "")) in ["showman", "brincalhao"] else {}
	face.mood = {"calmo": "sereno", "explosivo": "garra", "showman": "feliz", "timido": "ansioso", "focado": "concentrado",
		"brincalhao": "feliz", "frio": "concentrado", "emotivo": "ansioso"}.get(str(info.get("traco", "calmo")), "sereno")
	face.mood_k = 0.55
	emote_seq(seq, true)


## Depois da prova: lugar (1 = venceu) entre n, e o cansaço que a prova deixa (0 tiro curto .. 1 prova de fundo).
## Quem vence comemora do seu jeito; quem fica no meio respira com a mão na cintura e aplaude; quem vai mal lamenta.
func celebrate(place: int, n: int, effort := 0.4) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = int(info.get("visual", info.get("semente", 7))) + 97 + place
	var tr := str(info.get("traco", "calmo"))
	arfar = clampf(0.3 + effort * 0.7, 0.0, 1.0)
	face.mood = "feliz" if place <= 3 and n > 3 or place == 1 else ("sereno" if place <= int(ceil(n * 0.6)) else "triste")
	face.mood_k = 0.7
	# A primeira reação ao placar é curta. O gesto do corpo cresce depois.
	if place == 1:
		face.feel("emocionado" if tr in ["timido", "emotivo"] else "surpresa", 0.61 if tr != "frio" else 0.26, 0.39)
	elif (place == 4 and n > 4) or (place == 2 and n == 2):
		face.feel("frustrado", 0.74, 1.15)
	elif effort > 0.66:
		face.feel("exausto", 0.78, 1.6)
	var seq: Array = []
	if place == 1:
		seq = _vitoria(tr, rg)
		if not held[0] and not held[1] and not Hud.calm:
			var moment := Presentation.victory(info, effort)
			var index := 1 if seq[0][0] == "placar" or tr in ["emotivo", "timido"] else 0
			seq.insert(index, moment)
		var joy := float({"frio": 0.27, "timido": 0.55, "focado": 0.68, "calmo": 0.78}.get(tr, 1.0))
		face.mood_k = 0.7 * joy
		expr = {"sorriso": joy, "boca": 0.45 * joy * joy, "testa": 0.5 * joy}
	elif place <= 3 and n > 4:
		# Medalha sem ouro: confere no telão, solta o ar, agradece.
		seq = [
			[["placar", 1.3], ["punho", 1.4], ["quadril", 2.6], ["beijo", 2.0], ["aplauso", 2.2]],
			[["placar", 1.6], ["nuca", 1.6], ["aplauso", 2.0], ["quadril", 3.0], ["aceno", 2.2]],
			[["punho", 1.2], ["placar", 1.4], ["bracos", 1.6], ["aplauso", 2.4], ["quadril", 2.6]],
			[["aplauso", 2.0], ["quadril", 3.0], ["aceno", 2.2]]][0 if tr == "showman" else rg.randi() % 4]
		var grato := Tradicoes.gesto(str(info.get("pais", "")), tr, rg)
		if not grato.is_empty() and rg.randf() < 0.55:
			seq.insert(3, grato)
		expr = {"sorriso": 0.6, "boca": 0.3 * effort}
	elif place == 4 and n > 4:
		# A frustração de perder o pódio cede ao reconhecimento do rival.
		var reaction: String = "nuca" if tr == "showman" else ("cabeca" if tr in ["explosivo", "emotivo", "brincalhao"] else "lamento")
		seq = [["placar", 0.9], [reaction, 1.85], ["quadril", 1.60], ["aplauso", 2.6], ["foco", 3.0]]
		expr = {"sorriso": -0.30, "testa": -0.42, "boca": 0.28 * effort}
	elif place <= int(ceil(n * 0.6)) or n <= 2 and place == 1:
		seq = [[["quadril", 3.4], ["aplauso", 2.0], ["", 2.0], ["quadril", 4.0]],
			[["placar", 2.0], ["quadril", 3.0], ["soltar", 1.8], ["aplauso", 2.2]],
			[["nuca", 1.8], ["placar", 1.8], ["quadril", 3.2], ["aplauso", 1.8]],
			[["quadril", 2.6], ["soltar", 1.6], ["aceno", 1.8, 0.7], ["quadril", 3.4]]][rg.randi() % 4]
		expr = {"boca": 0.45 * effort}
	else:
		match tr:
			"emotivo":
				seq = [["cabeca", 2.2], ["rosto", 3.4], ["chora", 3.4], ["joelhos", 3.0]]
			"explosivo", "showman":
				seq = [["cabeca", 2.6], ["lamento", 2.6], ["nuca", 2.2], ["joelhos", 3.4]]
			"timido":
				seq = [["lamento", 2.4], ["chora", 2.6], ["quadril", 3.0], ["joelhos", 3.0]]
			"frio", "focado":
				seq = [["placar", 1.8], ["quadril", 3.6], ["lamento", 2.6], ["foco", 2.4]]
			_:
				seq = [["nuca", 2.0], ["lamento", 3.0], ["quadril", 3.6], ["joelhos", 3.2]]
		expr = {"sorriso": -0.8, "testa": -0.7, "boca": 0.3 * effort}
	if effort > 0.6 and place > 1:
		seq.insert(2 if place == 4 and n > 4 else 0, ["joelhos", 3.0 + 2.5 * effort])
	for e: Array in seq:
		e[1] = float(e[1]) * rg.randf_range(0.85, 1.2)
	emote_seq(seq, true)
	festa = true


## Quem vence: primeiro acredita no que o telão diz, depois explode, agradece e só então procura a torcida.
func _vitoria(tr: String, rg: RandomNumberGenerator) -> Array:
	var cada := {
		"brincalhao": [["dedo", 1.4], ["pulinhos", 1.65], ["danca", 2.6], ["ouvido", 2.4], ["aceno", 2.4]],
		"focado": [["bracos", 1.8], ["escudo", 1.8], ["aplauso", 2.2], ["foco", 1.5], ["quadril", 1.8]],
		"frio": [["punho", 1.0, 0.7], ["quadril", 3.2], ["", 2.0]],
		"explosivo": [["bracos", 1.3], ["punho", 2.0], ["peito", 1.8], ["biceps", 1.8], ["pulinhos", 1.5]],
		"showman": [["bracos", 2.0], ["ouvido", 2.6], ["biceps", 1.9], ["beijo", 2.2], ["dedo", 2.0], ["aplauso", 2.2]],
		"emotivo": [["boca", 1.7], ["rosto", 2.8], ["joelhos", 1.9], ["ceu", 2.4], ["beijo", 2.4]],
		"timido": [["boca", 1.8], ["punho", 1.5], ["aceno", 2.6], ["chora", 2.0], ["aplauso", 2.0]],
		"calmo": [["bracos", 2.4], ["punho", 1.6], ["beijo", 2.2], ["aceno", 2.6], ["aplauso", 2.4]],
	}
	var seq: Array = []
	for e: Array in cada.get(tr, cada["calmo"]):
		seq.append(e.duplicate())
	# Dois atletas do mesmo jeito não fazem a mesma fila: um gesto do meio troca de lugar ou sai.
	if seq.size() > 4:
		if rg.randf() < 0.5:
			var x: Array = seq[2]
			seq[2] = seq[3]
			seq[3] = x
		if rg.randf() < 0.4:
			seq.remove_at(2 + rg.randi() % (seq.size() - 3))
	var lugar := Tradicoes.gesto(str(info.get("pais", "")), tr, rg)
	if not lugar.is_empty() and not seq.any(func(e: Array) -> bool: return e[0] == lugar[0]):
		seq.insert(mini(2, seq.size()), lugar)
	var recado := Tradicoes.recado(info, tr, rg)
	if not recado.is_empty():
		seq.append(recado)
	# Há quem agradeça à sua torcida, mesmo entre os mais contidos.
	if tr in ["emotivo", "timido"] or (tr != "frio" and rg.randf() < 0.43):
		seq.insert(mini(3, seq.size()), ["torcida", 2.60])
	if tr != "explosivo" and rg.randf() < 0.55:
		seq.push_front(["placar", rg.randf_range(0.7, 1.1)])
	return seq


func _emo_step(dt: float) -> void:
	if not _emo_seq.is_empty():
		_emo_left -= dt
		if _emo_left <= 0.0:
			_emo_i += 1
			if _emo_i >= _emo_seq.size():
				_emo_i = 0
				if not _emo_loop:
					_emo_seq = []
					_emo_next = ""
			if not _emo_seq.is_empty():
				var e: Array = _emo_seq[_emo_i]
				_emo_next = str(e[0])
				_emo_left = float(e[1])
				emo_k = float(e[2]) if e.size() > 2 else 1.0
	if emo != _emo_next:
		emo_w = move_toward(emo_w, 0.0, dt * (2.45 if Presentation.STANCE.has(emo) else 4.5))
		if emo_w <= 0.0:
			emo = _emo_next
			emo_t = 0.0
	elif emo != "":
		emo_w = move_toward(emo_w, 1.0, dt * (2.5 if Presentation.STANCE.has(emo) else 3.0))
	emo_t += dt
	_emo_lift = 0.0
	if emo_w <= 0.0 or emo_w >= 1.0:
		_emo_path.clear()
	_emo_grip[0] = -1.0
	_emo_grip[1] = -1.0
	emo_forma[0] = ""
	emo_forma[1] = ""
	if arfar > 0.01:
		_pant_t = fposmod(_pant_t + dt * lerpf(0.5, 1.0, arfar), 1.0)
	if not can_react():
		return
	if arfar > 0.01:
		arfar = maxf(0.0, arfar - dt * 0.035)
		var ph := sin(_pant_t * TAU)
		pose.q[Bn.COLUNA] = pose.q[Bn.COLUNA] * Quaternion(Vector3.RIGHT, deg_to_rad((2.5 + 1.5 * ph) * arfar))
		pose.q[Bn.PEITO] = pose.q[Bn.PEITO] * Quaternion(Vector3.RIGHT, deg_to_rad(-3.4 * arfar * ph))
		pose.q[Bn.OMBRO_E] = pose.q[Bn.OMBRO_E] * Quaternion(Vector3(0, 0, 1), deg_to_rad(4.5 * arfar * (0.5 + 0.5 * ph)))
		pose.q[Bn.OMBRO_D] = pose.q[Bn.OMBRO_D] * Quaternion(Vector3(0, 0, 1), deg_to_rad(-4.5 * arfar * (0.5 + 0.5 * ph)))
	if emo != "" and emo_w > 0.0:
		_emote()


## O braço que balança na corrida pode passar dos 180 graus em relação
## à comemoração. Mantém o sentido do giro escolhido no início da mistura.
func _gesture(b: int, base: Quaternion, w: float) -> Quaternion:
	var turn := base.inverse() * pose.q[b]
	var last: Quaternion = _emo_path.get(b, Quaternion.IDENTITY)
	if last.dot(turn) < 0.0:
		turn = -turn
	_emo_path[b] = turn
	return (base * Quaternion.IDENTITY.slerpni(turn, w)).normalized()


func _emote() -> void:
	var w := smoothstep(0.0, 1.0, emo_w)
	var k := emo_k
	# Mantém o tempo balístico do salto e o dos gestos técnicos.
	var t := emo_t * (manner.gesture_rate if emo in ["bracos", "aceno", "aplauso", "punho", "torcida", "peito", "lamento"] else 1.0)
	var arc := manner.openness
	var salute := smoothstep(0.62, 1.46, t)
	var u := hip_h / 0.95
	var standing := mode == 0 and STAND.has(clip)
	var dom := 1 if str(info.get("mao", "D")) == "E" else 0      # 1: a mão boa é a esquerda
	var pitch := 0.0     # coluna para a frente, graus
	var chest := 0.0
	var neck := 0.0      # cabeça para baixo
	var yaw := 0.0
	var crouch := 0.0    # metros
	var back := 0.0      # quadril para trás, metros
	var hop := 0.0
	var nm := emo
	if not standing and nm == "joelhos":
		nm = "lamento"       # andando ninguém apoia as mãos nos joelhos
	match nm:
		"joelhos":
			pitch = 42.0
			chest = 14.0
			neck = 10.0 + 6.0 * sin(t * 2.1)
			crouch = 0.075 * u
			back = 0.10 * u
		"cabeca":
			pitch = -4.0
			neck = -9.0
		"bracos":
			pitch = -7.0
			neck = -12.0
		"ceu", "dedo":
			pitch = -5.0
			neck = -24.0 if emo == "ceu" else -8.0
		"lamento":
			pitch = 9.0
			neck = 27.0
			yaw = 13.0 * sin(t * 3.3)
		"foco":
			neck = 9.0
			chest = -3.0 * sin(t * 1.15)
		"quadril":
			pitch = 3.0
			neck = 4.0 * sin(t * 0.8)
			yaw = 16.0 * sin(t * 0.55)
		"punho":
			pitch = 7.0 * exp(-t * 0.9)
		"peito":
			# Recolhe o ombro na preparação e cede ao contato do punho.
			var tap := pow(1.0 - absf(sin(t * 5.5)), 2.0)
			yaw = (-1.0 if dom == 1 else 1.0) * lerpf(6.0, -3.0, tap)
			chest = lerpf(-3.0, 5.0, tap)
			neck = 4.0 * tap
		"torcida":
			# Agradece com a mão no peito e abre a palma na direção da arquibancada.
			neck = lerpf(12.0, -9.0, salute)
			pitch = 7.0 - 10.0 * salute
			yaw = (1.0 if dom == 1 else -1.0) * (4.0 + 11.0 * salute)
		"aceno":
			yaw = 8.0 * sin(t * 0.9)
			neck = -5.0
		"pulinhos":
			# Aterrissa, absorve o peso durante o apoio, depois impulsiona.
			# A velocidade da flexão encontra a da parábola na saída do chão.
			var cycle := fposmod(t, 0.46)
			var air := maxf(0.0, cycle - 0.22)
			hop = 4.0 * air * (0.24 - air) / (0.24 * 0.24)
			if standing:
				_emo_lift = 4.9 * air * (0.24 - air) * k * w * u
				crouch = 4.9 * 0.24 * 0.22 / PI * sin(PI * minf(cycle / 0.22, 1.0)) * u
				back = 0.38 * crouch
				pitch = 65.0 * crouch
		"soltar":
			crouch = (0.013 + 0.011 * cos(t * 12.4)) * u
			yaw = 6.0 * sin(t * 1.3)
		"alongar":
			yaw = (-14.0 if dom == 1 else 14.0)
		"pede":
			# braço no alto, corpo na ponta do pé, para o passador ver
			neck = -7.0
			pitch = -3.0
			yaw = (1.0 if dom == 1 else -1.0) * 5.0
		"aponta":
			neck = -3.0
			yaw = (1.0 if dom == 1 else -1.0) * 7.0 * smoothstep(0.0, 0.3, t)
		"reclama":
			pitch = -4.0 + 5.0 * sin(t * 4.2)
			neck = -4.0
			crouch = 0.03 * u * maxf(0.0, sin(t * 4.2))
		"enxuga":
			neck = 14.0 * smoothstep(0.0, 0.35, t)
			pitch = 5.0
		"explica":
			# a cabeça marca as palavras fortes e o tronco se inclina para quem ouve
			pitch = 3.5 + 1.2 * sin(t * 2.3)
			neck = 1.5 + 3.2 * maxf(0.0, sin(t * 4.6)) * (0.6 + 0.4 * sin(t * 1.1))
			yaw = 4.0 * sin(t * 1.35)
		"placar":
			# procura o telão: a cabeça sobe, corre os nomes e para no próprio
			neck = -17.0 + 2.5 * sin(t * 1.9)
			yaw = 9.0 * sin(t * 0.8) * exp(-t * 0.7)
			pitch = -2.0
		"beijo":
			var manda := smoothstep(0.42, 0.78, fposmod(t, 1.9))
			neck = lerpf(7.0, -8.0, manda)
			pitch = lerpf(2.0, 6.0, manda) - 4.0
		"rosto":
			# esconde o rosto, os ombros sacodem, depois as mãos descem e o queixo levanta
			var solta := smoothstep(1.7, 2.5, t)
			var soluco := maxf(0.0, sin(t * 9.0)) * (0.5 + 0.5 * sin(t * 1.3))
			pitch = lerpf(16.0 + 3.0 * soluco, 0.0, solta)
			neck = lerpf(22.0, -10.0, solta)
			chest = 5.0 * soluco * (1.0 - solta)
		"boca":
			pitch = -3.0 + 7.0 * smoothstep(0.6, 1.4, t)
			neck = -5.0 + 3.0 * sin(t * 1.4)
			yaw = 12.0 * sin(t * 1.1)
		"cruz":
			neck = lerpf(13.0, -22.0, smoothstep(1.55, 2.0, t))
			pitch = lerpf(3.0, -5.0, smoothstep(1.55, 2.0, t))
		"escudo":
			neck = lerpf(9.0, -7.0, smoothstep(0.7, 1.2, t))
			chest = -4.0
		"ouvido":
			var troca := signf(sin(t * 1.6 + 0.2))
			neck = 2.0
			yaw = 20.0 * troca * (1.0 if dom == 1 else -1.0) * smoothstep(0.0, 0.4, t)
			pitch = 7.0
		"biceps":
			pitch = -4.0
			neck = -4.0
			yaw = 26.0 * sin(t * 1.5)
		"namaste":
			var curva := pow(sin(PI * clampf((t - 0.35) / 1.5, 0.0, 1.0)), 2.0)
			pitch = 15.0 * curva
			neck = 4.0 + 13.0 * curva
		"reverencia":
			var curva := smoothstep(0.1, 0.65, t) * (1.0 - smoothstep(1.35, 2.0, t))
			pitch = 38.0 * curva
			chest = 8.0 * curva
			neck = 7.0 * curva
			back = 0.09 * u * curva
		"nuca":
			pitch = 7.0
			neck = 24.0 + 3.0 * sin(t * 1.1)
			yaw = 7.0 * sin(t * 0.7)
		"chora":
			pitch = 5.0
			neck = 15.0 + 4.0 * sin(t * 2.0)
			chest = 3.5 * maxf(0.0, sin(t * 7.0))
		"medalha":
			# olha a medalha na mão, vira-a para a luz e só depois ergue o rosto
			var ergue := smoothstep(1.5, 2.1, fposmod(t, 4.2)) * (1.0 - smoothstep(3.7, 4.2, fposmod(t, 4.2)))
			neck = lerpf(20.0, -3.0, ergue)
			yaw = 9.0 * ergue * sin(t * 0.9)
			pitch = 2.0
		"hino":
			neck = -13.0 + 1.2 * sin(t * 0.6)
			chest = -3.0
		"legal", "paz", "shaka":
			neck = -3.0 + 4.5 * exp(-t * 1.4) * maxf(0.0, sin(t * 7.0))
			yaw = 6.0 * sin(t * 0.9)
		"coracao":
			neck = -7.0
			pitch = -3.0
			yaw = 9.0 * sin(t * 0.8)
		"silencio":
			pitch = 6.0
			neck = 2.0
			yaw = 15.0 * sin(t * 0.9)
		"danca":
			neck = 5.0 * sin(t * 8.6)
			yaw = 11.0 * sin(t * 4.3)
			pitch = 5.0
		"escuta":
			# concorda em séries curtas, com pausas, e pende a cabeça de leve
			var serie := smoothstep(0.25, 0.6, sin(t * 1.7 + 0.4))
			neck = 3.0 + 6.5 * serie * (0.5 + 0.5 * sin(t * 9.0))
			yaw = 2.5 * sin(t * 0.7)
	# O gesto é do corpo inteiro: o peso vai para uma perna, o quadril gira, o tronco responde e o calcanhar sobe. Sem isso
	# dezesseis reações diferentes tinham as mesmas pernas de manequim.
	var bom := 1.0 if dom == 1 else -1.0             # lado da mão boa (+x é a esquerda)
	var eu := 1.0 if int(info.get("visual", info.get("semente", 0))) % 2 == 0 else -1.0
	var lado := 0.0      # quadril para o lado, metros
	var gira := 0.0      # quadril, graus
	var cai := 0.0       # quadril de lado, graus (+ sobe a esquerda)
	var torce := 0.0     # peito contra o quadril, graus
	var dobra := 0.0     # tronco de lado, graus
	var ponta := 0.0     # calcanhares fora do chão, metros
	match nm:
		"bracos":
			var pulso := 0.5 - 0.5 * cos(t * 8.4)
			ponta = 0.050 * u * pulso * exp(-0.35 * t)
			crouch = 0.050 * u * (1.0 - pulso) * exp(-0.55 * t)
			gira = 5.0 * sin(t * 2.6)
			torce = -8.0 * sin(t * 2.6 - 0.5)
			dobra = 3.5 * sin(t * 4.2)
		"ceu":
			lado = 0.022 * u * eu
			cai = 2.0 * eu
			gira = 2.5 * sin(t * 1.1)
		"dedo":
			ponta = 0.022 * u * smoothstep(0.1, 0.6, t)
			lado = -0.030 * u * bom
			dobra = -4.0 * bom
			torce = 5.0 * bom
		"punho":
			var soco := pow(maxf(0.0, sin(t * 8.5 - 0.35)), 2.0) * exp(-t * 0.8)
			crouch = 0.018 * u + 0.055 * u * soco
			lado = -0.038 * u * bom
			gira = -7.0 * bom * (0.4 + 0.6 * soco)
			torce = 13.0 * bom * soco
			chest += 7.0 * soco
		"peito":
			lado = -0.034 * u * bom + 0.008 * u * sin(t * 2.75)
			cai = -2.5 * bom
			gira = -4.0 * bom
			crouch = 0.012 * u
		"torcida":
			lado = u * lerpf(-0.012, 0.038, salute) * bom
			gira = 9.0 * bom * salute
			torce = 7.0 * bom * salute
			crouch = 0.014 * u
		"aceno":
			lado = -0.040 * u * bom + 0.010 * u * sin(t * 1.3)
			cai = -3.0 * bom
			gira = 4.0 * sin(t * 0.9)
			dobra = 4.0 * bom + 1.5 * sin(t * 7.0 - 0.8) * bom
			crouch = 0.008 * u
		"aplauso":
			lado = 0.026 * u * sin(t * 1.9 + eu)
			cai = 1.8 * sin(t * 1.9 + eu)
			torce = 4.5 * sin(t * 1.9 + eu - 0.4)
			crouch = u * (0.010 + 0.007 * sin(t * 10.5 - 0.9))
		"danca":
			# o quadril marca o tempo, o ombro responde atrasado, o joelho amortece
			var bat := t * 4.3
			lado = 0.055 * u * sin(bat)
			cai = 7.0 * sin(bat)
			gira = 11.0 * sin(bat + 0.5)
			torce = -15.0 * sin(bat - 0.2)
			dobra = -6.0 * sin(bat - 0.5)
			crouch = u * (0.035 + 0.026 * cos(bat * 2.0))
		"ouvido":
			var troca := sin(t * 1.6 + 0.2) * (1.0 if dom == 1 else -1.0)
			lado = 0.040 * u * troca
			cai = 3.0 * troca
			dobra = 5.0 * troca
			crouch = 0.018 * u
		"biceps":
			lado = 0.030 * u * sin(t * 1.5)
			gira = 7.0 * sin(t * 1.5)
			torce = 6.0 * sin(t * 1.5 - 0.4)
			crouch = 0.022 * u
			ponta = 0.0
		"legal", "paz", "shaka", "coracao", "silencio":
			var firma := smoothstep(0.0, 0.4, t)
			lado = 0.034 * u * bom * firma + 0.007 * u * sin(t * 1.4)
			cai = 3.0 * bom * firma
			gira = 5.0 * bom * firma
			dobra = (4.0 if nm == "shaka" else 2.0) * bom * firma
			crouch = 0.010 * u
		"beijo":
			lado = 0.030 * u * bom
			gira = 6.0 * bom * sin(t * 1.65)
			torce = 5.0 * bom * smoothstep(0.42, 0.78, fposmod(t, 1.9))
			crouch = 0.010 * u
		"rosto", "chora", "nuca":
			lado = 0.034 * u * eu
			cai = 3.5 * eu
			gira = 4.0 * eu + 2.5 * sin(t * 0.8)
			torce = -4.0 * eu
			crouch = u * (0.030 if nm == "rosto" else 0.016)
		"boca":
			lado = 0.026 * u * sin(t * 1.7)
			gira = 8.0 * sin(t * 1.1)
			crouch = u * 0.050 * smoothstep(0.5, 1.1, t) * (0.6 + 0.4 * sin(t * 6.0))
		"escudo", "cruz", "placar", "medalha", "hino":
			lado = 0.030 * u * eu
			cai = 2.6 * eu
			gira = 3.0 * sin(t * 0.7 + eu)
			crouch = 0.008 * u
		"quadril", "cabeca", "foco":
			# troca a perna de apoio de tempos em tempos, devagar
			var troca := smoothstep(-0.45, 0.45, sin(t * 0.72 + eu * 0.9)) * 2.0 - 1.0
			var quanto := 1.0 if nm == "quadril" else 0.62
			lado = 0.046 * u * troca * quanto
			cai = 4.0 * troca * quanto
			gira = 4.5 * troca * quanto
			dobra = -3.0 * troca * quanto
			crouch = 0.010 * u
		"lamento":
			lado = 0.040 * u * eu
			cai = 4.5 * eu
			gira = 7.0 * eu + 3.0 * sin(t * 0.9)
			torce = -5.0 * eu
			crouch = 0.022 * u
			chest += 6.0
		"reclama":
			var vai := sin(t * 2.1)
			lado = 0.036 * u * vai
			gira = 6.0 * vai
			torce = -9.0 * sin(t * 2.1 - 0.5)
			crouch += 0.012 * u
		"pede":
			ponta = 0.034 * u * (0.65 + 0.35 * sin(t * 4.5))
			lado = -0.024 * u * bom
			dobra = -5.0 * bom
		"aponta":
			var firma := smoothstep(0.0, 0.35, t)
			lado = 0.030 * u * bom * firma
			gira = 9.0 * bom * firma
			torce = 6.0 * bom * firma
			crouch = 0.014 * u * firma
		"enxuga":
			lado = -0.036 * u * bom
			cai = -3.5 * bom
			dobra = -3.0 * bom
			crouch = 0.010 * u
		"alongar":
			lado = 0.026 * u * bom
			torce = 9.0 * bom * smoothstep(0.0, 0.7, t)
			crouch = 0.008 * u
		"soltar":
			lado = 0.024 * u * sin(t * 3.1)
			cai = 2.0 * sin(t * 3.1)
		"explica":
			lado = 0.026 * u * sin(t * 0.9 + eu)
			gira = 5.0 * sin(t * 1.15)
			torce = 6.0 * sin(t * 1.35 - 0.4)
			crouch = 0.006 * u
		"escuta":
			lado = 0.038 * u * eu * smoothstep(0.0, 0.8, t)
			cai = 4.0 * eu
			dobra = 2.0 * eu
	var custom := Presentation.STANCE.has(nm)
	if custom:
		if _presentation == null:
			_presentation = Presentation.new()
		t = 1.65 if _portrait_pose and Hud.calm else t * manner.gesture_rate
		var action := _presentation
		action.sample(nm, t, bom, eu, arc)
		pitch = action.pitch
		chest = action.chest
		neck = action.neck
		yaw = action.gaze
		crouch = action.drop * u
		back = action.back * u
		lado = action.load_x * u
		gira = action.yaw
		cai = action.roll
		torce = action.twist
		dobra = action.lean
	if lado != 0.0:
		crouch += absf(lado) * 0.22      # a perna que fica precisa de joelho para alcançar o chão
	var ps := w * minf(k, 1.0) * (1.0 if standing else 0.45)
	# A clavícula acompanha a elevação do braço. Em gestos unilaterais
	# o ombro oposto fica livre e o tronco compensa o peso.
	for s in 2:
		if held[s]:
			continue
		var same := (s == 0) == (dom == 1)
		var rise := 0.0
		if custom:
			rise = _presentation.shoulders.x if same else _presentation.shoulders.y
		elif nm in ["bracos", "ceu"] or (same and nm == "dedo"):
			rise = 14.0
		elif nm in ["rosto", "boca", "biceps", "coracao"]:
			rise = 6.0
		elif nm == "danca":
			rise = 5.0 * sin(t * 4.3 + float(s) * PI)
		elif same and nm in ["beijo", "nuca", "ouvido", "paz", "shaka", "silencio"]:
			rise = 6.0
		elif nm == "cabeca" or (same and nm in ["aceno", "pede"]):
			rise = 9.0
		elif same and nm == "torcida":
			rise = 3.0 + 8.0 * salute
		elif same and nm in ["peito", "punho"]:
			rise = 3.0 + 1.8 * sin(t * 5.5)
		elif nm == "soltar":
			rise = 2.0 + 3.8 * sin(t * 12.4 + float(s) * 1.6)
		if rise != 0.0:
			var joint := Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
			pose.q[joint] = pose.q[joint] * Quaternion(Vector3.BACK, deg_to_rad(rise * w * (1.0 if s == 0 else -1.0)))
	var feet: Array = []
	var toes: Array = []
	if standing and (crouch > 0.0 or back > 0.0 or ponta > 0.0 or lado != 0.0):
		var antes := fk(pose.hip * hip_h, pose.q[0])
		feet = [antes["P"][Bn.PE_E], antes["P"][Bn.PE_D]]
		toes = [antes["Q"][Bn.PE_E] * Vector3.BACK, antes["Q"][Bn.PE_D] * Vector3.BACK]
		pose.q[0] = pose.q[0] * _eul(Vector3(0, gira, cai) * ps)
		pose.q[Bn.COLUNA] = pose.q[Bn.COLUNA] * _eul(Vector3(0, -0.5 * gira, -0.85 * cai) * ps)
	pose.q[Bn.COLUNA] = pose.q[Bn.COLUNA] * Quaternion(Vector3.RIGHT, deg_to_rad(pitch * w * k))
	pose.q[Bn.PEITO] = pose.q[Bn.PEITO] * Quaternion(Vector3.RIGHT, deg_to_rad(chest * w * k)) * _eul(Vector3(0, torce, dobra) * ps)
	pose.q[Bn.PESCOCO] = pose.q[Bn.PESCOCO] * _eul(Vector3(0, -0.5 * (torce + 0.5 * gira), -0.6 * dobra) * ps)
	pose.q[Bn.PESCOCO] = pose.q[Bn.PESCOCO] * Quaternion(Vector3.RIGHT, deg_to_rad(neck * w * 0.5)) * Quaternion(Vector3.UP, deg_to_rad(yaw * w * 0.5))
	pose.q[Bn.CABECA] = pose.q[Bn.CABECA] * Quaternion(Vector3.RIGHT, deg_to_rad(neck * w * 0.5)) * Quaternion(Vector3.UP, deg_to_rad(yaw * w * 0.5))
	var f := fk(pose.hip * hip_h, pose.q[0])
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	if not feet.is_empty():
		# os pés ficam onde estavam; o quadril desce e os joelhos dobram
		pose.hip.x += lado * ps / hip_h
		pose.hip.y += (ponta * 0.92 * ps - crouch * w * k) / hip_h
		pose.hip.z -= back * w * k / hip_h
		f = fk(pose.hip * hip_h, pose.q[0])
		P = f["P"]
		Q = f["Q"]
		for s in 2:
			var knee: Vector3 = toes[s]
			knee.x -= 0.04 if s == 0 else -0.04
			var pe: Vector3 = feet[s]
			var bico: Vector3 = toes[s]
			if ponta > 0.0:
				# sobe na ponta: o tornozelo levanta e vai um pouco para a frente, por cima dos dedos
				pe += Vector3(0, ponta, 0) * ps + bico * (ponta * 0.25 * ps)
				bico = (bico - Vector3(0, ponta * ps / (0.135 * u), 0)).normalized()
			_limb(Bn.COXA_E if s == 0 else Bn.COXA_D, {"pos": pe, "polo": knee, "dedos": bico, "apoio": true}, 1.0, Q, P, false, s == 0)
			if ponta > 0.0:
				var dedo := Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D
				pose.q[dedo] = pose.q[dedo] * Quaternion(Vector3.RIGHT, -asin(clampf(ponta * ps / (0.135 * u), 0.0, 0.6)))
	var B := Basis(Q[Bn.PEITO])
	var mid := (P[Bn.BRACO_E] + P[Bn.BRACO_D]) * 0.5
	for s in 2:
		if held[s]:
			continue
		var left := s == 0
		var sg := 1.0 if left else -1.0
		var a: int = Bn.BRACO_E if left else Bn.BRACO_D
		var sh := P[a]
		var ln := ((gp[a + 1] as Vector3) - (gp[a] as Vector3)).length() + ((gp[a + 2] as Vector3) - (gp[a + 1] as Vector3)).length()
		var good := (s == 0) == (dom == 1)
		var g := {}
		var fist := -1.0
		match nm:
			"explica":
				# as duas mãos na altura da barriga desenham a jogada; a mão boa vai mais longe e marca o ritmo da fala
				var vai := sin(t * (4.6 if good else 3.1) + (0.0 if good else 1.3))
				var abre := 0.5 + 0.5 * sin(t * 1.35 + float(s))
				g = {"pos": sh + B * Vector3(sg * (0.02 + 0.16 * abre), -0.235 + 0.050 * vai, (0.31 if good else 0.25) + 0.045 * abre) * u, "polo": Vector3(sg * 0.7, -1, -0.45), "palma_no_alvo": false,
					"dedos": B * Vector3(sg * (0.18 + 0.35 * abre), 0.22 + 0.16 * vai, 1.0), "palma": B * Vector3(-sg * (0.9 - 0.5 * abre), 0.55 * abre + 0.15, 0.0)}
				fist = 0.12 + 0.14 * (0.5 - 0.5 * vai)
			"placar":
				# uma mão na cintura e a outra na nuca, ou as duas na cintura, enquanto o resultado não sai
				if good and eu > 0.0:
					g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.055, 0.105, -0.075) * u, "polo": Vector3(sg, 0.15, 0.25), "dedos": Q[Bn.CABECA] * Vector3(-sg, 0.1, -0.2), "palma": Q[Bn.CABECA] * Vector3(-sg * 0.2, 0, 1)}
					fist = 0.18
				else:
					var hq := P[Bn.COXA_E if left else Bn.COXA_D]
					g = {"pos": hq + Vector3(sg * 0.088 * u, 0.105 * u, 0.0), "polo": Vector3(sg, 0.1, -0.6), "dedos": Vector3(-sg * 0.3, -0.75, 0.55), "palma": Vector3(-sg, 0, 0)}
			"beijo":
				if good:
					# os dedos tocam os lábios e a mão se abre na direção da arquibancada
					var ciclo := fposmod(t, 1.9)
					var manda := smoothstep(0.42, 0.80, ciclo) * (1.0 - smoothstep(1.55, 1.9, ciclo))
					var labio := P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.030, 0.020, 0.160) * u
					var longe := sh + B * Vector3(sg * 0.42, 0.36, 0.84).normalized() * ln * 0.94
					g = {"pos": labio.lerp(longe, manda) + Vector3.UP * 0.07 * sin(PI * manda) * u, "polo": Vector3(sg, -0.7, 0.1), "palma_no_alvo": false,
						"dedos": (Q[Bn.CABECA] * Vector3(-sg * 0.75, 0.75, 0.1)).lerp(B * Vector3(sg * 0.2, 0.75, 0.65), manda), "palma": (Q[Bn.CABECA] * Vector3(0, 0, -1)).lerp(B * Vector3(0, 0.45, 0.9), manda)}
					fist = lerpf(0.30, 0.0, manda)
			"legal", "paz", "shaka":
				if good:
					# o braço sai do corpo e a mão chega firme na altura do peito ou do rosto, virada para quem olha
					var ex := smoothstep(0.0, 0.32, t)
					var pulso := 0.030 * exp(-t * 1.6) * sin(t * 13.0)
					var gira_m := sin(t * 11.0) * (1.0 if nm == "shaka" else 0.0)
					var alt := {"legal": -0.10, "paz": 0.10, "shaka": 0.02}[nm] as float
					g = {"pos": sh + B * Vector3(sg * (0.12 + 0.07 * arc), alt + pulso, 0.36) * u * Vector3(1, 1, lerpf(0.6, 1.0, ex)), "polo": Vector3(sg * 0.7, -1, -0.3), "palma_no_alvo": false,
						"dedos": {"legal": B * Vector3(-sg * 0.55, 0.10, 0.85), "paz": B * Vector3(sg * 0.12, 1, 0.12), "shaka": B * Vector3(sg * (0.10 + 0.28 * gira_m), 1, 0.10)}[nm],
						"palma": {"legal": B * Vector3(-sg * 0.85, 0.05, -0.55), "paz": B * Vector3(0, -0.1, 1), "shaka": B * Vector3(sg * 0.35 * gira_m, 0.0, -1)}[nm]}
					fist = 0.60
			"coracao":
				# as duas mãos se encontram diante do peito e desenham o coração
				var ex := smoothstep(0.05, 0.55, t)
				# os dedos arqueiam no plano do peito e se tocam em cima, os polegares fecham a ponta embaixo
				g = {"pos": mid + B * Vector3(sg * lerpf(0.15, 0.090, ex), -0.03 + 0.05 * ex, 0.27 + 0.05 * ex) * u, "polo": B * Vector3(sg, -0.75, 0.0), "palma_no_alvo": false,
					"dedos": B * Vector3(-sg * 0.30, 0.95, 0.10), "palma": B * Vector3(-sg * 0.95, -0.30, 0.0)}
				fist = 0.20
			"silencio":
				if good:
					g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.020, -0.062, 0.165) * u, "polo": Vector3(sg * 0.85, -1, 0.1), "palma_no_alvo": false,
						"dedos": Q[Bn.CABECA] * Vector3(-sg * 0.10, 1, -0.02), "palma": Q[Bn.CABECA] * Vector3(-sg, 0, 0.05)}
					fist = 0.75
			"rosto":
				var solta := smoothstep(1.7, 2.5, t)
				var olho := P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.038, lerpf(0.055, -0.035, solta), lerpf(0.135, 0.120, solta)) * u
				g = {"pos": olho, "polo": Vector3(sg * 0.55, -1, 0.25), "dedos": Q[Bn.CABECA] * Vector3(-sg * 0.22, 1, 0.05), "palma": Q[Bn.CABECA] * Vector3(0, 0, -1)}
				fist = 0.10
			"boca":
				g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * (0.020 if good else 0.012), 0.002 if good else -0.012, 0.150 if good else 0.135) * u, "polo": Vector3(sg * 0.8, -1, 0.2),
					"dedos": Q[Bn.CABECA] * Vector3(-sg * 0.85, 0.55, 0.05), "palma": Q[Bn.CABECA] * Vector3(0, 0, -1)}
				fist = 0.14
			"cruz":
				if good:
					# testa, peito, um ombro, o outro; beija os dedos e aponta para o céu
					var testa := P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(0, 0.100, 0.145) * u
					var peito := mid + B * Vector3(0, -0.10, 0.185) * u
					var longeq := mid + B * Vector3(-sg * 0.105, 0.02, 0.150) * u
					var pertoq := mid + B * Vector3(sg * 0.105, 0.02, 0.150) * u
					var boca := P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(0, 0.015, 0.155) * u
					var ceu := sh + B * Vector3(sg * 0.16, 1.0, 0.22).normalized() * ln * 0.96
					var alvo := testa
					for pt: Array in [[0.30, 0.52, peito], [0.62, 0.84, longeq], [0.92, 1.12, pertoq], [1.22, 1.42, boca], [1.60, 1.95, ceu]]:
						alvo = alvo.lerp(pt[2], smoothstep(float(pt[0]), float(pt[1]), t))
					var alto := smoothstep(1.60, 1.95, t)
					g = {"pos": alvo, "polo": Vector3(sg, -0.8 + 0.8 * alto, 0.1 - 0.4 * alto), "palma_no_alvo": false, "dedos": (B * Vector3(-sg, 0.45, -0.1)).lerp(Vector3(0, 1, 0.08), alto), "palma": (B * Vector3(0, 0, -1)).lerp(Vector3(-sg, 0, 0.5), alto)}
					fist = lerpf(0.55, 0.78, alto)
			"escudo":
				if good:
					# junta o tecido na altura do escudo e bate com ele no peito
					var bate := 0.5 - 0.5 * cos(t * 9.0)
					var z := float(body.get("L", {}).get("chest", 0.15 * u))
					g = {"pos": mid + B * Vector3((0.075 if left else 0.045) * u, -0.060 * u, z + (0.050 + 0.045 * bate * smoothstep(0.5, 0.8, t)) * u), "polo": B * Vector3(sg, -0.8, 0.0), "dedos": B * Vector3(-sg, 0.35, 0.0), "palma": B * Vector3(0, 0, -1)}
					fist = 0.85
			"medalha":
				if good:
					var gira_m := sin(t * 2.4) * 0.35
					g = {"pos": mid + B * Vector3((0.030 if left else -0.030) * u, -0.245 * u, _fundo_peito(u) + (0.060 + 0.050 * smoothstep(0.4, 0.9, t)) * u), "polo": B * Vector3(sg, -0.7, -0.2), "dedos": B * Vector3(-sg, 0.35 + gira_m, 0.35), "palma": B * Vector3(0, 0.55, -1)}
					fist = 0.55
			"hino":
				if not left:
					g = {"pos": mid + B * Vector3(0.050 * u, -0.085 * u, _fundo_peito(u) + 0.022 * u), "polo": B * Vector3(-1, -0.45, 0.0), "dedos": B * Vector3(1, 0.30, -0.05), "palma": B * Vector3(0, 0, -1)}
					fist = 0.06
			"ouvido":
				# a mão em concha atrás da orelha do lado para onde o corpo se inclina; a outra chama a torcida
				var vira := sin(t * 1.6 + 0.2) * (1.0 if dom == 1 else -1.0)
				var esta := smoothstep(-0.15, 0.25, vira * sg)
				var orelha := P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.115, 0.055, 0.005) * u
				var chama := sh + B * Vector3(sg * 0.24, 0.02 + 0.09 * sin(t * 7.5), 0.30) * u
				g = {"pos": chama.lerp(orelha, esta), "polo": Vector3(sg, -0.35, -0.1), "palma_no_alvo": false,
					"dedos": (B * Vector3(sg * 0.5, 0.5, 0.7)).lerp(Q[Bn.CABECA] * Vector3(sg * 0.25, 1, -0.05), esta), "palma": Vector3(0, 1, 0).lerp(Q[Bn.CABECA] * Vector3(-sg * 0.4, 0, 0.9), esta)}
				fist = lerpf(0.10, 0.22, esta)
			"biceps":
				var aperta := 0.5 + 0.5 * sin(t * 5.0)
				g = {"pos": sh + B * Vector3(sg * (0.235 - 0.025 * aperta), 0.215 + 0.020 * aperta, 0.030) * u, "polo": B * Vector3(sg, 0.12, -0.08), "palma_no_alvo": false, "dedos": B * Vector3(-sg * 0.65, 0.75, 0.0), "palma": B * Vector3(-sg * 0.5, -0.6, -0.4)}
				fist = 1.0
			"namaste":
				var z := float(body.get("L", {}).get("chest", 0.15 * u))
				g = {"pos": mid + B * Vector3(sg * 0.014 * u, -0.015 * u, z + 0.105 * u), "polo": B * Vector3(sg, -0.55, 0.0), "dedos": B * Vector3(-sg * 0.04, 1, 0.12), "palma": B * Vector3(-sg, 0, 0)}
				fist = 0.0
			"reverencia":
				# mãos ao lado da coxa, dedos juntos, que descem com a curva
				var hq := P[Bn.COXA_E if left else Bn.COXA_D]
				g = {"pos": hq + Vector3(sg * 0.085, -0.155, 0.045) * u, "polo": Vector3(sg * 0.35, 0.2, -1), "dedos": Vector3(0, -1, 0.10), "palma": Vector3(-sg, 0, 0)}
				fist = 0.04
			"nuca":
				if good:
					g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.035, 0.035, -0.088) * u, "polo": Vector3(sg * 0.8, 0.2, 0.6), "dedos": Q[Bn.CABECA] * Vector3(-sg, -0.15, -0.15), "palma": Q[Bn.CABECA] * Vector3(0, 0, 1)}
					fist = 0.20
				else:
					var hq := P[Bn.COXA_E if left else Bn.COXA_D]
					g = {"pos": hq + Vector3(sg * 0.088 * u, 0.105 * u, 0.0), "polo": Vector3(sg, 0.1, -0.6), "dedos": Vector3(-sg * 0.3, -0.75, 0.55), "palma": Vector3(-sg, 0, 0)}
			"chora":
				if good:
					# as costas da mão secam um olho, depois o outro
					var ol := 0.036 * smoothstep(-0.35, 0.35, sin(t * 2.0)) * 2.0 - 0.036
					g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * ol, 0.062, 0.150) * u, "polo": Vector3(sg, -0.35, 0.35), "palma_no_alvo": false, "dedos": Q[Bn.CABECA] * Vector3(-sg, 0.25, 0.05), "palma": Q[Bn.CABECA] * Vector3(0, 0.2, 1)}
					fist = 0.45
			"danca":
				# os antebraços giram alternados na altura da cintura
				var bat := t * 4.3 + (0.0 if left else PI)
				g = {"pos": sh + B * Vector3(sg * (0.12 + 0.05 * cos(bat)), -0.20 + 0.10 * sin(bat), 0.25 + 0.05 * cos(bat)) * u, "polo": Vector3(sg, -0.55, -0.55), "palma_no_alvo": false, "dedos": B * Vector3(-sg * 0.25, 0.35 + 0.25 * sin(bat), 1), "palma": B * Vector3(-sg * 0.6, -0.8, 0)}
				fist = 0.42
			"escuta":
				# uma mão na cintura; metade cruza a outra no cotovelo, metade deixa solta
				if (s == 0) == (eu > 0.0):
					var hq := P[Bn.COXA_E if left else Bn.COXA_D]
					g = {"pos": hq + Vector3(sg * 0.088 * u, 0.105 * u, 0.0), "polo": Vector3(sg, 0.1, -0.6), "dedos": Vector3(-sg * 0.3, -0.75, 0.55), "palma": Vector3(-sg, 0, 0)}
			"quadril", "lamento":
				var hj := P[Bn.COXA_E if left else Bn.COXA_D]
				g = {"pos": hj + Vector3(sg * 0.088 * u, 0.105 * u, 0.0), "polo": Vector3(sg, 0.1, -0.6), "dedos": Vector3(-sg * 0.3, -0.75, 0.55), "palma": Vector3(-sg, 0, 0)}
			"joelhos":
				var kn := P[Bn.CANELA_E if left else Bn.CANELA_D]
				g = {"pos": kn + Vector3(sg * 0.022, 0.05, 0.105) * u, "polo": Vector3(sg, 0.2, -0.4), "dedos": Vector3(-sg * 0.25, -0.8, 0.38), "palma": Vector3(0, -0.5, -0.85)}
				fist = 0.06
			"cabeca":
				g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * 0.065 * u, 0.155 * u, 0.02 * u), "polo": Vector3(sg, -0.15, 0.3), "dedos": Vector3(-sg, 0.2, -0.25), "palma": Vector3(0, -1, 0)}
			"bracos":
				var angle := 0.27 + 0.47 * arc + (0.0 if good else 0.10)
				var height := 0.938 + 0.030 * sin(t * 7.5 + float(s))
				g = {"pos": sh + B * Vector3(sg * angle, 1.0, 0.10).normalized() * ln * height, "polo": Vector3(sg, 0, -0.3), "palma_no_alvo": false}
				fist = 0.95 if good or arc < 0.7 else 0.08
			"torcida":
				if good:
					var z := float(body.get("L", {}).get("chest", 0.15 * u))
					var start := mid + B * Vector3(sg * 0.040 * u, -0.076 * u, z + 0.060 * u)
					var end := sh + B * Vector3(sg * (0.24 + 0.46 * arc), 0.66, 0.60).normalized() * ln * 0.96
					var pos := start.lerp(end, salute) + B.z * 0.13 * sin(PI * salute) * u
					var palm := Vector3(0, -sin(PI * salute), -cos(PI * salute))
					var digits := Vector3(-sg * cos(PI * salute * 0.50), 0.19 + 0.81 * salute, 0.08)
					g = {"pos": pos, "polo": B * Vector3(sg, -0.73, -0.12), "dedos": B * digits, "palma": B * palm}
					fist = 0.16 * (1.0 - salute)
			"ceu":
				g = {"pos": sh + B * Vector3(sg * 0.15, 1.0, 0.14).normalized() * ln * 0.97, "polo": Vector3(sg, 0, -0.4), "palma_no_alvo": false}
				fist = 0.15
			"dedo":
				if good:
					g = {"pos": sh + B * Vector3(sg * 0.16, 1.0, 0.26).normalized() * ln * 0.96,
						"polo": Vector3(sg, 0, -0.4), "palma_no_alvo": false, "dedos": Vector3(0, 1, 0.08), "palma": Vector3(-sg, 0, 0.5)}
					fist = 1.0
			"punho":
				if good:
					var pump := pow(maxf(0.0, sin(t * 8.5)), 2.0) * exp(-t * 0.8)
					g = {"pos": sh + B * Vector3(sg * 0.03, 0.02 + 0.17 * pump, 0.25) * u, "polo": Vector3(sg * 0.6, -1, -0.2), "palma_no_alvo": false}
					fist = 1.0
			"aceno":
				if good:
					var sw := sin(t * 7.0)
					g = {"pos": sh + B * Vector3(sg * (0.21 + (0.052 + 0.070 * arc) * sw), 0.45 + 0.045 * arc, 0.12) * u, "polo": Vector3(sg, -0.6, -0.2), "dedos": Vector3(sg * 0.3 * sw, 1, 0.1), "palma": Vector3(0, 0, 1)}
					fist = 0.0
			"aplauso":
				var clap := maxf(0.0, sin(t * 10.5))
				g = {"pos": mid + B * Vector3(sg * (0.014 + 0.07 * clap) * u, -0.06 * u, 0.25 * u), "polo": Vector3(sg * 0.7, -1, -0.2), "dedos": Vector3(-sg * 0.25, 0.75, 0.6), "palma": Vector3(-sg, 0, 0)}
				fist = 0.0
			"soltar":
				var wave := t * 12.4 + float(s) * 1.6
				g = {"pos": sh + Vector3(sg * (0.15 + 0.025 * sin(wave)) * u, -ln * 0.89, (0.18 + 0.045 * cos(wave)) * u),
					"polo": Vector3(sg * 0.42, 0, -1), "palma_no_alvo": false, "dedos": Vector3(0, -1, 0.50 + 0.35 * sin(wave - 0.5)),
					"palma": Vector3(-sg, 0, -0.2)}
				fist = 0.06 + 0.05 * cos(wave - 0.3)
			"pede":
				if good:
					var ac := sin(t * 9.0)
					g = {"pos": sh + B * Vector3(sg * (0.20 + 0.05 * ac), 0.98, 0.14 + 0.05 * ac).normalized() * ln * 0.95, "polo": Vector3(sg, -0.2, -0.4), "palma_no_alvo": false,
						"dedos": Vector3(sg * 0.12 * ac, 1, 0.12), "palma": Vector3(0, 0, 1)}
					fist = 0.02
			"aponta":
				if good:
					var ex := smoothstep(0.0, 0.28, t)
					var bate := 0.04 * sin(t * 8.0) * ex
					g = {"pos": sh + B * Vector3(sg * (0.30 + 0.10 * arc), 0.05 + bate, 0.95).normalized() * ln * lerpf(0.62, 0.96, ex), "polo": Vector3(sg * 0.5, -1, -0.2), "palma_no_alvo": false,
						"dedos": B * Vector3(sg * 0.22, 0.04 + bate * 2.0, 1), "palma": Vector3(-sg, -0.4, 0)}
					fist = 0.72
			"reclama":
				# palmas para cima, abertas dos lados: "o que foi isso?"
				var ab := 0.5 + 0.5 * sin(t * 4.2)
				g = {"pos": sh + B * Vector3(sg * (0.26 + 0.12 * ab), -0.24 + 0.05 * ab, 0.27) * u, "polo": Vector3(sg * 0.5, -1, -0.6), "palma_no_alvo": false,
					"dedos": B * Vector3(sg * 0.75, 0.05, 0.8), "palma": Vector3(0, 1, 0.1)}
				fist = 0.10
			"enxuga":
				if good:
					# o antebraço passa pela testa, de um lado ao outro
					var pa := smoothstep(0.10, 0.85, t)
					g = {"pos": P[Bn.CABECA] + Q[Bn.CABECA] * Vector3(sg * lerpf(-0.075, 0.095, pa) * u, 0.105 * u, 0.135 * u), "polo": Vector3(sg, 0.10, 0.45), "palma_no_alvo": false,
						"dedos": Q[Bn.CABECA] * Vector3(-sg, 0.12, 0.05), "palma": Q[Bn.CABECA] * Vector3(0, 0.1, -1)}
					fist = 0.35
			"pulinhos":
				g = {"pos": sh + Vector3(sg * 0.10 * u, (-0.27 + 0.04 * hop) * u, 0.20 * u), "polo": Vector3(sg * 0.4, -0.3, -1), "palma_no_alvo": false}
				fist = 0.6
			"alongar":
				var osh := P[Bn.BRACO_D if left else Bn.BRACO_E]
				if good:
					g = {"pos": osh + B * Vector3(-sg * 0.07 * u, -0.03 * u, 0.13 * u), "polo": Vector3(0, -1, 0.25), "palma_no_alvo": false}
				else:
					g = {"pos": mid + B * Vector3(-sg * 0.05 * u, -0.07 * u, 0.17 * u), "polo": Vector3(sg * 0.3, -1, 0), "palma_no_alvo": false}
			"peito":
				if good:
					# O contato é com os dedos fechados, não com o pulso dentro do tronco.
					var depth := float(body.get("L", {}).get("chest", 0.15 * u))
					var beat := 0.5 - 0.5 * cos(t * 11.0)
					var target := mid + B * Vector3(sg * 0.02 * u, -0.075 * u, depth + (0.063 + 0.070 * beat) * u)
					g = {"pos": target, "polo": B * Vector3(sg, -0.75, -0.15),
						"dedos": B * Vector3(-sg, 0.22, -0.1), "palma": B * Vector3(0, -0.15, -1)}
					fist = 1.0
		if custom:
			g = _presentation.hand(nm, t, sg, good, sh, mid, B, ln, u, float(body.get("L", {}).get("chest", 0.15 * u)) / u)
			fist = _presentation.grip
		if g.is_empty():
			continue
		# A reação não exige contato preciso. Resolva o gesto inteiro antes de
		# mesclar os ângulos, para o cotovelo também entrar e sair aos poucos.
		var upper := pose.q[a]
		var fore := pose.q[a + 1]
		var hand := pose.q[a + 2]
		_limb(a, g, 1.0, Q, P, true, left)
		if w < 1.0:
			pose.q[a] = _gesture(a, upper, w)
			pose.q[a + 1] = _gesture(a + 1, fore, w)
			pose.q[a + 2] = _gesture(a + 2, hand, w)
		_emo_grip[s] = fist
		_forma(s, nm, good, t)


## O formato da mão conta o gesto: quem explica junta os dedos e enumera, quem aponta estende só o indicador.
func _forma(s: int, nm: String, good: bool, t: float) -> void:
	var n := ""
	var k := 1.0
	match nm:
		"streamline", "salute", "welcome", "salute_team", "bow":
			n = "lamina"
		"receive", "chalk", "grapple":
			n = "concha"
			k = 0.68
		"explica":
			if good:
				var l: Array = [["pinca", "", "um", "", "ok", ""], ["", "um", "tres", "", "pinca", ""], ["concha", "", "pinca", "", "um", ""]][int(info.get("visual", info.get("semente", 0))) % 3]
				var c := fposmod(t / 1.15, l.size())
				n = l[int(c)]
				k = 0.92 * smoothstep(0.0, 0.16, fposmod(c, 1.0)) * (1.0 - smoothstep(0.82, 1.0, fposmod(c, 1.0)))
			else:
				n = "concha"
				k = 0.55
		"aponta":
			n = "um" if good else ""
		"legal", "paz", "shaka", "coracao":
			n = nm if good or nm == "coracao" else ""
		"silencio":
			n = "um" if good else ""
		"ouvido", "boca":
			n = "concha"
			k = 0.9
		"escudo":
			n = "pinca" if good else ""
			k = 0.85
		"medalha":
			n = "pinca" if good else ""
			k = 0.7
		"beijo":
			var c := fposmod(t, 1.9)
			n = "pinca" if good else ""
			k = 0.9 * (1.0 - smoothstep(0.42, 0.62, c) * (1.0 - smoothstep(1.55, 1.9, c)))
		"cruz":
			n = "pinca" if good and t < 1.6 else ""
			k = 0.8 * (1.0 - smoothstep(1.35, 1.6, t))
		"hino", "namaste", "reverencia", "aplauso":
			n = "lamina"
			k = 0.8 if nm != "aplauso" else 0.5
		"reclama":
			n = "garra"
			k = 0.55
		"rosto", "cabeca", "nuca", "placar":
			n = "concha" if not (nm == "placar" and not good) else ""
			k = 0.6
	emo_forma[s] = n
	emo_forca[s] = k


# ------------------------------------------------------------------ pancada e queda

## Uma pancada ou esbarrão: dir para onde empurra (mundo), k força (1 = soco forte), high altura (1 cabeça, 0 quadril),
## spin torção no eixo do corpo. O corpo cede e volta; não muda onde o atleta está.
func shove(dir: Vector3, k: float, high := 0.7, spin := 0.0) -> void:
	if not is_inside_tree():
		return
	flinch.hit(global_basis.inverse() * dir, k, high, spin)
	_push = dir.normalized() * k * 2.2
	_push_t = 0.0
	_push_height = clampf(high, 0.0, 1.0)
	face.blink()
	if k > 0.45:
		face.feel("dor", clampf(k, 0.4, 1.0), 0.25 + 0.35 * k)


## Um esbarrão baixo abre o braço do lado da queda antes que o corpo
## perca o apoio. Depois de um choque alto o cotovelo fecha em proteção.
## Só os braços livres recebem esse ajuste, sem arrastar um equipamento.
func _protect() -> void:
	var force := global_basis.inverse() * _push
	var u := _push_t / 0.145
	var load := u * u * exp(2.0 - 2.0 * u) * (1.0 - smoothstep(0.37, 0.60, _push_t))
	load *= minf(1.0, force.length() / 2.2) * (1.0 - emo_w) * (1.0 - overlay_w)
	var side := force.normalized().x
	for s in 2:
		if held[s] or grip[s] >= 0.75 or ik.has("mao_e" if s == 0 else "mao_d"):
			continue
		var sg := 1.0 if s == 0 else -1.0
		var sh := Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
		var k := load * (0.72 + 0.28 * side * sg)
		var open := k * (1.0 - 0.58 * _push_height)
		var lower := smoothstep(-0.25, 0.52, (pose.q[sh + 1] * Vector3.UP).y)
		var flex := Quaternion.IDENTITY.angle_to(pose.q[sh + 2])
		pose.q[sh] = Quaternion(Vector3.BACK, sg * k * 0.062) * pose.q[sh]
		pose.q[sh + 1] = Quaternion(Vector3.BACK, sg * open * 0.44 * lower) * pose.q[sh + 1]
		var protect := 0.28 * k * _push_height * (1.0 - smoothstep(1.58, 2.08, flex))
		pose.q[sh + 2] = pose.q[sh + 2] * Quaternion(Vector3.RIGHT, -protect)
		pose.q[sh + 3] = pose.q[sh + 3] * Quaternion(Vector3.BACK, -sg * open * 0.16)
		_balance_hand[s] = open


## Cai com física a partir de como está. push: empurrão no tronco (m/s, mundo); awake: 1 se protege com as mãos, 0 apagado.
func tumble(push: Vector3, awake := 1.0, before := PackedVector3Array(), elapsed := 0.0) -> void:
	if mode == 4:
		return
	var inv := global_basis.inverse()
	var f := fk(pose.hip * hip_h, pose.q[0])
	rag = Ragdoll.new()
	rag.awake = awake
	# O corpo já recebeu parte do contato na fase de apoio. A simulação
	# recebe o restante e o embalo real de cada membro, limitado nas pontas.
	var impulse := inv * Vector3(push.x, maxf(push.y, 0.0), push.z)
	if elapsed > 0.001 and before.size() == (f["P"] as PackedVector3Array).size():
		var now: PackedVector3Array = f["P"]
		before = before.duplicate()
		for i in before.size():
			var upper := i >= Bn.COLUNA and i <= Bn.MAO_D
			var v := ((now[i] - before[i]) / elapsed).limit_length(2.8 if upper else 2.0)
			before[i] = now[i] - v * elapsed * (0.62 if upper else 0.48)
		impulse *= 0.88
	rag.start(self, f["P"], f["Q"], before, elapsed, impulse)
	# Não reaplica o reflexo de antes da queda quando o atleta se levanta.
	flinch = Flinch.new()
	_rag_v = _nv
	_rag_yaw = global_rotation.y
	_rise = {}
	mode = 4
	_done = false
	_snap(0.10)
	layers = {}
	face.feel("dor", 1.0, 1.6)


## Distância do plano dos ombros à frente do peito deste corpo.
func _fundo_peito(u: float) -> float:
	return float(body.get("L", {}).get("chest", 0.15 * u))


func fallen() -> bool:
	return mode == 4


func _step_rag(dt: float) -> void:
	var gpos := global_position if is_inside_tree() else position
	var v := (gpos - _gpos_prev) / dt if dt > 0.0 and (gpos - _gpos_prev).length() < 1.0 else _rag_v
	var y := global_rotation.y if is_inside_tree() else rotation.y
	rag.step(dt, global_basis.inverse() * (v - _rag_v) if is_inside_tree() else Vector3.ZERO, wrapf(y - _rag_yaw, -PI, PI))
	_rag_v = v
	_rag_yaw = y
	rag.write(self, pose)
	_brace_hands()
	clip_t += dt
	if not _done and (rag.calm > 0.3 or rag.t > 2.5):
		_done = true
		clip_finished.emit("queda")


## Quando o braço ou a perna se esticam por completo, o plano do cotovelo ou
## do joelho pode inverter no solver. Limita só as rotações mais rápidas na
## imagem, sem mexer na trajetória física nem atrasar a chegada do quadril.
func _settle_fall(dt: float) -> void:
	if dt <= 0.0001 or dt > 0.090:
		return
	for b in range(1, Bn.MAIN):
		var angle := _fall_q[b].angle_to(pose.q[b])
		var limit := (13.0 if b <= Bn.CABECA else 21.0) * dt
		if angle > limit:
			pose.q[b] = _fall_q[b].slerp(pose.q[b], limit / angle).normalized()
	# Corrige a sola na pose exibida, inclusive no primeiro contato.
	var frame := fk(pose.hip * hip_h, pose.q[0])
	var points: PackedVector3Array = frame["P"]
	var floor_dy := 0.0
	for b: int in [Bn.PE_E, Bn.PE_D, Bn.DEDOS_PE_E, Bn.DEDOS_PE_D]:
		floor_dy = maxf(floor_dy, (gp[b] as Vector3).y - points[b].y)
	floor_dy = minf(0.085, floor_dy)
	pose.hip.y += floor_dy / hip_h
	# O solver termina no pulso. A ponta dos dedos também precisa de espaço,
	# inclusive ao empurrar o piso para se levantar.
	var rotations: Array[Quaternion] = frame["Q"]
	for s in 2:
		var wrist := Bn.MAO_E if s == 0 else Bn.MAO_D
		var height := points[wrist].y + floor_dy
		if held[s] or height > 0.25:
			continue
		var tip := Bn.finger(1 if s == 0 else -1, 2, 2)
		var axis := (gp[tip] as Vector3) - (gp[wrist] as Vector3)
		var finger := rotations[wrist] * axis.normalized()
		var slope := clampf((0.038 - height) / (axis.length() + 0.034), -1.0, 0.32)
		var angle := asin(slope) - asin(clampf(finger.y, -1.0, 1.0))
		var turn := finger.cross(Vector3.UP)
		if angle > 0.001 and turn.length_squared() > 0.00001:
			var roll := rotations[wrist - 1].inverse() * turn.normalized()
			var goal := Quaternion(roll.normalized(), minf(angle, 1.27)) * pose.q[wrist]
			var weight := minf(1.0, 1.48 / maxf(0.001, goal.angle_to(Quaternion.IDENTITY)))
			goal = Quaternion.IDENTITY.slerp(goal, weight)
			var rate := minf(1.0, dt * 21.0 / maxf(0.001, _fall_q[wrist].angle_to(goal)))
			pose.q[wrist] = _fall_q[wrist].slerp(goal, rate).normalized()
		var palm_tip := points[wrist] + rotations[wrist - 1] * (pose.q[wrist] * axis)
		_raise_limb(wrist - 2, points[wrist - 2], palm_tip, rotations[wrist - 3], 0.052 - floor_dy)
	for s in 2:
		var thigh := Bn.COXA_E if s == 0 else Bn.COXA_D
		var toe := Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D
		var lower := toe if points[toe].y < points[thigh + 2].y else thigh + 2
		_raise_limb(thigh, points[thigh], points[lower], rotations[0], (gp[lower] as Vector3).y - floor_dy)


## Em quedas laterais, a rotação amortecida pode atrasar a mão ou o pé
## em relação à colisão física. Gira o membro pelo ombro ou quadril até
## o apoio, sem alterar o ângulo do cotovelo nem o do joelho.
func _raise_limb(b: int, pivot: Vector3, end: Vector3, parent_q: Quaternion, floor_y: float) -> void:
	var up := global_basis.transposed().y.normalized()
	if end.dot(up) >= floor_y:
		return
	var arm := end - pivot
	var axis := arm.cross(up)
	if axis.length_squared() <= 0.00001:
		return
	var h := arm.length()
	var turn := asin(clampf((floor_y - pivot.dot(up)) / h, -1.0, 1.0)) - asin(clampf(arm.dot(up) / h, -1.0, 1.0))
	pose.q[b] = Quaternion((parent_q.inverse() * axis).normalized(), minf(turn, 0.82)) * pose.q[b]


## Proteção na aproximação do chão. A mão acompanha o antebraço e
## abre a palma sem virar o punho de uma vez nem interferir em uma pega.
func _brace_hands() -> void:
	if rag.awake <= 0.0:
		return
	var torso := pose.q[0] * pose.q[1] * pose.q[2]
	for s in 2:
		if held[s]:
			continue
		var w := (1.0 - smoothstep(0.055, 0.34, rag.p[Ragdoll.HA_E + s].y)) * rag.awake
		if w < 0.001:
			continue
		var hand := Bn.MAO_E if s == 0 else Bn.MAO_D
		var fore := torso * pose.q[hand - 3] * pose.q[hand - 2] * pose.q[hand - 1]
		var from := Vector3.LEFT if s == 0 else Vector3.RIGHT
		var to := (fore.inverse() * Vector3.DOWN).normalized()
		# Só prona até o limite do punho. Numa queda de costas, a lateral
		# da mão amortece a pancada onde a palma não alcança o piso.
		var angle := from.angle_to(to)
		if angle > 0.001 and angle < 2.88:
			w *= 1.0 - smoothstep(2.48, 2.88, angle)
			pose.q[hand] = Quaternion.IDENTITY.slerp(Quaternion(from, to), minf(1.0, 1.08 / angle) * w)


## Levanta do chão em dur segundos com movimento gravado: de bruços ou de costas, como o corpo parou.
func rise(dur: float) -> void:
	if mode != 4 or rag == null:
		return
	var up := rag.face_up()
	var head := (rag.p[Ragdoll.SH_E] + rag.p[Ragdoll.SH_D]) - (rag.p[Ragdoll.HI_E] + rag.p[Ragdoll.HI_D])
	rag = null
	_ergue(dur, up, head)


## Leva o atleta para outro ponto e outra frente sem mexer no corpo que se vê.
func muda_base(p: Vector3, y: float) -> void:
	# _carry transportará também as duas amostras de velocidade para
	# o novo referencial, mesmo se a bacia só mudou alguns centímetros.
	_rebase_pending = true
	var antes := transform
	position = p
	rotation = Vector3(0, y, 0)
	var d := transform.affine_inverse() * antes
	pose.hip = d * (pose.hip * hip_h) / hip_h
	pose.q[0] = (d.basis.orthonormalized().get_rotation_quaternion() * pose.q[0]).normalized()


## Levanta de qualquer pose deitada ou de joelhos, não só de uma queda física.
func ergue(dur: float) -> void:
	_ergue(dur, (pose.q[0] * Vector3(0, 0, 1)).y > -0.1, pose.q[0] * Vector3.UP)


func _ergue(dur: float, up: bool, head: Vector3) -> void:
	var c := "levantar_costas" if up else "levantar_brucos"
	var at := pose.hip
	play(c, {"blend": minf(0.45, dur * 0.4), "loop": false, "root": true, "speed": Clips.length(c) / maxf(dur, 0.3)})
	Clips.sample(c, 0.0, _tmp)
	var h0 := _tmp.q[0] * Vector3.UP
	var p0 := _tmp.hip
	Clips.sample(c, Clips.length(c), _tmp)
	var f1 := _tmp.q[0] * Vector3(0, 0, 1)
	var y0 := wrapf(atan2(head.x, head.z) - atan2(h0.x, h0.z), -PI, PI)
	var y1 := -atan2(f1.x, f1.z)
	_rise = {"y0": y0, "y1": y0 + wrapf(y1 - y0, -PI, PI), "at": Vector3(at.x, 0, at.z), "p0": Vector3(p0.x, 0, p0.z), "p1": Vector3(_tmp.hip.x, 0, _tmp.hip.z)}


## A levantada começa virada para onde o corpo caiu e termina de frente, no lugar do atleta.
func _step_rise() -> void:
	if mode != 0 or not clip.begins_with("levantar"):
		_rise = {}
		return
	var u := smoothstep(0.1, 0.95, clip_t / Clips.length(clip))
	var y := lerpf(float(_rise["y0"]), float(_rise["y1"]), u)
	var q := Quaternion(Vector3.UP, y)
	var off := ((_rise["at"] as Vector3) - Quaternion(Vector3.UP, float(_rise["y0"])) * (_rise["p0"] as Vector3)).lerp(-(Quaternion(Vector3.UP, float(_rise["y1"])) * (_rise["p1"] as Vector3)), u)
	var h := q * Vector3(pose.hip.x, 0, pose.hip.z) + off
	pose.hip = Vector3(h.x, pose.hip.y, h.z)
	pose.q[0] = q * pose.q[0]
	# quem se levanta sempre tem algo no chão: mão, joelho, quadril ou pé
	var P: PackedVector3Array = fk(pose.hip * hip_h, pose.q[0])["P"]
	var k := hip_h / 0.95
	var low := minf(P[0].y, minf(P[Bn.COXA_E].y, P[Bn.COXA_D].y)) - 0.11 * k
	for b: int in [Bn.MAO_E, Bn.MAO_D]:
		low = minf(low, P[b].y - 0.045 * k)
	for b: int in [Bn.CANELA_E, Bn.CANELA_D]:
		low = minf(low, P[b].y - 0.065 * k)
	for b: int in [Bn.PE_E, Bn.PE_D, Bn.DEDOS_PE_E, Bn.DEDOS_PE_D]:
		low = minf(low, P[b].y - (gp[b] as Vector3).y)
	pose.hip.y -= low / hip_h


## Uma emoção que passa pelo rosto (nomes em FaceRig.FEEL): intensidade e segundos.
func feel(n: String, k := 1.0, dur := 1.5) -> void:
	face.feel(n, k, dur)


## Fala um texto: a boca acompanha as sílabas.
func say(text: String) -> void:
	face.say(text)


## Troca de olhares no cumprimento e na cerimônia. O alvo é o par
## de olhos do outro atleta. O gesto não altera o alvo da modalidade.
func glance_at(other: Athlete, duration := 1.1) -> void:
	_glance = other
	_glance_left = duration


func _attention() -> Variant:
	if portrait_look != null:
		return portrait_look
	if _glance_left > 0.0:
		_glance_left = maxf(_glance_left - _adt, 0.0)
		if mode != 4 and is_instance_valid(_glance) and _glance.is_inside_tree() and _glance.is_visible_in_tree():
			return (_glance.bone_pos(Bn.OLHO_E) + _glance.bone_pos(Bn.OLHO_D)) * 0.5
		_glance_left = 0.0
	return look


## Rosto e esforço. Só trabalha para quem está perto da câmera: de longe ninguém vê um rosto.
func _face(target: Variant) -> void:
	var dt := _adt
	_exert(dt)
	var near := 0.0 if portrait_look != null else _cam_dist()
	if near > 26.0 and not _face_on:
		face.distant(dt + _face_owed)
		_face_owed = 0.0
		return
	_face_owed += dt
	_face_n += 1
	if near > 9.0 and _face_n % 3 != 0 and not _face_on:
		return
	_face_on = false
	# A cabeça segue o ponto filtrado, mas os olhos veem a bola antes.
	face.step(self, _face_owed, target)
	_face_owed = 0.0


## Mede quanto o corpo trabalha: velocidade pelo chão e giro de braços e pernas. Sobe na hora e solta aos poucos;
## o cansaço junta ao longo da prova e aparece na respiração, no suor e na postura.
func _exert(dt: float) -> void:
	if dt <= 0.0:
		return
	var sp := Vector2(_nv.x, _nv.z).length()
	var e := maxf(strain, 0.55 * smoothstep(3.0, 9.5, sp) + 0.75 * smoothstep(5.0, 15.0, inertia.work(dt)))
	strain = move_toward(strain, 0.0, dt * 1.6)      # quem faz força repete o pedido a cada quadro
	esforco = lerpf(esforco, e, 1.0 - exp(-dt * (5.0 if e > esforco else 1.1)))
	var endurance := float(fitness().endurance)
	cansaco = clampf(cansaco + dt * (esforco * esforco * 0.022 / endurance - 0.0022 * endurance), 0.0, 1.0)
	# Um pique já deixa um filme de suor, que evapora aos poucos na pausa.
	var heat := clampf(cansaco * 0.87 + 0.33 * smoothstep(0.25, 0.94, esforco), 0.0, 1.0)
	suor = move_toward(suor, heat, dt * (0.052 if heat > suor else 0.006))
	if absf(suor - _suor_was) > 0.02 or (suor == 0.0 and _suor_was > 0.0):
		_suor_was = suor
		for part: String in ["skin", "fur", "fios", "shoe"]:
			var m: ShaderMaterial = body.get(part)
			if m != null:
				m.set_shader_parameter("suor", suor)
		for m: ShaderMaterial in body.get("kits", []):
			m.set_shader_parameter("suor", suor)
	# O rosto cora no esforço curto, mesmo antes de começar a suar.
	var flush := clampf(cansaco * 0.7 + esforco * 0.3, 0.0, 1.0)
	if absf(flush - _flush_was) > 0.015 and body.has("skin"):
		_flush_was = flush
		(body["skin"] as ShaderMaterial).set_shader_parameter("esforco", flush)


static var _cam_f := -1
static var _cam_view := 0
static var _cam_p := Vector3.ZERO
static var _cam_ok := false
static var _cam_n: Camera3D = null
static var _cam_k := 1.0

## Distância até a câmera, já contando a lente: com lente longa o rosto aparece de longe.
func _cam_dist() -> float:
	if not is_inside_tree():
		return 0.0
	var f := Engine.get_process_frames()
	var view := get_viewport()
	if f != _cam_f or _cam_view != view.get_instance_id():
		_cam_f = f
		_cam_view = view.get_instance_id()
		var c := view.get_camera_3d()
		_cam_ok = c != null
		_cam_n = c
		if _cam_ok:
			_cam_p = c.global_position
			_cam_k = tan(deg_to_rad(c.fov) * 0.5) / 0.5
	return global_position.distance_to(_cam_p) * _cam_k if _cam_ok else 0.0


## Refaz o esqueleto da pose atual no lugar de agora, sem passar tempo (quem precisa da mão antes do fim do quadro).
func repose() -> void:
	for i in pose.q.size():
		pose.q[i] = pose.q[i].normalized()     # refeita muitas vezes sobre si mesma, a pose acumularia erro de conta
	var d := _adt
	_adt = 0.0
	_apply()
	_adt = d


static var ombros := true

## O movimento captado vem com a clavícula erguida de 20 a 30 graus mesmo com o braço solto: todos ficavam de ombro
## encolhido e pescoço enterrado. Aqui ela segue o ritmo de um ombro de verdade: quase parada até o braço passar de uns
## 45 graus, depois sobe um grau a cada quatro. O braço mantém a direção; mão que segura ou alcança algo mantém o lugar.
func _ombros() -> void:
	for s in 2:
		var o := Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
		var a := o + 1
		var r: Vector3 = (gp[a] as Vector3) - (gp[o] as Vector3)
		var L := r.length()
		var qo := pose.q[o]
		var c := (qo * r) / L
		var qa := qo * pose.q[a]
		var d := qa * ((gp[a + 1] as Vector3) - (gp[a] as Vector3))
		var braco := d.angle_to(Vector3.DOWN)
		var rest := asin(clampf(r.y / L, -1.0, 1.0))
		var tem := asin(clampf(c.y, -1.0, 1.0)) - rest
		var quer := 0.026 + 0.25 * maxf(0.0, braco - 0.78)
		quer = minf(quer, 0.56)
		# conserva um pouco do que foi captado: respiração, esforço e o encolher de ombros de propósito
		var novo := quer + clampf((tem - quer) * 0.17, -0.09, 0.12)
		if absf(novo - tem) < 0.004:
			continue
		var y := sin(clampf(novo + rest, -1.3, 1.3))
		var h := Vector2(c.x, c.z)
		if h.length() < 0.05:
			continue
		h = h.normalized() * sqrt(maxf(0.0, 1.0 - y * y))
		var c2 := Vector3(h.x, y, h.y)
		var qn := (Quaternion(c, c2) * qo).normalized() if c.dot(c2) < 0.999999 else qo
		pose.q[o] = qn
		pose.q[a] = (qn.inverse() * qa).normalized()
		# com a mão ocupada ou no alto, o braço compensa o que o ombro desceu
		var fixa := 1.0 if held[s] or (held[1 - s] and _perto_das_maos()) else smoothstep(1.15, 1.75, braco)
		if fixa > 0.0:
			_segura_mao(a, (qo * r - qn * r) * fixa, qn)


## As duas mãos no mesmo cabo (taco, remo, espingarda).
func _perto_das_maos() -> bool:
	return ik.has("mao_e") or ik.has("mao_d") or sk.get_bone_global_pose(Bn.MAO_E).origin.distance_squared_to(sk.get_bone_global_pose(Bn.MAO_D).origin) < 0.09


## Leva o punho por dw (no espaço do peito) dobrando ou esticando o cotovelo, com o ombro já no lugar novo.
func _segura_mao(a: int, dw: Vector3, clav: Quaternion) -> void:
	var Q: Array[Quaternion] = []
	Q.resize(19)
	var P := PackedVector3Array()
	P.resize(19)
	var par: int = Bn.PARENTS[a]
	Q[par] = clav
	Q[a] = clav * pose.q[a]
	Q[a + 1] = Q[a] * pose.q[a + 1]
	Q[a + 2] = Q[a + 1] * pose.q[a + 2]
	P[a] = Vector3.ZERO
	P[a + 1] = Q[a] * ((gp[a + 1] as Vector3) - (gp[a] as Vector3))
	P[a + 2] = P[a + 1] + Q[a + 1] * ((gp[a + 2] as Vector3) - (gp[a + 1] as Vector3))
	var mao := Q[a + 2]
	_leva(a, dw, Vector3.ZERO, Q, P)
	pose.q[a + 2] = (Q[a + 1].inverse() * mao).normalized()       # a mão continua virada para onde estava


static var desvia := true
var firme := false                  # mãos presas a um aparelho: o desvio da pele não tira a palma do lugar
var _dv_w := [Vector3.ZERO, Vector3.ZERO]        # desvio do punho em uso, por lado (espaço do atleta)
var _dv_e := [Vector3.ZERO, Vector3.ZERO]        # e do cotovelo

## Braço e mão não atravessam o tronco nem a coxa: quem entraria é levado até a pele, com o cotovelo abrindo para fora.
## O desvio cresce e some aos poucos, e o braço gira o mínimo, sem perder a torção do movimento gravado.
## Mão que segura equipamento fica como está, para não largar o taco.
func _desvia(f: Dictionary) -> void:
	var vol: Variant = body.get("L", {}).get("volume")
	if vol == null or mode == 4:
		return
	var u := hip_h / 0.95
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var k := 1.0 - exp(-_adt * 32.0) if _adt > 0.0 else 0.0
	for s in 2:
		var a := Bn.BRACO_E if s == 0 else Bn.BRACO_D
		var t := Vector3.ZERO
		var pe := Vector3.ZERO
		if not held[s]:
			var E := P[a + 1]
			var W := P[a + 2]
			var palma := Q[a + 2] * palm_local(s)
			for volta in 2:
				var pw := Volume.push(vol, gp, P, Q, W + t, Volume.PUNHO * u)
				var ph := Volume.push(vol, gp, P, Q, W + t + palma, Volume.PALMA * u)
				var pm := Volume.push(vol, gp, P, Q, (E + pe).lerp(W + t, 0.5), Volume.PUNHO * 1.15 * u, false)
				var d := pw if pw.length_squared() > ph.length_squared() else ph
				if pm.length_squared() > d.length_squared():
					d = pm
				var e := Volume.push(vol, gp, P, Q, E + pe, Volume.LADO * 0.7 * u, false) + pm * 0.5
				t += d
				pe += e
				if d.length_squared() + e.length_squared() < 0.000004:
					break
			# Mão que segura a bola não larga dela para fugir do tronco: o punho cede três centímetros e o cotovelo abre o resto.
			var pega: Dictionary = ik.get("mao_e" if s == 0 else "mao_d", {})
			if pega.has("alcance") and float(pega.get("w", 1.0)) > 0.95:
				t = t.limit_length(0.03)
		# grandes diferenças entram na hora em que a pose recomeça (corte, replay); as outras, em poucos quadros
		_dv_w[s] = (_dv_w[s] as Vector3).lerp(t, k)
		_dv_e[s] = (_dv_e[s] as Vector3).lerp(pe, k)
		if (_dv_w[s] as Vector3).length_squared() + (_dv_e[s] as Vector3).length_squared() > 0.0000005:
			_leva(a, _dv_w[s], _dv_e[s], Q, P)


var _passa := Vector2.ZERO           # altura extra do pé em balanço, por lado
var _dv_p := Vector3.ZERO            # quanto a perna livre está desviada da outra

## Uma canela não passa por dentro da outra no passo cruzado: a perna que está no ar abre o bastante para a de apoio.
func _separa(f: Dictionary, q0: Quaternion) -> void:
	var u := hip_h / 0.95
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var pts := Geometry3D.get_closest_points_between_segments(P[Bn.CANELA_E], P[Bn.PE_E], P[Bn.CANELA_D], P[Bn.PE_D])
	var v := (pts[0] as Vector3) - (pts[1] as Vector3)
	v.y = 0.0
	var d := v.length()
	var quer := Vector3.ZERO
	var folga := 0.108 * u
	if d < folga:
		var outward := q0 * Vector3.RIGHT
		outward.y = 0.0
		# A direção entre as duas canelas fica indefinida no ponto
		# de cruzamento. Conserva o lado por onde o pé estava passando.
		if d < 0.031 * u and _dv_p.length_squared() > 0.000225:
			outward = _dv_p.normalized()
		var dir := outward.lerp(v / maxf(d, 0.001), smoothstep(0.01 * u, 0.032 * u, d))
		quer = dir.normalized() * (folga - d)
	var rate := 45.0 if quer.length_squared() > _dv_p.length_squared() else 24.0
	_dv_p = _dv_p.lerp(quer, 1.0 - exp(-_adt * rate) if _adt > 0.0 else 0.0)
	if _dv_p.length_squared() < 0.0000005:
		return
	# a de apoio fica plantada; com as duas no ar, ou as duas no chão, cada uma cede metade
	var e := 0.5
	if bool(_lk_on[0]) != bool(_lk_on[1]):
		e = 0.0 if bool(_lk_on[0]) else 1.0
	# Uma batida marcada tem prioridade sobre o desvio lateral.
	if ik.has("pe_e") or ik.has("pe_d"):
		if ik.has("pe_e") and ik.has("pe_d"):
			return
		e = 0.0 if ik.has("pe_e") else 1.0
	if e > 0.0:
		_leva(Bn.COXA_E, _dv_p * e, Vector3.ZERO, Q, P)
	if e < 1.0:
		_leva(Bn.COXA_D, -_dv_p * (1.0 - e), Vector3.ZERO, Q, P)


## Desloca o punho por dw e abre o cotovelo por de, com o menor giro possível de cada osso.
func _leva(a: int, dw: Vector3, de: Vector3, Q: Array[Quaternion], P: PackedVector3Array) -> void:
	var b := a + 1
	var c := a + 2
	var S := P[a]
	var up := P[b] - S
	var lo := P[c] - P[b]
	var l1 := up.length()
	var l2 := lo.length()
	var to := P[c] + dw - S
	var dist := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9995)
	if dist < 0.02:
		return
	var dir := to.normalized()
	var pole := up + de * 1.5 + dw * 0.35
	pole -= dir * pole.dot(dir)
	# A projeção no plano novo pode trocar de lado ao passar pela
	# extensão. Transporta a dobra original com o deslocamento do
	# punho. O desvio da pele só precisa abrir um pouco o cotovelo,
	# mesmo junto à cabeça no arremesso. O punho continua no alvo.
	# No rolamento o antebraço se fecha contra a cabeça. Nessa
	# posição o eixo local cruza a direção do punho. Conservar o
	# plano de dobra capturado evita uma inversão durante a queda.
	if (a == Bn.BRACO_E or a == Bn.BRACO_D) and not (mode == 0 and clip == "rolar"):
		var bend := dir.cross(Q[a] * Vector3.LEFT)
		if bend.length_squared() > 0.01:
			bend = bend.normalized()
			var projected := pole.normalized()
			var trust := smoothstep(-0.25, 0.82, bend.dot(projected)) * smoothstep(0.0, 0.12 * l1, pole.length())
			pole = bend.lerp(projected, trust)
	if pole.length_squared() < 0.000004:
		return
	pole = pole.normalized()
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var elbow := S + dir * (l1 * ca) + pole * (l1 * sqrt(maxf(1.0 - ca * ca, 0.0)))
	var tip := S + dir * dist
	var n0 := up / l1
	var n1 := (elbow - S) / l1
	var m0 := lo / l2
	var m1 := (tip - elbow).normalized()
	if n0.dot(n1) < -0.95 or m0.dot(m1) < -0.95:
		return
	var r1 := Quaternion(n0, n1) if n0.dot(n1) < 0.9999999 else Quaternion.IDENTITY
	var r2 := Quaternion(m0, m1) if m0.dot(m1) < 0.9999999 else Quaternion.IDENTITY
	Q[a] = r1 * Q[a]
	Q[b] = r2 * Q[b]
	Q[c] = r2 * Q[c]
	P[b] = elbow
	P[c] = tip
	pose.q[a] = (Q[Bn.PARENTS[a]].inverse() * Q[a]).normalized()
	pose.q[b] = (Q[a].inverse() * Q[b]).normalized()
	if a == Bn.COXA_E or a == Bn.COXA_D:
		# o pé continua apontado para onde estava
		pose.q[c] = (Q[b].inverse() * r2.inverse() * Q[c]).normalized()


## Aplica pose, alvos e dedos no esqueleto.
func _apply() -> void:
	if ombros and _adt > 0.0 and mode != 4:
		_ombros()
	var hip := pose.hip * hip_h + hip_offset + dip + Vector3(0, _emo_lift, 0)
	var q0 := hip_turn * pose.q[0]
	var target: Variant = _attention()
	if target != null:
		_look_p = target if _look_w <= 0.0 else _look_p.lerp(target, 1.0 - exp(-_adt * 9.0))
	_look_w = move_toward(_look_w, 1.0 if target != null else 0.0, _adt * 3.5)
	if _look_w <= 0.0:
		_look_l = 0.0
		_look_speed = Vector2.ZERO
	if bola != Vector3.INF or float(_cor_w[0]) + float(_cor_w[1]) > 0.0:
		_maos_na_bola(hip, q0)
	if _adt > 0.0:
		_tronco_olha()
	if not ik.is_empty() or _look_w > 0.0:
		_solve_ik(hip, q0)
	# Depois de largar a bola, o braço ainda tem peso e volta à passada.
	for s in 2:
		if _reach[s] > 0.0 and not ik.has("mao_e" if s == 0 else "mao_d"):
			_blend_reach(s, false)
	hip = _plant(hip, q0)
	var detail := not lod or _cam_dist() < 38.0
	if desvia and not firme and detail and mode != 4:
		# O punho encontra a coxa já dobrada pelo apoio. Uma única
		# passagem de cinemática serve aos dois pares de membros.
		var post := fk(hip, q0)
		if mode == 1 or mode == 3 or (mode == 0 and STAND.has(clip)):
			_separa(post, q0)
		_desvia(post)
	if mode != 4 and _rise.is_empty() and is_inside_tree() and detail:
		acabamento.aplica(self, hip, q0, _adt)
	else:
		acabamento.esquece()
	sk.set_bone_pose_position(0, hip)
	sk.set_bone_pose_rotation(0, q0)
	for i in range(1, 19):
		sk.set_bone_pose_rotation(i, pose.q[i])
	_dedos_do_pe(q0)
	sk.set_bone_pose_rotation(28, pose.q[28])
	sk.set_bone_pose_rotation(29, pose.q[29])
	var perto := _cam_dist() < 11.0
	if _adt > 0.0 and (perto or maos.peso != Vector2.ZERO or emo_w > 0.0 or detail):
		maos.passo(self, [not held[0] and grip[0] < 0.75 and not ik.has("mao_e") and mode != 4, not held[1] and grip[1] < 0.75 and not ik.has("mao_d") and mode != 4], _adt, perto)
	for s in 2:
		var gs: float = grip[s] if _emo_grip[s] < 0.0 else lerpf(grip[s], _emo_grip[s], emo_w)
		var spread := 0.0
		if not held[s] and not ik.has("mao_e" if s == 0 else "mao_d") and grip[s] < 0.75:
			if _emo_grip[s] < 0.0 and overlay == "" and ((mode == 0 and clip in ["corrida", "corrida_leve"]) or (mode == 3 and _straight)):
				spread = -0.74 + 0.17 * manner.openness + 0.09 * (pose.q[Bn.BRACO_E if s == 0 else Bn.BRACO_D] * Vector3.DOWN).z
			elif mode == 0 and STAND.has(clip) and _emo_grip[s] < 0.0:
				spread = -1.0
			elif mode == 4 and rag != null:
				spread = rag.awake * (1.0 - smoothstep(0.09, 0.46, rag.p[Ragdoll.HA_E + s].y))
			elif mode == 1:
				spread = float(rig.get("open_hands", 0.0))
			elif mode == 3:
				spread = float(guard.get("open_hands", 0.0)) * _guard_now
			if _emo_grip[s] >= 0.0:
				spread = emo_w * (0.80 + 0.2 * manner.openness) if emo in ["aceno", "torcida"] else (0.22 * emo_w if emo == "aplauso" else 0.0)
			if _balance_hand[s] > 0.0:
				spread = lerpf(spread, 1.0, _balance_hand[s])
			if _adt > 0.0:
				spread = move_toward(_spread[s], spread, 9.0 * _adt)
			if spread != 0.0 and _emo_grip[s] < 0.0:
				gs = minf(gs, 0.05 + 0.18 * (1.0 - absf(spread)))
		var fist := smoothstep(0.45, 1.0, gs) * emo_w if not held[s] and _emo_grip[s] > 0.8 else 0.0
		var point := smoothstep(0.0, 0.7, emo_w) if (emo == "dedo" or emo == "cruz" and emo_t > 1.6) and _emo_grip[s] > 0.8 and not held[s] else 0.0
		if absf(_grip[s] - gs) > 0.01 or absf(_fist[s] - fist) > 0.01 or absf(_point[s] - point) > 0.01 or absf(_spread[s] - spread) > 0.001 or maos.mudou:
			_grip[s] = gs
			_fist[s] = fist
			_point[s] = point
			_spread[s] = spread
			_fingers(s, gs)
	_face(target)


## Quem olha para o lado não gira só o pescoço: primeiro vão os olhos, depois a cabeça e por último o peito, que fica com
## um quarto do giro. Vale para quem está de pé sem tarefa; a guarda e o gesto técnico têm o tronco deles.
func _tronco_olha() -> void:
	var livre: bool = mode == 0 and STAND.has(clip) and not flinch.on and _rise.is_empty() and overlay == ""
	var quer := Vector2.ZERO
	if livre and _look_w > 0.0:
		var total := Vector2(_look_angle.x + _tronco.x, _look_angle.y + _tronco.y) * _look_l
		quer.x = signf(total.x) * maxf(0.0, absf(total.x) - 0.16) * 0.40
		quer.y = clampf(total.y * 0.16, -0.10, 0.12)
		quer.x = clampf(quer.x, -0.42, 0.42)
	var y := 6.5 * manner.cadence
	var d := _tronco - quer
	var j := _tronco_v + d * y
	var e := exp(-y * _adt)
	_tronco = quer + (d + j * _adt) * e
	_tronco_v = (_tronco_v - j * y * _adt) * e
	if _tronco.length_squared() < 1e-7:
		return
	# a cintura cede um pouco, as costelas giram mais e o ombro do lado de fora desce
	pose.q[Bn.COLUNA] = pose.q[Bn.COLUNA] * Quaternion(Vector3.UP, _tronco.x * 0.36) * Quaternion(Vector3.RIGHT, _tronco.y * 0.4)
	pose.q[Bn.PEITO] = pose.q[Bn.PEITO] * Quaternion(Vector3.UP, _tronco.x * 0.64) * Quaternion(Vector3.BACK, -_tronco.x * 0.10) * Quaternion(Vector3.RIGHT, _tronco.y * 0.6)


## Os dedos do pé só dobram para cima o quanto o calcanhar está fora do chão. A captura traz o dedo erguido de quem estava na ponta
## do pé; quando o jogo assenta a sola, o tênis ficava com o bico virado para cima.
func _dedos_do_pe(q0: Quaternion) -> void:
	for s in 2:
		var pe := Bn.PE_E if s == 0 else Bn.PE_D
		var dedo := Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D
		var ergue := asin(clampf((pose.q[dedo] * Vector3.BACK).y, -1.0, 1.0))
		if ergue < 0.07:
			continue
		var sola := q0 * pose.q[pe - 2] * pose.q[pe - 1] * pose.q[pe] * Vector3.BACK
		var cabe := 0.07 + clampf(-asin(clampf(sola.y, -1.0, 1.0)), 0.0, 0.95)
		if ergue > cabe:
			pose.q[dedo] = Quaternion(Vector3.RIGHT, ergue - cabe) * pose.q[dedo]


func _clear_support() -> void:
	_fl = 0.0
	_fl_w = 0.0
	_drop = 0.0
	_brace = 0.0
	_knee_dt = Vector2.ZERO
	_heel_roll = Vector2.ZERO
	_passa = Vector2.ZERO
	_dv_p = Vector3.ZERO
	for s in 2:
		_lk_dr[s] = Vector3.ZERO
		_lk_prev[s] = Vector3.ZERO
		_lk_on[s] = false
		_lk_off[s] = Vector3.ZERO
		_lk_vel[s] = Vector3.ZERO
		_lk_sv[s] = Vector3.ZERO
		_lk_rt[s] = 1.0


## Trava o pé de apoio onde ele tocou o chão e solta quando o movimento o levanta, com o embalo que ele tinha: a
## diferença entre o ponto travado e o do movimento morre como mola, sem tranco no joelho.
## O ponto travado é a planta do pé (a base dos dedos), em volta da qual o pé rola do calcanhar à ponta.
## O quadril desce o quanto os ciclos gravados deixam o corpo flutuar (pé que nunca chega ao chão).
func _plant(hip: Vector3, q0: Quaternion) -> Vector3:
	var steps := mode == 3 and not _straight or mode == 5 and not _lance_no_ar
	var loco := (mode == 3 and _straight) or (mode == 0 and LOCO.has(clip) and not root_motion)
	var dt := _adt
	var gpos := global_position if is_inside_tree() else position
	if dt > 0.0:
		_nv = _nv.lerp((gpos - _gpos_prev) / dt, 1.0 - exp(-dt * 41.59)) if (gpos - _gpos_prev).length() < 1.0 else Vector3.ZERO
	_gpos_prev = gpos
	# Uma queda e uma levantada têm seu próprio apoio. Um pé que estava
	# travado na corrida não pode puxar o joelho durante a queda.
	if mode == 4 or not _rise.is_empty():
		_clear_support()
		return hip
	var nsp := Vector2(_nv.x, _nv.z).length()
	# outros movimentos gravados (gestos, chutes, espera) com o corpo sendo levado devagar pelo chão: o pé de apoio
	# também fica onde pisou e o atleta dá passinhos em vez de deslizar
	var other := mode == 0 and PLANT.has(clip) and not root_motion and nsp < 2.6 and (nsp > 0.5 or bool(_lk_on[0]) or bool(_lk_on[1]))
	var settling := inertia.on and (bool(_lk_on[0]) or bool(_lk_on[1])) and not steps
	_fl_w = move_toward(_fl_w, 1.0 if loco and foot_lock else 0.0, dt * 4.0)
	if not foot_lock or not is_inside_tree() or (not loco and not other and not settling and not steps and _fl_w <= 0.0 and _drop < 0.001 and _brace < 0.001 and (_lk_off[0] as Vector3).length_squared() < 1e-6 and (_lk_off[1] as Vector3).length_squared() < 1e-6):
		_lk_on[0] = false
		_lk_on[1] = false
		_knee_dt = Vector2.ZERO
		_heel_roll = Vector2.ZERO
		_passa = Vector2.ZERO
		_fl = 0.0
		_drop = 0.0
		_brace = 0.0
		return hip
	var u := hip_h / 0.95
	if not other:
		_acerta = -1
		_acerta_t = 0.0
	var sink := clampf(_fl, -0.03, 0.09) * _fl_w
	hip.y -= sink
	# Ao sair de um passo lateral, o joelho ainda está cedendo. A altura do
	# quadril segue o apoio em vez de saltar quando muda o modo de animação.
	_brace = lerpf(_brace, crouch * u if mode == 3 else 0.0, 1.0 - exp(-dt * 17.0))
	hip.y -= _brace + _drop
	var f := fk(hip, q0)
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var gt := global_transform
	var inv := gt.affine_inverse()
	var lowest := INF
	var down := _drop + _brace
	var touch := Vector4.ZERO
	if steps and mode == 3:
		var S := _acervo_era if _acervo_era != null else Steps.de("passos")
		touch = S.stat[int(_sf) + (S.count if _sm else 0)]
	elif steps:
		var c := 12 if not _lance_m else 13
		touch = Vector4(0, 0, Lance.dado(_lance, _lance_t, c), Lance.dado(_lance, _lance_t, 25 - c))
	var short := 0.0
	for s in 2:
		var left := s == 0
		var leg: int = Bn.COXA_E if left else Bn.COXA_D
		var toe: int = Bn.DEDOS_PE_E if left else Bn.DEDOS_PE_D
		# onde o movimento põe o pé, sem contar o que o quadril cedeu
		var nat := P[leg + 2] + Vector3(0, down, 0)
		var ball := P[toe] + Vector3(0, down, 0)
		var rest := (gp[toe] as Vector3).y
		# O atleta se inclina na curva e na freada. A quadra não inclina
		# com ele. Mede a sola no eixo vertical do mundo, com o plano de
		# apoio na origem local (também serve em pistas elevadas).
		var ankle_height := (gp[leg + 2] as Vector3).y
		var c := minf(nat.y - ankle_height, ball.y - rest)
		lowest = minf(lowest, c + sink)
		var sole := minf((gt.basis * nat).y - ankle_height, (gt.basis * ball).y - rest)
		if loco or steps:
			# Ao chegar de calcanhar o apoio está atrás do tornozelo.
			var rear := Q[leg + 2] * Vector3(0.0, -ankle_height, -0.053 * u)
			sole = minf(sole, (gt.basis * (nat + rear)).y)
		var floor_y := -sole / maxf(0.80, gt.basis.y.y)
		var ball_touch: Dictionary = ik.get("pe_e" if left else "pe_d", {})
		if not ball_touch.is_empty() and (mode != 3 or not ball_touch.has("toque")):
			_knee_dt[s] = 0.0
			_lk_on[s] = false
			_lk_off[s] = Vector3.ZERO
			_lk_vel[s] = Vector3.ZERO
			_lk_dr[s] = Vector3.ZERO
			_heel_roll[s] = 0.0
			_passa[s] = 0.0
			continue
		var o: Vector3 = _lk_off[s]
		var era: Vector3 = _lk_dr[s]
		if dt > 0.0:
			var vz := (ball.z - (_lk_prev[s] as Vector3).z) / dt
			var vl := Vector2(ball.x - (_lk_prev[s] as Vector3).x, ball.z - (_lk_prev[s] as Vector3).z).length() / dt
			_lk_prev[s] = ball
			var on := false
			# A captura indica o instante da pisada. Na transição entre clipes o
			# pé real pode chegar depois ou permanecer no chão um pouco mais.
			var contact := (touch.z if left else touch.w) > 0.5
			var low := (gt.basis * ball).y - rest
			var planted := low < 0.031 * u and vz < 0.55 and vl < nsp + 1.9
			if bool(_lk_on[s]):
				# o pé que chega andando freia no chão em vez de parar de estalo
				var sv: Vector3 = _lk_sv[s]
				if sv != Vector3.ZERO:
					_lk[s] = (_lk[s] as Vector3) + sv * dt
					sv *= exp(-dt * 95.0)
					_lk_sv[s] = sv if sv.length_squared() > 1e-4 else Vector3.ZERO
				var cur: Vector3 = inv * (_lk[s] as Vector3)
				var off := Vector3(cur.x - ball.x, 0, cur.z - ball.z)
				# solta quando o movimento levanta o pé, quando ele começa a voltar para a frente ou se esticaria demais
				if steps:
					var leaving := low > 0.072 * u or (not contact and low > 0.045 * u)
					on = not leaving and (contact or planted or (low < 0.036 * u and vl < nsp + 1.0)) and off.length() < 0.245 * u
				else:
					on = not (c > 0.05 * u or (loco and vz > 0.4) or (other and vl > 2.5) or off.length() > (0.24 if loco else 0.3) * u or not (loco or other or settling))
					# parou de pés juntos, cruzados ou longe da base: acerta um pé de cada vez, com um passinho
					if on and not loco and nsp < 0.35 and off.length() > 0.060 * u and _acerta < 0 and bool(_lk_on[1 - s]):
						_acerta_t += dt
						if _acerta_t > 0.16:
							_acerta = s
							_acerta_t = 0.0
							on = false
				if off.length() > 0.45:
					# o atleta foi levado para outro lugar: nada de esticar a perna atrás dele
					o = Vector3.ZERO
					_lk_vel[s] = Vector3.ZERO
					on = false
				elif on:
					# O apoio rola do calcanhar até o antepé. A compressão
					# vertical é amortecida e a sola não atravessa o piso.
					var settle := floor_y - (gt.basis.x.y * off.x + gt.basis.z.y * off.z) / maxf(0.8, gt.basis.y.y)
					off.y = maxf(settle - 0.002, lerpf(o.y, settle, 1.0 - exp(-dt * 61.0)))
					_lk_vel[s] = ((off - o) / dt).limit_length(7.0)
					o = off
				else:
					_lk_rt[s] = 0.0
			else:
				if _acerta == s and o.length() < 0.016 * u:
					_acerta = -1
				if steps:
					on = ((contact and low < 0.058 * u) or planted) and o.length() < 0.15 * u
				else:
					on = (loco and c < 0.03 * u and vz < -0.2) or (other and c < 0.03 * u and vl < 1.0 and _acerta != s)
				if on:
					# trava onde o pé está sendo desenhado, não onde o movimento o queria
					o.y = maxf(floor_y - 0.002, lerpf(o.y, floor_y, 1.0 - exp(-dt * 51.0)))
					var at := gt * (ball + o)
					var wv := (at - (_lk_dr[s] as Vector3)) / dt
					_lk[s] = at
					_lk_sv[s] = Vector3(wv.x, 0, wv.z).limit_length(0.14) if steps and era != Vector3.ZERO else Vector3.ZERO
			if ball_touch.has("toque"):
				on = false
			if not on:
				# mola amortecida: sai com a velocidade que o pé tinha em relação ao movimento
				var y := 23.0
				var j: Vector3 = (_lk_vel[s] as Vector3) + o * y
				var e := exp(-y * dt)
				o = (o + j * dt) * e
				_lk_vel[s] = ((_lk_vel[s] as Vector3) - j * y * dt) * e
				_lk_rt[s] = float(_lk_rt[s]) + dt
			_lk_on[s] = on
			_lk_off[s] = o
			_lk_dr[s] = gt * (ball + Vector3(o.x, 0, o.z))
		var lift := 0.0
		if not bool(_lk_on[s]):
			# o que ainda falta acertar vira um passinho, não um deslize
			var h := Vector2(o.x, o.z).length()
			lift = minf(h, 0.14) * 0.5 * smoothstep(0.0, 0.07, float(_lk_rt[s]))
			# No passo lateral, a sola já pode estar subindo por
			# causa da transferência de peso. Evita somar duas vezes
			# essa altura e soltá-la de uma vez ao travar a pisada.
			if steps and mode == 3:
				lift = maxf(0.0, lift - maxf(0.0, o.y - floor_y))
				lift *= smoothstep(0.04 * u, 0.21 * u, h)
			# nenhum pé entra no chão
			if steps or loco:
				lift += maxf(0.0, floor_y - 0.002 - (o.y + lift))
		if (steps or loco) and dt > 0.0 and not ball_touch.has("toque"):
			# Pé que cruza rente ao chão parece patinar: em balanço ele passa alguns centímetros acima, e desce para pisar.
			var agora := gt * (ball + o)
			var rente := 1.0 - smoothstep(0.02 * u, 0.075 * u, (gt.basis * (ball + o)).y - rest + lift)
			var anda := 0.0 if bool(_lk_on[s]) or era == Vector3.ZERO else smoothstep(0.7, 2.6, Vector2(agora.x - era.x, agora.z - era.z).length() / dt)
			var quer := (0.052 if steps else 0.037) * u * rente * anda * (1.0 if steps else smoothstep(0.020, 0.085, float(_lk_rt[s])))
			_passa[s] = lerpf(_passa[s], quer, 1.0 - exp(-dt * (30.0 if quer > _passa[s] else 20.0)))
		elif not (steps or loco) or ball_touch.has("toque"):
			_passa[s] = 0.0
		lift += _passa[s]
		var goal := nat + o + Vector3(0, lift, 0)
		if ball_touch.has("toque"):
			# O tornozelo entra na direção da bola, mantendo a dobra da passada.
			var foot := leg + 2
			var mix := float(ball_touch["w"])
			goal = goal.lerp(ball_touch["pos"], mix)
			# Na inversão de posse o alvo pode nascer atrás de um pé que
			# ainda avançava. Limita a viagem em relação à bacia, antes
			# de resolver o joelho e a sola. Os apoios ficam livres deste
			# ajuste, assim como as batidas marcadas de passe e chute.
			if dt > 0.0001 and dt <= 0.055 and inertia._n > 1 and mix < 1.0:
				var previous := P[leg] + q0 * _previous_reach(leg)
				goal = previous.move_toward(goal, dt * 14.0 * u)
			# O pé chega de ponta na corrida. Ao tocar, alinhe o solado com
			# o gramado sem apagar a abertura lateral do tornozelo.
			var heading := Q[foot] * Vector3.BACK
			var level := Quaternion(Vector3.UP,atan2(heading.x,heading.z))
			Q[foot] = Q[foot].slerp(level,smoothstep(0.02,0.92,mix))
			var offset := Q[foot] * ((gp[toe] as Vector3) - (gp[foot] as Vector3))
			goal.y = maxf(goal.y,rest - offset.y - 0.002)
		if (loco or steps) and ball_touch.is_empty() and dt > 0.0:
			goal = _roll_over(s, leg, toe, goal, Q, P, dt)
		elif dt > 0.0:
			_heel_roll[s] = 0.0
		if o.length_squared() > 1e-6 or lift > 1e-4 or down > 1e-4 or _heel_roll[s] > 0.0 or ball_touch.has("toque"):
			_nudge(leg, goal, Q, P)
		else:
			_knee_dt[s] = 0.0
		if (steps or loco) and ball_touch.is_empty():
			# O clipe descreve o giro do pé inteiro. A parte do solado
			# depois do metatarso ainda apoia enquanto o calcanhar sobe.
			var ankle := leg + 2
			var foot_basis := gt.basis * Basis(Q[ankle])
			var joint := gt.basis * P[ankle] + foot_basis * ((gp[toe] as Vector3) - (gp[ankle] as Vector3))
			if joint.y < rest + 0.10 * u:
				var rise := asin(clampf(foot_basis.z.y, -1.0, 1.0))
				var slope := asin(clampf((rest - joint.y) / (0.073 * u), -0.96, 0.96))
				var flex := pose.q[toe].get_euler()
				var load := 1.0 - smoothstep(0.006 * u, 0.035 * u, joint.y - rest)
				var roll := minf(flex.x, rise - slope)
				if rise < 0.0 and bool(_lk_on[s]):
					roll = lerpf(roll, minf(rise, rise - slope), load * 0.76)
				flex.x = clampf(roll, -0.92, 0.24)
				pose.q[toe] = Quaternion.from_euler(flex)
		if (steps or loco) and bool(_lk_on[s]):
			var L := ((gp[leg + 1] as Vector3) - (gp[leg] as Vector3)).length() + ((gp[leg + 2] as Vector3) - (gp[leg + 1] as Vector3)).length()
			var hz := Vector2(goal.x - P[leg].x, goal.z - P[leg].z).length()
			var top := goal.y + sqrt(maxf(L * L * 0.985 - hz * hz, 0.01))
			short = maxf(short, P[leg].y - top)
	if dt > 0.0:
		_drop = clampf(_drop + (short * (1.0 - exp(-dt * 25.0)) if short > 0.0 else -_drop * (1.0 - exp(-dt * 7.0))), 0.0, 0.090 * u)
	# o chão do ciclo: o ponto mais baixo dos pés no último passo (sobe devagar, desce na hora)
	if dt > 0.0 and loco:
		_fl = minf(_fl + dt * 0.025, lowest) if _fl_w > 0.01 else lowest
	_sink = sink
	return hip


func _fingers(s: int, g: float) -> void:
	HandPose.apply(sk, body["L"]["phalanges"], s, g, _spread[s], _fist[s], _point[s], maos.forma[s], maos.peso[s], maos.vivo)


# ------------------------------------------------------------------ cinemática

## Giro e posição globais (no espaço do atleta) dos ossos principais da pose atual.
func fk(hip: Vector3, q0: Quaternion) -> Dictionary:
	var Q: Array[Quaternion] = []
	var P := PackedVector3Array()
	Q.resize(30)
	P.resize(30)
	Q[0] = q0
	P[0] = hip
	for i in range(1, 19):
		var p: int = Bn.PARENTS[i]
		Q[i] = Q[p] * pose.q[i]
		P[i] = P[p] + Q[p] * ((gp[i] as Vector3) - (gp[p] as Vector3))
	for i: int in [28, 29]:
		var p2: int = Bn.PARENTS[i]
		Q[i] = Q[p2] * pose.q[i]
		P[i] = P[p2] + Q[p2] * ((gp[i] as Vector3) - (gp[p2] as Vector3))
	return {"Q": Q, "P": P}


## Posição (mundo) de um osso no quadro desenhado.
func bone_pos(b: int) -> Vector3:
	return (global_transform if is_inside_tree() else Mount.world(self)) * sk.get_bone_global_pose(b).origin


## A mesma posição, no espaço do atleta.
func bone_pos_local(b: int) -> Vector3:
	return sk.transform * sk.get_bone_global_pose(b).origin


func bone_xf(b: int) -> Transform3D:
	return (global_transform if is_inside_tree() else Mount.world(self)) * sk.get_bone_global_pose(b)


## O ponto de apoio embaixo do osso, com o recuo do calcanhar e o avanço
## da polpa dos dedos. A planta do pé acompanha a rotação da articulação.
## A altura de descanso vem do próprio molde, antes de o piso ceder.
func sole_point(side: int, forefoot: bool) -> Vector3:
	var b := Bn.DEDOS_PE_E + side if forefoot else (Bn.PE_E if side == 0 else Bn.PE_D)
	var reach := (0.033 if forefoot else -0.024) * height() / 1.75
	return bone_xf(b) * Vector3(0.0, -(gp[b] as Vector3).y, reach)


## A superfície móvel desloca o desenho inteiro, sem mover os ossos que
## informam o próximo contato. Evita realimentar o afundamento a cada quadro.
func cushion_contact(depth: float, pressure: Vector4) -> void:
	var mesh := body.get("mesh") as MeshInstance3D
	if mesh == null:
		return
	mesh.position.y = -clampf(depth, 0.0, 0.018)
	var prev: Vector4 = body.get("mat_load", Vector4.ZERO)
	if prev.distance_squared_to(pressure) > 0.0001 or pressure == Vector4.ZERO and prev != Vector4.ZERO:
		body["mat_load"] = pressure
		(body["skin"] as ShaderMaterial).set_shader_parameter("mat_load", pressure)


## Centro da palma no mundo. s: 0 esquerda, 1 direita.
func palm(s: int) -> Vector3:
	var b := Bn.MAO_E if s == 0 else Bn.MAO_D
	var t := bone_xf(b)
	return t * palm_local(s)


func palm_local(s: int) -> Vector3:
	var b := Bn.MAO_E if s == 0 else Bn.MAO_D
	var f := Bn.finger(1 if s == 0 else -1, 2, 0)
	var d := (gp[f] as Vector3) - (gp[b] as Vector3)
	return d * 0.9 + Vector3((-0.03 if s == 0 else 0.03), 0, 0)


static func _basis_from(d: Vector3, h: Vector3) -> Basis:
	var x := d.normalized()
	var y := (h - x * h.dot(x))
	if y.length_squared() < 1e-8:
		y = x.cross(Vector3(0.31, 0.52, 0.79))
	y = y.normalized()
	return Basis(x, y, x.cross(y))


## Os olhos chegam antes. O pescoço inicia o giro, e o queixo compensa
## a inclinação do tronco. A bola alta não exige a mesma amplitude de
## uma troca de olhar lateral. Atrás da nuca, retoma a postura da prova.
func _track_head(chest: Quaternion, delta: Vector3) -> void:
	var d := chest.inverse() * delta.normalized()
	var front := Vector3.BACK.angle_to(d)
	var weight := smoothstep(0.0, 1.0, _look_w) * (1.0 - smoothstep(1.61, 2.18, front))
	weight *= smoothstep(0.015, 0.16, delta.length())
	if flinch.on:
		weight *= smoothstep(0.04, 0.37, _push_t)
	var pitch := clampf(-asin(clampf(d.y, -1.0, 1.0)), -0.73, 0.84)
	# No retrato o queixo desce um pouco e os olhos encontram a lente.
	if _portrait_pose and portrait_look != null:
		pitch += 0.069
	var yaw := clampf(atan2(d.x, d.z), -1.13, 1.13) * (1.0 - smoothstep(0.91, 1.0, absf(d.y)))
	var goal := Vector2(yaw, pitch).limit_length(1.18)
	if _look_l <= 0.0:
		_look_angle = goal
		_look_speed = Vector2.ZERO
	var omega := 21.0 * manner.cadence
	var error := _look_angle - goal
	var velocity := _look_speed + omega * error
	var decay := exp(-omega * _adt)
	var change := goal + (error + velocity * _adt) * decay - _look_angle
	_look_angle += change.limit_length(6.25 * _adt)
	_look_speed = ((_look_speed - omega * velocity * _adt) * decay).limit_length(6.25)
	_look_l = move_toward(_look_l, weight, _adt * 4.5)
	var turn := Quaternion(Vector3.UP, _look_angle.x)
	var aim := turn * Quaternion(Vector3.RIGHT, _look_angle.y)
	var axis := global_basis * (chest * aim * Vector3.RIGHT)
	var bank := clampf(-asin(clampf(axis.y, -1.0, 1.0)) * 0.62, -0.20, 0.20)
	var neck := Quaternion(Vector3.UP, _look_angle.x * 0.57) * Quaternion(Vector3.RIGHT, _look_angle.y * 0.35)
	var head := neck.inverse() * aim * Quaternion(Vector3.BACK, bank)
	pose.q[Bn.PESCOCO] = pose.q[Bn.PESCOCO].slerp(neck, _look_l)
	pose.q[Bn.CABECA] = pose.q[Bn.CABECA].slerp(head, _look_l)


func _solve_ik(hip: Vector3, q0: Quaternion) -> void:
	var f := fk(hip, q0)
	var Q: Array[Quaternion] = f["Q"]
	var P: PackedVector3Array = f["P"]
	if _look_w > 0.0 and mode != 4 and _rise.is_empty():
		var target := global_transform.affine_inverse() * _look_p
		_track_head(Q[Bn.PEITO], target - P[Bn.CABECA])
	for key: String in ik:
		var g: Dictionary = ik[key]
		var w := float(g.get("w", 1.0))
		if w <= 0.001 or (g.has("toque") and mode == 3 and foot_lock):
			if g.has("alcance"):
				var side := 0 if key == "mao_e" else 1
				if _reach[side] > 0.0:
					_blend_reach(side, false)
			continue
		var arm := key.begins_with("mao")
		var left := key.ends_with("_e")
		var a: int = (Bn.BRACO_E if left else Bn.BRACO_D) if arm else (Bn.COXA_E if left else Bn.COXA_D)
		if arm and g.has("alcance"):
			var side := 0 if left else 1
			var start := [pose.q[a], pose.q[a + 1], pose.q[a + 2]]
			_limb(a, _mao_continua(side, g), w, Q, P, arm, left, true)
			_reach_pose[side] = [pose.q[a], pose.q[a + 1], pose.q[a + 2]]
			for i in 3:
				pose.q[a + i] = start[i]
			_blend_reach(side, true, w)
		else:
			if arm:
				_reach[0 if left else 1] = 0.0
			_limb(a, g, w, Q, P, arm, left, true)


## Quando a jogada troca o alvo da mão de um quadro para o outro (do drible para o arremesso, do passe para a recepção), o
## alvo pula meio metro. A mão parte de onde estava, com a velocidade que tinha, e alcança o alvo novo em uns 0,12 s.
func _mao_continua(s: int, g: Dictionary) -> Dictionary:
	var alvo: Vector3 = g["pos"]
	if _adt <= 0.0:
		if _alvo_d[s] == Vector3.ZERO:
			return g
	elif _reach[s] <= 0.0 or _adt > 0.05:
		_alvo_d[s] = Vector3.ZERO
		_alvo_dv[s] = Vector3.ZERO
		_alvo_v[s] = Vector3.ZERO
	else:
		var v := (alvo - (_alvo[s] as Vector3)) / _adt
		var pulou: bool = int(_alvo_pulo[s]) == 0 and (v - (_alvo_v[s] as Vector3)).length() * _adt > 0.05
		# logo depois de um salto, a velocidade nova vale: comparar com a de antes dele prenderia a mão no meio do caminho
		_alvo_pulo[s] = 1 if pulou else 0
		if pulou:
			_alvo_d[s] = (_alvo[s] as Vector3) + (_alvo_d[s] as Vector3) + (_alvo_v[s] as Vector3) * _adt - alvo
			v = _alvo_v[s]
		if (_alvo_d[s] as Vector3) != Vector3.ZERO:
			var y := 27.0
			var j: Vector3 = (_alvo_dv[s] as Vector3) + (_alvo_d[s] as Vector3) * y
			var e := exp(-y * _adt)
			_alvo_d[s] = ((_alvo_d[s] as Vector3) + j * _adt) * e
			_alvo_dv[s] = ((_alvo_dv[s] as Vector3) - j * y * _adt) * e
			if (_alvo_d[s] as Vector3).length_squared() < 1e-6:
				_alvo_d[s] = Vector3.ZERO
				_alvo_dv[s] = Vector3.ZERO
		_alvo_v[s] = v.limit_length(9.0)
	if _adt > 0.0:
		_alvo[s] = alvo
	if _alvo_d[s] == Vector3.ZERO:
		return g
	var o := g.duplicate()
	o["pos"] = alvo + (_alvo_d[s] as Vector3)
	return o


## Aproximação e soltura da bola. Só afeta a condução, nunca uma pegada rígida.
func _blend_reach(s: int, active: bool, weight := 0.0) -> void:
	_reach[s] = move_toward(_reach[s], 1.0 if active else 0.0, _adt / (0.085 if active else 0.115))
	var u := smoothstep(0.0, 1.0, _reach[s])
	var a := Bn.BRACO_E if s == 0 else Bn.BRACO_D
	for i in 3:
		var desired := pose.q[a + i].slerp(_reach_pose[s][i], u)
		# Trocar de marcação para recepção pode levar a direção
		# do ombro de um lado para o outro. O alcance parcial
		# desacelera a troca, sem atrasar o fechamento na bola.
		if i < 2 and active and weight < 0.95 and _adt > 0.0001 and _adt < 0.055 and inertia._n > 1:
			var last := sk.get_bone_pose_rotation(a + i)
			var angle := last.angle_to(desired)
			var speed := lerpf(17.0, 40.0, smoothstep(0.58, 0.95, weight))
			if angle > speed * _adt:
				desired = last.slerp(desired, speed * _adt / angle)
		pose.q[a + i] = desired.normalized()


## No fim da impulsão o calcanhar sobe antes da ponta. Se a perna
## esticasse por completo, os últimos milímetros inverteriam a velocidade
## do joelho. O giro em volta da planta fornece a extensão que falta,
## mantendo o apoio fixo mesmo no passo lateral ou na saída de uma curva.
func _roll_over(side: int, leg: int, toe: int, goal: Vector3, Q: Array[Quaternion], P: PackedVector3Array, dt: float) -> Vector3:
	var ankle := leg + 2
	var pivot := (gp[toe] as Vector3) - (gp[ankle] as Vector3)
	var foot := Q[ankle]
	var angle := 0.0
	if _lk_on[side]:
		var reach := goal - P[leg]
		var length := reach.length()
		var shortage := length - float(body["L"]["leg"]) * 0.987
		if shortage > 0.0:
			# Braço de alavanca projetado sobre a direção da perna.
			var lever := reach.dot(foot * Vector3.RIGHT.cross(pivot)) / length
			var available := clampf(0.76 - pose.q[ankle].get_euler().x, 0.0, 0.39)
			angle = clampf(shortage / maxf(0.075, lever), 0.0, available) * smoothstep(0.0, 0.075, lever)
	var roll := lerpf(_heel_roll[side], angle, 1.0 - exp(-dt * (26.0 if angle > 0.0 else 16.0)))
	if roll <= 0.0001:
		_heel_roll[side] = 0.0
		return goal
	_heel_roll[side] = roll
	var bent := foot * Quaternion(Vector3.RIGHT, roll)
	Q[ankle] = bent
	return goal + foot * pivot - bent * pivot


## Leva o tornozelo a um ponto perto de onde ele já está, mexendo o mínimo: dobra ou estica o joelho no eixo que ele já
## tem e gira a perna inteira até o alvo. Não refaz o plano do joelho, então perna quase esticada não gira sobre si.
func _nudge(a: int, goal: Vector3, Q: Array[Quaternion], P: PackedVector3Array) -> void:
	var b := a + 1
	var c := a + 2
	var S := P[a]
	var up := P[b] - S
	var lo := P[c] - P[b]
	var l1 := up.length()
	var l2 := lo.length()
	var full := (l1 + l2) * 0.9995
	var to := goal - S
	var dist := to.length()
	if dist < 0.05:
		return
	var soft := full * (0.017 if mode == 3 else 0.012)
	if dist > full - soft:
		dist = full - soft * exp(-(dist - full + soft) / soft)
	dist = maxf(dist, absf(l1 - l2) + 0.02)
	var now := acos(clampf(up.dot(lo) / (l1 * l2), -1.0, 1.0))
	var want := acos(clampf((dist * dist - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
	# Ao tirar o pé do chão, poucos milímetros de correção podem dobrar
	# o joelho depressa demais. Suaviza a aceleração da dobra no balanço,
	# antes de apontar a perna para o alvo. Na mudança de direção,
	# o ajuste da perna de apoio não pode deslocar o pé mais que 4 mm.
	var side := 0 if a == Bn.COXA_E else 1
	var last_dt := _knee_dt[side]
	if _adt > 0.0001 and _adt <= 0.055:
		var speed := 0.0
		if last_dt > 0.0:
			var v := (want - _knee[side]) / _adt
			if not _lk_on[side] or mode == 3 or mode == 0 or mode == 5:
				var change := v - _knee_speed[side]
				var limit := 520.0 * 0.5 * (_adt + last_dt)
				var excess := change - clampf(change, -limit, limit)
				if absf(excess) > 0.0001:
					# A velocidade do último quadro pode ter o sentido
					# contrário ao da flexão atual. Extrapolá-la até o
					# próximo passo faria a canela ultrapassar o gesto
					# e voltar de uma só vez, inclusive na extensão.
					var sprint := (mode == 0 and LOCO.has(clip)) or (mode == 3 and _straight)
					var decay := exp(-_adt * (36.0 if sprint else 25.0))
					var adjust := clampf(-excess * _adt * decay, -0.23, 0.23)
					if sprint and adjust * v >= 0.0:
						adjust = clampf(adjust, -0.024, 0.024)
					if _lk_on[side]:
						var edge := dist - signf(adjust) * 0.004
						var angle := acos(clampf((edge * edge - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
						adjust = signf(adjust) * minf(absf(adjust), absf(angle - want))
					want = clampf(want + adjust, 0.032, PI)
			speed = (want - _knee[side]) / _adt
		_knee[side] = want
		_knee_speed[side] = speed
		_knee_dt[side] = _adt
	else:
		_knee_dt[side] = 0.0
	# Perto da extensão total, o produto vetorial perde a direção,
	# inclusive invertendo o joelho. Conserva o eixo anatômico nesse limite.
	var axis := Q[a] * Vector3.RIGHT
	var plane := up.cross(lo) / (l1 * l2)
	var ax := axis.lerp(plane.normalized(), smoothstep(0.04, 0.24, plane.dot(axis))).normalized()
	var bend := Quaternion(ax, want - now)
	var tip := up + bend * lo
	var d0 := tip.normalized()
	var d1 := to.normalized()
	var ar := Quaternion.IDENTITY
	if d0.dot(d1) < 0.9999999:
		ar = Quaternion(d0, d1)
	Q[a] = ar * Q[a]
	Q[b] = ar * bend * Q[b]
	P[b] = S + ar * up
	P[c] = S + ar * tip
	pose.q[a] = Q[Bn.PARENTS[a]].inverse() * Q[a]
	pose.q[b] = Q[a].inverse() * Q[b]
	pose.q[c] = Q[b].inverse() * Q[c]


## Pernas em mergulho e recuperação. O joelho flexiona em um só plano.
## Calcula o ângulo da canela pela altura do pé, sem inverter a sola ao
## passar pela vertical. O chão restringe o joelho, o calcanhar e os dedos.
func _floor_leg(p: Pose, side: int, key: Vector3) -> void:
	var leg := Bn.COXA_E if side == 0 else Bn.COXA_D
	var toe := Bn.DEDOS_PE_E if side == 0 else Bn.DEDOS_PE_D
	var ra: Vector3 = gp[leg + 1] - gp[leg]
	var rb: Vector3 = gp[leg + 2] - gp[leg + 1]
	var u := hip_h / 0.95
	var hip: float = p.hip.y * hip_h + (p.q[0] * (gp[leg] - gp[0])).y
	var lower := acos(clampf((hip - 0.076 * u) / ra.length(), 0.0, 1.0))
	var thigh := deg_to_rad(key.x)
	if absf(thigh) < lower:
		thigh = -lower if thigh < 0.0 else lower
	var knee: float = hip - ra.length() * cos(thigh)
	var stretch := clampf(key.z, 0.0, 1.0)
	var yaw := (1.0 if side == 0 else -1.0) * lerpf(0.085, -0.095, stretch)
	var align := Quaternion(Vector3.UP, yaw)
	var upper := align * Quaternion(Vector3.RIGHT, thigh) * Quaternion(ra.normalized(), Vector3.DOWN)
	var heel := Vector3(0.0, -(gp[leg + 2] as Vector3).y, -0.048 * u)
	var tip := (gp[toe] as Vector3) - (gp[leg + 2] as Vector3) + Vector3(0, -0.019, 0.067) * u
	var height := key.y * u
	var shin: Quaternion
	var foot: Quaternion
	for i in 4:
		var angle := acos(clampf((knee - height) / rb.length(), -1.0, 1.0))
		angle = clampf(angle, thigh + 0.065, thigh + 2.44)
		shin = align * Quaternion(Vector3.RIGHT, angle) * Quaternion(rb.normalized(), Vector3.DOWN)
		var pitch := lerpf(maxf(-angle, -0.49), 0.89, stretch)
		foot = align * Quaternion(Vector3.RIGHT, angle + pitch)
		var needed := 0.005 * u - minf((foot * tip).y, (foot * heel).y)
		if needed <= height + 0.0005:
			break
		height = needed
	p.q[leg] = p.q[0].inverse() * upper
	p.q[leg + 1] = upper.inverse() * shin
	p.q[leg + 2] = shin.inverse() * foot


## Flexão e desvio do punho são independentes. A pronação é resolvida
## no antebraço antes de limitar o giro restante.
static func _wrist(q: Quaternion, fist := false) -> Quaternion:
	var v := q.get_euler()
	var arc := Vector2(v.x / 0.52, v.z / 1.13).limit_length(0.37 if fist else 1.0)
	return Quaternion.from_euler(Vector3(arc.x * 0.52, clampf(v.y, -0.32, 0.32), arc.y * 1.13))


## Ajuste depois que os dois lutadores já assumiram suas poses. Inclui a
## distância entre o pulso e a superfície da luva ou a palma. O contato
## não alonga os ossos e nunca dispara um segundo passo de animação.
func hand_contact(side: int, target: Vector3, elbow_dir: Vector3, palm_dir: Vector3, weight: float, glove := false) -> void:
	if weight <= 0.001 or not target.is_finite():
		return
	var left := side == 0
	var arm := Bn.BRACO_E if left else Bn.BRACO_D
	var wrist := arm + 2
	var middle: Vector3 = gp[Bn.finger(1 if left else -1, 2, 0)] - gp[wrist]
	var depth := middle.length() * 0.9
	var offset := 0.03
	if glove:
		# Mesmo acolchoamento e escala de Gear.boxing_pair().
		depth = middle.length() * 0.86 + 0.088 * clampf(middle.length() / 0.11, 0.92, 1.13)
		offset = 0.0
	var inv := global_transform.affine_inverse()
	var normal := (inv.basis * palm_dir).normalized()
	var f := fk(sk.get_bone_pose_position(0), sk.get_bone_pose_rotation(0))
	var origin: Vector3 = f.P[arm]
	var to := inv * target - normal * offset - origin
	var l1 := (gp[arm + 1] as Vector3).distance_to(gp[arm])
	var l2 := (gp[wrist] as Vector3).distance_to(gp[arm + 1]) + depth
	var dist := clampf(to.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	var dir := to.normalized()
	var pole := (inv.basis * elbow_dir).slide(dir).normalized()
	var reach := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
	var joint := dir * reach + pole * sqrt(maxf(0.0, l1 * l1 - reach * reach))
	var forward := (dir * dist - joint).normalized()
	var goal := {"pos": origin + dir * dist - forward * depth, "polo": joint,
		"dedos": forward, "palma": normal, "bounded": true, "palma_no_alvo": false}
	if glove:
		goal["luva"] = true
	var start := [pose.q[arm], pose.q[arm + 1], pose.q[wrist]]
	_limb(arm, goal, 1.0, f.Q, f.P, true, left)
	if not glove:
		# A trava do punho pode deslocar a palma em relação à manga.
		# Corrige apenas a posição do pulso, mantendo a mesma trava.
		var palm_at: Vector3 = f.P[wrist] + f.Q[wrist] * palm_local(side)
		var correction := (inv * target - palm_at).limit_length(0.05)
		if correction.length_squared() > 0.000025:
			goal["pos"] = f.P[wrist] + correction
			_limb(arm, goal, 1.0, f.Q, f.P, true, left)
	for i in 3:
		pose.q[arm + i] = (start[i] as Quaternion).slerp(pose.q[arm + i], weight)
		sk.set_bone_pose_rotation(arm + i, pose.q[arm + i])


## Vetor até o punho/tornozelo no espaço do pai, na última pose visível.
## Inclui o apoio e a correção da pele, ausentes na pose base de Inertia.
func _previous_reach(a: int) -> Vector3:
	var upper: Vector3 = gp[a + 1] - gp[a]
	var lower: Vector3 = gp[a + 2] - gp[a + 1]
	return sk.get_bone_pose_rotation(a) * (upper + sk.get_bone_pose_rotation(a + 1) * lower)


## Dois ossos até o alvo. Dobra: cotovelo e joelho com o eixo certo do corpo.
func _limb(a: int, g: Dictionary, w: float, Q: Array[Quaternion], P: PackedVector3Array, arm: bool, left: bool, dynamic := false) -> void:
	var b := a + 1
	var c := a + 2
	var par: int = Bn.PARENTS[a]
	var ra: Vector3 = (gp[b] as Vector3) - (gp[a] as Vector3)
	var rb: Vector3 = (gp[c] as Vector3) - (gp[b] as Vector3)
	var l1 := ra.length()
	var l2 := rb.length()
	var S := P[a]
	var T: Vector3 = g["pos"]
	var moving := dynamic and _adt > 0.0001 and _adt < 0.075 and inertia._n > 1
	var hand_q: Quaternion
	var has_hand := g.has("dedos")
	if has_hand:
		# orientação pedida da mão (ou do pé): para onde os dedos apontam e para onde a palma olha
		var rf: Vector3
		var rn: Vector3
		if arm:
			# A raquete usa o eixo da empunhadura de hold(). A falange
			# média não é paralela a esse eixo em todas as mãos. Usá-la
			# como referência desloca o centro das cordas vários centímetros.
			if held[0 if left else 1] and has_meta("raquete"):
				rf = Vector3.DOWN
			else:
				rf = (gp[Bn.finger(1 if left else -1, 2, 0)] as Vector3) - (gp[c] as Vector3)
			rn = Vector3(-1 if left else 1, 0, 0)
		else:
			rf = Vector3(0, 0, 1)
			rn = Vector3(0, -1, 0)
		var BT := _basis_from(g["dedos"], g.get("palma", Vector3.DOWN))
		var BR := _basis_from(rf, rn)
		hand_q = (BT * BR.transposed()).get_rotation_quaternion()
	if arm and bool(g.get("palma_no_alvo", true)):
		# o alvo é o centro da palma, não o punho
		if has_hand:
			T -= hand_q * palm_local(0 if left else 1)
	if w < 1.0:
		var path := P[c].lerp(T, w)
		# Ao erguer a mão acima da cabeça, a reta entre o repouso
		# e o sinal atravessa o ombro e inverte a dobra do cotovelo.
		# O punho passa à frente do peito. O arco zera nas pontas
		# e não interfere em pegadas, alvos de bola ou equipamentos.
		if dynamic and arm and not has_hand and not g.has("polo") and not g.has("alcance") and not held[0 if left else 1]:
			var alignment := (P[c] - S).normalized().dot((T - S).normalized())
			var arc := 1.0 - smoothstep(-0.95, -0.25, alignment)
			path += Q[Bn.PEITO] * Vector3.BACK * (l2 * arc * 4.0 * w * (1.0 - w))
		elif dynamic and arm and g.has("alcance"):
			# O cotovelo controla o alcance ao acompanhar uma bola.
			# Interpolar a palma pela reta encurtava o braço no meio
			# do gesto, até dobrar o cotovelo sobre o próprio ombro.
			var initial := P[c] - S
			var goal := T - S
			var alignment := initial.normalized().dot(goal.normalized())
			var arc := 1.0 - smoothstep(-0.96, -0.48, alignment)
			var ray := initial.lerp(goal.limit_length(l1 + l2), w)
			ray += Q[Bn.PEITO] * Vector3.BACK * (l2 * arc * 4.0 * w * (1.0 - w))
			var radius := lerpf(initial.length(), minf(goal.length(), l1 + l2), w)
			if ray.length_squared() > 0.0001:
				path = S + ray.normalized() * radius
		elif dynamic and arm and g.has("polo") and not g.has("polo_w") and not g.has("apoio"):
			# Ao pedir a bola com a mão acima do ombro, a passagem
			# se dá pela frente do corpo. O cotovelo permanece dobrado
			# em vez de recuar até a clavícula e trocar de lado.
			var initial := P[c] - S
			var goal := T - S
			var from := initial.normalized()
			var toward := goal.normalized()
			var front := Q[Bn.PEITO] * Vector3.BACK
			var mid := from + toward
			mid += front * maxf(0.0, 1.2 - mid.dot(front)) * (1.0 - smoothstep(-0.80, 0.05, from.dot(toward)))
			if mid.length_squared() > 0.0001 and initial.length() > 0.02 and goal.length() > 0.02:
				mid = mid.normalized()
				var ray := from.slerp(mid, w).slerp(mid.slerp(toward, w), w)
				path = S + ray * lerpf(initial.length(), minf(goal.length(), l1 + l2), w)
		elif moving and not arm and mode == 5 and g.has("bounded") and _knee_dt[0 if left else 1] > 0.0:
			# A perna abandona o apoio para chutar. A pose base já vinha
			# encolhendo a canela, mas a sola continuava presa no gramado.
			# Começa na posição vista e retoma a ação antes do contato.
			var previous := S + Q[par] * _previous_reach(a)
			var takeoff := 1.0 - smoothstep(0.0, 0.62, w)
			path += (previous - P[c]) * (takeoff * (1.0 - w))
		T = path
	var to := T - S
	var dist := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9995)
	# Perto da extensão, o último centímetro é gradual para os dois membros.
	var full := (l1 + l2) * 0.9995
	var soft := full * (0.018 if arm else 0.012)
	if dist > full - soft and not g.has("apoio"):
		dist = full - soft * exp(-(to.length() - full + soft) / soft)
	var dir := to.normalized() if to.length() > 1e-4 else Vector3.DOWN
	var pole: Vector3
	if g.has("polo"):
		pole = g["polo"]
		var pw := float(g.get("polo_w", 1.0))
		if pw < 1.0:
			# entra no joelho pedido aos poucos, a partir do que o movimento já fazia
			var nat := (P[b] - S) - dir * (P[b] - S).dot(dir)
			pole = pole - dir * pole.dot(dir)
			if nat.length_squared() > 0.0009 and pole.length_squared() > 1e-6:
				pole = nat.normalized().slerp(pole.normalized(), pw)
	else:
		pole = (P[b] - S) - dir * (P[b] - S).dot(dir)
		if pole.length() < 0.02:
			pole = Q[par] * (Vector3(0.3 if left else -0.3, -0.3, -1) if arm else Vector3(0, 0, 1))
	pole = pole - dir * pole.dot(dir)
	if pole.length_squared() < 1e-6:
		pole = Q[par] * Vector3(0, 0, -1 if arm else 1)
		pole = pole - dir * pole.dot(dir)
		if pole.length_squared() < 1e-6:
			pole = dir.cross(Q[par] * Vector3.RIGHT)
	pole = pole.normalized()
	# Uma aproximação parcial não pode torcer a coxa ou o braço inteiro
	# de uma vez. O plano da dobra gira em volta da reta até o alvo,
	# sem alterar o alcance nem o quadro de contato. Mesmo com a perna
	# estendida o eixo anatômico define o lado certo do joelho.
	if moving and (arm or g.has("polo")):
		var axis := Vector3.LEFT if arm else Vector3.RIGHT
		var natural := dir.cross(Q[a] * axis)
		# Um polo já misturado pela base de luta só precisa
		# do limite axial, sem aplicar o peso uma segunda vez.
		if g.has("polo") and not g.has("polo_w") and w < 1.0 and natural.length_squared() > 0.0001:
			natural = natural.normalized()
			pole = natural.rotated(dir, natural.signed_angle_to(pole, dir) * w)
		# Perto da singularidade o polo pode trocar de lado. Transporta
		# o plano anterior e limita apenas a rotação axial, não o golpe.
		var prev_dir := (Q[par] * _previous_reach(a)).normalized()
		var hinge := Q[par] * sk.get_bone_pose_rotation(a) * axis
		var last := dir.cross(hinge)
		if prev_dir.length_squared() > 0.99 and prev_dir.dot(dir) > -0.9999:
			last = Quaternion(prev_dir, dir) * prev_dir.cross(hinge)
		if last.length_squared() > 0.06:
			last = last.normalized()
			var speed := 16.0 if arm else 13.0
			var delta := last.signed_angle_to(pole, dir)
			pole = last.rotated(dir, clampf(delta, -speed * _adt, speed * _adt))
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var elbow := S + dir * (l1 * ca) + pole * (l1 * sqrt(maxf(1.0 - ca * ca, 0.0)))
	var tip := S + dir * dist
	var d1 := (elbow - S).normalized()
	var d2 := (tip - elbow).normalized()
	# eixo da dobra: cotovelo dobra para a frente (-X em repouso), joelho para trás (+X)
	# o eixo sai do polo e da direção do membro; com o sinal trocado a coxa e a canela giravam meia volta
	# em torno de si mesmas e a malha torcia no quadril e no tornozelo
	var h := pole.cross(dir)
	var h0 := Vector3(-1, 0, 0) if arm else Vector3(1, 0, 0)
	var q1 := (_basis_from(d1, h) * _basis_from(ra, h0).transposed()).get_rotation_quaternion()
	var q2 := (_basis_from(d2, h) * _basis_from(rb, h0).transposed()).get_rotation_quaternion()
	if has_hand and arm:
		# Distribui o giro da mão entre o antebraço e o pulso.
		var rel := q2.inverse() * hand_q
		var ax := rb.normalized()
		var tw := 2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(ax), rel.w)
		tw = wrapf(tw, -PI, PI)
		var pronation := clampf(tw * 0.87, -1.48, 1.48) if g.has("bounded") else tw * 0.5
		if moving:
			# Cruzar ±π na orientação da palma antes invertia a pronação
			# de um extremo ao outro em um quadro (até no passe curto).
			# Conserva o giro que já veio do cotovelo, limitado à anatomia.
			var previous := q2.inverse() * q1 * sk.get_bone_pose_rotation(b)
			var angle := 2.0 * atan2(Vector3(previous.x, previous.y, previous.z).dot(ax), previous.w)
			angle = clampf(wrapf(angle, -PI, PI), -1.57, 1.57)
			pronation = move_toward(angle, pronation, 15.0 * _adt)
		q2 = q2 * Quaternion(ax, pronation)
		if g.has("bounded"):
			hand_q = q2 * _wrist(q2.inverse() * hand_q, g.has("luva"))
	elif has_hand and g.has("bounded"):
		# O pé aponta na direção pedida, mas a sola acompanha a canela.
		# O eixo vertical da arena fica ambíguo quando os dedos apontam
		# para baixo no salto, provocando uma inversão de meia volta.
		var toes := q2.inverse() * (g["dedos"] as Vector3).normalized()
		var flex := clampf(atan2(-toes.y, toes.z), -0.49, 0.89)
		var turn := clampf(asin(clampf(toes.x, -1.0, 1.0)), -0.19, 0.19)
		hand_q = q2 * Quaternion(Vector3.UP, turn) * Quaternion(Vector3.RIGHT, flex)
	pose.q[a] = Q[par].inverse() * q1
	pose.q[b] = q1.inverse() * q2
	if has_hand:
		pose.q[c] = q2.inverse() * hand_q if w >= 1.0 else pose.q[c].slerp(q2.inverse() * hand_q, w)
	elif not arm and not g.has("solto"):
		# pé mantém a direção que tinha no mundo
		pose.q[c] = q2.inverse() * Q[c]
	Q[a] = q1
	Q[b] = q2
	Q[c] = q2 * pose.q[c]
	P[b] = elbow
	P[c] = tip


## Marionete -> pose. Chaves (metros e graus, espaço do atleta):
##  roll: giro no eixo do corpo (natação, parafusos)
##  hip: Vector3, rot: Vector3 (inclina p/ frente +, gira p/ esquerda +, tomba p/ direita +)
##  spine: Vector3 total do tronco, head: Vector3 (relativo ao tronco)
##  hl, hr: palmas; hlp/hrp: polo do cotovelo; hlf/hrf: direção dos dedos; hln/hrn: direção da palma
##  fl, fr: tornozelos; flp/frp: polo do joelho; flf/frf: direção da ponta do pé
##  sh: Vector2 elevação dos ombros (e, d) em graus
func solve_rig(r: Dictionary, p: Pose) -> void:
	for i in Pose.N:
		p.q[i] = Quaternion.IDENTITY
	p.hip = (r.get("hip", Vector3(0, hip_h, 0)) as Vector3) / hip_h
	p.q[0] = _eul(r.get("rot", Vector3.ZERO))
	if r.has("roll"):
		p.q[0] = p.q[0] * Quaternion(Vector3(0, 1, 0), deg_to_rad(float(r["roll"])))
	var sp: Vector3 = r.get("spine", Vector3.ZERO)
	p.q[1] = _eul(sp * 0.55)
	p.q[2] = _eul(sp * 0.45)
	var hd: Vector3 = r.get("head", Vector3.ZERO)
	p.q[3] = _eul(hd * 0.4)
	p.q[4] = _eul(hd * 0.6)
	if r.has("sh"):
		var s: Vector2 = r["sh"]
		p.q[5] = _eul(Vector3(0, 0, s.x))
		p.q[9] = _eul(Vector3(0, 0, -s.y))
	# braços soltos por ângulos quando não há alvo: al/ar = (frente, abre, giro), el/er = dobra
	for side: Array in [["hl", "al", "el", 6, 1.0], ["hr", "ar", "er", 10, -1.0]]:
		if not r.has(side[0]):
			var an: Vector3 = r.get(side[1], Vector3(5, 8, 0))
			var bi: int = side[3]
			p.q[bi] = Quaternion(Vector3(0, 0, 1), deg_to_rad(an.y * side[4])) * Quaternion(Vector3(1, 0, 0), deg_to_rad(-an.x)) * Quaternion(Vector3(0, 1, 0), deg_to_rad(an.z * side[4]))
			p.q[bi + 1] = Quaternion(Vector3(1, 0, 0), deg_to_rad(-float(r.get(side[2], 15.0))))
	for side: Array in [["fl", "tl", "kl", 13, 1.0], ["fr", "tr", "kr", 16, -1.0]]:
		if not r.has(side[0]):
			var an: Vector3 = r.get(side[1], Vector3(0, 3, 0))
			var bi: int = side[3]
			p.q[bi] = Quaternion(Vector3(0, 0, 1), deg_to_rad(an.y * side[4])) * Quaternion(Vector3(1, 0, 0), deg_to_rad(-an.x)) * Quaternion(Vector3(0, 1, 0), deg_to_rad(an.z * side[4]))
			p.q[bi + 1] = Quaternion(Vector3(1, 0, 0), deg_to_rad(float(r.get(side[2], 5.0))))
			p.q[bi + 2] = Quaternion(Vector3(1, 0, 0), deg_to_rad(float(r.get("a" + str(side[1])[1] + "k", 0.0))))
	if r.has("leg_l") and r.has("leg_r"):
		_floor_motion = true
		_floor_leg(p, 0, r["leg_l"])
		_floor_leg(p, 1, r["leg_r"])
	var keep := pose
	pose = p
	var goals := {}
	for g: Array in [["hl", "mao_e"], ["hr", "mao_d"], ["fl", "pe_e"], ["fr", "pe_d"]]:
		var k: String = g[0]
		if not r.has(k) or (k[0] == "f" and r.has("leg_l")):
			continue
		var t := {"pos": r[k], "w": 1.0}
		if r.has(k + "p"):
			t["polo"] = r[k + "p"]
		if r.has(k + "f"):
			t["dedos"] = r[k + "f"]
			if r.has(k + "n"):
				t["palma"] = r[k + "n"]
		elif k[0] == "h":
			t["palma_no_alvo"] = false
		else:
			t["dedos"] = Vector3(0, 0, 1)
		if r.has("bounded"):
			t["bounded"] = true
		goals[g[1]] = t
	if not goals.is_empty():
		var f := fk(p.hip * hip_h, p.q[0])
		for key: String in goals:
			var arm := key.begins_with("mao")
			var left := key.ends_with("_e")
			var a: int = (Bn.BRACO_E if left else Bn.BRACO_D) if arm else (Bn.COXA_E if left else Bn.COXA_D)
			# O rig de uma ação começa com os ossos em repouso. Um tornozelo
			# afastado pode projetar o joelho reto para dentro da outra perna.
			# Só completa os polos ausentes, com a perna abaixo do quadril.
			if not arm and not goals[key].has("polo"):
				var leg: Vector3 = p.q[0].inverse()*(goals[key].pos-f.P[a])
				if leg.y < -0.32*hip_h:
					var side := 1.0 if left else -1.0
					var spread := clampf(0.16+leg.x*side*0.88/hip_h,0.07,0.76)
					goals[key]["polo"] = p.q[0]*Vector3(side*spread,0.0,1.0)
			_limb(a, goals[key], 1.0, f["Q"], f["P"], arm, left)
	pose = keep


static func _eul(v: Vector3) -> Quaternion:
	return Quaternion(Vector3(0, 1, 0), deg_to_rad(v.y)) * Quaternion(Vector3(1, 0, 0), deg_to_rad(v.x)) * Quaternion(Vector3(0, 0, 1), deg_to_rad(-v.z))


## Interpola quadros-chave de marionete (Catmull-Rom por tempo).
static func sample_keys(keys: Array, t: float, loop := false) -> Dictionary:
	var n := keys.size()
	if n == 1:
		return keys[0][1]
	var i := 0
	while i < n - 2 and t >= float(keys[i + 1][0]):
		i += 1
	var t1 := float(keys[i][0])
	var t2 := float(keys[i + 1][0])
	var u := clampf((t - t1) / maxf(t2 - t1, 1e-4), 0.0, 1.0)
	var k1: Dictionary = keys[i][1]
	var k2: Dictionary = keys[i + 1][1]
	var i0 := i - 1 if i > 0 else (n - 2 if loop else 0)
	var i3 := i + 2 if i + 2 < n else (1 if loop else n - 1)
	var k0: Dictionary = keys[i0][1]
	var k3: Dictionary = keys[i3][1]
	var total := float(keys[-1][0])
	var t0 := float(keys[i0][0]) - (total if i == 0 and loop else 0.0)
	var t3 := float(keys[i3][0]) + (total if i + 2 >= n and loop else 0.0)
	var out := {}
	for k: String in k1:
		var b: Variant = k1[k]
		if not k2.has(k):
			if u < 0.5:
				out[k] = b
			continue
		var c: Variant = k2[k]
		var a: Variant = k0.get(k, b)
		var d: Variant = k3.get(k, c)
		if b is Vector3:
			out[k] = (b as Vector3).cubic_interpolate_in_time(c, a, d, u, t2 - t1, minf(t0 - t1, -1e-3), maxf(t3 - t1, t2 - t1 + 1e-3))
		elif b is Vector2:
			out[k] = (b as Vector2).lerp(c, smoothstep(0.0, 1.0, u))
		elif b is float or b is int:
			out[k] = cubic_interpolate_in_time(float(b), float(c), float(a), float(d), u, t2 - t1, minf(t0 - t1, -1e-3), maxf(t3 - t1, t2 - t1 + 1e-3))
		else:
			out[k] = b
	for k: String in k2:
		if not k1.has(k) and u >= 0.5:
			out[k] = k2[k]
	return out


## Prende um objeto num osso. Devolve o ponto de fixação.
func attach(b: int, node: Node3D, xf := Transform3D.IDENTITY) -> Node3D:
	var at := BoneAttachment3D.new()
	at.bone_idx = b
	sk.add_child(at)
	at.add_child(node)
	node.transform = xf
	return node


## Prende na palma com o cabo saindo pelo lado do polegar (raquete, espada, bastão).
func hold(s: int, node: Node3D, extra := Transform3D.IDENTITY) -> Node3D:
	# eixos do suporte: Y = cabo para o lado do polegar (frente em repouso), Z = para fora da palma
	var b := Bn.MAO_E if s == 0 else Bn.MAO_D
	var out := Vector3(1 if s == 0 else -1, 0, 0)
	var y := Vector3(0, 0, 1)
	var base := Basis(y.cross(out), y, out)
	held[s] = true
	return attach(b, node, Transform3D(base, palm_local(s)) * extra)
