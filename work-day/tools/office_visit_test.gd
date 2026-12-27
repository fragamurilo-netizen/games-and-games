extends Node
var count := 0
var failed := 0


func check(ok: bool, name: String) -> void:
	count += 1
	if not ok:
		push_error(name)
		failed += 1


func _wait_for_guest(s: OfficeSim) -> bool:
	for i in 220:
		if s.visit.phase == "choose":
			return true
		s.tick(0.25)
	return false


func _ready() -> void:
	for cid in ["agencia","advocacia","atendimento"]:
		for branch in 6:
			var s := OfficeSim.new()
			s.setup(cid, "m", 35)
			s._next_check = INF
			for i in 22:
				s.tick(0.25)
			if branch % 2:
				s.boss.pos = s.layout.entrance_in
				s.boss.sentado = false
			var actor: Employee = null
			for e: Employee in s.staff:
				if s.visit.start(e.id) == "":
					actor = e
					break
			check(actor != null, cid + " visita disponível")
			if not actor:
				continue
			var slot: int = actor.slot.i
			check(actor.ocupado_chefe and s.reserved[slot] == actor.id, "reserva na sala")
			if branch == 0:
				s.visit.finish()
			else:
				check(_wait_for_guest(s), cid + " visita " + str(branch))
				if s.visit.phase != "choose":
					continue
				check(s.layout.room_at(actor.pos) == s.layout.room_at(s.boss.pos) and s.boss.sentado and actor.pose == "sentado", "ambos sentados")
				var action: String = ["", "idea", "joke", "pressure", "early", "flertar"][branch]
				check(s.visit.choose(action), action)
				check(not s.visit.choose(action), "sem repetir efeito")
				check(not s.encounter("boss").is_empty(), "câmera e gestos")
				for i in 24:
					s.tick(0.25)
				if branch == 1:
					check(s.visit.choose("approve"), "autonomia após ouvir a ideia")
					check(actor.mente.personal_day.approved, "autonomia real")
				if branch == 4:
					check(actor.status in ["saindo","casa"], "dispensa")
				if branch == 5:
					check(s.bonds.state(actor).stage in ["boundary","interest","ambiguous"], "flerte com resposta")
				s.visit.finish()
			check(not actor.ocupado_chefe and s.boss.task.is_empty() and not s.reserved.has(slot), "fim da conversa")
	print("Visita na sala | verificações ", count, " | falhas ", failed)
	get_tree().quit(1 if failed else 0)
