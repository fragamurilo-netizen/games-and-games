extends "res://tools/page_shots_runner.gd"
## Telas das outras ligas e dos lutadores de fora do UFC, dobra a dobra (3.35): o mesmo save do
## page_shots, para comparar o capricho com as telas do UFC.
## xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 \
##   --script res://tools/design_shots.gd -- --runner=leagues_shots_runner --out=DIR --in=SAVE.json


func _run() -> void:
	var in_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			in_path = a.substr(5)
	var raw := FileAccess.get_file_as_string(in_path)
	if raw.find("\n") > 0 and raw.find("\n") < 400:
		raw = raw.substr(raw.find("\n") + 1)
	var w := GameWorld.from_dict(JSON.parse_string(raw))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	GameManager.world = w
	GameManager.world_changed.emit()
	var only_fighter := OS.get_cmdline_user_args().has("--so-lutador")
	for s: String in ([] if only_fighter else ["competicao", "circuito"]):
		UIManager.goto("hub")
		UIManager.push(s)
		await _page(s, 3)
	# O lutador mais forte com contrato numa liga de fora do UFC.
	var best: Fighter = null
	for f: Fighter in w.fighters.values():
		if Leagues.org_of(f) == "" or f.fights() < 3:
			continue
		if best == null or f.rating > best.rating:
			best = f
	if best != null:
		for tab: String in ["ficha", "carreira"]:
			UIManager.goto("hub")
			UIManager.push("fighter", {"id": best.id, "tab": tab})
			await _page("fora_" + tab, 3)
	print("fim")
	get_tree().quit()
