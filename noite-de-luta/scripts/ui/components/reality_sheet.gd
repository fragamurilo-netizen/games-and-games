class_name RealitySheet
extends RefCounted
## Folha da escolha dos técnicos do reality (Reality): até três duplas, cada uma com os dois rostos,
## a categoria e o quanto já se estranham. Tocar numa dupla abre a temporada.


static func open(w: GameWorld, done: Callable) -> void:
	var s := Reality.season(w)
	if Reality.state(w) != "escolha":
		return
	var opts := Reality.available_options(w)
	if opts.is_empty():
		UIManager.toast("Sem dupla disponível agora. A liga vai tentar de novo no prazo final.")
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.kicker("%s %d · até %s" % [Reality.SHOW, int(s["n"]), GameWorld.week_text(int(s["until"]))], UIColors.RED))
	v.add_child(UIKit.label("Quem comanda a casa?", "Section", true))
	v.add_child(UIKit.label("Cada técnico treina quatro ou oito prospectos. Se estiverem livres, os dois lutam na noite da final.", "Small", true))
	for i in opts.size():
		var o: Array = opts[i]
		var ca := w.fighter(int(o[0]))
		var cb := w.fighter(int(o[1]))
		if ca == null or cb == null:
			continue
		var row := UIKit.hbox(UITokens.S1)
		row.add_child(FightKit.portrait(w, ca, 64))
		var mid := UIKit.vbox(2)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid.add_child(UIKit.label("%s vs %s" % [ca.short_name(), cb.short_name()], "H3", true))
		var tag := ""
		if w.rank_of(ca) == 0 or w.rank_of(cb) == 0:
			tag = " · cinturão em jogo na final"
		var heat := Rivalry.heat(w, ca, cb)
		var feel := Rivalry.label(heat).to_lower() if heat >= 20.0 else "rivalidade nova"
		mid.add_child(UIKit.label("%s · %s%s" % [Matchmaker.division_name(String(o[2]), true), feel, tag], "Small", true))
		mid.add_child(UIKit.label("%s prospectos na fila" % Reality.prospects(w, String(o[2])).size(), "Muted", true))
		row.add_child(mid)
		row.add_child(FightKit.portrait(w, cb, 64))
		var idx := i
		v.add_child(UIKit.tap_row(row, func():
			Reality.choose(w, idx, opts)
			UIManager.close_modal()
			GameManager.save_now()
			done.call()
			var st := Reality.season(w)
			if Reality.state(w) == "casa":
				var nxt := Reality.next_episode(w)
				UIManager.info("A casa abriu", "%s e %s escolheram os times. Primeiro episódio: %s." % [
					w.fighter(int(st["c"][0])).short_name(), w.fighter(int(st["c"][1])).short_name(), GameWorld.fight_date_text(nxt.week) if nxt != null else "na semana que vem"])
			else:
				UIManager.info("Dupla indisponível", "O elenco mudou. Confira as opções antes do fim do prazo."), "CardFlat"))
	UIManager.show_modal(v, true)
