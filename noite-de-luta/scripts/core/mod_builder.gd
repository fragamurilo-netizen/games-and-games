class_name ModBuilder
extends RefCounted
## Os pacotes que o jogador monta no próprio jogo. Cada um é um pacote instalado como os outros,
## na mesma pasta e no mesmo formato, com o id na lista `meus` do estado. Cada mudança é gravada na
## hora; os nomes só entram no jogo em `apply`, para a carreira aberta não ficar com metade deles.

static var dirty := false
## O último pacote em que o jogador mexeu: é para ele que vai o atleta levado da carreira.
static var last := ""


static func mine() -> Array:
	return ModPacks.library().filter(func(p: Dictionary) -> bool: return p.meu)


static func get_pack(id: String) -> Dictionary:
	var p := ModPacks.installed(id)
	return p if not p.is_empty() and p.meu else {}


## Cria um pacote vazio e devolve o id ("" quando não dá).
static func create(title: String, author: String) -> String:
	var state := ModPacks._state()
	if state.ordem.size() >= ModPacks.MAX_PACKS:
		return ""
	var stem := RealPhotos.slug(title, "").left(24).trim_suffix("-")
	var id := "meu-%s-%s" % [stem if stem != "" else "pacote", Crypto.new().generate_random_bytes(3).hex_encode()]
	var m := ModPacks._manifest(JSON.stringify({"formato": ModPacks.FORMAT, "id": id, "revisao": 1, "nome": title, "autor": author,
		"licenca": "", "resumo": ""}).to_utf8_buffer())
	if m.is_empty() or DirAccess.make_dir_recursive_absolute(ModPacks.ROOT + id) != OK or not ModPacks._write_manifest(ModPacks.ROOT + id, m):
		return ""
	state.ordem.append(id)
	state.meus.append(id)
	if not ModPacks._save_state(state):
		return ""
	# Um pacote vazio não troca nada: basta reler a lista.
	ModPacks._loaded = false
	last = id
	return id


## O pacote que recebe o que vem de fora do editor. Cria o primeiro quando não há nenhum.
static func current() -> String:
	if not get_pack(last).is_empty():
		return last
	var own := mine()
	last = String(own[-1].id) if not own.is_empty() else create(I18n.t("Meu pacote"), I18n.t("Eu"))
	return last


static func _save(p: Dictionary) -> bool:
	p.edicao = int(p.edicao) + 1
	dirty = true
	last = p.id
	return ModPacks._write_manifest(ModPacks.ROOT + String(p.id), p)


static func describe(id: String, values: Dictionary) -> bool:
	var p := get_pack(id)
	if p.is_empty():
		return false
	for key: String in ["nome", "autor", "licenca", "resumo"]:
		if values.has(key):
			var s := ModPacks._text(values[key], 200 if key == "resumo" else 84)
			if s == "" and key in ["nome", "autor"]:
				return false
			p[key] = s
	return _save(p)


## Troca os campos de texto e cor de uma linha. A imagem e a aparência ficam. Devolve o motivo da
## recusa ou "".
static func edit(id: String, part: String, name: String, values: Dictionary) -> String:
	var p := get_pack(id)
	if p.is_empty():
		return "O pacote não existe mais."
	var row := ModPacks.clean(part, values)
	for key: String in ModPacks.TEXTS[part]:
		if String(values.get(key, "")).strip_edges() != "" and not row.has(key):
			return "Este texto é comprido demais ou tem um caractere que o jogo não aceita."
	if row.get("nome", "") == name:
		row.erase("nome")
	if row.has("nome") and part != "ligas":
		var other := ModTable.find(part, row.nome)
		if other != "" and other != name and not (p[part].get(other, {}) as Dictionary).has("nome"):
			return "Já existe um nome igual a este no jogo."
		for key: String in p[part]:
			if key != name and String(p[part][key].get("nome", "")).to_lower() == String(row.nome).to_lower():
				return "Este nome já está em uso neste pacote."
	var before: Dictionary = p[part].get(name, {})
	for key: String in [ModPacks.IMAGES[part], "modelo"]:
		if before.has(key):
			row[key] = before[key]
	return _put(p, part, name, row)


static func _put(p: Dictionary, part: String, name: String, row: Dictionary) -> String:
	if row.is_empty():
		p[part].erase(name)
	else:
		p[part][name] = row
	return "" if _save(p) else "Não foi possível gravar. Confira o espaço livre."


static func clear(id: String, part: String, name: String) -> void:
	var p := get_pack(id)
	if p.is_empty() or not p[part].has(name):
		return
	set_image(id, part, name, null)
	p[part].erase(name)
	_save(p)


## Foto do atleta ou escudo da academia e da liga. `null` tira a imagem.
static func set_image(id: String, part: String, name: String, img: Image) -> String:
	var p := get_pack(id)
	if p.is_empty():
		return "O pacote não existe mais."
	var key: String = ModPacks.IMAGES[part]
	var row: Dictionary = p[part].get(name, {})
	var folder := ModPacks.ROOT + id + "/"
	var old := String(row.get(key, ""))
	if img == null:
		row.erase(key)
	else:
		var big := maxi(img.get_width(), img.get_height())
		if big > 640:
			img = img.duplicate()
			img.resize(maxi(1, img.get_width() * 640 / big), maxi(1, img.get_height() * 640 / big), Image.INTERPOLATE_LANCZOS)
		# Nome novo a cada troca: os retratos guardados na memória são achados pelo caminho.
		var path := "%s/%s-%d-%d.png" % [part, RealPhotos.slug(name, ""), int(p.revisao), int(p.edicao) + 1]
		if img.save_png(folder + ModPacks._file_of(part, path)) != OK:
			return "Não foi possível gravar. Confira o espaço livre."
		row[key] = path
	if old != "" and old != String(row.get(key, "")):
		DirAccess.remove_absolute(folder + ModPacks._file_of(part, old))
	return _put(p, part, name, row)


## Onde está a imagem de uma linha, para a prévia do editor. "" quando não tem.
static func image_path(p: Dictionary, part: String, name: String) -> String:
	var path := String((p[part].get(name, {}) as Dictionary).get(ModPacks.IMAGES[part], ""))
	return "" if path == "" else ModPacks.ROOT + String(p.id) + "/" + ModPacks._file_of(part, path)


## Junta uma lista colada ou uma planilha ao pacote. {"feitos": n, "sobras": [...]}
static func paste(id: String, part: String, text: String) -> Dictionary:
	var p := get_pack(id)
	var got := ModTable.parse(part, text)
	var n := 0
	if p.is_empty():
		return {"feitos": 0, "sobras": []}
	for name: String in got.linhas:
		p[part][name] = (p[part].get(name, {}) as Dictionary).merged(got.linhas[name], true)
		n += 1
	if n > 0:
		_save(p)
	return {"feitos": n, "sobras": got.sobras}


## Várias imagens de uma vez, cada uma com o nome de quem mostra.
static func paste_images(id: String, part: String, paths: PackedStringArray) -> Dictionary:
	var n := 0
	var lost := []
	for path: String in paths:
		var name := ModTable.owner(part, path)
		var img := RealPhotos.gallery_image(path) if name != "" else null
		if img == null or set_image(id, part, name, img) != "":
			lost.append(path.uri_decode().get_file().left(60))
		else:
			n += 1
	return {"feitos": n, "sobras": lost}


## A aparência que o atleta tem na carreira aberta (rosto, cabelo, corpo, tatuagens e roupa).
static func take_model(id: String, name: String, w: GameWorld, f: Fighter) -> bool:
	var preset := ModPacks.Collections.Preset.decode(JSON.stringify(ModPacks.Collections.Preset.capture(w, f)))
	var p := get_pack(id)
	if preset.is_empty() or p.is_empty():
		return false
	var row: Dictionary = p.atletas.get(name, {})
	row["modelo"] = preset
	return _put(p, "atletas", name, row) == ""


static func drop_model(id: String, name: String) -> void:
	var p := get_pack(id)
	if p.is_empty() or not p.atletas.has(name):
		return
	p.atletas[name].erase("modelo")
	_put(p, "atletas", name, p.atletas[name])


## Fecha o .cagemod para mandar a outra pessoa. A revisão sobe quando algo mudou desde a última
## vez, para quem já tem o pacote receber a versão nova. Devolve o motivo da falha ou "".
static func export(id: String, path: String) -> String:
	var p := get_pack(id)
	if p.is_empty():
		return "O pacote não existe mais."
	if p.atletas.is_empty() and p.academias.is_empty() and p.ligas.is_empty():
		return "O pacote ainda está vazio."
	var m := p.duplicate(true)
	for key: String in ["ativo", "meu", "origem", "edicao"]:
		m.erase(key)
	if int(p.edicao) > 0:
		m.revisao = mini(999999, int(p.revisao) + 1)
	var temp := ModPacks.ROOT + "saindo.part"
	var zip := ZIPPacker.new()
	if zip.open(temp) != OK:
		return "Não foi possível gravar. Confira o espaço livre."
	var ok := zip.start_file(ModPacks.MANIFEST) == OK and zip.write_file(JSON.stringify(m, " ").to_utf8_buffer()) == OK and zip.close_file() == OK
	for part: String in ModPacks.IMAGES:
		for name: String in m[part]:
			var file := image_path(p, part, name)
			if file != "" and ok:
				ok = zip.start_file(m[part][name][ModPacks.IMAGES[part]]) == OK and zip.write_file(FileAccess.get_file_as_bytes(file)) == OK and zip.close_file() == OK
	ok = zip.close() == OK and ok and ModPacks._zip_ok(temp)
	if ok:
		var out := FileAccess.open(path, FileAccess.WRITE)
		ok = out != null and out.store_buffer(FileAccess.get_file_as_bytes(temp))
		if out != null:
			out.close()
	DirAccess.remove_absolute(temp)
	if ok and int(p.edicao) > 0:
		p.revisao = m.revisao
		p.edicao = 0
		dirty = true
		ModPacks._write_manifest(ModPacks.ROOT + id, p)
	return "" if ok else "Não foi possível gravar. Confira o espaço livre."


## Põe no jogo o que foi editado. Devolve verdadeiro quando algum nome pode ter mudado.
static func apply() -> bool:
	if not dirty:
		return false
	dirty = false
	ModPacks.refresh()
	return true


## O zip para montar no computador: as planilhas com os nomes do jogo e as pastas das imagens.
static func blank(path: String) -> bool:
	var temp := ModPacks.ROOT + "saindo.part"
	DirAccess.make_dir_recursive_absolute(ModPacks.ROOT)
	var zip := ZIPPacker.new()
	if zip.open(temp) != OK:
		return false
	var ok := true
	for part: String in ModTable.PARTS:
		var list := []
		for row: Dictionary in ModTable.roster(part, null):
			list.append(row.nome)
		ok = ok and zip.start_file(part + ".csv") == OK and zip.write_file(ModTable.sheet(part, list, {}).to_utf8_buffer()) == OK and zip.close_file() == OK
	ok = ok and zip.start_file("LEIA-ME.txt") == OK and zip.write_file(I18n.t(GUIDE).to_utf8_buffer()) == OK and zip.close_file() == OK
	ok = zip.close() == OK and ok
	if ok:
		var out := FileAccess.open(path, FileAccess.WRITE)
		ok = out != null and out.store_buffer(FileAccess.get_file_as_bytes(temp))
	DirAccess.remove_absolute(temp)
	return ok


const GUIDE := "1. Preencha as planilhas. A primeira coluna é o nome no jogo: não mude. Linha sem nada escrito ao lado fica como está.\n2. Ponha as imagens nas pastas atletas, academias e ligas, com o nome de quem aparece. Exemplo: atletas/Alan Peres.jpg\n3. Junte tudo num .zip e abra no jogo em Mods, Explorar, Abrir arquivo do aparelho.\n\nUse só nomes, fotos e marcas seus ou com autorização."
