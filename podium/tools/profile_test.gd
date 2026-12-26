extends Node
## Biografias do elenco e do atleta criado. Não monta cenas nem grava progresso.
## godot --headless --path . -- --tool=profile_test
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		print("FALHOU ", message)
		failures += 1


func _ready() -> void:
	Save.dry = true
	var lives := {}
	var skills := {}
	var voices := {}
	var count := 0
	seed(857)
	var expected := randi()
	seed(857)
	for ev: Dictionary in DB.sports:
		var id := str(ev["id"])
		var key := Person.Story.discipline({}, ev)
		check(Person.Story.SKILLS.has(key), "especialidade de " + id)
		for i in 16:
			var p := Roster.person(ev, "BRA" if i % 2 == 0 else "JPN", 17 + i)
			var before := p.duplicate(true)
			var a := Person.profile(p, ev)
			check(a == Person.profile(p, ev), "ficha repetida de " + id)
			check(a["fala"] == Person.quote(p, 0, ev), "fala de chegada de " + id)
			for moment in 3:
				var line := Person.quote(p, moment, ev)
				voices[line] = true
				check(not line.is_empty(), "fala de " + id)
			check(p == before, "ficha alterou o atleta de " + id)
			# O mesmo titular recebe outra semente de prova ao mudar de inscrição.
			p["visual"] = p["semente"]
			p["semente"] += 113
			var other := Person.profile(p, Roster.event("arco"))
			for field: String in ["bio", "motivacao", "curiosidade", "cidade", "nascimento", "jeito"]:
				check(a[field] != "" and a[field] == other[field], "identidade de %s em %s" % [field, id])
			lives[a["bio"]] = true
			skills[a["tecnica"]] = true
			count += 1
	check(randi() == expected, "perfil consumiu o sorteio global")
	check(lives.size() >= 30 and skills.size() >= 200 and voices.size() >= 100, "variedade do elenco")
	print("%d fichas, %d trajetórias, %d técnicas, %d falas, %d falhas" % [count, lives.size(), skills.size(), voices.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)
