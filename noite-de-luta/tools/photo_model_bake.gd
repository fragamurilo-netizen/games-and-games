extends SceneTree
## Grava data/world/modelos_foto.json (3.16): os traços do rosto medidos nas fotos de cada
## atleta do Mundo real, pelo mesmo caminho do botão "Modelar boneco pelas fotos".
## As fotos ficam fora do repositório (só os números entram no jogo).
## godot --headless --path . --script res://tools/photo_model_bake.gd -- --fotos=/opt/treino/fotos_elenco \
##   [--out=res://data/world/modelos_foto.json]
## Com muitas fotos, meça antes em Python (mesmo detector e pontos, bem mais rápido) e passe
## --medidas=arquivo.json no lugar de --fotos (tools/modelagem/medir_fotos.py).
## Cada subpasta de --fotos tem o nome do atleta no jeito do site do UFC (alex-pereira).
## Só entram os eixos an_* da cabeça: pele, cabelo e barba continuam da ficha revisada.

func _initialize() -> void:
	var folder := "/opt/treino/fotos_elenco"
	var out := "res://data/world/modelos_foto.json"
	var pre := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--medidas="):
			pre = JSON.parse_string(FileAccess.get_file_as_string(a.substr(10)))
		elif a.begins_with("--fotos="):
			folder = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
	if not PhotoModel.ready():
		push_error("PhotoModel sem dados")
		quit(1)
		return
	# Medir a partir do estudo feito à mão, sem as medidas gravadas antes.
	RealPhotos.use_baked(false)
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var by_slug := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	var athletes := {}
	var dirs := PackedStringArray(pre.keys()) if not pre.is_empty() else DirAccess.get_directories_at(folder)
	dirs.sort()
	var t0 := Time.get_ticks_msec()
	var photos := 0
	var no_face := 0
	for key: String in dirs:
		var f: Fighter = by_slug.get(key)
		if f == null:
			continue
		var measures: Array = []
		if not pre.is_empty():
			measures = pre[key]
			photos += measures.size()
		for file: String in ([] if not pre.is_empty() else DirAccess.get_files_at(folder.path_join(key))):
			if file.get_extension().to_lower() not in ["jpg", "jpeg", "png", "webp"]:
				continue
			var img := Image.load_from_file(folder.path_join(key).path_join(file))
			if img == null:
				continue
			photos += 1
			var m := PhotoModel.measure(img)
			if m.is_empty():
				no_face += 1
				continue
			measures.append(m)
		var result := PhotoModel.model_for(f, measures, w)
		if result.is_empty():
			continue
		var entry := {}
		for k: String in result.model:
			if k.begins_with("an_"):
				entry[k] = result.model[k]
		entry["fotos"] = int(result.combined.count)
		athletes[key] = entry
	var doc := {"_doc": "Traços do rosto (an_*) medidos em fotos de cada atleta pelo PhotoModel (tools/photo_model_bake.gd). Completam o estudo de data/world/retratos_reais.json.",
		"versao": PhotoModel.VERSION, "atletas": athletes}
	var fh := FileAccess.open(out, FileAccess.WRITE)
	fh.store_string(JSON.stringify(doc, "\t", true))
	fh.close()
	print("modelos: %d atletas, %d fotos (%d sem rosto) em %d s → %s" % [athletes.size(), photos, no_face, (Time.get_ticks_msec() - t0) / 1000, out])
	quit()
