extends "res://tools/monkey_runner.gd"
## Vazamento: repete o mesmo passeio (as cinco áreas, os primeiros botões de cada uma) várias
## vezes e mostra memória, objetos e nós órfãos depois de cada volta. Com os caches cheios, a
## memória e os órfãos não devem crescer de uma volta para a outra.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=leak_runner --out=/tmp/vaz [--voltas=6] [--papel=empresario] [--orfaos]

func _stats(tag: String) -> void:
	print("[vaz] %s mem %d MB objetos %d nós %d órfãos %d recursos %d" % [tag,
		OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])


func _lap(area: String) -> void:
	for i in 12:
		UIManager.close_all_modals()
		UIManager.switch_area(area)
		UIManager.pop_to_root()
		await _frames(3)
		var bs := _buttons(_host())
		if i >= bs.size():
			break
		var b: BaseButton = bs[i]
		var lab := _label(b)
		var bad := lab.contains("Fechar a semana") or lab.contains("Simular")
		for s: String in SKIP:
			bad = bad or lab.contains(s)
		if bad:
			continue
		var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
		_press(b)
		await _frames(6)
		UIManager.close_all_modals()
		await _frames(2)
		if Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) > orphans:
			print("[órfão novo] %s · %s" % [area, lab])


func _run() -> void:
	var role := "presidente"
	var laps := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--papel="):
			role = a.substr(8)
		if a.begins_with("--voltas="):
			laps = int(a.substr(9))
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	RealWorld.pending = true
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	else:
		w = Career.new_career("Teste", "TST", "BRA", "Recife", Color.RED, Color.BLUE, 250000, 2027)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(10)
	_stats("início")
	for lap in laps:
		for area: String in UIManager.tabs():
			await _lap(area)
		UIManager.close_all_modals()
		UIManager.switch_area("hub")
		UIManager.pop_to_root()
		await _frames(30)
		_stats("volta %d" % (lap + 1))
	if "--orfaos" in OS.get_cmdline_user_args():
		Node.print_orphan_nodes()
		for id: int in Node.get_orphan_node_ids():
			var n := instance_from_id(id) as Node
			if n == null:
				continue
			var kids := []
			for c in n.find_children("*", "", true, false).slice(0, 12):
				kids.append("%s:%s" % [c.get_class(), (c as Label).text.left(30) if c is Label else (c as Button).text.left(30) if c is Button else c.name])
			print("[órfão] ", n.get_class(), " ", kids)
	get_tree().quit()
