extends RefCounted
## Turmas práticas conduzidas pela comissão. O último encontro guarda só
## valores simples nos dicionários de treino e de staff já salvos pela equipe.
const Coach := preload("res://scripts/systems/coaching.gd")
const SUPPORT := {
	"fisio": "descanso",
	"nutri": "reposicao",
	"psicologo": "confianca",
}
const TITLES := {
	"striking": "Trocação em dupla", "boxe": "Escola de boxe", "muaythai": "Muay thai",
	"wrestling": "Luta olímpica", "jiujitsu": "Jiu-jítsu", "fisico": "Preparação física",
	"assistente": "Análise de vídeo", "nutri": "Reposição", "fisio": "Recuperação ativa", "psicologo": "Dinâmica de grupo"
}


static func keys(s: Dictionary) -> Array:
	if SUPPORT.has(s.role):
		return [SUPPORT[s.role]]
	return Coach.SKILLS.get(s.role, [])


static func label(skill: String) -> String:
	match skill:
		"descanso": return I18n.t("Recuperação")
		"reposicao": return I18n.t("Reposição")
		"confianca": return I18n.t("Confiança")
	return I18n.t(Fighter.ATTR_NAMES.get(skill, skill))


static func room(s: Dictionary) -> String:
	match String(s.role):
		"fisio": return "recup"
		"nutri": return "nutri"
		"psicologo": return "video"
	return Coach.room(s)


static func capacity(t: Team, s: Dictionary) -> int:
	return 2 + Facilities.level(t, room(s))


static func charge(s: Dictionary, n: int) -> int:
	return 80 + 2 * Coach.rating(s) + 50 * n


static func lead_block(w: GameWorld, s: Dictionary) -> String:
	if w.is_president() or s.is_empty() or not is_same(w.user_team().staff_of(s.role), s) or keys(s).is_empty():
		return I18n.t("Profissional indisponível")
	if int(s.get("group", {}).get("week", -1)) == w.week:
		return I18n.t("Turma concluída nesta semana")
	if s.has("course"):
		return I18n.t("Em formação")
	if s.has("lesson"):
		return I18n.t("Horário individual ocupado")
	return ""


static func lock(w: GameWorld, f: Fighter, skill: String) -> String:
	if f == null or f != w.fighter(f.id) or not w.is_user_fighter(f) or f.retired:
		return I18n.t("Fora da equipe")
	if int(f.training.get("group", {}).get("week", -1)) == w.week:
		return I18n.t("Já participou nesta semana")
	var block := Coach.paused(w, f)
	if not block.is_empty():
		return block
	if skill == "confianca":
		return "" if f.morale < 100.0 else I18n.t("Moral no máximo")
	if skill in ["reposicao", "descanso"]:
		return "" if f.condition < 100.0 else I18n.t("Condição no máximo")
	if not Coach.can_push(w, f) or Doping.suspended(f) or f.conc_until > w.week or f.rest_until > w.week:
		return I18n.t("Carga reduzida")
	if not Coach.can_gain(f, skill):
		return I18n.t("Habilidade no limite")
	return ""


## Continuar com a mesma pessoa e o mesmo fundamento, semana após semana,
## ajuda a turma a progredir. Uma turma cheia divide a atenção do professor.
static func forecast(w: GameWorld, s: Dictionary, f: Fighter, key: String, n: int) -> Dictionary:
	var prev: Dictionary = f.training.get("group", {})
	var streak := 1
	if int(prev.get("week", -2)) == w.week - 1 and int(prev.id) == int(s.id) and prev.skill == key:
		streak = mini(4, int(prev.streak) + 1)
	var t := w.user_team()
	var q := float(Coach.rating(s)) / 100.0
	var level := Facilities.level(t, room(s))
	var factor := (0.8 + q * 0.55) * (1.0 + 0.08 * level + 0.07 * (streak - 1)) / (1.0 + 0.10 * (n - 1))
	var result := {"id": s.id, "week": w.week, "skill": key, "streak": streak, "condition": 0.0, "morale": 0.0, "gain": 0.0}
	if key == "confianca":
		result.morale = minf(100.0 - f.morale, roundf(4.0 * factor))
	elif key in ["reposicao", "descanso"]:
		result.condition = minf(100.0 - f.condition, roundf((3.0 if key == "reposicao" else 4.0) * factor))
		if key == "reposicao":
			result.morale = minf(100.0 - f.morale, 1.0)
	else:
		result.condition = -1.0 if s.role == "assistente" else -2.0
		result.gain = snappedf(0.048 * factor * Crew.train_k(w, f), 0.0001)
	return result


static func reason(w: GameWorld, s: Dictionary, key: String, people: Array) -> String:
	var lead := lead_block(w, s)
	if lead != "":
		return lead
	if key not in keys(s):
		return I18n.t("Habilidade fora da especialidade")
	if people.size() < 1 or people.size() > capacity(w.user_team(), s):
		return I18n.t("Confira o tamanho da turma")
	var seen := {}
	for f: Fighter in people:
		var status := lock(w, f, key)
		if status != "":
			return status
		if seen.has(f.id):
			return I18n.t("Atleta repetido")
		seen[f.id] = true
	if w.user_team().balance < charge(s, people.size()):
		return I18n.t("Caixa insuficiente")
	return ""


static func hold(w: GameWorld, s: Dictionary, key: String, people: Array) -> String:
	var why := reason(w, s, key, people)
	if why != "":
		return why
	var t := w.user_team()
	var fee := charge(s, people.size())
	t.add_money(w.week, I18n.t("Turma de %s") % s.name, -fee)
	var rows := []
	for f: Fighter in people:
		var d := forecast(w, s, f, key, people.size())
		f.morale += float(d.morale)
		f.condition += float(d.condition)
		if d.gain > 0.0:
			var total := float(f.progress.get(key, 0.0)) + float(d.gain)
			if total >= 1.0:
				f.attrs[key] = f.a(key) + 1.0
				Evolution.note(w, f, key, 1.0, "treino")
				total -= 1.0
			f.progress[key] = snappedf(total, 0.0001)
		f.training.group = d
		rows.append({"id": f.id, "name": f.short_name(), "condition": d.condition, "morale": d.morale, "gain": d.gain})
	var count := int(s.get("group", {}).get("count", 0))
	s.group = {"week": w.week, "skill": key, "fee": fee, "rows": rows, "count": count + 1}
	return ""


## Sugere o exercício que aproveita mais vagas. Desempate pela maior
## necessidade média. O jogador ainda escolhe os participantes e confirma.
static func suggest(w: GameWorld, s: Dictionary) -> Dictionary:
	if lead_block(w, s) != "":
		return {}
	var best := {}
	var maximum := -1.0
	var roster := w.user_fighters()
	for key: String in keys(s):
		var candidates := []
		for f: Fighter in roster:
			if lock(w, f, key) == "":
				var need := 100.0 - f.a(key) if not SUPPORT.has(s.role) else 100.0 - (f.morale if key == "confianca" else f.condition)
				candidates.append([f, need])
		if candidates.is_empty():
			continue
		candidates.sort_custom(func(a: Array, b: Array): return a[1] > b[1])
		var people := []
		var score := 0.0
		for c: Array in candidates.slice(0, capacity(w.user_team(), s)):
			score += 1.0 + c[1] * 0.001
			people.append(c[0])
		if score > maximum:
			maximum = score
			best = {"lead": s, "key": key, "people": people}
	return best
