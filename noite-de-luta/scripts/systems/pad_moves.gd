class_name PadMoves
extends RefCounted
## O mapa do modo jogo: cada botão é um braço ou uma perna, os ombros mudam o golpe e o
## analógico direito agarra. Só traduz intenção em comando do motor, sem guardar estado.
## `way` vem com x positivo na direção do adversário.

enum { HAND_LEFT, HAND_RIGHT, LEG_LEFT, LEG_RIGHT }
const PUSH := 0.55

## Repertório por membro e intenção, na ordem de preferência. Vale o primeiro que alcança.
const STRIKES := {
	"mao_frente": {
		"rapido": ["jab"], "frente": ["gancho", "gancho_longo"], "tras": ["uppercut_frente", "jab_recuo"], "lado": ["gancho_pivo", "jab_angulo"],
		"tecnico": ["cotovelada_curta", "jab_ascendente", "jab_finta"], "tecnico_frente": ["backfist", "cotovelada_passo", "gancho_gazela"],
		"baixo": ["jab_corpo_passo", "gancho_figado"], "baixo_frente": ["gancho_figado", "jab_peito"], "passo": ["jab_passo", "gancho_gazela", "gancho"]},
	"mao_tras": {
		"rapido": ["direto"], "frente": ["overhand", "gancho_tras", "overhand_passo"], "tras": ["uppercut", "direto_recuo"], "lado": ["direto_desvio", "gancho_tras", "direto_esquiva"],
		"tecnico": ["cotovelada_diagonal", "direto_cruzado"], "tecnico_frente": ["cotovelada_giratoria", "superman"],
		"baixo": ["direto_corpo", "gancho_costela"], "baixo_frente": ["cruzado_corpo", "direto_plexo"], "passo": ["superman", "direto_passo", "gancho_tras"]},
	"perna_frente": {
		"rapido": ["chute_redondo_frente", "joelhada_frente"], "frente": ["chute_frontal", "chute_frontal_passo", "joelhada_diagonal"], "tras": ["chute_chicote", "joelhada_diagonal"], "lado": ["chute_lateral", "joelhada_frente"],
		"tecnico": ["chute_alto_frente", "joelhada_puxada"], "tecnico_frente": ["chute_alto_troca", "joelhada_diagonal"],
		"baixo": ["chute_baixo_frente", "joelhada_coxa_frente"], "baixo_frente": ["chute_panturrilha_frente", "joelhada_coxa_frente"], "passo": ["chute_lateral_passo", "joelhada_diagonal"]},
	"perna_tras": {
		"rapido": ["chute_corpo", "joelhada"], "frente": ["chute_frontal_tras", "joelhada_curva"], "tras": ["joelhada_longa", "joelhada"], "lado": ["chute_costela", "joelhada"],
		"tecnico": ["chute_alto", "joelhada_curva"], "tecnico_frente": ["chute_giratorio", "joelhada_curva"],
		"baixo": ["chute_baixo", "joelhada_coxa"], "baixo_frente": ["chute_panturrilha", "joelhada_coxa"], "passo": ["joelhada_voadora", "chute_alto_passo", "joelhada"]},
}
## L1 e recuo usam o membro escolhido nos dois cantos. Sem o
## modificador, o recuo continua dando acesso às mãos ascendentes.
const RETREAT := {"mao_frente":"jab_chicote", "mao_tras":"soco_bolo",
	"perna_frente":"chute_travao", "perna_tras":"chute_brasileiro"}

## Socar com o analógico direito: a metade da esquerda é a mão esquerda, a da direita é a direita, e o
## ângulo dá a linha. Para cima sai reto, para o lado sai em arco, para baixo sobe por dentro. Os pés
## continuam livres: quem anda enquanto soca ganha a variação do passo, sem outro botão.
const BOXE := {
	"mao_frente": {
		"reto": {"": ["jab"], "dentro": ["jab_passo", "jab"], "recuo": ["jab_recuo", "jab"], "lado": ["jab_angulo", "jab"],
			"baixo": ["jab_corpo_passo", "gancho_figado"], "forte": ["jab_ascendente"]},
		"arco": {"": ["gancho", "gancho_longo"], "dentro": ["gancho_gazela", "gancho"], "recuo": ["cruzado_saida", "gancho_longo"], "lado": ["gancho_pivo", "gancho_longo"],
			"baixo": ["gancho_figado", "jab_corpo_passo"], "forte": ["cotovelada_curta", "gancho_gazela"]},
		"sobe": {"": ["uppercut_frente"], "dentro": ["uppercut_frente"], "recuo": ["uppercut_frente"], "lado": ["uppercut_circular"],
			"baixo": ["uppercut_corpo"], "forte": ["cotovelada_interna", "uppercut_circular"]}},
	"mao_tras": {
		"reto": {"": ["direto"], "dentro": ["direto_passo", "direto"], "recuo": ["direto_recuo", "direto"], "lado": ["direto_desvio", "direto_esquiva", "direto"],
			"baixo": ["direto_corpo", "direto_plexo"], "forte": ["cotovelada_cruzada", "direto_cruzado"]},
		"arco": {"": ["gancho_tras", "overhand_passo"], "dentro": ["overhand_passo", "gancho_tras"], "recuo": ["gancho_ombro", "overhand_passo"], "lado": ["gancho_ombro", "overhand_passo"],
			"baixo": ["gancho_costela", "direto_corpo"], "forte": ["cotovelada_diagonal", "overhand", "overhand_passo"]},
		"sobe": {"": ["uppercut"], "dentro": ["uppercut"], "recuo": ["uppercut_saida"], "lado": ["uppercut_intercepta"],
			"baixo": ["soco_cintura", "gancho_interno"], "forte": ["cotovelada_ascendente", "soco_bolo"]}},
}
## No ringue a mão pesada do L1 é soco de boxe: custa mais fôlego, demora mais para voltar e deixa quem errou aberto. Com o
## L2 junto ela vai na costela.
const RING_POWER := {
	"mao_frente": {"reto": ["jab_encontro"], "arco": ["gancho_gazela", "overhand_frente", "gancho"], "sobe": ["uppercut_circular"], "corpo": ["gancho_figado"]},
	"mao_tras": {"reto": ["direto_cruzado"], "arco": ["overhand", "overhand_passo", "overhand_curto"], "sobe": ["soco_bolo"], "corpo": ["cruzado_corpo"]},
}
## Agarrado, sobra o braço solto: curto na cabeça, curto na costela ou por dentro, para cima.
const RING_INSIDE := {"reto": "soco_curto", "arco": "gancho_costela", "sobe": "uppercut_curto"}

## Graus a partir do alto do analógico. Reto no meio, a mão alterna com a anterior.
const STRAIGHT := 62.0
const HOOK := 118.0
const MIDDLE := 11.0

## Golpes do lado da frente. O resto sai do lado de trás.
const FRONT := ["jab", "jab_corpo_passo", "jab_finta", "jab_vertical", "jab_ombro", "jab_peito", "jab_angulo", "jab_recuo", "jab_encontro", "jab_plexo", "jab_passo", "jab_ascendente",
	"gancho_gazela", "uppercut_circular", "direto_troca", "gancho_pivo", "uppercut_curto", "cruzado_finta", "gancho_retorno", "uppercut_costela", "cruzado_salto", "gancho_longo", "overhand_frente",
	"gancho_pa", "uppercut_corpo", "cruzado_pivo", "gancho_figado", "uppercut_frente", "cruzado_saida", "gancho", "backfist", "cotovelada_curta", "cotovelada_passo", "cotovelada_interna",
	"chute_panturrilha_interno", "chute_baixo_resposta", "chute_alto_chicote", "chute_panturrilha_troca", "chute_frontal_passo", "chute_medio_troca", "chute_pergunta_frente", "chute_baixo_dentro",
	"chute_panturrilha_frente", "chute_pontape", "chute_alto_troca", "chute_lateral_passo", "chute_redondo_frente", "chute_baixo_troca", "chute_lateral_alto", "chute_chicote", "chute_escora",
	"chute_baixo_frente", "chute_alto_frente", "chute_lateral_perna", "chute_frontal", "chute_obliquo", "chute_lateral", "chute_troca", "chute_frontal_rosto", "chute_interno", "chute_gancho",
	"joelhada_puxada", "joelhada_entrada", "joelhada_coxa_frente", "joelhada_diagonal", "joelhada_curta", "joelhada_frente"]


static func is_leg(button: int) -> bool:
	return button >= LEG_LEFT


## O botão da esquerda é sempre a mão esquerda. Na base canhota ela vira a mão de trás.
static func limb(button: int, stance: int) -> String:
	var left := button in [HAND_LEFT, LEG_LEFT]
	return ("perna_" if is_leg(button) else "mao_") + ("frente" if left == (stance == 0) else "tras")


static func intent(way: Vector2, technique: bool, low: bool, stepping: bool) -> String:
	if technique:
		return "tecnico_frente" if way.x >= PUSH else "tecnico"
	if low:
		return "baixo_frente" if way.x >= PUSH else "baixo"
	if stepping:
		return "passo"
	if way.length() < PUSH:
		return "rapido"
	if absf(way.x) >= absf(way.y):
		return "frente" if way.x > 0.0 else "tras"
	return "lado"


static func strike(e: FightEngine, button: int, way: Vector2, technique: bool, low: bool, stepping: bool) -> String:
	var part := limb(button, e.direct_stance())
	if technique and not low and way.x <= -PUSH and absf(way.x) >= absf(way.y):
		return RETREAT[part]
	var kind := intent(way, technique, low, stepping)
	var elbows := bool(e.rules.get("elbows", true))
	if kind == "tecnico_frente":
		# O golpe da escola do atleta mora aqui, do lado do corpo de onde ele sai.
		var leg := is_leg(button)
		for own: String in e.direct_school_actions():
			var own_leg := own.begins_with("chute") or own.begins_with("joelhada")
			if own_leg == leg and (own in FRONT) == part.ends_with("frente") and e.POOL[e.dist].has(own):
				return own
	var list: Array = STRIKES[part][kind]
	for move: String in list:
		if e.POOL[e.dist].has(move) and (elbows or move not in e.ELBOWS):
			return move
	for move: String in list:
		if elbows or move not in e.ELBOWS:
			return move
	return "jab"


## O que o polegar pediu ao chegar à borda: a mão e a linha. `last` é a mão do soco anterior da
## série, ou -1. Para cima ou para baixo, bem no meio, sai a outra mão. Sem série, a da frente abre
## com a reta e a de trás sobe.
static func cut(v: Vector2, stance: int, last := -1) -> Dictionary:
	var turned := rad_to_deg(Vector2.UP.angle_to(v))
	var away := absf(turned)
	var line := "reto" if away <= STRAIGHT else ("arco" if away < HOOK else "sobe")
	var hand := HAND_LEFT if turned < 0.0 else HAND_RIGHT
	if away <= MIDDLE or away >= 180.0 - MIDDLE:
		var front := HAND_LEFT if stance == 0 else HAND_RIGHT
		hand = (HAND_LEFT + HAND_RIGHT - last) if last >= 0 else (front if line == "reto" else HAND_LEFT + HAND_RIGHT - front)
	return {"hand": hand, "line": line}


static func punch(e: FightEngine, hand: int, line: String, way: Vector2, technique: bool, low: bool, stepping: bool) -> String:
	var part := limb(hand, e.direct_stance())
	var lines: Dictionary = BOXE[part][line]
	if e.boxe != null and technique:
		for move: String in RING_POWER[part]["corpo" if low else line]:
			if e.POOL[e.dist].has(FightEngine.Pilot.Striking.family(move)):
				return move
		return RING_POWER[part]["corpo" if low else line][0]
	var pace := ""
	if technique:
		pace = "forte"
		if stepping and line == "reto" and hand != (HAND_LEFT if e.direct_stance() == 0 else HAND_RIGHT):
			return "superman"
	elif low:
		pace = "baixo"
	elif stepping or (way.x >= PUSH and e.dist == 0):
		pace = "dentro"
	elif way.x <= -PUSH:
		pace = "recuo"
	elif absf(way.y) >= PUSH:
		pace = "lado"
	var list: Array = lines[pace]
	var elbows := bool(e.rules.get("elbows", true))
	for near in [true, false]:
		for move: String in list:
			var kind: String = FightEngine.Pilot.Striking.family(move)
			if (elbows or kind not in e.ELBOWS) and (not near or e.POOL[e.dist].has(kind)):
				return move
	return "jab"


## No ringue os quatro botões são as duas mãos: em cima a reta, embaixo a curva, cada lado com a sua. Com o direcional para
## trás a curva sobe pelo meio.
static func ring_button(e: FightEngine, id: int, way: Vector2, technique: bool, low: bool, stepping: bool) -> String:
	var hand := HAND_LEFT if id in [HAND_LEFT, LEG_LEFT] else HAND_RIGHT
	var line := "reto" if id in [HAND_LEFT, HAND_RIGHT] else "arco"
	if line == "arco" and way.x <= -PUSH:
		line = "sobe"
		way = Vector2.ZERO
	return inside(line, low) if e.pos == "clinch" else punch(e, hand, line, way, technique, low, stepping)


static func inside(line: String, low: bool) -> String:
	return RING_INSIDE["arco" if low else line]


## Com o analógico socando, os quatro botões ficam com o resto da luta em pé.
static func grip_button(e: FightEngine, id: int, way: Vector2, technique: bool, low: bool, stepping: bool, high_guard: bool, low_guard: bool) -> String:
	match id:
		HAND_LEFT: return "empurrar" if technique else "clinch"
		HAND_RIGHT: return "sprawl" if e.direct_shot_coming() else "queda"
	if low_guard:
		return "checar"
	return "agarrar" if high_guard else strike(e, id, way, technique, low, stepping)


static func button(e: FightEngine, id: int, way: Vector2, technique: bool, low: bool, stepping: bool) -> String:
	var leg := is_leg(id)
	var hard := way.length() >= PUSH
	match e.pos:
		"solto":
			return strike(e, id, way, technique, low, stepping)
		"clinch":
			if way.x <= -PUSH:
				return "soltar"
			if leg:
				return "joelhada_coxa" if low else ("joelhada_puxada" if hard or technique else "joelhada")
			if low:
				return "gancho_costela"
			if technique:
				return "soco_curto"
			if hard:
				return "uppercut_curto"
			return "cotovelada" if e.rules.get("elbows", true) else "soco_curto"
	if e.control_side == e.top:
		var available := e.direct_actions(true)
		if leg:
			return "joelhada" if "joelhada" in available else ("martelo" if "martelo" in available else "soco")
		if technique and "cotovelada" in available:
			return "cotovelada"
		return "martelo" if hard and "martelo" in available else "soco"
	return "prender" if not leg and "prender" in e.direct_actions() else "enquadrar"


## Analógico direito. `what` é o gesto já reconhecido: frente, cima, baixo, menor ou maior.
static func grapple(e: FightEngine, what: String, technique: bool, low: bool) -> String:
	match e.pos:
		"solto":
			match what:
				"frente": return "queda" if low else ("empurrar" if technique else "clinch")
				"cima": return "agarrar"
				"baixo": return "checar"
			return ""
		"clinch":
			var owner := e.tie_owner == e.control_side
			if what == "frente":
				return "queda" if low or owner else "dominar"
			if technique:
				return "corpo" if what in ["baixo", "maior"] else "trip"
			if low:
				return "nuca" if what in ["cima", "menor"] else "esgrima"
			if what in ["cima", "menor"]:
				return "dominar" if owner else "esgrima"
			return "queda" if owner else "dominar"
	var minor := what in ["cima", "menor", "frente"]
	if low:
		# Com o gatilho de baixo o analógico troca de base: joelho na barriga, norte-sul, borboleta, tartaruga.
		var bases := FightEngine.Holds.options(e, e.control_side)
		if not bases.is_empty():
			return FightEngine.Holds.ORDER + bases[0 if minor else bases.size() - 1]
	if e.control_side == e.top:
		if e.gpos == "costas":
			return "dominar"
		if technique and e.gpos in ["lateral", "montada"]:
			return "pegar_costas"
		if e.gpos == "montada":
			return "pegar_costas"
		return "passar" if minor else "montar"
	if technique and e.gpos in ["guarda", "meia"]:
		return "ponte"
	if e.gpos == "guarda":
		return "raspar"
	if e.gpos == "meia":
		return "repor" if minor else "raspar"
	return "ponte" if minor and e._hip_space < 0.20 else "repor"


## Toque seco no analógico esquerdo quando a luta está agarrada: subir ou colar o tronco.
static func posture(e: FightEngine, way: Vector2) -> String:
	if e.pos == "chao":
		if e.control_side == e.top:
			return "postura" if way.x > 0.0 and e.gpos != "costas" else "dominar"
		return "prender" if way.x > 0.0 and "prender" in e.direct_actions() else ""
	return ""


## Clique do analógico esquerdo.
static func left_click(e: FightEngine) -> String:
	match e.pos:
		"solto": return "arrancada"
		"clinch": return "soltar"
	if e.control_side != e.top and e.gpos not in ["guarda", "meia"] and FightEngine.Holds.current(e) != "tartaruga":
		return "repor"
	return "levantar"


## Clique do analógico direito.
static func right_click(e: FightEngine, technique := false) -> String:
	if e.boxe != null:
		# Amarrar é defesa de quem está machucado. Com o L1 ele empurra e sai.
		return "soltar" if e.pos == "clinch" else ("empurrar" if technique else "clinch")
	if e.pos == "chao":
		return "finalizar" if e.direct_actions().has("finalizar") else ""
	return "trocar_base" if e.pos == "solto" else ""
