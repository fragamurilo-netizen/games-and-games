extends RefCounted
## A conversa e as contrapropostas são só uma consulta. A assinatura é o
## único ponto de alteração da carreira, com validação do caixa e da data.
const Return := preload("res://scripts/systems/legend_return.gd")


static func invitation(w: GameWorld, f: Fighter, done: Callable) -> Control:
	var card := UIKit.card("Card", 10)
	card.name = "LegendInvitation"
	card.add_child(UIKit.kicker(I18n.t("Retorno ao UFC"), UIColors.GOLD))
	var why := Return.block(w, f)
	if not why.is_empty():
		card.add_child(UIKit.label(why, "Small", true))
	else:
		card.add_child(UIKit.button(I18n.t("Conversar sobre retorno"), "PrimaryButton", _invite.bind(w,f,done), "chat"))
	return UIKit.card_panel(card)


static func _panel(w: GameWorld, f: Fighter, speech: String) -> VBoxContainer:
	var v := UIKit.vbox(12)
	v.custom_minimum_size.x = 530
	var header := UIKit.hbox(12)
	header.add_child(FightKit.cutout(w,f,120))
	var text := UIKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(UIKit.kicker(I18n.t("Retorno ao UFC"), UIColors.GOLD))
	text.add_child(UIKit.label(f.display_name(), "H2", true))
	text.add_child(UIKit.label(I18n.t("%d anos") % w.age_of(f) + "  ·  " + f.record_text(), "Small", true))
	header.add_child(text)
	v.add_child(header)
	v.add_child(UIKit.separator())
	v.add_child(UIKit.label(speech, "", true))
	return v


static func _next(cb: Callable) -> void:
	UIManager.close_modal()
	cb.call()


static func _invite(w: GameWorld, f: Fighter, done: Callable) -> void:
	var divs := Return.divisions(w, f)
	if divs.size() == 1:
		_length(w, f, divs.front(), done)
		return
	var v := _panel(w, f, I18n.t("Posso voltar à minha categoria ou lutar no peso de cima, onde já fui campeão. Em qual delas você me vê?") if not f.is_female() else I18n.t("Também fui campeã no peso de cima. Em qual categoria você me vê?"))
	for div: String in divs:
		var choose := _length.bind(w,f,div,done)
		v.add_child(UIKit.button(Matchmaker.division_title(div), "GhostButton", _next.bind(choose)))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v)


static func _length(w: GameWorld, f: Fighter, div: String, done: Callable) -> void:
	var v := _panel(w, f, I18n.t("Você quer uma última luta ou quer me dar tempo para disputar uma vaga entre os melhores?"))
	v.add_child(UIKit.kicker(Matchmaker.division_title(div)))
	for n in [1, 2]:
		var title := I18n.t("Uma luta de despedida") if n == 1 else I18n.t("Duas lutas pelo UFC")
		v.add_child(UIKit.button(title, "GhostButton", _next.bind(_offer.bind(w,f,div,n,done))))
	v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", _next.bind(_invite.bind(w,f,done))) if Return.divisions(w,f).size() > 1 else UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v)


static func _offer(w: GameWorld, f: Fighter, div: String, n: int, done: Callable) -> void:
	var deal := Return.terms(w, f, div, n)
	var speech := String(deal.reason)
	if speech.is_empty():
		speech = I18n.t("Quero me despedir no octógono. Preciso de %d semanas para me preparar.") % (int(deal.ready) - w.week) if n == 1 else I18n.t("Aceito as duas lutas. Preciso de %d semanas antes de subir ao octógono.") % (int(deal.ready) - w.week)
	var v := _panel(w, f, speech)
	if deal.reason == "":
		v.add_child(UIKit.kicker(Matchmaker.division_title(div) + "  ·  " + Fmt.plural(n,"luta","lutas")))
		v.add_child(UIKit.kv(I18n.t("Primeira data"), GameWorld.week_short(deal.ready)))
		v.add_child(UIKit.kv(I18n.t("Bônus ao assinar"), Fmt.money(deal.fee), UIColors.GOLD))
		v.add_child(UIKit.kv(I18n.t("Bolsa mínima por luta"), Fmt.money(deal.floor)))
		v.add_child(UIKit.label(I18n.t("A vitória paga mais uma bolsa. O contrato não garante disputa de título."), "Small", true))
		var left := w.user_team().balance - float(deal.fee)
		if left >= 0:
			v.add_child(UIKit.kv(I18n.t("Caixa após assinar"), Fmt.money(left)))
			v.add_child(UIKit.button(I18n.t("Assinar contrato"), "PrimaryButton", _next.bind(_sign.bind(w,f,deal,done))))
		else:
			v.add_child(UIKit.colored(I18n.t("Faltam %s para pagar o bônus.") % Fmt.money(-left), UIColors.RED, "Small", true))
	elif n == 2 and Return.terms(w, f, div, 1).reason == "":
		v.add_child(UIKit.button(I18n.t("Negociar despedida"), "PrimaryButton", _next.bind(_offer.bind(w,f,div,1,done))))
	v.add_child(UIKit.button(I18n.t("Rever proposta"), "GhostButton", _next.bind(_length.bind(w,f,div,done))))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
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
