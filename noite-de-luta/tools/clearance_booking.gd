extends SceneTree
## godot --headless -s res://tools/clearance_booking.gd
var errors := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr(message)


func _initialize() -> void:
	var w := GameWorld.new()
	w.role = "presidente"
	w.rng.seed = 189
	w.week = 40
	var org := Team.new()
	org.id = w.new_id()
	org.kind = "organizacao"
	w.teams[org.id] = org
	w.user_team_id = org.id
	var group: Array[Fighter] = []
	w.rankings.M70 = []
	for n in 6:
		var f := FighterGenerator.make(w,"M70",68.0,22)
		f.vida.ram = false
		f.record.w = 4
		f.record.l = 1
		f.condition = 96
		f.last_fight_week = w.week - 7
		w.fighters[f.id] = f
		w.rankings.M70.append(f.id)
		group.append(f)
	var ev := Calendar._new_event(w,w.week + 1,2,"Reserva","Las Vegas","USA",6)
	var b := Matchmaker.make_bout(w,ev,group[0],group[1])
	FightWeek.injury(w,b,group[0],"Pulso","no camp")
	var i: Dictionary = w.incidents[0]
	var sub := group[2]
	sub.rest_until = ev.week + 1
	var busy := group[3]
	busy.promo.rs = 1
	var ready := group[4]
	ready.rest_until = ev.week
	var options := FightWeek.substitutes(w,i,6)
	check(not options.has(sub),"Reserva em descanso")
	check(not options.has(busy),"Reserva na casa")
	check(options.has(ready),"Faltou atleta já livre na data")
	var state_before := w.rng.state
	check(not bool(FightWeek.offer_sub(w,i,sub).ok) and state_before == w.rng.state and not b.has(sub.id),"Oferta pulou a triagem ou consumiu RNG")
	var banned := group[5]
	var card := Calendar._new_event(w,w.week + 2,0,"Suspensão","Las Vegas","USA",6)
	var bout := Matchmaker.make_bout(w,card,banned,ready)
	Social.apply_choice(w,banned,{"a":{"kind":"aposta","susp":16}},0)
	check(banned.suspension == 16 and banned.bout_id < 0 and bout.status == "cancelada","Atleta seguiu escalado após suspensão")
	var today := Calendar._new_event(w,w.week,0,"Retorno","Recife","BRA",4)
	banned.suspension = 0
	var late := Matchmaker.make_bout(w,today,banned,ready)
	ready.injury = {"name":"Concussão","weeks":1}
	Career._check_injuries(w)
	check(late.status == "cancelada" and ready.bout_id < 0, "Lesão ativa na semana do evento")
	w.week = ev.week
	w.incidents.clear()
	w.incidents.append({"bout":b.id,"event":ev.id,"kind":"peso","done":false})
	group[0].injury = {"name":"Distensão","weeks":1}
	Career._check_injuries(w)
	Career._check_injuries(w)
	check(FightWeek.pending(w, ev).size() == 1 and w.incidents[0].done and b.status == "marcada","Faltou opção de substituição na liga ou abriu duas vezes")
	FightWeek.resolve_default(w,ev)
	check(b.status == "cancelada","Lesão ignorada na virada automática")
	print("Substituição, alta médica e suspensão · erros ",errors)
	quit(1 if errors else 0)
