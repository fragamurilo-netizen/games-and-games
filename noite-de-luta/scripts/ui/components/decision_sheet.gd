class_name DecisionSheet
extends RefCounted
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")

## Folha de decisão: o que aconteceu, as opções (cada uma com o que acontece se escolhida) e o
## prazo, com a opção que vale se ninguém responder. A escolha sai na hora (ver Decisions).


const Manager := preload("res://scripts/systems/manager_commitment.gd")


static func open(w: GameWorld, id: int, done: Callable) -> void:
	var d := Decisions.by_id(w, id)
	if d.is_empty():
		done.call()
		return
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	var f := w.fighter(int(d["f"]))
	if f == null and String(d["k"]) != "pedido" and (d.get("a", {}) as Dictionary).has("t"):
		f = w.fighter(int(d["a"]["t"]))
	var about := w.fighter(int((d.get("a", {}) as Dictionary).get("o", -1))) if String(d["k"]) == "pedido" else null
	v.add_child(PressKit.head(w, [f, about].filter(func(one: Fighter) -> bool: return one != null), String(d["t"]), Decisions.due_text(w, d), UIColors.RED if int(d["due"]) <= w.week else Color(0, 0, 0, 0)))
	# O pedido chega na voz do atleta; a situação vem depois.
	var said := String((d.get("a", {}) as Dictionary).get("q", ""))
	if said != "":
		v.add_child(CareerMoment.quote(said))
	v.add_child(UIKit.label(String(d["x"]), "Body", true))
	var list := UIKit.vbox(0)
	if Manager.relevant(w,d):
		if Manager.options(w,d).is_empty():
			v.add_child(UIKit.label(Manager.unavailable_reason(w, d) + " Nenhuma data será prometida.", "",true))
		else:
			list.add_child(AnswerRow.make(I18n.t("Comparar datas do contrato atual"), I18n.t("Confira as lutas já oferecidas antes de responder à rival."), _dates.bind(w,id,done)))
	var opts: Array = d.get("o", [])
	for i in opts.size():
		var o: Array = opts[i]
		list.add_child(AnswerRow.make(I18n.t(String(o[0])), I18n.t(String(o[1])) if o.size() > 1 else "", func():
			var txt := Decisions.resolve(w, int(d["id"]), i)
			UIManager.close_modal()
			GameManager.save_now()
			Inbox.scan(w)
			done.call()
			if txt != "":
				UIManager.info(String(o[0]), txt), [], I18n.t("Se ninguém responder") if i == int(d["d"]) else ""))
	v.add_child(list)
	UIManager.show_modal(v, true)


static func _dates(w: GameWorld,id: int,done: Callable) -> void:
	UIManager.close_modal()
	var d := Decisions.by_id(w,id)
	var proposals := Manager.options(w,d)
	var body := UIKit.vbox(UITokens.S3)
	body.custom_minimum_size.x = 600
	body.add_child(UIKit.label("Datas do contrato atual","Title",true))
	body.add_child(UIKit.label("As lutas abaixo já foram oferecidas pela organização atual. Se uma for confirmada, você não assina com a rival nem renova o contrato.", "",true))
	for item: Dictionary in proposals:
		var ev := w.event(int(item.event))
		var o := w.fighter(int(item.opp))
		var details := "%s · %s · %s de bolsa" % [o.short_name(),GameWorld.fight_date_text(ev.week, true, ev.weekday()),Fmt.money(float(item.show))]
		body.add_child(AnswerRow.make(ev.name, "%s\n%s" % [details, Manager.option_note(w, item)], _confirm.bind(w,id,item.duplicate(),done)))
		OfferPreview.append_to(body, w, item)
	if proposals.is_empty():
		body.add_child(UIKit.label("A proposta pode ter vencido ou algum atleta deixou de estar disponível. Nenhuma luta foi marcada.", "", true))
	body.add_child(UIKit.button("Voltar à proposta rival","GhostButton",func(): UIManager.close_modal(); open(w,id,done)))
	UIManager.show_modal(body,true)


static func _confirm(w: GameWorld,id: int,offer: Dictionary,done: Callable) -> void:
	UIManager.close_modal()
	var ev := w.event(int(offer.event))
	var d := Decisions.by_id(w,id)
	var o := w.fighter(int(offer.opp))
	if ev == null or d.is_empty() or o == null:
		UIManager.info("Data indisponível","Volte à Caixa de entrada para conferir a proposta mais recente.")
		return
	var body := UIKit.vbox(UITokens.S3)
	body.custom_minimum_size.x = 600
	body.add_child(UIKit.label("Confirmar data e permanecer na liga","Title",true))
	body.add_child(UIKit.label("%s · %s · %s" % [ev.name,GameWorld.fight_date_text(int(offer.week)),o.short_name()],"H3",true))
	body.add_child(UIKit.label("%s de bolsa e %s pela vitória. Se a luta cair antes do prazo original, a proposta rival ainda válida volta à Caixa de entrada." 		% [Fmt.money(float(offer.show)),Fmt.money(float(offer.win))],"",true))
	body.add_child(UIKit.button("Confirmar luta e ficar","PrimaryButton",func():
		var res := Manager.sign(w,id,offer)
		UIManager.close_modal()
		Inbox.scan(w)
		GameManager.save_now()
		done.call()
		if bool(res.get("ok",false)):
			UIManager.push("event",{"id":int(res.event),"bout":int(res.bout),"diary":true})
			UIManager.toast("Data confirmada. O contrato atual foi mantido.")
		else:
			UIManager.info("Nenhuma luta marcada",String(res.text))))
	body.add_child(UIKit.button("Escolher outra data","GhostButton",_dates.bind(w,id,done)))
	UIManager.show_modal(body,true)
