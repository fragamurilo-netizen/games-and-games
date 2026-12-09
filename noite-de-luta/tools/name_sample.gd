extends SceneTree
## Amostra de lutadores de um mundo novo: nome, apelido, país, origem, idade, estilo e começo da
## história, para olhar se os nomes e as trajetórias parecem gente de verdade.
## godot --headless --path . --script res://tools/name_sample.gd -- [--n=60] [--seed=7] [--nation=BRA]


func _initialize() -> void:
	var n := 60
	var seed := 7
	var nation := ""
	var bios := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a == "--bio":
			bios = true
		elif a.begins_with("--nation="):
			nation = a.substr(9)
	var w := Career.new_career("Equipe Sonda", "SND", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 300000.0, seed)
	var ids: Array = w.fighters.keys()
	ids.sort()
	var step := maxi(1, ids.size() / n)
	var shown := 0
	for i in range(0, ids.size(), 1 if nation != "" else step):
		var f: Fighter = w.fighters[ids[i]]
		if nation != "" and f.nation != nation:
			continue
		print("%s | \"%s\" | %s | %s | %d anos | %s/%s | %s | nível %d" % [f.display_name(), f.nickname, f.nation, String(f.look.get("cu", "")), f.age(w.year(), w.month()), f.base, f.base2, f.record_text(), f.level()])
		if bios:
			for l: String in Bio.lines(w, f):
				print("      " + l)
		shown += 1
		if shown >= n:
			break
	quit()
