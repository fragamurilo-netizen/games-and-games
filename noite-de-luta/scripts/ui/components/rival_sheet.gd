class_name RivalSheet
extends RefCounted
## Folha da oferta da liga rival (Rival): a estrela, as luvas que ofereceram e as três respostas
## (cobrir, oferecer metade, deixar ir). A resposta aparece numa caixa.


static func open(w: GameWorld, done: Callable) -> void:
	var f := Rival.raid_fighter(w)
	if f == null:
		return
	var r := Rival.raid(w)
	var bonus := float(r["bonus"])
	var champ := w.rank_of(f) == 0
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	var head := UIKit.hbox(UITokens.S2)
	head.add_child(FightKit.portrait(w, f, 96))
	var hv := UIKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_child(UIKit.kicker("%s · até %s" % [Rival.name(w), GameWorld.week_text(int(r["until"]))], UIColors.RED))
	hv.add_child(UIKit.label("A %s quer levar %s" % [Rival.short(w), f.short_name()], "Section", true))
	var where := ("campeão dos %s" if not f.is_female() else "campeã dos %s") % Matchmaker.division_name(f.division, true) if champ else "#%d dos %s" % [w.rank_of(f), Matchmaker.division_name(f.division, true)]
	hv.add_child(UIKit.label("%s · fama %d · %s de luvas" % [where, int(round(f.popularity)), Fmt.money(bonus)], "Small", true))
	head.add_child(hv)
	v.add_child(head)
	var gone := "Sai do ranking por um ano e meio%s. A %s ganha força e come parte do pay-per-view." % [" e o cinturão fica vago" if champ else "", Rival.short(w)]
	var opts := [
		["cobrir", "Cobrir a oferta", "Paga %s agora e a bolsa sobe %d%%. Fica." % [Fmt.money(bonus), int(Rival.MATCH_K * 100.0)]],
		["metade", "Oferecer metade", "Paga %s se aceitar. Chance de ficar: %d%%." % [Fmt.money(bonus * 0.5), int(round(Rival.half_chance(w, f) * 100.0))]],
		["deixar", "Deixar ir", gone],
	]
	for o: Array in opts:
		var tv := UIKit.vbox(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UIKit.label(String(o[1]), "H3", true))
		tv.add_child(UIKit.label(String(o[2]), "Small", true))
		var how := String(o[0])
		v.add_child(UIKit.tap_row(tv, func():
			var res := Rival.answer(w, how)
			UIManager.close_modal()
			GameManager.save_now()
			done.call()
			UIManager.info("Fica" if bool(res["stay"]) else "Foi embora", String(res["text"])), "CardFlat"))
	UIManager.show_modal(v, true)
