class_name Facilities
extends RefCounted
## A estrutura da academia do jogador: oito partes que crescem em obras, de uma sala alugada a um
## centro de alto rendimento. Cada nível custa caro, leva semanas de obra (uma por vez), aumenta a
## manutenção da semana e muda o jogo de verdade: mais alunos, treino que rende mais, menos lesão,
## estrangeiro que topa vir morar e treinar aqui. As equipes rivais não têm obra: a reputação faz
## as vezes da estrutura delas.

const KEYS := ["tatame", "ringue", "fisico", "recup", "aloja", "video", "nutri", "midia"]
const MAX := 3
## Soma de todos os níveis no máximo (8 partes × 3).
const MAX_TOTAL := 24

## name: a parte; levels: como ela fica em cada nível (0 a 3); cost/weeks/upkeep: do nível 1 ao 3.
const DEF := {
	"tatame": {"name": "Tatame e salas", "levels": ["Uma sala alugada", "Tatame grande", "Duas salas e vestiário", "Galpão com três áreas"],
		"cost": [30000.0, 90000.0, 250000.0], "weeks": [2, 4, 6], "upkeep": [150.0, 350.0, 700.0]},
	"ringue": {"name": "Ringue e octógono", "levels": ["Sparring no tatame", "Ringue de boxe", "Ringue e octógono", "Octógono oficial com luz de evento"],
		"cost": [45000.0, 140000.0, 380000.0], "weeks": [3, 5, 8], "upkeep": [100.0, 250.0, 500.0]},
	"fisico": {"name": "Preparação física", "levels": ["Corda e peso do corpo", "Sala de musculação", "Musculação e cardio", "Laboratório de desempenho"],
		"cost": [35000.0, 110000.0, 300000.0], "weeks": [2, 4, 6], "upkeep": [100.0, 250.0, 500.0]},
	"recup": {"name": "Recuperação", "levels": ["Gelo no balde", "Maca de fisioterapia", "Fisioterapia e banheira de gelo", "Centro de recuperação com sauna"],
		"cost": [40000.0, 130000.0, 350000.0], "weeks": [2, 4, 7], "upkeep": [120.0, 300.0, 600.0]},
	"aloja": {"name": "Alojamento", "levels": ["Sem alojamento", "Quarto com beliches", "Casa dos atletas", "Alojamento com refeitório"],
		"cost": [60000.0, 160000.0, 400000.0], "weeks": [4, 6, 9], "upkeep": [200.0, 450.0, 800.0]},
	"video": {"name": "Sala de vídeo", "levels": ["Celular e paciência", "TV e notebook no canto", "Sala de análise com telão", "Análise com dados de cada luta"],
		"cost": [20000.0, 70000.0, 190000.0], "weeks": [1, 3, 5], "upkeep": [80.0, 200.0, 420.0]},
	"nutri": {"name": "Nutrição", "levels": ["Cada um come o que dá", "Nutricionista uma vez por semana", "Cozinha com cardápio dos atletas", "Laboratório de nutrição e hidratação"],
		"cost": [25000.0, 80000.0, 220000.0], "weeks": [1, 3, 5], "upkeep": [150.0, 350.0, 650.0]},
	"midia": {"name": "Estúdio de mídia", "levels": ["Fotos de celular", "Redes sociais com fotógrafo", "Estúdio de vídeo e podcast", "Produtora própria"],
		"cost": [18000.0, 65000.0, 180000.0], "weeks": [1, 3, 5], "upkeep": [100.0, 260.0, 520.0]},
}

## Especialidade da casa: o que a academia ensina melhor (como as escolas de verdade, de trocação,
## de wrestling ou de jiu-jítsu). Mexe no rendimento do treino por área e na procura de alunos.
## Trocar custa e leva um mês para a casa se acostumar (meia vantagem nesse tempo).
const SPECS := {
	"completo": {"name": "MMA completo", "help": "Um pouco melhor em tudo, sem ponto fraco.", "k": {"st": 1.03, "wr": 1.03, "jj": 1.03, "ph": 1.0}, "demand": 1.0},
	"trocacao": {"name": "Escola de trocação", "help": "Boxe, muay thai e chute: a casa forma trocadores. Chão fica para trás.", "k": {"st": 1.12, "wr": 0.96, "jj": 0.96, "ph": 1.0}, "demand": 1.06},
	"wrestling": {"name": "Escola de wrestling", "help": "Queda, controle e pressão na grade. Quem chega aqui aprende a derrubar.", "k": {"st": 0.96, "wr": 1.12, "jj": 0.98, "ph": 1.03}, "demand": 0.94},
	"jiujitsu": {"name": "Escola de jiu-jítsu", "help": "Finalização e jogo por baixo. Enche o tatame de alunos.", "k": {"st": 0.96, "wr": 0.98, "jj": 1.12, "ph": 1.0}, "demand": 1.12},
	"fisico": {"name": "Escola de preparo físico", "help": "Atleta forte, rápido e com fôlego. Técnica no ritmo normal.", "k": {"st": 0.99, "wr": 0.99, "jj": 0.99, "ph": 1.14}, "demand": 1.03},
}
const SPEC_ORDER := ["completo", "trocacao", "wrestling", "jiujitsu", "fisico"]
const SPEC_COST := 15000.0
const SPEC_WEEKS := 4

## Porte da academia pela soma dos níveis (0 a 15).
const TIERS := [[0, "Academia de bairro"], [4, "Academia de luta"], [9, "Centro de treinamento"], [15, "Centro de alto rendimento"], [21, "Referência mundial"]]


static func level(t: Team, key: String) -> int:
	if t == null or not t.is_user:
		return 0
	return clampi(int(t.facilities.get(key, 0)), 0, MAX)


static func total(t: Team) -> int:
	var n := 0
	for k: String in KEYS:
		n += level(t, k)
	return n


## Peso de uma parte na reputação e no porte (as três novas da 1.50 contam igual).
static func max_total() -> int:
	return MAX_TOTAL


static func tier_name(t: Team) -> String:
	var n := total(t)
	var out := String(TIERS[0][1])
	for it: Array in TIERS:
		if n >= int(it[0]):
			out = String(it[1])
	return out


static func part_name(key: String) -> String:
	return String(DEF[key]["name"])


static func level_name(key: String, lvl: int) -> String:
	return String((DEF[key]["levels"] as Array)[clampi(lvl, 0, MAX)])


static func cost(key: String, lvl: int) -> float:
	return float((DEF[key]["cost"] as Array)[clampi(lvl - 1, 0, MAX - 1)])


static func weeks(key: String, lvl: int) -> int:
	return int((DEF[key]["weeks"] as Array)[clampi(lvl - 1, 0, MAX - 1)])


## Manutenção de uma parte no nível `lvl`, por semana (0 no nível 0).
static func upkeep_of(key: String, lvl: int) -> float:
	return float((DEF[key]["upkeep"] as Array)[lvl - 1]) if lvl > 0 else 0.0


## Manutenção da estrutura por semana (luz, limpeza, equipamento, aluguel do espaço maior).
static func upkeep(t: Team) -> float:
	var s := 0.0
	for k: String in KEYS:
		s += upkeep_of(k, level(t, k))
	return s


## A obra em andamento: {"key", "left", "to"} ou vazio.
static func work(t: Team) -> Dictionary:
	return t.works if t != null else {}


## Por que a obra não pode começar agora ("" = pode).
static func block_reason(w: GameWorld, key: String) -> String:
	var t := w.user_team()
	var lv := level(t, key)
	if lv >= MAX:
		return "Já está no máximo."
	if not t.works.is_empty():
		return "Já tem uma obra andando: %s." % part_name(String(t.works["key"])).to_lower()
	if t.balance < cost(key, lv + 1):
		return "Falta caixa: a obra custa %s." % Fmt.money(cost(key, lv + 1))
	return ""


static func start(w: GameWorld, key: String) -> String:
	var why := block_reason(w, key)
	if why != "":
		return why
	var t := w.user_team()
	var to := level(t, key) + 1
	t.add_money(w.week, "Obra: %s" % level_name(key, to).to_lower(), -cost(key, to))
	t.works = {"key": key, "left": weeks(key, to), "to": to}
	w.add_news("equipe", "Começou a obra na %s: %s, pronta em %s." % [t.name, level_name(key, to).to_lower(), Fmt.plural(weeks(key, to), "semana", "semanas")], [], true)
	return ""


## Semanal: a obra anda; pronta, a academia ganha a parte nova e um pouco de nome.
static func week(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null or w.is_president():
		return
	if spec_settling(t) > 0:
		t.facilities["_spec_left"] = spec_settling(t) - 1
	if t.works.is_empty():
		return
	t.works["left"] = int(t.works["left"]) - 1
	if int(t.works["left"]) > 0:
		return
	var key := String(t.works["key"])
	var to := int(t.works["to"])
	t.facilities[key] = to
	t.works = {}
	t.reputation = clampf(t.reputation + 0.4 + to * 0.3, 0.0, 100.0)
	w.add_news("equipe", "Obra pronta: %s. A %s agora é %s." % [level_name(key, to), t.name, tier_name(t).to_lower()], [], true)


# --- O que cada parte muda no jogo ---------------------------------------------------------------

## Uma turma individual simultânea por área de tatame, contando a sala inicial.
static func lesson_slots(t: Team) -> int:
	return 1 + level(t, "tatame")


## Alunos a mais que a casa atende e quanto a procura e a mensalidade sobem.
static func student_room(t: Team) -> float:
	return 35.0 * level(t, "tatame")


static func demand_k(t: Team) -> float:
	return (1.0 + 0.08 * level(t, "tatame") + 0.015 * total(t) + 0.05 * level(t, "midia")) * spec_demand_k(t)


static func fee_k(t: Team) -> float:
	return 1.0 + 0.1 * level(t, "tatame") + 0.015 * total(t)


## Treino técnico (ringue e octógono) e físico (preparação física): quanto rende a mais, com a
## especialidade da casa.
static func train_k(t: Team, group: String) -> float:
	var base := 1.0 + 0.15 * level(t, "fisico") if group == "ph" else 1.0 + 0.12 * level(t, "ringue")
	return base * spec_k(t, group)


# --- Especialidade ---------------------------------------------------------------------------

static func spec(t: Team) -> String:
	if t == null or not t.is_user or not SPECS.has(t.spec):
		return "completo"
	return t.spec


static func spec_name(key: String) -> String:
	return String((SPECS.get(key, SPECS["completo"]) as Dictionary)["name"])


## Semanas que faltam para a especialidade nova valer inteira (0 = já vale).
static func spec_settling(t: Team) -> int:
	return maxi(0, int(t.facilities.get("_spec_left", 0))) if t != null else 0


static func spec_k(t: Team, group: String) -> float:
	var k := float(((SPECS[spec(t)] as Dictionary)["k"] as Dictionary).get(group, 1.0))
	if spec_settling(t) > 0:
		k = lerpf(1.0, k, 0.5)
	return k


static func spec_demand_k(t: Team) -> float:
	return float((SPECS[spec(t)] as Dictionary)["demand"])


## Troca a especialidade ("" = trocou; senão, o motivo).
static func set_spec(w: GameWorld, key: String) -> String:
	var t := w.user_team()
	if not SPECS.has(key) or spec(t) == key:
		return ""
	var first := not t.facilities.has("_spec_left")
	if not first and t.balance < SPEC_COST:
		return "Falta caixa: mudar a casa custa %s." % Fmt.money(SPEC_COST)
	if not first:
		t.add_money(w.week, "Nova especialidade: %s" % spec_name(key).to_lower(), -SPEC_COST)
	t.spec = key
	t.facilities["_spec_left"] = 0 if first else SPEC_WEEKS
	w.add_news("equipe", "A %s agora é %s." % [t.name, spec_name(key).to_lower()], [], true)
	return ""


## Camp: sparring de verdade rende mais forma por semana.
static func camp_k(t: Team) -> float:
	return 1.0 + 0.07 * level(t, "ringue") + 0.03 * level(t, "fisico")


## Peso: a preparação física e a nutrição ajudam a bater o peso sem sofrer.
static func cut_k(t: Team) -> float:
	return maxf(0.3, 1.0 - 0.15 * level(t, "fisico") - 0.12 * level(t, "nutri"))


## Lesão de treino (multiplica o risco) e recuperação (condição a mais por semana).
static func injury_k(t: Team) -> float:
	return 1.0 - 0.15 * level(t, "recup")


static func recovery_bonus(t: Team) -> float:
	return 1.5 * level(t, "recup") + 0.5 * level(t, "nutri")


## Sala de vídeo: o camp que estuda o adversário rende mais (multiplica o ganho do foco "plano").
static func video_k(t: Team) -> float:
	return 1.0 + 0.12 * level(t, "video")


## Estúdio de mídia: os patrocínios da casa e dos atletas valem mais.
static func media_k(t: Team) -> float:
	return 1.0 + 0.08 * level(t, "midia")


static func heal_chance(t: Team) -> float:
	return 0.08 * level(t, "recup")


## Alojamento: quem vem de fora (outro país, outra cidade) topa morar e treinar aqui.
static func lodging_bonus(t: Team) -> float:
	return 0.05 * level(t, "aloja")


## Mensalidade cheia de um atleta da equipe, por semana: treinar com a equipe de luta custa mais
## que a turma, e a estrutura melhor cobra mais.
const ATHLETE_FEE := 150.0

static func athlete_fee(t: Team) -> float:
	return snappedf(ATHLETE_FEE * (1.0 + 0.075 * total(t)), 5.0)


## O que a parte faz agora, em uma linha.
static func effect_text(t: Team, key: String) -> String:
	var lv := level(t, key)
	match key:
		"tatame":
			return "+%d alunos atendidos, mensalidade %+d%%" % [int(student_room(t)), int(round((fee_k(t) - 1.0) * 100.0))] if lv > 0 else "A casa atende só o que o staff dá conta"
		"ringue":
			return "Treino técnico e camp rendem %+d%%" % int(round((train_k(t, "st") - 1.0) * 100.0)) if lv > 0 else "Sparring improvisado: treino técnico sem bônus"
		"fisico":
			return "Físico rende %+d%%, menos sofrimento no peso" % int(round((train_k(t, "ph") - 1.0) * 100.0)) if lv > 0 else "Físico sem bônus, corte de peso por conta própria"
		"recup":
			return "Lesão de treino %d%% menor, volta mais rápido" % int(round((1.0 - injury_k(t)) * 100.0)) if lv > 0 else "Lesão e cansaço sem ajuda"
		"aloja":
			return "Quem vem de fora assina mais fácil" if lv > 0 else "Estrangeiro e gente de outra cidade pensam duas vezes"
		"video":
			return "Camp de estudo do adversário rende %+d%%" % int(round((video_k(t) - 1.0) * 100.0)) if lv > 0 else "Estudar o adversário rende o básico"
		"nutri":
			return "Corte de peso mais leve, recupera mais rápido" if lv > 0 else "Dieta por conta de cada um"
		"midia":
			return "Patrocínios %+d%%, mais gente quer treinar aqui" % int(round((media_k(t) - 1.0) * 100.0)) if lv > 0 else "Ninguém vê o que acontece na casa"
	return ""


## Prévia incremental da próxima obra. Não altera a equipe para simular a compra.
static func upgrade_text(key: String, next: int) -> String:
	match key:
		"tatame":
			return I18n.t("+35 alunos e %d horários individuais ao todo") % (1 + next)
		"ringue":
			return I18n.t("+12% de treino técnico e +7% no camp")
		"fisico":
			return I18n.t("+15% de treino físico e +3% no camp")
		"recup":
			return I18n.t("Risco de lesão no treino −%d%% ao todo") % (15 * next)
		"aloja":
			return I18n.t("Mais facilidade para trazer atletas de fora")
		"video":
			return I18n.t("Estudo do rival +%d%% ao todo") % (12 * next)
		"nutri":
			return I18n.t("+0,5 de recuperação por semana e corte de peso mais seguro")
		"midia":
			return I18n.t("Patrocínios +%d%% ao todo") % (8 * next)
	return ""
