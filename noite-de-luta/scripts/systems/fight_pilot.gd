extends RefCounted
## Agenda as intenções de dois atletas quando um deles está nas mãos do jogador.
## O FightEngine resolve os contatos, transições, desgaste e arbitragem. Nunca
## guarda referências ao palco nem altera o Fighter da carreira.

const STEP := 1.0 / 30.0
const Holds := preload("res://scripts/systems/ground_holds.gd")
const BUFFER := 0.22
# Uma única resposta decidida durante o retorno da defesa ou da primeira
# mão. A brecha permite pedir a ação cedo, sem apressar o contato.
const REPLY_BUFFER := 0.42
const LINK_BUFFER := 0.32
const Rival := preload("res://scripts/systems/direct_rival.gd")
const Rhythm := preload("res://scripts/systems/rival_rhythm.gd")
const Level := preload("res://scripts/systems/fight_level.gd")
const CageWork := preload("res://scripts/systems/cage_work.gd")
const OPEN_TIME := 0.60
## Tempo de a dupla chegar à lona depois de uma queda que entrou: o mesmo que o palco leva para a mostrar
## (`mat_flow_3d.gd`, `LONGEST_DIRECT`). Com menos a queda era espremida em oito décimos.
const FALL := 2.1
## O que cada lance de antes dela acrescenta quando a queda entra na segunda tentativa: a defesa e a amarração também são mostradas.
const LINKED := 0.85
const REPLIES := ["contra", "pivot", "pull", "weave"]
## O que a cabeça fez de errado quando a luva a encontrou.
const MISTAKES := {"uppercut": "Baixou em cima do uppercut", "gancho": "Foi ao encontro do gancho", "tarde": "Saiu tarde", "parado": "Cabeça parada"}
const BRACES := ["sprawl", "pesar", "enquadrar"]
const GUARDS := ["guarda", "guarda_baixa"]
const PLAY := ["passo", "arrancada", "agarrar", "finta_queda", "provocar", "empurrar"]
## O que a base trancada consegue segurar em cada fase da luta.
const HOLDS := {"solto": ["queda", "clinch", "finta_queda"], "clinch": ["queda", "trip", "corpo", "dominar"],
	"chao": ["passar", "pegar_costas", "raspar", "levantar", "ponte", "repor", "finalizar"]}
const FEET := ["jab", "direto", "gancho", "chute_baixo", "chute_alto", "clinch", "queda", "finta"]
const EXTRA := ["jab_corpo_passo", "direto_corpo", "uppercut", "overhand", "chute_corpo", "chute_frontal", "chute_giratorio", "joelhada_voadora"]
## As duas páginas de quem só tem as mãos.
const HANDS := ["jab", "direto", "gancho", "uppercut", "jab_corpo_passo", "gancho_figado", "clinch", "finta"]
const HANDS_EXTRA := ["jab_passo", "gancho_tras", "overhand", "uppercut_frente", "direto_corpo", "gancho_costela", "empurrar", "trocar_base"]
const TIE := ["soco_curto", "uppercut_curto", "joelhada_coxa", "joelhada_puxada", "trip", "corpo", "nuca"]
## Nomes curtos para a página de escola no celular em pé.
const SCHOOL_LABELS := {
	"backfist":"Backfist", "chute_alto_frente":"Alto à frente", "chute_baixo_frente":"Baixo à frente",
	"chute_baixo_recuo":"Baixo na saída", "chute_crescente":"Crescente", "chute_curto":"Chute curto",
	"chute_frontal_rosto":"Frontal alto", "chute_frontal_tras":"Frontal atrás", "chute_gancho":"Chute gancho",
	"chute_interno":"Chute interno", "chute_lateral":"Lateral", "chute_lateral_passo":"Lateral c/passo",
	"chute_lateral_perna":"Lateral baixo", "chute_machado":"Machado", "chute_meia_lua":"Meia-lua",
	"chute_obliquo":"Oblíquo", "chute_panturrilha":"Panturrilha", "chute_pergunta":"Brasileiro",
	"chute_redondo_frente":"Circular", "chute_rodado":"Rodado", "chute_troca":"Chute de troca",
	"chute_voador":"Chute voador", "cotovelada_ascendente":"Cotovelo alto", "cotovelada_curta":"Cotovelo curto",
	"cotovelada_descendente":"Cot. de cima", "cotovelada_diagonal":"Cot. diagonal",
	"cotovelada_giratoria":"Cotovelo e giro", "cotovelada_horizontal":"Cot. horizontal",
	"cotovelada_volta":"Cot. de volta", "cruzado_corpo":"Cruzado baixo", "cruzado_saida":"Cruz. na saída",
	"direto_passo":"Direto e passo", "gancho_figado":"Gancho fígado", "gancho_longo":"Gancho longo",
	"gancho_tras":"Gancho de trás", "jab_ascendente":"Jab de baixo", "jab_passo":"Jab e passo",
	"jab_plexo":"Jab no plexo", "jab_recuo":"Jab no recuo", "joelhada_coxa":"Joelho na coxa",
	"joelhada_curva":"Joelho curvo", "joelhada_diagonal":"Joelho diagonal", "joelhada_frente":"Joelho à frente",
	"joelhada_longa":"Joelho longo", "overhand_frente":"Over de frente", "soco_curto":"Soco curto",
	"superman":"Superman", "uppercut_frente":"Upper à frente",
	# 4.38: golpes que entram na página pela marca de cada atleta (estilo próprio) e não tinham nome curto.
	"uppercut_circular":"Upper em arco", "chute_panturrilha_interno":"Pantur. dentro", "chute_baixo_resposta":"Baixo resposta",
	"chute_frontal_salto":"Frontal salto", "chute_alto_chicote":"Alto chicote", "chute_medio_saida":"Circ. na saída",
	"cotovelada_corpo":"Cot. no corpo", "uppercut_intercepta":"Upper encontro", "chute_baixo_passo":"Baixo c/passo",
	"chute_baixo_externo":"Baixo por fora", "chute_panturrilha_troca":"Pantur. troca", "chute_frontal_passo":"Frontal c/passo",
	"chute_frontal_troca":"Frontal troca", "chute_lateral_tras":"Lateral atrás", "chute_medio_troca":"Circular troca",
	"chute_medio_pivo":"Circular pivô", "chute_alto_passo":"Alto c/passo", "chute_pergunta_frente":"Brasil. frente",
	"joelhada_entrada":"Joelho entrada", "joelhada_coxa_interna":"Joelho p/dentro", "cotovelada_cruzada":"Cot. cruzada",
	"cotovelada_subida":"Cot. subindo", "cotovelada_corte":"Cot. em arco", "uppercut_costela":"Upper costela",
	"chute_baixo_dentro":"Baixo dentro", "chute_panturrilha_frente":"Pantur. frente", "chute_joelho_falso":"Frontal falso",
	"chute_alto_troca":"Alto de troca", "joelhada_coxa_frente":"Coxa de frente", "joelhada_lateral":"Joelho lateral",
	"cotovelada_interna":"Cot. por dentro", "cotovelada_recuo":"Cot. na saída", "chute_baixo_troca":"Baixo de troca",
	"chute_lateral_alto":"Lateral alto", "cotovelada_passo":"Cot. em avanço",
}

var side: int
var distance: float
var guard := ""
var feedback := ""
var feedback_time := 0.0
var threat := ""
var accumulator := 0.0
## Analógico em direção de tela, para o anel da finalização. INF deixa a barra com a máquina.
var aim := Vector2.INF
## Só as regras de jogo de luta usam estes: base trancada, voltas do analógico, segunda
## investida, passo curto ou arrancada e a mão pronta para agarrar o golpe.
var anchored := false
## Cabeça segurada fora da linha, no eixo do corpo. Zero devolve a postura.
var lean := Vector2.ZERO
var _lean_way := Vector2.ZERO
var spin := 0.0
var retry := 0.0
var _tried_again := false
var _burst := 0.0
var _burst_time := 0.2
var _burst_way := Vector2.ZERO
var _catch := 0.0
var _guard_kind := "guarda"
var _axis := Vector2.ZERO
var _velocity := Vector2.ZERO
var _guard_held := false
var _guard_edge := false
var _slip := 0.0
var brace_left := 0.0
var rebase := [0.0, 0.0]
var _shots := [0.0, 0.0]
var _frames := [0.0, 0.0]
var _holds := [0.0, 0.0]
var _school: Array[String] = []
var _decide := [0.0, 0.0]
var _cool := [0.0, 0.0]
var _counter := [0.0, 0.0]
var _combo := [0, 0]
var _link := [0.0, 0.0]
var _last := ["", ""]
var _repeated := [0.0, 0.0]
var _grip := [1.0, 1.0]
var _buffer_time := 0.0
var accepted := ""
var _signal_time := 0.0
var _shared := 0.0
var _queued := ""
var _preparing := ""
var _wind_variant := ""
var _winds := 0.0
var _goal := 1
var _read_at := 0.0
var _pivot_speed := 0.0
var _pivot_goal := 0.0
var _chase_speed := 0.0
var _rival := Rival.new()
var _rhythm := Rhythm.new()
var _paced := -1
var _grapple := preload("res://scripts/systems/direct_grapple.gd").new()
## Quem prende e quem está preso na grade (`cage_work.gd`).
var _wall := CageWork.new()
const Footwork := preload("res://scripts/systems/direct_footwork.gd")
var _step := Footwork.new()
var _queued_axis := Vector2.ZERO
const Striking := preload("res://scripts/systems/direct_striking.gd")
var _striking := Striking.new()
## A cabeça solta da luta de boxe. No MMA a esquiva continua sendo passo e pêndulo (`_step`).
const Heads := preload("res://scripts/systems/boxing_slip.gd")
var _heads := Heads.new()
var _answering := false
var _opening := ""
var _until := 0.0
## Tempo que resta do passo de entrada de um golpe pedido de fora do alcance.
var _entering := 0.0
## A última finta do jogador. Quem entra atrás dela não encontra a mão que esperava.
var _feinted_at := -9.0
## O golpe do rival que já saiu e ainda não chegou. Vazio enquanto ele só arma o gesto.
var _flight := {}
var _flights := 0
## Parte final de `_winds` em que o golpe viaja. Zero no que não é golpe em pé.
var _travel := 0.0
## Quem levantava foi devolvido à lona neste comando.
var fell := false


func _init(player: int, current_distance: int) -> void:
	side = player
	distance = float(current_distance)
	_decide[1 - side] = 1.1


## Cada um sai do seu canto. O round começa com os dois ainda fora do alcance.
func come_out(e: FightEngine) -> void:
	distance = MEETING
	_sync(e)


## O jogador troca de canto, a recuperação dos dois continua correndo.
func switch_to(player: int) -> void:
	side = player
	_grapple.clear_tie()
	_rival = Rival.new()
	_striking = Striking.new()
	_heads = Heads.new()
	_step.reset_step()
	_opening = ""
	_school.clear()
	_cancel()
	_queued = ""
	_guard_held = false
	_guard_edge = false
	guard = ""
	_slip = 0.0
	brace_left = 0.0
	_axis = Vector2.ZERO
	aim = Vector2.INF
	anchored = false
	lean = Vector2.ZERO
	_lean_way = Vector2.ZERO
	spin = 0.0
	retry = 0.0
	_burst = 0.0
	_catch = 0.0
	_velocity = Vector2.ZERO
	_pivot_speed = 0.0
	_chase_speed = 0.0
	_pivot_goal = 0.0
	release_controls()
	_read_at = 0.0
	feedback_time = 0.0


func actions(e: FightEngine, advanced: bool) -> Array[String]:
	var list: Array[String] = []
	if e._submission != null:
		if e.direct_duel != null:
			if not advanced and side == e.direct_attacker:
				list.assign(["finalizar", "soltar"])
			return list
		if not advanced:
			list.assign(["apertar", "soltar"] if side == e.direct_attacker else ["escapar", "ponte"])
		return list
	var elbows := bool(e.rules.get("elbows", true))
	if e.boxe != null:
		if e.pos == "clinch":
			list.assign(e.Boxe.INSIDE)
		else:
			list.assign(HANDS_EXTRA if advanced else HANDS)
	elif e.pos == "solto":
		list.assign(EXTRA if advanced else FEET)
	elif e.pos == "clinch":
		list.assign(TIE if advanced else ["joelhada", "cotovelada" if elbows else "soco_curto", "gancho_costela", "queda", "dominar", "soltar", "esgrima"])
	elif side == e.top:
		if advanced:
			list = _grapple.strikes(e, side)
			if e.gpos in ["lateral", "montada"]:
				list.append("pegar_costas")
			_add_holds(e, list)
		else:
			list.append("bater")
			if e.gpos != "costas":
				list.append("passar")
			if e._can_sub_from_top():
				list.append("finalizar")
			list.append_array(["dominar", "levantar", "pesar"])
			if e.gpos != "costas":
				list.append("postura")
	elif not advanced:
		list.assign(["raspar", "repor", "finalizar", "levantar"] if e.gpos in ["guarda", "meia"] else (["levantar", "repor", "ponte"] if Holds.current(e) == "tartaruga" else ["repor", "ponte"]))
		list.append("enquadrar")
		if e.gpos in ["guarda", "meia"]:
			list.append("ponte")
			if Holds.current(e) != "em_pe":
				list.append("prender")
	else:
		_add_holds(e, list)
	return list


## As mudanças de base que o corpo permite agora, na segunda página do comando.
func _add_holds(e: FightEngine, list: Array[String]) -> void:
	for name: String in Holds.options(e, side):
		if list.size() < 8:
			list.append(Holds.ORDER + name)


## A escola usa os pesos já combinados das duas artes e do dom. A assinatura
## e os movimentos das séries treinadas têm prioridade, sem sortear nem
## mudar o mapeamento dos botões quando a dupla muda de distância.
func school_actions(e: FightEngine) -> Array[String]:
	if e.pos != "solto" or e._submission != null:
		return []
	if not _school.is_empty():
		return _school.duplicate()
	var profile: Dictionary = e.prof[side]
	var weights := {}
	for kind: String in profile.strikes:
		if float(profile.strikes[kind]) > 1.0:
			weights[kind] = Styles.strike_mult(profile, kind)
	for combo: Dictionary in profile.combos:
		for part: Array in combo.parts:
			var kind := String(part[0])
			weights[kind] = float(weights.get(kind, 1.0)) + 0.56 * float(combo.w)
	# As armas da pessoa vêm primeiro, na ordem em que foram escolhidas.
	var own: Array = OwnStyle.card(e.f[side]).get("armas", [])
	for n in own.size():
		weights[own[n]] = 1000.0 - n
	weights[e.sigs[side]] = INF
	var elbows := bool(e.rules.get("elbows", true))
	for kind: String in weights:
		if kind in FEET or kind in EXTRA or not e.STRIKES.has(kind) or (not elbows and kind in e.ELBOWS) or (e.boxe != null and not e.boxe.hand(kind)):
			continue
		var slot := 0
		while slot < _school.size() and weights[_school[slot]] >= weights[kind]:
			slot += 1
		if slot < 8:
			_school.insert(slot, kind)
			if _school.size() > 8:
				_school.pop_back()
	return _school.duplicate()


func school_label(e: FightEngine, kind: String) -> String:
	if Striking.SPECIAL.has(kind):
		return I18n.t(Striking.SPECIAL[kind].label)
	var local := String(e.prof[side].names.get(kind, ""))
	if local == "meia-lua de compasso":
		return I18n.t("Compasso")
	if not local.is_empty() and local.length() <= 15:
		return I18n.t(local)
	return I18n.t(SCHOOL_LABELS.get(kind, Signature.NAMES.get(kind, kind.capitalize())))


## Depois de disputar uma chave é preciso isolar o braço ou pescoço outra vez.
## Mudar de posição ou firmar o controle cria a oportunidade mais cedo.
func grip_progress(i: int) -> float:
	return float(_grip[i])


func _recover_grip(e: FightEngine, i: int, dt: float) -> void:
	if _grip[i] >= 1.0 or e._submission != null:
		return
	var leverage := e.pin_edge if i == e.top else e._hip_space - e.pin_edge
	var rate := 0.065 + 0.00046 * e._skill(i, "encaixe") + 0.041 * leverage
	rate *= 1.0 - 0.40 * float(e._grip_load[i])
	rate *= 1.0 - 0.24 * maxf(0.0, float(_holds[i]) - 0.55)
	_grip[i] = minf(1.0, float(_grip[i]) + dt * clampf(rate, 0.04, 0.16))


func ready_in() -> float:
	return maxf(_shared, float(_cool[side]))


## Uma ação, no alcance em que pode aproveitar a brecha. A contagem
## só começa quando o jogador já recuperou a base e consegue responder.
func opening(e: FightEngine, kind: String) -> float:
	if e.pos != "solto":
		if kind == "finalizar" and _grip[side] < 1.0:
			return 0.0
		if _wall.on and _wall.boss != side and kind in ["soltar", "dominar"]:
			# Preso na grade, a saída acende quando o quadril já está livre.
			return _wall.exit(e, side, kind)
		return _grapple.opening(e, side, kind)
	var command := kind
	kind = Striking.family(command)
	if _opening.is_empty() or e.t >= _until:
		return 0.0
	if _opening == "pivot" and kind == "queda" and e.dist>0:
		return minf(1.0, (_until - e.t) / OPEN_TIME)
	if not e.POOL[e.dist].has(kind):
		return 0.0
	if _striking.short_of_target(e, side, command):
		return 0.0
	var spec: Dictionary = e.STRIKES[kind]
	match _opening:
		"pull":
			if not Footwork.straight(kind):
				return 0.0
		"pivot":
			if spec.zone != "body" and not kind.begins_with("gancho"):
				return 0.0
		"weave":
			if spec.skill != "maos" or (spec.zone != "body" and not kind.begins_with("uppercut")):
				return 0.0
		"contra":
			if spec.skill != "maos":
				return 0.0
		"alto":
			if spec.zone != "head":
				return 0.0
		"baixo":
			if spec.zone == "head":
				return 0.0
	return minf(1.0, (_until - e.t) / OPEN_TIME)


func _offer(e: FightEngine, kind: String, delay: float) -> void:
	_opening = kind
	_until = e.t + delay + OPEN_TIME
	match kind:
		"pull": _note(I18n.t("Volte com a reta"))
		"pivot": _note(I18n.t("Gancho ou queda"))
		"weave": _note(I18n.t("Corpo ou uppercut"))
		"contra": _note(I18n.t("Contra-ataque"))
		"alto": _note(I18n.t("Guarda baixou"))
		"baixo": _note(I18n.t("Guarda subiu"))
	feedback_time = delay + OPEN_TIME


## O golpe quase apagou: quem derrubou já pode bater, quem caiu leva um instante para reagir.
func floored(e: FightEngine, att: int) -> void:
	var d := 1 - att
	_cancel()
	_queued = ""
	_shared = 0.0
	_cool[att] = 0.35
	_cool[d] = 0.75
	_decide[att] = 0.30
	_decide[d] = 1.1
	reset_position(e)
	_note(I18n.t("Vá buscar a vitória") if att == side else I18n.t("Defenda-se para sobreviver"))
	feedback_time = 2.2


func came_round(i: int) -> void:
	_note(I18n.t("Você voltou para a luta") if i == side else I18n.t("O rival se recuperou"))
	feedback_time = 1.6


func _note(message: String) -> void:
	feedback = message
	feedback_time = 0.8


## Uma pausa ou troca de aparelho solta o controle, mas mantém o
## tempo de recuperação e o movimento que já saiu.
func release_controls() -> void:
	_queued = ""
	_buffer_time = 0.0
	_guard_held = false
	_guard_edge = false
	_axis = Vector2.ZERO
	_queued_axis = Vector2.ZERO
	lean = Vector2.ZERO
	accepted = ""
	_signal_time = 0.0


## Larga os botões e deixa o direcional: na contagem é só ele que vale.
func release_hands() -> void:
	_queued = ""
	_buffer_time = 0.0
	_guard_held = false
	_guard_edge = false
	guard = ""
	accepted = ""
	_signal_time = 0.0


## Só um novo aperto interrompe o golpe em espera. Manter a guarda
## enquanto se pede um contra-ataque não revoga o pedido a cada quadro.
func cover_down(e: FightEngine) -> void:
	if e.pos != "solto" or not e.STRIKES.has(Striking.family(_queued)):
		return
	_queued = ""
	_buffer_time = 0.0
	accepted = ""
	_signal_time = 0.0


func _window(e: FightEngine, action: String) -> float:
	if e == null:
		return BUFFER
	if e.pos == "chao" and _grapple.ready(e, side, "resposta") and opening(e, action) > 0.0:
		return REPLY_BUFFER
	if e.pos == "clinch" and opening(e, action) > 0.0:
		return REPLY_BUFFER
	if e.pos != "solto" or not e.STRIKES.has(Striking.family(action)):
		return BUFFER
	if _opening in REPLIES and opening(e, action) > 0.0:
		return REPLY_BUFFER
	if _striking.follow(e, side, action) > 0.0:
		return LINK_BUFFER
	return BUFFER


func input(axis: Vector2, action: String, locked: bool, e: FightEngine = null) -> void:
	_axis = axis.limit_length() if axis.is_finite() else Vector2.ZERO
	_guard_held = action in GUARDS
	if _guard_held:
		_guard_kind = action
		# Não perder a borda se a tela entregar soltar antes do passo de 30 Hz.
		_guard_edge = true
	if action.is_empty() or _guard_held:
		return
	# Um único toque no fim do gesto entra na sequência. Ações incompatíveis
	# com a nova posição são descartadas, nunca convertidas em outro golpe.
	var window := _window(e, action)
	# No ringue o tronco obedece a qualquer hora. No meio de um soco ele só vai mais devagar.
	if locked or ready_in() <= window or (action == "esquiva" and e != null and e.ducking()):
		_queued = action
		_queued_axis = _axis
		_buffer_time = window
		accepted = action
		_signal_time = 0.16
	else:
		_note(I18n.t("Recupere a base"))


func tick(e: FightEngine, dt: float) -> void:
	if e.boxe != null and e.boxe.counting():
		# Um está na lona e o outro no canto neutro. Só o equilíbrio de quem caiu responde ao comando.
		_cancel()
		release_hands()
		_heads.rest(dt)
		e.boxe.count_tick(e, _axis.x * (1.0 if side == 0 else -1.0))
		return
	_signal_time = maxf(0.0, _signal_time - dt)
	if _signal_time <= 0.0 and _queued.is_empty():
		accepted = ""
	if e.t >= _until:
		_opening = ""
	_rival.fakes = maxf(0.0, _rival.fakes - 0.066 * dt)
	for i in 2:
		_recover_grip(e, i, dt)
		rebase[i] = maxf(0.0, float(rebase[i]) - dt)
		_shots[i] = maxf(0.0, float(_shots[i]) - dt * 0.052)
		_frames[i] = maxf(0.0, float(_frames[i]) - dt * 0.064)
		_holds[i] = maxf(0.0, float(_holds[i]) - dt * 0.025)
		_cool[i] = maxf(0.0, float(_cool[i]) - dt)
		_decide[i] = maxf(0.0, float(_decide[i]) - dt)
		_counter[i] = maxf(0.0, float(_counter[i]) - dt)
		_link[i] = maxf(0.0, float(_link[i]) - dt)
		_repeated[i] = maxf(0.0, float(_repeated[i]) - dt * 0.115)
		if _link[i] <= 0.0:
			e.s[1 - i].opening = 0.0
	_shared = maxf(0.0, _shared - dt)
	_slip = maxf(0.0, _slip - dt)
	brace_left = maxf(0.0, brace_left - dt)
	feedback_time = maxf(0.0, feedback_time - dt)
	if feedback_time == 0.0:
		feedback = ""
	var covered := _guard_held or _guard_edge
	_guard_edge = false
	if e.ducking():
		_duck(e, dt)
	else:
		_sway(e, dt)
	if brace_left <= 0.0:
		guard = "esquiva" if _slip > 0.0 else (_guard_kind if covered and (e._submission != null or _cool[side] < 0.18) else "")
		if guard.is_empty() and e.ducking() and _heads.evading(side):
			guard = "esquiva"
	_striking.advance(dt, e.pos == "solto" and guard == "guarda")
	if _striking.raised > 0.0 and e.pos == "solto":
		guard = "checar"
	spin = maxf(0.0, spin - dt * 0.9)
	retry = maxf(0.0, retry - dt)
	_burst = maxf(0.0, _burst - dt)
	_catch = maxf(0.0, _catch - dt)
	if anchored:
		e._spend(side, dt * 0.0022)
	if guard in GUARDS:
		e._spend(side, dt * (0.0025 if e.pos == "solto" else 0.0035))
		# Proteger o rosto por baixo libera o quadril de quem tenta passar.
		if e.pos == "chao" and side != e.top:
			e.pin_edge = minf(1.0, e.pin_edge + dt * 0.048)
			e._hip_space = maxf(0.0, e._hip_space - dt * 0.08)
	if e.play_rules and _paced != 1 - side:
		# Antes de olhar a posição: uma queda no primeiro instante do round já encontra o rival com a conduta dele.
		_paced = 1 - side
		_rhythm.begin(e, 1 - side)
	match e.pos:
		"solto":
			if e.play_rules:
				_rhythm.advance(e, 1 - side, dt)
				if _rhythm.switches(e, 1 - side):
					_act(e, 1 - side, "trocar_base")
			_move(e, dt)
		"clinch" when e.boxe != null:
			e._balance_clinch(dt)
			e.boxe.clinch_tick(e, dt)
			if e.pos != "clinch":
				return
		"clinch":
			e._balance_clinch(dt)
			_grapple.clinch_tick(e, side, _axis.y, guard, dt)
			_wall.tick(e, side, _axis, dt)
			var owner := e.tie_owner
			if e.cage:
				# Encostar não é controlar: o tempo conta conforme o peso que está em cima.
				var held := dt * (0.5 if not _wall.on else 0.22 + 0.46 * float(_wall.press))
				e.round_stats.back()[owner].ctrl += held
				e.s[owner].total.ctrl += held
			elif owner == side and _axis.x > 0.0:
				e.space = clampf(e.space + e._edge(side, _axis.x * dt * 0.23), -1.0, 1.0)
				e.cage = not e.ring and absf(e.space) > 0.83
		"chao":
			e._balance_ground(dt)
			if e._submission == null and _cool[side] <= 0.0 and guard.is_empty():
				_shift_weight(e, dt)
	if e.direct_duel != null:
		_cancel()
		var grappler := e.direct_attacker
		if side == grappler and _queued in ["finalizar", "soltar"]:
			e._submission.response = "soltar" if _queued == "soltar" else ("trocar" if e.direct_duel.can_switch() else "")
		_queued = ""
		var let_go: bool = e._submission.response == "soltar"
		e._tick_duel(dt)
		if e._submission == null:
			if not e.finished and not let_go:
				_after_escape(e, grappler)
			reset_position(e)
			# Os dois respiram antes da próxima decisão.
			_shared = maxf(_shared, 0.55)
		return
	if e._submission != null:
		_cancel()
		if not _queued.is_empty():
			if e._submission.response.is_empty() and actions(e, false).has(_queued):
				e._submission.response = _queued
			_queued = ""
		var holder := e.direct_attacker
		var released: bool = e._submission.response == "soltar"
		e._tick_submission(dt)
		if e._submission == null:
			if not e.finished and not released:
				_after_escape(e, holder)
			reset_position(e)
		return
	var opponent := 1 - side
	# O rival escolhe uma vez, antes da janela de reação. Não vê o toque
	# que está na fila. A mudança de posição pode invalidar a intenção.
	if _preparing.is_empty() and _decide[opponent] <= 0.0 and _cool[opponent] <= 0.0 and _shared <= 0.0:
		if not _paces(e) or _rhythm.ready(e, opponent):
			_prepare(e, opponent)
	if anchored and _queued.is_empty() and _winds < 0.34 and _preparing in HOLDS.get(e.pos, []) \
			and rebase[side] <= 0.0 and ready_in() <= 0.0:
		_queued = "sprawl" if e.pos != "chao" else ("pesar" if side == e.top else "enquadrar")
	if retry > 0.0 and spin >= 0.72 and _shared <= 0.0 and e.pos == "solto" and not e.finished:
		# Girar o analógico depois da defesa insiste na perna agarrada, uma vez.
		retry = 0.0
		_tried_again = true
		_link[side] = maxf(float(_link[side]), 0.1)
		_note(I18n.t("Insistiu na queda"))
		_act(e, side, "queda")
		return
	# Até o passo do contato pode-se baixar a base. A defesa não segura
	# o relógio nem adia o ataque que já estava a caminho.
	# Resolver a decisão defensiva antes do contato do mesmo passo. A saída
	# da linha continua dependendo da trajetória que o pé conseguiu fazer.
	if _queued == "esquiva" and ready_in() <= 0.0 and e.pos == "solto":
		_queued = ""
		_act(e, side, "esquiva")
	if _queued == "checar" and ready_in() <= 0.0 and e.pos == "solto":
		_queued = ""
		if _striking.check_lock <= 0.0:
			_striking.lift()
			_striking.break_series(side)
			_opening = ""
			guard = "checar"
			_cool[side] = 0.46
			_link[side] = 0.0
			e._spend(side, 0.0058)
			_note(I18n.t("Canela erguida"))
		else:
			_note(I18n.t("Firme o apoio"))
	if _queued in BRACES and ready_in() <= 0.0:
		_brace(e, _queued)
		_queued = ""
	# Preso na troca anterior, o rival fica armado. O gesto só parte quando puder chegar.
	var armed := minf(_winds, _travel) if _flight.is_empty() and _shared > 0.0 else 0.0
	_winds = maxf(armed, _winds - dt)
	if _travel > 0.0 and _flight.is_empty() and not _preparing.is_empty() and _shared <= 0.0 and _winds <= _travel:
		_launch(e, opponent)
	if not _preparing.is_empty() and _winds <= 0.0 and _shared <= 0.0:
		var decision := _preparing
		var command := _wind_variant if not _wind_variant.is_empty() else decision
		var flown := _flight
		# Um golpe já armado antes de um erro não vira contragolpe.
		if not _answering:
			_counter[opponent] = 0.0
		_cancel()
		if _catch <= 0.0 or not _seize(e, decision):
			_act(e, opponent, command, flown)
	_foretell(e)
	if _queued.is_empty() or e.finished or _waits(e, _queued):
		return
	if ready_in() > 0.0 and not _link_ready(e):
		_buffer_time -= dt
		if _buffer_time <= 0.0:
			_queued = ""
			accepted = ""
			_note(I18n.t("Recupere a base"))
		return
	if _steps_in(e):
		return
	var command := _queued
	_queued = ""
	var special := e.pos == "solto" and command in ["esquiva", "trocar_base"]
	if e.play_rules:
		special = special or _play_allows(e, command)
	if special or actions(e, false).has(command) or actions(e, true).has(command) or school_actions(e).has(command):
		accepted = command
		_signal_time = 0.16
		_act(e, side, command)
	else:
		accepted = ""
		_note(I18n.t("Posição mudou"))


## Quantos metros faltam para o que foi pedido chegar ao outro. Zero ou menos já alcança.
func _short_by(e: FightEngine, command: String) -> float:
	var at := _step.metres(distance)
	match command:
		"queda": return at - _step.metres(SHOT_FROM + 0.15)
		"clinch": return at - _step.metres(0.6)
		"empurrar": return at - _step.metres(1.3)
	var kind := Striking.family(command)
	if not e.STRIKES.has(kind):
		return 0.0
	var short := 0.03 - _striking._margin(e, side, command, e.STRIKES[kind].zone)
	if not e.POOL[0].has(kind):
		# O que só existe na curta pede entrar até ela.
		short = maxf(short, at - _step.metres(0.55))
	return short


## De fora do alcance o golpe começa pelo pé: um passo de entrada e a mão sai assim que alcança. Quem
## recua no meio dele faz o golpe passar no vazio. De mais longe que um passo, sai curto como sempre.
func _steps_in(e: FightEngine) -> bool:
	if not e.play_rules or e.pos != "solto" or e._submission != null:
		return false
	var need := _short_by(e, _queued)
	var grabs := _queued in ["queda", "clinch", "empurrar"]
	if need <= 0.0:
		_entering = 0.0
		return false
	if _entering > 0.0:
		_entering -= STEP
		if _entering > 0.0:
			return true
		_entering = 0.0
		if not grabs:
			return false
		_queued = ""
		_note(I18n.t("Saiu do alcance"))
		return true
	var carry := _step.reserve(e, side) * e._support(side)
	if need > LUNGE * carry or anchored:
		return false
	_burst_time = 0.10 + 0.42 * need
	_burst = _burst_time
	# A passada sobe e freia dentro do próprio tempo. Dois terços do pico é a média.
	_burst_way = Vector2.RIGHT * (need + 0.05) / ((_step.metres(0.0) - _step.metres(1.0)) * _step.gait(distance) * _burst_time * carry * 2.0 / 3.0)
	_entering = _burst_time + STEP
	e._spend(side, 0.0012 + 0.010 * need)
	return true


## Em pé, com as regras da luta jogada, quem marca o tempo do rival é o ritmo dele. No agarrado vale o relógio.
func _paces(e: FightEngine) -> bool:
	return e.play_rules and e.pos == "solto"


## O tronco segue o polegar com os pés plantados. Cada direção nova é outra esquiva, com o mesmo
## tempo e o mesmo custo. Parar nela segura a cabeça fora da linha. Soltar devolve a postura.
func _sway(e: FightEngine, dt: float) -> void:
	var way := Footwork.route(lean) if e.pos == "solto" and e._submission == null else Vector2.ZERO
	if way == Vector2.ZERO:
		_lean_way = Vector2.ZERO
		_step.let_go(e)
		return
	if way == _lean_way and _slip <= STEP and (_slip > 0.0 or _step.held > 0.0) and _cool[side] < 0.18 and brace_left <= 0.0:
		_slip = maxf(_slip, 0.5 * dt)
		_step.keep(e, dt)
		e._spend(side, dt * 0.0032)
		return
	if _slip <= 0.0:
		_step.held = 0.0
	if (way != _lean_way or _slip <= 0.0) and ready_in() <= 0.0 and _queued.is_empty() and brace_left <= 0.0:
		_queued = "esquiva"
		_queued_axis = lean


## No ringue a cabeça anda com o polegar, sem golpe de esquiva nem espera. O empurrão seco sai e volta sozinho.
func _duck(e: FightEngine, dt: float) -> void:
	if _queued == "esquiva":
		_heads.dart(e, side, _queued_axis)
		_queued = ""
		_signal_time = 0.16
	_heads.lead(side, lean)
	_heads.tick(e, dt)


## A outra mão pode partir no fim do recolhimento, sem encurtar o tempo
## de contato dos dois atletas nem apagar o custo de um comando inválido.
func _link_ready(e: FightEngine) -> bool:
	if _shared > 0.0 or _cool[side] > 0.10 or _combo[side] >= (4 if e.boxe != null else 2):
		return false
	var last: String = _last[side]
	var next := Striking.family(_queued)
	if not e.STRIKES.has(last) or not e.STRIKES.has(next):
		return false
	if e.STRIKES[last].skill != "maos" or e.STRIKES[next].skill != "maos":
		return false
	if (last in PadMoves.FRONT) == (next in PadMoves.FRONT) or _striking.follow(e, side, _queued) <= 0.0:
		return false
	var timing := e._support(side) * (1.0 - float(e.s[side].effort))
	return _cool[side] <= 0.10 * clampf(timing, 0.0, 1.0)


## Com o golpe por lado do corpo, o que limita o repertório é a distância, não a página.
func _play_allows(e: FightEngine, a: String) -> bool:
	if e.boxe != null:
		return e.boxe.legal(a) if e.pos == "solto" else a in e.Boxe.INSIDE
	if e.pos == "solto":
		if a in PLAY:
			return true
		a = Striking.family(a)
		if not e.STRIKES.has(a) or (a in e.ELBOWS and not e.rules.get("elbows", true)):
			return false
		return e.POOL[0].has(a) or e.POOL[1].has(a) or e.POOL[2].has(a)
	return e.pos == "chao" and side == e.top and a == "montar" and e.gpos != "costas"


## A mão já estava a caminho quando o golpe saiu. Chute preso pode virar queda, soco vira clinch.
func _seize(e: FightEngine, kind: String) -> bool:
	var rival := 1 - side
	if e.pos != "solto" or e.finished or not e.STRIKES.has(kind):
		return false
	var spec: Dictionary = e.STRIKES[kind]
	var kick: bool = spec.skill == "chutes"
	if (kick and spec.zone == "legs") or (not kick and (spec.zone != "head" or e.dist == 0)):
		return false
	var edge := (e._at(side, "clinch") + e._at(side, "defesa") - e._at(rival, "velocidade") - e._at(rival, "movimentacao")) / 240.0
	_catch = 0.0
	if e.rng.randf() >= clampf(0.52 + edge, 0.18, 0.85) * e._support(side):
		return false
	if kick:
		e._hold_kick(side, rival)
		_note(I18n.t("Chute agarrado"))
	else:
		e._enter_clinch(side)
		e._beat("clinch", side)
		_note(I18n.t("Golpe agarrado"))
	_cool[side] = 0.55
	_cool[rival] = 1.0
	_decide[rival] = 1.2
	_shared = 0.55
	reset_position(e)
	return true


func _brace(e: FightEngine, a: String) -> void:
	var valid := "sprawl"
	if e.pos == "chao":
		valid = "pesar" if side == e.top else "enquadrar"
	if a != valid:
		_note(I18n.t("Posição mudou"))
		return
	if rebase[side] > 0.0:
		_note(I18n.t("Recupere a base"))
		return
	guard = a
	_striking.break_series(side)
	_opening = ""
	_link[side] = 0.0
	brace_left = 0.46 if a == "sprawl" else 0.55
	_cool[side] = brace_left + 0.31
	rebase[side] = 2.0 + 0.72 * float(e.s[side].effort)
	e._spend(side, 0.014 if a == "sprawl" else 0.011)
	if a == "sprawl":
		_note(I18n.t("Base baixa"))
	else:
		_frames[side] = minf(1.5, float(_frames[side]) + 0.67)
		e._grip_load[side] = minf(1.0, float(e._grip_load[side]) + 0.035)
		_note(I18n.t("Peso no quadril") if a == "pesar" else I18n.t("Antebraços em apoio"))


## O direcional trabalha a posição até um limite. Para estabilizar ou
## sair de vez é preciso disputar a transição. O esforço pesa na pegada.
func _shift_weight(e: FightEngine, dt: float) -> void:
	var above := side == e.top
	var push := maxf(0.0, _axis.x) if above else absf(_axis.y)
	if push < 0.16:
		return
	var drive := dt * push * e._support(side) * float(e.s[side].st)
	if above:
		e.pin_edge += maxf(0.0, 0.44 - e.pin_edge) * drive * 0.38
		e._hip_space = maxf(0.0, e._hip_space - drive * 0.075)
	else:
		e._hip_space += maxf(0.0, 0.56 - e._hip_space) * drive * 0.46
	e._grip_load[side] = minf(1.0, float(e._grip_load[side]) + dt * push * 0.020)
	e._spend(side, dt * push * 0.006)


## O defensor só aprende com entradas já executadas. Ligar um golpe
## à queda reduz tanto a exposição imediata quanto a pista para a próxima.
func shot_read(e: FightEngine, i: int, linked: bool) -> float:
	var habit := maxf(0.0, float(_shots[i]) - 0.45)
	var read := habit * (0.25 if linked else 1.0)
	if i == side and e.play_rules:
		# Já sabe que vem queda, mesmo escondida atrás da mão de sempre: o quadril sai junto com o golpe.
		read += 0.75 * e.mind(1 - i).dives(e)
	return read * e._savvy(1 - i) * e._support(1 - i)


func _reject_entry(e: FightEngine, i: int, linked: bool) -> bool:
	var defender := 1 - i
	var chance := 0.59 * shot_read(e, i, linked)
	if defender == side and guard == "sprawl":
		chance += 0.86 * e._support(side) + (e._skill(side, "base") - e._at(i, "clinch")) / 200.0
	if chance <= 0.0 or e.rng.randf() >= minf(0.95, chance):
		return false
	if e.pos == "solto":
		_open(e, defender, i, 0.22 if e.cage else 0.56)
		e._beat("solta", defender)
	elif defender != e.tie_owner:
		_grapple.reset()
		e._switch_clinch(defender)
	else:
		_grapple.reset()
		e.tie_edge = minf(1.0, e.tie_edge + 0.21 * e._support(defender))
		e._beat("clinch", defender)
	_counter[defender] = 1.6
	e._spend(i, 0.013)
	_note(I18n.t("Pegada defendida") if defender == side else I18n.t("O rival leu a entrada"))
	return true


## O bloqueio custa o apoio dos braços. Não cobre o golpe nem a chave.
func _stop_transition(e: FightEngine, i: int, a: String) -> bool:
	if i == side or guard not in ["pesar", "enquadrar"]:
		return false
	var above := e.top == side
	var shift := a.begins_with(Holds.ORDER) and a.trim_prefix(Holds.ORDER) in Holds.options(e, i)
	if above and not shift and a not in ["raspar", "repor", "levantar", "ponte"]:
		return false
	if not above and not shift and a not in ["passar", "pegar_costas", "dominar", "montar"]:
		return false
	var edge := e._skill(side, "controle" if above else "levantar") - e._skill(i, "levantar" if above else "controle")
	var chance := 0.74 * e._support(side) + edge / 180.0 + 0.14 * e.direct_control_edge()
	# O peso leva um instante para chegar ao apoio. Antecipar demais
	# cansa os braços antes do contato. Vale ler o quadril do adversário.
	var timed := smoothstep(0.0, 0.14, brace_left) * (1.0 - smoothstep(0.40, 0.56, brace_left))
	chance += 0.11 * timed - 0.23 * (1.0 - timed) - 0.14 * maxf(0.0, float(_frames[side]) - 0.67)
	if a in ["levantar", "raspar", "repor"]:
		chance -= 0.12 * _grapple.bonus(e, i, a)
	if e.rng.randf() >= clampf(chance, 0.12, 0.93):
		return false
	if above:
		e._spend(i, 0.008)
		e._contest_ground(i, "sobe" if a == "levantar" else "ponte", false)
	else:
		e._contest_ground(side, "trava", true)
	_note(I18n.t("Quadril preso") if above else I18n.t("Espaço para sair"))
	_grapple.give(e, side, "pressao" if above else "ponte")
	return true


## A defesa bem-sucedida muda a disputa de espaço. Quem larga a chave
## antes de ser defendido conserva o controle que já tinha.
func _after_escape(e: FightEngine, attacker: int) -> void:
	if e.pos != "chao":
		return
	var defender := 1 - attacker
	if attacker == e.top:
		e._hip_space = minf(1.0, e._hip_space + 0.34 * e._support(defender))
		e.pin_edge = maxf(-1.0, e.pin_edge - 0.18)
	else:
		e.pin_edge = minf(1.0, e.pin_edge + 0.16)
	_decide[defender] = minf(float(_decide[defender]), 0.45)


func _cancel() -> void:
	_preparing = ""
	_wind_variant = ""
	_answering = false
	threat = ""
	_flight = {}
	_travel = 0.0


## A mão saiu. O golpe já tem alvo e sorteio, e quem defende ainda muda o resultado: a guarda, a
## esquiva, a canela e a distância valem como estiverem quando a luva chegar.
func _launch(e: FightEngine, i: int) -> void:
	var command := _wind_variant if not _wind_variant.is_empty() else _preparing
	if e.play_rules and _rhythm.holds_back(e, i, command):
		# O alvo saiu antes de a mão partir. Quem enxerga recolhe e volta a medir.
		_cancel()
		_rhythm.leave(e, i, 0.2)
		_decide[i] = 0.15
		return
	var kind := Striking.family(command)
	var zone := String(e.STRIKES[kind].zone)
	if command == kind:
		zone = e._aim_at(i, kind, zone)
	if not _answering:
		# Um golpe já armado antes de um erro não vira contragolpe.
		_counter[i] = 0.0
	# O embalo da série e do contragolpe é o da saída, não o da chegada.
	for clock: Array in [_link, _counter]:
		if clock[i] > 0.0:
			clock[i] = maxf(float(clock[i]), _winds + 2.0 * STEP)
	_flights += 1
	_flight = {"id": _flights, "command": command, "kind": kind, "zone": zone, "roll": e.rng.randf(), "total": maxf(_winds, STEP),
		"index": mini(4, int(_combo[i]) + 1) if _link[i] > 0.0 else 0, "counter": _counter[i] > 0.0}
	if e.ducking():
		_flight["aim"] = _heads.mark(e, i, _flight.total)
	var data := {"k": kind, "z": zone, "hit": false, "def": "", "ctr": _flight.counter}
	_striking.variant = command if Striking.SPECIAL.has(command) else ""
	e._combo_i = int(_flight.index) if _link[i] > 0.0 else -1
	_flight["b"] = e._sketch(i, data)
	e._combo_i = -1
	_striking.variant = ""


## Refaz a previsão com a defesa e a distância deste passo. Só o desenho lê isto.
func _foretell(e: FightEngine) -> void:
	if _flight.is_empty():
		return
	_striking.variant = _flight.command if Striking.SPECIAL.has(_flight.command) else ""
	(_flight.b as Dictionary).merge(e._foresee(1 - side, _flight.kind, _flight.zone, _flight.index, _flight.counter, _flight.roll), true)
	_striking.variant = ""


## Tomou uma mão no meio do próprio golpe e não caiu dele: recolhe, arma outra vez e solta.
func _recoil() -> void:
	_flight = {}
	_winds = maxf(_winds, _travel + 0.06)


## O que a tela precisa para desenhar o golpe que vem. O tempo já desconta a fração do passo fixo.
func incoming() -> Dictionary:
	if _flight.is_empty():
		return {}
	return {"id": _flight.id, "side": 1 - side, "left": maxf(0.0, _winds - accumulator), "total": _flight.total, "b": _flight.b}


## Com o golpe do outro no ar o corpo está ocupado em recebê-lo. Só passa o que se faz antes de ele
## chegar: defender, pisar, a mão mais rápida, a entrada por baixo e o abraço por dentro do arco.
## `ahead` desconta o passo que ainda vai correr, para a dica na tela não prometer o que já não dá.
func _waits(e: FightEngine, command: String, ahead := 0.0) -> bool:
	if _flight.is_empty() or command in ["esquiva", "checar", "passo", "arrancada", "agarrar"] or command in BRACES:
		return false
	var kind := Striking.family(command)
	if e.STRIKES.has(kind):
		var left := _winds - ahead
		return not (_striking.can_stop(e, side, kind, _preparing, left, _travel) or _striking.beats_to_it(e, side, command, left))
	if command == "queda":
		return not _under(e)
	if command == "clinch":
		return not (Footwork.arc(_flight.kind) and e.dist > 0 and _winds >= 0.12)
	return true


## Trocar de nível enquanto a mão passa por cima é a entrada mais limpa que existe. Precisa de tempo
## para baixar a cabeça e não existe contra o que sobe ou já vem por baixo.
func _under(e: FightEngine) -> bool:
	return not _flight.is_empty() and e.dist > 0 and _winds >= 0.10 and _flight.zone == "head" and not Footwork.rising(_flight.kind)


## O córner já calcula o risco pelos lances vistos e pelo regulamento.
## A decisão de encurtar muda só a intenção de movimento, nunca a velocidade.
func _target_distance(e: FightEngine, i: int) -> int:
	var goal := e._wanted_distance(i)
	var body: Dictionary = e.s[i]
	if body.rock >= 0.25 or body.winded > 0.32 or body.st < 0.28 or body.legs > 0.85:
		return goal
	if e.plans[i].jogo == 2:
		return 2
	var risk := e._late_risk[i]
	if risk > 0.32:
		# Mesmo quem luta de fora precisa alcançar o rival antes do gongo.
		return maxi(goal, 2 if e.plans[i].postura == 2 else 1)
	if risk < -0.32 and e._edge(i, e.space) > -0.75 and e.plans[i].distancia < 2:
		return 0
	if shot_read(e, side, false) > 0.30 and e._edge(i, e.space) > -0.70:
		return 0
	if float(_repeated[side]) * e._savvy(i) > 0.55:
		# A leitura surge depois do golpe: fechar o espaço de quem insiste
		# no chute, sair de perto de quem só procura o gancho.
		return 2 if String(_last[side]).begins_with("chute") or e._tr(i, "cage") > 0.5 else 0
	return goal


## O rival só enxerga as últimas trocas concluídas. Ajusta a saída no
## momento da leitura, freia para inverter o apoio e não gira em uma queda.
func _read_exit(e: FightEngine, i: int) -> float:
	var s: Dictionary = e.s[i]
	var fence := smoothstep(0.48, 0.89, -e._edge(i, e.space))
	var repeat := float(_repeated[side])
	var danger := maxf(float(s.rock), minf(1.0, float(s.swell) + 0.51 * float(s.winded)))
	if maxf(fence, maxf(danger, repeat)) < 0.21:
		return 0.0
	var outside := (_pivot_goal > 0.0) if absf(_pivot_goal) > 0.01 else ((e._stance(i) == 1) == (i == 0))
	if absf(e.lane) > 0.78:
		outside = e.lane < 0.0
	var savvy := e._savvy(i)
	var drive := maxf(fence * (0.48 + 0.52 * savvy), maxf(danger * 0.82, repeat * savvy))
	return (0.39 if outside else -0.39) * drive


func _circle(e: FightEngine, i: int, dt: float) -> float:
	var support := e._support(i) * (1.0 - 0.48 * clampf(float(e.s[i].sting), 0.0, 1.0))
	var planted: bool = _cool[i] > 0.21 or (not _preparing.is_empty() and _winds < 0.26)
	var target := _pivot_goal * support * (0.09 if planted else 1.0)
	var before := _pivot_speed
	_pivot_speed = move_toward(before, target * _step.reserve(e, i), dt * (0.46 + 0.82 * support) * _step.brakes(e, i))
	var arc := (before + _pivot_speed) * 0.5 * dt
	if not is_zero_approx(arc):
		e._spend(i, absf(arc) * 0.0011)
	return arc


## De onde ainda dá para mergulhar nas pernas, na régua da distância.
const SHOT_FROM := -0.45
## Metros que um passo de entrada cobre com o atleta inteiro.
const LUNGE := 0.46
## De costas ninguém anda na mesma pressa de quem vem de frente.
const BACKWARD := 0.90
## Onde os dois se encontram depois do sinal, na régua da distância: 1,85 m.
const MEETING := -1.8
## Passo de luta: frente e trás e, para o lado, o pé que cruza mais devagar do que avança.
const WALK := 0.80
const ACROSS := 0.45
## E o quanto disso a dupla anda na tela: o pé que cruza leva mais tempo que a decisão de cortar o caminho.
const DRAWN := 0.83
var _circled := Vector2.ZERO ## Para que lado a dupla circula e há quanto tempo: o primeiro passo sai inteiro.


func _move(e: FightEngine, dt: float) -> void:
	var ai := 1 - side
	if e.t >= _read_at:
		_goal = _target_distance(e, ai)
		_pivot_goal = _read_exit(e, ai)
		if is_zero_approx(_pivot_goal):
			_pivot_goal = _rival.cut_lane(e, ai, _step.drift[side])
		if e.t < _rival.exit_until and absf(_pivot_goal) < 0.02:
			_pivot_goal = _rival.exit_arc
		if e.play_rules and absf(_pivot_goal) < 0.02:
			_pivot_goal = _rhythm.circle(e, ai)
		_read_at = e.t + clampf(0.86 - e._at(ai, "qi") * 0.005, 0.35, 0.85)
	var speed := clampf(0.82 + e._at(side, "movimentacao") * 0.009, 0.55, 1.75)
	speed *= e._support(side) * (0.6 if not guard.is_empty() or anchored else 1.0)
	if _cool[side] > 0.2:
		speed *= 0.36
	# Quem luta anda em passos de meio metro, não corre: a arrancada é o toque duplo.
	speed *= _step.reserve(e, side) * WALK
	if e.ducking():
		speed *= _heads.planted(side)
	var old := _velocity
	var asked := _axis * speed
	if e.play_rules and asked.x < 0.0:
		asked.x *= BACKWARD
	_velocity = _velocity.move_toward(asked, dt * (4.6 + speed) * _step.brakes(e, side))
	if old.dot(_axis) < -0.35:
		e._spend(side, dt * 0.004 * old.length())
	var gait := _step.gait(distance) if e.play_rules else 1.0
	var step := (old + _velocity) * 0.5
	if _slip > 0.0 and _step.path != Vector2.ZERO:
		# A esquiva tem o tamanho do próprio passo em qualquer distância. Nada de deslizar depois dela.
		step += _step.velocity(e) / gait
	if _burst > 0.0:
		var pushed := 1.0 - _burst / _burst_time
		step += _burst_way * (_step.reserve(e, side) * e._support(side) * 4.0 * pushed * (1.0 - pushed))
	var goal := _rhythm.place(e, ai, float(_goal)) if e.play_rules else float(_goal)
	if e.t < _rival.exit_until and _preparing.is_empty():
		goal = clampf(goal + _rival.distance_change, _far(e), 2.0)
	var drive := _rhythm.lunge(e, ai) if e.play_rules and goal > distance else 1.0
	var chase := clampf((goal - distance) * 1.15 * drive, -0.88, 0.88 * minf(drive, 1.42))
	if e.play_rules and chase < 0.0:
		chase *= _rhythm.yields(e, ai, _velocity.x)
	chase *= clampf(0.65 + e._at(ai, "movimentacao") * 0.005, 0.56, 1.17) * e._support(ai)
	if _cool[ai] > 0.2 or not _flight.is_empty():
		chase *= 0.55
	if e.ducking():
		chase *= _heads.planted(ai)
	var old_chase := _chase_speed
	_chase_speed = move_toward(old_chase, chase * _step.reserve(e, ai), dt * 5.5 * _step.brakes(e, ai))
	if chase * old_chase < -0.2:
		e._spend(ai, dt * 0.004 * absf(old_chase))
	chase = (old_chase + _chase_speed) * 0.5
	if e.play_rules:
		chase = clampf(chase, -Footwork.top(gait) * BACKWARD, Footwork.top(gait))
	# A grade bloqueia o recuo desse lado. Sair no ângulo volta a abrir espaço.
	var signed_space := e._edge(side, e.space)
	step.x = maxf(step.x, -_step.brink(e, side, distance, gait))
	chase = maxf(chase, -_step.brink(e, ai, distance, gait))
	var before := distance
	distance = clampf(distance + (step.x + chase) * gait * dt, _far(e), 2.0)
	_step.walk(e, side, step.x * gait * dt, chase * gait * dt, distance - before)
	_sync(e)
	e.mover = side if step.x >= chase else ai
	e.movement = "circular" if maxf(absf(step.x), absf(chase)) < 0.16 else ("recuar" if minf(step.x, chase) < -0.4 else "cortar")
	if e.ring and e.boxe == null:
		# As cordas devolvem a dupla para dentro sem o salto ao centro
		# que a simulação rápida faz entre duas trocas.
		e.space = move_toward(e.space, 0.0, dt * 0.94 * smoothstep(0.68, 0.90, absf(e.space)))
	var arc := _circle(e, ai, dt)
	var across := Vector2.ZERO
	var pressure := Vector2.ZERO
	# De lado o pé cruza e não ganha a mesma pressa de quem anda para a frente.
	var loose := 1.0 + 0.10 * (gait - 1.0)
	across[side] = e._edge(side, step.y) * ACROSS * loose
	across[ai] = arc / dt * loose
	pressure[side] = step.x
	pressure[ai] = chase
	_step.intercept(across, pressure)
	var way := signf(across[side])
	_circled = Vector2(way, _circled.y + dt) if way == _circled.x else Vector2(way, 0.0)
	if _slip <= 0.0:
		across[side] *= lerpf(1.0, DRAWN, smoothstep(0.10, 0.55, _circled.y))
	# O desenho anda no passo de gente; a vantagem de ângulo e a saída da grade seguem o comando do jogador.
	var route := e._edge(side, step.y) * 0.80 / WALK * dt
	e.lane = clampf(e.lane + route + arc, -1.0, 1.0)
	var crossed := absf(route) * (1.0 - 0.85 * _step.cut[ai])
	var turned := absf(arc) * (1.0 - 0.85 * _step.cut[side])
	# Só perto da tela: o piso já conta o resto, e no meio do octógono um passo ao lado arrastava a dupla.
	var pinned := smoothstep(0.46, 0.84, absf(signed_space)) if e.play_rules else 1.0
	var leaving := -1
	if crossed > 0.0 and signed_space < -0.32:
		var slip_by := smoothstep(0.03, 0.54, chase)
		e.space = move_toward(e.space, 0.0, crossed * (0.50 + slip_by) * pinned)
		leaving = side
	elif turned > 0.0 and signed_space > 0.32:
		var slip_by := smoothstep(0.03, 0.54, step.x)
		e.space = move_toward(e.space, 0.0, turned * (0.54 + slip_by - 0.18 * e._tr(side, "cage")) * pinned)
		leaving = ai
	# Movimento transversal no último apoio alonga o caminho da ponta da luva.
	var locked := ai if e.STRIKES.has(_preparing) and _winds <= maxf(_travel, _striking.commit_time(_preparing, e.play_rules)) else -1
	_step.advance_floor(e, dt, across, _step.metres(distance), locked)
	var fenced := e.cage
	e.cage = not e.ring and absf(e.space) > 0.83
	if fenced and not e.cage and leaving >= 0:
		e._count_exchange(leaving, "escapes")
	e.angle_edge = clampf(move_toward(e.angle_edge, 0.0, dt * 0.54) + e._edge(side, 1.06 * (crossed - turned)), -1.0, 1.0)
	if maxf(step.x, chase) > 0.2 and e.movement != "circular":
		e.round_stats.back()[e.mover].pressure += dt
		e.s[e.mover].total.pressure += dt
	e._spend(side, dt * 0.00085 * step.length())
	e._spend(ai, dt * 0.00085 * absf(chase))


## A luta jogada tem a zona de fora. Sem as regras dela a régua termina no fim do alcance.
func _far(e: FightEngine) -> float:
	return Footwork.FAR if e.play_rules else 0.0


func _sync(e: FightEngine) -> void:
	e.dist = clampi(roundi(distance), 0, 2)


## O impacto ou as mãos no peito afastam `d`. Quem bateu fica onde está.
func _open(e: FightEngine, i: int, d: int, amount: float) -> void:
	var before := distance
	distance = maxf(_far(e), distance - amount)
	if e.play_rules:
		var gone := distance - before
		_step.walk(e, i, 0.0, gone, gone)
	_sync(e)


func _prepare(e: FightEngine, i: int) -> void:
	var a := _choose(e, i)
	if _paces(e) and a in ["queda", "clinch"] and not _rhythm.may_grab(e, i, a):
		# Acabou de ser parado: mostra a entrada para abrir o rosto, ou volta às mãos.
		a = "finta_queda" if a == "queda" and e.rng.randf() < 0.45 else ""
	if e.boxe != null:
		a = e.boxe.clean(e, i, a)
	elif e.spar != null:
		a = e.spar.steer(e, i, a)
	if a.is_empty():
		# Olhou e não gostou. Volta a medir.
		_decide[i] = 0.12 if e.boxe == null or e.pos == "solto" else e.rng.randf_range(0.4, 0.9)
		return
	# Mesmo gesto e duração da entrada verdadeira. O rival já decidiu
	# fintar antes que o jogador possa responder com o sprawl.
	if a == "finta" and e.dist > 0 and e.plans[i].jogo == 2 and e._tr(i, "chain") > 0.45:
		a = "finta_queda"
	_preparing = a
	_answering = _counter[i] > 0.0 and e.STRIKES.has(a)
	_winds = 0.48
	if e.pos == "chao":
		match a:
			"finalizar": threat = I18n.t("Ameaça de chave")
			"postura": threat = I18n.t("Ergue o tronco")
			"prender": threat = I18n.t("Puxa a nuca")
			"passar", "pegar_costas": threat = I18n.t("Avança o joelho")
			"levantar": threat = I18n.t("Sobe pela grade") if _grapple.wall(e) else I18n.t("Apoia a mão")
			"raspar", "ponte": threat = I18n.t("Gira o quadril")
			"muda_alta", "muda_joelho", "muda_ganchos": threat = I18n.t("Avança o joelho")
			"muda_norte_sul", "muda_tartaruga", "muda_borboleta": threat = I18n.t("Gira o quadril")
			_: threat = I18n.t("Braço armado") if a in _grapple.STRIKES else I18n.t("Ajuste de quadril")
		_winds = 0.68 + 0.12 * float(e.s[i].effort)
		if a in ["passar", "repor", "levantar", "raspar"]:
			_winds -= 0.10 * _grapple.bonus(e, i, a)
	elif e.pos == "clinch" and a in ["esgrima", "trip", "corpo", "nuca", "dominar", "soltar"]:
		match a:
			"esgrima": threat = I18n.t("Busca o braço")
			"nuca": threat = I18n.t("Busca a nuca")
			"trip": threat = I18n.t("Procura o calço")
			"corpo": threat = I18n.t("Fecha a cintura")
			"soltar": threat = I18n.t("Abre espaço")
			_: threat = I18n.t("Gira o quadril") if e.tie_owner != i else I18n.t("Aperta a pegada")
		_winds = 0.59
	elif e.pos == "clinch" and a.begins_with("joelhada"):
		threat = I18n.t("Joelho na coxa") if e.STRIKES[a].zone == "legs" else I18n.t("Ergue o joelho")
		_winds = 0.48
	elif a in ["queda", "finta_queda", "clinch", "dominar", "soltar"]:
		threat = I18n.t("Desceu a base") if a in ["queda", "finta_queda"] else I18n.t("Busca a pegada")
		_winds = 0.57
	elif a == "empurrar":
		threat = I18n.t("Mãos no peito")
		_winds = 0.40
	elif a == "finta":
		threat = I18n.t("Mão alta")
	elif e.STRIKES[a].skill == "chutes":
		threat = I18n.t("Arma embaixo" if e.STRIKES[a].zone == "legs" else "Prepara o chute")
		if e.play_rules:
			_winds = .46 * _striking.kick_cycle(a) + .08
	elif e.STRIKES[a].skill == "clinch":
		threat = I18n.t("Levanta o joelho") if a.begins_with("joelhada") else I18n.t("Golpe curto")
	else:
		threat = I18n.t("Mão alta") if e.STRIKES[a].zone == "head" else I18n.t("Mira o corpo")
		_winds = 0.36
		if e.pos == "solto" and e.STRIKES[a].zone == "head":
			if Footwork.arc(a):
				threat = I18n.t("Arma a mão por cima") if a.begins_with("overhand") else I18n.t("Abre o gancho")
				_winds = 0.44
			elif a.begins_with("uppercut"):
				threat = I18n.t("Prepara o uppercut")
	_winds *= clampf(1.16 - e._at(i, "velocidade") * 0.0023, 0.88, 1.19) * float(Level.TELL[e.level])
	if e.pos == "chao" and i == e.top and float(e.s[side].fade) > 0.0:
		_winds *= 0.62
	if e.pos == "solto" and (e.STRIKES.has(a) or a == "finta"):
		var tempo := 0.91 if _answering else (0.95 if _link[i] > 0.0 else 1.09)
		_winds = maxf(0.32 * minf(1.0, float(Level.TELL[e.level])), _winds * (tempo + 0.35 * float(e.s[i].effort)))
		if e.play_rules and _rhythm.step > 0 and e.STRIKES.has(a):
			_winds = _rhythm.tell(e, i, a)
		_wind_variant = _rival.variation(e, i, a)
		if not _wind_variant.is_empty():
			_preparing = Striking.family(_wind_variant)
			_winds *= float(Striking.SPECIAL[_wind_variant].tempo)
			match _wind_variant:
				"jab_chicote": threat = I18n.t("Solta a mão da frente")
				"soco_bolo": threat = I18n.t("Gira o punho por baixo")
				"chute_travao": threat = I18n.t("Mostra a sola")
				"chute_brasileiro": threat = I18n.t("Dobra o joelho por fora")
		if e.play_rules and e.STRIKES.has(_preparing):
			# O aviso termina quando o gesto parte. Daí em diante a mão viaja e a defesa ainda vale.
			_travel = Striking.voyage(e, i, _wind_variant if not _wind_variant.is_empty() else _preparing)
			if e.ducking():
				# O gesto inteiro dura o mesmo: a mão parte antes, com menos aviso no ombro, e viaja mais. Quem acabou de
				# escapar já está carregado, e a própria saída foi o aviso.
				_winds -= _travel * (1.0 - 1.0 / Striking.RING)
				if _answering:
					_winds *= 1.0 - 0.45 * _heads.loaded(i)
				_winds = maxf(_winds, 0.06)
			_winds += _travel


func _choose(e: FightEngine, i: int) -> String:
	if e.boxe != null and e.pos == "clinch":
		return e.boxe.tied(e, i)
	var p: Dictionary = e.plans[i]
	var roll := e.rng.randf()
	if e.play_rules and e.pos != "solto" and float(e.s[side].fade) <= 0.0 and e.round_s - e.t > 2.0:
		var known := e.mind(i).grapple(e, i, e.rng.randf())
		if not known.is_empty():
			return known
	if e.pos == "chao":
		# Preparar a entrada e apertar pela primeira vez leva cerca de 1,5 s.
		var time_left := e.round_s - e.t
		var frames := maxf(0.0, float(_frames[side]) - 0.60) * e._savvy(i)
		var holds := maxf(0.0, float(_holds[side]) - 0.55) * e._savvy(i)
		if i == e.top:
			if time_left < 1.55 or float(e.s[side].fade) > 0.0:
				# Quem derrubou e viu o outro quase apagado não para para pensar.
				return "bater"
			var risk := e._late_risk[i]
			var lead := maxf(0.0, -risk)
			var chase := maxf(0.0, risk)
			# Mesmo o striker preserva a montada se o tempo joga a seu favor.
			if p.por_cima == 3 and (lead < 0.32 or e.gpos in ["guarda", "meia"]):
				return "levantar"
			var top_action := _grapple.choice(e, i, roll, _grip[i])
			if top_action != "":
				return top_action
			var shift := Holds.wish(e, i) if roll < 0.24 else ""
			if shift != "":
				return Holds.ORDER + shift
			# Apoiar os dois braços contra a passagem descobre a cabeça.
			if frames > 0.0 and roll < frames * 0.85:
				return "bater"
			if e.gpos == "guarda" and roll < holds * 0.86:
				return "passar"
			var hunt := (0.36 if p.por_cima == 1 else 0.09) * e._sub_bias(i) * (_rhythm.habit("fin") if e.play_rules else 1.0)
			if _grip[i] >= 1.0 and e._can_sub_from_top() and roll < hunt * (1.0 - 0.55 * lead):
				return "finalizar"
			# Quem precisa de um desfecho troca a amarração por golpes.
			var secure := 0.48 if p.por_cima == 2 else 0.0
			if e.play_rules:
				secure = clampf(secure * _rhythm.habit("controle"), 0.0, 0.72)
			secure = secure * (1.0 - chase) + lead * 0.54
			if e.pin_edge < 0.20 and not e.ground_warned and roll < secure:
				return "dominar"
			if chase > 0.32 and (time_left < 8.0 or p.por_cima == 2):
				return "bater"
			var advances := 0.72 if p.por_cima == 1 else 0.25
			if e.play_rules:
				# Quem bate muito de cima fica e bate. Quem quase não bate vai atrás de posição.
				advances = clampf(advances / _rhythm.habit("chao", 0.5), 0.10, 0.88)
			return "passar" if e.gpos != "costas" and roll < advances else "bater"
		var bottom_action := _grapple.choice(e, i, roll, _grip[i])
		if bottom_action != "":
			return bottom_action
		var turn := Holds.wish(e, i) if roll > 0.80 else ""
		if turn != "":
			return Holds.ORDER + turn
		if Holds.current(e) == "tartaruga":
			return "levantar"
		if e.gpos in ["lateral", "costas", "montada"]:
			return "ponte" if e._hip_space < 0.18 and roll < 0.34 else "repor"
		if time_left >= 1.55 and _grip[i] >= 1.0 and roll < frames * 0.54 * e._sub_bias(i):
			return "finalizar"
		if roll < holds * 0.84:
			return "levantar"
		if _grip[i] >= 1.0 and time_left >= 1.55 and p.por_baixo == 2 and roll < 0.33 * e._sub_bias(i) * (_rhythm.habit("fin") if e.play_rules else 1.0):
			return "finalizar"
		if e.play_rules:
			return _rhythm.beneath(e, i, _grapple.wall(e))
		return "levantar" if p.por_baixo == 0 or roll > 0.79 else "raspar"
	var wrestle := float(e.TD_INTENT[p.jogo]) * e._shot_window(i, _link[i] > 0.0) * e._shot_bias(i)
	wrestle *= 1.0 - 0.80 * shot_read(e, i, _link[i] > 0.0)
	if e.pos == "clinch":
		if _wall.on and (e.t >= _grapple.until or _grapple.setup in ["esgrima", "testa"]):
			var on_fence := _wall.choice(e, i, roll)
			if on_fence != "":
				return on_fence
		var tie_action := _grapple.choice(e, i, roll, _grip[i])
		if tie_action != "":
			return tie_action
		if _wall.on:
			return e._clinch_pick(i, e.tie_owner, e._grip(e.tie_owner))
		if i != e.tie_owner and roll < 0.34:
			return "dominar"
		if p.jogo < 2 and p.distancia < 2 and roll < 0.42:
			return "soltar"
		if e.rng.randf() < wrestle * 1.68 + 0.12 * e._tr(i, "throws"):
			return "queda"
		return e._clinch_pick(i, e.tie_owner, e._grip(e.tie_owner))
	# Sofreu uma mão forte: com as costas na grade, encosta para
	# interromper a série. Com espaço, volta a medir antes de se expor.
	var state: Dictionary = e.s[i]
	if e.play_rules and not _rhythm.nerve.is_empty():
		return _rhythm.survive(e, i)
	var danger := maxf(float(state.rock), float(state.shock) * 0.66)
	if danger > 0.21:
		var shelter := smoothstep(0.21, 0.74, danger) * (0.42 + 0.46 * e._savvy(i))
		if roll < shelter:
			_rhythm.drop()
			if e.dist == 2 or (e.dist == 1 and e._edge(i, e.space) < -0.59):
				return "clinch"
			return "jab" if float(state.st) > 0.26 else "finta"
	if e.play_rules and _rhythm.step > 0:
		# No meio da série ele já decidiu. Só o alvo e a altura ainda mudam.
		var rest := _rhythm.next(e, i)
		if rest.is_empty():
			_rhythm.leave(e, i, 0.1)
		return rest
	if _counter[i] > 0.0:
		_rhythm.weigh(e.t + float(_counter[i]))
		if e.ducking():
			var back := _heads.reply(e, i, e.rng.randf())
			if not back.is_empty():
				return _rhythm.reply(e, i, back)
		var answer := _rival.answer(e, i, _repeated[side], roll)
		if not answer.is_empty():
			return _rhythm.reply(e, i, answer) if e.play_rules else answer
	var trap := _rival.punish(e, i, roll, _step.drift[side])
	if not trap.is_empty():
		return _rhythm.reply(e, i, trap) if e.play_rules else trap
	var chase := _heads.hunt(e, i, roll) if e.ducking() else _step.pursuit(e, i, roll)
	if not chase.is_empty():
		return _rhythm.reply(e, i, chase) if e.play_rules else chase
	if e.play_rules:
		var met := _rhythm.meets(e, i)
		if not met.is_empty():
			return _rhythm.reply(e, i, met)
		var away := _rhythm.crowded(e, i, e.rng.randf())
		if not away.is_empty():
			return away
		if not _rhythm.paid():
			return ""
	if _rival.drew_sprawl and _link[i] > 0.0 and roll < 0.50 + 0.30 * e._savvy(i):
		return ["jab", "direto", "uppercut"][e.dist]
	if e.dist > 0 and not e.play_rules:
		if roll < wrestle * float(e.TD_DIST[e.dist]) or (float(e.s[i].rock) > 0.46 and roll < 0.23):
			return "queda"
		if e.dist == 2 and e.rng.randf() < 0.12 + 0.18 * maxf(e._tr(i, "plum"), e._tr(i, "cage")):
			return "clinch"
	if e.play_rules:
		var feint := _rival.setup_attack(e, i, e.rng.randf())
		if not feint.is_empty():
			return feint if feint == "finta" else _rhythm.reply(e, i, feint)
		return _rhythm.next(e, i)
	# Uma continuação da escola só serve se o contato anterior a preparou
	# e a outra pessoa ainda está no alcance no momento da decisão.
	var next := _striking.answer(e, i, roll)
	if not next.is_empty():
		return next
	var setup := _rival.setup_attack(e, i, e.rng.randf())
	if not setup.is_empty():
		return setup
	e._combo_i = int(_combo[i]) + 1 if _link[i] > 0.0 else -1
	e._last_strike = _last[i]
	var strike := e._pick_strike(i, e.dist, _counter[i] > 0.0)
	e._combo_i = -1
	e._last_strike = ""
	return strike


func _act(e: FightEngine, i: int, command: String, flown := {}) -> void:
	var a := Striking.family(command)
	var opponent := 1 - i
	var old_pos := e.pos
	var old_top := e.top
	var old_hold := e.gpos
	var close_only := e.POOL[2].has(a) and not e.POOL[1].has(a) and not e.POOL[0].has(a)
	# O golpe que já viajava passa no vazio se o alvo abriu distância. O que nem saiu não sai.
	# A entrada nas pernas atravessa um passo de zona de fora, com menos chance do que de perto.
	var dives := a == "queda" and e.play_rules and distance > SHOT_FROM
	if e.pos == "solto" and e.dist == 0 and flown.is_empty() and not dives and (close_only or a in ["queda", "clinch", "gancho", "uppercut"]):
		if i == side:
			_note(I18n.t("Encurte a distância"))
		else:
			_cool[i] = 0.42
		return
	if a == "finalizar" and _grip[i] < 1.0:
		if i == side:
			_note(I18n.t("Recupere a pegada"))
		return
	var from_angle := i == side and _opening=="pivot" and a=="queda" and opening(e,a)>0.0
	if i == side:
		guard = ""
		feedback = ""
		feedback_time = 0.0
		if not e.STRIKES.has(a):
			_opening = ""
	elif e.pos == "solto":
		_rival.just_feinted = a in ["finta", "finta_queda"]
		_rival.drew_sprawl = a == "finta_queda" and guard == "sprawl"
	var standing_shot := old_pos == "solto" and e.STRIKES.has(a)
	var leg_action: bool = e.play_rules and standing_shot and e.STRIKES[a].skill == "chutes"
	var chained := standing_shot and _striking.follow(e, i, command) > 0.0
	var landed := false
	if not standing_shot:
		_striking.break_series(i)
	var duration := 1.25
	var lock := 0.92
	var told := e.beats.size()
	fell = false
	var linked: bool = _link[i] > 0.0 or from_angle
	if i == side and e.play_rules:
		if e.pos != "solto":
			e.mind(opponent).saw_hold("clinch" if e.pos == "clinch" else ("cima" if i == e.top else "baixo"), a)
		elif a in ["queda", "clinch"]:
			e.mind(opponent).saw(e, opponent, a, false)
	_link[i] = 0.0
	if e.pos == "chao":
		_mat(e, i, a)
		if a == "finalizar":
			_holds[i] = minf(1.5, float(_holds[i]) + 0.77)
			_grip[i] = 0.0
			if e._submission == null and e.top == old_top and e.gpos == old_hold:
				_after_escape(e, i)
		elif e.pos == "chao":
			if e.gpos != old_hold or e.top != old_top:
				_grip[i] = minf(1.0, float(_grip[i]) + 0.45)
				_holds[i] *= 0.36
			elif a in ["dominar", "repor"]:
				_grip[i] = minf(1.0, float(_grip[i]) + 0.12 * e._support(i))
		if a in ["bater", "soco", "martelo", "cotovelada", "joelhada"]:
			duration = 0.62
			lock = 0.34
		elif a in ["postura", "prender", "ponte", "dominar"]:
			duration = 0.79
			lock = 0.35
			if i == side and a in ["prender", "postura"] and _preparing.is_empty():
				_decide[opponent] = minf(_decide[opponent], 0.43)
		elif a == "finalizar":
			duration = 2.45
			lock = 1.85
	elif a == "trocar_base":
		var plan: Dictionary = e.plans[i].duplicate()
		plan.base = 2 - e._stance(i)
		e.set_plan(i, plan)
		e._spend(i, 0.0017)
		duration = 0.40
		lock = 0.0
	elif a == "esquiva":
		_slip = Footwork.STEP_TIME
		guard = "esquiva"
		_lean_way = Footwork.route(_queued_axis)
		var route := _step.begin(e,_queued_axis)
		if not route.is_empty():
			_note(I18n.t(route))
		e._spend(i, 0.0045)
		e._unstable[i] = minf(1.0, float(e._unstable[i]) + 0.10)
		duration = 0.45
		lock = 0.0
	elif a in ["passo", "arrancada"]:
		var dash := a == "arrancada"
		_burst_time = 0.36 if dash else 0.22
		_burst = _burst_time
		_burst_way = Vector2.RIGHT * 2.7 if dash else _queued_axis.normalized() * 1.9
		e._spend(i, 0.0072 if dash else 0.0021)
		duration = 0.16 if dash else 0.10
		lock = 0.0
	elif a == "empurrar":
		_shove(e, i)
		duration = 0.58
		lock = 0.30
	elif a == "agarrar":
		_catch = 0.42
		e._spend(i, 0.004)
		duration = 0.52
		lock = 0.0
	elif a == "provocar":
		# Chamar o rival mexe com ele. Quem é frio espera, quem é valente vem.
		_note(I18n.t("Chamou para a briga"))
		if _preparing.is_empty():
			var pride := float(e.pers[opponent].get("boldness", 0.5))
			_decide[opponent] = lerpf(1.3, 0.35, pride)
		duration = 1.05
		lock = 0.0
	elif a in ["finta", "finta_queda"]:
		# Na curta, ameaçar por baixo abre o rosto para os golpes de mão.
		var level := a == "finta_queda" or (i == side and (e.dist == 2 or _queued_axis.x >= 0.55))
		e._feint(i, level, a == "finta")
		if i == side and e.ducking() and float(e.s[opponent].opening) > 0.0:
			_heads.sell(e, opponent)
		if i == side:
			_feinted_at = e.t
			_rival.fakes = minf(1.0, _rival.fakes + 0.56)
			if float(e.s[opponent].opening) <= 0.0:
				_note(I18n.t("Finta lida"))
				if _preparing.is_empty():
					_counter[opponent] = 1.0
					_decide[opponent] = minf(_decide[opponent], 0.56 - 0.30 * e._savvy(opponent))
		else:
			_rival.observe(guard, e.t)
			if e.play_rules:
				e.mind(i).watched(e, i, a, guard, false)
		_link[i] = 1.2
		_last[i] = ""
		_combo[i] = 0
		duration = 0.4
		lock = 0.26
	elif a in ["queda", "trip", "corpo"]:
		if e.pos == "clinch" and (_grapple.ready(e, i, "esgrima") or (a == "trip" and _grapple.ready(e, i, "perna"))):
			linked = true
		e._takedown(i, e.pos == "clinch", 0, linked, "" if a == "queda" else a)
		if e.pos == "clinch":
			_wall.stuffed(i)
		if old_pos == "clinch":
			_grapple.reset()
		if opponent == side and guard == "sprawl":
			_note(I18n.t("Queda defendida") if e.pos != "chao" else I18n.t("A base cedeu"))
		duration = 1.62
		if e.play_rules and i == side and old_pos == "solto":
			retry = 0.0 if e.pos != "solto" or _tried_again else 1.25
			_tried_again = false
			spin = 0.0
		if e.pos != "chao":
			# Depois de uma defesa, recompor a postura custa tempo e abre
			# uma janela de resposta para quem ficou em pé.
			duration += (0.80 + 1.6 * float(e._stuffed[i])) * (0.60 if linked else 1.0)
			e._spend(i, 0.01 * float(e._stuffed[i]))
			_counter[opponent] = 2.1
			_decide[opponent] = minf(float(_decide[opponent]), 0.64)
	elif e.boxe != null and a in ["clinch", "soltar"]:
		var done := e.boxe.grab(e, i) if a == "clinch" else e.boxe.slip_out(e, i)
		if i == side:
			_note(I18n.t("Amarrou" if a == "clinch" else "Abriu espaço") if done else I18n.t("Ele não deixou"))
		duration = 0.62 if done else 1.05
		lock = 0.45 if done else 0.30
	elif a in ["clinch", "dominar"] and _reject_entry(e, i, linked):
		duration = 1.40
		lock = 0.35
	elif a == "clinch":
		e._enter_clinch(i)
		# Quem amarra de costas para a grade ainda precisa disputar a
		# inversão. O lance e a contagem de controle registram o mesmo dono.
		if e.cage and e._edge(i, e.space) < 0.0:
			e.tie_owner = opponent
		e._beat("clinch", i)
		e._spend(i, 0.005)
		if e.narrate:
			e._log(i, "info", e._say(["{a} amarra no clinch."], i))
		duration = 0.89
		lock = 0.64
	elif a in ["esgrima", "nuca"]:
		var won := _grapple.pummel(e, i) if a == "esgrima" else _grapple.collar(e, i)
		if a == "esgrima":
			_wall.pummeled(i, won)
		if i == side:
			if a == "nuca":
				_note(I18n.t("Puxou a nuca") if won else I18n.t("Nuca protegida"))
			else:
				_note(I18n.t("Braço por dentro") if won else I18n.t("Braço bloqueado"))
			if _preparing.is_empty():
				_decide[opponent] = minf(_decide[opponent], 0.44)
		elif won:
			_note(I18n.t("Rival na sua nuca") if a == "nuca" else I18n.t("Rival por dentro"))
		duration = 0.74 if a == "esgrima" else 0.81
		lock = 0.33
	elif a in ["dominar", "soltar"]:
		if not _wall.act(e, side, i, a):
			_tie(e, i, a)
		duration = 1.06
		lock = 0.66
	else:
		var kick: bool = e.STRIKES[a].skill == "chutes" or a == "joelhada_voadora"
		duration = 0.87 if kick else (0.44 if a.begins_with("jab") else 0.58)
		lock = 0.39 if kick else 0.27
		if leg_action:
			duration = _striking.kick_cycle(a)
			lock = .18 + .24 * duration
		if Striking.SPECIAL.has(command):
			duration = Striking.SPECIAL[command].duration
			lock = Striking.SPECIAL[command].lock
		if not flown.is_empty():
			# O relógio da troca já corre desde que o gesto saiu.
			duration = maxf(duration - float(flown.total), 0.24)
			lock = maxf(lock - float(flown.total), 0.10)
		var counter: bool = _counter[i] > 0.0
		_counter[i] = 0.0
		_combo[i] = mini(4, int(_combo[i]) + 1) if linked else 0
		e._combo_i = int(_combo[i]) if linked else -1
		if not linked and not e.weapons.is_empty():
			e.weapons[i].start()
		var hit: bool
		var met := {}
		if e.pos == "clinch":
			hit = e._clinch_hit(i, a, int(_combo[i]))
			if e.boxe == null:
				_grapple.after_short(e, i, a, hit)
				_wall.struck(i, a, hit)
			if a == "soco_curto":
				duration = 0.46
			elif a == "joelhada_puxada":
				duration = 0.80
			elif a.begins_with("joelhada"):
				duration = 0.67
		else:
			var zone := String(e.STRIKES[a].zone) if i == side or command != a else ""
			if not flown.is_empty():
				zone = flown.zone
				e._cast = flown
			if i != side:
				_rival.observe(guard, e.t)
			# A reprise recebe o mesmo gesto e o mesmo instante da resposta.
			var interrupt := i == side and _opening in ["pull","pivot","weave"] and opening(e,command)>0.0
			var stop := not interrupt and _striking.can_stop(e, i, a, _preparing, _winds, _travel)
			# Chegou antes do golpe que já vinha: pega o outro aberto, no meio do gesto.
			stop = stop or (not interrupt and i == side and not _flight.is_empty())
			var level_change := chained and _striking.changing_level(e, i, a)
			var read := i == side and _striking.anticipated(e, i, a)
			if interrupt:
				e._reply_from = "lean" if _opening=="pull" else ("roll" if _opening=="weave" else "slip")
				e._count_exchange(i,"intercepts")
			elif stop:
				e._reply_from = "jab"
			hit = _striking.strike(e, i, int(_combo[i]), counter or interrupt or stop, a, zone, command)
			e._reply_from = ""
			e._cast = {}
			met = e._met
			e._met = {}
			if not met.is_empty():
				_heads.settle(e, i, a, zone, met, hit, counter)
			if i != side and guard=="esquiva":
				_step.observe(e)
			landed = hit
			_striking.observe(e, i, a, hit)
			if e.play_rules:
				if i == side:
					e.mind(opponent).saw(e, opponent, a, hit)
				else:
					e.mind(i).watched(e, i, command, guard, hit)
			if i == side:
				_rival.observe_strike(a, e.t)
				if e.play_rules and _rival.reads(e, opponent) > 0.0:
					_rhythm.cue(0.9)
			if e.pos == "solto" and not hit and not leg_action:
				# O giro que passou no vazio pede um passo a mais. Um chute
				# parado na canela exige primeiro recolher a perna.
				if e._last_defense == "check":
					duration += 0.21
				elif e._last_defense in ["back","slip","roll","legback","lean"]:
					duration += 0.31 if a in e.SPINNING else (0.14 if kick else (0.02 if a.begins_with("jab") else 0.09))
			if e.pos == "solto":
				duration += _striking.recover(e, i, a, hit)
			if chained and hit:
				duration *= 0.93
			if i == side:
				if stop and hit and e._impact_kind == "clean" and e.pos == "solto" and not e.finished and not _preparing.is_empty():
					# Só o impacto em cheio corta a mão que vinha.
					# O gancho abortado não entra na fita nem no placar.
					_cancel()
					_decide[opponent] = maxf(float(_decide[opponent]), 0.51)
					e._count_exchange(i, "intercepts")
					_note(I18n.t("Jab de encontro") if a.begins_with("jab") else I18n.t("Chegou primeiro"))
				elif hit and opening(e, command) > 0.0:
					_note(I18n.t("Contra limpo" if _opening in REPLIES else "Finta e golpe"))
				elif hit and level_change:
					_note(I18n.t("Mudou a altura"))
				elif hit and chained:
					_note(I18n.t("Série encaixada"))
				elif not hit and e._last_defense == "back":
					_note(I18n.t("Saiu do alcance"))
				elif not hit and read:
					_note(I18n.t("O rival leu a série"))
				elif not hit and e._last_defense == "check":
					_note(I18n.t("Chute checado"))
				_opening = ""
				_rival.fakes *= 0.48
			elif hit:
				if not _opening.is_empty():
					_opening = ""
					feedback_time = 0.0
				if MISTAKES.has(met.get("why", "")):
					_note(I18n.t(MISTAKES[met.why]))
			elif met.get("def", "") in ["slip", "roll", "lean"]:
				_offer(e, "contra", maxf(lock, _cool[side]))
			elif (guard == "checar" and e._last_defense == "check") or (_striking.tap > 0.0 and e._last_defense == "parry"):
				_offer(e, "contra", maxf(lock, _cool[side]))
				_note(I18n.t("Chute checado" if guard == "checar" else "Mão desviada"))
			elif guard == "esquiva" and _slip > 0.0 and e._last_defense in ["slip", "roll", "lean"]:
				var lane := _step.opening(e,a)
				if not lane.is_empty():
					_offer(e,lane,maxf(lock,_cool[side]))
				elif _step.path==Vector2.ZERO:
					_offer(e,"contra",maxf(lock,_cool[side]))
		_repeated[i] = minf(1.0, float(_repeated[i]) + 0.54) if _last[i] == a else 0.0
		_last[i] = a
		e._combo_i = -1
		e._last_strike = ""
		if hit:
			if i != side and (e._contact.z > 0.45 or float(e.s[side].rock) > 0.22):
				_queued = ""
				accepted = ""
				_buffer_time = 0.0
			# O mesmo impacto usado no palco recua a base, limitada pela grade.
			if e.pos == "solto":
				e.space = clampf(e.space + e._edge(i, 0.15 * e._contact.z), -1.0, 1.0)
				var push := 0.27 * e._contact.z
				if command == "chute_travao":
					# A sola na coxa detém o avanço e exige novo apoio.
					push += .21 * e._support(i) * smoothstep(.03, .26, e._contact.x)
					e._unstable[opponent] = minf(1., e._unstable[opponent] + push * .58)
				_open(e, i, opponent, push)
				e.cage = not e.ring and absf(e.space) > 0.83
			# O tempo de sentir conta do que a pessoa vê. No golpe que viajou, o contato é agora.
			var daze := 0.25 if flown.is_empty() else maxf(0.10, 0.25 - float(flown.total))
			daze += maxf(0.0, float(met.get("due", 0.0)) - 0.14)
			_cool[opponent] = maxf(float(_cool[opponent]), daze + 0.33 * e._contact.z)
			if i == side and not _preparing.is_empty():
				if float(e.s[opponent].rock) > 0.32 or e._contact.z > 0.82:
					_cancel()
					_decide[opponent] = maxf(_decide[opponent], 0.60)
				elif e.play_rules and _preparing == "queda" and _winds < 0.36 and a.begins_with("joelhada"):
					# O joelho sobe no meio da entrada: a queda acaba ali.
					_cancel()
					_decide[opponent] = maxf(_decide[opponent], 0.90)
					e._count_exchange(i, "intercepts")
					_note(I18n.t("Joelhada no meio da entrada"))
				else:
					_winds = maxf(_winds, 0.42 * e._contact.z)
			if i == side and not _flight.is_empty():
				_recoil()
			if i == side and e.play_rules and old_pos == "solto":
				_rhythm.struck(e, opponent, e._contact.z)
		else:
			if i == side and not _flight.is_empty():
				_recoil()
			if not leg_action or e.pos != "solto":
				_counter[opponent] = 1.05 if e._last_defense in ["slip", "roll", "parry"] else 0.76
			if i == side and _preparing.is_empty():
				_decide[opponent] = minf(float(_decide[opponent]), 0.54 - e._tr(opponent, "counter") * 0.34)
			if met.has("due"):
				# A mão de quem joga ainda vai chegar lá. A brecha começa quando ela passa.
				_counter[opponent] = float(_counter[opponent]) + float(met.due)
				if i == side and _preparing.is_empty() and met.def in ["slip", "roll", "lean"]:
					_decide[opponent] = float(met.due) + 0.03
		_link[i] = 1.38
		if linked and _combo[i] >= 3:
			e._spend(i, 0.003 * float(_combo[i]))
			duration += 0.25 * float(_combo[i])
	if a in ["queda", "trip", "corpo", "clinch"]:
		_shots[i] = minf(1.5, float(_shots[i]) + (0.24 if linked else 0.72))
		if i != side and old_pos == "solto":
			_rhythm.grabbed(e, "clinch" if a == "clinch" else "queda")
		if not _flight.is_empty():
			# A mão passou por cima da entrada, defendida ou não. O mesmo golpe não volta do nada.
			_cancel()
	var fatigue := 0.38 * float(e.s[i].effort) + 0.36 * float(e.s[i].rock) + 0.25 * float(e.s[i].winded)
	duration *= clampf(1.15 - e._at(i, "velocidade") * 0.0024 + fatigue, 0.88, 2.1)
	if i == side and a == "finta" and float(e.s[opponent].opening) > 0.0:
		_offer(e, "alto" if e.plans[i].alvo == 2 or e.dist == 2 or _queued_axis.x>=0.55 else "baixo", duration)
	if i != side and e.play_rules and old_pos == "solto" and e.pos == "solto":
		# Na luta jogada a pausa e a série são do ritmo dele, não de um sorteio por golpe.
		_decide[i] = 0.0
		if e.STRIKES.has(a):
			duration = _rhythm.threw(e, i, a, landed, duration)
		elif a in ["finta", "finta_queda"]:
			_rhythm.faked()
		elif a in ["queda", "clinch"] and _rhythm.refused(e, i, a):
			duration = 0.55
		elif a != "trocar_base":
			_rhythm.leave(e, i, duration)
	elif i != side:
		# Pausa entre trocas. Séries curtas e respostas custam fôlego para os dois.
		var burst := 0.15 + 0.10 * float(e.plans[i].combinacoes) + 0.23 * e._tr(i, "volume")
		if e.pos == "solto":
			burst += 0.15 * e._tr(i, "blitz") + 0.11 * e._tr(i, "chain") + 0.16 * e._late_risk[i]
			burst *= (1.0 - 0.75 * float(e.s[i].rock)) * (0.22 if _combo[i] >= 2 else 1.0)
		if a not in ["finta", "finta_queda"] and (e.pos != "solto" or e.rng.randf() > burst * float(e.s[i].st)):
			var pace := clampf(e._rate(i), 0.40, 1.65)
			_decide[i] = duration + e.rng.randf_range(1.05, 3.25) / pace
			if e.pos == "chao" and i == e.top and float(e.s[side].fade) > 0.0:
				_decide[i] = duration + 0.12
		if old_pos == "solto" and e.pos == "solto" and e.STRIKES.has(a):
			_rival.recover(e, i, float(_decide[i]) - duration, duration)
		elif e.pos in ["clinch", "chao"] and _grapple.owner == i and e.t < _grapple.until:
			_decide[i] = duration + 0.09
	if standing_shot and e.pos == "solto":
		if leg_action and not landed:
			# Contra-ataque até o pé voltar ao chão. O bloqueio no osso
			# também deixa uma brecha durante a troca de apoio.
			_counter[opponent] = maxf(lock, duration - .10)
		_striking.connect_strike(e, i, a, landed, duration, _striking.target[i])
	if e.play_rules and e.pos == "chao" and (old_pos != "chao" or fell):
		# A dupla ainda está caindo. Ninguém trabalha no chão antes de chegar a ele.
		lock = maxf(lock, FALL + LINKED * float(clampi(e.beats.size() - told - 1, 0, 2)))
	_cool[i] = duration
	_shared = lock
	if old_pos != e.pos or old_top != e.top or old_hold != e.gpos or e._submission != null:
		reset_position(e)


## Nenhum golpe no ar nem armado: é quando o árbitro consegue entrar entre os dois.
func at_ease() -> bool:
	return _flight.is_empty() and _preparing.is_empty() and maxf(float(_cool[0]), float(_cool[1])) < 0.30


func reset_position(e: FightEngine) -> void:
	_cancel()
	_grapple.clear_tie()
	_wall.clear()
	_opening = ""
	_rival = Rival.new()
	_striking = Striking.new()
	_heads.clear()
	_step.reset_step()
	brace_left = 0.0
	guard = ""
	if not _queued.is_empty():
		_queued = ""
		_note(I18n.t("Posição mudou"))
	_slip = 0.0
	_lean_way = Vector2.ZERO
	_rhythm.drop()
	_guard_edge = false
	_velocity = Vector2.ZERO
	_chase_speed = 0.0
	_burst = 0.0
	_entering = 0.0
	_catch = 0.0
	_buffer_time = 0.0
	accepted = ""
	_signal_time = 0.0
	_read_at = 0.0
	_pivot_speed = 0.0
	_pivot_goal = 0.0
	_link.fill(0.0)
	_counter.fill(0.0)
	if e.pos != "chao":
		e.top = -1
		e.gpos = ""
	if e.pos != "clinch":
		e.tie_owner = -1
	if e.pos == "clinch" and e.cage:
		e.space = e._edge(e.tie_owner, maxf(0.84, absf(e.space)))
	distance = float(e.dist)
	_shared = maxf(_shared, 0.82)


## As duas mãos no peito de quem colou. Abre a distância, desmonta a base e corta o que ele armava.
## Contra a tela o outro não tem para onde ir: volta mais desmontado e a distância quase não abre.
func _shove(e: FightEngine, i: int) -> void:
	var d := 1 - i
	e._spend(i, 0.0062)
	if distance < 1.25:
		if i == side:
			_note(I18n.t("Encurte a distância"))
		e._unstable[i] = minf(1.0, float(e._unstable[i]) + 0.10)
		return
	var weight := (float(e.night_mass[i]) - float(e.night_mass[d])) / 42.0
	var strength := (e._at(i, "clinch") + e._at(i, "potencia") - e._at(d, "clinch") - e._at(d, "defesa")) / 260.0
	var force := clampf((0.66 + strength + weight) * e._support(i) + 0.20 * (1.0 - e._support(d)) + e.rng.randf_range(-0.14, 0.14), 0.14, 1.0)
	if d == side and anchored:
		force *= 0.62
	var trapped := e.cage and e._edge(i, e.space) > 0.0
	_open(e, i, d, (0.30 + 0.95 * force) * (0.34 if trapped else 1.0))
	e.space = clampf(e.space + e._edge(i, 0.10 * force), -1.0, 1.0)
	e.cage = not e.ring and absf(e.space) > 0.83
	e._unstable[d] = minf(1.0, float(e._unstable[d]) + force * (0.52 if trapped else 0.36))
	_cool[d] = maxf(float(_cool[d]), 0.20 + 0.34 * force)
	_decide[d] = maxf(float(_decide[d]), 0.26 + 0.30 * force)
	if i == side:
		if force > 0.40:
			_cancel()
		_note(I18n.t("Abriu espaço") if force > 0.40 else I18n.t("Ele firmou a base"))
	elif force > 0.40:
		_queued = ""
		accepted = ""
		_note(I18n.t("Base desfeita"))
	e._beat("solta", i, {"push": true, "force": snappedf(force, 0.01)})


func _tie(e: FightEngine, i: int, a: String) -> void:
	var grip := e._grip(e.tie_owner)
	var owner := i == e.tie_owner
	var lever := _grapple.bonus(e, i, a)
	var inside := _grapple.ready(e, i, "esgrima")
	var turn := _grapple.turn(e, i)
	lever += 0.86 * absf(turn)
	var drive := _grapple.leg_drive(e, i)
	var posted := _grapple.ready(e, 1 - i, "testa")
	if posted:
		lever -= 0.80 * _grapple.leg_drive(e, 1 - i)
	if _grapple.ready(e, 1 - i, "esgrima"):
		lever = -0.70 * e._support(1 - i)
	_grapple.reset()
	e._spend(i, 0.007)
	if a == "soltar":
		var chance := clampf(e._break_chance(i, e.tie_owner, grip) * 1.9 + (0.23 if owner else 0.0) + 0.23 * lever, 0.06, 0.94)
		var roll := e.rng.randf()
		if roll < chance:
			# Soltar o pulso sem firmar o pé deixa as costas na grade.
			var margin := (1.0 - roll / chance) * drive + (0.29 * drive if inside else 0.0)
			margin += 0.29 * absf(turn)
			e._break_tie(i, grip, margin, turn)
			if i == side and absf(turn) > 0.32 and not e.cage:
				_note(I18n.t("Saiu pelo lado"))
			return
	elif owner:
		e.tie_edge = clampf(e.tie_edge + 0.23 * drive + 0.16 * lever, -1.0, 1.0)
		e.space = clampf(e.space + e._edge(i, 0.22 * drive), -1.0, 1.0)
		e.cage = not e.ring and absf(e.space) > 0.83
		if inside and drive > 0.36:
			_grapple.give(e, i, "testa")
			e._beat("clinch", i, {"grip":"grade" if e.cage else "cintura", "head_inside":true})
			if i == side:
				_note(I18n.t("Cabeça por dentro"))
			return
	elif e.rng.randf() < clampf(e._clinch_contest() + 0.16 * drive + 0.22 * lever, 0.04, 0.94):
		e._switch_clinch(i, inside, turn)
		if inside and drive > 0.36:
			_grapple.give(e, i, "testa")
		if i == side:
			_note(I18n.t("Inversão na grade") if e.cage else I18n.t("Controle do clinch"))
		return
	else:
		e.tie_edge = maxf(-1.0, e.tie_edge - 0.14)
	e._beat("clinch", e.tie_owner)
	if i == side:
		_note(I18n.t("Controle do clinch") if owner and a == "dominar" else I18n.t("Pegada mantida"))


func _mat(e: FightEngine, i: int, a: String) -> void:
	if _stop_transition(e, i, a):
		return
	if a in ["postura", "prender"]:
		if a == "prender" and Holds.current(e) == "em_pe":
			return
		var won := _grapple.posture(e, i, a)
		if i == side:
			if a == "postura":
				_note(I18n.t("Braço livre" if won else "Tronco preso"))
			else:
				_note(I18n.t("Postura quebrada" if won else "O rival soltou o braço"))
		return
	if a.begins_with(Holds.ORDER):
		var name := a.trim_prefix(Holds.ORDER)
		var moved := Holds.change(e, i, name)
		if i == side:
			_note(I18n.t(Holds.LABELS[a]) if moved else I18n.t("Transição defendida"))
		_grapple.reset()
		return
	var before := e.gpos
	if a == "finalizar":
		e._sub_attempt(i, e._pick_sub(i, i == e.top))
		_grapple.reset()
		return
	if i == e.top:
		match a:
			"dominar":
				e._spend(i, 0.005)
				_grapple.give(e, i, "pressao")
				e.pin_edge = minf(1.0, e.pin_edge + 0.27 * e._support(i))
				e._hip_space *= 0.36
				e._beat("disputa", 1 - i, {"attempt":"trava", "partial":false, "hips":e._hip_space})
				return
			"passar", "pegar_costas", "montar":
				e._spend(i, 0.012 if a == "montar" else 0.008)
				e._advance(i, a == "pegar_costas", a == "montar")
				_grapple.reset()
			"levantar":
				e._stand_from_top(i)
				return
			_:
				var raised := _grapple.ready(e, i, "postura") or Holds.current(e) in ["em_pe", "alta", "joelho"]
				# Uma ação já anunciada não se transforma em outro golpe
				# se a defesa chegar no último quadro e tirar a potência.
				var move := a
				if move == "bater":
					var choices := _grapple.strikes(e, i)
					move = "" if choices.has("martelo") and choices.has("cotovelada") and Holds.current(e) != "joelho" else "soco"
				e._gnp(i, move)
				_grapple.follow_strike(e, i, raised)
				return
	else:
		match a:
			"raspar": e._sweep(i)
			"levantar": e._get_up(i)
			"ponte":
				_grapple.bridge(e, i)
				if i == side and _grapple.ready(e, i, "grade"):
					_note(I18n.t("Apoio na grade"))
				return
			"repor":
				if e.gpos in ["meia", "guarda"]:
					e._spend(i, 0.006)
					var bonus := _grapple.bonus(e, i, a)
					_grapple.reset()
					if e.gpos == "meia" and e.rng.randf() < clampf(0.45 - 0.25 * e.pin_edge + 0.18 * e._hip_space + 0.15 * bonus, 0.15, 0.88):
						e.gpos = "guarda"
						e._beat("repoe", i, {"from":before})
					else:
						e._contest_ground(i, "trava", true)
					return
				e._recover(i)
		_grapple.reset()
	if e.gpos == before and i == side and e.pos == "chao" and e.top == 1 - i and a == "raspar":
		_note(I18n.t("Raspagem defendida"))
	elif e.gpos == before and i == side and e.pos == "chao" and a != "raspar":
		_note(I18n.t("Transição defendida"))


## O golpe no corpo encerra o mergulho: o tronco volta e com ele acaba o que o adversário ganhava por pegar a cabeça baixa.
func straighten() -> void:
	if guard == "esquiva" and _step.path == Footwork.WEAVE:
		guard = ""
		_slip = 0.0
		_step.path = Vector2.ZERO


func feint_read(e: FightEngine) -> float:
	return 0.39 * _rival.fakes * e._savvy(1 - side)


## A defesa tem janela e direção. Uma guarda alta libera a perna e uma
## esquiva para fora da linha do direto não protege o corpo de um chute.
func accuracy(e: FightEngine, i: int, kind: String, zone: String) -> float:
	var delta := 0.0
	if e.pos == "solto":
		delta += _striking.adjust(e, i, kind, zone)
		delta += _striking.angle_bonus(e, i, kind)
		var measured_kick: bool = e.play_rules and e.STRIKES[kind].skill == "chutes"
		if not measured_kick and not e.POOL[e.dist].has(kind):
			delta -= 0.16
		if e.dist == 0 and e.STRIKES[kind].skill == "maos":
			delta -= 0.09 * (1.0 - distance)
		if not measured_kick and e.dist == 2 and kind.begins_with("chute"):
			delta -= 0.10
	elif e.pos == "clinch" and e.boxe == null:
		delta += _grapple.short_accuracy(e, i, kind)
	if e.boxe != null:
		delta += e.boxe.accuracy(e, i, kind, zone)
	if kind == _last[i]:
		delta -= 0.16 * float(_repeated[i]) * e._savvy(1 - i)
	if i == side:
		if e.pos == "solto" and opening(e, kind) > 0.0:
			# No ringue a mão que voltou pelo vazio já conta por si: o braço dele ainda está lá fora.
			delta += (0.15 if _opening in REPLIES else 0.12) * e._support(i) * (0.4 if e.boxe != null else 1.0)
		return delta
	if guard == "guarda":
		delta -= (0.28 if zone == "head" else (0.12 if zone == "body" else -0.055)) * (1.0 - 0.60 * float(e.s[side].guard_load))
	elif guard == "guarda_baixa":
		delta -= {"head": -0.06, "body": 0.27, "legs": 0.14}[zone] * (1.0 - 0.60 * float(e.s[side].guard_load))
	elif guard == "esquiva" and not e.ducking():
		if _step.path!=Vector2.ZERO and e.pos=="solto":
			delta += _step.accuracy(e,kind,zone)
		else:
			delta -= 0.38 * e._support(side) if zone == "head" else -0.07
	elif guard == "sprawl" and zone == "head":
		delta += 0.15
	elif e.play_rules and zone == "head" and (anchored or _catch > 0.0):
		delta += 0.06
	return delta
