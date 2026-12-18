extends Node
## Teste dos marcos do mapa (data/world/marcos.json): cada um precisa achar lugar no relevo e a
## célula onde ele fica precisa montar sem erro, com a obra de pé (paredes, colisão).
## Uso: godot --headless --path . -- --tool=marcos_test

func _ready() -> void:
	var d := WorldData.new()
	if not d.load_all():
		push_error("marcos_test: mundo não carregou")
		get_tree().quit(1)
		return
	var veg := Vegetation.new()
	veg.load_defs()
	var want: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/world/marcos.json")) as Dictionary)["marcos"]
	var bad := 0
	var seen := {}
	for s: Dictionary in d.wilds.marcos:
		seen[s["nome"]] = true
		var cell := d.wilds.home_cell(s)
		var t0 := Time.get_ticks_msec()
		var c := WorldCell.build(d, veg, cell.x, cell.y)
		var ms := Time.get_ticks_msec() - t0
		var near := 0
		var R: float = float(s["r"]) * 2.5 + 20.0
		for bx: Array in c.boxes:
			var o: Vector3 = (bx[0] as Transform3D).origin
			if Vector2(o.x - float(s["x"]), o.z - float(s["z"])).length() < R:
				near += 1
		var y := float(s.get("y", 0.0))
		print("marco %-26s %-16s x=%8.1f z=%8.1f y=%7.1f rot=%5.2f chão=%7.1f | célula %s em %d ms, %d colisões perto" % [
			s["nome"], s["modelo"], s["x"], s["z"], y, s["rot"], d.base_height(s["x"], s["z"]), str(cell), ms, near])
		if near == 0 and String(s["modelo"]) != "veu":
			push_error("marcos_test: %s sem nada de pé" % s["nome"])
			bad += 1
	for nome: String in want:
		if not seen.has(nome):
			print("marco %s ficou sem lugar" % nome)
	print("marcos: %d de %d no mapa (índice do campo em %.0f ms)" % [d.wilds.marcos.size(), want.size(), d.wilds.ms_index])
	get_tree().quit(1 if bad > 0 else 0)
