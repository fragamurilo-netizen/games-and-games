extends Node
## godot --headless --script res://tools/design_shots.gd -- --runner=offer_preview_runner --out=/tmp/proposta
const Preview := preload("res://scripts/ui/components/offer_preview.gd")
var out_dir := "/tmp/proposta"
var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _ready() -> void:
	var w := GameWorld.new()
	w.week = 109
	w.user_team_id = 1
	for i in 3:
		var person := Fighter.new()
		person.id = i+1
		person.first = ["Ana","Clara","Rita"][i]
		person.last = ["Braga","Lima","Reis"][i]
		person.team_id = i+1
		person.sex = "f"
		person.division = "F61"
		w.fighters[person.id] = person
	for i in 2:
		var ev := FightEvent.new()
		ev.id = i+1
		ev.week = w.week + 2 + i*9
		w.events[ev.id] = ev
		w.offers.append({"id":i+1,"event":ev.id,"week":ev.week,"fighter":1,"opp":2+i,"expires":w.week+1,"show":900+i*900,"win":800})
	var me := w.fighter(1)
	var short := w.fighter(2)
	var full := w.fighter(3)
	var incomplete := Preview.evidence(w,me,short)
	_check(incomplete.contains("Sem estatísticas") and incomplete.contains("Sem avaliação"), "Sem evidência")
	short.history = [{"res":"V","st":[4,19,2,3,1,0,9,3],"week":w.week-1,"round":1,"time":128}]
	_check(Preview.evidence(w,me,short).contains("Sem padrão"), "Amostra limitada")
	for week in [w.week - 12,w.week - 7,w.week]:
		full.history.append({"res":"V","st":[12,20,2,4,0,0,116,4],"week":week,"round":1,"time":280})
	full.known = 0.8
	var study := Preview.evidence(w,me,full)
	_check(study.contains("4 quedas") and study.contains("Confiança alta"), "Quedas e semana não encerrada")
	_check(Preview.opportunity(w,me,w.offers[0]).contains(full.short_name()), "Proposta simultânea")
	w.event(2).closed = true
	_check(Preview.opportunity(w,me,w.offers[0]).contains("25%"), "Alternativa vencida")
	w.event(2).closed = false
	_check(Preview.readiness(me,2).contains("simples"), "Prazo curto")
	_check(Preview.readiness(me,8).contains("ensaiar"), "Camp completo")
	me.condition = 62
	_check(Preview.readiness(me,8).contains("recuperação"), "Condição baixa")
	me.injury = {"weeks":2}
	_check(Preview.readiness(me,8).contains("2 semanas"), "Lesão")
	me.injury.clear()
	var state := hash([w.offers, w.scouting, me.to_dict(), short.to_dict(), full.to_dict(), w.rng.state])
	for compact in [true,false]:
		for offer: Dictionary in w.offers:
			var box := UIKit.vbox(8)
			box.theme = UIManager.dark_theme()
			box.size.x = 334
			Preview.append_to(box, w, offer, compact)
			_check(box.get_combined_minimum_size().x <= 334.0, "Texto maior que o telefone")
			_check(box.get_child_count() == (1 if compact else 4), "Faltaram dados do convite")
			box.free()
	_check(state == hash([w.offers, w.scouting, me.to_dict(), short.to_dict(), full.to_dict(), w.rng.state]), "Consulta alterou carreira")
	if DisplayServer.get_name() != "headless":
		await _sheet(w)
	print("Prévia da proposta · prazos, condição, alternativas, vídeo, olheiro e consulta sem gravação · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


func _sheet(w: GameWorld) -> void:
	# Mesmo bloco das propostas com a largura útil de um telefone.
	UIColors.set_dark(true)
	var vp := SubViewport.new()
	vp.size = Vector2i(1164, 780)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#0F1117")
	bg.size = vp.size
	bg.theme = UIManager.dark_theme()
	vp.add_child(bg)
	for i in 3:
		var offer: Dictionary = w.offers[i % 2]
		var opp := w.fighter(offer.opp)
		w.fighter(1).condition = 62.0 if i == 0 else 89.0
		var panel := UIKit.card("Card", UITokens.S2)
		var week_count := mini(Camp.WEEKS, offer.week - w.week)
		panel.add_child(UIKit.eyebrow("CAIXA DE ENTRADA" if i == 2 else "PROPOSTA DE LUTA", UIColors.ACCENT))
		if i != 2:
			panel.add_child(UIKit.label(opp.display_name(), "H2", true))
			panel.add_child(UIKit.kv("Bolsa", Fmt.money(offer.show)))
			panel.add_child(UIKit.kv("Tempo de camp", Fmt.plural(week_count, "semana", "semanas")))
		Preview.append_to(panel, w, offer, i == 2)
		var frame := UIKit.card_panel(panel)
		frame.position = Vector2(9+i*388,12)
		frame.size = Vector2(370,0)
		bg.add_child(frame)
	for i in 4:
		await get_tree().process_frame
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var height := 0
	for frame: Control in bg.get_children():
		_check(frame.size.x <= 370, "Largura do cartão")
		height = maxi(height, ceili(frame.position.y+frame.size.y+12))
	_check(height <= vp.size.y, "Altura do cartão")
	var im := vp.get_texture().get_image().get_region(Rect2i(0,0,vp.size.x,mini(height,vp.size.y)))
	_check(im.save_png(out_dir.path_join("propostas.png")) == OK, "Gravação de proposta")
	vp.queue_free()
