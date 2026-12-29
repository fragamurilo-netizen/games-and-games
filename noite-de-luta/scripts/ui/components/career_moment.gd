class_name CareerMoment
extends RefCounted
## O momento da carreira na ficha: a fase e a causa (Fase), se é a sensação da vez, o pedido que espera
## resposta e a promessa que está de pé (Pedidos). Sem nada para contar, não há cartão.


static func card(w: GameWorld, f: Fighter, refresh: Callable) -> Control:
	if f.retired:
		return null
	var ask := Decisions.find(w, "pedido", f.id)
	var promise := Pedidos.promise_text(w, f)
	var why := Fase.why(w, f)
	var hot := Fase.sensation(f)
	if ask.is_empty() and promise == "" and why == "" and not hot:
		return null
	var c := UIKit.card("Card", UITokens.S2)
	if why != "" or hot:
		var head := UIKit.hbox(8)
		var t := UIKit.label(I18n.t("Momento"), "Section")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		if hot:
			head.add_child(UIKit.state_pill(I18n.t("Sensação"), UIColors.GREEN, 20))
		if why != "":
			head.add_child(UIKit.state_pill(Fase.label(f), UIColors.GREEN if Fase.tone(f) > 0 else UIColors.ORANGE, 20))
		c.add_child(head)
		if why != "":
			c.add_child(UIKit.label(why, "Body", true))
	if not ask.is_empty():
		var said := String((ask.get("a", {}) as Dictionary).get("q", ""))
		if said != "":
			c.add_child(quote(said))
		var id := int(ask["id"])
		c.add_child(UIKit.button(I18n.t("Responder"), "PrimaryButton", func(): DecisionSheet.open(w, id, refresh), "chat"))
	if promise != "":
		c.add_child(UIKit.label(promise, "Small", true))
	return UIKit.card_panel(c)


## A fala do atleta, com a barra dourada ao lado.
static func quote(text: String) -> Control:
	var row := UIKit.hbox(12)
	var bar := ColorRect.new()
	bar.color = UIColors.GOLD
	bar.custom_minimum_size.x = 4
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var l := UIKit.label("“%s”" % text, "H3", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


## A fase em uma palavra para a linha da equipe: [texto, cor] ou [].
static func tag(f: Fighter) -> Array:
	var k := Fase.kind(f)
	return [Fase.label(f).to_lower(), UIColors.GREEN if Fase.tone(f) > 0 else UIColors.ORANGE] if k != "" else []
