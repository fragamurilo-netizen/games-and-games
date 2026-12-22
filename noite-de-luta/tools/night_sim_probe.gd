extends Node
## XDG_DATA_HOME=$(mktemp -d /tmp/cage-night-XXXXXX) godot --headless res://tools/night_sim_probe.tscn

const Night := preload("res://scripts/ui/screens/night_screen.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not OS.get_user_data_dir().contains("/cage-night-") or GameManager.any_save():
		push_error("Use um perfil de teste vazio.")
		get_tree().quit(1)
		return
	AppSettings.reduce_motion = true
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	for i in 8:
		await get_tree().process_frame
	await UIManager.screens_ready()
	var w := Org.new_career("Liga", "LGC", "USA", Color.WHITE, Color.BLACK, Org.START_FUNDS[1], 2027)
	GameManager.start_career(w)
	for ev: FightEvent in Org.upcoming_events(w):
		var all := Night.simulation_queue(w, ev)
		var prelim := Night.simulation_queue(w, ev, true)
		if prelim.size() < 3 or prelim.size() != all.size() - 1:
			continue
		w.week = ev.week
		UIManager.goto("hub")
		UIManager.push("night", {"id":ev.id})
		await get_tree().process_frame
		var screen := UIManager.current() as Night
		assert(screen.find_child("NightQueue", true, false) != null and not UIManager.has_modal())
		UIManager.back.call_deferred()
		await screen._simulate(w, ev, all)
		assert(Night.simulation_queue(w, ev) == all and not UIManager.has_modal())
		await screen._simulate(w, ev, [all.front()])
		assert(not UIManager.has_modal() and all.front().status == "feita")
		assert(screen.find_child("Result%d" % all.front().id, true, false) != null)
		Night.Cycle.show(w, ev, all.front())
		assert(UIManager.has_modal())
		UIManager.close_modal()
		var first_result: Dictionary = all.front().result.duplicate(true)
		await screen._simulate(w, ev, prelim)
		assert(Night.simulation_queue(w, ev) == [all.back()] and all.back().main_event)
		assert(first_result == all.front().result)
		assert(not UIManager.has_modal())
		await screen._simulate(w, ev, Night.simulation_queue(w, ev))
		assert(Night.simulation_queue(w, ev).is_empty() and not ev.closed)
		assert(not UIManager.has_modal() and all.back().status == "feita")
		print("OK · luta avulsa, parada antes da principal, conclusão e bônus pendentes")
		get_tree().quit()
		return
	push_error("Faltou um card com preliminares e principal")
	get_tree().quit(1)
