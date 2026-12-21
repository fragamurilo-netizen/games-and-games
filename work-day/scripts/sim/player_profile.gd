extends RefCounted
## O crachá é do jogador. A mudança de empresa ou de elenco não o apaga.
static var path := "user://work_day_player.json"


static func _read() -> Dictionary:
	if FileAccess.file_exists(path):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if raw is Dictionary:
			return raw
	return {}


static func preferred() -> String:
	return "f" if _read().get("active") == "f" else "m"


static func original(sex: String) -> Dictionary:
	var look: Dictionary = DB.cfg("chefe." + sex).duplicate(true)
	# O modelo original em cena usava o nome "Chefe" como semente.
	look.nome = "Chefe"
	var genes := Anatomy.derive(look)
	look.rosto = genes.rosto
	look.corpo = genes.corpo
	return look


static func load_look(sex: String) -> Dictionary:
	var base := original(sex)
	var saved: Variant = _read().get(sex)
	if not saved is Dictionary:
		return base
	for key: String in saved:
		var v: Variant = saved[key]
		if key in ["rosto", "corpo"] and v is Dictionary:
			for gene: String in base[key]:
				var value: Variant = v.get(gene)
				if gene == "olhos_cor" and value is String and value.is_valid_html_color():
					base[key][gene] = value
				elif value is float or value is int:
					base[key][gene] = clampf(value, -1.0, 1.0)
		elif key == "acessorios" and v is Array:
			base[key] = v.filter(func(item: Variant) -> bool: return item is String and DB.looks.editor.acessorios.has(item))
		elif key == "cinto" and v is bool:
			base[key] = v
		elif key == "altura" and (v is int or v is float):
			base[key] = clampf(v, 1.45, 2.05)
		elif key == "idade" and (v is int or v is float):
			base[key] = clampi(int(v), 22, 85)
		elif v is String:
			if key == "nome" and not v.strip_edges().is_empty():
				base[key] = v.strip_edges().left(24)
			elif (key == "pele" or key.ends_with("_cor") or key.begins_with("cor_")) and v.is_valid_html_color():
				base[key] = v
			elif key == "calca" and DB.clothes.pecas.has(v) or key == "calcado" and DB.clothes.calcados.has(v):
				base[key] = v
			elif key == "metal" and v in ["prata", "ouro"]:
				base[key] = v
			elif DB.looks.editor.get("estampa_blusa" if key == "estampa_calca" else key, {}).has(v):
				base[key] = v
	if base.blusa.begins_with("vestido"):
		base.erase("calca")
	return base


static func save_look(look: Dictionary) -> Error:
	var profiles := _read()
	profiles[look.sexo] = look
	profiles.active = look.sexo
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(profiles))
	f.flush()
	var result := f.get_error()
	f.close()
	if result != OK:
		return result
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
