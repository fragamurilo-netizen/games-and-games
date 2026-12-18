extends SceneTree
## Gera o save de uma carreira de presidente do UFC no Mundo real, com N semanas, e mede quanto
## custa criar o mundo e virar cada semana. Serve de base para o screens_perf.
## godot --headless --path . --script res://tools/ufc_save_dump.gd -- --out=/tmp/ufc.json --weeks=20


func _initialize() -> void:
	var out := "/tmp/ufc.json"
	var weeks := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	var t0 := Time.get_ticks_usec()
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color("#D20A0A"), Color("#0B0B0D"), Org.UFC_FUNDS[1], 2027, "Las Vegas", "UFC APEX", true)
	print("criar o mundo real do UFC: %.0f ms, %d lutadores" % [float(Time.get_ticks_usec() - t0) / 1000.0, w.fighters.size()])
	var times: Array = []
	Career.prof_on = "--prof" in OS.get_cmdline_user_args()
	Career.prof.clear()
	Career.prof_n.clear()
	for i in weeks:
		var tw := Time.get_ticks_usec()
		Career.advance_week(w, true)
		times.append(float(Time.get_ticks_usec() - tw) / 1000.0)
	if not times.is_empty():
		var s := 0.0
		for v: float in times:
			s += v
		times.sort()
		print("virar a semana: média %.0f ms, mediana %.0f ms, pior %.0f ms (%d semanas)" % [s / times.size(), times[times.size() / 2], times[-1], times.size()])
	if Career.prof_on:
		Career.prof_on = false
		var keys: Array = Career.prof.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return float(Career.prof[a]) > float(Career.prof[b]))
		for k: String in keys:
			var per := float(Career.prof[k]) / float(maxi(1, weeks))
			if per >= 1.0:
				print("   %-40s %7.1f ms por semana" % [k, per])
	t0 = Time.get_ticks_usec()
	var txt := JSON.stringify(w.to_dict())
	print("montar o save: %.0f ms (%d KB)" % [float(Time.get_ticks_usec() - t0) / 1000.0, txt.length() / 1024])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	print("save escrito: ", out, " semana ", w.week, " lutadores ", w.fighters.size())
	quit()
