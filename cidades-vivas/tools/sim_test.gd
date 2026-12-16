extends Node
## Teste da vida da cidade sem tela: gera os moradores, roda um dia acelerado e mostra o que
## cada um anda fazendo (agenda, trabalho, ônibus, conversa), quanto custam os caminhos e se
## alguém travou.
##   godot --headless --path . -- --tool=sim_test --horas=24


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var hours := 24.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--horas="):
			hours = float(a.substr(8))
	var world := Node3D.new()
	add_child(world)
	var res := CityBuilder.build(DB.cities["porto_aurora"], world)
	var nav := Nav.new()
	nav.build(res)
	var t0 := Time.get_ticks_usec()
	var n_paths := 20
	for i in n_paths:
		var a: Building = res.buildings[i % res.buildings.size()]
		var b: Building = res.buildings[(i * 7 + 3) % res.buildings.size()]
		nav.path(a.entrance_inside, a.bid, 0, b.entrance_inside, b.bid, 0)
	print("caminho médio: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0 / n_paths))
	var sim := SimWorld.new()
	add_child(sim)
	Clock.paused = true
	sim.setup(res, nav)
	var tr := Traffic.new()
	world.add_child(tr)
	tr.setup(res)
	tr.focus = Vector3(0, 0, 1e6)
	tr.bus_at_stop.connect(sim.on_bus_at_stop)
	var steps := int(hours * 60.0 / 0.5)
	var t1 := Time.get_ticks_msec()
	var report_every := int(steps / 8)
	for i in steps:
		Clock.advance(0.5)
		tr._physics_process(0.5)
		sim._process(0.5)
		if i % report_every == 0:
			var hist := {}
			for p: Person in sim.people:
				var k := "%s" % (p.label.get_slice(":", 0) if p.state != Person.ACT else p.label)
				hist[k] = int(hist.get(k, 0)) + 1
			var keys := hist.keys()
			keys.sort_custom(func(x: String, y: String) -> bool: return hist[x] > hist[y])
			var top := []
			for k in keys.slice(0, 9):
				top.append("%s %d" % [k, hist[k]])
			print("%s %s | %s" % [Clock.date_label(), Clock.hhmm(), ", ".join(top)])
	print("simulação: %.1f h em %d ms" % [hours, Time.get_ticks_msec() - t1])
	var p: Person = sim.people[3]
	print("exemplo: %s, %d anos, %s, traços %s, emprego %s, humor %s, agora: %s" % [p.full_name(), p.age, p.sex, p.traits, p.job, p.mood_label(), p.label])
	get_tree().quit()
