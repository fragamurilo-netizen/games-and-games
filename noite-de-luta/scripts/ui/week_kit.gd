class_name WeekKit
extends RefCounted
## Peças da vida de presidente: os imprevistos da semana da luta (cartão no Início e na noite,
## folha de decisão) e a coletiva de imprensa depois da noite. As regras estão em FightWeek.


## Os imprevistos que esperam decisão (todos, ou só os de uma noite), uma linha cada.
static func incidents_section(w: GameWorld, c: VBoxContainer, ev: FightEvent, on_change: Callable) -> int:
	var lst := FightWeek.pending(w, ev)
	if lst.is_empty():
		return 0
	c.add_child(UIKit.label(I18n.t("Problemas da semana"), "Section"))
	for i: Dictionary in lst:
		c.add_child(MessageLine.make(w, FightWeek.incident_title(w, i), w.event(int(i["event"])).name, [i["fighter"], i["opp"]], func(): open_incident(w, i, on_change)).ask(I18n.t("Decidir"), "", true))
	return lst.size()


## Folha de decisão de um imprevisto. Fecha sozinha quando ele é resolvido.
static func open_incident(w: GameWorld, i: Dictionary, on_change: Callable) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	var b := w.bout(int(i["bout"]))
	var opp := w.fighter(int(i["opp"]))
	v.add_child(PressKit.head(w, [w.fighter(int(i["fighter"])), opp], FightWeek.incident_title(w, i)))
	v.add_child(UIKit.label(FightWeek.incident_text(w, i), "", true))
	var after := func(r: Dictionary) -> void:
		UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
		GameManager.save_now()
		UIManager.close_modal()
		if not bool(i.get("done", false)):
			open_incident(w, i, on_change)
		on_change.call()
	var out := UIKit.vbox(0)
	if String(i["kind"]) == "lesao":
		var subs := FightWeek.substitutes(w, i)
		v.add_child(UIKit.label(I18n.t("Chamar um substituto"), "Section"))
		if subs.is_empty():
			v.add_child(UIKit.label("Ninguém livre e em forma nessa categoria para aceitar agora.", "", true))
		else:
			var list := UIKit.vbox(0)
			for s: Fighter in subs:
				var ch := FightWeek.sub_chances(w, i, s)
				var sid := s.id
				var r := PaperRow.of(w, s, func(): after.call(FightWeek.offer_sub(w, i, w.fighter(sid))))
				r.under = "%s · %s" % [w.rank_text(s), s.record_text()]
				r.side = "%d%%" % int(round(float(ch[0]) * float(ch[1]) * 100.0))
				r.low = I18n.t("Prêmio de %s") % Fmt.money(FightWeek.sub_bonus(w, b, s))
				list.add_child(r)
			v.add_child(PaperSheet.of(list))
		out.add_child(AnswerRow.make(I18n.t("Tirar a luta e pagar"), I18n.t("%s recebe a bolsa de entrada.") % opp.short_name(), func(): after.call(FightWeek.cancel_injury(w, i, true)), [], Fmt.money(float(b.purse_of(opp.id)["show"]))))
		out.add_child(AnswerRow.make(I18n.t("Tirar a luta sem pagar"), "", func(): after.call(FightWeek.cancel_injury(w, i, false)), [[I18n.t("Prestígio da organização"), false]]))
	else:
		var late := w.fighter(int(i["fighter"]))
		var give := I18n.t("%s da bolsa de %s vai para %s.") % [Fmt.money(FightWeek.fine_of(w, i)), late.short_name(), opp.short_name()]
		if not bool(i.get("asked", false)):
			out.add_child(AnswerRow.make(I18n.t("Peso combinado"), give, func(): after.call(FightWeek.catchweight(w, i, false)), [], I18n.t("%d%% de aceitar") % int(round(FightWeek.catch_chance(w, i, false) * 100.0))))
		if (i.get("refused", []) as Array).is_empty():
			out.add_child(AnswerRow.make(I18n.t("Peso combinado com extra"), I18n.t("A organização põe mais %s para %s.") % [Fmt.money(FightWeek.catch_extra(w, i)), opp.short_name()], func(): after.call(FightWeek.catchweight(w, i, true)), [], I18n.t("%d%% de aceitar") % int(round(FightWeek.catch_chance(w, i, true) * 100.0))))
		out.add_child(AnswerRow.make(I18n.t("Cancelar a luta"), I18n.t("A organização paga metade da bolsa de %s.") % opp.short_name(), func(): after.call(FightWeek.cancel_weight(w, i))))
	v.add_child(out)
	UIManager.show_modal(v, true)


## Coletiva de imprensa depois da noite: as falas escolhidas (com o que deu) e as que faltam.
static func presser_section(w: GameWorld, ev: FightEvent, c: VBoxContainer, on_change: Callable) -> void:
	var said: Array = ev.report.get("presser", [])
	c.add_child(UIKit.label(I18n.t("Coletiva"), "Section"))
	for s: Dictionary in said:
		if String(s.get("ask", "")) != "":
			c.add_child(UIKit.label(String(s["ask"]), "H3", true))
		c.add_child(AnswerRow.make(I18n.t(String(s["title"])), I18n.t(String(s["result"])), Callable()))
	if FightWeek.presser_done(ev):
		if said.is_empty():
			c.add_child(UIKit.label("O presidente saiu sem falar com a imprensa.", "", true))
		return
	var keys: Array = said.map(func(s: Dictionary) -> String: return String(s["key"]))
	var opts := FightWeek.presser_options(w, ev).filter(func(o: Dictionary) -> bool: return not keys.has(String(o["key"])))
	var last := ""
	for o: Dictionary in opts:
		# Duas respostas para a mesma pergunta ficam juntas embaixo dela.
		var topic := FightWeek.topic(w, ev, o)
		if not topic.is_empty() and String(topic["pergunta"]) != last:
			last = String(topic["pergunta"])
			c.add_child(PressKit.ask(w, topic))
		c.add_child(AnswerRow.make(I18n.t(String(o["title"])), I18n.t(String(o["text"])), func():
			var res := FightWeek.presser_pick(w, ev, o)
			UIManager.toast(res)
			GameManager.save_now()
			on_change.call(), [], Fmt.money(float(o["cost"])) if float(o["cost"]) > 0.0 else ""))
	c.add_child(ProgrammeLine.make(I18n.t("Encerrar a coletiva"), I18n.t("%d de %d respostas") % [said.size(), FightWeek.PRESSER_PICKS], func():
		ev.report["presser_closed"] = true
		GameManager.save_now()
		on_change.call()))
