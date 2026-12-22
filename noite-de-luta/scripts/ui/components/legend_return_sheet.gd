extends RefCounted
## A conversa e as contrapropostas são só uma consulta. A assinatura é o
## único ponto de alteração da carreira, com validação do caixa e da data.
const Metrics := preload("res://scripts/ui/components/fight_metrics.gd")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Return := preload("res://scripts/systems/legend_return.gd")


static func invitation(w: GameWorld, f: Fighter, done: Callable) -> Control:
	var card := UIKit.card("Card", 10)
	card.name = "LegendInvitation"
	var why := Return.block(w, f)
	if not why.is_empty():
		card.add_child(Metrics.line("info", why))
	else:
		card.add_child(UIKit.button(I18n.t("Conversar sobre retorno"), "PrimaryButton", _invite.bind(w,f,done), "chat"))
	return UIKit.card_panel(card)


static func _panel(w: GameWorld, f: Fighter, speech: String) -> VBoxContainer:
	var v := UIKit.vbox(12)
	v.custom_minimum_size.x = 530
	var header := UIKit.hbox(12)
	var portrait := FightKit.cutout(w,f,120)
	header.add_child(portrait if UIColors.light else BrandBackdrop.portrait_panel(portrait))
	var text := UIKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(UIKit.kicker(I18n.t("Retorno ao UFC"), UIColors.GOLD))
	var identity := UIKit.hbox(10)
	identity.add_child(Flag.make(f.nation, 38))
	var name_label := UIKit.fit_font(UIKit.label(f.display_name(), "H2"), 18)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_child(name_label)
	text.add_child(identity)
	text.add_child(UIKit.label(I18n.t("%d anos") % w.age_of(f) + "  ·  " + f.record_text(), "Small", true))
	header.add_child(text)
	v.add_child(header)
	v.add_child(UIKit.separator())
	v.add_child(Metrics.line("chat", speech, UIColors.TEXT))
	return v


static func _next(cb: Callable) -> void:
	UIManager.close_modal()
	cb.call()


static func _choice(icon: String, title: String, detail: String, cb: Callable, accessible := "") -> Control:
	var row := UIKit.hbox(12)
	row.add_child(UIKit.icon_rect(icon, 32, UIColors.ACCENT))
	var caption := UIKit.fit_font(UIKit.label(title, "Section"), 18)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	row.add_child(UIKit.label(detail, "Value"))
	row.add_child(UIKit.icon_rect("forward", 20, UIColors.MUTED))
	var panel := UIKit.tap_row(row, _next.bind(cb), "CardFlat")
	panel.custom_minimum_size.y = 85
	var tap := panel.find_child("Tap", true, false) as Button
	tap.accessibility_name = title if accessible == "" else accessible
	tap.accessibility_description = detail
	return panel


static func _invite(w: GameWorld, f: Fighter, done: Callable) -> void:
	var divs := Return.divisions(w, f)
	if divs.size() == 1:
		_length(w, f, divs.front(), done)
		return
	var v := _panel(w, f, I18n.t("Em qual peso você me quer?"))
	for div: String in divs:
		v.add_child(_choice("glove" if div == f.division else "belt", Matchmaker.division_title(div), Fmt.kg(WeightPlan.limit_of(div)), _length.bind(w,f,div,done)))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v)


static func _length(w: GameWorld, f: Fighter, div: String, done: Callable) -> void:
	var v := _panel(w, f, I18n.t("Despedida ou mais uma campanha?"))
	v.add_child(UIKit.kicker(Matchmaker.division_title(div)))
	v.add_child(_choice("medal", I18n.t("Despedida"), I18n.t("1 luta"), _offer.bind(w,f,div,1,done), I18n.t("Uma luta de despedida")))
	v.add_child(_choice("glove", I18n.t("Contrato curto"), I18n.t("2 lutas"), _offer.bind(w,f,div,2,done), I18n.t("Duas lutas pelo UFC")))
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
		v.add_child(UIKit.kicker(Matchmaker.division_title(div) + "  ·  " + Fmt.plural(n,"luta","lutas")))
		v.add_child(Metrics.line("clock", I18n.t("A partir de %s") % GameWorld.week_short(deal.ready), UIColors.TEXT))
		var costs := UIKit.hbox(8)
		costs.add_child(Metrics.number(Fmt.money(deal.fee), I18n.t("Ao assinar"), UIColors.ACCENT))
		costs.add_child(Metrics.number(Fmt.money(deal.floor), I18n.t("Mínimo por luta")))
		v.add_child(costs)
		v.add_child(Metrics.line("trophy", I18n.t("Vitória dobra a bolsa. Sem garantia de título.")))
		v.add_child(UIKit.separator())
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
