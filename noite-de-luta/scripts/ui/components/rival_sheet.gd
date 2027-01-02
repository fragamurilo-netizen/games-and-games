class_name RivalSheet
extends RefCounted
## Respostas à oferta real da liga rival. Apenas a Presidência marca lutas.
const Commitments := preload("res://scripts/systems/rival_commitments.gd")


static func open(w: GameWorld, done: Callable) -> void:
	var f := Rival.raid_fighter(w)
	if f == null:
		return
	var r := Rival.raid(w).duplicate()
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
	var rank := w.rank_of(f)
	var where := ("campeão dos %s" if not f.is_female() else "campeã dos %s") % Matchmaker.division_name(f.division, true) if champ else ("#%d dos %s" % [rank, Matchmaker.division_name(f.division, true)] if rank > 0 else Matchmaker.division_name(f.division, true))
	hv.add_child(UIKit.label("%s · fama %d · %s de luvas" % [where, int(round(f.popularity)), Fmt.money(bonus)], "Small", true))
	head.add_child(hv)
	v.add_child(head)
	var why := Commitments.reason(w,r)
	if why == "":
		v.add_child(UIKit.menu_row("clock","Negociar data no card","Ofereça uma luta real e reserve parte das luvas. As equipes podem recusar.",_dates.bind(w,r,done)))
	elif w.is_president():
		v.add_child(UIKit.label(why,"Small",true))
	var gone := "Sai do ranking por um ano e meio%s. A %s ganha força e come parte do pay-per-view." % [" e o cinturão fica vago" if champ else "", Rival.short(w)]
	var opts := [
		["cobrir", "Cobrir a oferta", "Paga %s agora e a bolsa sobe %d%%. Fica." % [Fmt.money(bonus), int(Rival.MATCH_K * 100.0)]],
		["metade", "Oferecer metade", "Paga %s se aceitar. Chance de ficar: %d%%." % [Fmt.money(bonus * 0.5), int(round(Rival.half_chance(w, f) * 100.0))]],
		["deixar", "Deixar ir", gone],
	]
	for o: Array in opts:
		var how := String(o[0])
		v.add_child(UIKit.menu_row("book",String(o[1]),String(o[2]),func():
			UIManager.close_modal()
			var live := Rival.raid(w)
			if not Commitments._same_raid(r,live) or w.week > int(r["until"]):
				UIManager.toast("A proposta não está mais na mesa.")
				done.call()
				return
			var res := Rival.answer(w, how)
			GameManager.save_now()
			done.call()
			UIManager.info("Fica" if bool(res["stay"]) else "Foi embora", String(res["text"]))))
	UIManager.show_modal(v, true)


static func _dates(w: GameWorld, rr: Dictionary, done: Callable) -> void:
	UIManager.close_modal()
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label("Contraproposta: compromisso de card","H2",true))
	v.add_child(UIKit.label("%s ficam em reserva. A bolsa normal da luta sobe 25%% para ambos. A reserva só é repassada ao atleta da proposta quando os dois lutarem no card e na data escolhidos." % Fmt.money(Commitments.bonus(rr)),"Small",true))
	var items := Commitments.choices(w,rr)
	for item: Dictionary in items:
		var ev := w.event(int(item.event))
		var o := w.fighter(int(item.opp))
		var text := UIKit.vbox(UITokens.S1)
		text.add_child(UIKit.label(ev.name,"H3",true))
		var detail := "%s · %s%s" % [o.short_name(),GameWorld.fight_date_text(ev.week, true, ev.weekday())," · cinturão" if bool(item.title) else ""]
		text.add_child(UIKit.label(detail,"Small",true))
		var row := UIKit.tap_row(text,_confirm.bind(w,rr,item,done))
		row.custom_minimum_size.y = UITokens.H_ROW
		var touch := row.find_child("Tap",true,false) as Button
		touch.accessibility_name = ev.name
		touch.accessibility_description = detail
		v.add_child(row)
	if items.is_empty():
		var why := Commitments.reason(w,rr)
		v.add_child(UIKit.state_block("empty","Sem data em condições",
			why if why != "" else "Nas próximas três a oito semanas não há card com vaga e dois atletas livres, contratados e elegíveis. Nenhuma luta foi marcada."))
	v.add_child(UIKit.button("Voltar à proposta","GhostButton",func(): UIManager.close_modal(); open(w,done)))
	UIManager.show_modal(v,true)


static func _confirm(w: GameWorld, rr: Dictionary, item: Dictionary, done: Callable) -> void:
	var ev := w.event(int(item.event))
	var f := w.fighter(int(rr.f))
	var o := w.fighter(int(item.opp))
	if ev == null or f == null or o == null:
		UIManager.toast("A luta não está mais disponível.")
		return
	UIManager.close_modal()
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label("Autorizar a contraproposta","H2",true))
	v.add_child(UIKit.label("%s × %s · %s" % [f.short_name(),o.short_name(),ev.name],"H3",true))
	v.add_child(UIKit.label(GameWorld.fight_date_text(int(item.date)) + (" · cinturão" if bool(item.title) else ""),"Small",true))
	v.add_child(UIKit.label("Só se as duas equipes aceitarem: marcar a luta, aumentar as bolsas em 25%% e reservar %s. Se você retirar a luta, a reserva volta e sua organização perde credibilidade." % Fmt.money(Commitments.bonus(rr)),"Small",true))
	v.add_child(UIKit.button("Enviar contraproposta","PrimaryButton",func():
		var result := Commitments.propose(w,rr,ev.id,o.id,int(item.date),bool(item.title))
		UIManager.close_modal()
		GameManager.save_now()
		done.call()
		if bool(result.get("ok",false)):
			UIManager.push("org_event",{"id":ev.id,"bout":int(result.bout),"diary":true})
			UIManager.toast("Compromisso assinado. Veja o Diário do Card.")
		else:
			UIManager.info("Sem compromisso",String(result.text))))
	v.add_child(UIKit.button("Escolher outra data","GhostButton",_dates.bind(w,rr,done)))
	UIManager.show_modal(v,true)
