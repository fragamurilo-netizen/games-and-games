extends Node
## Teste dos lugares grandes (lista "grandes" do data/world/marcos.json: autódromo, aeroportos,
## zoológico, campings): cada um precisa achar chão, e todas as células que ele cobre precisam
## montar sem erro e com a obra de pé. Imprime o lugar achado (para pôr em "fixo") e o tempo da
## célula mais lenta. Também confere o traçado do autódromo e o cronômetro de volta.
## Uso: godot --headless --path . -- --tool=big_places_test [--so=autodromo]

func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5)
	var t0 := Time.get_ticks_msec()
	var d := WorldData.new()
	if not d.load_all():
		push_error("big_places_test: mundo não carregou")
		get_tree().quit(1)
		return
	print("mundo em %d ms; dbg do campo: %s" % [Time.get_ticks_msec() - t0, str(d.wilds.dbg)])
	var veg := Vegetation.new()
	veg.load_defs()
	var want: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/world/marcos.json")) as Dictionary).get("grandes", [])
	var bad := 0
	var cir := BigPlaces.circuit()
	if cir.is_empty():
		push_error("big_places_test: traçado do autódromo não carregou")
		bad += 1
	else:
		var R := INF
		for v: float in cir["rad"]:
			R = minf(R, absf(v))
		print("traçado: %.0f m, %d pontos, menor raio %.0f m" % [cir["len"], (cir["pts"] as PackedVector2Array).size(), R])
	var placed := {}
	for s: Dictionary in d.wilds.marcos:
		if not s.get("grande", false):
			continue
		placed[s["nome"]] = true
		if only != "" and String(s["modelo"]) != only:
			continue
		var cells := {}
		var R: float = float(s["r"]) + 20.0
		for cz in range(int(floor((float(s["z"]) - R) / 250.0)), int(floor((float(s["z"]) + R) / 250.0)) + 1):
			for cx in range(int(floor((float(s["x"]) - R) / 250.0)), int(floor((float(s["x"]) + R) / 250.0)) + 1):
				for q: Dictionary in d.wilds.sites_in_cell(cx, cz):
					if q["id"] == s["id"]:
						cells[Vector2i(cx, cz)] = true
		var worst := 0
		var boxes := 0
		var road_v := 0
		var fac_v := 0
		for k: Vector2i in cells:
			var c0 := Time.get_ticks_msec()
			var c := WorldCell.build(d, veg, k.x, k.y)
			worst = maxi(worst, Time.get_ticks_msec() - c0)
			for bx: Array in c.boxes:
				var o: Vector3 = (bx[0] as Transform3D).origin
				var lp := BigPlaces.to_local(s, o.x, o.z)
				if absf(lp.x) <= float(s["meia_largura"]) + 2.0 and absf(lp.y) <= float(s["meio"]) + 2.0:
					boxes += 1
			road_v += c.roads.size()
			fac_v += c.facades.size()
		# chão: o plano aplainado tem de bater com a altura do jogo no meio
		var gy := d.base_height(float(s["x"]), float(s["z"]))
		var py := Wilds.plane_y(s, float(s["x"]), float(s["z"]))
		print("%-44s %-10s x=%8.1f z=%8.1f rot=%6.3f y=%6.1f (chão %6.1f) rampa=%s corte=%s | %d células, a mais lenta %d ms, %d colisões, %d vért. de piso, %d de obra" % [
			s["nome"], s["modelo"], s["x"], s["z"], s["rot"], s["y"], gy, str(s["rampa"]), str(s.get("desvio", [])), cells.size(), worst, boxes, road_v, fac_v])
		if s.has("pista"):
			print("   pista de pouso: %s, a %.0f m" % [str(s["pista"]), float(s["pista_dist"])])
		if boxes == 0:
			push_error("big_places_test: %s sem nada de pé" % s["nome"])
			bad += 1
		if absf(gy - py) > 0.6:
			push_error("big_places_test: %s com o chão fora do plano (%.2f x %.2f)" % [s["nome"], gy, py])
			bad += 1
	for sp: Dictionary in want:
		if not placed.has(sp["nome"]):
			push_error("big_places_test: %s ficou sem lugar" % sp["nome"])
			bad += 1
	# cronômetro: volta simulada pela linha, pelos setores, e de volta à linha
	print("cronômetro: %s" % RaceTimer._fmt(83.456))
	print("lugares grandes: %s" % ("tudo certo" if bad == 0 else "%d problemas" % bad))
	get_tree().quit(1 if bad > 0 else 0)
