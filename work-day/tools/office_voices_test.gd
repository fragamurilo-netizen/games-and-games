extends Node
## Mede tudo que aparece nos balões de dois expedientes sem intervenção,
## inclusive textos de outros sistemas. Repetição ignora troca de nomes.
var checks := 0
var failed := 0


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_shifts(cid)
		_examples(cid)
	print("Vozes · %d verificações · %d falhas" % [checks, failed])
	get_tree().quit(1 if failed else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(reason)


func _shifts(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid,"m",777)
	var times := {}
	var lines := {}
	var n := 0
	for day in 2:
		sim._next_check = INF
		for step in 1700:
			sim.tick(0.5)
			for who: Employee in sim.staff:
				if who.fala.is_empty() or times.get(who.id) == who.fala_ate:
					continue
				times[who.id] = who.fala_ate
				var spoken := who.fala
				for person: Employee in sim.staff:
					spoken = spoken.replace(person.apelido, "#")
				_check(not "{" in spoken and not "(a)" in spoken, cid + " · " + who.fala)
				lines[spoken] = int(lines.get(spoken, 0)) + 1
				n += 1
			if sim.day_over:
				break
		_check(sim.day_over, "fim do dia")
		if day == 0:
			sim.next_day()
	_check(lines.size() >= n * 0.45 and n > 100, "variedade em " + cid)
	print(cid, " · seed 777 · ", n, " falas · ", lines.size(), " diferentes · ", n - lines.size(), " repetições · ", sim.social.completed, " conversas")
	var ordered := lines.keys()
	ordered.sort_custom(func(a:String, b:String) -> bool: return lines[a] > lines[b])
	for line: String in ordered.slice(0,6):
		print("  ", lines[line], " × ", line)


func _examples(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 777)
	var a := sim.staff[0]
	var b := sim.staff[1]
	a.vida.gostos = []
	b.vida.gostos = []
	b.estado.estresse = 15
	b.rel(a.id).amizade = 35
	sim.social.life = null
	sim.social.world = null
	for key: String in ["break", "project", "review", "support"]:
		var first := {}
		for i in 8:
			var now := float(i * 60)
			if i == 0:
				sim.social._last_attempt.clear()
			sim.social.records.clear()
			if key in ["support", "review"]:
				a.mente.peer_plan = {"kind":key, "other":b.id, "until":now + 10}
			var start := sim.social.begin(a, b, 1, now, sim.projects[0].nome, 0.5 if key == "project" else 0.0)
			var reply := sim.social.advance(a, b, 1, now + 2.3)
			var end := sim.social.advance(a, b, 1, now + 4.6)
			_check(not start.is_empty() and reply.get("speaker") == b.id and end.get("closed",false), "três turnos")
			if i == 0:
				print(cid, " · ",key," · ",start," / ",reply.line," / ",end.line)
			first[start] = true
		_check(first.size() == 8, "aberturas distintas para " + key)
		print("  aberturas ",first.size(),"/8")
