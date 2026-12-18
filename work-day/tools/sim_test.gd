extends Node
## Roda dias inteiros do escritório sem tela e imprime o balanço.
## godot --headless --path . -- --tool=sim_test --empresa=agencia --dias=5 [--chefe=tirano|bom|nada]

func _ready() -> void:
	var args := {"empresa": "agencia", "dias": "5", "chefe": "nada", "seed": "7"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	var sim := OfficeSim.new()
	sim.setup(args["empresa"], "m", int(args["seed"]))
	print("== %s: %d pessoas, R$ %s" % [sim.company["nome"], sim.staff.size(), OfficeSim._money(sim.money)])
	var acts := {}
	var events := 0
	sim.event_ready.connect(func(ev: Dictionary) -> void:
		events += 1
		print("   [evento %s] %s" % [sim.clock_text(), ev["titulo"]])
		var pick := 0
		if args["chefe"] == "tirano":
			pick = ev["escolhas"].size() - 1
		var r := sim.choose(pick)
		print("      -> ", ev["escolhas"][pick]["texto"], " | ", r))
	var reports: Array = []
	sim.day_ended.connect(func(r: Dictionary) -> void: reports.append(r))
	var steps := 0
	for d in int(args["dias"]):
		while not sim.day_over:
			sim.tick(0.5)
			steps += 1
			if steps % 60 == 0:
				for e in sim.staff:
					if e.present() and not e.act.is_empty():
						acts[e.act.get("id", "?")] = int(acts.get(e.act.get("id", "?"), 0)) + 1
			if steps % 240 == 0 and args["chefe"] != "nada":
				var alvo: Employee = sim.staff[randi() % sim.staff.size()]
				var pool := ["xingar", "humilhar", "cobrar", "mandar_trabalhar", "ameacar"] if args["chefe"] == "tirano" else ["elogiar", "conversar", "elogiar_publico", "mandar_cafe", "conversar"]
				var why := sim.boss_act(alvo.id, pool[randi() % pool.size()])
			if steps > 200000:
				print("travou")
				get_tree().quit(1)
				return
		var r: Dictionary = reports[-1]
		var prod := 0.0
		var mins := 0.0
		for e in sim.staff:
			prod += e.produzido_hoje
			mins += e.trabalho_min_hoje
		print("dia %d: receita %s salários %s custos %s caixa %s | produção %.0f pts (%.0f min trab/pessoa) | humor %.2f satisf %.2f | entregues %s atrasados %s saídas %s queixas %d | estilo %.0f" % [
			r["dia"], OfficeSim._money(r["receita"]), OfficeSim._money(r["salarios"]), OfficeSim._money(r["custos"]), OfficeSim._money(r["dinheiro"]),
			prod, mins / maxf(1, sim.active_staff().size()), r["humor"], r["satisfacao"], r["entregues"], r["atrasados"], r["saidas"], r["queixas"], r["estilo"]])
		for p: Dictionary in sim.projects:
			print("   projeto %s (%s): %.0f/%.0f, prazo dia %d, R$ %s" % [p["nome"], p["cliente"], p["feito"], p["pontos"], p["prazo_dia"], OfficeSim._money(p["valor"])])
		sim.next_day()
	print("atividades amostradas: ", acts)
	print("eventos: ", events, " | feed (últimos 12):")
	for i in mini(12, sim.log.size()):
		print("   ", sim.log[i]["hora"], " ", sim.log[i]["texto"])
	if not DB.errors.is_empty():
		print("ERROS DB: ", DB.errors)
	get_tree().quit(0)
