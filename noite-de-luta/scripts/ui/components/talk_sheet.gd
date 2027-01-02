class_name TalkSheet
extends RefCounted
## Folha de conversa com o lutador: como ele está e o que dá para dizer. A resposta vem pelo jeito dele (ver Morale.talk)
## e aparece depois da escolha.


static func open(w: GameWorld, f: Fighter, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(PressKit.head(w, [f], I18n.t("Conversa com %s") % f.short_name(), "%s. %s." % [I18n.t(Persona.label(f)), I18n.t("Moral %s") % I18n.t(Morale.label(f)).to_lower()]))
	var list := UIKit.vbox(0)
	for o: Dictionary in Morale.talk_options(w, f):
		list.add_child(AnswerRow.make(I18n.t(String(o["title"])), I18n.t(String(o["desc"])), func():
			var r := Morale.talk(w, f, String(o["key"]))
			UIManager.close_modal()
			GameManager.save_now()
			done.call()
			var d := int(r["delta"])
			var tail := "A moral não mudou." if d == 0 else ("A moral %s (%s)." % ["subiu" if d > 0 else "caiu", Fmt.signed(d)])
			UIManager.info(String(o["title"]), "%s %s" % [String(r["text"]), tail])))
	v.add_child(list)
	v.add_child(UIKit.colored(I18n.t("A próxima conversa só em %d semanas.") % Morale.TALK_GAP, UIColors.MUTED, "Small", true))
	UIManager.show_modal(v, true)
