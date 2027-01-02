class_name Rig2D
extends RefCounted
## Lutador 2D de lado (luta animada): esqueleto de bonecos articulados com cinemática direta.
## A pose é um dicionário de ângulos em graus; 0 aponta para baixo e o positivo gira para a
## frente (para onde o lutador olha). Membros "near" ficam do lado da câmera, "far" do outro.
##
## Chaves da pose: x, y (deslocamento da cintura em U), crouch (0–1, abaixa a cintura), rot (gira o
## corpo inteiro em volta da cintura, para quedas e chão), torso (inclinação, 0 = em pé, + para a
## frente), head (ângulo extra da cabeça), na_s/na_e (ombro e cotovelo do braço near), fa_s/fa_e
## (braço far), nl_h/nl_k (quadril e joelho da perna near), fl_h/fl_k (perna far), sit (> 0.5:
## sentado/deitado, o quadril apoia e os pés podem afundar um pouco). Só no 3D: lz/az abrem pernas
## e braços para os lados (0 = normal), zz tira o corpo todo do plano (para não embolar no chão) e
## tw gira ombros e quadril (graus; + leva o lado de trás para a frente, como na direita e no chute).

const FabricDynamics := preload("res://scripts/ui/fight2d/fabric_dynamics.gd")
const DrapeMotion := preload("res://scripts/ui/fight2d/drape_motion.gd")
const StyleMotion := preload("res://scripts/ui/fight2d/style_motion.gd")
const PhotoHair := preload("res://scripts/ui/fight2d/photo_hair.gd")
const MUSCLES := ["flex_na", "flex_fa", "push_na", "push_fa", "quad_nl", "quad_fl", "ham_nl", "ham_fl"]
const KEYS := ["x", "y", "crouch", "sit", "rot", "torso", "head", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "nl_k", "fl_h", "fl_k", "lz", "az", "zz", "orbit", "tw", "spine", "rib", "nl_pivot", "fl_pivot", "hair_lag", "cloth", "tail_root", "tail_tip", "fold_nl", "fold_fl", "hem_nl", "hem_fl", "beard_swing", "crown_lag", "cloth_lift", "tail_end", "tail_split", "vent_nl", "vent_fl", "curl_nl", "curl_fl", "strap", "crown_lift"] + FabricDynamics.KEYS + MUSCLES + ["tail_whip", "beard_tip"] + DrapeMotion.KEYS
## Comprimentos em U (U = tamanho da cabeça).
const L_TORSO := 2.55
const L_NECK := 0.35
const R_HEAD := 0.5
const L_UARM := 1.35
const L_FARM := 1.25
const L_THIGH := 1.85
const L_SHIN := 1.85
## Medidas de repouso individuais. Comprimento total dos braços conserva envergadura.
var torso_length := L_TORSO
var neck_length := L_NECK
var upper_arm := L_UARM
var forearm := L_FARM
var thigh_length := L_THIGH
var shin_length := L_SHIN
var hand_size := 1.0
var foot_size := 1.0
## Raio do joelho (apoio na lona) e quanto a ponta do pé cai com a perna no ar, em graus.
const KNEE_R := 0.2
## Quanto cada pé pode ficar à frente ou atrás do quadril (U). A base de luta de verdade tem os pés
## a uns 3,5 cabeças um do outro (a do caratê, mais); com 1,35 os pés das bases largas eram puxados
## para perto e as pernas arqueavam para fora.
const FOOT_SPAN := 1.85
const FOOT_DROP := 34.0

var face: Dictionary = {}
var skin := Color("#C8946A")
var hair := Color("#2A1D16")
var beard := Color("#2A1D16")
var has_beard := false
var bald := false
## Chapéu da caminhada (`WalkHat3D`), só com a roupa de entrada.
var headwear := ""
## Camiseta de patrocinador por cima do calção, no anúncio do resultado, com a estampa e o boné dele.
var tee := false
var tee_cap := Color("#1B1C20")
var walk_name := "" ## sobrenome nas costas da camisa de entrada
var tee_cap_brim := Color("#1B1C20")
## Marca bordada no boné da equipe (a da noite). Sem ela vale o escudo do fabricante.
var tee_cap_mark: Texture2D
var tee_print: Texture2D
var tee_ink := Color.WHITE
var tee_cloth := Color("#17181C")
## Camiseta de pano da vista 3D (shirt_3d.gd): o que vai escrito e o acabamento. Vazio na entrada é camiseta lisa; na equipe,
## quem tem isto troca a polo por ela.
var tee_look := {}
## Gente de fundo: a camiseta acompanha o corpo sem passar pelo simulador.
var tee_still := false
## Entra já de luva (MMA).
var gloved := false
const KIT_COLORS := ["#16171B", "#F1F0EC", "#1F3A6E", "#B3262E", "#1E6B45", "#D9A521", "#5B2A86", "#D8641F", "#157A7A", "#6B6E78", "#C2417A", "#2B4BA8"]
## Corte do calção (medio | curto | sunga), faixa lateral e barra de outra cor.
var _cut_index := 0
## Calção desenhado na Oficina (ShortsDesign), inteiro. Vazio para quem usa o conjunto do jogo.
var kit_own := {}
var kit_cut := "medio":
	set(value):
		_cut_index = maxi(0, Wardrobe.CUT_IDS.find(value))
		kit_cut = Wardrobe.CUT_IDS[_cut_index]
var kit_stripe := true
var kit_fabric := 0
var kit_pattern := 0
var kit_label := "" # sobrenome no calção, com a bandeira de `kit_nation`
var kit_nation := ""
var kit_thread := Color.TRANSPARENT
var kit_width := 1.0
var kit_length := 1.0
var kit_fit := 1.0
var kit_title := false
var kit_brands: Dictionary = {} # patrocinadores do calção (KitBrands.of)
var kit_band := true
var kit_panel := 0
var kit_piping := 0
var shorts := Color("#1B1B1F")
var trim := Color("#C8102E")
var glove := Color("#232327")
## O boxe usa uma luva fechada e bota de cano alto, independentemente
## do tipo de palco (também há lutas de MMA em ringue).
var video_motion := false
var boxing := false
var boxing_boot := Color("#1B202C")
var corner := Color("#C8102E")
var fem := false
## Curvas das lutadoras (0 a 1, do FaceGen): busto, cintura (0 fina) e quadril.
var bust := 0.5
var waist := 0.4
var hips := 0.5
## Grossura dos membros e do tronco pelo físico.
var arm_k := 1.0
var leg_k := 1.0
var chest_k := 1.0
var belly := 0.0
var surface_row := 4
## Ligado por quem pinta com o material do StageFX: a pele leva só a cor e o ângulo, e o relevo e a
## luz saem do shader (mapa `sculpt.png`). Desligado, valem o atlas e as sombras desenhadas aqui.
var sculpt := false
var _skin_turn := 0.0
var _mute := false
var tattoo := 0
var height_k := 1.0
# Dados de montagem 3D. A escala da câmera da pesagem pode ser normalizada.
var stature_scale := 0.0
var division_id := ""
var body_edits := PackedStringArray()
var reach_k := 1.0
var inertia := 1.0
# Os graus de liberdade ficam no próprio ator. Só a pose resolvida
# vai para a gravação. Sem integração na pintura nem durante o replay.
const SOFT := ["tail_root", "tail_tip", "fold_nl", "fold_fl", "hem_nl", "hem_fl", "beard_swing", "crown_lag", "cloth_lift", "tail_end", "tail_split", "vent_nl", "vent_fl", "curl_nl", "curl_fl", "strap", "crown_lift", "tail_whip", "beard_tip"]
const FLEX_LIMIT := [1.3, 1.3, 0.14, 0.14, 0.14, 0.14, 0.69, 0.19, 0.075, 1.5, 0.34, 0.23, 0.23, 0.14, 0.14, 0.064, 0.21, 0.48, 0.58]
var _flex_q := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
var _head_speed := Vector2.ZERO
var _head_mount := Vector2.ZERO
var _head_motion := Vector2.ZERO
var _fall_rise := 0.0
var _hip_height := 0.0
var _flex_v := _flex_q.duplicate()
var _target := _flex_q.duplicate()
var _rise := 0.0
var _mount := PackedFloat32Array()
var _travel := 0.0
var _facing := 0.0
## Olha para a direita (+1) ou para a esquerda (-1).
var dir := 1.0
## Base (o pé de trás atrás): o braço/perna da frente é o near quando olha para a direita e é
## ortodoxo; no canhoto ou olhando para a esquerda, inverte.
var southpaw := false
var pose: Dictionary = {}
## Onde está no palco (em U, centro da cintura).
var px := 0.0
## Família do estilo (guarda): boxe, thai, karate, wrestler, mma.
var guard := "mma"
var style_motion := StyleMotion.new()
## Pisca vermelho quando apanha.
var flash := 0.0
## "ref" veste o árbitro (camisa e calça escuras, sem luvas); "suit" o locutor (smoking: paletó,
## camisa branca, gravata-borboleta e o lenço do bolso na cor de `trim`); "polo" o técnico (camisa
## polo da equipe com gola e o escudo em `trim`, calça de agasalho com listra); "ring" é a ring
## girl (top e shortinho com as cores do evento, tênis, mãos de fora); "walk" é a roupa da
## caminhada até o octógono (1.73: camiseta ou moletom da equipe por cima do calção, luva calçada).
var outfit := ""
## Na roupa da caminhada: 1 camiseta, 2 moletom (capuz caído nas costas), 3 moletom com o capuz na
## cabeça.
var walk_top := 0



## A peça de pano que a entrada pede em cima do calção (`shirt_3d.gd`): camiseta, moletom ou, no boxe, o roupão.
func cloth_piece() -> String:
	return "roupao" if boxing else ("moletom" if walk_top >= 2 else "")


## Passada: 1 é a base de luta (passos curtos e rápidos); maior dá o passo largo e calmo de quem
## anda (a ring girl desfilando).
var step_k := 1.0
## Cabeça por último (por cima do braço de cá): quem anda de braços erguidos não esconde o rosto
## atrás do próprio braço.
var head_last := false
## Comprimento extra do cabelo solto atrás (em raios da cabeça): o da ring girl desce pelas costas.
var hair_len := 0.0
## Mão de quem veste roupa (árbitro: luva de látex azul; técnico: a pele).
var hand := Color("#8DB6DA")
## A função define os detalhes. O corte continua sendo ref, polo ou suit.
var duty := ""
var gesture := 0.0
var staff_phase := 0.0
var shirt := Color("#16171B")
## Corte (sangue no rosto, 0–1.5) e inchaço (dano na cabeça, 0–1).
var cut := 0.0
var bruise := 0.0
# -1 reserva o desenho global para gravações anteriores à localização.
var face_marks := Vector4(-1, -1, -1, -1)
var winded := 0.0
var sting := 0.0
var bleed := 0.0
var wound := Vector2(0.58, 0.36)
var sites: Array = []
var flows: Array = []
# Um canal por região. O deslocamento fica no rosto, mesmo quando a cabeça
# muda de direção. A parte molhada avança antes de se desprender em gotas.
var tracks := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var residual := 0.0
var guard_load := 0.0
var calf_dmg := 0.0
var thigh_dmg := 0.0
var swelling := 0.0
## Apagado (olhos fechados) e sangue do outro nas luvas.
var ko := false
## Piscada (0 aberto, 1 fechado) e boca aberta de quem está sem fôlego (mostra o protetor bucal).
var blink := 0.0
var gasp := 0.0
## Careta de quem acabou de levar o golpe (0–1, 1.75): o olho fecha apertado, a sobrancelha desce
## e a boca abre em cima do protetor.
var wince := 0.0
## Força de quem está batendo (0–1, 1.75): o olho semicerra mirando e a sobrancelha desce.
var effort := 0.0
## Sorriso de canto (0–1, 1.75) de quem "sorri quando apanha", e a boca mexendo de quem fala com o
## adversário o tempo todo (0–1): o jeito escrito na ficha aparece na luta.
var smirk := 0.0
var talk := 0.0
## Suor na pele (0 seco, 1 encharcado): brilho na testa, no ombro e no peito.
var sheen := 0.0
var sweat_phase := 0.0
## Tratamento do corner visto no rosto, de 0 a 1 por lesão, na ordem de `sites` (sobrancelha, olho e maçã, nariz, boca):
## gelo (pele fria e molhada), vaselina (camada brilhante) e cotonete ou gaze (sangue limpo, corte apertado). Quem trata
## escreve; depois o gelo derrete, a vaselina sai com as pancadas e o corte volta a abrir. Só imagem.
var care_cold := Vector4.ZERO
var care_gel := Vector4.ZERO
var care_press := Vector4.ZERO


func wear_off(dt: float) -> void:
	care_cold = (care_cold - Vector4.ONE * dt / 22.0).max(Vector4.ZERO)
	care_gel = (care_gel - Vector4.ONE * dt / 210.0).max(Vector4.ZERO)
	care_press = (care_press - Vector4.ONE * dt / 75.0).max(Vector4.ZERO)


## Hemácias aderidas à pele. O que já secou fica no curso antigo
## quando o fluxo livre muda de direção com a inclinação da cabeça.
var traces := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])



## Suor com que o atleta chegou ao banco.
var _soaked := 0.0


## As glândulas continuam ativas depois de uma troca. Uma pausa reduz
## primeiro o brilho superficial e o corner seca o rosto entre rounds.
func perspire(dt: float, exertion: float, corner: bool) -> void:
	wear_off(dt)
	var effort_k := clampf(exertion, 0.0, 1.0)
	# A toalha tira a maior parte, mas quem está encharcado volta do banco ainda úmido.
	_soaked = _soaked if corner else sheen
	var goal := 0.115 + 0.30 * _soaked if corner else clampf(0.16 + 1.04 * effort_k, 0.0, 1.0)
	var rate := 0.72 if corner else (0.39 if goal > sheen else 0.048)
	sheen = lerpf(sheen, goal, 1.0 - exp(-rate * dt))
	sweat_phase = fposmod(sweat_phase + dt * (0.083 + 0.32 * sheen), 1.0)



var eye_col := Color(0.25, 0.15, 0.08)
var _other_iris := eye_col
var _other_iris_side := 0.0
## X abre a mão (-1 usa a postura), Y envolve a pegada, Z comprime a espuma.
## Uma entrada por braço para que o outro mantenha a guarda durante um golpe.
var hand_near := Vector3(-1.0, 0.0, 0.0)
var hand_far := Vector3(-1.0, 0.0, 0.0)
var glove_blood := 0.0
## Sangue do outro no corpo (quem bateu por cima, testa com testa no clinch): manchas no peito,
## no ombro e na barriga.
var smear := 0.0
var _damage_alpha := 1.0
# Uma malha de cor por região. Cada nova carga substitui a anterior.
var _injury_masks: Dictionary = {}
const RIBS := 0
const THIGH := 1
const CALF := 2
const ORBIT := 3
const SkinQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
# A cor do contato cede ao hematoma que o motor já acumulou.
# XY em unidades da região, Z carga, W segundos desde o toque.
# Manter apenas um toque recente por área, inclusive no replay.
var pressure_2d := PackedVector4Array()
const BodyWear := preload("res://scripts/ui/fight2d/body_wear.gd")
## Marcas e sangue do pescoço para baixo.
var wear := BodyWear.new()
## O machucado ponto por ponto: cada corte com lugar, tamanho e direção, cada olho, o nariz e a boca (`fight_wounds.gd`).
## O palco da luta cria e mantém em dia. Nulo em quem não está lutando.
const Wounds := preload("res://scripts/systems/fight_wounds.gd")
var harm: Wounds = null
## Rosto cedendo ao golpe: X achata na linha do soco, Y arrasta queixo e bochecha.
var face_push := Vector2.ZERO
var _skin_detail := SkinQuality.HIGH


func register_pressure(zone: String, point: Vector2, amount: float) -> void:
	if amount <= 0.04 or not point.is_finite():
		return
	if pressure_2d.is_empty():
		pressure_2d.resize(4)
	var region := ORBIT
	match zone:
		"leg": region = THIGH
		"calf": region = CALF
		"body": region = RIBS
	var prior := pressure_2d[region]
	var residual_load := prior.z * (1.0 - smoothstep(0.0, 0.81, prior.w))
	pressure_2d[region] = Vector4(point.x, point.y, clampf(amount + 0.25*residual_load, 0.0, 1.0), 0.0)


func age_pressure(dt: float) -> void:
	var live := false
	for i in pressure_2d.size():
		var pulse := pressure_2d[i]
		if pulse.z <= 0.0:
			continue
		pulse.w += dt
		if pulse.w >= 2.16:
			pressure_2d[i] = Vector4.ZERO
		else:
			pressure_2d[i] = pulse
			live = true
	if not live and not pressure_2d.is_empty():
		pressure_2d.clear()
const CHEEK := 4
## Cinturão de campeão na cintura (0 a 1: entra no anúncio do vencedor).
var belt := 0.0
## A foto do cinturão na cintura, com a placa virada para onde o atleta olha (BeltStudio, "cintura").
var belt_photo: Texture2D
var _belt_quad := PackedVector2Array()
var _belt_at := -1
## Castigo acumulado na luta (0 a 1): coxa da frente (chutes baixos) e costela.
var leg_dmg := 0.0
var body_dmg := 0.0
## Pelo no peito e na barriga (0 a 1), o mesmo sorteio do retrato.
var body_hair := 0.0
## Veias à mostra no antebraço e no bíceps (0–1, 1.75): quem é seco e forte tem; na lutadora e em
## quem tem gordura por cima, não aparecem. `_vein_ph` muda o traçado de cada um.
var veins := 0.0
var _vein_ph := 0.0
## Volume do cabelo e tipo de barba na luta (ver HairShape) e grossura do pescoço.
## Pés plantados (palco 2D): cada pé fica onde pisou e a perna se resolve do quadril até ele, então o
## corpo anda em passos em vez de deslizar. `feet`: x de cada pé (U, no palco); `feet_up`: altura do
## passo; `free`: perna solta da lona por um lance (chute, joelhada), que segue a pose.
## Recorte da luz dos refletores por fora do contorno (só no palco da luta): a silhueta ganha um
## filete claro nas bordas de cima. Transparente = desligado. `view` é a transformação de desenho
## em vigor no palco (câmera), para o filete sair deslocado do contorno sem copiar a malha.
var rim_light := Color(0, 0, 0, 0)
var light_yaw := 0.0
var view := Transform2D.IDENTITY
var manner := {"tempo": 1.0, "bounce": 1.0, "sway": 1.0, "hands": 0.0, "habit": "", "every": 6.0, "phase": 0.0, "show": 0.0, "press": 0.0, "cele": ""}
## Guarda gravada própria deste atleta na luta 3D (vazio: a da escola). Ver `capture_layer.gd`.
var capture_style := {}
## Qual gravação este atleta usa em cada golpe (`StrikeFlow.options`). Sem a chave do golpe a escolha é pelo corpo dele.
var strike_takes := {}
## Pé que só encosta na ponta ou bate no chão no ritmo (a perna da frente do tailandês, o pulinho do caratê).
var feet_tap := {"nl": 0.0, "fl": 0.0}
var plant := false
## Limiar para procurar uma nova passada. O palco reduz o valor na
## entrada de um golpe para que o segundo pé acompanhe o avanço.
var _foot_speed := 0.0
var _foot_predict := 0.0
var foot_pitch := {"nl": 0.0, "fl": 0.0}
var slide_max := 2.4
## Entrada de soco (0 a 1): o pé da frente sai junto com a mão e o de trás vem
## arrastando a bola do pé, em vez de o quadril afundar sobre os pés parados.
var lunge := 0.0
## Só na luta 3D: o quanto o pé da frente e o de trás pisam além da guarda durante o soco. De lado, o
## quadril que passa do pé da frente lia como estocada de esgrima.
var stride_out := Vector2.ZERO
var feet := {"nl": 0.0, "fl": 0.0}
var feet_up := {"nl": 0.0, "fl": 0.0}
# Posição na lona na direção da câmera. O quadril pode mudar de
# corredor sem arrastar os dois pés juntos em profundidade.
var feet_depth := {"nl": 0.0, "fl": 0.0}
var _base_depth := 0.0
var _depth_speed := 0.0
## Em deslocamento manual o piso traz os apoios para a nova câmera.
var floor_motion := false
var free := {"nl": false, "fl": false}
## Perna presa numa pegada (gancho, guarda fechada): fica onde a pegada pôs, sem procurar a lona.
var hold := {"nl": 0.0, "fl": 0.0}
## Perna trocando de lado no chão (passagem de guarda, entrada de finalização): enquanto ela passa,
## não é ela que segura o corpo (senão ele sobe em cima do joelho no meio do caminho).
var swing := {"nl": 0.0, "fl": 0.0}
var _free_w := {"nl": 0.0, "fl": 0.0}
var _fstep := {"nl": {}, "fl": {}}
var _gather_foot := ""
## Passos que pousaram desde a última leitura (o palco toca o arrasto do pé na lona).
var steps_landed := 0
## O palco liga quando os dois só se movimentam (sem golpe nem pegada).
var walk_ahead := false
## Vista 3D: o passo dura o que dura o de uma pessoa (a do desenho é mais curta, para a leitura de lado).
var full_step := false
var unweight := false
## Vista 3D: onde os pés pisaram na tela. O próximo passo sai daqui; o quadro atual já está fechado.
var tread := {}
var _frest := 0.0
var _fbase := 0.0
var _fbase_ok := false
var hair_shape: Dictionary = {}
var _hair_style: Dictionary = {}
var _pony_kind := ""
var _pony_height := 0.0
var _pony_drop := 0.0
var beard_kind := 0
var beard_recipe := {}
var beard_length := 0.0
var crown_flex := 0.0
var scalp_contact := 0.0
var _braid_tension := 0.0
var tail_length := 0.0
var neck_k := 1.0
var _head_scale := 1.0



## A envergadura inclui a largura dos ombros. Apenas a parte restante alonga os braços.
static func arm_ratio(height_cm: int, reach_cm: int) -> float:
	if height_cm <= 0 or reach_cm <= 0:
		return 1.0
	return clampf(1.0 + (float(reach_cm) / height_cm - 1.0) * 1.32, 0.90, 1.14)


## Cinco graus de definição obtidos da geometria de referência, por constituição do atleta.
static func physique_row(features: Dictionary) -> int:
	var definition := AthleteAnatomy.definition(features)
	return 2 * roundi(definition * 4.0) + int(bool(features.get("fem", false)))


static func from_fighter(w: GameWorld, f: Fighter, facing: float, _static_pose := false) -> Rig2D:
	var r := Rig2D.new()
	# 3.64: a luta usa o mesmo rosto e o mesmo corpo do retrato. Da 3.49 à 3.63 só a pose parada
	# usava o estudo do atleta, e na luta ele entrava com o rosto sorteado da ficha. As fotos
	# baixadas continuam fora do boneco: aqui entram só traços, proporções e tatuagens.
	var model := f.replay_look if not f.replay_look.is_empty() else RealPhotos.model_look(f, w)
	r.video_motion = w.age_of(f) >= 18 and not (RealPhotos.eligible(f, w) or RealWorld.is_real_fighter(f) or f.vida.has("chave_ligas") or f.vida.has("espelho") or MirrorWorld.is_mirror(w))
	var shown := HumanPortrait.key_of(f, w) if HumanPortrait.allowed(f, w) else ""
	if HumanPortrait.pack(shown).is_empty():
		shown = ""
	else:
		model = HumanPortrait.restyle(model, shown, f.is_female())
	r.face = FaceGen.features(int(model.get("semente", f.face_seed)), int(model.get("base_visual", f.eth)), w.age_of(f), model)
	r.face["portrait_key"] = shown
	var seen_eye: Variant = HumanPortrait.pack(shown).get("iris")
	if seen_eye is Color:
		r.face["eye"] = HumanPortrait.iris_of(seen_eye, r.face.get("eye", seen_eye))
	if RealPhotos.likeness_key(f, w) != "" and (f.look0.get("portrait_keys", []) as Array).all(func(k: String) -> bool: return k in FaceDesign.GROOMED):
		# Rosto medido na foto (só números): `HumanScan` leva a cabeça 3D até ele. Quem o jogador editou fica como está.
		r.face["real_key"] = RealPhotos.slug_of(f)
	if r.face.has("real_key") or f.vida.has("espelho"):
		# A perna medida vale também para o personagem do mundo fictício.
		var leg := preload("res://scripts/systems/athlete_book.gd").leg_ratio(OwnStyle.key(f))
		if leg > 0.0 and r.face.has("anatomy") and f.look.get("an_torso") == f.look0.get("an_torso", f.look.get("an_torso")):
			r.face.anatomy["perna"] = leg
	AthleteAnatomy.apply_physique(r.face, model)
	Sculpt.press(r.face, model)
	r.skin = PortraitView.exposed_skin(r.face.skin)
	r._head_scale = AthleteAnatomy.cranial_scale(r.face)
	r.hair = r.face.get("hair", Color("#2A1D16"))
	r.beard = r.face.get("beard_col", r.hair)
	r._read_face()
	if shown != "" and not r.face.has("real_key"):
		var drawn_fall := float(HumanPortrait.pack(shown).get("barba_queda", 0.0)) if not f.is_female() else 0.0
		if not f.is_female() and r.beard_kind <= HairShape.BD_STUBBLE and float(HumanPortrait.pack(shown).get("barba_vista", 0.0)) > 0.5:
			# A foto mostra barba que a ficha não tem: sem isto ela acabava na borda do rosto fotografado.
			r.face["beard"] = PhotoHair.SHORT_BEARD
			r._read_face()
		if r.has_beard:
			# A barba da luta é a que se vê no retrato: o queixo curto da foto entrava com barba até o peito. Cheia, ela
			# ganha volume: o comprimento é o que passa do queixo.
			var ln := float(r.beard_recipe.get("ln", 0.0))
			if String(PhotoHair.person(f).get("barba", "longa")) != "longa" and not f.look.has("ed"):
				ln = minf(ln, lerpf(0.05, 0.19, smoothstep(0.0, 0.95, drawn_fall)))
			if drawn_fall > 0.35:
				ln = maxf(ln, lerpf(0.05, 0.19, smoothstep(0.35, 0.95, drawn_fall)))
			r.beard_recipe = r.beard_recipe.duplicate()
			r.beard_recipe["ln"] = ln
			r.beard_length = clampf(ln * 1.09, 0.0, 0.51)
		var silver := PhotoHair.silver(f)
		if silver >= 0.0:
			r.face["gray"] = silver
			if silver == 0.0 and r.has_beard:
				r.beard_recipe = r.beard_recipe.duplicate()
				r.beard_recipe.merge({"salt": 0.0, "chin_salt": 0.0, "wing": 0.0}, true)
		var label := PhotoHair.cut(f)
		r.tie = int(f.look.placa) if f.look.has("placa") else PhotoHair.tied(label, f.is_female(), int(r.face.ink_seed))
		r.hair_shape = PhotoHair.gathered(r.hair_shape, label) if r.tie > 0 else PhotoHair.fit(r.hair_shape, label, r.face, HumanPortrait.pack(shown), PhotoHair.seen_size(f))
	if r.face.has("real_key") and HumanPortrait.allowed(f, w) and HumanLikeness.has(r.face.real_key):
		HumanLikeness.groom(r, r.face.real_key, f.is_female())
	elif f.look.has("placa"):
		r.tie = int(f.look.placa)
	elif r.tie == 0:
		r.tie = tie_of(int(r.face.ink_seed), f.is_female(), r.hair_shape)
	r.surface_row = physique_row(r.face)
	r.fem = f.is_female()
	if r.fem:
		# Lutadora nunca tem barba no boneco, mesmo com um "bd" antigo no visual (a mudança de
		# visual com o tempo sorteava barba para todo mundo).
		r.beard_kind = HairShape.BD_NONE
		r.has_beard = false
		r.bust = float(r.face.get("bust", 0.5))
		r.waist = float(r.face.get("waist", 0.4))
		r.hips = float(r.face.get("hips", 0.5))
	var ms := float(model.get("ms", 0.5))
	var bf := float(model.get("bf", 0.15))
	var build := float(r.face.get("build", 0.5))
	r.reach_k = arm_ratio(f.height_cm, f.reach_cm)
	r.inertia = clampf(pow(maxf(45.0, f.natural_kg) / 78.0, 0.36), 0.84, 1.22) if f.natural_kg > 0 else 1.0
	r.arm_k = 0.85 + 0.35 * ms + 0.15 * build + 0.32 * bf
	r.leg_k = 0.9 + 0.25 * build + 0.1 * ms + 0.22 * bf
	r.chest_k = 0.9 + 0.3 * build + 0.12 * ms + (0.0 if not r.fem else -0.12)
	r.belly = maxf(0.0, bf - 0.18) * 2.2
	var anatomy: Dictionary = r.face["anatomy"]
	var skeleton := AthleteAnatomy.measure(r.face,f.height_cm,f.reach_cm)
	r.torso_length = skeleton.torso
	r.neck_length = skeleton.neck
	r.upper_arm = skeleton.upper_arm
	r.forearm = skeleton.forearm
	r.thigh_length = skeleton.thigh
	r.shin_length = skeleton.shin
	# As medidas já resolvem a envergadura; não alongar o braço uma segunda vez.
	r.reach_k = 1.0
	var volumes: Dictionary = skeleton.volumes
	r.arm_k = float(volumes.arm)/0.25
	r.leg_k = float(volumes.thigh)/0.36
	r.chest_k = float(volumes.chest)/0.85
	r.belly = clampf((float(volumes.waist)-0.675)*1.7,0.0,0.8)
	if r.fem:
		# Lutadora: ombro e caixa torácica mais estreitos que os do homem do mesmo peso.
		r.chest_k *= 0.95
	r.hand_size = anatomy.hands
	r.foot_size = anatomy.feet
	r.tattoo = int(r.face.get("body_tat", 0))
	r.body_hair = AthleteAnatomy.chest_hair(r.face)
	r.height_k = f.height_cm / AthleteAnatomy.CM / float(skeleton.stand)
	r.stature_scale = r.height_k
	r.division_id = f.division
	for axis: String in ["shoulders","ribs","waist","hips","upper","lower","calves","neck_width","forearms"]:
		if f.look.has("an_" + axis):
			r.body_edits.append(axis)
	r.veins = AthleteAnatomy.vascularity(r.face)
	r._vein_ph = float(int(r.face.ink_seed) % 653) * TAU / 653.0
	r.dir = facing
	r.southpaw = f.southpaw
	# O calção é dele: cores da equipe para quem tem equipe, cores próprias para os outros; o corte
	# vem da escola (o tailandês curto e de barra larga, a sunga de quem veio da luta agarrada).
	var kit := f.replay_kit if not f.replay_kit.is_empty() else Wardrobe.fight_kit(w,f)
	r.shorts = kit.color
	r.trim = kit.trim
	r.kit_cut = Wardrobe.CUT_IDS[kit.cut]
	r.kit_stripe = kit.stripe
	r.kit_band = kit.band
	r.kit_fabric = kit.fabric
	r.kit_pattern = kit.pattern
	r.kit_label = kit.label
	r.kit_nation = f.nation
	r.kit_thread = kit.thread
	r.kit_width = kit.width
	r.kit_length = clampf(float(f.look.get("sh_length", 1.0)), 0.82, 1.12)
	r.kit_fit = clampf(float(f.look.get("sh_fit", 1.0)), 0.65, 1.30)
	r.kit_title = kit.title
	r.kit_panel = clampi(int(f.look.get("sh_panel",0)),0,3)
	r.kit_piping = clampi(int(f.look.get("sh_edge",0)),0,3)
	r.kit_brands = preload("res://scripts/ui/fight2d/kit_brands.gd").of(w, f)
	r.glove = r._gear_color(f,"sh_glove",r.glove)
	r.kit_own = kit.get("own", {})
	if not r.kit_own.is_empty():
		ShortsDesign.on_rig(r)
	r.guard = guard_of(f)
	# A guarda do atleta por cima da guarda da escola (OwnStyle), também no mundo fictício e na loja.
	r.capture_style = OwnStyle.guard(f, r.family())
	r.style_motion.setup(f.base, f.base2, _guard_for(f.base), _guard_for(f.base2), GUARDS)
	if f.look.has("bx_div"):
		r.equip_boxer(f, facing < 0.0)
	r.manner = _manner_of(w, f)
	# Assinatura da guarda. A diferença de técnica pesa mais que o nível geral.
	r.manner["range"] = clampf((f.reach_cm - f.height_cm - 3.0) / 16.0
		+ (FightSkills.rating(f, "jab") - FightSkills.rating(f, "grade")) / 38.0, -1.0, 1.0)
	r.manner["level_change"] = clampf((FightSkills.rating(f, "entrada") - f.a("chutes")) / 32.0, -1.0, 1.0)
	r.manner["read"] = clampf((FightSkills.rating(f, "contra") - f.a("potencia")) / 32.0, -1.0, 1.0)
	# Quanto ele arma o soco antes de soltar, do jeito em pé dele (`PunchFlow`).
	r.manner["load"] = float({"mao_pesada": 1.0, "giros": 0.6, "dirty": 0.3, "pressao_boxe": 0.1, "volume": -0.6,
		"contragolpe": -0.5, "jab_longo": -0.8, "lateral": -0.9}.get(String(OwnStyle.card(f)["pe"]), 0.0))
	# Passo, ritmo, distância e manias de cada um (4.63).
	Movimento.no_boneco(r, f)
	MovesDesign.on_rig(r, f)
	var mood := NightDesign.mood(f)
	if mood != "":
		r.manner["cele"] = mood
	r.pose = r.stance()
	return r


func piping_color() -> Color:
	if not kit_own.is_empty():
		return Color(String(kit_own.linha))
	match kit_piping:
		1: return trim
		2: return Color("#F6ECD6")
		3: return Color("#DCAD49")
	return kit_thread if kit_thread.a > 0.0 else trim


static func _gear_color(f: Fighter, key: String, fallback: Color) -> Color:
	var choice := int(f.look.get(key,-1))
	return Wardrobe.SHORTS_COLORS[choice] if choice >= 0 and choice < Wardrobe.SHORTS_COLORS.size() else fallback


## Luva de boxe: onças, fecho de tira (treino e amador) ou de cadarço com fita (profissional), cor da palma e do vivo.
var glove_oz := 10
var glove_strap := false
var glove_panel := Color.TRANSPARENT
var glove_trim := Color.TRANSPARENT
## Capacete do amador e do sparring.
var headgear := false
## Coquilha por cima do calção, só no treino e no sparring.
var guard_out := false


## Quanto cabelo sobra embaixo do capacete, de 0 a 1.
func hair_bulk_under_gear() -> float:
	return 0.0 if bald else clampf(float(hair_shape.get("top", 0.05)) * 4.0, 0.0, 1.0)


## `bout`: "pro" (cadarço e fita, 8 onças até 66,7 kg e 10 acima), "amador" (tira, 10 ou 12) ou "treino" (tira, 14 ou 16).
func equip_boxer(f: Fighter, blue: bool, bout := "pro") -> void:
	if not boxing:
		hand_size *= 1.13
	boxing = true
	# No ringue de boxe vale a guarda da escola e o estilo de boxe (`bx_style`): os jeitos do estilo
	# próprio são de MMA (chutes, clinch) e tiravam o uppercut do contato.
	capture_style = {}
	style_motion.set_boxing(String(f.look.get("bx_style","equilibrado")))
	glove = _gear_color(f,"sh_glove",Color("#2E63CD") if blue else Color("#E6293B"))
	var kg := float(DataDB.division(f.division).get("limit_kg", 70.0))
	glove_strap = bout != "pro"
	headgear = bout != "pro"
	guard_out = bout == "treino"
	match bout:
		"amador": glove_oz = 10 if kg <= 64.0 else 12
		"treino": glove_oz = 14 if kg <= 70.0 else 16
		_: glove_oz = 8 if kg <= 66.7 else 10
	# Cada um manda fazer a sua: palma e vivo mudam de atleta para atleta.
	var bone := Color("#E9E5DC")
	var night := Color("#17181C")
	var gold := Color("#C29A45")
	var sets := [[Color.TRANSPARENT, Color.TRANSPARENT], [bone, bone], [night, gold], [bone, night], [Color.TRANSPARENT, gold], [night, bone], [Color.TRANSPARENT, bone]]
	var pair: Array = sets[posmod(hash([f.face_seed, "luva de boxe"]), sets.size())]
	glove_panel = pair[0]
	glove_trim = pair[1]
	boxing_boot = _gear_color(f,"sh_boot",Color("#161D29") if (f.face_seed & 1) == 0 else Color("#E5E2D7"))
	kit_cut = "board"
	kit_fabric = clampi(int(f.look.get("sh_fabric",1)),0,Wardrobe.FABRICS.size()-1)
	if not f.look.has("sh_d"):
		kit_band = true
		kit_stripe = true
	if not f.look.has("sh_thread"):
		kit_width = 1.22
	# Calção de boxe é liso, com faixa de lado e cós largo. Desenho na coxa só se a pessoa escolheu.
	if not f.look.has("sh_print"):
		kit_pattern = 0


## Família da guarda pela escola. Quem foi formado direto no MMA luta com a postura da segunda
## arte (o "MMA" com base de wrestling fica baixo, o com base de muay thai fica alto e quadrado).
static func guard_of(f: Fighter) -> String:
	var g := _guard_for(f.base)
	if g == "mma" and f.base2 != "" and f.base2 != "mma":
		var g2 := _guard_for(f.base2)
		# A postura de escola pura (caratê, taekwondo, capoeira) não vem só da segunda arte.
		if g2 in ["boxe", "thai", "kick", "dutch", "wrestler", "bjj", "sambo"]:
			return "mma_" + g2
	return g


static func _guard_for(base: String) -> String:
	match base:
		"boxe":
			return "boxe"
		"dutch_kb":
			return "dutch"
		"muay_thai", "lethwei":
			return "thai"
		"kickboxing", "sanda", "savate":
			return "kick"
		"kyokushin", "kudo":
			return "kyokushin"
		"karate", "kenpo":
			return "karate"
		"taekwondo":
			return "tkd"
		"capoeira":
			return "capoeira"
		"judo", "kurash", "shuai_jiao":
			return "judo"
		"greco", "laamb", "bokh":
			return "greco"
		"sumo":
			return "sumo"
		"sambo", "combat_sambo", "shootfighting":
			return "sambo"
		"kushti":
			return "wrestler"
		"bjj", "nogi", "luta_livre":
			return "bjj"
		"wrestling", "folkstyle", "catch":
			return "wrestler"
	return "wrestler" if Styles.family(base) == "agarrada" else "mma"


## Família de movimento da guarda: "mma_thai" se mexe como "thai", com a postura mais fechada.
func family() -> String:
	return guard.substr(4) if guard.begins_with("mma_") else guard


## O jeito de cada um na luta: ritmo, quanto balança, altura das mãos, um cacoete e a postura que
## a personalidade dá. Sai do próprio lutador, então é sempre o mesmo de uma luta para a outra.
static func _manner_of(w: GameWorld, f: Fighter) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.id, f.root_name()[0], f.root_name()[1], "jeito"])
	var age := w.age_of(f)
	var heavy := clampf((f.natural_kg - 66.0) / 50.0, 0.0, 1.0)
	var m := {
		"tempo": rng.randf_range(0.84, 1.2), "bounce": rng.randf_range(0.6, 1.4) * (1.0 - 0.35 * heavy) * (0.8 if age >= 35 else 1.0),
		"sway": rng.randf_range(0.5, 1.5), "hands": rng.randf_range(-9.0, 8.0),
		"habit": ["luvas", "ombros", "pescoco", "pendulo", "mao_baixa", "", ""][rng.randi() % 7], "every": rng.randf_range(4.5, 8.0),
		"phase": rng.randf() * 10.0, "show": 0.0, "press": 0.0, "cele": ["", "", "guerra", "show"][rng.randi() % 4],
	}
	# O jeito escrito na ficha ("Na encarada", `Signature.habit`) é o que ele faz na luta (1.75):
	# quem encara sem piscar não pisca, quem sorri quando apanha sorri, quem fala com o adversário
	# mexe a boca, quem provoca de mãos baixas baixa a mão, e assim por diante.
	match Signature.HABITS.find(Signature.habit(f)):
		0:
			m["stare"] = true
		1:
			m["habit"] = "luvas"
		2:
			m["habit"] = "mao_baixa"
		3:
			m["habit"] = "ombros"
		5:
			m["bounce"] = float(m["bounce"]) * 1.35
		6:
			m["habit"] = "aponta"
		8:
			m["smile_hit"] = true
		9:
			m["talk"] = true
	if f.is_female():
		# Divisões leves: mais rápida e mais solta nos pés.
		m["tempo"] = float(m["tempo"]) + 0.06
		m["bounce"] = float(m["bounce"]) * 1.15
		m["sway"] = float(m["sway"]) * 1.1
	# Peso pesado: mais lento e plantado.
	m["tempo"] = float(m["tempo"]) - 0.1 * heavy
	if Persona.has(f, "humilde"):
		m["cele"] = "humilde"
	elif Persona.has(f, "frio") or Persona.has(f, "cauteloso") or Persona.has(f, "estrategista"):
		m["cele"] = "frio"
	elif Persona.has(f, "showman") or Persona.has(f, "falastrao"):
		m["cele"] = "show"
	elif Persona.has(f, "guerreiro") or Persona.has(f, "encrenqueiro") or Persona.has(f, "matador"):
		m["cele"] = "guerra"
	if Persona.has(f, "nervoso"):
		m["tempo"] = float(m["tempo"]) + 0.14
		m["habit"] = "luvas" if String(m["habit"]) == "" else m["habit"]
	if Persona.has(f, "frio"):
		m["tempo"] = float(m["tempo"]) - 0.1
		m["bounce"] = float(m["bounce"]) * 0.8
	if Persona.has(f, "showman") or Persona.has(f, "falastrao"):
		m["show"] = 1.0
		m["hands"] = float(m["hands"]) - 12.0
		m["habit"] = "mao_baixa"
	if Persona.has(f, "guerreiro") or Persona.has(f, "encrenqueiro") or Persona.has(f, "matador"):
		m["press"] = 1.0
	if Persona.has(f, "cauteloso"):
		m["bounce"] = float(m["bounce"]) * 0.85
		m["hands"] = float(m["hands"]) + 6.0
	match f.gift:
		"intocavel":
			m["sway"] = float(m["sway"]) * 1.5 + 0.4
			m["hands"] = float(m["hands"]) - 10.0
		"pressao", "queixo_de_granito":
			m["press"] = 1.0
		"folego_sem_fim":
			m["bounce"] = float(m["bounce"]) * 1.3
			m["tempo"] = float(m["tempo"]) + 0.08
	# 3.14: atleta real se move como mostrou nas lutas do UFC (RealRep): cadência, quique, pêndulo
	# da cintura e a inclinação do tronco de quem pressiona ou de quem espera.
	if RealRep.of(f).has("mv"):
		var mv := RealRep.motion(f)
		m["tempo"] = float(m["tempo"]) * lerpf(1.0, float(mv[0]), 0.9)
		m["bounce"] = lerpf(float(m["bounce"]), float(mv[1]) * (1.0 - 0.3 * heavy), 0.65)
		# A pressão fica no plano do motor (Archetype): no palco, `press` muda o espaçamento do
		# contato e só os traços de personalidade mexem nele (tools/sole_contact_probe.gd).
		m["lean"] = clampf(float(mv[2]), -1.0, 1.0)
		m["sway"] = lerpf(float(m["sway"]), float(mv[3]), 0.65)
	return m


## Cabelo, barba e pescoço a partir do rosto gerado.
## Como o cabelo comprido vai preso na luta: as comissões pedem o cabelo preso e quase toda
## lutadora entra de trança (duas embutidas é o mais comum), uma parte de coque ou rabo; eles de
## coque ou rabo baixo. O mullet e o cabelo na nuca continuam soltos. Sorteio próprio pelo rosto.
static func tie_of(seed_value: int, is_fem: bool, hs: Dictionary) -> int:
	if int(hs.get("rows", 0)) in [1, 2] and float(hs.get("back", 0.0)) > 0.9:
		return 1 if int(hs["rows"]) == 2 else 2
	if hs.is_empty() or bool(hs.get("bald", false)) or bool(hs.get("strands", false)) or bool(hs.get("ridge", false)):
		return 0
	if int(hs.get("bun", 0)) != HairShape.BUN_NONE:
		return 0
	if float(hs.get("back", 0.0)) < 0.9 or float(hs.get("side", 0.0)) < 0.1:
		return 0
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "cabelo preso"])
	var x := r.randf()
	if is_fem:
		return 1 if x < 0.55 else (2 if x < 0.8 else (3 if x < 0.92 else 5))
	return 4 if x < 0.5 else (5 if x < 0.8 else 3)


func _read_face() -> void:
	var haircut := clampi(int(face.get("style", 1)), 0, PortraitView.STYLE_P.size() - 1)
	_hair_style = HairShape.cut_for(face)
	hair_shape = HairShape.like_portrait(HairShape.shape_for(haircut, _hair_style), _hair_style, face)
	beard_kind = HairShape.beard(int(face.get("beard", 0))) if not bool(face.get("fem", false)) else HairShape.BD_NONE
	has_beard = beard_kind >= HairShape.BD_GOATEE
	beard_recipe = FaceGen.beard_parts(face) if beard_kind != HairShape.BD_NONE else {}
	beard_length = clampf(float(beard_recipe.get("ln", 0.0)) * 1.09, 0.0, 0.51) if has_beard else 0.0
	crown_flex = smoothstep(0.04, 0.51, float(hair_shape["top"]))
	tail_length = clampf(float(hair_shape["back"]) * 0.73, 0.0, 1.0)
	if int(hair_shape["bun"]) == HairShape.BUN_TAIL:
		tail_length = maxf(0.68 + float(_hair_style.get("height", 0.58)) * 0.16, tail_length)
	elif int(hair_shape["bun"]) != HairShape.BUN_NONE:
		crown_flex = maxf(0.38, crown_flex * 0.68)
	bald = bool(hair_shape["bald"])
	_braid_tension = clampf(float(hair_shape.get("rows", 0)) * 0.32, 0.0, 1.0)
	if bool(hair_shape.get("curly", false)):
		crown_flex = maxf(crown_flex, smoothstep(0.025, 0.32, float(hair_shape["top"])) * 0.91)
	crown_flex *= (1.0 - 0.75 * _braid_tension)
	if bald or bool(hair_shape.get("buzz", false)):
		crown_flex = 0.0
	# A largura lateral também acompanha o diâmetro craniano. A mesma
	# medida frontal não deve ocupar quase toda a mandíbula de perfil.
	var skull := clampf(float(face.get("fw", 0.22)) / maxf(0.1, float(face.get("fh", 0.29))) / 0.822, 0.865, 1.052)
	neck_k = float(face.get("neck_w", 0.7)) * lerpf(1.0, skull, 0.52)
	if bool(face.get("fem", false)):
		neck_k = clampf(neck_k / 0.782, 0.76, 0.958)
	else:
		neck_k = clampf(neck_k / 0.804, 0.812, 1.103)
	var ec: Variant = face.get("eye")
	if ec is Color:
		eye_col = PortraitView._iris_natural(ec as Color)


## Altura em centímetros e índice de massa de cada função: média e desvio, homens e depois mulheres. O árbitro de MMA
## costuma ser grande (Herb Dean tem 1,85 m e uns 100 kg, Marc Goddard 1,88 m, Jason Herzog 1,80 m); o segurança é maior
## ainda; o locutor e o médico são gente de altura comum.
const STAFF_SIZE := {
	"arbitro": [183.5, 4.0, 28.2, 1.5, 169.0, 3.5, 24.2, 1.3], "seguranca": [188.0, 3.5, 29.0, 1.6, 173.0, 3.5, 25.5, 1.4],
	"medico": [178.0, 4.5, 25.4, 1.5, 166.0, 4.0, 22.8, 1.4], "locutor": [178.5, 3.0, 25.6, 1.0, 168.0, 3.5, 22.5, 1.2],
	"reporter": [176.0, 4.5, 25.4, 1.4, 168.0, 4.0, 22.2, 1.2], "promotor": [180.0, 3.5, 29.0, 1.5, 168.0, 3.5, 24.0, 1.4],
	"tecnico": [176.5, 5.0, 27.8, 2.0, 165.0, 4.0, 24.4, 1.6], "auxiliar": [176.5, 5.0, 26.6, 1.8, 165.0, 4.0, 23.6, 1.5]}


## Varia o físico sem interferir na equipe sorteada, nos atletas ou na simulação.
## A mesma identidade conserva a altura e a constituição em toda a transmissão.
func dress_staff(job: String) -> void:
	duty = job
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([face.get("hair_seed", 0), "equipe"])
	staff_phase = rng.randf() * TAU
	fem = bool(face.get("fem", false))
	var build := rng.randf_range(0.0, 1.0)
	var broad := job == "seguranca"
	# Altura e peso de gente de verdade: é a mesma régua do atleta ao lado dele.
	var size: Array = STAFF_SIZE.get(job, STAFF_SIZE.tecnico)
	var of := 4 if fem else 0
	var tall := float(size[of]) + clampf(rng.randfn(), -2.0, 2.0) * float(size[of + 1])
	var mass := float(size[of + 2]) + (clampf(rng.randfn(), -2.0, 2.0) * 0.6 + (build - 0.5) * 2.0) * float(size[of + 3])
	face["stature_cm"] = tall
	face["weight_kg"] = mass * pow(tall * 0.01, 2.0)
	arm_k = (0.81 if fem else 0.91) + build * 0.125 + (0.08 if broad else 0.0)
	chest_k = (0.85 if fem else 0.93) + build * 0.14 + (0.055 if broad else 0.0)
	leg_k = (0.82 if fem else 0.88) + build * 0.085
	belly = 0.05 + build * (0.32 if job in ["tecnico", "promotor"] else 0.18)
	# O mesmo esqueleto medido dos atletas, com a envergadura de gente comum.
	var frame := AthleteAnatomy.measure(face, tall, tall * 1.01)
	neck_length = frame.neck
	torso_length = frame.torso
	upper_arm = frame.upper_arm
	forearm = frame.forearm
	thigh_length = frame.thigh
	shin_length = frame.shin
	height_k = tall / AthleteAnatomy.CM / float(frame.stand)
	hand_size = 1.012 if fem else 1.077
	foot_size = 0.97 + 0.074 * build
	if job == "arbitro":
		arm_k += 0.056
		chest_k += 0.052
	if job == "promotor":
		chest_k += 0.053
		belly = clampf(belly + 0.074, 0.1, 0.42)
	head_last = job in ["locutor", "reporter"]
	hand = skin
	match job:
		"arbitro":
			# Preto de transmissão: camisa e calça quase iguais, com a luva azul-escura de vinil.
			outfit = "ref"
			shirt = Color("#191A1E")
			shorts = Color("#17181C")
			hand = Color("#5F7E95") if rng.randf() < 0.36 else Color("#5E7186")
			trim = Color("#E4E6EF")
		"medico":
			outfit = "ref"
			# Polo azul-gelo com vivo marinho, calça marinho e luva de nitrila: é a única
			# camisa clara em volta da jaula, e ele se distingue do árbitro de longe.
			shirt = Color("#70828F")
			shorts = Color("#1B2433")
			hand = Color("#4C88C4")
			trim = Color("#18253C")
		"tecnico", "auxiliar", "seguranca":
			outfit = "polo"
		"locutor", "reporter", "promotor":
			outfit = "suit"


## Base comum do elenco da arena. Cada função ajusta o figurino antes do primeiro desenho.
static func referee(rng: RandomNumberGenerator, mixed: bool = false) -> Rig2D:
	var r := Rig2D.new()
	var eth: int = [FaceGen.E_EUR, FaceGen.E_LAT, FaceGen.E_NOR, FaceGen.E_MED, FaceGen.E_AFR][rng.randi() % 5]
	var seed_v := rng.randi()
	var cuts := [FaceGen.H_BUZZ, FaceGen.H_SHORT, FaceGen.H_PART, FaceGen.H_FADE,
		FaceGen.H_SLICK, FaceGen.H_BALD, FaceGen.H_CURLY, FaceGen.H_BUN]
	var look := {"hs":cuts[seed_v % cuts.size()]}
	if mixed and (seed_v >> 8) % 4 == 0:
		var tied := [FaceGen.H_BUN, FaceGen.H_BRAID_BUN, FaceGen.H_PONYTAIL]
		look = {"hs":tied[seed_v % tied.size()], "fem":1}
	r.face = FaceGen.features(seed_v, eth, rng.randi_range(36, 58), look)
	r.skin = r.face["skin"]
	r.hair = r.face.get("hair", Color("#2A1D16"))
	r.beard = r.face.get("beard_col", r.hair)
	r._read_face()
	r.dress_staff("arbitro")
	r.dir = 1.0
	r.pose = {"x": 0.0, "y": 0.0, "crouch": 0.1, "sit": 0.0, "rot": 0.0, "torso": 6.0, "head": 0.0, "na_s": 40.0, "na_e": 60.0, "fa_s": 30.0, "fa_e": 70.0,
		"nl_h": 8.0, "nl_k": 4.0, "fl_h": -8.0, "fl_k": 6.0}
	return r


## Quem leva a placa do round: uma das mulheres adultas do elenco (`ring_cast.gd`), de top e shortinho nas cores do evento
## (o palco troca `shorts`/`trim` pela marca da casa), tênis, cabelo arrumado e maquiagem de evento. `rng` é do palco, à
## parte do sorteio da luta; `who` escolhe a pessoa, e sem ele vem qualquer uma.
static func ring_girl(rng: RandomNumberGenerator, w: GameWorld = null, who := {}) -> Rig2D:
	var cast: Script = load("res://scripts/ui/fight2d/ring_cast.gd")
	var roll := rng.randi()
	if who.is_empty():
		var all: Array = cast.everyone()
		who = all[roll % all.size()]
	var r: Rig2D = cast.figure(who, w)
	r.belly = 0.0
	r.veins = 0.0
	r.tattoo = 0
	r.outfit = "ring"
	# A modelagem usa a identidade da assistente e não altera o sorteio
	# da equipe. As cores e a organização ficam a cargo do evento.
	r.kit_pattern = roll % 3
	r.kit_fabric = 4 if r.kit_pattern == 1 else 3
	r.kit_cut = "curto"
	r.kit_stripe = false
	r.kit_band = true
	r.kit_own = {}
	r.kit_label = ""
	r.kit_brands = {}
	r.shorts = Color("#C8102E")
	r.trim = Color("#F1F0EC")
	r.hand = r.skin
	r.step_k = 2.3
	r.slide_max = 3.4
	r.head_last = true
	r.staff_phase = fmod(float(roll % 991) * 0.079, TAU)
	r.hair_len = rng.randf_range(1.6, 2.4)
	r.dir = 1.0
	# Lado da câmera: o peito fica aberto para o público enquanto ela anda.
	r.southpaw = true
	r.capture_style = {}
	r.manner = {"tempo": 1.0, "bounce": 0.0, "sway": 0.0, "hands": 0.0, "habit": "", "every": 9.0, "phase": 0.0, "show": 0.0, "press": 0.0, "cele": ""}
	r.pose = {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 0.0, "rot": 0.0, "torso": -3.0, "head": -2.0, "na_s": 160.0, "na_e": 26.0, "fa_s": 152.0, "fa_e": 30.0,
		"nl_h": 6.0, "nl_k": 3.0, "fl_h": -6.0, "fl_k": 4.0, "tw": 0.0}
	return r


## Lado (n = near, f = far) do braço e da perna da frente. Ortodoxo olhando para a direita mostra o
## lado esquerdo para a câmera, então a frente é o near.
func lead() -> String:
	return "n" if (dir > 0.0) != southpaw else "f"


func rear() -> String:
	return "f" if lead() == "n" else "n"


## A caixa torácica da malha acompanha a mesma inspiração que levanta
## os ombros, inclusive na reprise. Fora da luta vale a respiração de cena.
func chest_breath(clock: float, phase: float) -> float:
	if outfit != "" or not plant or ko or not pose.has("rib"):
		return 1.0 + (0.012 + winded * 0.02) * sin(clock * (2.6 + winded * 1.3) + phase)
	# O golpe já tem expiração própria. Limitar a contração adicional da
	# pose quando o atleta dobra o tronco para proteger a costela.
	return 1.0 + clampf(float(pose.rib) * (0.028 + 0.012 * winded), -0.028, 0.036)


## Guarda de base de cada escola.
func stance() -> Dictionary:
	var p := _stance_raw()
	# De pé nada fica do chão: sem isto quem levantava continuava "sentado" (sem plantar os pés).
	for k: String in RESTING:
		if not p.has(k):
			p[k] = 0.0
	if lead() == "f":
		p = swap_sides(p)
	return p


const MIRROR := [["na_s", "fa_s"], ["na_e", "fa_e"], ["nl_h", "fl_h"], ["nl_k", "fl_k"], ["nl_pivot", "fl_pivot"],
	["fold_nl", "fold_fl"], ["hem_nl", "hem_fl"], ["vent_nl", "vent_fl"], ["curl_nl", "curl_fl"]]
const RESTING := ["sit", "lz", "az", "zz", "tw", "spine", "rib", "nl_pivot", "fl_pivot", "hair_lag", "cloth"]


## Troca near e far (os ângulos da guarda são escritos com a frente no near).
static func swap_sides(p: Dictionary) -> Dictionary:
	var o := p.duplicate()
	for pair: Array in MIRROR:
		o[pair[0]] = p.get(pair[1], 0.0)
		o[pair[1]] = p.get(pair[0], 0.0)
	if p.has("flex_na"):
		for i in range(0, MUSCLES.size(), 2):
			o[MUSCLES[i]] = p.get(MUSCLES[i + 1], 0.0)
			o[MUSCLES[i + 1]] = p.get(MUSCLES[i], 0.0)
	if p.has("dart_nl"):
		for i in FabricDynamics.PAIRS:
			var near: String = FabricDynamics.KEYS[i * 2]
			var far: String = FabricDynamics.KEYS[i * 2 + 1]
			o[near] = p.get(far, 0.0)
			o[far] = p.get(near, 0.0)
	if p.has("strap_rear"):
		o.strap = p.strap_rear
		o.strap_rear = p.get("strap", 0.0)
	if p.has("seam_nl"):
		o.seam_nl = p.seam_fl
		o.seam_fl = p.seam_nl
		o.lock_yaw = -float(p.lock_yaw)
		o.lock_follow = -float(p.lock_follow)
	return o


## Guarda de cada escola, escrita com a frente no near. A distância entre os pés vem de nl_h/fl_h
## (base de luta: os pés ficam mais ou menos na largura dos ombros, um à frente do outro); tw abre
## ou fecha o peito para a câmera (quadrado no muay thai e no kyokushin, de lado no caratê).
const GUARDS := {
	# MMA: joelhos soltos e base na largura dos ombros (mais em pé que um afundo), mão da frente
	# medindo, a de trás no queixo, pronto para trocar ou entrar. Na 3.22 a guarda subiu: o
	# tronco quase em pé e os joelhos só destravados, como no octógono de verdade.
	"mma": {"crouch": 0.11, "torso": 8.0, "head": 5.0, "na_s": 64.0, "na_e": 98.0, "fa_s": 42.0, "fa_e": 126.0,
		"nl_h": 18.0, "nl_k": 15.0, "fl_h": -17.0, "fl_k": 17.0, "tw": 4.0},
	# Boxe: de perfil, queixo no ombro, mão de trás colada no rosto, joelhos soltos.
	"boxe": {"crouch": 0.13, "torso": 10.0, "head": 13.0, "na_s": 58.0, "na_e": 114.0, "fa_s": 36.0, "fa_e": 140.0,
		"nl_h": 17.0, "nl_k": 15.0, "fl_h": -18.0, "fl_k": 20.0, "tw": -8.0},
	# Muay thai: alto e de frente, guarda longa na altura da testa, peso na perna de trás.
	"thai": {"crouch": 0.03, "torso": -4.0, "head": 4.0, "na_s": 66.0, "na_e": 84.0, "fa_s": 50.0, "fa_e": 112.0,
		"nl_h": 19.0, "nl_k": 12.0, "fl_h": -21.0, "fl_k": 6.0, "tw": 22.0},
	# Kickboxing (e sanda, savate): guarda de boxe mais alta, base mais estreita para chutar.
	"kick": {"crouch": 0.10, "torso": 7.0, "head": 9.0, "na_s": 64.0, "na_e": 118.0, "fa_s": 46.0, "fa_e": 134.0,
		"nl_h": 18.0, "nl_k": 13.0, "fl_h": -19.0, "fl_k": 13.0, "tw": 6.0},
	# Holandês: guarda fechada e alta, cotovelos juntos, andando para a frente.
	"dutch": {"crouch": 0.12, "torso": 9.0, "head": 12.0, "na_s": 62.0, "na_e": 130.0, "fa_s": 50.0, "fa_e": 140.0,
		"nl_h": 18.0, "nl_k": 16.0, "fl_h": -18.0, "fl_k": 20.0, "tw": 10.0},
	# Kyokushin: de frente, mãos nas têmporas com os cotovelos abertos, bem perto para trocar.
	"kyokushin": {"crouch": 0.12, "torso": 5.0, "head": 6.0, "na_s": 50.0, "na_e": 132.0, "fa_s": 46.0, "fa_e": 136.0,
		"nl_h": 19.0, "nl_k": 16.0, "fl_h": -19.0, "fl_k": 16.0, "tw": 26.0},
	# Caratê: de lado e com base longa, a mão da frente esticada e baixa, a de trás no plexo.
	"karate": {"crouch": 0.10, "torso": 2.0, "head": 0.0, "na_s": 62.0, "na_e": 50.0, "fa_s": 26.0, "fa_e": 112.0,
		"nl_h": 28.0, "nl_k": 12.0, "fl_h": -27.0, "fl_k": 14.0, "tw": -14.0},
	# Taekwondo: bem de lado, mãos baixas, pernas compridas e soltas.
	"tkd": {"crouch": 0.08, "torso": -3.0, "head": -2.0, "na_s": 16.0, "na_e": 76.0, "fa_s": 26.0, "fa_e": 112.0,
		"nl_h": 27.0, "nl_k": 10.0, "fl_h": -26.0, "fl_k": 12.0, "tw": -18.0},
	# Capoeira: base da ginga (a ginga é a vida do palco que mexe).
	"capoeira": {"crouch": 0.3, "torso": 18.0, "head": -8.0, "na_s": 66.0, "na_e": 104.0, "fa_s": -4.0, "fa_e": 56.0,
		"nl_h": 26.0, "nl_k": 30.0, "fl_h": -27.0, "fl_k": 22.0, "tw": 8.0},
	# Wrestling: base mais baixa que a do trocador, cabeça erguida à frente dos joelhos, mãos
	# ciscando na frente. No MMA o lutador de luta olímpica só afunda na hora de entrar na perna.
	"wrestler": {"crouch": 0.25, "torso": 19.0, "head": -10.0, "na_s": 50.0, "na_e": 58.0, "fa_s": 34.0, "fa_e": 84.0,
		"nl_h": 22.0, "nl_k": 26.0, "fl_h": -19.0, "fl_k": 22.0, "tw": 14.0},
	# Greco-romana (e laamb): de frente, mãos abertas na altura do peito para o underhook.
	"greco": {"crouch": 0.18, "torso": 12.0, "head": -4.0, "na_s": 52.0, "na_e": 84.0, "fa_s": 44.0, "fa_e": 92.0,
		"nl_h": 19.0, "nl_k": 28.0, "fl_h": -19.0, "fl_k": 28.0, "tw": 24.0},
	# Judô: em pé, as mãos para a frente atrás da pegada.
	"judo": {"crouch": 0.12, "torso": 6.0, "head": 2.0, "na_s": 80.0, "na_e": 36.0, "fa_s": 44.0, "fa_e": 72.0,
		"nl_h": 18.0, "nl_k": 18.0, "fl_h": -18.0, "fl_k": 20.0, "tw": 14.0},
	# Sambo: meio caminho entre o judô e o wrestling, mais baixo e com a mão de trás no queixo.
	"sambo": {"crouch": 0.19, "torso": 13.0, "head": -4.0, "na_s": 66.0, "na_e": 64.0, "fa_s": 40.0, "fa_e": 126.0,
		"nl_h": 20.0, "nl_k": 22.0, "fl_h": -19.0, "fl_k": 24.0, "tw": 10.0},
	# Sumô (shikiri): bem baixo e largo, de frente, mãos abertas na altura do peito para empurrar.
	"sumo": {"crouch": 0.52, "torso": 30.0, "head": -18.0, "na_s": 44.0, "na_e": 56.0, "fa_s": 38.0, "fa_e": 62.0,
		"nl_h": 22.0, "nl_k": 34.0, "fl_h": -22.0, "fl_k": 34.0, "tw": 28.0},
	# Jiu-jitsu: ombros um pouco à frente, mãos estendidas como moldura, sem pressa de trocar.
	"bjj": {"crouch": 0.21, "torso": 17.0, "head": -6.0, "na_s": 72.0, "na_e": 58.0, "fa_s": 50.0, "fa_e": 92.0,
		"nl_h": 19.0, "nl_k": 24.0, "fl_h": -18.0, "fl_k": 22.0, "tw": 8.0},
}


func _stance_raw() -> Dictionary:
	# Armações avulsas usadas no treino e nas prévias ainda aceitam só a guarda.
	var base := style_motion.stance
	var mix := 0.0
	if base.is_empty():
		base = GUARDS.get(family(), GUARDS["mma"])
		mix = 0.5 if guard.begins_with("mma_") else 0.0
	var out := {"x": 0.0, "y": 0.0, "rot": 0.0}
	for k: String in base:
		out[k] = lerpf(float(base[k]), float(GUARDS.mma[k]), mix) if mix > 0.0 else base[k]
	if fem:
		# Lutadora: base um pouco mais estreita (quadril e pés mais perto da linha) e as mãos um
		# pouco mais altas, como nas divisões leves do MMA feminino.
		for k: String in ["nl_h", "fl_h"]:
			out[k] = float(out.get(k, 0.0)) * 0.88
		out["na_s"] = float(out.get("na_s", 40.0)) + 4.0
		out["fa_s"] = float(out.get("fa_s", 30.0)) + 3.0
	# A mão longa mede distância. Na curta os cotovelos fecham e a cabeça
	# baixa com o tronco. Antes de espelhar a pose para o lado da câmera.
	var measure := float(manner.get("range", 0.0))
	var low := float(manner.get("level_change", 0.0))
	var read := float(manner.get("read", 0.0))
	out.na_s += 6.0 * measure + 2.0 * read
	out.na_e = clampf(out.na_e - 14.0 * measure - 4.0 * low, 28.0, 138.0)
	out.fa_s += 2.0 * read - 3.0 * low
	out.fa_e = minf(142.0, out.fa_e + 4.0 * read)
	out.torso += 3.0 * low - 2.8 * measure
	out.head += 2.0 * read - 2.2 * low
	out.tw += 4.0 * low - 4.0 * measure
	out.crouch = maxf(0.0, out.crouch + 0.045 * low)
	out.nl_h += 2.0 * measure + 1.6 * low
	out.fl_h -= 2.0 * measure + 1.6 * low
	_level_rear(out)
	return out


## Acerta o joelho de trás para o pé de trás chegar à lona sozinho, com o calcanhar um pouco
## levantado (como na base de verdade). Sem isto, a perna mais curta era puxada até o chão e o
## joelho da frente arqueava. Mesmas contas de `_joints_at` (o crouch dobra os dois joelhos).
static func _level_rear(p: Dictionary) -> void:
	var cr := float(p.get("crouch", 0.0))
	var fh := deg_to_rad(float(p["nl_h"]) + cr * 28.0)
	var fs := deg_to_rad(float(p["nl_h"]) + cr * 28.0 - float(p["nl_k"]) - cr * 55.0)
	var height := cos(fh) + cos(fs)
	# O calcanhar de trás levantado vale uns 0,25 U (0,13 do comprimento da coxa).
	var target := height - 0.13
	var rh_deg := float(p["fl_h"]) + cr * 8.0
	var rh := deg_to_rad(rh_deg)
	var need := target - cos(rh)
	if need >= 1.0:
		# Nem esticada a perna de trás chega: a coxa vem um pouco para baixo do quadril.
		rh_deg = -rad_to_deg(acos(clampf(target - 1.0, -1.0, 1.0)))
		p["fl_h"] = rh_deg - cr * 8.0
		p["fl_k"] = -cr * 40.0 + 4.0
		return
	var shin := -rad_to_deg(acos(clampf(need, -1.0, 1.0)))
	p["fl_k"] = clampf(rh_deg - cr * 40.0 - shin, 2.0, 70.0)


## Apoio efetivo na hora do contato, antes do recuo.
func support_factor() -> float:
	if not grounded():
		return 0.0
	# O pé ainda faz parte da base durante a passada, mas perde carga
	# assim que a sola levanta. A carga retorna gradualmente no pouso.
	var load := 0.0
	for side: String in ["nl", "fl"]:
		if not free[side]:
			var gap := float(feet_up[side]) + float(feet_tap[side])
			load += 1.0 - smoothstep(0.003, 0.055, gap)
	return load * 0.5 * (1.0 - 0.6 * leg_dmg)


# Velocidade angular filtrada de cada painel, em rad/s.
var _panel_rate := Vector2.ZERO
var _fabric_motion := FabricDynamics.new()
var _hang_dt := 0.0
var _drape := DrapeMotion.new()
# A ativação fica no ator. O desenho e a reprise só leem o quadro pronto.
var _activation := [Vector4.ZERO, Vector4.ZERO]
var _span := Vector4.ZERO
var _muscle_ready := false


## As distâncias entre as extremidades dos dois ossos medem o encurtamento
## de cada membro depois das correções de apoio e pegada. A mão fechada
## e o pé plantado mantêm carga mesmo sem velocidade na articulação.
func _muscle_step(dt: float, mount: PackedFloat32Array) -> Vector4:
	var j := joints(0.0, 0.0, 1.0)
	var hip: Vector2 = j.hip
	var up := ((j.neck as Vector2) - hip).normalized()
	var unit: float = j.U
	# A coroa acelera na esquiva mesmo com os pés e o quadril plantados.
	# Calcular sobre a pose com a coluna e a queda já resolvidas.
	var crown: Vector2 = (j.head as Vector2) - hip
	var local := Vector2(crown.x * dir, -crown.y)
	var moved := (local - _head_mount) / dt if _muscle_ready else Vector2.ZERO
	var smooth := _head_speed.lerp(moved.limit_length(15.0), 1.0 - exp(-dt * 29.0))
	_head_motion = ((smooth - _head_speed) / dt).limit_length(162.0)
	_head_speed = smooth
	_head_mount = local
	var fall := clampf(float(pose.get("fall_mix", 0.0)), 0.0, 1.0)
	_fall_rise = clampf((-hip.y - _hip_height) / dt, -17.0, 17.0) * fall if _muscle_ready else 0.0
	_hip_height = -hip.y
	var leg := maxf(0.01, (thigh_length + shin_length) * unit)
	var arm := maxf(0.01, (upper_arm + forearm) * unit * reach_k)
	var tension := Vector4.ZERO
	var now := Vector4.ZERO
	var on := 1.0 - exp(-dt * 31.0)
	var off := 1.0 - exp(-dt * (16.0 if ko else 9.1))
	var stamina := 0.0 if ko else 1.0 - 0.31 * clampf(winded, 0.0, 1.0)
	for i in 2:
		var near := i == 0
		var shoulder: Vector2 = j.na_sh if near else j.fa_sh
		var elbow: Vector2 = j.na_el if near else j.fa_el
		var wrist: Vector2 = j.na_wr if near else j.fa_wr
		var knee: Vector2 = j.nl_kn if near else j.fl_kn
		var ankle: Vector2 = j.nl_an if near else j.fl_an
		var toe: Vector2 = j.nl_toe if near else j.fl_toe
		var hand := hand_near if near else hand_far
		var upper := (elbow - shoulder).normalized()
		var thigh := (knee - hip).normalized()
		# Um quadro neutro, sem perna indicada, também zera o balanço.
		# Os pés da pose anterior ainda podem estar plantados no palco.
		if pose.has("nl_h" if near else "fl_h"):
			mount[1 + i] = rad_to_deg(atan2(thigh.x * dir, thigh.y))
		now[i] = clampf(wrist.distance_to(shoulder) / arm, 0.0, 1.0)
		now[2 + i] = clampf(ankle.distance_to(hip) / leg, 0.0, 1.0)
		# As abas acompanham o joelho. As alças dependem da elevação
		# do úmero, não do giro do atleta sobre a lona.
		tension[i] = now[2 + i]
		tension[2 + i] = smoothstep(-0.67, 0.88, upper.dot(up))
		var extend := clampf((now[i] - _span[i]) / dt, -3.6, 3.6) if _muscle_ready else 0.0
		var straighten := clampf((now[2 + i] - _span[2 + i]) / dt, -3.2, 3.2) if _muscle_ready else 0.0
		var closed := 1.0 - smoothstep(0.39, 0.98, now[i])
		var flexion := 1.0 - smoothstep(0.55, 0.99, now[2 + i])
		var planted := (1.0 - smoothstep(0.06, 0.30, -toe.y / unit)) * (1.0 - float(swing.nl if near else swing.fl))
		var rise := smoothstep(-0.92, 0.21, thigh.dot(up))
		var grip := maxf(0.0, hand.y)
		var hit := maxf(0.0, hand.z)
		var goal := Vector4(
			closed * (0.18 + 0.38 * guard_load) + 0.61 * grip + 0.27 * maxf(0.0, -extend),
			(1.0 - closed) * (0.35 * effort + 0.21 * tension[2 + i]) + 0.68 * hit + 0.32 * maxf(0.0, extend),
			(0.16 + 0.58 * flexion + 0.24 * effort) * planted + 0.43 * rise * (1.0 - flexion) + 0.32 * maxf(0.0, straighten),
			flexion * (0.26 + 0.34 * effort + 0.3 * rise) + 0.3 * maxf(0.0, -straighten))
		goal = goal.clamp(Vector4.ZERO, Vector4.ONE) * stamina
		var state: Vector4 = _activation[i] if _muscle_ready else goal
		for k in 4:
			state[k] = lerpf(state[k], goal[k], on if goal[k] > state[k] else off)
			pose[MUSCLES[2 * k + i]] = state[k]
		_activation[i] = state
	_span = now
	_muscle_ready = true
	return tension


## A torção do quadril e a abertura da base tensionam o gancho.
func waist_tension(p: Dictionary) -> float:
	var split := float(p.get("nl_h", 0.0)) - float(p.get("fl_h", 0.0))
	var twist := deg_to_rad(float(p.get("tw", 0.0)))
	return 0.037 * sin(twist) - 0.035 * smoothstep(36.0, 110.0, absf(split))


func _fabric_flex() -> float:
	var loose: float = Wardrobe.MOBILITY[_cut_index]
	if fem and _cut_index < 2:
		loose = 0.54
	return loose * Wardrobe.material(kit_fabric).x


## Impulso aplicado uma vez por contato, em coordenadas locais. A massa já
## foi considerada no palco. A roupa recebe mais impulso embaixo e na queda.
func secondary_impact(strength: float, zone: String) -> void:
	var force := clampf(strength, -1.9, 1.9)
	var upper := force * (0.16 if zone == "leg" else (0.46 if zone == "body" else 1.0))
	var lower := _fabric_flex() * force * (0.28 if zone == "head" else 1.0)
	_flex_v[0] += upper * 6.8
	_flex_v[1] += upper * 2.1 * tail_length
	_flex_v[6] += upper * beard_length * 14.0
	_flex_v[17] += upper * tail_length * 2.34
	_flex_v[18] += upper * beard_length * 4.9
	_flex_v[7] += upper * crown_flex * 3.4
	_flex_v[16] += absf(upper) * crown_flex * (2.2 if zone == "head" else -1.18)
	_fabric_motion.impact(force, zone)
	_flex_v[8] += lower * (2.0 if zone == "mat" else 0.86)
	# A borda leve sobe com o impacto e devolve o impulso à mola da
	# própria perna. A malha de compressão fica presa à coxa.
	if outfit == "" and not boxing and kit_cut not in ["sunga", "vale"]:
		var cloth := Wardrobe.material(kit_fabric)
		var kickback := absf(lower) * kit_fit / (cloth.y * (1.0 + 0.45 * sheen))
		kickback *= 0.44 if zone == "mat" else 1.0
		_flex_v[4] += minf(2.75, 1.94 * kickback)
		_flex_v[5] += minf(1.82, 1.21 * kickback)
	for i in 2:
		_flex_v[2+i] += lower * (1.9 if i == 0 else 1.1)
		_flex_v[11+i] += lower * (2.7 if i == 0 else -1.8)
	_flex_v[10] += upper * 1.65 * tail_length
	if fem:
		_flex_v[15] += force * (1.15 if zone == "body" else 0.39)


## Depois da resolução das pegadas, estima o contato da testa e da
## coroa com a cabeça e a curva do ombro do oponente, em unidades da luta.
func hair_pressure(other: Rig2D) -> float:
	if other == null or other == self or (crown_flex <= 0.001 and tail_length <= 0.001 and beard_length <= 0.001):
		return 0.0
	var mine := joints(0.0, 0.0, 1.0)
	var theirs := other.joints(0.0, 0.0, 1.0)
	var c: Vector2 = mine.head
	var up := (c - (mine.neck as Vector2)).normalized()
	var ahead := Vector2(-up.y, up.x) * dir
	var radius := float(mine.U) * R_HEAD
	var r := float(theirs.U) * R_HEAD
	var forehead := c + (up * 0.42 + ahead * 0.55) * radius
	var top := c + up * radius * (0.67 + 0.24 * crown_flex)
	var dz := (float(pose.get("zz", 0.0)) - float(other.pose.get("zz", 0.0))) * 0.35
	var closest := INF
	for q: Vector2 in [forehead, top]:
		q.y += dz
		var shoulder := Geometry2D.get_closest_point_to_segment(q, theirs.neck, theirs.sh)
		closest = minf(closest, minf(q.distance_to(theirs.head) - r, q.distance_to(shoulder) - 0.79 * r))
	return 1.0 - smoothstep(-0.08, 0.54 + 0.18 * crown_flex, closest / maxf(0.001, radius))


## Pêndulo de três elos na nuca. A direção aparente da gravidade acompanha
## a inclinação da cabeça e a aceleração do corpo nos dois eixos.
func secondary(dt: float) -> void:
	if dt <= 0.00001:
		return
	var tilt := float(pose.get("torso", 0.0)) + float(pose.get("head", 0.0)) * 0.5 - float(pose.get("rot", 0.0))
	var lift := float(pose.get("y", 0.0)) - 0.55 * float(pose.get("crouch", 0.0))
	var spin := float(pose.get("rot", 0.0))
	var crouch := float(pose.get("crouch", 0.0))
	var near_h := float(pose.get("nl_h", 0.0))
	var far_h := float(pose.get("fl_h", 0.0))
	# A coxa também gira no mergulho e na queda, mesmo sem uma mudança de guarda.
	var mount := PackedFloat32Array([tilt, near_h + spin + crouch * (28.0 if near_h >= far_h else 8.0),
		far_h + spin + crouch * (28.0 if far_h >= near_h else 8.0), px + dir * float(pose.get("x", 0.0)),
		lift, float(pose.get("tw", 0.0)), float(pose.get("na_s", 0.0)) + float(pose.get("torso", 0.0)),
		float(feet_up.nl) + float(feet_up.fl), float(feet_up.nl) - float(feet_up.fl)])
	if _mount.is_empty() or dir != _facing or dt > 0.24 or absf(_mount[3] - mount[3]) > 2.5 or absf(_mount[4] - lift) > 2.5:
		_mount = mount
		_panel_rate = Vector2.ZERO
		_head_speed = Vector2.ZERO
		_head_motion = Vector2.ZERO
		_fall_rise = 0.0
		_fabric_motion.reset(pose)
		_drape.reset(pose,dir != _facing and dt < 0.16)
		_muscle_ready = false
		_flex_q.fill(0.0)
		_flex_v.fill(0.0)
		_travel = 0.0
		_rise = 0.0
		_facing = dir
	var tension := Vector4.ZERO
	if outfit == "" or outfit == "walk":
		tension = _muscle_step(dt, mount)
	var velocity := clampf((mount[3] - _mount[3]) * dir / dt, -12.0, 12.0)
	var rise := clampf((mount[4] - _mount[4]) / dt, -12.0, 12.0)
	if pose.has("fall_mix"):
		rise = rise * (1.0 - clampf(float(pose.fall_mix), 0.0, 1.0)) + _fall_rise
	var accel := clampf((velocity - _travel) / dt, -90.0, 90.0)
	var vertical := clampf((rise - _rise) / dt, -110.0, 110.0)
	var turn_rate := wrapf(tilt - _mount[0], -180.0, 180.0) / dt
	var turn := clampf(turn_rate, -650.0, 650.0)
	# Um salto entre poses não representa uma cabeça girando à velocidade
	# máxima pelo quadro inteiro. Limitamos o impulso nesses cortes bruscos.
	var jump := smoothstep(710.0, 1380.0, absf(turn_rate))
	turn *= lerpf(1.0, minf(1.0, 0.012 / dt), jump)
	var twist := clampf(wrapf(mount[5] - _mount[5], -180.0, 180.0) / dt, -600.0, 600.0)
	var elastic := _fabric_flex()
	var cloth := Wardrobe.material(kit_fabric)
	var weave := Wardrobe.weave(kit_fabric)
	# A aba longa tem maior momento de inércia. O forro de compressão
	# reduz a velocidade relativa da sobreposição, mesmo em tecido leve.
	var swing_mass := 1.47 if boxing else (1.28 if kit_cut == "board" else (1.18 if kit_cut == "duplo" else 1.0))
	var hem_response := sqrt(weave.x / (cloth.y * swing_mass))
	var fabric_drag := clampf(cloth.z + maxf(0.0, 1.0 - elastic) * 0.19 + 0.036 * sheen, 0.45, 1.0)
	if kit_cut == "duplo":
		fabric_drag = minf(1.0, fabric_drag + 0.075)
	var n := clampi(ceili(dt * 180.0), 1, 44)
	var step := dt / float(n)
	var gravity := sin(deg_to_rad(tilt))
	var head_drive := _head_motion.dot(Vector2(cos(deg_to_rad(tilt)), -gravity))
	var tangential := accel * cos(deg_to_rad(tilt)) - vertical * gravity + 0.42 * head_drive
	# No referencial da cabeça, a ponta fica para trás tanto na rotação quanto na arrancada.
	# A posição de repouso da ponta é a vertical do mundo. A presilha
	# oferece mais resistência na raiz. O arrasto depende da velocidade
	# da cabeça (uma inclinação do tronco também desloca a nuca).
	var head_speed := velocity + 0.007 * turn + 0.72 * _head_speed.x
	var drag_air := clampf(head_speed * absf(head_speed) * 0.00155, -0.23, 0.23)
	var hang := clampf(wrapf(deg_to_rad(tilt), -PI, PI), -1.45, 1.45)
	if absf(wrapf(tilt, -180.0, 180.0)) > 165.0:
		hang *= smoothstep(0.0, 0.24, absf(gravity))
	var drive := clampf(0.63 * hang - 0.00155 * turn - 0.0052 * tangential - drag_air, -1.25, 1.25)
	# A troca de apoio já foi resolvida por step_feet. A subida e a
	# descida do pé carregam a mola sem um ciclo artificial de balanço.
	var contact := clampf(scalp_contact, 0.0, 1.0)
	var stride := clampf((mount[7] - _mount[7]) / dt, -2.7, 2.7)
	var transfer := clampf((mount[8] - _mount[8]) / dt, -2.7, 2.7)
	var bob := clampf(-_head_motion.y * 0.00056 - vertical * 0.0011 - rise * 0.012 - stride * 0.022 - (mount[7] + _mount[7]) * 0.12, -0.13, 0.13)
	var loose := 1.0 - 0.64 * contact
	# Os fios úmidos ganham massa e formam grupos. A ponta ainda oscila,
	# mas se separa menos da mecha. Só usamos canais gravados no replay.
	var damp := smoothstep(0.15, 0.93, sheen)
	var coil := 1.0 if bool(hair_shape.get("curly", false)) else 0.0
	var bind := clampf(0.44 * damp + 0.23 * _braid_tension + 0.1 * coil, 0.0, 0.76)
	_target[10] = tail_length * clampf(0.00052 * twist - velocity * 0.014 - 0.18 * drag_air + transfer * 0.047, -0.31, 0.31) * loose * (1.0 - bind)
	_target[0] = drive * (1.0 - 0.29 * contact) + tail_length * bob * 0.52 * loose
	_target[6] = beard_length * (0.73 * drive + 0.23 * gravity + bob * 0.83) * loose * (1.0 - damp * 0.16)
	_target[7] = crown_flex * ((drive * 0.14 - 0.055 * gravity + transfer * 0.012) * loose - contact * 0.083)
	# A massa dos cachos abaixa no contato e volta ao soltar. A trança
	# presa junto ao couro quase não levanta. A ponta continua livre.
	_target[16] = crown_flex * (bob * loose * (1.0 - damp * 0.31 + 0.16 * coil) - contact * 0.181)
	_target[8] = elastic * clampf(-vertical * 0.00062 - rise * 0.0045, -0.063, 0.063)
	var reach := clampf(wrapf(mount[6] - _mount[6], -180.0, 180.0) / dt, -520.0, 520.0)
	_target[15] = clampf((0.000065 * reach - 0.000044 * twist + 0.00023 * vertical) * sqrt(cloth.x), -0.056, 0.056) if fem else 0.0
	var spread := smoothstep(32.0, 110.0, absf(near_h - far_h))
	var seated := smoothstep(0.2, 0.84, float(pose.get("sit", 0.0))) * (1.0 - smoothstep(0.03, 0.24, lift))
	var length := _hem_length()
	var pattern := _garment_cut()
	if outfit == "" and not boxing:
		# Comprimento efetivo do pêndulo e reserva de pano escolhidos
		# na ficha. Mantêm o mesmo integrador e os canais de replay.
		length *= kit_length
		pattern.x = length
		pattern.z *= kit_fit
		hem_response /= sqrt(maxf(0.82, kit_length))
	# A aba avança mais que a costura quando a perna freia. O
	# quadríceps da perna de apoio traciona o painel dianteiro.
	var slack := smoothstep(0.038,0.313,pattern.z)
	for i in 2:
		var rate := clampf(deg_to_rad(wrapf(mount[1+i] - _mount[1+i], -180.0, 180.0)) / dt, -10.0, 10.0)
		# A barra ultrapassa a coxa na frenagem. O filtro evita confundir
		# uma troca instantânea de pose com uma aceleração sustentada.
		var previous := _panel_rate[i]
		var omega := lerpf(previous, rate, 1.0 - exp(-23.0 * dt))
		_panel_rate[i] = omega
		var alpha := clampf((omega - previous) / dt, -82.0, 82.0)
		var angle := deg_to_rad(mount[1+i])
		var radial := Vector2(sin(angle), -cos(angle))
		var cross := Vector2(-radial.y, radial.x)
		var air := Vector2(velocity, rise)
		var transverse := air.dot(cross) + omega * length * 0.74
		var relief := 1.0
		if kit_cut in ["fenda","thai","duplo"]:
			relief -= 0.32 * smoothstep(0.04,0.19,absf(_flex_q[11+i])) + 0.12 * spread
		var ram := maxf(0.0, air.dot(radial)) * weave.w * relief
		var pressure := transverse * absf(transverse) * 0.00185 * weave.w * relief / cloth.y
		var inertia := Vector2(accel, vertical).dot(cross) + alpha * length * 0.85
		var tucked := smoothstep(17.0, 125.0, mount[1+i] - spin + float(pose.get("torso", 0.0)))
		var grounded := seated * (1.0 - smoothstep(0.08, 0.57, radial.y))
		var loose_panel := elastic * (1.0 - grounded * cloth.w) * (1.0 - 0.16 * spread)
		var support := float(pose.get("quad_nl" if i == 0 else "quad_fl",0.0))
		var taut := clampf(tension[i] * (0.38 + 0.62 * support),0.0,1.0)
		loose_panel *= 1.0 - taut * (0.33 - 0.2 * slack)
		# Gravidade no eixo da coxa e força centrífuga em sentidos
		# opostos na perna erguida. Ao fechar a guarda o tecido acumula.
		var lift_hem := tucked * 0.076 + maxf(radial.y, 0.0) * 0.104 + absf(radial.x) * 0.017 + ram * 0.009
		lift_hem += absf(omega) * 0.008 - omega * omega * length * 0.00124
		var fold := -inertia * 0.00092 - 0.055 * radial.x - omega * 0.0084 - pressure * 0.31
		var turn_leg := omega * 0.022 + alpha * 0.0013 + twist * (0.00016 if i == 0 else -0.00016)
		# Inércia da bainha ao inverter o passo. A defasagem entre
		# abertura e dobra enrola o cetim ao redor da coxa. Estes
		# deslocamentos já integram a pose persistida pela transmissão.
		var lag := slack * (omega * length * 0.007 + alpha * length * length * 0.00056)
		fold -= lag + _flex_q[11+i] * 0.164 * slack
		lift_hem += (1.0 - taut) * absf(lag) * 0.23
		_target[2+i] = loose_panel * clampf(fold, -0.148, 0.148)
		_target[4+i] = loose_panel * clampf(lift_hem, -0.037, 0.134)
		# A fenda abre sob a tração do quadril e começa a fechar
		# enquanto a borda livre ainda acompanha a extensão da perna.
		var opening := clampf(pressure + turn_leg + lag * 0.64, -0.182, 0.182) + 0.071 * tucked
		_target[11+i] = loose_panel * opening
	var rates := PackedFloat32Array([24.0 - 7.0 * tail_length + 3.2 * _braid_tension, 17.0 - 6.0 * tail_length + 1.1 * _braid_tension,
		31.0 - 7.0 * elastic, 31.0 - 7.0 * elastic, 34.0, 34.0, 38.0 - 29.0 * beard_length,
		45.0 - 20.0 * crown_flex, 38.0 - 13.0 * elastic, 16.0 - 6.3 * tail_length, 14.0, 28.0 - 9.0 * elastic, 28.0 - 9.0 * elastic,
		27.0 - 11.0 * elastic, 27.0 - 11.0 * elastic, 36.0, 42.0 - 18.0 * crown_flex,
		22.0 - 6.6 * tail_length + 3.0 * _braid_tension, 33.0 - beard_length * 28.0])
	var resting := float(pose.get("sit", 0.0)) > 0.5 and lift <= 0.05
	# A onda viaja da nuca à ponta. Os dois feixes de uma trança têm
	# massas diferentes. A barba recebe o giro da mandíbula com atraso.
	var fan := tail_length * (1.0 - bind) * loose
	var extension := smoothstep(0.058, 0.43, beard_length)
	for substep in n:
		_target[17] = fan * (0.61 * (_flex_q[1] - _flex_q[0]) - 0.026 * _flex_v[1] + 0.0021 * head_drive + bob)
		_target[18] = extension * (0.81 * _flex_q[6] + 0.14 * gravity - 0.0016 * tangential + bob * 0.74) * loose
		_target[1] = 0.72 * _flex_q[0] + 0.42 * hang - tangential * 0.0026 - drag_air * 0.32 + tail_length * bob * 0.22
		_target[9] = 0.74 * _flex_q[1] + 0.35 * hang - tangential * 0.0036 - drag_air * 0.4 + tail_length * bob * 0.38
		# A bainha livre segue a aba lateral com atraso e continua
		# enrolando quando a coxa já parou. Na compressão quase não ondula.
		for i in 2:
			_target[13+i] = elastic * (_flex_q[11+i] * 0.53 - _flex_q[2+i] * 0.41 + 0.007 * _flex_v[4+i] - 0.014 * _flex_v[11+i])
		for i in SOFT.size():
			var frequency := rates[i]
			var drag := 0.93 if resting else (0.49 if i < 2 or i == 6 or i >= 9 else 0.66)
			if (i >= 2 and i <= 5) or i == 8 or (i >= 11 and i <= 15):
				# A malha volta sem ondular, o cetim passa da posição de
				# repouso e a sarja pesada leva mais tempo para alcançar a coxa.
				frequency *= hem_response
				drag = clampf(fabric_drag + (0.17 if i <= 8 else 0.0), 0.93 if resting else 0.0, 1.0)
			if i == 16 or i == 7:
				drag = maxf(drag, minf(1.0, 0.51 + 0.47 * contact + damp * 0.21))
			elif i == 0 or i == 1 or i == 6 or i == 9 or i == 10 or i >= 17:
				var cohesion := damp * 0.14 if i == 6 or i == 18 else bind * 0.29
				drag = maxf(drag, minf(1.0, 0.49 + 0.27 * contact + cohesion))
				frequency *= 1.0 - damp * 0.12
			_flex_v[i] += step * (frequency * frequency * (_target[i] - _flex_q[i]) - 2.0 * drag * frequency * _flex_v[i])
			var high := float(FLEX_LIMIT[i])
			var low := -high
			if i == 1 or i == 9:
				# A trança não dobra em ângulo vivo mesmo num contragolpe.
				var prev := _flex_q[0 if i == 1 else 1]
				low = maxf(low, prev - 0.83)
				high = minf(high, prev + 0.83)
			var q := _flex_q[i] + step * _flex_v[i]
			_flex_q[i] = clampf(q, low, high)
			if (q >= high and _flex_v[i] > 0.0) or (q <= low and _flex_v[i] < 0.0):
				_flex_v[i] = 0.0
	for i in SOFT.size():
		pose[SOFT[i]] = _flex_q[i]
	if outfit == "" or outfit == "walk":
		var cloth_step := SkinQuality.of("pano")
		_hang_dt += dt
		if cloth_step == 0:
			_fabric_motion.reset(pose)
			_drape.reset(pose, false)
		# Simples: a mola do pano anda um quadro sim, um não, com o tempo dos dois.
		if cloth_step == 0 or cloth_step == 1 and _hang_dt < 0.03:
			_travel = velocity
			_rise = rise
			_mount = mount
			return
		if cloth_step == 1:
			dt = _hang_dt
		_hang_dt = 0.0
		var waist_pull := _fabric_motion.step(dt, pose, mount, Vector2(velocity, rise), Vector2(accel, vertical), _panel_rate,
			twist, seated, elastic, pattern, cloth, weave, fem, tension, damp, _hip_height / height_k, 0.39 * leg_k)
		_drape.step(dt,pose,turn,twist,Vector2(velocity,rise),Vector2(accel,vertical),_panel_rate,
			elastic,maxf(tail_length,crown_flex*0.55),damp,contact,1.0-seated,waist_pull)
	_travel = velocity
	_rise = rise
	_mount = mount


# Faixas locais, em graus. A extensão do joelho só pode ser negativa
# na pose bruta, antes da adição do agachamento. A rotação de uma
# queda pertence ao corpo inteiro, nunca ao cotovelo ou ao joelho.
const MAX_ELBOW := 153.0
const MAX_KNEE := 156.0


static func pose_delta(k: String, current: float, target: float) -> float:
	match k:
		"na_e","fa_e":
			# Não interpolar dobradiças pela volta mais curta do círculo:
			# de flexão a extensão é preciso abrir pelo mesmo lado.
			return clampf(_local_angle(target),0.0,MAX_ELBOW) - _local_angle(current)
		"nl_k","fl_k":
			return clampf(_local_angle(target),-55.0,MAX_KNEE) - _local_angle(current)
		"na_s","fa_s":
			return clampf(_local_angle(target),-82.0,202.0) - _local_angle(current)
		"nl_h","fl_h":
			return clampf(_hip_angle(target),-148.0,168.0) - _hip_angle(current)
		"rot","torso","head","tw":
			var gap := target-current
			return wrapf(gap,-180.0,180.0) if absf(gap)>180.0 else gap
	return target-current


# Coloca a descontinuidade angular na extensão atrás das costas, fora
# das amplitudes atingíveis. +179 e -179 passam a ser vizinhos.
static func _local_angle(angle: float) -> float:
	return angle if angle >= -120.0 and angle < 240.0 else wrapf(angle,-120.0,240.0)


# O chute de costas gira a pelve no eixo vertical. A projeção da
# coxa aponta para trás, ainda com a dobra natural do joelho.
static func _hip_angle(angle: float) -> float:
	return angle if angle >= -160.0 and angle < 200.0 else wrapf(angle,-160.0,200.0)


## Canais que giram e canais que só somam. Os dois juntos são `KEYS`; os 70 e tantos do segundo grupo
## (tecido, cabelo, músculos) não passam pela conta de ângulo.
const ANGLES := ["rot", "torso", "head", "tw", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "nl_k", "fl_h", "fl_k"]
static var _scalars: Array = KEYS.filter(func(k: String) -> bool: return k not in ANGLES)


static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	# A placa do intervalo é erguida de frente para a câmera. O braço
	# de trás projeta-se ao contrário enquanto segura a outra borda.
	var board := float(b.get("fa_s",0.0))>202.0 and float(b.get("fa_e",0.0))<0.0
	for k: String in ANGLES:
		var current := float(a.get(k,0.0))
		var target := float(b.get(k,current))
		out[k] = lerpf(current,target,t) if board and k in ["fa_s","fa_e"] else current+pose_delta(k,current,target)*t
	for k: String in _scalars:
		var current := float(a.get(k,0.0))
		out[k] = current+(float(b.get(k,current))-current)*t
	return out


## Ponto a partir de um ângulo (0 = para baixo, + para a frente).
func _dirv(deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	return Vector2(sin(a) * dir, cos(a))


## Onde fica, em U e em relação ao quadril, o ponto que segura o corpo na pose `p`: "pes" (meio dos
## tornozelos), "joelhos", "quadril" ou "cabeca". A queda do nocaute gira o corpo em volta dele.
func pivot_x(p: Dictionary, what: String) -> float:
	if what == "quadril":
		return 0.0
	var j := joints_for(p)
	if what == "cabeca":
		return (j["head"] as Vector2).x
	var k := "_kn" if what == "joelhos" else "_an"
	return ((j["nl" + k] as Vector2).x + (j["fl" + k] as Vector2).x) * 0.5


## Juntas da pose `p` (sem mexer na pose atual), em U, com o quadril na origem e x para a frente.
func joints_for(p: Dictionary) -> Dictionary:
	var keep := pose
	pose = p
	var j := _joints_at(Vector2.ZERO, 1.0)
	pose = keep
	return j


## Corpo de pé na lona (dá para plantar os pés).
func grounded() -> bool:
	return float(pose.get("sit", 0.0)) <= 0.5 and absf(float(pose.get("rot", 0.0))) < 20.0 and float(pose.get("y", 0.0)) < 0.12


## Onde a pose pura poria cada pé: [x no palco (U), altura acima do pé de apoio (U do corpo)].
func _foot_fk() -> Dictionary:
	var j := _joints_at(Vector2.ZERO, 1.0)
	var low := -INF
	for k: String in ["nl_an", "fl_an"]:
		low = maxf(low, (j[k] as Vector2).y)
	var base := px + float(pose.get("x", 0.0)) * dir
	var out := {"base": base}
	for sd: String in ["nl", "fl"]:
		var an: Vector2 = j[sd + "_an"]
		out[sd] = [base + clampf(an.x, -FOOT_SPAN * height_k, FOOT_SPAN * height_k), (low - an.y) / height_k]
	if stride_out != Vector2.ZERO:
		out[lead() + "l"][0] += stride_out.x * dir * height_k
		out[rear() + "l"][0] += stride_out.y * dir * height_k
	return out


## 3.47: a base tem largura também no eixo da câmera. O pé de perto fica
## um pouco mais perto da lente e o de longe mais longe, como na guarda de
## verdade (antes os dois pisavam na mesma linha e a perna parecia recortada).
const STANCE_Z := 0.46


func stance_z(sd: String) -> float:
	return (STANCE_Z if sd == "nl" else -STANCE_Z) * height_k


## A vista 3D inverte qual lado do esqueleto é o da frente. O pé
## dianteiro mantém a sua posição na lona, mesmo no meio de uma passada.
## A profundidade relativa ao corredor do quadril muda de sinal.
func swap_view_support() -> void:
	var hand_before := hand_near
	hand_near = hand_far
	hand_far = hand_before
	for state: Dictionary in [feet, feet_up, feet_tap, foot_pitch, free, hold, swing, _free_w, _fstep]:
		var near_before: Variant = state.nl
		state.nl = state.fl
		state.fl = near_before
	var depth := _base_depth * 2.0
	var z := float(feet_depth.nl)
	feet_depth.nl = depth - float(feet_depth.fl)
	feet_depth.fl = depth - z
	if _gather_foot != "":
		_gather_foot = "nl" if _gather_foot == "fl" else "fl"
	var marks := {}
	for side: String in ["nl","fl"]:
		var step: Dictionary = _fstep[side]
		for key in ["z0","z1","edge"]:
			if step.has(key):
				step[key] = depth - float(step[key])
		if tread.has(side):
			var spot: Vector2 = tread[side]
			marks["nl" if side == "fl" else "fl"] = Vector2(spot.x,depth-spot.y)
	tread = marks


## O enquadramento pode girar entre dois passos. O calcanhar, a saída
## do pé que está no ar e a sua marca de pouso pertencem à mesma lona.
func follow_floor(change: Transform2D) -> void:
	if not plant or not _fbase_ok:
		return
	var root := change * Vector2(_fbase, _base_depth)
	_fbase = root.x
	_base_depth = root.y
	var pace := change.basis_xform(Vector2(_foot_speed, _depth_speed))
	_foot_speed = pace.x
	_depth_speed = pace.y
	for sd: String in ["nl", "fl"]:
		var mark := change * Vector2(feet[sd], feet_depth[sd])
		feet[sd] = mark.x
		feet_depth[sd] = mark.y
		var swing_state: Dictionary = _fstep[sd]
		if swing_state.is_empty():
			continue
		var start := change * Vector2(swing_state.from, swing_state.z0)
		var finish := change * Vector2(swing_state.to, swing_state.z1)
		if swing_state.has("edge"):
			swing_state.edge = (change * Vector2(swing_state.to, swing_state.edge)).y
		swing_state.bounds += Vector2.ONE * (finish.x - float(swing_state.to))
		swing_state.from = start.x
		swing_state.z0 = start.y
		swing_state.to = finish.x
		swing_state.z1 = finish.y


## Põe os dois pés onde a pose manda, sem passo (entrada em cena, virada, replay).
func reset_feet() -> void:
	_gather_foot = ""
	_frest = 0.0
	tread = {}
	_foot_speed = 0.0
	_foot_predict = 0.0
	_depth_speed = 0.0
	_base_depth = float(pose.get("orbit", 0.0))
	var fk := _foot_fk()
	for sd: String in ["nl", "fl"]:
		feet[sd] = float(fk[sd][0])
		feet_depth[sd] = _base_depth + stance_z(sd)
		feet_up[sd] = 0.0
		_fstep[sd] = {}
		foot_pitch[sd] = 0.0
		_free_w[sd] = 0.0
	_fbase = float(fk["base"])
	_fbase_ok = true


## Corrida de verdade (o árbitro que entra, quem venceu saindo para comemorar): os pés vêm da passada
## gravada em `run_cycle.gd`, e a fase anda com o caminho percorrido. Em apoio o pé fica no mesmo
## ponto da lona. Os passos curtos de `step_feet` não acompanham mais de dois metros por segundo.
const RunCycle := preload("res://scripts/ui/fight2d/run_cycle.gd")
var run_phase := 0.0


func run_feet(speed: float, dt: float) -> void:
	if not plant or dt <= 0.0:
		return
	var leg := (thigh_length + shin_length) * height_k
	var pace := absf(speed)
	var stride := leg * lerpf(0.9, 2.05, smoothstep(2.0, 14.0, pace))
	run_phase = fposmod(run_phase + pace * dt / stride, 1.0)
	_fbase = float(_foot_fk().base)
	_fbase_ok = true
	var way := signf(speed)
	var lift := smoothstep(1.0, 7.0, pace)
	var depth := float(pose.get("orbit", 0.0))
	tread = {}
	for sd: String in ["nl", "fl"]:
		var at := RunCycle.ankle(fposmod(run_phase + (0.0 if sd == "nl" else 0.5), 1.0))
		var goal := _fbase + way * at.x * stride
		# A entrada na corrida não troca o pé de lugar num quadro.
		feet[sd] = lerpf(float(feet[sd]) , goal, 1.0 - exp(-26.0 * dt)) if absf(float(feet[sd]) - goal) > 0.9 * height_k else goal
		feet_up[sd] = at.y * leg * lift
		feet_depth[sd] = depth + stance_z(sd) * 0.55
		feet_tap[sd] = 0.0
		foot_pitch[sd] = 0.0
		_free_w[sd] = 0.0
		_fstep[sd] = {}
	_foot_speed = clampf(speed, -14.0, 14.0)


## Previsão curta de pouso. Ao frear, o alvo acompanha o tempo que falta
## no ar. O segundo pé recolhe a base sem ultrapassar o pé que abriu.
func _foot_goal(home: float, remaining: float, bounds: Vector2) -> float:
	var travel := clampf(_foot_predict * (remaining + 0.034), -1.24 * step_k, 1.24 * step_k)
	return clampf(home + travel, bounds.x, bounds.y)


## O último terço da trajetória é um compromisso. A sola deixa e reencontra
## a lona com velocidade vertical zero. Na saída o calcanhar sobe primeiro,
## na chegada o antepé ou o calcanhar recebe a carga conforme o sentido.
func _swing_foot(sd: String, dt: float, home: float, must_land: bool) -> float:
	var step: Dictionary = _fstep[sd]
	var dur := float(step.dur)
	var t := minf(1.0, float(step.t) + dt / dur)
	if must_land or step.has("brake"):
		# O pé oposto vai sair para chutar ou checar. Encurta a passada,
		# toca o chão logo abaixo e preserva a posição enquanto dá apoio.
		var brake := minf(1.0, float(step.get("brake", 0.0)) + dt * 24.0)
		if brake < 1.0:
			var settle := 1.0 - smoothstep(0.0, 1.0, brake)
			step.brake = brake
			feet_up[sd] = float(feet_up[sd]) * settle
			foot_pitch[sd] = float(foot_pitch[sd]) * settle
			return 1.0 - brake
		step.to = float(feet[sd])
		step.from = float(feet[sd])
		step.z1 = float(feet_depth[sd])
		t = 1.0
	elif t < 0.68:
		var correction := 6.4 * dt * (1.0 - smoothstep(0.18, 0.68, t))
		var target := _foot_goal(home, dur * (1.0 - t), step.bounds)
		step.to = move_toward(float(step.to), target, correction)
		var depth := _base_depth + stance_z(sd) + _depth_speed * (dur * (1.0 - t) + 0.05)
		if step.has("edge"):
			depth = maxf(depth,step.edge) if sd == "nl" else minf(depth,step.edge)
		step.z1 = move_toward(float(step.z1), depth, correction * 0.62)
	step.t = t
	var arc := sin(PI * t)
	var stride := clampf(float(step.to) - float(step.from), -dur * 15.5, dur * 15.5)
	var phase := smoothstep(0.0, 1.0, t)
	feet[sd] = float(step.from) + stride * phase
	feet_depth[sd] = lerpf(float(step.z0), float(step.z1), phase)
	if floor_motion and step.has("edge"):
		# Limitar só a perna que está viajando. Recolher cedo demais
		# cruza os pés, tarde demais abre as pernas na inversão.
		var anchor := float(feet_depth["fl" if sd == "nl" else "nl"])
		var sign_z := 1.0 if sd == "nl" else -1.0
		var width := (float(feet_depth[sd]) - anchor) * sign_z
		var span := clampf(width, 0.53 * height_k, 2.74 * height_k)
		feet_depth[sd] = anchor + sign_z * lerpf(width, span, smoothstep(0.0, 0.46, t))
	feet_up[sd] = float(step.h) * arc * arc
	var direction := clampf(stride * dir * 2.0, -1.0, 1.0)
	foot_pitch[sd] = 0.13 * direction * sin(TAU * t) * arc
	if t >= 1.0:
		if float(step.h) > 0.1:
			steps_landed += 1
		_fstep[sd] = {}
		feet_up[sd] = 0.0
		foot_pitch[sd] = 0.0
	return 1.0 - t


## A sola resiste ao arrasto. Quando a base se afasta, sai primeiro o pé
## mais descarregado, considerando o sentido do deslocamento e o pivô.
func step_feet(dt: float) -> void:
	if not plant or dt <= 0.0:
		return
	if not walk_ahead or not tread.is_empty() or free.nl or free.fl:
		_gather_foot = ""
	for sd: String in tread:
		var spot: Vector2 = tread[sd]
		feet[sd] = spot.x
		feet_depth[sd] = spot.y
		feet_up[sd] = 0.0
		_fstep[sd] = {}
	tread = {}
	var fk := _foot_fk()
	var base := float(fk.base)
	if not _fbase_ok:
		reset_feet()
	var vel := clampf((base - _fbase) / dt, -14.0, 14.0)
	_fbase = base
	var depth := float(pose.get("orbit", 0.0))
	var side_limit := 6.8 if floor_motion else 3.0
	var lateral := clampf((depth - _base_depth) / dt, -side_limit, side_limit)
	_base_depth = depth
	_depth_speed = lerpf(_depth_speed, lateral, 1.0 - exp(-18.0 * dt))
	_foot_speed = lerpf(_foot_speed, vel, 1.0 - exp(-26.0 * dt))
	_foot_predict = vel + clampf(0.6 * (vel - _foot_speed), -1.3, 1.3)
	for sd: String in ["nl", "fl"]:
		_free_w[sd] = move_toward(float(_free_w[sd]), 1.0 if bool(free[sd]) else 0.0, dt * 14.0)
	var on_ground := grounded()
	var moving := absf(vel) > 0.6 or (walk_ahead and absf(lateral) > 0.45)
	_frest = 0.0 if moving else _frest + dt
	var busy := 0.0
	var single := false
	var leg_span := (thigh_length + shin_length) * height_k
	for sd: String in ["nl", "fl"]:
		var other := "fl" if sd == "nl" else "nl"
		var home := float(fk[sd][0])
		# Em volume a marca na lona só some quando a perna já não pesa nada nela: trocada na metade do
		# caminho, o pé do chute saltava de lugar num quadro.
		# A marca anterior também ancora a saída dos chutes em perfil.
		# Reposicioná-la com metade do peso sobre a sola puxava o joelho
		# de trás para a frente em apenas um quadro.
		var lift_off := 0.999 if full_step or unweight else 0.5
		if not on_ground or float(_free_w[sd]) > lift_off or float(fk[sd][1]) > 1.0:
			feet[sd] = home
			feet_depth[sd] = depth + stance_z(sd)
			feet_up[sd] = 0.0
			foot_pitch[sd] = 0.0
			_fstep[sd] = {}
			continue
		var alone := bool(free[other]) or float(_free_w[other]) > 0.06 or float(fk[other][1]) > 1.0
		single = single or alone
		if alone:
			feet_tap[sd] = 0.0
		if not (_fstep[sd] as Dictionary).is_empty():
			busy = maxf(busy, _swing_foot(sd, dt, home, alone))
		# Só há derrapagem se a base for de fato arrancada do alcance
		# anatômico (empurrão forte ou salto de posição).
		var span := (0.852 if (base - float(feet[sd])) * dir > 0 else 0.805) * leg_span
		if lunge > 0.0:
			span = lerpf(span, (0.59 if sd == rear() + "l" else 0.46) * leg_span, lunge)
		feet[sd] = clampf(float(feet[sd]), base - span, base + span)
	# O novo passo só começa quando o outro pé recebeu o peso.
	# Na entrada do soco o pé da frente sai mesmo com o de trás ainda pousando.
	var burst := lunge > 0.25 and (_fstep[lead() + "l"] as Dictionary).is_empty()
	if not on_ground or single or (busy > 0.0 and not burst):
		return
	var friction := clampf(1.0 + 0.22 * (inertia - 1.0) - 0.11 * leg_dmg, 0.82, 1.08)
	var travel_speed := Vector2(_foot_speed,_depth_speed).length() if walk_ahead else absf(_foot_speed)
	var pace := smoothstep(0.6, 5.4, travel_speed)
	var threshold := minf(0.42 * step_k, slide_max) if _frest < 0.22 else 0.16 * step_k
	# 3.47: andando, o pé sai antes de o quadril passar por cima dele
	# (antes a base escorregava sobre os dois pés parados até 0,42 U).
	# Só na movimentação livre: no golpe o apoio segue o passo planejado.
	if walk_ahead:
		threshold = lerpf(threshold, minf(threshold, 0.2 * step_k), smoothstep(0.5, 1.6, travel_speed))
	var lead_foot := lead() + "l"
	var rear_foot := "fl" if lead_foot == "nl" else "nl"
	var width := (float(fk[lead_foot][0]) - float(fk[rear_foot][0])) * dir
	var spacing := (float(feet[lead_foot]) - float(feet[rear_foot])) * dir
	var shuffle := width > 0.72 * height_k and step_k <= 1.0 and not _clothed()
	# Uma vez que o pé sai, seu tempo e arco ficam gravados até o pouso.
	# Na corrida ou no impacto a prioridade é refazer a base a tempo.
	var gait := Vector4.ONE
	if shuffle and style_motion.active:
		gait = style_motion.gait.lerp(Vector4.ONE, pace * 0.83)
		threshold = minf(threshold * gait.y, slide_max)
	var pick := ""
	var best := threshold * friction
	for sd: String in ["nl", "fl"]:
		if bool(free[sd]) or float(_free_w[sd]) > 0.06 or float(fk[sd][1]) > 1.0 or not (_fstep[sd] as Dictionary).is_empty():
			continue
		var other := "fl" if sd == "nl" else "nl"
		var span := float(feet[sd]) - float(feet[other])
		var weight := clampf((base - float(feet[other])) / span, 0.0, 1.0) if absf(span) > 0.15 else 0.5
		var pivot := clampf(float(pose.get(sd + "_pivot", 0.0)), 0.0, 1.0)
		var error := float(fk[sd][0]) - float(feet[sd])
		var priority := absf(error) - 0.13 * weight - 0.31 * pivot
		var side_gap := depth + stance_z(sd) - float(feet_depth[sd])
		var lateral_step := shuffle and absf(side_gap) > 0.14 * height_k
		if lateral_step:
			var near_first := (side_gap > 0.0) == (sd == "nl")
			var lateral_load := absf(side_gap) * 1.67 + (0.06 if near_first else 0.0)
			priority = maxf(priority, lateral_load - 0.14 * pivot)
		if shuffle and walk_ahead:
			# A reposição segue o primeiro apoio com um arco menor.
			# Na mudança de direção o pé que mais precisa abrir tem prioridade.
			if sd == _gather_foot and Vector2(error,side_gap).length() > 0.15 * height_k:
				priority += 0.26
			if lateral_step and absf(_depth_speed) > absf(_foot_speed):
				priority += 0.18 if (side_gap > 0.0) == (sd == "nl") else 0.0
		if shuffle and moving and absf(vel) > absf(lateral):
			# Na arrancada, abre com o pé da frente. No recuo abre
			# com o de trás. Assim que a base alarga, o outro recolhe.
			var opens := (vel * dir > 0.0) == (sd == lead_foot)
			var spread := spacing - width
			if error * vel > 0.0:
				priority += (0.30 - 0.34 * spread if opens else 0.31 * spread) + pace * 0.10
			elif absf(error) < width * 0.40 and not lateral_step:
				continue
		if lunge > 0.0 and sd == lead_foot and error * dir > 0.0:
			priority += 0.55 * lunge
		var next_gap := absf(base - float(feet[sd]) + _foot_speed * 0.10)
		priority += 0.64 * smoothstep(0.68, 0.83, next_gap / leg_span)
		if priority > best:
			best = priority
			pick = sd
	if pick == "":
		return
	var home := float(fk[pick][0])
	var e := absf(home - float(feet[pick]))
	var dur := clampf(0.14 + 0.055 * e, 0.14, 0.24) * (1.0 + (step_k - 1.0) * 0.55)
	dur *= 1.0 + 0.18 * (inertia - 1.0) + 0.12 * leg_dmg
	dur = lerpf(dur, 0.134 * step_k, pace)
	dur = maxf(0.127, dur / gait.x)
	if full_step:
		dur = clampf(dur * 1.42, 0.20, 0.27)
	var collect := shuffle and walk_ahead and pick == _gather_foot
	if collect:
		dur *= 0.91
	if floor_motion:
		# Passos curtos e alternados na órbita fechada. Não acelerar
		# o arco de uma perna que já havia saído do chão.
		dur = maxf(0.17, dur * lerpf(1.0, 0.84, smoothstep(1.4, 5.2, absf(_depth_speed))))
	var bounds := Vector2(-INF, INF)
	if shuffle:
		var other := float(feet[rear_foot if pick == lead_foot else lead_foot])
		var forward := dir if pick == lead_foot else -dir
		# Margem para frear com as duas pernas ainda de lados opostos.
		var first := other + forward * maxf(0.41 * height_k, width * 0.43)
		var last := other + forward * minf(1.14 * leg_span, width + 1.38 * height_k)
		bounds = Vector2(minf(first, last), maxf(first, last))
	var dest := _foot_goal(home, dur, bounds)
	var z0 := float(feet_depth[pick])
	var z1 := depth + stance_z(pick) + _depth_speed * (dur + 0.05)
	var edge := 0.0
	if shuffle and walk_ahead:
		edge = float(feet_depth["fl" if pick == "nl" else "nl"]) + stance_z(pick)
		z1 = maxf(z1,edge) if pick == "nl" else minf(z1,edge)
		if floor_motion:
			var outer := edge + 2.10 * signf(stance_z(pick)) * height_k
			z1 = clampf(z1, minf(edge, outer), maxf(edge, outer))
	var distance := Vector2(dest - float(feet[pick]), z1 - z0).length()
	if distance < 0.08 * height_k:
		return
	var height := clampf(0.048 + 0.14 * distance, 0.07, 0.32)
	height = clampf(height * gait.z, 0.055, 0.34)
	if collect:
		height *= 0.67
	_fstep[pick] = {"from": float(feet[pick]), "to": dest, "bounds": bounds,
		"z0": z0, "z1": z1, "t": 0.0, "dur": dur,
		"h": height * (1.0 if step_k <= 1.0 else 0.55)}
	if shuffle and walk_ahead:
		_fstep[pick].edge = edge
		_gather_foot = "" if collect else ("fl" if pick == "nl" else "nl")


## A mesma solução vale na passada, no pouso e em guarda no chão.
## O lado do joelho pertence ao referencial do atleta. Não depende
## da coordenada X da normal nem da posição da rótula no último quadro.
func _support_leg(j: Dictionary, side: String, target: Vector2, unit: float) -> void:
	var hip: Vector2 = j.hip
	var l1 := thigh_length*unit
	var l2 := shin_length*unit
	var v := target-hip
	var d := v.length()
	var minimum := sqrt(l1*l1+l2*l2+2.0*l1*l2*cos(deg_to_rad(MAX_KNEE)))
	var original: Vector2 = j[side+"_an"]-hip
	# Se o alvo passa pelo quadril, a direção de v deixa de existir.
	# Desfaz a correção de apoio antes desse ponto usando a pose da coxa.
	if d < minimum:
		v = original.lerp(v,smoothstep(0.0,minimum,d))
		d = v.length()
	var u := v/d if d>0.0001*unit else _dirv(float(pose.get("rot",0.0)))
	d = clampf(d,minimum,(l1+l2)*0.999)
	var mid := (l1*l1-l2*l2+d*d)/(2.0*d)
	var height := sqrt(maxf(0.0,l1*l1-mid*mid))
	j[side+"_kn"] = hip+u*mid+Vector2(u.y,-u.x)*(dir*height)
	j[side+"_an"] = hip+u*d


## Nomes das juntas prontos: juntar "nl" com "_kn" a cada leitura custava mais que a própria conta.
const LEGS := ["nl", "fl"]
const LEG_KN := ["nl_kn", "fl_kn"]
const LEG_AN := ["nl_an", "fl_an"]
const LEG_TOE := ["nl_toe", "fl_toe"]
const LEG_K := ["nl_k", "fl_k"]
const ARMS := ["na", "fa"]
const ARM_SH := ["na_sh", "fa_sh"]
const ARM_EL := ["na_el", "fa_el"]
const ARM_WR := ["na_wr", "fa_wr"]
const ARM_S := ["na_s", "fa_s"]
const ARM_E := ["na_e", "fa_e"]
const POINTS := ["hip", "waist", "neck", "head", "sh", "na_sh", "na_el", "na_wr", "fa_sh", "fa_el", "fa_wr",
	"nl_kn", "nl_an", "nl_toe", "fl_kn", "fl_an", "fl_toe"]


## Juntas em coordenadas do palco (pixels). `ground_y`: linha do chão; `U`: pixels por U. O ponto
## mais baixo do corpo (pé, quadril ou cabeça, se deitado) encosta no chão; `y` levanta do chão
## (pulo, joelhada voadora, arremesso).
func joints(origin_x: float, ground_y: float, U: float) -> Dictionary:
	var j := _joints_at(Vector2(origin_x + px * U + float(pose.get("x", 0.0)) * U * dir, 0.0), U)
	var low := -INF
	var Uh: float = j["U"]
	# Cada parte apoia pelo próprio raio: o joelho, a canela deitada, o quadril, o tronco e a cabeça.
	# Sentado ou deitado os pés não seguram o corpo: é a perna que se ajeita na lona (mais abaixo).
	# O peso sai do pé à medida que a bacia chega à lona. Não há uma
	# chave binária entre as duas soluções de apoio no meio da queda.
	var seat := smoothstep(0.24, 0.82, float(pose.get("sit", 0.0)))
	var sit := seat > 0.5
	var ankle_low := -INF
	for i in 2:
		var side: String = LEGS[i]
		var kn_k: String = LEG_KN[i]
		var an_k: String = LEG_AN[i]
		var kn0: Vector2 = j[kn_k]
		var an0: Vector2 = j[an_k]
		var sw := float(swing[side]) * 4.0 * Uh
		low = maxf(low, kn0.y + Uh * KNEE_R - sw)
		ankle_low = maxf(ankle_low, an0.y + Uh * 0.1 * (1.0 - absf((an0 - kn0).normalized().y)) - sw)
	for k: String in ["hip", "neck", "sh"]:
		low = maxf(low, (j[k] as Vector2).y + Uh * 0.35)
	low = maxf(low, (j["head"] as Vector2).y + Uh * 0.42)
	var fall_mix := clampf(float(pose.get("fall_mix", 0.0)), 0.0, 1.0)
	var floor_body := maxf(0.35 * Uh, maxf((j.head as Vector2).y + Uh * 0.42, (j.neck as Vector2).y + Uh * 0.35))
	low = lerpf(maxf(low, ankle_low), low, seat)
	if fall_mix > 0.0:
		# A bacia segue a trajetória calculada. Uma perna em balanço
		# absorve a diferença de altura pela dobra do joelho.
		low = lerpf(low, maxf(floor_body, float(pose.fall_height) * U), fall_mix)
	var lift := float(pose.get("y", 0.0)) * U
	var dy := ground_y - low - lift
	j["gy"] = ground_y
	var fell := Vector2(0, dy)
	for k: String in POINTS:
		j[k] += fell
	# A perna que está passando de um lado para o outro não atravessa a lona: passa pela frente do
	# corpo, e de lado isso aparece como a perna encurtada.
	var projected := 0
	for i in 2:
		var side: String = LEGS[i]
		var kn_k: String = LEG_KN[i]
		var an_k: String = LEG_AN[i]
		var toe_k: String = LEG_TOE[i]
		if float(swing[side]) <= 0.0:
			continue
		var kns: Vector2 = j[kn_k]
		var ans: Vector2 = j[an_k]
		var toes: Vector2 = j[toe_k]
		var hip: Vector2 = j.hip
		var factor := 1.0
		if kns.y>ground_y-KNEE_R*Uh:
			factor = minf(factor,(ground_y-KNEE_R*Uh-hip.y)/maxf(0.001,kns.y-hip.y))
		if ans.y>ground_y-0.06*Uh:
			factor = minf(factor,(ground_y-0.06*Uh-hip.y)/maxf(0.001,ans.y-hip.y))
		if factor>=1.0:
			continue
		# Uma mesma projeção nos dois ossos conserva a orientação.
		# Recortar as duas alturas separadamente invertia o joelho.
		factor = maxf(0.0,factor)
		var knee := Vector2(kns.x,lerpf(hip.y,kns.y,factor))
		var ankle := Vector2(ans.x,lerpf(hip.y,ans.y,factor))
		var axis := ankle-hip
		var dist := axis.length()
		if dist > 0.001*Uh:
			var u := axis/dist
			var normal := Vector2(u.y,-u.x)*dir
			var center := clampf((knee-hip).dot(u),dist*0.17,dist*0.83)
			var height := maxf(0.0,(knee-hip).dot(normal))
			# No limite da projeção a canela ainda não pode se fechar
			# sobre o fêmur. Calcula a altura do triângulo para 156°.
			var cot := 1.0/tan(deg_to_rad(180.0-MAX_KNEE))
			var half := dist*0.5*cot
			var maximum := half+sqrt(half*half+center*(dist-center))
			knee = hip+u*center+normal*minf(height,maximum)
		j[kn_k] = knee
		j[an_k] = ankle
		j[toe_k] = toes+ankle-ans
		projected |= 1 if side=="nl" else 2
	if fall_mix > 0.0:
		for i in 2:
			var side: String = LEGS[i]
			var kn_k: String = LEG_KN[i]
			var an_k: String = LEG_AN[i]
			var toe_k: String = LEG_TOE[i]
			var knee: Vector2 = j[kn_k]
			var ankle: Vector2 = j[an_k]
			var hip: Vector2 = j.hip
			var floor_knee := ground_y - KNEE_R * Uh
			var floor_heel := ground_y - Uh * 0.075
			if knee.y > floor_knee:
				# De bruços, o joelho recebe peso antes do tornozelo.
				# Resolve por ângulo para conservar ambos os ossos.
				var a := thigh_length * Uh
				var b := shin_length * Uh
				var pitch := acos(clampf((floor_knee - hip.y) / a, 0.0, 1.0))
				var sign_leg := signf((knee.x - hip.x) * dir)
				var upper := pitch * sign_leg
				var lower := atan2((ankle.x - knee.x) * dir, ankle.y - knee.y)
				knee = hip + _dirv(rad_to_deg(upper)) * a
				var flex := clampf(wrapf(upper - lower, -PI, PI), 0.035, deg_to_rad(MAX_KNEE))
				var below := acos(clampf((floor_heel - knee.y) / b, 0.0, 1.0))
				var shin := upper - flex
				if absf(shin) < below:
					shin = below if upper >= below else -below
				j[kn_k] = knee
				j[an_k] = knee + _dirv(rad_to_deg(shin)) * b
			elif ankle.y > floor_heel:
				_support_leg(j, side, Vector2(ankle.x, floor_heel), Uh)
			var leg_dir := (Vector2(j[an_k]) - Vector2(j[kn_k])).normalized()
			j[toe_k] = j[an_k] + Vector2(leg_dir.y, -leg_dir.x) * dir * 0.55 * Uh
	var planted := plant and not sit and grounded() and fall_mix <= 0.0
	var pw := {"nl": 0.0, "fl": 0.0}
	if planted:
		# O quadril desce o que faltar para as duas pernas alcançarem onde os pés estão (passada larga).
		# Na queda a sola vai soltando antes de grounded() desligar o
		# apoio a 20°. Um corte seco aqui fazia a canela saltar quase
		# um quarto de volta, sobretudo no replay em câmera lenta.
		var balance := 1.0 - smoothstep(10.0, 20.0, absf(float(pose.get("rot", 0.0))))
		var reach0 := (thigh_length + shin_length) * Uh * 0.985
		var drop := 0.0
		for i in 2:
			var side: String = LEGS[i]
			var an_k: String = LEG_AN[i]
			var h0 := (ground_y - (j[an_k] as Vector2).y) / Uh
			if projected & (1 if side=="nl" else 2):
				continue
			pw[side] = balance * (1.0 - smoothstep(0.75, 1.15, h0)) * (1.0 - float(_free_w[side]))
			var dxp := absf(origin_x + float(feet[side]) * U - (j["hip"] as Vector2).x)
			# O pé de trás apoia na ponta, com o calcanhar no ar (o mesmo `heel` do apoio abaixo).
			# Medir o alcance até a lona baixava o quadril um décimo da perna e dobrava o joelho da
			# frente para 120°: o atleta andava agachado, de pernas abertas.
			var behind := clampf(-(origin_x + float(feet[side]) * U - (j["hip"] as Vector2).x) * dir / (1.2 * Uh), 0.0, 1.0)
			var toes := 0.2 * behind * Uh
			var top := ground_y - toes - sqrt(maxf(0.0, reach0 * reach0 - minf(dxp, reach0) * minf(dxp, reach0)))
			drop = maxf(drop, (top - (j["hip"] as Vector2).y) * float(pw[side]))
		# A mesma transferência de peso solta o pé e libera a bacia.
		# Usa a elevação de decolagem, anterior ao ajuste de alcance do
		# punho, para não retroalimentar a solução do contato.
		var grip := 1.0 - smoothstep(0.0, 0.12, float(pose.get("step_lift", pose.get("y", 0.0))))
		grip *= 1.0 - smoothstep(0.12, 0.49, float(pose.get("sit", 0.0)))
		grip *= float(pose.get("sole_load", 1.0))
		pw.nl *= grip
		pw.fl *= grip
		# Acima de 0,86 a bacia sentava no calcanhar no cruzado: a ponta do pé de trás absorve o resto.
		drop = minf(drop, 0.86 * Uh) * grip
		if drop > 0.0:
			var sink := Vector2(0, drop)
			for k: String in POINTS:
				j[k] += sink
	if not sit:
		for i in 2:
			var side: String = LEGS[i]
			var kn_k: String = LEG_KN[i]
			var an_k: String = LEG_AN[i]
			var toe_k: String = LEG_TOE[i]
			var hipj: Vector2 = j["hip"]
			var kn: Vector2 = j[kn_k]
			var an: Vector2 = j[an_k]
			var td := ((j[toe_k] as Vector2) - an) / (0.55 * Uh)
			var h := (ground_y - an.y) / Uh
			# Só perna de quem está de pé: com o joelho na lona (ajoelhado, de bruços) o pé fica como
			# a canela deixou.
			var upleg := smoothstep(0.35, 0.75, (ground_y - kn.y) / Uh)
			var fwd := smoothstep(-0.3, 0.3, td.x * dir) * upleg
			# Pé que ficou perto do chão (o de trás, na base) desce até a lona: a perna estica o que
			# falta e o calcanhar fica um pouco levantado, apoiado na ponta.
			# Mesmo num chute muito baixo, a perna que está no ar não
			# procura apoio na lona. O retorno do peso segue a passada.
			var reach := (1.0 - smoothstep(0.55, 1.0, h)) * fwd * (1.0 - float(_free_w[side]))
			var wp := float(pw[side])
			var pitch := 0.0
			if wp > 0.0:
				# Pé plantado: a perna vai do quadril até onde ele pisou; esticada para trás, o
				# calcanhar levanta e o apoio fica na ponta.
				var l1p := thigh_length * Uh
				var l2p := shin_length * Uh
				var fx := origin_x + float(feet[side]) * U
				var back := clampf(-(fx - hipj.x) * dir / (1.2 * Uh), 0.0, 1.0)
				var far_k := clampf((Vector2(fx - hipj.x, ground_y - hipj.y).length() / (l1p + l2p) - 0.86) / 0.12, 0.0, 1.0)
				var roll := clampf(float(pose.get(side + "_pivot", 0.0)), 0.0, 1.0)
				var clearance := maxf(0.0, float(feet_up[side]) + float(feet_tap[side]))
				# Quanto mais o peso vai à frente, mais o calcanhar de trás
				# fica livre. O pivô roda sobre a bola, sem empurrar os dedos.
				var heel := 0.23 * back * far_k
				var pivot := 0.355 * smoothstep(0.0, 1.0, roll)
				pitch = (heel + pivot * (1.0 - heel / 0.48)) * (1.0 - smoothstep(0.0, 0.11, clearance))
				pitch = clampf(pitch + float(foot_pitch[side]), -0.15, 0.44)
				if pitch > 0.0:
					fx += dir * (0.55 - sqrt(0.55 * 0.55 - pitch * pitch)) * Uh
				var tgtp := an.lerp(Vector2(fx, ground_y - (clearance + maxf(0.0, pitch)) * Uh), wp)
				# Se o avanço do quadril esticar a perna inteira, elevar
				# o calcanhar no arco do pé antes de soltar o antepé.
				# Interseção da circunferência da sola com o alcance da perna.
				var span := (l1p + l2p) * 0.999
				if wp > 0.999 and clearance < 0.006 and pitch > 0.0 and hipj.distance_to(tgtp) > span:
					var sole := 0.55 * Uh
					var anchor := Vector2(origin_x + float(feet[side]) * U + dir * sole, ground_y - clearance * Uh)
					var length := anchor.distance_to(hipj)
					if length < span + sole and length > span - sole:
						var reach_axis := anchor.direction_to(hipj)
						var arc := (length * length + sole * sole - span * span) / (2.0 * length)
						var side_len := sqrt(maxf(0.0, sole * sole - arc * arc))
						var pivot_ankle := anchor + reach_axis * arc + reach_axis.orthogonal() * dir * side_len
						var raised := (anchor.y - pivot_ankle.y) / Uh
						if raised >= pitch and raised < 0.49 and (anchor.x - pivot_ankle.x) * dir > 0.0:
							pitch = raised
							tgtp = pivot_ankle
				_support_leg(j, side, tgtp, Uh)
				kn = j[kn_k]
				an = j[an_k]
				h = (ground_y - an.y) / Uh
				fwd = maxf(fwd, wp)
			elif lift <= 0.0 and h > 0.02 and reach > 0.0 and not (projected & (1 if side=="nl" else 2)):
				reach *= 1.0 - smoothstep(0.0, 0.5, seat)
				# O limite da passada só vale com os pés plantados. Durante
				# a queda ele puxava a perna estendida de volta ao quadril.
				var dx := clampf(an.x - hipj.x, -FOOT_SPAN * Uh, FOOT_SPAN * Uh) if plant else an.x - hipj.x
				var tgt := an.lerp(Vector2(hipj.x + dx, ground_y - minf(0.3 * h, 0.2) * Uh), reach)
				_support_leg(j, side, tgt, Uh)
				kn = j[kn_k]
				an = j[an_k]
				h = (ground_y - an.y) / Uh
			# De planta inteira na lona, apontando para a frente; com o calcanhar levantado a bola
			# do pé fica na lona. No ar o pé segue a canela.
			var toe := an + td * 0.55 * Uh
			# Em apoio, a orientação e a altura vêm da mesma trajetória.
			# No passo a sola precisa subir inteira, sem raspar a ponta.
			if wp > 0.999:
				toe = an + Vector2(dir * sqrt(0.55 * 0.55 - pitch * pitch), pitch) * Uh
			elif lift <= 0.0 and h < 0.5 and fwd > 0.0 and (h < 0.1 or toe.y > ground_y - 0.12 * Uh):
				var hh := clampf(h, 0.0, 0.5)
				var flat := Vector2(dir * sqrt(0.55 * 0.55 - hh * hh), hh) / 0.55
				td = td.lerp(flat, fwd).normalized()
				toe = an + td * 0.55 * Uh
			j[toe_k] = toe
	if sit:
		# Pernas no chão: sentado ou deitado, o pé que está perto da lona pisa nela (joelho para cima)
		# e a perna ao comprido deita nela, em vez de pairar ou afundar. Perna presa numa pegada
		# (gancho, guarda fechada) fica onde a pegada pôs.
		for i in 2:
			var side: String = LEGS[i]
			var kn_k: String = LEG_KN[i]
			var an_k: String = LEG_AN[i]
			var toe_k: String = LEG_TOE[i]
			if float(hold[side]) > 0.5 or projected & (1 if side=="nl" else 2):
				continue
			var kn: Vector2 = j[kn_k]
			var an: Vector2 = j[an_k]
			var h := (ground_y - an.y) / Uh
			var stand := smoothstep(0.1, 0.4, (an.y - kn.y) / (shin_length * Uh))
			var wgt := stand * (1.0 - smoothstep(0.7, 1.2, h)) + (1.0 - stand) * (1.0 - smoothstep(0.3, 0.7, absf(h - 0.1)))
			wgt *= (1.0 - float(hold[side]) * 2.0) * smoothstep(0.5, 1.0, seat)
			if wgt <= 0.001:
				continue
			var tgt := an.lerp(Vector2(an.x, ground_y - (1.0 - stand) * 0.1 * Uh), wgt)
			_support_leg(j, side, tgt, Uh)
			kn = j[kn_k]
			an = j[an_k]
			var along := (an - kn).normalized()
			var tdn := Vector2(along.y * dir, -along.x * dir)
			var flatv := Vector2(signf(tdn.x) if absf(tdn.x) > 0.05 else dir, 0.0)
			j[toe_k] = an + tdn.lerp(flatv, wgt * stand).normalized() * 0.55 * Uh
	# No ar o tornozelo solta: a ponta do pé cai (ninguém fica com o pé em esquadro fora do chão).
	for i in 2:
		var side: String = LEGS[i]
		var kn_k: String = LEG_KN[i]
		var an_k: String = LEG_AN[i]
		var toe_k: String = LEG_TOE[i]
		var an3: Vector2 = j[an_k]
		var air := smoothstep(0.35, 0.9, (ground_y - an3.y) / Uh)
		if air <= 0.0 or float(pw[side]) > 0.999:
			continue
		var td3 := ((j[toe_k] as Vector2) - an3).normalized()
		var al3 := (an3 - (j[kn_k] as Vector2)).normalized()
		# Perna que abraça o outro (guarda fechada, gancho) fica de ponta de pé esticada.
		# No chute frontal a dorsiflexão apresenta a planta ao alvo.
		var relax := FOOT_DROP + 24.0 * clampf(float(hold[side]), 0.0, 1.0)
		var pf := deg_to_rad(relax) * air
		if pose.has(side + "_teep"):
			var axis := Vector2.from_angle(float(pose[side + "_axis"]))
			var brace := clampf(td3.angle_to(axis) * dir, deg_to_rad(-18.0), deg_to_rad(25.0))
			pf = lerpf(pf, brace * air, float(pose[side + "_teep"]))
		var foot_dir := (td3 * cos(pf) + al3 * sin(pf)).normalized()
		# Ao se levantar, a canela ainda aponta para trás enquanto o tornozelo
		# se aproxima do solo. Desfaz a ponta de pé antes de receber o peso.
		if not sit and foot_dir.y > 0.0 and foot_dir.x * dir < 0.12:
			var landing := smoothstep(0.26, 0.59, al3.y) * (1.0 - smoothstep(0.59, 1.06, (ground_y - an3.y) / Uh))
			foot_dir = foot_dir.lerp(Vector2(0.12 * dir, 0.993), landing).normalized()
		j[toe_k] = an3 + foot_dir * 0.55 * Uh
	# A mão não entra na lona: o braço dobra o que precisar para ela ficar apoiada em cima.
	var hand_lim := ground_y - 0.12 * Uh
	for i in 2:
		var side: String = ARMS[i]
		var sh_k: String = ARM_SH[i]
		var el_k: String = ARM_EL[i]
		var wr_k: String = ARM_WR[i]
		var wr: Vector2 = j[wr_k]
		var el: Vector2 = j[el_k]
		if wr.y <= hand_lim and el.y <= hand_lim:
			continue
		var shp: Vector2 = j[sh_k]
		var la := upper_arm * Uh * reach_k
		var lb := forearm * Uh * reach_k
		var target := Vector2(wr.x,minf(wr.y,hand_lim))
		var v := target-shp
		var min_d := sqrt(la*la+lb*lb+2.0*la*lb*cos(deg_to_rad(MAX_ELBOW)))
		var d := clampf(v.length(),min_d,(la+lb)*0.999)
		var u := v.normalized() if v.length_squared()>Uh*Uh*0.0001 else Vector2(dir,0.0)
		# Ao apoiar a mão abaixo do ombro, o alvo pode ficar dentro
		# do raio mínimo. A mão então desliza no plano da lona.
		if shp.y+u.y*d>hand_lim:
			var uy := clampf((hand_lim-shp.y)/d,-1.0,1.0)
			u = Vector2((dir if absf(u.x)<0.001 else signf(u.x))*sqrt(1.0-uy*uy),uy)
		var a := (la*la-lb*lb+d*d)/(2.0*d)
		var height := sqrt(maxf(0.0,la*la-a*a))
		var base := shp+u*a
		var normal := Vector2(-u.y,u.x)*dir
		# O cotovelo abre em profundidade quando a lona impede a
		# flexão no plano da tela. A projeção diminui continuamente
		# sem trocar de lado ou arrastar a mão para trás do ombro.
		var elbow := base+normal*height
		if normal.y>0.0:
			var room := maxf(0.0,hand_lim-base.y)
			if room<height*normal.y:
				# Com a mão quase embaixo do ombro a flexão some de um quadro para o outro.
				# Aí o cotovelo desliza rente à lona, e só recolhe quando a mão se afasta.
				var flat := Vector2(signf(normal.x)*sqrt(maxf(0.0,height*height-room*room)),room)
				elbow = base+flat.lerp(normal*room/normal.y,smoothstep(0.3,0.9,absf(u.x)))
		j[el_k] = elbow
		j[wr_k] = shp+u*d
	if true:
		# Ajoelhado, sentado ou de bruços o pé não entra na lona: deita com o peito do pé no chão
		# (segue a canela) ou, se nem assim couber, apoia na lona.
		var lim := ground_y + 0.03 * Uh
		var fl_len := 0.55 * Uh
		for i in 2:
			var side: String = LEGS[i]
			var kn_k: String = LEG_KN[i]
			var an_k: String = LEG_AN[i]
			var toe_k: String = LEG_TOE[i]
			var an2: Vector2 = j[an_k]
			var toe2: Vector2 = j[toe_k]
			var knee: Vector2 = j[kn_k]
			var along := (an2 - knee).normalized()
			# Com a tíbia já deitada, o apoio passa ao peito do pé.
			# O sinal de toe.x é instável bem no ponto em que a ponta
			# passaria para trás. Usar a direção da tíbia evita virar o
			# pé contra o joelho numa queda ou ao levantar da montada.
			if along.x * dir < -0.80 and along.y < 0.48 and ground_y - an2.y < 0.59 * Uh \
					and float(hold[side]) < 0.5 and float(pw[side]) < 0.5 and ground_y - knee.y < 0.79 * Uh:
				var pitch := clampf((ground_y - an2.y - 0.13 * Uh) / fl_len, -0.04, 0.77)
				j[toe_k] = an2 + Vector2(-dir * sqrt(1.0 - pitch * pitch), pitch) * fl_len
				continue
			if toe2.y <= lim:
				continue
			var cand := an2 + along * fl_len
			# Perna de pé (canela mais em pé que deitada) não deita o pé atrás dela: apoia a bola
			# do pé na lona, com o calcanhar levantado, do lado para onde o pé já apontava.
			if along.y > 0.5 and not sit:
				cand.y = lim + 1.0
			if cand.y > lim:
				# A canela entra na lona (perna de pé): o pé fica do lado para onde já apontava, só sobe
				# até a lona. Seguir a inclinação da canela virava o pé para trás em toda base com o
				# joelho na frente do tornozelo.
				var dyy := clampf(lim - an2.y, -fl_len, fl_len)
				var tx := toe2.x - an2.x
				var sx := signf(tx) if absf(tx) > 0.05 * fl_len else (signf(along.x) if absf(along.x) > 0.05 else dir)
				cand = an2 + Vector2(sx * sqrt(maxf(0.0, fl_len * fl_len - dyy * dyy)), dyy)
			j[toe_k] = cand
	return j


func _joints_at(hip: Vector2, U: float) -> Dictionary:
	var p := pose
	var Uh := U * height_k
	var rot := float(p.get("rot", 0.0))
	var torso_deg := 180.0 - float(p.get("torso", 0.0)) + rot
	# Pelve, lombar e caixa torácica dobram em torno de centros distintos.
	var flex := clampf(float(p.get("spine", 0)), -28.0, 34.0)
	var waist := hip + _dirv(torso_deg + flex * 0.48) * torso_length * 0.42 * Uh
	var chest_axis := _dirv(torso_deg - flex * 0.60)
	var neck := waist + chest_axis * torso_length * 0.58 * Uh
	var head_c := neck + _dirv(torso_deg - float(p.get("head", 0.0)) * 0.5) * (neck_length + R_HEAD) * Uh
	var sh := neck - chest_axis * (0.12 - 0.025 * float(p.get("rib", 0))) * Uh
	var j := {"hip": hip, "waist": waist, "neck": neck, "head": head_c, "sh": sh, "U": Uh, "torso_deg": torso_deg}
	for i in 2:
		var side: String = ARMS[i]
		var sh_k: String = ARM_SH[i]
		var el_k: String = ARM_EL[i]
		var wr_k: String = ARM_WR[i]
		var s_k: String = ARM_S[i]
		var e_k: String = ARM_E[i]
		var shoulder := _local_angle(float(p.get(s_k,40.0)))
		var bend := _local_angle(float(p.get(e_k,90.0)))
		if outfit != "ring":
			# No overhand antigo o antebraço caía para frente à custa
			# de um cotovelo negativo. A rotação do úmero preserva a
			# direção da mão, sem forçar a dobradiça para trás.
			if bend < 0.0:
				var rad := deg_to_rad(bend)
				shoulder += 2.0*rad_to_deg(atan2(forearm*sin(rad),upper_arm+forearm*cos(rad)))
				bend = -bend
			bend = minf(MAX_ELBOW,bend)
			# A elevação se mede no tórax. Uma flexão forte da coluna
			# também leva o ombro adiante, inclusive com o corpo deitado.
			var tilt := clampf(float(p.get("torso",0.0))+0.60*flex,-56.0,64.0)
			shoulder = clampf(shoulder+tilt,-82.0,207.0)-tilt
		var s_deg := shoulder+rot
		var e_deg := s_deg+bend
		var signed_side := 1.0 if side == "na" else -1.0
		var turn := (1.0 if lead() == "n" else -1.0) * sin(deg_to_rad(32.0 - float(p.get("tw", 0))))
		var front := Vector2(-chest_axis.y, chest_axis.x) * dir
		# A escápula desliza sobre as costelas conforme o braço sobe e se
		# estende. A inclinação do tórax entra antes da rotação da câmera.
		var elevation := (1.0 + _dirv(s_deg).dot(chest_axis)) * 0.5
		var lift := smoothstep(0.16, 0.84, elevation)
		var reach := maxf(0.0, _dirv(s_deg).dot(front)) * smoothstep(-0.45, 1.0, cos(deg_to_rad(e_deg - s_deg)))
		var socket := sh + front * Uh * (turn * signed_side * chest_k * 0.36 + lift * 0.073 + reach * 0.09) + chest_axis * Uh * (lift * 0.15 + reach * 0.05)
		j[sh_k] = socket
		var el := socket + _dirv(s_deg) * upper_arm * Uh * reach_k
		var wr := el + _dirv(e_deg) * forearm * Uh * reach_k
		j[el_k] = el
		j[wr_k] = wr
	# Base mais baixa: dobra os joelhos (a perna da frente mais que a de trás).
	var cr := clampf(float(p.get("crouch",0.0)),0.0,1.0)
	var near_h := _hip_angle(float(p.get("nl_h",0.0)))
	var far_h := _hip_angle(float(p.get("fl_h",0.0)))
	var front_weight := smoothstep(-4.0,4.0,near_h-far_h)
	for i in 2:
		var side: String = LEGS[i]
		var kn_k: String = LEG_KN[i]
		var an_k: String = LEG_AN[i]
		var toe_k: String = LEG_TOE[i]
		var k_k: String = LEG_K[i]
		# Transferência contínua ao cruzar a base. O teste binário de
		# perna dianteira saltava 20 graus ao passar pela outra coxa.
		var front := front_weight if side == "nl" else 1.0-front_weight
		var thigh := near_h if side == "nl" else far_h
		var h_deg := clampf(thigh+cr*(8.0+20.0*front),-148.0,168.0)+rot
		var knee := _local_angle(float(p.get(k_k,0.0)))+cr*(40.0+15.0*front)
		var k_deg := h_deg-clampf(knee,0.0,MAX_KNEE)
		var kn := hip + _dirv(h_deg) * thigh_length * Uh
		var an := kn + _dirv(k_deg) * shin_length * Uh
		j[kn_k] = kn
		j[an_k] = an
		j[toe_k] = an + _dirv(k_deg + 90.0) * 0.55 * Uh
	return j




# --- Desenho ---------------------------------------------------------------------------------
# O corpo é uma malha: cada membro é uma tira que segue o perfil anatômico do Body3D (deltoide,
# bíceps, antebraço; quadríceps, joelho, panturrilha), com sombra de volume em cada vértice. O
# tronco usa o mesmo perfil do 3D, visto um pouco de três quartos, e gira com o golpe: quem está
# com o lado da frente para a câmera mostra as costas, o outro mostra o peito.

const OL_COL := Color(0.05, 0.04, 0.06, 0.92)


## Contorno no tom escuro da própria peça (pele marrom-escura, calção na cor dele bem fechada), e
## não preto chapado: separa os corpos sem cara de desenho animado.
static func _ol_of(c: Color) -> Color:
	# Beirada da silhueta: a cor da peça bem escura e um pouco transparente (separa os dois corpos
	# embolados sem virar o traço preto de desenho animado).
	return Color(0.024 + c.r * 0.51, 0.023 + c.g * 0.45, 0.029 + c.b * 0.47, 0.57)
## Luz do ginásio: de cima, um pouco de lado e de frente (x e y da tela, z saindo da tela).
const LIGHT := Vector3(-0.33, -0.82, 0.47)
const AMB := 0.4
const DIF := 0.76
## Luz de recorte dos refletores atrás do octógono: uma beirada clara nos dois lados do volume,
## mais forte no lado de cima. É o que tira o boneco do papel.
const RIM := 0.42
## Quanto o lado de lá do corpo fica mais escuro.
const FAR := 0.72
## Pé de lado: [para a frente, sola, peito do pé], em comprimentos do pé a partir do osso do
## tornozelo. 1.52.1: calcanhar redondo saindo atrás da canela, o arco de fora quase encostando, a
## bola do pé, o vinco por baixo dos dedos e a ponta grossa e arredondada do dedão (antes a ponta
## afinava como uma sapatilha).
const FOOT_TAB := [
	[-0.31, 0.1, 0.175],
	[-0.3, 0.055, 0.21],
	[-0.27, 0.02, 0.24],
	[-0.22, 0.004, 0.27],
	[-0.15, 0.0, 0.325],
	[-0.06, 0.0, 0.37],
	[0.03, 0.004, 0.385],
	[0.11, 0.012, 0.375],
	[0.19, 0.02, 0.345],
	[0.27, 0.022, 0.305],
	[0.35, 0.016, 0.265],
	[0.43, 0.006, 0.228],
	[0.5, 0.0, 0.2],
	[0.56, 0.0, 0.181],
	[0.61, 0.013, 0.168],
	[0.66, 0.006, 0.17],
	[0.71, 0.002, 0.165],
	[0.75, 0.006, 0.152],
	[0.785, 0.022, 0.134],
	[0.805, 0.05, 0.108],
	[0.812, 0.078, 0.084],
]
## Arco de dentro: o pé de lá mostra o lado de dentro (arco alto, o dedão inteiro).
const FOOT_ARCH := 0.05
## Altura da perna (em U, do quadril) cuja pele o pé usa: a do tornozelo.
const FOOT_T := 3.5
## Altura do osso do tornozelo acima da sola (é em volta dele que o pé gira).
const ANKLE_H := 0.28
## Perna de lado, só do 2D: [do quadril, frente, trás]. Quadríceps, rótula para a frente, panturrilha
## cheia e o tornozelo fino acima do osso. O 3D continua com a tabela dele.
const LEG2D := [
	# Cabeça do fêmur coberta pela bacia. Projetar a raiz em arco
	# impede que uma quina apareça atrás do corpo ao levantar o joelho.
	[-0.145, 0.151, 0.179],
	[-0.097, 0.237, 0.262],
	[-0.038, 0.296, 0.316],
	[0.038, 0.342, 0.364],
	[0.135, 0.377, 0.389],
	[0.241, 0.392, 0.391],
	[0.434, 0.404, 0.377],
	[0.621, 0.404, 0.365],
	[0.80, 0.388, 0.354],
	[1.15, 0.345, 0.301],
	[1.39, 0.303, 0.267],
	[1.53, 0.274, 0.243],
	[1.66, 0.235, 0.221],
	[1.73, 0.237, 0.212],
	[1.76, 0.244, 0.207],
	[1.79, 0.249, 0.201],
	[1.82, 0.25, 0.195],
	[1.85, 0.249, 0.191],
	[1.88, 0.244, 0.19],
	[1.91, 0.234, 0.192],
	[1.94, 0.225, 0.198],
	[1.98, 0.216, 0.207],
	[2.065, 0.204, 0.236],
	[2.20, 0.195, 0.287],
	[2.39, 0.183, 0.312],
	[2.58, 0.177, 0.289],
	[2.82, 0.166, 0.232],
	[3.05, 0.149, 0.175],
	[3.27, 0.130, 0.141],
	[3.43, 0.123, 0.132],
	[3.51, 0.129, 0.136],
	[3.62, 0.132, 0.14],
	[3.70, 0.13, 0.136],
]
## Calça social de quem está vestido (árbitro, locutor, técnico), na mesma régua da perna: o pano
## cai reto da coxa e esconde joelho e panturrilha, com a barra larga por cima do sapato (1.56.0;
## antes a calça seguia a perna e parecia uma legging).
const PANTS2D := [
	[-0.08, 0.34, 0.37],
	[0.12, 0.41, 0.44],
	[0.45, 0.43, 0.42],
	[0.80, 0.41, 0.39],
	[1.15, 0.37, 0.35],
	[1.45, 0.335, 0.308],
	[1.70, 0.302, 0.287],
	[1.84, 0.315, 0.276],
	[2.00, 0.296, 0.273],
	[2.42, 0.269, 0.316],
	[2.90, 0.242, 0.269],
	[3.23, 0.226, 0.231],
	[3.37, 0.243, 0.25],
	[3.43, 0.228, 0.238],
	[3.54, 0.275, 0.258],
	[3.62, 0.257, 0.248],
	[3.70, 0.27, 0.26],
]
## Braço de lado, só do 2D: [do ombro, frente (bíceps), trás (tríceps)]. Capa do deltoide, bíceps e
## tríceps em alturas diferentes, ponta do cotovelo e o antebraço cheio perto dele.
const ARM2D := [
	[-0.213, 0.023, 0.023],
	[-0.209, 0.064, 0.063],
	[-0.191, 0.121, 0.126],
	[-0.14, 0.206, 0.218],
	[0.0, 0.289, 0.297],
	[0.14, 0.313, 0.317],
	[0.28, 0.306, 0.31],
	[0.42, 0.27, 0.284],
	[0.53, 0.254, 0.285],
	[0.69, 0.272, 0.288],
	[0.82, 0.273, 0.272],
	[1.0, 0.237, 0.237],
	[1.16, 0.199, 0.212],
	[1.23, 0.180, 0.205],
	[1.29, 0.169, 0.205],
	[1.32, 0.17, 0.207],
	[1.35, 0.18, 0.21],
	[1.385, 0.19, 0.205],
	[1.44, 0.205, 0.192],
	[1.55, 0.228, 0.184],
	[1.69, 0.23, 0.193],
	[1.95, 0.196, 0.176],
	[2.25, 0.15, 0.136],
	[2.45, 0.125, 0.115],
	[2.6, 0.115, 0.105],
]
## Cabeça de perfil (x para a frente, y para cima, em raios da cabeça): do alto, descendo pelo
## rosto e voltando pela mandíbula e pela nuca.
const HEAD_PTS := [
	Vector2(0.0, 1.0), Vector2(0.45, 0.93), Vector2(0.78, 0.68), Vector2(0.9, 0.38), Vector2(0.93, 0.19),
	Vector2(0.865, 0.08), Vector2(0.991, -0.105), Vector2(1.118, -0.239), Vector2(0.938, -0.30), Vector2(0.941, -0.407),
	Vector2(0.969, -0.493), Vector2(0.948, -0.565), Vector2(0.865, -0.65), Vector2(0.935, -0.896), Vector2(0.747, -1.0),
	Vector2(0.5, -0.97), Vector2(0.1, -0.8), Vector2(-0.12, -0.62), Vector2(-0.32, -0.52), Vector2(-0.55, -0.45),
	Vector2(-0.88, -0.2), Vector2(-1.0, 0.2), Vector2(-0.9, 0.6), Vector2(-0.6, 0.88), Vector2(-0.3, 0.98),
]

## Largura do contorno na passada de contorno (0 na passada normal).
var _ol := 0.0
# Linhas da tira em construção: centro, normal da frente, raio da frente e de trás, cor e t.
var _cs := PackedVector2Array()
var _ns := PackedVector2Array()
var _fr := PackedFloat32Array()
var _bk := PackedFloat32Array()
var _cl := PackedColorArray()
var _tt := PackedFloat32Array()
# Na boca do calção a malha tem colunas também na direção da barra.
# A transparência, a estampa e os pontos da costura seguem a mesma dobra.
var _hem_axis := Vector2.ZERO
var _hem_curl := 0.0
var _hem_wave := 0.0
var _pocket := 0.0
var _hem_vent := 0.0
var _waist_join := Vector2.ZERO
var _waist_normal := Vector2.RIGHT
var _vent_center := -0.30
var _vent_half := 0.17
var _hem_arc := 0.0
var _hem_dart := 0.0
var _hem_shear := 0.0
var _hem_low := Vector2.ZERO
var _hem_high := Vector2.ZERO
# Perfis prontos do físico (em U) e cabeça/cabelo de perfil (em raios da cabeça).
var _ready_k := -1.0
var _ready_anatomy := -1
var _contour: AthleteAnatomy.Contour
var _arm_p: Array = []
var _leg_p: Array = []
var _tor_p: Array = []
var _hp := PackedVector2Array()
var _facial_patch := PackedVector2Array()
var _facial_shade := PackedColorArray()
var _facial_hinge := 0
var _jaw_rim := PackedVector2Array()
var _jaw_tint := PackedColorArray()
var _socket_center := Vector2.ZERO
var _hair_main := PackedVector2Array()
var _hair_side := PackedVector2Array()
var _hair_floor := INF
var _hair_hang := PackedVector2Array()
var _hair_skin := PackedVector2Array()
var _hair_balls: Array = []
var _hair_strands: Array = []
var _beard_p := PackedVector2Array()
# Olho de perfil (1.75): branco em cunha (canto de trás fechado, frente redonda), cílio de cima,
# pálpebra de baixo, a dobra e a íris (x, y, meia altura), tudo em raios da cabeça a partir do olho.
var _eye_pts := PackedVector2Array()
var _eye_cols := PackedColorArray()
var _eye_lash := PackedVector2Array()
var _eye_low := PackedVector2Array()
var _eye_crease := PackedVector2Array()
var _eye_iris := Vector3.ZERO
var _ala := PackedVector2Array()
var _parts := {}
# Tatuagens (1.74.0, RigInk): as peças do lutador e, por peça, o desenho (gerado uma vez), a fita
# assada na escala em que aparece e as cores prontas por escurecimento.
var _inks: Array = []
var _ink_key := -1
var _ink_warps := 0
var _ink_data: Array = []
var _ink_bakes := 0
# Malha única do lutador (ver "Malha única"): pontos, cores e uvs em linhas de dois vértices.
var _mp := PackedVector2Array()
var _mc := PackedColorArray()
var _mu := PackedVector2Array()
# Cabeça pronta para a malha, em raios da cabeça: leque da pele, polígonos já em triângulos e os
# contornos em fita.
var _skull_scale := Vector2.ONE
var _freckles := PackedVector2Array()
var _hp_fan := PackedVector2Array()
var _head_uv := PackedVector2Array()
var _profile_border := PackedVector2Array()
var _profile_uv := PackedVector2Array()
var _hp_ring := PackedVector2Array()
var _main_tri := PackedVector2Array()
var _main_ring := PackedVector2Array()
var _scalp_uv := PackedVector2Array()
var _beard_uv := PackedVector2Array()
var _hair_colors := PackedColorArray()
var _beard_colors := PackedColorArray()
var _side_tri := PackedVector2Array()
# 1.74: pelo rente (máquina, degradê, nuca) em grade, com a transparência por vértice: cheio em
# cima, sumindo no degradê e esfumado na linha do cabelo (`_hairline`, em raios da cabeça).
var _hairline := PackedVector2Array()
var _hair_full := false
## Cabelo comprido preso para lutar (1.74): 0 solto, 1 duas tranças embutidas, 2 uma trança,
## 3 coque baixo, 4 coque no alto, 5 rabo baixo. Só lutador (`from_fighter`); a ring girl e o
## público continuam de cabelo solto.
var tie := 0
var _braids: Array = []
var _stub_tri := PackedVector2Array()
var _stub_cols := PackedColorArray()
var _stub_uv := PackedVector2Array()
var _hang_tri := PackedVector2Array()
var _hang_ring := PackedVector2Array()
var _hang_colors := PackedColorArray()
var _hang_uv := PackedVector2Array()
var _skin_tri := PackedVector2Array()
var _beard_tri := PackedVector2Array()
# Cabelo de verdade (1.46): contorno de fora do volume, mechas que seguem o penteado, cachos que
# quebram a silhueta, pontas soltas e a faixa de brilho. Tudo em raios da cabeça, pronto uma vez.
var _hair_outer := PackedVector2Array()
var _hair_flow: Array = []
var _hair_tuft: Array = []
var _hair_tips: Array = []
var _hair_sheen := PackedVector2Array()
var _hang_flow: Array = []
var _nape_hair := PackedVector2Array()
var _nape_colors := PackedColorArray()
var _nape_uv := PackedVector2Array()
var _hair_edge := PackedVector2Array()
var _woven := PackedVector2Array()
var _woven_col := PackedColorArray()
var _beard_gloss := PackedFloat32Array()
var _beard_roll := PackedFloat32Array()
var _fuzz := PackedVector2Array()
var _fuzz_col := PackedColorArray()
var _beard_bind := PackedVector3Array()
var _fuzz_bind := PackedVector3Array()
static var _strip_idx := PackedInt32Array()
static var _flat_uvs := {}
static var _zig := {}
static var _soft_ks := {}
static var _soft_uvs := {}
static var _circles := {}


## Tom da cor pela luz: sombra mais quente e saturada, luz puxando para o branco.
static func _tone(base: Color, b: float) -> Color:
	if b <= 1.0:
		return Color(base.r * 0.4, base.g * 0.33, base.b * 0.37, base.a).lerp(base, clampf((b - 0.3) / 0.7, 0.0, 1.0))
	return base.lerp(Color(minf(1.0, base.r * 1.32 + 0.03), minf(1.0, base.g * 1.3 + 0.03), minf(1.0, base.b * 1.26 + 0.03), base.a), minf(1.0, (b - 1.0) * 8.0))


## Perfil de membro: [t, frente, trás] da tabela, já na grossura do lutador; `cuts` duplica uma
## linha onde a cor muda (manga, barra). Com `step` a tabela é refinada em curva (o contorno fica
## redondo em vez de facetado).
static func _profile(tab: Array, k: float, cuts: Array = [], step: float = 0.0) -> Array:
	var ts := PackedFloat32Array()
	var fr := PackedFloat32Array()
	var bk := PackedFloat32Array()
	var all: Array = []
	for i in tab.size():
		var t0 := float(tab[i][0])
		all.append(t0)
		if step > 0.0 and i < tab.size() - 1:
			var t1 := float(tab[i + 1][0])
			var m := int(ceil((t1 - t0) / step - 0.01))
			for q in range(1, m):
				all.append(lerpf(t0, t1, float(q) / float(m)))
	for c: float in cuts:
		all.append(c)
		all.append(c + 0.0001)
	all.sort()
	for t: float in all:
		if step > 0.0:
			ts.append(t)
			fr.append(_curve_at(tab, t, 1) * k)
			bk.append(_curve_at(tab, t, 2) * k)
		else:
			var row := Body3D._row_at(tab, t)
			ts.append(t)
			fr.append(float(row[1]) * k)
			bk.append(float(row[2]) * k)
	return [ts, fr, bk]


## Coluna `col` da tabela na altura `t`, em curva suave pelos pontos (Hermite).
static func _curve_at(tab: Array, t: float, col: int) -> float:
	var n := tab.size()
	var i := 0
	while i < n - 2 and float(tab[i + 1][0]) < t:
		i += 1
	var t0 := float(tab[i][0])
	var t1 := float(tab[i + 1][0])
	var p0 := float(tab[i][col])
	var p1 := float(tab[i + 1][col])
	var h := maxf(0.0001, t1 - t0)
	var m0 := (p1 - p0) / h
	var m1 := m0
	if i > 0:
		m0 = (p1 - float(tab[i - 1][col])) / (t1 - float(tab[i - 1][0]))
	if i < n - 2:
		m1 = (float(tab[i + 2][col]) - p0) / (float(tab[i + 2][0]) - t0)
	var u := clampf((t - t0) / h, 0.0, 1.0)
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * p0 + (u3 - 2.0 * u2 + u) * h * m0 + (-2.0 * u3 + 3.0 * u2) * p1 + (u3 - u2) * h * m1


func _prep() -> void:
	var key := arm_k * 3.1 + leg_k * 5.3 + chest_k * 7.7 + belly * 11.0 + (100.0 if fem else 0.0) + float(["", "ref", "ring", "suit", "polo", "walk"].find(outfit)) * 1000.0 + float(tattoo) * 10000.0 \
		+ float(walk_top) * 100000.0
	if fem:
		key += bust * 13.0 + waist * 17.0 + hips * 19.0
	var anatomy_key := hash([face.get("anatomy", {}), face.get("stature_cm"), face.get("weight_kg"),
			face.get("body_fat"), face.get("muscle"), face.get("hips")])
	if is_equal_approx(key, _ready_k) and anatomy_key == _ready_anatomy:
		return
	_ready_k = key
	_ready_anatomy = anatomy_key
	_contour = AthleteAnatomy.Contour.new(face, float(face.get("stature_cm", 178.0)))
	# O relevo recebe a definição e a camada subcutânea contínuas. A linha
	# do atlas ainda seleciona a anatomia para o desenho sem material.
	var seed_skin := int(face.get("ink_seed", 0))
	skin_profile = Vector4(_contour.tone, _contour.soft, (seed_skin & 255) / 255.0, ((seed_skin >> 8) & 255) / 255.0)
	var is_ref := _clothed()
	var cuts: Array = []
	if is_ref:
		cuts = [2.18, 2.3] if outfit == "suit" else ([0.75, 0.84] if outfit == "polo" else [0.75])
	elif outfit == "walk":
		# Manga da camiseta (com a barra) ou do moletom até o punho (com o punho canelado).
		cuts = [0.75, 0.84] if walk_top == 1 else [2.12, 2.24]
	_arm_p = _profile(ARM2D, Body3D.arm_scale(self), cuts, 0.092)
	_leg_p = _profile(PANTS2D if is_ref else LEG2D, Body3D.leg_scale(self), [], 0.118)
	if not is_ref and face.has("anatomy"):
		# Volumes locais. A distância entre articulações continua vindo do esqueleto.
		var an: Dictionary = face.anatomy
		var athlete := outfit == "" or outfit == "walk"
		# A largura de perfil acompanha a vista frontal. O punho e a
		# articulação do cotovelo variam pouco em relação ao ventre muscular.
		var thickness := clampf(0.928 + 0.21 * (arm_k - 0.94), 0.885, 1.026)
		var flesh := lerpf(1.0, _contour.limb, 0.4)
		var frame := _contour.joint
		# Comprimento dos ventres em relação aos tendões. A massa é
		# distribuída entre as inserções sem deslocar cotovelo e joelho.
		var build := _contour.bulk
		var definition := _contour.tone * (1.0 - 0.69 * _contour.soft)
		var span := _contour.taper
		var arm_mass := clampf(0.104 * build - 0.063 * span + 0.041 * (definition - 0.5), -0.139, 0.135)
		var leg_mass := clampf(0.088 * build - 0.048 * span, -0.105, 0.113)
		var calf_shift := _attachment_shift(5)
		for i in _arm_p[0].size():
			var t := float(_arm_p[0][i])
			var cuff := 1.0 - smoothstep(0.12, 0.63, t)
			var fore := smoothstep(1.26, 1.6, t) * (1.0 - smoothstep(1.7, 2.44, t))
			# Os dois ventres do braço afunilam antes da articulação. A largura
			# óssea do punho varia menos que a massa muscular.
			var joint := smoothstep(0.84, 1.3, t) * (1.0 - smoothstep(1.37, 1.65, t))
			var wrist := smoothstep(1.95, 2.51, t)
			var k: float = (0.901 - 0.093 * joint + 0.082 * cuff + 0.051 * wrist) * (1.0 + cuff * (an.delts - 1.0) + fore * (an.forearms - 1.0))
			var peak := float(an.get("bicep_peak", 0.0))
			var belly_t := t + peak * smoothstep(0.21, 0.53, t) * (1.0 - smoothstep(0.78, 1.21, t))
			var bulge := smoothstep(0.27, 0.63, belly_t) * (1.0 - smoothstep(0.8, 1.22, belly_t))
			if athlete:
				var tendon := smoothstep(0.92, 1.20, t) * (1.0 - smoothstep(1.38, 1.69, t))
				var upper := thickness * flesh
				var lower := lerpf(upper, 0.94 * frame, 0.49)
				var volume := lerpf(upper, lower, smoothstep(1.25, 1.62, t))
				volume *= 1.0 - 0.072 * cuff + 0.029 * bulge
				# O volume total do braço já está em arm_scale. Distribuir o
				# restante pelo ventre sem engrossar a junta uma segunda vez.
				var arm_bias := 0.043 + 0.044 * smoothstep(-0.34,0.67,build) + 0.027 * span
				volume *= 1.0 + arm_mass * (0.37 + 0.34 * maxf(bulge, cuff))
				volume *= 1.0 - arm_bias * (bulge + 0.53 * fore + 0.49 * cuff)
				k *= lerpf(volume, frame, maxf(0.86 * tendon, wrist))
				# Acrômio mais achatado e sulco na inserção distal do deltoide.
				var insertion := smoothstep(0.29, 0.46, t) * (1.0 - smoothstep(0.46, 0.63, t))
				k *= 1.0 - insertion * 0.046 * definition
				# A cabeça longa do tríceps preenche o contorno posterior
				# antes do olécrano. A face anterior acompanha o rádio.
				var triceps := smoothstep(0.39, 0.83, t) * (1.0 - smoothstep(0.83, 1.28, t))
				var radial := smoothstep(1.29, 1.53, t) * (1.0 - smoothstep(1.53, 2.1, t))
				# A largura do punho vem do osso. Afinar o terço distal
				# em vez de prolongar o volume do flexor até a fita da luva.
				var distal := smoothstep(1.59,2.16,t)*(1.-smoothstep(2.24,2.49,t))
				_arm_p[2][i] *= 1.0 + (0.036 + 0.074 * definition) * triceps + 0.032 * fore - .093*distal
				_arm_p[1][i] *= 1.0 + (0.076 * definition - 0.037 * span) * radial - 0.045 * insertion - .072*distal
			k *= lerpf(1.0, float(an.get("wrists", 1.0)), wrist)
			_arm_p[1][i] *= 1.0 + peak * bulge * 0.76
			var extensor := smoothstep(0.15, 0.48, t) * (1.0 - smoothstep(0.69, 1.27, t))
			_arm_p[1][i] *= k * lerpf(1.0, an.biceps, bulge)
			_arm_p[2][i] *= k * lerpf(1.0, an.triceps, extensor)
		for i in _leg_p[0].size():
			var t := float(_leg_p[0][i])
			var quad := smoothstep(0.06, 0.54, t) * (1.0 - smoothstep(1.08, 1.64, t))
			_leg_p[1][i] *= lerpf(1.0, an.quads, quad)
			_leg_p[2][i] *= lerpf(1.0, an.hamstrings, quad)
			var calf := _calf_slide(t)
			_leg_p[0][i] -= calf * calf_shift
			_leg_p[1][i] *= 1.0 + calf * (an.calves - 1.0) * 0.38
			_leg_p[2][i] *= 1.0 + calf * (an.calves - 1.0)
			# Tuberosidade da tíbia abaixo da patela, tendão de Aquiles
			# mais fino que a panturrilha e o maléolo. A batata da perna
			# não acompanha o diâmetro da coxa por toda a extensão.
			if athlete:
				# Do trocanter à metade da coxa, a cobertura acompanha a
				# largura do quadril. A inserção distal converge para o osso.
				var proximal := 1.0 - smoothstep(0.08, 0.91, t)
				var root_mass := _contour.thigh_root - 1.0
				_leg_p[1][i] *= 1.0 + proximal * root_mass * 0.37
				_leg_p[2][i] *= 1.0 + proximal * (root_mass * 0.79 + 0.021 * _contour.tone)
				var knee := smoothstep(1.35, 1.71, t) * (1.0 - smoothstep(1.93, 2.23, t))
				var lower := smoothstep(2.57, 3.27, t)
				var broad := clampf(0.956 + 0.20 * (leg_k - 1.025), 0.88, 1.034)
				var leg := lerpf(1.0, broad * flesh, smoothstep(0.72, 1.21, t))
				# Saliente acima do lado interno do joelho e recuo do
				# posterior na direção da fossa poplítea. O sóleo se
				# prolonga mais em pernas de inserção baixa.
				var distal := smoothstep(0.88, 1.27, t) * (1.0 - smoothstep(1.32, 1.64, t))
				var soleus := smoothstep(2.28, 2.68, t) * (1.0 - smoothstep(2.68, 3.26, t))
				# A junção de vasto e quadríceps somava duas vezes a massa
				# ao dobrar a perna. Conservar o fêmur, a patela e a barra.
				var belly_mask := maxf(quad, 0.79 * distal)
				var bias := 0.037 + 0.032 * smoothstep(-0.34,0.67,build) + 0.015 * span
				leg *= 1.0 + leg_mass * (belly_mask + 0.62 * calf)
				leg *= 1.0 - bias * (belly_mask + 0.46 * calf)
				_leg_p[1][i] *= 1.0 + 0.081 * definition * distal
				_leg_p[2][i] *= 1.0 + (0.068 + 0.053 * build) * quad - 0.047 * definition * distal
				_leg_p[2][i] *= 1.0 + (0.07 - 0.046 * span) * soleus - 0.038 * calf
				var bone_width := frame / clampf(Body3D.leg_scale(self), 0.87, 1.37)
				leg = lerpf(leg, bone_width, maxf(0.85 * knee, lower * 0.77))
				var achilles := smoothstep(2.56, 3.2, t) * (1.0 - smoothstep(3.36, 3.56, t))
				var tubercle := smoothstep(1.91, 2.06, t) * (1.0 - smoothstep(2.06, 2.23, t))
				_leg_p[1][i] *= leg * (1.0 - 0.058 * knee + 0.057 * tubercle)
				_leg_p[2][i] *= leg * (1.0 - 0.094 * knee - 0.096 * achilles)
			var bone := lerpf(1.0, float(an.get("ankles", 1.0)), smoothstep(2.81, 3.39, t))
			_leg_p[1][i] *= bone
			_leg_p[2][i] *= bone
	if fem and not is_ref:
		# Coxa cheia e tornozelo fino
		var lts: PackedFloat32Array = _leg_p[0]
		var lfr: PackedFloat32Array = _leg_p[1]
		var lbk: PackedFloat32Array = _leg_p[2]
		for i in lts.size():
			var kk := 1.0 + (0.011 + 0.071 * hips) * (1.0 - smoothstep(0.27, 1.5, lts[i])) - 0.05 * smoothstep(2.9, 3.4, lts[i])
			# Panturrilha menos saltada que a do homem.
			var calf := 1.0 - 0.1 * exp(-pow((lts[i] - 2.5) / 0.35, 2.0))
			lfr[i] *= kk
			lbk[i] *= (kk + 0.05 * hips * (1.0 - smoothstep(0.1, 0.7, lts[i]))) * calf
	# Tronco: [y, frente, trás, faixa]. Faixas: 0 calção, 1 cós, 2 pele, 3 top, 4 camisa.
	var ys: Array = []
	for row: Array in Body3D.TORSO_TAB:
		if float(row[0]) <= 2.57:
			ys.append(float(row[0]))
	for c: float in [0.38, 0.48]:
		if not ys.has(c):
			ys.append(c)
	if not is_ref:
		# Mais vértices no arco inferior do que nos trechos quase retos.
		ys.append_array([-0.446, -0.439, -0.422, -0.396, -0.309, -0.135, 0.058, 0.248, 0.57])
	var ring := outfit == "ring"
	var walk := outfit == "walk"
	if walk:
		# A barra do moletom desce até o quadril e cobre o cós; a da camiseta para no cós.
		for c: float in [0.3, 0.56]:
			if not ys.has(c):
				ys.append(c)
	if fem and not is_ref:
		ys.append(2.19)
		for c: float in [1.72, 1.9, 2.09, 1.0, 0.0] + ([1.64, 0.3] if ring else []):
			if not ys.has(c):
				ys.append(c)
	ys.sort()
	var zone := func(y: float) -> int:
		# Ring girl: shortinho de cintura baixa e top curto (barriga de fora).
		if walk:
			if y <= (0.3 if walk_top >= 2 else 0.38):
				return 0
			if y <= 0.48 and walk_top == 1:
				return 1
			return 4
		if y <= (0.3 if ring else 0.38):
			return 0
		if y <= (0.38 if ring else 0.48):
			return 1
		if is_ref:
			return 4
		if fem and y >= (1.64 if ring else 1.5) and y <= 2.19:
			return 3
		return 2
	# Interpola o volume antes de separar as faixas de roupa. Assim peito e costas fazem
	# uma curva contínua e os limites do top e do calção seguem exatamente nos marcos.
	var volume: Array = []
	for y: float in ys:
		var row := Body3D.torso_row(self, y)
		var f := float(row[1]) + 0.22 * float(row[0])
		var b := float(row[2]) * 0.92 + 0.22 * float(row[0])
		if not is_ref and face.has("anatomy"):
			var rib := smoothstep(0.84, 1.64, y) * (1.0 - smoothstep(2.02, 2.4, y))
			var taper := float(face.anatomy.ribs) - 1.0
			var chest := smoothstep(1.45, 1.88, y) * (1.0 - smoothstep(2.01, 2.38, y))
			# A cintura é o ponto de menor seção, não a bainha do calção.
			# A alteração é progressiva e desaparece antes de chegar à axila.
			var rise := float(face.anatomy.get("waist_height", 0.0))
			var at_y := y - rise * smoothstep(0.28, 0.7, y) * (1.0 - smoothstep(0.91, 1.58, y))
			var waist_band := smoothstep(0.1, 0.55, at_y) * (1.0 - smoothstep(0.88, 1.5, at_y))
			var oblique := 1.0 + 0.066 * (exp(-pow((y - 0.83) / 0.32, 2)) - exp(-pow((at_y - 0.83) / 0.32, 2)))
			f *= oblique
			b *= oblique
			var belt: float = waist_band * (face.anatomy.waist - 1.0)
			f *= 1.0 + rib * taper * 0.55 + chest * (face.anatomy.pecs - 1.0) * 0.8 + belt * 0.68
			b *= 1.0 + rib * (taper * 0.55 + face.anatomy.lats - 1.0) + belt * 0.7
			b *= 1.0 - face.anatomy.slope * smoothstep(2.06, 2.52, y)
			if outfit == "":
				# Os planos costal e abdominal se encontram sem um degrau no
				# apêndice xifoide, mesmo na transição de pesos altos.
				var core := smoothstep(0.47, 0.96, y) * (1.0 - smoothstep(1.36, 1.75, y))
				var back := smoothstep(1.18, 1.83, y) * (1.0 - smoothstep(2.12, 2.51, y))
				f *= 1.0 + (0.047 * _contour.bulk - 0.038 * _contour.taper) * core
				b *= 1.0 + (0.052 * _contour.bulk + 0.041 * _contour.tone) * back
				# A largura lombar depende do tronco e da cobertura
				# abdominal. A escápula continua livre para girar.
				b *= 1.0 + (0.084 * _contour.bulk - 0.057 * _contour.taper + 0.083 * _contour.soft) * waist_band
				f += (0.009 + 0.028 * _contour.soft) * exp(-pow((y - 1.60) / 0.31, 2.0))
				if not fem:
					f -= 0.028 * chest * _contour.soft
		if not is_ref and y < 1.48:
			var profile := _contour.hip_profile(y, f, b)
			f = profile.x
			b = profile.y
		volume.append([y, f, b])
	if outfit == "":
		# Continuidade do perfil entre costelas e abdômen. Os samples da
		# tabela estão em alturas irregulares, portanto a média é ponderada.
		for pass_index in 2:
			var previous := float(volume[0][1])
			for i in range(1, volume.size() - 1):
				var cur := float(volume[i][1])
				var y := float(volume[i][0])
				if y > 0.64 and y < 2.08:
					var blend := inverse_lerp(float(volume[i-1][0]), float(volume[i+1][0]), y)
					var chord := lerpf(previous, float(volume[i+1][1]), blend)
					volume[i][1] = lerpf(cur, chord, 0.25 + 0.32 * _contour.soft)
				previous = cur
	_tor_p = []
	for i in volume.size():
		var y := float(volume[i][0])
		var f := float(volume[i][1])
		var b := float(volume[i][2])
		var z0: int = zone.call(y - 0.005)
		var z1: int = zone.call(y + 0.005)
		_tor_p.append([y, f, b, z0])
		if z1 != z0 and y < 2.5:
			_tor_p.append([y, f, b, z1])
		if i + 1 < volume.size() and (y >= 0.48 or outfit == ""):
			var end := float(volume[i + 1][0])
			var steps := ceili((end - y) / 0.069)
			for k in range(1, steps):
				var t := lerpf(y, end, float(k) / steps)
				_tor_p.append([t, _curve_at(volume, t, 1), _curve_at(volume, t, 2), z1])
	_prep_head()


func _begin() -> void:
	_cs = PackedVector2Array()
	_ns = PackedVector2Array()
	_fr = PackedFloat32Array()
	_bk = PackedFloat32Array()
	_cl = PackedColorArray()
	_tt = PackedFloat32Array()


func _row(c: Vector2, n: Vector2, f: float, b: float, col: Color, t: float = 0.0) -> void:
	_cs.append(c)
	_ns.append(n)
	_fr.append(f)
	_bk.append(b)
	_cl.append(col)
	_tt.append(t)


## Ponto da tira em construção: na altura `t`, de -1 (borda de trás) a 1 (borda da frente).
func _at(t: float, u: float) -> Vector2:
	var i := clampi(_tt.bsearch(t) - 1, 0, _tt.size() - 2)
	var k := clampf((t - _tt[i]) / maxf(0.0001, _tt[i + 1] - _tt[i]), 0.0, 1.0)
	var a := _cs[i] + _ns[i] * (u * (_fr[i] if u > 0.0 else _bk[i]))
	var b := _cs[i + 1] + _ns[i + 1] * (u * (_fr[i + 1] if u > 0.0 else _bk[i + 1]))
	var pos := a.lerp(b, k)
	if _hem_axis != Vector2.ZERO and t > _tt[-4]:
		pos += _hem_axis * (_hem_drop(u) * clampf(inverse_lerp(_tt[-4], _tt[-3], t), 0.0, 1.0))
	return pos


## Volume da tira: uma textura pequena com o sombreado de um cilindro (x: da borda de trás à da
## frente; y: para onde a normal da frente aponta em relação à luz). A placa de vídeo interpola,
## então cada linha da tira só precisa de dois vértices. As quatro linhas de baixo são brancas:
## é onde apontam as peças de cor chapada (UV_FLAT), que assim cabem na mesma malha.
const SHADE_MAX := 1.32
const SHADE_ROWS := 16
const SURFACE_TEXTURE := preload("res://assets/anatomy/fight_skin.png")
const FIBER_TEXTURE := preload("res://assets/anatomy/fibers.png")
const FIBER_Y := 24 + 192 * 10
const GLOSS_Y := FIBER_Y + 256
const SHADE_H := GLOSS_Y + 112
const ATLAS_W := 896.0
const SHADE_V0 := 0.5 / float(SHADE_H)
const SHADE_VK := 15.0 / float(SHADE_H)
const UV_FLAT := Vector2(0.5, 18.0 / float(SHADE_H))
## As quatro últimas linhas são brancas com a transparência indo de 0 (x = 0) a cheia (x = 1): é
## onde apontam as sombras e luzes suaves, que assim não precisam de cor por vértice.
const V_FADE := 22.0 / float(SHADE_H)
# Canto livre à direita das lâminas de brilho. Há uma guarda
# transparente em volta para a filtragem não trazer os texels vizinhos.
const SPOT_X := 776
const SPOT_Y := GLOSS_Y + 4
const SPOT_SIZE := 56
static var _spot_uv := PackedVector2Array([
	Vector2((SPOT_X + 1.5) / ATLAS_W, (SPOT_Y + 1.5) / SHADE_H),
	Vector2((SPOT_X + SPOT_SIZE - 1.5) / ATLAS_W, (SPOT_Y + 1.5) / SHADE_H),
	Vector2((SPOT_X + 1.5) / ATLAS_W, (SPOT_Y + SPOT_SIZE - 1.5) / SHADE_H),
	Vector2((SPOT_X + SPOT_SIZE - 1.5) / ATLAS_W, (SPOT_Y + SPOT_SIZE - 1.5) / SHADE_H),
])
const EAR_X := SPOT_X + SPOT_SIZE
const EAR_W := 64
const EAR_H := 102
# Espaço abaixo do halo. A nuca tem sua própria superfície iluminada.
const NAPE_RECT := Rect2i(SPOT_X, SPOT_Y + SPOT_SIZE + 2, SPOT_SIZE, 48)
static var _ear_uv := PackedVector2Array([
	Vector2((EAR_X + 0.5) / ATLAS_W, (SPOT_Y + 0.5) / SHADE_H),
	Vector2((EAR_X + EAR_W - 0.5) / ATLAS_W, (SPOT_Y + 0.5) / SHADE_H),
	Vector2((EAR_X + 0.5) / ATLAS_W, (SPOT_Y + EAR_H - 0.5) / SHADE_H),
	Vector2((EAR_X + EAR_W - 0.5) / ATLAS_W, (SPOT_Y + EAR_H - 0.5) / SHADE_H),
])
static var _shade_tex: ImageTexture


static func _shading() -> RID:
	if _shade_tex == null:
		var w := int(ATLAS_W)
		var h := SHADE_ROWS
		var img := Image.create(w, SHADE_H, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		for y in h:
			var d := (float(y) + 0.5) / float(h) * 2.0 - 1.0
			for x in w:
				var u := (float(x) + 0.5) / float(w) * 2.0 - 1.0
				var br := AMB + DIF * maxf(0.0, u * d + sqrt(1.0 - u * u) * LIGHT.z)
				br += RIM * smoothstep(0.78, 0.985, absf(u)) * (0.35 + 0.65 * maxf(0.0, signf(u) * d))
				var m := Vector3.ONE
				if br <= 1.0:
					m = Vector3(0.4, 0.33, 0.37).lerp(Vector3.ONE, clampf((br - 0.3) / 0.7, 0.0, 1.0))
				else:
					m = Vector3.ONE.lerp(Vector3(1.32, 1.3, 1.26), minf(1.0, (br - 1.0) * 8.0))
				img.set_pixel(x, y, Color(m.x / SHADE_MAX, m.y / SHADE_MAX, m.z / SHADE_MAX, 1.0))
		for y in range(20, 24):
			for x in w:
				var fa := float(x) / float(w - 1)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, fa * fa * (3.0 - 2.0 * fa)))
		# Mapas de luz de tools/bake_fight_skin.gd. Ombros e braços nunca
		# deixam as sombras da pose inicial gravadas no tronco.
		var heads := [_head_shade(false), _head_shade(true)]
		var plate := SURFACE_TEXTURE.get_image()
		plate.convert(Image.FORMAT_RGBA8)
		for row in 10:
			var y := 24 + row * 192
			var hi: Image = heads[row % 2]
			var level := row >> 1
			var torso := maxi(0, level - (row & 1))
			img.blit_rect(plate, Rect2i(0, 192 * torso, 512, 192), Vector2i(0, y))
			img.blit_rect(plate, Rect2i(512, 192 * level, 256, 192), Vector2i(512, y))
			img.blit_rect(hi, Rect2i(Vector2i.ZERO, hi.get_size()), Vector2i(768, y))
		img.blit_rect(plate, Rect2i(0, 960, 768, 112), Vector2i(0, GLOSS_Y))
		img.blit_rect(plate, Rect2i(768, 960, 128, 256), Vector2i(768, FIBER_Y))
		var fibers := FIBER_TEXTURE.get_image()
		fibers.resize(768, 256, Image.INTERPOLATE_LANCZOS)
		fibers.convert(Image.FORMAT_RGBA8)
		img.blit_rect(fibers, Rect2i(Vector2i.ZERO, fibers.get_size()), Vector2i(0, FIBER_Y))
		# Uma só curva radial para as luzes na pele, a oclusão e as sombras.
		var radius := (SPOT_SIZE - 3) * 0.5
		var center := Vector2.ONE * (radius + 1.0)
		for y in SPOT_SIZE:
			for x in SPOT_SIZE:
				var a := 1.0 - smoothstep(0.0, radius, Vector2(x, y).distance_to(center))
				img.set_pixel(SPOT_X + x, SPOT_Y + y, Color(1, 1, 1, a))
		_nape_shade(img)
		_ear_shade(img)
		_shade_tex = ImageTexture.create_from_image(img)
	return _shade_tex.get_rid()


## Multiplicador da pele no pescoço. A inserção sob a orelha se abre
## em direção à clavícula. A borda voltada para a nuca recebe menos luz.
static func _nape_shade(atlas: Image) -> void:
	var pores := RandomNumberGenerator.new()
	pores.seed = 34017
	for j in NAPE_RECT.size.y:
		var y := float(j) / (NAPE_RECT.size.y - 1)
		for i in NAPE_RECT.size.x:
			var x := 2.0 * i / (NAPE_RECT.size.x - 1) - 1.0
			var across := x + 0.43 - 1.12 * y
			var column := 1.0 - smoothstep(0.05, 0.32, absf(across))
			var pit := 1.0 - smoothstep(0.0, 0.46, absf(across + 0.36))
			var plane := smoothstep(0.07, 0.47, y)
			var chin := (1.0 - plane) * smoothstep(-0.68, 0.41, x)
			var back := 1.0 - smoothstep(0.0, 0.53, absf(x + 0.681))
			var key := 0.905 - 0.158 * x * x + 0.112 * column - 0.081 * pit + 0.079 * back
			key *= 1.0 - 0.28 * chin
			key += pores.randf_range(-0.015, 0.015)
			var tone := Color(key * 1.073, key - 0.026 * chin, key - 0.08 * chin) / SHADE_MAX
			atlas.set_pixelv(NAPE_RECT.position + Vector2i(i,j), Color(tone, 1.0))


## Relevo da cartilagem no espaço livre do atlas. A hélice envolve
## a concha e afina ao chegar ao lóbulo. A malha de cada atleta
## ajusta altura, largura, inclinação e inchaço a partir do retrato.
static func _ear_shade(atlas: Image) -> void:
	for j in EAR_H:
		var y := 1.0 - 2.0 * j / (EAR_H - 1)
		for i in EAR_W:
			var x := 2.0 * i / (EAR_W - 1) - 1.0
			var low := smoothstep(0.26, -0.76, y)
			var lobe := _face_lobe(x - 0.199, y + 0.65, 0.232, 0.231)
			var offset := (x - 0.166 * low) / (0.772 - 0.269 * low + 0.043 * lobe)
			var radius := Vector2(offset, (y - 0.018) * 1.13).length()
			var under := _face_lobe(x - 0.107, y + 0.579, 0.34, 0.208)
			var tragus := _face_lobe(x - 0.446, y + 0.177, 0.142, 0.145)
			var concha := _face_lobe(x - 0.122, y + 0.043, 0.321, 0.305)
			var canal := _face_lobe(x - 0.242, y + 0.138, 0.15, 0.151)
			var ridge := _face_lobe(x + 0.183 - 0.63 * y * y, y - 0.032, 0.147, 0.432)
			var fork := _face_lobe(x + 0.207 + 0.59 * (y - 0.26), y - 0.356, 0.109, 0.19)
			var notch := _face_lobe(x - 0.327, y - 0.227 + 0.352 * x, 0.232, 0.085)
			var helix := (1.0 - smoothstep(0.0, 0.161, absf(radius - 0.823))) * (1.0 - low)
			var fossa := (1.0 - smoothstep(0.0, 0.22, absf(radius - 0.598))) * (1.0 - low)
			var light := 0.864 + 0.044 * y - 0.314 * concha - 0.405 * canal - 0.304 * fossa
			light += 0.191 * under + 0.382 * tragus + 0.213 * helix + 0.352 * ridge + 0.283 * fork + 0.279 * notch
			# A hélice projeta sombra na escafa, enquanto o antítrago
			# marca a transição entre a concha e o lóbulo.
			var scapha := _face_lobe(x + 0.359 - 0.21 * y * y, y - 0.133, 0.089, 0.296)
			var antitragus := _face_lobe(x - 0.134 + 0.47 * (y + 0.38), y + 0.368, 0.166, 0.112)
			var intertragic := _face_lobe(x - 0.331, y + 0.339 - 0.38 * (x - 0.331), 0.105, 0.117)
			light += -0.183 * scapha + 0.29 * antitragus - 0.25 * intertragic + 0.129 * lobe
			var mask := (1.0 - smoothstep(0.89, 1.017, radius)) * (1.0 - smoothstep(0.34, 0.764, x))
			var red := clampf(1.1 - light, 0.0, 1.0)
			atlas.set_pixel(EAR_X + i, SPOT_Y + j, Color((light + 0.104 * red) / SHADE_MAX,
				(light - 0.081 * red) / SHADE_MAX, (light - 0.093 * red) / SHADE_MAX, mask))


## Luz da cabeça de perfil no espaço dela (x para a frente, y para cima; u = (x + 1) / 2,15 e
## v = (1 - y) / 2), como multiplicador da cor da pele dividido por SHADE_MAX. Volume de elipsoide
## com luz de cima e da frente, que embrulha (o rosto de baixo não cai no escuro), mais a órbita
## funda, a sobrancelha, a maçã com luz e, nos homens, a bochecha mais seca.
static func _head_shade(fem_row: bool) -> Image:
	var w := 128
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var light := Vector3(0.35, 0.75, 0.6).normalized()
	# A luz da lona, mais fria, chega à lateral do crânio. A penumbra
	# perto da orelha e do maxilar conserva os tons quentes da pele.
	var shadow := Vector3(0.364, 0.267, 0.302)
	var grain := RandomNumberGenerator.new()
	grain.seed = 31
	for y in h:
		var qy := 1.0 - 2.0 * (float(y) + 0.5) / float(h)
		for x in w:
			var qx := (float(x) + 0.5) / float(w) * 2.15 - 1.0
			var ex := (qx - 0.05) / 1.02
			var ey := qy if qy > 0.0 else qy * (0.82 if fem_row else 0.9)
			var nz := sqrt(maxf(0.04, 1.0 - ex * ex - ey * ey)) * 1.1
			var n := Vector3(ex, ey, nz).normalized()
			var lam := clampf((n.dot(light) + 0.5) / 1.5, 0.0, 1.0)
			var br := 0.297 + 0.832 * lam
			var socket := exp(-pow((qx - 0.62) / 0.16, 2.0) - pow((qy - 0.08) / 0.1, 2.0))
			var brow := exp(-pow((qx - 0.66) / 0.2, 2.0) - pow((qy - 0.27) / 0.06, 2.0))
			var cheek := exp(-pow((qx - 0.52) / 0.18, 2.0) - pow((qy + 0.08) / 0.08, 2.0))
			var hollow := exp(-pow((qx - 0.42) / 0.22, 2.0) - pow((qy + 0.36) / 0.12, 2.0))
			var temple := exp(-pow((qx - 0.35) / 0.2, 2.0) - pow((qy - 0.3) / 0.15, 2.0))
			br *= (1.0 - (0.057 if fem_row else 0.083) * socket) * (1.0 + 0.043 * brow) * (1.0 + 0.029 * cheek)
			br *= (1.0 - (0.026 if fem_row else 0.053) * hollow) * (1.0 - 0.036 * temple)
			# Queixo, plano lateral do nariz, lábio inferior e ângulo da mandíbula.
			var plane := exp(-pow((qx - 0.774 + 0.52 * qy) / 0.071, 2) - pow((qy + 0.153) / 0.207, 2))
			var mental := exp(-pow((qx - 0.744) / 0.123, 2) - pow((qy + 0.822) / 0.081, 2))
			var sulcus := exp(-pow((qx - 0.782) / 0.105, 2) - pow((qy + 0.713) / 0.043, 2))
			var jaw_plane := exp(-pow((qy + 0.51 + qx * 0.46) / 0.085, 2) - pow((qx - 0.26) / 0.39, 2))
			br *= 1.0 + 0.077 * plane + 0.062 * mental - 0.082 * sulcus - 0.106 * jaw_plane - 0.072 * socket + 0.014 * cheek
			# Acompanha o arco da mandíbula até o queixo. A luz de base
			# deve deixar margem para o reflexo móvel do painel no shader.
			var ramus := exp(-pow((qx - 0.073 + 0.21 * qy) / 0.14, 2.0) - pow((qy + 0.41) / 0.24, 2.0))
			var side := exp(-pow((qx - 0.25) / 0.30, 2.0) - pow((qy + 0.245) / 0.22, 2.0))
			br *= 1.0 + 0.094 * ramus - 0.072 * side
			# Transição da nuca para o lobo da orelha. O occipital é
			# redondo, enquanto a borda inferior do ramo fica à sombra.
			var occipital := smoothstep(0.15, -0.65, qx)
			var jaw_base := 1.0 - smoothstep(-0.67, -0.41, qy + 0.46 * qx)
			var ear_shadow := _face_lobe(qx + 0.125, qy + 0.21, 0.219, 0.233)
			var sideburn := _face_lobe(qx - 0.063, qy + 0.012, 0.094, 0.284)
			var temple_ridge := _face_lobe(qx - 0.331, qy - 0.069 + 0.36 * qx, 0.342, 0.098)
			br *= 1.0 - 0.199 * jaw_base - 0.29 * ear_shadow - 0.081 * sideburn + 0.061 * temple_ridge
			br += 0.067 * _face_lobe(qx - 0.662, qy - 0.395, 0.13, 0.21)
			br -= 0.108 * _face_lobe(qx - 0.497, qy - 0.322, 0.091, 0.173)
			# Grão da epiderme preso à superfície, inclusive nas cenas
			# de entrada e nos menus sem o shader da transmissão.
			var pore := grain.randf() - 0.5
			var pigment := grain.randf() - 0.5
			br += pore * (0.063 + 0.028 * cheek) + pigment * 0.019
			var m := shadow.lerp(Vector3.ONE, clampf((br - 0.3) / 0.7, 0.0, 1.0))
			var peak := maxf(0.0, br - 1.0)
			m += Vector3(1.17, 1.08, 0.96) * peak / (1.0 + 2.5 * peak)
			var edge := smoothstep(0.72, 0.96, ex * ex + ey * ey)
			m += Vector3(0.108, 0.176, 0.26) * edge * occipital
			# Rubor sobre a bochecha e a ponta do nariz.
			var blush := exp(-pow((qx - 0.547) / 0.231, 2.0) - pow((qy + 0.223) / 0.19, 2.0))
			m += Vector3(0.043, -0.032, -0.029) * (blush + 0.53 * plane)
			m += Vector3(0.021, -0.018, -0.014) * pigment * (0.34 + blush)
			img.set_pixel(x, y, Color(m.x / SHADE_MAX, m.y / SHADE_MAX, m.z / SHADE_MAX, 1.0))
	return img


## Peso das quatro incidências, no espaço da articulação, e das duas
## vistas vizinhas do torso. A película de suor reflete a luz da arena
## sem clarear as sombras nem trocar a cor da tatuagem por tinta branca.
func _wet_skin(surface: float, unit: float, dim: float) -> void:
	if _mute:
		return
	if sheen <= 0.045 or outfit != "" or unit < 12.0:
		return
	var part := floori(surface)
	var torso := part < 4
	var arm := part == 4
	var count := _tt.size()
	var tiles := 2 if torso and surface - part > 0.001 else (1 if torso else 4)
	var base := part if torso else (4 if arm else 8)
	# O filme de suor acompanha a textura de pele. O brilho direto
	# do refletor já está no material da arena, sobretudo no ombro.
	var factor := smoothstep(0.045, 0.94, sheen) * dim * (0.389 if arm else (0.372 if torso else 0.283))
	factor *= 0.69 + 0.31 * minf(1.0, _def())
	var positions := PackedVector2Array()
	var tint := PackedColorArray()
	var uv := PackedVector2Array()
	var weights := PackedVector4Array()
	positions.resize(2 * count)
	tint.resize(2 * count)
	uv.resize(2 * count)
	weights.resize(count)
	var warp := _muscle_warp(part, dim >= 1.0)
	for i in count:
		var t := _tt[i]
		var v := _surface_row(part, t, warp.z)
		var shift := 0.0 if torso else _fibre_slide(part, t) * 111.0 / SHADE_H
		var y := (GLOSS_Y + 0.5 + 111.0 * clampf(v, 0.0, 1.0)) / SHADE_H
		var k := i * 2
		var n := _ns[i]
		positions[k] = _cs[i] + n * _fr[i]
		positions[k + 1] = _cs[i] - n * _bk[i]
		uv[k] = Vector2((base * 64 + 63.5) / ATLAS_W, y + warp.x * shift)
		uv[k + 1] = Vector2((base * 64 + 0.5) / ATLAS_W, y + warp.y * shift)
		if torso:
			var weight := surface - part
			var exposed := smoothstep(0.48, 0.82, t) * (1.0 - smoothstep(2.19, 2.52, t))
			if fem:
				exposed *= 1.0 - smoothstep(1.38, 1.5, t) + smoothstep(2.19, 2.4, t)
			weights[i] = Vector4(1.0 - weight, weight, 0.0, 0.0) * (factor * exposed)
		else:
			var across := n.x * LIGHT.x + n.y * LIGHT.y
			var along := (-n.y * LIGHT.x + n.x * LIGHT.y) * dir
			var exposed := smoothstep(-0.1, 0.24, t) * (1.0 - smoothstep(2.0, 2.5, t)) if arm else smoothstep(0.44, 0.9, t) * (1.0 - smoothstep(2.65, 3.56, t))
			weights[i] = Vector4(maxf(0.0, across), maxf(0.0, along), maxf(0.0, -across), maxf(0.0, -along)) * (factor * exposed)
	for tile in tiles:
		var high := 0.0
		for i in count:
			var a := weights[i][tile]
			high = maxf(high, a)
			var k := i * 2
			tint[k] = Color(1.0, 1.0, 1.0, a)
			tint[k + 1] = tint[k]
			if tile > 0:
				uv[k].x += 64.0 / ATLAS_W
				uv[k + 1].x += 64.0 / ATLAS_W
		if high > 0.008:
			_push(positions, tint, uv)


## O brilho direto se desloca sobre a crista do músculo, onde a
## normal divide o ângulo entre a câmera e o refletor. A água se
## concentra numa parte menor do relevo conforme aumenta o esforço.
func _skin_glint(t: float, u: float, length: float, width: float, unit: float, intensity: float) -> void:
	if _mute:
		return
	if sheen < 0.18 or unit < 18.0:
		return
	var along := (_at(t + 0.12,u) - _at(t - 0.12,u)).normalized()
	var across := _at(t,1.0) - _at(t,-1.0)
	var half_light := Vector2(LIGHT.x,LIGHT.y) * 0.584
	var face := half_light.dot(across.normalized())
	var roll := clampf(u + 0.73 * face, -0.74, 0.74)
	var at := t + length * along.dot(half_light) * 0.81
	var x := along * (unit * length)
	var y := across * width * 0.5
	var active := smoothstep(0.18,0.95,sheen) * intensity
	active *= 1.0 + 0.213*clampf(effort+0.47*winded,0.0,1.0)
	active *= clampf(0.61 + 0.77 * u * face,0.12,0.96)
	var spot := _at(at,roll)
	active *= 1.0 - 0.33 * smoothstep(0.38,0.72,skin.get_luminance())
	var lamp := Color(1.0,0.934,0.828,active * 0.324)
	_glow(spot,x,y,lamp)
	if unit > 29.0:
		var crest := spot + x * 0.037 + y * 0.058
		_glow(crest,x * 0.52 - y * 0.047,y * 0.272,Color(1.0,0.987,0.932,active * 0.46))
		if active > 0.18 and _skin_detail >= SkinQuality.HIGH:
			# O filme mais espesso se divide em pequenas lentes sobre
			# o ombro, o braço e a coxa. Não cintila quando o jogo pausa.
			var seed_x := float(int(self.face.get("texture_seed", 0)) % 59) + t*37.168
			for i in 4:
				var q := seed_x + float(i)*13.987
				var peak := 0.5 + 0.5*cos(q + TAU*sweat_phase)
				var pin := crest + x*(sin(q)*0.614) + y*(cos(q*1.69)*0.573)
				var a := maxf(0.71,unit*(0.009+0.011*peak))
				var moisture := clampf(active*(0.47+0.53*peak),0.0,1.0)
				_glow(pin+Vector2.DOWN*0.41*a,Vector2.RIGHT*a*1.22,Vector2.UP*a*1.65,Color(skin.darkened(0.73),0.58*moisture))
				_glow(pin-Vector2(0.23,0.42)*a,Vector2.RIGHT*a*0.86,Vector2.UP*a*0.89,Color(1.0,0.943,0.885,moisture))
		if active > 0.27 and unit > 43.0:
			var drop := _at(t + length * 0.274, u * 0.7)
			var rad := clampf(unit * 0.013,0.62,2.38)
			_glow(drop,Vector2.RIGHT * rad, Vector2.UP * rad * 1.41,Color(0.99,0.98,0.975,active))


## A gota percorre a pele, limitada à faixa do músculo. Projetar a
## gravidade no sentido longitudinal e transversal permite que a água
## desça em direção ao ombro quando a guarda está alta.
func _runoff(t: float, u: float, phase: float, unit: float, width: float, amount: float) -> void:
	if _mute:
		return
	var wet := amount * smoothstep(0.29, 0.91, sheen)
	if wet < 0.04 or unit < 20.0:
		return
	var cycle := fposmod(sweat_phase + phase + int(face.get("texture_seed", 0)) % 71 * 0.0137, 1.0)
	var rise := smoothstep(0.0, 0.24, cycle) * (1.0 - smoothstep(0.77, 1.0, cycle))
	var power := rise * wet
	if power < 0.055:
		return
	var along := (_at(t + 0.05, u) - _at(t - 0.05, u)).normalized()
	var across := _at(t, 1.0) - _at(t, -1.0)
	var gravity := Vector2(along.y, across.normalized().y * unit * 2.0 / maxf(1.0, across.length()))
	var distance := (0.039 + 0.285 * wet) * smoothstep(0.24, 0.98, cycle)
	var tail := maxf(0.0, distance - 0.123)
	var tip := _at(t + gravity.x * distance, clampf(u + gravity.y * distance, -0.81, 0.81))
	var end := _at(t + gravity.x * tail, clampf(u + gravity.y * tail, -0.81, 0.81))
	var r := maxf(0.47, width * unit * (0.65 + 0.35 * rise))
	# O fio fica na pele como uma película fina. Na ponta o
	# menisco tem uma borda em sombra e um ponto de luz no alto.
	var trail := tip - end
	var extent := smoothstep(r, 5.0 * r, trail.length())
	if extent > 0.01:
		_glow(end.lerp(tip, 0.62), trail * 0.64, trail.orthogonal().normalized() * r,
			Color(0.99, 0.884, 0.793, 0.284 * extent * power))
	var bevel := Vector2(r, 0.0)
	var height := Vector2(0.0, r * (1.12 + 0.64 * extent))
	_glow(tip + height * 0.29, bevel * 1.16, height, Color(0.16, 0.074, 0.046, 0.69 * power))
	_glow(tip - height * 0.18 - bevel * 0.19, bevel * 0.85, height * 0.65, Color(1.0, 0.983, 0.965, 0.91 * power))


## Tira já montada na passada de contorno: a passada do desenho reaproveita.
func _load(key: String) -> bool:
	if _ol > 0.0 or not _parts.has(key):
		return false
	var p: Array = _parts[key]
	_cs = p[0]
	_ns = p[1]
	_fr = p[2]
	_bk = p[3]
	_cl = p[4]
	_tt = p[5]
	return true


## Põe a tira montada na malha. `dim` escurece (lado de lá); `edge` põe por baixo um contorno fino
## que some perto da raiz (separa o braço e a perna de cá do tronco).
func _emit(key: String, dim: float, edge: float = 0.0, ew: float = 1.0, tail: int = 0, surface: float = -1.0) -> void:
	var n := _cs.size() - (3 if _hem_axis != Vector2.ZERO else 0)
	if n < 2:
		return
	if _ol > 0.0:
		_emit_edge(n, _ol, _ol_of(_cl[n / 2]), 0)
		_parts[key] = [_cs, _ns, _fr, _bk, _cl, _tt]
		return
	if edge > 0.0:
		_emit_edge(n, ew, Color(OL_COL, edge), maxi(2, int(n * 0.3)), tail)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	pts.resize(n * 2)
	cols.resize(n * 2)
	uvs.resize(n * 2)
	var dt := clampf((dim - 0.3) / 0.7, 0.0, 1.0)
	var dr := lerpf(0.4, 1.0, dt) * SHADE_MAX
	var dg := lerpf(0.33, 1.0, dt) * SHADE_MAX
	var db := lerpf(0.37, 1.0, dt) * SHADE_MAX
	var lx := LIGHT.x * 0.5 * SHADE_VK
	var ly := LIGHT.y * 0.5 * SHADE_VK
	var v0 := SHADE_V0 + 0.5 * SHADE_VK
	for i in n:
		var c := _cs[i]
		var nn := _ns[i]
		var base := _cl[i]
		var col := Color(base.r * dr, base.g * dg, base.b * db, base.a)
		if key == "tronco" and outfit in ["", "ring"] and _tt[i] > 2.35:
			# O centro do trapézio se funde à base da nuca.
			col.a *= 1.0 - smoothstep(2.35, 2.56, _tt[i])
		if key == "nlc" and outfit == "":
			# A cintura já está vestida. A sobreposição da perna desaparece
			# no quadril para a boca do tecido não formar um degrau.
			col.a *= smoothstep(-0.14, 0.15, _tt[i])
		var v := v0 + nn.x * lx + nn.y * ly
		var k := i * 2
		pts[k] = c + nn * _fr[i]
		pts[k + 1] = c - nn * _bk[i]
		cols[k] = col
		cols[k + 1] = col
		if key == "tronco" and _tt[i] < 0.37 and not _clothed():
			# Abaixo do quadril a luz decai para o mesmo nível da
			# perna de trás, sem um arco brilhante sobre a outra coxa.
			var falloff := 1.0 - smoothstep(-0.367, 0.114, _tt[i])
			cols[k] = col.darkened(0.19 * falloff)
			cols[k + 1] = col.darkened(0.46 * falloff)
		uvs[k] = Vector2(1.0, v)
		uvs[k + 1] = Vector2(0.0, v)
		if key == "pesc" and outfit == "":
			var y := (NAPE_RECT.position.y + 0.5 + (1.0 - clampf(_tt[i] / 0.88, 0.0, 1.0)) * (NAPE_RECT.size.y - 1.0)) / SHADE_H
			uvs[k] = Vector2((NAPE_RECT.end.x - 0.5) / ATLAS_W, y)
			uvs[k + 1] = Vector2((NAPE_RECT.position.x + 0.5) / ATLAS_W, y)
	# Pele e roupa compartilham a malha. Na borda do cós e do top há duas
	# fileiras de vértices, por isso cada material mantém seus próprios UVs.
	if surface >= 0.0:
		var first := floori(surface)
		var carved := sculpt and outfit == "" and key in ["na","nl","tronco","fa","fl"]
		var bare := sculpt and outfit == "" and key in ["nlp","flp"] and n == SOLE_X.size()
		var spin := _turn_code() if carved else 0.0
		var volume := outfit == "" and key in ["na","nl","tronco","fa","fl"]
		var body_color := skin.lerp(Color(0.8, 0.22, 0.18), flash * 0.106 * _damage_alpha)
		var shoulder_fade := lerpf(0.213, -0.167, smoothstep(0.125, 0.284, beard_length))
		var turn := surface - first
		var warp := _muscle_warp(first, dim >= 1.0) if volume else Vector3.ZERO
		var blend := 0.0 if volume else turn
		var next_uv := PackedVector2Array()
		var next_cols := PackedColorArray()
		if blend > 0.001:
			next_uv = uvs.duplicate()
			next_cols.resize(n * 2)
			next_cols.fill(Color.TRANSPARENT)
		for i in n:
			var t := _tt[i]
			if key == "tronco" and _cl[i] != body_color:
				continue
			if outfit == "walk" and _cl[i] == shirt:
				continue
			var v := _surface_row(first, t, warp.z)
			if bare:
				# O shader precisa da derivada longitudinal para orientar a
				# luz. Com V constante surgiam riscos na curva do calcanhar.
				v = 0.871 + 0.122 * (float(SOLE_X[i]) + 0.192)
			var y := (24.5 + surface_row * 192.0 + clampf(v, 0, 1) * 191.0) / SHADE_H
			var shift := 0.0 if not volume or first < 4 else _fibre_slide(first, t) * 191.0 / SHADE_H
			# A luz cruza o membro. Uma guarda alta troca o lado iluminado,
			# sem clarear o antebraço inteiro quando o punho gira.
			var incidence := _ns[i].x * LIGHT.x + _ns[i].y * LIGHT.y
			var lightness := _cl[i].get_luminance()
			var exposure := 0.96 - 0.085 * smoothstep(0.5, 0.86, lightness)
			if volume:
				exposure -= 0.069 * smoothstep(0.29,0.64,lightness)
			if first == 4:
				exposure += 0.015 * (1.0 - smoothstep(0.10, 0.47, t))
			elif first == 5:
				exposure -= 0.08 * smoothstep(2.8, 3.55, t)
			for j in 2:
				var k := i * 2 + j
				uvs[k] = Vector2((128.0 * first + (127.5 if j == 0 else 0.5)) / ATLAS_W, y + warp[j] * shift)
				# A luz principal já incide sobre a normal reconstruída no
				# shader. A luz de base deve manter a cor ao girar o membro.
				var key_light := incidence * (0.152 if volume else 0.34) * (1.0 if j == 0 else -1.0)
				# O contorno da canela vira superfície interna junto ao
				# tornozelo. Retirar o escurecimento de borda nessa faixa.
				if first == 5 and t > 3.31 and _cl[i].a < 0.999:
					var inside := 1.0 - _cl[i].a
					uvs[k].x = lerpf(uvs[k].x, (128.0 * first + 64.0) / ATLAS_W, 0.76 * inside)
					key_light *= 1.0 - 0.89 * inside
				var tint := cols[k] * (exposure + key_light)
				if key == "tronco":
					# A perfusão muda nas regiões expostas sem tocar o
					# material das roupas, identificado antes pela sua cor.
					var warmth := smoothstep(1.07, 1.98, t) * (0.18 + 0.32 * effort)
					tint = AthleteAnatomy.perfusion(tint, warmth)
				tint.g *= 1.0 + minf(key_light, 0.0) * 0.25
				tint.b *= 1.0 - minf(key_light, 0.0) * 0.13
				tint.a = cols[k].a
				if sculpt and outfit == "":
					tint = cols[k]
				if key == "na" and outfit == "":
					# A transição entre peito e deltoide é curta sob a
					# barba longa para a ponta não transparecer pelo braço.
					# O deltoide cobre a alça, sem transparência do tecido.
					if fem:
						tint.a *= 0.09 + 0.91 * smoothstep(-0.213, -0.108, t)
					else:
						tint.a *= 0.065 + 0.935 * smoothstep(-0.23, shoulder_fade, t)
				cols[k] = tint
				if blend > 0.001:
					next_uv[k] = uvs[k] + Vector2(128.0 / ATLAS_W, 0.0)
					next_cols[k] = Color(tint, blend * tint.a)
		if carved:
			for i in n:
				if uvs[2 * i].y > 24.0 / SHADE_H:
					uvs[2 * i].y += spin
					uvs[2 * i + 1].y += spin
					if skin_slot >= 0:
						# Cada fileira leva sua direção na parte inteira de U.
						# Interpolar essa direção entre as juntas remove as faixas
						# triangulares da luz em cotovelos e joelhos dobrados.
						var angle := roundi(_ns[i].angle() * 256.0 / TAU) & 255
						var code := 2.0 * (1 + skin_slot + 2 * angle)
						uvs[2 * i].x += code
						uvs[2 * i + 1].x += code
			if key == "na" and not fem:
				_blend_shoulder(pts, cols)
			_push(pts, cols, uvs)
		elif volume:
			_skin_volume(pts, cols, uvs, first, turn, dim >= 1.0)
		else:
			_push(pts, cols, uvs)
		if blend > 0.001:
			_push(pts, next_cols, next_uv)
		return
	_push(pts, cols, uvs)


## Ângulo da pele que está de frente para a câmera (`_skin_turn`, em voltas), somado à altura do
## atlas em passos de 2: o shader separa os dois (StageFX.ACTORS, `turn_a`).
func _turn_code() -> float:
	return 2.0 * (1.0 + roundf(fposmod(_skin_turn, 1.0) * 1000.0))


## A pele, a película de suor e a normal acompanham a mesma
## inserção. A carga encurta o ventre, sem mover a articulação.
func _muscle_warp(part: int, near: bool) -> Vector3:
	if part < 4:
		return Vector3.ZERO
	var shift := _attachment_shift(part)
	if part == 4:
		if ko:
			return Vector3(shift, 0.0, 0.0)
		return Vector3(shift + 0.079 * float(pose.get("flex_na" if near else "flex_fa", 0.0)),
			-0.044 * float(pose.get("push_na" if near else "push_fa", 0.0)), 0.0)
	if ko:
		return Vector3(0.0, 0.0, shift)
	return Vector3(0.081 * float(pose.get("quad_nl" if near else "quad_fl", 0.0)),
		0.06 * float(pose.get("ham_nl" if near else "ham_fl", 0.0)), shift)


static func _surface_row(part: int, t: float, calf_shift: float) -> float:
	if part < 4:
		return (2.56 - t) / 2.08
	if part == 4:
		return (t + 0.24 * (1.0 - smoothstep(-0.24, 0.6, t))) / (L_UARM + L_FARM)
	return (t + _calf_slide(t) * calf_shift) / (L_THIGH + L_SHIN)


## Deslocamento nas mesmas unidades das fileiras da malha.
func _attachment_shift(part: int) -> float:
	var anatomy: Dictionary = face.get("anatomy", {})
	if part == 4:
		return clampf(float(anatomy.get("bicep_peak", 0.0)), -0.107, 0.107) * 0.72
	return clampf(float(anatomy.get("calf_height", 0.0)), -0.093, 0.093) * L_SHIN


static func _calf_slide(t: float) -> float:
	return smoothstep(1.87, 2.35, t) * (1.0 - smoothstep(2.5, 3.28, t))


## O tendão e a pele sobre a articulação não acompanham o ventre muscular.
static func _fibre_slide(part: int, t: float) -> float:
	if part == 4:
		return smoothstep(0.29, 0.71, t) * (1.0 - smoothstep(0.76, 1.21, t)) / (L_UARM + L_FARM)
	return smoothstep(0.58, 1.12, t) * (1.0 - smoothstep(1.14, 1.64, t)) / (L_THIGH + L_SHIN)


## O atlas traz a anatomia neutra. Recalcular a inclinação longitudinal
## a partir da espessura na pose atual faz o refletor passar por cima
## do músculo. Duas colunas internas separam o volume da luz de borda.
## As três faixas usam a mesma textura e continuam na mesma chamada.
func _skin_volume(pts: PackedVector2Array, cols: PackedColorArray, uv: PackedVector2Array,
		surface: int, turn: float, near: bool) -> void:
	var torso := surface < 4
	var arm := surface == 4
	var count := pts.size() / 2
	var beam := Vector2(LIGHT.x, LIGHT.y)
	var full := PackedVector2Array()
	var paint := PackedColorArray()
	var st := PackedVector2Array()
	full.resize(6 * count)
	paint.resize(6 * count)
	st.resize(6 * count)
	var pigment := smoothstep(0.19,0.64,skin.get_luminance())
	var depth := 0.87 + 0.23 * clampf(_def(),0.0,1.0)
	if not near:
		depth *= 0.71
	var diffuse := 0.077 - 0.096 * pigment
	var reflected := 0.98 - 0.48 * pigment
	var gloss := smoothstep(0.05,0.94,sheen)
	# O cotovelo fecha de um lado e o joelho do outro. A bissetriz
	# devolve a mesma oclusão mesmo se o atleta inverter a base.
	var socket := L_UARM if arm else L_THIGH
	var bend := 0.0
	if not torso and count > 3:
		var before := mini(count - 1, _tt.bsearch(socket - 0.46))
		var after := mini(count - 1, _tt.bsearch(socket + 0.46))
		bend = 1.0 - smoothstep(-0.67, 0.984, _ns[before].dot(_ns[after]))
	# Projetar a borda do deltoide no gradil. Só a parte apoiada
	# sobre o tronco se funde. A silhueta livre continua opaca.
	var ribs: Array = _parts.get("tronco", []) if arm and near and not fem else []
	var plane := _chest_plane(ribs) if not ribs.is_empty() else Vector3.ZERO
	for i in count:
		var k := 2 * i
		var b := 4 * count - k - 2
		var d := 4 * count + k
		var t := _tt[i]
		var f := cols[k]
		var a := cols[k + 1]
		var fa := f.lerp(a,0.319)
		var ba := f.lerp(a,0.681)
		# As fileiras de corte da roupa e o pé continuam no material
		# de origem. A luz se dissolve antes da fita e do tornozelo.
		var visible := 0.0
		if torso and uv[k].y > 24.0 / SHADE_H:
			visible = smoothstep(0.46,0.75,t) * (1.0 - smoothstep(2.26,2.5,t))
		elif arm:
			visible = smoothstep(-0.19,0.13,t) * (1.0 - smoothstep(2.07,2.47,t))
		elif not torso:
			visible = smoothstep(0.36,0.84,t) * (1.0 - smoothstep(2.88,3.47,t))
		if visible > 0.001:
			var prev := maxi(0,i - 2)
			var next := mini(count-1,i + 2)
			var along := _cs[next] - _cs[prev]
			# Os dois relevos não são simétricos. Quando o bíceps encurta,
			# o pico do tríceps muda de lugar e mantém inclinação própria.
			var rise := -along.dot(beam) / maxf(0.01,along.length_squared())
			var slope_f := clampf((_fr[next] - _fr[prev]) * rise, -0.59, 0.59)
			var slope_b := clampf((_bk[next] - _bk[prev]) * rise, -0.59, 0.59)
			var across := _ns[i].dot(beam)
			var weight := visible * depth
			# O encurtamento da seção projetada na articulação não é um
			# pico muscular. Na face interna, a flexão bloqueia a fonte.
			var joint := 0.0 if torso else 1.0 - smoothstep(0.018, 0.416, absf(t - socket))
			var occluded := weight * joint * bend
			var attenuation := 1.0 - 0.79 * joint
			if torso:
				attenuation -= smoothstep(1.837,2.317,t) * 0.81
			var slope := (slope_f + slope_b) * attenuation * 0.5
			var skew := (slope_f - slope_b) * attenuation * weight * 0.153
			var facing := weight * (diffuse + 0.423 * slope - 0.041 * gloss)
			if torso:
				facing -= 0.113 * weight * smoothstep(2.021,2.314,t)
			var wrap := weight * (0.345 + 0.031 * gloss - 0.147 * slope - 0.063 * joint)
			var fill := 0.068 * weight * reflected
			var gain := 1.0 + facing
			var dark := gain - wrap
			var front := maxf(0.184, dark + weight * 0.146 * across + skew - (0.346 if arm else 0.061) * occluded)
			var back := maxf(0.184, dark - weight * 0.146 * across - skew - (0.061 if arm else 0.346) * occluded)
			var floor_f := fill * (0.52 + 0.48 * _ns[i].y)
			var floor_b := fill - floor_f
			# O rebote da lona é mais frio que a luz que atravessa a pele.
			# Manter o rubor no meio-tom evita pintar a borda de laranja.
			f = Color(f.r * front + floor_f * 0.83, f.g * (front - 0.022*weight) + floor_f, f.b * front + floor_f * 1.24, f.a)
			a = Color(a.r * back + floor_b * 0.83, a.g * (back - 0.022*weight) + floor_b, a.b * back + floor_b * 1.24, a.a)
			var sun := gain + weight * 0.211 * across + skew - (0.177 if arm else 0.013) * occluded
			var sky := gain - weight * 0.211 * across - skew - (0.013 if arm else 0.177) * occluded
			fa = Color(fa.r * (sun + weight*0.033), fa.g * sun, fa.b * (sun - weight*0.022), fa.a)
			ba = Color(ba.r * (sky + weight*0.033), ba.g * sky, ba.b * (sky - weight*0.022), ba.a)
		if t < 0.676 and not ribs.is_empty():
			var join := 1.0 - smoothstep(0.20,0.676,t)
			f.a *= 1.0 - join * _on_chest(ribs, pts[k], plane)
			a.a *= 1.0 - join * _on_chest(ribs, pts[k+1], plane)
			# Na raiz do braço as colunas centrais também apoiam
			# sobre o tórax. O pico do deltoide fica livre para girar.
			var bridge := 0.43 * join * (1.0 - smoothstep(0.03,0.37,t))
			fa.a = lerpf(fa.a, f.a, bridge)
			ba.a = lerpf(ba.a, a.a, bridge)
		full[k] = pts[k]
		full[k+1] = pts[k].lerp(pts[k+1],0.319)
		full[b] = full[k+1]
		full[b+1] = pts[k].lerp(pts[k+1],0.681)
		full[d] = full[b+1]
		full[d+1] = pts[k+1]
		st[k] = uv[k]
		st[k+1] = uv[k].lerp(uv[k+1],0.319)
		st[b] = st[k+1]
		st[b+1] = uv[k].lerp(uv[k+1],0.681)
		st[d] = st[b+1]
		st[d+1] = uv[k+1]
		paint[k] = f
		paint[k+1] = fa
		paint[b] = fa
		paint[b+1] = ba
		paint[d] = ba
		paint[d+1] = a
	_push(full, paint, st)
	if turn > 0.001:
		# O giro mistura duas vistas sobre o mesmo relevo já iluminado.
		for i in paint.size():
			if st[i].y > 24.0 / SHADE_H:
				st[i].x += 128.0 / ATLAS_W
				paint[i].a *= turn
			else:
				paint[i].a = 0.0
		_push(full, paint, st)


## O contorno do braço junto à escápula atravessa o peito na guarda.
## Esmaecer só a pele encostada, mantendo a silhueta livre e o tecido do top.
func _blend_shoulder(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var ribs: Array = _parts.get("tronco", [])
	if ribs.is_empty():
		return
	var plane := _chest_plane(ribs)
	for i in _tt.size():
		if _tt[i] > 0.491:
			break
		var weight := 0.76*(1.0-smoothstep(-0.018,0.491,_tt[i]))
		for j in 2:
			var k := 2*i+j
			cols[k].a *= 1.0 - weight*_on_chest(ribs, pts[k], plane)


func _chest_plane(ribs: Array) -> Vector3:
	var rows: PackedFloat32Array = ribs[5]
	var low := rows.bsearch(1.07)
	var high := mini(rows.size()-1,rows.bsearch(2.342))
	var direction: Vector2 = ribs[0][high] - ribs[0][low]
	var axis := direction * (rows[high] - rows[low]) / maxf(0.01,direction.length_squared())
	return Vector3(axis.x, axis.y, rows[low] - axis.dot(ribs[0][low]))


func _on_chest(ribs: Array, point: Vector2, plane: Vector3) -> float:
	var t := plane.x * point.x + plane.y * point.y + plane.z
	if t < 1.28 or t > 2.49:
		return 0.0
	var rows: PackedFloat32Array = ribs[5]
	var i := clampi(rows.bsearch(t),1,rows.size()-1)
	var ratio := clampf((t - rows[i-1]) / maxf(0.001,rows[i]-rows[i-1]),0.0,1.0)
	var center := (ribs[0][i-1] as Vector2).lerp(ribs[0][i],ratio)
	var normal: Vector2 = ribs[1][i]
	var d := normal.dot(point - center)
	var side: PackedFloat32Array = ribs[2 if d >= 0.0 else 3]
	var radius := lerpf(side[i-1],side[i],ratio)
	return (1.0 - smoothstep(0.601,0.941,absf(d) / maxf(0.01,radius))) * (1.0 - smoothstep(2.3,2.49,t))


func _emit_edge(n: int, o: float, col: Color, fade: int, tail: int = 0) -> void:
	var pts := PackedVector2Array()
	pts.resize(n * 2)
	for i in n:
		var c := _cs[i]
		if i == 0:
			c -= (_cs[1] - _cs[0]).normalized() * o
		elif i == n - 1:
			c += (_cs[n - 1] - _cs[n - 2]).normalized() * o
		pts[i * 2] = c + _ns[i] * (_fr[i] + o)
		pts[i * 2 + 1] = c - _ns[i] * (_bk[i] + o)
	if fade <= 0:
		_push_flat(pts, col)
		_feather(n, o, col)
		return
	var cols := PackedColorArray()
	cols.resize(n * 2)
	cols.fill(col)
	for i in mini(fade, n):
		var cc := Color(col.r, col.g, col.b, col.a * float(i) / float(fade))
		cols[i * 2] = cc
		cols[i * 2 + 1] = cc
	# Ponta que continua em outra peça (a canela no pé): o contorno some antes de chegar.
	for i in mini(tail, n):
		var ct := Color(col.r, col.g, col.b, col.a * smoothstep(0.24, 1.0, float(i) / float(tail)))
		cols[(n - 1 - i) * 2] = ct
		cols[(n - 1 - i) * 2 + 1] = ct
	_push(pts, cols, _flat_uv(n * 2))


## Borda macia por fora do contorno: o renderizador do celular (Compatibility) não tem MSAA no 2D,
## então a beirada de cada membro ganha uma faixa fina que vai do tom do contorno ao transparente.
## Tira o serrilhado das pernas e dos braços na diagonal sem engrossar o traço.
func _feather(n: int, o: float, col: Color) -> void:
	var w := maxf(.93 if sculpt and outfit == "" else .45, o * .55)
	var clear := Color(col.r, col.g, col.b, 0.0)
	for sgn: float in [1.0, -1.0]:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		pts.resize(n * 2)
		cols.resize(n * 2)
		for i in n:
			var c := _cs[i]
			var off := (_fr[i] if sgn > 0.0 else _bk[i]) + o
			var nn := _ns[i] * sgn
			pts[i * 2] = c + nn * off
			pts[i * 2 + 1] = c + nn * (off + w)
			cols[i * 2] = col
			cols[i * 2 + 1] = clear
		_push(pts, cols, _flat_uv(n * 2))


## Monta as linhas de um membro de dois ossos (a→b→c). O lado da frente do osso é o do bíceps e
## do quadríceps; na junta, um leque arredonda o cotovelo e o joelho.
func _limb_rows(a: Vector2, b: Vector2, c: Vector2, prof: Array, l1: float, l2: float, k: float, col: Color, near: bool) -> void:
	var d1 := (b - a).normalized()
	var d2 := (c - b).normalized()
	if d1 == Vector2.ZERO:
		d1 = Vector2(0, 1)
	if d2 == Vector2.ZERO:
		d2 = d1
	var n1 := Vector2(d1.y, -d1.x) * dir
	var n2 := Vector2(d2.y, -d2.x) * dir
	var ts: PackedFloat32Array = prof[0]
	var fr: PackedFloat32Array = prof[1]
	var bk: PackedFloat32Array = prof[2]
	# A normal aponta para (dy,-dx). A dobra do braço fecha do lado do
	# bíceps e a da perna atrás do joelho, inclusive ao espelhar o atleta.
	var angle := d1.angle_to(d2)
	var inside := 1.0 if angle * dir < 0.0 else -1.0
	var half := minf(absf(angle) * 0.5, 1.26)
	var joint := clampi(ts.bsearch(l1 - 0.0001), 0, ts.size() - 1)
	var radius := (fr[joint] if inside > 0.0 else bk[joint]) * k
	var inset := minf(radius * tan(half), minf(a.distance_to(b), b.distance_to(c)) * 0.57)
	var crease := b + n1.rotated(angle * 0.5) * (inside * sqrt(radius * radius + inset * inset))
	var roll := maxf(0.001, radius * (1.06 + 0.38 * sin(half)))
	var zone := maxf(roll, inset + radius * 0.62)
	var upper_scale := a.distance_to(b) / l1
	var lower_scale := b.distance_to(c) / l2
	# Profundidade local das três articulações. O cotovelo sai do plano do
	# tronco quando o braço flexiona. As mãos convergem no ataque. Os raios
	# se projetam pela mesma distância focal do palco sem deslocar o contato.
	var arm := is_equal_approx(l1, L_UARM)
	# O lado côncavo acomoda os tendões por baixo da pele. Na flexão
	# as duas tangentes formam uma curva curta, sem concentrar as
	# fileiras da textura numa quina ao lado da articulação.
	var blend := smoothstep(0.024, 0.31, half) if outfit == "" else 0.0
	var tangent_a := b - d1 * zone + n1 * (inside * radius)
	var tangent_b := b + d2 * zone + n2 * (inside * radius)
	var yaw := deg_to_rad(32.0 - float(pose.get("tw", 0.0)) * (1.0 if arm else 0.6))
	var root_z := (0.78 * chest_k if arm else 0.49 * leg_k) * absf(cos(yaw))
	var middle_z := root_z + sin(half) * (0.51 if arm else 0.3)
	var end_z := 0.14 + 0.37 * sin(half) if arm else 0.57
	var sign_z := (1.0 if near else -1.0) / (24.0 - float(pose.get("orbit", 0.0)))
	_begin()
	for i in ts.size():
		var t := ts[i]
		var depth := lerpf(root_z, middle_z, smoothstep(0.0, l1, t)) if t <= l1 else lerpf(middle_z, end_z, smoothstep(l1, l1 + l2, t))
		var scale_px := k / (1.0 - depth * sign_z)
		var f := fr[i] * scale_px
		var bb := bk[i] * scale_px
		var z := (t - l1) * (upper_scale if t < l1 else lower_scale)
		var normal := n1 if t < l1 else n2
		var center := b + (d1 if t < l1 else d2) * z
		if absf(z) >= zone or half < 0.015:
			_row(center, normal, f, bb, col, t)
			continue
		# Duas bordas independentes. A de dentro converge para a interseção
		# dos contornos. A de fora contorna a ponta do osso num arco curto.
		var inner := center + normal * (f if inside > 0.0 else -bb)
		if blend > 0.0:
			var h := (1.0 + z / zone) * 0.5
			var bend := tangent_a.lerp(crease,h).lerp(crease.lerp(tangent_b,h),h)
			inner = inner.lerp(bend, blend * (1.0 - smoothstep(0.42, 1.0, absf(z) / zone)))
		else:
			inner = crease.lerp(inner, smoothstep(inset * 0.6, zone, absf(z)))
		# A superfície externa primeiro contorna o osso, depois segue
		# o novo eixo. Assim não soma a volta completa ao comprimento
		# do membro, o que deixava a rótula quadrada na flexão.
		var q := minf(absf(z) / roll, 1.0)
		var turn := 0.5 * (1.0 - q) * (1.0 - q)
		var arc := n1.rotated(angle * (turn if z < 0.0 else 1.0 - turn))
		var slide := lerpf(1.0, q * q, sin(half))
		if blend > 0.0:
			# O ápice descreve o arco do olécrano ou da patela. A
			# transição de volta ao eixo da diáfise termina tangente.
			var turn_k := sin(half) * blend
			slide = lerpf(slide, q * (2.0 - q), turn_k * 0.57)
		var outer := b.lerp(center, slide) - arc * (bb if inside > 0.0 else -f)
		var span := (inner - outer) * inside
		var ratio := f / (f + bb)
		var back := outer if inside > 0.0 else inner
		_row(back + span * (1.0 - ratio), span.normalized(), span.length() * ratio, span.length() * (1.0 - ratio), col, t)


static func _oval(c: Vector2, ax: Vector2, ay: Vector2, n: int = 12) -> PackedVector2Array:
	if not _circles.has(n):
		var pts := PackedVector2Array()
		pts.resize(n)
		for i in n:
			pts[i] = Vector2.from_angle(TAU * i / n)
		_circles[n] = pts
	return Transform2D(ax, ay, c) * (_circles[n] as PackedVector2Array)


## `layer`: 0 tudo, 1 tudo menos o braço near, 2 só o braço e a perna near (abraço por trás),
## 3 só o braço near, 4 só a perna near, 5 tudo menos o braço e a perna near, 6 só o braço far,
## 7 só a perna far. As finalizações montam a cena em camadas com isso.
## O material do palco reutiliza as articulações já projetadas no desenho.
var guard_axis := Vector4.ZERO
var crown_axis := Vector4.ZERO
## 0 e 1 são os atletas da camada lateral. Fora dela o atlas funciona sem marca.
var skin_slot := -1
var skin_profile := Vector4.ZERO
var screen_axis := Vector4.ZERO


## Uma projeção por atleta. A sombra, a mira da luva e a malha passam
## a usar os mesmos pontos, sem uma segunda correção de perspectiva.
func project_lateral(j: Dictionary, lens: Vector3, camera: Vector3) -> void:
	project_feet(j, lens.x, lens.z, camera)
	_project_guard(j, lens.x, lens.z, camera)
	j["projected"] = true


func draw(ci: CanvasItem, origin_x: float, ground_y: float, U: float, layer: int = 0, floor_lens: Vector3 = Vector3.ZERO, visual: Dictionary = {}, cast_shadow: bool = true) -> void:
	_damage_alpha = AppSettings.damage_scale()
	_skin_detail = SkinQuality.current()
	_hair_floor = ground_y
	var j := joints(origin_x, ground_y, U) if visual.is_empty() else visual
	if floor_lens.z > 0.0 and not j.has("projected"):
		project_feet(j, origin_x, U, floor_lens)
		_project_guard(j, origin_x, U, floor_lens)
	var elbow: Vector2 = j.na_el
	var wrist: Vector2 = j.na_wr
	guard_axis = Vector4(elbow.x, elbow.y, wrist.x, wrist.y)
	crown_axis = Vector4(j.head.x, j.head.y, j.na_sh.x, j.na_sh.y)
	screen_axis = Vector4(j.head.x, j.head.y, j.hip.x, j.hip.y)
	var Uh: float = j["U"]
	_prep()
	# O rosto reage ao mesmo instante do braço. Não gravar tensão,
	# suor ou recorte do plano lateral no rig usado pelo replay e 3D.
	var live := j.has("expression_2d")
	var old_effort := effort
	var old_wince := wince
	var old_gasp := gasp
	var old_blink := blink
	var wet := sheen
	var edge := rim_light
	if live:
		var expression: Vector4 = j.expression_2d
		effort = maxf(effort, 0.47 * expression.x + 0.79 * expression.y)
		wince = maxf(wince, expression.w * 0.89)
		gasp = clampf(maxf(gasp, expression.z) * (1.0 - expression.y * 0.38), 0.0, 1.0)
		blink = maxf(blink, expression.w * 0.91)
		sheen = clampf(sheen + 0.091 + 0.151 * expression.y, 0.0, 1.0)
		if edge.a > 0.0:
			var lamp := Color("9dcff5").lerp(Color("ffe6d2"), smoothstep(-0.71, 0.57, light_yaw))
			rim_light = Color(edge.lerp(lamp, 0.56), minf(0.67, edge.a * 1.06 + 0.093))
	_ink_ready()
	_parts.clear()
	_mp = PackedVector2Array()
	_mc = PackedColorArray()
	_mu = PackedVector2Array()
	if cast_shadow and layer in [0, 1, 5]:
		_shadow(j, ground_y, Uh, floor_lens)
	# Contorno escuro primeiro (separa os dois corpos quando se embolam), depois o desenho.
	_ol = maxf(0.26, Uh * 0.0065) if layer == 0 else maxf(0.4, Uh * 0.009)
	if live:
		_ol = maxf(0.45, Uh * 0.012)
	var filmed := sculpt and outfit == ""
	if filmed:
		# A luz de recorte do StageFX já separa os corpos: resta só a sombra fina entre eles.
		_ol = maxf(.14, Uh * .0027)
	_pass(j, layer)
	_ol = 0.0
	var ol_rows := _mp.size() >> 1
	_pass(j, layer)
	if rim_light.a > 0.0 and layer in [0, 1, 5] and not filmed:
		var gleam := Vector2(0.021, -0.035) if live else Vector2(0.012, -0.019)
		_rim_pass(ci, ol_rows, gleam * Uh, (j["hip"] as Vector2).y, (j["neck"] as Vector2).y)
	_flush(ci)
	if live:
		effort = old_effort
		wince = old_wince
		gasp = old_gasp
		blink = old_blink
		sheen = wet
		rim_light = edge


## A linha de guarda tem profundidade. Com o cotovelo dobrado o punho
## volta para o plano da face. Ao medir a distância, o ombro próximo
## avança em relação ao distante. A profundidade se anula no contato.
func _project_guard(j: Dictionary, ox: float, unit: float, lens: Vector3) -> void:
	var orbit := float(pose.get("orbit", 0.0))
	var freedom := smoothstep(0.035, 0.84, absf(orbit))
	if freedom <= 0.0 or not plant or not grounded():
		return
	var depth := lens.z - orbit
	var eye := Vector2(ox + lens.x * unit, float(j.gy) - lens.y * unit)
	var yaw := deg_to_rad(32.0 - float(pose.get("tw", 0.0)))
	var shoulder := 0.74 * chest_k * absf(cos(yaw))
	for side: String in ["na", "fa"]:
		var sh: Vector2 = j[side + "_sh"]
		var el: Vector2 = j[side + "_el"]
		var wr: Vector2 = j[side + "_wr"]
		var lateral := freedom if side == "na" else -freedom
		var bend := 0.5 - 0.5 * (el - sh).normalized().dot((wr - el).normalized())
		var z_sh := lateral * shoulder
		var z_el := lateral * (shoulder + 0.36 * bend)
		var z_wr := lateral * (0.10 + 0.35 * bend)
		j[side + "_sh"] = sh + (sh - eye) * (z_sh / (depth - z_sh))
		j[side + "_el"] = el + (el - eye) * (z_el / (depth - z_el))
		j[side + "_wr"] = wr + (wr - eye) * (z_wr / (depth - z_wr))


## Projeta cada apoio no próprio ponto da lona. A câmera recebe a
## abscissa do centro, sua altura e a distância ao plano médio.
## Aplica-se só no desenho, preservando as medidas de contato em U.
func project_feet(j: Dictionary, origin_x: float, unit: float, lens: Vector3) -> void:
	if not plant or not grounded():
		return
	var depth := float(pose.get("orbit", 0.0))
	var hip: Vector2 = j.hip
	for side: String in ["nl", "fl"]:
		var z := float(feet_depth[side])
		var gain := (z - depth) / (lens.z - z)
		gain *= 1.0 - float(_free_w[side])
		if absf(gain) < 0.000001:
			continue
		var toe: Vector2 = j[side + "_toe"]
		var ankle: Vector2 = j[side + "_an"]
		var shift := Vector2(toe.x - origin_x - unit * lens.x, unit * lens.y) * gain
		# Em perspectiva a perna encurta e gira como uma peça só.
		# A projeção não troca o sentido do joelho nem separa a canela.
		var axis := ankle - hip
		var knee: Vector2 = j[side + "_kn"] - hip
		var square := maxf(0.0001, axis.length_squared())
		j[side + "_kn"] = hip + knee + (shift * axis.dot(knee) - shift.orthogonal() * axis.cross(knee)) / square
		j[side + "_an"] = ankle + shift
		j[side + "_toe"] = toe + shift
		j[side + "_gy"] = float(j.gy) + shift.y


## A passada de contorno de novo, deslocada para cima e numa cor clara, antes de tudo (só a
## sobra fora da silhueta aparece: o contorno e o corpo cobrem o resto). Usa a mesma malha.
func _rim_pass(ci: CanvasItem, rows: int, off: Vector2, hip_y: float, neck_y: float) -> void:
	if rows < 2:
		return
	var rid := ci.get_canvas_item()
	var nv := rows * 2
	var need := (rows - 1) * 6
	_ensure_idx(need)
	# A luz vem de cima: cabeça, ombros e braços levantados ganham o filete, que some na cintura
	# (nas pernas e nos pés ele aparecia através das peças com transparência).
	var rc := PackedColorArray()
	rc.resize(nv)
	rc.fill(Color(rim_light, 0.0))
	var inv := 1.0 / maxf(1.0, (hip_y - neck_y) * 0.6)
	var a := rim_light.a
	for i in nv:
		var k := (hip_y - _mp[i].y) * inv
		if k >= 1.0:
			rc[i] = rim_light
		elif k > 0.0:
			rc[i] = Color(rim_light, a * k * k * (3.0 - 2.0 * k))
	RenderingServer.canvas_item_add_set_transform(rid, view * Transform2D(0.0, off))
	RenderingServer.canvas_item_add_triangle_array(rid, _strip_idx.slice(0, need), _mp.slice(0, nv), rc)
	RenderingServer.canvas_item_add_set_transform(rid, view)


## Sombra de contato na lona: acompanha o corpo (mais larga com ele deitado).
const CAST_PARTS := [
	["hip", "neck", 0.53], ["neck", "head", 0.39],
	["nl_kn", "hip", 0.27], ["fl_kn", "hip", 0.27],
	["na_sh", "na_el", 0.20], ["na_el", "na_wr", 0.16],
	["fa_sh", "fa_el", 0.20], ["fa_el", "fa_wr", 0.16],
]


func _shadow(j: Dictionary, ground_y: float, Uh: float, lens: Vector3 = Vector3.ZERO) -> void:
	var x0 := INF
	var x1 := -INF
	for k: String in ["nl_an", "fl_an", "nl_toe", "fl_toe", "hip", "head"]:
		var p: Vector2 = j[k]
		if p.y > ground_y - Uh * 1.6:
			x0 = minf(x0, p.x)
			x1 = maxf(x1, p.x)
	if x0 > x1:
		x0 = (j["hip"] as Vector2).x
		x1 = x0
	var lift := clampf((ground_y - maxf((j["nl_an"] as Vector2).y, (j["fl_an"] as Vector2).y)) / (Uh * 2.5), 0.0, 1.0)
	var cx := (x0 + x1) * 0.5
	var rx := (x1 - x0) * 0.5 + Uh * (0.75 + 0.5 * lift)
	var c := Vector2(cx, ground_y + Uh * 0.04)
	# Dois focos cruzados. A sombra se abre conforme o segmento se afasta da lona.
	var lane := clampf(px / 13.0, -1.0, 1.0)
	# Projeta os fachos no piso. A penumbra gira com o refletor, muda
	# de comprimento com a câmera e mantém os pontos de apoio no lugar.
	var pitch := lens.y / lens.z if lens.z > 0.0 else 0.304
	var d0 := Vector2(0.42 + lane * 0.34, 0.58).rotated(light_yaw)
	var d1 := Vector2(-0.38 + lane * 0.27, 0.31).rotated(light_yaw)
	var lights := [Vector2(d0.x, -d0.y * pitch), Vector2(d1.x, -d1.y * pitch)]
	for segment: Array in CAST_PARTS:
		var a: Vector2 = j[segment[0]]
		var b: Vector2 = j[segment[1]]
		var z0 := maxf(0.0, ground_y - a.y)
		var z1 := maxf(0.0, ground_y - b.y)
		var height := (z0 + z1) * 0.5 / Uh
		if height < 0.82 and float(segment[2]) < 0.30:
			# O cotovelo, antebraço e joelho que sustentam o peso escurecem a lona.
			var touch := a if z0 < z1 else b
			var shade := 1.0 - smoothstep(0.18, 0.62, minf(z0, z1) / Uh)
			_glow(Vector2(touch.x, ground_y), Vector2(0.43 * Uh, 0), Vector2(0, Uh * 0.096), Color(0.038, 0.032, 0.051, shade * 0.52), 10)
		var floor_a := ground_y
		var floor_b := ground_y
		var limb := String(segment[1]).left(2)
		if limb in ["nl", "fl"]:
			floor_b = float(j.get(limb + "_gy", ground_y))
			floor_a = lerpf(ground_y, floor_b, 0.43) if String(segment[0]).ends_with("_kn") else ground_y
		for key: Vector2 in lights:
			var p := Vector2(a.x, floor_a) + key * maxf(0.0, floor_a - a.y)
			var q := Vector2(b.x, floor_b) + key * maxf(0.0, floor_b - b.y)
			var spread := Uh * (float(segment[2]) + 0.078 * height)
			var axis := (q - p).normalized() if p.distance_squared_to(q) > 0.01 else Vector2.RIGHT
			var opacity := (0.275 - lane * 0.073 if key.x > 0.0 else 0.164 + lane * 0.053) / (1.0 + 0.21 * height)
			opacity *= minf(1.0, float(segment[2]) / 0.27)
			_glow((p + q) * 0.5, (q - p) * 0.67 + axis * spread, axis.orthogonal() * spread * 0.69, Color(0.035, 0.036, 0.072, opacity), 12)
	# Penumbra projetada pelo refletor e oclusão local sob cada pé apoiado.
	_glow(c + Vector2(Uh * (0.28 + lift), 0), Vector2(rx * 1.4, 0), Vector2(0, Uh * pitch * 1.43), Color(0.04, 0.035, 0.05, 0.23 - lift * 0.115), 20)
	# 3.47: as luzes do teto deixam uma poça escura logo abaixo de quem
	# está de pé, entre os dois apoios (cada um na própria profundidade).
	if grounded():
		var gn := float(j.get("nl_gy", ground_y))
		var gf := float(j.get("fl_gy", ground_y))
		var pa := Vector2(lerpf((j["nl_an"] as Vector2).x, (j["nl_toe"] as Vector2).x, 0.4), gn)
		var pb := Vector2(lerpf((j["fl_an"] as Vector2).x, (j["fl_toe"] as Vector2).x, 0.4), gf)
		var mid := (pa + pb) * 0.5
		mid.x = lerpf(mid.x, (j["hip"] as Vector2).x, 0.35)
		var half := absf(pb.x - pa.x) * 0.5 + Uh * 0.95
		var deep := maxf(Uh * 0.2, absf(gn - gf) * 0.5 + Uh * pitch * 0.95)
		var pool := 0.36 * (1.0 - lift)
		_glow(mid, Vector2(half, 0), Vector2(0, deep), Color(0.03, 0.026, 0.045, pool), 20)
		_glow(mid, Vector2(half * 0.62, 0), Vector2(0, deep * 0.6), Color(0.025, 0.02, 0.04, pool * 0.75), 16)
	for side: String in ["nl", "fl"]:
		var ankle: Vector2 = j[side + "_an"]
		var toe: Vector2 = j[side + "_toe"]
		# O pé descalço distribui o peso entre calcâneo e antepé. Uma só
		# elipse pintava uma sola de sapato mesmo no meio do passo.
		var foot_ground := float(j.get(side + "_gy", ground_y))
		var sole := maxf(0.0, (foot_ground - ankle.y) / Uh)
		var tip := maxf(0.0, (foot_ground - toe.y) / Uh)
		var heel := 1.0 - smoothstep(0.016, 0.24, sole)
		var pad := 1.0 - smoothstep(0.014, 0.19, tip)
		var contact := maxf(heel, pad)
		var foot := Vector2(lerpf(ankle.x, toe.x, 0.5 + 0.42 * (pad - heel)), foot_ground)
		var tangent := (toe - ankle).normalized()
		var pad_x := toe.x + 0.039 * Uh * tangent.x
		var shin: Vector2 = ankle.lerp(j[side + "_kn"], 0.38)
		var depth := clampf((foot_ground - shin.y) / Uh, 0.0, 2.5)
		var projected := Vector2(shin.x + Uh * 0.32 * depth, foot_ground - Uh * 0.12 * depth)
		var axis := projected - foot
		_glow(foot.lerp(projected, 0.6), axis * 0.86 + axis.normalized() * Uh * 0.44, axis.orthogonal().normalized() * Uh * (0.13 + 0.11 * depth), Color(0.052, 0.044, 0.075, 0.25 * (1.0 - depth * 0.32)), 10)
		if heel > 0.01:
			_glow(Vector2(ankle.x, foot_ground), Vector2(Uh * 0.21, 0), Vector2(0, Uh * 0.054), Color(0.058, 0.03, 0.06, 0.63 * heel), 10)
		if pad > 0.01:
			_glow(Vector2(pad_x, foot_ground), Vector2(Uh * 0.26, 0), Vector2(0, Uh * 0.05), Color(0.06, 0.035, 0.07, 0.62 * pad), 12)
		_glow(foot, Vector2(Uh * (0.34 + 0.29 * minf(pad, heel)), 0), Vector2(0, Uh * 0.088), Color(0.07, 0.045, 0.055, 0.24 * contact), 12)
	# Oclusão debaixo do corpo na luta de chão. Cada ponto ganha e perde a
	# sombra na própria altura, sem esperar a troca de posição do motor.
	for anchor: String in ["hip", "neck", "head"]:
		var pt: Vector2 = j[anchor]
		var width := 1.12 if anchor == "hip" else 0.79
		var weight := 1.0 - smoothstep(0.36, 1.22, (ground_y - pt.y) / Uh)
		if weight > 0.01:
			_glow(Vector2(pt.x, ground_y), Vector2(Uh * width, 0), Vector2(0, Uh * 0.19), Color(0.045, 0.036, 0.055, 0.55 * weight), 12)


func _pass(j: Dictionary, layer: int) -> void:
	var Uh: float = j["U"]
	var sk := skin.lerp(Color(0.8, 0.22, 0.18), flash * 0.106 * _damage_alpha)
	var hip: Vector2 = j["hip"]
	var neck: Vector2 = j["neck"]
	var tdir := (neck - hip).normalized()
	var tn := Vector2(-tdir.y, tdir.x) * dir
	# Giro do tronco: na base o ombro da frente fica adiantado; o golpe de trás (tw) inverte.
	var s_lead := 1.0 if lead() == "n" else -1.0
	var tw := float(pose.get("tw", 0.0))
	var turn := s_lead * sin(deg_to_rad(32.0 - tw))
	var hpo := tn * (s_lead * sin(deg_to_rad(32.0 - tw * 0.6)) * 0.09 * Uh)
	if layer in [2, 4]:
		_leg(j, "nl", hpo, sk, 1.0, Uh)
		_shorts_leg(j, "nl", hpo, 1.0, Uh)
	if layer in [2, 3]:
		_arm(j, "na", sk, 1.0, Uh)
	if layer == 6:
		_arm(j, "fa", sk, FAR, Uh)
	if layer == 7:
		_leg(j, "fl", -hpo, sk, FAR, Uh)
		_shorts_leg(j, "fl", -hpo, FAR, Uh)
	if layer >= 2 and layer != 5:
		return
	_leg(j, "fl", -hpo, sk, FAR, Uh)
	_shorts_leg(j, "fl", -hpo, FAR, Uh)
	_arm(j, "fa", sk, FAR, Uh)
	_neck(j, sk, tn, Uh)
	_torso(j, sk, tdir, tn, -turn, Uh)
	var late := head_last and layer == 0
	if not late:
		_head(j, Uh, sk)
	if layer != 5:
		_leg(j, "nl", hpo, sk, 1.0, Uh)
		_shorts_leg(j, "nl", hpo, 1.0, Uh)
	if not _belt_quad.is_empty() and _ol <= 0.0:
		_belt_at = _mp.size()
	if layer == 0:
		_arm(j, "na", sk, 1.0, Uh)
	if late:
		_head(j, Uh, sk)


## A fáscia distribui diferenças de volume pelas seções vizinhas.
## A interpolação usa o espaçamento real da malha. Não se altera a
## posição do eixo, dos punhos nem das superfícies de apoio do pé.
func _soften_flesh(start: float, end: float, gain: float) -> void:
	var i := maxi(1, _tt.bsearch(start))
	var last := mini(_tt.size()-2, _tt.bsearch(end)-1)
	if last < i:
		return
	var front := _fr[i-1]
	var back := _bk[i-1]
	while i <= last:
		var next_front := _fr[i]
		var next_back := _bk[i]
		var a := _tt[i] - _tt[i-1]
		var b := _tt[i+1] - _tt[i]
		if minf(a,b) > 0.001:
			var t := a / (a + b)
			_fr[i] = lerpf(next_front, lerpf(front,_fr[i+1],t), gain)
			_bk[i] = lerpf(next_back, lerpf(back,_bk[i+1],t), gain)
		front = next_front
		back = next_back
		i += 1


## Une as inserções após a contração dos grupos vizinhos. O lado
## interno da articulação segue as duas tangentes. A borda óssea
## externa continua na curva da patela ou do olécrano.
func _joint_fold(t: float, upper: Vector2, lower: Vector2, unit: float) -> void:
	var cross := upper.cross(lower)
	var bend := 1.0 - smoothstep(-0.61,0.976,upper.dot(lower))
	if bend < 0.003 or absf(cross) < 0.01:
		return
	var front := cross * dir < 0.0
	var extent := (0.285 + 0.378 * bend) * (0.925 if t == L_UARM else 1.0)
	var start := _tt.bsearch(t - extent) - 1
	var end := _tt.bsearch(t + extent)
	if start < 0 or end >= _tt.size():
		return
	var a := _cs[start] + _ns[start] * (_fr[start] if front else -_bk[start])
	var b := _cs[end] + _ns[end] * (_fr[end] if front else -_bk[end])
	var reach := a.distance_to(b) * 0.72
	var ra := clampf((b-a).cross(lower) / cross,0.0,reach)
	var rb := clampf(upper.cross(b-a) / cross,0.0,reach)
	# A tangente da pele diverge do eixo ósseo onde o bíceps ou a
	# panturrilha se encontram com a articulação. Seguir essa borda
	# preserva a continuidade, inclusive nas poses de flexão máxima.
	var prev := maxi(0,start-1)
	var next := mini(end+1,_tt.size()-1)
	var before := _cs[prev] + _ns[prev] * (_fr[prev] if front else -_bk[prev])
	var after := _cs[next] + _ns[next] * (_fr[next] if front else -_bk[next])
	var left := a + upper.lerp((a-before).normalized(),0.83) * (0.573 * ra)
	var right := b - lower.lerp((after-b).normalized(),0.83) * (0.573 * rb)
	var weight := smoothstep(0.014,0.34,bend)
	var scale := 1.0 / (_tt[end]-_tt[start])
	for i in range(start + 1,end):
		var u := (_tt[i]-_tt[start]) * scale
		var inner := _cs[i] + _ns[i] * (_fr[i] if front else -_bk[i])
		var outer := _cs[i] + _ns[i] * (-_bk[i] if front else _fr[i])
		var path := a.bezier_interpolate(left,right,b,u)
		# Um limite rígido de deslocamento produz um bico no vinco
		# entre bíceps e antebraço. Aqui o tecido cede gradualmente.
		var delta := path - inner
		var limit := unit * (0.407 if t == L_UARM else 0.301)
		var travel := delta.length() / limit
		if travel > 0.68:
			delta *= (1.0 - 0.32 / (1.0 + (travel - 0.68) / 0.32)) / travel
		inner += delta * weight
		var span := (inner - outer) * (1.0 if front else -1.0)
		var length := span.length()
		if length < 0.02 * unit:
			continue
		var ratio := _fr[i] / (_fr[i] + _bk[i])
		_ns[i] = span / length
		_fr[i] = length * ratio
		_bk[i] = length * (1.0-ratio)
		_cs[i] = (inner if front else outer) - span * ratio


## Sombra de contato só sobre o membro distante. Duas cápsulas seguem o
## cotovelo ou joelho próximo. A penumbra se desfaz ao abrir a guarda ou
## descruzar as pernas. Reusa as cores da tira, sem desenhar outra malha.
func _cross_shadow(a: Vector2, joint: Vector2, b: Vector2, radius: float) -> void:
	var scale := 1.0 / maxf(0.01, radius * radius)
	for i in _cs.size():
		var p := _cs[i]
		var upper := Geometry2D.get_closest_point_to_segment(p, a, joint)
		var lower := Geometry2D.get_closest_point_to_segment(p, joint, b)
		var separation := minf(p.distance_squared_to(upper), p.distance_squared_to(lower))
		var cover := 1.0 - smoothstep(0.048, 1.0, separation * scale)
		if cover > 0.001:
			var c := _cl[i]
			_cl[i] = Color(c.r * (1.0 - 0.26 * cover), c.g * (1.0 - 0.25 * cover), c.b * (1.0 - 0.16 * cover), c.a)


func _arm(j: Dictionary, side: String, sk: Color, dim: float, Uh: float) -> void:
	var sh: Vector2 = j[side + "_sh"]
	var el: Vector2 = j[side + "_el"]
	var wr: Vector2 = j[side + "_wr"]
	var is_ref := _clothed()
	var near := dim >= 1.0
	var pull_load := float(pose.get("flex_na" if near else "flex_fa", 0.0))
	var push_load := float(pose.get("push_na" if near else "push_fa", 0.0))
	if not _load(side):
		_limb_rows(sh, el, wr, _arm_p, L_UARM, L_FARM, Uh, sk, near)
		# Bíceps contraído com o braço dobrado; manga do árbitro e da roupa da caminhada.
		# Usar o ângulo real em vez da distância aparente ao pulso:
		# perspectiva e comprimento individual não são contração.
		var contraction := _elbow_curl((el - sh).normalized(), (wr - el).normalized())
		var muscle := 0.57 + 0.51 * _contour.tone
		# O volume de repouso vem do perfil do atleta. É o músculo
		# recrutado que cresce, sem arredondar a seção inteira do braço.
		var definition := clampf(_def(), 0.0, 1.0)
		# A pegada aumenta a seção dos flexores. O impacto viaja da
		# face da luva ao tríceps, sem mudar as juntas de contato.
		var force := hand_near if side == "na" else hand_far
		var grip_load := clampf(force.y,0.0,1.0)
		var blow := clampf(force.z,0.0,1.0)
		var muscle_tone := 0.39 if ko else 1.0
		var resistance := clampf(0.64 * effort + 0.56 * guard_load + 0.41 * grip_load + 0.52 * blow, 0.0, 1.0) * muscle_tone
		var humerus := (el - sh).normalized()
		var extended := smoothstep(0.62, 0.99, humerus.dot((wr - el).normalized()))
		var lift := clampf(-humerus.y, -1.0, 1.0)
		var insertion := _attachment_shift(4)
		var contracted := contraction * (0.56 + 0.26 * resistance + 0.18 * pull_load)
		var bicep_at := _biceps_peak(contracted, insertion, pull_load)
		var width := 0.492 - 0.103 * contracted
		# O antebraço cobre parte do ventre do bíceps na guarda.
		# No braço projetado o contorno migra para a cabeça longa do
		# tríceps. A perda de tensão no nocaute deixa o tecido pender.
		var tucked := smoothstep(0.22, 0.95, contraction)
		var slack := clampf(0.69 * float(ko) + 0.24 * winded, 0.0, 1.0)
		var push := extended * (0.32 + 0.68 * resistance + 0.24 * blow) * muscle_tone
		var load_arm := smoothstep(-0.88, 0.29, lift) * (0.51 + 0.32 * resistance + 0.17 * push_load)
		var pull := muscle * (0.087 * pull_load + 0.052 * grip_load)
		var press := muscle * push_load
		var long_head := 0.703 + 0.092 * push_load - 0.093 * contracted
		for i in _tt.size():
			var t := _tt[i]
			if outfit == "":
				var elbow_heat := 1.0 - smoothstep(0.018, 0.258, absf(t - L_UARM))
				_cl[i] = AthleteAnatomy.perfusion(sk, 0.51 * elbow_heat + 0.24 * resistance * (1.0 - smoothstep(0.23, 0.94, t)))
				# O deltoide envolve a cabeça do úmero e afina gradualmente até a
				# inserção. Evita uma esfera separada do bíceps na guarda alta.
				var cap := 1.0 - smoothstep(0.084, 0.615 + 0.047 * load_arm, t)
				_fr[i] *= 1.0 - (0.094 - 0.055 * resistance) * cap
				_bk[i] *= 1.0 - (0.036 - 0.083 * resistance) * cap
				_cs[i] -= humerus * Uh * 0.041 * cap
				# Na extensão o tríceps forma o contorno inferior. A cabeça do
				# deltoide desliza sobre o ombro e acompanha o braço elevado.
				var dome := smoothstep(-0.19, 0.145, t) * cap
				_fr[i] *= 1.0 - 0.099 * cap + dome * (0.023 + 0.091 * load_arm * definition)
				_bk[i] *= 1.0 - 0.078 * cap + dome * (0.029 + 0.099 * load_arm * definition)
				var head := smoothstep(-0.15,0.18,t) * (1.0 - smoothstep(0.29,0.63,t))
				_fr[i] += Uh * head * (0.015 + 0.009 * lift + 0.009 * pull_load)
				_bk[i] += Uh * head * (0.018 - 0.013 * lift + 0.017 * press)
				# O feixe posterior acompanha a omoplata. Quando o braço
				# avança, o deltoide sustenta a curva até a inserção lateral.
				var rear_cap := smoothstep(-0.211,0.054,t)*(1.0-smoothstep(0.225,0.69,t))
				# Ombro recolhido no bloqueio. Ao estender o braço a escápula
				# acompanha a guarda, sem alterar a posição de contato do punho.
				var glide := clampf(humerus.x * dir, 0.0, 1.0) * (1.0 - 0.44 * tucked)
				var shoulder := Uh * rear_cap * (0.012 + 0.022 * definition + 0.008 * load_arm)
				_cs[i] += rear_cap * Uh * Vector2(dir * 0.044 * glide, -0.029 * (guard_load + glide))
				_fr[i] += shoulder*0.79
				_bk[i] += shoulder*(0.94 + 0.21*extended)
				_cs[i] -= humerus * (0.45*shoulder)

				if t > .91 and t < 1.79:
					# Ao medir, o volume sai da dobra. O rádio aparece mais
					# distalmente e o olécrano continua visível por baixo.
					var notch := smoothstep(.91,1.17,t)*(1.-smoothstep(1.22,1.44,t))
					var radial := smoothstep(1.20,1.49,t) * (1.0 - smoothstep(1.49,1.79,t))
					_fr[i] *= 1.0 + radial * (.039 + .044 * extended) - notch*(.063+.056*extended)
					_bk[i] *= 1.0 + radial * .037 - notch*.041*extended
			if t > 0.26 and t < 1.28 and outfit != "ring" and not is_ref:
				# O ventre sobe em direção ao ombro. O tendão distal fica
				# estreito e o tríceps se firma do lado oposto na extensão.
				var peak := 1.0 - smoothstep(0.0, width, absf(t - bicep_at))
				var upper := smoothstep(0.26, 0.53, t) * (1.0 - smoothstep(0.83, 1.22, t))
				var tendon := smoothstep(0.79,1.06,t) * (1.0 - smoothstep(1.06,1.28,t))
				var triceps := smoothstep(0.29,0.59,t) * (1.0 - smoothstep(0.68 + 0.18 * push,1.25,t))
				var brachial := 1.0 - smoothstep(0.01,0.276,absf(t - 1.01 + 0.11 * contraction))
				# A contração encurta o ventre muscular e deixa a inserção
				# estreita. Na saída do golpe o tríceps assume o contorno.
				var lateral := 1.0 - smoothstep(0.006, 0.49, absf(t - long_head))
				_fr[i] *= 1.0 + muscle * (peak * (0.009 + 0.192 * contracted) - upper * (0.043 + 0.054 * push - 0.058 * contraction))
				_fr[i] += Uh * (peak * pull * 0.44 - tendon * (0.021 * contracted + 0.016 * pull))
				_bk[i] *= 1.0 + muscle * triceps * (0.011 + 0.077 * push - 0.053 * contraction)
				_bk[i] += Uh * (0.022 * lateral * press + tendon * 0.006 * press)
				_bk[i] += Uh * brachial * (0.008 + 0.013 * tucked + 0.007 * pull_load)
				_fr[i] += Uh * brachial * (0.005 + 0.011 * push)
				_cs[i] -= humerus * Uh * (0.022 * upper * contracted)
				_cs[i].y += Uh * 0.033 * slack * upper
				# A cabeça longa do tríceps une a parte de trás do ombro
				# ao cotovelo. O ventre perde espessura antes do olécrano.
				var long_belly := smoothstep(0.27,0.57,t)*(1.0-smoothstep(0.83,1.172,t))
				_bk[i] += Uh * long_belly * (0.019 + 0.017*definition + 0.014*push)
				_fr[i] += Uh * peak * (0.008 + 0.014*contracted)
			if 1.35 < t and t < 2.32 and outfit == "":
				# Braquiorradial contraído no fechamento da guarda.
				var fore := smoothstep(1.35,1.63,t) * (1.0 - smoothstep(1.69,2.32,t))
				var pronation := smoothstep(1.48,1.93,t) * (1.0 - smoothstep(1.94,2.32,t))
				# O grupo extensor do antebraço passa pelo epicôndilo.
				# O pico se aproxima do cotovelo durante a pronação.
				var extensor := 1.0 - smoothstep(0.0, 0.372, absf(t - 1.736 + 0.118 * push_load))
				_bk[i] += Uh * extensor * (0.014 * press + 0.013 * grip_load)
				_fr[i] *= 1.0 + fore * (0.066 * contraction + 0.035 * resistance - 0.084 * push) - 0.039 * pronation
				_bk[i] *= 1.0 + fore * (0.062 * resistance - 0.018 * contraction + 0.071 * grip_load) + 0.037 * pronation
				_cs[i] -= (wr - el).normalized() * (Uh * 0.059 * fore * blow)
				_fr[i] += Uh * 0.011 * fore * (grip_load + blow)
				_bk[i] += Uh * fore * (pull * 0.185 + 0.009 * press)
				_fr[i] -= Uh * pronation * 0.013 * push_load
			if is_ref:
				# Manga curta (árbitro, técnico) ou paletó até o punho com o punho branco (locutor).
				var sleeve := 2.18 if outfit == "suit" else 0.75
				if t <= sleeve:
					_cl[i] = shirt
					var loosen := 1.09 + smoothstep(0.3, 0.72, t) * (0.15 if outfit == "suit" else 0.07)
					_fr[i] *= loosen
					_bk[i] *= loosen
				elif outfit == "suit" and t <= 2.3:
					_cl[i] = Color("#ECEBE6")
					_fr[i] *= 1.04
					_bk[i] *= 1.04
				elif outfit == "polo" and t <= 0.84:
					_cl[i] = trim
			elif outfit == "walk" and t <= (0.75 if walk_top == 1 else 2.12):
				# Manga da roupa da caminhada: o pano um pouco mais largo que o braço.
				_cl[i] = shirt
				_fr[i] *= 1.13 if walk_top == 1 else 1.18
				_bk[i] *= 1.13 if walk_top == 1 else 1.18
			elif outfit == "walk" and t <= (0.84 if walk_top == 1 else 2.24):
				_cl[i] = shirt.darkened(0.22) if walk_top >= 2 else shirt
				_fr[i] *= 1.06
				_bk[i] *= 1.06
		if outfit == "":
			_soften_flesh(0.04,2.36,0.63)
			_joint_fold(L_UARM,humerus,(wr-el).normalized(),Uh)
			if not near:
				_cross_shadow(j.na_sh, j.na_el, j.na_wr, Uh * 0.59 * arm_k)
	# De cá aparece o lado de fora do braço, de lá o de dentro. O soco gira o antebraço junto.
	var reach := (el - sh).normalized().dot((wr - el).normalized())
	_skin_turn = (0.25 + 0.05 * reach) if near else (0.75 - 0.05 * reach)
	_emit(side, dim, 0.087 if near else 0.0, maxf(0.6, Uh * 0.024), 0, -1.0 if is_ref or (outfit == "walk" and walk_top >= 2) else 4.0)
	_mute = sculpt and outfit == ""
	if _ol <= 0.0 and near and outfit == "":
		var cap := (el - sh).normalized()
		var across := Vector2(cap.y, -cap.x) * dir
		var root := sh + cap * Uh * 0.12
		var shadow := Color(sk.r * 0.29, sk.g * 0.17, sk.b * 0.2, 0.32)
		var beam := Vector2(LIGHT.x,LIGHT.y)
		var summit := root + beam * Uh * 0.13
		_glow(root - beam * Uh * 0.166, across * Uh * 0.244, cap * Uh * 0.373, Color(shadow,0.302))
		_glow(summit, across * Uh * 0.254, cap * Uh * 0.332, Color(sk.lightened(0.39), 0.132 + 0.126 * push_load))
		var tone := clampf(_def(), 0.0, 1.0)
		if Uh > 13.0:
			_arm_planes(cap, (wr - el).normalized(), Uh, sk, tone)

		# O olécrano fica mais saliente na flexão e os dois tendões
		# se afastam dele ao dobrar o braço.
		var fore := (wr - el).normalized()
		var elbow_axis := (fore + cap).normalized()
		var bone := elbow_axis.orthogonal() * dir
		var flex := 1.0 - smoothstep(-0.54, 0.99, cap.dot(fore))
		var tip := _at(1.36, -0.629)
		var hollow := _at(1.31, -0.219)
		_glow(hollow,cap * Uh * 0.129,across * Uh * 0.113,Color(sk.darkened(0.61),0.174 + 0.133 * flex))
		_glow(tip,elbow_axis * Uh * 0.131,bone * Uh * 0.094,Color(sk.lightened(0.31),0.144 + 0.167 * flex))
		if Uh > 23.0:
			var groove := PackedVector2Array([_at(1.023,-0.689),_at(1.189,-0.628),hollow,_at(1.552,-0.194)])
			_soft(groove,Color(shadow,0.212+0.161*tone),Uh*0.078,tip)
			var extensor := _at(1.692,-0.124)
			var ridge := _at(1.424,0.136) - _at(2.258,-0.31)
			_glow(extensor,ridge*0.489,ridge.orthogonal()*0.064,Color(sk.lightened(0.48),0.158 + 0.134*push_load))
		# A cavidade do cotovelo escurece onde o antebraço encosta no bíceps.
		var close := 1.0 - smoothstep(-0.85, 0.48, cap.dot(fore))
		var insert := _at(1.343,0.238)
		var pit := _at(1.285,0.67)
		_glow(insert,cap * Uh * 0.179,across * Uh * 0.108,Color(sk.darkened(0.625),0.127 + 0.302 * close))
		# Na guarda o antebraço oculta parte da luz sobre a inserção.
		_glow(pit,bone * Uh * 0.182,elbow_axis * Uh * 0.084,Color(shadow,0.433*close))
		_soft(PackedVector2Array([_at(1.179,0.819),pit,insert,_at(1.49,0.092)]),Color(shadow,0.12+0.348*close),Uh*0.092,_at(1.55,0.77))
	_mute = false
	if _ol <= 0.0 and veins > 0.05 and outfit == "":
		_arm_veins(dim, Uh, sk)
	if _ol <= 0.0 and not _inks.is_empty() and (outfit == "" or (outfit == "walk" and walk_top == 1)):
		_arm_ink(dim)
	var fd := (wr - el).normalized()
	var fn := Vector2(fd.y, -fd.x) * dir
	if _ol <= 0.0 and outfit == "walk":
		_walk_sleeve(dim, Uh)
	if _ol <= 0.0 and not is_ref and (outfit != "walk" or walk_top == 1):
		_mute = sculpt and outfit == ""
		# Volume do braço em sombra e luz suaves: capa do deltoide, bíceps, tríceps e o antebraço.
		var df := _def() * (1.0 if near else 0.6)
		var mc := Color(sk.r * 0.36, sk.g * 0.27, sk.b * 0.3, 0.52 * df)
		var hl := Color(_tone(sk, 1.3), (0.26 + 0.24 * sheen) * (dim if near else 0.5))
		var ra := (0.5 + 0.2 * sheen) * (1.0 if near else 0.45)
		var ua := (el - sh).normalized() * Uh
		var ux := Vector2(ua.y, -ua.x) * dir
		var fa := fd * Uh
		var bare_up := outfit != "walk"
		_wet_skin(4.0, Uh, dim)
		if bare_up and not near:
			_soft(PackedVector2Array([_at(0.24, 0.8), _at(0.53, 0.13), _at(0.37, -0.67)]), Color(mc, 0.64 * mc.a), Uh * 0.17, _at(1.0, 0.0))
		if not near or not bare_up or Uh <= 13.0:
			_soft(PackedVector2Array([_at(0.50 if bare_up else 0.86, -0.07), _at(0.82, -0.136), _at(1.276,-0.345)]), Color(mc, mc.a * 0.53), Uh * 0.089, _at(0.9, -1.0))
		_soft(PackedVector2Array([_at(1.389, 0.507), _at(1.738, 0.052), _at(2.299, -0.123)]), Color(mc, mc.a * 0.46), Uh * 0.069, _at(1.9, -1.0))
		if bare_up:
			_glow(_at(0.18, 0.35), ua * 0.2, ux * 0.17, Color(hl, hl.a * 0.59))
			if near and sheen > 0.15:
				# O reflexo cruza o deltoide ao levantar a guarda. O suor fica
				# preso à pele na coordenada do músculo, sem ruído a cada quadro.
				_skin_glint(0.193,0.018,0.238,0.422,Uh,1.096)
				_skin_glint(0.776-0.133*pull_load-_attachment_shift(4),0.37,0.226,0.346,Uh,0.74+0.21*pull_load)
				_skin_glint(0.62+0.149*push_load,-0.4,0.202,0.375,Uh,0.61+0.36*push_load)
				_skin_glint(1.764-0.09*push_load,0.158,0.253,0.305,Uh,0.778)
				_runoff(0.19, -0.31, 0.07, Uh, 0.014, 0.87)
				_runoff(0.47, 0.27, 0.35, Uh, 0.011, 0.94)
				_runoff(0.79, -0.15, 0.72, Uh, 0.013, 0.68)
				_runoff(1.7, 0.15, 0.96, Uh, 0.012, 0.56)
			_glow(_at(0.81 - 0.15 * pull_load, 0.437), ua * (0.317 - 0.083 * pull_load) - ux * 0.026,
				ux * (0.097 + 0.022 * pull_load), Color(hl, hl.a * (0.22 + 0.36 * pull_load)))
		_glow(_at(1.702, 0.322), fa * 0.281 - fn*Uh*0.05, fn * Uh * 0.077, Color(hl, hl.a * 0.52))
		if bare_up:
			_glow(_at(0.72, -0.62), ua * 0.28, ux * 0.1, Color(mc, mc.a * 0.45))
		# Cotovelo mais vermelho (pele fina) e a luz de recorte dos refletores.
		_glow(_at(1.36,-0.463), ua*0.164, ux*0.105, Color(sk.lerp(Color("#A14C39"),0.58), 0.34 * dim),8)
		_rim(0.05 if bare_up else 0.9, 1.22, ra, Uh * 0.11)
		_rim(1.45, 2.35, ra, Uh * 0.09)
		_mute = false
	if is_ref:
		if _ol <= 0.0:
			_staff_sleeve(near, dim, Uh)
		_staff_hand(wr, fd, fn, dim, Uh * hand_size)
		return
	Uh *= hand_size
	if outfit == "ring":
		# Mão de fora (segura a placa): palma, dedos juntos, polegar e unha pintada.
		var hk := _tone(sk, dim)
		_cov(wr + fd * Uh * 0.13, fd * Uh * 0.15, fn * Uh * 0.105, 10, hk)
		_cov(wr + fd * Uh * 0.3 + fn * Uh * 0.01, fd * Uh * 0.11, fn * Uh * 0.08, 8, hk)
		_cov(wr + fd * Uh * 0.12 + fn * Uh * 0.12, fd * Uh * 0.1, fn * Uh * 0.045, 8, _tone(sk, dim * 0.95))
		if _ol <= 0.0:
			_ov(wr + fd * Uh * 0.39 + fn * Uh * 0.02, fd * Uh * 0.035, fn * Uh * 0.05, 6, _tone(trim, dim))
		return
	# Abertura, pegada e deformação independentes nas duas mãos.
	var state := hand_near if side == "na" else hand_far
	var squeeze := clampf(guard_load * 0.53 + effort * 0.61, 0.0, 1.0)
	var contact := clampf(state.z, 0.0, 1.0)
	if boxing:
		var bend := dir * (0.062 * clampf(state.y, 0.0, 1.0) - 0.043 * (1.0 - squeeze)) * (1.0 - contact)
		_boxing_glove(wr, fd * Uh, fn * Uh, bend, dim, contact)
		return
	var grasp := clampf(state.y, 0.0, 1.0) * (1.0 - contact)
	var spread := clampf(state.x, 0.0, 1.0) if state.x >= 0.0 else lerpf(0.26, 0.0, squeeze)
	if state.x < 0.0 and (ko or outfit == "walk"):
		spread = 0.49 if ko else 0.36
	spread *= 1.0 - contact
	var open := maxf(spread, grasp * 0.81)
	var wrist_angle := (0.094 * spread - 0.166 * grasp) * dir
	var long_axis := fd.rotated(wrist_angle) * Uh
	var width_axis := fn.rotated(wrist_angle) * Uh
	var gc := _tone(glove, dim)
	var cuff := _tone(corner, dim * 0.95)
	var flesh := _tone(sk, dim)
	var radius := lerpf(0.163, 0.185, smoothstep(0.67, 1.38, arm_k))
	# A faixa fica no antebraço. A mão gira no carpo e recolhe os dedos
	# debaixo da almofada; o polegar sempre fecha por fora.
	_hand_wrap(wr, fd * Uh, fn * Uh, radius, gc, cuff)
	_digits(wr, long_axis, width_axis, flesh, open, grasp, true)
	_mitt(wr, long_axis, width_axis, gc, open, grasp, contact)
	if _ol <= 0.0:
		_glove_detail(wr, long_axis, width_axis, gc, cuff, dim, open, grasp, contact)
	_opposed_thumb(wr, long_axis, width_axis, flesh, gc, open, grasp, true)


## Perfil contínuo do couro, medido a partir do carpo. O bico e a
## compressão têm a mesma medida do ponto de contato no palco.
const BOX_GLOVE := [
	Vector3(-0.067, -0.161, 0.168), Vector3(0.013, -0.176, 0.179),
	Vector3(0.083, -0.168, 0.201), Vector3(0.131, -0.194, 0.231),
	Vector3(0.178, -0.232, 0.253), Vector3(0.241, -0.248, 0.267),
	Vector3(0.322, -0.239, 0.272), Vector3(0.419, -0.207, 0.244),
	Vector3(0.487, -0.161, 0.203), Vector3(0.526, -0.087, 0.143),
	Vector3(0.544, -0.022, 0.074)]


func _boxing_glove(wr: Vector2, x: Vector2, y: Vector2, bend: float, dim: float, pressure: float) -> void:
	var leather := _tone(glove, dim)
	var piping := _tone(Color("#EDE6D4"), dim)
	_hand_wrap(wr, x * 1.67, y * 1.072, 0.177, leather.darkened(0.26), piping)
	var u := x.length()
	var T := Transform2D(x.rotated(bend), y.rotated(bend), wr)
	var edge := _ol / maxf(0.1, u)
	var bands := 1 if edge > 0.0 else (6 if u > 46.0 else 4)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var key := 0.49 - T.y.normalized().y * 0.28
	var thumb_x := T.x * 0.173 - T.y * 0.048
	var thumb_y := T.y * 0.093 + T.x * 0.026
	var thumb := T * Vector2(0.192 - pressure * 0.028, -0.173 + 0.028 * pressure)
	# O polegar fica preso contra a palma. A espuma cede primeiro
	# na frente e abre para os lados sem deslocar a faixa do pulso.
	for q: Vector3 in BOX_GLOVE:
		var crush := pressure * smoothstep(0.375, 0.534, q.x)
		var nose := smoothstep(0.401, 0.544, q.x)
		var h := smoothstep(0.0, 0.296, q.x)
		var spec := 1.0 - smoothstep(0.0, 0.183, absf(q.x - 0.329))
		for j in bands + 1:
			var lane := j / float(bands)
			var width := lerpf(q.y, q.z, lane) * (1.0 + 0.117 * crush)
			pts.append(T * Vector2(q.x - 0.035 * crush + edge * nose, width + (2.0 * lane - 1.0) * edge))
			if edge <= 0.0:
				var arc := absf(lane * 2.0 - 1.0)
				var shadow := 0.33 * (1.0 - h) + 0.27 * nose + 0.49 * arc * arc
				var sheen_k := 0.244 * spec * (1.0 - smoothstep(0.03, 0.412, absf(lane - key)))
				cols.append(leather.lightened(sheen_k + lane * 0.047).darkened(shadow))
	if edge > 0.0:
		_push_flat(pts, OL_COL)
		_cov(thumb, thumb_x, thumb_y, 12, leather)
		return
	_hand_grid(pts, cols, bands + 1)
	_glow(T * Vector2(0.298, -0.13 + 0.38 * key), T.x * 0.187, T.y * 0.097, Color("#FFF0DD44"))
	_glow(thumb + T.y * 0.026, thumb_x * 1.29, thumb_y * 1.54, Color("#100D13C9"))
	_ov(thumb, thumb_x, thumb_y, 12, leather.darkened(0.371))
	_glow(thumb + T.y * 0.021, thumb_x * 0.9, thumb_y * 0.85, Color(leather.lightened(0.35), 0.82))
	var seam := PackedVector2Array([T * Vector2(0.355,-0.17), T * Vector2(0.302,-0.102), T * Vector2(0.208,-0.079),
		T * Vector2(0.148,-0.021), T * Vector2(0.077,0.076), T * Vector2(0.052,0.184)])
	_pl(seam, Color(leather.darkened(0.81), 0.75), maxf(0.61, u * 0.013))
	# Duas costuras prendem o punho à faixa de fita.
	_ln(wr - x * 0.101 - y * 0.165, wr - x * 0.138 + y * 0.157, Color("#191A22CA"), maxf(0.44, u * 0.016))
	if u > 18.0:
		var peak := T * Vector2(0.317, 0.167)
		_glow(peak, T.x * 0.112, T.y * 0.026, Color(1.0, 0.96, 0.85, 0.55 * dim))
		for i in 3:
			var tab := T * Vector2(0.109 + 0.03 * i, 0.082 + 0.012 * i)
			_ln(tab - T.y * 0.029, tab + T.x * 0.035 + T.y * 0.041, Color(piping, 0.77), u * 0.015)
		if glove_blood > 0.014 and AppSettings.injuries == 0:
			var stain := Color("#781511", clampf(glove_blood * 0.87, 0.0, 0.86))
			_glow(T * Vector2(0.439, 0.051), T.x * 0.081, T.y * 0.128, stain)


## No punho fechado a ponta da espuma fica a 0,544 unidades do pulso.
## Na palma estendida o couro termina antes da articulação dos dedos.
## Cada seção descreve distância do pulso, altura do dorso e da palma.
const MITT := [
	[-0.028,0.151,-0.143], [0.018,0.158,-0.151], [0.085,0.163,-0.137],
	[0.141,0.188,-0.128], [0.212,0.218,-0.132], [0.307,0.236,-0.15],
	[0.382,0.238,-0.159], [0.435,0.219,-0.163], [0.489,0.19,-0.154],
	[0.518,0.149,-0.123], [0.539,0.091,-0.082], [0.544,0.051,-0.031]]
const DIGIT_LENGTH := [0.275, 0.358, 0.388, 0.353]
const DIGIT_RADIUS := [0.035, 0.041, 0.044, 0.043]


## Pressão localizada nos nós. A espuma se alarga ao afundar e preserva
## a posição da tira de pulso e das saídas dos dedos.
static func _pad_point(section: int, lane: float, open: float, grip: float, impact: float) -> Vector2:
	var cut: Array = MITT[section]
	var x := float(cut[0])
	var dist := smoothstep(0.092, 0.56, x)
	var breadth := lerpf(float(cut[2]),float(cut[1]),lane)
	var crush := smoothstep(0.375, 0.534, x) * impact
	var y := breadth * (1.0 + 0.11 * crush)
	var turn := dist * open
	y = lerpf(y, (lane - 0.5) * (0.388 - 0.046 * dist) + 0.005, turn)
	y -= grip * dist * 0.021
	x -= 0.035 * crush + 0.13 * turn
	x -= turn * 0.051 * pow(lane * 1.67 - 0.59, 2.0)
	return Vector2(x, y)


func _mitt(wrist: Vector2, along: Vector2, across: Vector2, leather: Color, open: float, grip: float, impact: float) -> void:
	var u := along.length()
	var edge := _ol / maxf(0.01, u)
	var bands := 1 if _ol > 0.0 else (8 if u > 52.0 else 4)
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var spec := clampf(0.58 - across.normalized().y * 0.37, 0.17, 0.97)
	var transform := Transform2D(along, across, wrist)
	# Fileiras transversais dão a volta em uma única almofada de couro.
	for i in MITT.size():
		var a := _pad_point(i, 0.0, open, grip, impact)
		var b := _pad_point(i, 1.0, open, grip, impact)
		var shadow := smoothstep(0.426, 0.55, float(MITT[i][0]))
		var peak := smoothstep(0.081, 0.321, a.x) * (1.0 - shadow)
		for j in bands + 1:
			var q := float(j) / bands
			# A borda junto às falanges descreve um arco ao abrir a mão.
			# Amostrar só os extremos aqui achatava a frente da luva.
			var local := _pad_point(i, q, open, grip, impact) if j > 0 and j < bands else a.lerp(b,q)
			if edge > 0.0:
				local.x += edge * shadow
				local.y += (2.0 * q - 1.0) * edge
			pts.append(transform * local)
			if edge <= 0.0:
				var lobe := maxf(0.0, 1.0 - absf(q - spec * 0.79) * 1.8)
				var bevel := smoothstep(0.0, 0.24, q) * (1.0 - smoothstep(0.76, 1.0, q))
				var sheen_k := 0.13 * peak * lobe * lobe + 0.042 * q + 0.052 * bevel
				var shade := 0.49 * shadow + 0.34 * (1.0 - bevel)
				var lit := leather.lerp(Color(0.66, 0.78, 0.95), sheen_k)
				colors.append(lit.darkened(shade))
	if edge > 0.0:
		_push_flat(pts, OL_COL)
	else:
		_hand_grid(pts, colors, bands + 1)


## Emite a malha sem instanciar nós ou materiais por dedo.
func _hand_grid(points: PackedVector2Array, colors: PackedColorArray, columns: int) -> void:
	var count := points.size() / columns
	for i in range(1, count):
		for j in columns:
			var a := (i - 1) * columns + j
			_fiber_pair(_mp, _mc, points[a], points[a + columns], colors[a], colors[a + columns], j == 0)
	# _fiber_pair liga duas tiras com uma dobra degenerada.
	_mu.append_array(_flat_uv(_mp.size() - _mu.size()))


## Bainha de couro e faixa colorida passam em torno do antebraço.
func _hand_wrap(wr: Vector2, x: Vector2, y: Vector2, radius: float, leather: Color, cuff: Color) -> void:
	if _ol > 0.0:
		_cquad(PackedVector2Array([wr - x*0.207 + y*radius, wr + x*0.035 + y*0.185, wr + x*0.035 - y*0.179, wr - x*0.207 - y*radius]),leather)
		return
	var u := x.length()
	var rows := PackedVector2Array()
	var colors := PackedColorArray()
	var tape := PackedVector2Array()
	var tape_color := PackedColorArray()
	var seam := PackedVector2Array()
	var hem := PackedVector2Array()
	# A manga comprime a pele atrás da fita, no eixo do antebraço.
	_glow(wr - x*0.192, x*0.107, y*radius, Color(0.07,0.027,0.025,0.78))
	for i in 9:
		var t := i / 8.0
		var q := t * 2.0 - 1.0
		var arch := 1.0 - q*q
		var k := 0.045 + 0.56 * q*q
		var hit := maxf(0.0,1.0 - 1.69 * absf(q - 0.31))
		var inner := wr - x * (0.203 - 0.014 * arch) + y * (radius * q)
		var outer := wr + x * (0.045 + 0.016 * arch) + y * (0.183 * q)
		_fiber_pair(rows,colors,inner,outer,leather.lightened(0.074 * hit).darkened(k),leather.darkened(0.21 + k * 0.69),false)
		var a := inner.lerp(outer,0.114) + y * (q * 0.007)
		var b := inner.lerp(outer,0.757 - 0.041*q) + y * (q * 0.008)
		var dye := cuff.lightened(0.146 * hit).darkened(k)
		_fiber_pair(tape,tape_color,a,b,dye,dye.darkened(0.088),false)
		seam.append(b)
		hem.append(a)
	_push(rows,colors,_flat_uv(18))
	_push(tape,tape_color,_flat_uv(18))
	if u > 26.0:
		_pl(seam,Color(leather.darkened(0.68),0.86),maxf(0.44,u*0.011))
		_pl(hem, Color(cuff.lightened(0.39),0.45), maxf(0.48,u*0.007))
		var tab := wr - x * 0.092 + y * 0.03
		_soft(PackedVector2Array([hem[4],tab,seam[5]]),Color(cuff.darkened(0.76),0.74),maxf(0.83,u*0.014),wr)
		if u > 56.0:
			_glow(tab + y*0.024,x*0.082,y*0.046,Color(cuff.lightened(0.47),0.58))
			_ln(hem[4]+y*0.007,tab+y*0.006,Color(cuff.lightened(0.31),0.75),u*0.005)
			for i in 8:
				var a := seam[i]-x*0.012
				var b := seam[i+1]-x*0.012
				_ln(a,a.lerp(b,0.63),Color(cuff.lightened(0.4),0.54),maxf(0.44,u*0.003))


## Falanges projetadas na câmera. Ao girar para a palma, os dedos
## abrem em leque. A pegada dobra primeiro as articulações distais.
static func _finger_joints(i: int, open: float, grip: float, mma: bool) -> PackedVector2Array:
	var fan := float(i) - 1.5
	var reach := float(DIGIT_LENGTH[i])
	# Cascata de flexão natural: o mínimo recolhe antes do indicador.
	var k := (1.0 - open) * (0.66 - 0.063 * i) + grip * (0.825 - 0.052 * i)
	var curl := open * (1.0 - grip) * float([0.083,0.061,0.034,0.041][i])
	var base := Vector2(0.376 - 0.012 * absf(i-2) - 0.022 * maxf(0.0, 1-i), -fan * 0.087)
	var spread := -fan * (0.063 + 0.045 * open) * (1.0 - 0.864 * grip)
	var pip := base + Vector2.from_angle(spread - k * 0.54 + curl * 0.81) * (reach * 0.456)
	var dip := pip + Vector2.from_angle(spread - k * 1.86 - curl * 1.84) * (reach * 0.309)
	var tip_angle := spread - k * 3.26 - curl * 3.71
	var tip := dip + Vector2.from_angle(tip_angle) * (reach * 0.235)
	if mma:
		# O indicador guia a abertura. A primeira falange sai antes
		# da ponta e as outras se desenrolam sem atravessar a palma.
		var delay := (3 - i) * 0.023 * (1.0 - grip)
		var unroll := smoothstep(0.067 + delay, 0.754 + delay, open)
		var tucked := Vector2(0.195 + 0.072 * i, -0.133 - 0.023 * (1.0 - absf(fan) * 0.67))
		var tuck := Vector2(0.048, 0.071)
		var knuckle := tucked + Vector2(0.0, -0.021)
		var middle := tucked + Vector2(-0.042, -0.039)
		var pad := tucked + Vector2(-0.079, 0.012)
		# Na projeção lateral, a ponta fechada aponta para o pulso.
		# Girar os segmentos evita o encurtamento de vetores opostos.
		var seg1 := pip - base
		var seg2 := dip - pip
		# O ângulo da última falange pode passar de meia volta.
		# Fixar o sentido anatômico evita a inversão na meia-guarda.
		var seg3 := Vector2.from_angle(lerpf((pad-middle).angle()-TAU,tip_angle,unroll))
		seg3 *= lerpf(pad.distance_to(middle), reach*0.235, unroll)
		base = (tucked + tuck).lerp(base,unroll)
		pip = base + (knuckle - tucked - tuck).slerp(seg1,unroll)
		dip = pip + (middle - knuckle).slerp(seg2,unroll)
		tip = dip + seg3
	else:
		base *= Vector2(0.82,0.77)
		pip *= Vector2(0.82,0.77)
		dip *= Vector2(0.82,0.77)
		tip *= Vector2(0.82,0.77)
	return PackedVector2Array([base,pip,dip,tip])


## Um tubo afunila na ponta e engrossa um pouco em cada articulação.
## O mesmo perfil serve ao polegar, aos dedos da luva e à equipe.
func _finger_surface(path: PackedVector2Array, radius: float, pigment: Color, nails: bool, close: bool) -> void:
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var edge := _ol
	var a := path[0]
	var b := path[1]
	var c := path[2]
	var d := path[3]
	var axis := (d-c).normalized()
	if axis.length_squared() < 0.01:
		axis = (c-b).normalized()
	# Cantos arredondados na dobra da pele, mantendo o comprimento da ponta.
	var smooth_b := b.lerp(a.lerp(c,0.5),0.27)
	var smooth_c := c.lerp(b.lerp(d,0.5),0.24)
	# Quando o dedo ocupa poucos pixels, a tira conserva a silhueta
	# e as três articulações, sem amostras de reflexo subpixel.
	if not close and radius < 3.33:
		var coarse := PackedVector2Array([a,smooth_b,smooth_c,d,d+axis*(radius*0.71+edge)])
		var low := pigment.darkened(0.39)
		var high := pigment.lightened(0.057)
		for j in 5:
			var tangent := (coarse[mini(4,j+1)]-coarse[maxi(0,j-1)]).normalized()
			var w := radius*float([1.08,1.005,0.944,0.793,0.124][j])+edge
			var cross := tangent.orthogonal()*w
			pts.append(coarse[j]-cross)
			pts.append(coarse[j]+cross)
			if edge <= 0.0:
				colors.append(low)
				colors.append(high)
		if edge > 0.0:
			_push_flat(pts,OL_COL)
		else:
			_push(pts,colors,_flat_uv(pts.size()))
		return
	var samples := PackedVector2Array([a,a.lerp(b,0.71),smooth_b,b.lerp(c,0.49),smooth_c,c.lerp(d,0.31),d,d + axis * radius * 0.53,d + axis * radius * 0.74])
	var last := samples.size() - 1
	var lit := pigment.lightened(0.116)
	var shade := pigment.darkened(0.53)
	for j in samples.size():
		var tangent := (samples[mini(last,j+1)] - samples[maxi(0,j-1)]).normalized()
		var normal := tangent.orthogonal()
		var w := radius * float([1.061,0.926,1.019,0.843,0.913,0.836,0.781,0.544,0.129][j]) + edge
		var center := samples[j]
		if j > 5:
			center += axis * edge * (j-5)/3.0
		var lo := center - normal*w
		var hi := center + normal*w
		if edge > 0:
			pts.append(lo)
			pts.append(hi)
		else:
			var bright := 0.5 - normal.y*0.34
			var ridge := 0.19 if j in [2,4,6] else 0.0
			pts.append(lo)
			pts.append(center + normal * (0.22*w))
			pts.append(hi)
			colors.append(shade.lerp(pigment,0.72*(1.0-bright)))
			colors.append(lit.lerp(pigment,0.32-ridge).darkened(0.21 if j==last else 0.0))
			colors.append(shade.lerp(pigment,0.68*bright))
	if edge > 0:
		_push_flat(pts,OL_COL)
		return
	_hand_grid(pts, colors, 3)
	if not close:
		return
	var thickness := maxf(0.38, radius*0.083)
	for j in [1,2]:
		var normal := (path[j+1] - path[j-1]).normalized().orthogonal()
		var crease := samples[j*2]
		var joint_line := PackedVector2Array([crease-normal*radius*0.61,crease+normal.orthogonal()*radius*0.16,crease+normal*radius*0.58])
		_soft(joint_line, Color(shade,0.65), thickness*1.76, path[j+1])
		_glow(crease-normal.orthogonal()*radius*0.32,normal*radius*0.76,normal.orthogonal()*radius*0.35,Color(lit,0.58))
	if nails:
		var center := d-axis*radius*0.117
		var across := axis.orthogonal()
		var bed := pigment.lerp(Color("#EAB4A3"),0.306)
		# A placa da unha acompanha a curvatura da falange distal.
		_glow(center-axis*radius*0.079,axis*radius*0.92,across*radius*0.634,Color(shade,0.66),10)
		var nail := Transform2D(axis*radius*0.926,across*radius*0.887,center)
		var edges := PackedVector2Array([Vector2(-0.68,-0.226),Vector2(-0.68,0.226),Vector2(-0.448,-0.447),Vector2(-0.448,0.447),Vector2(0.257,-0.43),Vector2(0.257,0.43),Vector2(0.568,-0.284),Vector2(0.568,0.284)])
		_push_flat(nail*edges,Color(bed,0.91))
		_pl(nail*PackedVector2Array([Vector2(0.4,-0.335),Vector2(0.521,0),Vector2(0.4,0.335)]),Color(bed.lightened(0.51),0.69),thickness)
		_glow(center + across*radius*0.18,axis*radius*0.5,across*radius*0.29,Color(bed.lightened(0.48),0.51),8)
		if radius > 5.0:
			var cuticle := nail * PackedVector2Array([Vector2(-0.39,-0.49),Vector2(-0.721,0),Vector2(-0.39,0.49)])
			_soft(cuticle,Color(shade,0.51),radius*0.142,c)
			_glow(center-axis*radius*0.45,axis*radius*0.161,across*radius*0.329,Color(bed.lightened(0.41),0.39),8)


func _digits(wr: Vector2, x: Vector2, y: Vector2, flesh: Color, open: float, grip: float, mma: bool) -> void:
	var T := Transform2D(x,y,wr)
	var u := x.length()
	for i in 4:
		var path := T * _finger_joints(i,open,grip,mma)
		var radius := float(DIGIT_RADIUS[i]) * u * (1.0 if mma else 0.815)
		var exposed := mma and open > 0.76 and grip < 0.48
		var tone := flesh.darkened((3 - i)*0.035 + (0.083 if mma else 0.0))
		_finger_surface(path,radius,tone,exposed or (not mma and outfit != "ref"),u > 42.0)
		if mma and _ol <= 0.0 and open > 0.34:
			var axis := path[1]-path[0]
			var normal := axis.normalized().orthogonal()
			var cuff := path[0] + axis * 0.408
			var rim := normal * radius * 1.09
			var socket := PackedVector2Array([cuff-rim,cuff+axis*0.049,cuff+rim])
			_push_flat(PackedVector2Array([path[0]-rim,cuff-rim,path[0]+rim,cuff+rim]), glove.darkened(0.34))
			_pl(socket,glove.darkened(0.68),maxf(0.67,0.359*radius))
			if u > 48.0:
				_glow(cuff + axis * 0.15,axis * 0.27,normal * radius,Color(flesh.darkened(0.71),0.65))
				_glow(cuff - axis * 0.18,axis * 0.32,normal * radius*0.77,Color(glove.lightened(0.32),0.53))
				_pl(socket,glove.lightened(0.168),maxf(0.37,0.089*radius))


func _opposed_thumb(wr: Vector2, x: Vector2, y: Vector2, flesh: Color, leather: Color, open: float, grip: float, mma: bool) -> void:
	var T := Transform2D(x,y,wr)
	var f := open * (1.0 - grip*0.89)
	var root := Vector2(0.103,-0.028)
	var joint := Vector2(0.192,-0.075).lerp(Vector2(0.212,-0.171),f)
	var middle := Vector2(0.259,-0.129).lerp(Vector2(0.293,-0.238),f)
	var tip := Vector2(0.36,-0.142).lerp(Vector2(0.391,-0.277),f)
	middle.y -= 0.083*grip
	tip.y -= 0.094*grip
	tip.x += 0.069*grip
	if not mma:
		root *= 0.84
		joint *= 0.84
		middle *= 0.84
		tip *= 0.84
	var thumb := T * PackedVector2Array([root,joint,middle,tip])
	var u := x.length()
	var radius := u * (0.058 if mma else 0.044)
	if _ol <= 0.0:
		_glow(thumb[1]-y*0.022,x*0.149,y*0.094,Color(0.0,0.0,0.0,0.66))
	_finger_surface(thumb,radius,flesh, mma or outfit!="ref",u>32)
	if not mma:
		return
	var panel := T * PackedVector2Array([Vector2(0.028,0.004),root,joint.lerp(root,0.21),joint.lerp(middle,0.21)])
	_finger_surface(panel,radius*1.29,leather,false,false)
	if _ol <= 0.0:
		var axis := (panel[3]-panel[2]).normalized()
		var normal := axis.orthogonal()
		_glow(panel[1]+normal*radius*0.12,axis*radius*1.78,normal*radius*0.79,Color(leather.lightened(0.29),0.54))
		# Costura no encaixe do polegar. O fole acompanha a oposição.
		if u > 34.0:
			var side := y.normalized().dot(normal)
			var ridge := normal*radius*side
			_glow(panel[0],x*0.067,y*0.107,Color(leather,0.97))
			_glow(panel[0]+ridge*0.15,x*0.069,y*0.052,Color(leather.lightened(0.15),0.62))
			var line := PackedVector2Array([panel[0]+y*0.05,panel[1]+ridge*0.915,panel[2]+ridge*0.976,panel[3]+ridge*0.691])
			_soft(line,Color(leather.darkened(0.92),0.91),radius*0.37,panel[1])
			_glow(panel[1] + ridge*0.34,axis*radius*1.63,ridge*0.42,Color(leather.lightened(0.48),0.33))
			_glow(panel[3]+axis*radius*0.63,axis*radius*0.76,normal*radius*0.96,Color(0.08,0.04,0.046,0.53))
		var edge := panel[3]+axis*radius*0.032
		_pl(PackedVector2Array([edge-normal*radius,edge+axis*radius*0.18,edge+normal*radius]),Color(leather.darkened(0.71),0.85),maxf(0.51,radius*0.16))


static func _elbow_curl(upper: Vector2, fore: Vector2) -> float:
	return 1.0 - smoothstep(-0.69, 0.96, upper.dot(fore))


## Perfil do ventre muscular em coordenadas da fibra. A inserção
## distal afina antes da origem. Avanço, largura, relevo.
const FASCICLE := [
	Vector3(-1.0,0.035,0.0), Vector3(-0.727,0.693,0.426),
	Vector3(-0.391,0.953,0.879), Vector3(-0.061,1.0,1.0),
	Vector3(0.295,0.859,0.838), Vector3(0.678,0.446,0.362),
	Vector3(1.0,0.023,0.0)
]


## Cada seção da fibra acompanha a pele já deformada. As duas margens
## se apagam sobre o contorno, inclusive quando a dobra do cotovelo
## encurta o braço. A incidência de luz é local em cada fileira.
func _muscle_plane(sk: Color, t: float, u: float, length: float, width: float, slope: float, strength: float) -> void:
	if _mute:
		return
	if strength < 0.024:
		return
	var along := _at(t + length, u) - _at(t - length, u)
	var size := (_at(t, 1.0) - _at(t, -1.0)).length() * 0.5
	if size * minf(width, 1.0 - absf(u)) < 1.12 or along.length_squared() < 5.0:
		return
	var beam := Vector2(LIGHT.x, LIGHT.y)
	var pitch := along.normalized().dot(beam) * clampf(size * width * 2.0 / along.length(), 0.28, 0.77)
	var shadow := sk * Color(0.228, 0.132, 0.199)
	var light := sk.lightened(0.28 + 0.123 * sheen)
	var warmth := sk * Color(1.114, 1.038, 1.006)
	# Projeção da fibra sobre a secção. O plano não pode trocar
	# de orientação quando o atleta fecha totalmente a guarda.
	var tilt := clampf(size * slope / maxf(1.0, along.length() * 0.5), -0.57, 0.57)
	var height := strength / (1.0 + 0.172 * strength)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	const N := 7
	points.resize(N * 8)
	colors.resize(N * 8)
	var row := maxi(0, _tt.bsearch(t - length) - 1)
	for i in N:
		var f: Vector3 = FASCICLE[i]
		var y := t + length * f.x
		while row < _tt.size() - 2 and _tt[row + 1] < y:
			row += 1
		var w := clampf((y - _tt[row]) / maxf(0.0001, _tt[row + 1] - _tt[row]), 0.0, 1.0)
		var normal := _ns[row].lerp(_ns[row + 1], w)
		var front := lerpf(_fr[row], _fr[row + 1], w)
		var back := lerpf(_bk[row], _bk[row + 1], w)
		var offset := clampf(u + f.x * slope, -0.96, 0.96)
		var center := _cs[row].lerp(_cs[row + 1], w) + normal * offset * (front if offset > 0.0 else back)
		var span := width * f.y * 0.5 * (front + back)
		var left := minf(span, 0.98 * back + offset * (front if offset > 0.0 else back))
		var right := minf(span, 0.98 * front - offset * (front if offset > 0.0 else back))
		var lateral := normal.dot(beam)
		# A luz segue a tangente da fibra, inclusive durante a rotação
		# do cotovelo. A metade em penumbra retém a cor da pele.
		var energy := f.x * pitch - 0.148
		var across := lateral - tilt * pitch
		var a := energy - 0.787 * across
		var b := energy + 0.787 * across
		var weight := minf(f.z * height, 1.52)
		var shade_a := shadow.lerp(warmth, smoothstep(-0.38, 0.263, a))
		var shade_b := shadow.lerp(warmth, smoothstep(-0.38, 0.263, b))
		shade_a.a = minf(0.79, weight * (0.192 + 0.277 * absf(a)))
		shade_b.a = minf(0.79, weight * (0.192 + 0.277 * absf(b)))
		# O reflexo desliza para o lado exposto da fibra, sem passar
		# pelo sulco vizinho. O lado oculto mantém a cor da pele.
		var key := clampf(energy + 0.49 * offset * lateral + 0.235 * absf(across), -0.58, 0.58)
		var crown := Color(light, weight * clampf(0.18 + 0.324 * key + 0.108 * sheen, 0.019, 0.427))
		var k := 2 * i
		var j := N * 4 - 2 - k
		var r := N * 4 + k
		var h := N * 8 - 2 - k
		points[k] = center - normal * left
		points[k+1] = center - normal * (left * 0.736)
		points[j] = points[k+1]
		points[j+1] = center + normal * (minf(left, right) * clampf(across * 0.48, -0.52, 0.52))
		points[r] = points[j+1]
		points[r+1] = center + normal * (right * 0.724)
		points[h] = points[r+1]
		points[h+1] = center + normal * right
		colors[k] = Color(shade_a, 0.0)
		colors[k+1] = shade_a
		colors[j] = shade_a
		colors[j+1] = crown
		colors[r] = crown
		colors[r+1] = shade_b
		colors[h] = shade_b
		colors[h+1] = Color(shade_b, 0.0)
	_push(points, colors, _flat_uv(points.size()))


## O brilho raso de um feixe acompanha a sua tangente. No lado oposto,
## a sombra de contato afunda a inserção. Os dois usam a mancha suave
## já no atlas da pele e entram no mesmo lote de vértices do lutador.
func _muscle_relief(root: Vector2, tip: Vector2, radius: float, tone: Color, depth: float) -> void:
	if _mute:
		return
	var tangent := tip - root
	var length := tangent.length()
	if length < 4.0 or radius < 1.4 or depth < 0.04:
		return
	var normal := tangent.orthogonal() / length
	var beam := Vector2(LIGHT.x,LIGHT.y)
	var slope := normal.dot(beam)
	var facing := tangent.dot(beam) / length
	var center := root.lerp(tip,0.468)
	var light := center + tangent * (0.225 * facing) + normal * (radius * 0.47 * slope)
	var shade := center - tangent * (0.16 * facing) - normal * (radius * 0.86 * slope)
	var soft := 0.93 - 0.28 * smoothstep(0.19,0.74,tone.get_luminance())
	var lift := Color(tone.lightened(0.41),minf(0.54,depth * soft * (0.38 + 0.117 * sheen)))
	var shadow := Color(tone * Color(0.216,0.139,0.181),minf(0.625,depth * (0.287 + 0.24 * absf(slope))))
	_glow(shade,tangent * 0.665,normal * radius,shadow)
	_glow(light,tangent * 0.513,normal * radius * 0.785,lift)


## O ponto mais espesso e o reflexo andam juntos ao flexionar o braço.
static func _biceps_peak(curl: float, insertion: float, pull: float) -> float:
	return 0.832 - 0.151 * curl - insertion - 0.032 * pull


func _arm_planes(upper: Vector2, fore: Vector2, unit: float, sk: Color, tone: float) -> void:
	var curl := _elbow_curl(upper, fore)
	var load_k := clampf(0.64 * effort + 0.56 * guard_load, 0.0, 1.0)
	var extended := smoothstep(0.62, 0.99, upper.dot(fore))
	var high := smoothstep(-0.88, 0.29, -upper.y)
	var insertion := _attachment_shift(4)
	var pull := float(pose.get("flex_na", 0.0))
	var push := float(pose.get("push_na", 0.0))
	var curl_load := curl * (0.56 + 0.26 * load_k + 0.18 * pull)
	var peak := _biceps_peak(curl_load, insertion, pull)
	var rotation := clampf(upper.cross(fore) * dir, -1.0, 1.0)
	var brachial := 0.093 + 0.162 * rotation
	var roll := clampf(upper.x * dir, -1.0, 1.0)
	var lateral := 0.70 + 0.083 * push - 0.096 * curl_load
	tone *= 0.54 if ko else (1.0 - 0.22 * winded)
	_muscle_plane(sk, 0.184, 0.019 - 0.082 * roll, 0.374, 0.928, -0.166 * roll, tone * (1.13 + 0.5 * high))
	_muscle_plane(sk, peak, 0.431, 0.47 - 0.093 * curl, 0.571, -0.176, tone * (0.84 + 0.48 * curl + 0.57 * pull))
	_muscle_plane(sk, lateral, -0.431, 0.517 - 0.06 * curl, 0.604, 0.196, tone * (0.94 + 0.43 * extended + 0.49 * push))
	var pronation := push * extended - 0.54 * pull
	_muscle_plane(sk, 1.721, 0.254 + 0.084 * rotation + 0.096 * pronation, 0.464, 0.626,
		-0.31 - 0.097 * pronation, tone * (0.91 + 0.51 * load_k))
	if unit > 23.0:
		_muscle_plane(sk, 0.991 - 0.048 * pull, brachial, 0.307, 0.312, -0.32, tone * (0.85 + 0.34 * pull))
		_muscle_plane(sk, 1.813 - 0.091 * pronation, -0.392, 0.465, 0.45, 0.23 + 0.15 * pronation, tone * (0.81 + 0.55 * push))
		# Os feixes anteriores do ombro se inserem ao lado do bíceps.
		_muscle_plane(sk, 0.294 + 0.045 * high, 0.448, 0.298, 0.42, -0.33, tone * (0.49 + 0.39 * push))
	# As fibras anteriores e posteriores do deltoide se encontram
	# abaixo da cabeça lateral. A marca curva termina na tuberosidade.
	var crista := _at(0.488 + 0.045 * high,-0.086 + 0.113 * roll)
	var shade := Color(sk * Color(0.22,0.132,0.164),tone*(0.16 + 0.116*load_k))
	var side := _at(0.264,-0.735)
	var front := _at(0.331,0.756)
	var hollow := _at(0.405,-0.411)
	var tendon := _at(0.453,0.28)
	_soft(PackedVector2Array([side,hollow,crista,tendon,front]),shade,unit*0.157,_at(0.672,-0.158))
	_glow(hollow,upper*unit*0.146,Vector2(upper.y,-upper.x)*unit*0.11,Color(shade,0.146*tone))
	var crease := PackedVector2Array([crista, _at(peak, -0.043 + 0.071 * push),
		_at(0.935, -0.121 + 0.113 * pull), _at(1.223, -0.324)])
	_soft(crease, Color(shade, tone * (0.313 + 0.198 * maxf(pull,push))), unit * 0.148, _at(0.85,-0.92))
	if unit > 18.0:
		# A porção lateral do deltoide acaba no V da inserção. As duas
		# cabeças do braço mudam de comprimento em sentidos opostos.
		# A malha com textura já modela o volume em repouso. Sobre
		# ela, só o relevo móvel da inserção recebe a luz de recorte.
		var muted := _mute
		_mute = muted and _skin_detail < SkinQuality.BALANCED
		var relief := (0.34 + 0.73 * tone) * (0.68 if muted else 1.0)
		_muscle_relief(_at(-0.052,0.013),crista,unit*0.169,sk,relief*(0.89+0.197*high))
		_muscle_relief(_at(peak-0.222,0.468),_at(peak+0.298,0.247),unit*0.113,sk,relief*(0.69+0.32*curl_load))
		_muscle_relief(_at(lateral-0.242,-0.517),_at(1.173,-0.422),unit*0.119,sk,relief*(0.68+0.42*extended))
		_muscle_relief(_at(1.548,0.349),_at(2.183,-0.173),unit*0.083,sk,relief*0.762)
		_mute = muted


## O vinco do dorso e a borda costurada seguem a mesma malha da espuma.
func _glove_detail(wr: Vector2, along: Vector2, across: Vector2, leather: Color, cuff: Color, dim: float, open: float, grip: float, impact: float) -> void:
	var t := Transform2D(along, across, wr)
	var u := along.length()
	var sw := maxf(0.42,u*0.009)
	var shadow := Color(leather.darkened(0.74),0.91)
	var gleam := Color(leather.lightened(0.38),0.52*dim)
	var middle := t * _pad_point(5,0.62,open,grip,impact)
	var rim := PackedVector2Array()
	var crease := PackedVector2Array()
	var welt := PackedVector2Array()
	for i in range(1,11):
		rim.append(t * _pad_point(i,0.945,open,grip,impact))
		crease.append(t * _pad_point(i,0.89,open,grip,impact))
		welt.append(t * _pad_point(i,0.1,open,grip,impact))
	_pl(rim,shadow,sw*1.16)
	_pl(crease,Color(gleam,0.37),sw*0.75)
	_pl(welt,shadow,sw*1.7)
	var shine := clampf(0.56 - across.normalized().y * 0.28 + 0.1*sheen,0.1,0.98)
	_glow(middle+across*0.043,along*0.18,across*0.113,Color(gleam,0.39*shine))
	# O painel do teto desliza pela curvatura do dorso da luva
	# quando o punho vira. A espuma achata esse reflexo no impacto.
	if u > 21.0 and _skin_detail >= SkinQuality.BALANCED:
		var light := Vector2(-0.49-0.27*light_yaw,-0.84).normalized()
		var roll := across.normalized().dot(light)
		var yaw := along.normalized().dot(light)
		var pane := t*_pad_point(5,0.5+0.266*roll,open,grip,impact)
		pane += along*0.083*yaw
		var major := along*(0.186-0.053*impact)-across*(0.038*roll)
		var minor := across*(0.063+0.027*impact)
		var beam := clampf(dim*(0.281+0.24*roll+0.18*absf(yaw)),0.035,0.574)
		_glow(pane,major,minor*1.659,Color(0.536,0.649,0.779,0.443*beam))
		_glow(pane+minor*0.216,major*0.819,minor*0.473,Color(0.946,0.961,0.995,0.621*beam))
	var knuckles := PackedVector2Array()
	# O enchimento é contínuo. A luz só separa as cabeças dos metacarpos.
	for i in 4:
		var lane := 0.176 + 0.203*i
		var knuckle := t * _pad_point(6,lane,open,grip,impact)
		knuckle -= along * (0.019*absf(1.0-i) + 0.024*impact)
		knuckles.append(knuckle)
		var bulge := 0.107 - 0.028*impact + 0.015*grip
		var pad := along*bulge - across*(0.009*(i-1.5))
		_glow(knuckle,pad,across*(0.061+0.012*impact),Color(leather.lightened(0.291),0.73*dim),8)
		if u > 28.0:
			var grain := knuckle + along*0.049 + across*0.013
			_glow(grain,along*0.033 - across*0.011,across*0.024,Color(gleam,0.59*shine),8)
			if i > 0:
				var seam := knuckle.lerp(knuckles[i-1],0.5)
				var end := t * _pad_point(9,lane - 0.103,open,grip,impact)
				_soft(PackedVector2Array([seam-along*0.057,seam,end]),Color(shadow,0.73),sw*1.56,seam+across)
				_glow(seam+across*0.006,along*0.088,across*0.024,Color(shadow,0.63),8)
				_glow(seam-across*0.012,along*0.089,across*0.011,Color(gleam,0.57*shine),8)
	# Vira da almofada articulada. A linha não invade os dedos abertos.
	var fold := PackedVector2Array()
	for i in 9:
		var v := i * 0.125
		fold.append(t * _pad_point(3,0.12+0.77*v,open,grip,impact) + along * (0.049*sin(PI*v)-0.008))
	_pl(fold,shadow,sw*1.4)
	if u > 42.0:
		for i in range(1,8,2):
			_ln(fold[i]+along*0.012,fold[i+1]+along*0.012,Color(gleam,0.48),sw*0.58)
		var fold_color := Color(gleam,0.56)
		for i in range(1,9,2):
			_ln(crease[i],crease[i+1],fold_color,sw*0.492)
	# Aplique em relevo no dorso, no mesmo sentido da fita do córner.
	var badge := Transform2D(along*0.748, across*0.747, middle - along*0.069 + across*0.013)
	var pulse := PackedVector2Array([Vector2(-0.065,0.039),Vector2(0.003,-0.033),Vector2(0.079,0.048)])
	_pl(badge * pulse,Color(shadow,0.65),maxf(1.12,u*0.037))
	_pl(badge * pulse,Color(cuff.lightened(0.073),0.93),maxf(0.86,u*0.024))
	if u > 25.0:
		badge.origin += across*0.033
		_pl(badge * pulse,Color(0.942,0.921,0.876,0.86*dim),maxf(0.62,u*0.014))
	if impact > 0.02:
		var edge := t * _pad_point(9,0.55,open,grip,impact)
		_glow(edge,along*0.041,across*0.145,Color(shadow,impact*0.59))
		_glow(edge-along*0.028,along*0.024,across*0.102,Color(gleam,impact*0.47))
	if glove_blood > 0.014 and AppSettings.injuries == 0:
		var stain := Color("#741616",clampf(glove_blood*0.91,0.0,0.84))
		for i in 3:
			var mark := knuckles[i] + along*(0.071 - 0.018*i)
			_glow(mark,along*(0.094-0.013*i)+across*0.016,across*0.046,stain,8)
		if glove_blood > 0.16:
			# O couro não absorve: o sangue corre das juntas para o dorso e o punho.
			var spread := smoothstep(0.16, 0.72, glove_blood)
			for i in 3:
				var root := knuckles[i]
				_glow(root - along * (0.07 + 0.05 * i), along * (0.10 + 0.13 * spread), across * (0.055 + 0.02 * i), Color("#5C0F10", 0.78 * spread), 8)
				_dot(root - along * (0.12 + 0.09 * i) + across * 0.045 * (i - 1), maxf(0.4, u * (0.010 + 0.006 * i)), Color("#6E1012", spread))


## Luva fina do árbitro e dedos livres da comissão. O gesto abre a
## palma e estende primeiro o indicador e o médio.
func _staff_hand(wr: Vector2, fd: Vector2, fn: Vector2, dim: float, u: float) -> void:
	var x := fd * u
	var y := fn * u
	var glove_on := outfit == "ref"
	var base := _tone(hand, dim)
	var dark := base.darkened(0.46)
	var light := _tone(hand.lightened(0.19), dim)
	var open := clampf(gesture, 0.0, 1.0)
	_digits(wr,x,y,base,open,0.0,false)
	var transform := Transform2D(x,y,wr)
	var path := transform * PackedVector2Array([Vector2(-0.046,0.0),Vector2(0.074,0.0),Vector2(0.172,0.0),Vector2(0.244,0.0)])
	_finger_surface(path, u*0.137, base, false, false)
	if _ol <= 0.0:
		for i in 3:
			var end := wr + x*0.274 + y*(0.065*i - 0.053)
			var start := wr + x*0.051 + y*(0.025*i - 0.019)
			_glow(start.lerp(end,0.64), (end-start)*0.63, y*0.033,Color(light,0.38))
			_ln(end - y*0.019, start - y*0.012, Color(dark,0.58),maxf(0.38,0.007*u))
	_opposed_thumb(wr,x,y,base,base,open,0.0,false)
	if glove_on:
		_cquad(PackedVector2Array([wr-x*0.098+y*0.139,wr+x*0.015+y*0.135,wr+x*0.015-y*0.135,wr-x*0.098-y*0.139]),base)
		if _ol <= 0.0:
			_glow(wr-x*0.036+y*0.053,x*0.063,y*0.086,Color(light,0.63))
			_ln(wr-x*0.088-y*0.134,wr-x*0.088+y*0.134,light,maxf(0.58,u*0.014))
			for i in 2:
				var a := wr+x*(i*0.046)
				_ln(a+y*0.085,a+x*0.068,Color(dark,0.65),maxf(0.54,u*0.009))


## Reutiliza as fileiras da peça, mantendo a trama no lugar mesmo ao
## dobrar a manga. Tecido, luz e costuras entram no mesmo lote do corpo.
func _fabric_grain(start: float, stop: float, opacity: float, twist: float = 0.0) -> void:
	if opacity <= 0.0 or stop <= start:
		return
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var tint := PackedColorArray()
	var col := Color(Color.WHITE, opacity)
	for i in _tt.size():
		var t := _tt[i]
		if t < start or t > stop:
			continue
		var ratio := (t - start) / maxf(1.36, stop - start)
		var v := (FIBER_Y + 0.5 + 255.0 * ratio) / SHADE_H
		var shear := twist * ratio * (1.0 - ratio) * 510.0 / SHADE_H
		# Dissolve a trama ao entrar nas costuras e na barra avulsa.
		var edge := minf(stop - t, t - start)
		col.a = opacity * smoothstep(0.0, 0.12 * (stop - start), edge)
		pts.append(_cs[i] - _ns[i] * (_bk[i] * 0.985))
		pts.append(_cs[i] + _ns[i] * (_fr[i] * 0.985))
		uv.append(Vector2(768.5 / ATLAS_W, v - shear))
		uv.append(Vector2(895.5 / ATLAS_W, v + shear))
		tint.append(col)
		tint.append(col)
	if pts.size() > 2:
		_push(pts, tint, uv)


## As costuras são avaliadas na faixa curva da manga, já deformada pelo cotovelo.
func _staff_sleeve(near: bool, dim: float, u: float) -> void:
	var shade := Color(shirt.darkened(0.68), dim * 0.62)
	var light := Color(shirt.lightened(0.45), 0.32 * dim)
	var cuff := 2.16 if outfit == "suit" else 0.73
	if near and u > 19.0:
		_fabric_grain(-0.14, cuff, 0.45)
	var seam := PackedVector2Array([_at(-0.05, -0.57), _at(0.2, -0.78), _at(0.49, -0.66), _at(0.72, -0.7)])
	_pl(seam, Color(shade, 0.48 * dim), maxf(0.64, u * 0.029))
	_glow(_at(0.26, -0.4), _at(0.34, 0.21) - _at(0.34, -0.28), _at(0.49, -0.43) - _at(0.21, -0.5), Color(light, 0.21 * dim))
	_ln(_at(cuff, -0.98), _at(cuff, 0.98), shade, maxf(1.0, u * 0.035))
	_ln(_at(cuff - 0.061, -0.96), _at(cuff - 0.061, 0.94), light, maxf(0.65, u * 0.014))
	_soft(PackedVector2Array([_at(0.07, -0.77), _at(0.23, -0.54), _at(0.61, -0.8)]), shade, u * 0.083, _at(0.36, 0.73))
	_glow(_at(0.12, 0.31), _at(0.33, 0.25) - _at(0.05, 0.25), _at(0.13, 0.83) - _at(0.13, 0.31), light)
	if outfit == "suit":
		for i in 3:
			var h := 1.16 + i * 0.124
			_soft(PackedVector2Array([_at(h, -0.95), _at(h + 0.103, -0.24), _at(h + 0.065, 0.54)]), shade, u * 0.087, _at(h + 0.24, 0.1))
			_dot(_at(2.08 - i * 0.095, -0.38), u * 0.031, _tone(Color("#A7A398"), dim))
		return
	_glow(_at(1.72, 0.44), _at(2.19, 0.4) - _at(1.7, 0.4), _at(1.7, 0.87) - _at(1.7, 0.42), Color(skin.lightened(0.38), 0.27 * dim))
	_soft(PackedVector2Array([_at(1.17, -0.67), _at(1.34, -0.28), _at(1.67, -0.38)]), Color(skin.darkened(0.5), dim * 0.35), u * 0.1, _at(1.4, 0.6))
	if not near:
		return
	var a := _at(0.38, 0.0)
	var y := (_at(0.08, 0.0) - _at(0.68, 0.0)).normalized() * u
	var x := Vector2(-y.y, y.x) * dir
	if duty == "medico":
		_ov(a, x * 0.179, y * 0.179, 16, Color("#E3F4EF"))
		# Bastão e serpente do serviço médico, em azul-petróleo.
		_ln(a + y * 0.13, a - y * 0.13, shorts, u * 0.033)
		for i in 5:
			var p := a + y * (0.088 - 0.038 * i)
			_ln(p + x * (0.05 if i % 2 == 0 else -0.05), p - y * 0.038 + x * (-0.05 if i % 2 == 0 else 0.05), shirt, u * 0.026)
	elif duty in ["arbitro", "seguranca"]:
		_ov(a, x * 0.163, y * 0.18, 16, Color("#B7A478"))
		_ov(a, x * 0.14, y * 0.158, 16, shorts.darkened(0.6))
		for i in 3:
			var p := a + y * (0.064 - i * 0.055)
			_ln(p - x * 0.088, p + x * 0.088, trim if i != 1 else Color("#CF5148"), maxf(0.88, u * 0.026))
	else:
		for i in 3:
			var p := a + x * (0.11 - i * 0.092) + y * (i * 0.035)
			_ln(p - x * 0.05 - y * 0.122, p + x * 0.05 + y * 0.052, trim, maxf(1, u * 0.046))
		if duty == "tecnico":
			var center := _at(2.29, 0.0)
			var axis := (_at(2.16, 0.0) - center).normalized() * u
			_ln(_at(2.29, -1.0), _at(2.29, 1.0), Color("#14171F"), u * 0.15)
			_ov(center, axis * 0.113, axis.orthogonal() * 0.11, 12, Color("#A4B0B8"))
			_ov(center, axis * 0.087, axis.orthogonal() * 0.084, 12, Color("#151B22"))
			_ln(center, center + axis * 0.06, Color.WHITE, maxf(0.72, u * 0.012))


## Manga da roupa da caminhada: a barra da camiseta, ou o punho canelado e as dobras do moletom
## no cotovelo (a tira do braço já está montada: `_at` anda nela).
func _walk_sleeve(dim: float, Uh: float) -> void:
	var dark := Color(shirt.darkened(0.5), 0.8 * dim)
	if walk_top == 1:
		_ln(_at(0.74, -1.0), _at(0.74, 1.0), dark, maxf(1.0, Uh * 0.035))
		_soft(PackedVector2Array([_at(0.28, -0.7), _at(0.5, -0.35), _at(0.66, -0.6)]), Color(shirt.darkened(0.6), 0.45 * dim), Uh * 0.05, _at(0.5, 0.5))
		return
	# Moletom: dobras no cotovelo, o punho mais escuro e a luz de cima no ombro.
	_soft(PackedVector2Array([_at(1.12, -0.8), _at(1.3, -0.3), _at(1.22, 0.3)]), Color(shirt.darkened(0.55), 0.5 * dim), Uh * 0.06, _at(1.3, 0.9))
	_soft(PackedVector2Array([_at(1.5, -0.7), _at(1.62, -0.1)]), Color(shirt.darkened(0.5), 0.35 * dim), Uh * 0.05, _at(1.6, 0.8))
	_soft(PackedVector2Array([_at(0.45, -0.6), _at(0.7, -0.2), _at(0.85, -0.55)]), Color(shirt.darkened(0.5), 0.35 * dim), Uh * 0.05, _at(0.7, 0.6))
	_glow(_at(0.25, 0.3), (_at(0.6, 0.0) - _at(0.1, 0.0)) * 0.6, (_at(0.25, 1.0) - _at(0.25, 0.0)) * 0.5, Color(shirt.lightened(0.3), 0.22 * dim))
	for q in 3:
		var tq := 2.14 + 0.035 * float(q)
		_ln(_at(tq, -0.95), _at(tq, 0.95), Color(shirt.darkened(0.4), 0.45 * dim), maxf(0.6, Uh * 0.018))


## Gente vestida (árbitro, locutor, técnico): manga, calça e sapato no lugar de pele e calção.
func _clothed() -> bool:
	return outfit == "ref" or outfit == "suit" or outfit == "polo"


func sit_now() -> bool:
	return float(pose.get("sit", 0.0)) > 0.5


## Definição muscular: some com barriga, é mais leve nas mulheres e cresce com o braço forte.
func _def() -> float:
	if outfit == "" and _contour != null:
		# Volume permanece visível sob gordura subcutânea. A definição
		# superficial diminui sem apagar joelho, escápula ou cotovelo.
		return (0.34 + 0.72 * _contour.tone) * (1.0 - 0.42 * _contour.soft) * (0.84 if fem else 1.0)
	return (0.38 + 0.85 * float(surface_row >> 1) / 4.0) * clampf(1.0 - belly * 1.6, 0.0, 1.0) * (0.5 if fem else 1.0) * (0.55 if outfit == "ring" else 1.0) * (0.75 + 0.5 * clampf((arm_k - 0.85) / 0.5, 0.0, 1.0))


func _leg(j: Dictionary, side: String, off: Vector2, sk: Color, dim: float, Uh: float) -> void:
	var hip: Vector2 = (j["hip"] as Vector2) + off
	var kn: Vector2 = (j[side + "_kn"] as Vector2) + off * 0.3
	var an: Vector2 = j[side + "_an"]
	var toe: Vector2 = j[side + "_toe"]
	var is_ref := _clothed()
	var near := dim >= 1.0
	var col := shorts if is_ref else sk
	var quad_load := float(pose.get("quad_nl" if near else "quad_fl", 0.0))
	var ham_load := float(pose.get("ham_nl" if near else "ham_fl", 0.0))
	var calf_shift := _attachment_shift(5) if outfit == "" else 0.0
	# Pé: gira em volta do osso do tornozelo (acima da sola), com o peito do pé para o lado da frente
	# da canela. Vai por baixo da canela, sem risco entre os dois: é pele contínua.
	var f := (toe - an).normalized()
	if f == Vector2.ZERO:
		f = Vector2(dir, 0)
	var upv := Vector2(f.y, -f.x) * dir
	var kw := (kn - an).normalized()
	var ring := outfit == "ring"
	var fk := Uh * foot_size * (0.95 + 0.1 * leg_k) * (1.12 if is_ref else (1.06 if ring else 1.0))
	# A bota do boxe acompanha a mesma dobra do antepé dos outros calçados.
	var shoe := is_ref or ring or boxing
	var fcol := Color(0.07, 0.07, 0.08) if is_ref else (Color("#F1EFEA") if ring else sk)
	if boxing:
		fcol = boxing_boot
	var gy := float(j.get(side + "_gy", j.get("gy", an.y)))
	var bone := an + kw * (ANKLE_H * fk)
	var org := bone - upv * (ANKLE_H * fk)
	org.y = minf(org.y, maxf(gy, an.y))
	# Calcanhar levantado com a ponta na lona: o pé dobra na bola e os dedos ficam deitados.
	var bent := gy - an.y > Uh * 0.1 and gy - toe.y < Uh * 0.08 and f.x * dir > 0.3 and upv.y < 0.0
	# Pé de apoio de quem chuta ou gira o quadril: o calcanhar gira para o alvo e, de lado, o pé
	# aparece encurtado (a ponta vem para a câmera), sem virar para trás.
	var other := "fl" if side == "nl" else "nl"
	var piv := 0.0
	if not sit_now() and gy - an.y < Uh * 0.15 and gy - (j[other + "_an"] as Vector2).y > Uh * 0.8:
		piv = smoothstep(22.0, 68.0, absf(float(pose.get("tw", 0.0))))
	# O pivô continua visível enquanto o calcanhar sobe. O outro pé
	# saindo do chão transfere a carga de forma progressiva para este.
	var press := 1.0 - smoothstep(0.004, 0.139, (gy - toe.y) / Uh)
	var pressure := press * smoothstep(0.14, 0.52, -upv.y)
	var support := smoothstep(0.12, 0.94, (gy - (j[other + "_an"] as Vector2).y) / Uh)
	var pivot := smoothstep(18.0, 69.0, absf(float(pose.get("tw", 0.0)))) * support * pressure if not sit_now() else 0.0
	var ball_load := pressure * (0.54 + 0.32 * support + 0.14 * smoothstep(0.02, 0.34, (gy - an.y) / Uh))
	var fshort := 1.0 - 0.42 * piv
	if not shoe:
		# A origem do esqueleto é uma guia de contato na lona, não
		# o centro da articulação. Reconstituir o maléolo a partir
		# da planta, com o mesmo referencial para pé e fim da tíbia.
		var kneeling := smoothstep(0.38, 0.70, -f.x * dir) * (1.0 - smoothstep(0.55, 0.77, (gy - an.y) / fk))
		if kneeling > 0.0:
			f = f.lerp(Vector2(-dir, 0), kneeling).normalized()
			upv = Vector2(f.y, -f.x) * dir
		# Um avanço profundo roda sobre o antepé. Inclinar o calcâneo
		# sem deslocar a bola da posição onde a passada a plantou.
		var step_anchor := an
		var extra := smoothstep(0.43, 0.83, kw.dot(f)) * pressure * 0.46
		if extra > 0.0:
			var pitch := minf(1.047, atan2(f.y, f.x * dir) + extra)
			var sole_axis := Vector2(dir * cos(pitch), sin(pitch))
			step_anchor += (f - sole_axis) * (0.54 * fk)
			f = sole_axis
			upv = Vector2(f.y, -f.x) * dir
		var offset := 0.208 * fk
		var origin_air := an + (kw - upv) * offset
		# A bola do pé fica em 0,54 da malha. A junta do pé se
		# orienta pela guia de 0,55 U, independente do seu tamanho.
		# Compensa a dobra e a rotação de _bare_foot no próprio apoio.
		var pivot_origin := step_anchor
		if pressure > 0.0 and f.x*dir > 0.0 and f.y > 0.0:
			# O pé de trás gira sobre os metatarsos. A guia pode ficar
			# quase vertical em uma passada comprida. Limitar o ângulo
			# do retropé e resolver a altura pelo mesmo ponto de apoio
			# impede que só os dedos dobrem a 90 graus contra a lona.
			var pitch := minf(atan2(f.y,f.x*dir),.92 + .09*support)
			f = f.lerp(Vector2(dir*cos(pitch),sin(pitch)),pressure).normalized()
			upv = Vector2(f.y,-f.x)*dir
			pivot_origin.y = gy - .54*fk*f.y
		var ball := toe.x + dir * (0.54 * fk - 0.55 * Uh)
		var hinge := 0.026
		pivot_origin.x = ball - fk * (0.54 * f.x + hinge * (dir - f.x) - pivot * dir * (0.118 * 0.54 + 0.13 * hinge))
		org = origin_air.lerp(pivot_origin, pressure)
		var folded := an + kw * (0.185 * fk) - upv * offset
		folded.y = minf(folded.y, gy - 0.389 * fk)
		org = org.lerp(folded, kneeling)
		bone = org + upv * offset
		kw = (kn - bone).normalized()
	if not _load(side + "p"):
		_begin()
		if not shoe:
			_bare_foot(org, an, f, kw, fk, sk, near, gy, pressure, pivot, ball_load)
		else:
			var ball := org + f * (0.49 * fk)
			for row: Array in FOOT_TAB:
				var fx := float(row[0])
				var sole_y := float(row[1]) + (0.0 if near else FOOT_ARCH * _arch_k(fx))
				var cy := (sole_y + float(row[2])) * 0.5 * fk
				var hr := (float(row[2]) - sole_y) * 0.5 * fk
				var nf := upv
				if bent and fx > 0.49:
					_row(Vector2(ball.x + dir * (fx - 0.49) * fk, minf(ball.y, gy) - cy * 0.9), Vector2.UP, hr, hr, fcol, FOOT_T)
				else:
					_row(org + f * (fx * fk * (fshort if fx > 0.0 else 1.0 - 0.2 * piv)) + upv * cy, nf, hr * (1.0 + 0.12 * piv), hr * (1.0 + 0.12 * piv), fcol, FOOT_T)
	if shoe:
		# Calçado: luz de cima de chapa (a tira é fina e ficaria só com o lado da sombra).
		_emit(side + "p", minf(1.0, dim * 1.0))
		if _ol <= 0.0:
			var x := f * fk
			var y := upv * fk
			var rubber := Color("#171A1F") if outfit == "suit" else (Color("#B5B8BC") if outfit == "polo" or ring else Color("#555963"))
			_ln(org - x * 0.24 + y * 0.052, org + x * 0.49 + y * 0.055, _tone(rubber, dim), fk * 0.076)
			if not bent:
				_ln(org + x * 0.48 + y * 0.055, org + x * 0.77 + y * 0.059, _tone(rubber, dim), fk * 0.064)
				_glow(org + x * 0.59 + y * 0.125, x * 0.18, y * 0.046, Color(0.65, 0.69, 0.8, 0.38 * dim))
			for i in 3:
				var lace := org + x * (0.294 + i * 0.06) + y * (0.259 - i * 0.032)
				_ln(lace, lace - x * 0.05 - y * 0.068, Color(0.57, 0.59, 0.64, 0.58 * dim), maxf(0.72, fk * 0.02))
	else:
		# Pé descalço com a mesma pele da canela (a textura da perna na altura do tornozelo): antes o
		# pé tinha um sombreado liso próprio e parecia uma sapatilha de outro material.
		_emit(side + "p", dim, 0.0, 1.0, 0, 5.0)
	# De ponta de pé esticada a canela termina no osso (sem sobrar toco embaixo do calcanhar).
	var point := smoothstep(0.1, 0.6, f.dot(-kw))
	var an_d := an.lerp(bone, point) if shoe else bone - kw * (0.126 * fk)
	if not _load(side):
		_limb_rows(hip, kn, an_d, _leg_p, L_THIGH, L_SHIN, Uh, col, near)
		if not is_ref:
			# 1.52.1: a canela acaba no osso do tornozelo e some dentro do pé, em vez de descer como
			# um tubo até a sola e deixar um retângulo por cima do pé (o "pé de bloco").
			_cut_shin(kn, an_d, bone, fk)
		# Panturrilha e coxa contraem com o joelho dobrado.
		var flex := 0.5 * (1.0 - clampf((kn - hip).normalized().dot(-kw), -1.0, 1.0))
		if not is_ref:
			# O gastrocnêmio também contrai ao apoiar o peso na ponta do pé.
			var load_k := (1.0 - smoothstep(0.08, 0.38, (gy - toe.y) / Uh)) * smoothstep(0.15, 0.60, (gy - an.y) / Uh)
			var plantar := smoothstep(0.08, 0.86, f.dot(-kw))
			var calf_flex := minf(1.0, flex * 0.37 + load_k * 0.56 + 0.36 * plantar
				+ 0.08 * effort + 0.28 * ham_load + 0.11 * quad_load) * (0.61 + 0.39 * _contour.tone)
			var knee_weight := (1.0 - smoothstep(0.0, 0.34, (gy - toe.y) / Uh)) * smoothstep(0.01, 0.31, flex)
			var lumbar := ((j.neck as Vector2) - hip).normalized()
			var folded := smoothstep(-0.96, 0.57, (kn - hip).normalized().dot(lumbar))
			# A contração voluntária ainda engrossa o vasto medial
			# quando o pé já sustentava todo o peso.
			var brace := 0.52 * knee_weight + 0.23 * (1.0 - flex)
			var drive := (0.24 + 0.25 * (1.0 - flex)) * effort
			var quad_flex := minf(1.0, 0.73 * brace + 0.82 * drive + 0.35 * quad_load) * (0.6 + 0.4 * _contour.tone)
			for i in _tt.size():
				var t := _tt[i]
				if t < 0.24 and not ring:
					# Sob o cós também há tecido. O painel da coxa tem uma
					# transição suave e não deve deixar a pele aparecer.
					_cl[i] = Color(shorts, smoothstep(-0.09, 0.095, t) if near else 1.0)
				if t <= 0.65:
					# A virilha encurta na flexão e transfere espessura para
					# os posteriores em torno da articulação da coxa.
					var joint_fold := (1.0 - smoothstep(0.04, 0.65, t)) * folded
					_fr[i] *= 1.0 - 0.128 * joint_fold
					_bk[i] *= 1.0 + 0.062 * joint_fold
				if t > 0.41 and not ring:
					var patella := 1.0 - smoothstep(0.041, 0.302, absf(t - L_THIGH))
					var ankle_heat := smoothstep(3.04, 3.48, t)
					_cl[i] = AthleteAnatomy.perfusion(_cl[i], patella * (0.46 + 0.24 * flex) + ankle_heat * 0.29)
				if t > 2.96 and not ring:
					var taper := smoothstep(2.96, 3.37, t)
					_fr[i] *= 1.0 - 0.074 * taper
					_bk[i] *= 1.0 - 0.093 * taper
				if t > 1.27 and t < 2.32 and not ring:
					# O tendão do quadríceps continua até a patela. Os
					# côndilos e as duas inserções do gastrocnêmio
					# preenchem o espaço atrás do joelho flexionado.
					var tendon := 1.0 - smoothstep(0.01,0.23,absf(t-1.622))
					var knee := 1.0 - smoothstep(0.012,0.338,absf(t-1.903))
					var cross := smoothstep(1.30,1.61,t) * (1.0 - smoothstep(1.94,2.25,t))
					_fr[i] += Uh * tendon * (0.011 + 0.017 * quad_flex)
					# Preencher os côndilos dos dois lados sem aumentar o
					# vértice da patela nem deslocar o apoio do esqueleto.
					var condyle := smoothstep(1.36,1.668,t)*(1.0-smoothstep(1.717,1.922,t))
					_bk[i] += Uh*condyle*(0.019 + 0.01*flex)
					_fr[i] += Uh*condyle*(0.012 + 0.008*quad_flex)
					_bk[i] += Uh * cross * (0.018 + 0.019 * flex)
					_fr[i] -= Uh * knee * 0.008 * flex
				if t > 1.97 and t < 3.19:
					# O gastrocnêmio encurta pelo topo. A base do sóleo
					# perde espessura ao mesmo tempo, sem engrossar a tíbia.
					var peak := 2.427 - 0.088 * calf_flex - calf_shift
					var muscle := 1.0 - smoothstep(0.0,0.474 - 0.59 * calf_shift,absf(t-peak))
					var lower := smoothstep(2.41,2.81,t) * (1.0-smoothstep(2.81,3.19,t))
					_bk[i] *= 1.0 + (0.094 * muscle - 0.039 * lower) * calf_flex - 0.057 * muscle
					_cs[i] += kw * (Uh * 0.028 * muscle * calf_flex)
					# O sóleo passa sob os gêmeos e continua até o Aquiles.
					# A tensão sobe com a elevação do calcanhar, sem arredondar
					# a borda anterior, onde a tíbia fica sob a pele.
					var achilles := smoothstep(2.76 - calf_shift,3.03,t) * (1.0 - smoothstep(3.04,3.19,t))
					_bk[i] += Uh * (lower * 0.018 - achilles * 0.014 * calf_flex)
					# O gêmeo sob carga sobe para o joelho. Em pernas mais
					# cheias o sóleo preenche o trecho antes do tendão.
					_bk[i] += Uh*(0.009*lower - 0.022*muscle*(1.0 - 0.71*calf_flex))
					_fr[i] -= Uh*0.012*muscle*(1.0 - 0.47*flex)
					_fr[i] -= Uh * muscle * (0.007 + 0.014 * calf_flex)
				elif t > 0.3 and t < 1.69:
					var upper := smoothstep(0.3,0.73,t) * (1.0 - smoothstep(0.91,1.6,t))
					var posterior := smoothstep(0.37,0.66,t) * (1.0 - smoothstep(0.83,1.51,t))
					# A cabeça longa do bíceps femoral sobe na recuperação.
					# Na extensão, o volume muda para a frente e o tendão
					# patelar fica firme sem arredondar a própria articulação.
					var belly := 1.0 - smoothstep(0.0, 0.46, absf(t - 1.05 + 0.15 * ham_load))
					_bk[i] *= 1.0 + posterior * (0.111 * flex - 0.032 * quad_flex + 0.142 * ham_load)
					_bk[i] += Uh * 0.026 * ham_load * belly
					var vastus := smoothstep(0.67,1.12,t)*(1.0-smoothstep(1.188,1.669,t))
					_fr[i] += Uh*vastus*(0.013 + 0.016*quad_flex)
					_bk[i] += Uh*vastus*(0.016 + 0.011*flex)
					_fr[i] *= 1.0 + upper * (0.011 + 0.123 * quad_flex - 0.044 * flex)
					var distal := 1.0 - smoothstep(0.012, 0.33, absf(t - 1.36 + 0.097 * quad_load))
					var patellar_cord := smoothstep(1.301,1.517,t) * (1.0 - smoothstep(1.517,1.69,t))
					_fr[i] += Uh * (distal * (0.019 * quad_flex + 0.022 * quad_load) - patellar_cord * 0.016 * quad_flex)
					_bk[i] *= 1.0 - distal * (0.013 + 0.009 * knee_weight)
			if not ring:
				_soften_flesh(1.04,3.02,0.69)
				_joint_fold(L_THIGH,(kn-hip).normalized(),-kw,Uh)
				if not near and outfit == "":
					_cross_shadow(j.hip - off, j.nl_kn, j.nl_an, Uh * 0.74 * leg_k)
	_skin_turn = 0.22 if near else 0.78
	_emit(side, dim, 0.32 if near else 0.0, maxf(0.6, Uh * 0.009), 0 if is_ref else 13, -1.0 if is_ref else 5.0)
	if not is_ref and _ol <= 0.0:
		for i in _inks.size():
			var pc: Dictionary = _inks[i]
			if float(pc.sx) != _ink_side(near):
				continue
			if pc.z == "calf":
				_ink_put(i, 2.49, -0.08, 0.41, 0.76, 0.49, 1.0, dim, 5)
			elif pc.z == "thigh":
				_ink_put(i, 1.25, 0.08, 0.26, 0.75, 0.6, 1.0, dim, 5)
	if _ol <= 0.0 and not is_ref:
		_mute = sculpt and outfit == ""
		# Volume da perna em sombra e luz suaves: quadríceps, posterior, rótula, panturrilha e canela.
		var df := _def() * (1.0 if near else 0.6)
		var mc := Color(sk.r * 0.36, sk.g * 0.27, sk.b * 0.3, 0.48 * df)
		var hl := Color(_tone(sk, 1.3), (0.24 + 0.22 * sheen) * (dim if near else 0.5))
		var ra := (0.45 + 0.2 * sheen) * (1.0 if near else 0.45)
		var ta := (kn - hip).normalized() * Uh
		var tx := Vector2(ta.y, -ta.x) * dir
		var sa := (an_d - kn).normalized() * Uh
		var sx := Vector2(sa.y, -sa.x) * dir
		if near and not ring and Uh > 13.0:
			var loaded := 1.0 - smoothstep(0.03, 0.37, (gy - toe.y) / Uh)
			var bend := 1.0 - smoothstep(-0.68, 0.99, ta.normalized().dot(sa.normalized()))
			var drive := clampf(0.22 * effort + 0.21 * loaded + 0.23 * (1.0 - bend) + 0.59 * quad_load, 0.0, 1.0)
			# O vasto lateral e o reto femoral terminam em posições
			# diferentes. O posterior enche na flexão sem cobrir a patela.
			var pull := smoothstep(0.08,0.69,sa.normalized().dot(f))
			var calf_force := minf(1.0, bend*0.33 + loaded*0.18 + 0.42*pull + 0.28*ham_load)
			_muscle_plane(sk,1.147-0.105*drive,0.405,0.552-0.05*drive,0.542,-0.277,df*(0.803 + 1.032*drive))
			_muscle_plane(sk,1.147-0.134*ham_load,-0.477,0.481-0.048*ham_load,0.498,0.228,df*(0.83 + 0.24*bend + 0.83*ham_load))
			_muscle_plane(sk,1.377-0.097*drive,-0.009,0.355,0.462+0.086*drive,0.339,df*(0.829 + 0.854*drive))
			_muscle_plane(sk,2.497 - 0.114*calf_force - calf_shift,-0.409,0.524 - 0.54*calf_shift,0.569,0.214,df*(1.061 + 0.544*calf_force))
			_muscle_plane(sk,2.574,0.302,0.529,0.447,-0.243,df*0.91)
			_glow(_at(1.81,-0.52),sa*0.158,sx*0.088,Color(sk.darkened(0.68),0.15+0.27*bend))
			# O tendão recua com a tensão e a patela inclina junto
			# com a bissetriz do joelho, entre o fêmur e a tíbia.
			var middle := (sa.normalized() + ta.normalized()).normalized()
			var patella := _at(1.813-0.026*drive,0.527)
			var cross := middle.orthogonal() * dir
			_glow(patella,middle*Uh*0.194,cross*Uh*0.137,Color(sk.lightened(0.32),0.219+0.107*loaded))
			var socket := _at(1.929,0.238)
			_glow(socket,middle*Uh*0.134,cross*Uh*0.096,Color(sk.darkened(0.594),0.139 + 0.166*bend))
			_soft(PackedVector2Array([_at(1.482,0.437),_at(1.672,0.142),_at(1.805,0.053),socket]),
				Color(mc,0.164 + 0.187*drive),Uh*0.116,_at(1.753,-0.517))
			# Vasto lateral e cabeça do perônio. As inserções ficam
			# menos visíveis quando o tecido se dobra contra a coxa.
			if Uh > 23.0:
				_muscle_plane(sk,2.773-0.052*calf_force,-0.164,0.357,0.328,0.18,df*(0.55+0.44*calf_force))
				# A luz da coxa afina ao chegar ao tendão. O gêmeo se
				# encurta sobre o tendão de Aquiles com o pé em ponta.
				var muted := _mute
				_mute = muted and _skin_detail < SkinQuality.BALANCED
				var relief := minf(1.24,0.23 + 0.91 * df) * (0.71 if muted else 1.0)
				_muscle_relief(_at(0.795,0.441),_at(1.472 - 0.062 * drive,0.07),Uh*0.161,sk,relief*(0.63+0.19*drive))
				_muscle_relief(_at(0.893,-0.608),_at(1.636,-0.345),Uh*0.142,sk,relief*(0.74+0.28*bend))
				_muscle_relief(_at(2.107,-0.155),_at(2.809 - 0.107*calf_force - calf_shift,-0.398),Uh*0.119,sk,relief*(0.558+0.227*calf_force))
				_muscle_relief(_at(2.221,0.547),_at(3.131,0.259),Uh*0.071,sk,relief*0.61)
				var under := _at(1.535-0.082*drive,-0.128)
				var path := PackedVector2Array([_at(0.923,-0.127),_at(1.277-0.071*drive,-0.201),under,_at(1.646,0.126)])
				_soft(path,Color(mc,df*(0.197 + 0.117*drive)),Uh*0.119,_at(1.472,-0.745))
				_glow(_at(2.029,-0.318),sa*0.115,sx*0.087,Color(sk.lightened(0.28),0.23*df),8)
				_mute = muted
		_soft(PackedVector2Array([_at(1.778,0.839), _at(1.964,0.433), _at(1.926,-0.072)]), Color(mc, mc.a * 0.76), Uh * 0.092, _at(2.4, 0.3))
		_soft(PackedVector2Array([_at(2.12, -0.1), _at(2.6, -0.22), _at(3.05, -0.05)]), Color(mc, mc.a * 0.38), Uh * 0.11, _at(2.6, 1.0))
		_glow(_at(0.85, 0.4), ta * 0.42, tx * 0.14, hl)
		_glow(_at(1.84, 0.5), ta * 0.12, tx * 0.1, Color(hl, hl.a * 0.9), 8)
		_glow(_at(2.45 - calf_shift, -0.5), sa * 0.3, sx * 0.11, Color(hl, hl.a * 0.7))
		_glow(_at(2.633,0.558),sa * 0.437 - sx*0.041,sx * 0.047,Color(hl,hl.a*0.482),8)
		_glow(_at(1.0, -0.6), ta * 0.42, tx * 0.13, Color(mc, mc.a * 0.5))
		# Contorno da patela e depressão lateral sob o tendão.
		_soft(PackedVector2Array([_at(1.63, 0.28), _at(1.82, 0.09), _at(1.94, 0.27)]), Color(mc, mc.a * 0.51), Uh * 0.085, _at(1.8, -1.0))
		_glow(_at(2.18, 0.53), sa * 0.25, sx * 0.06, Color(hl, hl.a * 0.38), 8)
		if not ring:
			_wet_skin(5.0, Uh, dim)
			if near:
				_skin_glint(1.194-0.067*quad_load,0.127,0.312,0.457,Uh,0.97)
				_skin_glint(1.828,0.305,0.119,0.407,Uh,0.72)
				_skin_glint(2.445 - calf_shift,-0.282,0.271,0.461,Uh,0.743)
				_runoff(1.18, 0.08, 0.83, Uh, 0.013, 0.67)
				_runoff(1.49, -0.32, 0.20, Uh, 0.01, 0.51)
				_runoff(2.22, 0.24, 0.71, Uh, 0.011, 0.41)
		# Joelho avermelhado e a luz de recorte.
		_glow(_at(1.86, 0.55), ta * 0.14, tx * 0.13, Color(0.85, 0.32, 0.26, 0.14 * dim), 8)
		_rim(0.95, 1.72, ra, Uh * 0.11)
		_rim(2.0, 3.45, ra, Uh * 0.1)
		_mute = false
	if _ol <= 0.0 and is_ref:
		# Calça social: o vinco da frente pegando luz, as dobras atrás do joelho (mais fundas com
		# ele dobrado), a sombra do pano atrás da coxa e a barra caindo por cima do sapato.
		var bend := clampf(1.0 - hip.distance_to(an) / ((thigh_length + shin_length) * Uh), 0.0, 1.0)
		var crease := Color(_tone(col.lightened(0.29), dim), 0.41 if near else 0.19)
		if Uh > 18.0:
			_fabric_grain(0.0, 3.7, 0.34 * dim)
		_soft(PackedVector2Array([_at(0.19, 0.6), _at(0.78, 0.44), _at(1.57, 0.54)]), crease, Uh * 0.095, _at(0.9, -0.7))
		_soft(PackedVector2Array([_at(1.96, 0.39), _at(2.56, 0.58), _at(3.36, 0.38)]), crease, Uh * 0.085, _at(2.45, -0.7))
		if near:
			_pl(PackedVector2Array([_at(0.04, -0.52), _at(0.88, -0.57), _at(1.56, -0.45)]), Color(col.lightened(0.2), 0.36), maxf(0.7, Uh * 0.015))
			var flap := _at(0.41, -0.31)
			_ln(_at(0.02, 0.47), flap, Color(col.darkened(0.74), 0.82), maxf(0.83, Uh * 0.045))
			for i in 2:
				var h := 3.32 + i * 0.16
				_soft(PackedVector2Array([_at(h, -0.87), _at(h + 0.061, -0.15), _at(h - 0.037, 0.92)]), Color(crease, 0.26), Uh * 0.074, _at(3.63, 0.0))
		var fold := Color(col.darkened(0.5), (0.22 + 0.5 * bend) * (1.0 if near else 0.7))
		_soft(PackedVector2Array([_at(1.5, -0.85), _at(1.74, -0.35), _at(1.98, -0.8)]), fold, Uh * 0.07, _at(1.74, 0.6))
		_soft(PackedVector2Array([_at(1.62, 0.9), _at(1.8, 0.62), _at(1.95, 0.88)]), Color(fold, fold.a * 0.55), Uh * 0.05, _at(1.8, -0.4))
		_soft(PackedVector2Array([_at(0.3, -0.75), _at(0.9, -0.7), _at(1.3, -0.72)]), Color(col.darkened(0.4), 0.28 * dim), Uh * 0.1, _at(0.8, 0.5))
		_ln(_at(3.64, -1.0), _at(3.64, 1.0), Color(col.darkened(0.4), 0.85), maxf(1.0, Uh * 0.04))
	if _ol <= 0.0 and not is_ref and _damage_alpha > 0.0 and side.begins_with(lead()):
		var visibility := 1.0 if near else 0.74
		if calf_dmg > 0.018:
			_skin_contusion(CALF, minf(1.0, calf_dmg * 1.63), 2.49, -0.123, Uh, visibility)
		if thigh_dmg > 0.033:
			_skin_contusion(THIGH, thigh_dmg, 1.19, 0.103, Uh, visibility)
		_draw_welts(BodyWear.THIGH, 0.0, Uh, visibility)
		_draw_welts(BodyWear.CALF, 0.0, Uh, visibility)
		if not pressure_2d.is_empty():
			_pressure_mark(THIGH, visibility)
			_pressure_mark(CALF, visibility)
	if _ol <= 0.0 and ring:
		# Sola e a faixa do tênis na cor do evento.
		_ln(org + f * (-0.12 * fk) + upv * (0.02 * fk), org + f * (0.78 * fk) + upv * (0.02 * fk), _tone(trim, dim * 0.9), maxf(1.0, Uh * 0.04))
		_ln(org + f * (0.05 * fk) + upv * (0.2 * fk), org + f * (0.4 * fk) + upv * (0.12 * fk), _tone(shorts, dim), maxf(1.0, Uh * 0.05))
	if boxing:
		_boxing_boot(bone, kw * fk, dim)
	elif _ol <= 0.0 and not shoe:
		_foot_detail(_parts[side + "p"], bone, kw, fk, sk, dim, near, pivot, ball_load, gy)


## O cano fica preso à tíbia, a sapatilha ao arco do pé. A lingueta
## cobre a articulação entre os dois durante a impulsão.
func _boxing_boot(bone: Vector2, y: Vector2, dim: float) -> void:
	var x := Vector2(-y.y, y.x) * dir
	var u := y.length()
	y *= 0.87
	var leather := _tone(boxing_boot, dim)
	if _ol > 0.0:
		_cquad(PackedVector2Array([bone - x * 0.19, bone + y * 0.86 - x * 0.30,
			bone + y * 0.86 + x * 0.23, bone + x * 0.21]), leather)
		return
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	for row: Vector3 in [Vector3(-0.11, -0.174, 0.285), Vector3(0.0, -0.19, 0.233),
			Vector3(0.23, -0.20, 0.19), Vector3(0.62, -0.23, 0.205), Vector3(0.86, -0.257, 0.217)]:
		for j in 6:
			var t := float(j) / 5.0
			pts.append(bone + y * (row.x - 0.027 * sin(t * PI)) + x * lerpf(row.y, row.z, t))
			var light: float = [0.39, 0.68, 0.853, 1.11, 0.85, 0.57][j]
			colors.append(_tone(leather, light).lerp(Color.WHITE, 0.12 if j == 3 else 0.0))
	_hand_grid(pts, colors, 6)
	var thread := _tone(Color("#EDEEEB") if boxing_boot.get_luminance() < 0.4 else Color("#4D505A"), dim)
	var hem := bone + y * 0.84
	_ln(hem - x * 0.257, hem + x * 0.217, _tone(glove, dim), u * 0.07)
	_ln(hem - x * 0.257 + y * 0.05, hem + x * 0.217 + y * 0.05, thread, u * 0.018)
	for j in 2:
		var side := bone + y * (0.26 + j * 0.13)
		_ln(side - x * 0.21, side + x * 0.06 - y * 0.17, thread, u * 0.034)
	for j in 6:
		var lace := bone + y * (0.067 + j * 0.109)
		_ln(lace + x * 0.1, lace + x * 0.197 + y * 0.057, thread, maxf(0.69, u * 0.02))


## Corta a tira da perna um pouco abaixo do osso do tornozelo (a parte de baixo já é o pé) e vai
## apagando a pele nos últimos centímetros, já por cima do pé, para a canela entrar nele sem emenda.
func _cut_shin(kn: Vector2, an_d: Vector2, bone: Vector2, fk: float) -> void:
	var full := kn.distance_to(an_d)
	if full < 0.001 or _tt.size() < 3:
		return
	var per := L_SHIN / full
	var t_bone := L_THIGH + clampf(kn.distance_to(bone), 0.0, full) * per
	var t_end := minf(L_THIGH + L_SHIN, t_bone + 0.114 * fk * per)
	var t_top := t_bone - 0.163 * fk * per
	# Fileiras novas no começo e no fim do esmaecido (as da tabela são espaçadas demais ali).
	var cs := PackedVector2Array()
	var ns := PackedVector2Array()
	var fr := PackedFloat32Array()
	var bk := PackedFloat32Array()
	var cl := PackedColorArray()
	var tt := PackedFloat32Array()
	var n := _tt.size()
	var marks := [t_top, lerpf(t_top, t_end, 0.26), lerpf(t_top, t_end, 0.5), lerpf(t_top, t_end, 0.74), t_end]
	var mi := 0
	for i in n:
		while mi < marks.size() and float(marks[mi]) <= _tt[i] and i > 0:
			var tm := float(marks[mi])
			var k := clampf((tm - _tt[i - 1]) / maxf(0.0001, _tt[i] - _tt[i - 1]), 0.0, 1.0)
			cs.append(_cs[i - 1].lerp(_cs[i], k))
			ns.append(_ns[i - 1].lerp(_ns[i], k).normalized())
			fr.append(lerpf(_fr[i - 1], _fr[i], k))
			bk.append(lerpf(_bk[i - 1], _bk[i], k))
			cl.append(_cl[i])
			tt.append(tm)
			mi += 1
		if _tt[i] >= t_end:
			break
		cs.append(_cs[i])
		ns.append(_ns[i])
		fr.append(_fr[i])
		bk.append(_bk[i])
		cl.append(_cl[i])
		tt.append(_tt[i])
	if tt.size() < 3:
		return
	for i in tt.size():
		if tt[i] > t_top:
			var fade := smoothstep(t_top, t_end, tt[i])
			fr[i] *= 1.0 - 0.61 * fade * fade * fade
			bk[i] *= 1.0 - 0.52 * fade * fade * fade
			cl[i] = Color(cl[i], 1.0 - fade)
	_cs = cs
	_ns = ns
	_fr = fr
	_bk = bk
	_cl = cl
	_tt = tt


## Perfil descalço, da tuberosidade do calcâneo ao hálux. Cada seção
## guarda as alturas da planta e do dorso. As fileiras se aproximam
## nas pontas para arredondar o calcanhar e a polpa do primeiro dedo.
const SOLE_X := [-0.192, -0.188, -0.176, -0.159, -0.14, -0.121, -0.1, -0.07, -0.035,
	0.0, 0.04, 0.08, 0.12, 0.16, 0.20, 0.24, 0.28, 0.32, 0.36, 0.40, 0.44,
	0.48, 0.52, 0.56, 0.60, 0.635, 0.669, 0.70, 0.737, 0.772, 0.8, 0.821, 0.832, 0.836]
const PLANTAR := [
	Vector2(0.102,0.118), Vector2(0.072,0.148), Vector2(0.045,0.174), Vector2(0.025,0.202),
	Vector2(0.013,0.234), Vector2(0.006,0.269), Vector2(0.003,0.297), Vector2(0.002,0.313),
	Vector2(0.004,0.321), Vector2(0.009,0.32), Vector2(0.018,0.316), Vector2(0.029,0.31),
	Vector2(0.041,0.298), Vector2(0.052,0.278), Vector2(0.06,0.259), Vector2(0.063,0.247),
	Vector2(0.058,0.234), Vector2(0.046,0.221), Vector2(0.031,0.207), Vector2(0.018,0.194),
	Vector2(0.009,0.187), Vector2(0.003,0.183), Vector2(0.002,0.18), Vector2(0.006,0.172),
	Vector2(0.016,0.166), Vector2(0.021,0.157), Vector2(0.024,0.142), Vector2(0.017,0.138),
	Vector2(0.008,0.142), Vector2(0.005,0.135), Vector2(0.011,0.117), Vector2(0.024,0.101),
	Vector2(0.04,0.082), Vector2(0.053,0.064)
]


## Calcâneo e metatarsos têm comprimentos próprios. A distância
## até a guia dos dedos nunca escala o calcanhar. A planta descreve
## uma curva até a bola do pé, o dorso dobra num raio mais amplo.
func _bare_foot(org: Vector2, ankle: Vector2, forward: Vector2, shin: Vector2, unit: float, sk: Color, near: bool, gy: float, contact: float, pivot: float, load_k: float) -> void:
	var heel := (1.0 - smoothstep(0.008, 0.15, (gy - ankle.y) / unit)) * smoothstep(0.25, 0.76, forward.x * dir)
	var rear := forward * unit
	var distal := forward.lerp(Vector2(dir, 0.0), contact).normalized() * unit
	var back_up := Vector2(forward.y, -forward.x) * dir
	var front_up := Vector2(distal.y, -distal.x).normalized() * dir
	var dorsiflex := smoothstep(0.0, 0.38, (gy - ankle.y) / unit) * contact
	var flush := AthleteAnatomy.perfusion(sk, 0.92)
	var arch_h := _contour.instep if _contour != null else 1.0
	var collapse := heel * (0.32 + 0.43 * load_k)
	var tendon := clampf(shin.dot(forward), -0.7, 0.7)
	var drift := (gy - org.y) - rear.y * 0.54
	# O hálux recolhe no balanço. Quando o pé aponta para um chute
	# frontal a ponta sobe, expondo a bola sem mudar o alvo do golpe.
	var clearance := (gy - org.y - rear.y * 0.74) / unit
	var airborne := (1.0 - contact) * smoothstep(0.042, 0.215, clearance)
	var braced := smoothstep(0.18, 0.81, shin.dot(forward) + 0.3) * effort
	var toe_pitch := airborne * (0.405*braced - 0.19)
	var toe_axis := distal.rotated(-dir*toe_pitch)
	var toe_up := front_up.rotated(-dir*toe_pitch)
	# Na extensão completa o calcâneo fica atrás da tíbia. Projetá-lo
	# em continuidade com o Aquiles evita uma saliência sob a canela.
	var pointed := smoothstep(0.58, 0.96, -shin.dot(forward))
	var kneel := smoothstep(0.46, 0.82, -forward.x * dir) * (1.0 - smoothstep(0.55, 0.77, (gy - ankle.y) / unit))
	for i in PLANTAR.size():
		var x := float(SOLE_X[i])
		var profile: Vector2 = PLANTAR[i]
		var s := x - 0.54
		var q := clampf((s + 0.104) / 0.208, 0.0, 1.0)
		var hinge := s if s >= 0.104 else 0.104 * q * q
		var axis := org + rear * x + (distal - rear) * hinge
		axis.y += drift * contact * smoothstep(0.0, 0.54, x)
		axis.x -= pivot * dir * unit * (0.118 * x + 0.13 * hinge)
		# A falange distal rola sobre a cabeça do metatarso. Ao
		# receber peso, a polpa avança e ganha área contra a lona.
		var roll := smoothstep(0.556, 0.718, x)
		axis += (toe_axis - distal) * maxf(x - 0.603, 0.0)
		axis += distal * (0.021 * load_k * roll - 0.015 * pivot * roll)
		var heel_pad := 1.0 - smoothstep(-0.125, 0.058, x)
		var ball_pad := smoothstep(0.32, 0.51, x) * (1.0 - smoothstep(0.56, 0.63, x))
		var tip := smoothstep(0.58, 0.73, x)
		var arch := _arch_k(x)
		var roof := profile.y + arch * (0.013 * dorsiflex - 0.014 * collapse + 0.156 * (arch_h - 1.0))
		roof += dorsiflex * smoothstep(0.17, 0.38, x) * (1.0 - smoothstep(0.41, 0.65, x)) * 0.036
		roof -= 0.012 * ball_pad * load_k + profile.y * tip * load_k * 0.103
		# A dobra junto à primeira articulação sobressai na meia-ponta.
		var ridge := smoothstep(0.603,0.689,x) * (1.0 - smoothstep(0.692,0.765,x))
		roof += ridge * (0.014 * dorsiflex + 0.011 * airborne)
		roof -= 0.011 * dorsiflex * smoothstep(0.462,0.548,x) * (1.0 - smoothstep(0.562,0.666,x))
		var neck := 1.0 - smoothstep(0.013, 0.148, absf(x + 0.02))
		roof += neck * 0.041 * (1.0 - kneel)
		var sole := profile.x + arch * ((0.0 if near else 0.029) + 0.012 * dorsiflex - 0.026 * collapse + 0.091 * (arch_h - 1.0))
		sole = maxf(0.0, sole - heel_pad * 0.012 * collapse - (ball_pad + tip) * 0.01 * load_k)
		var axis_up := back_up.lerp(front_up, smoothstep(0.214, 0.702, x)).normalized()
		axis_up = axis_up.lerp(toe_up, roll).normalized()
		var pad := axis + axis_up * (unit * sole)
		var top := axis + axis_up * (unit * roof)
		# A inserção do Aquiles segue a inclinação da tíbia.
		top += rear * (tendon * maxf(0.0, roof - 0.203) * 0.79)
		if pointed > 0.0:
			var extension := (1.0 - smoothstep(-0.102, 0.283, x)) * pointed
			pad += back_up * unit * minf(0.054 * extension, (roof-sole) * 0.24)
			top -= back_up * unit * minf(0.028 * extension, (roof-sole) * 0.15)
		pad.y = lerpf(pad.y, gy - unit * sole, contact * smoothstep(0.46, 0.555, x))
		if kneel > 0.0:
			# De joelhos o dorso, não a sola, repousa no tablado.
			var relief := (0.002 + 0.055 * smoothstep(0.73, 0.84, x)) * unit
			var sink := (gy - relief - top.y) * smoothstep(0.026, 0.552, x) * kneel
			pad.y += sink
			top.y += sink
		var dy := maxf(0.0, maxf(pad.y, top.y) - gy)
		pad.y -= dy
		top.y -= dy
		var span := pad - top
		var radius := span.length() * 0.5
		_row((pad + top) * 0.5, span.normalized(), radius, radius, sk.lerp(flush, 0.56 * tip + load_k * ball_pad + 0.43 * heel_pad), FOOT_T)


## As sombras, unhas e pregas são avaliadas no mesmo perfil deformado.
## h vai da planta (0) ao dorso (1) da seção.
static func _foot_surface(data: Array, x: float, h: float) -> Vector2:
	var centers: PackedVector2Array = data[0]
	var normals: PackedVector2Array = data[1]
	var radius: PackedFloat32Array = data[2]
	var i := clampi(SOLE_X.bsearch(x) - 1, 0, centers.size() - 2)
	var k := clampf(inverse_lerp(float(SOLE_X[i]), float(SOLE_X[i+1]), x), 0.0, 1.0)
	var sign_h := 1.0 - 2.0 * h
	var a := centers[i] + normals[i] * (sign_h * radius[i])
	var b := centers[i+1] + normals[i+1] * (sign_h * radius[i+1])
	return a.lerp(b, k)


## Quanto o arco de dentro levanta a sola em `fx` (0 no calcanhar e na bola do pé, 1 no meio).
static func _arch_k(fx: float) -> float:
	var t := clampf((fx + 0.02) / 0.5, 0.0, 1.0)
	return pow(sin(PI * t), 1.4)


## Falanges, de proximal a distal: avanço, base da polpa, dorso.
## A superfície de cada dedo acompanha as seções da planta, mesmo
## quando o antepé dobra ou fica encurtado em direção à câmera.
const TOE_BED := [
	Vector3(0.0, 0.18, 0.63), Vector3(0.24, 0.09, 0.91),
	Vector3(0.42, 0.133, 0.99), Vector3(0.55, 0.105, 0.92),
	Vector3(0.72, 0.044, 0.87), Vector3(0.87, 0.09, 0.804),
	Vector3(0.955, 0.196, 0.68), Vector3(1.0, 0.39, 0.49)
]


func _foot_digits(data: Array, unit: float, skin_tone: Color, dim: float, near: bool, pivot: float, weight: float) -> void:
	var count := 5 if near else 4
	var high := Color(skin_tone.lightened(0.35), 0.31 * dim)
	var shadow := Color(skin_tone.darkened(0.83), 0.63 * dim)
	var nail := _tone(skin_tone.lerp(Color("#F0C4AC"), 0.46), dim)
	var arc := _contour.toe_arc if _contour != null else 0.5
	var flush := AthleteAnatomy.perfusion(skin_tone, 0.5 + 0.37 * weight)
	var pigment := _tone(flush, dim)
	# O primeiro dedo permanece como apoio. Vistos do lado externo
	# os menores se abrem sob carga e recuam em cascata no balanço.
	var ends := [0.83, 0.739 + 0.041 * arc, 0.698 + 0.012 * arc, 0.66, 0.617]
	var fan := (0.008*pivot - 0.007*weight) if near else -0.012
	var loaded := weight * (1.0 - pivot*0.36)
	for i in count:
		var index := i if near else 3 - i
		var end := float(ends[index]) + index * fan
		var length := 0.214 if index == 0 else 0.176 - index * 0.011
		var root := end - length
		var height := 0.995 if index == 0 else 0.99 - (0.087 + 0.024*loaded - 0.021*pivot)*index
		var upper := _foot_surface(data, end - 0.266 * length, height * 0.921)
		var cap := _foot_surface(data, end, 0.416 * height)
		var lower := _foot_surface(data, end - 0.14 * length, 0.12 * height)
		var normal := (upper - _foot_surface(data, end - 0.29 * length, 0.0)).normalized()
		var along := normal.orthogonal() * -dir
		var joint := _foot_surface(data, root + 0.402 * length, height)
		var turn := joint.lerp(upper,0.6) + normal*unit*0.006
		var separation := (0.41 - 0.071*loaded + 0.073*pivot) * dim
		_soft(PackedVector2Array([joint, turn, upper, cap, lower]), Color(shadow, separation), maxf(0.88, unit * 0.022), cap + along)
		if unit < 23.0:
			continue
		var bulb := _foot_surface(data, end - 0.298 * length, 0.46 * height)
		var width := 0.368 * length * unit
		# Entre as cabeças das falanges ainda há oclusão visível na
		# câmera aberta. A borda inferior desaparece no apoio.
		if index > 0 or not near:
			var cleft := _foot_surface(data, end - length * 0.036 if near else root + length * 0.302, 0.283 * height)
			_glow(cleft, along * maxf(0.73, width * 0.29), normal * width * 0.72, Color(shadow, 0.42), 8)
		if unit > 47.0:
			var points := PackedVector2Array()
			var colors := PackedColorArray()
			for q: Vector3 in TOE_BED:
				var tint := smoothstep(0.0, 0.47, q.x) * (1.0 - smoothstep(0.83, 1.06, q.x))
				var x := root + q.x * length
				points.append(_foot_surface(data, x, q.y * height))
				points.append(_foot_surface(data, x, minf(1.0, q.z * height)))
				colors.append(Color(pigment.darkened(0.44 - 0.11 * q.x), tint * 0.74))
				colors.append(Color(pigment.lightened(0.091), tint * 0.79))
			_push(points, colors, _flat_uv(points.size()))
		_glow(bulb, along * width, normal * width * 0.736, Color(pigment, 0.76))
		_glow(joint - normal * width * 0.37, along * width * 0.61, normal * width * 0.41, high)
		if unit < 26.0 or (index > 2 and unit < 42.0):
			continue
		var fold := _foot_surface(data, root + 0.483 * length, height * 0.686)
		_soft(PackedVector2Array([joint, fold, fold - normal * width * 0.38 + along * width * 0.17]), Color(shadow, 0.24 * dim), width * 0.39, cap)
		# Placa em perspectiva. O hálux visto pelo lado externo aparece
		# atrás do segundo dedo, expondo pouco mais que a borda livre.
		var scale_n := (0.81 if index == 0 else 0.72 - 0.044*index) if near else 0.944
		var size_x := width * 0.467 * scale_n
		var size_y := maxf(0.42, width * (0.158 + 0.095 * pivot) * scale_n)
		var axis := (along - normal * (0.099 + 0.084 * index + 0.035*pivot)).normalized()
		var center := upper - normal * size_y * 1.43
		_glow(center, axis * size_x * 1.42, normal * size_y * 1.78, Color(shadow, 0.39), 10)
		if size_x > 2.1:
			var plate := Transform2D(axis*size_x,normal*size_y,center)
			var nail_strip := PackedVector2Array([Vector2(-1,-0.25),Vector2(-1,0.32),Vector2(-0.55,-0.79),Vector2(-0.55,0.86),Vector2(0.63,-0.71),Vector2(0.63,0.86),Vector2(1,-0.27),Vector2(1,0.44)])
			_push_flat(plate*nail_strip,Color(nail,0.692-0.068*index))
			_pl(plate*PackedVector2Array([Vector2(0.71,-0.52),Vector2(0.91,0.0),Vector2(0.79,0.56)]),Color(nail.lightened(0.49),0.56-0.066*index),maxf(0.42,size_x*0.115))
			if index == 0:
				_glow(bulb-normal*width*0.23,along*width*0.87,normal*width*0.36,Color(flush.lightened(0.21),0.35*dim))
		_glow(center+normal*size_y*0.32,axis*size_x*0.84,normal*size_y*0.77,Color(high,0.69),8)


func _foot_detail(data: Array, bone: Vector2, shin: Vector2, unit: float, sk: Color, dim: float, near: bool, pivot: float, weight: float, gy: float) -> void:
	var shadow := Color(sk.r * 0.33, sk.g * 0.24, sk.b * 0.31, 0.48 * dim)
	var high := Color(sk.lightened(0.26), 0.27 * dim)
	var heel := _foot_surface(data, -0.098, 0.0)
	var ball := _foot_surface(data, 0.516, 0.0)
	var toe := _foot_surface(data, 0.739, 0.0)
	var tangent := (ball - heel).normalized()
	var normal := Vector2(tangent.y, -tangent.x) * dir
	var arch := _foot_surface(data, 0.211, 0.035)
	var curve := PackedVector2Array([_foot_surface(data, -0.165, 0.23), _foot_surface(data, -0.125, 0.06), arch, _foot_surface(data, 0.484, 0.07), _foot_surface(data, 0.56, 0.12)])
	_soft(curve, shadow, unit * 0.046, arch + normal)
	# Oclusão só nos pontos de apoio reais. A mancha do calcâneo
	# desaparece na meia-ponta e a dos dedos se abre com o peso.
	for p: Vector2 in [heel, ball, toe]:
		var contact := 1.0 - smoothstep(0.009, 0.067, (gy - p.y) / unit)
		if contact > 0.0:
			var spread := (0.133 if p == toe else 0.168) + 0.044 * weight
			var patch := Vector2(p.x, gy + 0.003 * unit)
			_glow(patch, Vector2.RIGHT * unit * spread, Vector2.DOWN * unit * 0.017, Color(0.064,0.026,0.022,contact*0.73))
			_glow(patch, Vector2.RIGHT * unit * spread * 1.48, Vector2.DOWN * unit * 0.037, Color(0.089,0.037,0.045,contact*0.25))
	var heel_center := _foot_surface(data, -0.107, 0.41)
	var center := _foot_surface(data, 0.125, 0.56)
	var head := _foot_surface(data, 0.455, 0.5)
	var warm := Color(_tone(sk.lerp(Color("#E7A47E"), 0.46), dim), 0.46)
	_glow(heel_center, tangent * unit * 0.106, normal * unit * 0.091, high)
	_glow(heel.lerp(heel_center, 0.28), tangent * unit * 0.104, normal * unit * 0.043, warm)
	_glow(head.lerp(ball, 0.38), tangent * unit * 0.102, normal * unit * 0.041, warm)
	_soft(PackedVector2Array([_foot_surface(data, -0.13, 0.24), center - normal * 0.14 * unit, head.lerp(ball, 0.44)]), Color(shadow, 0.28 * dim), unit * 0.09, arch)
	# Maléolo lateral mais baixo e posterior. O tendão de Aquiles
	# desce da canela real até a face posterior do calcâneo móvel.
	var mb := bone + tangent * ((-0.026 if near else 0.021) * unit) + normal * ((-0.019 if near else 0.028) * unit)
	var back := Vector2(shin.y, -shin.x) * dir
	var stretched := smoothstep(0.57, 0.96, -shin.dot(tangent))
	var achilles := PackedVector2Array([bone + (shin * 0.29 + back * 0.089) * unit, bone + (shin * 0.12 + back * 0.095) * unit, mb - tangent * unit * 0.095, _foot_surface(data, -0.141, 0.61)])
	_soft(achilles, Color(shadow, 0.41 * dim * (1.0 - stretched)), unit * 0.042, mb)
	# O relevo do maléolo é contínuo com a tíbia e projeta uma sombra
	# oblíqua na depressão à frente do calcanhar.
	var bridge := mb + shin * (unit * 0.025)
	# A dobra do retináculo fecha o vão entre o osso e os tendões
	# sem superpor um disco no tornozelo.
	var tendon_base := _foot_surface(data, 0.16, 0.82)
	var hollow := mb + tangent * unit * 0.074 - normal * unit * 0.034
	_soft(PackedVector2Array([mb + shin * unit * 0.171 + tangent * unit * 0.07, hollow, tendon_base]), Color(shadow, 0.26 * dim * (1.0 - stretched)), unit * 0.065, mb)
	_glow(mb + shin * unit * 0.024, tangent * unit * 0.085, shin * unit * 0.148, Color(_tone(sk,0.95 * dim),0.71))
	_glow(bridge, tangent * unit * 0.136, shin * unit * 0.219, Color(_tone(sk, 0.91 * dim), 0.43))
	# O tendão central liga a canela ao peito do pé durante o rolamento.
	var extensor := PackedVector2Array([bone + shin*unit*0.41 - back*unit*0.046, mb - back*unit*0.068 + shin*unit*0.104, tendon_base, _foot_surface(data,0.366,0.768)])
	_soft(extensor, Color(high,0.22*dim),unit*0.084,mb)
	_glow(mb+shin*unit*0.011,tangent*unit*0.073,shin*unit*0.088,Color(sk.lightened(0.27),0.27*dim))
	if unit > 26.0:
		var edge := mb - normal*unit*0.046
		_glow(edge, tangent*unit*0.096, normal*unit*0.044, Color(shadow,0.23*dim))
		_glow(mb-tangent*unit*0.053, shin*unit*0.086, tangent*unit*0.046, Color(shadow,0.21*dim))
		_glow(mb + shin*unit*0.032, tangent*unit*0.045, shin*unit*0.061, Color(high,0.46*dim))
	_glow(mb + shin * unit * 0.052, tangent * unit * 0.056, shin * unit * 0.105, Color(high, 0.46 * dim))
	_glow(mb - shin * unit * 0.011, tangent * unit * 0.064, normal * unit * 0.039, Color(high, 0.24 * dim))
	_glow(mb + tangent * unit * 0.108, tangent * unit * 0.052, normal * unit * 0.075, Color(shadow, 0.20 * dim))
	var talus := mb + tangent * unit * 0.075 + shin * unit * 0.052
	_glow(talus, tangent * unit * 0.129, normal * unit * 0.117, Color(_tone(sk,0.939*dim),0.73))
	var lower := mb - tangent * unit * 0.046 - normal * unit * 0.044
	_glow(lower, tangent * unit * 0.096, normal * unit * 0.052, Color(shadow, 0.268 * dim))
	_glow(bridge - tangent * unit * 0.071, shin * unit * 0.131, tangent * unit * 0.043, Color(shadow, 0.179 * dim))
	# Os extensores terminam nos metatarsos, sem prolongar o brilho
	# para fora da silhueta quando o tornozelo vira para o observador.
	if unit > 16.0:
		var tension := clampf(0.33 + weight * 0.52 + pivot * 0.23, 0.0, 1.0)
		for i in (3 if near and unit > 32.0 else 1):
			var a := _foot_surface(data, 0.052 + 0.039 * i, 0.876 - 0.092 * i)
			var b := _foot_surface(data, 0.321 + 0.031 * i, 0.829 - 0.143 * i - 0.019 * i * i)
			var c := _foot_surface(data, 0.594 - 0.053 * i, 0.81 - 0.182 * i)
			var path := PackedVector2Array([a, b, c])
			var offset := (_foot_surface(data, 0.332, 0.90) - _foot_surface(data, 0.332, 0.04)).normalized() * unit * 0.012
			_soft(path, Color(shadow, (0.069 + 0.099 * tension) * dim), unit * 0.029, arch)
			_soft(PackedVector2Array([a, b + offset, c]), Color(high, (0.059 + 0.065 * tension) * dim), unit * 0.022, b + normal)
		var fold := _foot_surface(data, 0.174, 0.711)
		_soft(PackedVector2Array([_foot_surface(data, 0.176, 0.918), fold, center]), Color(shadow, 0.218 * dim), unit * 0.034, mb)
		# O dorso se fecha em duas pregas ao elevar o calcanhar.
		var flex := smoothstep(0.21,0.79,tangent.y)*weight
		if flex > 0.02:
			for i in 2:
				var v := 0.557 + 0.039*i
				var crease := PackedVector2Array([_foot_surface(data,v,0.96),_foot_surface(data,v+0.01,0.71),_foot_surface(data,v-0.017,0.37)])
				_soft(crease,Color(shadow,0.49*flex),unit*0.026,head)
		# A base do quinto metatarso sobressai na borda lateral.
		if near:
			var styloid := _foot_surface(data,0.33,0.391)
			_glow(styloid,tangent*unit*0.122,normal*unit*0.061,Color(high,0.32*dim))
			_glow(styloid-normal*unit*0.037,tangent*unit*0.089,normal*unit*0.033,Color(shadow,0.29*dim))
		_glow(head, tangent * unit * 0.069, normal * unit * 0.056, Color(high, 0.22 * dim))
	_foot_digits(data, unit, sk, dim, near, pivot, weight)


## Escudo bordado. No plano aberto sobra a silhueta do escudo.
## O pulso e a coroa são símbolos próprios dos kits de competição.
func _print_mark(center: Vector2, x: Vector2, y: Vector2, scale_px: float) -> void:
	var accent := Wardrobe.badge_ink(shorts, kit_title)
	if scale_px < 21.0:
		_ov(center, x * scale_px * 0.089, y * scale_px * 0.103, 6, accent)
		return
	var body := shorts.darkened(0.71) if accent.get_luminance() > 0.36 else Color("#F4EDD9")
	var u := x * (scale_px * 0.099)
	var v := y * (scale_px * 0.111)
	var outer := Transform2D(u, v, center)
	var shape := outer * Wardrobe.BADGE
	# Percorre as laterais em pares para montar a tira de triângulos.
	var frame := PackedVector2Array([shape[0], shape[1], shape[6], shape[2], shape[5], shape[3], shape[4], shape[4]])
	_push_flat(frame, accent)
	for j in frame.size():
		frame[j] = center.lerp(frame[j], 0.818)
	_push_flat(frame, body)
	if scale_px > 37.0:
		var motif := Wardrobe.CROWN if kit_title else Wardrobe.PULSE
		_pl(outer * motif, accent, maxf(0.65, scale_px * 0.0118))
		if kit_title:
			_ln(center - u * 0.402 + v * 0.336, center + u * 0.402 + v * 0.336, accent, maxf(0.61, scale_px * 0.01))
	else:
		_dot(center, scale_px * 0.033, accent)


## Bandeira e sobrenome acima da barra. O nome lê da esquerda para a direita dos dois lados.
func _name_label(hem: float, Uh: float) -> void:
	var way := 1.0 if _at(hem * 0.7, 0.4).x >= _at(hem * 0.7, -0.4).x else -1.0
	var wide := _at(hem * 0.75, 0.72).distance_to(_at(hem * 0.75, -0.52))
	var high := minf(wide / KitLabel.RATIO / Uh, hem * 0.42)
	var low := hem * 0.93
	var spot := func(q: Vector2) -> Vector2:
		return _at(low - high * (1.0 - q.y), 0.10 + way * (q.x - 0.5) * 1.24)
	var cells := KitLabel.flag_cells(kit_nation)
	if not cells.is_empty():
		var box := KitLabel.FLAG_BOX
		var size := box.size / Vector2(KitLabel.CELLS)
		for y in KitLabel.CELLS.y:
			for x in KitLabel.CELLS.x:
				var a := box.position + size * Vector2(x, y)
				_push_flat(PackedVector2Array([spot.call(a), spot.call(a + Vector2(size.x, 0)), spot.call(a + Vector2(0, size.y)), spot.call(a + size)]),
					cells[y * KitLabel.CELLS.x + x])
	var ink := KitLabel.ink(shorts)
	for path: PackedVector2Array in KitLabel.strokes(kit_label):
		var line := PackedVector2Array()
		for q in path:
			line.append(spot.call(q))
		_pl(line, ink, maxf(0.5, Uh * 0.0135 * KitLabel.weight(kit_label)))


## A bermuda de boxe tem pernas amplas, pequenas aberturas e espaço
## até o joelho. O mesmo molde alimenta a malha e a simulação.
func _garment_cut() -> Vector4:
	if boxing:
		return Vector4(1.463,0.79,0.363 if not fem else 0.318,0.056)
	return Wardrobe.block(_cut_index,fem)


## Do quadril até a costura, antes do movimento secundário.
func _hem_length() -> float:
	if outfit == "ring":
		return 0.54 + 0.072 * kit_pattern
	return _garment_cut().x


## A fenda não ultrapassa a última fileira inteira nem a barra afunda
## na lona. Os limites consideram a perna inclinada e cada costura.
func _hem_limits(floor_y: float) -> void:
	var length_sq := maxf(0.001, _hem_axis.length_squared())
	for i in 2:
		var edge := -1.0 if i == 0 else 1.0
		var hinge := _cs[-4] + _ns[-4] * (_fr[-4] * edge)
		var tape := _cs[-3] + _ns[-3] * (_fr[-3] * edge)
		var lip := _cs[-1] + _ns[-1] * (_fr[-1] * edge)
		var limit := 0.79 * (tape - hinge).dot(_hem_axis) / length_sq
		var allowance := maxf(0.0, floor_y - maxf(tape.y, lip.y))
		_hem_low[i] = -maxf(0.0, limit)
		_hem_high[i] = 0.13
		if _hem_axis.y > 0.0001:
			_hem_high[i] = minf(0.13, allowance / _hem_axis.y)
		elif _hem_axis.y < -0.0001:
			_hem_low[i] = maxf(_hem_low[i], allowance / _hem_axis.y)


func _hem_drop(u: float) -> float:
	# As extremidades da barra continuam unidas à costura da perna.
	var arc := 1.0 - u * u
	var pleat := u * (1.0 - 1.34 * u * u) * 1.16 * _hem_curl
	# A onda passa pela abertura sem mover as costuras.
	pleat += _hem_wave * sin(5.37 * u + _hem_shear * 8.4) - _pocket * 0.23
	var slit := 1.0 - smoothstep(0.0, _vent_half, absf(u - _vent_center))
	if boxing:
		pleat += 0.009 * sin(13.0*u + _hem_curl*8.0) + 0.028 * _hem_shear
	elif kit_cut == "thai":
		# Curva arredondada nas duas bocas, mais alta na lateral.
		pleat += 0.045 * u
	elif kit_cut == "fenda":
		# Recorte assimétrico. A aba dianteira corre sobre a traseira.
		pleat -= 0.042 * smoothstep(_vent_center, 0.25, u)
		slit = pow(slit, 1.12)
	var flap := u - _vent_center
	var turn := _hem_shear * clampf(flap * 2.8, -1.0, 1.0) + _hem_dart * (0.54 - 1.6 * u * u)
	var shift := arc * (_hem_arc + pleat + turn) - _hem_vent * slit
	var t := 0.5 + 0.5 * u
	return clampf(shift, lerpf(_hem_low.x, _hem_low.y, t), lerpf(_hem_high.x, _hem_high.y, t))


## Duas faixas contínuas têm o mesmo perfil na emenda mas cores
## independentes. A curta fenda lateral expõe a coxa no chute.
func _hem_mesh(dim: float, Uh: float) -> void:
	var edge := PackedVector2Array()
	var stitch := PackedVector2Array()
	var thread := maxf(0.55, Uh * 0.013)
	var hem := _tt[-1]
	var show_stitch := dim >= 1.0 and Uh >= 24.0
	var half_count := 14 if show_stitch else 8
	var stitch_ratio := clampf(0.023 / maxf(0.025, hem - _tt[-3]), 0.0, 1.0)
	var shine := Wardrobe.weave(kit_fabric).y
	for part in 2:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var uv := PackedVector2Array()
		var end := -3 + part * 2
		var base := _tone(_cl[end], dim) * SHADE_MAX
		for col in range(-half_count, half_count + 1):
			var u := float(col) / float(half_count)
			# A normal muda nas pregas que descem da costura.
			var ridge := _hem_curl + _hem_dart * 0.87 + _hem_wave * 0.74
			var pleat := (0.04 + shine * 0.09 + 0.68 * absf(ridge)) * sin(8.0 * u + ridge * 9.0)
			var drop := _hem_axis * _hem_drop(u)
			for k in 2:
				# As duas cores partilham a fileira da costura. Como os
				# vértices são exatos, não é preciso pesquisar o perfil.
				var i := end if k == 1 else (-4 if part == 0 else -3)
				var slope := _ns[i].x * LIGHT.x + _ns[i].y * LIGHT.y
				var delta := 0.0 if i == -4 else pleat
				var tint := base * (1.0 + delta)
				tint.a = 1.0
				var edge_pos := _cs[i] + _ns[i] * (u * (_fr[i] if u > 0.0 else _bk[i]))
				pts.append(edge_pos if i == -4 else edge_pos + drop)
				cols.append(tint)
				uv.append(Vector2(u * 0.5 + 0.5, SHADE_V0 + SHADE_VK * (0.5 + 0.5 * slope)))
			if part == 1:
				edge.append(pts[-1])
				if show_stitch:
					stitch.append(pts[-1].lerp(pts[-2], stitch_ratio))
		_push(pts, cols, uv)
	# A sombra nasce na própria bainha, afinando antes da borda
	# da coxa para não vazar no espaço entre as duas pernas.
	var shade := PackedVector2Array()
	var colors := PackedColorArray()
	var trim_cols := maxi(2, roundi(half_count * 0.35))
	for i in range(trim_cols, edge.size() - trim_cols):
		var value := sin(PI * (i - trim_cols) / float(2 * (half_count - trim_cols)))
		shade.append(edge[i])
		shade.append(edge[i] + _hem_axis * (0.11 * value))
		colors.append(Color(0.09, 0.049, 0.067, value * 0.44 * dim))
		colors.append(Color(0.09, 0.049, 0.067, 0.0))
	_push(shade, colors, _flat_uv(shade.size()))
	_pl(edge, Color("#0A0B10", 0.67), thread * 1.4)
	if show_stitch:
		_pl(stitch, Color(0.89, 0.94, 0.98, 0.35), thread * 0.76)


## As linhas da trama usam pontos da peça já tensionada. Em compressão
## acompanham o reforço curvo. Na sarja passam em diagonal pela costura.
func _textile_detail(hem: float, unit: float, taut: float) -> void:
	var pale := Color(shorts.lightened(0.58), 0.36)
	var shade := Color(shorts.darkened(0.76), 0.57)
	var thread := maxf(0.56, unit * 0.012)
	match kit_fabric:
		3:
			var path := PackedVector2Array([_at(0.026, 0.49), _at(hem * 0.33, 0.1 + 0.09 * taut), _at(hem * 0.68, -0.19), _at(hem * 0.9, -0.64)])
			_soft(path, shade, unit * 0.084, _at(hem * 0.31, -0.49))
			_pl(path, pale, thread)
			_ln(_at(hem * 0.85, -0.81), _at(hem * 0.85, 0.81), shade, thread)
		4:
			var axis := _at(0.09, 0.24) - _at(hem * 0.87, 0.43)
			_glow(_at(hem * 0.51, 0.31), axis * 0.61, axis.orthogonal().normalized() * unit * 0.13, Color(pale, 0.29))
			# Microperfurações de ventilação no painel lateral.
			for i in 4:
				for j in 3:
					_dot(_at(hem * (0.29 + 0.12 * i + (j % 2) * 0.06), -0.76 + 0.107 * j), maxf(0.55, unit * 0.014), shade)
		6:
			# Os furos se espaçam sob tração, sem flutuar fora do molde.
			if unit > 26.0:
				for i in (7 if unit>51.0 else 4):
					for j in 4:
						var t := 0.27+0.079*i+0.035*(j%2)
						var u := 0.07+(0.139+taut*0.019)*j
						var p := _at(t*hem,u)
						_dot(p,maxf(0.45,unit*0.0097),Color("#040712",0.55))
						if unit > 64.0:
							_dot(p+_hem_axis*0.015,unit*0.006,Color(pale,0.40))
		7:
			# A direção dos fios alterna em cada losango do jacquard.
			for i in (5 if unit>43.0 else 3):
				for j in 3:
					var u := -0.52+0.52*j
					var t := (0.22+i*(0.146 if unit>43.0 else 0.24))*hem
					var p := _at(t,u-0.17)
					var q := _at(t+0.071*hem,u)
					_ln(p,q,Color(pale,0.28),thread)
					_ln(q,_at(t,u+0.17),Color(shade,0.34),thread)
		8:
			var path := PackedVector2Array()
			for i in 9:
				var v := 0.10+0.103*i
				path.append(_at(hem*v,0.76-0.81*sin(PI*v)*(1.0-taut*0.12)))
			_pl(path,shade,thread*2.68)
			_pl(path,pale,thread)
		5:
			for i in 9:
				var u := -0.87 + 0.184 * i
				_ln(_at(0.075, u), _at(hem * 0.89, u + 0.23), Color(pale, 0.105), thread * 1.16)


## O perfil de repouso é o mesmo para as duas pernas, mesmo quando a
## deformação das barras é diferente. Reusar também na passada do contorno.
var _short_rows: Array = []
var _short_key := ""


func _short_profile() -> Array:
	var key := outfit + kit_cut + ("f" if fem else "m") + (str(kit_pattern) if outfit == "ring" else ("bx" if boxing else ""))
	if _short_key == key:
		return _short_rows
	var cut: Array = [[-0.12, 0.98, 0], [0.04, 1.02, 0], [0.15, 1.035, 0], [0.45, 1.06, 0], [0.69, 1.09, 0], [0.934, 1.12, 0], [0.934, 1.12, 1], [0.98, 1.13, 1]]
	if outfit == "ring":
		# Uniforme da apresentação, com cós e bainha de compressão.
		var end := _hem_length()
		var pipe := end - (0.032 if kit_pattern == 1 else 0.052)
		cut = [[-0.14, 1.03, 0], [0.08, 1.04, 0], [0.22, 1.045, 0], [0.35, 1.052, 0],
			[pipe, 1.048, 0], [pipe, 1.048, 1], [end, 1.05, 1]]
	elif boxing:
		var shape := _garment_cut()
		var end := shape.x
		var tape := end - 0.077
		# O cetim é franzido no quadril e cai quase reto na lateral.
		cut = [[-0.118,1.004,0],[0.06,1.057,0],[0.18,1.112,0],
			[0.37,1.146,0],[0.638,1.185,0],[0.971,1.263,0],
			[tape,1.0+shape.z,0],[tape,1.0+shape.z,1],[end,1.0+shape.z,1]]
	elif _cut_index >= 3:
		var shape := _garment_cut()
		var end := shape.x
		var gap := shape.z
		var tight := kit_cut == "vale"
		var pipe := end - (0.073 if kit_cut == "thai" else 0.041)
		# Reservar espaço sob a última fileira inteira para que a fenda
		# possa subir sem passar do vértice que inicia a bainha.
		var hinge := end * (0.49 if kit_cut == "fenda" else 0.60)
		var belly := 0.73 if kit_cut == "board" else (1.28 if tight else 0.57)
		cut = [[-0.12,0.997,0],[0.04,1.012,0],[0.16,1.023+gap*0.13,0],
			[hinge*0.71,1.0+gap*0.36,0],[hinge,1.0+gap*belly,0],
			[pipe,1.0+gap*0.96,0],[pipe,1.0+gap*0.96,1],[end,1.0+gap,1]]
	elif fem or kit_cut == "sunga":
		# Shorts justo das lutadoras (e a sunga de quem veio da luta agarrada), até o alto da coxa
		var end := _hem_length()
		cut = [[-0.11, 0.97, 0], [0.03, 1.01, 0], [0.16, 1.025, 0], [end * 0.56, 1.04, 0], [end - 0.042, 1.04, 0], [end - 0.042, 1.04, 1], [end, 1.05, 1]]
	elif kit_cut == "curto":
		# Calção tailandês: curto, largo, de barra alta
		cut = [[-0.14, 1.00, 0], [0.03, 1.05, 0], [0.15, 1.09, 0], [0.33, 1.115, 0], [0.59, 1.17, 0], [0.59, 1.17, 1], [0.68, 1.22, 1]]
	if outfit == "":
		# Fileiras de tecido entre o quadril e a bainha. Preservar as
		# duas últimas cores duplicadas mantém o viés preso na dobra.
		var rows := []
		for i in cut.size():
			rows.append(cut[i])
			if i >= cut.size() - 4:
				continue
			var lhs: Array = cut[i]
			var rhs: Array = cut[i + 1]
			var slices := ceili((float(rhs[0]) - float(lhs[0])) / (0.045 if float(lhs[0]) < 0.16 else 0.083))
			for k in range(1, slices):
				var a := float(k) / float(slices)
				rows.append([lerpf(lhs[0], rhs[0], a), lerpf(lhs[1], rhs[1], a), 0])
		cut = rows
	_short_rows = cut
	_short_key = key
	return cut


## Contorno da coxa já contraída e projetada. Cada lado da bainha
## desliza sobre a sua superfície, sem encolher o raio do quadríceps.
static func _thigh_edge(leg: Array, t: float, front: bool) -> Vector2:
	var ts: PackedFloat32Array = leg[5]
	var cs: PackedVector2Array = leg[0]
	var ns: PackedVector2Array = leg[1]
	var radii: PackedFloat32Array = leg[2] if front else leg[3]
	var i := clampi(ts.bsearch(t) - 1, 0, ts.size() - 2)
	var k := clampf((t - ts[i]) / maxf(0.0001, ts[i + 1] - ts[i]), 0.0, 1.0)
	var sign_edge := 1.0 if front else -1.0
	var a := cs[i] + ns[i] * (sign_edge * radii[i])
	var b := cs[i + 1] + ns[i + 1] * (sign_edge * radii[i + 1])
	return a.lerp(b, k)


## O cós fica preso. A franja solta responde com atraso ao deslocamento
## e fica achatada entre a perna e a lona nos rolamentos.
func _shorts_rows(leg: Array, side: String, n: Vector2, unit: float, floor_y: float, tuck: float, flare: float, ease: float) -> void:
	var hem := _hem_length()
	var ring := outfit == "ring"
	var sway := float(pose.get("fold_" + side, 0.0))
	# Deslizamentos independentes da frente e das costas. A média sobe
	# a barra, a diferença inclina a abertura. O gradiente limitado
	# preserva a ordem das fileiras, inclusive no corte mais curto.
	var front_gap := float(pose.get("front_gap_" + side, 0.0))
	var back_gap := float(pose.get("back_gap_" + side, 0.0))
	var slide := float(pose.get("front_slip_" + side, 0.0)) + float(pose.get("back_slip_" + side, 0.0))
	var seam := float(pose.get("seam_"+side,0.0))
	var pull := float(pose.get("hem_" + side, 0.0)) + float(pose.get("cloth_lift", 0.0)) - slide * 0.44
	pull = clampf(pull, -0.09, minf(0.21, hem * 0.26))
	# A parte de trás se estica sobre o posterior quando o joelho sobe.
	# Ela desliza para a bacia, sem formar uma ponta sob a perna erguida.
	var folded := smoothstep(0.25, 0.92, tuck)
	var skew := clampf(flare * 0.17 - _hem_curl * 0.14 - 0.104 * folded * ease - _hem_shear + 0.49*seam, -0.135, 0.135)
	pull += 0.034 * folded * ease
	var limit := maxf(0.0, (hem - 0.12) * 0.45 - absf(pull))
	skew = clampf(skew, -limit, limit)
	var material := Wardrobe.material(kit_fabric)
	var grain := Wardrobe.weave(kit_fabric)
	var twist := float(pose.get("cloth", 0.0)) * (1.0 if side == "nl" else -1.0)
	var air := (0.13 * absf(sway) + 0.069 * absf(flare) + 0.084 * maxf(pull, 0.0)) * grain.w
	var pad := 0.010 if fem or kit_cut in ["sunga","vale"] else 0.016
	var drape := maxf(0.78, material.x) if _cut_index in [3,4,5,7] else material.x
	var rim := _garment_cut().z
	var capacity := (0.044 * ease + rim * 0.41) * (0.97 + 0.12 * leg_k)
	var bias := sway * 0.32 - flare * 0.077 + _hem_curl * 0.18 + twist * ease * 0.74
	bias += 0.42*seam
	var rate := 15.0 * grain.z + 2.0 * tuck
	# A tensão acompanha o grupo ativo de cada perna. O painel
	# tracionado alisa e o oposto pode acumular pregas.
	var traction := float(pose.get("quad_" + side, 0.0))
	var recovery := float(pose.get("ham_" + side, 0.0))
	var wave := -pull * 9.5 + _hem_curl * 8.0 + _hem_dart * 14.0
	wave += 9.7*seam - 4.2*float(pose.get("band_lag",0.0))
	var billow := smoothstep(0.035,0.333,rim) * (0.014 + 0.046 * absf(sway) + 0.139 * absf(_hem_curl))
	for row: Array in _short_profile():
		var t := float(row[0])
		var free := smoothstep(0.12, hem, t)
		var ratio := clampf(t / hem, 0.0, 1.0)
		var mid := t - free * pull
		var offset := skew * free
		var a := _thigh_edge(leg, mid - offset, true)
		var b := _thigh_edge(leg, mid + offset, false)
		# Mesmo um stretch precisa de espaço para o tecido de cima e
		# para a abertura da perna. O molde fixa o mínimo dessa folga.
		var fullness := maxf(0.0, float(row[1]) - 1.0) * (1.0 if ring else drape)
		var room := pad + fullness * 0.39 * leg_k + free * air
		# O volume de ar forma a crista acima da abertura. Nas duas
		# extremidades, a curva continua presa à cintura e à barra.
		room += _pocket * sin(PI * ratio * ratio) * 0.77
		if kit_cut == "board":
			# A bermuda não afunila junto ao joelho como uma calça justa.
			room += smoothstep(0.76,1.38,t) * (0.043 if boxing else 0.071)
		if kit_cut == "duplo":
			room += 0.023
		# O painel passa pelo ponto intermediário, mesmo quando a borda
		# já inverteu seu movimento no recolhimento do chute.
		var gather := sin(PI * ratio)
		var ripple := gather * ease * (0.009 + 0.007 * tuck + 0.057 * absf(flare) + (0.517 if boxing else 1.0) * billow)
		ripple *= 1.0 - 0.47 * traction + 0.23 * recovery
		var phase := rate * ratio + wave + _hem_wave * 14.0 * free
		var pleat := _hem_dart * 0.78 * gather + bias * free
		var room_f := room * (1.0 - 0.44 * tuck) + pleat + free * front_gap + ripple * sin(phase)
		var room_b := room - pleat + free * back_gap + ripple * 0.74 * sin(phase * 0.84 + 1.36)
		room_f *= 1.0 - 0.24 * traction * free
		room_b *= 1.0 - 0.23 * recovery * free
		var edge := smoothstep(0.79, 1.0, ratio)
		var cap := pad + 0.012 + _pocket * gather * 0.38 + capacity * (0.317 * gather + free) * (1.0 - edge * (0.043 if boxing else 0.146))
		var contact := (1.0 - 0.52 * folded * free)
		var front := clampf(room_f * (1.0 - 0.31 * folded), 0.009, cap) * unit
		var back := clampf(room_b * contact, 0.009, cap * contact) * unit
		if n.y > 0.01:
			front = minf(front, maxf(0.0, (floor_y - a.y) / n.y))
		elif n.y < -0.01:
			back = minf(back, maxf(0.0, (b.y - floor_y) / n.y))
		a += n * front
		b -= n * back
		var span := a - b
		var radius := span.length() * 0.5
		_row((a + b) * 0.5, span.normalized(), radius, radius, trim if int(row[2]) == 1 and kit_band else shorts, t)


## O forro é independente da aba. A manga elástica não levanta com
## o vento, contorna a mesma coxa e tem a sua própria bainha de tensão.
func _short_liner(leg: Array, n: Vector2, unit: float, dim: float, floor_y: float) -> void:
	var mesh := PackedVector2Array()
	var color := PackedColorArray()
	var uv := PackedVector2Array()
	var shade := _tone(Wardrobe.lining(shorts),dim) * SHADE_MAX
	shade.a = 1.0
	var v := SHADE_V0 + SHADE_VK*(0.5+0.5*n.dot(Vector2(LIGHT.x,LIGHT.y)))
	for i in 14:
		var t := lerpf(0.18, Wardrobe.LINER_END, float(i)/13.0)
		for side in 2:
			var a := _thigh_edge(leg,t,side == 1)
			var p := a + n * ((1.0 if side == 1 else -1.0)*unit*0.014)
			p.y = minf(p.y, maxf(floor_y,a.y))
			mesh.append(p)
			color.append(shade)
			uv.append(Vector2(float(side),v))
	_push(mesh,color,uv)
	_ln(mesh[-2],mesh[-1],Color("#090B11",0.83),unit*0.025)
	var tape := Color(trim,0.68*dim)
	_ln(mesh[-2].lerp(mesh[-4],0.63),mesh[-1].lerp(mesh[-3],0.63),tape,maxf(0.66,unit*0.012))
	if unit>24.0 and dim>=1.0:
		var seam := PackedVector2Array()
		for i in range(4,14):
			seam.append(mesh[2*i].lerp(mesh[2*i+1],0.21+i*0.021))
		_pl(seam,Color(trim,0.43),unit*0.014)


## Painéis recortados e tinta usam a superfície da roupa, inclusive
## durante a abertura da fenda. O UV da luz é o do cilindro de tecido.
func _garment_panels(hem: float, unit: float, dim: float, bend: float, shift: float, pigment: Color) -> void:
	if _cut_index >= 3 and not boxing:
		var path := PackedVector2Array()
		var panel := PackedVector2Array()
		for i in 9:
			var t := float(i)/8.0
			var u := lerpf(-0.31, _vent_center, t) + sin(PI*t)*shift*0.36
			match kit_cut:
				"board": u += 0.27 * sin(PI*t)
				"vale": u += 0.63 * sin(PI*t) - 0.18*t
				"fenda": u += 0.63 * (1.0-smoothstep(0.1,0.91,t))
				"thai": u -= 0.25 * sin(PI*t)
				"duplo": u -= 0.43 * sin(PI*t)
			var right := _at(t*hem,u)
			path.append(right)
			panel.append(_at(t*hem,-0.99))
			panel.append(right)
		var tint := shorts.darkened(0.54) if shorts.get_luminance()>0.16 else shorts.lightened(0.13)
		_push_flat(panel, Color(tint,0.44*dim))
		_pl(path,Color("#070B14",0.63*dim),maxf(0.74,unit*0.036))
		_pl(path,Color(trim if kit_stripe else shorts.lightened(0.56),0.72*dim),maxf(0.56,unit*0.012))
	if kit_pattern not in Wardrobe.INLAYS:
		return
	var norm := _ns[_ns.size()/2]
	var v_light := SHADE_V0+SHADE_VK*(0.5+0.5*norm.dot(Vector2(LIGHT.x,LIGHT.y)))
	var color := _tone(pigment,dim)*SHADE_MAX
	for strip: Array in Wardrobe.inlays(kit_pattern, kit_width):
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		color.a = float(strip[0])
		for i in range(1,strip.size()):
			var pair: Vector4 = strip[i]
			for j in 2:
				var u := pair[2*j]*2.0 - 1.0
				var t := pair[2*j+1]
				var grip := (1.0-u*u)*sin(PI*t)
				u += grip*shift*0.48
				t += grip*bend
				points.append(_at(hem*t,u))
				uv.append(Vector2(0.5+0.5*u,v_light))
				colors.append(color)
		_push(points,colors,uv)


## Recortes e vivo são costurados na coordenada do tecido, antes de
## aplicar as pregas. O aplique acompanha a malha ao dobrar a perna.
func _tailoring(hem: float, unit: float, dim: float, bend: float, shift: float) -> void:
	var col := _tone(piping_color(),dim)
	var shade := Color(shorts.darkened(0.83),0.78)
	var seam := maxf(0.58,unit*0.013)
	for path: Vector4 in Wardrobe.SEAMS[kit_panel]:
		_weave_line(hem,path,bend,shift*0.52,shade,seam*5.6)
		_weave_line(hem,path,bend,shift*0.52,Color(col,0.96),seam*3.7)
		_weave_line(hem,path,bend,shift*0.52,Color(col.lightened(0.57),0.51),seam)
	if kit_piping:
		# A linha da barra segue a altura efetiva nas pontas da fenda.
		var hemline := PackedVector2Array()
		for i in 17:
			var u := (i-8)*0.12
			hemline.append(_at(hem-0.062,u)+_hem_axis*_hem_drop(u))
		_pl(hemline,shade,seam*3.6)
		_pl(hemline,col,seam*2.2)


## Uma linha de estampa cruza várias fileiras. A curvatura aumenta
## quando a malha acumula junto da virilha ou a barra volta de um giro.
func _weave_line(hem: float, line: Vector4, bend: float, shear: float, color: Color, width: float) -> void:
	var path := PackedVector2Array()
	for i in 5:
		var k := 0.25 * i
		var u := lerpf(line.x, line.z, k) * 2.0 - 1.0
		var v := lerpf(line.y, line.w, k)
		u += (1.0 - u * u) * sin(PI * v) * shear
		v += (1.0 - u * u) * sin(PI * v) * bend
		path.append(_at(hem * v, u))
	_pl(path, color, width)


## As dobras nascem na costura, com sombra e reflexo em faces opostas.
## O cetim concentra a luz numa crista fina, a sarja dispersa na largura.
func _panel_folds(unit: float, dim: float, tuck: float, shift: float, flare: float, ease: float) -> void:
	# Relevo sobre a peça, da cintura até a costura da barra. Cada
	# amostra segue o mesmo atlas e a mesma deformação que a estampa.
	var side := "nl" if dim >= 1.0 else "fl"
	var weave := Wardrobe.weave(kit_fabric)
	var drive := float(pose.get("quad_" + side,0.0))
	var ham := float(pose.get("ham_" + side,0.0))
	var draw_in := -0.5 * (float(pose.get("front_slip_" + side,0.0)) + float(pose.get("back_slip_" + side,0.0)))
	var curl := _hem_curl + 0.61 * _hem_dart
	var fold := clampf(0.74 * tuck + 0.36 * ham + 1.34 * draw_in + 0.83 * absf(flare),0.0,1.0)
	var loose := smoothstep(0.015,0.35,_garment_cut().z) * clampf(ease,0.0,1.17)
	var excess := (0.22 + 0.79 * loose + 0.33 * fold) * (1.0 - 0.286 * drive)
	var beam := Vector2(LIGHT.x,LIGHT.y)
	var perp := _ns[_ns.size()/2]
	var transverse := perp.dot(beam)
	var axial := _hem_axis.normalized().dot(beam)
	var hi := _tone(shorts.lightened(0.558 + 0.316 * weave.y),dim)
	var lo := _tone(shorts.darkened(0.924).lerp(Color("#080B15"),0.34),dim)
	var luma := shorts.get_luminance()
	# Menos amostras ao fundo e em plano aberto, com transições largas
	# para as pregas não cintilarem ao mudar de câmera.
	var detail := dim >= 1.0 and unit >= 34.0
	var close := detail and unit >= 73.0
	var rows := 14 if close else (9 if detail else 5)
	var columns := 23 if close else (14 if detail else 8)
	var tape := _tt[-3]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.resize((rows + 1) * columns)
	colors.resize(points.size())
	var wave := 7.39 + 1.83 * weave.z if detail else 6.21
	var gloss_gain := weave.y * weave.y * (0.099 + 0.345 * loose)
	var specularity := (0.48 + 0.31 * weave.y) * (0.978 if detail else 0.747)
	var shadow := (0.814 + 0.186 * luma) * (0.978 if detail else 0.747)
	var squeeze := 12.31 + 3.79 * fold
	var bias := shift - _hem_shear * 1.17
	var shift_angle := 5.19 * bias
	var pitch := 0.282 + 0.117 * fold
	var crest := _hem_wave * 11.7 + _hem_shear * 2.91
	var bunch := 0.42 * fold + 0.28 * loose + 2.67 * _pocket + 1.73 * absf(_hem_wave)
	var tension := 0.51 * ham - 0.36 * drive
	for i in rows + 1:
		var v := i / float(rows)
		var y := tape * v
		var middle := sin(v * PI)
		var fall := 1.0 - 0.71 * v
		var at := clampi(_tt.bsearch(y) - 1,0,_tt.size()-2)
		var mix_k := clampf((y-_tt[at]) / maxf(0.0001,_tt[at+1]-_tt[at]),0.0,1.0)
		var center := _cs[at].lerp(_cs[at+1],mix_k)
		var span := (_ns[at] * _fr[at]).lerp(_ns[at+1] * _fr[at+1],mix_k)
		var fraction := clampf(inverse_lerp(_tt[-4],tape,y),0.0,1.0)
		var fall_phase := wave * (bias * middle + 1.21 * v * curl + 0.111 * middle) + crest * v
		var diagonal := 2.43 * v + crest * middle + 0.59 * fold
		var lean := 0.94 - 0.17 * v + 0.064 * middle
		# O cetim solto cai em pregas verticais. A virilha acumula
		# pregas oblíquas, que se fecham na face fletida do quadril.
		var drape := loose * (0.38 + 0.62 * fall) * (0.68 + 0.43 * weave.y)
		var compression := excess * (0.48 + 0.462 * fold + 0.28 * middle) * (0.473 if boxing else 1.0)
		var height := smoothstep(0.0,0.204,v) * (1.0 - smoothstep(0.866,1.0,v))
		var lateral := (1.38 - 0.72 * v) * transverse - 0.16 * shift
		for j in columns:
			var u := 2.0 * j / (columns - 1) - 1.0
			var p := center + u * span
			if fraction > 0.0:
				p += _hem_axis * (fraction * _hem_drop(u))
			var front := 0.5 + 0.5 * u
			var stretched := clampf(1.0 - 0.43 * drive * front - 0.45 * ham * (1.0-front),0.34,1.0)
			var angle := wave * u * lean + fall_phase + 0.872 * u * u
			var side_fold := sin(angle) + 0.334 * sin(1.73 * angle + 1.19 + v * 4.63)
			var angle_bias := v + u * (pitch + 0.097 * u + 0.172 * v)
			var ripple := sin(angle_bias * squeeze + 4.31 * tension - shift_angle * u)
			var amplitude := compression * (0.196 + 0.84 * front) * (1.14 - v * 0.46)
			var across := side_fold * drape + ripple * amplitude * (u * 0.61 + 0.426)
			var along := ripple * amplitude - side_fold * drape * 0.34 * (u - bias)
			# Uma dobra sai pelo viés da costura. A face côncava oclui a luz,
			# a oposta pega brilho estreito, mais nítido no tecido acetinado.
			var seam := u + 0.31 - 0.42 * bias
			var fan := sin(diagonal + (1.12 - v * 0.41) * 11.4 * seam)
			var ridge := fan * absf(fan) * bunch * middle
			across += ridge * (0.89 - 0.36 * absf(seam))
			along -= ridge * (0.47 - seam * 0.36)
			var normal := lateral * across + axial * along
			# O fio de cetim reflete um feixe concentrado na crista.
			var gloss := clampf(1.0 - absf(0.47 * across + 0.19 * along - transverse * 0.53 - 0.41 * u),0.0,1.0)
			gloss *= gloss
			var spec := gloss * gloss * gloss_gain + weave.y * maxf(0.0, ridge - 0.18) * 0.39
			var light := 0.63 * normal + spec - (0.047 + 0.18 * absf(across) + 0.14 * absf(ridge))
			var opacity := height * (1.0-u*u*u*u) * stretched
			var k := i * columns + j
			points[k] = p
			if light > 0.0:
				colors[k] = Color(hi,opacity * minf(0.66,light * specularity))
			else:
				colors[k] = Color(lo,opacity * minf(0.747,-light * shadow))
	_hand_grid(points,colors,columns)


## Painel lateral tecido de uma peça só. A fita começa na posição
## e na direção do cós e desce até a fenda. A largura projetada diminui
## na torção e o vinco da bainha interrompe o reflexo do cetim.
func _side_tape(path: PackedVector2Array, unit: float, join_normal: Vector2, upper: bool) -> void:
	var n := path.size()
	var shine := Wardrobe.weave(kit_fabric).y
	var amplitude := 0.094 if boxing else (0.053 if kit_cut=="thai" else 0.031)
	var beam := Vector2(LIGHT.x,LIGHT.y)
	var border := Color("#060C14")
	var stripe := trim.lerp(Color("#FFF7DF"),0.124)
	var under := trim.lerp(border,0.44)
	var high := trim.lightened(0.447)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var marks := PackedVector2Array()
	var cut := maxi(1,n-1)
	var wide := (boxing or kit_cut=="thai") and unit>23.0
	var columns := 7 if wide else 3
	var previous := join_normal
	const POS := [-1.0,-0.859,-0.671,0.046,0.709,0.878,1.0]
	for i in n:
		var t := float(i)/cut
		var tangent := path[mini(i+1,cut)] - path[maxi(i-1,0)]
		var normal := tangent.orthogonal().normalized() * dir
		if normal.dot(previous) < 0.0:
			normal = -normal
		var near_join := 1.0 - smoothstep(0.0,0.32,1.0 - t if upper else t)
		normal = normal.lerp(join_normal,near_join).normalized()
		previous = normal
		var r := maxf(0.53,amplitude * unit)
		var shine_k := 0.49 + 0.494 * normal.dot(beam)
		if not upper:
			var fold := sin(PI*t)
			r *= 1.0 + 0.106 * fold - 0.331 * t*t
			shine_k += fold * 0.348 * sin(11.0*t + 7.0*_hem_dart + _hem_curl*5.6)
		var span := normal*r
		var color := stripe.lerp(high,clampf(shine_k,0.0,1.0)*shine*0.731)
		var p := path[i]
		if wide:
			for j in columns:
				points.append(p+span*float(POS[j]))
				match j:
					0,6: colors.append(Color(border,0.77))
					1,5: colors.append(high)
					2,4: colors.append(under)
					_: colors.append(color)
		else:
			points.append(p-span)
			points.append(p)
			points.append(p+span)
			colors.append(under)
			colors.append(color)
			colors.append(trim)
		if unit > 47.0:
			marks.append(p-span*1.33)
	_hand_grid(points,colors,columns)
	if marks.size()>1:
		_pl(marks,Color(trim,0.72 if wide else 0.46),maxf(0.57,unit*0.009))


## O pano absorve: a mancha desce do cós, abre nas fibras e seca marrom.
func _stain_shorts(side: String, dim: float, unit: float) -> void:
	var soak := maxf(wear.blood.z, smear * 0.42)
	var spots := maxf(wear.blood.w * 0.8, smear * 0.7)
	if soak <= 0.03 and spots <= 0.05:
		return
	var phase := float(int(face.get("texture_seed", 0)) % 43) + (0.0 if side == "nl" else 5.7)
	var hem := _hem_length()
	var tint := Color(0.33, 0.022, 0.026).lerp(shorts * Color(0.62, 0.20, 0.20), 0.30)
	if soak > 0.03:
		for i in 4:
			var x: float = [0.42, 0.08, 0.66, -0.22][i] + 0.07 * sin(phase + i * 4.1)
			var drop: float = hem * (0.16 + 0.52 * soak * [1.0, 0.72, 0.55, 0.42][i])
			var gate := smoothstep(0.03 + 0.12 * i, 0.26 + 0.14 * i, soak)
			var mid := _at(drop * 0.5, x)
			var half := _at(drop, x) - mid
			var broad := (_at(drop * 0.5, minf(0.96, x + 0.16)) - _at(drop * 0.5, maxf(-0.96, x - 0.16))) * 0.5
			_glow(mid, broad * 1.7, half * 1.35, Color(tint, 0.52 * gate * dim))
			_glow(mid - half * 0.2, broad * 0.9, half * 0.95, Color(tint.darkened(0.22), 0.62 * gate * dim))
	_speckle(spots * dim, hem * 0.10, hem * 0.86, 0.22, unit, phase)


func _shorts_leg(j: Dictionary, side: String, off: Vector2, dim: float, Uh: float) -> void:
	if _clothed():
		return
	var hip: Vector2 = (j["hip"] as Vector2) + off
	var kn: Vector2 = (j[side + "_kn"] as Vector2) + off * 0.3
	var d := (kn - hip).normalized()
	if d == Vector2.ZERO:
		d = Vector2(0, 1)
	var n := Vector2(d.y, -d.x) * dir
	var seg := (kn - hip) / L_THIGH
	var ease := _fabric_flex()
	var flare := float(pose.get("vent_" + side, 0.0))
	var up := ((j["neck"] as Vector2) - (j["hip"] as Vector2)).normalized()
	var tuck := smoothstep(-0.95, 0.44, d.dot(up))
	_hem_dart = float(pose.get("dart_" + side, 0.0))
	_hem_wave = float(pose.get("ripple_" + side, 0.0))
	_pocket = float(pose.get("pocket_" + side, 0.0))
	_hem_shear = 0.5 * (float(pose.get("front_slip_" + side, 0.0)) - float(pose.get("back_slip_" + side, 0.0)))
	_hem_curl = float(pose.get("curl_" + side, 0.0)) if outfit != "ring" else 0.0
	if outfit != "ring":
		_hem_axis = seg
		var depth := _garment_cut().w
		_hem_arc = ((0.056 if kit_cut == "thai" else 0.034) + absf(flare) * 0.058) * ease
		_vent_center = -0.30 + flare * 0.32 - _hem_curl * 0.17 + _hem_dart * 0.41
		_vent_half = 0.21 + depth * 0.83 + 0.057 * tuck + 0.36 * absf(flare) + absf(_hem_shear) * 0.37
		var pull := tuck * 0.036 + absf(flare) * 0.14 + absf(_hem_shear) * 0.42
		_hem_vent = 0.0 if depth == 0.0 else minf(_hem_length() * 0.31, depth * (0.61 + 0.39 * ease) + pull * ease)
		if kit_cut == "duplo" and _ol <= 0.0:
			_short_liner(_parts[side], n, Uh, dim, float(j.get("gy", INF)))
	if not _load(side + "c"):
		_begin()
		_shorts_rows(_parts[side], side, n, Uh, float(j.get("gy", INF)), tuck, flare, ease)
	_emit(side + "c", dim, 0.34 if dim >= 1.0 else 0.0, maxf(0.7, Uh * 0.014), 3)
	if _hem_axis != Vector2.ZERO:
		_hem_limits(float(j.get("gy", INF)))
		if _ol <= 0.0:
			_hem_mesh(dim, Uh)
	if _ol <= 0.0 and Uh > 22.0 and outfit != "":
		var stop := _tt[-4] if _hem_axis != Vector2.ZERO else _tt[-1]
		_fabric_grain(0.0, stop, dim * (0.39 if kit_fabric == 1 else 0.57))
	if _ol <= 0.0 and outfit == "ring":
		var hem := _hem_length()
		var shade := Color(shorts.darkened(0.77), 0.52 * dim)
		var light := Color(shorts.lightened(0.64), 0.33 * dim)
		var swatch := Color(trim, dim * 0.91)
		var strip := PackedVector2Array([_at(-0.04,-0.32), _at(hem * 0.5,-0.39 + 0.11 * kit_pattern), _at(hem - 0.03,-0.17)])
		_soft(strip, shade, Uh * 0.2, _at(0.21, -0.94))
		_pl(strip, swatch, Uh * (0.083 if kit_pattern == 2 else 0.041))
		if kit_pattern == 1:
			_pl(PackedVector2Array([_at(0.03, -0.29), _at(hem * 0.56,0.12), _at(hem - 0.036,0.71)]), swatch, Uh * 0.045)
		elif kit_pattern == 2:
			_pl(PackedVector2Array([_at(0.01,-0.5), _at(hem * 0.53,-0.31), _at(hem - 0.04,-0.33)]), swatch, Uh * 0.023)
		_ln(_at(hem - 0.084,-0.96), _at(hem - 0.084,0.96), shade, Uh * 0.022)
		_glow(_at(0.18,0.31), seg * 0.25, n * Uh * 0.18, light)
		if dim > 0.9 and Uh > 16.0:
			_textile_detail(hem, Uh, absf(d.x))
			var badge := _at(0.135, 0.36)
			_cquad(PackedVector2Array([badge + d * Uh * 0.056, badge + n * Uh * 0.076, badge - d * Uh * 0.056, badge - n * Uh * 0.076]), swatch)
	if _ol <= 0.0 and outfit == "":
		var hem := _tt[-1]
		var thread := maxf(0.55, Uh * 0.013)
		var shift := float(pose.get("fold_" + side, 0.0)) * 1.13 - flare * 0.34 + 1.16 * _hem_dart
		var bend := 0.027 + _hem_curl * 0.36 - 0.068 * tuck + 0.61 * _hem_shear
		var thread_color := kit_thread if kit_thread.a > 0.0 else trim
		_garment_panels(hem, Uh, dim, bend, shift, thread_color)
		if kit_panel or kit_piping:
			_tailoring(hem,Uh,dim,bend,shift)
		for line: Vector4 in Wardrobe.PANELS[kit_pattern]:
			_weave_line(hem, line, bend, shift * 0.48, Color(thread_color, dim * (0.84 if kit_title else 0.62)), thread * kit_width * (3.2 if kit_pattern == 2 else 1.55))
		if kit_fabric == 2 and dim >= 1.0 and Uh > 32.0:
			for i in range(1, 10):
				var p := i * 0.1
				_weave_line(hem, Vector4(p, 0.04, p, 0.94), bend, shift * 0.48, Color(1, 1, 1, 0.074), thread * 0.52)
				_weave_line(hem, Vector4(0.02, p, 0.98, p), bend, shift * 0.48, Color(0, 0, 0, 0.106), thread * 0.57)
		elif kit_fabric >= 3 and dim >= 1.0 and Uh > 18:
			_textile_detail(hem, Uh, tuck)
		var shine := Wardrobe.weave(kit_fabric).y
		var high := Color(0.94, 0.96, 1.0, (0.067 + 0.055 * tuck + shine * 0.06) * dim)
		var low := Color(0.026, 0.037, 0.064, 0.19 * dim)
		var cross := _at(hem * 0.52, 0.78) - _at(hem * 0.52, -0.78)
		var axis := _at(hem * 0.92, 0.0) - _at(hem * 0.1, 0.0)
		var side_light := n.dot(Vector2(LIGHT.x,LIGHT.y))
		var crest := clampf(0.58 * side_light + 0.49 * shift, -0.59, 0.58)
		_glow(_at(hem * 0.476, crest), cross * 0.335, axis * 0.51, high)
		_glow(_at(hem * 0.55, -0.607 * side_light), cross * 0.284, axis * 0.473, low)
		_panel_folds(Uh, dim, tuck, shift, flare, ease)
		if Uh > 18.0:
			# A malha passa sobre as estampas mas sob o bordado.
			# Em compressão a trama fecha junto à fenda.
			var stop := _tt[-4] if _hem_axis != Vector2.ZERO else _tt[-1]
			var twist := clampf(shift*0.39 + 1.17*_hem_dart - 0.14*tuck, -0.169, 0.169)
			_fabric_grain(0.0, stop, dim * (0.36 if kit_fabric == 1 else 0.683), twist)
		if dim >= 1.0:
			# Recorte lateral e fenda para o chute. Emblema e costura
			# acompanham a coxa nos três comprimentos do calção.
			var curve := 0.176 if kit_cut == "fenda" else (0.112 if kit_cut == "duplo" else 0.0)
			var pivot := _at(hem * 0.49,-0.31 + shift * 0.438 + curve)
			var turn := _at(hem * 0.74,_vent_center + shift * 0.23 + curve*0.62)
			var back := _at(hem - 0.008, _vent_center)
			var shadow := Color("#0B0E18", 0.39)
			var join := _at(0.058, -0.2)
			var piping := PackedVector2Array([join, pivot, turn, back])
			_soft(piping, shadow, Uh * 0.18, _at(0.25, -0.91))
			_pl(piping, Color(shorts.lightened(0.49), 0.28), thread * 1.26)
			if kit_stripe:
				var spine := ((j["neck"] as Vector2) - (j["hip"] as Vector2)).normalized()
				var waist_seam := (j["hip"] as Vector2) - (Vector2(-spine.y, spine.x) * dir * 0.065 + spine * 0.02) * Uh
				if _parts.has("tronco"):
					waist_seam = _waist_join
				var start := waist_seam
				# A tangente à cintura precede o giro da perna. No chute
				# a fita dobra aos poucos em vez de reverter a normal.
				var follow := start + (d*0.33 - spine*0.67) * minf(0.142*Uh,0.24*hem*Uh)
				# A costura muda de direção aos poucos ao passar pelo quadril.
				var seam := PackedVector2Array()
				var segments := 9 if Uh > 31.0 else 5
				var across := pivot.lerp(turn, 0.54)
				for i in segments:
					seam.append(start.bezier_interpolate(follow, pivot, across, float(i) / segments))
				seam.append(across)
				seam.append(across.lerp(turn, 0.65).lerp(back, 0.23))
				seam.append(back)
				_side_tape(seam,Uh,_waist_normal if _parts.has("tronco") else n,false)
			if _hem_vent > 0.022 and Uh > 22.0:
				# O viés acompanha as duas abas da fenda visível.
				for direction in [-1.0, 1.0]:
					var u := float(direction) * _vent_half
					var lip := _at(hem, _vent_center + u)
					var corner := _at(hem, _vent_center + u * 0.46)
					_pl(PackedVector2Array([back, corner, lip]), Color(trim if kit_band else shorts.lightened(0.52), 0.64), thread)
			_print_mark(_at(hem * 0.36, 0.47), n, d, Uh * minf(1.0, hem + 0.23))
			if kit_label != "" and Uh > 20.0:
				_name_label(hem, Uh)
	if _ol <= 0.0 and (not fem or _cut_index >= 3) and kit_cut not in ["sunga","vale"] and outfit == "":
		# Pano de verdade: dobras que saem da virilha e do joelho dobrado, luz no alto da coxa.
		var dark := Color(shorts.r * 0.3, shorts.g * 0.3, shorts.b * 0.34, 0.5 * dim)
		var bend := clampf(absf(d.angle_to(Vector2(0, 1))) / 1.6, 0.0, 1.0)
		var end_t := _hem_length() * 0.892
		_soft(PackedVector2Array([_at(0.05, -0.55), _at(end_t * 0.45, -0.2), _at(end_t * 0.8, 0.15)]), Color(dark, dark.a * (0.55 + 0.45 * bend)), Uh * 0.12, _at(0.4, 1.0))
		_soft(PackedVector2Array([_at(end_t * 0.35, 0.6), _at(end_t * 0.62, 0.42), _at(end_t * 0.9, 0.55)]), Color(dark, dark.a * 0.6), Uh * 0.09, _at(end_t * 0.62, -1.0))
		_rim(0.0, end_t * 0.95, 0.3 * dim, Uh * 0.12)
	if _ol <= 0.0 and outfit == "" and _damage_alpha > 0.0 and AppSettings.injuries == 0:
		_stain_shorts(side, dim, Uh)
	_hem_axis = Vector2.ZERO


func _neck(j: Dictionary, sk: Color, tn: Vector2, Uh: float) -> void:
	var neck: Vector2 = j["neck"]
	var c: Vector2 = j["head"]
	var hip: Vector2 = j["hip"]
	var tdir := (neck - hip).normalized()
	var hd := (c - neck).normalized()
	var hn := Vector2(-hd.y, hd.x) * dir
	var k := Uh * neck_k
	if outfit == "" and _contour != null:
		k *= 0.976 + 0.049 * _contour.bulk - 0.034 * _contour.taper
	var arm: Vector2 = j.na_el - j.na_sh
	var rise := smoothstep(-0.72, 0.43, arm.normalized().dot(tdir))
	var tuck := clampf(hd.dot(tn) + 0.23 * rise, 0.0, 0.83)
	if not _load("pesc"):
		_begin()
		var nk := 0.88 if fem else 0.976
		# t em U ao longo do pescoço (a tatuagem anda nele com `_at`).
		_row(neck - tdir * Uh * 0.24, tn, 0.33 * k * nk, 0.425 * k * nk, sk, 0.0)
		_row(neck - tdir * Uh * 0.14, tn, 0.32 * k * nk, (0.387 + 0.019 * rise) * k * nk, sk, 0.1)
		_row(neck - tdir * Uh * 0.04, tn, 0.31 * k * nk, (0.359 + 0.022 * rise) * k * nk, sk, 0.2)
		# A nuca se curva sobre a inserção do trapézio. O pescoço
		# afina sob o queixo e engrossa na base ao elevar a guarda.
		var mid := (tn + hn).normalized()
		_row(neck + hd * Uh * 0.048, mid, 0.28 * k * nk, (0.337 + 0.022 * rise) * k * nk, sk, 0.288)
		_row(neck + hd * Uh * 0.132, mid, (0.245 + 0.028 * tuck) * k * nk, (0.321 + 0.016 * rise) * k * nk, sk, 0.372)
		_row(neck + hd * Uh * 0.206, hn, 0.238 * k * nk, 0.309 * k * nk, sk, 0.446)
		_row(neck + hd * Uh * 0.323, hn, 0.248 * k * nk, 0.302 * k * nk, sk, 0.563)
		_row(neck + hd * Uh * 0.458, hn, 0.267 * k * nk, 0.307 * k * nk, sk, 0.698)
		_row(neck + hd * Uh * 0.52, hn, 0.26 * k * nk, 0.3 * k * nk, sk, 0.76)
		if outfit == "":
			_row(neck.lerp(c, 0.87), hn, 0.205 * k * nk, 0.24 * k * nk, sk.darkened(0.24), 0.88)
		if _clothed():
			# Encaixe da nuca atrás da orelha mesmo olhando para o chão.
			_row(neck.lerp(c, 0.91), hn, 0.20 * k * nk, 0.24 * k * nk, sk.darkened(0.2), 0.88)
	_emit("pesc", 0.88)
	if _ol > 0.0:
		return
	if _clothed():
		_soft(PackedVector2Array([_at(0.28, -0.74), _at(0.40, -0.38), _at(0.72, 0.34)]), Color(sk.darkened(0.64), 0.38), Uh * 0.07, _at(0.42, 0.72))
		_glow(_at(0.67, 0.31), hn * k * 0.29, hd * Uh * 0.16, Color(sk.darkened(0.82), 0.58))
		return
	if not _inks.is_empty() and (outfit == "" or (outfit == "walk" and walk_top == 1)):
		_neck_ink()
	if outfit == "":
		# Fresnel no trapézio que fica exposto entre a nuca e o deltoide.
		var shine := Color(sk.lightened(0.54), 0.19 + 0.21 * sheen)
		if Uh > 27.0:
			_fascicle(Vector2(0.566,0.18),Vector2(0.164,0.423),Vector2(-0.192,0.718),0.19,sk,0.37+0.084*tuck)
		var apex := _at(0.48, -0.72)
		var root := _at(0.19, -0.81)
		_glow(apex.lerp(root, 0.58), (apex - root) * 0.88, tn * k * 0.085, shine)
		_glow(_at(0.39, 0.43), hd * Uh * 0.26, hn * k * 0.094, Color(sk.darkened(0.57), 0.23))
		# A nuca se alarga até o trapézio. A transição da face
		# iluminada ao sulco acompanha a elevação do braço.
		var base := _at(0.152,-0.637)
		var tendon := _at(0.592,-0.398)
		var column := tendon - base
		_glow(base.lerp(tendon,0.434),column*0.83,tn*k*0.142,Color(sk.lightened(0.354),0.311+0.243*rise))
		_glow(_at(0.373,-0.178),column*0.647,tn*k*0.119,Color(sk.darkened(0.59),0.197+0.194*tuck))
	# Esternocleidomastóideo (de trás da orelha ao peito) e o trapézio descendo para o ombro.
	var dk := Color(sk.r * 0.36, sk.g * 0.27, sk.b * 0.3, 0.32 * (0.6 if fem else 1.0))
	# Em close a sombra antiga terminava numa linha de um pixel. O
	# tendão já tem relevo no atlas e precisa de uma penumbra nos dois lados.
	if outfit == "":
		var start := _at(0.734, -0.112)
		var end := _at(0.174, 0.727)
		_glow(start.lerp(end, 0.53), (end - start) * 0.69, hn * k * 0.166, dk)
	else:
		_soft(PackedVector2Array([neck + hd * Uh * 0.5 - hn * Uh * 0.05, neck + hd * Uh * 0.18 + tn * Uh * 0.05, neck - tdir * Uh * 0.08 + tn * Uh * 0.2]), dk, Uh * 0.1, neck + tn * Uh * 0.4)
	_glow(neck + hd * Uh * 0.2 - hn * Uh * 0.08, hd * Uh * 0.2, hn * Uh * 0.07, Color(_tone(sk, 1.25), 0.2 + 0.12 * sheen), 8)
	# A sombra sob a mandíbula é recortada nas duas margens do
	# pescoço. Acompanha a inclinação da cabeça e a abertura da boca.
	var shade := Color(sk.r * 0.175, sk.g * 0.109, sk.b * 0.16)
	var reach := 0.24 + neck.distance_to(c) / Uh - (0.041 * _jaw_pose() + 0.081 * tuck)
	var contact := PackedVector2Array()
	var occlusion := PackedColorArray()
	for u: float in [-1.0, -0.78, -0.49, -0.1, 0.25, 0.66, 1.0]:
		var under := reach - 0.332 - 0.128 * u
		var across := smoothstep(-1.0, 0.55, u)
		contact.append(_at(0.834, u))
		contact.append(_at(under - 0.186 - 0.071 * across, u))
		occlusion.append(Color(shade, 0.53 + 0.46 * across))
		occlusion.append(Color(shade, 0.0))
	_push(contact, occlusion, _flat_uv(contact.size()))
	var crest := _at(0.614, -0.18)
	var insert := _at(0.268, 0.49)
	var ridge := crest - insert
	var flex := 0.55 + 0.25 * effort + 0.39 * tuck
	_glow(crest.lerp(insert, 0.5), ridge * 0.84, hn * k * 0.112, Color(sk.lightened(0.37), 0.38 * flex))
	_glow(crest.lerp(insert, 0.64) + hn * k * 0.106, ridge * 0.69, hn * k * 0.083, Color(shade, 0.51 * flex))
	_glow(_at(0.432, -0.82), hd * Uh * 0.284, hn * k * 0.046, Color(0.71, 0.81, 0.99, 0.073 + 0.14 * sheen))


## Trama e dobras curtas, em coordenadas do tronco para seguirem a inclinação.
func _staff_fabric(u: float, y: Vector2, x: Vector2) -> void:
	var dark := Color(shirt.darkened(0.7), 0.58)
	var sheen_col := Color(shirt.lightened(0.29), 0.27)
	var fold := clampf(float(pose.get("torso", 0)) / 36.0, 0.0, 1.0)
	if u > 18.0:
		_fabric_grain(0.48, 2.56, 0.47 if outfit == "suit" else 0.56)
	var yaw := sin(deg_to_rad(float(pose.get("tw", 0.0)))) * 0.21
	var line := maxf(0.67, u * 0.017)
	var back_seam := PackedVector2Array([_at(2.43, -0.5 + yaw), _at(1.85, -0.47 + yaw), _at(1.12, -0.33), _at(0.54, -0.46)])
	_pl(back_seam, Color(dark, 0.56), line)
	_soft(back_seam, Color(sheen_col, 0.23), u * 0.058, _at(1.56, -0.85))
	var shoulder_panel := PackedVector2Array([_at(2.39, -0.91), _at(2.27, -0.58 + yaw), _at(2.15, 0.31 + yaw), _at(2.21, 0.87)])
	_pl(shoulder_panel, Color(shirt.lightened(0.26), 0.44), line)
	_soft(shoulder_panel, Color(dark, 0.71), u * 0.088, _at(1.65, 0.1))
	_glow(_at(1.51, -0.44), y * (0.87 * u), x * (0.26 * u), Color(shirt.lightened(0.24), 0.34))
	_glow(_at(1.32, 0.53), y * (0.80 * u), x * (0.28 * u), Color(shirt.darkened(0.65), 0.42))
	_soft(PackedVector2Array([_at(2.36, -0.86), _at(1.77, -0.91), _at(0.65, -0.89)]), sheen_col, u * 0.065, _at(1.4, -0.28))
	for i in (2 if outfit == "suit" else 4):
		var k := 0.64 + i * 0.195 + 0.073 * sin(staff_phase + 4.82 * i)
		var s := -1.0 if i % 2 == 0 else 1.0
		var lip := _at(k + 0.16 - fold * 0.12 * s, s * 0.18)
		var end := _at(k + 0.09 + fold * 0.06, -s * 0.38)
		_soft(PackedVector2Array([_at(k, s * 0.94), lip, end]), dark, u * (0.077 + fold * 0.04), _at(k - 0.22, 0.1))
		_soft(PackedVector2Array([_at(k + 0.04, s * 0.90), lip + y * u * 0.043, end]), sheen_col, u * 0.056, _at(k + 0.3, 0.1))
	if outfit == "polo":
		_ln(_at(2.35, -0.86), _at(1.89, -0.93), trim, u * 0.042)
		_ln(_at(1.89, -0.93), _at(0.57, -0.77), Color(trim, 0.72), u * 0.029)
		_cquad(PackedVector2Array([_at(0.69, -0.98), _at(0.65, -0.69), _at(0.9, -0.87), _at(0.97, -0.97)]), trim)
	if duty == "medico":
		# Gola em V e cartão de identificação preso ao bolso.
		_ln(_at(2.59, 0.22), _at(2.14, 0.96), trim, u * 0.075)
		_cquad(PackedVector2Array([_at(1.82, 0.22), _at(1.82, 0.84), _at(1.38, 0.82), _at(1.38, 0.25)]), Color("#DCEAE9"))
		_ln(_at(1.77, 0.23), _at(1.77, 0.83), Color("#1C414E"), u * 0.074)
		_ln(_at(1.54, 0.31), _at(1.54, 0.76), Color("#59979D"), u * 0.037)
		_ov(_at(1.85, 0.51), x * u * 0.055, y * u * 0.093, 8, Color("#8A989C"))
	if outfit == "suit":
		# Bolso com aba, pence e costura que desce da cava até o botão.
		_cquad(PackedVector2Array([_at(0.94, -0.81), _at(0.86, 0.42), _at(0.72, 0.42), _at(0.78, -0.77)]), Color(shirt.darkened(0.38), 0.92))
		_ln(_at(0.93, -0.78), _at(0.85, 0.41), Color(sheen_col, 0.7), line)
		_soft(PackedVector2Array([_at(2.28, 0.58), _at(1.72, 0.32), _at(1.01, 0.26)]), dark, 0.093 * u, _at(1.72, -0.25))
	if duty == "arbitro":
		# Cinto com passantes de couro e fecho de metal escovado.
		_ln(_at(0.43, -0.95), _at(0.43, 0.97), Color("#11161F"), 0.13 * u)
		for k: float in [-0.49, 0.39, 0.76]:
			_ln(_at(0.35, k), _at(0.52, k), shorts.lightened(0.08), 0.051 * u)
		# Rádio no cinto e cabo saindo pelas costas.
		var radio := _at(0.57, -0.79)
		_cquad(PackedVector2Array([radio + y * u * 0.28 - x * u * 0.10, radio + y * u * 0.28 + x * u * 0.13, radio + x * u * 0.13 - y * u * 0.17, radio - y * u * 0.17 - x * u * 0.10]), Color("#11141C"))
		_ln(radio - x * u * 0.075, radio - x * u * 0.075 + y * u * 0.53, Color("#0C0E15"), maxf(1.0, u * 0.039))
		_ln(radio + y * u * 0.21 - x * u * 0.06, radio + y * u * 0.21 + x * u * 0.113, Color("#566475"), u * 0.033)
		_dot(radio + y * u * 0.12, u * 0.024, Color("#8DDCAC"))


## Tronco: perfil do 3D de lado, com as faixas de roupa e a musculatura que aparece conforme o
## giro. `open` > 0: peito virado para a câmera; < 0: costas.
## O cós se prende ao ilíaco. Pesponto, recorte da lateral e dobras
## da cintura acompanham as mesmas curvas do tecido na coxa.
## Elástico preso ao tronco. Toda a borda inferior é amostrada na
## curva do quadril, inclusive as costuras dos canais franzidos.
func _waist_band(unit: float, turn: float, squeeze: float, gather: float) -> void:
	var broad := boxing or kit_cut == "thai"
	var top := 0.476
	var low := 0.134 if boxing else (0.239 if broad else (0.321 if kit_cut == "board" else 0.354))
	var base := trim if kit_band else shorts.darkened(0.24)
	var ribs := 5 if boxing else (4 if broad else 2)
	var n := 12 if unit > 57.0 else 7
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var line := PackedVector2Array()
	var dark := Color("#080C16")
	var lamp := Color("#FFF4DB")
	# No plano aberto os pares de sulco e luz se fundem num só.
	var ridges := 2*ribs if unit > 30.0 else 4
	var deform := 0.015 + 0.044 * squeeze + 0.032 * absf(gather)
	for i in ridges + 1:
		var t := float(i)/ridges
		for j in n + 1:
			var u := 1.986 * j / n - 0.993
			var sag := (1.0-u*u) * (deform + 0.012 * turn * u)
			var y := lerpf(top,low,t) - sag * (0.28 + 0.72 * t)
			var point := _at(y,u)
			var light := 1.0 - u*u
			var under := 0.177 + 0.293*u*u + 0.126*t
			var tone := base.lerp(dark,under)
			if i % 2 == 0:
				tone = tone.lerp(dark, 0.162 if i>0 else 0.056)
			else:
				tone = base.lerp(lamp,0.263*light).darkened(0.304*u*u)
			pts.append(point)
			colors.append(tone)
			if i == ridges:
				line.append(point)
	_hand_grid(pts,colors,n+1)
	var w := maxf(0.51,0.011 * unit)
	_soft(line,Color(dark,0.57),unit*0.116,_at(low-0.153,0.0))
	_pl(line,Color(dark,0.728),w)
	if unit > 32.0:
		var count := 23 if unit > 74.0 else 13
		for i in count:
			var u := -0.938 + 1.876 * i / (count-1)
			var p := _at(top-0.016,u)
			var q := _at(low+0.016-deform*(1.0-u*u),u+0.018*gather)
			_ln(p,q,Color(dark,0.086),w*0.781)
			if unit > 74.0:
				var dx := (q-p).orthogonal().normalized()*w*1.08
				_ln(p+dx,q+dx,Color(lamp,0.098),w*0.61)
	if unit > 25.0 and broad:
		# Etiqueta central costurada ao elástico, sem marca comercial.
		var k := clampf(-0.233-0.237*turn,-0.395,0.21)
		var center := _at(0.5*(top+low)-deform*0.57,k)
		var x := (_at(top,0.63)-_at(top,-0.63)).normalized()
		var y := (_at(low,k)-_at(top,k)).normalized()
		var span := unit * (0.126 if boxing else 0.108)
		var high := unit * (0.094 if boxing else 0.067)
		var patch := PackedVector2Array([center-x*span-y*high,center+x*span-y*high,
			center-x*span+y*high,center+x*span+y*high])
		_push_flat(patch,dark)
		if unit > 42.0:
			var inset := 0.877
			for i in patch.size():
				patch[i] = center.lerp(patch[i],inset)
			_push_flat(patch,base.lightened(0.27))
			for i in patch.size():
				patch[i] = center.lerp(patch[i],inset)
			_push_flat(patch,dark)
		var mark := PackedVector2Array([center-x*span*0.671,center-x*span*0.383,
			center-x*span*0.117-y*high*0.476,center+x*span*0.097+y*high*0.462,
			center+x*span*0.343,center+x*span*0.671])
		_pl(mark,lamp,maxf(0.672,unit*0.014))


func _waist_fabric(unit: float, x: Vector2, y: Vector2, turn: float) -> void:
	var dark := Color(shorts.darkened(0.78), 0.55)
	var light := Color(shorts.lightened(0.57), 0.32)
	var thread := maxf(0.58, unit * 0.013)
	var panel_lift := float(pose.get("hem_nl", 0.0)) + float(pose.get("cloth_lift", 0.0))
	panel_lift -= float(pose.get("front_slip_nl", 0.0)) * 0.58
	var gather := float(pose.get("dart_nl", 0.0)) - float(pose.get("dart_fl", 0.0))
	var compression := clampf(float(pose.get("crouch", 0.0)) + 0.54 * absf(turn) + panel_lift * 2.7, 0.0, 1.0)
	var a := _at(0.38, -0.29)
	var b := _at(0.14, -0.225 + 0.07 * turn + 0.38 * gather)
	var c := _at(-0.025, -0.14 + float(pose.get("fold_nl", 0.0)) * 0.31)
	_waist_join = c
	_waist_normal = x.normalized()
	var side := PackedVector2Array([a, a.lerp(b, 0.5), b.lerp((a + c) * 0.5, 0.5), b.lerp(c, 0.5), c])
	_soft(side, dark, unit * 0.216, _at(0.14, -0.84))
	# O glúteo recebe luz difusa no alto e uma meia-sombra sob a
	# inserção. Os dois planos acompanham o raio da bacia.
	var span := _at(0.08, -0.9).distance_to(_at(0.08, -0.12))
	_glow(_at(0.12, -0.57), x * span * 0.50, y * unit * 0.259, Color(light, 0.14))
	_glow(_at(-0.184, -0.48), x * span * 0.47, y * unit * 0.16, Color(dark, 0.34))
	if kit_stripe:
		_side_tape(side,unit,_waist_normal,true)
	_waist_band(unit,turn,compression,gather)
	if kit_cut == "board" and not boxing:
		# Presilha no elástico presa com dois travetes.
		var buckle := PackedVector2Array([_at(0.456,-0.27),_at(0.456,0.16),_at(0.367,-0.28),_at(0.367,0.15)])
		_push_flat(buckle,Color(shorts.darkened(0.61),0.94))
		for i in 2:
			var u := -0.212+0.297*i
			_ln(_at(0.438,u),_at(0.384,u),Color(trim,0.86),thread)
	if unit > 18.0:
		_fabric_grain(-0.23, 0.12 if boxing else 0.31, 0.41)
		for i in 2:
			var t := 0.20 - i * (0.14 - 0.024 * compression) + 0.18 * panel_lift
			var ridge := _at(t - 0.044 * i, -0.79 + 0.127 * i)
			var tip := _at(t + 0.05 + compression * 0.068, -0.27 - 0.05 * i)
			var axis := (tip - ridge) * 0.516
			var p := tip.lerp(ridge, 0.41)
			_glow(p, axis, y * unit * 0.052, Color(dark, 0.12 + compression * 0.18), 8)
			_glow(p + y * unit * 0.031, axis, y * unit * 0.033, Color(light, 0.10 + compression * 0.12), 8)


## Sombra do braço sobre o tronco. As amostras ficam sempre na
## malha do corpo, inclusive ao passar a guarda na frente do peito.
func _arm_occlusion(j: Dictionary, unit: float, sk: Color) -> void:
	var sh: Vector2 = j.na_sh
	var el: Vector2 = j.na_el
	var wr: Vector2 = j.na_wr
	var upper := el - sh
	var lower := wr - el
	var upper_k := 1.0 / maxf(0.0001,upper.length_squared())
	var lower_k := 1.0 / maxf(0.0001,lower.length_squared())
	var drop := -Vector2(LIGHT.x,LIGHT.y) * unit * 0.456
	var crossing: Vector4 = j.get("crossing_2d",Vector4.ZERO)
	var strike := Vector2(crossing.x,crossing.y) + drop*0.36
	var fall := 1.0 / (unit * unit * clampf(arm_k,0.8,1.3))
	var color := sk * Color(0.189,0.122,0.158)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	const LEVELS := [0.49,0.885,1.206,1.49,1.692,1.873,2.054,2.22,2.378,2.495]
	const ACROSS := [-0.99,-0.685,-0.354,0.0,0.354,0.685,0.99]
	for h:float in LEVELS:
		var left := _at(h,-1.0)
		var right := _at(h,1.0)
		var at := _at(h,0.0)
		var coverage := smoothstep(0.49,0.91,h) * (1.0 - smoothstep(2.13,2.495,h))
		for u:float in ACROSS:
			var pt := at.lerp(left if u < 0.0 else right,absf(u))
			var p := pt - drop
			var dist := p-sh
			var a := clampf(upper.dot(dist) * upper_k,0.0,1.0)
			var b := clampf(lower.dot(p-el) * lower_k,0.0,1.0)
			var humerus := (dist - a*upper).length_squared() * fall
			var radius := (p-el-b*lower).length_squared() * fall
			# A sombra do braço e a oclusão da axila têm alcances
			# distintos. A primeira segue a luz e a segunda o encaixe.
			var upper_occlusion := (1.0 - smoothstep(0.008,0.307,humerus)) * (0.457 - 0.112*a)
			var fore_occlusion := (1.0 - smoothstep(0.004,0.237,radius)) * 0.386
			var socket := pt - sh - upper * clampf(upper.dot(pt-sh) * upper_k,0.0,0.62)
			var cavity := (1.0 - smoothstep(0.028,0.213,socket.length_squared()*fall)) * 0.471
			var opacity := lerpf(maxf(upper_occlusion,fore_occlusion),0.653,cavity)
			if crossing.z > 0.0:
				var shade := 1.0 - smoothstep(0.046,0.614*crossing.w,pt.distance_squared_to(strike)*fall)
				opacity += (1.0-opacity)*0.664*shade*crossing.z
			opacity *= coverage * (1.0 - smoothstep(0.68,0.99,absf(u)))
			points.append(pt)
			colors.append(Color(color,opacity))
	_hand_grid(points,colors,ACROSS.size())


# Faixa de relevo na malha atual. Cada amostra recebe meia-luz, crista e
# cavidade. Os dois lados se apagam antes de tocar a silhueta.
func _fascicle(a: Vector2, bend: Vector2, b: Vector2, width: float, shade: Color, opacity: float) -> void:
	if _mute:
		return
	var points := PackedVector2Array()
	var tone := PackedColorArray()
	var warm := shade.lerp(Color("#FFE7CA"), 0.56)
	var shadow := shade * Color(0.23, 0.16, 0.18)
	for i in 7:
		var t := i / 6.0
		var q := a.lerp(bend, t).lerp(bend.lerp(b, t), t)
		var k := maxf(0.0,sin(t*PI))
		var lateral := (bend-a).lerp(b-bend, t).normalized().orthogonal()
		lateral.y *= 0.56
		lateral *= width * (0.31 + 0.69*k)
		var left := _at(q.y,-1.0)
		var right := _at(q.y,1.0)
		var broad := (right - left).length()
		var axis := right - left
		var beam := clampf(-lateral.normalized().x * axis.normalized().x * 0.39 + 0.65,0.36,1.0)
		for j in 5:
			var uv := q + lateral * float(j-2) * 0.5
			var visibility := k * (1.0 - smoothstep(0.74,0.98,absf(uv.x)))
			visibility *= smoothstep(3.0, 17.0, broad) * opacity
			points.append(_at(uv.y, clampf(uv.x,-0.994,0.994)))
			match j:
				1: tone.append(Color(warm, visibility * (0.53 + 0.15*sheen) * beam))
				3: tone.append(Color(shadow, visibility * 0.66))
				_: tone.append(Color(warm if j == 0 else shadow, 0.0))
	_hand_grid(points,tone,5)


# Feixes superficiais em coordenadas (largura, altura) da própria caixa
# torácica. As inserções acompanham a rotação e o braço levantado.
func _lateral_relief(sk: Color, turn: float, reach: float, lift: float, brace: float) -> void:
	var tone := _def() * (0.53 + 0.29*brace + 0.16 * absf(reach))
	var x := clampf(0.074 - 0.307*turn + 0.213*reach, -0.461, 0.493)
	var edge := x - 0.446
	var high := 1.16 + 0.081 * lift
	_fascicle(Vector2(x+0.19,0.699),Vector2(x-0.16,0.91),Vector2(edge,high+0.172),0.217,sk,tone*0.65)
	_fascicle(Vector2(edge,1.317),Vector2(edge-0.183,1.0),Vector2(edge-0.038,0.652),0.238,sk,tone*0.39)
	if not fem:
		var root := Vector2(edge+0.061,2.29+0.047*lift)
		var wing := Vector2(edge-0.248,1.709+0.193*lift)
		var pit := Vector2(x+0.138,1.837+0.194*lift)
		_fascicle(root,wing,pit,0.181,sk,tone*0.97)
		_fascicle(Vector2(edge-0.127,1.876),Vector2(edge-0.321,1.652),Vector2(x-0.132,0.849),0.268,sk,tone*0.791)
		for j in 3:
			var tip := Vector2(x + 0.402 - 0.094 * j, high + 0.452 - 0.142 * j)
			_fascicle(tip, tip - Vector2(0.204,0.209), tip - Vector2(0.476,0.237), 0.134, sk, tone*(0.55-0.07*j))


func _torso(j: Dictionary, sk: Color, tdir: Vector2, tn: Vector2, open: float, Uh: float) -> void:
	var hip: Vector2 = j["hip"]
	var is_ref := _clothed()
	var band_col := trim if kit_band or outfit != "" else shorts.darkened(0.23)
	var shoulder: Vector2 = j["na_sh"]
	var arm_axis: Vector2 = j["na_el"] - shoulder
	var raise_arm := smoothstep(-0.95, 0.65, arm_axis.dot(tdir) / Uh)
	var closing := smoothstep(0.0, 28.0, float(pose.get("spine", 0.0)))
	var pull := float(pose.get("strap", 0.0))
	var inhale := clampf(float(pose.get("rib",0.0)), -1.0, 1.0)
	var arm_reach := clampf(arm_axis.dot(tn) / Uh, -1.0, 1.0)
	var brace_k := clampf(0.575 * effort + 0.433 * guard_load + 0.3 * closing, 0.0, 1.0)
	var zc := [shorts, (Color("#0B0B0D") if outfit == "ref" else shirt.lightened(0.1)) if is_ref else band_col, sk, shorts.darkened(0.15), shirt]
	if not _load("tronco"):
		# Movimento relativo entre o sacro e os dois fêmures. O volume
		# desce na extensão e se desloca para trás ao flexionar a base.
		var left := ((j.nl_kn as Vector2) - hip).normalized()
		var right := ((j.fl_kn as Vector2) - hip).normalized()
		var tuck := smoothstep(-0.97, 0.37, 0.5 * (left + right).dot(tdir))
		var stride := clampf(0.56 * absf((left - right).dot(tn)), 0.0, 1.0)
		var squeeze := smoothstep(0.02, 0.42, 0.55 - (float(j.get("gy", INF)) - hip.y) / Uh)
		# O esterno acompanha o gradil costal. Projetamos a largura dos
		# ombros só uma vez no giro entre o perfil e os três quartos.
		var athlete := outfit == "" or outfit == "walk"
		var anatomy: Dictionary = face.get("anatomy", {})
		var depth := (0.499 if fem else 0.54) + 0.104 * (chest_k - 1.0)
		depth += 0.15 * (float(anatomy.get("ribs", 1.0)) - 1.0)
		depth += 0.117 * belly + 0.085 * absf(open) + 0.031 * open
		depth += 0.017 * inhale + 0.013 * brace_k
		if athlete:
			depth += 0.044 * _contour.bulk - 0.027 * _contour.taper
		if outfit == "walk":
			depth += 0.049 if walk_top >= 2 else 0.023
		var relief := 0.034 + 0.102 * (float(anatomy.get("pecs", 1.0)) - 1.0)
		if fem:
			# A compressão distribui a projeção sob o top, desde a faixa
			# elástica até a alça. O tecido sobe com o braço.
			relief = 0.036 + 0.044 * bust - 0.008 * raise_arm
		else:
			relief += 0.012 * brace_k - 0.01 * arm_reach
		var lift := 0.037 * raise_arm - 0.35 * pull if fem else 0.0
		var collar := 0.148 + 0.097 * absf(open)
		_begin()
		for row: Array in _tor_p:
			var y := float(row[0])
			var rib := smoothstep(0.4, 2.0, y)
			var broad := 1.0 if is_ref else 1.0 + (0.36 * absf(open) + 0.045 * float(pose.get("rib", 0))) * rib
			if outfit == "":
				# A caixa torácica, a cintura e a bacia mantêm volumes distintos durante o giro.
				var waist_t := smoothstep(0.38, 0.87, y) * (1.0 - smoothstep(0.87, 1.49, y))
				var lats := smoothstep(1.16, 1.94, y) * (1.0 - smoothstep(2.04, 2.51, y))
				# Em três quartos a largura já inclui os dorsais. Evitar
				# duplicar o relevo do peitoral na rotação do tronco.
				broad *= 1.0 - 0.096 * absf(open) * lats
				broad *= 1.0 + (0.057 * lats - 0.012 * waist_t) * (1.0 - 0.84 * belly)
				# Correção em perfil da mesma compressão da lombar da malha.
				var reserve := minf(.11, .036*absf(open) + .042*brace_k + .054*closing)
				broad *= 1.0 + reserve * waist_t
			var shift := 0.121 * (0.4 + open) * rib
			var center := hip + tdir * (y * Uh * torso_length / L_TORSO)
			var waist: Vector2 = j["waist"]
			var curve := waist - hip.lerp(j["neck"], 0.42)
			if outfit == "":
				curve = curve.slide(tdir).limit_length(.115 * hip.distance_to(j.neck))
			center += curve * sin(PI * clampf(y / L_TORSO, 0, 1))
			var fr := float(row[1]) * broad
			var bk := float(row[2]) * broad
			if not is_ref and y < 0.76:
				var root := 1.0 - smoothstep(0.018, 0.76, y)
				var underside := smoothstep(-0.30, 0.316, -y)
				# A bacia gira menos que os ombros. A superfície do tecido
				# conserva o apoio, mesmo quando a perna cobre todo o cós.
				bk *= 1.0 + root * (0.047 * stride + 0.048 * absf(open) - 0.068 * tuck * underside)
				fr *= 1.0 + root * (0.043 * absf(open) - 0.069 * tuck)
				center -= tn * (root * Uh * (tuck * 0.052 + 0.022 * stride) * (1.0 - 0.5 * underside))
				center += tdir * Uh * root * underside * (0.059 * tuck - 0.029 * stride)
				# Compressão no solo tem direção vertical no mundo.
				if squeeze > 0.0:
					center.y -= Uh * root * 0.092 * squeeze
			if is_ref:
				# A camisa repuxa no braço levantado e comprime na cintura.
				# O paletó tem ombreira e uma barra mais solta sobre o quadril.
				var jacket := outfit == "suit"
				var shoulder_cap := smoothstep(1.79, 2.29, y) * (1.0 - smoothstep(2.3, 2.56, y))
				var chest := smoothstep(1.14, 1.71, y) * (1.0 - smoothstep(1.93, 2.53, y))
				var cloth := smoothstep(0.42, 0.67, y) * (1.0 - smoothstep(0.75, 1.48, y))
				fr += (0.06 if jacket else 0.033) * cloth + 0.036 * chest
				bk += (0.12 if jacket else 0.066) * shoulder_cap + 0.047 * cloth
				bk += 0.036 * chest * (raise_arm + absf(open))
				shift += 0.038 * arm_axis.dot(tn) * shoulder_cap / Uh
			if outfit == "" or outfit == "ring":
				# A axila sobe com o braço, a parede do abdômen se comprime
				# com a flexão lombar. Mantemos os comprimentos do esqueleto.
				var cap := smoothstep(1.68, 2.34, y) * (1.0 - smoothstep(2.34, 2.56, y))
				var gut := smoothstep(0.38, 0.84, y) * (1.0 - smoothstep(0.84, 1.36, y))
				fr += 0.052 * gut * closing - 0.037 * cap * raise_arm
				bk += 0.026 * cap * raise_arm
				shift += 0.062 * cap * arm_axis.dot(tn) / Uh
				if outfit == "":
					# O serrátil acompanha a rotação das costelas. Na guarda
					# fechada o peitoral encurta e a escápula sobe pelo dorso.
					var brace := smoothstep(1.736, 2.17, y) * (1.0 - smoothstep(2.237, 2.55, y))
					var protract := arm_reach
					fr += 0.011 * smoothstep(0.45, 1.04, y)
					# O dorsal contorna a caixa torácica. O ombro desliza sobre
					# ela e o abdômen encurta com a coluna em flexão.
					var wall := smoothstep(0.54,1.17,y) * (1.0-smoothstep(1.44,1.74,y))
					var back := smoothstep(0.755,1.834,y) * (1.0-smoothstep(1.894,2.43,y))
					var scapula := smoothstep(1.34,1.866,y) * (1.0-smoothstep(1.928,2.365,y))
					var tension := 0.47 * raise_arm + 0.53 * maxf(0.0,protract)
					fr -= wall * (0.021 * brace_k + 0.021 * inhale)
					bk += 0.015 * brace * (raise_arm + protract)
					bk += back * (0.037 * raise_arm + 0.039 * brace_k - 0.023 * closing)
					# O dorsal afunila no flanco e abre atrás da axila.
					# A massa de pesos maiores preenche parte da concavidade.
					var hollow := smoothstep(0.544, 0.93, y) * (1.0 - smoothstep(0.939, 1.32, y))
					var taper := clampf(0.041 + 0.027 * _contour.tone - 0.034 * _contour.soft, 0.017, 0.072)
					bk += (0.53*back - hollow) * taper
					fr -= hollow * taper * 0.33
					bk += 0.017 * scapula * float(anatomy.get("lats",1.0))
					# O dorsal sustenta a parte inferior da escápula e afina
					# no encontro com o oblíquo. A guarda alta o alonga.
					var spread := smoothstep(0.96,1.64,y)*(1.0-smoothstep(1.85,2.26,y))
					bk += spread*(0.026 + 0.038*_contour.tone + 0.016*_contour.bulk)
					# Quando o braço se projeta a escápula gira em torno da
					# caixa torácica. O contorno perde espessura junto à coluna.
					bk += scapula * (0.037 * tension - 0.028 - 0.057 * raise_arm * maxf(0.0, protract))
					bk -= smoothstep(2.109,2.349,y) * (1.0 - smoothstep(2.349,2.53,y)) * 0.049
					center -= tdir * Uh * wall * closing * 0.063
					center += tdir * (Uh * brace * (0.037 * raise_arm - 0.021 * closing))
				if fem:
					var tension := smoothstep(1.33, 1.67, y) * (1.0 - smoothstep(1.93, 2.38, y))
					center += tdir * Uh * tension * (0.033 * raise_arm - pull * 0.38)
					if outfit == "ring":
						fr -= tension * (0.024 * raise_arm + pull * 0.31)
			if athlete and y > 0.76 and y < 2.56:
				# A borda anterior é relativa à coluna. Descontar o deslocamento
				# do eixo impede que o giro dos ombros infle a silhueta.
				var line := smoothstep(0.76, 1.43, y) * (1.0 - smoothstep(2.27, 2.56, y))
				var level := y - lift
				var sternum := depth + relief * smoothstep(1.21, 1.89, level)
				sternum -= collar * smoothstep(1.93, 2.51, level)
				# Curva da parede abdominal até a inserção inferior do
				# peitoral. Mantém a cintura e o cós na anatomia neutra.
				var midriff := smoothstep(0.8, 1.07, level) * (1.0 - smoothstep(1.128, 1.76, level))
				sternum -= midriff * (0.033 + 0.051 * _contour.tone) * (1.0 - _contour.soft)
				sternum += midriff * (0.119 * _contour.soft + 0.17 * (_contour.abdomen - 1.0))
				sternum -= midriff * brace_k * (0.019 + 0.013 * _contour.tone)
				fr = lerpf(fr, sternum - shift, line)
			center += tn * Uh * shift
			if y > 2.32 and outfit in ["", "ring"]:
				# A gola acompanha o mesmo eixo da base do pescoço. A parte
				# mais alta termina dentro da nuca, sem formar um degrau.
				var inset := smoothstep(2.32, 2.56, y)
				var width := neck_k * (0.85 if fem else 1.0)
				center = center.lerp(j["neck"], inset * 0.9)
				fr = lerpf(fr, 0.262 * width, inset)
				bk = lerpf(bk, 0.324 * width, inset)
			_row(center, tn, fr * Uh, bk * Uh, zc[int(row[3])], y)
		if athlete:
			_soften_flesh(0.651,2.443,0.67)
	_skin_turn = 0.25 - 1.3 * asin(clampf(open, -1.0, 1.0)) / TAU
	_emit("tronco", 1.0, 0.0, 1.0, 0, -1.0 if is_ref else clampf(1.48 - open * 1.35, 0.0, 3.0))
	if _ol <= 0.0 and outfit == "":
		if Uh >= 21.0 and not sculpt:
			_lateral_relief(sk,open,arm_reach,raise_arm,brace_k)
		if not _inks.is_empty():
			_torso_ink(open)
	if belt > 0.0 and not is_ref:
		_belt()
	if _ol > 0.0:
		return
	var lw := maxf(1.0, Uh * 0.04)
	if is_ref:
		_staff_fabric(Uh, tdir, tn)
		if duty == "medico":
			return
	if outfit == "suit":
		# Smoking: a camisa branca em V na frente, a lapela, a gravata-borboleta, os botões do
		# paletó e o lenço do bolso.
		var white := Color("#F1F0EC")
		var lapel := PackedVector2Array([_at(2.52, -0.18), _at(2.29, 0.13), _at(2.22, -0.08), _at(1.31, 0.73)])
		_cquad(lapel, shirt.lightened(0.14))
		_pl(lapel, Color(shirt.lightened(0.31), 0.57), maxf(0.84, Uh * 0.018))
		_cquad(PackedVector2Array([_at(2.53, 1.0), _at(2.53, 0.3), _at(1.42, 0.8), _at(1.42, 1.0)]), white)
		_ln(_at(2.52, 0.28), _at(1.4, 0.78), Color(shirt.lightened(0.25), 0.95), maxf(1.0, Uh * 0.06))
		_cquad(PackedVector2Array([_at(2.47, 0.2), _at(2.36, 0.56), _at(1.29, 0.84), _at(2.08, 0.10)]), shirt.lightened(0.11))
		_ln(_at(2.13, 0.09), _at(1.29, 0.84), Color(shirt.lightened(0.32), 0.7), Uh * 0.022)
		var bt := _at(2.34, 0.97)
		var bd := tdir * Uh * 0.09
		var bn := tn * Uh * 0.05
		if duty == "locutor":
			for sign_x in [-1.0, 1.0]:
				var side_x: Vector2 = bn * sign_x * 2.5
				_cquad(PackedVector2Array([bt + bd + side_x, bt + bd * 0.4, bt - bd * 0.4, bt - bd + side_x]), Color("#0C0C0E"))
			_ov(bt, bd * 0.68, bn, 8, Color("#263046"))
		else:
			var silk := trim if duty == "promotor" else Color("#39456A")
			_cquad(PackedVector2Array([_at(2.41, 0.71), _at(2.4, 0.99), _at(1.55, 0.99), _at(1.52, 0.77)]), silk)
			_ln(_at(2.29, 0.79), _at(1.62, 0.83), Color.WHITE.darkened(0.38), maxf(0.6, Uh * 0.015))
			_ov(_at(2.32, 0.88), bd, bn * 1.41, 10, silk.darkened(0.19))
		for q in 2:
			_ov(_at(1.25 - 0.3 * float(q), 0.93), tdir * Uh * 0.035, tn * Uh * 0.035, 6, Color("#2A2C33"))
		var pk := _at(1.98, 0.08)
		_cquad(PackedVector2Array([pk + tn * Uh * 0.14, pk + tn * Uh * 0.02 + tdir * Uh * 0.13, pk - tn * Uh * 0.08 + tdir * Uh * 0.06, pk - tn * Uh * 0.1]), trim)
		return
	if outfit == "polo":
		# Polo da equipe: gola e vista em `trim`, dois botões e o escudo no peito.
		_ln(_at(2.55, 0.25), _at(2.5, 1.0), trim, maxf(1.0, Uh * 0.09))
		_ln(_at(2.5, 0.88), _at(2.05, 0.9), Color(trim, 0.9), maxf(1.0, Uh * 0.05))
		for q in 2:
			_ov(_at(2.38 - 0.18 * float(q), 0.92), tdir * Uh * 0.03, tn * Uh * 0.03, 6, Color(trim.lightened(0.3), 0.9))
		var em := _at(2.02, 0.45)
		_cquad(PackedVector2Array([em + tdir * Uh * 0.13, em + tn * Uh * 0.11 + tdir * Uh * 0.05, em - tdir * Uh * 0.12, em - tn * Uh * 0.11 + tdir * Uh * 0.05]), trim)
		_ln(_at(0.62, -0.95), _at(0.62, 0.98), Color(shirt.darkened(0.25), 0.6), maxf(1.0, Uh * 0.04))
		return
	if outfit == "walk":
		_walk_torso(Uh, tdir, tn)
		return
	if is_ref:
		# Camisa do árbitro (1.56.0): gola de polo, a vista curta com dois botões, o distintivo da
		# comissão no peito, as dobras do pano preso na calça e a fivela do cinto.
		var lite := shirt.lightened(0.2)
		var dark := shirt.darkened(0.6)
		_ln(_at(2.57, 0.05), _at(2.5, 1.0), Color(lite, 0.95), maxf(1.0, Uh * 0.1))
		_ln(_at(2.47, 0.62), _at(2.36, 0.97), Color(lite.lightened(0.08), 0.8), maxf(1.0, Uh * 0.05))
		_ln(_at(2.42, 0.92), _at(1.86, 0.93), Color(lite, 0.55), lw)
		for q in 2:
			_ov(_at(2.3 - 0.22 * float(q), 0.9), tdir * Uh * 0.03, tn * Uh * 0.03, 6, Color(lite.lightened(0.25), 0.9))
		var bd := _at(2.02, 0.5)
		var bx := tn * Uh
		var by := tdir * Uh
		_cquad(PackedVector2Array([bd + by * 0.1 - bx * 0.08, bd + by * 0.1 + bx * 0.08, bd - by * 0.04 + bx * 0.08, bd - by * 0.04 - bx * 0.08]), Color("#A9AEB7"))
		_cquad(PackedVector2Array([bd - by * 0.04 - bx * 0.08, bd - by * 0.04 + bx * 0.08, bd - by * 0.13, bd - by * 0.13]), Color("#A9AEB7"))
		_ln(bd + by * 0.05 - bx * 0.07, bd + by * 0.05 + bx * 0.07, Color("#C8102E"), maxf(1.0, Uh * 0.035))
		_soft(PackedVector2Array([_at(0.58, 0.72), _at(0.86, 0.5), _at(1.12, 0.6)]), Color(dark, 0.5), Uh * 0.06, _at(0.86, -0.2))
		_soft(PackedVector2Array([_at(0.58, -0.2), _at(0.82, -0.05), _at(1.0, -0.25)]), Color(dark, 0.4), Uh * 0.05, _at(0.8, 0.5))
		_soft(PackedVector2Array([_at(1.4, -0.9), _at(1.75, -0.7), _at(2.1, -0.85)]), Color(dark, 0.3), Uh * 0.06, _at(1.7, 0.3))
		_ov(_at(0.43, 0.86), tdir * Uh * 0.065, tn * Uh * 0.08, 6, Color("#9EA2AA"))
		_ov(_at(0.43, 0.86), tdir * Uh * 0.03, tn * Uh * 0.04, 6, Color("#2A2C31"))
		return
	var def := _def()
	var uc := 0.92 - 0.75 * open
	if outfit == "ring":
		# Conjunto da assistente de round. A tensão das alças se distribui
		# pelo recorte lateral. Os dois acabamentos acompanham a passada.
		var band := Color(trim, 0.95)
		var bw := maxf(1.0, Uh * 0.055)
		if Uh > 18.0:
			_fabric_grain(1.64, 2.19, 0.42)
		var return_light := Color(shorts.lightened(0.49), 0.34)
		var binding := Color(shorts.darkened(0.68), 0.58)
		_glow(_at(1.99, 0.47), tn * Uh * 0.31, tdir * Uh * 0.18, return_light)
		_cquad(PackedVector2Array([_at(2.18, -0.95), _at(2.18, -0.3), _at(1.68, -0.11), _at(1.68, -0.94)]), Color(binding, 0.42))
		var curve := PackedVector2Array([_at(2.19, -0.29), _at(1.94, -0.19 + pull), _at(1.68, -0.10)])
		_soft(curve, binding, Uh * 0.11, _at(1.82, -0.9))
		_pl(curve, Color(trim, 0.81), bw * 0.61)
		var bust_seam := PackedVector2Array([_at(1.86,-0.16), _at(1.785 + pull,0.36), _at(1.891,0.87)])
		_soft(bust_seam, Color(binding,0.39), Uh * 0.107, _at(1.72,0.37))
		var across := PackedVector2Array([_at(2.15,-0.89), _at(2.10,-0.26), _at(2.16,0.26), _at(2.11,0.81)])
		if kit_pattern == 1:
			_pl(across, band, bw * 0.78)
		elif kit_pattern == 2:
			_pl(curve, band, bw * 1.52)
		for side: float in [-1.0, 1.0]:
			var attach := 0.59 if kit_pattern == 0 else 0.48
			var strap := PackedVector2Array([_at(2.16, side * attach), _at(2.34, side * 0.54 + pull), _at(2.435 + 0.014 * raise_arm, side * 0.48)])
			_pl(strap, _tone(shorts, 0.87), bw * (3.07 if kit_pattern == 0 else 2.34))
			_pl(strap, return_light, bw * 1.39)
			_pl(strap, band if kit_pattern == 2 else Color(binding, 0.41), bw * 0.38)
		_glow(_at(1.86,-0.52), tdir * Uh * 0.26, tn * Uh * 0.18, binding)
		_glow(_at(0.16,-0.58), tdir * Uh * 0.18, tn * Uh * 0.18, return_light)
		_ln(_at(1.73, -0.93), _at(1.73, 0.93), binding, bw * 0.46)
		_ln(_at(1.67, -0.98), _at(1.67, 0.98), band, bw)
		_ln(_at(0.35, -0.98), _at(0.35, 0.98), band, bw)
		var lc := _at(1.93, clampf(uc - 0.35, -0.6, 0.75))
		_cquad(PackedVector2Array([lc + tdir * Uh * 0.11, lc + tn * Uh * 0.13, lc - tdir * Uh * 0.11, lc - tn * Uh * 0.13]), Color(trim, 0.9))
		# Pesponto do cós, que permanece visível acima do recorte da coxa.
		_ln(_at(0.281,-0.94), _at(0.281,0.95), binding, bw * 0.39)
	else:
		_waist_fabric(Uh, tn, tdir, open)
	if fem and outfit != "ring":
		# Tecido de compressão. As alças sobem para o acrômio quando o
		# braço sobe e cedem com um pequeno atraso ao recolher a mão.
		var rear_pull := float(pose.get("strap_rear", pull))
		var band_lift := float(pose.get("band_pull", 0.0))
		var seam := 0.16 + pull * 0.57 - rear_pull * 0.48
		var shear := pull - rear_pull
		var brace := _tone(shorts.darkened(0.15), 0.9)
		var binding := Color(brace.darkened(0.69), 0.66)
		var thread := maxf(0.56, Uh * 0.012)
		var tension := 0.62 + raise_arm * 0.28
		var highlight := Color(brace.lightened(0.52), 0.32 * tension)
		_cquad(PackedVector2Array([_at(2.18, -0.92), _at(2.18, -0.33), _at(1.52, seam), _at(1.52, -0.94)]), Color("#0B0E18", 0.37))
		var top_axis := _at(1.87, 0.77) - _at(1.87, -0.77)
		_glow(_at(2.025, 0.28), top_axis * 0.45, tdir * (Uh * 0.139), Color(highlight, 0.16 * tension))
		_soft(PackedVector2Array([_at(1.70, -0.68), _at(1.637 + pull, 0.29), _at(1.647, 0.86)]),
			Color(binding, tension * 0.32), Uh * 0.085, _at(1.55, 0.24))
		_soft(PackedVector2Array([_at(1.5, -0.89), _at(1.5, 0.0), _at(1.5, 0.89)]), Color(binding, 0.29), Uh * 0.09, _at(1.34, 0.04))
		if kit_band:
			# A borda continua dentro da malha mesmo se as duas alças
			# receberem impulsos opostos na disputa de pegada.
			var rear_band := clampf(1.55 + band_lift - 0.16 * shear, 1.535, 1.589)
			var front_band := clampf(1.55 + band_lift + 0.16 * shear, 1.535, 1.589)
			var elastic := PackedVector2Array([_at(1.55, -0.98), _at(rear_band, -0.37),
				_at(front_band, 0.37), _at(1.55, 0.98)])
			_pl(elastic, Color(trim, 0.9), maxf(0.8, Uh * 0.066))
		if kit_stripe:
			_ln(_at(2.16, -0.28), _at(1.58, seam), Color(trim, 0.87), maxf(0.65, Uh * 0.043))
		for sgn: float in [-1.0, 1.0]:
			# A cava da frente abre junto à axila e a alça contorna o
			# trapézio. De costas, o braço próximo encobre a outra alça.
			var base := _at(2.177, sgn * 0.45)
			var tension_arm := pull if sgn > 0.0 else rear_pull
			var mid := _at(2.30 + 0.56 * tension_arm, sgn * (0.48 - 0.04 * raise_arm) + tension_arm)
			var top := _at(2.41 + 0.019 * raise_arm, sgn * 0.41)
			var inner := _at(2.462 + 0.023 * raise_arm, sgn * 0.24)
			var crown := _at(2.477 + 0.023 * raise_arm, 0.0)
			var strap := PackedVector2Array([base, mid, top, inner, crown])
			_pl(strap, brace, maxf(1.6, Uh * 0.114))
			_pl(strap, highlight, maxf(0.74, Uh * 0.059))
			_cquad(PackedVector2Array([base, mid, _at(2.216, sgn * 0.73), _at(2.18, sgn * 0.94)]), brace)
			_pl(PackedVector2Array([top, mid, _at(2.216, sgn * 0.73), _at(2.18, sgn * 0.94)]), binding, thread)
		# A junção arredondada cobre o encontro das costuras no alto.
		_ov(_at(2.477 + 0.023 * raise_arm, 0.0), tn * Uh * 0.076, tdir * Uh * 0.056, 10, brace)
		_pl(PackedVector2Array([_at(1.61, -0.9), _at(1.61 + band_lift, 0.0), _at(1.61, 0.94)]), highlight, thread)
		if absf(shear) > 0.002:
			var along := 1.0 if shear > 0.0 else -1.0
			var crease := PackedVector2Array([_at(2.18, 0.54 * along), _at(1.98 + band_lift, 0.41 * along),
				_at(1.66 + band_lift, -0.17 * along)])
			_soft(crease, Color(binding, minf(0.45, absf(shear) * 4.1)), Uh * 0.076, _at(1.72, 0.73 * along))
		if Uh > 18.0:
			_fabric_grain(1.50, 2.19, 0.48)
	# Musculatura em sombra e luz suaves (nada de risco): cada divisa escurece para o lado de baixo
	# do músculo e a barriga dele pega luz.
	_mute = sculpt and outfit == ""
	var mc := Color(sk.r * 0.36, sk.g * 0.27, sk.b * 0.3, 0.46 * def)
	var soft := Color(mc, mc.a * 0.55)
	var hl := Color(_tone(sk, 1.3), 0.2 + 0.12 * def + 0.16 * sheen)
	_rim(0.62, 2.42, 0.42 + 0.2 * sheen, Uh * 0.09)
	var mx := tn * Uh
	var my := tdir * Uh
	if outfit == "":
		# As fibras do trapézio convergem no ombro. O sulco entre o
		# deltoide e o peito acompanha a rotação do braço.
		var socket := clampf((shoulder - (j["sh"] as Vector2)).dot(tn) / Uh, -0.41, 0.41)
		var ridge := clampf(socket + 0.29, -0.42, 0.70)
		_glow(_at(2.40, socket - 0.26), mx * 0.24, my * 0.15, Color(hl, 0.183 * def))
		if not fem:
			_soft(PackedVector2Array([_at(2.51, socket), _at(2.32, ridge + 0.05), _at(2.05, ridge - 0.13)]),
				Color(mc, 0.84 * mc.a), Uh * 0.126, _at(2.19, socket - 0.22))
			# A escápula desliza à volta do gradil costal. A margem
			# inferior da axila converge no grande dorsal.
			var blade_u := -0.472 + 0.139 * arm_reach - 0.06 * open
			var collect := 1.0 - smoothstep(-0.04,0.74,open)
			var armpit := _at(1.867 + 0.169 * raise_arm,blade_u+0.341)
			# O ângulo inferior avança sobre as costelas ao projetar o
			# ombro. A sombra acompanha a borda medial da escápula.
			var low := _at(1.588 + 0.173 * raise_arm, blade_u + 0.181 * arm_reach)
			var blade_tip := _at(2.147 + 0.073 * raise_arm, blade_u - 0.19 - 0.07 * collect)
			var spine := low.lerp(blade_tip, 0.62)
			var sweep := blade_tip - low
			_glow(spine, sweep * 0.847, sweep.orthogonal() * 0.252, Color(mc,mc.a * (0.52 + 0.42 * collect)))
			_glow(armpit,mx * 0.275 + my * 0.07,my * 0.342,Color(mc,0.14 + 0.155 * (1.0 - raise_arm)))
		# Tecido sobre o gradil costal. As áreas claras variam com a
		# inspiração e a compressão e desaparecem na borda do top.
		var roll := clampf(open, -0.82,0.82)
		# A escápula avança no golpe. Na volta, a contração do
		# grande dorsal se aproxima da axila, acompanhando o cotovelo.
		var reach_load := float(pose.get("push_na", 0.0))
		var rowing := float(pose.get("flex_na", 0.0))
		var oblique := 0.064 + roll * 0.22 + 0.091 * reach_load
		var ribs := 1.283 + 0.073 * inhale - 0.107 * closing + 0.054 * reach_load
		var core := def * (0.67 + 0.31 * brace_k + 0.29 * reach_load + 0.13 * rowing)
		if Uh > 13.0:
			_muscle_plane(sk,0.977 - 0.04 * closing,oblique,0.383,0.498,-0.24,core)
			_muscle_plane(sk,minf(ribs,1.255) if fem else ribs,0.292 - 0.19 * roll,0.211 if fem else 0.32,0.488,-0.29,core*(0.59 + 0.24*raise_arm))
			if Uh > 18.0:
				var waist := _at(0.713,oblique - 0.312)
				var flank := _at(1.241 - 0.071 * closing, oblique + 0.173)
				_muscle_relief(flank,waist,Uh * 0.183,sk,0.197 + 0.674 * core)
			if not fem:
				var blade := -0.435 + 0.237 * arm_reach + 0.109 * reach_load - 0.083 * rowing
				var back := 1.0 - smoothstep(0.03,0.76,open)
				var dorsal := -0.521 + 0.106 * roll
				_muscle_plane(sk,1.548 + 0.057*raise_arm + 0.105*rowing,dorsal,0.737,0.496,0.206,def * (0.591+0.395*back+0.56*rowing))
				_muscle_plane(sk,2.032 + 0.136*raise_arm,blade,0.373,0.441,-0.208,def * (0.58+0.63*back+0.51*reach_load))
				_muscle_plane(sk,2.018 + 0.055 * inhale,clampf(uc-0.546,-0.34,0.55),0.247,0.624,-0.17,def * (0.38 + 0.35*brace_k))
				var pit := _at(1.979 + 0.066 * raise_arm, 0.03+0.219*arm_reach)
				_glow(pit,mx*0.286,my*0.389,Color(sk.darkened(0.77),0.19+0.18*(1.0-raise_arm)))
				# As digitações do serrátil acompanham a escápula na
				# extensão. Os arcos descem e se aproximam ao recolher o braço.
				if Uh > 20.0:
					# A escápula destaca o plano do dorsal da curvatura
					# das costelas enquanto o ombro avança sobre o tórax.
					var behind := _at(1.967 + 0.16*raise_arm,blade - 0.112)
					var across := _at(1.55 + 0.142*raise_arm,blade + 0.264)
					var lower_back := _at(0.935,dorsal + 0.063)
					var shape := 0.198 + def * (0.48 + 0.394*back + 0.226*reach_load)
					_muscle_relief(behind,across,Uh * 0.203,sk,shape)
					_muscle_relief(across,lower_back,Uh * 0.208,sk,shape*0.864)
					var effort_k := clampf(core * (0.17 + 0.64 * raise_arm + 0.47 * reach_load),0.0,1.0)
					var shadow := Color(sk.darkened(0.644),effort_k * 0.334)
					var light := Color(sk.lightened(0.282),effort_k * 0.257)
					for index in 3:
						var u := oblique + 0.161 - 0.074 * index
						var h := ribs + 0.35 - 0.135 * index
						var start := _at(h, u + 0.24)
						var hook := _at(h-0.092, u + 0.053)
						var tip := _at(h+0.013, u-0.299)
						_soft(PackedVector2Array([start,hook,tip]),shadow,Uh*0.094,hook-my)
						_glow(hook+my*0.048,(tip-start)*0.48,my*0.066,light)
	if not fem and uc < 1.12:
		# A inserção externa do peitoral acompanha o úmero. A margem
		# inferior cruza o tórax em plano raso até o esterno.
		var pu := clampf(uc - 0.45, -0.6, 0.7)
		var axilla := 1.90 + 0.176 * raise_arm
		var fold := Color(mc, mc.a * (0.38 + 0.23 * brace_k))
		_soft(PackedVector2Array([_at(1.796, minf(uc, 0.97)), _at(1.776, uc - 0.30),
			_at(1.816, uc - 0.62), _at(axilla, maxf(-0.92, uc - 0.92))]), fold, Uh * 0.116, _at(1.33, pu))
		if uc < 0.9:
			_soft(PackedVector2Array([_at(1.796, uc), _at(1.786, minf(0.97, uc + 0.28)),
				_at(1.84, minf(1.0, uc + 0.5))]), fold, Uh * 0.092, _at(1.36, uc + 0.25))
		_glow(_at(2.064, pu), mx * 0.33, my * 0.122, Color(hl, 0.46 * hl.a))
	if uc < 0.97:
		# Linha do meio, gomos e umbigo.
		var mid := PackedVector2Array([_at(1.74, uc), _at(1.2, uc), _at(0.62, uc * 0.98)])
		_soft(mid, soft, Uh * 0.09, _at(1.2, uc - 1.0))
		_soft(mid, soft, Uh * 0.09, _at(1.2, uc + 1.0))
		if belly < 0.3:
			var ab := Color(mc, mc.a * (0.193 + 0.181 * brace_k))
			var ah := Color(hl, hl.a * 0.48 * (1.0 - belly * 3.0))
			for rest: float in [1.42, 1.16, 0.9]:
				var y := rest - 0.126 * closing * (rest - 0.64) + 0.034 * inhale
				_soft(PackedVector2Array([_at(y + 0.01, maxf(-0.3, uc - 0.3)), _at(y - 0.015, uc - 0.16), _at(y, uc - 0.03)]), ab, Uh * 0.1, _at(y - 0.5, uc - 0.15))
				_glow(_at(y + 0.14, uc - 0.15), mx * 0.085, my * 0.1, ah, 8)
				if uc < 0.88:
					_soft(PackedVector2Array([_at(y, uc + 0.03), _at(y - 0.015, uc + 0.15), _at(y + 0.01, minf(0.96, uc + 0.28))]), Color(ab, ab.a * 0.8), Uh * 0.1, _at(y - 0.5, uc + 0.15))
					_glow(_at(y + 0.14, minf(0.9, uc + 0.14)), mx * 0.07, my * 0.1, Color(ah, ah.a * 0.7), 8)
			_glow(_at(0.76, uc - 0.14), mx * 0.085, my * 0.1, Color(ah, ah.a * 0.7), 8)
		_glow(_at(0.72, uc * 0.98), mx * 0.045, my * 0.06, Color(mc, minf(0.7, mc.a * 1.5)), 8)
		# Clavícula.
		_soft(PackedVector2Array([_at(2.37, minf(0.9, uc)), _at(2.4, uc - 0.25), _at(2.45, uc - 0.52)]), soft, Uh * 0.1, _at(2.0, uc - 0.25))
	# Oblíquo e costelas (serrátil).
	var ou := clampf(uc - 0.4, -0.85, 0.9)
	var flank := _at(0.683,clampf(ou + 0.143,-0.76,0.85)) - _at(1.377,ou - 0.04)
	_glow(_at(1.039,ou), flank * 0.68, mx * 0.162, Color(soft,soft.a * 0.88))
	if outfit == "" and uc < 0.97 and belly < 0.3 and not fem:
		_muscle_plane(sk,1.411+0.034*inhale,ou-0.175,0.234,0.302,0.129,def*0.46)
	_mute = false
	if body_hair > 0.05 and uc < 1.0 and not fem:
		# 1.60: pelo no peito e a trilha até o umbigo em quem tem (o mesmo sorteio do retrato): os
		# corpos deixam de ser todos lisos.
		var hcol := Color(beard.darkened(0.15), 0.3 * body_hair)
		var hu := clampf(uc - 0.12, -0.8, 0.8)
		_glow(_at(2.02, hu), tn * Uh * 0.24, tdir * Uh * 0.2, hcol, 10)
		_glow(_at(1.9, clampf(hu - 0.3, -0.8, 0.8)), tn * Uh * 0.14, tdir * Uh * 0.14, Color(hcol, hcol.a * 0.7), 8)
		_soft(PackedVector2Array([_at(1.72, hu), _at(1.25, hu), _at(0.72, hu)]), Color(hcol, hcol.a * 0.9), Uh * (0.05 + 0.04 * body_hair), _at(1.2, hu))
	if outfit == "" and sheen > 0.045:
		_mute = sculpt
		_wet_skin(clampf(1.48 - open * 1.35, 0.0, 3.0), Uh, 1.0)
		if not fem:
			_skin_glint(2.078,clampf(uc-0.44,-0.33,0.43),0.127,0.46,Uh,0.817)
			_skin_glint(1.913,-0.486+0.15*raise_arm,0.205,0.287,Uh,0.661)
			_runoff(2.21, -0.22, 0.27, Uh, 0.016, 0.86)
			_runoff(2.11, 0.33, 0.81, Uh, 0.015, 0.94)
			_runoff(1.93, -0.62, 0.53, Uh, 0.011, 0.76)
			_runoff(1.63, -0.21, 0.01, Uh, 0.014, 0.86)
		_skin_glint(1.157,0.142-0.107*open,0.241,0.198,Uh,0.603)
		_runoff(1.16, -0.32, 0.72, Uh, 0.012, 0.85)
		_runoff(1.12, 0.52, 0.11, Uh, 0.015, 0.75)
		_runoff(0.82, 0.11, 0.9, Uh, 0.01, 0.63)
		_mute = false
	if outfit == "" and Uh > 17.0:
		_arm_occlusion(j,Uh,sk)
	if body_dmg > 0.047 and _damage_alpha > 0.0:
		# O flanco acompanha a rotação das costelas e sai de vista no giro.
		var side_view := 1.0 - smoothstep(0.99, 1.58, uc)
		if side_view > 0.01:
			_skin_contusion(RIBS, body_dmg, 1.234, clampf(uc - 0.503, -0.54, 0.63), Uh, side_view)
	if not pressure_2d.is_empty() and outfit == "" and _damage_alpha > 0.0:
		_pressure_mark(RIBS, 1.0 - smoothstep(1.03, 1.47, uc))
	if wear.prints.is_empty() and smear > 0.05 and _damage_alpha > 0.0 and AppSettings.injuries == 0 and uc < 1.05:
		# Sangue do outro: borrões que escorrem no peito e na barriga (mais escuros onde secou).
		var sa := clampf(smear, 0.0, 1.0) * _damage_alpha
		var su := clampf(uc - 0.15, -0.8, 0.8)
		_glow(_at(2.05, su), tn * Uh * 0.15, tdir * Uh * 0.11, Color(0.45, 0.03, 0.045, 0.5 * sa), 8)
		_soft(PackedVector2Array([_at(2.05, su), _at(1.75, su + 0.06), _at(1.45, su + 0.02)]), Color(0.42, 0.03, 0.045, 0.45 * sa), Uh * 0.05, _at(1.75, su))
		if smear > 0.3:
			var sb := clampf(uc - 0.45, -0.8, 0.8)
			_glow(_at(1.35, sb), tn * Uh * 0.12, tdir * Uh * 0.17, Color(0.36, 0.025, 0.04, 0.45 * sa), 8)
		if smear > 0.6:
			_glow(_at(0.85, clampf(uc - 0.2, -0.8, 0.8)), tn * Uh * 0.1, tdir * Uh * 0.07, Color(0.33, 0.02, 0.035, 0.4 * sa), 8)
	if uc > 1.05 and not (sculpt and outfit == ""):
		# De costas para a câmera: dorsal, escápula, trapézio e o sulco da coluna.
		var back_view := smoothstep(1.05,1.573,uc)
		var spine := -0.904 + 0.36 * back_view
		var scap := _at(1.846 + 0.117 * raise_arm,spine + 0.26)
		var waist_shadow := _at(0.87,spine * 0.83)
		_soft(PackedVector2Array([_at(2.28,spine),_at(1.74,spine-0.024),waist_shadow]),
			Color(mc,mc.a*(0.39 + 0.41*back_view)),Uh*0.121,_at(1.45,0.0))
		_glow(scap,mx*0.21-my*0.053,my*0.302,Color(hl,hl.a*0.461))
		_glow(scap.lerp(waist_shadow,0.59),mx*0.196,my*0.378,Color(hl,hl.a*0.446))
		_glow(_at(2.334,spine*0.68),mx*0.196,my*0.13,Color(hl,hl.a*0.564),8)
	if outfit == "" and _damage_alpha > 0.0:
		_draw_welts(BodyWear.TRUNK, clampf(uc - 0.503, -0.5, 0.5), Uh, 1.0 - smoothstep(1.05, 1.62, uc))
		if AppSettings.injuries == 0:
			_trunk_blood(uc, Uh)
			for i in wear.prints.size():
				var mark := wear.prints[i]
				var exposed := mark.x*cos(uc) + mark.z*sin(uc)
				if exposed < .02:
					continue
				var level := clampf(1.315 + mark.y,.59,1.24 if fem else 2.32)
				var side := clampf(mark.x*sin(uc) - mark.z*cos(uc),-.84,.84)
				var age := wear.print_ages[i]
				var size := sqrt(mark.w)
				var color := Color("#96121a").lerp(Color("#500f12"),smoothstep(2.,12.+38.*size,age))
				color.a = smoothstep(.001,.08,mark.w) * smoothstep(0.,.28,exposed)
				var width := Uh * (.024 + .104*size)
				var center := _at(level,side)
				var wet := 1. - smoothstep(1., 10. + 38. * size, age)
				var angle := mark.y * 41. + mark.z
				var diagonal := tn + tdir * (.26 + .21 * sin(angle))
				_glow(center, diagonal * width * 1.51, tdir * width, Color(color, .51 * color.a), 10)
				_glow(center, diagonal * width, tdir * width * .81, color, 8)
				# O líquido deslocado pelo contato deixa bordas em estrias.
				if width > 1.6 and _skin_detail >= SkinQuality.BALANCED:
					for liquid_side in [-1., 1.]:
						var rim := center + tdir * width * (.65 * float(liquid_side))
						_glow(rim, diagonal * width * (1.1 + .44 * cos(angle + liquid_side)), tdir * width * .21, Color(color, .58 * color.a), 6)
					_glow(center + tdir * width * .21, tn * width * .33, tdir * width * .12, Color(1.,.76,.63,.48 * color.a * wet), 6)
				var run := wear.print_runs[i]
				if run != Vector4.ZERO:
					var curve := PackedVector2Array([center])
					for offset in [Vector2(run.x, run.y), Vector2(run.z, run.w)]:
						var turn := float(offset.x) / 1.34
						var curve_side := side * cos(turn) - exposed * sin(turn)
						var point := _at(clampf(level + offset.y / 2.10, .46, 1.24 if fem else 2.32),clampf(curve_side,-.93,.93))
						if curve[-1].distance_squared_to(point) > .01:
							curve.append(point)
					if curve.size() >= 2:
						var radius := maxf(.57, width * .21)
						_soft(curve, color, radius, center + tn)
						_glow(curve[-1], tn * radius * 1.36, tdir * radius * 1.74, color, 8)
						_glow(curve[-1] + tn * radius * .35,tn * radius * .49,tdir * radius * .56,Color(1.,.75,.69,.73 * color.a * wet),6)


## Cada marca nasce vermelha no lugar do golpe, escurece aos poucos e ganha
## pontos de sangue preso onde a pele foi castigada mais de uma vez.
func _draw_welts(zone: int, shift: float, unit: float, visibility: float) -> void:
	if visibility <= 0.01 or wear.welts.is_empty():
		return
	for i in wear.welts.size():
		var w := wear.welts[i]
		if int(w.x) != zone or w.w < 0.03:
			continue
		var power := minf(1.0, w.w * 1.25)
		var old := wear.settled(i) * smoothstep(0.24, 0.62, w.w)
		var seed_x := w.y * 17.3 + w.z * 9.1 + float(int(face.get("texture_seed", 0)) % 53)
		var u := clampf(w.z + shift, -0.80, 0.80)
		var level := w.y
		if zone == BodyWear.TRUNK and fem:
			level = minf(level, 1.24)
		var center := _at(level, u)
		var across := (_at(level, minf(0.96, u + 0.3)) - _at(level, maxf(-0.96, u - 0.3))) * 0.5
		var along := (_at(level + 0.13, u) - _at(level - 0.13, u)) * (1.0 if zone == BodyWear.TRUNK else 1.45)
		# A canela e o punho deixam uma faixa inclinada, não um círculo.
		var slant := along * (0.34 + 0.2 * sin(seed_x)) * (1.0 if w.z > 0.0 else -1.0)
		var size := 0.72 + 0.46 * power
		var a := visibility * _damage_alpha * smoothstep(0.03, 0.42, w.w)
		var red := _bruise_color(skin, 0.02 + 0.30 * old)
		var core := _bruise_color(skin, 0.22 + 0.66 * old)
		_glow(center, (across * 1.28 + slant) * size, along * 1.18 * size, Color(red, 0.62 * a))
		_glow(center + slant * 0.22, (across * 0.80 + slant * 0.7) * size, along * 0.70 * size, Color(core, (0.42 + 0.38 * power) * a))
		if old < 0.5:
			# Impressão clara do contato no meio do vergão ainda fresco.
			_glow(center - slant * 0.18, (across * 0.42 + slant * 0.4) * size, along * 0.28 * size, Color(skin.lightened(0.22), 0.34 * a * (1.0 - old * 2.0)))
		if unit < 26.0 or _skin_detail < SkinQuality.BALANCED:
			continue
		var dark := _bruise_color(skin, 0.72 + 0.25 * old)
		for n in 7:
			var sx := sin(seed_x + n * 5.13)
			var sy := cos(seed_x * 1.7 + n * 3.77)
			_glow(center + across * 0.86 * sx * size + along * 0.84 * sy * size, across * (0.13 + 0.08 * sy) * size, along * (0.11 + 0.07 * sx) * size,
				Color(dark, a * power * (0.30 + 0.20 * sx)), 8)


## Do queixo ao cós. O pescoço recebe primeiro, o peito depois. A posição de
## cada filete é do atleta e não muda com a câmera nem ao rever o lance.
func _trunk_blood(uc: float, unit: float) -> void:
	var level := wear.blood
	if level.x <= 0.02 and level.w <= 0.02:
		return
	var view := 1.0 - smoothstep(1.12, 1.66, uc)
	if view <= 0.01:
		return
	var phase := float(int(face.get("texture_seed", 0)) % 41)
	var front := clampf(uc - 0.06, -0.72, 0.78)
	var wet := Color(0.35, 0.014, 0.022, 0.86 * view)
	var film := Color(0.34, 0.018, 0.024, view)
	if level.x > 0.02:
		_glow(_at(2.40, front), _at(2.40, minf(0.95, front + 0.36)) - _at(2.40, front), _at(2.56, front) - _at(2.28, front), Color(film, 0.50 * level.x * view))
	for i in 5:
		var gate := smoothstep(0.07 + 0.16 * i, 0.34 + 0.16 * i, level.x)
		if gate <= 0.0:
			continue
		var lane := clampf(front + [0.02, -0.24, 0.17, -0.41, 0.30][i] + 0.05 * sin(phase + i * 2.3), -0.88, 0.90)
		# O comprimento segue o que já desceu até o peito.
		var reach: float = (0.20 + 0.16 * gate) + level.y * [1.62, 1.18, 0.86, 0.62, 1.34][i]
		if fem:
			reach = minf(reach, 0.46)
		var steps := clampi(ceili(reach * 9.0), 3, 16)
		var path := PackedVector2Array()
		for n in steps + 1:
			var t := float(n) / steps
			var h: float = 2.47 - reach * t
			# Contorna o peitoral, entra no sulco do meio e volta ao abdome.
			var pec := smoothstep(2.15, 1.86, h) * (1.0 - smoothstep(1.80, 1.45, h))
			var x := lane + 0.035 * sin(h * 7.1 + phase + i) + 0.016 * sin(h * 19.0 + i * 3.1)
			x = lerpf(x, front, 0.34 * pec)
			path.append(_at(h, clampf(x, -0.93, 0.93)))
		var width: float = unit * (0.030 + 0.026 * level.x) * [1.0, 0.72, 0.82, 0.58, 0.66][i]
		var tint := Color(wet.lerp(Color(0.25, 0.020, 0.022), 0.45 * float(i % 3)), wet.a * gate)
		if unit > 22.0 and _skin_detail >= SkinQuality.BALANCED:
			_blood_film(path, width * 1.5, clampf(bleed * 1.8, 0.0, 1.0), phase + i * 1.7, tint, unit * 0.5)
		else:
			_pl(path, tint, maxf(0.7, width))
	if level.y > 0.12:
		# Película esfregada pela guarda e diluída pelo suor.
		var amount := smoothstep(0.12, 0.8, level.y) * view
		for i in 4:
			var h: float = [2.08, 1.82, 1.50, 1.16][i]
			var x := clampf(front + [0.06, -0.30, 0.12, -0.10][i], -0.72, 0.76)
			var broad := _at(h, minf(0.96, x + 0.34)) - _at(h, maxf(-0.96, x - 0.34))
			_glow(_at(h, x), broad * 0.5, (_at(h + 0.17, x) - _at(h - 0.17, x)) * 0.62, Color(0.45, 0.026, 0.030, amount * (0.32 - 0.045 * i)))
	_speckle(level.w * view, 0.75, 2.36, front, unit, phase)


## Gotas soltas que grudaram na pele, sempre nos mesmos pontos.
func _speckle(amount: float, low: float, high: float, front: float, unit: float, phase: float) -> void:
	if amount <= 0.03:
		return
	var count := int(26.0 * amount) + 2
	if _skin_detail < SkinQuality.BALANCED:
		count = count >> 1
	for i in count:
		var a := fposmod(sin(phase + i * 12.9898) * 43758.547, 1.0)
		var b := fposmod(sin(phase * 1.3 + i * 78.233) * 12543.123, 1.0)
		var h := lerpf(high, low, a * a * 0.8 + 0.2 * a)
		var x := clampf(front + (b - 0.5) * 1.3, -0.9, 0.92)
		var p := _at(h, x)
		var size := unit * (0.006 + 0.014 * fposmod(a * 7.7, 1.0) * fposmod(b * 5.3, 1.0) * 2.0)
		var axis := (_at(h - 0.05, x) - p).normalized()
		_ov(p, axis * size * (1.1 + 1.2 * b), axis.orthogonal() * size, 6, Color(0.40, 0.018, 0.028, 0.86 * minf(1.0, amount * 2.2)))


# --- Tatuagens (1.74.0) ------------------------------------------------------------------------

## As peças do lutador (refeitas só quando a semente ou a quantidade mudam) e, a cada quadro, o
## limite de uma fita assada de novo (a primeira fita de cada peça sai na hora).
func _ink_ready() -> void:
	_ink_bakes = 0
	_ink_warps = 0
	var neck_kind := int(face.get("tattoo", 0))
	var seed_v := int(face.get("ink_seed", 0))
	var key := hash([seed_v, tattoo, neck_kind, fem, face.get("ink_options"), face.get("age")])
	if key == _ink_key:
		return
	_ink_key = key
	_inks = []
	_ink_data = []
	_inks = RigInk.for_face(face)
	for _pc in _inks:
		_ink_data.append({})


## Meia largura do desenho da peça `i` (meia altura 1); gera e prepara o desenho na primeira vez.
func _ink_hw(i: int) -> float:
	var d: Dictionary = _ink_data[i]
	if not d.has("prep"):
		var pc: Dictionary = _inks[i]
		var dark := clampf(float(face.get("skin_i", 3.0)) / 9.0, 0.0, 1.0)
		d["prep"] = RigInk.plate(pc, dark) if pc.has("cm") else RigInk.prepare(RigInk.motif(pc), float(pc.get("fade", 0.2)), dark)
	return float((d["prep"] as Dictionary).get("hw", 0.0))


## Ponto da tira em construção em (t, u) e os eixos: pixels por unidade de u e por unidade de t.
func _ink_axes(t0: float, u0: float) -> Array:
	var e := 0.04
	return [_at(t0, u0), (_at(t0, u0 + e) - _at(t0, u0 - e)) / (2.0 * e), (_at(t0 + e, u0) - _at(t0 - e, u0)) / (2.0 * e)]


## Linha do sombreado de cilindro (como em `_emit`) na altura `t` da tira em construção.
func _shade_v(t: float) -> float:
	var nn := _ns[clampi(_tt.bsearch(t) - 1, 0, _ns.size() - 1)]
	return SHADE_V0 + (0.5 + nn.x * LIGHT.x * 0.5 + nn.y * LIGHT.y * 0.5) * SHADE_VK


## Leva a peça `i` ao corpo, na tira em construção: centro em (`t0`, `u0`), meia altura `ht` em
## unidades de t e no máximo `fit` de meia largura em u. A largura se espreme para caber (como a
## curva do braço faz com o desenho) até `smin`; dali para baixo a peça inteira encolhe. `ydir` 1:
## o "para baixo" do desenho vai para t maior (braço); -1: para t menor (tronco, pescoço). O desenho
## nunca sai espelhado na tela (a escrita se lê). `surf`: -1 sombreado de cilindro (pescoço); 0 a 4
## a coluna da textura da pele, que a tinta multiplica (com o mesmo relevo e a mesma luz).
func _ink_put(i: int, t0: float, u0: float, ht: float, fit: float, smin: float, ydir: float, dim: float, surf: int) -> void:
	ht *= float(_inks[i].get("scale", 1.0))
	var hw := _ink_hw(i)
	if _inks[i].has("cm") and hw > 0.0:
		# Peça do catálogo: o tamanho e a distância do centro vêm em centímetros. Uma unidade da figura tem uns 23,5.
		ht = float(_ink_data[i].prep.half) / 23.5
		t0 += ydir * float(_inks[i].y) / 23.5
		u0 = clampf(u0 + float(_inks[i].x) / (16.0 if surf in [0, 1, 2, 3] else 8.0 if surf == 5 else 5.5), -0.7, 0.7)
	var ax3 := _ink_axes(t0, u0)
	var c: Vector2 = ax3[0]
	var X: Vector2 = ax3[1]
	var Y: Vector2 = ax3[2]
	var lx := X.length()
	var ly := Y.length()
	if lx < 0.01 or ly < 0.01 or hw <= 0.0:
		return
	var s := ht * ly
	var sx := s
	var need := hw * s / lx
	if need > fit:
		var q := fit / need
		sx = s * q
		if q < smin:
			s *= q / smin
	if s < 2.0:
		return
	var d: Dictionary = _ink_data[i]
	var b := roundi(log(s) / log(1.35))
	if not d.has("bake") or (int(d["b"]) != b and _ink_bakes == 0):
		# Escala nova (corte de câmera, zoom): assa de novo, uma peça por quadro; as outras seguem
		# com a fita anterior esticada até a vez delas.
		_ink_bakes += 1
		d.erase("wrapped")
		d["bake"] = RigInk.bake(d["prep"], s, String(_inks[i]["z"]))
		d["b"] = b
		d["cols"] = {}
	var bk: Dictionary = d["bake"]
	if bk.is_empty():
		return
	if d.get("skin") != skin:
		d["skin"] = skin
		d["cols"] = {}
	var cache: Dictionary = d["cols"]
	var cols: Variant = cache.get(dim)
	if cols == null:
		cols = _ink_colors(bk["m"], dim)
		cache[dim] = cols
	var ay := Y * (s * ydir / ly)
	var ax := X * (sx / lx)
	var sg := 1.0
	if ax.cross(ay) < 0.0:
		ax = -ax
		sg = -1.0
	var dudx := sg * sx / lx
	var uv: Transform2D
	if surf < 0:
		uv = Transform2D(Vector2(dudx * 0.5, 0.0), Vector2.ZERO, Vector2((u0 + 1.0) * 0.5, _shade_v(t0)))
	else:
		var length := L_UARM + L_FARM if surf == 4 else L_THIGH + L_SHIN
		var dv := 1.0 / length if surf >= 4 else -1.0 / 2.08
		var v0 := t0 / length if surf >= 4 else (2.56 - t0) / 2.08
		uv = Transform2D(Vector2(dudx * 63.5 / ATLAS_W, 0.0), Vector2(0.0, ydir * s / ly * dv * 191.0 / SHADE_H),
			Vector2((128.0 * surf + 0.5 + (u0 + 1.0) * 63.5) / ATLAS_W, (24.5 + surface_row * 192.0 + clampf(v0, 0.0, 1.0) * 191.0) / SHADE_H))
	if sculpt and outfit == "" and surf >= 0:
		uv.origin.y += _turn_code()
	var pts: PackedVector2Array = bk["p"]
	var frame := Transform2D(ax, ay, c)
	if surf >= 4 and s > 5.0 and absf(frame.determinant()) > 0.1:
		pts = _skin_wrap(d, pts, frame, t0, u0, s / ly, dudx)
	_push(frame * pts, cols, uv * pts)


## Amostra o contorno atual em sete alturas do desenho. Como o perfil
## está no sistema local da própria pele, o giro e o zoom da câmera não
## invalidam a deformação. A contração do bíceps e o apoio da panturrilha
## alteram a largura, o eixo e a curva da tinta.
func _skin_wrap(cache: Dictionary, points: PackedVector2Array, frame: Transform2D, t: float, u: float, h: float, w: float) -> PackedVector2Array:
	var ready := cache.has("wrapped")
	if ready and _ink_warps >= 2:
		return cache.wrapped
	var samples := PackedVector4Array()
	var prior: PackedVector4Array = cache.get("radii", PackedVector4Array())
	var changed := not ready
	var local := frame.affine_inverse()
	for i in 7:
		var y := (i - 3.0) / 3.0
		var height := t + h * y
		var pivot := local * _at(height, u)
		var edge := local * _at(height, u + w * 0.47)
		var across := (edge - pivot) / 0.47
		# Mantém o contorno no interior da pele inclusive nas dobras
		# em que o braço projeta uma seção muito curta sobre a câmera.
		var row := Vector4(clampf(pivot.x,-0.33,0.33), clampf(pivot.y,y-0.11,y+0.11),
			clampf(across.x,0.57,1.26),clampf(across.y,-0.25,0.25))
		if not changed and prior[i].distance_squared_to(row) > 0.0016:
			changed = true
		samples.append(row)
	if not changed:
		return cache.wrapped
	var wrapped := PackedVector2Array()
	wrapped.resize(points.size())
	for k in points.size():
		var point := points[k]
		var y := clampf(point.y * 3.0 + 3.0, 0.0, 6.0)
		var i := mini(5, int(y))
		var row := samples[i].lerp(samples[i + 1], y - i)
		var col := point.x * (0.92 + 0.08 * cos(point.x * w))
		wrapped[k] = Vector2(row.x + row.z * col, row.y + row.w * col)
	_ink_warps += 1
	cache.radii = samples
	cache.wrapped = wrapped
	return wrapped


## Cor final da tinta: a pele (com o escurecimento do lado de lá, como em `_emit`) vezes o
## multiplicador da tinta, com a transparência da peça.
func _ink_colors(m: PackedColorArray, dim: float) -> PackedColorArray:
	var dt := clampf((dim - 0.3) / 0.7, 0.0, 1.0)
	var r := skin.r * lerpf(0.4, 1.0, dt) * SHADE_MAX
	var g := skin.g * lerpf(0.33, 1.0, dt) * SHADE_MAX
	var bl := skin.b * lerpf(0.37, 1.0, dt) * SHADE_MAX
	var out := PackedColorArray()
	out.resize(m.size())
	for i in m.size():
		var q := m[i]
		out[i] = Color(r * q.r, g * q.g, bl * q.b, q.a)
	return out


## Na pesagem, +1 é o lado esquerdo do atleta. De perfil olhando para
## a direita, a câmera vê o braço direito. O 3D segue a mesma convenção.
func _ink_side(near: bool) -> float:
	return signf(dir) * (-1.0 if near else 1.0)


## Ombro, manga e antebraço no braço que acabou de ser montado (o de cá ou o de lá, mais escuro).
## Com a camiseta da caminhada, só o antebraço aparece.
func _arm_ink(dim: float) -> void:
	var side_sx := _ink_side(dim >= 1.0)
	var covered := outfit == "walk"
	for i in _inks.size():
		var pc: Dictionary = _inks[i]
		if float(pc.get("sx", 1.0)) != side_sx:
			continue
		match String(pc["z"]):
			"delt":
				if not covered:
					_ink_put(i, 0.315, 0.025, 0.295, 0.9, 0.8, 1.0, dim, 4)
			"sleeve":
				if not covered:
					_ink_put(i, 0.68, 0.0, 0.56, 0.92, 0.55, 1.0, dim, 4)
			"forearm":
				_ink_put(i, 1.98, 0.0, 0.42, 0.9, 0.55, 1.0, dim, 4)


## Veias (1.75): a do antebraço desce do cotovelo até o punho serpenteando pela frente, com um
## galho para o lado, e a do bíceps sobe pela frente do braço. Cada uma é um traço escuro e fino
## com um filete de luz em cima (a veia é um relevo, não um risco).
func _arm_veins(dim: float, Uh: float, sk: Color) -> void:
	var dark := clampf(float(face.get("skin_i", 3.0)) / 9.0, 0.0, 1.0)
	var a := minf(0.5, 0.62 * veins) * (1.0 - 0.5 * dark) * lerpf(0.5, 1.0, dim)
	if a < 0.02:
		return
	var vc := Color(sk.r * 0.7, sk.g * 0.74, sk.b * 0.88, a)
	var hl := Color(_tone(sk, 1.2), a * 0.55)
	var w := maxf(0.8, Uh * 0.028)
	var ph := _vein_ph
	var main := PackedVector2Array()
	var lit := PackedVector2Array()
	for k in 7:
		var t := lerpf(1.5, 2.42, float(k) / 6.0)
		var u := 0.22 + 0.16 * sin(t * 4.3 + ph)
		main.append(_at(t, u))
		lit.append(_at(t, u + 0.07))
	_pl(main, vc, w)
	_pl(lit, hl, maxf(0.6, w * 0.6))
	var branch := PackedVector2Array()
	for k in 4:
		var t := lerpf(1.78, 2.2, float(k) / 3.0)
		branch.append(_at(t, 0.22 + 0.16 * sin(1.78 * 4.3 + ph) - 0.5 * float(k) / 3.0))
	_pl(branch, Color(vc, a * 0.7), maxf(0.6, w * 0.8))
	if veins > 0.45:
		var bi := PackedVector2Array()
		for k in 5:
			var t := lerpf(0.62, 1.22, float(k) / 4.0)
			bi.append(_at(t, 0.42 + 0.1 * sin(t * 5.0 + ph * 1.7)))
		_pl(bi, Color(vc, a * 0.75 * (veins - 0.45) / 0.55), w)


## Tatuagem do pescoço (a mesma do retrato), do lado de cá, entre o ombro e a mandíbula.
func _neck_ink() -> void:
	var near_sx := _ink_side(true)
	for i in _inks.size():
		var pc: Dictionary = _inks[i]
		if String(pc["z"]) == "neck" and float(pc.get("sx", 1.0)) == near_sx:
			_ink_put(i, 0.44, -0.12, 0.17, 0.62, 0.7, -1.0, 0.88, -1)


## Peito, esterno, clavícula e costas no tronco que acabou de ser montado. O tronco é um cilindro:
## cada peça tem um ângulo em volta dele (0 no meio do peito, negativo para o lado de cá) e encolhe
## na curva até sumir na borda; de costas para a câmera aparece a escápula de cá. As lutadoras não
## mostram peito nem esterno (o top cobre).
func _torso_ink(open: float) -> void:
	var uc := 0.92 - 0.75 * open
	var phi := asin(clampf(uc, -1.0, 1.0)) if uc <= 1.0 else PI * 0.5 + (uc - 1.0) * 1.2
	var col := clampi(roundi(1.48 - open * 1.35), 0, 3)
	var near_sx := _ink_side(true)
	for i in _inks.size():
		var pc: Dictionary = _inks[i]
		var near := float(pc.get("sx", 1.0)) == near_sx
		var th := 0.0
		var t0 := 1.98
		var ht := 0.248
		match String(pc["z"]):
			"pec":
				if fem:
					continue
				th = -0.72 if near else 0.72
			"sternum":
				if fem:
					continue
				t0 = 2.08 if pc.m == "crowned_t" else 1.9
				ht = 0.24
			"chest":
				if fem:
					continue
				t0 = 2.08
				ht = 0.227 if String(pc["m"]) in InkStudio.TALL else 0.12
			"clav":
				th = -0.62 if near else 0.62
				t0 = 2.42
				ht = 0.05
			"belly":
				t0 = 1.02
				ht = 0.12 if String(pc["m"]) in ["script", "blackletter", "roman"] else 0.25
			"flank":
				th = -1.27 if near else 1.27
				t0 = 0.97
				ht = 0.34
			"back":
				th = -PI + 0.55
				ht = 0.25
			_:
				continue
		var a := phi + th
		if cos(a) < 0.45:
			continue
		var ax3 := _ink_axes(t0, sin(a))
		var lx := (ax3[1] as Vector2).length()
		var ly := (ax3[2] as Vector2).length()
		if lx < 0.01:
			continue
		var w := _ink_hw(i) * ht * ly / lx
		var lo := maxf(-0.95, sin(clampf(a - w, -1.5, 1.5)))
		var hi := minf(0.95, sin(clampf(a + w, -1.5, 1.5)))
		if hi - lo < 0.1:
			continue
		_ink_put(i, t0, (lo + hi) * 0.5, ht, (hi - lo) * 0.5, 0.0, -1.0, 1.0, col)


## Roupa da caminhada no tronco (1.73): a gola e a barra da camiseta, ou o moletom com a barra
## canelada, o bolso canguru, os cordões e o capuz caído nas costas; o escudo da equipe no peito
## (em `trim`) e as dobras do pano em cima do cós.
func _walk_torso(Uh: float, tdir: Vector2, tn: Vector2) -> void:
	var dark := shirt.darkened(0.45)
	var lite := shirt.lightened(0.28)
	var lw := maxf(1.0, Uh * 0.04)
	# Luz de cima no ombro e dobras do pano na cintura.
	_glow(_at(2.25, 0.1), tdir * Uh * 0.3, tn * Uh * 0.5, Color(lite, 0.18))
	_soft(PackedVector2Array([_at(0.95, -0.85), _at(0.8, -0.2), _at(0.9, 0.5)]), Color(dark, 0.4), Uh * 0.07, _at(1.1, 0.0))
	_soft(PackedVector2Array([_at(1.35, -0.7), _at(1.2, 0.1)]), Color(dark, 0.25), Uh * 0.06, _at(1.5, 0.0))
	var em := _at(2.02, 0.55)
	if walk_top == 1:
		_ln(_at(2.56, 0.28), _at(2.48, 1.0), Color(dark, 0.95), maxf(1.0, Uh * 0.07))
		_ln(_at(0.52, -0.98), _at(0.52, 0.98), Color(dark, 0.7), lw)
	else:
		# Barra canelada, bolso canguru e os cordões do capuz.
		_ln(_at(0.36, -0.98), _at(0.36, 0.98), Color(shirt.darkened(0.28), 0.95), maxf(1.0, Uh * 0.12))
		for q in 3:
			_ln(_at(0.31 + 0.05 * float(q), -0.98), _at(0.31 + 0.05 * float(q), 0.98), Color(dark, 0.35), maxf(0.6, Uh * 0.015))
		_pl(PackedVector2Array([_at(1.12, 0.98), _at(1.04, 0.62), _at(0.6, 0.5)]), Color(dark, 0.75), lw)
		var pull := float(pose.get("fold_nl", 0.0)) - float(pose.get("fold_fl", 0.0))
		for side: float in [-1.0, 1.0]:
			var cord := _at(2.44, 0.81 + side * 0.09)
			var tip := cord + Vector2.DOWN.rotated(pull * 1.4 + side * 0.13 + float(pose.get("cloth_lift", 0.0)) * 2.7) * Uh * (0.5 + side * 0.045)
			var color := trim if kit_title else Color("#ECEAE4")
			_ln(cord, tip, color, maxf(0.8, Uh * 0.022))
			_dot(tip, maxf(0.8, Uh * 0.034), color)
		if walk_top == 2:
			# Capuz caído: o volume dobrado atrás do pescoço, com a sombra por dentro.
			var hb := _at(2.42, -0.82)
			_cov(hb, tdir * Uh * 0.34, tn * Uh * 0.3, 10, shirt.darkened(0.08))
			_cov(hb + tdir * Uh * 0.06 + tn * Uh * 0.08, tdir * Uh * 0.18, tn * Uh * 0.14, 8, shirt.darkened(0.55))
			_glow(hb + tdir * Uh * 0.2, tdir * Uh * 0.14, tn * Uh * 0.22, Color(lite, 0.3), 8)
		em = _at(1.98, 0.6)
	# Escudo da equipe no peito.
	_cquad(PackedVector2Array([em + tdir * Uh * 0.15, em + tn * Uh * 0.13 + tdir * Uh * 0.05, em - tdir * Uh * 0.14, em - tn * Uh * 0.13 + tdir * Uh * 0.05]), trim)
	_cquad(PackedVector2Array([em + tdir * Uh * 0.08, em + tn * Uh * 0.06 + tdir * Uh * 0.02, em - tdir * Uh * 0.07, em - tn * Uh * 0.06 + tdir * Uh * 0.02]), Color(shirt, 0.6))


## Capuz na cabeça (roupa da caminhada, `walk_top` 3): cobre o alto, a nuca e a orelha e deixa o
## rosto de fora, na sombra da aba.
const HOOD := [Vector2(0.5, 0.98), Vector2(0.38, 0.55), Vector2(0.28, 0.05), Vector2(0.32, -0.55), Vector2(0.44, -1.0),
	Vector2(0.22, -1.55), Vector2(-0.55, -1.62), Vector2(-1.06, -0.95), Vector2(-1.24, -0.2), Vector2(-1.14, 0.5),
	Vector2(-0.76, 1.06), Vector2(-0.15, 1.32), Vector2(0.34, 1.22)]


static var _hood_tri := PackedVector2Array()
static var _hood_ring := PackedVector2Array()


func _hood(j: Dictionary, Uh: float) -> void:
	var c: Vector2 = j["head"]
	var neck: Vector2 = j["neck"]
	var r := R_HEAD * Uh * _head_scale
	var up := (c - neck).normalized()
	var X := Vector2(-up.y, up.x) * dir * r
	var Y := up * r
	var T := Transform2D(X, Y, c)
	if _hood_tri.is_empty():
		var poly := PackedVector2Array()
		for v: Vector2 in HOOD:
			poly.append(v)
		_hood_tri = _tri_rows(poly)
		_hood_ring = _ring_rows(poly, 0.065 / R_HEAD)
	if _ol > 0.0:
		_push_flat(T * _hood_ring, _ol_of(shirt))
		return
	_push_flat(T * _hood_tri, shirt.darkened(0.06))
	# Rosto na sombra da aba, a borda de dentro escura e a luz de cima no alto do capuz.
	_glow(T * Vector2(0.62, 0.42), X * 0.42, Y * 0.36, Color(0.0, 0.0, 0.02, 0.3), 10)
	_pl(PackedVector2Array([T * Vector2(0.56, 0.98), T * Vector2(0.44, 0.55), T * Vector2(0.34, 0.05), T * Vector2(0.38, -0.55), T * Vector2(0.5, -1.0)]),
		shirt.darkened(0.62), maxf(1.0, r * 0.13))
	_glow(T * Vector2(-0.35, 1.0), X * 0.6, Y * 0.24, Color(shirt.lightened(0.32), 0.3), 10)
	_pl(PackedVector2Array([T * Vector2(0.1, 1.29), T * Vector2(-0.6, 1.02), T * Vector2(-1.06, 0.3)]), Color(shirt.darkened(0.38), 0.7), maxf(0.7, r * 0.04))


## Cinturão: a foto do cinturão 3D fechado na cintura, na altura do cós e na largura do tronco. Entra no meio da malha
## do corpo (ver `_pass` e `_flush`), por cima do calção e por baixo do braço da frente.
func _belt() -> void:
	if belt_photo == null or _ol > 0.0:
		return
	var y := 0.47 + (1.0 - clampf(belt, 0.0, 1.0)) * 0.5
	var back := _at(y, -1.0)
	var half := (_at(y, 1.0) - back) * 0.5
	_belt_quad = belt_frame(back + half, half * dir)


## Os quatro cantos da foto "cintura" (BeltStudio) em volta de um tronco: `across` é meia largura dele, para a direita da
## tela. A foto passa do corpo para a frente, que é onde a placa salta.
func belt_frame(middle: Vector2, across: Vector2) -> PackedVector2Array:
	var right := across * 1.42
	var down := right.orthogonal() * -float(belt_photo.get_height()) / float(belt_photo.get_width())
	var c := middle + right * (0.07 * dir)
	return PackedVector2Array([c - right - down, c + right - down, c - right + down, c + right + down])


static func draw_belt(ci: CanvasItem, tex: Texture2D, quad: PackedVector2Array, tint: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array([0, 1, 2, 1, 3, 2]), quad, PackedColorArray([tint, tint, tint, tint]),
		PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]), PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func _skull(deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	var x := cos(a)
	return Vector2(x * (0.896 if x < 0.0 else 0.97) - 0.02, sin(a))


## Curva quadrática ao redor de cada marco sem extrapolar o contorno.
## A ponta do nariz e os lábios conservam inflexões curtas, a calota tem arcos longos.
static func _profile_curve(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size():
		var k := 0.495
		if i in [4, 5, 8, 12]:
			k = 0.474
		elif i in [9, 10, 11]:
			k = 0.449
		var a := p[i].lerp(p[i - 1], k)
		var b := p[i].lerp(p[(i + 1) % p.size()], k)
		if i == 7:
			# A cartilagem faz a curva do dorso até a columela.
			# A ponta tem a mesma tangente nas duas metades.
			var roll := minf(0.061, (p[7].x - p[8].x) * 0.44)
			var tip := Vector2(p[7].x - roll * 0.261, p[7].y + 0.003)
			var turn := Vector2(0.0, (a.y - b.y) * 0.307)
			var start := a.lerp(p[7], 0.526)
			var end := b.lerp(p[7], 0.408) - Vector2(0.0, 0.012)
			for j in 5:
				out.append(a.bezier_interpolate(start, tip + turn, tip, j / 4.0))
			for j in range(1, 5):
				out.append(tip.bezier_interpolate(tip - turn, end, b, j / 4.0))
			continue
		if i == 8:
			# O encontro da columela com o filtro é côncavo. A dobra
			# arredonda antes de a pele voltar ao lábio superior.
			var turn := a.lerp(p[8], 0.74)
			var bend := b.lerp(p[8], 0.92) - Vector2(0.036, 0.0)
			for j in 7:
				out.append(a.bezier_interpolate(turn, bend, b, j / 6.0))
			continue
		for j in 4:
			var t := float(j) / 3.0
			out.append(a.lerp(p[i], t).lerp(p[i].lerp(b, t), t))
	return out


## Cabeça, cabelo e barba de perfil, uma vez por lutador, já no formato da malha.
func _prep_head() -> void:
	_prep_head_shapes()
	# Transformação comum mantém barba, cabelo e crânio no mesmo espaço anatômico.
	var cranial_width := clampf(float(face.get("fw", 0.22)) / maxf(0.1, float(face.get("fh", 0.29))) / 0.822, 0.865, 1.052)
	var cranial_height := 1.0 + float(face.get("chin_len", 0.0)) * 0.12
	for key: String in ["_hp", "_beard_p", "_hair_main", "_hair_side", "_hair_hang", "_hair_skin", "_hair_outer", "_hair_edge"]:
		var outline: PackedVector2Array = get(key)
		for i in outline.size():
			outline[i] *= Vector2(cranial_width, cranial_height)
		set(key, outline)
	for strand: Array in _hair_strands:
		strand[0] *= Vector2(cranial_width, cranial_height)
		strand[1] *= Vector2(cranial_width, cranial_height)
	for b: Array in _braids:
		var bp: PackedVector2Array = b[0]
		for i in bp.size():
			bp[i] *= Vector2(cranial_width, cranial_height)
		b[0] = bp
	# Mantém os pontos anatômicos para as expressões. A pele é arredondada à parte.
	_skull_scale = Vector2(cranial_width, cranial_height)
	_freckles.clear()
	if bool(face.get("freckles", false)):
		var spots := RandomNumberGenerator.new()
		spots.seed = hash([int(face.get("ink_seed", 0)), "sardas"])
		for i in 16:
			_freckles.append(Vector2(spots.randf_range(0.35, 0.87), spots.randf_range(-0.25, -0.067)))
	var outline_head := _profile_curve(_hp)
	for i in _hp.size():
		_hp[i] /= _skull_scale
	_prepare_face_planes(outline_head)
	# O perfil continua separado do adversário no clinch. No close a
	# penumbra sob o maxilar define o limite em vez de um traço grosso.
	var o := 0.005 / R_HEAD
	_hp_fan = PackedVector2Array()
	for i in outline_head.size() + 1:
		_hp_fan.append(Vector2.ZERO)
		_hp_fan.append(outline_head[i % outline_head.size()])
	_head_uv.resize(_hp_fan.size())
	for n in _hp_fan.size():
		var q := _hp_fan[n] / _skull_scale
		var vy := clampf((1.0 - q.y) * 0.5, 0, 1)
		var vx := clampf((q.x + 1.0) / 2.15, 0, 1)
		_head_uv[n] = Vector2((768.5 + vx * 127.0) / ATLAS_W,
			(24.5 + surface_row * 192.0 + vy * 191.0) / SHADE_H)
	_hp_ring = _ring_rows(outline_head, o)
	# A textura de relevo alcança a borda do perfil. Nos closes a
	# faixa externa segue a silhueta a uma fração de pixel de distância.
	_profile_border.clear()
	_profile_uv.clear()
	for i in outline_head.size():
		var q := outline_head[i]
		if q.x <= -0.595 or q.y >= 0.736:
			continue
		var d := outline_head[(i + 1) % outline_head.size()] - outline_head[i - 1]
		var offset := Vector2(-d.y, d.x).normalized() * 0.01
		_profile_border.append(q)
		_profile_border.append(q + offset)
		_profile_uv.append(_head_uv[2 * i + 1])
		_profile_uv.append(_head_uv[2 * i + 1])
	var csc := Vector2(cranial_width, cranial_height)
	var fd := int(hair_shape.get("fd", 0))
	# A calota em grade (não só pela borda): assim a beirada de baixo esmaece no degradê em vez de
	# virar a quina dura de capacete; nos outros cortes a borda continua cheia.
	_main_tri = _grid_tri(_hair_main, 0.13, 0.11) if not _hair_main.is_empty() else PackedVector2Array()
	_main_ring = _ring_rows(_hair_main, o)
	# Na nuca em degradê o pelo esmaece até a pele. O contorno não
	# deve continuar pelo pedaço de malha que já ficou transparente.
	if fd > 0:
		for i in _main_ring.size():
			var q := _main_ring[i] / csc
			if q.y < 0.087 and q.x < -0.44:
				var length := lerpf(0.749, 0.919, smoothstep(-0.41, 0.087, q.y))
				_main_ring[i] = q.normalized() * minf(q.length(), length) * csc
	_hair_colors = _fiber_colors(_main_tri, hair.lightened(0.053))
	var edge_line := _hairline.duplicate()
	if not edge_line.is_empty() and not _hair_outer.is_empty():
		# A margem da testa termina no primeiro ponto do corte, que
		# muda de altura com a franja, as entradas e a tração do coque.
		edge_line.append(_hair_outer[0] / csc)
	if not _hair_full and not bool(hair_shape.get("ridge", false)):
		edge_line = _clip_line()
	var combed := tie > 0 or int(hair_shape.get("bun", 0)) > 0 or int(hair_shape.get("rows", 0)) > 0
	var swirl := float(face.get("whorl_angle", 0.0))
	var memo_c := {}
	var dye := int(hair_shape.get("dz", 0))
	var silver := float(_hair_style.get("wing", 0.0))
	var ribbon := float(_hair_style.get("ribbon", 0.0))
	var pigment := Color(String(_hair_style.get("tone", "#DBBC86")))
	for n in _main_tri.size():
		var v := _main_tri[n]
		var got: Variant = memo_c.get(v)
		if got == null:
			var q := v / csc
			var ca := _cap_alpha(q, fd)
			if fd > 0 and q.x < -0.49:
				# O volume dissolve na curva da nuca, sem um filete cinza
				# atrás da cabeça em fundos claros.
				var boundary := -0.858 + 0.8 * maxf(0.0, -q.y - 0.038)
				ca *= maxf(smoothstep(0.012, 0.308, q.y), smoothstep(boundary, boundary + 0.086, q.x))
			if edge_line.size() >= 2 and not bool(hair_shape.get("ridge", false)):
				# Linha do cabelo esfumada na testa, na têmpora e em volta da orelha: o fio vai
				# rareando até a pele (antes a calota terminava numa quina, cara de peruca).
				var d := INF
				for k in edge_line.size() - 1:
					d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, edge_line[k], edge_line[k + 1])))
				var fur := sin(q.x * 37.0 + 1.81 * sin(15.0 * q.y + swirl))
				var scalp := (0.137 if combed else 0.158) if _hair_full else 0.19
				var softness := smoothstep(0.0, scalp + 0.024 * fur, d)
				var rim := smoothstep(0.855, 0.979, q.length())
				ca *= maxf(0.92 * rim, lerpf(0.027, 1.0, softness))
			# À frente da testa deixa de haver pele sob o cabelo.
			# A franja ganha corpo onde a luz atravessaria a silhueta.
			if q.x > 0.481 and q.y > 0.39:
				var frontal := smoothstep(0.55, 0.736, q.x)
				var exterior := smoothstep(0.926, 1.012, q.length())
				ca = maxf(ca, 0.97 * frontal * exterior)
			got = ca
			memo_c[v] = got
		if dye > 0:
			var position := v / csc
			var tint: Color = hair_shape.dc
			var stripe := smoothstep(0.58, 0.89, position.y) if dye == 1 else smoothstep(0.81, 0.98, position.length())
			var gloss := 0.67 + 0.17 * cos(position.x * 53.0 + position.y * 12.0)
			_hair_colors[n] = _hair_colors[n].lerp(tint, gloss * stripe)
		if ribbon > 0.0:
			var q := v / csc
			var weight := HairShape.ribbon_mask(0.93 - q.x, q.y, ribbon) * float(hair_shape.streak)
			_hair_colors[n] = _hair_colors[n].lerp(pigment, weight * 0.71)
		if silver > 0.0:
			var where := v / csc
			var pale := _temple_silver(where) * silver
			_hair_colors[n] = _hair_colors[n].lerp(Color("#BDB7AD"), pale * 0.59)
		# A luz do alto corre pelo arco penteado até a nuca. No cabelo
		# curto ela se quebra em ondulações menores junto à coroa.
		var at := v / csc
		var crown := at.y + 0.37 * at.x * at.x
		var lane := (crown if combed else at.x - at.y * 0.57) * 22.0 + swirl
		var group := 0.5 + 0.5 * sin(lane + 1.3 * sin(lane * 0.47 + at.y * 4.7))
		var arch := _face_lobe(at.x - 0.28, crown - 0.84 + 0.074 * group, 0.46, 0.149)
		var rim := _face_lobe(at.x + 0.72, at.y - 0.58, 0.277, 0.31)
		var light := _hair_colors[n].darkened((1.0 - group) * 0.276 + 0.19 * (1.0 - float(got)))
		light = light.lerp(Color("#F1CEAD"), arch * (0.081 + 0.279 * group))
		_hair_colors[n] = Color(light.lerp(Color("#B2D6F6"), rim * (0.123 + 0.297 * group)), float(got))
	# A textura do atlas nasce na vertical. Para cabelo puxado e
	# penteado para trás, a fibra de fundo também acompanha a curva
	# da mecha. A deformação fica gravada no mapa, não na geometria.
	var style := _hair_tile()
	if combed or (style < 2 and float(hair_shape.get("front", 0.0)) < 0.23):
		var source := _main_tri.duplicate()
		var diagonal := 0.317 if combed else 0.421
		for n in source.size():
			var q := source[n] / csc
			var arch := 0.437 * q.x * q.x + (0.087 if combed else 0.033) * q.x
			var bend := 0.027 * sin(q.x * 6.83 + swirl + q.y * 3.4) if style == 1 else 0.0
			source[n] = Vector2(q.y + arch + bend - q.x * diagonal, q.x + q.y * diagonal)
		_scalp_uv = _fiber_uv(source, style)
	else:
		_scalp_uv = _fiber_uv(_main_tri, style)
	_side_tri = PackedVector2Array()
	_prep_stubble(csc, fd)
	_hair_hang = _smooth_loop(_hair_hang, 2)
	_hang_tri = _grid_tri(_hair_hang, 0.099, 0.132) if _pony_drop > 0.0 else _tri_rows(_hair_hang)
	if _pony_drop > 0.0:
		_pony_shift.resize(10)
		_pony_cross.resize(10)
		for i in 10:
			_pony_spine.append(_pony_point(i / 9.0, 0.5) * csc)
	_hang_ring = _ring_rows(_hair_hang, o)
	# Cabelo solto e rabo de cavalo com a mesma textura de fios do alto da cabeça (1.27): antes era
	# um bloco chapado de uma cor só
	_hang_colors = _fiber_colors(_hang_tri, hair.lightened(0.081))
	var flow_tex := int({"str": 0, "wavy": 1, "curl": 2, "coil": 3}.get(_pony_kind, face.get("texture", 0)))
	if _pony_drop > 0.0:
		# A largura e a curva do rabo mudam entre o elástico e a
		# ponta. Guardar a posição relativa preserva a trama na flexão.
		var flow := PackedVector2Array()
		var memo := {}
		for n in _hang_tri.size():
			var pt := _hang_tri[n] / csc
			if not memo.has(pt):
				var drop := -0.05 + 0.92 * _pony_height - pt.y
				var t := clampf(drop / _pony_drop, 0.0, 1.0)
				for j in 3:
					t = clampf((drop + 0.11 * sin(t * TAU)) / _pony_drop, 0.0, 1.0)
				var left := _pony_point(t, 0.0).x
				var width := maxf(0.014, _pony_point(t, 1.0).x - left)
				memo[pt] = Vector2(clampf((pt.x - left) / width, 0.0, 1.0), -t)
			var lane: Vector2 = memo[pt]
			flow.append(lane)
			var lobe := _face_lobe(lane.x - 0.46 + 0.12 * sin(lane.y * 8.0), 0.0, 0.342, 1.0)
			var roll := 0.5 + 0.5 * sin(19.0 * lane.x + 0.94 * sin(lane.y * 5.7))
			var tint := hair.darkened(0.39 * (1.0 - lobe) + 0.08 * roll)
			var shine := 0.51 + 0.49 * cos(lane.x * 11.0 + lane.y * 14.0)
			_hang_colors[n] = tint.lightened(lobe * (0.055 + 0.18 * roll + 0.14 * shine))
		_hang_uv = _fiber_uv(flow, clampi(flow_tex, 0, 3))
	else:
		_hang_uv = _fiber_uv(_hang_tri, clampi(flow_tex, 0, 3))
	_prep_nape(csc, clampi(flow_tex, 0, 3))
	_skin_tri = _tri_rows(_hair_skin)
	_beard_p = _smooth_loop(_beard_p, 1)
	_beard_tri = _grid_tri(_beard_p, 0.09, 0.09) if _beard_p.size() >= 3 else PackedVector2Array()
	_beard_colors = _fiber_colors(_beard_tri, beard.lightened(0.10))
	_soften_beard(csc)
	_beard_gloss.resize(_beard_tri.size())
	_beard_roll.resize(_beard_tri.size())
	var phase_hair := float(int(face.get("beard_seed", 7)) % 67) * 0.64
	for k in _beard_tri.size():
		var point := _beard_tri[k] / csc
		var shift := point.x + point.y * 0.216
		var sweep := sin(17.0 * shift + 0.65 * sin(6.0 * point.y + phase_hair))
		var tuft := 0.51 + 0.49 * cos(51.0 * shift + 2.0 * sweep + phase_hair)
		_beard_roll[k] = 0.74 * sweep + 0.44 * (point.x - 0.35)
		_beard_gloss[k] = (0.18 + 0.83 * tuft * tuft) * smoothstep(0.29, 0.81, -point.y)
	_beard_bind = _bind_jaw(_beard_tri)
	_fuzz_bind = _bind_jaw(_fuzz)
	_prep_hair_detail(csc)
	_prep_salon(csc)


func _prep_nape(sc: Vector2, texture: int) -> void:
	_nape_hair.clear()
	_nape_colors.clear()
	_nape_uv.clear()
	if _hair_hang.is_empty() or _pony_drop > 0.0 or tie > 0 or hair_len > 0.0:
		return
	# A camada de trás é recortada pelo crânio. Esta faixa passa
	# por cima do occipital e volta à mesma curva nas pontas.
	var fall := 0.19 + 0.79 * float(hair_shape.back)
	var shift := float(int(face.get("hair_seed", 7)) % 31) * 0.21
	var grid := PackedVector2Array()
	var shades := PackedColorArray()
	var flow := PackedVector2Array()
	for row in 10:
		var t := row / 9.0
		for col in 8:
			var u := col / 7.0
			var twist := sin(shift + u * 11.0 + t * 4.2)
			var x := -1.038 + 0.117 * t + u * (0.657 - 0.304 * t) + 0.034 * twist
			var y := lerpf(0.464, -fall * (0.959 + 0.064 * twist - u * 0.15), t)
			var q := Vector2(x, y)
			var gate := smoothstep(0.0, 0.29, t) * (1.0 - smoothstep(0.83, 1.0, t))
			gate *= smoothstep(0.0, 0.176, u) * (1.0 - smoothstep(0.261 + 0.26 * t, 1.0, u))
			var shine := 0.044 + 0.104 * pow(0.5 + 0.5 * twist, 2) * (1.0 - t)
			grid.append(q * sc)
			shades.append(Color(hair.lightened(shine), gate))
			flow.append(Vector2(u, -t * 1.6))
	# Cada tira de oito pares termina com uma emenda de área zero.
	for row in 9:
		var order := PackedInt32Array()
		if row > 0:
			order.append(row * 8 + 7)
			order.append(row * 8)
		for col in 8:
			order.append(row * 8 + col)
			order.append(row * 8 + col + 8)
		for k in order:
			_nape_hair.append(grid[k])
			_nape_colors.append(shades[k])
			_nape_uv.append(flow[k])
	_nape_uv = _fiber_uv(_nape_uv, texture)


## Quanto da calota de fios aparece num ponto (em raios da cabeça, sem a escala do crânio): no
## degradê a beirada de baixo some aos poucos (navalhado curto, degradê alto mais longo, lateral
## raspada com a quina marcada); no taper de quem tem lateral cheia, a nuca e a costeleta afinam.
func _cap_alpha(q: Vector2, fd: int) -> float:
	if fd <= 0 and (_hair_full or bool(hair_shape.get("ridge", false))):
		return 1.0
	if _hair_full:
		var above_ear := q.y - 0.14 * smoothstep(-0.89, -0.08, q.x)
		if fd == 1:
			return lerpf(0.1, 1.0, smoothstep(-0.23, 0.34, above_ear))
		return lerpf(0.035, 1.0, smoothstep(-0.045, 0.53, above_ear))
	var rel := q.y - lerpf(0.43, 0.56, smoothstep(-0.78, 0.08, q.x))
	rel += 0.038 * smoothstep(0.13, 0.52, q.x)
	match fd:
		1:
			return smoothstep(-0.045, 0.17, rel)
		3:
			return smoothstep(-0.076, 0.165, rel)
		5:
			return smoothstep(-0.026, 0.19, rel)
	return smoothstep(-0.038, 0.195, rel)


## Limite do cabelo aparado acima da orelha, comum à forma e à textura.
static func _clip_line() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.8, 0.346), Vector2(-0.43, 0.448), Vector2(-0.23, 0.509),
		Vector2(0.12, 0.512), Vector2(0.38, 0.49), Vector2(0.62, 0.524)])


## Quanto pelo rente sobra num ponto da lateral, pelo degradê (mesma ideia de `PortraitView._fade_k`,
## nas alturas do boneco: orelha perto de y = 0, têmpora em 0,35, beirada da calota em 0,5).
static func _stub_density(q: Vector2, fd: int, sa: float, ridge: bool) -> float:
	if ridge:
		return sa
	match fd:
		1:
			return lerpf(0.21, 1.0, smoothstep(-0.21, 0.46, q.y))
		2:
			return lerpf(0.048, 1.0, smoothstep(0.06, 0.58, q.y))
		3:
			return lerpf(sa * 0.85, 1.0, smoothstep(0.24, 0.655, q.y))
		4:
			return lerpf(0.05, 1.0, maxf(smoothstep(0.15, 0.45, q.y), smoothstep(-0.45, -0.75, q.x)))
		5:
			return smoothstep(0.24, 0.61, q.y)
	return 1.0


## Camada do pelo rente (`_stub_*`): a região do cabelo em grade, cada vértice com a cobertura do
## corte (máquina por igual, degradê, lateral raspada) e esfumada na linha do cabelo.
func _prep_stubble(csc: Vector2, fd: int) -> void:
	_stub_tri = PackedVector2Array()
	_stub_cols = PackedColorArray()
	_stub_uv = PackedVector2Array()
	if _hair_side.size() < 3:
		return
	var hs := hair_shape
	var ridge := bool(hs.get("ridge", false))
	var sa := float(hs.get("sa", 0.16))
	var op := clampf(float(hs.get("op", 1.0)), 0.5, 1.0)
	var base := 0.69 * op
	if bool(hs.get("buzz", false)):
		base = minf(0.93, 0.35 + 0.69 * op)
	elif _hair_full:
		base = 0.55
	var soft := 0.035 if bool(hs.get("lu", false)) else 0.085
	var line := _hairline.duplicate()
	line.append(_skull(44.0) * 0.985)
	var crescent := bool(hs.get("crescent", false))
	_stub_tri = _grid_tri(_hair_side, 0.12, 0.09)
	# Pelo curto na cor do cabelo, um pouco mais claro: a textura de barba escurece por cima.
	var hc := hair.lightened(0.027)
	var silver := float(_hair_style.get("wing", 0.0))
	var memo := {}
	_stub_cols.resize(_stub_tri.size())
	for n in _stub_tri.size():
		var v := _stub_tri[n]
		var got: Variant = memo.get(v)
		if got == null:
			var q := v / csc
			var d := INF
			for k in line.size() - 1:
				d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, line[k], line[k + 1])))
			var arc := 0.19 * clampf(absf(q.x + 0.04) * 1.45, 0.0, 1.0)
			var fall := q + Vector2(0.0, arc - 0.053)
			got = base * _stub_density(fall, fd, sa, ridge) * smoothstep(0.0, soft, d)
			var grain := 0.5 + 0.5 * cos(53.0 * q.x + 8.0 * sin(17.0 * q.y))
			var crown := smoothstep(0.26, 0.98, q.y + 0.19 * q.x)
			got = float(got) * (0.79 + 0.16 * grain + 0.105 * crown)
			if crescent:
				var radius := q.distance_to(Vector2(0.59, 0.49))
				got = float(got) * smoothstep(0.12, 0.19, radius)
			memo[v] = got
		var axis := v / csc
		var dome := smoothstep(0.15, 0.89, axis.y + 0.15 * axis.x)
		var shine := _face_lobe(axis.x + 0.5, axis.y - 0.594, 0.28, 0.281)
		var shade := hc.darkened(0.32 - 0.24 * dome).lightened(0.126 * shine)
		if silver > 0.0:
			shade = shade.lerp(Color("#BDB7AD"), silver * _temple_silver(v / csc) * 0.56)
		_stub_cols[n] = Color(shade, minf(1.0, float(got) * (0.86 + 0.32 * dome)))
	_stub_uv = _fiber_uv(_stub_tri, 5)


## Barba com a borda de verdade (1.74): a linha da bochecha e a do pescoço esfumam (o pelo rareia
## até a pele) e a do perfil (lábio, queixo) continua firme. Antes a barba era um bloco recortado
## colado no rosto.
func _soften_beard(csc: Vector2) -> void:
	_fuzz.clear()
	_fuzz_col.clear()
	_beard_uv.clear()
	if _beard_tri.is_empty():
		return
	var cheek := _beard_line()
	var shadow := beard_kind == HairShape.BD_STUBBLE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("beard_seed", 0)), "crescimento"])
	var growth := float(face.get("beard_density", 0.82))
	var density := float(beard_recipe.get("op", 1.0))
	# A sombra da raiz sob a pele continua visível mesmo logo após
	# raspar. Dias de crescimento aumentam a cobertura e o comprimento.
	if shadow:
		density = clampf(density * 1.11 + 0.091, 0.18, 0.75)
	else:
		density *= 1.085
	density *= lerpf(0.55, 1.035, smoothstep(0.3, 0.98, growth))
	var patch := float(beard_recipe.get("pt", 0.0))
	var side := float(beard_recipe.get("sd", 1.0))
	var fade := float(beard_recipe.get("fd", 0.0))
	var thick := float(beard_recipe.get("sh", 0.0))
	var salt := maxf(float(beard_recipe.get("salt", 0.0)), float(face.get("gray", 0.0)))
	var chin_salt := float(beard_recipe.get("chin_salt", 0.0))
	var wing := float(beard_recipe.get("wing", 0.0))
	var wave := float(beard_recipe.get("wave", 0.0))
	var only_side := float(beard_recipe.get("jw", 0.0)) == 0.0 and float(beard_recipe.get("ch", 0.0)) == 0.0 and beard_kind == HairShape.BD_SHORT
	var over: Dictionary = FaceGen.BEARD_PARTS[int(beard_recipe.get("ov", 0))]
	var neck_l := PackedVector2Array()
	if beard_kind == HairShape.BD_GOATEE:
		var base_chin := _hp[12]
		var flank := base_chin + Vector2(-0.172, -0.067)
		cheek = PackedVector2Array([flank, base_chin + Vector2(-0.067, 0.074)])
		neck_l = PackedVector2Array([_hp[14] + Vector2(-0.204, -0.013), flank])
	elif not only_side:
		# A suavização duplica cada segmento do contorno. A borda da
		# costeleta termina na própria orelha, sem cruzar a bochecha.
		# Usar os dois arcos já arredondados evita uma falha clara no
		# meio da barba e respeita a largura do rosto neste atleta.
		var edge_count := 2 * cheek.size()
		cheek.clear()
		for k in range(mini(edge_count, _beard_p.size())):
			cheek.append(_beard_p[k] / csc)
		for k in range(maxi(0, _beard_p.size() - 8), _beard_p.size()):
			neck_l.append(_beard_p[k] / csc)
	var short := beard_kind <= HairShape.BD_SHORT
	var roots := PackedVector2Array()
	var strengths := PackedFloat32Array()
	var grain_map := PackedVector2Array()
	var flow := float(face.get("beard_flow", 0.0))
	var phase := float(int(face.get("beard_seed", 0)) % 233)
	var pattern := HairShape.growth(int(face.get("beard_seed",0)))
	var hem := PackedVector2Array()
	if not shadow and not only_side and beard_kind >= HairShape.BD_SHORT:
		for k in range(cheek.size(), _beard_p.size()-3):
			hem.append(_beard_p[k] / csc)
	var memo := {}
	for n in _beard_tri.size():
		var v := _beard_tri[n]
		# As fibras nascem perto da orelha, curvam-se em direção ao
		# mento e ficam mais verticais à medida que a barba cai.
		var h := clampf(-v.y, 0.0, 1.0)
		var base_x := v.x - 0.177 * h + 0.29 * h * (v.x - 0.14)
		base_x += (0.026 + 0.032 * wave + 0.026 * pattern.z) * sin(h * 9.0 + 4.0 * v.x + phase) + flow * h * 0.23
		base_x += (0.037 * pattern.x + 0.017 * cos(12.6 * v.x - phase)) * h
		grain_map.append(Vector2(base_x, v.y))
		var got: Variant = memo.get(v)
		if got == null:
			var q := v / csc
			var dc := INF
			for k in cheek.size() - 1:
				dc = minf(dc, q.distance_to(Geometry2D.get_closest_point_to_segment(q, cheek[k], cheek[k + 1])))
			var dn := INF
			for k in neck_l.size() - 1:
				dn = minf(dn, q.distance_to(Geometry2D.get_closest_point_to_segment(q, neck_l[k], neck_l[k + 1])))
			var soft := (0.241 if shadow else (0.197 if short else 0.16)) * (1.0 - 0.37 * thick)
			# A linha da bochecha perde densidade em pequenos grupos de raízes.
			var flank := smoothstep(0.17,0.43,q.x) * (1.0-smoothstep(0.71,0.89,q.x))
			dc = maxf(0.0,dc - flank * (0.056 * pattern.x + 0.04 * pattern.w))
			dc *= 0.87 + 0.19 * sin(q.x * 24.0 + q.y * 16.0 + phase) + 0.11 * cos(q.x*33.9 - phase)
			var throat := 0.098 * (1.0 - smoothstep(0.53, 0.96, -q.y))
			var fill := smoothstep(0.0, soft, dc) * smoothstep(0.0, 0.024 + throat, dn)
			if only_side or (beard_kind == HairShape.BD_GOATEE and float(beard_recipe.cn) == 0.0):
				fill = 0.84
			var base := lerpf(0.018 if shadow else 0.036, 1.0, fill) * density
			# A barba que fecha junto ao bigode cresce perto da comissura,
			# deixando a depressão abaixo do lábio menos povoada.
			if beard_kind >= HairShape.BD_SHORT and float(beard_recipe.ch) > 0.0 and int(beard_recipe.mu) > 0:
				var corner := _hp[10] - Vector2(0.224, 0.071)
				var bridge := _face_lobe(q.x - corner.x + 0.27 * (q.y - corner.y), q.y - corner.y, 0.103, 0.165)
				base = maxf(base, bridge * density * 0.72)
			if not only_side and beard_kind != HairShape.BD_GOATEE:
				base *= smoothstep(-0.025, 0.19 if shadow else 0.09, q.x - 0.08 * q.y)
				base *= lerpf(0.57 if shadow else 0.87, 1.0, smoothstep(0.28, 0.78, -q.y))
				var sparse := _face_lobe(q.x-0.44-0.072*pattern.y,q.y+0.46,0.174,0.232)
				base *= 1.0 - sparse * (0.18 + 0.23*pattern.z) * (1.0 - 0.56*thick)
				var junction := smoothstep(-0.49, -0.21, q.y) * smoothstep(0.012, 0.115, q.x)
				junction *= 1.0 - smoothstep(0.136, 0.236, q.x + 0.14 * q.y)
				base = maxf(base, junction * density * side * (1.0 - fade * 0.63) * (0.25 + 0.75 * smoothstep(0.033, -0.18, q.y)))
			base *= lerpf(1.0, side * (1.0 - 0.75 * fade), smoothstep(-0.25, -0.035, q.y))
			base *= 1.0 - patch * (0.52 + 0.36 * sin(q.x * 19.0 + q.y * 7.0) * cos(q.y * 28.0))
			if not over.is_empty() and float(over.cn) > 0.0:
				base = maxf(base, smoothstep(0.42, 0.68, q.x) * smoothstep(0.56, 0.76, -q.y) * 0.93)
			if float(beard_recipe.get("cn", 1.0)) == 0.0 and beard_kind >= HairShape.BD_SHORT:
				base *= 1.0 - smoothstep(0.57, 0.74, q.x)
			# A gola de pelos sob o queixo cobre o ombro mesmo nas barbas
			# claras. A rarefação na pele permanece visível.
			if has_beard and beard_length > 0.06:
				var under := smoothstep(0.72, 0.967, -q.y)
				base = lerpf(base, 0.987, under * smoothstep(0.073, 0.29, q.x))
			# O limite da massa se desfaz alguns milímetros antes das
			# pontas. As fibras abaixo fecham a silhueta onde a barba cai.
			if hem.size() > 1 and q.y < -0.59:
				var edge_dist := INF
				for i in hem.size() - 1:
					edge_dist = minf(edge_dist,q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,hem[i],hem[i+1])))
				var rim := smoothstep(0.59,0.81,-q.y)
				var gap := 0.079 + 0.028 * sin(q.x * 21.3 + phase)
				base *= lerpf(1.0, 0.36 + smoothstep(0.0, gap, sqrt(edge_dist)) * 0.64, rim)
			got = clampf(base, 0.0, 1.0)
			memo[v] = got
			# As células da malha percorrem do queixo à têmpora. Sorteamos
			# depois de conhecer a área toda para não concentrar fios na ponta.
			if base > 0.065:
				roots.append(v)
				strengths.append(float(got))
		var under_chin := smoothstep(0.65, 1.29, -v.y)
		var silver := chin_salt * smoothstep(0.41, 0.82, v.x) * under_chin
		silver = maxf(silver, wing * _jaw_silver(v / csc))
		# O contorno da mandíbula recebe uma luz curta, a garganta fica
		# na sombra e os fios grisalhos seguem o mesmo volume.
		var lane := 0.5 + 0.5 * sin(32.0 * base_x + phase)
		var crest := smoothstep(0.28, 0.74, v.x) * (1.0 - under_chin)
		var relief := cos(v.x * 9.0 - v.y * 4.0) * 0.5 + 0.5
		var shade := _beard_colors[n].darkened(0.216 * under_chin + 0.126 * lane + 0.139 * relief)
		if shadow:
			shade = beard.darkened(0.37).lerp(Color("#394155"), 0.31)
		else:
			var arch := _face_lobe(v.x - 0.45, v.y + 0.454 + 0.31 * v.x, 0.385, 0.156)
			var chin := _face_lobe(v.x - 0.761, v.y + 0.861, 0.174, 0.149)
			shade = shade.lerp(Color("#DEBDA3"), (arch + 0.51 * chin) * (0.107 + lane * 0.217))
			var fold := _face_lobe(v.x-0.502, v.y+0.536+0.46*v.x, 0.54,0.147)
			var crest_light := 0.34 + 0.41 * lane + 0.22 * cos(base_x*54.0 - phase)
			shade = shade.lerp(Color("#E4C6A3"),fold*crest_light*0.227)
			shade = shade.lerp(skin,(1.0 - under_chin)*0.102*(1.0-float(got)))
			shade = shade.lerp(hair.darkened(0.217), side * smoothstep(-0.323, -0.049, v.y) * 0.67)
		_beard_colors[n] = shade.lightened(crest * (0.075 + 0.11 * lane)).lerp(Color("#C0B8AC"), (0.28 + 0.33 * lane) * silver)
		# O mapa de fios escurece o pigmento. Compensamos nos claros
		# e nos grisalhos para evitar riscos brancos sobre fundo preto.
		if not shadow:
			var tone := _beard_colors[n]
			var lift := clampf(beard.get_luminance() * 0.81 + silver * 0.29, 0.0, 0.77)
			_beard_colors[n] = tone.lerp(beard.lightened(0.253 - 0.17 * under_chin), lift)
		_beard_colors[n].a *= float(got)
	_beard_uv = _fiber_uv(grain_map, 5 if shadow else (1 if wave > 0.27 else 0))
	if roots.is_empty():
		return
	var full := not shadow and not only_side and beard_kind >= HairShape.BD_SHORT
	var count := mini(250 if shadow else (131 if full else 168), roundi(roots.size() * (2.78 if shadow else 2.31)))
	var wave_size := 0.61 + float(beard_recipe.get("cr", 0.0)) * 1.89 + wave
	var rough := clampf(float(beard_recipe.get("grain", 0.48)), 0.0, 1.0)
	if full:
		_jaw_locks(roots, strengths, csc, wave_size, phase, salt)
		_jaw_ends(hem,csc,pattern)
	for i in count:
		var index := mini(int((i + rng.randf()) * roots.size() / count), roots.size() - 1)
		var point := roots[index] + Vector2(rng.randf_range(-0.046, 0.046), rng.randf_range(-0.044, 0.044))
		var q := point / csc
		var below := smoothstep(0.55, 1.15, -q.y)
		var twist := 0.21 * sin(q.x * 14.0 + q.y * 6.0)
		var aim := 0.47 - 0.623 * q.x + twist - flow * 0.23 + rng.randf_range(-0.21, 0.21)
		var direction := Vector2(aim + below * (0.35 - q.x) * 0.42, -1.0).normalized()
		var length := (0.091 + 0.151 * beard_length) * (0.86 + 0.32 * below)
		if shadow:
			length = 0.021 + 0.055 * density
		var tip := point + direction * length * rng.randf_range(0.54, 1.12)
		var half := direction.orthogonal() * rng.randf_range(0.0042, 0.0097) * (0.82 if shadow else 1.0)
		var pigment := beard.darkened(0.39 if shadow else 0.57)
		if not shadow and rng.randf() < 0.53:
			pigment = beard.lightened(rng.randf_range(0.107, 0.224) * (1.0 - below * 0.46))
		var gray := salt * (0.41 + 0.36 * smoothstep(-0.65, 0.0, q.y))
		gray = maxf(gray, wing * _jaw_silver(q))
		gray = maxf(gray, chin_salt * smoothstep(0.38, 0.76, q.x) * smoothstep(0.61, 0.94, -q.y))
		if rng.randf() < gray:
			pigment = beard.lerp(Color("#D6CDBF"), rng.randf_range(0.24, 0.58)).darkened(0.28 * below)
			half *= 0.67
		var c := Color(pigment, minf(0.57, strengths[index] * (1.21 if shadow else 0.69)))
		if not shadow:
			# As raízes das mechas da borda voltam para dentro da
			# barba. As pontas livres continuam ligadas à mandíbula.
			var inset := smoothstep(0.61, 0.94, -q.y)
			var shift := (roots[index] - point) * inset * 0.44 - direction * length * (0.28 + inset * 0.48)
			point += shift
			tip += shift
		var width := half * (1.0 if shadow else 0.25)
		var tint := Color(c, c.a * (1.0 if shadow else 0.44))
		_fiber_pair(_fuzz, _fuzz_col, point - width, point + width, tint, Color(tint, 0.49 * tint.a), true)
		if not shadow:
			var bend := sin(26.0 * q.x + 1.4 * sin(q.y * (8.0 + wave * 6.0))) * wave_size
			var mid := point.lerp(tip, 0.46) + half * bend
			var glint := Color(pigment.lightened(0.086 * rough), c.a)
			_fiber_pair(_fuzz, _fuzz_col, mid - half, mid + half, glint, Color(c, c.a * 0.62), false)
		_fiber_pair(_fuzz, _fuzz_col, tip, tip, Color(c, 0.0), Color(c, 0.0), false)



## Os fios nascem dentro da massa, fazem a curva do maxilar e ficam
## livres da metade em diante. Usam o mesmo vínculo de fala e impacto.
func _jaw_ends(arc: PackedVector2Array, sc: Vector2, pattern: Vector4) -> void:
	if arc.size() < 2:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("beard_seed",0)),"pontas"])
	var kind := float(beard_recipe.get("sh", 0.0))
	for i in arc.size()-1:
		var count := ceili(arc[i].distance_to(arc[i+1]) * 50.0)
		for j in count:
			var p := arc[i].lerp(arc[i+1], (j + rng.randf()) / count)
			if p.y > -0.61 or p.x < 0.031:
				continue
			var sway := sin(p.x * 27.6 + pattern.x*9.2)
			var loose := (1.0 - 0.47*kind) * (0.31 + 0.69*smoothstep(0.6,0.98,-p.y))
			var dir := Vector2(0.446 - 0.79 * p.x + sway * 0.21,-1.0).normalized()
			var axis := dir.orthogonal()
			var fall := (0.074 + beard_length * 0.191) * (0.82+0.23*pattern.y) * rng.randf_range(0.59,1.21)
			var a := p - dir * fall * 1.21
			var b := p + dir * (0.019 + 0.013 * sway + 0.016*pattern.w) * loose
			var c := beard.darkened(rng.randf_range(0.38, 0.72))
			var width := rng.randf_range(0.0032, 0.009)
			var shade := Color(c,0.0)
			_fiber_pair(_fuzz,_fuzz_col,a*sc,a*sc,shade,shade,true)
			for k: float in [0.35,0.72]:
				var v := a.lerp(b,k) + axis * sway * width * sin(PI*k)
				var h := axis * width * (1.22-k*0.73)
				var light := c.lightened(0.137 if j%4 == 0 else 0.044)
				_fiber_pair(_fuzz,_fuzz_col,(v-h)*sc,(v+h)*sc,Color(c,0.64),Color(light,0.42),false)
			_fiber_pair(_fuzz,_fuzz_col,b*sc,b*sc,shade,shade,false)


## A luz quebra onde um grupo de fios vira sob a mandíbula. A ponta
## da mecha fica na malha do maxilar e usa o mesmo peso do balanço.
func _jaw_locks(roots: PackedVector2Array, alpha: PackedFloat32Array, sc: Vector2, wave: float, phase: float, salt: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("beard_seed", 0)), "maxilar"])
	var count := mini(94, roots.size())
	var wing := float(beard_recipe.get("wing", 0.0))
	var chin_salt := float(beard_recipe.get("chin_salt", 0.0))
	var natural: Color = face.get("brow_nat", beard)
	for i in count:
		var k := mini(int((i + rng.randf()) * roots.size() / count), roots.size() - 1)
		var q := roots[k] / sc
		if alpha[k] < 0.22:
			continue
		var chin := smoothstep(0.31, 0.774, q.x)
		var lower := smoothstep(0.676, 1.064, -q.y)
		var flute := phase + q.x * 22.5 + q.y * 3.9
		var grain := float(face.get("beard_flow", 0.0))
		var drop := smoothstep(0.5, 0.92, -q.y)
		var drift := 0.53 - 0.763 * chin + 0.164 * sin(flute * 0.72)
		drift = lerpf(drift, 0.144 * sin(phase + q.x * 9.0), drop * 0.64) + 0.139 * grain
		var axis := Vector2(drift, -1.0).normalized()
		var across := axis.orthogonal()
		var width := rng.randf_range(0.013, 0.029)
		var length := (0.132 + beard_length * 0.37) * rng.randf_range(0.76, 1.29)
		length *= lerpf(0.48, 1.0, smoothstep(0.18, 0.61, -q.y))
		var start := q - axis * length * (0.32 + 0.54 * lower)
		start += across * rng.randf_range(-0.031, 0.031)
		var silver := maxf(salt * 0.64, maxf(_jaw_silver(q) * wing, chin_salt * chin * lower))
		var light := (0.69 + 0.28 * cos(flute)) * (1.0 - 0.58 * lower)
		var dark := beard.lerp(natural, 0.49).darkened(0.51 + 0.11 * lower)
		var glow := beard.lerp(Color("#F7D9B6"), 0.244 * light)
		# Um sulco escuro e duas fibras de espessura desigual. A onda é
		# comum às vizinhas, mas cada ponta se abre em ritmo próprio.
		for strand in 3:
			var bright := strand == 1
			var offset := (0.0 if strand == 0 else (0.52 if bright else -0.82)) * width
			var broad := width if strand == 0 else rng.randf_range(0.0048, 0.0094)
			var variation := rng.randf_range(-0.018, 0.018)
			var tint := glow if bright else dark
			if strand != 0 and rng.randf() < silver:
				tint = beard.lerp(Color("#DFDACC"), rng.randf_range(0.26, 0.58))
			var intensity := alpha[k] * (0.59 if strand == 0 else 0.67)
			for j in 5:
				var t := j * 0.25
				var lobe := maxf(0.0, sin(PI * t))
				var sweep := sin(flute + t * 5.26) * lobe * wave * length * 0.127
				sweep += lobe * length * (0.143 * cos(flute * 0.41) + 0.106 * chin)
				var center := start + axis * length * t + across * (sweep + offset + t * variation)
				var span := across * broad * (1.1 - t) * (0.31 + lobe)
				var pigment := tint.darkened(0.17 * lower + 0.26 * (1.0 - lobe))
				var c := Color(pigment, intensity * lobe)
				var sheen_k := light * maxf(0.0, sin(PI * (t + 0.07 * cos(flute))))
				var lit := Color(pigment.lightened(0.158 * sheen_k), c.a * 0.69)
				_fiber_pair(_fuzz, _fuzz_col, (center - span) * sc, (center + span) * sc, c, lit, j == 0)


static func _jaw_silver(q: Vector2) -> float:
	return (1.0 - smoothstep(0.19, 0.54, q.x)) * smoothstep(-0.79, -0.16, q.y)


static func _temple_silver(q: Vector2) -> float:
	var halo := smoothstep(-0.41, 0.19, q.x)
	return halo * (1.0 - smoothstep(0.29, 0.77, q.y - q.x * 0.13))


## Polígono (em coordenadas locais) recortado numa grade de células de `cw` x `ch` e quebrado em
## triângulos, no formato de fita. Com vértices por dentro (e não só na borda), a cor e a
## transparência por vértice fazem degradê de verdade.
static func _grid_tri(poly: PackedVector2Array, cw: float, ch: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if poly.size() < 3:
		return out
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var y := lo.y
	while y < hi.y - 0.0001:
		var y1 := minf(hi.y, y + ch)
		var x := lo.x
		while x < hi.x - 0.0001:
			var x1 := minf(hi.x, x + cw)
			var cell := PackedVector2Array([Vector2(x, y), Vector2(x1, y), Vector2(x1, y1), Vector2(x, y1)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(poly, cell):
				if piece.size() < 3:
					continue
				var rows := _tri_rows(piece)
				if rows.is_empty():
					continue
				if not out.is_empty():
					out.append(out[out.size() - 1])
					out.append(rows[0])
				out.append_array(rows)
			x = x1
		y = y1
	return out


func _hair_tile() -> int:
	var tile := int(hair_shape.get("fiber", -1))
	return tile if tile >= 0 else clampi(int(face.get("texture", 0)), 0, 3)


## Os fios são preparados na escala da cabeça uma vez por atleta e entram
## na fita de desenho do boneco em uma só passagem. Uma fileira de área
## nula liga dois fios sem gerar triângulos no espaço entre eles.
static func _fiber_pair(pts: PackedVector2Array, colors: PackedColorArray, a: Vector2, b: Vector2, c1: Color, c2: Color, start: bool) -> void:
	if start and not pts.is_empty():
		pts.append(pts[pts.size() - 1])
		pts.append(a)
		colors.append(c1)
		colors.append(c1)
	pts.append(a)
	pts.append(b)
	colors.append(c1)
	colors.append(c2)


func _row_center(level: float, t: float, gap: float) -> Vector2:
	# A risca nasce acima da testa e respeita a altura do degradê,
	# inclusive em perfis estreitos e na fileira mais baixa.
	var x := lerpf(0.51 - 0.26 * level, -0.74, t)
	var lower := lerpf(0.565, 0.07, t) if _hair_full else lerpf(0.66, 0.48, t)
	var upper := sqrt(maxf(0.0, 1.0 - x * x)) - 0.023
	var spread := lerpf(1.0 - float(hair_shape.get("fan", 0.0)), 1.0, t)
	var y := lerpf(lower, upper, 0.5 + (level - 0.5) * spread) + signf(level - 0.5) * gap * 0.36
	y += HairShape.lane_shift(hair_shape, t, 1.0 - level) * 0.57 * sin(PI * level)
	return Vector2(x, clampf(y, lower, upper))


## A implantação conta com uma camada de pelos curtos. Os fios são
## montados uma vez e seguem na mesma fita que o cabelo durante a luta.
func _clipped_fibers(sc: Vector2) -> void:
	if _hair_side.is_empty():
		return
	var fd := int(hair_shape.get("fd", 0))
	var buzz := bool(hair_shape.get("buzz", false))
	var sa := float(hair_shape.get("sa", 0.16))
	var silver := float(_hair_style.get("wing", 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed", 7)), "máquina"])
	var density := clampf(float(face.get("hair_density", 0.83)), 0.4, 1.0)
	for i in roundi((405 if buzz else 242) * density):
		var point := Vector2(rng.randf_range(-0.94, 0.63), rng.randf_range(-0.41, 0.92 if buzz else 0.67))
		var a := point * sc
		if not Geometry2D.is_point_in_polygon(a, _hair_side):
			continue
		var k := _stub_density(point, fd, sa, bool(hair_shape.get("ridge", false)))
		if k < 0.08:
			continue
		var length := rng.randf_range(0.011, 0.036) * (0.49 + 0.61 * k)
		var tilt := -0.43 + point.y * 0.64 + 0.21 * sin(point.x * 6.0)
		var axis := Vector2(tilt + rng.randf_range(-0.19, 0.19), 1.0).normalized()
		var w := axis.orthogonal() * rng.randf_range(0.0047, 0.0093)
		var tip := a + axis * length
		var pigment := hair.darkened(0.37) if i % 4 != 1 else hair.lightened(0.146)
		if silver > 0.0 and rng.randf() < silver * _temple_silver(point):
			pigment = Color("#C9C3B8")
		var c := Color(pigment, rng.randf_range(0.31, 0.68) * sqrt(k))
		_fiber_pair(_woven, _woven_col, a - w, a + w, c, Color(c, c.a * 0.61), true)
		_fiber_pair(_woven, _woven_col, tip, tip, Color(c, 0.0), Color(c, 0.0), false)


## Nagô, tranças em S e zigue-zague seguem as mesmas curvas da foto.
## A luz alterna de lado em cada cruzamento das mechas.
## A malha compacta da luta não tem vértices suficientes para uma
## mecha fina na franja. Estes fios acompanham a curvatura da cabeça
## e ficam no mesmo lote do cabelo existente, inclusive em movimento.
func _profile_ribbons(sc: Vector2) -> void:
	var span := float(_hair_style.get("ribbon", 0.0))
	if span <= 0.0 or _hair_outer.size() < 4:
		return
	var dye := Color(String(_hair_style.get("tone", "#DBBC86")))
	var level := float(hair_shape.streak)
	var peak := 1
	for i in _hair_outer.size():
		if _hair_outer[i].y > _hair_outer[peak].y:
			peak = i
	var count := mini(peak + 2, _hair_outer.size() - 1)
	var curly := bool(hair_shape.get("curly", false))
	for i in 9:
		var offset := float(i) / 8.0
		var tone := hair.lerp(dye, 0.54 + 0.31 * cos(2.3 * i))
		for j in 11:
			var t := j * 0.1
			var u := count * t
			var k := mini(floori(u), count - 1)
			var edge := _hair_outer[k].lerp(_hair_outer[k+1], u - k)
			var wave := sin((19.0 if curly else 6.6) * t + 1.2 * offset)
			var inset := (0.12 + 0.14 * offset + 0.14 * span + wave * (0.061 if curly else 0.026)) * sin(PI * t)
			var q := edge * (0.986 - inset)
			var alpha := level * (0.5 + 0.31 * wave) * sin(PI * t) * _cap_alpha(q / sc, int(hair_shape.fd))
			var band := edge * (0.008 + 0.006 * cos(i * 5.2)) * sin(PI * t)
			_fiber_pair(_woven, _woven_col, q - band, q + band, Color(tone, alpha), Color(tone, alpha * 0.45), j == 0)


## Amostra a silhueta real do cabelo, inclusive o volume da franja.
## A profundidade é medida para dentro da curva, em raios de cabeça.
func _crown_lane(u: float, depth: float, sc: Vector2) -> Vector2:
	var at := clampf(u, 0.0, 1.0) * (_hair_outer.size() - 1.001)
	var k := int(at)
	var point := _hair_outer[k].lerp(_hair_outer[k + 1], at - k) / sc
	return point - point.normalized() * depth


## Feixes côncavos. A raiz escurece onde o cabelo se sobrepõe e a
## aresta curva pega um reflexo curto, visível mesmo no plano da luta.
## Posição, textura e corte vêm da própria ficha. As fitas são estáticas
## em coordenadas locais, portanto entram no mesmo lote que os fios.
func _profile_locks(sc: Vector2) -> void:
	if _hair_outer.size() < 3 or bool(hair_shape.get("ridge", false)):
		return
	if int(hair_shape.get("rows", 0)) > 0:
		return
	var pulled := tie > 0 or int(hair_shape.get("bun", 0)) > 0
	var tile := _hair_tile()
	var coil := tile >= 2 and not pulled
	var fd := int(hair_shape.get("fd", 0))
	var front := float(hair_shape.get("front", 0.0))
	var top := float(hair_shape.get("top", 0.1))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed", 7)), "mechas"])
	var arched := float(hair_shape.get("lift", 0.0)) > 0.0
	var g: Vector4 = _hair_style.get("growth",Vector4.ZERO)
	var n := 58 if coil else 38
	var pivot := Vector2(-0.854, 0.197 + (0.41 * _pony_height if _pony_drop > 0.0 else 0.0))
	if tie == 1 or tie == 2:
		pivot = Vector2(-0.71, 0.19)
	for i in n:
		var pos := (i + rng.randf()) / n
		var start_u := 0.035 + pos * (0.895 if coil else 0.726)
		var p := _crown_lane(start_u, 0.0, sc)
		var normal := p.normalized()
		var axis := Vector2(-normal.y, normal.x)
		var dye := _local_hair_dye(hair, p * sc)
		var root := dye.darkened(0.73)
		var glint := dye.lightened(rng.randf_range(0.221, 0.38)).lerp(Color("#98ADC8"), 0.08)
		var reflected := smoothstep(0.37, 0.823, pos)
		glint = glint.lerp(Color("#D4AC8B").lerp(Color("#A7BDD7"), reflected), 0.217)
		var swing := rng.randf_range(0.83, 1.27)
		var angle := rng.randf() * TAU
		var width := rng.randf_range(0.029, 0.066)
		var sink := width * 0.74 + (0.097 + 0.056*g.z) * rng.randf()
		var start := p - normal * sink
		var end := pivot + Vector2(0.11 * cos(angle), 0.12 * sin(angle))
		if pulled:
			start = Vector2(0.2 + 0.41 * pos, 0.4 + 0.34 * pos + rng.randf_range(-0.039, 0.037))
			if pos > 0.76:
				start.x -= (pos - 0.76) * 2.9
				start.y += (pos - 0.76) * 0.91
			width *= 0.88
			# A sombra da mecha vizinha reduz o brilho das fibras
			# puxadas até o elástico, sobretudo nos cabelos claros.
			dye = dye.darkened(0.17 + 0.16 * sin(PI * pos))
		elif coil:
			start -= normal * rng.randf_range(0.0, minf(0.19, top + 0.073))
			width *= 1.11 if tile == 2 else 0.87
		var path := PackedVector2Array()
		var steps := 10 if coil else 9
		for j in steps + 1:
			var t := float(j) / steps
			var q := start
			if pulled:
				q = start.lerp(end, t)
				q.y += (0.143 + 0.076 * pos + 0.044 * g.y) * sin(PI * t) * (1.0 - t * 0.48)
				q.y += 0.024 * sin(t * 6.31 + 4.1 * pos + 2.0 * g.x) * sin(PI * t)
			elif coil:
				var theta := angle + t * (2.66 + 1.29 * swing)
				var hook := axis * (cos(theta) * (1.18 - 0.33 * t) + t * 0.72)
				hook += normal * (sin(theta) * 0.721 - t * 0.212)
				q += hook * swing * (0.082 if tile == 2 else 0.059) * (0.87 + 0.51*g.z)
			else:
				var span := (0.332 if arched else 0.239) * swing
				var from := minf(start_u, 0.987 - span)
				var forward := front > 0.45 and pos < 0.37
				var bend := (0.052 if tile == 1 else 0.027) * sin(6.84 * t + pos * 12.42 + g.x)
				var inset := sink + 0.091 * t * t + (bend - 0.038*g.z) * sin(t * PI)
				q = _crown_lane(from + span * (1.0 - t if forward else t), inset, sc)
			path.append(q)
		# Duas metades partilham a crista. O reflexo ocupa só um
		# trecho de cada arco e se desfaz até a borda das fibras.
		for side: float in [-1.0, 1.0]:
			for j in steps + 1:
				var t := float(j) / steps
				var q := path[j]
				var axis2 := (path[mini(steps, j + 1)] - path[maxi(0, j - 1)]).normalized()
				var shape := maxf(0.0, sin(PI * t))
				var roll := _face_lobe(t - 0.529 - 0.199 * sin(angle), q.y - 0.841, 0.19, 0.521)
				var vis := shape * _cap_alpha(q, fd)
				var facing := HairShape.strand_gloss(axis2, Vector2(0.39, 0.92), 0.12 * sin(angle))
				var gloss := (roll * (0.19 + 0.61 * facing) + 0.12 * facing) * (0.68 if coil else 0.78)
				var center := dye.lerp(glint, clampf(gloss, 0.0, 1.0))
				var margin := root if side > 0.0 else root.lerp(dye, 0.56)
				var half := axis2.orthogonal() * width * shape * side
				var a := Color(center, 0.92 * vis)
				var b := Color(margin, vis * (0.72 if side > 0.0 else 0.086))
				_fiber_pair(_woven, _woven_col, q * sc, (q + half) * sc, a, b, j == 0)


## Na vista de perfil, cada mecha acompanha o arco da cabeça. A
## distância ao arco muda de sinal nos últimos fios da silhueta.
## Preparado uma única vez junto com o lote já usado pelo movimento.
func _profile_flyaways(sc: Vector2) -> void:
	if _hair_outer.size() < 4 or bool(hair_shape.get("buzz",false)):
		return
	var tied := tie > 0 or int(hair_shape.get("bun",0)) > 0
	var rows := int(hair_shape.get("rows",0))
	var curl := not tied and _hair_tile() >= 2
	var fd := int(hair_shape.fd)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed",7)),"contorno"])
	var g: Vector4 = _hair_style.get("growth",Vector4.ZERO)
	var count := 14 if rows > 0 else 42
	var ridge := bool(hair_shape.get("ridge",false))
	var slack := 0.34 if tied or rows > 0 else (0.87 if curl else 0.62)
	for i in count:
		var u := (i + rng.randf()) / count
		var span := rng.randf_range(0.049,0.183) * (0.52 if curl else 1.0)
		var start := minf(0.047+u*0.834,1.0-span)
		var radius := rng.randf_range(0.069,0.126)
		var rise := rng.randf_range(0.0,0.071) * slack * (0.49+0.77*g.z)
		var lift := rise if i % 3 != 0 else -0.079
		var forward := float(hair_shape.front) > 0.38 and start < 0.27
		var phase := u * 29.7 + g.w * 6.01
		var tint := _local_hair_dye(hair,_crown_lane(u,0.06,sc)*sc)
		var highlight := tint.lerp(Color("#F5CFA0") if u < 0.46 else Color("#9ABDE4"),rng.randf_range(0.12,0.33))
		var fade := 0.4 if ridge else 0.83
		var width := rng.randf_range(0.007,0.019)
		for k in 8:
			var t := k / 7.0
			var weight := maxf(0.0,sin(t*PI))
			var s := start + span * (1.0-t if forward else t)
			var depth := radius - (radius + lift) * weight
			var q := _crown_lane(s,depth,sc)
			var n := q.normalized()
			if curl:
				q += n.orthogonal() * (0.024*sin(7.8*t + phase)) * weight
			var cover := _cap_alpha(q,fd)*fade*weight
			var arc := 0.5+0.5*cos(phase + 5*t)
			var light := tint.lerp(highlight,0.27+0.73*arc)
			var shade := tint.darkened(0.49)
			var off := n * width * weight
			_fiber_pair(_woven,_woven_col,(q-off)*sc,(q+off)*sc,Color(shade,0.52*cover),Color(light,0.74*cover),k==0)
	# Os fios curtos da têmpora se curvam para dentro do penteado.
	if _hair_edge.size() < 15:
		return
	for i in 28:
		var lane := lerpf(10.0,_hair_edge.size()-1.001,(i+rng.randf())/28.0)
		var a := _hair_edge[int(lane)]
		var b := _hair_edge[int(lane)+1]
		var root := a.lerp(b,fposmod(lane,1.0))
		var tangent := (b-a).normalized()
		var normal := Vector2(-tangent.y,tangent.x)
		var direction := normal.lerp(Vector2(-0.73,0.68),0.64 if tied else 0.44).normalized()
		var drift := rng.randf_range(-0.023,0.036)
		var length := rng.randf_range(0.076,0.193)
		var tint := hair.darkened(0.51).lerp(skin,0.144)
		var k := rng.randf_range(0.2,0.59)
		for m in 5:
			var t := m/4.0
			var arc := maxf(0.0,sin(PI*t))
			var q := root + direction*lerpf(drift,length,t)
			q += tangent * (g.x*0.023 + 0.019*sin(lane*4.7))*arc
			var half := direction.orthogonal()*arc*0.011
			var alpha := k * arc * _cap_alpha(q/sc,fd)
			_fiber_pair(_woven,_woven_col,q-half,q+half,Color(tint,alpha),Color(tint,0.11*alpha),m==0)


## Costeleta contínua com os fios da têmpora. Em corte navalhado a
## ligação se interrompe acima do arco da orelha. No cabelo preso,
## os fios curtos nascem voltados para trás.
func _temple_fibers(sc: Vector2) -> void:
	if _hairline.size() < 13 or bool(hair_shape.get("ridge", false)):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed", 7)), "costeleta"])
	var fd := int(hair_shape.get("fd", 0))
	var wing := float(_hair_style.get("wing", 0.0))
	var beard_side := float(beard_recipe.get("sd", 0.0))
	var cheek := _hairline[9].y if fem else -0.07 - 0.227 * beard_side
	var count := 24 if fem else 34
	for i in count:
		var level := (float(i) + rng.randf()) / count
		var y := lerpf(cheek, 0.322, level)
		var area := smoothstep(-0.164, 0.193, y)
		var mid := 0.143 + 0.048 * area + 0.026 * sin(level * 6.4)
		var width := 0.023 + 0.039 * smoothstep(0.0, 0.44, level)
		var x := mid + width * rng.randf_range(-1.0, 1.0)
		var lean := -0.021 + 0.016 * cos(i * 3.31) - area * 0.052
		var root := Vector2(x, y) * sc
		var end := root + Vector2(lean, rng.randf_range(0.052, 0.146)) * sc
		var amount := _stub_density(Vector2(x, y), fd, 0.18, false)
		var fade := float(beard_recipe.get("fd", 0.0))
		var throat := beard_side * (1.0 - smoothstep(-0.19, 0.089, y)) * (1.0 - fade * 0.72)
		amount = maxf(amount, throat) * smoothstep(0.0, 0.21, level)
		var tint := (beard.lerp(hair, area) if beard_side > 0.0 else hair).darkened(0.34)
		if i % 4 == 1:
			tint = tint.lightened(0.089 + 0.121 * area)
		if rng.randf() < wing * 0.73:
			tint = Color("#B8B3AD")
		var c := Color(tint, amount * rng.randf_range(0.27, 0.67))
		var d := Vector2(0.006 + 0.004 * amount, 0.0)
		var middle := root.lerp(end, 0.53) + Vector2(0.013 * sin(level * 7.3), 0.0)
		_fiber_pair(_woven, _woven_col, root, root, Color(c, 0.0), Color(c, 0.0), true)
		_fiber_pair(_woven, _woven_col, middle - d, middle + d, c, Color(c, c.a * 0.41), false)
		_fiber_pair(_woven, _woven_col, end, end, Color(c, 0.0), Color(c, 0.0), false)


func _comb_fibers(sc: Vector2) -> void:
	# O brilho corre dentro das mechas. Os arcos são preparados em
	# coordenadas locais uma vez, sem polilinhas grossas a cada quadro.
	for fl: Array in _hair_flow:
		var line: PackedVector2Array = fl[0]
		var tone := float(fl[1])
		var shade := _strand_col(_local_hair_dye(hair, line[0]), tone)
		var width := float(fl[2]) * (0.011 if tone > 0.0 else 0.023)
		for i in line.size():
			var t := i / float(line.size() - 1)
			var arc := sin(PI * t)
			var axis := line[mini(i + 1, line.size() - 1)] - line[maxi(0, i - 1)]
			var half := axis.normalized().orthogonal() * (width * arc)
			var color := Color(shade, shade.a * arc * _cap_alpha(line[i] / sc, int(hair_shape.fd)) * 0.83)
			_fiber_pair(_woven, _woven_col, line[i] - half, line[i] + half, color, Color(color, color.a * 0.19), i == 0)
	_hair_flow.clear()
	if _hair_outer.is_empty() or int(hair_shape.get("rows", 0)) > 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed", 7)), "perfil"])
	var curly := not _hair_tuft.is_empty()
	var density := clampf(float(face.get("hair_density", 0.83)), 0.48, 1.0)
	# Pequenos feixes nascem abaixo do recorte e terminam na direção
	# do penteado. O reflexo aparece só na curvatura de cada feixe.
	for i in roundi(37 * density):
		var x := rng.randf_range(0.0, _hair_outer.size() - 1.001)
		var a := _hair_outer[int(x)].lerp(_hair_outer[int(x) + 1], fposmod(x, 1.0))
		var normal := (a / sc).normalized()
		var along := Vector2(-normal.y, normal.x)
		var base := _local_hair_dye(hair, a)
		var shade := base.darkened(0.54) if i % 3 == 0 else base.lightened(0.254 if i % 5 == 0 else 0.127)
		var arc := rng.randf_range(0.11, 0.291)
		var drag := rng.randf_range(-0.011, 0.056)
		var center := a - normal * rng.randf_range(0.053, 0.163)
		var curl := rng.randf_range(0.022, 0.059)
		for j in 6:
			var t := j / 5.0
			var u := sin(PI * t)
			var local := along * (arc * t) - normal * (drag + t * t * 0.104)
			if curly:
				local = curl * (along * cos(t * 5.23) + normal * sin(t * 5.23))
			var pt := center + local * sc
			var off := normal * (0.009 * u)
			var tint := Color(shade, u * (0.59 if curly else 0.58) * _cap_alpha(pt / sc, int(hair_shape.fd)))
			_fiber_pair(_woven, _woven_col, pt - off, pt + off, tint, Color(tint, tint.a * 0.17), j == 0)
	if _hair_edge.is_empty():
		return
	for i in 34:
		var k := rng.randf_range(2.0, _hair_edge.size() - 1.001) if i % 3 == 0 else rng.randf_range(11.0, _hair_edge.size() - 1.001)
		var root := _hair_edge[int(k)].lerp(_hair_edge[int(k) + 1], fposmod(k, 1.0))
		var angle := clampf(-root.x - 0.41, -0.76, 0.62) + rng.randf_range(-0.19, 0.19)
		var axis := Vector2(angle, 1.0).normalized()
		var start := root + axis * rng.randf_range(-0.014, 0.021)
		var tip := root + axis * rng.randf_range(0.091, 0.196)
		var off := axis.orthogonal() * rng.randf_range(0.0029, 0.0061)
		var fade := _stub_density(root / sc, int(hair_shape.fd), 0.16, false)
		var c := Color(hair.darkened(0.21), rng.randf_range(0.126, 0.439) * fade)
		_fiber_pair(_woven, _woven_col, start, start, Color(c, 0.0), Color(c, 0.0), true)
		var roll := start.lerp(tip, 0.38) + Vector2(0.019, 0.009) * sin(k * 2.3)
		_fiber_pair(_woven, _woven_col, roll - off, roll + off, c, Color(c, c.a * 0.7), false)
		_fiber_pair(_woven, _woven_col, tip, tip, Color(c, 0.0), Color(c, 0.0), false)


## Ondas de escova rente à cabeça. Os arcos partem do redemoinho e
## comprimem na curva da testa. A faixa lateral limita cada crista.
func _scalp_waves(sc: Vector2) -> void:
	var g: Vector4 = _hair_style.get("growth", Vector4.ZERO)
	var pole := Vector2(-0.39 + 0.135 * g.x, 0.86 + 0.035 * g.y)
	var fd := int(hair_shape.fd)
	var sa := float(hair_shape.sa)
	for row in 9:
		var radius := 0.12 + row * (0.123 + 0.018 * g.z)
		for shade in 2:
			for j in 38:
				var a := lerpf(-0.55, 3.34, j / 37.0)
				var radial := Vector2(cos(a), -sin(a) * 0.83)
				var bend := 0.021 * sin(a * 8.1 + radius * 3.21) + 0.008 * cos(a * 15.7 + g.y)
				var q := pole + radial * (radius + bend - 0.034 * shade)
				var k := _stub_density(q, fd, sa, false) * smoothstep(0.1, 0.59, q.y)
				if not Geometry2D.is_point_in_polygon(q * sc, _hair_side):
					k = 0.0
				var sheen := 0.64 + 0.36 * sin(7.31 * a - row * 0.42)
				var tint := Color(hair.darkened(0.81), k * 0.63) if shade == 0 else Color(hair.lightened(0.18), k * sheen * 0.49)
				var side := radial * (0.063 if shade == 0 else -0.044)
				_fiber_pair(_woven, _woven_col, q * sc, (q + side) * sc, tint, Color(tint, 0.0), j == 0)


func _prep_salon(sc: Vector2) -> void:
	_woven.clear()
	_woven_col.clear()
	if bald or hair_shape.is_empty():
		return
	_clipped_fibers(sc)
	if bool(hair_shape.get("waves", false)):
		_scalp_waves(sc)
		return
	_profile_locks(sc)
	_temple_fibers(sc)
	_comb_fibers(sc)
	_profile_ribbons(sc)
	_profile_flyaways(sc)
	var rows := int(hair_shape.get("rows", 0))
	var tied := tie == 1 or tie == 2
	if rows > 0 and not tied:
		# A câmera de lado vê a metade do couro voltada à lente.
		# A distância entre as divisões encurta na curva da coroa.
		var visible := maxi(2, ceili(rows * 0.57))
		var step := (0.74 if _hair_full else 0.43) / visible
		var gap := float(hair_shape.get("gap", 0.0))
		var count := 52
		var hw := minf(0.112, step * 0.57)
		var ink := hair.darkened(0.62)
		var lit := hair.lightened(0.276)
		var thread := int(hair_shape.get("twine", 0))
		if thread > 0:
			lit = lit.lerp(Color(String(_hair_style.get("tone", "#D6A86A"))), 0.32 if thread == 1 else 0.52)
		for i in visible:
			var lane := (i + 0.52) / visible
			var level := sin(lane * 1.37)
			var feed := int(_hair_style.get("feed", 0))
			var gauge := 1.0 if feed == 0 else (0.54 if (i + feed) % 2 == 1 else 1.14)
			# Duas metades cruzam a mesma crista. A parte de baixo
			# recebe sombra da de cima e as pontas somem no cabelo.
			for sign_x: float in [-1.0, 1.0]:
				for j in count + 1:
					var t := float(j) / count
					var pt := _row_center(level, t, gap)
					var dir := Vector2(1.0, -pt.x * level + 0.3 * (1.0 - level)).normalized().orthogonal()
					var phase := cos(j * PI * 0.46 + 1.64 * i) * sign_x
					var weight := pow(maxf(0.0, sin(PI * t)), 0.63)
					var offset := dir * sc * hw * (0.36 + 0.64 * weight) * gauge * (1.0 - 0.36 * lane * lane)
					var center := pt * sc
					var peak := 0.71 + 0.215 * cos(5.7 * t + 1.44 * i)
					var ca := ink.lerp(lit, (0.51 + 0.49 * phase) * peak)
					var cb := ink.lerp(lit, 0.105 - 0.095 * phase)
					var opacity := smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(0.76, 1.0, t))
					_fiber_pair(_woven, _woven_col, center + offset * 0.245 * phase * sign_x, center + offset * sign_x * (0.95 + 0.095 * phase), Color(ca, opacity), Color(cb, opacity), j == 0)
			for j in 17:
				var t := j / 16.0
				var seam := _row_center(sin(i * 1.37 / visible), t, gap) * sc
				var color := Color(skin.lerp(hair, 0.21), 0.49 * sin(PI * t))
				_fiber_pair(_woven, _woven_col, seam, seam - Vector2(0, minf(0.027, hw * 0.61)), color, Color(skin, 0.0), j == 0)
		return
	var streak := float(hair_shape.get("streak", 0.0))
	var sweep := float(hair_shape.get("locks", 0))
	var clipped := not _hair_full
	var tile := _hair_tile()
	var curly := tile >= 2 and not tied
	var flow := int(hair_shape.get("flow", 0))
	var density := clampf(float(face.get("hair_density", 0.83)), 0.4, 1.0)
	var count := roundi((34 if _hair_full else 24) * density)
	var span := float(_hair_style.get("ribbon", 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed", 7)), "redemoinho"])
	if bool(hair_shape.get("buzz", false)) or bool(hair_shape.get("ridge", false)):
		return
	for i in count:
		var q := (i + rng.randf()) / count
		var lit := rng.randf() < 0.49
		var shade := hair.lightened(0.268) if lit else hair.darkened(0.8)
		if streak > 0.0 and ((span == 0.0 and i % 6 < 2) or (span > 0.0 and q <= span and i % 3 != 1)):
			shade = shade.lerp(Color(String(_hair_style.get("tone", "#D4A472"))), streak * rng.randf_range(0.43, 0.76))
		var alpha := rng.randf_range(0.19, 0.42)
		var offset := rng.randf_range(0.0, 0.17)
		var size := rng.randf_range(0.59, 0.81)
		var width := rng.randf_range(0.012, 0.026)
		for j in 9:
			var u := j / 8.0
			var t := u * size + offset
			var a := deg_to_rad(lerpf(57.0, 141.0, q))
			var x := 0.96 * cos(a)
			var y := 0.94 * sin(a)
			var center := Vector2(x, y)
			if curly:
				var theta := TAU * (q * 13.0 + t * 1.14)
				center *= 0.84 + offset * 1.25
				center += Vector2(cos(theta), sin(theta)) * (0.063 if tile == 2 else 0.04)
			else:
				var target := Vector2(-0.66 + x * 0.44 + sweep * 0.18, 0.53 if clipped else 0.28)
				if x > 0.1 and not tied:
					target.x += (0.94 if flow == 3 else (0.45 if flow == 1 else 0.71)) * x
				center = center.lerp(target, t)
				center.y += (0.21 if not clipped else 0.1) * sin(PI * t)
				if tile == 1:
					center.y += 0.035 * sin(TAU * t + q * 15.0)
			var vis := _cap_alpha(center, int(hair_shape.get("fd", 0)))
			var col := Color(shade, sin(PI * u) * alpha * vis)
			var delta := Vector2(0.004, width) * sin(PI * u)
			_fiber_pair(_woven, _woven_col, (center - delta) * sc, (center + delta) * sc, col, Color(col, col.a * 0.28), j == 0)


## Mechas, cachos, pontas e brilho do cabelo (1.46). Antes o cabelo era um capacete liso de uma cor
## com contorno redondo; agora o liso mostra os fios correndo do redemoinho para a nuca, com pontas
## soltas na franja e na nuca, e o crespo quebra a silhueta em tufos. Sorteio próprio, com semente
## do rosto: não mexe no sorteio da luta.
func _prep_hair_detail(sc: Vector2) -> void:
	_hair_flow = []
	_hair_tuft = []
	_hair_tips = []
	_hair_sheen = PackedVector2Array()
	_hang_flow = []
	if _hair_outer.size() < 3:
		return
	var tex := _hair_tile()
	var hs := hair_shape
	var short := float(hs.get("top", 0.0)) < 0.12 and float(hs.get("side", 0.0)) < 0.1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(face.get("hair_seed", 7)), tex, int(face.get("style", 0)), "fios"])
	var n_out := _hair_outer.size()
	# Raio do volume em cada ponto do contorno, para as mechas andarem por dentro dele.
	var outer_r := PackedFloat32Array()
	var outer_a := PackedFloat32Array()
	for q in _hair_outer:
		var u := q / sc
		outer_r.append(u.length())
		outer_a.append(atan2(u.y, u.x + 0.02))
	var buzz := int(hs.get("rows", 0)) > 0 or (float(hs.get("top", 0.0)) < 0.06 and float(hs.get("side", 0.0)) < 0.06)
	if tex >= 2 and not buzz:
		# Crespo e cacheado: tufos pela borda (a silhueta deixa de ser um arco liso) e cachinhos por
		# dentro, cada um com um lado de luz e outro de sombra. No curtinho os tufos são miúdos.
		var tsz := clampf(float(hs.get("top", 0.1)) * 0.55, 0.035, 1.0)
		var step := (0.075 if tex == 3 else 0.095) * minf(1.0, tsz / 0.06 * 0.8 + 0.2)
		var acc := 0.0
		for i in range(1, n_out):
			var a := _hair_outer[i - 1]
			var b := _hair_outer[i]
			var seg := a.distance_to(b)
			while acc < seg:
				var p := a.lerp(b, acc / maxf(seg, 0.0001))
				var nrm := (p / sc).normalized() * sc
				var taper := _cap_alpha(p / sc, int(hs.get("fd", 0)))
				taper *= smoothstep(0.543,0.84,p.y) if p.x > 0.429 else 1.0
				if int(hs.fd) > 0:
					taper *= smoothstep(0.14, 0.52, p.y)
				var rr := minf(tsz, 0.064 if tex == 3 else 0.077) * rng.randf_range(0.61, 1.47)
				rr *= 0.11 + 0.89 * taper
				if rr < 0.014:
					acc += step
					continue
				_hair_tuft.append([p - nrm * rr * rng.randf_range(0.403, 0.827), rr, rng.randf_range(-1.0, 1.0)])
				acc += step * rng.randf_range(0.8, 1.2)
			acc -= seg
		var coils := (18 if tex == 3 else 12) / (2 if short else 1)
		for _k in coils:
			var i2 := rng.randi_range(0, n_out - 1)
			var depth := rng.randf_range(0.25, 0.85)
			var p2 := (_hair_outer[i2] / sc).normalized() * lerpf(1.0, outer_r[i2], depth) * sc
			var ang := rng.randf() * TAU
			var cr := minf(tsz * 0.8, 0.045 if tex == 3 else 0.06) * rng.randf_range(0.8, 1.25)
			var arc := PackedVector2Array()
			for s in 7:
				var aa := ang + float(s) * 0.64
				arc.append(p2 + Vector2(cos(aa) * (1.04 - s * 0.044), sin(aa) * 0.77 + s * 0.084) * cr * sc)
			_hair_flow.append([arc, rng.randf_range(-1.0, 0.61), 0.48])
	else:
		# Liso e ondulado: mechas em camadas, paralelas ao contorno, cada uma começando e terminando
		# num ponto diferente, afinando nas pontas. A ondulada balança um pouco.
		var layers := 0 if buzz else (2 if short else 3)
		var per := 3 if short else 4
		for L in layers:
			var depth2 := (float(L) + 0.5) / float(layers)
			for _m in per:
				var i0 := rng.randi_range(0, maxi(0, n_out - 4))
				var span := rng.randi_range(2, 4) if short else rng.randi_range(3, maxi(3, n_out / 2))
				var i1 := mini(n_out - 1, i0 + span)
				var line := PackedVector2Array()
				var jit := rng.randf_range(-0.06, 0.06)
				for i3 in range(i0, i1 + 1):
					var u2 := _hair_outer[i3] / sc
					var rad := lerpf(1.0, outer_r[i3], clampf(depth2 + jit, 0.08, 0.92))
					var wav := 0.0
					if tex == 1:
						wav = 0.03 * sin(float(i3) * 1.3 + float(L) * 2.0)
					line.append(u2.normalized() * (rad + wav) * sc)
				if line.size() >= 2:
					# No curto, mecha curta e fraca: as compridas paralelas ao contorno liam como
					# os frisos de um capacete.
					_hair_flow.append([line, rng.randf_range(-1.0, 1.0), 0.7 if short else 1.0])
		if not short and not buzz:
			# Pontas soltas: na franja (frente) e na nuca (atrás), mechas finas saindo do volume.
			for e2 in 2:
				var base_i := 0 if e2 == 0 else n_out - 1
				var inward := 1 if e2 == 0 else -1
				for _t in (3 if e2 == 0 else 4):
					var bi := clampi(base_i + inward * rng.randi_range(0, 2), 0, n_out - 1)
					var p3 := _hair_outer[bi]
					if _cap_alpha(p3 / sc, int(hs.get("fd", 0))) < 0.53 or tie > 0 or (e2 == 1 and int(hs.fd) > 0):
						continue
					var nn := (p3 / sc).normalized()
					var tang := Vector2(-nn.y, nn.x) * float(-inward)
					var ln := rng.randf_range(0.1, 0.2)
					var tip := (p3 / sc + (tang * 0.7 + nn * 0.1 + Vector2(0, -0.35)).normalized() * ln) * sc
					_hair_tips.append([p3 - nn * sc * 0.04 - tang * sc * 0.035, p3 - nn * sc * 0.04 + tang * sc * 0.035, tip])
		# Faixa de brilho: um arco claro no alto do volume, onde a luz de cima bate de chapa.
		for i4 in n_out:
			var ang2 := outer_a[i4]
			if ang2 > deg_to_rad(62.0) and ang2 < deg_to_rad(132.0):
				var u3 := _hair_outer[i4] / sc
				_hair_sheen.append(u3.normalized() * lerpf(1.0, outer_r[i4], 0.62) * sc)
	# Cabelo solto pelas costas: fios descendo do alto até as pontas, por dentro da mecha.
	if _pony_drop > 0.0:
		var tint := Color(String(_hair_style.get("tone", "#D4A472")))
		for i in 20:
			var lane := (i + rng.randf_range(0.12, 0.88)) / 20.0
			var t_end := rng.randf_range(0.89, 1.089)
			var fiber := PackedVector2Array()
			for j in 23:
				var t := t_end * j / 22.0
				var across := lane + 0.083 * sin(t * 9.0 + i) + signf(lane - 0.5) * 0.21 * t * t
				fiber.append(_pony_point(t, across) * sc)
			var shade := hair.lerp(tint, float(_hair_style.get("streak", 0.0)) * (0.72 if i % 4 == 0 else 0.0))
			if i % 5 == 2:
				shade = shade.lightened(0.099)
			_hang_flow.append([fiber, rng.randf_range(-0.64, 0.63), rng.randf_range(0.25, 0.76), shade])
	elif not _hair_hang.is_empty():
		var bot := 0.0
		for q2 in _hair_hang:
			bot = minf(bot, q2.y)
		for k2 in 13:
			var x0 := lerpf(-0.94, -0.59, (float(k2) + rng.randf_range(0.2, 0.8)) / 13.0) * sc.x
			var y1 := bot * rng.randf_range(0.73, 1.056)
			var bend := rng.randf_range(-0.029, 0.029) * (2.0 if tex >= 1 else 1.0)
			var line2 := PackedVector2Array()
			for s2 in 5:
				var f := float(s2) / 4.0
				line2.append(Vector2(x0 + bend * sin(f * PI * (1.5 if tex >= 1 else 1.0)) * sc.x - f * 0.04, lerpf(0.05 * sc.y, y1, f)))
			_hang_flow.append([line2, rng.randf_range(-0.83, 0.71), rng.randf_range(0.37, 0.85)])


## Cor por vértice em coordenadas da cabeça. A sombra na raiz e o brilho irregular
## acompanham a pose, inclusive no replay, sem gerar textura a cada quadro.
static func _fiber_uv(points: PackedVector2Array, tile: int) -> PackedVector2Array:
	var uv := PackedVector2Array()
	# Aproveita o ladrilho inteiro sem repetir o último pixel em barbas
	# compridas e rabos de cavalo. A malha carrega os UV durante o balanço.
	var left := -0.05
	var right := 0.4
	var bottom := -0.38
	var top := 0.0
	for q in points:
		left = minf(left, q.x)
		right = maxf(right, q.x)
		top = maxf(top, q.y)
		bottom = minf(bottom, q.y)
	for q in points:
		var x := 0.012 + 0.976 * inverse_lerp(left, right, q.x)
		var y := 0.012 + 0.976 * inverse_lerp(top, bottom, q.y)
		uv.append(Vector2((tile % 3 + x) * 256.0 / ATLAS_W, (FIBER_Y + (tile / 3 + y) * 128.0) / SHADE_H))
	return uv


## Contorno fechado arredondado (Chaikin): tira as quinas do cabelo solto e do rabo de cavalo.
static func _smooth_loop(poly: PackedVector2Array, iters: int) -> PackedVector2Array:
	var cur := poly
	if cur.size() < 3:
		return cur
	for _it in iters:
		var out := PackedVector2Array()
		var n := cur.size()
		for i in n:
			var a := cur[i]
			var b := cur[(i + 1) % n]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		cur = out
	return cur


static func _fiber_colors(points: PackedVector2Array, base: Color) -> PackedColorArray:
	var colors := PackedColorArray()
	for p in points:
		var light := smoothstep(-0.79, 1.28, p.y - p.x * 0.21)
		var grain := 0.69 + 0.31 * sin(p.x * 22.0 + p.y * 7.0)
		var sheen_k := _face_lobe(p.x + 0.28, p.y - 0.79 + 0.41*p.x*p.x, 0.594, 0.143)
		var tint := base.darkened(0.382).lerp(base.lightened(0.17), light * grain)
		colors.append(tint.lerp(Color("#C8D7EF"), 0.23 * grain * sheen_k))
	return colors


static func _face_lobe(x: float, y: float, width: float, height: float) -> float:
	var a := x / width
	var b := y / height
	return exp(-a * a - b * b)


## Luz local sobre o perfil. A grade é feita uma única vez por rosto e
## recortada no contorno que já contém o nariz e o maxilar individuais.
## A textura da cabeça e a iluminação da arena continuam visíveis por baixo.
func _prepare_face_planes(contour: PackedVector2Array) -> void:
	var rows := 28
	var cols := 17
	var points := PackedVector2Array()
	var tint := PackedColorArray()
	var bone := clampf(float(face.get("cheekbone", 0.8)), 0.31, 1.35)
	var pad := float(face.get("cheek_pad", 0.78))
	var lean := (1.0 - float(face.get("fat", 0.22)) * 0.78) * (1.23 - 0.28 * float(face.get("buccal", 0.9)))
	var jaw := float(face.get("masseter", 0.9))
	var chin := float(face.get("chin_pad", 1.0))
	var slope := clampf(float(face.get("malar_angle", 0.19)), 0.03, 0.4)
	var arch := clampf(float(face.get("arch_relief", 0.43)), 0.0, 1.0)
	var temple := float(face.get("temple_bias", 0.0)) * dir
	var span := clampf(float(face.get("maxilla_span", 1.0)), 0.82, 1.18)
	var bags := clampf(float(face.get("eyebags", 0.0)), 0.0, 1.0)
	var peak := _socket_center - Vector2(0.15 * float(face.get("malar_width", 1.0)), float(face.get("malar_height", 0.16)))
	peak.y += dir * float(face.get("malar_tilt", 0.0))
	var age_k := float(face.get("aging", 0.0))
	var cheek := peak - Vector2(-0.076, 0.133 + float(face.get("cheek_drop", 0.0)))
	var shadow := _tone(skin, 0.33).lerp(Color("#542325"), 0.155)
	var shine := skin.lightened(0.32)
	# A borda sob o queixo acompanha o contorno individual, mesmo
	# nos planos em que o perfil só ocupa alguns pixels.
	_jaw_rim.clear()
	_jaw_tint.clear()
	for i in range(1, contour.size() - 1):
		var pos := contour[i] / _skull_scale
		if pos.y >= -0.417 or pos.x <= -0.324:
			continue
		var down := smoothstep(0.42, 0.77, -pos.y)
		var wrap := smoothstep(-0.32, 0.016, pos.x)
		var inset := Vector2(0.13, -0.12) - pos
		var side := smoothstep(0.56, 0.74, pos.x)
		var falloff := lerpf(0.106, 0.177, down) * (1.0 - 0.23 * side)
		_jaw_rim.append(contour[i])
		_jaw_rim.append((pos + inset.normalized() * falloff) * _skull_scale)
		_jaw_tint.append(Color(shadow.darkened(0.42), down * wrap * (0.57 - 0.24 * side)))
		_jaw_tint.append(Color(shadow, 0.0))
	var phase := float(int(face.get("texture_seed", 0)) % 44)
	var hinge_row := clampi(floori(inverse_lerp(0.618, -0.887, _hp[10].y + 0.021) * rows), 0, rows)
	for j in rows + 1:
		var v := float(j) / rows
		var y := lerpf(0.618, -0.887, v)
		var x1 := 0.0
		var x0 := 0.055 + 0.341 * smoothstep(0.53, 0.89, -y)
		for i in range(2, contour.size()):
			var a := contour[i - 1] / _skull_scale
			var b := contour[i] / _skull_scale
			if a.y > y and b.y <= y:
				x1 = lerpf(a.x, b.x, inverse_lerp(a.y, b.y, y)) - 0.016
				break
		x1 = maxf(x0, x1)
		for i in cols + 1:
			var u := float(i) / cols
			var x := lerpf(x0, x1, u)
			var ex := x - _socket_center.x
			var ey := y - _socket_center.y
			var z := -0.363 * _face_lobe(ex, ey - 0.029, 0.223, 0.142)
			z += (0.19 + 0.19 * arch) * _face_lobe(ex - 0.037, ey - 0.198, 0.216, 0.094)
			z -= 0.22 * lean * _face_lobe(ex + 0.32 - temple, ey - 0.136, 0.16, 0.239)
			z += 0.297 * bone * _face_lobe(x - peak.x, y - peak.y + slope * (x - peak.x), 0.239, 0.156)
			z += 0.238 * pad * _face_lobe(x - cheek.x, y - cheek.y, 0.249 * span, 0.164)
			z -= 0.164 * lean * _face_lobe(x - 0.385, y - peak.y + 0.251 - (x - 0.31) * 0.41, 0.239, 0.194)
			z += 0.176 * lean * jaw * _face_lobe(x - 0.189 - (y + 0.48) * 0.159, y + 0.489, 0.166, 0.249)
			z -= 0.129 * lean * jaw * _face_lobe(x - 0.079 - (y + 0.43) * 0.149, y + 0.52, 0.112, 0.175)
			z -= 0.18 * _face_lobe(x - 0.487, y + 0.81 + (x - 0.49) * 0.299, 0.238, 0.087)
			z -= 0.31 * _face_lobe(x - _hp[8].x + 0.092, y - _hp[8].y - 0.025, 0.081, 0.087)
			var ala_x := _hp[8].x - 0.127
			var fold_y := y - _hp[8].y
			z -= (0.136 + 0.112 * age_k) * _face_lobe(x - ala_x - 0.63 * fold_y, fold_y + 0.102, 0.056, 0.127)
			z -= 0.32 * _face_lobe(x - _hp[12].x, y - _hp[12].y, 0.105, 0.053)
			z += 0.27 * chin * _face_lobe(x - _hp[13].x + 0.126, y - _hp[13].y - 0.079, 0.156, 0.113)
			z += 0.17 * _face_lobe(ex - 0.147, ey + 0.154, 0.08, 0.137)
			z -= 0.21 * _face_lobe(x - _hp[6].x + 0.123, y - _hp[6].y, 0.057, 0.09)
			# Prega da pálpebra inferior, projeção do músculo da boca e
			# depressão nasolabial. São relativas aos olhos e lábios reais.
			z -= (0.13 + 0.1 * age_k + 0.13 * bags) * _face_lobe(ex + 0.028, ey + 0.103 + bags * 0.064 - 0.21 * ex, 0.151, 0.046)
			z += 0.17 * _face_lobe(x - _hp[10].x + 0.17, y - _hp[10].y - 0.028, 0.19 * span, 0.119)
			z -= 0.19 * _face_lobe(x - _hp[10].x + 0.27, y - _hp[10].y + 0.005, 0.069, 0.056)
			var mask := smoothstep(0.0, 0.15, u) * smoothstep(1.0, 0.911, u) * smoothstep(0.0, 0.11, v) * smoothstep(1.0, 0.947, v)
			# O arco zigomático cruza o centro da face até a orelha.
			# Acima incide a luz do teto, embaixo começa o bucinador.
			var cheek_y := y - peak.y + slope * (x - peak.x)
			z += 0.146 * bone * _face_lobe(x - peak.x + 0.112, cheek_y - 0.01, 0.238, 0.09)
			z -= 0.153 * bone * lean * _face_lobe(x - peak.x + 0.171, cheek_y + 0.173, 0.206, 0.097)
			z += 0.064 * jaw * _face_lobe(x - 0.227 - (y + 0.38) * 0.39, y + 0.455, 0.118, 0.283)
			z -= 0.15 * jaw * lean * _face_lobe(x - 0.319 - (y + 0.43) * 0.39, y + 0.437, 0.09, 0.256)
			z += 0.2 * _face_lobe(ex + 0.066, ey - 0.21 + 0.24 * ex, 0.234, 0.068)
			z -= 0.177 * _face_lobe(ex + 0.008, ey - 0.079, 0.259, 0.054)
			z -= 0.104 * _face_lobe(ex + 0.127, ey + 0.072 - 0.253 * ex, 0.106, 0.049)
			z += 0.021 * sin(phase + i * 42.41 + j * 17.48)
			points.append(Vector2(x, y) * _skull_scale)
			tint.append(Color(shine if z >= 0.0 else shadow, minf(absf(z) * mask, 0.69)))
	_facial_patch.clear()
	_facial_shade.clear()
	for j in rows:
		var start := j * (cols + 1)
		if j == hinge_row:
			_facial_hinge = _facial_patch.size()
		if j > 0:
			_facial_patch.append(_facial_patch[-1])
			_facial_patch.append(points[start])
			_facial_shade.append(Color.TRANSPARENT)
			_facial_shade.append(Color.TRANSPARENT)
		for i in range(start, start + cols + 1):
			_facial_patch.append(points[i])
			_facial_patch.append(points[i + cols + 1])
			_facial_shade.append(tint[i])
			_facial_shade.append(tint[i + cols + 1])


## O canto temporal recua na órbita. A pálpebra superior passa por
## cima da córnea, a inferior acompanha o globo com menos curvatura.
func _prep_eye() -> void:
	# Guarda as duas cores da ficha. O lado visível é escolhido ao desenhar,
	# não no cache da cabeça, que pode ter sido criado antes do contracampo.
	_other_iris = eye_col
	_other_iris_side = 0.0
	if int(face.get("hetero", 0)) == 1 and face.get("eye_b") is Color:
		_other_iris = PortraitView._iris_natural(face.get("eye_b"))
		_other_iris_side = signf(float(face.get("hetero_side", 1.0)))
	var hk := clampf(float(face.get("eye_h", 0.11)) / 0.11, 0.72, 1.3)
	var lid := clampf(float(face.get("lid", 0.0)), 0.0, 0.55) + (0.08 if bool(face.get("hooded", false)) else 0.0)
	var tilt := clampf(float(face.get("eye_tilt", 0.01)), -0.09, 0.1)
	var width := clampf(float(face.get("eye_w", 0.22)) / 0.22, 0.84, 1.1)
	var xb := -0.101 * width
	var xf := 0.096 * width
	var angle := clampf(float(face.get("orbital_axis", 0.0)), -1.0, 1.0)
	var yb := 0.002 + tilt * 0.24 + 0.007 * angle
	var upper_arc := clampf(float(face.get("eye_upper", 0.78)), 0.61, 0.92)
	var lower_arc := clampf(float(face.get("eye_lower", 1.15)), 0.92, 1.32)
	var corner := clampf(0.83 - float(face.get("eye_canthal", 0.12)), 0.64, 0.79)
	var hood := float(face.get("hood_outer", 0.45))
	var exposed := float(face.get("scleral", 0.35))
	var top_h := 0.048 * lerpf(1.0, hk, 0.39) * (1.0 - lid * 0.34) * (1.0 + dir * float(face.get("lid_bias", 0.0)))
	var bot_h := 0.031 * lerpf(1.0, hk, 0.45) * (1.0 + 0.21 * clampf(float(face.get("bulge", 0.0)), 0.0, 1.0))
	top_h *= 1.0 - dir * float(face.get("eye_uneven", 0.0))
	var n := 16
	_eye_pts = PackedVector2Array()
	_eye_cols = PackedColorArray()
	_eye_lash = PackedVector2Array()
	_eye_low = PackedVector2Array()
	_eye_crease = PackedVector2Array()
	var tops := PackedFloat32Array()
	var bots := PackedFloat32Array()
	for i in n + 1:
		var s := float(i) / float(n)
		var x := lerpf(xb, xf, s)
		var mid := lerpf(yb, -0.006, s)
		var t := mid + top_h * pow(sin(PI * 0.83 * s), upper_arc) * (1.0 - 0.706 * smoothstep(corner, 1.0, s))
		var b := mid - bot_h * pow(sin(PI * 0.76 * s), lower_arc) * (1.0 - 0.689 * smoothstep(corner, 1.0, s))
		t -= 0.016 * hood * sin(s * PI) * (1.0 - s)
		b -= 0.011 * exposed * sin(s * PI)
		tops.append(t)
		bots.append(b)
		_eye_pts.append(Vector2(x, t))
		_eye_pts.append(Vector2(x, b))
		# O canto temporal recebe sombra e o vermelho da conjuntiva.
		# A esclera só recebe a luz direta junto da borda da íris.
		var incidence := smoothstep(0.036, 0.591, s)
		var sclera := skin.darkened(0.57).lerp(Color("#E9E3D9"), 0.593 * incidence)
		sclera = sclera.lerp(Color("#8E422E"), 0.35 * smoothstep(0.87, 1.0, s) + 0.16 * (1.0 - incidence))
		_eye_cols.append(sclera.darkened(0.43))
		_eye_cols.append(sclera.lightened(0.047 * incidence))
		_eye_lash.append(Vector2(x, t + 0.006))
		if i >= 1 and i <= n - 1:
			_eye_low.append(Vector2(x, b - 0.01))
		if not bool(face.get("monolid", false)) and i >= 1 and i <= n - 2:
			var fold := lerpf(0.047, 0.024, smoothstep(0.01, 0.4, lid)) + 0.022 * clampf(float(face.get("deep", 0.8)) - 0.8, 0.0, 0.6)
			_eye_crease.append(Vector2(x, t + fold * sin(float(i) / float(n - 1) * PI)))
	# A córnea arredonda a frente.
	_eye_pts.append(Vector2(xf + 0.009, tops[n] * 0.23))
	_eye_pts.append(Vector2(xf + 0.009, bots[n] * 0.23))
	_eye_cols.append(Color(0.48, 0.39, 0.34))
	_eye_cols.append(Color(0.68, 0.53, 0.46))
	_eye_lash.append(Vector2(xf + 0.012, tops[n] * 0.45))
	# Ao virar a cabeça vemos uma elipse da íris. O centro recua
	# o suficiente para conservar o anel e a pupila inteira de perfil.
	var ix := xf * 0.381
	var si := (ix - xb) / (xf - xb)
	var k := clampi(int(si * float(n)), 0, n - 1)
	var f := si * float(n) - float(k)
	var it := lerpf(tops[k], tops[k + 1], f)
	var ib := lerpf(bots[k], bots[k + 1], f)
	_eye_iris = Vector3(ix, (it + ib) * 0.5 - 0.001, (it - ib) * 0.475)


func _beard_line() -> PackedVector2Array:
	var cheek := float(beard_recipe.get("ch", 0.0))
	if cheek <= 0.0:
		if float(beard_recipe.get("jw", 0.0)) == 0.0:
			var edge := -0.58 if float(beard_recipe.get("sdl", 0.0)) > 0.0 else -0.41
			return PackedVector2Array([Vector2(0.19, 0.0), Vector2(0.25, edge + 0.09), Vector2(0.19, edge), Vector2(0.045, edge - 0.03), Vector2(0.06, -0.02)])
		return PackedVector2Array([Vector2(0.2, -0.04), Vector2(0.18, -0.55), Vector2(0.35, -0.75), Vector2(0.71, -0.82), Vector2(0.85, -0.7)])
	var line := clampf((0.25 - cheek) * 0.73, -0.24, 0.135)
	var lip := _hp[11]
	var bend := float(beard_recipe.get("bend", 0.0)) * 0.112
	var connect := float(beard_recipe.get("sd", 1.0))
	return PackedVector2Array([Vector2(0.167, 0.004), Vector2(0.208 + 0.046 * connect, -0.126 + 0.42 * line),
		Vector2(0.301, -0.197 + line - bend * 0.41), Vector2(0.49, -0.341 + line - bend),
		Vector2(0.659, -0.416 + line * 0.54 - bend * 0.55), lip - Vector2(0.162, -0.081), lip - Vector2(0.067, -0.024)])


func has_stache() -> bool:
	return beard_kind != HairShape.BD_NONE and int(beard_recipe.get("mu", 0)) != 0


func _prep_head_shapes() -> void:
	var p := PackedVector2Array(HEAD_PTS)
	var soft := 1.0 if fem else 0.0
	var fat := clampf(float(face.get("fat", 0.2)), 0.0, 1.0)
	# A órbita e a glabela compartilham o plano da testa. Os eixos são
	# locais, em meios comprimentos de cabeça, como no retrato frontal.
	var fh := clampf((float(face.get("forehead", 0.94)) - 0.94) / 0.078, -1.0, 1.0)
	var temple_width := clampf(float(face.get("temple_width", 1.0)) - 1.0, -0.14, 0.14)
	var depth := clampf(float(face.get("deep", 0.8)) - 0.8, -0.56, 0.66)
	var relief := float(face.get("arch_relief", 0.43)) - 0.43
	var rd := clampf(float(face.get("ridge", 0.9)) - 0.9, -0.4, 0.5)
	# Referências medidas de perfil nos seis modelos jovens HM08, em
	# raios verticais do crânio. As pupilas ficam no meio da altura,
	# a base do nariz a 40% do caminho até o queixo e a boca a 60%.
	var eye_y := clampf(-float(face.get("eye_y", 0.0)) * 0.68 + 0.013 - 0.016 * soft, -0.042, 0.052)
	var eye_x := 0.625 + float(face.get("orbital_set", 0.0)) - 0.043 * depth
	_socket_center = Vector2(clampf(eye_x, 0.571, 0.691), eye_y + 0.007 * dir * float(face.get("asym", 0.0)))
	# A testa corre da linha do cabelo à glabela pelo arco supraorbital.
	var forehead := 0.812 + 0.027 * fh + 0.12 * temple_width - 0.009 * soft
	p[1].x += 0.014 * fh
	p[2].x = 0.679 + 0.022 * fh + 0.127 * temple_width + 0.017 * soft
	p[3] = Vector2(forehead, 0.436 + 0.31 * eye_y)
	p[4] = Vector2(0.856 + 0.058 * rd + 0.043 * relief - 0.017 * soft, 0.163 + eye_y)
	# A ponte termina na cartilagem. A columela e o lábio ficam atrás da
	# ponta, inclusive com ponta curta ou após editar a largura da asa.
	var nl := clampf(float(face.get("nose_len", 0.305)), 0.235, 0.389)
	var nw := clampf((float(face.get("nose_w", 0.18)) - 0.18) / 0.06, -1.0, 1.5)
	var br := clampf(float(face.get("bridge", 0.8)) - 0.8, -0.5, 0.5)
	var root := float(face.get("nose_root", 0.0)) - 0.043 * (float(face.get("bridge_low", 0.5)) - 0.5)
	var tip := clampf(float(face.get("nose_tip", 1.0)) - 1.0, -0.4, 0.4)
	var projection := float(face.get("nose_tip_projection", 1.0)) - 1.0
	var aq := (1.0 if bool(face.get("aquiline", false)) else 0.0) + clampf(float(face.get("nose_bump", 0.0)), 0.0, 1.0)
	var up := clampf(float(face.get("nose_up", 0.0)), -0.2, 0.55)
	var bulb := clampf(float(face.get("nose_bulb", 0.5)), 0.0, 1.0) - 0.5
	var deviation := dir * clampf(float(face.get("nose_dx_t", 0.0)) + float(face.get("nose_dx", 0.0)), -0.08, 0.08)
	var bridge := 0.807 + 0.78 * root + 0.029 * br - 0.014 * depth + 0.009 * fh
	var forward := 1.005 + 0.186 * (nl - 0.305) + 0.052 * tip + 0.022 * br + 0.124 * projection + 0.032 * bulb
	forward += 0.14 * deviation - 0.008 * nw - 0.012 * soft - 0.026 * up
	var axis := 1.0 + float(face.get("chin_len", 0.0)) + eye_y
	var nose_ratio := (nl + eye_y) * FaceGen.NOSE_SCALE / maxf(0.7, axis)
	var subnasal := eye_y - clampf(0.395 + 0.73 * (nose_ratio - 0.395) - up * 0.021, 0.341, 0.443) * (1.0 + eye_y)
	var tip_rise := clampf(0.088 + 0.061 * up - 0.009 * aq - 0.023 * float(face.get("nose_hook", 0.0)), 0.071, 0.126)
	p[5] = Vector2(clampf(bridge, 0.762, p[4].x - 0.017), eye_y + 0.024)
	var eye_extent := 0.097 * clampf(float(face.get("eye_w", 0.22)) / 0.22, 0.84, 1.1) + 0.036
	_socket_center.x = minf(_socket_center.x, p[5].x - eye_extent)
	p[7] = Vector2(clampf(forward, 0.948, 1.064), subnasal + tip_rise)
	p[6] = p[5].lerp(p[7], 0.491) + Vector2(-0.005 + 0.024 * aq + 0.035 * br - 0.008 * bulb + 0.079 * deviation, -0.005)
	p[6].x = clampf(p[6].x, p[5].x + 0.024, p[7].x - 0.036)
	p[8] = Vector2(0.871 + 0.014 * nw - 0.028 * (float(face.get("nose_septum", 0.47)) - 0.47) - 0.011 * soft, subnasal)
	# O canto da boca segue a altura do lábio e o sulco sob a boca
	# separa o vermelhão do volume da ponta do queixo.
	var lip := clampf((float(face.get("lip_l", 0.06)) - 0.066) / 0.045, -0.85, 1.3)
	var lipu := clampf((float(face.get("lip_u", 0.045)) - 0.045) / 0.026, -0.88, 1.15)
	var advance := float(face.get("chin_advance", 0.0))
	var roll := clampf(float(face.get("lip_roll", 1.0)), 0.65, 1.35)
	var mouth_ratio := (float(face.get("mouth_y", 0.59)) + eye_y) / maxf(0.7, axis)
	var mouth_y := eye_y - clampf(0.589 + 0.66 * (mouth_ratio - 0.59), 0.55, 0.635) * (1.0 + eye_y)
	mouth_y = clampf(mouth_y, subnasal - 0.222, subnasal - 0.164)
	var oral_x := 0.849 + lipu * 0.012 + lip * 0.013 + 0.24 * advance + 0.022 * (float(face.get("pout", 0.5)) - 0.5)
	var maxilla := clampf(float(face.get("maxilla_depth", 0.051)), 0.01, 0.092) - 0.051
	p[8].x = clampf(p[8].x + 0.51 * maxilla, p[7].x - 0.201, p[7].x - 0.098)
	oral_x += 0.83 * maxilla
	oral_x = clampf(oral_x, maxf(0.79, p[8].x - 0.057), minf(p[8].x + 0.024, p[7].x - 0.092))
	p[9] = Vector2(oral_x + 0.043 * roll, mouth_y + 0.047 + 0.011 * lipu)
	p[10] = Vector2(oral_x, mouth_y)
	p[11] = Vector2(oral_x + 0.019 * roll + 0.008 * lip, mouth_y - 0.053 - 0.012 * lip)
	# Largura, inclinação do ramo mandibular e avanço do mento variam
	# separadamente. Preserva a distância vertical entre os três marcos.
	var jw := clampf((float(face.get("jaw", 0.79)) - 0.79) / 0.13, -1.0, 1.0)
	var cl := clampf(float(face.get("chin_len", 0.0)), -0.1, 0.14)
	var cwd := clampf(float(face.get("chin_width", 1.0)) * lerpf(1.0, float(face.get("chin_span", 1.0)), 0.55) - 1.0, -0.32, 0.36)
	var box := clampf(float(face.get("jaw_box", 0.0)), 0.0, 1.0)
	var chin_sq := clampf(float(face.get("chin_sq", 1.8)) - 1.8, -0.7, 0.8)
	var mass := clampf(float(face.get("masseter", 0.91)) - 0.91, -0.48, 0.51)
	var incline := clampf(float(face.get("jaw_plane", 0.0)), -1.0, 1.0)
	var hinge := clampf(float(face.get("jaw_v", 0.55)) - 0.55, -0.16, 0.16)
	# A projeção do mento é relativa ao lábio inferior. A largura da
	# base e a inserção do masseter determinam o ângulo da mandíbula.
	var chin := 0.814 + 0.021 * jw - 0.012 * soft + 0.053 * cwd + 0.084 * cl + 0.579 * advance
	chin += 0.074 * (float(face.get("chin_pad", 1.0)) - 0.9) + dir * float(face.get("jaw_shift", 0.0))
	chin = clampf(chin, p[11].x - 0.069, minf(p[11].x + 0.022, p[7].x - 0.063))
	var sulcus := clampf(0.043 - 0.008 * soft + 0.017 * incline + 0.005 * lip, 0.028, 0.056)
	p[12] = Vector2(lerpf(p[11].x, chin, 0.75) - sulcus, mouth_y - 0.123 - 0.016 * lip)
	p[13] = Vector2(chin, minf(-0.846 - 0.27 * cl + 0.014 * chin_sq, p[12].y - 0.067))
	var breadth := clampf(0.109 - 0.039 * chin_sq + 0.012 * soft, 0.081, 0.155)
	p[14] = Vector2(chin - breadth, minf(-0.978 - 0.241 * cl - 0.014 * fat + 0.018 * soft, p[13].y - 0.08))
	p[15] = Vector2(0.465 + 0.091 * cwd, p[14].y + 0.08 - 0.018 * jw - 0.035 * mass - 0.036 * fat)
	var angle_y := -0.689 - 0.049 * jw - 0.048 * box - 0.041 * fat - 0.171 * hinge + 0.049 * soft
	p[16] = Vector2(0.099 - 0.08 * box - 0.056 * mass, maxf(angle_y, p[15].y + 0.077))
	p[17] = Vector2(-0.046 - 0.039 * jw - 0.041 * box, p[16].y + 0.136 + 0.04 * incline)
	p[18] = Vector2(-0.227 - 0.03 * fat, lerpf(-0.35, p[17].y, 0.22))
	# O occipital encontra a nuca com uma curva curta. A implantação
	# dos fios em _skull acompanha a mesma profundidade do crânio.
	for i in range(19,25):
		p[i].x *= 0.924
	p[19].y += 0.093 - 0.016 * fat
	p[20].y += 0.062
	_hp = p
	_prep_eye()
	var ac := p[8] + Vector2(-0.065 - 0.026 * nw, 0.059 + 0.011 * up)
	var ar := 0.074 * (1.0 + 0.19 * nw) * clampf(float(face.get("alar_round", 1.0)), 0.86, 1.17)
	_ala = PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		var angle := deg_to_rad(lerpf(62.0, 261.0, u))
		var bulge := cos(angle) * (0.88 + 0.17 * sin(angle))
		_ala.append(ac + Vector2(bulge * ar - (1.0 - u) * 0.013, sin(angle) * ar * 0.758))
	# Barba: acompanha a mandíbula; a média e a longa descem do queixo.
	_beard_p = PackedVector2Array()
	var ext := beard_length
	var spread := clampf(float(beard_recipe.get("cnw", 1.0)), 0.64, 1.6)
	if beard_kind == HairShape.BD_GOATEE and float(beard_recipe.get("cn", 0.0)) <= 0.0:
		# A mosca ocupa só a cavidade sob o lábio inferior.
		_beard_p = PackedVector2Array([p[12]+Vector2(-0.03, 0.03), p[12], p[12]+Vector2(0.012, -0.065), p[12]+Vector2(-0.047, -0.081)])
	elif beard_kind == HairShape.BD_GOATEE:
		# O cavanhaque acompanha a ponta e a largura deste queixo.
		var lower := p[14] + Vector2(-0.016, -0.035 - ext)
		_beard_p = PackedVector2Array([p[12] + Vector2(-0.096, 0.039), p[12], p[13] + Vector2(0.022, -0.26 * ext),
			lower + Vector2(0.083, 0.046), lower, lower + Vector2(-0.219 * spread, 0.067 + 0.39 * ext),
			p[12] + Vector2(-0.184 * spread, -0.084)])
	elif beard_kind == HairShape.BD_STUBBLE or beard_kind >= HairShape.BD_SHORT:
		_beard_p = _beard_line()
		if float(beard_recipe.get("jw", 0.0)) == 0.0 and float(beard_recipe.get("ch", 0.0)) == 0.0:
			_beard_p = _smooth_loop(_beard_p, 1)
		else:
			var point := float(beard_recipe.get("tri", 0.0))
			var rounded := clampf(float(beard_recipe.get("rd", 0.0)), 0.0, 1.0)
			var beard_square := lerpf(0.72, 0.37, rounded) * (1.0 - 0.66 * point)
			# Uma ponta estreita cai do queixo; uma base quadrada sustenta
			# mais volume atrás dele sem alterar a mordida do lutador.
			spread *= (1.0 - 0.56 * point)
			var first := p[12] if float(beard_recipe.get("ch", 0.0)) == 0.0 else p[11]
			_beard_p.append_array(PackedVector2Array([first, p[12] + Vector2(0.02 + ext * 0.1, 0),
				p[13] + Vector2(0.02 + ext * 0.08, -ext * beard_square), p[14] + Vector2(-ext * 0.1, -ext),
				p[15] + Vector2(-ext * 0.19 * spread, -ext * minf(1.0, 0.81 * spread)), p[16] + Vector2(0, -ext * 0.35 * spread),
				p[17] + Vector2(-0.02, -0.02), Vector2(0.005, -0.236), Vector2(0.083, 0.04)]))
	# Cabelo.
	_hair_main = PackedVector2Array()
	_hair_side = PackedVector2Array()
	_hair_hang = PackedVector2Array()
	_hair_skin = PackedVector2Array()
	_hair_outer = PackedVector2Array()
	_hair_edge = PackedVector2Array()
	_hair_balls = []
	_hair_strands = []
	_pony_drop = 0.0
	_pony_spine.clear()
	_pony_shift.clear()
	_pony_cross.clear()
	_pony_kind = ""
	_hairline = PackedVector2Array()
	_hair_full = false
	var hs := hair_shape
	if hs.is_empty() or bool(hs["bald"]):
		return
	var top := float(hs["top"]) * float(face.get("hair_volume", 1.0))
	var side := float(hs["side"]) * float(face.get("hair_volume", 1.0))
	var back := float(hs["back"])
	var front := float(hs["front"])
	var bun := int(hs["bun"])
	_braids = []
	if tie > 0:
		# Preso: o volume vai rente à cabeça, puxado para trás; a franja sobe junto.
		top = minf(top, 0.075)
		side = minf(side, 0.06)
		front = minf(front, 0.1)
		back = 0.0
		bun = [HairShape.BUN_NONE, HairShape.BUN_NONE, HairShape.BUN_NONE, HairShape.BUN_LOW, HairShape.BUN_TOP, HairShape.BUN_TAIL][tie]
	var lifted := float(hs["lift"]) > 0.0
	var ridge := bool(hs["ridge"])
	var curly := bool(hs["curly"]) or bool(hs["strands"])
	var rec := clampf(float(face.get("recession", 0.0)), 0.0, 1.0)
	var braided := int(hs.get("rows", 0)) > 0 and int(hs.get("fd", 0)) == 0
	var full := (side >= 0.03 or braided or tie > 0) and not ridge
	_hair_full = full
	var buzz := bool(hs.get("buzz", false))
	var a0 := 39.0 + 15.0 * rec - 16.0 * front
	var pulled := tie > 0 or bun != HairShape.BUN_NONE or braided
	if not pulled and not ridge and not buzz:
		# O cabelo cresce a partir do arco frontal, a franja projeta
		# à frente e o penteado alto concentra volume no primeiro terço.
		top *= 1.29 if lifted else (1.21 if curly else 1.13)
	var faded := int(hs.get("fd", 0)) >= 2
	var a1 := (176.0 if full else 156.0) if faded else (192.0 if full else 165.0)
	if full and int(hs.fd) == 1 and side < 0.1:
		a1 = 179.0
	if ridge:
		a0 = 38.0
		a1 = 184.0
	var seed_f := float(int(face.get("hair_seed", 7)) % 100) * 0.1
	var flat := bool(hs.get("flat", false))
	var deg := a0
	var outer := PackedVector2Array()
	while true:
		var th := side
		if ridge:
			th = top * pow(sin(PI * clampf((deg - a0) / (a1 - a0), 0.04, 0.96)), 0.6)
		elif deg <= 115.0:
			var ff := clampf((deg - a0) / maxf(1.0, 90.0 - a0), 0.0, 1.0)
			# A primeira mecha do topete sai da testa e vira para trás.
			# O contorno ganha volume depois da raiz, nunca em ponta de lápis.
			var rise := smoothstep(0.0, 0.44, ff)
			th = top * (lerpf(0.29, 1.0, rise) + 0.22 * sin(PI * ff) if lifted else lerpf(0.36, 1.0, smoothstep(0.0, 1.0, ff)))
		elif deg <= 150.0:
			th = lerpf(top, side, (deg - 115.0) / 35.0)
		else:
			th = side * lerpf(1.0, 0.5, (deg - 150.0) / maxf(1.0, a1 - 150.0))
		if curly:
			th *= 1.0 + 0.072 * sin(deg * 0.33 + seed_f) + 0.035 * cos(deg * 0.17 - seed_f)
		var sp := _skull(deg)
		# Até os fios presos junto à pele cobrem a projeção da
		# testa e do occipital. O volume deve fechar por cima do crânio.
		var margin := 0.013 + 0.042 * absf(cos(deg_to_rad(deg))) if full else 0.014
		if deg > 143.0 and (faded or not full or (int(hs.fd) == 1 and side < 0.1)):
			var taper := 1.0 - smoothstep(143.0, a1, deg)
			th *= taper
			margin *= taper
		if not flat and not pulled and not ridge and top > 0.06:
			var scatter := sin(deg * 0.37 + seed_f) + 0.55 * sin(deg * 0.71 - seed_f)
			th += scatter * minf(0.026, th * 0.146) * smoothstep(143.0, 116.0, deg)
		var op := sp + sp.normalized() * maxf(margin, th)
		if not buzz and not ridge and deg <= 158.0:
			# O contorno frontal e a nuca variam conforme o crânio.
			# Até as tranças rentes precisam fechar o arco sem deixar
			# uma faixa do couro exposta acima ou atrás da massa.
			var radial := sp.normalized()
			var support := 0.0
			for mark in range(-5, 4):
				support = maxf(support, p[mark].dot(radial))
			op = radial * maxf(op.length(), support + 0.018)
		if not pulled and not ridge and deg < 93.0:
			var forelock := 1.0 - smoothstep(a0, a0 + 31.0, deg)
			op.x += forelock * (0.119 * front + 0.061 * float(lifted))
			op.y -= forelock * front * 0.078
		if flat and deg > 50.0 and deg < 150.0:
			# Flat top / high top: o alto cortado reto, quina na frente e atrás (antes saía uma
			# cúpula igual à de qualquer cabelo alto).
			op.y = maxf(op.y, 1.0 + top * 0.92)
		outer.append(op)
		if deg >= a1:
			break
		deg = minf(a1, deg + (4.5 if lifted or curly else 6.0))
	if not buzz:
		# A linha de implantação prende a raiz à testa. A primeira
		# mecha forma um arco em vez de terminar numa ponta reta.
		if not flat and not ridge and front < 0.33:
			# A implantação mais alta segura o topete frontal e mantém o
			# contorno preso à pele mesmo com as têmporas raspadas.
			var crop := 1.0 - smoothstep(0.0,0.33,front)
			outer[0].x = lerpf(outer[0].x,minf(outer[0].x,0.748),crop*0.91)
		_hair_outer = outer.duplicate()
		if not flat and not ridge:
			var anchor := p[3].lerp(p[2], clampf((outer[0].y - p[3].y) * 3.18, 0.13, 1.0))
			anchor.x -= 0.061
			anchor.y -= 0.046 * front
			var lead := outer[0].lerp(outer[1], 0.26)
			var curl := minf(0.069, top * 0.211 + front * 0.062)
			outer[0] = anchor.lerp(lead, 0.76) + Vector2(curl, -curl * 0.58)
			outer.insert(0, anchor.lerp(outer[0], 0.49) + Vector2(curl * 0.5, -0.013))
			outer.insert(0, anchor)
		_hair_main = outer.duplicate()
	# Linha do cabelo: nuca, atrás da orelha, por cima dela, costeleta, têmpora e o canto da testa.
	# Nelas a costeleta é curta e fina (a lateral descendo pelo rosto lia como barba).
	# Arco auricular e implantação frontal. A linha desce na têmpora
	# sem formar um quadrado na passagem da máquina para a costeleta.
	var temple := 0.297 - rec * 0.107 + 0.039 * sin(seed_f * 2.48)
	var side_end := 0.121 if fem else -0.079 - 0.118 * float(beard_recipe.get("sd", 0.0))
	if faded and not fem:
		side_end += 0.062
	var nape := -0.307 + 0.044 * float(fem) + 0.034 * cos(1.81 * seed_f)
	# A pele do occipital afunila antes da nuca. A última fileira do
	# degradê tem de estar dentro desse arco, até com o cabelo bem ralo.
	if faded or not full or int(hs.fd) == 1:
		nape += 0.083
	if not pulled and back < 0.2:
		nape += 0.09 * (1.0 - smoothstep(0.03, 0.16, side))
	var nape_x := -0.717 if faded or not full or int(hs.fd) == 1 else -0.805
	var side_line := [Vector2(nape_x, nape), Vector2(-0.639, nape + 0.019),
		Vector2(-0.476, nape + 0.116), Vector2(-0.326, -0.048),
		Vector2(-0.261, 0.086), Vector2(-0.17, 0.186), Vector2(-0.041, 0.189),
		Vector2(0.077, 0.142), Vector2(0.113, side_end + 0.036),
		Vector2(0.166, side_end), Vector2(0.199, side_end + 0.047),
		Vector2(0.225, 0.208), Vector2(temple, 0.334 + 0.045 * float(fem)),
		Vector2(temple + 0.068, 0.421 + rec * 0.138),
		Vector2(temple + 0.131, 0.446 + 0.207 * rec - 0.043 * front),
		Vector2(0.542 - rec * 0.118, 0.462 - 0.139 * front + 0.166 * rec + 0.024 * float(fem)),
		Vector2(0.635 - rec * 0.063, 0.484 - 0.169 * front + 0.133 * rec + 0.024 * float(fem))]
	_hairline = PackedVector2Array(side_line)
	if ridge:
		var d2 := a1
		while d2 >= a0:
			_hair_main.append(_skull(d2) * 0.97)
			d2 -= 12.0
	elif buzz:
		pass
	elif full:
		_hair_main.append_array(PackedVector2Array(side_line))
		_hair_edge = PackedVector2Array(side_line)
		_hair_main = _smooth_loop(_hair_main, 1)
	else:
		_hair_main.append_array(_clip_line())
	if buzz or not full or int(hs.get("fd", 0)) > 0:
		# Pelo rente onde a máquina passou (laterais, nuca, ou a cabeça toda na máquina): uma camada
		# com a textura de barba por fazer, mais cheia em cima e sumindo no degradê (`_stub_*`).
		# A cabeça gera a própria curva do cabelo rente. A elipse fixa
		# deixava uma faixa de pele acima da máquina e na nuca.
		var scalp := _profile_curve(p)
		# O começo do raspado segue a entrada do cabelo. O arco do
		# crânio pode ultrapassar o ponto onde começam os fios.
		var index := 9
		var clip_y := 0.615 + rec * 0.165 - 0.128 * front
		while index > 1 and scalp[index].y < clip_y:
			index -= 1
		# Vinte amostras voltariam por baixo do occipital e deixariam
		# uma ponta de cabelo isolada quando a máquina termina cedo.
		for k in range(index, -21, -1):
			# Parar quando o contorno alcança a nuca em qualquer dos
			# eixos. Se passar para dentro da risca, as arestas se cruzam.
			if k < -13 and (scalp[k].y < nape or scalp[k].x >= nape_x):
				break
			var root_point := scalp[k]
			var arc := (root_point + Vector2(0.03, 0.0)).normalized()
			_hair_side.append(root_point + arc * (0.008 if buzz else 0.002))
		_hair_side.append_array(PackedVector2Array(side_line))
	# Coroa calva (entradas da idade): pele no alto, cabelo só em volta.
	if float(face.get("crown", 0.0)) > 0.5 and not ridge and top < 0.2:
		for d4: float in [150.0, 130.0, 110.0, 90.0, 70.0, 56.0]:
			_hair_skin.append(_skull(d4) * 1.0)
		_hair_skin.append_array(PackedVector2Array([Vector2(0.4, 0.52), Vector2(-0.1, 0.5), Vector2(-0.62, 0.42)]))
	if back >= 0.2 and not bool(hs["strands"]) and hair_len > 0.0:
		# Cabelo longo solto: cai por trás do pescoço e pelas costas, abrindo um pouco e com as
		# pontas desencontradas (mais curto por dentro, perto da nuca).
		var L := hair_len
		var wv := 0.08 if curly else 0.03
		_hair_hang = PackedVector2Array([Vector2(-0.3, 0.35), Vector2(-1.0 - side, 0.2), Vector2(-1.16 - side * 0.5, -0.45),
			Vector2(-1.22 - wv, -1.2 - L * 0.35), Vector2(-1.18 + wv, -1.0 - back - L * 0.7), Vector2(-1.08, -1.1 - back - L),
			Vector2(-0.86, -1.02 - back - L * 0.93), Vector2(-0.66, -1.12 - back - L * 0.97), Vector2(-0.44, -0.98 - back - L * 0.86),
			Vector2(-0.34, -0.7 - L * 0.55), Vector2(-0.28, -0.5), Vector2(-0.12, -0.3)])
	elif back >= 0.2 and not bool(hs["strands"]):
		# A nuca de um corte médio afina abaixo da orelha e não
		# forma um coque. As pontas em camadas respondem à mesma flexão.
		var drape := -0.19 - back * 0.79
		_hair_hang = PackedVector2Array([Vector2(-0.32, 0.44), Vector2(-0.94 - side, 0.37),
			Vector2(-1.0 - side * 0.48, 0.01), Vector2(-1.009, drape * 0.63),
			Vector2(-0.895, drape), Vector2(-0.81, drape + 0.081), Vector2(-0.76, drape - 0.035),
			Vector2(-0.53, drape + 0.096), Vector2(-0.21, -0.18)])
	if bool(hs["strands"]):
		var n := 11 # 1.27: mais tranças, mais finas (as 7 grossas pareciam tábuas)
		for i in n:
			var sp2 := _skull(96.0 + 104.0 * float(i) / float(n - 1)) * (1.0 + side * 0.5)
			var ln := 0.35 + back * (0.75 + 0.25 * sin(float(i) * 2.3 + seed_f))
			_hair_strands.append([sp2, sp2 + Vector2(-0.1 + 0.05 * sin(float(i) * 1.7), -ln)])
	if tie == 1 or tie == 2:
		_prep_braids(float(hs["back"]), seed_f)
	match bun:
		HairShape.BUN_TOP:
			var puff := bool(hs.get("puff", false)) or bool(hs["curly"])
			var loose := String(_hair_style.get("knot", "")) == "loose"
			_hair_balls.append([_skull(120.0) * (1.24 if puff else 1.17), 0.405 if loose else (0.38 if puff else 0.29)])
		HairShape.BUN_LOW:
			_hair_balls.append([Vector2(-1.0, -0.17), 0.28])
		HairShape.BUN_PUFFS:
			_hair_balls.append([_skull(72.0) * 1.28, 0.3])
			_hair_balls.append([_skull(128.0) * 1.3, 0.34])
		HairShape.BUN_TAIL:
			# A fita do rabo e seus fios usam o mesmo eixo em repouso.
			_pony_kind = String(_hair_style.get("tail", _hair_style.get("tx", "wavy")))
			_pony_height = float(_hair_style.get("height", 0.58))
			_pony_drop = 1.32 + _pony_height * 0.8
			_hair_hang.clear()
			for i in 25:
				_hair_hang.append(_pony_point(i / 24.0, 0.0))
			for i in range(24, -1, -1):
				_hair_hang.append(_pony_point(i / 24.0, 1.0))


func _pony_point(t: float, lane: float) -> Vector2:
	var curly := _pony_kind in ["curl", "coil"]
	var root := -0.05 + 0.92 * _pony_height
	var amp := 0.061 if curly else (0.018 if _pony_kind == "str" else 0.047)
	var x := -0.77 - 0.55 * smoothstep(0.0, 0.39, t) + 0.22 * smoothstep(0.36, 1.0, t)
	var y := root - _pony_drop * t + 0.11 * sin(t * PI * 2.0)
	var width := (0.091 + 0.127 * sin(PI * t)) * (1.0 - 0.46 * smoothstep(0.56, 1.0, t))
	# Uma cauda presa abre depois do elástico e termina em mechas
	# menores. A mudança de comprimento é suave junto à presilha.
	width *= 1.0 + 0.13 * sin(9.0*t + 0.4) * smoothstep(0.13, 0.49, t)
	var wave := amp * sin(t * (17.0 if curly else 8.0) + lane * 1.4) * smoothstep(0.0, 0.29, t)
	# As pontas perdem comprimento em camadas sem deslocar a presilha.
	var fan := smoothstep(0.56, 1.0, t)
	y += (0.073 * absf(lane - 0.5) + 0.021 * sin(lane * 9.0)) * fan
	x -= 0.068 * fan
	return Vector2(x + wave + (lane - 0.5) * width * (2.64 if curly else 2.0), y)


## A flexão parte da altura da presilha. A raiz permanece junto à cabeça.
func _hanging_weight(q: Vector2) -> float:
	if _pony_drop > 0.0:
		var depth := (-0.05 + 0.92 * _pony_height - q.y / _skull_scale.y) / _pony_drop
		return smoothstep(0.077, 1.0, depth)
	return smoothstep(0.18, 1.5, 0.5 - q.y) * smoothstep(0.2, 1.0, -q.x)


## Tranças de quem prende o cabelo para lutar (1.74), em raios da cabeça. A embutida nasce na
## testa, corre rente pela lateral acima da orelha até a nuca e cai solta pelas costas; com duas,
## a do outro lado aparece só caindo, atrás do pescoço. A de uma só nasce no alto e desce pelo meio.
## Cada trança: [pontos, largura na raiz, largura na ponta, lado de lá].
func _prep_braids(back: float, seed_f: float) -> void:
	var fall := clampf(0.7 + back * 0.94, 0.9, 1.66) * float(_hair_style.get("tl", 1.0))
	var hook := float(_hair_style.get("hook", 0.0))
	var wob := 0.03 * sin(seed_f)
	if tie == 1:
		var near := PackedVector2Array([Vector2(0.51, 0.6), Vector2(0.28, 0.64 - 0.53 * hook), Vector2(0.04, 0.61 - hook),
			Vector2(-0.23, 0.52 - hook), Vector2(-0.48, 0.36 - 0.46 * hook), Vector2(-0.68, 0.12), Vector2(-0.77, -0.12), Vector2(-0.8, -0.32)])
		var far := PackedVector2Array([Vector2(-0.6, -0.06), Vector2(-0.68, -0.36)])
		for k in 6:
			var f := float(k + 1) / 6.0
			near.append(Vector2(-0.82 + wob * sin(f * 3.0), -0.32 - fall * f))
			far.append(Vector2(-0.68 + 0.04 * f + wob, -0.36 - fall * 0.92 * f))
		_braids.append([far, 0.099, 0.053, true])
		_braids.append([near, 0.123, 0.058, false])
	else:
		var one := PackedVector2Array([Vector2(0.1, 0.92), Vector2(-0.35, 0.8), Vector2(-0.7, 0.48), Vector2(-0.9, 0.08), Vector2(-0.92, -0.3)])
		for k in 7:
			var f2 := float(k + 1) / 7.0
			one.append(Vector2(-0.93 + wob * sin(f2 * 3.0), -0.3 - fall * 1.05 * f2))
		_braids.append([one, 0.151, 0.064, false])


# As mechas, os contornos e os reflexos usam as mesmas três direções.
# Só calculamos as rotações uma vez por lado, mesmo em cabelos com muitos fios.
var _arc_x := [Vector3.ZERO, Vector3.ZERO]
var _arc_y := [Vector3.ZERO, Vector3.ZERO]
var _pony_spine := PackedVector2Array()
var _pony_shift := PackedVector2Array()
var _pony_cross := PackedVector2Array()
var _nape_origin := Vector2.ZERO
var _nape_axis := Vector2.ZERO
var _nape_normal := Vector2.ZERO
var _nape_span := 0.0


func _bend_hair(lag: float) -> void:
	var root := float(pose.get("tail_root", 0.0)) + lag * 0.24
	var middle := float(pose.get("tail_tip", 0.0)) + lag * 0.22
	var end := float(pose.get("tail_end", 0.0)) + lag * 0.16
	var yaw := float(pose.get("lock_yaw",0.0))*dir
	var drag := float(pose.get("lock_follow",0.0))*dir
	for i in 2:
		var split := float(pose.get("tail_split", 0.0)) * (0.55 if i == 0 else -1.0)
		var whip := float(pose.get("tail_whip", 0.0)) * (0.81 if i == 0 else -1.27)
		var lane := 0.59 if i==0 else -0.81
		var b := middle + split * 0.55 + 0.28 * whip + yaw*lane
		var c := clampf(end + split + whip + drag*lane, b - 0.91, b + 0.91)
		_arc_x[i] = Vector3(sin(root), sin(b), sin(c))
		_arc_y[i] = Vector3(1.0 - cos(root), 1.0 - cos(b), 1.0 - cos(c))


func _hair_offset(X: Vector2, Y: Vector2, fraction: float, far: bool = false) -> Vector2:
	var u := clampf(fraction * 3.0, 0.0, 3.0)
	# Integral da transição entre os três ângulos. A curvatura não
	# ganha uma quina ao passar de uma mola para a seguinte.
	var first := maxf(u - 0.5, 0.0)
	var second := maxf(u - 1.5, 0.0)
	var third := maxf(u - 2.5, 0.0)
	var a := 0.5 * (first * first - second * second)
	var b := 0.5 * (second * second - third * third)
	var w := Vector3(u - a, a - b, b)
	return (X * w.dot(_arc_x[int(far)]) + Y * w.dot(_arc_y[int(far)])) * 0.39


## A tangente da nuca vai do pescoço ao trapézio. É reconstruída
## na pose atual, inclusive quando o replay começa no meio da queda.
func _hair_support(j: Dictionary, radius: float) -> void:
	_nape_axis = ((j.hip as Vector2) - (j.neck as Vector2)).normalized()
	var away := -_nape_axis.orthogonal() * dir
	_nape_origin = (j.neck as Vector2) + away * (0.667 * radius)
	_nape_normal = (away - _nape_axis * 0.242).normalized()
	_nape_span = 1.94 * radius if not _nape_axis.is_zero_approx() else 0.0


## Limite angular entre elos. A mecha encosta no ombro e desliza
## pela tangente antes de chegar à lona, sempre conservando a extensão.
func _strand_step(start: Vector2, axis: Vector2, length: float, floor_y: float, prev: Vector2, clearance: float) -> Vector2:
	var tangent := axis.normalized()
	if tangent.is_zero_approx():
		tangent = prev.normalized() if not prev.is_zero_approx() else Vector2.DOWN
	if not prev.is_zero_approx():
		var last := prev.normalized()
		if last.dot(tangent) < 0.526:
			tangent = last.rotated(clampf(last.angle_to(tangent), -1.017, 1.017))
	var travel := tangent * length
	if _nape_span > 0.0:
		var rel := start - _nape_origin
		var depth := _nape_axis.dot(rel + travel)
		if depth > -0.405 * _nape_span and depth < _nape_span:
			var gap := _nape_normal.dot(rel) - clearance
			# Somente a porção livre atrás da nuca. A raiz da trança
			# rente ao couro e a franja podem ficar à frente da orelha.
			if gap > -length * 0.81 and gap + _nape_normal.dot(travel) < 0.0:
				var away := clampf(-gap, -length, length)
				var along := sqrt(maxf(0.0, length * length - away * away))
				var slide := _nape_normal.orthogonal() * dir
				if tangent.dot(slide) < -0.47:
					slide = -slide
				travel = _nape_normal * away + slide * along
	if start.y + travel.y <= floor_y:
		return start + travel
	# Se o primeiro elo já está deitado, a ponta não pode voltar por cima dele.
	if absf(prev.x) > 0.54 * prev.length() and absf(travel.x) < 0.53 * length:
		var dy := clampf(floor_y - start.y, -length, length)
		return start + Vector2(signf(prev.x) * sqrt(maxf(0.0, length * length - dy * dy)), dy)
	return _lock_step(start, travel, length, floor_y)


## O rabo de cavalo tem uma única curva de nove elos para o volume,
## os reflexos e o contorno. A primeira amarração não sai da cabeça.
func _bend_pony(t: Transform2D) -> void:
	var src := t * _pony_spine
	var prev := Vector2.ZERO
	var p := src[0]
	_pony_shift[0] = Vector2.ZERO
	_pony_cross[0] = Vector2.ZERO
	var last := Vector2.ZERO
	var wet := smoothstep(0.13, 0.93, sheen)
	var tip_lag := absf(float(pose.get("tail_end", 0.0)) - float(pose.get("tail_root", 0.0)))
	for i in range(1, src.size()):
		var axis := src[i] - src[i-1]
		var flex := _hair_offset(t.x, t.y, _hanging_weight(_pony_spine[i]))
		var headroom := t.y.length() * (0.065 + 0.091 * sin(PI * i / 9.0))
		var before := p
		var swing := (flex - prev) * (_pony_drop * (0.71 - 0.08 * wet))
		p = _strand_step(before, axis + swing, axis.length(), _hair_floor - headroom, last, headroom * 0.58)
		last = p - before
		_pony_shift[i] = p - src[i]
		prev = flex
	# A seção transversal gira com a tangente. A coesão da água e
	# o estiramento durante o giro aproximam as laterais do feixe.
	for i in range(1, src.size()):
		var end := mini(i + 1, src.size() - 1)
		var ref := src[end] - src[i - 1]
		var moved := ref + _pony_shift[end] - _pony_shift[i-1]
		var free := smoothstep(0.0, 0.53, float(i) / (src.size() - 1))
		var spread := 1.0 - (0.173 * wet + 0.059 * minf(1.0, tip_lag)) * free
		var angle := clampf(ref.angle_to(moved), -1.32, 1.32)
		_pony_cross[i] = t.x.rotated(angle) * spread - t.x


func _hang_offset(t: Transform2D, q: Vector2) -> Vector2:
	if _pony_spine.is_empty():
		return _hair_offset(t.x, t.y, _hanging_weight(q))
	# A curva em repouso também tem ondulação. Encontrar os elos pela
	# altura real mantém as duas bordas da mecha sincronizadas.
	var lo := 0
	var hi := _pony_spine.size() - 1
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if _pony_spine[m].y > q.y:
			lo = m
		else:
			hi = m
	var u := clampf(inverse_lerp(_pony_spine[lo].y, _pony_spine[hi].y, q.y), 0.0, 1.0)
	var lane := q.x - lerpf(_pony_spine[lo].x, _pony_spine[hi].x, u)
	var cross := _pony_cross[lo].lerp(_pony_cross[hi], u)
	# Nas pontas, a faixa externa e a interna cedem em momentos
	# diferentes. A inclinação já vem do replay e conserva a raiz.
	var curl := float(pose.get("tail_whip", 0.0)) + 0.42 * float(pose.get("tail_split", 0.0))
	var split := clampf(curl, -0.58, 0.58) * smoothstep(0.48, 1.0, _hanging_weight(q))
	var axis := t.x + cross
	var peel := lane * split * (0.69 + 0.28 * sin(q.x * 21.0 + 5.0 * q.y))
	return _pony_shift[lo].lerp(_pony_shift[hi], u) + cross * lane + axis * peel


## Um elo conserva seu comprimento e, ao tocar a lona, desliza tangente
## a ela. A direção de repouso evita a inversão brusca perto da vertical.
func _lock_step(start: Vector2, axis: Vector2, length: float, floor_y: float) -> Vector2:
	var step := axis.normalized() * length
	if start.y + step.y <= floor_y:
		return start + step
	var dy := clampf(floor_y - start.y, -length, length)
	var dx := sqrt(maxf(0.0, length * length - dy * dy))
	var slide := -dir if absf(step.x) < 0.17 * length else signf(step.x)
	return start + Vector2(slide * dx, dy)


## Os seis elos seguem a mesma raiz, meio e ponta da trança. Em cada elo
## a curvatura de repouso e o peso mudam conforme a implantação do fio.
func _lock_path(T: Transform2D, q: int, radius: float) -> PackedVector2Array:
	var st: Array = _hair_strands[q]
	var root := T * (st[0] as Vector2)
	var end := T * (st[1] as Vector2)
	var span := root.distance_to(end)
	var w := clampf(span / maxf(T.y.length() * 1.22, 0.01), 0.16, 1.0)
	var far := q % 2 == 1
	var path := PackedVector2Array()
	path.resize(7)
	path[0] = Vector2(root.x, minf(root.y, _hair_floor - radius))
	var wet := smoothstep(0.19, 0.91, sheen)
	var lean := sin(q * 2.37) * (0.13 - 0.061 * wet)
	var wave := float(pose.get("tail_whip", 0.0)) * sin(q * 3.71) * w
	var prev := Vector2.ZERO
	var motion := (float(pose.get("tail_root", 0.0)) - float(pose.get("tail_tip", 0.0))) * (1.0 - 0.65 * wet)
	var lag := sin(q * 4.89) * clampf(motion * 0.47, -0.28, 0.28)
	for i in 6:
		var t := (i + 1) / 6.0
		var bend := _hair_offset(T.x, T.y, t, far)
		var curl := sin(6.6 * t + q * 1.81) * (0.23 - wet * 0.088) + lean + lag * t + wave * t * t
		var axis := (end - root).rotated(dir * curl) / 6.0 + (bend - prev) * (span / maxf(T.y.length() * 1.17, 0.01)) * w
		var last := path[i] - path[i-1] if i > 0 else Vector2.ZERO
		path[i + 1] = _strand_step(path[i], axis, span / 6.0, _hair_floor - radius, last, radius)
		prev = bend
	return path


func _draw_locks(T: Transform2D, r: float, hcol: Color) -> void:
	for q in _hair_strands.size():
		var radius := maxf(0.51, r * (0.058 + 0.011 * sin(q * 2.37)))
		var points := _lock_path(T, q, radius)
		var tone := _local_hair_dye(hcol, _hair_strands[q][0])
		var dark := tone.darkened(0.38)
		var glow := tone.lightened(0.196 if q % 2 else 0.129)
		var beam := Vector2(LIGHT.x + 0.39 * light_yaw, LIGHT.y).normalized()
		var gloss := 0.14 + 0.14 * clampf(sheen, 0.0, 1.0)
		var band := PackedVector2Array()
		var colors := PackedColorArray()
		for side in 2:
			for i in 7:
				var axis := points[mini(i+1, 6)] - points[maxi(0, i-1)]
				var n := axis.normalized().orthogonal() * dir
				var turn := sin(i * 3.4 + q * 2.2)
				var half := radius * (0.95 + 0.05 * turn - 0.35 * smoothstep(4.0, 6.0, i))
				var center := points[i] + n * (half * (0.13 + 0.24 * turn))
				var shine := HairShape.strand_gloss(axis.normalized(), beam, 0.17 * turn)
				var lit := glow.lerp(Color("#E3E8EF"), gloss * shine)
				var ridge := dark.lerp(lit, (0.72 + 0.26 * turn) * (0.33 if i == 0 else 1.0))
				var edge := points[i] + n * (half if side == 0 else -half)
				_fiber_pair(band, colors, edge, center, dark, ridge, i == 0)
		_push(band, colors, _flat_uv(band.size()))
		if r > 19.0:
			for i in range(1, 6):
				var axis := points[i+1] - points[i-1]
				var off := axis.normalized().orthogonal() * radius * 0.63
				var spin := axis.normalized() * radius * 0.34
				var center := points[i] + axis * sin(q * 1.57 + i) * 0.13
				_ln(center - off, center + off + spin, Color(glow, 0.43), maxf(0.32, radius * 0.22))
		_dot(points[6], radius * 0.58, dark)


## A trança afina até o elástico e acompanha a nuca. No contorno só entra a silhueta.
func _draw_braid(T: Transform2D, X: Vector2, Y: Vector2, r: float, hcol: Color, b: Array) -> void:
	var src: PackedVector2Array = b[0]
	var n := src.size()
	if n < 2:
		return
	var w0 := float(b[1])
	var w1 := float(b[2])
	var far := bool(b[3])
	var free_length := maxf(0.01, -src[-1].y - 0.36)
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var q := src[i]
		var fr := clampf((-q.y - 0.36) / free_length, 0.0, 1.0)
		var target := T * q
		if i > 0 and fr > 0.0:
			# Transporte por segmento em vez de deslocar todos para o mesmo alvo.
			var prev_fr := clampf((-src[i-1].y - 0.36) / free_length, 0.0, 1.0)
			var axis := target - T * src[i-1]
			var rest := axis.length()
			var delta := _hair_offset(X, Y, fr, far) - _hair_offset(X, Y, prev_fr, far)
			var v := axis + delta * (free_length / 1.17)
			var previous := pts[i-1] - pts[i-2] if i > 1 and prev_fr > 0.0 else Vector2.ZERO
			var half := lerpf(w0, w1, float(i) / (n - 1))
			target = _strand_step(pts[i-1], v, rest, _hair_floor - r * half, previous, half * r)
		target.y = minf(target.y, _hair_floor - r * w1)
		pts[i] = target
	# Vista lateral: a espessura diminui até o elástico em ambas as
	# passagens (borda e cor). A mesma curva acompanha a física da cauda.
	var ribbon := PackedVector2Array()
	ribbon.resize(n * 2)
	for i in n:
		var axis := (pts[mini(n - 1, i + 1)] - pts[maxi(0, i - 1)]).normalized()
		var u := float(i) / (n - 1)
		var root := 1.0 if far else 0.09 + 0.91 * smoothstep(0.0, 0.26, u)
		var half_width := r * lerpf(w0, w1, u) * root + _ol
		var off := axis.orthogonal() * half_width
		ribbon[i * 2] = pts[i] - off
		ribbon[i * 2 + 1] = pts[i] + off
	if _ol > 0.0:
		_push_flat(ribbon, _ol_of(hcol))
		return
	var base := hcol.darkened(0.49 if far else 0.38)
	var lit := hcol.lightened(0.19) if not far else hcol.lightened(0.081)
	var twine := int(_hair_style.get("twine", 0))
	var thread := Color(String(_hair_style.get("tone", "#D6A86A")))
	if hcol.get_luminance() < 0.12:
		lit = lit.lerp(Color(0.42, 0.42, 0.48), 0.12)
	_push_flat(ribbon, base)
	# Gomos a cada passo, de um lado e do outro.
	var total := 0.0
	var key := Vector2(LIGHT.x + 0.39 * light_yaw, LIGHT.y).normalized()
	var seg := PackedFloat32Array([0.0])
	for i in range(1, n):
		total += pts[i].distance_to(pts[i - 1])
		seg.append(total)
	var step := maxf(0.56, r * 0.095)
	var d := step * 0.5
	var k := 0
	var i2 := 1
	while d < total - step * 0.3:
		while i2 < n - 1 and seg[i2] < d:
			i2 += 1
		var t := clampf((d - seg[i2 - 1]) / maxf(0.001, seg[i2] - seg[i2 - 1]), 0.0, 1.0)
		var c := pts[i2 - 1].lerp(pts[i2], t)
		var tg := (pts[i2] - pts[i2 - 1]).normalized()
		var nn := Vector2(-tg.y, tg.x)
		var root := 1.0 if far else 0.09 + 0.91 * smoothstep(0.0, 0.26, float(i2 - 1 + t) / (n - 1))
		var w := r * lerpf(w0, w1, d / total) * root
		var sd := 1.0 if k % 2 == 0 else -1.0
		var cc := c + nn * sd * w * 0.29
		var tone := lit if sd > 0.0 else lit.darkened(0.22)
		if twine != 0 and sd < 0.0:
			tone = tone.lerp(thread, 0.35 if twine == 1 else 0.57)
		tone = base.lerp(tone, root * (0.69 + 0.13 * sin(2.24 * k)))
		# Feixes que passam por cima e por baixo, com o brilho curto do
		# nó na curva. O início e a ponta diminuem junto com a trança.
		var along := tg * step * 0.79 + nn * sd * w * 0.61
		var gloss := HairShape.strand_gloss(along.normalized(), key, 0.023 * sd)
		tone = tone.lerp(Color("#C7DBF2"), gloss * root * (0.166 + 0.127 * sheen) * (0.51 if far else 1.0))
		var across := along.normalized().orthogonal() * (0.56 * w)
		# As mechas torcem em torno do eixo. A borda fica na sombra
		# da próxima passagem, o reflexo é mais estreito que o nó.
		var beam := PackedVector2Array()
		var color := PackedColorArray()
		for h in 6:
			var u := h * 0.2
			var arc := sin(PI * u)
			var point := cc + along * (2.0 * u - 1.0) + across * (0.43 * sd * arc)
			var delta := across * (0.17 + 0.83 * arc)
			var shine := tone.lightened(0.158 * arc * root)
			beam.append(point - delta)
			beam.append(point + delta)
			color.append(base.lerp(shine, arc * (0.94 if sd > 0.0 else 0.16)))
			color.append(base.lerp(shine, arc * (0.15 if sd > 0.0 else 0.86)))
		_push(beam, color, _flat_uv(beam.size()))
		if r > 22.0:
			var edge := cc + across * (0.52 * sd)
			_ln(edge - along * 0.43, edge + along * 0.37, Color(tone.lightened(0.34), 0.46), maxf(0.33, r * 0.008))
		d += step * lerpf(1.15, 0.69, d / total)
		k += 1
	# Elástico e o tufinho da ponta.
	var e := pts[n - 1]
	var et := (pts[n - 1] - pts[n - 2]).normalized()
	var en := Vector2(-et.y, et.x)
	_ln(e - en * r * w1 * 0.55, e + en * r * w1 * 0.55, Color(0.08, 0.08, 0.1, 0.95), maxf(1.0, r * 0.05))
	for i in 4:
		var f := float(i) / 3.0 - 0.5
		var a := e + en * r * w1 * f
		var tip := _lock_step(a, et + en * w1 * (3.0 * f + 1.05), r * (0.17 + 0.035 * sin(2.0 * i)), _hair_floor)
		tip.y = minf(_hair_floor, tip.y)
		_push_flat(PackedVector2Array([a - en * r * w1 * 0.32, a + en * r * w1 * 0.32, tip, tip]), base.lerp(lit, 0.13 * i))


## Cor de um fio: os claros pegam a luz (no cabelo preto viram o reflexo azulado), os escuros são a
## sombra entre as mechas.
static func _strand_col(hcol: Color, tone: float) -> Color:
	if tone > 0.0:
		var lit := hcol.lightened(0.2 + 0.16 * tone)
		if hcol.get_luminance() < 0.2:
			lit = lit.lerp(Color(0.55, 0.6, 0.68), 0.25)
		return Color(lit, 0.28 + 0.2 * tone)
	return Color(hcol.darkened(0.42), 0.3 - 0.18 * tone)


## Pesos pré-calculados na malha do próprio maxilar. Os dois primeiros
## eixos guardam o curso de abertura e o terceiro libera a ponta do fio.
func _bind_jaw(mesh: PackedVector2Array) -> PackedVector3Array:
	var bind := PackedVector3Array()
	var open := _jaw_mesh(mesh, 1.0)
	bind.resize(mesh.size())
	for i in mesh.size():
		var delta := open[i] - mesh[i]
		var free := smoothstep(0.84, 1.0 + beard_length, -mesh[i].y / _skull_scale.y) if beard_length > 0.06 else 0.0
		bind[i] = Vector3(delta.x, delta.y, free)
	return bind


## O reflexo segue a direção dos pelos. A banda de luz desliza do
## maxilar para a ponta quando o queixo gira em relação ao refletor.
func _jaw_light(T: Transform2D, bend: float) -> PackedColorArray:
	if beard_length < 0.049 or T.x.length_squared() < 210.0:
		return _beard_colors
	var beam := Vector2(LIGHT.x + 0.39 * light_yaw, LIGHT.y).normalized()
	var facing := beam.dot(T.x.normalized()) + 0.31 * bend
	var strength := (0.141 + 0.123 * sheen) * smoothstep(0.047, 0.265, beard_length)
	var result := _beard_colors.duplicate()
	for k in result.size():
		var band := maxf(0.0, 1.0 - absf(facing + _beard_roll[k]) * 1.21)
		var glow := strength * _beard_gloss[k] * band * band
		var c := result[k]
		if glow > 0.003:
			result[k] = Color(c.lerp(Color("#E2ECFF"), glow), c.a)
	return result


func _beard_points(T: Transform2D, mesh: PackedVector2Array, bind: PackedVector3Array, motion: Vector2, open: float) -> PackedVector2Array:
	var points := T * mesh
	if open < 0.009 and motion.is_zero_approx() and is_zero_approx(float(pose.get("beard_tip", 0.0))) and _hair_floor > T.origin.y + T.y.length() * 2.0:
		return points
	var ax := T.x * open
	var ay := T.y * open
	var tip := float(pose.get("beard_tip", 0.0))
	var end := beard_length * (T.x * sin(tip) + T.y * (1.0 - cos(tip)))
	var delta := 0.82 * (end - motion) if pose.has("beard_tip") else Vector2.ZERO
	for n in points.size():
		var weight := bind[n]
		var point := points[n] + ax * weight.x + ay * weight.y + (motion + delta * weight.z) * weight.z
		point.y = minf(point.y, _hair_floor)
		points[n] = point
	return points


func _beard_plait(T: Transform2D, X: Vector2, Y: Vector2, r: float, motion: Vector2, open: float) -> void:
	var count := 2 if beard_recipe.has("twins") else 1
	var hw := 0.05 if count == 2 else 0.067
	var pigment := beard.darkened(0.54)
	for i in count:
		var anchor := Vector2(0.79 - i * 0.12, -0.95 - beard_length * 0.57) * _skull_scale
		var a := T * _jaw_mesh(PackedVector2Array([anchor]), open)[0] + motion * 0.5
		var angle := float(pose.get("beard_tip", pose.get("beard_swing", 0.0)))
		var drop := r * (0.125 + float(beard_recipe.brd) + beard_length * 0.18)
		var b := _lock_step(a, -Y * cos(angle) + X * sin(angle), drop, _hair_floor)
		a.y = minf(a.y, _hair_floor)
		b.y = minf(b.y, _hair_floor)
		_ln(a, b, pigment.darkened(0.41), r * hw * 1.55)
		for j in 7:
			var knot := a.lerp(b, j / 7.0) + X * hw * (-0.24 if j % 2 == 0 else 0.24)
			_dot(knot, r * hw * (0.83 - 0.03 * j), pigment.lightened(0.081 if j % 2 == 0 else 0.013))


func _draw_moustache(T: Transform2D, X: Vector2, Y: Vector2, r: float) -> void:
	var m := beard_recipe
	if m.has("ov"):
		var over: Dictionary = FaceGen.BEARD_PARTS[int(m.ov)]
		if int(over.mu) > 0:
			m = over
	var mu := int(m.mu)
	var width := clampf(float(face.get("mouth_w", 0.34)) * 0.92, 0.24, 0.355) * float(m.get("mw", 1.0))
	var height := float(m.get("mh", 1.0)) * (0.046 if mu in [2, 5, 7] else (0.12 if mu in [4, 8] else 0.078))
	var sparse := int(m.get("tx", 1)) == 0
	var split := float(m.get("split", 0.0))
	var sweep := float(m.get("splay", 0.0))
	# Nasce logo atrás da curva do lábio, com o mesmo recuo da pele.
	# A postura e a escala da face também valem para a implantação.
	var root := T * _hp[9].lerp(_hp[8], 0.333) - X * (0.014 + split)
	width *= 1.103 if mu in [1, 4, 8] else 0.99
	# Nos cortes conectados, a cauda do bigode se une à massa
	# abaixo da bochecha sem cobrir o lábio na respiração.
	var joined := has_beard and float(m.get("ch", 0.0)) > 0.0 and mu in [1, 4, 8]
	if joined:
		height *= 1.147
		width *= 1.073
	height *= 0.73 if sparse else 0.95
	var bend := (-0.139 if joined else -0.087) - 0.054 * sweep
	if mu in [5, 6]:
		bend = 0.061
	elif mu in [3, 7]:
		bend = -0.235 if mu == 3 else -0.171
	bend += 0.047 * smirk - 0.014 * wince
	var shade := beard.darkened(0.36)
	var fullness := lerpf(0.57, 1.0, smoothstep(0.3, 0.94, float(face.get("beard_density", 0.82))))
	var alpha := minf(0.98, float(m.op) * fullness * (0.89 if sparse else 1.02))
	var edges := PackedVector2Array()
	# O filtro deixa ver pele entre as raízes. O bojo projeta
	# uma sombra curta junto ao lábio e se estreita no canto.
	var phase := float(int(face.get("beard_seed", 0)) % 129)
	var tuft := PackedVector2Array()
	var tints := PackedColorArray()
	var upper := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 13:
		var t := i / 12.0
		var roll := sin(t * PI)
		var mid := root - X * (width * t) + Y * (0.006 * roll + bend * pow(t, 1.68) + 0.002 * sin(t * 14.0))
		var half := height * (0.398 + 0.362 * roll) * (1.0 - (0.15 if joined else 0.339) * t * t)
		var coverage := alpha * smoothstep(-0.13, 0.22, t) * (1.0 - smoothstep(0.73, 1.13, t))
		coverage *= 0.92 + 0.08 * sin(phase + 23.4 * t)
		edges.append(mid - Y * half)
		edges.append(mid + Y * half)
		var shadow := Color(shade, coverage * 0.96)
		var glint := Color(beard.lightened(0.051 * roll), coverage * 0.73)
		_fiber_pair(tuft, tints, mid - Y * half * 1.31, mid, Color(shade, 0.0), shadow, false)
		_fiber_pair(upper, colors, mid, mid + Y * half * 1.36, glint, Color(beard, 0.0), false)
	_push(tuft, tints, _flat_uv(tuft.size()))
	_push(upper, colors, _flat_uv(upper.size()))
	if beard_kind == HairShape.BD_MUSTACHE and float(m.get("so", 0.0)) > 0.0:
		var spot := T * _hp[11].lerp(_hp[12], 0.57) - X * 0.041
		_glow(spot, X * 0.086, Y * 0.067, Color(shade, alpha * 0.79))
	if r < 13.0:
		return
	# Fios do bigode nascem no filtro e acompanham o canto do lábio.
	# A parte iluminada é uma curva curta dentro de cada feixe.
	tuft.clear()
	tints.clear()
	var count := 37 if r > 38.0 else 16
	for i in count:
		var pos := (i + 0.42 + 0.31 * sin(i * 2.56 + phase)) / count * 10.96
		var k := int(pos)
		var t := pos - k
		var u := pos / 11.0
		var curl := sin(i * 2.83 + phase)
		var lean := 0.017 + 0.011 * curl
		var start := edges[2*k+1].lerp(edges[2*k+3], t) + Y * (0.007 + lean * 0.351)
		var end := edges[2*k+2].lerp(edges[2*k+4], t) - X * (lean + width * 0.13 * u) - Y * (0.019 + 0.012 * cos(i * 3.37))
		var off := X * (0.0077 + 0.002 * sin(i * 2.47))
		var arch := 0.5 + 0.5 * sin(i * 1.97 + u * 3.0)
		var pigment := beard.darkened(0.51 - 0.23 * arch) if i % 3 else beard.lightened(0.119 + arch * 0.12)
		var color := Color(pigment, alpha * (0.587 + 0.207 * curl) * (1.0 - smoothstep(0.73, 1.16, u)))
		var mid := start.lerp(end, 0.41) + X * (0.009 + 0.009 * sin(i * 4.17))
		_fiber_pair(tuft, tints, start, start, Color(color, 0.0), Color(color, 0.0), true)
		_fiber_pair(tuft, tints, mid - off, mid + off, color, Color(color, color.a * 0.58), false)
		mid = mid.lerp(end, 0.54) + X * 0.004
		_fiber_pair(tuft, tints, mid - off, mid + off, Color(color.darkened(0.23), color.a), color, false)
		_fiber_pair(tuft, tints, end, end, Color(color, 0.0), Color(color, 0.0), false)
	_push(tuft, tints, _flat_uv(tuft.size()))


## Mechas, cachos, pontas soltas e o brilho por cima do volume do cabelo.
## Confere no fio solto o mesmo tom que aparece na superfície da cabeça.
func _local_hair_dye(base: Color, point: Vector2) -> Color:
	var dz := int(hair_shape.get("dz", 0))
	if dz == 0:
		return base
	var q := point / _skull_scale
	var stripe := smoothstep(0.58, 0.89, q.y) if dz == 1 else smoothstep(0.81, 0.98, q.length())
	return base.lerp(hair_shape.dc, 0.83 * stripe)


func _hair_detail(T: Transform2D, X: Vector2, Y: Vector2, r: float, hcol: Color) -> void:
	if _hair_edge.size() >= 5:
		# Linha do cabelo esfumada: na nuca e em volta da orelha o cabelo afina até a pele, e na
		# testa os fios da frente são ralos. Antes era um recorte seco, cara de capacete.
		var e := T * _hair_edge
		var below := T * Vector2(0.0, -1.2)
		# O degradê já perde densidade em _cap_alpha. Uma segunda
		# sombra sob a linha raspada ficava suspensa atrás do pescoço.
		var fade := int(hair_shape.get("fd", 0))
		if fade <= 0:
			_soft(PackedVector2Array([e[0], e[1], e[2]]), Color(hcol, 0.37), r * 0.085, T.origin)
		var density := _cap_alpha(_hair_edge[3] / _skull_scale, fade)
		_soft(PackedVector2Array([e[2], e[3], e[4]]), Color(hcol, 0.3 * density), r * 0.097, below)
		var face_side := T * Vector2(0.4, -0.4)
		_soft(PackedVector2Array([e[e.size() - 3], e[e.size() - 2], e[e.size() - 1]]), Color(hcol, 0.3), r * 0.08, face_side)
	for tp: Array in _hair_tips:
		var a: Vector2 = T * (tp[0] as Vector2)
		var b: Vector2 = T * (tp[1] as Vector2)
		var c: Vector2 = T * (tp[2] as Vector2)
		var tint := hcol.darkened(0.13)
		var tip := Color(tint, 0.06)
		_push(PackedVector2Array([a, b, c, c]), PackedColorArray([Color(tint, 0.82), Color(tint, 0.66), tip, tip]), _flat_uv(4))
	if r > 10.0:
		for i in int(hair_shape.get("slashes", 0)):
			var base := Vector2(-0.54, 0.34 + i * 0.097)
			_ln(T * base, T * (base + Vector2(0.43, 0.1)), Color(skin, 0.86), maxf(0.8, r * 0.044))
		for path: Array in HairShape.RAZOR.get(String(hair_shape.get("razor", "")), []):
			var marks := PackedVector2Array()
			for q: Vector2 in path:
				marks.append(T * Vector2(-0.54 + q.x * 0.65, 0.32 + q.y * 0.33))
			_pl(marks, Color(skin.lightened(0.1), 0.94), maxf(0.66, r * 0.043))
	if not _woven.is_empty() and r > 7.0:
		_push(T * _woven, _woven_col, _flat_uv(_woven.size()))
	var part := int(hair_shape.get("part", 0))
	if part > 0 and tie == 0:
		# Risca (1.74): a penteada é uma linha de pele fina no alto, do canto da testa para trás;
		# a raspada é o risco da navalha, firme, onde o alto encontra o degradê.
		var razor := part == 2
		var path := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 10:
			var t := i / 9.0
			var x := lerpf(0.54, -0.39 if razor else -0.24, t)
			var y := 0.72 - 0.085 * t * t if razor else 0.95 - 0.44 * pow(x + 0.039, 2.0)
			var center := T * (Vector2(x, y) * _skull_scale)
			var weight := sin(PI * t)
			var width := maxf(0.43, r * (0.016 if razor else 0.011)) * (0.21 + 0.79 * weight)
			var tint := Color(skin.lerp(hcol, 0.11), weight * (0.93 if razor else 0.64))
			_fiber_pair(path, colors, center - Y.normalized() * width, center + Y.normalized() * width, tint, tint, false)
		_push(path, colors, _flat_uv(path.size()))
	if _hair_sheen.size() >= 2:
		# Brilho difuso (manchas suaves em fila), não um traço: o traço lia como tiara ou fone.
		var shc := hcol.lightened(0.4)
		if hcol.get_luminance() < 0.2:
			shc = shc.lerp(Color(0.6, 0.66, 0.76), 0.3)
		var m := _hair_sheen.size()
		for i in range(0, m, 2):
			var p := _hair_sheen[i]
			var tg := (_hair_sheen[mini(i + 1, m - 1)] - _hair_sheen[maxi(i - 1, 0)]).normalized()
			var k := sin(PI * (float(i) + 0.5) / float(m))
			_glow(T * p, (X * tg.x + Y * tg.y) * 0.24, (X * -tg.y + Y * tg.x) * 0.1, Color(shc, (0.2 if float(hair_shape.get("top", 0.0)) >= 0.15 else 0.11) * k), 8)


func _head(j: Dictionary, Uh: float, sk: Color) -> void:
	_head_body(j, Uh, sk)
	if outfit == "walk" and walk_top == 3:
		_hood(j, Uh)


## O pelo, o corte e o curativo do intervalo usam o mesmo arco.
func _brow_curve(sq: float) -> PackedVector2Array:
	var h := clampf(float(face.get("brow_gap", 0.18)) * 0.67 + float(face.get("brow_lift", 0.0)) * dir, 0.102, 0.151)
	h += 0.022 * clampf(smirk, 0.0, 1.0) - 0.007 * sq + 0.107 * float(face.get("brow_raise", 0.0))
	var tail := clampf(float(face.get("brow_len", 0.43)), 0.359, 0.541) - 0.154
	var a := Vector2(-tail, h - 0.064 + sq * 0.021 + float(face.get("brow_tilt", 0.0)))
	var b := Vector2(-0.156, h + 0.065 + 0.58 * float(face.get("brow_arch", 0.0)) - sq * 0.041 + (0.029 if fem else 0.0))
	var brow_x := minf(0.138 + float(face.get("brow_in", 0.0)) * 0.042, _hp[4].x - _socket_center.x - 0.023)
	var d := Vector2(brow_x, h - 0.024 - sq * 0.047 + 0.174 * float(face.get("brow_rest", 0.0)))
	return PackedVector2Array([a,b,d])


## Faixa de pelos que afina na têmpora. A dobra e a cicatriz descem junto com o arco.
func _profile_brow(e: Vector2, X: Vector2, Y: Vector2, r: float, sk: Color, dk: Color, sq: float) -> void:
	var thick := clampf(float(face.get("brow_t", 0.06)), 0.041, 0.098) * (0.76 if fem else 0.92)
	var bc: Color = face.get("brow_col", beard)
	bc = bc.lerp(dk, 0.24)
	var density := clampf(float(face.get("brow_dens", 0.81)), 0.5, 1.0)
	var arc := Transform2D(X, Y, e) * _brow_curve(sq)
	var a := arc[0]
	var b := arc[1]
	var d := arc[2]
	if r > 14.0:
		# O volume do supercílio acompanha o arco, tanto durante
		# a contração do corrugador quanto ao levantar a sobrancelha.
		var ridge := a.lerp(b, 0.57).lerp(b.lerp(d, 0.57), 0.57)
		var axis := (d - a) * 0.55
		_glow(ridge - Y * (0.031 + 0.014 * sq), axis, Y * 0.084, Color(dk, 0.31 + 0.17 * sq))
		_glow(ridge + Y * 0.048, axis, Y * 0.052, Color(sk.lightened(0.28), 0.328))
		_glow(d + Y * 0.041 - X * 0.021, Y * 0.105 - X * 0.039, X * 0.053, Color(dk, 0.136 + 0.33 * sq))
	var pts := PackedVector2Array()
	var tint := PackedColorArray()
	var segments := 13 if r >= 19.0 else 7
	for i in segments + 1:
		var t := float(i) / segments
		var p := a.lerp(b, t).lerp(b.lerp(d, t), t)
		var k := smoothstep(0.0, 0.64, t) * (1.0 - 0.61 * smoothstep(0.847, 1.0, t))
		var span := Y * thick * (0.06 + 0.47 * k)
		pts.append(p - span)
		pts.append(p + span)
		var alpha := smoothstep(0.0, 0.2, t) * (1.0 - 0.53 * smoothstep(0.88, 1.0, t))
		tint.append(Color(bc.darkened(0.24), alpha * (0.4 + density * 0.49)))
		tint.append(Color(bc, alpha * (0.19 + density * 0.34)))
	_push(pts, tint, _flat_uv(pts.size()))
	if r >= 19.0:
		# Fios curtos acompanham a direção do arco.
		var count := 9 if r < 36.0 else int(44.0 * density)
		for i in count:
			var s := (i + 0.59 + 0.211 * sin(i * 5.7)) / count
			var k := mini(segments - 1, int(s * segments))
			var root := pts[2 * k].lerp(pts[2 * k + 2], s * segments - k)
			var along := maxf(0.0, s - (0.148 - 0.122 * s * s + 0.027 * sin(4.8 * i))) * segments
			var m := mini(segments - 1, int(along))
			var tip := pts[2 * m + 1].lerp(pts[2 * m + 3], along - m)
			tip += Y * thick * (-0.067 + 0.146 * sin(i * 5.21))
			_ln(root, tip, Color(bc, 0.23 + 0.12 * sin(i * 3.78)), maxf(0.23, r * 0.0042))
	if r > 9.0 and float(face.get("scar_brow", 0.0)) == dir:
		var mark := a.lerp(b, 0.42).lerp(b.lerp(d, 0.42), 0.42)
		_ln(mark - Y * 0.051, mark + Y * 0.064 + X * 0.031, Color(sk.lightened(0.11), 0.71), maxf(0.69, r * 0.019))
	if r > 12.0 and bool(face.get("scar", false)) and not face.has("scar_brow"):
		var pos: Vector2 = face.get("scar_pos", Vector2.ZERO)
		if pos.x * dir > 0.0:
			var cheek := e - X * absf(pos.x) * 0.42 - Y * (pos.y + 0.05)
			_ln(cheek, cheek - X * 0.14 - Y * 0.067, Color(sk.lightened(0.2), 0.65), maxf(0.75, r * 0.019))


## Uma película presa à pele. As gotas se formam em tempos diferentes e
## correm pela têmpora na direção da gravidade, inclusive no chão.
func _perspiration(t: Transform2D, wet: float) -> void:
	var radius := t.x.length()
	if radius < 7.0 or wet < 0.16:
		return
	var offset := float(int(face.get("texture_seed", 0)) % 37) * 0.027
	var down := Vector2(t.x.y, t.y.y) / radius
	var film := smoothstep(0.16, 0.91, wet)
	var count := 12 if radius >= 38.0 else (9 if radius >= 31.0 else 5)
	if _skin_detail == SkinQuality.PERFORMANCE:
		count = mini(5,count)
	var puff := _orbital_edema()
	var bruised := smoothstep(0.12,0.79,maxf(face_marks.x,face_marks.y))*_damage_alpha
	var tilt := t.x.normalized().y
	# Reflexos quebrados na testa e na crista da maçã. A pele estirada
	# pelo edema ganha uma borda larga sob a pálpebra e perde os pontos.
	var crest := _socket_center + Vector2(-0.177,-0.235-0.061*puff)
	var rim := t.x*0.134+t.y*(0.013+0.035*tilt)
	_glow(t*crest, rim*1.42, t.y*(0.046+0.033*puff), Color(0.91,0.85,0.81,film*(0.262+0.123*puff)))
	_glow(t*(crest+Vector2(-0.029,0.017)), rim*0.619,t.y*0.021,Color(0.98,0.957,0.913,film*0.292))
	_glow(t*Vector2(0.51+0.04*tilt,0.472), t.x*0.103,t.y*0.06,Color(1.0,0.964,0.91,film*0.33))
	for i in count:
		# A gota se acumula, supera a tensão superficial e deixa uma
		# película cada vez mais fina. O tempo vem do próprio replay.
		var phase := fposmod(sweat_phase + offset + i * 0.382, 1.0)
		var fade := smoothstep(0.0, 0.23, phase) * (1.0 - smoothstep(0.79, 1.0, phase))
		var salt := sin(i * 12.41 + offset * 7.1)
		var high := i < 3 or i == 5 or i == 7 or i == 10
		var at := _socket_center + Vector2(-0.349 + 0.121 * i, 0.489 - 0.044 * (i % 3)) if i < 3 else Vector2(0.35 + 0.18 * (i - 3), -0.093)
		if i >= 5:
			at = Vector2(0.427 + 0.193 * salt, 0.343 + 0.097 * cos(i * 1.74) if high else -0.254 - 0.087 * salt)
		at.x += salt * 0.021
		var distance := smoothstep(0.37, 0.96, phase) * (0.172 + 0.172 * film + salt * 0.086)
		var endpoint := at + down * distance
		if high:
			# A saliência da sobrancelha desvia a água para a têmpora.
			endpoint.x -= smoothstep(0.31, 0.14, endpoint.y) * smoothstep(0.27, 0.57, at.x) * (0.19 + 0.052 * puff)
		else:
			endpoint.x -= distance*(0.163+0.082*salt)
		if not _inside_face(endpoint * _skull_scale):
			continue
		var strength := fade * film * (1.0 - smoothstep(0.8, 0.946, endpoint.length()))
		strength *= (0.9+0.1*salt) if high else (0.76-0.41*bruised)
		if strength < 0.031:
			continue
		var bead := t * endpoint
		var sz := maxf(0.41, radius * (0.007 + 0.012 * phase) * (0.94 + 0.26 * salt))
		var run := bead - t * at
		if run.length_squared() > 0.45:
			var cross := run.orthogonal().normalized() * sz
			_glow(bead - run * 0.28, cross * 1.39, run * 0.447, Color(0.96, 0.93, 0.86, 0.194 * strength), 8)
			if radius > 31.0:
				_glow(bead - run * 0.249 + cross * 0.71, cross * 0.49, run * 0.32, Color(0.13, 0.079, 0.041, 0.21 * strength), 8)
		if radius > 21.0:
			_glow(bead + Vector2.DOWN * sz * 0.58, Vector2.RIGHT * sz * 1.41, Vector2.DOWN * sz * 1.98, Color(0.145, 0.074, 0.048, 0.74 * strength), 8)
			_glow(bead - Vector2.DOWN * sz * 0.16, Vector2.RIGHT * sz * 1.21, Vector2.DOWN * sz * 1.7, Color(0.93, 0.97, 1.0, 0.5 * strength), 8)
			_dot(bead + Vector2.DOWN * sz * 0.83, sz * 0.51, Color(0.99, 0.83, 0.69, 0.53 * strength))
		_glow(bead - Vector2(0.31, 0.53) * sz, Vector2.RIGHT * sz * 0.87, Vector2.UP * sz * 0.66, Color(0.98, 0.99, 1.0, strength))
	if radius >= 25.0 and film > 0.27 and _skin_detail >= SkinQuality.BALANCED:
		# Microgotas na crista da maçã e na testa brilham com a luz de cima.
		var specular := clampf(0.57 - 0.43 * t.y.normalized().y, 0.17, 1.0)
		for i in (27 if radius>=42.0 and _skin_detail>=SkinQuality.HIGH else 12):
			var forehead := i%3!=1
			var axis := sin(i*66.19+offset*8.3)
			var scatter := cos(18.43*i+1.871*axis)
			var p := Vector2(0.489+0.235*axis,0.474+0.095*scatter) if forehead else crest+Vector2(0.158*axis,0.068*scatter)
			if not _inside_face(p*_skull_scale):
				continue
			var flash_k := 0.46 + 0.39*cos(TAU*(sweat_phase+0.173*i)+axis)
			var shine := flash_k*specular*film*(0.77 if forehead else 0.67-0.51*bruised)
			var width := maxf(0.617/radius,0.004 + 0.012 * flash_k)
			_glow(t*p, t.x*width, t.y*width*(0.83+0.25*scatter), Color(1.0,0.98,0.95,shine))


## O volume acumulado eleva a borda inferior e pesa na superior.
## O fechamento rápido do impacto continua independente do inchaço.
func _orbital_edema() -> float:
	var malar := maxf(0.0, face_marks.y)
	var orbital := maxf(0.0, face_marks.x)
	# Fitas antigas não têm o mapa regional. Nas atuais, inchaço
	# provocado só no nariz ou no lábio não fecha a pálpebra.
	if face_marks.x < 0.0:
		return _damage_alpha * smoothstep(0.14, 0.97, swelling * 0.84)
	# Edema da maçã alcança primeiro a pálpebra de baixo. Não se
	# propaga à órbita inteira com a mesma força de um golpe no arco.
	var load := 1.0 - (1.0 - orbital) * (1.0 - malar * 0.39)
	var pressure := swelling * smoothstep(0.0, 0.43, load)
	return _damage_alpha * smoothstep(0.037, 0.914, pressure + 0.315 * load)


## A pele filtra a cor. Primeiro há congestão superficial, depois a
## mancha de sangue sob a pele perde luz verde e fica arroxeada.
## Conserva o subtom e a diferença de valor entre os fototipos.
static func _bruise_color(base: Color, depth: float) -> Color:
	var light := smoothstep(0.05, 0.68, base.get_luminance())
	var warm := base * Color(1.057, 0.551, 0.543)
	var red := warm.lerp(Color("#A33828"), 0.16 + 0.29 * light)
	var pooled := (base * Color(0.71, 0.289, 0.407)).lerp(Color("#68283B"), 0.24 + 0.22 * light)
	var dark := (base * Color(0.324, 0.197, 0.404)).lerp(Color("#312237"), 0.29 + 0.21 * light)
	return red.lerp(pooled, smoothstep(0.0, 0.54, depth)).lerp(dark, smoothstep(0.38, 1.0, depth))


## Segue a curvatura da órbita, deixando o globo ocular livre.
## A crista úmida pega a luz de cima e o sulco fica em sombra.
func _orbital_ridge(e: Vector2, x: Vector2, y: Vector2, skin: Color, puff: float) -> void:
	var radius := x.length()
	var socket := e - x * 0.069 - y * (0.088 + 0.054 * puff)
	var upper := e - x * 0.051 + y * (0.115 - 0.039 * puff)
	var bruise_tone := _bruise_color(skin, 0.31 + 0.47 * puff)
	var ridge := skin.lightened(0.17).lerp(bruise_tone, 0.43)
	var shadow := _bruise_color(skin, 0.98)
	# Do arco superciliar até a têmpora. A pele estica sobre o osso,
	# enquanto o material mais escuro se concentra na borda inferior.
	var peak := e - x * 0.119 + y * (0.142 + 0.028 * puff)
	var axis := x * 0.253 + y * 0.046
	_glow(peak, axis * 1.32, y * (0.161 + 0.071 * puff), Color(bruise_tone, 0.99 * puff))
	_glow(peak - y * 0.061, axis, y * 0.117, Color(shadow, 0.73 * puff))
	_glow(peak + y * 0.047, axis * 0.86, y * 0.077, Color(ridge, 0.67 * puff))
	_glow(peak + y * 0.062 - x * 0.032, axis * 0.29, y * 0.012, Color(skin.lightened(0.79), (0.21 + 0.49 * sheen) * puff))
	_glow(socket - x * 0.129, x * 0.329 + y * 0.081, y * 0.21, Color(shadow, 0.73 * puff))
	_glow(socket, x * (0.217 + 0.081 * puff) + y * 0.033, y * (0.083 + 0.085 * puff), Color(bruise_tone, 0.59 * puff))
	_glow(upper, x * 0.211 + y * 0.045, y * (0.055 + 0.038 * puff), Color(bruise_tone, 0.65 * puff))
	if radius < 11.0:
		_glow(socket - y * 0.079, x * 0.208, y * 0.069, Color(shadow, 0.61 * puff), 8)
		return
	var crease := socket - y * (0.024 + 0.071 * puff)
	var arc := PackedVector2Array([socket - x * 0.267 + y * 0.087, crease - x * 0.161 + y * 0.051, crease - x * 0.052, crease + x * 0.084 + y * 0.025, socket + x * 0.177 + y * 0.043])
	_soft(arc, Color(shadow, 0.54 * puff), radius * 0.061, crease - y * 0.122)
	_soft(arc, Color(bruise_tone, 0.47 * puff), radius * 0.093, socket)
	_glow(socket - x * 0.048 + y * 0.011, x * 0.189 - y * 0.028, y * 0.068, Color(ridge, 0.43 * puff), 10)
	if radius >= 26.0:
		_mottling(crease - x * 0.079 + y * 0.041, x, y, puff, 33.07)
	_glow(upper + y * 0.026, x * 0.123 + y * 0.032, y * 0.022, Color(ridge, 0.39 * puff), 8)
	if radius >= 23.0:
		_glow(socket - x * 0.052 + y * 0.046, x * 0.052, y * 0.009, Color(skin.lightened(0.81), (0.19 + 0.33 * sheen) * puff), 8)
		_glow(socket - x * 0.129 - y * 0.019, x * 0.101 - y * 0.043, y * 0.061, Color(shadow, 0.42 * puff), 8)


## Duas dobras partem das margens reais da fenda ocular. A abertura
## encurta do canto externo para dentro. A íris continua recortada nos
## pontos da malha, inclusive com a cabeça inclinada ou na piscada.
func _lid_volume(t: Transform2D, lids: PackedVector2Array, skin: Color, puff: float) -> void:
	var shade := _bruise_color(skin, 0.96)
	var ruby := _bruise_color(skin, 0.29 + 0.36 * puff)
	var lit := ruby.lerp(skin.lightened(0.33), 0.36 + 0.17 * sheen)
	var n := lids.size() / 2
	var bands := PackedVector2Array()
	var colors := PackedColorArray()
	# As duas pálpebras compartilham a curvatura entre os cantos.
	var mass := PackedFloat32Array()
	for i in n:
		mass.append(pow(maxf(0.0, sin(PI * i / (n - 1))), 0.61))
	# Normal no espaço da tela. A faixa mais clara se desloca na
	# superfície quando o rosto se inclina e o refletor permanece fixo.
	var normal := t.y.normalized()
	var facing := clampf(0.42 - 0.53 * normal.y, 0.0, 1.0)
	for lid in 2:
		var side := 1.0 if lid == 0 else -1.0
		var crest := 0.31 + 0.22 * facing if lid == 0 else 0.46 - 0.17 * facing
		var height := (0.058 + 0.058 * puff) if lid == 0 else (0.078 + 0.106 * puff)
		for j in 3:
			for i in n:
				var u := float(i) / (n - 1)
				var k := mass[i] * (1.19 - 0.47 * u) * (1.0 + 0.077 * sin(11.0 * u + lid))
				var pt := t * lids[i * 2 + lid]
				var across := t.x * lerpf(-0.125, 0.021, u)
				var extent := across + t.y * (side * height * (0.31 + 0.69 * k))
				var alpha := puff * mass[i]
				var a := Color(shade, 0.96 * alpha)
				var b := Color(lit, (0.59 + 0.34 * facing) * alpha)
				var c := Color(ruby, 0.85 * alpha)
				var d := Color(shade, 0.0)
				match j:
					0: _fiber_pair(bands, colors, pt, pt + extent * crest, a, b, i == 0)
					1: _fiber_pair(bands, colors, pt + extent * crest, pt + extent * 0.74, b, c, i == 0)
					2: _fiber_pair(bands, colors, pt + extent * 0.74, pt + extent, c, d, i == 0)
	_push(bands, colors, _flat_uv(bands.size()))
	var fold := t * lids[n + 1] - t.y * (0.029 + 0.031 * puff) - t.x * 0.043
	_glow(fold, t.x * 0.118, t.y * 0.026, Color(lit, puff * 0.58))
	_glow(fold - t.x * 0.027, t.x * 0.048, t.y * 0.007, Color(skin.lightened(0.86), puff * (0.31 + 0.41 * sheen)))


## Pequenos focos de congestão ficam fixos na textura da pele.
## Só aparecem nos closes, junto dos hematomas mais maduros.
func _mottling(center: Vector2, x: Vector2, y: Vector2, load: float, seed_offset: float) -> void:
	if load <= 0.21 or x.length_squared() < 576.0:
		return
	var q := float(int(face.get("texture_seed", 0)) % 83) + seed_offset
	var opacity := smoothstep(0.21, 0.88, load)
	var deep := _bruise_color(skin, 0.943)
	var light := _bruise_color(skin, 0.22)
	for i in (18 if x.length_squared() > 2601.0 else 7):
		var spot := sin(q + i * 7.33)
		var p := center + x * (0.163 * spot) + y * (0.071 * cos(q * 2.4 + i * 5.7) + 0.034 * spot * spot)
		var axis := x * (0.028 + 0.019 * sin(q + i * 4.2)) + y * (0.013 * spot)
		_glow(p, axis, y * 0.018, Color(light if i % 4 == 1 else deep, 0.38 * opacity), 6)
		if i % 2 == 0:
			_dot(p + axis * 0.64, maxf(0.24, x.length() * 0.004), Color(deep, 0.27 * opacity))


## As pálpebras ocultam o disco da íris nas piscadas e nas caretas.
## Em cada coluna, recortamos a elipse no limite real da abertura.
func _iris_slice(t: Transform2D, lids: PackedVector2Array, center: Vector2, radii: Vector2, top: Color, bottom: Color) -> void:
	var strip := PackedVector2Array()
	var tint := PackedColorArray()
	var n := lids.size() / 2 - 2
	for i in 11:
		var u := (i - 5) * 0.2
		var lx := center.x + u * radii.x
		var f := clampf(inverse_lerp(lids[0].x, lids[2 * n].x, lx), 0.0, 1.0) * n
		var j := mini(n - 1, int(f))
		var hi := lerpf(lids[2 * j].y, lids[2 * j + 2].y, f - j)
		var lo := lerpf(lids[2 * j + 1].y, lids[2 * j + 3].y, f - j)
		var span := radii.y * sqrt(maxf(0.0, 1.0 - u * u))
		strip.append(t * Vector2(lx, clampf(center.y + span, lo, hi)))
		strip.append(t * Vector2(lx, clampf(center.y - span, lo, hi)))
		tint.append(top)
		tint.append(bottom)
	_push(strip, tint, _flat_uv(strip.size()))


## A pálpebra superior percorre mais distância que a inferior.
## Esforço, impacto e piscada passam pela mesma curva de fechamento.
func visible_iris() -> Color:
	return _other_iris if _other_iris_side != 0.0 and signf(dir) == _other_iris_side else eye_col


func _profile_eye(e: Vector2, x: Vector2, y: Vector2, r: float, sk: Color, dk: Color, sq: float) -> void:
	var iris_color := visible_iris()
	var strain := smoothstep(0.11, 0.63, wince)
	var fatigue := smoothstep(0.14,0.91,winded)
	var squint := clampf(0.54 * sq + 0.19 * fatigue + 0.159 * smirk, 0.0, 0.88)
	var close := 1.0 if ko else maxf(maxf(smoothstep(0.02, 0.95, blink), strain), squint)
	# A pálpebra se fecha de verdade. Íris e pupila seguem a abertura
	# possível, inclusive no instante em que cessa a careta.
	var puff := _orbital_edema()
	close += (1.0 - close) * puff * 0.833
	var brow_color := dk.lerp(Color("#1C1312"), 0.66)
	if r < 7.0 or _eye_pts.is_empty():
		if close < 0.78:
			_dot(e + x * 0.063, maxf(0.85, r * 0.065), brow_color)
		else:
			_ln(e - x * 0.117, e + x * 0.135, brow_color, 0.7)
		return
	var t := Transform2D(x, y, e)
	var lid := _eye_lash
	var points := _eye_pts
	var lower := _eye_low
	var fold := _eye_crease
	if close > 0.008:
		points = _eye_pts.duplicate()
		lid = _eye_lash.duplicate()
		lower = _eye_low.duplicate()
		fold = _eye_crease.duplicate()
		for i in lid.size():
			var top := points[i * 2].y
			var base := points[i * 2 + 1].y
			var curve := sin(PI * i / (lid.size() - 1))
			var join := lerpf(top, base, 0.74 - 0.26 * strain - 0.21 * puff) + curve * (-0.008 + 0.025 * strain - (0.011 if ko else 0.0))
			# A borda externa da pálpebra pesa mais que a interna.
			var outer := 1.0 - smoothstep(0.15, 0.86, float(i) / (lid.size() - 1))
			var local_close := close + (1.0 - close) * puff * outer
			join -= 0.029 * outer * puff
			var offset := (join - top) * local_close
			points[2 * i].y += offset
			points[2 * i + 1].y = lerpf(base, join, local_close)
			lid[i].y += offset
			if i > 0 and i <= lower.size():
				lower[i - 1].y += (join - base) * local_close
			if i > 0 and i <= fold.size():
				fold[i - 1].y += offset * 0.52
	if r >= 12.0:
		var lower_lid := e - x * 0.009 - y * (0.067 - 0.029 * strain)
		if strain + fatigue > 0.019:
			var corner_eye := lower_lid - x * 0.133
			var lifted := e - x * 0.094 - y * (0.143 - 0.055 * strain)
			_glow(lifted,x * 0.166 + y * 0.04,y * 0.083,Color(dk,0.39 * fatigue + 0.21 * strain))
			_glow(lifted-y*0.051,x*0.175,y*0.077,Color(sk.lightened(0.42),0.39 * strain))
			for n in 2:
				var tip := corner_eye - x * (0.097 + n*0.036) - y * (0.057 - 0.092*n)
				_soft(PackedVector2Array([tip,corner_eye,lower_lid]),Color(dk,0.51 * strain),r*0.022,lifted)
		_glow(lower_lid, x * 0.145 + y * 0.021, y * 0.061, Color(sk.lightened(0.18), 0.41))
		if r >= 23.0:
			# A bochecha sobe ao apertar os olhos. O brilho no osso
			# zigomático acompanha a compressão e o suor da pele.
			var cheek := e - x*0.115 - y*(0.208 - 0.047*close)
			var temple := e - x*0.325 + y*0.095
			_glow(temple,x*0.135,y*0.223,Color(dk,0.198 + 0.147*strain))
			_glow(cheek-y*0.119-x*0.119,x*0.23+y*0.041,y*0.123,Color(dk,0.25 + 0.134*fatigue))
			_glow(cheek,x*0.236+y*0.057,y*0.089,Color(sk.lightened(0.33),0.29+0.19*close))
			_glow(cheek+x*0.044,x*0.107+y*0.026,y*0.033,Color(1.0,0.96,0.87,0.31*sheen))
			# Margem úmida entre a pálpebra e a córnea.
			_glow(e - x * 0.092 + y * 0.026, x * 0.089 + y * 0.039, y * 0.061, Color(dk, 0.46))
			_glow(e + x * 0.041 + y * 0.011, x * 0.091 - y * 0.092, y * 0.073, Color(sk.lightened(0.23), 0.42))
			# O tarsal é iluminado acima da dobra. A linha úmida
			# acompanha a pálpebra real ao fechar o olho.
			var margin := t * lower
			_soft(margin, Color(sk.lightened(0.48), 0.64 * (1.0 - close)), r * 0.021, e - y)
			# Abaixo do menisco, a dobra do tarso cruza a pálpebra em arco.
			var edge := PackedVector2Array([e - x * 0.173 - y * 0.032, margin[3] - y * 0.018, margin[9] - y * 0.024, margin[-1] - y * 0.013])
			_soft(edge, Color(dk, 0.28 + 0.13 * fatigue), r * 0.033, e - y)
			if not fold.is_empty():
				_soft(t * fold, Color(dk, 0.38 - close * 0.14), r * 0.036, e + y)
				_soft(t * fold, Color(sk.lightened(0.38), 0.41), r * 0.024, e)
		_glow(e - x * 0.021 - y * 0.126, x * 0.133 + y * 0.047, y * 0.036, Color(dk, 0.198))
		_glow(e + x * 0.006 + y * (0.072 - 0.052 * close), x * 0.112, y * 0.061, Color(sk.lightened(0.08), 0.51 + 0.24 * close))
	if puff > 0.025 and r >= 11.0:
		_lid_volume(t, points, sk, puff)
	if close < 0.91:
		var sclera := _eye_cols
		if puff > 0.041:
			sclera = _eye_cols.duplicate()
			for j in sclera.size():
				sclera[j] = sclera[j].lerp(Color("#78212D"), puff * (0.61 - 0.43 * j / sclera.size()))
		_push(t * points, sclera, _flat_uv(points.size()))
		var ic := e + x * (_eye_iris.x + 0.005 * sq) + y * (_eye_iris.y - _eye_iris.z * (0.67 - 0.32 * puff) * close)
		var ih := _eye_iris.z * (1.0 - close)
		# De perfil a íris é estreita. Mantém inclusive sua borda
		# anterior dentro da última coluna regular da córnea.
		var iris_k := clampf(float(face.get("iris_scale", 1.0)), 0.89, 1.12)
		var iw := minf(0.045 * iris_k, points[-4].x - _eye_iris.x - 0.005)
		if r >= 24.0:
			# O olhar compensa pequenas inclinações da cabeça. A sombra do
			# arco cobre a parte superior da íris e o brilho acompanha o olhar.
			var level := clampf(x.normalized().y * 0.049, -0.013, 0.014)
			var gaze := Vector2(_eye_iris.x + 0.002 * sq, _eye_iris.y + 0.003 - fatigue * 0.007 + level)
			var size := Vector2(iw, 0.051 * iris_k)
			var rim := clampf(float(face.get("limbal", 0.71)), 0.0, 1.0)
			_iris_slice(t, points, gaze, size, iris_color.darkened(0.73), iris_color.darkened(0.31 + 0.3 * rim))
			_iris_slice(t, points, gaze, size * (0.931 - 0.128 * rim), iris_color.darkened(0.56), iris_color.lightened(0.241))
			# O anel interno acompanha a pupila. A luz reflete no tecido
			# da íris do lado oposto ao ponto de brilho da córnea.
			var center := gaze + Vector2(0.004, 0.0)
			var pupil := 0.321 + float(int(face.get("texture_seed", 0)) & 15) * 0.0053
			_iris_slice(t, points, center, size * (pupil + 0.21), iris_color.darkened(0.51), iris_color.lightened(0.089))
			_iris_slice(t, points, center, size * (pupil + 0.074), Color("#090609"), Color("#151115"))
			if close < 0.49:
				var spot := ic + x * 0.016 + y * ih * 0.284 + y * level * 0.29
				_glow(spot, x * 0.017, y * 0.013, Color(0.86, 0.93, 1.0, 0.7))
				_dot(spot, maxf(0.36, r * 0.0057), Color(1, 0.992, 0.96, 0.89))
				_glow(ic - x * 0.017 - y * ih * 0.51, x * 0.018, y * 0.007, Color(1, 0.91, 0.84, 0.29))
		else:
			_ov(ic, x * iw, y * ih, 12, iris_color.darkened(0.42))
			if r >= 12.0:
				_ov(ic, x * (iw * 0.81), y * (ih * 0.87), 12, iris_color.lightened(0.11))
				_glow(ic - x * 0.008 - y * ih * 0.55, x * 0.029, y * ih * 0.38, Color(iris_color.lightened(0.34), 0.63), 8)
			_ov(ic + x * 0.012, x * 0.02, y * ih * 0.66, 10, Color("#0F0908"))
			_glow(ic + y * ih * 0.65, x * 0.067, y * ih * 0.46, Color(dk.darkened(0.3), 0.58), 8)
			if close < 0.61:
				_dot(ic + x * 0.024 + y * ih * 0.15, maxf(0.44, r * 0.0101), Color(1, 0.99, 0.95, 0.87))
	if not fold.is_empty():
		_pl(t * fold, Color(dk, 0.33 - close * 0.16), maxf(0.33, r * 0.012))
	_pl(t * lower, Color(dk, 0.23 - 0.15 * close), maxf(0.32, r * 0.01))
	var weight := r * (0.019 if fem else 0.014) * (0.85 + 0.29 * float(face.get("lashes", 0.7)))
	if r < 19.0:
		_pl(t * lid, Color(brow_color, 0.87), maxf(0.48, weight))
	else:
		# A espessura da pálpebra e a sombra projetada diminuem nos cantos.
		var edge := PackedVector2Array()
		var tint := PackedColorArray()
		var shadow := PackedVector2Array()
		var soft := PackedColorArray()
		for k in lid.size():
			var u := float(k) / (lid.size() - 1)
			var amount := sin(PI * u)
			var point := t * lid[k]
			var off := y.normalized() * weight * (0.153 + 0.473 * amount)
			_fiber_pair(edge, tint, point - off, point + off, Color(brow_color, 0.91), Color(brow_color, 0.33 + 0.54 * amount), false)
			_fiber_pair(shadow, soft, point, point - y * (0.042 * amount), Color(brow_color, 0.472), Color(brow_color, 0.0), false)
		_push(shadow, soft, _flat_uv(shadow.size()))
		_push(edge, tint, _flat_uv(edge.size()))
	if fem:
		var lashes := clampf(float(face.get("lash_heavy", 0.5)), 0.0, 1.0)
		var wing := clampf(float(face.get("wing", 0.0)), 0.0, 1.0)
		var tail := lid[0] + Vector2(-0.026 - 0.045 * wing, 0.01 + 0.021 * wing)
		var outside := PackedVector2Array([tail, tail, lid[2], lid[2] + Vector2(0.0, 0.015 + 0.012 * lashes), lid[6], lid[6]])
		_push_flat(t * outside, Color(brow_color, 0.45 + 0.21 * lashes))
		if r > 25.0:
			for j in range(1, 5):
				var root := lid[j]
				var fiber := root + Vector2(-0.031, 0.021 + 0.007 * sin(j * 3.4)) * (0.84 + 0.22 * lashes)
				_ln(t * root, t * fiber, Color(brow_color, 0.37), maxf(0.24, r * 0.0042))
	if strain + sq > 0.22 and not ko:
		var stretch := maxf(strain, sq * 0.63)
		_ln(e - x * 0.14 + y * 0.018, e - x * 0.22 + y * 0.051, Color(dk, 0.49 * stretch), maxf(0.51, r * 0.017))
		_ln(e - x * 0.148 - y * 0.012, e - x * 0.253 - y * 0.031, Color(dk, 0.47 * stretch), maxf(0.51, r * 0.014))


## A abertura acompanha a mandíbula, com rotação junto ao ouvido.
## O protetor fica preso aos dentes superiores. A fenda labial nunca
## ultrapassa o contorno da face, nem quando o atleta fala no intervalo.
func _jaw_pose() -> float:
	if ko:
		return 0.17
	var speech := clampf(talk, 0.0, 1.0)
	var breathing := smoothstep(0.044, 0.96, gasp)
	var release := smoothstep(0.17, 0.91, wince)
	# No impacto há travamento dos dentes no protetor. A boca
	# abre ao recuperar o ar, com atraso em relação à careta.
	var guard := clampf(float(face.get("jaw_clench", 0.0)), 0.0, 1.0)
	var clench := maxf(smoothstep(0.13, 0.75, sting) * release, effort * (guard * 0.77 + 0.26))
	var exhale := maxf(breathing * 0.96, release * 0.65) * (1.0 - 0.53 * clench)
	return maxf(maxf(exhale, 0.74 * speech), smirk * 0.196)


func _jaw_mesh(source: PackedVector2Array, open: float, first: int = 0) -> PackedVector2Array:
	if open < 0.009:
		return source
	var out := source.duplicate()
	var theta := (0.038 if has_beard else 0.105) * open
	var pivot := Vector2(-0.034, -0.101)
	var y0 := _hp[10].y
	var turn := Transform2D(-theta, Vector2.ZERO)
	for i in range(first, out.size()):
		var pt := source[i] / _skull_scale
		if pt.y > y0 + 0.021 or pt.x < 0.0:
			continue
		var mask := smoothstep(0.021, -0.119, pt.y - y0) * smoothstep(0.0, 0.39, pt.x)
		out[i] = pt.lerp(pivot + turn * (pt - pivot), mask) * _skull_scale
	return out


## A ponta do nariz tem reflexo curto e uma sombra de retorno sobre a
## columela. A asa se abre na inspiração e encolhe quando o rosto contrai.
func _profile_nose(t: Transform2D, r: float, sk: Color, dk: Color, sq: float) -> void:
	if _ala.is_empty():
		return
	var x := t.x
	var y := t.y
	var breathe := 0.0 if ko else clampf(0.86 * gasp + winded * 0.27 - sq * 0.26, -0.21, 1.0)
	var flare := clampf(float(face.get("nose_flare", 0.41)), 0.0, 1.0)
	var wing := t * _hp[8]
	var width := clampf(float(face.get("nose_tip_width", 1.0)), 0.78, 1.32)
	var nostril := wing - x * (0.018 + 0.025 * flare + breathe * 0.012) + y * (0.032 + 0.011 * breathe)
	var congestion := smoothstep(0.056, 0.614, face_marks.z) * _damage_alpha
	var opening := (0.039 + 0.013 * flare + 0.007 * breathe) * clampf(float(face.get("nostril", 1.0)), 0.71, 1.19) * (1.0 - 0.283 * congestion)
	var axis := x * opening - y * (0.009 + float(face.get("alar_slope", 0.0)))
	var tip := t * (_hp[7] + Vector2(-0.052, 0.017))
	# Sombra contínua da ponta até a base da narina, com a columela
	# separada da asa que se dilata na expiração.
	var columella := t * _hp[7] - x * 0.024 - y * 0.035
	var support := wing.lerp(columella, 0.57)
	_glow(support, (columella - wing) * 0.76, y * 0.035, Color(dk.darkened(0.11), 0.57))
	_glow(nostril, x * (opening * 1.93), y * 0.039, Color(dk.darkened(0.13), 0.73), 8)
	_glow(tip, x * 0.041, y * 0.037 * width, Color(sk.lightened(0.34), 0.49), 8)
	if r < 17.0:
		_ov(nostril, axis, y * (0.012 + 0.007 * breathe), 10, Color(dk.darkened(0.47), 0.9))
		_pl(t * _ala, Color(dk, 0.19), maxf(0.48, r * 0.015))
		return
	var vent := Transform2D(axis, y * (0.013 + 0.008 * breathe), nostril)
	var edge := PackedVector2Array([Vector2(-1.06, -0.92), Vector2(-0.74, 0.37), Vector2(-0.24, 0.91), Vector2(0.28, 0.75), Vector2(0.99, -0.46)])
	_soft(vent * edge, Color(dk.darkened(0.52), 0.84), r * 0.019, nostril - y * 0.054)
	_glow(nostril - axis * 0.173, axis * 0.93, y * (0.017 + 0.013 * breathe), Color(dk.darkened(0.68), 0.918))
	var alar := t * _ala
	var drift := (y * 0.014 - x * 0.023) * breathe + y * float(face.get("alar_height", 0.0)) * 0.39
	for i in alar.size():
		alar[i] += drift
	var center := alar[4] + x * 0.061
	if congestion > 0.016:
		_glow(center - x * 0.075, x * 0.119, y * 0.083, Color(_bruise_color(sk, 0.83), 0.62 * congestion))
		_glow(center + y * 0.036, x * 0.081, y * 0.084, Color(_bruise_color(sk, 0.15), 0.31 * congestion))
		_glow(center - x * 0.033, x * 0.081, y * 0.073, Color(_bruise_color(sk, 0.48), 0.6 * congestion))
		_glow(center - y * 0.037, x * 0.073, y * 0.024, Color(dk.darkened(0.21), 0.67 * congestion))
	_soft(alar, Color(dk, 0.289), r * 0.046, center - x * 0.21)
	_glow(center, x * 0.074, y * 0.051, Color(sk.lightened(0.25), 0.39))
	_glow(nostril - y * 0.016 - axis * 0.16, axis, y * 0.009, Color(sk.lightened(0.16), 0.46))
	var bridge := t * _hp[6] - x * 0.057
	var root := t * _hp[5] - x * 0.044
	var slope := tip - root
	_glow(bridge, slope * 0.41, x * 0.042, Color(sk.lightened(0.29), 0.41))
	_glow(bridge - x * 0.089, slope * 0.41, x * 0.053, Color(dk, 0.32))
	_glow(tip - y * 0.055, x * 0.052 + y * 0.011, y * 0.026, Color(dk, 0.43))
	if r > 29.0:
		var crease := PackedVector2Array([alar[-1], nostril - axis * 0.83 + y * 0.023, nostril + axis + y * 0.018, columella])
		_soft(crease, Color(sk.lightened(0.26), 0.42), r * 0.026, center + y)
		var dorsum := PackedVector2Array([root, bridge + x * 0.014, tip + y * 0.029, tip])
		_soft(dorsum, Color(sk.lightened(0.38), 0.35), r * 0.049, bridge - x)
		_glow(tip + y * 0.007, x * 0.025 - y * 0.01, y * 0.012, Color(sk.lightened(0.68), 0.22 + 0.24 * sheen))
		if sq > 0.04:
			_glow(root - y * 0.028, x * 0.064 - y * 0.023, y * 0.012, Color(dk, 0.55 * sq))
			_glow(root - y * 0.004, x * 0.068 - y * 0.012, y * 0.015, Color(sk.lightened(0.3), 0.41 * sq))


func _lip_corner(open: float) -> Vector2:
	var expression := 0.0 if ko else clampf(smirk, 0.0, 1.0)
	var pressure := 0.0 if ko else clampf(effort + wince * 0.67, 0.0, 1.0)
	var seam := _hp[10]
	var half_width := float(face.get("mouth_w", 0.34))
	var pout := float(face.get("pout", 0.32))
	# A comissura fica abaixo da metade anterior do olho. O
	# comprimento da boca varia sem se soltar da maxila.
	var back := lerpf(seam.x, _socket_center.x, 0.74) - clampf(half_width * 0.82 - 0.164, 0.079, 0.18)
	back += -0.047 * expression + 0.025 * open + 0.025 * pout - 0.021 * pressure
	var tilt := (float(face.get("lip_rest", 0.0)) + 0.016 * float(face.get("lip_asym", 0.0))) * dir + float(face.get("corner", 0.0)) * 0.028
	var corner_y := seam.y - 0.016 + tilt * 0.74 + 0.092 * expression - 0.033 * wince - 0.016 * winded
	return Vector2(back, corner_y)


func _profile_mouth(t: Transform2D, r: float, sk: Color, dk: Color, open: float) -> void:
	var x := t.x
	var y := t.y
	var expression := 0.0 if ko else clampf(smirk, 0.0, 1.0)
	var pressure := 0.0 if ko else clampf(effort + wince * 0.67, 0.0, 1.0)
	var seam := _hp[10]
	var shape := float(face.get("lip_roll", 1.0))
	var pout := float(face.get("pout", 0.32))
	var commissure := _lip_corner(open)
	var back := commissure.x
	var corner_y := commissure.y
	var alpha := 0.68 if has_stache() or has_beard else 0.96
	var pigment := clampf(float(face.get("lip_pigment", 0.47)), 0.2, 0.88)
	var tint := Color("#A64B46").lerp(Color("#703338"), smoothstep(0.52, 0.08, sk.get_luminance()))
	var base := _tone(sk, 0.84).lerp(tint, 0.83 * pigment)
	if fem:
		base = base.lerp(face.get("lip_tint", tint) as Color, float(face.get("lip_tint_k", 0.0)) * 0.89)
	var lip_load := smoothstep(0.038, 0.579, face_marks.w) * _damage_alpha
	base = base.lerp(_bruise_color(sk, 0.529), 0.78 * lip_load)
	var shade := base.darkened(0.27)
	var light := base.lerp(sk.lightened(0.25), 0.24)
	var join := dk.lerp(Color("#391914"), 0.58)
	var hs := clampf(float(face.get("lip_u", 0.045)) / 0.045, 0.67, 1.35) * (1.0 - 0.34 * pressure)
	var hi := clampf(float(face.get("lip_l", 0.06)) / 0.06, 0.68, 1.34) * (1.0 - 0.27 * pressure)
	hi *= 1.0 + 0.56 * lip_load
	hs *= 1.0 + 0.37 * lip_load
	var gap := open * (0.054 if has_beard else 0.083)
	var upper_curve := clampf(float(face.get("lip_upper_curve", 1.0)), 0.8, 1.28)
	var lower_curve := clampf(float(face.get("lip_lower_curve", 0.87)), 0.62, 1.16)
	var lobe := clampf(float(face.get("lip_lobes", 0.19)), 0.12, 0.28)
	var n := 16 if r >= 32.0 else (8 if r >= 11.0 else 4)
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var ucols := PackedColorArray()
	var lcols := PackedColorArray()
	var inside := PackedVector2Array()
	var guard_strip := PackedVector2Array()
	var guard_tint := PackedColorArray()
	var guard_color := Color("#D0C3AF") if _clothed() else corner.lerp(Color("#F2E1CE"), 0.71 + 0.16 * expression)
	var line := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / n
		var at := lerpf(back, seam.x - 0.012, u)
		var arch := sin(PI * u)
		var peak := smoothstep(0.0, 0.93, u)
		var bow := smoothstep(0.31, 0.83, u) * (1.0 - smoothstep(0.84, 1.0, u))
		var apex := lerpf(corner_y, seam.y, u) + 0.008 * arch * sin(6.1 * u) - 0.012 * expression * arch
		apex -= 0.009 * arch * (pout + pressure)
		var top := Vector2(at, apex + 0.008 * open * peak)
		var floor_pt := Vector2(at - 0.54 * gap * peak, apex - gap * (peak * 0.83 + arch * 0.34 * lower_curve))
		var vermilion := top + Vector2(0.036 * shape * peak, (0.037 * peak + 0.018 * arch * upper_curve + 0.064 * lobe * bow) * hs)
		var local_swell := lip_load * (1.0 - smoothstep(0.0, 0.46, absf(u - 0.46)))
		var cushion := floor_pt + Vector2(0.018 * shape * peak, -(0.043 * peak + 0.034 * arch * lower_curve) * hi * (1.0 + 0.569 * local_swell))
		var intensity := alpha * smoothstep(0.0, 0.52, u)
		upper.append(t * top)
		upper.append(t * vermilion)
		ucols.append(Color(shade, intensity))
		ucols.append(Color(base, intensity * (0.26 + 0.59 * peak)))
		lower.append(t * floor_pt)
		lower.append(t * cushion)
		lcols.append(Color(base.lerp(Color("#421B2B"), 0.521 * local_swell), intensity * 0.96))
		lcols.append(Color(light.lerp(Color("#561332"), 0.66 * local_swell), intensity * (0.31 + 0.37 * peak + 0.30 * local_swell)))
		line.append(t * top)
		if open > 0.036:
			inside.append(t * top)
			inside.append(t * floor_pt)
			if i * 4 >= n:
				var extent := (0.33 + 0.33 * peak) * (1.0 - 0.32 * smoothstep(0.25, 0.83, open))
				guard_strip.append(t * top)
				guard_strip.append(t * top.lerp(floor_pt, extent))
				var fade := smoothstep(0.061, 0.29, open + 0.16 * expression) * smoothstep(0.25, 0.83, u)
				guard_tint.append(Color(guard_color.darkened(0.47), 0.81 * fade))
				guard_tint.append(Color(guard_color, 0.9 * fade))
	if not inside.is_empty():
		_push_flat(inside, Color("#381819", 0.94))
		_push(guard_strip, guard_tint, _flat_uv(guard_strip.size()))
	_push(upper, ucols, _flat_uv(upper.size()))
	_push(lower, lcols, _flat_uv(lower.size()))
	_pl(line, Color(join, 0.61), maxf(0.33, r * 0.013 * float(face.get("lip_seam", 0.83))))
	if r >= 10.0:
		_glow(line[0], x * 0.069, y * 0.046, Color(dk, 0.53), 8)
		var roll := lower[2 * (3 * n / 4)].lerp(lower[2 * (3 * n / 4) + 1], 0.38)
		if lip_load > 0.02:
			var swollen := lower[n].lerp(lower[n + 1], 0.58)
			var tangent := x * 0.117 + y * (0.012 + 0.027 * open)
			_glow(lower[n + 1], tangent * 1.27, y * 0.067, Color(Color("#381024"), lip_load * 0.84))
			_glow(swollen, tangent, y * 0.057, Color(Color("#B84549"), lip_load * 0.77))
			_glow(swollen + y * 0.021, tangent * 0.74, y * 0.018, Color(sk.lightened(0.63), lip_load * 0.58))
		_glow(roll, x * 0.085, y * 0.029, Color(sk.lightened(0.43), 0.34 * alpha), 8)
		_glow(roll - y * 0.082, x * 0.103, y * 0.04, Color(dk, 0.335 * alpha), 8)
		if r >= 24.0:
			# A metade superior recebe menos luz. O brilho na mucosa
			# acompanha a abertura da mandíbula e some ao apertar os lábios.
			var fullness := alpha * (1.0 - 0.68 * pressure)
			_soft(line, Color(join, 0.42 * alpha), r * 0.024, line[n/2] + y)
			var lower_fold := PackedVector2Array([lower[3],lower[n + 1],lower[3 * n / 2 + 1],lower[-1]])
			_soft(lower_fold, Color(dk, 0.41 * fullness), r * 0.056, roll - y)
			# A comissura se retrai quando o masseter trava.
			var muscle := pressure * 0.41 + expression * 0.6
			var crease := line[0] - x * 0.028
			_glow(crease, x * 0.051 - y * 0.048, y * 0.025, Color(dk, (0.17 + 0.37 * muscle) * alpha))
			_glow(crease - x * 0.074, x * 0.061, y * 0.076, Color(dk, float(face.get("dimple", 0.0)) * muscle))
			_glow(roll - y * 0.047, x * 0.072, y * 0.029, Color(shade, 0.41 * fullness))
			_glow(upper[2 * (5 * n / 8) + 1], x * 0.074 + y * 0.012, y * 0.017, Color(sk.lightened(0.19), 0.36 * fullness), 8)
			_glow(roll + x * 0.016, x * 0.023, y * 0.006, Color(1.0, 0.86, 0.75, 0.49 * fullness), 8)
		if expression > 0.0 or pressure > 0.0:
			var bunch := maxf(expression, pressure * 0.72)
			_glow(line[0] - x * 0.039 + y * 0.1, x * 0.111, y * 0.056, Color(sk.lightened(0.24), 0.41 * bunch), 8)
			_glow(line[0] - x * 0.032 + y * 0.014, x * 0.027, y * 0.064 + x * 0.021, Color(dk, 0.49 * bunch), 8)


## A base do coque acompanha a presilha, a massa gira com atraso.
## A passagem de contorno usa a mesma posição e a mesma folga da lona.
func _knot_center(crown: Transform2D, b: Array, r: float) -> Vector2:
	var q: Vector2 = b[0]
	var center := crown * (q * _skull_scale)
	var loose := String(_hair_style.get("knot", "")) == "loose"
	var lag := float(pose.get("tail_root", 0.0)) * (0.29 if loose else 0.14)
	lag += float(pose.get("knot_roll",0.0)) * (0.87 if loose else 0.67)
	var arm := crown.basis_xform(q.normalized()) * float(b[1])
	center += arm.rotated(lag * dir) - arm
	center += crown.y*float(pose.get("knot_lift",0.0))*0.71
	center.y = minf(_hair_floor - float(b[1]) * r, center.y)
	return center


func _knot(crown: Transform2D, b: Array, r: float) -> void:
	var bc := _knot_center(crown, b, r)
	var br := float(b[1]) * r
	var woven := String(_hair_style.get("knot", "")) == "woven"
	var puff := not woven and (bool(hair_shape.get("puff", false)) or bool(hair_shape.get("curly", false)))
	var hcol := _local_hair_dye(hair, b[0])
	var ink := hcol.darkened(0.39)
	var lit := hcol.lightened(0.124)
	var phase := float(int(face.get("hair_seed", 7)) % 17) * 0.19
	var spin := dir * (float(pose.get("tail_root", 0.0)) - float(pose.get("tail_tip", 0.0))) * 0.22
	spin += dir * float(pose.get("knot_roll",0.0))
	var x := crown.x.normalized().rotated(spin)
	var y := crown.y.normalized().rotated(spin)
	var press := clampf(float(pose.get("knot_lift",0.0)),-0.114,0.084)
	x *= 1.0-0.55*press
	y *= 1.0+press
	_ov(bc, x * br, y * br * 0.886, 18, ink)
	var count := 18 if puff else (12 if woven else 9)
	var fibers := PackedVector2Array()
	var fiber_colors := PackedColorArray()
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	for k in count:
		var a := TAU * k / count + phase + 0.117 * sin(9.71 * k + phase)
		var v := x * cos(a) + y * sin(a)
		var n := v.orthogonal() * dir
		var group := bc + v * br * (0.763 + 0.074 * sin(19.1 * k))
		var tone := ink.lerp(lit, 0.49 - v.y * 0.273 + 0.16 * sin(k * 21.0))
		if puff:
			_dot(group, br * (0.32 + sin(3.7 * k) * 0.08), tone)
		else:
			_ov(group, n * br * 0.384, v * br * 0.218, 10, tone)
		if br <= 3.35:
			continue
		# Cada dobra sai da borda e volta ao elástico. A inclinação da
		# fibra muda ao longo do arco, evitando raios concêntricos rígidos.
		var start := bc + v * br * (0.71 + 0.149 * cos(k * 3.7)) - n * br * 0.35
		var bend := bc + v * br * (1.12 + 0.13 * sin(k * 1.56)) + n * br * 0.89
		var end := bc + (n * (0.41 + 0.29 * sin(k * 2.71)) - v * 0.31) * br
		# Os gomos do coque se sobrepõem de lado. O último feixe
		# passa por cima do elástico e esconde o centro.
		var over := k >= count - 3
		if over:
			var lane := float(k - count + 2) * 0.32 + 0.064*sin(phase + k)
			start = bc - x * br * 0.85 + y * br * (lane - 0.09)
			bend = bc + x * br * 0.091 + y * br * (lane + 0.61 + 0.08 * cos(phase))
			end = bc + x * br * 0.89 + y * br * (lane + 0.13)
		var bridge := bc + n * br * 0.79 if not over else bc + x * br * 0.47 - y * br * (0.25 + 0.23 * cos(k))
		# Reflexos estreitos em curvas que atravessam a dobra do
		# coque. Evita o desenho de três arcos escuros paralelos.
		if br > 5.0:
			var count_f := 4 if over else 2
			for strand in count_f:
				var v0 := sin(k*9.5 + strand*7.79 + phase)
				var pigment := hcol.lerp(Color("#CCDDF1") if v0 < 0.0 else Color("#EAC9AA"), 0.26 + 0.107*v0)
				for j in 11:
					var t := j * 0.1
					var mid := start.bezier_interpolate(bend,bridge,end,t)
					var normal := start.bezier_derivative(bend,bridge,end,t).normalized().orthogonal()
					var gloss := maxf(0.0,sin(PI*t))
					var width := normal * maxf(0.37,br * 0.039) * gloss
					mid += normal * br * gloss * (v0 * 0.19 + cos(5.7*t+phase) * 0.049)
					var a_f := (0.37+0.31*gloss) * gloss * smoothstep(-0.97,0.68,(bc.y-mid.y)/br)
					_fiber_pair(fibers, fiber_colors, mid-width, mid+width, Color(pigment,a_f), Color(ink,0.07*gloss), j==0)
		for j in 10:
			var u := j / 9.0
			var center := start.bezier_interpolate(bend, bridge, end, u)
			var curve := y if over else (v * cos(u * 1.86) + n * sin(u * 1.86))
			var roll := maxf(0.0, sin(PI * u))
			var broad := br * roll * (0.14 if puff and not over else 0.32 + 0.065 * sin(k * 3.47))
			var shine := HairShape.strand_gloss(curve.orthogonal(), Vector2(-0.39, -0.92), 0.2 * sin(a))
			var shade := tone.lerp(lit, 0.14 + 0.51 * roll * shine)
			_fiber_pair(pts, colors, center - curve * broad, center + curve * broad, ink, shade, j == 0)
		if woven:
			_ln(group - n * br * 0.14, group + n * br * 0.18 + v * br * 0.106, Color(lit, 0.53), maxf(0.36, br * 0.096))
	if not pts.is_empty():
		_push(pts, colors, _flat_uv(pts.size()))
	if not fibers.is_empty():
		_push(fibers,fiber_colors,_flat_uv(fibers.size()))
	_glow(bc - y * (0.52 * br), x * (0.63 * br), y * (0.37 * br), Color(ink.darkened(0.5), 0.55))


func _profile_band(t: Transform2D, r: float) -> void:
	var cloth := PackedVector2Array()
	var colors := PackedColorArray()
	var shade := corner.darkened(0.53)
	for i in 17:
		var u := i / 16.0
		var x := lerpf(-1.068, 0.837, u)
		var height := lerpf(0.301, 0.46, u) - 0.065 * sin(PI * u)
		var point := t * (Vector2(x, height) * _skull_scale)
		var light := smoothstep(-1.0, -0.073, x) * (1.0 - smoothstep(0.56, 0.91, x))
		var half := t.y * (0.071 + 0.004 * sin(43.7 * u))
		var body := shade.lerp(corner, 0.24 + light * 0.73)
		_fiber_pair(cloth, colors, point - half, point + half, body.darkened(0.28), body.lightened(0.056), false)
	_push(cloth, colors, _flat_uv(cloth.size()))
	if r > 22.0:
		var seam := PackedVector2Array()
		for i in 17:
			seam.append(cloth[i * 2].lerp(cloth[i * 2 + 1], 0.831))
		_pl(seam, Color(corner.lightened(0.42), 0.4), maxf(0.41, 0.009 * r))


func _head_body(j: Dictionary, Uh: float, sk: Color) -> void:
	var c: Vector2 = j["head"]
	var neck: Vector2 = j["neck"]
	var r := R_HEAD * Uh * _head_scale
	var up := (c - neck).normalized()
	var fw := Vector2(-up.y, up.x) * dir
	# A pele e a cartilagem cedem na linha do golpe e sobram para cima e para
	# baixo. O queixo se atrasa em relação à testa.
	var X := fw * r * (1.0 - face_push.x)
	var Y := up * r * (1.0 + 0.38 * face_push.x) + fw * r * face_push.y
	var T := Transform2D(X, Y, c)
	var hcol := hair
	var jaw_open := _jaw_pose()
	# Cisalhamento em torno da têmpora. A mecha e seu contorno ficam juntos.
	var shift := X * float(pose.get("crown_lag", 0.0)) + Y * float(pose.get("crown_lift", 0.0))
	var crown := Transform2D(X, Y + shift, c - shift * 0.42)
	var lag := float(pose.get("hair_lag", 0.0))
	var long_hair := not _hair_hang.is_empty() or not _hair_strands.is_empty() or float(hair_shape.get("side", 0.0)) >= 0.2
	if not _hang_tri.is_empty() or not _braids.is_empty() or not _hair_strands.is_empty():
		_hair_support(j, r)
		_bend_hair(lag)
	if not _hang_tri.is_empty():
		if not _pony_spine.is_empty():
			_bend_pony(T)
		var hair_mesh := _hang_ring if _ol > 0.0 else _hang_tri
		var hanging := T * hair_mesh
		for n in hanging.size():
			var q := hair_mesh[n]
			var displaced := hanging[n] + _hang_offset(T, q)
			displaced.y = minf(displaced.y, _hair_floor)
			hanging[n] = displaced
		if _ol > 0.0 or _hang_colors.size() != hanging.size():
			_push_flat(hanging, _ol_of(hcol) if _ol > 0.0 else hcol.darkened(0.14))
		else:
			var hc := _hang_colors.duplicate()
			for n in hc.size():
				hc[n] = hc[n].darkened(0.1)
			_push(hanging, hc, _hang_uv)
			# Fios descendo pelas costas, com o mesmo balanço da mecha.
			for fl: Array in _hang_flow:
				var src: PackedVector2Array = fl[0]
				var ln2 := PackedVector2Array()
				for q2 in src:
					var tip := T * q2 + _hang_offset(T, q2)
					tip.y = minf(tip.y, _hair_floor)
					ln2.append(tip)
				var dye: Color = fl[3] if fl.size() > 3 else hcol
				var tint := _strand_col(dye, float(fl[1]))
				if ln2.size() > 1 and r > 11.0:
					var axis := (ln2[-1] - ln2[0]).normalized()
					var key := Vector2(LIGHT.x + 0.39 * light_yaw, LIGHT.y).normalized()
					var gleam := HairShape.strand_gloss(axis, key, 0.11 * float(fl[1]))
					tint = Color(tint.lerp(Color("#C6DEF6"), (0.12 + 0.17 * sheen) * gleam), tint.a)
				_pl(ln2, tint, maxf(0.41, r * 0.018 * float(fl[2])))
	for b: Array in _braids:
		if _ol > 0.0 or bool(b[3]):
			_draw_braid(T, X, Y, r, hcol, b)
	if _ol > 0.0:
		_push_flat(T * _jaw_mesh(_hp_ring, jaw_open), _ol_of(sk))
		if not _main_tri.is_empty():
			_push_flat(crown * _main_ring, _ol_of(hcol))
		for tf: Array in _hair_tuft:
			_dot(crown * (tf[0] as Vector2), float(tf[1]) * r + _ol, _ol_of(hcol))
		for b: Array in _hair_balls:
			_cdot(_knot_center(crown, b, r), float(b[1]) * r, hcol)
		return
	# Pele com a luz de cima: testa clara, embaixo do queixo e nuca mais escuros.
	if r > 24.0 and not _profile_border.is_empty():
		var border := T * _jaw_mesh(_profile_border, jaw_open)
		var gradient := PackedColorArray()
		gradient.resize(border.size())
		var tone := Color(sk.r * SHADE_MAX, sk.g * SHADE_MAX, sk.b * SHADE_MAX)
		for i in range(0, border.size(), 2):
			var normal := (border[i + 1] - border[i]).normalized()
			var p := border[i]
			border[i] = p - normal * 0.316
			border[i + 1] = p + normal * 0.926
			gradient[i] = Color(tone, 0.98)
			gradient[i + 1] = Color(tone, 0.0)
		_push(border, gradient, _profile_uv)
	var fan := T * _jaw_mesh(_hp_fan, jaw_open)
	var m := fan.size()
	var cols := PackedColorArray()
	cols.resize(m)
	cols.fill(Color(sk.r * SHADE_MAX, sk.g * SHADE_MAX, sk.b * SHADE_MAX))
	_push(fan, cols, _head_uv)
	var dk := Color(sk.r * 0.42, sk.g * 0.33, sk.b * 0.36)
	if r >= 12.0 and not _facial_patch.is_empty():
		var patch := _jaw_mesh(_facial_patch, jaw_open, _facial_hinge)
		_push(T * patch, _facial_shade, _flat_uv(patch.size()))
	if r >= 7.0 and not _jaw_rim.is_empty():
		_push(T * _jaw_mesh(_jaw_rim, jaw_open), _jaw_tint, _flat_uv(_jaw_rim.size()))
	# Luz rebatida na face lateral. A cavidade do olho e a maçã giram com a cabeça.
	var intensity := clampf(0.208 + sheen * 0.065 - up.y * 0.112, 0.12, 0.42)
	_glow(c + X * 0.51 + Y * 0.13, X * 0.316, Y * 0.157, Color(dk, intensity * 0.94))
	_glow(c + X * 0.45 - Y * 0.13, X * 0.255 + Y * 0.054, Y * 0.081, Color(sk.lightened(0.34), intensity * 0.49))
	_glow(c + X * 0.16 - Y * 0.28, X * 0.22, Y * 0.135, Color(0.87, 0.27, 0.19, 0.094))
	if not _stub_tri.is_empty():
		# Pelo rente da máquina e do degradê (1.74), por baixo da calota de fios.
		_push(T * _stub_tri, _stub_cols, _stub_uv)
	var ear_c := c - X * 0.085 * _skull_scale.x - Y * 0.085
	var ecol := _tone(sk, 0.87).lerp(Color("#A34836"), 0.125)
	if float(face.get("cauli", 0.0)) > 0.5:
		ecol = ecol.lerp(Color(0.62, 0.3, 0.28), 0.35)
	if not _beard_tri.is_empty():
		var bend := float(pose.get("beard_swing", 0.0))
		var motion := beard_length * (X * sin(bend) + Y * (1.0 - cos(bend)))
		_push(_beard_points(T, _beard_tri, _beard_bind, motion, jaw_open), _jaw_light(T, bend), _beard_uv)
		if r > 9.0 and not _fuzz.is_empty():
			_push(_beard_points(T, _fuzz, _fuzz_bind, motion, jaw_open), _fuzz_col, _flat_uv(_fuzz.size()))
		if r > 10.0:
			for k in int(beard_recipe.get("cut", 0)):
				var start := Vector2(0.21 - k * 0.084, -0.27)
				_ln(T * start, T * (start - Vector2(0.09, 0.24)), Color(sk, 0.86), maxf(0.52, r * 0.031))
		if beard_recipe.has("brd"):
			_beard_plait(T, X, Y, r, motion, jaw_open)
	if long_hair and fem:
		# Lutadora de cabelo comprido: a orelha vai antes do cabelo, que a cobre onde passa por cima.
		_ear(ear_c, X, Y, r, sk, dk, ecol)
	# Cabelo por cima do crânio, com um brilho no alto.
	if not _main_tri.is_empty():
		# Tufos do crespo por baixo do volume: só a metade de fora aparece, quebrando a silhueta.
		for tf: Array in _hair_tuft:
			var tp: Vector2 = tf[0]
			var lt := clampf(0.45 + tp.y * 0.4 + float(tf[2]) * 0.15, 0.0, 1.0)
			var tint := _local_hair_dye(hcol, tp)
			var curl := tint.darkened(0.71).lerp(tint.darkened(0.46), lt)
			curl = curl.lerp(Color("#A8C3DB"), 0.091 * lt * lt)
			_dot(crown * tp, float(tf[1]) * r, curl)
		_push(crown * _main_tri, _hair_colors, _scalp_uv)
	if not _nape_hair.is_empty():
		var nape := T * _nape_hair
		for k in nape.size():
			var q := _nape_hair[k]
			nape[k] += _hang_offset(T, q)
			nape[k].y = minf(nape[k].y, _hair_floor)
		_push(nape, _nape_colors, _nape_uv)
	if not _main_tri.is_empty() or not _woven.is_empty() or int(hair_shape.get("slashes", 0)) > 0 or not String(hair_shape.get("razor", "")).is_empty():
		_hair_detail(crown, X, Y, r, hcol)
	for b: Array in _braids:
		if not bool(b[3]):
			_draw_braid(T, X, Y, r, hcol, b)
	if not _skin_tri.is_empty():
		_push_flat(T * _skin_tri, _tone(sk, 1.03))
	for b: Array in _hair_balls:
		_knot(crown, b, r)
	if not (long_hair and fem):
		_ear(ear_c, X, Y, r, sk, dk, ecol)
	var tendril := float(_hair_style.get("wisp", 0.0))
	if tendril > 0.0 and r >= 9.0:
		var soft := String(_hair_style.get("tail", _hair_style.get("tx", ""))) in ["coil", "curl"]
		var swing := float(pose.get("tail_tip", 0.0)) * 0.12 + float(pose.get("crown_lag", 0.0))
		var strand := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 16:
			var t := i / 15.0
			var x := 0.254 + sin(t * (12.0 if soft else 6.0)) * (0.029 + 0.024 * t) + swing * t * t
			var point := T * (Vector2(x, 0.38 - t * (0.28 + 0.57 * tendril)) * _skull_scale)
			var delta := X * (0.026 * (1.02 - t))
			var tone := Color(hcol, 0.87 * (1.0 - smoothstep(0.64, 1.0, t)))
			strand.append(point - delta)
			strand.append(point + delta)
			colors.append(tone)
			colors.append(Color(hcol.lightened(0.14), tone.a * 0.72))
		_push(strand, colors, _flat_uv(strand.size()))
	if not _hair_strands.is_empty():
		_draw_locks(T, r, hcol)
	if bool(face.get("headband", false)) and not bald:
		_profile_band(T, r)
	# Sobrancelha, olho e boca. Na careta (golpe recebido) e na força do golpe, a sobrancelha desce e
	# franze na frente e o olho aperta.
	# A pele já foi escalada no preparo. Agora olhos, lábios e nariz usam os mesmos eixos.
	X *= _skull_scale.x
	Y *= _skull_scale.y
	T = Transform2D(X, Y, c)
	var e := T * _socket_center
	var sq := 0.0 if ko else clampf(maxf(wince, effort * 0.6), 0.0, 1.0)
	# O rubor do esforço fica na face lateral, abaixo das pálpebras.
	# A pigmentação de base se conserva nos tons de pele mais escuros.
	var exertion_flush := clampf(gasp * 0.62 + effort * 0.38, 0.0, 1.0)
	var makeup := 0.093 + 0.11 * float(face.get("blush", 0.4)) if fem else 0.0
	if exertion_flush > 0.045 or fem:
		var tint := sk.lerp(Color("#B83626"), 0.71 - 0.25 * sk.get_luminance())
		_glow(c + X * 0.49 - Y * 0.161, X * 0.284 + Y * 0.036, Y * 0.185, Color(tint, makeup + 0.24 * exertion_flush), 10)
	if r > 22.0:
		for spot in _freckles:
			_dot(T * spot, maxf(0.48, 0.011 * r), Color(dk, 0.29))
	# A órbita fica em sombra ao baixar o queixo. A pele reflete a luz
	# do octógono sobre a maçã, têmpora e dorso do nariz.
	var hollow := Color(sk.darkened(0.68), 0.31 + 0.08 * sq)
	var lit := Color(sk.lightened(0.32), 0.19 + 0.09 * sheen)
	_glow(e - X * 0.1, X * 0.32, Y * 0.16, hollow)
	_glow(c + X * 0.42 - Y * 0.17, X * 0.28 + Y * 0.037, Y * 0.13, lit)
	_glow(c + X * 0.23 - Y * 0.36, X * 0.26 - Y * 0.13, Y * 0.14, Color(hollow, 0.19))
	_glow(c + X * 0.76 + Y * 0.35, Y * 0.16, X * 0.071, lit)
	var nasal_axis := T * (_hp[6] - _hp[5]) - c
	_glow(T * _hp[5].lerp(_hp[6], 0.53) - X * 0.056, nasal_axis * 0.61, X * 0.042, Color(lit, 0.28))
	# Planos do perfil em close, incluindo os rostos da equipe de arbitragem.
	if r >= 13.0:
		var temple := e - X * (0.32 - dir * float(face.get("temple_bias", 0.0))) + Y * 0.075
		var slope := clampf(float(face.get("malar_angle", 0.19)), 0.03, 0.4)
		var zygoma := e - X * (0.164 * float(face.get("malar_width", 1.0))) - Y * (0.016 + float(face.get("malar_height", 0.16)) - 0.046 * clampf(smirk, 0.0, 1.0) - 0.023 * sq)
		var wing := T * _hp[8] - X * 0.063 + Y * 0.052
		var cheek_k := clampf(float(face.get("cheekbone", 0.75)), 0.3, 1.16)
		_glow(temple, X * 0.19, Y * 0.223, Color(dk, 0.132 + 0.059 * sq))
		_glow(zygoma, (X - Y * slope) * 0.253, Y * 0.112, Color(sk.lightened(0.41), 0.172 * cheek_k))
		# A luz rasante acompanha a inclinação da testa e das maçãs.
		# O refletor permanece no teto quando a cabeça gira na queda.
		var panel := Vector2(LIGHT.x, LIGHT.y)
		var reflected := clampf(0.32 + up.dot(panel) * 0.61 + fw.dot(panel) * 0.32, 0.0, 1.0)
		var gloss := reflected * (0.16 + 0.41 * sheen) * (1.0 - 0.41 * sk.get_luminance())
		var brow := T * _hp[3] - X * (0.108 - 0.021 * sq) - Y * 0.053
		var spot := Color(1.0, 0.968, 0.887, gloss)
		_glow(brow, Y * 0.162 - X * 0.052, X * 0.052, spot)
		_glow(zygoma + X * 0.077, X * 0.121 - Y * 0.026, Y * 0.038, spot)
		if r > 28.0:
			var arch := e + Y * (0.226 - 0.068 * sq) + X * 0.024
			_glow(arch, X * 0.119 - Y * 0.028, Y * 0.031, Color(spot, 0.72 * gloss))
			var lower_lid := e - Y * (0.08 - 0.034 * sq)
			_glow(lower_lid, X * 0.167 + Y * 0.026, Y * 0.017, Color(dk, 0.33))
			_glow(lower_lid + Y * 0.022, X * 0.133 + Y * 0.018, Y * 0.013, Color(spot, 0.59 * gloss))
		_glow(wing - X * 0.076 - Y * 0.076, Y * 0.167 + X * 0.09, X * 0.04, Color(dk, 0.22))
		_glow(wing, X * 0.075, Y * 0.055, Color(sk.lightened(0.28), 0.44))
		if r > 23.0 and not has_beard:
			var fold := wing - X * 0.135 - Y * (0.132 - 0.035 * sq)
			var crease_k := clampf(float(face.get("aging", 0.0)) + 0.69 * sq + 0.6 * smirk, 0.0, 1.0)
			_glow(fold, X * 0.089 + Y * 0.149, X * 0.022, Color(dk, 0.113 + 0.19 * crease_k))
			_glow(fold - X * 0.06, X * 0.064 + Y * 0.132, X * 0.053, Color(sk.lightened(0.21), 0.16 + 0.15 * crease_k))
		if r >= 21.0:
			# O masseter ganha volume ao fechar a mandíbula, o queixo e
			# o sulco mentolabial descem junto com a boca ao recuperar ar.
			var flex := clampf(sq * 1.12 + effort * 0.27 - jaw_open * 0.37, 0.0, 1.0)
			var muscle := T * Vector2(0.201, -0.43 - 0.036 * jaw_open)
			var tension := float(face.get("masseter", 0.9)) * (0.091 + 0.32 * flex)
			# A barba cheia cobre o reflexo da pele sob a costeleta.
			if has_beard and float(beard_recipe.get("ch", 0.0)) > 0.0:
				tension *= 1.0 - 0.89 * clampf(float(beard_recipe.get("op", 1.0)), 0.0, 1.0)
			_glow(muscle, Y * 0.222 + X * 0.073, X * (0.118 + 0.051 * flex), Color(sk.lightened(0.27), tension))
			_glow(muscle + X * 0.152, Y * 0.217 + X * 0.109, X * 0.069, Color(dk, tension * 0.72))
			if not has_beard:
				var chin := T * (_hp[13] + Vector2(-0.109, 0.092).rotated(-0.09 * jaw_open)) - (X * 0.068 + Y * 0.086) * jaw_open
				_glow(chin, X * 0.111, Y * 0.081, Color(sk.lightened(0.29), 0.23))
				_glow(chin + Y * 0.092, X * 0.124 - Y * 0.018, Y * 0.041, Color(dk, 0.24))
			if not has_stache():
				var philtrum := T * _hp[8] - X * 0.036
				var bow := T * _hp[9] - X * 0.043
				var ridge := bow - philtrum
				_glow(philtrum.lerp(bow, 0.32), ridge * 0.58, X * 0.035, Color(dk, 0.26))
				_glow(philtrum.lerp(bow, 0.62) - X * 0.037, ridge * 0.49, X * 0.031, Color(sk.lightened(0.36), 0.31))
	# O edema e a equimose ficam sob o arco e as pálpebras.
	if _damage_alpha > 0.0:
		if face_marks.x >= 0.0:
			_local_bruises(T, sk, e)
		if not pressure_2d.is_empty():
			_pressure_mark(ORBIT, 1.0, T)
		var puff := _orbital_edema()
		if puff > 0.01:
			_orbital_ridge(e, X, Y, sk, puff)
	_profile_brow(e, X, Y, r, sk, dk, sq)
	_profile_eye(e, X, Y, r, sk, dk, sq)
	_profile_mouth(T, r, sk, dk, jaw_open)
	# O bigode se apoia no lábio superior e usa os mesmos eixos da boca.
	if has_stache():
		_draw_moustache(T, X, Y, r)
	_profile_nose(T, r, sk, dk, sq)
	# O suor reflete o painel superior sem escurecer as pálpebras.
	if sheen > 0.05 and not long_hair:
		var light := sheen * clampf(0.68 - up.y * 0.33, 0.35, 1.0)
		_glow(c + X * 0.62 + Y * 0.5, X * 0.21, Y * 0.13, Color(1.0, 0.93, 0.81, 0.42 * light), 10)
		_dot(c + X * 0.54 + Y * 0.55, maxf(0.27, r * 0.011), Color(1.0, 0.96, 0.91, 0.42 * light))
		_glow(c + X * 0.6 - Y * 0.14, X * 0.18, Y * 0.045, Color(1.0, 0.88, 0.73, 0.29 * light), 8)
	if _clothed():
		var age_k := smoothstep(32.0, 58.0, float(face.get("age", 42)))
		var crease := Color(sk.darkened(0.72), age_k * 0.48)
		_ln(e - X * 0.18 - Y * 0.018, e - X * 0.34 - Y * 0.12, crease, maxf(0.63, r * 0.032))
		_ln(e - X * 0.10 - Y * 0.135, e + X * 0.08 - Y * 0.16, crease, maxf(0.6, r * 0.028))
		_glow(e - X * 0.19 - Y * 0.205, X * 0.32, Y * 0.18, Color(sk.darkened(0.73), age_k * 0.24))
		if duty in ["seguranca", "reporter", "arbitro"]:
			var cord := Color("#1E2027")
			var start := ear_c - X * 0.113
			var bend := start - X * 0.25 - Y * 0.46
			_ln(start, bend, cord, maxf(0.72, r * 0.043))
			_ln(bend, bend - Y * 0.42 + X * 0.08, cord, maxf(0.72, r * 0.04))
			_ov(ear_c, X * 0.106, Y * 0.134, 10, cord)
			_dot(ear_c + Y * 0.04, r * 0.045, Color("#89919D"))
		if duty == "medico":
			var lens := e + X * 0.187
			_ln(ear_c + Y * 0.105, lens + Y * 0.084, Color("#183541"), maxf(1.0, r * 0.057))
			_ov(lens, X * 0.087, Y * 0.136, 10, Color(0.51, 0.82, 0.91, 0.45))
			_ln(lens - X * 0.079 + Y * 0.064, lens + X * 0.04 - Y * 0.067, Color(1, 1, 1, 0.7), maxf(0.66, r * 0.045))
	if outfit == "" and not _clothed():
		_perspiration(T, sheen * clampf(0.81 - up.y * 0.27, 0.4, 1.0))
		if j.has("crossing_2d"):
			var crossing: Vector4 = j.crossing_2d
			var delta := Vector2(crossing.x,crossing.y)-c
			var shade := (1.0-smoothstep(0.96,1.92,delta.length()/r))*crossing.z
			if shade > 0.017:
				var axis := delta.normalized()*r
				var tangent := axis.orthogonal()
				var edge := c + delta.limit_length(r*0.654) + Vector2.DOWN*0.071*r
				_glow(edge,axis*0.597,tangent*(0.63+0.087*crossing.w),Color(0.082,0.047,0.056,0.573*shade))
				_glow(edge+axis*0.081,axis*0.291,tangent*0.446,Color(0.092,0.051,0.066,0.346*shade))
	# Cada luva que fecha a guarda intercepta parte do refletor no rosto.
	if outfit == "" and not _clothed():
		for hand_key: String in ["na_wr", "fa_wr"]:
			var delta := (j[hand_key] as Vector2) - c
			var cover := 1.0 - smoothstep(0.65, 2.35, delta.length() / r)
			if cover > 0.02:
				var center := c + delta.limit_length(0.67 * r) * 0.55 + Vector2.DOWN * r * 0.11
				_glow(center, X * 0.6, Y * 0.53, Color(0.11, 0.06, 0.08, cover * 0.32), 10)
	# Olho inchado, nariz sangrando e corte.
	if face_marks.x < 0.0 and bruise > 0.12 and _damage_alpha > 0.0:
		# A pele apanhando: maçã e testa avermelham primeiro (o sangue sobe para a pele batida).
		var flush := clampf((bruise - 0.12) * 1.3, 0.0, 0.8) * _damage_alpha
		_glow(c + X * 0.52 - Y * 0.1, X * 0.3, Y * 0.2, Color(0.78, 0.2, 0.16, 0.22 * flush), 8)
		_glow(c + X * 0.45 + Y * 0.42, X * 0.3, Y * 0.13, Color(0.75, 0.22, 0.18, 0.14 * flush), 8)
	if face_marks.x < 0.0 and bruise > 0.25 and _damage_alpha > 0.0:
		_glow(e + X * 0.02 - Y * 0.06, X * (0.23 + 0.15 * bruise), Y * (0.12 + 0.08 * bruise), Color(0.38, 0.12, 0.2, 0.65 * bruise * _damage_alpha))
	if face_marks.x < 0.0 and bruise > 0.6 and _damage_alpha > 0.0:
		# 1.60: lábio partido e inchado; com sangue, a boca fica vermelha e escorre pelo canto.
		var lp := clampf((bruise - 0.6) * 2.5, 0.0, 1.0) * _damage_alpha
		var mouth := T * (_hp[10] - Vector2(0.061, 0.019 + jaw_open * 0.059))
		_ov(mouth, X * 0.1, Y * 0.055, 8, Color(_tone(sk, 0.86).lerp(Color(0.62, 0.16, 0.2), 0.55), 0.75 * lp))
		_ln(mouth + Y * 0.04, mouth - Y * 0.045 + X * 0.01, Color(0.3, 0.03, 0.05, 0.7 * lp), maxf(0.6, r * 0.03))
	if face_marks.x < 0.0 and bruise > 0.4 and _damage_alpha > 0.0:
		# Galo na testa e a maçã do outro lado marcada: o rosto apanha em mais de um lugar.
		var gk := clampf((bruise - 0.4) * 1.7, 0.0, 1.0) * _damage_alpha
		var gs := float(int(face.get("texture_seed", 0)) % 5) * 0.03
		_glow(c + X * (0.56 + gs) + Y * (0.52 - gs), X * 0.13, Y * 0.09, Color(0.6, 0.14, 0.2, 0.4 * gk), 8)
		_glow(c + X * (0.6 + gs) + Y * (0.56 - gs), X * 0.07, Y * 0.03, Color(_tone(sk, 1.3), 0.25 * gk), 6)
		_glow(c + X * 0.3 - Y * 0.2, X * 0.14, Y * 0.12, Color(0.5, 0.12, 0.22, 0.3 * gk), 8)
	if wear.swipe.w > .001 and AppSettings.injuries == 0:
		_draw_glove_print(T)
	if cut > 0.0 and _damage_alpha > 0.0:
		if sites.is_empty():
			_cut_mark(T, wound, cut, bleed, tracks[0], traces[0])
		else:
			for i in sites.size():
				if float(sites[i]) > 0.0:
					var site: Vector2 = FightDamage.SITES[i]
					_cut_mark(T, site, sites[i], local_flow(i), tracks[i], traces[i])


## As cores ficam presas à superfície que já acompanha a respiração e
## a flexão do membro. Só recalculamos pigmento ao mudar a intensidade.
## A semente visual distingue as bordas sem consumir o sorteio da luta.
func _injury_colors(zone: int, amount: float, steps: int, visibility: float = 1.0) -> PackedColorArray:
	var strength := clampf(amount, 0.0, 1.0)
	var fade := clampf(visibility * _damage_alpha, 0.0, 1.0)
	var seed_i := int(face.get("texture_seed", 0)) % 719
	var key := Vector4i(zone, roundi(strength * 255.0), steps, roundi(fade * 255.0))
	var cache: Array = _injury_masks.get(zone, [])
	if not cache.is_empty() and cache[0] == key and cache[1] == skin and cache[2] == seed_i:
		return cache[3]
	# As mesmas coordenadas quantizadas geram o mesmo tom ao saltar no replay.
	strength = key.y / 255.0
	fade = key.w / 255.0
	var phase := seed_i * 0.331 + zone * 7.47
	var red := _bruise_color(skin, 0.043)
	var plum := _bruise_color(skin, 0.49)
	var center := _bruise_color(skin, 0.98)
	var depth := smoothstep(0.157, 0.824, strength)
	var spread := 0.571 + 0.528 * smoothstep(0.029, 0.856, strength)
	var mix_k := smoothstep(0.014, 0.411, strength)
	var shift := 0.192 * cos(phase)
	var palette := PackedColorArray()
	palette.resize((steps + 1) * (steps + 1))
	for row in steps + 1:
		var y := 2.0 * row / steps - 1.0
		for column in steps + 1:
			var x := 2.0 * column / steps - 1.0
			var offset := 0.069 * sin(7.8 * x + 4.23 * y + phase) + 0.053 * cos(8.62 * y - phase)
			var u := x - offset - 0.09 * sin(y * 3.91 + phase)
			var v := y + 0.44 * offset
			var variation := sin(16.8 * u + 5.3 * v - phase) * sin(12.7 * v + 3.2 * u)
			var crease := 0.0
			match zone:
				RIBS:
					v += 0.183 * u - 0.069 * u * u
					crease = cos(11.21 * v + 1.71 * u + phase * 0.141) * 0.327 + 0.371
					u += 0.081 * sin(8.6 * v)
				THIGH:
					v -= 0.171 * u
					crease = 1.0 - smoothstep(0.042, 0.248, absf(v + 0.092 + 0.048 * sin(u * 3.4)))
					crease += depth * 0.63 * (1.0 - smoothstep(0.01, 0.187, absf(v - 0.382 + 0.211 * u)))
				CALF:
					u += 0.31 * v
					crease = 1.0 - smoothstep(0.021, 0.26, absf(u - 0.019 * sin(v * 2.9)))
				ORBIT:
					v -= 0.58 * u * u - 0.169
					crease = 1.0 - smoothstep(0.03, 0.29, absf(v))
				CHEEK:
					v += 0.207 * u + 0.086 * u * u
					crease = 1.0 - smoothstep(0.011, 0.21, absf(v - 0.09 * sin(u * 3.8)))
			# Um impacto central e dois focos mais fracos acompanham a
			# fibra. O halo avança antes do núcleo, sem mudar de posição
			# quando a intensidade ou a aproximação da câmera varia.
			var distance := sqrt(u * u + v * v)
			var side := Vector2((u - 0.37 - shift) * 1.06, (v + 0.173) * 1.39).length()
			var outer := Vector2((u + 0.338) * 1.167, (v - 0.23 + shift) * 1.67).length()
			var border := smoothstep(1.0, 0.716, maxf(absf(x), absf(y)))
			var field := smoothstep(spread, 0.021, distance + 0.084 * variation)
			var lobes := maxf(smoothstep(0.56 * spread, 0.0, side), smoothstep(0.46 * spread, 0.0, outer))
			field = maxf(field, lobes * (0.53 + 0.37 * depth))
			var pooled := smoothstep(0.23, 0.99, field + 0.16 * variation + crease * 0.16 + lobes * 0.156)
			# Sangue extravasado concentra pigmento nos sulcos. A pele
			# vizinha fica ruborizada, com uma transição irregular.
			var tint := red.lerp(plum, depth * (0.209 + 0.788 * pooled))
			var mottled := smoothstep(0.15,0.68,variation+0.287*crease)*depth
			tint = tint.lerp(center,0.449*mottled)
			tint = tint.lerp(center, clampf(depth * pooled * (0.42 + 0.59 * crease + 0.34 * variation), 0.0, 1.0))
			var opacity := field * (0.48 + 0.293 * strength + 0.125 * variation) + 0.251 * crease * sqrt(field)
			tint.a = clampf(opacity + 0.164*mottled*sqrt(field), 0.0, 0.91) * border * fade * mix_k
			palette[row * (steps + 1) + column] = tint
	var strip := PackedColorArray()
	for j in steps:
		if j > 0:
			strip.append(strip[-1])
			strip.append(palette[j * (steps + 1)])
		for i in range(j * (steps + 1), (j + 1) * (steps + 1)):
			strip.append(palette[i])
			strip.append(palette[i + steps + 1])
	_injury_masks[zone] = [key, skin, seed_i, strip]
	return strip


## As duas extremidades de cada faixa são amostradas na própria pele.
## A equimose não ultrapassa o contorno mesmo quando a perna dobra.
## A compressão clareia o centro por alguns milissegundos. O rubor
## retorna de fora para dentro e se dissipa na fibra que recebeu o golpe.
func _pressure_mark(region: int, visibility: float, face_frame: Transform2D = Transform2D.IDENTITY) -> void:
	var p := pressure_2d[region]
	if p.z <= 0.0 or visibility <= 0.01:
		return
	var gain := _damage_alpha * visibility * sqrt(p.z)
	var push := gain * (1.0 - smoothstep(0.008,0.112,p.w))
	var flush := gain * smoothstep(0.012,0.123,p.w) * (1.0 - smoothstep(0.195,2.16,p.w))
	var scale := 0.71 + 0.31 * smoothstep(0.013,0.28,p.w)
	var center: Vector2
	var cross: Vector2
	var along: Vector2
	if region == ORBIT:
		var x := clampf(p.x/R_HEAD-0.137,0.09,0.603)
		var y := clampf(p.y/R_HEAD,-0.486,0.49)
		center = face_frame * Vector2(x,y)
		cross = face_frame.x * 0.274 - face_frame.y * 0.057
		along = face_frame.y * 0.211
	else:
		var at := 0.0
		match region:
			RIBS: at = clampf(1.315+p.y,0.83,1.10 if fem else 1.885)
			THIGH: at = clampf(1.161-p.y,0.95,1.662)
			CALF: at = clampf(2.637-p.y,2.139,3.031)
		var x := clampf(0.87*p.x,-0.37,0.39)
		center = _at(at,x)
		cross = _at(at,x + 0.265)-_at(at,x - 0.265)
		along = _at(at+0.091,x) - _at(at-0.091,x)
	cross *= scale
	along *= scale
	var red := _bruise_color(skin,0.025)
	_glow(center, cross*1.249, along*1.47, Color(red, 0.57*flush + 0.24*push))
	_glow(center, cross*0.777, along*0.763, Color(skin.lightened(0.167), 0.81*push))
	_glow(center+cross*0.161, cross*0.863, along*0.63, Color(_bruise_color(skin,0.411),0.48*flush))
	# Durante a compressão a borda superior projeta sombra no sulco e
	# a inferior recolhe luz. A inversão segue o retorno da camada funda
	# do 3D, amostrado no relógio salvo com o impacto.
	if region != ORBIT and p.w < .18 and not AppSettings.reduce_motion and _skin_detail >= SkinQuality.BALANCED:
		const Tissue := preload("res://scripts/ui/fight2d/tissue_response.gd")
		const Build := preload("res://scripts/ui/fight2d/athlete_build.gd")
		var zone: String = ["body","leg","calf"][region]
		var pad: float = Build.profile(self).pad
		var strength := float(face.get("muscle",.5))
		var brace := effort if region == RIBS else float(pose.get("quad_nl",0.))
		var shallow := Tissue.pulse(zone,p.w,p.z,pad,strength)
		var deep := Tissue.deep_pulse(zone,p.w,p.z,pad,strength,brace)
		var depth := clampf(7.8*(shallow.x + deep.x),-1.,1.)
		var relief := gain*absf(depth)
		var low := along * signf(along.y) * signf(depth)
		var reach := .27 + 1.4*p.w
		_glow(center - low*reach, cross*.77, along*.57, Color(skin.darkened(.62),relief*.61))
		_glow(center + low*reach, cross*.79, along*.47, Color(skin.lightened(.31),relief*.56))
	if _skin_detail >= SkinQuality.BALANCED and cross.length() > 6.0:
		for j in 3:
			var q := center + cross*(0.342*j-0.343) + along*0.377
			_glow(q, cross*0.257, along*0.497, Color(red,0.323*flush))


func _skin_contusion(zone: int, amount: float, level: float, side: float, unit: float, visibility: float) -> void:
	var body := zone == RIBS
	var steps := 18 if unit > 77.0 else (12 if unit > 39.0 else 6)
	var span := 0.596 if body else (0.527 if zone == THIGH else 0.493)
	# No tronco com top a área pigmentada termina abaixo do elástico.
	if body and fem:
		level = minf(level, 1.102)
		span = 0.358
	var width := 0.891 if body else 0.923
	var drift := sin(float(int(face.get("texture_seed", 0)) % 61) + 2.771 * zone) * 0.067
	var cols := _injury_colors(zone, amount, steps, visibility)
	var pts := PackedVector2Array()
	var prev := Vector2.ZERO
	var diff := Vector2.ZERO
	for j in steps + 1:
		var y := 2.0 * j / steps - 1.0
		var at := level + y * span
		var center := side + drift * (1.0 - y * y)
		var left := _at(at, maxf(-0.963, center - width))
		var right := _at(at, minf(0.963, center + width))
		var delta := (right - left) / steps
		if j > 0:
			if j > 1:
				pts.append(pts[-1])
				pts.append(prev)
			for i in steps + 1:
				pts.append(prev + diff * i)
				pts.append(left + delta * i)
		prev = left
		diff = delta
	_push(pts, cols, _flat_uv(pts.size()))
	if unit < 19.0 or amount <= 0.194:
		return
	# A luz rasante destaca a saliência, enquanto o sulco fica em sombra.
	var across := (_at(level, side + 0.22) - _at(level, side - 0.22))
	var along := _at(level + 0.069, side) - _at(level - 0.069, side)
	var bright := skin.lightened(0.37)
	var dark := _bruise_color(skin, 0.91)
	var flushed := _bruise_color(skin, 0.126)
	var swell := smoothstep(0.19, 0.95, amount) * visibility * _damage_alpha
	var phase := float(int(face.get("texture_seed", 0)) % 71) + zone * 6.37
	if body and amount > 0.121:
		# Acúmulo lateral por baixo do arco das costelas. O centro
		# roxo ganha densidade sobre a pele já avermelhada na periferia.
		var pigment := 1.0 - smoothstep(0.235,0.548,skin.get_luminance())
		var severity := smoothstep(0.307-0.186*pigment,0.927-0.253*pigment,amount)*visibility*_damage_alpha
		var ribs := _at(level,clampf(side, -0.33,0.27))
		var axis := across*1.12 - along*0.68
		var height := along*(1.885 if fem else 2.59)
		var blush := flushed.lerp(Color("#A72B22"),pigment*0.53)
		_glow(ribs,axis*1.42,height*1.16,Color(blush,0.854*severity))
		_glow(ribs-across*0.128,axis,height,Color(_bruise_color(skin,0.591),0.788*severity))
		_glow(ribs+along*0.116,axis*0.733,height*0.794,Color(dark,0.822*severity))
	# O edema projeta uma sombra curta embaixo de cada costela.
	# Na coxa acompanha a faixa oblíqua e na canela desce pelo eixo.
	if unit >= 33.0:
		for row in (3 if body else 1):
			var line := PackedVector2Array()
			var path := PackedVector2Array()
			var lift := (row - 1) * 0.157 if body else 0.0
			for j in 6:
				var u := j / 5.0 - 0.5
				var delta := 0.027 * sin(phase + u * 4.2 + row)
				var at := level + lift + delta + u * (-0.143 if body else (0.47 if zone == CALF else 0.084))
				var across_u := clampf(side + u * (-0.32 if zone == CALF else 1.07), -0.839, 0.839)
				line.append(_at(at, across_u))
				path.append(_at(at + 0.032, across_u + (0.061 if zone == CALF else 0.0)))
			_soft(line, Color(dark, swell * 0.22), unit * 0.138, line[2] - along)
			_soft(path, Color(bright, swell * (0.041 + 0.036 * sheen)), unit * 0.102, path[2] + along)
	for i in (17 if unit >= 75.0 else (7 if unit >= 41.0 else 3)):
		var sx := sin(i * 7.61 + phase)
		var sy := cos(i * 4.996 - phase)
		var local := _at(level + span * (sy * 0.439 + 0.061 * sx), clampf(side + 0.39 * sx, -0.713, 0.713))
		var axis := along * (0.126 * cos(i*3.7+phase) + 0.31 * sy) + across * (0.251 + 0.197 * sx)
		_glow(local, axis, axis.orthogonal() * (0.47 + 0.24 * sx), Color(flushed if i % 3 == 2 else dark, swell * (0.47 + 0.172 * sy)), 7)
		if unit >= 75.0:
			_dot(local + axis * 0.19, unit * (0.004 + 0.002 * sx), Color(dark, 0.29 * swell))
		if unit > 41.0 and i % 2 == 0:
			_glow(local - along * 0.133, across * 0.37, along * 0.156, Color(bright, swell * (0.156 + 0.16 * sheen)), 7)


## Faixas menores seguem a órbita e o plano da maçã do rosto.
func _cheek_contusion(zone: int, amount: float, origin: Vector2, x: Vector2, y: Vector2) -> void:
	var steps := 16 if x.length() > 24.0 else (10 if x.length() > 11.0 else 6)
	var cols := _injury_colors(zone, amount, steps)
	var pts := PackedVector2Array()
	for j in steps:
		var height := 2.0 * j / steps - 1.0
		var left := origin - x + y * height
		if j > 0:
			pts.append(pts[-1])
			pts.append(left)
		for i in steps + 1:
			var pt := left + x * (2.0 * i / steps)
			pts.append(pt)
			pts.append(pt + y * (2.0 / steps))
	_push(pts, cols, _flat_uv(pts.size()))


## A vermelhidão progride para equimose onde há impactos repetidos.
## A órbita acompanha o olho já ajustado às proporções deste rosto.
func _local_bruises(t: Transform2D, skin: Color, eye: Vector2) -> void:
	var X := t.x
	var Y := t.y
	var m := face_marks * (Vector4.ONE * 1.74 - face_marks * 0.74) * _damage_alpha
	var orbital := maxf(m.x, m.y * 0.31)
	var tension := clampf(wince + effort * 0.38 + smirk * 0.24, 0.0, 1.0)
	var puff := _orbital_edema()
	var rim_color := _bruise_color(skin, 0.934)
	var skin_light := smoothstep(0.03, 0.41, skin.get_luminance())
	var wine := _bruise_color(skin, 0.591)
	var flush := _bruise_color(skin, 0.057)
	var reflected := skin.lightened(0.34)
	var settled := wear.mature.min(face_marks) * _damage_alpha
	if orbital > 0.025:
		var rim := eye - Y * (0.088 + 0.027 * puff - 0.029 * tension)
		if X.length() > 8.0:
			var pooled := maxf(face_marks.x, face_marks.y * 0.23)
			_cheek_contusion(ORBIT, sqrt(pooled), rim - X * 0.111, X * 0.409, Y * (0.181 + 0.097 * puff))
		_mottling(rim - X * 0.128 - Y * 0.039, X, Y, orbital, 0.0)
		_glow(rim, X * 0.31, Y * 0.162, Color(flush, orbital * 0.343))
		_glow(rim - X * 0.08, X * 0.197 + Y * 0.039, Y * 0.088, Color(wine, orbital * 0.45))
		_glow(eye - X * 0.105 + Y * 0.085, X * 0.24, Y * 0.13, Color(wine, m.x * 0.52))
		_glow(eye + Y * 0.232 - X * 0.12, X * 0.227, Y * 0.124, Color(flush, m.x * 0.42))
		_glow(eye + Y * 0.265 - X * 0.13, X * 0.126, Y * 0.03, Color(reflected, m.x * 0.34))
		# A sombra acompanha o sulco sob a pálpebra, não cobre a pupila.
		var shadow := rim - X * 0.09 - Y * 0.05
		_glow(shadow, X * 0.153 - Y * 0.028, Y * 0.051, Color(rim_color, 0.68 * orbital))
		_glow(shadow + Y * 0.036, X * 0.105, Y * 0.018, Color(reflected, 0.42 * orbital), 8)
		if X.length() > 12. and _skin_detail >= SkinQuality.BALANCED:
			# A pálpebra inferior ganha volume entre os dois vincos.
			var fold := rim - X * .122 - Y * (.062 + .047 * puff)
			var depth := (.53 * orbital + .26 * puff) * _damage_alpha
			var contour := PackedVector2Array([fold - X * .157 + Y * .038, fold - X * .052 - Y * .022, fold + X * .081 - Y * .017, fold + X * .154 + Y * .021])
			_soft(contour, Color(rim_color, depth), X.length() * (.013 + .014 * puff), eye)
			_glow(fold + Y * .054, X * .149 - Y * .021, Y * .036, Color(reflected, depth * (.36 + .22 * sheen)), 9)
			_glow(fold - Y * .026, X * .233 + Y * .014, Y * .133, Color(rim_color, settled.x * .73))
			_glow(eye + Y * .118 - X * .111, X * .198 + Y * .051, Y * .070, Color(wine, settled.x * .69))
			# Pontos de hemorragia sob a pele, fixos no atleta.
			var phase := float(int(face.get("texture_seed", 0)) % 53)
			for k in 12:
				var p := fold + X * (.17 * cos(k * 2.41 + phase)) + Y * (.096 * sin(k * 5.7 - phase))
				_glow(p, X * .013, Y * .009, Color(wine, .63 * depth), 6)
	if m.y > 0.025:
		var malar := eye - X * 0.173 - Y * (0.06 + float(face.get("malar_height", 0.16)) - 0.051 * tension)
		if X.length() > 8.0:
			var plane := X * (0.266 + 0.036 * face_marks.y) - Y * (0.045 - 0.027 * tension)
			_cheek_contusion(CHEEK, sqrt(face_marks.y), malar - Y * 0.049 - X * 0.016, plane * 1.476, Y * 0.259)
			var pressure := smoothstep(0.13, 0.93, face_marks.y) * _damage_alpha
			var arc := PackedVector2Array([malar - X * 0.234 - Y * 0.027, malar - X * 0.074 - Y * 0.134, malar + X * 0.068 - Y * 0.139, malar + X * 0.149 - Y * 0.082])
			_soft(arc, Color(rim_color, pressure * 0.59), X.length() * 0.093, malar + Y * 0.044)
			_glow(malar + Y * 0.013 - X * 0.073, plane * 0.479, Y * (0.021 + 0.018 * tension), Color(reflected, pressure * (0.21 + 0.25 * sheen)))
		_mottling(malar - Y * 0.049, X, Y, m.y, 13.8)
		_mottling(malar + Y * 0.023 + X * 0.068, X, Y, m.y, 29.4)
		_glow(malar, X * 0.365 + Y * 0.103, Y * 0.19, Color(flush, m.y * 0.231))
		_glow(malar - X * .067 - Y * .11, X * .214 - Y * .035, Y * .124, Color(rim_color, .59 * settled.y))
		_glow(malar - X * 0.052, X * 0.218, Y * 0.126, Color(wine, m.y * 0.38))
		_glow(malar - X * 0.091 - Y * 0.068, X * 0.145 + Y * 0.06, Y * 0.072, Color(wine, m.y * 0.59))
		_glow(malar + Y * 0.059, X * 0.108, Y * 0.036, Color(reflected, m.y * 0.41), 8)
	if m.z > 0.025:
		var nose := t * (_hp[8] + Vector2(-0.073, 0.101))
		var wing := t * (_hp[8] + Vector2(-0.109 - 0.014 * gasp, 0.041 + 0.013 * gasp))
		_glow(wing + Y * .051, X * .131, Y * .18, Color(wine, .52 * settled.z))
		var bridge := t * _hp[6] - X * 0.069
		var arch := (nose - bridge) * 0.679
		_glow(wing, X * 0.089, Y * 0.067, Color(rim_color, m.z * 0.85), 9)
		_glow(bridge.lerp(nose, 0.29), arch, arch.orthogonal() * 0.67, Color(flush, m.z * 0.63), 9)
		_glow(bridge + arch * 0.24, arch * 0.61, arch.orthogonal() * 0.28, Color(rim_color, m.z * (0.421 + 0.257 * skin_light)), 9)
		_glow(nose, X * 0.145, Y * 0.225, Color(flush, m.z * 0.74))
		_glow(nose - Y * 0.067, X * 0.09 + Y * 0.014, Y * 0.066, Color(wine, m.z * 0.64), 8)
		_glow(nose + Y * 0.062, X * 0.027, Y * 0.078, Color(reflected, m.z * 0.43), 8)
	if m.w > 0.025:
		var lip := t * (wound_anchor(FightDamage.SITES[3]) / _skull_scale)
		var fold := t * _lip_corner(_jaw_pose())
		_glow(lip - Y * .05, X * .157, Y * .085, Color(wine, .59 * settled.w))
		_glow(fold, X * 0.074 - Y * 0.036, Y * 0.047, Color(rim_color, m.w * 0.81), 8)
		_glow(lip - Y * (0.058 + 0.029 * m.w), X * 0.129, Y * 0.032, Color(rim_color, m.w * 0.72), 8)
		_glow(lip, X * 0.205, Y * 0.129, Color(wine, m.w * 0.72))
		_glow(lip - Y * 0.039, X * 0.133, Y * 0.047, Color(flush, m.w * 0.52))
		_glow(lip - Y * 0.028 + X * 0.021, X * 0.064, Y * 0.013, Color(reflected, 0.55 * m.w), 8)


## Mantém os quatro IDs do motor. A narina e o canto da boca variam com
## o perfil. O ponto do lábio acompanha a abertura e o sorriso.
func wound_anchor(local: Vector2) -> Vector2:
	if _hp.size() < 15:
		return local
	if local.y > 0.25:
		var sq := 0.0 if ko else clampf(maxf(wince, effort * 0.6), 0.0, 1.0)
		var arc := _brow_curve(sq)
		var u := 0.253 + 0.011 * float(int(face.get("texture_seed", 0)) % 9)
		var focus := arc[0].lerp(arc[1], u).lerp(arc[1].lerp(arc[2], u), u)
		return (_socket_center + focus + Vector2(0.0, 0.014)) * _skull_scale
	if local.x > 0.84:
		# Nos perfis estreitos a projeção do septo é menor que o
		# comprimento nominal do nariz.
		var strain := 0.0 if ko else maxf(wince, effort * 0.6)
		var breath := 0.0 if ko else clampf(0.86 * gasp + winded * 0.27 - strain * 0.26, -0.21, 1.0)
		var flare := clampf(float(face.get("nose_flare", 0.41)), 0.0, 1.0)
		return (_hp[8] + Vector2(-0.031 - 0.019 * flare - breath * 0.009, 0.016 + 0.009 * breath)) * _skull_scale
	if local.y < -0.4:
		var gape := _jaw_pose()
		var commissure := _lip_corner(gape)
		var back := commissure.x
		var corner_y := commissure.y
		var u := 0.46
		var gap := gape * (0.061 if has_beard else 0.105)
		var x := lerpf(back, _hp[10].x - 0.012, u) - 0.2 * gap
		return Vector2(minf(x, _hp[10].x - 0.031), lerpf(corner_y, _hp[10].y, u) - 0.017 - 0.84 * gap) * _skull_scale
	var tension := clampf(wince + effort * 0.38 + smirk * 0.24, 0.0, 1.0)
	return (_socket_center - Vector2(0.057, 0.046 + float(face.get("malar_height", 0.16)) * 0.84 - 0.043 * tension)) * _skull_scale


## O quadro de replay compartilha os fluxos originais. A redução entre lances
## é só de apresentação e não modifica o instantâneo recebido do motor.
func local_flow(site: int) -> float:
	if flows.is_empty():
		return bleed if sites.is_empty() or wound == FightDamage.SITES[site] else 0.0
	var total := float(flows[0]) + float(flows[1]) + float(flows[2]) + float(flows[3])
	return float(flows[site]) * minf(1.0, bleed / maxf(0.001, total))


## Filme aderente e frente líquida têm respostas distintas. A película
## já depositada conserva o trajeto anterior durante uma mudança de apoio.
## Os dois vetores continuam sendo os da gravação de cada canal.
func _flow_front(old: Vector2, down: Vector2, stream: float, dt: float) -> Vector2:
	var wet := clampf(sheen, 0.0, 1.0)
	var amount := clampf(stream, 0.0, 1.0)
	var limit := clampf(0.114 + 2.03 * amount + 0.106 * wet * smoothstep(0.084, 0.47, amount), 0.15, 1.23)
	var length := old.length()
	var speed := (0.285 + 1.24 * amount) * (1.0 + 0.32 * wet)
	if length <= 0.00001:
		return down * minf(speed * dt, limit)
	# A frente pode continuar descendo na vertical do mundo depois de
	# atingir o comprimento de equilíbrio. A curva não salta com a câmera.
	var mobility := 0.41 + 2.6 * amount + 0.73 * wet
	var release := 1.0 - exp(-dt * (mobility + speed / (0.281 + length)))
	var angle := old.angle_to(down)
	var direction := old.normalized().rotated(angle * release)
	var distance := move_toward(length, limit, dt * (speed if length < limit else 0.082))
	return direction * minf(distance, 1.23)


func advance_tracks(dt: float, between: bool) -> void:
	if cut <= 0.0 or dt <= 0.0:
		return
	var tilt := deg_to_rad(float(pose.get("torso", 0.0)) + float(pose.get("head", 0.0)) * 0.5 - float(pose.get("rot", 0.0)))
	var down := Vector2(sin(tilt), -cos(tilt))
	var streams := PackedFloat32Array()
	for i in tracks.size():
		var stream := 0.0
		if sites.is_empty():
			stream = bleed if i == 0 else 0.0
		elif i < sites.size():
			stream = local_flow(i)
		streams.append(stream)
		var length := tracks[i].length()
		if between:
			traces[i] = traces[i].move_toward(Vector2.ZERO, dt * 0.51)
		elif length > traces[i].length() and stream > 0.012:
			traces[i] = traces[i].lerp(tracks[i], 1.0 - exp(-dt * (1.1 + 1.6 * stream)))
		else:
			traces[i] = traces[i].move_toward(Vector2.ZERO, dt * 0.0024)
		if between or stream < 0.012:
			tracks[i] = tracks[i].move_toward(Vector2.ZERO, dt * (0.46 if between else 0.032))
			continue
		tracks[i] = _flow_front(tracks[i], down, stream, dt)
	wear.run_film(tracks, streams, dt, between)


## Perfil aproximado no espaço de desenho da cabeça. O contorno frontal
## passa pelo nariz, projeta o lábio e volta para o sulco do queixo.
func _inside_face(p: Vector2) -> bool:
	if _hp.size() < 17:
		return p.length_squared() < 0.94
	var q := p / _skull_scale
	if q.x < -0.19 or q.y > 0.79 or q.y < _hp[15].y + 0.012:
		return false
	if q.y < _hp[16].y:
		var jaw := lerpf(_hp[16].x, _hp[15].x, inverse_lerp(_hp[16].y, _hp[15].y, q.y))
		if q.x < jaw:
			return false
	if q.x < 0.61:
		return q.y > -0.72 - 0.49 * q.x
	var section := 1
	if q.y < _hp[11].y:
		section = 11
	elif q.y < _hp[8].y:
		section = 8
	elif q.y < _hp[5].y:
		section = 5
	while section < 13 and q.y < _hp[section + 1].y:
		section += 1
	var a := _hp[section]
	var b := _hp[section + 1]
	var u := clampf((a.y - q.y) / maxf(0.001, a.y - b.y), 0.0, 1.0)
	return q.x < lerpf(a.x, b.x, u) - 0.016


## O relevo desvia o fluxo para a têmpora e o sulco nasolabial.
## O parâmetro é distância percorrida na pele, independente do zoom.
func _blood_path(site: Vector2, track: Vector2) -> PackedVector2Array:
	var start := wound_anchor(site)
	var path := PackedVector2Array([start])
	var distance := track.length()
	if distance < 0.009:
		return path
	var steps := clampi(ceili(distance * 31.0), 2, 39)
	var seed_x := float(int(face.get("texture_seed", 0)) % 29) + site.y * 11.0
	var brow := site.y > 0.25
	var nose := site.x > 0.84
	var lip := site.y < -0.4
	var side := track.x / distance
	var gravity := clampf(-track.y / distance, 0.0, 1.0)
	var puff := _orbital_edema()
	var malar := smoothstep(0.08, 0.89, face_marks.y) * _damage_alpha
	var diverted := 0.112 + 0.041 * puff + 0.019 * malar
	var bend := diverted if brow else (0.097 if nose else (0.023 if lip else 0.043 + 0.057 * malar))
	var gape := _jaw_pose()
	var forward := smoothstep(0.07, 0.91, gravity)
	for j in range(1, steps + 1):
		var u := float(j) / steps
		var at := u * distance
		var p := start + track * u
		var curve := smoothstep(0.0, 0.244 if brow else 0.189, at)
		var drift := 0.013 * sin(18.0 * at + seed_x) + 0.0034 * cos(43.0 * at + seed_x)
		# Um giro desvia primeiro a ponta. A base contorna o relevo
		# do olho inchado, da asa do nariz e do sulco abaixo do lábio.
		p.x -= side * 0.063 * sin(PI * u) * smoothstep(0.0, 0.34, at)
		p.x -= curve * (bend * (1.0 - 0.25 * smoothstep(0.24, 0.56, at)) * forward + drift)
		if nose:
			# O sulco ao lado da asa desvia o sangue para o canto
			# da boca. Ele desce reto quando passa a borda do lábio.
			p.x -= (0.054 + 0.041 * gape) * smoothstep(0.088, 0.201, at) * forward
			p.x += 0.039 * smoothstep(0.249, 0.407, at) * forward
		elif brow:
			p.x -= 0.021 * sin(8.9 * at) * puff * curve * forward
			p.x += (0.061 + 0.033 * malar) * smoothstep(0.412, 0.874, at) * forward
		elif lip:
			p.x += (0.014 - 0.021 * gape) * sin(21.0 * at) * forward
		else:
			p.x += 0.038 * smoothstep(0.124, 0.416, at) * forward
		if not _inside_face(p):
			# Interpola o último trecho para manter a extremidade no
			# contorno mesmo durante giro da cabeça e câmera lenta.
			var prev := path[path.size() - 1]
			for k in 3:
				var half := prev.lerp(p, 0.5)
				if _inside_face(half):
					prev = half
				else:
					p = half
			if prev.distance_squared_to(path[path.size() - 1]) > 0.00001:
				path.append(prev)
			break
		path.append(p)
	return path


## A gota livre parte da extremidade visível do mesmo canal desenhado.
func blood_tip(site: Vector2, track: Vector2) -> Vector2:
	var path := _blood_path(site, track)
	return path[path.size() - 1]


## O fluxo maior molha a pele ao redor do canal principal. A mancha
## se divide ao redor do osso, orientada no espaço local da cabeça.
## O ramo lateral permanece na pele e não gera uma gota extra no palco.
func _blood_wash(frame: Transform2D, local: PackedVector2Array, width: float, fresh: float, phase: float, brow: bool) -> void:
	var n := local.size()
	if n < 4 or fresh <= 0.026:
		return
	var mass := fresh * (0.72 + 0.28 * sheen)
	var wash := Color("#99231B", 0.39 * mass)
	var dark := Color("#690D0D", 0.73 * mass)
	var side := 1.0 if brow else -1.0
	var distance := 0.0
	var seep := PackedVector2Array()
	var end := 0.368 + 0.437 * mass + 0.066 * cos(phase)
	var cap := minf(0.78, local[0].distance_to(local[n - 1]) * end)
	for i in range(1, n):
		var tangent := local[i] - local[i - 1]
		distance += tangent.length()
		var amount := smoothstep(0.013, 0.17, distance) * (1.0 - smoothstep(cap - 0.076, cap + 0.189, distance))
		if amount <= 0.002:
			continue
		var drift := 0.031 * sin(phase + 17.0 * distance)
		var point := local[i] + Vector2(side * (0.057 + 0.061 * distance + drift), -0.012) * amount
		if not _inside_face(point):
			continue
		var center := frame * point
		var pool := (center - frame * local[i]) * 0.5
		var axis := (frame * local[i] - frame * local[i - 1]).normalized()
		_glow(center - pool, pool * 1.397, axis * width * (0.68 + 0.39 * amount), Color(wash, wash.a * amount))
		if distance > cap:
			continue
		seep.append(center)
		if width > 2.7 and i % 3 == 1:
			var fleck := point + Vector2(side * (0.031 + 0.049 * cos(phase + 31.0 * distance)), 0.02)
			if _inside_face(fleck):
				_ov(frame * fleck, axis * width * 0.154, axis.orthogonal() * width * 0.092, 6, dark)
	if seep.size() > 1:
		_pl(seep, dark, width * 0.244)
		_glow(seep[-1], frame.x * 0.041, frame.y * 0.048, wash)
		if width > 2.:
			var last := (seep[-1] - seep[-2]).normalized()
			_ov(seep[-1], last * width * .31, last.orthogonal() * width * .17, 8, dark)
			_dot(seep[-1] - last * width * .13, width * .064, Color(1.,.73,.69,.59 * mass))


## Uma fita de largura variável conserva o miolo úmido e a borda mais
## escura, sem círculos sobrepostos nem emendas entre segmentos.
func _blood_film(path: PackedVector2Array, width: float, fresh: float, seed_x: float, wet: Color, radius: float, drying: bool = false) -> void:
	var n := path.size()
	if n < 2:
		return
	var core := PackedVector2Array()
	var tint := PackedColorArray()
	var rim := Color(0.241, 0.032, 0.042, 0.84 * wet.a)
	var edge := Color(0.43, 0.041, 0.014, 0.0)
	var distance := 0.0
	var highlights := PackedVector2Array()
	var fill := PackedVector2Array()
	var cols := PackedColorArray()
	var outer := PackedVector2Array()
	for i in n:
		var tangent := path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]
		var normal := tangent.orthogonal().normalized()
		if i > 0:
			# O comprimento das ondulações não varia com o fluxo.
			# O filete afina sem tremular quando começa a secar.
			distance += path[i].distance_to(path[i - 1])
		var u := float(i) / (n - 1)
		var drop := smoothstep(0.82, 1.0, u)
		var at := distance * 15.8 / radius
		var ripple := 0.181 * sin(at * 2.15 + seed_x) + 0.114 * sin(0.849 * at - seed_x)
		# A borda antiga se rompe e afina até sumir. Uma trilha
		# recente sustenta um menisco arredondado na extremidade.
		var coating := 1.0
		if drying:
			coating = (1.0-smoothstep(0.62,1.0,u))*(0.71+0.29*cos(3.1*at+seed_x))
		var thick := width * maxf(0.121, 0.534 - 0.314 * u + 0.132 * drop + ripple)
		thick *= 0.31 + 0.69*coating
		var mist := 0.304 + 0.231 * sin(1.147 * at + seed_x)
		var edge_offset := normal * (thick + width * mist + 0.71)
		var half := normal * thick
		core.append(path[i] - edge_offset)
		core.append(path[i] - half)
		tint.append(edge)
		tint.append(Color(rim,rim.a*coating))
		if i > 0 and width > 1.37 and fresh > 0.11 and cos(at * 1.71 + seed_x) > 0.812:
			var offset := half * (0.46 if normal.x < 0.0 else -0.46)
			highlights.append(path[i - 1].lerp(path[i], 0.49) + offset)
			highlights.append(path[i - 1].lerp(path[i], 0.81) + offset)
		var left := path[i] - half
		var right := path[i] + half
		fill.append(left)
		fill.append(right)
		var wetness := (0.721 + 0.279 * cos(1.89 * at + seed_x)) * (1.0 - 0.41 * u * (1.0 - fresh))
		var fluid := rim.lerp(wet, wetness)
		var caught := normal.dot(Vector2(-0.6, -0.8))
		var a := rim.lerp(fluid, 0.64 - 0.35 * caught)
		var b := rim.lerp(fluid, 0.69 + 0.31 * caught)
		cols.append(Color(a,a.a*coating))
		cols.append(Color(b,b.a*coating))
		outer.append(path[i] + normal * (thick + width * (0.63 - mist) + 0.71))
		outer.append(right)
	_push(core, tint, _flat_uv(n * 2))
	_push(fill, cols, _flat_uv(n * 2))
	_push(outer, tint, _flat_uv(n * 2))
	for i in range(0, highlights.size(), 2):
		_ln(highlights[i], highlights[i + 1], Color(0.997, 0.631, 0.487, 0.462 * fresh), width * 0.081)


## Imprime as costuras no ponto de contato. O arrasto pode atingir
## uma pele íntegra e escurece sem afetar a contusão nem o sangramento.
func _draw_glove_print(t: Transform2D) -> void:
	var mark := wear.swipe
	var mass := smoothstep(.002,.26,mark.w)
	var ink := Color("#950e15").lerp(Color("#470e10"),smoothstep(1.,16.,wear.swipe_age))
	var along := (t.x - t.y * mark.z) * (.58 + .42 * mass)
	for k in 6:
		var offset := .038 * k - .095
		var p := Vector2(mark.x,mark.y + offset)
		if not _inside_face(p * _skull_scale):
			continue
		var span := .144 + .075 * sin(k * 3.74 + mark.y * 31.)
		_glow(t * p, along * span, t.y * .057, Color(ink, .57 * mass), 8)


## A cor da marca seca não depende do fluxo do instante. A passagem pelo
## corner limpa a película e conserva o foco e a contusão.
func _cut_mark(t: Transform2D, local: Vector2, severity: float, flow: float, track: Vector2, trace: Vector2) -> void:
	var brow := local.y > 0.25
	var lip := local.y < -0.4
	var nose := local.x > 0.84
	# wound_anchor e blood_tip já incluem a proporção do crânio.
	# A mesma base do palco evita descolar a primeira gota no replay.
	var frame := Transform2D(t.x / _skull_scale.x, t.y / _skull_scale.y, t.origin)
	var start := frame * wound_anchor(local)
	var r := t.x.length()
	var scale := minf(severity * 2.07, 1.0)
	var dry := Color(skin.darkened(0.68).lerp(Color("#460F0D"), 0.79), (0.49 + scale * 0.41) * _damage_alpha)
	var spread := (0.14 + 0.19 * scale) * _damage_alpha
	_glow(start - t.x * 0.053 - t.y * 0.039, t.x * (0.16 + 0.11 * scale), t.y * 0.143, Color(0.29, 0.095, 0.17, spread), 10)
	_glow(start + t.y * 0.038, t.x * 0.111, t.y * 0.032, Color(0.94, 0.53, 0.38, spread * 0.63), 8)
	_glow(start, t.x * (0.13 + 0.08 * scale), t.y * 0.076, Color(0.56, 0.06, 0.12, dry.a * 0.48), 10)
	var phase := float(int(face.get("texture_seed", 0)) % 29) + local.y * 17.31
	var line := t.x + t.y * ((0.19 + 0.21 * sin(phase)) if brow else -0.239 + 0.27 * cos(phase))
	if lip:
		line = (t.y - t.x * 0.135) * 0.52
	elif nose:
		line = (t.x - t.y * 0.11) * 0.39
	var tension := 0.0 if ko else clampf(0.61 * wince + 0.42 * effort + 0.29 * sting, 0.0, 1.0)
	var edge := line * (0.036 + 0.092 * scale) * (1.0 - (0.117 * tension if brow else 0.0))
	var slit := PackedVector2Array([start - edge, start + t.y * 0.008 - edge * 0.43, start, start + edge * 0.27 - t.y * 0.004, start + edge * 0.81])
	_soft(slit, dry, maxf(0.52, r * (0.006 + 0.014 * scale)), start - (t.x if lip else t.y))
	if AppSettings.injuries != 0:
		return
	var fresh := smoothstep(0.009, 0.408, flow)
	if r > 17.0:
		# Luz superior e sombra da borda em relevo. O nariz tem origem
		# na narina e dispensa o desenho de uma fissura comprida.
		var normal := (t.x if lip else t.y) * (0.017 + 0.036 * scale)
		var crease := start + normal * (0.38 if nose else 0.64)
		_glow(crease, edge, normal, Color(skin.lightened(0.254), 0.41 * scale), 8)
		_glow(start - normal, edge * 1.11, normal, Color(dry.darkened(0.48), 0.55 * scale), 8)
		if not nose:
			var line_top := PackedVector2Array()
			var surface := PackedColorArray()
			for i in 9:
				var u := i / 8.0
				var amount := sin(PI * u)
				var origin := start + edge * (1.84 * u - 1.0) + normal * (0.14 * sin(phase + 13.0 * u))
				var half := normal * (0.277 + 0.083 * tension + 0.09 * fresh + 0.067 * cos(phase + 23.1 * u)) * amount
				_fiber_pair(line_top, surface, origin - half, origin + half, dry.darkened(0.59), dry.lightened(0.018), false)
				# Os dois bordos refletem a luz em sentidos opostos.
				if r >= 29.0 and i > 0 and i < 8:
					_glow(origin + half * 1.7, edge * 0.31, normal * 0.66, Color(_bruise_color(skin, 0.43), amount * 0.69))
					_glow(origin - half * 1.51, edge * 0.163, normal * 0.39, Color(skin.lightened(0.19), amount * 0.42))
			_push(line_top, surface, _flat_uv(line_top.size()))
	var wet := Color(0.242, 0.043, 0.031, 0.57).lerp(Color(0.563, 0.032, 0.048, 1.0), fresh)
	wet.a *= 1.0 - 0.052 * sheen
	if trace.length_squared() > 0.015:
		var old := frame * _blood_path(local, trace)
		var stain := Color(0.318, 0.071, 0.044, 0.171 + 0.161 * scale)
		var residue := maxf(0.52, r*(0.018+0.023*scale))
		if r > 18.0 and _skin_detail >= SkinQuality.BALANCED:
			_blood_film(old,residue,0.0,phase+0.61,stain,r,true)
		elif old.size() > 1:
			_glow(old[0].lerp(old[-1],0.44), (old[-1]-old[0])*0.63, (old[-1]-old[0]).orthogonal().normalized()*residue, stain)
		if r >= 21.0 and old.size() > 1 and _skin_detail >= SkinQuality.BALANCED:
			# Borda difusa de pigmento que o suor dilui. O resíduo
			# deve terminar em transparência quando o fluxo muda.
			for i in range(1, old.size()):
				var delta := old[i] - old[i - 1]
				var fade := 1.0 - smoothstep(0.59, 1.0, float(i) / old.size())
				var wide := r * (0.029 + 0.036 * scale + 0.016 * sin(i * 2.16 + phase))
				_glow(old[i] - delta * 0.5, delta * 1.21, delta.orthogonal().normalized() * wide, Color(stain, 0.26 * fade))
	if fresh > 0.019:
		# Pequenas estrias de pigmento junto à lesão. A pressão da
		# órbita deixa uma zona rubra larga e uma fenda mais escura.
		if r > 14. and _skin_detail >= SkinQuality.BALANCED:
			var reach := .18 * scale + .04
			for k in 26:
				var v := float(k) * 2.39996 + phase
				var span := sqrt(float(k + 1) / 26.) * reach
				var loc := wound_anchor(local) + Vector2(cos(v),sin(v) * .69 - .26) * span
				if not _inside_face(loc):
					continue
				var size := (.008 + .018 * absf(sin(v * 13.))) * (.64 + .36 * fresh)
				var p := frame * loc
				_glow(p, t.x * size, t.y * size, Color(wet, .81 * fresh), 6)
				if k % 5 == 0:
					_dot(p, r * size * .36, Color(dry,.97 * fresh))
		_glow(start, edge * 1.59, (t.x if lip else t.y) * (0.032 + 0.064 * fresh), Color(wet, fresh * 0.89), 8)
		_glow(start - edge * 0.357, edge * 0.69, (t.x if lip else t.y) * 0.049, Color(Color("#730910"), 0.91 * fresh))
		_ln(slit[1], slit[3], Color(0.131, 0.018, 0.032, dry.a), maxf(0.43, r * 0.016))
		if r > 16. and not nose:
			_pl(slit, Color(dry.darkened(.54), .88 * scale), maxf(.75, r * .017))
			_ln(slit[2] + t.y * .015, slit[4] + t.y * .013, Color(1.,.75,.67,.61 * fresh), maxf(.36, r * .007))
	if track.length_squared() < 0.0004:
		return
	var trail := _blood_path(local, track)
	if trail.size() < 2:
		return
	var path := frame * trail
	var supply := smoothstep(0.07, 0.82, flow)
	var radius := 0.008 + 0.009 * scale + 0.021 * fresh + 0.023 * supply
	var factor := 0.731 if lip else (0.813 if nose else (1.0 if brow else 0.892))
	var width := maxf(0.559 + 0.494 * fresh, r * radius * factor)
	if r >= 17.0 and path.size() >= 4:
		var softness := 0.096 + 0.130 * sheen
		_pl(path, Color(0.49, 0.029, 0.041, softness), width * (1.29 + sheen * 0.68))
		if r > 26.0 and not lip and not nose and _skin_detail >= SkinQuality.BALANCED:
			_blood_wash(frame, trail, width, fresh, phase, brow)
	if r < 17.0 or _skin_detail == SkinQuality.PERFORMANCE:
		_pl(path, wet.lerp(Color("#650710"), 0.32 * fresh), width)
	else:
		_blood_film(path, width, fresh, phase, wet, r)
	if fresh > 0.06:
		var tip := path[path.size() - 1]
		var along := (tip - path[path.size() - 2]).normalized()
		var depth := width * (0.443 + 0.246 * fresh)
		var center := tip - along * depth * 0.4
		_glow(center - along*depth*0.77, along.orthogonal()*width, along*depth*1.97, Color(wet, fresh*0.359))
		_ov(center, along.orthogonal() * (depth * 0.71), along * depth, 9, wet.darkened(0.31))
		_glow(center, along.orthogonal() * (depth * 0.67), along * depth, wet)
		if r > 19.0:
			_dot(center - Vector2(0.224, 0.34) * depth, maxf(0.27, depth * 0.165), Color(1.0, 0.67, 0.6, wet.a * fresh*0.68))


# --- Malha única ---------------------------------------------------------------------------
# O lutador inteiro vai para uma malha só. Cada peça entra como uma fita de linhas de dois
# vértices (frente e trás) e é emendada na anterior por uma linha sem área, que a placa de vídeo
# descarta. Assim cada lutador é uma única chamada de desenho por quadro, em vez de mais de cem
# pedaços com um buffer cada, o que pesa no celular.

## Meia largura da borda suave das linhas, em pixels da tela do jogo.
const FEATHER := 1.25


static func _flat_uv(n: int) -> PackedVector2Array:
	var got: Variant = _flat_uvs.get(n)
	if got != null:
		return got
	var u := PackedVector2Array()
	u.resize(n)
	u.fill(UV_FLAT)
	_flat_uvs[n] = u
	return u


## Emenda: repete o último vértice e o primeiro da peça nova.
func _join(first: Vector2) -> void:
	var n := _mp.size()
	if n > 0:
		_mp.append(_mp[n - 1])
		_mp.append(first)
		_mc.resize(n + 2)
		_mu.resize(n + 2)


func _push(pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array) -> void:
	if pts.is_empty():
		return
	_join(pts[0])
	_mp.append_array(pts)
	_mc.append_array(cols)
	_mu.append_array(uvs)


func _push_flat(pts: PackedVector2Array, col: Color) -> void:
	var m := pts.size()
	if m == 0:
		return
	_join(pts[0])
	_mp.append_array(pts)
	var cc := PackedColorArray()
	cc.resize(m)
	cc.fill(col)
	_mc.append_array(cc)
	_mu.append_array(_flat_uv(m))


func _flush(ci: CanvasItem) -> void:
	# O cinturão tem a textura dele: a fita do corpo é cortada ali e continua por cima.
	if _belt_at >= 4:
		_strip(ci, _mp.slice(0, _belt_at), _mc.slice(0, _belt_at), _mu.slice(0, _belt_at))
		draw_belt(ci, belt_photo, _belt_quad, Color(Color.WHITE, clampf(belt * 1.6, 0.0, 1.0)))
		_strip(ci, _mp.slice(_belt_at), _mc.slice(_belt_at), _mu.slice(_belt_at))
		_belt_at = -1
		_belt_quad = PackedVector2Array()
		return
	_strip(ci, _mp, _mc, _mu)


func _strip(ci: CanvasItem, points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array) -> void:
	var rows := points.size() >> 1
	if rows < 2:
		return
	var need := (rows - 1) * 6
	_ensure_idx(need)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _strip_idx.slice(0, need), points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), _shading())


## Índices da fita (dois triângulos por fileira), crescendo quando precisa.
static func _ensure_idx(need: int) -> void:
	if _strip_idx.size() < need:
		var q0 := _strip_idx.size() / 6
		var q1 := maxi(need / 6 + 513, q0 * 2)
		_strip_idx.resize(q1 * 6)
		for q in range(q0, q1):
			var a := q * 2
			var k := q * 6
			_strip_idx[k] = a
			_strip_idx[k + 1] = a + 1
			_strip_idx[k + 2] = a + 2
			_strip_idx[k + 3] = a + 1
			_strip_idx[k + 4] = a + 3
			_strip_idx[k + 5] = a + 2


## Polígono qualquer (em coordenadas locais) já quebrado em triângulos, no formato de fita.
static func _tri_rows(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if poly.size() < 3:
		return out
	var tri := Geometry2D.triangulate_polygon(poly)
	if tri.is_empty():
		push_warning("Rig2D: polígono da cabeça não triangulou")
		return out
	var t := 0
	while t + 2 < tri.size():
		var a := poly[tri[t]]
		var c := poly[tri[t + 2]]
		if not out.is_empty():
			out.append(out[out.size() - 1])
			out.append(a)
		out.append(a)
		out.append(poly[tri[t + 1]])
		out.append(c)
		out.append(c)
		t += 3
	return out


## Contorno de um polígono (em coordenadas locais): fita de largura 2·o em cima da borda.
static func _ring_rows(poly: PackedVector2Array, o: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	if n < 3:
		return out
	for i in n + 1:
		var p := poly[i % n]
		var d := poly[(i + 1) % n] - poly[(i + n - 1) % n]
		var nn := Vector2(-d.y, d.x).normalized() * o
		out.append(p + nn)
		out.append(p - nn)
	return out


## Oval em ziguezague (um lado e o outro), pronto para virar fita.
static func _zigzag(n: int) -> PackedVector2Array:
	var got: Variant = _zig.get(n)
	if got != null:
		return got
	var u := PackedVector2Array()
	for k in n / 2 + 1:
		var a := TAU * float(k) / float(n)
		u.append(Vector2(cos(a), sin(a)))
		u.append(Vector2(cos(a), -sin(a)))
	_zig[n] = u
	return u


## Orelha: aba com borda, concha funda e o lóbulo; do lutador de agarrão, inchada.
func _ear(ear_c: Vector2, X: Vector2, Y: Vector2, r: float, sk: Color, dk: Color, ecol: Color) -> void:
	var cauli := clampf(float(face.get("cauli", 0.0)), 0.0, 1.0)
	var k := lerpf(1.0, float(face.get("ear", 1.0)), 0.66)
	X *= k * 1.12 * lerpf(1.0, float(face.get("ear_width", 1.0)), 0.72) * (1.0 + 0.18 * cauli)
	Y *= k * 1.16 * lerpf(1.0, float(face.get("ear_height", 1.0)), 0.76) * (1.0 - 0.1 * cauli)
	var curve := clampf(float(face.get("ear_helix", 1.0)), 0.74, 1.28)
	var concha := clampf(float(face.get("ear_concha", 1.0)), 0.77, 1.22)
	var rot := clampf(float(face.get("ear_rotate", 0.0)), -0.14, 0.14)
	var ax := (X - Y * (0.104 + rot)) * (0.163 + 0.031 * concha)
	var ay := (Y - X * (0.103 * curve - rot)) * (0.214 + 0.052 * curve)
	_glow(ear_c - X * 0.061 - Y * 0.068, X * 0.216, Y * 0.298, Color(dk, 0.702))
	var ear := PackedVector2Array([ear_c + ay - ax, ear_c + ay + ax,
		ear_c - ay - ax, ear_c - ay + ax])
	var tone := sk.lerp(ecol, 0.37)
	var tint := Color(tone.r * SHADE_MAX, tone.g * SHADE_MAX, tone.b * SHADE_MAX)
	var shade := tint.darkened(0.105)
	_push(ear, PackedColorArray([tint, tint, shade, shade]), _ear_uv)
	if r < 9.0:
		return
	_glow(ear_c - ax * 0.409 + ay * 0.638, ax * 0.258 + ay * 0.091, ay * 0.097, Color(sk.lightened(0.49), 0.34))
	_glow(ear_c - ax * 0.18 + ay * 0.138, ax * 0.087, ay * 0.27, Color(sk.lightened(0.394), 0.39))
	_glow(ear_c + ax * 0.14 - ay * 0.566, ax * 0.28, ay * 0.198, Color(sk.lightened(0.27), 0.36))
	if r >= 19.0:
		# O canal auditivo fica sob o trago. O relevo da anti-hélice
		# se divide no alto e perde definição com a fibrose da cartilagem.
		var relief := clampf(float(face.get("ear_antihelix", 1.0)), 0.73, 1.32)
		var tragus := clampf(float(face.get("ear_tragus", 1.0)), 0.8, 1.21)
		var ear_xf := Transform2D(ax, ay, ear_c)
		var crease := dk.lerp(Color("#5B291E"), 0.25).darkened(0.3)
		var rim := tone.lightened(0.35)
		var depth := 1.0 - 0.31 * cauli
		var helix := ear_xf * PackedVector2Array([
			Vector2(-0.37, -0.29), Vector2(-0.66, 0.126), Vector2(-0.615, 0.492),
			Vector2(-0.31, 0.691), Vector2(0.092, 0.66), Vector2(0.48, 0.424),
			Vector2(0.579, 0.126), Vector2(0.423, 0.022)])
		_soft(helix, Color(crease, 0.66 * depth), r * 0.024, ear_c)
		_soft(helix, Color(rim, 0.49 * depth), r * 0.019, ear_c + ay)
		var fold := ear_xf * PackedVector2Array([
			Vector2(0.263, 0.206), Vector2(-0.019, 0.381), Vector2(-0.303 * relief, 0.354),
			Vector2(-0.23 * relief, 0.013), Vector2(0.088, -0.33), Vector2(0.205, -0.451)])
		_soft(fold, Color(crease, 0.59 * depth), r * 0.031, ear_c + ax * 0.28)
		_soft(fold, Color(rim, 0.61 * depth), r * 0.019, ear_c - ax)
		var canal := ear_c + ax * 0.32 - ay * 0.16
		_glow(canal, ax * 0.193, ay * 0.211, Color(crease.darkened(0.54), 0.92 * depth), 8)
		_glow(canal + ax * 0.19, ax * (0.197 * tragus), ay * 0.176, Color(rim, 0.68 * depth), 8)
		if r > 34.0:
			var crux := ear_xf * PackedVector2Array([Vector2(-0.45, 0.463), Vector2(-0.18, 0.348), Vector2(0.19,0.489)])
			_soft(crux, Color(crease, 0.5 * depth), r * 0.019, ear_c + ay)
			var lobe := ear_xf * PackedVector2Array([Vector2(0.047, -0.465), Vector2(0.332, -0.492), Vector2(0.521, -0.331)])
			_soft(lobe, Color(crease, 0.46 * depth), r * 0.021, ear_c)
	if cauli > 0.05:
		# A cartilagem espessada preenche a parte alta da concha.
		# Mantém o canal, o trago e o contorno do lóbulo visíveis.
		var scar := ear_c - ax * 0.229 + ay * 0.226
		_glow(scar, ax * 0.53, ay * 0.36, Color(tone.lightened(0.193), 0.69 * cauli))
		_glow(scar + ay * 0.105, ax * 0.32, ay * 0.11, Color(tone.lightened(0.52), 0.4 * cauli))
		_glow(scar - ay * 0.311, ax * 0.215 - ay * 0.29, ax * 0.263, Color(tone.lightened(0.162), 0.49 * cauli))


func _ov(c: Vector2, ax: Vector2, ay: Vector2, n: int, col: Color) -> void:
	_push_flat(Transform2D(ax, ay, c) * _zigzag(n), col)


func _dot(c: Vector2, r: float, col: Color) -> void:
	_push_flat(Transform2D(Vector2(r, 0), Vector2(0, r), c) * _zigzag(8 if r < 2.5 else (12 if r < 7.0 else 16)), col)


## Linha com borda suave: borda, miolo e borda, numa fita só (vai, volta e vai).
func _ln(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var nn := Vector2(-d.y, d.x) / l
	var ni := nn * (w * 0.5)
	var no := nn * (w * 0.5 + FEATHER)
	var c0 := Color(col.r, col.g, col.b, 0.0)
	var n := _mp.size()
	if n > 0:
		_mp.append(_mp[n - 1])
		_mp.append(a + no)
		_mc.append(c0)
		_mc.append(c0)
	_mp.append(a + no)
	_mp.append(a + ni)
	_mp.append(b + no)
	_mp.append(b + ni)
	_mp.append(b + ni)
	_mp.append(b - ni)
	_mp.append(a + ni)
	_mp.append(a - ni)
	_mp.append(a - ni)
	_mp.append(a - no)
	_mp.append(b - ni)
	_mp.append(b - no)
	_mc.append(c0)
	_mc.append(col)
	_mc.append(c0)
	_mc.append(col)
	_mc.append(col)
	_mc.append(col)
	_mc.append(col)
	_mc.append(col)
	_mc.append(col)
	_mc.append(c0)
	_mc.append(col)
	_mc.append(c0)
	_mu.append_array(_flat_uv(14 if n > 0 else 12))


## Linha quebrada com borda suave e quina emendada.
func _pl(p: PackedVector2Array, col: Color, w: float) -> void:
	var n := p.size()
	if n < 2:
		return
	if n == 2:
		_ln(p[0], p[1], col, w)
		return
	var hi := w * 0.5
	var ho := hi + FEATHER
	var c0 := Color(col.r, col.g, col.b, 0.0)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.resize(n * 6)
	cols.resize(n * 6)
	var prev := Vector2.ZERO
	for i in n:
		var q := p[i]
		var sn := prev
		if i < n - 1:
			var d := p[i + 1] - q
			sn = Vector2(-d.y, d.x).normalized()
		var nn := sn
		if i > 0 and i < n - 1:
			nn = (prev + sn).normalized()
			nn /= maxf(0.5, nn.dot(sn))
		prev = sn
		var k := i * 2
		pts[k] = q + nn * ho
		pts[k + 1] = q + nn * hi
		cols[k] = c0
		cols[k + 1] = col
		k = (2 * n - 1 - i) * 2
		pts[k] = q + nn * hi
		pts[k + 1] = q - nn * hi
		cols[k] = col
		cols[k + 1] = col
		k = (2 * n + i) * 2
		pts[k] = q - nn * hi
		pts[k + 1] = q - nn * ho
		cols[k] = col
		cols[k + 1] = c0
	_push(pts, cols, _flat_uv(n * 6))


## Sombra de volume ao longo de uma divisa de músculo: mais forte na linha e sumindo para o lado de
## `toward` em `w` pixels (do outro lado some logo), com as pontas afinando. Passa em curva pelos
## pontos. A transparência vem da textura (V_FADE), então a cor é uma só.
func _soft(p: PackedVector2Array, col: Color, w: float, toward: Vector2) -> void:
	if _mute:
		return
	var m := p.size()
	if m < 2 or col.a <= 0.004:
		return
	var sub := 3
	var n := (m - 1) * sub + 1
	var q := PackedVector2Array()
	q.resize(n)
	for i in n:
		var seg := mini(i / sub, m - 2)
		q[i] = p[seg].cubic_interpolate(p[seg + 1], p[maxi(seg - 1, 0)], p[mini(seg + 2, m - 1)], float(i - seg * sub) / float(sub))
	var md := q[n / 2 + 1] - q[n / 2 - 1]
	var side := 1.0 if Vector2(-md.y, md.x).dot(toward - q[n / 2]) >= 0.0 else -1.0
	var back := minf(w * 0.51, FEATHER * 3.1)
	var pts := PackedVector2Array()
	pts.resize(n * 4)
	var last := n - 1
	var taper := _soft_k(n)
	for i in n:
		var dd := q[mini(i + 1, last)] - q[maxi(i - 1, 0)]
		var nn := Vector2(-dd.y, dd.x).normalized() * side
		var k: float = taper[i]
		var r := i * 2
		pts[r] = q[i] - nn * back
		pts[r + 1] = q[i]
		r = (2 * n - 1 - i) * 2
		pts[r] = q[i]
		pts[r + 1] = q[i] + nn * (w * (0.35 + 0.65 * k))
	_join(pts[0])
	_mp.append_array(pts)
	var cols := PackedColorArray()
	cols.resize(n * 4)
	cols.fill(col)
	_mc.append_array(cols)
	_mu.append_array(_soft_uv(n))


## Afinamento ao longo da sombra suave (0 nas pontas, 1 no meio), por número de pontos.
static func _soft_k(n: int) -> PackedFloat32Array:
	var got: Variant = _soft_ks.get(n)
	if got != null:
		return got
	var k := PackedFloat32Array()
	k.resize(n)
	for i in n:
		k[i] = sin(PI * float(i) / float(n - 1))
	_soft_ks[n] = k
	return k


static func _soft_uv(n: int) -> PackedVector2Array:
	var got: Variant = _soft_uvs.get(n)
	if got != null:
		return got
	var u := PackedVector2Array()
	u.resize(n * 4)
	var k := _soft_k(n)
	for i in n:
		# A transparência do meio segue o afinamento (a textura já arredonda a subida).
		var mid := Vector2(0.25 + 0.75 * k[i] if k[i] > 0.001 else 0.0, V_FADE)
		var r := i * 2
		u[r] = Vector2(0.0, V_FADE)
		u[r + 1] = mid
		r = (2 * n - 1 - i) * 2
		u[r] = mid
		u[r + 1] = Vector2(0.0, V_FADE)
	_soft_uvs[n] = u
	return u


## Direção (na tela) de onde vêm os refletores de trás: a beirada do volume virada para ela acende.
const RIM_DIR := Vector2(0.5, -0.866)
const RIM_COL := Color(1.0, 0.92, 0.82)


## Luz de recorte na tira montada, de `t0` a `t1`: uma faixa clara e suave na beirada virada para
## os refletores, sumindo para dentro do volume. Em cada osso a beirada é escolhida de novo (o braço
## dobrado acende por cima no braço e por baixo no antebraço, se for o caso).
func _rim(t0: float, t1: float, a: float, w: float) -> void:
	if _mute:
		return
	if a <= 0.01 or _tt.size() < 2:
		return
	var n := 9
	var mid_i := clampi(_tt.bsearch((t0 + t1) * 0.5), 0, _tt.size() - 1)
	var ns := _ns[mid_i]
	var face := ns.dot(RIM_DIR)
	if absf(face) < 0.12:
		return
	var side := 0.944 if face > 0.0 else -0.944
	var pts := PackedVector2Array()
	var tint := PackedColorArray()
	pts.resize(n * 4)
	tint.resize(n * 4)
	var direction := signf(face) * RIM_DIR
	var color := RIM_COL.lerp(Color(0.68, 0.78, 0.93), 0.53 + 0.34 * ns.x * side)
	var strength := a * smoothstep(0.12, 0.66, absf(face))
	var clear := Color(color, 0.0)
	var width := minf(w, 0.82 * minf(_fr[mid_i], _bk[mid_i]))
	# A faixa acompanha cada seção da pele. No cotovelo e no joelho,
	# vira junto com a normal e termina dentro da própria silhueta.
	for q in n:
		var u := float(q) / (n - 1)
		var h := lerpf(t0, t1, u)
		var edge := _at(h, side)
		var normal := _ns[mini(_tt.size() - 1, _tt.bsearch(h))]
		var alpha := strength * sin(PI * u) * smoothstep(0.046, 0.63, normal.dot(direction))
		var k := q * 2
		var b := (n * 4) - k - 2
		var shift := normal * signf(face) * width
		pts[k] = edge + shift * 0.089
		pts[k + 1] = edge - shift * 0.077
		pts[b] = pts[k + 1]
		pts[b + 1] = edge - shift * 0.91
		tint[k] = clear
		tint[k + 1] = Color(color, alpha)
		tint[b] = tint[k + 1]
		tint[b + 1] = clear
	_push(pts, tint, _flat_uv(pts.size()))


## Mancha suave (luz num músculo, sombra numa cava): cheia no centro e sumindo até a borda.
func _glow(c: Vector2, ax: Vector2, ay: Vector2, col: Color, _n: int = 10) -> void:
	if _mute:
		return
	if col.a <= 0.004:
		return
	# O contorno da mancha vem do atlas. Em qualquer escala bastam
	# quatro vértices, com os mesmos eixos da anatomia e sem nova textura.
	var a := c - ax
	var b := c + ax
	_join(a - ay)
	_mp.append(a - ay)
	_mp.append(b - ay)
	_mp.append(a + ay)
	_mp.append(b + ay)
	_mc.append(col)
	_mc.append(col)
	_mc.append(col)
	_mc.append(col)
	_mu.append_array(_spot_uv)


func _arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var a := lerpf(a0, a1, float(i) / float(n - 1))
		pts[i] = c + Vector2(cos(a), sin(a)) * r
	_pl(pts, col, w)


# --- Peças com contorno --------------------------------------------------------------------

func _cdot(c: Vector2, r: float, col: Color) -> void:
	if _ol > 0.0:
		if r >= _ol * 2.5 and col.a > 0.8:
			_dot(c, r + _ol * 1.3, OL_COL)
	else:
		_dot(c, r, col)


func _cov(c: Vector2, ax: Vector2, ay: Vector2, n: int, col: Color) -> void:
	if _ol > 0.0:
		if col.a > 0.8:
			var o := _ol * 1.3
			_ov(c, ax + ax.normalized() * o, ay + ay.normalized() * o, n, OL_COL)
	else:
		_ov(c, ax, ay, n, col)


## Quadrilátero dado em volta (p0, p1, p2, p3).
func _cquad(p: PackedVector2Array, col: Color) -> void:
	if _ol > 0.0:
		if col.a > 0.8:
			var mid := (p[0] + p[1] + p[2] + p[3]) * 0.25
			var o := _ol * 1.5
			_push_flat(PackedVector2Array([p[0] + (p[0] - mid).normalized() * o, p[3] + (p[3] - mid).normalized() * o,
				p[1] + (p[1] - mid).normalized() * o, p[2] + (p[2] - mid).normalized() * o]), OL_COL)
	else:
		_push_flat(PackedVector2Array([p[0], p[3], p[1], p[2]]), col)
