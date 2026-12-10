class_name PlanSheet
extends RefCounted
## Folha do plano de carreira: as metas que cabem agora (CareerPlan.options), com a que o lutador
## quer marcada. Um toque combina; a reação dele aparece numa caixa.


static func open(w: GameWorld, f: Fighter, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	var head := UIKit.hbox(UITokens.S2)
	head.add_child(FightKit.portrait(w, f, 96))
	var hv := UIKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_child(UIKit.label("Plano de carreira de %s" % f.short_name(), "Section", true))
	hv.add_child(UIKit.label("Doze meses para cumprir.", "Small", true))
	head.add_child(hv)
	v.add_child(head)
	var want := CareerPlan.wish(w, f)
	for g: String in CareerPlan.options(w, f):
		var h := UIKit.hbox(UITokens.S2)
		var ic := UIKit.icon_rect("star" if g == want else "medal", 26, UIColors.RED if g == want else UIColors.MUTED)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var tv := UIKit.vbox(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UIKit.label(CareerPlan.title(w, g), "H3", true))
		tv.add_child(UIKit.label(CareerPlan.desc(w, f, g), "Small", true))
		if g == want:
			tv.add_child(UIKit.colored("É o que %s quer" % ("ela" if f.is_female() else "ele"), UIColors.RED, "Caps"))
		h.add_child(tv)
		v.add_child(UIKit.tap_row(h, func():
			var text := CareerPlan.start(w, f, g)
			UIManager.close_modal()
			GameManager.save_now()
			done.call()
			UIManager.info(CareerPlan.title(w, g), text), "CardFlat"))
	UIManager.show_modal(v, true)
