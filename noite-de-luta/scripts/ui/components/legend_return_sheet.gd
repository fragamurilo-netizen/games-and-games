extends RefCounted
## A conversa e as contrapropostas são só uma consulta. A assinatura é o
## único ponto de alteração da carreira, com validação do caixa e da data.
const Return := preload("res://scripts/systems/legend_return.gd")


static func invitation(w: GameWorld, f: Fighter, done: Callable) -> Control:
	var v := UIKit.vbox(0)
	v.name = "LegendInvitation"
	var why := Return.block(w, f)
	if not why.is_empty():
		v.add_child(UIKit.label(why, "H3", true))
	else:
		v.add_child(UIKit.button(I18n.t("Conversar sobre retorno"), "PrimaryButton", _invite.bind(w,f,done)))
	return v


## Quem está do outro lado da mesa e o que ele disse.
static func _panel(w: GameWorld, f: Fighter, speech: String) -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 530
	var who := PaperRow.of(w, f)
	who.title = f.display_name()
	who.under = I18n.t("%d anos") % w.age_of(f)
	who.side = f.record_text()
	v.add_child(PaperSheet.of(who))
	v.add_child(UIKit.label("“%s”" % speech, "Title", true))
	return v


static func _next(cb: Callable) -> void:
	UIManager.close_modal()
	cb.call()


static func _choice(title: String, detail: String, cb: Callable, accessible := "") -> Control:
	var line := ProgrammeLine.make(title, detail, _next.bind(cb))
	if accessible != "":
		line.accessibility_name = accessible
	return line


static func _invite(w: GameWorld, f: Fighter, done: Callable) -> void:
	var divs := Return.divisions(w, f)
	if divs.size() == 1:
		_length(w, f, divs.front(), done)
		return
	var v := _panel(w, f, I18n.t("Em qual peso você me quer?"))
	for div: String in divs:
		v.add_child(_choice(Matchmaker.division_title(div), Fmt.kg(WeightPlan.limit_of(div)), _length.bind(w,f,div,done)))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v)


static func _length(w: GameWorld, f: Fighter, div: String, done: Callable) -> void:
	var v := _panel(w, f, I18n.t("Despedida ou mais uma campanha?"))
	v.add_child(_choice(I18n.t("Despedida"), I18n.t("1 luta"), _offer.bind(w,f,div,1,done), I18n.t("Uma luta de despedida")))
	v.add_child(_choice(I18n.t("Contrato curto"), I18n.t("2 lutas"), _offer.bind(w,f,div,2,done), I18n.t("Duas lutas pelo UFC")))
	if Return.divisions(w,f).size() > 1:
		v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", _next.bind(_invite.bind(w,f,done))))
	else:
		v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v)


static func _offer(w: GameWorld, f: Fighter, div: String, n: int, done: Callable) -> void:
	var deal := Return.terms(w, f, div, n)
	var speech := String(deal.reason)
	if speech.is_empty():
		speech = I18n.t("Uma última luta. Preciso de %d semanas.") % (int(deal.ready) - w.week) if n == 1 else I18n.t("Fechado. Preciso de %d semanas de treino.") % (int(deal.ready) - w.week)
	var v := _panel(w, f, speech)
	if deal.reason == "":
		v.add_child(DuelSheet.facts([
			[I18n.t("Contrato"), "%s, %s" % [Fmt.plural(n, "luta", "lutas"), Matchmaker.division_short(div)]],
			[I18n.t("Ao assinar"), Fmt.money(deal.fee)],
			[I18n.t("Mínimo por luta"), I18n.t("%s, em dobro se vencer") % Fmt.money(deal.floor)],
			[I18n.t("Pode lutar a partir de"), GameWorld.week_short(deal.ready)]]))
		var left := w.user_team().balance - float(deal.fee)
		if left >= 0:
			v.add_child(UIKit.kv(I18n.t("Caixa após assinar"), Fmt.money(left)))
			v.add_child(UIKit.button(I18n.t("Assinar contrato"), "PrimaryButton", _next.bind(_sign.bind(w,f,deal,done))))
		else:
			v.add_child(UIKit.colored(I18n.t("Faltam %s para pagar o bônus.") % Fmt.money(-left), UIColors.RED, "Small", true))
	elif n == 2 and Return.terms(w, f, div, 1).reason == "":
		v.add_child(UIKit.button(I18n.t("Negociar despedida"), "PrimaryButton", _next.bind(_offer.bind(w,f,div,1,done))))
	var actions := UIKit.hbox(8)
	actions.add_child(UIKit.button(I18n.t("Rever proposta"), "GhostButton", _next.bind(_length.bind(w,f,div,done))))
	actions.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	for button: Button in actions.get_children():
		UIKit.shrink_button(button)
	v.add_child(actions)
	UIManager.show_modal(v)


static func _sign(w: GameWorld, f: Fighter, offer: Dictionary, done: Callable) -> void:
	if GameManager.world != w:
		return
	var err := Return.sign_contract(w, f, offer)
	if err.is_empty():
		GameManager.save_now()
		UIManager.toast(I18n.t("%s está de volta ao UFC!") % f.short_name(), UIColors.GREEN)
	else:
		UIManager.toast(err, UIColors.RED)
	if done.is_valid():
		done.call()
