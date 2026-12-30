extends SceneTree
## godot --headless -s res://tools/reality_clearance.gd
var errors := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr(message)


func _initialize() -> void:
	var w := GameWorld.new()
	w.role = "presidente"
	w.rng.seed = 189
	var org := Team.new()
	org.id = w.new_id()
	org.kind = "organizacao"
	w.teams[org.id] = org
	w.user_team_id = org.id
	var group: Array[Fighter] = []
	for i in 9:
		var f := FighterGenerator.make(w,"M70",68.0,22)
		f.vida.ram = false
		f.record.w = 4
		f.record.l = 1
		w.fighters[f.id] = f
		group.append(f)
	var red := group[0]
	var blue := group[1]
	red.suspension = 3
	blue.dope.left = 27
	group[2].injury = {"weeks":2}
	group[3].rest_until = w.week + 7
	var available := Reality.prospects(w,"M70")
	check(available.has(group[4]),"Sem prospecto apto")
	for i in 4:
		check(not available.has(group[i]),"Inscrição indevida %d" % i)
		check(not Reality._coach_free(w,group[i],"M70"),"Técnico indisponível %d" % i)
	var s := {"n":1,"st":"casa","div":"M70","ep":0,"round":4,"team":{},"bouts":{},"next":0,
		"pairs":[[red.id,blue.id],[group[2].id,group[3].id]],"c":[group[4].id,group[5].id],"res":[-1,-1]}
	w.reality = {"s":s}
	for i in 4:
		group[i].promo.rs = 1
		s.team[str(group[i].id)] = i%2
	for i in [4,5]:
		group[i].promo.rc = 1
	Reality._schedule(w)
	var ev := Reality.next_episode(w)
	check(ev != null and ev.week == w.week + 7,"Episódio durante descanso")
	check(not Reality.busy(blue) and blue.bout_id < 0 and s.pairs[0][1] != blue.id,"Reserva não entrou")
	check(s.team[str(s.pairs[0][1])] == 1,"Reserva trocou de time")
	var first := w.bout(red.bout_id)
	red.suspension = 12
	Reality._verify(w,first)
	check(first.status == "cancelada" and red.bout_id < 0,"Suspensão após marcação")
	# Final mais tarde, com técnico indisponível.
	var finalists: Array = [s.pairs[0][1],group[3].id]
	Career.cancel_bout(w,w.bout(group[3].bout_id),"ensaio")
	s.res = finalists
	group[4].suspension = 30
	Calendar._new_event(w,w.week+3,2,"Antes da liberação","Las Vegas","USA",6)
	var future := Calendar._new_event(w,w.week+8,2,"Após liberação","Las Vegas","USA",6)
	Reality._book_finale(w)
	check(s.st == "final" and s.fin == future.id,"Data da final")
	check(not s.has("cb") and group[4].bout_id < 0,"Técnico suspenso na final")
	print("Inscrição e técnicos · lesão, suspensão, antidoping, descanso, reserva, remarcação e final · erros ",errors)
	quit(1 if errors else 0)
