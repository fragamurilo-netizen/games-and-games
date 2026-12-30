extends RefCounted
## Lê o convite antes da assinatura. Não chama Camp.ensure nem cria uma
## luta provisória. Usa a mesma amostra de vídeo que a preparação tática.


static func opportunity(w: GameWorld, f: Fighter, offer: Dictionary) -> String:
	# O aceite retira todas as ofertas deste atleta, até as de outro lote.
	var best := {}
	var count := 0
	for other: Dictionary in w.offers:
		if int(other.fighter) != f.id or int(other.id) == int(offer.id):
			continue
		if Matchmaker.offer_reason(w, other) != "":
			continue
		count += 1
		if best.is_empty() or float(other.show) > float(best.show):
			best = other
	if count > 0:
		var name := w.fighter(int(best.opp)).short_name()
		var line := I18n.t("Ao aceitar, você abre mão da luta contra %s por %s garantidos.") % [name, Fmt.money(float(best.show))]
		if count > 1:
			line += " " + I18n.t("Outras propostas encerradas") + " · %d" % (count - 1)
		return line
	# Multiplicador aplicado ao treino normal em Development.
	if int(offer.week) > w.week:
		return I18n.t("Durante o camp, o treino regular rende 25% menos.")
	return I18n.t("A luta é nesta semana. Não há tempo para preparar outro plano.")


static func evidence(w: GameWorld, f: Fighter, opponent: Fighter) -> String:
	var sample := FightStudy.tape(w, opponent, f.id)
	var report := FightStudy.summary(sample)
	if report.is_empty():
		report = I18n.t("Sem estatísticas recentes de luta.")
	elif sample.style == "":
		report += " · " + I18n.t("Sem padrão confirmado")
	var k := Scouting.knowledge(w, opponent)
	var scouting := ScoutReport.confidence(k) if k > 0.0 else I18n.t("Sem avaliação do olheiro")
	var job := Scouting.job_of(w, opponent)
	if not job.is_empty() and Scouting.quality(w) > 0:
		scouting += " · " + I18n.t("Relatório em %s") % Fmt.plural(int(job.left), "semana", "semanas")
	return "%s\n%s" % [report, scouting]


static func readiness(f: Fighter, weeks: int) -> String:
	var health := I18n.t("Condição de %s") % f.short_name() + " · %d%%" % roundi(f.condition)
	if not f.injury.is_empty():
		return health + " · " + I18n.t("Lesão por mais %s") % Fmt.plural(int(f.injury.get("weeks", 1)), "semana", "semanas")
	if f.suspension > 0:
		return health + " · " + I18n.t("Sem contato por %s") % Fmt.plural(f.suspension,"semana","semanas")
	if weeks <= 0:
		return health + " · " + I18n.t("Sem camp")
	if f.condition < 70.0:
		return health + " · " + I18n.t("Priorize a recuperação. Abaixo de 70%, o ganho de preparação cai 25%.")
	if weeks <= Camp.TAPER_WEEKS + 1:
		return health + " · " + I18n.t("Mantenha o plano simples e preserve o fôlego.")
	return health + " · " + I18n.t("Há tempo para ensaiar a abertura e reduzir a carga antes da luta.")


static func append_to(box: Control, w: GameWorld, offer: Dictionary, compact := false) -> void:
	var f := w.fighter(int(offer.get("fighter", -1)))
	var opp := w.fighter(int(offer.get("opp", -1)))
	if f == null or opp == null:
		return
	var weeks := clampi(int(offer.week) - w.week, 0, Camp.WEEKS)
	var prep := readiness(f, weeks)
	var cost := opportunity(w, f, offer)
	var study := evidence(w, f, opp)
	if compact:
		var lead := "%s · %s" % [opp.display_name(), GameWorld.fight_date_text(int(offer.week))]
		box.add_child(UIKit.label("\n".join([lead,prep,study,cost]), "Small", true))
		return
	box.add_child(UIKit.label(prep, "Small", true))
	box.add_child(UIKit.label(cost, "Small", true))
	box.add_child(UIKit.eyebrow(I18n.t("Estudo de %s") % opp.short_name(), UIColors.ACCENT))
	box.add_child(UIKit.label(study, "Small", true))
