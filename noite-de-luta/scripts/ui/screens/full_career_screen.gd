extends BaseScreen
## A Carreira Completa (edição da loja): o que a compra única libera, comprar e restaurar. Aparece
## quando o ano grátis termina e nas Opções. Confirmada a compra, a carreira segue de onde parou.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Carreira Completa"
	show_nav = false
	max_content_width = 820.0
	Store.changed.connect(_on_changed)
	Store.message.connect(_on_message)


func refresh() -> void:
	var c := reset()
	c.add_child(UIKit.gap(UITokens.S2))
	var over := FullCareer.locked(world())
	var top := UIKit.card()
	top.add_child(UIKit.label("Seu primeiro ano acabou" if over else "Carreira Completa", "H2", true))
	if FullCareer.unlocked():
		top.add_child(UIKit.label("Você já tem a Carreira Completa. Bom jogo!", "Body", true))
		if world() != null:
			top.add_child(UIKit.button("Continuar", "PrimaryButton", UIManager.back))
	else:
		top.add_child(UIKit.label("A carreira está salva e continua desta mesma semana." if over else "O primeiro ano de cada carreira é grátis.", "Body", true))
		for line: String in ["Carreiras sem limite de anos, como empresário, presidente ou atleta", "Vale para todas as suas carreiras, inclusive as próximas", "Você paga uma vez. Sem anúncios e sem assinatura"]:
			top.add_child(UIKit.label("•  " + I18n.t(line), "Body", true))
		if Store.pending:
			top.add_child(UIKit.colored(I18n.t("Pagamento pendente. A carreira é liberada assim que o Google confirmar."), UIColors.ORANGE, "Small", true))
		var text := I18n.t("Liberar a carreira") if Store.price == "" else "%s  ·  %s" % [I18n.t("Liberar a carreira"), Store.price]
		top.add_child(UIKit.button(text, "PrimaryButton", Store.buy))
		top.add_child(UIKit.button("Restaurar compra", "GhostButton", Store.restore))
		top.add_child(UIKit.label("Luta rápida, Competição, Noite, Arcade, Boxe e Mods continuam grátis.", "Small", true))
	c.add_child(UIKit.card_panel(top))


func _on_message(text: String) -> void:
	if UIManager.current() == self:
		UIManager.toast(I18n.t(text))


func _on_changed() -> void:
	if UIManager.current() == self:
		refresh()
