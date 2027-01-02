class_name PlanSheet
extends RefCounted
## Folha do plano de carreira: as metas que cabem agora (CareerPlan.options), com a que o lutador quer marcada. Um toque
## combina; a reação dele aparece numa caixa.


static func open(w: GameWorld, f: Fighter, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(PressKit.head(w, [f], I18n.t("Plano de carreira"), I18n.t("Doze meses para cumprir.")))
	var want := CareerPlan.wish(w, f)
	var list := UIKit.vbox(0)
	for g: String in CareerPlan.options(w, f):
		list.add_child(AnswerRow.make(CareerPlan.title(w, g), CareerPlan.desc(w, f, g), func():
			var text := CareerPlan.start(w, f, g)
			UIManager.close_modal()
			GameManager.save_now()
			done.call()
			UIManager.info(CareerPlan.title(w, g), text), [], (I18n.t("É o que ela quer") if f.is_female() else I18n.t("É o que ele quer")) if g == want else "", UIColors.RED))
	v.add_child(list)
	UIManager.show_modal(v, true)
