extends "res://tools/trailer/luta_trailer_runner.gd"
## Carreira de presidente da maior liga: roda anos sem tela e guarda um save por ano em --out (ano_2027.save…).
## --anos=8 --semente=2027. O log traz os campeões de cada ano, para escolher quem contar no vídeo.

const Creation := preload("res://scripts/ui/screens/new_career_screen.gd")


func _ready() -> void:
	AppSettings.world_real = false
	GameManager.delete_save()
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	for i in 8:
		await get_tree().process_frame
	var w: GameWorld = Creation._make_world({"real": false, "top": true, "role": "presidente", "funds": 1, "dana": false, "seed": int(_arg("semente", "2027"))})
	GameManager.start_career(w)
	Tutorial.skip(w)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	print("liga: ", w.org_name if "org_name" in w else "")
	var y0 := w.year()
	var last := -1
	while w.year() < y0 + int(_arg("anos", "8")):
		if w.year() != last:
			last = w.year()
			w.pops.clear()
			GameManager.export_to("%s/ano_%d.save" % [out_dir, last])
			var line := []
			for d: Dictionary in DataDB.divisions():
				var c := w.fighter(int(w.champions.get(String(d.id), -1)))
				if c != null:
					line.append("%s %s#%d %s i%d n%d" % [d.id, c.display_name(), c.id, c.nation, c.age(w.year(), w.month()), c.level()])
			print("%d semana %d (%.0f s): %s" % [last, w.week, Time.get_ticks_msec() / 1000.0, "; ".join(line)])
		Career.advance_week(w, true)
		w.pops.clear()
	w.pops.clear()
	GameManager.export_to("%s/ano_%d.save" % [out_dir, w.year()])
	print("fim")
	get_tree().quit()
