class_name FightStage2D
extends Control
## A luta animada em 2D, de lado, como numa transmissão: dois `Rig2D` no octógono que encenam os
## lances estruturados do motor (`FightEngine.beats`). A tela da luta entrega cada lance quando o
## relógio passa por ele (`add_beat`); aqui eles tocam em fila, um depois do outro, e a fila acelera
## quando acumula (velocidade rápida, "Pular").
##
## Cada quadro: pose de base do momento (em pé na guarda da escola, clinch, posição no chão, fim)
## + o movimento do lance em andamento (golpe com preparação, extensão e volta; queda; ground and
## pound; finalização...) + vida (balanço, cansaço, passos) → as poses andam suavemente até esse alvo.
##
## Por cima disso, a transmissão: uma câmera que enquadra a ação (abre nas quedas, fecha no clinch
## e no chão), a pausa de impacto e os efeitos do golpe (luz, suor e desfoque), a
## apresentação dos dois no round 1 e as legendas. A vista 3D lê as mesmas poses e lances; o que é
## só desta vista (câmera, placas, rastro) fica no desenho.

## O evento chegou à tela, inclusive no avanço rápido. O contador de
## golpes só é atualizado na chegada ao alvo ou no fim da esquiva.
signal event_shown(beat: Dictionary)
## O contato foi desenhado. Um golpe no ar não envia vibração.
signal impact_shown(beat: Dictionary, blocked: bool)

const RingCast := preload("res://scripts/ui/fight2d/ring_cast.gd")
const LineUp := preload("res://scripts/ui/fight2d/cage_lineup.gd")
const TeamKit := preload("res://scripts/ui/fight2d/team_kit.gd")
const MatMotion := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const MatGrade := preload("res://scripts/ui/fight2d/mat_grade_2d.gdshader")
const CombatMotion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Variation := preload("res://scripts/ui/fight2d/strike_variation.gd")
const VideoMotion := preload("res://scripts/ui/fight2d/video_motion.gd")
const Capture3D := preload("res://scripts/ui/fight2d/capture_layer.gd")
const GuardCapture := preload("res://scripts/ui/fight2d/guard_capture.gd")
const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const DuelSpace := preload("res://scripts/ui/fight2d/duel_space.gd")
const RangeResponse := preload("res://scripts/ui/fight2d/range_response.gd")
const Acting := preload("res://scripts/ui/fight2d/fight_acting.gd")
const CageAid := preload("res://scripts/ui/fight2d/cage_aid.gd")
const CrowdMood := preload("res://scripts/ui/fight2d/crowd_mood.gd")
const Victory := preload("res://scripts/ui/fight2d/victory_motion.gd")
const CageJoy := preload("res://scripts/ui/fight2d/cage_joy.gd")
const GloveTouch := preload("res://scripts/ui/fight2d/glove_touch.gd")
const Opening := preload("res://scripts/ui/fight2d/tv_opening.gd")
const Verdict := preload("res://scripts/ui/fight2d/tv_verdict.gd")
const ARENA := 15.0 ## meia largura do octógono, em U
## Meia largura útil da luta em andamento. O 3D usa o tamanho real da jaula do local.
var bounds := ARENA
## Distância de estudo entre as cinturas por distância do motor (longa, média, curta). 1.52.0: os
## dois medem de fora (como numa luta de verdade) e entram para bater; antes ficavam colados.
const GAP := [6.5, 5.5, 4.1]
## Distância entre as cinturas na hora do golpe, por tipo: mãos, chutes no corpo e na cabeça,
## chute baixo e golpes de perto (joelhada e cotovelada).
const HIT_GAP := {"maos": 4.05, "chute": 4.75, "baixo": 4.35, "perto": 3.05}
## Duração base de cada lance, em segundos de tela.
const DUR := {"finta": 0.46, "medico": 1.8, "falta": 0.05, "lesao": 0.05, "limpa": 0.05, "golpe": 0.42, "chute": 0.58, "giro": 0.75, "kd": 1.7, "balanca": 0.9, "clinch": 0.55, "solta": 0.5, "estudo": 0.7,
	"queda": 1.15, "puxa_guarda": 0.9, "segura_chute": 1.0, "pega_pescoco": 0.9, "gnp": 0.34, "passa": 0.75, "levanta": 0.9,
	"disputa": 0.76, "mat_return": 1.0, "raspa": 1.0, "repoe": 0.7, "fin": 1.5, "escapa": 0.7, "fim": 2.2, "round": 1.1, "fim_round": 0.6, "aperta": 0.85}
## Levantar das costas no 3D segue uma gravação, que não cabe no tempo do desenho.
const RISE_S := 1.9
## No 3D a queda leva o tempo de uma queda de verdade: baixar, entrar, carregar e cair.
const FALL_S := 1.75
## No 3D o golpe no chão sobe com o tronco inteiro e desce com o peso dele: um braço de verdade leva este tempo.
const POUND_S := 0.50
## Apresentação do round 1: duração e onde cada um espera (no seu canto), em U.
const INTRO_S := 11.2
## Na encarada, a distância de cada um até o centro (testa quase na testa).
const STARE_X := 1.3
## Encarada de quem brigou na coletiva: mais perto, peito estufado, e ninguém toca as luvas.
const STARE_X_HOT := 1.08
const CORNER_X := 11.0
## Na apresentação, quando os dois saem do canto e quando chegam frente a frente (fração dela). Em passo de gente: do canto
## ao centro são dois metros, e em segundo e meio eles atravessavam correndo com os pés no lugar.
const MEET_FROM := 0.44
const MEET_TO := 0.68
## Quanto o quadril pode avançar sobre os pés plantados num golpe; o resto vira passo (U).
const STEP_FREE := 0.32
## Quanto cada efeito fica na tela, em segundos.
const FX_LIFE := {"hit": 0.18, "blood": 1.35, "sweat": 1.25, "mouth": 1.75, "drip": 1.05}
## Em que ponto do lance o corpo já vai para a posição nova (quedas, raspagens).
const SWITCH := {"queda": 0.5, "puxa_guarda": 0.35, "segura_chute": 0.6, "raspa": 0.5, "levanta": 0.35, "mat_return": 0.55, "passa": 0.3, "pega_pescoco": 0.5}
const THROWS := ["suplex", "uchi_mata", "seoi", "harai", "quadril", "corpo", "levantamento", "pegada_cinto"]
const KICKS := ["chute_baixo_passo", "chute_baixo_externo", "chute_panturrilha_troca", "chute_frontal_passo", "chute_frontal_troca",
	"chute_panturrilha_interno", "chute_baixo_resposta", "chute_frontal_salto", "chute_alto_chicote", "chute_medio_saida", "joelhada_puxada",
	"chute_lateral_tras", "chute_medio_troca", "chute_medio_pivo", "chute_alto_passo", "chute_pergunta_frente",
	"joelhada_entrada", "joelhada_tras", "joelhada_coxa_interna",
	"chute_baixo_dentro", "chute_panturrilha_frente", "chute_joelho_falso", "chute_costela", "chute_pontape", "chute_alto_troca", "joelhada_coxa_frente", "joelhada_lateral",
	"chute_lateral_passo", "chute_redondo_frente", "chute_baixo_recuo", "joelhada_diagonal", "chute_baixo_troca", "chute_lateral_alto", "chute_chicote", "joelhada_longa", "chute_diagonal", "chute_curto", "chute_escora", "joelhada_curta", "chute_baixo_frente", "chute_frontal_tras", "chute_alto_frente", "chute_lateral_perna", "chute_crescente", "joelhada_curva", "joelhada_frente",
	"chute_baixo", "chute_corpo", "chute_alto", "chute_frontal", "chute_panturrilha", "chute_obliquo", "joelhada", "joelhada_voadora",
	"chute_lateral", "chute_machado", "chute_troca", "chute_frontal_rosto", "chute_pergunta", "chute_interno", "joelhada_coxa", "chute_gancho"]
## Fase em que o golpe girado dá as costas ao rival e volta a ficar de frente.
const SPIN_TURN := Vector2(0.12, 0.82)
const SPINS := ["chute_giratorio", "chute_rodado", "cotovelada_giratoria", "chute_meia_lua", "chute_voador"]
## Giros em que a perna sai (o da cotovelada giratória gira com os pés na lona).
const SPIN_KICKS := ["chute_giratorio", "chute_rodado", "chute_meia_lua", "chute_voador"]
## Golpes: pose estendida. Chaves com L/R são o braço/perna da frente/de trás (La_s, Rl_h...).
const STRIKE := {
	"jab_corpo_passo": {"La_s": 73.0, "La_e": 8.0, "tw": -34.0, "torso": 16.0, "head": -9.0, "x": 0.46, "crouch": 0.42, "Ll_h": 36.0, "Ll_k": 49.0, "Ra_e": 144.0},
	"direto_desvio": {"Ra_s": 96.0, "Ra_e": 9.0, "tw": 51.0, "torso": 12.0, "head": -6.0, "x": 0.36, "La_s": 48.0, "La_e": 143.0, "Rl_h": -17.0},
	"gancho_gazela": {"La_s": 105.0, "La_e": 41.0, "tw": -57.0, "torso": 5.0, "x": 0.48, "y": 0.14, "head": -6.0, "Ra_e": 139.0, "Ll_h": 24.0, "Ll_k": 29.0, "Rl_h": -21.0},
	"uppercut_circular": {"La_s": 58.0, "La_e": 84.0, "tw": -51.0, "torso": 5.0, "x": 0.17, "head": -3.0, "Ra_s": 58.0, "Ra_e": 141.0},
	"overhand_curto": {"Ra_s": 101.0, "Ra_e": 51.0, "tw": 49.0, "torso": 15.0, "crouch": 0.23, "head": -11.0, "x": 0.19, "La_e": 132.0},
	"chute_panturrilha_interno": {"Ll_h": 45.0, "Ll_k": 13.0, "tw": -31.0, "torso": -10.0, "x": 0.24, "La_s": 17.0, "La_e": 65.0, "Ra_e": 138.0, "Rl_k": 16.0},
	"chute_baixo_resposta": {"Ll_h": 62.0, "Ll_k": 13.0, "tw": -42.0, "torso": -11.0, "x": 0.31, "La_s": 13.0, "La_e": 47.0, "Ra_e": 132.0, "head": 4.0},
	"chute_frontal_salto": {"Rl_h": 109.0, "Rl_k": 18.0, "tw": 29.0, "torso": -23.0, "x": 0.46, "y": 0.27, "Ll_h": -17.0, "Ll_k": 26.0, "La_s": 76.0, "La_e": 98.0, "Ra_s": 12.0, "Ra_e": 53.0},
	"chute_alto_chicote": {"Ll_h": 133.0, "Ll_k": 13.0, "tw": -49.0, "torso": -34.0, "head": 14.0, "x": 0.33, "Rl_h": -1.0, "Rl_k": 8.0, "Ra_e": 133.0, "La_s": 11.0, "La_e": 54.0},
	"chute_medio_saida": {"Rl_h": 96.0, "Rl_k": 11.0, "tw": 62.0, "torso": -25.0, "head": 10.0, "x": 0.14, "La_e": 138.0, "Ra_s": -9.0, "Ra_e": 37.0},
	"joelhada_puxada": {"Ll_h": 112.0, "Ll_k": 129.0, "tw": -36.0, "torso": -14.0, "head": 5.0, "x": 0.42, "La_s": 68.0, "Ra_s": 75.0, "La_e": 89.0, "Ra_e": 79.0},
	"cotovelada_corpo": {"Ra_s": 54.0, "Ra_e": 137.0, "tw": 51.0, "torso": 17.0, "x": 0.21, "crouch": 0.29, "La_s": 80.0, "La_e": 115.0, "head": -10.0},
	"jab_finta": {"La_s": 102.0, "La_e": 8.0, "tw": -24.0, "torso": 12.0, "x": 0.42, "crouch": 0.05, "Ra_e": 137.0, "head": -6.0, "Ra_s": 60.0},
	"jab_vertical": {"La_s": 105.0, "La_e": 6.0, "tw": -16.0, "torso": 9.0, "x": 0.34, "crouch": 0.02, "Ra_e": 145.0, "head": -7.0, "Ra_s": 58.0},
	"jab_ombro": {"La_s": 89.0, "La_e": 9.0, "tw": -18.0, "torso": 8.0, "x": 0.3, "crouch": 0.1, "Ra_e": 137.0, "head": -5.0},
	"direto_esquiva": {"Ra_s": 104.0, "Ra_e": 9.0, "tw": 57.0, "torso": 15.0, "x": 0.59, "crouch": 0.11, "La_e": 149.0, "head": -6.0, "La_s": 53.0},
	"direto_troca": {"La_s": 104.0, "La_e": 7.0, "tw": -49.0, "torso": 17.0, "x": 0.66, "crouch": 0.08, "Ra_e": 137.0, "head": -9.0, "Ra_s": 55.0},
	"direto_plexo": {"Ra_s": 72.0, "Ra_e": 10.0, "tw": 50.0, "torso": 26.0, "x": 0.5, "crouch": 0.4, "La_e": 146.0, "head": -14.0, "La_s": 55.0},
	"overhand_passo": {"Ra_s": 107.0, "Ra_e": 22.0, "tw": 63.0, "torso": 25.0, "x": 0.64, "crouch": 0.22, "La_e": 141.0, "head": -15.0, "La_s": 54.0},
	"gancho_pivo": {"La_s": 94.0, "La_e": 68.0, "tw": -53.0, "torso": 5.0, "x": 0.18, "crouch": 0.14, "Ra_e": 144.0, "head": -4.0, "Ll_h": 20.0, "Ll_k": 25.0},
	"gancho_ombro": {"Ra_s": 113.0, "Ra_e": 64.0, "tw": 60.0, "torso": 15.0, "x": 0.34, "crouch": 0.09, "La_e": 148.0, "head": -6.0, "La_s": 51.0},
	"uppercut_intercepta": {"Ra_s": 64.0, "Ra_e": 88.0, "tw": 43.0, "torso": -4.0, "x": 0.2, "crouch": 0.05, "La_e": 143.0, "head": 6.0, "La_s": 61.0},
	"uppercut_curto": {"La_s": 60.0, "La_e": 101.0, "tw": -37.0, "torso": 9.0, "x": 0.17, "crouch": 0.09, "Ra_e": 142.0, "head": -4.0, "Ra_s": 67.0},
	"cruzado_finta": {"La_s": 102.0, "La_e": 51.0, "tw": -52.0, "torso": 10.0, "x": 0.41, "crouch": 0.08, "Ra_e": 143.0, "head": -5.0, "Ra_s": 54.0},
	"chute_baixo_passo": {"Rl_h": 58.0, "Rl_k": 15.0, "tw": 51.0, "torso": -12.0, "x": 0.51, "crouch": 0.04, "La_e": 132.0, "Ra_s": 3.0, "Ra_e": 42.0, "head": 7.0, "Ll_h": -7.0, "Ll_k": 13.0, "La_s": 72.0},
	"chute_baixo_externo": {"Rl_h": 55.0, "Rl_k": 12.0, "tw": 68.0, "torso": -9.0, "x": 0.3, "crouch": 0.1, "La_e": 132.0, "Ra_s": -19.0, "Ra_e": 31.0, "head": 8.0, "Ll_h": -4.0, "Ll_k": 15.0, "La_s": 63.0},
	"chute_panturrilha_troca": {"Ll_h": 44.0, "Ll_k": 10.0, "tw": -44.0, "torso": -13.0, "x": 0.33, "crouch": 0.09, "Ra_e": 132.0, "La_s": -5.0, "La_e": 43.0, "head": 6.0, "Rl_h": 1.0, "Rl_k": 12.0},
	"chute_frontal_passo": {"Ll_h": 92.0, "Ll_k": 6.0, "tw": -20.0, "torso": -24.0, "x": 0.65, "crouch": 0.0, "Ra_e": 132.0, "La_s": 47.0, "La_e": 78.0, "head": 13.0, "Rl_h": -9.0, "Rl_k": 7.0, "Ra_s": 57.0},
	"chute_frontal_troca": {"Rl_h": 95.0, "Rl_k": 8.0, "tw": 24.0, "torso": -26.0, "x": 0.54, "crouch": 0.01, "La_e": 132.0, "Ra_s": 36.0, "Ra_e": 70.0, "head": 13.0, "Ll_h": -5.0, "Ll_k": 9.0},
	"chute_lateral_tras": {"Rl_h": 90.0, "Rl_k": 5.0, "tw": 74.0, "torso": -36.0, "x": 0.58, "crouch": 0.01, "La_e": 132.0, "Ra_s": 68.0, "Ra_e": 133.0, "head": 19.0, "Ll_h": -9.0, "Ll_k": 11.0, "La_s": 57.0},
	"chute_medio_troca": {"Ll_h": 99.0, "Ll_k": 10.0, "tw": -56.0, "torso": -24.0, "x": 0.45, "crouch": 0.01, "Ra_e": 132.0, "La_s": -8.0, "La_e": 43.0, "head": 12.0, "Rl_h": -4.0, "Rl_k": 12.0, "Ra_s": 65.0},
	"chute_medio_pivo": {"Rl_h": 101.0, "Rl_k": 9.0, "tw": 71.0, "torso": -21.0, "x": 0.42, "crouch": 0.0, "La_e": 132.0, "Ra_s": -16.0, "Ra_e": 35.0, "head": 10.0, "Ll_h": -3.0, "Ll_k": 9.0, "La_s": 65.0},
	"chute_alto_passo": {"Rl_h": 137.0, "Rl_k": 13.0, "tw": 71.0, "torso": -39.0, "x": 0.54, "crouch": 0.01, "La_e": 132.0, "Ra_s": -15.0, "Ra_e": 32.0, "head": 16.0, "Ll_h": -6.0, "Ll_k": 7.0, "La_s": 64.0, "y": 0.05},
	"chute_pergunta_frente": {"Ll_h": 142.0, "Ll_k": 18.0, "tw": -67.0, "torso": -41.0, "x": 0.45, "crouch": 0.01, "Ra_e": 132.0, "La_s": -11.0, "La_e": 32.0, "head": 18.0, "Rl_h": -5.0, "Rl_k": 12.0, "y": 0.06},
	"joelhada_entrada": {"Ll_h": 115.0, "Ll_k": 123.0, "tw": -28.0, "torso": -16.0, "x": 0.56, "crouch": 0.01, "Ra_e": 62.0, "La_s": 99.0, "La_e": 78.0, "head": 9.0, "Ra_s": 73.0, "Rl_h": -6.0, "Rl_k": 9.0, "y": 0.12},
	"joelhada_tras": {"Rl_h": 109.0, "Rl_k": 130.0, "tw": 34.0, "torso": -19.0, "x": 0.44, "crouch": 0.01, "La_e": 72.0, "Ra_s": 91.0, "Ra_e": 92.0, "head": 9.0, "La_s": 73.0, "Ll_h": -6.0, "Ll_k": 9.0, "y": 0.09},
	"joelhada_coxa_interna": {"Rl_h": 65.0, "Rl_k": 116.0, "tw": 36.0, "torso": 7.0, "x": 0.24, "crouch": 0.13, "La_e": 66.0, "Ra_s": 106.0, "Ra_e": 85.0, "head": -6.0, "La_s": 81.0, "Ll_k": 23.0},
	"cotovelada_cruzada": {"Ra_s": 111.0, "Ra_e": 150.0, "tw": 55.0, "torso": 14.0, "x": 0.34, "crouch": 0.11, "La_e": 139.0, "head": -4.0, "La_s": 64.0},
	"cotovelada_subida": {"La_s": 112.0, "La_e": 157.0, "tw": -32.0, "torso": 11.0, "x": 0.29, "crouch": 0.06, "Ra_e": 136.0, "head": -5.0, "Ra_s": 64.0},
	"cotovelada_corte": {"La_s": 112.0, "La_e": 148.0, "tw": -48.0, "torso": 17.0, "x": 0.37, "crouch": 0.15, "Ra_e": 137.0, "head": -8.0, "Ra_s": 64.0},
	"jab_peito": {"La_s": 84.0, "La_e": 7.0, "tw": -12.0, "torso": 12.0, "crouch": 0.17, "x": 0.39, "Ra_e": 139.0, "head": -4.1},
	"jab_angulo": {"La_s": 103.0, "La_e": 11.0, "tw": -29.0, "torso": 7.0, "crouch": 0.11, "x": 0.42, "Ra_e": 139.0, "head": -2.4},
	"direto_alto": {"Ra_s": 111.0, "Ra_e": 12.0, "tw": 48.0, "torso": 18.0, "crouch": 0.11, "x": 0.55, "La_e": 139.0, "head": -6.1},
	"direto_baixo": {"Ra_s": 67.0, "Ra_e": 13.0, "tw": 52.0, "torso": 22.0, "crouch": 0.41, "x": 0.46, "La_e": 139.0, "head": -7.5},
	"gancho_retorno": {"La_s": 99.0, "La_e": 56.0, "tw": -45.0, "torso": -6.0, "crouch": 0.13, "x": -0.08, "Ra_e": 139.0, "head": 2.0},
	"gancho_interno": {"Ra_s": 58.0, "Ra_e": 71.0, "tw": 40.0, "torso": 19.0, "crouch": 0.29, "x": 0.23, "La_e": 139.0, "head": -6.5},
	"uppercut_saida": {"Ra_s": 65.0, "Ra_e": 75.0, "tw": 43.0, "torso": -7.0, "crouch": 0.08, "x": 0.1, "La_e": 139.0, "head": 2.4},
	"uppercut_costela": {"La_s": 49.0, "La_e": 76.0, "tw": -37.0, "torso": 16.0, "crouch": 0.27, "x": 0.17, "Ra_e": 139.0, "head": -5.4},
	"cruzado_salto": {"La_s": 102.0, "La_e": 33.0, "tw": -53.0, "torso": 16.0, "crouch": 0.02, "x": 0.62, "Ra_e": 139.0, "head": -5.4, "y": 0.17},
	"chute_baixo_dentro": {"Ll_h": 52.0, "Ll_k": 16.0, "tw": -24.0, "torso": -8.0, "crouch": 0.07, "x": 0.23, "Ra_e": 139.0, "head": 2.7, "La_s": 24.0, "La_e": 39.0},
	"chute_panturrilha_frente": {"Ll_h": 43.0, "Ll_k": 8.0, "tw": -39.0, "torso": -10.0, "crouch": 0.04, "x": 0.32, "Ra_e": 139.0, "head": 3.4, "La_s": -24.0, "La_e": 39.0},
	"chute_joelho_falso": {"Rl_h": 92.0, "Rl_k": 10.0, "tw": 24.0, "torso": -26.0, "crouch": 0.04, "x": 0.39, "La_e": 139.0, "head": 8.8, "Ra_s": 24.0, "Ra_e": 39.0},
	"chute_costela": {"Rl_h": 97.0, "Rl_k": 11.0, "tw": 62.0, "torso": -18.0, "crouch": 0.02, "x": 0.18, "La_e": 139.0, "head": 6.1, "Ra_s": -24.0, "Ra_e": 39.0},
	"chute_pontape": {"Ll_h": 81.0, "Ll_k": 6.0, "tw": -18.0, "torso": -20.0, "crouch": 0.02, "x": 0.21, "Ra_e": 139.0, "head": 6.8, "La_s": 24.0, "La_e": 39.0},
	"chute_alto_troca": {"Ll_h": 134.0, "Ll_k": 12.0, "tw": -59.0, "torso": -36.0, "crouch": 0.01, "x": 0.39, "Ra_e": 139.0, "head": 12.2, "La_s": -24.0, "La_e": 39.0},
	"joelhada_coxa_frente": {"Ll_h": 72.0, "Ll_k": 123.0, "tw": -19.0, "torso": 8.0, "crouch": 0.11, "x": 0.19, "Ra_e": 44.0, "head": -2.7, "La_s": 85.0, "La_e": 55.0, "Ra_s": 86.0},
	"joelhada_lateral": {"Rl_h": 107.0, "Rl_k": 122.0, "tw": 56.0, "torso": -10.0, "crouch": 0.03, "x": 0.33, "La_e": 55.0, "head": 3.4, "La_s": 85.0, "Ra_s": 86.0, "Ra_e": 44.0},
	"cotovelada_interna": {"La_s": 107.0, "La_e": 155.0, "tw": -40.0, "torso": 13.0, "crouch": 0.12, "x": 0.28, "Ra_e": 139.0, "head": -4.4},
	"cotovelada_recuo": {"Ra_s": 116.0, "Ra_e": 142.0, "tw": 43.0, "torso": 12.0, "crouch": 0.06, "x": 0.27, "La_e": 139.0, "head": -4.1},
	"soco_cintura": {"La_s": 66.0, "La_e": 43.0, "tw": -26.0, "torso": 17.0, "crouch": 0.21, "x": 0.17, "Ra_e": 139.0, "head": -5.8},
	"jab_recuo": {"La_s": 102.0, "La_e": 6.0, "Ra_e": 142.0, "head": 5.0, "tw": -12.0, "torso": -3.0, "x": 0.09},
	"direto_passo": {"Ra_s": 99.0, "Ra_e": 9.0, "La_e": 147.0, "tw": 54.0, "torso": 16.0, "head": -6.0, "x": 0.74, "Rl_pivot": 36.0},
	"gancho_longo": {"La_s": 91.0, "La_e": 32.0, "Ra_e": 139.0, "torso": 12.0, "tw": -47.0, "x": 0.39, "Ll_pivot": 32.0},
	"cruzado_corpo": {"Ra_s": 59.0, "Ra_e": 59.0, "La_e": 136.0, "torso": 26.0, "head": -8.0, "tw": 52.0, "x": 0.43, "crouch": 0.31, "Rl_pivot": 33.0},
	"overhand_frente": {"La_s": 112.0, "La_e": 25.0, "Ra_e": 135.0, "tw": -42.0, "head": 11.0, "torso": 23.0, "crouch": 0.22, "x": 0.56, "Ll_pivot": 31.0},
	"chute_lateral_passo": {"Ll_h": 94.0, "Ll_k": 5.0, "Rl_h": -4.0, "Rl_k": 13.0, "Rl_pivot": 67.0, "La_s": 52.0, "La_e": 116.0, "Ra_e": 135.0, "tw": -48.0, "torso": -32.0, "head": 12.0, "x": 0.7},
	"chute_redondo_frente": {"Ll_h": 94.0, "Ll_k": 14.0, "Rl_h": -6.0, "Rl_k": 13.0, "Rl_pivot": 52.0, "La_s": -31.0, "La_e": 24.0, "Ra_e": 124.0, "tw": -53.0, "torso": -16.0, "x": 0.36},
	"chute_baixo_recuo": {"Rl_h": 54.0, "Rl_k": 14.0, "Ra_s": -34.0, "Ra_e": 26.0, "La_e": 126.0, "tw": 47.0, "torso": -18.0, "x": 0.1, "Ll_pivot": 40.0},
	"joelhada_diagonal": {"Ll_h": 109.0, "Ll_k": 136.0, "La_s": 43.0, "La_e": 75.0, "Ra_s": 81.0, "Ra_e": 36.0, "tw": -44.0, "torso": -13.0, "x": 0.36, "Rl_pivot": 28.0},
	"cotovelada_volta": {"Ra_s": 107.0, "Ra_e": 151.0, "La_e": 136.0, "head": 7.0, "tw": 50.0, "torso": 20.0, "x": 0.48, "Rl_pivot": 27.0},
	"jab_encontro": {"La_s": 101.0, "La_e": 7.0, "Ra_e": 138.0, "tw": -7.0, "torso": 5.0, "x": 0.23},
	"direto_cruzado": {"Ra_s": 106.0, "Ra_e": 16.0, "La_s": 38.0, "La_e": 143.0, "tw": 57.0, "torso": 19.0, "head": -8.0, "x": 0.66, "Rl_pivot": 44.0},
	"gancho_pa": {"La_s": 58.0, "La_e": 63.0, "Ra_e": 139.0, "tw": -47.0, "torso": 13.0, "crouch": 0.31, "x": 0.44, "Ll_pivot": 25.0},
	"chute_baixo_troca": {"Ll_h": 55.0, "Ll_k": 19.0, "Rl_pivot": 41.0, "La_s": -22.0, "La_e": 28.0, "tw": -50.0, "torso": -12.0, "x": 0.39},
	"chute_lateral_alto": {"Ll_h": 123.0, "Ll_k": 6.0, "La_s": 8.0, "La_e": 62.0, "Ra_e": 130.0, "tw": -45.0, "torso": -42.0, "head": 14.0, "Rl_pivot": 68.0, "x": 0.46},
	"chute_chicote": {"Ll_h": 92.0, "Ll_k": 9.0, "La_s": 26.0, "La_e": 42.0, "tw": -13.0, "torso": -17.0, "x": 0.28},
	"joelhada_longa": {"Rl_h": 110.0, "Rl_k": 130.0, "La_s": 82.0, "La_e": 47.0, "Ra_s": -24.0, "Ra_e": 33.0, "tw": 46.0, "torso": -14.0, "x": 0.72, "Ll_pivot": 26.0},
	"cotovelada_passo": {"La_s": 109.0, "La_e": 148.0, "Ra_s": 52.0, "Ra_e": 138.0, "tw": -39.0, "torso": 18.0, "x": 0.61, "Ll_pivot": 18.0},
	"jab_plexo": {"La_s": 73.0, "La_e": 7.0, "tw": 12.0, "torso": 20.0, "crouch": 0.38, "head": -6.0, "x": 0.61},
	"direto_recuo": {"Ra_s": 99.0, "Ra_e": 8.0, "La_s": 45.0, "La_e": 139.0, "tw": 39.0, "torso": 7.0, "x": 0.21},
	"gancho_costela": {"Ra_s": 56.0, "Ra_e": 48.0, "La_e": 133.0, "tw": 59.0, "torso": 14.0, "crouch": 0.35, "x": 0.38},
	"uppercut_corpo": {"La_s": 35.0, "La_e": 83.0, "tw": -38.0, "torso": 9.0, "crouch": 0.24, "x": 0.38},
	"cruzado_pivo": {"La_s": 82.0, "La_e": 41.0, "tw": -52.0, "torso": 12.0, "x": 0.28, "Ll_pivot": 27.0},
	"chute_diagonal": {"Rl_h": 89.0, "Rl_k": 15.0, "La_s": 49.0, "La_e": 137.0, "Ra_s": -36.0, "Ra_e": 19.0, "tw": 58.0, "torso": -13.0, "x": 0.42},
	"chute_curto": {"Rl_h": 51.0, "Rl_k": 14.0, "tw": 32.0, "torso": -9.0, "Ra_s": -16.0, "Ra_e": 37.0, "x": 0.14},
	"chute_escora": {"Ll_h": 93.0, "Ll_k": 4.0, "tw": -20.0, "torso": -26.0, "La_s": 16.0, "La_e": 32.0, "x": 0.26},
	"joelhada_curta": {"Ll_h": 95.0, "Ll_k": 141.0, "tw": -21.0, "torso": -10.0, "Ra_s": 82.0, "Ra_e": 71.0, "x": 0.25},
	"cotovelada_horizontal": {"Ra_s": 105.0, "Ra_e": 144.0, "tw": 63.0, "torso": 13.0, "La_s": 41.0, "La_e": 135.0, "x": 0.31},
	"jab_passo": {"La_s": 97.0, "La_e": 4.0, "tw": 19.0, "torso": 16.0, "x": 0.78, "Rl_h": -31.0, "Rl_k": 13.0},
	"jab_ascendente": {"La_s": 77.0, "La_e": 32.0, "tw": 15.0, "x": 0.44, "torso": 11.0, "head": 8.0},
	"direto_corpo": {"Ra_s": 78.0, "Ra_e": 6.0, "tw": 47.0, "crouch": 0.5, "torso": 25.0, "head": -9.0, "x": 0.62},
	"gancho_figado": {"La_s": 40.0, "La_e": 66.0, "tw": -42.0, "crouch": 0.34, "torso": 14.0, "x": 0.29},
	"uppercut_frente": {"La_s": 62.0, "La_e": 89.0, "tw": -28.0, "x": 0.34, "torso": 5.0, "head": 11.0},
	"cruzado_saida": {"La_s": 101.0, "La_e": 49.0, "tw": -34.0, "torso": -5.0, "head": 12.0, "x": -0.08},
	"soco_curto": {"Ra_s": 83.0, "Ra_e": 55.0, "tw": 30.0, "torso": 13.0, "La_s": 86.0, "La_e": 138.0, "x": 0.16},
	"chute_baixo_frente": {"Ll_h": 56.0, "Ll_k": 9.0, "tw": -38.0, "torso": -11.0, "La_s": 2.0, "La_e": 48.0, "x": 0.18},
	"chute_frontal_tras": {"Rl_h": 94.0, "Rl_k": 7.0, "tw": 33.0, "torso": -27.0, "Ra_s": -9.0, "Ra_e": 47.0, "x": 0.35},
	"chute_alto_frente": {"Ll_h": 139.0, "Ll_k": 7.0, "tw": -47.0, "torso": -41.0, "La_s": -17.0, "La_e": 39.0, "x": 0.14},
	"chute_lateral_perna": {"Ll_h": 63.0, "Ll_k": 4.0, "tw": -60.0, "torso": -19.0, "La_s": 27.0, "La_e": 73.0, "x": 0.29},
	"chute_crescente": {"Rl_h": 135.0, "Rl_k": 15.0, "tw": 52.0, "torso": -32.0, "Ra_s": -14.0, "Ra_e": 55.0, "x": 0.24},
	"cotovelada_diagonal": {"Ra_s": 97.0, "Ra_e": 141.0, "torso": 20.0, "tw": 54.0, "x": 0.4, "crouch": 0.18},
	"cotovelada_curta": {"La_s": 112.0, "La_e": 147.0, "tw": -34.0, "torso": 13.0, "x": 0.26},
	"joelhada_curva": {"Rl_h": 102.0, "Rl_k": 134.0, "tw": 44.0, "torso": -17.0, "La_s": 98.0, "La_e": 68.0, "x": 0.29},
	"joelhada_frente": {"Ll_h": 105.0, "Ll_k": 123.0, "tw": -21.0, "torso": -12.0, "Ra_s": 101.0, "Ra_e": 73.0, "x": 0.25},
	"jab": {"tw": 12.0, "La_s": 97.0, "La_e": 2.0, "torso": 10.0, "head": 6.0, "x": 0.75},
	"direto": {"tw": 48.0, "Ra_s": 94.0, "Ra_e": 4.0, "La_s": 70.0, "La_e": 130.0, "torso": 20.0, "x": 0.75, "Rl_h": -32.0, "Rl_k": 10.0},
	"gancho": {"tw": -38.0, "La_s": 92.0, "La_e": 75.0, "torso": 6.0, "head": 4.0, "x": 0.35, "crouch": 0.3},
	"uppercut": {"tw": 28.0, "Ra_s": 55.0, "Ra_e": 95.0, "torso": 10.0, "x": 0.5, "crouch": 0.35},
	"overhand": {"tw": 55.0, "Ra_s": 150.0, "Ra_e": -55.0, "torso": 32.0, "x": 0.9, "crouch": 0.3},
	"backfist": {"tw": -25.0, "La_s": 102.0, "La_e": 0.0, "torso": -4.0, "x": 0.5},
	"superman": {"tw": 45.0, "Ra_s": 100.0, "Ra_e": 4.0, "La_s": 30.0, "La_e": 40.0, "torso": 24.0, "x": 1.3, "y": 0.7, "Rl_h": -60.0, "Rl_k": 70.0},
	"cotovelada": {"tw": -30.0, "La_s": 100.0, "La_e": 150.0, "torso": 14.0, "x": 0.8},
	"joelhada": {"tw": 20.0, "Rl_h": 100.0, "Rl_k": 125.0, "torso": -6.0, "La_s": 115.0, "La_e": 40.0, "Ra_s": 105.0, "Ra_e": 50.0, "x": 0.5},
	"joelhada_voadora": {"tw": 25.0, "Rl_h": 105.0, "Rl_k": 130.0, "Ll_h": 15.0, "Ll_k": 90.0, "y": 1.1, "torso": -8.0, "x": 1.1, "La_s": 40.0, "La_e": 40.0},
	"chute_baixo": {"tw": 45.0, "Rl_h": 58.0, "Rl_k": 8.0, "torso": -18.0, "Ra_s": -20.0, "Ra_e": 20.0, "x": 0.3},
	"chute_panturrilha": {"tw": 40.0, "Rl_h": 42.0, "Rl_k": 4.0, "torso": -14.0, "Ra_s": -15.0, "Ra_e": 25.0, "x": 0.35},
	"chute_obliquo": {"tw": -10.0, "Ll_h": 55.0, "Ll_k": 0.0, "torso": -16.0, "x": 0.2},
	"chute_corpo": {"tw": 55.0, "Rl_h": 88.0, "Rl_k": 6.0, "torso": -28.0, "Ra_s": -25.0, "Ra_e": 10.0, "x": 0.35},
	"chute_alto": {"tw": 65.0, "Rl_h": 142.0, "Rl_k": 8.0, "torso": -44.0, "Ra_s": -30.0, "Ra_e": 10.0, "x": 0.4},
	"chute_frontal": {"tw": 5.0, "Ll_h": 92.0, "Ll_k": 0.0, "torso": -18.0, "x": 0.25},
	"chute_giratorio": {"tw": 30.0, "Rl_h": -96.0, "Rl_k": 0.0, "torso": 34.0, "head": -20.0, "x": -0.4},
	"chute_rodado": {"tw": 40.0, "Rl_h": -125.0, "Rl_k": 6.0, "torso": 45.0, "head": -25.0, "x": -0.4},
	"chute_lateral": {"tw": -46.0, "Ll_h": 86.0, "Ll_k": 4.0, "torso": -32.0, "x": 0.3},
	"chute_machado": {"tw": 30.0, "Rl_h": 112.0, "Rl_k": 4.0, "torso": -10.0, "x": 0.35},
	"cotovelada_giratoria": {"tw": 20.0, "Ra_s": -96.0, "Ra_e": 150.0, "torso": 14.0, "head": -30.0, "x": -0.35},
	"gancho_tras": {"tw": 58.0, "Ra_s": 92.0, "Ra_e": 80.0, "La_s": 72.0, "La_e": 128.0, "torso": 14.0, "head": 4.0, "x": 0.5, "crouch": 0.26, "Rl_h": -26.0, "Rl_k": 14.0},
	"chute_troca": {"tw": -40.0, "Ll_h": 88.0, "Ll_k": 8.0, "torso": -26.0, "La_s": -18.0, "La_e": 16.0, "x": 0.3},
	"chute_frontal_rosto": {"tw": 6.0, "Ll_h": 130.0, "Ll_k": 2.0, "torso": -34.0, "head": 14.0, "x": 0.25},
	"chute_pergunta": {"tw": 70.0, "Rl_h": 140.0, "Rl_k": 24.0, "torso": -46.0, "head": 12.0, "Ra_s": -30.0, "Ra_e": 10.0, "x": 0.4},
	"chute_interno": {"tw": -16.0, "Ll_h": 44.0, "Ll_k": 16.0, "torso": -10.0, "x": 0.2},
	"cotovelada_ascendente": {"tw": 30.0, "Ra_s": 128.0, "Ra_e": 150.0, "La_s": 70.0, "La_e": 128.0, "torso": 4.0, "head": -4.0, "x": 0.4, "crouch": 0.18},
	"joelhada_coxa": {"tw": 22.0, "Rl_h": 64.0, "Rl_k": 112.0, "torso": 8.0, "La_s": 100.0, "La_e": 50.0, "Ra_s": 95.0, "Ra_e": 55.0, "x": 0.35},
	"chute_meia_lua": {"tw": 40.0, "Rl_h": -132.0, "Rl_k": 6.0, "torso": 84.0, "head": -38.0, "x": -0.32, "crouch": 0.3, "La_s": 18.0, "La_e": 4.0, "Ra_s": 34.0, "Ra_e": 8.0},
	"chute_voador": {"tw": 40.0, "Rl_h": -122.0, "Rl_k": 6.0, "Ll_h": 36.0, "Ll_k": 96.0, "torso": 42.0, "head": -28.0, "x": -0.25, "y": 0.85},
	"chute_gancho": {"tw": -58.0, "Ll_h": 134.0, "Ll_k": 46.0, "torso": -44.0, "head": 16.0, "x": 0.34, "La_s": 40.0, "La_e": 60.0},
	"cotovelada_descendente": {"tw": 34.0, "Ra_s": 118.0, "Ra_e": 128.0, "La_s": 70.0, "La_e": 128.0, "torso": 22.0, "head": 8.0, "x": 0.42, "crouch": 0.16},
	"palmada": {"tw": 40.0, "Ra_s": 88.0, "Ra_e": 6.0, "La_s": 64.0, "La_e": 120.0, "torso": 22.0, "x": 0.8, "crouch": 0.1, "Rl_h": -30.0, "Rl_k": 12.0},
}
## Preparação (meio do caminho) de alguns golpes, para o movimento não ser uma linha reta.
const CHAMBER := {
	"chute_frontal": {"Ll_h": 95.0, "Ll_k": 110.0, "torso": -8.0},
	"chute_corpo": {"Rl_h": 60.0, "Rl_k": 80.0, "torso": -15.0},
	"chute_alto": {"Rl_h": 85.0, "Rl_k": 90.0, "torso": -25.0},
	"overhand": {"Ra_s": 125.0, "Ra_e": 40.0, "torso": 10.0},
	"uppercut": {"Ra_s": 20.0, "Ra_e": 120.0, "crouch": 0.5},
	"gancho": {"La_s": 75.0, "La_e": 100.0, "torso": -4.0},
	"chute_giratorio": {"Rl_h": -30.0, "Rl_k": 90.0, "torso": 20.0},
	"chute_rodado": {"Rl_h": -60.0, "Rl_k": 60.0, "torso": 25.0},
}

## Golpes quadro a quadro, como se ensina na academia. Cada golpe é uma lista de [momento do lance,
## pose]; o que a pose não diz fica como está na base. L/R são braço/perna da frente/de trás.
## Regras que valem para todos: a mão que não bate volta para o queixo, o golpe sai do chão (pé que
## gira, quadril que vira, ombro que acompanha) e volta pelo mesmo caminho, sem cair a guarda.
const MOVES := {
	"jab_corpo_passo": [[0.0, {}],
		[0.14, {"Ll_h": 39.0, "Ll_k": 44.0, "x": 0.10, "torso": 6.0, "crouch": 0.27, "La_s": 43.0, "La_e": 120.0}],
		[0.26, {"Ll_h": 38.0, "Ll_k": 52.0, "x": 0.22, "torso": 13.0, "crouch": 0.43, "La_s": 54.0, "La_e": 77.0, "Ra_e": 139.0}],
		[0.39, STRIKE["jab_corpo_passo"]],
		[0.56, {"x": 0.25, "tw": -22.0, "torso": 12.0, "crouch": 0.36, "La_s": 53.0, "La_e": 86.0, "Ra_e": 143.0}],
		[0.76, {"x": 0.06, "crouch": 0.19, "tw": 13.0, "La_s": 44.0, "La_e": 139.0}], [1.0, {}]],
	"direto_desvio": [[0.0, {}],
		[0.13, {"La_s": 73.0, "La_e": 78.0, "Ra_e": 138.0, "tw": -20.0, "head": -9.0}],
		[0.25, {"La_s": 62.0, "La_e": 84.0, "Ra_s": 35.0, "Ra_e": 116.0, "torso": 7.0, "tw": -8.0, "x": 0.13}],
		[0.35, {"La_e": 122.0, "Ra_s": 68.0, "Ra_e": 63.0, "tw": 24.0, "x": 0.24}],
		[0.44, STRIKE["direto_desvio"]],
		[0.61, {"Ra_s": 74.0, "Ra_e": 65.0, "La_e": 142.0, "tw": 31.0, "x": 0.17}],
		[0.81, {"Ra_s": 36.0, "Ra_e": 127.0, "La_s": 57.0, "tw": -4.0}], [1.0, {}]],
	# O impulso da gazela vem do agachamento. O pé da frente recebe a carga antes do traseiro.
	"gancho_gazela": [[0.0, {}],
		[0.15, {"crouch": 0.36, "tw": 23.0, "Ll_h": 39.0, "Ll_k": 51.0, "Rl_k": 41.0, "x": -0.12, "La_e": 115.0}],
		[0.27, {"crouch": 0.42, "tw": 29.0, "torso": 17.0, "head": -10.0, "La_s": 35.0, "La_e": 91.0, "Ra_e": 143.0}],
		[0.41, {"x": 0.31, "y": 0.23, "Ll_h": 40.0, "Ll_k": 48.0, "Rl_h": -18.0, "Rl_k": 24.0, "La_s": 72.0, "La_e": 76.0, "tw": -9.0}],
		[0.54, STRIKE["gancho_gazela"]],
		[0.64, {"x": 0.4, "tw": -63.0, "Ll_h": 37.0, "Ll_k": 52.0, "crouch": 0.27, "La_s": 89.0, "La_e": 71.0, "Ra_e": 135.0}],
		[0.79, {"x": 0.18, "tw": -29.0, "crouch": 0.21, "Rl_k": 33.0, "La_s": 49.0, "La_e": 119.0}], [1.0, {}]],
	"uppercut_circular": [[0.0, {}],
		[0.12, {"torso": 13.0, "tw": 13.0, "La_s": 23.0, "La_e": 108.0, "crouch": 0.25, "Ra_e": 136.0}],
		[0.25, {"torso": 15.0, "tw": 28.0, "La_s": 8.0, "La_e": 71.0, "crouch": 0.31, "Ra_e": 144.0}],
		[0.34, {"tw": -14.0, "La_s": 31.0, "La_e": 63.0, "x": 0.11, "crouch": 0.15}],
		[0.42, STRIKE["uppercut_circular"]],
		[0.56, {"tw": -57.0, "La_s": 81.0, "La_e": 103.0, "Ra_e": 141.0, "torso": -5.0}],
		[0.76, {"tw": -20.0, "La_s": 59.0, "La_e": 133.0, "x": -0.14}], [1.0, {}]],
	"overhand_curto": [[0.0, {}],
		[0.13, {"tw": -16.0, "Ra_s": 58.0, "Ra_e": 114.0, "La_e": 125.0, "crouch": 0.13}],
		[0.25, {"tw": 12.0, "Ra_s": 98.0, "Ra_e": 87.0, "La_e": 129.0, "torso": 7.0, "x": 0.09}],
		[0.37, STRIKE["overhand_curto"]],
		[0.51, {"tw": 52.0, "Ra_s": 73.0, "Ra_e": 72.0, "head": -7.0, "torso": 16.0, "crouch": 0.25}],
		[0.72, {"tw": 17.0, "Ra_s": 38.0, "Ra_e": 125.0, "crouch": 0.12}], [1.0, {}]],
	"chute_panturrilha_interno": [[0.0, {}],
		[0.14, {"Ll_h": 34.0, "Ll_k": 49.0, "Rl_k": 21.0, "x": -0.13, "tw": 13.0}],
		[0.28, {"Ll_h": 48.0, "Ll_k": 58.0, "La_s": 32.0, "La_e": 98.0, "Ra_e": 137.0, "tw": -8.0}],
		[0.41, STRIKE["chute_panturrilha_interno"]],
		[0.54, {"Ll_h": 47.0, "Ll_k": 24.0, "tw": -48.0, "x": 0.2, "torso": -9.0, "La_e": 78.0}],
		[0.71, {"Ll_h": 42.0, "Ll_k": 57.0, "tw": -21.0, "La_e": 116.0}],
		[0.86, {"Ll_h": 26.0, "Ll_k": 32.0, "crouch": 0.11}], [1.0, {}]],
	# A mesma perna sobe para a checagem, abre e responde sem pisar no meio.
	"chute_baixo_resposta": [[0.0, {}],
		[0.13, {"Ll_h": 62.0, "Ll_k": 77.0, "La_e": 133.0, "Ra_e": 139.0, "x": -0.14}],
		[0.23, {"Ll_h": 85.0, "Ll_k": 92.0, "tw": 11.0, "torso": -6.0, "La_e": 116.0}],
		[0.33, {"Ll_h": 77.0, "Ll_k": 53.0, "tw": -14.0, "La_s": 29.0, "La_e": 76.0, "Ra_e": 132.0}],
		[0.43, STRIKE["chute_baixo_resposta"]],
		[0.58, {"Ll_h": 59.0, "Ll_k": 35.0, "tw": -51.0, "La_s": 14.0, "La_e": 69.0}],
		[0.74, {"Ll_h": 46.0, "Ll_k": 56.0, "tw": -19.0, "La_s": 51.0, "La_e": 107.0}], [1.0, {}]],
	"chute_frontal_salto": [[0.0, {}],
		[0.13, {"crouch": 0.24, "Ll_h": 47.0, "Ll_k": 56.0, "Rl_k": 33.0, "tw": -14.0}],
		[0.25, {"Ll_h": 96.0, "Ll_k": 109.0, "Rl_h": -21.0, "Rl_k": 14.0, "La_s": 41.0, "La_e": 98.0, "y": 0.06}],
		[0.36, {"Ll_h": 73.0, "Ll_k": 89.0, "Rl_h": 46.0, "Rl_k": 86.0, "tw": -11.0, "x": 0.19, "y": 0.3}],
		[0.47, {"Ll_h": 17.0, "Ll_k": 45.0, "Rl_h": 108.0, "Rl_k": 99.0, "tw": 13.0, "torso": -14.0, "x": 0.31, "y": 0.39}],
		[0.56, STRIKE["chute_frontal_salto"]],
		[0.69, {"Ll_h": 6.0, "Ll_k": 27.0, "Rl_h": 96.0, "Rl_k": 84.0, "torso": -14.0, "x": 0.23, "crouch": 0.18}],
		[0.84, {"Rl_h": 24.0, "Rl_k": 61.0, "tw": 11.0, "crouch": 0.16}], [1.0, {}]],
	"chute_alto_chicote": [[0.0, {}],
		[0.15, {"Ll_h": 54.0, "Ll_k": 76.0, "tw": 8.0, "x": -0.08}],
		[0.29, {"Ll_h": 107.0, "Ll_k": 124.0, "torso": -12.0, "tw": -8.0, "Ra_e": 141.0}],
		[0.39, {"Ll_h": 132.0, "Ll_k": 98.0, "tw": -30.0, "torso": -22.0, "head": 8.0, "x": 0.17, "La_e": 71.0}],
		[0.48, STRIKE["chute_alto_chicote"]],
		[0.59, {"Ll_h": 128.0, "Ll_k": 71.0, "tw": -43.0, "torso": -28.0, "head": 12.0, "x": 0.21, "La_s": 9.0, "La_e": 65.0}],
		[0.72, {"Ll_h": 91.0, "Ll_k": 105.0, "tw": -16.0, "torso": -11.0, "La_e": 98.0}],
		[0.86, {"Ll_h": 38.0, "Ll_k": 46.0, "crouch": 0.12}], [1.0, {}]],
	"chute_medio_saida": [[0.0, {}],
		[0.12, {"Rl_h": -17.0, "Rl_k": 24.0, "La_s": 77.0, "La_e": 61.0, "tw": -28.0, "x": -0.07}],
		[0.24, {"Rl_h": 23.0, "Rl_k": 68.0, "La_s": 71.0, "La_e": 97.0, "torso": -3.0, "x": -0.1}],
		[0.36, {"Rl_h": 74.0, "Rl_k": 67.0, "tw": 39.0, "torso": -16.0, "Ra_s": 16.0, "Ra_e": 65.0}],
		[0.46, STRIKE["chute_medio_saida"]],
		[0.6, {"Rl_h": 82.0, "Rl_k": 48.0, "tw": 51.0, "torso": -18.0, "x": -0.08, "Ra_s": 12.0, "Ra_e": 46.0}],
		[0.78, {"Rl_h": 15.0, "Rl_k": 47.0, "tw": 8.0, "crouch": 0.12, "x": -0.27, "Ra_e": 126.0}], [1.0, {}]],
	"joelhada_puxada": [[0.0, {}],
		[0.13, {"La_s": 98.0, "Ra_s": 101.0, "La_e": 61.0, "Ra_e": 74.0, "crouch": 0.13, "torso": 8.0}],
		[0.25, {"La_s": 111.0, "Ra_s": 108.0, "La_e": 36.0, "Ra_e": 42.0, "x": 0.27, "Ll_h": 37.0, "Ll_k": 57.0}],
		[0.38, {"La_s": 93.0, "Ra_s": 98.0, "La_e": 67.0, "Ra_e": 62.0, "Ll_h": 83.0, "Ll_k": 105.0, "tw": -21.0}],
		[0.49, STRIKE["joelhada_puxada"]],
		[0.62, {"Ll_h": 91.0, "Ll_k": 109.0, "tw": -23.0, "La_s": 79.0, "Ra_s": 88.0, "La_e": 71.0, "Ra_e": 76.0}],
		[0.78, {"Ll_h": 42.0, "Ll_k": 65.0, "La_s": 85.0, "Ra_s": 77.0, "crouch": 0.1}], [1.0, {}]],
	"cotovelada_corpo": [[0.0, {}],
		[0.15, {"tw": -16.0, "Ra_s": 21.0, "Ra_e": 128.0, "La_s": 84.0, "La_e": 95.0, "crouch": 0.19}],
		[0.26, {"tw": 11.0, "Ra_s": 36.0, "Ra_e": 139.0, "torso": 13.0, "crouch": 0.28}],
		[0.39, STRIKE["cotovelada_corpo"]],
		[0.53, {"tw": 56.0, "Ra_s": 42.0, "Ra_e": 142.0, "torso": 14.0, "crouch": 0.25, "x": 0.1}],
		[0.73, {"tw": 14.0, "Ra_s": 32.0, "Ra_e": 132.0, "crouch": 0.16}], [1.0, {}]],
	# Jab depois da finta.
	"jab_finta": [[0.0, {}],
		[0.11, {"La_s": 69.0, "La_e": 76.0, "tw": -12.0, "torso": 10.0, "x": 0.14, "crouch": 0.08, "Ra_e": 137.0, "head": -5.0}],
		[0.23, {"La_s": 44.0, "La_e": 131.0, "tw": 6.0, "torso": 4.0, "x": -0.06, "crouch": 0.17, "Ra_e": 137.0, "head": 2.0}],
		[0.33, {"La_s": 53.0, "La_e": 110.0, "tw": 5.0, "torso": 6.0, "x": 0.01, "crouch": 0.11, "Ra_e": 137.0, "head": -4.0}],
		[0.5, STRIKE["jab_finta"]],
		[0.58, {"La_s": 99.0, "La_e": 16.0, "tw": -23.0, "torso": 11.0, "x": 0.37, "crouch": 0.06, "Ra_e": 137.0, "head": -4.0}],
		[0.69, {"La_s": 70.0, "La_e": 83.0, "tw": -11.0, "torso": 5.0, "x": 0.15, "crouch": 0.08, "Ra_e": 137.0, "head": 2.0}],
		[0.84, {"La_s": 48.0, "La_e": 134.0, "tw": 6.0, "torso": 3.0, "x": -0.09, "crouch": 0.12, "Ra_e": 137.0}], [1.0, {}]],
	# Jab vertical.
	"jab_vertical": [[0.0, {}],
		[0.09, {"La_s": 47.0, "La_e": 128.0, "tw": 2.0, "torso": 4.0, "x": -0.04, "crouch": 0.05, "Ra_e": 137.0, "head": -4.0}],
		[0.18, {"La_s": 61.0, "La_e": 91.0, "tw": -2.0, "torso": 6.0, "x": 0.02, "crouch": 0.07, "Ra_e": 137.0, "head": -5.0}],
		[0.31, STRIKE["jab_vertical"]],
		[0.38, {"La_s": 101.0, "La_e": 21.0, "tw": -12.0, "torso": 8.0, "x": 0.28, "crouch": 0.02, "Ra_e": 137.0, "head": -7.0}],
		[0.55, {"La_s": 58.0, "La_e": 109.0, "tw": 5.0, "torso": 3.0, "x": -0.05, "crouch": 0.09, "Ra_e": 137.0, "head": -4.0}],
		[0.76, {"La_s": 46.0, "La_e": 142.0, "tw": 13.0, "torso": 1.0, "x": -0.12, "crouch": 0.07, "Ra_e": 137.0}], [1.0, {}]],
	# Jab no ombro.
	"jab_ombro": [[0.0, {}],
		[0.11, {"La_s": 66.0, "La_e": 103.0, "tw": -8.0, "torso": 5.0, "x": 0.04, "crouch": 0.06, "Ra_e": 137.0}],
		[0.21, {"La_s": 72.0, "La_e": 78.0, "tw": -12.0, "torso": 6.0, "x": 0.13, "crouch": 0.08, "Ra_e": 137.0, "head": -3.0}],
		[0.35, STRIKE["jab_ombro"]],
		[0.47, {"La_s": 92.0, "La_e": 13.0, "tw": -23.0, "torso": 9.0, "x": 0.34, "crouch": 0.12, "Ra_e": 137.0, "head": -6.0}],
		[0.63, {"La_s": 85.0, "La_e": 41.0, "tw": -18.0, "torso": 5.0, "x": 0.15, "crouch": 0.09, "Ra_e": 137.0, "head": -3.0}],
		[0.8, {"La_s": 62.0, "La_e": 105.0, "tw": -10.0, "torso": 6.0, "x": -0.07, "crouch": 0.05, "Ra_e": 137.0}], [1.0, {}]],
	# Direto após esquiva.
	"direto_esquiva": [[0.0, {}],
		[0.13, {"Ra_s": 41.0, "Ra_e": 145.0, "tw": -20.0, "torso": -7.0, "x": -0.16, "crouch": 0.15, "La_e": 137.0, "head": 10.0, "La_s": 64.0}],
		[0.25, {"Ra_s": 32.0, "Ra_e": 132.0, "tw": -31.0, "torso": 1.0, "x": -0.22, "crouch": 0.33, "La_e": 122.0, "head": 8.0, "La_s": 72.0}],
		[0.35, {"Ra_s": 58.0, "Ra_e": 88.0, "tw": 4.0, "torso": 8.0, "x": 0.01, "crouch": 0.22, "La_e": 137.0, "head": 3.0}],
		[0.47, STRIKE["direto_esquiva"]],
		[0.55, {"Ra_s": 99.0, "Ra_e": 22.0, "tw": 60.0, "torso": 13.0, "x": 0.56, "crouch": 0.1, "La_e": 137.0, "head": -8.0}],
		[0.7, {"Ra_s": 69.0, "Ra_e": 97.0, "tw": 32.0, "torso": 1.0, "x": 0.2, "crouch": 0.13, "La_e": 137.0, "head": 6.0}],
		[0.85, {"Ra_s": 46.0, "Ra_e": 139.0, "tw": -6.0, "torso": 3.0, "x": -0.13, "crouch": 0.19, "La_e": 137.0}], [1.0, {}]],
	# Direto com troca de base.
	"direto_troca": [[0.0, {}],
		[0.13, {"La_s": 36.0, "La_e": 136.0, "tw": 23.0, "torso": 7.0, "x": -0.07, "crouch": 0.19, "Ra_e": 78.0, "Ra_s": 75.0}],
		[0.25, {"La_s": 25.0, "La_e": 145.0, "tw": 39.0, "torso": 8.0, "x": 0.02, "crouch": 0.08, "Ra_e": 83.0, "Ll_h": -17.0, "Ll_k": 18.0, "Rl_h": 16.0, "Rl_k": 23.0, "y": 0.09, "Ra_s": 71.0}],
		[0.37, {"La_s": 53.0, "La_e": 92.0, "tw": 16.0, "torso": 9.0, "x": 0.23, "crouch": 0.14, "Ra_e": 137.0, "head": -5.0, "Rl_h": 20.0, "Rl_k": 29.0}],
		[0.51, STRIKE["direto_troca"]],
		[0.6, {"La_s": 96.0, "La_e": 39.0, "tw": -40.0, "torso": 15.0, "x": 0.53, "crouch": 0.1, "Ra_e": 137.0, "head": -3.0}],
		[0.72, {"La_s": 55.0, "La_e": 120.0, "tw": -19.0, "torso": 9.0, "x": 0.32, "crouch": 0.17, "Ra_e": 137.0, "Ll_h": 14.0, "Rl_h": -18.0, "y": 0.05}],
		[0.87, {"La_s": 42.0, "La_e": 140.0, "tw": 5.0, "torso": 6.0, "x": 0.09, "crouch": 0.11, "Ra_e": 137.0}], [1.0, {}]],
	# Direto no plexo.
	"direto_plexo": [[0.0, {}],
		[0.12, {"Ra_s": 50.0, "Ra_e": 143.0, "tw": -11.0, "torso": 9.0, "x": -0.1, "crouch": 0.21, "La_e": 137.0, "head": 1.0}],
		[0.26, {"Ra_s": 31.0, "Ra_e": 123.0, "tw": -29.0, "torso": 19.0, "x": -0.06, "crouch": 0.46, "La_e": 120.0, "head": -11.0, "La_s": 68.0}],
		[0.42, STRIKE["direto_plexo"]],
		[0.51, {"Ra_s": 78.0, "Ra_e": 19.0, "tw": 54.0, "torso": 23.0, "x": 0.44, "crouch": 0.32, "La_e": 137.0, "head": -9.0}],
		[0.67, {"Ra_s": 42.0, "Ra_e": 104.0, "tw": 22.0, "torso": 17.0, "x": 0.12, "crouch": 0.2, "La_e": 137.0, "head": -7.0}],
		[0.82, {"Ra_s": 46.0, "Ra_e": 131.0, "tw": -9.0, "torso": 6.0, "x": -0.05, "crouch": 0.11, "La_e": 137.0, "head": 2.0}], [1.0, {}]],
	# Overhand com passada.
	"overhand_passo": [[0.0, {}],
		[0.11, {"Ra_s": 31.0, "Ra_e": 122.0, "tw": -17.0, "torso": 6.0, "x": -0.07, "crouch": 0.13, "La_e": 98.0, "La_s": 67.0}],
		[0.23, {"Ra_s": 16.0, "Ra_e": 101.0, "tw": -28.0, "torso": 13.0, "x": 0.04, "crouch": 0.3, "La_e": 78.0, "head": -3.0, "Ll_h": 28.0, "Ll_k": 38.0, "La_s": 80.0}],
		[0.36, {"Ra_s": 83.0, "Ra_e": 87.0, "tw": 9.0, "torso": 19.0, "x": 0.31, "crouch": 0.24, "La_e": 108.0, "head": -6.0, "La_s": 69.0}],
		[0.44, {"Ra_s": 125.0, "Ra_e": 53.0, "tw": 37.0, "torso": 20.0, "x": 0.47, "crouch": 0.17, "La_e": 137.0, "head": -11.0}],
		[0.52, STRIKE["overhand_passo"]],
		[0.62, {"Ra_s": 85.0, "Ra_e": 51.0, "tw": 67.0, "torso": 23.0, "x": 0.51, "crouch": 0.29, "La_e": 137.0, "head": -10.0}],
		[0.75, {"Ra_s": 51.0, "Ra_e": 112.0, "tw": 32.0, "torso": 14.0, "x": 0.32, "crouch": 0.19, "La_e": 137.0, "head": -9.0}],
		[0.88, {"Ra_s": 42.0, "Ra_e": 140.0, "tw": -8.0, "torso": 6.0, "x": -0.01, "crouch": 0.11, "La_e": 137.0}], [1.0, {}]],
	# Gancho no pivô.
	"gancho_pivo": [[0.0, {}],
		[0.14, {"La_s": 47.0, "La_e": 110.0, "tw": 17.0, "torso": 7.0, "x": 0.07, "crouch": 0.22, "Ra_e": 137.0, "head": 1.0}],
		[0.26, {"La_s": 67.0, "La_e": 94.0, "tw": 23.0, "torso": 12.0, "x": 0.17, "crouch": 0.3, "Ra_e": 137.0, "head": -7.0, "Ra_s": 58.0}],
		[0.41, STRIKE["gancho_pivo"]],
		[0.5, {"La_s": 104.0, "La_e": 82.0, "tw": -60.0, "torso": 1.0, "x": 0.1, "crouch": 0.13, "Ra_e": 137.0, "head": 4.0}],
		[0.64, {"La_s": 81.0, "La_e": 117.0, "tw": -41.0, "torso": -10.0, "x": -0.11, "crouch": 0.19, "Ra_e": 137.0, "head": 10.0, "Rl_h": -28.0, "Rl_k": 23.0}],
		[0.82, {"La_s": 48.0, "La_e": 136.0, "tw": -12.0, "torso": 1.0, "x": -0.2, "crouch": 0.13, "Ra_e": 137.0, "head": 4.0}], [1.0, {}]],
	# Gancho por cima do ombro.
	"gancho_ombro": [[0.0, {}],
		[0.12, {"Ra_s": 48.0, "Ra_e": 121.0, "tw": -12.0, "torso": 10.0, "x": 0.01, "crouch": 0.12, "La_e": 137.0, "head": -5.0}],
		[0.24, {"Ra_s": 53.0, "Ra_e": 93.0, "tw": -25.0, "torso": 16.0, "x": 0.06, "crouch": 0.24, "La_e": 137.0, "head": -8.0}],
		[0.34, {"Ra_s": 100.0, "Ra_e": 79.0, "tw": 12.0, "torso": 18.0, "x": 0.17, "crouch": 0.19, "La_e": 137.0, "head": -8.0}],
		[0.43, STRIKE["gancho_ombro"]],
		[0.55, {"Ra_s": 94.0, "Ra_e": 88.0, "tw": 62.0, "torso": 18.0, "x": 0.3, "crouch": 0.23, "La_e": 137.0, "head": -7.0}],
		[0.7, {"Ra_s": 53.0, "Ra_e": 128.0, "tw": 28.0, "torso": 7.0, "x": 0.16, "crouch": 0.29, "La_e": 137.0, "head": 3.0}],
		[0.85, {"Ra_s": 42.0, "Ra_e": 140.0, "tw": -6.0, "torso": 4.0, "x": -0.06, "crouch": 0.09, "La_e": 137.0}], [1.0, {}]],
	# Uppercut de encontro.
	"uppercut_intercepta": [[0.0, {}],
		[0.12, {"Ra_s": 33.0, "Ra_e": 116.0, "tw": -15.0, "torso": -7.0, "x": -0.16, "crouch": 0.23, "La_e": 137.0, "head": 4.0}],
		[0.22, {"Ra_s": 12.0, "Ra_e": 76.0, "tw": -19.0, "torso": 7.0, "x": -0.18, "crouch": 0.41, "La_e": 137.0, "head": -3.0}],
		[0.3, {"Ra_s": 38.0, "Ra_e": 68.0, "tw": 5.0, "torso": 3.0, "x": 0.02, "crouch": 0.22, "La_e": 137.0, "head": 2.0}],
		[0.38, STRIKE["uppercut_intercepta"]],
		[0.49, {"Ra_s": 91.0, "Ra_e": 97.0, "tw": 51.0, "torso": -8.0, "x": 0.17, "crouch": 0.02, "La_e": 137.0, "head": 7.0}],
		[0.63, {"Ra_s": 83.0, "Ra_e": 126.0, "tw": 30.0, "torso": 2.0, "x": 0.02, "crouch": 0.1, "La_e": 137.0, "head": 1.0}],
		[0.81, {"Ra_s": 51.0, "Ra_e": 142.0, "tw": -7.0, "torso": 5.0, "x": -0.09, "crouch": 0.1, "La_e": 137.0}], [1.0, {}]],
	# Uppercut curto de frente.
	"uppercut_curto": [[0.0, {}],
		[0.1, {"La_s": 36.0, "La_e": 126.0, "tw": 12.0, "torso": 11.0, "x": 0.07, "crouch": 0.19, "Ra_e": 137.0, "head": -6.0}],
		[0.19, {"La_s": 17.0, "La_e": 87.0, "tw": 19.0, "torso": 17.0, "x": 0.12, "crouch": 0.32, "Ra_e": 125.0, "head": -11.0, "Ra_s": 72.0}],
		[0.33, STRIKE["uppercut_curto"]],
		[0.43, {"La_s": 88.0, "La_e": 112.0, "tw": -44.0, "torso": 4.0, "x": 0.12, "crouch": 0.05, "Ra_e": 137.0, "head": 2.0}],
		[0.58, {"La_s": 73.0, "La_e": 129.0, "tw": -15.0, "torso": 5.0, "x": 0.03, "crouch": 0.1, "Ra_e": 137.0, "head": -1.0}],
		[0.78, {"La_s": 43.0, "La_e": 136.0, "tw": 9.0, "torso": 3.0, "x": 0.01, "crouch": 0.08, "Ra_e": 137.0}], [1.0, {}]],
	# Cruzado após finta de nível.
	"cruzado_finta": [[0.0, {}],
		[0.14, {"La_s": 51.0, "La_e": 112.0, "tw": 10.0, "torso": 16.0, "x": 0.11, "crouch": 0.26, "Ra_e": 137.0, "head": -5.0}],
		[0.26, {"La_s": 67.0, "La_e": 76.0, "tw": 19.0, "torso": 29.0, "x": 0.28, "crouch": 0.55, "Ra_e": 99.0, "head": -13.0, "Ra_s": 55.0}],
		[0.38, {"La_s": 41.0, "La_e": 96.0, "tw": 34.0, "torso": 19.0, "x": 0.12, "crouch": 0.32, "Ra_e": 137.0, "head": -6.0}],
		[0.45, {"La_s": 69.0, "La_e": 81.0, "tw": 1.0, "torso": 8.0, "x": 0.22, "crouch": 0.17, "Ra_e": 137.0, "head": -2.0}],
		[0.54, STRIKE["cruzado_finta"]],
		[0.63, {"La_s": 92.0, "La_e": 88.0, "tw": -61.0, "torso": 16.0, "x": 0.34, "crouch": 0.16, "Ra_e": 137.0, "head": -6.0}],
		[0.75, {"La_s": 58.0, "La_e": 119.0, "tw": -28.0, "torso": 12.0, "x": 0.15, "crouch": 0.23, "Ra_e": 137.0, "head": -9.0}],
		[0.87, {"La_s": 48.0, "La_e": 136.0, "tw": 4.0, "torso": 6.0, "x": -0.06, "crouch": 0.15, "Ra_e": 137.0}], [1.0, {}]],
	# Chute baixo com passada.
	"chute_baixo_passo": [[0.0, {}],
		[0.12, {"Rl_h": -25.0, "Rl_k": 18.0, "tw": -15.0, "torso": 10.0, "x": 0.05, "crouch": 0.15, "La_e": 132.0, "Ra_s": 40.0, "Ra_e": 122.0, "Ll_h": 29.0, "Ll_k": 41.0}],
		[0.23, {"Rl_h": 6.0, "Rl_k": 48.0, "tw": -7.0, "torso": 3.0, "x": 0.22, "crouch": 0.11, "La_e": 132.0, "Ra_s": 41.0, "Ra_e": 95.0, "La_s": 69.0}],
		[0.34, {"Rl_h": 47.0, "Rl_k": 61.0, "tw": 27.0, "torso": -7.0, "x": 0.39, "crouch": 0.06, "La_e": 132.0, "Ra_s": 22.0, "Ra_e": 70.0, "head": 3.0}],
		[0.45, STRIKE["chute_baixo_passo"]],
		[0.56, {"Rl_h": 57.0, "Rl_k": 21.0, "tw": 56.0, "torso": -13.0, "x": 0.41, "crouch": 0.08, "La_e": 132.0, "Ra_s": -4.0, "Ra_e": 36.0, "head": 6.0}],
		[0.71, {"Rl_h": 35.0, "Rl_k": 64.0, "tw": 27.0, "torso": -8.0, "x": 0.22, "crouch": 0.09, "La_e": 132.0, "Ra_s": 18.0, "Ra_e": 80.0, "head": 2.0}],
		[0.85, {"Rl_h": 3.0, "Rl_k": 36.0, "tw": -6.0, "torso": 4.0, "x": 0.07, "crouch": 0.13, "La_e": 132.0, "Ra_s": 48.0, "Ra_e": 126.0}], [1.0, {}]],
	# Chute baixo por fora.
	"chute_baixo_externo": [[0.0, {}],
		[0.11, {"Rl_h": -21.0, "Rl_k": 23.0, "tw": -6.0, "torso": 5.0, "x": -0.09, "crouch": 0.16, "La_e": 132.0, "Ra_s": 46.0, "Ra_e": 121.0}],
		[0.22, {"Rl_h": 11.0, "Rl_k": 52.0, "tw": 12.0, "torso": 2.0, "x": 0.04, "crouch": 0.13, "La_e": 106.0, "Ra_s": 21.0, "Ra_e": 93.0, "La_s": 71.0}],
		[0.33, {"Rl_h": 49.0, "Rl_k": 50.0, "tw": 44.0, "torso": -4.0, "x": 0.18, "crouch": 0.1, "La_e": 132.0, "Ra_s": 2.0, "Ra_e": 42.0, "head": 3.0}],
		[0.43, STRIKE["chute_baixo_externo"]],
		[0.52, {"Rl_h": 49.0, "Rl_k": 16.0, "tw": 70.0, "torso": -6.0, "x": 0.31, "crouch": 0.13, "La_e": 132.0, "Ra_s": -20.0, "Ra_e": 38.0, "head": 3.0}],
		[0.68, {"Rl_h": 32.0, "Rl_k": 59.0, "tw": 41.0, "torso": 4.0, "x": 0.2, "crouch": 0.18, "La_e": 132.0, "Ra_s": 13.0, "Ra_e": 59.0, "head": -4.0}],
		[0.84, {"Rl_h": -3.0, "Rl_k": 26.0, "tw": 10.0, "torso": 6.0, "x": 0.03, "crouch": 0.1, "La_e": 132.0, "Ra_s": 48.0, "Ra_e": 126.0}], [1.0, {}]],
	# Chute de troca na panturrilha.
	"chute_panturrilha_troca": [[0.0, {}],
		[0.11, {"Ll_h": 27.0, "Ll_k": 38.0, "tw": 8.0, "torso": 9.0, "x": -0.06, "crouch": 0.17, "Ra_e": 132.0, "La_s": 53.0, "La_e": 118.0}],
		[0.22, {"Ll_h": -17.0, "Ll_k": 22.0, "tw": 21.0, "torso": 5.0, "x": -0.13, "crouch": 0.06, "Ra_e": 132.0, "La_s": 61.0, "La_e": 97.0, "y": 0.12, "Rl_h": 15.0, "Rl_k": 19.0}],
		[0.34, {"Ll_h": 21.0, "Ll_k": 54.0, "tw": -5.0, "torso": 1.0, "x": 0.02, "crouch": 0.13, "Ra_e": 132.0, "La_s": 30.0, "La_e": 73.0}],
		[0.48, STRIKE["chute_panturrilha_troca"]],
		[0.57, {"Ll_h": 40.0, "Ll_k": 16.0, "tw": -47.0, "torso": -14.0, "x": 0.29, "crouch": 0.12, "Ra_e": 132.0, "La_s": -8.0, "La_e": 41.0, "head": 5.0}],
		[0.69, {"Ll_h": 33.0, "Ll_k": 48.0, "tw": -29.0, "torso": -3.0, "x": 0.08, "crouch": 0.08, "Ra_e": 132.0, "La_s": 13.0, "La_e": 85.0, "head": 4.0}],
		[0.83, {"Ll_h": 22.0, "Ll_k": 26.0, "tw": -10.0, "torso": 3.0, "x": -0.07, "crouch": 0.11, "Ra_e": 132.0, "La_s": 51.0, "La_e": 112.0}], [1.0, {}]],
	# Frontal com passada.
	"chute_frontal_passo": [[0.0, {}],
		[0.12, {"Ll_h": 23.0, "Ll_k": 40.0, "tw": -8.0, "torso": 6.0, "x": 0.03, "crouch": 0.14, "Ra_e": 132.0, "La_s": 61.0, "La_e": 119.0, "Rl_h": -4.0, "Rl_k": 36.0}],
		[0.23, {"Ll_h": 70.0, "Ll_k": 102.0, "tw": -10.0, "torso": -1.0, "x": 0.13, "crouch": 0.04, "Ra_e": 132.0, "La_s": 72.0, "La_e": 107.0, "head": 1.0}],
		[0.34, {"Ll_h": 108.0, "Ll_k": 116.0, "tw": -13.0, "torso": -11.0, "x": 0.31, "crouch": 0.01, "Ra_e": 132.0, "La_s": 66.0, "La_e": 83.0, "head": 6.0}],
		[0.46, STRIKE["chute_frontal_passo"]],
		[0.55, {"Ll_h": 90.0, "Ll_k": 11.0, "tw": -21.0, "torso": -23.0, "x": 0.63, "crouch": 0.03, "Ra_e": 132.0, "La_s": 43.0, "La_e": 74.0, "head": 11.0}],
		[0.69, {"Ll_h": 101.0, "Ll_k": 113.0, "tw": -16.0, "torso": -9.0, "x": 0.29, "crouch": 0.02, "Ra_e": 132.0, "La_s": 53.0, "La_e": 110.0, "head": 4.0}],
		[0.82, {"Ll_h": 50.0, "Ll_k": 70.0, "tw": -9.0, "torso": 4.0, "x": 0.03, "crouch": 0.11, "Ra_e": 132.0, "La_s": 59.0, "La_e": 125.0}], [1.0, {}]],
	# Frontal com troca de base.
	"chute_frontal_troca": [[0.0, {}],
		[0.12, {"Rl_h": -4.0, "Rl_k": 30.0, "tw": -14.0, "torso": 9.0, "x": -0.07, "crouch": 0.17, "La_e": 132.0, "Ra_s": 58.0, "Ra_e": 118.0}],
		[0.23, {"Rl_h": 28.0, "Rl_k": 39.0, "tw": -18.0, "torso": 4.0, "x": 0.03, "crouch": 0.04, "La_e": 132.0, "Ra_s": 65.0, "Ra_e": 96.0, "Ll_h": -16.0, "Ll_k": 20.0, "y": 0.11}],
		[0.36, {"Rl_h": 113.0, "Rl_k": 124.0, "tw": 9.0, "torso": -8.0, "x": 0.32, "crouch": 0.02, "La_e": 132.0, "Ra_s": 57.0, "Ra_e": 88.0, "head": 4.0}],
		[0.5, STRIKE["chute_frontal_troca"]],
		[0.6, {"Rl_h": 90.0, "Rl_k": 20.0, "tw": 27.0, "torso": -20.0, "x": 0.47, "crouch": 0.01, "La_e": 132.0, "Ra_s": 31.0, "Ra_e": 70.0, "head": 8.0}],
		[0.73, {"Rl_h": 93.0, "Rl_k": 108.0, "tw": 13.0, "torso": -5.0, "x": 0.27, "crouch": 0.04, "La_e": 132.0, "Ra_s": 52.0, "Ra_e": 104.0, "head": 2.0}],
		[0.87, {"Rl_h": 9.0, "Rl_k": 45.0, "tw": -6.0, "torso": 3.0, "x": 0.08, "crouch": 0.15, "La_e": 132.0, "Ra_s": 53.0, "Ra_e": 132.0}], [1.0, {}]],
	# Chute lateral de trás.
	"chute_lateral_tras": [[0.0, {}],
		[0.14, {"Rl_h": -13.0, "Rl_k": 36.0, "tw": -14.0, "torso": 5.0, "x": -0.08, "crouch": 0.15, "La_e": 116.0, "Ra_s": 55.0, "Ra_e": 129.0, "La_s": 66.0}],
		[0.27, {"Rl_h": 65.0, "Rl_k": 118.0, "tw": 32.0, "torso": -8.0, "x": 0.06, "crouch": 0.07, "La_e": 132.0, "Ra_s": 61.0, "Ra_e": 111.0, "head": 6.0}],
		[0.39, {"Rl_h": 109.0, "Rl_k": 129.0, "tw": 61.0, "torso": -17.0, "x": 0.25, "crouch": 0.02, "La_e": 132.0, "Ra_s": 64.0, "Ra_e": 131.0, "head": 11.0}],
		[0.53, STRIKE["chute_lateral_tras"]],
		[0.63, {"Rl_h": 90.0, "Rl_k": 13.0, "tw": 71.0, "torso": -35.0, "x": 0.49, "crouch": 0.02, "La_e": 132.0, "Ra_s": 62.0, "Ra_e": 124.0, "head": 17.0}],
		[0.75, {"Rl_h": 100.0, "Rl_k": 103.0, "tw": 46.0, "torso": -12.0, "x": 0.26, "crouch": 0.06, "La_e": 132.0, "Ra_s": 57.0, "Ra_e": 121.0, "head": 8.0}],
		[0.88, {"Rl_h": 27.0, "Rl_k": 50.0, "tw": 13.0, "torso": 1.0, "x": 0.06, "crouch": 0.14, "La_e": 132.0, "Ra_s": 53.0, "Ra_e": 136.0}], [1.0, {}]],
	# Circular de troca na cintura.
	"chute_medio_troca": [[0.0, {}],
		[0.11, {"Ll_h": 23.0, "Ll_k": 28.0, "tw": -10.0, "torso": 6.0, "x": -0.06, "crouch": 0.12, "Ra_e": 132.0, "La_s": 71.0, "La_e": 100.0}],
		[0.21, {"Ll_h": -23.0, "Ll_k": 18.0, "tw": 14.0, "torso": 4.0, "x": -0.09, "crouch": 0.04, "Ra_e": 132.0, "La_s": 69.0, "La_e": 84.0, "Rl_h": 13.0, "Rl_k": 26.0, "y": 0.13}],
		[0.33, {"Ll_h": 52.0, "Ll_k": 88.0, "tw": -17.0, "torso": -9.0, "x": 0.07, "crouch": 0.03, "Ra_e": 132.0, "La_s": 47.0, "La_e": 71.0, "head": 2.0}],
		[0.42, {"Ll_h": 94.0, "Ll_k": 53.0, "tw": -39.0, "torso": -16.0, "x": 0.22, "crouch": 0.02, "Ra_e": 132.0, "La_s": 19.0, "La_e": 54.0, "head": 7.0}],
		[0.49, STRIKE["chute_medio_troca"]],
		[0.6, {"Ll_h": 91.0, "Ll_k": 19.0, "tw": -61.0, "torso": -22.0, "x": 0.43, "crouch": 0.02, "Ra_e": 132.0, "La_s": -11.0, "La_e": 35.0, "head": 10.0}],
		[0.73, {"Ll_h": 72.0, "Ll_k": 86.0, "tw": -33.0, "torso": -10.0, "x": 0.18, "crouch": 0.05, "Ra_e": 132.0, "La_s": 26.0, "La_e": 104.0, "head": 5.0}],
		[0.86, {"Ll_h": 31.0, "Ll_k": 39.0, "tw": -12.0, "torso": 0.0, "x": 0.01, "crouch": 0.11, "Ra_e": 132.0, "La_s": 59.0, "La_e": 118.0}], [1.0, {}]],
	# Circular no pivô.
	"chute_medio_pivo": [[0.0, {}],
		[0.13, {"Rl_h": -24.0, "Rl_k": 24.0, "tw": -25.0, "torso": 9.0, "x": -0.04, "crouch": 0.14, "La_e": 88.0, "Ra_s": 44.0, "Ra_e": 116.0, "La_s": 75.0}],
		[0.24, {"Rl_h": 17.0, "Rl_k": 62.0, "tw": -7.0, "torso": 5.0, "x": 0.05, "crouch": 0.09, "La_e": 70.0, "Ra_s": 31.0, "Ra_e": 91.0, "La_s": 81.0}],
		[0.35, {"Rl_h": 78.0, "Rl_k": 81.0, "tw": 38.0, "torso": -7.0, "x": 0.25, "crouch": 0.04, "La_e": 132.0, "Ra_s": 10.0, "Ra_e": 52.0, "head": 5.0}],
		[0.47, STRIKE["chute_medio_pivo"]],
		[0.57, {"Rl_h": 96.0, "Rl_k": 16.0, "tw": 74.0, "torso": -24.0, "x": 0.39, "crouch": 0.02, "La_e": 132.0, "Ra_s": -19.0, "Ra_e": 31.0, "head": 11.0}],
		[0.7, {"Rl_h": 72.0, "Rl_k": 68.0, "tw": 51.0, "torso": -9.0, "x": 0.27, "crouch": 0.06, "La_e": 132.0, "Ra_s": 11.0, "Ra_e": 57.0, "head": 4.0}],
		[0.84, {"Rl_h": 13.0, "Rl_k": 42.0, "tw": 21.0, "torso": 3.0, "x": 0.11, "crouch": 0.16, "La_e": 132.0, "Ra_s": 39.0, "Ra_e": 108.0, "head": -2.0}], [1.0, {}]],
	# Chute alto com passada.
	"chute_alto_passo": [[0.0, {}],
		[0.13, {"Rl_h": -24.0, "Rl_k": 19.0, "tw": -13.0, "torso": 8.0, "x": 0.02, "crouch": 0.16, "La_e": 132.0, "Ra_s": 46.0, "Ra_e": 119.0, "Ll_h": 33.0, "Ll_k": 40.0}],
		[0.25, {"Rl_h": 1.0, "Rl_k": 68.0, "tw": -11.0, "torso": -3.0, "x": 0.16, "crouch": 0.11, "La_e": 132.0, "Ra_s": 34.0, "Ra_e": 82.0, "head": 2.0}],
		[0.37, {"Rl_h": 83.0, "Rl_k": 116.0, "tw": 19.0, "torso": -10.0, "x": 0.31, "crouch": 0.05, "La_e": 132.0, "Ra_s": 23.0, "Ra_e": 67.0, "head": 4.0}],
		[0.48, {"Rl_h": 131.0, "Rl_k": 72.0, "tw": 49.0, "torso": -26.0, "x": 0.41, "crouch": 0.02, "La_e": 132.0, "Ra_s": 2.0, "Ra_e": 53.0, "head": 9.0}],
		[0.56, STRIKE["chute_alto_passo"]],
		[0.65, {"Rl_h": 124.0, "Rl_k": 40.0, "tw": 64.0, "torso": -36.0, "x": 0.43, "crouch": 0.02, "La_e": 132.0, "Ra_s": -10.0, "Ra_e": 39.0, "head": 14.0}],
		[0.77, {"Rl_h": 87.0, "Rl_k": 88.0, "tw": 42.0, "torso": -15.0, "x": 0.24, "crouch": 0.04, "La_e": 132.0, "Ra_s": 16.0, "Ra_e": 68.0, "head": 7.0}],
		[0.89, {"Rl_h": 26.0, "Rl_k": 52.0, "tw": 9.0, "torso": 2.0, "x": 0.12, "crouch": 0.14, "La_e": 132.0, "Ra_s": 50.0, "Ra_e": 118.0}], [1.0, {}]],
	# Chute brasileiro de frente.
	"chute_pergunta_frente": [[0.0, {}],
		[0.12, {"Ll_h": 46.0, "Ll_k": 67.0, "tw": -8.0, "torso": 3.0, "x": 0.03, "crouch": 0.08, "Ra_e": 132.0, "La_s": 57.0, "La_e": 122.0}],
		[0.25, {"Ll_h": 85.0, "Ll_k": 101.0, "tw": -12.0, "torso": -6.0, "x": 0.13, "crouch": 0.03, "Ra_e": 132.0, "La_s": 62.0, "La_e": 97.0, "head": 1.0}],
		[0.34, {"Ll_h": 84.0, "Ll_k": 64.0, "tw": -20.0, "torso": -15.0, "x": 0.23, "crouch": 0.01, "Ra_e": 132.0, "La_s": 49.0, "La_e": 71.0, "head": 8.0}],
		[0.46, {"Ll_h": 121.0, "Ll_k": 103.0, "tw": -45.0, "torso": -25.0, "x": 0.3, "crouch": 0.0, "Ra_e": 132.0, "La_s": 19.0, "La_e": 55.0, "head": 10.0}],
		[0.58, STRIKE["chute_pergunta_frente"]],
		[0.67, {"Ll_h": 127.0, "Ll_k": 39.0, "tw": -62.0, "torso": -36.0, "x": 0.39, "crouch": 0.02, "Ra_e": 132.0, "La_s": -7.0, "La_e": 44.0, "head": 15.0}],
		[0.78, {"Ll_h": 101.0, "Ll_k": 98.0, "tw": -31.0, "torso": -14.0, "x": 0.17, "crouch": 0.05, "Ra_e": 132.0, "La_s": 26.0, "La_e": 80.0, "head": 6.0}],
		[0.89, {"Ll_h": 57.0, "Ll_k": 62.0, "tw": -12.0, "torso": -6.0, "x": 0.06, "crouch": 0.09, "Ra_e": 132.0, "La_s": 52.0, "La_e": 113.0}], [1.0, {}]],
	# Joelhada na entrada.
	"joelhada_entrada": [[0.0, {}],
		[0.12, {"Ll_h": 14.0, "Ll_k": 27.0, "tw": 6.0, "torso": 10.0, "x": 0.04, "crouch": 0.17, "Ra_e": 103.0, "La_s": 75.0, "La_e": 87.0, "Ra_s": 61.0}],
		[0.23, {"Ll_h": 39.0, "Ll_k": 76.0, "tw": -3.0, "torso": 5.0, "x": 0.17, "crouch": 0.09, "Ra_e": 29.0, "La_s": 104.0, "La_e": 59.0, "Ra_s": 96.0}],
		[0.33, {"Ll_h": 85.0, "Ll_k": 121.0, "tw": -15.0, "torso": 0.0, "x": 0.36, "crouch": 0.03, "Ra_e": 40.0, "La_s": 111.0, "La_e": 50.0, "Ra_s": 91.0, "y": 0.08}],
		[0.44, STRIKE["joelhada_entrada"]],
		[0.55, {"Ll_h": 111.0, "Ll_k": 125.0, "tw": -34.0, "torso": -13.0, "x": 0.51, "crouch": 0.03, "Ra_e": 64.0, "La_s": 91.0, "La_e": 85.0, "head": 5.0, "Ra_s": 71.0, "y": 0.07}],
		[0.67, {"Ll_h": 76.0, "Ll_k": 111.0, "tw": -23.0, "torso": -4.0, "x": 0.21, "crouch": 0.06, "Ra_e": 38.0, "La_s": 106.0, "La_e": 62.0, "head": 2.0, "Ra_s": 86.0}],
		[0.82, {"Ll_h": 35.0, "Ll_k": 57.0, "tw": -9.0, "torso": 4.0, "x": 0.09, "crouch": 0.13, "Ra_e": 87.0, "La_s": 85.0, "La_e": 89.0, "head": -5.0, "Ra_s": 73.0}], [1.0, {}]],
	# Joelhada reta de trás.
	"joelhada_tras": [[0.0, {}],
		[0.1, {"Rl_h": -24.0, "Rl_k": 20.0, "tw": -11.0, "torso": 13.0, "x": 0.06, "crouch": 0.12, "La_e": 34.0, "Ra_s": 112.0, "Ra_e": 58.0, "La_s": 101.0}],
		[0.22, {"Rl_h": 17.0, "Rl_k": 87.0, "tw": -4.0, "torso": 6.0, "x": 0.12, "crouch": 0.06, "La_e": 26.0, "Ra_s": 122.0, "Ra_e": 44.0, "La_s": 104.0}],
		[0.32, {"Rl_h": 82.0, "Rl_k": 119.0, "tw": 21.0, "torso": -4.0, "x": 0.25, "crouch": 0.04, "La_e": 40.0, "Ra_s": 107.0, "Ra_e": 76.0, "head": 2.0, "La_s": 89.0}],
		[0.41, STRIKE["joelhada_tras"]],
		[0.51, {"Rl_h": 104.0, "Rl_k": 118.0, "tw": 38.0, "torso": -18.0, "x": 0.41, "crouch": 0.03, "La_e": 78.0, "Ra_s": 86.0, "Ra_e": 91.0, "head": 7.0, "La_s": 68.0, "y": 0.08}],
		[0.64, {"Rl_h": 68.0, "Rl_k": 106.0, "tw": 24.0, "torso": -7.0, "x": 0.17, "crouch": 0.06, "La_e": 42.0, "Ra_s": 107.0, "Ra_e": 60.0, "head": 6.0, "La_s": 88.0}],
		[0.83, {"Rl_h": -6.0, "Rl_k": 36.0, "tw": 3.0, "torso": 4.0, "x": 0.04, "crouch": 0.13, "La_e": 65.0, "Ra_s": 87.0, "Ra_e": 74.0, "head": 1.0, "La_s": 91.0}], [1.0, {}]],
	# Joelhada na parte interna da coxa.
	"joelhada_coxa_interna": [[0.0, {}],
		[0.12, {"Rl_h": -8.0, "Rl_k": 36.0, "tw": -19.0, "torso": 13.0, "x": -0.04, "crouch": 0.2, "La_e": 64.0, "Ra_s": 102.0, "Ra_e": 63.0, "La_s": 93.0}],
		[0.24, {"Rl_h": 34.0, "Rl_k": 99.0, "tw": -3.0, "torso": 12.0, "x": 0.05, "crouch": 0.17, "La_e": 72.0, "Ra_s": 111.0, "Ra_e": 73.0, "head": -5.0, "La_s": 80.0}],
		[0.36, STRIKE["joelhada_coxa_interna"]],
		[0.48, {"Rl_h": 61.0, "Rl_k": 109.0, "tw": 39.0, "torso": 7.0, "x": 0.21, "crouch": 0.12, "La_e": 56.0, "Ra_s": 105.0, "Ra_e": 77.0, "head": -5.0, "La_s": 92.0}],
		[0.64, {"Rl_h": 39.0, "Rl_k": 78.0, "tw": 13.0, "torso": 10.0, "x": 0.12, "crouch": 0.17, "La_e": 44.0, "Ra_s": 90.0, "Ra_e": 77.0, "head": -6.0, "La_s": 97.0}],
		[0.81, {"Rl_h": 2.0, "Rl_k": 36.0, "tw": 1.0, "torso": 9.0, "x": -0.07, "crouch": 0.1, "La_e": 78.0, "Ra_s": 69.0, "Ra_e": 113.0, "head": -4.0, "La_s": 82.0}], [1.0, {}]],
	# Cotovelada cruzada.
	"cotovelada_cruzada": [[0.0, {}],
		[0.11, {"Ra_s": 43.0, "Ra_e": 131.0, "tw": -18.0, "torso": 10.0, "x": -0.04, "crouch": 0.12, "La_e": 77.0, "La_s": 85.0}],
		[0.23, {"Ra_s": 70.0, "Ra_e": 151.0, "tw": -33.0, "torso": 5.0, "x": 0.02, "crouch": 0.14, "La_e": 52.0, "head": -4.0, "La_s": 96.0}],
		[0.33, {"Ra_s": 92.0, "Ra_e": 157.0, "tw": 9.0, "torso": 11.0, "x": 0.23, "crouch": 0.09, "La_e": 106.0, "head": -5.0, "La_s": 81.0}],
		[0.42, STRIKE["cotovelada_cruzada"]],
		[0.52, {"Ra_s": 113.0, "Ra_e": 145.0, "tw": 65.0, "torso": 13.0, "x": 0.28, "crouch": 0.15, "La_e": 137.0, "head": -6.0}],
		[0.67, {"Ra_s": 88.0, "Ra_e": 132.0, "tw": 42.0, "torso": 18.0, "x": 0.15, "crouch": 0.22, "La_e": 137.0, "head": -8.0}],
		[0.83, {"Ra_s": 64.0, "Ra_e": 128.0, "tw": 6.0, "torso": 3.0, "x": 0.05, "crouch": 0.13, "La_e": 137.0}], [1.0, {}]],
	# Cotovelada ascendente de frente.
	"cotovelada_subida": [[0.0, {}],
		[0.12, {"La_s": 34.0, "La_e": 135.0, "tw": 12.0, "torso": 12.0, "x": 0.03, "crouch": 0.21, "Ra_e": 99.0, "head": -7.0, "Ra_s": 69.0}],
		[0.23, {"La_s": 42.0, "La_e": 151.0, "tw": 19.0, "torso": 8.0, "x": 0.09, "crouch": 0.35, "Ra_e": 83.0, "head": -4.0, "Ra_s": 81.0}],
		[0.3, {"La_s": 74.0, "La_e": 159.0, "tw": -6.0, "torso": 10.0, "x": 0.14, "crouch": 0.19, "Ra_e": 115.0, "head": -3.0, "Ra_s": 73.0}],
		[0.37, STRIKE["cotovelada_subida"]],
		[0.47, {"La_s": 134.0, "La_e": 145.0, "tw": -42.0, "torso": 5.0, "x": 0.23, "crouch": 0.03, "Ra_e": 137.0, "head": 3.0}],
		[0.62, {"La_s": 104.0, "La_e": 141.0, "tw": -24.0, "torso": -1.0, "x": 0.12, "crouch": 0.11, "Ra_e": 137.0, "head": 4.0}],
		[0.81, {"La_s": 62.0, "La_e": 131.0, "tw": 4.0, "torso": 4.0, "x": -0.05, "crouch": 0.1, "Ra_e": 137.0}], [1.0, {}]],
	# Cotovelada em arco de fora.
	"cotovelada_corte": [[0.0, {}],
		[0.14, {"La_s": 62.0, "La_e": 129.0, "tw": 16.0, "torso": 4.0, "x": -0.06, "crouch": 0.15, "Ra_e": 104.0, "head": -4.0, "Ra_s": 80.0}],
		[0.26, {"La_s": 126.0, "La_e": 146.0, "tw": 19.0, "torso": -3.0, "x": 0.05, "crouch": 0.1, "Ra_e": 63.0, "head": 1.0, "Ra_s": 95.0}],
		[0.37, {"La_s": 142.0, "La_e": 155.0, "tw": -12.0, "torso": 6.0, "x": 0.19, "crouch": 0.03, "Ra_e": 82.0, "head": -3.0, "Ra_s": 83.0}],
		[0.46, STRIKE["cotovelada_corte"]],
		[0.55, {"La_s": 84.0, "La_e": 139.0, "tw": -57.0, "torso": 21.0, "x": 0.34, "crouch": 0.27, "Ra_e": 137.0, "head": -12.0}],
		[0.67, {"La_s": 62.0, "La_e": 152.0, "tw": -36.0, "torso": 17.0, "x": 0.17, "crouch": 0.21, "Ra_e": 137.0, "head": -7.0}],
		[0.83, {"La_s": 55.0, "La_e": 142.0, "tw": -9.0, "torso": 6.0, "x": 0.03, "crouch": 0.09, "Ra_e": 137.0, "head": -4.0}], [1.0, {}]],
	"jab_peito": [[0.0, {}], [0.112, {"tw": -8.45, "crouch": 0.14, "x": -0.085}],
		[0.231, {"La_s": 27.0, "La_e": 144.0, "tw": -13.0, "torso": 9.0, "crouch": 0.18, "x": -0.12, "Ra_e": 139.0}], [0.34, STRIKE["jab_peito"]],
		[0.475, {"La_s": 66.0, "La_e": 61.0, "tw": -18.0, "torso": 6.0, "crouch": 0.11, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -6.66, "head": 5.0, "x": 0.05, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"jab_angulo": [[0.0, {}], [0.122, {"tw": 5.85, "crouch": 0.12, "x": -0.085}],
		[0.252, {"La_s": 39.0, "La_e": 117.0, "tw": 9.0, "torso": -2.0, "crouch": 0.14, "x": -0.12, "Ra_e": 139.0}], [0.37, STRIKE["jab_angulo"]],
		[0.505, {"La_s": 77.0, "La_e": 64.0, "tw": -39.0, "torso": -3.0, "crouch": 0.2, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -14.43, "head": 5.0, "x": 0.05, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"direto_alto": [[0.0, {}], [0.142, {"tw": -13.65, "crouch": 0.15, "x": -0.085}],
		[0.292, {"Ra_s": 54.0, "Ra_e": 142.0, "tw": -21.0, "torso": 4.0, "crouch": 0.21, "x": -0.12, "La_e": 139.0}], [0.43, STRIKE["direto_alto"]],
		[0.565, {"Ra_s": 94.0, "Ra_e": 44.0, "tw": 52.0, "torso": 20.0, "crouch": 0.09, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 19.24, "head": 5.0, "x": 0.05, "Ra_s": 46.0, "Ra_e": 138.0}], [1.0, {}]],
	"direto_baixo": [[0.0, {}], [0.135, {"tw": -10.4, "crouch": 0.21, "x": -0.085}],
		[0.279, {"Ra_s": 39.0, "Ra_e": 114.0, "tw": -16.0, "torso": 16.0, "crouch": 0.32, "x": -0.12, "La_e": 139.0}], [0.41, STRIKE["direto_baixo"]],
		[0.545, {"Ra_s": 49.0, "Ra_e": 46.0, "tw": 31.0, "torso": 10.0, "crouch": 0.31, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 11.47, "head": 5.0, "x": 0.05, "Ra_s": 46.0, "Ra_e": 138.0}], [1.0, {}]],
	"gancho_retorno": [[0.0, {}], [0.125, {"tw": 15.6, "crouch": 0.16, "x": -0.085}],
		[0.258, {"La_s": 18.0, "La_e": 100.0, "tw": 24.0, "torso": -12.0, "crouch": 0.23, "x": -0.12, "Ra_e": 139.0}], [0.38, STRIKE["gancho_retorno"]],
		[0.515, {"La_s": 93.0, "La_e": 87.0, "tw": -46.0, "torso": -11.0, "crouch": 0.24, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -17.02, "head": 5.0, "x": -0.26, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"gancho_interno": [[0.0, {}], [0.112, {"tw": -14.3, "crouch": 0.2, "x": -0.085}],
		[0.231, {"Ra_s": 9.0, "Ra_e": 74.0, "tw": -22.0, "torso": 14.0, "crouch": 0.31, "x": -0.12, "La_e": 139.0}], [0.34, STRIKE["gancho_interno"]],
		[0.475, {"Ra_s": 44.0, "Ra_e": 112.0, "tw": 51.0, "torso": 20.0, "crouch": 0.22, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 18.87, "head": 5.0, "x": 0.05, "Ra_s": 46.0, "Ra_e": 138.0}], [1.0, {}]],
	"uppercut_saida": [[0.0, {}], [0.119, {"tw": -10.4, "crouch": 0.26, "x": -0.085}],
		[0.245, {"Ra_s": 7.0, "Ra_e": 75.0, "tw": -16.0, "torso": 10.0, "crouch": 0.43, "x": -0.12, "La_e": 139.0}], [0.36, STRIKE["uppercut_saida"]],
		[0.495, {"Ra_s": 95.0, "Ra_e": 111.0, "tw": 38.0, "torso": -13.0, "crouch": 0.16, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 14.06, "head": 5.0, "x": -0.26, "Ra_s": 46.0, "Ra_e": 138.0}], [1.0, {}]],
	"uppercut_costela": [[0.0, {}], [0.115, {"tw": 10.4, "crouch": 0.24, "x": -0.085}],
		[0.238, {"La_s": 13.0, "La_e": 87.0, "tw": 16.0, "torso": 11.0, "crouch": 0.39, "x": -0.12, "Ra_e": 139.0}], [0.35, STRIKE["uppercut_costela"]],
		[0.485, {"La_s": 68.0, "La_e": 113.0, "tw": -43.0, "torso": 11.0, "crouch": 0.18, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -15.91, "head": 5.0, "x": 0.05, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"cruzado_salto": [[0.0, {}], [0.149, {"tw": 20.15, "crouch": 0.26, "x": -0.085}],
		[0.306, {"La_s": 43.0, "La_e": 101.0, "tw": 31.0, "torso": -5.0, "crouch": 0.42, "x": -0.12, "Ra_e": 139.0}], [0.45, STRIKE["cruzado_salto"]],
		[0.585, {"La_s": 87.0, "La_e": 74.0, "tw": -62.0, "torso": 25.0, "crouch": 0.17, "x": 0.09, "Ra_e": 139.0, "y": 0.07}], [0.81, {"tw": -22.94, "head": 5.0, "x": 0.05, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"chute_baixo_dentro": [[0.0, {}], [0.122, {"tw": 5.85, "crouch": 0.1, "x": -0.085}],
		[0.252, {"Ll_h": 36.0, "Ll_k": 68.0, "tw": 9.0, "torso": -6.0, "crouch": 0.11, "x": -0.12, "Ra_e": 139.0}], [0.37, STRIKE["chute_baixo_dentro"]],
		[0.505, {"Ll_h": 46.0, "Ll_k": 55.0, "tw": -36.0, "torso": -8.0, "crouch": 0.09, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -13.32, "head": 5.0, "x": 0.05, "Ll_h": 25.0, "Ll_k": 40.0}], [1.0, {}]],
	"chute_panturrilha_frente": [[0.0, {}], [0.129, {"tw": 5.2, "crouch": 0.11, "x": -0.085}],
		[0.265, {"Ll_h": 27.0, "Ll_k": 48.0, "tw": 8.0, "torso": 1.0, "crouch": 0.12, "x": -0.12, "Ra_e": 139.0}], [0.39, STRIKE["chute_panturrilha_frente"]],
		[0.525, {"Ll_h": 38.0, "Ll_k": 38.0, "tw": -51.0, "torso": -12.0, "crouch": 0.06, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -18.87, "head": 5.0, "x": 0.05, "Ll_h": 25.0, "Ll_k": 40.0}], [1.0, {}]],
	"chute_joelho_falso": [[0.0, {}], [0.172, {"tw": 9.1, "crouch": 0.06, "x": -0.085, "Rl_h": 51.0, "Rl_k": 90.0}],
		[0.354, {"Rl_h": 110.0, "Rl_k": 134.0, "tw": 14.0, "torso": -8.0, "crouch": 0.03, "x": -0.12, "La_e": 139.0}], [0.52, STRIKE["chute_joelho_falso"]],
		[0.655, {"Rl_h": 98.0, "Rl_k": 71.0, "tw": 33.0, "torso": -24.0, "crouch": 0.03, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 12.21, "head": 5.0, "x": 0.05, "Rl_h": 25.0, "Rl_k": 40.0}], [1.0, {}]],
	"chute_costela": [[0.0, {}], [0.149, {"tw": 3.25, "crouch": 0.08, "x": -0.085}],
		[0.306, {"Rl_h": 67.0, "Rl_k": 87.0, "tw": 5.0, "torso": -9.0, "crouch": 0.08, "x": -0.12, "La_e": 139.0}], [0.45, STRIKE["chute_costela"]],
		[0.585, {"Rl_h": 72.0, "Rl_k": 35.0, "tw": 68.0, "torso": -26.0, "crouch": 0.1, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 25.16, "head": 5.0, "x": -0.26, "Rl_h": 25.0, "Rl_k": 40.0}], [1.0, {}]],
	"chute_pontape": [[0.0, {}], [0.119, {"tw": -7.15, "crouch": 0.07, "x": -0.085}],
		[0.245, {"Ll_h": 81.0, "Ll_k": 106.0, "tw": -11.0, "torso": -8.0, "crouch": 0.06, "x": -0.12, "Ra_e": 139.0}], [0.36, STRIKE["chute_pontape"]],
		[0.495, {"Ll_h": 80.0, "Ll_k": 76.0, "tw": -24.0, "torso": -19.0, "crouch": 0.04, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -8.88, "head": 5.0, "x": 0.05, "Ll_h": 25.0, "Ll_k": 40.0}], [1.0, {}]],
	"chute_alto_troca": [[0.0, {}], [0.168, {"tw": 20.15, "crouch": 0.07, "x": -0.085, "Rl_h": 33.0, "Rl_k": 48.0, "y": 0.09}],
		[0.347, {"Ll_h": 101.0, "Ll_k": 104.0, "tw": 31.0, "torso": -17.0, "crouch": 0.05, "x": -0.12, "Ra_e": 139.0}], [0.51, STRIKE["chute_alto_troca"]],
		[0.645, {"Ll_h": 106.0, "Ll_k": 42.0, "tw": -69.0, "torso": -31.0, "crouch": 0.05, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -25.53, "head": 5.0, "x": 0.05, "Ll_h": 25.0, "Ll_k": 40.0}], [1.0, {}]],
	"joelhada_coxa_frente": [[0.0, {}], [0.112, {"tw": 2.6, "crouch": 0.1, "x": -0.085}],
		[0.231, {"Ll_h": 40.0, "Ll_k": 108.0, "tw": 4.0, "torso": 10.0, "crouch": 0.11, "x": -0.12, "Ra_e": 139.0}], [0.34, STRIKE["joelhada_coxa_frente"]],
		[0.475, {"Ll_h": 49.0, "Ll_k": 88.0, "tw": -25.0, "torso": 11.0, "crouch": 0.13, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -9.25, "head": 5.0, "x": 0.05, "Ll_h": 25.0, "Ll_k": 40.0}], [1.0, {}]],
	"joelhada_lateral": [[0.0, {}], [0.139, {"tw": -7.8, "crouch": 0.1, "x": -0.085}],
		[0.286, {"Rl_h": 57.0, "Rl_k": 105.0, "tw": -12.0, "torso": 8.0, "crouch": 0.11, "x": -0.12, "La_e": 139.0}], [0.42, STRIKE["joelhada_lateral"]],
		[0.555, {"Rl_h": 79.0, "Rl_k": 112.0, "tw": 61.0, "torso": -14.0, "crouch": 0.05, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 22.57, "head": 5.0, "x": 0.05, "Rl_h": 25.0, "Rl_k": 40.0}], [1.0, {}]],
	"cotovelada_interna": [[0.0, {}], [0.119, {"tw": 11.05, "crouch": 0.15, "x": -0.085}],
		[0.245, {"La_s": 59.0, "La_e": 143.0, "tw": 17.0, "torso": -4.0, "crouch": 0.21, "x": -0.12, "Ra_e": 139.0}], [0.36, STRIKE["cotovelada_interna"]],
		[0.495, {"La_s": 126.0, "La_e": 141.0, "tw": -47.0, "torso": 14.0, "crouch": 0.1, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -17.39, "head": 5.0, "x": 0.05, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"cotovelada_recuo": [[0.0, {}], [0.132, {"tw": -11.7, "crouch": 0.15, "x": -0.085}],
		[0.272, {"Ra_s": 73.0, "Ra_e": 148.0, "tw": -18.0, "torso": 15.0, "crouch": 0.21, "x": -0.12, "La_e": 139.0}], [0.4, STRIKE["cotovelada_recuo"]],
		[0.535, {"Ra_s": 129.0, "Ra_e": 118.0, "tw": 49.0, "torso": -4.0, "crouch": 0.16, "x": 0.09, "La_e": 139.0}], [0.81, {"tw": 18.13, "head": 5.0, "x": -0.26, "Ra_s": 46.0, "Ra_e": 138.0}], [1.0, {}]],
	"soco_cintura": [[0.0, {}], [0.106, {"tw": 5.2, "crouch": 0.18, "x": -0.085}],
		[0.218, {"La_s": 33.0, "La_e": 97.0, "tw": 8.0, "torso": 15.0, "crouch": 0.26, "x": -0.12, "Ra_e": 139.0}], [0.32, STRIKE["soco_cintura"]],
		[0.455, {"La_s": 39.0, "La_e": 82.0, "tw": -31.0, "torso": 21.0, "crouch": 0.18, "x": 0.09, "Ra_e": 139.0}], [0.81, {"tw": -11.47, "head": 5.0, "x": 0.05, "La_s": 46.0, "La_e": 138.0}], [1.0, {}]],
	"jab_recuo": [[0.0, {}],
		[0.15, {"La_s": 58.0, "La_e": 101.0, "torso": -7.0, "x": -0.12}],
		[0.32, STRIKE["jab_recuo"]],
		[0.47, {"La_s": 87.0, "La_e": 41.0, "torso": -10.0, "x": -0.14}],
		[0.7, {"La_s": 53.0, "La_e": 121.0, "torso": -6.0, "x": -0.36, "crouch": 0.16}],
		[1.0, {}]],
	"direto_passo": [[0.0, {}],
		[0.18, {"tw": -22.0, "Ra_e": 124.0, "x": -0.15, "crouch": 0.18}],
		[0.34, {"Ra_s": 84.0, "Ra_e": 67.0, "La_s": 52.0, "La_e": 124.0, "tw": 22.0, "x": 0.39}],
		[0.46, STRIKE["direto_passo"]],
		[0.6, {"Ra_s": 83.0, "Ra_e": 57.0, "tw": 60.0, "torso": 18.0, "x": 0.59}],
		[0.8, {"Ra_s": 44.0, "Ra_e": 121.0, "tw": 16.0, "x": 0.34}],
		[1.0, {}]],
	"gancho_longo": [[0.0, {}],
		[0.19, {"La_s": 46.0, "La_e": 70.0, "Ra_e": 139.0, "tw": 23.0, "crouch": 0.19, "x": -0.04}],
		[0.33, {"La_s": 84.0, "La_e": 39.0, "tw": 2.0, "x": 0.17}],
		[0.42, STRIKE["gancho_longo"]],
		[0.57, {"La_s": 96.0, "La_e": 70.0, "tw": -63.0, "x": 0.32, "head": 9.0}],
		[0.78, {"La_s": 61.0, "La_e": 128.0, "tw": -23.0, "crouch": 0.2}],
		[1.0, {}]],
	"cruzado_corpo": [[0.0, {}],
		[0.19, {"tw": -27.0, "crouch": 0.28, "Ra_s": 24.0, "Ra_e": 89.0}],
		[0.29, {"tw": 9.0, "crouch": 0.38, "torso": 22.0, "Ra_e": 59.0}],
		[0.43, STRIKE["cruzado_corpo"]],
		[0.56, {"Ra_s": 72.0, "Ra_e": 83.0, "tw": 60.0, "crouch": 0.23, "torso": 23.0, "x": 0.31}],
		[0.79, {"Ra_s": 47.0, "Ra_e": 127.0, "tw": 7.0, "x": 0.12}],
		[1.0, {}]],
	"overhand_frente": [[0.0, {}],
		[0.18, {"La_s": 32.0, "La_e": 70.0, "tw": 29.0, "crouch": 0.32, "head": 8.0}],
		[0.32, {"La_s": 118.0, "La_e": 54.0, "tw": 1.0, "torso": 14.0, "x": 0.29}],
		[0.45, STRIKE["overhand_frente"]],
		[0.59, {"La_s": 75.0, "La_e": 33.0, "tw": -56.0, "torso": 28.0, "x": 0.45}],
		[0.79, {"La_s": 44.0, "La_e": 106.0, "crouch": 0.28, "tw": -21.0, "x": 0.19}],
		[1.0, {}]],
	"chute_lateral_passo": [[0.0, {}],
		[0.16, {"Rl_h": 11.0, "x": 0.28, "crouch": 0.16, "tw": -18.0}],
		[0.33, {"Ll_h": 97.0, "Ll_k": 112.0, "Rl_h": 4.0, "Rl_k": 23.0, "Rl_pivot": 47.0, "La_s": 44.0, "x": 0.46, "torso": -19.0}],
		[0.49, STRIKE["chute_lateral_passo"]],
		[0.63, {"Ll_h": 99.0, "Ll_k": 81.0, "Rl_h": -6.0, "Rl_k": 17.0, "La_s": 45.0, "La_e": 99.0, "tw": -38.0, "torso": -24.0, "x": 0.53}],
		[0.82, {"Ll_h": 47.0, "Ll_k": 69.0, "tw": -13.0, "x": 0.31}],
		[1.0, {}]],
	"chute_redondo_frente": [[0.0, {}],
		[0.17, {"Ll_h": 35.0, "Ll_k": 74.0, "x": 0.06, "tw": 23.0}],
		[0.31, {"Ll_h": 88.0, "Ll_k": 88.0, "Rl_h": 2.0, "Rl_k": 23.0, "Rl_pivot": 26.0, "La_s": 11.0, "torso": -9.0}],
		[0.43, STRIKE["chute_redondo_frente"]],
		[0.58, {"Ll_h": 77.0, "Ll_k": 29.0, "Rl_h": -6.0, "Rl_k": 16.0, "La_s": -21.0, "La_e": 24.0, "tw": -69.0, "torso": -15.0, "x": 0.28}],
		[0.77, {"Ll_h": 51.0, "Ll_k": 75.0, "tw": -24.0, "La_s": 23.0, "x": 0.13}],
		[1.0, {}]],
	"chute_baixo_recuo": [[0.0, {}],
		[0.14, {"Rl_h": -24.0, "Rl_k": 34.0, "tw": -27.0, "x": -0.1}],
		[0.27, {"Rl_h": 49.0, "Rl_k": 57.0, "Ll_pivot": 21.0, "torso": -7.0}],
		[0.38, STRIKE["chute_baixo_recuo"]],
		[0.53, {"Rl_h": 43.0, "Rl_k": 42.0, "Ra_s": -8.0, "tw": 48.0, "torso": -16.0, "x": -0.12}],
		[0.74, {"Rl_h": -4.0, "Rl_k": 35.0, "tw": 8.0, "x": -0.32}],
		[1.0, {}]],
	"joelhada_diagonal": [[0.0, {}],
		[0.17, {"Ll_h": 11.0, "Ll_k": 43.0, "La_s": 94.0, "La_e": 33.0, "tw": 18.0}],
		[0.29, {"Ll_h": 59.0, "Ll_k": 124.0, "La_s": 76.0, "La_e": 49.0, "torso": -8.0}],
		[0.41, STRIKE["joelhada_diagonal"]],
		[0.57, {"Ll_h": 81.0, "Ll_k": 114.0, "La_s": 55.0, "La_e": 65.0, "tw": -50.0, "x": 0.27}],
		[0.77, {"Ll_h": 28.0, "Ll_k": 58.0, "tw": -15.0, "x": 0.13}],
		[1.0, {}]],
	"cotovelada_volta": [[0.0, {}],
		[0.13, {"Ra_s": 106.0, "Ra_e": 129.0, "tw": 33.0, "x": 0.12}],
		[0.24, {"Ra_s": 121.0, "Ra_e": 145.0, "tw": -21.0, "crouch": 0.16}],
		[0.39, STRIKE["cotovelada_volta"]],
		[0.53, {"Ra_s": 88.0, "Ra_e": 142.0, "tw": 64.0, "torso": 25.0, "x": 0.38}],
		[0.77, {"Ra_s": 69.0, "Ra_e": 131.0, "tw": 15.0, "x": 0.17}],
		[1.0, {}]],
	"jab_encontro": [[0.0, {}], [0.15, {"torso": -6.0, "La_e": 114.0, "x": -0.17}],
		[0.33, STRIKE["jab_encontro"]], [0.48, {"La_s": 63.0, "La_e": 55.0, "torso": -4.0, "x": -0.04}],
		[0.7, {"La_s": 46.0, "La_e": 130.0, "x": -0.24}], [1.0, {}]],
	"direto_cruzado": [[0.0, {}], [0.18, {"tw": -18.0, "x": -0.17, "crouch": 0.25, "Ra_e": 132.0}],
		[0.33, {"Ra_s": 94.0, "Ra_e": 59.0, "tw": 27.0, "x": 0.37}], [0.44, STRIKE["direto_cruzado"]],
		[0.61, {"Ra_s": 78.0, "Ra_e": 52.0, "torso": 22.0, "tw": 48.0, "x": 0.46}], [0.82, {"crouch": 0.26, "tw": 8.0}], [1.0, {}]],
	"gancho_pa": [[0.0, {}], [0.22, {"La_s": 9.0, "La_e": 76.0, "crouch": 0.52, "tw": 28.0, "x": -0.08}],
		[0.42, STRIKE["gancho_pa"]], [0.55, {"La_s": 68.0, "La_e": 85.0, "tw": -50.0, "crouch": 0.21, "x": 0.36}],
		[0.77, {"La_s": 37.0, "La_e": 125.0, "torso": 8.0}], [1.0, {}]],
	"chute_baixo_troca": [[0.0, {}], [0.13, {"Ll_h": -12.0, "Ll_k": 39.0, "Rl_h": 12.0, "y": 0.09, "tw": 37.0}],
		[0.28, {"Ll_h": 55.0, "Ll_k": 86.0, "tw": 10.0, "x": 0.13}], [0.45, STRIKE["chute_baixo_troca"]],
		[0.57, {"Ll_h": 52.0, "Ll_k": 38.0, "tw": -57.0, "x": 0.4}], [0.75, {"Ll_h": 36.0, "Ll_k": 61.0, "tw": -13.0}], [1.0, {}]],
	"chute_lateral_alto": [[0.0, {}], [0.15, {"crouch": 0.21, "x": -0.2, "tw": 19.0}],
		[0.31, {"Ll_h": 107.0, "Ll_k": 128.0, "torso": -29.0, "tw": -25.0, "Rl_pivot": 41.0}],
		[0.51, STRIKE["chute_lateral_alto"]], [0.68, {"Ll_h": 101.0, "Ll_k": 97.0, "torso": -27.0, "tw": -38.0}],
		[0.84, {"Ll_h": 44.0, "Ll_k": 59.0, "x": 0.08}], [1.0, {}]],
	"chute_chicote": [[0.0, {}], [0.23, {"Ll_h": 79.0, "Ll_k": 114.0, "torso": -7.0, "tw": 11.0}],
		[0.37, STRIKE["chute_chicote"]], [0.52, {"Ll_h": 85.0, "Ll_k": 103.0, "torso": -12.0, "x": 0.14}],
		[0.76, {"Ll_h": 28.0, "Ll_k": 58.0}], [1.0, {}]],
	"joelhada_longa": [[0.0, {}], [0.19, {"x": -0.13, "Rl_h": -33.0, "tw": -22.0, "La_s": 63.0, "La_e": 63.0}],
		[0.32, {"Rl_h": 57.0, "Rl_k": 119.0, "y": 0.07, "tw": 11.0, "x": 0.32}],
		[0.45, STRIKE["joelhada_longa"]], [0.61, {"Rl_h": 77.0, "Rl_k": 112.0, "torso": 0.0, "x": 0.46}],
		[0.8, {"Rl_h": 5.0, "Rl_k": 53.0, "crouch": 0.16}], [1.0, {}]],
	"cotovelada_passo": [[0.0, {}], [0.18, {"La_s": 63.0, "La_e": 129.0, "tw": 32.0, "crouch": 0.21}],
		[0.4, STRIKE["cotovelada_passo"]], [0.57, {"La_s": 94.0, "La_e": 140.0, "tw": -54.0, "torso": 20.0, "x": 0.56}],
		[0.78, {"La_s": 56.0, "La_e": 123.0, "x": 0.17}], [1.0, {}]],
	"jab_plexo": [[0.0, {}], [0.19, {"crouch": 0.36, "tw": -8.0, "x": -0.1}],
		[0.38, {"La_s": 73.0, "La_e": 7.0, "tw": 12.0, "torso": 20.0, "crouch": 0.38, "head": -6.0, "x": 0.61}],
		[0.54, {"La_s": 46.0, "La_e": 70.0, "x": 0.21, "crouch": 0.32}], [1.0, {}]],
	"direto_recuo": [[0.0, {}], [0.2, {"x": 0.08, "tw": -17.0, "Ra_s": 42.0, "Ra_e": 126.0}],
		[0.4, {"Ra_s": 99.0, "Ra_e": 8.0, "La_s": 45.0, "La_e": 139.0, "tw": 39.0, "torso": 7.0, "x": 0.21}],
		[0.56, {"Ra_s": 59.0, "Ra_e": 86.0, "tw": 16.0, "torso": -7.0, "x": -0.34}], [1.0, {}]],
	"gancho_costela": [[0.0, {}], [0.205, {"x": -0.16, "Ra_s": 18.0, "Ra_e": 88.0, "tw": -25.0, "crouch": 0.24}],
		[0.41, {"Ra_s": 56.0, "Ra_e": 48.0, "La_e": 133.0, "tw": 59.0, "torso": 14.0, "crouch": 0.35, "x": 0.38}],
		[0.57, {"Ra_s": 49.0, "Ra_e": 82.0, "tw": 32.0, "x": 0.19}], [1.0, {}]],
	"uppercut_corpo": [[0.0, {}], [0.195, {"La_s": 10.0, "La_e": 58.0, "crouch": 0.48, "tw": 22.0}],
		[0.39, {"La_s": 35.0, "La_e": 83.0, "tw": -38.0, "torso": 9.0, "crouch": 0.24, "x": 0.38}],
		[0.55, {"La_s": 57.0, "La_e": 115.0, "tw": -32.0, "x": 0.2}], [1.0, {}]],
	"cruzado_pivo": [[0.0, {}], [0.215, {"La_s": 39.0, "La_e": 84.0, "tw": 22.0, "crouch": 0.24}],
		[0.43, {"La_s": 82.0, "La_e": 41.0, "tw": -52.0, "torso": 12.0, "x": 0.28, "Ll_pivot": 27.0}],
		[0.59, {"La_s": 63.0, "La_e": 69.0, "tw": -40.0, "head": 7.0, "x": -0.23}], [1.0, {}]],
	"chute_diagonal": [[0.0, {}], [0.23, {"Rl_h": 62.0, "Rl_k": 94.0, "tw": -22.0, "crouch": 0.13}],
		[0.46, {"Rl_h": 89.0, "Rl_k": 15.0, "La_s": 49.0, "La_e": 137.0, "Ra_s": -36.0, "Ra_e": 19.0, "tw": 58.0, "torso": -13.0, "x": 0.42}],
		[0.62, {"Rl_h": 68.0, "Rl_k": 72.0, "tw": 35.0, "torso": -8.0}], [1.0, {}]],
	"chute_curto": [[0.0, {}], [0.18, {"Rl_h": 31.0, "Rl_k": 48.0, "tw": -12.0}],
		[0.36, {"Rl_h": 51.0, "Rl_k": 14.0, "tw": 32.0, "torso": -9.0, "Ra_s": -16.0, "Ra_e": 37.0, "x": 0.14}],
		[0.52, {"Rl_h": 39.0, "Rl_k": 67.0, "tw": 14.0}], [1.0, {}]],
	"chute_escora": [[0.0, {}], [0.22, {"Ll_h": 95.0, "Ll_k": 124.0, "tw": 6.0, "torso": -9.0}],
		[0.44, {"Ll_h": 93.0, "Ll_k": 4.0, "tw": -20.0, "torso": -26.0, "La_s": 16.0, "La_e": 32.0, "x": 0.26}],
		[0.6, {"Ll_h": 79.0, "Ll_k": 99.0, "tw": -8.0, "torso": -15.0, "x": -0.19}], [1.0, {}]],
	"joelhada_curta": [[0.0, {}], [0.17, {"Ll_h": 41.0, "Ll_k": 86.0, "La_s": 75.0, "La_e": 60.0}],
		[0.34, {"Ll_h": 95.0, "Ll_k": 141.0, "tw": -21.0, "torso": -10.0, "Ra_s": 82.0, "Ra_e": 71.0, "x": 0.25}],
		[0.5, {"Ll_h": 67.0, "Ll_k": 122.0, "tw": -14.0}], [1.0, {}]],
	"cotovelada_horizontal": [[0.0, {}], [0.195, {"Ra_s": 63.0, "Ra_e": 141.0, "tw": -30.0, "crouch": 0.23}],
		[0.39, {"Ra_s": 105.0, "Ra_e": 144.0, "tw": 63.0, "torso": 13.0, "La_s": 41.0, "La_e": 135.0, "x": 0.31}],
		[0.55, {"Ra_s": 89.0, "Ra_e": 151.0, "tw": 47.0, "torso": 9.0}], [1.0, {}]],
	"jab_passo": [[0.0, {}], [0.19, {"tw": -10.0, "x": -0.1, "crouch": 0.17}],
		[0.39, {"La_s": 97.0, "La_e": 4.0, "tw": 19.0, "torso": 16.0, "x": 0.78, "Rl_h": -31.0, "Rl_k": 13.0}],
		[0.535, {"La_s": 60.14, "La_e": 57.0, "tw": 7.98, "torso": 9.92, "x": 0.45, "Rl_h": -19.22, "Rl_k": 8.06}], [1.0, {}]],
	"jab_ascendente": [[0.0, {}], [0.18, {"La_s": 32.0, "La_e": 77.0, "tw": -12.0, "crouch": 0.34}],
		[0.36, {"La_s": 77.0, "La_e": 32.0, "tw": 15.0, "x": 0.44, "torso": 11.0, "head": 8.0}],
		[0.505, {"La_s": 59.9, "La_e": 85.0, "tw": 4.74, "x": 0.27, "torso": 6.82, "head": 4.96}], [1.0, {}]],
	"direto_corpo": [[0.0, {}], [0.2, {"La_s": 67.0, "La_e": 110.0, "tw": -19.0, "crouch": 0.24}],
		[0.41, {"Ra_s": 78.0, "Ra_e": 6.0, "tw": 47.0, "crouch": 0.5, "torso": 25.0, "head": -9.0, "x": 0.62}],
		[0.555, {"Ra_s": 48.36, "Ra_e": 59.0, "tw": 21.92, "crouch": 0.4, "torso": 15.5, "head": -5.58, "x": 0.38}], [1.0, {}]],
	"gancho_figado": [[0.0, {}], [0.21, {"La_s": 15.0, "La_e": 95.0, "tw": 23.0, "crouch": 0.44}],
		[0.43, {"La_s": 40.0, "La_e": 66.0, "tw": -42.0, "crouch": 0.34, "torso": 14.0, "x": 0.29}],
		[0.575, {"La_s": 30.5, "La_e": 119.0, "tw": -17.3, "crouch": 0.38, "torso": 8.68, "x": 0.18}], [1.0, {}]],
	"uppercut_frente": [[0.0, {}], [0.2, {"La_s": 18.0, "La_e": 66.0, "tw": 20.0, "crouch": 0.51}],
		[0.41, {"La_s": 62.0, "La_e": 89.0, "tw": -28.0, "x": 0.34, "torso": 5.0, "head": 11.0}],
		[0.555, {"La_s": 45.28, "La_e": 133.0, "tw": -9.76, "x": 0.21, "torso": 3.1, "head": 6.82}], [1.0, {}]],
	"cruzado_saida": [[0.0, {}], [0.19, {"tw": 19.0, "torso": 14.0, "x": 0.3}],
		[0.39, {"La_s": 101.0, "La_e": 49.0, "tw": -34.0, "torso": -5.0, "head": 12.0, "x": -0.08}],
		[0.535, {"La_s": 62.62, "La_e": 102.0, "tw": -13.86, "torso": -10.0, "head": 7.44, "x": -0.29}], [1.0, {}]],
	"soco_curto": [[0.0, {}], [0.17, {"tw": -9.0, "Ra_s": 41.0, "Ra_e": 118.0}],
		[0.34, {"Ra_s": 83.0, "Ra_e": 55.0, "tw": 30.0, "torso": 13.0, "La_s": 86.0, "La_e": 138.0, "x": 0.16}],
		[0.485, {"Ra_s": 67.04, "Ra_e": 108.0, "tw": 15.18, "torso": 8.06, "La_s": 53.32, "La_e": 85.56, "x": 0.1}], [1.0, {}]],
	"chute_baixo_frente": [[0.0, {}], [0.2, {"Ll_h": 51.0, "Ll_k": 79.0, "tw": 20.0}],
		[0.4, {"Ll_h": 56.0, "Ll_k": 9.0, "tw": -38.0, "torso": -11.0, "La_s": 2.0, "La_e": 48.0, "x": 0.18}],
		[0.545, {"Ll_h": 54.1, "Ll_k": 74.0, "tw": -15.96, "torso": -6.82, "La_s": 1.24, "La_e": 29.76, "x": 0.11}], [1.0, {}]],
	"chute_frontal_tras": [[0.0, {}], [0.23, {"Rl_h": 96.0, "Rl_k": 122.0, "tw": 6.0, "crouch": 0.15}],
		[0.46, {"Rl_h": 94.0, "Rl_k": 7.0, "tw": 33.0, "torso": -27.0, "Ra_s": -9.0, "Ra_e": 47.0, "x": 0.35}],
		[0.605, {"Rl_h": 94.0, "Rl_k": 66.0, "tw": 23.0, "torso": -18.0, "Ra_s": 4.0, "Ra_e": 62.0, "x": 0.22}],
		[0.71, {"Rl_h": 88.0, "Rl_k": 105.0, "tw": 13.0, "torso": -9.0, "Ra_s": 25.0, "Ra_e": 90.0, "x": 0.05}],
		[0.85, {"Rl_h": 24.0, "Rl_k": 52.0, "tw": 5.0, "torso": 4.0, "crouch": 0.12, "x": -0.08}], [1.0, {}]],
	"chute_alto_frente": [[0.0, {}], [0.22, {"Ll_h": 108.0, "Ll_k": 102.0, "tw": 14.0, "torso": -16.0}],
		[0.44, {"Ll_h": 139.0, "Ll_k": 7.0, "tw": -47.0, "torso": -41.0, "La_s": -17.0, "La_e": 39.0, "x": 0.14}],
		[0.585, {"Ll_h": 127.22, "Ll_k": 74.0, "tw": -23.82, "torso": -31.5, "La_s": -10.54, "La_e": 24.18, "x": 0.09}], [1.0, {}]],
	"chute_lateral_perna": [[0.0, {}], [0.21, {"Ll_h": 83.0, "Ll_k": 115.0, "tw": -26.0, "torso": -7.0}],
		[0.43, {"Ll_h": 63.0, "Ll_k": 4.0, "tw": -60.0, "torso": -19.0, "La_s": 27.0, "La_e": 73.0, "x": 0.29}],
		[0.575, {"Ll_h": 70.6, "Ll_k": 74.0, "tw": -47.08, "torso": -14.44, "La_s": 16.74, "La_e": 45.26, "x": 0.18}], [1.0, {}]],
	"chute_crescente": [[0.0, {}], [0.24, {"Rl_h": 67.0, "Rl_k": 47.0, "tw": -28.0, "torso": -9.0}],
		[0.49, {"Rl_h": 135.0, "Rl_k": 15.0, "tw": 52.0, "torso": -32.0, "Ra_s": -14.0, "Ra_e": 55.0, "x": 0.24}],
		[0.635, {"Rl_h": 109.16, "Rl_k": 74.0, "tw": 21.6, "torso": -23.26, "Ra_s": -8.68, "Ra_e": 34.1, "x": 0.15}], [1.0, {}]],
	"cotovelada_diagonal": [[0.0, {}], [0.21, {"Ra_s": 138.0, "Ra_e": 147.0, "tw": -27.0, "head": 14.0}],
		[0.43, {"Ra_s": 97.0, "Ra_e": 141.0, "torso": 20.0, "tw": 54.0, "x": 0.4, "crouch": 0.18}],
		[0.575, {"Ra_s": 112.58, "Ra_e": 143.28, "torso": 12.4, "tw": 23.22, "x": 0.25, "crouch": 0.11}], [1.0, {}]],
	"cotovelada_curta": [[0.0, {}], [0.17, {"La_s": 77.0, "La_e": 149.0, "tw": 12.0}],
		[0.35, {"La_s": 112.0, "La_e": 147.0, "tw": -34.0, "torso": 13.0, "x": 0.26}],
		[0.495, {"La_s": 98.7, "La_e": 147.76, "tw": -16.52, "torso": 8.06, "x": 0.16}], [1.0, {}]],
	"joelhada_curva": [[0.0, {}], [0.22, {"Rl_h": 28.0, "Rl_k": 105.0, "tw": -26.0}],
		[0.44, {"Rl_h": 102.0, "Rl_k": 134.0, "tw": 44.0, "torso": -17.0, "La_s": 98.0, "La_e": 68.0, "x": 0.29}],
		[0.585, {"Rl_h": 73.88, "Rl_k": 122.98, "tw": 17.4, "torso": -10.54, "La_s": 60.76, "La_e": 42.16, "x": 0.18}], [1.0, {}]],
	"joelhada_frente": [[0.0, {}], [0.19, {"Ll_h": 23.0, "Ll_k": 59.0, "tw": 15.0}],
		[0.38, {"Ll_h": 105.0, "Ll_k": 123.0, "tw": -21.0, "torso": -12.0, "Ra_s": 101.0, "Ra_e": 73.0, "x": 0.25}],
		[0.525, {"Ll_h": 73.84, "Ll_k": 98.68, "tw": -7.32, "torso": -7.44, "Ra_s": 62.62, "Ra_e": 45.26, "x": 0.15}], [1.0, {}]],
	# Jab: passo curto com o pé da frente, ombro da frente sobe para cobrir o queixo, mão de trás fica no rosto.
	"jab": [[0.0, {}], [0.12, {"tw": -6.0, "x": 0.04}],
		[0.36, {"La_s": 92.0, "La_e": 3.0, "Ra_s": 42.0, "Ra_e": 135.0, "tw": 16.0, "torso": 12.0, "head": 14.0, "x": 0.35, "Ll_h": 24.0, "Ll_k": 16.0, "Rl_h": -24.0, "Rl_k": 14.0}],
		[0.56, {"La_s": 90.0, "La_e": 8.0, "Ra_s": 42.0, "Ra_e": 135.0, "tw": 14.0, "torso": 12.0, "head": 14.0, "x": 0.33}],
		[0.86, {"La_s": 58.0, "La_e": 118.0}], [1.0, {}]],
	# Direto: o calcanhar de trás gira, o quadril e o ombro vão juntos, o peso passa para a perna da frente.
	"direto": [[0.0, {}], [0.14, {"tw": -10.0, "crouch": 0.05}],
		[0.4, {"Ra_s": 93.0, "Ra_e": 3.0, "La_s": 58.0, "La_e": 138.0, "tw": 58.0, "torso": 18.0, "head": 12.0, "x": 0.42, "Ll_h": 22.0, "Ll_k": 24.0, "Rl_h": -28.0, "Rl_k": 26.0}],
		[0.6, {"Ra_s": 90.0, "Ra_e": 10.0, "La_s": 58.0, "La_e": 138.0, "tw": 52.0, "torso": 16.0, "head": 12.0, "x": 0.4}],
		[0.88, {"Ra_s": 40.0, "Ra_e": 130.0, "tw": 6.0}], [1.0, {}]],
	# Cruzado: carrega no lado de trás, o cotovelo sobe na altura do ombro e o corpo inteiro gira no pé da frente.
	"gancho": [[0.0, {}], [0.16, {"tw": 22.0, "crouch": 0.16, "La_s": 64.0, "La_e": 70.0, "torso": 8.0}],
		[0.42, {"La_s": 90.0, "La_e": 16.0, "Ra_s": 42.0, "Ra_e": 135.0, "tw": -50.0, "torso": 12.0, "head": 12.0, "crouch": 0.18, "x": 0.5, "Ll_h": 22.0, "Ll_k": 26.0}],
		[0.62, {"La_s": 86.0, "La_e": 30.0, "tw": -40.0, "crouch": 0.16, "x": 0.45}], [1.0, {}]],
	# Upper: desce nos joelhos, o ombro de trás cai um pouco e o soco sobe com as pernas, curto.
	"uppercut": [[0.0, {}], [0.18, {"crouch": 0.42, "tw": 16.0, "Ra_s": 18.0, "Ra_e": 112.0, "torso": 20.0, "head": 14.0}],
		[0.42, {"crouch": 0.08, "tw": 44.0, "Ra_s": 70.0, "Ra_e": 90.0, "La_s": 58.0, "La_e": 138.0, "torso": 6.0, "head": 8.0, "x": 0.62, "Rl_h": -24.0, "Rl_k": 24.0}],
		[0.6, {"crouch": 0.1, "tw": 38.0, "Ra_s": 66.0, "Ra_e": 92.0, "x": 0.55}], [1.0, {}]],
	# Overhand: o braço faz um arco por cima, o tronco mergulha para baixo da linha do jab.
	"overhand": [[0.0, {}], [0.18, {"Ra_s": 112.0, "Ra_e": 72.0, "tw": 12.0, "crouch": 0.22, "torso": 18.0}],
		[0.45, {"Ra_s": 128.0, "Ra_e": -38.0, "La_s": 52.0, "La_e": 140.0, "torso": 36.0, "tw": 62.0, "crouch": 0.32, "head": 18.0, "x": 0.62, "Rl_h": -32.0, "Rl_k": 30.0}],
		[0.65, {"Ra_s": 95.0, "Ra_e": 10.0, "torso": 30.0, "tw": 50.0, "crouch": 0.28, "x": 0.55}], [1.0, {}]],
	# Cotovelada: curta, na altura da cabeça, com o giro do corpo; a outra mão cobre o rosto.
	"cotovelada": [[0.0, {}], [0.15, {"La_s": 78.0, "La_e": 150.0, "tw": 16.0}],
		[0.4, {"La_s": 100.0, "La_e": 158.0, "Ra_s": 44.0, "Ra_e": 135.0, "tw": -46.0, "torso": 16.0, "head": 12.0, "x": 0.45}],
		[0.62, {"La_s": 96.0, "La_e": 156.0, "tw": -36.0, "x": 0.38}], [1.0, {}]],
	# Joelhada do muay thai: as mãos agarram e puxam a cabeça para baixo, o quadril vai para a frente, o
	# corpo inclina para trás e o pé de apoio sobe na ponta.
	"joelhada": [[0.0, {}], [0.16, {"La_s": 102.0, "La_e": 26.0, "Ra_s": 98.0, "Ra_e": 30.0, "x": 0.25}],
		[0.42, {"Rl_h": 108.0, "Rl_k": 122.0, "Ll_h": -4.0, "Ll_k": 2.0, "y": 0.14, "torso": -16.0, "tw": 26.0, "x": 0.5, "La_s": 74.0, "La_e": 62.0, "Ra_s": 70.0, "Ra_e": 66.0, "head": 6.0}],
		[0.62, {"Rl_h": 96.0, "Rl_k": 118.0, "y": 0.08, "torso": -12.0, "x": 0.45, "La_s": 78.0, "La_e": 58.0, "Ra_s": 74.0, "Ra_e": 62.0}],
		[0.85, {"Rl_h": 20.0, "Rl_k": 60.0}], [1.0, {}]],
	# Chute baixo: pisa para fora, gira na ponta do pé da frente, o quadril vira e a canela desce na coxa
	# quase reta; o braço do mesmo lado vai para trás e a outra mão fica no rosto.
	"chute_baixo": [[0.0, {}], [0.12, {"x": 0.12, "tw": 10.0, "Ll_h": 22.0}],
		[0.24, {"Rl_h": 46.0, "Rl_k": 22.0, "tw": 36.0, "torso": -8.0, "Ra_s": 0.0, "Ra_e": 30.0, "La_s": 66.0, "La_e": 128.0}],
		[0.42, {"Rl_h": 72.0, "Rl_k": 10.0, "tw": 58.0, "torso": -12.0, "Ra_s": -22.0, "Ra_e": 18.0, "La_s": 64.0, "La_e": 132.0, "Ll_h": 6.0, "Ll_k": 12.0, "x": 0.3, "head": 8.0}],
		[0.58, {"Rl_h": 62.0, "Rl_k": 18.0, "tw": 48.0, "torso": -10.0, "Ra_s": -14.0, "Ra_e": 24.0, "x": 0.28}],
		[0.8, {"Rl_h": 10.0, "Rl_k": 40.0, "tw": 16.0}], [1.0, {}]],
	"chute_panturrilha": [[0.0, {}], [0.12, {"x": 0.1, "tw": 8.0}],
		[0.24, {"Rl_h": 38.0, "Rl_k": 20.0, "tw": 30.0, "torso": -6.0, "Ra_s": 4.0, "Ra_e": 30.0}],
		[0.42, {"Rl_h": 50.0, "Rl_k": 4.0, "tw": 52.0, "torso": -14.0, "Ra_s": -24.0, "Ra_e": 18.0, "La_s": 64.0, "La_e": 132.0, "x": 0.32}],
		[0.62, {"Rl_h": 30.0, "Rl_k": 20.0, "tw": 40.0, "x": 0.28}], [1.0, {}]],
	# Chute circular no corpo: o joelho sobe na diagonal com o quadril abrindo, a perna estica quase
	# toda e bate com a canela; o tronco vai para trás em linha com a perna e o braço de trás desce.
	"chute_corpo": [[0.0, {}], [0.1, {"x": 0.12, "tw": 10.0, "Ll_h": 20.0}],
		[0.22, {"Rl_h": 72.0, "Rl_k": 26.0, "tw": 44.0, "torso": -12.0, "Ra_s": -6.0, "Ra_e": 18.0, "La_s": 66.0, "La_e": 128.0, "Ll_h": 8.0, "Ll_k": 6.0}],
		[0.42, {"Rl_h": 94.0, "Rl_k": 6.0, "tw": 70.0, "torso": -30.0, "Ra_s": -36.0, "Ra_e": 10.0, "La_s": 64.0, "La_e": 132.0, "Ll_h": 4.0, "Ll_k": 4.0, "x": 0.36, "y": 0.06, "head": 6.0}],
		[0.58, {"Rl_h": 86.0, "Rl_k": 16.0, "tw": 62.0, "torso": -26.0, "Ra_s": -26.0, "Ra_e": 16.0, "x": 0.34, "y": 0.04}],
		[0.8, {"Rl_h": 40.0, "Rl_k": 70.0, "tw": 24.0, "torso": -8.0}], [1.0, {}]],
	# Chute alto: o mesmo chute com o quadril todo virado, a perna sobe na linha do pescoço e o tronco
	# deita para trás para equilibrar; o queixo fica atrás do ombro.
	"chute_alto": [[0.0, {}], [0.1, {"x": 0.14, "tw": 12.0, "Ll_h": 20.0}],
		[0.24, {"Rl_h": 100.0, "Rl_k": 34.0, "tw": 54.0, "torso": -22.0, "Ra_s": -10.0, "Ra_e": 16.0, "La_s": 70.0, "La_e": 128.0, "Ll_h": 6.0, "Ll_k": 4.0}],
		[0.44, {"Rl_h": 146.0, "Rl_k": 8.0, "tw": 76.0, "torso": -46.0, "Ra_s": -40.0, "Ra_e": 10.0, "La_s": 74.0, "La_e": 130.0, "Ll_h": 2.0, "Ll_k": 2.0, "x": 0.4, "y": 0.08, "head": 18.0}],
		[0.6, {"Rl_h": 132.0, "Rl_k": 20.0, "tw": 66.0, "torso": -40.0, "Ra_s": -30.0, "Ra_e": 16.0, "x": 0.38, "y": 0.05, "head": 14.0}],
		[0.82, {"Rl_h": 60.0, "Rl_k": 80.0, "tw": 26.0, "torso": -12.0}], [1.0, {}]],
	# Teep: o joelho sobe até o peito, o quadril empurra e a sola entra na barriga; o tronco inclina
	# para trás e a guarda não sai do rosto.
	"chute_frontal": [[0.0, {}], [0.24, {"Ll_h": 104.0, "Ll_k": 116.0, "torso": -6.0, "La_s": 66.0, "La_e": 125.0}],
		[0.44, {"Ll_h": 88.0, "Ll_k": 2.0, "torso": -24.0, "head": 12.0, "x": 0.45, "Rl_h": -6.0, "Rl_k": 18.0, "La_s": 64.0, "La_e": 128.0}],
		[0.56, {"Ll_h": 91.0, "Ll_k": 31.0, "torso": -21.0, "head": 10.0, "x": 0.34, "La_s": 60.0, "La_e": 112.0}],
		[0.69, {"Ll_h": 94.0, "Ll_k": 99.0, "torso": -11.0, "head": 7.0, "La_s": 57.0, "La_e": 123.0, "x": 0.1}],
		[0.84, {"Ll_h": 40.0, "Ll_k": 52.0, "torso": 3.0, "Rl_k": 24.0, "crouch": 0.086, "x": -0.06}], [1.0, {}]],
	# Soco de costas da mão (uraken): o cotovelo sobe apontando para o alvo e o antebraço chicoteia.
	"backfist": [[0.0, {}], [0.2, {"La_s": 84.0, "La_e": 132.0, "tw": 20.0, "torso": 6.0, "x": 0.1}],
		[0.44, {"La_s": 96.0, "La_e": 4.0, "Ra_s": 42.0, "Ra_e": 135.0, "tw": -30.0, "torso": 2.0, "head": 8.0, "x": 0.42, "Ll_h": 24.0, "Ll_k": 18.0}],
		[0.6, {"La_s": 92.0, "La_e": 24.0, "tw": -20.0, "x": 0.36}], [0.86, {"La_s": 60.0, "La_e": 116.0}], [1.0, {}]],
	# Superman: finge o chute com a perna de trás, ela volta chicoteando e o corpo voa com o direto.
	"superman": [[0.0, {}], [0.16, {"Rl_h": 58.0, "Rl_k": 84.0, "crouch": 0.2, "torso": 4.0, "Ra_s": 40.0, "Ra_e": 132.0}],
		[0.3, {"Rl_h": 36.0, "Rl_k": 92.0, "Ll_h": 10.0, "Ll_k": 40.0, "y": 0.5, "x": 0.5, "torso": 14.0, "Ra_s": 62.0, "Ra_e": 112.0, "tw": 20.0}],
		[0.44, {"Rl_h": -62.0, "Rl_k": 58.0, "Ll_h": 24.0, "Ll_k": 52.0, "y": 0.75, "x": 1.05, "torso": 28.0, "tw": 52.0, "Ra_s": 98.0, "Ra_e": 4.0, "La_s": 42.0, "La_e": 122.0, "head": 10.0}],
		[0.6, {"Rl_h": -48.0, "Rl_k": 42.0, "Ll_h": 20.0, "Ll_k": 30.0, "y": 0.35, "x": 0.95, "torso": 24.0, "tw": 44.0, "Ra_s": 94.0, "Ra_e": 12.0}],
		[0.84, {"x": 0.4, "crouch": 0.28, "torso": 14.0}], [1.0, {}]],
	# Joelhada voadora: dois passos, o joelho da frente sobe primeiro para dar altura e o de trás entra.
	"joelhada_voadora": [[0.0, {}], [0.16, {"crouch": 0.42, "torso": 12.0, "x": 0.2}],
		[0.3, {"Ll_h": 82.0, "Ll_k": 104.0, "y": 0.5, "x": 0.6, "torso": 0.0, "La_s": 80.0, "La_e": 60.0, "Ra_s": 76.0, "Ra_e": 66.0}],
		[0.44, {"Rl_h": 112.0, "Rl_k": 130.0, "Ll_h": -10.0, "Ll_k": 62.0, "y": 1.15, "x": 1.1, "torso": -10.0, "tw": 26.0, "La_s": 96.0, "La_e": 30.0, "Ra_s": 92.0, "Ra_e": 36.0, "head": 4.0}],
		[0.6, {"Rl_h": 100.0, "Rl_k": 120.0, "Ll_h": -6.0, "Ll_k": 40.0, "y": 0.7, "x": 1.05, "torso": -6.0, "La_s": 84.0, "La_e": 50.0, "Ra_s": 80.0, "Ra_e": 56.0}],
		[0.84, {"x": 0.5, "crouch": 0.32, "torso": 10.0}], [1.0, {}]],
	# Chute lateral (yoko geri, yop chagi, chassé): o corpo vira de lado, o joelho da frente sobe cruzando
	# a linha do quadril, o calcanhar sai reto na cintura e o tronco deita para trás em linha com a perna.
	"chute_lateral": [[0.0, {}], [0.12, {"x": 0.12, "tw": -20.0, "Rl_h": -18.0, "Rl_k": 18.0}],
		[0.26, {"Ll_h": 98.0, "Ll_k": 124.0, "tw": -42.0, "torso": -10.0, "La_s": 70.0, "La_e": 120.0, "Ra_s": 46.0, "Ra_e": 132.0}],
		[0.44, {"Ll_h": 88.0, "Ll_k": 3.0, "tw": -54.0, "torso": -34.0, "head": 16.0, "x": 0.4, "Rl_h": -8.0, "Rl_k": 12.0, "La_s": 60.0, "La_e": 118.0, "Ra_s": 40.0, "Ra_e": 135.0}],
		[0.62, {"Ll_h": 86.0, "Ll_k": 10.0, "tw": -50.0, "torso": -30.0, "head": 14.0, "x": 0.38}],
		[0.8, {"Ll_h": 96.0, "Ll_k": 110.0, "tw": -30.0, "torso": -8.0}], [1.0, {}]],
	# Cruzado de direita: o calcanhar de trás gira, o quadril vira e o braço sai em arco com o cotovelo
	# na altura do ombro; a esquerda volta para o queixo.
	"gancho_tras": [[0.0, {}], [0.18, {"tw": -12.0, "torso": 8.0, "crouch": 0.18, "Ra_s": 62.0, "Ra_e": 104.0}],
		[0.44, {"tw": 60.0, "Ra_s": 94.0, "Ra_e": 78.0, "La_s": 70.0, "La_e": 130.0, "torso": 16.0, "head": 4.0, "x": 0.55, "crouch": 0.28, "Rl_h": -28.0, "Rl_k": 14.0}],
		[0.62, {"tw": 52.0, "Ra_s": 84.0, "Ra_e": 88.0, "torso": 14.0, "x": 0.5, "crouch": 0.24}], [0.84, {"tw": 18.0, "x": 0.2}], [1.0, {}]],
	# Chute de troca: um pulinho troca os pés (a perna da frente vai para trás), e ela volta girando
	# com a canela no fígado; o braço do mesmo lado desce para dar o giro.
	"chute_troca": [[0.0, {}], [0.16, {"y": 0.14, "x": -0.12, "Ll_h": -22.0, "Ll_k": 26.0, "Rl_h": 16.0, "Rl_k": 22.0, "crouch": 0.12}],
		[0.28, {"tw": -26.0, "Ll_h": 62.0, "Ll_k": 92.0, "torso": -12.0, "La_s": 10.0, "La_e": 40.0}],
		[0.44, {"tw": -42.0, "Ll_h": 90.0, "Ll_k": 6.0, "torso": -28.0, "La_s": -20.0, "La_e": 14.0, "x": 0.32, "Rl_h": -6.0, "Rl_k": 10.0}],
		[0.62, {"tw": -36.0, "Ll_h": 82.0, "Ll_k": 20.0, "torso": -24.0, "x": 0.3}], [0.82, {"Ll_h": 40.0, "Ll_k": 70.0, "tw": -12.0}], [1.0, {}]],
	# Chute frontal no rosto: o joelho sobe até o ombro e a sola sobe reta até o queixo, o tronco deita.
	"chute_frontal_rosto": [[0.0, {}], [0.24, {"Ll_h": 126.0, "Ll_k": 124.0, "torso": -10.0, "La_s": 66.0, "La_e": 125.0}],
		[0.44, {"Ll_h": 132.0, "Ll_k": 2.0, "torso": -36.0, "head": 16.0, "x": 0.3, "Rl_h": -6.0, "Rl_k": 16.0, "La_s": 60.0, "La_e": 128.0}],
		[0.56, {"Ll_h": 124.0, "Ll_k": 42.0, "torso": -30.0, "head": 14.0, "x": 0.26}],
		[0.70, {"Ll_h": 109.0, "Ll_k": 113.0, "torso": -14.0, "head": 8.0, "x": 0.12}],
		[0.85, {"Ll_h": 46.0, "Ll_k": 58.0, "torso": 2.0, "crouch": 0.08, "x": -0.04}], [1.0, {}]],
	# Chute brasileiro: o joelho sobe como no chute no corpo (a guarda desce para defender) e, no
	# meio do caminho, o quadril vira por cima e a canela cai na cabeça.
	"chute_pergunta": [[0.0, {}], [0.2, {"tw": 30.0, "Rl_h": 70.0, "Rl_k": 110.0, "torso": -14.0, "Ra_s": -10.0, "Ra_e": 30.0}],
		[0.3, {"tw": 52.0, "Rl_h": 104.0, "Rl_k": 106.0, "torso": -30.0, "Ra_s": -20.0, "Ra_e": 20.0}],
		[0.46, {"tw": 72.0, "Rl_h": 142.0, "Rl_k": 22.0, "torso": -48.0, "head": 12.0, "Ra_s": -32.0, "Ra_e": 10.0, "x": 0.42, "y": 0.06}],
		[0.62, {"tw": 60.0, "Rl_h": 120.0, "Rl_k": 40.0, "torso": -36.0, "x": 0.38}], [0.84, {"Rl_h": 40.0, "Rl_k": 70.0, "tw": 20.0}], [1.0, {}]],
	# Chute por dentro: a perna da frente sobe curta e a canela entra na parte de dentro da coxa.
	"chute_interno": [[0.0, {}], [0.2, {"Ll_h": 30.0, "Ll_k": 40.0, "tw": -6.0}],
		[0.42, {"tw": -18.0, "Ll_h": 46.0, "Ll_k": 14.0, "torso": -10.0, "x": 0.22, "La_s": 64.0, "La_e": 126.0}],
		[0.62, {"Ll_h": 36.0, "Ll_k": 26.0, "tw": -10.0, "x": 0.18}], [0.84, {"Ll_h": 12.0, "Ll_k": 20.0}], [1.0, {}]],
	# Cotovelada subindo: o corpo baixa, o cotovelo de trás passa por dentro da guarda e sobe no queixo.
	"cotovelada_ascendente": [[0.0, {}], [0.18, {"crouch": 0.26, "tw": -8.0, "Ra_s": 40.0, "Ra_e": 150.0}],
		[0.4, {"tw": 30.0, "Ra_s": 130.0, "Ra_e": 150.0, "La_s": 70.0, "La_e": 128.0, "torso": 4.0, "head": -4.0, "x": 0.42, "crouch": 0.16}],
		[0.6, {"tw": 22.0, "Ra_s": 112.0, "Ra_e": 150.0, "x": 0.3}], [0.84, {"tw": 8.0}], [1.0, {}]],
	# Joelhada na coxa: as mãos seguram, o quadril gira e o joelho de trás entra de lado na coxa.
	"joelhada_coxa": [[0.0, {}], [0.18, {"Rl_h": 30.0, "Rl_k": 80.0, "x": 0.1}],
		[0.42, {"tw": 24.0, "Rl_h": 66.0, "Rl_k": 112.0, "torso": 8.0, "La_s": 100.0, "La_e": 50.0, "Ra_s": 95.0, "Ra_e": 55.0, "x": 0.35}],
		[0.62, {"Rl_h": 40.0, "Rl_k": 90.0, "x": 0.25}], [0.84, {"Rl_h": 10.0, "Rl_k": 30.0}], [1.0, {}]],
	# Meia-lua de compasso (capoeira): gira de costas, as mãos descem quase até a lona e o calcanhar
	# varre por cima, na altura da cabeça.
	"chute_meia_lua": [[0.0, {}], [0.11, {"tw": -34.0, "torso": 8.0, "head": -12.0, "x": 0.12, "crouch": 0.12}],
		[0.13, {"torso": 60.0, "head": -38.0, "Rl_h": -30.0, "Rl_k": 40.0, "crouch": 0.28, "La_s": 18.0, "La_e": 4.0, "Ra_s": 34.0, "Ra_e": 8.0}],
		[0.3, {"torso": 86.0, "head": -40.0, "Rl_h": -80.0, "Rl_k": 20.0, "x": -0.2, "crouch": 0.32, "La_s": 18.0, "La_e": 4.0, "Ra_s": 34.0, "Ra_e": 8.0}],
		[0.46, {"torso": 86.0, "head": -40.0, "Rl_h": -135.0, "Rl_k": 4.0, "Ll_h": 4.0, "Ll_k": 10.0, "x": -0.35, "crouch": 0.32, "La_s": 18.0, "La_e": 4.0, "Ra_s": 34.0, "Ra_e": 8.0}],
		[0.6, {"torso": 80.0, "head": -36.0, "Rl_h": -118.0, "Rl_k": 20.0, "x": -0.32, "crouch": 0.3, "La_s": 20.0, "La_e": 6.0, "Ra_s": 36.0, "Ra_e": 10.0}],
		[0.81, {"torso": 24.0, "Rl_h": -30.0, "Rl_k": 60.0, "x": -0.1}],
		[0.83, {"tw": 24.0, "crouch": 0.1}], [1.0, {}]],
	# Chute voador girando: agacha, salta girando com o joelho da frente recolhido e a perna de trás
	# varre a cabeça no ar; cai agachado.
	# Chute gancho: sobe armado como o chute lateral, a perna estica passando ao lado da cabeça e o
	# joelho dobra puxando o calcanhar de volta na têmpora.
	"chute_gancho": [[0.0, {}], [0.12, {"x": 0.12, "tw": -20.0, "Rl_h": -18.0, "Rl_k": 18.0}],
		[0.26, {"Ll_h": 104.0, "Ll_k": 120.0, "tw": -44.0, "torso": -14.0, "La_s": 66.0, "La_e": 118.0, "Ra_s": 44.0, "Ra_e": 132.0}],
		[0.38, {"Ll_h": 140.0, "Ll_k": 4.0, "tw": -58.0, "torso": -42.0, "head": 16.0, "x": 0.36, "Rl_h": -8.0, "Rl_k": 12.0, "La_s": 44.0, "La_e": 70.0}],
		[0.46, {"Ll_h": 134.0, "Ll_k": 44.0, "tw": -60.0, "torso": -44.0, "head": 16.0, "x": 0.36, "La_s": 40.0, "La_e": 60.0}],
		[0.6, {"Ll_h": 122.0, "Ll_k": 84.0, "tw": -50.0, "torso": -34.0, "head": 12.0, "x": 0.3}],
		[0.82, {"Ll_h": 80.0, "Ll_k": 100.0, "tw": -24.0, "torso": -8.0}], [1.0, {}]],
	# Cotovelada de cima para baixo: o braço de trás sobe com o cotovelo apontando para o teto e a
	# ponta desce na testa com o peso do corpo.
	"cotovelada_descendente": [[0.0, {}], [0.2, {"Ra_s": 168.0, "Ra_e": 120.0, "tw": 10.0, "torso": -4.0, "y": 0.05, "La_s": 70.0, "La_e": 128.0}],
		[0.42, {"Ra_s": 116.0, "Ra_e": 130.0, "tw": 36.0, "torso": 24.0, "head": 8.0, "x": 0.44, "crouch": 0.18, "La_s": 70.0, "La_e": 128.0}],
		[0.6, {"Ra_s": 96.0, "Ra_e": 134.0, "tw": 28.0, "torso": 22.0, "x": 0.36, "crouch": 0.16}], [0.84, {"tw": 8.0}], [1.0, {}]],
	# Palmada: o peso todo vem para a frente atrás da mão aberta, como quem empurra uma porta.
	"palmada": [[0.0, {}], [0.16, {"tw": -8.0, "crouch": 0.14, "Ra_s": 50.0, "Ra_e": 110.0}],
		[0.4, {"Ra_s": 88.0, "Ra_e": 5.0, "La_s": 62.0, "La_e": 122.0, "tw": 44.0, "torso": 24.0, "head": 4.0, "x": 0.6, "crouch": 0.1, "Ll_h": 26.0, "Ll_k": 28.0, "Rl_h": -30.0, "Rl_k": 16.0}],
		[0.62, {"Ra_s": 86.0, "Ra_e": 10.0, "tw": 40.0, "torso": 22.0, "x": 0.56, "crouch": 0.1}],
		[0.88, {"Ra_s": 44.0, "Ra_e": 120.0, "tw": 8.0}], [1.0, {}]],
	"chute_voador": [[0.0, {}], [0.1, {"crouch": 0.32, "tw": -20.0, "torso": 6.0}],
		[0.13, {"torso": 20.0, "head": -30.0, "Rl_h": 20.0, "Rl_k": 90.0, "Ll_h": 40.0, "Ll_k": 100.0, "y": 0.6, "La_s": 60.0, "La_e": 90.0, "Ra_s": 60.0, "Ra_e": 100.0}],
		[0.3, {"torso": 34.0, "head": -34.0, "Rl_h": -60.0, "Rl_k": 40.0, "Ll_h": 50.0, "Ll_k": 110.0, "y": 0.95, "x": -0.1}],
		[0.46, {"torso": 42.0, "head": -28.0, "Rl_h": -124.0, "Rl_k": 6.0, "Ll_h": 36.0, "Ll_k": 96.0, "y": 0.85, "x": -0.25, "La_s": 40.0, "La_e": 60.0, "Ra_s": 60.0, "Ra_e": 90.0}],
		[0.62, {"torso": 30.0, "head": -20.0, "Rl_h": -60.0, "Rl_k": 40.0, "Ll_h": 20.0, "Ll_k": 50.0, "y": 0.35, "x": -0.2}],
		[0.81, {"torso": 12.0, "Rl_h": -20.0, "Rl_k": 50.0, "crouch": 0.3, "x": -0.1}],
		[0.83, {"tw": 24.0, "crouch": 0.2}], [1.0, {}]],
	# Chute machado (kakato otoshi, naeryo chagi): a perna de trás sobe esticada por fora até passar da
	# cabeça e o calcanhar desce reto; o tronco vai para trás na subida e volta na descida.
	"chute_machado": [[0.0, {}], [0.12, {"x": 0.1, "tw": 12.0, "Ll_h": 16.0}],
		[0.3, {"Rl_h": 168.0, "Rl_k": 8.0, "tw": 40.0, "torso": -30.0, "head": 12.0, "Ra_s": -20.0, "Ra_e": 30.0, "La_s": 70.0, "La_e": 125.0, "Ll_h": 4.0, "Ll_k": 4.0, "y": 0.06}],
		[0.46, {"Rl_h": 116.0, "Rl_k": 4.0, "tw": 34.0, "torso": -8.0, "head": 10.0, "x": 0.38, "Ra_s": 10.0, "Ra_e": 40.0, "Ll_h": 6.0, "Ll_k": 8.0}],
		[0.62, {"Rl_h": 60.0, "Rl_k": 20.0, "tw": 20.0, "torso": 4.0, "x": 0.4}],
		[0.82, {"Rl_h": 14.0, "Rl_k": 40.0, "tw": 8.0}], [1.0, {}]],
	# Cotovelada giratória (sok klap): o pé da frente cruza, o corpo gira de costas olhando por cima do
	# ombro e a ponta do cotovelo de trás chega na têmpora. Entre 0,12 e 0,82 está de costas (frente =
	# longe do outro), como nos chutes giratórios.
	"cotovelada_giratoria": [[0.0, {}], [0.11, {"tw": -34.0, "torso": 8.0, "head": -12.0, "x": 0.14, "crouch": 0.08, "Ra_s": 50.0, "Ra_e": 140.0}],
		[0.13, {"torso": 10.0, "head": -32.0, "crouch": 0.1, "La_s": 60.0, "La_e": 125.0, "Ra_s": 20.0, "Ra_e": 150.0, "tw": 10.0}],
		[0.3, {"torso": 14.0, "head": -36.0, "x": -0.15, "Ra_s": -50.0, "Ra_e": 155.0, "tw": 20.0, "crouch": 0.12}],
		[0.46, {"torso": 16.0, "head": -30.0, "x": -0.38, "Ra_s": -98.0, "Ra_e": 150.0, "La_s": 66.0, "La_e": 120.0, "tw": 30.0, "crouch": 0.1}],
		[0.62, {"torso": 12.0, "head": -26.0, "x": -0.34, "Ra_s": -88.0, "Ra_e": 145.0, "tw": 24.0}],
		[0.81, {"torso": 8.0, "head": -10.0, "x": -0.12, "Ra_s": -30.0, "Ra_e": 140.0}],
		[0.83, {"tw": 22.0, "crouch": 0.08, "Ra_s": 40.0, "Ra_e": 135.0}], [1.0, {}]],
	# Chute oblíquo: o joelho sobe e a sola desce de lado na coxa ou no joelho do outro, para parar a entrada.
	"chute_obliquo": [[0.0, {}], [0.22, {"Ll_h": 72.0, "Ll_k": 84.0, "torso": -6.0, "La_s": 66.0, "La_e": 125.0}],
		[0.44, {"Ll_h": 52.0, "Ll_k": 4.0, "torso": -16.0, "head": 8.0, "x": 0.25, "Rl_h": -6.0, "Rl_k": 20.0, "La_s": 62.0, "La_e": 128.0}],
		[0.62, {"Ll_h": 50.0, "Ll_k": 10.0, "torso": -14.0, "x": 0.22}], [0.84, {"Ll_h": 62.0, "Ll_k": 72.0, "torso": -4.0}], [1.0, {}]],
	# Chute giratório para trás (ushiro geri): gira no pé da frente, olha por cima do ombro, o joelho
	# recolhe e o calcanhar sai reto. Entre 0,12 e 0,82 ele está de costas: os quadros desse trecho
	# são escritos de costas (frente = longe do outro).
	"chute_giratorio": [[0.0, {}], [0.11, {"tw": -30.0, "torso": 6.0, "head": -10.0, "x": 0.1, "crouch": 0.1}],
		[0.13, {"torso": 14.0, "head": -30.0, "Rl_h": 30.0, "Rl_k": 100.0, "crouch": 0.2, "La_s": 46.0, "La_e": 110.0, "Ra_s": 30.0, "Ra_e": 100.0}],
		[0.3, {"torso": 28.0, "head": -34.0, "Rl_h": 40.0, "Rl_k": 116.0, "crouch": 0.25, "x": -0.15}],
		[0.46, {"torso": 46.0, "head": -30.0, "Rl_h": -92.0, "Rl_k": 2.0, "Ll_h": 6.0, "Ll_k": 8.0, "crouch": 0.1, "x": -0.45, "La_s": 52.0, "La_e": 110.0, "Ra_s": 24.0, "Ra_e": 90.0}],
		[0.62, {"torso": 42.0, "head": -28.0, "Rl_h": -84.0, "Rl_k": 12.0, "x": -0.4}],
		[0.81, {"torso": 16.0, "Rl_h": -20.0, "Rl_k": 70.0, "x": -0.15}],
		[0.83, {"tw": 22.0, "crouch": 0.1}], [1.0, {}]],
	# Chute rodado (gancho giratório): mesmo giro, mas a perna sobe esticada por fora e o calcanhar
	# varre na altura da cabeça; o tronco deita para a frente para a perna subir.
	"chute_rodado": [[0.0, {}], [0.11, {"tw": -34.0, "torso": 8.0, "head": -12.0, "x": 0.12, "crouch": 0.12}],
		[0.13, {"torso": 24.0, "head": -34.0, "Rl_h": -30.0, "Rl_k": 40.0, "crouch": 0.15, "La_s": 40.0, "La_e": 90.0, "Ra_s": 50.0, "Ra_e": 100.0}],
		[0.3, {"torso": 40.0, "head": -36.0, "Rl_h": -74.0, "Rl_k": 30.0, "x": -0.2}],
		[0.46, {"torso": 54.0, "head": -30.0, "Rl_h": -128.0, "Rl_k": 4.0, "Ll_h": 4.0, "Ll_k": 4.0, "x": -0.42, "y": 0.05, "La_s": 30.0, "La_e": 60.0, "Ra_s": 60.0, "Ra_e": 100.0}],
		[0.6, {"torso": 48.0, "head": -28.0, "Rl_h": -112.0, "Rl_k": 26.0, "x": -0.38}],
		[0.81, {"torso": 18.0, "Rl_h": -30.0, "Rl_k": 60.0, "x": -0.1}],
		[0.83, {"tw": 24.0, "crouch": 0.1}], [1.0, {}]],
}
## Onde cada golpe encosta: [membro (L/R = da frente/de trás; a braço, l perna, k joelho, e cotovelo),
## instante do contato, lado da dobra]. No contato a luva (ou a canela) vai até o corpo do outro.
const CONTACT := {
	"jab_corpo_passo": ["La", 0.39, -1.0],
	"direto_desvio": ["Ra", 0.44, -1.0],
	"gancho_gazela": ["La", 0.54, 1.0],
	"uppercut_circular": ["La", 0.42, 1.0],
	"overhand_curto": ["Ra", 0.37, 1.0],
	"chute_panturrilha_interno": ["Ll", 0.41, 1.0],
	"chute_baixo_resposta": ["Ll", 0.43, 1.0],
	"chute_frontal_salto": ["Rl", 0.56, -1.0],
	"chute_alto_chicote": ["Ll", 0.48, 1.0],
	"chute_medio_saida": ["Rl", 0.46, 1.0],
	"joelhada_puxada": ["Lk", 0.49, 1.0],
	"cotovelada_corpo": ["Re", 0.39, -1.0],
	"jab_finta": ["La", 0.5, -1.0],
	"jab_vertical": ["La", 0.31, -1.0],
	"jab_ombro": ["La", 0.35, -1.0],
	"direto_esquiva": ["Ra", 0.47, -1.0],
	"direto_troca": ["La", 0.51, -1.0],
	"direto_plexo": ["Ra", 0.42, -1.0],
	"overhand_passo": ["Ra", 0.52, -1.0],
	"gancho_pivo": ["La", 0.41, 1.0],
	"gancho_ombro": ["Ra", 0.43, 1.0],
	"uppercut_intercepta": ["Ra", 0.38, 1.0],
	"uppercut_curto": ["La", 0.33, 1.0],
	"cruzado_finta": ["La", 0.54, 1.0],
	"chute_baixo_passo": ["Rl", 0.45, 1.0],
	"chute_baixo_externo": ["Rl", 0.43, 1.0],
	"chute_panturrilha_troca": ["Ll", 0.48, 1.0],
	"chute_frontal_passo": ["Ll", 0.46, -1.0],
	"chute_frontal_troca": ["Rl", 0.5, -1.0],
	"chute_lateral_tras": ["Rl", 0.53, -1.0],
	"chute_medio_troca": ["Ll", 0.49, 1.0],
	"chute_medio_pivo": ["Rl", 0.47, 1.0],
	"chute_alto_passo": ["Rl", 0.56, 1.0],
	"chute_pergunta_frente": ["Ll", 0.58, 1.0],
	"joelhada_entrada": ["Lk", 0.44, 1.0],
	"joelhada_tras": ["Rk", 0.41, 1.0],
	"joelhada_coxa_interna": ["Rk", 0.36, 1.0],
	"cotovelada_cruzada": ["Re", 0.42, -1.0],
	"cotovelada_subida": ["Le", 0.37, -1.0],
	"cotovelada_corte": ["Le", 0.46, -1.0],
	"jab_peito": ["La", 0.34, -1.0],
	"jab_angulo": ["La", 0.37, -1.0],
	"direto_alto": ["Ra", 0.43, -1.0],
	"direto_baixo": ["Ra", 0.41, -1.0],
	"gancho_retorno": ["La", 0.38, 1.0],
	"gancho_interno": ["Ra", 0.34, 1.0],
	"uppercut_saida": ["Ra", 0.36, 1.0],
	"uppercut_costela": ["La", 0.35, 1.0],
	"cruzado_salto": ["La", 0.45, 1.0],
	"chute_baixo_dentro": ["Ll", 0.37, 1.0],
	"chute_panturrilha_frente": ["Ll", 0.39, 1.0],
	"chute_joelho_falso": ["Rl", 0.52, 1.0],
	"chute_costela": ["Rl", 0.45, 1.0],
	"chute_pontape": ["Ll", 0.36, 1.0],
	"chute_alto_troca": ["Ll", 0.51, 1.0],
	"joelhada_coxa_frente": ["Lk", 0.34, 1.0],
	"joelhada_lateral": ["Rk", 0.42, 1.0],
	"cotovelada_interna": ["Le", 0.36, -1.0],
	"cotovelada_recuo": ["Re", 0.4, -1.0],
	"soco_cintura": ["La", 0.32, 1.0],
	"jab_recuo": ["La", 0.32, -1.0],
	"direto_passo": ["Ra", 0.46, -1.0],
	"gancho_longo": ["La", 0.42, 1.0],
	"cruzado_corpo": ["Ra", 0.43, 1.0],
	"overhand_frente": ["La", 0.45, -1.0],
	"chute_lateral_passo": ["Ll", 0.49, -1.0],
	"chute_redondo_frente": ["Ll", 0.43, 1.0],
	"chute_baixo_recuo": ["Rl", 0.38, 1.0],
	"joelhada_diagonal": ["Lk", 0.41, 1.0],
	"cotovelada_volta": ["Re", 0.39, -1.0],
	"jab_encontro": ["La", 0.33, -1.0],
	"direto_cruzado": ["Ra", 0.44, -1.0],
	"gancho_pa": ["La", 0.42, 1.0],
	"chute_baixo_troca": ["Ll", 0.45, 1.0],
	"chute_lateral_alto": ["Ll", 0.51, -1.0],
	"chute_chicote": ["Ll", 0.37, -1.0],
	"joelhada_longa": ["Rk", 0.45, 1.0],
	"cotovelada_passo": ["Le", 0.4, -1.0],
	"jab_plexo": ["La", 0.38, -1.0],
	"direto_recuo": ["Ra", 0.4, -1.0],
	"gancho_costela": ["Ra", 0.41, 1.0],
	"uppercut_corpo": ["La", 0.39, 1.0],
	"cruzado_pivo": ["La", 0.43, 1.0],
	"chute_diagonal": ["Rl", 0.46, 1.0],
	"chute_curto": ["Rl", 0.36, 1.0],
	"chute_escora": ["Ll", 0.44, -1.0],
	"joelhada_curta": ["Lk", 0.34, 1.0],
	"cotovelada_horizontal": ["Re", 0.39, -1.0],
	"jab_passo": ["La", 0.39, -1.0],
	"jab_ascendente": ["La", 0.36, -1.0],
	"direto_corpo": ["Ra", 0.41, -1.0],
	"gancho_figado": ["La", 0.43, 1.0],
	"uppercut_frente": ["La", 0.41, -1.0],
	"cruzado_saida": ["La", 0.39, 1.0],
	"soco_curto": ["Ra", 0.34, -1.0],
	"chute_baixo_frente": ["Ll", 0.4, 1.0],
	"chute_frontal_tras": ["Rl", 0.46, 1.0],
	"chute_alto_frente": ["Ll", 0.44, 1.0],
	"chute_lateral_perna": ["Ll", 0.43, 1.0],
	"chute_crescente": ["Rl", 0.49, 1.0],
	"cotovelada_diagonal": ["Re", 0.43, -1.0],
	"cotovelada_curta": ["Le", 0.35, 1.0],
	"joelhada_curva": ["Rk", 0.44, 1.0],
	"joelhada_frente": ["Lk", 0.38, 1.0],
	"jab": ["La", 0.36, -1.0], "direto": ["Ra", 0.4, -1.0], "gancho": ["La", 0.42, 1.0], "uppercut": ["Ra", 0.42, -1.0], "overhand": ["Ra", 0.45, 1.0],
	"backfist": ["La", 0.44, 1.0], "superman": ["Ra", 0.44, -1.0], "cotovelada": ["Le", 0.4, 1.0],
	"joelhada": ["Rk", 0.42, 1.0], "joelhada_voadora": ["Rk", 0.44, 1.0],
	"chute_baixo": ["Rl", 0.42, 1.0], "chute_panturrilha": ["Rl", 0.42, 1.0], "chute_corpo": ["Rl", 0.42, 1.0], "chute_alto": ["Rl", 0.44, 1.0],
	"chute_frontal": ["Ll", 0.44, 1.0], "chute_obliquo": ["Ll", 0.44, 1.0], "chute_giratorio": ["Rl", 0.46, 1.0], "chute_rodado": ["Rl", 0.46, 1.0],
	"chute_lateral": ["Ll", 0.44, 1.0], "chute_machado": ["Rl", 0.46, 1.0], "cotovelada_giratoria": ["Re", 0.46, -1.0],
	"gancho_tras": ["Ra", 0.44, 1.0], "chute_troca": ["Ll", 0.44, 1.0], "chute_frontal_rosto": ["Ll", 0.44, 1.0],
	"chute_pergunta": ["Rl", 0.46, 1.0], "chute_interno": ["Ll", 0.42, 1.0], "cotovelada_ascendente": ["Re", 0.4, -1.0],
	"joelhada_coxa": ["Rk", 0.42, 1.0], "chute_meia_lua": ["Rl", 0.46, 1.0], "chute_voador": ["Rl", 0.46, 1.0],
	"chute_gancho": ["Ll", 0.46, 1.0], "cotovelada_descendente": ["Re", 0.42, -1.0], "palmada": ["Ra", 0.4, -1.0],
}
## Quedas, quadro a quadro. Double leg: o nível desce, o joelho da frente vai à lona no passo de
## penetração, a cabeça encosta no peito, os braços fecham atrás dos joelhos e as pernas empurram.
const TD_KIND := {"duas_pernas": "double", "baiana": "double", "corpo": "slam", "levantamento": "slam", "suplex": "slam", "single": "single",
	"single_baixa": "single", "ankle_pick": "single", "quadril": "throw", "seoi": "throw", "uchi_mata": "throw", "harai": "throw",
	"pegada_cinto": "slam", "trip": "reap"}
const TD_DOUBLE_A := [[0.0, {}], [0.12, {"crouch": 0.55, "torso": 28.0, "head": -6.0, "La_s": 62.0, "La_e": 95.0, "Ra_s": 56.0, "Ra_e": 105.0}],
	[0.3, {"crouch": 0.95, "torso": 50.0, "head": -16.0, "Ll_h": 72.0, "Ll_k": 138.0, "Rl_h": -52.0, "Rl_k": 28.0, "na_s": 88.0, "na_e": 18.0, "fa_s": 82.0, "fa_e": 24.0}],
	[0.48, {"crouch": 0.75, "torso": 64.0, "head": -22.0, "Ll_h": 52.0, "Ll_k": 100.0, "Rl_h": -64.0, "Rl_k": 8.0, "na_s": 84.0, "na_e": 30.0, "fa_s": 80.0, "fa_e": 34.0, "x": 0.5}],
	[1.0, {"crouch": 0.75, "torso": 64.0, "x": 0.5}]]
const TD_DOUBLE_D := [[0.0, {}], [0.2, {"torso": 14.0, "head": 14.0, "crouch": 0.22, "x": -0.16}],
	[0.32, {"torso": 26.0, "head": 18.0, "crouch": 0.34, "x": -0.34, "spine": 8.0}],
	[0.42, {"torso": 6.0, "head": 16.0, "rot": 30.0, "y": 0.10, "spine": 14.0, "nl_h": 34.0, "nl_k": 34.0, "fl_h": 14.0, "fl_k": 46.0}],
	[0.5, {"torso": 2.0, "head": 26.0, "rot": 70.0, "y": 0.10, "spine": 14.0, "nl_h": 72.0, "nl_k": 48.0, "fl_h": 50.0, "fl_k": 66.0}],
	[1.0, {"rot": 72.0}]]
## Tranca na cintura que vira projeção: ele cola o quadril, senta embaixo, arranca o outro do chão
## com as costas e a perna, gira o corpo dele no ar e desce junto.
const TD_SLAM_A := [[0.0, {}], [0.14, {"crouch": 0.5, "torso": 24.0, "head": 10.0}],
	[0.24, {"crouch": 0.78, "torso": 20.0, "head": -6.0, "spine": 10.0, "x": 0.1}],
	[0.36, {"crouch": 0.06, "torso": -16.0, "head": -10.0, "spine": -14.0, "x": 0.18}],
	[0.44, {"crouch": 0.16, "torso": 8.0, "head": 6.0, "spine": 0.0, "tw": 16.0, "x": 0.3}],
	[0.5, {"crouch": 0.62, "torso": 46.0, "head": 14.0, "tw": 10.0, "x": 0.45}],
	[1.0, {"crouch": 0.62, "torso": 46.0, "x": 0.45}]]
const TD_SLAM_D := [[0.0, {}], [0.14, {"torso": 10.0, "head": 10.0, "crouch": 0.2}],
	[0.24, {"torso": 16.0, "head": 16.0, "crouch": 0.34, "x": -0.1}],
	[0.36, {"torso": 4.0, "head": 20.0, "y": 1.25, "rot": 14.0, "nl_h": 34.0, "nl_k": 62.0, "fl_h": 12.0, "fl_k": 74.0}],
	[0.44, {"torso": -4.0, "head": 24.0, "y": 1.55, "rot": 62.0, "nl_h": 62.0, "nl_k": 50.0, "fl_h": 38.0, "fl_k": 70.0}],
	[0.5, {"torso": 0.0, "head": 28.0, "y": 1.0, "rot": 84.0, "nl_h": 78.0, "nl_k": 52.0, "fl_h": 56.0, "fl_k": 66.0}],
	[1.0, {"rot": 84.0}]]
## Single leg: entra baixo, abraça a perna da frente do outro, levanta a perna até o peito e
## quem ficou num pé só pula até cair.
const TD_SINGLE_A := [[0.0, {}], [0.12, {"crouch": 0.5, "torso": 26.0, "head": -6.0}],
	[0.3, {"crouch": 0.75, "torso": 42.0, "head": -12.0, "Ll_h": 50.0, "Ll_k": 95.0, "Rl_h": -38.0, "Rl_k": 30.0, "na_s": 72.0, "na_e": 55.0, "fa_s": 66.0, "fa_e": 70.0}],
	[0.46, {"crouch": 0.32, "torso": 18.0, "head": -4.0, "na_s": 82.0, "na_e": 95.0, "fa_s": 76.0, "fa_e": 100.0, "Ll_h": 26.0, "Ll_k": 30.0, "x": 0.4}],
	[1.0, {"crouch": 0.32, "torso": 18.0}]]
const TD_SINGLE_D := [[0.0, {}], [0.26, {"Ll_h": 40.0, "Ll_k": 50.0}],
	[0.38, {"Ll_h": 88.0, "Ll_k": 40.0, "Rl_h": -6.0, "Rl_k": 6.0, "torso": 8.0, "crouch": 0.16, "head": 14.0}],
	[0.5, {"Ll_h": 100.0, "Ll_k": 30.0, "Rl_h": 30.0, "Rl_k": 44.0, "torso": -4.0, "spine": 12.0, "rot": 55.0, "y": 0.08, "head": 24.0}],
	[1.0, {"rot": 60.0}]]
## Queda que não entra (1.52.1): ele entra baixo e abraça as coxas; o outro joga as pernas para
## trás e desce o quadril em cima dos ombros dele, o peito por cima das costas. Quem entrou acaba de
## joelhos, de cabeça baixa, segurando o quadril do outro; no fim os dois se soltam e levantam.
## Antes os dois esticavam os braços para a frente no ar e os corpos se atravessavam.
const SPRAWL_A := [[0.0, {}], [0.12, {"crouch": 0.5, "torso": 28.0, "head": -6.0}],
	[0.28, {"crouch": 0.85, "torso": 50.0, "head": -14.0, "Ll_h": 70.0, "Ll_k": 130.0, "Rl_h": -50.0, "Rl_k": 30.0, "x": 0.2}],
	[0.44, {"crouch": 0.35, "torso": 74.0, "head": 12.0, "Ll_h": 18.0, "Ll_k": 96.0, "Rl_h": 6.0, "Rl_k": 104.0, "x": 0.3}],
	[0.74, {"crouch": 0.35, "torso": 70.0, "head": 8.0, "Ll_h": 22.0, "Ll_k": 92.0, "Rl_h": 8.0, "Rl_k": 100.0, "x": 0.2}],
	[1.0, {}]]
const SPRAWL_D := [[0.0, {}], [0.2, {"torso": 12.0, "crouch": 0.15, "head": 6.0}],
	[0.34, {"torso": 52.0, "crouch": 0.1, "head": 12.0, "Ll_h": -26.0, "Ll_k": 22.0, "Rl_h": -42.0, "Rl_k": 14.0, "x": -0.7}],
	[0.46, {"torso": 70.0, "crouch": 0.0, "head": 6.0, "Ll_h": -48.0, "Ll_k": 8.0, "Rl_h": -60.0, "Rl_k": 4.0, "x": -1.1}],
	[0.74, {"torso": 66.0, "crouch": 0.0, "head": 2.0, "Ll_h": -44.0, "Ll_k": 10.0, "Rl_h": -56.0, "Rl_k": 6.0, "x": -1.0}],
	[1.0, {}]]
## Com as costas na grade não dá para jogar as pernas para trás: ele fica em pé, quadril encostado
## na tela, por cima da cabeça de quem entrou, e quem entrou continua empurrando com o joelho na lona.
const SPRAWL_FENCE_A := [[0.0, {}], [0.12, {"crouch": 0.5, "torso": 28.0, "head": -6.0}],
	[0.3, {"crouch": 0.8, "torso": 48.0, "head": -10.0, "Ll_h": 66.0, "Ll_k": 124.0, "Rl_h": -48.0, "Rl_k": 28.0, "x": 0.25}],
	[0.74, {"crouch": 0.75, "torso": 54.0, "head": 2.0, "Ll_h": 60.0, "Ll_k": 118.0, "Rl_h": -44.0, "Rl_k": 30.0, "x": 0.3}],
	[1.0, {}]]
const SPRAWL_FENCE_D := [[0.0, {}], [0.2, {"torso": 10.0, "crouch": 0.2, "head": 6.0}],
	[0.36, {"torso": 36.0, "crouch": 0.3, "head": 16.0, "Ll_h": -10.0, "Ll_k": 16.0, "Rl_h": -22.0, "Rl_k": 12.0, "x": -0.25}],
	[0.74, {"torso": 32.0, "crouch": 0.28, "head": 12.0, "Ll_h": -8.0, "Ll_k": 14.0, "Rl_h": -20.0, "Rl_k": 10.0, "x": -0.25}],
	[1.0, {}]]
## Arremesso que não entra: ele pega na gola e no braço e gira para dentro, o outro desce o quadril
## para trás e empurra as costas dele; ele desfaz o giro e os dois se soltam.
const THROW_FAIL_A := [[0.0, {}], [0.18, {"torso": 12.0, "crouch": 0.2}],
	[0.36, {"torso": 22.0, "crouch": 0.45, "tw": 34.0, "head": 6.0, "x": 0.45}],
	[0.6, {"torso": 16.0, "crouch": 0.35, "tw": 18.0, "x": 0.2}],
	[1.0, {}]]
const THROW_FAIL_D := [[0.0, {}], [0.28, {"torso": 10.0, "crouch": 0.2}],
	[0.42, {"torso": 28.0, "crouch": 0.5, "head": 10.0, "x": -0.45}],
	[0.7, {"torso": 20.0, "crouch": 0.4, "head": 6.0, "x": -0.3}],
	[1.0, {}]]
## Pegada de cintura defendida: um entra por baixo e força para cima, o outro senta o quadril.
const LOCK_FAIL_A := [[0.0, {}], [0.2, {"torso": 22.0, "crouch": 0.4, "head": 4.0, "x": 0.2}],
	[0.38, {"torso": 10.0, "crouch": 0.16, "head": -6.0, "x": 0.35, "tw": 14.0}],
	[0.56, {"torso": 24.0, "crouch": 0.36, "head": 4.0, "x": 0.25, "tw": -8.0}],
	[1.0, {}]]
const LOCK_FAIL_D := [[0.0, {}], [0.22, {"torso": 14.0, "crouch": 0.24, "head": 4.0}],
	[0.4, {"torso": 34.0, "crouch": 0.46, "head": 10.0, "x": -0.5}],
	[0.62, {"torso": 28.0, "crouch": 0.38, "head": 8.0, "x": -0.35}],
	[1.0, {}]]
## Calço por fora (o-soto-gari, o "trip" do MMA): de frente para o outro, uma mão no peito e a
## outra na nuca, a perna da frente passa por fora da perna dele e varre para trás enquanto o
## tronco empurra; quem leva cai de costas, a perna varrida subindo.
const TD_REAP_A := [[0.0, {}], [0.14, {"La_s": 96.0, "La_e": 34.0, "Ra_s": 88.0, "Ra_e": 60.0, "torso": 12.0, "crouch": 0.12}],
	[0.28, {"crouch": 0.18, "torso": 16.0, "head": 6.0, "Ll_h": 55.0, "Ll_k": 50.0, "Rl_h": -18.0, "Rl_k": 20.0, "La_s": 100.0, "La_e": 20.0, "Ra_s": 84.0, "Ra_e": 70.0, "tw": 14.0, "x": 0.2}],
	[0.4, {"crouch": 0.22, "torso": 34.0, "head": 10.0, "Ll_h": -38.0, "Ll_k": 14.0, "Rl_h": 12.0, "Rl_k": 24.0, "La_s": 108.0, "La_e": 8.0, "Ra_s": 74.0, "Ra_e": 60.0, "tw": 20.0, "x": 0.5}],
	[0.5, {"crouch": 0.45, "torso": 48.0, "head": 14.0, "Ll_h": 12.0, "Ll_k": 60.0, "Rl_h": -30.0, "Rl_k": 30.0, "La_s": 90.0, "La_e": 30.0, "x": 0.7}],
	[1.0, {"crouch": 0.45, "torso": 48.0, "x": 0.7}]]
const TD_REAP_D := [[0.0, {}], [0.16, {"La_s": 90.0, "La_e": 50.0, "Ra_s": 80.0, "Ra_e": 60.0}],
	[0.32, {"torso": -10.0, "head": 8.0, "Ll_h": 30.0, "Ll_k": 10.0, "Rl_h": -10.0, "Rl_k": 30.0, "na_s": 110.0, "na_e": 40.0, "fa_s": 100.0, "fa_e": 50.0}],
	[0.42, {"torso": -26.0, "head": 20.0, "rot": 36.0, "y": 0.05, "Ll_h": 70.0, "Ll_k": 10.0, "Rl_h": 20.0, "Rl_k": 30.0, "na_s": 118.0, "na_e": 40.0, "fa_s": 108.0, "fa_e": 50.0}],
	[0.5, {"torso": -10.0, "head": 26.0, "rot": 76.0, "y": 0.1, "Ll_h": 80.0, "Ll_k": 20.0, "Rl_h": 60.0, "Rl_k": 40.0, "na_s": 124.0, "na_e": 50.0, "fa_s": 112.0, "fa_e": 60.0}],
	[1.0, {"rot": 76.0}]]
## Projeções de judô. A mão da nuca puxa para baixo, a da manga abre o braço e o quadril entra
## atravessado, abaixo do quadril do outro. No uchi mata e no harai a perna sobe varrendo a coxa
## dele, no seoi ele senta embaixo e carrega nas costas. O outro sai do chão pelas pernas e cai de
## costas, sem corte: o corpo faz o arco inteiro.
const TD_THROW_A := {
	"quadril": [[0.0, {}], [0.14, {"torso": 14.0, "crouch": 0.24, "head": 6.0, "tw": -10.0}],
		[0.28, {"crouch": 0.72, "torso": 10.0, "head": -4.0, "tw": 46.0, "spine": 6.0, "x": 0.2}],
		[0.4, {"crouch": 0.12, "torso": 30.0, "head": 8.0, "tw": 66.0, "spine": 12.0, "x": 0.34}],
		[0.5, {"crouch": 0.5, "torso": 52.0, "head": 16.0, "tw": 40.0, "x": 0.5}],
		[1.0, {"torso": 52.0, "crouch": 0.5, "x": 0.5}]],
	"seoi": [[0.0, {}], [0.14, {"torso": 14.0, "crouch": 0.3, "head": 6.0, "tw": -10.0}],
		[0.29, {"crouch": 1.0, "torso": 26.0, "head": 4.0, "tw": 58.0, "spine": 12.0, "x": 0.36, "Ll_h": 78.0, "Ll_k": 118.0, "Rl_h": -14.0, "Rl_k": 96.0}],
		[0.4, {"crouch": 0.34, "torso": 40.0, "head": 14.0, "tw": 74.0, "spine": 18.0, "x": 0.44}],
		[0.5, {"crouch": 0.62, "torso": 58.0, "head": 20.0, "tw": 40.0, "x": 0.5}],
		[1.0, {"torso": 58.0, "crouch": 0.62, "x": 0.5}]],
	"uchi_mata": [[0.0, {}], [0.14, {"torso": 14.0, "crouch": 0.2, "head": 6.0, "tw": -10.0}],
		[0.28, {"crouch": 0.42, "torso": 12.0, "head": 4.0, "tw": 40.0, "Rl_h": -24.0, "Rl_k": 42.0, "Ll_h": 18.0, "Ll_k": 24.0, "x": 0.2}],
		[0.4, {"crouch": 0.1, "torso": -4.0, "head": 14.0, "tw": 64.0, "Rl_h": 78.0, "Rl_k": 12.0, "Ll_h": 2.0, "Ll_k": 14.0, "x": 0.3}],
		[0.5, {"crouch": 0.36, "torso": 40.0, "head": 18.0, "tw": 44.0, "Rl_h": 62.0, "Rl_k": 44.0, "Ll_h": 4.0, "Ll_k": 26.0, "x": 0.5}],
		[1.0, {"torso": 40.0, "crouch": 0.36, "x": 0.5}]],
}
const TD_THROW_D := [[0.0, {}], [0.14, {"torso": 8.0, "crouch": 0.14, "head": 6.0}],
	[0.28, {"torso": 24.0, "head": 18.0, "crouch": 0.1, "x": 0.12}],
	[0.4, {"torso": 10.0, "head": 20.0, "y": 1.15, "rot": 34.0, "nl_h": 72.0, "nl_k": 24.0, "fl_h": 50.0, "fl_k": 40.0}],
	[0.46, {"torso": 0.0, "head": 26.0, "y": 1.35, "rot": 74.0, "nl_h": 92.0, "nl_k": 18.0, "fl_h": 74.0, "fl_k": 34.0}],
	[0.5, {"torso": 0.0, "head": 28.0, "y": 1.1, "rot": 88.0, "nl_h": 90.0, "nl_k": 30.0, "fl_h": 74.0, "fl_k": 48.0}],
	[1.0, {"rot": 88.0}]]


## Quem vem do karatê e do taekwondo dobra o joelho bem alto antes de soltar o chute (e bate com o
## peito do pé, menos girado); o soco sai de mais longe, num avanço explosivo.
const KARATE_KICK := {"Rl_h": 92.0, "Rl_k": 112.0, "tw": 30.0, "torso": -8.0, "Ra_s": 30.0, "Ra_e": 100.0, "La_s": 60.0, "La_e": 125.0}


## Mola de cada junta: [frequência parado, frequência no lance, amortecimento]. Braço e cabeça passam
## do ponto e voltam (chicote); tronco e perna pesam.
# Graus por segundo, no referencial do atleta. A IK ainda pode acertar o ponto de contato.
const JOINT_SPEED := {
	"na_s": 980.0, "fa_s": 980.0, "na_e": 1240.0, "fa_e": 1240.0,
	"nl_h": 810.0, "fl_h": 810.0, "nl_k": 1130.0, "fl_k": 1130.0,
}
const SPRING := {
	"spine": [13.0, 29.0, 0.72], "rib": [10.0, 27.0, 0.80],
	"nl_pivot": [15.0, 34.0, 0.92], "fl_pivot": [15.0, 34.0, 0.92],
	"hair_lag": [10.0, 13.0, 0.46],
	"x": [12.0, 26.0, 0.9], "y": [20.0, 32.0, 1.0], "crouch": [12.0, 24.0, 0.8], "sit": [16.0, 16.0, 1.0], "rot": [11.0, 15.0, 0.85],
	"torso": [11.0, 25.0, 0.7], "head": [13.0, 23.0, 0.48], "tw": [12.0, 32.0, 0.8],
	"na_s": [13.0, 50.0, 0.68], "na_e": [14.0, 56.0, 0.62], "fa_s": [13.0, 50.0, 0.68], "fa_e": [14.0, 56.0, 0.62],
	"nl_h": [13.0, 40.0, 0.8], "nl_k": [14.0, 44.0, 0.75], "fl_h": [13.0, 40.0, 0.8], "fl_k": [14.0, 44.0, 0.75],
}
## Socos que mudam de jeito pela escola (`_moves_for`) e as escolas de agarre.
const PUNCHES := ["jab_finta", "jab_vertical", "jab_ombro", "direto_esquiva", "direto_troca",
	"jab_corpo_passo", "direto_desvio", "gancho_gazela", "uppercut_circular", "overhand_curto",
	"direto_plexo", "overhand_passo", "gancho_pivo", "gancho_ombro", "uppercut_intercepta",
	"uppercut_curto", "cruzado_finta",
	"jab_peito", "jab_angulo", "direto_alto", "direto_baixo", "gancho_retorno", "gancho_interno", "uppercut_saida", "uppercut_costela", "cruzado_salto", "soco_cintura",
	"jab_recuo", "direto_passo", "gancho_longo", "cruzado_corpo", "overhand_frente", "jab", "direto", "gancho", "gancho_tras", "uppercut", "overhand"]
const GRAPPLER_FAMS := ["wrestler", "greco", "sambo", "judo", "bjj", "sumo"]
## Golpes em que a perna sai da lona (o pé deixa de ficar plantado).
## Fase do golpe em que o outro já pode responder: a mão ainda volta, a perna já desce.
const TRADE_HAND := 0.68
const TRADE_KICK := 0.84
const LEG_FREE := ["chute_baixo_passo", "chute_baixo_externo", "chute_panturrilha_troca", "chute_frontal_passo", "chute_frontal_troca",
	"chute_panturrilha_interno", "chute_baixo_resposta", "chute_frontal_salto", "chute_alto_chicote", "chute_medio_saida", "joelhada_puxada",
	"chute_lateral_tras", "chute_medio_troca", "chute_medio_pivo", "chute_alto_passo", "chute_pergunta_frente",
	"joelhada_entrada", "joelhada_tras", "joelhada_coxa_interna",
	"chute_baixo_dentro", "chute_panturrilha_frente", "chute_joelho_falso", "chute_costela", "chute_pontape", "chute_alto_troca", "joelhada_coxa_frente", "joelhada_lateral",
	"chute_lateral_passo", "chute_redondo_frente", "chute_baixo_recuo", "joelhada_diagonal", "chute_baixo_troca", "chute_lateral_alto", "chute_chicote", "joelhada_longa", "chute_diagonal", "chute_curto", "chute_escora", "joelhada_curta", "chute_baixo_frente", "chute_frontal_tras", "chute_alto_frente", "chute_lateral_perna", "chute_crescente", "joelhada_curva", "joelhada_frente",
	"chute_baixo", "chute_corpo", "chute_alto", "chute_frontal", "chute_panturrilha", "chute_obliquo", "joelhada", "joelhada_voadora",
	"chute_giratorio", "chute_rodado", "superman", "chute_lateral", "chute_machado", "chute_troca", "chute_frontal_rosto",
	"chute_pergunta", "chute_interno", "joelhada_coxa", "chute_meia_lua", "chute_voador", "chute_gancho"]

var rigs: Array = []
## Velocidade de cada junta (mola) e o empurrão que o golpe dá no corpo inteiro.
## Como o nocauteado cai (0 de costas, 1 de cara, 2 desaba sentado, 3 duro, 4 fica em pé coberto
## e o árbitro abraça, 5 ajoelhado segurando a costela, 6 sentado segurando a perna) e há quanto
## tempo acabou.
var _ko_kind := 0
const Ragdoll := preload("res://scripts/ui/fight2d/ragdoll.gd")
const HitReaction := preload("res://scripts/ui/fight2d/hit_reaction.gd")
## O que o corpo de cada um ainda está cedendo ao último golpe.
var _yield: Array = [HitReaction.new(), HitReaction.new()]
## Há um único corpo por queda. Os contatos sonoros são consumidos
## uma vez, mesmo que a câmera peça a pose várias vezes no quadro.
var _fall := {}
## O árbitro ajoelhado ao lado de quem caiu (0 em pé, 1 ajoelhado).
var _ref_kneel := 0.0
# Pressão observada e alvo horizontal, nas mesmas unidades da lona.
var _ref_alert := Vector2.ZERO
var _ref_speed := 0.0
## Cena do fim que o motor mandou: golpes que ainda entram antes de o árbitro chegar, se quem
## venceu já sai andando e como a finalização acabou ("tap" bateu, "sleep" apagou, "break" lesão).
var _follow := 0
var _follow_hit := 0
## Golpes que ainda cabem até o árbitro chegar, quando é o jogador quem decide bater mais (0: não é ele). `_blows` guarda a
## hora de cada um e `_leap`, a hora em que ele foi para cima.
const HUNT_LEAST := 3
const HUNT_MOST := 4
## Quanto o árbitro ainda observa quem caiu antes de encerrar, se ninguém for para cima.
const HUNT_WAIT := 0.5
var _hunt := 0
var _blows: Array[float] = []
var _leap := 0.0
var _walk := false
var _fin_how := ""
## Quanto cada um está balançado agora (o motor manda em cada lance): pernas bambas, mãos caindo.
var rock := [0.0, 0.0]
## Relógio da gravação (segundos), o instante do fim (para o replay começar no golpe certo) e o
## melhor momento do round (o replay do intervalo): {score, at, until, frames}.
var _rec_clock := 0.0
var _ko_at := -1.0
## Relógio da gravação no último golpe que entrou (o replay do nocaute desacelera ali).
var _last_hit_at := -1.0
var _last_hit_beat := {}
var _last_fin := {}
var _best := {}
## Melhores momentos da luta: o maior lance de cada round, para passar antes da decisão.
var _reel: Array = []
var _round_now := 1
var _hl_pending := {}
## Sangue que pinga e empoça na lona (relógio de cada lutador) e na vista do chão.
var _drip_t := [0.0, 0.0]
var _last_target := ["", ""]
var _threw_at := [-10.0, -10.0]
var _range_beat := Vector2.ZERO
## Quanto da guarda gravada aparece em cada um agora.
var _sway_w := [0.0, 0.0]
var _sway_t := [0.0, 0.0]
var _read_at := [-10.0, -10.0]
var _pool_t := 0.0
var _last_k := ""
var _end_t := 0.0
var _pv := [{}, {}]
## Entrada para a troca (1.52.0): 0 = cada um na distância de estudo; 1 = quem ataca já entrou na
## distância do golpe (`_eng_gap`). Sobe rápido no golpe e desce devagar depois (a saída).
var _eng := 0.0
var _duel := DuelSpace.new()
var _response := RangeResponse.new()
## O que cada um sente e mostra entre um golpe e outro (`fight_acting.gd`).
var _acting := Acting.new()
var aid := CageAid.new()
## O humor da arquibancada: esquenta, entedia, vaia e comemora conforme a luta.
var mood := CrowdMood.new(self)
## O roteiro da comemoração de quem venceu (`cage_joy.gd`).
var joy := CageJoy.new()
var _joys: Array = ["bracos", "olha"]
var _joy_told := false
var _greet := GloveTouch.new()
## Na vista 3D, quem desenha diz onde o golpe encostou de verdade: (lado, golpe, zona) -> [ponto na pele, eixo do alvo].
var seen_hit := Callable()
var _seen_shift := Vector3.INF
var _seen_core := Vector3.INF ## centro da cabeça ou do tronco atingido, no mesmo quadro
var _eng_gap := 4.05
var _eng_share := 0.8
var _eng_side := 0
var _eng_hold := 0.0
## Finalização em cena: {"key", "a" (quem ataca), "lock", "s" (estado de chão), "sprawl"}. Fica
## guardada depois do encaixe, para o escape e a batida continuarem da mesma cena.
var _sub := {}
## Ordem do desenho pedida pela cena ([índice do lutador, camada]); vazia = a ordem normal.
var _sub_draw: Array = []
## Pegadas do quadro (SubScenes.apply_grabs) e a quem cada papel se refere.
var _grabs: Array = []
var _grab_who := {}
var _grab_e := 1.0
var _release_strength := 1.0
var _grab_p := 1.0
## Pose das molas antes das pegadas: as mãos presas são só do desenho, a mola segue a dela.
var _raw := [{}, {}]
var _last_grip := [{}, {}]
var _grip_side := [0.0, 0.0]
## Pegadas soltas do quadro, fora das cenas: {who, gr, e, w, direct}. As que não são "direct"
## entram e saem aos poucos (a mão solta e pega de novo, em vez de pular).
var _ik: Array = []
var _ikw := {}
## Ordem do desenho pedida pela posição de chão (como _sub_draw), quando não há finalização.
var _hold_draw: Array = []
## Apoio de corpo em corpo do quadro (ver SubScenes.support): quem, os apoios e o peso, que entra
## e sai aos poucos para o corpo não pular quando a posição muda.
var _sup := {}
var _sup_live := false
var _sup_w := 0.0
## O último lance foi pegar o pescoço na entrada de queda (a finalização continua dali).
var _headlock := false
var _push := [0.0, 0.0]
var _push_v := [0.0, 0.0]
var _impact_momentum := [0.0, 0.0]
var _last_contact := [{}, {}]
var _ground_hand := ["", ""]
var time_scale := 1.0
var stamina := [1.0, 1.0]
var _effort_target := [0.0, 0.0]
var _strain := [0.0, 0.0]
var _breath_phase := [0.0, 1.9]
var _rhythm_phase := [0.0, 0.0]
var st := {"pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
var _prev := {}
var _queue: Array = []
var _act: Dictionary = {}
## O motor informa os deslocamentos entre os lances. Guarda e esquiva
## entram progressivamente. A mesma pose alimenta o desenho, a captura e a fita.
var _direct: Dictionary = {}
var _direct_guard := Vector2.ZERO
var _low_guard := 0.0
var _slip_side := 0.0
var _cover_phase := Vector3.ZERO
var _follow_floor := false
var _pair_depth := Vector2.ZERO
var _direct_tell := Vector3.ZERO
# Intensidade no corpo, por ordem de apoio: sprawl, pressão e enquadramento.
var _direct_brace := Vector3.ZERO
const GROUND_COVER := {"na_s": 118.0, "na_e": 124.0, "fa_s": 108.0, "fa_e": 132.0}
var _cx := 0.0
var _cam := 0.0
var _azimuth := 0.0
## Onde a linha da luta está no octógono (só na vista 3D): `x` é o giro em volta do eixo vertical, em radianos, e `y` o
## quanto ela saiu do meio para o lado, em U. O palco continua desenhando os dois numa linha; quem gira embaixo deles é a
## lona, e os pés presos nela pedem passo. Com isto a dupla circula e ocupa o octógono em vez de ir e voltar num trilho.
var mat_turn := Vector2.ZERO
## Em volume, onde a dupla está de verdade na lona (x e z): a queda gravada leva os dois alguns passos para longe de onde o
## palco os pôs. O palco vai atrás, e com ele o árbitro e quem se levanta. `INF` sem chão em volume.
var mat_spot := Vector2.INF
## Em volume, a marca do árbitro na finalização: ao lado dos dois, onde alcança a pegada sem pisar em ninguém.
var ref_mark := Vector2.INF
var _mat_tape := Vector2.INF
var mat_cuts := 0
## O que a vista 3D sabe e o palco não: onde parou a cabeça de quem apagou, e se alguém ainda está se levantando da lona.
var laid_head := Vector3.INF
var laid_hip := Vector3.INF
## Onde quem venceu se ajoelha ao lado dele (`pounce_3d.gd`).
var laid_side := Vector3.INF
var mat_busy := false
var _circle_v := Vector2.ZERO
var _circle_goal := Vector2.ZERO
var _circle_left := 0.0
var _circle_n := 0
var _circle_pivot := 0.5
## Rapidez do giro, do passeio lento à volta de quem foge da pressão, em rad/s, e o limite de saída para o lado, em U.
const CIRCLE := Vector2(0.16, 0.61)
const CIRCLE_SIDE := 4.6
var _yaw_s := 0.0
var _yaw_c := 1.0
var _arc_depth := 0.0
## Eixo lateral da dupla na vista 3D: posição e velocidade.
var _axis := Vector2.ZERO
## Quanto o quadril de cada um está fora da base (pose `x`) na vista 3D: posição e velocidade.
var _root := [Vector2.ZERO, Vector2.ZERO]
var _cut_angle := Vector2.ZERO
var _lane_width := Vector2(1.58, 0.0)
var _stride_speed := [0.0, 0.0]
var _brake_load := [Vector2.ZERO, Vector2.ZERO]
var _side_speed := [0.0, 0.0]
## Avanço, giro para o lado da frente, apoio dianteiro e compressão.
## O primeiro acompanha o centro de massa, o segundo as clavículas.
var _balance := [Vector4.ZERO, Vector4.ZERO]
var _chest_follow := [Vector4.ZERO, Vector4.ZERO]
var _orbit_steps := [0.0, 0.0]
var _arc_speed := 0.0
var _angle_advantage := 0.0
var _escape_side := 0.0
var _escape_rate := 0.0
var _center_mix := 0.02
## 3.47: a dupla anda pelo octógono (quem pressiona leva o outro para trás,
## quem recua sai pelo lado e volta ao centro). Só o palco, em U.
var _roam := 0.0
## Na vista 3D do MMA o golpe corre um pouco mais que o resto da luta: 92% do tempo real, contra 82% do relógio.
const BLOW_PACE := 1.12
## Ida e volta entre as trocas (`_advance_dart`): quanto dura e a pausa entre uma e outra, em segundos.
const DART_S := 1.40
const DART_GAP := Vector2(1.7, 3.6)
var _dart := {}
var _dart_n := 0
var _dart_wait := 0.8
## Troca de base na luta assistida (`_advance_switch`): quem está na base trocada, quanto falta e quantas já foram.
var _switched := [false, false]
var _switch_wait := [0.0, 0.0]
var _switch_n := [0, 0]
var _fw_hold := [0.0, 0.0]
var _roam_v := 0.0
var _roam_goal := 0.0
var _roam_left := 0.0
var _roam_n := 0
var _cage_side := 1.0
var _plum := -1
var _tie_owner := -1
var _tie_edge := 0.0
## Empurrão e giro da dupla agarrada (`_drive_clinch`): sentido do empurrão, ângulo de agora e o próximo.
const TIE_TURN := 0.85
var _tie_push := 1.0
var _tie_turn := 0.0
var _tie_goal := 0.0
var _pin_edge := 0.0
var _grip := ""
var _forearms := [0.0, 0.0]
var _motion_cache := {}
var _schools := ["mma", "mma"]
var _floor_wear := PackedVector2Array()
var _fence_panels := {}
var _near_panels := {}
var _mat_segments := PackedVector2Array()
static var _link_tex: ImageTexture
static var _annuli := {}
static var _apron_face: FontVariation
static var RING_IDX := PackedInt32Array([0,1,8,1,9,8,1,2,9,2,10,9,2,3,10,3,11,10,3,4,11,4,12,11,
	4,5,12,5,13,12,5,6,13,6,14,13,6,7,14,7,15,14,7,0,15,0,8,15])
const PAD_SHADES := [0.0, 0.08, 0.16, 0.28, 0.53, 0.76, 0.94, 1.0]
const PAD_INK := [Color("#080b10"), Color("#2b3440"), Color("#40444b"), Color("#22252c"),
	Color("#13171c"), Color("#090d12"), Color("#08090d"), Color("#020408")]
static var PAD_IDX := PackedInt32Array([0,1,2,1,3,2,2,3,4,3,5,4,4,5,6,5,7,6,6,7,8,7,9,8,
	8,9,10,9,11,10,10,11,12,11,13,12,12,13,14,13,15,14])
var _between := false
var _ended := false
var _winner := -1
var _method := ""
var _shake := 0.0
var _slowmo := 0.0
var _fx: Array = []
var _caption := ""
var _caption_t := 0.0
var _time := 0.0
var _U := 20.0
var _ground := 100.0
var _org := Color("#C8102E")
## Logo oficial da organização (só as licenciadas): vermelho para a lona e o fundo claro,
## branco para as placas escuras e a marca d'água da transmissão.
var _mark: Texture2D = null
var _mark_w: Texture2D = null
var _league_art := ""
var _circle := false
## Circuito com emblema desenhado (ver OrgEmblems) e a segunda cor da casa.
const Desk = preload("res://scripts/systems/scale_desk.gd")
var _promoter_info := {}
var _org_key := ""
var _org2 := Color("#101216")
## Pacote da casa (OrgLook, 1.62.0): painel, filete, corte e letra dos gráficos de TV de toda
## organização; `_brand` é a marca colorida das ligas sem emblema próprio (promoções, séries,
## liga do presidente e liga rival) e `_brand_w`, a branca, para a lona e a marca d'água.
const BroadcastScore := preload("res://scripts/ui/fight2d/broadcast_score.gd")
const CompetitionTV := preload("res://scripts/ui/fight2d/competition_tv.gd")
var _broadcast := CompetitionTV.new()
var _look := {}
var _brand: Texture2D = null
var _brand_w: Texture2D = null
## Placas da grade e da lona (patrocínio, casa, site), a palavra impressa na lona e o nome da
## transmissão no replay. No Mundo real saem do site da casa (RealOrgs, 3.13.0).
const ADS := ["VÉRTICE", "IMPACTO", "GARRA"]
var _ads: Array = ADS.duplicate()
var _print_word := ""
var _tv_name := "CAGEPULSE TV"
## Logo real em cores para os gráficos de TV (Mundo real) e o da lona clara, com a tinta.
var _brand_tv: Texture2D = null
var _brand_mat: Texture2D = null
var _brand_mat_tint := Color.WHITE
## Gráficos de TV (TvGfx): a faixa da luta na apresentação e o resultado oficial com os cartões.
const VenueDesign := preload("res://scripts/ui/fight2d/venue_design.gd")
var building := VenueDesign.new()
var bout_info := {}:
	set(v):
		bout_info = v
		_select_venue()


func _select_venue() -> void:
	var info := bout_info.duplicate()
	info["league"] = _league_art
	building = VenueDesign.new(info, production, _ev)
	_bake_key = Vector2.ZERO

var result_info := {}
## Placar da transmissão: sobrenomes, etiqueta de ranking ("C",
## "4"), linha do cinturão, relógio e round. A tela da luta preenche (`set_scorebug`, `set_clock`).
var bug := {}
var _rng := RandomNumberGenerator.new()
## Árbitro: terceiro boneco, atrás da dupla.
var ref: Rig2D
## Marcas em coordenadas do piso, com velocidade de chegada e idade desde o toque.
var stains: Array = []
## Dois pés e dois apoios no solo por atleta. Só amostra quando há
## líquido móvel na lona, independentemente da câmera e da taxa de desenho.
var _canvas_pads := PackedVector2Array()
# Quatro pés independentes. Só o apoio no chão e a tinta que ainda
# não passou à lona são transitórios. As marcas viajam na gravação.
var _sole_load := Vector4.ZERO
var _sole_origin := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _canvas_step := 0.0
## Replay do nocaute: últimos quadros gravados e o replay em andamento.
var _hist: Array = []
var replay: Dictionary = {}
## Tudo o que a pausa pode rever: o replay controlado e os melhores momentos.
var tape := FightTape.new()
## A central já é uma repetição. Não repete cada KO em mais dois ângulos.
var archive_clip := false
## Fotos e chamadas do portal não disparam o som ou a vibração do combate.
var press_preview := false
var _archive_stances: Array = []
var _replayed := false
## Vinheta da transmissão (faixa com a marca da noite) que cobre o corte para o replay, a troca de
## tomada e a volta ao vivo.
const WIPE_S := 0.55


## A duração da vinheta: a do jogo ou a do pacote de transmissão. O corte seco não gasta tempo.
func wipe_s() -> float:
	var s := TvPackage.skin(_look.get("real", {}))
	return 0.05 if s.pick("vinheta", "") == "seco" else float(s.pick("vinheta_tempo", WIPE_S))
## Melhores momentos (intervalo e antes da decisão): pontuação mínima do lance (um golpe na
## cabeça com 30% de dano; o knockdown vale 10), segundos antes e depois do contato e a
## velocidade da tomada. Na 3.22 a tomada ficou quase no ritmo da luta: a câmera lenta funda
## fica só perto do contato (a rampa de `_play_replay`), e o bloco inteiro caiu de ~30 s para ~15 s.
const REEL_MIN := 1.2
const REEL_LEAD := 1.0
const REEL_TAIL := 0.85
const REEL_SPEED := 0.78
var _wipe := 0.0
## Tremor da câmera no golpe forte (deslocamento do quadro).
var _sh := Vector2.ZERO
## Câmera: zoom do quadro (alvo e valor suave), quanto o chão desce (fração da altura), o empurrão
## no golpe forte e a origem do quadro neste desenho.
var _vz := 1.0
var _vz_t := 1.0
var _vy := 0.0
var _vzd := 1.0
var _mat_follow := 0.0
var _mat_headroom := 0.0
var _vo := Vector2.ZERO
const REPLAY_MATTE := 0.07
var _replay_lens_key: Array = []
var _replay_lens_fit := Vector3.ZERO
var _punch := 0.0
## Tranco da câmera na direção do golpe (posição e velocidade, em U), volta como mola.
var _kick := 0.0
var _kick_v := 0.0
## Quem a câmera segue: -1 a dupla; 0 ou 1 um lutador só (apresentação).
var _focus := -1
var _intro_frame := -1
## Pausa de impacto (segundos que faltam), clarão do golpe forte e empolgação da torcida (0 a 1).
var _hitstop := 0.0
var _flash := 0.0
var _hype := 0.0
var _fan_energy := 0.0
var _replay_fans := Vector2.ZERO


## Não usa o relógio da GPU, para parar junto com a luta e seguir a câmera lenta.
func audience_cue() -> Vector2:
	if AppSettings.reduce_motion:
		return Vector2.ZERO
	return _replay_fans if in_replay() else Vector2(_rt, _fan_energy)


## Rastro do golpe: pontos {x, y (em U, a partir do chão), a, w, n (qual lance)}.
var _trail: Array = []
var _act_n := 0
## Passos: fase e velocidade de cada um.
var _step := [0.0, 0.0]
var _vel := [0.0, 0.0]
var _cap_age := 0.0
var _cap_big := false
var _cap_rule := false
## Segundos desde que o placar entrou no ar, para ele chegar e não piscar.
var score_age := 0.0
## Relógio de tela (não para na pausa de impacto) e o dos flashes da torcida.
var _rt := 0.0
## Apresentação do round 1 com as placas de nome (a tela desliga na vista 3D e no modo texto).
var intro := true
## 1.73: a caminhada de cada um até o octógono antes do locutor (ver Walkout). A tela da luta liga
## nas lutas que merecem (card principal, cinturão, a luta de quem joga).
var walkout := false
var _wk: Walkout = null
var _ev: FightEvent = null
## Texto embaixo da marca na vinheta da casa (no replay; vazio nos cortes da caminhada).
var wipe_text := "REPLAY"
## Anúncio do vencedor (segundos desde que começou, -1 = nenhum): os dois vêm ao centro, o árbitro
## segura os pulsos e levanta o braço de quem venceu; na luta de cinturão ele vem na cintura.
## Semana quente (provocação na coletiva): ver STARE_X_HOT.
var heated := false
var _ann := -1.0
## Quanto cada um ainda está além da distância de luta na saída do canto, e a velocidade da chegada.
var _away := 0.0
var _away_v := 0.0
## Quanto falta para cada um chegar, contado do corpo na tela (negativo: ninguém está saindo do canto). Ver `out_left`.
var _out := false
var _out_left := [-1.0, -1.0]
## 1 quando os dois já chegaram e a luta voltou a circular e a medir distância.
var _settled := 1.0
## Entrevista no octógono depois do anúncio (1.73, CageInterview): quem conduz, o corte de câmera
## na troca de quem fala, se a câmera está nela e a fala que o jogador já escolheu (lado → texto).
var _iv: CageInterview = null
var _iv_cut := false
var _iv_cam := false
var _iv_pick := {}
var _ann_on := false
var _ann_belt := false
var _belt_shots := {}
var _ann_caption := ""
var _ann_from := [0.0, 0.0]
var _ann_c := 0.0
var _ann_said := false
var _signature := 0
var _climb_start := 0.0
var _cele_side := 1.0
var _cele_origin := 0.0
var _cele_rhythm := 1.0
var _victory_end := 0.0
var _info: Array = []
## Nome que vai pintado na lona (a tela põe o do evento).
var logo := "CAGEPULSE MMA"
## Ringue com cordas (regras de ringue e asiáticas) em vez do octógono.
var ring := false
var boxing := false
## Round de boxe jogado no controle: os corpos andam no motor direto, como no MMA, e tudo em volta continua sendo ringue.
var gloved := false
var production := 1 # ginásio, arena, grande evento
var announcer: Rig2D
var doctor: Rig2D
var promoter: Rig2D
var _ref_lane := -1.0
var _record_tick := 0.0
var _history_seconds := 0.0
var _medical_side := -1
## Tempo oficial do fim: segundos de round já corridos, como o locutor lê. -1 sem luta encerrada.
var fin_at := -1.0
## Intervalo compartilhado pelos visores. Técnicos e o apoio em cada banco.
var coaches: Array = []
var _bt := 0.0
var _seated := [0.0, 0.0]
## Locutor oficial (pedido do dono, 09/12: "tipo o Bruce Buffer", mas personagem do jogo, com nome,
## rosto e bordão próprios): abre a apresentação no meio do octógono, de smoking, com o bordão
## "É NOITE DE LUTA!" e o giro, e depois anuncia cada lutador apontando para o canto dele.
const CeremonyDesk := preload("res://scripts/ui/fight2d/ceremony_desk.gd")
var program := CeremonyDesk.new()
const ANN_SEED := 731215
const LOC_S := 3.78
const TitlesTV := preload("res://scripts/ui/fight2d/arena_titles.gd")
const RingVoice := preload("res://scripts/ui/fight2d/ring_voice.gd")
const BoothGfx := preload("res://scripts/ui/fight2d/booth_graphics.gd")
const EssentialTV := preload("res://scripts/ui/fight2d/essential_tv.gd")
var ring_voice := RingVoice.new()
var _loc_t := 0.0
var _loc_said := 0
var _loc_cam := false
var _intro_said := 0
## Técnicos: nome e rosto do treinador da equipe (`Vida.head_coach`), sempre o mesmo de uma luta
## para a outra; no intervalo cada um fala com o seu lutador (legenda) quando a câmera vai ao canto.
var _coach_names := ["", ""]
## Ring girl do intervalo (pedido do dono, 09/12): depois que os dois sentam ela atravessa o
## octógono pela frente com a placa do próximo round no alto, para no meio virada para o público e
## sai pelo outro lado. A câmera fica nela por `GIRL_T` segundos; depois corta para os cantos.
const GIRL_T := 6.3
var girl: Rig2D = null
var _girl_n := 2
var _girl_live := false
var _girl_cam := false
## Números do round que a placa do canto mostra: golpes certos e quedas de cada um.
var _stat := [{"g": 0, "q": 0, "a": 0, "kd": 0, "h": 0, "c": 0, "p": 0}, {"g": 0, "q": 0, "a": 0, "kd": 0, "h": 0, "c": 0, "p": 0}]
var _stat_r := 1
var _snd_t := 0.0
## Som (1.56.0): limite de repetição por canal (o sopro não apaga o golpe, o passo não apaga nada),
## a fila do que toca depois (o sopro sai na extensão do golpe; o corpo chega na lona depois da
## queda) e um sorteio só do som (nunca o `_rng` do palco).
var _snd_ch := {}
var _snd_q: Array = []
var _snd_rng := RandomNumberGenerator.new()
var _ooh_t := 0.0
## Camadas da imagem (ver `_build_layers`) e onde a pintura da vez está desenhando.
var _ci: CanvasItem
var _quality_level := FightQuality.HIGH
var _lay_back: Control
var _lay_dof: ColorRect
var _lay_actors: Control
var _lay_rail: Control
var _lay_grade: ColorRect
var _standard_grade: ShaderMaterial
var _mat_grade: ShaderMaterial
## Diretor de TV: o plano da vez (0 aberto, 1 médio, 2 fechado, 3 pela grade), há quanto tempo
## está no ar e quanto deve durar. Troca em corte seco entre um lance e outro.
## Grade que balança quando alguém é jogado nela ou apanha encostado (amplitude e fase, em U).
var _fence_wob := 0.0
# Deslocamento e velocidade da malha em unidades do palco, um par por lado.
var _net_left := Vector2.ZERO
var _net_right := Vector2.ZERO
var _net_y := Vector2(3.7, 3.7)
## Centro da pressão no eixo de profundidade e deslocamento de cada
## corda (de baixo para cima). A velocidade fica só no palco ao vivo.
var _net_depth := Vector2.ZERO
var _cables: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _cable_speed: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _rope_ink := PackedColorArray()
var _light_a := Color("#80BFFF")
var _light_b := Color("#FFD898")
var _mat_face := Color("#E1E1DA")
var _mat_edge := Color("#818E9B")
var _pad_leather := Color("#182335")
var _paint_accent := Color("#CAD6DF")
var _belt_night := false
var _apron_pattern := 0
## Linhas da ficha técnica de cada um: cartel, idade, altura, envergadura e base.
var _scale_kg: Array = []
var _tape: Array = []
## 1.64.0, pacote de TV do UFC (UfcTv): os dois lutadores, o mundo, a bandeira emprestada para
## desenhar no próprio canvas, os retratos da ficha técnica e os números do round vindos do motor.
var _fgt: Array = []
var _temper := [Vector3.ZERO, Vector3.ZERO]
var _wld: GameWorld = null
var _flagp: FlagView = null
var _versus: VersusCard
## Onde os gráficos saíram no último quadro (o palco ou a camada por cima do 3D).
var _air: Node
var _rs_eng: Array = []
var _plan := 1
var _pan_speed := 0.0
var _wide_until := 0.0
var _track_speed := 0.0
var _track_speed_v := 0.0
var _pan_lead := 0.0
var _plan_t := 0.0
var _plan_len := 4.0


func setup(w: GameWorld, fa: Fighter, fb: Fighter, org_color: Color = Color("#C8102E")) -> void:
	_tv_world = w
	if _tv_faces != null:
		_tv_faces.queue_free()
		_tv_faces = null
	# Uma nova dupla pode aproveitar o palco. Nem o piso, nem o replay, nem
	# a fração de uma gota pertencem à próxima luta.
	stains.clear()
	_clear_supports()
	_drip_t.fill(0.0)
	_fx.clear()
	_trail.clear()
	_hist.clear()
	tape.clear()
	_history_seconds = 0.0
	_rec_clock = 0.0
	_record_tick = 0.0
	_replayed = false
	_best = {}
	_reel.clear()
	_hl_pending = {}
	replay = {}
	_direct = {}
	_ear = -1
	if w != null and w.is_user_fighter(fa) != w.is_user_fighter(fb):
		_ear = 0 if w.is_user_fighter(fa) else 1
	_low_guard = 0.0
	_slip_side = 0.0
	_cover_phase = Vector3.ZERO
	_pair_depth = Vector2.ZERO
	_follow_floor = false
	_archive_stances = []
	_direct_guard = Vector2.ZERO
	_direct_tell = Vector3.ZERO
	_direct_brace = Vector3.ZERO
	if boxing:
		ring = false
		boxing = false
	gloved = false
	_snd_rng.randomize()
	_net_left = Vector2.ZERO
	_net_right = Vector2.ZERO
	_net_y = Vector2(3.7, 3.7)
	_net_depth = Vector2.ZERO
	_cables.fill(Vector4.ZERO)
	_cable_speed.fill(Vector4.ZERO)
	_venue_colors({})
	_fence_wob = 0.0
	_lens_distance = CAM_D
	_lens_height = EYE_H
	_lens_focus = 0.0
	_azimuth = 0.0
	mat_turn = Vector2.ZERO
	_circle_v = Vector2.ZERO
	_reset_stride()
	_eng = 0.0
	_eng_hold = 0.0
	_schools = [fa.base, fb.base]
	# Retrato já lido entra nesta luta; o que falta fica pronto para a próxima.
	HumanPortrait.ensure(fa, w)
	HumanPortrait.ensure(fb, w)
	rigs = [Rig2D.from_fighter(w, fa, 1.0), Rig2D.from_fighter(w, fb, -1.0)]
	for i in 2:
		var r: Rig2D = rigs[i]
		r.corner = UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
	# O campeão conserva o conjunto de título em qualquer corner. Se as cores
	# coincidirem, quem desafia usa o uniforme reserva só durante a luta.
	var alternate := 0 if (rigs[1] as Rig2D).kit_title else 1
	var c0: Color = (rigs[1 - alternate] as Rig2D).shorts
	var r1: Rig2D = rigs[alternate]
	var near := func(a: Color, b: Color) -> bool: return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.3
	if near.call(c0, r1.shorts):
		var sw := r1.shorts
		r1.shorts = r1.trim
		r1.trim = sw
		if near.call(c0, r1.shorts):
			r1.shorts = Color("#F1F0EC") if c0.get_luminance() < 0.38 else Color("#191A22")
			r1.trim = r1.corner
	(rigs[0] as Rig2D).px = -GAP[1] * 0.5
	(rigs[1] as Rig2D).px = GAP[1] * 0.5
	for r: Rig2D in rigs:
		r.plant = true
		r.reset_feet()
	_org = org_color
	_info = []
	_tape = []
	_scale_kg = []
	_fgt = [fa, fb]
	_switched = [false, false]
	_switch_n = [0, 0]
	_fresh_harm()
	_duel.configure(rigs, _fgt)
	for i in 2:
		var traits := Persona.profile(_fgt[i])
		_temper[i] = Vector3(float(traits.composure), float(traits.boldness), float(traits.discipline))
		_acting.setup(i, _temper[i], (rigs[i] as Rig2D).manner)
	_wld = w
	if _flagp == null:
		_flagp = FlagView.new()
		_flagp.visible = false
		add_child(_flagp)
	for f: Fighter in [fa, fb]:
		# Nome comprido demais para a placa: primeiro nome e sobrenome, ou só o sobrenome.
		var nm := f.display_name()
		if nm.length() > 18 and not f.family_first:
			nm = f.first.get_slice(" ", 0) + " " + f.last
		if nm.length() > 22:
			nm = f.short_name()
		var tm: Team = w.team(f.team_id) if w != null and f.team_id >= 0 else null
		_info.append({"name": nm.to_upper(), "nick": f.nickname, "sub": "%s  ·  %s  ·  %s" % [f.record_text(), f.nation, I18n.t(f.style_label())],
			"ritual": String(Signature.night(f)["ritual"]), "city": f.city, "land": DataDB.nation_name(f.nation), "team": tm.name if tm != null else "",
			"champ": w != null and int(w.champions.get(f.division, -1)) == f.id, "fem": f.is_female()})
		# Ficha técnica da transmissão do UFC (na encarada).
		_tape.append([f.record_text() if f.is_pro() else I18n.t("Amador"), str(w.age_of(f)) if w != null else "", Fmt.height(f.height_cm),
			"%d cm" % f.reach_cm, f.stance_name()])
	custom_minimum_size = Vector2(0, stage_height())
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_layers()
	_rng.seed = hash(fa.id * 7919 + fb.id)
	var casting := RandomNumberGenerator.new()
	casting.seed = hash([fa.id, fb.id, "arbitragem"])
	ref = Rig2D.referee(casting, true)
	ref.plant = true
	announcer = Rig2D.referee(casting)
	_dress_announcer()
	announcer.pose = _relaxed(announcer)
	announcer.pose.merge({"fa_s": 76.0, "fa_e": 125.0, "na_s": 35.0, "na_e": 70.0}, true)
	announcer.px = -3.0
	doctor = Rig2D.referee(casting, true)
	doctor.dress_staff("medico")
	doctor.pose = _relaxed(doctor)
	# Técnicos: entram no intervalo com a camisa da equipe.
	coaches = []
	for i in 2:
		var c := Rig2D.referee(casting, true)
		c.shirt = (rigs[i] as Rig2D).shorts.lerp(Color("#101216"), 0.25)
		c.shorts = Color("#23252C")
		c.hand = c.skin
		c.px = (-1.0 if i == 0 else 1.0) * (bounds + 2.6)
		c.dir = 1.0 if i == 0 else -1.0
		c.plant = true
		c.reset_feet()
		_dress_coach(c, w, [fa, fb][i], i)
		coaches.append(c)
	_dress_teams()
	_present_round(2)


## Equipamento e identidade exclusivos do boxe. As escolhas ficam
## no palco e não alteram a ficha do atleta ou uma carreira de MMA.
func setup_boxing(w: GameWorld, fa: Fighter, fb: Fighter, stage: String = "ranked") -> void:
	setup(w, fa, fb, Color("#D61D3A"))
	boxing = true
	ring = true
	_fresh_harm()
	production = 2
	custom_minimum_size = Vector2(0, 236)
	apply_identity({"key": "boxe", "name": "CagePulse Boxe", "logo": "BOXE", "c1": _org, "c2": Color("#D4AD62"), "stage": stage})
	_brand = OrgEmblems.mark_texture("BOXE", "escudo", _org, _org2, 160, false, "estrela")
	_brand_w = OrgEmblems.mark_texture("BOXE", "escudo", _org, _org2, 128, true, "estrela")
	_schools = ["boxe", "boxe"]
	for i in 2:
		var r: Rig2D = rigs[i]
		var f: Fighter = _fgt[i]
		# Também atende a exibições com fichas sem um ranking de boxe.
		if not r.boxing:
			r.equip_boxer(f,i == 1)
		r.pose = r.stance()
		r.reset_feet()
		if i == 1 and int(f.look.get("sh_boot",-1)) < 0 and r.boxing_boot == rigs[0].boxing_boot:
			r.boxing_boot = Color("#202940") if r.boxing_boot.get_luminance() > 0.4 else Color("#E5E2D7")
		var label: String = preload("res://scripts/systems/boxing_world.gd").STYLES.get(f.look.get("bx_style", ""), "Boxe")
		_info[i]["sub"] = "%s  ·  %s  ·  %s" % [f.record_text(), f.nation, I18n.t(label)]
	ref.shirt = Color("#8EAEC6")
	ref.hand = Color("#DEE6EB")
	ref.shorts = Color("#12151D")
	# No ringue o árbitro já é quem está de azul-claro: a comissão médica vai de azul-marinho.
	doctor.shirt = Color("#1C2740")
	doctor.trim = Color("#DDE3EA")


## A noite de boxe para o locutor e para as fichas da transmissão (4.36): quantos rounds, se vale cinturão,
## a sede e quem é o dono do cinturão da categoria (`champion`, 0 quando não há ou não importa).
func boxing_card(row: Dictionary, champion: int = 0, holders: Array = []) -> void:
	var League := preload("res://scripts/systems/boxing_world.gd")
	var d := int(row.get("div", -1))
	var division := String(League.DIVISIONS[d][1]) if d >= 0 and d < League.DIVISIONS.size() else ""
	# Vale cinturão a disputa mundial e também a luta de quem tem cinturão de entidade.
	var title := bool(row.get("title", false)) or not (row.get("belts", []) as Array).is_empty()
	belts = []
	for k: int in row.get("belts", []):
		belts.append({"look": BeltDesigns.boxing(k), "kind": "boxe%d" % k})
	if belts.is_empty() and title:
		belts.append({"look": BeltDesigns.boxing(0), "kind": "boxe0"})
	bout_info = {"event": "CagePulse Boxe", "boxing": true, "venue": String(row.get("venue", "")), "city": String(row.get("venue", "")), "ppv": title,
		"rounds": int(row.get("rounds", 4)), "title": title, "div": division}
	for i in 2:
		var f: Fighter = _fgt[i]
		_info[i]["champ"] = (champion != 0 and f.id == champion) or holders.has(f.id)
		_info[i]["team"] = ""


## No ringue, jogando ou assistindo. `boxing` sozinho diz que o palco é quem move os dois.
func boxed() -> bool:
	return boxing or gloved


## O jeito de lutar de cada canto, como a ficha da transmissão escreve: o estilo de boxe no ringue, o de MMA na jaula.
func style_name(i: int) -> String:
	var f: Fighter = _fgt[i]
	if boxed():
		return I18n.t(String(preload("res://scripts/systems/boxing_world.gd").STYLES.get(f.look.get("bx_style", ""), "Boxe")))
	return I18n.t(f.style_label())


## Escala da equipe do evento. Cada profissional reaparece com a mesma
## fisionomia no mesmo evento, sem consumir o sorteio esportivo.
func _present_round(n: int) -> void:
	_girl_n = n
	program.next_round(n)
	# O pedido vem antes: retrato já guardado no aparelho entra na hora.
	_ask_girl(n)
	_seat_girl(n)


## Semente da equipe de placa desta noite: o mesmo evento traz sempre as mesmas quatro mulheres, uma de cada turma.
func _girl_night() -> int:
	return hash([str(_ev.id) if _ev != null else str([_fgt[0].id, _fgt[1].id]), _org_key, "placa"])


## Quem leva a placa do round `n` nesta noite.
func card_girl(n: int) -> Rig2D:
	var gr := RandomNumberGenerator.new()
	var night := _girl_night()
	gr.seed = hash([night, posmod(n - 2, 4)])
	var g := Rig2D.ring_girl(gr, _wld, RingCast.pick(night, posmod(n - 2, 4)))
	g.plant = true
	return g


## Pede o retrato dela com antecedência: quando a leitura chega fora de cena, o boneco nasce de novo já com o rosto certo.
func _ask_girl(n: int) -> void:
	if _fgt.size() == 2:
		RingCast.ensure(RingCast.pick(_girl_night(), posmod(n - 2, 4)), _wld, _girl_read.bind(n))


func _girl_read(n: int) -> void:
	if not is_inside_tree() or girl == null:
		return
	if n == _girl_n:
		# A do próximo intervalo já entra na fila: numa luta acelerada não dá tempo de pedir só depois.
		_ask_girl(n + 1)
		if not _girl_live:
			_seat_girl(n)


func _seat_girl(n: int) -> void:
	girl = card_girl(n)
	girl.px = -(bounds + 9.0)
	girl.reset_feet()
	_girl_live = false
	_tint_girl()


## Produção visual acompanha a organização; nenhuma escolha consome RNG da carreira.
func set_event(w: GameWorld, ev: FightEvent) -> void:
	if ev == null:
		return
	_ev = ev
	production = production_for(w, ev)
	bout_info = {"event":RealOrgs.title_of(w, ev, false), "venue": Promotions.venue(w, ev), "city":ev.city, "ppv":ev.ppv}
	if ev.name.rstrip("0123456789 ") != "":
		logo = ev.name.rstrip("0123456789 ").to_upper()
	# Identidade da organização: cor da casa, sigla na lona e ringue ou octógono.
	var ident := Promotions.identity(w, ev)
	var rules := Promotions.rules(w, ev)
	ring = not bool(rules.get("cage", true))
	apply_identity(ident)
	if _fgt.size() == 2:
		# Nomes da ficha técnica ficam na ficha. Os atores da transmissão
		# têm uma identidade própria tanto no espelho como na carreira real.
		var key := Promotions.org_key(w, ev)
		var real := RealWorld.is_real(w) and not MirrorWorld.is_mirror(w)
		program.configure(key, ev.id, ev.nation, ev.ppv, [_fgt[0].id, _fgt[1].id], real, ref.fem)
		_dress_announcer()
		_present_round(_girl_n)
		_ask_girl(1)
	var shape := String(RealOrgs.of(ident).get("regras", {}).get("palco", ""))
	cage_sides = 6 if shape == "hexagono" else (10 if shape == "decagono" else 8)
	# Mundo real: gaiola circular quando o regulamento da casa pede (3.13.0).
	if bool(rules.get("circle", false)) and not ring:
		_circle = true


## Os cinturões em jogo, na ordem em que aparecem: [{look, kind, holder}] (ver BeltDesigns.of; `holder` é o id de quem já
## era o dono). Vazio = só o da casa.
var belts: Array = []


## O cinturão que o atleta `side` leva ou recebe: a casa e o que vai gravado. Quem já é campeão tem a placa com o nome e
## uma pedra trocada por defesa; o que troca de dono chega com a placa em branco.
func belt_spec(side: int, which := 0) -> Dictionary:
	var row: Dictionary = belts[which] if which < belts.size() else {}
	var kind := String(row.get("kind", ""))
	# O desafio do mais duro não é de categoria nenhuma.
	var info := {"division": "" if kind == "duro" else String(bout_info.get("div", ""))}
	if side >= 0 and side < _info.size():
		var f: Fighter = _fgt[side]
		if (int(row.holder) == f.id) if row.has("holder") else bool(_info[side].get("champ", false)):
			info.merge({"name": f.last if not f.last.is_empty() else f.first, "nation": f.nation, "wins": f.title_defenses if kind != "duro" else 0})
	return {"look": row.get("look", _look), "kind": kind, "info": info}


## Cor, sigla e logo oficial da casa (ver Promotions.identity). As ferramentas chamam direto.
func apply_identity(ident: Dictionary) -> void:
	if MirrorWorld.active() and not ident.get("mirror", false):
		ident = RealOrgs.dress(ident.duplicate())
	_org = ident.get("c1", _org)
	logo = I18n.t(String(ident.get("logo", logo)))
	_floor_wear.clear()
	_mark = OrgMarks.logo(ident)
	_mark_w = OrgMarks.logo(ident, true)
	_promoter_info = Desk.profile(String(ident.get("league", ident.get("key",""))), String(ident.get("name","")))
	_org_key = String(ident.get("key", ""))
	_org2 = ident.get("c2", _org2)
	_league_art = OrgMarks.league(ident)
	_select_venue()
	_circle = _league_art == "one" and not ring
	_venue_colors(ident)
	_look = OrgLook.of(ident)
	_broadcast.configure(_look)
	EssentialTV.tune(self)
	_brand = null
	_brand_w = null
	_brand_tv = null
	_brand_mat = null
	# Mundo real: o logo oficial da casa na lona, na grade e nos gráficos (3.13.0).
	var real := RealOrgs.of(ident) if _mark == null else {}
	_ads = ADS.duplicate()
	_print_word = ""
	_tv_name = _broadcast.channel
	if not real.is_empty():
		var site := String(real.get("site", "")).trim_prefix("www.").trim_prefix("jp.").to_upper()
		var spon := String(real.get("patrocinio", "")).to_upper()
		var canal := String(real.get("canal", "")).get_slice(" · ", 0).to_upper()
		_ads[0] = spon if spon != "" else site
		_ads[2] = site if site != "" else _ads[2]
		_print_word = site
		if canal != "":
			_tv_name = canal
	if not real.is_empty() and RealOrgs.has_logo(real):
		_brand = RealOrgs.logo(real, "escuro")
		_brand_w = RealOrgs.logo(real, "branco")
		_brand_tv = _brand
		var mat := RealOrgs.canvas_logo(real)
		_brand_mat = mat[0]
		_brand_mat_tint = mat[1]
	elif _mark == null and not OrgEmblems.has(_org_key):
		_brand = OrgLook.mark(_look, 160)
		_brand_w = OrgLook.mark(_look, 128, true)
	_bake_key = Vector2.ZERO
	_tint_girl()
	if announcer != null:
		announcer.trim = _org
	_dress_teams()


## Técnico e auxiliar vestem a camiseta do atleta deles.
func _dress_teams() -> void:
	for i in coaches.size():
		var c: Rig2D = coaches[i]
		c.tee_look = team_tee(i)
		if _house_kit(i):
			var colors := team_colors(i)
			c.shirt = colors[0]
			c.trim = colors[1]


## O locutor oficial: mesmo rosto em toda luta (semente fixa), grisalho penteado para trás, bigode,
## smoking com o lenço do bolso na cor da casa.
func _dress_announcer() -> void:
	var a := announcer
	var profile := CeremonyDesk.HOSTS.find(program.host)
	var style := {"hs": [90, FaceGen.H_PART, FaceGen.H_SLICK, FaceGen.H_FADE, FaceGen.H_SHORT][profile], "hc": [9,2,4,1,3][profile]}
	if profile == 0:
		style["bd"] = FaceGen.B_MUSTACHE
	a.face = FaceGen.features(ANN_SEED + profile * 137, [FaceGen.E_MED, FaceGen.E_LAT, FaceGen.E_MIX, FaceGen.E_AFR, FaceGen.E_EAS][profile], 56 - 4 * profile, style)
	# Grisalho penteado para trás com gel: fio liso, com as mechas e o brilho (não tufos de crespo).
	a.face["texture"] = 0
	a.skin = a.face["skin"]
	a.hair = a.face.get("hair", Color("#BDB8AE"))
	a.beard = a.face.get("beard_col", a.hair)
	a._read_face()
	a.dress_staff("locutor")
	a.shirt = Color(["#17181D", "#25283D", "#381B29", "#183039", "#333338"][profile])
	a.shorts = Color("#121318")
	a.trim = _org
	a.belly = 0.16


## Técnico de cada canto: o treinador da equipe (nome fixo por equipe), com o rosto sorteado pelo
## nome (o mesmo em todas as lutas), da mesma origem do lutador, e a polo nas cores da equipe.
func _dress_coach(c: Rig2D, w: GameWorld, f: Fighter, i: int) -> void:
	var t: Team = w.team(f.team_id) if w != null and f.team_id >= 0 else null
	var nm := Vida.head_coach(w, t) if t != null else ""
	_coach_names[i] = nm
	c.outfit = "polo"
	c.shorts = Color("#1E2027")
	c.shirt = t.color1 if t != null else (rigs[i] as Rig2D).shorts
	c.trim = t.color2 if t != null else Color("#F1F0EC")
	if c.trim.get_luminance() > 0.0 and absf(c.trim.get_luminance() - c.shirt.get_luminance()) < 0.12:
		c.trim = Color("#F1F0EC") if c.shirt.get_luminance() < 0.5 else Color("#16171B")
	if nm != "":
		var hv := hash([nm, "tecnico"])
		var look := {}
		var age := 36 + absi(hv) % 24
		var origin := f.eth
		if t != null:
			for sd: Dictionary in t.staff:
				if String(sd.get("name", "")) != nm:
					continue
				# A pessoa contratada conserva o rosto da ficha na caminhada e no corner.
				hv = int(sd.get("face", hv))
				age = int(sd.get("age", age))
				origin = int(sd.get("eth", origin))
				if bool(sd.get("fem", false)):
					look["fem"] = 1
				break
		c.face = FaceGen.features(hv, origin, age, look)
		c.skin = c.face["skin"]
		c.hair = c.face.get("hair", Color("#2A1D16"))
		c.beard = c.face.get("beard_col", c.hair)
		c._read_face()
	c.dress_staff("tecnico")
	WalkHat3D.uniform(c, KitLabel.text_of(f), f.nation, hash([nm, "bone"]))
	c.corner = UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


## Roupa da ring girl na cor da casa, com o detalhe claro (ou escuro, se a casa for clara).
func _tint_girl() -> void:
	if girl != null:
		tint_card_girl(girl, _girl_n)


func tint_card_girl(g: Rig2D, n: int) -> void:
	# Uniforme da casa: grafite ou a cor do evento, com vivo claro e cinto branco.
	g.shorts = [Color("#1D1F25"), _org.darkened(0.12), Color("#1D1F25"), Color("#E2DED3")][posmod(n - 2, 4)]
	g.shirt = g.shorts
	g.trim = Color("#DADCE0") if g.shorts.get_luminance() < 0.55 else _org


static func production_for(w: GameWorld, ev: FightEvent) -> int:
	# Fora da carreira, a competição escolhida já diz o porte do palco.
	if w.event_counters.has("_palco"):
		return int(w.event_counters["_palco"])
	if ev.tier == 0:
		return 0
	if Leagues.is_league_event(ev) and RealWorld.is_real(w) and OrgMarks.league(Promotions.identity(w, ev)) != "":
		return 2
	if ev.tier == 1:
		return 1
	if w.is_president() and w.user_team() != null:
		return 2 if w.user_team().reputation >= 65.0 or ev.ppv else 1
	return 2


## Altura do palco: maior nas telas altas, para os lutadores aparecerem grandes.
static func stage_height() -> float:
	# Celular alto ganha um palco maior (sobrava um vão vazio embaixo do lance a lance); no 16:9
	# continua como era, para o lance a lance e os botões caberem.
	var vy := UILayout.viewport.y
	return clampf(maxf(vy * 0.47, minf(vy * 0.53, vy - 640.0)), 300.0, 860.0)


func direct_side() -> int:
	return int(_direct.get("side", -1))


## Recebe só o retrato imutável do instante, nunca a fila de comandos.
## Mudanças de posição, contato e dano continuam exclusivas dos lances.
func set_direct_state(state: Dictionary) -> void:
	if boxing or rigs.size() != 2 or _fgt.size() != 2:
		return
	var side := int(state.get("side", -1))
	if side != direct_side():
		_cover_phase = Vector3.ZERO
		_low_guard = 0.0
		_slip_side = 0.0
		_direct_guard = Vector2.ZERO
		_direct_tell = Vector3.ZERO
		_direct_brace = Vector3.ZERO
		_roam = 0.0
		_roam_v = 0.0
		_roam_left = 0.0
	_direct = state if side in [0, 1] else {}
	if in_replay():
		return
	for i in 2:
		var r: Rig2D = rigs[i]
		r.southpaw = _southpaw(i) != spatial_view


func _southpaw(i: int) -> bool:
	if archive_clip and _archive_stances.size() == 2:
		return int(_archive_stances[i]) == 1
	if _direct.has("stances"):
		return int(_direct.stances[i]) == 1
	if i == direct_side():
		return int(_direct.stance) == 1
	return (_fgt[i] as Fighter).southpaw != _switched[i]


func _follow_direct(dt: float, measuring: bool, covering := false) -> void:
	# Ao entrar um lance, suas pegadas e seus contatos passam a comandar
	# o par. A defesa manual só ocupa o intervalo livre na mesma posição.
	var paired: bool = _act.is_empty() and _sub.is_empty() and _live_cam() and st.pos in ["chao", "clinch"]
	var available: bool = (paired or measuring) and _queue.is_empty() and st.pos == _direct.pos
	var support := Vector3.ZERO
	if available:
		var force := smoothstep(0.0, 0.15, float(_direct.get("brace", 0.0)))
		var pressure := clampf(float(_direct.get("pressure", 0.0)), -1.0, 1.0)
		if st.pos == "chao" and int(_direct.get("top", st.top)) == st.top:
			var above: bool = direct_side() == st.top
			force *= 0.89 + pressure * 0.11
			if above and _direct.guard == "pesar":
				support.y = force
			elif not above and _direct.guard == "enquadrar":
				support.z = force
		elif st.pos != "chao" and _direct.guard == "sprawl":
			support.x = force
	_direct_brace = _direct_brace.move_toward(support, dt * 9.0) if available else Vector3.ZERO
	var cover: bool = (st.pos == "chao" and _direct.pos == "chao" and direct_side() != st.top
			and _act.is_empty() and _queue.is_empty() and _live_cam())
	var guard := String(_direct.guard) if measuring or cover or covering else ""
	# A passagem da têmpora às costelas conserva a cobertura enquanto
	# o cotovelo desce. Na esquiva, guarde o sentido do primeiro apoio.
	if guard == "esquiva" and is_zero_approx(_slip_side):
		var direction: Vector2 = _direct.get("velocity_a" if direct_side() == 0 else "velocity_b", Vector2.ZERO)
		var plane: Vector2 = _direct.get("floor_turn", Vector2.ZERO)
		var across := direction.rotated(-plane.x).y
		if absf(across) > 0.10:
			_slip_side = signf(across)
	# No pêndulo a fase inteira vem do motor. Não deixar também a
	# esquiva reta recuando o tronco quando a cabeça já saiu por baixo.
	var pendulum := float(_direct.get("weave", 0.0)) > 0.0
	var goal := Vector3(float(guard == "guarda"), float(guard == "esquiva" and not pendulum), float(guard == "guarda_baixa" and (measuring or covering)))
	_cover_phase = _cover_phase.move_toward(goal, dt * 10.0) if measuring or cover or covering else Vector3.ZERO
	_direct_guard = Vector2(smoothstep(0.0, 1.0, _cover_phase.x), smoothstep(0.0, 1.0, _cover_phase.y))
	_low_guard = smoothstep(0.0, 1.0, _cover_phase.z)
	if is_zero_approx(_direct_guard.y):
		_slip_side = 0.0
	# O gesto do adversário anuncia a ação que o motor já armou.
	# Mão, chute e entrada de queda têm tempos de leitura distintos.
	_direct_tell = Vector3.ZERO
	var prep := String(_direct.get("preparing", ""))
	if measuring and not prep.is_empty() and _direct.pos == "solto":
		var left := float(_direct.winds)
		if bool(_direct.get("entry", prep in ["queda", "clinch"])):
			_direct_tell.z = 1.0 - smoothstep(0.03, 0.54, left)
		elif prep in KICKS or prep in SPIN_KICKS:
			_direct_tell.y = 1.0 - smoothstep(0.03, 0.46, left)
		else:
			_direct_tell.x = 1.0 - smoothstep(0.03, 0.36, left)
	# Não trocar a posição de chegada antes de a queda ou o escape
	# aparecer. A profundidade da grade no clinch também vem do motor.
	if not _queue.is_empty() or st.pos != _direct.pos or not _live_cam():
		return
	if not measuring and not (st.pos == "clinch" and _act.is_empty()):
		return
	for key: String in ["space", "lane", "move", "mover", "angle", "dist", "cage"]:
		st[key] = _direct[key]
	if st.cage and absf(float(st.space)) > 0.7:
		_cage_side = signf(float(st.space))


## A guarda protege as duas têmporas. Na esquiva o peso passa para
## a perna de trás e a cabeça sai da linha, mas os pés seguem na lona.
## `show` cede o corpo à reação ao golpe, que já traz a própria defesa.
func _direct_pose(r: Rig2D, p: Dictionary, show := 1.0) -> void:
	var high := _direct_guard * show
	var ribs_up := _low_guard * show
	if _direct_brace.x > 0.0:
		# Primeiro a bacia sai da linha. A perna de trás se estende
		# no passo seguinte, sem soltar os dois apoios ao mesmo tempo.
		var fence: bool = st.cage and signf(_cage_side) == -r.dir
		var weight := _direct_brace.x * show
		# A passada pode ter deixado a bacia adiantada. Buscar um ponto
		# atrás do eixo da base evita cancelar o recuo nesse caso.
		_mix(p, {"x": -0.22 if fence else -0.73}, weight)
		_add(p, {"crouch": 0.46, "torso": 23.0, "head": -12.0}, weight)
		_mix(p, _resolve(r, r.dir, {"La_s": 59.0, "La_e": 46.0, "Ra_s": 41.0, "Ra_e": 58.0,
			"Ll_h": 6.0 if fence else -6.0, "Ll_k": 34.0, "Rl_h": -23.0 if fence else -37.0,
			"Rl_k": 19.0, "Rl_pivot": 0.54}), smoothstep(0.13, 1.0, weight))
	if high.x > 0.0:
		var cover := {"La_s": 76.0, "La_e": 137.0, "Ra_s": 68.0, "Ra_e": 137.0}
		_mix(p, _resolve(r, r.dir, cover), high.x)
		_add(p, {"x": -0.12, "head": 8.0, "torso": 3.0, "crouch": 0.09}, high.x)
	if ribs_up > 0.0:
		var ribs := {"La_s": 32.0, "La_e": 116.0, "Ra_s": 25.0, "Ra_e": 123.0}
		_mix(p, _resolve(r, r.dir, ribs), ribs_up)
		_add(p, {"x": -0.15, "head": 5.0, "torso": 7.0, "crouch": 0.20}, ribs_up)
	var arc := clampf(float(_direct.get("weave", 0.0)), 0.0, 1.0)
	if arc > 0.0 and not AppSettings.reduce_motion:
		var down := smoothstep(0.0,0.35,arc)*(1.0-smoothstep(0.735,1.0,arc))*show
		var cross := smoothstep(0.23,0.74,arc)
		# O peso muda de perna enquanto o queixo fica guardado.
		# O trajeto do tronco é comum ao desenho e ao modelo 3D.
		_add(p, _resolve(r,r.dir, {"Ll_k":lerpf(11.,29.,cross), "Rl_k":lerpf(32.,12.,cross), "head":-8., "tw":lerpf(-11.,14.,cross)}),down)
		_mix(p,_resolve(r,r.dir, {"La_s":62.0, "Ra_s":53.0, "La_e":133.0, "Ra_e":136.0}),down)
	elif high.y > 0.0 and not _direct.has("heads"):
		var slip := {"x": -0.32, "crouch": 0.29, "torso": -8.0, "head": 8.0,
			"tw": -18.0, "Rl_k": 19.0, "Ll_k": 10.0, "Ra_s": 7.0}
		_add(p, _resolve(r, r.dir, slip), high.y)


## Quanto da guarda segurada aparece durante o golpe do rival. A reação desenha o contato e devolve.
func _cover_room() -> float:
	var at := _contact_time(String(_act.b.get("k", "")))
	var p := float(_act.p)
	return 1.0 - smoothstep(maxf(0.04, at - 0.31), at - 0.025, p) * (1.0 - smoothstep(at + 0.20, at + 0.42, p))


func _tell_pose(r: Rig2D, p: Dictionary) -> void:
	if _direct_tell.z > 0.0:
		_add(p, _resolve(r, r.dir, {"torso": 12.0, "head": -8.0, "crouch": 0.46,
			"Ll_k": 16.0, "Rl_k": 21.0, "La_s": -11.0, "Ra_e": -25.0}), _direct_tell.z)
	elif _direct_tell.y > 0.0:
		_add(p, _resolve(r, r.dir, {"x": -0.11, "torso": -7.0, "tw": -17.0,
			"Rl_k": 13.0, "Ll_pivot": 0.50, "La_s": 11.0}), _direct_tell.y)
	elif _direct_tell.x > 0.0:
		_add(p, _resolve(r, r.dir, {"head": 5.0, "tw": 14.0, "La_s": 9.0,
			"La_e": -20.0, "Ra_e": 10.0, "Ra_s": -6.0}), _direct_tell.x)


## Um lance do motor, na ordem. A fila acumulada demais (velocidade alta, "Pular") é resumida:
## os lances do começo só mudam o estado, sem animação.
func add_beat(b: Dictionary) -> void:
	# O motor conta "legs" nas estatísticas. O palco e os replays antigos usam "leg".
	if b.get("z", "") == "legs":
		b = b.duplicate()
		b["z"] = "leg"
	if b.has("flown") and _land_flight(b):
		return
	if b.has("due"):
		b = b.duplicate()
		b["asked"] = _time
	_queue.append(b)
	if _queue.size() > 14:
		_drop_flights()
	while _queue.size() > 14:
		if _queue.size() < 24 and _moves_house(_queue[0]):
			# A queda e o levantar não somem da tela: a fila corre de novo depois deles.
			break
		_settle_strike()
		_apply_state(_queue.pop_front(), true)


# --- Golpe do rival no ar (luta jogada) ------------------------------------------------------
# O motor avisa quando a mão sai (`incoming`) e só decide no contato. Até lá a fase do gesto segue o
# relógio dele, e a defesa da pessoa ainda muda o lance. O lance de verdade chega com `flown`.

## Último voo que entrou na tela. O mesmo golpe não é desenhado duas vezes.
var _boarded := 0
## Luta de boxe jogada: o lugar da cabeça de cada um e quanto tombou atrás do soco que errou, como saem de `boxing_slip.gd`.
## Sem o motor as duas voltam para a guarda.
var _ducks := [Vector3.ZERO, Vector3.ZERO]
var _tipped := Vector2.ZERO
## A vista 3D ligou `slip_3d.gd`: o desenho de lado não dobra o tronco por conta própria.
var slipping := false


func _follow_heads(dt: float) -> void:
	var live: bool = _direct.has("heads") and st.pos == "solto"
	for i in 2:
		_ducks[i] = _direct.heads[i] if live else (_ducks[i] as Vector3).move_toward(Vector3.ZERO, dt * 1.3)
	_tipped = _direct.over if live else _tipped.move_toward(Vector2.ZERO, dt * 3.0)


## O desenho do golpe de quem joga termina o caminho junto com a luva do motor, que já descontou o que esperou na fila.
func _time_blow() -> void:
	var b: Dictionary = _act.b
	if b.has("due") and b.has("asked") and not _act.has("flight"):
		_act["run"] = maxf(0.07, float(b.due) - (_time - float(b.asked))) / _contact_time(String(b.k))


## Põe na fila o gesto que acabou de sair, acompanha o que está na tela e desfaz o que foi cortado.
func _meet_flight(dt: float, manual: bool) -> void:
	var inc: Dictionary = _direct.get("incoming", {}) if manual else {}
	var id := int(inc.get("id", 0))
	for n in range(_queue.size() - 1, -1, -1):
		if int((_queue[n] as Dictionary).get("flight", id)) != id:
			_queue.remove_at(n)
	if _act.has("flight"):
		if _act.flight != id:
			# Alguém chegou antes ou a luta mudou de lugar: o gesto morre onde estava.
			_act["cut"] = true
		elif not _act.hit:
			_trim_flight(inc.b, dt)
			_act["left"] = float(inc.left)
		return
	if id == 0 or id == _boarded or not _live_cam() or st.pos != "solto" or boxing:
		return
	_boarded = id
	var b: Dictionary = (inc.b as Dictionary).duplicate()
	if b.z == "legs":
		b["z"] = "leg"
	b["flight"] = id
	_queue.append(b)


## A defesa mudou no caminho: refaz a distância e a saída de quem recebe. A mola do corpo amortece
## a pose, mas o passo para o lado entra direto na lona e precisa chegar aos poucos.
func _trim_flight(now: Dictionary, dt: float) -> void:
	var b: Dictionary = _act.b
	var drift := _duel.evasion
	if b.hit != now.hit or b.def != now.def:
		b.merge({"hit": now.hit, "def": now.def, "quality": now.quality}, true)
		_duel.plan(b, rigs, stamina, rock)
		_eng_gap = _strike_gap(b)
		_eng_share = _duel.entry
		_act["sway"] = _duel.evasion
	if _act.has("sway"):
		_duel.evasion = move_toward(drift, float(_act.sway), dt * 5.0)


## O lance decidido assume o gesto que já viaja. Devolve falso se ele nunca entrou na tela.
func _land_flight(b: Dictionary) -> bool:
	var id := int(b.flown)
	if _act.get("flight", 0) == id and not _act.hit:
		var sway := _duel.evasion
		_act.b = b
		_apply_state(b, false)
		_eng_gap = _strike_gap(b)
		_eng_share = _duel.entry
		if _duel.evasion != 0.0 and sway != 0.0:
			_duel.evasion = sway
		_act.erase("flight")
		_act["p"] = _contact_time(String(b.k))
		return true
	for n in _queue.size():
		if int((_queue[n] as Dictionary).get("flight", 0)) == id:
			_queue[n] = b
			return true
	return false


func _drop_flights() -> void:
	_queue = _queue.filter(func(b: Dictionary) -> bool: return not b.has("flight"))


## Distância em que o golpe encontra (ou não) o alvo, com a técnica e a saída já na conta.
func _strike_gap(b: Dictionary) -> float:
	var side := clampi(int(b.side), 0, 1)
	var gap := _attack_gap(side, String(b.get("k", "")), String(b.get("z", "head")))
	if b.get("hit", false) and _act.get("tecnica", "") in ["chute_travao", "chute_brasileiro"]:
		# Aproximar a passada antes de elevar a perna. No brasileiro o
		# joelho dobra duas vezes. Na contenção é o calcanhar que chega.
		var leg: Rig2D = rigs[side]
		gap -= (1.13 if _act.tecnica == "chute_travao" else .98) * leg.height_k
	if b.get("hit", false) and String(b.get("k", "")) == "chute_machado" and String(b.get("z", "head")) == "head":
		# O calcanhar cai por cima da cabeça: quem chuta entra mais do que no circular alto.
		gap -= 0.60 * (rigs[side] as Rig2D).height_k
	return gap + _duel.miss_gap


## Pula para o fim do que já chegou (botão "Pular").
func skip() -> void:
	ring_voice.stop()
	if _intro_p() >= 0.0:
		_caption_t = 0.0
		_loc_cam = false
	_wipe = 0.0
	if not replay.is_empty():
		var snap: Dictionary = replay.get("snap", {})
		if not snap.is_empty():
			_apply_frame(snap)
		else:
			# O último quadro ao vivo inteiro (a tomada espelhada não pode ficar na tela).
			_apply_frame(replay.get("back", replay["frames"][-1]))
	_settle_strike()
	_drop_flights()
	leaps += int(_queue.any(_moves_house))
	var last_big: Dictionary = {}
	while _queue.size() > 0:
		var b: Dictionary = _queue.pop_front()
		_apply_state(b, true)
		if String(b["type"]) in ["fim", "kd"]:
			last_big = b
	if bool(_act.get("intro", false)) and _audible():
		Sfx.music("", 1.2)
	if _wk != null:
		_wk.finish()
		_wk = null
	_act = {}
	_away = 0.0
	if not _verdict.is_empty() and _ann >= 0.0 and _ann < Verdict.CALL:
		# Pular a leitura leva direto ao nome.
		_ann = Verdict.CALL - 0.02
		while _read_line < (_verdict.say as Array).size() and float(_verdict.say[_read_line][0]) < float(_verdict.call):
			_read_line += 1
	if _ended:
		_after = AFTER_S
		_team_t = TEAM_S
	replay = {}
	_replayed = true
	_focus = -1
	_hitstop = 0.0
	_trail = []
	_snd_q = []
	if not last_big.is_empty() and not press_preview:
		_start(last_big)


func idle() -> bool:
	return _act.is_empty() and _queue.is_empty() and replay.is_empty()


## Corta a entrada, o locutor e a apresentação e põe os dois em guarda para o sino (4.36). Os lances que já
## estão na fila continuam nela: quem pula a cerimônia não perde o começo do round.
func skip_ceremony() -> void:
	if not holding():
		return
	if coming_out():
		_away = 0.0
		return
	if _intro_p() < 0.0:
		_apply_state(_queue.pop_front(), false)
	else:
		var next := _queue
		_queue = []
		skip()
		_queue = next
		_replayed = false
	for i in 2:
		var r: Rig2D = rigs[i]
		r.px = -r.dir * _idle_gap(int(st.dist)) * 0.5
		r.pose = r.stance()
		r.reset_feet()
		_pv[i] = {}
		_raw[i] = {}
	_camera(0.0, true)
	_say("ROUND 1", 1.2)
	_sound("sino_round", -6.0, "sino", 0.5)


## Uma falta interruptiva vem depois do golpe que a causou. O relógio
## espera desde esse instante, inclusive enquanto o golpe termina na tela.
func direct_stopped() -> bool:
	if _act.get("type", "") == "falta" and _foul_stops(_act.b):
		return true
	for beat: Dictionary in _queue:
		if beat.type == "falta" and _foul_stops(beat):
			return true
	return false


## Do tombo ao "um" do juiz, e do último número ao gesto de seguir.
const COUNT_IN := 0.65
const COUNT_OUT := 0.43


func is_counting() -> bool:
	return _act.has("count")


## A volta de quem joga: `up` é o quanto já levantou, `lean` para que lado da tela ele tomba. De pé, `number` diz em que
## número o juiz manda seguir, e a contagem termina nele.
func count_balance(up: float, lean: float, number: int, body_ready: float) -> void:
	if not _act.has("rise"):
		return
	_act["rise"] = up
	_act["lean"] = lean
	_act["ready"] = body_ready
	if number > 0 and number != int(_act.count):
		var elapsed := float(_act.p) * float(_act.dur)
		_act["count"] = number
		_act["dur"] = COUNT_IN + float(number) + COUNT_OUT
		_act["p"] = minf(0.999, elapsed / float(_act.dur))


func count_clock() -> float:
	# O motor já reservou esse tempo até o próximo lance. Acompanhe
	# o árbitro para não esperar os mesmos segundos de novo na volta.
	var elapsed := minf(float(_act.count), _boxing_count())
	return float(_act.b.t) + (elapsed if _act.type == "kd" else 0.0)


## Os dois saindo do canto para o meio, depois do sinal do árbitro. O relógio do round espera o último passo pousar: um
## golpe no meio da caminhada sairia sem base.
func coming_out() -> bool:
	return _away > 0.25 and _intro_p() < 0.0 and _live_cam()


## Quanto falta para o atleta `i` chegar à distância de luta, em U. Negativo quando ele não está saindo do canto.
func out_left(i: int) -> float:
	return _out_left[i]


## O sinal acabou e eles já andam.
func setting_off() -> bool:
	return _out and (_away_v > 0.0 or _away <= 0.0)


## Quem atravessa a lona vem reto e no mesmo passo: a volta em torno do outro, o passeio da dupla e os passos de medir
## distância só começam quando os dois chegam. De longe eles levavam o corpo para o lado, freavam e disparavam no meio do
## caminho, e os pés não acompanhavam.
func _arrived() -> float:
	return smoothstep(0.0, 1.0, _settled)


## Ninguém começa o round já ao alcance do outro: cada um sai do seu lado e anda até o meio.
func _set_out(room: float) -> void:
	_away = _way_in(room)
	_away_v = 0.0
	for i in 2:
		var r: Rig2D = rigs[i]
		r.px = (-1.0 if i == 0 else 1.0) * (GAP[1] * 0.5 + room)
		r.pose = r.stance()
		r.reset_feet()
		_pv[i] = {}


## O árbitro recomeça no meio do round depois do médico: num corte de câmera, cada um vem do seu lado até o meio.
func restart(room := 1.6) -> void:
	_settle_strike()
	_queue.clear()
	_act = {}
	_sub = {}
	_fall = {}
	_caption_t = 0.0
	st.merge({"pos": "solto", "g": "", "top": -1, "cage": false, "dist": 0, "space": 0.0, "lane": 0.0, "angle": 0.0}, true)
	_cx = 0.0
	mat_home()
	_roam = 0.0
	_roam_v = 0.0
	_roam_goal = 0.0
	_roam_left = 0.0
	_plum = -1
	_reset_stride()
	for i in 2:
		(rigs[i] as Rig2D).dir = 1.0 if i == 0 else -1.0
		_raw[i] = {}
	_set_out(room)
	_camera(0.0, true)


## No controle os dois se encontram fora do alcance: do canto até lá o caminho é mais curto.
func _way_in(room: float) -> float:
	if direct_side() < 0 or boxing:
		return room
	return maxf(0.0, room - 0.5 * (_range_gap(float(_direct.get("range", 1.0))) - GAP[1]))


func _advance_out(dt: float) -> void:
	_settled = 0.0 if _intro_p() < 0.0 and maxf(_away, maxf(_out_left[0], _out_left[1])) > 0.45 else minf(1.0, _settled + dt / 0.7)
	if _away <= 0.0 or _intro_p() >= 0.0:
		return
	if st.pos != "solto" or _ended or _between:
		_away = 0.0
		return
	# O pé só começa a andar quando o sinal termina: com o lance aberto a passada não corre e a perna esticava.
	if _act.get("type", "") == "round":
		return
	# Um lance na fila apressa a chegada, sem salto.
	# No controle o caminho é mais curto e eles vêm medindo, no passo da guarda.
	var top := WALK_TOP if direct_side() >= 0 and not boxing else WALK_IN
	var pace := minf(top * (1.0 if _queue.is_empty() else 1.7), 0.35 + sqrt(2.0 * 5.0 * _away))
	_away_v = move_toward(_away_v, pace, 9.0 * dt)
	_away = maxf(0.0, _away - _away_v * dt)


## Apresentação em andamento: a tela segura o relógio do round até ela acabar.
func holding() -> bool:
	if coming_out():
		return true
	# No primeiro quadro o relógio pode rodar antes do palco. O sino
	# ainda não tocou se a abertura continua no início da fila.
	if _intro_p() >= 0.0:
		return true
	if _queue.is_empty() or not intro or AppSettings.reduce_motion or not is_visible_in_tree():
		return false
	return _queue[0].type == "round" and int(_queue[0].get("n", 1)) == 1


## O locutor abrindo a noite no meio do octógono (antes da apresentação dos lutadores).
func _loc_on() -> bool:
	return not _act.is_empty() and float(_act.get("pre", 0.0)) > 0.0 and not _walk_on()


## A caminhada pelo corredor em andamento (antes do locutor).
func _walk_on() -> bool:
	return _wk != null and not _act.is_empty() and float(_act.get("walk", 0.0)) > 0.0


## Fim da caminhada: devolve a roupa de luta e a música da apresentação segue.
func _walk_end() -> void:
	if _wk == null:
		return
	_wk.finish()
	_wk = null
	if _audible() and not _act.is_empty() and bool(_act.get("intro", false)):
		Sfx.music("entrada", 1.0)


func _loc_tick(d: float) -> void:
	_loc_t += d
	if _act.has("tv"):
		return
	if _loc_said == 0 and _loc_t > 0.05:
		_loc_said = 1
		var title := String(bug.get("title", ""))
		var rounds := int(bout_info.get("rounds", bug.get("rounds",3)))
		var championship := title.contains("CINTURÃO") or bool(bout_info.get("title", false))
		ring_voice.speak(self, "titulo" if championship else {3:"tres", 5:"cinco"}.get(rounds, ""))
		var call := "Pelo cinturão!" if championship else I18n.t("%d rounds!") % rounds
		var city := String(bout_info.get("city", ""))
		_say("“%s%s”" % [city + ", " if not city.is_empty() else "", call], 1.5)
	elif _loc_said == 1 and _loc_t > 1.63:
		_loc_said = 2
		ring_voice.speak(self, RingVoice.CALLS[program.mood])
		_say(["“É NOITE DE LUTA!”", "“QUERO OUVIR VOCÊS!”", "“FAÇAM BARULHO!”"][program.mood], 2.0)
		_hype = 0.97
		_crowd_react("grito", -4.0)


## O roteiro da abertura com cortes: cada frase do locutor sai no segundo dela, com a torcida e a legenda de quem lê.
func _tv_calls() -> void:
	var script: Dictionary = _act.tv
	var at := _loc_t if _loc_on() else float(script.host) + float(Opening.where(float(_act.p), script.spans).since)
	var said: Array = script.say
	while int(_act.line) < said.size() and at >= float(said[int(_act.line)][0]):
		var e: Array = said[int(_act.line)]
		_act.line = int(_act.line) + 1
		var span := ring_voice.recite(self, e[1])
		var i := int(e[3])
		match String(e[2]):
			"rounds":
				_say(I18n.t("“%d rounds!”") % int(bout_info.get("rounds", bug.get("rounds", 3))), maxf(1.5, span))
			"grito":
				_say("“PELO CINTURÃO!”" if (e[1] as Array).has("a_cinturao") else ["“É NOITE DE LUTA!”", "“QUERO OUVIR VOCÊS!”", "“FAÇAM BARULHO!”"][program.mood], 2.0)
				_hype = 0.97
				_crowd_react("grito", -4.0)
			"canto":
				_say(_call_line(i), maxf(1.3, span))
			"nome":
				var info: Dictionary = _info[i]
				var nick := String(info["nick"])
				_say("“%s%s!”" % [(nick.to_upper() + "... ") if nick != "" else "", String(info["name"])], maxf(1.5, span))
				_hype = maxf(_hype, 0.89 if info.get("champ", false) else 0.64)
				_crowd_react("grito" if bool(info.get("champ", false)) or i == 0 else "aplauso", -7.0)


## Na apresentação o locutor anuncia cada um quando a câmera chega no canto dele, em duas
## falas (1.73): primeiro o canto, de onde vem e por quem luta; depois o apelido e o nome, com a
## torcida e o gesto dele no canto (o ritual de cada um, ver `_ritual_pose`).
func _intro_calls(p: float) -> void:
	# Não levar a legenda de um nome para o plano do outro canto.
	if p >= 0.22 and (_intro_said & 16) == 0:
		_intro_said |= 16
		_caption_t = 0.0
	if p >= 0.44:
		if (_intro_said & 32) == 0:
			_intro_said |= 32
			_caption_t = 0.0
		return
	for i in 2:
		var ep := (p - float(_slot(i)) * 0.22) / 0.22
		if ep >= 1.0:
			continue
		var info: Dictionary = _info[i]
		var cue := 64 << i
		if production >= 1 and ep >= 0.035 and (_intro_said & cue) == 0:
			_intro_said |= cue
			ring_voice.speak(self, "vermelho" if i == 0 else "azul")
		if ep >= 0.46 and (_intro_said & (1 << i)) == 0:
			_intro_said |= 1 << i
			_say(_call_line(i), 1.3)
		elif ep >= 0.68 and (_intro_said & (1 << (i + 2))) == 0:
			_intro_said |= 1 << (i + 2)
			var nick := String(info["nick"])
			_say("“%s%s!”" % [(nick.to_upper() + "... ") if nick != "" else "", String(info["name"])], 1.5)
			_hype = maxf(_hype, 0.89 if info.get("champ", false) else 0.64)
			_crowd_react("grito" if bool(info.get("champ", false)) or i == 0 else "aplauso", -6.0)


## Primeira fala do locutor: o canto, o campeão, de onde vem e a equipe.
func _call_line(i: int) -> String:
	var info: Dictionary = _info[i]
	var parts: Array = ["No canto vermelho" if i == 0 else "No canto azul"]
	if bool(info.get("champ", false)):
		parts.append("a atual campeã" if bool(info.get("fem", false)) else "o atual campeão")
	var city := String(info.get("city", ""))
	var land := String(info.get("land", ""))
	if city != "" and land != "":
		parts.append("de %s, %s" % [city, land])
	elif land != "":
		parts.append("de %s" % land)
	var team := String(info.get("team", ""))
	if team != "":
		parts.append("lutando pela %s" % team)
	return "“%s...”" % "... ".join(parts)


## Vez de cada um na apresentação (1.64.0, como na vida real): o canto azul entra e é anunciado
## primeiro; o vermelho (o favorito, o campeão) por último.
static func _slot(i: int) -> int:
	return 1 - i


## Quem está na vez na apresentação (0 = vermelho, 1 = azul) no progresso `p` (até 0,44).
static func _intro_who(p: float) -> int:
	return 1 if p < 0.22 else 0


## Progresso da apresentação do round 1 (0 a 1), ou -1 fora dela.
func _intro_p() -> float:
	if _act.is_empty() or not bool(_act.get("intro", false)):
		return -1.0
	return float(_act["p"])


## Legenda na tela por `t` segundos. `big`: entra grande no meio do quadro (nocaute, knockdown)
## antes de assentar na faixa de cima.
func _say(text: String, t: float, big: bool = false) -> void:
	_caption = I18n.t(text)
	_caption_t = t
	_cap_age = 0.0
	_cap_big = big
	_cap_rule = false


## Decisão de quem manda na luta (árbitro, médico): a transmissão enxuta também mostra.
func _say_rule(text: String, t: float, big: bool = false) -> void:
	_say(text, t, big)
	_cap_rule = true


# --- Fila e estado -------------------------------------------------------------------------

## O motor entrega o estado depois do lance. A exibição só o aplica no contato;
## na passagem rápida o mesmo estado é consumido sem tocar os efeitos.
func _damage_state(b: Dictionary) -> void:
	var hit: bool = b.get("type") in ["golpe", "gnp"] and bool(b.get("hit", false))
	var victim := 1 - int(b.get("side", -1))
	for i in 2:
		var r: Rig2D = rigs[i]
		var before := r.cut
		if b.has("marks"):
			r.face_marks = FightDamage.unpack_marks(int(b.marks[i]))
		if b.has("winded"):
			r.winded = clampf(float(b.winded[i]), 0.0, 1.0)
			r.sting = clampf(float(b.sting[i]), 0.0, 1.0)
		if b.has("cut"):
			r.cut = maxf(before, float(b["cut"][i]))
		if b.has("head"):
			r.bruise = maxf(r.bruise, clampf(float(b["head"][i]) / 2.5, 0.0, 1.0))
		if b.has("swell"):
			# O olho que o motor diz que está fechando incha no rosto também.
			r.swelling = clampf(float(b["swell"][i]) / 1.5, 0.0, 1.0)
			r.bruise = maxf(r.bruise, r.swelling * 0.83)
		if b.has("body"):
			r.body_dmg = maxf(r.body_dmg, clampf(float(b["body"][i]), 0.0, 1.0))
		if b.has("legs"):
			if b.has("calf"):
				r.calf_dmg = float(b["calf"][i])
			r.leg_dmg = maxf(r.leg_dmg, clampf(float(b["legs"][i]), 0.0, 1.0))
			r.thigh_dmg = clampf(float(b["legs"][i]) - r.calf_dmg, 0.0, 1.0)
		var zone := String(b.get("z", "head"))
		var power := float(b.get("dmg", 0.3))
		if hit and victim == i and zone == "body" and not b.has("body"):
			r.body_dmg = minf(1, r.body_dmg + 0.04 + power * 0.08)
		if hit and victim == i and zone == "leg" and not b.has("legs"):
			r.leg_dmg = minf(1, r.leg_dmg + 0.06 + power * 0.1)
			r.thigh_dmg = r.leg_dmg
		if r.cut > before:
			if before < 0.01:
				var sites := [Vector2(0.62, 0.38), Vector2(0.72, -0.13), Vector2(0.9, -0.27)]
				r.wound = sites[posmod(int(float(b["t"]) * 10) + int(r.face.get("texture_seed", 0)), sites.size())]
			r.bleed = minf(1.0, r.bleed + 0.18 + (r.cut - before) * 1.45)
		elif hit and victim == i and zone == "head" and r.cut > 0.0:
			r.bleed = minf(1.0, r.bleed + minf(0.15, power * r.cut * 0.13))
		if b.has("sites"):
			r.sites = b["sites"][i]
			r.flows = b["flows"][i] if b.has("flows") else []
			r.wound = FightDamage.SITES[int(b["source"][i])]
		if b.has("bleed"):
			r.bleed = float(b["bleed"][i])
		if b.has("residual"):
			r.residual = float(b["residual"][i])
			r.guard_load = float(b["load"][i])
		_wound(b, i)


# --- Feridas ponto por ponto (4.63) -------------------------------------------------------
# `r.harm` é o rosto de cada um (`fight_wounds.gd`): cortes, olhos, nariz e boca com lugar e tamanho. Na luta jogada a folha
# vem pronta no lance; na assistida o rosto sai dos números da simulação. Entre um lance e outro ele sangra, seca e incha
# aqui mesmo, com a mesma conta do motor.

var _harm_page := [[], []]
var _harm_news := [-1, -1]
var _harm_tape := [[], []]
var _harm_tape_at := [-9.0, -9.0]
## Segundo da luta que o rosto da luta assistida já viveu.
var _harm_clock := [0.0, 0.0]


func _fresh_harm() -> void:
	for i in 2:
		var r: Rig2D = rigs[i]
		var f: Fighter = _fgt[i]
		r.harm = Rig2D.Wounds.new("boxe" if boxing else "mma", hash([_fgt[0].id, _fgt[1].id, i, "rosto"]))
		r.harm.skin_of(f.id, f.wear / 12.0)
		_harm_page[i] = []
		_harm_news[i] = -1
		_harm_clock[i] = 0.0


func _wound(b: Dictionary, i: int) -> void:
	var r: Rig2D = rigs[i]
	if r.harm == null:
		return
	if b.has("harm"):
		# A mesma folha serve a vários lances: só a nova entra, e daí o rosto continua andando sozinho.
		if not is_same(b.harm[i], _harm_page[i]):
			_harm_page[i] = b.harm[i]
			r.harm.read(b.harm[i])
	else:
		if b.get("type", "") == "round":
			_harm_clock[i] = 0.0
			if int(b.get("n", 1)) > 1:
				r.harm.rest(60.0)
				r.harm.treat(0.55)
		else:
			# A luta assistida anda mais depressa que a tela: o rosto vive os segundos que não passaram aqui.
			var left := clampf(float(b.get("t", 0.0)) - float(_harm_clock[i]), 0.0, 60.0)
			_harm_clock[i] = maxf(float(_harm_clock[i]), float(b.get("t", 0.0)))
			while left > 0.4:
				r.harm.step(minf(4.0, left), 0.30 + 0.70 * float(_effort_target[i]), _face_up(i))
				left -= 4.0
		r.harm.follow(b, i, _striking_hand(b))
	var own := r.harm.old_sides()
	for k in 4:
		if own[k] != 0.0:
			r.wear.sides[k] = own[k]


## O membro de quem bateu: 1 é o direito dele, -1 o esquerdo.
func _striking_hand(b: Dictionary) -> float:
	if b.has("hand"):
		return float(b.hand)
	var side := int(b.get("side", -1))
	if side < 0 or side > 1:
		return 0.0
	var stances: Variant = b.get("stances")
	var left: bool = int(stances[side]) == 1 if stances is Array and stances.size() == 2 else _southpaw(side)
	var rear := -1.0 if left else 1.0
	if b.get("type", "") == "gnp":
		var arm := String(_act.get("arm", "")) if is_same(_act.get("b"), b) else ""
		return -rear if arm.left(1) == (rigs[side] as Rig2D).lead() else rear
	return -rear if String((CONTACT.get(String(b.get("k", "")), ["R"]) as Array)[0]).begins_with("L") else rear


## De costas na lona o sangue corre para trás.
func _face_up(i: int) -> bool:
	return st.get("pos", "") == "chao" and int(st.get("top", -1)) != i and st.get("g", "") != "costas"


func _live_harm(delta: float) -> void:
	for i in mini(2, _fgt.size()):
		var r: Rig2D = rigs[i]
		if r.harm == null:
			continue
		r.harm.step(delta, 0.30 + 0.70 * float(_effort_target[i]), _face_up(i), _between or _ended)
		_harm_clock[i] = float(_harm_clock[i]) + delta
		if _between:
			r.harm.mop(1.0 - exp(-delta * Rig2D.Wounds.MOP))


## A folha do rosto para a fita da reprise. Quadros seguidos dividem a mesma, que só muda com um golpe ou a cada meio segundo.
func _harm_sheet(i: int) -> Array:
	var w: Rig2D.Wounds = (rigs[i] as Rig2D).harm
	if w == null:
		return []
	if int(_harm_news[i]) != w.news or absf(_rec_clock - float(_harm_tape_at[i])) > 0.5:
		_harm_news[i] = w.news
		_harm_tape_at[i] = _rec_clock
		_harm_tape[i] = w.sheet()
	return _harm_tape[i]


## Se a transmissão saltar a preparação, registra o lance uma única vez.
func _settle_strike() -> void:
	if _act.has("flight"):
		# O motor ainda não decidiu este golpe. Quem corta a cena descarta o gesto.
		_act = {}
		return
	if _act.get("type") == "queda" and _act.b.get("ok", false) and not _act.hit:
		_damage_state(_act.b)
		_act.hit = true
		return
	if _act.get("type", "") not in ["golpe", "gnp"] or _act.get("hit", false):
		return
	_record_strike(int(_act["side"]), _act["b"])
	_damage_state(_act["b"])
	_act["hit"] = true


## O placar só muda quando o gesto termina de chegar. Os lances pulados
## pela aceleração usam o mesmo contador durante a aplicação silenciosa.
func _record_strike(side: int, b: Dictionary) -> void:
	_duel.observe(b)
	if not boxing and not AppSettings.reduce_motion:
		_response.observe(b)
	event_shown.emit(b)
	var row: Dictionary = _stat[side]
	_last_target[1 - side] = b.get("z", "head")
	_threw_at[side] = _time
	_read_at[1 - side] = _time
	row["a"] = int(row.get("a", 0)) + 1
	if not bool(b.get("hit", b["type"] == "gnp")):
		return
	row["g"] = int(row["g"]) + 1
	var zk := String({"head": "h", "body": "c", "leg": "p", "legs": "p"}.get(String(b.get("z", "head")), "h"))
	row[zk] = int(row.get(zk, 0)) + 1


func _apply_state(b: Dictionary, silent: bool) -> void:
	# A TV usa a base no instante do golpe, também ao trocar de câmera.
	# Um lance automático ou antigo volta à guarda natural da ficha.
	if archive_clip and not boxing and _fgt.size() == 2 and (b.has("stances") or not _archive_stances.is_empty()):
		var pair: Variant = b.get("stances")
		_archive_stances = pair if pair is Array and pair.size() == 2 else []
		for i in 2:
			(rigs[i] as Rig2D).southpaw = _southpaw(i) != spatial_view
	var was_cage := bool(st.get("cage", false))
	st = {"pos": String(b["pos"]), "g": String(b["g"]), "top": int(b["top"]), "cage": bool(b["cage"]), "dist": int(b["dist"])}
	for field: String in ["space", "move", "mover", "lane", "angle", "hold"]:
		if b.has(field):
			st[field] = b[field]
	if b.has("stamina"):
		stamina = b["stamina"].duplicate()
		_effort_target = b.get("effort", [0.0, 0.0]).duplicate()
	if b.has("rock"):
		rock = b["rock"].duplicate()
	var type := String(b["type"])
	var side := int(b["side"])
	var pending := (type in ["golpe", "gnp"] and bool(b.get("hit", false))) or (type == "queda" and bool(b.get("ok", false)))
	_duel.plan(b, rigs, stamina, rock)
	if silent or not pending:
		_damage_state(b)
	if type not in ["golpe", "gnp"] and not b.has("bridge"):
		event_shown.emit(b)
	if bool(st["cage"]) and (not was_cage or b.get("switch", false)) and side >= 0:
		# Quem leva para a grade empurra o outro: a grade fica atrás de quem é empurrado.
		_cage_side = -1.0 if int(b.get("control", side)) == 1 else 1.0
		if st.pos == "solto" and absf(float(st.get("space", 0.0))) > 0.7:
			_cage_side = signf(float(st.space))
		_fence_wob = 0.5
	if silent and side >= 0 and type in ["golpe", "gnp"]:
		_record_strike(side, b)
	if side >= 0 and type == "kd":
		_stat[side]["kd"] = int(_stat[side].get("kd", 0)) + 1
	if side >= 0 and type in ["queda", "mat_return"] and not b.has("bridge"):
		_stat[side]["qa"] = int(_stat[side].get("qa", 0)) + 1
		if type == "mat_return" or bool(b.get("ok", false)):
			_stat[side]["q"] = int(_stat[side]["q"]) + 1
	if side >= 0 and type == "fin":
		_stat[side]["sub"] = int(_stat[side].get("sub", 0)) + 1
	_tie_owner = int(b.get("control", -1))
	_tie_edge = clampf(float(b.get("tie", 0.0)), -1.0, 1.0)
	_pin_edge = clampf(float(b.get("pin", 0.0)), -1.0, 1.0)
	_grip = String(b.get("grip", ""))
	var load_pair: Array = b.get("grip_load", [])
	for i in 2:
		_forearms[i] = clampf(float(load_pair[i]), 0.0, 1.0) if load_pair.size() == 2 else 0.0
	if _tie_owner >= 0:
		_plum = int(b.get("plum_side", _tie_owner)) if _grip == "nuca" else -1
	match type:
		"round":
			for r: Rig2D in rigs:
				r.ko = false
			_last_contact = [{}, {}]
			_ground_hand = ["", ""]
			_impact_momentum = [0.0, 0.0]
			if int(b.get("n", 1)) > 1:
				_stat = [{"g": 0, "q": 0, "a": 0, "kd": 0, "h": 0, "c": 0, "p": 0}, {"g": 0, "q": 0, "a": 0, "kd": 0, "h": 0, "c": 0, "p": 0}]
			_stat_r = int(b.get("n", 1))
			rock = [0.0, 0.0]
			_keep_best()
			_round_now = int(b.get("n", 1))
			_best = {}
			_hl_pending = {}
			_between = false
			_medical_side = -1
			_ended = false
			_fall = {}
			_replayed = false
			_cx = 0.0
			mat_home()
			_roam = 0.0
			_roam_v = 0.0
			_roam_goal = 0.0
			_roam_left = 0.0
			_plum = -1
			_reset_stride()
			for i in 2:
				(rigs[i] as Rig2D).dir = 1.0 if i == 0 else -1.0
		"fim_round":
			_between = true
			mat_home()
			_bt = 0.0
			_rs_eng = b.get("rs", [])
			_stab = {}
			var next := int(b.get("n", 1)) + 1
			if not silent and _fgt.size() == 2:
				_present_round(next)
			else:
				_girl_n = next
		"medico":
			_medical_side = side
		"clinch":
			_plum = int(b.get("plum_side", side)) if bool(b.get("plum", false)) else -1
		"solta":
			_plum = -1
		"fim":
			_ended = true
			_winner = side
			fin_at = float(b.get("t", -1.0))
			_method = "medical" if b.get("medical", false) else String(b.get("m", ""))
			if boxing and _method in ["DU", "DD", "DM"]:
				_method = "DEC"
			elif _method == "SR":
				# Luta anulada: os dois esperam no centro, como num empate.
				_method = "EMP"
			_follow = int(b.get("follow", 0)) if _method == "KO" and not boxing else 0
			_follow_hit = 0
			_walk = bool(b.get("walk", false))
			_blows.clear()
			_hunt = 0
			if _method == "KO" and not boxing and not silent and side >= 0 and direct_side() == side and not AppSettings.reduce_motion:
				# Quem controla o atleta decide se vai para cima. O lance guarda o que ele fez, para o replay repetir.
				_hunt = clampi(_follow + 1, HUNT_LEAST, HUNT_MOST)
				_follow = 0
				b["follow"] = 0
			_fin_how = String(b.get("how", ""))
	if silent and type == "fim":
		_caption_for(b)


## O lance leva a dupla da luta em pé para a lona, ou de volta.
func _moves_house(b: Dictionary) -> bool:
	return spatial_view and not boxing and (String(b.get("pos", "")) == "chao") != (String(st.get("pos", "")) == "chao")


## O tipo do último lance que entrou na tela.
var _last_type := ""
## Cada salto em que o que veio antes não foi mostrado: a vista 3D corta a imagem, em vez de deslizar os dois até lá.
var leaps := 0
## Lances que já explicam, sozinhos, como a dupla trocou de altura.
const CARRIES := ["queda", "puxa_guarda", "mat_return", "kd", "pega_pescoco", "segura_chute", "levanta", "round", "fim_round", "fim", "falta", "medico"]


## A passagem que falta quando o lance já começa no chão e a tela ainda está em pé (ou o contrário): uma queda, ou o levantar. Não
## conta no placar nem na narração. Vazio quando o próprio lance, ou o de antes, mostra como eles chegaram lá.
func _bridge(b: Dictionary) -> Dictionary:
	if archive_clip or _ended or _between or AppSettings.reduce_motion or _last_type in ["", "round", "kd", "fim"] \
			or String(b.get("type", "")) in CARRIES or not _moves_house(b):
		return {}
	var out := b.duplicate()
	for key: String in ["hit", "dmg", "cut", "head", "k", "gk", "z", "def", "quality", "sub", "stage", "rock", "attempt", "partial", "due", "hand"]:
		out.erase(key)
	out.bridge = true
	if String(b.pos) == "chao":
		out.merge({"type": "queda", "side": clampi(int(b.top), 0, 1), "ok": true, "td": "duas_pernas"}, true)
	else:
		out.merge({"type": "levanta", "side": 1 - clampi(int(st.get("top", 0)), 0, 1)}, true)
	return out


func _start(b: Dictionary) -> void:
	var bridge := _bridge(b)
	if not bridge.is_empty():
		_queue.push_front(b)
		b = bridge
	_last_type = String(b["type"])
	_prev = st.duplicate()
	_apply_state(b, false)
	var type := String(b["type"])
	if type == "fin":
		_last_fin = b
	var k := String(b.get("k", ""))
	var d: float = DUR.get(type, 0.5)
	if type == "golpe":
		d = DUR["giro"] if k in SPINS else (DUR["chute"] if k in KICKS else DUR["golpe"])
		# Dentro da combinação o golpe sai mais curto, emendado no anterior (sem voltar à guarda).
		if int(b.get("ci", 0)) > 0:
			d *= 0.82 if k in KICKS else 0.78
		if b.has("intercept"):
			d *= 0.92 if b.intercept == "check" else 0.84
	elif type == "aperta":
		d = (0.94 if b.get("sub", "") in FightEngine.CHOKES else 0.66) - 0.082 * float(b.get("leverage", 0.0))
	elif type == "disputa":
		d = 0.93 if b.attempt == "sobe" and b.get("partial",false) else (0.61 if b.attempt == "trava" else (1.05 if b.attempt == "troca" else 0.74))
	elif type == "solta" and b.get("exit", "") == "giro":
		d = 0.74
	elif type == "levanta" and spatial_view and not boxing and _prev.pos == "chao" and st.pos == "solto" and not AppSettings.reduce_motion:
		d = RISE_S
	elif type == "queda" and spatial_view and not boxing and not AppSettings.reduce_motion:
		d = FALL_S
	elif type == "gnp" and spatial_view and not boxing and not AppSettings.reduce_motion:
		d = POUND_S
	if type in ["golpe", "gnp"]:
		# A duração vem do atleta naquele momento. O quadro de contato
		# permanece na fase da técnica, inclusive na reprodução lenta.
		d *= clampf(0.01 * float(b.get("cadence", 100)), 0.88, 1.37)
		if k.begins_with("jab"):
			d *= 0.94
		elif k in SPINS or k in ["overhand", "superman", "chute_alto"]:
			d *= 1.07
		elif type == "gnp":
			d *= 0.98 + 0.12 * float(b.get("posture", 0.5))
	if type == "falta" and _foul_stops(b):
		# O relógio para, o árbitro entra no meio e quem sofreu respira.
		d = 3.2 if int(b.get("pts", 0)) > 0 else 2.4
	if b.get("direct", false) or (type == "round" and direct_side() >= 0):
		# Caber na recuperação da técnica. Em especial, a câmera da
		# transmissão não pode segurar o gesto seguinte do jogador.
		match type:
			"golpe":
				# O giro precisa do corpo inteiro. No teto da mão ele passava do dobro da velocidade real.
				d = minf(d, 0.80 if k in SPINS else (0.64 if k in KICKS else (0.34 if k.begins_with("jab") else 0.44)))
			"gnp":
				d = minf(d, 0.43)
			"queda":
				var caught: bool = not b.get("ok", false) and not _queue.is_empty() and _queue[0].type == "pega_pescoco"
				d = minf(d, 0.44 if caught else 1.05)
			"levanta", "mat_return", "puxa_guarda":
				d = minf(d, 1.05)
			# A primeira disputa do motor chega em 0,80 s, mesmo se
			# a pegada saiu da defesa de uma queda no mesmo instante.
			"pega_pescoco":
				d = 0.30
				if int(st.top) < 0 and not _queue.is_empty() and _queue[0].type == "fin":
					st.top = _queue[0].top
					st.g = _queue[0].g
			"fin":
				d = 0.38 if _headlock else 0.62
			"aperta":
				d = 0.48
			"escapa":
				d = 0.36
			"round":
				# O relógio só anda depois da saída do canto: há tempo para o sinal do árbitro.
				d = 0.75 if spatial_view and not boxing and not AppSettings.reduce_motion else 0.08
			"estudo", "move", "pausa":
				d = 0.08
	var count := 0
	if boxing and (type == "kd" or (type == "fim" and _method == "KO")):
		# Quem joga cai com a contagem aberta até dez: `count_to` encurta quando ele fica de pé. Contado até o fim, o
		# corpo já está na lona e o encerramento não o derruba outra vez.
		count = 10 if type == "fim" else clampi(int(b.get("count", 8)), 8, 10 if b.get("live", false) else 9)
		if b.get("counted", false):
			count = 0
		d = COUNT_IN + float(count) + COUNT_OUT if count > 0 else 2.6
	var kicked := String(_act.get("type", "")) == "golpe" and int(_act.get("side", -1)) == int(b["side"]) and String((_act.b as Dictionary).get("k", "")).begins_with("chute")
	_act = {"type": type, "side": int(b["side"]), "b": b, "p": 0.0, "dur": d, "hit": false}
	if b.has("flight"):
		_act["flight"] = int(b.flight)
		_act["left"] = float((_direct.get("incoming", {}) as Dictionary).get("left", 0.1))
		_act["span"] = maxf(float(_act.left), 0.05)
	_time_blow()
	if not boxing and type == "golpe" and st.pos == "solto" and b.has("tecnica"):
		var variant := String(b.tecnica)
		if Variation.LOAD.has(variant) and FightEngine.Pilot.Striking.family(variant) == k and b.get("z","head") == ("leg" if variant == "chute_travao" else "head"):
			_act.tecnica = variant
	if count > 0:
		_act["count"] = count
		if b.get("live", false):
			_act["rise"] = 0.0
			_act["lean"] = 0.0
	if st.pos != "chao":
		_ground_hand = ["", ""]
	elif type in ["gnp", "golpe"]:
		# A rajada inteira pode compartilhar o mesmo segundo do motor.
		# A mão de apoio fica livre no lance seguinte, nunca no meio dele.
		var side := clampi(int(b["side"]), 0, 1)
		var hitter: Rig2D = rigs[side]
		var hand := String(_ground_hand[side])
		if hand == "":
			hand = hitter.rear() + "a"
		elif b.get("gk", "") != "joelhada":
			hand = "fa" if hand == "na" else "na"
		if b.has("hand"):
			# Na luta jogada o motor já disse qual mão bateu: o corte sai do lado dela.
			hand = (hitter.rear() if (int(b.hand) > 0) != _southpaw(side) else hitter.lead()) + "a"
		_act["arm"] = hand
		if b.get("gk", "") != "joelhada":
			_ground_hand[side] = hand
	if _prev["pos"] == "chao" and st["pos"] == "chao" and type in ["passa", "repoe", "raspa"]:
		_act["from_floor"] = []
		for r: Rig2D in rigs:
			_act["from_floor"].append([r.pose.duplicate(), r.px, r.dir])
	# Guarda a pose que a pessoa realmente viu; a saída do solo não deve
	# esperar a chave de estado para saltar diretamente à guarda em pé.
	if type == "levanta" and _prev.pos == "chao":
		_act["from_rise"] = []
		for r: Rig2D in rigs:
			_act.from_rise.append([r.pose.duplicate(), r.px, r.dir])
	if not type in ["fin", "escapa", "fim", "pega_pescoco", "aperta"]:
		_sub = {}
	if not type in ["fin", "pega_pescoco"]:
		_headlock = false
	if type == "golpe" and bool(b.get("hit", false)):
		_last_k = k
	if type == "golpe" and String(st["pos"]) != "chao":
		_breath_sound(int(b["side"]), k, d)
	if type in ["golpe", "finta"] and String(st["pos"]) == "solto":
		_eng_side = clampi(int(b["side"]), 0, 1)
		var idle_gap := _idle_gap(int(st["dist"]))
		_eng_gap = _strike_gap(b) if type == "golpe" else maxf(HIT_GAP["chute"], idle_gap - 0.9) + _duel.miss_gap
		if type=="finta" and b.get("measure",false) and not boxing and direct_side()<0 and not AppSettings.reduce_motion:
			# Quem mede ocupa com um passo só o espaço à frente. O
			# adversário não é deslocado de encontro a uma falsa batida.
			var pace := (0.86 - 0.52*_duel.reach_edge[_eng_side])*_duel.mobility[_eng_side]
			_eng_gap = maxf(4.74, idle_gap-pace) + _duel.miss_gap
			_act.dur = maxf(float(_act.dur),0.589+0.071*float(_strain[_eng_side]))
			_act.measure = true
		_eng_share = 1.0 if _act.get("measure",false) else _duel.entry
		if spatial_view and not boxing and type == "golpe" and not AppSettings.reduce_motion and not b.get("direct", false):
			# Na combinação o golpe seguinte já sai; só atrasa um pouco se ainda falta chão.
			var chained := int(b.get("ci", 0)) > 0 or b.has("intercept")
			_act["step_in"] = 0.34 if chained else 0.80
			_act["creep"] = 0.45 if chained else 0.0
			if k.begins_with("chute"):
				# A perna sai da lona um quarto de segundo antes de bater, e virar as costas leva o dobro. Com a da frente, o
				# pé de trás ainda junta antes.
				var hurry := 0.50 if k in SPIN_KICKS else (0.24 if chained else 0.30)
				if CONTACT.has(k) and String(CONTACT[k][0]).begins_with("L") and not chained:
					hurry += 0.10
				_act["wind"] = maxf(0.0, hurry - _contact_time(k) * float(_act.dur))
			elif CONTACT.has(k) and String(CONTACT[k][0]).ends_with("a"):
				_act["wind"] = punch_wind(k, chained, kicked, float(_act.dur))
	_act_n += 1
	_focus = -1
	_director_on(type, k)
	match type:
		"round":
			var n := int(b.get("n", 1))
			if n == 1 and intro and not AppSettings.reduce_motion and is_visible_in_tree():
				# Apresentação: cada um no seu canto, a câmera passa pelos dois, eles vêm ao centro.
				_act["dur"] = INTRO_S
				_act["intro"] = true
				# Antes de tudo, o locutor no meio do octógono (fora dos eventos de academia).
				_act["pre"] = LOC_S if production >= 1 else 0.0
				if tv_cuts():
					# Na transmissão com cortes vale o relógio dela: a ficha dos dois abre e cada trecho tem os seus segundos.
					_act["full"] = marquee()
					_act["tv"] = Opening.write(self, bool(_act.full))
					_act["line"] = 0
					_act["pre"] = Opening.CARD + float(_act.tv.host)
				# E antes do locutor, a caminhada de cada um pelo corredor (1.73).
				if walkout and production >= 1 and _fgt.size() == 2 and time_scale < 1.5:
					_wk = Walkout.new(self)
					_act["walk"] = _wk.total
				_loc_t = -Opening.CARD if _act.has("tv") else 0.0
				_loc_said = 0
				_intro_said = 0
				for i in 2:
					var r: Rig2D = rigs[i]
					r.px = (-CORNER_X if i == 0 else CORNER_X)
					r.pose = _relaxed(r)
					r.reset_feet()
					_pv[i] = {}
				ref.px = 0.0
				_focus = _intro_who(0.0)
				_camera(0.0, true)
				# Música de entrada enquanto o locutor chama e os dois vêm ao centro (na caminhada,
				# cada um entra com a dele).
				if _audible() and _wk == null:
					Sfx.music("entrada", 0.8)
			else:
				if spatial_view and not boxing and not AppSettings.reduce_motion and is_visible_in_tree() and time_scale <= 1.41:
					_set_out(OUT)
				_say("ROUND %d" % n, 1.3)
				_sound("sino_round", -6.0, "sino", 0.5)
		"fim_round":
			_say("FIM DO ROUND %d" % int(b.get("n", 1)), 1.3)
			_sound("sino_fim", -6.0, "sino", 0.5)
			mood.bell()
		"medico":
			_medical_side = int(b["side"])
			if bool(b.get("eye", false)):
				_say_rule("O olho fechou. O médico interrompe a luta." if b.get("stop", false) else "O médico examina o olho inchado e libera.", 2.0)
			else:
				_say_rule("O médico interrompe a luta." if b.get("stop", false) else "O médico libera a volta.", 2.0)
		"falta":
			_say_foul(b)
			if _foul_stops(b):
				_crowd_react("vaia" if int(b.get("pts", 0)) > 0 else "aplauso", -14.0)
		"finta":
			# Finta não ganha legenda (a transmissão não escreve isso na tela): quem lê é o corpo de
			# quem caiu nela, que fecha a guarda e recua.
			pass
		"aviso":
			_say("O árbitro pede ação no chão.", 1.3)
		"levanta":
			if b.get("referee", false):
				_say_rule("Sem ação no chão, o árbitro manda os dois levantarem.", 1.8)
		"kd":
			# O knockdown conserva a reação defensiva. Os olhos e a
			# postura não devem permanecer apagados até a volta à guarda.
			var down: Rig2D = rigs[1 - clampi(int(b["side"]), 0, 1)]
			down.wince = 1.0
			_say("KNOCKDOWN!", 1.6, true)
			_highlight(10.0)
			_shake = 1.0
			# Ao vivo a queda anda no tempo dela: câmera lenta em cima do golpe deixava o corpo de pé depois de apagado.
			_slowmo = FALL_HOLD if spatial_view and not boxing else 0.9
			_hype = 1.0
			if not press_preview:
				Sfx.vibrate(40)
			_crowd_react("grito", -3.0)
			_act["fall"] = _loose_body(1 - clampi(int(b["side"]), 0, 1), -1)
		"fim":
			_caption_for(b)
			if _method in ["DEC", "EMP"]:
				mood.bell()
			if count > 0:
				_caption_t = 0.0
			_hype = 1.0
			_end_t = 0.0
			_joy_told = false
			_ko_at = _rec_clock
			# O jeito de cair: o motor diz (apagou duro, de cara, desabou, de costas, o árbitro abraçou
			# em pé, curvado pela costela, sentado pela perna); lance antigo sai do último golpe.
			var lk := _last_k
			var style := String(b.get("ko", ""))
			if style != "":
				_ko_kind = {"costas": 0, "cara": 1, "desaba": 2, "apaga": 3, "em_pe": 4, "corpo": 5, "perna": 6, "chao": 0}.get(style, 0)
				if b.get("counted", false):
					# Não achou as pernas a tempo: fica no joelho, com a mão na lona, enquanto o juiz abre os braços.
					_ko_kind = 5
				if _follow > 0:
					# Os golpes depois do apagão: o lance dura o que eles precisam.
					_act["dur"] = DUR["fim"] + POUNCE_LEAD + POUNCE_STEP * float(_follow)
			elif lk in ["overhand_frente", "direto_passo", "gancho_longo", "cotovelada_volta", "direto_cruzado", "chute_lateral_alto", "cotovelada_passo", "gancho", "gancho_tras", "overhand", "cotovelada", "chute_alto", "chute_giratorio", "chute_rodado", "cotovelada_giratoria",
					"chute_pergunta", "chute_meia_lua", "chute_voador", "chute_gancho", "cotovelada_descendente"]:
				_ko_kind = [1, 3, 1, 0][_act_n % 4]
			elif lk in ["uppercut", "joelhada", "joelhada_voadora", "chute_corpo", "chute_machado", "chute_frontal_rosto", "chute_troca", "cotovelada_ascendente"]:
				_ko_kind = [2, 0, 2, 3][_act_n % 4]
			else:
				_ko_kind = [0, 3, 2, 0][_act_n % 4]
			if _method == "KO" and int(b["side"]) >= 0:
				var out: Rig2D = rigs[1 - int(b["side"])]
				out.ko = not b.get("counted", false)
				_awake_out = out.ko and tv_scenes() and _stays_awake(b, style, out)
				# O protetor normalmente fica preso. A exceção é estável no replay.
				if float(b.get("shock", 0.0)) > 1.55 and _hash01(_act_n, out.face.hash()) < 0.19:
					var jo := out.joints(0.0, 0.0, 1.0)
					var hp: Vector2 = jo["head"]
					_fx.append({"t": 0.0, "kind": "mouth", "x": hp.x, "y": -hp.y, "pw": 1.0, "v": -out.dir, "seed": _rng.randi() % 1000})
			if _method in ["KO", "TKO"]:
				_slowmo = 1.0
				_shake = 0.34 if _method == "KO" else 0.12
				_flash = 0.08 if _method == "KO" else 0.0
				_crowd_react("explode", 0.0)
				# Quem apagou em pé cai com peso; o som do corpo sai quando ele bate na lona.
				_fall = {}
				if int(b["side"]) >= 0 and _ko_kind != 4 and style != "chao" and not b.get("counted", false) and String(b.get("pos", "solto")) != "chao" \
						and float((rigs[1 - int(b["side"])] as Rig2D).pose.get("sit", 0.0)) < 0.5:
					_fall_begin(1 - int(b["side"]))
					if _follow > 0:
						_act["dur"] = float(_act["dur"]) + _pounce_at()
				if mat_stop():
					for blow: float in MAT_BLOWS:
						_sound_later(blow + 0.26, "gnp", -7.0, "hit", 0.05)
				if not boxing:
					# A transmissão fica ao vivo até o árbitro separar e quem venceu sair comemorando.
					_act["dur"] = maxf(float(_act["dur"]), _stop_time() + _live_after())
				if not boxing or not _fall.is_empty():
					# A queda ao vivo anda quase no tempo real (a câmera lenta fica para o replay): só o
					# instante do golpe desacelera.
					_slowmo = FALL_HOLD if spatial_view and not boxing else 0.35
			elif _method == "FIN":
				if tv_scenes():
					_act["dur"] = maxf(float(_act["dur"]), 1.6 * minf(1.0, time_scale) + _live_after())
				_crowd_react("explode", -3.0)
				if _fin_how in ["", "tap"]:
					_sound_later(0.14, "bate", -9.0, "bate")
					_sound_later(0.32, "bate", -11.0, "bate")
					_sound_later(0.50, "bate", -13.0, "bate")
		"fin":
			_begin_sub(b)
			if bool(b.get("lock", false)):
				_say(Styles.sub(String(b.get("sub", ""))).get("name", "Encaixe").to_upper(), 1.45)
				_hype = maxf(_hype, 0.7)
			elif int(b.get("chain", 0)) > 0:
				_say("EMENDOU!", 0.9)
		"aperta":
			# A briga pela finalização: a cena encaixada continua, mais apertada a cada etapa.
			if _sub.is_empty():
				_begin_sub(b)
				_sub["lock"] = true
			_hype = maxf(_hype, 0.75 + 0.1 * float(b.get("n", 1)))
		"solta":
			if bool(b.get("referee", false)):
				_say_rule("Pouca ação no clinch, o árbitro separa os dois.", 1.8)
		"clinch":
			if bool(b.get("switch", false)):
				_say("INVERSÃO NA GRADE" if _grip == "grade" else "TROCOU A PEGADA", 0.8)
			elif bool(b.get("survive", false)):
				_say("AMARROU PARA SE RECUPERAR", 1.1)
		"pega_pescoco":
			_headlock = true
			_begin_sub(b)


## Prepara a cena da finalização do lance `b` (tentativa, ou a pegada de pescoço que vem antes).
func _begin_sub(b: Dictionary) -> void:
	_sub = {}
	if String(st["pos"]) != "chao" or int(st["top"]) < 0:
		return
	var a := clampi(int(b["side"]), 0, 1)
	var key := SubScenes.key_for(String(b.get("sub", "")), int(st["top"]) == a, String(st["g"]), _headlock)
	_sub = {"key": key, "technique": String(b.get("sub", "")), "a": a, "lock": bool(b.get("lock", false)), "s": st.duplicate(), "sprawl": _headlock}


## Quem jogou o exame já leu a resposta do médico na tela (`doctor_exam.gd`).
var exam_told := false


func _caption_for(b: Dictionary) -> void:
	if b.get("medical", false):
		# A linha sai antes de o nome do vencedor entrar no mesmo lugar.
		if not exam_told:
			_say_rule("O médico interrompe a luta." if _medical_side >= 0 else "FIM DE LUTA", 4.5)
		exam_told = false
		return
	var m := String(b.get("m", ""))
	if m == "FIN" and String(b.get("how", "")) == "sleep":
		_say("FINALIZAÇÃO TÉCNICA", 99.0, true)
		return
	_say({"KO": "NOCAUTE!", "TKO": "NOCAUTE TÉCNICO!", "FIN": "FINALIZAÇÃO!"}.get(m, "FIM DE LUTA"), 99.0, true)


# --- Quadro a quadro -----------------------------------------------------------------------

func _process(delta: float) -> void:
	_capture_frame = {}
	if rigs.is_empty():
		return
	_take_shoves()
	if AppSettings.reduce_motion:
		_shake = 0.0
		_kick = 0.0
		_kick_v = 0.0
		_slowmo = 0.0
		_hitstop = 0.0
		_flash = 0.0
		_punch = 0.0
	var manual := direct_side() >= 0 and not _ended and not in_replay() and not _between
	var dt := delta * (0.35 if _slowmo > 0.0 and not manual else 1.0)
	_slowmo -= delta
	_cap_age += delta
	score_age = score_age + delta if _score_visible() else 0.0
	_rt += delta
	_tick_versus(delta)
	if not _stab.is_empty():
		_stab["t"] = float(_stab["t"]) + delta
		if float(_stab["t"]) > STAB_S:
			_stab = {}
	_flash = maxf(0.0, _flash - delta * 5.0)
	_wipe = maxf(0.0, _wipe - delta)
	_snd_t = maxf(0.0, _snd_t - delta)
	_tick_sound(delta)
	_punch = maxf(0.0, _punch - delta * 3.5)
	_hype = maxf(0.0, _hype - delta * 0.2)
	if not replay.is_empty():
		_time += dt
		_play_replay(delta)
		return
	_fan_energy = lerpf(_fan_energy, _hype, 1.0 - exp(-delta * 8.5))
	# Intervalo: o melhor momento do round, enquanto eles vão para o canto. Só passa um lance
	# que valha o replay; a entrada corre quase no ritmo da luta e a câmera lenta fica no contato.
	if _corner_on() and _bt >= 0.5 and not _best.is_empty() and not bool(_best.get("played", false)) and _queue.is_empty() \
			and production >= 1 and time_scale < 2.0 and not AppSettings.reduce_motion and _medical_side < 0:
		_best["played"] = true
		var at := float(_best["at"])
		if float(_best.get("score", 0.0)) >= REEL_MIN:
			_start_replay(_best["frames"], [[at - REEL_LEAD, at + REEL_TAIL, REEL_SPEED, at - 0.1]], {"hl": true, "snap": _frame(0.0)})
		if not replay.is_empty():
			_caption_t = 0.0
			return
	# Frear só a fração de tempo que resta do contato. Um toque de
	# 8 ms não pode travar 33 ms num celular a 30 Hz. O corpo já cede
	# durante o impacto, sem congelar junto com a luva.
	if _hitstop > 0.0 and delta > 0.0:
		var held := minf(delta, _hitstop)
		_hitstop -= held
		dt *= 1.0 - 0.55 * held / delta
	_time += dt
	if _ended:
		_end_t += dt
		_tick_announce(dt)
		_tick_follow()
	# No ritmo normal uma série não vira uma corrida para esvaziar a fila.
	# Acelera levemente só quando já há mais de um lance esperando.
	var backlog := float(_queue.size())
	var speed := time_scale * (1.0 + 0.22 * backlog)
	if time_scale <= 1.0:
		speed = time_scale * (1.0 + minf(0.085, 0.034 * maxf(0.0, backlog - 2.0)))
	if manual and not _act.get("intro", false):
		speed = time_scale * (1.0 + minf(0.50, 0.24 * backlog))
	if spatial_view and not boxing and _act.get("type", "") == "golpe" and is_equal_approx(time_scale, AppSettings.FIGHT_MOTION[0]):
		speed *= BLOW_PACE
	# A contagem acompanha a velocidade que a pessoa escolheu, mas
	# o acúmulo de golpes na fila não encurta o exame do árbitro.
	if _act.has("count"):
		speed = minf(2.0, time_scale)
	# A fila não pode encurtar a fala e fazer um canto anunciar o outro.
	if _act.get("intro", false) and not _walk_on() and time_scale <= 1.41:
		speed = minf(1.0, time_scale)
	elif time_scale > 1.41 and _act.get("intro", false):
		ring_voice.stop()
	_meet_flight(dt, manual)
	_follow_heads(dt)
	var outgoing := {}
	var receiving := {}
	var continuation := {}
	var posed_at_contact := false
	if not _act.is_empty():
		var shown_phase := float(_act.p)
		var adv := dt * speed / float(_act["dur"]) + float(_act.get("carry", 0.0))
		_act["carry"] = 0.0
		if _walk_on():
			_act["walk"] = maxf(0.0, float(_act["walk"]) - dt * speed)
			_wk.tick(dt * speed)
			adv = 0.0
			if float(_act["walk"]) <= 0.0:
				_walk_end()
		elif float(_act.get("pre", 0.0)) > 0.0:
			# Abertura do locutor: a apresentação espera ele terminar.
			_act["pre"] = maxf(0.0, float(_act["pre"]) - dt * speed)
			_loc_tick(dt * speed)
			adv = 0.0
		if _act.has("tv"):
			if adv > 0.0:
				adv = Opening.advance(float(_act.p), dt * speed, _act.tv.spans) - float(_act.p)
		elif bool(_act.get("intro", false)) and float(_act["p"]) > 0.56 and float(_act["p"]) < 0.8:
			# A encarada segura mais, com a tela de confronto no ar.
			adv *= 0.4
		elif float(_act.get("step_in", 0.0)) > 0.0:
			# No 3D ninguém se teletransporta: primeiro a passada até o alcance, depois o golpe.
			_act["step_in"] = float(_act.step_in) - dt * speed
			# `hold` e `sure` são de quem soca com o corpo inteiro (punch_flow_3d.gd): ele ainda caminha até o alcance, ou já saiu e
			# tem hora marcada para chegar.
			if not _act.get("hold", false) and not _act.has("sure") and _within_reach(speed):
				_act["step_in"] = 0.0
			else:
				adv *= float(_act.get("creep", 0.0))
		elif float(_act.get("wind", 0.0)) > 0.0:
			_act["wind"] = float(_act.wind) - dt * speed
			adv = 0.0
		if _act.has("flight"):
			# A mão anda no relógio do motor e espera a um triz do alvo enquanto ele não decide.
			var due := _contact_time(String(_act.b.k))
			adv = maxf(0.0, minf(due * (1.0 - float(_act.left) / float(_act.span)), due - 0.004) - float(_act.p))
		elif _act.has("run") and not bool(_act["hit"]):
			adv = dt * time_scale / float(_act.run)
		elif _act["type"] == "golpe" and not bool(_act["hit"]):
			# De longe o corpo tem mais chão para vencer: o golpe demora um pouco mais a chegar, em vez
			# de a mão disparar mais rápido que um soco de verdade. A conta é pela distância do motor,
			# para o 2D e o 3D ficarem no mesmo instante do lance.
			adv /= [1.12, 1.07, 1.0][clampi(int(st.get("dist", 1)), 0, 2)]
		_act["p"] = float(_act["p"]) + adv
		if not bool(_act["hit"]) and _act["type"] in ["golpe", "gnp"] and float(_act["p"]) >= _contact_time(String(_act["b"].get("k", ""))):
			# Mesmo a 30 Hz, desenha a extensão exata. Devolve o resto do passo no próximo quadro.
			var at := _contact_time(String(_act["b"].get("k", "")))
			_act["carry"] = float(_act["p"]) - at
			_act["p"] = at
			# Mede o vetor da própria luva/canela no último passo, antes de
			# travar a articulação. Ignora poses sem uma ponta definida.
			var striker := clampi(int(_act.side), 0, 1)
			_act["last_tip"] = _strike_tip(striker, String(_act.b.get("k", "")))
			var defender: Rig2D = rigs[1 - striker]
			_act["last_target"] = _impact_center(defender, defender.joints(0.0, 0.0, 1.0), String(_act.b.get("z", "head")))
			_animate(dt)
			posed_at_contact = true
			# Quem já tem outro golpe engatilhado recolhe a perna do chute mais depressa.
			_act["linked"] = not _queue.is_empty() and _queue[0].type == "golpe" and int(_queue[0].side) == int(_act.side)
			_impact()
			_seen_shift = Vector3.INF
		# A projeção machuca na chegada à lona, no mesmo limiar da
		# batida em _takedown. Pular a cena liquida o contato uma vez.
		if _act.type == "queda" and not _act.hit and smoothstep(0.5, 0.8, _act.p) > 0.6:
			_settle_strike()
		# Combinação: o golpe seguinte do mesmo lutador sai antes do anterior voltar inteiro.
		var release := 0.755 if _act.b.get("k", "") in KICKS else (0.72 if _act.type == "gnp" else 0.695)
		if _act.type == "golpe" and _act.hit and not _queue.is_empty() and _queue[0].type == "golpe" and st.pos == "solto":
			release = _combination_release(_act.b,_queue[0],release)
		var chain := not posed_at_contact and bool(_act.hit) and String(_act["type"]) in ["golpe", "gnp"] and float(_act["p"]) >= release and _queue.size() > 0 \
			and String((_queue[0] as Dictionary)["type"]) == String(_act["type"]) and int((_queue[0] as Dictionary)["side"]) == int(_act["side"])
		# A resposta parte da defesa, com o rival ainda recolhendo o braço.
		# A guarda do defensor é o quadro inicial do golpe dele.
		var interrupt: bool = not posed_at_contact and _act.type == "golpe" and _act.hit and _act.p >= 0.66 and not _queue.is_empty() and _queue[0].has("intercept") and _queue[0].side != _act.side
		interrupt = interrupt or (not posed_at_contact and _trades())
		var cut := bool(_act.get("cut", false))
		if cut and not _queue.is_empty() and _queue[0].type == "golpe":
			interrupt = true
		# Se a queda já chegou junto com o golpe, transfere o corpo à
		# física durante a reação. Antes, ele voltava à guarda e só
		# então começava a cair. A gravação ainda contém o contato.
		var drop := false
		if not posed_at_contact and _act.type == "golpe" and _act.hit and _act.b.get("hit", false) and st.pos == "solto" and not _queue.is_empty():
			var next: Dictionary = _queue[0]
			var ko: bool = next.type == "fim" and next.get("m", "") in ["KO", "TKO"] and next.get("ko", "") not in (["em_pe", "chao"] if spatial_view and not boxing else ["em_pe", "corpo", "perna", "chao"]) and not next.get("medical", false)
			var elapsed := (float(_act.p) - _contact_time(String(_act.b.get("k", "")))) * float(_act.dur)
			drop = int(next.side) == int(_act.side) and (ko or next.type == "kd") and elapsed >= (0.033 if ko and spatial_view and not boxing else 0.071)
		if float(_act["p"]) >= 1.0 or chain or interrupt or drop or cut:
			if interrupt:
				outgoing = (rigs[int(_queue[0].side)] as Rig2D).pose.duplicate()
			elif chain and st["pos"] == "solto":
				outgoing = (rigs[int(_act["side"])] as Rig2D).pose.duplicate()
			if not outgoing.is_empty() and _act.type=="golpe" and st.pos=="solto" and not boxing and not AppSettings.reduce_motion and String(_act.b.get("k","")) not in SPINS and String(_queue[0].get("k","")) not in SPINS:
				# Continuam os dois corpos, inclusive o de quem recebeu.
				# Só a última ação entra na reprise, nunca uma cadeia de cópias.
				receiving = (rigs[1-int(_queue[0].side)] as Rig2D).pose.duplicate()
				continuation = motion_cue()
				if not continuation.is_empty():
					continuation.p = shown_phase
					continuation.erase("previous")
					continuation.origins = CombatMotion.exits(rigs)
			if (_act.type=="golpe" or _act.get("measure",false)) and not chain and not interrupt and not drop and _act.b.get("k", "") not in SPINS:
				_leave_guard(dt, shown_phase)
			var was_ko := String(_act["type"]) == "fim" and _method in ["KO", "TKO", "FIN"]
			if was_ko and _act.has("count"):
				_caption_for(_act.b)
			if _act.type == "escapa" and _act.b.get("direct", false):
				_sub = {}
			if String(_act["type"]) == "kd" and not _ended:
				for r: Rig2D in rigs:
					r.ko = false
				# Alguns recortes terminam aqui. Conserva a posição de
				# chegada também no quadro de espera da transmissão.
				var guard := String(_act.get("chase", ""))
				if guard != "":
					st.merge({"pos":"chao", "g":guard, "top":_act.side}, true)
					var down: Rig2D = rigs[1 - int(_act.side)]
					_cx = clampf(down.px + down.dir * 0.8, -bounds + 4.0, bounds - 4.0)
			if bool(_act.get("intro", false)):
				_away = _way_in(OUT_INTRO) if spatial_view and not boxing else 0.0
				_away_v = 0.0
				_say("ROUND 1", 1.2)
				_sound("sino_round", -6.0, "sino", 0.5)
				if _audible():
					Sfx.music("", 2.4)
			_act = {}
			_focus = -1
			if was_ko and not archive_clip and not _replayed and _hist.size() > 30 and not AppSettings.reduce_motion:
				roll_finish()
	# A lesão e a falta que o árbitro só avisa correm com a luta: legenda, sem virar um lance que
	# cortaria a passada dos dois.
	while _act.is_empty() and _queue.size() > 0 and _runs_on(_queue[0]):
		var aside: Dictionary = _queue.pop_front()
		_apply_state(aside, false)
		if aside.type == "falta":
			_say_foul(aside)
		elif aside.type == "limpa" and not boxing:
			# O sangue entrou no olho: a luva passa nele. Quem decide a hora é o motor.
			_acting._ask(int(aside.side), "limpa")
	if _act.is_empty() and _queue.size() > 0:
		if (_queue[0].type=="golpe" or _queue[0].get("measure",false)) and _queue[0].get("k", "") not in SPINS and outgoing.is_empty() and _guard_clock < _time-dt:
			_leave_guard(dt)
		_start(_queue.pop_front())
		if not outgoing.is_empty():
			_act["entry"] = outgoing
			if not continuation.is_empty():
				_act["other_entry"] = receiving
				_act["previous"] = continuation
	_tick_engage(dt)
	if not posed_at_contact:
		_animate(dt)
	_animate_ref(dt)
	aid.tick(self, dt)
	if _ended and not _joy_told and _winner >= 0 and _celebration_time() > 0.1 and _method not in ["DEC", "EMP", "medical"]:
		_joy_told = true
		event_shown.emit({"type": "comemora", "side": _winner})
	_animate_promoter(dt)
	_animate_coaches(delta)
	_animate_announcer(delta)
	_animate_girl(delta)
	if _iv != null:
		_iv.animate(delta)
	ring_voice.run(self)
	if _act.has("tv") and not _walk_on():
		_tv_calls()
	elif _intro_p() >= 0.0 and not _loc_on() and not _walk_on():
		_intro_calls(_intro_p())
	_tick_trail(dt)
	_director(delta)
	_camera(delta)
	_shake = maxf(0.0, _shake - delta * 2.5)
	_kick_v += (-160.0 * _kick - 16.0 * _kick_v) * delta
	_fence_wob = maxf(0.0, _fence_wob - delta * 1.6)
	_tension_step(delta)
	_kick = clampf(_kick + _kick_v * delta, -0.5, 0.5)
	_caption_t -= delta
	_tick_fx(delta)
	# Histórico em 30 amostras/s, limitado a 4,2 s; a animação segue a taxa da tela.
	_record_tick += dt
	# O contato pode cair entre duas amostras, mesmo numa tela de
	# 60 Hz. Guardar este quadro exato e reiniciar o intervalo nele.
	var key_pose: bool = posed_at_contact and not boxing and _act.get("type") == "golpe" and st.pos == "solto"
	if not archive_clip and (_record_tick >= 1.0 / 30.0 or _hist.is_empty() or key_pose or _near_contact()):
		if is_visible_in_tree():
			_record(_record_tick)
		_record_tick = 0.0
	queue_redraw()


## Troca franca: quem recebeu responde enquanto a mão do outro ainda está voltando. Sem isso cada um esperava o
## golpe do outro terminar inteiro, como numa luta por turnos. Quem ficou balançado demora mais.
func _trades() -> bool:
	if boxing or AppSettings.reduce_motion or st.pos != "solto" or _queue.is_empty():
		return false
	var next: Dictionary = _queue[0]
	if direct_side() >= 0:
		# Na luta jogada só o golpe que o motor já soltou no ar tem pressa de entrar na tela.
		if not next.has("flight"):
			return false
	elif not spatial_view:
		return false
	if _act.type != "golpe" or not _act.hit or next.type != "golpe" or int(next.side) == int(_act.side):
		return false
	var k := String(_act.b.get("k", ""))
	if k in SPINS or String(next.get("k", "")) in SPINS:
		return false
	var hurt := float(rock[clampi(int(next.side), 0, 1)])
	return float(_act.p) >= (TRADE_KICK if k in KICKS else TRADE_HAND) + 0.10 * hurt


## Emenda a troca de mãos quando a rotação do primeiro golpe já
## carregou o segundo. A mesma mão precisa dobrar antes de sair de novo.
static func _combination_release(first: Dictionary, next: Dictionary, fallback: float) -> float:
	if first.side != next.side or int(next.get("ci",0)) < 1:
		return fallback
	var start := String(first.get("k",""))
	var end := String(next.get("k",""))
	if not CONTACT.has(start) or not CONTACT.has(end) or start in SPINS or end in SPINS:
		return fallback
	var a := String(CONTACT[start][0])
	var b := String(CONTACT[end][0])
	if not a.ends_with("a") or not b.ends_with("a"):
		return fallback
	var reset := 0.0
	if not first.get("hit",false):
		reset = 0.032 if first.get("def","") in ["cover","block","parry"] else 0.078
	var point := 0.765 if a == b else (0.628 if start.begins_with("jab") else 0.672)
	return clampf(point + reset + 0.08 * float(first.get("recoil",0.0)),_contact_time(start)+0.145,0.87)


## Entrada e saída da troca: sobe depressa enquanto há golpe (ou finta) em pé no palco ou na fila;
## depois de um instante parado, desce devagar e os dois voltam a medir a distância.
func _tick_engage(dt: float) -> void:
	if String(st["pos"]) != "solto" or _ended or _between:
		_eng = move_toward(_eng, 0.0, dt * 4.0)
		return
	var busy := not _act.is_empty() and String(_act["type"]) in ["golpe", "finta"]
	if not busy and _queue.size() > 0:
		var nx: Dictionary = _queue[0]
		busy = String(nx["type"]) in ["golpe", "finta"] and String(nx.get("pos", "")) == "solto"
	if busy:
		_eng_hold = 0.0 if direct_side() >= 0 else 0.32
		_eng = move_toward(_eng, 1.0, dt * 7.0)
	else:
		_eng_hold -= dt
		if _eng_hold <= 0.0:
			_eng = move_toward(_eng, 0.0, dt * (4.0 if direct_side() >= 0 else 1.5))


const GRAVITY := 39.24


## Solução de dv/dt = g - k*v. O mesmo arco alimenta a pintura e o
## instante da mancha, sem depender da frequência dos quadros.
static func _flight(v: Vector2, t: float, drag: float) -> Vector2:
	var travel := (1.0 - exp(-drag * t)) / drag
	return v * travel + Vector2.DOWN * ((t - travel) * GRAVITY / drag)


## Um corte aberto solta um leque de gotas. Um raspão solta duas ou três.
static func _drop_count(f: Dictionary) -> int:
	return 2 + floori(19.0 * clampf(float(f.pw), 0.0, 1.0))


## Fragmentos do mesmo filamento saem em pares. A gota de trás é
## menor, perde velocidade antes e fica suspensa por mais tempo.
static func _drop_drag(sd: int, i: int) -> float:
	var parent := 0.29 + 0.71 * _hash01(sd + 59, i >> 1)
	var mass := parent if i % 2 == 0 else parent * (0.21 + 0.38 * _hash01(sd, i + 641))
	return 1.9 - 1.12 * mass


static func _landing_time(v: Vector2, height: float, t0: float, t1: float, drag: float) -> float:
	if _flight(v, t1, drag).y < height or _flight(v, t0, drag).y >= height:
		return INF
	# Refina somente no quadro que cruzou a lona. Conservamos o tempo que
	# sobrou no quadro, inclusive ao acelerar a transmissão.
	for i in 17:
		var mid := 0.5 * (t0 + t1)
		if _flight(v, mid, drag).y < height:
			t0 = mid
		else:
			t1 = mid
	return t1


static func _landing_x(v: Vector2, height: float, t0: float, t1: float, drag: float) -> float:
	var t := _landing_time(v, height, t0, t1, drag)
	return _flight(v, t, drag).x if is_finite(t) else INF


## Posição e ângulo do protetor. Perde energia na colisão e rola até parar.
static func _mouthguard(height: float, t: float, side: float) -> Vector3:
	var floor_y := maxf(0.0, height - 0.13)
	var speed := sqrt(5.2 * 5.2 + 2.0 * GRAVITY * floor_y)
	var land := (speed + 5.2) / GRAVITY
	var elapsed := maxf(0.0, t - land)
	var x := 3.4 * minf(t, land)
	var y := t * (0.5 * GRAVITY * t - 5.2)
	var spin := 16.0 * minf(t, land)
	if t >= land:
		var up := minf(speed * 0.26, 4.5)
		var flight := 2.0 * up / GRAVITY
		var air := minf(elapsed, flight)
		var roll := minf(maxf(elapsed - flight, 0.0), 0.24)
		y = floor_y + air * (0.5 * GRAVITY * air - up)
		x += 2.16 * air + 1.4 * roll * (1.0 - roll / 0.48)
		spin += 9.0 * air + 6.0 * roll * (1.0 - roll / 0.48)
	return Vector3(side * x, minf(y, floor_y), side * spin)


# A mesma trajetória serve para o voo e para a marca que fica na lona.
# Pingos pequenos perdem mais velocidade no ar. Os maiores carregam mais líquido.
static func _drop_velocity(f: Dictionary, index: int) -> Vector2:
	var sd := int(f.seed)
	var group := index >> 1
	var mass := (1.9 - _drop_drag(sd, index)) / 1.12
	var angle := float(f.get("angle", -0.25)) + (_hash01(sd, group + 7) - 0.5) * (1.13 - 0.38 * mass)
	var speed := (2.4 + 3.1 * _hash01(sd + 37, group)) * (0.53 + float(f.pw)) * (1.14 - 0.34 * mass)
	if index % 2 != 0:
		angle += (_hash01(sd, index + 643) - 0.5) * 0.26
		speed *= 0.82
	return Vector2(float(f.v) * cos(angle), sin(angle)) * speed * float(f.get("speed_k", 1.0)) + Vector2(float(f.get("drift", 0.0)), 0.0)


## A gota nasce no plano do rosto. A posição da câmera nesse instante
## é a base do voo e da marca. O operador pode girar antes de ela cair.
func _liquid_origin(r: Rig2D, fx: Dictionary) -> void:
	fx["depth"] = -float(r.pose.get("orbit", 0.0))
	if fx.kind in ["blood","drip"]:
		fx["source_side"] = rigs.find(r)
	if spatial_view and _seen_shift.is_finite() and fx.kind in ["blood", "sweat"] and not fx.get("mat", false):
		# Em volume a gota sai do ponto que encostou. A boca e o corte ficam a um palmo dele, do lado de fora.
		fx["x"] = _seen_shift.x
		fx["y"] = maxf(0.01, _seen_shift.y)
		fx["depth"] = -_seen_shift.z
		if _seen_core.is_finite():
			fx["core"] = _seen_core
		fx["yaw"] = 0.0 if AppSettings.reduce_motion or ring else _azimuth
		return
	# O desenho do atleta tem ainda um deslocamento no chão no grappling.
	fx["y"] = maxf(0.01, float(fx.y) - float(r.pose.get("zz", 0.0)) * 0.35 * (1.0 + float(fx.depth) / _lens_distance))
	fx["yaw"] = 0.0 if AppSettings.reduce_motion or ring else _azimuth


## Componente transversal do leque. O gancho imprime rotação e o raspão
## desvia para o lado. A gota que cai na vertical ainda pode sair do plano.
static func _drop_cross(f: Dictionary, n: int) -> float:
	if f.kind == "drip":
		return 0.0
	var sd := int(f.seed)
	var spread := (_hash01(sd, (n >> 1) + 69) - 0.5) * 0.87
	spread += float(f.get("twist", 0.0)) + (_hash01(sd, n + 801) - 0.5) * 0.16
	return spread * (1.1 + 3.2 * float(f.pw)) * float(f.get("speed_k", 1.0))


static func _spray_depth(f: Dictionary, n: int, dx: float, t: float = -1.0) -> float:
	var base := float(f.get("depth", 0.0))
	if not f.get("film", false):
		return base + 0.49 * (_hash01(int(f.seed), n + 69) - 0.5) * absf(dx)
	var drag := _drop_drag(int(f.seed), n)
	var travel := (1.0 - exp(-drag * t)) / drag if t >= 0.0 else absf(dx) / maxf(absf(_drop_velocity(f,n).x), 0.001)
	return base + _drop_cross(f, n) * travel


func _liquid_pos(f: Dictionary, dx: float, height: float, depth: float) -> Vector2:
	var ground := Vector2(float(f.x) + dx, depth).rotated(-float(f.get("yaw", 0.0)))
	return _proj(ground.x, height, ground.y)


func _spot(x: float, width: float, seed_v: int, speed: float, depth_at: float = INF) -> void:
	if stains.size() >= STAIN_LIMIT:
		# Os pingos menores e secos saem primeiro. Uma sequência de golpes
		# não apaga uma poça grande que ainda recebe líquido no chão.
		var low := INF
		var oldest := 0
		for k in stains.size():
			var mark: Dictionary = stains[k]
			var importance := float(mark.w) / (1.0 + 0.35 * float(mark.get("age", 0.0)))
			if importance < low:
				oldest = k
				low = importance
		stains.remove_at(oldest)
	var yaw := 0.0 if AppSettings.reduce_motion or ring else _azimuth
	# Coordenadas no chão no instante do pouso. A câmera pode girar depois.
	var depth := (_hash01(seed_v, 57) - 0.5) * (0.29 + 0.12 * minf(absf(speed), 5.0))
	if is_finite(depth_at):
		depth = depth_at
	stains.append({"x": x, "depth": depth, "yaw": yaw, "w": width, "speed": speed, "seed": seed_v})


## A absorção no tecido depende do volume. A borda abre no instante do
## contato, recua e se espalha lentamente pelos fios enquanto seca.
## X = tamanho, Y = umidade, Z = alongamento, W = avanço dos satélites.
static func _stain_state(m: Dictionary) -> Vector4:
	var age := maxf(0.0, float(m.get("age", 0.0)))
	var speed := Vector2(float(m.get("speed", 0.0)), float(m.get("cross", 0.0))).length()
	var down := maxf(0.5, float(m.get("fall", 15.0)))
	var pool := bool(m.get("pool", false))
	var wet := exp(-age / (2.9 + minf(15.0, 72.0 * float(m.w))))
	var stretch := 1.0 + 1.46 * smoothstep(0.02, 0.58, speed / down)
	var burst := smoothstep(0.011, 0.16, age)
	var spread := 1.0
	if not pool:
		spread = 0.46 + 0.54 * smoothstep(0.0, 0.053, age)
		spread += 0.26 * sin(PI * minf(1.0, age / 0.146)) * smoothstep(1.0, 13.0, down)
	return Vector4(spread * (1.0 + 0.13 * (1.0 - wet)), wet, stretch, burst)


## Transformação do espaço da luta para o volume do tórax. A unidade é
## o mesmo raio usado pela pele. Calculada uma vez por corpo e por passo
## quando existe líquido no ar, sem consultar a malha ou a GPU.
func _torso_volume(r: Rig2D) -> Transform3D:
	var j := r.joints(0.,0.,1.)
	var frame := _skin_frame(r,j,"body")
	var depth := -float(r.pose.get("orbit",0.))
	var lift := float(r.pose.get("zz",0.)) * .35 * (1. + depth / _lens_distance)
	var height := maxf(.9,Vector2(j.neck).distance_to(j.hip) / (2. * float(j.U)))
	var across := frame.x * (.51 + .20 * float(r.face.get("body_fat",.14)))
	var along := frame.y * height
	var side := (.76 if r.fem else .83) * float(j.U)
	var axes := Basis(Vector3(across.x,across.y,0.),Vector3(along.x,along.y,0.),Vector3(0.,0.,side))
	return Transform3D(axes,Vector3(frame.origin.x,frame.origin.y + lift,depth)).affine_inverse()


## Voo contínuo entre duas amostras, subdividido ao avançar rápido.
## Uma gota se deposita apenas na primeira superfície que encontra.
func _intercept(f: Dictionary, n: int, velocity: Vector2, drag: float, start: float, end: float, bodies: Array[Transform3D]) -> bool:
	if bodies.is_empty() or start >= end or int(f.get("source_side",-1)) < 0:
		return false
	var cross := _drop_cross(f,n)
	var origin := Vector3(float(f.x),-float(f.y),float(f.depth))
	var shift := _flight(velocity,start,drag)
	var from := origin + Vector3(shift.x,shift.y,cross * (1. - exp(-drag*start)) / drag)
	while start < end:
		var stop := minf(end,start + .025)
		shift = _flight(velocity,stop,drag)
		var to := origin + Vector3(shift.x,shift.y,cross * (1. - exp(-drag*stop)) / drag)
		var first := 2.
		var target := -1
		var hit := Vector3.ZERO
		for i in bodies.size():
			var a := bodies[i] * from
			var b := bodies[i] * to
			if minf(a.y,b.y) > 1. or maxf(a.y,b.y) < -1.:
				continue
			# Não capturar uma gota que sai de dentro do volume no clinch.
			if a.length_squared() <= 1. or a.dot(b-a) >= 0.:
				continue
			var contact := Geometry3D.segment_intersects_sphere(a,b,Vector3.ZERO,1.)
			if contact.is_empty():
				continue
			var fraction := a.distance_to(contact[0]) / maxf(.000001,a.distance_to(b))
			if fraction < first:
				first = fraction
				target = i
				hit = contact[0]
		if target >= 0:
			var r: Rig2D = rigs[target]
			var mass := clampf((1.9 - drag)/1.12,.16,1.)
			var amount := (.032 + .128 * float(f.pw)) * mass
			var level := hit.y * 1.18
			r.wear.deposit(Vector3(hit.x,level,hit.z),amount,float(f.t) - _drop_delay(f,n) - lerpf(start,stop,first))
			if level < -.87:
				r.wear.splash(amount)
			f.caught = int(f.get("caught",0)) | (1 << n)
			return true
		start = stop
		from = to
	return false


func _land(f: Dictionary, n: int, old: float, bodies: Array[Transform3D] = []) -> void:
	if int(f.get("caught",0)) & (1 << n):
		return
	var drip: bool = f.kind == "drip"
	var v := Vector2(float(f.vx), float(f.get("vy", 0.0))) if drip else _drop_velocity(f, n)
	var drag := 0.83 if drip else _drop_drag(int(f.seed), n)
	var delay := _drop_delay(f, n)
	var elapsed := float(f.t) - delay
	if elapsed <= 0.0:
		return
	var start := maxf(0.,old-delay)
	if _flight(v,start,drag).y >= float(f.y):
		return
	var t := _landing_time(v, float(f.y), start, elapsed, drag)
	if _intercept(f,n,v,drag,start,minf(elapsed,t),bodies):
		return
	if not is_finite(t):
		return
	var offset := _flight(v, t, drag).x
	var depth := float(f.get("depth", 0.0)) if drip else _spray_depth(f, n, offset, t)
	var drag_k := exp(-drag * t)
	var down := v.y * drag_k + GRAVITY * (1.0 - drag_k) / drag
	var mass := (1.9 - drag) / 1.12
	var radius := (0.018 + 0.064 * mass) * (0.64 + 0.73 * float(f.pw))
	if drip:
		radius = 0.042 + 0.045 * float(f.pw)
	radius *= 0.68 + 0.32 * smoothstep(1.0, 16.0, down)
	_spot(float(f.x) + offset, radius, int(f.seed) + n * 17, v.x * drag_k, depth)
	var mark: Dictionary = stains.back()
	mark.yaw = f.get("yaw", mark.yaw)
	mark.age = elapsed - t
	mark.fall = down
	if drip:
		mark.drop = true
	elif f.get("film", false):
		mark.cross = _drop_cross(f, n) * drag_k
	elif absf(offset) > 0.0001:
		mark.cross = (depth - float(f.get("depth", 0.0))) * float(mark.speed) / offset


func _age_floor(delta: float) -> bool:
	var mobile := false
	for mark: Dictionary in stains:
		var age := float(mark.get("age", 0.0))
		if age < 90.0:
			mark["age"] = age + delta
			mobile = mobile or (float(mark.w) >= .022 and age < 2.8 + 54. * float(mark.w))
	return mobile


## O apoio atravessa a gota, retira pigmento e deixa um rastro no
## sentido do movimento. O rastro é parte da marca, nunca uma nova
## fonte de líquido. Limita distância e volume mesmo nos pivôs longos.
func _drag_canvas(start: Vector2, stop: Vector2, radius: float) -> void:
	var shift := stop - start
	var span := shift.length_squared()
	if span < .000144 or span > .64:
		return
	for m: Dictionary in stains:
		var size_u := float(m.w)
		if m.has("sole") or size_u < .022 or absf(float(m.x) - stop.x) > size_u + radius + .8:
			continue
		var age := float(m.get("age", 0.))
		var wet := 1. - smoothstep(.16, 2.8 + 54. * size_u, age)
		if wet < .05:
			continue
		var drag: Vector2 = m.get("pull", Vector2.ZERO)
		var tip := Vector2(float(m.x), float(m.depth)) + drag
		var closest := start + shift * clampf((tip - start).dot(shift) / span, 0., 1.)
		var radius_u := radius + size_u
		var overlap := 1. - smoothstep(0.,radius_u * radius_u,tip.distance_squared_to(closest))
		if overlap < .04:
			continue
		# Um passo de volta pode carregar mais pigmento, mas não traz de
		# volta o que já foi absorvido pelo tecido no trajeto anterior.
		if drag.dot(shift) < -.0001:
			continue
		var length_limit := minf(1.43, .16 + 6.1 * size_u)
		var extension := (drag + shift * (.52 + .48 * overlap) * wet).limit_length(length_limit)
		if extension.length_squared() > drag.length_squared():
			m["pull"] = extension


func _clear_supports() -> void:
	_canvas_pads.clear()
	_canvas_step = 0.
	_sole_load = Vector4.ZERO


## Só ao tirar o pé. O pigmento móvel é proporcional à área úmida
## de contato e sai da marca original. Uma impressão não se reproduz.
func _lift_sole(foot: int, point: Vector2, radius: float) -> void:
	for m: Dictionary in stains:
		if m.has("sole") or float(m.w) < .022:
			continue
		var size_u := float(m.w)
		var center := Vector2(m.x, m.depth)
		var pull: Vector2 = m.get("pull", Vector2.ZERO)
		var u := clampf((point-center).dot(pull) / maxf(.0001, pull.length_squared()), 0., 1.)
		var reach := radius + size_u
		var distance_sq := point.distance_squared_to(center + u * pull)
		if distance_sq >= reach * reach:
			continue
		var wet := 1. - smoothstep(.16, 2.8 + 54. * size_u, float(m.get("age",0.)))
		var lifted := float(m.get("lifted",0.))
		var pickup := (1. - smoothstep(0.,reach*reach,distance_sq)) * wet * (.29 - lifted) * (1. - .67*u)
		if pickup < .012:
			continue
		# A carga máxima corresponde a uma fração de uma poça de raio .20.
		var area := size_u * size_u
		var taken := minf(area * pickup, (1. - _sole_load[foot]) * .010)
		_sole_load[foot] += taken * 100.
		_sole_origin[foot] = point
		m["lifted"] = lifted + taken / area
		m["w"] = sqrt(area - taken)
		if _sole_load[foot] >= .999:
			break


func _plant_sole(foot: int, point: Vector2, radius: float, axis: Vector2) -> void:
	var pigment := _sole_load[foot]
	if pigment < .09 or point.distance_squared_to(_sole_origin[foot]) < 2.25 * radius * radius:
		return
	var sd := 453 + 17 * foot + absi(roundi(point.x * 617. + point.y * 383.))
	_spot(point.x, .078 * sqrt(pigment), sd, 0., point.y)
	var mark: Dictionary = stains.back()
	mark["sole"] = axis.normalized() * radius
	mark["load"] = pigment
	_sole_load[foot] *= .37
	_sole_origin[foot] = point


func _canvas_pad(slot: int, point: Vector2, radius: float, axis := Vector2.RIGHT) -> void:
	var prev := _canvas_pads[slot]
	if prev.is_finite() and point.is_finite():
		_drag_canvas(prev, point, radius)
	elif slot % 4 < 2:
		var foot := 2 * (slot >> 2) + slot % 4
		if prev.is_finite():
			_lift_sole(foot,prev,radius)
		elif point.is_finite():
			_plant_sole(foot,point,radius,axis)
	_canvas_pads[slot] = point


func _canvas_contact(delta: float, mobile: bool) -> void:
	if _between or _ended or AppSettings.injuries != 0 or delta > .14 or not replay.is_empty():
		_clear_supports()
		return
	if _sole_load != Vector4.ZERO:
		_sole_load *= exp(-.63 * delta)
		if _sole_load.length_squared() < .008:
			_sole_load = Vector4.ZERO
	if not mobile and _sole_load == Vector4.ZERO:
		_clear_supports()
		return
	_canvas_step += delta
	if _canvas_step < .033:
		return
	_canvas_step = 0.
	if _canvas_pads.is_empty():
		_canvas_pads.resize(8)
		_canvas_pads.fill(Vector2.INF)
	for i in mini(2,rigs.size()):
		var r: Rig2D = rigs[i]
		var j := r.joints(0.,0.,1.)
		var unit := float(j.U)
		var depth := -float(r.pose.get("orbit", 0.))
		for k in 2:
			var ld := "nl" if k == 0 else "fl"
			var ankle: Vector2 = j[ld + "_an"]
			var toe: Vector2 = j[ld + "_toe"]
			var contact := Vector2.INF
			if r.plant and r._fbase_ok and r.grounded() and float(r._free_w[ld]) < .4 and maxf(ankle.y, toe.y) >= -.13 * unit:
				var pressure := clampf(.48 + (toe.y - ankle.y) / unit, .13, .91)
				contact = Vector2(lerpf(ankle.x, toe.x, pressure), -float(r.feet_depth[ld]))
			var axis := Vector2(toe.x - ankle.x, (-.13 if k == 0 else .13) * unit)
			_canvas_pad(4 * i + k, contact, .211 * unit, axis)
		# A nuca e o ombro arrastam a poça apenas com o corpo apoiado.
		for k in 2:
			var axis: Vector2 = j.head if k == 0 else j.sh
			var pad := Vector2.INF
			if axis.y >= -(.51 if k == 0 else .44) * unit:
				pad = Vector2(axis.x,depth)
			_canvas_pad(4 * i + 2 + k, pad, (.31 if k == 0 else .52) * unit)


func _tick_fx(delta: float) -> void:
	_canvas_contact(delta, _age_floor(delta))
	for r: Rig2D in rigs:
		r.bleed = maxf(0.0, r.bleed - delta * (0.13 if _between else 0.006))
		if not r.pressure_2d.is_empty():
			r.age_pressure(delta * (3.0 if _between else 1.0))
		var tilt := deg_to_rad(float(r.pose.get("torso", 0.)) - float(r.pose.get("rot", 0.)))
		r.wear.age_face(delta, r.face_marks)
		r.wear.tick(delta, r.bleed * smoothstep(0.05, 0.4, r.cut), _between, tilt, r.sheen)
		if _between:
			r.smear = move_toward(r.smear, 0.0, delta * 0.115)
			r.glove_blood = move_toward(r.glove_blood, 0.0, delta * 0.043)
		if AppSettings.injuries == 0:
			r.advance_tracks(delta, _between)
	_live_harm(delta)
	if AppSettings.injuries == 0 and not _between and not _ended:
		_bleed_fx(delta)
	_advance_fx_clock(delta)
	_fx = _fx.filter(func(f: Dictionary) -> bool: return float(f["t"]) < float(FX_LIFE.get(String(f["kind"]), 0.5)))


## Na interpolação da reprise uma gota pode tocar o chão entre dois
## quadros gravados. Só as cópias dos efeitos são avançadas.
func _advance_fx_clock(delta: float, mirror := false, mc := 0.) -> void:
	var bodies: Array[Transform3D] = []
	for f: Dictionary in _fx:
		var old := float(f["t"])
		f["t"] = old + delta
		if AppSettings.injuries != 0:
			continue
		if f.kind not in ["blood","drip"]:
			continue
		# Efeitos antigos e ensaios de voo livre não têm um atleta de origem.
		if f.has("source_side") and bodies.is_empty():
			for r: Rig2D in rigs:
				var volume := _torso_volume(r)
				if mirror:
					# Os corpos já giraram, as gotas ainda estão na base gravada.
					volume = volume * Transform3D(Basis.from_scale(Vector3(-1.,1.,-1.)),Vector3(2.*mc,0.,0.))
				bodies.append(volume)
		if f["kind"] == "blood":
			for n in _drop_count(f):
				_land(f,n,old,bodies)
		elif f["kind"] == "drip":
			_land(f,0,old,bodies)


## A mesma elipse que intercepta o voo mede o contato direto. Na
## passagem de guarda ou no clinch a mancha acompanha a face encostada,
## e não aparece no peito quando as duas cabeças estão afastadas.
func _wet_contact(target: Rig2D, tip: Vector3, amount: float) -> float:
	var skin := _torso_volume(target) * tip
	var contact := 1. - smoothstep(1.,1.68,skin.length())
	if contact <= .001:
		return 0.
	var taken := amount * contact
	target.wear.deposit(Vector3(skin.x,skin.y * 1.18,skin.z),taken)
	target.smear = minf(1.,target.smear + taken * .27)
	return contact


## Sangue que não vem do golpe: pinga do queixo de quem sangra em pé e empoça embaixo da cabeça
## de quem sangra no chão; quem está por cima suja o peito e as luvas no sangue do outro.
func _bleed_fx(delta: float) -> void:
	var ground := String(st.get("pos", "")) == "chao"
	for i in 2:
		var r: Rig2D = rigs[i]
		if r.bleed < 0.075 or r.cut <= 0.0:
			_drip_t[i] = move_toward(float(_drip_t[i]), 0.0, delta)
			continue
		# Uma gota se desprende quando o volume supera a tensão superficial.
		# O esforço e o suor diluem o sangue, uma sacudida solta a gota mais cedo.
		var flow := clampf(r.bleed, 0.0, 1.0)
		var rate := (0.055 + flow * 0.67 + flow * flow * 1.31) * (1.0 + 0.23 * r.sheen)
		_drip_t[i] = minf(1.0, float(_drip_t[i]) + delta * rate)
		var limit := 1.0 - 0.18 * smoothstep(0.5, 3.5, absf(float(_push_v[i])))
		if float(_drip_t[i]) < limit:
			continue
		# Seleciona apenas canais que formaram uma gota. Um filete recém-
		# aberto não reinicia a espera dos outros nem sorteia a cada quadro.
		var local := r.wound
		var source := 0
		if not r.flows.is_empty():
			var ready := 0.0
			for site in mini(r.flows.size(), r.tracks.size()):
				if r.tracks[site].length_squared() >= 0.0324:
					ready += float(r.flows[site])
			if ready <= 0.0:
				continue
			var sample := ready * _rng.randf()
			for site in mini(r.flows.size(), r.tracks.size()):
				if r.tracks[site].length_squared() < 0.0324 or float(r.flows[site]) <= 0.0:
					continue
				sample -= float(r.flows[site])
				if sample <= 0.0:
					source = site
					local = FightDamage.SITES[site]
					break
		elif not r.sites.is_empty():
			source = maxi(0, FightDamage.SITES.find(local))
		var channel := r.tracks[source]
		if channel.length_squared() < 0.0324:
			continue
		_drip_t[i] = maxf(0.0, float(_drip_t[i]) - limit)
		var j := r.joints(0.0, 0.0, 1.0)
		var chin := _skin_frame(r, j, "head") * (r.blood_tip(local, channel) * Rig2D.R_HEAD)
		var depth := -float(r.pose.get("orbit",0.))
		var lift := float(r.pose.get("zz",0.)) * .35 * (1. + depth / _lens_distance)
		var tip := Vector3(chin.x,chin.y + lift,depth)
		if ground and int(st.get("top", -1)) != i:
			var tp := int(st.get("top", -1))
			var touch := 0.
			if tp >= 0 and tp != i:
				var top_r: Rig2D = rigs[tp]
				touch = _wet_contact(top_r,tip,.18 * flow)
				top_r.glove_blood = minf(.85,top_r.glove_blood + .03 * flow * touch)
			_pool(chin.x,(.02 + .03 * flow) * (1. - .31 * touch),depth)
		else:
			var drift := clampf(float(_vel[i]) * 0.72 + float(_push_v[i]) * 0.32 + _rng.randf_range(-0.13, 0.13), -2.1, 2.1)
			_fx.append({"t": 0.0, "kind": "drip", "vx": drift, "vy": 0.18 + flow * 0.57,
				"x": chin.x, "y": maxf(0.01, -chin.y), "pw": flow, "seed": _rng.randi() % 1000})
			_liquid_origin(r, _fx.back())
			if String(st.get("pos", "")) == "clinch":
				# Testa com testa no clinch: o sangue passa para o ombro e o peito do outro.
				var touch := _wet_contact(rigs[1-i],tip,.12 * flow)
				_fx.back()["pw"] = flow * (1. - .32 * touch)


## Poça embaixo de quem sangra no chão: cresce no mesmo lugar em vez de virar um monte de pingos.
func _pool(x: float, add: float, depth: float = 0.0) -> void:
	var yaw := 0.0 if AppSettings.reduce_motion or ring else _azimuth
	var point := Vector2(x, depth).rotated(-yaw)
	for stn: Dictionary in stains:
		if not bool(stn.get("pool", false)):
			continue
		var prev := Vector2(float(stn.x), float(stn.depth)).rotated(-float(stn.yaw))
		if prev.distance_squared_to(point) < 0.16:
			# O líquido aumenta a área, não o diâmetro em proporção direta.
			stn["w"] = minf(0.56, sqrt(float(stn.w) * float(stn.w) + 0.27 * add))
			stn["age"] = 0.0
			stn.erase("lifted")
			return
	_spot(x, 0.09, 31 + absi(roundi(x * 199.0 + depth * 131.0)), 0.0, depth)
	stains.back()["pool"] = true


## Desfoque enquanto o membro se desloca em direção ao alvo.
func _tick_trail(dt: float) -> void:
	for pt: Dictionary in _trail:
		pt["a"] = float(pt["a"]) - dt * 12.5
	_trail = _trail.filter(func(pt: Dictionary) -> bool: return float(pt["a"]) > 0.0)
	if _act.is_empty() or AppSettings.reduce_motion or dt <= 0.0:
		return
	var type := String(_act["type"])
	var p := float(_act["p"])
	if type not in ["golpe", "gnp"] or p < 0.08 or p > 0.62 or bool(_act.get("hit", false)) and bool(_act.b.get("hit", false)):
		return
	var a := clampi(int(_act["side"]), 0, 1)
	var r: Rig2D = rigs[a]
	# `key` é a ponta que bate e `root` a articulação de onde ela sai.
	var key := ""
	var root := ""
	var wd := 0.56
	if type == "gnp" or String(st["pos"]) == "chao":
		root = String(_act.get("arm", "na")) + "_el"
		key = String(_act.get("arm", "na")) + "_wr"
	else:
		var k := String((_act["b"] as Dictionary).get("k", "jab"))
		for sk: String in (STRIKE.get(k, STRIKE["jab"]) as Dictionary):
			if sk.begins_with("L") or sk.begins_with("R"):
				var side := (r.lead() if sk.begins_with("L") else r.rear())
				if sk[1] == "l":
					var knee := k.begins_with("joelhada")
					key = side + ("l_kn" if knee else "l_an")
					root = "hip" if knee else side + "l_kn"
					wd = 0.62
				else:
					var elbow := k.begins_with("cotovelada")
					key = side + ("a_el" if elbow else "a_wr")
					root = side + ("a_sh" if elbow else "a_el")
				break
	if key == "":
		return
	var j := r.joints(0.0, 0.0, 1.0)
	var q: Vector2 = j[key]
	var o: Vector2 = j[root]
	if key.ends_with("_wr"):
		# O punho fechado segue além do osso.
		q += (q - o).normalized() * 0.24
	var speed := 0.0
	if not _trail.is_empty() and int(_trail[-1]["n"]) == _act_n:
		var last: Dictionary = _trail[-1]
		speed = q.distance_to(Vector2(float(last["x"]), -float(last["y"]))) / dt
	var tint: Color = r.skin.lightened(0.12)
	if key.ends_with("_wr") and r.outfit == "":
		tint = Color("2b2c33").lerp(r.corner, 0.3)
	_trail.append({"x": q.x, "y": -q.y, "a": 1.0, "w": wd, "n": _act_n, "c": tint,
		"rx": o.x, "ry": -o.y, "s": smoothstep(3.5, 13.0, speed)})
	if _trail.size() > 16:
		_trail.pop_front()


# --- Replay ------------------------------------------------------------------------------

## Uma janela curta cobre o lance e a reação. Só o nocaute precisa também
## dos segundos depois da interrupção, enquanto o árbitro chega.
## Em volta do contato a fita guarda todos os quadros da tela. A câmera lenta mais funda passa dez vezes mais
## devagar que a luta, e com trinta amostras por segundo a mão andava em linha reta de uma à outra.
func _near_contact() -> bool:
	if boxing or AppSettings.reduce_motion or String(_act.get("type", "")) not in ["golpe", "gnp"]:
		return false
	var due := (float(_act.get("p", 0.0)) - _contact_time(String(_act.b.get("k", "")))) * float(_act.get("dur", 0.4))
	return due > -0.16 and due < 0.20


func _record(dt: float) -> void:
	_rec_clock += dt
	if _ended and (_method in ["KO", "TKO"] and _end_t > maxf(3.4, _stop_time() + 1.2) or _method == "FIN" and fin_clock() > 2.3):
		# A reprise mostra o golpe, a queda e a parada. A festa que vem depois não empurra o começo do lance para fora da fita.
		return
	var fr := _frame(dt)
	_hist.append(fr)
	tape.push(self, fr)
	if spatial_view:
		_capture_frame = fr
	_history_seconds += dt
	var knockout := _ended and _method in ["KO", "TKO"]
	var window := 9.4 if knockout else 4.15
	var limit := 560 if knockout else 280
	while _hist.size() > 1 and (_history_seconds - float(_hist[0]["dt"]) > window or _hist.size() > limit):
		_history_seconds -= float(_hist.pop_front()["dt"])
	# Melhor momento do round: depois do lance grande, a gravação segue um pouco para pegar a
	# reação e então guarda a janela.
	if not _hl_pending.is_empty() and _rec_clock >= float(_hl_pending["until"]):
		var from := float(_hl_pending["at"]) - 1.5
		var frames: Array = []
		for f0: Dictionary in _hist:
			if float(f0.get("at", 0.0)) >= from:
				frames.append(f0)
		if frames.size() > 20:
			_best = {"score": float(_hl_pending["score"]), "at": float(_hl_pending["at"]), "frames": frames}
		_hl_pending = {}


## As duas vistas recebem a fase da própria gravação, inclusive na reprise
## espelhada. Nenhum comando nem estado da simulação é executado de novo.
var _motion_replay: Dictionary = {}
var _guard_exit := {}
var _guard_clock := 0.0


## A câmera lateral precisa da pose que de fato chegou à tela. Guardar
## os alvos em unidades de lona antes de mudar o lance, nunca pixels
## da câmera. O golpe em combinação já traz sua própria emenda.
func _leave_guard(dt: float, phase: float = -1.0) -> void:
	if spatial_view or boxing or st.pos != "solto" or _ended or _between or AppSettings.reduce_motion:
		return
	var cue := motion_cue()
	if cue.is_empty():
		return
	if phase >= 0.0:
		cue.p = phase
	_guard_exit = MatMotion.capture(rigs, cue, _time-dt, _vel)
	_guard_clock = _time - dt


func _own_defense(cue: Dictionary) -> void:
	cue.player = direct_side()
	cue.tell = Vector3.ZERO
	cue.protect = _direct_guard
	cue.low_guard = _low_guard
	cue.slip_side = _slip_side
	if cue.has("heads"):
		cue.protect = Vector2(_direct_guard.x, 0.0)
	if not AppSettings.reduce_motion and float(_direct.get("weave",0.0)) > 0.0:
		cue.weave = clampf(float(_direct.weave),0.0,1.0)


var _pose_clock_2d := 0.0
## Defesa de canela, em segundos: subida do joelho, tempo no alto e volta do pé à lona.
const CHECK_UP := 0.24
const CHECK_HOLD := 0.09
const CHECK_DOWN := 0.26


## O braço que desce para cobrir a costela: no golpe circular é o do lado em que ele chega; no reto, o da frente.
static func cover_arm(k: String, code: String, by: Rig2D, on: Rig2D) -> String:
	var round_shot := k.begins_with("gancho") or k.begins_with("joelhada_circular") or (k.begins_with("chute") and not _straight_kick(k))
	if not round_shot or code == "":
		return on.lead()
	return by.lead() if code.begins_with("L") else by.rear()


func motion_cue() -> Dictionary:
	if in_replay():
		return _motion_replay
	if not _live_cam() or AppSettings.reduce_motion:
		return {}
	var b: Dictionary = _act.get("b", {})
	var k := String(b.get("k",""))
	var code := String(CONTACT[k][0]) if CONTACT.has(k) and k not in SPINS else ""
	var defense := String(b.get("def",""))
	var actor := int(_act.get("side",-1))
	# Alguns lances antigos não gravavam a escolha da defesa. Repetir
	# a leitura já feita pela pose de base, sem criar uma nova jogada.
	if _act.get("type") == "golpe" and not b.has("def") and not b.get("hit",false) and actor in [0,1] and rigs.size() == 2:
		defense = _defense(b,rigs[1-actor])
	var cue := {"type":_act.get("type",""), "side":_act.get("side",-1), "p":_act.get("p",0.0),
		"pos":st.get("pos","solto"), "top":st.get("top",-1), "g":st.get("g",""),
		"k":k, "code":code, "at":_contact_time(k), "hit":b.get("hit",false), "zone":b.get("z","head"),
		"defense":defense, "quality":b.get("quality",0.65),
		"impulse":b.get("impulse",b.get("dmg",0.49)), "recoil":b.get("recoil",0.15),
		"imbalance":b.get("imbalance",0.16), "impact_kind":b.get("impact_kind",""),
		"seconds":_act.get("dur",0.42), "cadence":b.get("cadence",100), "linked":_act.get("linked",false),
		"intercept":b.get("intercept",""), "rhythm":Vector2(_rhythm_phase[0],_rhythm_phase[1]),
		"td":TD_KIND.get(b.get("td",""), ""), "ok":b.get("ok",false)}
	if gloved and st.pos == "solto" and (_direct.has("heads") or _ducks[0] != Vector3.ZERO or _ducks[1] != Vector3.ZERO):
		cue.heads = _ducks.duplicate()
		cue.over = _tipped
		cue.slip3d = slipping
	if _act.has("tecnica"):
		cue.tecnica = _act.tecnica
	if cue.type == "queda":
		cue["takedown"] = String(b.get("td",""))
	if st.pos=="solto" and not boxing and direct_side()<0:
		if cue.type=="finta" and b.get("measure",false):
			cue.measure = true
		elif cue.type in ["","move","estudo","pausa"] and absf(_range_beat.x)>0.001:
			cue.survey = _range_beat.x
	if st.pos == "solto" and not boxing and not archive_clip and cue.type in ["", "move", "estudo", "pausa"]:
		cue.acts = [_acting.cue(0), _acting.cue(1)]
	if not _dart.is_empty() and cue.type in ["", "move", "estudo", "pausa"]:
		cue.dart = [_dart.side, float(_dart.t) / DART_S, _dart.out, _dart.low, _dart.roll]
	if cue.type == "golpe" and st.pos == "solto" and code != "" and actor in [0, 1] and rigs.size() == 2:
		# Lado do alvo no referencial do próprio corpo. O contracampo troca
		# a mão próxima pela distante e conserva a mesma têmpora atingida.
		var arm: String = rigs[actor].lead() if code.begins_with("L") else rigs[actor].rear()
		cue.flank = _act.get("flank", rigs[1-actor].dir * (1.0 if arm == "n" else -1.0))
	if _act.has("arrival"):
		cue["arrival"] = _act.arrival
	if cue.type=="golpe" and not _queue.is_empty() and _queue[0].type=="golpe":
		# A interrupção por contra-ataque pode ocorrer ainda na
		# extensão do ombro. Guarde a saída também na reprise.
		cue["early_return"] = _queue[0].side==actor or _queue[0].has("intercept") or spatial_view
	if not boxing and st.pos == "solto" and cue.type == "golpe" and actor in [0, 1]:
		var defender := 1 - actor
		cue.watch = _response.anticipate(defender, rigs[defender], _duel, _strain[defender])
		# A leitura registrada no motor pode errar. Mesmo nesse caso,
		# antecipar a linha prevista e só depois ceder ao resultado real.
		var guess := String(b.get("anticipate",""))
		if guess in ["head","body","legs"]:
			var learned: Vector4 = cue.watch
			var choice := Vector3.RIGHT if guess=="head" else (Vector3.UP if guess=="body" else Vector3.BACK)
			var certainty := clampf(float(b.get("commitment",0.0)),0.0,1.0)
			var read := Vector3(learned.x,learned.y,learned.z).lerp(choice,certainty)
			cue.watch = Vector4(read.x,read.y,read.z,lerpf(learned.w,1.0,certainty))
	if not boxing and st.pos == "solto" and cue.type in ["","move","pausa","estudo"]:
		# Valores em coordenadas do próprio atleta, também no contracampo.
		cue.read_a = _response.guard[0]
		cue.read_b = _response.guard[1]
		cue.balance_a = _balance[0]
		cue.balance_b = _balance[1]
		cue.follow_a = _chest_follow[0]
		cue.follow_b = _chest_follow[1]
		if direct_side() >= 0:
			_own_defense(cue)
			cue.sprawl = _direct_brace.x
			cue.tell = _direct_tell
	elif not boxing and st.pos == "solto" and cue.type == "golpe" and direct_side() >= 0 and actor == 1 - direct_side():
		# Enquanto o golpe do rival vem, o corpo segue na defesa que a pessoa escolheu.
		_own_defense(cue)
		cue.room = _cover_room()
	if cue.type == "golpe" and cue.zone == "body" and actor in [0, 1] and defense in ["cover", "block"]:
		cue.cover_arm = cover_arm(k, code, rigs[actor], rigs[1 - actor])
	if cue.type == "golpe" and st.pos == "solto" and not boxing and actor in [0, 1] and defense == "check" and not b.get("hit", false):
		# O joelho sobe até a linha da cintura antes de a canela chegar, segura o choque e só então o pé volta à lona.
		var due := (float(cue.p) - float(cue.at)) * float(cue.seconds)
		cue.check_side = 1 - actor
		cue.check_lift = smoothstep(-CHECK_UP, -0.02, due) * (1.0 - smoothstep(CHECK_HOLD, CHECK_HOLD + CHECK_DOWN, due))
	if st.pos == "solto" and direct_side() >= 0 and _direct.get("guard","") == "checar":
		# A perna sai mesmo se o adversário desistir de chutar. A fita
		# guarda o gesto deste instante, sem consultar o controle depois.
		var left := float(_direct.get("check_left",0.0))
		var lift := smoothstep(0.0,0.115,left) * (1.0-smoothstep(0.211,0.34,left))
		if cue.type in ["","move","estudo","pausa"] or (cue.type=="golpe" and actor!=direct_side()):
			cue.check_side = direct_side()
			cue.check_lift = lift
	elif st.pos == "clinch":
		# Registrar também o lado do controle e a pressão para que o
		# contracampo da reprise reconstrua as mãos sem ler o relógio vivo.
		var owner := _plum if _plum >= 0 else _tie_owner
		var grip := "nuca" if _plum >= 0 else _grip
		if owner in [0,1] and grip in ["nuca","cintura","grade"]:
			cue.holder = owner
			cue.grip = grip
			var cycle := _tie_cycle(_time,grip,false,float(_forearms[owner]))
			cue.pull = cycle.y
			cue.turn_grip = cycle.z
			cue.wall_load = _wall_load(rigs[1-owner]) if st.cage else 0.0
		if _plum < 0:
			cue.inside = [_inside_arm(0), _inside_arm(1)]
	elif st.pos == "chao" and direct_side() >= 0 and cue.type == "":
		cue.ground_cover = _direct_guard.x
		cue.ground_brace = Vector2(_direct_brace.y, _direct_brace.z)
	if _act.has("previous") and float(cue.p)<float(cue.at)*0.82:
		cue.previous = _act.previous
	elif not spatial_view and not _guard_exit.is_empty() and st.pos == "solto" and cue.type in ["","move","estudo","pausa","finta","golpe"]:
		var age := _time - _guard_clock
		if age < MatMotion.SETTLE and (cue.type != "golpe" or (k not in SPINS and float(cue.p) < float(cue.at)*0.72)):
			cue.guard_exit = _guard_exit
			cue.guard_age = age
	return cue


## Um quadro do palco: poses, posições, pés, brilhos, danos, manchas e efeitos.
func _frame(dt: float) -> Dictionary:
	var fr := {"hands": [], "azimuth": _azimuth, "mat": mat_turn, "dt": dt, "at": _rec_clock, "p": [], "x": [], "d": [], "f": [], "ft": [], "fx": _fx.duplicate(true), "tr": _trail.duplicate(true), "damage": [], "stains": stains.duplicate(true)}
	fr["fans"] = Vector2(_rt, _fan_energy)
	fr["official"] = _ref_alert
	fr["ref_face"] = Vector3(ref.talk, ref.blink, ref.gesture)
	fr["net"] = [_net_left, _net_right, _net_y]
	fr["motion"] = motion_cue()
	# O jogador pode trocar de base e de atleta no próprio round.
	fr["southpaw"] = [rigs[0].southpaw, rigs[1].southpaw]
	if not spatial_view and not boxing:
		fr["pose_clock_2d"] = _time
	if capture_tape.size() == 2:
		fr["capture"] = capture_tape
	if ring or not _net_depth.is_zero_approx():
		fr["tension"] = [_net_depth, _cables[0], _cables[1]]
	for r: Rig2D in [rigs[0], rigs[1], ref]:
		fr["p"].append(r.pose.duplicate())
		if r != ref:
			fr.hands.append([r.hand_near, r.hand_far])
		fr["x"].append(r.px)
		fr["d"].append(r.dir)
		fr["f"].append(r.flash)
		fr["ft"].append([float(r.feet["nl"]), float(r.feet["fl"]), float(r.feet_up["nl"]), float(r.feet_up["fl"]), float(r._free_w["nl"]), float(r._free_w["fl"]),
			float(r.hold["nl"]), float(r.hold["fl"]), float(r.foot_pitch.nl), float(r.foot_pitch.fl), float(r.feet_tap.nl), float(r.feet_tap.fl),
			float(r.feet_depth.nl), float(r.feet_depth.fl), float(r.swing.nl), float(r.swing.fl), float(int(r.plant))])
	for r: Rig2D in rigs:
		fr["damage"].append([r.cut, r.bleed, r.wound, r.bruise, r.body_dmg, r.leg_dmg, r.glove_blood, r.ko, r.sheen, r.blink, r.smear, r.wince, r.effort, r.smirk, r.talk, r.gasp, r.sites, r.calf_dmg, r.swelling, r.thigh_dmg, r.flows, r.residual, r.guard_load, r.tracks.duplicate(), r.sweat_phase, r.traces.duplicate(), r.face_marks, r.winded, r.sting, r.pressure_2d.duplicate(), r.face_push, r.wear.snapshot()])
	for i in 2:
		fr.damage[i].append(_harm_sheet(i))
	return fr


## O lance grande que pode virar o replay do intervalo (o maior do round fica).
func _highlight(score: float) -> void:
	if score <= float(_best.get("score", 0.0)) or score <= float(_hl_pending.get("score", 0.0)):
		return
	_hl_pending = {"score": score, "at": _rec_clock, "until": _rec_clock + 1.3}


## Pose capturada que a vista 3D mostrou por último, de cada atleta. Vai na gravação e volta na reprise.
var capture_tape: Array = []
var _capture_frame := {}


## O palco registra o lance antes da apresentação espacial, na mesma
## atualização. Completar somente a amostra que acabou de ser gravada.
## A anterior continua imutável até a próxima amostragem do histórico.
func finish_capture() -> void:
	if not _capture_frame.is_empty():
		_capture_frame["capture"] = capture_tape
		_capture_frame = {}


## Luta de cinturão, principal ou co-principal: a transmissão gasta mais tempo com ela.
func marquee() -> bool:
	return bool(bout_info.get("title", false)) or String(bout_info.get("slot", "")) in ["", "Luta principal", "Co-principal"]


## A reprise do fim, uma vez por luta (ver `replay_plan.gd`).
func roll_finish() -> void:
	_replayed = true
	var at := _ko_at if _ko_at >= 0.0 else _rec_clock - 2.2
	var shots: Array
	if _method == "FIN":
		var hold: Dictionary = _last_fin if int(_last_fin.get("side", -1)) == _winner else {"type": "fin", "side": _winner, "lock": true, "pos": "chao"}
		shots = ReplayPlan.submission(at, _rec_clock, hold, spatial_view, marquee())
	else:
		shots = ReplayPlan.knockout(_ko_hit_at(at), at, _rec_clock, _stop_time(), _ko_beat(), spatial_view, marquee())
	_start_replay(_hist.duplicate(), shots, {"finish": true})
	_caption_t = 0.0


## Começa um replay: `wins` são as tomadas, [de, até, velocidade] no relógio da gravação.
## `extra`: "hl" (melhor momento do intervalo) e "snap" (o quadro ao vivo para voltar no fim).
func _start_replay(frames: Array, wins: Array, extra: Dictionary = {}) -> void:
	if frames.size() < 2:
		return
	var first := float((frames[0] as Dictionary).get("at", 0.0))
	var last := float((frames[-1] as Dictionary).get("at", 0.0))
	var ws: Array = []
	for wn: Array in wins:
		var a0 := clampf(float(wn[0]), first, last)
		var a1 := clampf(float(wn[1]), a0, last)
		if a1 - a0 > 0.2:
			# [de, até, velocidade, instante do golpe (a câmera lenta afunda ali; -1 = sem rampa),
			# ângulo invertido (a câmera do outro lado do octógono)].
			# Por último, o nome do ângulo que a vista 3D filma: aberta, rosto, topo ou oposta.
			# Os detalhes do corte (`replay_plan.gd`): câmera lenta, imagem parada, corte seco e o lance do letreiro.
			ws.append([a0, a1, float(wn[2]), float(wn[3]) if wn.size() > 3 else -1.0, bool(wn[4]) if wn.size() > 4 else false, String(wn[5]) if wn.size() > 5 else "",
				wn[6] if wn.size() > 6 else {}])
	if ws.is_empty():
		return
	# A fita para de gravar antes do replay entrar, e o caído já pode ter começado a acordar: a volta é ao quadro ao vivo de agora.
	replay = {"frames": frames, "t": 0.0, "take": 0, "win": ws, "back": _frame(0.0)}
	replay.merge(extra)
	if not AppSettings.reduce_motion:
		# A faixa entra por cima do ao vivo; o replay começa quando ela cobre a tela.
		_wipe = wipe_s()
		replay["hold"] = wipe_s() * 0.5
		replay["pend"] = "start"


## O replay toca o nocaute (e a finalização) em duas tomadas: o lance inteiro a 0,5× e depois o
## golpe final em câmera bem lenta, de outro ângulo no 3D. No 2D ganha faixas pretas de cinema e a
## câmera fecha na segunda vez. O melhor momento do round passa uma vez só, no intervalo.
func _restore_damage(frame: Dictionary) -> void:
	stains = (frame["stains"] as Array).duplicate(true)
	_clear_supports()
	for i in 2:
		var state: Array = frame["damage"][i]
		var r: Rig2D = rigs[i]
		r.cut = state[0]
		r.bleed = state[1]
		r.wound = state[2]
		r.bruise = state[3]
		r.body_dmg = state[4]
		r.leg_dmg = state[5]
		r.glove_blood = state[6]
		r.ko = state[7]
		r.sheen = state[8]
		r.sweat_phase = float(state[24]) if state.size() > 24 else 0.0
		r.blink = state[9]
		r.smear = float(state[10]) if state.size() > 10 else 0.0
		r.wince = float(state[11]) if state.size() > 11 else 0.0
		r.effort = float(state[12]) if state.size() > 12 else 0.0
		r.smirk = float(state[13]) if state.size() > 13 else 0.0
		r.talk = float(state[14]) if state.size() > 14 else 0.0
		r.gasp = float(state[15]) if state.size() > 15 else 0.0
		r.sites = state[16] if state.size() > 16 else []
		r.calf_dmg = float(state[17]) if state.size() > 17 else 0.0
		r.swelling = float(state[18]) if state.size() > 18 else r.bruise
		r.thigh_dmg = float(state[19]) if state.size() > 19 else r.leg_dmg
		r.flows = state[20] if state.size() > 20 else []
		r.residual = float(state[21]) if state.size() > 21 else 0.0
		r.guard_load = float(state[22]) if state.size() > 22 else 0.0
		r.face_marks = state[26] if state.size() > 26 else Vector4(-1, -1, -1, -1)
		r.winded = float(state[27]) if state.size() > 27 else 0.0
		r.sting = float(state[28]) if state.size() > 28 else 0.0
		r.pressure_2d = state[29].duplicate() if state.size() > 29 else PackedVector4Array()
		r.face_push = state[30] if state.size() > 30 else Vector2.ZERO
		r.wear.restore(state[31] if state.size() > 31 else [])
		if state.size() > 32 and r.harm != null and not is_same(state[32], _harm_page[i]):
			_harm_page[i] = state[32]
			r.harm.read(state[32])
		if state.size() > 25:
			r.traces = state[25].duplicate()
		else:
			r.traces.fill(Vector2.ZERO)
		if state.size() > 23:
			r.tracks = state[23].duplicate()
		else:
			r.tracks.fill(Vector2.ZERO)


## Põe um quadro gravado na tela (poses, posições, pés, danos e efeitos). Com `nxt` e `f`, fica
## entre este quadro e o seguinte (a gravação é de 30 por segundo; sem isso a câmera lenta saía aos
## pulos). Com `mirror`, o quadro é visto do outro lado do octógono, espelhado em volta de `mc`:
## quem estava à esquerda aparece à direita e o braço que estava perto da câmera fica longe.
func _apply_frame(fr: Dictionary, nxt: Dictionary = {}, f: float = 0.0, mirror: bool = false, mc: float = 0.0) -> void:
	# No instante da próxima amostra, todos os canais precisam mudar
	# juntos, inclusive o código do golpe e a expressão do receptor.
	if f >= 1.0 and not nxt.is_empty():
		fr = nxt
		nxt = {}
		f = 0.0
	_replay_lens_key.clear()
	var fans: Vector2 = fr.get("fans", Vector2(float(fr.get("at", 0.0)), 0.0))
	_replay_fans = fans.lerp(nxt.get("fans", fans), f)
	var expression: Vector3 = fr.get("ref_face", Vector3.ZERO)
	expression = expression.lerp(nxt.get("ref_face", expression), f)
	ref.talk = expression.x
	ref.blink = expression.y
	ref.gesture = expression.z
	var focus: Vector2 = fr.get("official",Vector2.ZERO)
	_ref_alert = focus.lerp(nxt.get("official",focus),f)
	if mirror:
		_ref_alert.y = mc*2.-_ref_alert.y
	if not spatial_view and not boxing:
		var clock := float(fr.get("pose_clock_2d",fr.get("at",0.0)))
		_pose_clock_2d = lerpf(clock, float(nxt.get("pose_clock_2d",clock)), f)
	_motion_replay = (fr.get("motion", {}) as Dictionary).duplicate()
	if mirror and _motion_replay.has("previous"):
		var previous: Dictionary = _motion_replay.previous.duplicate()
		previous.reflection = 2.0*mc
		_motion_replay.previous = previous
	if mirror and _motion_replay.has("guard_exit"):
		_motion_replay.reflection = 2.0*mc
	var following: Dictionary = nxt.get("motion", {})
	if not _motion_replay.is_empty() and not following.is_empty():
		if _motion_replay.has("guard_age"):
			var age := float(_motion_replay.guard_age)
			var end := float(following.get("guard_age",MatMotion.SETTLE))
			if end >= age:
				_motion_replay.guard_age = lerpf(age,end,f)
		if _motion_replay.has("rhythm") and following.has("rhythm"):
			_motion_replay.rhythm = Vector2(_motion_replay.rhythm).lerp(following.rhythm,f)
		if _motion_replay.has("read_a") and following.has("read_a"):
			_motion_replay.read_a = Vector4(_motion_replay.read_a).lerp(following.read_a,f)
			_motion_replay.read_b = Vector4(_motion_replay.read_b).lerp(following.read_b,f)
		if _motion_replay.has("balance_a") and following.has("balance_a"):
			for key: String in ["balance_a","balance_b","follow_a","follow_b"]:
				_motion_replay[key] = Vector4(_motion_replay[key]).lerp(following[key],f)
		if _motion_replay.has("protect") and following.get("player", -1) == _motion_replay.player:
			_motion_replay.protect = Vector2(_motion_replay.protect).lerp(following.protect, f)
			_motion_replay.tell = Vector3(_motion_replay.tell).lerp(following.tell, f)
			for key: String in ["low_guard", "slip_side"]:
				if _motion_replay.has(key) and following.has(key):
					_motion_replay[key] = lerpf(_motion_replay[key], following[key], f)
		if _motion_replay.has("heads") and following.has("heads"):
			var places := []
			for i in 2:
				places.append((_motion_replay.heads[i] as Vector3).lerp(following.heads[i], f))
			_motion_replay.heads = places
			_motion_replay.over = (_motion_replay.over as Vector2).lerp(following.over, f)
		if _motion_replay.has("check_lift") and following.has("check_lift") and _motion_replay.check_side == following.check_side:
			_motion_replay.check_lift = lerpf(_motion_replay.check_lift, following.check_lift, f)
		if _motion_replay.has("ground_cover") and following.has("ground_cover"):
			_motion_replay.ground_cover = lerpf(_motion_replay.ground_cover, following.ground_cover, f)
		var same: bool = (following.type == _motion_replay.type and following.side == _motion_replay.side
				and following.k == _motion_replay.k and following.td == _motion_replay.td)
		if same and following.p >= _motion_replay.p:
			_motion_replay.p = lerpf(_motion_replay.p, following.p, f)
			# Não antecipar a leitura do novo impacto ao interpolar a
			# preparação com o quadro em que a luva finalmente chega.
			if _motion_replay.has("watch") and following.has("watch") and following.p < following.at:
				_motion_replay.watch = Vector4(_motion_replay.watch).lerp(following.watch, f)
	if mirror and _motion_replay.has("slip_side"):
		_motion_replay.slip_side = -float(_motion_replay.slip_side)
	_restore_damage(fr)
	capture_tape = fr.get("capture", [])
	if f > 0.001 and capture_tape.size() == 2 and (nxt.get("capture", []) as Array).size() == 2:
		var tapes := [capture_tape, nxt.capture]
		# Quem virou de frente para trás entre os dois quadros não se mistura: a média das duas poses encolhia os braços.
		var turned_now := [not is_equal_approx(float(nxt["d"][0]), float(fr["d"][0])), not is_equal_approx(float(nxt["d"][1]), float(fr["d"][1]))]
		capture_tape = [capture_tape[0] if turned_now[0] else Capture3D.between(capture_tape[0], nxt.capture[0], f),
			capture_tape[1] if turned_now[1] else Capture3D.between(capture_tape[1], nxt.capture[1], f)]
		# Entre um quadro com os pés presos à lona e outro sem (a queda, a ida ao chão), o peso ainda vale um
		# pouco: usa os pés do quadro que os tem. Sem eles o boneco perdia a pose na câmera lenta.
		for i in 2:
			var pose: Array = capture_tape[i][0]
			if pose.size() > 6 and (pose[6] as PackedVector3Array).is_empty():
				for tape: Array in tapes:
					var kept: Array = tape[i][0]
					if kept.size() > 6 and not (kept[6] as PackedVector3Array).is_empty():
						pose[6] = (kept[6] as PackedVector3Array).duplicate()
	if mirror and capture_tape.size() == 2:
		capture_tape = capture_tape.map(Capture3D.turned)
	var all := [rigs[0], rigs[1], ref]
	var blend := not nxt.is_empty() and f > 0.001
	_net_replay(fr, nxt, f, mirror)
	_azimuth = float(fr.get("azimuth", 0.0))
	if blend:
		_azimuth = lerpf(_azimuth, float(nxt.get("azimuth", _azimuth)), f)
	_mat_tape = fr.get("mat", Vector2.ZERO)
	if blend:
		var then: Vector2 = nxt.get("mat", _mat_tape)
		_mat_tape = Vector2(lerp_angle(_mat_tape.x, then.x, f), lerpf(_mat_tape.y, then.y, f))
	if mirror:
		_azimuth = -_azimuth
		_mat_tape.x = -_mat_tape.x
	for i in 3:
		var r: Rig2D = all[i]
		r.pose = (fr["p"][i] as Dictionary).duplicate()
		if i < 2 and fr.has("southpaw"):
			r.southpaw = fr.southpaw[i]
		if i < 2 and fr.get("hands", []).size() == 2:
			var near: Vector3 = fr.hands[i][0]
			var far: Vector3 = fr.hands[i][1]
			if blend and nxt.get("hands", []).size() == 2:
				near = near.lerp(nxt.hands[i][0], f)
				far = far.lerp(nxt.hands[i][1], f)
			r.hand_near = far if mirror else near
			r.hand_far = near if mirror else far
		elif i < 2:
			# Uma gravação anterior à 2.3 não traz a pressão da luva.
			r.hand_near = Vector3(-1.0, 0.0, 0.0)
			r.hand_far = r.hand_near
		r.px = float(fr["x"][i])
		r.dir = float(fr["d"][i])
		var ft: Array = (fr["ft"][i] as Array).duplicate()
		if blend and is_equal_approx(float(nxt["d"][i]), r.dir):
			var pb: Dictionary = nxt["p"][i]
			for k: String in r.pose:
				if pb.has(k):
					var a := float(r.pose[k])
					var b := float(pb[k])
					r.pose[k] = a + Rig2D.pose_delta(k, a, b) * f
			r.px = lerpf(r.px, float(nxt["x"][i]), f)
			var fb: Array = nxt["ft"][i]
			for n in mini(ft.size(), fb.size()):
				ft[n] = lerpf(float(ft[n]), float(fb[n]), f)
		# A reprise interpola a flexão da sola e o toque de ritmo da base
		# gravada, inclusive quando a câmera mostra o outro lado.
		if ft.size() >= 12:
			r.foot_pitch = {"nl": ft[9] if mirror else ft[8], "fl": ft[8] if mirror else ft[9]}
			r.feet_tap = {"nl": ft[11] if mirror else ft[10], "fl": ft[10] if mirror else ft[11]}
		if mirror:
			r.px = 2.0 * mc - r.px
			r.dir = -r.dir
			r.pose = Rig2D.swap_sides(r.pose)
			r.pose["orbit"] = -float(r.pose.get("orbit", 0.0))
			r.feet = {"nl": 2.0 * mc - float(ft[1]), "fl": 2.0 * mc - float(ft[0])}
			r.feet_up = {"nl": ft[3], "fl": ft[2]}
			r._free_w = {"nl": ft[5], "fl": ft[4]}
			r.hold = {"nl": ft[7], "fl": ft[6]}
		else:
			r.feet = {"nl": ft[0], "fl": ft[1]}
			r.feet_up = {"nl": ft[2], "fl": ft[3]}
			r._free_w = {"nl": ft[4], "fl": ft[5]}
			r.hold = {"nl": ft[6], "fl": ft[7]}
		# As gravações antigas colocavam os dois apoios no mesmo
		# corredor do corpo. Na câmera oposta troca-se o pé e o eixo.
		var depth := float(r.pose.get("orbit", 0.0))
		r.feet_depth.nl = (-float(ft[13]) if mirror else float(ft[12])) if ft.size() >= 14 else depth
		r.feet_depth.fl = (-float(ft[12]) if mirror else float(ft[13])) if ft.size() >= 14 else depth
		# A perna em balanço deixa de sustentar o peso. Zerar esse canal
		# durante a reprise deslocava todo o corpo para cima nas quedas.
		r.swing = {"nl": 0.0, "fl": 0.0}
		if ft.size() >= 16:
			r.swing.nl = ft[15] if mirror else ft[14]
			r.swing.fl = ft[14] if mirror else ft[15]
		if ft.size() >= 17:
			r.plant = ft[16] >= 0.5
		if i < 2:
			r.flash = float(fr["f"][i])
	_fx = (fr["fx"] as Array).duplicate(true)
	_trail = (fr.get("tr", []) as Array).duplicate(true)
	if blend:
		# Os efeitos andam junto: o estalo cresce, o sangue voa, sem pular de quadro em quadro.
		var gap := maxf(0.0, float(nxt.get("at", 0.0)) - float(fr.get("at", 0.0)))
		_age_floor(gap * f)
		_advance_fx_clock(gap * f,mirror,mc)
	if mirror:
		for fxd: Dictionary in _fx:
			fxd["x"] = 2.0 * mc - float(fxd["x"])
			fxd["v"] = -float(fxd.get("v", 1.0))
			if fxd.has("yaw"):
				fxd.yaw = -float(fxd.yaw)
			for key in ["vx", "drift"]:
				if fxd.has(key):
					fxd[key] = -float(fxd[key])
		for tp: Dictionary in _trail:
			tp["x"] = 2.0 * mc - float(tp["x"])
			if tp.has("rx"):
				tp["rx"] = 2.0 * mc - float(tp["rx"])
		for stn: Dictionary in stains:
			stn["x"] = 2.0 * mc - float(stn["x"])
			stn["yaw"] = -float(stn.get("yaw", 0.0))
			stn["speed"] = -float(stn.get("speed", 0.0))
			if stn.has("sole"):
				stn["sole"] = Vector2(-1.,1.) * Vector2(stn.sole)
			if stn.has("pull"):
				stn["pull"] = Vector2(-1.,1.) * Vector2(stn.pull)


func _play_replay(delta: float) -> void:
	if float(replay.get("hold", 0.0)) > 0.0:
		# A vinheta está passando: o quadro espera embaixo dela e o corte sai quando ela cobre a tela.
		replay["hold"] = float(replay["hold"]) - delta
		if float(replay["hold"]) > 0.0:
			_camera(delta)
			queue_redraw()
			return
		var pend := String(replay.get("pend", ""))
		replay.erase("pend")
		if pend == "next":
			_next_take()
		elif pend == "end":
			_end_replay()
			_camera(delta)
			queue_redraw()
			return
	replay["shown"] = float(replay.get("shown", 0.0)) + delta
	var frames: Array = replay["frames"]
	var wins: Array = replay["win"]
	var take := int(replay.get("take", 0))
	var wn: Array = wins[take]
	# Rampa: perto do golpe a câmera lenta afunda (até um terço da velocidade da tomada) e depois
	# volta, como na transmissão.
	var focus := float(wn[3])
	var info: Dictionary = wn[6]
	var before := float(wn[0]) + float(replay["t"])
	var want := before + delta * ReplayPlan.speed(wn, before)
	var still := float(info.get("freeze", 0.0))
	if still > 0.0 and focus >= before and want > focus and float(replay.get("froze", 0.0)) < still:
		# A imagem para no contato e só a câmera anda, em volta dos dois.
		replay["froze"] = minf(still, float(replay.get("froze", 0.0)) + delta)
		want = maxf(before, focus - 0.0001)
	replay["t"] = want - float(wn[0])
	var idx := frames.size() - 1
	for i in frames.size():
		if float((frames[i] as Dictionary).get("at", 0.0)) >= want:
			idx = i
			break
	var mirror := wn.size() > 4 and bool(wn[4]) and is_visible_in_tree()
	if mirror and not replay.has("mc%d" % take):
		# Centro do espelho: o meio da dupla no instante do golpe (os dois ficam no quadro).
		var fi := idx
		for i in frames.size():
			if float((frames[i] as Dictionary).get("at", 0.0)) >= (focus if focus >= 0.0 else want):
				fi = i
				break
		var fx0: Array = (frames[fi] as Dictionary)["x"]
		replay["mc%d" % take] = (float(fx0[0]) + float(fx0[1])) * 0.5
	var mc := float(replay.get("mc%d" % take, 0.0))
	if idx > 0:
		var fa: Dictionary = frames[idx - 1]
		var fb: Dictionary = frames[idx]
		var span := float(fb.get("at", 0.0)) - float(fa.get("at", 0.0))
		var f := clampf((want - float(fa.get("at", 0.0))) / span, 0.0, 1.0) if span > 0.0001 else 1.0
		_apply_frame(fa, fb, f, mirror, mc)
	else:
		_apply_frame(frames[idx], {}, 0.0, mirror, mc)
	_time += delta * 0.3
	# O intervalo acabou antes do replay (o próximo round já chegou): corta de volta ao vivo.
	var cut_short := bool(replay.get("hl", false)) and not _queue.is_empty()
	if want >= float(wn[1]) or idx >= frames.size() - 1 or cut_short:
		var more := take + 1 < wins.size() and not cut_short
		if more and bool(info.get("cut", false)):
			# De um ângulo para outro do mesmo lance a TV corta seco. O primeiro quadro da tomada nova já
			# entra neste desenho: sem isso a câmera nova filmava por um instante a pose do fim da anterior.
			_next_take()
			_play_replay(0.0)
			return
		elif not AppSettings.reduce_motion and not cut_short:
			# A vinheta cobre a troca de tomada (e a volta ao vivo): o corte sai embaixo dela.
			_wipe = wipe_s()
			replay["hold"] = wipe_s() * 0.5
			replay["pend"] = "next" if more else "end"
		elif more:
			_next_take()
		else:
			_end_replay()
	_camera(delta)
	queue_redraw()


func _next_take() -> void:
	var clip := int(replay_info().get("clip", 0))
	replay["take"] = int(replay.get("take", 0)) + 1
	if int(replay_info().get("clip", 0)) != clip:
		replay["shown"] = 0.0
	replay["t"] = 0.0
	replay.erase("froze")


## A fita já está na tela? Enquanto a vinheta entra, a imagem de baixo ainda é o ao vivo.
func on_tape() -> bool:
	return not replay.is_empty() and String(replay.get("pend", "")) != "start"


func is_recap() -> bool:
	return bool(replay.get("reel", false))


## O nome do atleta no letreiro da reprise.
func replay_name(side: int) -> String:
	var known := String(bug.get("ab"[side], ""))
	return known.to_upper() if not known.is_empty() else String(_fgt[side].short_name()).to_upper()


## Os detalhes da tomada no ar (ver `replay_plan.gd`).
func replay_info() -> Dictionary:
	var wins: Array = replay.get("win", [])
	var take := replay_take()
	return wins[take][6] if take >= 0 and take < wins.size() and (wins[take] as Array).size() > 6 else {}


## A lente fecha neste plano? Na vista de lado é só isso que muda de uma tomada para a outra.
func _replay_wide() -> bool:
	var shot := replay_shot()
	return shot == "aberta" or shot.is_empty() and replay_take() == 0


## Fim do replay: volta ao quadro ao vivo guardado (no intervalo) ou ao fim da luta.
func _end_replay() -> void:
	var snap: Dictionary = replay.get("snap", {})
	var frames: Array = replay.get("frames", [])
	var back: Dictionary = replay.get("back", {})
	replay = {}
	_fx = []
	_trail = []
	if not snap.is_empty():
		_apply_frame(snap)
		_fx = []
		_trail = []
	else:
		# Volta ao último quadro ao vivo, do lado de sempre (a segunda tomada pode ter sido espelhada).
		if not frames.is_empty():
			_apply_frame(frames[-1] if back.is_empty() else back)
			_fx = []
			_trail = []
		_caption_t = 99.0
		_cap_age = 0.0


## Instante do golpe que derrubou: o último que entrou pouco antes da queda (ou a própria queda).
func _ko_hit_at(at: float) -> float:
	return _last_hit_at if _last_hit_at >= at - 2.0 and _last_hit_at <= at + 0.1 else at


## O golpe que decidiu, para escolher a câmera do detalhe e escrever o letreiro.
func _ko_beat() -> Dictionary:
	var b: Dictionary = _last_hit_beat if int(_last_hit_beat.get("side", -1)) == _winner else {}
	return b if not b.is_empty() else {"type": "golpe", "side": _winner, "z": "head"}


func replay_take() -> int:
	return int(replay.get("take", -1))


## Quem está com o controle na mão pode cortar a reprise e voltar ao ao vivo.
func cut_replay() -> void:
	if not in_replay() or replay.get("pend", "") == "end":
		return
	replay["take"] = (replay.win as Array).size() - 1
	replay["pend"] = "end"
	replay["hold"] = 0.01


## Ângulo pedido para a tomada no ar. Vazio deixa a escolha com a câmera.
func replay_shot() -> String:
	var wins: Array = replay.get("win", [])
	var take := replay_take()
	return String(wins[take][5]) if take >= 0 and take < wins.size() and (wins[take] as Array).size() > 5 else ""


func in_replay() -> bool:
	return not replay.is_empty()


# --- Árbitro -------------------------------------------------------------------------------

## O árbitro só acompanha a luta, sem gesto nem intervenção: a vista 3D pode virá-lo para a dupla.
func ref_free() -> bool:
	if (_ended and replay.is_empty()) or _between or _ann > 0.0 or _intro_p() >= 0.0 or _act.has("count"):
		return false
	var type := String(_act.get("type", ""))
	if type in ["solta", "falta", "kd", "medico", "balanca", "aviso", "fim", "levanta", "round"]:
		return false
	return true


## As mãos do árbitro não tocam em ninguém neste instante: cada uma fica do seu lado do corpo.
func ref_hands_apart() -> bool:
	if (_ended and replay.is_empty()) or _between or _ann > 0.0 or _intro_p() >= 0.0:
		return false
	return not String(_act.get("type", "")) in ["solta", "falta", "medico", "fim", "levanta"]


## Acompanha a dupla pelo lado com mais espaço; separa o clinch, aponta no knockdown, entra para
## parar a luta e levanta a mão do vencedor.
## O juiz reage à ação que já chegou ao palco. Não antecipa acertos
## no início da animação e nunca altera o resultado de uma interrupção.
func _read_official(dt: float, mid: float, pos: String) -> void:
	if _between or _ended or _intro_p()>=0.0 or boxing:
		_ref_alert = Vector2(0.,mid)
		return
	var type := String(_act.get("type",""))
	var b: Dictionary = _act.get("b",{})
	var watch := .29 if pos=="clinch" else (.44 if pos=="chao" else 0.)
	var target := mid
	if pos=="chao" and int(st.get("top",-1)) in [0,1]:
		var bottom: Rig2D = rigs[1-int(st.top)]
		target = bottom.px
		if type in ["fin","aperta","pega_pescoco"]:
			watch = .99
		elif type=="gnp":
			watch = .72
	elif type=="clinch" and st.get("cage",false):
		watch = .55
	if type in ["golpe","gnp"] and _act.get("hit",false) and b.get("hit",false):
		var hurt: Rig2D = rigs[1-int(_act.side)]
		target = hurt.px
		var load := smoothstep(.16,.85,float(b.get("dmg",0.)))
		watch = maxf(watch,load*(.91 if b.get("z","head")=="head" else .52))
	elif type in ["kd","balanca","aviso"]:
		watch = 1.
		if int(_act.get("side",-1)) in [0,1]:
			target = rigs[1-int(_act.side)].px
	if rock.size()==2:
		for i in 2:
			var threat := smoothstep(.03,.66,float(rock[i]))
			if threat>watch:
				watch = threat
				target = rigs[i].px
	var rising := watch>_ref_alert.x
	_ref_alert.x = lerpf(_ref_alert.x,watch,1.-exp(-dt*(10. if rising else 1.57)))
	_ref_alert.y = lerpf(_ref_alert.y,target,1.-exp(-dt*(8.6 if rising else 2.9)))


## A parada, como na transmissão: o árbitro parte no instante do golpe, chega correndo por trás da
## dupla, agarra quem está batendo pelo ombro, põe o corpo no meio e encerra com um braço no alto.
const REF_SPRINT := 15.5
const REF_REACTS := 0.13


func _ref_rushes() -> bool:
	return _ended and _winner >= 0 and _ann <= 0.0 and _method in ["KO", "TKO", "FIN"] and not _act.has("count") and replay.is_empty()


## O jogador derrubou e ainda pode bater: o árbitro não chegou.
func finishing() -> bool:
	return _ended and _hunt > 0 and _winner >= 0 and _ann <= 0.0 and replay.is_empty() and _act.get("type", "") == "fim" \
		and _follow < _hunt and _end_t < (_stop_time() - 0.12 if _follow == 0 else _follow_end() - 0.12 - POUNCE_STEP)


## Um toque de golpe depois do nocaute: o primeiro leva o atleta para cima, os outros batem. O resultado já está dado.
func pounce() -> bool:
	if not finishing():
		return false
	if _follow == 0:
		_leap = maxf(_end_t, _pounce_at())
		_walk = false
		_blows.append(_leap + POUNCE_LEAD)
	else:
		_blows.append(maxf(_end_t, _blows[-1] + POUNCE_STEP))
		if _blows[-1] > _follow_end() - 0.12 - POUNCE_STEP * 0.7:
			_blows.pop_back()
			return false
	_follow += 1
	var b: Dictionary = _act.get("b", {})
	b["follow"] = _follow
	b["walk"] = false
	_act["dur"] = maxf(float(_act["dur"]), _stop_time() + _live_after())
	return true


## Hora em que começa o golpe `i` depois do apagão.
func _blow_at(i: int) -> float:
	return _blows[i] if i < _blows.size() else _pounce_at() + POUNCE_LEAD + POUNCE_STEP * float(i)


## O instante em que ele separa os dois, no relógio do fim da luta.
func _stop_time() -> float:
	if _follow > 0:
		return _follow_end()
	if mat_stop():
		return MAT_STOP
	if _method == "TKO" and (_ko_kind == 4 or _fall.is_empty()):
		return 0.62
	if _method == "FIN" and tv_scenes():
		return 0.65 / FIN_PACE
	return maxf(0.5, float(_fall.get("end", 0.55)) + 0.1) + (HUNT_WAIT if _hunt > 0 else 0.0)


## Parada por golpes no chão, com as cenas de TV: quem bate por cima solta mais dois golpes enquanto o árbitro corre; ele
## chega, tira o atleta de cima com as mãos e só depois sinaliza (`tv_release_3d.gd`).
const MAT_STOP := 1.20
const MAT_BLOWS := [0.08, 0.56]


func mat_stop() -> bool:
	return _ended and _method == "TKO" and _ko_kind != 4 and _fall.is_empty() and String(st.get("pos", "")) == "chao" and tv_scenes()


## Nem todo nocaute apaga. Em muitos o atleta cai sem pernas mas de olho aberto: cobre o rosto, rola, leva a mão à cabeça
## e ouve o árbitro. Aí não há médico debruçado nele. Quem apaga duro, ou leva pancada demais, apaga mesmo. Só imagem: o
## resultado é o mesmo, e a conta é estável para a reprise e não gasta sorteio.
var _awake_out := false


func awake_ko() -> bool:
	return _ended and _method == "KO" and _awake_out


func _stays_awake(b: Dictionary, style: String, out: Rig2D) -> bool:
	if b.has("awake"):
		return bool(b.awake)
	if _ko_kind not in [0, 1, 2] or style == "apaga":
		return false
	var odds: float = {1: 0.25, 2: 0.70}.get(_ko_kind, 0.58)
	odds *= lerpf(1.15, 0.35, smoothstep(0.9, 1.7, float(b.get("shock", 1.0))))
	return _hash01(_act_n + 7, out.face.hash() % 997) < odds


## Alguém apagou ou se quebrou: o médico entra.
func aid_called() -> bool:
	return CageAid.called(_method, _ko_kind, _fin_how) and not awake_ko()


## Nocaute com golpes depois do apagão, com as cenas de TV: quem bate por cima só sai com as mãos do árbitro nele, um apoio
## de cada vez, e a comemoração começa de pé (`tv_release_3d.gd`).
func top_stop() -> bool:
	return _ended and _method == "KO" and _follow > 0 and _winner >= 0 and spatial_view and tv_scenes()


## O relógio da finalização. Com as cenas de TV ela tem o tempo de gente: quem bateu segue batendo enquanto o árbitro corre,
## as mãos chegam, a pegada se desfaz e só então vem o sinal. Sem elas, tudo acaba antes da reprise.
const FIN_PACE := 0.62


func fin_clock() -> float:
	return _end_t * (FIN_PACE if tv_scenes() else 1.0)


## Quando o árbitro dispara. Com golpes ainda entrando ele chega junto com o último, nem antes
## (ficaria parado olhando) nem muito depois.
func _ref_leaves() -> float:
	return maxf(REF_REACTS, _stop_time() - (1.25 if top_stop() else 0.95)) if _follow > 0 or _hunt > 0 else REF_REACTS


## O X do árbitro: segundos desde que ele tomou o lugar entre os dois. Negativo enquanto ainda separa.
const CROSS_END := 2.4
## Nas cenas de TV os braços sobem, abrem e cruzam no ritmo de gente.
const CROSS_CALM := 0.80
var _cross_t := -1.0


## x: quanto os braços estão no sinal; y: 0 cruzados em X no alto, 1 abertos para os lados.
func ref_cross() -> Vector2:
	if _cross_t <= 0.0 or not _ref_rushes():
		return Vector2.ZERO
	# Com as cenas de TV há tempo para os braços subirem e descerem como os de gente.
	var on := smoothstep(0.0, 0.58 if tv_scenes() else 0.42, _cross_t) * (1.0 - smoothstep(CROSS_END - (0.85 if tv_scenes() else 0.45), CROSS_END, _cross_t))
	if _method == "FIN":
		# A finalização tem menos tempo até a reprise. Um gesto inteiro,
		# depois as mãos voltam para acompanhar quem acabou de bater.
		return Vector2(on, smoothstep(0.37, 1.16, _cross_t))
	# Segura o X um instante, abre os dois braços e cruza de novo, duas vezes, no ritmo de quem quer ser visto do alto.
	var beat := clampf((_cross_t - 0.58) / 0.70, 0.0, 2.0)
	return Vector2(on, 0.5 - 0.5 * cos(TAU * beat))


## Quanto as mãos do árbitro estão em quem venceu, empurrando.
var _ref_grab := 0.0


func ref_grab() -> float:
	return _ref_grab if _ref_rushes() else 0.0


## O sinal ainda está no ar: a imagem fica nele e o árbitro continua de pé.
func ref_signals() -> bool:
	return _ref_rushes() and _end_t > _stop_time() - 0.3 and _cross_t < CROSS_END


## Para que lado quem venceu é tirado. Montado em quem apagou, sai pelas pernas: pela cabeça passaria por cima do rosto
## e do médico, que entra por ali.
func _exit_side() -> float:
	var wr: Rig2D = rigs[_winner]
	var lr: Rig2D = rigs[1 - _winner]
	if _method == "KO" and _follow > 0 and lr.ko:
		# Depois que o árbitro solta o vencedor, o atendimento pode virar o tronco
		# de quem caiu sem inverter o caminho de quem já se afastou.
		if _end_t >= _stop_time() + 0.78 and absf(wr.px - lr.px) > 0.7:
			return signf(wr.px - lr.px)
		var j := lr.joints(0.0, 0.0, 1.0)
		var line := (j["head"] as Vector2).x - (j["hip"] as Vector2).x
		if laid_head.is_finite():
			line = laid_head.x - laid_hip.x
		if absf(line) > 0.7:
			return -signf(line)
	return signf(wr.px - lr.px + 0.001)


func _ref_stops(dt: float) -> Dictionary:
	var wr: Rig2D = rigs[_winner]
	var lr: Rig2D = rigs[1 - _winner]
	var stop := _stop_time()
	var lj := lr.joints(0.0, 0.0, 1.0)
	var chest := ((lj["neck"] as Vector2).x + (lj["hip"] as Vector2).x) * 0.5
	if spatial_view and laid_head.is_finite():
		chest = lerpf(laid_head.x, laid_hip.x, 0.55)
	var toward := _exit_side()
	var standing := _method == "TKO" and _ko_kind == 4
	var run := clampf(absf(_ref_speed) / REF_SPRINT, 0.0, 1.0)
	# As mãos vão para o ombro de quem venceu e empurram até ele sair de cima.
	var grab := smoothstep(stop - 0.30, stop - 0.04, _end_t) * (1.0 - smoothstep(stop + 0.42, stop + 0.78, _end_t))
	var split := smoothstep(stop - 0.02, stop + 0.38, _end_t)
	var beside := lr.px + toward * 2.5 if standing else chest + toward * 0.5
	var hold := wr.px - toward * 1.25
	if absf(hold - chest) > 4.6:
		# Quem venceu nem encostou no outro: não há quem separar, ele vai direto ao caído.
		hold = beside
		grab *= 0.35
	if top_stop():
		# As mãos são as da cena (`tv_release_3d.gd`), que só as leva quando ele já está descendo.
		grab = 0.0
	var out := {"x": lerpf(hold, beside, split), "face": toward}
	if ref_mark.is_finite():
		# Em volume, com os dois na lona, ele trabalha de uma marca só, ao lado deles.
		out.x = ref_mark.x
	if run > 0.35 and absf(ref.px - float(out.x)) > 1.6:
		out.face = signf(float(out.x) - ref.px)
	if _end_t > stop - 0.42 and (wr.px - ref.px) * toward > 0.0:
		# Já entre os dois: recua de frente para quem bate, e não de costas para ele.
		out.face = toward
	_ref_grab = grab
	var pace := cos(TAU * ref.run_phase)
	var p := _relaxed(ref)
	p.merge({"torso": 8.0 + 20.0 * run, "head": -4.0 - 10.0 * run, "crouch": 0.10 + 0.12 * run,
		"na_s": lerpf(18.0, 8.0 - 38.0 * pace, run), "na_e": lerpf(38.0, 82.0, run),
		"fa_s": lerpf(6.0, 8.0 + 38.0 * pace, run), "fa_e": lerpf(40.0, 80.0, run)}, true)
	p = Rig2D.blend(p, _relaxed(ref).merged({"torso": 24.0, "head": -6.0, "crouch": 0.24, "na_s": 88.0, "na_e": 12.0,
		"fa_s": 76.0, "fa_e": 20.0, "tw": 8.0}, true), grab)
	# Os dois braços no alto, cruzados em X e abertos: acabou.
	if _cross_t >= 0.0:
		_cross_t += dt * (CROSS_CALM if tv_scenes() else 1.0)
	elif _end_t > stop + (2.55 if top_stop() else (1.05 if ref_mark.is_finite() else 0.34)) and absf(ref.px - float(out.x)) < 1.5:
		_cross_t = 0.0
	var cross := ref_cross()
	if standing:
		# Em pé, sem responder: abraça quem perdeu e o segura enquanto as pernas dele cedem.
		var hug := smoothstep(CROSS_END - 0.3, CROSS_END + 0.2, _cross_t)
		if hug > 0.0:
			out.face = -toward
		var low := _knees_give()
		p = Rig2D.blend(p, _relaxed(ref).merged({"crouch": 0.14 + 0.34 * low, "torso": 14.0 + 20.0 * low, "head": 8.0,
			"na_s": 84.0 - 22.0 * low, "na_e": 60.0, "fa_s": 96.0, "fa_e": 66.0}, true), hug)
	else:
		if absf(ref.px - beside) < 1.1 and _cross_t >= CROSS_END - 0.1:
			_ref_kneel = minf(1.0, _ref_kneel + dt * (1.0 if tv_scenes() else 3.0))
		p = Rig2D.blend(p, REF_KNEEL, smoothstep(0.0, 1.0, _ref_kneel))
	_signal_stop(p, cross)
	out.pose = p
	return out


## Os dois braços abrem. Há um pequeno contrapeso de ombros
## e de joelhos quando as mãos mudam de direção.
func _signal_stop(p: Dictionary, cross: Vector2) -> void:
	if cross.x <= 0.0:
		return
	var brake := sin(PI * cross.y)
	_mix(p, {"torso": 3.0 + 4.0 * brake, "head": -4.0, "crouch": 0.10 + 0.10 * brake, "tw": 7.0 * brake,
		"na_s": lerpf(102.0, 74.0, cross.y), "na_e": lerpf(95.0, 10.0, cross.y),
		"fa_s": lerpf(162.0, 246.0, cross.y), "fa_e": lerpf(-84.0, -6.0, cross.y)}, cross.x)


## Boca e ênfase no mesmo relógio do gesto, inclusive quando a luta desacelera.
func _ref_call(kind: String, phase: float) -> float:
	if _ref_rushes():
		var stop := _end_t - _stop_time()
		return maxf(0.92 * sin(PI * smoothstep(-0.13, 0.17, stop)),
			0.80 * sin(PI * smoothstep(0.22, 0.51, stop)))
	if kind == "round":
		if _act.get("intro", false):
			if phase > 0.54 and phase < 0.86:
				var local := fposmod(phase - 0.54, 0.16) / 0.16
				return sin(PI * local) * (0.44 + 0.25 * sin(5.0 * PI * local))
			return 0.89 * sin(PI * smoothstep(0.91, 0.997, phase))
		return 0.86 * sin(PI * smoothstep(0.18, 0.72, phase))
	if kind in ["aviso", "solta", "levanta"] and (kind == "aviso" or _act.get("b", {}).get("referee", false)):
		return 0.77 * sin(PI * smoothstep(0.04, 0.44, phase))
	return 0.0


## Quem tomou a sequência em pé ainda fica um instante coberto e depois vai ao joelho.
func _knees_give() -> float:
	return smoothstep(CROSS_END - 0.25, CROSS_END + 0.6, _cross_t)


func _animate_ref(dt: float) -> void:
	var r0: Rig2D = rigs[0]
	var r1: Rig2D = rigs[1]
	var mid := (r0.px + r1.px) * 0.5
	# Fora da linha dos golpes: um passo e meio além de quem está mais perto dele, do lado do
	# centro do octógono (o árbitro de verdade nunca fica colado nas costas de um lutador).
	var half := absf(r1.px - r0.px) * 0.5
	# Evita cruzar a dupla a cada passo que atravessa o centro da lona.
	# 3.47: com a dupla andando pelo octógono, ele só troca de lado
	# quando a grade tira o espaço dele (antes trocava a cada 2,4 U e
	# atravessava os dois).
	if _ref_lane == 0.0:
		_ref_lane = -signf(mid) if absf(mid) > 0.5 else 1.0
	if (mid + (half + 3.8) * _ref_lane) * _ref_lane > bounds - 1.3:
		_ref_lane = -_ref_lane
	var off := (half + 3.8) * _ref_lane
	var pos := String(st.get("pos", "solto"))
	_read_official(dt,mid,pos)
	var attention := _ref_alert.x
	var p := _relaxed(ref)
	# Mãos soltas na altura do cinto, cotovelos junto do corpo: com os antebraços estendidos para a
	# frente o tempo todo ele parecia pedir a separação a cada segundo.
	p.merge({"na_s": 9.0, "na_e": 36.0, "fa_s": 5.0, "fa_e": 40.0, "crouch": 0.14, "torso": 9.0}, true)
	var tx := mid + off
	# Para onde ele olha quando a cena manda (0: segue a regra de sempre).
	var face := 0.0
	_ref_grab = 0.0
	if not _ended:
		_cross_t = -1.0
	if not _ended or _ann > 0.0:
		_ref_kneel = maxf(0.0, _ref_kneel - dt * 3.0)
	var type := String(_act.get("type", ""))
	var pa := float(_act.get("p", 0.0))
	ref.talk = _ref_call(type, pa)
	if _between:
		tx = 0.0
		p = _relaxed(ref)
	elif _ended and _method == "EMP":
		tx = mid
		var even := smoothstep(2.51, 3.06, _ann) * (1.0 - smoothstep(4.1, 4.82, _ann))
		p.merge({"head":-3.0, "torso":1.0, "na_s":24.0 + even*61.0, "na_e":19.0,
			"fa_s":-21.0 - even*61.0, "fa_e":14.0}, true)
	elif _ended and _method == "DEC" and _ann <= 0.0:
		tx = mid
		p = _relaxed(ref)
		p.merge({"torso": 2.0, "head": -6.0}, true)
	elif _ann > 0.0 and _winner >= 0:
		# Anúncio: no meio dos dois, de frente para o vencedor, uma mão em cada pulso; na hora
		# levanta o braço de quem venceu.
		var raise := smoothstep(2.53, 3.06, _ann) * (1.0 - smoothstep(4.28, 5.08, _ann))
		tx = _ann_c
		p = _relaxed(ref)
		p.merge({"torso": 2.0, "head": -4.0 - 8.0 * raise, "na_s": lerpf(38.0, 150.0, raise), "na_e": lerpf(16.0, 8.0, raise), "fa_s": -36.0, "fa_e": 12.0}, true)
		# Solta os dois pulsos e recua para deixar a câmera chegar ao vencedor.
		var clear := smoothstep(4.36, 6.18, _ann)
		var away := signf(float(_ann_from[1 - _winner]) - float(_ann_from[_winner]))
		tx += away * 4.9 * clear
		_mix(p, {"fa_s": 12.0, "fa_e": 28.0, "na_s": 5.0, "na_e": 35.0, "tw": 26.0}, clear)
		if _iv != null:
			# Entrevista (1.73): o árbitro sai do quadro pelo lado de quem perdeu.
			var sw := signf(float(_ann_from[_winner]) - float(_ann_from[1 - _winner]))
			tx = clampf(_ann_c - (sw if sw != 0.0 else 1.0) * 8.5, -bounds + 0.8, bounds - 0.8)
			p = _relaxed(ref)
			if absf(tx - ref.px) > 0.3:
				face = signf(tx - ref.px)
				p.merge({"torso": 6.0, "na_s": 12.0 + 14.0 * sin(ref.px * 2.2), "fa_s": -6.0 - 14.0 * sin(ref.px * 2.2)}, true)
	elif _act.has("count") and pa < 0.975:
		# O árbitro acompanha quem caiu, mantendo o braço oposto
		# estendido para o canto neutro até o fim da contagem.
		var fallen: Rig2D = rigs[1 - int(_act.side)]
		var phase := _boxing_count()
		var risen := smoothstep(0.59, 0.87, pa) if type == "kd" else 0.0
		if _act.has("rise"):
			risen = smoothstep(0.55, 1.0, float(_act.rise))
		var swing := 1.0 - smoothstep(0.03, 0.79, fposmod(phase, 1.0))
		var release := 1.0 - smoothstep(0.81, 0.97, pa)
		tx = fallen.px + fallen.dir * (lerpf(0.5, 1.7, risen) if spatial_view else lerpf(3.0, 2.05, risen))
		face = -fallen.dir
		p.merge({"torso": 29.0 - 19.0 * risen, "crouch": 0.44 - 0.36 * risen,
			"head": 11.0 - 18.0 * risen, "na_s": 51.0 + 35.0 * swing + 18.0 * risen,
			"na_e": 15.0 + 27.0 * (1.0 - swing), "fa_s": -59.0 * release + 43.0 * (1.0 - release),
			"fa_e": 12.0 + 4.0 * risen}, true)
	elif _ended and _winner >= 0 and _method in ["KO", "TKO"]:
		var scene := _ref_stops(dt)
		tx = float(scene.x)
		face = float(scene.face)
		p = scene.pose
	elif _ended and _winner >= 0:
		var wr: Rig2D = rigs[_winner]
		var lr: Rig2D = rigs[1 - _winner]
		if _method == "FIN":
			# Separa primeiro. O sinal só vem depois das batidas e da
			# chegada do árbitro. O braço do vencedor espera o anúncio.
			var clock := fin_clock()
			var release := smoothstep(0.49, 0.84, clock)
			_ref_grab = smoothstep(0.11, 0.42, clock) * (1.0 - release)
			var toward := signf(wr.px - lr.px + 0.001)
			tx = lerpf(mid - 0.6 * toward, lr.px + 1.72 * toward, release)
			if ref_mark.is_finite():
				# Em volume ele trabalha de uma marca só, ao lado dos dois.
				tx = ref_mark.x
			if _cross_t >= 0.0:
				# Com as cenas de TV o sinal tem o tempo dele; sem elas, acaba antes da reprise.
				_cross_t += dt * (CROSS_CALM if tv_scenes() else 1.76)
			elif clock >= (1.62 if tv_scenes() and ref_mark.is_finite() else 0.69) and absf(ref.px - tx) < 1.65:
				# Nas cenas de TV ele antes ajoelha, tira a pegada com as mãos e se levanta (`tv_release_3d.gd`).
				_cross_t = 0.0
			var care := smoothstep(CROSS_END - 0.30, CROSS_END, _cross_t)
			face = toward if care < 0.52 else -toward
			p.merge({"crouch": 0.55 + 0.18 * care, "torso": 30.0 + 12.0 * care, "head": 4.0,
				"na_s": 62.0 - 23.0 * care, "na_e": 24.0, "fa_s": 50.0 - 38.0 * care, "fa_e": 36.0}, true)
			_signal_stop(p, ref_cross())
		else:
			# À espera do resultado: no meio dos dois, sem encostar. O braço só sobe no anúncio.
			tx = lerpf(wr.px, lr.px, 0.5)
			p = _relaxed(ref)
			if boxing:
				tx = wr.px - signf(wr.px - lr.px + 0.001) * 1.3
				p.merge({"na_s": 160.0, "na_e": 10.0, "torso": -4.0}, true)
	elif _ended:
		tx = mid
		p.merge({"na_s": 150.0, "na_e": 20.0, "fa_s": 150.0, "fa_e": 20.0}, true)
	elif type == "round":
		tx = mid
		var intro_on := bool(_act.get("intro", false))
		# Na apresentação ele espera no centro e só dá o sinal quando os dois chegam.
		var up := smoothstep(0.86, 0.92, pa) if intro_on else 1.0
		var chop := smoothstep(0.94, 0.99, pa) if intro_on else smoothstep(0.3, 0.6, pa)
		if intro_on:
			tx = 0.0
			p = _relaxed(ref)
			if pa < 0.44:
				var inspecting := _intro_who(pa)
				var athlete: Rig2D = rigs[inspecting]
				var sd := 1.0 if inspecting == 0 else -1.0
				if fposmod(pa, 0.22) / 0.22 < 0.5:
					# Reserva o comprimento dos dois antebraços. Muito perto, o
					# árbitro precisaria girar o cotovelo sobre a própria cabeça.
					tx = athlete.px + (2.53 + 1.94 * athlete.reach_k * athlete.height_k) * sd
					# A revista é um corte de apresentação em cada portão, antes da encarada.
					ref.px = tx
					p.merge({"torso": 10.0, "head": 18.0, "na_s": 37.0, "na_e": 78.0, "fa_s": 42.0, "fa_e": 67.0}, true)
				else:
					# Revista feita (1.73): ele sai do quadro e o canto fica só com o lutador, que é
					# chamado pelo locutor e faz o gesto dele.
					tx = athlete.px + 7.5 * sd
			elif pa > 0.54 and pa < 0.86:
				# Instruções finais, primeiro ao azul e depois ao vermelho.
				var command := smoothstep(0.54,0.61,pa) * (1.0 - smoothstep(0.79,0.86,pa))
				face = 1.0 if pa < 0.70 else -1.0
				var emphasis := sin(PI * fposmod((pa-0.54)/0.16,1.0))
				p.merge({"torso":4.0 + 6.0*command, "head":-6.0 + 7.0*emphasis,
					"na_s":24.0 + command*(36.0 + 12.0*emphasis), "na_e":52.0 - 29.0*emphasis, "fa_s":-43.0*command}, true)
				if spatial_view:
					# Em volume ele olha para os dois do fundo: as mãos falam à frente do peito, sem abrir para trás.
					face = 1.0
					p.merge({"na_s":14.0 + command*(20.0 + 14.0*emphasis), "na_e":38.0 + 34.0*command - 16.0*emphasis,
						"fa_s":8.0 + 18.0*command, "fa_e":40.0 + 34.0*command}, true)
		if up > 0.0:
			# O sinal com o braço de trás deixa a linha dos olhos livre.
			var release := smoothstep(0.968, 1.0, pa) if intro_on else smoothstep(0.62, 0.92, pa)
			var cut := up * (1.0 - release)
			p.merge({"fa_s": lerpf(float(p.get("fa_s", 12.0)), lerpf(152.0, 60.0, chop), cut),
				"fa_e": 11.0 + 23.0 * release, "na_s": 18.0 - 20.0 * cut, "torso": 6.0 + 14.0 * chop * cut,
				"head": -9.0 * cut, "tw": -18.0 * cut, "crouch": 0.12 + 0.19 * cut * chop}, true)
	elif type == "balanca":
		var dfd: Rig2D = rigs[1 - clampi(int(_act.get("side", 0)), 0, 1)]
		tx = dfd.px + off * 0.45
		p.merge({"torso": 22.0, "head": 12.0, "na_s": 70.0, "na_e": 30.0}, true)
	elif type == "aviso":
		tx = mid + off * 0.68
		p.merge({"crouch": 0.42, "torso": 26.0, "na_s": 65.0 + 16.0 * sin(pa * TAU), "na_e": 24.0}, true)
	elif (type == "solta" and _act.get("b", {}).get("referee", false)) or (type == "falta" and _foul_stops(_act["b"])) or (type == "levanta" and _act["b"].get("referee", false)):
		tx = mid
		var reach := smoothstep(0.02, 0.24, pa) * (1.0 - smoothstep(0.70, 0.99, pa))
		_mix(p, {"na_s": 92.0, "na_e": 6.0, "fa_s": 86.0, "fa_e": 10.0, "torso": 18.0,
			"tw": 12.0, "head": -13.0, "crouch": 0.29}, reach)
	elif type == "kd":
		tx = mid + off * 0.6
		p.merge({"torso": 28.0, "na_s": 75.0, "na_e": 0.0}, true)
	elif pos == "chao":
		# No chão o juiz fica de fora, agachado olhando, sem ficar em cima da luta.
		# Fica do lado das pernas de quem está embaixo; colados na grade, dá a volta pela cabeça.
		var tpi := clampi(int(st.get("top", 0)), 0, 1)
		var rb: Rig2D = rigs[1 - tpi]
		var sd := rb.dir
		tx = rb.px + sd * 4.0
		if absf(tx) > bounds - 1.0:
			tx = rb.px - sd * 4.8
		# Agachado com as mãos nos joelhos, a cabeça erguida olhando a luta; quando a briga esquenta
		# (golpe por cima, finalização), a mão de cá sai do joelho, aberta, pronta para entrar.
		var ready := smoothstep(.41,.92,attention)
		# Sai da linha do quadril e acompanha o rosto ou a mão livre.
		tx -= signf(tx-rb.px)*ready*.87
		p.merge({"crouch": 0.9, "torso": 50.0, "head": -30.0, "na_s": lerpf(4.0, 58.0, ready), "na_e": lerpf(4.0, 34.0, ready), "fa_s": 0.0, "fa_e": 6.0}, true)
	elif pos == "clinch":
		# Perto o bastante para separar, mas um passo longe: antes ficava colado nas costas de um deles.
		tx = mid + signf(off) * (half + 3.2)
		p.merge({"crouch": .28+.32*attention,"torso": 14.+15.*attention,"head":-7.,
			"tw":16.*_ref_lane,"na_s":20.+18.*attention,"na_e":45.,"fa_e":57.},true)
	elif not boxing:
		# Ameaça real abre a linha de visão, sem perseguir cada finta.
		tx += clampf(_ref_alert.y-mid,-1.8,1.8)*attention*.74
		tx -= _ref_lane*(1.42*attention+.48*float(st.get("cage",false)))
	tx = clampf(tx, -bounds + 1.0, bounds - 1.0)
	var dirt := signf(mid - ref.px)
	if _intro_p() >= 0.0 and _intro_p() < 0.44:
		var inspected := _intro_who(_intro_p())
		dirt = signf((rigs[inspected] as Rig2D).px - ref.px)
	if _ended and _winner >= 0 and not (type == "fim" and pa < 0.7):
		dirt = signf((rigs[_winner] as Rig2D).px - ref.px)
		if _ann > 0.0:
			dirt = signf(float(_ann_from[_winner]) - float(_ann_from[1 - _winner]) + 0.001)
	if face != 0.0:
		dirt = face
	if dirt != 0.0 and not is_equal_approx(dirt, ref.dir):
		ref.dir = dirt
		ref.pose = Rig2D.swap_sides(ref.pose)
		ref.reset_feet()
	p["crouch"] = float(p.get("crouch", 0.0)) + 0.03 * sin(_time * 3.0) * (1.0 - _ref_kneel)
	var intervention := (type == "solta" and bool(_act.get("b", {}).get("referee", false))) or type in ["falta", "kd", "medico", "gnp", "aperta"] or (_ended and _ann < 0.0)
	ref.gesture = lerpf(ref.gesture, 1.0 if intervention else 0.16, 1.0 - exp(-11.0 * dt))
	ref.blink = _blink_at(ref)
	if not _ended and pos == "solto" and _intro_p() < 0.0 and not intervention:
		var move := clampf((tx - ref.px) * ref.dir * 0.38, -1.0, 1.0)
		var swing := move * sin(ref.px * 2.25) * 14.0
		# Acompanha a aproximação baixando o centro do corpo. Ombros e
		# braços oscilam em oposição aos passos, mantendo as mãos livres.
		var watch := 1.0 - smoothstep(1.05, 2.98, half)
		var breath := sin(_rt * 2.12 + ref.staff_phase)
		# De longe os braços pendem; quando a dupla encurta, as mãos sobem prontas para entrar.
		p["na_s"] += swing * 0.7 + watch * 9.0 - 4.5
		p["fa_s"] -= swing * 0.7 + 3.0 - 2.0 * breath - watch * 6.0
		p["na_e"] += watch * 16.0 - 9.0 - swing * 0.31
		p["fa_e"] += watch * 14.0 - 12.0 + swing * 0.27
		p["torso"] += move * 4.0 + watch * 5.6
		p["tw"] = 5.4 * breath - swing * 0.8 + 6.0 * watch
		p["rib"] = 0.65 * breath
		p["spine"] = 2.7 + 4.1 * watch
		p["head"] = float(p.get("head", 0.0)) + 2.0 + 2.2 * sin(_rt * 1.73 + ref.staff_phase) - move * 4.0 - 6.4 * watch
		p["crouch"] += 0.08 * absf(move) + 0.096 * watch
	if ref_free() and not boxing:
		var bias := clampf((_ref_alert.y-mid)*ref.dir,-1.7,1.7)
		p["tw"] = float(p.get("tw",0.))+7.8*bias
		if pos=="solto":
			p["crouch"] += .28*attention
			p["torso"] += 13.*attention
			p["head"] -= 7.8*attention
			p["na_s"] += 27.*attention
			p["na_e"] += 12.*attention
			p["fa_s"] += 14.*attention
		elif pos=="chao":
			p["head"] += attention*9.
			p["tw"] += _ref_lane*12.
		ref.gesture = maxf(ref.gesture,.71*attention)
	# No sinal os braços varrem rápido: com a mola de sempre o X não chegava a fechar.
	ref.pose = Rig2D.blend(ref.pose, p, 1.0 - exp(-lerpf(8.0, 22.0, ref_cross().x) * dt))
	# Ajoelhado, o pé de trás deita com a canela na lona (o pé plantado puxaria a perna para cima).
	var kneel_on := _ref_kneel < 0.3
	if ref.plant != kneel_on:
		ref.plant = kneel_on
		if kneel_on:
			ref.reset_feet()
	# Corre, mas não mais rápido que um homem correndo (antes o lerp atravessava a lona num salto).
	var stepx := (tx - ref.px) * (1.0 - exp(-(4.0 if _ended else 2.2) * dt))
	if _ref_rushes() and dt > 0.0:
		# A parada é uma corrida: arranca, chega em cima e freia nos últimos dois passos.
		var gap := tx - ref.px
		var speed := signf(gap) * minf(REF_SPRINT, sqrt(2.0 * 52.0 * absf(gap)) * 0.86)
		_ref_speed = move_toward(_ref_speed, speed if _end_t > _ref_leaves() else 0.0, 62.0 * dt)
		ref.px += clampf(_ref_speed * dt, -absf(gap), absf(gap))
	elif ref_free() and not boxing and dt>0.:
		var speed := clampf(stepx/dt,-7.5,7.5)
		_ref_speed = move_toward(_ref_speed,speed,(22.+19.*attention)*dt)
		ref.px = clampf(ref.px + _ref_speed*dt,-bounds+1.,bounds-1.)
	else:
		_ref_speed = 0.
		ref.px += clampf(stepx, -7.5 * dt, 7.5 * dt)
	if _ref_rushes() and absf(_ref_speed) > 2.6 and ref.plant:
		ref.run_feet(_ref_speed, dt)
	else:
		ref.step_feet(dt)
	if _winner >= 0 and _ann > 1.5 and _ann < 4.56 and _iv == null:
		# Resolve a pegada depois da passada, já na profundidade em que o
		# árbitro vai ser desenhado. O punho não sobe antes da leitura.
		var clasp := smoothstep(1.5, 2.03, _ann)
		var hands := {"A": ref, "V": rigs[_winner], "L": rigs[1 - _winner]}
		var wrist: Vector2 = (rigs[_winner] as Rig2D).joints(0.0, 0.0, 1.0).na_wr
		var depth := _ref_depth()
		var anchor := wrist + (wrist - Vector2(_cam, -_lens_height)) * depth / _lens_distance
		SubScenes.apply_grab(hands, ["A", "na"], 1.0, clasp * (1.0 - smoothstep(4.1, 4.55, _ann)), 0.19, anchor)
		if _method not in ["KO", "TKO", "medical"]:
			SubScenes.apply_grab(hands, ["A", "fa", "L", "na_wr", 0.0, -0.12, 1.0], 1.0, clasp * (1.0 - smoothstep(2.44, 2.83, _ann)))
	if _intro_p() >= 0.0 and _intro_p() < 0.44:
		var inspected := _intro_who(_intro_p())
		var phase := fposmod(_intro_p(), 0.22) / 0.22
		var weight := smoothstep(0.25, 0.31, phase) * (1.0 - smoothstep(0.42, 0.48, phase))
		var who := {"T": ref, "B": rigs[inspected]}
		SubScenes.apply_grab(who, ["T", "na", "B", "na_wr", 0.0, -0.2, 1.0], 1.0, weight, 0.21)
		SubScenes.apply_grab(who, ["T", "fa", "B", "fa_wr", 0.0, -0.2, 1.0], 1.0, weight, 0.21)


## Quanto do fôlego some com o tanque no fim.
const SPENT := 0.72


## Quem está sem ar se ouve: o puxão quando o peito começa a subir, a soltada quando ele desce.
func _pant(i: int, was: float) -> void:
	var r: Rig2D = rigs[i]
	var tired := clampf(1.0 - float(stamina[i]), 0.0, 1.0)
	var need := smoothstep(0.30, 0.95, maxf(r.winded, 0.72 * float(_strain[i]) + 0.30 * tired))
	if need < 0.05 or r.ko or time_scale > 1.5 or _ended or _queue.size() > 5 or not _audible():
		return
	for half in 2:
		var turn := PI * (half - 0.42)
		if floorf((float(_breath_phase[i]) - turn) / TAU) > floorf((was - turn) / TAU):
			var beat := _audio_beat()
			beat["side"] = i
			Sfx.fight(("ar_fora_" if half == 1 else "ar_dentro_") + ("f" if r.fem else "m"), lerpf(-26.0, -13.5, need) + 1.5 * half, 0.05, beat)


## Integra a cadência em vez de multiplicar o tempo total pela frequência nova.
## Assim um golpe no fim do round não teletransporta o corpo no ciclo da passada.
func _advance_rhythm(dt: float) -> void:
	for i in 2:
		var r: Rig2D = rigs[i]
		var tired := clampf(1.0 - float(stamina[i]), 0.0, 1.0)
		var target := clampf(0.8 * tired + 0.65 * float(_effort_target[i]), 0.0, 1.0)
		var rate := 5.5 if target > float(_strain[i]) else 1.65
		var strain := lerpf(float(_strain[i]), target, 1.0 - exp(-rate * dt))
		_strain[i] = strain
		var tempo := float(r.manner["tempo"])
		r.perspire(dt, tired * 0.95 + strain * 0.48 + minf(0.33, 0.0055 * _time), _between)
		# O fôlego e o apoio voltam aos poucos mesmo entre dois lances
		# distantes, sem reiniciar a fase da respiração nem da passada.
		r.winded *= exp(-dt / 9.0)
		# Tanque vazio também é falta de ar: a boca abre, a guarda desce e o peito arfa no terceiro round mesmo sem golpe no corpo.
		if not boxing:
			r.winded = maxf(r.winded, SPENT * smoothstep(0.42, 0.90, tired))
		r.sting *= exp(-dt / 15.0)
		var cycle := float(_rhythm_phase[i]) * 0.66 + float(r.manner.phase)
		var drift := lerpf(_hash01(floori(cycle), i), _hash01(floori(cycle) + 1, i), smoothstep(0.0, 1.0, fposmod(cycle, 1.0)))
		var was := float(_breath_phase[i])
		_breath_phase[i] += dt * (1.6 + 0.16 * tempo + 3.2 * strain + 1.48 * r.winded)
		_pant(i, was)
		_rhythm_phase[i] += dt * tempo * (1.0 - 0.32 * strain) * (0.87 + 0.26 * drift - 0.15 * r.sting) * _response.cadence[i]


func _reset_stride() -> void:
	_guard_exit = {}
	_guard_clock = -1.0
	_duel.reset()
	_response.reset()
	_acting.reset()
	for body: HitReaction in _yield:
		body.reset()
	_stride_speed.fill(0.0)
	_side_speed.fill(0.0)
	_balance.fill(Vector4.ZERO)
	_chest_follow.fill(Vector4.ZERO)
	_brake_load.fill(Vector2.ZERO)
	_vel.fill(0.0)
	_orbit_steps.fill(0.0)
	_cut_angle = Vector2.ZERO
	_lane_width = Vector2(1.58, 0.0)
	_arc_speed = 0.0
	_arc_depth = 0.0
	_angle_advantage = 0.0
	_escape_side = 0.0
	_escape_rate = 0.0


## O motor escolhe o lado livre. A câmera acompanha a rotação do par com
## atraso e os atletas descrevem dois arcos opostos no chão. Em golpes e
## quedas as duas profundidades convergem antes do instante de contato.
## O mais depressa que a dupla anda junta no controle, em U/s (65 cm/s).
const WALK_TOP := 3.05
## Saída do canto: folga de cada lado no sinal do árbitro (após a apresentação eles já estão mais perto) e o passo até o meio.
const OUT := 5.2
const OUT_INTRO := 3.4
const WALK_IN := 4.3


func _track_space(dt: float) -> float:
	var live := _live_cam() and not _walk_on() and not _loc_on()
	var upright: bool = live and st.pos == "solto"
	var travel := float(st.get("lane", sin(_time * 0.84) * 0.62)) if upright else 0.0
	if _follow_floor:
		var plane: Vector2 = _direct.floor_turn
		travel = clampf(angle_difference(mat_turn.x, -plane.x) / 0.42, -1.0, 1.0)
	# A mão que mede distância pode ficar à frente enquanto a base já
	# sai da linha. O motor indica quem avança e quem tem a saída livre.
	var presser := clampi(int(st.get("mover", 0)), 0, 1)
	var evader := 1 - presser
	if upright and not boxing and not AppSettings.reduce_motion and _response.trapped[presser] > 0.86:
		# Na virada de iniciativa, quem está contra a tela ainda precisa sair.
		evader = presser
	var move := String(st.get("move", "circular"))
	var wall := smoothstep(0.45, 0.90, absf(float(st.get("space", 0.0))))
	if upright and bool(st.cage):
		wall = 1.0
	var role := (1.0 if evader == 0 else -1.0) * (0.42 if move == "circular" else 1.0)
	# Ao trocar quem persegue e quem contorna, os dois ainda carregam
	# a velocidade transversal da passada anterior.
	var goal := role if upright else 0.0
	var turn := _damped(_escape_side - goal, _escape_rate, 7.1, 1.0, dt)
	_escape_side = goal + turn.x
	_escape_rate = turn.y
	var lane_target := 0.0
	if upright and not AppSettings.reduce_motion and direct_side() < 0:
		var strain := float(_strain[evader])
		var cycle := (_time + float(rigs[evader].manner.phase)) / (2.58 + 0.36 * float(rigs[evader].inertia))
		var phase := fposmod(cycle, 1.0)
		var bias := signf(travel) if absf(travel) > 0.04 else signf(sin(PI * cycle))
		var cut := move == "cortar"
		var tempo := 0.31 if cut else 0.46
		var exit_step := smoothstep(0.04, tempo, phase) * (1.0 - smoothstep(0.56, 0.94, phase))
		# Junto à grade há menos espaço. Após um passo lateral vem o
		# ajuste curto da base, sem oscilação extra durante o contato.
		var trail := smoothstep(0.51, 0.71, phase) * (1.0 - smoothstep(0.75, 1.0, phase))
		var room := (0.54 if int(st.dist) < 2 else 0.29) * (1.0 - 0.47 * wall)
		# Contra o limite, transforma o recuo num passo ao longo da
		# lateral. O corte do adversário fecha parte dessa saída.
		if wall > 0.0:
			var edge := float(st.get("angle", 0.0)) * (1.0 if evader == 0 else -1.0)
			var open := clampf(0.69 + edge * 0.44 - (0.15 if cut else 0.0), 0.26, 0.95)
			room = lerpf(room, open * (0.95 if ring else 1.14), wall)
			var plant := smoothstep(0.06, 0.32, phase) * (1.0 - smoothstep(0.48, 0.94, phase))
			exit_step = lerpf(exit_step, plant, wall)
		room *= (rigs[evader] as Rig2D).style_motion.gait.w
		room *= 1.0 + _duel.offset.z
		lane_target = bias * (exit_step - trail * (0.32 if cut else 0.14)) * room
		# A saída de uma esquiva prolonga o arco no lado escolhido pelo motor.
		lane_target += bias * _response.lane * (1.0 - minf(1.0, absf(lane_target)))
		lane_target *= (1.0 - 0.52 * strain) * (1.0 - _eng)
	var drive := _damped(_cut_angle.x - lane_target, _cut_angle.y, 6.3, 0.91, dt)
	_cut_angle = Vector2(lane_target + drive.x, drive.y)
	travel += _cut_angle.x * maxf(0.0, 1.0 - absf(travel))
	var edge := float(st.get("angle", 0.0)) if upright else 0.0
	_angle_advantage = lerpf(_angle_advantage, edge, 1.0 - exp(-5.0 * dt))
	var outside: Rig2D = rigs[evader]
	var mobility := clampf((1.0 - 0.32 * float(_strain[evader]) - 0.28 * outside.leg_dmg) / outside.inertia, 0.46, 1.13)
	# Frear o arco ao pisar perto da grade. O tronco precisa passar
	# por cima do pé plantado antes de inverter a direção lateral.
	var arc_speed := (11.0 if direct_side() >= 0 else 4.8 - 0.52*wall) * mobility
	var arc := _damped(_arc_depth - travel, _arc_speed, arc_speed, 0.94, dt)
	_arc_depth = clampf(travel + arc.x, -1.0, 1.0)
	_arc_speed = arc.y
	var edge_limit := 1.0 - smoothstep(0.45, 0.85, absf(float(st.get("space", 0.0))))
	var moving_camera := live and not ring and not AppSettings.reduce_motion
	var rig_yaw: float = [0.137, 0.0, -0.134, 0.209][_plan] * _cage_side if moving_camera else 0.0
	# A câmera tangencia a grade na disputa por posição, com menos
	# deslocamento junto aos postes. A perspectiva segue a mesma curva
	# nos painéis, na torcida, na lona e nas marcas do replay.
	var tracking := 0.354 * _arc_depth + 0.105 * _angle_advantage + rig_yaw
	var press := (0.19 if _plan == 3 else 0.096) * _cage_side if bool(st.cage) else 0.0
	var pan := lerpf(press, tracking, edge_limit) if moving_camera else 0.0
	pan = clampf(pan, -0.349, 0.349)
	_azimuth = lerpf(_azimuth, pan, 1.0 - exp(-2.7 * dt))
	if not upright:
		return 0.0
	var free := 1.0 - smoothstep(0.0, 0.96, _eng)
	var side_step := 0.0
	if not boxing and not AppSettings.reduce_motion and direct_side()<0:
		# A mão de medida mantém o ângulo. Só o golpe precisa
		# fechar o eixo antes de atingir a superfície do adversário.
		if _duel.measure:
			free = 1.0
		elif _duel.exit_lane!=0.0 and _eng>0.0:
			var opening := 1.0
			if _act.get("type")=="golpe":
				var key := String(_act.b.get("k",""))
				# A mão sai primeiro. Depois de um chute, esperar o
				# calcanhar voltar antes de iniciar o desvio lateral.
				var start := 0.79 if key in LEG_FREE else _contact_time(key)+0.083
				opening = smoothstep(start,1.0,float(_act.p))
				if not _queue.is_empty() and _queue[0].type=="golpe":
					opening = 0.0
			side_step = _duel.exit_lane*opening*(1.0-free)
	if _act.get("type", "") == "golpe":
		var hit_at := _contact_time(String(_act["b"].get("k", "")))
		free *= 1.0 - smoothstep(0.0, maxf(0.08, hit_at * 0.88), float(_act["p"]))
	elif not _act.is_empty() and _act["type"] not in ["estudo", "finta", "move", "pausa"]:
		return 0.0
	# 3.47: contorno mais largo. Quem circula passa à frente do outro na
	# lente e a diferença de tamanho mostra a profundidade do octógono.
	var width := (1.92 if int(st.dist) == 0 else (1.58 if int(st.dist) == 1 else 1.0)) * 1.3
	width *= 1.0 - (0.29 if ring else 0.21) * wall
	# Distância e proximidade da grade mudam entre lances. Transportar
	# a largura anterior evita saltos de profundidade na troca de faixa.
	var radius := _damped(_lane_width.x - width, _lane_width.y, 7.0, 1.0, dt)
	_lane_width = Vector2(width + radius.x, radius.y)
	return _arc_depth * _lane_width.x * free * (0.65 if AppSettings.reduce_motion else 1.0) + side_step


## Sem relógio próprio: o tempo é o da luta, então a câmera lenta e a pausa seguram o gesto no lugar.
func _live_on(dt: float, open: bool) -> void:
	if boxing or AppSettings.reduce_motion or not _live_cam() or archive_clip or st.pos != "solto":
		if st.pos != "solto":
			_acting.reset()
		return
	var gap := absf(footwork_line().x) - _idle_gap(1)
	var free := [false, false]
	for i in 2:
		free[i] = open and not (rigs[i] as Rig2D).ko and float(_eng) < 0.35
	var closing := -1.0
	if int(bug.get("r", 0)) >= int(bout_info.get("rounds", bug.get("rounds", 99))):
		closing = float(UfcTv._secs(String(bug.get("clock", ""))))
	_acting.tick(dt, free, smoothstep(-1.9, 0.9, gap), Vector2(_strain[0], _strain[1]), direct_side(), closing)


## A mão da frente pergunta e o adversário reage um instante depois. A dupla
## compartilha o tempo da aproximação, sem consumir a semente da luta.
## x é a pressão de quem entra e y a resposta do outro, ambos com sinal do lado.
func _measure_range() -> Vector2:
	if not _live_cam() or st.pos != "solto" or int(st.dist) >= 2 or _act.get("type", "") not in ["", "pausa", "estudo", "move"]:
		return Vector2.ZERO
	var clock := 0.5 * (float(_rhythm_phase[0]) + float(_rhythm_phase[1]))
	var beat := floori(clock / 2.25)
	var phase := fposmod(clock, 2.25)
	var bias := 0.5 + 0.21 * (float(rigs[0].manner.press) - float(rigs[1].manner.press))
	bias += 0.18 * _duel.pressure
	var who := 0 if _hash01(beat, 137) < clampf(bias, 0.22, 0.78) else 1
	var other := 1 - who
	var wait := _time - maxf(float(_read_at[who]), float(_threw_at[who]))
	var free := smoothstep(0.37, 0.93, wait) * (1.0 - smoothstep(0.04, 0.57, _eng))
	free *= 1.0 - smoothstep(0.04, 0.36, maxf(float(rock[0]), float(rock[1])))
	var mover: Rig2D = rigs[who]
	free *= 1.0 - 0.38 * mover.sting - 0.22 * mover.winded
	var at := phase - 0.48 * _hash01(beat, 293)
	var release := 0.41 + 0.41 * _hash01(beat, 411)
	var show := smoothstep(0.0, 0.27, at) * (1.0 - smoothstep(release, release + 0.39, at))
	# Às vezes a mão da frente faz uma ameaça curta antes de medir.
	# A segunda extensão não gera golpe, contato nem estatística.
	if _hash01(beat, 807) < 0.32:
		show = maxf(show * 0.64, 0.93 * smoothstep(0.45, 0.77, at) * (1.0 - smoothstep(0.84, 1.28, at)))
	# A ameaça de quem tem mais alcance chega antes do segundo apoio.
	var delay := 0.155 - 0.09 * _duel.reading[other] - 0.058 * _duel.reach_edge[who]
	var read := at - (maxf(0.10,delay) + 0.16 * float(_strain[other]) + 0.09 * _hash01(beat, 828))
	var answer := smoothstep(0.0, 0.21, read) * (1.0 - smoothstep(release, release + 0.51, read))
	return Vector2(show, answer) * free * (1.0 if who == 0 else -1.0)


## Separação no plano do piso, em unidades do esqueleto. A leitura
## também funciona no replay porque usa só as posições já gravadas.
func footwork_line() -> Vector2:
	var first: Rig2D = rigs[0]
	var second: Rig2D = rigs[1]
	return Vector2(second.px - first.px, float(second.pose.get("orbit", 0.0)) - float(first.pose.get("orbit", 0.0)))


func _animate(dt: float) -> void:
	# Só a luta em pé usa a cadência da escola. Quedas, entradas, replays
	# gravados, árbitro e cerimônias têm coreografia própria.
	var standing: bool = _live_cam() and st.pos == "solto" and not _walk_on() and not _loc_on() and _act.get("type", "") in ["", "move", "estudo", "pausa", "golpe", "finta"]
	for r: Rig2D in rigs:
		r.style_motion.active = standing
	var measuring: bool = standing and _act.get("type", "") in ["", "move", "pausa", "estudo"]
	# Quem joga segura a própria guarda enquanto o golpe do rival vem, e até depois dele.
	var covering: bool = standing and direct_side() >= 0 and _act.get("type", "") == "golpe" and int(_act.side) != direct_side()
	if direct_side() >= 0:
		_follow_direct(dt, measuring, covering)
	if boxing or AppSettings.reduce_motion or not _live_cam() or st.pos != "solto":
		_response.reset()
	else:
		_response.tick(dt, st, rigs, _duel, _vel, _strain, _cage_side, measuring)
	_advance_out(dt)
	_advance_rhythm(dt)
	_live_on(dt, measuring)
	_duel.tick(dt, standing)
	if direct_side() < 0:
		_advance_roam(dt, standing)
	else:
		_advance_fence(dt)
	_center_mix = 1.0 - exp(-(9.0 if direct_side() >= 0 else 1.21) * dt)
	if measuring and direct_side() >= 0:
		_center_mix = 1.0 - exp(-17.0 * dt)
	_range_beat = Vector2.ZERO if direct_side() >= 0 else _measure_range()
	_advance_dart(dt, measuring)
	_advance_switch(dt, measuring)
	if _drives_clinch():
		_center_mix = 1.0 - exp(-5.0 * dt)
	var old_turn := mat_turn
	_follow_floor = standing and spatial_view and not ring and not boxing and not mat_busy and not AppSettings.reduce_motion \
		and direct_side() >= 0 and _direct.has("floor_turn") and _direct.pos == "solto"
	_advance_circle(dt, standing)
	var orbit := _track_space(dt)
	var ground := Transform2D.IDENTITY
	if _follow_floor:
		# A segunda rotação é só a parte que o enquadramento ainda não
		# acompanhou. A linha projetada e o piso recompõem o eixo do motor.
		var plane: Vector2 = _direct.floor_turn
		var lag := clampf(angle_difference(mat_turn.x, -plane.x), -0.42, 0.42)
		var freedom := 1.0 - smoothstep(0.0, 0.80, _eng)
		orbit = sin(lag) * 0.5 * _range_gap(float(_direct.range)) * freedom
		var side := clampf(plane.y * ARENA / 3.55, -CIRCLE_SIDE, CIRCLE_SIDE)
		var shift := clampf(cos(lag) * side - mat_turn.y - sin(lag) * _cx, -1.12, 1.12)
		_pair_depth = _glide_base(_pair_depth, shift * freedom, 4.0, dt)
		var angle := angle_difference(old_turn.x, mat_turn.x)
		ground = Transform2D(angle, Vector2(0.0, old_turn.y).rotated(angle) - Vector2(0.0, mat_turn.y))
	elif _pair_depth != Vector2.ZERO:
		# Ao agarrar, preserve o meio da dupla enquanto o clinch fecha.
		_pair_depth = _glide_base(_pair_depth, 0.0, 4.0, dt) if spatial_view and _live_cam() else Vector2.ZERO
		if _pair_depth.length_squared() < 0.000001:
			_pair_depth = Vector2.ZERO
	if spatial_view and not boxing:
		orbit = _glide(orbit * _arrived() + _tie_turn, dt)
	var exiting := measuring and not boxing and not AppSettings.reduce_motion and direct_side()<0 and (_duel.measure or _duel.exit_lane!=0.0)
	var stepping := (measuring and _eng < 0.14) or bool(_act.get("measure",false)) or exiting or _drives_clinch()
	for r: Rig2D in rigs:
		r.walk_ahead = stepping or String(st.pos) == "clinch"
		r.full_step = spatial_view and standing and not boxing
		r.floor_motion = _follow_floor and stepping
		r.unweight = standing and not boxing and _act.get("type") == "golpe"
	var tg := _targets()
	var poses: Array = tg[0]
	var pxs: Array = tg[1]
	var dirs: Array = tg[2]
	var fast := not _act.is_empty() and String(_act["type"]) in ["golpe", "gnp", "estudo", "balanca", "fin", "escapa", "kd", "pega_pescoco", "passa", "repoe", "raspa", "aperta", "disputa", "solta"]
	var ap := 1.0 - exp(-(10.0 if fast else 4.5) * dt)
	for i in 2:
		if not (_raw[i] as Dictionary).is_empty():
			(rigs[i] as Rig2D).pose = _raw[i]
			_raw[i] = {}
	_free_legs(dirs, poses)
	var coming := _away > 0.0 and _intro_p() < 0.0
	if coming:
		pxs[0] = float(pxs[0]) - _away
		pxs[1] = float(pxs[1]) + _away
	# O corpo vem um pouco atrás do alvo: a caminhada só acaba quando ele chega. Um golpe no caminho encerra antes.
	_out = String(_act.get("type", "")) in ["", "round", "move", "estudo", "pausa"] and st.pos == "solto" and not _ended and not _between \
		and (coming or _out and maxf(_out_left[0], _out_left[1]) > 0.08)
	# No chão ninguém fica de pé plantado: o joelho e o quadril vão à lona como a pose manda.
	var s_now: Dictionary = st
	var sole_load := 1.0
	if not _act.is_empty():
		var crossing := float(SWITCH.get(String(_act["type"]), 0.0))
		var phase := float(_act["p"])
		if phase < crossing:
			s_now = _prev
		# O pé transfere o peso ao joelho antes da queda. Na subida
		# recebe a carga depois de voltar à base. A janela acompanha
		# o tempo do golpe, inclusive na câmera lenta do replay.
		if crossing > 0.0 and (_prev.get("pos") == "chao") != (st.pos == "chao"):
			var seconds := absf(phase - crossing) * float(_act["dur"])
			sole_load = smoothstep(0.0, 0.17, seconds)
	var floor_on := String(s_now.get("pos", "")) == "chao" and not _ended and not _between and not _corner_on()
	if _act.has("from_rise"):
		floor_on = float(_act.p) < 0.76
		sole_load = smoothstep(0.60, 0.92, float(_act.p))
	if _act.get("chase", "") != "" and float(_act.p) >= 0.52:
		floor_on = true
	# Mantém a distância real quando a dupla muda de eixo no plano da lona.
	if absf(orbit) > 0.001:
		var half_gap := 0.5 * (float(pxs[1]) - float(pxs[0]))
		var projected := sqrt(maxf(0.0, half_gap * half_gap - orbit * orbit))
		var inset := signf(half_gap) * minf(0.75, absf(half_gap) - projected)
		pxs[0] += inset
		pxs[1] -= inset
	if String(s_now.pos) == "clinch" and not floor_on:
		_close_in(pxs)
	if measuring and stepping and direct_side() >= 0 and not boxing:
		# Na perseguição a dupla pode andar mais depressa do que o
		# apoio disponível. Reserve a passada necessária para abrir
		# ou fechar a distância antes de deslocar os dois juntos.
		var current := 0.5 * (float(rigs[0].px) + float(rigs[1].px))
		var pressure := 0.5 * (float(pxs[0]) + float(pxs[1])) - current
		var clearance := float(pxs[1]) - float(pxs[0]) - footwork_line().x
		var budget := maxf(0.0, WALK_TOP - 5.5 * absf(clearance)) / 11.0
		var shift := clampf(pressure, -budget, budget) - pressure
		pxs[0] += shift
		pxs[1] += shift
	for i in 2:
		var r: Rig2D = rigs[i]
		var tg_pose: Dictionary = (poses[i] as Dictionary).duplicate()
		# Quem abre o ângulo atravessa mais lona. A translação comum
		# conserva a separação entre os dois e zera no choque.
		var pivot_center := _pair_depth.x if _follow_floor or _pair_depth != Vector2.ZERO else 0.31 * _escape_side * orbit
		tg_pose["orbit"] = (orbit if i == 0 else -orbit) + pivot_center
		# Só a esquiva confirmada no motor sai do eixo de contato.
		# A câmera de replay recebe esta mesma profundidade no quadro.
		if standing and _duel.evasion != 0.0 and not _direct.has("heads") and _act.get("type") == "golpe" and i != int(_act.side) and not AppSettings.reduce_motion:
			tg_pose["orbit"] += _duel.lateral(float(_act.p), _contact_time(String(_act.b.get("k", ""))))
		var old_depth := float(r.pose.get("orbit", 0.0))
		if _follow_floor and stepping and old_turn != mat_turn:
			r.follow_floor(ground)
			old_depth = (ground * Vector2(r.px, old_depth)).y
		var lateral := (float(tg_pose.orbit) - old_depth) / maxf(dt, 0.001)
		_side_speed[i] = lerpf(float(_side_speed[i]), clampf(lateral, -4.2, 4.2) if stepping else 0.0, 1.0 - exp(-20.0 * dt))
		if absf(orbit) > 0.001 or (_follow_floor and stepping and absf(float(_side_speed[i])) > 0.05):
			# A linha do peito gira junto à direção do adversário.
			var line := atan2(2.0 * orbit, maxf(1.4, absf(float(pxs[1]) - float(pxs[0]))))
			var lead_sign := 1.0 if r.lead() == "n" else -1.0
			tg_pose["tw"] = float(tg_pose.get("tw", 0.0)) + rad_to_deg(line) * float(dirs[i]) * lead_sign * 0.77
			var outside := _angle_advantage if i == 0 else -_angle_advantage
			var travel_speed := float(_side_speed[i]) if stepping else _arc_speed * float(dirs[i])
			var pivot := clampf(absf(travel_speed) * 0.45, 0.0, 1.0) * minf(absf(orbit), 1.0)
			var leg := r.lead() if travel_speed > 0.0 else r.rear()
			# A passada depende da distância transversal percorrida. Quem
			# abre o ângulo pisa antes de o outro ajustar a base.
			var load := minf(1.0, absf(travel_speed) * 0.68)
			if not stepping:
				load *= minf(1.0, absf(orbit) * 2.8)
			var opening := _escape_side if i == 0 else -_escape_side
			var stride := (1.0 + 0.27 * opening) * (1.0 - 0.25 * float(_strain[i]))
			var total := float(_orbit_steps[i]) + absf(travel_speed) * dt * 4.25 * stride
			_orbit_steps[i] = fposmod(total, TAU)
			var gait := sin(total + 0.38 * opening)
			load *= stride
			var step: String = leg if gait >= 0.0 else (r.rear() if leg == r.lead() else r.lead())
			var lift := load * gait * gait
			if stepping:
				# O joelho segue o pé realmente suspenso, mesmo se o
				# lutador mudou o sentido da órbita no meio do passo.
				var height := float(r.feet_up.nl) - float(r.feet_up.fl)
				step = "n" if height > 0.0 else "f"
				lift = load * smoothstep(0.001, 0.15, absf(height))
				var base := "f" if step == "n" else "n"
				_add(tg_pose, {base+"l_pivot":0.36, base+"l_k":6.0, "crouch":0.045,
					"tw":4.0 if step == "n" else -4.0, base+"a_s":6.0}, lift)
			_add(tg_pose, {step+"l_h": 6.4, step+"l_k": 12.5, "tw": 5.0 * signf(gait),
				"head": -2.7, "rib": -0.15}, lift)
			_add(tg_pose, {"crouch": 0.075, "torso": 1.8, "x": -0.052}, load - lift)
			_add(tg_pose, {"crouch": 0.084, "head": -4.0 * outside, "torso": 3.0 * outside,
				leg + "l_h": 5.0, leg + "l_k": 9.0, leg + "l_pivot": 0.52}, pivot)
		if measuring:
			_upright(i, tg_pose)
			if i == direct_side():
				_direct_pose(r, tg_pose)
			elif direct_side() >= 0:
				_tell_pose(r, tg_pose)
		elif covering and i == direct_side():
			_direct_pose(r, tg_pose, _cover_room())
		poses[i] = tg_pose
		if _act.is_empty() or String(_act["type"]) != "golpe":
			r.slide_max = move_toward(r.slide_max, 2.4, dt * 6.0)
		var falling := _falling() == i
		var kd := not _ended and _act.has("fall") and int(_act.fall.i) == i and (floor_on or float(_act.p) < 0.88)
		if not falling and not _fall.is_empty() and int(_fall["i"]) == i and not bool(_fall.get("baked", false)):
			# A queda acabou de soltar o corpo (anúncio): o deslocamento vira posição, sem pulo.
			_fall["baked"] = true
			r.px += float(r.pose.get("x", 0.0)) * r.dir
			r.pose["x"] = 0.0
		if r.plant != (not floor_on and not falling and not kd):
			r.plant = not floor_on and not falling and not kd
			if r.plant:
				r.reset_feet()
		if not falling and not kd and r.pose.has("fall_mix"):
			r.pose.erase("fall_mix")
			r.pose.erase("fall_height")
		if not is_equal_approx(r.dir, float(dirs[i])):
			r.dir = float(dirs[i])
			r.pose = (poses[i] as Dictionary).duplicate()
			_pv[i] = {}
			if floor_on:
				# No chão a virada é um corte: o corpo já aparece do outro lado.
				r.px = float(pxs[i])
			r.reset_feet()
		elif kd:
			r.pose.merge(tg_pose, true)
			_pv[i] = {}
			if String(_act.b.get("z", "")) not in ["body", "leg", "legs"]:
				_fall_contacts(_act.fall, float(_act.p) * float(_act.dur))
		else:
			_spring(i, poses[i], dt, fast, 1.0 if falling else 0.0)
			if falling:
				_fall_drive(i, poses[i])
		# A profundidade já foi amortecida em _track_space. Uma segunda mola
		# atrasaria as mãos e os pés na projeção em relação ao alvo.
		r.pose["orbit"] = tg_pose["orbit"]
		r.pose["sole_load"] = sole_load
		# No chão, a perna que ainda está longe de onde a posição pede está passando para o outro
		# lado: enquanto passa, não segura o corpo.
		for sd: String in ["nl", "fl"]:
			var gap := 0.0
			var asked := 0.0
			if floor_on:
				var tg_p: Dictionary = poses[i]
				gap = absf(wrapf(float(tg_p.get(sd + "_h", 0.0)) + float(tg_p.get("rot", 0.0)) - float(r.pose.get(sd + "_h", 0.0)) - float(r.pose.get("rot", 0.0)), -180.0, 180.0))
				asked = float(tg_p.get("sw_" + sd, 0.0))
			var unloading := maxf(smoothstep(30.0, 60.0, gap), asked)
			var weight := float(r.swing[sd])
			r.swing[sd] = move_toward(weight, unloading, dt * (5.2 if unloading > weight else 3.0))
		# Empurrão do golpe: o corpo vai para trás e volta para a distância com os próprios passos.
		_impact_momentum[i] *= exp(-2.8 * dt)
		var return_rate := 6.6 / r.inertia * (1.0 - 0.29 * r.leg_dmg - 0.13 * r.residual)
		var travel := _damped(float(_push[i]), float(_push_v[i]), return_rate, 1.0, dt)
		_push_v[i] = travel.y
		_push[i] = clampf(travel.x, -2.2, 2.2)
		var was := r.px
		# Ninguém desliza mais rápido do que um passo largo (as idas ao canto são caminhadas).
		var vmax := (18.0 if fast else 9.0) * dt
		var bolting: bool = _ended and i == _winner and _bolting(String(r.manner.get("cele", "")))
		if bolting:
			vmax = 15.0 * dt
		var doing := String(_act.get("type", ""))
		if doing == "solta" or (String(s_now.pos) == "clinch" and doing in ["", "move", "pausa", "clinch", "estudo", "golpe"]):
			# Empurrar alguém agarrado até a grade é trabalho de perna: a base acompanha em passos
			# curtos. Mais rápido que isso o quadril caía e o joelho da frente raspava na lona.
			vmax = (4.2 if fast else 3.4) * dt
		var want := float(pxs[i]) + float(_push[i])
		if doing == "golpe" and _act.has("sure") and not bool(_act.hit) and i != int(_act.side) and (bool(_act.b.get("hit", false)) or String(_act.b.get("def", "")) in ["block", "check", "cover", "shell", "guard", "parry"]):
			# A mão já saiu e vai encontrar este corpo: ele não continua indo embora dela, só cede o que falta para a distância do golpe.
			want = r.px + maxf(minf(0.0, absf(float(rigs[1].px) - float(rigs[0].px)) - _eng_gap), (want - r.px) * r.dir) * r.dir
		if absf(want) > bounds - 0.6 and float(_push_v[i]) * want > 0.0:
			# A grade cede, absorve a maior parte do impulso e devolve só uma fração.
			_fence_wob = maxf(_fence_wob, minf(0.85, absf(float(_push_v[i])) * 0.18))
			r.secondary_impact(float(_push_v[i]) * r.dir * 0.23, "body")
			_push_v[i] *= -0.31 if ring else -0.19
			_push[i] = signf(want) * maxf(0.0, bounds - 0.6 - absf(float(pxs[i])))
		var advance := clampf(lerpf(r.px, want, ap) - r.px, -vmax, vmax)
		if stepping and absf(float(_push_v[i])) < 0.38:
			advance = _advance_base(i, r, want, dt)
		elif spatial_view and standing and not boxing and not AppSettings.reduce_motion and not bolting:
			advance = _advance_burst(i, r, want, dt)
		else:
			_stride_speed[i] = clampf(advance / maxf(0.001, dt), -4.0, 4.0)
			_brake_load[i] = Vector2.ZERO
		r.px = clampf(r.px + advance, -bounds + 0.6, bounds - 0.6)
		_out_left[i] = maxf(0.0, (float(pxs[i]) - r.px) * r.dir + _away) if _out else -1.0
		if dt > 0.0005:
			_vel[i] = lerpf(float(_vel[i]), (r.px - was) / dt, 1.0 - exp(-14.0 * dt))
			var length := r.style_motion.gait.y if standing else 1.0
			_step[i] = float(_step[i]) + absf(r.px - was) * TAU / (3.0 * length)
		var going := _lunge_weight(i)
		# O pé da frente sai no primeiro quadro para pousar junto com a mão, e volta com ela.
		var out_there: bool = going > 0.5 and float(_act.p) < float(_act.get("at", 0.4)) + 0.12
		if out_there:
			var key := String(_act.b.get("k",""))
			r.stride_out = _stride_out(key)
			if key.begins_with("jab") and not boxing and not AppSettings.reduce_motion and direct_side()<0:
				# O antepé motor ainda está empurrando quando a luva
				# alcança o alvo. Recolher a base depois do cotovelo.
				var at := _contact_time(key)
				var follow := smoothstep(0.74*at,at+0.105,float(_act.p))
				r.stride_out.x = (0.86-0.36*_duel.reach_edge[i])*_duel.mobility[i]
				r.stride_out.y = 0.44*follow
		elif _act.get("measure",false) and i==int(_act.side):
			var lift := smoothstep(0.0,0.19,float(_act.p))*(1.0-smoothstep(0.46,0.83,float(_act.p)))
			r.stride_out = Vector2(0.49-0.18*_duel.reach_edge[i],0.0)*lift*_duel.mobility[i]
		else:
			r.stride_out = r.stride_out.move_toward(Vector2.ZERO,dt*6.0)
		r.lunge = move_toward(r.lunge, going, dt * 9.0)
		if bolting and dt > 0.0005 and absf(r.px - was) / dt > 3.2:
			r.run_feet((r.px - was) / dt, dt)
		else:
			r.step_feet(dt)
		if not ring and (s_now.pos == "clinch" or _act.get("type","") == "queda"):
			# A passada calculada antes do contato continua no ar. O
			# calcanhar encontra o rodapé, depois o joelho recebe o peso.
			var limit := bounds - 0.075*r.height_k
			for foot: String in ["nl","fl"]:
				r.feet[foot] = clampf(float(r.feet[foot]),-limit,limit)
		if stepping:
			_balance_taps(r)
		if not boxing and not AppSettings.reduce_motion:
			_balance_step(i,r,dt,stepping)
		r.flash = maxf(0.0, r.flash - dt * 3.0)
		r.wince = maxf(0.0, r.wince - dt * 2.4)
		r.smirk = maxf(0.0, r.smirk - dt * 0.9)
	_yield_to_blows(dt)
	_apply_ik(dt)
	_carry_root(dt, standing)
	_settle_grips(dt, floor_on or String(s_now.pos) == "clinch")
	_pose_hands(dt, String(s_now.pos))
	if not ring and not _ended and not _between and (floor_on or s_now.pos == "clinch" or _act.get("type","") in ["queda","mat_return"]):
		_keep_inside(floor_on)
	if _ended and _signature > 0 and _ann >= GESTURE_AT and _iv == null and replay.is_empty():
		_victory_support()
	_greet.hands(self)
	for athlete: Rig2D in rigs:
		athlete.scalp_contact = athlete.hair_pressure(rigs[1] if athlete == rigs[0] else rigs[0]) if s_now.pos == "clinch" else 0.0
		athlete.secondary(dt)


## Projeção do par contra o painel lateral. O centro do quadril sozinho
## deixa a cabeça passar pela tela no giro da queda. Deslocar os dois pela
## mesma distância mantém os ganchos e a mão que já segura o adversário.
const PANEL_RADII := {"head":0.52, "neck":0.50, "sh":0.46, "hip":0.59,
	"na_el":0.19, "fa_el":0.19, "na_wr":0.28, "fa_wr":0.28,
	"nl_kn":0.24, "fl_kn":0.24, "nl_an":0.22, "fl_an":0.22, "nl_toe":0.09, "fl_toe":0.09}


func _keep_inside(on_floor: bool) -> void:
	var correction := 0.0
	var edge := bounds + (0.50 if spatial_view else 0.40)
	# Na entrada nas pernas o pescoço sai por fora da coxa em 3D.
	# Reservar também o arco da nuca antes de soltar os pés.
	var shoot := 0.0
	if spatial_view and _act.get("type","")=="queda":
		var phase := float(_act.p)
		shoot = smoothstep(0.13,0.30,phase)*(1.0-smoothstep(0.47,0.58,phase))
	for r: Rig2D in rigs:
		if absf(r.px) < edge - 6.2*r.height_k:
			continue
		var j := r.joints(0.0,0.0,1.0)
		for part: String in PANEL_RADII:
			var at := (j[part] as Vector2).x + correction
			var radius := float(PANEL_RADII[part]) + (0.37*shoot if part=="head" else 0.0)
			var room := edge - radius*float(j.U)
			correction += clampf(at,-room,room) - at
	if absf(correction) < 0.00001:
		return
	for r: Rig2D in rigs:
		r.px += correction
		# No clinch os pés ficam plantados. Na entrada da queda e
		# na lona o marcador do pé acompanha a bacia para que a IK
		# não empurre o tornozelo de volta pelo rodapé.
		if on_floor or _act.get("type","") == "queda":
			for leg: String in ["nl","fl"]:
				r.feet[leg] = float(r.feet[leg]) + correction


## Quem agarra primeiro encosta e só depois os dois andam para onde a luta foi. Com os dois indo para a
## grade no mesmo passo a distância entre eles não fechava, e a pegada passava segundos de braço esticado.
func _close_in(pxs: Array) -> void:
	var gap := float(pxs[1]) - float(pxs[0])
	var now: float = rigs[1].px - rigs[0].px
	if gap * now <= 0.0:
		return
	var apart := smoothstep(0.08, 0.45, absf(now) - absf(gap))
	# Enquanto falta encostar, o meio da dupla anda bem menos do que cada um consegue andar.
	var here: float = (rigs[0].px + rigs[1].px) * 0.5
	var stride := lerpf(bounds, 0.30, apart)
	var middle := here + clampf((float(pxs[0]) + float(pxs[1])) * 0.5 - here, -stride, stride)
	pxs[0] = middle - gap * 0.5
	pxs[1] = middle + gap * 0.5


## A queda começa do corpo como ele está na tela, já dobrado ou jogado para
## trás. Voltar antes à guarda faria o atleta se levantar para depois cair.
func _keep_yield(i: int) -> void:
	var body: HitReaction = _yield[i]
	if body.resting():
		return
	if (_raw[i] as Dictionary).is_empty():
		body.apply((rigs[i] as Rig2D).pose)
	else:
		_raw[i] = {}
	body.reset()


## O soco em pé leva a base junto. No chute a perna de apoio fica onde pisou.
func _lunge_weight(i: int) -> float:
	if _act.is_empty() or _act.type != "golpe" or int(_act.side) != i or String(st.pos) != "solto":
		return 0.0
	var k := String(_act.b.get("k", ""))
	if k in LEG_FREE or k in SPINS or not CONTACT.has(k):
		return 0.0
	return 1.0 - smoothstep(0.62, 0.86, float(_act.p))


func _stride_out(k: String) -> Vector2:
	if not spatial_view or boxing or not CONTACT.has(k) or not String(CONTACT[k][0]).ends_with("a"):
		return Vector2.ZERO
	return Vector2(0.90, 0.50) if String(CONTACT[k][0]).begins_with("L") else Vector2(0.72, 0.60)


## Soma à pose o que o corpo cedeu ao golpe. A pose limpa fica em `_raw` e
## volta no quadro seguinte, antes das molas. O 3D tem a própria reação.
func _yield_to_blows(dt: float) -> void:
	for i in 2:
		var body: HitReaction = _yield[i]
		if spatial_view or AppSettings.reduce_motion or not _live_cam():
			body.reset()
			(rigs[i] as Rig2D).face_push = Vector2.ZERO
			continue
		var swinging: bool = not _act.is_empty() and String(_act.type) in ["golpe", "gnp", "queda"] and int(_act.side) == i
		var falling: bool = _falling() == i or (_act.has("fall") and int(_act.fall.i) == i)
		body.tick(dt, swinging, falling)
		var r: Rig2D = rigs[i]
		r.face_push = body.skin()
		if body.resting():
			continue
		if (_raw[i] as Dictionary).is_empty():
			_raw[i] = r.pose.duplicate()
		body.apply(r.pose)
		if not falling and not r.ko:
			_hold_spine(r.pose)


## A coluna tem fim de curso. Coreografia, mola e choque somados dobravam o tronco para trás como borracha: passado
## o limite, o que sobra vira passo atrás e joelho, que é como um corpo de verdade escapa do golpe.
func _hold_spine(pose: Dictionary) -> void:
	var back := -(float(pose.get("torso", 0.0)) + 0.6 * float(pose.get("spine", 0.0)))
	if back > 13.0:
		var kept := 13.0 + 11.0 * (1.0 - exp(-(back - 13.0) / 11.0))
		var spare := back - kept
		pose["torso"] = float(pose.torso) + spare
		pose["x"] = float(pose.get("x", 0.0)) - minf(0.22, spare * 0.011)
		pose["crouch"] = clampf(float(pose.get("crouch", 0.0)) + minf(0.12, spare * 0.006), 0.0, 1.0)
	var nape := -float(pose.get("head", 0.0))
	if nape > 26.0:
		pose["head"] = -(26.0 + 20.0 * (1.0 - exp(-(nape - 26.0) / 20.0)))


## Velocidade em U/s. A perna de apoio acelera o quadril. Ao inverter
## a direção ele ainda percorre a distância de frenagem antes de voltar.
func _advance_base(i: int, r: Rig2D, target: float, dt: float) -> float:
	if dt <= 0.0:
		return 0.0
	var pace := r.style_motion.gait
	var grip := r.support_factor()
	var power := clampf((0.62 + 0.38 * grip) * (1.0 - 0.29 * float(_strain[i]) - 0.22 * r.leg_dmg) / r.inertia, 0.38, 1.17)
	var velocity := float(_stride_speed[i])
	var heel_room := (1.98 if ring else 2.06) * r.height_k
	var edge := bounds - heel_room
	var gap := clampf(target, -edge, edge) - r.px
	var brake := 34.0 * power
	var reversing := gap * velocity < 0.0
	var stopping := reversing or velocity * velocity > 2.0 * brake * absf(gap)
	var cap := (6.6 if gap * r.dir > 0.0 else 5.8) * pace.y * sqrt(power)
	cap *= _response.cadence[i]
	var lateral := clampf(absf(float(_side_speed[i])) / 4.2, 0.0, 0.9)
	cap *= sqrt(1.0 - lateral * lateral)
	# O calcanhar precisa de espaço para terminar a passada antes do
	# limite da lona. A frenagem também vale se o alvo mudar de lado.
	var limit := sqrt(2.0 * brake * absf(gap))
	# No controle, o próprio motor já acelera e freia a meta. A base
	# pode alcançá-la mais cedo, respeitando os mesmos limites do apoio.
	var follow := 11.0 if direct_side() >= 0 and st.pos == "solto" else 5.7
	var goal := clampf(gap * follow, -minf(cap, limit), minf(cap, limit))
	var accel := brake if stopping or absf(goal) < absf(velocity) else 23.0 * power * pace.x * _response.cadence[i]
	var next := move_toward(velocity, goal, dt * accel)
	var force := clampf((next - velocity) * r.dir / (dt * 27.0), -1.0, 1.0)
	var resist := -signf(velocity * r.dir) * force
	var weight := Vector2(force, maxf(0.0, resist))
	_brake_load[i] = Vector2(_brake_load[i]).lerp(weight, 1.0 - exp(-16.0 * dt))
	_stride_speed[i] = next
	return 0.5 * (velocity + next) * dt


## A freada desloca o peso para o pé que chega. O tórax absorve esse
## deslocamento com atraso. Integrar uma só vez na simulação e guardar
## as duas fases na fita, inclusive quando a câmera muda de lado.
func _balance_step(i: int, r: Rig2D, dt: float, moving: bool) -> void:
	var aim := Vector4.ZERO
	if moving:
		var lead := r.lead()+"l"
		var rear := r.rear()+"l"
		var front_lift := float(r.feet_up[lead])+float(r.feet_tap[lead])
		var back_lift := float(r.feet_up[rear])+float(r.feet_tap[rear])
		var step := smoothstep(0.0,0.138,back_lift) - smoothstep(0.0,0.138,front_lift)
		var forward := clampf(float(_vel[i])*r.dir/2.81,-1.0,1.0)
		var across := clampf(float(_side_speed[i])/1.82,-1.0,1.0) * (1.0 if lead=="nl" else -1.0)
		var stop: Vector2 = _brake_load[i]
		var drive := clampf(0.74*step - 0.31*stop.x,-1.0,1.0)
		aim = Vector4(forward,across,drive,stop.y)
	var now: Vector4 = _balance[i]
	var lag: Vector4 = _chest_follow[i]
	var inertia := clampf(r.inertia*(1.0+0.25*float(_strain[i])),0.82,1.36)
	_balance[i] = now.lerp(aim,1.0-exp(-27.0*dt/inertia))
	_chest_follow[i] = lag.lerp(now.lerp(_balance[i],0.5),1.0-exp(-13.5*dt/inertia))


## O toque rítmico do pé da frente não pode tirar o último apoio
## enquanto o outro pé cruza a lona. Saltos têm sua própria pose.
func _balance_taps(r: Rig2D) -> void:
	for leg: String in ["nl", "fl"]:
		var other := "fl" if leg == "nl" else "nl"
		var airborne := smoothstep(0.002, 0.033, float(r.feet_up[other]))
		r.feet_tap[leg] = float(r.feet_tap[leg]) * (1.0 - airborne)
		# Uma passada longa pode ter sido calculada antes da freada.
		# O calcanhar precisa pousar no piso, sem passar pelo painel.
		var edge := bounds - 0.16 * r.height_k
		r.feet[leg] = clampf(r.feet[leg], -edge, edge)


## A IK trabalha sobre a pose crua a cada quadro. Uma mão que troca de alvo
## não pode pular diretamente para a pegada nova. Contém o avanço articular
## no espaço local, sem amortecer o golpe, o giro do corpo ou a queda.
func _settle_grips(dt: float, close: bool) -> void:
	var kind: String = _act.get("type", "")
	var limit: bool = (close or not _ikw.is_empty() or kind in ["queda", "mat_return", "passa", "raspa"]) and kind not in ["golpe", "gnp", "kd"] and not _ended
	for i in 2:
		var r: Rig2D = rigs[i]
		var last: Dictionary = _last_grip[i]
		if limit and not last.is_empty() and is_equal_approx(float(_grip_side[i]), r.dir):
			for joint: String in JOINT_SPEED:
				if not last.has(joint) or not r.pose.has(joint):
					continue
				var before := float(last[joint])
				var gap := Rig2D.pose_delta(joint, before, float(r.pose[joint]))
				var cap := float(JOINT_SPEED[joint]) * dt * (0.65 if close else 0.87)
				if absf(gap) > cap:
					if (_raw[i] as Dictionary).is_empty():
						_raw[i] = r.pose.duplicate()
					r.pose[joint] = before + clampf(gap, -cap, cap)
		_grip_side[i] = r.dir
		# Reter a pose por referência deixaria a mola sobrescrever o quadro anterior.
		for joint: String in JOINT_SPEED:
			last[joint] = float(r.pose.get(joint, 0.0))


## A mão que procura a pegada abre antes do encaixe. Quando prende a
## articulação, os dedos abraçam a superfície. Apoio na lona pede palma aberta.
func _pose_hands(dt: float, position: String) -> void:
	var kind := String(_act.get("type", ""))
	var action: Dictionary = _act.get("b", {})
	var attacker := int(_act.get("side", -1))
	var phase := float(_act.get("p", 0.0))
	var k := String(action.get("k", ""))
	var punch := kind in ["golpe", "gnp"]
	var at := _contact_time(k)
	var pressure := _contact_load(action, phase, at) if punch else 0.0
	var seek := kind in ["clinch", "queda", "fin", "disputa", "aperta", "passa", "raspa", "pega_pescoco"]
	for i in 2:
		var r: Rig2D = rigs[i]
		var striking := ""
		if punch and attacker == i:
			if position == "chao":
				if _act.get("gk", "") in ["soco", "martelo"]:
					striking = String(_act.get("arm", "na"))
			elif CONTACT.has(k):
				var code := String(CONTACT[k][0])
				if code.ends_with("a"):
					striking = (r.lead() if code.begins_with("L") else r.rear()) + "a"
		for side: String in ["na", "fa"]:
			var old := r.hand_near if side == "na" else r.hand_far
			var lead := side == r.lead() + "a"
			var open := (0.24 if lead else 0.13) + 0.085 * r.guard_load
			if r.style_motion.active:
				open = r.style_motion.palm * (1.0 if lead else 0.64) + 0.085 * r.guard_load
			var grasp := 0.0
			var compress := 0.0
			var link: Dictionary = _ikw.get(("0:" if i == 0 else "1:") + side, {})
			if position != "solto" or seek:
				open = 0.57 + (0.29 * sin(PI * phase) if seek else 0.0)
			if not link.is_empty() and not link.get("strike", false):
				var load := clampf(float(link.w), 0.0, 1.0)
				if link.gr[2] == "mat":
					open = lerpf(open, 0.98, load)
					compress = 0.25 * load
				else:
					grasp = smoothstep(0.12, 0.93, load)
					open = lerpf(maxf(0.77, open), 0.46, grasp)
			if kind == "kd" and attacker != i:
				var free := side != r.lead() + "a"
				var post := smoothstep(0.30, 0.46, phase) * (1.0 - smoothstep(0.65, 0.78, phase))
				open = 0.25 + (0.72 if free and position != "chao" else 0.23) * post
				compress = 0.26 * post if free and position != "chao" else 0.0
			elif r.ko or _falling() == i:
				open = 0.48
				grasp = 0.0
			elif _act.get("measure",false) and i==attacker:
				var feel := smoothstep(0.0,0.29,phase)*(1.0-smoothstep(0.55,0.87,phase))
				open = lerpf(open,0.56 if lead else 0.05,feel)
			elif striking == side:
				open *= 1.0 - smoothstep(0.0, at * 0.52, phase) * (1.0 - smoothstep(at + 0.16, 1.0, phase))
				grasp = 0.0
				compress = pressure
			elif punch and i != attacker and not bool(action.get("hit", false)) and _defense(action, r) in ["block", "cover", "parry"]:
				open = 0.46 if action.get("def") == "parry" else 0.08
				compress = pressure * (0.75 if lead else 0.14)
			var state := Vector3(open, grasp, compress)
			if old.x >= 0.0:
				state.x = lerpf(old.x, open, 1.0 - exp(-dt * (44.0 if striking == side else 21.0)))
				state.y = lerpf(old.y, grasp, 1.0 - exp(-dt * 27.0))
			if side == "na":
				r.hand_near = state
			else:
				r.hand_far = state


static func _contact_load(beat: Dictionary, phase: float, at: float) -> float:
	var clean := bool(beat.get("hit", false))
	if not clean and beat.get("def", "") not in ["cover", "parry", "block", "check"] and beat.get("type") != "gnp":
		return 0.0
	var load := float(beat.get("impulse", beat.get("dmg", 0.55) if clean else 0.49))
	return smoothstep(at - 0.045, at, phase) * (1.0 - smoothstep(at + 0.008, at + 0.14, phase)) * clampf(0.31 + 0.87 * load, 0.0, 1.0)


## Resolve as pegadas do quadro por cima da pose das molas (a pose crua volta no quadro seguinte).
func _apply_ik(dt: float) -> void:
	for i in 2:
		(rigs[i] as Rig2D).hold = {"nl": 0.0, "fl": 0.0}
	_sup_w = move_toward(_sup_w, 1.0 if _sup_live else 0.0, 6.0 * dt)
	if _sup_w <= 0.0:
		_sup = {}
	var want: Array = []
	for gr: Array in _grabs:
		var t0 := float(gr[7]) if gr.size() > 7 else 0.2
		want.append({"who": _grab_who, "gr": gr, "e": _grab_e, "w": _release_strength * smoothstep(t0, t0 + 0.12, _grab_p), "direct": true})
	want.append_array(_ik)
	var next := {}
	for it: Dictionary in want:
		var gr: Array = it["gr"]
		var who: Dictionary = it["who"]
		var key := "%d:%s" % [rigs.find(who[String(gr[0])]), String(gr[1])]
		var tgt := "%s:%s" % ["mat" if String(gr[2]) == "mat" else str(rigs.find(who[String(gr[2])])), String(gr[3])]
		var w := float(it["w"])
		# A pegada que ainda está soltando não pode cancelar a IK do
		# soco curto no clinch, nem tomar o lugar do cotovelo.
		if next.has(key) and next[key].get("strike", false) and not it.get("strike", false):
			continue
		if not bool(it["direct"]):
			var old: Dictionary = _ikw.get(key, {})
			var from := float(old.get("w", 0.0)) if String(old.get("tgt", "")) == tgt else 0.0
			w = move_toward(from, w, 6.0 * dt)
		var cp := it.duplicate()
		cp["w"] = w
		cp["tgt"] = tgt
		next[key] = cp
	for key: String in _ikw:
		if not next.has(key):
			var it2: Dictionary = _ikw[key]
			if it2.get("strike", false):
				continue
			it2["w"] = move_toward(float(it2["w"]), 0.0, 8.0 * dt)
			if float(it2["w"]) > 0.001:
				next[key] = it2
	_ikw = next
	var sup := not _sup.is_empty() and not ((_sup["on"] as Array).is_empty() and (_sup["lean"] as Array).is_empty())
	if next.is_empty() and not sup:
		return
	for i in 2:
		if (_raw[i] as Dictionary).is_empty():
			_raw[i] = (rigs[i] as Rig2D).pose.duplicate()
	# Primeiro o corpo assenta no outro, depois as mãos e as pernas agarram, e o apoio é conferido
	# de novo (a pegada pode ter mexido em quem apoia).
	var ref := {}
	if sup:
		ref = SubScenes.support_ref(_sup["who"])
		SubScenes.support(_sup["who"], _sup["on"], _sup["lean"], ref, _sup_w)
	var strike := {}
	for key: String in next:
		var it3: Dictionary = next[key]
		if it3.get("strike", false):
			strike = it3
			continue
		SubScenes.apply_grab(it3["who"], it3["gr"], float(it3["e"]), float(it3["w"]))
	if sup:
		SubScenes.support(_sup["who"], _sup["on"], _sup["lean"], ref, _sup_w)
	if not strike.is_empty():
		_fit_strike(strike)


## A pose de contato já inclui a passada, o apoio e a escápula. No retorno
## a luva passa a seguir o próprio ombro. Misturar a cabeça do adversário
## com uma pose de extensão atrasada fazia o punho avançar pela segunda vez.
func _withdraw_hand(rig: Rig2D, limb: String, shoulder: Vector2, unit: float, k: String, phase: float) -> Vector2:
	var at := _contact_time(k)
	var q := clampf((phase - at) / (1.0 - at), 0.0, 1.0)
	var lead := limb == rig.lead() + "a"
	var jab := k.begins_with("jab")
	var rise := k.begins_with("uppercut") or k == "jab_ascendente"
	var sweep := k.begins_with("gancho") or k.begins_with("cruzado")
	var overhead := k.begins_with("overhand")
	var stopped := not bool(_act.b.get("hit", false))
	var rebound := clampf(float(_act.b.get("recoil", 0.12)), 0.0, 0.56)
	var fatigue := float(_strain[_act.side])
	var elapsed := q * (1.0 + rebound * 0.32 + (0.16 if stopped else 0.0) - fatigue * 0.14)
	var release := smoothstep(0.012, 0.55 if jab else (0.655 if sweep or overhead else 0.58), elapsed)
	var start: Vector2 = _act.punch_start
	# A mão de trás volta protegendo a bochecha. A da frente fica
	# mais longe do rosto, em posição de medir outra vez a distância.
	var guard := Vector2(1.10 if lead else 0.78, -0.976 if lead else -0.87)
	guard.x *= rig.reach_k
	guard.y += 0.145 * fatigue
	# Saída em arco com tangente contínua. O upper ainda sobe logo após
	# o toque, o cruzado contorna a guarda e a direita desce por fora.
	var lift := -0.31 if rise else (0.19 if sweep else (0.27 if overhead else 0.045))
	var arc := sin(PI * release) * (0.38 if stopped else 1.0)
	var path := start.lerp(guard, release)
	path.y += lift * arc
	path.x -= (0.084 + rebound * 0.21) * arc
	return shoulder + Vector2(path.x * rig.dir, path.y) * unit


## Conserva a flexão do cotovelo tanto no passo de entrada quanto no ajuste
## do contato. Usar o alcance total em todo soco transformava o uppercut em direto.
static func _punch_reach(k: String) -> float:
	match k:
		"uppercut_circular":
			return 0.75
		"overhand_curto":
			return 1.02
		"gancho_gazela":
			return 0.92
		"uppercut", "uppercut_frente", "uppercut_intercepta", "uppercut_curto":
			return 0.69
		"gancho_pivo", "gancho_ombro", "cruzado_finta", "gancho", "gancho_tras", "gancho_figado", "soco_curto", "cruzado_corpo":
			return 0.81
		"gancho_longo":
			return 0.94
	return 1.0


## Folga da luva que passou no vazio até o rosto, em raios da cabeça.
const MISS_CLEAR := 1.22


## No passo atrás a mão termina curta. Na saída lateral mantém a
## extensão, passando por cima do ombro. O arco tangente inclui a
## espessura da luva. A correção só existe na projeção, nunca soma
## um acerto, uma defesa na guarda, um som ou um impulso ao registro.
func _clear_miss(r: Rig2D, limb: String, j: Dictionary, jd: Dictionary, face: float, defense: String) -> void:
	var start: Vector2 = j[limb + "_sh"]
	var head: Vector2 = jd.head
	var radius := float(jd.U) * Rig2D.R_HEAD
	var length := _glove_length(r, float(j.U), 0.0)
	var wrist: Vector2 = j[limb + "_wr"]
	var tip := wrist + (wrist - Vector2(j[limb + "_el"])).normalized() * length
	var delta := head - start
	var arm := tip - start
	var gap := (head.x - tip.x) * face
	if gap > 2.7 * radius or arm.length_squared() < 0.0025:
		return
	var goal := tip
	if defense in ["back", "lean"] or String(_act.b.get("k", "")).begins_with("uppercut"):
		var space := 1.52 * radius
		# Desacelera no alcance máximo. Sem a curva, a mão ainda em
		# extensão seguia a cabeça do rival quando ele voltava à base.
		var diff := gap - space
		# A projeção do ombro pode passar pela vertical da cabeça no
		# uppercut. Não desligue a correção na troca de sinal.
		var reach := (sqrt(diff * diff + 0.085 * radius * radius) - diff) * 0.5
		goal.x -= face * reach
	else:
		var limit := asin(clampf(1.4 * radius / maxf(delta.length(), 0.001), 0.0, 0.94))
		var angle := arm.angle_to(delta) * face
		var near := 1.0 - smoothstep(1.14 * radius, 2.7 * radius, gap)
		var bend := clampf(limit - angle, 0.0, 1.45) * near
		goal = start + arm.rotated(-bend * face)
	# Na esquiva a luva só deve contornar a cabeça enquanto cruza a
	# linha de ataque. Mantê-la no arco até o último quadro puxava o
	# punho de volta para cima quando o adversário já estava de pé.
	var at := _contact_time(String(_act.b.get("k", "")))
	var offset := float(_act.p)-at
	var weight := smoothstep(-0.28,-0.108,offset)
	weight *= 1.0-smoothstep(0.095,minf(0.428,1.0-at),offset)
	goal = tip.lerp(goal, 1.0 if r.boxing else weight)
	# Na volta quem esquivou já subiu, e a mão que recolhia passava por
	# dentro do rosto. No recuo ela fica na frente dele. Na saída lateral,
	# em que a luva foi parar atrás da cabeça, volta por cima.
	if defense in ["back", "lean"] or String(_act.b.get("k", "")).begins_with("uppercut"):
		var ahead := (head.x - goal.x) * face - MISS_CLEAR * radius
		goal.x -= face * (sqrt(ahead * ahead + 0.04 * radius * radius) - ahead) * 0.5
	else:
		var side_off := (goal.x - head.x) / (MISS_CLEAR * 1.5 * radius)
		if absf(side_off) < 1.0:
			var roof := MISS_CLEAR * 1.42 * radius * sqrt(1.0 - side_off * side_off)
			var over := (head.y - goal.y) - roof
			goal.y -= (sqrt(over * over + 0.04 * radius * radius) - over) * 0.5 * smoothstep(0.0, 0.35, 1.0 - absf(side_off))
	if tip.distance_squared_to(goal) > 0.000004:
		SubScenes.apply_grab({"A": r}, ["A", limb, "D"], face, 1.0, length, goal)


## Centro da região acolchoada da luva ou do cotovelo. A ponta da luva
## sozinha não serve para medir um gancho que chega com o punho inclinado.
static func _arm_surface(it: Dictionary, j: Dictionary, radius: float) -> Vector2:
	var d: Rig2D = it.who.D
	var k := String(it.k)
	var key := String(it.gr[3])
	var u := float(j.U)
	var pad := maxf(0.0, radius - 0.008 * u)
	var face := -float(it.e)
	if key.ends_with("_wr") or key.ends_with("_el"):
		# A proteção ocupa o segmento inteiro até o centro da luva.
		var arm := key.left(2)
		var elbow: Vector2 = j[arm + "_el"]
		var wrist: Vector2 = j[arm + "_wr"]
		var axis := (wrist - elbow).normalized()
		var out := Vector2(face, 0.0)
		var normal := (out - axis * axis.dot(out) * 0.92).normalized()
		if key.ends_with("_el"):
			return elbow.lerp(wrist, 0.12) + normal * (pad + 0.175 * d.arm_k * u)
		var glove := (0.242 if d.boxing else 0.185) * d.hand_size
		return wrist + axis * (0.126 * d.hand_size * u) + normal * (pad + glove * u)
	if key.ends_with("_sh"):
		return Vector2(j[key]) + Vector2(face, 0) * (pad + 0.266 * u * d.arm_k)
	if key in ["belly", "chest"]:
		# A parede abdominal acompanha a curva lombar e o giro do tórax.
		var up := (Vector2(j.neck) - Vector2(j.hip)).normalized()
		var front := Vector2(-up.y, up.x) * face
		var turn := sin(deg_to_rad(32.0 - float(d.pose.get("tw", 0.0)))) * (-1.0 if d.lead() == "n" else 1.0)
		var depth := (0.499 if d.fem else 0.54) + 0.104 * (d.chest_k - 1.0)
		depth += 0.117 * d.belly + 0.085 * absf(turn) + 0.031 * turn
		var level := 0.48 if k.begins_with("uppercut") or k.ends_with("_figado") else 0.43
		if key == "chest":
			level = 0.72
		elif k.ends_with("_plexo") or k.ends_with("_costela"):
			level = 0.58
		var spine := Vector2(j.hip).lerp(j.neck, level)
		var bow := Vector2(j.waist) - Vector2(j.hip).lerp(j.neck, 0.42)
		var relief := lerpf(-0.028, 0.038, smoothstep(0.45, 0.72, level))
		return spine + bow * (0.65 * sin(PI * level)) + front * (pad + (depth + relief) * u)
	# O referencial acompanha a inclinação da cabeça. Os ascendentes
	# encontram a mandíbula por baixo, os descendentes acima da sobrancelha.
	var up := (Vector2(j.head) - Vector2(j.neck)).normalized()
	var front := Vector2(-up.y, up.x) * face
	var width := clampf(float(d.face.get("fw", 0.22)) / maxf(0.1, float(d.face.get("fh", 0.29))) / 0.822, 0.865, 1.052)
	var profile := Vector2(0.962 * width, -0.211)
	var normal := front
	if k.begins_with("uppercut") or k == "jab_ascendente" or k.ends_with("_subida") or k.ends_with("_ascendente"):
		profile = Vector2(0.746 * width, -0.939 - 0.28 * float(d.face.get("chin_len", 0.0)))
		normal = (front * 0.88 - up * 0.47).normalized()
	elif k.begins_with("overhand") or k.ends_with("_corte") or k.ends_with("_descendente"):
		profile = Vector2(0.844 * width, 0.29)
		normal = (front + up * 0.18).normalized()
	elif k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("cotovelada"):
		profile = Vector2(0.878 * width, -0.59)
	return Vector2(j.head) + (front * profile.x + up * profile.y) * (Rig2D.R_HEAD * u) + normal * pad


## Mede o alcance com a pose já apoiada. Compensa a inércia do passo com
## uma transferência curta do quadril, sem alongar os ossos nem mover o alvo.
func _fit_strike(it: Dictionary) -> void:
	var gr: Array = it["gr"]
	var who: Dictionary = it["who"]
	var r: Rig2D = who["A"]
	var w := float(it["w"])
	var e := float(it["e"])
	var j := SubScenes.joints_of(r)
	var jd := SubScenes.joints_of(who["D"])
	var target: Vector2 = jd[gr[3]] + Vector2(float(gr[4]) * e, -float(gr[5]))
	var limb := String(gr[1])
	var part := limb.right(1)
	var arm := part in ["a", "e"]
	var base: Vector2 = j[limb.left(1) + "a_sh"] if arm else j["hip"]
	var length := r.upper_arm * r.reach_k if arm else r.thigh_length
	var tip := 0.0
	var calf := Vector2.INF
	var teep: bool = part == "l" and gr[3] == "belly" and String(it.get("k", "")).begins_with("chute_frontal")
	if it.has("evade"):
		_clear_miss(r, limb, j, jd, e, it.evade)
		return
	var arm_blend := 0.0
	if arm and st.pos == "solto" and String(it.get("k", "")) not in SPINS:
		var offset := float(_act.get("p", 0.0)) - _contact_time(String(it.get("k", "")))
		arm_blend = smoothstep(-0.22, -0.01, offset) * (1.0 - smoothstep(0.0, 0.17, offset))
		if part == "e":
			target = target.lerp(_arm_surface(it, jd, 0.16 * r.arm_k * float(j.U)), arm_blend)
	if part == "a":
		var k := String(it.get("k", ""))
		var phase := float(_act.get("p", 0.0))
		var amount := _contact_load(_act.get("b", {}), phase, _contact_time(k))
		tip = _glove_length(r, float(j.U), amount)
		var returning := _act.has("punch_start")
		target = _withdraw_hand(r, limb, base, float(j.U), k, phase) if returning else _fist_target(it, jd, target, base, phase)
		if not returning and arm_blend > 0.0:
			var pad := (0.235 if r.boxing else 0.183) * r.hand_size * float(j.U)
			# O segundo elo termina no centro da espuma. O desenho ainda
			# projeta o couro até a ponta, qualquer que seja o ângulo.
			target = target.lerp(_arm_surface(it, jd, pad), arm_blend)
			tip -= pad * arm_blend
		# Reserva a última fração do curso para a chegada da luva. Se
		# a guarda já está perto, o ajuste de alcance não a empurra
		# antes da batida. A distância cai a zero no instante do som.
		if not returning and st.pos == "solto" and k not in SPINS:
			var left := maxf(0.0, _contact_time(k) - phase)
			var rising := k.begins_with("uppercut") or k == "jab_ascendente"
			var follow := 0.8 if rising else 1.0
			var normal := (target - base).normalized()
			target -= normal * minf(0.76, 4.9 * left) * follow * float(j.U)
			# Nos últimos centímetros, preservar a direção de chegada
			# em vez de alinhar toda técnica à reta ombro → alvo.
			var arc := smoothstep(0.0, 0.15, left) * float(j.U)
			if rising:
				target.y += 0.56 * arc
			elif k.begins_with("overhand"):
				target.y -= 0.58 * arc
			elif k.begins_with("gancho") or k.begins_with("cruzado"):
				target.y -= 0.19 * arc
		length += r.forearm * r.reach_k
		length *= _punch_reach(String(it.get("k", "")))
	elif part == "k" and st.pos != "chao":
		target = _knee_guide(it, jd, target, base)
	elif part == "l":
		length += r.shin_length
		var landed := bool(_act.get("b", {}).get("hit", false))
		if teep:
			# O tornozelo fica abaixo do ponto de contato. O quadril
			# regula a distância para o joelho chegar quase estendido.
			var up := (Vector2(jd.neck) - Vector2(jd.hip)).normalized()
			var front := Vector2(up.y, -up.x) * e
			target = Vector2(jd.hip).lerp(jd.neck, 0.285) + front * (0.62 * float(jd.U))
			length *= 0.992
		if landed and gr[3] == "head" and String(it.get("k", "")) in ["chute_pergunta", "chute_pergunta_frente", "chute_alto", "chute_alto_passo", "chute_alto_troca", "chute_alto_frente", "chute_alto_chicote"]:
			# O contato é na canela, antes do tornozelo. O pivô leva
			# o quadril até onde o terço distal ainda alcança a cabeça.
			length -= 0.16 * r.shin_length
			# A canela encontra a face de lado. A rotação já leva o
			# tornozelo além do contato, sem mirar no centro do crânio.
			target.x -= e * 0.19 * float(jd.U)
		if String(it.get("k", "")).begins_with("chute_panturrilha") and landed:
			# A panturrilha acompanha a inclinação da perna de apoio. Mira
			# o terço médio e deixa o tornozelo passar além do contato.
			var lead: String = who["D"].lead() + "l"
			calf = Vector2(jd[lead + "_kn"]).lerp(jd[lead + "_an"], 0.48)
			target = calf + (calf - base).normalized() * 0.16 * r.shin_length * float(j.U)
		var kick := String(it.get("k", ""))
		if kick in KICKS:
			# Depois do contato no alto, trazer o calcanhar de volta
			# para o próprio quadril. A cabeça já está em recuo.
			var phase := float(_act.get("p", 0))
			var elapsed := phase - _contact_time(kick)
			if landed and gr[3] == "belly" and not teep:
				target = _body_kick_guide(kick, jd, base, e, elapsed)
			elif landed and gr[3] == "head" and kick.begins_with("chute_lateral"):
				target -= Vector2(e * 0.46, -0.11) * float(jd.U)
			if landed and gr[3] == "head" and elapsed >= 0.0:
				if not _act.has("kick_origin"):
					_act["kick_origin"] = target
				var chamber := base + Vector2(1.66 * e, 1.12) * float(j.U)
				target = Vector2(_act.kick_origin).lerp(chamber, smoothstep(0.016, 0.26, elapsed))
			elif not (landed and gr[3] == "belly" and not teep):
				var advance := _kick_approach(kick, elapsed, landed)
				var offset := Vector2(advance.x * e, advance.y) * float(j.U)
				target += offset
				if calf.is_finite():
					calf += offset
	length = length * float(j["U"]) + tip
	var delta := target - base
	var error := delta.length() - length
	if part in ["a", "l"] and not teep:
		error = maxf(0.0, error)
	var ground := String(st["pos"]) == "chao"
	var max_shift := 0.4 if ground else 0.79
	if part == "l" and gr[3] == "head":
		max_shift += 0.16 * r.shin_length * float(j.U)
	var shift := delta.normalized() * clampf(error, -0.53, max_shift) * w
	if part == "a" and arm_blend > 0.0 and String(it.k).begins_with("overhand"):
		# Se o ombro passa por baixo da luva, o antebraço dobra de volta
		# para o próprio rosto. Abre espaço para o arco com o quadril,
		# mantendo o cotovelo e a espuma do lado certo do contato.
		# Na volta, desfaz o ajuste progressivamente sem perseguir o rival.
		if not _act.has("punch_start"):
			_act["arc_space"] = clampf(length * 0.58 - delta.x * e, 0.0, 0.90 * float(j.U))
		shift.x -= e * float(_act.get("arc_space", 0.0)) * w * arm_blend
	# Na cotovelada com passo, a base chega junto com o ombro. Outras
	# trajetórias podem exigir elevação livre, como no corte descendente.
	var keep_step: bool = part == "a" or it.get("k") == "cotovelada_passo"
	if part == "e" and not ground and error < 0.0:
		# O úmero não encurta. De muito perto, abre espaço recuando o
		# quadril em vez de deixar o cotovelo girar para trás do tronco.
		var room := sqrt(maxf(0.0, length * length - delta.y * delta.y))
		shift = Vector2(r.dir * clampf(delta.x * r.dir - room, -0.94, 0.0) * w, 0.0)
	r.pose["x"] = float(r.pose.get("x", 0.0)) + shift.x * r.dir
	if ground or arm or part == "k":
		var limit := 0.34 if part == "e" and not ground else 0.16
		# Durante o salto, a altura do ápice acompanha a do alvo.
		if part == "k" and it.get("k") == "joelhada_voadora" and shift.y < 0.0:
			limit = 0.40 * w
		# O ajuste do ombro não tira o pé de apoio da lona. Se o quadril
		# já está baixo numa passada longa, o cotovelo abre para alcançar.
		if keep_step and not ground and r.grounded():
			# Conserva a pressão da passada também na cotovelada. Soltar
			# o pé para subir o ombro levantaria a bacia uma segunda vez.
			r.pose["step_lift"] = float(r.pose.get("y", 0.0))
			limit = minf(limit, maxf(0.0, 0.119 - float(r.pose["step_lift"])))
		r.pose["y"] = float(r.pose.get("y", 0.0)) - clampf(shift.y, -limit, limit)
	elif part == "l" and gr[3] in ["head", "chin"] and shift.y < 0.0:
		# No chute alto o giro na ponta do pé eleva o quadril alguns centímetros.
		var jumping: bool = it.get("k", "") == "chute_voador"
		var pivot := minf(-shift.y * (0.92 if jumping else 0.52), (0.58 if jumping else 0.18) * w)
		r.pose["y"] = float(r.pose.get("y", 0.0)) + pivot
	if part == "l" and it.get("k") in KICKS and it.k != "chute_frontal_salto":
		# Para alcançar a têmpora de um adversário mais alto, o apoio
		# gira sobre o antepé. Aliviar só parte da carga do calcanhar
		# evita que a solução da base arraste a bacia para baixo.
		var pivot := 0.0
		# Na linha das costelas o giro já ergue o calcanhar.
		# Aliviar o antepé aqui também ativava o tornozelo livre no
		# contato contra um rival mais alto e tirava os dedos da lona.
		if gr[3] == "head" and bool(_act.b.get("hit", false)) and not teep:
			var lift := smoothstep(0.025, 0.105, float(jd.U) / float(j.U) - 1.0)
			pivot = 0.093 * lift * w * w
		r.pose["step_lift"] = pivot
		r.pose["y"] = minf(float(r.pose.get("y", 0)), 0.11)
	if part == "k" and not ground and it.get("k") != "joelhada_voadora":
		r.pose["step_lift"] = 0.0
		r.pose["y"] = clampf(float(r.pose.get("y", 0)), 0.0, 0.105)
	SubScenes.apply_grab(who, gr, e, w, tip, target)
	if teep:
		_brace_teep(r, limb, jd, w)
	elif part == "l" and gr[3] == "belly" and it.get("k") in KICKS:
		if _straight_kick(it.k) or String(it.k).begins_with("chute_lateral"):
			_brace_teep(r, limb, jd, w)
		else:
			_cushion_kick(r, limb, jd, w)
	if part == "l" and not teep and not calf.is_finite() and w > 0.02 and gr[3] in ["head", "belly"] and it.get("k") in KICKS:
		_step_under(r, it, jd, target, tip)
	if part == "k" and not ground and w > 0.02 and gr[3] in ["belly", "chin"]:
		# O joelho só aproxima uma articulação. Ao erguer a coxa, muda
		# o pé que sustenta a bacia. Recalcula após transferir o peso,
		# mantendo o fêmur rígido e o adversário na posição dele.
		var air: bool = gr[3] == "chin" and it.get("k") == "joelhada_voadora"
		var knot := limb.left(1) + "l_kn"
		var leg := SubScenes.joints_of(r)
		var residual := target - Vector2(leg[knot])
		if air:
			var chin: Vector2 = jd.head + Vector2(-e * 0.33, 0.38) * float(jd.U)
			residual = chin - Vector2(leg[knot])
		var move := residual.limit_length(0.99 if air else 0.46) * w * w
		r.pose.x = float(r.pose.get("x", 0.0)) + move.x * r.dir
		if air:
			r.pose.y = float(r.pose.get("y", 0.0)) - move.y
		else:
			# A sola do pé oposto solta o calcanhar em vez de travar
			# a bacia muito baixa na entrada contra um rival alto.
			r.pose.y = clampf(float(r.pose.get("y", 0.0)) - move.y * 0.41, 0.0, 0.11)
	if calf.is_finite() and w > 0.02:
		# Corrige o arco real da canela com a rotação do quadril. Mantém
		# o tornozelo solto e respeita o pé de apoio durante o pivô.
		var leg := SubScenes.joints_of(r)
		var surface := Vector2(leg[limb + "_kn"]).lerp(leg[limb + "_an"], 0.84)
		var adjust := (calf - surface).limit_length(0.34) * w * w
		r.pose["x"] = float(r.pose.get("x", 0.0)) + adjust.x * r.dir
		r.pose["y"] = float(r.pose.get("y", 0.0)) - clampf(adjust.y, -0.085, 0.085)
		r.pose["y"] = minf(float(r.pose["y"]), 0.11)
	if not ground and part in ["a", "e"] and w > 0.02:
		# A escápula desliza quando o cotovelo muda de ângulo. Compensar
		# o pequeno resíduo depois de resolver a cadeia evita socos no ar.
		var after := SubScenes.joints_of(r)
		var end: Vector2 = after[limb.left(1) + "a_el"]
		if part == "a":
			var wrist: Vector2 = after[limb + "_wr"]
			end = wrist + (wrist - end).normalized() * tip
		var residual := (target - end).limit_length(0.43 if part == "e" else 0.31) * w * w
		r.pose["x"] = float(r.pose.get("x", 0.0)) + residual.x * r.dir
		var slack := 0.17 if part == "e" else 0.095
		var dy := clampf(-residual.y, -slack, slack)
		if keep_step and r.grounded():
			dy = minf(dy, 0.119 - float(r.pose.get("y", 0.0)))
		r.pose["y"] = float(r.pose.get("y", 0.0)) + dy
		# A projeção da escápula e a altura segura dos pés limitam a
		# translação anterior. O erro restante se resolve no braço, sem
		# levantar o atleta ou alterar o comprimento dos ossos.
		if arm_blend > 0.72 and not _act.has("punch_start"):
			var weight := smoothstep(0.72, 1.0, arm_blend) * w
			SubScenes.apply_grab(who, gr, e, weight, tip, target)
			var final := SubScenes.joints_of(r)
			var touch: Vector2 = final[limb.left(1) + "a_el"]
			if part == "a":
				var wr: Vector2 = final[limb + "_wr"]
				touch = wr + (wr - touch).normalized() * tip
			var correction := (target - touch).limit_length(0.28) * weight
			r.pose.x += correction.x * r.dir
			# A distância vertical muda com a rotação do ombro, sobretudo
			# no encontro do cotovelo ascendente com o queixo mais alto.
			var lift := clampf(-correction.y, -0.12, 0.15)
			if r.grounded():
				lift = minf(lift, maxf(0.0, 0.119 - float(r.pose.y)))
			r.pose.y += lift
			if part == "e" and gr[3] == "head" and not keep_step:
				_rise_to_elbow(r, who, gr, e, weight, target, limb.left(1))


## Quem chuta um rival bem mais alto entra com o quadril por baixo: de perto a perna sobe mais em pé e a
## canela chega à cabeça ou às costelas. Sem isso o chute de quem é 19 cm mais baixo parava no peito.
func _step_under(r: Rig2D, it: Dictionary, jd: Dictionary, target: Vector2, tip: float) -> void:
	var kick := String(it.k)
	if not bool(_act.get("b", {}).get("hit", false)) or _straight_kick(kick) or kick.begins_with("chute_lateral"):
		return
	var gr: Array = it["gr"]
	var w := float(it["w"])
	var limb := String(gr[1])
	var j := SubScenes.joints_of(r)
	var tall := smoothstep(0.025, 0.105, float(jd.U) / float(j.U) - 1.0)
	var left := 1.0 - smoothstep(0.0, 0.2, float(_act.get("p", 0.0)) - _contact_time(kick))
	if tall * left <= 0.001:
		return
	var goal: Vector2 = jd.head if gr[3] == "head" else Vector2(jd.neck).lerp(jd.hip, 0.45)
	var shin := Vector2(j[limb + "_kn"]).lerp(j[limb + "_an"], 0.84)
	var short := maxf(0.0, shin.distance_to(goal) - 0.62 * float(jd.U))
	r.pose["x"] = float(r.pose.get("x", 0.0)) + minf(0.40, short) * tall * left * w * w
	SubScenes.apply_grab(it["who"], gr, float(it["e"]), w, tip, target)
	if gr[3] == "belly":
		_cushion_kick(r, limb, jd, w)


## Cotovelada no rosto de quem está mais ereto. A altura da bacia depende
## de `y` em degrau: pouco acima de zero os pés se replantam e o quadril
## desce quase uma coxa. Busca a menor elevação em que o úmero, mirado do
## ombro final, ainda alcança o contato, sem passar do limite do salto.
func _rise_to_elbow(r: Rig2D, who: Dictionary, gr: Array, e: float, weight: float, target: Vector2, arm: String) -> void:
	if weight <= 0.02:
		return
	var key := arm + "a_s"
	var length := r.upper_arm * r.reach_k * float(SubScenes.joints_of(r).U)
	var y0 := float(r.pose.get("y", 0.0))
	var aim0 := float(r.pose.get(key, 0.0))
	var gap := func(y: float) -> float:
		r.pose["y"] = y
		return target.distance_to(SubScenes.joints_of(r)[arm + "a_sh"]) - length
	var lo := y0
	var hi := maxf(y0, 0.34)
	var at0: float = gap.call(lo)
	if at0 <= 0.0 or hi <= lo:
		r.pose["y"] = y0
		return
	var best := hi
	if float(gap.call(hi)) > 0.0:
		# Mesmo no salto não alcança: fica onde o ombro chega mais perto.
		if float(gap.call(hi)) >= at0:
			r.pose["y"] = y0
			return
	else:
		for i in 8:
			var mid := 0.5 * (lo + hi)
			if float(gap.call(mid)) > 0.0:
				lo = mid
			else:
				hi = mid
		best = hi
	r.pose["y"] = lerpf(y0, best, weight)
	r.pose[key] = aim0
	SubScenes.apply_grab(who, gr, e, weight, 0.0, target)


## A patela encosta na superfície anterior do abdômen. O eixo acompanha
## o tronco mesmo quando a cabeça é puxada para o clinch.
func _knee_guide(it: Dictionary, jd: Dictionary, target: Vector2, hip: Vector2) -> Vector2:
	var k := String(it.k)
	var dir := float(it.e)
	var dt := float(_act.get("p", 0)) - _contact_time(k)
	var up := Vector2(jd.hip).direction_to(jd.neck)
	var out := Vector2(up.y, -up.x) * dir
	var lateral := k in ["joelhada_lateral", "joelhada_curva"]
	var body: bool = it.gr[3] == "belly"
	if body:
		var height := 0.48 if k in ["joelhada_puxada", "joelhada_entrada"] else (0.32 if lateral else (0.46 if k == "joelhada_curta" else 0.38))
		target = Vector2(jd.hip).lerp(jd.neck, height) + out * (0.54 * float(jd.U))
	elif k.begins_with("joelhada_coxa") and bool(_act.b.get("hit", false)):
		var lead := (it.who.D as Rig2D).lead() + "l_kn"
		target = Vector2(jd[lead]).lerp(jd.hip, 0.36) - Vector2(dir * 0.34, 0.0) * float(jd.U)
	if k == "joelhada_voadora":
		return target
	if dt < 0.0:
		# Na diagonal o joelho sobe por baixo. Na curva entra de lado.
		var approach := Vector2(-3.1 * dir, 5.0)
		if lateral:
			approach = Vector2(-5.2 * dir, 1.65)
		elif k == "joelhada_diagonal":
			approach = Vector2(-3.7 * dir, 6.4)
		return target + approach * minf(-dt, 0.19) * float(jd.U)
	if not _act.has("knee_origin"):
		_act["knee_origin"] = target
	var back := smoothstep(0.012, 0.24 if bool(_act.b.get("hit", false)) else 0.16, dt)
	var release := hip + Vector2(dir * 1.28, 1.15) * float(jd.U)
	return Vector2(_act.knee_origin).lerp(release, back)


## A ponta da canela passa pela linha da costela. A distância entre
## tornozelo e tronco depende de ser calcanhar, peito do pé ou canela.
func _body_kick_guide(k: String, jd: Dictionary, hip: Vector2, dir: float, dt: float) -> Vector2:
	var up := Vector2(jd.hip).direction_to(jd.neck)
	var out := Vector2(up.y, -up.x) * dir
	var side := k.begins_with("chute_lateral")
	var diagonal := k in ["chute_diagonal", "chute_costela"]
	var gap := 0.61 if side or _straight_kick(k) else (0.64 if k == "chute_chicote" else 0.29)
	var height := 0.52 if diagonal else (0.34 if side or _straight_kick(k) else 0.44)
	var anchor := Vector2(jd.hip).lerp(jd.neck, height) + out * gap * float(jd.U)
	if dt < 0.0:
		var approach := _kick_approach(k, dt, true)
		if diagonal:
			approach.y *= 1.23
		return anchor + Vector2(approach.x * dir, approach.y) * float(jd.U)
	if not _act.has("kick_origin"):
		_act["kick_origin"] = anchor
	var fold := hip + Vector2(dir * (1.38 if side else 1.71), 1.15) * float(jd.U)
	return Vector2(_act.kick_origin).lerp(fold, smoothstep(0.015, 0.21 if side else 0.26, dt))


## Ao estender a canela, a planta não deve continuar apontada como
## numa perna presa no chão. Corrige a profundidade residual na bacia.
static func _cushion_kick(r: Rig2D, limb: String, jd: Dictionary, w: float) -> void:
	r.hold[limb] = 0.0
	var j := SubScenes.joints_of(r)
	var up := Vector2(jd.hip).direction_to(jd.neck)
	var normal := Vector2(up.y, -up.x) * r.dir
	var ankle: Vector2 = j[limb + "_an"]
	var shin := Vector2(j[limb + "_kn"]).lerp(ankle, 0.84)
	var edge := normal.dot(shin - Vector2(jd.hip))
	var compression := (0.50 * float(jd.U) - edge) / maxf(0.6, absf(normal.x))
	r.pose.x = float(r.pose.get("x", 0.0)) - clampf(compression, 0.0, 0.38 * float(j.U)) * w


## Mesmo referencial da malha descalça no ar em Rig2D._leg. A guia
## do esqueleto termina antes dos dedos e gira em torno do maléolo.
static func _teep_sole(r: Rig2D, limb: String, j: Dictionary) -> Transform2D:
	var ankle: Vector2 = j[limb + "_an"]
	var foot := (Vector2(j[limb + "_toe"]) - ankle).normalized()
	var shin := (Vector2(j[limb + "_kn"]) - ankle).normalized()
	var size := float(j.U) * r.foot_size * (0.95 + 0.1 * r.leg_k)
	var arch := Vector2(foot.y, -foot.x) * r.dir
	return Transform2D(foot * size, arch * size, ankle + (shin - arch) * (0.208 * size))


## A barriga acompanha a inclinação do tronco. Durante a extensão e
## a volta, limita a entrada da planta inteira, inclusive os dedos.
static func _brace_teep(r: Rig2D, limb: String, jd: Dictionary, weight: float) -> void:
	r.hold[limb] = 0.0
	r.pose[limb + "_teep"] = weight
	var up := (Vector2(jd.neck) - Vector2(jd.hip)).normalized()
	r.pose[limb + "_axis"] = up.angle()
	var j := SubScenes.joints_of(r)
	var sole := _teep_sole(r, limb, j)
	var normal := Vector2(up.y, -up.x) * r.dir
	var reach := normal.dot(sole.x)
	var gap := normal.dot(sole.origin - Vector2(jd.hip)) + minf(0.81 * reach, -0.16 * reach)
	var retreat := (0.41 * float(jd.U) - gap) / maxf(0.6, absf(normal.x))
	r.pose.x = float(r.pose.get("x", 0.0)) - clampf(retreat, -0.18 * weight * weight, 0.45 * float(j.U)) * weight


static func _glove_length(r: Rig2D, unit: float, pressure: float) -> float:
	return (0.544 - 0.035 * pressure) * unit * r.hand_size


## A superfície do adversário se move. A frente do rosto é uma elipse
## orientada pela guarda. Uma saída oblíqua leva a luva ao longo da pele.
func _fist_target(it: Dictionary, jd: Dictionary, nominal: Vector2, shoulder: Vector2, p: float) -> Vector2:
	var beat: Dictionary = _act.get("b", {})
	var k := String(it.get("k", ""))
	var t := _contact_time(k)
	var dir := float(it.e)
	var u := float(jd.U)
	var anchor := nominal
	var ground: bool = st.pos == "chao"
	var head := String(beat.get("z", "head")) == "head"
	var block := not bool(beat.get("hit", true))
	var target := String(it.gr[3])
	var hook := k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("overhand")
	var pull := smoothstep(t + 0.025, t + (0.31 if hook else 0.26), p)
	if ground:
		var center: Vector2 = jd[target]
		var normal := (shoulder - center).normalized()
		var distance := 0.20 if block else (0.44 if head else 0.31)
		# A mão desfaz a trajetória em direção ao próprio ombro,
		# em vez de continuar presa ao rosto no início do retorno.
		var close := 1.0 - smoothstep(0.22, t, p)
		var release := smoothstep(t + 0.025, t + 0.29, p)
		anchor = center + normal * (distance + 0.64 * close + 0.90 * release) * u
	elif block:
		# Evita atravessar os ossos da guarda e as duas luvas ao voltar.
		anchor = nominal + Vector2(dir * 0.081, 0.0)
		if head:
			var screen := (float(jd.head.x) - anchor.x) * dir
			anchor.x -= maxf(0.0, 0.49 * u - screen) * dir
	elif head and k != "jab_ombro":
		var rising := k.begins_with("uppercut") or k == "jab_ascendente"
		var y := 0.31 if rising else (-0.115 if k.begins_with("overhand") else (0.13 if hook else 0.035))
		var normal := Vector2(-dir * 0.46 * sqrt(1.0 - y * y / 0.25), y)
		var glance: bool = beat.get("impact_kind", "") == "glance"
		var slide := smoothstep(t, t + 0.14, p) * (0.23 if glance else 0.055)
		var carry := sin(pull * PI)
		var arc := -0.21 if rising else (0.23 if hook else 0.08)
		var rebound := clampf(float(beat.get("recoil", 0.12)), 0.0, 0.5)
		anchor = Vector2(jd.head) + (normal + Vector2(-dir * ((1.14 if hook else 0.82) * pull + rebound * carry),
			(-slide if rising else slide) + arc * carry)) * u
		if it.has("release_origin"):
			# A luva perde o contato. Uma cabeça que recua muito ou
			# abaixa não puxa o punho de volta para fora da base.
			var shift := Vector2(jd.head) - Vector2(it.release_origin)
			var follow := smoothstep(t + 0.025, t + 0.17, p)
			anchor.x -= dir * clampf(dir * shift.x, 0.0, 0.64 * u) * follow
			anchor.y -= clampf(shift.y, -0.45 * u, 0.45 * u) * follow
	elif k == "jab_ombro":
		anchor = Vector2(jd[target]) - Vector2(dir * (0.26 + 0.76 * pull), 0.015) * u
	else:
		anchor = nominal + Vector2(-dir * 0.052 * u, 0.0)
	return anchor


## Solução analítica da mola com alvo fixo durante o quadro. Retorna desvio e
## velocidade. As articulações usam amortecimento abaixo ou no ponto crítico.
static func _damped(offset: float, velocity: float, omega: float, damping: float, dt: float) -> Vector2:
	var decay := omega * damping
	var freq := omega * sqrt(maxf(0.0, 1.0 - damping * damping))
	var envelope := exp(-decay * dt)
	var c := cos(freq * dt)
	var s := sin(freq * dt) / freq if freq > 0.00001 else dt
	return Vector2(offset * c + (velocity + decay * offset) * s,
		velocity * c - (decay * velocity + omega * omega * offset) * s) * envelope


## Um quadro das molas: cada junta persegue o alvo com massa, em vez de escorregar até ele. Cansado,
## o corpo responde mais mole.
func _spring(i: int, target: Dictionary, dt: float, fast: bool, limp: float = 0.0) -> void:
	var r: Rig2D = rigs[i]
	var v: Dictionary = _pv[i]
	var tired := clampf(1.0 - float(stamina[i]), 0.0, 1.0)
	var soft := 1.0 - 0.25 * tired
	var a := 1.0 - exp(-(34.0 if fast else 9.0) * dt)
	for k: String in Rig2D.KEYS:
		var cur := float(r.pose.get(k, 0.0))
		var want := float(target.get(k, cur))
		if k == "hair_lag":
			want = clampf((float(v.get("head", 0.0)) * 0.003 + float(v.get("torso", 0)) * 0.002 + float(_push_v[i]) * 0.15), -1.3, 1.3)
		if not SPRING.has(k):
			r.pose[k] = lerpf(cur, want, a)
			continue
		var sp: Array = SPRING[k]
		var w := float(sp[1] if fast else sp[0]) * soft / r.inertia
		if spatial_view and k == "x" and not boxing:
			# Em volume o quadril não dá bote: a passada e o soco gravado completam o alcance.
			w = minf(w, 13.0)
		var z := float(sp[2]) - 0.08 * tired
		if limp > 0.0 and (k == "head" or k.begins_with("na_") or k.begins_with("fa_")):
			# Apagado: cabeça e braços sem tônus, moles e atrasados.
			w *= 1.0 - 0.4 * limp
			z = minf(z, 0.55)
		var delta := Rig2D.pose_delta(k, cur, want)
		var speed := float(v.get(k, 0.0))
		var rate := float(JOINT_SPEED.get(k, 0.0))
		if rate > 0.0:
			# Ao mudar de pegada, a inércia da pose velha não deve levar a
			# dobradiça além do alvo nem dar um chicote na volta à guarda.
			if speed * delta < 0.0:
				speed *= exp(-37.0 * dt)
			z = maxf(z, 0.86 - 0.16 * limp)
			rate *= (1.0 if fast else 0.64) * soft
		var motion := _damped(-delta, speed, w, z, dt)
		var travel := delta + motion.x
		if rate > 0.0:
			travel = clampf(travel, -rate * dt, rate * dt)
			motion.y = clampf(motion.y, -rate, rate)
			if (delta - travel) * delta < 0.0:
				travel = delta
				motion.y = 0.0
		v[k] = motion.y
		r.pose[k] = cur + travel
	if float(r.pose.get("y", 0.0)) < 0.0:
		r.pose["y"] = 0.0
		v["y"] = maxf(0.0, float(v.get("y", 0.0)))


## Solavanco: soma velocidade nas juntas (o golpe que entra, o bloqueio que treme).
func _jolt(i: int, amounts: Dictionary) -> void:
	if spatial_view and not AppSettings.reduce_motion and String(st.get("pos", "")) == "solto" and String(_act.get("type", "")) == "golpe":
		# Em volume, de pé e solto, quem mostra a pancada é o corpo de `reel_3d.gd`.
		return
	var v: Dictionary = _pv[i]
	for k: String in amounts:
		v[k] = float(v.get(k, 0.0)) + float(amounts[k])


## Quais pernas estão fora da lona neste lance: a de quem chuta, a de quem levanta para checar.
func _free_legs(dirs: Array, poses: Array) -> void:
	for r: Rig2D in rigs:
		r.free["nl"] = false
		r.free["fl"] = false
	if _act.is_empty() or String(st["pos"]) == "chao":
		return
	var type := String(_act["type"])
	var p := float(_act["p"])
	var a := clampi(int(_act["side"]), 0, 1)
	var b: Dictionary = _act["b"]
	if type == "golpe":
		var k := String(b.get("k", ""))
		if k in LEG_FREE and p > 0.05 and p < 0.88:
			var over := _resolve(rigs[a], float(dirs[a]), STRIKE.get(k, {}))
			for sd: String in ["nl", "fl"]:
				if over.has(sd + "_h") and absf(float(over[sd + "_h"])) > 35.0:
					(rigs[a] as Rig2D).free[sd] = true
			if k.begins_with("chute_") and k not in SPINS and k != "chute_frontal_salto" and st.pos == "solto":
				_step_into_kick(rigs[a], p, _contact_time(k), CONTACT[k][0] == "Ll")
			if k.begins_with("joelhada"):
				_knee_motion(rigs[a], poses[a], k, p)
		if not bool(b.get("hit", false)) and String(b.get("z", "")) in ["leg", "legs"] and p > 0.14 and p < 0.7:
			var rd: Rig2D = rigs[1 - a]
			rd.free[("n" if (float(dirs[1 - a]) > 0.0) != rd.southpaw else "f") + "l"] = true
	elif type == "segura_chute" and p < 0.72:
		var rk: Rig2D = rigs[1 - a]
		rk.free[("f" if (float(dirs[1 - a]) > 0.0) != rk.southpaw else "n") + "l"] = true
	elif type == "estudo" and st.pos == "solto":
		# A finta de joelho usa o mesmo apoio de um chute sem soltar a
		# perna que sustenta o corpo e sem registrar contato.
		for i in 2:
			var feint: Rig2D = rigs[i]
			if float(poses[i].get("knee_feint", 0.0)) > 0.46:
				feint.free[feint.lead() + "l"] = true


## O vergão fica onde a luva ou a canela encostou, na mesma régua da pele.
func _mark_skin(r: Rig2D, surface: String, local: Vector2, load: float) -> void:
	var amount := clampf(0.10 + load * 0.34, 0.0, 0.62) * (0.75 + 0.45 * r.residual)
	var side := clampf(0.87 * local.x, -0.40, 0.42)
	match surface:
		"body":
			r.wear.mark(Rig2D.BodyWear.TRUNK, clampf(1.315 + local.y, 0.72, 1.24 if r.fem else 1.98), side, amount)
		"leg":
			r.wear.mark(Rig2D.BodyWear.THIGH, clampf(1.161 - local.y, 0.92, 1.70), side, amount)
		"calf":
			r.wear.mark(Rig2D.BodyWear.CALF, clampf(2.637 - local.y, 2.10, 3.06), side, amount)


## Entrega o choque ao corpo conforme o lugar atingido. Agarrado, o rival
## segura o tronco e sobra pouco curso. Um desvio perde força no caminho.
func _yield_hit(d: int, b: Dictionary, z: String, type: String, load: float, salt: int) -> void:
	var rd: Rig2D = rigs[d]
	var body: HitReaction = _yield[d]
	var power := load / lerpf(1.0, rd.inertia, 0.5) * (1.0 + 0.24 * float(_strain[d]))
	match b.get("impact_kind", ""):
		"glance":
			power *= 0.49
		"damped":
			power *= 0.81
	if type == "gnp" or String(st.pos) == "chao":
		if z == "head":
			body.ground_hit(power, 1.0 if b.get("gk") == "martelo" else -1.0, salt)
		return
	if String(st.pos) == "clinch":
		power *= 0.42
	var axis: Vector2 = _act.get("head_axis", Vector2(0.8, 0.0))
	match z:
		"head":
			body.head_hit(power, axis, rd.lead(), salt)
		"body":
			body.body_hit(power, -1.0 if String(b.get("k", "")).ends_with("_tras") else 1.0, rd.lead(), salt)
		_:
			body.leg_hit(power, rd.lead(), salt)
	if not spatial_view and not boxing and type == "golpe" and st.pos == "solto":
		var arrival: Vector3 = _act.get("arrival",Vector3(0.0,0.0,rd.support_factor()))
		var balance := arrival.z - 0.47*float(b.get("imbalance",0.16))
		body.regain(z,rd.lead(),power,balance,rd.winded,axis)


## Técnicos: fora da grade durante o round; no intervalo entram, param na frente do lutador
## sentado e falam com as mãos. Só existem na vista 2D.
func _animate_coaches(delta: float) -> void:
	var on := _corner_on()
	for i in coaches.size():
		var c: Rig2D = coaches[i]
		var sgn := -1.0 if i == 0 else 1.0
		var tx := sgn * (bounds + 2.6)
		if on and _bt > 1.2:
			tx = sgn * (bounds - 7.20)
		# Na vista 3D o técnico só aparece no intervalo. Parado atrás da grade, não precisa se mexer.
		if spatial_view and not on and c.px == tx:
			continue
		var was := c.px
		c.px += clampf(tx - c.px, -7.5 * delta, 7.5 * delta)
		var moving := absf(c.px - was) > 0.0005
		var want := signf(c.px - was) if moving else sgn
		if want != 0.0 and not is_equal_approx(want, c.dir):
			c.dir = want
			c.pose = Rig2D.swap_sides(c.pose)
			c.reset_feet()
		var p := _relaxed(c)
		if moving:
			p.merge({"torso": 8.0, "na_s": 12.0 + 14.0 * sin(c.px * 2.1), "fa_s": -6.0 - 14.0 * sin(c.px * 2.1)}, true)
		else:
			# Abaixado na frente dele, uma mão no joelho e a outra marcando as instruções.
			p.merge({"crouch": 0.45, "torso": 23.0, "head": -6.0, "na_s": 54.0 + 13.0 * sin(_rt * 5.2 + float(i) * 2.0), "na_e": 58.0 + 18.0 * sin(_rt * 7.3 + float(i)),
				"fa_s": 34.0, "fa_e": 40.0, "nl_h": 18.0, "nl_k": 10.0, "fl_h": -16.0, "fl_k": 12.0}, true)
		c.blink = _blink_at(c)
		c.talk = 0.0 if moving or not on else 0.74 * absf(sin(_rt * 11.0 + c.staff_phase))
		c.gesture = 0.1 if moving else 0.56 + 0.42 * sin(_rt * 5.5 + c.staff_phase)
		if not moving:
			p["head"] += 5.2 * sin(_rt * 3.12 + c.staff_phase)
			p["torso"] += 2.4 * cos(_rt * 2.6 + c.staff_phase)
		c.pose = Rig2D.blend(c.pose, p, 1.0 - exp(-9.0 * delta))
		c.step_feet(delta)


## Quanto do intervalo é da ring girl (0 quando o médico entra: aí a câmera é do atendimento).
func _girl_span() -> float:
	return GIRL_T if girl != null and _medical_side < 0 and not AppSettings.reduce_motion else 0.0


## Onde ela está `t` segundos depois de entrar: vem desacelerando até o meio, para, e sai
## acelerando para o outro lado (e continua andando para fora depois que a câmera corta).
func _girl_x(t: float) -> float:
	var s := _girl_side()
	const RUN := 11.5
	const V := 4.6
	const BRAKE := 0.6
	const T_STOP := CARD_HOLD
	var t_in := RUN / V + BRAKE * 0.5
	if t < t_in:
		var d := V * minf(t, t_in - BRAKE)
		var tau := t - (t_in - BRAKE)
		if tau > 0.0:
			d += V * (tau - tau * tau / (2.0 * BRAKE))
		return s * (RUN - d)
	t -= t_in + T_STOP
	if t <= 0.0:
		return 0.0
	if t < BRAKE:
		return -s * V * t * t / (2.0 * BRAKE)
	return -s * V * (t - BRAKE * 0.5)


## O técnico fala com o lutador dele no intervalo (legenda com o nome do técnico): a frase sai do
## que aconteceu no round (golpes, quedas, corte, fôlego).
func _coach_say(i: int) -> void:
	var me: Dictionary = _stat[i]
	var op: Dictionary = _stat[1 - i]
	var r: Rig2D = rigs[i]
	var lines: Array = []
	if r.cut > 0.6:
		lines.append("Fecha a guarda alta, protege esse corte!")
	if float(stamina[i]) < 0.45:
		lines.append("Respira fundo. Controla o ritmo e deixa ele vir.")
	if int(op["q"]) >= 1:
		lines.append("Não deixa ele te levar pro chão! Quadril pra trás e mão na cabeça dele.")
	if int(me["q"]) >= 1:
		lines.append("Ele não segura a queda. Leva pro chão de novo!")
	if int(me["g"]) >= int(op["g"]) + 3:
		lines.append("Tá funcionando! Mesma coisa: jab e sai pro lado.")
	if int(op["g"]) >= int(me["g"]) + 3:
		lines.append("Tá tomando muito na cabeça. Mexe essa cabeça e encurta a distância!")
	if lines.is_empty():
		lines = ["Round parelho. Esse aqui tem que ser seu!", "Mais volume! Os juízes precisam ver você trabalhando.",
			"Fecha a guarda e responde sempre com dois golpes.", "Ele cansa primeiro. Pressiona e não deixa ele respirar."]
	var line := String(lines[absi(hash([i, _girl_n, r.px])) % lines.size()])
	var who := String(_coach_names[i])
	_say(("%s: “%s”" % [who, line]) if who != "" else "“%s”" % line, 3.4)


## Lado por onde ela entra: alterna a cada intervalo.
func _girl_side() -> float:
	return -1.0 if _girl_n % 2 == 0 else 1.0


func reading_verdict() -> bool:
	return _ended and _ann_on and _ann >= 0.0 and _ann < 3.45 and replay.is_empty() and announcer != null


func inspecting() -> int:
	var p := _intro_p()
	if p < 0.0 or p >= 0.44 or _loc_on() or _walk_on() or not replay.is_empty():
		return -1
	var moment := fposmod(p, 0.22) / 0.22
	return _intro_who(p) if moment >= 0.21 and moment <= 0.52 else -1


func round_total() -> int:
	return clampi(maxi(_girl_n, int(bout_info.get("rounds", bug.get("rounds", 3)))), 1, 15)


## Locutor: na abertura abre o braço para o público com o microfone na boca, dá o giro (vira de
## costas e volta) e solta o bordão inclinado para trás com o braço apontando para o alto; na
## apresentação fica atrás, de frente para quem está sendo anunciado e apontando para ele.
func _animate_announcer(delta: float) -> void:
	if announcer == null:
		return
	var a := announcer
	a.blink = _blink_at(a)
	a.gesture = 0.35 + 0.32 * sin(_rt * 4.2)
	a.talk = 0.25 + 0.68 * absf(sin(_rt * 10.5))
	var p := _intro_p()
	var want := _relaxed(a)
	var d := a.dir
	if reading_verdict():
		a.talk = ring_voice.jaw(_rt)
		# A mão livre ergue a papeleta, o olhar sai da leitura e encontra
		# o centro do palco na hora em que o árbitro anuncia a decisão.
		var call := smoothstep(1.96, 2.61, _ann)
		var breath := 0.0 if AppSettings.reduce_motion else sin(_ann * 4.2)
		# O lado do dirigente fica reservado à entrega do cinturão.
		d = signf(float(_ann_from[_winner]) - float(_ann_from[1 - _winner])) if _winner >= 0 else -1.0
		if is_zero_approx(d) or absf(_ann_c - d * 5.6) > bounds:
			d = -1.0 if _ann_c <= 0.0 else 1.0
		a.px = _ann_c - d * ((5.5 if lined else 4.45) + 1.35 * smoothstep(2.76,3.45,_ann))
		want.merge({"fa_s": 76.0, "fa_e": 125.0, "na_s": 51.0 + 34.0 * call, "na_e": 75.0 - 52.0 * call,
			"torso": 5.0 - 7.0 * call + breath, "head": 21.0 - 28.0 * call, "tw": 12.0 * call}, true)
	elif _loc_on():
		a.px = 0.0
		var t := _loc_t
		# Lê a ficha, procura a primeira arquibancada, flexiona os joelhos
		# e abre a mão da papeleta num arco. Sem inversão do corpo em um quadro.
		d = 1.0
		var read := 1.0 - smoothstep(0.38, 1.12, t)
		var wind := smoothstep(1.08, 1.58, t) * (1.0 - smoothstep(1.58, 2.01, t))
		var roar := smoothstep(1.58, 2.25, t) * (1.0 - smoothstep(3.05, 3.76, t))
		var end := smoothstep(2.58, 3.64, t)
		var beat := ring_voice.jaw(_rt)
		a.talk = beat
		a.gesture = 0.18 + 0.62 * roar + 0.18 * beat
		a.px = 0.19 * wind - 0.14 * roar
		want.merge({"fa_s": 76.0, "fa_e": 125.0,
			"na_s": 52.0 + 15.0 * read - 24.0 * wind + 57.0 * roar - 19.0 * end,
			"na_e": 49.0 + 28.0 * read + 24.0 * wind - 39.0 * roar,
			"torso": 3.0 + 8.0 * wind - 10.0 * roar, "head": 16.0 * read - 8.0 * roar - 3.0 * beat,
			"tw": -8.0 * read - 19.0 * wind + 19.0 * roar, "crouch": 0.045 + 0.22 * wind,
			"nl_h": 10.0 + 8.0 * wind, "fl_h": -12.0 - 5.0 * roar}, true)
	elif p >= 0.0 and p < 0.55:
		a.px = -3.0
		var who := _intro_who(p)
		var ep := (p - float(_slot(who)) * 0.22) / 0.22
		d = -1.0 if who == 0 else 1.0
		a.talk = ring_voice.jaw(_rt)
		var point := smoothstep(0.25, 0.4, ep) * (1.0 - smoothstep(0.95, 1.0, ep))
		want.merge({"fa_s": 76.0, "fa_e": 125.0, "na_s": 35.0 + 58.0 * point, "na_e": 70.0 - 64.0 * point, "torso": 6.0 - 6.0 * point}, true)
	else:
		return
	if not is_equal_approx(d, a.dir):
		a.dir = d
		a.pose = Rig2D.swap_sides(a.pose)
		a.reset_feet()
	a.pose = Rig2D.blend(a.pose, want, 1.0 - exp(-11.0 * delta))
	SubScenes.apply_grab({"A":a}, ["A", "fa", "A", "head", 0.78, -0.66, -1.0], a.dir, 1.0)


# Sete passos até a marca. Cada apoio dura 0,444 s e os dois pés
# dividem o peso por 0,044 s antes de soltar o que ficou atrás.
# O último passo encurta para virar a placa com a base firme.
const CARD_STEP := 0.40
const CARD_MARK := 2.8
const CARD_HOLD := 2.2


func _girl_contact(k: int) -> float:
	if k == 0 or k == -1:
		return girl.dir * (0.24 if k == 0 else -0.24)
	var mid := CARD_MARK + (float(k)+0.5)*CARD_STEP
	return _girl_x(mid + (CARD_HOLD if k > 0 else 0.0))


func _girl_beat(t: float) -> float:
	var walk := t - clampf(t - CARD_MARK, 0.0, CARD_HOLD)
	return (walk - CARD_MARK) / CARD_STEP


func _girl_steps(t: float) -> void:
	var beat := _girl_beat(t)
	for parity in 2:
		var leg := "nl" if parity == 0 else "fl"
		var k := floori((beat-parity)*0.5)*2 + parity
		var swing := smoothstep(1.11,2.0,beat-float(k))
		var arc := sin(PI*swing)
		var step_from := _girl_contact(k)
		var step_to := _girl_contact(k+2)
		var length_k := clampf(absf(step_to-step_from)*0.24,0.0,1.0)
		girl.feet[leg] = lerpf(step_from,step_to,swing)
		girl.feet_depth[leg] = (0.215 if parity == 0 else -0.215)
		girl.feet_up[leg] = arc * 0.16 * length_k
		girl.foot_pitch[leg] = arc * (0.26-0.45*swing)*length_k


func _animate_girl(delta: float) -> void:
	if girl == null:
		return
	var gt := _bt - 0.8
	var on := _corner_on() and _girl_span() > 0.0 and gt >= 0.0 and replay.is_empty()
	if on and absf(_girl_x(gt)) > bounds + 8.0:
		on = false
	if not on:
		_girl_live = false
		girl.px = -(bounds + 9.0)
		return
	var x := _girl_x(gt)
	var face := -_girl_side()
	if not _girl_live:
		# Entra já andando, de frente para o outro lado, o peito aberto para a câmera.
		_girl_live = true
		girl.px = x
		girl.dir = face
		girl.southpaw = face > 0.0
		girl.pose = girl.pose.duplicate()
		girl.reset_feet()
	# O passo é parametrizado pela distância e o freio é o da trajetória,
	# sem derivada do quadro anterior (a primeira tomada já começa em marcha).
	girl.px = x
	var speed := 1.0 - smoothstep(2.20,2.80,gt) + smoothstep(5.00,5.60,gt)
	# Cada pé alterna o ombro de apoio da placa. Os ombros seguem o
	# contato com um atraso curto, mesmo ao desacelerar ou sair da marca.
	var ph := PI * (_girl_beat(gt) - 0.12)
	var cycle := sin(ph)*speed
	var stop := 1.0-speed
	# Olhar, ombros e bacia chegam à marca em momentos distintos.
	var reveal := smoothstep(2.06,2.87,gt)*(1.0-smoothstep(4.92,5.73,gt))
	var glance := smoothstep(1.80,2.66,gt)*(1.0-smoothstep(4.72,5.40,gt))
	var lift := smoothstep(2.58,2.95,gt)*(1.0-smoothstep(3.20,3.60,gt))
	var nod := sin(PI * smoothstep(3.01,3.52,gt))
	var shift := sin(gt*2.4 + girl.staff_phase)*stop
	girl.smirk = 0.14 + (0.30 if spatial_view else 0.65) * glance
	var sway := 2.5*cycle + 1.7*shift
	var opened := 49.0 - 10.0*lift
	# A mão mais próxima segura o canto de trás. Assim o antebraço
	# passa atrás do rosto ao levantar a placa na vista lateral.
	var p := {"x": 0.0, "y": 0.0, "crouch": 0.018 + 0.042 * absf(cycle), "sit": 0.0, "rot": 0.0,
		"torso": -0.7 - 1.8*stop + 0.93*cycle, "head": -1.2 + 6.5*nod + 1.65*cycle,
		"spine": -1.5*cycle + 1.2*shift, "rib": 0.67*sin(gt*2.61+girl.staff_phase),
		"na_s": 180.0+opened-sway, "na_e": -opened-2.0+sway*0.75,
		"fa_s": 180.0-opened-sway, "fa_e": opened+2.0+sway*0.75,
		"nl_h": 6.0 + 6.5*stop + 4.0*cycle, "nl_k": 4.0 + 3.0*absf(cycle),
		"fl_h": -6.0 + 4.0*stop - 4.0*cycle, "fl_k": 4.0 + 8.0*stop + 2.0*absf(cycle),
		"tw": -6.0 + 5.0*cycle - 21.0*reveal, "hair_lag": -0.45*speed + 0.10*sin(ph*2.0) + 0.12*shift}
	p.show_front = reveal
	p.show_look = glance
	p.show_lift = lift
	p.show_rock = sway
	if spatial_view:
		# A placa desce para o lado do corpo, numa mão só, e a outra acena para a arquibancada.
		p.show_drop = smoothstep(3.22,3.78,gt)
		p.show_wave = smoothstep(3.40,3.95,gt)*(1.0-smoothstep(4.72,5.25,gt))
		p.show_beat = sin((gt-3.4)*8.6)
	girl.pose = p
	_girl_steps(gt)
	girl.secondary(delta)


## O palco também permanece na árvore quando a vista 3D mostra suas poses.
func _corner_on() -> bool:
	return _between and not _ended and is_visible_in_tree()


## Passos: quem está em pé e se deslocando mexe as pernas (uma vai, a outra empurra) em vez de
## deslizar. A fase anda com a distância percorrida; a amplitude, com a velocidade.
## Em pé, entre um lance e outro, o atleta fica na guarda dele. As camadas de vida (balanço,
## leitura, passada, órbita) somavam agachamento e inclinação até o lutador andar curvado e
## de pernas abertas, "igual caranguejo". O que passa de uma folga pequena acima da guarda
## vira só uma fração. Quem está balançado, cansado ou ferido no corpo mantém o peso dele.
const UPRIGHT_BAND := {"crouch": 0.04, "torso": 4.0, "l_k": 8.0}


func _upright(i: int, pose: Dictionary) -> void:
	var r: Rig2D = rigs[i]
	var hurt := clampf(maxf(float(rock[i]) * 1.6, maxf(r.body_dmg, r.leg_dmg) * 0.8), 0.0, 1.0)
	var keep := lerpf(0.36, 1.0, hurt)
	if keep >= 0.999:
		return
	var base := r.stance()
	for k: String in ["crouch", "torso"]:
		var top := float(base.get(k, 0.0)) + float(UPRIGHT_BAND[k])
		var v := float(pose.get(k, 0.0))
		if v > top:
			pose[k] = top + (v - top) * keep
	for sd: String in ["nl", "fl"]:
		var key := sd + "_k"
		var top := float(base.get(key, 0.0)) + float(UPRIGHT_BAND.l_k)
		var v := float(pose.get(key, 0.0))
		if v > top:
			pose[key] = top + (v - top) * keep


func _footwork(i: int, pose: Dictionary, _dt: float) -> void:
	if (rigs[i] as Rig2D).plant:
		return
	if float(pose.get("sit", 0.0)) > 0.5 or absf(float(pose.get("rot", 0.0))) > 20.0 or float(pose.get("y", 0.0)) > 0.3:
		return
	var sp := absf(float(_vel[i]))
	if sp < 0.3:
		return
	var amp := clampf((sp - 0.3) / 3.2, 0.0, 1.0)
	var ph := float(_step[i])
	var s1 := sin(ph)
	var walk := 1.0 if _intro_p() >= 0.0 else 0.55
	pose["nl_h"] = float(pose.get("nl_h", 0.0)) + 24.0 * walk * amp * s1
	pose["fl_h"] = float(pose.get("fl_h", 0.0)) - 24.0 * walk * amp * s1
	pose["nl_k"] = float(pose.get("nl_k", 0.0)) + 26.0 * walk * amp * maxf(0.0, cos(ph))
	pose["fl_k"] = float(pose.get("fl_k", 0.0)) + 26.0 * walk * amp * maxf(0.0, -cos(ph))
	pose["y"] = float(pose.get("y", 0.0)) + 0.06 * amp * absf(s1)


# --- Câmera -------------------------------------------------------------------------------

## Diretor de TV: só corta com a luta rolando (fora da apresentação, do intervalo, do fim e do
## replay) e entre um lance e outro, nunca no meio do golpe.
func _live_cam() -> bool:
	return replay.is_empty() and not _between and not _ended and _focus < 0 and _intro_p() < 0.0 and _ann <= 0.0


func _director(delta: float) -> void:
	_plan_t += delta
	if not _live_cam() or AppSettings.reduce_motion or direct_side() >= 0:
		_plan = 1
		return
	if _plan_t < _plan_len:
		return
	if not _act.is_empty() and float(_act["p"]) > 0.06 and float(_act["p"]) < 0.94:
		return
	# Segura o mesmo eixo até ambos recomporem a base. Um passo lateral
	# ou uma combinação não alternam entre a câmera da grade e a central.
	if _rt < _wide_until or _eng > 0.3 or absf(_track_speed) > 1.65:
		return
	var pos := String(st["pos"])
	var roll := fposmod(float(_act_n) * 0.6180339 + float(_plan) * 0.27, 1.0)
	var next := 1
	if pos == "chao":
		# No chão: fechado em cima dos dois, de vez em quando aberto; colado na grade, pela grade.
		next = 2 if _plan != 2 else (3 if bool(st["cage"]) and roll < 0.6 else (0 if roll < 0.3 else 1))
	elif bool(st["cage"]):
		next = 3 if _plan != 3 else (2 if roll < 0.5 else 1)
	elif pos == "clinch":
		next = 2 if _plan != 2 else 1
	else:
		if int(st.dist) == 0 or st.get("move", "") == "circular":
			next = 1 if _plan == 0 else 0
		else:
			next = [0, 1, 1, 2, 1][int(roll * 5.0)]
	_cut(next)


## Corte seco: o quadro pula para o plano novo (sem zoom escorregando), como na transmissão.
func _cut(kind: int) -> void:
	_plan_t = 0.0
	_plan_len = 5.3 + 3.7 * fposmod(sin(float(_act_n) * 12.9898 + float(kind)) * 43758.5453, 1.0)
	if kind == _plan:
		return
	_plan = kind
	_camera(0.0, true)


## O lance que começa pode pedir corte: chute no plano fechado abre (as pernas precisam caber),
## a queda que termina no chão fecha logo depois, o knockdown abre para ver quem caiu.
func _director_on(type: String, k: String) -> void:
	if not _live_cam() or AppSettings.reduce_motion or direct_side() >= 0:
		return
	if type == "golpe" and k in KICKS + SPINS:
		_wide_until = _rt + 1.18 / maxf(0.45, time_scale)
		if _plan >= 2:
			_cut(1)
	elif type in ["queda", "puxa_guarda"]:
		_wide_until = _rt + 0.86 / maxf(0.45, time_scale)
		_plan_len = minf(_plan_len, _plan_t + 1.4)
	elif type == "kd":
		_wide_until = _rt + 1.4
		_cut(1)
	elif _rt >= _wide_until and bool(st.get("cage", false)) and _plan != 3 and _plan_t > 1.5:
		_cut(3)


## Câmera na mão: o quadro respira um pouco (mais no plano fechado). Em U.
func _handheld() -> Vector2:
	if AppSettings.reduce_motion or not AppSettings.cinema:
		return Vector2.ZERO
	var amp := 0.009
	if _live_cam():
		# Menos balanço no tripé, inércia curta da panorâmica na grade.
		amp = [0.002, 0.004, 0.008, 0.014][clampi(_plan, 0, 3)]
		amp *= 0.77 + minf(0.86, absf(_pan_speed) * 0.12)
	var t := _rt
	return Vector2(sin(t * 0.83) + 0.5 * sin(t * 1.97 + 1.3), sin(t * 0.61 + 0.4) + 0.5 * sin(t * 1.43 + 2.1)) * amp


## Perfil do arame desfocado perto da lente. A largura da penumbra fica
## na textura e os dois sentidos do alambrado saem numa única malha.
static var _wire: GradientTexture1D


# Parâmetros da câmera em perspectiva para a malha, os pés e o foco da grade.
func _project_athlete(r: Rig2D, ox: float) -> Vector3:
	var z := float(r.pose.get("orbit", 0.0))
	var scale_z := _lens_distance / (_lens_distance - z)
	var unit := _U * scale_z
	var floor_y := _ground + _U * (0.35 * float(r.pose.get("zz", 0.0)) + _lens_height * (scale_z - 1.0))
	return Vector3(ox + _cam * (_U - unit), floor_y, unit)


func _draw_cage_cam(w: float, h: float) -> void:
	if ring or _plan != 3 or not _live_cam() or _U <= 0.0:
		return
	if _wire == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.24, 0.49, 0.69, 0.84, 1.0])
		grad.colors = PackedColorArray([Color("#15182700"), Color("#11162217"), Color("#080A125B"), Color("#11141B2A"), Color("#BCC3D30B"), Color("#BCC3D300")])
		_wire = GradientTexture1D.new()
		_wire.width = 64
		_wire.gradient = grad
	# A câmera segue a ação. O desfoque fica mais forte sobre a cabeça,
	# o tronco e as mãos, inclusive no clinch e nas transições para o chão.
	var focus := PackedVector2Array()
	var ox := _origin_x()
	for rig: Rig2D in rigs:
		var lens := _project_athlete(rig, ox)
		var j := rig.joints(lens.x, lens.y, lens.z)
		for anchor: String in ["head", "neck", "hip", "na_wr", "fa_wr"]:
			focus.append(_vo + (j[anchor] as Vector2) * _vzd)
	var step := _U * 1.7
	var off := fposmod(-_cam * _U * 1.6, step)
	var radius := _U * _vzd
	var width := maxf(3.0, _U * 0.16)
	var parts := clampi(ceili(h / (_U * 0.67)), 10, 26)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for sign_x: float in [-1.0, 1.0]:
		var x := off - h - step
		while x < w + step:
			for i in parts + 1:
				var y := h * float(i) / parts
				var p := Vector2(x + (y if sign_x > 0 else h - y), y)
				var d2 := INF
				for center: Vector2 in focus:
					d2 = minf(d2, p.distance_squared_to(center))
				var opacity := 0.035 + 0.965 * smoothstep(0.73, 2.65, sqrt(d2) / radius)
				var side := Vector2(width, -sign_x * width)
				var k := points.size()
				points.append(p - side)
				points.append(p + side)
				uvs.append(Vector2(0.0, 0.5))
				uvs.append(Vector2(1.0, 0.5))
				var tint := Color(Color.WHITE, opacity)
				colors.append(tint)
				colors.append(tint)
				if i > 0:
					indices.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
			x += step
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), indices, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), _wire.get_rid())


## Plano do momento: [zoom máximo, quanto o chão pode descer do quadro (fração da altura)]. Com o
## chão descendo, os pés saem do quadro e os lutadores crescem (plano americano da transmissão).
func _shot() -> Array:
	if not replay.is_empty():
		return [1.12, 0.06] if _replay_wide() else [1.32, 0.17]
	if _girl_cam:
		# A ring girl inteira, do tênis à placa.
		return [1.3, 0.0]
	if _loc_cam:
		# O locutor da cintura para cima, como na transmissão.
		return [1.6, 0.26]
	if _focus >= 0:
		if _intro_p() >= 0 and fposmod(_intro_p(), 0.22) < 0.11:
			return [1.12, 0.0]
		return [1.34, 0.0] if _between else [1.24, 0.13]
	if _staring():
		return [1.9, 0.34]
	if _iv_cam:
		# A entrevista: quem fala e o repórter, da cintura para cima.
		return [1.5, 0.22]
	if _ann > 0.6:
		var close := _victory_close()
		return [1.08 + 0.54 * close, 0.11 + 0.42 * close]
	if _ended:
		# No nocaute quem caiu tem de aparecer inteiro na lona: plano aberto, o chão quase não desce.
		return [1.0, 0.0] if _method in ["KO", "TKO"] else [1.1, 0.05]
	if _between:
		return [1.0, 0.0]
	var type := String(_act.get("type", ""))
	if type in ["queda", "mat_return", "raspa", "kd", "puxa_guarda", "levanta", "round", "segura_chute"]:
		return [1.06, 0.03]
	var pos := String(st.get("pos", "solto"))
	if pos == "chao":
		# Finalização encaixada: fecha mais um pouco.
		if type == "fin" and bool((_act["b"] as Dictionary).get("lock", false)):
			return [1.62, 0.0]
		if type in ["disputa", "passa", "levanta", "raspa"]:
			return [1.26, 0.0]
		return [[1.3, 0.0], [1.5, 0.0], [1.72, 0.0], [1.62, 0.0]][_plan]
	if pos == "solto" and _rt < _wide_until:
		return [1.0, 0.0]
	if pos == "solto" and int(st.dist) == 0 and _plan != 3:
		return [0.92 if _plan == 0 else 1.02, 0.0]
	var base: Array = [[1.05, 0.02], [1.14, 0.07], [1.22, 0.11]][clampi(int(st.get("dist", 1)), 0, 2)]
	if type == "balanca" or pos == "clinch":
		base = [1.3, 0.16]
	# Plano do diretor: aberto mostra o octógono, fechado pega da cintura para cima, pela grade
	# fica no meio (a tela de arame na frente da lente).
	match _plan:
		0:
			return [float(base[0]) * 0.86, maxf(0.0, float(base[1]) - 0.05)]
		2:
			return [float(base[0]) * 1.2, float(base[1]) + 0.08]
		3:
			return [float(base[0]) * 1.1, float(base[1]) + 0.05]
	return base


## Depois da parada os dois se afastam e não cabem num plano só. O diretor corta: quem venceu, o atendimento, quem
## venceu de novo. -1 deixa o plano da dupla.
var _after_cam := -1


func _after_shot() -> int:
	if boxing or not _ended or _winner < 0 or _ann > 0.0 or not replay.is_empty() or AppSettings.reduce_motion or _method not in ["KO", "TKO"] and not aid.on:
		return -1
	var t := _celebration_time()
	if t < 0.55 or ref_signals():
		# O X do árbitro é a imagem do fim da luta: o corte para quem venceu espera.
		return -1
	if not aid.on:
		return _winner
	return _winner if t < 5.5 else (1 - _winner if t < 7.5 else _winner)


## Enquadra quem está em cena: o centro segue a dupla, o zoom fecha até onde o plano deixa e os
## dois cabem na largura, e o quadro desce o que for preciso para não cortar a cabeça de ninguém.
func _camera(delta: float, snap: bool = false) -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0 or rigs.is_empty() or not is_visible_in_tree():
		return
	var girl_was := _girl_cam
	_girl_cam = false
	var loc_was := _loc_cam
	_loc_cam = _loc_on() and replay.is_empty()
	snap = snap or loc_was != _loc_cam
	# Corta diretamente de um canto ao outro. Depois do anúncio, acompanha
	# o vermelho na saída até os dois caberem no plano aberto do centro.
	var ip := _intro_p()
	var entering := ip >= 0.0 and not _loc_cam and not _walk_on()
	var subject := _intro_who(ip) if entering and ip < 0.536 else -1
	if entering and _intro_frame != subject:
		snap = true
	_intro_frame = subject
	var focus := subject if entering else _focus
	var after := _after_shot()
	if after != _after_cam:
		_after_cam = after
		snap = true
	if after >= 0:
		focus = after
	# Entrevista: corta para o plano dela quando começa e a cada troca de quem fala.
	var iv_was := _iv_cam
	_iv_cam = _iv != null and _iv.active() and replay.is_empty()
	snap = snap or iv_was != _iv_cam or (_iv_cam and _iv_cut)
	_iv_cut = false
	if _corner_on() and replay.is_empty():
		# Intervalo: abre enquanto eles vão para os cantos, fica na ring girl enquanto ela passa com a
		# placa e depois corta de um canto para o outro.
		_bt += delta
		var gs := _girl_span()
		_girl_cam = _girl_live and gs > 0.0 and _bt >= 0.8 and _bt < 0.8 + gs
		# A primeira instrução só entra após a saída da tabela de estatísticas.
		var coaching := _bt - 0.8 - gs - STATS_S
		var want := _medical_side if _medical_side >= 0 else (-1 if coaching < 0.0 else int(coaching / 3.8) % 2)
		if want != _focus:
			_focus = want
			snap = snap or want >= 0
			if want >= 0 and _medical_side < 0:
				_coach_say(want)
		focus = _focus
		snap = snap or (_girl_cam and not girl_was)
	# Num quadro alto (celular em pé) a escala vem da largura: sobra altura, e a câmera pode
	# fechar mais (`tall`), até os lutadores encherem o palco.
	var u0 := minf(h / 9.6, w / 12.5)
	var hk := h / u0
	var tall := hk / 9.6
	var x0 := INF
	var x1 := -INF
	var top := 0.0
	var down := false
	var head_heights := Vector2.ZERO
	var heads_center := 0.0
	if _girl_cam:
		var gj := girl.joints(0.0, 0.0, 1.0)
		for k: String in ["hip", "head", "nl_toe", "fl_toe", "na_wr", "fa_wr"]:
			var q: Vector2 = gj[k]
			x0 = minf(x0, q.x)
			x1 = maxf(x1, q.x)
		# A placa fica acima das mãos.
		top = maxf(-(gj["na_wr"] as Vector2).y, -(gj["fa_wr"] as Vector2).y) + 2.04
	if _loc_cam:
		var aj := announcer.joints(0.0, 0.0, 1.0)
		for k: String in ["hip", "head", "na_wr", "fa_wr", "nl_toe", "fl_toe"]:
			var q: Vector2 = aj[k]
			x0 = minf(x0, q.x)
			x1 = maxf(x1, q.x)
		top = maxf(-(aj["head"] as Vector2).y + 0.9, maxf(-(aj["na_wr"] as Vector2).y, -(aj["fa_wr"] as Vector2).y) + 0.5)
	if _iv_cam:
		var fr: Array = _iv.frame()
		x0 = float(fr[0])
		x1 = float(fr[1])
		top = float(fr[2])
	for i in 2:
		if _girl_cam or _loc_cam or _iv_cam or (focus >= 0 and i != focus):
			continue
		var r: Rig2D = rigs[i]
		var j := r.joints(0.0, 0.0, 1.0)
		for k: String in ["hip", "head", "nl_kn", "fl_kn", "nl_toe", "fl_toe", "na_wr", "fa_wr"]:
			var q: Vector2 = j[k]
			x0 = minf(x0, q.x)
			x1 = maxf(x1, q.x)
		top = maxf(top, -(j["head"] as Vector2).y + 0.5 * float(j["U"]) + 0.4)
		head_heights[i] = -float(j.head.y) + 0.61 * float(j.U)
		heads_center += 0.5 * float(j.head.x)
		down = down or -(j["head"] as Vector2).y < 2.6
		if (_ended and i == _winner and replay.is_empty()) or (entering and i == focus):
			# Conta as luvas no ritual do canto e no anúncio, inclusive a espuma.
			for k: String in ["na_wr", "fa_wr"]:
				top = maxf(top, -(j[k] as Vector2).y + 0.72 * float(j.U))
		if entering and i == focus and ip < 0.44:
			var inspection := ref.joints(0.0, 0.0, 1.0)
			top = maxf(top, -float(inspection.head.y) + 1.16 * float(inspection.U))
	# O operador vê o corpo ceder e já corre para onde ele vai cair.
	var toppling := _fall.has("body") and replay.is_empty() and _ann <= 0.0 and not _iv_cam and after != _winner
	if toppling:
		var fallen: Rig2D = rigs[int(_fall.i)]
		var span := (_fall.body as Ragdoll).span(_end_t + 0.42)
		for q: float in [span.x, span.y]:
			x0 = minf(x0, float(_fall.px) + fallen.dir * q)
			x1 = maxf(x1, float(_fall.px) + fallen.dir * q)
	if after >= 0 and after == 1 - _winner:
		# Quem atende também cabe no quadro, dos dois lados do corpo.
		x0 = minf(x0, lerpf(x0, doctor.px - 1.4, aid.kneel))
		x1 = maxf(x1, lerpf(x1, doctor.px + 1.4, aid.kneel))
	if ref != null and ((entering and ip >= 0.54) or reading_verdict()):
		var official := ref.joints(0.0,0.0,1.0)
		# No sinal para o gongo a mão ultrapassa a altura dos atletas.
		var raised := minf(float(official.na_wr.y),float(official.fa_wr.y))
		top = maxf(top, maxf(-float(official.head.y) + 1.22, -raised + 1.19))
		if reading_verdict():
			x0 = minf(x0,announcer.px)
			x1 = maxf(x1,announcer.px)
	if _corner_on() or (_method == "medical" and _ann <= 0.2):
		# O enquadramento do atleta sentado também precisa incluir quem o atende em pé.
		top = maxf(top, 8.3)
	if _iv_cam:
		top += 0.40
	elif _ann > 0.0 and _winner >= 0:
		# Durante a leitura abre antes de a mão subir. O operador antecipa
		# o movimento em vez de perseguir a luva depois que ela sai do quadro.
		var anticipate := smoothstep(1.88, 2.71, _ann) * (1.0 - smoothstep(4.23, 4.87, _ann))
		top = maxf(top, anticipate * 9.46 * float(rigs[_winner].height_k))
		top += 1.05 if _caption_t > 0.0 else 0.23
	elif _caption_t > 0.0 and _caption != "" and not _ended:
		# Folga em cima para a faixa da legenda não tampar o rosto de ninguém.
		top += 1.35 if _loc_cam or entering else 0.7
	# A grua no plano geral, a câmera baixa na lateral da grade e a
	# câmera sobre a lona compartilham as coordenadas da projeção do palco.
	# A posição do operador muda a perspectiva até com dois planos de
	# igual enquadramento. A grua olha a lona, a lateral comprime o fundo
	# e a lente de perto vê passar a grade e o público em velocidades diferentes.
	var distance := CAM_D
	var focus_depth := 0.0
	var lens := EYE_H
	var victory := _victory_close()
	var ritual := _signature_camera()
	if ritual > 0.0:
		distance = lerpf(distance, 39.0, ritual)
		lens = lerpf(lens, 6.76, ritual)
		focus_depth = 0.74 * ritual
	elif victory > 0.0:
		distance = lerpf(distance, 43.0, victory)
		lens = lerpf(lens, 6.14, victory)
		focus_depth = 0.96 * victory
	elif not AppSettings.reduce_motion and _live_cam() and not _loc_cam and not _iv_cam and not _walk_on():
		distance = [27.0, 32.0, 41.0, 22.8][_plan]
		focus_depth = [0.08, 0.33, 0.92, 0.68][_plan]
		if down or st.pos == "chao":
			distance = 28.6 if _plan != 3 else 23.8
			lens = 14.35 if _plan != 3 else 9.45
			if st.get("g", "") in ["lateral", "meia"]:
				lens += 0.68
		else:
			lens = [11.8, 8.8, 7.27, 6.15][_plan]
			if not ring:
				# Travelling curto na direção do clinch, com paralaxe da grade.
				var push := 0.0 if snap else smoothstep(0.2, 4.8, _plan_t)
				distance -= push * (1.35 if _plan == 0 else 2.3)
				lens -= push * 0.32
			if ring:
				lens = lerpf(lens, 10.55, 0.56)
			if st.pos == "clinch":
				lens += 0.64 if st.cage else 0.34
	elif not replay.is_empty() and not AppSettings.reduce_motion:
		distance = 29.0 if _replay_wide() else 39.0
		lens = 11.2 if _replay_wide() else 8.1
		focus_depth = 0.55 if _replay_wide() else 0.94
	var change := 1.0 if snap or AppSettings.reduce_motion else 1.0 - exp(-3.8 * delta)
	_lens_height = lerpf(_lens_height, lens, change)
	_lens_distance = lerpf(_lens_distance, distance, change)
	_lens_focus = lerpf(_lens_focus, focus_depth, change)
	# A lente aberta pode ver o pé mais próximo bem abaixo da linha
	# central da lona. Reserva na tela o deslocamento da projeção.
	var foremost := 0.0
	var high := 0.0
	for i in 2:
		var r: Rig2D = rigs[i]
		var z_near := maxf(float(r.pose.get("orbit", 0.0)), maxf(float(r.feet_depth.nl), float(r.feet_depth.fl)))
		foremost = maxf(foremost, _lens_height * z_near / maxf(1.0, _lens_distance - z_near))
		var span_y := head_heights[i]
		var perspective := _lens_distance / (_lens_distance - float(r.pose.get("orbit", 0.0)))
		high = maxf(high, _lens_height + (span_y - _lens_height) * perspective)
	if _live_cam() and not _walk_on():
		top = maxf(top, high)
	# A troca de posição do motor pode chegar antes da queda desenhada.
	# Seguir a altura das cabeças na câmera uma vez por passo, mesmo que
	# o palco pinte várias camadas. Na volta em pé desfaz o deslocamento.
	if not spatial_view and not boxing and replay.is_empty():
		var settled := 1.0 - smoothstep(3.1, 6.6, high)
		var falling := 1.0 - smoothstep(2.4, 4.9, minf(head_heights.x, head_heights.y))
		var aim := maxf(settled, falling * .32)
		_mat_follow = aim if snap else lerpf(_mat_follow, aim, 1.0 - exp(-12.0 * delta))
		_mat_headroom = high
	var shot := _shot()
	var drop := float(shot[1])
	var slack := 0.06
	if down:
		# Alguém na lona: o chão fica no quadro (quem caiu não pode sair pela borda de baixo).
		drop = 0.0
		# No fim o quadro desce um pouco mais: cabem as luvas de quem comemora e quem está deitado.
		slack = 0.06 if (_ended and replay.is_empty() and _ann > 0.0) else 0.0
	var octagon := not ring and _live_cam() and not _walk_on() and not AppSettings.reduce_motion and not _iv_cam and not _loc_cam
	var standing: bool = octagon and not down and st.pos != "chao"
	if standing:
		var tight := _plan >= 2 and _rt >= _wide_until
		var fill := 0.834 if _plan == 0 else (0.96 if tight else 0.909)
		if _rt < _wide_until:
			fill = 0.84
		shot = [fill * 9.6 / maxf(6.6, top), maxf(0.0, fill - 0.84)]
		drop = float(shot[1])
	var space_x := 2.24 if standing else (1.72 if toppling else 3.4)
	var z := minf(float(shot[0]) * tall, (w / u0) / maxf(4.0, x1 - x0 + space_x))
	if ritual > 0.0:
		drop = lerpf(drop, 0.015, ritual)
		z = lerpf(z, (1.18 if _signature == 2 else 1.04) * tall, ritual)
	elif victory > 0.0:
		z = lerpf(z, float(shot[0]) * tall, victory)
	if _live_cam() and st.pos == "solto" and not _walk_on() and not AppSettings.reduce_motion:
		# Longe um do outro, mostrar as duas bases. O operador reserva o
		# plano fechado para a troca curta, o clinch e o chão.
		var wide := maxf(smoothstep(0.07, 0.48, foremost), smoothstep(0.41, 1.35, absf(float(rigs[0].pose.get("orbit", 0.0)) - float(rigs[1].pose.get("orbit", 0.0)))))
		if _rt < _wide_until:
			wide = 1.0
		drop *= 1.0 - wide
		slack *= 1.0 - wide
		z = minf(z, lerpf(1.6, 1.045, wide) * tall)
	# A ring girl de braços para cima com a placa é mais alta que o quadro do intervalo (o palco
	# encolhe na tela do canto): só nela a câmera abre além do plano normal.
	# No nocaute o plano abre além do normal para quem caiu (deitado ocupa o comprimento do corpo).
	var zmin := 0.7 if _girl_cam else (0.74 if _ended and _method in ["KO", "TKO"] and replay.is_empty() else 1.0)
	if _live_cam() and not _walk_on() and _plan == 0 and not AppSettings.reduce_motion:
		zmin = 0.875
	if (_ann > 0.0 and not _iv_cam) or entering:
		zmin = minf(zmin, 0.72)
	z = clampf(minf(z, (0.84 + drop) * hk / maxf(1.0, top)), zmin, 1.6 * tall)
	if _live_cam() and not down and _plan == 0 and not standing:
		# Reserva teto para a guarda alta e alguns centímetros de lona abaixo dos pés.
		z = minf(z, maxf(0.92, 0.775 * hk / maxf(1.0, top)))
	if AppSettings.reduce_motion:
		z = minf(z, 1.0) if _girl_cam or _ann > 0.0 or entering else 1.0
	var cx := (x0 + x1) * 0.5
	if ritual > 0.0:
		var subject_x := float(rigs[_winner].px)
		var space := clampf(float(_vel[_winner]) * 0.23, -1.62, 1.62)
		cx = lerpf(cx, subject_x + space + 0.47 * float(rigs[_winner].dir), ritual)
	elif victory > 0.0:
		# Deixa espaço diante do rosto, do lado da placa do resultado.
		var champ: Rig2D = rigs[_winner]
		cx = lerpf(cx, champ.px + champ.dir * 1.42, victory)
	# O operador conduz pelo deslocamento dos dois quadris. Um jab sozinho não
	# arrasta o plano junto com a mão. As extremidades limitam o enquadramento.
	var tracking := _live_cam() and not _walk_on() and not _loc_cam and not _iv_cam
	if tracking:
		# O operador começa a panorâmica quando a dupla se desloca.
		# Se só um corpo avança, a diferença de velocidade é aproximação
		# e pesa pouco na direção do quadro.
		var v0 := float(_vel[0])
		var v1 := float(_vel[1])
		var shared := minf(absf(v0), absf(v1)) * signf(v0) if v0 * v1 > 0.0 else 0.0
		var target := clampf(0.18 * (v0 + v1) + 0.64 * shared, -4.3, 4.3)
		if down or AppSettings.reduce_motion or snap:
			_track_speed = 0.0
			_track_speed_v = 0.0
		else:
			var follow_v := _damped(_track_speed - target, _track_speed_v, 12.0, 1.0, delta)
			_track_speed = follow_v.x + target
			_track_speed_v = follow_v.y
		var brake := smoothstep(0.15, 0.94, absf(_track_speed))
		var space := 1.0 if not st.cage else 0.33
		_pan_lead = 0.196 * _track_speed * brake * space
		if st.pos == "solto" and not AppSettings.reduce_motion:
			var lateral := smoothstep(0.64, 2.32, absf(_track_speed))
			z = lerpf(z, minf(z, 1.01 * tall), lateral)
			if not snap and z > _vz_t and (_eng > 0.16 or _rt < _wide_until):
				z = _vz_t
		var hip_mid := (float(rigs[0].px) + float(rigs[1].px)) * 0.5
		cx = lerpf(cx, hip_mid, 0.22 if down else 0.72) + _pan_lead
		if not AppSettings.reduce_motion and st.pos in ["chao", "clinch"]:
			cx += clampf((heads_center - cx) * 0.24, -0.42, 0.42)
		if _plan < 2 and not down and absf(_vz_t - z) < 0.026 and not snap:
			z = _vz_t
	else:
		_pan_lead = 0.0
		_track_speed = 0.0
		_track_speed_v = 0.0
	if focus >= 0 and not _loc_cam:
		# Apresentação: o lutador fica num terço do quadro e a placa dele no outro lado.
		cx += (1.4 if focus == 0 else -1.4)
	if snap:
		_vz_t = z
		_vz = z
	# Fecha devagar e abre depressa (ninguém pode sair do quadro na queda).
	var rate := (1.65 if tracking else 2.0) if z > _vz_t else (9.0 if down else 6.0)
	_vz_t = lerpf(_vz_t, z, 1.0 - exp(-rate * delta))
	_vz = lerpf(_vz, _vz_t, 1.0 - exp(-7.0 * delta))
	var vy := clampf(top * _vz / hk - 0.84, 0.0, drop + slack)
	if tracking and not AppSettings.reduce_motion and not down:
		# Compensa a aproximação da sola sem um zoom a cada passada.
		var pan_floor := smoothstep(0.05, 0.33, foremost)
		var clearance := 0.116 if _low_bug() else 0.092
		vy = lerpf(vy, minf(vy, clearance - (foremost + 0.099) * _vz / hk), pan_floor)
	if standing:
		# Manter a mesma folga sobre a cabeça com ou sem o placar.
		var floor_ratio := 0.88 if not _low_bug() else (0.792 if bug.get("title", "") != "" or (_broadcast.style == CompetitionTV.TICKET and not _ufc()) else 0.834)
		var margin := 0.084 if _plan == 0 else 0.055
		vy = clampf(top * _vz / hk + margin - floor_ratio, 0.0, maxf(0.0, 0.965 - floor_ratio - foremost * _vz / hk))
	_vy = vy if snap else lerpf(_vy, vy, 1.0 - exp(-8.0 * delta))
	if (_ended and _winner >= 0 and not _iv_cam and replay.is_empty()) or entering:
		# A abertura da lente leva alguns quadros. Protege a borda superior
		# também em telas estreitas e durante a subida rápida dos braços.
		_vz = minf(_vz, (0.835 + _vy) * hk / maxf(top, 1.0))
	if tracking:
		# Enquadramento de segurança durante uma queda ou um chute de grande alcance.
		var safe := minf(w / u0 / maxf(1.0, x1 - x0 + 1.18), (0.94 if standing else 0.905) * hk / maxf(top, 1.0))
		_vz = minf(_vz, maxf(0.74, safe))
	var half := w / u0 * 0.5 / _vz
	# 1.60: com alguém na lona perto da grade, a câmera pode ir além da borda do octógono (o corpo
	# deitado saía do quadro) e acompanha a queda mais depressa.
	var lim := maxf(0.0, bounds + (2.8 if down else 1.0) - half)
	var pan := 3.0
	if down and _ended:
		pan = 7.5 if toppling else 5.0
	if ritual > 0.0:
		lim = lerpf(lim, bounds - minf(2.7, half * 0.29), ritual)
		pan = lerpf(pan, 8.6, ritual)
	if _focus >= 0 or _intro_p() >= 0.0 or _girl_cam or _loc_cam:
		pan = 5.5
	cx = clampf(cx, -lim, lim)
	if snap or not tracking:
		_pan_speed = 0.0
		_cam = cx if snap else lerpf(_cam, cx, 1.0 - exp(-pan * delta))
		return
	var follow := _damped(_cam - cx, _pan_speed, 9.4 if down else 7.2, 1.0, delta)
	_pan_speed = follow.y
	var left := x1 + 0.52 - half
	var right := x0 - 0.52 + half
	_cam = clampf(cx + follow.x, left, right) if left <= right else (x0 + x1) * 0.5


## [poses, posições, direções] de cada um neste quadro.
func _targets() -> Array:
	var s := st
	if not _act.is_empty() and float(_act["p"]) < float(SWITCH.get(String(_act["type"]), 0.0)):
		s = _prev
	var changing_floor := _act.has("from_floor")
	var rising := _act.has("from_rise")
	var out := _base(st if changing_floor or rising else s)
	if changing_floor:
		_floor_motion(out)
	var poses: Array = out[0]
	_release_strength = 1.0
	_sub_draw = []
	_grabs = []
	_ik = []
	_hold_draw = []
	_sup_live = false
	if not _ended:
		_life(s, poses)
	if not _act.is_empty():
		_overlay(s, out)
	if rising:
		_rise_motion(out)
	_sub_stage(out)
	if _sub_draw.is_empty():
		_holds(s, out)
	return out


## Em vez de trocar de silhueta, ambos percorrem a distância até a próxima
## posição. Os pés e joelhos passam depois do quadril. Ângulos são convertidos
## para a direção de destino antes da interpolação, inclusive nas raspagens.
func _floor_motion(out: Array) -> void:
	var p := float(_act["p"])
	var actor := int(_act["side"])
	for i in 2:
		var source: Array = _act["from_floor"][i]
		var initial: Dictionary = source[0]
		var dest: Dictionary = out[0][i]
		var mirror := float(source[2]) * float(out[2][i])
		var shift := smoothstep(0.08, 0.84, p)
		out[1][i] = lerpf(float(source[1]), float(out[1][i]), shift)
		for joint: String in Rig2D.KEYS:
			var end := float(dest.get(joint, 0.0))
			var start := float(initial.get(joint, 0.0))
			var leg := joint.ends_with("_h") or joint.ends_with("_k")
			var timing := smoothstep(0.18, 0.91, p) if leg else shift
			# A troca de lado muda a direção no mundo. O joelho e o
			# cotovelo continuam dobrados em relação ao segmento pai.
			if joint in ["x", "rot", "torso", "head", "tw", "na_s", "fa_s", "nl_h", "fl_h"]:
				start *= mirror
			dest[joint] = start + Rig2D.pose_delta(joint, start, end) * timing
		var arch := sin(PI * shift)
		var prepare := smoothstep(0.0,0.21,p) * (1.0 - smoothstep(0.24,0.56,p))
		var catch := smoothstep(0.41,0.71,p) * (1.0 - smoothstep(0.76,1.0,p))
		if i == actor:
			if _act.type == "raspa":
				_add(dest, {"y":0.18, "fl_k":21.0, "tw":-18.0, "na_e":22.0}, prepare)
				_add(dest, {"y":0.14, "nl_h":16.0, "tw":-17.0, "na_s":19.0, "fa_e":15.0}, arch)
				_add(dest, {"tw":16.0, "fl_h":21.0, "na_e":-32.0, "na_s":-23.0}, catch)
			else:
				_add(dest, {"torso":11.0, "tw":-12.0, "na_s":-21.0, "fl_h":-12.0}, prepare)
			_add(dest, {"fl_k":15.0, "nl_h":-13.0, "head":-11.0, "spine":5.0}, catch)
			_add(dest, {"y": 0.21, "tw": 18.0, "nl_k": 20.0}, arch)
			dest["sw_nl"] = arch * 0.58
		else:
			if _act.type == "raspa":
				_add(dest, {"nl_k":-18.0,"fl_h":-26.0,"tw":21.0,"fa_e":29.0}, arch)
				_add(dest, {"head":17.0,"fl_h":24.0,"nl_k":21.0,"tw":-11.0}, catch)
			_add(dest, {"tw": -14.0, "fa_s": 12.0, "head": 8.0}, arch)
			_add(dest, {"na_s":24.0, "na_e":-21.0, "fl_k":-15.0, "head":-13.0}, catch)


## Saída visual do solo: o atleta de cima desocupa primeiro; quem estava
## deitado reúne a base, transfere o apoio e só então retorna à guarda.
## Apenas poses/posição de palco. O evento, relógio e resultado não mudam.
func _rise_motion(out: Array) -> void:
	var p := clampf(float(_act.p), 0.0, 1.0)
	var top := clampi(int(_prev.get("top", 0)), 0, 1)
	# A saída não pode transportar a dupla do centro à grade.
	# Abrir a distância em torno da posição real da queda. Só após a
	# subida os passos livres levam os dois ao próximo alvo de arena.
	var origin := 0.5 * (float(_act.from_rise[0][1]) + float(_act.from_rise[1][1]))
	var gap := 0.5 * (float(out[1][1]) - float(out[1][0]))
	var edge := maxf(0.0, bounds - 1.58 - absf(gap))
	var center := clampf(0.5 * (float(out[1][0]) + float(out[1][1])), origin - 0.84, origin + 0.84)
	center = clampf(center, -edge, edge)
	out[1] = [center - gap, center + gap]
	_act.rise_to = [(out[1] as Array).duplicate(), (out[2] as Array).duplicate()]
	for i in 2:
		var source: Array = _act.from_rise[i]
		var initial: Dictionary = source[0]
		var dest: Dictionary = out[0][i]
		var rig: Rig2D = rigs[i]
		var mirror := float(source[2]) * float(out[2][i])
		var gather := smoothstep(0.0, 0.53 if i != top else 0.40, p)
		var rise := smoothstep(0.44 if i != top else 0.30, 1.0, p)
		var kneel := _resolve(rig, float(out[2][i]), {"rot":0.0, "torso":29.0, "head":-3.0, "tw":13.0,
			"sit":0.0, "crouch":0.0, "Ra_s":-13.0, "Ra_e":29.0, "La_s":45.0, "La_e":120.0,
			"Ll_h":93.0, "Ll_k":115.0, "Rl_h":15.0, "Rl_k":123.0})
		# Tecidos e músculos continuam com seu simulador secundário.
		# Aqui entram só as 19 articulações necessárias à transferência.
		for joint: String in Ragdoll.BODY:
			var end := float(dest.get(joint, 0.0))
			var start := float(initial.get(joint, 0.0))
			if joint in ["x", "rot", "torso", "head", "tw", "na_s", "fa_s", "nl_h", "fl_h"]:
				start *= mirror
			var mid := float(kneel.get(joint, end))
			var value := start + Rig2D.pose_delta(joint, start, mid) * gather
			dest[joint] = value + Rig2D.pose_delta(joint, value, end) * rise
		# Cria espaço enquanto o tronco sobe, não desloca o corpo inteiro
		# no primeiro quadro da mudança de estado.
		out[1][i] = lerpf(float(source[1]), float(out[1][i]), smoothstep(0.08 if i == top else 0.30, 1.0, p))


## Retirada do cotovelo, entrada por dentro e tração. Os dois atletas
## alternam a iniciativa entre os lances. Na esgrima, o relógio do lance
## substitui o ciclo de repouso e o braço oposto mantém a pegada.
func _inside_arm(i: int) -> Vector3:
	var kind := String(_act.get("type", ""))
	if _plum >= 0 or kind not in ["", "pausa", "move", "estudo", "clinch"]:
		return Vector3.ZERO
	var phase := fposmod(_time * 0.55 + float(i) * 0.5 + 0.14, 1.0)
	var turn := floori(_time * 0.55 + i * 0.5 + 0.14)
	var scale := 0.68 + 0.24 * _hash01(turn, 67 + i)
	var fatigue := clampf(float(_forearms[i]) + 0.54 * (1.0 - float(stamina[i])), 0.0, 1.0)
	var u := phase / (0.60 + 0.08 * fatigue)
	if kind == "clinch":
		if _act.b.get("grip", "") != "esgrima" or int(_act.side) != i:
			return Vector3.ZERO
		u = float(_act.p)
		scale = 1.0 if _act.b.get("ok", true) else 0.72
	elif _hash01(turn, 131 + i) > 0.46:
		# Entre uma disputa e outra a mão fica na pegada: trabalhar os dois braços sem parar virava natação.
		return Vector3.ZERO
	var dip := smoothstep(0.0, 0.19, u) * (1.0 - smoothstep(0.22, 0.5, u))
	var thread := smoothstep(0.18, 0.47, u) * (1.0 - smoothstep(0.51, 0.74, u))
	var draw := smoothstep(0.41, 0.69, u) * (1.0 - smoothstep(0.74, 1.0, u))
	return Vector3(dip, thread, draw) * scale * (1.0 - 0.36 * fatigue)


## A palma dá apoio na lona antes de procurar o outro braço.
func _mat_grips(who: Dictionary, direction: float, action: String, p: float) -> void:
	var reach := smoothstep(0.025, 0.27, p) * (1.0 - smoothstep(0.67, 0.965, p))
	var answer := smoothstep(0.17, 0.45, p) * (1.0 - smoothstep(0.68, 0.985, p))
	if reach + answer < 0.001:
		return
	var grabs := []
	match action:
		"postura":
			grabs = [["T", "na", "B", "hip", 0.04, 0.27, -1.0], ["B", "na", "T", "na_wr", 0.04, 0.19, -1.0]]
		"prender":
			grabs = [["B", "na", "T", "nape", -0.16, 0.04, -1.0], ["B", "fa", "T", "fa_el", -0.06, 0.04, -1.0],
				["T", "fa", "mat", "sh", -0.71, 0.0, -1.0]]
		"ponte":
			grabs = [["B", "na", "T", "na_wr", -0.1, 0.05, -1.0],
				["B", "fa", "T", "chest", 0.17, 0.21, -1.0], ["T", "fa", "mat", "sh", -0.66, 0.0, -1.0]]
		"sobe":
			grabs = [["B", "na", "mat", "hip", -0.79, 0.0, -1.0], ["T", "na", "B", "chest", 0.03, 0.08, -1.0]]
		"trava":
			grabs = [["B", "na", "T", "hip", -0.21, 0.25, -1.0], ["B", "fa", "T", "chest", -0.09, 0.19, -1.0]]
	for gr: Array in grabs:
		var initiator := "T" if action == "postura" else "B"
		_ik.append({"who": who, "gr": gr, "e": direction, "w": reach if gr[0] == initiator else answer, "direct": false})


## Pegadas da posição: no chão e no clinch as mãos e as pernas agarram o outro de verdade, em vez
## de pairar no ar. Quem está batendo solta o braço; nas transições a pegada afrouxa.
func _holds(s: Dictionary, out: Array) -> void:
	if _ended or _between or _corner_on() or _intro_p() >= 0.0:
		return
	var pos := String(s["pos"])
	var type := String(_act.get("type", ""))
	var p := float(_act.get("p", 0.0))
	var a := clampi(int(_act.get("side", 0)), 0, 1)
	if pos == "chao":
		if type in ["levanta", "kd", "fim", "fin", "escapa", "pega_pescoco", "aperta"] or (type in ["queda", "puxa_guarda", "mat_return"] and p < 0.62):
			return
		var tp := clampi(int(s["top"]), 0, 1)
		var bt := 1 - tp
		var e := _ground_e(s)
		var sc: Dictionary = SubScenes.SCENES.get("base_" + String(s["g"]), SubScenes.SCENES["base_guarda"])
		var who := {"T": rigs[tp], "B": rigs[bt]}
		var loose := 1.0
		if type in ["passa", "raspa", "repoe"]:
			loose = 1.0 - 0.75 * sin(p * PI)
		elif type == "disputa":
			loose = 1.0 - 0.54 * sin(PI * p)
		var striking := type in ["gnp", "golpe"]
		var arm := String(_act.get("arm", ""))
		for gr: Array in sc["grab"]:
			var i := tp if String(gr[0]) == "T" else bt
			var limb := String(gr[1])
			if type == "disputa" and p > 0.08 and p < 0.82:
				# Liberar só o ponto que troca de apoio. A outra mão segura o adversário.
				var action := String(_act.b.attempt)
				if (i == bt and limb == ("na" if action == "sobe" else "nl")) or (i == tp and limb == "fa" and action == "ponte"):
					continue
			if striking and i == a and limb == "nl" and _act.get("gk", "") == "joelhada":
				continue
			if striking and limb.ends_with("a"):
				# O braço que bate fica livre; quem apanha larga a pegada para cobrir o rosto.
				if (i == a and limb == arm) or (i != a and p > 0.1 and p < 0.75):
					continue
			var contact := loose
			if i == bt and i == direct_side() and type == "" and limb.ends_with("a"):
				contact *= 1.0 - _direct_guard.x
				if _direct_brace.z > 0.0 and s.g != "costas":
					# Os cotovelos ficam por dentro. Uma mão no quadril e
					# outra no ombro substituem as pegadas de repouso.
					contact *= 1.0 - _direct_brace.z
			_ik.append({"who": who, "gr": gr, "e": e, "w": contact, "direct": false})
		if type == "" and _direct_brace.z > 0.0 and s.g != "costas":
			for aim: Array in [["B", "na", "T", "chest", -0.14, 0.13, -1.0], ["B", "fa", "T", "hip", -0.21, 0.22, -1.0]]:
				_ik.append({"who": who, "gr": aim, "e": e, "w": _direct_brace.z, "direct": false})
		if type == "disputa" and s.g != "costas":
			var attempt := String(_act.b.get("attempt", ""))
			_mat_grips(who,e, "prender" if attempt == "postura" and not _act.b.get("ok",true) else attempt,p)
		for stp: Array in sc["draw"]:
			_hold_draw.append([tp if String(stp[0]) == "T" else bt, int(stp[1])])
		_sup = {"who": who, "on": sc.get("on", []), "lean": sc.get("lean", [])}
		_sup_live = true
	elif pos == "clinch":
		if type in ["queda", "kd", "fim", "solta", "segura_chute", "pega_pescoco", "balanca"]:
			return
		# O antebraço de cada atleta passa sobre o adversário. Na troca de
		# pegada, a mão de quem assumiu o controle fica visível por último.
		var front := a if type == "golpe" and a >= 0 else maxi(0, _tie_owner)
		_hold_draw = [[1 - front, 1], [front, 1], [1 - front, 3], [front, 3]]
		var who2 := {"0": rigs[0], "1": rigs[1]}
		var dirs: Array = out[2]
		var grabs: Array = []
		var contact := [1.0, 1.0]
		if _plum >= 0:
			# Clinch do muay thai: as duas mãos cruzadas na nuca, cotovelos fechados; o outro segura o
			# tronco para não levar o joelho.
			var P := str(_plum)
			var O := str(1 - _plum)
			var rp: Rig2D = rigs[_plum]
			var ro: Rig2D = rigs[1 - _plum]
			grabs = [[P, rp.lead() + "a", O, "nape", 0.12, 0.05, -1.0], [P, rp.rear() + "a", O, "nape", -0.08, 0.16, -1.0],
				[O, ro.lead() + "a", P, "belly", 0.0, 0.62, -1.0], [O, ro.rear() + "a", P, "belly", 0.0, 0.85, -1.0]]
		else:
			# Clinch de luta: uma mão na nuca e a outra por baixo do braço, nas costas. Quem vem do
			# wrestling, do greco e do sambo entra com os dois braços por baixo (duplo underhook,
			# mãos trancadas nas costas, cabeça no peito do outro).
			# Briga de mãos: a cada dois segundos e pouco um dos braços solta e entra de novo em outro
			# lugar (por baixo do braço, na nuca, o antebraço no peito para fazer distância).
			for i in 2:
				var r: Rig2D = rigs[i]
				var cyc := _time * 0.55 + float(i) * 0.5
				var ph := int(floor(cyc)) % 3
				var pressure := _tie_edge if i == _tie_owner else -_tie_edge
				var change := clampf(0.17 - 0.07 * pressure + float(_forearms[i]) * 0.11, 0.11, 0.32)
				var phase := fposmod(cyc, 1.0)
				contact[i] = smoothstep(0.0, change, phase) * (1.0 - smoothstep(0.86, 1.0, phase))
				var rear_gr: Array = []
				if (i == _tie_owner and _grip in ["cintura", "grade"]) or (_tie_owner < 0 and r.family() in ["wrestler", "greco", "sambo", "sumo"]):
					grabs.append([str(i), r.lead() + "a", str(1 - i), "back", -0.24, -0.15, -1.0])
					rear_gr = [[str(i), r.rear() + "a", str(1 - i), "back", -0.24, -0.45, -1.0], [str(i), r.rear() + "a", str(1 - i), "back", -0.24, -0.3, -1.0],
						[str(i), r.rear() + "a", str(1 - i), "nape", -0.17, 0.08, -1.0]][ph]
				else:
					grabs.append([str(i), r.lead() + "a", str(1 - i), "nape", -0.10, 0.0, -1.0])
					rear_gr = [[str(i), r.rear() + "a", str(1 - i), "back", -0.24, -0.3, -1.0], [str(i), r.rear() + "a", str(1 - i), "nape", -0.2, 0.1, -1.0],
						[str(i), r.rear() + "a", str(1 - i), "chest", 0.15, 0.25, -1.0]][ph]
				if i != _tie_owner and _grip in ["cintura", "grade"] and ph != 1:
					# O pressionado enquadra o peito para reentrar por dentro.
					rear_gr = [str(i), r.rear() + "a", str(1 - i), "chest", 0.09, 0.2, -1.0]
				if _grip == "grade" and _tie_owner in [0,1]:
					# Braço fundo pela axila e controle do bíceps pela
					# frente. O de costas à tela enquadra a clavícula.
					var foe: Rig2D = rigs[1-i]
					var reach := _wall_load(foe if _tie_owner == i else r)
					if _tie_owner == i:
						grabs[-1] = [str(i), r.lead()+"a", str(1-i), "back", -0.17, -0.17+0.41*reach, -1.0]
						rear_gr = [str(i),r.rear()+"a",str(1-i),"back",-0.18,-0.42,-1.0]
					else:
						rear_gr = [str(i),r.rear()+"a",str(1-i),"chest",0.17,0.29,-1.0]
					contact[i] = lerpf(float(contact[i]),1.0,reach)
				var inside := _inside_arm(i)
				if type == "clinch" and _act.b.get("grip", "") == "esgrima":
					# O braço livre atravessa a axila. O oponente trava
					# o bíceps por cima e a mão da frente continua presa.
					if i == a:
						rear_gr = [str(i), r.rear()+"a", str(1-i), "back", -0.17, -0.32 + inside.z*0.25, -1.0]
					else:
						rear_gr = [str(i), r.rear()+"a", str(1-i), rigs[1-i].rear()+"a_el", -0.12, 0.02, -1.0]
					contact[i] = 1.0
				contact[i] *= 1.0 - minf(1.0, inside.x + 0.59 * inside.y)
				grabs.append(rear_gr)
		var free := ""
		if type == "golpe" and p > 0.03 and p < 0.86:
			var c: Array = CONTACT.get(String((_act["b"] as Dictionary).get("k", "")), [])
			if not c.is_empty() and String(c[0]).substr(1, 1) in ["a", "e"]:
				var ra: Rig2D = rigs[a]
				free = (ra.lead() if String(c[0]).begins_with("L") else ra.rear()) + "a"
		for gr: Array in grabs:
			var i2 := int(String(gr[0]))
			var reach := float(contact[i2]) if String(gr[1]) == rigs[i2].rear() + "a" else 1.0
			if type == "clinch" and _act.b.get("grip", "") != "esgrima":
				# Primeiro a mão de dentro, depois a de fora procura a
				# segunda pegada. A defesa responde uma fração depois.
				var second: bool = String(gr[1]) != rigs[i2].lead() + "a"
				var delay := (0.27 if second else 0.055) + (0.068 if i2 != a else 0.0)
				reach *= smoothstep(delay, delay + 0.24, p)
			if i2 == a and String(gr[1]) == free:
				reach *= 1.0 - smoothstep(0.03, 0.12, p) * (1.0 - smoothstep(0.72, 0.86, p))
			_ik.append({"who": who2, "gr": gr, "e": float(dirs[i2]), "w": reach, "direct": false})


static func _tap_distance(elapsed: float) -> float:
	# Contatos aos 0,14, 0,32 e 0,50 s. A mão chega mais depressa
	# do que se afasta e permanece alguns quadros sobre o adversário.
	var ph := fposmod(maxf(0.0, elapsed), 0.18)
	var stroke := smoothstep(0.0, 0.076, ph) * (1.0 - smoothstep(0.08, 0.14, ph))
	return 0.245 * stroke * (1.0 - smoothstep(0.48, 0.57, elapsed))


## Impulsos do ajuste em ordem de transmissão. Primeiro a ponte,
## depois a saída do quadril e a pressão da pegada. O esforço de fuga
## não decide se houve escape. Essa decisão continua no motor.
static func sub_response(beat: Dictionary, p: float) -> Vector3:
	var response := String(beat.get("response",""))
	if response not in ["ponte","escapar","apertar"]:
		return Vector3.ZERO
	var edge := clampf(float(beat.get("leverage",0.0)),-0.8,0.8)
	var tension := clampf(float(beat.get("tension",0.0)),0.0,1.0)
	var mobility := clampf(1.0-0.32*tension-0.42*edge,0.28,1.18)
	var arch := smoothstep(0.02,0.29,p)*(1.0-smoothstep(0.36,0.81,p))
	var out := smoothstep(0.19,0.54,p)*(1.0-smoothstep(0.62,1.0,p))
	var grip := smoothstep(0.11,0.47,p)*(1.0-smoothstep(0.64,1.0,p))
	if response=="apertar":
		return Vector3(0.0,0.0,grip*(0.56+0.31*tension+0.21*edge))
	var bridge := response=="ponte"
	return Vector3(arch*(1.0 if bridge else 0.34),out*(0.43 if bridge else 1.0),0.0)*mobility


## A cena de finalização por cima da posição de chão: enquanto ela é tentada, depois de encaixada
## (até o escape ou a batida) e no primeiro instante do fim de luta.
func _sub_stage(out: Array) -> void:
	if _sub.is_empty():
		return
	var type := String(_act.get("type", ""))
	var p := 1.0
	var lock := bool(_sub["lock"])
	var tapping := false
	var fight := 0.0
	var release := 0.0
	var leverage := 0.0
	var choke := String(_sub.get("technique", "")) in FightEngine.CHOKES
	if type == "fin":
		p = float(_act["p"])
		if bool(_sub.get("sprawl", false)):
			p = maxf(p, 0.32)
		if not lock and p > 0.86:
			_sub = {}
			return
		# Encaixe ainda pode terminar em defesa. A batida só vem no desfecho.
		if lock:
			p = minf(p, 0.62)
	elif type == "pega_pescoco":
		if direct_side() >= 0 and _act.p < 0.5:
			return
		p = 0.32 * smoothstep(0.5, 1.0, float(_act["p"]))
	elif type == "aperta":
		# Cada etapa aperta mais: quem ataca ajusta a pegada, quem defende briga com as mãos (menos
		# a cada etapa, quando está perdendo a força).
		var b2: Dictionary = _act["b"]
		var n := float(b2.get("n", 1))
		var of := maxf(1.0, float(b2.get("of", 1)))
		var tension := float(b2.get("tension", n / of))
		tension -= (1.0 - smoothstep(0.0, 0.8, float(_act["p"]))) / of
		leverage = float(b2.get("leverage", 0.0))
		p = 0.62 + 0.2 * clampf(tension + 0.15 * leverage, 0.0, 1.0)
		lock = true
		fight = clampf(1.12 - 0.65 * tension - 0.37 * leverage, 0.12, 1.38)
		_sub["peak"] = p
	elif type == "escapa":
		var escape := smoothstep(0.0, 1.0, float(_act.p))
		var peak := float(_sub.get("peak", 0.62))
		p = peak - 0.27 * escape
		fight = 0.83 * (1.0 - escape)
		release = escape
	elif _ended:
		var sleep := _fin_how == "sleep"
		var clock := fin_clock()
		if _method != "FIN" or clock > (2.1 if sleep else 1.25):
			return
		# A pegada solta ao sinal do árbitro e a pose recupera a posição
		# de descanso. Só há batida quando esse foi o desfecho registrado.
		release = smoothstep(1.13, 2.08, clock) if sleep else smoothstep(0.54, 1.21, clock)
		p = lerpf(float(_sub.get("peak", 0.79)), 1.0, smoothstep(0.0, 0.20, _end_t))
		tapping = _fin_how in ["", "tap"] and clock < 0.65
	elif not _act.is_empty():
		return
	elif direct_side() >= 0 and lock:
		# Entre ajustes mantenha a pegada no último ponto de tensão.
		p = float(_sub.get("peak", 0.62))
	var s: Dictionary = _sub["s"]
	var tp := clampi(int(s["top"]), 0, 1)
	var bt := 1 - tp
	var e := _ground_e(s)
	var ev := SubScenes.eval(String(_sub["key"]), p, String(s["g"]), lock)
	var poses: Array = out[0]
	var pxs: Array = out[1]
	var dirs: Array = out[2]
	var x0 := _ground_x0(s)
	var idx := {"T": tp, "B": bt}
	var att := String(ev["att"])
	var dfn := "B" if att == "T" else "T"
	# O aperto pulsa; quem está preso se debate e, se encaixou, bate.
	var hold := smoothstep(0.35, 0.55, p)
	var pulse := (0.46 + 0.17 * sin(_time * 5.2)) * hold
	if type == "aperta":
		var effort := sin(PI * float(_act.p))
		pulse = clampf(0.49 + 0.14 * leverage + (0.32 * effort if choke else 0.48 * effort * effort), 0.0, 1.0)
	pulse *= 1.0 - release
	var limp := smoothstep(0.15, 0.9, _end_t) if (_ended and _fin_how == "sleep") else 0.0
	var sq: Dictionary = ev["sq"]
	var response := sub_response(_act.b,_act.p) if type=="aperta" else Vector3.ZERO
	for role: String in ["T", "B"]:
		var i: int = idx[role]
		var pose: Dictionary = ev[role]
		pxs[i] = lerpf(x0 + e * float(pose["px"]), float(pxs[i]), release)
		var direction := e * float(pose["f"])
		if release < 0.94:
			dirs[i] = direction
		pose.erase("px")
		pose.erase("f")
		_add(pose, sq.get("A" if role == att else "D", {}), pulse)
		if not response.is_zero_approx():
			# Só se arma uma ponte completa quando a defesa vem de baixo.
			var arch := response.x*(1.0 if dfn=="B" else 0.46)
			if role == dfn:
				_add(pose,{"y":0.26,"torso":-8.0,"tw":14.0,"nl_k":19.0,"fl_k":13.0},arch)
				_add(pose,{"x":-0.21,"rot":-7.0,"tw":18.0,"fl_h":-17.0,"na_e":11.0},response.y)
			else:
				_add(pose,{"y":0.176,"tw":8.0,"torso":-5.0},arch)
				_add(pose,{"x":0.089,"tw":-9.5,"nl_h":11.0,"fl_k":8.0},response.y)
				_add(pose,{"head":7.0,"torso":6.0,"na_e":10.0,"fa_e":12.0,"spine":5.0},response.z)
		if role == dfn and not tapping and not _ended:
			var kick := sin(_time * (7.6 if choke else 9.6)) * hold * (0.4 + fight) * (1.0 - limp)
			var technique := String(_sub.get("technique",""))
			var leg_lock := technique in ["botinha","chave_calcanhar","chave_joelho"]
			if leg_lock:
				# A perna próxima está travada no tronco do adversário.
				# A de trás arma a fuga e o braço faz o apoio na lona.
				_add(pose,{"fl_h":-13.0,"fl_k":17.0,"tw":-5.0,"rot":2.0},kick)
			else:
				_add(pose, {"nl_h":7.0,"fl_h":-6.0,"rot":2.5},kick)
			if fight > 0.0 and type == "aperta":
				# O braço de uma chave fica retido. Nas estrangulações
				# as duas mãos trabalham sozinhas para liberar o pescoço.
				var effort := sin(PI*float(_act.p))*fight
				if leg_lock:
					_add(pose,{"head":-9.0,"tw":14.0,"torso":11.0,"fa_e":-12.0},effort)
				elif technique in ["kimura","americana","chave_braco","omoplata"]:
					_add(pose,{"tw":-13.0,"spine":7.0,"head":-8.0,"fl_k":14.0},effort)
				else:
					var hf := sin(_time * 7.0 + 0.8)
					_add(pose, {"na_s":22.0*hf,"na_e":-18.0*hf,"fa_s":-16.0*hf,"head":6.0*sin(_time*5.0)},fight)
		if role == dfn and limp > 0.0:
			# Apagou: cabeça cai, braços e pernas largados.
			_add(pose, {"head": 18.0 * limp, "na_e": -30.0 * limp, "fa_e": -30.0 * limp, "na_s": -25.0 * limp, "fa_s": -25.0 * limp}, 1.0)
		if release > 0.0:
			var resting: Dictionary = poses[i]
			var relaxed := pose.duplicate()
			for key: String in pose:
				relaxed[key] = lerpf(float(pose[key]), float(resting.get(key, 0.0)), release)
			for key: String in resting:
				if not relaxed.has(key):
					relaxed[key] = float(resting[key]) * release
			pose = relaxed
		poses[i] = pose
	if release > 0.92:
		return
	_grabs = (ev["grab"] as Array).duplicate()
	_release_strength = 1.0 - smoothstep(0.02, 0.46, release)
	var tap: Array = ev["tap"]
	if tapping and tap.size() >= 5:
		var keep: Array = []
		for gr: Array in _grabs:
			if not (String(gr[0]) == dfn and String(gr[1]) == String(tap[0])):
				keep.append(gr)
		keep.append([dfn, tap[0], tap[1], tap[2], tap[3], float(tap[4]) + _tap_distance(_end_t), 1.0, 0.0])
		_grabs = keep
	_grab_who = {"T": rigs[tp], "B": rigs[bt]}
	_grab_e = e
	_grab_p = p
	_sup = {"who": _grab_who, "on": ev["on"], "lean": ev["lean"]}
	_sup_live = true
	for st: Array in ev["draw"]:
		_sub_draw.append([idx[String(st[0])], int(st[1])])


# --- Posições de base ----------------------------------------------------------------------

func _base(s: Dictionary) -> Array:
	var r0: Rig2D = rigs[0]
	var r1: Rig2D = rigs[1]
	var dirs := [1.0, -1.0]
	var poses := [r0.stance(), r1.stance()]
	var pxs := [0.0, 0.0]
	var pos := String(s["pos"])
	if _ended:
		return _end_pose(s)
	var ip := _intro_p()
	if ip >= 0.0:
		return _intro_base(ip)
	if _corner_on():
		return _corner_base()
	_seated = [0.0, 0.0]
	if _between:
		for i in 2:
			poses[i] = _relaxed(rigs[i])
		_cx = lerpf(_cx, 0.0, 0.03)
		return [poses, [_cx - 5.5, _cx + 5.5], dirs]
	if pos == "chao":
		return _ground_base(s)
	var gap := _idle_gap(int(s["dist"]))
	var manual: bool = direct_side() >= 0 and _direct.pos == pos
	if manual and pos == "solto":
		gap = _range_gap(float(_direct.range))
	if pos == "solto" and _fgt.size() == 2:
		var span := float(_fgt[0].reach_cm + _fgt[1].reach_cm) * 0.5
		gap += clampf((span - 181.0) * 0.016, -0.33, 0.40)
		if not manual:
			gap += _duel.offset.x * (1.0 - _eng)
	if pos == "clinch":
		# Clinch de verdade (1.52.1): quadris afastados e peitos encostados, como um "A" visto de lado.
		# Antes os dois ficavam a 2 U um do outro e inclinados 30 graus, e os troncos e as cabeças se
		# atravessavam. As cabeças ficam desencontradas: uma enfiada no peito/queixo do outro, a
		# outra mais alta olhando por cima do ombro, e trocam de lugar na briga pela posição. Na
		# grade quem empurra é que fica com a cabeça baixa.
		gap = 3.05
		var breath := sin(_time * 1.7)
		var low := smoothstep(-0.35, 0.35, sin(_time * 0.32 + 0.7))
		if bool(s.get("cage", false)):
			low = 1.0 if _cage_side > 0.0 else 0.0
		elif _tie_owner >= 0 and _plum < 0:
			# Quem tranca a cintura encaixa a cabeça no peito. Quem segura a nuca fica por cima.
			var under := _tie_owner if _grip != "nuca" else 1 - _tie_owner
			low = lerpf(low, 1.0 if under == 0 else 0.0, 0.85)
		var locked := _plum < 0 and _tie_owner >= 0 and _grip in ["cintura", "grade"]
		if locked:
			# Tranca de verdade: quadril no quadril e peito no peito.
			gap = 2.5
			if s.cage and _grip == "grade":
				gap -= 0.30 * _wall_load(rigs[1-_tie_owner])
		for i in 2:
			var p: Dictionary = poses[i]
			var down := low if i == 0 else 1.0 - low
			p.merge({"crouch": 0.3, "torso": (15.0 if locked else 22.0) + breath * 2.0, "head": 8.0, "na_s": 47.0, "na_e": 96.0, "fa_s": 38.0, "fa_e": 104.0}, true)
			if _plum < 0:
				# Cabeça baixa: tronco mais deitado, testa no peito do outro. Cabeça alta: tronco
				# mais em pé, o queixo por cima do ombro.
				p["torso"] = float(p["torso"]) + lerpf(-5.0, 9.0, down)
				p["head"] = float(p["head"]) + lerpf(-8.0, 20.0, down)
				p["crouch"] = float(p["crouch"]) + 0.08 * down
			if _plum == i:
				# Quem segura a nuca fica um pouco mais alto, mas debruçado, puxando a cabeça para baixo.
				p.merge({"na_s": 70.0, "na_e": 24.0, "fa_s": 68.0, "fa_e": 28.0, "torso": 18.0, "head": 14.0, "crouch": 0.24}, true)
			elif _plum == 1 - i:
				# Quem está preso: cabeça baixa, quadril para trás, as mãos empurrando o peito/bíceps.
				p.merge({"torso": 40.0, "head": 26.0, "crouch": 0.38, "na_s": 62.0, "na_e": 64.0, "fa_s": 58.0, "fa_e": 70.0}, true)
			elif _plum < 0 and (rigs[i] as Rig2D).family() in ["wrestler", "greco", "sambo", "sumo"]:
				# Base mais baixa e o quadril para trás.
				p["crouch"] = float(p["crouch"]) + 0.1
				p["torso"] = float(p["torso"]) + 6.0
			if _tie_owner >= 0:
				var edge := _tie_edge if i == _tie_owner else -_tie_edge
				var push := edge * (0.75 + 0.25 * cos(_time * 3.4))
				_add(p, {"crouch": 0.13, "x": 0.09, "tw": 11.0, "head": -7.0, "torso": 4.0}, push)
				if _grip == "grade" and i != _tie_owner:
					_add(p, {"nl_h": 9.0, "fl_h": -7.0, "torso": -6.0}, 0.55 + 0.4 * _tie_edge)
			if _plum < 0:
				if _tie_owner >= 0:
					var driving := _tie_owner == i
					p["torso"] = float(p.get("torso", 0.0)) + (7.0 if driving else -4.0)
					p["crouch"] = float(p.get("crouch", 0.0)) + (0.13 if driving else 0.02)
					p["tw"] = float(p.get("tw", 0.0)) + (14.0 if driving else -10.0)
				var rig: Rig2D = rigs[i]
				var inside := _inside_arm(i)
				var counter := _inside_arm(1 - i)
				var rear := rig.rear() + "a"
				var lead := rig.lead() + "l"
				var base := rig.rear() + "l"
				# O calcanhar de trás sobe enquanto a testa protege
				# o lado que abre. A sola da frente recebe a tração.
				_add(p, {rear+"_s": -32.0, rear+"_e": 37.0, "torso": -7.0, "head": -9.0,
					"tw": -17.0, "crouch": 0.13, "x": -0.16, base+"_pivot": 0.81}, inside.x)
				_add(p, {rear+"_s": 23.0, rear+"_e": -33.0, "head": 11.0, "tw": 19.0,
					"torso": 5.0, lead+"_h": 12.0, lead+"_k": 17.0, "x": 0.14}, inside.y)
				_add(p, {"tw": 23.0, "torso": -8.0, "crouch": -0.14, "x": -0.1,
					lead+"_pivot": 0.63, base+"_h": -5.0, base+"_k": 7.0}, inside.z)
				_add(p, {"head": -8.0, "spine": -6.0, "x": -0.12, "tw": -14.0,
					"crouch": 0.13, base+"_pivot": 0.59}, counter.y)
				_add(p, {"head": 9.0, "torso": 7.0, "tw": -15.0, "rib": -0.35,
					"crouch": 0.11, lead+"_k": 15.0}, counter.z)
			# A pressão alterna de lado. O outro corpo cede com atraso e o cotovelo
			# perde altura com a fadiga, antes de prender as mãos nos alvos do clinch.
			if i == direct_side() and _direct_brace.x > 0.0:
				# No clinch bastam quadril para trás e ombros pesados,
				# preservando a distância para a pegada que o motor escolheu.
				var owner := int(_direct.get("tie_owner", _tie_owner))
				var load := 0.72 if owner == i or bool(s.get("cage", false)) else 1.0
				_add(p, {"x": -0.24, "crouch": 0.28, "torso": 6.0, "head": -6.0,
					"nl_k": 9.0, "fl_k": 9.0}, load * _direct_brace.x)
			var grip_fatigue := float(_forearms[i])
			var pulls := _tie_owner == i
			var pace := 4.8 if _grip == "nuca" else (2.65 if _grip == "grade" else 3.6)
			var tug := (0.5 - 0.5 * cos(_time * pace - (0.0 if pulls else 0.56))) * (1.0 - grip_fatigue * 0.6)
			if _tie_owner >= 0:
				_add(p, {"tw": -6.0, "crouch": 0.055, "torso": -4.0, "na_e": 7.0}, tug * (1.0 if pulls else -0.68))
			_add(p, {"na_s": -9.0, "fa_s": -13.0, "head": 5.0, "crouch": 0.08}, grip_fatigue)
		if _plum >= 0:
			gap = 2.85
		var pinned := _pin_to_wall(poses, s)
		if pinned > 0.0:
			gap = lerpf(gap, PIN_GAP, pinned)
		# Cabeça baixa na altura do pescoço do outro (o preso no clinch tailandês, quem empurra na
		# grade): o centro dela fica meia cabeça à frente do peito do outro. Antes, no clinch
		# tailandês, ela entrava no pescoço de quem segurava e sumia atrás do peito dele.
		for i in 2:
			var ri: Rig2D = rigs[i]
			var ro: Rig2D = rigs[1 - i]
			var ji := ri.joints_for(poses[i])
			var jo := ro.joints_for(poses[1 - i])
			var head_f := (ji["head"] as Vector2).x * ri.dir + float((poses[i] as Dictionary).get("x", 0.0))
			var neck_f := (jo["neck"] as Vector2).x * ro.dir + float((poses[1 - i] as Dictionary).get("x", 0.0))
			var low_w := smoothstep(-0.6, -0.2, (ji["head"] as Vector2).y - (jo["neck"] as Vector2).y)
			if spatial_view:
				# Em volume a cabeça passa ao lado do pescoço do outro (`close_contact_3d.gd`), sem abrir os quadris.
				low_w *= 1.0 - 0.9 * pinned
			gap = maxf(gap, lerpf(gap, head_f + neck_f + 0.5, low_w))
	elif not manual:
		gap += sin(_time * 0.9) * 0.25
		# Quem caça encurta: o balançado não consegue manter a distância.
		gap -= 1.1 * smoothstep(0.25, 0.7, maxf(float(rock[0]), float(rock[1])))
	var target_cx := sin(_time * 0.17) * 3.0 + (float(r0.manner["press"]) - float(r1.manner["press"])) * 3.2
	if s.has("space"):
		target_cx = float(s["space"]) * (bounds - 4.5)
		if _follow_floor and _direct.has("floor_a"):
			# Meia quadra em metros, sem acelerar o passo em arenas
			# maiores. Na periferia transferir a pressão ao painel real.
			var axis := Vector2.from_angle(_direct.floor_turn.x)
			var mid: Vector2 = (_direct.floor_a + _direct.floor_b) * 0.5
			var natural := mid.dot(axis) * ARENA / 3.55
			target_cx = lerpf(natural, target_cx, smoothstep(0.26, 0.80, absf(float(s.space))))
		# Perto do meio o motor quase não mexe na dupla. O passeio do palco
		# leva os dois pelo octógono e some quando o motor já está na grade.
		target_cx += _roam * (1.0 - smoothstep(0.30, 0.70, absf(float(s["space"]))))
		if s.get("move", "") == "circular" and not manual:
			target_cx += _arc_depth * 0.64 + _angle_advantage * 0.35
	if pos == "solto" and not manual:
		target_cx += _duel.offset.y
	if bool(s["cage"]):
		# Costas de quem é empurrado encostadas na tela da grade (que cede um pouco).
		# Em pé o pé de trás precisa de espaço. Com a pegada fechada a base
		# encurta e as costas chegam até o acolchoado.
		var heel_room := 1.64 if pos == "solto" else 0.45
		if pos == "solto" and not ring:
			# No octógono o painel lateral se aproxima durante a
			# circulação. Sai um pouco da grade para contornar o canto.
			heel_room += 0.60 * absf(_arc_depth) * (1.0 - _eng)
		target_cx = _cage_side * (bounds - heel_room - gap * 0.5)
	# Com o pé plantado, não arrastar os dois atletas para outra
	# região da lona. A dupla retoma a circulação após o contato.
	if pos == "solto" and s.has("space") and _act.get("type") == "golpe":
		var contact_at := _contact_time(String(_act.b.get("k", "")))
		if spatial_view and not boxing and replay.is_empty() and not AppSettings.reduce_motion and not _act.has("rooted"):
			# Quem vinha atravessando a lona para no lugar quando o golpe sai. A dupla ainda devia o resto do caminho, e os
			# dois andavam um metro com a perna no ar.
			_act.rooted = true
			var owed := (float(rigs[0].px) + float(rigs[1].px)) * 0.5 - _cx
			_cx += owed - clampf(owed, -0.8, 0.8)
		target_cx = lerpf(_cx, target_cx, smoothstep(contact_at, contact_at + 0.23, float(_act.p)))
	_cx = lerpf(_cx, target_cx, _center_mix)
	pxs = [_cx - gap * 0.5, _cx + gap * 0.5]
	if pos == "solto":
		# 1.52.0: passos de quem mede a distância (cada um no seu tempo, entrando e saindo) e a
		# entrada para a troca: quem ataca cobre quase toda a distância até o golpe; o outro vem um
		# pouco ao encontro. Depois da troca os dois voltam a medir (a saída).
		var idle_k := 1.0 - _eng
		var near := _arrived()
		# 3.47: o passo de medir distância fica onde estava quando o lance
		# começa. O golpe planeja o alcance a partir dali e o alvo não
		# continua andando no meio do chute.
		var free_steps: bool = _act.is_empty() or String(_act.get("type", "")) in ["move", "pausa", "estudo"]
		for i in 2:
			if manual:
				_fw_hold[i] = 0.0
			elif free_steps:
				_fw_hold[i] = _footwork_offset(i)
			pxs[i] = float(pxs[i]) + float(dirs[i]) * float(_fw_hold[i]) * idle_k * near
		if _eng > 0.001:
			var a := clampi(_eng_side, 0, 1)
			var shrink := (absf(float(pxs[1]) - float(pxs[0])) - _eng_gap) * smoothstep(0.0, 1.0, _eng)
			var covered := _eng_share if shrink > 0.0 else 0.8
			pxs[a] = float(pxs[a]) + float(dirs[a]) * shrink * covered
			pxs[1 - a] = float(pxs[1 - a]) + float(dirs[1 - a]) * shrink * (1.0 - covered)
		# Reposiciona a dupla sem alterar o alcance do golpe.
		var shift := maxf(0.0, -bounds + 1.58 - float(pxs[0])) - maxf(0.0, float(pxs[1]) - bounds + 1.58)
		pxs[0] += shift
		pxs[1] += shift
	return [poses, pxs, dirs]


## Passo de quem mede a distância, em U (positivo = para a frente): cada escola no seu jeito (o
## boxeador quica para dentro e para fora, karateca e taekwondista dão o bote de longe, o tailandês
## anda para a frente devagar). Muda de lugar num passo curto e espera; cansado, mexe menos.
## Luta jogada na grade: quem está preso sai de lado e a dupla abre no mesmo sentido (`cage_work.gd`).
func _advance_fence(dt: float) -> void:
	var fence: Dictionary = _direct.get("wall", {}) if String(st.pos) == "clinch" else {}
	var opened := 0.0
	if not fence.is_empty() and spatial_view and not AppSettings.reduce_motion:
		opened = float(fence.slide) * TIE_TURN * (1.0 if int(fence.by) == 1 else -1.0)
	_tie_turn = lerpf(_tie_turn, opened, 1.0 - exp(-5.0 * dt))


## Passeio da dupla pelo octógono. Cada trecho dura de 1,6 a 3,6 s: quem
## pressiona (o `mover` do motor) empurra o outro alguns passos para trás;
## às vezes quem recua devolve a pressão ou a dupla volta para o meio,
## contornando. Sem sorteio do palco (o replay e a luta ficam iguais).
func _advance_roam(dt: float, standing: bool) -> void:
	if rigs.size() != 2:
		return
	if _drives_clinch():
		_drive_clinch(dt)
		return
	_tie_turn = lerpf(_tie_turn, 0.0, 1.0 - exp(-3.0 * dt))
	if not standing or AppSettings.reduce_motion:
		_roam_v = lerpf(_roam_v, 0.0, 1.0 - exp(-6.0 * dt))
		_roam += _roam_v * dt
		return
	var free := 1.0 - smoothstep(0.0, 0.7, _eng)
	_roam_left -= dt * free
	var reach := bounds - 7.2
	if _roam_left <= 0.0:
		_roam_n += 1
		var h := _hash01(_roam_n, 7)
		var size := _hash01(_roam_n, 11)
		var presser := clampi(int(st.get("mover", 0)), 0, 1)
		var push := float((rigs[presser] as Rig2D).dir)
		var press := float((rigs[presser] as Rig2D).manner.get("press", 0.5))
		if h < 0.50 + 0.18 * press:
			_roam_goal = _roam + push * lerpf(1.6, 4.2, size)
		elif h < 0.78:
			_roam_goal = _roam * lerpf(0.1, 0.5, size)
		else:
			_roam_goal = _roam - push * lerpf(1.2, 3.0, size)
		# Encostando no limite, quem recua sai pela lateral e a dupla volta.
		if absf(_roam_goal) > reach:
			_roam_goal = signf(_roam_goal) * reach * lerpf(0.25, 0.6, size)
		_roam_left = lerpf(1.6, 3.6, _hash01(_roam_n, 13)) * (0.72 if spatial_view and not boxing else 1.0)
	var tired := 0.5 * (clampf(1.0 - float(stamina[0]), 0.0, 1.0) + clampf(1.0 - float(stamina[1]), 0.0, 1.0))
	var top := ((2.1 if spatial_view and not boxing else 1.35) - 0.55 * tired) * free
	var want := clampf((_roam_goal - _roam) * 2.4, -top, top) * _arrived()
	_roam_v = lerpf(_roam_v, want, 1.0 - exp(-3.2 * dt))
	_roam = clampf(_roam + _roam_v * dt, -reach, reach)


## Giro e saída lateral da linha da luta neste quadro, ao vivo ou na fita.
func venue_turn() -> Vector2:
	return _mat_tape if in_replay() and _mat_tape.is_finite() else mat_turn


## Um ponto da lona, visto da linha da luta, depois que ela passou de `from` para `to`. `x` e `y` são o plano do piso.
static func on_mat(at: Vector3, from: Vector2, to: Vector2) -> Vector3:
	var out := (at + Vector3(0, 0, from.y)).rotated(Vector3.UP, from.x - to.x)
	out.z -= to.y
	return out


## Quantos segundos o soco se prepara antes de o lance andar. Ele nasce no pé e passa pela bacia e pelo ombro: da guarda ao alvo são
## uns dois décimos e meio. Na combinação ele já sai do soco anterior, e depois de um chute a perna primeiro desce.
static func punch_wind(k: String, chained: bool, kicked: bool, seconds: float) -> float:
	if chained and not kicked:
		return 0.0
	var hurry := 0.25 if k.begins_with("jab") else (0.34 if k.begins_with("overhand") else 0.30)
	return maxf(0.0, (0.28 if chained else hurry) - _contact_time(k) * seconds)


## O golpe levou o corpo do atleta `i` `step` para o lado no eixo da dupla, e não para onde o palco contava. O palco passa a contar
## com ele ali, e a volta à distância sai dos próprios passos dele.
func stand_at(i: int, step: float) -> void:
	if step == 0.0 or not step == step:
		return
	_shoved[i] += step


## Vale a partir do quadro seguinte: o que já foi desenhado, e pode estar sendo gravado, fica com o lugar em que foi desenhado.
var _shoved := PackedFloat64Array([0.0, 0.0])


func _take_shoves() -> void:
	for i in 2:
		if _shoved[i] != 0.0 and replay.is_empty():
			(rigs[i] as Rig2D).px += _shoved[i]
			_push[i] = clampf(float(_push[i]) + _shoved[i], -2.2, 2.2)
		_shoved[i] = 0.0


## Volta ao eixo da transmissão num corte: a dupla fica onde está e o octógono é que troca de lado.
func mat_home() -> void:
	mat_cuts += 1
	mat_turn = Vector2.ZERO
	_circle_v = Vector2.ZERO
	_circle_goal = Vector2.ZERO
	_circle_left = 0.0


## Quem circula e para que lado. Cada trecho dura de 1,2 a 3,4 s: um dos dois contorna o outro, que fica no meio e gira no
## lugar; às vezes param, às vezes o que corta o caminho inverte a volta. Perto da grade a linha se alinha com o painel,
## porque é contra ele que o palco encosta as costas. Sem sorteio do palco: a fita e a luta ficam iguais.
func _advance_circle(dt: float, standing: bool) -> void:
	if not spatial_view or ring or boxing or _ended or _between or dt <= 0.0 or not _live_cam():
		_circle_v = Vector2.ZERO
		return
	# No controle o motor já conhece o plano da luta. A câmera acompanha
	# o eixo entre atletas sem acrescentar uma segunda órbita aleatória.
	if direct_side() >= 0 and _direct.has("floor_turn"):
		if not _follow_floor:
			_circle_v = Vector2.ZERO
			return
		# As amostras chegam a 30 Hz. Entre elas a câmera continua em
		# movimento, inclusive ao cruzar +PI/-PI ou ao soltar o controle.
		var plane: Vector2 = _direct.floor_turn
		var previous := mat_turn
		var error := angle_difference(-plane.x, previous.x)
		var yaw := _damped(error, _circle_v.x, 14.0, 1.0, dt)
		var sidestep := clampf(plane.y * ARENA / 3.55, -CIRCLE_SIDE, CIRCLE_SIDE)
		var along := _damped(previous.y - sidestep, _circle_v.y, 14.0, 1.0, dt)
		_circle_v = Vector2(clampf(yaw.y, -2.25, 2.25), clampf(along.y, -5.0, 5.0))
		var swing_step := clampf(yaw.x - error, -2.25 * dt, 2.25 * dt)
		mat_turn = Vector2(wrapf(previous.x + swing_step, -PI, PI), move_toward(previous.y, sidestep + along.x, 5.0 * dt))
		if mat_turn != previous:
			_stains_follow(previous, mat_turn)
		return
	var open := standing and not mat_busy and not AppSettings.reduce_motion and String(_act.get("type", "")) in ["", "move", "estudo", "pausa", "golpe", "finta"]
	var free := (1.0 - smoothstep(0.05, 0.75, _eng)) * (1.0 - smoothstep(0.15, 0.5, maxf(float(rock[0]), float(rock[1]))))
	var wall := 1.0 if bool(st.cage) else smoothstep(0.50, 0.80, absf(float(st.get("space", 0.0))))
	_circle_left -= dt * lerpf(0.25, 1.0, free)
	if _circle_left <= 0.0:
		_circle_n += 1
		var mover := clampi(int(st.get("mover", 0)), 0, 1)
		var move := String(st.get("move", "circular"))
		# Quem recua sai pelo lado; quem corta o caminho anda menos e no meio.
		var who := 1 - mover if _hash01(_circle_n, 211) < Movimento.roda(rigs[1 - mover], rigs[mover]) else mover
		var still := _hash01(_circle_n, 223) < (0.08 if move == "circular" else 0.20)
		var way := signf(_circle_goal.x) if _circle_goal.x != 0.0 else (1.0 if _hash01(_circle_n, 227) < 0.5 else -1.0)
		if _hash01(_circle_n, 229) < (0.55 if move == "cortar" else 0.30):
			way = -way
		way = Movimento.lado(rigs[who], way, _hash01(_circle_n, 251))
		var size := _hash01(_circle_n, 233)
		var legs := clampf(float(_duel.mobility[who]), 0.4, 1.05) * (1.0 - 0.45 * float(_strain[who]))
		_circle_goal = Vector2(0.0 if still else way * lerpf(CIRCLE.x, CIRCLE.y, size) * legs * (rigs[who] as Rig2D).style_motion.gait.w * Movimento.ritmo_da_roda(rigs[who]), lerpf(-0.9, 0.9, _hash01(_circle_n, 239)))
		_circle_pivot = float((rigs[1 - who] as Rig2D).px)
		_circle_left = lerpf(1.2, 3.4, _hash01(_circle_n, 241))
	var goal := _circle_goal * free * (1.0 - 0.9 * wall) * _arrived() if open else Vector2.ZERO
	# Encostado: o painel de trás fica de frente para quem empurra, e a dupla no meio dele.
	var panels := 24.0 if _circle else float(cage_sides)
	var off := wrapf(mat_turn.x, -PI / panels, PI / panels)
	if wall > 0.0 and String(st.pos) != "chao":
		goal.x += clampf(-off * 3.0, -0.75, 0.75) * wall
		goal.y += clampf(-mat_turn.y * 1.2, -1.6, 1.6) * wall
	if absf(mat_turn.y) > CIRCLE_SIDE * 0.6 and signf(goal.y) == signf(mat_turn.y):
		goal.y = -goal.y
	if mat_busy or String(_act.get("type", "")) in ["levanta", "kd"]:
		# Alguém na lona ou se levantando dela: o chão não gira embaixo de quem está deitado nele.
		goal = Vector2.ZERO
	_circle_v = _circle_v.lerp(goal, 1.0 - exp(-(3.4 if open else 9.0) * dt))
	if _circle_v.length_squared() < 0.000004:
		return
	var was := mat_turn
	var swing := _circle_v.x * dt
	mat_turn = Vector2(wrapf(was.x + swing, -PI, PI), clampf(was.y + _circle_pivot * sin(swing) + _circle_v.y * dt, -CIRCLE_SIDE, CIRCLE_SIDE))
	_stains_follow(was, mat_turn)


## O sangue na lona fica onde caiu.
func _stains_follow(from: Vector2, to: Vector2) -> void:
	var turn := from.x - to.x
	for m: Dictionary in stains:
		var at := on_mat(Vector3(float(m.x), 0.0, -float(m.get("depth", 0.0))), from, to)
		m.x = at.x
		m.depth = -at.z
		for key: String in ["sole", "pull"]:
			if m.has(key):
				m[key] = (m[key] as Vector2).rotated(turn)
		var flow := Vector2(float(m.get("speed", 0.0)), float(m.get("cross", 0.0))).rotated(turn)
		m.speed = flow.x
		m.cross = flow.y
	for k in _canvas_pads.size():
		if _canvas_pads[k].is_finite():
			var pad := on_mat(Vector3(_canvas_pads[k].x, 0.0, -_canvas_pads[k].y), from, to)
			_canvas_pads[k] = Vector2(pad.x, -pad.z)


## Agarrados no meio do octógono, os dois brigam por espaço andando: quem controla empurra em arrancos no mesmo
## ciclo da pegada, o outro devolve de vez em quando, e a dupla roda em torno do próprio eixo.
func _drives_clinch() -> bool:
	return spatial_view and not boxing and not AppSettings.reduce_motion and _live_cam() and direct_side() < 0 \
		and String(st.pos) == "clinch" and not bool(st.get("cage", false)) and String(_act.get("type", "")) in ["", "pausa", "move", "estudo"]


func _drive_clinch(dt: float) -> void:
	var owner := _plum if _plum >= 0 else maxi(0, _tie_owner)
	_roam_left -= dt
	if _roam_left <= 0.0:
		_roam_n += 1
		_roam_left = lerpf(1.5, 3.1, _hash01(_roam_n, 53))
		_tie_push = 1.0 if _hash01(_roam_n, 59) < 0.68 else -0.8
		_tie_goal = (0.45 + 0.55 * _hash01(_roam_n, 61)) * (1.0 if _hash01(_roam_n, 67) < 0.5 else -1.0) * TIE_TURN
	var tired := maxf(float(_strain[0]), float(_strain[1]))
	var cycle := _tie_cycle(_time, "nuca" if _plum >= 0 else _grip, false, tired)
	var reach := bounds - 7.2
	var want := float((rigs[owner] as Rig2D).dir) * _tie_push * (0.35 + 4.0 * cycle.y) * (1.0 - 0.5 * tired)
	if absf(_roam) > reach and signf(want) == signf(_roam):
		want = 0.0
	_roam_v = lerpf(_roam_v, want, 1.0 - exp(-7.0 * dt))
	_roam += _roam_v * dt
	_tie_turn = lerpf(_tie_turn, _tie_goal, 1.0 - exp(-1.5 * dt * (0.4 + 1.2 * cycle.z)))


## Entra e sai: um dos dois avança num passo só com uma ameaça de mão ou de nível, o outro cede e os dois voltam a se
## medir. Também há a volta para fora, quando quem está sob pressão reabre a distância. A agenda sai do relógio da
## luta e do jeito de cada um, sem consumir o sorteio do motor, e o golpe de verdade manda parar.
func _advance_dart(dt: float, measuring: bool) -> void:
	if not spatial_view or boxing or AppSettings.reduce_motion or direct_side() >= 0 or not measuring or String(st.pos) != "solto":
		_dart = {}
		_dart_wait = maxf(_dart_wait, 0.35)
		return
	if not _dart.is_empty():
		_dart.t = float(_dart.t) + dt
		if _eng > 0.25 or float(_dart.t) >= DART_S:
			_dart = {}
		return
	_dart_wait -= dt * (1.0 - smoothstep(0.0, 0.3, _eng))
	if _dart_wait > 0.0:
		return
	_dart_n += 1
	var tired := 0.5 * (float(_strain[0]) + float(_strain[1]))
	var bias := clampf(0.5 + 0.24 * (float(rigs[0].manner.press) - float(rigs[1].manner.press)) + 0.20 * _duel.pressure, 0.15, 0.85)
	var who := 0 if _hash01(_dart_n, 37) < Movimento.ida_e_volta(rigs[0], rigs[1], 0, Vector4(1.0, bias, 0.0, 0.0)).y else 1
	# Quem vai e volta mais vezes, quem sai em vez de entrar e quem ameaça a queda: o jeito de cada um (4.63).
	var own := Movimento.ida_e_volta(rigs[0], rigs[1], who, Vector4(1.0, bias, 0.24, 0.55 if (rigs[who] as Rig2D).family() in GRAPPLER_FAMS else 0.16))
	_dart_wait = lerpf(DART_GAP.x, DART_GAP.y, _hash01(_dart_n, 31)) * (1.0 + 0.7 * tired) * own.x
	if maxf(float(rock[0]), float(rock[1])) > 0.15:
		return
	var r: Rig2D = rigs[who]
	var out := _hash01(_dart_n, 41) < own.z and not bool(st.cage)
	var low := _hash01(_dart_n, 43) < own.w
	var size: float = lerpf(0.8, 1.35, _hash01(_dart_n, 47)) * [1.12, 1.0, 0.45][clampi(int(st.get("dist", 1)), 0, 2)] * clampf(float(_duel.mobility[who]), 0.4, 1.05)
	_dart = {"side": who, "t": 0.0, "out": out, "low": low, "size": size, "roll": _hash01(_dart_n, 53)}


## Troca de base na luta assistida (4.63): quem alterna de verdade alterna solto e fora da distância, no ritmo dele
## (`Movimento.ate_trocar`). Os pés ficam onde estão: muda qual deles é o da frente, e o passo seguinte arruma a base
## (`CaptureLayer._stand`), como na troca de quem joga.
func _advance_switch(dt: float, measuring: bool) -> void:
	if boxing or ring or archive_clip or not spatial_view or direct_side() >= 0 or not _live_cam():
		return
	var calm: bool = measuring and not AppSettings.reduce_motion and _dart.is_empty() and _eng < 0.10 and maxf(float(rock[0]), float(rock[1])) < 0.10
	for i in 2:
		var r: Rig2D = rigs[i]
		var salt := 261 + i + absi((_fgt[1 - i] as Fighter).face_seed) % 997
		if _switch_n[i] == 0:
			_switch_n[i] = 1
			_switch_wait[i] = Movimento.ate_trocar(r, false, _hash01(0, salt))
		if String(st.pos) == "solto":
			_switch_wait[i] -= dt
		if calm and _switch_wait[i] <= 0.0:
			_switched[i] = not _switched[i]
			_switch_wait[i] = Movimento.ate_trocar(r, _switched[i], _hash01(_switch_n[i], salt))
			_switch_n[i] += 1
		# A repetição de um lance devolve a base daquele instante: ao vivo vale a de agora.
		r.southpaw = _southpaw(i) != spatial_view


## Quanto a ida e volta desloca o atleta, em U à frente dele.
func _dart_step(i: int) -> float:
	if _dart.is_empty():
		return 0.0
	var t := float(_dart.t)
	var size := float(_dart.size)
	if i != int(_dart.side):
		# Quem viu cede um pouco depois e recupera o chão; na saída do outro, acompanha.
		var seen := smoothstep(0.16, 0.42, t) * (1.0 - smoothstep(0.72, DART_S, t))
		return seen * size * (0.40 if _dart.out else -0.48 * (1.0 - _response.trapped[i]))
	var go := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.55, 1.35, t))
	return go * size * (-0.90 * (1.0 - _response.trapped[i]) if _dart.out else 1.0)


func _footwork_offset(i: int) -> float:
	var r: Rig2D = rigs[i]
	var amp: float = {"boxe": 0.55, "karate": 0.8, "tkd": 0.85, "kick": 0.5, "dutch": 0.3, "thai": 0.24, "kyokushin": 0.22, "capoeira": 0.55,
		"wrestler": 0.4, "greco": 0.28, "sumo": 0.15, "sambo": 0.34, "judo": 0.32, "bjj": 0.3}.get(r.family(), 0.42)
	# O mesmo relógio contínuo alimenta a passada, a finta e a reação.
	# O ritmo individual desacelera com a fadiga, sem saltar de fase.
	var t := _measure_step(i)
	var k := int(floor(t))
	var u := t - float(k)
	var a0 := _hash01(k, i) * 2.0 - 1.0
	var a1 := _hash01(k + 1, i) * 2.0 - 1.0
	var tired := clampf(1.0 - float(stamina[i]), 0.0, 1.0)
	# Primeiro se transfere o peso, então avança um pé e o de trás encurta a base.
	# Quem observa recua uma fração do passo do adversário, com atraso.
	var step := r.style_motion.step_at(u)
	var opponent: Rig2D = rigs[1 - i]
	var delay := (0.15 + 0.12 * tired) * (1.0 - 0.33 * float(r.manner.press))
	var other := _measure_step(1 - i) - delay * float(opponent.manner.tempo) * opponent.style_motion.gait.x / 1.31
	var cycle := floori(other)
	var approach := lerpf(_hash01(cycle, 1-i), _hash01(cycle + 1, 1-i), opponent.style_motion.step_at(other - cycle))
	var give := 0.0 if bool(st.cage) else (0.46 - 0.21 * float(r.manner.press)) * smoothstep(0.46, 0.95, approach)
	if not boxing and not AppSettings.reduce_motion:
		# Quando há observação do passo real, ela substitui a previsão.
		give *= 1.0 - smoothstep(0.0, 0.41, _response.guard[i].x)
	var face := 1.0 if i == 0 else -1.0
	var forward := maxf(0.0, face * _range_beat.x)
	var retreat := maxf(0.0, -face * _range_beat.y) if not bool(st.cage) else 0.0
	# A distância na diagonal considera a saída por fora, além do eixo X.
	var half_step := _duel.measure_step(i, forward, retreat, footwork_line().length(), _idle_gap(1))
	amp *= 1.0 - 0.4 * r.sting - 0.22 * r.winded
	# 3.47: o passo de medir distância é um passo de verdade (antes mal
	# tirava o pé do lugar e o quadril balançava sobre a base parada).
	amp *= r.style_motion.gait.y * 1.55
	var roaming := (lerpf(a0, a1, step) - give + half_step) * amp * (1.0 - 0.5 * tired) * (1.0 - 0.6 * r.leg_dmg)
	if roaming < 0.0:
		roaming *= 1.0 - _response.trapped[i]
	var alert := _response.guard[i]
	var room := 1.0 - 0.53 * maxf(alert.x, maxf(alert.y, alert.w))
	return (roaming * room + _response.advance[i] + _dart_step(i)) * (1.0 - smoothstep(0.1, 0.5, float(rock[i])))


func _measure_step(i: int) -> float:
	var r: Rig2D = rigs[i]
	return float(_rhythm_phase[i]) * r.style_motion.gait.x / 1.31 + float(r.manner.phase) * 0.37 + float(i) * 0.5


static func _hash01(k: int, i: int) -> float:
	return fposmod(sin(float(k) * 12.9898 + float(i) * 78.233) * 43758.5453, 1.0)


## Distância entre as cinturas fora da troca. Na luta 3D os dois se medem de mais longe, com espaço
## para entrar e sair: sem a vista lateral, a distância curta do desenho lia como abraço.
## A distância do controle é contínua, sem um salto ao cruzar a fronteira entre dois alcances. Quem
## fecha é o próprio atleta. Abaixo de zero ninguém alcança ninguém: é a zona de fora.
func _range_gap(closeness: float) -> float:
	var reach := clampf(closeness, 0.0, 2.0)
	return lerpf(_idle_gap(floori(reach)), _idle_gap(ceili(reach)), reach - floorf(reach)) + 1.30 * maxf(0.0, -closeness)


func _idle_gap(dist: int) -> float:
	var step := clampi(dist, 0, 2)
	var gap: float = GAP[step]
	if spatial_view and not boxing:
		gap += [1.02, 0.89, 0.74][step]
	return gap


## O acerto de alcance do desenho empurra o corpo inteiro alguns centímetros num quadro só. Em 3D quem
## completa o alcance é o golpe gravado: o quadril só anda o que a perna de apoio consegue empurrar.
func _carry_root(dt: float, standing: bool) -> void:
	for i in 2:
		var r: Rig2D = rigs[i]
		# Na lona, não no eixo do atleta: quem gira de costas continua no mesmo lugar.
		var want := float(r.pose.get("x", 0.0)) * r.dir
		if not spatial_view or boxing or not standing or dt <= 0.0 or AppSettings.reduce_motion or r.ko or r.pose.has("fall_mix"):
			_root[i] = Vector2(want, 0.0)
			continue
		if i == direct_side() and _direct_brace.x > 0.0:
			# A mola de pose já freou o recuo. Alimentar a mola da raiz
			# com o alvo evita amortecer o mesmo gesto duas vezes.
			var fence: bool = st.cage and signf(_cage_side) == -r.dir
			want = lerpf(want, (-0.22 if fence else -0.73) * r.dir, _direct_brace.x)
		var now: Vector2 = _root[i]
		var next := _damped(now.x - want, now.y, 17.0, 1.0, dt)
		var speed := clampf(now.y + clampf(next.y - now.y, -32.0 * dt, 32.0 * dt), -4.0, 4.0)
		now = Vector2(now.x + 0.5 * (now.y + speed) * dt, speed)
		_root[i] = now
		r.pose["x"] = now.x * r.dir


## No desenho a dupla volta para a linha da câmera no quadro em que o golpe sai. Em 3D isso seria um
## pulo de lado: o eixo caminha até lá na velocidade de quem pisa.
func _glide(target: float, dt: float) -> float:
	if dt <= 0.0:
		return _axis.x
	if not _live_cam() or _walk_on() or _loc_on() or _between or _corner_on() or AppSettings.reduce_motion:
		_axis = Vector2(target, 0.0)
		return target
	if _follow_floor:
		_axis = _glide_base(_axis, target, 5.2, dt)
		return _axis.x
	# O golpe em 3D dura mais, porque o corpo se prepara antes: a dupla se endireita no tempo dele, sem passar do que o lance pede.
	var next := _damped(_axis.x - target, _axis.y, 7.2 if _act.get("type", "") == "golpe" else 8.5, 1.0, dt)
	# Ninguém passa da linha para depois voltar: ele já chega freando o que as pernas freiam.
	var brake := sqrt(2.0 * 26.0 * absf(target - _axis.x))
	var pull := clampf(clampf(next.y, -brake, brake) - _axis.y, -34.0 * dt, 34.0 * dt)
	var speed := clampf(_axis.y + pull, -4.6, 4.6)
	_axis = Vector2(_axis.x + 0.5 * (_axis.y + speed) * dt, speed)
	return _axis.x


## O giro da câmera e a translação do quadril repartem o mesmo passo.
## Uma mola rápida absorve o intervalo entre amostras do direcional.
static func _glide_base(old: Vector2, target: float, limit: float, dt: float) -> Vector2:
	var next := _damped(old.x - target, old.y, 32.0, 1.0, dt)
	var result := move_toward(old.x, target + next.x, limit * dt)
	return Vector2(result, clampf(next.y, -limit, limit))


## Com a velocidade de agora os dois chegam à distância do golpe até o contato?
func _within_reach(speed: float) -> bool:
	var gap := absf(float(rigs[1].px) - float(rigs[0].px))
	var k := String((_act.b as Dictionary).get("k", ""))
	var left := (_contact_time(k) - float(_act.p)) * float(_act.dur) / maxf(0.2, speed)
	var closing := maxf(0.0, float(_stride_speed[0]) - float(_stride_speed[1]))
	return gap - closing * left * 0.6 <= _eng_gap + 0.30 and absf(_axis.x) < 0.75


## Deslocamento de quem entra, sai ou recebe na vista 3D: arranca, corre e freia como gente. Os
## limites vêm da captura de quem luta boxe (1,4 perna por segundo no pico, 12 pernas/s² de arranque),
## com folga para a explosão do MMA.
func _advance_burst(i: int, r: Rig2D, target: float, dt: float) -> float:
	if dt <= 0.0:
		return 0.0
	var power := clampf((1.0 - 0.22 * float(_strain[i]) - 0.20 * r.leg_dmg) / r.inertia, 0.55, 1.12)
	var velocity := float(_stride_speed[i])
	var gap := target - r.px
	var brake := 52.0 * power
	var cap := (7.6 if gap * r.dir > 0.0 else 6.6) * sqrt(power)
	var limit := minf(cap, sqrt(2.0 * brake * 0.55 * absf(gap)))
	var goal := clampf(gap * 9.0, -limit, limit)
	var accel := brake if absf(goal) < absf(velocity) or goal * velocity < 0.0 else 42.0 * power
	var next := move_toward(velocity, goal, dt * accel)
	_stride_speed[i] = next
	_brake_load[i] = Vector2(_brake_load[i]).lerp(Vector2.ZERO, 1.0 - exp(-16.0 * dt))
	return 0.5 * (velocity + next) * dt


## No 3D o soco gravado leva o ombro e o quadril junto: alcança de mais longe que o do desenho.
func _spatial_reach(k: String, zone: String) -> float:
	if not spatial_view or boxing or not CONTACT.has(k):
		return 0.0
	var filmed := Capture3D.kick_of(k, String(CONTACT[k][0]))
	if filmed != "":
		# O chute gravado leva o quadril para cima do pé de apoio: sai de mais longe para a canela chegar esticada.
		if zone in ["leg", "legs"]:
			return 0.42 if String(CONTACT[k][0]).begins_with("L") else 0.70
		return {"circular": 0.30, "frontal": 0.35, "lateral": 0.40}[filmed]
	if not String(CONTACT[k][0]).ends_with("a"):
		return 0.0
	var straight := k.begins_with("jab") or k.begins_with("direto")
	if zone != "head":
		if straight:
			return 1.02
		return 0.55 if _hit_gap(k, zone) < 3.5 else 0.10
	if straight:
		# O reto chega quase esticado: o quadril para mais longe e o braço faz o resto do caminho.
		return 0.58 if k.begins_with("jab") else 0.32
	if k.begins_with("uppercut") or k.begins_with("soco"):
		return 0.62
	if k.begins_with("gancho") or k.begins_with("cruzado"):
		return 0.44
	return 0.12


## Distância entre quadris no contato. Só o segmento que alcança o alvo
## entra na conta, e subir o golpe consome parte da projeção horizontal.
func _attack_gap(side: int, k: String, zone: String) -> float:
	var gap := _hit_gap(k, zone)
	if rigs.size() != 2:
		return gap
	var r: Rig2D = rigs[side]
	var kick := k.begins_with("chute")
	var short_arc := k.begins_with("cotovelada") or k.begins_with("joelhada")
	var leg := kick or k.begins_with("joelhada")
	var length := (r.thigh_length + r.shin_length if leg else r.upper_arm + r.forearm) * r.height_k
	var base := Rig2D.L_THIGH + Rig2D.L_SHIN if leg else Rig2D.L_UARM + Rig2D.L_FARM
	var offset := (length - base) * (0.38 if short_arc else 0.81)
	if zone == "head" and (k.begins_with("jab") or k.begins_with("direto")):
		# Nos retos, a distância vai até os nós dos dedos. Parar no
		# pulso fazia o quadril avançar por cima do pé da frente.
		gap += _glove_length(r, r.height_k, 0.65) * (0.88 if k.begins_with("jab") else 0.66)
	if zone == "head" and _fgt.size() == 2:
		var rise := maxf(0.0, float(_fgt[1 - side].height_cm - _fgt[side].height_cm) / 23.0)
		offset -= minf(0.21, rise * (0.29 if kick else 0.17))
	return gap + clampf(offset, -0.44, 0.44) + _spatial_reach(k, zone)


static func _hit_gap(k: String, z: String = "head") -> float:
	if k in ["cotovelada_corpo", "joelhada_puxada", "uppercut_circular"]:
		return HIT_GAP["perto"]
	if k == "overhand_curto":
		return HIT_GAP["perto"] + 0.49
	if k in ["chute_panturrilha_interno", "chute_baixo_resposta"]:
		return HIT_GAP["baixo"]
	if k in ["jab_corpo_passo", "direto_desvio", "gancho_gazela"]:
		return HIT_GAP["maos"] + 0.42
	if k == "cotovelada_corte":
		return HIT_GAP["perto"] + 0.62
	if k in ["uppercut_intercepta", "uppercut_curto", "joelhada_entrada", "joelhada_tras",
			"joelhada_coxa_interna", "cotovelada_cruzada", "cotovelada_subida"]:
		return HIT_GAP["perto"]
	if k in ["gancho_retorno", "gancho_interno", "uppercut_saida", "uppercut_costela", "joelhada_coxa_frente", "joelhada_lateral", "cotovelada_interna", "cotovelada_recuo", "soco_cintura", "joelhada_diagonal", "cotovelada_volta", "cruzado_corpo", "gancho_pa", "cotovelada_passo", "joelhada_longa", "gancho_costela", "uppercut_corpo", "cotovelada_horizontal", "joelhada_curta", "uppercut", "uppercut_frente", "gancho_figado", "soco_curto"]:
		return HIT_GAP["perto"]
	if k in ["gancho", "gancho_tras", "cruzado_pivo", "gancho_pivo", "gancho_ombro", "cruzado_finta"] and z == "head":
		return HIT_GAP["maos"] - 0.43
	if z == "body" and k in ["jab", "direto", "gancho", "gancho_tras", "uppercut", "overhand"]:
		# Soco no corpo: o tronco desce e vai para a frente na troca de nível, e quem apanha dobra.
		# Um pouco mais de distância para a cabeça de quem bate não afundar no peito do outro.
		return HIT_GAP["maos"] + (0.75 if k in ["direto", "gancho_tras"] else 0.45)
	if k in ["joelhada", "cotovelada", "cotovelada_ascendente", "joelhada_coxa", "cotovelada_descendente", "cotovelada_curta", "cotovelada_diagonal", "joelhada_curva", "joelhada_frente"]:
		return HIT_GAP["perto"]
	if k == "cotovelada_giratoria":
		return HIT_GAP["perto"] + 0.7
	if k in ["chute_baixo_passo", "chute_baixo_externo", "chute_panturrilha_troca", "chute_baixo_dentro", "chute_panturrilha_frente", "chute_baixo_recuo", "chute_baixo_troca", "chute_curto", "chute_baixo", "chute_panturrilha", "chute_obliquo", "chute_interno", "chute_lateral_perna", "chute_baixo_frente"]:
		return HIT_GAP["baixo"]
	if k in ["joelhada_voadora", "superman"]:
		return HIT_GAP["maos"] + 0.35
	if k in KICKS or k in SPIN_KICKS:
		return HIT_GAP["chute"]
	# O direto e o cruzado de trás giram o ombro de trás para a frente: alcançam mais que o jab e,
	# da distância do jab, chegavam com o braço dobrado e a cabeça em cima do outro.
	if k in ["direto_passo", "direto_troca", "direto_plexo", "direto_corpo"]:
		return HIT_GAP["maos"] + 0.72
	if k in ["direto", "direto_esquiva", "overhand_passo"]:
		return HIT_GAP["maos"] + 0.42
	if k == "backfist":
		return HIT_GAP["maos"] + 0.2
	return HIT_GAP["maos"]


## Intervalo: cada um anda até o seu canto, senta no banquinho e respira fundo (mais fundo quanto
## mais cansado), com os antebraços nas coxas.
func _corner_base() -> Array:
	var poses := [{}, {}]
	var pxs := [0.0, 0.0]
	var dirs := [1.0, -1.0]
	for i in 2:
		var r: Rig2D = rigs[i]
		var sgn := -1.0 if i == 0 else 1.0
		var seat := sgn * (bounds - 2.4)
		var far := absf(r.px - seat)
		var down := 1.0 - smoothstep(0.2, 1.3, far)
		var tired := clampf(1.0 - float(stamina[i]), 0.0, 1.0)
		var breath := sin(_time * (2.6 + 2.2 * tired) + float(i))
		var sit := {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 0.0, "rot": 0.0, "torso": 12.0 + (2.0 + 4.5 * tired) * breath, "head": 8.0 + 10.0 * tired - 2.0 * breath,
			"na_s": 40.0 + 2.0 * breath, "na_e": 40.0, "fa_s": 32.0 + 2.0 * breath, "fa_e": 48.0, "nl_h": 84.0, "nl_k": 86.0, "fl_h": 76.0, "fl_k": 82.0}
		poses[i] = Rig2D.blend(_relaxed(r), sit, down)
		pxs[i] = seat
		_seated[i] = down
		# Vai de frente para o canto e vira para sentar.
		if far > 1.3:
			dirs[i] = sgn
	return [poses, pxs, dirs]


## Apresentação do round 1: cada um solta o corpo no seu canto enquanto a câmera passa por ele;
## depois os dois vêm ao centro para a encarada (testa quase na testa, queixo baixo, o árbitro
## atrás no meio), voltam um passo, tocam as luvas e armam a guarda.
func _intro_base(p: float) -> Array:
	_focus = _intro_who(p) if p < 0.44 else -1
	var loose := 1.0 - smoothstep(0.44, 0.5, p)
	# Sai devagar, anda no mesmo passo e freia: a passada gravada precisa de velocidade constante no meio.
	var walk := RingEntry._ease(clampf((p - MEET_FROM) / (MEET_TO - MEET_FROM), 0.0, 1.0), 0.18)
	var stare := smoothstep(0.56, 0.62, p) * (1.0 - smoothstep(0.78, 0.83, p))
	var back := smoothstep(0.79, 0.95 if spatial_view and not boxing else 0.87, p)
	var guard := smoothstep(0.84, 0.92, p)
	var poses := [{}, {}]
	var pxs := [0.0, 0.0]
	for i in 2:
		var r: Rig2D = rigs[i]
		var sgn := -1.0 if i == 0 else 1.0
		var ph := _time * 7.5 + float(i) * 1.9
		var hop := absf(sin(ph)) * loose
		# No canto: pulinhos na ponta do pé, mãos soltas na altura do peito e uma sombra leve.
		var warm := _relaxed(r)
		warm.merge({"y": 0.13 * hop, "crouch": 0.14 * (loose - hop), "torso": 8.0, "head": 2.0 + 6.0 * sin(_time * 2.3 + float(i)) * loose,
			"na_s": 42.0 + 6.0 * sin(ph), "na_e": 104.0 + 8.0 * sin(ph + 0.8), "fa_s": 28.0 - 6.0 * sin(ph), "fa_e": 112.0 - 8.0 * sin(ph + 0.8)}, true)
		var sb := _time * 4.6 + float(i) * 2.4
		_mix(warm, _resolve(r, -sgn, {"La_s": 92.0, "La_e": 6.0, "torso": 12.0}), pow(maxf(0.0, sin(sb)), 6.0) * 0.9 * loose)
		_mix(warm, _resolve(r, -sgn, {"Ra_s": 90.0, "Ra_e": 8.0, "tw": 40.0, "torso": 18.0}), pow(maxf(0.0, sin(sb - 1.1)), 6.0) * 0.9 * loose)
		# Encarada: peito para a frente, queixo baixo e os olhos no outro; punhos fechados na cintura,
		# o corpo balançando de leve com a respiração.
		var br := sin(_time * 2.2 + float(i) * 1.3)
		var face_off := {"crouch": 0.02, "torso": 3.0 + 1.5 * br + (4.0 if heated else 0.0), "head": 9.0 + 2.0 * sin(_time * 1.3 + float(i)) + (4.0 if heated else 0.0),
			"na_s": 6.0 + 2.0 * br, "na_e": 28.0, "fa_s": -4.0 + 2.0 * br, "fa_e": 30.0, "y": 0.0}
		_mix(warm, face_off, stare)
		var pose := Rig2D.blend(warm, r.stance(), guard)
		var entry_p := (p - float(_slot(i)) * 0.22) / 0.22
		var inspection := smoothstep(0.25, 0.31, entry_p) * (1.0 - smoothstep(0.44, 0.5, entry_p))
		_mix(pose, {"na_s": 85.0, "na_e": 8.0, "fa_s": 80.0, "fa_e": 10.0, "torso": 0.0, "y": 0.0}, inspection)
		# 1.73: chamado pelo locutor, cada um faz o gesto dele no canto (o sinal da cruz, o dedo para
		# o céu, a reverência, o wai kru do muay thai, o grito, os pulos, o tapa no peito...).
		var rk := smoothstep(0.55, 0.62, entry_p) * (1.0 - smoothstep(0.93, 1.0, entry_p)) * loose
		if rk > 0.0:
			var rt := (entry_p - 0.55) * 0.22 * INTRO_S
			var rp := _ritual_pose(String((_info[i] as Dictionary).get("ritual", "")), rt)
			# Os pulinhos do aquecimento param durante o gesto (no ritual, altura e base são dele).
			var y0 := float(pose.get("y", 0.0))
			var c0 := float(pose.get("crouch", 0.0))
			_mix(pose, rp, rk)
			pose["y"] = lerpf(y0, float(rp.get("y", y0)), rk)
			pose["crouch"] = lerpf(c0, float(rp.get("crouch", c0)), rk)
		poses[i] = pose
		var entry_x := CORNER_X if spatial_view else lerpf(bounds + 1.2, CORNER_X, smoothstep(0.0, 0.25, entry_p))
		var x := lerpf(entry_x, STARE_X_HOT if heated else STARE_X, walk)
		x = lerpf(x, GAP[1] * 0.5 + (OUT_INTRO if spatial_view and not boxing else 0.0), back)
		pxs[i] = sgn * x
	_greet.pose(self, p, poses, pxs)
	return [poses, pxs, [1.0, -1.0]]


## O gesto no canto (Signature.night → ritual), `t` segundos depois de começar. Braços em
## "na"/"fa" (o de cá e o de lá da câmera); as pernas de joelho seguem a do árbitro na contagem.
static func _ritual_pose(kind: String, t: float) -> Dictionary:
	match kind:
		"sinal_da_cruz":
			# Testa, peito, mudança de ombro e o gesto para o alto.
			var k := smoothstep(0.12, 0.38, t)
			var reach := smoothstep(0.56, 0.91, t)
			var cross := sin(PI * smoothstep(0.28, 0.64, t))
			return {"na_s": lerpf(85.0 - 45.0 * k, 158.0, reach), "na_e": 136.0 - 120.0 * reach,
				"head": 10.0 - 32.0 * reach, "torso": 6.0 - 10.0 * reach, "tw": 31.0 * cross, "y": 0.0}
		"aponta_ceu":
			var extend := smoothstep(0.08, 0.47, t)
			var follow := smoothstep(0.24, 0.69, t)
			return {"na_s": 62.0 + 100.0 * extend, "na_e": 123.0 - 109.0 * extend, "fa_s": 49.0 + 99.0 * follow,
				"fa_e": 118.0 - 100.0 * follow, "head": 3.0 - 27.0 * extend, "torso": 4.0 - 10.0 * follow, "tw": -17.0 * follow, "y": 0.0}
		"ajoelha":
			# De joelho, inclina e encosta a mão na lona; depois volta com o punho no peito.
			var touch := smoothstep(0.18, 0.51, t) * (1.0 - smoothstep(0.68, 1.02, t))
			return {"crouch": 0.0, "torso": 30.0 + 22.0 * touch, "head": 22.0 + 10.0 * touch, "nl_h": 84.0, "nl_k": 88.0, "fl_h": -6.0, "fl_k": 100.0,
				"na_s": lerpf(60.0, 18.0, touch), "na_e": lerpf(118.0, 4.0, touch), "fa_s": 22.0, "fa_e": 56.0, "y": 0.0}
		"reverencia":
			var b := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.75, 1.0, t))
			return {"torso": 4.0 + 44.0 * b, "head": 4.0 + 20.0 * b, "na_s": -2.0, "na_e": 6.0, "fa_s": -4.0, "fa_e": 8.0, "y": 0.0}
		"wai_kru":
			# De joelho, mãos juntas na frente do rosto, e a reverência até a lona.
			var bow := smoothstep(0.25, 0.55, t) * (1.0 - smoothstep(0.85, 1.05, t))
			return {"crouch": 0.0, "torso": 20.0 + 34.0 * bow, "head": 14.0 + 12.0 * bow, "nl_h": 84.0, "nl_k": 88.0, "fl_h": -6.0, "fl_k": 100.0,
				"na_s": 72.0, "na_e": 120.0, "fa_s": 70.0, "fa_e": 122.0, "y": 0.0}
		"tapa":
			var hit := sin(PI * smoothstep(0.04, 0.51, t)) + sin(PI * smoothstep(0.51, 0.93, t))
			return {"na_s": 18.0 + 42.0 * hit, "na_e": 75.0 + 63.0 * hit, "fa_s": 22.0, "fa_e": 46.0,
				"head": -10.0 + 13.0 * hit, "torso": -4.0 + 6.0 * hit, "tw": 8.0 + 22.0 * hit, "y": 0.0}
		"grito":
			# Peito estufado, punhos fechados na frente do peito tremendo, cabeça para trás.
			var roar := sin(t * 11.0)
			return {"na_s": 34.0 + 8.0 * roar, "na_e": 104.0, "fa_s": 22.0 - 6.0 * roar, "fa_e": 112.0, "torso": -10.0 + 2.0 * roar,
				"head": -24.0, "spine": -10.0, "y": 0.0}
		"pulos":
			# Pulos altos com os joelhos no peito.
			var flight := clampf((t - 0.21) / 0.53, 0.0, 1.0)
			var hop := 4.0 * flight * (1.0 - flight) if not AppSettings.reduce_motion else 0.0
			var tuck := smoothstep(0.35, 0.9, hop)
			return {"y": 0.6 * hop, "crouch": 0.25 * (1.0 - hop), "na_s": 30.0, "na_e": 100.0, "fa_s": 20.0, "fa_e": 104.0,
				"nl_h": 8.0 + 62.0 * tuck, "nl_k": 4.0 + 96.0 * tuck, "fl_h": -8.0 + 50.0 * tuck, "fl_k": 6.0 + 90.0 * tuck}
	return {}


## Encarada em andamento (a câmera fecha nos rostos).
func _staring() -> bool:
	var p := _intro_p()
	return p >= 0.58 and p <= 0.8


func _relaxed(_r: Rig2D) -> Dictionary:
	return {"crouch": 0.0, "torso": 4.0, "head": -4.0, "na_s": 12.0, "na_e": 20.0, "fa_s": -6.0, "fa_e": 18.0,
		"nl_h": 8.0, "nl_k": 4.0, "fl_h": -8.0, "fl_k": 6.0, "x": 0.0, "y": 0.0, "rot": 0.0, "sit": 0.0}


## Chão: quem está por baixo deitado de costas (rot 90, pés para o outro), quem está por cima
## ajoelhado na guarda, mais deitado na meia e no cem quilos, sentado na montada, atrás nas costas.
## As cinco posições de chão: pose de quem está por baixo (B) e por cima (T), a distância de T ao
## quadril de B (para o lado das pernas de B) e para onde T olha (1 = mesmo lado de B).
static func ground_pair(g: String) -> Dictionary:
	var base := {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 0.0, "rot": 0.0, "torso": 0.0, "head": 0.0, "lz": 0.0, "az": 0.0, "zz": 0.0, "tw": 0.0}
	var B := base.duplicate()
	var T := base.duplicate()
	var t_off := 2.0
	var tf := -1.0
	match g:
		"meia":
			B.merge({"sit": 1.0, "rot": 88.0, "head": 25.0, "na_s": 55.0, "na_e": 60.0, "fa_s": 70.0, "fa_e": 50.0, "nl_h": 35.0, "nl_k": 85.0, "fl_h": 12.0, "fl_k": 40.0}, true)
			T.merge({"torso": 74.0, "head": 20.0, "na_s": 38.0, "na_e": 35.0, "fa_s": 18.0, "fa_e": 30.0, "nl_h": 25.0, "nl_k": 110.0, "fl_h": -15.0, "fl_k": 85.0}, true)
			t_off = 1.3
			B["lz"] = 0.6
			T.merge({"lz": 0.5, "zz": 0.35}, true)
		"lateral":
			B.merge({"sit": 1.0, "rot": 90.0, "head": 20.0, "na_s": 95.0, "na_e": 60.0, "fa_s": 40.0, "fa_e": 80.0, "nl_h": 50.0, "nl_k": 95.0, "fl_h": 30.0, "fl_k": 75.0}, true)
			T.merge({"torso": 74.0, "head": 22.0, "na_s": 30.0, "na_e": 45.0, "fa_s": 12.0, "fa_e": 25.0, "nl_h": 10.0, "nl_k": 100.0, "fl_h": -30.0, "fl_k": 70.0}, true)
			t_off = 0.7
			T.merge({"lz": 0.5, "zz": 0.95}, true)
		"montada":
			B.merge({"sit": 1.0, "rot": 90.0, "head": 25.0, "na_s": 90.0, "na_e": 30.0, "fa_s": 75.0, "fa_e": 45.0, "nl_h": 45.0, "nl_k": 90.0, "fl_h": 35.0, "fl_k": 85.0}, true)
			T.merge({"sit": 1.0, "y": 0.1, "torso": 18.0, "head": 12.0, "na_s": 62.0, "na_e": 75.0, "fa_s": 38.0, "fa_e": 95.0, "nl_h": 70.0, "nl_k": 155.0, "fl_h": 62.0, "fl_k": 150.0}, true)
			t_off = -0.5
			T["lz"] = 2.0
		"costas":
			B.merge({"sit": 1.0, "rot": 0.0, "torso": -6.0, "head": 14.0, "na_s": 75.0, "na_e": 80.0, "fa_s": 65.0, "fa_e": 85.0, "nl_h": 84.0, "nl_k": 25.0, "fl_h": 78.0, "fl_k": 15.0}, true)
			T.merge({"sit": 1.0, "rot": -12.0, "torso": 10.0, "head": 28.0, "na_s": 48.0, "na_e": 75.0, "fa_s": 40.0, "fa_e": 80.0, "nl_h": 70.0, "nl_k": 45.0, "fl_h": 95.0, "fl_k": 20.0}, true)
			t_off = -1.55
			tf = 1.0
			T.merge({"lz": 1.5, "az": 0.25}, true)
		_:
			# Guarda fechada: quem está por cima ajoelha colado no quadril, mãos no peito;
			# as pernas de baixo abraçam a cintura e os pés cruzam nas costas.
			B.merge({"sit": 1.0, "rot": 90.0, "head": 30.0, "na_s": 75.0, "na_e": 70.0, "fa_s": 95.0, "fa_e": 60.0, "nl_h": 42.0, "nl_k": 48.0, "fl_h": 34.0, "fl_k": 40.0}, true)
			T.merge({"torso": 16.0, "head": 8.0, "na_s": 72.0, "na_e": 55.0, "fa_s": 62.0, "fa_e": 70.0, "nl_h": -2.0, "nl_k": 95.0, "fl_h": -12.0, "fl_k": 80.0, "lz": 0.7}, true)
			B["lz"] = 1.4
			t_off = 1.15
	return {"B": B, "T": T, "off": t_off, "tf": tf}


## Para que lado apontam as pernas de quem está por baixo. Cada um fica do seu lado do octógono;
## nas costas, quem deu as costas vira para o outro lado (quem pegou continua do lado dele, atrás).
func _ground_e(s: Dictionary) -> float:
	var e := 1.0 if clampi(int(s["top"]), 0, 1) == 1 else -1.0
	return -e if String(s["g"]) == "costas" else e


## Onde fica o quadril de quem está por baixo. Nas costas ele vai um pouco para o lado dele, para
## quem pegou as costas não precisar atravessar o octógono.
func _ground_x0(s: Dictionary) -> float:
	var e := _ground_e(s)
	return _cx + e * 2.4 if String(s["g"]) == "costas" else _cx - e * 0.8


func _ground_base(s: Dictionary) -> Array:
	var tp := clampi(int(s["top"]), 0, 1)
	var bt := 1 - tp
	var dB := _ground_e(s)
	var pair := ground_pair(String(s["g"]))
	var poses := [{}, {}]
	var pxs := [0.0, 0.0]
	var dirs := [1.0, -1.0]
	dirs[bt] = dB
	dirs[tp] = dB * float(pair["tf"])
	var target_cx := 0.0
	var follow := _center_mix if direct_side() < 0 else 0.02
	if mat_spot.is_finite() and not bool(s["cage"]):
		target_cx = mat_spot.x + dB * (-2.4 if String(s["g"]) == "costas" else 0.8)
		follow = 0.16
	if bool(s["cage"]):
		# A raspagem troca quem está por cima, não o painel do octógono.
		var wall := signf(_cx) if absf(_cx) > bounds*0.5 else _cage_side
		var room := 0.8 + 3.23*(rigs[bt] as Rig2D).height_k
		target_cx = wall * (bounds - room)
		# Reservar o espaço do tronco quando a cabeça ainda está
		# descendo. O limite final usa as juntas da pose, já animadas.
		if _act.get("type","") in ["queda","mat_return","puxa_guarda"] and _act.b.get("ok",true):
			var turn := smoothstep(0.45,0.64,float(_act.p))
			_cx = wall * minf(wall*_cx, bounds-lerpf(1.6,room,turn))
	_cx = lerpf(_cx, target_cx, follow)
	pxs[bt] = _ground_x0(s)
	pxs[tp] = pxs[bt] + dB * float(pair["off"])
	poses[bt] = pair["B"]
	poses[tp] = pair["T"]
	var key := "base_" + String(s["g"])
	if SubScenes.SCENES.has(key):
		# A posição com as pegadas: a pose fina vem da cena de base.
		var ev := SubScenes.eval(key, 1.0, String(s["g"]), false)
		for role: String in ["T", "B"]:
			var i := tp if role == "T" else bt
			var pose: Dictionary = ev[role]
			pxs[i] = pxs[bt] + dB * float(pose["px"])
			dirs[i] = dB * float(pose["f"])
			pose.erase("px")
			pose.erase("f")
			poses[i] = pose
	if not _ended and not _between and replay.is_empty():
		# Chão vivo: ninguém fica parado. Quem está em cima ajusta a postura e pesa o quadril;
		# quem está embaixo trabalha a guarda (os joelhos), levanta o quadril e mexe a cabeça.
		var t := _time
		var top_pose: Dictionary = (poses[tp] as Dictionary).duplicate()
		var bot_pose: Dictionary = (poses[bt] as Dictionary).duplicate()
		_add(top_pose, {"torso": 4.0 * sin(t * 1.3), "head": 6.0 * sin(t * 0.9 + 1.0), "y": 0.03 * sin(t * 2.1)}, 1.0)
		_add(bot_pose, {"head": 5.0 * sin(t * 1.1 + 2.0), "y": 0.03 * maxf(0.0, sin(t * 0.7)), "nl_k": 7.0 * sin(t * 1.5), "fl_k": 6.0 * sin(t * 1.2 + 1.7)}, 1.0)
		if _act.is_empty():
			_ground_work(top_pose, bot_pose, String(s["g"]), t, tp)
			if _direct_brace.y > 0.0:
				_add(top_pose, {"torso": 12.0, "head": 5.0, "y": -0.08, "nl_h": 10.0, "fl_k": 8.0}, _direct_brace.y)
				_add(bot_pose, {"head": 7.0, "tw": -6.0}, _direct_brace.y)
			if _direct_brace.z > 0.0:
				_add(bot_pose, {"na_s": 19.0, "na_e": -31.0, "fa_s": 15.0, "fa_e": -27.0, "tw": 12.0, "nl_k": 17.0}, _direct_brace.z)
				_add(top_pose, {"torso": -8.0, "y": 0.11, "tw": -6.0}, smoothstep(0.2, 1.0, _direct_brace.z))
			if bt == direct_side() and _direct_guard.x > 0.0:
				_mix(bot_pose, GROUND_COVER, _direct_guard.x)
		poses[tp] = top_pose
		poses[bt] = bot_pose
	return [poses, pxs, dirs]


## Trabalho de chão entre um lance e outro: a cada ciclo (1,5 a 2,6 s, cada um no seu tempo) cada
## um faz uma coisa do jogo de chão de verdade. Por cima: sobe a postura e arma a mão, pesa o
## quadril e cola a cabeça no peito, troca o quadril de lado, procura o pulso. Por baixo: enquadra
## com os antebraços, foge com o quadril, sobe a guarda, mexe a cabeça para fora da linha. O cansaço
## deixa tudo mais lento e mais curto. Sem golpe nenhum: soco que entra é lance do motor.
func _ground_work(top: Dictionary, bot: Dictionary, g: String, t: float, tp: int) -> void:
	# No controle, transfere peso do quadril para o ombro. A ponte desloca também o
	# atleta de cima, que abre a base e posta o braço antes de recuperar o eixo.
	if g != "costas":
		var ride := maxf(0.0, _pin_edge)
		var bridge := pow(maxf(0.0, sin(t * 2.75 + tp)), 3.0) * (0.2 + 0.77 * maxf(0.0, -_pin_edge)) * (1.0 - ride)
		_add(top, {"torso": 8.0, "y": -0.06, "head": 8.0, "nl_h": 7.0, "fl_k": 5.0}, ride)
		_add(bot, {"tw": -14.0, "y": 0.18, "nl_k": 16.0, "fl_k": 9.0, "head": -7.0}, bridge)
		_add(top, {"tw": 15.0, "y": 0.13, "torso": -9.0, "fa_e": -19.0, "fa_s": 15.0, "fl_h": -13.0}, bridge)
	for role in 2:
		var who := tp if role == 0 else 1 - tp
		var tired := clampf(1.0 - float(stamina[who]) + 0.49 * float(_forearms[who]), 0.0, 1.0)
		var per := (1.55 + 0.45 * float(role) + 0.25 * _hash01(who, 41)) * (1.0 + 0.6 * tired)
		var c := t / per + 0.37 * float(role)
		var k := int(floor(c))
		var u := c - float(k)
		# Sobe depressa, segura, volta; um ciclo em cada quatro é de respiro.
		var env := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.62, 1.0, u)) * (1.0 - 0.45 * tired)
		var pick := int(_hash01(k, 11 + role) * 5.0)
		var school := (rigs[who] as Rig2D).family()
		if role == 0 and school in ["wrestler", "greco", "sambo"]:
			_add(top, {"torso": 5.0, "tw": -9.0, "y": -0.065, "nl_h": 8.0}, env)
		elif role == 1 and school == "bjj":
			_add(bot, {"tw": 13.0, "fl_h": -12.0, "na_e": -8.0, "y": 0.07}, env)
		if pick == 4:
			continue
		if role == 0:
			match pick:
				0:
					# Postura: o tronco sobe e a mão de trás arma (ameaça o soco de cima).
					_add(top, {"torso": -13.0, "head": -9.0, "fa_s": 34.0, "fa_e": -26.0, "y": 0.05}, env)
				1:
					# Pressão: quadril pesado, cabeça colada no peito do outro.
					_add(top, {"torso": 9.0, "head": 13.0, "y": -0.04, "nl_k": 6.0}, env)
				2:
					# Troca o quadril de lado (a base gira para não ser raspado).
					_add(top, {"tw": 20.0, "nl_h": 12.0, "fl_h": -9.0, "head": 5.0}, env)
				_:
					# Procura o pulso: as mãos trocam de lugar.
					_add(top, {"na_s": 18.0, "na_e": -14.0, "fa_s": -12.0, "fa_e": 16.0}, env)
		else:
			match pick:
				0:
					# Enquadra: antebraços esticados no quadril (ou no pescoço) de quem está em cima.
					_add(bot, {"na_s": 24.0, "na_e": -36.0, "fa_s": 18.0, "fa_e": -30.0, "head": -6.0}, env)
				1:
					# Fuga de quadril: levanta e escapa de lado, o joelho entra no espaço aberto.
					_add(bot, {"y": 0.09, "nl_k": 28.0, "fl_k": -8.0, "head": 8.0}, env)
				2:
					# Guarda alta: os joelhos sobem para as costas do outro (na meia, a perna presa aperta).
					_add(bot, {"nl_h": 16.0 if g != "costas" else 6.0, "fl_h": 12.0, "nl_k": -10.0, "head": 6.0}, env)
				_:
					# A cabeça sai da linha e as mãos brigam pelo pulso.
					_add(bot, {"head": -13.0, "na_s": 14.0, "fa_s": -10.0}, env)


## Fim de luta: o vencedor comemora (no nocaute o outro fica no chão); no anúncio os dois vão
## para o centro.
func _end_pose(s: Dictionary) -> Array:
	var raw := _celebrate(s)
	if _winner >= 0 and _iv == null and replay.is_empty():
		_victory_face(rigs[_winner])
	if _ann <= 0.0 or _winner < 0:
		return raw
	return _announce_pose(raw)


## Pede o anúncio do vencedor. `belt`: ele sai com o cinturão; `caption`: a frase do locutor
## ("E AINDA CAMPEÃO!"), vazia fora das lutas de cinturão. Espera a comemoração e o replay.
func announce(belt: bool, caption: String = "") -> void:
	if _ann_on:
		return
	_ann_on = true
	_ann_belt = belt
	_belt_shots.clear()
	_ann_caption = caption
	if spatial_view and not boxing:
		for i in 2:
			TeamKit.order(_after_tee(i))


## Luta que foi para a decisão (o motor não manda o lance "fim"): os dois esperam no centro, sem
## comemorar, até o anúncio. `side`: quem venceu (-1 = empate).
func decision(side: int) -> void:
	if _ended:
		return
	_settle_strike()
	while _queue.size() > 0:
		_apply_state(_queue.pop_front(), true)
	_act = {}
	_between = false
	_ended = true
	_winner = side
	_method = "DEC" if side >= 0 else "EMP"
	_end_t = 3.4
	_keep_best()
	_play_reel()


func _say_foul(b: Dictionary) -> void:
	var call: String = {"olho": "DEDO NO OLHO", "baixa": "GOLPE BAIXO", "grade": "SEGUROU A GRADE", "nuca": "GOLPE NA NUCA",
		"ilegal": "JOELHADA ILEGAL", "cabeca": "CHOQUE DE CABEÇAS"}.get(String(b.get("k", "")), "FALTA")
	var taken := int(b.get("pts", 0))
	_say_rule(call if taken == 0 else "%s  −%d" % [I18n.t(call), taken], 2.6 if _foul_stops(b) else 1.6, taken > 0)


static func _runs_on(b: Dictionary) -> bool:
	return b.type in ["lesao", "limpa"] or (b.type == "falta" and not _foul_stops(b))


## A falta que para o relógio (a advertência por segurar a grade corre com a luta).
static func _foul_stops(b: Dictionary) -> bool:
	return int(b.get("secs", 0)) > 0 or int(b.get("pts", 0)) > 0


## Guarda o melhor lance do round que acabou (até cinco rounds).
func _keep_best() -> void:
	if _best.is_empty() or (_best["frames"] as Array).size() < 20:
		return
	for it: Dictionary in _reel:
		if is_equal_approx(float(it["at"]), float(_best["at"])):
			return
	_reel.append({"round": _round_now, "at": float(_best["at"]), "score": float(_best["score"]), "frames": _best["frames"]})


## Melhores momentos: antes do anúncio da decisão, o maior lance de cada round em câmera lenta,
## um depois do outro, com a vinheta entre eles (o maior de todos fecha, do outro lado).
func _play_reel() -> void:
	if _reel.is_empty() or production < 1 or time_scale >= 2.0 or AppSettings.reduce_motion or not is_visible_in_tree():
		return
	# Round sem lance forte não entra (antes um jab de raspão virava "melhor momento").
	var picks: Array = _reel.filter(func(it: Dictionary) -> bool: return float(it["score"]) >= REEL_MIN)
	if picks.is_empty():
		return
	if picks.size() > 3:
		# Luta de cinco rounds: ficam os três maiores, na ordem em que aconteceram.
		picks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
		picks = picks.slice(0, 3)
		picks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	var frames: Array = []
	var wins: Array = []
	var rounds: Array = []
	var top := 0
	for i in picks.size():
		if float((picks[i] as Dictionary)["score"]) > float((picks[top] as Dictionary)["score"]):
			top = i
	for i in picks.size():
		var it: Dictionary = picks[i]
		var at := float(it["at"])
		frames.append_array(it["frames"])
		wins.append([at - REEL_LEAD, at + REEL_TAIL, REEL_SPEED, at - 0.1])
		rounds.append(int(it["round"]))
	var best: Dictionary = picks[top]
	if picks.size() > 1 and float(best["score"]) >= 2.2:
		wins.append([float(best["at"]) - 0.45, float(best["at"]) + 0.6, 0.4, float(best["at"]) - 0.1, true])
		rounds.append(int(best["round"]))
	_start_replay(frames, wins, {"reel": true, "rounds": rounds, "snap": _frame(0.0)})
	if not replay.is_empty():
		_caption_t = 0.0


func _blink_at(actor: Rig2D) -> float:
	var cycle := fposmod(_rt + actor.staff_phase, 3.8 + 0.11 * actor.staff_phase)
	return 1.0 - smoothstep(0.032, 0.094, absf(cycle - 0.2))


## Um dirigente fictício por organização, independente de quem está disputando o título.
func _promoter() -> Rig2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_org_key if _org_key != "" else logo, "dirigente"])
	var host := Rig2D.referee(rng)
	var p := _promoter_info if not _promoter_info.is_empty() else Desk.profile(_org_key,logo)
	var look := {"staff_role":"promotor"}
	if p.fem:
		look["fem"] = 1
	host.face = FaceGen.features(p.face, p.eth, p.age, look)
	host.skin = host.face.skin
	host.hair = host.face.hair
	host.beard = host.face.get("beard_col", host.hair)
	host._read_face()
	host.dress_staff("promotor")
	host.shirt = Color("#1C222E")
	host.shorts = Color("#161B25")
	host.trim = _org.lerp(Color("#CDAD63"), 0.52)
	host.pose = _relaxed(host)
	host.plant = true
	return host


## O dirigente caminha pelo fundo, ajusta a faixa na cintura e recua.
## A pose de quem recebeu o título não depende da presença do dirigente.
func _animate_promoter(dt: float) -> void:
	if promoter == null or _ann < 0.0 or _ann > 7.2 or _winner < 0:
		return
	var p := promoter
	var champ: Rig2D = rigs[_winner]
	var side := signf(float(_ann_from[_winner]) - float(_ann_from[1 - _winner]))
	if side == 0.0:
		side = 1.0 if _winner == 1 else -1.0
	var enter := smoothstep(0.0, 2.72, _ann)
	var leave := smoothstep(4.42, 7.2, _ann)
	var fit := smoothstep(2.25, 3.04, _ann) * (1.0 - smoothstep(3.6, 4.27, _ann))
	p.dir = -side
	p.px = _ann_c + side * lerpf(11.5, 3.78, enter - leave)
	if _ann <= dt + 0.001:
		p.reset_feet()
	p.blink = _blink_at(p)
	p.gesture = fit
	p.smirk = smoothstep(3.56, 4.15, _ann)
	p.pose = _relaxed(p)
	var step := sin(p.px * 2.38)
	var release := smoothstep(3.62, 4.47, _ann)
	var gait := step * (1.0 - fit)
	var nod := sin(PI * smoothstep(4.0, 4.73, _ann))
	p.pose.merge({"torso":5.0 + fit * 20.0 + 2.0 * nod, "head":6.0 + 8.0 * fit - release * 12.0 + 9.0 * nod,
		"tw":gait * 7.0, "rib":0.49 * sin(2.74 * _ann), "spine":5.0 * fit,
		"nl_h":9.0 + 5.0 * gait, "fl_h":-8.0 - 5.0 * gait,
		"na_s":lerpf(32.0, 14.0 + step * 14.0, release), "na_e":lerpf(62.0, 17.0, release),
		"fa_s":lerpf(40.0, 9.0 - step * 14.0, release), "fa_e":lerpf(68.0, 19.0, release),
		"crouch":0.05 + fit * 0.24}, true)
	p.step_feet(dt)
	if fit > 0.0:
		var pair := {"T":p, "B":champ}
		SubScenes.apply_grab(pair, ["T", "na", "B", "hip", -0.19, 0.40, -1.0], side, fit)
		SubScenes.apply_grab(pair, ["T", "fa", "B", "hip", 0.20, 0.56, -1.0], side, fit)


## A camiseta de entrada deste canto, igual no atleta, no técnico e em quem entra com eles (`team_kit.gd`).
func team_tee(i: int) -> Dictionary:
	return TeamKit.walk(_wld, _fgt[i], _land_of(i), _house_kit(i))


## No UFC a camisa de entrada é a preta da casa, para quem não desenhou a própria.
func _house_kit(i: int) -> bool:
	var f: Fighter = _fgt[i]
	return _org_key == "ufc" and not boxing and not f.look.has("kit_color") and NightDesign.cloth(f).is_empty()


## Pano e detalhe da roupa de entrada.
func team_colors(i: int) -> Array[Color]:
	if _house_kit(i):
		# O dourado é só do campeão.
		return [Color("#141519"), Color("#C9A24A") if (rigs[i] as Rig2D).kit_title else Color("#E4E6EA")]
	return Wardrobe.walk_colors(_wld, _fgt[i], rigs[i])


func _after_tee(i: int) -> Dictionary:
	return TeamKit.after(_wld, _fgt[i], _land_of(i))


func _land_of(i: int) -> String:
	return String(_info[i].get("land", "")) if _info.size() > i else ""


## Veste a camiseta e o boné que a equipe entrega antes da leitura do resultado.
func _put_tee(i: int) -> void:
	var r: Rig2D = rigs[i]
	r.tee_look = _after_tee(i)
	var taste := int(r.tee_look.seed)
	var colors := Wardrobe.walk_colors(_wld, _fgt[i], r)
	r.tee_cloth = colors[0]
	if taste % 3 == 0:
		r.tee_cloth = Color("#ECEAE4")
	elif taste % 3 == 1 and r.tee_cloth.get_luminance() > 0.6:
		r.tee_cloth = Color("#17181C")
	r.headwear = ["", "bone", "bone", "bone_tras", "bone"][(taste >> 4) % 5]
	r.tee_cap = [Color("#1B1C20"), Color("#8F9299"), Color("#E6E4DE"), r.shorts.darkened(0.15)][(taste >> 7) % 4]
	r.tee_cap_brim = r.tee_cap if (taste >> 9) % 2 == 0 else colors[1]
	r.tee = true


## A fila de frente do anúncio (`cage_lineup.gd`) está montada.
var lined := false


## Entre a última reprise e o anúncio, na vista 3D com cortes de TV (`tv_after_3d.gd`): os dois se cumprimentam e o
## locutor abre a papeleta. Segundos do cumprimento e da cena toda.
const AFTER_RESPECT := 3.5
const AFTER_S := 6.0
var _after := 0.0
## Entre a reprise do fim e o cumprimento: a equipe entra e comemora com ele (`tv_finish_3d.gd`).
const TEAM_S := 8.6
var _team_t := 0.0


func team_on() -> bool:
	return _ended and _replayed and _ann < 0.0 and _team_t < TEAM_S and _winner >= 0 and _method in ["KO", "TKO", "FIN"] \
		and replay.is_empty() and _act.is_empty() and _queue.is_empty() and tv_scenes()


func after_on() -> bool:
	return _ended and _ann_on and _ann < 0.0 and _after > 0.0 and _after < AFTER_S and replay.is_empty() and _act.is_empty()


## O roteiro do anúncio na transmissão com cortes, e a próxima frase dele.
var _verdict := {}
var _read_line := 0


## As frases do locutor no segundo de cada uma. A torcida reage às notas e prende a respiração antes do nome.
func _read_verdict() -> void:
	if _verdict.is_empty():
		return
	var at := Verdict.where(_ann, _verdict)
	var said: Array = _verdict.say
	while _read_line < said.size() and at >= float(said[_read_line][0]):
		ring_voice.recite(self, said[_read_line][1])
		_read_line += 1


## Os segundos do anúncio na TV, e -1 fora dele.
func verdict_time() -> float:
	return Verdict.where(_ann, _verdict) if not _verdict.is_empty() and _ann >= 0.0 else -1.0


func verdict_on() -> bool:
	return not _verdict.is_empty() and _ann >= 0.0 and _ann < GESTURE_AT and _ended and _iv == null and replay.is_empty() and tv_cuts()


func _tick_announce(dt: float) -> void:
	if team_on():
		_team_t = minf(TEAM_S, _team_t + dt)
		return
	if not _ann_on or not replay.is_empty() or _end_t < 3.4 or _act.has("count"):
		return
	if _ann < 0.0 and aid.on and aid.rise < 0.45 and _end_t < _stop_time() + 9.0 and not tv_scenes():
		# Ninguém é anunciado enquanto o outro ainda está sendo atendido.
		return
	if _ann < 0.0 and _after < AFTER_S and (_winner >= 0 or _method == "EMP") and _method != "medical" and tv_scenes():
		var was := _after
		_after = minf(AFTER_S, _after + dt)
		if was <= 0.0:
			_crowd_react("aplauso", -10.0)
		if was < AFTER_RESPECT and _after >= AFTER_RESPECT and not boxing:
			for i in 2:
				if _method in ["DEC", "EMP"] or i == _winner:
					_put_tee(i)
		return
	if _winner < 0:
		if _method == "EMP":
			if _ann < 0.0:
				_verdict = Verdict.write(self) if tv_cuts() else {}
				_read_line = 0
			_ann = Verdict.advance(maxf(0.0, _ann), dt, _verdict) if not _verdict.is_empty() else maxf(0.0, _ann) + dt
			_read_verdict()
			if _ann > 2.55 and not _ann_said:
				_ann_said = true
				_sound("applause", -11.0)
		return
	if _ann < 0.0:
		_verdict = Verdict.write(self) if tv_cuts() else {}
		_read_line = 0
		if _verdict.is_empty() and _method == "DEC" and RingVoice.unanimous(result_info.get("cards", []), _winner):
			ring_voice.speak(self, "unanime")
		if _ann_belt:
			promoter = _promoter()
		if _method == "medical":
			_seated = [0.0, 0.0]
		_ann = 0.0
		_ann_from = [(rigs[0] as Rig2D).px, (rigs[1] as Rig2D).px]
		_ann_c = clampf((float(_ann_from[0]) + float(_ann_from[1])) * 0.5, -bounds + 4.0, bounds - 4.0)
		_pick_victory()
		if spatial_view and announcer != null and not boxing:
			# A transmissão corta para a fila do anúncio: os três já estão no lugar, de camiseta.
			lined = true
			for i in 2:
				if _method in ["DEC", "EMP"] or i == _winner:
					_put_tee(i)
				(rigs[i] as Rig2D).reset_feet()
			# O resultado sai do meio do octógono, sobre a marca do evento, onde quer que a luta tenha parado.
			_ann_c = 0.0
			mat_home()
			# O corte já encontra cada um no seu lugar: ninguém desliza da grade até a fila.
			var first := 0 if float(_ann_from[0]) <= float(_ann_from[1]) else 1
			for i in 2:
				(rigs[i] as Rig2D).px = _ann_c + LineUp.GAP * (-1.0 if i == first else 1.0)
				_ann_from[i] = (rigs[i] as Rig2D).px
			ref.px = _ann_c
			ref.pose = _relaxed(ref)
			ref.reset_feet()
	var before := _ann
	_ann = Verdict.advance(_ann, dt, _verdict) if not _verdict.is_empty() else _ann + dt
	_read_verdict()
	if _ann >= 1.4 and _method == "KO":
		(rigs[1 - _winner] as Rig2D).ko = false
	if before < 2.55 and _ann >= 2.55 and not _ann_said:
		_ann_said = true
		_hype = 1.0
		if _method == "DEC":
			mood.verdict()
		if _verdict.is_empty() and _ann_belt and _ann_caption in ["E AINDA CAMPEÃO!", "E AINDA CAMPEÃ!"]:
			ring_voice.speak(self, "defesa")
		if _ann_caption != "" and (result_info.is_empty() or _info.size() < 2):
			_say(_ann_caption, 3.2, true)
		_sound("applause", -8.0)
	if before < 4.53 and _ann >= 4.53 and (rigs[_winner].manner.get("cele", "") in ["show", "guerra"] or _ann_belt):
		_hype = 0.96
		_crowd_react("grito", -7.0 if _ann_belt else -10.0)
	if _ann_belt and _ann >= 3.0:
		(rigs[_winner] as Rig2D).belt = minf(1.0, (_ann - 3.0) * 2.5)
	if _ann_belt and _winner >= 0 and not spatial_view:
		(rigs[_winner] as Rig2D).belt_photo = _belt_photo((rigs[_winner] as Rig2D).dir)
	_victory_sound(before)
	if _iv == null and _ann >= maxf(CageInterview.T0, _victory_end) and _iv_ok():
		if _signature == 1:
			# O repórter vai até o atleta. O corte de câmera não o leva de
			# volta ao árbitro a meio caminho do banho de aplausos.
			_ann_c = clampf(float(rigs[_winner].px) - 1.9 * _cele_side, -bounds + 3.1, bounds - 3.1)
		_iv = CageInterview.new(self, _winner)
		_iv_cut = true
	if _iv != null:
		_iv.tick(dt)


## A TV já mostrou tudo o que vem depois da luta. Daqui em diante a tela pode oferecer o resultado.
func show_over() -> bool:
	if not _ended or not _ann_on or not replay.is_empty():
		return false
	if _winner < 0:
		return _method != "EMP" or _ann > 6.0
	if _iv_ok():
		return _iv != null and _iv.over()
	return _ann > maxf(CageInterview.T0, _victory_end)


## A entrevista acontece onde há transmissão (produção 1 ou mais) e alguém venceu.
func _iv_ok() -> bool:
	return production >= 1 and _winner >= 0 and _fgt.size() == 2 and _info.size() == 2 and is_visible_in_tree()


## A fala que o jogador escolheu no cartão da entrevista (lado 0/1): sai da boca do lutador no palco.
func interview_say(side: int, text: String) -> void:
	if side < 0 or side > 1 or text == "":
		return
	_iv_pick[side] = text
	if _iv != null:
		_iv.user_said(side, text)


## A assinatura vem depois do braço erguido. As curvas usam segundos da
## transmissão para a comemoração ter o mesmo ritmo em qualquer velocidade.
const GESTURE_AT := 4.68
const VICTORY_STYLE := {
	"show": [1, 8, 8, 9, 4, 7],
	"guerra": [1, 5, 9, 6, 8],
	"humilde": [2, 10, 3, 6],
	"frio": [2, 3, 6, 7, 10],
	"": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
}


## O pedido vale só para este evento. Também serve para rever o gesto
## depois que o placar já revelou quem venceu, sem repetir o pagamento.
var _asked_victory := 0


func request_victory(id: int) -> bool:
	if boxing or AppSettings.reduce_motion or id <= 0 or id >= RosterLook.VICTORIES.size() or (id == 1 and ring):
		return false
	if _ended and _winner < 0:
		return false
	_asked_victory = id
	if _ann >= 0.0 and _winner in [0,1]:
		if _ann >= GESTURE_AT:
			_iv = null
			_ann = GESTURE_AT - .28
			_ann_c = 0.0 if lined else clampf((float(_ann_from[0]) + float(_ann_from[1])) * .5, -bounds + 4., bounds - 4.)
			(rigs[_winner] as Rig2D).reset_feet()
		_pick_victory()
	return true


## Com cortes de TV a festa depois do resultado é de gente gravada (`tv_finish_3d.gd`): segundos dela, 0 quando já passou.
const PARTY_S := 11.0
## Subir na grade fecha a sequência e pede mais tempo.
const FENCE_S := 4.4
var _party := 0.0


func party_on() -> bool:
	return _party > 0.0 and _ann >= GESTURE_AT and _ann < GESTURE_AT + _party and _iv == null and replay.is_empty()


func _wants_fence() -> bool:
	if ring or _winner < 0:
		return false
	if _asked_victory > 0:
		return _asked_victory == 1
	var f: Fighter = _fgt[_winner]
	return int(f.look.get("victory", 0)) == 1 or String(Signature.night(f).get("festa", "")) == "grade"


func _pick_victory() -> void:
	_signature = 0
	_victory_end = 0.0
	_party = 0.0
	if _winner < 0 or AppSettings.reduce_motion or _fgt.size() != 2:
		return
	if tv_scenes():
		# No nocaute e na finalização a comemoração veio logo depois da parada. Nos cartões ela vem agora.
		if _method == "DEC" or _asked_victory > 0:
			_party = PARTY_S + (FENCE_S if _wants_fence() else 0.0)
			_victory_end = GESTURE_AT + _party
		return
	var f: Fighter = _fgt[_winner]
	var wr: Rig2D = rigs[_winner]
	var seed_v := hash([f.face_seed, f.root_name()[0], f.root_name()[1], "vitória"])
	var options: Array = VICTORY_STYLE.get(String(wr.manner.get("cele", "")), VICTORY_STYLE[""])
	_signature = int(f.look.get("victory", 0)) if NightDesign.party(f) == "" else 0
	if _signature <= 0 or _signature >= RosterLook.VICTORIES.size():
		var style := RealStyle.of(f)
		var night := hash([seed_v, _method, result_info.get("round",0), int(result_info.get("secs",0)), _ann_belt])
		_signature = int(style.get("vitoria", options[posmod(night, options.size())]))
		if not style.has("vitoria") and not boxing:
			if _strain[_winner] > .81 or _method == "medical":
				_signature = Victory.THANKS
			elif _ann_belt and _signature in [4,7]:
				_signature = Victory.CROWD
	if _asked_victory > 0:
		_signature = _asked_victory
	if boxing and _signature >= Victory.FLIP:
		_signature = 6
	if _signature == 1 and ring:
		_signature = 7
	_cele_side = signf(float(_ann_from[_winner]) - float(_ann_from[1 - _winner]))
	if _cele_side == 0.0:
		_cele_side = 1.0 if _winner == 1 else -1.0
	_cele_origin = _ann_c + (LineUp.GAP if spatial_view and announcer != null and not boxing else 1.9) * _cele_side
	_cele_rhythm = lerpf(0.96, 1.09, float(posmod(seed_v / 11, 113)) / 112.0) + 0.05 * float(_strain[_winner])
	_climb_start = 0.40 + absf(_cele_side * (OCT_R - 1.38) - _cele_origin) / 6.15
	# A duração da fase aérea depende da gravidade, não do cansaço.
	if _signature == Victory.FLIP:
		_cele_rhythm = 1.
	var duration := Victory.DURATION if _signature >= Victory.FLIP else 2.62
	_victory_end = GESTURE_AT + (_climb_start + 3.62 if _signature == 1 else duration) * _cele_rhythm


func _signature_t() -> float:
	return (_ann - GESTURE_AT) / _cele_rhythm


func _signature_camera() -> float:
	if _signature < 1 or _ann < GESTURE_AT or _iv != null or not replay.is_empty() or AppSettings.reduce_motion:
		return 0.0
	return smoothstep(GESTURE_AT, GESTURE_AT + 0.56, _ann)


func _victory_sound(before: float) -> void:
	if _signature == 0 or _ann < GESTURE_AT or before > _victory_end:
		return
	var t := _signature_t()
	var old := (before - GESTURE_AT) / _cele_rhythm
	var peak := _climb_start + 0.99 if _signature == 1 else 0.96
	if _signature == Victory.FLIP:
		peak = Victory.LAND
		if old < Victory.LAND and t >= Victory.LAND:
			_sound("passo", -5.0, "passo", .1, .02)
	if old < peak and t >= peak:
		_hype = 1.0
		_crowd_react("grito" if _signature in [1, 4, 5, 7, 8, 9] else "uuuh", -7.5 if _ann_belt else -9.0)
	if _signature == 1:
		if old < _climb_start + 0.41 and t >= _climb_start + 0.41:
			_sound("grade", -11.0, "grade", 0.3, 0.03)
		if old < _climb_start + 2.78 and t >= _climb_start + 2.78:
			_sound("passo", -6.0, "passo", 0.1, 0.05)
	if _signature == 4 and old < 1.13 and t >= 1.13:
		_sound("passo", -8.0, "passo", 0.1, 0.05)


## A deformação sai da linha de apoio dos pés. As duas metades da
## tela compartilham a mesma costura e cedem para o lado do vencedor.
func _celebration_fence(sgn: float) -> Vector2:
	if _signature != 1 or sgn != _cele_side or _signature_camera() <= 0.0:
		return Vector2.ZERO
	var q := _signature_t() - _climb_start
	var load := smoothstep(0.2, 0.86, q) * (1.0 - smoothstep(2.26, 2.81, q))
	var wob := sin(18.6 * q) * exp(-3.7 * absf(q - 0.76))
	return Vector2(_U * load * (0.14 + 0.062 * wob), _ground - _U * 3.16)


func _victory_gesture(poses: Array, pxs: Array, dirs: Array) -> void:
	var w := _winner
	var r: Rig2D = rigs[w]
	var t := _signature_t()
	var k := smoothstep(0.0, 0.49, t)
	var p := _relaxed(r)
	var beat := sin(t * 4.3)
	var lift := smoothstep(0.6, 1.18, t)
	var bow := sin(PI * smoothstep(0.24, 1.84, t))
	var finish := smoothstep(2.01, 2.62, t)
	p["rib"] = 0.66 * beat
	p["tw"] = 79.0 if r.lead() == "n" else -15.0
	if _signature >= Victory.FLIP:
		finish = smoothstep(2.84, Victory.DURATION, t)
	match _signature:
		Victory.FLIP:
			var a := Victory.flip(t)
			p.merge({"torso":a.torso,"head":a.chin,"na_s":a.arm,"na_e":a.curl,
				"fa_s":a.arm-7.,"fa_e":a.curl+6.,"nl_h":a.leg,"fl_h":a.leg-3.,
				"nl_k":a.knee,"fl_k":a.knee,"tw":27.},true)
		Victory.CROWD:
			var pump := sin(PI*smoothstep(.42,1.43,t)) + sin(PI*smoothstep(1.44,2.68,t))
			p.merge({"torso":10.-19.*pump,"head":-19.*pump,"na_s":42.+97.*pump,
				"fa_s":29.+109.*pump,"na_e":53.-41.*pump,"fa_e":61.-48.*pump,
				"nl_h":23.,"fl_h":-18.,"tw":29.+22.*sin(3.*t),"crouch":.34*(1.-pump)},true)
		Victory.THANKS:
			var nod := sin(PI*smoothstep(.4,1.85,t))
			var salute := smoothstep(1.46,2.48,t)
			p.merge({"torso":14.+23.*nod-19.*salute,"head":8.+14.*nod-29.*salute,
				"na_s":38.+105.*salute,"na_e":136.-128.*salute,"fa_s":-8.+19.*nod,
				"fa_e":27.+28.*nod,"tw":34.+13.*nod,"nl_h":14.,"nl_k":19.,"fl_k":11.},true)
		1:
			_fence_pose(p, pxs, dirs, t)
			finish = smoothstep(_climb_start + 3.01, _climb_start + 3.58, t)
		2:
			# Primeiro o meio passo. O joelho de trás recebe o peso, a
			# canela encosta e só então a cabeça se curva.
			var deep := smoothstep(0.11, 0.79, t)
			var pray := sin(PI * smoothstep(0.71, 1.82, t))
			p.merge({"nl_h": 18.0 + 68.0 * deep, "nl_k": 13.0 + 74.0 * deep,
				"fl_h": -10.0 + 7.0 * deep, "fl_k": 5.0 + 88.0 * deep,
				"torso": 6.0 + 18.0 * bow + 11.0 * pray, "head": 4.0 + 16.0 * pray - 24.0 * lift,
				"na_s": 41.0 + 8.0 * pray, "na_e": 121.0, "fa_s": 44.0, "fa_e": 117.0, "tw": 30.0}, true)
		3:
			p.merge({"head": 9.0 - 49.0 * lift, "torso": 6.0 - 13.0 * lift,
				"na_s": 55.0 + 95.0 * lift, "na_e": 117.0 - 99.0 * lift,
				"fa_s": 22.0 + 124.0 * smoothstep(0.86, 1.52, t), "fa_e": 30.0 - 18.0 * lift}, true)
		4:
			var air := clampf((t - 0.57) / 0.56, 0.0, 1.0)
			var hop := air * (1.0 - air) * 4.0
			var dip := sin(PI * smoothstep(0.07, 0.67, t)) + 0.84 * sin(PI * smoothstep(0.98, 1.58, t))
			p.merge({"y": hop * 1.31, "crouch": dip * 0.66, "head": -19.0 + dip * 21.0,
				"torso": -5.0 + dip * 22.0, "na_s": 27.0 + 124.0 * smoothstep(0.38, 0.78, t),
				"na_e": 96.0 - 74.0 * lift, "fa_s": 21.0, "fa_e": 89.0, "nl_h": 19.0 + hop * 43.0,
				"nl_k": 8.0 + hop * 67.0, "fl_k": 7.0 + hop * 32.0}, true)
		5:
			p.merge({"head": 8.0 - 38.0 * bow, "rib": 2.2 * bow + beat * 0.67,
				"na_s": 16.0 - 26.0 * bow, "na_e": 110.0 - 67.0 * bow, "fa_s": 26.0, "fa_e": 66.0,
				"nl_h": 20.0, "fl_h": -18.0, "torso": 8.0 - 20.0 * bow, "crouch": 0.21 * (1.0 - bow)}, true)
		6:
			var tap := sin(PI * smoothstep(0.39, 0.97, t)) + sin(PI * smoothstep(0.97, 1.56, t))
			p.merge({"na_s": 39.0 - 29.0 * tap, "na_e": 66.0 + 82.0 * tap,
				"head": -7.0 + 15.0 * tap, "torso": -2.0 + 6.0 * tap,
				"fa_s": 10.0 + 134.0 * smoothstep(1.28, 1.86, t), "fa_e": 22.0}, true)
		7:
			p.merge({"head": 4.0 + beat * 5.0, "torso": 6.0 + 8.0 * bow, "na_s": 92.0,
				"na_e": 139.0, "fa_s": 110.0 + 29.0 * sin(8.6 * t), "fa_e": 27.0}, true)
	var final_pose := _relaxed(r)
	final_pose["head"] = -7.0
	final_pose["tw"] = 0.0
	poses[w] = Rig2D.blend(poses[w], Rig2D.blend(p, final_pose, finish), k)


## Depois das molas, os dedos seguram a barra. Um pé sobe primeiro,
## recebe o peso na malha e fica no mesmo apoio enquanto o braço saúda.
func _victory_support() -> void:
	var r: Rig2D = rigs[_winner]
	var t := _signature_t()
	if _signature == Victory.FLIP and t < Victory.DURATION:
		var jump := Victory.somersault(r,t,.43*r.height_k,Vector3(.0,-.12,.85)*r.height_k)
		var a: Dictionary = jump.angles
		var part: float = jump.mix
		if part > 0.:
			r.plant = false
			r.pose["rot"] = rad_to_deg(a.turn) if t < Victory.LAND else 0.
			r.pose["sole_load"] = 0. if t > Victory.JUMP and t < Victory.LAND else 1.
			var targets := {"nl_h":a.leg,"fl_h":a.leg-3.,"nl_k":a.knee,"fl_k":a.knee,
				"na_s":a.arm,"fa_s":a.arm-6.,"na_e":a.curl,"fa_e":a.curl+5.,"torso":a.torso,"head":a.chin,"crouch":0.}
			for key: String in targets:
				r.pose[key] = lerpf(float(r.pose.get(key,0.)),targets[key],part)
			var at: Vector3 = jump.points[0]
			var j := r.joints(0.,0.,1.)
			r.pose.x = lerpf(float(r.pose.get("x",0.)),at.x,part)
			r.pose.y = float(r.pose.get("y",0.))+(at.y+float(j.hip.y))*part
			r.talk = maxf(r.talk,.83*float(a.cheer)*part)
		return
	if _signature == Victory.CROWD:
		r.talk = maxf(r.talk,Victory._pulse(t,.61,1.,2.34,2.79))
	if _signature == Victory.THANKS:
		r.smirk = maxf(r.smirk,.78*Victory._pulse(t,1.07,1.76,2.92,3.41))
	if _signature == 2:
		var knee := smoothstep(0.19, 0.68, t) * (1.0 - smoothstep(2.08, 2.65, t))
		r.pose["sole_load"] = 1.0 - knee
		return
	if _signature != 1:
		return
	var q := t - _climb_start
	if q < -0.12 or q > 2.94:
		return
	var weight := smoothstep(-0.12, 0.54, q) * (1.0 - smoothstep(2.39, 2.89, q))
	var salute := smoothstep(1.09, 1.46, q) * (1.0 - smoothstep(1.94, 2.35, q))
	var rail := Vector2(_cele_side * (OCT_R - 0.06), -FENCE_H)
	var who := {"V":r}
	if (_raw[_winner] as Dictionary).is_empty():
		_raw[_winner] = r.pose.duplicate()
	var load := smoothstep(0.34, 0.91, q) * (1.0 - smoothstep(2.27, 2.86, q))
	r.pose["sole_load"] = 1.0 - load
	var height := r.height_k
	var dx := (OCT_R - 0.37 * height) * _cele_side
	var near := smoothstep(0.05, 0.78, q) * (1.0 - smoothstep(2.36, 2.84, q))
	var far := smoothstep(0.46, 1.04, q) * (1.0 - smoothstep(2.19, 2.75, q))
	SubScenes.apply_grab(who, ["V", "nl", "wall"], 1.0, near, 0.0, Vector2(dx, -3.68))
	SubScenes.apply_grab(who, ["V", "fl", "wall"], 1.0, far, 0.0, Vector2(dx, -2.35))
	# A altura do tornozelo de apoio determina a altura do quadril no
	# esqueleto. Compensa somente a diferença até a pisada na grade.
	var points := r.joints(0.0, 0.0, 1.0)
	var gap := clampf(float(points.fl_an.y) + 2.35, -0.4, 0.4)
	r.pose["y"] = float(r.pose.y) + gap * far
	for arm: String in ["fa", "na"]:
		var grip := weight * (1.0 - salute if arm == "na" else 1.0)
		SubScenes.apply_grab(who, ["V", arm], 1.0, grip, 0.16, rail)
		var hand := r.hand_near if arm == "na" else r.hand_far
		hand = hand.lerp(Vector3(0.52, 0.95, 0.18), grip)
		if arm == "na":
			r.hand_near = hand
		else:
			r.hand_far = hand
	r.talk = maxf(r.talk, salute)


func _fence_pose(p: Dictionary, pxs: Array, dirs: Array, t: float) -> void:
	var q := t - _climb_start
	var run := smoothstep(0.05, _climb_start, t)
	var climb := smoothstep(0.29, 1.06, q)
	var release := smoothstep(2.21, 2.8, q)
	var hang := climb * (1.0 - release)
	var step := sin(PI * 2.0 * (t - 0.1) * 2.01)
	var push := sin(PI * smoothstep(-0.15, 0.46, q)) + sin(PI * smoothstep(2.66, 3.17, q))
	var pace := sin(PI * run)
	var raise := smoothstep(1.13, 1.54, q) * (1.0 - smoothstep(2.01, 2.42, q))
	var grab := smoothstep(-0.12, 0.43, q) * (1.0 - smoothstep(2.35, 2.8, q))
	var knee := sin(PI * smoothstep(0.06, 1.24, q))
	pxs[_winner] = lerpf(_cele_origin, _cele_side * (OCT_R - 1.38), run)
	# Na malha o giro é contínuo. A pose de origem mantém a frente até
	# o corpo inteiro estar no referencial da corrida.
	var turn_time := .53 if spatial_view else .19
	dirs[_winner] = _cele_side if t >= turn_time and q < 3.13 else -_cele_side
	p.merge({"torso": 4.0 + 12.0 * pace + 17.0 * push - 8.0 * hang, "head": -8.0 - 19.0 * hang,
		"na_s": 15.0 + 32.0 * step * pace + grab * 59.0 + 73.0 * raise, "na_e": 32.0 + 40.0 * pace + 14.0 * grab - 25.0 * raise,
		"fa_s": 11.0 - 32.0 * step * pace + grab * 68.0, "fa_e": 33.0 + 38.0 * pace + 46.0 * grab,
		"y": 2.21 * hang, "crouch": push * 0.53, "nl_h": 13.0 - 22.0 * pace * step + 38.0 * hang + 26.0 * knee,
		"nl_k": 9.0 + 14.0 * pace + 69.0 * hang + 59.0 * knee, "fl_h": -9.0 + 22.0 * pace * step + 37.0 * hang,
		"fl_k": 9.0 + 14.0 * pace + 27.0 * hang, "tw": 19.0 + 17.0 * step * pace + 33.0 * raise}, true)


func _victory_close() -> float:
	if _ann < 4.08 or _winner < 0 or _iv != null or not replay.is_empty() or AppSettings.reduce_motion:
		return 0.0
	return smoothstep(4.08, 5.38, _ann) * (1.0 - smoothstep(6.44, 7.16, _ann)) * (1.0 - _signature_camera())


func _ref_depth() -> float:
	if inspecting() >= 0:
		return 0.36
	var depth := 2.95 + minf(absf(ref.px - _cam), 6.0) * 0.14
	if ref_free():
		depth -= .87*_ref_alert.x
	if _ref_rushes():
		depth = lerpf(depth, 1.15, smoothstep(0.1, 0.75, _end_t))
	if _ann <= 0.0 or _winner < 0 or not replay.is_empty():
		return depth
	return lerpf(depth, 1.05, smoothstep(0.1, 1.6, _ann) * (1.0 - smoothstep(4.38, 5.84, _ann)))


## Os dois no centro, o árbitro entre eles. Quem perdeu levanta (do chão, se caiu) e baixa a
## cabeça; o braço do vencedor sobe com o do árbitro.
func _announce_pose(raw: Array) -> Array:
	var w := _winner
	var l := 1 - w
	var sw := signf(float(_ann_from[w]) - float(_ann_from[l]))
	if sw == 0.0:
		sw = 1.0 if w == 1 else -1.0
	var k := smoothstep(0.0, 1.8, _ann)
	var up := smoothstep(0.2, 1.7, _ann)
	if lined:
		k = 1.0
		up = 1.0
	var raise := smoothstep(2.53, 3.06, _ann)
	if _iv_ok():
		# O braço desce antes de o repórter chegar.
		raise *= 1.0 - smoothstep(6.3, 7.0, _ann)
	var poses := [{}, {}]
	var pw := _relaxed(rigs[w])
	pw.merge({"head": lerpf(2.0, -18.0, raise), "torso": lerpf(2.0, -5.0, raise), "na_s": lerpf(20.0, 143.0, raise), "na_e": lerpf(17.0, 29.0, raise),
		"fa_s": 12.0 + 6.0 * raise, "fa_e": 24.0, "rib": 0.65 * sin(_time * 3.7), "tw": 12.0 - 19.0 * raise}, true)
	var pl := _relaxed(rigs[l])
	pl.merge({"head": 18.0, "torso": 8.0, "na_s": 26.0, "na_e": 16.0, "fa_s": 6.0, "fa_e": 22.0}, true)
	# Primeiro a decisão. O campeão olha para a fivela antes de saudar
	# a arquibancada. Em uma interrupção, o outro atleta segue em recuperação.
	var hold := sin(PI * smoothstep(1.66, 2.62, _ann))
	var glance := sin(PI * smoothstep(2.81, 4.43, _ann)) if _ann_belt else 0.0
	var salute := smoothstep(4.28, 4.99, _ann) * (1.0 - smoothstep(6.07, 6.9, _ann))
	_add(pw, {"head": 11.0, "torso": 4.0, "crouch": 0.06}, hold)
	_add(pw, {"head": 42.0, "torso": 8.0, "fa_e": 19.0, "fa_s": -9.0}, glance)
	# A mão solta agradece à torcida depois que o dirigente fecha a fivela.
	var manner := String(rigs[w].manner.get("cele", ""))
	var defended := _info.size() == 2 and bool(_info[w].get("champ", false))
	if salute > 0.0:
		var gesture := _salute(manner, _ann - 4.28, _ann_belt, defended)
		# A base define qual ombro está mais perto da lente. Compensa o
		# ângulo de guarda para abrir o peito à câmera em ambos os cantos.
		if rigs[w].lead() == "n":
			gesture.tw = 64.0 - float(gesture.tw)
		_mix(pw, gesture, salute)
	if _method in ["KO", "TKO", "medical"]:
		up = 1.0 if lined else smoothstep(1.2, 3.4, _ann)
		_add(pl, {"torso": 12.0, "crouch": 0.12, "head": 9.0}, 1.0 - smoothstep(3.72, 6.2, _ann))
	else:
		_add(pl, {"head": -13.0, "torso": -5.0, "na_s": 36.0, "na_e": 62.0}, sin(PI * smoothstep(3.29, 5.13, _ann)))
	poses[w] = Rig2D.blend(raw[0][w], pw, k)
	poses[l] = Rig2D.blend(raw[0][l], pl, up)
	if _method in ["DEC", "EMP"] and _ann < 2.53:
		# A tensão é dos dois. A respiração vem da fadiga individual.
		for i in 2:
			var breath := sin(_time * (2.4 + float(_strain[i])) + float(i) * 1.86)
			_add(poses[i], {"head": 3.2, "rib": 1.03, "torso": 1.4, "fa_s": -4.1}, breath * (1.0 - smoothstep(2.14, 2.53, _ann)))
	var pxs := [0.0, 0.0]
	var gap := LineUp.GAP if lined else 1.9
	pxs[w] = lerpf(float(_ann_from[w]), _ann_c + sw * gap, k)
	pxs[l] = lerpf(float(_ann_from[l]), _ann_c - sw * gap, up)
	pxs[l] -= sw * 4.12 * smoothstep(4.15, 6.36, _ann)
	var dirs := [1.0, -1.0]
	dirs[w] = -sw
	dirs[l] = sw
	if _signature > 0 and _ann >= GESTURE_AT and _iv == null:
		_victory_gesture(poses, pxs, dirs)
	if lined and _iv == null:
		# De frente para a câmera o peito já está aberto: o giro que a pose de lado pedia sai.
		var front := LineUp.facing(self, rigs[w])
		poses[w]["tw"] = lerpf(float(poses[w].get("tw", 0.0)), 0.0, front)
		poses[l]["tw"] = lerpf(float(poses[l].get("tw", 0.0)), 0.0, LineUp.facing(self, rigs[l]))
	if _iv != null and _iv.active():
		_iv.adjust(poses, pxs, dirs)
	return [poses, pxs, dirs]


## Gesto pessoal depois de soltar o pulso e depois de defender o título.
## Para o novo campeão, vem primeiro o olhar demorado para o cinturão.
static func _salute(manner: String, t: float, belt: bool, defense: bool) -> Dictionary:
	var nod := sin(PI * smoothstep(0.78, 1.56, t))
	if belt and not defense:
		var lift := smoothstep(0.71, 1.37, t)
		return {"na_s": 34.0 + 16.0 * lift, "na_e": 130.0, "fa_s": 5.0 + 149.0 * lift, "fa_e": 48.0 - 30.0 * lift,
			"head": 23.0 - 48.0 * lift, "torso": 6.0 - 11.0 * lift, "tw": -13.0 - 14.0 * lift}
	match manner:
		"frio":
			return {"na_s": 33.0, "na_e": 125.0, "fa_s": 12.0, "fa_e": 21.0, "torso": 3.0 + 5.0 * nod,
				"head": -4.0 + 16.0 * nod, "tw": -16.0}
		"humilde":
			return {"na_s": 51.0, "na_e": 121.0, "fa_s": 48.0, "fa_e": 124.0, "tw": 32.0,
				"head": 8.0 + 14.0 * nod, "torso": 5.0 + 21.0 * nod}
		"show":
			# Pede barulho, com a outra mão na orelha.
			return {"na_s": 74.0 + 5.0 * nod, "na_e": 150.0, "fa_s": 109.0 + 33.0 * nod, "fa_e": 23.0,
				"torso": -3.0 + 9.0 * nod, "head": -9.0 + 16.0 * nod, "tw": -17.0}
		"guerra":
			return {"na_s": 11.0, "na_e": 78.0, "fa_s": 38.0 + 15.0 * nod, "fa_e": 67.0, "head": -26.0,
				"torso": -7.0 - 4.0 * nod, "tw": -21.0, "rib": 1.77 + 0.31 * sin(11.7 * t)}
	var tap := sin(PI * smoothstep(0.65, 1.12, t)) + sin(PI * smoothstep(1.12, 1.56, t))
	return {"na_s": 12.0 + 39.0 * tap, "na_e": 83.0 + 53.0 * tap, "fa_s": 149.0, "fa_e": 20.0,
		"head": -9.0 + 11.0 * tap, "torso": -2.0 + 4.0 * tap, "tw": -15.0}


## O sinal do árbitro marca a reação, sem sincronizar o salto com o relógio da luta.
func _celebration_time() -> float:
	if _act.has("count"):
		return 0.0
	if _method in ["KO", "TKO"]:
		# Primeiro o árbitro separa. A comemoração começa quando ele já está no meio.
		return _end_t - _stop_time() - 0.24
	return _end_t - 0.39


## Segundos ao vivo depois da separação, antes do replay.
const LIVE_AFTER := 5.4
## Com o médico dentro, a imagem espera ele chegar e o atleta responder.
const LIVE_AID := 7.8
## Com as cenas gravadas (`tv_scenes_3d.gd`): o plano aberto da parada e quem venceu de frente. Com alguém apagado vem
## mais o atendimento. O replay espera por eles; a equipe só entra depois (`TEAM_S`).
const LIVE_TV := 8.9
const LIVE_HURT := 4.4
## O que sair de cima de quem apagou leva, antes da festa.
const RISES := 3.9
## Segundos entre a separação e a chegada na grade de quem sai correndo para comemorar.
const RUN_OFF := 1.75


## A transmissão em 3D passa as cenas com gente gravada. Fora dela valem as poses do palco.
func tv_scenes() -> bool:
	return tv_cuts() and not boxing


## O mesmo para o córner e o médico, que valem também no boxe.
func tv_cuts() -> bool:
	return spatial_view and production >= 1 and AppSettings.cinema and not AppSettings.reduce_motion and time_scale < 2.0


## A abertura (ficha, locutor, cantos, encarada e o sinal) está no ar com as cenas de TV.
func tv_opens() -> bool:
	return _act.has("tv") and not _walk_on() and tv_cuts()


func _live_after() -> float:
	var hurt := aid_called()
	if tv_scenes():
		# O lance corre na velocidade da luta; as cenas, no tempo de verdade.
		return (LIVE_TV + (LIVE_HURT if hurt else 0.0) + (RISES if top_stop() else 0.0)) * minf(1.0, time_scale)
	return LIVE_AID if hurt else LIVE_AFTER


## Quanto ainda falta do fim ao vivo, em segundos de verdade.
func live_left() -> float:
	return (1.0 - float(_act.get("p", 1.0))) * float(_act.get("dur", 0.0)) / maxf(0.05, time_scale) if not _act.is_empty() else 0.0


## O corte para o atendimento: os últimos segundos ao vivo antes da reprise.
func tv_aid_on() -> bool:
	return tv_scenes() and _ended and aid_called() and (_act.is_empty() or live_left() <= LIVE_HURT)


## Quando a corrida (ou a saída andando) acaba e o primeiro ato começa.
func _joy_from(cele: String) -> float:
	return 1.75 if cele == "frio" or _walk and _method == "KO" else (RUN_OFF - 0.35 if _runs_off(cele) else 0.12)


## Nocaute e nocaute técnico tiram o vencedor do lugar. O frio sai andando e o humilde se ajoelha.
func _runs_off(cele: String) -> bool:
	return _ended and _method in ["KO", "TKO"] and not boxing and _ann <= 0.0 and not AppSettings.reduce_motion \
		and cele not in ["frio", "humilde"] and _celebration_time() > 0.0


## Os dois momentos em que quem venceu corre: cair em cima de quem apagou e sair para comemorar.
func _bolting(cele: String) -> bool:
	return _runs_off(cele) or (_method == "KO" and _follow > 0 and _end_t >= _pounce_at() - 0.15 and _end_t < _follow_end() + 0.6)


func _victory_face(wr: Rig2D) -> void:
	var t := _celebration_time()
	var k := smoothstep(2.54, 3.15, _ann) if _ann > 0.0 else smoothstep(0.08, 0.51, t)
	if _ann <= 0.0 and _method in ["medical", "DEC", "EMP"]:
		k = 0.0
	var style := String(wr.manner.get("cele", ""))
	var loud := style in ["guerra", "show"] and not (_walk and _method == "KO" and _ann <= 0.0)
	var breath := 0.5 + 0.5 * sin(_time * 4.12)
	var pulse := sin(PI * (smoothstep(4.45, 6.15, _ann) if _ann > 0.0 else smoothstep(0.08, 1.42, t)))
	wr.blink = _blink_at(wr)
	wr.smirk = k * (0.16 if style in ["frio", "humilde"] else 0.74)
	wr.talk = k * pulse if loud else 0.0
	if _ann <= 0.0:
		wr.talk = k * CageJoy.loud(_joys, t - _joy_from(style))
	wr.gasp = maxf(wr.talk, (0.24 + 0.47 * float(_strain[_winner])) * breath)
	wr.effort = wr.talk * 0.48


func _celebrate(s: Dictionary) -> Array:
	if _method == "medical" and _ann <= 0.0:
		return _corner_base()
	if _method in ["DEC", "EMP", "medical"]:
		# Decisão: os dois esperam os cartões lado a lado, olhando para o árbitro.
		var wait := [_relaxed(rigs[0]), _relaxed(rigs[1])]
		for i in 2:
			(wait[i] as Dictionary).merge({"head": 6.0 + 2.0 * sin(_time * 1.1 + float(i)), "torso": 4.0, "na_s": 14.0, "na_e": 30.0}, true)
		return [wait, [_cx - 2.4, _cx + 2.4], [1.0, -1.0]]
	var w := clampi(_winner, 0, 1)
	var l := 1 - w
	var dirs := [1.0, -1.0]
	var poses := [{}, {}]
	var dl := 1.0 if l == 0 else -1.0
	var wr: Rig2D = rigs[w]
	var cele := String(wr.manner.get("cele", ""))
	# A festa é sempre a do atleta, mesmo depois de sair andando.
	_joys = joy.plan(cele, _hash01(_act_n, 71))
	# Nocaute limpo: quem venceu nem olha, já sai andando (o "walk-off").
	if _walk and _method == "KO":
		cele = "frio"
	var away := 4.5
	# Golpes depois do apagão: quem venceu cai em cima e bate até o árbitro chegar.
	var pounce := _method == "KO" and _follow > 0 and _end_t < _follow_end() and _end_t >= _pounce_at() - 0.15
	poses[w] = _relaxed(wr)
	if _winner < 0:
		poses[l] = _relaxed(rigs[l])
		(poses[l] as Dictionary).merge({"head": 20.0, "torso": 10.0}, true)
	else:
		# Cada um comemora do seu jeito.
		var t := _celebration_time()
		var ease := smoothstep(-0.05, 0.46, t)
		var pw := CageJoy.pose(poses[w], _joys, t - _joy_from(cele))
		if cele == "frio":
			# Dá as costas e sai andando; só depois para e se vira para ver.
			var gone := smoothstep(0.0, 1.87, t)
			var stride := sin(3.76 * PI * gone)
			_mix(pw, {"head": 4.0, "torso": 5.0, "na_s": 8.0 - 21.0 * stride, "na_e": 24.0, "fa_s": -2.0 + 21.0 * stride, "fa_e": 22.0, "tw": 9.0 * stride, "az": 0.4}, 1.0 - smoothstep(1.6, 2.1, t))
			if t > 0.14 and t < 1.95:
				dirs[w] = -float(dirs[w])
			away += 3.85 * gone
		poses[w] = pw
		if ease < 1.0:
			# O rival ainda cai ou o árbitro está separando. Mantém os braços
			# em guarda e segue o adversário com o olhar até o sinal.
			var watch := _relaxed(wr)
			watch.merge({"torso": 9.0, "head": 11.0, "na_s": 34.0, "na_e": 95.0, "fa_s": 26.0,
				"fa_e": 101.0, "crouch": 0.12, "nl_h": 19.0, "fl_h": -14.0, "tw": 15.0}, true)
			if _method in ["KO", "TKO"] and _ko_kind != 5 and not _walk and _follow == 0 and _hunt == 0 and not boxing:
				# Vai para cima para bater mais, de braço armado, até o árbitro pôr o corpo na frente e empurrá-lo.
				var charge := smoothstep(0.12, _stop_time() - 0.10, _end_t) * (1.0 - smoothstep(_stop_time() - 0.02, _stop_time() + 0.26, _end_t))
				_mix(watch, {"torso": 24.0, "crouch": 0.30, "head": 14.0, "na_s": 58.0, "na_e": 74.0, "fa_s": 22.0, "fa_e": 128.0, "tw": -20.0, "nl_h": 34.0, "fl_h": -24.0}, charge)
				away -= 1.35 * charge
			poses[w] = Rig2D.blend(watch, pw, ease)
		if pounce:
			poses[w] = _pounce_pose(wr)
			away = 1.55
		elif _runs_off(cele):
			# Explode para fora: sai correndo de braços abertos até perto da grade e só ali se vira.
			var dash := smoothstep(0.10, RUN_OFF, t)
			var pace := sin(PI * dash)
			var swing := cos(TAU * wr.run_phase)
			_mix(poses[w], {"torso": 9.0, "head": -13.0, "crouch": 0.13, "na_s": 146.0 + 20.0 * swing, "na_e": 24.0, "fa_s": 138.0 - 22.0 * swing, "fa_e": 28.0, "tw": 12.0 * swing}, minf(1.0, pace * 1.7) * ease)
		if _method in ["KO", "TKO"]:
			match _ko_kind:
				4:
					# Em pé, coberto e sem responder. Dobra atrás das luvas enquanto apanha e, quando o
					# árbitro entra na frente, as pernas cedem e ele vai ao joelho.
					var sag := smoothstep(0.0, 0.6, _end_t)
					var low := _knees_give()
					poses[l] = _relaxed(rigs[l])
					(poses[l] as Dictionary).merge({"crouch": 0.25 + 0.2 * sag, "torso": 24.0 + 10.0 * sag, "head": 22.0, "na_s": 118.0, "na_e": 128.0, "fa_s": 110.0, "fa_e": 132.0,
						"nl_k": 26.0 + 8.0 * sin(_time * 3.0), "fl_k": 30.0}, true)
					_mix(poses[l], {"crouch": 1.0, "torso": 48.0, "head": 30.0, "na_s": 46.0, "na_e": 74.0, "fa_s": 52.0, "fa_e": 58.0,
						"nl_h": 36.0, "nl_k": 72.0, "fl_h": -24.0, "fl_k": 94.0}, low)
					away = 3.4
				5:
					# Golpe no fígado: ajoelhado, curvado, o braço de trás apertando a costela.
					poses[l] = LIVER_DOWN.merged({"x": 0.0, "y": 0.0, "rot": 0.0, "sit": 0.0})
					(rigs[l] as Rig2D).wince = maxf((rigs[l] as Rig2D).wince, 0.95 - 0.5 * aid.wake)
					away = 6.0
				6:
					# A perna não aguentou: sentado na lona, segurando a canela.
					poses[l] = LEG_DOWN.merged({"x": 0.0, "y": 0.0, "sit": 1.0, "lz": 0.0, "az": 0.0, "zz": 0.0, "tw": 0.0})
					away = 4.0
				7:
					# Sentado contra a grade, largado, a cabeça no peito.
					poses[l] = {"sit": 1.0, "rot": 24.0, "torso": -4.0, "head": 42.0, "na_s": -16.0, "na_e": 20.0, "fa_s": -24.0, "fa_e": 26.0,
						"nl_h": 66.0, "nl_k": 30.0, "fl_h": 56.0, "fl_k": 52.0, "x": 0.0, "y": 0.0, "crouch": 0.0}
					away = 4.4
				1:
					# Cai para a frente, de cara na lona.
					poses[l] = {"sit": 1.0, "rot": -94.0, "torso": 0.0, "head": 12.0, "na_s": -20.0, "na_e": 12.0, "fa_s": 30.0, "fa_e": 60.0,
						"nl_h": 4.0, "nl_k": 8.0, "fl_h": -8.0, "fl_k": 40.0, "x": 0.0, "y": 0.0, "crouch": 0.0}
					away = 5.2
				2:
					# Desaba sentado e deita, joelhos para cima.
					poses[l] = {"sit": 1.0, "rot": 90.0, "torso": 0.0, "head": -4.0, "na_s": 40.0, "na_e": 30.0, "fa_s": -20.0, "fa_e": 30.0,
						"nl_h": 62.0, "nl_k": 105.0, "fl_h": 48.0, "fl_k": 90.0, "x": 0.0, "y": 0.0, "crouch": 0.0}
				3:
					# Cai duro, com o braço de perto travado no ar (a resposta de esgrima) por um ou dois
					# segundos; o outro já cai mole. Depois o braço também desaba na lona.
					var limp := smoothstep(1.3, 2.6, _end_t)
					poses[l] = {"sit": 1.0, "rot": 92.0, "torso": 0.0, "head": -14.0 + 8.0 * limp, "na_s": lerpf(84.0, 6.0, limp), "na_e": lerpf(10.0, 24.0, limp), "fa_s": -14.0, "fa_e": 26.0,
						"nl_h": -2.0, "nl_k": 8.0, "fl_h": -8.0, "fl_k": 6.0, "x": 0.0, "y": 0.0, "crouch": 0.0}
				_:
					poses[l] = {"sit": 1.0, "rot": 92.0, "torso": 0.0, "head": -10.0, "na_s": 8.0, "na_e": 15.0, "fa_s": -10.0, "fa_e": 20.0,
						"nl_h": 2.0, "nl_k": 18.0, "fl_h": -6.0, "fl_k": 8.0, "x": 0.0, "y": 0.0, "crouch": 0.0}
			if _falling() == l:
				poses[l] = _fall_pose(poses[l])
				if _fall.has("body") and _fall.body.forward:
					away = maxf(away, 7.4)
				elif _ko_kind in [0, 2, 3]:
					# Deitado ao comprido: quem venceu fica perto dos pés dele, não do outro lado da lona.
					away = minf(away, 3.4) if _celebration_time() <= 0.0 else maxf(away, 3.4)
				elif _ko_kind == 1:
					# De cara, o corpo cai para o lado de quem venceu: ele dá espaço.
					away = maxf(away, 6.4)
			aid.stir(poses[l], _rt)
		elif _method == "FIN" and String(s["pos"]) == "chao" and _fin_how == "sleep":
			# Apagou no estrangulamento: deitado de costas, largado, até voltar a si devagar.
			var wake := smoothstep(4.0, 6.5, _end_t)
			poses[l] = {"sit": 1.0, "rot": lerpf(92.0, 40.0, wake), "torso": 0.0, "head": lerpf(-8.0, 20.0, wake), "na_s": lerpf(10.0, 60.0, wake), "na_e": 20.0, "fa_s": -14.0, "fa_e": 24.0,
				"nl_h": 22.0, "nl_k": lerpf(18.0, 80.0, wake), "fl_h": 8.0, "fl_k": 10.0, "x": 0.0, "y": 0.0, "crouch": 0.0}
			away = 4.6
		elif _method == "FIN" and String(s["pos"]) == "chao" and _fin_how == "break":
			# Articulação estourada: sentado, segurando o braço (ou o joelho) machucado.
			poses[l] = {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 14.0, "torso": 34.0, "head": 30.0, "na_s": 18.0, "na_e": 40.0, "fa_s": 70.0, "fa_e": 110.0,
				"nl_h": 110.0, "nl_k": 90.0, "fl_h": 70.0, "fl_k": 20.0, "lz": 0.0, "az": 0.0, "zz": 0.0, "tw": 0.0}
			away = 4.2
		elif _method == "FIN" and String(s["pos"]) == "chao":
			# Bateu: fica sentado na lona, cabeça baixa, uma mão no pescoço.
			poses[l] = {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 14.0, "torso": 30.0, "head": 36.0, "na_s": 70.0, "na_e": 120.0, "fa_s": -24.0, "fa_e": 20.0,
				"nl_h": 118.0, "nl_k": 96.0, "fl_h": 100.0, "fl_k": 60.0, "lz": 0.0, "az": 0.0, "zz": 0.0, "tw": 0.0}
			away = 4.2
		else:
			poses[l] = _relaxed(rigs[l])
			(poses[l] as Dictionary).merge({"head": 28.0, "torso": 14.0, "na_s": 20.0}, true)
	var pxs := [0.0, 0.0]
	var c := _cx
	if _method == "TKO" and _ko_kind == 4:
		# Em pé: quem apanhou fica onde está, o árbitro entra entre os dois e quem venceu é afastado.
		pxs[l] = (rigs[l] as Rig2D).px
		var apart := signf((rigs[w] as Rig2D).px - (rigs[l] as Rig2D).px + 0.001 * -dl)
		pxs[w] = float(pxs[l]) + apart * lerpf(away, 7.2, smoothstep(_stop_time() - 0.12, _stop_time() + 0.3, _end_t))
	elif String(s["pos"]) == "chao" or _method in ["KO", "TKO"]:
		pxs[l] = c - dl * 0.8
		if _falling() == l:
			# Caiu onde tomou o golpe: o corpo não escorrega pela lona.
			pxs[l] = float(_fall["px"])
		# Quem venceu levanta do lado em que já está, sem atravessar o outro.
		var side := dl
		if _winner >= 0 and absf((rigs[w] as Rig2D).px - (rigs[l] as Rig2D).px) > 0.6:
			side = signf((rigs[w] as Rig2D).px - (rigs[l] as Rig2D).px)
		if _winner >= 0 and _method == "KO" and _follow > 0 and _end_t > _pounce_at():
			side = _exit_side()
			away = maxf(away, 5.4)
		if boxing and _method == "KO":
			# O vencedor vai ao canto neutro. Não passa por cima do
			# adversário nem volta para perto dele após a contagem.
			away = lerpf(away, 8.1, smoothstep(0.15, 1.85, _end_t))
		pxs[w] = pxs[l] + side * away
		if boxing:
			pxs[w] = clampf(float(pxs[w]), -bounds + 0.9, bounds - 0.9)
	else:
		pxs = [c - 2.2, c + 2.2]
		if cele == "frio" and _winner >= 0:
			pxs[w] = float(pxs[w]) + (-1.0 if w == 0 else 1.0) * (away - 4.5)
	if not pounce and _winner >= 0 and _runs_off(cele):
		var run_t := _celebration_time()
		var out := signf(float(pxs[w]) - float(pxs[l]) + 0.001)
		var edge := out * (bounds - 2.3)
		if absf(float(pxs[w])) < absf(edge) or float(pxs[w]) * out < 0.0:
			pxs[w] = lerpf(float(pxs[w]), edge, smoothstep(0.0, RUN_OFF, run_t))
		# Fica de frente para a arquibancada que escolheu, de costas para a jaula, e no fim se vira para o outro.
		if run_t > 0.06 and not CageJoy.to_foe(_joys, run_t - _joy_from(cele)):
			dirs[w] = out
	if pounce:
		# Debruçado sobre a cabeça de quem caiu, de frente para ela (o martelo desce no rosto).
		var hx := float(((rigs[l] as Rig2D).joints(0.0, 0.0, 1.0)["head"] as Vector2).x)
		if spatial_view and laid_head.is_finite():
			# Na vista 3D o corpo cai sozinho: a cabeça está onde a queda a deixou, e não onde o desenho a poria.
			hx = laid_head.x
			(poses[w] as Dictionary)["zz"] = laid_head.z
		var hs := signf((rigs[w] as Rig2D).px - hx + 0.001)
		pxs[w] = hx + hs * 2.2
		if spatial_view and laid_side.is_finite():
			pxs[w] = laid_side.x
			(poses[w] as Dictionary)["zz"] = laid_side.z
			hs = signf(laid_side.x - hx + 0.001)
		dirs[w] = -hs
	elif _method == "KO" and _follow > 0 and _end_t < _pounce_at():
		# Vai cair em cima: espera o corpo bater na lona onde está, sem pisar em quem está caindo.
		pxs[w] = (rigs[w] as Rig2D).px
	elif _walk and _method == "KO" and _winner >= 0 and _celebration_time() > 0.14 and _celebration_time() < 1.95:
		# Sai andando de costas para quem caiu.
		dirs[w] = signf(float(pxs[w]) - float(pxs[l]) + 0.001)
	return [poses, pxs, dirs]


## Chegar em cima leva o tempo de um passo largo. Depois é um golpe atrás do outro, sem pausa.
const POUNCE_LEAD := 0.62
const POUNCE_STEP := 0.33


## Quando acabam os golpes depois do apagão (o árbitro chega e tira quem venceu de cima).
func _follow_end() -> float:
	return _pounce_at() + POUNCE_LEAD + POUNCE_STEP * float(_hunt if _hunt > 0 else _follow) + 0.12


## Quem venceu está em cima de quem apagou, ou acabou de ser tirado dali.
func on_top_of_out() -> bool:
	return _ended and _method == "KO" and _follow > 0 and _winner >= 0 and _ann <= 0.0 and replay.is_empty() \
		and _end_t > _pounce_from() and _end_t < _follow_end() + 0.9


## Quando ele arranca: enquanto o outro ainda está caindo, para chegar junto com o corpo na lona. Quem joga arranca no toque.
func _pounce_from() -> float:
	return _leap if not _blows.is_empty() else maxf(0.28, _pounce_at() - 0.42)


## Os tempos da sequência por cima de quem apagou, no relógio do fim da luta: a arrancada, o joelho na lona, cada contato e a hora
## em que o árbitro o tira. Vazio quando não há sequência.
func pounce_plan() -> Dictionary:
	if not _ended or _method != "KO" or _follow <= 0 or _winner < 0 or boxing or _ann > 0.0 or not replay.is_empty():
		return {}
	var hits := PackedFloat32Array()
	for i in _follow:
		hits.append(_blow_at(i) + POUNCE_STEP * 0.57)
	return {"start": _pounce_from(), "land": _blow_at(0), "hits": hits, "end": _follow_end() - 0.10}


## O golpe por cima de quem apagou: x, quanto quem venceu já está montado; y, o braço (0 perto, 1 longe); z, o andamento
## do golpe (sobe até 0,45, desce até 0,6 e volta). -1 fora disso.
func pounce_blow() -> Vector3:
	if not on_top_of_out() or _end_t > _follow_end():
		return Vector3(0.0, 0.0, -1.0)
	var on := smoothstep(_pounce_at() + 0.12, _pounce_at() + POUNCE_LEAD, _end_t) * (1.0 - smoothstep(_follow_end() - 0.12, _follow_end(), _end_t))
	var now := -1
	for i in _follow:
		if _end_t >= _blow_at(i):
			now = i
	if now < 0:
		return Vector3(on, 1.0, 0.0)
	return Vector3(on, 1.0 if now % 2 == 0 else 0.0, minf(1.0, (_end_t - _blow_at(now)) / POUNCE_STEP))


## Quando quem venceu pode cair em cima de quem apagou: depois que o corpo bate na lona (antes ele
## ajoelhava em cima de quem ainda estava caindo).
func _pounce_at() -> float:
	var landed := maxf(0.0, float(_fall.get("end", 0.0)) - 0.15) if not _fall.is_empty() else 0.0
	return maxf(landed, _leap) if not _blows.is_empty() else landed


## Quem venceu em cima de quem apagou: um joelho quase na lona, o tronco debruçado, e o braço de
## trás descendo em martelo (ou o soco curto), um golpe a cada 0,42 s, alternando os braços.
func _pounce_pose(r: Rig2D) -> Dictionary:
	var p := _relaxed(r)
	var t0 := _pounce_at()
	var k := -1.0
	for i in _follow:
		if _end_t >= _blow_at(i):
			k = float(i) + minf(0.999, (_end_t - _blow_at(i)) / POUNCE_STEP)
	var ph := fposmod(k, 1.0) if k >= 0.0 else 0.0
	var arm := "fa" if int(floor(maxf(k, 0.0))) % 2 == 0 else "na"
	var other := "na" if arm == "fa" else "fa"
	var drop := smoothstep(t0, t0 + POUNCE_LEAD * 0.9, _end_t)
	# Sobe o braço (0 a 0,45), desce com tudo (0,45 a 0,6), volta.
	var up := smoothstep(0.0, 0.45, ph) * (1.0 - smoothstep(0.45, 0.6, ph))
	# Ajoelhado como no "humilde" da comemoração (que já fica de pé na lona), debruçado sobre o rosto.
	# O tronco vem até a linha do queixo dele: sem isso o martelo descia no ar, na altura do peito.
	p.merge({"crouch": 1.0 * drop, "torso": 60.0 * drop - 15.0 * up, "head": 12.0 * drop, "nl_h": 36.0 * drop, "nl_k": 66.0 * drop, "fl_h": -30.0 * drop, "fl_k": 84.0 * drop,
		"tw": (16.0 if arm == "na" else -16.0) * (0.5 - up) * drop,
		arm + "_s": lerpf(lerpf(60.0, -6.0, drop), 118.0, up), arm + "_e": lerpf(16.0, 84.0, up), other + "_s": 26.0, other + "_e": 78.0}, true)
	return p


## Juntas que o roteiro da queda põe direto (o corpo tomba com peso, sem mola atrasando); cabeça e
## braços seguem soltos pelas molas, e as pernas também, depois da última batida na lona.
## O árbitro ajoelhado: o joelho de trás na lona, a canela deitada, o pé da frente plantado, uma
## mão em quem caiu e o outro braço esticado para quem venceu.
const REF_KNEEL := {"crouch": 0.0, "torso": 22.0, "head": 2.0, "nl_h": 84.0, "nl_k": 88.0, "fl_h": -6.0, "fl_k": 100.0,
	"na_s": 70.0, "na_e": 52.0, "fa_s": 6.0, "fa_e": 34.0, "sit": 0.0, "rot": 0.0}
const FALL_DRIVEN := ["rot", "sit", "crouch", "torso", "spine", "tw", "x", "y"]
const FALL_LEGS := ["nl_h", "nl_k", "fl_h", "fl_k"]


## Ajoelhado e dobrado sobre a costela, com a testa perto da lona.
const LIVER_DOWN := {"crouch": 1.0, "torso": 92.0, "spine": 10.0, "head": 26.0, "na_s": 24.0, "na_e": 126.0, "fa_s": 2.0, "fa_e": 138.0,
	"nl_h": 52.0, "nl_k": 124.0, "fl_h": 46.0, "fl_k": 128.0}

## Sentado na lona, a perna machucada dobrada com as mãos na canela e a outra esticada.
const LEG_DOWN := {"rot": 0.0, "crouch": 0.0, "torso": 26.0, "spine": 14.0, "head": 26.0, "na_s": 62.0, "na_e": 34.0, "fa_s": 54.0, "fa_e": 46.0,
	"nl_h": 136.0, "nl_k": 94.0, "fl_h": 88.0, "fl_k": 4.0}


## TKO localizado. O lutador consciente ainda protege a região atingida.
static func _fall_script(kind: int) -> Array:
	match kind:
		5:
			# Fígado: não é queda livre. Em vídeo ele leva de 2 a 3 s para descer, sem perder o equilíbrio e de careta: o
			# corpo demora um instante, curva e o braço aperta a costela; um joelho vai à lona, depois o outro, e ele
			# acaba dobrado com a testa perto do chão.
			return [
				{"dur": 0.26, "ease": "s", "pivot": "pes", "to": {"rot": 0.0, "crouch": 0.16, "torso": 26.0, "spine": 12.0, "tw": 0.0, "head": 20.0,
					"na_s": 26.0, "na_e": 128.0, "fa_s": 2.0, "fa_e": 128.0, "nl_h": 14.0, "nl_k": 30.0, "fl_h": -8.0, "fl_k": 28.0, "sit": 0.0}},
				{"dur": 0.44, "ease": "s", "pivot": "pes", "to": {"crouch": 0.42, "torso": 50.0, "spine": 20.0, "head": 32.0, "na_s": 30.0, "na_e": 134.0, "fa_s": 4.0, "fa_e": 134.0, "nl_k": 48.0, "fl_k": 46.0}},
				{"dur": 0.34, "ease": "in", "pivot": "pes", "to": {"crouch": 1.0, "torso": 58.0, "spine": 14.0, "head": 34.0, "na_s": 30.0, "na_e": 130.0, "fa_s": 6.0, "fa_e": 138.0,
					"nl_h": 34.0, "nl_k": 70.0, "fl_h": -24.0, "fl_k": 96.0},
					"imp": {"s": "queda_lona", "db": -12.0, "shake": 0.22, "y": 0.0, "jolt": {"head": 90.0}}},
				{"dur": 0.72, "ease": "s", "pivot": "joelhos", "to": LIVER_DOWN,
					"imp": {"s": "queda_lona", "db": -14.0, "shake": 0.15, "y": 0.0}},
			]
		6:
			# A perna não aguentou: dobra a da frente e ele senta na lona.
			return [
				{"dur": 0.15, "ease": "s", "pivot": "pes", "to": {"rot": 0.0, "crouch": 0.15, "torso": 16.0, "spine": 0.0, "tw": 0.0, "head": 12.0,
					"na_s": 34.0, "na_e": 40.0, "fa_s": 24.0, "fa_e": 50.0, "nl_h": 30.0, "nl_k": 72.0, "fl_h": -6.0, "fl_k": 14.0, "sit": 0.0}},
				{"dur": 0.42, "ease": "in", "pivot": "pes", "to": LEG_DOWN.merged({"sit": 1.0}),
					"imp": {"s": "queda_lona", "db": -7.0, "shake": 0.35, "y": 0.05, "jolt": {"head": 160.0}}},
			]
	return []


## Lesão localizada mantém o gesto de proteção. Quando apaga ou perde
## o equilíbrio em pé, a reação parte das articulações no último golpe.
func _loose_body(i: int, kind: int) -> Dictionary:
	_keep_yield(i)
	var r: Rig2D = rigs[i]
	var beat: Dictionary = _act.get("b", {}).duplicate()
	var hit: Dictionary = _last_contact[i]
	if int(hit.get("action", -2)) == _act_n - 1 and _time - float(hit.time) < 1.0:
		beat.merge(hit, false)
	var energy := float(_impact_momentum[i]) + absf(float(_push_v[i])) * 0.07
	if beat.has("imbalance"):
		energy = 0.74 * energy + float(beat.imbalance) * 0.69 + float(beat.get("impulse", 0.0)) * 0.32
	var support := clampf(absf(float(r.feet.nl) - float(r.feet.fl)) / 3.0, 0.4, 1.6) * r.support_factor()
	var drift := float(_vel[i]) * 0.54 + float(_push_v[i]) * 0.39
	var body := Ragdoll.new()
	body.start(r, beat, kind, energy, support, drift, bounds, Wardrobe.surface_friction(r.kit_fabric))
	_push[i] = 0.0
	_push_v[i] = 0.0
	# Só uma previsão para a câmera até o instante de contato real.
	var eta := clampf(0.82 + support * 0.047 - body.energy * 0.086 - body.loose * 0.12, 0.48, 1.02)
	return {"body":body, "i":i, "px":r.px, "done":-1, "hip":r.px, "end":eta, "land":-1.0, "bounce":0.0}


## O jeito de cair de quem apagou, para o corpo solto da vista 3D. Vazio quando ele ainda está acordado.
func fall_manner(i: int, r: Rig2D) -> Dictionary:
	if not _ended or not _fall.has("body") or int(_fall.i) != i:
		return {}
	var body: Ragdoll = _fall.body
	var kind := 1 if body.forward and _ko_kind != 2 else (3 if body.rigid else (2 if _ko_kind == 2 else 0))
	return {"kind": kind, "ahead": body.forward, "face": Vector3(r.dir, 0.0, 0.0), "force": 0.6 + 0.5 * body.energy}


func _fall_contacts(data: Dictionary, t: float) -> void:
	var body: Ragdoll = data.body
	var r: Rig2D = rigs[data.i]
	for n in range(int(data.done) + 1, body.hits.size()):
		var hit: Dictionary = body.hits[n]
		if t < float(hit.time):
			break
		data.done = n
		var force := clampf(float(hit.speed) * r.inertia / 15.0, 0.15, 1.0)
		if hit.fence:
			_fence_wob = maxf(_fence_wob, force)
		_shake = maxf(_shake, force * 0.79)
		r.secondary_impact(force * (-1.0 if hit.fence else 1.0), "mat")
		var sound := "grade" if hit.fence else ("queda_ko" if force > 0.56 else "queda_lona")
		_sound(sound, -12.0 + 9.0 * force, "lona", 0.2, 0.04)


## Segundos de câmera lenta no contato que derruba, na vista 3D.
const FALL_HOLD := 0.08


func _fall_begin(i: int) -> void:
	if _ko_kind in [0, 1, 2, 3, 7]:
		_fall = _loose_body(i, _ko_kind)
		return
	_keep_yield(i)
	var r: Rig2D = rigs[i]
	var from := r.pose.duplicate()
	var ph := _fall_script(_ko_kind)
	var at := 0.0
	var energy := clampf(float(_impact_momentum[i]) + absf(float(_push_v[i])) * 0.07, 0.0, 2.0)
	var cur := from.duplicate()
	var hip := r.px + float(from.get("x", 0.0)) * r.dir
	for f: Dictionary in ph:
		f["at"] = at
		at += float(f["dur"])
		f["a"] = hip + r.pivot_x(cur, String(f["pivot"]))
		cur.merge(f["to"], true)
		hip = float(f["a"]) - r.pivot_x(cur, String(f["pivot"]))
	# O deslocamento residual é limitado pelo espaço que ainda resta na direção da queda.
	var drift := clampf(float(_vel[i]) * 0.22 + float(_push_v[i]) * 0.37, -2.6, 2.6)
	var edge := hip + r.pivot_x(cur, "cabeca")
	var clearance := maxf(0.0, bounds - 0.6 - maxf(signf(drift) * hip, signf(drift) * edge))
	# A roupa lisa desliza mais. Uma queda amortecida de joelhos ou
	# sentada perde velocidade antes de o tronco encostar na lona.
	var friction := Wardrobe.surface_friction(r.kit_fabric)
	if ph.size() > 1 and (ph[0] as Dictionary).has("imp"):
		drift *= 0.67
	_fall = {"friction": friction, "drift": drift, "clearance": clearance, "energy": energy, "i": i, "px": r.px, "from": from, "ph": ph, "done": -1, "hip": hip, "end": at, "land": -1.0, "bounce": 0.0}
	# A queda assume o impulso. Desliga a mola para não aplicar o recuo duas vezes.
	_push[i] = 0.0
	_push_v[i] = 0.0


## Atrito cinético até parar. Avaliado pelo tempo desde o contato, inclusive
## quando a simulação pula o quadro exato da colisão.
static func _slide(speed: float, duration: float, clearance: float, friction: float = 0.54) -> float:
	var decel := maxf(0.01, friction) * GRAVITY
	var elapsed := clampf(duration, 0.0, absf(speed) / decel)
	return signf(speed) * minf(maxf(0.0, clearance), elapsed * (absf(speed) - 0.5 * decel * elapsed))


## A pose de quem cai agora: o roteiro até a última batida, depois a pose de descanso `rest`.
func _fall_pose(rest: Dictionary) -> Dictionary:
	var r: Rig2D = rigs[int(_fall["i"])]
	var t := _end_t
	if _fall.has("body"):
		var body: Ragdoll = _fall.body
		var current := body.sample(t)
		_fall.hip = float(_fall.px) + float(current.x) * r.dir
		if body.landed >= 0.0:
			_fall.end = body.landed
		elif body.wall and body.contact >= 0.0:
			_fall.end = body.contact
		# Impulso vertical externo, por exemplo ao receber uma nova pancada.
		if float(_fall.land) >= 0.0 and t >= float(_fall.land):
			var elapsed := t - float(_fall.land)
			var speed := sqrt(2.0 * GRAVITY * maxf(0.0, float(_fall.bounce)))
			current.y = maxf(0.0, elapsed * (speed - 0.5 * GRAVITY * elapsed))
		if body.landed >= 0.0:
			# Apagado, mas respirando: o peito continua subindo devagar.
			current["rib"] = 0.62 * sin((t - body.landed) * 2.3) * smoothstep(0.7, 1.6, t - body.landed)
		return current
	var p: Dictionary = (_fall["from"] as Dictionary).duplicate()
	var hip := float(_fall["hip"])
	var lying := true
	for f: Dictionary in _fall["ph"]:
		var a := float(f["at"])
		var d := maxf(0.001, float(f["dur"]))
		var u := clampf((t - a) / d, 0.0, 1.0)
		match String(f["ease"]):
			"in":
				u = u * u
			_:
				u = smoothstep(0.0, 1.0, u)
		var to: Dictionary = f["to"]
		for k: String in to:
			# O peso deixa a sola aos poucos. O joelho recebe a carga
			# antes de a pelve pousar nas interrupções por lesão na perna.
			var weight := smoothstep(0.15, 0.94, u) if k == "sit" else u
			p[k] = lerpf(float(p.get(k, 0.0)), float(to[k]), weight)
		if u < 1.0:
			hip = float(f["a"]) - r.pivot_x(p, String(f["pivot"]))
			lying = false
			break
	if lying:
		p = rest.duplicate()
	p["x"] = (hip - float(_fall["px"])) * r.dir
	# O corpo quica um pouco na lona e assenta.
	var land := float(_fall["land"])
	p["y"] = 0.0
	if land >= 0.0 and t > land:
		var tau := t - land
		if lying:
			p.x += r.dir * _slide(float(_fall.drift), t - maxf(land, float(_fall.end)), float(_fall.clearance), float(_fall.get("friction", 0.54)))
		# Voo curto em unidades do corpo. A segunda colisão dissipa a
		# maior parte da velocidade. O quadril nunca atravessa a lona.
		var velocity := sqrt(2.0 * GRAVITY * maxf(0.0, float(_fall["bounce"])))
		for collision in 2:
			var flight := 2.0 * velocity / GRAVITY
			if tau < flight:
				p.y = maxf(0.0, velocity * tau - 0.5 * GRAVITY * tau * tau)
				break
			tau -= flight
			velocity *= 0.3
	return p


## Quem está caindo agora (o roteiro manda nele), ou -1.
func _falling() -> int:
	if _fall.is_empty() or not _ended or _ann > 0.0 or not replay.is_empty():
		return -1
	return int(_fall["i"])


## Depois das molas: as juntas do roteiro vão direto para a pose da queda, e cada batida na lona toca
## o som, treme a tela e dá o tranco na cabeça, nos braços e nas pernas soltas.
func _fall_drive(i: int, tp: Dictionary) -> void:
	var r: Rig2D = rigs[i]
	var v: Dictionary = _pv[i]
	if _fall.has("body"):
		for k: String in Ragdoll.BODY:
			r.pose[k] = float(tp.get(k, 0.0))
			v[k] = 0.0
		r.pose.fall_mix = 1.0
		r.pose.fall_height = tp.fall_height
		_fall_contacts(_fall, _end_t)
		return
	var ph: Array = _fall["ph"]
	for n in range(int(_fall["done"]) + 1, ph.size()):
		var f: Dictionary = ph[n]
		var end := float(f["at"]) + float(f["dur"])
		if _end_t < end:
			break
		_fall["done"] = n
		var imp: Dictionary = f.get("imp", {})
		if imp.is_empty():
			continue
		var load := sqrt(maxf(0.0, float(imp.get("y", 0.015))) / 0.1) / r.inertia
		r.secondary_impact(load * (-1.0 if bool(imp.get("fence", false)) else 1.0), "mat")
		if imp.has("y"):
			_fall["land"] = end
			var transfer := clampf((0.69 + 0.34 * float(_fall.energy)) / r.inertia, 0.5, 1.42)
			_fall["bounce"] = minf(0.075, float(imp["y"]) * transfer * 0.64)
			var recoil := (1.0 if _ko_kind % 2 == 0 else -1.0) * 105.0 * transfer
			_jolt(i, {"head": -recoil, "na_s": recoil, "fa_e": -0.7 * recoil})
		_shake = maxf(_shake, float(imp.get("shake", 0.3)))
		_sound(String(imp.get("s", "queda_lona")), float(imp.get("db", -6.0)), "lona", 0.2, 0.04)
		if bool(imp.get("fence", false)):
			_fence_wob = 1.0
		if n == ph.size() - 1:
			# Na última batida as pernas também soltam: o tranco delas sai já pelas molas.
			for k: String in FALL_LEGS:
				v[k] = 0.0
		_jolt(i, imp.get("jolt", {}))
	var legs := int(_fall["done"]) < ph.size() - 1
	for k: String in FALL_DRIVEN:
		if tp.has(k):
			r.pose[k] = float(tp[k])
			v[k] = 0.0
	if legs:
		for k: String in FALL_LEGS:
			if tp.has(k):
				r.pose[k] = float(tp[k])
				v[k] = 0.0


## Os golpes depois do apagão chegando na cabeça de quem está caído: impacto, tranco, som e sangue.
func _tick_follow() -> void:
	if not _ended or _method != "KO" or _follow <= 0 or _winner < 0 or not replay.is_empty():
		return
	while _follow_hit < _follow and _end_t >= _blow_at(_follow_hit) + POUNCE_STEP * 0.57:
		_follow_hit += 1
		var rd: Rig2D = rigs[1 - _winner]
		var j := rd.joints(0.0, 0.0, 1.0)
		var hp: Vector2 = j["head"]
		var pw := 0.55
		rd.flash = 0.06
		_jolt(1 - _winner, {"head": -260.0, "torso": -40.0})
		var striker := (rigs[_winner] as Rig2D).joints(0.0, 0.0, 1.0)
		var hand: Vector2 = striker.na_wr if hp.distance_squared_to(striker.na_wr) < hp.distance_squared_to(striker.fa_wr) else striker.fa_wr
		var touched := hand.distance_squared_to(hp) < 0.79 * 0.79
		if touched:
			var offset := _skin_frame(rd, j, "head").affine_inverse() * hand
			_fx.append({"t": 0.0, "kind": "hit", "x": hand.x, "y": -hand.y, "pw": pw, "z": "head", "v": -rd.dir,
				"side": 1 - _winner, "local": offset, "slope": 0.86})
			_emit_sweat(1 - _winner, hand, "head", pw, 0.86, rd.sheen * 0.54, _act_n + _follow_hit, false)
		if touched and rd.cut > 0.0 and AppSettings.injuries == 0:
			rd.bleed = minf(1.0, rd.bleed + 0.08)
			(rigs[_winner] as Rig2D).glove_blood = minf(0.85, (rigs[_winner] as Rig2D).glove_blood + 0.1)
			var sd := _rng.randi() % 1000
			if rd.bleed > 0.09:
				var spray := {"t": 0.0, "kind": "blood", "x": hand.x, "y": -hand.y, "angle": 0.82, "film": true,
					"pw": minf(0.5, rd.bleed), "v": -rd.dir, "seed": sd}
				_liquid_origin(rd, spray)
				_fx.append(spray)
		_shake = maxf(_shake, 0.35)
		_hype = 1.0
		_sound("gnp", -7.0, "hit", 0.05, 0.05)


## Vida: balanço da base, cabeça do boxeador, mãos caindo com o cansaço.
func _life(s: Dictionary, poses: Array) -> void:
	var pos := String(s["pos"])
	for i in 2:
		var r: Rig2D = rigs[i]
		var p: Dictionary = poses[i]
		p["cloth"] = r.waist_tension(p)
		var m: Dictionary = r.manner
		var tired := minf(1.0, float(_strain[i]) + 0.15 * r.guard_load + 0.11 * r.residual)
		var character: Vector3 = _temper[i]
		var focus := character.x
		var risk := character.y
		var discipline := character.z
		var bn := (1.0 - 0.55 * r.leg_dmg) * float(m["bounce"]) * (1.0 - 0.6 * tired) * (1.0 - 0.5 * r.bruise)
		bn *= 1.0 - 0.37 * r.sting
		var sw := float(m["sway"])
		var t := float(_rhythm_phase[i]) + float(m["phase"])
		var ld := r.lead()
		var rr := r.rear()
		r.feet_tap["nl"] = 0.0
		r.feet_tap["fl"] = 0.0
		# Piscada a cada três ou quatro segundos (cada um no seu tempo) e a boca que abre com o
		# cansaço, no ritmo da respiração.
		var bp := _time * (0.27 + 0.035 * float(i)) + float(m["phase"]) * 0.37
		# Fechamento rápido, abertura mais lenta. Variar o intervalo sem
		# sorteio e evitar piscar voluntariamente em plena troca.
		var rest := 1.0 - smoothstep(0.08, 0.69, _eng)
		var pivot := 0.13 + 0.42 * _hash01(floori(bp), i)
		var t_eye := (fposmod(bp, 1.0) - pivot) / (0.27 + 0.035 * float(i))
		r.blink = smoothstep(-0.052, -0.006, t_eye) * (1.0 - smoothstep(0.022, 0.122 + 0.053*tired, t_eye)) * rest
		# Quem bate aperta o olho mirando até o contato e solta depois (1.75).
		r.effort = 0.0
		if String(_act.get("type", "")) in ["golpe", "gnp"] and int(_act.get("side", -1)) == i:
			var ap := float(_act.get("p", 0.0))
			var at := _contact_time(String((_act.get("b", {}) as Dictionary).get("k", "")))
			r.effort = smoothstep(0.02, at * 0.8, ap) * (1.0 - smoothstep(at + 0.06, at + 0.32, ap))
		if pos == "clinch" and not _between:
			# No clinch os dois fazem força o tempo todo; quem está preso na nuca, mais.
			r.effort = maxf(r.effort, (0.55 if _plum == 1 - i else 0.28) + 0.12 * sin(_time * 1.3 + float(i) * 2.0))
		if bool(m.get("stare", false)):
			r.blink = 0.0
		# O susto fecha os olhos depois do contato. Um atleta mais sereno
		# retoma a atenção antes. Na disputa no chão a tensão vem da pegada.
		if r.ko:
			r.blink = 1.0
		elif pos == "chao" and _act.get("type", "") in ["fin", "aperta"]:
			var tension := float(_act.b.get("tension", 0.35))
			r.effort = (0.36 + tension * 0.43) * (0.94 + 0.06 * sin(float(_breath_phase[i]) * 2.0))
		elif _last_target[i] == "head":
			var elapsed := _time - float(_read_at[i])
			if elapsed >= 0.0 and elapsed < 0.28:
				var guard_blink := 1.0 - smoothstep(0.046, 0.194 - focus * 0.066, elapsed)
				r.blink = maxf(r.blink, guard_blink * minf(1.0, r.residual * 2.2 + r.flash))
		# Quem fala com o adversário o tempo todo: de tempos em tempos, umas frases curtas.
		r.talk = 0.0
		if bool(m.get("talk", false)) and pos != "chao" and _act.is_empty() and not r.ko:
			var tw := fmod(_time * 0.21 + float(m["phase"]) * 0.13, 1.0)
			if tw < 0.28:
				r.talk = maxf(0.0, sin(_time * 11.0 + float(i))) * sin(PI * tw / 0.28)
		if pos == "solto" and not boxing and not r.ko and _acting.playing(i) != "":
			var mien := Acting.pose(_acting.cue(i))
			r.talk = maxf(r.talk, mien.talk)
			r.smirk = maxf(r.smirk, mien.smile)
		# Inspiração curta, expiração mais longa. O ombro acompanha a caixa torácica com atraso.
		var phase := float(_breath_phase[i])
		var breath := sin(phase + 0.22 * sin(phase)) - 0.38 * r.effort
		var shoulder := sin(phase - 0.48) * (1.5 + 2.7 * tired)
		p["rib"] = breath * (0.48 + 0.68 * tired) * (1.0 - 0.45 * r.body_dmg)
		p["rib"] *= 1.0 - 0.33 * r.winded
		p["spine"] = 3.0 * breath + 6.0 * r.body_dmg + 5.5 * r.winded
		p["nl_pivot"] = 0.0
		p["fl_pivot"] = 0.0
		r.gasp = maxf(smoothstep(0.3, 0.75, tired), r.winded) * (0.55 + 0.45 * breath) if not r.ko else 0.0
		if pos == "solto" and not _between:
			# A guarda pesa depois de uma sequência. Entre ataques, a cabeça sai
			# da linha e a outra mão busca a têmpora antes de recuperar a base.
			if _act.is_empty() or _act.get("type") in ["estudo", "move", "pausa"]:
				_travel_load(p, r, i, tired)
				# Quem recebeu o golpe cobre aquela linha quando sai da troca.
				# A mão mede a distância apenas no espaço livre. No raio curto
				# a proteção fica junto do rosto e não invade a outra guarda.
				var wait_s := _time - float(_read_at[i])
				var recovery := (1.0 - smoothstep(0.38, 1.87 + tired, wait_s)) * (1.0 - _eng * 0.7)
				var caught := String(_last_target[i])
				var watch_line := _response.guard[i]
				if not boxing and not AppSettings.reduce_motion:
					var remembered := watch_line.z if caught == "body" else (watch_line.w if caught in ["leg","legs"] else watch_line.y)
					recovery *= 0.16 + 0.84 * smoothstep(0.0, 0.47, remembered)
				# Mede a distância, recolhe a mão, refaz a guarda. Ritmos
				# independentes evitam que os dois se mexam em sincronia.
				var watch := 1.0 - smoothstep(0.09, 0.81, r.residual)
				var observe := (1.0 - _eng) * watch * (1.0 - 0.61 * tired)
				observe *= 1.0 - 0.84 * maxf(watch_line.x, watch_line.y)
				var soft_feint := 0.0 if direct_side() >= 0 else pow(maxf(0.0, sin(t * (1.41 + risk * 0.72) + sin(t * 0.81))), 4.0)
				var bob := sin(2.31 * t + 0.73 * sin(t * 1.87))
				_add(p, {ld + "a_s": 16.0, ld + "a_e": -23.0, "tw": 7.0, "head": 2.0}, soft_feint * observe * (0.4 + risk))
				_add(p, {rr + "a_s": 4.5, rr + "a_e": 5.0, "head": 2.7, "spine": 1.5}, discipline * (1.0 - tired))
				_add(p, {"tw": 6.5, "head": -3.8, "torso": 3.7, "rib": 0.35}, bob * (1.0 - focus) * watch)
				if r.winded > 0.02:
					_add(p, {"torso": 6.6, "head": -3.2, rr + "a_s": -9.8, ld + "a_e": 5.5, "rib": -0.4}, r.winded)
				if r.sting > 0.02:
					var test := r.sting * (0.5 + 0.5 * smoothstep(-0.55, 0.82, sin(t * 3.18)))
					_add(p, {ld + "l_k": 9.0, ld + "l_h": -4.3, rr + "l_k": 5.0, "x": -0.135}, test)
				if caught == "head":
					_add(p, {rr + "a_e": 13.0, rr + "a_s": 7.0, "head": 5.7, "tw": -9.0, "crouch": 0.085}, recovery)
				elif caught == "body":
					_add(p, {ld + "a_s": -13.0, ld + "a_e": 9.0, "torso": 5.2, "rib": -1.6}, recovery)
				elif caught in ["leg", "legs"]:
					_add(p, {ld + "l_k": 8.0, ld + "l_h": -4.2, "x": -0.095, "torso": 2.8}, recovery)
				var face := 1.0 if i == 0 else -1.0
				var probe := maxf(0.0, face * _range_beat.x) * (1.0 - recovery) * (1.0 - 0.54 * tired)
				var read := maxf(0.0, -face * _range_beat.y)
				if probe > 0.0 or read > 0.0:
					var extent := 1.0 if int(s.dist) == 0 else 0.59
					r.style_motion.read_range(p, ld, extent * probe, read * (1.0 - 0.46 * tired), bool(s.cage))
				var elapsed := _time - float(_threw_at[i])
				var protect := 1.0 - smoothstep(0.44, 1.08 + 0.21 * tired, elapsed)
				if protect > 0.0:
					_add(p, {ld + "a_s": 5.0, ld + "a_e": 9.0, rr + "a_e": 8.0,
						"head": 4.0, "torso": -2.0, "x": -0.091}, protect)
				var cover := r.residual * (0.66 + 0.34 * sin(phase + 0.4))
				var roll := sin(t * 1.37 + float(i)) * (0.22 + cover)
				p["tw"] = float(p.get("tw", 0.0)) + 9.0 * roll
				p["head"] = float(p.get("head", 0.0)) + 8.0 * cover - 4.0 * roll
				p["torso"] = float(p.get("torso", 0.0)) + 5.0 * cover
				p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) - 19.0 * r.guard_load + 4.0 * roll
				p[rr + "a_e"] = float(p.get(rr + "a_e", 0.0)) + 9.0 * cover - 11.0 * r.guard_load
			# Transfere o apoio para trás e recolhe o cotovelo sobre a costela marcada.
			var load_back := r.leg_dmg * (0.65 + 0.35 * sin(t * 2.1))
			p[ld + "l_k"] = float(p.get(ld + "l_k", 0.0)) + 11.0 * load_back
			p["x"] = float(p.get("x", 0.0)) - 0.16 * load_back
			p[rr + "a_s"] = float(p.get(rr + "a_s", 0.0)) - 12.0 * r.body_dmg
			p["torso"] = float(p.get("torso", 0.0)) + 5.0 * r.body_dmg
			# Respiração de quem está de pé: o peito e os ombros sobem e descem, sempre.
			var drop := tired * (1.0 - r.effort)
			p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + shoulder - 9.0 * drop
			p[rr + "a_s"] = float(p.get(rr + "a_s", 0.0)) + 0.72 * shoulder - 4.0 * drop
			p["torso"] = float(p.get("torso", 0.0)) - 1.35 * breath + 4.5 * drop
			p["head"] = float(p.get("head", 0.0)) + 1.1 * sin(phase - 0.32) - 2.4 * drop
			p["tw"] = float(p.get("tw", 0.0)) + 3.3 * sin(phase - 0.6) * (1.0 - r.effort)
		if pos == "solto" and not _between:
			match r.family():
				"boxe":
					var rhythm := 1.0 - 0.86 * _eng if _act.get("type") != "golpe" else 0.08
					r.style_motion.boxing_rhythm(p, ld, t, bn, sw, tired, rhythm)
				"dutch":
					# Guarda fechada, andando para a frente, sem pressa.
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.03 * bn * sin(t * 5.0)
					p["x"] = float(p.get("x", 0.0)) + 0.28 * sin(t * 1.1)
					p["head"] = float(p.get("head", 0.0)) + 3.0 * sin(t * 2.2)
					p[ld + "a_e"] = float(p.get(ld + "a_e", 0.0)) + 5.0 * sin(t * 5.0)
				"thai":
					# Marcha: a perna da frente bate no chão no ritmo e a mão longa mede a distância.
					var beat := pow(maxf(0.0, sin(t * 3.4)), 3.0)
					r.feet_tap[ld + "l"] = 0.13 * beat * bn
					p["crouch"] = float(p.get("crouch", 0.0)) - 0.04 * beat
					p["torso"] = float(p.get("torso", 0.0)) - 3.0 * beat
					p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + 9.0 * sin(t * 1.7)
					p[ld + "a_e"] = float(p.get(ld + "a_e", 0.0)) - 16.0 * maxf(0.0, sin(t * 1.7))
					p["x"] = float(p.get("x", 0.0)) + 0.12 * sin(t * 1.2)
				"karate", "tkd":
					# Pulinho na ponta dos pés, entrando e saindo.
					var hop := absf(sin(t * 7.2))
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.09 * bn * (1.0 - hop)
					r.feet_tap["nl"] = 0.05 * bn * hop
					r.feet_tap["fl"] = 0.05 * bn * hop
					p["y"] = float(p.get("y", 0.0)) + 0.05 * bn * hop
					p["x"] = float(p.get("x", 0.0)) + (0.5 if r.family() == "tkd" else 0.38) * sin(t * 2.1)
					p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + 6.0 * sin(t * 3.6)
				"capoeira":
					# Ginga: o corpo vai de um lado ao outro, um braço protege enquanto o outro abre.
					var g := sin(t * 2.6)
					p["x"] = float(p.get("x", 0.0)) + 0.75 * g
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.14 * absf(g)
					p["torso"] = float(p.get("torso", 0.0)) + 9.0 * g
					p[ld + "a_s"] += 34.0 * g
					p[rr + "a_s"] -= 34.0 * g
					p[ld + "a_e"] -= 20.0 * g
					p["head"] = float(p.get("head", 0.0)) - 6.0 * absf(g)
				"wrestler":
					# Base baixa, mãos ciscando, e de vez em quando a ameaça de entrar nas pernas.
					var lvl := pow(maxf(0.0, sin(t * 0.9 + float(i))), 8.0)
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.04 * bn * sin(t * 5.0) + 0.22 * lvl
					p["torso"] = float(p.get("torso", 0.0)) + 12.0 * lvl
					p[ld + "a_e"] += 15.0 * sin(t * 3.9)
					p[rr + "a_e"] += 13.0 * sin(t * 3.9 + 1.6)
					p["head"] = float(p.get("head", 0.0)) + 5.0 * sin(t * 2.4)
					p["x"] = float(p.get("x", 0.0)) + 0.22 * sin(t * 1.5)
				"kick":
					# Kickboxing: passinhos leves para dentro e para fora, a mão da frente tateando.
					var st2 := sin(t * 4.6)
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.045 * bn * st2
					p["x"] = float(p.get("x", 0.0)) + 0.3 * sin(t * 1.9)
					r.feet_tap[ld + "l"] = 0.05 * bn * maxf(0.0, st2)
					p[ld + "a_e"] = float(p.get(ld + "a_e", 0.0)) - 14.0 * pow(maxf(0.0, sin(t * 2.3)), 4.0)
					p["head"] = float(p.get("head", 0.0)) + 4.0 * sw * sin(t * 2.3)
				"kyokushin":
					# Kyokushin: parado na frente do outro, ombros balançando, joelhos soltos.
					p["tw"] = float(p.get("tw", 0.0)) + 8.0 * sin(t * 2.0)
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.05 * bn * absf(sin(t * 2.0))
					p["x"] = float(p.get("x", 0.0)) + 0.16 * sin(t * 0.9)
					p[ld + "a_e"] += 5.0 * sin(t * 2.0)
					p[rr + "a_e"] -= 5.0 * sin(t * 2.0)
				"greco":
					# Greco: mãos abertas buscando o underhook, cabeça baixa, andando para a frente.
					var reach := pow(maxf(0.0, sin(t * 1.7 + float(i))), 3.0)
					p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + 14.0 * reach
					p[ld + "a_e"] = float(p.get(ld + "a_e", 0.0)) - 24.0 * reach
					p[rr + "a_s"] = float(p.get(rr + "a_s", 0.0)) + 8.0 * sin(t * 3.1)
					p["torso"] = float(p.get("torso", 0.0)) + 5.0 * reach
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.03 * bn * sin(t * 4.2)
					p["x"] = float(p.get("x", 0.0)) + 0.18 * sin(t * 1.2)
				"sumo":
					# Sumô: pesado, quase parado; de tempos em tempos a mão aberta empurra o ar (tsuppari)
					# e o peso vai para a frente como na saída do tachiai.
					var push := pow(maxf(0.0, sin(t * 1.3 + float(i))), 6.0)
					p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + 22.0 * push
					p[ld + "a_e"] = float(p.get(ld + "a_e", 0.0)) - 34.0 * push
					p["torso"] = float(p.get("torso", 0.0)) + 6.0 * push
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.025 * bn * sin(t * 2.4)
					p["x"] = float(p.get("x", 0.0)) + 0.25 * push
				"sambo":
					# Sambo: ameaça de entrar na pegada e de trocar de nível.
					var lvl2 := pow(maxf(0.0, sin(t * 1.1 + float(i))), 6.0)
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.035 * bn * sin(t * 4.6) + 0.14 * lvl2
					p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + 12.0 * sin(t * 2.9)
					p[ld + "a_e"] = float(p.get(ld + "a_e", 0.0)) - 16.0 * maxf(0.0, sin(t * 2.9))
					p["head"] = float(p.get("head", 0.0)) + 3.0 * sin(t * 2.2)
					p["x"] = float(p.get("x", 0.0)) + 0.2 * sin(t * 1.4)
				"judo":
					# Em pé, as mãos buscando a pegada, uma de cada vez.
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.03 * bn * sin(t * 4.4)
					p[ld + "a_s"] += 10.0 * sin(t * 3.1)
					p[ld + "a_e"] -= 20.0 * maxf(0.0, sin(t * 3.1))
					p[rr + "a_s"] += 10.0 * sin(t * 3.1 + PI)
					p[rr + "a_e"] -= 18.0 * maxf(0.0, sin(t * 3.1 + PI))
					p["x"] = float(p.get("x", 0.0)) + 0.16 * sin(t * 1.3)
				"bjj":
					# Pé no chão, pouca pressa, mãos abertas medindo.
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.025 * bn * sin(t * 3.8)
					p[ld + "a_e"] += 10.0 * sin(t * 2.3)
					p[rr + "a_e"] += 8.0 * sin(t * 2.3 + 1.2)
					p["x"] = float(p.get("x", 0.0)) + 0.14 * sin(t * 0.9)
				_:
					p["crouch"] = float(p.get("crouch", 0.0)) + 0.055 * bn * sin(t * 5.5)
					p["head"] = float(p.get("head", 0.0)) + 4.0 * sw * sin(t * 2.3)
					p["torso"] = float(p.get("torso", 0.0)) + 3.0 * sw * sin(t * 2.3 + 0.6)
					p["x"] = float(p.get("x", 0.0)) + 0.2 * sin(t * 1.6)
					p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) + 4.0 * sin(t * 2.75)
			if r.fem:
				# Lutadora: o ritmo sai do quadril, que gira um pouco a cada passinho, e a cabeça
				# acompanha; a base é mais estreita (`Rig2D._stance_raw`) e o passo mais leve.
				p["tw"] = float(p.get("tw", 0.0)) + 5.0 * sin(t * 2.4)
				p["head"] = float(p.get("head", 0.0)) + 2.5 * sin(t * 2.4 + 1.1)
				p["crouch"] = float(p.get("crouch", 0.0)) + 0.025 * bn * sin(t * 6.2)
			# Altura das mãos de cada um; quem pressiona pende para a frente.
			var hd := float(m["hands"]) * (1.0 - r.bruise)
			p[ld + "a_s"] += hd
			p[rr + "a_s"] += hd * 0.7
			p["torso"] = float(p.get("torso", 0.0)) + 4.0 * float(m["press"]) + 3.0 * float(m.get("lean", 0.0))
			if boxing:
				_habit(r, p, m, t)
			if not spatial_view and not AppSettings.reduce_motion:
				# O balanço gravado com gente de verdade. No 3D a captura já chega pelo capture_layer.
				var alive := 1.0 if _act.is_empty() or _act.get("type") in ["estudo", "move", "pausa"] else 0.45
				if _act.get("type") == "golpe" and int(_act.get("side", -1)) == i:
					# Quem bate planta o pé: o balanço da guarda some antes do contato.
					alive = 0.0
				alive *= (1.0 - 0.35 * tired) * (1.0 - 0.7 * smoothstep(0.12, 0.6, float(rock[i])))
				_sway_w[i] = lerpf(alive, float(_sway_w[i]), exp(-(18.0 if alive < float(_sway_w[i]) else 6.0) * clampf(_time - float(_sway_t[i]), 0.0, 0.1)))
				_sway_t[i] = _time
				_add(p, GuardCapture.sway(r, float(_rhythm_phase[i]), float(_sway_w[i])), 1.0)
			# Cansaço: as mãos caem, o tronco pesa e o peito sobe e desce.
			for side: String in ["na", "fa"]:
				p[side + "_s"] = float(p.get(side + "_s", 0.0)) - 28.0 * tired
				p[side + "_e"] = float(p.get(side + "_e", 0.0)) - 25.0 * tired
			p["torso"] = float(p.get("torso", 0.0)) + 6.0 * tired + 3.5 * tired * sin(_time * 4.2 + float(i))
			p["head"] = float(p.get("head", 0.0)) + 6.0 * tired
			# Castigo que aparece no corpo: a perna batida quase não apoia, a costela marcada fecha
			# os cotovelos, o rosto machucado sobe a guarda.
			if r.leg_dmg > 0.3:
				var lg := (r.leg_dmg - 0.3) / 0.7
				p[ld + "l_h"] = float(p.get(ld + "l_h", 0.0)) - 9.0 * lg
				p[ld + "l_k"] = float(p.get(ld + "l_k", 0.0)) - 8.0 * lg
				p["torso"] = float(p.get("torso", 0.0)) - 5.0 * lg
				r.feet_tap[ld + "l"] = maxf(float(r.feet_tap[ld + "l"]), 0.07 * lg * pow(maxf(0.0, sin(_time * 2.2 + float(i))), 2.0))
			if r.body_dmg > 0.3:
				var bd := (r.body_dmg - 0.3) / 0.7
				p[rr + "a_s"] = float(p.get(rr + "a_s", 0.0)) - 16.0 * bd
				p[ld + "a_s"] = float(p.get(ld + "a_s", 0.0)) - 9.0 * bd
				p["torso"] = float(p.get("torso", 0.0)) + 7.0 * bd
			if r.bruise > 0.4:
				var br := (r.bruise - 0.4) / 0.6
				p["na_e"] = float(p.get("na_e", 0.0)) + 10.0 * br
				p["fa_e"] = float(p.get("fa_e", 0.0)) + 8.0 * br
				p["head"] = float(p.get("head", 0.0)) + 7.0 * br
			# Balançado: as pernas somem e voltam (o joelho cede de um lado e do outro), a cabeça
			# pende, as mãos caem e ele cambaleia para trás; quem caça vem para a frente.
			var rk := smoothstep(0.12, 0.6, float(rock[i]))
			if rk > 0.0:
				var wob := sin(_time * 3.1 + float(i) * 1.7)
				var wob2 := sin(_time * 4.7 + 0.6)
				p["nl_k"] = float(p.get("nl_k", 0.0)) + 24.0 * rk * maxf(0.0, wob)
				p["fl_k"] = float(p.get("fl_k", 0.0)) + 24.0 * rk * maxf(0.0, -wob)
				p["crouch"] = float(p.get("crouch", 0.0)) + 0.19 * rk * (0.6 + 0.4 * wob2)
				p["torso"] = float(p.get("torso", 0.0)) + 9.0 * rk * wob2
				p["head"] = float(p.get("head", 0.0)) + 14.0 * rk * sin(_time * 2.3 + float(i)) + 8.0 * rk
				p["x"] = float(p.get("x", 0.0)) - 0.35 * rk + 0.25 * rk * sin(_time * 1.9)
				for sd2: String in ["na", "fa"]:
					p[sd2 + "_s"] = float(p.get(sd2 + "_s", 0.0)) - 24.0 * rk
				r.feet_tap[ld + "l"] = maxf(float(r.feet_tap[ld + "l"]), 0.09 * rk * maxf(0.0, wob))
				r.feet_tap[rr + "l"] = maxf(float(r.feet_tap[rr + "l"]), 0.07 * rk * maxf(0.0, -wob))
			var hunt := smoothstep(0.2, 0.6, float(rock[1 - i])) * (1.0 - rk)
			if hunt > 0.0:
				p["torso"] = float(p.get("torso", 0.0)) + 7.0 * hunt
				p["x"] = float(p.get("x", 0.0)) + 0.3 * hunt
				p["crouch"] = float(p.get("crouch", 0.0)) + 0.06 * hunt
		elif pos == "chao":
			p["torso"] = float(p.get("torso", 0.0)) + 2.5 * sin(_time * 2.0 + float(i)) + 2.0 * tired * sin(_time * 4.2)
		else:
			p["x"] = float(p.get("x", 0.0)) + 0.12 * sin(_time * 1.6 + float(i) * 2.0)
			p["crouch"] = float(p.get("crouch", 0.0)) + 0.04 * sin(_time * 3.1 + float(i) * 1.3)
			p["torso"] = float(p.get("torso", 0.0)) + 3.0 * tired * sin(_time * 4.2 + float(i))
			if pos == "clinch" and _act.get("type", "") in ["", "clinch", "pausa", "move", "estudo"]:
				# Um mesmo impulso une os dois corpos. Quem perde espaço
				# cede primeiro no quadril e mantém o antebraço em contato.
				var owner := _plum if _plum >= 0 else _tie_owner
				var pinned := bool(s.get("cage", false))
				if owner < 0:
					owner = 0 if _cage_side > 0.0 else 1
				_clinch_pressure(p,r,i,owner,pinned,tired)
			if pos == "clinch" and _act.is_empty():
				# Briga no clinch: os braços trocam por dentro (a disputa do underhook), a cabeça
				# empurra a do outro e o quadril entra; quem cansou briga menos.
				var cper := (1.3 + 0.35 * float(i)) * (1.0 + 0.5 * tired)
				var cc := _time / cper + 0.5 * float(i)
				var ck := int(floor(cc))
				var cu := cc - float(ck)
				var cenv := smoothstep(0.0, 0.35, cu) * (1.0 - smoothstep(0.6, 1.0, cu)) * (1.0 - 0.5 * tired)
				match int(_hash01(ck, 21 + i) * 4.0):
					0:
						_add(p, {"na_s": 9.0, "na_e": 8.0, "tw": 9.0, "head": 4.0}, cenv)
					1:
						_add(p, {"fa_s": 9.0, "fa_e": 8.0, "tw": -9.0, "head": 4.0}, cenv)
					2:
						_add(p, {"head": 12.0, "torso": 7.0, "x": 0.14, "crouch": 0.06}, cenv)


## Cacoete de cada lutador, de tempos em tempos: bate as luvas, solta os ombros, estala o pescoço,
## baixa a mão para provocar.
func _habit(r: Rig2D, p: Dictionary, m: Dictionary, t: float) -> void:
	var habit := String(m["habit"])
	if habit == "" or not _act.is_empty():
		return
	var every := float(m["every"])
	var u := fmod(t, every) / 0.9
	if u >= 1.0:
		return
	var k := sin(u * PI)
	match habit:
		"luvas":
			var tap := absf(sin(u * PI * 2.0))
			_mix(p, {"na_s": 58.0, "na_e": 100.0 + 22.0 * tap, "fa_s": 54.0, "fa_e": 104.0 + 22.0 * tap}, k)
		"ombros":
			_add(p, {"na_s": -22.0, "fa_s": -20.0, "tw": 14.0 * sin(u * TAU * 1.5), "head": -6.0}, k)
		"pescoco":
			_add(p, {"head": 16.0 * sin(u * TAU * 1.5), "torso": -3.0}, k)
		"pendulo":
			_add(p, {"x": 0.5 * sin(u * TAU), "crouch": 0.06}, k)
		"mao_baixa":
			var ld := r.lead()
			_mix(p, {ld + "a_s": 14.0, ld + "a_e": 30.0}, k)
			_add(p, {"head": -8.0, "torso": -4.0}, k)
		"aponta":
			# Bate as luvas e aponta a mão da frente para o adversário (1.75).
			var ld2 := r.lead()
			var tap2 := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.3, 0.45, u))
			var point := smoothstep(0.4, 0.55, u) * (1.0 - smoothstep(0.85, 1.0, u))
			_mix(p, {"na_s": 58.0, "na_e": 112.0, "fa_s": 54.0, "fa_e": 112.0}, tap2)
			_mix(p, {ld2 + "a_s": 86.0, ld2 + "a_e": 6.0}, point)
			_add(p, {"head": -5.0, "torso": -6.0}, point)


# --- Lances --------------------------------------------------------------------------------

## Estudo: a movimentação de cada escola entre um ataque e outro, com as fintas que ela ensina. O
## karateca entra e sai num pulo, o taekwondista levanta a perna da frente, o boxeador mergulha e
## mexe o ombro, o tailandês levanta o joelho e mede com a mão longa, o holandês anda para dentro,
## o capoeirista desce na ginga, o lutador de agarre troca de nível e o judoca procura a pegada.
## Os dois se mexem (um puxa, o outro responde mais curto); nada aqui gasta sorteio.
func _study(poses: Array, dirs: Array, b: Dictionary, p: float) -> void:
	var n := int(float(b.get("t", 0.0)) * 10.0)
	var lead := int(b.get("side", -1))
	if lead not in [0, 1]:
		lead = int(b.get("mover", -1))
	if lead not in [0, 1]:
		lead = n % 2
	var room := int(b.get("dist", 1))
	var retreat: bool = b.get("move", "") in ["recuar", "sair"]
	var style := (rigs[lead] as Rig2D).family()
	var v := posmod(n / 2 + int(float((rigs[lead] as Rig2D).manner.phase) * 5.0), 3)
	# A finta de joelho sobe em cima de um apoio parado. De quem está andando o pé de trás ficava para trás e o corpo
	# afundava na passada: andando, a ameaça é da mão ou do passo.
	if not _act.has("apoio"):
		# O passo de lado pesa pouco: quem roda devagar em volta do outro ainda tem um pé inteiro no chão.
		_act["apoio"] = absf(float(_stride_speed[lead])) + 0.3 * absf(float(_side_speed[lead])) < 0.7
	if not bool(_act.apoio) and style in ["thai", "kyokushin", "karate", "tkd", "kick"]:
		v = {"thai": maxi(v, 1), "kyokushin": maxi(v, 1), "karate": 2 if v == 1 else v, "tkd": 2, "kick": 0}[style]
	for i in 2:
		var r: Rig2D = rigs[i]
		var pe: Dictionary = poses[i]
		var dr := float(dirs[i])
		var fatigue := clampf(0.58 * r.winded + 0.42 * float(_strain[i]), 0.0, 1.0)
		var amt := (1.0 - 0.37 * fatigue) * (0.56 if room >= 2 else 1.0)
		if i != lead:
			# Espera o primeiro sinal e então lê ombro, quadril ou nível.
			# Uma finta não recebe contato, dano ou defesa de um golpe futuro.
			var delay := 0.16 + 0.11 * fatigue + (0.055 if room == 0 else 0.0)
			var read := smoothstep(delay, delay + 0.25, p) * (1.0 - smoothstep(0.55, 0.89, p)) * amt
			var reset := smoothstep(0.46, 0.71, p) * (1.0 - smoothstep(0.74, 1.0, p)) * amt
			var low := style in ["wrestler", "sambo", "bjj"] and v != 2
			var kick := (v == 0 and style in ["thai","kyokushin"]) or (style == "tkd" and v != 2) or (style == "kick" and v != 0) or (style == "karate" and v == 1)
			if low:
				_add(pe, _resolve(r, dr, {"x":-0.24,"crouch":0.19,"torso":10.0,"head":-7.0,
					"La_s":14.0,"La_e":-30.0,"Ra_s":-8.0,"Rl_k":9.0}), read)
			elif kick:
				_add(pe, _resolve(r, dr, {"x":-0.16,"torso":-4.5,"Ll_pivot":0.43,
					"Rl_k":10.0,"La_s":12.0,"La_e":-9.0,"Ra_e":10.0}), read)
			else:
				var post := 1.0 if room == 0 else 0.43
				_add(pe, _resolve(r, dr, {"x":-0.115,"tw":-10.0,"head":3.0,"Ra_s":7.0,
					"La_s":17.0*post,"La_e":-28.0*post,"crouch":0.078}), read)
			_add(pe, _resolve(r, dr, {"x":0.072,"tw":5.0,"Ll_k":6.5,"Ra_e":5.0}), reset)
			continue
		var w := sin(PI * clampf(p, 0.0, 1.0)) * amt
		var dart := sin(PI * clampf(p / (0.55 + 0.085 * fatigue), 0.0, 1.0)) * amt
		if retreat:
			_add(pe, _resolve(r, dr, {"x":-0.32,"Rl_k":10.0,"La_e":-19.0,"La_s":8.0}), w)
		match r.family():
			"karate":
				if v == 0:
					# Entra num pulo com a mão da frente esticada e sai antes de o outro responder.
					_add(pe, _resolve(r, dr, {"x": 0.95, "La_s": 22.0, "La_e": -40.0, "torso": 6.0, "y": 0.05}), dart)
					_add(pe, {"x": -0.35}, w * smoothstep(0.5, 0.9, p))
				elif v == 1:
					pe.knee_feint = w
					_add(pe, _resolve(r, dr, {"Ll_h": 34.0, "Ll_k": 62.0, "torso": -6.0}), w)
				else:
					_add(pe, {"x": -0.55, "y": 0.04}, w)
			"tkd":
				if v == 2:
					_add(pe, {"x": 0.6, "y": 0.05}, dart)
				else:
					# A perna da frente sobe dobrada: ameaça o chute e desce sem chutar.
					pe.knee_feint = w
					_add(pe, _resolve(r, dr, {"Ll_h": 62.0, "Ll_k": 96.0, "torso": -10.0, "La_s": -10.0}), w)
			"boxe":
				var q := p
				var first := smoothstep(0.0, 0.25, q) * (1.0 - smoothstep(0.28, 0.57, q)) * amt
				var cross := smoothstep(0.22, 0.496, q) * (1.0 - smoothstep(0.52, 0.86, q)) * amt
				var settle := smoothstep(0.47, 0.74, q) * (1.0 - smoothstep(0.76, 1.0, q)) * amt
				if v == 0:
					_add(pe, _resolve(r,dr, {"Rl_k":11.0,"tw":17.0,"x":-0.149,"La_s":5.0}), first)
					_add(pe, {"crouch":0.23,"head":-3.0,"torso":13.0,"tw":-14.0}, cross)
					_add(pe, _resolve(r,dr, {"Ll_pivot":0.49,"Ll_k":9.0,"tw":-9.0,"x":0.122,"Ra_s":9.0}), settle)
				elif v == 1:
					_add(pe, _resolve(r, dr, {"La_s": 19.0,"La_e":-26.0,"tw":-9.0,"x":0.141}), first)
					_add(pe, _resolve(r, dr, {"La_s":-4.0,"Ra_s":6.0,"tw":13.0,"x":-0.083,"crouch":0.102}), cross)
					_add(pe, {"head":4.0,"torso":-5.2}, settle)
				else:
					_add(pe, _resolve(r,dr, {"Ll_pivot":0.53,"Ll_k":12.0,"x":0.072}), first)
					_add(pe, {"tw":19.0,"x":-0.228,"head":-5.0}, cross)
					_add(pe, _resolve(r,dr, {"Rl_k":8.0,"Ra_s":6.0,"crouch":0.067,"x":-0.131}), settle)
			"thai", "kyokushin":
				if v == 0:
					# O joelho da frente sobe: finta de chute e aviso de que o chute baixo vai ser checado.
					pe.knee_feint = w
					_add(pe, _resolve(r, dr, {"Ll_h": 48.0, "Ll_k": 88.0, "torso": -7.0}), w)
				elif v == 1:
					_add(pe, _resolve(r, dr, {"La_s": 20.0, "La_e": -42.0, "x": 0.2}), w)
				else:
					_add(pe, {"x": 0.35, "torso": -4.0}, w)
			"dutch":
				# Anda para dentro com a guarda fechada, sempre na frente.
				_add(pe, {"x": 0.5 if v != 2 else -0.2, "crouch": 0.06, "head": 4.0}, w)
			"kick":
				if v == 0:
					# Troca de base num pulinho (o switch que vira chute) e volta.
					_add(pe, {"y": 0.08, "tw": 18.0, "x": 0.15}, dart)
				else:
					pe.knee_feint = w
					_add(pe, _resolve(r, dr, {"Ll_h": 30.0, "Ll_k": 50.0, "La_s": 14.0, "La_e": -26.0}), w)
			"capoeira":
				# A ginga desce mais fundo: a mão de trás cobre o rosto e o tronco foge para o lado.
				_add(pe, _resolve(r, dr, {"crouch": 0.32, "torso": 22.0, "head": -10.0, "Ra_s": 30.0, "Ra_e": 40.0, "La_s": -30.0, "x": -0.3}), w)
			"wrestler", "sambo", "bjj":
				if v != 2:
					# Troca de nível: os joelhos descem e as mãos apontam para as pernas do outro.
					_add(pe, _resolve(r, dr, {"crouch": 0.3, "torso": 18.0, "head": -8.0, "La_s": -18.0, "Ra_s": -14.0, "x": 0.25}), dart)
				else:
					_add(pe, _resolve(r, dr, {"La_s": 22.0, "La_e": -30.0, "x": 0.15}), w)
			"judo", "greco", "sumo":
				# Mão aberta procurando a gola, o punho ou o underhook, e o peso vindo para a frente.
				_add(pe, _resolve(r, dr, {"La_s": 34.0, "La_e": -50.0, "Ra_s": 18.0 if v == 1 else 0.0, "Ra_e": -30.0 if v == 1 else 0.0, "x": 0.3, "torso": 6.0}), w)
			_:
				if v == 0:
					_add(pe, _resolve(r, dr, {"La_s": 18.0, "La_e": -24.0, "tw": 9.0, "x": 0.12}), dart)
				elif v == 1:
					_add(pe, {"crouch": 0.18, "torso": 10.0, "x": 0.15}, dart)
				else:
					_add(pe, {"tw": 8.0, "head": -4.0, "x": -0.2}, w)


## Curva de um golpe: 0 → 1 (sai) → segura → 0 (volta).
static func _ext(p: float, a: float = 0.18, b: float = 0.42, c: float = 0.6) -> float:
	if p < a:
		return 0.0
	if p < b:
		return smoothstep(0.0, 1.0, (p - a) / (b - a))
	if p < c:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (p - c) / (1.0 - c))


func _resolve(r: Rig2D, dir: float, over: Dictionary) -> Dictionary:
	var ld := "n" if (dir > 0.0) != r.southpaw else "f"
	var rr := "f" if ld == "n" else "n"
	var o := {}
	for k: String in over:
		var key := k
		if k.begins_with("L"):
			key = ld + k.substr(1)
		elif k.begins_with("R"):
			key = rr + k.substr(1)
		o[key] = over[k]
	return o


## Uma curva por escola, alvo e lado da guarda. As poses de repouso ainda
## vêm do corpo atual em _keyed, mesmo quando os quadros são compartilhados.
func _strike_keys(k: String, r: Rig2D, z: String, dir: float, variant := "") -> Array:
	var key := k + "|" + variant + "|" + r.family() + "|" + z + ("|n" if (dir > 0.0) != r.southpaw else "|f")
	if not _motion_cache.has(key):
		var frames := []
		var code := String(CONTACT[k][0])
		var active := "n" if code.begins_with("L") == ((dir > 0.0) != r.southpaw) else "f"
		var impact := _contact_time(k)
		var start := _strike_phases(k, code, active, r.family(), false)
		var finish := _strike_phases(k, code, active, r.family(), true)
		var moves := _moves_for(k, r, z)
		if variant != "":
			moves = Variation.frames(moves, variant, impact)
		for frame: Array in moves:
			frames.append([frame[0], _resolve(r, dir, frame[1]), start if float(frame[0]) < impact else finish])
		_motion_cache[key] = frames
	return _motion_cache[key]


## Adiantamento relativo dentro de cada intervalo de Hermite. Os limites
## preservam a monotonicidade e a tangente nos quadros de contato e guarda.
## Na volta recolhe o membro antes de desfazer o pivô da base.
static func _strike_phases(k: String, code: String, side: String, school: String, returning: bool) -> Dictionary:
	var opposite := "f" if side == "n" else "n"
	var jab := k.begins_with("jab")
	var arc := k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("overhand")
	var knee := code.ends_with("k")
	var kick := code.ends_with("l")
	var elbow := code.ends_with("e")
	var spin := k in SPINS
	var whip := kick and (school in ["tkd","karate"] or k.contains("chicote") or k.contains("pergunta"))
	var load := 0.06 if jab else (0.17 if arc or spin or kick else 0.125)
	var turn := load if not returning else (-0.08 if spin or arc else -0.036)
	var offsets := {"tw":turn,"x":turn * 0.84,"crouch":turn,"torso":0.55 * turn,"head":-0.034}
	if kick or knee:
		offsets[side+"l_h"] = 0.105 if not returning else (-0.052 if whip else 0.04)
		offsets[side+"l_k"] = (0.166 if whip else 0.105) if returning else (0.124 if knee else (-0.185 if whip else -0.125))
		offsets[opposite+"l_k"] = -0.05 if returning else 0.135
		offsets[side+"a_s"] = 0.06 if returning else -0.065
	else:
		# O gancho leva o cotovelo junto. Na cotovelada a mão já
		# fechou junto ao rosto quando o ombro atravessa o alvo.
		offsets[side+"a_s"] = 0.065 if returning else (-0.04 if arc or spin else 0.058)
		offsets[side+"a_e"] = (0.145 if not elbow else -0.05) if returning else (0.166 if elbow else (-0.025 if arc else -0.149))
		offsets[opposite+"a_s"] = -0.035 if returning else 0.082
		offsets[opposite+"a_e"] = -0.086 if returning else 0.118
		offsets[side+"l_k"] = -0.025 if returning else 0.133
		offsets[opposite+"l_k"] = -0.086 if not returning else 0.059
	return offsets


## Os quadros do golpe para este lutador: karateca e taekwondista dobram o joelho alto no chute e
## avançam mais no soco.
func _moves_for(k: String, r: Rig2D, z: String = "") -> Array:
	var keys: Array = MOVES[k]
	var fam := r.family()
	if z == "body" and k in ["jab", "direto", "gancho", "gancho_tras", "uppercut", "overhand"]:
		# Soco na linha da cintura: troca de nível. Os joelhos dobram, o ombro desce até a altura do
		# fígado e a cabeça sai da linha, em vez de o braço descer sozinho com o corpo em pé.
		keys = keys.duplicate(true)
		for kf: Array in keys:
			var tt := float(kf[0])
			if tt <= 0.0 or tt >= 1.0:
				continue
			var d0: Dictionary = kf[1]
			var amt := 1.0 if tt < 0.7 else 0.45
			d0["crouch"] = float(d0.get("crouch", 0.0)) + 0.36 * amt
			d0["torso"] = float(d0.get("torso", 14.0)) + 13.0 * amt
			d0["head"] = float(d0.get("head", 8.0)) - 8.0 * amt
		return keys
	if fam in ["karate", "tkd"]:
		keys = keys.duplicate(true)
		if k in ["chute_corpo", "chute_alto"]:
			keys[2][1] = KARATE_KICK.duplicate()
			var hit: Dictionary = keys[3][1]
			hit["tw"] = float(hit["tw"]) - 22.0
			hit["torso"] = float(hit["torso"]) * 0.6
		elif k in ["jab", "direto"]:
			for kf: Array in keys:
				var d: Dictionary = kf[1]
				if d.has("x"):
					d["x"] = float(d["x"]) * 1.9
				if d.has("Ll_h"):
					d["Ll_h"] = float(d["Ll_h"]) + 10.0
	elif fam == "capoeira" and k in SPIN_KICKS:
		# Meia-lua de compasso: o tronco desce até as mãos tocarem a lona e a perna roda por cima.
		keys = (MOVES["chute_rodado"] as Array).duplicate(true)
		for kf: Array in keys:
			if float(kf[0]) > 0.2 and float(kf[0]) < 0.7:
				(kf[1] as Dictionary).merge({"torso": 86.0, "crouch": 0.32, "head": -40.0, "La_s": 18.0, "La_e": 4.0, "Ra_s": 34.0, "Ra_e": 8.0}, true)
	elif fam == "boxe" and k in PUNCHES:
		# Boxeador (1.56.0): soca sem se jogar (passo curto), gira mais o quadril no gancho e no
		# upper e tira a cabeça da linha a cada soco, com os joelhos um pouco dobrados.
		keys = keys.duplicate(true)
		for kf: Array in keys:
			if float(kf[0]) <= 0.0 or float(kf[0]) >= 1.0:
				continue
			var db: Dictionary = kf[1]
			if db.has("x"):
				db["x"] = float(db["x"]) * 0.8
			if db.has("tw") and k in ["gancho", "gancho_tras", "uppercut"]:
				db["tw"] = float(db["tw"]) * 1.15
			if db.has("head"):
				db["head"] = float(db["head"]) + 6.0
			db["crouch"] = float(db.get("crouch", 0.0)) + 0.06
	elif fam == "dutch" and k in PUNCHES:
		# Holandês: anda para dentro com a combinação, o tronco por cima da perna da frente.
		keys = keys.duplicate(true)
		for kf: Array in keys:
			if float(kf[0]) <= 0.0 or float(kf[0]) >= 1.0:
				continue
			var dd: Dictionary = kf[1]
			if dd.has("x"):
				dd["x"] = float(dd["x"]) * 1.12
			dd["torso"] = float(dd.get("torso", 0.0)) + 5.0
			dd["crouch"] = float(dd.get("crouch", 0.0)) + 0.04
	elif fam in GRAPPLER_FAMS and k in PUNCHES:
		# Quem veio do agarre soca como quem quer entrar: o braço sai num arco mais alto, o quadril
		# gira pouco, o queixo fica alto e o corpo cai para a frente atrás do soco.
		keys = keys.duplicate(true)
		for kf: Array in keys:
			if float(kf[0]) <= 0.0 or float(kf[0]) >= 1.0:
				continue
			var dg: Dictionary = kf[1]
			if dg.has("tw"):
				dg["tw"] = float(dg["tw"]) * 0.75
			if dg.has("x"):
				dg["x"] = float(dg["x"]) * 1.2
			if dg.has("head"):
				dg["head"] = float(dg["head"]) - 8.0
			dg["torso"] = float(dg.get("torso", 0.0)) + 6.0
			for arm: String in ["La_s", "Ra_s"]:
				if dg.has(arm) and float(dg[arm]) > 80.0:
					dg[arm] = float(dg[arm]) + 10.0
	elif fam in ["thai", "kyokushin"] and k in ["chute_corpo", "chute_alto", "chute_baixo"]:
		# Muay thai: o chute sai sem dobrar o joelho, com o quadril todo virado e na ponta do pé de apoio.
		keys = keys.duplicate(true)
		var hit2: Dictionary = keys[3][1]
		hit2["tw"] = float(hit2.get("tw", 0.0)) + 10.0
		hit2["y"] = float(hit2.get("y", 0.0)) + 0.08
		(keys[2][1] as Dictionary)["Rl_k"] = 10.0
	return _school_touch(keys, k, fam)


## Detalhes de escola em volta do golpe (só no que não bate: o membro que bate e o alcance ficam
## como estão, então o contato continua no lugar). O boxeador solta o reto com a cabeça fora da
## linha e o gancho rolando nos joelhos; o tailandês joga o braço do chute para baixo e cobre com o
## outro; o teep tailandês deita o tronco e a mão da frente cai para equilibrar; o sumotori empurra
## com o corpo todo; o lutador de agarre mergulha no overhand.
func _school_touch(keys: Array, k: String, fam: String) -> Array:
	var add := {}
	var mix := {}
	match fam:
		"boxe":
			if k in ["jab", "direto"]:
				add = {"head": 16.0, "torso": 5.0, "crouch": 0.05}
			elif k in ["gancho", "gancho_tras"]:
				add = {"crouch": 0.1, "head": 9.0}
		"thai", "kyokushin":
			if k in ["chute_corpo", "chute_alto", "chute_baixo", "chute_troca"]:
				var arm := "L" if k == "chute_troca" else "R"
				var other := "R" if arm == "L" else "L"
				mix = {arm + "a_s": -28.0, arm + "a_e": 4.0, other + "a_s": 74.0, other + "a_e": 96.0}
			elif k == "chute_frontal" and fam == "thai":
				add = {"torso": -12.0, "head": 6.0}
				mix = {"La_s": 14.0, "La_e": 18.0}
		"sumo":
			if k in ["jab", "direto"]:
				add = {"torso": 14.0, "crouch": 0.12, "head": -6.0, "x": 0.22}
		"wrestler", "greco", "sambo", "judo":
			if k == "overhand":
				add = {"torso": 8.0, "crouch": 0.08, "head": 6.0}
		"dutch":
			if k in ["gancho", "gancho_tras", "uppercut"]:
				add = {"crouch": 0.06}
	if add.is_empty() and mix.is_empty():
		return keys
	var ct := _contact_time(k)
	keys = keys.duplicate(true)
	for kf: Array in keys:
		var tt := float(kf[0])
		if tt < ct - 0.2 or tt > ct + 0.22 or tt <= 0.0 or tt >= 1.0:
			continue
		var amt := 1.0 if absf(tt - ct) < 0.12 else 0.55
		var d: Dictionary = kf[1]
		for n: String in add:
			# Ângulo que o quadro não diz fica com a guarda (não dá para somar a ela aqui).
			if n in ["x", "y", "crouch"] or d.has(n):
				d[n] = float(d.get(n, 0.0)) + float(add[n]) * amt
		for n: String in mix:
			d[n] = float(mix[n]) if amt >= 1.0 else lerpf(float(d.get(n, mix[n])), float(mix[n]), amt)
	return keys


## A média harmônica das velocidades conserva a direção entre quadros.
## Em inversões, pausas e extremos a tangente zera, sem ultrapassar a pose.
static func _tangent(a: float, b: float) -> float:
	return 2.0 * a * b / (a + b) if a * b > 0.0 else 0.0


func _keyed(pa: Dictionary, r: Rig2D, dir: float, keys: Array, p: float, prepared: bool = false) -> void:
	var i := 0
	while i < keys.size() - 2 and p >= float(keys[i + 1][0]):
		i += 1
	var span := maxf(0.001, float(keys[i + 1][0]) - float(keys[i][0]))
	var u := clampf((p - float(keys[i][0])) / span, 0.0, 1.0)
	var prev := maxi(0, i-1)
	var next := mini(keys.size()-1, i+2)
	var P: Dictionary = keys[prev][1] if prepared else _resolve(r, dir, keys[prev][1])
	var A: Dictionary = keys[i][1] if prepared else _resolve(r, dir, keys[i][1])
	var B: Dictionary = keys[i+1][1] if prepared else _resolve(r, dir, keys[i+1][1])
	var N: Dictionary = keys[next][1] if prepared else _resolve(r, dir, keys[next][1])
	var names := A.keys()
	for n: String in B:
		if not A.has(n):
			names.append(n)
	for n: String in names:
		var additive := n in ["x", "y", "crouch"]
		var rest := 0.0 if additive else float(pa.get(n, 0.0))
		var a := float(A.get(n, rest))
		var b := float(B.get(n, rest))
		var prior := float(P.get(n, rest))
		var following := float(N.get(n, rest))
		if JOINT_SPEED.has(n) or n == "rot":
			prior = a - Rig2D.pose_delta(n, prior, a)
			b = a + Rig2D.pose_delta(n, a, b)
			following = b + Rig2D.pose_delta(n, b, following)
		var slope := (b - a) / span
		var v0 := _tangent((a - prior) / maxf(0.001, float(keys[i][0])-float(keys[prev][0])), slope) if prev != i else 0.0
		var v1 := _tangent(slope, (following - b) / maxf(0.001, float(keys[next][0])-float(keys[i+1][0]))) if next != i+1 else 0.0
		# O peso chega antes do segmento distal, mas todos encontram o mesmo contato.
		var phase := 0.115 if n in ["tw", "x", "crouch"] else (-0.10 if n.ends_with("_e") or n.ends_with("_k") else 0.0)
		if prepared:
			phase = float(keys[i][2].get(n, 0.0))
		var t := u + phase * 16.0 * u*u * (1.0-u)*(1.0-u)
		var eased := t*t*(3.0-2.0*t)
		var value := lerpf(a, b, eased) + span*t*(1.0-t)*((1.0-t)*v0 - t*v1)
		pa[n] = float(pa.get(n, 0.0)) + value if additive else value


static func _mix(p: Dictionary, over: Dictionary, amt: float) -> void:
	if amt <= 0.0:
		return
	for k: String in over:
		var base := float(p.get(k, 0.0))
		if k in ["x", "y", "crouch"]:
			p[k] = base + float(over[k]) * amt
		else:
			p[k] = lerpf(base, float(over[k]), amt)


static func _add(p: Dictionary, over: Dictionary, amt: float) -> void:
	for k: String in over:
		p[k] = float(p.get(k, 0.0)) + float(over[k]) * amt


## As mãos criam espaço antes de os quadris se afastarem. Ao girar, o
## ombro de trás sai da grade antes do da frente. O pé de apoio fica plantado.
func _exit_motion(pa: Dictionary, pd: Dictionary, p: float, route: String, ra: Rig2D, dir: float) -> void:
	var post := smoothstep(0.0, 0.26, p) * (1.0 - smoothstep(0.37, 0.76, p))
	var leave := smoothstep(0.19, 0.57, p) * (1.0 - smoothstep(0.6, 1.0, p))
	var react := smoothstep(0.13, 0.49, p) * (1.0 - smoothstep(0.62, 1.0, p))
	_mix(pa, _resolve(ra, dir, {"La_s": 96.0, "La_e": 22.0, "Ra_s": 81.0, "Ra_e": 57.0}), post)
	_add(pd, {"torso": -9.0, "na_e": -21.0, "fa_s": -8.0, "head": -8.0, "x": -0.32}, react)
	match route:
		"giro":
			var side := 1.0 if ra.lead() == "n" else -1.0
			_add(pa, {"tw": -27.0 * side, "crouch": 0.2, "torso": 9.0}, post)
			_add(pa, {"tw": 29.0 * side, "spine": -8.0, "x": -0.26, "head": -7.0}, leave)
			_add(pd, {"tw": -19.0 * side, "crouch": 0.15, "head": 12.0}, leave)
		"quadro":
			_add(pa, {"torso": -12.0, "tw": -16.0, "head": 8.0, "crouch": 0.12}, post)
			_add(pd, {"x": -0.31, "tw": 16.0, "head": 11.0}, leave)
		_:
			_add(pa, {"x": -0.38, "tw": 11.0, "torso": -9.0}, leave)


## Quem está por baixo carrega o peso, cria o vão e tenta ocupá-lo. O de
## cima reage com atraso. A estabilização termina na mesma guarda.
func _ground_contest(bot: Dictionary, top: Dictionary, p: float, b: Dictionary) -> void:
	var prep := smoothstep(0.0, 0.16, p) * (1.0 - smoothstep(0.19, 0.41, p))
	var push := smoothstep(0.14, 0.48, p) * (1.0 - smoothstep(0.54, 0.95, p))
	var post := smoothstep(0.28, 0.56, p) * (1.0 - smoothstep(0.65, 1.0, p))
	var settle := smoothstep(0.52, 0.71, p) * (1.0 - smoothstep(0.74, 1.0, p))
	var force := (0.92 + 0.19 * float(b.get("hips",0.0))) if b.get("partial",false) else 0.6
	_add(bot, {"fl_k": 18.0, "nl_k": 23.0, "torso": 6.0, "na_e": 12.0}, prep)
	match String(b.get("g", "")):
		"guarda":
			_add(bot, {"nl_h": 21.0, "fl_h": -12.0, "tw": 12.0}, push * force)
		"meia":
			_add(bot, {"fl_h": 23.0, "fl_k": 27.0, "nl_h": -10.0}, post * force)
			_add(top, {"fl_k": 16.0, "tw": -11.0}, push)
		"lateral":
			_add(bot, {"fa_s": 21.0, "na_s": 22.0, "tw": -17.0}, post * force)
		"montada":
			_add(top, {"nl_h": 12.0, "fl_h": -12.0, "y": 0.08}, post)
		"costas":
			_add(bot, {"head": 12.0, "na_e": 22.0, "tw": 14.0}, push)
	match String(b.attempt):
		"postura":
			# O de cima firma uma palma na bacia, recua o quadril
			# e solta o outro punho. A guarda tenta reter o pulso.
			var rise := 1.0 if b.get("ok",true) else 0.44
			_add(top, {"x":-0.29, "y":0.19, "torso":-27.0, "tw":-18.0, "head":10.0,
				"fa_s":51.0, "fa_e":35.0, "nl_h":8.0, "fl_k":-12.0}, push*rise)
			_add(bot, {"y":0.11, "head":15.0, "tw":16.0, "nl_h":-24.0, "fl_k":-25.0, "fa_s":19.0}, post*rise)
			if not b.get("ok",true):
				_add(top, {"torso":17.0, "x":0.16, "head":8.0}, settle)
		"prender":
			var lock := 1.0 if b.get("partial",false) else 0.54
			_add(bot, {"head":14.0, "y":0.17, "tw":-15.0, "na_s":16.0,
				"nl_h":18.0, "fl_h":14.0, "fl_k":-13.0}, push)
			_add(top, {"x":0.29, "torso":26.0, "head":12.0, "y":-0.1,
				"tw":-18.0, "nl_h":-14.0, "fl_h":9.0}, post * lock)
			if not b.get("partial",false):
				_add(top, {"torso":-21.0, "x":-0.24, "fa_s":21.0, "fa_e":13.0}, settle)
		"sobe":
			_add(bot, {"rot": -21.0, "torso": 11.0, "head": 10.0, "tw": -23.0, "na_s": -42.0, "na_e": -25.0, "fl_k": 26.0, "x": -0.22}, push * force)
			_add(top, {"torso": 14.0, "tw": 16.0, "nl_h": 14.0, "x": 0.16, "na_e": -12.0}, post * force)
		"ponte":
			_add(bot, {"y": 0.23, "tw": 30.0, "head": -7.0, "nl_k": 12.0, "fl_h": -16.0}, push * force)
			_add(top, {"y": 0.12, "tw": -22.0, "fa_s": -26.0, "fa_e": -24.0, "nl_h": 19.0, "fl_h": -18.0}, post * force)
			_add(top, {"torso":19.0, "head":-8.0, "x":0.15, "spine":6.0}, post)
			_add(bot, {"fa_s":18.0,"fa_e":-15.0},push)
		"trava":
			_add(top, {"torso": 14.0, "x": 0.21, "tw": 22.0, "nl_h": 21.0}, push)
			_add(bot, {"x": -0.15, "tw": -18.0, "nl_h": 25.0, "nl_k": 31.0, "fa_e": -22.0}, post * force)
	_add(top, {"y": -0.075, "torso": 7.0, "head": 6.0}, settle)
	_add(bot, {"head": -8.0, "tw": 7.0}, settle)


func _body_collision(pa: Dictionary, pd: Dictionary, beat: Dictionary, phase: float, ra: Rig2D, rd: Rig2D) -> void:
	var kind := String(beat.type)
	var meeting := kind == "clinch"
	var sprawled := kind == "queda" and not bool(beat.get("ok", false))
	var at := 0.30 if meeting else (0.32 if sprawled else float(SWITCH.get(kind, 0.5)))
	var load := clampf(float(beat.get("impulse", 0.38)), 0.0, 1.0)
	var shift := clampf(float(beat.get("imbalance", 0.26)), 0.0, 1.0)
	var rebound := clampf(float(beat.get("recoil", 0.16)), 0.0, 1.0)
	var bend := _ext(phase, maxf(0.02, at - 0.08), at + 0.07, at + 0.36)
	if meeting or sprawled:
		# O quadril recua enquanto a cabeça e os braços sustentam a pressão.
		# Quem defende junto à grade cede nos joelhos em vez de recuar mais.
		var wall := bool(beat.get("cage", false))
		_add(pd, {"x": -0.13 if wall else -0.41, "spine": 8.0, "crouch": 0.23 if wall else 0.13,
			"head": -8.0, "tw": -12.0, "rib": -0.28}, bend * (0.31 * load + shift) / rd.inertia)
		_add(pa, {"x": -0.22, "torso": 7.0, "head": -9.0, "crouch": 0.12, "rib": -0.25}, bend * (load * 0.54 + rebound) / ra.inertia)
	elif phase >= at:
		var settle := _ext(phase, at, at + 0.115, at + 0.385)
		_add(pd, {"rib": -0.55, "spine": 8.5, "head": -12.0, "tw": -14.0}, bend * load)
		_add(pa, {"torso": 10.0, "head": -6.5, "rib": -0.38}, settle * load)
	# Uma colisão por lance, mesmo quando a animação repete um quadro.
	if phase >= at and not _act.get("body_hit", false):
		_act.body_hit = true
		rd.secondary_impact(load * (0.62 + shift) / rd.inertia, "body")
		ra.secondary_impact((0.48 * load + rebound) / ra.inertia, "body")
		var target := 1 - clampi(int(beat.side), 0, 1)
		_jolt(target, {"spine": 108.0 * load, "head": -97.0 * shift, "rib": -4.2 * load})
		_jolt(1 - target, {"spine": -66.0 * rebound, "head": 63.0 * rebound, "rib": -3.0 * load})


## O knockdown tem duas saídas. O motor distingue a perseguição
## da recuperação em pé. Em gravações antigas procura o próximo lance.
## Desaba pelo corpo ou pela perna. Usa a mesma sequência do nocaute no lugar
## atingido, a partir da pose do último golpe.
func _give_way(r: Rig2D, data: Dictionary, zone: String, t: float) -> Dictionary:
	if not data.has("from"):
		# Com o pé plantado a perna já saiu dos ângulos da pose. O Ragdoll
		# mediu as juntas de verdade no início da queda.
		data["from"] = (data.body as Ragdoll).start_pose.duplicate()
	var out := {}
	for key: String in Ragdoll.BODY:
		out[key] = float((data.from as Dictionary).get(key, 0.0))
	out["y"] = 0.0
	var at := 0.0
	var phases := _fall_script(5 if zone == "body" else 6)
	for n in phases.size():
		var phase: Dictionary = phases[n]
		var q := clampf((t - at) / float(phase.dur), 0.0, 1.0)
		if q <= 0.0:
			break
		var k := q * q if phase.ease == "in" else smoothstep(0.0, 1.0, q)
		var to: Dictionary = _resolve_front(r, phase.to)
		for key: String in to:
			out[key] = lerpf(float(out.get(key, 0.0)), float(to[key]), k)
		at += float(phase.dur)
		if n == phases.size() - 1 and t >= at and int(data.done) < 0:
			data.done = 0
			_shake = maxf(_shake, float(phase.imp.shake))
			r.secondary_impact(0.55, "mat")
			_sound(String(phase.imp.s), float(phase.imp.db), "lona", 0.2, 0.04)
	return out


## As sequências de queda foram escritas com a perna da frente no lado de cá.
func _resolve_front(r: Rig2D, pose: Dictionary) -> Dictionary:
	if r.lead() == "n":
		return pose
	var out := {}
	for key: String in pose:
		var swapped := key
		if key.begins_with("n") and key.contains("_"):
			swapped = "f" + key.substr(1)
		elif key.begins_with("f") and key.contains("_"):
			swapped = "n" + key.substr(1)
		out[swapped] = pose[key]
	return out


func _knockdown(out: Array, a: int, d: int, p: float) -> void:
	if not _act.has("fall"):
		_act["fall"] = _loose_body(d, -1)
	var data: Dictionary = _act.fall
	var body: Ragdoll = data.body
	var rd: Rig2D = rigs[d]
	# No fígado e na perna ele continua acordado: dobra e protege o lugar
	# atingido, sem o corpo solto de quem levou na cabeça.
	var local := String(_act.b.get("z", ""))
	var sore := local in ["body", "leg", "legs"]
	var frame := _give_way(rd, data, local, p * float(_act.dur)) if sore else body.sample(p * float(_act.dur))
	var pa: Dictionary = out[0][a]
	var pd: Dictionary = out[0][d]
	var pxs: Array = out[1]
	var chase := String(_act.b.get("next_guard", ""))
	if not _act.b.has("next_guard") and not _queue.is_empty() and _queue[0].get("pos") == "chao" and _queue[0].get("top") == a:
		chase = String(_queue[0].get("g", ""))
	_act["chase"] = chase if chase in ["guarda", "lateral"] else ""
	var follow: bool = _act.chase != ""
	if _act.has("count"):
		# Sem perseguição ao solo. O atacante se afasta enquanto o
		# adversário senta, gira sobre o joelho e volta a erguer a guarda.
		_act.chase = ""
		follow = false
		# Em volume há ringue de sobra: ele vai até perto das cordas, volta a pé e chega quando o juiz manda seguir.
		var far := 12.5 if spatial_view else 8.5
		var retreat := smoothstep(0.022, 0.49, p) * (1.0 - smoothstep(0.69 if spatial_view else 0.83, 1.0, p))
		var corner := clampf(float(data.px) + rd.dir * far, -bounds + 1.7, bounds - 1.7)
		pxs[a] = lerpf(float(pxs[a]), corner, retreat)
		_mix(pa, _relaxed(rigs[a]), retreat * 0.87)
		if _act.has("rise"):
			# Quem joga sobe pelo próprio equilíbrio: senta com a mão na lona, acha o joelho e estica as pernas.
			var spent := p * float(_act.dur)
			p = 0.56 * smoothstep(1.1, maxf(1.6, float(_act.get("ready", 2.6))), spent) + 0.43 * float(_act.rise)
		else:
			p = 0.38 * smoothstep(0.13, 0.36, p) + 0.62 * smoothstep(0.36, 0.89, p)
	if not sore:
		pd.fall_height = frame.fall_height
		pd.fall_mix = 1.0 - smoothstep(0.34, 0.53, p)
	var step := smoothstep(0.03, 0.36, p)
	_add(pa, {"x":0.52, "torso":8.0, "head":10.0}, step * (1.0 - smoothstep(0.40, 0.85, p)))
	if follow:
		# A guarda fecha onde o quadril caiu. Uma passada do rival e
		# depois o joelho na lona evitam levantar e derrubar de novo.
		var pair := SubScenes.base_pose(chase)
		var collect := smoothstep(0.38, 0.76, p)
		var enter := smoothstep(0.44, 0.89, p)
		var approach := smoothstep(0.19, 0.82, p)
		var hip := clampf(float(data.px) + float(frame.x) * rd.dir, -bounds + 3.2, bounds - 3.2)
		pxs[d] = lerpf(float(data.px), hip, collect)
		pxs[a] = lerpf(float(pxs[a]), hip + rd.dir * float(pair.T.px), approach)
		var kneel := sin(PI * enter)
		_add(pa, {"crouch":0.42, "torso":18.0, "nl_h":33.0, "nl_k":37.0, "fl_k":32.0}, kneel)
		for key: String in Ragdoll.BODY:
			var low := float(frame[key])
			if key == "na_e" or key == "fa_e":
				low = lerpf(low, 120.0, step)
			pd[key] = lerpf(low, float(pair.B.get(key, 0.0)), collect)
			pa[key] = lerpf(float(pa.get(key, 0.0)), float(pair.T.get(key, 0.0)), enter)
		return
	# Queixo recolhido, palma de trás no piso, um joelho por baixo
	# e extensão da perna da frente. A mão de cima continua cobrindo.
	var recover := 0.0 if local == "body" else smoothstep(0.33, 0.57, p)
	var gather := smoothstep(0.49, 0.60, p)
	var half := smoothstep(0.60, 0.79, p)
	var rise := smoothstep(0.77, 0.99, p)
	var post := _resolve(rd, rd.dir, {"rot":27.0, "torso":7.0, "head":18.0, "tw":-17.0, "sit":1.0,
		"Ra_s":-46.0, "Ra_e":17.0, "La_s":45.0, "La_e":104.0, "Ll_h":101.0, "Ll_k":84.0,
		"Rl_h":69.0 + 47.0 * gather, "Rl_k":19.0 + 98.0 * gather})
	var kneel := _resolve(rd, rd.dir, {"rot":0.0, "torso":36.0, "head":-3.0, "tw":13.0, "sit":0.0,
		"Ra_s":-13.0, "Ra_e":29.0, "La_s":45.0, "La_e":120.0, "Ll_h":93.0, "Ll_k":115.0, "Rl_h":15.0, "Rl_k":123.0})
	for key: String in Ragdoll.BODY:
		var val := lerpf(float(frame[key]), float(post.get(key, frame[key])), recover)
		var transfer := smoothstep(0.56, 0.66, p) if key == "sit" else half
		val = lerpf(val, float(kneel.get(key, 0.0)), transfer)
		pd[key] = lerpf(val, float(pd.get(key, 0.0)), rise)
	pxs[d] = lerpf(float(data.px), float(pxs[d]), smoothstep(0.61, 0.94, p))
	if _act.has("lean"):
		# O tronco tomba para o lado em que ele está perdendo as pernas.
		var tip := float(_act.lean) * rd.dir * smoothstep(0.50, 0.60, p)
		_add(pd, {"torso": 21.0, "head": 13.0, "x": 0.22, "na_s": -24.0, "fa_s": 28.0}, tip)


func _overlay(s: Dictionary, out: Array) -> void:
	var poses: Array = out[0]
	var pxs: Array = out[1]
	var dirs: Array = out[2]
	var type := String(_act["type"])
	var p := float(_act["p"])
	var a := clampi(int(_act["side"]), 0, 1)
	var d := 1 - a
	var b: Dictionary = _act["b"]
	var pa: Dictionary = poses[a]
	var pd: Dictionary = poses[d]
	var ra: Rig2D = rigs[a]
	var rd: Rig2D = rigs[d]
	var pos := String(s["pos"])
	if type in ["clinch", "queda", "mat_return"]:
		_body_collision(pa, pd, b, p, ra, rd)
	match type:
		"finta":
			if _act.get("measure",false):
				var press := smoothstep(0.0,0.29,p)*(1.0-smoothstep(0.56,0.94,p))
				var reset := smoothstep(0.46,0.70,p)*(1.0-smoothstep(0.70,1.0,p))
				_add(pa,_resolve(ra,float(dirs[a]),{"tw":7.2,"torso":2.7,"crouch":0.068,"x":0.107,"Ra_e":5.0}),press)
				_add(pa,{"head":4.5,"x":-0.112,"crouch":0.061},reset)
				if b.get("ok",false):
					var react := smoothstep(0.22,0.55,p)*(1.0-smoothstep(0.63,1.0,p))
					_add(pd,{"na_s":9.0,"fa_s":7.0,"head":-3.0,"x":-0.094},react)
				return
			var pulse := sin(PI * clampf(p, 0.0, 1.0))
			_add(pa, _resolve(ra, float(dirs[a]), {"La_s": 18.0, "La_e": -24.0, "tw": 9.0, "crouch": 0.11, "x": 0.12}), pulse)
			if b.get("ok", false):
				_add(pd, {"na_s": 12.0, "fa_s": 10.0, "head": -5.0, "x": -0.10}, pulse)
		"estudo":
			_study(poses, dirs, b, p)
		"golpe":
			var k := String(b.get("k", "jab"))
			if pos == "chao":
				_gnp(pa, pd, p, b, ra, float(dirs[a]), rd)
				return
			var face := float(dirs[a])
			if k in SPINS and p > SPIN_TURN.x and p < SPIN_TURN.y:
				dirs[a] = -face
			_contact(a, d, k, b, p, float(dirs[a]), face, pa)
			(rigs[a] as Rig2D).slide_max = 0.3 if k not in KICKS and k not in SPINS else 1.2
			if _act.has("step") and pos != "clinch":
				# Passo de entrada: a pelve chega junto com o golpe e fica um pouco depois do contato.
				var at0 := _contact_time(k)
				var env := smoothstep(0.02, at0, p) * (1.0 - 0.6 * smoothstep(at0 + 0.12, 1.0, p))
				pxs[a] = float(pxs[a]) + float(_act["step"]) * face * env
			if MOVES.has(k) and pos != "clinch":
				var at := _contact_time(k)
				var recovery := clampf((p - at) / (1.0 - at), 0.0, 1.0)
				var blocked := not bool(b.get("hit", false)) and _defense(b, rd) in ["check", "block", "cover", "parry"]
				var missed := not bool(b.get("hit", false)) and not blocked
				# A guarda amortece o golpe. No vazio, o peso continua para a frente
				# e o retorno à base leva mais tempo, especialmente no fim do round.
				var carry := sin(PI * recovery)
				var lag := (0.085 if missed else 0.012) + (0.095 if missed else 0.058) * float(_strain[a])
				_keyed(pa, ra, float(dirs[a]), _strike_keys(k, ra, String(b.get("z", "head")), float(dirs[a]), _act.get("tecnica","")), p - lag * carry, true)
				_transfer_weight(pa, ra, k, p, at, float(dirs[a]), bool(b.get("hit", false)))
				if not spatial_view and not AppSettings.reduce_motion:
					_add(pa, GuardCapture.punch(ra, k, String(CONTACT[k][0]), String(b.get("z", "head")), p, at, float(_act.dur), 0.55), 1.0)
					if ra.video_motion and VideoMotion.enabled() and not VideoMotion.library().is_empty():
						var limb := String(CONTACT[k][0])
						var technique := Capture3D.strike_of(k, limb, String(b.get("z", "head")))
						if technique.is_empty() and not ra.boxing:
							technique = Capture3D.kick_of(k, limb)
						VideoMotion.planar(pa, technique, ra.lead() if limb.begins_with("L") else ra.rear(), p, at)
				if k in ["joelhada_puxada", "direto_desvio"]:
					# A mão que abre a guarda não é a que golpeia. Na puxada
					# o antebraço acompanha a cabeça até o joelho recolher.
					var grip := k == "joelhada_puxada"
					var hand := ra.rear() if grip else ra.lead()
					var goal := "nape" if grip else rd.lead() + "a_wr"
					var bind := smoothstep(0.04, 0.23, p) * (1.0 - smoothstep(0.43 if grip else 0.22, 0.68 if grip else 0.39, p))
					if bind > 0.001 and not missed:
						_ik.append({"who":{"A":ra, "D":rd}, "gr":["A", hand + "a", "D", goal, -0.16, 0.04, -1.0],
							"e":face, "w":bind, "direct":true})
						if grip:
							_add(pd, {"torso":11.0, "head":8.0, "crouch":0.18, "x":0.07}, bind)
						else:
							_add(pd, {rd.lead() + "a_s":-15.0, rd.lead() + "a_e":9.0, "tw":-11.0}, bind)
				if recovery > 0.14:
					_recover_stance(pa, a, k, recovery)
				var wind := sin(PI * clampf(p / at, 0.0, 1.0))
				# Só depois do contato a luva encontra resistência. Um bloqueio devolve
				# o punho em direção à guarda antes do ombro recuperar a rotação.
				if blocked and k not in KICKS and k not in SPINS:
					var arm := "La" if String(CONTACT[k][0]).begins_with("L") else "Ra"
					var recoil := smoothstep(0.0, 0.14, recovery) * (1.0 - smoothstep(0.16, 0.5, recovery))
					_add(pa, _resolve(ra, float(dirs[a]), {arm + "_e": 19.0, arm + "_s": -6.0}), recoil)
				var unwind := sin(PI * recovery) * smoothstep(0.0, 0.15, recovery)
				if k in KICKS:
					if not k.begins_with("chute_"):
						_add(pa, _resolve(ra, float(dirs[a]), {"x": -0.11, "crouch": 0.11, "head": 6.0}), wind)
						_add(pa, {"x": 0.14, "crouch": 0.16, "torso": 5.0}, unwind)
				elif k not in SPINS:
					var hand_turn := -1.0 if String(CONTACT.get(k, ["Ra"])[0]).begins_with("L") else 1.0
					_add(pa, {"tw": -11.0 * hand_turn, "crouch": 0.12, "torso": -5.0}, wind)
					_add(pa, {"tw": -14.0 * hand_turn, "head": 8.0, "x": -0.11}, unwind)
				if b.has("intercept"):
					# O contra-ataque desenrola o deslocamento usado para defender.
					var coil := sin(PI * clampf(p / at, 0.0, 1.0))
					var hold := smoothstep(0.0, 0.16, p) * (1.0 - smoothstep(0.21, at, p))
					match String(b.intercept):
						"roll":
							_add(pa, {"crouch": 0.27, "tw": -22.0, "spine": 12.0, "x": 0.11}, coil)
						"parry":
							_add(pa, _resolve(ra, float(dirs[a]), {"La_s": 14.0, "La_e": -24.0, "tw": 12.0}), hold)
						"check":
							_add(pa, {"torso": -9.0, "head": 7.0, "crouch": 0.18, "x": -0.13}, coil)
						_:
							_add(pa, {"head": -14.0, "tw": 21.0, "torso": 7.0, "spine": -12.0}, coil)
					_add(pd, {"torso": 8.0, "x": 0.12, "head": 6.0}, hold)
				elif bool(b.get("ctr", false)):
					_add(pa, {"head": -15.0, "x": -0.25, "tw": -16.0, "crouch": 0.14}, wind)
				if _act.has("entry") and p < at:
					var entry: Dictionary = _act["entry"]
					var drive := smoothstep(0.0, at * 0.82, p)
					for joint: String in ["tw", "torso", "x", "head", "crouch", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "fl_h"]:
						pa[joint] = lerpf(float(entry.get(joint, 0)), float(pa.get(joint, 0)), drive)
				if missed:
					var weight := 0.4 if k == "jab" else 1.0
					_add(pa, {"x": 0.22, "torso": 6.0, "crouch": 0.06}, carry * weight)
				elif blocked:
					_add(pa, {"x": -0.12, "torso": -4.0}, carry)
				_react(pd, rd, float(dirs[d]), b, p)
				if _act.has("other_entry") and p < at*0.82:
					var origin: Dictionary = _act.other_entry
					var blend := smoothstep(0.0,at*0.82,p)
					for key: String in ["tw","torso","spine","x","head","crouch","na_s","na_e","fa_s","fa_e","nl_h","fl_h"]:
						pd[key] = lerpf(float(origin.get(key,0.0)),float(pd.get(key,0.0)),blend)
				return
			var peak := _contact_time(k)
			var e := _ext(p, peak * 0.42, peak, peak + 0.04)
			# Antecipação: recolhe um instante antes de soltar o golpe.
			_add(pa, {"x": -0.22, "crouch": 0.08, "torso": -5.0}, smoothstep(0.0, 0.1, p) * (1.0 - smoothstep(0.12, 0.26, p)))
			if CHAMBER.has(k):
				_mix(pa, _resolve(ra, float(dirs[a]), CHAMBER[k]), smoothstep(0.0, 0.2, p) * (1.0 - e) * (1.0 if p < 0.6 else 0.0))
			var over: Dictionary = STRIKE.get(k, STRIKE["jab"])
			if pos == "clinch":
				over = over.duplicate()
				over["x"] = 0.0
				# O braço volta dobrado ao clinch depois do contato. A pegada
				# do outro lado continua resolvida contra o tronco do oponente.
				var code := String(CONTACT.get(k, [""])[0])
				if code.ends_with("a"):
					var elbow := code + "_e"
					over[elbow] = maxf(112.0, float(over.get(elbow, 0.0)))
					over[code + "_s"] = minf(61.0, float(over.get(code + "_s", 0.0)))
			_mix(pa, _resolve(ra, float(dirs[a]), over), e)
			if pos == "clinch":
				_clinch_strike(pa, pd, ra, rd, b, p, peak)
			_react(pd, rd, float(dirs[d]), b, p)
		"balanca":
			# O pé de trás busca a base. O tronco volta antes da mão
			# da frente, sem oscilar a cabeça de um lado para o outro.
			var load := clampf(0.67 + 0.53 * float(b.get("imbalance", 0.44)), 0.65, 1.16)
			var yield_body := smoothstep(0.0, 0.21, p) * (1.0 - smoothstep(0.24, 0.51, p))
			var plant := smoothstep(0.06, 0.36, p) * (1.0 - smoothstep(0.42, 0.89, p))
			var cover := smoothstep(0.31, 0.66, p) * (1.0 - smoothstep(0.73, 1.0, p))
			_add(pd, _resolve(rd, rd.dir, {"torso":-13.0, "head":-12.0, "x":-0.45, "La_s":-19.0, "Ra_e":-11.0}), load * yield_body)
			_add(pd, _resolve(rd, rd.dir, {"crouch":0.31, "x":-0.57, "Rl_h":-16.0, "Rl_k":25.0,
				"Ll_k":17.0, "spine":9.0, "tw":13.0, "head":17.0, "La_s":-24.0}), load * plant)
			_add(pd, _resolve(rd, rd.dir, {"torso":11.0, "head":7.0, "x":-0.19, "tw":-11.0,
				"Ra_e":14.0, "Ra_s":9.0, "La_e":20.0}), load * cover)
			_add(pa, {"x":0.52, "torso":5.0}, sin(p * PI))
		"kd":
			_knockdown(out, a, d, p)
		"clinch":
			_enter_clinch(pa, pd, ra, rd, b, p)
		"solta":
			_exit_motion(pa, pd, p, String(b.get("exit", "")), ra, float(dirs[a]))
		"disputa":
			_ground_contest(pa, pd, p, b)
		"queda":
			_takedown(pa, pd, p, b, pxs, a, d, dirs)
		"puxa_guarda":
			if p < 0.35:
				_mix(pa, {"na_s": 110.0, "na_e": 40.0, "fa_s": 105.0, "fa_e": 50.0, "torso": 20.0}, p / 0.35)
		"segura_chute":
			# `a` segurou o chute de `d`.
			var hold := smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.55, 0.7, p))
			_mix(pd, _resolve(rd, float(dirs[d]), {"Rl_h": 80.0, "Rl_k": 12.0, "torso": -24.0, "na_s": 60.0, "fa_s": 70.0}), hold)
			_mix(pa, {"na_s": 75.0, "na_e": 70.0, "fa_s": 70.0, "fa_e": 80.0, "torso": 10.0}, hold)
			if p < 0.6:
				pxs[a] = float(pxs[d]) - float(dirs[d]) * -2.8
		"pega_pescoco":
			# Em pé: o outro entra de cabeça baixa, ele joga o quadril para trás e fecha o pescoço.
			# Na segunda metade a cena da finalização assume (no chão).
			if pos != "chao":
				var w3 := smoothstep(0.0, 0.3, p)
				_mix(pd, {"torso": 72.0, "head": 28.0, "crouch": 0.55, "na_s": 62.0, "na_e": 60.0, "fa_s": 50.0, "fa_e": 70.0}, w3)
				_mix(pa, {"torso": 34.0, "head": 14.0, "crouch": 0.3, "x": -0.3}, w3)
				pxs[a] = float(pxs[d]) + float(dirs[d]) * lerpf(absf(float(pxs[a]) - float(pxs[d])), 2.5, w3)
				_grabs = [["A", "na", "D", "chin", 0.0, -0.2, -1.0, 0.15], ["A", "fa", "A", "na_wr", 0.1, 0.1, 1.0, 0.2]]
				_grab_who = {"A": ra, "D": rd}
				_grab_e = float(dirs[a])
				_grab_p = p
		"gnp":
			_gnp(pa, pd, p, b, ra, float(dirs[a]), rd)
		"passa", "repoe":
			_add(pa, {"torso": 8.0, "head": 6.0}, sin(p * PI))
		"levanta":
			_add(pa, {"crouch": 0.2, "torso": 10.0}, sin(p * PI))
		"mat_return":
			# O de baixo tenta levantar: senta, apoia a mão atrás e sobe um joelho; o outro abraça a
			# cintura e devolve à lona (o corte acontece na virada, com o tranco).
			if p < 0.55:
				var u4 := smoothstep(0.0, 0.45, p)
				_mix(pd, {"rot": 26.0, "torso": 22.0, "head": 8.0, "nl_h": 78.0, "nl_k": 96.0, "fl_h": 40.0, "fl_k": 30.0, "na_s": -20.0, "na_e": 20.0, "fa_s": 50.0, "fa_e": 70.0}, u4)
				_mix(pa, {"torso": 46.0, "head": 10.0}, u4)
				var whom := {"A": ra, "D": rd}
				_ik.append({"who": whom, "gr": ["A", "na", "D", "belly", 0.0, 0.0, -1.0], "e": float(dirs[a]), "w": u4, "direct": true})
				_ik.append({"who": whom, "gr": ["A", "fa", "D", "back", 0.0, -0.3, -1.0], "e": float(dirs[a]), "w": u4, "direct": true})
			elif not bool(_act.get("slam", false)):
				_act["slam"] = true
				_shake = 0.5
				_mat_spray(d, float(pxs[d]), 0.8)
		"raspa":
			# Raspagem: o de baixo sobe o quadril e empurra com as pernas; o de cima perde a base e
			# tomba para a frente. Na virada (corte) quem raspou já aparece por cima.
			if p < 0.5:
				var u5 := smoothstep(0.0, 0.5, p)
				_add(pa, {"y": 0.3, "nl_h": 22.0, "fl_h": 18.0, "head": -10.0}, u5)
				_add(pd, {"rot": 36.0, "torso": 16.0, "head": 14.0, "na_s": 30.0, "fa_s": 30.0}, u5)
			else:
				var w5 := 1.0 - smoothstep(0.5, 0.85, p)
				_add(pa, {"torso": 14.0, "y": 0.15}, w5)
				_add(pd, {"head": -12.0, "na_s": 20.0, "fa_s": 20.0}, w5)
				if not bool(_act.get("slam", false)):
					_act["slam"] = true
					_shake = maxf(_shake, 0.3)
					_mat_spray(d, float(pxs[d]), 0.7)
		"fin":
			if _sub.is_empty():
				_submission(pa, pd, p, b, s)
		"aperta":
			if _sub.is_empty():
				_submission(pa, pd, 0.55 + 0.45 * p, b.merged({"lock": true}), s)
		"escapa":
			if _sub.is_empty() or p > 0.42:
				_add(pa, {"x": -0.4, "torso": -12.0, "head": -15.0}, sin(p * PI))
		"fim":
			pass


## Como este lutador se defende do golpe que não entrou, do jeito da escola dele: o boxeador
## esquiva e rola, o tailandês recua o tronco e apara com a canela, o karateca sai do alcance, o
## capoeirista desce na esquiva, o lutador de chão muda de nível.
func _defense(b: Dictionary, rd: Rig2D) -> String:
	if b.has("def"):
		return String(b["def"])
	var z := String(b.get("z", "head"))
	var k := String(b.get("k", ""))
	var n := int(float(b.get("t", 0.0)) * 7.0 + float(k.length()))
	var kick := k.begins_with("chute") or k.begins_with("joelhada")
	if z in ["leg", "legs"]:
		match rd.family():
			"thai", "dutch", "kyokushin":
				return "check"
			"kick":
				return "check" if n % 2 == 0 else "legback"
			"karate", "tkd", "capoeira":
				return "legback"
		return "check" if n % 3 != 2 else "legback"
	if z == "body":
		if kick:
			match rd.family():
				"thai", "kyokushin":
					return "check" if n % 2 == 0 else "cover"
				"wrestler", "greco", "sambo", "judo", "sumo":
					# Quem vem da luta agarrada tenta segurar o chute no corpo.
					return "cover"
				"karate", "tkd":
					return "back" if n % 2 == 0 else "cover"
				"capoeira":
					return "back"
		return "cover"
	match rd.family():
		"boxe":
			return ["slip", "roll", "block"][n % 3]
		"dutch":
			return ["block", "block", "slip"][n % 3]
		"kick":
			return ["block", "slip", "back"][n % 3]
		"kyokushin":
			# Kyokushin aguenta no braço e devolve, quase não sai da linha.
			return ["block", "block", "lean"][n % 3]
		"thai":
			return ["lean", "block", "lean"][n % 3]
		"karate", "tkd":
			return ["back", "parry", "back"][n % 3]
		"capoeira":
			return ["esquiva", "esquiva", "back"][n % 3]
		"wrestler", "bjj", "judo", "greco", "sambo":
			return ["duck", "block", "duck"][n % 3]
		"sumo":
			# Não sai do lugar: aguenta no braço e vem para cima.
			return ["block", "block", "duck"][n % 3]
	return ["duck", "block", "back"][n % 3]


## A passada desloca também a linha dos ombros. A perna que recebe
## a carga muda no recuo. A base cansada amortece o passo por mais tempo.
func _travel_load(p: Dictionary, r: Rig2D, i: int, tired: float) -> void:
	var velocity := float(_vel[i]) * r.dir
	# Aceleração e frenagem têm sentidos opostos mesmo que o atleta
	# ainda esteja avançando. O pé que recebe peso amortece no joelho.
	var load: Vector2 = _brake_load[i]
	var support := r.lead() if load.x < 0.0 else r.rear()
	var force := absf(load.x) * (1.0 - _eng)
	if force > 0.001:
		_add(p, {support+"l_k":9.0, support+"l_h":4.1, support+"l_pivot":0.22,
			"crouch":0.064 + 0.11 * load.y, "rib":-0.18}, force)
		_add(p, {"torso":6.8, "head":-4.2, "x":0.115, "spine":-3.0}, load.x * (1.0 - _eng))
	# O pé que fica recebe o peso, inclusive nas passadas diagonais.
	# A cabeça compensa o giro para manter o adversário na mira.
	var lift := float(r.feet_up[r.lead()+"l"]) - float(r.feet_up[r.rear()+"l"])
	if r.walk_ahead and absf(lift) > 0.001:
		var anchor := r.rear() if lift > 0.0 else r.lead()
		var transfer := smoothstep(0.0, 0.19, absf(lift)) * (1.0 - _eng)
		_add(p, {anchor+"l_k":5.6, anchor+"l_h":2.4, "crouch":0.068, "head":-2.9,
			"torso":3.2, "x":-0.083 * signf(lift), "tw":-5.5 * signf(lift)}, transfer)
	var speed := smoothstep(0.18, 2.8, absf(velocity)) * (1.0 - _eng)
	if speed <= 0.001:
		return
	var advance := velocity > 0.0
	var leg := r.lead() if advance else r.rear()
	var brace := r.rear() if advance else r.lead()
	# O braço oposto à perna no ar compensa o giro do quadril.
	var stepping := float(r.feet_up[leg + "l"]) - float(r.feet_up[brace + "l"])
	var weight := clampf(0.5 + 0.27 * cos(float(_step[i])) + stepping * 1.8, 0.0, 1.0)
	var flex := (0.4 + 0.6 * weight) * speed
	var drive := (1.0 - 0.46 * tired - 0.28 * r.leg_dmg) * speed
	var gait := r.style_motion.gait
	_add(p, {leg + "l_h":8.0 * gait.y, leg + "l_k":13.0 * gait.z, brace + "l_pivot":0.34 * gait.w,
		"crouch":0.093 + 0.075 * tired, "rib":-0.16}, flex)
	_add(p, {"torso":4.5 if advance else -4.0, "head":-3.0 if advance else 6.0,
		"tw":(9.0 if advance else -11.0) * gait.w, leg + "a_s":-7.0, brace + "a_s":5.0,
		brace + "a_e":7.0}, drive * (0.62 + 0.38 * sin(float(_step[i]) - 0.58)))


## A perna assenta, o quadril transmite a carga e a clavícula termina o giro.
## A resposta chega com atraso no oponente. Todos os canais voltam ao repouso
## antes do próximo apoio, sem sorteio e sem integrar quadros anteriores.
static func _tie_cycle(t: float, grip: String, defender: bool, fatigue: float) -> Vector3:
	var period := 1.34 if grip == "nuca" else (2.14 if grip == "grade" else 1.78)
	var phase := fposmod(t - (0.096 if defender else 0.0), period) / period
	var plant := smoothstep(0.0,0.19,phase) * (1.0 - smoothstep(0.28,0.56,phase))
	var drive := smoothstep(0.115,0.37,phase) * (1.0 - smoothstep(0.46,0.77,phase))
	var turn := smoothstep(0.29,0.51,phase) * (1.0 - smoothstep(0.59,0.91,phase))
	return Vector3(plant,drive,turn) * (1.0 - 0.56 * clampf(fatigue,0.0,1.0))


## Clinch na grade, como na transmissão: quem é empurrado fica de costas inteiras na tela, em pé, os pés um
## palmo à frente do quadril; quem empurra cola peito e quadril, a cabeça do lado do queixo do outro,
## uma perna entre as dele e a outra atrás fazendo força.
const PIN_GAP := 2.02


func _pin_to_wall(poses: Array, s: Dictionary) -> float:
	if ring or not bool(s.get("cage", false)) or _plum >= 0:
		return 0.0
	var d := 1 if _cage_side > 0.0 else 0
	var r: Rig2D = rigs[d]
	var w := 1.0 - smoothstep(1.1, 3.0, (bounds - r.px * _cage_side) / r.height_k)
	if w <= 0.0:
		return 0.0
	var a: Rig2D = rigs[1 - d]
	var heave := 0.5 + 0.5 * sin(_time * 2.3)
	var tired := float(_strain[d])
	_lean_to(poses[d], {"crouch": 0.13 + 0.05 * heave, "torso": -6.0 + 2.0 * heave, "spine": -3.0, "head": 7.0 + 6.0 * tired, "tw": 6.0, "x": 0.0,
		r.lead() + "l_h": 21.0, r.lead() + "l_k": 20.0, r.rear() + "l_h": 9.0, r.rear() + "l_k": 14.0}, 0.86 * w)
	_lean_to(poses[1 - d], {"crouch": 0.20 + 0.05 * heave, "torso": 17.0 + 4.0 * heave, "spine": 4.0, "head": -3.0, "tw": 12.0, "x": 0.05 * heave,
		a.lead() + "l_h": 30.0, a.lead() + "l_k": 34.0, a.rear() + "l_h": -21.0, a.rear() + "l_k": 17.0}, 0.86 * w)
	return w


static func _lean_to(p: Dictionary, goal: Dictionary, w: float) -> void:
	for k: String in goal:
		p[k] = lerpf(float(p.get(k, 0.0)), float(goal[k]), w)


func _wall_load(defender: Rig2D) -> float:
	return 0.0 if ring else 1.0-smoothstep(0.91,2.36,(bounds-defender.px*_cage_side)/defender.height_k)


func _clinch_pressure(p: Dictionary, r: Rig2D, i: int, owner: int, wall: bool, tired: float) -> void:
	var high := _plum == owner or _grip == "nuca"
	var grip := "nuca" if high else ("grade" if wall else _grip)
	var acting := i == owner
	var fatigue := maxf(tired, float(_forearms[i]))
	var w := _tie_cycle(_time, grip, not acting, fatigue) / maxf(0.75,r.inertia)
	var back := r.rear() + "l"
	var lead := r.lead() + "l"
	var rotation := 1.0 if (rigs[owner] as Rig2D).lead() == "n" else -1.0
	var amplitude := 0.83 + 0.17 * absf(_tie_edge)
	# Pressão no ombro, passo de recuperação e pivô. A perna de
	# apoio não troca de lado quando a cabeça passa por baixo do braço.
	var follow := maxf(0.0,w.z - 0.66*w.y)*amplitude
	var strength := clampf(1.0-0.53*r.leg_dmg,0.36,1.0)
	if high:
		if acting:
			_add(p,{lead+"_h":-8.0,lead+"_k":7.0,back+"_h":-8.0,
				"torso":-3.0,"tw":-rotation*8.0,"head":4.0},follow*strength)
		else:
			_add(p,{lead+"_h":13.0,lead+"_k":17.0,back+"_pivot":0.48,
				"crouch":0.084,"head":-7.0,"torso":5.0},follow)
	elif acting:
		_add(p,{back+"_h":11.0,back+"_k":14.0,lead+"_pivot":0.57,
			"tw":rotation*6.0,"torso":4.0,"head":-5.5},follow*strength)
	else:
		_add(p,{lead+"_pivot":0.4,back+"_h":-10.0,back+"_k":8.0,
			"spine":-6.0,"head":3.0,"tw":rotation*7.0},follow*(0.51 if wall else 1.0))
	if wall and not high:
		# Ao encostar, quem defende recolhe o pé de trás e abre o
		# joelho. A carga passa pela escápula até a tela. A perna da
		# frente deixa o quadril fora do alcance da segunda pegada.
		var load := _wall_load(rigs[1-owner])
		if acting:
			_add(p, {"torso":4.6, "head":-7.6, "tw":rotation*9.0,
				lead+"_h":9.0, lead+"_k":13.5, back+"_pivot":0.52,
				"crouch":0.085, "x":0.15}, load*(0.65+0.35*w.y))
		else:
			_add(p, {"torso":-11.8, "spine":3.8, "head":6.0, "crouch":0.12,
				back+"_h":24.0, back+"_k":10.0, lead+"_h":12.5,
				"tw":-rotation*13.0, "x":-0.62}, load*(0.79+0.21*w.y))
	# O mais alto dobra os joelhos para manter o ombro na mesma
	# linha da pegada. Na nuca quer a alavanca e desce menos.
	var height_gap := r.height_k - (rigs[1 - i] as Rig2D).height_k
	var level := smoothstep(0.018, 0.14, height_gap) * (0.48 if high and acting else 1.0)
	_add(p, {"crouch":0.21, lead+"_k":7.0, back+"_k":6.0, "torso":3.5, "head":-3.0}, level * (0.68 + 0.32*w.x))
	if acting:
		_add(p, {"crouch":0.12, back+"_k":8.0, lead+"_h":4.0, "torso":3.6, "head":-5.0}, w.x)
		# Na dupla pegada da nuca, abre a distância do quadril para
		# puxar o rival. No abraço de cintura, entra sob o centro de massa.
		_add(p, {"x":-0.14 if high else 0.19, "torso":-5.5 if high else 3.8, "spine":-3.6,
			"crouch":0.08 if high else -0.04, "head":-4.0, back+"_pivot":0.48}, w.y * amplitude)
		_add(p, {"tw":rotation * (9.0 if wall else 14.0), "rib":-0.23, lead+"_pivot":0.36,
			"na_e":7.0,"fa_e":5.0}, w.z * amplitude)
	else:
		_add(p, {"crouch":0.063, back+"_k":6.0, "head":-3.0}, w.x)
		_add(p, {"x":0.12 if high else (-0.048 if wall else -0.174),
			"torso":7.3 if high else -4.2, "head":8.0 if high else 3.0,
			"spine":3.4, "crouch":0.135 if high else 0.086, back+"_h":-5.0}, w.y * amplitude)
		_add(p, {"tw":-10.0*rotation, "rib":-0.34, "torso":-2.8,
			lead+"_k":7.0, back+"_pivot":0.39}, w.z * amplitude)


## No primeiro contato, um braço procura a pegada e o outro protege o
## espaço interno. A troca de controle vai pelo quadril, sem novo choque.
func _enter_clinch(pa: Dictionary, pd: Dictionary, ra: Rig2D, rd: Rig2D, b: Dictionary, p: float) -> void:
	var switched := bool(b.get("switch", false))
	var wall := bool(b.get("cage", false))
	if b.get("grip", "") == "esgrima":
		# Já há contato nos ombros. O lado que perdeu a disputa
		# precisa abrir a base antes que o outro recupere a altura.
		var won := bool(b.get("ok", int(b.get("control",-1)) == int(b.side)))
		var react := smoothstep(0.42,0.74,p) * (1.0 - smoothstep(0.81,1.0,p))
		var held := pd if won else pa
		var defender := rd if won else ra
		# Abaixar o nível para passar o cotovelo. A direção do giro
		# depende de quem conseguiu o controle. O pé oposto recebe o peso.
		var inside_work := smoothstep(0.02,0.27,p)*(1.0-smoothstep(0.33,0.62,p))
		var lift := smoothstep(0.24,0.53,p)*(1.0-smoothstep(0.61,0.96,p))
		var owner := ra if won else rd
		var drive_pose := pa if won else pd
		var edge := clampf(absf(float(b.get("tie",0.0))),0.0,1.0)
		_add(pa,_resolve(ra,ra.dir,{"crouch":0.19,"torso":5.5,"tw":-12.0,
			"La_e":18.0,"Ra_s":-13.0,"Ll_k":9.0,"head":-5.0}),inside_work)
		_add(drive_pose,_resolve(owner,owner.dir,{"x":0.09 if wall else 0.15,
			"tw":17.0,"torso":-6.0,"spine":4.5,"head":-4.5,"Rl_pivot":0.48,
			"La_s":14.0,"Ll_h":8.0,"Ll_k":5.0}),lift*(0.76+0.24*edge))
		_add(held, _resolve(defender, defender.dir, {"x": -0.07 if wall else -0.26, "crouch": 0.14,
			"Rl_h": -6.0, "Rl_k": 7.0, "Rl_pivot": 0.46, "tw": -14.0, "torso": 8.0}), react)
		return
	var high: bool = b.get("grip", "") == "nuca"
	var inside := _tie_owner == int(b.side) or _tie_owner < 0
	var level := smoothstep(0.0, 0.26, p) * (1.0 - smoothstep(0.33, 0.68, p))
	var lock := smoothstep(0.20, 0.54, p) * (1.0 - smoothstep(0.62, 1.0, p))
	var torque := smoothstep(0.23, 0.66, p) * (1.0 - smoothstep(0.71, 1.0, p))
	var drive := clampf(0.62 + absf(_tie_edge) * 0.46 - float(_forearms[int(b.side)]) * 0.26, 0.46, 1.08)
	var turn := (1.0 if inside else -1.0) * (-1.0 if switched else 1.0)
	_add(pa, _resolve(ra, ra.dir, {"x":0.09 if switched else 0.23, "crouch":0.05 if high else 0.22,
		"torso":-6.0 if high else 6.0, "head":-7.0, "La_s":22.0, "La_e":-12.0, "Ra_e":22.0,
		"Rl_pivot":0.63, "Ll_h":9.0, "Ll_k":12.0}), level * drive)
	_add(pd, _resolve(rd, rd.dir, {"Ra_s":-12.0, "La_e":25.0, "tw":-13.0 * turn,
		"torso":-8.0, "x":-0.05 if wall else -0.17, "Rl_h":-11.0, "Rl_k":18.0}), level)
	_add(pa, {"tw":turn * (34.0 if switched else 19.0), "torso":-9.0 if high else 4.5,
		"x":-0.16 if high else 0.14, "spine":5.0, "crouch":0.12}, lock * drive)
	_add(pd, _resolve(rd, rd.dir, {"tw":-turn * 23.0, "crouch":0.18 if wall or high else 0.08,
		"torso":12.0 if high else -5.0, "head":8.0 if high else -8.0, "Ll_pivot":0.58}), torque * drive)


## Joelho, cotovelo e soco curto dividem a posição de partida. Cada
## um usa um apoio e só a mão que golpeia abandona a pegada.
func _clinch_strike(pa: Dictionary, pd: Dictionary, ra: Rig2D, rd: Rig2D, b: Dictionary, p: float, at: float) -> void:
	var code := String(CONTACT.get(b.k, ["Ra"])[0])
	var rear := code.begins_with("R")
	var side := ra.rear() if rear else ra.lead()
	var other := ra.lead() if rear else ra.rear()
	var sign_turn := 1.0 if rear else -1.0
	var prepare := sin(PI * clampf(p / at, 0.0, 1.0))
	var impact := smoothstep(at * 0.46, at, p) * (1.0 - smoothstep(at + 0.03, at + 0.24, p))
	var reset := sin(PI * clampf((p - at) / (1.0 - at), 0.0, 1.0))
	if code.ends_with("k"):
		var plum := _plum == int(b.side)
		_add(pa, {"x":-0.20, "torso":-9.0, "crouch":0.12, side + "l_k":24.0, "tw":-15.0 * sign_turn}, prepare)
		_add(pa, {other + "l_pivot":0.81, "tw":20.0 * sign_turn, "rib":-0.43}, impact)
		if plum:
			_add(pd, {"torso":7.0, "head":10.0, "crouch":0.1}, prepare * 0.76 + impact)
		_add(pa, {"crouch":0.14, "x":-0.08, "torso":7.0, side + "l_k":21.0}, reset)
	else:
		var elbow := code.ends_with("e")
		_add(pa, {side + "a_e":30.0, side + "a_s":13.0 if elbow else -16.0, "x":-0.19,
			"tw":-sign_turn * (23.0 if elbow else 14.0), "head":-6.0}, prepare)
		_add(pa, {other + "l_pivot":0.54, "tw":sign_turn * 21.0, "spine":7.0}, impact)
		_add(pa, {side + "a_e":14.0, "head":9.0, "torso":-8.0, "x":-0.12}, reset)
		_add(pd, _resolve(rd, rd.dir, {"La_s":11.0, "Ra_e":19.0, "tw":-17.0 * sign_turn}), reset)


## A pelve começa a carga, o apoio gira e o ombro chega depois. Na recuperação
## o quadril passa pela perna de suporte antes de retomar a guarda.
func _transfer_weight(pose: Dictionary, rig: Rig2D, k: String, p: float, at: float, face: float, landed: bool) -> void:
	var leg := k in KICKS or k in SPIN_KICKS
	var rear := String(CONTACT[k][0]).begins_with("R")
	var action_side := rig.rear() if rear else rig.lead()
	var pivot := (("f" if action_side == "n" else "n") if leg else action_side) + "l_pivot"
	var wind := sin(PI * clampf(p / at, 0, 1))
	var drive := smoothstep(at * 0.28, at, p) * (1.0 - smoothstep(at + 0.035, at + 0.36, p))
	var catch := sin(PI * clampf((p - at) / (1.0 - at), 0, 1))
	var amount := 0.38 if k == "jab" else (1.0 if leg else 0.79)
	# A troca nasce do chão. A perna oposta abre espaço para o quadril
	# antes da extensão. A guarda livre acompanha o ombro até o rosto.
	var action: Dictionary = _act.get("b", {})
	var prepare := 1.0 - 0.47 * clampf(float(action.get("ci", 0)), 0.0, 1.0)
	var tired := clampf(rig.leg_dmg * 0.57 + rig.sting * 0.4, 0.0, 0.72)
	var other := rig.lead() if rear else rig.rear()
	var coil := wind * prepare * amount * (1.0 - tired)
	if k not in SPINS:
		var preload_weight := sin(PI * smoothstep(0.0, at * 0.85, p)) * prepare * (1.0 - tired)
		rig.style_motion.transition(pose, rig.lead(), action_side, leg, preload_weight)
		_add(pose, {other + "l_h":8.0, other + "l_k":13.0, action_side + "l_h":-5.0,
			"crouch":0.085, "x":-0.095, "head":4.0}, coil)
		if not leg:
			var upper := k.begins_with("uppercut")
			var hook := k.begins_with("gancho") or k.begins_with("cruzado")
			_add(pose, {other + "a_e":16.0, other + "a_s":7.0, action_side + "a_e":11.0,
				"crouch":0.13 if upper else 0.035, "tw":(-15.0 if rear else 15.0) if hook else 0.0,
				"torso":6.0 if upper else -2.0}, coil)
			_add(pose, {other + "a_e":9.0, other + "a_s":7.0, "head":4.5}, drive * amount)
	pose[pivot] = amount * (0.28 * wind + drive)
	if not leg and k not in SPINS and String(CONTACT[k][0]).ends_with("a"):
		# O pé começa a girar antes da cintura. A mão livre fecha a
		# guarda quando o peso passa para a outra perna e o ombro avança.
		var jab := k.begins_with("jab")
		var rise := k.begins_with("uppercut") or k == "jab_ascendente"
		var body: bool = action.get("z", "head") == "body"
		var advance := clampf(p / at, 0.0, 1.0)
		var release := clampf((p - at) / (1.0 - at), 0.0, 1.0)
		var push := smoothstep(0.12, 0.61, advance) * (1.0 - smoothstep(0.0, 0.39, release))
		var hip := smoothstep(0.33, 0.87, advance) * (1.0 - smoothstep(0.035, 0.46, release))
		var brace := smoothstep(0.37, 0.94, advance) * (1.0 - smoothstep(0.22, 0.75, release))
		var shift := (0.44 if jab else 0.92) * (1.0 - tired) * prepare
		pose[pivot] = lerpf(float(pose[pivot]), push, shift * 0.68)
		_add(pose, {action_side + "l_k":-8.0, other + "l_k":11.0, "x":0.073}, push * shift)
		_add(pose, {"tw":8.0 if rear else -7.0, "spine":-5.0 if rise else 2.0,
			"crouch":0.086 if body else (-0.072 if rise else 0.0)}, hip * shift)
		# No desvio a mão livre já está ocupada abrindo a guarda.
		if k != "direto_desvio":
			_mix(pose, {other + "a_s":53.0 if rear else 48.0, other + "a_e":133.0},
				brace * (0.87 if rig.boxing else 0.69))
	pose["spine"] = float(pose.get("spine", 0)) + amount * (-12.0 * wind + (15.0 + (0.0 if landed else 6.0 * smoothstep(at, at + 0.12, p))) * drive - 8.0 * catch)
	pose["rib"] = float(pose.get("rib", 0)) - drive * 0.72 + 0.24 * catch
	if leg and k.begins_with("chute_") and k not in SPINS:
		_kick_chain(pose, rig, k, p, at, action_side, other)
	elif leg:
		var counter_arm := "Ra" if rear else "La"
		_add(pose, _resolve(rig, face, {counter_arm + "_s": -25.0, counter_arm + "_e": -21.0}), drive)
		var hip_catch := sin(PI * clampf((p - at - 0.14) / 0.38, 0, 1))
		_add(pose, {"crouch": 0.23, "x": 0.16, "spine": 7.0}, hip_catch * rig.inertia)


## Na joelhada o calcanhar fecha antes da aceleração da coxa.
## A perna de apoio acompanha a entrada e freia antes do contato.
func _knee_motion(r: Rig2D, pose: Dictionary, k: String, p: float) -> void:
	var lead: bool = CONTACT[k][0] == "Lk"
	var active := (r.lead() if lead else r.rear()) + "l"
	var support := (r.rear() if lead else r.lead()) + "l"
	var at := _contact_time(k)
	var low := k.begins_with("joelhada_coxa")
	var flying := k == "joelhada_voadora"
	var turn := k in ["joelhada_curva", "joelhada_diagonal", "joelhada_lateral"]
	var rise := smoothstep(0.055, at * 0.63, p)
	var recoil := clampf((p - at) / (1.0 - at), 0.0, 1.0)
	var curl := rise * (1.0 - smoothstep(0.08, 0.63, recoil))
	var tuck := rise * (1.0 - smoothstep(at * 0.55, at, p))
	var bend := 133.0 if flying else (117.0 if low else 126.0)
	pose[active + "_k"] = lerpf(pose[active + "_k"], bend, curl * 0.91)
	pose[active + "_h"] = lerpf(pose[active + "_h"], 41.0 if low else (66.0 if turn else 53.0), tuck * 0.86)
	if flying:
		return
	pose["y"] = 0.0
	pose["crouch"] = minf(pose["crouch"], 0.32 if low else 0.23)
	pose[support + "_pivot"] = rise * (0.91 if turn else 0.58) * (1.0 - smoothstep(0.05, 0.64, recoil))
	var close := smoothstep(0.035, 0.48, recoil) * (1.0 - smoothstep(0.58, 0.85, recoil))
	pose[active + "_h"] = lerpf(pose[active + "_h"], 34.0 if lead else 12.0, close * 0.88)
	pose["x"] = float(pose.get("x", 0)) - close * 0.36
	if st.pos == "clinch" and not low and _act.b.get("z","") == "body":
		# Contra a grade o pé de trás às vezes fica muito longe da
		# cintura. Encurtar a base antes de lançar o joelho permite
		# elevar o quadril sem esticar o fêmur ou puxar o adversário.
		if not _act.has("tie_step"):
			var foe: Rig2D = rigs[1-int(_act.side)]
			var torso := SubScenes.joints_of(foe)
			var rib := Vector2(torso.hip).lerp(torso.neck,0.38)
			var pivot := float(r.feet[support])
			var span := (r.thigh_length+r.shin_length)*r.height_k
			var range_u := span*0.57 + r.thigh_length*r.height_k*0.88 + 0.51*foe.height_k
			# Na base larga perto da grade, limitar a passada pelo
			# comprimento da perna de apoio. Sem espaço para avançar
			# esse pé, o quadril afunda ao levar a coxa à costela.
			var step_limit := minf(0.29*span,0.52*absf(float(r.feet[active])-pivot))
			_act.tie_step = Vector2(pivot,clampf((rib.x-pivot)*r.dir-range_u,0.0,step_limit))
		var tap: Vector2 = _act.tie_step
		if tap.y > 0.06:
			var load := smoothstep(0.05,at*0.78,p)
			r.feet[support] = tap.x + r.dir*tap.y*load
			r.feet_up[support] = 0.18*tap.y*sin(PI*load)
		return
	if st.pos != "solto":
		return
	if not _act.has("knee_step"):
		var start := float(r.feet[support])
		var travel := float(_act.get("step", 0.0))
		var gap := (r.px - start) * r.dir + 1.1 * r.height_k
		var stride := clampf(gap + 0.85 * travel, 0.0, 3.7 * r.height_k)
		_act["knee_step"] = Vector2(start, stride)
	var step: Vector2 = _act.knee_step
	var phase := smoothstep(0.05, at * 0.72, p)
	r.feet[support] = step.x + r.dir * step.y * phase
	r.feet_up[support] = minf(0.18, 0.15 * step.y) * sin(PI * phase)


## A passada de ajuste aproxima o pé de apoio da bacia. No chute de
## trás só é necessária se faltar alcance na linha alta.
func _step_into_kick(rig: Rig2D, p: float, at: float, lead: bool) -> void:
	var support := (rig.rear() if lead else rig.lead()) + "l"
	var high: bool = _act.b.get("z") == "head"
	if not _act.has("kick_step"):
		var start := float(rig.feet[support])
		var travel := maxf(0.0, float(_act.get("step", 0.0)))
		var stride := maxf(0.0, travel - 0.5) * 1.55 if high else 0.0
		if lead:
			# 3.47: mede pela base da guarda, não pelo pé da frente que pode
			# estar no meio de um ajuste da movimentação.
			var lead_home := float(rig._foot_fk()[rig.lead() + "l"][0])
			var width := maxf((float(rig.feet[rig.lead() + "l"]) - start) * rig.dir, (lead_home - start) * rig.dir)
			stride = width + (0.86 * travel if high else -0.61 * rig.height_k)
		_act["kick_step"] = Vector2(start, clampf(stride, 0.0, (3.4 if high else 1.62) * rig.height_k))
	var step: Vector2 = _act["kick_step"]
	var land := at * (0.68 if high else 0.55)
	var filmed := Capture3D.kick_of(String(_act.b.k), String(CONTACT[_act.b.k][0])) if spatial_view else ""
	if filmed != "":
		# Chute gravado: o pé de apoio vai para onde a bacia vai estar no contato, e é sobre ele que o quadril vira.
		if p < at * 0.36:
			var lunge := float((STRIKE.get(String(_act.b.k), {}) as Dictionary).get("x", 0.0))
			var place: float = {"circular": 0.05, "frontal": -0.55, "lateral": -0.25}[filmed]
			# Longe o bastante para a perna chegar quase esticada.
			var room: float = {"circular": 0.90, "frontal": 1.06, "lateral": 1.06}[filmed] * (rig.thigh_length + rig.shin_length) * rig.height_k
			var foe: Rig2D = rigs[1 - int(_act.side)]
			var hip := minf((rig.px - step.x) * rig.dir + (lunge + 0.45) * rig.height_k, (foe.px - step.x) * rig.dir - room)
			step.y = clampf(hip + place * rig.height_k, (-0.8 if _act.b.get("z") in ["leg", "legs"] else 0.0) * rig.height_k, 3.4 * rig.height_k)
			_act["kick_step"] = step
		elif p > at:
			# Batida a perna, o pé de apoio volta para a passada gravada sem ser puxado de volta.
			return
	elif high and p < land:
		# 3.47: o apoio do chute alto termina sob a bacia de onde ela está
		# agora. Saindo de um passo para trás da movimentação, o pé
		# acompanha a entrada em vez de deixar o corpo inclinado para trás.
		# Conta também com o que a bacia ainda anda: depois de pousar, a sola não sai do lugar.
		var under := (rig.px - step.x) * rig.dir + (0.32 if lead else 0.44) * rig.height_k * smoothstep(0.0, land, p)
		if under > step.y:
			step.y = minf(under, 3.8 * rig.height_k)
			_act["kick_step"] = step
	elif spatial_view and not lead and not high:
		# Em volume quem chuta no corpo ou na coxa também pisa sob a própria bacia antes de soltar a perna.
		var under := (rig.px - step.x) * rig.dir - 0.50 * rig.height_k
		if under > step.y:
			step.y = minf(under, 3.0 * rig.height_k)
			_act["kick_step"] = step
	if absf(step.y) < 0.06:
		return
	var phase := smoothstep(0.05, land, p)
	rig.feet[support] = step.x + rig.dir * step.y * phase
	rig.feet_up[support] = minf(0.17, 0.105 * absf(step.y)) * sin(PI * phase)


static func _straight_kick(k: String) -> bool:
	return k.begins_with("chute_frontal") or k in ["chute_obliquo", "chute_escora", "chute_pontape", "chute_joelho_falso"]


static func _kick_approach(k: String, dt: float, landed: bool) -> Vector2:
	var line := _straight_kick(k) or k.begins_with("chute_lateral")
	if dt < 0.0:
		var arc := Vector2(-7.2, 1.8) if line else Vector2(-3.7, 7.1)
		if k == "chute_machado":
			arc = Vector2(-4.1, -5.8)
		return arc * minf(-dt, 0.16)
	var retreat := smoothstep(0.014, 0.19 if landed else 0.13, dt)
	return Vector2(-0.86, 0.12 if line else 0.46) * retreat


## A coxa conduz a subida. O pé passa abaixo do joelho até a extensão,
## com a perna mais longa no circular tailandês e fechada no chicote.
func _kick_chain(pose: Dictionary, rig: Rig2D, k: String, p: float, at: float, active: String, brace: String) -> void:
	var beat: Dictionary = _act.get("b", {})
	var zone := String(beat.get("z", "head"))
	var low := zone in ["leg", "legs"]
	var high := zone == "head"
	var side := k.begins_with("chute_lateral")
	var front := _straight_kick(k)
	var axe := k == "chute_machado"
	var fake := k.begins_with("chute_pergunta")
	var snap := rig.family() in ["karate", "tkd", "savate"] or k.ends_with("chicote")
	var wide := rig.family() in ["thai", "kyokushin"] or k == "chute_crescente"
	var wind := clampf(p / at, 0, 1)
	var back := clampf((p - at) / (1.0 - at), 0, 1)
	var blocked := not bool(beat.get("hit", true)) and _defense(beat, rigs[1 - int(_act.side)]) in ["check", "block", "cover"]
	var miss := not bool(beat.get("hit", true)) and not blocked
	var delay := 0.09 if miss else (-0.04 if blocked else 0.0)
	var chamber := smoothstep(0.045, 0.47, wind) * (1.0 - smoothstep(0.54, 0.90, wind))
	var height := 54.0 if low else (102.0 if high else 78.0)
	var fold := 93.0 if snap else (57.0 if wide else 76.0)
	if side or front or fake:
		height = 84.0 if low else (103.0 if fake else (114.0 if high else 96.0))
		fold = 124.0 if side else 111.0
	elif axe:
		height = 121.0 + 34.0 * smoothstep(0.35, 0.64, wind)
		fold = 52.0 * (1.0 - smoothstep(0.25, 0.61, wind))
	elif low:
		fold *= 0.79
	var hip := active + "l_h"
	var knee := active + "l_k"
	pose[hip] = lerpf(pose[hip], height, chamber * 0.86)
	pose[knee] = lerpf(pose[knee], fold, chamber * 0.92)

	# O calcanhar gira antes da canela. No frontal a bacia fica de
	# frente. No lateral e no circular o tronco faz o contrapeso.
	var turn := smoothstep(0.20, 0.81, wind) * (1.0 - smoothstep(0.12 + delay, 0.72 + delay, back))
	pose[brace + "l_pivot"] = turn * (0.39 if front else (0.62 if axe else 1.0))
	if k != "chute_frontal_salto":
		# A altura já vem do pivô. Levantar o corpo todo solta os
		# dedos do apoio no primeiro quadro sem correção de contato.
		pose["y"] = 0.0
	var swing := smoothstep(0.37, 0.93, wind) * (1.0 - smoothstep(0.04 + delay, 0.55 + delay, back))
	var shoulder := active + "a_s"
	var elbow := active + "a_e"
	if not front:
		pose[shoulder] = lerpf(pose[shoulder], -29.0 if wide else (-9.0 if side else -22.0), swing)
		pose[elbow] = lerpf(pose[elbow], 46.0 if wide else 64.0, swing)
	pose[brace + "a_s"] = lerpf(pose[brace + "a_s"], 60.0, turn * 0.54)
	pose[brace + "a_e"] = lerpf(pose[brace + "a_e"], 128.0, turn * 0.65)
	_add(pose, {"torso": -5.5 if side or high else -1.8, "head": 6.0}, turn)
	if fake:
		# O chute brasileiro já abre o tronco na curva da perna. Na
		# volta, trazer o peito sobre o pivô quando o joelho dobra.
		var recover := smoothstep(0.01, 0.40, back)
		var tilt_limit := lerpf(-29.0, -11.0, recover)
		pose.torso = lerpf(pose.torso, maxf(pose.torso, tilt_limit), turn)

	# No bloqueio a canela volta antes. No vazio o giro continua e
	# atrasa a descida. O pé abre para receber peso só perto do chão.
	var tuck := smoothstep(0.01 + delay, 0.27 + delay, back) * (1.0 - smoothstep(0.35 + delay, 0.70 + delay, back))
	var pull := 0.95 if side or front else (0.73 if axe else 0.83)
	pose[hip] = lerpf(pose[hip], height * pull, tuck * 0.90)
	pose[knee] = lerpf(pose[knee], 55.0 if axe else fold + (12.0 if high and not front else 0.0), tuck * 0.89)
	var land := smoothstep(0.39 + delay, 0.76 + delay, back) * (1.0 - smoothstep(0.78, 1.0, back))
	pose[hip] = lerpf(pose[hip], -17.0 if active == rig.rear() else 21.0, land)
	pose[knee] = lerpf(pose[knee], 14.0, land)
	_add(pose, {"crouch": 0.12, "x": -0.08, "spine": 4.0}, land * rig.inertia)


## Uma pose de saída para cada arte, misturada à segunda na volta à guarda.
## A rotação se inverte conforme o lado que acabou de golpear.
## [instante de maior deslocamento, rotação, ajustes de pose]
const RECOVERY := {
	# Esquiva curta, recomposição da guarda, ou saída longa de perfil.
	"mma": [0.54, 5.0, {"torso": 2.0, "crouch": 0.055, "head": -3.0}],
	"boxe": [0.48, 12.0, {"head": -7.0, "crouch": 0.14, "torso": 5.0}],
	"muay_thai": [0.60, 4.0, {"na_s": 8.0, "fa_s": 8.0, "crouch": 0.05, "head": 4.0}],
	"kickboxing": [0.54, 9.0, {"x": -0.075, "fa_e": 7.0, "na_e": 7.0, "head": 4.0}],
	"dutch_kb": [0.51, 14.0, {"torso": 7.0, "head": 4.0, "crouch": 0.08, "x": 0.055}],
	"karate": [0.47, -9.0, {"x": -0.17, "torso": -6.0, "head": 4.0}],
	"kyokushin": [0.62, 7.0, {"x": 0.07, "torso": 4.0, "crouch": 0.08, "na_e": 6.0, "fa_e": 6.0}],
	"taekwondo": [0.49, -14.0, {"x": -0.13, "torso": -8.0, "head": 6.0}],
	"sanda": [0.55, 9.0, {"x": -0.09, "torso": 4.0, "na_e": -8.0, "crouch": 0.095}],
	"capoeira": [0.66, -18.0, {"x": -0.15, "crouch": 0.17, "torso": 8.0, "head": -6.0}],
	"savate": [0.50, -10.0, {"x": -0.15, "torso": -7.0, "na_s": 5.0, "fa_s": 5.0}],
	"lethwei": [0.60, 6.0, {"x": 0.05, "torso": 6.0, "na_s": 9.0, "fa_s": 9.0}],
	"kudo": [0.57, 7.0, {"crouch": 0.10, "x": 0.05, "torso": 3.0, "head": 5.0}],
	"kenpo": [0.45, -5.0, {"x": -0.11, "na_s": 4.0, "fa_s": 4.0, "head": 3.0}],
	# Mudança de nível, encaixe de quadril ou antebraços preparados para a pegada.
	"wrestling": [0.58, 4.0, {"torso": 9.0, "head": -6.0, "crouch": 0.16, "x": 0.055}],
	"folkstyle": [0.63, 7.0, {"torso": 10.0, "crouch": 0.18, "na_e": -9.0, "fa_e": -9.0}],
	"greco": [0.56, 12.0, {"x": 0.07, "torso": 4.0, "na_s": 7.0, "fa_s": 7.0}],
	"judo": [0.59, -9.0, {"x": 0.06, "crouch": 0.08, "na_e": -11.0, "fa_e": -11.0}],
	"sambo": [0.60, -11.0, {"torso": 6.0, "crouch": 0.13, "head": -5.0}],
	"combat_sambo": [0.51, 9.0, {"x": 0.07, "torso": 5.0, "head": 3.0, "crouch": 0.10}],
	"bjj": [0.64, 5.0, {"torso": 7.0, "crouch": 0.11, "na_e": -7.0, "fa_e": -7.0}],
	"nogi": [0.55, 8.0, {"torso": 10.0, "head": -6.0, "crouch": 0.125}],
	"luta_livre": [0.57, 6.0, {"torso": 8.0, "x": 0.08, "crouch": 0.135}],
	"catch": [0.61, 10.0, {"torso": 7.0, "na_e": -10.0, "fa_e": -10.0, "head": -4.0}],
	"kurash": [0.62, -12.0, {"torso": 2.0, "na_s": 9.0, "fa_s": 9.0, "crouch": 0.05}],
	"laamb": [0.53, 11.0, {"torso": 8.0, "crouch": 0.11, "x": 0.07, "head": -7.0}],
	"shootfighting": [0.50, 5.0, {"torso": 5.0, "crouch": 0.12, "x": -0.04}],
	"shuai_jiao": [0.61, -14.0, {"x": 0.07, "na_e": -9.0, "fa_e": -9.0, "crouch": 0.07}],
	"kushti": [0.66, 3.0, {"torso": 11.0, "head": -7.0, "crouch": 0.18}],
	"bokh": [0.63, -8.0, {"torso": 5.0, "na_s": 7.0, "fa_s": 7.0, "crouch": 0.10}],
	"sumo": [0.64, 2.0, {"x": 0.09, "torso": 9.0, "crouch": 0.17, "head": -5.0}],
}


func _recover_stance(pose: Dictionary, side: int, k: String, recovery: float) -> void:
	var rig: Rig2D = rigs[side]
	var motion: Array = RECOVERY.get(_schools[side], RECOVERY["mma"])
	var mix := rig.style_motion.blend
	var other: Array = RECOVERY.get(_fgt[side].base2, motion) if mix > 0.0 else motion
	var peak := clampf(lerpf(motion[0], other[0], mix) + 0.25 * (rig.inertia - 1.0) + float(_strain[side]) * 0.12, 0.4, 0.8)
	var arc := smoothstep(0.14, peak, recovery) * (1.0 - smoothstep(peak, 1.0, recovery))
	var sign_tw := 1.0 if String(CONTACT[k][0]).begins_with("L") else -1.0
	pose["tw"] = float(pose.get("tw", 0.0)) + lerpf(motion[1], other[1], mix) * sign_tw * arc
	var contact: Dictionary = _act.get("b", {})
	var active := rig.lead() if sign_tw > 0.0 else rig.rear()
	var brace := rig.rear() if sign_tw > 0.0 else rig.lead()
	var follow: bool = not _queue.is_empty() and _queue[0].get("side") == side and _queue[0].get("type") == "golpe"
	var load := 0.69 + clampf(float(contact.get("impulse", 0.44)), 0.0, 1.0) * 0.44
	var recoil := clampf(float(contact.get("recoil", 0.12)), 0.0, 0.64)
	if k not in KICKS and k not in SPINS:
		# No retorno o cotovelo dobra antes de o ombro perder a rotação.
		var back := smoothstep(0.14, 0.53 - recoil * 0.15, recovery) * (1.0 - smoothstep(0.69, 1.0, recovery))
		var fold := 26.0 + recoil * 16.0 if bool(contact.get("hit", false)) else 17.0
		_add(pose, {active + "a_e":fold, active + "a_s":-4.5, "head":6.0, brace + "a_s":6.0}, back * (1.0 - 0.41 * float(_strain[side])))
		_add(pose, {brace + "l_k":12.0, brace + "l_h":5.0, "x":0.065 if follow else -0.14,
			"crouch":0.092, "tw":sign_tw * 9.0}, arc * load)
	elif k not in SPINS and not k.begins_with("chute_"):
		# A coxa permanece alta enquanto a canela recolhe. A outra
		# perna recebe primeiro a carga e libera o calcanhar no giro.
		var tuck := smoothstep(0.20, 0.42, recovery) * (1.0 - smoothstep(0.55, 0.84, recovery))
		var drop := smoothstep(0.51, 0.76, recovery) * (1.0 - smoothstep(0.76, 1.0, recovery))
		_add(pose, {active + "l_k":24.0, active + "l_h":10.0, active + "a_s":15.0,
			brace + "l_pivot":0.34, "tw":sign_tw * 12.0}, tuck * load)
		_add(pose, {"crouch":0.11, "torso":4.0, brace + "l_k":9.0, "x":-0.11}, drop * rig.inertia)
	if k not in SPINS:
		rig.style_motion.transition(pose, rig.lead(), active, k in KICKS, arc * (0.38 if follow else 0.72))
	_add(pose, motion[2], arc * (1.0 - mix))
	if mix > 0.0:
		_add(pose, other[2], arc * mix)


func _react(pd: Dictionary, rd: Rig2D, dir: float, b: Dictionary, p: float) -> void:
	var z := String(b.get("z", "head"))
	var k := String(b.get("k", ""))
	if bool(b.get("hit", false)):
		var contact := _contact_time(k)
		# A primeira articulação absorve o choque. Tronco e base cedem depois,
		# antes de recuperar o equilíbrio em vez de rebobinar a pose inteira.
		var q := clampf((p - contact) / (1.0 - contact), 0.0, 1.0)
		var snap := smoothstep(0.0, 0.105, q) * (1.0 - smoothstep(0.12, 0.58, q))
		var absorb := smoothstep(0.035, 0.26, q) * (1.0 - smoothstep(0.33, 0.84, q))
		var recover := smoothstep(0.24, 0.56, q) * (1.0 - smoothstep(0.6, 1.0, q))
		# A base já cede durante a retração de quem golpeou. Voltar à
		# guarda por um quadro aqui interromperia a trajetória do corpo.
		if not _queue.is_empty():
			var after: Dictionary = _queue[0]
			var down: bool = after.type in ["kd", "balanca"] or (after.type == "fim" and after.get("m", "") in ["KO", "TKO"])
			if down and after.side == b.side and after.get("pos") != "chao":
				var release := smoothstep(0.26, 0.88, q)
				recover *= 1.0 - release
				var tilt := 7.0 if after.get("ko", "") in ["cara", "corpo"] else -10.0
				_add(pd, _resolve(rd, dir, {"torso":tilt, "spine":tilt * 0.46, "head":-5.0,
					"crouch":0.19, "Rl_k":12.0, "x":-0.27, "La_s":-17.0, "Ra_s":-9.0}), release)
		var pw := _reaction_load(b)
		# Sem impulso suficiente não há um passo completo para recuperar a base.
		var step := smoothstep(0.12,0.95,pw)
		absorb *= 0.52 + 0.48 * step
		recover *= 0.38 + 0.62 * step
		# A componente tangencial gira mais que empurra. A fita pode
		# registrar o tipo do contato mesmo sem o valor de desequilíbrio.
		var lateral := -1.0 if String(CONTACT.get(k, ["Ra"])[0]).begins_with("R") else 1.0
		match b.get("impact_kind", ""):
			"glance":
				_add(pd, {"tw": 12.0 * lateral}, snap)
				snap *= 0.38
				absorb *= 0.41
				recover *= 0.33
			"damped":
				snap *= 0.69
				absorb *= 0.83
				recover *= 0.74
		if b.has("imbalance"):
			var loss := clampf(float(b.imbalance), 0.0, 1.0)
			absorb *= 0.72 + 0.9 * loss
			recover *= 0.65 + 1.28 * loss
			# A primeira correção é da bacia. O pé traseiro recebe o peso
			# quando o tronco retorna e o ombro oposto compensa o giro.
			_add(pd, _resolve(rd, dir, {"Rl_h": -13.0, "Rl_k": 18.0, "La_s": -16.0, "x": -0.22,
				"crouch": 0.15, "spine": 6.0, "tw": -8.0 * lateral}), recover * loss)
		match z:
			"body":
				if k == "chute_frontal_salto":
					_add(pd, _resolve(rd, dir, {"torso":-21.0, "x":-0.36, "Rl_k":16.0, "Ll_h":16.0}), absorb * pw)
				elif k == "cotovelada_corpo":
					_add(pd, {"tw":-24.0, "crouch":0.14}, absorb * pw)
				# Dobra no golpe: o ar sai, o cotovelo desce para proteger o fígado e o quadril foge para
				# trás (a cabeça quase não vem para a frente; se viesse, afundava no peito de quem bateu).
				_add(pd, {"spine": 11.0 * pw, "x": -0.5 * pw, "rib": -0.8}, snap)
				_add(pd, {"torso": 15.0 * pw, "crouch": 0.19 * pw, "head": 10.0, "x": -0.23 * pw}, absorb)
				_add(pd, {"na_s": -29.0, "na_e": 26.0, "fa_s": -23.0}, absorb + 0.45 * recover)
			"leg", "legs":
				# A perna da frente cede de lado e o peso cai na de trás.
				_add(pd, _resolve(rd, dir, {"Ll_k": 46.0 * pw, "Ll_h": -16.0, "rot": 4.0 * pw}), snap)
				_add(pd, _resolve(rd, dir, {"Rl_k": 16.0, "crouch": 0.22 * pw, "torso": -8.0, "x": -0.28}), absorb)
				_add(pd, {"tw": -11.0, "torso": 4.0, "crouch": 0.07}, recover)
			_:
				# O mesmo sentido de rotação governa a batida e o recuo.
				# O queixo sobe no uppercut e abaixa na cotovelada descendente.
				var axis: Vector2 = _act.get("head_axis",Vector2(0.84,0.0))
				var turn := axis.y * 26.0 * pw
				_add(pd, {"head": -29.0 * pw * axis.x, "tw": turn * 0.71, "x": -0.03 * pw}, snap)
				_add(pd, {"torso": -7.0 * pw, "x": -0.12 * pw, "tw": turn * 0.45, "na_s": -17.0, "fa_s": -11.0}, absorb)
				_add(pd, {"head": 7.0 * pw * axis.x, "tw": -turn * 0.25, "crouch": 0.1 * pw, "na_e": 9.0, "fa_e": 6.0}, recover)
		return
	var impact := _contact_time(k)
	var amt2 := _ext(p, maxf(0.04, impact - 0.31), impact - 0.025, impact + 0.075)
	var exit_phase := smoothstep(impact, impact + 0.16, p) * (1.0 - smoothstep(impact + 0.16, 1.0, p))
	var defense := _defense(b, rd)
	if _direct.has("heads") and defense in ["slip", "roll", "lean", "back"]:
		# A cabeça já saiu do lugar com o motor, com os pés onde estavam.
		return
	# A saída recupera o apoio da escola depois que a luva já passou.
	if exit_phase > 0.0 and rd.style_motion.active:
		var rebound := exit_phase * smoothstep(impact + 0.08, impact + 0.22, p)
		rd.style_motion.read_range(pd, rd.lead(), 0.0, rebound * 0.65, bool(b.get("cage", false)))
	if defense in ["slip", "roll", "duck", "esquiva"]:
		_add(pd, {"tw": -18.0, "torso": -9.0, "x": 0.21, "head": -10.0}, exit_phase)
		if CONTACT.has(k) and String(CONTACT[k][0]).ends_with("a"):
			# A cabeça desenha um U. Primeiro o peso recua, depois o
			# joelho da frente absorve a mudança de apoio na saída.
			var enter := smoothstep(0.04, impact, p) * (1.0 - smoothstep(impact, impact + 0.18, p))
			var swing := smoothstep(impact - 0.085, impact + 0.085, p) * (1.0 - smoothstep(impact + 0.085, 0.92, p))
			var depth := 1.0 if defense in ["roll", "duck"] else 0.53
			_add(pd, _resolve(rd, dir, {"Rl_k":14.0, "x":-0.20, "crouch":0.094, "Ra_s":7.0}), enter * depth)
			_add(pd, _resolve(rd, dir, {"Ll_k":15.0, "x":0.094, "head":-5.0, "La_e":11.0}), swing * depth)
			pd[rd.rear() + "l_pivot"] += 0.36 * swing * depth
	elif defense in ["back", "lean", "legback"]:
		_add(pd, _resolve(rd, dir, {"Rl_k": 17.0, "Ll_h": 12.0, "torso": 8.0, "x": 0.16}), exit_phase)
	elif defense in ["cover", "block", "parry", "check"]:
		_add(pd, {"fa_e": 11.0, "na_s": -9.0, "crouch": 0.10, "tw": -13.0}, exit_phase)
	match defense:
		"check":
			# Canela na canela: o joelho sobe para fora e a guarda fecha.
			_mix(pd, _resolve(rd, dir, {"Ll_h": 76.0 if z == "body" else 66.0, "Ll_k": 104.0, "La_s": 52.0, "La_e": 132.0}), amt2)
			_add(pd, {"torso": -6.0}, amt2)
		"legback":
			# Tira a perna da frente do caminho e o chute passa no vazio.
			_mix(pd, _resolve(rd, dir, {"Ll_h": -4.0, "Ll_k": 34.0, "Rl_h": -30.0, "Rl_k": 16.0}), amt2)
			_add(pd, {"x": -0.45}, amt2)
		"cover", "block":
			# Dois planos de defesa. A mão de trás continua no rosto quando
			# o cotovelo da frente desce para proteger a linha da cintura.
			var high := z == "head"
			var shell := defense == "cover"
			var arm := 76.0 if shell else 84.0
			var guard := {"La_s": arm if high else 22.0, "La_e": 137.0 if high else 144.0,
				"Ra_s": 68.0 if high else 61.0, "Ra_e": 137.0}
			if not high and CONTACT.has(k) and cover_arm(k, String(CONTACT[k][0]), rigs[int(_act.side)], rd) == rd.rear():
				# O circular da outra perna chega do lado de trás: é aquele cotovelo que desce.
				guard = {"Ra_s": 22.0, "Ra_e": 144.0, "La_s": 61.0, "La_e": 137.0}
			_mix(pd, _resolve(rd, dir, guard), amt2)
			_add(pd, {"x": -0.16, "head": 8.0, "torso": 3.0 if high else 11.0, "crouch": 0.08}, amt2)
			var load := clampf(float(b.get("dmg", 0.34)) + (0.58 if k in KICKS else 0.27), 0.28, 1.1)
			var give := smoothstep(impact, impact + 0.06, p) * (1.0 - smoothstep(impact + 0.06, impact + 0.27, p))
			_add(pd, _resolve(rd, dir, {"La_e": 7.0, "La_s": 4.5, "Ra_s": 1.5,
				"tw": -10.0, "rib": -0.42, "spine": -3.0 if high else 8.0}), give * load)
			_add(pd, {"x": -0.19, "torso": -4.5 if high else 3.0, "crouch": 0.085}, exit_phase * load)
		"duck":
			_add(pd, {"head": 18.0, "torso": 18.0, "crouch": 0.34}, amt2)
		"slip":
			# Cabeça para fora da linha do soco, ombro da frente subindo, pronto para devolver.
			_add(pd, {"head": 16.0, "torso": 22.0, "crouch": 0.2, "tw": -24.0, "x": 0.12}, amt2)
		"roll":
			# Pêndulo por baixo do cruzado: dobra os joelhos e passa de um lado para o outro.
			_add(pd, {"crouch": 0.55, "torso": 24.0, "head": 8.0, "tw": 30.0 * sin(clampf((p - 0.15) / 0.5, 0.0, 1.0) * PI * 2.0)}, amt2)
		"lean":
			# Recuo do muay thai: o tronco vai para trás sem tirar os pés e o braço da frente mede a distância.
			_add(pd, {"torso": -26.0, "head": -6.0, "x": -0.12}, amt2)
			_mix(pd, _resolve(rd, dir, {"La_s": 96.0, "La_e": 12.0, "Rl_k": 30.0}), amt2)
		"parry":
			# Apara com a mão da frente e já sai de lado.
			_mix(pd, _resolve(rd, dir, {"La_s": 82.0, "La_e": 62.0}), amt2)
			_add(pd, {"x": -0.3, "torso": -4.0}, amt2)
		"esquiva":
			# Esquiva da capoeira: o corpo desce de lado, uma mão vai à lona e a outra protege o rosto.
			_add(pd, {"crouch": 0.75, "torso": 46.0, "head": -22.0, "x": -0.2}, amt2)
			_mix(pd, _resolve(rd, dir, {"La_s": 14.0, "La_e": 6.0, "Ra_s": 96.0, "Ra_e": 122.0}), amt2)
		_:
			_add(pd, {"x": -0.7, "torso": -10.0}, amt2)


## Contato do golpe: no instante em que ele chega, a mão (ou a canela, o joelho, o cotovelo) vai até
## o ponto do corpo do outro onde bate; bloqueado, para na guarda ou na canela dele. Se faltar
## alcance, o corpo entra mais um pouco.
func _contact(a: int, d: int, k: String, b: Dictionary, p: float, dir: float, e: float, pa: Dictionary) -> void:
	if not CONTACT.has(k):
		return
	var c: Array = CONTACT[k]
	var t := float(c[1])
	# Espalha a correção por todo o fim da extensão. Sincronizar o
	# contato só nos últimos dois quadros fazia o punho dar um salto.
	var windup := 0.245 if String(c[0]).ends_with("a") or b.get("z", "") == "head" else 0.166
	var w := smoothstep(maxf(0.028, t - windup), t, p) * (1.0 - smoothstep(t + 0.038, t + 0.285, p))
	if p > t + 0.54 and not _act.has("punch_start"):
		return
	var ra: Rig2D = rigs[a]
	var rd: Rig2D = rigs[d]
	var code := String(c[0])
	var side := "n" if (dir > 0.0) != ra.southpaw else "f"
	if code.begins_with("R"):
		side = "f" if side == "n" else "n"
	var part := code.substr(1, 1)
	var dl := rd.lead()
	var z := String(b.get("z", "head"))
	if part == "l" and k in KICKS:
		if z == "legs":
			z = "leg"
		var release := 0.24 if k.begins_with("chute_frontal") else (0.18 if bool(b.get("hit", false)) else 0.14)
		w = smoothstep(t * 0.52, t, p) * (1.0 - smoothstep(t + 0.018, t + release, p))
		if z == "head" and bool(b.get("hit", false)) and p > t:
			w = 1.0 - smoothstep(t + 0.14, t + 0.32, p)
		if z == "body" and bool(b.get("hit", false)) and not k.begins_with("chute_frontal") and p > t:
			w = 1.0 - smoothstep(t + 0.12, t + 0.30, p)
	elif part == "k" and k != "joelhada_voadora":
		w = smoothstep(t * 0.43, t, p) * (1.0 - smoothstep(t + 0.056, t + 0.26, p))
	var tgt: Array = []
	if bool(b.get("hit", false)):
		if part == "e":
			tgt = ["belly", -0.31, 0.21] if z == "body" else ["chin", -0.12, 0.13]
		elif part == "a":
			if k == "jab_ombro":
				tgt = [dl + "a_sh", -0.23, 0.03]
			elif k == "jab_peito":
				tgt = ["chest", -0.1, 0.0]
			elif z == "body":
				tgt = ["belly", -0.068, 0.2]
			elif k in ["uppercut", "uppercut_frente", "jab_ascendente", "uppercut_saida", "uppercut_intercepta", "uppercut_curto", "uppercut_circular"]:
				tgt = ["chin", -0.32, -0.12]
			elif k.begins_with("overhand"):
				tgt = ["head", -0.57, 0.19]
			else:
				tgt = ["chin", -0.40, 0.18]
		elif part == "k":
			if z == "legs" or z == "leg":
				tgt = [dl + "l_kn", 0.1, 0.45]
			elif k == "joelhada_puxada":
				tgt = ["belly", -0.075, 0.29]
			else:
				tgt = ["chin", -0.1, -0.25] if z == "head" else ["belly", -0.1, 0.0]
		else:
			match k:
				"chute_frontal", "chute_frontal_tras", "chute_frontal_passo", "chute_frontal_troca", "chute_frontal_salto":
					tgt = ["chin", -0.55, -0.2] if z == "head" else ["belly", -0.55, -0.05]
				"chute_frontal_rosto":
					tgt = ["chin", -0.55, -0.2]
				"chute_lateral_perna":
					tgt = [dl + "l_kn", -0.04, 0.58]
				"chute_obliquo":
					tgt = [dl + "l_kn", -0.5, 0.15]
				"chute_lateral", "chute_lateral_passo", "chute_lateral_tras":
					tgt = ["belly", -0.25, 0.0]
				"chute_machado":
					# Calcanhar descendo no alto da cabeça (ou na clavícula).
					tgt = ["head", -0.15, 0.35]
				"chute_panturrilha", "chute_panturrilha_frente", "chute_panturrilha_troca", "chute_panturrilha_interno":
					tgt = [dl + "l_an", 0.3, 0.6]
				"chute_giratorio":
					# Calcanhar no fígado (ou no queixo, quando sobe).
					tgt = ["chin", -0.4, 0.0] if z == "head" else ["belly", -0.45, 0.15]
				"chute_rodado", "chute_meia_lua", "chute_voador", "chute_gancho":
					tgt = ["head", -0.35, 0.0]
				_:
					if z == "leg":
						# Canela no meio da coxa (o chute baixo de verdade não bate no joelho).
						tgt = [dl + "l_kn", 0.49, 0.65]
					elif z == "body":
						tgt = ["belly", 0.38, 0.25]
					else:
						tgt = ["head", 0.02, -0.01]
	else:
		match _defense(b, rd):
			"block", "cover":
				if z == "head":
					tgt = [dl + "a_wr", -0.37, 0.07] if part in ["a", "e"] else [dl + "a_wr", -0.22, -0.18]
				else:
					tgt = [dl + "a_el", -0.25, 0.1] if part in ["a", "e", "k"] else [dl + "a_el", -0.16, 0.0]
			"check":
				if part in ["l", "k"]:
					tgt = [dl + "l_kn", 0.25, -0.5]
			"parry":
				if part == "a":
					tgt = [dl + "a_wr", -0.25, 0.0]
	if tgt.is_empty():
		# Mesmo sem um impacto, a projeção lateral da luva não deve
		# atravessar o rosto na extensão ou na volta da esquiva.
		if part == "a" and z == "head" and k not in SPINS and st.pos == "solto" and p > t - 0.28:
			_ik.append({"who": {"A": ra, "D": rd}, "gr": ["A", side + part, "D", "head", 0, 0, 0],
				"e": e, "w": 1.0, "direct": true, "strike": true, "k": k, "evade": _defense(b, rd)})
		return
	var limb := side + part
	var who := {"A": ra, "D": rd}
	var blocked_hand := part == "a" and not bool(b.get("hit", false))
	if part == "e" and bool(b.get("hit", false)) and z == "head":
		# O cotovelo sai pela tangente enquanto o ombro desfaz o giro.
		var unwind := smoothstep(t, t + 0.31, p)
		w = smoothstep(maxf(0.035, t - 0.25), t, p) * (1.0 - smoothstep(t + 0.16, minf(1.0, t + 0.41), p))
		tgt = ["head", -0.49 - 0.75 * unwind, -0.06 + 0.22 * sin(PI * unwind)]
	if _act.has("punch_start") and part == "a" and p > t:
		# O cotovelo já dobrou quando as molas reassumem. Assim os dois
		# caminhos se encontram na guarda e também no meio de uma série.
		var recoil := (p - t) / (1.0 - t)
		w = 1.0 - smoothstep(0.58, 0.958, recoil)
	elif bool(b.get("hit", false)) and part == "a" and p > t:
		# A luva comprime, corre pela superfície e solta o contato. Desacopla
		# do defensor antes do fim da volta, sem puxar o ombro atrás do alvo.
		var hook := k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("overhand")
		var pull := smoothstep(t + 0.028, t + (0.31 if hook else 0.26), p)
		w = 1.0 - smoothstep(t + (0.352 if hook else 0.16), minf(1.0, t + (0.533 if hook else 0.37)), p)
		tgt[1] = float(tgt[1]) - (1.15 if hook else 0.72) * pull
		tgt[2] = float(tgt[2]) + sin(PI * pull) * (0.13 if k.begins_with("uppercut") else -0.08)
	if blocked_hand and p > t and not _act.has("punch_start"):
		# A pose sem restrição ainda está estendendo o braço. Soltar a mão
		# aqui deixa a luva passar pela guarda na recuperação. Recolhe em
		# direção ao próprio ombro e só então devolve o controle à pose.
		var recovery := smoothstep(t + 0.036, t + 0.43, p)
		w = 1.0 - smoothstep(t + 0.34, minf(1.0, t + 0.53), p)
		var pivot: Vector2 = SubScenes.joints_of(ra)[side + "a_sh"]
		var anchor: Vector2 = SubScenes.joints_of(rd)[tgt[0]]
		var room := maxf(0.0, (pivot.x - anchor.x) * -e - 0.92)
		tgt[1] = float(tgt[1]) - minf(0.85, room) * recovery
		tgt[2] = float(tgt[2]) + 0.12 * sin(recovery * PI)
	if w > 0.0:
		var link := {"who": who, "gr": ["A", limb, "D", tgt[0], tgt[1], tgt[2], float(c[2])], "e": e, "w": w, "direct": true, "strike": true, "k": k}
		if _act.has("release_origin"):
			link["release_origin"] = _act.release_origin
		_ik.append(link)
	if not bool(b.get("hit", false)) and not blocked_hand:
		return
	if p > t + 0.36 or (part in ["a", "e"] and p > t + 0.05 and not blocked_hand):
		return
	# Alcance: se o braço (ou a perna) esticado não vai chegar, o corpo entra o que falta (ou segura
	# um pouco, se estiver em cima demais). A conta é feita desde o começo do golpe, com a pose que
	# ele vai ter no contato, para o passo sair junto com o golpe.
	var plan := _planned(k, ra, dir, t, z)
	var ja := SubScenes.joints_of(ra)
	var Uh := float(ja["U"])
	var P := (SubScenes.joints_of(rd)[String(tgt[0])] as Vector2) + Vector2(float(tgt[1]) * e, -float(tgt[2]))
	var root: Vector2 = ja[side + "a_sh"] if part in ["a", "e"] else ja["hip"]
	var sgn := signf(ra.dir * e)
	var fwd := (P.x - root.x) * e + float(ra.pose.get("x", 0.0)) * sgn
	if part in ["a", "e"]:
		fwd -= (sin(deg_to_rad(float(plan["torso"]))) - sin(deg_to_rad(float(ra.pose.get("torso", 0.0))))) * ra.torso_length * 0.9 * Uh * sgn
	var dyp := P.y - root.y
	var reach := ({"a": (ra.upper_arm + ra.forearm) * ra.reach_k, "e": ra.upper_arm * ra.reach_k, "l": ra.thigh_length + ra.shin_length, "k": ra.thigh_length}[part] as float) * Uh * 0.96
	if part == "a":
		reach *= _punch_reach(k)
		if z == "head" and (k.begins_with("jab") or k.begins_with("direto")):
			reach += _glove_length(ra, Uh, 0.65)
	var need := fwd - sqrt(maxf(0.04, reach * reach - dyp * dyp))
	# O cotovelo é curto: de longe, o corpo inteiro entra no giro (o passo cruzado da cotovelada giratória).
	var room_back := -0.73 if blocked_hand else (-0.45 if part in ["a", "l"] else 0.0)
	# Se o rival já entrou por dentro do arco, encurta a passada
	# desde a preparação. O cotovelo precisa de espaço para girar
	# à frente do ombro mesmo quando a cabeça do rival está baixa.
	var short_elbow := part == "e" and k not in SPINS and bool(b.get("hit", false))
	if short_elbow:
		room_back = -reach
	var extra := clampf(need - float(plan["x"]) * sgn, room_back, 3.0 if part == "e" else 1.5)
	if String(_prev.get("pos", "")) == "clinch" or String(st["pos"]) == "clinch":
		extra = clampf(extra, 0.0, 0.5)
	if not blocked_hand or p <= t or not _act.has("reach"):
		_act["reach"] = lerpf(float(_act.get("reach", extra)), extra, 0.25)
	# O que passa de um palmo vira passo: o corpo inteiro entra (pé da frente primeiro, o de trás
	# arrastado atrás), em vez de esticar o quadril até a base virar um afundo.
	var lean := minf(float(_act["reach"]), STEP_FREE)
	if short_elbow:
		lean = maxf(lean, -STEP_FREE)
	_act["step"] = float(_act["reach"]) - lean
	pa["x"] = float(pa.get("x", 0.0)) + lean * sgn * smoothstep(0.06, t - 0.04, p) * (1.0 - smoothstep(t + 0.1, t + 0.34, p))


## x e inclinação do tronco que o golpe terá no instante `t` (para medir o alcance antes da hora).
func _planned(k: String, ra: Rig2D, dir: float, t: float, z: String = "") -> Dictionary:
	if MOVES.has(k) and String(st["pos"]) != "clinch":
		var tmp := ra.stance()
		tmp["x"] = 0.0
		_keyed(tmp, ra, dir, _strike_keys(k, ra, z, dir), t, true)
		return {"x": float(tmp["x"]), "torso": float(tmp.get("torso", 0.0))}
	var over: Dictionary = STRIKE.get(k, STRIKE["jab"])
	return {"x": 0.0 if String(st["pos"]) == "clinch" else float(over.get("x", 0.0)), "torso": float(over.get("torso", 10.0))}


## Depois de aparar ou receber a mão, postar o antebraço livre,
## levantar a bacia e recuperar a linha do queixo. A pressão por
## cima limita a ponte. O mesmo compasso orienta as duas vistas.
static func _floor_response(p: float, at: float, hit: bool, pin: float, frame: float) -> Vector3:
	# Primeiro sustentar o bloqueio ou absorver a pancada. Só soltar
	# a mão do antebraço depois que o punho rival começou a sair.
	var lag := 0.142 if hit else 0.091
	var f := clampf(frame,0.0,1.0)
	var freedom := 1.0 - 0.75*clampf(pin,0.0,1.0)
	var post := smoothstep(at+lag,at+lag+0.143,p)*(1.0-smoothstep(0.71,0.962,p))
	var bridge := smoothstep(at+lag+0.042,at+lag+0.201,p)*(1.0-smoothstep(0.75,0.997,p))
	var cover := smoothstep(at+0.087,at+0.168,p)*(1.0-smoothstep(0.728,0.983,p))
	var work := (0.37+0.63*f)*freedom*(0.62 if hit else 1.0)
	return Vector3(post*work,bridge*work,cover*(0.81 if hit else 0.43))


## Ground and pound: o braço sobe atrás da orelha e desce com o peso do tronco até o rosto de quem
## está embaixo, que cobre a cabeça com os antebraços.
func _gnp(pa: Dictionary, pd: Dictionary, p: float, b: Dictionary, ra: Rig2D, dir: float, rd: Rig2D = null) -> void:
	var arm := String(_act.get("arm", ra.rear() + "a"))
	_act["arm"] = arm
	var at := _contact_time(String(b.get("k", "")))
	var e := smoothstep(0.13, at, p) * (1.0 - smoothstep(at + 0.028, 0.84, p))
	# Uma única armação. Usar 1 - extensão aqui fazia a mão subir
	# de novo acima da cabeça no fim de cada golpe, mesmo sem sequência.
	var cham := smoothstep(0.0, 0.15, p) * (1.0 - smoothstep(0.17, at, p))
	var release := smoothstep(at + 0.035, 0.69, p) * (1.0 - smoothstep(0.72, 1.0, p))
	var lean := float(pa.get("torso", 0.0))
	# Três jeitos de bater por cima (escolhidos pelo tempo do lance, sem sorteio): o soco que sai da
	# postura, a cotovelada que desce dobrada e o martelo com o braço esticado acima da cabeça.
	# O lance já diz qual foi (`gk`, do motor); replay antigo sem isso escolhe pelo tempo do lance.
	var v := int(absf(float(b.get("t", 0.0))) * 7.0) % 5
	var kind := String(b.get("gk", "soco" if v < 3 else ("cotovelada" if v == 3 else "martelo")))
	_act["gk"] = kind
	match kind:
		"joelhada":
			# Joelhada nos cem quilos: o joelho de cima recolhe e entra nas costelas.
			_mix(pa, {"nl_h": 30.0, "nl_k": 125.0, "torso": lean - 8.0, "y": 0.12}, cham)
			_mix(pa, {"nl_h": 86.0, "nl_k": 112.0, "torso": lean + 10.0, "y": 0.08}, e)
		"cotovelada":
			_mix(pa, {arm + "_s": 150.0, arm + "_e": 155.0, "torso": lean - 20.0, "head": -6.0}, cham)
			_mix(pa, {arm + "_s": 70.0, arm + "_e": 150.0, "torso": lean + 30.0, "head": 10.0}, e)
		"martelo":
			_mix(pa, {arm + "_s": 178.0, arm + "_e": 12.0, "torso": lean - 22.0}, cham)
			_mix(pa, {arm + "_s": 62.0, arm + "_e": 8.0, "torso": lean + 20.0}, e)
		_:
			_mix(pa, {arm + "_s": 165.0, arm + "_e": 80.0, "torso": lean - 14.0}, cham)
			_mix(pa, {arm + "_s": 40.0, arm + "_e": 2.0, "torso": lean + 18.0}, e)
	var hit := bool(b.get("hit", true))
	var cover := smoothstep(0.055, 0.32, p) * (1.0 - smoothstep(0.62, 0.98, p))
	_mix(pd, GROUND_COVER, cover * (0.55 if hit else 1.0))
	var direction := 1.0 if arm == "na" else -1.0
	var pin := clampf(float(b.get("pin", 0.0)), -1.0, 1.0)
	var posture := clampf(float(b.get("posture", 0.5)), 0.0, 1.0)
	var compression := smoothstep(at - 0.095, at + 0.05, p) * (1.0 - smoothstep(at + 0.075, 0.8, p))
	var post := "fa" if arm == "na" else "na"
	if kind != "joelhada":
		# O peso muda do joelho para a mão de apoio. Quem tem a
		# postura quebrada arma curto e precisa se recompor antes.
		var reach := 0.50 + posture * 0.52
		var turn := direction * (24.0 if kind == "martelo" else 18.0)
		_add(pa, {"tw":-turn, "spine":-9.0, "x":-0.13, "head":-8.0, post + "_e":-14.0}, cham * reach)
		_add(pa, {"tw":turn, "rib":-0.46, "spine":8.0, "head":6.0, "x":0.13}, compression * reach)
		_add(pa, {"tw":-0.55 * turn, "torso":-13.0 * reach, "x":-0.12,
			arm + "_e":24.0, arm + "_s":13.0, post + "_s":-9.0}, release)
		var frame := clampf(float(b.get("frame", 0.0)), 0.0, 1.0)
		_add(pd, {"tw":-18.0 * direction, "head":9.0, "spine":7.0, "x":-0.12,
			post + "_e":-32.0, post + "_s":-18.0}, frame * cover * (1.0 - 0.46 * pin))
		_add(pd, {"nl_h":14.0, "fl_h":-8.0, "tw":14.0 * direction, "rib":0.36}, release * (1.0 - 0.52 * pin))
	if b.has("posture"):
		var rise := (posture - 0.42) * cham
		_add(pa, {"torso":-28.0, "y":0.26, post + "_s":-19.0, post + "_e":-18.0}, rise)
	var body := String(b.get("z", "head")) == "body"
	# O antebraço desvia a mão antes da pancada. Uma defesa atrasada
	# vira o ombro e puxa o joelho do mesmo lado na recuperação.
	var shield := smoothstep(0.06, at, p) * (1.0 - smoothstep(at + 0.08, 0.81, p))
	var recoil := smoothstep(at, at + 0.14, p) * (1.0 - smoothstep(at + 0.17, 0.96, p))
	if not hit:
		_add(pd, {"tw":-25.0*direction, "head":14.0, "y":0.09, "na_s":-17.0, "na_e":21.0}, shield)
		_add(pa, {"tw":-16.0*direction, "x":-0.13, "head":-9.0}, recoil)
	else:
		var load := clampf(0.24 + float(b.get("dmg", 0.46)), 0.28, 1.0)
		_add(pd, {"nl_h":-16.0, "fl_k":19.0, "tw":12.0*direction,
			"head":-9.0 if not body else 13.0, "y":0.11, post+"_e":22.0}, recoil * load)
	if hit:
		_add(pd, {"head":6.0 if body else -26.0, "torso":14.0 if body else -4.0,
			"rib":-0.69 if body else -0.22, "tw":direction * 14.0}, compression)
	if kind!="joelhada" and int(_act.get("side",-1))==int(st.get("top",-2)) and st.get("g","") in ["guarda","meia","montada","lateral"]:
		var defend := _floor_response(p,at,hit,pin,float(b.get("frame",0.0)))
		var carry := smoothstep(at-0.19,at+0.053,p)*(1.0-smoothstep(at+0.123,0.958,p))
		carry *= (0.42+0.58*float(b.get("posture",0.5)))*(1.0-0.49*float(b.get("frame",0.0)))
		_add(pa,{"torso":9.6,"spine":3.0,"head":-6.0,"x":0.084,"tw":direction*8.0},carry)
		_add(pd,{post+"_s":29.0,post+"_e":-38.0,"head":7.0,"spine":6.0},defend.x)
		_add(pd,{"y":0.21,"tw":direction*17.0,"nl_k":12.0,"fl_k":-9.0},defend.y)
		_add(pd,{arm+"_s":-12.0 if body else 11.0,arm+"_e":23.0},defend.z)
		_add(pa,{"tw":-direction*11.0,"x":-0.139,"torso":-6.8,"y":0.13},defend.y)
	if rd != null:
		var w := smoothstep(0.19, at, p) * (1.0 - smoothstep(at + 0.07, 0.78, p))
		if w > 0.0:
			var limb := arm
			if kind == "cotovelada":
				limb = arm.left(1) + "e"
			elif kind == "joelhada":
				limb = "nk"
			var tgt: Array = ["belly" if body else "head", 0.0, 0.15] if hit else (["belly", 0.24, -0.15] if body else ["na_wr", 0.0, 0.15])
			_ik.append({"who": {"A": ra, "D": rd}, "gr": ["A", limb, "D", tgt[0], tgt[1], tgt[2], -1.0],
				"e": dir, "w": w, "direct": true, "strike": true})


## Queda: entrada nas pernas (baixa, joelho no chão) ou pegada de arremesso que levanta e derruba;
## quando falha, o outro sprawla por cima.
## Dentro da mesma família de quedas, a entrada e a retirada do
## último apoio mudam conforme a técnica registrada na simulação.
func _td_leverage(pa: Dictionary, pd: Dictionary, p: float, td: String, ra: Rig2D, rd: Rig2D, ea: float, dd: float) -> void:
	var load := smoothstep(0.075,0.238,p)*(1.0-smoothstep(0.275,0.39,p))
	var lift := smoothstep(0.222,0.36,p)*(1.0-smoothstep(0.41,0.50,p))
	var turn := smoothstep(0.312,0.425,p)*(1.0-smoothstep(0.438,0.5,p))
	match td:
		"ankle_pick":
			_add(pd,_resolve(rd,dd,{"torso":26.0,"head":7.0,"Ll_h":-24.0,"Ll_k":-18.0,"crouch":0.32}),load)
			_add(pa,_resolve(ra,ea,{"crouch":0.48,"Ll_k":31.0,"Ll_h":15.0,"tw":-19.0,"torso":17.0,"head":-12.0}),load)
			_add(pd,_resolve(rd,dd,{"Ll_k":-23.0,"Ll_h":-15.0,"tw":18.0,"rot":12.0}),lift)
			_add(pa,_resolve(ra,ea,{"tw":24.0,"torso":11.0,"Ll_k":19.0,"Rl_pivot":0.51}),lift)
		"single_baixa":
			_add(pa,_resolve(ra,ea,{"crouch":0.63,"Ll_k":41.0,"Ll_h":21.0,"Rl_h":-21.0,"torso":24.0,"head":-16.0}),load)
			_add(pa,_resolve(ra,ea,{"crouch":0.49,"tw":-24.0,"torso":17.0,"Ll_k":23.0,"Rl_pivot":0.64}),lift)
			_add(pd,_resolve(rd,dd,{"torso":12.0,"Ll_h":-18.0,"Ll_k":-13.0,"tw":-21.0}),lift)
		"baiana":
			_add(pa,_resolve(ra,ea,{"Rl_h":-22.0,"Ll_h":14.0,"tw":-19.0,"head":-13.0}),load)
			_add(pa,_resolve(ra,ea,{"tw":25.0,"x":0.17,"Ll_pivot":0.86,"Rl_h":26.0,"Rl_k":16.0}),lift)
			_add(pd,{"tw":-32.0,"rot":8.0,"y":0.14,"fl_h":19.0,"nl_h":-14.0},turn)
		"harai":
			# Varrida por fora. A perna fica estendida e o quadril
			# atravessa a base antes da rotação dos dois ombros.
			_add(pa,_resolve(ra,ea,{"Rl_h":-36.0,"Rl_k":-9.0,"tw":19.0,"Ll_pivot":0.77,"torso":16.0}),lift)
			_add(pd,_resolve(rd,dd,{"Rl_h":-28.0,"Ll_k":-11.0,"tw":-23.0,"rot":10.0}),turn)
		"suplex":
			_add(pa,_resolve(ra,ea,{"crouch":0.21,"Ll_k":17.0,"Rl_k":22.0,"spine":-6.0}),load)
			_add(pa,{"torso":-18.0,"spine":-9.0,"tw":-23.0,"x":-0.17},lift)
			_add(pd,{"rot":22.0,"y":0.27,"tw":-26.0,"nl_k":-22.0,"fl_k":-19.0},lift)
		"pegada_cinto":
			_add(pa,_resolve(ra,ea,{"tw":24.0,"Ll_h":14.0,"Ll_pivot":0.72}),lift)
			_add(pd,{"tw":-24.0,"y":-0.47,"fl_h":-18.0,"fl_k":-21.0},lift)
		"corpo":
			_add(pa,_resolve(ra,ea,{"torso":14.0,"Rl_h":-16.0,"Rl_k":-9.0,"Rl_pivot":0.59}),lift)
			_add(pd,{"y":-0.63,"torso":-16.0,"tw":15.0},lift)


func _takedown(pa: Dictionary, pd: Dictionary, p: float, b: Dictionary, pxs: Array, a: int, d: int, dirs: Array = []) -> void:
	var td := String(b.get("td", ""))
	var ok := bool(b.get("ok", false))
	var throw := td in THROWS
	var da := 1.0 if a == 0 else -1.0
	var kind := String(TD_KIND.get(td, ""))
	if ok and kind != "" and p < 0.5 and not dirs.is_empty():
		var ra: Rig2D = rigs[a]
		var rd: Rig2D = rigs[d]
		var dd := float(dirs[d])
		# As mãos fecham onde a queda pede: atrás dos joelhos, na perna da frente, ou na gola e na manga.
		var who := {"A": ra, "D": rd}
		var dl := rd.lead()
		var dr := rd.rear()
		var ea := float(dirs[a])
		var gw := smoothstep(0.2, 0.3, p)
		if kind in ["single","double"] and p > 0.13:
			# O motor já marcou a guarda que virá. Só sobrepor a perna
			# fechada à cabeça de quem entrou depois de tocar a lona.
			_hold_draw = [[d,1],[a,1],[d,3],[a,3]]
		match kind:
			"double":
				_ik.append({"who": who, "gr": ["A", "na", "D", dl + "l_kn", 0.3, 0.15, -1.0], "e": ea, "w": gw, "direct": true})
				_ik.append({"who": who, "gr": ["A", "fa", "D", dr + "l_kn", 0.3, 0.2, -1.0], "e": ea, "w": gw, "direct": true})
			"single":
				# Na entrada baixa a mão de fora pega o calcanhar. No
				# ankle pick a outra continua na nuca até o pé sair da lona.
				var low := td in ["ankle_pick","single_baixa"]
				var hold := td == "ankle_pick"
				var pickup := ["A","na","D",dl+"l_an",0.17,0.08,-1.0] if low else ["A","na","D",dl+"l_kn",0.3,0.1,-1.0]
				var brace := ["A","fa","D","nape",0.2,0.0,-1.0] if hold else ["A","fa","D",dl+"l_kn",0.05,-0.4,-1.0]
				var pull := smoothstep(0.04,0.14,p)*(1.0-smoothstep(0.34,0.48,p)) if hold else gw
				_ik.append({"who":who, "gr":pickup, "e":ea, "w":gw, "direct":true})
				_ik.append({"who":who, "gr":brace, "e":ea, "w":pull, "direct":true})
			"slam":
				gw = smoothstep(0.08, 0.18, p)
				_ik.append({"who": who, "gr": ["A", "na", "D", "back", -0.24, -0.62, -1.0], "e": ea, "w": gw, "direct": true})
				_ik.append({"who": who, "gr": ["A", "fa", "D", "back", -0.24, -0.45, -1.0], "e": ea, "w": gw, "direct": true})
			"reap":
				gw = smoothstep(0.06, 0.16, p) * (1.0 - smoothstep(0.42, 0.5, p))
				_ik.append({"who": who, "gr": ["A", "na", "D", "chest", 0.0, 0.0, -1.0], "e": ea, "w": gw, "direct": true})
				_ik.append({"who": who, "gr": ["A", "fa", "D", "nape", 0.0, 0.0, -1.0], "e": ea, "w": gw, "direct": true})
			_:
				gw = smoothstep(0.08, 0.18, p)
				_ik.append({"who": who, "gr": ["A", "na", "D", "nape", 0.0, 0.0, -1.0], "e": ea, "w": gw, "direct": true})
				_ik.append({"who": who, "gr": ["A", "fa", "D", dl + "a_el", 0.0, 0.0, -1.0], "e": ea, "w": gw, "direct": true})
		if kind in ["double", "single", "slam", "throw"]:
			# Quem defende briga até o fim: uma mão empurra a nuca e a outra trava as costas dele. Já
			# caindo, a de trás larga e procura a lona.
			var fight := smoothstep(0.13, 0.24, p)
			var reach_mat := smoothstep(0.39, 0.45, p)
			_ik.append({"who": who, "gr": ["D", "na", "A", "nape", -0.12, 0.06, 1.0], "e": dd, "w": fight, "direct": true})
			if reach_mat < 0.5 or kind in ["slam", "throw"]:
				_ik.append({"who": who, "gr": ["D", "fa", "A", "back", -0.22, 0.0, 1.0], "e": dd, "w": fight * (1.0 - reach_mat), "direct": true})
			else:
				_ik.append({"who": who, "gr": ["D", "fa", "mat", "hip", -1.7, 0.0, 1.0], "e": dd, "w": reach_mat, "direct": true})
		match kind:
			"slam":
				pxs[a] = float(pxs[d]) - da * lerpf(3.2, 1.05, smoothstep(0.06, 0.24, p))
				_keyed(pa, ra, float(dirs[a]), TD_SLAM_A, p)
				_keyed(pd, rd, dd, TD_SLAM_D, p)
			"double":
				pxs[a] = float(pxs[d]) - da * lerpf(3.6, 1.25, smoothstep(0.08, 0.3, p))
				_keyed(pa, ra, float(dirs[a]), TD_DOUBLE_A, p)
				_keyed(pd, rd, dd, TD_DOUBLE_D, p)
			"reap":
				pxs[a] = float(pxs[d]) - da * lerpf(3.4, 1.35, smoothstep(0.06, 0.28, p))
				_keyed(pa, ra, float(dirs[a]), TD_REAP_A, p)
				_keyed(pd, rd, dd, TD_REAP_D, p)
			"single":
				pxs[a] = float(pxs[d]) - da * lerpf(3.6, 1.5, smoothstep(0.08, 0.3, p))
				_keyed(pa, ra, float(dirs[a]), TD_SINGLE_A, p)
				_keyed(pd, rd, dd, TD_SINGLE_D, p)
				# Um único salto de recuperação no pé de apoio. O defensor
				# precisa amortecer a chegada antes de tombar de costas.
				var hop := smoothstep(0.31,0.367,p)*(1.0-smoothstep(0.367,0.427,p))
				var brake := smoothstep(0.39,0.428,p)*(1.0-smoothstep(0.43,0.49,p))
				if td != "ankle_pick":
					_add(pd,_resolve(rd,dd,{"y":0.14, "Rl_h":-7.0, "Rl_k":11.0, "tw":-10.0}),hop)
					_add(pd,_resolve(rd,dd,{"crouch":0.093,"Rl_k":17.0,"Rl_pivot":0.39}),brake)
			_:
				pxs[a] = float(pxs[d]) - da * lerpf(3.0, 0.95, smoothstep(0.06, 0.28, p))
				var keys: Array = TD_THROW_A["uchi_mata" if td == "harai" else (td if TD_THROW_A.has(td) else "quadril")]
				_keyed(pa, ra, float(dirs[a]), keys, p)
				_keyed(pd, rd, dd, TD_THROW_D, p)
		_td_leverage(pa,pd,p,td,ra,rd,ea,dd)
		return
	if not ok and kind in ["double", "single"] and not dirs.is_empty():
		_sprawl(pa, pd, p, pxs, a, d, dirs)
		return
	if not ok and kind == "throw" and not dirs.is_empty():
		_throw_stuffed(pa, pd, p, pxs, a, d, dirs)
		return
	if not ok and kind == "reap" and not dirs.is_empty():
		# Calço que não entra: a perna passa, ele tira a perna de trás e os dois se soltam.
		var back := 1.0 - smoothstep(0.34, 0.75, p)
		var tmp := pa.duplicate()
		_keyed(tmp, rigs[a], float(dirs[a]), TD_REAP_A, minf(p, 0.3))
		for k2: String in tmp:
			pa[k2] = lerpf(float(pa.get(k2, 0.0)), float(tmp[k2]), back)
		pxs[a] = float(pxs[d]) - da * lerpf(3.4, 1.6, smoothstep(0.06, 0.28, p) * back)
		var dodge := smoothstep(0.2, 0.32, p) * back
		_mix(pd, _resolve(rigs[d], float(dirs[d]), {"Ll_h": -4.0, "Ll_k": 34.0, "torso": 8.0}), dodge)
		_add(pd, {"x": -0.35}, dodge)
		return
	if not ok and not dirs.is_empty():
		_lock_stuffed(pa, pd, p, pxs, a, d, dirs)
		return
	if p < 0.5:
		var u := smoothstep(0.0, 0.3, p)
		if throw:
			_mix(pa, {"torso": 15.0, "crouch": 0.35, "na_s": 105.0, "na_e": 60.0, "fa_s": 100.0, "fa_e": 70.0}, u)
			pxs[a] = float(pxs[d]) - da * lerpf(3.0, 1.6, u)
			if ok and p > 0.25:
				var v := (p - 0.25) / 0.25
				_add(pd, {"y": sin(v * PI * 0.5) * 1.6, "rot": (130.0 if td in ["suplex", "seoi", "uchi_mata", "harai"] else 60.0) * v}, 1.0)
		else:
			var lvl := 1.0 if td in ["duas_pernas", "single", "single_baixa", "baiana"] else 0.5
			_mix(pa, {"torso": 55.0 * lvl + 10.0, "crouch": 0.9 * lvl, "head": -15.0, "na_s": 100.0, "na_e": 20.0, "fa_s": 95.0, "fa_e": 30.0}, u)
			pxs[a] = float(pxs[d]) - da * lerpf(3.6, 1.4, u)
			if not ok and p > 0.25:
				var v2 := smoothstep(0.25, 0.45, p)
				_mix(pd, {"torso": 78.0, "crouch": 0.3, "nl_h": -55.0, "nl_k": 5.0, "fl_h": -65.0, "fl_k": 5.0, "na_s": 70.0, "na_e": 20.0, "fa_s": 75.0, "fa_e": 30.0}, v2)
				_add(pd, {"x": -0.5}, v2)
	elif not ok:
		var w := 1.0 - smoothstep(0.5, 1.0, p)
		_mix(pd, {"torso": 78.0, "crouch": 0.3, "nl_h": -55.0, "nl_k": 5.0, "fl_h": -65.0, "fl_k": 5.0}, w)
		_mix(pa, {"torso": 70.0, "crouch": 0.8}, w)
	else:
		# O corpo cai acelerando e não flutua até a lona. As costas batem, a cabeça chicoteia, o
		# quadril quica uma vez e as pernas balançam antes de fechar a guarda.
		var v3 := clampf((p - 0.5) / 0.17, 0.0, 1.0) * 0.6 + 0.4 * smoothstep(0.67, 0.8, p)
		var drop := clampf((p - 0.5) / 0.17, 0.0, 1.0)
		var weight := 1.0 if throw else 0.55
		var after := maxf(0.0, p - 0.67) * float(_act.dur)
		if st.g in ["guarda","meia","montada","lateral"] and not dirs.is_empty():
			var brace := smoothstep(0.50,0.61,p)*(1.0-smoothstep(0.70,0.84,p))
			_add(pa,{"torso":21.0,"tw":-16.0,"head":-9.0,"fl_h":-14.0},brace)
			_ik.append({"who":{"A":rigs[a],"D":rigs[d]}, "gr":["A","fa","mat","sh",0.35,0.0,-1.0],
				"e":float(dirs[a]),"w":brace,"direct":true})
		_add(pd, {"y": (1.0 - drop * drop) * (0.95 if throw else 0.32), "head": 22.0 * sin(PI * drop), "spine": 8.0 * sin(PI * drop)}, 1.0)
		if after > 0.0:
			# Compressão única e contínua na batida. O tronco absorve
			# primeiro, a bacia devolve parte do impulso e a cabeça
			# desacelera depois. Corpos mais pesados demoram a estabilizar.
			var elapsed := after / clampf(float(rigs[d].inertia),0.84,1.22)
			var fade := 1.0-smoothstep(0.89,1.0,p)
			var load := smoothstep(0.0,0.039,elapsed)*exp(-elapsed*5.4)*fade
			var bounce := sin(minf(PI,maxf(0.0,elapsed-0.016)*18.0))*exp(-elapsed*5.5)*fade
			var whip := 1.42*sin(maxf(0.0,elapsed-0.012)*24.0)*exp(-elapsed*7.5)*fade
			_add(pd, {"y": 0.26 * bounce, "head": -26.0 * whip, "spine": -9.0 * whip, "rib": -0.6 * whip,
				"nl_h": 12.0 * bounce, "fl_h": 17.0 * bounce, "nl_k": -16.0 * whip, "fl_k": -20.0 * whip}, weight)
			_add(pa, {"torso": 16.0 * load, "head": 9.0 * whip, "y": 0.12 * bounce, "tw": 8.0 * whip}, weight)
		if v3 > 0.6 and not bool(_act.get("slam", false)):
			_act["slam"] = true
			_shake = 0.7 if throw else 0.35
			_hype = minf(1.0, _hype + (0.6 if throw else 0.3))
			_punch = 1.0 if throw else 0.5
			_mat_spray(d, float(pxs[d]), 1.0)
			_sound("queda_arremesso" if throw else "queda_lona", -4.0 if throw else -7.0, "lona", 0.2, 0.04)
			if bool(st.get("cage", false)):
				_sound("grade", -9.0, "grade", 0.4, 0.05)
			_crowd_react("uuuh" if throw else "grito", -6.0 if throw else -12.0)


## Queda que não entra: o sprawl (ou, de costas na grade, o quadril para trás por cima da cabeça
## dele). As mãos fecham de verdade: quem entrou segura o quadril e as coxas do outro, quem defende
## abraça a cintura por cima e empurra a nuca. O braço de cá de cada um passa na frente do outro.
func _sprawl(pa: Dictionary, pd: Dictionary, p: float, pxs: Array, a: int, d: int, dirs: Array) -> void:
	var ra: Rig2D = rigs[a]
	var rd: Rig2D = rigs[d]
	var ea := float(dirs[a])
	var ed := float(dirs[d])
	var da := signf(float(pxs[d]) - float(pxs[a]))
	if da == 0.0:
		da = ea
	# De costas na grade: a tela está atrás de quem defende.
	var fence := bool(st.get("cage", false)) and signf(_cage_side) == da
	_keyed(pa, ra, ea, SPRAWL_FENCE_A if fence else SPRAWL_A, p)
	_keyed(pd, rd, ed, SPRAWL_FENCE_D if fence else SPRAWL_D, p)
	var near := smoothstep(0.04, 0.28, p) * (1.0 - smoothstep(0.8, 1.0, p))
	pxs[a] = lerpf(float(pxs[a]), float(pxs[d]) - da * (2.2 if fence else 2.75), near)
	var who := {"A": ra, "D": rd}
	var ga := smoothstep(0.2, 0.3, p) * (1.0 - smoothstep(0.76, 0.9, p))
	var gd := smoothstep(0.32, 0.44, p) * (1.0 - smoothstep(0.74, 0.88, p))
	if fence:
		# Double leg na grade: as mãos atrás dos joelhos; ele empurra a nuca e passa o braço por cima.
		_ik.append({"who": who, "gr": ["A", "na", "D", "nl_kn", 0.25, 0.35, -1.0], "e": ea, "w": ga, "direct": true})
		_ik.append({"who": who, "gr": ["A", "fa", "D", "fl_kn", 0.3, 0.4, -1.0], "e": ea, "w": ga, "direct": true})
		_ik.append({"who": who, "gr": ["D", "na", "A", "nape", 0.0, 0.05, 1.0], "e": ed, "w": gd, "direct": true})
		_ik.append({"who": who, "gr": ["D", "fa", "A", "back", 0.1, 0.0, 1.0], "e": ed, "w": gd, "direct": true})
	else:
		# As coxas fogem para trás: as mãos dele escorregam para o quadril. As dele fecham na cintura
		# (por cima das costas) e a outra prende a nuca.
		_ik.append({"who": who, "gr": ["A", "na", "D", "hip", 0.15, -0.25, -1.0], "e": ea, "w": ga, "direct": true})
		_ik.append({"who": who, "gr": ["A", "fa", "D", "hip", 0.4, -0.1, -1.0], "e": ea, "w": ga, "direct": true})
		_ik.append({"who": who, "gr": ["D", "na", "A", "belly", 0.0, -0.25, 1.0], "e": ed, "w": gd, "direct": true})
		_ik.append({"who": who, "gr": ["D", "fa", "A", "back", 0.25, 0.05, 1.0], "e": ed, "w": gd, "direct": true})
	if near > 0.3:
		# Camadas: os corpos, e por cima o braço de cá de quem abraça (na cintura dele) e o de quem
		# segura as pernas.
		_hold_draw = [[d, 1], [a, 1], [d, 3], [a, 3]]


## Arremesso que não entra: pega de gola e manga, giro curto para dentro, o outro senta o quadril
## para trás e empurra; o giro se desfaz.
func _throw_stuffed(pa: Dictionary, pd: Dictionary, p: float, pxs: Array, a: int, d: int, dirs: Array) -> void:
	var ra: Rig2D = rigs[a]
	var rd: Rig2D = rigs[d]
	var ea := float(dirs[a])
	var ed := float(dirs[d])
	var da := signf(float(pxs[d]) - float(pxs[a]))
	if da == 0.0:
		da = ea
	_keyed(pa, ra, ea, THROW_FAIL_A, p)
	_keyed(pd, rd, ed, THROW_FAIL_D, p)
	var near := smoothstep(0.05, 0.3, p) * (1.0 - smoothstep(0.75, 1.0, p))
	pxs[a] = lerpf(float(pxs[a]), float(pxs[d]) - da * 2.5, near)
	var who := {"A": ra, "D": rd}
	var ga := smoothstep(0.1, 0.22, p) * (1.0 - smoothstep(0.7, 0.86, p))
	var gd := smoothstep(0.34, 0.44, p) * (1.0 - smoothstep(0.68, 0.82, p))
	_ik.append({"who": who, "gr": ["A", "na", "D", "nape", 0.0, 0.0, -1.0], "e": ea, "w": ga, "direct": true})
	_ik.append({"who": who, "gr": ["A", "fa", "D", rd.lead() + "a_el", 0.0, 0.0, -1.0], "e": ea, "w": ga, "direct": true})
	_ik.append({"who": who, "gr": ["D", "na", "A", "back", 0.0, -0.2, 1.0], "e": ed, "w": gd, "direct": true})
	_ik.append({"who": who, "gr": ["D", "fa", "A", "belly", 0.2, 0.0, 1.0], "e": ed, "w": gd, "direct": true})


## Pegada de cintura que não derruba: ele tranca as mãos nas costas e tenta tirar do chão, o outro
## afunda o quadril para trás, prende a nuca e o braço, e os dois voltam para a disputa de pegada.
## Sem as mãos presas, os braços dos dois ficavam esticados no ar até o lance acabar.
func _lock_stuffed(pa: Dictionary, pd: Dictionary, p: float, pxs: Array, a: int, d: int, dirs: Array) -> void:
	var ra: Rig2D = rigs[a]
	var rd: Rig2D = rigs[d]
	var ea := float(dirs[a])
	var ed := float(dirs[d])
	var da := signf(float(pxs[d]) - float(pxs[a]))
	if da == 0.0:
		da = ea
	_keyed(pa, ra, ea, LOCK_FAIL_A, p)
	_keyed(pd, rd, ed, LOCK_FAIL_D, p)
	var near := smoothstep(0.04, 0.26, p) * (1.0 - smoothstep(0.76, 1.0, p))
	pxs[a] = lerpf(float(pxs[a]), float(pxs[d]) - da * 2.3, near)
	var who := {"A": ra, "D": rd}
	# De pegada em pegada: no clinch as mãos já estavam no outro, então o alvo novo entra logo.
	var hold := smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.88, 1.0, p))
	_ik.append({"who": who, "gr": ["A", "na", "D", "back", -0.24, -0.62, -1.0], "e": ea, "w": hold, "direct": true})
	_ik.append({"who": who, "gr": ["A", "fa", "D", "back", -0.24, -0.45, -1.0], "e": ea, "w": hold, "direct": true})
	_ik.append({"who": who, "gr": ["D", "na", "A", "nape", -0.1, 0.05, 1.0], "e": ed, "w": hold, "direct": true})
	_ik.append({"who": who, "gr": ["D", "fa", "A", "back", -0.22, 0.0, 1.0], "e": ed, "w": hold, "direct": true})
	if near > 0.3:
		_hold_draw = [[d, 1], [a, 1], [d, 3], [a, 3]]


func _submission(pa: Dictionary, pd: Dictionary, p: float, b: Dictionary, s: Dictionary) -> void:
	var sub := String(b.get("sub", ""))
	var lock := bool(b.get("lock", false))
	var sq := smoothstep(0.0, 0.3, p)
	var pulse := sin(p * 16.0) * 0.5 + 0.5
	var standing := String(s["pos"]) != "chao"
	var bottom_sub := String(s["pos"]) == "chao" and int(s["top"]) != int(_act["side"])
	match sub:
		"mata_leao", "neck_crank", "ezekiel", "norte_sul", "twister":
			_mix(pa, {"na_s": 92.0, "na_e": 80.0, "fa_s": 118.0, "fa_e": 105.0}, sq)
			_mix(pd, {"na_s": 120.0, "na_e": 115.0, "fa_s": 110.0, "fa_e": 125.0}, sq)
			_add(pa, {"torso": -10.0 * pulse}, sq)
		"guilhotina", "darce", "anaconda":
			_mix(pa, {"na_s": 125.0, "na_e": 85.0, "fa_s": 115.0, "fa_e": 95.0, "torso": 30.0 if standing else 10.0}, sq)
			_add(pa, {"torso": -12.0 * pulse}, sq)
			_mix(pd, {"head": 35.0}, sq)
		"triangulo", "omoplata":
			if bottom_sub:
				_mix(pa, {"nl_h": 115.0, "nl_k": 105.0, "fl_h": 100.0, "fl_k": 95.0}, sq)
				_mix(pd, {"torso": 55.0, "head": 30.0}, sq)
		"chave_braco", "kimura", "americana":
			_mix(pa, {"na_s": 70.0, "na_e": 40.0, "fa_s": 85.0, "fa_e": 30.0}, sq)
			if bottom_sub:
				_mix(pa, {"nl_h": 130.0, "nl_k": 40.0, "fl_h": 115.0, "fl_k": 50.0}, sq)
			_mix(pd, {"na_s": 110.0, "na_e": 0.0}, sq)
			_add(pa, {"rot": -10.0 * pulse}, sq)
		"chave_calcanhar", "chave_joelho", "botinha":
			_mix(pa, {"torso": -20.0, "na_s": 70.0, "na_e": 90.0, "fa_s": 75.0, "fa_e": 100.0}, sq)
			_mix(pd, {"nl_h": 80.0, "nl_k": 0.0}, sq)
		_:
			_mix(pa, {"na_s": 110.0, "na_e": 90.0}, sq)
	# Quem está preso briga; se encaixou, bate.
	if lock and p > 0.6:
		var tap := sin(p * 55.0)
		pd["na_s"] = 85.0 + 25.0 * tap
		pd["na_e"] = 10.0
	else:
		pd["fa_s"] = float(pd.get("fa_s", 0.0)) + 25.0 * sin(p * 10.0) * sq


## A mixagem segue a lente e a posição projetada do atleta na tela. Só a
## cópia efêmera recebe estes canais. A fita original pode trocar de câmera.
func _audio_beat() -> Dictionary:
	var source: Dictionary = _act.get("b", {})
	var beat := source.duplicate()
	beat["big_glove"] = boxing
	if rigs.size() != 2 or size.x < 2.0 or _U <= 0.0:
		return beat
	var ox := _origin_x()
	for i in 2:
		var actor: Rig2D = rigs[i]
		var lens := _project_athlete(actor, ox)
		var x := lens.x + (actor.px + float(actor.pose.get("x", 0.0)) * actor.dir) * lens.z
		var screen := size.x * 0.5 + (x - size.x * 0.5) * _vz
		beat["audio_x0" if i == 0 else "audio_x1"] = clampf(screen * 2.0 / size.x - 1.0, -1.0, 1.0)
	var framing := smoothstep(0.8, 1.56, _vz)
	beat["audio_depth"] = clampf(1.0 - framing * 0.72 - _lens_focus * 0.28, 0.0, 1.0)
	return beat


## Som do lance: só com a luta na tela (2D ou 3D; no modo texto ela toca escondida), sem
## embolar quando os lances vêm em rajada (velocidade alta, "Pular").
func _sound(sound: String, db: float, chan: String = "fx", gap: float = 0.06, pitch: float = 0.0) -> bool:
	if not _audible() or float(_snd_ch.get(chan, 0.0)) > 0.0 or _queue.size() > 5:
		return false
	_snd_ch[chan] = gap
	var beat := _audio_beat()
	Sfx.fight(sound, db, pitch, beat)
	if chan in ["hit", "lona"] and replay.is_empty():
		tape.hear(sound, db, beat)
	return true


func _audible() -> bool:
	var host := get_parent() as CanvasItem
	return not press_preview and host != null and host.is_visible_in_tree()


## Som que toca daqui a `after` segundos de tela (o sopro na extensão do golpe, o corpo na lona).
func _sound_later(after: float, sound: String, db: float, chan: String = "fx", pitch: float = 0.0) -> void:
	_snd_q.append({"t": after, "s": sound, "db": db, "ch": chan, "p": pitch})


## Até quando a arquibancada vaia na imagem (relógio de tela).
var boo_until := -1.0


## Reação da torcida, sem amontoar (um "uuuh" por vez).
func _crowd_react(kind: String, db: float) -> void:
	if kind == "vaia":
		boo_until = _rt + 3.2
	if not _audible():
		return
	if kind == "uuuh":
		if _ooh_t > 0.0:
			return
		_ooh_t = 1.8
	Sfx.react(kind, db)


## O "Uh, vai morrer!" das noites no Brasil. A casa puxa quando alguém está mesmo em apuros: cambaleando, caído com o outro
## por cima há tempo, acuado no fim do round, e também na abertura de um brasileiro contra alguém de fora. Canta por quem
## ela torce: o estrangeiro batendo num brasileiro ouve silêncio. Nada aqui toca o sorteio da carreira.
var _chant_wait := 0.0
var _chant_hold := 0.0
var _chant_top := 0.0
var _chant_open := false


## O país da noite. No boxe só a cidade é conhecida.
func house_nation() -> String:
	if _ev != null:
		return _ev.nation
	return String(bout_info.get("nation", "BRA" if String(bout_info.get("city", "")) == "São Paulo" else ""))


## Quanto a casa quer cantar por `a` em cima do outro, de 0 a 1.
func _house_side(a: int) -> float:
	var mine := _nat(a) == "BRA"
	var other := _nat(1 - a) == "BRA"
	if mine:
		return 1.0 if not other else 0.6
	return 0.0 if other else 0.35


func _home_chant(delta: float) -> void:
	_chant_wait = maxf(0.0, _chant_wait - delta)
	if house_nation() != "BRA" or _ended or _between or intro or in_replay() or time_scale > 1.5:
		_chant_hold = 0.0
		_chant_top = 0.0
		return
	var on_mat := String(st["pos"]) == "chao"
	var top := int(st["top"])
	_chant_top = _chant_top + delta if on_mat and top >= 0 else 0.0
	var left := UfcTv._secs(String(bug.get("clock", "5:00"))) if not bug.is_empty() else 300
	# Quem está por cima agora, e com que força.
	var who := -1
	var need := 0.5
	for i in 2:
		if float(rock[i]) > 0.42:
			who = 1 - i
	if who < 0 and on_mat and top >= 0 and _chant_top > 9.0 and _hype > 0.22:
		who = top
		need = 1.2
	elif who < 0 and left <= 14 and left > 7 and _hype > 0.34:
		who = int(_act.get("side", -1)) if not on_mat else top
		need = 0.8
	elif who < 0 and not _chant_open and _round_now <= 1 and left < 292 and left > 270 and _hype < 0.5:
		# A abertura: só com um brasileiro contra alguém de fora.
		who = 0 if _house_side(0) >= 1.0 else (1 if _house_side(1) >= 1.0 else -1)
		need = 1.5
	_chant_hold = _chant_hold + delta if who >= 0 and who < 2 else 0.0
	if who < 0 or who > 1 or _chant_hold < need or _chant_wait > 0.0:
		return
	# Cada ocasião tem uma chance só; se a casa não puxou, espera a próxima.
	_chant_wait = 9.0
	_chant_open = true
	if _snd_rng.randf() < _house_side(who):
		Sfx.death_chant()


## De quem é o ouvido: o atleta que a pessoa comanda. Vendo a luta dos outros, de ninguém (-1).
var _ear := -1


## Sacudido ou no chão, ele ouve a arena de longe.
func _daze_ears() -> void:
	var me := direct_side() if direct_side() >= 0 else _ear
	if me < 0 or _ended or _between or time_scale > 1.5 or in_replay() or not _audible():
		return
	var hurt := smoothstep(0.24, 0.78, float(rock[me]))
	if String(_act.get("type", "")) == "kd" and int(_act.get("side", me)) != me:
		hurt = 1.0
	if hurt > 0.02:
		Sfx.daze(hurt)


func _tick_sound(delta: float) -> void:
	for ch: String in _snd_ch.keys():
		_snd_ch[ch] = maxf(0.0, float(_snd_ch[ch]) - delta)
	_ooh_t = maxf(0.0, _ooh_t - delta)
	for i in range(_snd_q.size() - 1, -1, -1):
		var q: Dictionary = _snd_q[i]
		q["t"] = float(q["t"]) - delta
		if float(q["t"]) <= 0.0:
			_snd_q.remove_at(i)
			_sound(String(q["s"]), float(q["db"]), String(q["ch"]), 0.05, float(q["p"]))
	# Pés na lona: um arrasto baixinho de vez em quando, só em pé e com a luta parada no lugar.
	if String(st["pos"]) == "solto" and not _ended and time_scale < 2.0:
		for r: Rig2D in rigs:
			if r.steps_landed > 0:
				r.steps_landed = 0
				if _snd_rng.randf() < 0.45:
					# Nem todo passo bate: muitos só arrastam a sola.
					_sound("arrasto" if _snd_rng.randf() < 0.42 else "passo", -14.0 + _snd_rng.randf_range(-3.0, 1.0), "passo", 0.16, 0.06)
	else:
		for r: Rig2D in rigs:
			r.steps_landed = 0
	_daze_ears()
	mood.tick(delta)
	if _audible():
		# A torcida acompanha a empolgação do palco (sobe no golpe grande, desce devagar).
		Sfx.crowd(mood.level(_hype) if not _between else 0.12 + 0.3 * _hype)
		_home_chant(delta)


## A amostra descreve a superfície. A carga de quem bate comprime o tecido um
## instante depois. Uma só decisão de canal mantém as duas camadas sincronizadas.
func _hit_sound(type: String, kk: String, z: String, dmg: float, quality: float) -> void:
	var kick := kk in KICKS or kk in SPIN_KICKS
	var kind := String(_act.get("gk", kk)) if type == "gnp" else kk
	var sample := "golpe_jab"
	if quality < 0.23:
		sample = "resvala"
	elif kind.begins_with("cotovelada"):
		sample = "cotovelada"
	elif kind.begins_with("joelhada"):
		sample = "joelhada"
	elif type == "gnp":
		sample = "golpe_corpo" if z == "body" else "gnp"
	elif kick:
		sample = "chute_perna" if z in ["leg", "legs"] else ("chute_corpo" if z == "body" else "chute_cabeca")
	elif z != "head":
		sample = "golpe_corpo"
	elif dmg > 0.55 or not kk.begins_with("jab"):
		sample = "golpe_forte"
	# A longa distância ainda se ouve o tapa. Perto cresce o peso da pancada.
	var close := 0.5 * float(st["dist"]) if st.pos == "solto" else 1.0
	var power := clampf(dmg / 1.2, 0.0, 1.0)
	var db := -12.5 + 8.0 * sqrt(power) + 1.2 * close
	if sample == "resvala":
		db -= 2.5
	elif kick and not kind.begins_with("joelhada"):
		db += 0.65
	if _sound(sample, db, "hit", 0.05, 0.034) and power > 0.29 and quality > 0.46:
		var weight := -21.0 + power * 8.5 + close * 3.0
		if type == "gnp" or z == "body":
			weight += 1.5
		Sfx.fight("peso", weight, 0.052, _audio_beat())
	if dmg >= 0.95 and z == "head":
		_crowd_react("uuuh", -6.0 + minf(4.0, (dmg - 0.95) * 4.0))
	elif dmg >= 0.8 and z == "body" and _snd_rng.randf() < 0.5:
		_crowd_react("uuuh", -9.0)


## O sopro de quem bate, na hora em que o golpe estica (lutador solta o ar em cada golpe).
func _breath_sound(side: int, k: String, dur: float) -> void:
	var ra: Rig2D = rigs[clampi(side, 0, 1)]
	var heavy := k in KICKS or k in SPIN_KICKS or k in ["direto", "cruzado", "overhand", "gancho", "uppercut"]
	if _snd_rng.randf() > (0.85 if heavy else 0.6):
		return
	var at := maxf(0.0, _contact_time(k) - 0.14) * dur / maxf(0.5, time_scale)
	var tired := clampf(1.0 - float(stamina[clampi(side, 0, 1)]), 0.0, 1.0)
	_sound_later(at, "sopro_f" if ra.fem else "sopro_m", -13.0 + (2.0 if heavy else 0.0) + 2.0 * tired, "sopro", 0.05)


static func _contact_time(kind: String) -> float:
	return float(CONTACT[kind][1]) if CONTACT.has(kind) else 0.42


static func _knuckles(r: Rig2D, j: Dictionary, arm: String) -> Vector2:
	var wr: Vector2 = j[arm + "_wr"]
	var axis := (wr - Vector2(j[arm + "_el"])).normalized()
	var hand := r.hand_near if arm == "na" else r.hand_far
	return wr + axis * _glove_length(r, float(j.U), hand.z)


## Ponta do que bate no golpe `k` de quem ataca (em U, origem no chão): luva, cotovelo, joelho ou o
## meio da canela. INF quando o golpe não tem membro conhecido.
func _strike_tip(a: int, k: String) -> Vector2:
	var ra: Rig2D = rigs[a]
	var j := ra.joints(0.0, 0.0, 1.0)
	if String(st["pos"]) == "chao" or not CONTACT.has(k):
		var arm := String(_act.get("arm", "na"))
		match String(_act.get("gk", "")):
			"joelhada":
				return j["nl_kn"]
			"cotovelada":
				return j[arm + "_el"]
		return _knuckles(ra, j, arm)
	var code := String((CONTACT[k] as Array)[0])
	var side := "n" if (ra.dir > 0.0) != ra.southpaw else "f"
	if code.begins_with("R"):
		side = "f" if side == "n" else "n"
	match code.substr(1, 1):
		"a":
			return _knuckles(ra, j, side + "a")
		"e":
			return j[side + "a_el"]
		"k":
			return j[side + "l_kn"]
		"l":
			var ankle: Vector2 = j[side + "l_an"]
			var toe: Vector2 = j[side + "l_toe"]
			# O efeito segue a sola, o calcanhar ou o terço distal da canela.
			if ra.pose.has(side + "l_teep"):
				return _teep_sole(ra, side + "l", j) * Vector2(0.54, 0.0)
			if k in ["chute_chicote", "chute_frontal", "chute_frontal_tras", "chute_frontal_passo", "chute_frontal_troca", "chute_frontal_rosto", "chute_obliquo", "chute_voador"]:
				return ankle.lerp(toe, 0.62)
			if k in ["chute_lateral_passo", "chute_lateral_tras", "chute_lateral_alto", "chute_lateral", "chute_lateral_perna", "chute_machado", "chute_giratorio", "chute_rodado", "chute_gancho", "chute_meia_lua"]:
				return ankle
			return (j[side + "l_kn"] as Vector2).lerp(ankle, 0.84)
	return Vector2.INF


static func _impact_center(rd: Rig2D, j: Dictionary, zone: String) -> Vector2:
	if zone == "body":
		return (j["neck"] as Vector2).lerp(j["hip"], 0.45)
	if zone == "leg":
		return (j[rd.lead() + "l_kn"] as Vector2).lerp(j["hip"], 0.3)
	return j.head


## O deslocamento do alvo sai do curso da luva. Luva e cabeça que sobem
## juntas no passo não devem transformar um direto horizontal em uppercut.
static func _impact_direction(away: float, travel: Vector2, drift: Vector2) -> Vector2:
	var relative := travel - drift
	if not relative.is_finite() or relative.length_squared() <= 0.0004:
		return Vector2(away, 0.0)
	# Uma correção de alcance pode recolher o punho no quadro final.
	var measured := relative.normalized()
	return Vector2(away * maxf(0.28, absf(measured.x)), measured.y).normalized()


## Resposta visual ao contato. A transferência depende da velocidade relativa
## dos dois quadris, do apoio e da massa. A reação do atacante volta pelo membro
## usado. O palco nunca refaz o sorteio nem altera o resultado.
func _recoil(d: int, kind: String, zone: String, power: float, blocked: bool, motion: Vector2) -> float:
	var src := 1 - d
	var ra: Rig2D = rigs[src]
	var rd: Rig2D = rigs[d]
	var away := -rd.dir
	var closing := clampf((float(_vel[src]) - float(_vel[d])) * away, -4.0, 4.0)
	var support := clampf(absf(float(rd.feet.nl) - float(rd.feet.fl)) * 0.34, 0.0, 1.0)
	var brace := support * rd.support_factor()
	var mass_a := ra.inertia * ra.inertia
	var mass_d := rd.inertia * rd.inertia
	var effective := (2.0 * mass_a * mass_d) / (mass_a + mass_d)
	var scale := (1.0 + 0.058 * closing) * effective
	var strength := power * scale * (0.67 if blocked else 1.0)
	# O motor distingue energia absorvida e momento devolvido ao atacante.
	# A fita antiga não registra esses canais e continua usando o apoio visual.
	var event: Dictionary = _act.get("b", {})
	var rebound := 0.51 if blocked else 0.24
	var stagger := 1.0
	if event.has("impulse"):
		var transfer := clampf(float(event.impulse), 0.0, 1.0)
		strength = lerpf(strength, (0.09 + transfer * 1.63) * (0.82 if blocked else 1.0), 0.62)
		rebound = clampf(0.13 + float(event.get("recoil", 0.0)) * 1.9, 0.13, 0.91)
		stagger = 0.74 + 1.16 * clampf(float(event.get("imbalance", 0.0)), 0.0, 1.0)
	# Um raspão pode ter velocidade alta mas desliza sobre a superfície.
	# O tranco que volta pelo braço também perde a componente tangencial.
	if not blocked:
		match event.get("impact_kind", ""):
			"glance":
				strength *= 0.47
			"damped":
				strength *= 0.82
	rd.secondary_impact(strength * (1.08 - 0.12 * brace) / mass_d, zone)
	ra.secondary_impact(strength * rebound / mass_a, "body")
	if st.pos == "solto":
		# A parcela vertical ainda sacode o corpo, mas não empurra os
		# dois atletas na horizontal. Um desvio dissipa mais que um bloqueio.
		var axial := lerpf(0.48, 1.0, absf(motion.x))
		if (blocked and _defense(event, rd) == "parry") or event.get("impact_kind", "") == "glance":
			axial *= 0.72
		var push := strength * axial * (1.9 if zone == "leg" else 3.25)
		_push_v[d] += away * push * (1.12 - 0.23 * brace) * stagger / mass_d
		_push_v[src] -= away * push * rebound / mass_a
	var info: Array = CONTACT.get(kind, [])
	if not info.is_empty():
		var joint := String(info[0])
		var lead := joint.left(1)
		var back := strength * (0.34 + 1.7 * rebound) / mass_a
		if joint.ends_with("a") or joint.ends_with("e"):
			_jolt(src, _resolve(ra, ra.dir, {lead + "a_e": 135.0 * back, lead + "a_s": -74.0 * back, "torso": -38.0 * back}))
		else:
			_jolt(src, _resolve(ra, ra.dir, {lead + "l_k": 145.0 * back, lead + "l_h": -88.0 * back, "torso": 40.0 * back}))
	return clampf(strength * (1.08 - 0.12 * brace) / mass_d, 0.13, 1.85)


## A ficha de um replay antigo pode conter só dano, sem energia transferida.
static func _reaction_load(b: Dictionary) -> float:
	var q := clampf(float(b.get("quality",0.9)),0.0,1.0)
	var energy := clampf(float(b.get("dmg",0.3)),0.0,1.8)
	var absorbed := clampf(float(b.get("impulse",energy)),0.0,1.0)
	return clampf((0.19 + energy * 0.59 + sqrt(absorbed) * 0.61) * lerpf(0.52,1.10,q),0.11,1.79)


## Inclinação e giro no referencial do corpo. Variações da mesma família
## seguem a técnica, o lado de ataque e a trajetória no contato.
static func _head_axis(kind: String, slope: float, offset: float) -> Vector2:
	var joint := String(CONTACT.get(kind,["Ra"])[0])
	var lead := joint.begins_with("L")
	var arc := kind.begins_with("gancho") or kind.begins_with("cruzado") or kind.begins_with("overhand") or joint.ends_with("e") or kind in SPINS or kind in KICKS
	var lift := kind.begins_with("uppercut") or kind.contains("ascendente") or kind.contains("subida") or joint.ends_with("k")
	var drop := kind.contains("descendente") or kind == "chute_machado"
	var pitch := -0.5 if drop else (1.08 if lift else (0.46 if arc else 0.81))
	pitch -= 0.17 * slope + 0.16 * offset
	var spin := (1.0 if lead else -1.0) * (0.87 if arc and not lift else 0.21)
	return Vector2(clampf(pitch,-0.84,1.28),spin)


static func _uses_glove(kind: String) -> bool:
	return kind not in KICKS and kind not in SPINS and not kind.begins_with("cotovel") and not kind.begins_with("joelh")


## Contato na pose de extensão: som, reação do corpo, suor e resposta da torcida.
func _impact() -> void:
	var b: Dictionary = _act["b"]
	if bool(_act["hit"]) or float(_act["p"]) < _contact_time(String(b.get("k", ""))):
		return
	_act["hit"] = true
	var type := String(_act["type"])
	if type not in ["golpe", "gnp"]:
		return
	var d := 1 - clampi(int(_act["side"]), 0, 1)
	_record_strike(1 - d, b)
	var rd: Rig2D = rigs[d]
	var j := rd.joints(0.0, 0.0, 1.0)
	var z := String(b.get("z", "head"))
	var pt := _impact_center(rd, j, z)
	# O ponto do contato é a ponta do que bateu (luva, canela, joelho, cotovelo) quando ela
	# chegou no corpo do outro: o efeito nasce ali, não no meio da cabeça.
	var tip := _strike_tip(clampi(int(_act["side"]), 0, 1), String(b.get("k", "")))
	var away := -rd.dir
	if type == "golpe" and st.pos == "solto" and tip.is_finite():
		var k0: String = b.get("k", "")
		if CONTACT.has(k0) and k0 not in SPINS and String(CONTACT[k0][0]).ends_with("a"):
			if bool(b.get("hit", false)) or _defense(b, rd) in ["cover", "parry", "block"]:
				var striker: Rig2D = rigs[1 - d]
				var arm := striker.lead() if String(CONTACT[k0][0]).begins_with("L") else striker.rear()
				var joints := SubScenes.joints_of(striker)
				_act["punch_start"] = (tip - Vector2(joints[arm + "a_sh"])) * Vector2(striker.dir, 1.0) / float(joints.U)
	var travel := tip - Vector2(_act.get("last_tip", tip))
	var target_motion := pt - Vector2(_act.get("last_target", pt))
	var motion := _impact_direction(away, travel, target_motion)
	_seen_shift = Vector3.INF
	_seen_core = Vector3.INF
	if spatial_view and seen_hit.is_valid():
		var seen: Array = seen_hit.call(1 - d, String(b.get("k", b.get("gk", ""))), z)
		if seen.size() == 2:
			# O ponto na pele vale para a marca e a deformação; a gota nasce no corpo que está na tela.
			var skin: Vector3 = seen[0] - seen[1]
			var side_on := Vector2(Vector2(skin.x, skin.z).length() * signf(skin.x if absf(skin.x) > 0.02 else -away), -skin.y)
			if z == "head":
				tip = pt + side_on
			elif z == "body":
				var hip3 := Vector2(j.hip)
				var up3 := clampf((seen[1].y + hip3.y) / maxf(0.1, hip3.y - float(j.neck.y)), 0.05, 1.0)
				pt = hip3.lerp(j.neck, up3)
				tip = pt + side_on
			elif tip.is_finite():
				# Na perna a zona sai da altura em que a canela encostou.
				var low: bool = seen[1].y < -float((j[rd.lead() + "l_kn"] as Vector2).y)
				var a2: Vector2 = j[rd.lead() + "l_kn"]
				tip = a2.lerp(j[rd.lead() + "l_an"] if low else j.hip, 0.42) + Vector2(-away * 0.2, 0.0)
			_seen_shift = seen[0]
			_seen_core = seen[1]
	# A canela gira em torno do joelho. A compressão de um chute baixo
	# acompanha o segmento realmente atingido durante a retirada do pé.
	var surface := z
	if z == "leg" and tip.is_finite():
		var knee: Vector2 = j[rd.lead() + "l_kn"]
		var ankle: Vector2 = j[rd.lead() + "l_an"]
		var shin := Geometry2D.get_closest_point_to_segment(tip,knee,ankle)
		var thigh := Geometry2D.get_closest_point_to_segment(tip,j.hip,knee)
		if tip.distance_squared_to(shin) < tip.distance_squared_to(thigh):
			surface = "calf"
			pt = shin
	if tip.is_finite() and tip.distance_to(pt) < 1.6:
		pt = tip
	var fx := pt.x
	var fy := -pt.y
	if not bool(b.get("hit", false)):
		var standing := String(st["pos"]) != "chao"
		if type == "golpe" and st.pos == "solto" and not boxing:
			var tool0 := String(b.get("k", ""))
			_acting.missed(1 - d, tool0 in KICKS or tool0 in SPIN_KICKS or tool0.begins_with("overhand") or tool0.begins_with("cruzado"), direct_side() == d, _act_n)
		var blocked := _defense(b, rd) in ["check", "cover", "parry", "block"]
		if type == "golpe" and standing and blocked:
			impact_shown.emit(b, true)
			var kb0 := String(b.get("k", ""))
			var stopped := _recoil(d, kb0, z, 0.41 + 0.58 * float(FightEngine.STRIKES.get(kb0, {}).get("pow", 0.5)), true, motion)
			if _defense(b, rd) == "check":
				_jolt(d, _resolve(rd, rd.dir, {"Ll_k": 139.0 * stopped, "Ll_h": -84.0 * stopped, "torso": 51.0 * stopped}))
			else:
				var deflect := _defense(b, rd) == "parry"
				var load := stopped * (0.48 if deflect else 1.0)
				_jolt(d, _resolve(rd, rd.dir, {"La_e": 195.0 * load, "Ra_e": 54.0 * load,
					"La_s": 84.0 * load, "x": -1.18 * load, "torso": -53.0 * load, "head": -32.0 * load}))
				(_yield[d] as HitReaction).guard_hit(load, rd.lead(), z == "head")
			var block_sound := "defesa_luva"
			match _defense(b, rd):
				"check":
					block_sound = "defesa_canela"
				"parry":
					block_sound = "resvala"
				_:
					if z == "body" or kb0 in KICKS or kb0 in SPIN_KICKS:
						block_sound = "defesa_braco"
			var bone := clampf(float(b.get("chk", 0.0)), 0.0, 1.6)
			_sound(block_sound, -13.5 + minf(5.0, stopped * 6.5) + 3.4 * minf(1.0, bone), "hit", 0.05, 0.04)
			if bone > 0.0:
				# Osso com osso: a perna de quem chutou volta de uma vez, o corpo encolhe em cima dela e o rosto acusa.
				var kicker: Rig2D = rigs[1 - d]
				var leg := "L" if String(CONTACT.get(kb0, ["Rl"])[0]).begins_with("L") else "R"
				_jolt(1 - d, _resolve(kicker, kicker.dir, {leg + "l_k": 210.0 * bone, leg + "l_h": -96.0 * bone, "torso": 74.0 * bone, "head": 40.0 * bone, "x": -0.62 * bone}))
				kicker.wince = maxf(kicker.wince, clampf(0.20 + 0.62 * bone, 0.0, 0.95))
				if bone > 0.55 and time_scale < 2.0 and _queue.size() < 3 and not AppSettings.reduce_motion:
					_hitstop = maxf(_hitstop, 0.022 + 0.016 * minf(bone, 1.0))
					_shake = maxf(_shake, 0.17)
			# Suor onde o golpe parou: na luva, no antebraço ou na canela de quem defendeu.
			var bp := tip if tip.is_finite() else pt
			var kb := String(b.get("k", ""))
			var heavy := 1.0 if (kb in KICKS or kb in SPIN_KICKS) else 0.6
			var block_seed := _rng.randi() % 1000
			if tip.is_finite() and _guard_contact(rd, j, bp, z):
				var local_wet := minf(1.0, rd.sheen * 0.74 + (rigs[1 - d] as Rig2D).sheen * 0.26)
				_emit_sweat(d, bp, z, heavy * stopped, motion.y, local_wet, block_seed, true)
			if heavy > 0.9 and time_scale < 2.0 and _queue.size() < 3 and not AppSettings.reduce_motion:
				# Canela na canela (ou no braço): o chute também "trava" um instante na defesa.
				_hitstop = maxf(_hitstop, 0.016 + 0.012 * minf(stopped,1.0))
				_shake = maxf(_shake, 0.12)
		elif type == "golpe" and standing:
			# Errou no vento: só o golpe grande faz barulho de ar.
			var km := String(b.get("k", ""))
			if km in KICKS or km in SPIN_KICKS or km in ["overhand", "cruzado", "gancho", "superman"]:
				_sound("vento", -12.0, "vento", 0.15, 0.06)
		return
	impact_shown.emit(b, false)
	_damage_state(b)
	_last_hit_at = _rec_clock
	_last_hit_beat = b
	if z == "head" and type == "golpe":
		_act["release_origin"] = j.head
	var quality := clampf(float(b.get("quality", 0.9)),0.0,1.0)
	var dmg := float(b.get("dmg", 0.3))
	var impulse := lerpf(0.48, 1.06, quality)
	var response := _reaction_load(b)
	if type == "golpe" and st.pos == "solto" and not boxing:
		_acting.hit(d, z, response, float(rock[d]), rd.cut > 0.05 and rd.bleed > 0.05, direct_side() == d, _act_n)
	elif type == "gnp":
		_acting.shift(d, 0.05 * response, 0.03 * response, -0.06 * response)
	if type == "golpe" and z == "head":
		# Componente tangencial gira a cabeça. O pescoço e o tórax cedem depois.
		var off_axis := clampf((pt.y - float(j.head.y)) / (Rig2D.R_HEAD * float(j.U)), -1.0, 1.0)
		_act.head_axis = _head_axis(String(b.get("k","")),motion.y,off_axis)
		_jolt(d, {"rib": -2.4 * absf(off_axis) * dmg})
	if bool(st.get("cage", false)):
		_fence_wob = maxf(_fence_wob, 0.25 + 0.35 * minf(1.0, dmg))
	_jolt(d, {"spine": (210.0 if z == "body" else -105.0) * dmg, "rib": -8.0 * dmg})
	rd.flash = clampf(dmg * 0.082, 0.0, 0.14)
	# Careta: no rosto fecha o olho na hora; no corpo e na perna, a dor chega um pouco menor. Quem
	# sorri quando apanha (o jeito dele na ficha) fecha o olho e logo abre um sorriso de canto.
	var pain := (0.14 + response * 0.73) * (1.0 if z == "head" else 0.71)
	if type == "golpe" and st.pos == "solto":
		# A tensão que fica depois do reflexo não fecha os olhos por
		# inteiro num raspão, nem toma a mira em todo chute na coxa.
		var kind := String(b.get("impact_kind", ""))
		pain *= 0.58 if kind == "glance" else (0.81 if kind == "damped" else 1.0)
		pain *= 1.0 if z == "head" else (0.69 if z == "body" else 0.48)
		if b.has("impulse"):
			pain *= smoothstep(0.0,0.25,float(b.impulse))
	rd.wince = maxf(rd.wince, clampf(pain, 0.0, 1.0))
	if bool(rd.manner.get("smile_hit", false)) and dmg < 1.0:
		rd.wince = minf(rd.wince, 0.55)
		rd.smirk = 1.5
	if String(st["pos"]) != "chao":
		var pk := _recoil(d, String(b.get("k", "")), z, (0.29 + dmg * 0.86) * impulse, false, motion)
		_impact_momentum[d] = minf(2.0, 0.26 * float(_impact_momentum[d]) + pk)
		match z:
			"body":
				_jolt(d, {"torso": 210.0 * pk, "crouch": 1.3 * pk, "head": 110.0 * pk, "x": -1.8 * pk, "na_s": -120.0 * pk, "fa_s": -90.0 * pk})
			"leg":
				_jolt(d, _resolve(rd, rd.dir, {"Ll_k": 330.0 * pk, "Ll_h": -120.0 * pk, "crouch": 1.0 * pk, "torso": 70.0 * pk}))
			_:
				var axis: Vector2 = _act.get("head_axis",Vector2(0.8,0.0))
				var turn := 254.0 * axis.y
				var nod := axis.x
				# Só a última pancada limpa desse lado alimenta a queda.
				# Não altera o evento compartilhado pela transmissão e a TV.
				var elevation := clampf(-motion.y * 0.59 + (0.41 if nod > 0.97 else (-0.38 if nod < 0.0 else 0.0)), -1.0, 1.0)
				_last_contact[d] = {"action":_act_n, "time":_time, "lift":elevation, "drive":absf(motion.x),
					"turn":clampf(turn * pk / 272.0, -1.0, 1.0)}
				_jolt(d, {"head": -480.0 * pk * nod, "torso": -66.0 * pk, "x": -0.6 * pk, "na_s": -150.0 * pk,
					"fa_s": -110.0 * pk, "tw": turn * pk, "crouch": pk * (0.5 if absf(axis.y) > 0.5 else 0.17)})
		if String(st["pos"]) == "solto":
			_cx = clampf(_cx + away * dmg * 0.35, -bounds + 4.0, bounds - 4.0)
	elif type == "gnp":
		# No chão o apoio limita o recuo. O tronco absorve e a cabeça roda.
		var recoil := minf(1.0, dmg * impulse / rd.inertia)
		if b.has("impulse"):
			recoil = lerpf(recoil, float(b.impulse), 0.54)
		var source: Rig2D = rigs[1 - d]
		source.secondary_impact(float(b.get("recoil", 0.14)) * 0.86, "body")
		rd.secondary_impact(recoil * 0.61, z)
		_jolt(d, {"head": -105.0 * recoil if z == "head" else 18.0 * recoil,
			"tw": (82.0 if b.get("gk") == "martelo" else -60.0) * recoil, "rib": -11.0 * recoil})
	# A zona comprimida acompanha a anatomia. Já as gotas ficam no
	# espaço da arena a partir do instante em que se soltam.
	var hit_seed := _rng.randi() % 1000
	_yield_hit(d, b, z, type, response, hit_seed)
	var wet := rd.sheen * clampf(0.18 + dmg * impulse, 0.0, 1.0)
	if type in ["golpe", "gnp"]:
		wet = maxf(wet, _burst(dmg * impulse) * (0.30 + 0.62 * rd.sheen))
	var water_seed := _rng.randi() % 1000 if wet > 0.095 and z != "leg" else hit_seed
	var contact := Vector2(fx, -fy)
	var basis := _skin_frame(rd, j, surface)
	var local := basis.affine_inverse() * contact
	# Não soltar partículas de uma luva que ainda está no ar. O resultado
	# do lance e o dano foram decididos pela simulação, não pelo efeito.
	var tip_contact := tip.is_finite() and contact.distance_squared_to(tip) < 0.25 and _touches_skin(local, surface)
	# A energia absorvida pela pele já vem da simulação. O valor anterior
	# continua disponível nos replays que só guardaram dano e qualidade.
	var transferred := lerpf(dmg * impulse, clampf(float(b.get("impulse", dmg * impulse)), 0.0, 1.6), 0.39)
	var glanced := String(b.get("impact_kind", "")) == "glance"
	if tip_contact:
		var tool := String(b.get("k", b.get("gk", "")))
		var striker: Rig2D = rigs[1 - d]
		if AppSettings.injuries == 0 and striker.glove_blood > 0.03 and _uses_glove(tool):
			# O contato seguinte retira parte do filme na luva. A pele recebe
			# uma marca de transferência, sem criar outro corte ou uma nuvem.
			var residue := striker.glove_blood * minf(0.18, transferred * (0.063 if glanced else 0.13))
			striker.glove_blood -= residue
			if surface == "body":
				rd.smear = minf(1.0, rd.smear + residue)
				rd.wear.deposit(Vector3(maxf(.3,local.x),local.y,.34),residue * 4.2)
			elif surface == "head":
				rd.wear.glove_print(local / Rig2D.R_HEAD, motion.dot(basis.y.normalized()), residue)
				if rd.cut > 0.0:
					rd.wear.splash(residue * 0.4)
		rd.register_pressure(surface, local, transferred * (0.47 if glanced else 1.0))
		_mark_skin(rd, surface, local, transferred * (0.5 if glanced else 1.0))
		# O ponto e a trajetória são locais ao atleta. O contracampo troca
		# o lado da câmera, preservando a face anatômica atingida.
		var arm := String(_act.get("arm","na")).left(1)
		if type == "golpe" and CONTACT.has(tool):
			arm = striker.lead() if String(CONTACT[tool][0]).begins_with("L") else striker.rear()
		var flank := rd.dir * (1. if arm == "n" else -1.)
		if surface == "head":
			# A lesão nasce no lado em que a mão entrou e fica nele até o fim da luta.
			var place := int(b.get("contact_site", -1))
			if place < 0:
				place = 0 if local.y > 0.25 * Rig2D.R_HEAD else (3 if local.y < -0.4 * Rig2D.R_HEAD else (2 if local.x > 0.84 * Rig2D.R_HEAD else 1))
			rd.wear.hit_side(place, flank, rd.face_marks[place])
			if place != 0:
				rd.wear.hit_side(0, flank, rd.face_marks.x)
		var rise := motion.dot(basis.y.normalized())
		var axis := _head_axis(tool,motion.y,0.)
		var arc := clampf((absf(axis.y) - .21) / .66,0.,1.)
		if _straight_kick(tool) or tool.begins_with("chute_lateral"):
			arc = 0.
		_act["flank"] = flank
		_act["arrival"] = Vector3(rise,local.y,rd.support_factor())
		_fx.append({"t": 0.0, "kind": "hit", "x": fx, "y": fy, "pw": transferred, "z": surface,
			"v": away, "seed": hit_seed, "side": d, "local": local, "slope": motion.y,
			"flank":flank, "rise":rise, "arc":arc, "tool":tool, "impact_kind":b.get("impact_kind","")})
		_emit_sweat(d, contact, z, transferred, motion.y, wet, water_seed, false)
		if z == "head" and type == "golpe" and _burst(transferred) > 0.4 and not glanced:
			_spit(d, basis * (Vector2(0.62, -0.42) * Rig2D.R_HEAD), transferred, motion.y, water_seed + 311)
	var site := int(b.get("contact_site", -1))
	if site >= FightDamage.SITES.size():
		site = -1
	var active := rd.local_flow(site) if site >= 0 else rd.bleed
	var open := rd.cut > 0.0 and (site < 0 or rd.sites.is_empty() or (site < rd.sites.size() and float(rd.sites[site]) > 0.0))
	if z == "head" and open and active > 0.09 and AppSettings.injuries == 0:
		var sd := _rng.randi() % 1000
		var wound: Vector2 = FightDamage.SITES[site] if site >= 0 else rd.wound
		var wound_origin := basis * (rd.wound_anchor(wound) * Rig2D.R_HEAD)
		# Uma luva ou o contato lateral da canela podem cobrir a ferida.
		# Partículas e transferência não aparecem com a mão ainda no ar.
		if tip_contact and contact.distance_to(wound_origin) < 0.79 * float(j.U):
			var kind := String(b.get("k", b.get("gk", "")))
			var attacker: Rig2D = rigs[1 - d]
			var load := minf(1.0, active * (0.62 + 0.67 * transferred) * (0.58 if glanced else 1.0))
			if _uses_glove(kind):
				attacker.glove_blood = minf(0.85, attacker.glove_blood + load * 0.17)
			if type == "gnp" or String(st["pos"]) == "clinch":
				attacker.smear = minf(1.0, attacker.smear + load * 0.07)
			var heft := _burst(transferred)
			var flow := clampf(load * (0.28 + 0.61 * transferred) + 0.30 * heft * active, 0.033, 1.0)
			rd.wear.splash(0.035 + 0.16 * flow)
			rd.wear.rub(maxi(0, site if site >= 0 else FightDamage.SITES.find(wound)), 0.05 + 0.24 * flow)
			attacker.wear.splash(0.012 + (0.10 if String(st.pos) != "solto" else 0.05) * flow)
			# A lateral da sobrancelha e da maçã fica fora do plano central.
			# O impacto lança parte do leque para fora da linha do ombro.
			var lesion := site if site >= 0 else maxi(0,FightDamage.SITES.find(wound))
			var arc: float = [.425,.485,.068,.155][lesion]
			var outward := sin(arc)
			var angle := -0.18
			if kind.contains("uppercut") or kind.contains("ascendente"):
				angle = -0.75
			elif type == "gnp" or kind.contains("descendente"):
				angle = 0.62
			angle = lerpf(angle, asin(clampf(motion.y, -0.93, 0.93)), 0.71 if glanced else 0.39)
			var drift := clampf(float(_vel[d]) * 0.46, -1.6, 1.6)
			var twist := float(Vector2(_act.get("head_axis", Vector2.ZERO)).y) * (0.54 if glanced else 0.34)
			twist -= outward * (.76 if glanced else .53)
			var spray := {"twist": twist, "speed_k": _ejection_speed(d, transferred) * (1.0 + 0.95 * heft), "heft": heft, "angle": angle, "drift": drift, "t": 0.0,
				"kind": "blood", "x": wound_origin.x, "y": -wound_origin.y, "pw": flow, "v": away, "seed": sd, "film": true}
			_liquid_origin(rd, spray)
			spray.depth -= outward * Rig2D.R_HEAD * float(j.U)
			_fx.append(spray)
	_hype = minf(1.0, _hype + 0.1 + dmg * 0.22)
	_punch = maxf(_punch, clampf(dmg * 0.7, 0.0, 1.0))
	if not glanced and time_scale < 2.0 and not AppSettings.reduce_motion:
		# O bloqueio parcial e uma combinação já engatada dissipam a
		# parada. Mesmo o contato pleno custa no máximo 25 ms de ação.
		var duration := 0.0
		if quality > 0.54 and dmg > 0.55 and _queue.size() < 4:
			duration = clampf(0.007 + dmg * 0.030 * impulse, 0.021, 0.045)
		elif quality > 0.25 and dmg > 0.12 and _queue.size() < 3:
			duration = minf(0.019,0.007 + dmg * 0.015)
		if b.get("impact_kind", "") == "damped":
			duration *= 0.51
		if _act.get("linked", false):
			duration *= 0.72
		_hitstop = maxf(_hitstop, duration)
	if dmg > 0.35 and not AppSettings.reduce_motion:
		_kick_v += away * minf(1.6, dmg) * 2.6
		_punch = maxf(_punch, clampf(dmg * 0.9, 0.0, 1.0))
	if dmg > 0.65:
		_shake = maxf(_shake, minf(1.0, dmg * 0.5))
		if z == "head" and not press_preview:
			Sfx.vibrate(25)
	if dmg >= 0.95:
		_highlight(dmg * (4.0 if z == "head" else 2.5))
	_hit_sound(type, String(b.get("k", "")), z, dmg * impulse, quality)
	# Só há resposta da tela quando a pancada empurra o defensor contra ela.
	if not ring and st.cage and _cage_side * away > 0.0 and st.pos != "chao" and dmg * impulse > 0.76:
		_sound("grade", -14.0 + minf(3.0, dmg * 2.0), "grade", 0.65, 0.035)


# --- Desenho -------------------------------------------------------------------------------

func _origin_x() -> float:
	return size.x * 0.5 - _cam * _U


## Daqui em diante o desenho segue a câmera: zoom em volta do centro da linha do chão, o quadro
## descendo `_vy` e o tremor. `pos` e `scale` são o deslocamento e a escala de quem desenha.
func _view(pos: Vector2 = Vector2.ZERO, scale: Vector2 = Vector2.ONE) -> void:
	_ci.draw_set_transform(_vo + pos * _vzd, 0.0, scale * _vzd)


## O eixo da impressão na lona gira no plano do piso antes de ser achatado
## pela perspectiva. A escala vertical da arte é independente da rotação.
func _mat_view(center: Vector2, height: float) -> void:
	var k := _lens_height / _lens_distance
	var dx := Vector2(_yaw_c, -_yaw_s * k)
	var dy := Vector2(_yaw_s / k, _yaw_c) * height
	_ci.draw_set_transform_matrix(Transform2D(dx * _vzd, dy * _vzd, _vo + center * _vzd))


## Câmera deste quadro: escala, linha do chão, tremor, zoom e origem. Cada camada chama antes de
## pintar (dá o mesmo resultado no mesmo quadro).
func _frame_setup() -> bool:
	var w := size.x
	var h := size.y
	if rigs.is_empty() or w < 10.0:
		return false
	# A escala vem da altura; num quadro alto demais (tablet deitado) a largura segura, para os
	# dois lutadores caberem, e o que sobra em cima é o teto escuro do ginásio.
	_U = minf(h / 9.6, w / 12.5)
	var tall_score: bool = bug.get("title", "") != "" or (_broadcast.style == CompetitionTV.TICKET and not _ufc())
	_ground = h * ((0.827 if tall_score else 0.851) if _low_bug() else 0.88)
	# Reserva a faixa inferior do placar para a ponta do pé mais próximo.
	if not spatial_view and not boxing and _low_bug() and replay.is_empty():
		_ground -= h * (0.035 if tall_score else 0.017)
		_U *= 0.959 if tall_score else 0.978
	var yaw := 0.0 if AppSettings.reduce_motion or ring else _azimuth
	_yaw_c = cos(yaw)
	_yaw_s = sin(yaw)
	_sh = Vector2(sin(_rt * 39.0), cos(_rt * 31.0)) * _shake * _U * 0.075 + Vector2(_kick * _U, absf(_kick) * _U * 0.09)
	if AppSettings.reduce_motion:
		_sh = Vector2.ZERO
	_sh += _handheld() * _U
	# O tranco do golpe forte fecha um pouco o quadro (e dá folga para o tremor nas bordas).
	_vzd = _vz if AppSettings.reduce_motion else _vz * (1.0 + 0.008 * _punch + 0.022 * _punch * _punch * _punch) + 0.005 * minf(1.0, _shake)
	_vo = Vector2(w * 0.5, _ground) * (1.0 - _vzd) + Vector2(0.0, _vy * h) + _sh
	if not replay.is_empty() and replay.get("pend", "") != "start":
		_fit_replay_camera()
	elif not spatial_view and not boxing and not _walk_on() and replay.is_empty() and (
			(_live_cam() and (_plan < 2 or _rt < _wide_until or st.pos == "chao" or _mat_follow > .01))
			or (_ended and not _iv_cam and _ann <= 0.0 and not _between and _method in ["KO", "TKO", "FIN"])):
		# A lente pode continuar descendo por inércia mesmo quando o
		# próximo apoio já chegou à frente. Limitar o enquadramento final
		# do plano aberto, depois do tranco e com a profundidade do pé.
		var nearest := _ground
		for rig: Rig2D in rigs:
			var lens := _project_athlete(rig, _origin_x())
			var depth := float(rig.pose.get("orbit", 0.))
			var foot := maxf(depth, maxf(rig.feet_depth.nl, rig.feet_depth.fl))
			var shift := lens.z * _lens_height * (foot - depth) / maxf(1., _lens_distance - foot)
			nearest = maxf(nearest, lens.y + shift)
		var bottom := _vo.y + nearest * _vzd
		# Em janela pequena a altura mínima do palco pode exceder a
		# área visível. Calcular o limite na escala local da transmissão.
		var visible := h
		if is_inside_tree():
			var canvas := get_global_transform_with_canvas()
			var screen := get_viewport_rect().size.y
			if canvas.y.y > .001 and screen > canvas.origin.y:
				visible = minf(h, (screen - canvas.origin.y) / canvas.y.y)
		var limit := maxf(.55 * h, visible) * lerpf(.958, .774, _mat_follow)
		if bottom > limit:
			# Na queda, usar primeiro o espaço que se abriu no alto.
			# A panorâmica vertical mantém o close da guarda e a distância
			# entre os dois rostos. Só o excedente exige recuar a lente.
			var pivot := Vector2(w * .5, h * .064)
			var room := _vo.y + (_ground - _mat_headroom * _U) * _vzd - pivot.y
			var rise := minf(bottom - limit, maxf(0., room)) * smoothstep(.0, .63, _mat_follow)
			_vo.y -= rise
			bottom -= rise
			var fit := (limit - pivot.y) / (bottom - pivot.y)
			_vo = pivot + (_vo - pivot) * fit
			_vzd *= fit
	return true


## Enquadra a dupla entre as tarjas, sem regravar a pose nem trocar a tomada.
## Usa a posição preferida pela lente e só recua/desloca o necessário.
## Fundo, lona, atores e grade recebem o mesmo transform no quadro.
func _fit_replay_camera() -> void:
	if rigs.size() < 2 or size.y < 64.0:
		return
	var key := [Engine.get_process_frames(), size, _vo, _vzd, _cam, _lens_height, _lens_distance, replay_take()]
	if key != _replay_lens_key:
		_replay_lens_key = key
		var margin := clampf(minf(size.x, size.y) * 0.04, 6.0, 16.0)
		var edge := Vector2(margin, size.y * REPLAY_MATTE + margin)
		var safe := Rect2(edge, size - edge * 2.0)
		var bounds := _replay_subject_bounds()
		var zoom := minf(_vzd, minf(safe.size.x / maxf(bounds.size.x, 1.0), safe.size.y / maxf(bounds.size.y, 1.0)))
		var origin := _vo + bounds.get_center() * (_vzd - zoom)
		origin = origin.clamp(safe.position - bounds.position * zoom, safe.end - bounds.end * zoom)
		_replay_lens_fit = Vector3(origin.x, origin.y, zoom)
	_vo = Vector2(_replay_lens_fit.x, _replay_lens_fit.y)
	_vzd = _replay_lens_fit.z


func _replay_subject_bounds() -> Rect2:
	var extent := Rect2()
	for rig: Rig2D in rigs:
		var lens := _project_athlete(rig, _origin_x())
		var j := rig.joints(lens.x, lens.y, lens.z)
		rig.project_feet(j, lens.x, lens.z, Vector3(_cam, _lens_height, _lens_distance))
		var unit := float(j.U)
		for anchor: String in ["head", "neck", "hip", "na_wr", "fa_wr", "nl_toe", "fl_toe"]:
			var point: Vector2 = j[anchor]
			var radius := (0.74 if anchor == "head" else 0.2) * unit
			var rect := Rect2(point - Vector2.ONE * radius, Vector2.ONE * (radius * 2.0))
			extent = rect if not extent.has_area() else extent.merge(rect)
	return extent


## Camadas da imagem (ver StageFX), atrás do desenho do próprio palco (que fica só com a
## transmissão: placar, placas, legenda): o fundo, o foco do fundo, os lutadores com a luz de
## cima e a cor final. Sem a imagem de cinema ficam só o fundo e os lutadores.
class PaintLayer extends Control:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func _build_layers() -> void:
	if _lay_actors != null:
		return
	_quality_level = FightQuality.current()
	# Cada filtro de tela exige uma cópia do quadro inteiro no GLES.
	# O material dos atletas permanece em todos os níveis.
	var cine := AppSettings.cinema and _quality_level >= FightQuality.BALANCED
	_lay_back = _add_layer(PaintLayer.new())
	(_lay_back as PaintLayer).paint = _paint_back
	_lay_back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_lay_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if cine:
		_add_copy()
		_lay_dof = _add_layer(ColorRect.new()) as ColorRect
		_lay_dof.material = StageFX.dof()
		(_lay_dof.material as ShaderMaterial).set_shader_parameter("wide_aperture", _quality_level == FightQuality.ULTRA)
	_lay_actors = _add_layer(PaintLayer.new())
	(_lay_actors as PaintLayer).paint = _paint_actors
	_lay_actors.material = StageFX.actors()
	# O atlas dos corpos não tem versões menores e não muda; a foto do cinturão tem, e sai sem serrilhado.
	_lay_actors.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in rigs.size():
		var r: Rig2D = rigs[i]
		r.sculpt = true
		r.skin_slot = i
	# A textura dos corpos termina nas bordas do atlas. O arame em
	# primeiro plano precisa repetir sem alterar a amostragem do corpo.
	_lay_rail = _add_layer(PaintLayer.new())
	(_lay_rail as PaintLayer).paint = _paint_rail
	_lay_rail.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_lay_rail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if cine and _quality_level >= FightQuality.HIGH:
		_add_copy()
		_lay_grade = _add_layer(ColorRect.new()) as ColorRect
		_standard_grade = StageFX.grade()
		_mat_grade = ShaderMaterial.new()
		_mat_grade.shader = MatGrade
		_lay_grade.material = _standard_grade


func _add_layer(c: Control) -> Control:
	c.show_behind_parent = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c, false, Node.INTERNAL_MODE_FRONT)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Cópia da tela para a camada seguinte ler (o foco lê só o fundo; a cor lê tudo).
func _add_copy() -> void:
	var cp := BackBufferCopy.new()
	# No renderizador de compatibilidade a cópia parcial pode devolver um quadro preto.
	cp.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	cp.show_behind_parent = true
	add_child(cp, false, Node.INTERNAL_MODE_FRONT)


## Fundo: o ginásio escuro, a torcida, os refletores, a grade do fundo e a lona.
func _paint_back(ci: CanvasItem) -> void:
	if not _frame_setup():
		return
	if _walk_on():
		if _lay_dof != null:
			(_lay_dof.material as ShaderMaterial).set_shader_parameter("floor_view", Vector4.ZERO)
		_wk.paint_back(ci)
		return
	_ci = ci
	var w := size.x
	var h := size.y
	# Ginásio escuro, fixo no quadro: o teto some no preto (a câmera desce sem abrir buraco em cima).
	_quad(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color("#05060A"), Color("#05060A"), Color("#141722"), Color("#141722")]))
	_view()
	_draw_arena(w, h)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_ci = self
	if _lay_dof != null:
		var m := _lay_dof.material as ShaderMaterial
		m.set_shader_parameter("viewport_size", size)
		m.set_shader_parameter("floor_view", Vector4(_vo.x + 0.5 * w * _vzd, _vo.y + _ground * _vzd, _U * _vzd, _cam))
		m.set_shader_parameter("lens", Vector4(_lens_distance, _lens_height, OCT_R, 1.0 if ring else 0.0))
		m.set_shader_parameter("turn", Vector2(_yaw_c, _yaw_s))
		m.set_shader_parameter("house", 0.64 + 0.18 * production)
		m.set_shader_parameter("portrait_lens", _lens_focus)
		m.set_shader_parameter("key_tint", Vector3(_light_a.r, _light_a.g, _light_a.b))
		m.set_shader_parameter("fill_tint", Vector3(_light_b.r, _light_b.g, _light_b.b))
		m.set_shader_parameter("y_feet", (_vo.y + (_ground - _U * 0.2) * _vzd) / h)
		m.set_shader_parameter("y_base", (_vo.y + _proj(0.0, 0.0, OCT_R).y * _vzd) / h)
		m.set_shader_parameter("y_top", (_vo.y + _proj(0.0, FENCE_H + 0.3, OCT_R).y * _vzd) / h)


## O cinturão vem nas mãos do dirigente até aparecer preso à cintura do campeão. Ele é desenhado antes de quem o
## segura: as mãos ficam por cima do couro.
func _draw_presentation(ox: float) -> void:
	var u := _U * 0.94
	var x := ox + promoter.px * (_U - u)
	var floor_y := _ground - _U * 0.27
	promoter.view = Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
	promoter.rim_light = RIM_LIGHT
	var champ: Rig2D = rigs[_winner]
	var opacity := 1.0 - clampf(champ.belt, 0.0, 1.0)
	promoter.belt_photo = _belt_photo(promoter.dir)
	if opacity > 0.0 and promoter.belt_photo != null:
		var joints := promoter.joints(x, floor_y, u)
		var hands: Vector2 = (joints.na_wr + joints.fa_wr) * 0.5 + Vector2(promoter.dir * 0.34, 0.06) * u
		var j := champ.joints(ox, _ground, _U)
		var fit := smoothstep(2.36, 3.22, _ann)
		var middle := hands.lerp(j.hip + Vector2(champ.dir * 0.05, -0.48) * _U, fit)
		var tilt := (0.05 + 0.04 * sin(promoter.px * 2.4)) * (1.0 - fit) * promoter.dir
		Rig2D.draw_belt(_ci, promoter.belt_photo, promoter.belt_frame(middle, Vector2(0.50 * u, 0.0).rotated(tilt)), Color(Color.WHITE, opacity))
	promoter.draw(_ci, x, floor_y, u)


## A foto do cinturão em jogo na cintura de quem olha para `side` (1 direita, -1 esquerda da tela).
func _belt_photo(side: float) -> Texture2D:
	var shot := "cintura" if side > 0.0 else "cintura_esq"
	if _belt_shots.get(shot) == null:
		var want := belt_spec(_winner)
		want.merge({"shot": shot, "px": 640})
		_belt_shots[shot] = BeltStudio.photo(want.look, want)
	return _belt_shots[shot]


## A luz da entrada reencontra o atleta quando o locutor o apresenta e
## depois da leitura do resultado. Mantém os fachos atrás dos corpos.
func _presentation_light(ox: float) -> void:
	if production == 0 or not replay.is_empty() or _walk_on() or _loc_on() or _iv != null:
		return
	var i := _winner
	var k := smoothstep(2.53, 3.29, _ann) * (1.0 - smoothstep(6.16, 7.14, _ann))
	var ip := _intro_p()
	if ip >= 0.0 and ip < 0.44:
		i = _intro_who(ip)
		var ep := fposmod(ip, 0.22) / 0.22
		k = smoothstep(0.42, 0.67, ep) * (1.0 - smoothstep(0.94, 1.0, ep))
	if i < 0 or k <= 0.0:
		return
	var performer: Rig2D = rigs[i]
	var tint := Color("#ff4251") if i == 0 else Color("#378ffd")
	if (_ann > 0.0 and _ann_belt) or (ip >= 0.0 and performer.kit_title):
		tint = Color("#ffcf70")
	var u := _U * performer.height_k
	var origin := Vector2(ox + performer.px * _U, _ground)
	var power := k * (1.0 if production == 2 else 0.56)
	Walkout._halo(_ci, origin, Vector2(3.87, 0.76) * u, Color(tint.lightened(0.58), power * 0.38))
	for dx: float in [-1.0, 1.0]:
		var source := origin + Vector2(dx * 3.17, -5.23) * u
		var top := origin + Vector2(-dx * 2.43, -12.1) * u
		var spill := Vector2.RIGHT * 1.72 * u
		var beam := Color(tint.lightened(0.29), 0.19 * power)
		var clear := Color(beam, 0.0)
		for edge: float in [-1.0, 1.0]:
			var line := spill * edge
			_quad(PackedVector2Array([source, source + line * 0.18, top + line, top]),
				PackedColorArray([beam, clear, clear, Color(beam, 0.02 * power)]))
		Walkout._halo(_ci, source, Vector2(5.17, 4.26) * u, Color(tint, 0.32 * power))
		Walkout._halo(_ci, source, Vector2(1.12, 1.06) * u, Color(tint.lightened(0.32), 0.56 * power))
		Walkout._halo(_ci, source, Vector2(2.51, 0.044) * u, Color(tint.lightened(0.49), 0.63 * power))
		for b in 3:
			_ci.draw_circle(source + Vector2.RIGHT * (b - 1) * 0.18 * u, 0.07 * u, Color(1.0, 1.0, 1.0, power), true, -1.0, true)


## Uma textura pequena para a penumbra e o brilho difuso. O palco envia
## os segmentos de uma vez, sem ler a tela nem criar um material por pé.
static var _soft_spot: Texture2D
var _mat_shadows := preload("res://scripts/ui/fight2d/mat_shadows_2d.gd").new()
var _spot_points := PackedVector2Array()
var _spot_colors := PackedColorArray()
var _spot_uv := PackedVector2Array()
var _spot_idx := PackedInt32Array()


func _light_spot(center: Vector2, x: Vector2, y: Vector2, color: Color) -> void:
	if color.a < 0.004:
		return
	var i := _spot_points.size()
	_spot_points.append(center - x - y)
	_spot_points.append(center + x - y)
	_spot_points.append(center + x + y)
	_spot_points.append(center - x + y)
	for k in 4:
		_spot_colors.append(color)
	# Índices e coordenadas são iguais nas luzes e nas sombras.
	# Expande a reserva só ao superar o número de manchas já visto.
	if _spot_uv.size() <= i:
		_spot_uv.append_array(PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]))
		_spot_idx.append_array(PackedInt32Array([i, i+1, i+2, i, i+2, i+3]))


func _emit_spots() -> void:
	if _spot_points.is_empty():
		return
	if not _soft_spot:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for i in 64:
			for j in 64:
				var v := (Vector2(i,j) - Vector2(31.5,31.5)) / 31.0
				var a := maxf(0.0, 1.0 - v.length_squared())
				img.set_pixel(i,j,Color(1,1,1,a*a*a))
		img.generate_mipmaps()
		_soft_spot = ImageTexture.create_from_image(img)
	_mat_shadows.flush(_ci, _soft_spot)
	var n := _spot_points.size()
	var full := n == _spot_uv.size()
	var idx := _spot_idx if full else _spot_idx.slice(0, (n >> 2) * 6)
	var uv := _spot_uv if full else _spot_uv.slice(0, n)
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), idx, _spot_points,
		_spot_colors, uv, PackedInt32Array(), PackedFloat32Array(), _soft_spot.get_rid())
	_spot_points.clear()
	_spot_colors.clear()


## A mesma pose projetada alimenta a malha, as faixas dos refletores
## e os pontos de contato. No solo os braços passam em várias camadas,
## mas só lançam sombra uma vez e sempre por baixo de ambos os corpos.
func _floor_contact(rig: Rig2D, lens: Vector3, project: bool, visual: Dictionary = {}) -> Dictionary:
	var j := rig.joints(lens.x, lens.y, lens.z) if visual.is_empty() else visual
	if project and not j.has("projected"):
		rig.project_lateral(j, lens, Vector3(_cam, _lens_height, _lens_distance))
	var u := float(j.U)
	var pitch := clampf(_lens_height / _lens_distance, 0.21, 0.62)
	var ink := Color("#101D2B")
	for side: String in ["nl", "fl"]:
		var ground := float(j.get(side + "_gy", lens.y))
		var ankle: Vector2 = j[side + "_an"]
		var toe: Vector2 = j[side + "_toe"]
		var heel := 1.0 - smoothstep(0.01, 0.3, (ground - ankle.y) / u)
		var ball := 1.0 - smoothstep(0.01, 0.24, (ground - toe.y) / u)
		var touch := Vector2(lerpf(ankle.x, toe.x, 0.5 + 0.41 * (ball - heel)), ground)
		_light_spot(touch, Vector2.RIGHT * u * (0.84 + 0.31 * minf(heel,ball)),
			Vector2.DOWN * u * pitch * 0.84, Color(ink, 0.43 * maxf(heel,ball)))
		if not AppSettings.cinema:
			continue
		var sole := Vector2(ankle.x + 0.19 * (ankle.x - toe.x), ground)
		var front := Vector2(toe.x + 0.15 * (toe.x - ankle.x), ground)
		var narrow := Vector2.DOWN * maxf(1.4, u * pitch * 0.325)
		_light_spot(sole, Vector2.RIGHT * 0.37 * u, narrow, Color(ink, 0.80 * heel))
		_light_spot(front, Vector2.RIGHT * 0.44 * u, narrow, Color(ink, 0.82 * ball))
		_light_spot(touch, Vector2.RIGHT * 0.68 * u, narrow, Color(ink, 0.42 * minf(heel,ball)))
		var knee: Vector2 = j[side + "_kn"]
		var plane := lerpf(lens.y, ground, 0.54)
		_contact_patch(knee, plane, u, pitch, 0.27, 0.68)
	if not AppSettings.cinema:
		return j
	_mat_shadows.cast(j, clampf(rig.px / 13., -1., 1.), _azimuth, pitch, _quality_level >= FightQuality.BALANCED)
	# A oclusão do rebote da lona é curta e acompanha cada articulação.
	# Na raspagem a sombra do quadril abre antes da sombra da nuca.
	var hip: Vector2 = j.hip
	var neck: Vector2 = j.neck
	var seat := Vector2(hip.x, lens.y)
	var point := Vector2(neck.x, lens.y)
	var low := 1.0 - smoothstep(0.48, 1.95, (lens.y - hip.y) / u)
	var horizontal := Vector2.RIGHT * (2.9 * u + 0.54 * absf(point.x - seat.x))
	_light_spot(seat.lerp(point, 0.42), horizontal, Vector2.DOWN * u * pitch * 3.2,
		Color(ink, 0.195 + 0.13 * low))
	_contact_patch(hip, lens.y, u, pitch, 0.56, 0.67)
	_contact_patch(neck, lens.y, u, pitch, 0.53, 0.52)
	_contact_patch(j.head, lens.y, u, pitch, 0.46, 0.69)
	for side: String in ["na", "fa"]:
		_contact_patch(j[side + "_el"], lens.y, u, pitch, 0.19, 0.5)
		_contact_patch(j[side + "_wr"], lens.y, u, pitch, 0.23, 0.59)
	return j


func _contact_patch(joint: Vector2, plane: float, u: float, pitch: float, radius: float, strength: float) -> void:
	var gap := maxf(0.0, (plane - joint.y) / u - radius)
	if gap >= 0.78:
		return
	var weight := 1.0 - smoothstep(0.0, 0.78, gap)
	var width := u * (2.36 * radius + 0.66 * gap)
	_light_spot(Vector2(joint.x, plane), Vector2.RIGHT * width,
		Vector2.DOWN * maxf(1.2, width * pitch * (0.61 + 0.77 * gap)), Color("#0B1220", strength * weight))


## Quem está no octógono (e o que fica na frente dele): sangue na lona, árbitro, cantos, médico,
## locutor, os dois lutadores, o atendimento, o rastro dos golpes, os efeitos e a grade da frente.
func _pose_doctor() -> void:
	var patient: Rig2D = rigs[_medical_side]
	doctor.dir = patient.dir * -1.0
	doctor.px = patient.px + patient.dir * 3.45
	doctor.blink = _blink_at(doctor)
	doctor.gesture = 0.84
	doctor.pose.merge({"torso": 23.0 + 2.0 * sin(_rt * 2.2), "crouch": 0.54,
		"na_s": 88.0, "na_e": 26.0, "head": 12.0 + 5.0 * sin(_rt * 3.1)}, true)
	var who := {"T": doctor, "B": patient}
	SubScenes.apply_grab(who, ["T", "na", "B", "head", 0.31, 0.17, -1.0], patient.dir, 1.0)
	SubScenes.apply_grab(who, ["T", "fa", "B", "chin", 0.28, -0.06, -1.0], patient.dir, 1.0)


## Polígonos de sangue juntados numa única chamada de desenho.
var _stain_pts := PackedVector2Array()
var _stain_cols := PackedColorArray()
var _stain_idx := PackedInt32Array()
const STAIN_LIMIT := 96
const RING := [Vector2(1, 0), Vector2(0.766, 0.643), Vector2(0.174, 0.985), Vector2(-0.5, 0.866), Vector2(-0.940, 0.342),
	Vector2(-0.940, -0.342), Vector2(-0.5, -0.866), Vector2(0.174, -0.985), Vector2(0.766, -0.643)]


## `step` 1 usa os nove lados do contorno e 3 só um triângulo, que basta para
## o respingo menor que dois pixels.
func _blot(center: Vector2, ax: Vector2, ay: Vector2, col: Color, step: int = 1) -> void:
	var first := _stain_pts.size()
	var count := 0
	for i in range(0, 9, step):
		var u: Vector2 = RING[i]
		_stain_pts.append(center + ax * u.x + ay * u.y)
		_stain_cols.append(col)
		count += 1
	for i in range(1, count - 1):
		_stain_idx.append(first)
		_stain_idx.append(first + i)
		_stain_idx.append(first + i + 1)


## A borda absorvida se espalha pelos fios. Contorno e reflexos ficam
## presos à poça. Todos os triângulos fazem parte do mesmo lote do piso.
func _ink_on_canvas(p: Vector2, axis: Vector2, across: Vector2, sd: int, wet: float, stain: Color, pool: bool) -> void:
	var first := _stain_pts.size()
	var count := 32 if pool else 14
	_stain_pts.append(p)
	_stain_cols.append(Color(stain.darkened(.38 if pool else .2),.77 + .2 * wet))
	for i in count:
		var theta := float(i) * TAU / float(count)
		var u := cos(theta)
		var edge := axis * u + across * sin(theta)
		if not pool:
			edge += axis * (.34 * pow(maxf(0.,u), 6.))
		var irregular := _hash01(sd,i)
		edge *= .9 + .19 * irregular + .052 * sin(theta * 3. + sd)
		_stain_pts.append(p + edge)
		_stain_pts.append(p + edge * (1.06 + .16 * _hash01(sd + 1,i)))
		var rim := stain.darkened(.15 * irregular + .18 * (1. - wet))
		_stain_cols.append(rim)
		_stain_cols.append(Color(rim,0.))
		var a := first + 1 + 2 * i
		var b := first + 1 + 2 * ((i + 1) % count)
		_stain_idx.append_array(PackedInt32Array([first,a,b,a,a+1,b,b,a+1,b+1]))
	if pool:
		for i in 18:
			var theta := i * 2.4
			var point := p + (axis * cos(theta) + across * sin(theta)) * (1. + .18 * _hash01(sd,i))
			_blot(point,axis*.05,across*.063,Color(stain,.39),3)
		if wet > .06:
			_blot(p - axis * .25 - across * .29,axis * .17,across * .043,Color(1.,.75,.7,.19 * wet))


## Filetes paralelos com espessura e término diferentes, no mesmo
## lote de triângulos das poças e dos pingos.
func _wipe_canvas(from: Vector2, path: Vector2, cross_axis: Vector2, sd: int, tint: Color) -> void:
	if path.length_squared() < 1.:
		return
	_blot(from + path * .39, path * .52, cross_axis, Color(tint, tint.a * .28))
	for i in 5:
		var span := .65 + .45 * _hash01(sd, i + 19)
		var track := cross_axis * ((i - 2.) * .33 + .18 * _hash01(sd, i))
		var axis := path * (.49 * span)
		var width := cross_axis * (.11 + .19 * _hash01(sd, i + 9))
		var dye := Color(tint, tint.a * (.44 + .39 * _hash01(sd, i + 4)))
		_blot(from + axis + track, axis, width, dye)
		_blot(from + track + 2.14 * axis, axis * .092, width * .71, Color(dye,dye.a * .61),3)


## O antepé transfere mais tinta que os dedos. A mesma geometria local
## é usada em stain_3d. As pequenas falhas seguem a trama do tecido.
func _sole_on_canvas(at: Vector2, along: Vector2, side: Vector2, stain: Color, sd: int, pigment: float) -> void:
	var strength := sqrt(pigment)
	var ink := Color(stain,stain.a * .76 * strength)
	var seed_u := roundf(_hash01(sd,69) * 255.) / 255.
	var width := (.37 + .51 * strength)
	var center := at + side * (.4 * seed_u - .2)
	for k in 9:
		var u := (k - 4.) * .21
		var edge := sqrt(1. - u*u)
		var offset := .09*u - .14*u*u + .14 * (_hash01(sd,24+k) - .5)
		var pos := center + side * (u * width) + along * offset
		var dye := Color(ink,ink.a * (.38 + .38 * _hash01(sd,13+k)))
		_blot(pos,along * (.24 + .16 * strength) * edge,side * (.224 * width),dye)
	for k in 5:
		var toe := center + along * (.8 - .055 * k) + side * ((.61 - .3 * k) * width)
		var size_u := strength * (.19 - .024 * k)
		_blot(toe,along * size_u,side * size_u * .88,Color(ink,ink.a * (.75 - .12 * k)))


## Sangue na lona. A gota que caiu inclinada fica comprida e aponta para onde
## ia. A mancha seca escurece e perde o brilho.
func _draw_stains() -> void:
	if stains.is_empty() or AppSettings.injuries != 0:
		return
	_stain_pts.clear()
	_stain_cols.clear()
	_stain_idx.clear()
	for stn: Dictionary in stains:
		var yaw := float(stn.get("yaw", 0.0))
		var floor_pt := Vector2(float(stn.x), float(stn.get("depth", 0.0))).rotated(-yaw)
		var sp := _proj(floor_pt.x, 0.0, floor_pt.y)
		var plane_depth := floor_pt.y * _yaw_c + floor_pt.x * _yaw_s
		var sw := maxf(0.55, float(stn.w) * _U * _lens_distance / (_lens_distance + plane_depth))
		if sp.x < -_U * 2.0 or sp.x > size.x + _U * 2.0:
			continue
		var state := _stain_state(stn)
		sw *= state.x
		var wet := state.y
		var stain := Color(0.226, 0.063, 0.054, 0.66).lerp(Color(0.48, 0.018, 0.029, 0.94), wet)
		if stn.has("sole"):
			var step_axis := Vector2(stn.sole).rotated(-yaw)
			var along := floor_pt + step_axis
			var side := floor_pt + step_axis.orthogonal() * (-1. if Vector2(stn.sole).x < 0. else 1.)
			var forward := _proj(along.x,0.,along.y) - sp
			var lateral := _proj(side.x,0.,side.y) - sp
			_sole_on_canvas(sp,forward,lateral,stain,int(stn.seed),float(stn.load))
			continue
		if stn.has("pull"):
			var drag := Vector2(stn.pull).rotated(-yaw)
			var end := _proj(floor_pt.x + drag.x, 0., floor_pt.y + drag.y)
			var across_u := drag.orthogonal().normalized() * minf(.178, float(stn.w) * 1.31)
			var cross_axis := _proj(floor_pt.x + across_u.x, 0., floor_pt.y + across_u.y) - sp
			_wipe_canvas(sp, end - sp, cross_axis, int(stn.seed), stain)
		if bool(stn.get("pool", false)):
			var ratio := clampf(_lens_height / (_lens_distance + plane_depth), 0.15, 0.53)
			_ink_on_canvas(sp,Vector2(sw * 1.12,0.),Vector2(0.,sw * ratio),int(stn.seed),wet,stain,true)
			continue
		var speed := Vector2(float(stn.get("speed", 0.0)), float(stn.get("cross", 0.0)))
		var fall_dir := (speed.normalized() if speed.length_squared() > 0.001 else Vector2.RIGHT).rotated(-yaw)
		# Projeta as duas direções do tecido, inclusive se a cauda aponta
		# para a câmera. A gota se alonga com o ângulo de incidência.
		var edge := floor_pt + fall_dir * float(stn.w)
		var rim := floor_pt + fall_dir.orthogonal() * float(stn.w)
		var axis := (_proj(edge.x, 0.0, edge.y) - sp) * state.x * state.z
		var across := (_proj(rim.x, 0.0, rim.y) - sp) * state.x / sqrt(state.z)
		if axis.length() < 0.55:
			axis = axis.normalized() * 0.55
		if across.length() < 0.43:
			across = across.normalized() * 0.43
		var sd := int(stn.get("seed", 0))
		if stn.get("drop", false) and sw > 1.1:
			var advance := state.w
			for idx in 5:
				var angle := (float(idx) + _hash01(sd, idx) * 0.71) * TAU / 5.0
				var radial := axis * cos(angle) + across * sin(angle)
				var where := sp + radial * (1.0 + advance * (0.35 + 1.36 * _hash01(idx, sd)))
				where.y -= sw * 0.85 * sin(PI * advance)
				var speck := maxf(0.39, sw * (0.06 + 0.14 * _hash01(idx + 1, sd)))
				_blot(where, Vector2(speck, 0), Vector2(0, speck), Color(stain, stain.a * 0.79), 3)
			_blot(sp, axis * 1.31, across * 1.28, Color(0.34, 0.032, 0.04, 0.17))
		var detailed := sw * _vzd > 4. and _quality_level >= FightQuality.BALANCED
		if detailed:
			_ink_on_canvas(sp,axis,across,sd,wet,stain,false)
		else:
			_blot(sp,axis,across,stain)
		if sw > 1.5:
			if not detailed:
				_blot(sp + axis * .72,axis * .58,across * .57,Color(stain,stain.a * .57))
			for k in 3:
				var offset := axis * (0.58 + 1.83 * _hash01(sd, k)) + across * (4.0 * _hash01(sd, k + 4) - 2.0)
				offset *= state.w
				var speck := maxf(0.5, sw * (0.08 + 0.12 * _hash01(sd, k + 7)))
				_blot(sp + offset, axis.normalized() * speck * 1.5, across.normalized() * speck * 0.8, stain, 3)
			if wet > 0.1:
				_blot(sp - across * 0.42 - axis * 0.2, axis * 0.24, across * 0.10, Color(0.92, 0.68, 0.62, 0.40 * wet), 3)
	if not _stain_idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), _stain_idx, _stain_pts, _stain_cols)


func _paint_actors(ci: CanvasItem) -> void:
	if not _frame_setup():
		return
	if _walk_on():
		_wk.paint_actors(ci)
		_walk_fx()
		return
	_ci = ci
	_view()
	var ox := _origin_x()
	_draw_stains()
	_presentation_light(ox)
	var layered_floor := replay.is_empty() and (not _sub_draw.is_empty() or not _hold_draw.is_empty())
	var action := motion_cue()
	var drawings := [{}, {}]
	var lenses := [_project_athlete(rigs[0], ox), _project_athlete(rigs[1], ox)]
	var lateral: bool = not boxing and not layered_floor and action.get("pos") == "solto" and not AppSettings.reduce_motion
	for index in 2:
		var athlete: Rig2D = rigs[index]
		var lens: Vector3 = lenses[index]
		if layered_floor:
			lenses[index] = Vector3(ox, _ground + float(athlete.pose.get("zz", 0.0)) * _U * 0.35, _U)
		elif lateral:
			var clock := _pose_clock_2d if in_replay() else _time
			var visual := MatMotion.pose(athlete, rigs[1-index], lens, index, action, clock)
			athlete.project_lateral(visual, lens, Vector3(_cam, _lens_height, _lens_distance))
			drawings[index] = visual
		elif action.get("type", "") in ["golpe", "queda"] and action.pos == "solto":
			drawings[index] = CombatMotion.new().planar(athlete, lens, index, action)
		if action.get("type") == "repoe" and action.pos == "chao":
			drawings[index] = MatMotion.recovery(athlete, lenses[index])
	if lateral:
		MatMotion.contact(rigs, drawings, action)
	for index in 2:
		drawings[index] = _floor_contact(rigs[index], lenses[index], not layered_floor, drawings[index])
	if promoter != null and _ann >= 0.0 and _ann <= 7.2 and replay.is_empty():
		_emit_spots()
		_draw_presentation(ox)
	# Árbitro: um pouco mais atrás (menor e mais alto na tela).
	if ref != null and not _loc_cam and not _corner_on():
		# O árbitro também se move no plano da lona. Compensa parte do
		# deslocamento horizontal para conservar a leitura da arbitragem.
		var ref_depth := _ref_depth()
		var ur := _U * _lens_distance / (_lens_distance + ref_depth)
		ref.view = Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
		ref.rim_light = Color(0.72, 0.81, 0.94, 0.20)
		var lens := Vector3(ox + _cam * (_U - ur), _ground + _lens_height * (ur - _U), ur)
		var ref_pose := _floor_contact(ref, lens, false) if AppSettings.cinema else {}
		_emit_spots()
		ref.draw(_ci, lens.x, lens.y, ur, 0, Vector3.ZERO, ref_pose, not AppSettings.cinema)
	else:
		_emit_spots()
	# As gotas que saíram para o fundo passam atrás das silhuetas.
	_draw_sweat_pass(true)
	# Intervalo: o banquinho de cada canto e os técnicos (um pouco atrás, como o árbitro).
	for i in 2:
		var sd := float(_seated[i])
		if sd > 0.02 and replay.is_empty():
			var sx := ox + (-1.0 if i == 0 else 1.0) * (bounds - 2.4) * _U
			var top := _ground - _U * 1.66
			var steel := Color(0.56, 0.58, 0.63, sd)
			_ci.draw_line(Vector2(sx - _U * 0.4, top), Vector2(sx - _U * 0.56, _ground), steel, maxf(1.5, _U * 0.07))
			_ci.draw_line(Vector2(sx + _U * 0.4, top), Vector2(sx + _U * 0.56, _ground), steel, maxf(1.5, _U * 0.07))
			_ci.draw_rect(Rect2(sx - _U * 0.62, top - _U * 0.16, _U * 1.24, _U * 0.2), Color((UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE).darkened(0.35), sd))
	var seen := size.x / maxf(1.0, _U) * 0.5 + 2.0
	for c: Rig2D in coaches:
		if _medical_side >= 0 and c == coaches[_medical_side]:
			continue
		if absf(c.px - _cam) < seen and replay.is_empty():
			var uc := _U * 0.9
			c.view = Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
			c.rim_light = RIM_LIGHT
			c.draw(_ci, ox + c.px * (_U - uc), _ground - _U * 0.36, uc)
	if aid.on and replay.is_empty():
		doctor.view = Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
		doctor.rim_light = RIM_LIGHT
		doctor.draw(_ci, ox + doctor.px * _U * 0.02, _ground - _U * 0.08, _U * 0.98)
	if _medical_side >= 0 and (_between or _method == "medical") and _ann <= 0.2 and replay.is_empty():
		_pose_doctor()
		var ud := _U * 0.94
		doctor.view = Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
		doctor.rim_light = RIM_LIGHT
		doctor.draw(_ci, ox + doctor.px * (_U - ud), _ground - _U * 0.2, ud)
	if _loc_on() or (_intro_p() >= 0.135 and _intro_p() < 0.55) or reading_verdict():
		# Na abertura ele está no meio, na frente; na apresentação, atrás (menor e mais alto).
		var ua := _U if _loc_on() else _U * 0.84
		var ag := _ground if _loc_on() else _ground - _U * 0.65
		announcer.view = Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
		announcer.rim_light = RIM_LIGHT if _loc_on() else Color(0, 0, 0, 0)
		announcer.draw(_ci, ox + announcer.px * (_U - ua), ag, ua)
		var aj := announcer.joints(ox + announcer.px * (_U - ua), ag, ua)
		var mic: Vector2 = aj["fa_wr"]
		var mouth: Vector2 = aj["head"] + Vector2(announcer.dir * 0.32, 0.22) * ua
		CageInterview.microphone(_ci, mic, (mouth - mic).normalized(), ua, _org)
		# Cartão de leitura preso entre o polegar e os dedos, no eixo do antebraço.
		var palm: Vector2 = aj.na_wr
		var up := Vector2(announcer.dir * 0.25, -0.46) * ua
		var right := up.orthogonal() * 0.33
		var card := palm + up * 0.10
		_ci.draw_colored_polygon(PackedVector2Array([card - right, card + right, card + right + up, card - right + up]), Color("#DCD8CE"))
		for offset in [0.84, 0.65, 0.52, 0.39]:
			var row := card + up * float(offset)
			_ci.draw_line(row - right * 0.81, row + right * 0.81, _org if offset == 0.84 else Color("#444B5D"), maxf(0.8, ua * (0.052 if offset == 0.84 else 0.014)))
	if _iv != null and replay.is_empty():
		_iv.paint(_ci, ox, _U, _ground, Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo))
	var order := [0, 1]
	var layered := -1
	if String(st["pos"]) == "chao" and not _ended:
		var tp := clampi(int(st["top"]), 0, 1)
		order = [1 - tp, tp]
		var gg := String(st["g"])
		if gg == "costas":
			order = [tp, 1 - tp]
			layered = tp
		elif not gg in ["meia", "lateral", "montada"]:
			# Guarda: a perna de baixo passa por cima da cintura de quem está em cima.
			layered = 1 - tp
	elif _ended and _method in ["KO", "TKO"] and _winner >= 0:
		order = [1 - _winner, _winner]
	elif not _act.is_empty() and int(_act["side"]) >= 0:
		order = [1 - int(_act["side"]), int(_act["side"])]
	elif float(rigs[0].pose.get("orbit", 0.0)) > float(rigs[1].pose.get("orbit", 0.0)):
		order = [1, 0]
	# Quem sai do plano (zz) desce um pouco na tela: fica "na frente" do outro no chão.
	var plan: Array = _sub_draw if not _sub_draw.is_empty() else _hold_draw
	# Recorte de luz dos refletores na silhueta dos dois (em pé; no chão, embolados, o filete
	# cruzaria um corpo por cima do outro).
	var xf := Transform2D(0.0, Vector2(_vzd, _vzd), 0.0, _vo)
	for rr: Rig2D in rigs:
		rr.view = xf
		# A luz acompanha a orientação da lente e os refletores da arena.
		rr.light_yaw = _azimuth
		rr.rim_light = RIM_LIGHT if plan.is_empty() and String(st["pos"]) != "chao" else Color(0, 0, 0, 0)
	if not plan.is_empty() and replay.is_empty():
		# Chão: a cena diz quem passa por cima de quem, membro a membro.
		for stp: Array in plan:
			var rs: Rig2D = rigs[int(stp[0])]
			rs.draw(_ci, ox, _ground + float(rs.pose.get("zz", 0.0)) * _U * 0.35, _U, int(stp[1]), Vector3.ZERO, drawings[int(stp[0])], not AppSettings.cinema)
	else:
		for i: int in order:
			var rg: Rig2D = rigs[i]
			var lens := _project_athlete(rg, ox)
			rg.draw(_ci, lens.x, lens.y, lens.z, 1 if i == layered else 0, Vector3(_cam, _lens_height, _lens_distance), drawings[i], not AppSettings.cinema)
		if layered >= 0:
			(rigs[layered] as Rig2D).draw(_ci, ox, _ground, _U, 2)
	_draw_girl(ox, xf)
	_draw_treatment(ox)
	_draw_trail(ox)
	_draw_fx(ox)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_ci = self
	_fx_params(ox, drawings)


func _paint_rail(ci: CanvasItem) -> void:
	if _walk_on() or not _frame_setup():
		return
	_ci = ci
	_view()
	_draw_front_fence(size.x, size.y)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_cage_cam(size.x, size.y)
	_ci = self


## Luz e cor da caminhada: a unidade e o chão do corredor, pouco suor (ainda não lutaram) e a
## vinheta em cima de quem anda.
func _walk_fx() -> void:
	if _lay_actors != null:
		var m := _lay_actors.material as ShaderMaterial
		m.set_shader_parameter("pressure", Vector4.ZERO)
		m.set_shader_parameter("ground_y", _wk._gy)
		m.set_shader_parameter("unit", _wk._Uw)
		m.set_shader_parameter("ring_light", 0.0)
		m.set_shader_parameter("sweat", 0.1 if AppSettings.cinema else 0.0)
		m.set_shader_parameter("falloff", 1.0)
	if _lay_grade != null:
		var g := _lay_grade.material as ShaderMaterial
		g.set_shader_parameter("focus", Vector2(Walkout.SCREEN_X, 0.5))
		g.set_shader_parameter("time_s", _rt)
		g.set_shader_parameter("bloom", 0.55)


## As oito cargas vêm da pose já interpolada, inclusive na reprise.
## Não executar a dinâmica muscular novamente durante o desenho.
static func _light_load(pose: Dictionary, near: bool) -> Vector4:
	return Vector4(pose.get("flex_na" if near else "flex_fa", 0.),
		pose.get("push_na" if near else "push_fa", 0.),
		pose.get("quad_nl" if near else "quad_fl", 0.),
		pose.get("ham_nl" if near else "ham_fl", 0.))


## Luz e cor deste quadro: suor dos dois, luz de cima (menos com eles no chão) e o centro da
## vinheta em cima da dupla.
func _fx_params(ox: float, drawings: Array) -> void:
	var w := size.x
	var h := size.y
	if _lay_actors != null:
		var m := _lay_actors.material as ShaderMaterial
		var left: Rig2D = rigs[0]
		var right: Rig2D = rigs[1]
		m.set_shader_parameter("hips_x", Vector2(left.px, right.px))
		m.set_shader_parameter("forearm_a", left.guard_axis)
		m.set_shader_parameter("forearm_b", right.guard_axis)
		m.set_shader_parameter("crown_a", left.crown_axis)
		m.set_shader_parameter("crown_b", right.crown_axis)
		if AppSettings.cinema:
			for index in 2:
				var j: Dictionary = drawings[index]
				m.set_shader_parameter("base_a" if index == 0 else "base_b", Vector4(j.hip.x, j.hip.y, j.nl_kn.x, j.nl_kn.y))
			m.set_shader_parameter("mat_level", Vector2(drawings[0].gy, drawings[1].gy))
			m.set_shader_parameter("cast_detail", _quality_level >= FightQuality.BALANCED)
			if _quality_level >= FightQuality.BALANCED:
				m.set_shader_parameter("near_a", _light_load(left.pose, true))
				m.set_shader_parameter("near_b", _light_load(right.pose, true))
				m.set_shader_parameter("far_a", _light_load(left.pose, false))
				m.set_shader_parameter("far_b", _light_load(right.pose, false))
		m.set_shader_parameter("profile_a", left.skin_profile)
		m.set_shader_parameter("profile_b", right.skin_profile)
		_contact_material(m, ox)
		m.set_shader_parameter("yaw", _azimuth)
		m.set_shader_parameter("sheen", Vector2(0.2 + 0.58 * left.sheen, 0.2 + 0.58 * right.sheen))
		m.set_shader_parameter("contrast", (0.78 if boxed() else 0.836) + 0.13 * production)
		m.set_shader_parameter("relief_k", StageFX.RELIEF_K)
		m.set_shader_parameter("lift", 1.025 if boxed() else 1.046)
		m.set_shader_parameter("direct_fill", not boxed() and _lay_grade == null and AppSettings.cinema)
		m.set_shader_parameter("ground_y", _ground)
		m.set_shader_parameter("unit", _U)
		m.set_shader_parameter("stage_mid", ox)
		m.set_shader_parameter("ring_light", 1.0 if AppSettings.cinema else 0.0)
		m.set_shader_parameter("sweat", 0.22 if AppSettings.cinema else 0.0)
		m.set_shader_parameter("falloff", 0.35 if String(st["pos"]) == "chao" else 1.0)
	if _lay_grade != null:
		var g := _standard_grade if boxed() else _mat_grade
		if _lay_grade.material != g:
			_lay_grade.material = g
		if not boxed():
			for i in 2:
				var axis: Vector4 = rigs[i].screen_axis
				var head := (_vo + Vector2(axis.x, axis.y) * _vzd) / size
				var hip := (_vo + Vector2(axis.z, axis.w) * _vzd) / size
				g.set_shader_parameter("red_axis" if i == 0 else "blue_axis", Vector4(head.x,head.y,hip.x,hip.y))
			g.set_shader_parameter("body_radius", 1.66 * _U * _vzd / h)
			g.set_shader_parameter("stage_aspect", w / h)
		var mid := 0.0
		for r: Rig2D in rigs:
			mid += r.px * 0.5
		if _girl_cam:
			mid = girl.px
		var fp := _vo + Vector2(ox + mid * _U, _ground - _U * 3.2) * _vzd
		g.set_shader_parameter("focus", Vector2(clampf(fp.x / w, 0.3, 0.7), clampf(fp.y / h, 0.35, 0.7)))
		g.set_shader_parameter("time_s", _rt)
		g.set_shader_parameter("bloom", (0.42 if boxed() else 0.235) + 0.12 * _flash)


## A visibilidade do palco governa som, replay, entrada e intervalos. Em 3D
## desliga só a pintura e as cópias da tela, nunca a animação ou o relógio.
var spatial_view := false
var cage_sides := 8

func set_spatial_view(on: bool) -> void:
	if on != spatial_view and _fgt.size() == 2:
		# O desenho lateral põe o pé da frente do ortodoxo do lado da câmera. Em volume esse é o lado
		# direito do corpo: sem a troca, todo ortodoxo lutava de canhoto no 3D e vice-versa.
		for i in 2:
			var r: Rig2D = rigs[i]
			var old_lead := r.lead()
			r.southpaw = _southpaw(i) != on
			if old_lead != r.lead() and st.pos == "solto" and _live_cam():
				r.swap_view_support()
			if st.pos == "solto" and _live_cam() and (direct_side() >= 0 or not _act.is_empty()):
				# A transmissão do espectador também pode mudar de plano
				# no instante da batida. Espelhar a ação em curso conserva
				# o alcance e a reação já determinados pelo lance.
				r.pose = Rig2D.swap_sides(r.pose)
				if not (_raw[i] as Dictionary).is_empty():
					_raw[i] = Rig2D.swap_sides(_raw[i])
				_pv[i] = {}
			elif direct_side() < 0 and st.pos == "solto" and _act.is_empty():
				r.pose = r.stance()
	spatial_view = on
	bounds = ArenaBowl.half_width(building, ring) - 0.5 if on else ARENA
	for layer: Node in get_children(true):
		if layer is CanvasItem and layer.show_behind_parent:
			layer.visible = not on
	queue_redraw()


func _draw() -> void:
	if spatial_view or not _frame_setup():
		return
	var w := size.x
	var h := size.y
	if _lay_actors == null:
		# Palco ainda sem camadas (montadas no setup): desenha tudo aqui.
		_paint_back(self)
		_paint_actors(self)
		_paint_rail(self)
	else:
		_lay_back.queue_redraw()
		_lay_actors.queue_redraw()
		_lay_rail.queue_redraw()
	_ci = self
	var ox := _origin_x()
	if _lay_grade == null:
		_draw_vignette(w, h)
	if _flash > 0.0:
		# Variação de exposição discreta na queda. Os golpes em si
		# alteram apenas a luz incidente no local do contato.
		_ci.draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.98, 0.94, 0.027 * _flash))
	if not press_preview:
		draw_broadcast(self, size)


## O visor 3D tem um CanvasItem próprio sobre o SubViewport. Reutiliza o mesmo relógio,
## a mesma identidade e o mesmo estado de transmissão. Nada volta para as poses.
func draw_broadcast(target: CanvasItem, frame: Vector2, interval := -1.0) -> void:
	if frame.x < 40 or frame.y < 40:
		return
	var previous := _ci
	var unit := _U
	_air = target
	_ci = target
	_U = minf(frame.y / 9.6, frame.x / 12.5)
	EssentialTV.tune(self)
	_draw_graphics(frame.x, frame.y, interval)
	if TvSkin.complete():
		BoothGfx.draw(self, _ci, frame.x, frame.y)
	_U = unit
	_ci = previous


func _draw_graphics(w: float, h: float, _interval: float) -> void:
	if _wipe > 0.0:
		_draw_wipe(w, h)
		return
	if replay.has("deck"):
		return
	if not TvSkin.complete():
		EssentialTV.draw(self, _ci, w, h)
		return
	if on_tape():
		if not theater:
			ReplayGraphics.draw(self, _ci, w, h)
		elif theater_score or AppSettings.theater_score:
			ReplayGraphics.draw(self, _ci, w, h, theater_inset)
		return
	if not replay.is_empty():
		return
	var count := _act.has("count") and _boxing_count() >= 1.0
	if theater and _score_visible():
		if theater_score:
			_draw_theater_score(w, h)
		if count:
			_draw_boxing_count(w)
		return
	var caption := _caption_t > 0 and _caption != ""
	if not count and not caption and not theater:
		_draw_bug(w, h)
	_draw_scorebug(w, h)
	# A mesma câmera comanda a placa, as estatísticas e as instruções nos
	# dois modos. Uma troca de visor não rebobina a transmissão do intervalo.
	_draw_plates(w, h)
	if _girl_cam and _medical_side < 0 and _corner_on():
		program.corner(_ci, w, h, _U, _girl_n, round_total(), _bt - 0.8, AppSettings.reduce_motion, _org)
	elif not boxed() and not _walk_on() and not _loc_on():
		program.credits(_ci, w, h, _U, _intro_p(), _org)
	if count:
		_draw_boxing_count(w)
	else:
		_draw_caption(w, h)


func _boxing_count() -> float:
	return clampf(float(_act.p) * float(_act.dur) - COUNT_IN + 1.0, 0.0, float(_act.count) + 0.99)


func _draw_boxing_count(w: float) -> void:
	if _act.has("rise") or gloved:
		# No round jogado o número aparece grande, no mostrador de quem está no controle.
		return
	var count := mini(int(_act.count), int(_boxing_count()))
	var unit := clampf(w / 510.0, 0.95, 2.2)
	var font := UfcTv.heavy()
	var origin := Vector2(w * 0.5 - 46.0 * unit, 6.0 * unit)
	# A contagem acompanha o lado do atleta que caiu, deixando o
	# rosto de quem está em pé livre mesmo no plano mais fechado.
	var corner := w - 139.0 * unit if _act.side == 0 else 8.0 * unit
	var rising := smoothstep(0.52, 0.63, _act.p) if int(_act.count) < 10 else 0.0
	origin.x = lerpf(corner, origin.x, rising)
	var accent := Color("#E6C070") if count < 10 else Color("#FF4961")
	_ci.draw_rect(Rect2(origin, Vector2(92, 29) * unit), Color("#0D131DEE"))
	_ci.draw_rect(Rect2(origin, Vector2(3, 29) * unit), accent)
	var label := I18n.t("CONTAGEM")
	var fs := _fit(font, label, roundi(11 * unit), 49 * unit)
	_ci.draw_string(font, origin + Vector2(9, 18) * unit, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	UfcTv.mid_text(_ci, font, origin.x + unit * 63, origin.y, 29 * unit, str(count), roundi(21 * unit), accent)


## Vinheta do replay: uma faixa inclinada na cor da organização, com a marca da noite, atravessa a
## tela da esquerda para a direita e cobre o corte (para o replay, entre as tomadas e de volta ao
## vivo), como a vinheta de replay da TV.
func _draw_wipe(w: float, h: float) -> void:
	var k := clampf(1.0 - _wipe / wipe_s(), 0.0, 1.0)
	if not TvSkin.complete():
		EssentialTV.wipe(self, _ci, w, h, k)
		return
	var e := lerpf(k, k * k * (3.0 - 2.0 * k), 0.5)
	var slant := h * (0.22 if _ufc() else float({"reta": 0.0, "inclinada": 0.31, "ponta": -0.18, "chanfro": 0.12}.get(_broadcast.cut, 0.18)))
	# Larga o bastante para cobrir a tela inteira no meio da passagem (é ali que o corte acontece).
	var bw := w + 2.0 * absf(slant) + w * 0.12
	var cx := lerpf(-bw * 0.5 - absf(slant) - w * 0.1, w + bw * 0.5 + absf(slant) + w * 0.1, e)
	var band := PackedVector2Array([Vector2(cx - bw * 0.5 + slant, 0), Vector2(cx + bw * 0.5 + slant, 0),
		Vector2(cx + bw * 0.5 - slant, h), Vector2(cx - bw * 0.5 - slant, h)])
	# Rastro escuro na frente e atrás da faixa, e dois filetes brancos nas bordas.
	for sd: float in [-1.0, 1.0]:
		var off := sd * bw * 0.5
		var shade := PackedVector2Array([Vector2(cx + off + slant, 0), Vector2(cx + off + sd * w * 0.08 + slant, 0),
			Vector2(cx + off + sd * w * 0.08 - slant, h), Vector2(cx + off - slant, h)])
		_ci.draw_colored_polygon(shade, Color(0.02, 0.02, 0.03, 0.55))
	_ci.draw_colored_polygon(band, _org.darkened(0.08) if _ufc() else _broadcast.stripe)
	var inner := PackedVector2Array([Vector2(cx - bw * 0.42 + slant, 0), Vector2(cx + bw * 0.42 + slant, 0),
		Vector2(cx + bw * 0.42 - slant, h), Vector2(cx - bw * 0.42 - slant, h)])
	_ci.draw_colored_polygon(inner, _org.lightened(0.06) if _ufc() else _broadcast.panel)
	for sd2: float in [-1.0, 1.0]:
		var ex := cx + sd2 * bw * 0.5
		_ci.draw_line(Vector2(ex + slant, 0), Vector2(ex - slant, h), Color(1, 1, 1, 0.9), maxf(2.0, _U * 0.08))
	var mid := Vector2(cx, h * 0.5)
	if _mark_w != null:
		var mh := _U * 1.1
		var mw := mh * OrgMarks.aspect(_mark_w)
		_ci.draw_texture_rect(_mark_w, Rect2(mid - Vector2(mw, mh) * 0.5, Vector2(mw, mh)), false)
	elif _tv_mark() != null:
		OrgMarks.draw_centered(_ci, _package_logo(), mid - Vector2(0, _U * 0.2), _U * 1.8)
	else:
		var font := get_theme_default_font()
		var fs := _fit(font, logo, int(_U * 0.85), w * 0.8)
		var tw := font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_ci.draw_string(font, mid + Vector2(-tw * 0.5, fs * 0.35), logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var font2 := get_theme_default_font()
	var sub := I18n.t(wipe_text) if wipe_text != "" else ""
	var fs2 := int(_U * 0.42)
	var tw2 := font2.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
	_ci.draw_string(font2, mid + Vector2(-tw2 * 0.5, _U * 1.05), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, 0.85))


## Vinheta desenhada (sem a imagem de cinema, que faz a dela no shader): bordas do quadro mais
## escuras, como na transmissão; o olho vai para o meio, onde estão os dois.
func _draw_vignette(w: float, h: float) -> void:
	var vg := Color(0.01, 0.01, 0.03, 0.30)
	var v0 := Color(0.01, 0.01, 0.03, 0.0)
	_quad(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.2, 0), Vector2(w * 0.2, h), Vector2(0, h)]), PackedColorArray([vg, v0, v0, vg]))
	_quad(PackedVector2Array([Vector2(w, 0), Vector2(w * 0.8, 0), Vector2(w * 0.8, h), Vector2(w, h)]), PackedColorArray([vg, v0, v0, vg]))
	var vt := Color(0.01, 0.01, 0.03, 0.34)
	_quad(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.2), Vector2(0, h * 0.2)]), PackedColorArray([vt, vt, v0, v0]))
	var vb := Color(0.01, 0.01, 0.03, 0.22)
	_quad(PackedVector2Array([Vector2(0, h * 0.9), Vector2(w, h * 0.9), Vector2(w, h), Vector2(0, h)]), PackedColorArray([v0, v0, vb, vb]))


## A tela da luta diz quem são e o que vale a luta: {"a", "b", "ta", "tb", "title", "rounds"}.
func set_scorebug(d: Dictionary) -> void:
	bug = d.duplicate(true)
	if _broadcast.mirrored and bug.has("title"):
		bug["title"] = MirrorBrands.mask(String(bug.title))
	bug["clock"] = ("2:00" if _fgt[0].is_female() else "3:00") if boxed() else "5:00"
	bug["duration"] = UfcTv._secs(bug["clock"])
	bug["r"] = 1


func set_clock(round_no: int, clock: String) -> void:
	if bug.is_empty():
		return
	if int(bug.get("r", 0)) != round_no or String(bug.get("clock", "")) != clock:
		# 1.64.0: na metade do round e no último minuto a aba de números abre ao lado do relógio
		# (golpes significativos, depois quedas), como na transmissão do UFC.
		var was := UfcTv._secs(String(bug.get("clock", "")))
		var now := UfcTv._secs(clock)
		if int(bug.get("r", 0)) == round_no and was > now:
			if now <= 10:
				_stab = {}
			elif was > 60 and now <= 60:
				var attempts := int(_stat[0].get("qa", 0)) + int(_stat[1].get("qa", 0))
				var subs := int(_stat[0].get("sub", 0)) + int(_stat[1].get("sub", 0))
				_stab = {"t": 0.0, "kind": "sub" if subs > 0 else ("q" if attempts > 0 else "h")}
			elif was > 150 and now <= 150:
				_stab = {"t": 0.0, "kind": "g"}
			elif was > 225 and now <= 225:
				_stab = {"t": 0.0, "kind": "pct"}
		bug["r"] = round_no
		bug["clock"] = clock
		queue_redraw()


## Aba de números do round ao lado do relógio do UFC.
var _stab: Dictionary = {}
const STAB_S := 6.0


## Tela cheia: durante a luta fica só a imagem e, se a pessoa quiser, um placar pequeno no canto
## (`theater_score`). Apresentação, intervalo e resultado seguem com as placas da transmissão.
var theater := false
var theater_score := true
## Bordas reservadas pelo sistema (esquerda, topo): o placar fica para dentro delas.
var theater_inset := Vector2.ZERO
## Altura já ocupada no pé da tela (barra de gestos, gritos do córner). Os gráficos sobem por cima dela.
var theater_foot := 0.0
## Fôlego no placar: é de quem luta ou dirige o córner. Quem só assiste lê o cansaço no corpo.
var theater_gas := true


func set_theater(on: bool, score: bool = true, inset: Vector2 = Vector2.ZERO, foot: float = 0.0) -> void:
	theater = on
	theater_score = score
	theater_inset = inset
	theater_foot = foot
	queue_redraw()


## O placar largo ocupa o rodapé e a câmera abre espaço para ele. O enxuto cabe numa linha e não pede nada.
func _low_bug() -> bool:
	return not bug.is_empty() and not theater and TvSkin.complete()


## Nomes, relógio e fôlego em duas linhas, no alto à esquerda.
func _draw_theater_score(w: float, h: float) -> void:
	var k := clampf(minf(w, h) / 600.0, 0.55, 1.6)
	var fs := maxi(12, roundi(26.0 * k))
	var row := 36.0 * k
	var pad := 9.0 * k
	var font := BroadcastScore.TITLE
	var names := [String(bug.get("a", "")).to_upper(), String(bug.get("b", "")).to_upper()]
	var name_w := 0.0
	var limit := minf(250.0 * k, maxf(36.0, (w - theater_inset.x) * 0.55 - 124.0 * k))
	for i in 2:
		fs = mini(fs, BroadcastScore.fit_text(font, names[i], fs, limit).size)
	for i in 2:
		names[i] = BroadcastScore.fit_text(font, names[i], fs, limit).text
		name_w = maxf(name_w, font.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var clock_w := 82.0 * k
	var at := theater_inset + Vector2(12.0, 12.0) * k
	var left := name_w + pad * 2.0 + 4.0 * k
	var field := Rect2(at, Vector2(left + clock_w, row * 2.0))
	_ci.draw_rect(field, Color(_broadcast.panel, 0.84))
	var ribbon := Rect2(at.x, field.end.y, field.size.x, row * 0.7)
	_ci.draw_rect(ribbon, _broadcast.accent)
	var caption := _broadcast.badge if not _broadcast.badge.is_empty() else _tv_name
	if archive_clip:
		caption += "   /   " + I18n.t("REPLAY")
	BroadcastScore.text(_ci, ribbon, caption, _broadcast.small, 0.72, _broadcast.panel)
	for i in 2:
		var y := at.y + row * i
		var tint := UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		_ci.draw_rect(Rect2(at.x, y, 4.0 * k, row), tint)
		_ci.draw_string(font, Vector2(at.x + 4.0 * k + pad, y + row * 0.5 + fs * 0.33), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if not archive_clip:
			# Fôlego: um fio embaixo do nome, que fica vermelho quando o atleta esvazia.
			var gas := clampf(float(stamina[i]), 0.0, 1.0)
			var line := Rect2(at.x + 4.0 * k, y + row - 3.0 * k, left - 4.0 * k, 2.4 * k)
			_ci.draw_rect(line, Color(1, 1, 1, 0.14))
			_ci.draw_rect(Rect2(line.position, Vector2(line.size.x * gas, line.size.y)), UIColors.RED if gas <= 0.25 else Color(1, 1, 1, 0.78))
	var clock := String(bug.get("clock", ""))
	var box := Rect2(at + Vector2(left, 0), Vector2(clock_w, row * 2.0))
	BroadcastScore.text(_ci, Rect2(box.position + Vector2(0, 2.0 * k), Vector2(clock_w, row * 1.15)), clock, BroadcastScore.NUM, 0.78)
	BroadcastScore.text(_ci, Rect2(box.position + Vector2(0, row * 1.12), Vector2(clock_w, row * 0.8)), "R%d" % int(bug.get("r", 1)), font, 0.74, Color(1, 1, 1, 0.72))


## A faixa de nomes e tempo não divide o rodapé com apresentação, replay ou intervalo.
func _score_visible() -> bool:
	return not bug.is_empty() and replay.is_empty() and _intro_p() < 0.0 and not _ended and not _between and not _walk_on() and not _loc_on() and _wipe <= 0.0


func _package_logo() -> Texture2D:
	return _brand if _league_art == "pfl" and _brand != null else _tv_mark()


func _draw_scorebug(w: float, h: float) -> void:
	if not _score_visible():
		return
	var stat := {}
	if not archive_clip and not _stab.is_empty() and _stat.size() >= 2 and not boxed():
		var t := float(_stab["t"])
		var kind := String(_stab["kind"])
		var label := String({"pct": "PRECISÃO", "g": "GOLPES CERTOS", "q": "QUEDAS", "sub": "TENT. FINAL.", "h": "NA CABEÇA"}.get(kind, ""))
		stat = {"k": smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(STAB_S - 0.45, STAB_S, t)),
			"label": I18n.t(label), "va": _live_value(_stat[0], kind), "vb": _live_value(_stat[1], kind)}
	var profile := BroadcastScore.profile(_look, _ufc())
	if profile == "neutral" or boxed():
		var logo := _package_logo()
		if logo == null:
			logo = preload("res://assets/brand/icone_mono_432.png")
		_broadcast.score(_ci, w, h, logo, bug, stat, _flagp, [_nat(0), _nat(1)])
		return
	var snapshot := broadcast_frame()
	if archive_clip:
		snapshot["stats"] = []
	BroadcastScore.draw(_ci, w, h, profile, snapshot, _package_logo(), _flagp, stat)


## Read-only adapter used by both renderers and the broadcast regression probes.
func broadcast_profile() -> String:
	return BroadcastScore.profile(_look, _ufc())


func broadcast_frame() -> Dictionary:
	var phase := "live"
	if not replay.is_empty():
		phase = "replay"
	elif _ended:
		phase = "result"
	elif _between:
		phase = "interval"
	elif _intro_p() >= 0 or _walk_on() or _loc_on():
		phase = "presentation"
	return BroadcastScore.snapshot(bug, bout_info, _stat, [_nat(0), _nat(1)], phase)


static func _live_value(row: Dictionary, kind: String) -> String:
	var hits := int(row.get("g", 0))
	var attempts := int(row.get("a", 0))
	match kind:
		"pct":
			return "%d%%" % _pct2(hits, attempts) if attempts > 0 else "—"
		"g":
			return "%d/%d" % [hits, attempts]
		"q":
			return "%d/%d" % [int(row.get("q", 0)), int(row.get("qa", 0))]
	return str(int(row.get(kind, 0)))


## A aba de cima do relógio: a categoria, e se é luta principal ou disputa de cinturão.
func _ufc_tab() -> String:
	var div := I18n.t(String(bout_info.get("div", ""))).to_upper()
	if bout_info.is_empty():
		return String(bug.get("title", ""))
	if bool(bout_info.get("title", false)):
		return "%s  ·  %s" % [I18n.t("DISPUTA DE CINTURÃO"), div]
	var slot := I18n.t(String(bout_info.get("slot", ""))).to_upper()
	return div if slot == "" else "%s  ·  %s" % [slot, div]


## Marca d'água da transmissão no canto de cima: o logo branco, discreto, como na TV. Some no
## replay (que tem a própria faixa) e na apresentação (as placas já dizem quem é quem).
func _draw_bug(w: float, _h: float) -> void:
	if not replay.is_empty():
		return
	var a := 0.55 if _intro_p() < 0.0 else 0.3
	if _score_visible() and not _broadcast.package.is_empty():
		var remaining := UfcTv._secs(String(bug.get("clock", "")))
		var elapsed := int(bug.get("duration",300)) - remaining
		var kind := _broadcast.window_at(elapsed, remaining, archive_clip, boxed())
		_broadcast.station(_ci, w, _U, _package_logo(), archive_clip)
		_broadcast.inset(_ci, w, _U, kind, bout_info, _tape, _stat, bug, boxed())
		return
	if _mark_w == null:
		if _emblem():
			OrgEmblems.draw(_ci, _org_key, Vector2(w - _U * 0.9, _U * 0.75), _U * 0.36, _org, _org2, Color(1, 1, 1, a))
		elif _brand_w != null:
			var bh2 := _U * 0.8
			var bw2 := minf(bh2 * OrgMarks.aspect(_brand_w), _U * 2.2)
			bh2 = bw2 / OrgMarks.aspect(_brand_w)
			_ci.draw_texture_rect(_brand_w, Rect2(Vector2(w - bw2 - _U * 0.45, _U * 0.35), Vector2(bw2, bh2)), false, Color(1, 1, 1, a))
		return
	if not _ended and not _between and _intro_p() < 0.0 and not bug.is_empty():
		UfcTv.live(_ci, w, _U, _mark_w, bout_info, UfcTv._secs(String(bug["clock"])), archive_clip or not replay.is_empty())
		return
	var bh := _U * 0.62
	var bw := bh * OrgMarks.aspect(_mark_w)
	var at := Vector2(w - bw - _U * 0.45, _U * 0.4)
	_ci.draw_texture_rect(_mark_w, Rect2(at, Vector2(bw, bh)), false, Color(1, 1, 1, a))


## A ring girl na frente do octógono com a placa do round no alto. A placa vai por cima das mãos
## (ela segura por trás, só os antebraços aparecem embaixo).
func _draw_girl(ox: float, xf: Transform2D) -> void:
	if girl == null or not _girl_live or not replay.is_empty():
		return
	var seen := size.x / maxf(1.0, _U) * 0.5 + 4.0
	if absf(girl.px - _cam) > seen:
		return
	girl.view = xf
	girl.rim_light = RIM_LIGHT
	girl.draw(_ci, ox, _ground, _U)
	var j := girl.joints(ox, _ground, _U)
	var a: Vector2 = j["na_wr"]
	var b: Vector2 = j["fa_wr"]
	CeremonyDesk.sign_2d(_ci, a, b, _U, _org, _girl_n, round_total())


## Gelo na nuca e gaze sobre o corte; o dano clínico continua no motor.
func _draw_treatment(ox: float) -> void:
	if not _corner_on() or _bt < 1.7 or not replay.is_empty():
		return
	for i in 2:
		if float(_seated[i]) < 0.8:
			continue
		var athlete: Rig2D = rigs[i]
		var j := athlete.joints(ox, _ground, _U)
		var neck: Vector2 = j["neck"]
		var ice := neck + Vector2(-athlete.dir * _U * 0.28, _U * 0.1)
		var axis := Vector2(athlete.dir * 0.32, -0.083) * _U
		var normal := Vector2(0.08 * athlete.dir, 0.18) * _U
		_ci.draw_colored_polygon(Rig2D._oval(ice, axis, normal, 14), Color("#47657A"))
		_ci.draw_colored_polygon(Rig2D._oval(ice - normal * 0.16, axis * 0.96, normal * 0.90, 14), Color("#A5BEC5"))
		for fold in [-0.64, -0.32, 0.0, 0.32, 0.64]:
			var ridge := ice + axis * float(fold)
			_ci.draw_line(ridge + normal * 0.52, ridge - normal * 0.63 - axis * float(fold) * 0.44, Color("#C3D7E4"), _U * 0.039)
		_ci.draw_line(ice - normal - axis * 0.24, ice - normal + axis * 0.24, Color("#253755"), _U * 0.075)
		if athlete.cut > 0.25 and AppSettings.injuries < 2:
			var head: Vector2 = j["head"]
			var up := (head - neck).normalized()
			var fw := Vector2(-up.y, up.x) * athlete.dir
			var anchor := athlete.wound_anchor(athlete.wound)
			var center := head + (fw * anchor.x + up * anchor.y) * float(j["U"]) * Rig2D.R_HEAD
			_ci.draw_rect(Rect2(center - Vector2(0.11, 0.08) * _U, Vector2(_U * 0.22, _U * 0.16)), Color("#EEEAE1"))
			if AppSettings.injuries == 0:
				_ci.draw_circle(center, 0.047 * _U, Color(0.49, 0.08, 0.08, 0.46))
		# Garrafa ao lado do banco, com bico e faixa do canto.
		var foot := Vector2(ox + athlete.px * _U - athlete.dir * _U, _ground)
		var up := Vector2.UP * _U
		var tint := UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		_ci.draw_line(foot - Vector2(_U * 0.23, 0), foot + Vector2(_U * 0.31, 0), Color(0, 0, 0, 0.32), _U * 0.05)
		_ci.draw_line(foot, foot + up * 0.55, Color("#7390A0"), _U * 0.26)
		_ci.draw_line(foot + up * 0.12, foot + up * 0.34, tint, _U * 0.26)
		_ci.draw_line(foot + up * 0.52, foot + up * 0.61, Color("#172231"), _U * 0.28)
		_ci.draw_line(foot + up * 0.61, foot + up * 0.71, tint, _U * 0.12)
		var edge := foot - Vector2(_U * 0.066, 0)
		_ci.draw_line(edge + up * 0.04, edge + up * 0.55, Color(1, 1, 1, 0.47), _U * 0.038)


## Tamanho de fonte que faz o texto caber em `maxw`.
static func _fit(font: Font, text: String, fs: int, maxw: float) -> int:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw <= maxw or tw <= 0.0:
		return fs
	return maxi(8, int(floor(float(fs) * maxw / tw)))


## Legenda: faixa escura inclinada com filetes dourados, presa no alto do quadro (a câmera deixa
## uma folga em cima para ela). O texto entra maior e assenta; a dos lances grandes (`_cap_big`)
## aparece enorme no meio do quadro por um instante antes de subir para a faixa.
func _draw_caption(w: float, h: float) -> void:
	if _caption_t <= 0.0 or _caption == "":
		return
	var ceremony := _walk_on() or _loc_on() or _intro_p() >= 0.
	var font: Font = Fonts.ui(620, 86) if ceremony else get_theme_default_font()
	var still := AppSettings.reduce_motion
	# Resultados no alto, sem cobrir o contato com a lona.
	var dock := 1.0 if (ceremony or still or _loc_cam or not _cap_big or _ended or _score_visible() or _act.get("type", "") == "kd") else smoothstep(0.4, 0.66, _cap_age)
	var base := clampi(int(_U * (0.9 if dock < 0.5 else 0.57)), 11, maxi(13, int(w * 0.052)))
	if ceremony:
		base = maxi(12, int(minf(w * .038, h * .042)))
	elif _iv_cam or _loc_cam:
		base = maxi(10, int(minf(w * 0.035, h * 0.052)))
	# Frase comprida (a fala do técnico no intervalo): em vez de encolher a letra até caber numa
	# linha (ficava com 9 pontos no celular), quebra em até três linhas num tamanho que se lê.
	var lines := PackedStringArray([_caption])
	var fs := base
	if dock >= 0.5 and font.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x > w * 0.86:
		fs = base if ceremony or _iv_cam or _loc_cam else maxi(base, int(w * 0.034))
		lines = _wrap_caption(font, _caption, fs, w * 0.88)
		while lines.size() > 3 and fs > 8:
			fs -= 1
			lines = _wrap_caption(font, _caption, fs, w * 0.88)
	else:
		fs = _fit(font, _caption, base, w * 0.86)
	var n := lines.size()
	var tw := 0.0
	for ln in lines:
		tw = maxf(tw, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var a := clampf(_caption_t * 3.0, 0.0, 1.0)
	var grow := 1.0 if still else smoothstep(0.0, 0.14, _cap_age)
	var pop := 1.0 if still or dock > 0.5 else 1.0 + 0.16 * exp(-_cap_age * 12.0)
	# Frase comprida não estoura a tela no pulo de entrada.
	pop = minf(pop, maxf(1.0, w * 0.96 / maxf(1.0, tw)))
	# A chamada grande entra embaixo, na lona (no meio da tela ela tapava os lutadores na hora do
	# lance), some e reaparece pequena no alto.
	var lh := float(fs) * 1.22
	var c := Vector2(w * 0.5, h * (0.86 if dock < 0.5 else 0.078) + float(n - 1) * lh * 0.5)
	if _cap_big and not still:
		a *= absf(2.0 * dock - 1.0)
	if ceremony:
		grow = 1.0
	var bw := (tw * 0.5 + _U * 0.8) * grow
	var bh := float(fs) * 0.74 + float(n - 1) * lh * 0.5
	if ceremony or _loc_cam:
		c.y = h * 0.022 + bh
		pop = 1.0
	# Na entrevista o close ocupa o alto inteiro. Reserve o rodapé para a placa do nome.
	if _iv_cam:
		var space := _U * (1.94 if _ufc() else 2.54) if not result_info.is_empty() else h * 0.055
		if not result_info.is_empty() and not _ufc():
			# A placa do nome tem a aba do canal por cima: a fala fica acima dela, nunca sobre ela.
			space = maxf(space, minf(w / 12.8, h / 9.6) * 2.95)
		c.y = h - space - bh
		pop = 1.0
	var sl := float(fs) * 0.33 if n == 1 else 0.0
	var line := Color(_broadcast.stripe, a)
	var ink := Color(_broadcast.accent, a)
	if _ufc():
		# Na transmissão do UFC: faixa preta, filetes vermelhos e letra branca.
		line = Color(OrgMarks.UFC_RED, a)
		ink = Color(1, 1, 1, a)
	if ceremony or n > 1 or _caption.contains("“"):
		ink = Color(1, 1, 1, a) # fala: branco sobre a faixa escura (a cor da casa ficava sem contraste)
	_ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-bw + sl, -bh), c + Vector2(bw + sl, -bh), c + Vector2(bw - sl, bh), c + Vector2(-bw - sl, bh)]),
		Color(0.03, 0.03, 0.05, 0.82 * a) if not _ufc() else Color(0.01, 0.01, 0.015, 0.9 * a))
	if not ceremony:
		var lw := maxf(1.5, _U * 0.07)
		_ci.draw_line(c + Vector2(-bw + sl, -bh), c + Vector2(bw + sl, -bh), line, lw)
		_ci.draw_line(c + Vector2(-bw - sl, bh), c + Vector2(bw - sl, bh), line, lw)
	_ci.draw_set_transform(c, 0.0, Vector2(pop, pop))
	for j in n:
		var lw2 := font.get_string_size(lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(-lw2 * 0.5, float(fs) * 0.36 + (float(j) - float(n - 1) * 0.5) * lh)
		_ci.draw_string_outline(font, at, lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(_U * 0.16)), Color(0, 0, 0, 0.8 * a))
		_ci.draw_string(font, at, lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Quebra a legenda em linhas que cabem em `maxw`, palavra por palavra.
func _wrap_caption(font: Font, text: String, fs: int, maxw: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" ", false):
		var probe := word if cur == "" else cur + " " + word
		if cur != "" and font.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxw:
			out.append(cur)
			cur = word
		else:
			cur = probe
	if cur != "":
		out.append(cur)
	return out


## Noite do UFC licenciado (logo oficial): transmissão no estilo da casa, preta e vermelha.
func _ufc() -> bool:
	return _mark_w != null


## Os rostos do placar com retratos. Só um pacote de transmissão pede; chegam quando ficam prontos.
var _tv_faces: Node
var _tv_world: GameWorld

func tv_faces() -> Array:
	if _fgt.size() != 2 or not is_inside_tree():
		return [null, null]
	if _tv_faces == null:
		# Carregado na hora: quem roda o palco sem a interface não compila os retratos.
		_tv_faces = (load("res://scripts/ui/fight2d/tv_faces.gd") as GDScript).new()
		_tv_faces.call(&"ask", _fgt, _tv_world)
		add_child(_tv_faces)
	return _tv_faces.get(&"shown")


## A marca branca da casa para os gráficos de TV: o logo oficial, a marca da promoção ou o
## emblema do circuito numa cor só.
func _tv_mark() -> Texture2D:
	if _mark_w != null:
		return _mark_w
	if _brand_tv != null:
		return _brand_tv
	if _brand_w != null:
		return _brand_w
	if _emblem():
		return OrgEmblems.texture(_org_key, 96, _org, _org2, true)
	return null


## Quanto tempo os números do round ficam na tela no intervalo.
const STATS_S := 4.6


## Os sobrenomes do placar (ou os nomes da apresentação).
func _short_names() -> Array:
	if not bug.is_empty():
		return [String(bug.get("a", "")), String(bug.get("b", ""))]
	return [String((_info[0] as Dictionary)["name"]), String((_info[1] as Dictionary)["name"])]


## Depois do fim: na decisão, os três juízes um por vez; depois, o resultado oficial.
func _draw_result_gfx(w: float, h: float) -> void:
	if not _ann_on or result_info.is_empty() or not replay.is_empty() or _ann < 0.0:
		return
	var cards: Array = result_info.get("cards", [])
	var rd := result_info.duplicate()
	rd["align_right"] = _winner >= 0 and rigs[_winner].px < _ann_c
	if _ann_belt and String(rd.get("caption", "")) == "":
		rd["caption"] = _ann_caption
	# Liberar o quadro antes do primeiro passo ou de o joelho tocar a lona.
	var result_out := 1.0 - (smoothstep(GESTURE_AT, GESTURE_AT + 0.42, _ann) if _signature > 0 or _party > 0.0 else smoothstep(6.6, 6.9, _ann))
	if _ufc():
		# 1.64.0: cartões oficiais lidos um por vez, o resultado oficial com bandeira e ranking e,
		# depois, a placa da entrevista no octógono.
		if _method in ["DEC", "EMP"] and not cards.is_empty():
			var kc2 := smoothstep(0.0, 0.3, _ann) * (1.0 - smoothstep(2.55, 2.8, _ann))
			UfcTv.scorecards(_ci, w, h, _U, kc2, _mark_w, _short_names(), cards, clampi(int((_ann - 0.35) / 0.6) + 1, 0, cards.size()))
		var side := int(result_info.get("side", -1))
		if side >= 0:
			rd["nat"] = _nat(side)
			rd["rank"] = _rank_tag(side)
		UfcTv.result(_ci, w, h, _U, smoothstep(2.75, 3.25, _ann) * result_out, _mark_w, rd, _flagp)
		if _iv != null and _iv.active():
			UfcTv.interview(_ci, w, h, _U, smoothstep(7.0, 7.5, _ann), _mark_w, _iv.plate_name(), _iv.side)
		elif side >= 0 and _signature_camera() <= 0.0:
			UfcTv.interview(_ci, w, h, _U, smoothstep(7.0, 7.5, _ann), _mark_w, String(result_info.get("name", "")), side)
		return
	if _method in ["DEC", "EMP"] and not cards.is_empty():
		var kc := smoothstep(0.0, 0.3, _ann) * (1.0 - smoothstep(2.55, 2.8, _ann))
		TvGfx.scorecards(_ci, w, h, _U, kc, _look, _tv_mark(), _short_names(), cards, clampi(int((_ann - 0.35) / 0.6) + 1, 0, cards.size()))
	var out := result_out if _iv_ok() or _signature > 0 else 1.0
	var winner := int(rd.get("side", -1))
	var title := String(rd.get("caption", ""))
	if title.is_empty():
		title = "VENCEDOR" if winner >= 0 else "EMPATE"
	var how := String(rd.get("method", ""))
	if rd.get("when", "") != "":
		how += "  ·  " + String(rd.when)
	_broadcast.lower(_ci, w, h, smoothstep(2.8, 3.15, _ann) * out, _package_logo(), winner, rd.align_right,
		I18n.t(title).trim_suffix("!"), String(rd.get("name", "")).to_upper(), how)
	if _iv != null and _iv.active():
		var where := "ENTREVISTA NO RINGUE" if ring else ("ENTREVISTA NA GAIOLA" if _circle else "ENTREVISTA NO OCTÓGONO")
		_broadcast.lower(_ci, w, h, smoothstep(7.1, 7.6, _ann), _package_logo(), _iv.side, false,
			I18n.t(where), _iv.plate_name(), String((_info[_iv.side] as Dictionary).get("sub", "")))


## Placas: na apresentação, canto, nome e cartel de cada um enquanto a câmera está nele; no
## intervalo, os números do round de quem está em quadro.
func _draw_plates(w: float, h: float) -> void:
	if _info.size() < 2:
		return
	if _walk_on():
		TitlesTV.corridor(self, Vector2(w,h))
		return
	if _loc_on():
		TitlesTV.host(self, Vector2(w,h))
		return
	_draw_result_gfx(w, h)
	if _ufc():
		_draw_ufc_plates(w, h)
		return
	var p := _intro_p()
	if p >= 0.0 and not bout_info.is_empty():
		TvGfx.bumper(_ci, w, h, _U, _bout_band(p), _look, _tv_mark(), bout_info)
	if p >= 0.0:
		for i in 2:
			var a0 := 0.02 if _slot(i) == 0 else 0.24
			var a1 := a0 + 0.2
			BoothGfx.athlete(self, _ci, w, h, i, smoothstep(a0, a0 + 0.05, p) * (1.0 - smoothstep(a1 - 0.04, a1, p)))
	elif _corner_on() and _medical_side >= 0:
		# Durante o exame a tabela continua no painel do intervalo, fora da imagem.
		return
	elif boxing and _corner_on() and replay.is_empty():
		if _focus >= 0 and not BoothGfx.holds_corner(self):
			var ts := _bt - 0.8 - _girl_span()
			var stats: Dictionary = _stat[_focus]
			var label := I18n.t("%d acertos em %d socos  ·  %d KD") % [int(stats.g), int(stats.a), int(stats.kd)]
			_plate(w, h, _focus, smoothstep(0.0, 0.3, ts) * (1.0 - smoothstep(3.4, 3.8, ts)),
				I18n.t("ROUND %d") % _stat_r, String(_info[_focus].name), label)
	elif _corner_on() and replay.is_empty() and _bt - 0.8 - _girl_span() >= 0.0 and _bt - 0.8 - _girl_span() < STATS_S:
		# 1.62.0: depois da placa do round, os números do round lado a lado, como na TV.
		var t0 := _bt - 0.8 - _girl_span()
		TvGfx.round_stats(_ci, w, h, _U, smoothstep(0.0, 0.3, t0) * (1.0 - smoothstep(STATS_S - 0.4, STATS_S, t0)), _look, _tv_mark(), _short_names(), _stat, _stat_r)
	elif _corner_on() and _focus >= 0 and replay.is_empty() and not BoothGfx.holds_corner(self):
		var t := fmod(_bt - 0.8 - _girl_span() - STATS_S, 3.8)
		var stt: Dictionary = _stat[_focus]
		_plate(w, h, _focus, smoothstep(0.7, 0.95, t) * (1.0 - smoothstep(3.5, 3.75, t)), "NO CANTO VERMELHO" if _focus == 0 else "NO CANTO AZUL",
			String((_info[_focus] as Dictionary)["name"]), "No round:  %s   ·   %s" % [Fmt.plural(int(stt["g"]), "golpe certo", "golpes certos"), Fmt.plural(int(stt["q"]), "queda", "quedas")])


## Em que parte da entrada o lutador `i` está: caminhada, revista (vaselina, luvas, protetor) ou
## apresentação do locutor.
func _walk_tag(p: float, i: int) -> String:
	var ep := (p - float(_slot(i)) * 0.22) / 0.22
	return I18n.t("CAMINHADA") if ep < 0.25 else (I18n.t("REVISTA") if ep < 0.5 else I18n.t("APRESENTAÇÃO"))


## Em 3D, a faixa entra quando as luvas já se separaram, na volta aos cantos.
func _bout_band(p: float) -> float:
	if spatial_view:
		return smoothstep(0.853, 0.878, p) * (1.0 - smoothstep(0.953, 0.978, p))
	return smoothstep(0.455, 0.48, p) * (1.0 - smoothstep(0.555, 0.575, p))


## A tela de confronto (VersusCard) cobre o quadro em todas as ligas.
func _tick_versus(delta: float) -> void:
	var home: Node = _air if spatial_view and is_instance_valid(_air) else self
	if not is_instance_valid(_versus):
		if _fgt.size() < 2 or _wld == null or _intro_p() < 0.0:
			return
		_versus = VersusCard.new(self)
		home.add_child(_versus)
	elif _versus.get_parent() != home:
		_versus.reparent(home, false)
	_versus.tick(delta, _tape_k() if replay.is_empty() and not _walk_on() and (not _loc_on() or tv_opens()) else 0.0)


## Em 3D, o corte dos cantos para o centro acontece por baixo da ficha.
## Ela sai para revelar a encarada ao vivo e as instruções do árbitro.
func _tape_k() -> float:
	var p := _intro_p()
	if p < 0.0:
		return 0.0
	if tv_opens():
		# A ficha vem antes de tudo: a encarada fica inteira para a câmera.
		return smoothstep(-Opening.CARD, -Opening.CARD + 0.30, _loc_t) * (1.0 - smoothstep(-0.34, -0.04, _loc_t)) if _loc_on() else 0.0
	if spatial_view:
		return smoothstep(0.424, 0.447, p) * (1.0 - smoothstep(0.637, 0.66, p))
	return smoothstep(0.585, 0.615, p) * (1.0 - smoothstep(0.775, 0.795, p))


## Etiqueta de ranking do lutador `i` no placar ("C", "IC", "4" ou "").
func _rank_tag(i: int) -> String:
	return String(bug.get("ta" if i == 0 else "tb", ""))


func _nat(i: int) -> String:
	return (_fgt[i] as Fighter).nation if _fgt.size() == 2 else ""


## 1.64.0: a apresentação e o intervalo do UFC no pacote da TV de verdade (UfcTv): placa de nome
## entrando da esquerda, a faixa da luta, a ficha técnica de tela cheia com os retratos, os
## números do round com os dados do motor e, no meio do intervalo, a placa do canto em quadro.
func _draw_ufc_plates(w: float, h: float) -> void:
	var p := _intro_p()
	var mk := _mark_w
	if p >= 0.0:
		if not bout_info.is_empty():
			# Faixa da luta no pacote da TV: reta, letra da transmissão (não a do logo).
			var tv_look := _look.duplicate()
			tv_look.merge({"ident": {}, "cut": "reta", "key": "ufc_tv", "panel": UfcTv.BLACK, "stripe": UfcTv.RED}, true)
			TvGfx.bumper(_ci, w, h, _U, _bout_band(p), tv_look, mk, bout_info)
		for i in 2:
			var a0 := 0.02 if _slot(i) == 0 else 0.24
			var a1 := a0 + 0.2
			BoothGfx.athlete(self, _ci, w, h, i, smoothstep(a0, a0 + 0.06, p) * (1.0 - smoothstep(a1 - 0.03, a1, p)))
		return
	if not _corner_on() or _medical_side >= 0 or not replay.is_empty():
		return
	var t0 := _bt - 0.8 - _girl_span()
	if t0 >= 0.0 and t0 < STATS_S:
		UfcTv.round_stats(_ci, w, h, _U, smoothstep(0.0, 0.3, t0) * (1.0 - smoothstep(STATS_S - 0.4, STATS_S, t0)), mk, _short_names(), _ufc_rows(), _stat_r)
	elif _focus >= 0 and not BoothGfx.holds_corner(self):
		var t := fmod(t0 - STATS_S, 3.8)
		var stt: Dictionary = _stat[_focus]
		UfcTv.name_super(_ci, w, h, _U, smoothstep(0.6, 0.95, t) * (1.0 - smoothstep(3.45, 3.75, t)), mk,
			{"tag": I18n.t("NO CANTO VERMELHO") if _focus == 0 else I18n.t("NO CANTO AZUL"), "name": String((_info[_focus] as Dictionary)["name"]),
			"line": I18n.t("No round:  %s   ·   %s") % [Fmt.plural(int(stt["g"]), "golpe certo", "golpes certos"), Fmt.plural(int(stt["q"]), "queda", "quedas")],
			"nat": _nat(_focus), "rank": _rank_tag(_focus), "side": _focus}, _flagp)


## Linha de baixo da placa de nome: cartel (V-D-E), país e de onde luta.
func _super_line(i: int) -> String:
	if _fgt.size() < 2:
		return String((_info[i] as Dictionary)["sub"])
	var f: Fighter = _fgt[i]
	var rec := I18n.t("Amador")
	if f.is_pro():
		rec = f.record_text() if f.record_text().contains("(") else I18n.t("%s (V-D-E)") % f.record_text()
	return "%s  ·  %s  ·  %s" % [rec, DataDB.nation_name(f.nation).to_upper(), I18n.t(f.style_label()).to_upper()]


## A ficha registra a balança. O corpo ganha inércia com a massa recuperada.
## Reprises antigas podem não ter um ou ambos os dados.
func set_weigh(weigh: Dictionary) -> void:
	_scale_kg = weigh.get("kg", [])
	var actual: Array = weigh.get("night_kg", [])
	if actual.size() == 2 and rigs.size() == 2:
		for i in 2:
			var kg := float(actual[i])
			if kg > 0.0 and is_finite(kg):
				(rigs[i] as Rig2D).inertia = clampf(pow(maxf(45.0, kg) / 78.0, 0.36), 0.84, 1.22)


func _weigh_in(f: Fighter) -> String:
	var side := _fgt.find(f)
	if side < 0 or _scale_kg.size() != 2 or float(_scale_kg[side]) <= 0.0:
		return "—"
	return Fmt.kg(float(_scale_kg[side]))


func _team_of(f: Fighter) -> String:
	if f == null or _wld == null or f.team_id < 0:
		return "—"
	var t := _wld.team(f.team_id)
	return t.name if t != null and t.name != "" else "—"


## Linhas dos números do round para o UFC: do motor quando veio (certos de tentados, quedas de
## tentadas, tempo de controle), senão do que o palco contou.
func _ufc_rows() -> Array:
	var rows: Array = []
	if _rs_eng.size() == 2:
		var e0: Dictionary = _rs_eng[0]
		var e1: Dictionary = _rs_eng[1]
		var pair: Callable = func(k1: String, k2: String) -> Array:
			return ["%d/%d" % [int(e0.get(k1, 0)), int(e0.get(k2, 0))], "%d/%d" % [int(e1.get(k1, 0)), int(e1.get(k2, 0))], float(e0.get(k1, 0)), float(e1.get(k1, 0))]
		var sg: Array = pair.call("sig_land", "sig_att")
		rows.append(["GOLPES SIGNIFICATIVOS", sg[0], sg[1], sg[2], sg[3]])
		var pa := _pct2(int(e0.get("sig_land", 0)), int(e0.get("sig_att", 0)))
		var pb := _pct2(int(e1.get("sig_land", 0)), int(e1.get("sig_att", 0)))
		rows.append(["PRECISÃO", "%d%%" % pa, "%d%%" % pb, float(pa), float(pb)])
		for z: Array in [["NA CABEÇA", "head"], ["NO CORPO", "body"], ["NAS PERNAS", "legs"]]:
			rows.append([z[0], str(int(e0.get(z[1], 0))), str(int(e1.get(z[1], 0))), float(e0.get(z[1], 0)), float(e1.get(z[1], 0))])
		var td: Array = pair.call("td", "td_att")
		rows.append(["QUEDAS", td[0], td[1], td[2], td[3]])
		rows.append(["TEMPO DE CONTROLE", Fmt.elapsed(float(e0.get("ctrl", 0.0))), Fmt.elapsed(float(e1.get("ctrl", 0.0))), float(e0.get("ctrl", 0.0)), float(e1.get("ctrl", 0.0))])
		rows.append(["TENTATIVAS DE FINALIZAÇÃO", str(int(e0.get("sub_att", 0))), str(int(e1.get("sub_att", 0))), float(e0.get("sub_att", 0)), float(e1.get("sub_att", 0))])
		rows.append(["KNOCKDOWNS", str(int(e0.get("kd", 0))), str(int(e1.get("kd", 0))), float(e0.get("kd", 0)), float(e1.get("kd", 0))])
		return rows
	var s0: Dictionary = _stat[0]
	var s1: Dictionary = _stat[1]
	rows.append(["GOLPES SIGNIFICATIVOS", "%d/%d" % [int(s0["g"]), int(s0.get("a", 0))], "%d/%d" % [int(s1["g"]), int(s1.get("a", 0))], float(s0["g"]), float(s1["g"])])
	for z: Array in [["NA CABEÇA", "h"], ["NO CORPO", "c"], ["NAS PERNAS", "p"], ["QUEDAS", "q"], ["KNOCKDOWNS", "kd"]]:
		rows.append([z[0], str(int(s0.get(z[1], 0))), str(int(s1.get(z[1], 0))), float(s0.get(z[1], 0)), float(s1.get(z[1], 0))])
	return rows


static func _pct2(l: int, att: int) -> int:
	return 0 if att <= 0 else int(round(100.0 * float(l) / float(att)))


## A faixa entra pelo lado oposto ao atleta e segue as cores da transmissão.
func _plate(w: float, h: float, i: int, k: float, tag: String, title: String, sub: String) -> void:
	if k <= 0.0:
		return
	_broadcast.lower(_ci, w, h, k, _package_logo(), -1 if _loc_on() else i, i == 0, I18n.t(tag), title, I18n.t(sub))


const Stands := preload("res://scripts/ui/fight2d/stands.gd")


## Quadrilátero com cor por vértice, sem triangulação.
const QUAD_IDX := [0, 1, 2, 0, 2, 3]
## Cor do recorte de luz dos refletores nos lutadores (Rig2D.rim_light).
const RIM_LIGHT := Color(0.88, 0.95, 1.0, 0.115)
var _bake_key := Vector2.ZERO
## Uma malha por fileira, com profundidade e tempo de reação próprios.
var _crowd_layers: Array[Stands] = []
var _seats_base := 0.0


func _quad(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), PackedInt32Array(QUAD_IDX), pts, cols)


## A lotação muda com o porte da noite. O APEX tem arquibancada curta.
func _bake_arena(w: float, h: float, apex: bool) -> void:
	var rows := 2 if apex else 3 + production * 2
	if not apex and production > 0:
		rows += [-1, 0, 0, 1][_quality_level]
	rows = building.rows(rows)
	if not apex and production > 0:
		# No celular em pé sobra ginásio acima da grade: mais degraus, sem vão entre as fileiras.
		rows = maxi(rows, mini(11, ceili(h / _U * 0.42)))
	if _bake_key == Vector2(w, h) and _crowd_layers.size() == rows:
		return
	_bake_key = Vector2(w, h)
	_crowd_layers.clear()
	var event_key := _ev.id if _ev != null else 0
	_seats_base = _ground - _U * _lens_height * OCT_R / (_lens_distance + OCT_R)
	for j in rows:
		var d := float(j) / (rows - 1)
		# A primeira fileira acompanha a altura da plataforma no enquadramento alto.
		var apron := _ground - _U * _lens_height * OCT_R / (_lens_distance + OCT_R)
		var y := lerpf(h * (0.21 if apex or production == 0 else -0.025), apron - _U * 0.87, d)
		var rad := _U * lerpf(0.17, 0.325, d)
		var row := Stands.new()
		row.build(hash([_org_key, event_key, j, "plateia"]), w + _U * 4.0, y, rad,
			lerpf(0.42, 0.95, d), _org.lerp(building.seats, 0.65), d > 0.48, false)
		_crowd_layers.append(row)


## Luzes de serviço sobre a arquibancada. Continuidade nas panorâmicas, sem sorteio por quadro.
func _rafters(w: float, y: float) -> void:
	var span := _U * 3.5
	var scroll := fposmod((-_cam * 0.21 - _yaw_s * 12.0) * _U, span)
	var start := floori((-_vo.x / _vzd - scroll) / span)
	var end := ceili(((w - _vo.x) / _vzd - scroll) / span)
	var rail := y + 0.48 * _U
	var tint := building.light.lerp(_org, 0.18)
	var alpha := 1.0 if production == 2 else 0.58
	for j in range(start, end):
		var at := Vector2(scroll + j * span, rail)
		_ci.draw_rect(Rect2(at, Vector2(span, _U * 0.145)), Color("#070B13", 0.87))
		var p := at + Vector2(_U * 0.08, _U * 0.02)
		_ci.draw_rect(Rect2(p, Vector2(span * 0.91, _U * 0.046)), Color(tint, 0.85 * alpha))
		_ci.draw_rect(Rect2(p + Vector2(0, _U * 0.066), Vector2(span * 0.91, _U * 0.032)), Color(tint, 0.55 * alpha))
		for k in 3:
			var at_lamp := at + Vector2(_U * (1.45 + 0.23 * k), -_U * 0.18)
			_ci.draw_circle(at_lamp, _U * 0.18, Color(0.33, 0.62, 0.97, 0.18 * alpha))
			_ci.draw_circle(at_lamp, _U * 0.075, Color(0.84, 0.91, 1.0, 0.92 * alpha))


## Varanda entre os setores da arquibancada grande. Luz rasante no
## corrimão, testeira em módulos e penumbra projetada sobre a fila de baixo.
func _balcony(w: float, y: float) -> void:
	var unit := _U
	var span := unit * 4.84
	var scroll := fposmod((-_cam * 0.285 - _yaw_s * 18.6) * unit, span)
	var start := floori((-_vo.x / _vzd - scroll) / span)
	var end := ceili(((w - _vo.x) / _vzd - scroll) / span)
	var p := Vector2(scroll + start * span, y)
	var band := Vector2((end - start) * span, 0)
	var drop := Vector2(0, unit * 0.65)
	var black := Color("#020409", 0.89)
	var clear := Color(black, 0.0)
	var edge := Color("#91B6DD").lerp(_org, 0.34)
	_ci.draw_rect(Rect2(p - Vector2(0, unit*0.34), band + Vector2(0, unit*0.38)), black)
	_ci.draw_line(p - drop*0.62, p + band - drop*0.62, Color(edge,0.43), unit*0.031)
	_quad(PackedVector2Array([p, p+band, p+band+drop, p+drop]), PackedColorArray([black,black,clear,clear]))
	for j in range(start,end):
		var a := Vector2(scroll + j * span, y - unit * 0.29)
		var dx := Vector2(span * 0.97, 0)
		var dy := Vector2(0, unit * 0.204)
		var c := Color(_org.lerp(Color("#173058"),0.36),0.86)
		var left := c.darkened(0.48) if j % 2 == 0 else c
		var right := c.darkened(0.48) if j % 2 != 0 else c
		_quad(PackedVector2Array([a,a+dx,a+dx+dy,a+dy]), PackedColorArray([left,right,right.darkened(0.41),left.darkened(0.41)]))
		_ci.draw_line(a, a+dx, Color(edge,0.58), unit*0.022)
		var b := a + dx * 0.5 + dy * 0.48
		_ci.draw_line(b-dx*0.095, b+dx*0.095, Color("#F4F7FB",0.5), unit*0.048)


## As treliças recuam com a câmera. Os vãos têm LEDs e travessas de aço, com a
## identidade da transmissão em telas suspensas acima das entradas.
func _league_truss(w: float, y: float) -> void:
	var span := _U * 7.9
	var origin := w * 0.5 - (_cam * 0.17 + _yaw_s * 16.5) * _U
	var start := floori((-_vo.x / _vzd - origin) / span)
	var end := ceili(((w - _vo.x) / _vzd - origin) / span)
	var beams := PackedVector2Array()
	var height := _U * 0.66
	for i in range(start, end + 1):
		var x := origin + i * span
		var from := Vector2(x - span * 0.5,y - height * 1.68)
		var to := from + Vector2(span,0)
		var tint := _light_a if _league_art == "pfl" or i % 2 == 0 else _light_b
		_ci.draw_rect(Rect2(from - Vector2(0,height), Vector2(span,height * 2)), Color("#07080D",0.79))
		for n in 12:
			var a := from.lerp(to,n / 12.0)
			var b := a + Vector2(span / 24.0,-height)
			beams.append_array(PackedVector2Array([a,b,b,b+Vector2(span/24.0,height)]))
		_ci.draw_line(from,to,Color(tint,0.76),_U * 0.078)
		_ci.draw_line(from-Vector2(0,height),to-Vector2(0,height),Color(tint,0.88),_U * 0.059)
		for side: float in [-1.0,1.0]:
			var head := Vector2(x+side*_U*2.39,from.y)
			_ci.draw_line(head,head+Vector2(side*_U*0.45,_U*1.1),Color(_light_b,0.8),0.07*_U)
			_ci.draw_line(head+Vector2(0,0.062*_U),head+Vector2(side*_U*0.45,_U*1.1),Color(_light_b,0.12),0.39*_U)
		if i % 3 != 0:
			continue
		var center := Vector2(x,from.y-height*0.41)
		var screen := Rect2(center-Vector2(1.96,0.96)*_U,Vector2(3.92,1.92)*_U)
		_ci.draw_rect(screen,Color("#090D16"))
		_ci.draw_rect(screen,Color(tint,0.87),false,0.05*_U)
		OrgMarks.draw_centered(_ci,_brand,center,1.78*_U)
	_ci.draw_multiline(beams, Color(_light_a,0.28), _U*0.036)


func _draw_arena(w: float, h: float) -> void:
	var apex := building.kind == VenueDesign.STUDIO
	_bake_arena(w, h, apex)
	# Alto e pé da grade do fundo (o painel de trás do octógono, longe da câmera).
	var fence_top := _proj(0.0, FENCE_H, OCT_R).y
	var fence_bot := _proj(0.0, SKIRT_H, OCT_R).y
	var cx := w * 0.5 - _cam * _U
	# A reação chega às fileiras em tempos diferentes. Sem balanço ou
	# disparos de câmera quando se reduz o movimento nas opções.
	var period := w + _U * 4.0
	var calm := AppSettings.reduce_motion
	var stands := audience_cue()
	var clock := stands.x
	var near_edge := minf(0.0, -_vo.x / _vzd - _U)
	var far_edge := maxf(w, (w - _vo.x) / _vzd + _U)
	var center := w * 0.5 - (_cam * 0.16 + _yaw_s * 14.0) * _U
	var cornice := fence_top + _U * (1.65 if building.low_roof() else 1.08)
	for l in _crowd_layers.size():
		if l == mini(maxi(2, _crowd_layers.size() / 3), _crowd_layers.size() - 1):
			_view()
			building.paint(_ci, near_edge, far_edge, center, cornice, _U)
		var d := float(l) / maxi(1, _crowd_layers.size() - 1)
		var off := fposmod((-_cam * lerpf(0.18, 0.44, d) - _yaw_s * lerpf(22.0, 13.5, d)) * _U, period)
		var time := clock + 1.8 * l
		# A fileira acompanha a projeção da plataforma sem refazer o público
		# a cada mudança de distância ou altura da lente.
		var apron_y := _ground - _U * _lens_height * OCT_R / (_lens_distance + OCT_R)
		var bob := (apron_y - _seats_base) * d
		if not calm:
			bob += _U * (sin(time * 1.7) * 0.018 - _shake * 0.12 - stands.y * absf(sin(time * (4.3 + d))) * 0.21)
		if l == maxi(3, _crowd_layers.size() / 2) and production == 2 and not apex:
			_view()
			var apron := _ground - _U * _lens_height * OCT_R / (_lens_distance + OCT_R)
			_balcony(w, lerpf(-0.025 * h, apron - _U * 0.87, 0.416))
		# Depois de abrir o plano podem caber trechos de três cópias da fileira.
		var first := floori((-_vo.x / _vzd - off) / period)
		var last := ceili(((w - _vo.x) / _vzd - off) / period)
		for k in range(first, last):
			var dx := off + period * k
			_view(Vector2(dx, bob))
			var x0 := -_vo.x / _vzd - dx
			_crowd_layers[l].draw(_ci, time, stands.y, not calm and production > 0, x0, x0 + w / _vzd)
	_view()
	# Névoa do ginásio por cima da torcida e os fachos dos refletores. Junto da grade do fundo a luz
	# que vaza do octógono acende a primeira fila (as silhuetas aparecem contra ela).
	# Inclui as duas margens do plano geral e as extremidades da panorâmica.
	var left := minf(0.0, -_vo.x / _vzd - _U)
	var right := maxf(w, (w - _vo.x) / _vzd + _U)
	_ci.draw_rect(Rect2(left, -h, right-left, h), Color(0.02, 0.03, 0.05, 0.75))
	_quad(PackedVector2Array([Vector2(left, 0), Vector2(right, 0), Vector2(right, fence_top), Vector2(left, fence_top)]),
		PackedColorArray([Color(0.02, 0.03, 0.05, 0.46), Color(0.02, 0.03, 0.05, 0.46), Color(0.1, 0.12, 0.18, 0.0), Color(0.1, 0.12, 0.18, 0.0)]))
	var spill := Color(0.93, 0.83, 0.66, 0.09)
	var spill0 := Color(1.0, 0.86, 0.66, 0.0)
	var sp_top := fence_bot - (fence_bot - fence_top) * 0.55
	_quad(PackedVector2Array([Vector2(left, sp_top), Vector2(right, sp_top), Vector2(right, fence_bot), Vector2(left, fence_bot)]), PackedColorArray([spill0, spill0, spill, spill]))
	# A bateria acompanha a linha da grade. O trilho recua um pouco mais que o público.
	var truss_y := maxf(-h * 0.18, fence_top - _U * 1.28)
	if production > 0 and not apex:
		if _league_art != "":
			_league_truss(w, truss_y)
		else:
			_rafters(w, truss_y)
	# Fachos dos refletores na fumaça do ginásio: um cone largo e fraco e um miolo mais estreito.
	var beam_c := PackedColorArray([Color(0.74, 0.85, 1.0, 0.075), Color(0.74, 0.85, 1.0, 0.075), Color(1.0, 0.95, 0.84, 0.0), Color(1.0, 0.95, 0.84, 0.0)])
	var core_c := PackedColorArray([Color(0.89, 0.96, 1.0, 0.044), Color(0.89, 0.96, 1.0, 0.044), Color(1.0, 0.97, 0.9, 0.015), Color(1.0, 0.97, 0.9, 0.015)])
	var lamps: int = 3 if apex else [2, 3, 5][production]
	for i in lamps:
		var lx := w * 0.5 + (float(i) - float(lamps - 1) * 0.5) * _U * 4.6 - _cam * _U * 0.12
		var spread := _U * (3.4 + 0.6 * absf(float(i) - float(lamps - 1) * 0.5))
		var tx := cx + (float(i) - float(lamps - 1) * 0.5) * _U * 2.2
		_quad(PackedVector2Array([Vector2(lx - _U * 0.2, truss_y), Vector2(lx + _U * 0.2, truss_y), Vector2(tx + spread, _ground), Vector2(tx - spread, _ground)]), beam_c)
		_quad(PackedVector2Array([Vector2(lx - _U * 0.08, truss_y), Vector2(lx + _U * 0.08, truss_y), Vector2(tx + spread * 0.4, _ground), Vector2(tx - spread * 0.4, _ground)]), core_c)
	# Onde a luz encontra a fumaça, logo acima da grade, o ar acende um pouco.
	var haze := Color(0.59, 0.71, 0.86, 0.09)
	var haze0 := Color(haze, 0.0)
	_quad(PackedVector2Array([Vector2(left, fence_top - _U * 2.6), Vector2(right, fence_top - _U * 2.6), Vector2(right, fence_top), Vector2(left, fence_top)]), PackedColorArray([haze0, haze0, haze, haze]))
	_quad(PackedVector2Array([Vector2(left, fence_top), Vector2(right, fence_top), Vector2(right, fence_top + _U * 2.0), Vector2(left, fence_top + _U * 2.0)]), PackedColorArray([haze, haze, haze0, haze0]))
	_ci.draw_rect(Rect2(left, truss_y - _U * 0.22, right-left, _U * 0.2), Color("#0B0C10"))
	for i in lamps:
		var lx2 := w * 0.5 + (float(i) - float(lamps - 1) * 0.5) * _U * 4.6 - _cam * _U * 0.12
		_ci.draw_rect(Rect2(lx2 - _U * 0.32, truss_y - _U * 0.1, _U * 0.64, _U * 0.3), Color("#16181E"))
		var lamp := Vector2(lx2, truss_y + _U * 0.18)
		var cool := Color("#BDDFFF") if i % 2 == 0 else Color("#FFF3DD")
		if _league_art != "":
			cool = _light_a if i % 2 == 0 else _light_b
		_ci.draw_circle(lamp, _U * 0.97, Color(cool, 0.042))
		_ci.draw_circle(lamp, _U * 0.59, Color(cool, 0.1))
		_ci.draw_circle(lamp, _U * 0.36, Color(cool, 0.22))
		var bar := Vector2(_U * 1.22, 0)
		_ci.draw_line(lamp-bar, lamp+bar, Color(cool,0.19), _U*0.035)
		for j in 3:
			var bulb := lamp + Vector2((j-1)*_U*0.205,0)
			_ci.draw_circle(bulb, _U * 0.134, Color(cool,0.53))
			_ci.draw_circle(bulb, _U * 0.09, Color.WHITE)
	if production > 0:
		_ringside_lights(w, left, right, fence_top, fence_bot)
	# 1.52.0: o octógono em perspectiva (lona, faixa da borda, grade com tela de losangos, postes
	# acolchoados e rodapé com placas), na mesma câmera em que os lutadores pisam.
	if ring:
		_draw_ring_back(w, h)
	else:
		_draw_canvas(w, h)
		_draw_cage_back(w, h)


## A seleção é estável entre a luta ao vivo e o replay. Sem sorteio
## da carreira e sem mudar as cores dos dois cantos dos atletas.
func _venue_colors(ident: Dictionary) -> void:
	var key := String(ident.get("league", ident.get("key", "")))
	var base: Color = ident.get("c1", Color("#C8102E"))
	var trim: Color = ident.get("c2", Color("#F0DEC3"))
	var stage := String(ident.get("stage", "ranked"))
	_rope_shades.clear()
	_belt_night = boxing and stage in ["title", "mandatory"]
	_apron_pattern = posmod(hash([key, ident.get("logo", ""), stage]), 3)
	_light_a = base.lightened(0.36)
	_light_b = trim.lightened(0.41) if trim.get_luminance() > 0.24 else Color("#A8D5FF")
	_mat_face = Color("#E5E8ED").lerp(base, 0.091)
	_mat_edge = Color("#657889").lerp(base, 0.39)
	_paint_accent = trim if trim.get_luminance() > 0.30 else Color("#E9EFFA")
	_pad_leather = Color("#141D2A").lerp(base,0.46)
	_rope_ink = PackedColorArray([base,Color("#F5F6EF"),base,Color("#F5F6EF")])
	if boxing:
		_mat_face = Color("#336DB0")
		_mat_edge = Color("#10284A")
		_light_a = Color("#7AB9FD")
		_light_b = Color("#FF9B8B")
		_paint_accent = Color("#E9D5A3")
		_rope_ink = PackedColorArray(ROPE_INK)
		if _belt_night:
			_mat_face = Color("#304563")
			_mat_edge = Color("#0A1222")
			_light_a = Color("#FFDA8E")
			_light_b = Color("#F7E6C8")
			_paint_accent = Color("#F4C368")
			_rope_ink = PackedColorArray([Color("#C9A25C"), Color("#1E293B"), Color("#F4F1E9"), Color("#DFAF5A")])
		elif stage == "eliminator":
			_mat_face = Color("#366D74")
			_mat_edge = Color("#0D3446")
			_light_a = Color("#74EBD4")
			_light_b = Color("#98D5F5")
			_paint_accent = Color("#74EBD4")
			_rope_ink = PackedColorArray([Color("#1A8591"),Color("#EAEEE8"),Color("#267C8A"),Color("#F5F9EF")])
		elif stage == "comeback":
			_mat_face = Color("#74405A")
			_mat_edge = Color("#391329")
			_light_a = Color("#FD826A")
			_light_b = Color("#AABBDC")
			_paint_accent = Color("#FFE3C0")
			_rope_ink = PackedColorArray([Color("#891833"),Color("#DDE1E6"),Color("#B12C46"),Color("#F2EEE8")])
	elif _league_art == "pfl":
		_mat_face = Color("#F1F5FA")
		_mat_edge = Color("#7388A5")
		_light_a = Color("#217BFF")
		_light_b = Color("#FF2342")
		_paint_accent = Color("#BCCBFA")
		_pad_leather = Color("#080D1A")
	elif _league_art == "one":
		_mat_face = Color("#F7F3EA")
		_mat_edge = Color("#939593")
		_light_a = Color("#F9B23E")
		_light_b = Color("#99DFFF")
		_paint_accent = Color("#E2AE59")
		_pad_leather = Color("#101113")
		_rope_ink = PackedColorArray([Color("#161719"),Color("#EFECE7"),Color("#141619"),Color("#18191B")])
	elif key in ["lgc","ufc",""]:
		_mat_face = Color("#B6D1E3")
		_mat_edge = Color("#6B849B")
		_light_a = Color("#B7DAFD")
	elif key in ["UEFA", "CONCACAF","vfl"]:
		_mat_face = Color("#C8DDF1")
		_light_a = Color("#4B9CFF")
	elif key == "CONMEBOL":
		_mat_face = Color("#CCE1D9")
		_light_a = Color("#49E19D")
	elif key in ["AFC","CAF"]:
		_mat_face = Color("#F5E3CB")
		_mat_edge = Color("#9A6254")
		_light_a = Color("#FF894E")
	elif key in ["dwcs","rival"]:
		_mat_face = Color("#E1D6BC")
		_light_a = Color("#EDC364")


func _rope_y(i: int) -> float:
	return 1.74 + 1.27 * i if boxed() else 1.5 + 1.45 * i


## As baterias de luz ficam atrás da grade. O movimento relativo
## acompanha as fileiras distantes, sem piscar nas panorâmicas.
func _ringside_lights(w: float, left: float, right: float, top: float, bottom: float) -> void:
	var rim := Color("#040912", 0.51 if boxed() else 0.25)
	var foot := Color("#061021", 0.58 if boxed() else 0.33)
	var y := minf(top, 0.0) - _U
	_quad(PackedVector2Array([Vector2(left,y),Vector2(right,y),Vector2(right,bottom),Vector2(left,bottom)]),
		PackedColorArray([rim,rim,foot,foot]))
	var horizon := lerpf(top, bottom, 0.208)
	var span := 5.72 * _U
	var offset := w * 0.5 - _U * (0.28 * _cam + 18.1 * _yaw_s)
	var start := floori((left - offset) / span)
	var end := ceili((right - offset) / span)
	var glow := Vector2.RIGHT * _U
	var up := Vector2.UP * _U
	var power := 0.62 if production == 1 else 1.0
	var blue := _light_a
	var bronze := _light_b
	# Painel de LED diante da arquibancada. Os grafismos são
	# desenhados juntos, atrás das cordas e da tela de proteção.
	var deck_y := lerpf(top, bottom, 0.94 if ring else 0.827)
	var panel := Vector2.UP * (0.223 * _U)
	var band := Color("#070D19").lerp(blue, 0.23)
	var seam := band.darkened(0.45)
	var head := Vector2(left,deck_y)
	var tail := Vector2(right,deck_y)
	_quad(PackedVector2Array([head+panel,tail+panel,tail-panel,head-panel]), PackedColorArray([band,band,seam,seam]))
	_ci.draw_line(head+panel,tail+panel,Color(blue,0.72),maxf(1.0,_U*0.043))
	_ci.draw_line(head-panel,tail-panel,Color("#020711"),maxf(1.0,_U*0.092))
	var strokes := PackedVector2Array()
	for i in range(start, end):
		var lamp := Vector2(offset + span * (i + 0.5), horizon)
		var tint := blue if i % 2 == 0 else bronze
		var board := Vector2(lamp.x, deck_y)
		_light_spot(board, glow * 3.04, up * 0.83, Color(tint,0.24 * power))
		for j in 3:
			var mark := board + glow * (j-1) * 0.248
			if _apron_pattern == 0:
				var tip := mark + glow * 0.124
				strokes.append_array(PackedVector2Array([mark+panel*0.62,tip,tip,mark-panel*0.62]))
			else:
				var tilt := glow * (0.103 if _apron_pattern == 1 else 0.0)
				strokes.append(mark + panel * 0.59 + tilt)
				strokes.append(mark - panel * 0.59 - tilt)
		# Barra de alumínio, dois conjuntos de LED e luz derramada
		# sobre a torcida. A difusão passa pelo foco do fundo.
		_ci.draw_line(lamp - glow * 1.02, lamp + glow * 1.02, Color("#070C15"), 0.227 * _U)
		for side: float in [-1.0,1.0]:
			var src := lamp + glow * (side * 0.68)
			_light_spot(src, glow * 2.57, up * 1.39, Color(tint,0.24 * power))
			_light_spot(src, glow * 1.12, up * 0.24, Color(tint,0.92 * power))
			_light_spot(src, glow * 0.27, up * 0.165, Color(Color.WHITE,power))
		_light_spot(lamp, glow * 2.61, up * 0.04, Color(tint,0.83 * power))
		var rear := lamp - up * 1.08 - glow * 1.42
		for k in 4:
			var src := rear + glow * (0.37 * k)
			_light_spot(src, glow * 0.12, up * 0.11, Color(tint,0.83 * power))
	if not strokes.is_empty():
		_ci.draw_multiline(strokes,Color(_paint_accent,0.58 * power),0.096*_U)
	_emit_spots()


## O avental vai até a mesa lateral dos oficiais. Lona, costura,
## painéis de controle e monitores recuam para a mesma fuga do piso.
func _ringside_deck(w: float, h: float) -> void:
	var deck := _ground - _U * _lens_height * (OCT_R + 1.5) / (_lens_distance + OCT_R + 1.5)
	_quad(PackedVector2Array([Vector2(-w, deck), Vector2(w * 2.0, deck), Vector2(w * 2.0, h * 2.0), Vector2(-w, h * 2.0)]),
		PackedColorArray([Color("#14202F"), Color("#14202F"), Color("#04060D"), Color("#04060D")]))
	var radius := OCT_R + 1.24
	var blue := Color("#9DD9FF")
	for sg: float in [-1.0, 1.0]:
		var edge := _proj(sg * OCT_R, 0.0, 0.0)
		var screen := edge.x * _vzd + _vo.x
		if (sg > 0.0 and screen > w + _U * 3.0) or (sg < 0.0 and screen < -_U * 3.0):
			continue
		var run := OCT_R if ring else _oct_v(0).y
		var a := _proj(radius * sg, 0.0, run)
		var b := _proj(radius * sg, 0.0, -6.5)
		var c := _proj(sg * OCT_R, 0.0, -6.5)
		var d := _proj(sg * OCT_R, 0.0, run)
		_quad(PackedVector2Array([a,b,c,d]), PackedColorArray([Color("#253045"),Color("#48546A"),Color("#101824"),Color("#0E1322")]))
		_ci.draw_line(a, b, Color("#93AECE",0.46), _U * 0.028)
		_ci.draw_line(a.lerp(d,0.75), b.lerp(c,0.75), Color("#090D13",0.79), _U * 0.09)
		if production == 0:
			continue
		# Mesa abaixo do tablado. Feixe de luz fria no tampo,
		# ferragens pretas e sinal de retorno nas telas inclinadas.
		for k in 5:
			var z := run - 0.55 - 3.27 * k
			if z < -5.3:
				break
			var x := sg * (radius + 0.61)
			var p := _proj(x, -0.39, z)
			var q := _proj(x, -0.39, z - 3.22)
			var u := _proj(x + sg * 2.4, -0.39, z)
			var v := _proj(x + sg * 2.4, -0.39, z - 3.22)
			_quad(PackedVector2Array([p,q,v,u]), PackedColorArray([Color("#23344F"), Color("#151C2B"), Color("#080A13"), Color("#33435B")]))
			_ci.draw_line(p, q, Color(blue,0.6), _U * 0.032)
			var t := _proj(x + sg * 0.6, 0.44, z - 0.77)
			var r := _proj(x + sg * 0.6, 0.44, z - 2.19)
			var frame := PackedVector2Array([t, r, q.lerp(v,0.38), p.lerp(u,0.38)])
			_quad(frame, PackedColorArray([Color("#426487"),Color("#7995BE"),Color("#151C2B"),Color("#1C3C6A")]))
			frame.append(t)
			_ci.draw_polyline(frame, Color("#05070D"), _U * 0.073)
			_ci.draw_line(t, r, Color(blue,0.83), _U * 0.032)
			_light_spot(t.lerp(r,0.5), Vector2.RIGHT * _U, Vector2.DOWN * _U * 0.44, Color(blue,0.26))
	_emit_spots()


# --- Octógono em perspectiva (1.52.0) --------------------------------------------------------
# A lente fica a _lens_distance U da linha onde eles lutam (z = 0, o meio do octógono), na altura _lens_height
# acima da lona. x é a mesma posição dos lutadores; z cresce para o fundo; y é a altura. A linha
# do chão (z = 0, y = 0) cai em `_ground`, como antes, e a câmera anda junto (`_cam`).

const CAM_D := 34.0
var _lens_distance := CAM_D
var _lens_focus := 0.0
const EYE_H := 10.35
var _lens_height := EYE_H
## Apótema do octógono (do centro até a grade lateral) e altura da grade, em U.
const OCT_R := ARENA + 0.4
const FENCE_H := 7.16
const SKIRT_H := 0.78
const LINK_PITCH := 0.451
const LINK_ROWS := 14.0


## Ponto do mundo (x ao longo da luta, altura y, profundidade z) no quadro do palco.
func _proj(x: float, y: float, z: float) -> Vector2:
	var depth := z * _yaw_c + x * _yaw_s
	var side := x * _yaw_c - z * _yaw_s
	var s := _lens_distance / (_lens_distance + depth)
	return Vector2(size.x * 0.5 + (side - _cam) * _U * s, _ground - _lens_height * _U + (_lens_height - y) * _U * s)


## Vértice k do octógono no plano da lona (x, z).
static func _oct_v(k: int, r: float = OCT_R) -> Vector2:
	var a := deg_to_rad(22.5 + 45.0 * float(posmod(k, 8)))
	return Vector2(cos(a), sin(a)) * (r / cos(deg_to_rad(22.5)))


## A borda circular é projetada na mesma superfície da luta. Uma tabela guarda a
## malha local da lona, sem reutilizar os vértices ou índices do octógono.
const CIRCLE_SEGMENTS := 48
static var _arc_edges := PackedVector2Array()
static var _arc_indices := PackedInt32Array()


func _ring_arc(a: float, b: float, ca: Color, cb: Color) -> void:
	if _arc_edges.is_empty():
		for i in CIRCLE_SEGMENTS:
			var j := (i + 1) % CIRCLE_SEGMENTS
			_arc_indices.append_array([i,j,i+CIRCLE_SEGMENTS,j,j+CIRCLE_SEGMENTS,i+CIRCLE_SEGMENTS])
			_arc_edges.append(Vector2.from_angle(TAU * i / CIRCLE_SEGMENTS) * OCT_R)
	var poly := PackedVector2Array()
	var colors := PackedColorArray()
	poly.resize(CIRCLE_SEGMENTS * 2)
	colors.resize(poly.size())
	for i in CIRCLE_SEGMENTS:
		var p := _arc_edges[i]
		poly[i] = _proj(p.x * a, 0, p.y * a)
		poly[i+CIRCLE_SEGMENTS] = _proj(p.x * b, 0, p.y * b)
		colors[i] = ca
		colors[i+CIRCLE_SEGMENTS] = cb
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), _arc_indices, poly, colors)


## Anel do octógono entre as escalas a e b (frações do apótema), com cor por vértice (degradê).
func _oct_ring(a: float, b: float, ca: Color, cb: Color) -> void:
	if _circle:
		_ring_arc(a, b, ca, cb)
		return
	# Todo o anel num único lote. Só a projeção varia entre quadros.
	var key := Vector2(a, b)
	if not _annuli.has(key):
		var outline := PackedVector2Array()
		for radius: float in [a, b]:
			for i in 8:
				outline.append(_oct_v(i, OCT_R * radius))
		_annuli[key] = outline
	var pts: PackedVector2Array = _annuli[key].duplicate()
	var colors := PackedColorArray()
	colors.resize(16)
	colors.fill(ca)
	for i in 16:
		pts[i] = _proj(pts[i].x, 0.0, pts[i].y)
		if i >= 8:
			colors[i] = cb
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), RING_IDX, pts, colors)
	if absf(b - a) < 0.05 and ca.a > 0.0:
		_soft_ring(pts, ca, cb)


## O celular desenha o 2D sem MSAA. Cada filete pintado ganha uma franja de um pixel dos dois
## lados, que some no tecido, e as linhas compridas da lona deixam de virar escada.
func _soft_ring(ring_pts: PackedVector2Array, inner: Color, outer: Color) -> void:
	var fringe := PackedVector2Array()
	var tones := PackedColorArray()
	var idx := PackedInt32Array()
	fringe.resize(32)
	tones.resize(32)
	var px := 1.1 / _vzd
	for i in 8:
		var out := (ring_pts[i + 8] - ring_pts[i]).normalized() * px
		fringe[i] = ring_pts[i] - out
		fringe[i + 8] = ring_pts[i]
		fringe[i + 16] = ring_pts[i + 8]
		fringe[i + 24] = ring_pts[i + 8] + out
		tones[i] = Color(inner, 0.0)
		tones[i + 8] = inner
		tones[i + 16] = outer
		tones[i + 24] = Color(outer, 0.0)
		var j := (i + 1) % 8
		for band: int in [0, 16]:
			idx.append_array([band + i, band + j, band + i + 8, band + j, band + j + 8, band + i + 8])
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), idx, fringe, tones)


## Lona: o chão escuro do ginásio, o octógono claro com a luz forte no meio, a faixa escura junto
## da grade com o filete na cor da casa, as marcas pintadas e o logo no centro.
func _canvas_surface() -> void:
	# Marcas fixas sobre o tecido e vinco na região em que a lona é
	# tracionada. A lente projeta a textura junto com a pintura.
	if _floor_wear.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = hash([_org_key, "lona", _ev.id if _ev != null else 0])
		for i in 78:
			var center := Vector2.RIGHT.rotated(r.randf() * TAU) * r.randf_range(2.8, 12.4)
			var axis := center.normalized().rotated(r.randf_range(-1.2, 1.2)) * r.randf_range(0.10, 0.50)
			_floor_wear.append(center - axis)
			_floor_wear.append(center + axis)
		# Trama curta da lona, gerada uma vez: lê como tecido sem custo por quadro além do traço.
		for i in 24:
			var at := Vector2(r.randf_range(-6.5, 6.5), r.randf_range(-5.5, 7.5))
			var stitch := Vector2.from_angle(r.randf_range(0.0, PI)) * r.randf_range(0.16, 0.42)
			_floor_wear.append(at - stitch)
			_floor_wear.append(at + stitch)
		for corner in 8:
			var v := _oct_v(corner)
			var next := _oct_v(corner + 1)
			for i in 9:
				var rim := v.lerp(next, (i + 0.5) / 9.0) * 0.873
				if _circle:
					rim = rim.normalized() * OCT_R * 0.873
				_floor_wear.append(rim)
				_floor_wear.append(rim * r.randf_range(0.88, 0.976))
	_mat_segments.resize(_floor_wear.size())
	var offset := Vector2(size.x * 0.5, _ground - _lens_height * _U)
	for i in _floor_wear.size():
		var p := _floor_wear[i]
		var zoom := _lens_distance * _U / (_lens_distance + p.y * _yaw_c + p.x * _yaw_s)
		_mat_segments[i] = offset + Vector2(p.x * _yaw_c - p.y * _yaw_s - _cam, _lens_height) * zoom
	_ci.draw_multiline(_mat_segments, Color(0.15, 0.20, 0.28, 0.079), 1.0)
	# Linhas de tensão só no perímetro. O miolo fica limpo para os pés.
	_oct_ring(0.785, 0.86, Color(0.04, 0.08, 0.13, 0.0), Color(0.04, 0.08, 0.13, 0.24))
	_oct_ring(0.942, 1.0, Color(0.01, 0.02, 0.03, 0.0), Color(0.01, 0.02, 0.03, 0.95))


## Lona octogonal. As duas linhas e os encontros de tinta ficam no mesmo
## plano dos pés. Guardamos a malha na unidade da luta, sem gravar pixels
## de uma câmera específica ou acrescentar uma textura no celular.
var _ink_corners := PackedVector2Array()
var _ink_pixels := PackedVector2Array()
var _ink_colors := PackedColorArray()
var _ink_indices := PackedInt32Array()
var _ink_radius := 0.0
var _ink_color := Color.TRANSPARENT


func _paint_corners(radius: float, half_width: float, end: float, solid: float, ink: Color) -> void:
	# Duas pernas simétricas por vértice, com um único encontro em meia
	# esquadria. A cor some aos poucos nas pontas e na borda do traço.
	var along := [end, solid, 0.0, solid, end]
	var across := [-1.0, -0.74, 0.74, 1.0]
	for i in 8:
		for step in 5:
			var next := i - 1 if step < 2 else i + 1
			for band in 4:
				var r := radius + half_width * float(across[band])
				var vertex := _oct_v(i, r).lerp(_oct_v(next, r), float(along[step]))
				var faded := step == 0 or step == 4 or band == 0 or band == 3
				var n := _ink_corners.size()
				_ink_corners.append(vertex)
				_ink_colors.append(Color(ink, 0.0) if faded else ink)
				if step < 4 and band < 3:
					_ink_indices.append_array([n, n + 1, n + 4, n + 4, n + 1, n + 5])


func _canvas_tracks() -> void:
	# O tamanho do selo varia entre as casas. Deixe folga para o nome
	# na base e para o desenho horizontal das ligas com arte própria.
	var seal := 0.284
	if _mark != null:
		seal = 0.326
		var wash := Color("#161E29", 0.21)
		_oct_ring(0.001, seal, wash, wash)
	elif _league_art != "":
		seal = 0.354
	var line := Color("#16253B", 0.66)
	var trim := Color("#16253B", 0.52)
	_oct_ring(seal - 0.003, seal + 0.003, line, line)
	var second := seal + 0.195 / OCT_R
	_oct_ring(second - 0.0015, second + 0.0015, trim, trim)
	if _ink_radius != seal or _ink_color != _org:
		_ink_radius = seal
		_ink_color = _org
		_ink_corners.clear()
		_ink_colors.clear()
		_ink_indices.clear()
		var ink := _org.lerp(Color("#16253B"), 0.26)
		_paint_corners(seal * OCT_R, 0.132, 0.19, 0.075, Color(ink, 0.86))
		_paint_corners(OCT_R - 4.81, 0.108, 0.20, 0.04, Color(ink, 0.69))
		_ink_pixels.resize(_ink_corners.size())
	for i in _ink_corners.size():
		var v := _ink_corners[i]
		_ink_pixels[i] = _proj(v.x, 0.0, v.y)
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), _ink_indices, _ink_pixels, _ink_colors)


func _draw_canvas(w: float, h: float) -> void:
	var rid := _ci.get_canvas_item()
	# Chão do ginásio e o avental do octógono (fora da grade, na penumbra).
	_ringside_deck(w,h)
	# Lona: miolo claro e frio, bordas cinzentas (a luz dos refletores cai no centro).
	var c_mid := _mat_face if production > 0 else Color("#C4C7C4")
	var c_in := _mat_face.lerp(_mat_edge, 0.284) if production > 0 else Color("#A7B0B2")
	var c_out := _mat_edge if production > 0 else Color("#818786")
	var ctr := _proj(0.0, 0.0, 0.0)
	var fan := PackedVector2Array([ctr])
	var fan_c := PackedColorArray([c_mid])
	var idx := PackedInt32Array()
	for k in 8:
		var v := _oct_v(k, OCT_R * 0.42)
		fan.append(_proj(v.x, 0.0, v.y))
		fan_c.append(c_in)
	for k in 8:
		idx.append_array([0, 1 + k, 1 + (k + 1) % 8])
	RenderingServer.canvas_item_add_triangle_array(rid, idx, fan, fan_c)
	_oct_ring(0.42, 0.86, c_in, c_out)
	# Faixa da borda (escura), o filete na cor da casa e o arremate junto da grade.
	_oct_ring(0.86, 0.875, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.7))
	_oct_ring(0.875, 0.895, Color(_org, 0.95), Color(_org, 0.95))
	_oct_ring(0.895, 1.0, _pad_leather.darkened(0.26), Color("#141519"))
	# Logo da liga pintado na faixa escura, diante de cada painel do fundo (deitado na perspectiva),
	# e as marcas grandes na lona da frente, dos dois lados do centro.
	if not _circle:
		_canvas_tracks()
	_canvas_marks()
	if production > 0 and _league_art == "":
		_canvas_print()
	_canvas_front_logos()
	# Poça de luz dos refletores em cima da lona (anéis sobrepostos, fraquinhos).
	var ec := _proj(0.0, 0.0, 0.0)
	var sq := _lens_height / _lens_distance
	_view(ec, Vector2(1.0, sq))
	for k in 5:
		_ci.draw_circle(Vector2.ZERO, _U * (11.0 - float(k) * 1.9), Color(1.0, 0.96, 0.88, 0.032))
	_view()
	var ec2 := ec + Vector2(0, _U * 0.15)
	if _mark != null:
		if _circle:
			var wash := Color("#161E29", 0.21)
			var border := Color("#0F141D", 0.58)
			var white := Color("#F8F7F2", 0.84)
			_oct_ring(0.001, 0.326, wash, wash)
			_oct_ring(0.293, 0.302, white, white)
			_oct_ring(0.326, 0.332, border, border)
		_ink_plane(Vector2(0,0.14), Vector2.RIGHT, 1.91)
		OrgMarks.draw_centered(_ci, _mark, Vector2.ZERO, minf(_U * 2.9, _U * 7.4 / OrgMarks.aspect(_mark)), Color(1,1,1,0.89))
		_view()
	else:
		_draw_mat_seal(ec2)
	_canvas_surface()
	# Marcas dos cantos (vermelho à esquerda, azul à direita), pintadas na faixa junto dos postes.
	for side in 2:
		var kv := 3 if side == 0 else 0
		var col := UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE
		if _circle:
			var p := Vector2.from_angle(deg_to_rad(15.0 if side == 1 else 165.0)) * OCT_R
			var pa := p.rotated(0.074) * 0.9
			var pb := p.rotated(-0.074) * 0.9
			_ci.draw_colored_polygon(PackedVector2Array([_proj(pa.x,0,pa.y),_proj(pb.x,0,pb.y),_proj(p.x,0,p.y)]),col)
			continue
		var v0 := _oct_v(kv, OCT_R * 0.9)
		var va := _oct_v(kv - 1, OCT_R * 0.9).lerp(v0, 0.86) if side == 1 else _oct_v(kv + 1, OCT_R * 0.9).lerp(v0, 0.86)
		var vb := _oct_v(kv + 1, OCT_R * 0.9).lerp(v0, 0.86) if side == 1 else _oct_v(kv - 1, OCT_R * 0.9).lerp(v0, 0.86)
		var vo := _oct_v(kv, OCT_R * 0.995)
		_ci.draw_colored_polygon(PackedVector2Array([_proj(va.x, 0.0, va.y), _proj(v0.x, 0.0, v0.y), _proj(vb.x, 0.0, vb.y), _proj(vo.x, 0.0, vo.y)]), Color(col, 0.85))


## Tangentes locais no plano da lona. A pintura gira com o piso, inclusive
## nas diagonais e junto da grade, onde a profundidade varia mais depressa.
func _ink_plane(at: Vector2, along: Vector2, stretch: float) -> void:
	var u := along * 0.5
	var v := u.orthogonal()
	var dx := _proj(at.x + u.x, 0, at.y + u.y) - _proj(at.x - u.x, 0, at.y - u.y)
	var dy := _proj(at.x + v.x, 0, at.y + v.y) - _proj(at.x - v.x, 0, at.y - v.y)
	var center := _proj(at.x, 0, at.y)
	_ci.draw_set_transform_matrix(Transform2D(dx * _vzd / _U, dy * _vzd * stretch / _U, _vo + center * _vzd))


## As siglas internas dos continentes nunca são os nomes impressos na arena.
func _house_word() -> String:
	return OrgEmblems.word(_org_key) if _emblem() else logo.to_upper()


func _canvas_print() -> void:
	var font := UfcTv.heavy()
	var fs := maxi(16, roundi(_U * 0.92))
	var title := "CAGEPULSE BOXE" if boxed() else (_print_word if _print_word != "" else "CAGEPULSE MMA")
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := Color("#DCE9FB", 0.74) if boxed() else Color("#132139", 0.72)
	_ink_plane(Vector2(0, 9.25), Vector2.RIGHT, 1.55)
	_ci.draw_string(font, Vector2(-0.5 * width, fs * 0.32), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	_view()
	var label := _house_word()
	var face := OrgEmblems.font(_org_key) if _emblem() else font
	var type_size := _fit(face, label, int(_U * 1.47), _U * 4.72)
	var ww := face.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size).x
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var x := (3.89 + 0.47 * i) * side
			var mark := PackedVector2Array([_proj(x, 0, 9.81), _proj(x + side * 0.32, 0, 9.81),
				_proj(x + side * 0.63, 0, 8.69), _proj(x + side * 0.31, 0, 8.69)])
			_ci.draw_colored_polygon(mark, Color(_org.darkened(0.16), 0.73) if i == 0 else ink)
		# Faixa chanfrada junto ao corner, fora da área de contato.
		var along := Vector2(1.0, -side).normalized()
		var spot := Vector2(side * 8.44, 7.14)
		_ink_plane(spot, along, 1.0)
		var panel := Color("#111E2E").lerp(_org.darkened(0.46), 0.38)
		_ci.draw_colored_polygon(PackedVector2Array([Vector2(-2.66,-1)*_U, Vector2(3.0,-1)*_U, Vector2(2.66,1)*_U, Vector2(-3.0,1)*_U]), Color(panel, 0.91))
		_ci.draw_line(Vector2(-2.72,0.87)*_U, Vector2(2.48,0.87)*_U, Color(_org.lightened(0.12),0.91), _U*0.12)
		_ci.draw_string(face, Vector2(-ww*0.5, type_size*0.32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, Color("#F1F0E9",0.93))
		_view()
		if production == 2:
			# Patrocínios diferentes em cada lateral. A tinta escura absorve
			# parte da luz do tecido e não compete com os pés.
			_ink_plane(Vector2(side * (7.58 if _ufc() else 6.53), 1.64), Vector2(1.0, -side * 0.33).normalized(), 1.42)
			_sign(_ads[0] if side < 0.0 else _ads[2], _U * 1.33, _U * 4.34, Color("#132037", 0.68), 0 if side < 0.0 else 2)
			_view()


## Marca da casa repetida na faixa escura da lona, na frente dos painéis do fundo.
func _canvas_marks() -> void:
	var mark := _tv_mark()
	if mark == null:
		mark = GameEmblem.texture(96, true)
	for k: int in [0, 1, 2]:
		var a := _oct_v(k, OCT_R * 0.933)
		var b := _oct_v(k + 1, OCT_R * 0.933)
		var m := (a + b) * 0.5
		var p := _proj(m.x, 0.0, m.y)
		if p.x < -_U * 4.0 or p.x > size.x + _U * 4.0:
			continue
		_ink_plane(m, (a - b).normalized(), 1.28)
		OrgMarks.draw_centered(_ci, mark, Vector2.ZERO, minf(_U * 0.72, _U * 4.0 / OrgMarks.aspect(mark)), Color(1, 1, 1, 0.66))
		_view()


## Repetição à frente da lona, mais visível nos planos abertos.
func _canvas_front_logos() -> void:
	var mark := _tv_mark()
	for sg: float in [-1.0, 1.0]:
		var spot := Vector2(sg * 9.8, -3.1)
		var p := _proj(spot.x, 0.0, spot.y)
		if p.x < -_U * 6.0 or p.x > size.x + _U * 6.0:
			continue
		_ink_plane(spot, Vector2(1.0, sg * 0.42).normalized(), 1.72)
		if mark != null:
			OrgMarks.draw_centered(_ci, mark, Vector2.ZERO, minf(_U * 2.3, _U * 5.0 / OrgMarks.aspect(mark)), Color("#122039", 0.56))
		else:
			_sign(_ads[0] if sg < 0.0 else _ads[2], _U * 1.18, _U * 4.8, Color("#18293c", 0.53), 0 if sg < 0.0 else 2)
		_view()


## Grade do fundo: os painéis que ficam atrás da luta (o do fundo, os dois diagonais e a metade de
## trás dos laterais), do mais longe para o mais perto, e os postes acolchoados.
func _draw_cage_back(w: float, h: float) -> void:
	if _circle:
		# Doze trechos com postes compartilhados a cada dois painéis.
		# Os dois painéis das pontas cedem no mesmo plano do contato.
		for k: int in [5,6,4,7,3,8,2,9,1,10,0,11]:
			var a := Vector2.from_angle(PI * k / 12.0) * OCT_R if k > 0 else Vector2(OCT_R,0)
			var b := Vector2.from_angle(PI * (k + 1) / 12.0) * OCT_R if k < 11 else Vector2(-OCT_R,0)
			_draw_panel(a, b, w, false)
		for k in [1,3,5,7,9,11]:
			_draw_post(Vector2.from_angle(PI * k / 12.0) * OCT_R, 0 if k == 1 else (3 if k == 11 else 1))
		return
	# Painéis: [vértice inicial, vértice final, corte em z (a metade de trás dos laterais)].
	var panels := [[1, 2], [0, 1], [2, 3], [7, 0], [3, 4]]
	for pn: Array in panels:
		var a := _oct_v(int(pn[0]))
		var b := _oct_v(int(pn[1]))
		if int(pn[0]) == 7:
			a = Vector2(a.x, 0.0)
		elif int(pn[0]) == 3:
			b = Vector2(b.x, 0.0)
		_draw_panel(a, b, w, int(pn[0]) == 1)
	for k: int in [1, 2, 0, 3]:
		_draw_post(_oct_v(k), k)


## A tela de aço é um módulo de dois fios cruzados e entrelaçados.
## O relevo muda de lado em cada nó. Mipmaps evitam a cintilação em
## planos abertos, em especial nos painéis quase de perfil.
static func _chain_link() -> Texture2D:
	if _link_tex != null:
		return _link_tex
	const N := 96
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		var v := (float(y) + 0.5) / N
		var bend := 0.019 * sin(TAU * v)
		var above := cos(TAU * v) > 0.0
		for x in N:
			var u := (float(x) + 0.5) / N
			var l := wrapf(u - v + bend, -0.5, 0.5)
			var r := wrapf(u + v - bend, -0.5, 0.5)
			var over := absf(l) < 0.054 and (above or absf(r) > 0.054)
			var q := l if over else r
			var alpha := 1.0 - smoothstep(0.033, 0.060, absf(q))
			var lip := (1.0 - smoothstep(0.0, 0.024, absf(q + 0.018))) * (0.44 if over else 0.30)
			lip *= 0.36 + 0.64 * smoothstep(0.052, 0.135, absf(r if over else l))
			img.set_pixel(x, y, Color(0.019 + lip * 0.76, 0.026 + lip * 0.85, 0.034 + lip, alpha))
	img.generate_mipmaps()
	_link_tex = ImageTexture.create_from_image(img)
	return _link_tex


## A curvatura óptica vem da projeção dos montantes. Oito intervalos
## bastam até nas duas laterais. A rede conserva a medida entre elos.
static func _bake_panel(a: Vector2, b: Vector2) -> Dictionary:
	var rails := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var repeat := roundf(a.distance_to(b) / LINK_PITCH)
	var paint := PackedColorArray()
	for i in 9:
		var t := i / 8.0
		rails.append(a.lerp(b, t))
		uv.append(Vector2(t * repeat, 0))
		uv.append(Vector2(t * repeat, LINK_ROWS))
		# O fio reflete a luz da bateria junto do tubo superior e escurece
		# perto da saia, sem alteração de cor por quadro.
		var rim := 0.78 + 0.19 * cos(t * TAU * 2.0)
		paint.append(Color(rim, rim + 0.04, 1.0, 0.94))
		paint.append(Color(0.31, 0.36, 0.45, 0.89))
		if i < 8:
			var k := 2 * i
			idx.append_array([k, k+1, k+2, k+1, k+3, k+2])
	return {"rails": rails, "uv": uv, "idx": idx, "paint": paint}


func _mesh_panel(a: Vector2, b: Vector2) -> void:
	if not _fence_panels.has(a):
		_fence_panels[a] = _bake_panel(a, b)
	var spec: Dictionary = _fence_panels[a]
	var rails: PackedVector2Array = spec.rails
	var pts := PackedVector2Array()
	pts.resize(rails.size() * 2)
	for i in rails.size():
		var v := rails[i]
		pts[2*i] = _proj(v.x, FENCE_H, v.y)
		pts[2*i+1] = _proj(v.x, SKIRT_H, v.y)
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), spec.idx, pts,
		spec.paint, spec.uv, PackedInt32Array(), PackedFloat32Array(), _chain_link().get_rid())


## Cada lateral é uma tela só. A metade próxima passa na frente dos atletas,
## a distante passa atrás. As duas usam o mesmo perfil de pressão na junção,
## deixando o piso, o tubo e os postes fixos mesmo sob um impacto.
func _side_web(end: Vector2) -> PackedVector2Array:
	const N := 18
	const M := 5
	var sgn := signf(end.x)
	var x := sgn * OCT_R
	var front := end.y < 0
	if not _near_panels.has(end):
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var shade := PackedColorArray()
		var reps := roundf(absf(end.y) / LINK_PITCH) * signf(end.y)
		for i in N + 1:
			var t := float(i) / N
			var col := Color(0.92,0.96,1.0,0.87).lerp(Color(0.43,0.48,0.57,0.82), t)
			for k in M + 1:
				var z := float(k) / M
				uv.append(Vector2(reps * z, t * LINK_ROWS))
				shade.append(Color(col, lerpf(col.a, 0.64 if front else 0.91, z)))
				if i < N and k < M:
					var j := (M + 1) * i + k
					var below := j + M + 1
					idx.append_array([j,j+1,below,j+1,below+1,below])
		_near_panels[end] = {"uv":uv, "idx":idx, "shade":shade}
	var spec: Dictionary = _near_panels[end]
	var bulge := _fence_bulge(sgn)
	var pts := PackedVector2Array()
	pts.resize((M + 1) * (N + 1))
	# Cada meio painel compartilha a linha do contato. O arco cede junto
	# ao corpo, a tensão diminui em profundidade e os quatro cantos ficam presos.
	for k in M + 1:
		var depth := end.y * k / M
		var x_at := lerpf(x,end.x,float(k)/M) if _circle else x
		var top := _proj(x_at, FENCE_H, depth)
		var bottom := _proj(x_at, SKIRT_H, depth)
		var origin := _net_depth[0 if sgn < 0.0 else 1]
		var flex := 1.0 - smoothstep(0.0, 3.9, absf(depth - origin))
		var center := top.lerp(bottom, (bulge.y - (_ground - FENCE_H * _U)) / (_U * (FENCE_H - SKIRT_H)))
		for i in N + 1:
			var t := float(i) / N
			var v := top.lerp(bottom, t)
			if flex > 0.0 and bulge.x != 0.0 and i > 0 and i < N:
				var gap := (v.y - center.y) / (_U * 1.54)
				var weight := exp(-gap * gap) * sin(t * PI) * flex
				var deform := bulge.x * weight
				v.x += sgn * deform
				v.y += deform * (0.13 - 0.32 * gap)
			pts[i * (M + 1) + k] = v
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), spec.idx, pts, spec.shade,
		spec.uv, PackedInt32Array(), PackedFloat32Array(), _chain_link().get_rid())
	return PackedVector2Array([pts[0], pts[M], pts[-M - 1], pts[-1]])


func _tube_radius(v: Vector2) -> Vector2:
	return Vector2.DOWN * _U * 0.214 * _lens_distance / (_lens_distance + v.y * _yaw_c + v.x * _yaw_s)


## Espuma coberta por vinil, com cordão de solda e reflexo de topo.
func _pad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in PAD_SHADES.size():
		points.append(a.lerp(d, PAD_SHADES[i]))
		points.append(b.lerp(c, PAD_SHADES[i]))
		colors.append(PAD_INK[i])
		colors.append(PAD_INK[i])
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), PAD_IDX, points, colors)


## Um painel da grade, de `a` até `b` (no plano da lona): rodapé acolchoado com as placas, a tela
## de losangos em perspectiva e o tubo acolchoado de cima.
func _draw_panel(a: Vector2, b: Vector2, w: float, ads: bool) -> void:
	var ab0 := _proj(a.x, 0.0, a.y)
	var bb0 := _proj(b.x, 0.0, b.y)
	if _vo.x + maxf(ab0.x, bb0.x) * _vzd < -_U or _vo.x + minf(ab0.x, bb0.x) * _vzd > w + _U:
		return
	var at := _proj(a.x, FENCE_H, a.y)
	var bt := _proj(b.x, FENCE_H, b.y)
	var a1 := _proj(a.x, SKIRT_H, a.y)
	var b1 := _proj(b.x, SKIRT_H, b.y)
	# A tela escurece um pouco o que está atrás (o arame é preto e denso).
	var high := Color("#071226",0.19)
	var low := Color("#020509",0.34)
	# O rodapé bloqueia a luz rasante. Projeta a faixa curta para
	# dentro da lona, com a mesma inclinação do painel.
	var inward_a := _proj(a.x*0.834, 0, a.y*0.834)
	var inward_b := _proj(b.x*0.834, 0, b.y*0.834)
	var shade := Color("#081320", 0.56)
	var air := Color(shade, 0.0)
	_quad(PackedVector2Array([ab0,bb0,inward_b,inward_a]), PackedColorArray([shade,shade,air,air]))
	_quad(PackedVector2Array([a1, b1, bt, at]), PackedColorArray([low,low,high,high]))
	if a.y == 0.0 or b.y == 0.0:
		_side_web(a if b.y == 0.0 else b)
	else:
		_mesh_panel(a, b)
	# A malha é presa por tiras no rodapé e na barra superior. No
	# painel central há uma porta com quadro, dobradiças e trinco.
	var fasteners := PackedVector2Array()
	for idx in 15:
		var along := (float(idx) + 0.5) / 15.0
		var hi := at.lerp(bt, along)
		var lo := a1.lerp(b1, along)
		fasteners.append_array(PackedVector2Array([hi, hi.lerp(lo, 0.061), lo, lo.lerp(hi, 0.044)]))
	_ci.draw_multiline(fasteners, Color(0.045, 0.054, 0.086, 0.77), maxf(1.15, _U * 0.054))
	if ads:
		var gate := PackedVector2Array()
		for edge: float in [0.05, 0.33]:
			var pos := a.lerp(b, edge)
			var lower := _proj(pos.x, SKIRT_H, pos.y)
			var upper := _proj(pos.x, FENCE_H - 0.24, pos.y)
			gate.append_array(PackedVector2Array([lower, upper]))
		var frame := maxf(2.0, _U * 0.116)
		_ci.draw_polyline(PackedVector2Array([gate[0], gate[1], gate[3], gate[2]]), Color("#131720"), frame)
		for f: float in [0.19, 0.75]:
			var hinge := gate[0].lerp(gate[1], f)
			_ci.draw_line(hinge, hinge.lerp(gate[1], 0.07), Color("#232932"), frame * 1.35)
		var latch := gate[2].lerp(gate[3], 0.44)
		_ci.draw_line(latch, latch + Vector2(frame * 1.5, 0), Color("#262D37"), frame * 0.8)
	# Rodapé acolchoado (preto, com o filete da casa em cima) e as placas no painel do fundo.
	_pad(a1, b1, bb0, ab0)
	var ra := _tube_radius(a)
	var rb := _tube_radius(b)
	_ci.draw_line(a1, b1, Color(_org, 0.88), maxf(1.0, (ra.y + rb.y) * 0.168))
	_ci.draw_line(a1+ra*0.36, b1+rb*0.36, Color("#CBD9EA",0.38), maxf(0.9, (ra.y+rb.y)*0.042))
	if ads:
		_skirt_ads(a, b)
	# Tubo acolchoado de cima: preto, com a luz dos refletores no alto.
	_pad(at-ra, bt-rb, bt+rb, at+ra)
	var rim := Color(_pad_leather.lightened(0.18), 0.56)
	var under := Color(_pad_leather, 0.24)
	_quad(PackedVector2Array([at-ra,bt-rb,bt+rb,at+ra]), PackedColorArray([rim,rim,under,under]))
	_ci.draw_line(at-ra*0.67, bt-rb*0.67, Color("#ABC0D6",0.34), maxf(0.84, (ra.y+rb.y)*0.06))
	if production > 0 and at.distance_to(bt) > (ra.y + rb.y) * 10.0:
		_rail_name(at-ra, bt-rb, at+ra, bt+rb)
	if not ads and production > 0:
		if _circle and ((a+b)*0.5).x > 0.0:
			_rail_nameplate(a1, b1, ab0, bb0)
		else:
			_rail_name(a1, b1, ab0, bb0)


func _rail_nameplate(a: Vector2, b: Vector2, lo_a: Vector2, lo_b: Vector2) -> void:
	var mid := (a + b + lo_a + lo_b) * 0.25
	var axis := (b - a).normalized()
	if axis.x < 0:
		axis = -axis
	var hh := (lo_a.y + lo_b.y - a.y - b.y) * 0.46
	if hh < 2.0 or a.distance_to(b) < hh * 2.6:
		return
	_ci.draw_set_transform_matrix(Transform2D(axis * _vzd, Vector2.DOWN * _vzd, _vo + mid * _vzd))
	OrgMarks.draw_centered(_ci,_brand_w,Vector2.ZERO,hh,Color("#DEE5F0"))
	_view()


## Placas dos patrocinadores no rodapé do painel do fundo (de frente para a câmera).
func _rail_name(a: Vector2, b: Vector2, lo_a: Vector2, lo_b: Vector2) -> void:
	if _apron_face == null:
		_apron_face = BrandLogo.font(865.0, 73.0)
	var mid := (a + b + lo_a + lo_b) * 0.25
	var axis := (a - b).normalized()
	if axis.x < 0.0:
		axis = -axis
	var height := 0.5 * (lo_a.y + lo_b.y - a.y - b.y)
	var span := a.distance_to(b)
	if span < 3.0 * height or height < 4.0:
		return
	var label := _house_word()
	if _league_art != "":
		label = "ONEFC.COM" if _league_art == "one" else "PFL  ·  WORLD TOURNAMENT"
	var fs := _fit(_apron_face, label, maxi(8, int(height * 0.73)), span * 0.78)
	var wide := _apron_face.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_ci.draw_set_transform_matrix(Transform2D(axis * _vzd, Vector2.DOWN * _vzd, _vo + mid * _vzd))
	_ci.draw_string(_apron_face, Vector2(-wide*0.5,fs*0.34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#acb5bd"))
	_view()


func _skirt_ads(a: Vector2, b: Vector2) -> void:
	if _ufc():
		_led_deck(a, b)
		return
	# As duas bordas de cada placa têm a própria profundidade. Também
	# funciona quando a câmera cruza a frente do painel no replay.
	for i in 3:
		var v0 := a.lerp(b, (float(i) + 0.08) / 3.0)
		var v1 := a.lerp(b, (float(i) + 0.92) / 3.0)
		var hi := _proj(v0.x, 0.88 * SKIRT_H, v0.y)
		var lo := _proj(v0.x, 0.12 * SKIRT_H, v0.y)
		var hi2 := _proj(v1.x, 0.88 * SKIRT_H, v1.y)
		var lo2 := _proj(v1.x, 0.12 * SKIRT_H, v1.y)
		var center := (hi + lo + hi2 + lo2) * 0.25
		var height := (lo.y + lo2.y - hi.y - hi2.y) * 0.5
		var across := (hi + lo - hi2 - lo2) * 0.5
		if height <= 1.0 or absf(across.x) < height * 1.3:
			continue
		var ink := Color("#cfd3d9") if i == 0 else Color("#111724")
		var back := (Color("#191e28") if i == 0 else Color("#bec3c9")) if i != 1 else _org.darkened(0.31)
		_quad(PackedVector2Array([hi, hi2, lo2, lo]), PackedColorArray([back, back, back.darkened(0.22), back.darkened(0.22)]))
		var axis := across.normalized() * signf(across.x)
		_ci.draw_set_transform_matrix(Transform2D(axis * _vzd, Vector2.DOWN * _vzd, _vo + center * _vzd))
		if i == 1 and _mark_w != null:
			OrgMarks.draw_centered(_ci, _mark_w, Vector2.ZERO, minf(height * 0.65, across.length() * 0.91 / OrgMarks.aspect(_mark_w)))
		elif i == 1 and _emblem():
			var font := OrgEmblems.font(_org_key)
			var wd := _house_word()
			var fs := _fit(font, wd, maxi(9, int(height * 0.91)), across.length() * 0.72)
			var tw := font.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var r := minf(height * 0.44, across.length() * 0.076)
			OrgEmblems.draw(_ci, _org_key, Vector2(-tw*0.5 - r*0.36,0), r, _org, _org2, Color.WHITE)
			_ci.draw_string(font, Vector2(-tw*0.5 + r*1.28, fs*0.34), wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		elif i == 1 and _brand_w != null:
			OrgMarks.draw_centered(_ci, _brand_w, Vector2.ZERO, minf(height * 0.72, across.length() * 0.91 / OrgMarks.aspect(_brand_w)))
		else:
			_sign(_ads[i], height, across.length(), Color.WHITE if i == 1 else ink, i)
		_view()


func _sign(label: String, height: float, width: float, ink: Color, variant: int) -> void:
	if _apron_face == null:
		_apron_face = BrandLogo.font(865.0, 73.0)
	var sz := _fit(_apron_face, label, maxi(8, int(height * 0.91)), width * 0.71)
	var tw := _apron_face.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if label not in ADS:
		# Patrocínio e site de verdade: só a palavra, sem o símbolo inventado do lado.
		_ci.draw_string(_apron_face, Vector2(-tw * 0.5, sz * 0.34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ink)
		return
	var start := -tw * 0.5 + height * 0.47
	_ci.draw_string(_apron_face, Vector2(start, sz * 0.34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ink)
	var p := Vector2(start - height * 0.55, 0)
	if variant == 0:
		_ci.draw_polyline(PackedVector2Array([p - Vector2(0.40,0.26)*height, p + Vector2(0,0.26)*height, p + Vector2(0.40,-0.26)*height]), Color("#e7444a"), height * 0.21)
	else:
		for i in 3:
			var v := p + Vector2((i-1) * 0.23 * height, 0.0)
			var d := Vector2(0.12, -0.29) * height
			_ci.draw_line(v-d, v+d, ink, height*0.133)


## 1.64.0: o rodapé do octógono do UFC é de LED, como o de verdade: na entrada acende na cor do
## canto de quem caminha, com o nome dele; na encarada, vermelho com a marca; no round, preto com a
## marca e um pulso vermelho quando o ginásio levanta; no intervalo, o round que vem; no fim, a
## cor e o nome de quem venceu.
func _led_deck(a: Vector2, b: Vector2) -> void:
	# As duas extremidades do LED ocupam planos de profundidade distintos.
	# Mede-se a altura em cada uma antes de posicionar as letras e o reflexo.
	var l := b.lerp(a, 0.03)
	var r := b.lerp(a, 0.97)
	var tl := _proj(l.x, SKIRT_H * 0.88, l.y)
	var bl := _proj(l.x, SKIRT_H * 0.12, l.y)
	var tr := _proj(r.x, SKIRT_H * 0.88, r.y)
	var br := _proj(r.x, SKIRT_H * 0.12, r.y)
	var dx := (tr + br - tl - bl) * 0.5
	var width := dx.length()
	var height := minf(bl.y - tl.y, br.y - tr.y)
	if dx.x < 4.0 or height < 1.0:
		return
	var p := _intro_p()
	var bg := Color(0.02, 0.02, 0.025)
	var text := ""
	var tc := Color.WHITE
	var logo := true
	if _loc_on():
		bg = Color(0.06, 0.06, 0.07)
		text = ""
	elif p >= 0.0 and p < 0.44:
		var who := _intro_who(p)
		bg = (UIColors.CORNER_RED if who == 0 else UIColors.CORNER_BLUE).darkened(0.15)
		text = String(bug.get("a" if who == 0 else "b", "")) if not bug.is_empty() else ""
		logo = text == ""
	elif p >= 0.44:
		bg = OrgMarks.UFC_RED.darkened(0.1)
	elif _ended and _winner >= 0 and _ann > 2.6:
		bg = (UIColors.CORNER_RED if _winner == 0 else UIColors.CORNER_BLUE).darkened(0.1)
		text = String(bug.get("a" if _winner == 0 else "b", "")) if not bug.is_empty() else ""
		logo = text == ""
	elif _between and _girl_n > 1:
		text = I18n.t("ROUND %d") % _girl_n
		logo = false
	elif not _ended and not bout_info.is_empty() and fmod(_rt, 12.0) < 4.0:
		text = String(bout_info.get("event", "")).to_upper()
		if building.kind == VenueDesign.STUDIO:
			text = String(bout_info.get("venue", text)).to_upper()
		tc = OrgMarks.UFC_GOLD if bout_info.get("ppv", false) else Color.WHITE
		logo = text.is_empty()
	else:
		bg = bg.lerp(OrgMarks.UFC_RED.darkened(0.2), clampf(_hype * 0.8, 0.0, 0.7))
	var panel := PackedVector2Array([tl,tr,br,bl])
	_quad(panel, PackedColorArray([bg.lightened(0.065),bg.lightened(0.065),bg.darkened(0.24),bg.darkened(0.24)]))
	var spill := Color(bg.lightened(0.18), 0.34)
	var clear := Color(spill, 0.0)
	_quad(PackedVector2Array([bl,br,br+(br-tr)*0.49,bl+(bl-tl)*0.49]), PackedColorArray([spill,spill,clear,clear]))
	if not AppSettings.reduce_motion:
		var sw := fposmod(_rt * 0.45 + a.x * 0.05, 1.6) - 0.3
		if sw > -0.09 and sw < 1.09:
			var x0 := clampf(sw-0.09,0.0,1.0)
			var x1 := clampf(sw+0.09,0.0,1.0)
			var wash := Color(1,1,1,0.076)
			_quad(PackedVector2Array([tl.lerp(tr,x0), tl.lerp(tr,x1), bl.lerp(br,x1), bl.lerp(br,x0)]),
				PackedColorArray([wash,Color(wash,0),Color(wash,0),wash]))
	if text != "":
		var font := UfcTv.heavy()
		var fs := UfcTv.fit(font, text, int(height * 0.81), width * 0.86)
		var center := (tl + tr + bl + br) * 0.25
		_ci.draw_set_transform_matrix(Transform2D(dx.normalized() * _vzd, Vector2.DOWN * _vzd, _vo + center * _vzd))
		_ci.draw_string(font, Vector2(-width * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, width, fs, tc)
		_view()
	elif logo and _mark_w != null:
		# Passo constante no mundo, evitando que uma marca apareça e
		# desapareça conforme o ângulo da câmera.
		for i in 5:
			var at := l.lerp(r, (float(i) + 0.5) / 5.0)
			var center := _proj(at.x, SKIRT_H * 0.5, at.y)
			var local_h := _proj(at.x, SKIRT_H * 0.12, at.y).y - center.y
			_ci.draw_set_transform_matrix(Transform2D(dx.normalized() * _vzd, Vector2.DOWN * _vzd, _vo + center * _vzd))
			OrgMarks.draw_centered(_ci, _mark_w, Vector2.ZERO, minf(local_h * 1.36, width * 0.16 / OrgMarks.aspect(_mark_w)), Color(1,1,1,0.92))
		_view()
	panel.append(tl)
	_ci.draw_polyline(panel, Color(0,0,0,0.54), 1.0)


## Poste da grade no vértice `v`: cilindro preto acolchoado (luz de um lado, sombra do outro), a
## cabeça na cor do canto (vermelho, azul) ou da casa, com a marca.
func _draw_post(v: Vector2, k: int) -> void:
	var s := _lens_distance / (_lens_distance + v.y * _yaw_c + v.x * _yaw_s)
	var base := _proj(v.x, 0.0, v.y)
	var px := _vo.x + base.x * _vzd
	if px < -_U or px > size.x + _U:
		return
	var top := _proj(v.x, FENCE_H + 0.42, v.y)
	var hw := _U * 0.414 * s
	var dark := Color("#080A10")
	var mid := _pad_leather.darkened(0.35)
	var pts := PackedVector2Array([base + Vector2(-hw, 0), base, top, top + Vector2(-hw, 0)])
	_quad(pts, PackedColorArray([mid, mid.lightened(0.15), mid.lightened(0.15), mid]))
	pts = PackedVector2Array([base, base + Vector2(hw, 0), top + Vector2(hw, 0), top])
	_quad(pts, PackedColorArray([mid.lightened(0.15), dark, dark, mid.lightened(0.15)]))
	# Cabeça acolchoada: cor do canto nos dois postes de canto, marca da casa nos outros.
	var cap_col: Color = UIColors.CORNER_RED if k == 3 else (UIColors.CORNER_BLUE if k == 0 else _org.darkened(0.3))
	var cap_h := _U * 1.25 * s
	var cr := Rect2(top + Vector2(-hw, 0), Vector2(hw * 2.0, cap_h))
	_quad(PackedVector2Array([cr.position, cr.position + Vector2(cr.size.x, 0), cr.end, cr.position + Vector2(0, cr.size.y)]),
		PackedColorArray([cap_col.lightened(0.12), cap_col.darkened(0.35), cap_col.darkened(0.35), cap_col.lightened(0.12)]))
	# Reflexo vertical estreito na dobra do acolchoado e rebaixo para
	# as tiras de velcro. Não aplica ao ringue de cordas.
	var sheen := Vector2(-hw * 0.31, 0)
	_ci.draw_line(base + sheen, top + sheen, Color(0.83, 0.89, 1.0, 0.085), hw * 0.43)
	for j in 3:
		var band := base.lerp(top, 0.22 + 0.21 * j)
		_ci.draw_line(band + Vector2(-hw, 0), band + Vector2(hw, 0), Color(0.02, 0.025, 0.03, 0.55), maxf(0.8, hw * 0.14))
		_ci.draw_line(band + Vector2(-hw * 0.93, 1), band + Vector2(hw * 0.76, 1), Color(0.79, 0.84, 0.92, 0.17), 0.9)
	if k in [1, 2] and production > 0 and not _ufc():
		var name: String = _ads[0] if k == 1 else _ads[2]
		if _league_art != "":
			name = "PFL MMA" if _league_art == "pfl" else "ONEFC.COM"
		_ci.draw_set_transform(_vo + base.lerp(top, 0.45)*_vzd, -PI*0.5, Vector2.ONE*_vzd)
		_sign(name, hw * 1.35, (base.y - top.y)*0.60, Color("#b0b2bc",0.91), 0 if k == 1 else 2)
		_view()
	# Vira do vinil, vivo da costura e cintas de fixação.
	var seam := Vector2(-hw * 0.71, 0)
	_ci.draw_line(top + seam, base + seam, Color(0.68, 0.79, 0.96, 0.48), hw * 0.104)
	_ci.draw_line(top - seam * 1.19, base - seam * 1.19, Color("#74A7DB",0.39), hw * 0.082)
	_ci.draw_line(top + Vector2(hw * 0.72, 0), base + Vector2(hw * 0.72, 0), Color(0.01, 0.01, 0.03, 0.57), hw * 0.16)
	for y in [top.y + cap_h, base.y - 1.7 * hw]:
		var at := Vector2(top.x - hw, y)
		_ci.draw_rect(Rect2(at, Vector2(hw * 2., hw * 0.39)), Color("#090B12", 0.83))
		_ci.draw_rect(Rect2(at, Vector2(hw * 2., hw * 0.055)), Color(0.80, 0.88, 0.98, 0.35))
		_ci.draw_rect(Rect2(at + Vector2(0, hw * 0.32), Vector2(hw * 2., hw * 0.045)), Color(0.61, 0.67, 0.77, 0.23))
	_ci.draw_colored_polygon(Rig2D._oval(top, Vector2(hw, 0), Vector2(0, hw * 0.32), 10), cap_col.lightened(0.25))
	var mark := _tv_mark()
	if mark != null:
		OrgMarks.draw_centered(_ci, mark, cr.get_center(), minf(cr.size.y * 0.56, cr.size.x * 0.86 / OrgMarks.aspect(mark)), Color(1, 1, 1, 0.93))


## Ringue (ligas de boxe e kickboxing): a lona quadrada em perspectiva, as cordas do fundo e os
## córneres acolchoados.
func _draw_ring_back(w: float, h: float) -> void:
	_ringside_deck(w,h)
	var R := OCT_R
	var cs := [Vector2(-R, R), Vector2(R, R), Vector2(R, -R), Vector2(-R, -R)]
	var pts := PackedVector2Array()
	for c: Vector2 in cs:
		pts.append(_proj(c.x, 0.0, c.y))
	var far := _mat_edge
	_quad(pts, PackedColorArray([far, far, Color("#ACB4B9"), Color("#ACB4B9")]))
	var mid := _proj(0.0, 0.0, 0.0)
	for i in 4:
		var a := pts[i]
		var b := pts[(i+1)%4]
		var light := _mat_face
		_quad(PackedVector2Array([a,b,mid.lerp(b,0.26),mid.lerp(a,0.26)]), PackedColorArray([far,far,light,light]))
		var band := _paint_accent if boxed() else _org
		_ci.draw_line(a.lerp(mid,0.024), b.lerp(mid,0.024), Color(band,0.94),_U*0.113)
		_ci.draw_line(a.lerp(mid,0.046), b.lerp(mid,0.046), Color(band,0.73),_U*0.044)
	_ci.draw_colored_polygon(PackedVector2Array([mid.lerp(pts[0],0.26),mid.lerp(pts[1],0.26),mid.lerp(pts[2],0.26),mid.lerp(pts[3],0.26)]), _mat_face)
	if production > 0 and _league_art == "":
		_canvas_print()
	var ec := _proj(0.0, 0.0, 0.0)
	_view(ec, Vector2(1.0, _lens_height / _lens_distance))
	for k in 5:
		_ci.draw_circle(Vector2.ZERO, _U * (11.0 - float(k) * 1.9), Color(0.95, 0.98, 1.0, 0.027))
	_view()
	if boxed():
		_draw_boxing_ring()
	else:
		_draw_mat_seal(ec + Vector2(0, _U * 0.15))
	_draw_ring_hardware()


const ROPE_INK := [Color("#2965BC"), Color("#DADBE6"), Color("#EDF0F5"), Color("#C62240")]


func _draw_boxing_ring() -> void:
	_ink_plane(Vector2(0, 0.15), Vector2.RIGHT, 1.27)
	var ink := Color("#EBF2FF", 0.78)
	var gold := Color(_paint_accent, 0.96)
	if _belt_night:
		# Selo exclusivo da disputa de título, estampado no centro.
		var unit := _U
		_ci.draw_circle(Vector2.ZERO,unit * 3.14,Color("#101827",0.68))
		for radius: float in [3.0, 3.29]:
			_ci.draw_arc(Vector2.ZERO, radius * unit, 0, TAU, 48, gold, unit * (0.104 if radius < 3.1 else 0.045),true)
		for i in 7:
			var angle := (i-3) * 0.28
			var pt := Vector2(sin(angle), -cos(angle)) * unit * 2.52
			var star := PackedVector2Array()
			for k in 10:
				star.append(pt + Vector2.UP.rotated(k * PI * 0.2 + angle) * unit * (0.26 if k % 2 == 0 else 0.128))
			_ci.draw_colored_polygon(star,gold)
	var font := UfcTv.heavy()
	var fs := maxi(12, roundi(_U * 1.73))
	var word := I18n.t("Boxe").to_upper()
	var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_ci.draw_string(font, Vector2(-0.5 * width, fs * 0.37), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	for sg: float in [-1.0, 1.0]:
		for i in (3 if _belt_night else 2):
			var x := sg * (_U * (0.18 + i * 0.47) + width * 0.5)
			if _belt_night:
				x = sg * (3.56 + i * 0.48) * _U
			var ends := Vector2(0.47 * sg, 0.6) * _U
			var path := PackedVector2Array([Vector2(x, -ends.y), Vector2(x + ends.x, 0), Vector2(x, ends.y)])
			_ci.draw_polyline(path, ink if i == 0 else gold, 0.27 * _U, true)
		_ci.draw_line(Vector2(-width * 0.5, sg * _U), Vector2(width * 0.5, sg * _U), gold, 0.065 * _U, true)
	_view()


## As ligas de MMA em ringue e o boxe usam as mesmas ferragens.
## Os cabos de fundo ficam atrás do corpo. Os das laterais têm
## metades dianteira e traseira e se encontram na linha de contato.
func _draw_ring_hardware() -> void:
	_rope_span(0.0, false)
	for sg: float in [-1.0, 1.0]:
		_rope_span(sg, false)
	for sg: float in [-1.0, 1.0]:
		var tape := sg * OCT_R / 3.0
		var hi := _proj(tape, _rope_y(3)+0.14, OCT_R)
		var lo := _proj(tape, _rope_y(0)-0.12, OCT_R)
		_ci.draw_line(hi, lo, Color("#101625"), _U * 0.145)
		_ci.draw_line(hi, lo, Color("#B2C1D5", 0.66), _U * 0.09)
		for k in 4:
			var joint := _proj(tape, _rope_y(k)+0.012, OCT_R)
			_ci.draw_rect(Rect2(joint - Vector2(0.102,0.09) * _U, Vector2(0.204,0.18) * _U),Color("#CCD7DE"))
			_ci.draw_line(joint - Vector2.RIGHT * _U * 0.10, joint + Vector2.RIGHT * _U * 0.10,Color("#455371"), _U*0.061)
		var post := sg * OCT_R
		var low := _proj(post, 0.0, OCT_R)
		var top := _proj(post, 6.33, OCT_R)
		if low.x * _vzd + _vo.x < -_U or low.x * _vzd + _vo.x > size.x + _U:
			continue
		var pad := Color("#234EAF") if sg > 0.0 else Color("#B81735")
		var half := Vector2.RIGHT * (low.y - top.y) * 0.091
		_pad(top - half * 0.72, low - half * 0.72, low + half * 0.72, top + half * 0.72)
		var start := low.lerp(top, 0.155)
		var panel := PackedVector2Array()
		var colors := PackedColorArray()
		for k in PAD_SHADES.size():
			var dx := half * (float(PAD_SHADES[k]) * 2.0 - 1.0)
			var t: float = [0.16,0.42,0.92,0.77,0.68,0.41,0.19,0.08][k]
			var vinyl := pad.darkened(0.83).lerp(pad.lightened(0.27),t)
			panel.append(start + dx)
			panel.append(top + dx)
			colors.append(vinyl.darkened(0.24))
			colors.append(vinyl)
		RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), PAD_IDX, panel, colors)
		for j in 4:
			var knot := _proj(post, _rope_y(j)+0.115, OCT_R)
			_ci.draw_line(knot - half, knot + half, Color("#090F23",0.54), _U * 0.082)
			_ci.draw_line(knot - half + Vector2.DOWN, knot + half + Vector2.DOWN, Color("#D2DEF1",0.42), 0.88)
		_ci.draw_colored_polygon(Rig2D._oval(top,half,Vector2.UP*half.x*0.24,14),pad.lightened(0.27))
		var mark := _tv_mark()
		if mark != null:
			OrgMarks.draw_centered(_ci,mark,start.lerp(top,0.58),half.x*1.29)


## Flecha pela gravidade mais flexão do cabo empurrado para fora.
## A presilha impõe uma curva contínua em torno do ponto de pressão.
func _rope_position(side: int, k: int, z: float) -> Vector2:
	var t := z / OCT_R
	var contact := _net_depth[side]
	var run := absf(z-contact) / (OCT_R - signf(z-contact)*contact)
	var amp := _cables[side][k] * (1.0-smoothstep(0.0, 1.0, run)) / (1.0+2.25*run)
	var y := _rope_y(k) + 0.115*t*t - amp * (0.16+0.058*(k-1.5))
	return _proj((OCT_R + amp) * (-1.0 if side == 0 else 1.0), y, z)


const ROPE_BANDS := [1.0, 0.49, 0.0, -0.86, -1.0]
const ROPE_SPANS := 8
static var _rope_idx := PackedInt32Array()
var _rope_shades := PackedColorArray()


## As quatro cordas inteiras cabem em um envio por painel. Só as
## posições precisam mudar por quadro. O meio do cabo é mais denso.
func _rope_span(sgn: float, front: bool) -> void:
	var side := 0 if sgn < 0.0 else 1
	var width := ROPE_BANDS.size()
	var count := ROPE_SPANS + 1
	if sgn != 0.0:
		var outer := _proj(OCT_R * sgn, 0, 0.0 if front else OCT_R)
		var screen := _vo.x + outer.x * _vzd
		if (sgn < 0.0 and screen < -2.0 * _U) or (sgn > 0.0 and screen > size.x + 2.0 * _U):
			return
	if _rope_idx.is_empty():
		for k in 4:
			for i in ROPE_SPANS:
				for j in width - 1:
					var a := (k * count + i) * width + j
					var b := a + width
					_rope_idx.append_array(PackedInt32Array([a,b,a+1,b,b+1,a+1]))
	if _rope_shades.is_empty():
		for col: Color in _rope_ink:
			var edge := col.lerp(Color("#6D94CB"),0.36)
			var stripe := PackedColorArray([edge,col.lightened(0.58),col,col.darkened(0.76),edge])
			for j in count:
				_rope_shades.append_array(stripe)
	var pts := PackedVector2Array()
	pts.resize(4 * count * width)
	var line := PackedVector2Array()
	var radius := PackedFloat32Array()
	line.resize(count)
	radius.resize(count)
	for k in 4:
		for i in count:
			var t := float(i) / ROPE_SPANS
			var z := OCT_R
			if sgn == 0.0:
				var along := 2.0 * t - 1.0
				line[i] = _proj(along * OCT_R, _rope_y(k) + 0.115 * along * along, OCT_R)
			else:
				z *= t * (0.44 + 0.56 * t) * (-1.0 if front else 1.0)
				line[i] = _rope_position(side,k,z)
			radius[i] = _U * 0.093 * _lens_distance / (_lens_distance + z)
		for i in count:
			var axis := (line[mini(i+1,ROPE_SPANS)] - line[maxi(i-1,0)]).normalized()
			var n := axis.orthogonal() * radius[i]
			if n.y > 0:
				n *= -1.0
			for j in width:
				pts[(k*count+i)*width+j] = line[i] + n * float(ROPE_BANDS[j])
	RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(),_rope_idx,pts,_rope_shades)


## Selo pintado no centro da lona das organizações sem logo oficial: círculo na cor da casa e a
## sigla escrita.
func _draw_mat_seal(ec: Vector2) -> void:
	if _league_art != "":
		var pfl := _league_art == "pfl"
		var edge := Color("#162957", 0.54) if pfl else Color("#121212", 0.71)
		if not ring and _circle:
			_oct_ring(0.354, 0.361, edge, edge)
		_ink_plane(Vector2(0,0.48), Vector2.RIGHT, 1.52)
		OrgMarks.draw_centered(_ci, OrgMarks.league_texture(_league_art,false,true), Vector2.ZERO, _U * 3.91, Color(1,1,1,0.88))
		_view()
		for side: float in [-1,1]:
			_ink_plane(Vector2(side * 7.28, 3.34), Vector2(1,-side*0.45).normalized(), 1.25)
			_sign(_ads[0] if side < 0 else _ads[2],_U*1.24,_U*4.32,edge,0 if side < 0 else 2)
			_view()
		return
	if _emblem():
		# Circuito: o emblema pintado grande no centro, deitado na perspectiva, com a palavra
		# da marca embaixo.
		if not ring and _circle:
			# Filetes de tinta ao redor do selo. O tecido continua visível por baixo.
			var trim := Color(_org.darkened(0.18), 0.68)
			var key := Color("#101828", 0.45)
			_oct_ring(0.244, 0.248, key, key)
			_oct_ring(0.254, 0.265, trim, trim)
			_oct_ring(0.271, 0.274, key, key)
		elif ring:
			_mat_view(ec, _lens_height / _lens_distance)
			_ci.draw_arc(Vector2.ZERO, 4.22*_U, 0.0, TAU, 80, Color(_org,0.58), _U * 0.111, true)
		_ink_plane(Vector2(0, 0.35), Vector2.RIGHT, 1.16)
		OrgEmblems.draw(_ci, _org_key, Vector2(0, -_U * 0.39), _U * 2.4, Color(_org, 0.93), Color(_org2, 0.93))
		var wf := OrgEmblems.font(_org_key)
		var wd := OrgEmblems.word(_org_key)
		var wfs := _fit(wf, wd, maxi(8, int(_U * 1.0)), _U * 4.85)
		var tw := wf.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
		_ci.draw_string(wf, Vector2(-tw * 0.5, _U * 2.86), wd, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, Color("#0B1729").lerp(_org.darkened(0.16), 0.56))
		_view()
		return
	var sq := _lens_height / _lens_distance
	# A pista circular mantém os anéis. As cordas usam o selo plano.
	if not ring and _circle:
		var border := Color(_org.darkened(0.14), 0.58)
		var letter := Color("#15243b", 0.46)
		_oct_ring(0.295, 0.311, border, border)
		_oct_ring(0.282, 0.286, letter, letter)
		_oct_ring(0.314, 0.318, letter, letter)
	elif ring:
		_mat_view(ec, sq)
		_ci.draw_arc(Vector2.ZERO, 4.08*_U, 0.0, TAU, 80, Color(_org,0.45), _U * 0.14)
		_view()
	if _brand != null:
		# A marca da promoção pintada no meio da lona, deitada na perspectiva (1.62.0). O logo
		# real usa a versão que aparece na lona clara (3.13.0).
		var seal := _brand_mat if _brand_mat != null else _brand
		var tint := _brand_mat_tint if _brand_mat != null else Color(1, 1, 1, 0.78)
		_mat_view(ec + Vector2(0, _U * 0.12), sq * 2.0)
		OrgMarks.draw_centered(_ci, seal, Vector2.ZERO, minf(_U * 3.2, _U * 7.2 / OrgMarks.aspect(seal)), tint)
		_view()
		return
	_mat_view(ec, sq * 1.18)
	var edge := Vector2.ONE * _U * 5.4
	_ci.draw_texture_rect(GameEmblem.texture(384, true), Rect2(-edge * 0.5, edge), false, Color("#182436", 0.60))
	_view()


## Grade da frente nas pontas: o alambrado por cima de quem está encostado.
func _draw_front_fence(w: float, _h: float) -> void:
	for sgn: float in [-1.0, 1.0]:
		if ring:
			_rope_span(sgn, true)
			continue
		var x := sgn * OCT_R
		var foot := _proj(x, 0.0, 0.0)
		var end := _oct_v(7 if sgn > 0.0 else 4)
		if _circle:
			end = Vector2(sgn * cos(PI/12.0),-sin(PI/12.0)) * OCT_R
		var near := _proj(end.x, 0.0, end.y)
		var edge := minf(foot.x, near.x) if sgn > 0.0 else maxf(foot.x, near.x)
		var screen := _vo.x + edge * _vzd
		if (sgn > 0.0 and screen > w + _U) or (sgn < 0.0 and screen < -_U):
			continue
		var pts := _side_web(end)
		_pad(pts[-2], pts[-1], near, foot)
		var cap := _tube_radius(Vector2(x, 0.0))
		var cap_end := _tube_radius(end)
		_pad(pts[0]-cap, pts[1]-cap_end, pts[1]+cap_end, pts[0]+cap)
		_draw_post(end, 7 if sgn > 0.0 else 4)


## Quanto a grade deste lado cede (x, em pixels) e em que altura (y): só com alguém empurrado
## nela; o tranco do impacto faz a tela balançar e voltar.
func _fence_bulge(sgn: float) -> Vector2:
	var win := _celebration_fence(sgn)
	if win != Vector2.ZERO:
		return win
	var d := _net_left.x if sgn < 0.0 else _net_right.x
	var h := _net_y.x if sgn < 0.0 else _net_y.y
	return Vector2(d * _U, _ground - h * _U) if absf(d) > 0.001 else Vector2.ZERO


## Mola amortecida com solução analítica. A pressão acompanha o tronco e a malha
## continua a vibrar por um instante quando o lutador sai da grade.
static func _net_spring(pair: Vector2, load_u: float, dt: float) -> Vector2:
	var offset := pair.x - load_u
	var wave := (pair.y + 11.0 * offset) / 26.0
	var falloff := exp(-11.0 * dt)
	var cs := cos(26.0 * dt)
	var sn := sin(26.0 * dt)
	var shift := falloff * (offset * cs + wave * sn)
	return Vector2(clampf(load_u + shift, -0.16, 0.66), falloff * 26.0 * (wave * cs - offset * sn) - 11.0 * shift)


func _tension_step(dt: float) -> void:
	if not replay.is_empty() or rigs.size() != 2 or dt <= 0.0:
		return
	var sgn := signf(_cage_side)
	var position := String(st.get("pos", "solto"))
	var wall := bool(st.get("cage", false))
	var space := float(st.get("space", 0.0))
	if not wall and absf(space) > 0.72:
		sgn = signf(space)
	var pressure := 0.0
	if (wall or absf(space) > 0.72) and not _ended and not _between:
		var idx := 0 if (rigs[0] as Rig2D).px * sgn > (rigs[1] as Rig2D).px * sgn else 1
		var pinned: Rig2D = rigs[idx]
		if pinned.px * sgn > OCT_R - 3.05:
			# Espaço não significa contato. Mede a distância das costas,
			# inclusive se o golpe moveu o tronco antes de os pés pararem.
			var j := pinned.joints(0.0, 0.0, 1.0)
			var back := (j.hip as Vector2).lerp(j.neck, 0.61)
			var reach := maxf(back.x * sgn + 0.63, (j.hip as Vector2).x * sgn + 0.44)
			var speed := maxf(0.0, float(_push_v[idx]) * sgn)
			var force := minf(1.0, _fence_wob * 0.86 + speed * 0.12)
			var gap := OCT_R - reach
			var overlap := 1.0 - smoothstep(0.05, 1.12 + 0.38 * force, gap)
			var sustained := 0.52 if position == "clinch" else 0.26
			if position == "chao":
				sustained = 0.23 * maxf(0.0, _pin_edge)
			pressure = overlap * (sustained + 0.39 * force)
			if pressure > 0.001:
				var pos := 0 if sgn < 0.0 else 1
				var h := clampf(-back.y, SKIRT_H + 0.03, FENCE_H - 0.4)
				var orbit := clampf(-float(pinned.pose.get("orbit", 0.0)), -2.3, 2.3)
				var blend := 1.0 - exp(-23.0 * dt)
				_net_y[pos] = lerpf(_net_y[pos], h, blend)
				_net_depth[pos] = lerpf(_net_depth[pos], orbit, blend)
	var left := pressure if sgn < 0.0 else 0.0
	var right := pressure if sgn > 0.0 else 0.0
	if ring:
		_tension_ropes(0, left, dt)
		_tension_ropes(1, right, dt)
		return
	if AppSettings.reduce_motion:
		_net_left = Vector2(left * 0.6, 0.0)
		_net_right = Vector2(right * 0.6, 0.0)
	else:
		_net_left = _net_spring(_net_left, left * 0.8, dt)
		_net_right = _net_spring(_net_right, right * 0.8, dt)


## As presilhas transferem só parte da carga às cordas vizinhas.
## A corda superior tem maior vão livre e vibra mais devagar.
func _tension_ropes(side: int, load_u: float, dt: float) -> void:
	var x := _cables[side]
	var v := _cable_speed[side]
	if load_u < 0.001 and x.length_squared() + v.length_squared() < 0.000001:
		_cables[side] = Vector4.ZERO
		_cable_speed[side] = Vector4.ZERO
		return
	var load_y := _net_y[side]
	for i in 4:
		var delta := absf(load_y - _rope_y(i))
		var target := load_u * (0.17 + 1.06 * (1.0 - smoothstep(0.2, 2.44, delta)))
		if AppSettings.reduce_motion:
			x[i] = target * 0.58
			v[i] = 0.0
		else:
			var response := _damped(x[i] - target, v[i], 26.0 - i * 2.4, 0.35, dt)
			x[i] = clampf(target + response.x, -0.29, 1.14)
			v[i] = response.y
	_cables[side] = x
	_cable_speed[side] = v


func _net_replay(fr: Dictionary, nxt: Dictionary, f: float, mirror: bool) -> void:
	var tension: Array = fr.get("tension", [])
	var second: Array = nxt.get("tension", [])
	_net_depth = Vector2.ZERO
	_cables.fill(Vector4.ZERO)
	_cable_speed.fill(Vector4.ZERO)
	if tension.size() == 3:
		var depth: Vector2 = tension[0]
		if second.size() == 3:
			depth = depth.lerp(second[0], f)
		_net_depth = Vector2(depth.y, depth.x) if mirror else depth
		for side in 2:
			var shift: Vector4 = tension[side + 1]
			if second.size() == 3:
				shift = shift.lerp(second[side + 1], f)
			_cables[1-side if mirror else side] = shift
	var values: Array = fr.get("net", [])
	if values.size() != 3:
		_net_left = Vector2.ZERO
		_net_right = Vector2.ZERO
		_net_y = Vector2(3.7, 3.7)
		return
	var after: Array = nxt.get("net", [])
	var l: Vector2 = values[0]
	var r: Vector2 = values[1]
	var y: Vector2 = values[2]
	if after.size() == 3:
		l = l.lerp(after[0], f)
		r = r.lerp(after[1], f)
		y = y.lerp(after[2], f)
	_net_left = r if mirror else l
	_net_right = l if mirror else r
	_net_y = Vector2(y.y, y.x) if mirror else y


## Desfoque curto da borda da luva ou da canela.
func _draw_trail(ox: float) -> void:
	var n := _trail.size()
	if n < 2:
		return
	var pts := PackedVector2Array()
	for pt: Dictionary in _trail:
		pts.append(Vector2(ox + float(pt["x"]) * _U, _ground - float(pt["y"]) * _U))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var same_prev := i > 0 and int((_trail[i - 1] as Dictionary)["n"]) == int((_trail[i] as Dictionary)["n"])
		var same_next := i < n - 1 and int((_trail[i + 1] as Dictionary)["n"]) == int((_trail[i] as Dictionary)["n"])
		var dv := (pts[i + 1] if same_next else pts[i]) - (pts[i - 1] if same_prev else pts[i])
		var nn := Vector2(-dv.y, dv.x).normalized() if dv.length() > 0.01 else Vector2.ZERO
		var hw := float((_trail[i] as Dictionary)["w"]) * _U * 0.5 * (0.55 + 0.45 * float((_trail[i] as Dictionary)["a"]))
		left.append(pts[i] + nn * hw)
		right.append(pts[i] - nn * hw)
	for i in range(1, n):
		var a: Dictionary = _trail[i - 1]
		var b: Dictionary = _trail[i]
		if int(a["n"]) != int(b["n"]):
			continue
		# Desfoque de movimento na cor da própria luva ou canela. Só existe
		# em velocidade de golpe e some antes de cobrir um rosto.
		var speed := float(b.get("s", 0.5))
		if speed <= 0.01:
			continue
		var ka := float(a["a"]) * float(a["a"]) * speed
		var kb := float(b["a"]) * float(b["a"]) * speed
		var ca := Color(a.get("c", Color.WHITE) as Color, 0.58 * ka)
		var cb := Color(b.get("c", Color.WHITE) as Color, 0.58 * kb)
		for edge: PackedVector2Array in [left, right]:
			_quad(PackedVector2Array([pts[i - 1], pts[i], edge[i], edge[i - 1]]), PackedColorArray([ca, cb, Color(cb, 0.0), Color(ca, 0.0)]))
		if not (a.has("rx") and b.has("rx")):
			continue
		# O antebraço ou a canela varre uma área mais rala, que nasce no cotovelo.
		var ra := Vector2(ox + float(a["rx"]) * _U, _ground - float(a["ry"]) * _U)
		var rb := Vector2(ox + float(b["rx"]) * _U, _ground - float(b["ry"]) * _U)
		_quad(PackedVector2Array([ra, rb, pts[i], pts[i - 1]]), PackedColorArray([Color(ca, 0.0), Color(cb, 0.0), Color(cb, 0.24 * kb), Color(ca, 0.24 * ka)]))


## Primeiro o filme de líquido, depois os satélites menores. O mesmo
## relógio serve ao movimento e à chegada, inclusive no avanço rápido.
static func _drop_delay(f: Dictionary, index: int) -> float:
	if index == 0 or not f.get("film", false):
		return 0.0
	var lag := 0.012 * _hash01(int(f.seed), 141 + (index >> 1)) if index > 1 else 0.0
	if index % 2 != 0:
		lag += 0.005 + 0.009 * _hash01(int(f.seed), 153 + index)
	return lag * (1.14 - 0.51 * float(f.pw))


## Ponta e espessura do filamento entre duas gotas do próprio leque.
## Rompe por extensão ou pela idade. Ambas as vistas usam o mesmo tempo
## da gravação. Não cria outro impacto, sobretudo após interceptação.
static func _film_link(f: Dictionary, i: int, age: float, head: Vector3) -> Vector4:
	var other := i + 1
	if i % 2 != 0 or not f.get("film",false) or other >= _drop_count(f):
		return Vector4.ZERO
	if int(f.get("caught",0)) & (3 << i):
		return Vector4.ZERO
	var since := age - _drop_delay(f,i)
	var life := .031 + .035 * _hash01(int(f.seed),i+397)
	if since <= 0. or since >= life:
		return Vector4.ZERO
	var t := maxf(0.,age - _drop_delay(f,other))
	var pos := _flight(_drop_velocity(f,other),t,_drop_drag(int(f.seed),other))
	if pos.y >= float(f.y):
		return Vector4.ZERO
	var point := Vector3(pos.x,pos.y,_spray_depth(f,other,pos.x,t))
	var span := point.distance_to(head)
	var thread := (1. - smoothstep(.021,.122,span)) * (1. - smoothstep(.26,1.,since/life))
	return Vector4(point.x,point.y,point.z,thread)


## Névoa fina que se desprende do par. O arrasto maior e a perda de
## visibilidade são analíticos para não saltar ao retroceder a reprise.
static func _fine_drop(f: Dictionary, i: int, t: float, v: Vector2, drag: float) -> Vector4:
	var fine_v := v.rotated(signf(float(f.v)) * (_hash01(int(f.seed),i+351)-.5)*.36)*.75
	var fine := _flight(fine_v,t,drag*2.41)
	if fine.y >= float(f.y):
		return Vector4.ZERO
	var opacity := smoothstep(.009,.033,t)*(1. - smoothstep(.057,.196,t))
	var depth := _spray_depth(f,i,fine.x,t*.82)
	return Vector4(fine.x,fine.y,depth,opacity)


## O rastro segue o arco projetado nas duas pontas. A luminosidade muda
## com a rotação da gota e a cor escurece no fundo do quadro.
func _blood_in_air(f: Dictionary, age: float, pw: float) -> void:
	var drip: bool = f.kind == "drip"
	var sd := int(f.seed)
	var origin_y := float(f.y)
	var depth := float(f.get("depth", 0.0))
	for i in (1 if drip else _drop_count(f)):
		if int(f.get("caught",0)) & (1 << i):
			continue
		var t := age - _drop_delay(f, i)
		if t <= 0.0:
			continue
		var v := Vector2(float(f.vx), float(f.get("vy", 0.0))) if drip else _drop_velocity(f, i)
		var drag := 0.83 if drip else _drop_drag(sd, i)
		var shift := _flight(v, t, drag)
		if shift.y >= origin_y:
			continue
		var z := depth if drip else _spray_depth(f, i, shift.x, t)
		var q := _liquid_pos(f, shift.x, origin_y - shift.y, z)
		var mass := 1.0 if drip else (1.9 - drag) / 1.12
		var radius := (0.018 + 0.012 * pw) if drip else (0.009 + 0.013 * pw) * (0.58 + 0.82 * mass)
		radius *= 1.0 + 0.55 * float(f.get("heft", 0.0))
		radius = maxf(0.59 / _vzd, radius * _U * _lens_distance / (_lens_distance + z))
		var delta := minf(t, 0.0026 + 0.0027 * mass)
		var prev := _flight(v, t - delta, drag)
		var zo := depth if drip else _spray_depth(f, i, prev.x, t - delta)
		var tail := _liquid_pos(f, prev.x, origin_y - prev.y, zo)
		var axis := q - tail
		var tint := Color(0.58, 0.017, 0.035, 0.94).lerp(Color(0.36, 0.011, 0.021, 0.81), clampf(0.31 * (z - depth), 0.0, 1.0))
		if axis.length_squared() > 0.11 and not AppSettings.reduce_motion:
			var stretch := axis.limit_length(5.0 * radius)
			if stretch.length_squared() > radius * radius:
				var tangent := stretch.orthogonal().normalized() * radius
				_ci.draw_colored_polygon(PackedVector2Array([q-stretch, q-tangent*.9, q+tangent*.9]),
					Color(.32,.013,.023,.48 + .26 * mass))
			# A fração menor se desprende da gota ao vencer a tensão
			# superficial. Perde velocidade primeiro, diluída no suor.
			# Mantém os mesmos impactos na lona nos dois renderizadores.
			if not drip and pw > 0.107 and t < 0.196 and _quality_level >= FightQuality.BALANCED:
				var link := _film_link(f,i,age,Vector3(shift.x,shift.y,z))
				if link.w > .06:
					var end := _liquid_pos(f,link.x,origin_y-link.y,link.z)
					_ci.draw_line(q,end,Color(tint,.62 + .26 * link.w),radius * .57 * link.w,true)
				var fine := _fine_drop(f,i,t,v,drag)
				if fine.w > 0.:
					var sat := _liquid_pos(f,fine.x,origin_y-fine.y,fine.z)
					_ci.draw_circle(sat,maxf(.416/_vzd,radius*.38),Color(.579,.061,.043,.71*fine.w),true,-1.,true)
		_ci.draw_circle(q, radius, tint,true,-1.,radius * _vzd > 1.7)
		if radius * _vzd > .96:
			var reflection := .46 + .2 * sin(39. * t + float(sd + i))
			if radius * _vzd > 2.1:
				_ci.draw_circle(q + Vector2(.08,.21) * radius, radius*.77, Color(.21,.005,.018,.34),true,-1.,true)
			_ci.draw_circle(q - Vector2(.29,.39) * radius, radius*.185,Color(1,.68,.57,reflection),true,-1.,true)


func _draw_fx(ox: float) -> void:
	_draw_sweat_pass(false)
	for f: Dictionary in _fx:
		var t := float(f["t"])
		var pw := float(f["pw"])
		var p := Vector2(ox + float(f["x"]) * _U, _ground - float(f.get("y", 0.0)) * _U)
		match String(f["kind"]):
			"blood", "drip":
				if AppSettings.injuries == 0:
					_blood_in_air(f, t, pw)
			"mouth":
				# Protetor bucal: sai girando da boca e fica caído na lona.
				var guard := _mouthguard(float(f.y), t, float(f.v))
				var q2 := p + Vector2(guard.x, guard.y) * _U
				var spin := guard.z
				_ci.draw_arc(q2, _U * 0.12, spin, spin + PI, 8, Color(0.96, 0.96, 0.92, clampf((float(FX_LIFE.mouth) - t) * 4.0, 0.0, 1.0)), maxf(1.5, _U * 0.07))

## A lona só desprende gotas quando há umidade. A deflexão é lateral,
## em um arco curto, sem a nuvem de poeira sobre os dois atletas.
func _mat_spray(d: int, x: float, load: float) -> void:
	var r: Rig2D = rigs[d]
	if r.sheen <= 0.18:
		return
	var f := {"kind": "sweat", "t": 0.0, "mat": true, "side": d, "z": "mat", "x": x, "y": 0.049, "v": -r.dir,
		"seed": _act_n % 1000, "water": r.sheen * 0.59, "pw": 0.52 * load}
	_liquid_origin(r, f)
	_fx.append(f)


## A referência acompanha a pose no quadro atual, inclusive no replay
## espelhado. Uma unidade local tem a escala do atleta.
static func _skin_frame(r: Rig2D, j: Dictionary, zone: String) -> Transform2D:
	var a: Vector2 = j.head
	var b: Vector2 = j.neck
	var center := a
	if zone == "body":
		a = j.neck
		b = j.hip
		center = a.lerp(b, 0.45)
	elif zone == "leg":
		a = j.hip
		b = j[r.lead() + "l_kn"]
		center = a.lerp(b, 0.7)
	elif zone == "calf":
		a = j[r.lead() + "l_kn"]
		b = j[r.lead() + "l_an"]
		center = a.lerp(b, 0.5)
	var up := (a - b).normalized()
	if up.is_zero_approx():
		up = Vector2.UP
	var unit := float(j.U)
	return Transform2D(Vector2(-up.y, up.x) * (r.dir * unit), up * unit, center)


static func _touches_skin(local: Vector2, zone: String) -> bool:
	if zone == "head":
		return local.length_squared() <= 0.78 * 0.78
	if zone == "calf":
		return absf(local.y) < 1.17 and absf(local.x) < 0.45
	var span := 1.22 if zone == "body" else 1.48
	return absf(local.y) < span and absf(local.x) < (0.91 if zone == "body" else 0.67)


static func _guard_contact(r: Rig2D, j: Dictionary, tip: Vector2, zone: String) -> bool:
	var limit := 0.64 * float(j.U)
	for side: String in [r.lead(), r.rear()]:
		var a: Vector2 = j[side + ("l_kn" if zone == "leg" else "a_el")]
		var b: Vector2 = j[side + ("l_an" if zone == "leg" else "a_wr")]
		if Geometry2D.get_closest_point_to_segment(tip, a, b).distance_squared_to(tip) <= limit * limit:
			return true
	return false


func _contact_material(mat: ShaderMaterial, ox: float) -> void:
	var pressure := Vector4.ZERO
	for k in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[k]
		if f.kind != "hit" or not f.has("local") or float(f.t) >= 0.18:
			continue
		var victim: Rig2D = rigs[int(f.side)]
		var lens := _project_athlete(victim, ox)
		var j := victim.joints(lens.x, lens.y, lens.z)
		var axis := Vector2(float(f.v) * sqrt(maxf(0.0, 1.0 - float(f.slope) * float(f.slope))), float(f.slope))
		var center: Vector2 = _skin_frame(victim, j, String(f.z)) * (f.local as Vector2)
		center += axis * float(j.U) * 0.123
		var radius := 0.54 if f.z == "head" else (0.77 if f.z == "body" else 0.52)
		var load := clampf(float(f.pw) * 1.05, 0.0, 1.0) * (1.0 - smoothstep(0.012, 0.18, float(f.t)))
		pressure = Vector4(center.x, center.y, float(j.U) * radius, load)
		mat.set_shader_parameter("pressure_axis", axis)
		break
	mat.set_shader_parameter("pressure", pressure)


## Velocidade de separação em função da energia do contato e da velocidade
## relativa. Não depende do número de quadros usados para chegar à extensão.
func _ejection_speed(d: int, energy: float) -> float:
	var closing := (float(_vel[1 - d]) - float(_vel[d])) * -(rigs[d] as Rig2D).dir
	return sqrt(clampf(energy, 0.01, 1.76)) * (1.0 + clampf(closing * 0.041, -0.16, 0.16))


## Quanto de um golpe é pancada de verdade, daquelas que arrancam a água do rosto. O jab fica perto de zero.
static func _burst(energy: float) -> float:
	return smoothstep(0.34, 0.95, energy)


## A saliva sai da boca aberta pelo choque, em fio curto, e some antes da lona.
func _spit(d: int, mouth: Vector2, energy: float, slope: float, sd: int) -> void:
	var r: Rig2D = rigs[d]
	var f := {"kind": "sweat", "x": mouth.x, "y": -mouth.y, "t": 0.0, "seed": sd % 1000, "v": -r.dir, "spit": true, "side": d, "z": "head",
		"water": 0.24 + 0.30 * _burst(energy), "angle": clampf(asin(clampf(slope, -0.95, 0.95)), -0.7, 0.7) + 0.12, "pw": 0.62 * _ejection_speed(d, energy),
		"block": false, "twist": Vector2(_act.get("head_axis", Vector2.ZERO)).y * 1.4, "heft": _burst(energy), "drift": clampf(float(_vel[d]) * 0.71, -1.9, 1.9)}
	_liquid_origin(r, f)
	_fx.append(f)


## Quanto cabelo há para jogar água: nada na cabeça raspada, tudo no cabelo comprido ou preso.
static func _mane(r: Rig2D) -> float:
	if r.bald or r.hair_shape.is_empty():
		return 0.0
	if r.tie > 0 or float(r.hair_shape.get("back", 0.0)) >= 0.5 or int(r.hair_shape.get("bun", 0)) != 0:
		return 1.0
	return clampf(float(r.hair_shape.get("top", 0.1)) * 2.4, 0.08, 0.7)


func _emit_sweat(d: int, source: Vector2, zone: String, energy: float, slope: float, wet: float, sd: int, blocked: bool) -> void:
	var r: Rig2D = rigs[d]
	var area := 1.0 if zone == "head" else (0.73 if zone == "body" else 0.38)
	var water := minf(1.0, wet * area) * (0.41 if blocked else 1.0)
	if water <= 0.088 or energy < 0.068:
		return
	var angle := asin(clampf(slope, -0.95, 0.95))
	# A correção de alcance no último quadro pode deslocar a luva
	# na vertical. Conserva o eixo de entrada da técnica nesses casos.
	var kind := String((_act.get("b", {}) as Dictionary).get("k", ""))
	if _act.get("type", "") == "gnp" or _ended:
		angle = lerpf(angle, 1.12, 0.66)
	elif kind.contains("ascendente") or kind.begins_with("uppercut"):
		angle = lerpf(angle, -0.84, 0.69)
	elif kind.contains("descendente") or kind == "chute_machado":
		angle = lerpf(angle, 0.85, 0.69)
	elif kind.begins_with("jab") or kind.begins_with("direto"):
		angle = clampf(angle, -0.28, 0.28)
	var f := {"kind": "sweat", "side": d, "z": zone, "x": source.x, "y": -source.y, "t": 0.0, "seed": sd, "v": -r.dir,
		"water": water, "angle": angle, "pw": _ejection_speed(d, energy), "block": blocked,
		"twist": Vector2(_act.get("head_axis", Vector2.ZERO)).y if zone == "head" and not blocked else 0.0,
		"heft": 0.0 if blocked else _burst(energy) * (1.0 if zone != "leg" else 0.4),
		"drift": clampf(float(_vel[d]) * 0.71, -1.9, 1.9)}
	if zone == "head" and not blocked:
		f["mane"] = _mane(r)
	_liquid_origin(r, f)
	_fx.append(f)
	r.sheen = maxf(0.0, r.sheen - water * 0.089)


## Mesma velocidade de lançamento nas duas câmeras. A gota fina se
## desprende na mesma lateral do filamento. A defesa desvia pelos lados
## do antebraço, enquanto a queda levanta um leque rente ao piso.
static func _sweat_velocity(f: Dictionary, i: int, mass: float) -> Vector3:
	var sd := int(f.seed)
	var group := i >> 1
	var fine := i % 2 != 0
	var angle := float(f.get("angle", 0.0))
	var spread := _hash01(sd, group + 29) - 0.5
	if fine:
		spread += 0.11 * (_hash01(sd, i + 137) - 0.5)
	var heft := float(f.get("heft", 0.0))
	var theta := angle + spread * (1.65 - mass * 0.39 + 0.5 * heft) * (0.42 if f.get("spit", false) else 1.0) - (0.27 + 0.08 * heft) * cos(angle)
	var dz := 0.13 + 0.44 * _hash01(sd, group + 89)
	if f.get("block", false):
		theta += 1.17 if group % 2 == 0 else -1.17
		dz += 0.34
	elif f.get("mat", false):
		theta = -0.48 + spread * 0.59
		if group % 2 == 1:
			theta = -PI - theta
		dz += 0.16
	else:
		dz += absf(float(f.get("twist", 0.0))) * 0.28
	var speed := (9.2 + 9.3 * _hash01(sd, group + 55)) * float(f.pw) * (1.0 - mass * 0.47) * (1.0 + 1.15 * heft)
	if fine:
		dz += 0.09 * (_hash01(sd, i + 637) - 0.5)
	var launch := Vector3(float(f.v) * cos(theta), sin(theta), dz if group % 2 == 0 else -dz)
	var flow := launch.normalized() * speed
	flow.x += float(f.get("drift", 0.0))
	return flow


## A fração mais fina perde velocidade quase imediatamente. Ela só existe
## durante a passagem de suor do contato original, nunca na batida na lona.
static func _spray_count(f: Dictionary, level: int) -> int:
	if level <= FightQuality.PERFORMANCE or f.get("mat",false) or f.t <= 0. or f.t >= .34:
		return 0
	var wet := smoothstep(.15,.92,float(f.water))
	var impulse := smoothstep(.23,.88,float(f.pw))
	var limit := 18 if level == FightQuality.BALANCED else (38 if level == FightQuality.HIGH else 56)
	limit = roundi(limit * (1.0 + 0.8 * float(f.get("heft", 0.0))))
	return roundi(limit * wet * impulse * (.27 if f.get("block",false) else 1.))


## Deslocamento e intensidade são funções do instante do replay. Os índices
## ficam separados dos das gotas maiores para evitar trajetórias duplicadas.
static func _spray_sample(f: Dictionary, i: int) -> Vector4:
	var sd := int(f.seed)
	var t := float(f.t) - .005 - .024 * _hash01(sd,i+923)
	var life := .14 + .17 * _hash01(sd,i+1259)
	if t <= 0. or t >= life:
		return Vector4.ZERO
	var drag := 8.1 + 6.5 * _hash01(sd,i+2115)
	var shift := _sweat_flight(_sweat_velocity(f,i+128,.025), t, drag)
	if shift.y >= float(f.y)-.02:
		return Vector4.ZERO
	var a := smoothstep(0.,.017,t) * (1.-smoothstep(.17*life,life,t))
	a *= .65 + .24*cos(t*66. + float(i)*.7 + sd)
	return Vector4(shift.x, shift.y, shift.z, a)


## O mesmo lote de gotas é desenhado em dois planos. O índice de cada
## gota determina o tamanho, o arrasto e a direção, sem novos sorteios.
func _draw_sweat_pass(behind: bool) -> void:
	if AppSettings.reduce_motion:
		return
	var verts := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for f: Dictionary in _fx:
		if f.kind != "sweat":
			continue
		var wet := float(f.get("water", 0.0))
		var sd := int(f.seed)
		var elapsed := float(f.t)
		var blocked := bool(f.get("block", false))
		for i in _spray_count(f,_quality_level):
			if ((i >> 1) % 2 == 0) != behind:
				continue
			var mist := _spray_sample(f,i)
			if mist.w <= 0.:
				continue
			var spot := _liquid_pos(f,mist.x,float(f.y)-mist.y,float(f.get("depth",0.))+mist.z)
			_water_bead(verts,colors,indices,spot,spot,maxf(.60/_vzd,_U*(.009+.010*float(f.get("heft",0.)))),mist.w)
		var heft := float(f.get("heft", 0.0))
		var count := clampi(roundi(1.0 + wet * minf(1.0, float(f.pw)) * (53.0 + 62.0 * heft)), 2, 96)
		if _quality_level == FightQuality.PERFORMANCE:
			count = mini(count,24)
		for i in count:
			if ((i >> 1) % 2 == 0) != behind:
				continue
			# A gota menor se desprende da maior e desacelera mais no ar.
			var group := i >> 1
			var small := i % 2 != 0
			# Um par nasce no mesmo ponto. A gotícula leve se solta
			# alguns milissegundos depois e perde mais velocidade.
			var t := elapsed - 0.012 * _hash01(sd, group + 38) - (0.009 if small else 0.0)
			if t <= 0.0:
				continue
			var mass := _hash01(sd, group + 11) * (0.43 if small else 1.0)
			var life := lerpf(0.23, 0.64, mass) * (0.64 if blocked else 1.0 + 0.62 * heft)
			if t >= life:
				continue
			var drag := lerpf(7.3, 1.8, mass) * (1.0 - 0.36 * heft)
			var flow := _sweat_velocity(f, i, mass)
			var shift := _sweat_flight(flow, t, drag)
			var height := float(f.y) - shift.y
			if height <= 0.0:
				continue
			var depth := float(f.get("depth", 0.0))
			var q := _liquid_pos(f, shift.x, height, depth + shift.z)
			# Tempo curto de exposição. Calculamos as duas pontas do
			# rastro no mesmo espaço tridimensional da transmissão.
			var tail := _sweat_flight(flow, maxf(0.0, t - 0.0024 - 0.0015 * mass), drag)
			var prev := _liquid_pos(f, tail.x, float(f.y) - tail.y, depth + tail.z)
			var opacity := (0.53 + 0.39 * wet) * (1.0 - smoothstep(0.18 * life, life, t))
			var sparkle := 0.84 + 0.16 * cos(48.0 * t + sd + i * 0.83)
			opacity *= smoothstep(0.0, 0.019, t) * sparkle * (0.78 if small else 1.0)
			var ratio := _lens_distance / (_lens_distance + depth + shift.z)
			var rad := maxf(0.78 / _vzd, _U * (0.0067 + 0.015 * mass) * (1.0 + 1.15 * heft) * ratio)
			_water_bead(verts, colors, indices, q, prev, rad, opacity)
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_ci.get_canvas_item(), indices, verts, colors)


static func _sweat_flight(v: Vector3, t: float, drag: float) -> Vector3:
	var travel := (1.0 - exp(-drag * t)) / drag
	return v * travel + Vector3(0.0, (t - travel) * GRAVITY / drag, 0.0)


## O brilho fica junto à borda de cima e perde intensidade até a cauda.
## Uma malha por plano, inclusive quando vários golpes estão no ar.
static func _water_bead(verts: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, q: Vector2, prev: Vector2, radius: float, alpha: float) -> void:
	var first := verts.size()
	var axis := (q - prev).normalized()
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var side := axis.orthogonal() * radius * 1.23
	# Independente do sentido do voo, o lado que reflete o teto
	# fica acima e a borda inferior recebe o tom frio da arena.
	if side.y > 0.0:
		side = -side
	var tip := axis * radius * 1.4
	verts.append(q - Vector2(0.17, 0.31) * radius)
	verts.append(q + tip)
	verts.append(q + side)
	verts.append(prev + side * 0.71)
	verts.append(prev - tip)
	verts.append(prev - side * 0.71)
	verts.append(q - side)
	colors.append(Color(1.0, 0.992, 0.957, alpha))
	colors.append(Color(0.74, 0.86, 0.96, 0.12 * alpha))
	colors.append(Color(0.91, 0.95, 1.0, 0.44 * alpha))
	colors.append(Color(0.84, 0.92, 0.99, 0.09 * alpha))
	colors.append(Color(0.7, 0.82, 0.95, 0.0))
	colors.append(Color(0.72, 0.82, 0.94, 0.06 * alpha))
	colors.append(Color(0.16, 0.27, 0.41, 0.28 * alpha))
	for k in range(1, 7):
		indices.append(first)
		indices.append(first + k)
		indices.append(first + (1 if k == 6 else k + 1))


## A noite é de um circuito com emblema desenhado (e não do UFC licenciado)?
func _emblem() -> bool:
	return _mark == null and _brand_tv == null and OrgEmblems.has(_org_key)
