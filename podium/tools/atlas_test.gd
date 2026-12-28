extends Node
## Sem --out, cobre as dimensões do catálogo por amostragem. A exportação é integral e incremental.
const Atlas := preload("res://scripts/core/athlete_atlas.gd")


func _ready() -> void:
	Save.dry = true
	Save.d["marcas"] = {}
	var output := ""
	var first := 0
	var last := DB.sports.size()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		if arg.begins_with("--start="):
			first = maxi(0, int(arg.trim_prefix("--start=")))
		if arg.begins_with("--end="):
			last = mini(last, int(arg.trim_prefix("--end=")))
	var file: FileAccess
	if output != "":
		file = FileAccess.open(output, FileAccess.WRITE)
		if file == null:
			push_error("Não foi possível abrir o arquivo de saída.")
			get_tree().quit(1)
			return
	var entries := 0
	var pairs := 0
	var errors := 0
	for n in range(first,last):
		var ev: Dictionary = DB.sports[n]
		for k in DB.ordem.size():
			if file == null and k != n % DB.ordem.size() and ev.id != "100m":
				continue
			var cod: String = DB.ordem[k].cod
			var team := Atlas.roster(ev,cod)
			var seen := {}
			var names := {}
			for i in team.size():
				var row := Atlas.entry(ev,team[i],i)
				if row.is_empty() or row.pais != cod or row.prova_id != ev.id or row.nome.is_empty() or row.atributos.is_empty() or row.eventos.is_empty() or seen.has(row.id):
					print("Ficha incompleta ",cod," ",ev.id," ",i)
					errors += 1
					continue
				seen[row.id] = true
				if names.has(row.nome):
					print("Homônimo na mesma delegação ",row.id)
					errors += 1
				names[row.nome] = true
				if file != null:
					file.store_line(JSON.stringify(row,"",false))
				entries += 1
			if not seen.is_empty():
				pairs += 1
		if file != null:
			file.flush()
			print(n+1,"/",last," ",ev.id," ",pairs," pares, ",entries," fichas")
	if file != null:
		if file.get_error() != OK or pairs != (last-first) * DB.ordem.size():
			errors += 1
		file.close()
	elif pairs != DB.ordem.size() + DB.sports.size() - 1:
		errors += 1
	if DB.ordem.size() < 206 or DB.sports.size() < 166 or entries == 0:
		errors += 1
	print("Almanaque, %d pares, %d fichas, %d falhas" % [pairs,entries,errors])
	get_tree().quit(0 if errors == 0 else 1)
