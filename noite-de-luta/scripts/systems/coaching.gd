extends RefCounted
## Trabalho individual. Só existe quando o jogador contrata o pacote. O vínculo pertence
## a quem dá a aula e usa o mesmo dicionário de staff que a equipe já guarda no save.
## Não usa sorteios nem refaz o treino. O adicional incide no ganho real de uma habilidade.

const SESSIONS := 4
const LIMIT := 3
const FATIGUE := 4
const SKILLS := {
	"striking": ["maos", "chutes", "defesa", "movimentacao", "clinch"],
	"boxe": ["maos", "defesa", "movimentacao", "potencia"],
	"muaythai": ["clinch", "chutes", "defesa"],
	"wrestling": ["queda", "def_queda", "por_cima"],
	"jiujitsu": ["por_baixo", "finalizacao", "def_finalizacao"],
	"fisico": ["cardio", "forca", "velocidade"],
	"assistente": ["qi", "movimentacao", "defesa"],
}


static func mentor(t: Team, fid: int) -> Dictionary:
	for s: Dictionary in t.staff:
		if s.has("lesson") and int(s.lesson.fid) == fid:
			return s
	return {}


static func active(t: Team) -> int:
	var n := 0
	for s: Dictionary in t.staff:
		if s.has("lesson"):
			n += 1
	return n


static func available(s: Dictionary, week: int = -1) -> bool:
	return not s.has("course") and not s.has("lesson") and (week < 0 or int(s.get("group", {}).get("week", -1)) != week)


static func room(s: Dictionary) -> String:
	match String(s.role):
		"wrestling", "jiujitsu": return "tatame"
		"fisico": return "fisico"
		"assistente": return "video"
	return "ringue"


static func rating(s: Dictionary) -> int:
	if s.role == "assistente":
		return int(Assistant.attrs_of(s).treino)
	return int(s.quality)


static func price(s: Dictionary, hard: bool) -> float:
	return snappedf(500.0 + rating(s) * 12.0 + (600.0 if hard else 0.0), 100.0)


static func bonus(t: Team, s: Dictionary, hard: bool) -> int:
	return 25 + roundi(0.6 * rating(s)) + Facilities.level(t, room(s)) * 8 + (35 if hard else 0)


static func paused(w: GameWorld, f: Fighter) -> String:
	if not w.is_user_fighter(f) or f.retired:
		return I18n.t("Fora da equipe")
	if not f.injury.is_empty():
		return I18n.t("Lesão")
	if int(f.training.get("off", -1)) == w.week:
		return I18n.t("Folga")
	var b := Camp.bout_of(w, f)
	if f.last_fight_week == w.week or (b != null and b.week == w.week):
		return I18n.t("Semana da luta")
	if Camp.in_window(w, f) and Camp.place_of(f.camp) != "casa":
		return I18n.t("Camp fora de casa")
	return ""


static func can_push(w: GameWorld, f: Fighter) -> bool:
	return f.condition >= 75.0 and Camp.intensity_for(f) > 0 and (not Camp.in_window(w, f) or Camp.weeks_left(w, f) > Camp.TAPER_WEEKS)


static func can_gain(f: Fighter, skill: String) -> bool:
	var cap := Development.skill_ceiling(f, skill)
	if skill in ["velocidade", "potencia"]:
		cap = AttrModel.innate_cap(f, skill, cap)
	return f.level() < f.potential and f.a(skill) + 1.0 <= cap


static func start(w: GameWorld, s: Dictionary, f: Fighter, skill: String, hard: bool) -> String:
	var t := w.user_team()
	if t == null or w.is_president() or not t.staff.has(s) or not available(s, w.week) or not w.is_user_fighter(f) or f.retired:
		return I18n.t("Atleta ou profissional indisponível.")
	if not mentor(t, f.id).is_empty() or active(t) >= Facilities.lesson_slots(t):
		return I18n.t("Sem horário livre para esse treino.")
	if not skill in SKILLS.get(s.role, []) or not can_gain(f, skill):
		return I18n.t("Escolha outra habilidade. Esta já atingiu o limite de treino.")
	var cost := price(s, hard)
	if t.balance < cost:
		return I18n.t("Caixa insuficiente.")
	t.add_money(w.week, I18n.t("Treino individual de %s") % f.short_name(), -cost)
	s.lesson = {"fid": f.id, "skill": skill, "hard": hard, "n": 0, "extra": 0.0, "cost": cost, "week": -1}
	return ""


static func refund(s: Dictionary) -> float:
	return float(s.lesson.cost) * (SESSIONS - int(s.lesson.n)) / float(SESSIONS) if s.has("lesson") else 0.0


## A troca acerta somente a diferença das aulas ainda não dadas. O reembolso
## usa a nova tarifa a partir de então. Alternar duas vezes preserva o caixa.
static func adjustment(s: Dictionary) -> float:
	var d: Dictionary = s.lesson
	return (price(s, not bool(d.hard)) - float(d.cost)) * (SESSIONS - int(d.n)) / float(SESSIONS)


static func switch_load(w: GameWorld, s: Dictionary) -> String:
	var t := w.user_team()
	if not s.has("lesson") or t == null or not t.staff.has(s) or w.is_president():
		return I18n.t("Ciclo encerrado.")
	var delta := adjustment(s)
	if delta > 0.0 and t.balance < delta:
		return I18n.t("Caixa insuficiente.")
	s.lesson.hard = not bool(s.lesson.hard)
	s.lesson.cost = price(s, s.lesson.hard)
	t.add_money(w.week, I18n.t("Ajuste de treino com %s") % s.name, -delta)
	return ""


static func cancel(w: GameWorld, s: Dictionary) -> void:
	if not s.has("lesson") or not w.user_team().staff.has(s):
		return
	w.user_team().add_money(w.week, I18n.t("Devolução de sessões com %s") % s.name, refund(s))
	s.erase("lesson")


## Só avança nas semanas em que Development realmente deu o treino. A preparação
## desacelera antes da luta e com fadiga. Nunca atravessa o teto natural do atleta.
static func session(w: GameWorld, f: Fighter, t: Team) -> Dictionary:
	var s := mentor(t, f.id)
	if s.is_empty() or int(s.lesson.week) == w.week or not paused(w, f).is_empty():
		return {}
	if not can_gain(f, s.lesson.skill):
		cancel(w, s)
		w.add_news("equipe", I18n.t("%s atingiu o limite de treino. As sessões restantes foram devolvidas.") % f.short_name(), [f.id], true)
		return {}
	var hard := bool(s.lesson.hard) and can_push(w, f)
	return {"staff": s, "skill": s.lesson.skill, "k": 0.01 * bonus(t, s, hard), "hard": hard}


static func finish(w: GameWorld, f: Fighter, lesson: Dictionary, extra: float) -> void:
	var s: Dictionary = lesson.staff
	var d: Dictionary = s.lesson
	d.week = w.week
	d.n = int(d.n) + 1
	d.extra = float(d.extra) + extra
	if lesson.hard:
		f.condition = maxf(55.0, f.condition - FATIGUE)
	if int(d.n) < SESSIONS:
		return
	s.report = {"fighter": f.short_name(), "skill": d.skill, "extra": snappedf(float(d.extra), 0.001), "week": w.week}
	s.erase("lesson")
	w.add_news("equipe", I18n.t("%s completou quatro sessões com %s. Progresso extra em %s de %s.") % [f.short_name(), s.name, Fighter.ATTR_NAMES[d.skill], Fmt.dec(float(d.extra), 2)], [f.id], true)


## Formação da comissão. A capacitação ocupa o horário individual, sem impedir
## o trabalho normal. O aumento permanente entra na folha só depois da prova.
static func course(s: Dictionary, key: String) -> Dictionary:
	var rank := int(s.get("diplomas", 0))
	if rank >= LIMIT:
		return {}
	var assistant: bool = s.role == "assistente"
	if (assistant and key not in Assistant.ATTRS) or (not assistant and key != "quality"):
		return {}
	var current := int(Assistant.attrs_of(s)[key]) if assistant else int(s.quality)
	var target := mini(98, current + (10 if assistant else 5))
	if target <= current:
		return {}
	return {"key": key, "from": current, "to": target, "weeks": 4 + 2 * rank, "n": 0,
		"cost": 2500.0 + rank * 2000.0 + current * 50.0, "raise": 50.0 + 50.0 * rank}


static func enroll(w: GameWorld, s: Dictionary, key: String) -> String:
	var t := w.user_team()
	if t == null or w.is_president() or not t.staff.has(s) or not available(s, w.week):
		return I18n.t("Profissional indisponível.")
	var plan := course(s, key)
	if plan.is_empty():
		return I18n.t("Formação concluída.")
	if t.balance < float(plan.cost):
		return I18n.t("Caixa insuficiente.")
	t.add_money(w.week, I18n.t("Curso de %s") % s.name, -float(plan.cost))
	s.course = plan
	return ""


static func week(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null or w.is_president():
		return
	for s: Dictionary in t.staff:
		if s.has("lesson"):
			var f := w.fighter(int(s.lesson.fid))
			if not w.is_user_fighter(f) or f.retired:
				cancel(w, s)
		if not s.has("course"):
			continue
		var plan: Dictionary = s.course
		plan.n = int(plan.n) + 1
		if int(plan.n) < int(plan.weeks):
			continue
		if s.role == "assistente":
			var attrs := Assistant.attrs_of(s)
			attrs[plan.key] = int(plan.to)
			s.attrs = attrs
			var sum := 0
			for key: String in Assistant.ATTRS:
				sum += int(attrs[key])
			s.quality = roundf(float(sum) / Assistant.ATTRS.size())
		else:
			s.quality = float(plan.to)
		s.diplomas = int(s.get("diplomas", 0)) + 1
		s.wage = float(s.wage) + float(plan.raise)
		s.erase("course")
		var area := String(Assistant.ATTR_NAMES.get(plan.key, I18n.t("Qualidade")))
		var msg := I18n.t("%s concluiu o curso. %s subiu de %d para %d. Novo salário de %s por semana.") % [s.name, area, int(plan.from), int(plan.to), Fmt.money(s.wage)]
		w.add_news("equipe", msg, [], true)
		if s.role == "assistente":
			Assistant.log_line(w, msg, 1, "academia")
