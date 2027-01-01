extends RefCounted
## Virar a semana do atleta, de qualquer tela: as mesmas perguntas (decisão ou proposta vencendo, luta marcada) e a
## mesma conta em segundo plano.
const Mode := preload("res://scripts/systems/athlete_career.gd")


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
	if not Career.pending_user_bouts(w).is_empty():
		GameManager.flush()
		UIManager.push("fight_plan", {"bout": Career.pending_user_bouts(w)[0].id})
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
