extends Node
## Percorre os capítulos pelo sistema de história e conversa com o elenco pelo chat real.
const Arc := preload("res://scripts/story/story_arc.gd")
const After := preload("res://scripts/ai/story_dialogue.gd")
var failed := 0
var checks := 0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failed += 1


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		if "--agency-only" in OS.get_cmdline_user_args() and cid != "agencia":
			continue
		var unique := {}
		for pick in 2:
			var s := OfficeSim.new()
			s.setup(cid, "m", 210)
			var campaign := Arc.new()
			campaign.setup(s)
			_check(After.respond(s, s.staff[0], "e a reuniao").is_empty(), "sem spoiler")
			for chapter in campaign.book.chapters.size():
				s.day = chapter + 1
				var cast := campaign.scene_cast(chapter)
				_check(campaign.choose(chapter, pick, cast), "decisão %s %d %d" % [cid, chapter, pick])
				var before := s.money
				for role: String in ["a", "b"]:
					var e: Employee = s.by_id[cast[role].id]
					e.status = "presente"
					var first := s.ai.chat(e.id, "O que você achou da reunião?")
					var next := s.ai.chat(e.id, "Por quê?")
					for line: Dictionary in [first, next]:
						_check(line.ato == "enredo" and line.acao == "", "resposta de quem estava na sala " + e.id)
						_check(not unique.has(line.fala), "fala inédita " + str(line.fala))
						unique[line.fala] = true
					var other: String = cast["a" if role == "b" else "b"].name
					_check(s.ai.chat(e.id, "Me conta mais").fala.contains(other), "ouvir a outra pessoa")
					_check(After.respond(s, e, "marcar reuniao para amanha").is_empty(), "não confunde agenda com história")
				for e: Employee in s.active_staff():
					if e.id not in [cast.a.id, cast.b.id]:
						_check(After.respond(s, e, "e aquela decisao").contains(cast.a.name), "quem não estava presente indica uma testemunha")
						break
				_check(s.money == before, "conversar não repete despesas")
			var saved := campaign.to_save()
			s.remove_meta(&"story_last")
			campaign.from_save(saved)
			var witness: Employee = s.by_id[campaign.history.back().cast.a.id]
			_check(s.ai.chat(witness.id, "O que achou da decisão?").ato == "enredo", "consulta da última escolha restaurada")
			s.abs_min += 60.0
			_check(After.respond(s, witness, "por que").is_empty(), "elipse expira")
		_check(unique.size() == 40, "vinte pares de respostas específicas em " + cid)
	print("Conversas após as reuniões | verificações ", checks, " | falhas ", failed)
	get_tree().quit(0 if failed == 0 else 1)
