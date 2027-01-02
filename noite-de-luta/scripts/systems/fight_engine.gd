class_name FightEngine
extends RefCounted
## Motor de luta, round a round (para o jogador mudar o plano no intervalo, como no LEATHER).
## Cada lance dura alguns segundos: disputa de distância em pé, trocação com combinações e
## contragolpes, quedas, clinch na grade, posições no chão, ground and pound e finalizações.
## Os atributos decidem cada disputa; o plano de luta decide o que cada um tenta. Três juízes
## com gostos diferentes pontuam os rounds (10-9, 10-8). Nada aqui conhece a interface.

const ROUND_S := 300.0
## Duração do round desta luta, em segundos. O MMA usa os 300 de sempre; o boxe e o treino
## pedem outra por `rules["round_s"]`.
var round_s := ROUND_S
const Adjustment := preload("res://scripts/systems/fight_adjustments.gd")
## Ativada pelo formato da carreira, para os dois córneres. O vetor
## vazio conserva a sequência e a física das carreiras clássicas.
var adjustments: Array[Adjustment] = []
const Weapons := preload("res://scripts/systems/weapon_reads.gd")
## Faltas e lesões da luta e o minuto do córner (3.63).
const Incidents := preload("res://scripts/systems/fight_incidents.gd")
const Corner := preload("res://scripts/systems/fight_corner.gd")
var weapons: Array[Weapons] = []
const Trace := preload("res://scripts/systems/fight_trace.gd")
var _trace: Trace
## Débito ativo desde o último evento, separado do custo contínuo do relógio.
var _work_since_beat := Vector2.ZERO
## Por observador: compra a finta, sai girando, prensa na grade, falha ao subir.
var _signals: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _window_m := Vector3.ZERO
const HandFight := preload("res://scripts/systems/direct_grapple.gd")
var _hand_fight: HandFight
var _anticipated := ""
var _commitment := 0.0

## Golpes: precisão-base, força, atributo técnico, alvo padrão e custo de fôlego.
const STRIKES := {
	"jab_corpo_passo": {"acc": 0.54, "pow": 0.36, "skill": "maos", "zone": "body", "cost": 0.0027},
	"direto_desvio": {"acc": 0.41, "pow": 0.77, "skill": "maos", "zone": "head", "cost": 0.0034},
	"gancho_gazela": {"acc": 0.28, "pow": 1.07, "skill": "maos", "zone": "head", "cost": 0.0056},
	"uppercut_circular": {"acc": 0.36, "pow": 0.88, "skill": "maos", "zone": "head", "cost": 0.0037},
	"overhand_curto": {"acc": 0.35, "pow": 0.92, "skill": "maos", "zone": "head", "cost": 0.0039},
	"chute_panturrilha_interno": {"acc": 0.57, "pow": 0.49, "skill": "chutes", "zone": "legs", "cost": 0.0038},
	"chute_baixo_resposta": {"acc": 0.59, "pow": 0.55, "skill": "chutes", "zone": "legs", "cost": 0.0041},
	"chute_frontal_salto": {"acc": 0.37, "pow": 0.82, "skill": "chutes", "zone": "body", "cost": 0.0062},
	"chute_alto_chicote": {"acc": 0.27, "pow": 1.09, "skill": "chutes", "zone": "head", "cost": 0.0056},
	"chute_medio_saida": {"acc": 0.48, "pow": 0.74, "skill": "chutes", "zone": "body", "cost": 0.0047},
	"joelhada_puxada": {"acc": 0.48, "pow": 0.90, "skill": "clinch", "zone": "body", "cost": 0.0046},
	"cotovelada_corpo": {"acc": 0.47, "pow": 0.65, "skill": "clinch", "zone": "body", "cost": 0.0034},
	"jab_finta": {"acc": 0.49, "pow": 0.39, "skill": "maos", "zone": "head", "cost": 0.0029},
	"jab_vertical": {"acc": 0.51, "pow": 0.36, "skill": "maos", "zone": "head", "cost": 0.0022},
	"jab_ombro": {"acc": 0.56, "pow": 0.27, "skill": "maos", "zone": "body", "cost": 0.0021},
	"direto_esquiva": {"acc": 0.4, "pow": 0.84, "skill": "maos", "zone": "head", "cost": 0.0036},
	"direto_troca": {"acc": 0.34, "pow": 0.89, "skill": "maos", "zone": "head", "cost": 0.0044},
	"direto_plexo": {"acc": 0.45, "pow": 0.76, "skill": "maos", "zone": "body", "cost": 0.0035},
	"overhand_passo": {"acc": 0.29, "pow": 1.1, "skill": "maos", "zone": "head", "cost": 0.0049},
	"gancho_pivo": {"acc": 0.39, "pow": 0.81, "skill": "maos", "zone": "head", "cost": 0.0036},
	"gancho_ombro": {"acc": 0.35, "pow": 0.86, "skill": "maos", "zone": "head", "cost": 0.0038},
	"uppercut_intercepta": {"acc": 0.36, "pow": 0.89, "skill": "maos", "zone": "head", "cost": 0.0036},
	"uppercut_curto": {"acc": 0.43, "pow": 0.68, "skill": "maos", "zone": "head", "cost": 0.0029},
	"cruzado_finta": {"acc": 0.38, "pow": 0.85, "skill": "maos", "zone": "head", "cost": 0.0042},
	"chute_baixo_passo": {"acc": 0.6, "pow": 0.56, "skill": "chutes", "zone": "legs", "cost": 0.0041},
	"chute_baixo_externo": {"acc": 0.56, "pow": 0.68, "skill": "chutes", "zone": "legs", "cost": 0.0042},
	"chute_panturrilha_troca": {"acc": 0.54, "pow": 0.54, "skill": "chutes", "zone": "legs", "cost": 0.0043},
	"chute_frontal_passo": {"acc": 0.5, "pow": 0.6, "skill": "chutes", "zone": "body", "cost": 0.0044},
	"chute_frontal_troca": {"acc": 0.47, "pow": 0.72, "skill": "chutes", "zone": "body", "cost": 0.0049},
	"chute_lateral_tras": {"acc": 0.4, "pow": 0.88, "skill": "chutes", "zone": "body", "cost": 0.0056},
	"chute_medio_troca": {"acc": 0.48, "pow": 0.78, "skill": "chutes", "zone": "body", "cost": 0.005},
	"chute_medio_pivo": {"acc": 0.45, "pow": 0.88, "skill": "chutes", "zone": "body", "cost": 0.0051},
	"chute_alto_passo": {"acc": 0.23, "pow": 1.3, "skill": "chutes", "zone": "head", "cost": 0.0065},
	"chute_pergunta_frente": {"acc": 0.2, "pow": 1.25, "skill": "chutes", "zone": "head", "cost": 0.0068},
	"joelhada_entrada": {"acc": 0.47, "pow": 0.8, "skill": "clinch", "zone": "body", "cost": 0.0041},
	"joelhada_tras": {"acc": 0.51, "pow": 0.83, "skill": "clinch", "zone": "body", "cost": 0.0039},
	"joelhada_coxa_interna": {"acc": 0.6, "pow": 0.41, "skill": "clinch", "zone": "legs", "cost": 0.003},
	"cotovelada_cruzada": {"acc": 0.36, "pow": 0.88, "skill": "clinch", "zone": "head", "cost": 0.004},
	"cotovelada_subida": {"acc": 0.38, "pow": 0.84, "skill": "clinch", "zone": "head", "cost": 0.0037},
	"cotovelada_corte": {"acc": 0.34, "pow": 0.93, "skill": "clinch", "zone": "head", "cost": 0.0041},
	"jab_peito": {"acc": 0.55, "pow": 0.32, "skill": "maos", "zone": "body", "cost": 0.0022},
	"jab_angulo": {"acc": 0.48, "pow": 0.41, "skill": "maos", "zone": "head", "cost": 0.0026},
	"direto_alto": {"acc": 0.34, "pow": 0.92, "skill": "maos", "zone": "head", "cost": 0.0039},
	"direto_baixo": {"acc": 0.46, "pow": 0.65, "skill": "maos", "zone": "body", "cost": 0.0032},
	"gancho_retorno": {"acc": 0.38, "pow": 0.73, "skill": "maos", "zone": "head", "cost": 0.0033},
	"gancho_interno": {"acc": 0.51, "pow": 0.60, "skill": "maos", "zone": "body", "cost": 0.0031},
	"uppercut_saida": {"acc": 0.36, "pow": 0.78, "skill": "maos", "zone": "head", "cost": 0.0034},
	"uppercut_costela": {"acc": 0.50, "pow": 0.58, "skill": "maos", "zone": "body", "cost": 0.0031},
	"cruzado_salto": {"acc": 0.29, "pow": 1.06, "skill": "maos", "zone": "head", "cost": 0.0057},
	"chute_baixo_dentro": {"acc": 0.61, "pow": 0.45, "skill": "chutes", "zone": "legs", "cost": 0.0036},
	"chute_panturrilha_frente": {"acc": 0.57, "pow": 0.50, "skill": "chutes", "zone": "legs", "cost": 0.0037},
	"chute_joelho_falso": {"acc": 0.39, "pow": 0.87, "skill": "chutes", "zone": "body", "cost": 0.0057},
	"chute_costela": {"acc": 0.46, "pow": 0.81, "skill": "chutes", "zone": "body", "cost": 0.0049},
	"chute_pontape": {"acc": 0.57, "pow": 0.46, "skill": "chutes", "zone": "body", "cost": 0.0038},
	"chute_alto_troca": {"acc": 0.24, "pow": 1.24, "skill": "chutes", "zone": "head", "cost": 0.0068},
	"joelhada_coxa_frente": {"acc": 0.64, "pow": 0.38, "skill": "clinch", "zone": "legs", "cost": 0.0028},
	"joelhada_lateral": {"acc": 0.51, "pow": 0.78, "skill": "clinch", "zone": "body", "cost": 0.0038},
	"cotovelada_interna": {"acc": 0.42, "pow": 0.81, "skill": "clinch", "zone": "head", "cost": 0.0036},
	"cotovelada_recuo": {"acc": 0.34, "pow": 0.82, "skill": "clinch", "zone": "head", "cost": 0.0038},
	"soco_cintura": {"acc": 0.53, "pow": 0.42, "skill": "maos", "zone": "body", "cost": 0.0024},
	"jab_recuo": {"acc": 0.46, "pow": 0.34, "skill": "maos", "zone": "head", "cost": 0.0023},
	"direto_passo": {"acc": 0.38, "pow": 0.84, "skill": "maos", "zone": "head", "cost": 0.0036},
	"gancho_longo": {"acc": 0.32, "pow": 0.83, "skill": "maos", "zone": "head", "cost": 0.0037},
	"cruzado_corpo": {"acc": 0.45, "pow": 0.79, "skill": "maos", "zone": "body", "cost": 0.0035},
	"overhand_frente": {"acc": 0.32, "pow": 0.94, "skill": "maos", "zone": "head", "cost": 0.0042},
	"chute_lateral_passo": {"acc": 0.45, "pow": 0.73, "skill": "chutes", "zone": "body", "cost": 0.0052},
	"chute_redondo_frente": {"acc": 0.48, "pow": 0.76, "skill": "chutes", "zone": "body", "cost": 0.0045},
	"chute_baixo_recuo": {"acc": 0.57, "pow": 0.51, "skill": "chutes", "zone": "legs", "cost": 0.0039},
	"joelhada_diagonal": {"acc": 0.49, "pow": 0.75, "skill": "clinch", "zone": "body", "cost": 0.0038},
	"cotovelada_volta": {"acc": 0.32, "pow": 0.89, "skill": "clinch", "zone": "head", "cost": 0.0042},
	"jab_encontro": {"acc": 0.51, "pow": 0.47, "skill": "maos", "zone": "head", "cost": 0.0027},
	"direto_cruzado": {"acc": 0.34, "pow": 0.98, "skill": "maos", "zone": "head", "cost": 0.0041},
	"gancho_pa": {"acc": 0.45, "pow": 0.75, "skill": "maos", "zone": "body", "cost": 0.0034},
	"chute_baixo_troca": {"acc": 0.56, "pow": 0.62, "skill": "chutes", "zone": "legs", "cost": 0.0043},
	"chute_lateral_alto": {"acc": 0.23, "pow": 1.17, "skill": "chutes", "zone": "head", "cost": 0.0071},
	"chute_chicote": {"acc": 0.49, "pow": 0.65, "skill": "chutes", "zone": "body", "cost": 0.0039},
	"joelhada_longa": {"acc": 0.39, "pow": 0.91, "skill": "clinch", "zone": "body", "cost": 0.0047},
	"cotovelada_passo": {"acc": 0.35, "pow": 0.9, "skill": "clinch", "zone": "head", "cost": 0.0042},
	"jab_plexo": {"acc": 0.52, "pow": 0.37, "skill": "maos", "zone": "body", "cost": 0.0026},
	"direto_recuo": {"acc": 0.36, "pow": 0.79, "skill": "maos", "zone": "head", "cost": 0.0032},
	"gancho_costela": {"acc": 0.43, "pow": 0.77, "skill": "maos", "zone": "body", "cost": 0.0035},
	"uppercut_corpo": {"acc": 0.46, "pow": 0.68, "skill": "maos", "zone": "body", "cost": 0.0032},
	"cruzado_pivo": {"acc": 0.34, "pow": 0.87, "skill": "maos", "zone": "head", "cost": 0.0037},
	"chute_diagonal": {"acc": 0.48, "pow": 0.86, "skill": "chutes", "zone": "body", "cost": 0.0049},
	"chute_curto": {"acc": 0.63, "pow": 0.45, "skill": "chutes", "zone": "legs", "cost": 0.0035},
	"chute_escora": {"acc": 0.48, "pow": 0.54, "skill": "chutes", "zone": "body", "cost": 0.0041},
	"joelhada_curta": {"acc": 0.54, "pow": 0.65, "skill": "clinch", "zone": "body", "cost": 0.0032},
	"cotovelada_horizontal": {"acc": 0.37, "pow": 0.96, "skill": "clinch", "zone": "head", "cost": 0.0039},
	"jab_passo": {"acc": 0.47, "pow": 0.44, "skill": "maos", "zone": "head", "cost": 0.0027},
	"jab_ascendente": {"acc": 0.43, "pow": 0.46, "skill": "maos", "zone": "head", "cost": 0.0026},
	"direto_corpo": {"acc": 0.49, "pow": 0.72, "skill": "maos", "zone": "body", "cost": 0.0031},
	"gancho_figado": {"acc": 0.43, "pow": 0.91, "skill": "maos", "zone": "body", "cost": 0.0036},
	"uppercut_frente": {"acc": 0.35, "pow": 0.84, "skill": "maos", "zone": "head", "cost": 0.0033},
	"cruzado_saida": {"acc": 0.36, "pow": 0.83, "skill": "maos", "zone": "head", "cost": 0.0033},
	"soco_curto": {"acc": 0.51, "pow": 0.5, "skill": "maos", "zone": "head", "cost": 0.0024},
	"chute_baixo_frente": {"acc": 0.68, "pow": 0.43, "skill": "chutes", "zone": "legs", "cost": 0.0036},
	"chute_frontal_tras": {"acc": 0.54, "pow": 0.8, "skill": "chutes", "zone": "body", "cost": 0.0049},
	"chute_alto_frente": {"acc": 0.31, "pow": 1.16, "skill": "chutes", "zone": "head", "cost": 0.0055},
	"chute_lateral_perna": {"acc": 0.61, "pow": 0.49, "skill": "chutes", "zone": "legs", "cost": 0.0039},
	"chute_crescente": {"acc": 0.26, "pow": 1.25, "skill": "chutes", "zone": "head", "cost": 0.0061},
	"cotovelada_diagonal": {"acc": 0.34, "pow": 1.05, "skill": "clinch", "zone": "head", "cost": 0.0038},
	"cotovelada_curta": {"acc": 0.4, "pow": 0.81, "skill": "clinch", "zone": "head", "cost": 0.003},
	"joelhada_curva": {"acc": 0.49, "pow": 0.75, "skill": "clinch", "zone": "body", "cost": 0.0038},
	"joelhada_frente": {"acc": 0.51, "pow": 0.66, "skill": "clinch", "zone": "body", "cost": 0.0035},
	"jab": {"acc": 0.50, "pow": 0.32, "skill": "maos", "zone": "head", "cost": 0.0022},
	"direto": {"acc": 0.41, "pow": 0.78, "skill": "maos", "zone": "head", "cost": 0.0030},
	"gancho": {"acc": 0.36, "pow": 0.95, "skill": "maos", "zone": "head", "cost": 0.0034},
	"uppercut": {"acc": 0.33, "pow": 1.0, "skill": "maos", "zone": "head", "cost": 0.0034},
	"overhand": {"acc": 0.29, "pow": 1.2, "skill": "maos", "zone": "head", "cost": 0.0040},
	"chute_baixo": {"acc": 0.68, "pow": 0.55, "skill": "chutes", "zone": "legs", "cost": 0.0040},
	"chute_corpo": {"acc": 0.55, "pow": 0.78, "skill": "chutes", "zone": "body", "cost": 0.0048},
	"chute_alto": {"acc": 0.27, "pow": 1.55, "skill": "chutes", "zone": "head", "cost": 0.0060},
	"chute_frontal": {"acc": 0.50, "pow": 0.5, "skill": "chutes", "zone": "body", "cost": 0.0040},
	"joelhada": {"acc": 0.48, "pow": 0.95, "skill": "clinch", "zone": "body", "cost": 0.0045},
	"cotovelada": {"acc": 0.44, "pow": 0.85, "skill": "clinch", "zone": "head", "cost": 0.0035},
	# Golpes de escola: raros no geral, frequentes em quem vem da arte certa (ver styles.json).
	"chute_panturrilha": {"acc": 0.62, "pow": 0.6, "skill": "chutes", "zone": "legs", "cost": 0.0038},
	"chute_obliquo": {"acc": 0.55, "pow": 0.45, "skill": "chutes", "zone": "legs", "cost": 0.0034},
	"chute_giratorio": {"acc": 0.33, "pow": 1.25, "skill": "chutes", "zone": "body", "cost": 0.0060},
	"chute_rodado": {"acc": 0.18, "pow": 1.8, "skill": "chutes", "zone": "head", "cost": 0.0070},
	"backfist": {"acc": 0.24, "pow": 1.1, "skill": "maos", "zone": "head", "cost": 0.0050},
	"superman": {"acc": 0.30, "pow": 1.0, "skill": "maos", "zone": "head", "cost": 0.0045},
	"joelhada_voadora": {"acc": 0.22, "pow": 1.7, "skill": "clinch", "zone": "head", "cost": 0.0070},
	# Chute lateral (yoko geri do caratê, yop chagi do taekwondo, chassé do savate): sola ou calcanhar
	# na linha da cintura, de lado, para parar quem entra.
	"chute_lateral": {"acc": 0.46, "pow": 0.8, "skill": "chutes", "zone": "body", "cost": 0.0046},
	# Chute machado (kakato otoshi do kyokushin, naeryo chagi do taekwondo): a perna sobe esticada e o
	# calcanhar desce na cabeça.
	"chute_machado": {"acc": 0.17, "pow": 1.55, "skill": "chutes", "zone": "head", "cost": 0.0066},
	# Cotovelada giratória (sok klap do muay thai e do lethwei): gira de costas e a ponta do cotovelo
	# chega na têmpora.
	"cotovelada_giratoria": {"acc": 0.22, "pow": 1.45, "skill": "clinch", "zone": "head", "cost": 0.0058},
	# Cruzado de trás em arco (o gancho da mão de trás): mais lento que o direto, mas desliga.
	"gancho_tras": {"acc": 0.31, "pow": 1.1, "skill": "maos", "zone": "head", "cost": 0.0038},
	# Chute de troca (switch kick): troca a base num pulinho e chuta o fígado com a perna da frente.
	"chute_troca": {"acc": 0.5, "pow": 0.8, "skill": "chutes", "zone": "body", "cost": 0.0050},
	# Chute frontal no rosto (mae geri jodan): raro, mas quando entra apaga.
	"chute_frontal_rosto": {"acc": 0.14, "pow": 1.6, "skill": "chutes", "zone": "head", "cost": 0.0062},
	# Chute brasileiro (o "question mark kick"): arma como chute no corpo e vira por cima na cabeça.
	"chute_pergunta": {"acc": 0.22, "pow": 1.5, "skill": "chutes", "zone": "head", "cost": 0.0062},
	# Chute na parte de dentro da coxa da perna da frente: tira a base de quem está em guarda trocada.
	"chute_interno": {"acc": 0.64, "pow": 0.42, "skill": "chutes", "zone": "legs", "cost": 0.0032},
	# Meia-lua de compasso (capoeira): as mãos quase na lona e o calcanhar girando por cima.
	"chute_meia_lua": {"acc": 0.16, "pow": 1.7, "skill": "chutes", "zone": "head", "cost": 0.0070},
	# Chute voador girando (o 540 do taekwondo): raríssimo, mas quando entra apaga.
	"chute_voador": {"acc": 0.11, "pow": 1.85, "skill": "chutes", "zone": "head", "cost": 0.0080},
	# Cotovelada subindo por dentro da guarda, no clinch e na saída dele (muay thai e lethwei).
	"cotovelada_ascendente": {"acc": 0.4, "pow": 0.95, "skill": "clinch", "zone": "head", "cost": 0.0036},
	# Joelhada na coxa no clinch: não derruba, mas mata a perna e o fôlego.
	"joelhada_coxa": {"acc": 0.62, "pow": 0.4, "skill": "clinch", "zone": "legs", "cost": 0.0030},
	# Chute gancho (ura mawashi geri do caratê, huryeo chagi do taekwondo, o gancho da capoeira): a
	# perna da frente passa ao lado da cabeça e o calcanhar volta puxando na têmpora.
	"chute_gancho": {"acc": 0.2, "pow": 1.5, "skill": "chutes", "zone": "head", "cost": 0.0062},
	# Cotovelada de cima para baixo (sok tong do muay thai): a ponta do cotovelo desce na testa. Corta.
	"cotovelada_descendente": {"acc": 0.36, "pow": 1.0, "skill": "clinch", "zone": "head", "cost": 0.0038},
	# Palmada (o tsuppari do sumô, o teisho do caratê e do kudo): a base da mão aberta no queixo ou
	# no peito. Machuca pouco, mas empurra para trás.
	"palmada": {"acc": 0.47, "pow": 0.45, "skill": "maos", "zone": "head", "cost": 0.0026},
}
const SPINNING := ["chute_giratorio", "chute_rodado", "backfist", "cotovelada_giratoria", "chute_meia_lua", "chute_voador"]
## Chutes que dá para segurar (o chute baixo e o oblíquo não).
const CATCHABLE := ["chute_frontal_passo", "chute_frontal_troca", "chute_lateral_tras", "chute_medio_troca", "chute_medio_pivo", "chute_alto_passo", "chute_pergunta_frente",
	"chute_frontal_salto", "chute_alto_chicote", "chute_medio_saida",
	"chute_joelho_falso", "chute_costela", "chute_pontape", "chute_alto_troca",
	"chute_chicote", "chute_lateral_alto", "chute_diagonal", "chute_escora", "chute_frontal_tras", "chute_alto_frente",
	"chute_corpo", "chute_alto", "chute_frontal", "chute_giratorio", "chute_rodado", "chute_lateral", "chute_troca", "chute_pergunta"]
## Golpes de cotovelo (proibidos onde a regra não deixa).
const ELBOWS := ["cotovelada_cruzada", "cotovelada_subida", "cotovelada_corte",
	"cotovelada_corpo",
	"cotovelada_interna", "cotovelada_recuo",
	"cotovelada_volta", "cotovelada_passo", "cotovelada_horizontal", "cotovelada_diagonal", "cotovelada_curta",
	"cotovelada", "cotovelada_giratoria", "cotovelada_ascendente", "cotovelada_descendente"]
## Peso de cada golpe por distância (0 longa, 1 média, 2 curta).
## 1.52.0: mais perto do MMA de verdade (o jab é o golpe mais usado, o chute baixo e o chute na
## panturrilha aparecem bem mais; o gancho é de meia e curta distância). Ver tools/fight_pace_probe.gd.
const POOL := [
	{"jab_finta": 0.21, "jab_vertical": 0.25, "jab_ombro": 0.17, "direto_esquiva": 0.08,
		"jab_corpo_passo": 0.39, "gancho_gazela": 0.15, "chute_panturrilha_interno": 0.24,
		"chute_baixo_resposta": 0.21, "chute_frontal_salto": 0.12, "chute_alto_chicote": 0.14, "chute_medio_saida": 0.18,
		"direto_troca": 0.1, "direto_plexo": 0.08, "overhand_passo": 0.08, "chute_baixo_passo": 0.19,
		"chute_baixo_externo": 0.16, "chute_panturrilha_troca": 0.12, "chute_frontal_passo": 0.19, "chute_frontal_troca": 0.12,
		"chute_lateral_tras": 0.1, "chute_medio_troca": 0.12, "chute_medio_pivo": 0.11, "chute_alto_passo": 0.07,
		"chute_pergunta_frente": 0.04,
		"jab_peito": 0.31, "jab_angulo": 0.27, "direto_alto": 0.11, "direto_baixo": 0.17,
		"cruzado_salto": 0.09, "chute_baixo_dentro": 0.27, "chute_panturrilha_frente": 0.18, "chute_joelho_falso": 0.09,
		"chute_costela": 0.16, "chute_pontape": 0.23, "chute_alto_troca": 0.07,
		"jab_recuo": 0.34, "direto_passo": 0.23, "gancho_longo": 0.1, "overhand_frente": 0.08, "chute_lateral_passo": 0.13, "chute_redondo_frente": 0.22, "chute_baixo_recuo": 0.17,
		"jab_encontro": 0.36, "direto_cruzado": 0.11, "chute_chicote": 0.28, "chute_lateral_alto": 0.075,
		"chute_baixo_troca": 0.21, "joelhada_longa": 0.08, "jab_plexo": 0.33, "direto_recuo": 0.16, "chute_diagonal": 0.18, "chute_curto": 0.09, "chute_escora": 0.23,
		"jab_passo": 0.64, "jab_ascendente": 0.12, "direto_corpo": 0.23, "chute_baixo_frente": 0.35, "chute_frontal_tras": 0.24, "chute_alto_frente": 0.12, "chute_lateral_perna": 0.13, "chute_crescente": 0.035,
		"jab": 4.4, "direto": 1.6, "chute_baixo": 2.1, "chute_corpo": 1.25, "chute_alto": 0.45, "chute_frontal": 0.9,
		"chute_panturrilha": 1.0, "chute_obliquo": 0.25, "chute_giratorio": 0.1, "chute_rodado": 0.04, "superman": 0.05,
		"chute_lateral": 0.12, "chute_machado": 0.03, "chute_troca": 0.35, "chute_frontal_rosto": 0.03,
		"chute_pergunta": 0.05, "chute_interno": 0.4, "chute_meia_lua": 0.02, "chute_voador": 0.012, "chute_gancho": 0.03, "palmada": 0.02},
	{"jab_finta": 0.19, "jab_vertical": 0.22, "jab_ombro": 0.13, "direto_esquiva": 0.22,
		"jab_corpo_passo": 0.21, "direto_desvio": 0.36, "gancho_gazela": 0.08,
		"uppercut_circular": 0.16, "overhand_curto": 0.13, "chute_panturrilha_interno": 0.32,
		"chute_baixo_resposta": 0.34, "chute_alto_chicote": 0.11, "chute_medio_saida": 0.31,
		"direto_troca": 0.08, "direto_plexo": 0.17, "overhand_passo": 0.12, "gancho_pivo": 0.19,
		"gancho_ombro": 0.11, "uppercut_intercepta": 0.08, "uppercut_curto": 0.04, "cruzado_finta": 0.14,
		"chute_baixo_passo": 0.16, "chute_baixo_externo": 0.25, "chute_panturrilha_troca": 0.16, "chute_frontal_passo": 0.05,
		"chute_frontal_troca": 0.09, "chute_lateral_tras": 0.04, "chute_medio_troca": 0.18, "chute_medio_pivo": 0.17,
		"chute_alto_passo": 0.04, "chute_pergunta_frente": 0.03, "joelhada_entrada": 0.07, "joelhada_tras": 0.03,
		"cotovelada_cruzada": 0.03, "cotovelada_corte": 0.04,
		"jab_peito": 0.15, "jab_angulo": 0.24, "direto_alto": 0.18, "direto_baixo": 0.2,
		"gancho_retorno": 0.21, "gancho_interno": 0.09, "uppercut_saida": 0.12, "uppercut_costela": 0.08,
		"cruzado_salto": 0.06, "chute_baixo_dentro": 0.23, "chute_panturrilha_frente": 0.24, "chute_joelho_falso": 0.08,
		"chute_costela": 0.2, "chute_pontape": 0.12, "chute_alto_troca": 0.09, "joelhada_lateral": 0.04,
		"cotovelada_recuo": 0.04,
		"jab_recuo": 0.24, "direto_passo": 0.17, "gancho_longo": 0.22, "cruzado_corpo": 0.2, "overhand_frente": 0.16, "chute_lateral_passo": 0.05, "chute_redondo_frente": 0.18, "chute_baixo_recuo": 0.22, "joelhada_diagonal": 0.07,
		"jab_encontro": 0.2, "direto_cruzado": 0.22, "gancho_pa": 0.19, "chute_baixo_troca": 0.24, "chute_chicote": 0.17,
		"cotovelada_passo": 0.065, "joelhada_longa": 0.16, "jab_plexo": 0.2, "direto_recuo": 0.25, "gancho_costela": 0.16, "uppercut_corpo": 0.11, "cruzado_pivo": 0.18, "chute_diagonal": 0.19, "chute_curto": 0.3, "chute_escora": 0.09,
		"jab_passo": 0.27, "jab_ascendente": 0.23, "direto_corpo": 0.31, "gancho_figado": 0.19, "uppercut_frente": 0.13, "cruzado_saida": 0.18, "chute_baixo_frente": 0.26, "chute_frontal_tras": 0.08, "chute_alto_frente": 0.09, "chute_lateral_perna": 0.04, "chute_crescente": 0.045,
		"jab": 3.1, "direto": 2.0, "gancho": 1.5, "uppercut": 0.45, "overhand": 0.6, "chute_baixo": 1.35, "chute_corpo": 0.8, "chute_alto": 0.25,
		"chute_panturrilha": 0.85, "chute_obliquo": 0.1, "chute_giratorio": 0.06, "chute_rodado": 0.04, "backfist": 0.05, "superman": 0.05, "joelhada_voadora": 0.04,
		"chute_lateral": 0.06, "chute_machado": 0.03, "gancho_tras": 0.7, "chute_troca": 0.3,
		"chute_pergunta": 0.04, "chute_interno": 0.32, "chute_meia_lua": 0.02, "chute_voador": 0.01, "chute_gancho": 0.025, "palmada": 0.04},
	{"jab_vertical": 0.08, "direto_plexo": 0.04, "gancho_pivo": 0.16, "gancho_ombro": 0.18,
		"uppercut_circular": 0.32, "overhand_curto": 0.24, "joelhada_puxada": 0.23, "cotovelada_corpo": 0.16,
		"uppercut_intercepta": 0.2, "uppercut_curto": 0.24, "cruzado_finta": 0.07, "joelhada_entrada": 0.14,
		"joelhada_tras": 0.24, "joelhada_coxa_interna": 0.17, "cotovelada_cruzada": 0.17, "cotovelada_subida": 0.14,
		"cotovelada_corte": 0.15,
		"gancho_retorno": 0.2, "gancho_interno": 0.27, "uppercut_saida": 0.25, "uppercut_costela": 0.18,
		"joelhada_coxa_frente": 0.19, "joelhada_lateral": 0.21, "cotovelada_interna": 0.18, "cotovelada_recuo": 0.13,
		"soco_cintura": 0.21,
		"cruzado_corpo": 0.27, "joelhada_diagonal": 0.22, "cotovelada_volta": 0.15,
		"gancho_pa": 0.26, "cotovelada_passo": 0.16, "gancho_costela": 0.24, "uppercut_corpo": 0.21, "cruzado_pivo": 0.11, "chute_curto": 0.13, "joelhada_curta": 0.19, "cotovelada_horizontal": 0.16,
		"jab_ascendente": 0.08, "gancho_figado": 0.29, "uppercut_frente": 0.26, "cruzado_saida": 0.14, "soco_curto": 0.38, "cotovelada_diagonal": 0.13, "cotovelada_curta": 0.15, "joelhada_curva": 0.19, "joelhada_frente": 0.21,
		"gancho": 2.1, "uppercut": 1.5, "direto": 1.0, "jab": 0.9, "joelhada": 0.9, "cotovelada": 0.4, "cotovelada_giratoria": 0.05, "gancho_tras": 1.1,
		"cotovelada_ascendente": 0.3, "joelhada_coxa": 0.2, "cotovelada_descendente": 0.16, "palmada": 0.05},
]
## Combinações de academia: depois de cada golpe, o que costuma vir em seguida (peso que multiplica
## o do repertório). O jab abre o direto, o direto chama o gancho, o gancho de esquerda termina no
## chute baixo (a escola holandesa) e o chute raramente é seguido de mais nada. O que não está na
## lista ainda pode sair, com peso baixo.
const FOLLOW := {
	"jab_corpo_passo": {"direto_alto": 3.3, "gancho_gazela": 2.4, "chute_alto_chicote": 2.1},
	"direto_desvio": {"gancho": 2.5, "chute_medio_saida": 2.2},
	"gancho_gazela": {"direto": 2.9, "jab_recuo": 1.6},
	"uppercut_circular": {"gancho_tras": 2.6, "overhand_curto": 2.1},
	"overhand_curto": {"gancho_figado": 2.4, "uppercut_circular": 1.8},
	"chute_panturrilha_interno": {"direto_passo": 2.8, "jab": 1.3},
	"chute_baixo_resposta": {"jab_recuo": 2.2, "jab": 1.4},
	"chute_frontal_salto": {"jab": 1.8, "jab_recuo": 1.4},
	"chute_alto_chicote": {"direto": 2.4, "jab_recuo": 1.6},
	"chute_medio_saida": {"jab_recuo": 2.7, "direto_recuo": 1.3},
	"joelhada_puxada": {"cotovelada_curta": 2.3, "soco_curto": 1.9},
	"cotovelada_corpo": {"uppercut_frente": 2.4, "joelhada_curta": 1.8},
	"jab_finta": {"direto_esquiva": 2.55, "chute_baixo_passo": 1.7},
	"jab_vertical": {"direto_troca": 2.55, "cruzado_saida": 1.7},
	"jab_ombro": {"direto_alto": 2.55, "chute_panturrilha_troca": 1.7},
	"direto_esquiva": {"gancho_pivo": 2.55, "chute_medio_troca": 1.7},
	"direto_troca": {"gancho_tras": 2.55, "chute_baixo_externo": 1.7},
	"direto_plexo": {"gancho_pivo": 2.55, "jab_angulo": 1.7},
	"overhand_passo": {"gancho_figado": 2.55, "jab_recuo": 1.7},
	"gancho_pivo": {"direto_passo": 2.55, "chute_baixo_externo": 1.7},
	"gancho_ombro": {"uppercut_frente": 2.55, "jab_peito": 1.7},
	"uppercut_intercepta": {"gancho_pivo": 2.55, "jab_vertical": 1.7},
	"uppercut_curto": {"soco_cintura": 2.55, "gancho_ombro": 1.7},
	"cruzado_finta": {"direto_plexo": 2.55, "chute_costela": 1.7},
	"chute_baixo_passo": {"jab_vertical": 2.55, "direto_recuo": 1.7},
	"chute_baixo_externo": {"jab_finta": 2.55, "gancho": 1.7},
	"chute_panturrilha_troca": {"direto_passo": 2.55, "jab_vertical": 1.7},
	"chute_frontal_passo": {"jab_angulo": 2.55, "direto_passo": 1.7},
	"chute_frontal_troca": {"jab_recuo": 2.55, "gancho_longo": 1.7},
	"chute_lateral_tras": {"jab_recuo": 2.55, "jab_ombro": 1.7},
	"chute_medio_troca": {"direto_esquiva": 2.55, "jab_recuo": 1.7},
	"chute_medio_pivo": {"gancho_pivo": 2.55, "jab_vertical": 1.7},
	"chute_alto_passo": {"jab_recuo": 2.55, "gancho_retorno": 1.7},
	"chute_pergunta_frente": {"direto_recuo": 2.55, "jab_vertical": 1.7},
	"joelhada_entrada": {"cotovelada_cruzada": 2.55, "soco_cintura": 1.7},
	"joelhada_tras": {"cotovelada_subida": 2.55, "gancho_figado": 1.7},
	"joelhada_coxa_interna": {"joelhada_frente": 2.55, "gancho_interno": 1.7},
	"cotovelada_cruzada": {"gancho_interno": 2.55, "joelhada_entrada": 1.7},
	"cotovelada_subida": {"joelhada_tras": 2.55, "gancho_ombro": 1.7},
	"cotovelada_corte": {"joelhada_tras": 2.55, "soco_cintura": 1.7},
	"jab_peito": {"direto_alto": 2.65, "jab": 1.4},
	"jab_angulo": {"chute_baixo_dentro": 2.65, "jab": 1.4},
	"direto_alto": {"gancho_costela": 2.65, "jab": 1.4},
	"direto_baixo": {"gancho_retorno": 2.65, "jab": 1.4},
	"gancho_retorno": {"direto": 2.65, "jab": 1.4},
	"gancho_interno": {"cotovelada_interna": 2.65, "jab": 1.4},
	"uppercut_saida": {"gancho": 2.65, "jab": 1.4},
	"uppercut_costela": {"cruzado_saida": 2.65, "jab": 1.4},
	"cruzado_salto": {"direto": 2.65, "jab": 1.4},
	"chute_baixo_dentro": {"direto": 2.65, "jab": 1.4},
	"chute_panturrilha_frente": {"direto_passo": 2.65, "jab": 1.4},
	"chute_joelho_falso": {"jab": 2.65, "direto": 1.4},
	"chute_costela": {"jab_recuo": 2.65, "jab": 1.4},
	"chute_pontape": {"jab_angulo": 2.65, "jab": 1.4},
	"chute_alto_troca": {"direto": 2.65, "jab": 1.4},
	"joelhada_coxa_frente": {"gancho_interno": 2.65, "jab": 1.4},
	"joelhada_lateral": {"cotovelada_interna": 2.65, "jab": 1.4},
	"cotovelada_interna": {"gancho_interno": 2.65, "jab": 1.4},
	"cotovelada_recuo": {"jab_recuo": 2.65, "jab": 1.4},
	"soco_cintura": {"uppercut_saida": 2.65, "jab": 1.4},
	"jab_recuo": {"direto_passo": 2.4},
	"direto_passo": {"gancho_longo": 2.4},
	"gancho_longo": {"cruzado_corpo": 2.4},
	"cruzado_corpo": {"gancho": 2.4},
	"overhand_frente": {"direto": 2.4},
	"chute_lateral_passo": {"jab_recuo": 2.4},
	"chute_redondo_frente": {"direto": 2.4},
	"chute_baixo_recuo": {"jab": 2.4},
	"joelhada_diagonal": {"cotovelada_volta": 2.4},
	"cotovelada_volta": {"joelhada_curta": 2.4},
	"jab_encontro": {"direto_cruzado": 2.6, "chute_baixo_troca": 2.1},
	"direto_cruzado": {"gancho_pa": 2.4, "jab": 1.6},
	"gancho_pa": {"cotovelada_passo": 2.3, "gancho_tras": 1.8},
	"chute_baixo_troca": {"direto": 2.2},
	"chute_chicote": {"jab_encontro": 2.1, "chute_lateral_alto": 2.4},
	"chute_lateral_alto": {"jab": 2.0},
	"joelhada_longa": {"gancho": 1.9},
	"cotovelada_passo": {"joelhada_curta": 2.4},
	"jab_plexo": {"direto": 2.1, "chute_alto": 1.8},
	"direto_recuo": {"jab_passo": 2.4},
	"gancho_costela": {"uppercut_frente": 2.6, "jab": 1.5},
	"uppercut_corpo": {"gancho_tras": 2.3},
	"cruzado_pivo": {"direto_recuo": 2.6},
	"chute_diagonal": {"jab": 1.7},
	"chute_curto": {"direto": 1.8},
	"chute_escora": {"jab_plexo": 2.3},
	"joelhada_curta": {"cotovelada_horizontal": 2.1},
	"cotovelada_horizontal": {"joelhada_curta": 2.1},
	"jab_passo": {"direto": 2.2, "gancho_figado": 1.3},
	"jab_ascendente": {"direto_corpo": 2.2, "direto": 1.3},
	"direto_corpo": {"cruzado_saida": 2.2, "gancho": 1.3},
	"gancho_figado": {"gancho_tras": 2.2, "uppercut": 1.3},
	"uppercut_frente": {"direto": 2.2, "gancho_tras": 1.3},
	"cruzado_saida": {"direto": 2.2, "chute_baixo": 1.3},
	"soco_curto": {"uppercut_frente": 2.2, "joelhada_frente": 1.3},
	"chute_baixo_frente": {"direto": 2.2, "jab": 1.3},
	"chute_frontal_tras": {"jab": 2.2},
	"chute_alto_frente": {"direto": 2.2},
	"chute_lateral_perna": {"jab_passo": 2.2},
	"chute_crescente": {"gancho": 2.2},
	"cotovelada_diagonal": {"joelhada_frente": 2.2},
	"cotovelada_curta": {"soco_curto": 2.2, "joelhada": 1.3},
	"joelhada_curva": {"cotovelada_curta": 2.2},
	"joelhada_frente": {"cotovelada_diagonal": 2.2},
	"jab": {"direto": 3.2, "jab": 1.7, "gancho": 0.9, "chute_baixo": 0.9, "chute_corpo": 0.6, "uppercut": 0.4, "overhand": 0.7, "chute_panturrilha": 0.8},
	"direto": {"gancho": 2.5, "chute_baixo": 1.9, "uppercut": 0.9, "jab": 0.6, "chute_corpo": 0.9, "chute_alto": 0.5},
	"gancho": {"direto": 1.8, "chute_baixo": 2.2, "uppercut": 1.2, "gancho": 0.6, "chute_corpo": 0.5, "gancho_tras": 1.4},
	"gancho_tras": {"gancho": 2.2, "chute_baixo": 1.4, "uppercut": 0.8},
	"chute_troca": {"direto": 1.2, "jab": 0.8},
	"chute_interno": {"direto": 1.2, "jab": 0.8, "chute_baixo": 0.8},
	"joelhada_coxa": {"cotovelada": 1.2, "joelhada": 1.4, "cotovelada_ascendente": 1.0},
	"cotovelada_ascendente": {"joelhada": 1.4, "cotovelada": 1.0},
	"uppercut": {"gancho": 2.6, "direto": 1.0, "joelhada": 0.8},
	"overhand": {"gancho": 1.2, "uppercut": 1.0},
	"chute_baixo": {"direto": 1.0, "jab": 0.6, "chute_baixo": 0.5},
	"chute_panturrilha": {"direto": 1.0, "jab": 0.8},
	"chute_frontal": {"direto": 1.0, "jab": 0.8, "chute_baixo": 0.6},
	"joelhada": {"cotovelada": 1.6, "gancho": 1.0, "joelhada": 1.4},
	"cotovelada": {"joelhada": 1.4, "cotovelada": 0.8, "uppercut": 1.0, "cotovelada_giratoria": 0.6},
	"chute_lateral": {"jab": 0.8, "direto": 0.8, "chute_lateral": 0.5},
	"cotovelada_giratoria": {"joelhada": 1.0, "gancho": 0.8},
}
const FOLLOW_OTHER := 0.3
## Tabelas dos planos (eram listas montadas a cada lance).
const RATE_RITMO := [0.55, 0.85, 1.15]
const RATE_POSTURA := [0.78, 1.0, 1.28]
const DRAIN_RITMO := [0.55, 0.85, 1.2]
const DRAIN_POSTURA := [0.85, 1.0, 1.18]
const TD_INTENT := [0.028, 0.055, 0.17]
const TD_INTENT_PLAYED := [0.0, 0.05, 0.17]
const TD_DIST := [0.6, 1.0, 1.4]
## Marcas de `_strike_table`: o que depende do lance.
const SK_KICK := 1
const SK_CLINCH := 2
const SK_SPIN := 4
const SK_POWER := 8
const SK_MEASURE := 16
const SK_SITUATIONAL := 32
const FAMILY_SHIFT := 6

## Estrangulamentos: quem não bate apaga (finalização técnica). O resto é chave de articulação:
## quem não bate sai machucado.
const CHOKES := ["mata_leao", "triangulo", "guilhotina", "katagatame", "darce", "anaconda", "norte_sul", "ezekiel"]
## Encadeamento no chão: a defesa de uma finalização abre a próxima (a chave de braço que vira
## triângulo, a guilhotina que vira d'arce, a chave de calcanhar que troca para a de joelho).
const SUB_CHAIN := {
	"chave_braco": ["triangulo", "omoplata", "americana"],
	"triangulo": ["chave_braco", "omoplata"],
	"omoplata": ["chave_braco", "triangulo"],
	"kimura": ["chave_braco", "americana", "triangulo"],
	"americana": ["kimura", "chave_braco"],
	"katagatame": ["chave_braco", "americana", "darce"],
	"guilhotina": ["darce", "anaconda", "triangulo"],
	"darce": ["anaconda", "guilhotina", "norte_sul"],
	"anaconda": ["darce", "guilhotina"],
	"mata_leao": ["neck_crank", "twister"],
	"neck_crank": ["mata_leao"],
	"twister": ["mata_leao"],
	"ezekiel": ["chave_braco", "americana"],
	"norte_sul": ["kimura", "darce"],
	"chave_calcanhar": ["chave_joelho", "botinha"],
	"chave_joelho": ["chave_calcanhar", "botinha"],
	"botinha": ["chave_calcanhar", "chave_joelho"],
}
## Golpes que mais incham o rosto (o olho fecha): gancho, cruzado, cotovelo, joelhada na cabeça.
const SWELLERS := ["overhand_passo", "gancho_ombro", "uppercut_intercepta", "cotovelada_cruzada", "cotovelada_subida", "cotovelada_corte",
	"cotovelada_volta", "gancho_longo", "overhand_frente", "direto_cruzado", "cotovelada_passo", "uppercut_frente", "cruzado_saida", "cotovelada_diagonal", "cotovelada_curta",
	"gancho", "gancho_tras", "overhand", "cotovelada", "cotovelada_giratoria", "cotovelada_ascendente", "cotovelada_descendente", "joelhada", "uppercut", "backfist"]

const GROUND_ORDER := ["guarda", "meia", "lateral", "montada"]
const GPOS_NAME := {"guarda": "guarda", "meia": "meia-guarda", "lateral": "cem quilos", "montada": "montada", "costas": "pegada nas costas"}
## Como cada um fica depois da queda ({a} = quem derrubou, {b} = quem caiu).
const GPOS_IN := {"guarda": "{b} cai e fecha a guarda.", "meia": "{b} cai na meia-guarda.", "lateral": "{a} cai direto nos cem quilos.",
	"montada": "{a} já cai montado.", "costas": "{a} cai pegando as costas de {b}."}

var f: Array[Fighter] = [] # [vermelho, azul]
var rounds: int = 3
var title := false
var plans: Array = [{}, {}]
## Tendências de cada lado (FightTells) e o que os planos tiram delas, somado aos atributos.
var tells: Array = [[], []]
var tell_mods: Array = [{}, {}]
var narrate := true
var commentary_rng := RandomNumberGenerator.new()
var rng: RandomNumberGenerator
var round_no := 0
var t := 0.0
var finished := false
var result: Dictionary = {}
var s: Array = [] # estado de cada lado
var pos := "solto" # solto | clinch | chao
var dist := 1
var cage := false
## Vantagem construída em contato, entre -1 (perde a base) e 1 (estabilizado).
var tie_edge := 0.0
var pin_edge := 0.0
var _pin_owner := -1
var _pin_position := ""
var _clinch_margin := 0.0
var tie_owner := -1 # Quem ganhou a pegada conserva o controle até a inversão ou saída.
var top := -1
var gpos := ""
## Variação da posição do chão (borboleta, joelho na barriga, tartaruga...) e quem estava por cima quando ela começou.
var ground_hold := ""
var hold_top := -1
const Holds := preload("res://scripts/systems/ground_holds.gd")
var judges: Array = []
## Semente da comissão: a percepção de cada juiz em cada round sai dela, sem gastar o sorteio da luta.
var _judge_seed := 0
var ref_stop := 1.0
var cards: Array = [[], [], []]
## Mundo real (KSW): quem perdeu o peso começa o 1º round com 1 ponto a menos.
var miss_point := [0, 0]
var round_stats: Array = []
var round_damage: Array = []
## Acertos a cada 30 s, mais o tempo em cada fase. Só para lutas com relatório.
var timeline: Array = []
var _track_time := false
var _prev_hits := [0, 0]
var events: Array = []
## Lances para a luta animada (2D/3D): um por ação, com o estado da luta. Só com `narrate`.
## {r, t, type, side, pos, g (posição no chão), top, cage, dist, ...dados do lance}
## Tipos: round, estudo, golpe {k, z, hit, dmg, ctr, tecnica?}, balanca, kd, clinch {plum}, solta, queda {td, ok},
## puxa_guarda, segura_chute {ok}, pega_pescoco {sub}, gnp {hit, dmg}, passa, levanta, mat_return,
## raspa, repoe, fin {sub, lock}, escapa {sub}, fim {m}, fim_round. Não gasta sorteio: o resultado
## é o mesmo com ou sem animação.
var beats: Array = []
const Reel := preload("res://scripts/systems/fight_reel.gd")
var reel: Reel
var ko_factor := 1.0
var sub_factor := 1.0
var incidents: Incidents
## Qualidade do córner de cada lado (Corner.quality) e quem decide a toalha: no lado do jogador o
## motor nunca desiste por ele.
var corner_q: Array = [{}, {}]
var own_towel := [false, false]
var mods: Array = [{}, {}]
var _round_events: Array = []
var ground_idle := 0.0
var ground_warned := false
## Segundos de clinch sem trabalho. O árbitro separa quando passa da paciência dele.
var clinch_idle := 0.0
var round_live := false
var _last_strike := ""
var _last_defense := ""
var _reply_from := ""
# Espaço que quem está por baixo abriu com o quadril sem completar a fuga.
# Só vale enquanto a dupla continuar na mesma posição.
var _hip_space := 0.0
## Memória de cada lado nesta luta. Guarda a leitura defensiva da sequência
## completa e o quanto o antebraço ainda consegue sustentar uma pegada.
## A equipe estima a luta com os fatos visíveis do assalto, sem ler cartões.
var corner_balance := [0, 0]
var corner_margin := [0.0, 0.0]
var _observed := [0.0, 0.0]
## Risco que cada lado aceita no fim. Positivo para caçar o desfecho,
## negativo para administrar. A mesma leitura vale para toda a troca.
var _late_risk: Array[float] = [0.0, 0.0]
var _level_threat := [0.0, 0.0]
var _entries: Array = [{}, {}]

## Tendências relativas de iniciativa, busca de quedas e avanço. O plano
## ainda decide se há entrada e a distância que cada atleta procura.
const STYLE_TEMPO := {
	"pressao": Vector3(1.07, 0.39, 1.17),
	"contragolpe": Vector3(0.95, 0.35, 0.84),
	"nocauteador": Vector3(0.96, 0.33, 1.04),
	"distancia": Vector3(1.02, 0.30, 0.83),
	"sprawl": Vector3(1.03, 0.26, 0.97),
	"wrestleboxe": Vector3(1.00, 0.61, 1.09),
	"grade": Vector3(0.99, 0.56, 1.15),
	"pressao_chao": Vector3(0.93, 0.62, 1.13),
	"controle": Vector3(0.91, 0.64, 1.11),
	"finalizador": Vector3(0.94, 0.72, 1.04),
	"brigador": Vector3(1.06, 0.33, 1.14),
	"completo": Vector3(1.00, 0.49, 1.00),
}
var _style: Array[Vector3] = [Vector3.ONE, Vector3.ONE]
## Quanto cada tipo solta por minuto e onde mira, medidos no UFC (docs/COMPORTAMENTO_REAL.md):
## volume, cabeça, corpo, perna. O atleta real usa os números dele (RealRep) no lugar do volume.
const STYLE_WORK := {
	"pressao": Vector4(0.73, 1.00, 1.00, 0.72),
	"contragolpe": Vector4(0.33, 0.95, 1.05, 5.00),
	"nocauteador": Vector4(0.70, 0.95, 1.05, 2.80),
	"distancia": Vector4(0.78, 0.85, 1.60, 0.98),
	"sprawl": Vector4(0.68, 1.00, 0.95, 0.62),
	"wrestleboxe": Vector4(1.03, 1.00, 0.92, 0.92),
	"grade": Vector4(0.88, 1.08, 0.68, 1.40),
	"pressao_chao": Vector4(0.74, 1.00, 0.80, 1.90),
	"controle": Vector4(1.22, 1.00, 1.00, 1.10),
	"finalizador": Vector4(1.05, 1.00, 1.00, 0.62),
	"brigador": Vector4(0.88, 1.00, 1.00, 0.85),
	"completo": Vector4(0.66, 1.00, 1.08, 0.55),
}
var _work: Array[Vector4] = [Vector4.ONE, Vector4.ONE]
## Procura de queda por tipo na luta simulada (a jogada usa a coluna do meio de STYLE_TEMPO).
const STYLE_SHOTS := {"pressao": 0.30, "contragolpe": 1.00, "nocauteador": 0.80, "distancia": 0.84, "sprawl": 0.55, "wrestleboxe": 0.90,
	"grade": 0.56, "pressao_chao": 0.78, "controle": 0.72, "finalizador": 0.90, "brigador": 0.42, "completo": 0.84}
var _shots := [0.5, 0.5]
## Quanto o outro escapa de baixo de cada tipo. Quem busca o pescoço prende quem está embaixo (ninguém levanta
## defendendo o pescoço), e o completo e o contragolpista do UFC seguram mais do que o motor dava.
const STYLE_SLIP := {"finalizador": 0.40, "contragolpe": 0.55, "completo": 0.60, "distancia": 0.55, "nocauteador": 0.60, "pressao_chao": 0.75, "controle": 1.25, "wrestleboxe": 1.10}
var _slip := [1.0, 1.0]
## Forma da noite e forma de cada round, em pontos de atributo.
const FORM_NIGHT := 5.6
const FORM_ROUND := 6.4
## A luta jogada não varia por round: a noite inteira vale 7,6 pontos, como antes.
const FORM_PLAYED := 7.6 / FORM_NIGHT - 1.0
var _form := [0.0, 0.0]
var _swing := [0.0, 0.0]
## O elenco de verdade traz a mão e as marcas medidas nas lutas dele, mais fortes que as sorteadas. Com a mesma conta ele
## ia à decisão em uma luta de cada quatro, e no UFC é quase metade. Golpe por peso e tentativa de finalização da dupla.
const REAL_HIT := {"M57": 0.903, "M61": 0.882, "M66": 0.856, "M70": 0.867, "M77": 0.834, "M84": 0.863, "M93": 0.847, "M120": 0.827, "F52": 0.967, "F57": 0.953, "F61": 0.939, "F66": 0.929}
const REAL_SUB := 0.60
var _hit_sim := 1.0
## Longe da elite a luta acaba mais cedo: defesa, queixo e fôlego são piores dos dois lados. Em 9.983 lutas reais fora do UFC
## foram 36% de nocautes, 27% de finalizações e 36% de decisões (data/world/lutas_ligas.json). O motor fazia o contrário, porque
## dano e precisão crescem com o nível: no nível 45, 19% de nocautes e 70% de decisões. Só na luta simulada, e só para quem não
## tem números do UFC: [nível médio da dupla, golpe por peso, procura da finalização, chance de fechar o golpe].
const ROUGH := [[42.0, 1.25, 2.4, 1.9], [50.0, 1.14, 2.1, 1.6], [60.0, 1.05, 1.5, 1.25], [70.0, 1.03, 1.0, 1.05], [80.0, 0.95, 0.85, 0.95], [88.0, 0.92, 0.8, 0.95]]
var _lock_sim := 1.0
## Em luta desigual o melhor leva para o chão e finalizava quase sempre: 27% com 12 a 20 pontos de diferença, contra 16% em luta
## parelha. Na vida real a diferença de força quase não muda como a luta acaba (24 mil lutas, 16% a 20% de finalizações), e sem
## isto as finalizações do mundo subiam ano a ano, conforme os níveis se espalhavam.
const MISMATCH := 0.5
## Noite de vitrine (Contender Series): ninguém tem contrato, e só quem acaba a luta sai seguro dele. Nas 149 lutas das temporadas
## 8, 9 e 10 foram 53% de nocautes, 15% de finalizações e 32% de decisões, com 64%, 25% e 12% dos fins em cada round. Golpe e procura
## da finalização, e o risco de cada round, só na luta simulada.
const VITRINE := Vector2(1.31, 0.92)
const VITRINE_ROUND := [1.5, 1.0, 0.8]
var _vitrine := false
var _mass_recovery := 0.0
## Ajuste fino do nocaute por categoria, só no motor (o "ko" de mma.json também molda a potência
## dos lutadores gerados): o meio-pesado nocauteia quase tanto quanto o pesado (45% contra 47% no
## UFC) e as mulheres do mosca ao pena nocauteiam menos do que o motor dava. Ver
## tools/sim_realism_probe.gd.
const KO_TUNE := {"M93": 1.03, "F57": 0.93, "F61": 0.96, "F66": 0.93}
## O que a luta simulada muda por cima disso, peso a peso.
const KO_SIM := {"M57": 1.081, "M61": 1.092, "M66": 1.056, "M70": 1.035, "M77": 1.025, "M84": 1.010, "M93": 0.994, "M120": 1.004, "F52": 1.035, "F57": 1.035, "F61": 1.075, "F66": 1.050}
## Volume de quedas pela massa da dupla: no UFC o peso-mosca tenta 7,5 quedas por luta e o pesado
## 3,7 (cada mergulho custa mais caro em quem carrega 110 kg). Sem isso o pesado tentava tanto
## quanto o mosca e todo mundo tentava o dobro do MMA de verdade.
var _shot_scale := 1.0
const SHOT_VOLUME := 0.38
const SHOT_SIM := 0.83
var _shot_sim := SHOT_SIM
## Finalização tentada: no UFC sai perto de uma tentativa por luta no mosca e meia no pesado, e
## quase uma em quatro vira finalização. O motor tentava o dobro e acertava a metade.
const SUB_VOLUME := 0.145
var _sub_volume := SUB_VOLUME
## Entradas emendadas (golpe que esconde a queda, segunda tentativa): também contam como tentativa
## no UFC, onde a média fica em 5,6 por luta somando os dois lados.
const LINK_VOLUME := 0.44
## Quanto do golpe chega ao outro em pé e no chão. Baixou junto com o gasto de fôlego: com o tanque
## cheio por mais tempo, a mão continua pesada nos rounds do fim.
const HIT_FORCE := 0.74
const MAT_FORCE := 0.48
## Quanto a iniciativa fica com quem tem mais ritmo (1 = na proporção do ritmo). Quem apanha também
## responde: no UFC um lado quase nunca tenta mais que o dobro do outro.
const RATE_SHARE := 0.35
## Quanto a soma das vantagens rende cada vez menos na precisão em pé.
const ACC_SOFT_UP := 1.5
const ACC_SOFT_DOWN := 9.0
## Quantas vezes quem quer colar consegue abraçar.
const TIE_VOLUME := 0.56
var _tie_volume := TIE_VOLUME
## Quanto do tempo prensando na grade vale como controle na contagem do UFC.
const FENCE_CTRL := 0.5
## Postura mínima, por cima, para o golpe contar como significativo.
const SIG_POSTURE := 0.52
## Quanto a embaralhada tira alguém de baixo, a cada trecho.
const ESCAPE := 0.39
## Nível dos dois, medido a partir de 62 pontos: no topo todo mundo sabe absorver, clinchar e tirar o
## pescoço, então a mesma mão machuca menos e o mesmo encaixe fecha menos. Embaixo é o contrário, como
## no circuito regional. Sem isto, o mundo que amadurece perde as decisões ano a ano (decade_gate).
const CLASS_HIT := 0.04
const CLASS_SUB := 0.25
## Chance de o encaixe fechar antes de contar técnica, cansaço e posição.
const LOCK := 0.36
## Perigo da finalização por round: no UFC o primeiro e o segundo são parecidos e o terceiro cai pela metade.
const SUB_DANGER := [2.30, 1.30, 0.65, 0.55, 0.50]
## Golpes que acham o fígado e os limiares do corpo e da perna que cedem.
## Por onde cada queda entra, para escolher a defesa.
const TD_FAMILY := {"duas_pernas": "pernas", "baiana": "pernas", "single": "perna", "single_baixa": "perna", "ankle_pick": "perna",
	"quadril": "arremesso", "seoi": "arremesso", "uchi_mata": "arremesso", "harai": "arremesso"}
## Chutes redondos no corpo, em que a canela encontra o joelho ou o cotovelo de quem defende.
const SHIN_KICKS := ["chute_corpo", "chute_costela", "chute_figado", "chute_curto", "chute_diagonal", "chute_troca", "chute_medio_troca", "chute_medio_pivo", "chute_medio_saida"]
const LIVER := ["gancho_figado", "gancho_corpo", "gancho_costela", "chute_corpo", "chute_figado", "chute_costela", "joelhada"]
const FOLD_AT := 1.60
const FOLD_K := 0.22
const LEG_AT := 1.0
## Fôlego de luta de verdade: no UFC o atleta médio solta mais golpes no terceiro round do que no
## primeiro (43 contra 39 tentativas por lado), porque estuda no começo e mira mais a cabeça no
## fim. O motor esvaziava o tanque no segundo round e o volume caía 30%. Aqui o gasto é menor, o
## minuto de banco devolve menos e o cardio separa mais quem chega inteiro de quem se arrasta.
const TANK := Vector3(0.08, 0.25, 0.13)
## Na luta jogada o fôlego continua na medida de quem está com o controle na mão.
const TANK_PLAYED := Vector3(0.10, 0.42, 0.17)
## Quem treina para cinco rounds dosa desde o primeiro: no UFC o quarto e o quinto têm tanto golpe quanto o segundo.
const TANK_FIVE := Vector3(0.90, 0.84, 1.10)
var _tank_sim := TANK
## Ritmo do assalto: o primeiro tem estudo, os seguintes têm urgência.
const ROUND_PACE := [0.90, 1.08, 1.19, 1.38, 1.46]
const ROUND_PACE_PLAYED := [0.85, 1.02, 1.15, 1.22, 1.28]
## Peso de cada alvo por assalto: o corpo e a perna abrem a luta, a cabeça decide.
const ROUND_AIM := [
	{"head": 1.70, "body": 0.30, "legs": 2.20},
	{"head": 2.60, "body": 0.27, "legs": 1.97},
	{"head": 3.60, "body": 0.26, "legs": 1.84},
	{"head": 3.60, "body": 0.26, "legs": 1.63},
	{"head": 3.60, "body": 0.26, "legs": 1.43}]
const ROUND_AIM_PLAYED := [
	{"head": 1.70, "body": 0.36, "legs": 1.30},
	{"head": 2.60, "body": 0.33, "legs": 1.15},
	{"head": 3.60, "body": 0.31, "legs": 1.05},
	{"head": 3.60, "body": 0.31, "legs": 1.05},
	{"head": 3.60, "body": 0.31, "legs": 1.05}]
# Memória do atacante, antes de escolher o próximo golpe ou a entrada.
var _denied: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Quantas vezes o defensor já viu o golpe que está chegando.
var _seen_kick := 0
## Castigo que a defesa bem colocada deixa na perna de quem chutou, no choque mais limpo.
const CHECK_LEG := 0.062
var _counter_risk := [0.0, 0.0]
var _stuffed := [0.0, 0.0]

var _counters := [[], []]
var _secondary := [[], []]
var _patterns: Array = [{}, {}]
var _grip_load := [0.0, 0.0]
var _unstable := [0.0, 0.0]
var _contact := Vector3.ZERO # impulso, recuo, desequilíbrio do alvo
var _impact_kind := "miss"
# Ritmo próprio dentro da escola. São campos da luta, sem mutar o perfil
# compartilhado do atleta quando a simulação roda em outra thread.
var _rhythm := [Vector3.ZERO, Vector3.ZERO]
## Golpe da vez dentro de uma combinação (0, 1, 2...; -1 fora dela) e se a combinação é a da escola:
## vão no lance para o palco emendar um golpe no outro sem voltar à guarda.
var _combo_i := -1
var _combo_school := false
var space := 0.0 # centro da dupla, -1 a 1; a grade limita o recuo
var movement := "circular"
## Lado da saída visto da câmera e vantagem de quem achou o ângulo.
## O sinal da vantagem indica o canto, nunca a orientação da câmera.
var lane := 0.0
var angle_edge := 0.0
var _lane_goal := 0.0
var _lane_speed := 0.0
var _next_pivot := 0.0
var _rust := [0.0, 0.0]
var _thin_air := [0.0, 0.0]
var mover := 0
var _last_feint_comment := -99.0
## Repertório de cada lado (Styles.profile): golpes, quedas, finalizações e marcas da escola.
var prof: Array = [{}, {}]
## Caches da luta (o motor pede atributo e marca de estilo milhares de vezes por luta): a parte
## fixa de `_at` (atributo + forma do dia + o que a leitura tira) e as marcas do estilo de cada lado.
## `_base` zera quando os planos são relidos (`_reread`) e quando a forma do dia entra.
var _base: Array = [{}, {}]
var _trait: Array = [{}, {}]
## Cadência do atleta real na luta jogada (RealRep); 1 para os demais.
var _pace: Array = [1.0, 1.0]
## Na luta simulada: quanto ele bate acima ou abaixo da média do tipo dele.
var _own: Array = [1.0, 1.0]
## O jeito de cada um contra a média do tipo (Conduta.factors). Só a luta simulada usa; o rival da jogada lê Conduta por si.
var _habit: Array = [{}, {}]
var _sk: Array = [{}, {}]
## Golpe da casa de cada lado (ver Signature): sai mais e acerta um pouco mais.
var sigs: Array = ["", ""]
## Regras da organização (ver Promotions): ringue ou gaiola, cotoveladas, joelhada no chão e
## julgamento por round ou pela luta inteira.
var rules: Dictionary = {}
var night_mass := [0.0, 0.0]
var _mass_edge := 0.0
## Tamanho da dupla (1 = 1,80 m): quem é menor troca mais perto.
var _frame_scale := 1.0
## Precisão a mais pela massa da dupla.
var _aim := 0.0
## Espera entre as trocas. No UFC a mulher solta mais golpes por minuto que o homem do mesmo porte.
var _tempo := 1.7
var _span_edge := 0.0
var _height_edge := 0.0
var ring := false
## Jeito de cada um (Persona.profile): ousadia e sangue-frio pesam nas decisões dentro da luta.
var pers: Array = [{}, {}]
## Calor da rivalidade entre os dois (0 a 1, da pesagem).
var grudge := 0.0
const GRUDGE_OPEN := [
	"Sem toque de luvas: %s e %s se encaram até o árbitro mandar lutar.",
	"Nada de cumprimento. %s e %s trazem a rivalidade para dentro do octógono.",
	"O árbitro pede o toque de luvas, %s recusa e %s sorri. Começa a guerra.",
]


## O relógio, os eventos e as regras pertencem a este motor nos três modos.
## O piloto só existe durante o controle, sem custo de entrada nas lutas da semana.
const Pilot := preload("res://scripts/systems/fight_pilot.gd")
const Level := preload("res://scripts/systems/fight_level.gd")
const Boxe := preload("res://scripts/systems/boxing_rules.gd")
## As regras do ringue na luta jogada (`rules.boxing`). Nulo no MMA e em toda luta simulada.
var boxe: Boxe
const Doctor := preload("res://scripts/systems/ring_doctor.gd")
## Quem examina o atleta na luta jogada (`ring_doctor.gd`). Nulo em toda luta simulada, que segue com o sorteio dela.
var doctor: Doctor
const Hurt := preload("res://scripts/systems/fight_hurt.gd")
## As feridas dos dois, ponto por ponto (`fight_hurt.gd`). Nulo em toda luta simulada, que segue com a conta dela.
var hurt: Hurt
## O treino com parceiro (`fight_training.gd`). Nulo em toda luta que vale.
var spar: RefCounted
var _pilot: Pilot
var _paused_pilot: Pilot

## Um encaixe já conquistado continua existindo se o controle mudar de
## mãos. As duas modalidades usam os mesmos ajustes e o mesmo árbitro.
class Submission:
	var attacker: int
	var sid: String
	var depth: int
	var count: int
	var hazard: float
	var leverage: float
	var balance: float
	var next := 0
	var wait := 0.80
	var response := ""
	## A disputa no anel, quando a luta está nas mãos do jogador.
	var duel: SubDuel
	var quiet := 0.0


var _submission: Submission
## Regras de jogo de luta, que só a tela da luta jogada liga: anel da finalização, golpe por
## lado do corpo, passo, arrancada, bloqueio baixo e segunda investida na queda.
var play_rules := false
## Nível do rival de quem está jogando (`fight_level.gd`). A simulação não consulta.
var level := Level.NORMAL
## O que o rival de quem joga já aprendeu, por lado (`rival_mind.gd`). Vale a luta inteira; o piloto nasce de novo a cada round.
const Mind := preload("res://scripts/systems/rival_mind.gd")
var minds := [null, null]
var direct_duel: SubDuel:
	get: return _submission.duel if _submission != null else null
var direct_submission: String:
	get: return _submission.sid if _submission != null else ""
var direct_attacker: int:
	get: return _submission.attacker if _submission != null else -1
var control_side: int:
	get: return _pilot.side if _pilot != null else -1
var direct_guard: String:
	get: return _pilot.guard if _pilot != null else ""
var direct_range: float:
	get: return _pilot.distance if _pilot != null else float(dist)
var direct_feedback: String:
	get: return _pilot.feedback if _pilot != null else ""
var direct_feedback_time: float:
	get: return _pilot.feedback_time if _pilot != null else 0.0
var direct_command: String:
	get: return _pilot.accepted if _pilot != null else ""
var direct_threat: String:
	get: return _pilot.threat if _pilot != null else ""


func set_control(side: int) -> void:
	if side == control_side:
		return
	# Simulada e jogada têm medidas diferentes (ver `_cal`): o que estava guardado vale só para uma delas.
	_base = [{}, {}]
	_sk = [{}, {}]
	if doctor == null and play_rules and side in [0, 1] and spar == null:
		doctor = Doctor.new()
		doctor.setup("boxe" if boxe != null else "mma", _judge_seed)
		hurt = Hurt.new(self)
	if side not in [0, 1]:
		# Quem larga o controle no meio do anel deixa o árbitro com os ajustes comuns.
		if direct_duel != null:
			_submission.duel = null
			_submission.wait = 0.60
		_paused_pilot = _pilot
		_pilot = null
		return
	if _pilot == null:
		_pilot = _paused_pilot
		_paused_pilot = null
	if _pilot == null:
		_pilot = Pilot.new(side, dist)
		if play_rules and t <= 0.0 and pos == "solto":
			_pilot.come_out(self)
	else:
		_pilot.switch_to(side)


## A cabeça de quem enfrenta o jogador. A primeira consulta abre a fita das lutas passadas dele.
func mind(i: int) -> Mind:
	if minds[i] == null:
		minds[i] = Mind.new()
		minds[i].off = spar != null or not play_rules
		if not minds[i].off:
			minds[i].study(f[1 - i], _savvy(i))
	return minds[i]


func direct_release() -> void:
	if _pilot != null:
		_pilot.release_controls()


## Apertar a cobertura cancela só um golpe que ainda não saiu.
func direct_cover_down() -> void:
	if _pilot != null and round_live:
		_pilot.cover_down(self)


func direct_can_buffer(kind: String) -> bool:
	return _pilot != null and round_live and direct_ready() <= _pilot._window(self, kind)


func direct_buffered() -> String:
	return _pilot._queued if _pilot != null else ""


func direct_stance() -> int:
	return _stance(control_side) if _pilot != null else -1


func direct_ready() -> float:
	if _submission != null:
		return _submission.wait if not _submission.response.is_empty() else 0.0
	return _pilot.ready_in() if _pilot != null else 0.0


func direct_defense_ready() -> float:
	return maxf(direct_ready(), float(_pilot.rebase[control_side])) if _pilot != null else 0.0


## Pressão sobre a pegada ou o quadril, do ponto de vista do jogador.
func direct_control_edge() -> float:
	if _pilot == null:
		return 0.0
	if pos == "clinch":
		return tie_edge if tie_owner == control_side else -tie_edge
	if pos == "chao":
		var edge := clampf(pin_edge - 0.60 * _hip_space, -1.0, 1.0)
		return edge if top == control_side else -edge
	return 0.0


## Luta de boxe jogada, em pé: a cabeça anda com os pés plantados e o soco precisa achá-la (`boxing_slip.gd`).
func ducking() -> bool:
	return boxe != null and play_rules and _pilot != null and pos == "solto"


## A cabeça de quem joga está fora do eixo, indo ou voltando.
func direct_evading() -> bool:
	return ducking() and _pilot._heads.evading(control_side)


func direct_state() -> Dictionary:
	if _pilot == null:
		return {}
	var state := _direct_state()
	if _pilot._wall.on:
		# Grade: peso em cima, quadril fora da linha (eixo `lane`), braço por dentro e quem prende.
		state["wall"] = _pilot._wall.state()
	if ducking():
		# Metros de cada cabeça a partir da guarda parada: x na direção do outro, y para a esquerda do próprio corpo, z para
		# baixo. `over` é o quanto cada um tombou atrás de um soco que não achou nada.
		state["heads"] = _pilot._heads.shown(_pilot.accumulator)
		state["over"] = _pilot._heads.over
		state["lean"] = _pilot._heads.posture(control_side)
		state["weave"] = 0.0
	return state


func _direct_state() -> Dictionary:
	return {"preparing": _pilot._preparing, "winds": _pilot._winds, "incoming": _pilot.incoming(), "weave": _pilot._step.weave(self),
		"lean": _pilot._step.posture(self),
		"floor_turn": _pilot._step.floor_turn, "floor_a": _pilot._step.athlete[0], "floor_b": _pilot._step.athlete[1],
		"velocity_a": _pilot._step.floor_speed[0], "velocity_b": _pilot._step.floor_speed[1],
		"facing": _pilot._step.facing, "fence_gap": _pilot._step.fence_gap, "cut": _pilot._step.cut,
		"entry": _pilot._preparing in ["queda", "trip", "corpo", "clinch", "finta_queda"], "brace": _pilot.brace_left,
		"pressure": direct_control_edge(), "top": top, "tie_owner": tie_owner,
		"side": control_side, "pos": pos, "gpos": gpos, "dist": dist, "space": space,
		"lane": lane, "angle": angle_edge, "cage": cage, "mover": mover, "move": movement,
		"guard": direct_guard, "check_left": _pilot._striking.raised, "range": direct_range, "stance": direct_stance(), "stances": [_stance(0), _stance(1)]}


## Analógicos em direção de tela, para a disputa no anel. INF devolve a barra à máquina.
func direct_aim(v: Vector2) -> void:
	if _pilot != null:
		_pilot.aim = v


## Segurar o analógico para trás tranca a base contra queda, clinch e transição.
func direct_hold(on: bool) -> void:
	if _pilot != null:
		_pilot.anchored = on


## Voltas do analógico na disputa da queda e da passagem.
func direct_spin(turns: float) -> void:
	if _pilot != null and is_finite(turns):
		_pilot.spin = clampf(_pilot.spin + absf(turns) * 0.55, 0.0, 1.0)


## Cabeça segurada fora da linha com os pés plantados. Mesmo eixo de `direct_step`. Zero devolve a postura.
func direct_lean(v: Vector2) -> void:
	if _pilot != null:
		_pilot.lean = v.limit_length() if v.is_finite() else Vector2.ZERO


## O rival já baixou a base para entrar nas pernas ou fechar o clinch?
func direct_shot_coming() -> bool:
	return _pilot != null and pos == "solto" and _pilot._preparing in ["queda", "finta_queda"]


## Nível do rival na luta jogada, de 0 (Fácil) a 4 (Lenda). Não toca em atributo, dano nem fôlego.
func set_level(n: int) -> void:
	level = Level.clean(n)


## Golpe estudado e afiado no treino (modo atleta, `vida.fio`: golpe → 0 a 1). Entra um pouco mais e pesa um pouco mais,
## só na luta jogada.
func _honed(i: int, kind: String) -> float:
	if not play_rules or _pilot == null:
		return 0.0
	var edge: Variant = f[i].vida.get("fio")
	return clampf(float(edge.get(kind, 0.0)), 0.0, 1.0) if edge is Dictionary else 0.0


## Uma queda defendida ainda pode ser disputada por um instante.
func direct_scramble() -> float:
	return _pilot.retry if _pilot != null else 0.0


func direct_grip() -> float:
	return _pilot.grip_progress(control_side) if _pilot != null else 1.0


## O alerta de repetição usa só as saídas que o rival já viu.
func direct_habit(way: Vector2) -> float:
	return _pilot._step.familiarity(self,way) if _pilot != null and pos=="solto" else 0.0


func direct_opening_kind() -> String:
	return _pilot._opening if _pilot != null and pos == "solto" and t < _pilot._until else ""


## As duas dicas calam enquanto a mão do rival está no ar e este comando teria de esperar por ela.
func direct_opening(kind: String) -> float:
	return _pilot.opening(self, kind) if _pilot != null and not _pilot._waits(self, kind, Pilot.STEP) else 0.0


func direct_chain(kind: String) -> float:
	return _pilot._striking.follow(self, control_side, kind) if _pilot != null and not _pilot._waits(self, kind, Pilot.STEP) else 0.0


func direct_check_ready() -> float:
	return maxf(direct_ready(), _pilot._striking.check_lock) if _pilot != null else 0.0


func direct_actions(advanced: bool = false) -> Array[String]:
	if _pilot == null:
		return []
	return _pilot.actions(self, advanced)


func direct_school_actions() -> Array[String]:
	if _pilot == null:
		return []
	return _pilot.school_actions(self)


func direct_school_label(kind: String) -> String:
	return _pilot.school_label(self, kind) if _pilot != null else ""


## Segundos de luta. X positivo avança em relação ao adversário, Y circula.
## "guarda" é contínua, as demais ações entram só ao pressionar. O acumulador
## de passo fixo conserva os mesmos sorteios em 30, 60 e 120 quadros por segundo.
func direct_step(dt: float, axis: Vector2, action: String = "") -> bool:
	if not round_live or _pilot == null or not is_finite(dt) or dt < 0.0 or examining():
		return round_live
	_pilot.input(axis, action, _submission != null, self)
	_pilot.accumulator += dt
	while round_live and (_pilot.accumulator + 0.00000001 >= Pilot.STEP or finished):
		_pilot.accumulator -= Pilot.STEP
		_advance_round()
		if examining():
			_pilot.accumulator = 0.0
			break
	return round_live


# --- Médico na luta jogada ----------------------------------------------------------------

## O árbitro parou o relógio para alguém ser examinado?
func examining() -> bool:
	return doctor != null and not doctor.call.is_empty()


## A resposta do médico para o que ele achou (`RingDoctor.find`), no meio do round ou antes do próximo. `score` diz como o
## atleta seguiu a luz. Quem não passa perde ali; no round, quem passa recomeça do centro.
func examined(found: Dictionary, score: float) -> Dictionary:
	var i: int = found.side
	var live := examining()
	var answer := doctor.judge(found, score)
	doctor.keep(found, answer, round_no, live)
	doctor.call = {}
	doctor.due[i] = {}
	var stop: bool = answer.answer == Doctor.STOP
	_beat("medico", i, {"stop": stop, "eye": found.kind == "olho", "live": live, "kind": found.kind, "find": found.text, "say": answer.text, "shown": doctor.hands_on})
	if stop:
		_finish(1 - i, "TKO", answer.why)
		_log(i, "fim", "O médico examina %s e não deixa continuar. Fim de luta!" % f[i].short_name())
	elif live:
		_log(i, "info", "O médico olha o corte de %s e libera." % f[i].short_name())
		_resume_standing()
	return answer


## Do médico de volta ao centro: relógio parado descansa os dois, e ninguém leva para o reinício o golpe que armava.
func _resume_standing() -> void:
	pos = "solto"
	dist = 0
	space = 0.0
	lane = 0.0
	angle_edge = 0.0
	cage = false
	top = -1
	gpos = ""
	tie_owner = -1
	_submission = null
	for i in 2:
		s[i].st = minf(1.0, float(s[i].st) + (1.0 - float(s[i].st)) * 0.07)
		s[i].effort = float(s[i].effort) * 0.4
		s[i].flurry = 0.0
	if _pilot != null:
		_pilot.reset_position(self)
		_pilot._step.recenter()
		_pilot.come_out(self)


## Quem ninguém vai ver na tela é examinado na hora.
func _visits() -> void:
	doctor.rounds(self)
	for i in 2:
		if not finished and not doctor.due[i].is_empty():
			examined(doctor.due[i], Doctor.reads(doctor.due[i].chart, rng.randfn(0.0, 1.0)))


## `opts`: {narrate, mods: [{atributo: ajuste}, {}], ko (fator de nocaute da categoria)}
## A fita de diagnóstico só existe sob demanda. Não participa da decisão.
func enable_diagnostics(enabled := true) -> void:
	_trace = Trace.new(f) if enabled else null


## Uma observação isolada não muda a conduta. Evidência oposta derruba
## a confiança antes de a nova leitura começar a influenciar as decisões.
func _observe(i: int, channel: int, yes: bool) -> void:
	var sample := 1.0 if yes else -1.0
	_signals[i][channel] = lerpf(_signals[i][channel], sample, 0.36)


func _expect(i: int, channel: int) -> float:
	var signal_strength := _signals[i][channel]
	var confidence := smoothstep(0.37, 0.95, absf(signal_strength))
	return signf(signal_strength) * confidence * _savvy(i) * (1.0 - 0.5 * float(s[i].effort))


func setup(fa: Fighter, fb: Fighter, n_rounds: int, is_title: bool, r: RandomNumberGenerator, opts: Dictionary = {}) -> void:
	# Permite reutilizar o motor sem levar cartões/ferimentos da luta anterior.
	_pilot = null
	_paused_pilot = null
	minds = [null, null]
	_submission = null
	boxe = null
	doctor = null
	hurt = null
	spar = null
	round_no = 0
	t = 0.0
	finished = false
	round_live = false
	adjustments.clear()
	_hand_fight = HandFight.new()
	_anticipated = ""
	_commitment = 0.0
	weapons.clear()
	if bool(opts.get("adjustments", false)):
		adjustments.assign([Adjustment.new(), Adjustment.new()])
		if bool(opts.get("weapon_reads", true)):
			weapons.assign([Weapons.new(), Weapons.new()])
	result = {}
	cards = [[], [], []]
	round_stats = []
	round_damage = []
	timeline = []
	events = []
	beats = []
	_work_since_beat = Vector2.ZERO
	reel = Reel.new() if bool(opts.get("capture", false)) else null
	space = 0.0
	corner_balance = [0, 0]
	corner_margin = [0.0, 0.0]
	_observed = [0.0, 0.0]
	_late_risk.fill(0.0)
	_level_threat = [0.0, 0.0]
	_entries = [{}, {}]
	_patterns = [{}, {}]
	_grip_load = [0.0, 0.0]
	_unstable = [0.0, 0.0]
	_contact = Vector3.ZERO
	_impact_kind = "miss"
	f.assign([fa, fb])
	_signals = [Vector4.ZERO, Vector4.ZERO]
	enable_diagnostics(bool(opts.get("diagnostics", false)))
	rounds = n_rounds
	title = is_title
	rng = r
	commentary_rng.seed = hash([r.state, "cabine"])
	narrate = bool(opts.get("narrate", true))
	_track_time = bool(opts.get("timeline", narrate))
	mods = opts.get("mods", [{}, {}])
	for i in 2:
		_rust[i] = clampf(float(mods[i].get("rust", 0.0)), 0.0, 1.0)
		_thin_air[i] = clampf(float(mods[i].get("altitude", 0.0)), 0.0, 1.0)
	# A colisão já considera a massa. Com mais ações por minuto,
	# reduza o bônus adicional das categorias acima da referência.
	var category := float(opts.get("ko", 1.0)) - 1.0
	ko_factor = (1.0 + category * (0.19 if category > 0.0 else 0.5)) * float(KO_TUNE.get(fa.division, 1.0))
	var grade := clampf(((fa.level() + fb.level()) * 0.5 - 62.0) / 20.0, -0.7, 1.0)
	ko_factor *= 1.0 - CLASS_HIT * grade
	sub_factor = 1.0 - CLASS_SUB * grade
	plans = [FightPlan.suggest(fa, fb), FightPlan.suggest(fb, fa)]
	tells = [FightTells.of(fa), FightTells.of(fb)]
	_reread()
	# Repertório da escola com as marcas do estilo de jogo (pressão, contra-ataque, sprawl...).
	prof = [Archetype.profile(fa), Archetype.profile(fb)]
	_trait = [prof[0]["traits"], prof[1]["traits"]]
	_sk = [{}, {}]
	for i in 2:
		var kind := Archetype.of(f[i])
		_style[i] = STYLE_TEMPO[kind]
		_work[i] = STYLE_WORK[kind]
		_shots[i] = float(STYLE_SHOTS[kind])
		_slip[i] = float(STYLE_SLIP.get(kind, 1.0))
		_habit[i] = Conduta.factors(f[i], prof[i])
		_own[i] = float(prof[i].get("own", 1.0 + 0.14 * _tr(i, "volume")))
		_pace[i] = float(prof[i].get("pace", 1.0))
		_denied[i] = Vector3.ZERO
		_counter_risk[i] = 0.0
		_stuffed[i] = 0.0
		_counters[i] = Styles.base(f[i].base).get("answers", [])
		_secondary[i] = Styles.base(f[i].base2).get("answers", []) if f[i].base2 != "" and f[i].base2 != f[i].base else []
	sigs = [Signature.ensure(fa), Signature.ensure(fb)]
	pers = [Persona.profile(fa), Persona.profile(fb)]
	# 1.68: rivalidade quente (0 a 1) tira o sangue-frio e empurra para a troca; o esquentado
	# sente mais, o cauteloso menos.
	grudge = float(opts.get("grudge", 0.0))
	if grudge > 0.0:
		for i in 2:
			var g := grudge * (1.4 if Persona.hothead(f[i]) else (0.6 if Persona.has(f[i], "cauteloso") or Persona.has(f[i], "frio") else 1.0))
			var p: Dictionary = (pers[i] as Dictionary).duplicate()
			p["boldness"] = clampf(float(p.get("boldness", 0.5)) + 0.3 * g, 0.0, 1.0)
			p["composure"] = clampf(float(p.get("composure", 0.5)) - 0.25 * g, 0.0, 1.0)
			pers[i] = p
	for i in 2:
		var poise := float(pers[i].get("composure", 0.5)) - 0.5
		var daring := float(pers[i].get("boldness", 0.5)) - 0.5
		# Sinal pessoal e estável. Preferência por linha reta, arco ou saída.
		var individual := float(hash([f[i].face_seed, f[i].id, "cadencia"]) % 1001) * 0.002 - 1.0
		_rhythm[i] = Vector3(0.17 * individual + 0.22 * poise, 0.25 * daring - 0.12 * poise,
			clampf(0.45 * daring - 0.38 * poise + 0.19 * individual, -0.5, 0.5))
	rules = opts.get("rules", {})
	round_s = clampf(float(rules.get("round_s", ROUND_S)), 30.0, 600.0)
	miss_point = [0, 0]
	if bool(rules.get("miss_point", false)):
		for side: Variant in opts.get("missed", []):
			if int(side) in [0, 1]:
				miss_point[int(side)] = int(rules["miss_points"][int(side)]) if rules.has("miss_points") else 1
	var weights: Array = opts.get("night_kg", [])
	for i in 2:
		var kg := float(weights[i]) if weights.size() == 2 else 0.0
		if not is_finite(kg) or kg < 30.0:
			var walk := maxf(30.0, WeightPlan.walk_kg(f[i]))
			kg = WeightPlan.night_kg(minf(walk, WeightPlan.limit_of(f[i].division)), walk, String(rules.get("weigh", "vespera")))
		night_mass[i] = kg
	# Custo de recuperar a base em lutas mais pesadas, pela massa real
	# da dupla naquela noite. Não depende do rótulo da categoria.
	_mass_recovery = clampf((0.5 * (float(night_mass[0]) + float(night_mass[1])) - 84.0) / 30.0, 0.0, 1.0)
	_shot_scale = SHOT_VOLUME * lerpf(1.0, 0.45, smoothstep(57.0, 115.0, 0.5 * (float(night_mass[0]) + float(night_mass[1]))))
	_frame_scale = clampf((fa.height_cm + fb.height_cm) / 360.0, 0.84, 1.12)
	_aim = 0.008 + 0.05 * smoothstep(74.0, 100.0, 0.5 * (float(night_mass[0]) + float(night_mass[1])))
	var women := fa.division.begins_with("F")
	_tempo = 1.50 if women else 1.47
	var known := 0.5 * (float(RealRep.measured(fa)) + float(RealRep.measured(fb)))
	_hit_sim = float(KO_SIM.get(fa.division, 1.0)) * lerpf(1.0, float(REAL_HIT.get(fa.division, 0.95)), known)
	_sub_volume = SUB_VOLUME * (1.25 if women else 1.0) * lerpf(1.0, REAL_SUB * (0.98 if women else 1.0), known)
	var rough := _roughness(0.5 * (fa.level() + fb.level()))
	_hit_sim *= lerpf(rough.x, 1.0, known)
	_sub_volume *= lerpf(rough.y, 1.0, known)
	_lock_sim = lerpf(rough.z, 1.0, known)
	_sub_volume *= 1.0 - MISMATCH * smoothstep(3.0, 17.0, absf(fa.level() - fb.level()))
	_vitrine = bool(opts.get("vitrine", false))
	if _vitrine:
		_hit_sim *= VITRINE.x
		_sub_volume *= VITRINE.y
	_tie_volume = TIE_VOLUME * (1.25 if women else 1.0)
	_tank_sim = TANK * TANK_FIVE if rounds > 3 else TANK
	_shot_sim = SHOT_SIM * (0.74 if women else 1.0)
	_mass_edge = clampf(16.0 * (float(night_mass[0]) - float(night_mass[1])) / (float(night_mass[0]) + float(night_mass[1])), -1.0, 1.0)
	_span_edge = clampf((fa.reach_cm - fb.reach_cm) / 20.0, -1.0, 1.0)
	_height_edge = clampf((fa.height_cm - fb.height_cm) / 16.0, -1.0, 1.0)
	ring = not bool(rules.get("cage", true))
	# Forma do dia: ninguém luta sempre igual (é o que faz a zebra existir).
	var m2: Array = []
	for i in 2:
		var m: Dictionary = (mods[i] as Dictionary).duplicate() if i < mods.size() else {}
		var form := rng.randfn(0.0, FORM_NIGHT)
		_form[i] = form * FORM_PLAYED
		for k: String in Fighter.ATTRS:
			if k != "queixo":
				m[k] = float(m.get(k, 0.0)) + form
		m2.append(m)
	mods = m2
	_base = [{}, {}]
	_swing = [0.0, 0.0]
	s = []
	for i in 2:
		# swell: inchaço do rosto (o olho fecha); seen: quantas vezes viu cada golpe do outro (leitura).
		s.append({"st": 1.0, "head": 0.0, "body": 0.0, "legs": 0.0, "cut": 0.0, "bleed": 0.0, "rock": 0.0, "fade": 0.0, "opening": 0.0, "kd": 0, "unans": 0,
			"calf": 0.0, "swell": 0.0, "edema": 0.0, "shock": 0.0, "guard_load": 0.0,
			"marks": [0.0, 0.0, 0.0, 0.0], "winded": 0.0, "sting": 0.0, "flurry": 0.0,
			"flows": [0.0, 0.0, 0.0, 0.0], "sites": [0.0, 0.0, 0.0, 0.0], "source": 0, "peak": 0.0, "trend": [0], "seen": {}, "effort": 0.0, "guard_zone": "", "guard_read": 0.0, "total": _blank_stats()})
	_judge_seed = hash([r.state, fa.id, fb.id, "comissao"])
	incidents = Incidents.new()
	incidents.setup(hash([r.state, fa.id, fb.id, "incidentes"]))
	corner_q = opts.get("corner", [{}, {}])
	own_towel = [false, false]
	judges = FightJudges.panel(_judge_seed)
	# Árbitro: uns param cedo, outros deixam trabalhar.
	ref_stop = rng.randf_range(0.75, 1.3)
	for i in adjustments.size():
		adjustments[i].style(_trait[i], _edge(i, _span_edge), _skill(i, "jab"), _at(i, "clinch"), _at(i, "movimentacao"))
	if bool(rules.get("boxing", false)):
		boxe = Boxe.new()
		boxe.setup(self, rules)


func ref_label() -> String:
	if ref_stop > 1.12:
		return "Árbitro que para cedo"
	if ref_stop < 0.88:
		return "Árbitro que deixa trabalhar"
	return "Árbitro de critério normal"


func set_plan(side: int, plan: Dictionary) -> void:
	var previous_stance := _stance(side) if not weapons.is_empty() else -1
	plans[side] = plan.duplicate()
	if not adjustments.is_empty():
		adjustments[side].reset_plan()
		# A troca da base muda o corredor para os dois lados.
		if previous_stance >= 0 and previous_stance != _stance(side):
			adjustments[1 - side].next_read = 0.0
	_reread()


## Recalcula o que cada plano tira das tendências do outro (o plano muda no intervalo e no grito).
func _reread() -> void:
	tell_mods = FightTells.effects(plans, tells)
	_base = [{}, {}]


func _blank_stats() -> Dictionary:
	return {"sig_att": 0, "sig_land": 0, "soft_att": 0, "soft": 0, "head": 0, "body": 0, "legs": 0, "kd": 0, "td_att": 0, "td": 0,
		"sub_att": 0, "sub_lock": 0, "ctrl": 0.0, "rev": 0, "adv": 0, "dmg": 0.0, "clean": 0, "glance": 0, "hurt": 0, "pressure": 0.0, "escapes": 0, "counters": 0, "linked": 0, "intercepts": 0, "turns": 0, "rides": 0}


## Golpes que `i` acertou na cabeça, com os leves do chão: gira o lugar da marca no rosto.
func _heads(i: int) -> int:
	return int(s[i].total.head) + int(s[i].total.soft)


func is_over() -> bool:
	return finished or round_no >= rounds


func run_all() -> Dictionary:
	while not is_over():
		run_round()
		if not finished and round_no < rounds:
			between_rounds()
			if not finished:
				for i in 2:
					apply_corner(i)
	return finalize()


## Corre um round inteiro e devolve os lances dele.
func run_round() -> Array:
	begin_round()
	while step_round():
		pass
	return _round_events


## O round pode correr aos poucos: `begin_round` abre e cada `step_round` anda um trecho da luta.
## Assim o plano trocado no meio do round (o grito do corner) vale dali em diante.
func begin_round() -> Array:
	_unstable = [0.0, 0.0]
	_contact = Vector3.ZERO
	_impact_kind = "miss"
	round_no += 1
	# Cada round é outra luta: quem levou o primeiro leva o segundo em dois de cada três casos no UFC, não sempre.
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([_judge_seed, round_no, "forma"])
	for i in 2:
		_swing[i] = luck.randfn(0.0, FORM_ROUND)
	_base = [{}, {}]
	# O córner ainda precisa da amostra durante between_rounds.
	for observer in weapons:
		observer.habits.reset()
	_hand_fight = HandFight.new()
	_last_strike = ""
	_combo_i = -1
	_combo_school = false
	_paused_pilot = null
	_submission = null
	if doctor != null:
		doctor.call = {}
	if _pilot != null:
		_pilot = Pilot.new(control_side, 1)
	incidents.points = [0, 0]
	tie_owner = -1
	tie_edge = 0.0
	pin_edge = 0.0
	_pin_owner = -1
	_pin_position = ""
	_hip_space = 0.0
	_last_defense = ""
	_reply_from = ""
	t = 0.0
	pos = "solto"
	top = -1
	gpos = ""
	cage = false
	dist = 1
	space = 0.0
	lane = 0.0
	if _pilot != null and play_rules:
		_pilot.come_out(self)
	angle_edge = 0.0
	_lane_goal = 0.0
	_lane_speed = 0.0
	_next_pivot = 0.0
	movement = "circular"
	mover = 0
	ground_idle = 0.0
	ground_warned = false
	clinch_idle = 0.0
	_last_feint_comment = -99.0
	_round_events = []
	var rs: Array = [_blank_stats(), _blank_stats()]
	round_stats.append(rs)
	if _track_time:
		timeline.append([0, 0, 0])
		_prev_hits = [0, 0]
	for st: Dictionary in s:
		st["peak"] = st["bleed"]
		st["trend"] = [FightDamage.index_of(st["bleed"])]
	if hurt != null:
		hurt.bell(self)
	_reread()
	_sk = [{}, {}]
	if boxe != null:
		boxe.open()
	if spar != null:
		spar.bell(self)
	_log(-1, "info", "Começa o %dº round." % round_no)
	if round_no == 1 and grudge >= 0.38 and narrate:
		var line := String(GRUDGE_OPEN[absi(hash([f[0].id, f[1].id, "luvas"])) % GRUDGE_OPEN.size()])
		_log(-1, "info", line % [f[0].short_name(), f[1].short_name()])
	if narrate:
		_beat("round", -1, {"n": round_no})
	round_live = true
	return _round_events


## Anda um trecho do round. Devolve se o round continua.
func step_round() -> bool:
	_paused_pilot = null
	_pilot = null
	return _advance_round()


func _advance_round() -> bool:
	if not round_live:
		return false
	if t < round_s and not finished:
		var first_beat := beats.size()
		if round_no == rounds and t >= round_s * 0.6:
			_read_clock()
		if not adjustments.is_empty() and pos == "solto":
			_adjust_standing()
		var delay := Pilot.STEP if _pilot != null else (_submission.wait if _submission != null else _next_action_delay())
		var dt := minf(delay, round_s - t)
		var previous := t
		var phase := pos
		t += dt
		if _pilot != null and round_s - t < 0.00000001:
			t = round_s
		if boxe != null and boxe.counting():
			# O gongo não salva: a contagem vai até o fim antes de o round fechar.
			t = minf(t, round_s - Pilot.STEP * 0.5)
		# Pico por bloco de meio minuto. A queda entre golpes já está em bleed.
		var block := mini(9, floori(t / 30.0))
		for st: Dictionary in s:
			if st["trend"].size() <= block:
				st["trend"].append(FightDamage.index_of(st["bleed"]))
		_drain(dt)
		if boxe != null:
			boxe.tick(self, dt)
		for i in 2:
			_level_threat[i] = maxf(0.0, float(_level_threat[i]) - dt * 0.032)
		if pos != "solto":
			angle_edge = 0.0
			lane = move_toward(lane, 0.0, dt * 0.16)
		if pos != "chao":
			_pin_owner = -1
			_hip_space = 0.0
			pin_edge = 0.0
		if pos == "chao":
			var before := _ground_actions()
			var position_before := gpos
			var top_before := top
			if _pilot != null:
				_pilot.tick(self, dt)
			elif _submission != null:
				_balance_ground(dt)
				_tick_submission(dt)
			else:
				_tick_ground(dt)
			_watch_ground(dt, _submission != null or position_before != gpos or top_before != top or before != _ground_actions())
		elif _pilot != null:
			_pilot.tick(self, dt)
		elif pos == "solto":
			_tick_standing(dt)
		else:
			var landed := _ground_actions()
			_tick_clinch(dt)
			_watch_clinch(dt, landed != _ground_actions())
		if incidents.active[0] or incidents.active[1]:
			incidents.tick(self, dt)
		if incidents.pending():
			incidents.referee(self)
		if narrate:
			_time_exchange(first_beat, previous)
		if _track_time:
			_track_step(previous, phase)
		if pos != "chao":
			ground_idle = 0.0
			ground_warned = false
		if pos != "clinch":
			clinch_idle = 0.0
		if pos != "solto":
			_lane_speed = 0.0
		# No controle o passo é menor que uma troca. Chamar o médico a cada
		# quadro multiplicaria o risco de interrupção pelo FPS do aparelho.
		if doctor != null and _pilot != null:
			if not finished:
				doctor.patrol(self, dt)
				if examining() and not doctor.hands_on:
					examined(doctor.call, Doctor.reads(doctor.call.chart, rng.randfn(0.0, 1.0)))
		elif not finished and boxe == null and spar == null and (_pilot == null or floori(previous / 4.0) != floori(t / 4.0)):
			_doctor_in_round()
		if spar != null and _pilot != null and not finished:
			spar.tick(self, dt)
	if not (t < round_s and not finished):
		if not finished:
			t = round_s
			if boxe == null:
				_score_round()
				_read_round()
			else:
				boxe.close(self)
			if narrate:
				# Os números do round vão junto para os gráficos do intervalo (UfcTv.round_stats).
				_beat("fim_round", -1, {"n": round_no, "rs": ([boxe.summary(0), boxe.summary(1)] if boxe != null else (round_stats.back() as Array).duplicate(true)) if not round_stats.is_empty() else []})
			_log(-1, "round", "Fim do %dº round." % round_no)
		round_damage.append(damage_snapshot())
		if doctor != null:
			doctor.bell(self)
		_submission = null
		round_live = false
	return round_live


## Reavalia o que funcionou até a pausa. Não lê a decisão que o outro
## lado vai tomar agora e não chama o sorteio de combate nem de narração.
func _adjust_standing() -> void:
	for i in 2:
		var mine := adjustments[i]
		if t < mine.next_read:
			continue
		var rival := adjustments[1 - i]
		var savvy := _savvy(i)
		mine.assess(t, plans[i], rival.attempts, rival.counters, savvy, float(s[i].st), _late_risk[i], _trait[i])
		if not weapons.is_empty():
			var fatigue := maxf(mine.breather, 1.0 - smoothstep(0.18, 0.58, float(s[i].st)))
			weapons[i].review(t, savvy, _stance(i) != _stance(1 - i), fatigue, mine.caution, _late_risk[i])
		if narrate:
			var line := mine.cue(t)
			if not line.is_empty():
				_log(i, "info", I18n.t(line) % f[i].short_name())


## A duração do trecho depende da disputa atual. O mesmo sorteio
## decide a pausa em todas as formas de assistir ou simular a luta.
func _next_action_delay() -> float:
	var strain := float(s[0].effort) + float(s[1].effort)
	if pos == "chao":
		# Uma fresta no quadril antecipa a disputa seguinte. Na
		# estabilização, por cima, há menos ações por segundo.
		var hold := maxf(0.0, pin_edge) * (1.0 - _hip_space)
		return rng.randf_range(4.1, 8.5) * (1.0 + hold * 0.13 - _hip_space * 0.18 + 0.043 * strain)
	if pos == "clinch":
		return rng.randf_range(4.7, 8.5) * (1.0 + 0.09 * maxf(0.0, tie_edge) + 0.045 * strain)
	var pace := _rate(0) + _rate(1)
	var range_k := 1.055 if dist == 0 else (0.87 if dist == 2 else 0.97)
	var pursuit := minf(1.0, maxf(float(s[0].shock), float(s[1].shock)))
	var reset := clampf(range_k - 0.12 * pursuit + 0.07 * strain, 0.79, 1.14)
	# Uma troca pode reabrir logo ou os dois voltam a medir a distância.
	# Uma só amostra, em segundos de luta, também no modo sem transmissão.
	var pressure := _tr(mover, "volume") + _tr(mover, "blitz") * 0.62
	var burst := 0.18 + 0.12 * pressure + 0.13 * pursuit - 0.11 * strain
	burst += 0.045 * (int(plans[mover].ritmo) - 1) - 0.09 * float(_counter_risk[mover])
	burst = clampf(burst, 0.045, 0.43)
	var roll := rng.randf()
	var gap := lerpf(1.42, 2.75, roll / burst) if roll < burst else lerpf(2.75, 6.49, (roll - burst) / (1.0 - burst))
	reset *= 1.0 + _mass_recovery * (0.15 + 0.08 * strain)
	return gap * clampf(_cal(_tempo, 1.9) / maxf(0.5, pace), _cal(0.62, 0.68), 1.45) * reset


## A hora oficial é a do fim da troca. Na transmissão, cada movimento
## começa dentro do trecho disponível, em vez de despejar todos de uma vez
## na fila. A narração e a fita da carreira conservam a hora oficial.
func _time_exchange(first: int, previous: float) -> void:
	if first == beats.size():
		return
	var total := 0.0
	for j in range(beats.size() - 1, first - 1, -1):
		var b: Dictionary = beats[j]
		match b.type:
			"golpe", "gnp":
				var k := String(b.get("k", ""))
				var travel := 0.36 if k.begins_with("chute") else (0.225 if b.type == "gnp" else 0.25)
				total += travel * float(b.get("cadence", 100)) * 0.01
			"finta": total += 0.33
			"queda", "mat_return": total += 0.69
			"kd": total += 1.02
			"fin": total += 0.97 if b.get("lock", false) else 0.72
			"aperta": total += 0.66 if b.get("sub", "") in CHOKES else 0.47
			"escapa": total += 0.37
			"clinch", "solta", "balanca", "disputa": total += 0.41
		b["cue"] = total
	var scale := minf(1.0, maxf(0.0, t - previous - 0.02) / maxf(0.01, total))
	for j in range(first, beats.size()):
		beats[j].cue = t - scale * float(beats[j].cue)


## O trecho pertence à posição de partida. Uma queda no último segundo
## não converte o tempo em pé em tempo de chão. Medições não usam o RNG.
func _track_step(previous: float, phase: String) -> void:
	var row: Array = timeline.back()
	var index := 0 if phase == "solto" else (1 if phase == "clinch" else 2)
	row[index] += roundi(minf(t, round_s)) - roundi(previous)
	var end := 3 + 2 * clampi(ceili(t / 30.0) - 1, 0, 9)
	while row.size() < end + 2:
		row.append(0)
	var rs: Array = round_stats.back()
	for i in 2:
		var hits := int(rs[i].sig_land)
		row[end + i] += hits - int(_prev_hits[i])
		_prev_hits[i] = hits


## Corte já grave e sangrando no meio do round: o médico pode entrar antes do gongo.
## O sorteio só acontece nesse caso, para não mudar o resto da luta.
func _doctor_in_round() -> void:
	for i in 2:
		var cut := float(s[i]["cut"])
		var bleed := float(s[i]["bleed"])
		if cut < 1.7 or bleed < 1.25:
			continue
		if rng.randf() < 0.004 * (cut - 1.4) * bleed:
			if narrate or reel != null:
				_beat("medico", i, {"stop": true, "live": true})
			_finish(1 - i, "TKO", "interrupção médica (corte)")
			_log(i, "fim", "O médico entra no round e não deixa %s continuar. Fim de luta!" % f[i].short_name())
			return


## Intervalo: recupera fôlego, o corte é tratado e o médico olha.
func between_rounds() -> void:
	incidents.rest()
	for i in 2:
		var cap := 1.0 - float(s[i]["body"]) * 0.22
		if not adjustments.is_empty():
			# O canto recupera a respiração, mas não todo o desgaste
			# de repetir explosões de potência sem espaço para descansar.
			cap -= adjustments[i].fatigue_limit
			adjustments[i].interval()
			if not weapons.is_empty():
				weapons[i].rest()
		_grip_load[i] *= 0.24
		_level_threat[i] *= 0.18
		_denied[i] *= 0.19
		_counter_risk[i] *= 0.12
		_stuffed[i] *= 0.27
		_signals[i] *= 0.75
		for entry: String in _entries[i]:
			_entries[i][entry] *= 0.72
		for sequence: String in _patterns[i]:
			_patterns[i][sequence] *= 0.62
		s[i]["effort"] = 0.0
		s[i]["flurry"] = 0.0
		s[i]["winded"] = 0.0
		s[i]["sting"] *= 0.07
		s[i]["guard_read"] = 0.0
		s[i]["guard_zone"] = ""
		s[i]["st"] = minf(cap, float(s[i]["st"]) + _tank().z * (0.55 + _at(i, "cardio") / 220.0))
		s[i]["rock"] = 0.0
		s[i].fade = 0.0
		s[i]["unans"] = 0
		s[i]["opening"] = 0.0
		var severity := float(s[i]["cut"])
		var active := float(s[i]["bleed"])
		var stop_chance := (severity - 1.05) * (0.32 + 0.48 * active)
		s[i]["guard_load"] = 0.0
		s[i]["shock"] = 0.0
		if hurt != null:
			hurt.minute(self, i)
		else:
			for site in 4:
				s[i]["flows"][site] *= 0.35
			s[i]["bleed"] = active * 0.35
		# Na luta jogada quem decide é o exame, depois do trabalho do canto.
		if doctor == null and spar == null and severity > 1.05 and rng.randf() < clampf(stop_chance, 0.0, 0.9):
			if narrate or reel != null:
				_beat("medico", i, {"stop": true})
			_finish(1 - i, "TKO", "interrupção médica (corte)")
			_log(i, "fim", "O médico olha o corte de %s e não deixa voltar. Fim de luta!" % f[i].short_name())
			return
		# Olho fechando: o cutman passa o ferro gelado, mas o médico olha se ainda enxerga.
		var swell := float(s[i]["swell"]) + float(s[i]["edema"]) * 0.86
		if hurt == null:
			s[i]["edema"] = 0.0
			s[i]["swell"] = swell * 0.82
		if doctor == null and spar == null and swell > 1.5 and rng.randf() < clampf((swell - 1.5) * 0.55, 0.0, 0.6):
			if narrate or reel != null:
				_beat("medico", i, {"stop": true, "eye": true})
			_finish(1 - i, "TKO", "interrupção médica (olho fechado)")
			_log(i, "fim", "O olho de %s fechou. O médico não deixa voltar. Fim de luta!" % f[i].short_name())
			return
		if doctor == null and spar == null and (severity > 0.5 or swell > 1.1) and (narrate or reel != null):
			_beat("medico", i, {"stop": false, "eye": swell > 1.1 and severity <= 0.5})
		if float(s[i]["head"]) > 2.6 and float(s[i]["st"]) < 0.45 and rng.randf() < 0.25 and not own_towel[i]:
			throw_towel(i)
			return
	if doctor != null and not doctor.hands_on:
		_visits()


## O córner do lado `i` encerra a luta, no intervalo ou no meio do round.
func throw_towel(i: int) -> void:
	if finished:
		return
	_finish(1 - i, "TKO", "desistência no corner")
	_log(i, "fim", ("O corner de %s joga a toalha!" if round_live else "O corner de %s joga a toalha no intervalo.") % f[i].short_name())


## A toalha do jogador guarda quanto o atleta já tinha apanhado: ele julga a decisão depois.
func give_up(i: int) -> void:
	throw_towel(i)
	result["towel"] = snappedf(float(s[i].head), 0.01)


## Positivo significa que a equipe acredita estar atrás. Quando a liga
## julga a luta inteira, preserva a margem em vez de contar rounds.
func _read_round() -> void:
	var rs: Array = round_stats.back()
	for i in 2:
		var q := clampf((_at(i, "qi") + 30.0) / 135.0, 0.25, 0.97)
		var margin := FightStudy.margin(rs[i], rs[1 - i], q)
		corner_margin[i] = margin
		_observed[i] += margin
		var whole := whole_fight()
		var delta := float(_observed[i]) if whole else margin
		var call := 0 if absf(delta) < 0.85 else (-1 if delta > 0.0 else 1)
		corner_balance[i] = call if whole else int(corner_balance[i]) + call


func apply_corner(i: int) -> Dictionary:
	var advice := FightStudy.review(self, i)
	advice["care"] = Corner.suggest(self, i)
	Corner.apply(self, i, advice.care)
	set_plan(i, advice.plan)
	return advice


# --- Atributos efetivos -------------------------------------------------------------------

func _at(i: int, key: String) -> float:
	var bd: Dictionary = _base[i]
	var v: float
	if bd.has(key):
		v = bd[key]
	else:
		var tm: Dictionary = tell_mods[i]
		v = f[i].a(key) + float(mods[i].get(key, 0.0)) + float(tm.get(key, 0.0)) + (float(tm.get("*", 0.0)) + float(_swing[i] if _by_ufc() else _form[i]) if key != "queixo" else 0.0)
		bd[key] = v
	if incidents.active[i]:
		v += float((incidents.adj[i] as Dictionary).get(key, 0.0))
	var st := float(s[i]["st"])
	match key:
		"movimentacao", "velocidade", "chutes":
			v -= float(s[i]["legs"]) * 17.5 + float(s[i]["sting"]) * (10.0 if key != "velocidade" else 4.0)
			if round_no == 1 and _rust[i] > 0.0:
				v -= 5.0 * float(_rust[i]) * (1.0 - smoothstep(0.0, 230.0, t))
			if key == "movimentacao":
				# A panturrilha afeta principalmente a recuperação do apoio.
				v -= minf(3.2, float(s[i].calf) * 6.0)
		"maos":
			# A guarda absorveu a sequência. O braço pesa até haver pausa.
			v -= 3.7 * float(s[i].guard_load)
		"defesa":
			if hurt != null:
				v -= hurt.dim(i)
			else:
				# O sangue perto dos olhos interfere mais na leitura do que
				# um corte no lábio de mesmo fluxo.
				var streams: Array = s[i].flows
				v -= minf(5.0, 1.1 * float(s[i].bleed) + 4.0 * float(streams[0]) + 1.6 * float(streams[1]))
				var marks: Array = s[i].marks
				var orbit := float(marks[0]) + 0.68 * float(marks[1])
				v -= 3.4 * smoothstep(0.08, 0.82, float(s[i].swell)) * minf(1.0, orbit)
		"cardio":
			v -= float(s[i]["body"]) * 12.0
		"queixo":
			v -= f[i].wear * 1.5
			return v
		"coracao", "qi":
			return v
	return v * (0.62 + 0.38 * st)


func _skill(i: int, id: String) -> float:
	var keys: Array = FightSkills.KEYS[id]
	return FightSkills.mix(_at(i, keys[0]), _at(i, keys[1]), _at(i, keys[2]))


## Golpes por lance que o lado `i` quer soltar (ritmo × postura × fôlego).
func _rate(i: int) -> float:
	var p: Dictionary = plans[i]
	var r: float = float(RATE_RITMO[int(p["ritmo"])]) * float(RATE_POSTURA[int(p["postura"])])
	r *= (0.55 + 0.45 * float(s[i]["st"])) * (0.85 + _at(i, "velocidade") / 300.0)
	r *= (1.0 - float(s[i]["rock"]) * 0.6) * (1.0 - 0.22 * float(s[i]["effort"]))
	# Espera a base firmar depois de absorver uma sequência. A iniciativa
	# pode mudar de lado mesmo sem knockdown.
	r *= 1.0 - 0.14 * float(s[i]["shock"]) - 0.085 * float(s[i]["guard_load"])
	r *= 1.0 - 0.19 * float(s[i].winded) - 0.065 * float(s[i].sting)
	# O tipo dá o volume e o atleta real bate acima ou abaixo da média do tipo dele, como bateu no UFC (RealRep).
	r *= _style[i].x * (_work[i].x * float(_own[i]) if _by_ufc() else (1.0 + 0.14 * _tr(i, "volume")) * float(_pace[i]))
	if not adjustments.is_empty():
		var read := adjustments[i]
		var following := (0.106 + 0.086 * _tr(i, "volume")) * float(s[i].st)
		r *= read.rate + read.opening * following * (1.0 - read.breather)
	r *= float((ROUND_PACE if _by_ufc() else ROUND_PACE_PLAYED)[clampi(round_no - 1, 0, 4)])
	if _by_ufc() and round_no != 2:
		r *= float(_habit[i]["inicio" if round_no == 1 else "fim"])
	r *= _estudo()
	# Do segundo round em diante o fôlego curto aparece. Quem tem cardio de cinco rounds
	# segura o ritmo; quem não tem, solta menos a cada round (teto de 22%).
	if round_no >= 2:
		var fade := float(round_no - 1) * 0.055 * clampf((82.0 - _at(i, "cardio")) / 70.0, 0.0, 1.0)
		r *= 1.0 - minf(0.22, fade)
	r *= 1.0 - float(_counter_risk[i]) * (0.19 - 0.055 * int(p.postura))
	# Faro de nocaute: o outro balançou e ele acelera (cada um no seu jeito).
	var opp_rock := float(s[1 - i]["rock"])
	if opp_rock > 0.15:
		r *= 1.0 + _killer(i) * opp_rock * 0.9
	r *= _urgency(i)
	return r


## Faro de nocaute (0,3 a 1,4): ousadia, coração e mão pesada. O "matador" vai com tudo; o
## cauteloso confere antes de se jogar.
func _killer(i: int) -> float:
	var k := 0.3 + 0.5 * float(pers[i].get("boldness", 0.5)) + _at(i, "coracao") / 300.0 + 0.2 * _tr(i, "power")
	if Persona.has(f[i], "matador"):
		k += 0.25
	if Persona.has(f[i], "cauteloso"):
		k -= 0.2
	return clampf(k, 0.3, 1.4)


## Leitura de sobrevivência (0,2 a 1): QI e sangue-frio. O veterano balançado amarra, segura a
## perna ou cai para a guarda; o novato troca de olho fechado.
func _savvy(i: int) -> float:
	var read := clampf(0.1 + _at(i, "qi") / 160.0 + 0.3 * float(pers[i].get("composure", 0.5)), 0.2, 1.0)
	if _pilot != null and i != control_side:
		read = clampf(read * float(Level.READ[level]), 0.1, 1.0)
	return read


## Nos dois minutos finais o córner reavalia o caminho para vencer. Estar
## dois rounds atrás exige o desfecho, mesmo ganhando o assalto. No ONE e
## no RIZIN uma boa recuperação pode virar a margem da luta inteira.
## Usa apenas ações concluídas até a pausa, sem acesso à papeleta nem sorteio.
func _read_clock() -> void:
	var rs: Array = round_stats.back()
	var time_pressure := smoothstep(round_s * 0.6, round_s - 15.0, t)
	for i in 2:
		var q := clampf((_at(i, "qi") + 30.0) / 135.0, 0.25, 0.97)
		var margin := FightStudy.margin(rs[i], rs[1 - i], q)
		var predicted: float
		if whole_fight():
			predicted = clampf((float(_observed[i]) + margin) / 9.0, -1.0, 1.0)
		else:
			var current := clampf(margin / 6.0, -1.0, 1.0)
			predicted = clampf(current - int(corner_balance[i]), -1.0, 1.0)
		# Acelerar tem custo. Sem base ou ainda atordoado é preciso se recompor.
		var capacity := (0.45 + 0.55 * float(s[i].st)) * (1.0 - clampf(float(s[i].rock) * 1.6, 0.0, 1.0))
		var chase := maxf(0.0, -predicted) * capacity * minf(1.0, _killer(i))
		var protect := maxf(0.0, predicted) * _savvy(i)
		_late_risk[i] = time_pressure * (chase - protect)


## Quem está na frente derruba e segura, quem está atrás se expõe menos: no UFC, com 2 a 0 no terceiro round, um tenta
## duas quedas e o outro nem uma. O tamanho disso e o quanto ele tenta derrubar são de cada atleta (Conduta).
func _score_shot(i: int) -> float:
	if not _by_ufc():
		return 1.0
	var mine: Dictionary = _habit[i]
	var gap := 0 if round_no < 2 else clampi(int(corner_balance[i]), -2, 1)
	return _shot_sim * float(mine["queda"]) * (1.0 + (-0.8 * gap * float(mine["na_frente"]) if gap < 0 else 0.85 * gap * float(mine["atras"])))


## No último round a leitura do intervalo perde peso à medida que o
## técnico percebe o que está acontecendo. Todos reagem ao aviso final.
func _urgency(i: int) -> float:
	var u := 1.0
	if round_no == rounds:
		if rounds > 1 and int(corner_balance[i]) > 0:
			var push := 0.12 + 0.05 * minf(2.0, float(corner_balance[i] - 1))
			u += push * (1.0 - smoothstep(round_s * 0.6, round_s - 15.0, t))
		u += _late_risk[i] * (0.31 if _late_risk[i] > 0.0 else 0.09)
	if t > round_s - 15.0:
		u *= 1.1
	return u


## O fôlego do round (st) e o esforço dos últimos segundos se recuperam em escalas
## diferentes. Quem está preso por baixo descansa menos, mesmo parado.
func _recover_effort(i: int, dt: float) -> void:
	_denied[i] *= exp(-dt * 0.053)
	_counter_risk[i] = maxf(0.0, float(_counter_risk[i]) - dt * 0.045)
	_stuffed[i] = maxf(0.0, float(_stuffed[i]) - dt * 0.024)
	_unstable[i] = float(_unstable[i]) * exp(-dt * (0.54 if pos == "solto" else 0.38))
	if pos == "solto" and _grip_load[i] > 0.0:
		_grip_load[i] = maxf(0.0, float(_grip_load[i]) - dt * (0.018 if dist == 0 else 0.011))
	var recovery := 0.065 + clampf(_at(i, "cardio"), 0.0, 100.0) * 0.0013
	if pos == "chao":
		recovery *= 0.72 if top == i else 0.42
	elif pos == "clinch":
		recovery *= 0.65
	recovery *= 1.0 - 0.32 * float(s[i].winded)
	if hurt != null:
		recovery *= 1.0 - hurt.choke(i)
	s[i]["effort"] = float(s[i]["effort"]) * exp(-dt * recovery)
	s[i]["guard_read"] = float(s[i]["guard_read"]) * exp(-dt * 0.095)


func _drain(dt: float) -> void:
	for i in 2:
		var p: Dictionary = plans[i]
		# Só desconta o tempo decorrido antes do próximo contato.
		# Quem acabou de ser abalado não se recupera retroativamente.
		s[i].rock = maxf(0.0, float(s[i].rock) - dt * 0.011 * (0.6 + _at(i, "coracao") / 120.0))
		_come_round(i, dt)
		_recover_effort(i, dt)
		if not adjustments.is_empty():
			adjustments[i].decay(dt, pos == "solto")
		_recover_contact(s[i], dt)
		if hurt != null:
			hurt.live(self, i, dt)
		var base: float = float(DRAIN_RITMO[int(p["ritmo"])]) * float(DRAIN_POSTURA[int(p["postura"])])
		if pos == "chao":
			base = 0.9 if i == top else 1.1
		var cost := dt / ROUND_S * _tank().x * base * (1.55 - _at(i, "cardio") / 100.0) * (1.0 - 0.08 * _tr(i, "volume"))
		s[i]["st"] = maxf(0.05, float(s[i]["st"]) - cost)


static func _roughness(level: float) -> Vector3:
	var last := ROUGH.size() - 1
	for n in range(1, last + 1):
		if level <= float(ROUGH[n][0]) or n == last:
			var a := Vector3(ROUGH[n - 1][1], ROUGH[n - 1][2], ROUGH[n - 1][3])
			return a.lerp(Vector3(ROUGH[n][1], ROUGH[n][2], ROUGH[n][3]), clampf(inverse_lerp(float(ROUGH[n - 1][0]), float(ROUGH[n][0]), level), 0.0, 1.0))
	return Vector3.ONE


## Duas medidas. A luta simulada segue o UFC número a número. A jogada guarda o que foi acertado com o controle na mão:
## ali quem dosa é o jogador, e a mesma conta do simulador derrubava gente demais no primeiro round.
func _by_ufc() -> bool:
	return _pilot == null and not flat_chin


func _cal(sim: float, played: float) -> float:
	return sim if _by_ufc() else played


func _tank() -> Vector3:
	if boxe != null:
		return Boxe.TANK
	return _tank_sim if _by_ufc() else TANK_PLAYED


func _spend(i: int, amount: float) -> void:
	var cost := amount * (1.5 - f[i].a("cardio") / 125.0)
	# Séries em altitude custam mais que golpes isolados.
	cost *= 1.0 + float(_thin_air[i]) * (0.04 + 0.15 * float(s[i]["effort"]))
	if not adjustments.is_empty():
		cost = adjustments[i].spend(cost, float(s[i].effort))
	if narrate:
		_work_since_beat[i] += minf(maxf(0.0, float(s[i].st) - 0.05), cost * _tank().y)
	s[i]["st"] = maxf(0.05, float(s[i]["st"]) - cost * _tank().y)
	s[i]["effort"] = minf(1.0, float(s[i]["effort"]) + cost * 22.0)


## Força de uma marca do estilo do lado `i` (0 a 1).
func _tr(i: int, t: String) -> float:
	return float((_trait[i] as Dictionary).get(t, 0.0))


# --- Em pé --------------------------------------------------------------------------------

## A saída é disputada em vários passos. O atacante corta a trajetória e o
## outro procura o lado livre. Só a troca de rota consome um novo alvo, sem
## gastar sorteios da luta nem depender da frequência dos quadros do palco.
func _footwork(dt: float) -> void:
	var d := 1 - mover
	var direction := 1.0 if mover == 0 else -1.0
	var trapped := maxf(0.0, space * direction)
	var pressure := movement != "circular"
	if t >= _next_pivot:
		var reverse := _lane_goal > 0.0 if _lane_goal != 0.0 else (f[d].southpaw != (mover == 1))
		_lane_goal = (-1.0 if reverse else 1.0) * (0.72 + 0.23 * _tr(d, "blitz"))
		_next_pivot = t + (10.0 if pressure else 15.0) + 4.5 * float(s[d].effort)
	var escape := _at(d, "movimentacao") * 0.65 + _at(d, "qi") * 0.35 + 7.0 * _tr(d, "blitz")
	var cut := _at(mover, "movimentacao") * 0.60 + _at(mover, "qi") * 0.40 + 7.0 * _tr(mover, "cage")
	var edge := clampf((escape - cut) / 42.0 - float(s[d].rock) * 0.55 - 0.23 * trapped, -1.0, 1.0)
	if not adjustments.is_empty():
		# O corte fecha a saída antes do pivô. Ameaçar sem um pé de
		# apoio ou perseguir um contragolpista em linha reta cede o ângulo.
		var block := adjustments[mover].cut * _support(mover)
		edge += 0.19 * adjustments[d].lead * _support(d) - 0.29 * block
		edge += 0.24 * adjustments[mover].breather - 0.15 * adjustments[mover].pressure
	if not adjustments.is_empty() and trapped > 0.45:
		# Ler a insistência na grade antecipa a saída. O corte só
		# melhora se o rival já mostrou o mesmo giro repetidas vezes.
		edge += 0.18 * (_expect(d, 2) - _expect(mover, 1))
	var before := lane
	var speed := maxf(0.035, 0.105 + 0.049 * edge - 0.037 * float(s[d].effort))
	speed *= 1.0 + 0.19 * _rhythm[d].z
	# A inversão exige frear e apoiar o outro pé. Integra a rampa
	# de velocidade em vez de trocar o sinal do passo instantaneamente.
	# Uma base aberta oferece uma saída pelo pé da frente. O
	# adversário que sabe fechar a grade encurta essa janela.
	var outside := _stance(d) != _stance(mover) and (_lane_goal > 0.0) == ((_stance(d) == 1) == (d == 0))
	if outside:
		speed *= 1.0 + 0.10 * (1.0 - trapped) + 0.05 * _tr(d, "blitz") - 0.06 * _tr(mover, "cage")
	var goal := _lane_goal * (1.0 - 0.55 * trapped)
	var support := _support(d) * (1.0 - 0.27 * float(s[d].sting))
	var desired := speed * signf(goal - lane) * (0.64 + 0.36 * support)
	var accel := 0.068 + 0.15 * support
	var ramp := minf(dt, absf(desired - _lane_speed) / accel)
	var next := move_toward(_lane_speed, desired, ramp * accel)
	var offset := (_lane_speed + next) * ramp * 0.5 + next * (dt - ramp)
	lane = clampf(lane + offset, minf(goal, before), maxf(goal, before))
	_lane_speed = 0.0 if is_equal_approx(lane, goal) else next
	var pivot := signf(before) != signf(lane) and absf(before) > 0.01
	var won := pivot and edge > -0.08 and movement != "recuar"
	if not adjustments.is_empty() and not ring and pivot and not won and trapped > 0.83 and movement != "recuar":
		# Perder o primeiro ângulo não condena todos os giros seguintes.
		# Só disputa a brecha depois de cruzar o eixo com apoio de fato.
		var gap := 0.25 + 0.14 * edge + 0.08 * _tr(d, "blitz") + 0.09 * float(s[mover].effort)
		won = rng.randf() < clampf(gap * support * float(s[d].st), 0.025, 0.36)
	var target := -direction * (0.46 if won else 0.0) - direction * edge * 0.56
	angle_edge = lerpf(angle_edge, target, minf(1.0, dt * 0.13))
	if pressure:
		var drive := clampf(0.009 - 0.006 * edge, 0.003, 0.015)
		if not adjustments.is_empty():
			var pace := adjustments[mover]
			drive *= (0.93 + 0.47 * pace.cut + 0.23 * pace.pressure - 0.24 * pace.caution) * _support(mover)
			if won:
				drive *= 0.28
		space = clampf(space + direction * dt * drive * (1.0 - 0.55 * minf(1.0, float(s[mover].legs))), -1.0, 1.0)
		if not won:
			round_stats.back()[mover]["pressure"] += dt
			s[mover].total.pressure += dt
	else:
		space = move_toward(space, 0.0, dt * 0.012)
	if cage and not ring and not adjustments.is_empty() and not won:
		# Ao retomar a iniciativa de costas para a grade, o primeiro
		# passo sai da linha. Se ambos só circulam, há espaço para
		# recompor a base sem atravessar quem segue apertando.
		var turned := _edge(mover, space) < 0.0
		if turned or not pressure:
			var free := mover if turned else d
			var support_step := _support(free) * (1.0 - 0.37 * float(s[free].sting))
			space = move_toward(space, 0.0, minf(0.30, dt * (0.087 if turned else 0.043) * support_step))
	if pivot and trapped > 0.45:
		_observe(mover, 1, won)
	if won and trapped > 0.45:
		space = move_toward(space, 0.0, 0.28 + 0.15 * maxf(0.0, edge))
		round_stats.back()[d]["escapes"] += 1
		s[d].total.escapes += 1


## Evita mergulhar a seco a cada lance. Uma entrada preparada pelas mãos
## ou pela reação do rival continua viável depois de uma defesa de queda.
func _shot_window(i: int, linked: bool) -> float:
	var drive := _cal(float(_shots[i]), _style[i].y)
	if int(plans[i].jogo) == 2:
		drive = maxf(drive, 0.54)
	var cost := 0.46 * float(_stuffed[i]) + 0.31 * float(_grip_load[i]) + 0.15 * float(_unstable[i])
	if linked:
		drive = lerpf(drive, 1.0, 0.24)
		cost *= 0.54
	if not adjustments.is_empty():
		drive *= adjustments[i].shot_weight(linked, pos == "clinch")
		if int(plans[i].jogo) != 0 and _signals[i].w != 0.0:
			drive *= 1.0 + 0.24 * _expect(i, 3)
		if not weapons.is_empty() and not linked and pos == "solto":
			# Parte das quedas a seco dá lugar à aproximação com as mãos.
			drive *= 0.94 - 0.11 * _tr(i, "chain")
	return drive * maxf(0.31, 1.0 - cost)


## Quem vive de queda segura o volume (o wrestler de elite tenta cinco, seis por luta); quem
## quase não sabe derrubar arrisca ainda menos.
func _shot_bias(i: int) -> float:
	return lerpf(0.6, 2.15, smoothstep(40.0, 80.0, _at(i, "queda")))


## O especialista em finalização caça mais do que a média; quem não sabe pegar quase não tenta.
func _sub_bias(i: int) -> float:
	var base := lerpf(0.7, 1.7, smoothstep(45.0, 85.0, _at(i, "finalizacao")))
	return base * sub_factor * (1.0 + 0.56 * maxf(0.0, _late_risk[i])) * (float(_habit[i]["fin"]) if _by_ufc() else 1.0)


## Pressionar requer encurtar com os dois pés. Velocidade para soltar
## golpes, sozinha, não dá o centro a quem está medindo de fora.
func _initiative(i: int, goal: int) -> float:
	var value := _rate(i) * _style[i].z
	if adjustments.is_empty():
		return value
	var read := adjustments[i]
	var drive := 0.20 * (goal - 1) + 0.25 * read.cut - 0.13 * read.lead + 0.12 * read.prepare
	drive -= 0.19 * read.caution + 0.16 * read.breather
	return value * (1.0 + drive) * _support(i)


func _tie_chance(i: int) -> float:
	var chance := 0.22 + (_at(i, "clinch") - _at(1 - i, "movimentacao")) / 250.0 + 0.06 * maxf(_tr(i, "cage"), _tr(i, "plum"))
	if adjustments.is_empty():
		return chance
	var read := adjustments[i]
	var pinned := smoothstep(0.45, 0.88, _edge(i, space)) if not ring else 0.0
	chance += 0.14 * (read.tie - 0.58) + 0.11 * read.prepare + 0.09 * pinned
	chance += 0.09 * _edge(i, angle_edge) - 0.08 * float(_grip_load[i])
	return clampf(chance * _cal(_tie_volume * float(_habit[i]["clinch"]), 1.0) * _support(i), _cal(0.03, 0.035), _cal(0.5, 0.57))


func _tick_standing(dt: float) -> void:
	# Distância: quem controla o espaço leva a luta para a sua.
	var want := [_wanted_distance(0), _wanted_distance(1)]
	var previous := dist
	if want[0] == want[1]:
		dist = want[0]
	else:
		var c := [0.0, 0.0]
		for i in 2:
			c[i] = _at(i, "movimentacao") * 0.6 + _at(i, "velocidade") * 0.25 + _at(i, "qi") * 0.15
			if int(plans[i]["postura"]) == 2 and want[i] > want[1 - i]:
				c[i] += 10.0
			# Caratê e taekwondo mandam na distância longa; o greco e o tailandês encurtam.
			if want[i] == 0:
				c[i] += 8.0 * _tr(i, "blitz")
			elif want[i] == 2:
				c[i] += 6.0 * maxf(_tr(i, "cage"), _tr(i, "plum"))
			if not adjustments.is_empty():
				var read := adjustments[i]
				if want[i] == 0:
					c[i] += 8.0 * read.lead + 5.0 * _edge(i, _span_edge)
					if not ring:
						c[i] -= 14.0 * smoothstep(0.52, 0.88, -_edge(i, space))
				elif want[i] == 2:
					c[i] += 6.0 * read.tie + 4.0 * read.cut
				c[i] = maxf(1.0, (float(c[i]) + 7.0 * _edge(i, angle_edge)) * _support(i))
		var p0: float = pow(c[0], 2.0) / (pow(c[0], 2.0) + pow(c[1], 2.0))
		dist = want[0] if rng.randf() < p0 else want[1]
	# Para cruzar as duas faixas de uma vez, a entrada tem de vencer a
	# reação. A perna castigada e a grade limitam a saída longa.
	if absi(previous - dist) == 2:
		var runner := 0 if want[0] == dist else 1
		if want[0] == want[1]:
			runner = 0 if _at(0, "velocidade") > _at(1, "velocidade") else 1
		var step := 0.26 + 0.28 * _tr(runner, "blitz") + 0.13 * _tr(runner, "scramble")
		step += (_at(runner, "movimentacao") - _at(1 - runner, "velocidade")) / 220.0
		step -= 0.25 * float(s[runner].legs) + (0.18 if cage and dist == 0 else 0.0)
		if rng.randf() > clampf(step, 0.04, 0.8):
			dist = 1
	# Pressão, recuo e saída lateral nascem da mesma disputa que decide a distância.
	mover = 0 if _initiative(0, want[0]) >= _initiative(1, want[1]) else 1
	var hurt := 1 - mover
	# Escolas de pressão (o holandês, o kyokushin, o wrestler e o greco que querem a grade) cortam o
	# octógono mesmo sem o plano agressivo; quem luta de longe (caratê, taekwondo) circula sempre.
	var presser := int(plans[mover]["postura"]) >= 1 and _tr(mover, "blitz") < 0.5 \
		and maxf(maxf(_tr(mover, "low_kicks"), _tr(mover, "cage")), maxf(_tr(mover, "chain"), _tr(mover, "tough"))) >= 0.8
	if not adjustments.is_empty():
		var read := adjustments[mover]
		var close: bool = want[mover] > want[hurt] or read.pressure > 0.23 or read.prepare > 0.29
		presser = (presser or (close and read.cut + read.tie > 0.55)) and read.breather < 0.62
	movement = "recuar" if float(s[hurt]["rock"]) > 0.25 else ("cortar" if int(plans[mover]["postura"]) == 2 or presser else "circular")
	_footwork(dt)
	# No ringue não há grade para prensar: nas cordas o árbitro separa.
	cage = absf(space) > 0.83 and not ring
	if ring and absf(space) > 0.9:
		space = 0.0
	# Sobrevivência: quem está balançado e sabe lutar amarra, entra na perna ou cola no outro para
	# ganhar tempo (o veterano faz isso por instinto; o novato troca de olho fechado).
	for i in 2:
		var rk := float(s[i]["rock"])
		if rk < 0.3 or float(s[1 - i]["rock"]) >= rk:
			continue
		var grab := maxf(_at(i, "clinch"), _at(i, "queda")) / 100.0
		if rng.randf() < rk * _savvy(i) * (0.3 + 0.5 * grab) * dt / 6.5:
			if _at(i, "queda") > _at(i, "clinch") + 8.0 and int(plans[i]["jogo"]) >= 1:
				_log(i, "info", _say(["{a} balançou e mergulha nas pernas de {b} para ganhar tempo.", "Experiente, {a} troca a trocação pela queda."], i))
				_takedown(i, false)
			else:
				_enter_clinch(i)
				if adjustments.is_empty():
					cage = absf(space) > 0.5 and not ring
				_beat("clinch", i, {"survive": true})
				_log(i, "info", _say(["{a} sente e amarra {b} para limpar a cabeça.", "Esperto, {a} cola em {b} e segura os braços.", "{a} abraça {b} e espera a cabeça voltar."], i))
			return
	# Quedas
	var order := [0, 1] if rng.randf() < 0.5 else [1, 0]
	for i: int in order:
		var intent: float = float((TD_INTENT if _by_ufc() else TD_INTENT_PLAYED)[int(plans[i]["jogo"])]) * (0.5 + _at(i, "queda") / 100.0)
		intent *= _shot_window(i, false) * float(TD_DIST[dist]) * _urgency(i) * (1.0 - 0.28 * float(s[i]["effort"]))
		if float(s[1 - i]["rock"]) > 0.4:
			intent *= 1.6
		# Sem gás, o grappler procura a queda para descansar o braço. O strikador para de mergulhar.
		if round_no >= 2 and float(s[i]["st"]) < 0.55:
			var lean := _at(i, "queda") - _at(i, "maos")
			if lean > 6.0:
				intent *= 1.35
			elif lean < -10.0:
				intent *= 0.62
		if rng.randf() < intent * _shot_scale * _shot_bias(i) * _score_shot(i) * dt / 8.1:
			_takedown(i, false)
			return
	# Clinch
	if dist == 2:
		for i: int in order:
			if int(plans[i]["distancia"]) == 2 and rng.randf() < _tie_chance(i):
				_enter_clinch(i)
				var drive := rng.randf()
				# Fechar a pegada no centro não leva os dois direto à grade.
				if adjustments.is_empty():
					var near := _edge(i, space) > 0.38
					cage = not ring and (cage or (near and drive < 0.55 + 0.3 * _tr(i, "cage")))
					if cage:
						space = _edge(i, maxf(0.84, absf(space)))
				else:
					_press_tie(i, 0.11 + 0.13 * drive)
				_observe(1-i, 2, cage)
				if narrate or reel != null:
					_beat("clinch", i, {"plum": _tr(i, "plum") >= 0.6 and not cage})
				if _tr(i, "plum") >= 0.6 and not cage:
					_log(i, "info", "%s prende %s pela nuca no clinch tailandês." % [f[i].short_name(), f[1 - i].short_name()])
				else:
					_log(i, "info", "%s amarra no clinch%s." % [f[i].short_name(), " e prensa na grade" if cage else ""])
				return
	_exchange(previous > 0 and dist == 0)


## Protege regiões castigadas sem apagar o plano nem a escola do atleta.
func _wanted_distance(i: int) -> int:
	if float(s[i]["rock"]) > 0.35:
		return 0 if float(s[i]["legs"]) + 0.47 * float(s[i].sting) < 0.8 else 2
	if float(s[i].winded) > 0.32 and _savvy(i) > 0.65:
		return 2 if _at(i, "clinch") > _at(i, "movimentacao") and int(plans[i].jogo) > 0 else 0
	if float(s[i]["legs"]) > 0.85 and _at(i, "clinch") > _at(i, "movimentacao"):
		return 2
	# Sem fôlego, quem sabe segurar procura o clinch para descansar o braço.
	if float(s[i]["st"]) < 0.28 and int(plans[i]["jogo"]) >= 1 and _at(i, "clinch") > _at(i, "movimentacao") * 0.95:
		return 2
	# Depois de uma resposta limpa ou de uma ameaça de queda, quem
	# tem mobilidade para sair volta a medir, se o plano dá essa margem.
	var wanted := int(plans[i]["distancia"])
	if wanted == 1 and int(plans[i].postura) < 2 and int(plans[i].jogo) != 2 and float(s[i].legs) < 0.54:
		var danger := float(_counter_risk[i]) + float(_level_threat[1-i]) * (0.9 - 0.53 * _tr(i, "sprawl"))
		if danger * _savvy(i) > 0.44:
			return 0
	return wanted


func _feint(att: int, low: bool = false, measure: bool = false) -> bool:
	var d := 1 - att
	low = low or int(plans[att]["alvo"]) == 2
	measure = measure and not low and pos == "solto" and dist < 2 and not adjustments.is_empty()
	_spend(att, 0.0018 if measure else 0.0012)
	var read := 0.46 + (_at(att, "qi") - _at(d, "qi")) / 220.0 + 0.08 * _tr(att, "counter")
	if _pilot != null and att == control_side:
		read -= _pilot.feint_read(self)
	var risk := 0.0
	if measure:
		risk = adjustments[att].probe_risk() * _savvy(d)
		read += 0.10 * adjustments[att].lead * _support(att) - 0.24 * risk
	var fooled := rng.randf() < clampf(read, 0.15, 0.75)
	if measure:
		var memory := adjustments[att]
		memory.probes += 1.0
		memory.refused = memory.refused * 0.54 if fooled else memory.refused + 1.0
	_observe(att, 0, fooled)
	s[d]["opening"] = 0.075 if fooled else 0.0
	if not weapons.is_empty() and fooled and not low:
		weapons[att].high = 0.62
	if narrate or reel != null:
		var data := {"ok": fooled, "z": "body" if low else "head"}
		if measure:
			data.merge({"measure": true, "move": movement, "mover": mover, "angle": angle_edge})
		_beat("finta", att, data)
	if narrate and t - _last_feint_comment >= 24.0 and commentary_rng.randf() < 0.5:
		_last_feint_comment = t
		var lines := ["{a} finta e abre a guarda de {b}.", "{a} ameaça em cima e muda o alvo.", "{b} reage cedo à finta."] if fooled else ["{b} lê a finta e mantém a base.", "{b} espera sem abrir a guarda.", "{a} ameaça, mas {b} não compra a finta."]
		_log(att, "info", I18n.t(_say(lines, att)))
	# Uma finta lida pode ser interceptada; não é um bônus gratuito de precisão.
	# No controle direto o rival precisa preparar a resposta à vista do jogador.
	var counter := 0.25 if int(plans[d]["contra"]) == 1 else 0.0
	if measure and not fooled:
		counter = (counter + 0.20 * risk + 0.10 * _tr(d, "counter")) * _support(d) * float(s[d].st)
	if not fooled and _pilot == null and counter > 0.0 and rng.randf() < counter:
		_strike(d, 0, true, "jab")
		return false
	return true


func _line_weight(i: int, zone: String, awareness: float) -> float:
	var idx := 0 if zone == "head" else (1 if zone == "body" else 2)
	return 1.0 - minf(0.69, _denied[i][idx] * awareness * 0.69)


func _exchange(reopened := false) -> void:
	var r: Array[float] = [_rate(0), _rate(1)]
	var tot: float = r[0] + r[1]
	var pause := 0.22 / maxf(0.4, tot)
	var wait := rng.randf()
	if wait < pause:
		# Com espaço, uma pausa também serve para testar a reação.
		# O teste sozinho não deixa uma abertura para a próxima troca.
		if not adjustments.is_empty() and dist < 2:
			var lead := 0 if wait < pause * 0.5 else 1
			var read := adjustments[lead]
			var ready := read.probe_rate(dist) * _support(lead) * float(s[lead].st)
			if ready > 0.04 and int(plans[lead].alvo) != 2 and float(s[lead].rock) < 0.2:
				s[0].opening = 0.0
				s[1].opening = 0.0
				_feint(lead, false, true)
				s[1-lead].opening = 0.0
				return
		_beat("estudo", -1)
		if narrate and commentary_rng.randf() < 0.18:
			var i := commentary_rng.randi_range(0, 1)
			_log(i, "info", _say(["{a} finta e circula.", "{a} mede a distância.", "{a} corta o caminho de {b}.", "Estudo dos dois no centro do octógono."], i))
		return
	var lead_rate := pow(r[0], RATE_SHARE)
	var att := 0 if rng.randf() < lead_rate / maxf(0.001, lead_rate + pow(r[1], RATE_SHARE)) else 1
	var d := 1 - att
	s[0]["opening"] = 0.0
	s[1]["opening"] = 0.0
	if not weapons.is_empty():
		weapons[att].start()
		weapons[d].start()
	var feint_chance := 0.07 + _at(att, "qi") / 650.0
	if not adjustments.is_empty():
		# A finta custa energia e pode provocar a resposta de quem
		# antecipou a mudança de nível. Usa a mesma rolagem do lance.
		feint_chance += 0.21 * adjustments[att].caution + 0.16 * adjustments[att].prepare
		if not weapons.is_empty() and att != control_side:
			var observation := weapons[att].habits
			var confidence := observation.confidence(t, _savvy(att), weapons[att].strain)
			if observation.key in ["slip", "check"]:
				feint_chance += 0.23 * confidence
		if _signals[att].x != 0.0:
			feint_chance *= 1.0 + 0.60 * _expect(att, 0)
	var measure := 0.0
	if not adjustments.is_empty() and int(plans[att].alvo) != 2 and float(s[att].rock) < 0.23:
		measure = adjustments[att].probe_rate(dist) * _support(att)
		if reopened:
			measure *= 1.6
	var probe := clampf((feint_chance + measure) * float(s[att]["st"]), 0.0, 1.0)
	# Parte das fintas altas já previstas vira medição, sem somar
	# mais ações. O mesmo sorteio separa o teste, a finta e o ataque.
	if measure > 0.0:
		measure += feint_chance * (0.24 + 0.48 * adjustments[att].lead) * (1.0 - adjustments[att].probe_risk())
	var roll := rng.randf()
	if roll < probe:
		if _trace != null:
			_trace.mark(self,att,{"finta":probe,"atacar":1.0-probe},"finta","Testar a reação da guarda")
		if not _feint(att, false, roll < measure * float(s[att].st)) or finished or pos != "solto":
			return
	var combo: int = [1, rng.randi_range(2, 3), rng.randi_range(3, 5)][int(plans[att]["combinacoes"])]
	if float(s[att]["st"]) < 0.3 or float(s[att]["rock"]) > 0.3 or float(s[att].winded) > 0.32:
		combo = mini(combo, 2)
	elif float(_counter_risk[att]) > 0.39 and int(plans[att].postura) < 2:
		combo = maxi(1, combo - 1)
	# O teep de quem sabe usar: o pé da frente no peito de quem vem pressionando para a entrada.
	if _teep_stop(d, att):
		return
	# A combinação da academia dele (o 1-2-3 e o chute baixo do holandês, o chute duplo do
	# taekwondista, o jab que esconde a entrada na perna do wrestler) ou golpes soltos.
	if not adjustments.is_empty() and combo > 2:
		var response := adjustments[att]
		if response.breather > 0.56 or (response.caution > 0.49 and int(plans[att].postura) < 2):
			combo -= 1
	var school := _school_combo(att, combo)
	var n_hits := combo if school.is_empty() else (school["s"] as Array).size()
	var landed_any := false
	var missed_any := false
	_last_strike = ""
	_combo_school = not school.is_empty()
	var pattern := String(school.get("name", ""))
	var known := float(_patterns[d].get(pattern, 0.0))
	for k in n_hits:
		var forced := ""
		var zf := ""
		if not school.is_empty():
			var step: Array = school["parts"][k]
			forced = step[0]
			zf = step[1]
		_combo_i = k if n_hits > 1 else -1
		# A combinação treinada existe para o último golpe entrar: os primeiros mexem a guarda.
		if not school.is_empty() and n_hits >= 2 and k == n_hits - 1:
			var anticipation := minf(0.105, known * 0.04 * clampf(_at(d, "qi") / 72.0, 0.45, 1.25))
			s[d]["opening"] = float(s[d]["opening"]) + (0.09 if landed_any else 0.05) - anticipation
		var hit := _strike(att, k, false, forced, -1, zf)
		landed_any = landed_any or hit
		missed_any = missed_any or not hit
		if finished or pos != "solto":
			_combo_i = -1
			_combo_school = false
			_last_strike = ""
			return
		# Um desvio limpo abre uma janela antes do próximo golpe. Não roda
		# a saída da escola nem concede outra resposta na mesma troca.
		if not hit and k + 1 < n_hits and _intercept(d, known):
			if not pattern.is_empty():
				_patterns[d][pattern] = minf(4.0, known + 0.72)
			return
	_combo_i = -1
	_combo_school = false
	_last_strike = ""
	if not school.is_empty():
		_patterns[d][pattern] = minf(4.0, known + (1.0 if not landed_any else (0.65 if missed_any else 0.32)))
		if narrate and landed_any and commentary_rng.randf() < 0.3:
			_log(att, "info", _say([("{a} solta %s, coisa de academia." % String(school["name"])), ("%s de {a}, do jeito que se treina." % String(school["name"]).capitalize())], att))
		if _school_after(att, String(school.get("after", "")), landed_any):
			return
	# Uma sequência solta também pode abrir a perna. Nunca repetir a
	# tentativa se a escola já mandou agarrar ou se a série foi cortada.
	if not weapons.is_empty() and not school.has("after") and _switch_level(att, false):
		return
	# Resposta: contragolpe planejado ou a troca natural.
	var counter_p := 0.0
	if int(plans[d]["contra"]) == 1:
		counter_p = 0.34 + (_at(d, "velocidade") + _at(d, "defesa") - _at(att, "velocidade") - _at(att, "defesa")) / 220.0
		if int(plans[att]["postura"]) == 2 or combo >= 3:
			counter_p += 0.1
	elif int(plans[d]["postura"]) >= 1:
		counter_p = 0.18
	if missed_any:
		counter_p += 0.06 + 0.09 * float(s[att]["effort"])
	counter_p += 0.08 * _tr(d, "counter")
	# Apostar tudo nos golpes de força deixa a saída descoberta.
	counter_p += 0.12 * maxf(0.0, _late_risk[att])
	# O boxeador que tirou a cabeça da linha já sai batendo (o gancho de checagem, o direto por
	# cima); o karateca entra e sai antes de o outro responder.
	var slipped := _last_defense in ["slip", "roll"]
	if slipped:
		counter_p += 0.14 * _tr(d, "head_movement")
	counter_p *= 1.0 - 0.3 * _tr(att, "blitz")
	# Só a última defesa deixa uma janela. Um contato limpo depois de
	# uma esquiva encerra a vantagem de ter saído da linha no início.
	var ready := _support(d) * (1.0 - 0.31 * float(s[d].winded))
	if _last_defense in ["slip", "roll", "parry"]:
		counter_p += 0.13 * _savvy(d) + 0.08 * float(_unstable[att])
	elif _last_defense in ["back", "legback", "lean"]:
		ready *= 0.61 if dist == 0 else 0.82
	elif _last_defense.is_empty():
		ready *= 1.0 - 0.54 * _contact.z - 0.30 * float(s[d].shock)
	else:
		ready *= 1.0 - 0.28 * float(s[d].guard_load)
	counter_p *= clampf(ready, 0.0, 1.0)
	if rng.randf() < counter_p * (1.0 - float(s[d]["rock"])):
		# Comprometer o peso numa série que erra permite ao rival reagir
		# com a própria especialidade, inclusive mudando a fase da luta.
		if missed_any and n_hits > 1 and _react_grapple(d):
			return
		var cf := ""
		if slipped and _tr(d, "head_movement") > 0.4 and dist > 0:
			cf = "gancho" if rng.randf() < 0.55 else "direto"
		elif rng.randf() < 0.35 + 0.20 * _tr(d, "counter"):
			var options: Array = _counters[d]
			if not _secondary[d].is_empty() and rng.randf() < 0.28:
				options = _secondary[d]
			if options.size() > dist:
				var reply := String(options[dist])
				if (reply not in ELBOWS or bool(rules.get("elbows", true))) and (not reply.begins_with("chute") or float(s[d].legs) < 0.78):
					cf = reply
		_strike(d, 0, true, cf)


## A defesa precisa terminar com a base pronta para responder. Cobrir o
## rosto, recuar para fora do alcance ou estar abalado não dá essa janela.
func _intercept_chance(i: int, defense: String, known: float) -> float:
	if pos != "solto" or defense not in ["parry", "slip", "roll", "check"] or float(s[i].rock) > 0.22 or float(s[i].st) < 0.23:
		return 0.0
	var reaction := (_at(i, "velocidade") + _at(i, "qi") - _at(1-i, "velocidade") - _at(1-i, "qi")) / 440.0
	var chance := 0.075 + reaction + 0.086 * _tr(i, "counter") + 0.024 * known
	chance += 0.066 if int(plans[i].contra) == 1 else 0.0
	chance += 0.055 * float(s[1-i].effort)
	if not adjustments.is_empty():
		chance += 0.068 * adjustments[i].opening * _tr(i, "counter")
	var recovery := 1.0 - 0.65 * float(s[i].effort) - 0.25 * float(s[i].guard_load)
	if defense == "check":
		recovery *= 0.67 * (1.0 - 0.75 * minf(1.0, float(s[i].legs)))
	return clampf(chance * recovery, 0.0, 0.36)


func _count_exchange(i: int, key: String) -> void:
	round_stats.back()[i][key] += 1
	s[i].total[key] += 1


func _intercept(i: int, known: float) -> bool:
	var chance := _intercept_chance(i, _last_defense, known)
	if chance <= 0.0 or rng.randf() >= chance:
		return false
	_count_exchange(i, "intercepts")
	_reply_from = _last_defense
	var reply := "direto_cruzado" if _last_defense == "parry" else "cruzado_saida"
	if dist == 0:
		reply = "jab_encontro" if _last_defense != "check" else "jab_passo"
	elif dist == 2:
		reply = "gancho_pa" if _last_defense == "roll" else "uppercut_frente"
	elif _last_defense == "check":
		reply = "chute_baixo_resposta" if _can_return_kick(i) else "direto"
	elif _last_defense == "parry" and _skill(i, "contra") >= 62.0:
		reply = "direto_desvio"
	_combo_i = -1
	_combo_school = false
	if narrate:
		_log(i, "info", _say(["{a} lê a sequência de {b} e responde antes do próximo golpe."], i))
	_strike(i, 0, true, reply)
	_reply_from = ""
	_last_strike = ""
	return true


func _react_grapple(i: int) -> bool:
	if int(plans[i].jogo) == 0 or float(s[i].st) < 0.32 or dist == 0:
		return false
	var tie := maxf(_tr(i, "throws"), maxf(_tr(i, "cage"), _tr(i, "plum")))
	var shot := maxf(_tr(i, "chain"), _tr(i, "ride"))
	var chance := maxf(tie, shot) * (0.32 if int(plans[i].jogo) == 2 else 0.17)
	if tie <= shot or dist != 2:
		chance *= _shot_window(i, true) * LINK_VOLUME
	if chance <= 0.0 or rng.randf() > chance * (1.0 - float(s[i].effort)):
		return false
	if tie > shot and dist == 2:
		_enter_clinch(i)
		tie_edge = 0.22
		_beat("clinch", i, {"switch":false})
		if narrate:
			_log(i, "info", I18n.t("%s aproveita a sequência no vazio e amarra no clinch.") % f[i].short_name())
	else:
		_takedown(i, false, 0, true)
	return true


## O atleta segue o alvo fixado pelo jogador. Com liberdade para escolher,
## pode explorar a defesa que já observou, conforme o próprio desgaste.
func _response_weights(i: int) -> Vector3:
	if weapons.is_empty() or i == control_side or pos != "solto" or int(plans[i].alvo) != 0:
		return Vector3.ONE
	var book := weapons[i]
	return book.habits.weights(t, _savvy(i), book.strain)


## A combinação de academia que `att` solta agora, ou {} para golpes soltos. Quem pensa e treina
## combinações usa mais as da escola; a distância e a regra (cotovelos) filtram o que cabe.
func _school_combo(att: int, combo: int) -> Dictionary:
	var list: Array = (prof[att] as Dictionary).get("combos", [])
	# Caçando quem balançou, ninguém faz a sequência da academia: é bomba atrás de bomba.
	if list.is_empty() or float(s[1 - att]["rock"]) > 0.2:
		return {}
	var p := 0.28 + 0.12 * float(int(plans[att]["combinacoes"])) + 0.2 * clampf((_at(att, "qi") - 40.0) / 40.0, 0.0, 1.0)
	if rng.randf() >= p:
		return {}
	var no_elbows := not bool(rules.get("elbows", true))
	var tired := float(s[att]["st"]) < 0.3
	var look: Dictionary = _patterns[1 - att]
	var awareness := clampf(_at(att, "qi") / 72.0, 0.4, 1.25)
	var support := clampf(float(s[att].legs) * 0.36 + float(s[att].effort) * 0.45, 0.0, 0.8)
	var opts: Array = []
	var ws: Array = []
	var reaction := _response_weights(att)
	for c: Dictionary in list:
		if not (int(c.range_mask) & (1 << dist)) or (no_elbows and c.elbows):
			continue
		var steps: Array = c["parts"]
		if steps.size() > (1 if combo <= 1 else combo + 1) or (tired and steps.size() > 2):
			continue
		var w := float(c["w"]) / (1.0 + float(look.get(c["name"], 0.0)) * awareness * 0.55)
		# Um rival pode fechar a primeira linha de várias combinações
		# diferentes. A saída treinada continua intacta quando escolhida.
		var first: Array = steps[0]
		var zone: String = first[1] if first[1] != "" else STRIKES[first[0]].zone
		w *= _line_weight(att, zone, awareness)
		if c.kicks > 0:
			w *= pow(1.0 - support, int(c.kicks)) * (1.0 - float(_level_threat[1-att]) * 0.39)
		if steps.size() > 2:
			w *= 1.0 - float(_counter_risk[att]) * 0.55
		var after := String(c.get("after", ""))
		if not after.is_empty():
			w *= 1.0 - float(_grip_load[att]) * 0.48
		if after in ["shot", "guard"]:
			w *= [0.15, 1.0, 1.8][int(plans[att]["jogo"])]
		elif after == "clinch" and int(plans[att]["distancia"]) == 2:
			w *= 1.6
		if not weapons.is_empty():
			# Duas combinações que começam pelo mesmo jab podem terminar
			# em linhas opostas. A defesa, o plano e o esforço da série
			# inteira entram na escolha antes do primeiro movimento.
			var tactics := weapons[att]
			var finish: Array = steps.back()
			var spec: Dictionary = STRIKES[finish[0]]
			var aim := String(finish[1]) if finish[1] != "" else String(spec.zone)
			var target := int(plans[att].alvo)
			w *= tactics.bias[Weapons.family(finish[0], spec)]
			# O golpe da casa também aparece nas séries, não só avulso.
			if finish[0] == sigs[att] or SCHOOL_MOVE.get(finish[0], "") == sigs[att]:
				w *= 1.48
			if int(plans[att].jogo) > 0 and first[0].begins_with("chute") and spec.skill == "maos":
				w *= 1.0 + 0.49 * _tr(att, "chain") + 0.65 * adjustments[att].prepare
			if target == 0:
				w *= adjustments[att].target[Adjustment.line(aim)] * reaction[Adjustment.line(aim)]
				if steps.size() > 1 and aim != zone:
					w *= 1.0 + 0.59 * _denied[att][Adjustment.line(zone)] * awareness
			elif target == Adjustment.line(aim) + 1:
				w *= 1.57
			if steps.size() > 2:
				w *= 1.0 - 0.54 * tactics.strain
			if after in ["shot", "guard"]:
				if int(plans[att].jogo) == 0 or (after == "guard" and int(plans[att].por_baixo) != 2):
					continue
				w *= 1.0 + 0.82 * adjustments[att].prepare
		opts.append(c)
		ws.append(w)
	var i := RngUtil.weighted_index(rng, ws)
	if _trace != null and i >= 0:
		var names := []
		for option: Dictionary in opts:
			names.append(option.name)
		_trace.select_action(self,att,names,ws,names[i],"Sequência treinada para esta distância")
		if reaction != Vector3.ONE:
			_trace.pending[att]["reaction"] = weapons[att].habits.snapshot()
		_trace.sequence[att] = _trace.pending[att]
		_trace.pending[att] = {}
	return opts[i] if i >= 0 else {}


## Leitura que chegou ao intervalo. Com duas defesas completas o padrão
## segue reconhecível mesmo depois da redução de memória entre rounds.
func anticipated_sequence(att: int) -> String:
	var best := 1.2
	var seen := ""
	var patterns: Dictionary = _patterns[1 - att]
	for label: String in patterns:
		if float(patterns[label]) > best:
			best = float(patterns[label])
			seen = label
	return seen


## O que vem depois da combinação: o wrestler troca de nível e entra na perna, o judoca e o greco
## amarram. Devolve se a luta mudou de posição.
func _school_after(att: int, after: String, landed: bool) -> bool:
	if after == "" or finished or pos != "solto":
		return false
	var d := 1 - att
	if after in ["shot", "guard"]:
		if int(plans[att]["jogo"]) == 0:
			return false
		if not weapons.is_empty():
			return _switch_level(att, true)
		var ch := (0.3 + 0.3 * _tr(att, "chain") + (0.1 if landed else 0.0)) * (0.6 if int(plans[att]["jogo"]) == 1 else 1.0)
		if rng.randf() < ch * _shot_window(att, true) * LINK_VOLUME:
			# Os golpes escondem a entrada: o outro levanta a guarda e a perna fica aberta.
			s[d]["opening"] = 0.05
			if narrate and commentary_rng.randf() < 0.4:
				_log(att, "info", _say(["{a} levanta a guarda de {b} com as mãos e troca de nível.", "Os socos de {a} escondem a entrada na perna."], att))
			_takedown(att, false, 0, true)
			s[d]["opening"] = 0.0
			return true
	elif after == "clinch":
		var ch2 := 0.25 + (_at(att, "clinch") - _at(d, "movimentacao")) / 200.0 + 0.2 * maxf(_tr(att, "cage"), _tr(att, "throws"))
		if not weapons.is_empty():
			var read := weapons[att]
			if read.withdrew and dist == 0:
				return false
			ch2 *= (0.57 if read.reversed or read.withdrew else 1.0 + 0.14 * read.high)
			ch2 *= 1.0 - 0.32 * read.strain
		if rng.randf() < clampf(ch2, 0.1, 0.7):
			_enter_clinch(att)
			if adjustments.is_empty():
				cage = rng.randf() < 0.45 + 0.3 * _tr(att, "cage") and not ring
			else:
				_press_tie(att, rng.randf_range(0.12, 0.25) * (1.0 if landed else 0.57))
			if narrate or reel != null:
				_beat("clinch", att, {})
			_log(att, "info", _say(["{a} bate para entrar e já amarra {b} pela pegada.", "{a} usa os socos para fechar a distância e agarra {b}."], att))
			return true
	return false


## Entrada na perna depois de um golpe. A série treinada pode terminar
## numa tentativa ruim. A improvisada exige uma guarda alta observável.
func _switch_level(i: int, trained: bool) -> bool:
	var game := int(plans[i].jogo)
	if game == 0 or finished or pos != "solto" or float(s[i].rock) > 0.29:
		return false
	var read := weapons[i]
	var gap := read.entry(dist, float(s[i].st), _support(i))
	var chain := _tr(i, "chain")
	var chance: float
	if trained:
		chance = (0.38 + 0.30 * chain) * (0.43 + 1.05 * gap)
	else:
		if gap < 0.40 or dist == 0 or (game == 1 and chain < 0.15 and _cal(float(_shots[i]), _style[i].y) < 0.48):
			return false
		var drive := 0.15 + 0.10 * chain + 0.16 * adjustments[i].prepare
		if read.chained:
			drive += 0.16
		chance = drive * gap * _shot_scale * _cal(_shot_sim * float(_habit[i]["queda"]), 1.0)
	chance *= (0.60 if game == 1 else 1.0) * _shot_window(i, true) * LINK_VOLUME
	chance *= 1.0 - 0.40 * read.strain
	# Só procurar a perna se a guarda realmente ficou presa nesta troca.
	if gap > 0.0 and i != control_side:
		var confidence := read.habits.confidence(t, _savvy(i), read.strain)
		if read.habits.key == "shell":
			chance *= 1.0 + 0.55 * gap * confidence
	if rng.randf() >= minf(0.87, chance):
		return false
	var other := 1 - i
	# A entrada precipitada não recebe a mesma vantagem da bem escondida.
	var linked := gap >= 0.32
	var attempts := int(s[i].total.td_att)
	if linked:
		s[other].opening = 0.064 * gap
		if narrate and commentary_rng.randf() < 0.42:
			var text := "{a} prende a guarda de {b} em cima e muda de nível."
			if read.chained:
				text = "{a} chuta, volta com a mão e já busca as pernas de {b}."
			_log(i, "info", _say([text], i))
	_takedown(i, false, 0, linked)
	if linked and int(s[i].total.td_att) > attempts:
		read.prepared += 1
		read.improvised += int(not trained)
		read.kick_entries += int(read.chained)
	s[other].opening = 0.0
	return true


## Teep de parada: quem tem o chute frontal da escola (muay thai, caratê, savate, sanda) põe a
## sola no peito de quem vem pressionando. Se entra, a entrada morre ali.
func _teep_stop(d: int, att: int) -> bool:
	var tp := _tr(d, "teep")
	if tp <= 0.0 or dist == 2 or float(s[d]["rock"]) > 0.3:
		return false
	var press := 1.6 if int(plans[att]["postura"]) == 2 else (1.0 if int(plans[att]["distancia"]) >= 1 else 0.5)
	if rng.randf() >= 0.07 * tp * press:
		return false
	var hit := _strike(d, 0, true, "chute_frontal", 0)
	if hit and not finished and pos == "solto" and narrate and commentary_rng.randf() < 0.5:
		_log(d, "info", _say(["{a} para a entrada de {b} com o teep no peito.", "Sola do pé de {a} no peito: {b} tem de começar de novo.", "{b} vem para cima e encontra o teep de {a}."], d))
	return hit or finished or pos != "solto"


func _can_return_kick(i: int) -> bool:
	return _support(i) > 0.73 and float(s[i].sting) < 0.32 and _skill(i, "chute") >= _at(i, "maos") - 3.0


## O plano muda de round em round, mas a janela muda a cada lance.
## Nunca guardar este multiplicador na tabela da escola.
func _window(i: int, kind: String, counter: bool) -> float:
	var opponent := 1 - i
	var closing := movement == "cortar" and mover == opponent
	var pinned := cage and space * (1.0 if i == 1 else -1.0) > 0.76
	match kind:
		"direto_desvio":
			return 2.2 if counter else (0.83 if closing and _combo_i <= 0 else 0.0)
		"chute_baixo_resposta":
			return 2.65 if counter and _can_return_kick(i) else 0.0
		"chute_panturrilha_interno":
			return 1.66 if _stance(i) != _stance(opponent) else 0.66
		"gancho_gazela", "chute_frontal_salto":
			if pinned or closing or float(s[i].st) < 0.42 or _support(i) < 0.72 or _combo_i > 1:
				return 0.0
			return (1.12 if mover == i else 0.62) * (1.0 - 0.82 * float(_level_threat[opponent]))
		"chute_medio_saida":
			return 0.0 if pinned else (1.6 if _combo_i > 0 or closing else 0.48)
		"chute_alto_chicote":
			return _support(i) * (1.64 if s[opponent].guard_zone == "body" else 0.74)
		"joelhada_puxada":
			return 0.0 if _grip_load[i] > 0.64 else (1.32 if closing else 0.7)
		"uppercut_circular":
			return 1.0 + 0.75 * float(_level_threat[opponent])
		"overhand_curto", "cotovelada_corpo":
			return 1.34 if cage else 0.86
		"jab_corpo_passo":
			return 0.53 if closing else (1.4 if s[opponent].guard_zone == "head" else 0.9)
	return 1.0


func _pick_strike(i: int, zone_dist: int, counter: bool = false) -> String:
	# O peso de cada golpe é o mesmo de sempre: a parte fixa na luta (estilo, jeito, alvo do plano,
	# golpe preferido, regra das cotoveladas) vem pronta de `_strike_table`; aqui entra só o que muda
	# no lance (fôlego, pernas, distância das mãos e dos pés, o castigo no outro, a emenda).
	var alvo := int(plans[i]["alvo"])
	var tb: Array = _strike_table(i, zone_dist, alvo)
	var keys: Array = tb[0]
	var sw: PackedFloat64Array = tb[1]
	var fl: PackedInt32Array = tb[2]
	var cost: PackedFloat64Array = tb[3]
	var zones: Array = tb[4]
	var skills: Array = tb[5]
	var kick_k := pow(clampf(_at(i, "chutes") / maxf(20.0, _at(i, "maos")), 0.4, 2.2), 1.6) * maxf(0.25, 1.0 - float(s[i]["legs"]) * 0.45)
	# O chute na perna é de todo mundo: no UFC até o pancadeiro tira dali um em cada cinco acertos.
	var shin_k := lerpf(1.0, kick_k, 0.45)
	var clinch_k := clampf(_at(i, "clinch") / 60.0, 0.3, 1.8)
	var fatigue75 := (1.0 - float(s[i]["st"]) + 0.32 * float(s[i]["effort"])) * 75.0
	var zone_k := {}
	var reaction := Vector3.ONE if counter else _response_weights(i)
	if alvo == 0:
		var qi := _at(i, "qi")
		var opp: Dictionary = s[1 - i]
		for z: String in ["head", "body", "legs"]:
			zone_k[z] = (1.0 + minf(0.4, float(opp.get(z, 0.0)) * qi / 200.0)) * _line_weight(i, z, qi / 72.0)
		if not adjustments.is_empty() and pos == "solto":
			var focus := adjustments[i].target * reaction
			zone_k.head *= focus.x
			zone_k.body *= focus.y
			zone_k.legs *= focus.z
	var tactics := not weapons.is_empty() and pos == "solto"
	var bias := weapons[i].bias if tactics else PackedFloat32Array()
	if tactics and alvo == 0 and _combo_i > 0:
		# O golpe baixo acompanhado de contato traz a mão de volta por
		# cima. A guarda levantada pelo jab deixa a costela e a base.
		var previous := weapons[i]
		zone_k.head *= 1.0 + 0.52 * previous.low
		zone_k.body *= 1.0 + 0.42 * previous.high
		zone_k.legs *= 1.0 + 0.48 * previous.high
	var has_follow := _combo_i > 0 and FOLLOW.has(_last_strike)
	# Após o passo para trás, a escolha passa a favorecer armas que
	# ainda chegam. Uma sequência fechada da escola mantém seus golpes.
	if tactics and _combo_i > 0 and weapons[i].withdrew and _last_strike.begins_with("jab") and zone_dist == 0:
		kick_k *= 1.0 + 1.75 * _support(i) * _savvy(i)
		has_follow = false
	var caution := float(_counter_risk[i]) * 0.45 + 0.29 * float(_level_threat[1-i])
	kick_k *= 1.0 - 0.41 * float(_level_threat[1-i])
	shin_k *= 1.0 - 0.41 * float(_level_threat[1-i])
	var follow: Dictionary = FOLLOW[_last_strike] if has_follow else {}
	# Caçando quem balançou: golpe de força; o jab e o chute de medir somem.
	var hunt := float(s[1 - i]["rock"]) * _killer(i)
	hunt = maxf(hunt, 0.58 * _late_risk[i])
	# Leitura: quem pensa troca a arma que o outro já está lendo.
	var read: Dictionary = s[1 - i]["seen"]
	var wits := clampf(_at(i, "qi") / 70.0, 0.4, 1.4)
	var n_all := keys.size()
	var weights: Array = []
	weights.resize(n_all)
	for n in n_all:
		var w: float = sw[n]
		if w <= 0.0:
			weights[n] = 0.0
			continue
		var flag := fl[n]
		if tactics:
			w *= bias[flag >> FAMILY_SHIFT]
		if flag & SK_SITUATIONAL:
			w *= _window(i, keys[n], counter)
		if flag & SK_KICK:
			w *= shin_k if zones[n] == "legs" and _by_ufc() else kick_k
		if flag & SK_CLINCH:
			w *= clinch_k
		if flag & SK_SPIN:
			w *= clampf((_at(i, String(skills[n])) - 45.0) / 30.0, 0.05, 1.5)
		if hunt > 0.1:
			if flag & SK_POWER:
				w *= 1.0 + 1.2 * hunt
			elif flag & SK_MEASURE:
				w *= maxf(0.3, 1.0 - hunt)
		if not read.is_empty():
			var seen := float(read.get(keys[n], 0))
			if seen > 3.0:
				w /= 1.0 + (seen - 3.0) * 0.05 * wits
		if fatigue75 > 0.0:
			w *= maxf(0.2, 1.0 - fatigue75 * cost[n])
		if alvo == 0:
			w *= float(zone_k[zones[n]])
			if zones[n] == s[1 - i]["guard_zone"]:
				w *= 1.0 - 0.42 * float(s[1 - i]["guard_read"]) * wits
		if has_follow:
			w *= float(follow.get(keys[n], FOLLOW_OTHER))
		if _combo_i > 0 and keys[n] == _last_strike and not _last_strike.begins_with("jab"):
			w *= 0.08
		if caution > 0.0:
			if flag & SK_SPIN:
				w *= 1.0 - caution
			elif flag & SK_MEASURE:
				w *= 1.0 + caution
		weights[n] = w
	var pick := RngUtil.weighted_index(rng, weights)
	if _trace != null and pick >= 0:
		var reason := "Repertório de %s distância" % ["longa","média","curta"][zone_dist]
		if counter:
			reason = "Janela de contragolpe"
		elif has_follow:
			reason = "Continuação após " + _last_strike
		elif alvo != 0:
			reason = "Alvo do córner · " + FightPlan.label_of("alvo",alvo)
		elif hunt > 0.1:
			reason = "Pressionar pela interrupção"
		_trace.select_action(self,i,keys,weights,keys[pick],reason)
		if reaction != Vector3.ONE:
			_trace.pending[i]["reaction"] = weapons[i].habits.snapshot()
	return String(keys[pick]) if pick >= 0 else ""


## Variações herdam a preferência da escola pela técnica de origem.
const SCHOOL_MOVE := {
	"jab_corpo_passo": "jab", "direto_desvio": "direto", "gancho_gazela": "gancho",
	"uppercut_circular": "uppercut", "overhand_curto": "overhand",
	"chute_panturrilha_interno": "chute_panturrilha", "chute_baixo_resposta": "chute_baixo",
	"chute_frontal_salto": "chute_frontal", "chute_alto_chicote": "chute_alto", "chute_medio_saida": "chute_corpo",
	"joelhada_puxada": "joelhada", "cotovelada_corpo": "cotovelada",
	"jab_finta": "jab",
	"jab_vertical": "jab",
	"jab_ombro": "jab",
	"direto_esquiva": "direto",
	"direto_troca": "direto",
	"direto_plexo": "direto",
	"overhand_passo": "overhand",
	"gancho_pivo": "gancho",
	"gancho_ombro": "gancho_tras",
	"uppercut_intercepta": "uppercut",
	"uppercut_curto": "uppercut",
	"cruzado_finta": "gancho",
	"chute_baixo_passo": "chute_baixo",
	"chute_baixo_externo": "chute_baixo",
	"chute_panturrilha_troca": "chute_panturrilha",
	"chute_frontal_passo": "chute_frontal",
	"chute_frontal_troca": "chute_frontal",
	"chute_lateral_tras": "chute_lateral",
	"chute_medio_troca": "chute_troca",
	"chute_medio_pivo": "chute_corpo",
	"chute_alto_passo": "chute_alto",
	"chute_pergunta_frente": "chute_pergunta",
	"joelhada_entrada": "joelhada",
	"joelhada_tras": "joelhada",
	"joelhada_coxa_interna": "joelhada_coxa",
	"cotovelada_cruzada": "cotovelada",
	"cotovelada_subida": "cotovelada_ascendente",
	"cotovelada_corte": "cotovelada",
	"jab_peito": "jab",
	"jab_angulo": "jab",
	"direto_alto": "direto",
	"direto_baixo": "direto",
	"gancho_retorno": "gancho",
	"gancho_interno": "gancho_tras",
	"uppercut_saida": "uppercut",
	"uppercut_costela": "uppercut",
	"cruzado_salto": "gancho",
	"chute_baixo_dentro": "chute_interno",
	"chute_panturrilha_frente": "chute_panturrilha",
	"chute_joelho_falso": "chute_frontal",
	"chute_costela": "chute_corpo",
	"chute_pontape": "chute_frontal",
	"chute_alto_troca": "chute_alto",
	"joelhada_coxa_frente": "joelhada",
	"joelhada_lateral": "joelhada",
	"cotovelada_interna": "cotovelada",
	"cotovelada_recuo": "cotovelada",
	"soco_cintura": "gancho",
	"jab_recuo": "jab",
	"direto_passo": "direto",
	"gancho_longo": "gancho",
	"cruzado_corpo": "gancho_tras",
	"overhand_frente": "overhand",
	"chute_lateral_passo": "chute_lateral",
	"chute_redondo_frente": "chute_corpo",
	"chute_baixo_recuo": "chute_baixo",
	"joelhada_diagonal": "joelhada",
	"cotovelada_volta": "cotovelada",
	"jab_encontro": "jab", "direto_cruzado": "direto", "gancho_pa": "gancho",
	"chute_baixo_troca": "chute_baixo", "chute_lateral_alto": "chute_lateral", "chute_chicote": "chute_frontal",
	"joelhada_longa": "joelhada", "cotovelada_passo": "cotovelada"
}


## A parte fixa do peso de cada golpe, por lado, distância e alvo do plano (o plano muda entre os
## rounds; a tabela de cada combinação fica guardada na luta): [golpes, peso fixo, marcas, custo,
## zona, perícia do golpe plástico].
func _strike_table(i: int, zone_dist: int, alvo: int) -> Array:
	var key := zone_dist * 10 + alvo
	var cache: Dictionary = _sk[i]
	if cache.has(key):
		return cache[key]
	var pool: Dictionary = POOL[zone_dist]
	var keys: Array = pool.keys()
	var sw := PackedFloat64Array()
	var fl := PackedInt32Array()
	var cost := PackedFloat64Array()
	var zones: Array = []
	var skills: Array = []
	var low_k := 1.0 + 0.8 * _tr(i, "low_kicks")
	var body_k := 1.0 + 0.5 * _tr(i, "body")
	var no_elbows := not bool(rules.get("elbows", true))
	var zone_k: Dictionary = prof[i].get("zone", {})
	var aim: Dictionary = (ROUND_AIM if _by_ufc() else ROUND_AIM_PLAYED)[clampi(round_no - 1, 0, 4)]
	var work := _work[i] if _by_ufc() else Vector4.ONE
	for k: String in keys:
		var sp: Dictionary = STRIKES[k]
		var z: String = sp["zone"]
		var school: String = SCHOOL_MOVE.get(k, k)
		var w: float = float(pool[k]) * Styles.strike_mult(prof[i], school)
		if zone_dist == 0 and school in ["jab", "direto", "chute_frontal", "chute_lateral"]:
			w *= 1.0 + 0.22 * _edge(i, _height_edge if k.begins_with("chute") else _span_edge)
		elif zone_dist == 2 and school in ["gancho", "uppercut", "soco_curto"]:
			w *= 1.0 - 0.17 * _edge(i, _span_edge)
		if z == "legs" and k.begins_with("chute"):
			w *= low_k
		if z == "body":
			w *= body_k
		w *= float(zone_k.get(z, 1.0)) * float(aim[z]) * (work.y if z == "head" else (work.z if z == "body" else work.w))
		w *= Persona.strike_k(f[i], k, z)
		var accent: Vector3 = _rhythm[i]
		if school in ["jab", "direto", "chute_frontal", "chute_lateral"]:
			w *= 1.0 + accent.x - 0.4 * accent.y
		elif school in ["gancho", "gancho_tras", "chute_alto", "overhand", "uppercut"]:
			w *= 1.0 - 0.69 * accent.x + accent.y
		elif k in SPINNING:
			# A escola que treina giros preserva esse repertório à medida
			# que cresce a variedade de chutes retos e circulares.
			w *= (1.0 + accent.y * 1.8) * (1.0 + 0.56 * _tr(i, "spin"))
		if alvo == 1 and z == "head":
			w *= 1.6
		elif alvo == 2 and (z == "body" or k in ["gancho", "direto"]):
			w *= 1.7
		elif alvo == 3 and z == "legs":
			w *= 3.0
		if k == sigs[i]:
			w *= 2.2
		if k in ELBOWS and no_elbows:
			w = 0.0
		var flag := 0
		if APPROACH.has(k):
			flag |= SK_SITUATIONAL
			flag |= SK_MEASURE if float(sp.pow) < 0.56 else SK_POWER
		if k.begins_with("chute"):
			flag |= SK_KICK
		if sp["skill"] == "clinch":
			flag |= SK_CLINCH
		if k in SPINNING or k in ["joelhada_voadora", "superman", "chute_machado", "chute_frontal_rosto", "chute_pergunta", "chute_gancho"]:
			flag |= SK_SPIN
		if k in ["cotovelada_cruzada", "cotovelada_corte", "joelhada_tras", "gancho_ombro", "chute_alto_passo", "direto_alto", "cruzado_salto", "chute_joelho_falso", "chute_costela", "chute_alto_troca", "cotovelada_interna", "cotovelada_recuo", "overhand_frente", "gancho_longo", "direto_passo", "direto_cruzado", "chute_lateral_alto", "joelhada_longa", "gancho", "gancho_tras", "overhand", "uppercut", "direto", "chute_alto", "joelhada", "cotovelada"]:
			flag |= SK_POWER
		elif k in ["chute_panturrilha_troca", "chute_baixo_passo", "jab_vertical", "jab_peito", "jab_angulo", "chute_baixo_dentro", "chute_pontape", "joelhada_coxa_frente", "soco_cintura", "jab_recuo", "chute_lateral_passo", "chute_baixo_recuo", "jab_encontro", "chute_chicote", "jab", "chute_baixo", "chute_panturrilha", "chute_interno", "chute_frontal", "chute_obliquo"]:
			flag |= SK_MEASURE
		if flag & SK_MEASURE:
			w *= 1.0 + 0.32 * _tr(i, "volume") + 0.26 * _tr(i, "blitz")
		elif flag & SK_POWER:
			w *= 1.0 + 0.36 * _tr(i, "power")
		if not weapons.is_empty():
			flag |= Weapons.family(k, sp) << FAMILY_SHIFT
		sw.append(w)
		fl.append(flag)
		cost.append(float(sp["cost"]))
		zones.append(z)
		skills.append(String(sp["skill"]))
	var tb := [keys, sw, fl, cost, zones, skills]
	cache[key] = tb
	return tb


## Um golpe de `att`. Devolve se acertou.
## A guarda se ajusta ao alvo recente e cobra um tempo para mudar de linha.
## A memória de um golpe específico (seen) continua valendo a luta inteira.
func _read_line(d: int, zone: String, peek := false) -> float:
	var same := String(s[d]["guard_zone"]) == zone
	var recent := float(s[d]["guard_read"])
	var focus := clampf(_at(d, "qi") / 80.0, 0.4, 1.15) * (1.0 - 0.55 * float(s[d]["effort"]))
	if not peek:
		s[d]["guard_zone"] = zone
		s[d]["guard_read"] = minf(1.0, (recent if same else 0.0) + 0.38)
	return (-0.075 if same else 0.037) * recent * focus


## Choque unidimensional na normal do contato. Massas efetivamente acopladas
## em kg, velocidade de fechamento em m/s, restituição entre 0 e 1.
## Retorna impulso (N s), energia dissipada (J) e variação de velocidade do alvo.
static func _collision(a: float, b: float, speed: float, bounce: float) -> Vector3:
	if a <= 0.0 or b <= 0.0 or speed <= 0.0:
		return Vector3.ZERO
	var reduced := a * b / (a + b)
	var e := clampf(bounce, 0.0, 1.0)
	var impulse := (1.0 + e) * reduced * speed
	return Vector3(impulse, 0.5 * reduced * speed * speed * (1.0 - e * e), impulse / b)


## Quanto do corpo ainda consegue se firmar neste instante da troca.
func _support(i: int) -> float:
	var base := float(_grip_load[i]) if pos == "chao" else float(s[i].legs)
	return clampf(1.0 - 0.22 * base - 0.17 * float(s[i].effort) - 0.22 * float(s[i].shock) - 0.39 * float(_unstable[i]), 0.25, 1.0)


## Massa acoplada, deslocamento relativo e duração da animação.
## A calibração compartilha a energia do motor: a mesma potência pode
## deslocar o corpo todo ou produzir um contato curto de menos impulso.
const APPROACH := {
	"jab_corpo_passo": Vector3(0.049, 1.08, 1.05),
	"direto_desvio": Vector3(0.069, 0.95, 0.96),
	"gancho_gazela": Vector3(0.103, 1.25, 1.23),
	"uppercut_circular": Vector3(0.072, 0.84, 1.04),
	"overhand_curto": Vector3(0.081, 0.86, 0.94),
	"chute_panturrilha_interno": Vector3(0.116, 0.93, 0.96),
	"chute_baixo_resposta": Vector3(0.133, 1.06, 0.92),
	"chute_frontal_salto": Vector3(0.178, 1.45, 1.19),
	"chute_alto_chicote": Vector3(0.109, 0.86, 0.96),
	"chute_medio_saida": Vector3(0.132, 0.97, 1.05),
	"joelhada_puxada": Vector3(0.136, 0.72, 1.11),
	"cotovelada_corpo": Vector3(0.082, 0.64, 0.91),
}


func _reaction(i: int, hit: Vector3, rebound: float, travel: float, scale: float) -> void:
	var d := 1 - i
	var recoil := clampf(hit.x * rebound / maxf(30.0, float(night_mass[i])) * (1.6 - 0.6 * _support(i)), 0.0, 1.0)
	var shift := clampf(hit.z * travel * (1.85 - 0.85 * _support(d)), 0.0, 1.0)
	_contact = Vector3(clampf(hit.x / scale, 0.0, 1.0), recoil, shift)
	_unstable[i] = minf(1.0, float(_unstable[i]) + 0.36 * recoil)
	_unstable[d] = minf(1.0, float(_unstable[d]) + 0.78 * shift)


## Aproximação de jogo. A potência já incorpora peso relativo, fadiga,
## movimento e tempo da resposta. A referência de 110 J por ponto serve
## apenas à calibração. Não estima lesões ou medições reais de um atleta.
func _impact(i: int, kind: String, zone: String, power: float, quality: float, defense: String = "") -> float:
	var d := 1 - i
	var guard := defense in ["block", "check", "cover", "parry"]
	if not defense.is_empty() and not guard:
		_impact_kind = "miss"
		_contact = Vector3.ZERO
		var lost := 0.096 if kind in ["gancho_gazela", "chute_frontal_salto"] else 0.035
		_unstable[i] = minf(1.0, float(_unstable[i]) + lost * power)
		return 0.0
	_impact_kind = "clean" if quality > 0.74 else ("glance" if quality < 0.23 else "damped")
	var limb := 0.078
	if APPROACH.has(kind):
		limb = APPROACH[kind].x
	elif kind.begins_with("jab"):
		limb = 0.042
	elif kind.begins_with("chute"):
		limb = 0.145
	elif kind.begins_with("joelhada"):
		limb = 0.115
	elif kind.begins_with("cotovel"):
		limb = 0.094
	var ground := pos == "chao"
	if pos == "clinch":
		limb *= 0.83
	var target := 0.52 if zone == "body" else (0.26 if zone == "legs" else 0.22)
	if ground:
		target += 0.21
	elif cage:
		target += 0.07
	var ma := maxf(30.0, float(night_mass[i])) * limb
	var md := maxf(30.0, float(night_mass[d])) * target
	# Só a componente normal dissipa energia. Um desvio tangencial conserva
	# a trajetória, uma guarda rígida devolve mais impulso ao atacante.
	var q := clampf(quality, 0.0, 1.0)
	var normal := 0.825 + 0.257 * q + 0.035 * q * (1.0 - q)
	# O contato tangencial raspa a superfície. Quase todo o impulso
	# de um acerto central é conservado, sem bônus no golpe pleno.
	normal -= 0.142 * (1.0 - smoothstep(0.0, 0.63, q))
	if ground:
		normal += 0.009
	if guard:
		_impact_kind = "block"
		normal = 0.28 if defense == "parry" else (0.78 if defense == "check" else 0.56)
	var speed := sqrt(220.0 * maxf(0.0, power) * (1.0 / ma + 1.0 / md)) * normal
	var hit := _collision(ma * (0.83 + 0.17 * _support(i)), md * (0.90 + 0.1 * _support(d)), speed, 0.34 if guard else 0.13)
	if guard and defense != "check":
		# Mede o esforço pelo contato absorvido, inclusive por baixo no chão.
		# O desvio já tem componente normal menor. Não penalizar duas vezes.
		var strain := hit.y / 110.0 * (0.68 if defense == "cover" else 0.82)
		s[d].guard_load = minf(1.0, float(s[d].guard_load) + strain)
	var travel := 0.047 if ground else (0.091 if cage or pos == "clinch" else 0.125)
	if APPROACH.has(kind):
		travel *= APPROACH[kind].y
	_reaction(i, hit, 0.91 if guard else 0.32, travel * (0.56 if guard else 1.0), 53.0)
	return 0.0 if guard else hit.y / (110.0 * (1.0 - 0.13 * 0.13))


## No corpo a corpo o tronco todo participa. Uma entrada defendida
## desloca menos o rival e cobra mais recuperação de quem entrou.
func _body_contact(i: int, speed: float, stopped: bool = false) -> void:
	var ma := maxf(30.0, float(night_mass[i])) * (0.40 + 0.24 * _support(i))
	var md := maxf(30.0, float(night_mass[1 - i])) * (0.78 if cage or stopped else 0.61)
	var hit := _collision(ma, md, speed, 0.16 if stopped else 0.04)
	_reaction(i, hit, 0.65 if stopped else 0.23, 0.10 if stopped else 0.28, 85.0)


## Aproxima a transferência com a razão entre as massas e a velocidade de
## aproximação, com a massa recuperada desde a pesagem.
## A categoria já tem seu próprio fator de potência. Aqui só conta a diferença.
func _transfer(att: int, kind: String, counter: bool) -> float:
	var ma := float(night_mass[att])
	var md := float(night_mass[1 - att])
	if ma <= 0.0 or md <= 0.0:
		ma = maxf(30.0, f[att].natural_kg)
		md = maxf(30.0, f[1 - att].natural_kg)
	var mass := clampf(2.0 * ma / (ma + md), 0.91, 1.09)
	var support := 1.0 - 0.045 * clampf(float(s[att].legs) + 0.6 * float(s[att].shock), 0.0, 1.0)
	if pos != "solto":
		return mass * support
	# No controle direto, a aproximação já é medida pela velocidade
	# relativa dos corpos no piso. Só a simulação precisa estimá-la.
	var advance := _pilot == null and movement == "cortar" and mover != att
	var closing := 1.0
	if advance:
		closing += 0.075 if kind in ["jab_encontro", "direto_cruzado", "joelhada_longa"] else 0.026
	elif _pilot == null and movement == "recuar" and mover == att and not cage:
		closing -= 0.055
	if counter and kind in ["jab_encontro", "direto_cruzado"]:
		closing += 0.038
	return mass * support * closing


## Margem relativa: a mesma rolagem decide contato e transferência de força.
## Um golpe de baixa precisão também pode entrar em cheio. A base cede com o desgaste.
func _contact_quality(i: int, acc: float, roll: float, kick: bool) -> float:
	var margin := smoothstep(0.0, 0.62, (acc - roll) / acc)
	if pos == "chao":
		return margin
	var base_loss := clampf(float(s[i]["legs"]), 0.0, 1.0)
	# O pé em trânsito e o desequilíbrio após uma colisão afetam sobretudo
	# a parte final da trajetória. O efeito desaparece ao refazer a base.
	var step := absf(_lane_speed) if mover != i and pos == "solto" else 0.0
	var unsteady := minf(1.0, float(_unstable[i]) + step * 0.78)
	return margin * (1.0 - base_loss * (0.26 if kick else 0.11)) * (1.0 - unsteady * (0.15 if kick else 0.075))


## Trabalho ativo da defesa. A guarda recebe o impulso e o pivô precisa
## frear o peso. Um golpe que já ficaria curto não força essa despesa.
func _defense_work(d: int, defense: String) -> void:
	var cost := 0.00048 + 0.00096 * _contact.x
	match defense:
		"parry": cost *= 0.58
		"check": cost += 0.00044 * (1.0 + minf(1.0, float(s[d].legs)))
		"back", "legback": cost = 0.00103
		"slip", "roll", "lean": cost = 0.00074
	if pos == "chao":
		cost *= 0.75
	_spend(d, cost * (1.32 - 0.32 * _support(d)))


## A previsão só considera o golpe ANTERIOR da série e o que o adversário
## fez em trocas concluídas. O erro de leitura descobre os outros alvos.
func _anticipate(d: int, idx: int, counter: bool, kind: String, zone: String) -> float:
	_anticipated = ""
	_commitment = 0.0
	if pos != "solto" or weapons.is_empty() or d == control_side:
		return 0.0
	var observer := weapons[d]
	if idx > 0 and not counter and observer.previous >= 0:
		var read := observer.prediction()
		if read.y > 0.0:
			_anticipated = ["head", "body", "legs"][int(read.x)]
			var available := (1.0 - 0.52 * float(s[d].effort)) * (1.0 - 0.68 * float(s[d].rock))
			var caution := 1.0 - 0.29 * float(pers[d].get("boldness", 0.5))
			_commitment = read.y * _savvy(d) * available * caution
			if _commitment < 0.07:
				_anticipated = ""
				_commitment = 0.0
		observer.follow(Adjustment.line(zone))
	observer.previous = -1 if counter else Weapons.family(kind, STRIKES[kind])
	return _commitment * (-0.128 if _anticipated == zone else 0.079)


## O mesmo sorteio que decidiu o erro dá a reação, tanto ao vivo como na simulação.
## A correção pela chance de acerto devolve um valor uniforme no intervalo dos erros.
func _defense_for(d: int, kind: String, zone: String, roll: float) -> String:
	if d == control_side:
		var timed := _pilot._striking.timed(self, d, kind, zone)
		if not timed.is_empty():
			return timed
	if d == control_side and zone != "legs":
		if direct_guard == "guarda":
			return "block" if zone == "head" else "cover"
		if direct_guard == "guarda_baixa" and zone == "body":
			return "cover"
		if direct_guard == "esquiva" and zone == "head" and not ducking():
			if _pilot._step.path == Pilot.Footwork.PULL:
				return "lean"
			if _pilot._step.path == Pilot.Footwork.WEAVE and Pilot.Footwork.arc(kind):
				return "roll"
			return "roll" if kind.begins_with("gancho") else "slip"
	var early := _commitment if zone == _anticipated else 0.0
	if ducking():
		# A cabeça não saiu da frente: foram as luvas. A reta se desvia, o resto morre no antebraço.
		if zone == "body":
			return "cover"
		return "parry" if roll > 0.56 - 0.22 * early and Pilot.Footwork.straight(kind) else "block"
	var mobility := clampf(0.5 + (_at(d, "movimentacao") - _at(d, "defesa")) / 75.0 - float(s[d]["effort"]) * 0.24, 0.1, 0.95)
	if zone == "legs":
		var check_skill := maxf(_tr(d, "low_kicks"), _tr(d, "plum"))
		if _pilot != null and d != control_side and pos == "solto":
			check_skill += _pilot._striking.reads_low(self, d)
		# Quem defende bem e já viu aquele chute levanta a canela na hora; perna muito castigada não sobe.
		var chance := 0.25 + check_skill * 0.58 + 0.25 * early + clampf((_at(d, "defesa") - 62.0) / 260.0, -0.10, 0.12) + 0.016 * mini(_seen_kick, 8)
		return "check" if float(s[d]["legs"]) < 0.7 and roll < clampf(chance, 0.05, 0.93) else "legback"
	if pos == "clinch":
		return "cover" if zone == "body" else "block"
	if dist == 0 and not cage and roll < 0.54 * mobility:
		return "back"
	if dist == 1 and kind.begins_with("jab") and _pilot == null and not adjustments.is_empty() and not cage:
		var chance := (0.09 + 0.21 * adjustments[d].lead) * mobility * _support(d)
		if roll < chance:
			return "back"
	if zone == "body":
		# O chute redondo no corpo também para no joelho que sobe até o cotovelo, defesa de quem veio do muay thai.
		if pos == "solto" and kind in SHIN_KICKS and float(s[d]["legs"]) < 0.55:
			if roll < 0.52 * maxf(_tr(d, "plum"), 0.8 * _tr(d, "low_kicks")) + 0.012 * mini(_seen_kick, 8):
				return "check"
		return "cover"
	if STRIKES[kind]["skill"] == "maos":
		if roll > 0.88 - 0.22 * early and kind in ["jab", "jab_passo", "jab_ascendente", "direto"]:
			return "parry"
		if roll < 0.15 + _tr(d, "head_movement") * 0.58:
			return "roll" if kind.begins_with("gancho") else "slip"
	elif not cage and roll > 0.82 and mobility > 0.44:
		return "lean"
	return "block"


## O chute que encontra osso. A canela bem colocada (parte de cima da tíbia, joelho, ponta do cotovelo) devolve o choque
## a quem chutou: dói na hora, soma castigo na perna dele e abre a resposta. Mal colocada, só divide a pancada.
## Devolve a força que voltou, de 0 a 1.
func _stop_shin(att: int, kind: String, zone: String, defense: String, power: float) -> float:
	var d := 1 - att
	# Inclui as variações de passo e de base. No chute linear a perna se recolhe com menos choque que no arco de canela.
	var hard := minf(1.0, power * 1.75) * (0.38 if kind in ["chute_obliquo", "chute_lateral_perna"] else 1.0)
	var art := maxf(_tr(d, "low_kicks"), _tr(d, "plum"))
	var early := _commitment if zone == _anticipated else 0.0
	var fit := 0.30 + 0.32 * art + clampf((_at(d, "defesa") - 60.0) / 130.0, -0.12, 0.28) + 0.18 * early + 0.012 * mini(_seen_kick, 8)
	fit -= 0.22 * float(s[d].effort) + 0.18 * clampf(float(s[d].legs), 0.0, 1.0)
	if defense == "cover":
		# No corpo quem recebe é o antebraço. O cotovelo só pega o osso quando está colado na costela.
		fit -= 0.20
	var clean := smoothstep(0.0, 1.0, clampf(fit + rng.randf_range(-0.42, 0.42), 0.0, 1.0))
	var back := hard * clean * (1.0 if defense == "check" else 0.62)
	if back < 0.05:
		return 0.0
	var numb := 1.0 - 0.34 * _tr(att, "tough")
	s[att].legs += back * CHECK_LEG * numb
	s[att].sting = minf(1.0, float(s[att].sting) + 0.62 * back * numb)
	_unstable[att] = minf(1.0, float(_unstable[att]) + 0.34 * back)
	if pos == "solto":
		# Quem sentiu guarda aquele chute por mais tempo.
		var line := 1 if zone == "body" else 2
		_denied[att][line] = minf(1.0, _denied[att][line] + 0.30 * back)
		if not adjustments.is_empty() and clean > 0.6:
			adjustments[d].opening = minf(1.0, float(adjustments[d].opening) + 0.24)
	if narrate and (back > 0.62 or commentary_rng.randf() < 0.30):
		if defense == "cover":
			_log(d, "info", _say(["O chute de {b} acerta a ponta do cotovelo de {a}, e quem sente é {b}.", "{a} cola o cotovelo na costela e a canela de {b} bate no osso."], d))
		elif back > 0.62:
			_log(d, "forte", _say(["Que defesa de {a}! A canela de {b} bate em cheio no joelho e a pisada muda.", "{a} apara no osso e {b} volta mancando!", "Canela no joelho de {a}: {b} pisa com cuidado e guarda o chute."], d))
		else:
			_log(d, "info", _say(["{a} levanta a canela e o chute de {b} bate no osso.", "{a} apara com a canela; quem sentiu foi {b}."], d))
	return back


func _edge(side: int, value: float) -> float:
	return value if side == 0 else -value


func _range_advantage(side: int, kind: String, zone: String, distance: int) -> float:
	var height := _edge(side, _height_edge)
	if pos == "clinch" or distance == 2:
		if kind.begins_with("joelhada"):
			return 0.016 * height if zone != "legs" else 0.0
		if kind.begins_with("uppercut") or kind.begins_with("gancho"):
			return -0.019 * _edge(side, _span_edge)
		return 0.0
	if kind.begins_with("chute"):
		return height * ((0.032 if distance == 0 else 0.009) + (0.012 if zone == "head" else 0.0))
	if distance == 0 and POOL[0].has(kind):
		return 0.046 * _edge(side, _span_edge)
	return 0.01 * _edge(side, _span_edge) if kind.begins_with("jab") else 0.0


## Geometria de referência para a troca automática (metros e segundos).
## Medidas entre eixos dos torsos. A cápsula do alvo antecipa a superfície
## do rosto, do tronco ou da coxa. O pé em trânsito limita a extensão.
## A esquiva muda a distância durante a preparação, sem sorteio adicional.
func _strike_window(i: int, kind: String, skill: String, zone: String, distance: int, idx: int, counter: bool) -> Vector3:
	var d := 1 - i
	var kick := skill == "chutes"
	var straight := kind.begins_with("jab") or kind.begins_with("direto")
	var step := kind.contains("passo") or kind.contains("salto") or kind in ["superman","gancho_gazela","joelhada_voadora"]
	var seconds := 0.31 if kick else (0.17 if straight else 0.23)
	seconds += (0.075 if step or kind in SPINNING else 0.0) + float(s[i].effort) * 0.055
	seconds *= clampf(1.0 + (68.0 - _at(i, "velocidade")) * 0.004, 0.8, 1.24)
	var height := clampf(float(f[i].height_cm) * 0.01, 1.45, 2.2)
	var arm := clampf(float(f[i].reach_cm) * 0.005, 0.65, 1.2)
	var extension := arm * (1.0 if straight else 0.83)
	if kick:
		extension = height * (0.56 if zone == "head" else 0.60)
	elif skill == "clinch":
		extension = 0.55 if kind.begins_with("cotovel") else 0.68
	var support := _support(i)
	extension += (0.19 if step else 0.075) * support
	if distance == 0 and POOL[0].has(kind):
		extension += (0.15 if skill == "clinch" else 0.09) * support
	elif distance > 0 and POOL[distance].has(kind):
		extension += 0.048 * support
	# Uma sequência entra com o primeiro passo. Na saída lateral,
	# projetar a posição do alvo até o instante de contato.
	var gap := (1.085 if distance == 0 else (0.84 if distance == 1 else 0.59)) * _cal(_frame_scale, 1.0)
	gap -= 0.10 if zone == "head" else (0.17 if zone == "body" else 0.22)
	gap -= minf(0.10, float(idx) * 0.045) * support
	var retreat := 0.0
	if mover == i and not counter:
		retreat = absf(_lane_speed) * 0.74 + maxf(0.0, -_edge(i, angle_edge)) * 0.3
		if movement == "recuar":
			retreat += 0.30 * _support(d)
		if cage and _edge(i, space) > 0.8:
			retreat *= 0.18
	elif counter:
		retreat = -0.19
	gap += retreat * seconds
	return Vector3(extension, gap, seconds)


## Onde o golpe vai. Os sorteios saem nesta ordem, da qual as lutas do mundo dependem.
func _aim_at(att: int, kind: String, zone: String) -> String:
	if kind in ["gancho", "direto", "gancho_tras"] and int(plans[att]["alvo"]) == 2 and rng.randf() < 0.45:
		zone = "body"
	elif kind == "jab" and rng.randf() < (0.3 if int(plans[att]["alvo"]) == 2 else 0.06) + 0.1 * _tr(att, "body"):
		# Jab na linha da cintura: mede, baixa a guarda do outro e abre a cabeça para depois.
		zone = "body"
	elif kind in ["gancho", "direto", "uppercut"] and rng.randf() < 0.3 * _tr(att, "body"):
		zone = "body"
	if kind == "joelhada" and rng.randf() < 0.35:
		zone = "head"
	if kind == "chute_giratorio" and rng.randf() < 0.25:
		zone = "head"
	return zone


## Os números da técnica, já trocados quando o piloto usa uma variação dela.
func _sheet(kind: String) -> Dictionary:
	var sp: Dictionary = STRIKES[kind]
	if _pilot != null and not _pilot._striking.variant.is_empty():
		var spec: Dictionary = Pilot.Striking.SPECIAL[_pilot._striking.variant]
		return {"skill":sp.skill, "zone":sp.zone, "pow":spec.pow, "cost":spec.cost, "acc":spec.acc}
	return sp


## Chance de acerto neste instante, antes do alcance. `seen_n` é quantas vezes o outro já viu o golpe.
## Com `peek` só olha: não gasta a brecha nem ensina a guarda de quem defende.
func _odds(att: int, kind: String, sp: Dictionary, zone: String, idx: int, counter: bool, seen_n: int, band: int, peek := false) -> float:
	var d := 1 - att
	var skill: String = sp["skill"]
	var technique := _at(att, skill)
	if skill == "maos":
		if counter:
			technique = _skill(att, "contra")
		elif kind.begins_with("jab"):
			technique = _skill(att, "jab")
		elif idx > 0:
			technique = _skill(att, "serie")
	elif skill == "chutes" and pos != "clinch":
		technique = _skill(att, "chute")
	var off := technique * 0.55 + _at(att, "velocidade") * 0.2 + _at(att, "qi") * 0.1 + 15.0
	# Na luta de boxe jogada a cabeça sai do lugar de verdade. Aqui só restam as luvas.
	var sways := skill == "maos" and not ducking()
	var dfn := (_skill(d, "esquiva") if sways else _at(d, "defesa")) * 0.6 + _at(d, "movimentacao") * 0.25 + _at(d, "velocidade") * 0.15
	if sways:
		dfn += 7.0 * _tr(d, "head_movement")
	var acc := float(sp["acc"]) - 0.04 + _cal(_aim, 0.0) + (off - dfn) / 210.0
	if kind in SPINNING:
		acc += 0.04 * _tr(att, "spin")
	acc += float(s[d]["rock"]) * 0.28 - 0.03 * idx
	if int(plans[d]["postura"]) == 0:
		acc -= 0.05
	if counter:
		acc += 0.08
	acc += _range_advantage(att, kind, zone, band)
	acc += float(s[d]["opening"])
	if not peek:
		s[d]["opening"] = 0.0
	acc += _stance_edge(att, kind)
	if pos == "solto":
		var angle := angle_edge if att == 0 else -angle_edge
		acc += angle * (0.042 if counter else 0.024) * (1.0 if idx < 2 else 0.5)
	if kind == sigs[att]:
		acc += 0.03
	acc -= minf(0.05, maxf(0.0, float(seen_n) - 3.0) * 0.0035 * clampf(_at(d, "qi") / 70.0, 0.5, 1.4))
	# Olho fechando: o golpe que vem por aquele lado nem é visto.
	if hurt != null:
		acc += hurt.odds(self, att, kind, zone)
	elif zone == "head":
		acc += clampf((float(s[d]["swell"]) - 0.8) * 0.08, 0.0, 0.07)
	if not peek:
		acc += _anticipate(d, idx, counter, kind, zone)
	acc += _read_line(d, zone, peek)
	if not adjustments.is_empty() and pos == "solto":
		acc += adjustments[d].guard[Adjustment.line(zone)]
	# Antebraços cansados deixam brechas em cima. A grade limita o recuo
	# somente para quem está de costas para ela.
	if zone == "head":
		acc += 0.045 * float(s[d]["guard_load"])
		# A ameaça de queda baixa a atenção sobre as mãos por poucos segundos.
		if pos == "solto" and skill == "maos" and idx == 0:
			acc += 0.048 * float(_level_threat[att])
	if cage and pos == "solto" and space * (1.0 if d == 1 else -1.0) > 0.8:
		acc += 0.022 if dist > 0 else -0.018
	acc -= 0.048 * float(s[att]["effort"]) - 0.023 * float(s[d]["effort"])
	if _pilot != null:
		acc += _pilot.accuracy(self, att, kind, zone)
	else:
		# Cada vantagem soma menos que a anterior. No UFC, quem tenta uma dúzia de golpes quase
		# nunca acerta menos de um em cinco (data/world/ufc_sample.json).
		var plain := float(sp["acc"]) - 0.04 + _cal(_aim, 0.0)
		var swing := acc - plain
		acc = maxf(plain * 0.5, plain + swing / (1.0 + absf(swing) * (_cal(ACC_SOFT_UP, 1.0) if swing > 0.0 else _cal(ACC_SOFT_DOWN, 5.0))))
	return clampf(acc, 0.05, 0.9)


## Como acabaria um golpe que já viaja, se chegasse agora. Serve ao desenho do gesto antes do
## contato: não gasta fôlego, não conta no placar e não ensina nada a ninguém.
func _foresee(att: int, kind: String, zone: String, idx: int, counter: bool, roll: float) -> Dictionary:
	var d := 1 - att
	var short: bool = _pilot != null and _pilot._striking.short_of_target(self, att, kind, zone)
	var wide: bool = _pilot != null and _pilot._striking.passed(self, att, kind)
	if ducking():
		_met = _pilot._heads.foresee(self, att, kind, zone, _pilot._flight, _pilot._winds)
		short = _met.def == "back"
		wide = wide or _met.def != ""
	var sp := _sheet(kind)
	var known := int((s[d]["seen"] as Dictionary).get(kind, 0))
	var acc := 0.0 if short or wide else _odds(att, kind, sp, zone, idx, counter, known, dist, true)
	if roll < acc:
		var quality := _contact_quality(att, acc, roll, String(sp["skill"]) == "chutes")
		if _pilot != null and pos == "solto":
			quality = minf(quality, _pilot._striking.quality_limit(self, att, kind, zone))
		return _glimpse({"hit": true, "def": "", "quality": quality})
	var before := _seen_kick
	_seen_kick = known
	var defense := "back" if short else ("slip" if wide else _defense_for(d, kind, zone, (roll - acc) / (1.0 - acc)))
	if not _met.is_empty() and _met.def != "":
		defense = _met.def
	_seen_kick = before
	return _glimpse({"hit": false, "def": defense, "quality": 0.0})


## O que a cabeça de quem defende fez com o soco em curso (`boxing_slip.gd`). Vazio fora da luta de boxe jogada.
var _met := {}


func _glimpse(data: Dictionary) -> Dictionary:
	_ducked(data)
	_met = {}
	return data


## Onde a cabeça está quando a luva chega e a que distância do rosto ela passa, em metros. `due` são os segundos até a luva
## de quem joga chegar: o golpe dele é resolvido no aperto. É o que o desenho e a reprise precisam.
func _ducked(data: Dictionary) -> void:
	if _met.is_empty():
		return
	var at: Vector3 = _met.at
	data["duck"] = [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]
	data["gap"] = snappedf(float(_met.gap), 0.01)
	if _met.has("due"):
		data["due"] = snappedf(float(_met.due), 0.01)


## O golpe do rival que já viajou traz o sorteio tirado na saída (`roll`) e o número do voo (`id`).
## O desenho do gesto e o resultado são o mesmo lance, a não ser que a defesa mude no caminho.
var _cast := {}


func _strike(att: int, idx: int, counter: bool, forced: String = "", zone_dist: int = -1, zone_force: String = "") -> bool:
	var d := 1 - att
	var kind := forced if forced != "" else _pick_strike(att, dist if zone_dist < 0 else zone_dist, counter)
	# Contra-ataques e sequências também passam pelo regulamento.
	if kind in ELBOWS and not bool(rules.get("elbows", true)):
		kind = "soco_curto" if pos == "clinch" or dist == 2 else "jab"
	_last_strike = kind
	_last_defense = ""
	var sp := _sheet(kind)
	var zone := _aim_at(att, kind, String(sp["zone"]))
	if zone_force != "":
		zone = zone_force
	# A IA pode mirar o corpo com um golpe que normalmente sai no rosto.
	# A troca de nível deve partir do alvo real do primeiro contato.
	if _pilot != null and pos == "solto":
		_pilot._striking.target[att] = zone
	if hurt != null:
		hurt.swing(self, att, kind)
	# Leitura do defensor: o mesmo golpe, de novo e de novo, fica mais fácil de ver chegar.
	var read: Dictionary = s[d]["seen"]
	var seen_n := int(read.get(kind, 0))
	read[kind] = seen_n + 1
	_seen_kick = seen_n
	var rs: Array = round_stats.back()
	rs[att]["sig_att"] += 1
	s[att]["total"]["sig_att"] += 1
	var exertion := float(sp["cost"])
	if kind in ["gancho_gazela", "chute_frontal_salto", "chute_alto_chicote"]:
		exertion *= 1.0 + 0.52 * (1.0 - _support(att))
	elif kind == "joelhada_puxada":
		exertion *= 1.0 + 0.28 * float(_grip_load[att])
	if play_rules and _pilot != null:
		exertion *= 1.0 + 0.85 * smoothstep(0.25, 0.85, float(s[att].effort))
	_spend(att, exertion)
	var skill: String = sp["skill"]
	if ducking():
		_met = _pilot._heads.meet(self, att, kind, zone, _cast)
	var acc := _odds(att, kind, sp, zone, idx, counter, seen_n, zone_dist if zone_dist >= 0 else dist)
	# O mesmo alcance rege acerto, estatística, desgaste e animação.
	# Sair da distância vale antes de qualquer resposta com contato.
	var passed := _pilot != null and _pilot._striking.passed(self, att, kind)
	var missed_range := _pilot != null and _pilot._striking.short_of_target(self, att, kind, zone)
	if not _met.is_empty():
		missed_range = _met.def == "back"
		passed = passed or _met.def != ""
	if _pilot == null and pos == "solto":
		_window_m = _strike_window(att, kind, skill, zone, dist if zone_dist < 0 else zone_dist, idx, counter)
		missed_range = _window_m.x < _window_m.y
	if spar != null:
		acc = spar.aim(att, acc)
	acc += 0.03 * _honed(att, kind)
	if missed_range or passed:
		acc = 0.0
	var roll := rng.randf() if _cast.is_empty() else float(_cast.roll)
	if not adjustments.is_empty() and pos == "solto":
		adjustments[att].strike(zone, roll < acc, counter)
		if not weapons.is_empty() and roll < acc:
			weapons[att].observe(Weapons.family(kind, sp), zone, true, "", counter)
			if not counter:
				weapons[att].habits.observe(zone, "", t)
			if counter:
				weapons[d].punish()
	if roll >= acc:
		s[d]["unans"] = 0
		s[d].flurry *= 0.38
		# A defesa da escola (vale com e sem animação: a canela que apara machuca quem chutou e a
		# esquiva do boxeador abre o contragolpe).
		var defense := "back" if missed_range else _defense_for(d, kind, zone, (roll - acc) / (1.0 - acc))
		if passed and not missed_range:
			defense = "slip" if _met.is_empty() or _met.def == "" else String(_met.def)
		_last_defense = defense
		if not adjustments.is_empty() and pos == "solto":
			adjustments[d].defend(defense)
			if not weapons.is_empty():
				weapons[att].observe(Weapons.family(kind, sp), zone, false, defense, counter)
				if not counter:
					weapons[att].habits.observe(zone, defense, t)
		if pos == "solto" and defense in ["check", "cover", "parry", "block"]:
			var line := 0 if zone == "head" else (1 if zone == "body" else 2)
			_denied[att][line] = minf(1.0, _denied[att][line] + 0.67)
		_impact(att, kind, zone, float(sp["pow"]), 0.0, defense)
		var touched := _impact_kind == "block"
		if touched and hurt != null and zone != "legs":
			hurt.guard(att, kind, float(sp["pow"]))
		var withdrew := false
		if not missed_range:
			_defense_work(d, defense)
			# O passo do defensor muda o alcance do golpe SEGUINTE.
			# Um ataque que já ficou curto não empurra ninguém.
			if defense == "back" and kind.begins_with("jab") and _pilot == null and not adjustments.is_empty():
				withdrew = true
				mover = att
				movement = "recuar"
				dist = 0
				var step := 0.053 * _support(d)
				space = clampf(space + _edge(att, step), -1.0, 1.0)
				cage = not ring and absf(space) > 0.83
		var checked := 0.0
		# Errar em cheio custa mais que encontrar a guarda.
		if defense in ["back", "slip", "roll", "lean", "legback"]:
			_spend(att, exertion * (0.52 if kind in ["gancho_gazela", "chute_frontal_salto"] else 0.32))
		if defense == "check" or (defense == "cover" and kind in SHIN_KICKS):
			checked = _stop_shin(att, kind, zone, defense, float(sp.pow))
		if narrate or reel != null:
			var data := {"k": kind, "z": zone, "hit": false, "ctr": counter, "def": defense}
			if checked > 0.0:
				data.chk = checked
			if withdrew:
				data.merge({"step_back": true, "move": movement, "mover": mover, "angle": angle_edge})
			_ducked(data)
			_beat("golpe", att, data)
		if boxe != null:
			boxe.tally(self, att, kind, zone, false, defense, counter)
			return false
		# A fita mostra o golpe antes da lesão que pode encerrar a luta.
		if touched:
			if skill == "maos":
				incidents.on_punch_impact(self, att, float(sp["pow"]), true)
			incidents.on_strike(self, att, zone, skill == "maos", false)
		if checked > 0.0:
			incidents.on_checked_kick(self, att, checked)
		if finished:
			return false
		if touched and kind in CATCHABLE and _catch_kick(d, att, false):
			return false
		if narrate and (commentary_rng.randf() < 0.16 or kind in ["chute_alto", "overhand"] or kind in SPINNING):
			_log(att, "info", _miss_text(att, kind))
		return false
	# Acertou
	if pos == "solto":
		if not adjustments.is_empty():
			adjustments[d].opening = 0.0
		var line := 0 if zone == "head" else (1 if zone == "body" else 2)
		_denied[att][line] *= 0.32
		if counter:
			_counter_risk[d] = minf(1.0, float(_counter_risk[d]) + 0.69)
	if counter:
		rs[att].counters += 1
		s[att].total.counters += 1
	rs[att]["sig_land"] += 1
	s[att]["total"]["sig_land"] += 1
	rs[att][zone] += 1
	s[att]["total"][zone] += 1
	s[att]["unans"] = 0
	s[att].flurry = 0.0
	s[d]["unans"] = int(s[d]["unans"]) + 1
	var dmg := float(sp["pow"]) * (0.5 + _at(att, "potencia") / 100.0 * 0.6 + _at(att, "forca") / 1000.0) * ko_factor * _cal(_hit_sim, 1.0) * rng.randf_range(0.5, 1.5) * HIT_FORCE
	if counter:
		dmg *= _cal(1.14, 1.25)
	# Um acerto no limite da guarda entra de raspão. A margem usa o próprio
	# sorteio do golpe, com a precisão, a defesa e a leitura já aplicadas.
	var quality := _contact_quality(att, acc, roll, String(sp["skill"]) == "chutes")
	if _pilot != null and pos == "solto":
		quality = minf(quality, _pilot._striking.quality_limit(self, att, kind, zone))
	# O modo Jogo já mediu a trajetória em metros em quality_limit.
	var manual_kick: bool = _pilot != null and pos == "solto" and sp.skill == "chutes"
	if manual_kick and not play_rules and dist == 2:
		# Sem espaço para desdobrar a perna, falta velocidade na ponta.
		var reach := smoothstep(1.57, 2.0, direct_range)
		quality *= 1.0 - reach * (0.08 if POOL[2].has(kind) else 0.27)
	if pos == "clinch" and tie_owner != att:
		quality *= 0.83
	elif pos == "solto" and not (manual_kick and play_rules) and not POOL[dist if zone_dist < 0 else zone_dist].has(kind):
		quality *= 0.88
	dmg *= _transfer(att, kind, counter)
	if _pilot != null and pos == "solto":
		dmg *= _pilot._striking.transfer(self, att, kind, zone)
	if not _met.is_empty():
		dmg *= float(_met.force)
	# No modo Jogo quem emenda golpe sem respirar bate cada vez mais leve: a sequência infinita não compensa.
	dmg *= 1.0 - (0.44 if play_rules and _pilot != null else 0.14) * float(s[att]["effort"])
	# Mão pesada do nocauteador. O volume troca força por quantidade.
	dmg *= 1.0 + 0.12 * _tr(att, "power") - 0.06 * _tr(att, "volume")
	if float(s[d]["rock"]) > 0.0:
		dmg *= 1.0 + float(s[d]["rock"]) * 0.2
	if spar != null:
		dmg = spar.soften(dmg)
	dmg *= 1.0 + 0.04 * _honed(att, kind)
	dmg = _impact(att, kind, zone, dmg, quality)
	_record_quality(att, quality)
	rs[att]["dmg"] += dmg
	s[att]["total"]["dmg"] += dmg
	if boxe != null:
		boxe.land(self, att, kind, zone, dmg, quality, counter)
		return true
	if kind == "palmada":
		# A mão aberta empurra: quem levou perde um passo de octógono (o sumotori leva até a grade).
		space = clampf(space + (1.0 if att == 0 else -1.0) * 0.05 * (1.0 + _tr(att, "cage")), -1.0, 1.0)
	incidents.on_strike(self, att, zone, skill == "maos", true)
	match zone:
		"head":
			var stood := _head_hit(att, kind, dmg, counter, quality)
			if not finished:
				if hurt == null:
					incidents.on_head(self, d, dmg)
				if skill == "maos":
					incidents.on_punch_impact(self, att, float(sp["pow"]), false)
			return stood
		"body":
			var bd := dmg * (1.0 - 0.2 * _tr(d, "tough"))
			if _pilot != null and d == control_side:
				_pilot.straighten()
			_absorb_body(d, kind, bd, quality, false)
			if hurt != null:
				hurt.low(self, att, zone, kind, bd, quality)
			if narrate or reel != null:
				_beat("golpe", att, {"k": kind, "z": zone, "hit": true, "dmg": dmg, "quality": quality, "ctr": counter})
			incidents.on_body(self, d, bd)
			if finished:
				return true
			if narrate and (dmg > 0.9 or commentary_rng.randf() < 0.45):
				_log(att, "golpe" if dmg < 1.1 else "forte", _hit_text(att, kind, "body", dmg))
			if _folds(d, kind, bd, quality):
				_give_way(att, kind, "body")
				return true
			if kind in CATCHABLE and rng.randf() < 0.35:
				_catch_kick(d, att, true)
		"legs":
			var lk := (1.0 + 0.35 * _tr(att, "low_kicks")) * (1.3 if kind.begins_with("chute_panturrilha") else 1.0) * (1.15 if kind == "chute_baixo" else 1.0)
			var sudden := 0.61 if kind.begins_with("chute_panturrilha") else 0.37
			s[d].sting = minf(1.0, float(s[d].sting) + dmg * sudden * (0.66 + 0.34 * quality))
			s[d]["legs"] = float(s[d]["legs"]) + dmg * 0.085 * lk
			if kind.begins_with("chute_panturrilha"):
				s[d]["calf"] += dmg * 0.085 * lk
			if hurt != null:
				hurt.low(self, att, zone, kind, dmg * lk, quality)
			if narrate or reel != null:
				_beat("golpe", att, {"k": kind, "z": zone, "hit": true, "dmg": dmg, "quality": quality, "ctr": counter})
			if narrate and (dmg > 0.8 or commentary_rng.randf() < 0.4):
				_log(att, "golpe", _hit_text(att, kind, "legs", dmg))
			if pos == "solto" and _leg_gives(d, dmg * lk, quality):
				_give_way(att, kind, "legs")
	return true


## Queixo inteiro aguenta: os primeiros golpes limpos marcam o rosto e cansam, e o castigo somado é que abre a porta do
## abalo. Só o golpe muito forte ainda derruba quem acabou de chegar.
func _wear(d: int, shock: float) -> float:
	if flat_chin:
		return 1.0
	var worn := smoothstep(0.12, 0.80, float(s[d].head) + 0.15 * float(s[d].shock) + 0.35 * (1.0 - float(s[d].st)))
	var fresh := FRESH if _by_ufc() else FRESH_PLAYED
	return lerpf(lerpf(fresh.x, fresh.y, smoothstep(1.1, 1.9, shock)), _cal(WORN_SIM, WORN), worn)


## O golpe no fígado: um só, limpo, dobra quem está inteiro; o corpo já castigado e a falta de ar
## aproximam essa hora. Cardio e casca seguram.
func _folds(d: int, kind: String, energy: float, quality: float) -> bool:
	if spar != null and spar.light():
		return false
	var state: Dictionary = s[d]
	var strain := energy * lerpf(0.55, 1.15, quality) * (1.0 + 0.42 * minf(1.6, float(state.body)) + 0.5 * float(state.winded))
	if kind in LIVER:
		strain *= 1.16
	strain *= 1.22 - _at(d, "cardio") * 0.0032
	return rng.randf() < clampf((strain - FOLD_AT) * FOLD_K, 0.0, 0.42)


## A perna que cede: precisa de castigo acumulado e de um chute limpo no lugar já dolorido.
func _leg_gives(d: int, energy: float, quality: float) -> bool:
	if spar != null and spar.light():
		return false
	var state: Dictionary = s[d]
	var ruin := float(state.legs) + 0.45 * float(state.calf) + 0.38 * float(state.sting)
	return ruin > LEG_AT and rng.randf() < clampf((ruin - LEG_AT) * 0.16 * energy * lerpf(0.6, 1.2, quality), 0.0, 0.4)


## Corpo ou perna que cedem derrubam sem apagar. Quem bateu escolhe entre cair por cima e mandar
## levantar; o árbitro para quando o outro não volta a se defender.
func _give_way(att: int, kind: String, zone: String) -> void:
	var d := 1 - att
	var body := zone == "body"
	var state: Dictionary = s[d]
	var name := f[d].short_name()
	# O chutador que manda levantar quer a perna de novo. No corpo dobrado quase todo mundo vai para cima.
	var chase := pos == "chao" or (int(plans[att]["por_cima"]) != 3 and rng.randf() < (0.88 if body else 0.36))
	var next_guard := ("lateral" if rng.randf() < 0.6 else "guarda") if chase else ""
	var hurt := float(state.body) * 0.34 + float(state.winded) * 0.3 if body else float(state.legs) * 0.3
	var over := clampf((0.2 if body else 0.12) + hurt - _at(d, "coracao") / 420.0, 0.04, 0.72)
	if narrate or reel != null:
		_beat("kd", att, {"k": kind, "z": zone, "next_guard": next_guard, "base_loss": 0.35 if body else 0.8})
	state.kd = int(state.kd) + 1
	round_stats.back()[att]["kd"] += 1
	s[att]["total"]["kd"] += 1
	if body:
		state.winded = 1.0
		state.st = maxf(0.05, float(state.st) - 0.12)
		_log(att, "kd", _say(["{b} sente o corpo, dobra e cai de joelhos!", "Pegou no fígado! {b} segura a costela e desce.", "O golpe no corpo tira o ar de {b}, que vai ao chão."], att))
	else:
		state.sting = 1.0
		_log(att, "kd", _say(["A perna de {b} cede e ele vai ao chão!", "{b} cai com o chute: a perna não sustenta mais.", "Mais um na mesma perna e {b} desaba."] if not f[d].is_female() else ["A perna de {b} cede e ela vai ao chão!", "{b} cai com o chute: a perna não sustenta mais.", "Mais um na mesma perna e {b} desaba."], att))
	if rng.randf() < over * ref_stop:
		if body:
			_finish(att, "TKO", "golpe no corpo", {"ko": "corpo"})
			_log(att, "fim", "%s não consegue se levantar, sem ar, e o árbitro interrompe!" % name)
		else:
			_finish(att, "TKO", "chutes nas pernas", {"ko": "perna"})
			_log(att, "fim", "%s tenta levantar e a perna não aguenta. Fim de luta!" % name)
		return
	if chase and pos != "chao":
		pos = "chao"
		top = att
		gpos = next_guard
		# Durante o controle, a próxima ação por cima ainda precisa sair.
		if _pilot != null:
			return
		for _k in rng.randi_range(2, 4):
			_gnp(att)
			if finished:
				return
	elif not chase:
		pos = "solto"
		_log(att, "info", _say(["{a} manda {b} levantar.", "{a} fica em pé e chama {b} de volta."], att))


## A falta de ar responde sobretudo à região e ao contato. Uma parte
## do custo de resistência permanece mesmo depois de retomar o fôlego.
func _absorb_body(d: int, kind: String, energy: float, quality: float, ground: bool) -> void:
	var state: Dictionary = s[d]
	var breath := FightDamage.breath_loss(kind, energy, quality)
	var drain := (0.64 * energy + 0.96 * breath) * (1.0 + 0.3 * _tr(1 - d, "body"))
	state.winded = minf(1.0, float(state.winded) + breath)
	state.body += energy * (0.08 if ground else 0.1)
	state.st = maxf(0.05, float(state.st) - drain * (0.04 if ground else 0.045))


## Choque recente e desgaste acumulado têm tempos diferentes. O golpe limpo
## transfere mais energia. O inchaço continua aparecendo após a troca.
func _absorb(d: int, dmg: float, quality: float, kind: String, ground: bool = false) -> float:
	var state: Dictionary = s[d]
	var site := FightDamage.location(kind, _heads(1 - d))
	if hurt == null:
		FightDamage.contusion(state, site, dmg, quality)
	state.flurry = minf(4.0, float(state.flurry) + dmg * (0.48 + quality * 0.59))
	var worn := float(state.head)
	var shock := dmg * (1.0 + 0.38 * worn / (1.0 + _cal(HEAD_SOFT, 0.0) * worn)) * (1.3 - _at(d, "queixo") * 0.006)
	# O dano visível não implica perda imediata de equilíbrio. Um
	# contato parcial dissipa mais no giro quando os pés estão firmes.
	var brace := _support(d)
	var partial := 1.0 - smoothstep(0.18, 0.91, quality)
	shock *= (0.903 + quality * 0.112 + float(state.shock) * 0.155) * (1.0 - 0.105 * brace * partial)
	# A massa já entrou no impulso. Modera a segunda vantagem dos
	# atletas maiores quando os dois recuperaram peso na mesma divisão.
	if not ground:
		shock *= 1.0 - 0.054 * smoothstep(74.0, 94.0, minf(float(night_mass[0]), float(night_mass[1])))
	state.shock = minf(1.0, float(state.shock) + shock * 0.42)
	state.head += dmg * (0.08 if ground else 0.09)
	if hurt != null:
		hurt.head(self, 1 - d, kind, dmg, quality, ground)
	else:
		var swelling := dmg * (0.105 if kind in SWELLERS else 0.052) * (0.56 if ground else 1.0)
		# Perto da órbita o volume cresce muito mais que no lábio.
		swelling *= [1.22, 1.14, 0.73, 0.44][site] * lerpf(0.68, 1.08, quality)
		state.swell += swelling * 0.42
		state.edema += swelling * 0.58
	if shock > 0.93:
		round_stats.back()[1 - d]["hurt"] += 1
		s[1 - d]["total"]["hurt"] += 1
	return shock


func _record_quality(att: int, quality: float) -> void:
	if quality > 0.74 or quality < 0.23:
		var key := "clean" if quality > 0.74 else "glance"
		round_stats.back()[att][key] += 1
		s[att]["total"][key] += 1


## Usar aritmética tipada desde o primeiro contato, inclusive quando
## vários motores entram nesta rotina em paralelo pela primeira vez.
func _recover_contact(st: Dictionary, dt: float) -> void:
	st.flurry = float(st.flurry) * exp(-dt / 11.0)
	st.winded = float(st.winded) * exp(-dt / 9.0)
	st.sting = float(st.sting) * exp(-dt / 15.0)
	st.shock = float(st.shock) * exp(-dt * 0.135)
	st.guard_load = float(st.guard_load) * exp(-dt * 0.063)
	if hurt != null:
		return
	if float(st.edema) > 0.0:
		var spread := float(st.edema) * (1.0 - exp(-dt / 26.0))
		st.swell = float(st.swell) + spread
		st.edema = float(st.edema) - spread
	if float(st.bleed) <= 0.0:
		return
	st.bleed = FightDamage.dry(st.sites, st.flows, dt)
	if float(st.bleed) > 0.0:
		st.source = st.flows.find(st.flows.max())


## Um novo corte sobre tecido já atingido tem mais efeito que o
## mesmo toque de raspão numa área sem marcas. Sem sorteio adicional.
func _cut_depth(d: int, kind: String, quality: float) -> float:
	var site := FightDamage.location(kind, _heads(1 - d))
	var worn := minf(1.0, float(s[d].marks[site]) + float(s[d].sites[site]))
	return lerpf(0.70, 1.0, quality) + 0.14 * worn


## O corte só reabre se houver contato na região. O fluxo local diminui com
## o tempo e o tratamento do corner sem apagar a marca na pele.
func _bleeding(i: int, power: float, kind: String, new_cut: float = 0.0) -> void:
	if hurt != null:
		if new_cut > 0.0:
			hurt.clash(self, i, new_cut)
		return
	var site := FightDamage.location(kind, _heads(1 - i))
	var st: Dictionary = s[i]
	if float(st.sites[site]) <= 0.0 and new_cut <= 0.0:
		return
	st.cut += new_cut
	st.bleed = FightDamage.reopen(st.sites, st.flows, site, power, new_cut)
	st.source = st.flows.find(st.flows.max())
	st.peak = maxf(st.peak, st.bleed)
	var trend: Array = st.trend
	trend[-1] = maxi(trend[-1], FightDamage.index_of(st.bleed))


func damage_snapshot() -> Array:
	return [FightDamage.snapshot(s[0]), FightDamage.snapshot(s[1])]


func _head_hit(att: int, kind: String, dmg: float, counter: bool, quality: float) -> bool:
	var d := 1 - att
	var shock := _absorb(d, dmg, quality, kind)
	var cut_k := 3.0 * (1.0 + _tr(att, "elbows")) if kind in ELBOWS else (1.6 if kind in ["joelhada_voadora", "backfist", "chute_machado"] else 1.0)
	if hurt != null or spar != null:
		pass
	elif rng.randf() < dmg * 0.036 * cut_k:
		_bleeding(d, dmg, kind, rng.randf_range(0.2, 0.45) * _cut_depth(d, kind, quality))
		if narrate:
			_log(att, "forte", "%s abre um corte em %s. O sangue escorre." % [f[att].short_name(), f[d].short_name()])
	else:
		_bleeding(d, dmg, kind)
	if narrate or reel != null:
		_beat("golpe", att, {"k": kind, "z": "head", "hit": true, "dmg": dmg, "quality": quality, "ctr": counter})
	if hurt != null:
		hurt.tell(self, att)
		if finished:
			return true
	var rock_p := clampf((shock - 0.64) * 0.5 * _round_danger() * _wear(d, shock), 0.0, 0.6)
	if spar != null and spar.light():
		# No treino leve o golpe se sente e a troca continua.
		if rng.randf() < rock_p * 1.6:
			s[d]["rock"] = minf(spar.ROCK, float(s[d]["rock"]) + 0.14)
			_beat("balanca", att, {"k": kind})
		return true
	if rng.randf() < rock_p:
		# Perda de consciência depende do choque, do queixo e do dano acumulado.
		# Coragem não protege o cérebro; continua influindo na recuperação e resistência.
		# 1.52.0: a luta passa mais tempo em pé (mais golpes); o apagão ficou um pouco mais raro para
		# a divisão de resultados continuar perto do MMA de verdade.
		var ko_p := clampf((shock - 1.0) * 0.38 + float(s[d]["rock"]) * 0.12, 0.0, 0.6)
		# Um abalo passageiro pode derrubar sem apagar. A chance de perder
		# a consciência é menor no contato de raspão que num golpe limpo.
		ko_p *= lerpf(0.54, 1.045, smoothstep(0.13, 0.87, quality))
		var faint := rng.randf() < ko_p
		if faint and _stays_awake(d, shock):
			_hurt_down(att, kind, shock)
			return true
		if faint:
			# Na contagem do UFC, quem apaga em pé também sofreu um knockdown.
			if pos == "solto" and _by_ufc():
				s[d]["kd"] = int(s[d]["kd"]) + 1
				round_stats.back()[att]["kd"] += 1
				s[att]["total"]["kd"] += 1
			_finish(att, "KO", "nocaute (%s)" % _strike_name(kind, false, att), _ko_scene(att, kind, shock))
			_log(att, "fim", _ko_text(att, kind))
			if kind == sigs[att] and narrate:
				_log(att, "forte", "É o golpe da casa de %s!" % f[att].short_name())
			return true
		s[d]["rock"] = minf(1.0, float(s[d]["rock"]) + 0.25 + shock * 0.15)
		var balance_loss := clampf(float(_unstable[d]) + float(s[d].sting) * 0.45, 0.0, 1.0)
		if shock > 0.95 and rng.randf() < _cal(0.13, 0.34) + _cal(0.12, 0.18) * balance_loss:
			# O recorte da TV pode terminar exatamente no knockdown. Registra
			# se houve perseguição ainda na posição de origem do lance.
			var chase := int(plans[att]["por_cima"]) != 3 and rng.randf() < 0.7
			var next_guard := ("guarda" if rng.randf() < 0.5 else "lateral") if chase else ""
			if narrate or reel != null:
				_beat("kd", att, {"k": kind, "next_guard": next_guard, "base_loss": balance_loss})
			s[d]["kd"] = int(s[d]["kd"]) + 1
			var rs: Array = round_stats.back()
			rs[att]["kd"] += 1
			s[att]["total"]["kd"] += 1
			_log(att, "kd", "%s vai ao chão com %s de %s!" % [f[d].short_name(), _strike_name(kind, true, att), f[att].short_name()])
			# Quem derrubou parte para cima no chão ou deixa levantar.
			if chase:
				pos = "chao"
				top = att
				gpos = next_guard
				if _pilot != null:
					return true
				for _k in rng.randi_range(2, 4):
					_gnp(att)
					if finished:
						break
			return true
		if narrate or reel != null:
			_beat("balanca", att, {"k": kind})
		_log(att, "forte", "%s acerta %s e %s sente! %s está balançado." % [f[att].short_name(), _strike_name(kind, true, att), f[d].short_name(), f[d].short_name()])
	elif narrate and (dmg > 0.85 or commentary_rng.randf() < 0.35):
		_log(att, "golpe" if dmg < 1.0 else "forte", _hit_text(att, kind, "head", dmg, counter))
	_check_tko(att)
	return true


## Acima deste choque o golpe apaga na hora. Abaixo, quem caiu pode ainda estar acordado e lutar para ficar na luta.
const OUT_COLD := 1.9
## Segundos em que quem caiu quase apagado ainda não responde por si: é a chance de quem derrubou.
const FADE_S := 7.0


## Caiu mole, mas acordado? Na luta controlada pelo jogador o fim é sempre disputado: quem derrubou precisa ir buscar, quem
## caiu precisa se defender. Nas outras o queixo, o coração e a força do golpe decidem.
func _stays_awake(d: int, shock: float) -> bool:
	if pos != "solto" or shock >= OUT_COLD or bool(rules.get("boxing", false)):
		return false
	if _pilot != null:
		return true
	return rng.randf() < clampf(0.34 + (_at(d, "coracao") + _at(d, "queixo") - 130.0) / 260.0 - (shock - 1.0) * 0.22, 0.08, 0.62)


## O knockdown que quase é nocaute: quem derrubou vai para cima e bate até o árbitro entrar, e quem caiu ainda pode travar,
## repor a guarda ou levantar.
func _hurt_down(att: int, kind: String, shock: float) -> void:
	var d := 1 - att
	var place := "guarda" if rng.randf() < 0.45 else "lateral"
	if narrate or reel != null:
		_beat("kd", att, {"k": kind, "next_guard": place, "base_loss": 1.0, "faint": true})
	s[d].rock = 1.0
	s[d].fade = FADE_S
	s[d].kd = int(s[d].kd) + 1
	round_stats.back()[att]["kd"] += 1
	s[att]["total"]["kd"] += 1
	_log(att, "kd", "%s vai ao chão com %s de %s!" % [f[d].short_name(), _strike_name(kind, true, att), f[att].short_name()])
	pos = "chao"
	top = att
	gpos = place
	if _pilot != null:
		_pilot.floored(self, att)
		return
	for _k in rng.randi_range(2, 4):
		_gnp(att)
		if finished:
			return


## Passou a tontura sem o árbitro parar: ele volta para a luta, ainda balançado.
func _come_round(i: int, dt: float) -> void:
	if float(s[i].fade) <= 0.0:
		return
	# Coberto, ele respira e a cabeça volta mais cedo.
	var calm := 2.2 if i == control_side and direct_guard in ["guarda", "enquadrar"] else 1.0
	s[i].fade = maxf(0.0, float(s[i].fade) - dt * calm)
	if float(s[i].fade) > 0.0 or finished:
		return
	s[i].rock = minf(float(s[i].rock), 0.42)
	s[i].unans = 0
	if narrate:
		_log(i, "forte", "%s sobrevive! Recupera os sentidos e está de volta na luta." % f[i].short_name())
	if _pilot != null:
		_pilot.came_round(i)


## Quanto do abalo passa num queixo inteiro (golpe comum, golpe de nocaute) e num queixo já castigado.
const FRESH := Vector2(0.62, 1.05)
const WORN := 1.50
## Na luta simulada o castigo somado pesa menos: no UFC quem chega ao terceiro ganhando por 2 a 0 ainda é nocauteado em
## 2 de cada 100 rounds, e quem quase não apanhou, em 4.
const WORN_SIM := 1.22
## A luta jogada guarda a medida dela (ver `_cal`).
const FRESH_PLAYED := Vector2(0.10, 0.50)
## Só para prova de corpo: luta sem o queixo que se gasta e sem as medidas do UFC (`_by_ufc`), para a amostra de quedas e de
## chão ser a mesma entre versões.
static var flat_chin := false


## O primeiro round é o mais perigoso: os dois chegam inteiros, com a potência toda e sem ainda
## ter lido o outro. No UFC metade dos fins sai no primeiro round, um terço no segundo e o resto
## no terceiro; em cinco rounds, 35/30/18/10/7. O dano acumulado já pesa nos rounds de depois.
const ROUND_DANGER := [5.00, 1.14, 0.42, 0.36, 0.33]
const ROUND_DANGER_PLAYED := [2.80, 0.92, 0.38, 0.34, 0.32]
## O castigo somado pesa, mas cada golpe a mais pesa menos que o anterior.
const HEAD_SOFT := 0.45


func _round_danger() -> float:
	var show := float(VITRINE_ROUND[clampi(round_no - 1, 0, 2)]) if _vitrine and _by_ufc() else 1.0
	return float((ROUND_DANGER if _by_ufc() else ROUND_DANGER_PLAYED)[clampi(round_no - 1, 0, 4)]) * _estudo() * show


## Os primeiros segundos são de estudo. Em 6.495 lutas do UFC, o risco de nocaute é de 1,2 por cento nos primeiros 30 s e de
## 1,5 a 2,3 em cada meio minuto daí até o gongo: ninguém acha o queixo do outro antes de medir a distância.
const ESTUDO := Vector4(0.48, 1.0, 1.12, 60.0)


func _estudo() -> float:
	if round_no != 1 or not _by_ufc():
		return 1.0
	return lerpf(ESTUDO.x, ESTUDO.y, smoothstep(0.0, ESTUDO.w, t)) * lerpf(1.0, ESTUDO.z, clampf((t - ESTUDO.w) / (ROUND_S - ESTUDO.w), 0.0, 1.0))


## Parada do árbitro: balançado e apanhando sem responder.
func _check_tko(att: int) -> void:
	var d := 1 - att
	if finished:
		return
	if float(s[d]["rock"]) > 0.42 and int(s[d]["unans"]) >= 3:
		# Três toques espaçados não equivalem a uma sequência sem
		# defesa. A pressão cai com a pausa ou ao responder.
		var danger := smoothstep(0.41, 1.88, float(s[d].flurry))
		var p := (float(s[d]["rock"]) - 0.3) * 0.85 * ref_stop * (0.43 + 0.67 * danger) * lerpf(1.0, _round_danger(), 0.4)
		if rng.randf() < p:
			_finish(att, "TKO", "nocaute técnico (socos)" if pos != "chao" else "nocaute técnico (socos no chão)", {"ko": "em_pe" if pos != "chao" else "chao"})
			_log(att, "fim", "%s não se defende mais e o árbitro entra. Nocaute técnico!" % f[d].short_name())


## Como o nocaute acontece, para a luta animada (não gasta sorteio): como cai ("apaga" duro, de
## "cara", "desaba" sentado, de "costas"), quantos golpes ainda entram antes de o árbitro chegar
## (o árbitro que deixa trabalhar demora mais) e se quem venceu já sai andando (o nocaute limpo).
func _ko_scene(att: int, kind: String, shock: float) -> Dictionary:
	var fall := "costas"
	if shock >= 1.75:
		fall = "apaga"
	elif kind in ["gancho", "gancho_tras", "overhand", "cotovelada", "chute_alto", "chute_giratorio", "chute_rodado", "cotovelada_giratoria",
			"chute_pergunta", "chute_meia_lua", "chute_voador", "backfist", "superman", "chute_gancho", "cotovelada_descendente"]:
		fall = "cara"
	elif kind in ["uppercut", "joelhada", "joelhada_voadora", "chute_corpo", "chute_machado", "chute_frontal_rosto", "chute_troca", "cotovelada_ascendente"]:
		fall = "desaba"
	# A queda acompanha o movimento que já estava em curso. Quem vinha
	# avançando pode ceder pelos joelhos. A grade bloqueia a queda longa.
	var d := 1 - att
	var folding := float(s[d].legs) + 0.56 * float(_unstable[d]) + 0.36 * float(s[d].effort)
	if pos == "clinch" or (cage and space * (1.0 if att == 0 else -1.0) > 0.76):
		fall = "desaba"
	elif shock < 1.75 and folding > 0.64:
		fall = "cara" if mover == d and movement == "cortar" else "desaba"
	var walk := shock >= 1.9 and pos == "solto" and not cage
	# Quem derruba vai atrás até o árbitro tirar. Quanto mais apagado o outro caiu, menos golpes
	# entram; o árbitro que deixa trabalhar demora mais a chegar.
	var follow := 0
	if not walk:
		var eager := _killer(att) * lerpf(1.25, 0.5, smoothstep(1.2, 1.9, shock)) / maxf(0.5, ref_stop)
		follow = clampi(int(eager * 2.7), 0, 4)
	return {"ko": fall, "follow": follow, "walk": walk, "shock": shock,
		"imbalance": _contact.z, "impulse": _contact.x, "base_loss": clampf(folding, 0.0, 1.0)}


func _stance_edge(att: int, kind: String) -> float:
	var sa := _stance(att)
	var sd := _stance(1 - att)
	var e := 0.0
	if sa != sd and kind in ["direto", "direto_corpo", "chute_corpo", "chute_frontal_tras"]:
		e += 0.03
	if sa == 1 and sd == 0:
		e += 0.015
	var natural := 1 if f[att].southpaw else 0
	if sa != natural and f[att].a("qi") < 75.0 and not f[att].vida.has("alterna"):
		e -= 0.035
	return e


## 0 ortodoxa, 1 canhota (a escolhida no plano ou a natural).
func _stance(i: int) -> int:
	var b := int(plans[i]["base"])
	if b == 0:
		return 1 if f[i].southpaw else 0
	return b - 1


# --- Quedas e clinch ----------------------------------------------------------------------

func _takedown(i: int, from_clinch: bool, depth: int = 0, linked := false, forced := "") -> void:
	var o := 1 - i
	var tech := _pick_td(i, from_clinch) if forced.is_empty() else forced
	# Puxar para a guarda: só quem confia no jogo de costas e quer finalizar de lá.
	if tech == "puxar_guarda":
		if int(plans[i]["por_baixo"]) == 2 and _at(i, "por_baixo") >= _at(o, "por_cima"):
			pos = "chao"
			top = o
			gpos = "guarda"
			_beat("puxa_guarda", i)
			_spend(i, 0.006)
			_log(i, "chao", _say(Styles.takedown(tech).get("texts", ["{a} puxa {b} para a guarda."]), i))
			return
		tech = "single"
	var td := Styles.takedown(tech)
	var rs: Array = round_stats.back()
	rs[i]["td_att"] += 1
	s[i]["total"]["td_att"] += 1
	var off := _skill(i, "emenda" if depth > 0 or from_clinch else "entrada") * 0.65 + _at(i, "forca") * 0.15 + _at(i, "velocidade") * 0.2
	var dfn := _skill(o, "base") * 0.7 + _at(o, "forca") * 0.15 + _at(o, "movimentacao") * 0.15 + 6.0 * _tr(o, "sprawl")
	# O karateca que vive na distância longa, entrando e saindo, é difícil de alcançar nas pernas.
	if not from_clinch and dist == 0:
		dfn += 8.0 * _tr(o, "blitz")
	var p := 0.30 + (off - dfn) / 150.0 + float(s[o]["legs"]) * 0.1 + float(s[o]["rock"]) * 0.3
	p += (float(s[i]["st"]) - float(s[o]["st"])) * 0.15
	p += _edge(i, 0.037 * _mass_edge - (0.006 if from_clinch else 0.018) * _height_edge)
	p += 0.061 * (float(_unstable[o]) - float(_unstable[i]))
	if o == control_side:
		match direct_guard:
			"checar": p += 0.14
			"guarda": p -= 0.11 * _support(o)
			"guarda_baixa": p -= 0.07 * _support(o)
			"esquiva": p += 0.10
			"sprawl":
				var room := 0.74 if cage and _edge(o, space) < 0.0 else 1.0
				p -= 0.32 * _support(o) * room * (1.0 if depth == 0 else 0.38)
	if _pilot != null and depth == 0:
		p -= 0.19 * _pilot.shot_read(self, i, linked)
		if play_rules and not from_clinch:
			# Mergulhar de longe dá tempo de o outro jogar o quadril para trás.
			p -= 0.15 * smoothstep(0.55, -0.45, _pilot.distance)
	if play_rules and _pilot != null:
		p += _pilot.spin * (0.15 if i == control_side else -0.17)
		if i == control_side and depth == 0 and _pilot._under(self):
			# Baixou o nível com a mão do outro passando por cima: o quadril dele está livre.
			p += 0.17 * _support(i)
	if from_clinch:
		p += tie_edge * (0.075 if i == tie_owner else -0.075)
		if _pilot != null and depth == 0:
			p += 0.12 * _pilot._grapple.bonus(self, i, forced if forced in ["trip", "corpo"] else "queda")
			p += _pilot._wall.shot(i)
			if _pilot._grapple.ready(self, o, "esgrima"):
				p -= 0.12 * _support(o)
		p += (0.11 if i == tie_owner else 0.015) + (_at(i, "clinch") - _at(o, "clinch")) / 300.0 + 0.05 * _tr(i, "throws")
	# Uma entrada disfarçada tem vantagem sobre a repetição da mesma
	# queda a seco. O defensor aprende a rota, mesmo se foi derrubado.
	var path := ("clinch/" if from_clinch else "livre/") + tech
	var seen := float(_entries[o].get(path, 0.0))
	var studied := minf(0.115, seen * 0.032) * _savvy(o)
	p -= studied * (0.40 if linked else 1.0)
	# Ao vivo as tentativas podem vir separadas por poucos segundos.
	# Quem acabou de espalmar a entrada está com a base pronta para a próxima.
	if _pilot != null and depth == 0 and not linked:
		p -= float(_stuffed[i]) * (0.08 + 0.10 * _savvy(o)) * _support(o)
	_entries[o][path] = minf(5.0, seen + 1.0)
	_level_threat[i] = 0.55
	if depth > 0:
		p += 0.04
	elif linked:
		p += 0.035 + float(s[o].opening) + 0.023 * _tr(i, "chain")
	p = clampf(p, 0.05, 0.9)
	_spend(i, 0.022)
	_spend(o, 0.008)
	var converted := rng.randf() < p
	if not adjustments.is_empty():
		adjustments[i].takedown(converted, depth == 0 and not from_clinch and not linked)
		if not weapons.is_empty():
			weapons[i].feedback(tech, converted)
	if converted:
		_level_threat[i] = 1.0
		_stuffed[i] = 0.0
		if depth > 0 or linked:
			rs[i].linked += 1
			s[i].total.linked += 1
		rs[i]["td"] += 1
		s[i]["total"]["td"] += 1
		pos = "chao"
		top = i
		# Onde cai: cada técnica tem o seu lugar (o judoca cai nos cem quilos, a baiana na guarda);
		# quem é melhor por cima ainda melhora a posição.
		var land: Dictionary = (td.get("land", {"guarda": 5, "meia": 3, "lateral": 1}) as Dictionary).duplicate()
		var edge := clampf((_at(i, "por_cima") - _at(o, "por_baixo")) / 60.0, -0.6, 0.8)
		if land.has("lateral"):
			land["lateral"] = float(land["lateral"]) * (1.0 + edge)
		gpos = String(RngUtil.weighted_key(rng, land))
		_body_contact(i, 2.10 + 1.4 * float(td.get("dmg", 0.0)))
		# A projeção termina na lona. A transmissão precisa da lesão
		# produzida pelo impacto nesta mesma ação, inclusive na fita.
		var texts: Array = td.get("texts", ["{a} derruba {b}."])
		var line := "%s %s" % [_say(texts, i), _say([GPOS_IN[gpos]], i)]
		var shaken := false
		var dmg := float(td.get("dmg", 0.0))
		if dmg > 0.0:
			var hit := dmg * rng.randf_range(0.6, 1.3) * (1.0 + _at(i, "forca") / 200.0)
			hit *= 0.91 + 0.13 * _contact.x
			s[o]["head"] = float(s[o]["head"]) + hit * 0.05
			s[o]["body"] = float(s[o]["body"]) + hit * 0.06
			s[o]["st"] = maxf(0.05, float(s[o]["st"]) - hit * 0.05)
			rs[i]["dmg"] += hit
			s[i]["total"]["dmg"] += hit
			if hit > 0.7 and rng.randf() < 0.3:
				s[o]["rock"] = minf(1.0, float(s[o]["rock"]) + 0.2)
				shaken = true
		if narrate or reel != null:
			_beat("queda", i, {"td": tech, "ok": true})
		_log(i, "queda", line)
		if shaken:
			_log(i, "forte", "O impacto balança %s!" % f[o].short_name())
		incidents.on_takedown(self, i, o)
		return
	# Errou a queda: quem pega pescoço pune a entrada; quem encadeia tenta de novo.
	_stuffed[i] = minf(1.0, float(_stuffed[i]) + 0.74)
	if cage and from_clinch:
		incidents.on_fence(self, o)
	_body_contact(i, 1.30 if from_clinch else 1.75, true)
	var how := _stuff(i, tech, from_clinch, depth)
	if narrate or reel != null:
		_beat("queda", i, {"td": tech, "ok": false, "how": how})
	if not from_clinch and o != control_side and _front_headlock(o):
		return
	if i != control_side and depth == 0 and rng.randf() < 0.3 * _tr(i, "chain") * LINK_VOLUME:
		_enter_clinch(i)
		if adjustments.is_empty():
			cage = not ring and (cage or _edge(i, space) > 0.47)
			if cage:
				space = _edge(i, maxf(0.84, absf(space)))
		else:
			_press_tie(i, 0.24)
		_beat("clinch", i, {"chain": true})
		if narrate:
			var text := I18n.t("%s retoma o clinch e emenda a segunda queda.") if not cage else I18n.t("%s insiste na queda e prensa o adversário na grade.")
			_log(i, "info", text % f[i].short_name())
		_takedown(i, true, depth + 1, true)
		return
	if _settle_stuff(i, how, from_clinch):
		return
	if not from_clinch and how != "sprawl" and rng.randf() < 0.42 * (1.0 - _cal(0.7, 0.0) * _tr(o, "sprawl")):
		_enter_clinch(o)
		if adjustments.is_empty():
			cage = not ring and absf(space) > 0.74
		_beat("clinch", o)
	if narrate:
		if pos == "clinch":
			_log(o, "info", _say({
				"grade": ["{a} abre a base na grade e {b} não consegue tirar a perna do chão.", "Com as costas na tela, {a} segura a queda de {b}."],
				"esgrima": ["{a} esgrima por baixo dos dois braços e {b} perde a pegada.", "{a} recua o quadril, entra com a esgrima e trava {b}."],
				"quadril": ["{a} baixa o quadril e o arremesso de {b} não passa.", "{b} gira para arremessar e bate no quadril de {a}."],
			}.get(how, ["{a} trava a queda de {b}. Os dois seguem no clinch."]), o))
		else:
			_log(o, "info", _say({
				"sprawl": ["{a} joga as pernas para trás e {b} fica com o peso nas costas.", "{a} sprawla e anula a entrada de {b}.", "Sprawl de {a}! {b} come lona."],
				"whizzer": ["{b} pega uma perna, {a} passa o braço por cima e se solta pulando.", "{a} empurra a cabeça de {b} e tira a perna da pegada."],
				"grade": ["{a} usa a grade para ficar de pé e {b} desiste das pernas."],
			}.get(how, ["{a} defende a queda e se solta.", "{a} mantém a luta em pé."]), o))


## Como a queda foi defendida: depende de onde ela veio, da grade e do que quem defende sabe fazer.
## O nome vai no lance e a transmissão mostra essa defesa (`stuff_positions.gd`).
func _stuff(i: int, tech: String, from_clinch: bool, depth: int) -> String:
	var o := 1 - i
	var wrestle := maxf(_tr(o, "sprawl"), _tr(o, "chain"))
	var fenced := cage and _edge(o, space) < 0.0 and not ring
	var w := {}
	match String(TD_FAMILY.get(tech, "corpo")):
		"pernas":
			w = {"sprawl": 5.0 + 5.0 * wrestle, "esgrima": 0.8}
		"perna":
			w = {"whizzer": 4.6 + 2.0 * _tr(o, "throws"), "sprawl": 2.4 + 4.0 * wrestle}
		"arremesso":
			w = {"quadril": 5.0 + 4.0 * _tr(o, "throws"), "esgrima": 2.0 + 2.0 * wrestle}
		_:
			w = {"esgrima": 5.0 + 3.0 * wrestle, "quadril": 1.6 + 2.0 * _tr(o, "throws")}
	if fenced and String(TD_FAMILY.get(tech, "corpo")).begins_with("perna"):
		# Sem espaço para jogar as pernas, quem defende encosta e abre a base.
		w.grade = 11.0
		w.erase("sprawl")
	var how := String(RngUtil.weighted_key(rng, w))
	# Cada defesa cobra de um jeito de quem entrou e de quem defendeu.
	match how:
		"sprawl":
			_spend(i, 0.011 + 0.006 * wrestle)
			_spend(o, 0.003)
			_unstable[i] = minf(1.0, float(_unstable[i]) + 0.26 + 0.16 * wrestle)
			if not adjustments.is_empty() and depth == 0:
				adjustments[o].opening = minf(1.0, float(adjustments[o].opening) + 0.34 + 0.20 * wrestle)
		"whizzer":
			_spend(i, 0.004)
			_spend(o, 0.006)
			_unstable[i] = minf(1.0, float(_unstable[i]) + 0.14)
			_unstable[o] = minf(1.0, float(_unstable[o]) + 0.12)
			_grip_load[i] = minf(1.0, float(_grip_load[i]) + 0.10)
		"grade":
			_spend(o, 0.004)
			_grip_load[i] = minf(1.0, float(_grip_load[i]) + 0.14)
		"quadril":
			_spend(i, 0.006)
			_unstable[i] = minf(1.0, float(_unstable[i]) + 0.30)
		_:
			_grip_load[i] = minf(1.0, float(_grip_load[i]) + 0.08)
	return how


## O que a defesa deixa: a base na grade segue agarrada com quem entrou por cima, e a esgrima pode virar a pegada para
## quem defendeu. Devolve se já decidiu onde a luta fica.
func _settle_stuff(i: int, how: String, from_clinch: bool) -> bool:
	var o := 1 - i
	if how == "grade" and pos == "solto" and rng.randf() < 0.55:
		_enter_clinch(i)
		_beat("clinch", i)
		if narrate:
			_log(o, "info", _say(["{a} abre a base na grade e {b} sobe para a prensa.", "Com as costas na tela, {a} segura a queda de {b}."], o))
		return true
	if how == "esgrima" and from_clinch and pos == "clinch" and tie_owner == i:
		var turn := 0.22 + (_at(o, "clinch") - _at(i, "clinch")) / 160.0 + 0.16 * _tr(o, "sprawl")
		if rng.randf() < clampf(turn, 0.05, 0.6) and not cage:
			_enter_clinch(o)
			_beat("clinch", o)
			if narrate:
				_log(o, "info", _say(["{a} esgrima por baixo dos dois braços e agora é quem manda na pegada.", "{a} recua o quadril, entra com a esgrima e vira o clinch."], o))
			return true
	return false


## Técnica de queda do lado `i`, pelo repertório e por onde a luta está.
func _pick_td(i: int, from_clinch: bool) -> String:
	var w := {}
	var tds: Dictionary = prof[i]["td"]
	for k: String in tds:
		var fr := String(Styles.takedown(k).get("from", "ambos"))
		if fr == "ambos" or (fr == "clinch") == from_clinch:
			var path := ("clinch/" if from_clinch else "livre/") + k
			var savvy := _savvy(i)
			w[k] = float(tds[k]) / (1.0 + 0.52 * float(_entries[1-i].get(path, 0.0)) * savvy)
			if not weapons.is_empty():
				if k == "puxar_guarda" and int(plans[i].por_baixo) != 2:
					w.erase(k)
				else:
					w[k] *= weapons[i].takedown_weight(k, from_clinch, cage, savvy)
					if k == "puxar_guarda" and _by_ufc():
						w[k] *= 0.3
	if w.is_empty():
		return "corpo" if from_clinch else "duas_pernas"
	var choice := String(RngUtil.weighted_key(rng, w))
	if _trace != null:
		_trace.mark(self,i,w,choice,"Queda a partir do clinch" if from_clinch else "Entrada em pé")
	return choice


## Quem defende a queda de cabeça baixa do outro pode pegar o pescoço: guilhotina puxando para a
## guarda, ou sprawl e d'arce/anaconda por cima. Devolve se aconteceu.
func _front_headlock(o: int) -> bool:
	var i := 1 - o
	var ch := (0.03 + 0.12 * _tr(o, "guillotine")) * clampf((_at(o, "finalizacao") - 40.0) / 40.0, 0.2, 1.4)
	if rng.randf() >= ch:
		return false
	var w := {}
	var subs: Dictionary = prof[o]["subs"]
	for k: String in subs:
		if bool(Styles.sub(k).get("pe", false)):
			w[k] = float(subs[k])
	var sid := "guilhotina" if w.is_empty() else String(RngUtil.weighted_key(rng, w))
	pos = "chao"
	if sid == "guilhotina":
		top = i
		gpos = "guarda"
		_log(o, "fin", _say(["{a} abraça o pescoço de {b} na entrada e puxa a guilhotina!", "{b} entra de cabeça baixa e {a} fecha a guilhotina!"], o))
	else:
		top = o
		gpos = "meia"
		_log(o, "fin", "%s sprawla, passa o braço por baixo e cai n%s %s!" % [f[o].short_name(), String(Styles.sub(sid).get("art", "o")), String(Styles.sub(sid)["name"])])
	if narrate or reel != null:
		_beat("pega_pescoco", o, {"sub": sid})
	_sub_attempt(o, sid, true)
	return true


## O especialista segura o chute e derruba (sanda, tailandês). `landed`: depois de levar o chute
## no corpo. Devolve se tentou.
func _catch_kick(d: int, att: int, landed: bool) -> bool:
	var ch := 0.1 * _tr(d, "catch") + (0.01 if landed else 0.02)
	if d == control_side or pos != "solto" or finished or rng.randf() >= ch:
		return false
	_hold_kick(d, att)
	return true


func _hold_kick(d: int, att: int) -> void:
	var rs: Array = round_stats.back()
	if not weapons.is_empty():
		weapons[att].punish()
	rs[d]["td_att"] += 1
	s[d]["total"]["td_att"] += 1
	var p := 0.5 + (_at(d, "queda") + _at(d, "clinch") - _at(att, "def_queda") - _at(att, "movimentacao")) / 200.0
	if rng.randf() < clampf(p, 0.15, 0.85):
		rs[d]["td"] += 1
		s[d]["total"]["td"] += 1
		pos = "chao"
		top = d
		gpos = "guarda" if rng.randf() < 0.6 else "meia"
		if narrate or reel != null:
			_beat("segura_chute", d, {"ok": true})
		_log(d, "queda", _say(["{a} segura o chute de {b} e derruba com uma rasteira!", "{a} prende a perna de {b} debaixo do braço e varre o pé de apoio."], d))
	elif narrate or reel != null:
		_beat("segura_chute", d, {"ok": false})
		if narrate:
			_log(d, "info", _say(["{a} segura o chute, mas {b} se equilibra num pé só e solta.", "{a} agarra a perna, {b} pula e se livra."], d))


## Quanto quem controla a pegada empurra rumo à tela, por segundo.
const WALK_TO_FENCE := 0.085
## Sem a tela nas costas de ninguém falta apoio para segurar: soltar é mais fácil.
const OPEN_MAT_BREAK := 0.12
## Chance de sair do abraço a cada trecho, antes de contar perna, força e pegada.
const CLINCH_EXIT := 0.36


## Uma pegada no centro não vale controle de grade. Caminhar com
## o adversário requer base e gasta a pegada, mesmo quando ele resiste.
func _press_tie(i: int, step: float) -> void:
	if ring or cage:
		return
	var drive := adjustments[i].cut + 0.48 * _tr(i, "chain") + 0.26 * _tr(i, "throws")
	var hold := clampf(0.72 + 0.49 * tie_edge - 0.38 * float(_grip_load[i]), 0.0, 1.0)
	var travel := step * (0.41 + drive) * hold * _support(i)
	space = clampf(space + _edge(i, travel), -1.0, 1.0)
	_grip_load[i] = minf(1.0, float(_grip_load[i]) + 0.16 * travel)
	cage = absf(space) > 0.83


func _enter_clinch(i: int) -> void:
	_body_contact(i, 1.55 if pos == "solto" else 0.86)
	if pos == "solto" and boxe == null:
		incidents.on_clash(self, i)
	pos = "clinch"
	dist = 2
	tie_owner = i
	tie_edge = 0.0


func _grip(i: int) -> String:
	if _pilot != null and pos == "clinch" and _pilot._grapple.ready(self, _pilot._grapple.owner, "nuca"):
		return "nuca"
	if cage:
		return "grade"
	if tie_edge < -0.28:
		return "braco"
	if tie_edge > 0.36 and _skill(i, "emenda") > _at(i, "clinch"):
		return "cintura"
	# No controle direto a especialidade ajuda a disputar a nuca.
	# A pegada só aparece no palco depois de conquistada.
	if _pilot == null and _tr(i, "plum") >= 0.6:
		return "nuca"
	if _tr(i, "throws") >= 0.5 or _tr(i, "ride") >= 0.5:
		return "cintura"
	return "braco"


## Soltar os braços não basta para voltar ao centro. Quem gira na grade
## precisa de apoio. Quem apenas empurra volta a trocar ali mesmo.
func _break_tie(i: int, grip: String, margin: float, turn := 0.0) -> void:
	var pinned := cage and i != tie_owner
	var pivot := pinned and margin > 0.38 and float(s[i].legs) < 0.65 and float(s[i].st) > 0.26
	if pinned:
		_observe(tie_owner, 1, pivot)
	var route := "giro" if pivot else ("quadro" if pinned or grip == "nuca" else "passo")
	pos = "solto"
	dist = 0 if route == "passo" and int(plans[i].distancia) == 0 and float(s[i].st) > 0.38 else 1
	if pivot:
		_count_exchange(i, "turns")
		cage = false
		space *= 0.56
		lane = (0.56 if f[i].southpaw else -0.56) * (1.0 if i == 0 else -1.0)
		if absf(turn) > 0.24:
			lane = _edge(i, 0.56 * signf(turn))
		angle_edge = 0.31 if i == 0 else -0.31
	elif cage:
		if adjustments.is_empty():
			space = (1.0 if tie_owner == 0 else -1.0) * maxf(0.84, absf(space))
		else:
			# O quadro separa os troncos. Quem abre mão do controle
			# para voltar à longa cria mais espaço do que o defensor.
			var step := (0.058 if pinned else 0.145) + 0.13 * clampf(margin, 0.0, 1.0)
			space = move_toward(space, 0.0, step * _support(i))
			cage = absf(space) > 0.83
	_spend(i, 0.008 if pivot else 0.004)
	var release := {"exit": route, "grip": grip}
	if absf(turn) > 0.24 and pivot:
		release["tie_turn"] = turn
	_beat("solta", i, release)
	if narrate:
		var desc := "{a} gira e sai da grade." if pivot else ("{a} desfaz a pegada, ainda perto da grade." if cage else "{a} abre espaço e sai do clinch.")
		_log(i, "info", _say([desc], i))


func _balance_clinch(dt: float) -> void:
	var c := [0.0, 0.0]
	for i in 2:
		# Sustentar o clinch em desvantagem cansa mais do que apoiar o peso na grade.
		var load := 0.008 if tie_owner == i and cage else 0.014
		_grip_load[i] = minf(1.0, float(_grip_load[i]) + dt * load * (1.24 - 0.004 * _at(i, "cardio")))
		c[i] = _skill(i, "grade") * 0.6 + _at(i, "forca") * 0.4 + 8.0 * maxf(_tr(i, "plum"), _tr(i, "cage")) + 4.0 * _tr(i, "throws")
		c[i] -= 4.0 * float(_unstable[i])
		c[i] -= 7.5 * float(_grip_load[i]) + 10.0 * float(s[i]["effort"]) + 14.0 * float(s[i]["rock"])
	if tie_owner < 0:
		tie_owner = 0 if c[0] >= c[1] else 1
	var dom := tie_owner
	# Quem perde os apoios precisa recuperar a posição dos braços antes de
	# atacar. Fadiga e pressão na grade contam no trecho seguinte.
	_clinch_margin = float(c[dom]) - float(c[1 - dom])
	var leverage := _clinch_margin / 42.0
	leverage += (float(s[dom].st) - float(s[1 - dom].st)) * 0.55
	leverage += _edge(dom, 0.16 * _mass_edge + 0.06 * _span_edge)
	leverage += (0.22 if cage else 0.0) + 0.12 * _tr(dom, "throws")
	tie_edge = lerpf(tie_edge, clampf(leverage, -1.0, 1.0), minf(dt / 12.0, 1.0))
	if not adjustments.is_empty() and dom != control_side:
		# Quem ganha a pegada anda com o outro até a grade. No meio da lona o clinch dura pouco.
		_press_tie(dom, WALK_TO_FENCE * dt * (1.0 if int(plans[dom].distancia) == 2 else 0.62))
	# Quem amarrou balançado limpa a cabeça enquanto segura; quem está caçando quer espaço para bater.
	for i in 2:
		if float(s[i]["rock"]) > 0.0:
			s[i]["rock"] = maxf(0.0, float(s[i]["rock"]) - dt * 0.012 * (0.5 + _savvy(i)))


func _clinch_contest() -> float:
	var dom := tie_owner
	var contest := 0.23 + 0.13 * (float(_grip_load[dom]) - float(_grip_load[1-dom])) - _clinch_margin / 115.0 - 0.12 * tie_edge
	if cage:
		contest -= 0.07 * _tr(dom, "cage")
	return clampf(contest, 0.06, 0.65)


func _switch_clinch(dom: int, inside := false, turn := 0.0) -> void:
	tie_owner = dom
	tie_edge = -0.35 * tie_edge
	_body_contact(dom, 1.13)
	_spend(dom, 0.005)
	if cage:
		# A inversão troca as costas de lado. O giro tira a pressão
		# máxima até o novo controlador conseguir firmar os pés.
		space = -space if adjustments.is_empty() else _edge(dom, 0.84 + 0.35 * maxf(0.0, absf(space) - 0.84))
	var move := {"switch": true}
	if inside:
		move["inside"] = true
	if absf(turn) > 0.24:
		move["tie_turn"] = turn
		lane = clampf(lane + _edge(dom, 0.34 * turn), -1.0, 1.0)
	_beat("clinch", dom, move)
	if narrate:
		_log(dom, "info", "%s inverte na grade." % f[dom].short_name() if cage else "%s ganha a disputa de braços no clinch." % f[dom].short_name())


func _break_chance(i: int, dom: int, grip: String) -> float:
	var pb := _cal(CLINCH_EXIT, 0.24) + (_at(i, "movimentacao") + _at(i, "forca") - _at(1 - i, "clinch") - _at(1 - i, "forca")) / 220.0
	if i != dom:
		pb *= (0.70 if grip in ["grade", "cintura"] else 0.88) * (1.0 - 0.36 * tie_edge)
	if i != dom and cage and not adjustments.is_empty():
		pb += 0.045 * (_expect(i, 2) - _expect(dom, 1))
	if not cage and not ring and not adjustments.is_empty():
		pb += OPEN_MAT_BREAK
	pb += 0.068 * (float(_grip_load[1-i]) - float(_grip_load[i]))
	pb -= 0.05 * float(s[i].effort) + 0.04 * minf(1.0, float(s[i].legs))
	return clampf(pb, 0.025, 0.76)


func _clinch_pick(att: int, dom: int, grip: String) -> String:
	var dirty := 1.0 + _tr(att, "dirty")
	var elb := 0.6 * (1.0 + _tr(att, "elbows") + 0.5 * _tr(att, "plum")) if bool(rules.get("elbows", true)) else 0.0
	var knees := (1.0 + _tr(att, "plum")) * (1.35 if grip == "nuca" and dom == att else 0.85)
	dirty *= 1.28 if grip in ["grade", "braco"] else 0.9
	var weights := {"joelhada_coxa_interna": 0.24 * knees if grip in ["grade", "cintura"] else 0.0,
		"joelhada_puxada": 0.86 * knees if grip == "nuca" and dom == att and _grip_load[att] < 0.64 else 0.0,
		"cotovelada_corpo": 0.56 * elb if grip in ["braco", "grade"] else 0.0,
		"overhand_curto": 0.25 * dirty if grip == "braco" else 0.0,
		"joelhada_tras": 0.26 * knees if grip == "nuca" and dom == att else 0.0,
		"gancho_ombro": 0.11 * dirty if grip == "braco" else 0.0, "uppercut_curto": 0.2 * dirty,
		"cotovelada_cruzada": 0.21 * elb if grip == "nuca" else 0.0,
		"cotovelada_subida": 0.22 * elb if grip == "braco" else 0.0,
		"cotovelada_corte": 0.18 * elb if dom == att else 0.0,
		"joelhada_coxa_frente": knees * (0.36 if cage else 0.1),
		"gancho_interno": 0.26 * dirty, "soco_cintura": 0.23 * dirty,
		"uppercut_costela": 0.18 * dirty, "uppercut_saida": 0.16 * dirty if dom != att else 0.0,
		"joelhada_lateral": 0.31 * knees if grip != "cintura" else 0.0,
		"cotovelada_interna": elb * 0.27, "cotovelada_recuo": elb * 0.15 if grip == "braco" else 0.0,
		"joelhada_diagonal": 0.31 * knees if grip == "nuca" else 0.09 * knees,
		"cotovelada_volta": 0.25 * elb if grip == "braco" else 0.07 * elb, "cruzado_corpo": 0.20 * dirty,
		"gancho_pa": 0.19 * dirty, "joelhada_curta": 0.34 * knees, "gancho_costela": 0.26 * dirty,
		"uppercut_corpo": 0.18 * dirty, "cotovelada_horizontal": 0.38 * elb,
		"joelhada": 0.94 * knees, "cotovelada": elb,
		"joelhada_curva": 0.36 * knees, "joelhada_frente": 0.34 * knees,
		"cotovelada_curta": elb * 0.44, "cotovelada_diagonal": elb * 0.29 if dom == att else 0.0,
		"soco_curto": 0.62 * dirty, "uppercut_frente": 0.25 * dirty,
		"gancho": 0.65 * dirty, "uppercut": 0.54 * dirty, "cotovelada_ascendente": elb * 0.45,
		"joelhada_coxa": 0.7 * knees}
	for technique: String in weights:
		weights[technique] *= Styles.strike_mult(prof[att], SCHOOL_MOVE.get(technique, technique))
	var selected := String(RngUtil.weighted_key(rng, weights))
	if _trace != null:
		_trace.mark(self,att,weights,selected,"Golpe curto com pegada de " + grip)
	return selected


func _clinch_hit(att: int, kind: String, k: int) -> bool:
	var releases_hand := not kind.begins_with("joelhada")
	_grip_load[att] = minf(1.0, float(_grip_load[att]) + (0.028 if releases_hand else 0.014))
	if att == tie_owner:
		tie_edge = maxf(-1.0, tie_edge - (0.063 if releases_hand else 0.024))
	return _strike(att, k, false, kind, 2)


func _tick_clinch(dt: float) -> void:
	_balance_clinch(dt)
	# A disputa por dentro vem antes da inversão. Se o defensor perde
	# o braço, continua preso. Se vence, o giro ainda depende da base.
	var outside := 1 - tie_owner
	var contest := _clinch_contest()
	var seek := clampf(contest * 1.8 + 0.14 * _tr(outside, "cage"), 0.12, 0.96)
	if rng.randf() < seek:
		if _hand_fight.pummel(self, outside):
			var grip_ready := _hand_fight.bonus(self, outside, "dominar")
			var rotate := 0.48 + 0.24 * grip_ready + 0.09 * _tr(outside, "throws")
			if rng.randf() < rotate:
				_switch_clinch(outside)
	var dom := tie_owner
	var grip := _grip(dom)
	var rs: Array = round_stats.back()
	for i in 2:
		if float(s[1 - i]["rock"]) > 0.3 and rng.randf() < 0.22 * _killer(i) * float(s[1 - i]["rock"]):
			pos = "solto"
			dist = 1
			_beat("solta", i, {"hunt": true})
			_log(i, "info", _say(["{a} empurra {b} para longe e vai atrás.", "{a} não quer abraço: abre espaço para soltar as mãos."], i))
			return
	if cage:
		rs[dom]["ctrl"] += dt * FENCE_CTRL
		s[dom]["total"]["ctrl"] += dt * FENCE_CTRL
	# Quem não quer o clinch tenta sair.
	for i in 2:
		# Quem quer o abraço também solta, para bater de longe ou recomeçar a entrada.
		var free := 1.0 if int(plans[i]["distancia"]) < 2 and int(plans[i]["jogo"]) < 2 else _cal(0.35, 0.0)
		if free > 0.0:
			var pb := _break_chance(i, dom, grip) * free
			var roll := rng.randf()
			if roll < pb:
				_break_tie(i, grip, 1.0 - roll / pb)
				return
	# Queda do clinch
	for i in 2:
		var intent: float = [0.02, 0.16, 0.36][int(plans[i]["jogo"])] * (0.5 + _at(i, "queda") / 100.0)
		if i == dom:
			intent *= (1.0 + 0.42 * tie_edge) * (1.32 if grip == "cintura" else 1.0)
		intent *= _shot_window(i, false) * (1.0 + 0.5 * _tr(i, "throws") + 0.3 * _tr(i, "cage"))
		if rng.randf() < intent * _shot_scale * _shot_bias(i) * _score_shot(i) * (1.3 if i == dom else 0.7):
			_takedown(i, true)
			return
	# Golpes curtos
	var balance := tie_edge - 0.48 * (float(_grip_load[dom]) - float(_grip_load[1 - dom]))
	var att := dom if rng.randf() < clampf(0.7 + balance * 0.16, 0.42, 0.92) else 1 - dom
	var n: int = [1, 1, 2, 2, 3][rng.randi_range(0, 4)] if _by_ufc() else rng.randi_range(1, 3)
	# Abrir a pegada para bater custa controle. Com o braço preso, cabe só uma resposta.
	if float(_grip_load[att]) > 0.74 or (att != dom and balance > 0.42 and grip in ["cintura", "nuca"]):
		n = 1
	elif float(s[att].effort) > 0.52 or (att == dom and grip == "cintura"):
		n = mini(n, 2)
	for k in n:
		_clinch_hit(att, _clinch_pick(att, dom, grip), k)
		if finished or pos != "clinch":
			return
	_spend(0, 0.004)
	_spend(1, 0.004)
	if narrate and commentary_rng.randf() < 0.2:
		_log(dom, "info", "%s trabalha %s." % [f[dom].short_name(), "prensando na grade" if cage else ("as joelhadas pela nuca" if _tr(dom, "plum") >= 0.6 else "no clinch pelo pescoço")])


# --- Chão ---------------------------------------------------------------------------------

func _ground_actions() -> int:
	var count := 0
	for st: Dictionary in round_stats.back():
		count += int(st["sig_land"]) + int(st["soft"]) + int(st["sub_att"]) + int(st["td"])
	return count


## Clinch parado na grade também acaba na voz do árbitro. Quem bate e tenta a queda ganha tempo.
func _watch_clinch(dt: float, active: bool) -> void:
	if adjustments.is_empty() or finished or pos != "clinch" or t >= round_s:
		return
	clinch_idle = maxf(0.0, clinch_idle + (dt if not active else -0.35 * dt))
	if clinch_idle < 24.0 / ref_stop:
		return
	clinch_idle = 0.0
	var held := tie_owner
	pos = "solto"
	dist = 1
	space = move_toward(space, 0.0, 0.30)
	cage = not ring and absf(space) > 0.83
	if narrate or reel != null:
		_beat("solta", held, {"referee": true})
	_log(-1, "info", "Pouca ação no clinch, o árbitro separa os dois.")


## O aviso dá aos dois uma oportunidade de trabalhar antes da separação.
func _watch_ground(dt: float, active: bool) -> void:
	if active or finished or pos != "chao" or gpos not in ["guarda", "meia"] or t >= round_s or spar != null and spar.floor_side() >= 0:
		ground_idle = 0.0
		ground_warned = false
		return
	ground_idle += dt
	var patience := 30.0 / ref_stop
	if ground_warned and ground_idle >= patience + 14.0:
		pos = "solto"
		top = -1
		gpos = ""
		cage = false
		dist = 1
		if not adjustments.is_empty():
			space = move_toward(space, 0.0, 0.42)
		if _pilot != null:
			_pilot.reset_position(self)
		if narrate or reel != null:
			_beat("levanta", -1, {"referee": true})
		_log(-1, "info", "Sem ação no chão, o árbitro manda os dois levantarem.")
	elif not ground_warned and ground_idle >= patience:
		ground_warned = true
		_beat("aviso", -1)
		_log(-1, "info", "O árbitro pede ação no chão.")


func _balance_ground(dt: float) -> void:
	var tp := top
	var bt := 1 - top
	var rs: Array = round_stats.back()
	rs[tp]["ctrl"] += dt
	s[tp]["total"]["ctrl"] += dt
	# A primeira disputa depois da passagem é de estabilização. Quem
	# abre a postura para bater cede espaço para a fuga ou a raspagem.
	if _pin_owner != tp or _pin_position != gpos:
		_hip_space = 0.0
	else:
		_hip_space = maxf(0.0, _hip_space - dt * (0.035 + 0.024 * maxf(0.0, pin_edge)))
	if _pin_owner != tp:
		pin_edge = 0.0
	elif _pin_position != gpos:
		pin_edge *= 0.28
	_pin_owner = tp
	_pin_position = gpos
	# Uma base estabilizada permite descansar os braços. A guarda ativa,
	# o trabalho por baixo e as disputas sem apoio custam pegada.
	_grip_load[tp] = clampf(float(_grip_load[tp]) + dt * (0.006 - pin_edge * 0.012), 0.0, 1.0)
	_grip_load[bt] = clampf(float(_grip_load[bt]) + dt * (0.005 + pin_edge * 0.004), 0.0, 1.0)
	var balance := (_skill(tp, "controle") - _skill(bt, "levantar")) / 44.0
	balance += (float(s[tp].st) - float(s[bt].st)) * 0.6
	balance += 0.22 * (float(_grip_load[bt]) - float(_grip_load[tp]))
	balance += _edge(tp, 0.17 * _mass_edge)
	balance += 0.11 * (float(_unstable[bt]) - float(_unstable[tp]))
	balance -= 0.24 * _hip_space
	balance += 0.19 * (_tr(tp, "ride") - _tr(bt, "guard"))
	balance += 0.26 if gpos in ["costas", "montada", "lateral"] else (-0.13 if cage else 0.0)
	balance += 0.2 if int(plans[tp]["por_cima"]) == 2 else 0.0
	balance += Holds.mod(self, "ride")
	pin_edge = lerpf(pin_edge, clampf(balance, -1.0, 1.0), minf(dt / 15.0, 1.0))


## Para passar a guarda é preciso soltar a pressão. O especialista em
## controle estabiliza antes, o de golpes procura espaço para bater.
## Após várias pontes, a base aberta torna a passagem arriscada.
func _pass_chance(i: int, base: float) -> float:
	if adjustments.is_empty():
		return base
	if gpos == "costas":
		return 0.0
	if gpos == "montada":
		return base
	var frames := smoothstep(0.8, 2.8, adjustments[i].frames) * _savvy(i)
	var freed := _hip_space + maxf(0.0, -pin_edge) * 0.6
	var comfort := (0.19 + 0.13 * _tr(i, "ride")) * pin_edge
	var style := 0.09 * _tr(i, "back") - 0.09 * _tr(i, "gnp")
	return clampf(base + comfort + style - freed * (0.17 + 0.25 * frames), 0.03, 0.69)


## Quantos golpes quem bate por cima solta agora na luta simulada: uns descem a mão sem parar, outros seguram e escolhem.
func _ground_blows(i: int) -> int:
	var n := 1.3 * float(_habit[i]["chao"])
	return int(n) + int(rng.randf() < n - floorf(n))


func _tick_ground(dt: float) -> void:
	var start_pos := gpos
	var tp := top
	var bt := 1 - top
	_balance_ground(dt)
	var p_top := 0.56 + 0.065 * pin_edge + (_skill(tp, "controle") - _at(bt, "por_baixo")) / 200.0 + 0.04 * _tr(tp, "ride") - 0.04 * _tr(bt, "guard")
	if gpos in ["costas", "montada", "lateral"]:
		p_top += 0.04 * _tr(tp, "ride")
	elif gpos == "guarda":
		p_top -= 0.04 * _tr(bt, "guard")
	p_top += 0.1 * (float(s[bt]["effort"]) - float(s[tp]["effort"]))
	if not adjustments.is_empty() and _signals[tp].w != 0.0:
		p_top += 0.036 * _expect(tp, 3) * (1.0 - _hip_space)
	if rng.randf() < clampf(p_top, 0.14, 0.89):
		Holds.work(self, tp)
		match int(plans[tp]["por_cima"]):
			0:
				# Quem bate por cima também aproveita as costas e a montada: o adversário que vira
				# para fugir dos socos entrega o pescoço (o mata-leão do wrestler de controle).
				if gpos in ["costas", "montada"] and rng.randf() < ((0.2 if gpos == "costas" else 0.07) + 0.05 * (_tr(tp, "ride") + _tr(tp, "back"))) * _cal(_sub_volume, 0.52) * _sub_bias(tp):
					_sub_attempt(tp, _pick_sub(tp, true))
					return
				for _k in _ground_blows(tp) if _by_ufc() else rng.randi_range(1, 3):
					_gnp(tp)
					if finished or _break_posture(bt):
						return
				if rng.randf() < _pass_chance(tp, 0.14):
					_advance(tp)
			1:
				if _can_sub_from_top() and rng.randf() < (0.16 + 0.05 * (_tr(tp, "back") + _tr(tp, "legs"))) * _cal(_sub_volume, 0.52) * _sub_bias(tp):
					_sub_attempt(tp, _pick_sub(tp, true))
				elif _by_ufc() and rng.randf() < 0.62:
					# Bate para o outro levantar os braços e abrir o pescoço.
					for _k in rng.randi_range(1, 2):
						_gnp(tp)
						if finished or _break_posture(bt):
							return
				else:
					_advance(tp)
			2:
				# Só amarrar por cima não resolve uma desvantagem. O jogo
				# de controle procura golpes do espaço que já conquistou.
				if _by_ufc() and gpos in ["costas", "montada", "lateral"] and rng.randf() < 0.08 * _sub_volume * _sub_bias(tp):
					_sub_attempt(tp, _pick_sub(tp, true))
				elif rng.randf() < _pass_chance(tp, _cal(0.34, 0.40)):
					_advance(tp)
				elif rng.randf() < _cal(0.55 * float(_habit[tp].get("chao", 1.0)), 0.35) + _cal(0.40, 0.53) * maxf(0.0, _late_risk[tp]):
					_gnp(tp)
			3:
				_stand_from_top(tp)
				return
	else:
		Holds.work(self, bt)
		match int(plans[bt]["por_baixo"]):
			0:
				_get_up(bt)
			1:
				if gpos in ["guarda", "meia"]:
					# Quem joga de perna entra no pé do outro em vez de raspar.
					if rng.randf() < 0.25 * _tr(bt, "legs") * _cal(_sub_volume, 0.52) * _sub_bias(bt):
						_sub_attempt(bt, _pick_sub(bt, false, true))
					else:
						_sweep(bt)
				else:
					_recover(bt)
			2:
				if gpos in ["guarda", "meia"] and rng.randf() < (0.22 + 0.12 * _tr(bt, "guard") + 0.08 * _tr(bt, "legs")) * _cal(_sub_volume, 0.52) * _sub_bias(bt):
					_sub_attempt(bt, _pick_sub(bt, false))
				else:
					_recover(bt)
	# Com a chave fechada só resta disputar os próximos ajustes.
	if _submission != null or finished:
		return
	_spend(tp, 0.003)
	_spend(bt, 0.005)
	# 1.52.0: embaralhada. No MMA de verdade quase ninguém passa minutos preso por baixo: a cada
	# trecho a posição pode se perder e os dois voltam em pé (mais na guarda, perto da grade e com o
	# de baixo inteiro; menos contra quem sabe cavalgar).
	if pos == "chao" and not finished and gpos == start_pos and tp == top:
		# Uma transição por trecho. Na montada ou nas costas a fuga primeiro recupera espaço.
		var esc := 0.025 + (0.16 if gpos in ["guarda", "meia"] else 0.0) + (0.06 if cage else 0.0)
		esc += clampf((_skill(bt, "levantar") - _skill(tp, "controle")) / 460.0, -0.07, 0.07)
		esc *= clampf(0.52 + float(s[bt]["st"]) * 0.67, 0.45, 1.2)
		esc -= 0.076 * pin_edge
		esc += Holds.mod(self, "esc")
		esc += 0.06 * (_tr(bt, "scramble") - _tr(tp, "ride"))
		# A base de quem bate no chão abre espaço para o adversário.
		# A guarda presa e o fôlego curto dificultam aproveitar a janela.
		esc += _hip_space * (0.16 if gpos in ["guarda", "meia"] else 0.085)
		esc += 0.035 * (float(_grip_load[tp]) - float(_grip_load[bt]))
		esc -= 0.085 * float(s[bt].winded) + 0.03 * float(s[bt].sting)
		esc *= _cal(ESCAPE * float(_slip[tp]), 1.0)
		if rng.randf() < clampf(esc, 0.015, 0.52):
			if gpos not in ["meia", "guarda"] and Holds.current(self) != "tartaruga":
				_regain_space(bt)
				return
			_free_stand(bt)
			if narrate and commentary_rng.randf() < 0.6:
				_log(bt, "info", _say(["{a} embaralha e volta a ficar de pé.", "Na troca de posição, {a} se levanta.", "{a} usa a grade e fica de pé."], bt))


## Após anular um golpe, a guarda ativa pode puxar o braço e interromper
## a série. A ponte custa fôlego e só prepara a tentativa de saída.
func _break_posture(bt: int) -> bool:
	if gpos not in ["guarda", "meia"] or _impact_kind not in ["miss", "block"]:
		return false
	if float(s[bt].rock) > 0.34 or float(s[bt].st) < 0.16:
		return false
	var chance := 0.10 + 0.23 * _tr(bt, "guard") + 0.08 * _savvy(bt)
	chance += 0.23 * _hip_space - 0.09 * pin_edge
	chance *= _support(bt) * (1.0 - 0.32 * float(s[bt].effort))
	if rng.randf() >= clampf(chance, 0.03, 0.58):
		return false
	if not _hand_fight.posture(self, bt, "prender"):
		return false
	# O peso de cima encosta no peito. A mão que ia bater agora apoia.
	_grip_load[1 - bt] = minf(1.0, float(_grip_load[1 - bt]) + 0.063)
	_spend(1 - bt, 0.004)
	if int(plans[bt].por_baixo) == 1:
		_sweep(bt)
	elif int(plans[bt].por_baixo) == 0:
		_get_up(bt)
	return true


## Somente depois de vencer a disputa e soltar a cintura. Mat return
## e subida ainda presa no clinch continuam exatamente junto à grade.
func _free_stand(i: int) -> void:
	pos = "solto"
	dist = 1
	if not adjustments.is_empty() and cage:
		var step := 0.19 + 0.16 * _support(i) + 0.08 * _tr(i, "scramble") + 0.07 * _hip_space
		space = move_toward(space, 0.0, step)
		cage = absf(space) > 0.83
		lane = _edge(i, step if _stance(i) == 1 else -step)
		angle_edge = _edge(i, step * 0.6)
	_beat("levanta", i)


func _stand_from_top(tp: int) -> void:
	var bt := 1 - tp
	_free_stand(tp)
	_log(tp, "info", "%s se levanta e deixa %s voltar." % [f[tp].short_name(), f[bt].short_name()])


func _gnp(tp: int, forced := "") -> void:
	var bt := 1 - tp
	var rs: Array = round_stats.back()
	var pos_acc: float = {"guarda": -0.08, "meia": 0.0, "lateral": 0.08, "montada": 0.15, "costas": 0.12}.get(gpos, 0.0)
	var acc := clampf(0.52 + (_skill(tp, "gnp") - _at(bt, "por_baixo")) / 150.0 + pos_acc + float(s[bt]["rock"]) * 0.2 + 0.04 * _tr(tp, "gnp"), 0.15, 0.9)
	# Erguer o tronco dá alavanca, mas tira peso do quadril. A guarda pode
	# usar essa folga para sair, sobretudo quando o apoio de cima já cansou.
	var posture: float = {"guarda": 0.38, "meia": 0.45, "lateral": 0.39, "montada": 0.7, "costas": 0.29}.get(gpos, 0.5)
	posture = clampf(posture + 0.28 * pin_edge - 0.21 * _hip_space - 0.17 * float(_grip_load[tp]) + 0.15 * _tr(tp, "gnp"), 0.04, 1.0)
	var held := Holds.current(self)
	acc = clampf(acc + Holds.mod(self, "acc"), 0.15, 0.9)
	var frame := clampf(_hip_space + 0.35 * maxf(0.0, -pin_edge) - 0.2 * float(_grip_load[bt]), 0.0, 1.0)
	acc = clampf(acc + 0.085 * pin_edge - 0.106 * frame, 0.15, 0.9)
	# Na contagem do UFC, o golpe curto de quem só segura por cima não é significativo.
	var room := posture + 0.35 * float(s[bt]["rock"]) - SIG_POSTURE
	var heavy := _pilot != null or (rng.randf() < clampf(room / 0.9 + 0.5, 0.0, 1.0) if _by_ufc() else room >= 0.0)
	var tried := "sig_att" if heavy else "soft_att"
	rs[tp][tried] += 1
	s[tp]["total"][tried] += 1
	var open_guard := gpos in ["meia", "guarda"]
	if _pilot != null:
		var lift := _pilot._grapple.bonus(self, tp, "bater")
		if _pilot._grapple.ready(self, bt, "prender"):
			lift -= _support(bt)
		posture = clampf(posture + 0.48 * lift, 0.04, 1.0)
		acc = clampf(acc + 0.16 * lift, 0.07, 0.92)
	pin_edge = maxf(-1.0, pin_edge - (0.145 if open_guard else 0.065) * (0.62 + 0.8 * posture))
	_hip_space = minf(1.0, _hip_space + (0.09 if open_guard else 0.038) * posture * (1.0 - float(s[bt]["rock"])))
	_spend(tp, 0.003)
	# O golpe de cima: soco, martelo, cotovelada (onde a regra deixa) e joelhada no corpo de quem
	# está nos cem quilos; a escola de quem bate muda a mistura.
	var gw := {"soco": 1.0, "martelo": 0.45 * (1.0 + _tr(tp, "gnp"))}
	if bool(rules.get("elbows", true)):
		gw["cotovelada"] = 0.4 * (1.0 + _tr(tp, "elbows") + 0.5 * _tr(tp, "gnp"))
	if gpos in ["lateral", "meia"] or held == "tartaruga":
		gw["joelhada"] = 0.35 * (1.0 + _tr(tp, "plum"))
	gw["martelo"] *= 0.53 + posture
	if gw.has("cotovelada"):
		gw["cotovelada"] *= 1.42 - posture
	var gk := forced if gw.has(forced) else String(RngUtil.weighted_key(rng, gw))
	if _trace != null and not gw.has(forced):
		_trace.mark(self,tp,gw,gk,"Golpe por cima · " + gpos)
	if hurt != null:
		hurt.pound(self, tp, gk)
	if bt == control_side and direct_guard == "guarda":
		acc = maxf(0.08, acc - 0.24 * (1.0 - 0.65 * float(s[bt].guard_load)))
	elif bt == control_side and direct_guard == "enquadrar":
		acc = minf(0.95, acc + 0.12)
	var roll := rng.randf()
	if roll >= acc:
		s[bt]["unans"] = 0
		s[bt].flurry *= 0.38
		# Cada golpe que ele trava ou esquiva é tempo ganho para a cabeça voltar.
		s[bt].fade = maxf(0.01, float(s[bt].fade) - 1.1) if float(s[bt].fade) > 0.0 else 0.0
		var defense := "block" if (roll - acc) / (1.0 - acc) < 0.68 + 0.22 * frame else "slip"
		if defense == "block":
			incidents.on_ground_strike(self, tp, gpos, gk)
		var target := "body" if gk == "joelhada" and not bool(rules.get("ground_knees", false)) else "head"
		_impact(tp, gk, target, 0.45 * (0.7 + 0.6 * posture), 0.0, defense)
		_defense_work(bt, defense)
		if hurt != null and defense == "block" and target == "head":
			hurt.guard(tp, gk, 0.45)
		if narrate or reel != null:
			_beat("gnp", tp, {"hit": false, "gk": gk, "posture": posture, "frame": frame, "z": target, "def": defense})
		return
	incidents.on_ground_strike(self, tp, gpos, gk)
	var landed := "sig_land" if heavy else "soft"
	rs[tp][landed] += 1
	s[tp]["total"][landed] += 1
	var mult: float = {"guarda": 0.75, "meia": 0.9, "lateral": 1.05, "montada": 1.3, "costas": 1.1}.get(gpos, 1.0)
	var dmg := MAT_FORCE * mult * (0.5 + _at(tp, "potencia") / 100.0 * 0.5 + _at(tp, "forca") / 250.0) * ko_factor * _cal(_hit_sim, 1.0) * rng.randf_range(0.6, 1.3) * (1.0 + 0.25 * _tr(tp, "gnp"))
	var quality := _contact_quality(tp, acc, roll, false)
	dmg *= 1.0 + Holds.mod(self, "force")
	dmg *= (0.85 + 0.3 * posture) * (1.0 - 0.12 * frame)
	dmg *= 1.0 - 0.10 * float(s[tp]["effort"])
	dmg *= {"soco": 1.0, "martelo": 0.9, "cotovelada": 1.15, "joelhada": 1.05}.get(gk, 1.0)
	# A regra habilita o alvo. Joelhadas no corpo têm o mesmo peso nos dois regulamentos.
	var to_head := rng.randf() < 0.75 and (gk != "joelhada" or bool(rules.get("ground_knees", false)))
	if gk == "joelhada" and to_head:
		dmg *= 1.2
	if not bool(rules.get("elbows", true)):
		dmg *= 0.9
	if spar != null:
		dmg = spar.soften(dmg)
	dmg = _impact(tp, gk, "head" if to_head else "body", dmg, quality)
	if heavy:
		_record_quality(tp, quality)
	rs[tp]["dmg"] += dmg
	s[tp]["total"]["dmg"] += dmg
	s[tp].unans = 0
	s[tp].flurry = 0.0
	s[bt]["unans"] = int(s[bt]["unans"]) + 1
	if to_head:
		if heavy:
			rs[tp]["head"] += 1
			s[tp]["total"]["head"] += 1
		var shock := _absorb(bt, dmg, quality, gk, true)
		if rng.randf() < clampf((shock - 0.8) * 0.45, 0.0, 0.5):
			s[bt]["rock"] = minf(spar.ROCK if spar != null and spar.light() else 1.0, float(s[bt]["rock"]) + 0.25)
		if hurt != null or spar != null:
			pass
		elif rng.randf() < dmg * 0.04 * (2.5 if gk == "cotovelada" else (1.18 if gk == "martelo" else 0.9)):
			_bleeding(bt, dmg, gk, rng.randf_range(0.15, 0.4) * _cut_depth(bt, gk, quality))
		else:
			_bleeding(bt, dmg, gk)
		if narrate or reel != null:
			_beat("gnp", tp, {"hit": true, "dmg": dmg, "quality": quality, "z": "head", "gk": gk, "posture": posture, "frame": frame})
		if hurt != null:
			hurt.tell(self, tp)
			if finished:
				return
		if narrate and (dmg > 0.8 or commentary_rng.randf() < 0.3):
			var gl: Array = {"soco": ["{a} castiga {b} com socos por cima.", "{a} solta o peso das mãos em {b}."],
				"martelo": ["Martelada de {a} na cabeça de {b}.", "{a} desce o punho fechado como martelo em {b}."],
				"cotovelada": ["Cotovelada de {a} de cima para baixo em {b}!", "{a} abre espaço e acerta a cotovelada curta em {b}."],
				"joelhada": ["Joelhada de {a} na cabeça de {b} no chão!"]}.get(gk, ["{a} castiga {b} com socos por cima."])
			_log(tp, "golpe" if dmg < 0.95 else "forte", _say(gl, tp))
		# No chão o árbitro para quando quem está embaixo não se defende mais.
		if gpos in ["lateral", "montada", "costas"] or float(s[bt]["rock"]) > 0.55:
			var fading := float(s[bt].fade) > 0.0
			if float(s[bt]["rock"]) > 0.35 and int(s[bt]["unans"]) >= (2 if fading else 4):
				var p := (float(s[bt]["rock"]) * 0.5 + int(s[bt]["unans"]) * 0.03) * ref_stop * 0.55 * lerpf(1.0, _round_danger(), 0.4)
				p *= 0.55 + 0.58 * smoothstep(0.38, 1.36, float(s[bt].flurry))
				if fading:
					p = clampf(p * 1.2, 0.0, 0.8)
				if bt == control_side:
					# O árbitro dá tempo a quem cobre o rosto e faz por onde ficar. Parado, ele entra logo.
					p *= 0.35 if direct_guard in ["guarda", "enquadrar"] else 1.35
				if rng.randf() < p:
					_finish(tp, "TKO", "nocaute técnico (socos no chão)", {"ko": "chao", "gk": gk})
					_log(tp, "fim", "%s só cobre o rosto, %s continua batendo e o árbitro encerra!" % [f[bt].short_name(), f[tp].short_name()])
	else:
		if heavy:
			rs[tp]["body"] += 1
			s[tp]["total"]["body"] += 1
		_absorb_body(bt, gk, dmg * (1.0 - 0.2 * _tr(bt, "tough")), quality, true)
		if hurt != null:
			hurt.low(self, tp, "body", gk, dmg, quality)
		if narrate or reel != null:
			_beat("gnp", tp, {"hit": true, "dmg": dmg, "quality": quality, "z": "body", "gk": gk, "posture": posture, "frame": frame})
		if narrate and gk == "joelhada" and commentary_rng.randf() < 0.4:
			_log(tp, "golpe", _say(["{a} crava a joelhada nas costelas de {b} nos cem quilos.", "Joelhada de {a} no corpo de {b}, que perde o ar."], tp))


## `leap`: a transição maior pula uma posição e, por isso, falha mais.
func _advance(tp: int, take_back := false, leap := false) -> void:
	var bt := 1 - tp
	var p := 0.24 + 0.13 * pin_edge + (_at(tp, "por_cima") - _at(bt, "por_baixo")) / 150.0
	if _pilot != null:
		p += 0.14 * _pilot._grapple.bonus(self, tp, "passar")
		if play_rules and tp == control_side:
			p += 0.09 * _pilot.spin - (0.10 if leap else 0.0)
	p = clampf(p - 0.075 * _hip_space + Holds.mod(self, "pass"), 0.04, 0.82)
	var roll := rng.randf()
	if roll >= p:
		if gpos in ["guarda", "meia", "lateral"] and roll - p < 0.26:
			_contest_ground(bt, "trava", true)
		if narrate and commentary_rng.randf() < 0.25:
			_log(bt, "info", "%s segura bem por baixo e não deixa %s passar." % [f[bt].short_name(), f[tp].short_name()])
		return
	var i := GROUND_ORDER.find(gpos)
	var nxt := gpos
	if gpos == "costas":
		if Holds.current(self) == "tartaruga":
			Holds.change(self, tp, "ganchos")
		return
	if gpos in ["lateral", "montada"] and (take_back or rng.randf() < 0.3 + 0.25 * _tr(tp, "back")):
		nxt = "costas"
	elif gpos == "meia" and rng.randf() < 0.12 * maxf(_tr(tp, "back"), _tr(tp, "ride")):
		nxt = "costas"
	elif i >= 0 and i < GROUND_ORDER.size() - 1:
		nxt = GROUND_ORDER[mini(i + (2 if leap else 1), GROUND_ORDER.size() - 1)]
	if nxt == gpos:
		return
	gpos = nxt
	_beat("passa", tp)
	var rs: Array = round_stats.back()
	rs[tp]["adv"] += 1
	s[tp]["total"]["adv"] += 1
	var txt := {"meia": "{a} passa para a meia-guarda.", "lateral": "{a} passa a guarda e estabiliza nos cem quilos.", "montada": "{a} monta! Posição perigosa para {b}.", "costas": "{a} pega as costas de {b}!"}
	_log(tp, "chao", _say([txt[gpos]], tp))


func _regain_space(bt: int) -> void:
	var previous := gpos
	gpos = "lateral" if previous == "costas" else "meia"
	_beat("repoe", bt, {"from": previous})
	if narrate:
		_log(bt, "info", "%s tira os ganchos, mas continua por baixo na lateral." % f[bt].short_name() if previous == "costas" else "%s recupera a meia-guarda." % f[bt].short_name())


## Uma defesa de passagem, uma tentativa de levantar ou uma raspagem
## incompleta disputa a base sem virar queda, reversão ou avanço no placar.
func _contest_ground(bt: int, action: String, partial: bool) -> void:
	var tp := 1 - bt
	var drive := clampf(0.78 + (_skill(bt, "levantar") - _skill(tp, "controle")) / 120.0 + 0.16 * _tr(bt, "scramble") - 0.22 * float(s[bt].effort), 0.28, 1.15)
	if partial and not adjustments.is_empty():
		# A tentativa abre espaço, sem garantir a saída. Na meia-guarda,
		# o atleta que já tem a grade por perto senta e anda com o quadril.
		adjustments[tp].frames = minf(4.0, adjustments[tp].frames + 1.0)
		if action == "sobe" and not ring and not cage and _edge(tp, space) > 0.43:
			space = clampf(space + _edge(tp, 0.17 * drive), -1.0, 1.0)
			cage = absf(space) > 0.83
	if partial:
		_hip_space = minf(1.0, _hip_space + drive * (0.63 if action == "sobe" else 0.41))
		pin_edge = maxf(-1.0, pin_edge - 0.14 * drive)
	else:
		_hip_space *= 0.35
		pin_edge = minf(1.0, pin_edge + 0.085)
	_spend(tp, 0.006 if partial else 0.003)
	if action == "trava":
		_spend(bt, 0.004)
	_beat("disputa", bt, {"attempt": action, "partial": partial, "hips": _hip_space})
	if action == "sobe":
		_count_exchange(tp, "rides")
	if narrate and action == "sobe":
		var desc := "{a} chega a sentar, mas {b} impede a subida." if partial else "{b} estabiliza por cima e corta a tentativa de {a} de levantar."
		_log(bt, "chao", _say([desc], bt))


func _get_up(bt: int) -> void:
	if gpos not in ["guarda", "meia"] and Holds.current(self) != "tartaruga":
		_recover(bt)
		return
	var tp := 1 - bt
	var pen: float = {"guarda": 0.05, "meia": 0.0, "lateral": -0.08, "montada": -0.13, "costas": -0.1}.get(gpos, 0.0)
	var p := _cal(0.14, 0.21) + (_at(bt, "por_baixo") * 0.4 + _at(bt, "forca") * 0.3 + _at(bt, "velocidade") * 0.3 - _at(tp, "por_cima") * 0.7 - _at(tp, "forca") * 0.3) / 120.0 + pen
	p -= 0.12 * pin_edge
	p += Holds.mod(self, "rise")
	if cage and not ring:
		p += 0.07 * clampf(_skill(bt, "levantar") / 70.0, 0.5, 1.4)
	p += 0.06 * _tr(bt, "scramble") - 0.05 * _tr(tp, "ride")
	if _pilot != null:
		p += 0.16 * _pilot._grapple.bonus(self, bt, "levantar")
	p = clampf((p + 0.16 * _hip_space - 0.055 * float(s[bt].effort)) * _cal(lerpf(1.0, float(_slip[tp]), 0.6), 1.0), 0.04, 0.75)
	_spend(bt, 0.012)
	var roll := rng.randf()
	if roll < p:
		_observe(tp, 3, false)
		# Wrestler de controle devolve ao chão quem levanta (o "mat return").
		var ride := 0.22 * _tr(tp, "ride") * clampf(_at(tp, "queda") / 70.0, 0.5, 1.3)
		if not adjustments.is_empty():
			ride *= (1.0 + 0.31 * pin_edge - 0.48 * _hip_space) * _support(tp)
		if rng.randf() < ride:
			var rs: Array = round_stats.back()
			rs[tp]["td_att"] += 1
			rs[tp]["td"] += 1
			s[tp]["total"]["td_att"] += 1
			s[tp]["total"]["td"] += 1
			gpos = "costas" if rng.randf() < 0.25 * _tr(tp, "back") + 0.1 else "meia"
			_hip_space = 0.0
			_body_contact(tp, 2.22)
			if _pilot != null:
				_pilot.fell = true
			_beat("mat_return", tp)
			_spend(bt, 0.01)
			_log(tp, "queda", _say(["{b} levanta, mas {a} cola nas costas e devolve ao chão.", "{b} quase sai, {a} prende a cintura e derruba de novo.", "Mat return de {a}: {b} volta para o chão."], tp))
			return
		if not ring and rng.randf() < (0.55 if cage else 0.18) and (cage or adjustments.is_empty()):
			_enter_clinch(tp)
			cage = true
			_beat("levanta", bt)
			_log(bt, "info", "%s levanta pela grade, ainda preso no clinch." % f[bt].short_name())
		else:
			_free_stand(bt)
			_log(bt, "info", "%s consegue se levantar." % f[bt].short_name())
	else:
		_observe(tp, 3, true)
		_contest_ground(bt, "sobe", roll - p < (0.34 if cage and not ring else 0.22))


func _sweep(bt: int) -> void:
	var tp := 1 - bt
	# Guarda de jiu-jitsu: a raspagem é a outra metade da ameaça de finalização.
	var p := 0.17 - 0.11 * pin_edge + (_at(bt, "por_baixo") - _at(tp, "por_cima")) / 130.0 + 0.06 * _tr(bt, "guard")
	if _pilot != null:
		p += 0.18 * _pilot._grapple.bonus(self, bt, "raspar")
	p = clampf(p + 0.12 * _hip_space + Holds.mod(self, "sweep"), 0.03, 0.6)
	_spend(bt, 0.01)
	var roll := rng.randf()
	if roll < p:
		top = bt
		gpos = "meia" if rng.randf() < 0.5 else "guarda"
		_beat("raspa", bt)
		var rs: Array = round_stats.back()
		rs[bt]["rev"] += 1
		s[bt]["total"]["rev"] += 1
		_log(bt, "chao", "%s raspa e fica por cima de %s!" % [f[bt].short_name(), f[tp].short_name()])
	elif roll - p < 0.33:
		_contest_ground(bt, "ponte", roll - p < 0.18)


func _recover(bt: int) -> void:
	if gpos in ["guarda", "meia"] or Holds.current(self) == "tartaruga":
		_get_up(bt)
		return
	var tp := 1 - bt
	var p := 0.42 + Holds.mod(self, "back") + (_at(bt, "por_baixo") - _at(tp, "por_cima")) / 140.0
	p += 0.09 * (_tr(bt, "scramble") + _tr(bt, "guard") - _tr(tp, "ride"))
	p += (0.08 if cage else 0.0) - (0.09 if gpos == "costas" else 0.0)
	if _pilot != null:
		p += 0.18 * _hip_space - 0.095 * pin_edge
		p += 0.17 * _pilot._grapple.bonus(self, bt, "repor")
	_spend(bt, 0.009)
	if rng.randf() < clampf(p, 0.08, 0.72):
		_regain_space(bt)


func _can_sub_from_top() -> bool:
	return gpos in ["meia", "lateral", "montada", "costas"]


## Finalização do lado `i` pelo repertório e pela posição (por cima ou por baixo). `legs_only`:
## só chave de perna.
func _pick_sub(i: int, on_top: bool, legs_only: bool = false) -> String:
	var w := {}
	var subs: Dictionary = prof[i]["subs"]
	var side := "top" if on_top else "bottom"
	for k: String in subs:
		var info := Styles.sub(k)
		if legs_only and not bool(info.get("leg", false)):
			continue
		if gpos in (info.get(side, []) as Array):
			w[k] = float(subs[k]) * (3.0 if k == sigs[i] else 1.0) * Holds.sub_weight(self, k)
	if w.is_empty():
		if legs_only:
			return "chave_calcanhar" if gpos != "guarda" else "botinha"
		match gpos:
			"costas":
				return "mata_leao"
			"montada":
				return "chave_braco"
			"lateral":
				return "kimura"
			"meia":
				return "guilhotina" if not on_top else "kimura"
		return "triangulo" if not on_top else "katagatame"
	var choice := String(RngUtil.weighted_key(rng, w))
	if _trace != null:
		_trace.mark(self,i,w,choice,"Finalização a partir de " + gpos)
	return choice


## Tentativa de finalização `sid` (ver styles.json › subs). `announced`: o lance já foi narrado.
## `depth`: quantas já vieram emendadas antes desta.
func _sub_attempt(i: int, sid: String, announced: bool = false, depth: int = 0) -> void:
	var o := 1 - i
	var info := Styles.sub(sid)
	var name := String(info.get("name", sid))
	var art := "a" if String(info.get("art", "a")) == "a" else ""
	var rs: Array = round_stats.back()
	rs[i]["sub_att"] += 1
	s[i]["total"]["sub_att"] += 1
	var off := _skill(i, "encaixe") * 0.75 + _at(i, "forca") * 0.1 + _at(i, "qi") * 0.15
	var dfn := _skill(o, "escape") * 0.75 + _at(o, "forca") * 0.1 + _at(o, "qi") * 0.15
	var bonus: float = {"costas": 0.14, "montada": 0.08, "lateral": 0.05, "meia": 0.02, "guarda": 0.0}.get(gpos, 0.0)
	bonus += Holds.mod(self, "sub")
	if i != top:
		bonus = -0.04
	# Chave de perna contra quem nunca treinou isso: o calcanhar estoura antes de bater.
	if bool(info.get("leg", false)):
		bonus += 0.03 * _tr(i, "legs") + (0.05 if _tr(o, "legs") < 0.3 else -0.03)
	# A emenda pega quem acabou de gastar a defesa na primeira.
	if depth > 0:
		bonus += 0.03
	# O atacante também precisa sustentar a pegada. Dois exaustos não equivalem
	# a um atacante descansado finalizando um defensor sem fôlego.
	var squeeze_fatigue := 1.0 - float(s[i]["st"])
	bonus += 0.048 * (float(_grip_load[o]) - float(_grip_load[i]))
	_grip_load[i] = minf(1.0, float(_grip_load[i]) + 0.11 + 0.05 * depth)
	_grip_load[o] = minf(1.0, float(_grip_load[o]) + 0.06)
	bonus += pin_edge * (0.06 if i == top else -0.055)
	if _pilot != null and depth == 0:
		bonus += 0.085 * _pilot._grapple.bonus(self, i, "finalizar")
	if top >= 0 and _pin_owner == top and _pin_position == gpos:
		bonus += _hip_space * (-0.046 if i == top else 0.038)
	if o == control_side and direct_guard == "guarda":
		bonus -= 0.10 * _support(o)
	elif o == control_side and direct_guard in ["pesar", "enquadrar"]:
		bonus += 0.07
	var p_lock := clampf((_cal(LOCK * _lock_sim, 0.22) - squeeze_fatigue * 0.08 + (off - dfn) / 130.0 + bonus + (1.0 - float(s[o]["st"])) * 0.15 + float(s[o]["rock"]) * 0.25) * (float(SUB_DANGER[clampi(round_no - 1, 0, 4)]) if _by_ufc() else lerpf(1.0, _round_danger(), 0.5)) * lerpf(1.0, sub_factor, 0.7), 0.03, 0.78)
	_spend(i, 0.018)
	if play_rules and _pilot != null:
		# No anel a maioria das entradas vira disputa. Quem já segurava a transição fecha a porta.
		p_lock = clampf(0.74 + p_lock * 0.5, 0.40, 0.97)
		if o == control_side and direct_guard in ["guarda", "pesar", "enquadrar"]:
			p_lock *= 0.62
	if rng.randf() >= p_lock:
		if narrate or reel != null:
			_beat("fin", i, {"sub": sid, "lock": false, "chain": depth})
		if narrate and not announced:
			_log(o, "info", "%s ameaça um%s %s, mas %s se defende." % [f[i].short_name(), art, name, f[o].short_name()])
		elif narrate:
			_log(o, "info", "%s tira a cabeça e escapa da %s." % [f[o].short_name(), name] if art == "a" else "%s escapa do %s." % [f[o].short_name(), name])
		if _chain_sub(i, sid, depth):
			return
		if i != top and rng.randf() < 0.25:
			_advance(top)
		return
	rs[i]["sub_lock"] += 1
	s[i]["total"]["sub_lock"] += 1
	if narrate or reel != null:
		_beat("fin", i, {"sub": sid, "lock": true, "chain": depth})
	if not announced:
		_log(i, "fin", "%s encaixa um%s %s!" % [f[i].short_name(), art, name])
	var p_tap := clampf(0.52 - squeeze_fatigue * 0.12 + (off - dfn) / 120.0 + (1.0 - float(s[o]["st"])) * 0.2 + float(s[o]["rock"]) * 0.25 - _at(o, "coracao") / 900.0, 0.06, 0.85)
	# A briga pela finalização vem em etapas: quem ataca ajusta e aperta, quem defende briga com
	# as mãos. Quanto mais fundo e quanto mais teimoso quem está preso, mais longa a briga.
	var squeezes := 2 + int(_at(o, "coracao") > 72.0)
	# Divide a chance total em riscos condicionais. A defesa pode ceder antes
	# do último ajuste, e cada etapa resistida cobra fôlego dos dois.
	var hazard := 1.0 - pow(1.0 - p_tap, 1.0 / squeezes)
	var leverage := _tr(i, "back") if gpos == "costas" else (_tr(i, "guard") if top != i else _tr(i, "ride"))
	if bool(info.get("leg", false)):
		leverage = _tr(i, "legs") - _tr(o, "legs")
	# A reação é encadeada. A margem conquistada no primeiro ajuste não
	# desaparece no segundo. Cada lado leva em conta o esforço acumulado.
	var on_top := top == i
	var control := (pin_edge if on_top else -pin_edge) if _pin_owner == top and _pin_position == gpos else 0.0
	var balance := clampf(control * 0.25 + 0.16 * leverage + (off - dfn) * 0.005, -0.55, 0.55)
	var hold := Submission.new()
	hold.attacker = i
	hold.sid = sid
	hold.depth = depth
	hold.count = squeezes
	hold.hazard = hazard
	hold.leverage = leverage
	hold.balance = balance
	_submission = hold
	if play_rules and _pilot != null:
		var edge := (off - dfn) / 62.0 + 1.5 * bonus + 0.55 * (float(s[i]["st"]) - float(s[o]["st"])) + 0.50 * float(s[o]["rock"]) + 0.16 * leverage
		hold.duel = SubDuel.new()
		hold.duel.setup(i, edge, clampf(0.45 * _savvy(i) + 0.0055 * off, 0.0, 1.0),
			clampf(0.45 * _savvy(o) + 0.0055 * dfn, 0.0, 1.0), rng)
		hold.duel.may_switch = not _next_hold(i, sid).is_empty()


## A chave que o mesmo encaixe oferece a partir daqui, da mais treinada para a menos.
func _next_hold(i: int, sid: String) -> String:
	var best := ""
	var weight := -1.0
	var subs: Dictionary = prof[i]["subs"]
	for nx: String in SUB_CHAIN.get(sid, []):
		if gpos not in (Styles.sub(nx).get("top" if i == top else "bottom", []) as Array):
			continue
		var w := float(subs.get(nx, 0.0)) + (1.0 if nx == sigs[i] else 0.0)
		if w > weight:
			weight = w
			best = nx
	return best


## Só a luta jogada passa por aqui. O fim é do árbitro, o caminho até ele é dos dois analógicos.
func _tick_duel(dt: float) -> void:
	var hold := _submission
	var duel := hold.duel
	var i := hold.attacker
	var o := 1 - i
	var sid := hold.sid
	if hold.response == "soltar":
		_submission = null
		_beat("escapa", o, {"sub": sid})
		_log(i, "chao", _say(["{a} solta o encaixe para manter a posição."], i))
		return
	var could := duel.can_switch()
	var aim := [Vector2.INF, Vector2.INF]
	if control_side == i:
		aim[0] = _pilot.aim
	else:
		aim[1] = _pilot.aim
	var worn := [float(duel.spent[0]), float(duel.spent[1])]
	duel.step(dt, aim, rng)
	# Girar cobra dos dois. Prender alguém também cansa o antebraço.
	_spend(i, dt * 0.0055 + maxf(0.0, float(duel.spent[0]) - float(worn[0])) * 0.045)
	_spend(o, dt * (0.0045 + 0.0050 * duel.cover) + maxf(0.0, float(duel.spent[1]) - float(worn[1])) * 0.045)
	_grip_load[i] = minf(1.0, float(_grip_load[i]) + dt * 0.034)
	_grip_load[o] = minf(1.0, float(_grip_load[o]) + dt * 0.024)
	if duel.can_switch() and not could and i != control_side:
		var flow := 0.16 + _at(i, "finalizacao") / 260.0 + 0.16 * maxf(_tr(i, "guard"), maxf(_tr(i, "back"), _tr(i, "legs")))
		if rng.randf() < flow:
			hold.response = "trocar"
	if hold.response == "trocar":
		hold.response = ""
		var nxt := _next_hold(i, sid)
		if duel.can_switch() and not nxt.is_empty():
			var to := Styles.sub(nxt)
			_log(i, "fin", "%s não desiste: perde %s e emenda %s%s!" % [f[i].short_name(), String(Styles.sub(sid).get("name", sid)), "um " if String(to.get("art", "a")) == "o" else "uma ", String(to.get("name", nxt))])
			hold.sid = nxt
			hold.depth += 1
			hold.quiet = 0.0
			duel.change_hold()
			duel.may_switch = duel.may_switch and hold.depth < 2 and not _next_hold(i, nxt).is_empty()
			(round_stats.back() as Array)[i]["sub_att"] += 1
			s[i]["total"]["sub_att"] += 1
			_beat("fin", i, {"sub": nxt, "lock": true, "chain": hold.depth})
			return
	hold.quiet += dt
	if hold.quiet >= 0.80:
		hold.quiet = 0.0
		hold.next += 1
		_beat("aperta", i, {"sub": sid, "n": hold.next, "of": hold.next + 1, "response": "apertar" if duel.cover > 0.5 else ("escapar" if duel.cover < 0.1 else ""),
			"tension": snappedf(duel.meter, 0.01), "leverage": snappedf(duel.cover * 1.2 - 0.6, 0.01)})
		if hold.next == 2 and narrate:
			_log(o, "info", _say(["{b} briga com as mãos e não bate!", "{a} ajusta e aperta mais. {b} resiste!", "{b} está em apuros, mas segue lutando."], i))
	if duel.tapped():
		_submission = null
		_end_submission(i, sid, 2, true)
	elif duel.escaped():
		_submission = null
		var clean := duel.clean_escape()
		var below := i != top
		_end_submission(i, sid, 2, false)
		if clean and not finished and pos == "chao" and top != -1 and (i != top) == below:
			_punish_miss(i)


## A defesa que quase não deixou encostar troca de lugar com quem se jogou na chave.
func _punish_miss(i: int) -> void:
	var o := 1 - i
	if i == top:
		top = o
		gpos = "guarda"
		(round_stats.back() as Array)[o]["rev"] += 1
		s[o]["total"]["rev"] += 1
		_beat("raspa", o)
		_log(o, "chao", "%s aproveita a defesa e inverte a posição." % f[o].short_name())
	elif gpos != "costas":
		_advance(o)


## O primeiro aperto leva 0,8 s. Depois cada ajuste ocupa seu próprio
## intervalo no relógio, mesmo em uma luta sem palco ou perto do gongo.
func _tick_submission(dt: float) -> void:
	var hold := _submission
	hold.wait -= dt
	if hold.wait > 0.000001:
		return
	var i := hold.attacker
	var o := 1 - i
	var sid := hold.sid
	var depth := hold.depth
	var squeezes := hold.count
	var leverage := hold.leverage
	var balance := hold.balance
	var hazard := hold.hazard
	var choke := sid in CHOKES
	var response := hold.response
	if _pilot == null and response.is_empty():
		# A primeira defesa costuma ser de mãos nos estrangulamentos.
		# Uma ponte contra a chave exige quadril e apoio. O rival pode
		# escolher gastar a pegada no ajuste se a defesa atrasar.
		var cover := _savvy(o) * _support(o) * (1.0 - 0.5 * float(s[o].rock))
		var push := float(pers[i].get("boldness", 0.5)) * _support(i)
		var reaction := rng.randf()
		if reaction < cover * (0.65 if hold.next == 0 else 0.43):
			response = "escapar" if choke or float(s[o].legs) > 0.7 else "ponte"
		elif reaction > 1.0 - (0.19 + 0.57 * push) * (1.0 - 0.56 * float(_grip_load[i])):
			response = "apertar"
	_submission = null
	if response == "soltar":
		_beat("escapa", o, {"sub": sid})
		_log(i, "chao", _say(["{a} solta o encaixe para manter a posição."], i))
		return
	var n := hold.next
	var pressure := float(n + 1) / squeezes
	var edge := float(s[i]["st"]) - float(s[o]["st"]) + 0.35 * leverage
	var resistance := _savvy(o) * (1.0 - float(_grip_load[o])) - 0.5
	balance = clampf(balance + 0.11 * edge - 0.14 * resistance - 0.10 * float(_grip_load[i]), -0.8, 0.8)
	var phase := float(n) / (squeezes - 1)
	# Uma resposta por ajuste. Tirar a mão ataca a pegada. Fazer a
	# ponte rende espaço, mas é menos eficaz contra um estrangulamento.
	if response == "apertar":
		balance = minf(0.8, balance + 0.24 * _support(i))
		hazard *= 1.18
		_spend(i, 0.009)
	elif response in ["ponte", "escapar"]:
		var relief := (0.20 if choke else 0.42) if response == "ponte" else (0.39 if choke else 0.23)
		if response == "ponte":
			_hip_space = minf(1.0, _hip_space + 0.24)
		hazard *= 1.0 - relief * _support(o)
		balance = maxf(-0.8, balance - 0.21)
		_spend(o, 0.012 if response == "ponte" else 0.008)
	elif control_side == i:
		hazard *= 0.71
	elif o == control_side and direct_guard == "guarda":
		hazard *= 0.87
	var risk := hazard * (0.56 + 0.36 * phase + edge * 0.18 + 0.26 * balance)
	risk *= lerpf(0.90, 1.12, phase) if choke else lerpf(1.13, 0.90, phase)
	# O antebraço já fatigado perde força ao sustentar a contração.
	# Uma chave que exige mais ajustes cobra essa perda mesmo quando
	# o defensor também está cansado e não consegue abrir a pegada.
	var load_fraction := float(_grip_load[i])
	var fatigue := 1.0 - float(s[i].st)
	var sustained := load_fraction * (0.28 + 0.16 * phase + 0.14 * fatigue)
	risk *= 1.0 - sustained
	_grip_load[i] = minf(1.0, float(_grip_load[i]) + (0.044 if choke else 0.027))
	_grip_load[o] = minf(1.0, float(_grip_load[o]) + (0.032 if choke else 0.046))
	_spend(i, 0.008 + 0.005 * pressure)
	_spend(o, 0.010 + 0.004 * maxf(0.0, balance))
	_beat("aperta", i, {"sub": sid, "n": n + 1, "of": squeezes, "response": response,
			"tension": pressure, "leverage": snappedf(balance, 0.01)})
	var tapped := rng.randf() < risk
	if not tapped:
		if n == 0 and narrate:
			_log(o, "info", _say(["{b} briga com as mãos e não bate!", "{a} ajusta e aperta mais. {b} resiste!", "{b} está em apuros, mas segue lutando."], i))
		if n + 1 < squeezes:
			hold.next = n + 1
			hold.wait = 0.73 if choke else 0.63
			hold.response = ""
			hold.balance = balance
			_submission = hold
			return
	_end_submission(i, sid, depth, tapped)


## Bateu, apagou ou escapou. Serve à conta por ajustes e ao anel.
func _end_submission(i: int, sid: String, depth: int, tapped: bool) -> void:
	var o := 1 - i
	var rs: Array = round_stats.back()
	var name := String(Styles.sub(sid).get("name", sid))
	var art := "a" if String(Styles.sub(sid).get("art", "a")) == "a" else ""
	if tapped:
		var how := _sub_end(i, o, sid)
		var det := "finalização (%s)" % name
		if how == "sleep":
			det = "finalização técnica (%s)" % name
		elif how == "break":
			det = "finalização (%s, lesão)" % name
		_finish(i, "FIN", det, {"sub": sid, "how": how})
		match how:
			"sleep":
				_log(i, "fim", "%s não bate e apaga no %s! O árbitro tira %s de cima. Finalização técnica!" % [f[o].short_name(), name, f[i].short_name()])
			"break":
				_log(i, "fim", "%s não bate, a articulação cede e o árbitro para! Vitória de %s." % [f[o].short_name(), f[i].short_name()])
			_:
				_log(i, "fim", "%s bate! Vitória de %s por finalização." % [f[o].short_name(), f[i].short_name()])
		if sid == sigs[i] and narrate:
			_log(i, "forte", "É a especialidade de %s!" % f[i].short_name())
	else:
		_spend(o, 0.02)
		if narrate or reel != null:
			_beat("escapa", o, {"sub": sid})
		_log(o, "info", "%s aguenta firme e escapa d%s %s." % [f[o].short_name(), "a" if art == "a" else "o", name])
		if _chain_sub(i, sid, depth + 1):
			return
		if i != top and rng.randf() < 0.3:
			top = i
			gpos = "guarda"
			rs[i]["rev"] += 1
			s[i]["total"]["rev"] += 1
			_beat("raspa", i)
			_log(i, "chao", "%s aproveita a defesa e inverte a posição." % f[i].short_name())


## Como a finalização acaba: quem bate ("tap"), quem não bate e apaga no estrangulamento
## ("sleep") e quem não bate e tem a articulação estourada ("break"). Coração alto e pouco
## sangue-frio fazem não bater.
func _sub_end(i: int, o: int, sid: String) -> String:
	var stubborn := clampf(_at(o, "coracao") / 100.0 * 0.6 + 0.4 * float(pers[o].get("boldness", 0.5)) - 0.25 * float(pers[o].get("composure", 0.5)), 0.0, 1.0)
	var r := rng.randf()
	if sid in CHOKES:
		return "sleep" if r < 0.02 + 0.1 * stubborn + 0.03 * _tr(i, "back") else "tap"
	return "break" if r < 0.02 + 0.08 * stubborn + 0.05 * _tr(i, "legs") * float(bool(Styles.sub(sid).get("leg", false))) else "tap"


## Emenda outra finalização quando a primeira é defendida (a chave de braço que vira triângulo, a
## guilhotina que vira d'arce). Só quem tem jogo de finalização faz isso. Devolve se emendou.
func _chain_sub(i: int, sid: String, depth: int) -> bool:
	if i == control_side or finished or pos != "chao" or depth >= 2:
		return false
	var on_top := i == top
	var opts: Array = []
	for nx: String in SUB_CHAIN.get(sid, []):
		if gpos in (Styles.sub(nx).get("top" if on_top else "bottom", []) as Array):
			opts.append(nx)
	if opts.is_empty():
		return false
	var flow := 0.1 + _at(i, "finalizacao") / 400.0 + 0.12 * maxf(_tr(i, "guard"), maxf(_tr(i, "back"), _tr(i, "legs")))
	flow *= (0.5 + 0.5 * float(s[i]["st"])) * (0.55 if depth > 0 else 1.0)
	if rng.randf() >= flow:
		return false
	var w := {}
	var subs: Dictionary = prof[i]["subs"]
	for nx: String in opts:
		w[nx] = float(subs.get(nx, 0.0)) + 0.3 + (1.0 if nx == sigs[i] else 0.0)
	var nxt := String(RngUtil.weighted_key(rng, w))
	var to := Styles.sub(nxt)
	_log(i, "fin", "%s não desiste: perde %s e emenda %s%s!" % [f[i].short_name(), String(Styles.sub(sid).get("name", sid)), "um " if String(to.get("art", "a")) == "o" else "uma ", String(to.get("name", nxt))])
	_sub_attempt(i, nxt, true, depth + 1)
	return true


# --- Fim de luta, pontuação ----------------------------------------------------------------

func _finish(winner: int, method: String, detail: String, scene: Dictionary = {}) -> void:
	if spar != null and spar.goes_on(self, winner, method, scene):
		return
	finished = true
	result = {"winner": winner, "method": method, "detail": detail, "round": round_no, "time": minf(round_s, t)}
	if narrate or reel != null:
		var data := {"m": method, "medical": detail.begins_with("interrupção médica") or detail == "desistência no corner"}
		data.merge(scene)
		_beat("fim", winner, data)


func whole_fight() -> bool:
	return rules.get("judging", "round") == "luta"


# Peso comum do impacto efetivo. Um movimento concluído só entra pelo efeito
# que produziu (avanço, reversão ou ação efetiva), não pela contagem isolada.
static func _judge_impact(st: Dictionary, jd: Dictionary) -> float:
	var strikes := float(st["dmg"]) + float(st["kd"]) * 4.0
	strikes = maxf(0.0, strikes + float(st["hurt"]) * 0.7 + float(st["clean"]) * 0.04 - float(st["glance"]) * 0.06)
	var grapple := float(st["sub_lock"]) * 3.0 + float(st["adv"]) * 0.7 + float(st["rev"]) * 0.6
	return strikes * float(jd["st"]) + grapple * float(jd["gr"])


func _score_round() -> void:
	if whole_fight():
		return
	var rs: Array = round_stats.back()
	# Impacto efetivo primeiro, pela proporção entre os dois (o round 30 a 10 é tão claro quanto o
	# 60 a 20); agressividade e controle só pesam no round que ninguém levou no ataque. Cada juiz
	# vê o round do seu lugar na grade: no apertado os três discordam (no UFC, perto de uma decisão
	# em cada seis é dividida), no claro não. Round 10-10 quase não existe (menos de 1%). O 10-8
	# pede domínio de verdade e perigo (knockdown, finalização encaixada ou surra): perto de um
	# round em vinte. Calibrado com tools/sim_realism_probe.gd.
	for j in 3:
		var jd: Dictionary = judges[j]
		var impact := [_judge_impact(rs[0], jd), _judge_impact(rs[1], jd)]
		var x := log((float(impact[0]) + 1.0) / (float(impact[1]) + 1.0))
		if absf(x) < 0.15:
			# Agressividade efetiva desempata. Avançar sem acertar ou
			# insistir em quedas defendidas não rende pontos sozinho.
			var initiative := int(rs[0].sig_land) + int(rs[0].soft) - int(rs[1].sig_land) - int(rs[1].soft) + int(rs[0].td) - int(rs[1].td)
			var aggression := clampf(initiative * 0.018, -0.12, 0.12) * float(jd["ag"])
			if absf(aggression) < 0.03:
				aggression += clampf((float(rs[0]["ctrl"]) - float(rs[1]["ctrl"])) / 45.0, -1.0, 1.0) * 0.05
			x += aggression * (1.0 - absf(x) / 0.15)
		# Sem ação efetiva não há impacto cuja magnitude possa ser mal percebida.
		if impact[0] + impact[1] > 0.0:
			x += _judge_view(j, 0.0) * 0.33 * float(jd["noise"])
		var card := [10, 10]
		if absf(x) >= 0.01:
			var winner := 0 if x > 0.0 else 1
			var loser := 1 - winner
			var lead := float(impact[winner]) - float(impact[loser])
			var dominant := lead >= 21.0 and float(impact[winner]) > 4.5 * maxf(0.5, float(impact[loser]))
			var threat := int(rs[winner]["kd"]) > 0 or int(rs[winner]["sub_lock"]) >= 2 or float(rs[winner]["dmg"]) >= 21.0
			card[loser] = 8 if dominant and threat else 9
		for i in 2:
			if incidents != null:
				card[i] -= int(incidents.points[i])
			if (cards[j] as Array).is_empty():
				card[i] -= int(miss_point[i])
		cards[j].append(card)


## Regulamento sem empate: o DEEP obriga cada juiz a apontar um vencedor em qualquer luta; o
## Superior Challenge e o ROAD FC (que vai a um round extra) não deixam disputa de título empatada.
func _must_decide() -> bool:
	return bool(rules.get("forced", false)) or (title and bool(rules.get("no_draw", false)))


## O juiz que empatou escolhe pela luta inteira, com o mesmo critério de impacto; sem diferença,
## vale quem tentou mais golpes e quedas, e por fim quem controlou mais tempo. Sem sorteio.
func _forced_pick(j: int) -> int:
	var jd: Dictionary = judges[j]
	var t0: Dictionary = s[0]["total"]
	var t1: Dictionary = s[1]["total"]
	var d := _judge_impact(t0, jd) - _judge_impact(t1, jd)
	if is_zero_approx(d):
		d = float(int(t0["sig_att"]) + int(t0["soft_att"]) + int(t0["td_att"]) - int(t1["sig_att"]) - int(t1["soft_att"]) - int(t1["td_att"]))
	if is_zero_approx(d):
		d = float(t0["ctrl"]) - float(t1["ctrl"])
	return 1 if d < 0.0 else 0


## Como o juiz `j` enxerga o round (normal centrada em zero). Sorteio próprio da comissão: o
## resultado da luta não muda por causa da papeleta, só a papeleta.
func _judge_view(j: int, extra: float) -> float:
	var jr := RandomNumberGenerator.new()
	jr.seed = hash([_judge_seed, round_no, j, extra])
	return jr.randfn(0.0, 1.0)


## A mesa que fica na ficha da luta: só quem julgou. Os critérios de cada juiz já decidiram e pesavam
## um décimo do save de um presidente com anos de carreira.
func _panel() -> Array:
	return judges.map(func(j: Dictionary) -> Dictionary: return {"id": j.get("id", ""), "name": j.get("name", "")})


func finalize() -> Dictionary:
	if finished:
		result["judges"] = _panel()
		result["stats"] = [s[0]["total"], s[1]["total"]]
		if not (cards[0] as Array).is_empty():
			result["rcards"] = cards.duplicate(true)
		result.merge(incidents.pack(), true)
		return result
	var votes := [0, 0]
	var ballots := []
	var totals: Array = []
	for j in 3:
		var pick := -1
		if whole_fight():
			# Aplicar o mesmo critério de impacto aos totais; não somar papeletas de rounds.
			var jd: Dictionary = judges[j]
			var dj := _judge_impact(s[0]["total"], jd) - _judge_impact(s[1]["total"], jd) + _judge_view(j, 1.0) * float(jd["noise"]) * 0.6
			dj -= 4.0 * float(incidents.lost[0] - incidents.lost[1])
			if absf(dj) > 0.6 * float(jd["noise"]):
				pick = 0 if dj > 0.0 else 1
			ballots.append(pick)
		else:
			var tot := [0, 0]
			for c: Array in cards[j]:
				tot[0] += int(c[0])
				tot[1] += int(c[1])
			totals.append(tot)
			if tot[0] != tot[1]:
				pick = 0 if tot[0] > tot[1] else 1
		if pick < 0 and _must_decide():
			pick = _forced_pick(j)
			if whole_fight():
				ballots[j] = pick
		if pick >= 0:
			votes[pick] += 1
	var method := "DEC"
	var winner := -1
	var detail := ""
	if votes[0] >= 2 or votes[1] >= 2:
		winner = 0 if votes[0] > votes[1] else 1
		var against: int = votes[1 - winner]
		if votes[winner] == 3:
			detail = "decisão unânime"
		elif against == 1:
			detail = "decisão dividida"
		else:
			detail = "decisão majoritária"
	else:
		method = "EMP"
		detail = "empate"
	if whole_fight() and winner >= 0:
		detail += " (luta inteira)"
	result = {"winner": winner, "method": method, "detail": detail, "round": rounds, "time": round_s,
		"judges": _panel(), "stats": [s[0]["total"], s[1]["total"]]}
	if whole_fight():
		result["ballots"] = ballots
	else:
		result["cards"] = totals
		result["rcards"] = cards.duplicate(true)
	result.merge(incidents.pack(), true)
	return result


## Falta acidental com a luta já na segunda metade: as papeletas decidem, contando o round
## interrompido (Regras Unificadas).
func technical_decision() -> void:
	_score_round()
	finalize()
	result["round"] = round_no
	result["time"] = minf(round_s, t)
	result["detail"] = String(result["detail"]).replace("decisão ", "decisão técnica ").replace("empate", "empate técnico")
	finished = true
	if narrate or reel != null:
		_beat("fim", int(result["winner"]), {"m": result["method"], "tech": true})


# --- Narração -----------------------------------------------------------------------------

func _beat(type: String, side: int, data: Dictionary = {}) -> void:
	if reel == null and not narrate:
		return
	_dress(type, side, data)
	if hurt != null:
		hurt.mark(type, data)
	if reel != null:
		# A fita curta não pode perder a inversão de base numa instrução do córner.
		if not data.has("stances") and (int(plans[0].base) != 0 or int(plans[1].base) != 0):
			data["stances"] = [_stance(0), _stance(1)]
		reel.record(self, type, side, data)
	if not narrate:
		return
	var b := _row(type, side, data)
	if _trace != null:
		_trace.record(self, side, type, b)
	b["id"] = beats.size() + 1
	if type == "golpe" and not _cast.is_empty():
		# A tela já desenhava este golpe. O número diz qual, e a fita curta não precisa dele.
		b["flown"] = int(_cast.id)
	b["work"] = [_work_since_beat.x, _work_since_beat.y]
	_work_since_beat = Vector2.ZERO
	if not beats.is_empty():
		var last: Dictionary = beats.back()
		if last.pos != pos or last.g != gpos or last.top != top or last.cage != cage:
			b["from_position"] = [last.pos, last.g, last.top, last.cage]
		if pos == "chao" or last.pos == "chao":
			# O nome próprio da posição (tartaruga, joelho na barriga), de onde a dupla saiu e aonde chegou.
			var held := Holds.current(self)
			b.merge({"from": last.get("to", last.g), "to": held if held != "" else gpos, "top_from": last.top})
	beats.append(b)


## O golpe do rival que está no ar, com a mesma ficha de um lance pronto. Não entra na fita nem no
## placar: a tela desenha o gesto com ele até o lance de verdade chegar.
func _sketch(side: int, data: Dictionary) -> Dictionary:
	_dress("golpe", side, data)
	# O choque ainda não aconteceu. A força esperada vem da técnica.
	var heavy := clampf(0.20 + 0.42 * float(_sheet(String(data.k))["pow"]), 0.2, 0.9)
	data["impulse"] = heavy
	data["recoil"] = 0.15
	data["imbalance"] = 0.16
	data["impact_kind"] = ""
	return _row("golpe", side, data)


## Tudo o que depende do instante do lance, na ordem em que a fita sempre gravou.
func _dress(type: String, side: int, data: Dictionary) -> void:
	if _pilot != null:
		data["direct"] = true
		data["stances"] = [_stance(0), _stance(1)]
		if type == "golpe" and side == control_side:
			var from: float = _pilot._step.leaning(self)
			if from != 0.0:
				# Saiu da esquiva: 1 com o peso na esquerda do próprio corpo, -1 na direita.
				data["lean_from"] = int(from)
	if type in ["golpe", "gnp", "kd", "balanca", "clinch", "queda", "mat_return"]:
		data["impulse"] = _contact.x
		data["recoil"] = _contact.y
		data["imbalance"] = _contact.z
		if type in ["golpe", "gnp"]:
			data["impact_kind"] = _impact_kind
			# Centésimos da duração de referência. O filme reproduz o
			# ritmo original mesmo depois da evolução dos atributos.
			var action := String(data.get("k", data.get("gk", "")))
			var fatigue := 0.12 * float(s[side].effort) + 0.11 * float(s[side].winded)
			fatigue += 0.096 * float(s[side].sting) if action.begins_with("chute") else 0.058 * float(s[side].guard_load)
			var tempo := 1.0 + fatigue + (68.0 - _at(side, "velocidade")) * 0.0023
			tempo -= _rhythm[side].z * (0.124 if _combo_i > 0 else 0.078)
			tempo += 0.046 * float(_unstable[side])
			if type == "golpe" and pos == "solto":
				tempo -= 0.37 * (_style[side].x - 1.0)
				if _combo_i > 0:
					tempo -= 0.036 * (_tr(side, "blitz") + _tr(side, "volume")) * float(s[side].st)
					tempo += 0.043 * float(_counter_risk[side])
				if not adjustments.is_empty():
					tempo *= adjustments[side].gesture_time(bool(data.get("ctr", false)))
			tempo += clampf((float(night_mass[side]) - 77.0) * 0.0013, -0.044, 0.069)
			if APPROACH.has(action):
				tempo *= APPROACH[action].z
			if _pilot != null and type == "golpe" and not _pilot._striking.variant.is_empty():
				var variant := _pilot._striking.variant
				data["tecnica"] = variant
				tempo *= float(Pilot.Striking.SPECIAL[variant].tempo)
			data["cadence"] = clampi(roundi(100.0 * tempo), 88, 137)
	if type in ["golpe", "gnp"] and bool(data.get("hit", false)) and data.get("z", "head") == "head":
		data["contact_site"] = FightDamage.location(String(data.get("k", data.get("gk", ""))), _heads(side))
	if type == "golpe" and not _anticipated.is_empty():
		data["anticipate"] = _anticipated
		data["commitment"] = snappedf(_commitment, 0.01)
	if type == "golpe" and not _reply_from.is_empty() and bool(data.get("ctr", false)):
		data["intercept"] = _reply_from
	if type == "golpe" and _combo_i >= 0:
		data["ci"] = _combo_i
	if type == "golpe" and _combo_school:
		data["sc"] = true
	if pos == "clinch" and tie_owner >= 0:
		data["tie"] = tie_edge
		data["control"] = tie_owner
		if not data.has("grip"):
			data["grip"] = _grip(tie_owner)
		data["plum"] = data["grip"] == "nuca"
		if data.plum and _pilot != null and _pilot._grapple.ready(self, _pilot._grapple.owner, "nuca"):
			data["plum_side"] = _pilot._grapple.owner
		if _pilot != null and type == "golpe":
			if _pilot._grapple.ready(self, side, "esgrima") or _pilot._grapple.ready(self, side, "testa"):
				data["inside"] = true
	if pos == "chao":
		var held := Holds.current(self)
		if held != "":
			data["hold"] = held
		data["pin"] = pin_edge if _pin_owner == top and _pin_position == gpos else 0.0
	if reel != null and pos in ["clinch", "chao"]:
		data["grip_load"] = [snappedf(_grip_load[0], 0.01), snappedf(_grip_load[1], 0.01)]
	if float(s[0].head) > 0.0 or float(s[1].head) > 0.0:
		data["marks"] = [FightDamage.pack_marks(s[0].marks), FightDamage.pack_marks(s[1].marks)]


## A ficha completa: posição, desgaste e marcas dos dois neste instante.
func _row(type: String, side: int, data: Dictionary) -> Dictionary:
	var b := {"r": round_no, "t": t, "type": type, "side": side, "pos": pos, "g": gpos, "top": top, "cage": cage, "dist": dist,
		"space": space, "lane": lane, "angle": angle_edge, "move": movement, "mover": mover, "stamina": [float(s[0]["st"]), float(s[1]["st"])],
		"effort": [float(s[0]["effort"]), float(s[1]["effort"])],
		"winded": [s[0].winded, s[1].winded], "sting": [s[0].sting, s[1].sting],
		"calf": [s[0]["calf"], s[1]["calf"]],
		"source": [s[0]["source"], s[1]["source"]],
		"sites": [s[0]["sites"].duplicate(), s[1]["sites"].duplicate()],
		"flows": [s[0]["flows"].duplicate(), s[1]["flows"].duplicate()],
		"residual": [s[0]["shock"], s[1]["shock"]],
		"grip_load": _grip_load.duplicate(),
		"load": [s[0]["guard_load"], s[1]["guard_load"]],
		"bleed": [float(s[0]["bleed"]), float(s[1]["bleed"])],
		"body": [float(s[0]["body"]), float(s[1]["body"])], "legs": [float(s[0]["legs"]), float(s[1]["legs"])],
		"cut": [float(s[0]["cut"]), float(s[1]["cut"])], "head": [float(s[0]["head"]), float(s[1]["head"])],
		"rock": [float(s[0]["rock"]), float(s[1]["rock"])], "swell": [float(s[0]["swell"]), float(s[1]["swell"])]}
	b["damage"] = damage_snapshot()
	if hurt != null:
		b["harm"] = hurt.pages(t)
	b.merge(data)
	if side >= 0:
		b["actor"] = f[side].id
		b["opponent_id"] = f[1-side].id
	if not b.has("stances"):
		b["stances"] = [_stance(0), _stance(1)]
	return b


func _log(side: int, kind: String, text: String) -> void:
	if not narrate and kind != "fim":
		return
	var ev := {"r": round_no, "t": t, "side": side, "kind": kind, "text": text,
		"st": [float(s[0]["st"]), float(s[1]["st"])], "hd": [float(s[0]["head"]), float(s[1]["head"])],
		"pos": pos if pos != "chao" else "chao:" + gpos + ":" + str(top)}
	# Números do round até este lance, para o placar ao vivo (cópia: o round continua somando).
	if narrate and not round_stats.is_empty():
		var rs: Array = round_stats.back()
		ev["ls"] = [(rs[0] as Dictionary).duplicate(), (rs[1] as Dictionary).duplicate()]
	_round_events.append(ev)
	events.append(ev)


func _pick(arr: Array) -> String:
	return String(arr[commentary_rng.randi_range(0, arr.size() - 1)])


const STRIKE_NAMES := {
	"jab_corpo_passo": "um jab no corpo com passada",
	"direto_desvio": "um direto após aparar a luva",
	"gancho_gazela": "um gancho gazela",
	"uppercut_circular": "um uppercut em arco",
	"overhand_curto": "um overhand curto",
	"chute_panturrilha_interno": "um chute por dentro na panturrilha",
	"chute_baixo_resposta": "um chute baixo de resposta",
	"chute_frontal_salto": "um chute frontal saltando",
	"chute_alto_chicote": "um chute alto em chicote",
	"chute_medio_saida": "um circular na saída",
	"joelhada_puxada": "uma joelhada com puxada",
	"cotovelada_corpo": "uma cotovelada no corpo",
	"jab_finta": "um jab depois da finta",
	"jab_vertical": "um jab vertical",
	"jab_ombro": "um jab no ombro",
	"direto_esquiva": "um direto após esquiva",
	"direto_troca": "um direto com troca de base",
	"direto_plexo": "um direto no plexo",
	"overhand_passo": "um overhand com passada",
	"gancho_pivo": "um gancho no pivô",
	"gancho_ombro": "um gancho por cima do ombro",
	"uppercut_intercepta": "um uppercut de encontro",
	"uppercut_curto": "um uppercut curto de frente",
	"cruzado_finta": "um cruzado após finta de nível",
	"chute_baixo_passo": "um chute baixo com passada",
	"chute_baixo_externo": "um chute baixo por fora",
	"chute_panturrilha_troca": "um chute de troca na panturrilha",
	"chute_frontal_passo": "um frontal com passada",
	"chute_frontal_troca": "um frontal com troca de base",
	"chute_lateral_tras": "um chute lateral de trás",
	"chute_medio_troca": "um circular de troca na cintura",
	"chute_medio_pivo": "um circular no pivô",
	"chute_alto_passo": "um chute alto com passada",
	"chute_pergunta_frente": "um chute brasileiro de frente",
	"joelhada_entrada": "uma joelhada na entrada",
	"joelhada_tras": "uma joelhada reta de trás",
	"joelhada_coxa_interna": "uma joelhada na parte interna da coxa",
	"cotovelada_cruzada": "uma cotovelada cruzada",
	"cotovelada_subida": "uma cotovelada ascendente de frente",
	"cotovelada_corte": "uma cotovelada em arco de fora",
	"jab_peito": "um jab no peito",
	"jab_angulo": "um jab em ângulo",
	"direto_alto": "um direto por cima da guarda",
	"direto_baixo": "um direto de encontro no corpo",
	"gancho_retorno": "um gancho de encontro",
	"gancho_interno": "um gancho curto nas costelas",
	"uppercut_saida": "um uppercut na saída",
	"uppercut_costela": "um uppercut curto no corpo",
	"cruzado_salto": "um cruzado saltando",
	"chute_baixo_dentro": "um chute de dentro com a perna da frente",
	"chute_panturrilha_frente": "um chute de frente na panturrilha",
	"chute_joelho_falso": "um chute frontal disfarçado de joelhada",
	"chute_costela": "um circular nas costelas na saída",
	"chute_pontape": "um chute de contenção no quadril",
	"chute_alto_troca": "um chute alto com troca de base",
	"joelhada_coxa_frente": "uma joelhada de frente na coxa",
	"joelhada_lateral": "uma joelhada lateral no corpo",
	"cotovelada_interna": "uma cotovelada por dentro",
	"cotovelada_recuo": "uma cotovelada na saída do clinch",
	"soco_cintura": "um soco curto na linha de cintura",
	"jab_recuo": "um jab em recuo",
	"direto_passo": "um direto com passada",
	"gancho_longo": "um gancho longo",
	"cruzado_corpo": "um cruzado no corpo",
	"overhand_frente": "um overhand com a mão da frente",
	"chute_lateral_passo": "um chute lateral com passada",
	"chute_redondo_frente": "um circular de frente",
	"chute_baixo_recuo": "um chute baixo na saída",
	"joelhada_diagonal": "uma joelhada diagonal",
	"cotovelada_volta": "uma cotovelada de volta",
	"jab_encontro": "um jab de encontro", "direto_cruzado": "um direto sobre o jab",
	"gancho_pa": "um gancho em pá", "chute_baixo_troca": "um chute baixo de troca",
	"chute_lateral_alto": "um chute lateral alto", "chute_chicote": "um chute de chicote na cintura",
	"joelhada_longa": "uma joelhada longa", "cotovelada_passo": "uma cotovelada em avanço",
	"jab_plexo": "um jab no plexo",
	"direto_recuo": "um direto recuando",
	"gancho_costela": "um gancho de trás nas costelas",
	"uppercut_corpo": "um uppercut no corpo",
	"cruzado_pivo": "um cruzado no pivô",
	"chute_diagonal": "um chute diagonal no corpo",
	"chute_curto": "um chute curto na coxa",
	"chute_escora": "um chute de escora",
	"joelhada_curta": "uma joelhada curta na linha de cintura",
	"cotovelada_horizontal": "uma cotovelada horizontal de trás",
	"jab_passo": "um jab em avanço",
	"jab_ascendente": "um jab ascendente",
	"direto_corpo": "um direto na cintura",
	"gancho_figado": "um gancho no fígado",
	"uppercut_frente": "um uppercut de frente",
	"cruzado_saida": "um cruzado na saída",
	"soco_curto": "um soco curto",
	"chute_baixo_frente": "um chute baixo com a perna da frente",
	"chute_frontal_tras": "um chute frontal de trás",
	"chute_alto_frente": "um chute alto com a perna da frente",
	"chute_lateral_perna": "um chute lateral na coxa",
	"chute_crescente": "um chute crescente",
	"cotovelada_diagonal": "uma cotovelada diagonal",
	"cotovelada_curta": "uma cotovelada curta",
	"joelhada_curva": "uma joelhada curva",
	"joelhada_frente": "uma joelhada da frente",
	"jab": "o jab", "direto": "um direto", "gancho": "um gancho", "uppercut": "um uppercut",
	"overhand": "um overhand", "chute_baixo": "um chute baixo", "chute_corpo": "um chute no corpo",
	"chute_alto": "um chute alto", "chute_frontal": "um chute frontal", "joelhada": "uma joelhada", "cotovelada": "uma cotovelada",
	"chute_panturrilha": "um chute na panturrilha", "chute_obliquo": "um chute oblíquo no joelho", "chute_giratorio": "um chute giratório",
	"chute_rodado": "um chute rodado", "backfist": "um backfist giratório", "superman": "um superman punch", "joelhada_voadora": "uma joelhada voadora",
	"chute_lateral": "um chute lateral", "chute_machado": "um chute machado", "cotovelada_giratoria": "uma cotovelada giratória",
	"gancho_tras": "um cruzado de direita", "chute_troca": "um chute de troca", "chute_frontal_rosto": "um chute frontal no rosto",
	"chute_pergunta": "um chute brasileiro", "chute_interno": "um chute na parte de dentro da coxa", "chute_meia_lua": "uma meia-lua de compasso",
	"chute_voador": "um chute voador girando", "cotovelada_ascendente": "uma cotovelada subindo", "joelhada_coxa": "uma joelhada na coxa",
	"chute_gancho": "um chute gancho", "cotovelada_descendente": "uma cotovelada de cima para baixo", "palmada": "uma palmada"}


## Nome do golpe ("um chute circular" para o tailandês, "uma meia-lua de compasso" para o capoeirista).
func _strike_name(kind: String, with_article: bool = false, att: int = -1) -> String:
	var custom := _custom_name(att, kind)
	if custom != "":
		var first := custom.split(" ")[0]
		var t3 := ("uma " if first.ends_with("a") else "um ") + custom
		return t3 if with_article else custom
	var t2: String = STRIKE_NAMES.get(kind, "um golpe")
	if with_article:
		return t2
	return t2.split(" ", true, 1)[1]


func _custom_name(att: int, kind: String) -> String:
	if _pilot != null and not _pilot._striking.variant.is_empty():
		return I18n.t(Pilot.Striking.SPECIAL[_pilot._striking.variant].label).to_lower()
	if att < 0 or att > 1 or prof.size() < 2 or (prof[att] as Dictionary).is_empty():
		return ""
	return String((prof[att]["names"] as Dictionary).get(kind, ""))


func _hit_text(att: int, kind: String, zone: String, _dmg: float, counter: bool = false) -> String:
	if not narrate:
		return ""
	var a := f[att].short_name()
	var b := f[1 - att].short_name()
	var t2 := ""
	var custom := _custom_name(att, kind)
	if custom != "" and ((_pilot != null and not _pilot._striking.variant.is_empty()) or commentary_rng.randf() < 0.6):
		var where: String = {"head": "na cabeça de", "body": "no corpo de", "legs": "na perna de"}.get(zone, "em")
		t2 = "%s acerta %s %s %s." % [a, _strike_name(kind, true, att), where, b]
		return ("No contragolpe: " + t2) if counter else t2
	match kind:
		"jab_corpo_passo":
			t2 = "%s muda de nível e o jab entra no corpo de %s." % [a, b]
		"direto_desvio":
			t2 = "%s tira a luva de %s do caminho e encaixa o direto." % [a, b]
		"gancho_gazela":
			t2 = "%s encurta de um salto e pega %s com o gancho da frente!" % [a, b]
		"uppercut_circular":
			t2 = "O uppercut de %s sobe em arco e alcança %s." % [a, b]
		"overhand_curto":
			t2 = "%s acha espaço por cima da guarda de %s com um overhand curto." % [a, b]
		"chute_panturrilha_interno":
			t2 = "%s acerta por dentro a panturrilha de %s." % [a, b]
		"chute_baixo_resposta":
			t2 = "%s responde com um chute baixo em %s." % [a, b]
		"chute_frontal_salto":
			t2 = "%s sai do chão e empurra %s com o chute frontal." % [a, b]
		"chute_alto_chicote":
			t2 = "Que velocidade! O chute da frente de %s passa pela guarda de %s." % [a, b]
		"chute_medio_saida":
			t2 = "Na saída, %s deixa um circular nas costelas de %s." % [a, b]
		"joelhada_puxada":
			t2 = "%s traz %s para perto e acerta a joelhada no corpo." % [a, b]
		"cotovelada_corpo":
			t2 = "De perto, %s encaixa uma cotovelada nas costelas de %s." % [a, b]
		"jab_finta":
			t2 = I18n.t("%s ameaça o jab, quebra o ritmo e alcança %s.") % [a, b]
		"jab_vertical":
			t2 = I18n.t("O jab vertical de %s passa entre as luvas de %s.") % [a, b]
		"jab_ombro":
			t2 = I18n.t("O jab de %s empurra o ombro de %s.") % [a, b]
		"direto_esquiva":
			t2 = I18n.t("%s sai da linha e devolve o direto em %s.") % [a, b]
		"direto_troca":
			t2 = I18n.t("%s troca os pés e o direto surpreende %s.") % [a, b]
		"direto_plexo":
			t2 = I18n.t("%s muda de altura e encaixa o direto no plexo de %s.") % [a, b]
		"overhand_passo":
			t2 = I18n.t("%s encurta com o overhand e alcança %s.") % [a, b]
		"gancho_pivo":
			t2 = I18n.t("%s gira sobre o pé da frente e o gancho pega %s.") % [a, b]
		"gancho_ombro":
			t2 = I18n.t("O gancho de %s contorna o ombro de %s.") % [a, b]
		"uppercut_intercepta":
			t2 = I18n.t("%s recebe a entrada de %s com um uppercut.") % [a, b]
		"uppercut_curto":
			t2 = I18n.t("%s encaixa o uppercut curto na guarda de %s.") % [a, b]
		"cruzado_finta":
			t2 = I18n.t("%s ameaça a queda e sobe com um cruzado em %s.") % [a, b]
		"chute_baixo_passo":
			t2 = I18n.t("%s avança e acerta a coxa de %s com a canela.") % [a, b]
		"chute_baixo_externo":
			t2 = I18n.t("%s muda o ângulo e acerta a parte externa da coxa de %s.") % [a, b]
		"chute_panturrilha_troca":
			t2 = I18n.t("%s troca a base e acerta a panturrilha de %s.") % [a, b]
		"chute_frontal_passo":
			t2 = I18n.t("%s ganha espaço com o frontal na cintura de %s.") % [a, b]
		"chute_frontal_troca":
			t2 = I18n.t("%s inverte a base antes do frontal no corpo de %s.") % [a, b]
		"chute_lateral_tras":
			t2 = I18n.t("%s afasta %s com o calcanhar na linha da cintura.") % [a, b]
		"chute_medio_troca":
			t2 = I18n.t("%s troca a base e o circular entra nas costelas de %s.") % [a, b]
		"chute_medio_pivo":
			t2 = I18n.t("%s gira o quadril e encaixa o circular no corpo de %s.") % [a, b]
		"chute_alto_passo":
			t2 = I18n.t("%s encurta a distância e o chute alto alcança %s.") % [a, b]
		"chute_pergunta_frente":
			t2 = I18n.t("%s ameaça chutar a cintura e acerta %s no alto.") % [a, b]
		"joelhada_entrada":
			t2 = I18n.t("%s entra com a joelhada de frente no corpo de %s.") % [a, b]
		"joelhada_tras":
			t2 = I18n.t("%s puxa no clinch e acerta o corpo de %s com o joelho de trás.") % [a, b]
		"joelhada_coxa_interna":
			t2 = I18n.t("%s encaixa uma joelhada curta na coxa de %s.") % [a, b]
		"cotovelada_cruzada":
			t2 = I18n.t("%s gira e encaixa a cotovelada cruzada em %s.") % [a, b]
		"cotovelada_subida":
			t2 = I18n.t("A cotovelada de %s sobe entre os braços de %s.") % [a, b]
		"cotovelada_corte":
			t2 = I18n.t("%s passa o cotovelo em arco por cima da guarda de %s.") % [a, b]
		"jab_encontro":
			t2 = I18n.t("%s acerta um jab de encontro em %s.") % [a, b]
		"jab_recuo":
			t2 = I18n.t("%s pontua com o jab de saída diante de %s.") % [a, b]
		"direto_passo":
			t2 = I18n.t("%s avança com o direto e alcança %s.") % [a, b]
		"gancho_longo":
			t2 = I18n.t("%s encaixa o gancho longo em %s.") % [a, b]
		"cruzado_corpo":
			t2 = I18n.t("O cruzado de %s entra na linha de cintura de %s.") % [a, b]
		"overhand_frente":
			t2 = I18n.t("%s surpreende %s com o overhand de frente.") % [a, b]
		"chute_lateral_passo":
			t2 = I18n.t("%s ganha distância com um chute lateral no corpo de %s.") % [a, b]
		"chute_redondo_frente":
			t2 = I18n.t("%s acerta o circular com a perna da frente em %s.") % [a, b]
		"chute_baixo_recuo":
			t2 = I18n.t("%s sai da troca com um chute baixo em %s.") % [a, b]
		"joelhada_diagonal":
			t2 = I18n.t("%s conecta a joelhada diagonal no corpo de %s.") % [a, b]
		"cotovelada_volta":
			t2 = I18n.t("Na volta do braço, %s acerta a cotovelada em %s.") % [a, b]
		"direto_cruzado":
			t2 = I18n.t("%s acerta o direto por cima da guarda de %s.") % [a, b]
		"gancho_pa":
			t2 = I18n.t("%s encaixa o gancho em pá na linha de cintura de %s.") % [a, b]
		"chute_baixo_troca":
			t2 = I18n.t("%s troca a base e acerta a coxa de %s.") % [a, b]
		"chute_lateral_alto":
			t2 = I18n.t("%s surpreende %s com um chute lateral alto.") % [a, b]
		"chute_chicote":
			t2 = I18n.t("%s solta um chute rápido na cintura de %s.") % [a, b]
		"joelhada_longa":
			t2 = I18n.t("%s encurta com uma joelhada longa no corpo de %s.") % [a, b]
		"cotovelada_passo":
			t2 = I18n.t("%s avança com uma cotovelada em %s.") % [a, b]
		"jab_plexo":
			t2 = "%s acerta um jab no plexo em %s." % [a, b]
		"direto_recuo":
			t2 = "%s acerta um direto recuando em %s." % [a, b]
		"gancho_costela":
			t2 = "%s acerta um gancho de trás nas costelas em %s." % [a, b]
		"uppercut_corpo":
			t2 = "%s acerta um uppercut no corpo em %s." % [a, b]
		"cruzado_pivo":
			t2 = "%s acerta um cruzado no pivô em %s." % [a, b]
		"chute_diagonal":
			t2 = "%s acerta um chute diagonal no corpo em %s." % [a, b]
		"chute_curto":
			t2 = "%s acerta um chute curto na coxa em %s." % [a, b]
		"chute_escora":
			t2 = "%s acerta um chute de escora em %s." % [a, b]
		"joelhada_curta":
			t2 = "%s acerta uma joelhada curta na linha de cintura em %s." % [a, b]
		"cotovelada_horizontal":
			t2 = "%s acerta uma cotovelada horizontal de trás em %s." % [a, b]
		"jab":
			t2 = _pick(["%s encaixa o jab em %s.", "Jab firme de %s na cara de %s.", "%s pontua com o jab em %s."]) % [a, b]
		"direto":
			if zone == "head":
				t2 = _pick(["Direto de %s entra limpo em %s.", "%s conecta o direto no queixo de %s.", "%s acerta a reta em %s."]) % [a, b]
			else:
				t2 = "%s afunda um direto no estômago de %s." % [a, b]
		"gancho":
			if zone == "head":
				t2 = _pick(["Gancho de %s pega em cheio em %s!", "%s acha o gancho na têmpora de %s.", "%s vira o gancho e acerta %s."]) % [a, b]
			else:
				t2 = "%s solta um gancho no fígado de %s." % [a, b]
		"uppercut":
			t2 = "Uppercut de %s levanta o queixo de %s." % [a, b]
		"overhand":
			t2 = "%s acerta um overhand por cima da guarda de %s." % [a, b]
		"chute_baixo":
			t2 = _pick(["%s castiga a perna da frente de %s com um chute baixo.", "Chute baixo de %s estala na coxa de %s.", "%s acerta o chute na panturrilha de %s."]) % [a, b]
		"chute_corpo":
			t2 = _pick(["Chute no corpo de %s ecoa no ginásio. %s sente.", "%s acerta o chute nas costelas de %s."]) % [a, b]
		"chute_alto":
			t2 = "Chute alto de %s raspa a cabeça de %s!" % [a, b]
		"chute_frontal":
			t2 = "%s afasta %s com um chute frontal na linha da cintura." % [a, b]
		"joelhada":
			t2 = "Joelhada de %s no %s de %s." % [a, "rosto" if zone == "head" else "corpo", b]
		"cotovelada":
			t2 = _pick(["%s acerta uma cotovelada curta em %s.", "Cotovelada de %s rasga a sobrancelha de %s.", "%s gira a cotovelada na saída do clinch e pega %s."]) % [a, b]
		"chute_panturrilha":
			t2 = _pick(["Chute na panturrilha de %s: a perna de %s dobra.", "%s castiga a panturrilha de %s.", "%s acha de novo a panturrilha de %s. Já está mancando."]) % [a, b]
		"chute_obliquo":
			t2 = "%s pisa no joelho da frente de %s com um chute oblíquo." % [a, b]
		"chute_giratorio":
			t2 = ("%s gira e crava o chute no fígado de %s!" if zone == "body" else "%s gira e acerta o chute na cabeça de %s!") % [a, b]
		"chute_rodado":
			t2 = "Chute rodado de %s pega a cabeça de %s!" % [a, b]
		"backfist":
			t2 = "Backfist giratório de %s estala no rosto de %s!" % [a, b]
		"superman":
			t2 = "%s salta num superman punch e acerta %s." % [a, b]
		"joelhada_voadora":
			t2 = "%s voa com a joelhada e acerta o rosto de %s!" % [a, b]
		"chute_lateral":
			t2 = _pick(["%s para a entrada de %s com um chute lateral na cintura.", "Chute lateral de %s empurra %s para trás."]) % [a, b]
		"chute_machado":
			t2 = "%s sobe a perna esticada e desce o calcanhar na cabeça de %s!" % [a, b]
		"cotovelada_giratoria":
			t2 = "%s gira e acerta a cotovelada giratória na têmpora de %s!" % [a, b]
		"gancho_tras":
			if zone == "head":
				t2 = _pick(["Cruzado de direita de %s explode no queixo de %s!", "%s vira o quadril e acerta o cruzado em %s."]) % [a, b]
			else:
				t2 = "%s afunda o cruzado de direita nas costelas de %s." % [a, b]
		"chute_troca":
			t2 = _pick(["%s troca a base e crava o chute no fígado de %s.", "Chute de troca de %s estala nas costelas de %s."]) % [a, b]
		"chute_frontal_rosto":
			t2 = "%s sobe o chute frontal e acerta a sola no rosto de %s!" % [a, b]
		"chute_pergunta":
			t2 = _pick(["%s arma o chute no corpo e vira por cima: chute brasileiro na cabeça de %s!", "Chute brasileiro de %s engana a guarda de %s!"]) % [a, b]
		"chute_interno":
			t2 = _pick(["%s acerta o chute na parte de dentro da coxa de %s.", "Chute por dentro de %s tira a base de %s."]) % [a, b]
		"chute_meia_lua":
			t2 = "%s põe as mãos quase na lona e acerta a meia-lua de compasso em %s!" % [a, b]
		"chute_voador":
			t2 = "%s salta girando e acerta o chute voador na cabeça de %s!" % [a, b]
		"chute_gancho":
			t2 = _pick(["%s passa a perna ao lado da cabeça e puxa o calcanhar na têmpora de %s!", "Chute gancho de %s: o calcanhar volta e pega %s de surpresa!"]) % [a, b]
		"cotovelada_descendente":
			t2 = _pick(["%s sobe o braço e desce a ponta do cotovelo na testa de %s.", "Cotovelada de cima para baixo de %s abre a guarda de %s."]) % [a, b]
		"palmada":
			t2 = _pick(["%s empurra o queixo de %s com a mão aberta.", "Palmada de %s joga %s um passo para trás."]) % [a, b]
		"cotovelada_ascendente":
			t2 = _pick(["%s sobe a cotovelada por dentro da guarda e pega o queixo de %s.", "Cotovelada subindo de %s abre a guarda de %s."]) % [a, b]
		"joelhada_coxa":
			t2 = _pick(["%s castiga a coxa de %s com joelhadas no clinch.", "%s mata a perna de %s com joelhadas na coxa."]) % [a, b]
		_:
			t2 = "%s acerta %s em %s." % [a, _strike_name(kind, true, att), b]
	if counter:
		return "No contragolpe: " + t2
	return t2


func _miss_text(att: int, kind: String) -> String:
	# A defesa observada dita a frase. Não sortear um bloqueio após esquiva.
	match _last_defense:
		"check":
			return _say(["{a} chuta e {b} bloqueia com a canela."], att)
		"cover", "block":
			return _say(["{b} bloqueia o golpe de {a}."], att)
		"parry":
			return _say(["{b} desvia com a mão o golpe de {a}."], att)
		"back", "legback":
			return _say(["{b} recua e o golpe de {a} passa no vazio."], att)
	if kind in SPINNING:
		return _say(["{a} tenta o giratório e {b} sai do caminho."], att)
	return _say(["{b} gira a cintura e {a} erra."], att)


## Uma frase sorteada com {a} = lado `i` e {b} = o outro.
func _say(templates: Array, i: int) -> String:
	var tpl := _pick(templates)
	if not narrate:
		return ""
	return tpl.format({"a": f[i].short_name(), "b": f[1 - i].short_name()})


func _ko_text(att: int, kind: String) -> String:
	var a := f[att].short_name()
	var b := f[1 - att].short_name()
	if commentary_rng.randf() < 0.5:
		return "%s acerta %s e %s apaga! Nocaute!" % [a, _strike_name(kind, true, att), b]
	if kind in SPINNING or kind == "joelhada_voadora":
		return "Que golpe! %s acerta %s e %s cai duro. Nocaute de destaque da noite!" % [a, _strike_name(kind, true, att), b]
	return "Que golpe! %s derruba %s com %s e o árbitro abraça. Nocaute!" % [a, b, _strike_name(kind, true, att)]
