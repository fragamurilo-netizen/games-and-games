extends RefCounted
## Virar a semana do atleta, de qualquer tela: as mesmas perguntas (decisão ou proposta vencendo, luta marcada) e a
## mesma conta em segundo plano.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Cs := preload("res://scripts/systems/athlete_contender.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const SHORT := {"treino_aberto": "Treino aberto", "coletiva": "Coletiva", "corte": "Corte", "pesagem": "Balança", "encarada": "Encarada"}


## O passo da semana da luta na tecla vermelha das telas do atleta. Vazio: vale o de sempre.
static func key(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null or f.retired:
		return {}
	if Am.today(w):
		return {"id": "ginasio", "text": I18n.t("Ginásio"), "full": Am.title(Am.entry(w)), "sub": I18n.t("Hoje"), "go": to_hall.bind(w, f)}
	if Cs.pending(w, f) != null:
		return {"id": "contratos", "text": I18n.t("Contratos"), "full": I18n.t("Quem leva contrato?"), "sub": I18n.t("Agora"), "go": UIManager.push.bind("contender_night")}
	var k := Promo.next(w, f) if not AppSettings.no_rigs else ""
	if k == "":
		return {}
	return {"id": "promo_" + k, "text": I18n.t(String(SHORT[k])), "full": Promo.name_of(k), "sub": I18n.t(String(Promo.DAYS[Promo.day_of(w, Camp.bout_of(w, f), k)])), "go": to_night.bind(w, f)}


## O ginásio da competição amadora de hoje. Devolve falso quando não há nenhuma.
static func to_hall(w: GameWorld, _f: Fighter) -> bool:
	if not Am.today(w):
		return false
	GameManager.flush()
	# Sem os bonecos (aparelho fraco), o mesmo dia corre no quadro de papel.
	UIManager.push("amateur_table" if AppSettings.no_rigs else "amateur_hall")
	return true


## O caminho até o cage: o próximo compromisso da semana ou, com tudo feito, o plano de luta. Devolve falso sem luta hoje.
static func to_night(w: GameWorld, f: Fighter) -> bool:
	var b := Camp.bout_of(w, f)
	if b == null or b.week != w.week:
		return false
	if AppSettings.no_rigs:
		# Os compromissos da semana são cenas em 3D: a equipe cuida deles e o atleta vai direto ao plano de luta.
		Promo.skip_all(w, f)
	GameManager.flush()
	var k := Promo.next(w, f)
	if k != "":
		UIManager.push("promo", {"step": k})
	else:
		UIManager.push("fight_plan", {"bout": b.id})
	return true


## Um compromisso da promoção: a cena em 3D ou, sem os bonecos, a equipe resolve e quem chamou se atualiza.
static func to_step(w: GameWorld, f: Fighter, k: String) -> void:
	if not AppSettings.no_rigs:
		UIManager.push("promo", {"step": k})
		return
	Promo.skip(w, f, k)
	GameManager.save_now()
	UIManager.current().refresh()


## Há alguma coisa que vence hoje? [título, texto] ou vazio.
static func due(w: GameWorld, f: Fighter) -> Array:
	for d: Dictionary in Decisions.of_fighter(w, f.id):
		if int(d.due) == w.week:
			return [I18n.t("Decisão vence hoje"), I18n.t("%s\nSe avançar, a escolha será “%s”.") % [d.t, Decisions.default_label(d)]]
	for o: Dictionary in Mode.offers(w, f):
		if int(o.expires) == w.week:
			return [I18n.t("Proposta vence hoje"), I18n.t("Ao avançar a semana você perde a proposta. Confira os termos em Propostas.")]
	return []


## Pergunta o que precisa e vira. Devolve verdadeiro quando a semana passou.
static func advance(w: GameWorld, f: Fighter) -> bool:
	if GameManager.turning or f.retired:
		return false
	if FullCareer.locked(w):
		UIManager.push("full_career")
		return false
	if to_hall(w, f):
		return false
	if not Career.pending_user_bouts(w).is_empty():
		to_night(w, f)
		return false
	if Cs.pending(w, f) != null:
		UIManager.push("contender_night")
		return false
	var hold := due(w, f)
	if not hold.is_empty():
		var said := [-1]
		UIManager.dialog(hold[0], hold[1], [{"text": I18n.t("Avançar"), "style": "PrimaryButton", "cb": func() -> void: said[0] = 1}, {"text": I18n.t("Cancelar"), "style": "GhostButton", "cb": func() -> void: said[0] = 0}])
		while said[0] < 0 and UIManager.has_modal():
			await UIManager.get_tree().process_frame
		if said[0] != 1:
			return false
	await UIManager.busy(I18n.t("Fechando a semana…"), I18n.t("Treinos, recuperação e resultados dos eventos."))
	await GameManager.advance_week_async()
	UIManager.busy_done()
	DashKit.free_year_notice(w)
	return true
