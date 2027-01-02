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


## Uma cópia de um pacote instalado, para o jogador mexer. O original fica desligado: dois iguais ligados não
## mudam nada a mais. Devolve o id da cópia ou "".
static func copy_of(id: String) -> String:
	var p := ModPacks.installed(id)
	if p.is_empty():
		return ""
	var fresh := create(String(p.nome).left(70) + " " + I18n.t("(cópia)"), p.autor)
	if fresh == "":
		return ""
	var from := ModPacks.ROOT + id + "/"
	var to := ModPacks.ROOT + fresh + "/"
	for file: String in DirAccess.get_files_at(from):
		if file != ModPacks.MANIFEST and not file.ends_with(".part"):
			DirAccess.copy_absolute(from + file, to + file)
	var m := p.duplicate(true)
	m.merge({"id": fresh, "revisao": 1, "edicao": 1, "nome": String(p.nome).left(70) + " " + I18n.t("(cópia)")}, true)
	if not ModPacks._write_manifest(ModPacks.ROOT + fresh, m):
		ModPacks.remove(fresh)
		return ""
	ModPacks.enable(id, false)
	dirty = true
	last = fresh
	return fresh


## O pacote que recebe o que vem de fora do editor. Cria o primeiro quando não há nenhum.
static func current() -> String:
	if not get_pack(last).is_empty():
		return last
	var own := mine()
	last = String(own[-1].id) if not own.is_empty() else create(I18n.t("Meu pacote"), I18n.t("Eu"))
	return last


## O pacote ligado em que a página do atleta escreve. O que o jogador desligou continua desligado.
static func working() -> String:
	var p := get_pack(last)
	if not p.is_empty() and p.ativo:
		return last
	var on := mine().filter(func(q: Dictionary) -> bool: return q.ativo)
	last = String(on[-1].id) if not on.is_empty() else create(I18n.t("Meu pacote"), I18n.t("Eu"))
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
	if before.has("sem_apelido") and not values.has("sem_apelido") and not row.has("apelido"):
		row["sem_apelido"] = true
	for key: String in [ModPacks.IMAGES[part]] + KEPT:
		if before.has(key):
			row[key] = before[key]
	return _put(p, part, name, row)


## O que cada linha guarda além dos textos e das cores, com editor próprio.
const KEPT := ["modelo", "oficina", "ficha", "desenho"]


## Troca uma das peças da linha (`modelo`, `oficina` ou `ficha`); vazia, ela sai.
static func set_piece(id: String, part: String, name: String, key: String, data: Dictionary) -> bool:
	var p := get_pack(id)
	if p.is_empty() or not key in KEPT:
		return false
	var row: Dictionary = (p[part].get(name, {}) as Dictionary).duplicate(true)
	row.erase(key)
	if not data.is_empty():
		var good := ModPacks.clean(part, {key: data})
		if not good.has(key):
			return false
		row[key] = good[key]
	if _put(p, part, name, row) != "":
		return false
	_hold_images(p)
	return true


## A criação `kind` do jogador num atleta ou numa liga do pacote. {} tira.
static func dress(id: String, name: String, kind: String, data: Dictionary) -> bool:
	if kind == "competicao":
		return set_piece(id, "ligas", name, "ficha", data)
	var p := get_pack(id)
	if p.is_empty():
		return false
	var parts: Dictionary = ((p.atletas.get(name, {}) as Dictionary).get("oficina", {}) as Dictionary).duplicate(true)
	parts.erase(kind)
	if not data.is_empty():
		parts[kind] = data
	return set_piece(id, "atletas", name, "oficina", parts)


# --- Criações e capa ----------------------------------------------------------------------------

## Põe uma criação da Oficina no pacote, para quem instalar usar onde quiser. Devolve o id dela ou "".
static func add_creation(id: String, kind: String, title: String, data: Dictionary) -> String:
	if kind == "competicao":
		data = LeagueSheet.portable(id, data)
	var p := get_pack(id)
	if p.is_empty():
		return ""
	var rows: Dictionary = p.criacoes.get_or_add(kind, {})
	var key := ""
	for have: String in rows:
		if String(rows[have].nome).to_lower() == title.to_lower():
			# A mesma criação de novo é a versão nova dela.
			key = have
	if key == "":
		var total := 0
		for list: Dictionary in p.criacoes.values():
			total += list.size()
		if total >= ModPacks.MAX_CREATIONS:
			return ""
		key = Crypto.new().generate_random_bytes(5).hex_encode()
	rows[key] = {"nome": title, "dados": Workshop.clean(kind, data)}
	_hold_images(p)
	return key if _save(p) else ""


## A criação de um arquivo ou código, com as imagens dela, direto no pacote.
static func take_creations(id: String, list: Array) -> int:
	var n := 0
	for got: Dictionary in list:
		if add_creation(id, got.tipo, got.nome, got.dados) != "":
			n += 1
	return n


static func drop_creation(id: String, kind: String, key: String) -> void:
	var p := get_pack(id)
	if p.is_empty() or not (p.criacoes.get(kind, {}) as Dictionary).has(key):
		return
	p.criacoes[kind].erase(key)
	if p.criacoes[kind].is_empty():
		p.criacoes.erase(kind)
	_save(p)


## As imagens das criações ficam na pasta do pacote: ele continua inteiro se o jogador apagar a dele.
static func _hold_images(p: Dictionary) -> void:
	for image: String in ModPacks.images_of(p):
		var file := ModPacks.ROOT + String(p.id) + "/" + ModPacks._picture_file(image)
		if not FileAccess.file_exists(file):
			var bytes := WorkshopImages.bytes_of(image)
			if not bytes.is_empty():
				WorkshopImages.store(file, bytes)


static func cover_path(p: Dictionary) -> String:
	return ModPacks.ROOT + String(p.id) + "/" + ModPacks.COVER if p.has("capa") else ""


## A imagem que aparece na lista e no mod.io. `null` tira.
static func set_cover(id: String, img: Image) -> bool:
	var p := get_pack(id)
	if p.is_empty():
		return false
	var file := ModPacks.ROOT + id + "/" + ModPacks.COVER
	if img == null:
		p.erase("capa")
		DirAccess.remove_absolute(file)
		return _save(p)
	var big := maxi(img.get_width(), img.get_height())
	if big > 1280:
		img = img.duplicate()
		img.resize(maxi(1, img.get_width() * 1280 / big), maxi(1, img.get_height() * 1280 / big), Image.INTERPOLATE_LANCZOS)
	if img.save_png(file) != OK:
		return false
	p["capa"] = ModPacks.COVER
	return _save(p)


static func is_empty(p: Dictionary) -> bool:
	return p.atletas.is_empty() and p.academias.is_empty() and p.ligas.is_empty() and p.criacoes.is_empty()


## O que vale arrumar antes de mandar para os outros: [[gravidade, texto], ...]. 2 impede o mod.io de aceitar,
## 1 deixa o pacote pior, 0 é lembrete.
static func review(id: String) -> Array:
	var p := get_pack(id)
	var out := []
	if p.is_empty():
		return out
	if is_empty(p):
		out.append([2, I18n.t("O pacote ainda está vazio.")])
	if String(p.resumo).length() < 10:
		out.append([2, I18n.t("Escreva em Dados o que ele muda: é o texto que aparece na lista.")])
	if not p.has("capa"):
		out.append([2, I18n.t("Falta a capa.")])
	else:
		var front := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(cover_path(p)))
		if front == null or front.get_width() < 512 or front.get_height() < 288:
			out.append([2, I18n.t("A capa precisa de pelo menos 512 por 288.")])
	if p.licenca == "":
		out.append([0, I18n.t("Sem licença: quem baixar não sabe se pode usar as partes dele.")])
	var small := 0
	var lost := 0
	var same := {}
	for part: String in ModPacks.IMAGES:
		for name: String in p[part]:
			if ModTable.find(part, name) != name:
				lost += 1
			var path := image_path(p, part, name)
			if path != "":
				var img := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))
				if img == null or maxi(img.get_width(), img.get_height()) < 200:
					small += 1
			var title := String((p[part][name] as Dictionary).get("nome", "")).to_lower()
			if title != "" and part == "atletas":
				same[title] = int(same.get(title, 0)) + 1
	if small > 0:
		out.append([1, Fmt.plural(small, "imagem pequena demais: vai aparecer borrada", "imagens pequenas demais: vão aparecer borradas")])
	if lost > 0:
		out.append([1, Fmt.plural(lost, "nome que não existe mais no jogo", "nomes que não existem mais no jogo")])
	var twice := same.values().filter(func(n: int) -> bool: return n > 1).size()
	if twice > 0:
		out.append([1, Fmt.plural(twice, "nome repetido em dois atletas", "nomes repetidos em mais de um atleta")])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return out


static func _put(p: Dictionary, part: String, name: String, row: Dictionary) -> String:
	if row.is_empty():
		p[part].erase(name)
	else:
		p[part][name] = row
	return "" if _save(p) else ModPacks.NO_ROOM


static func clear(id: String, part: String, name: String) -> void:
	var p := get_pack(id)
	if p.is_empty() or not p[part].has(name):
		return
	set_image(id, part, name, null)
	p[part].erase(name)
	_save(p)


## A foto do atleta já no retrato: o rosto vira a régua, ou vale o quadro escolhido à mão.
static func set_portrait(id: String, name: String, img: Image, frame := Rect2i()) -> String:
	return set_image(id, "atletas", name, img, func(file: String) -> bool: return RealPhotos._save_path(file, img, frame, {}, null) == "")


## Foto do atleta ou escudo da academia e da liga. `null` tira a imagem. `write` grava o arquivo no lugar da cópia
## reduzida.
static func set_image(id: String, part: String, name: String, img: Image, write := Callable()) -> String:
	var p := get_pack(id)
	if p.is_empty():
		return "O pacote não existe mais."
	var key: String = ModPacks.IMAGES[part]
	var row: Dictionary = p[part].get(name, {})
	var folder := ModPacks.ROOT + id + "/"
	var old := String(row.get(key, ""))
	row.erase("desenho")
	if img == null:
		row.erase(key)
	else:
		if part == "ligas" and row.has("ficha"):
			# O escudo novo vale no lugar do que a ficha da liga trazia.
			row["ficha"] = (row.ficha as Dictionary).duplicate(true)
			for was: String in ["logo", "escudo"]:
				(row.ficha as Dictionary).erase(was)
		# Nome novo a cada troca: os retratos guardados na memória são achados pelo caminho.
		var path := "%s/%s-%d-%d.png" % [part, RealPhotos.slug(name, ""), int(p.revisao), int(p.edicao) + 1]
		var file := folder + ModPacks._file_of(part, path)
		if not (write.call(file) if write.is_valid() else _shrunk(img).save_png(file) == OK):
			return ModPacks.NO_ROOM
		row[key] = path
	if old != "" and old != String(row.get(key, "")):
		_drop_file(folder + ModPacks._file_of(part, old))
	return _put(p, part, name, row)


## O escudo desenhado na Oficina: a imagem que o jogo mostra e o desenho, para mudar depois.
static func set_logo(id: String, part: String, name: String, art: Dictionary, house: Dictionary) -> String:
	var img := LogoArt.image(art, house, 640, 2, part == "academias")
	if img == null:
		return ModPacks.NO_ROOM
	var why := set_image(id, part, name, img)
	if why != "":
		return why
	var p := get_pack(id)
	(p[part][name] as Dictionary)["desenho"] = LogoDesign.clean(art)
	_hold_images(p)
	return _put(p, part, name, p[part][name])


## A casa de uma linha do pacote, com o que ela mudou, para o desenho do escudo.
static func house_of(part: String, name: String, values: Dictionary) -> Dictionary:
	var out := {"nome": name, "sigla": "", "cidade": "", "c1": LogoDesign.SAMPLE.c1, "c2": LogoDesign.SAMPLE.c2}
	if part == "ligas":
		for key: String in MirrorBrands.BRANDS:
			if String(MirrorBrands.BRANDS[key][2]) == name:
				out = LeagueSheet.who(LeagueSheet.now(key, true))
	for pair: Array in [["nome", "nome"], ["sigla", "sigla"], ["cidade", "cidade"]]:
		if String(values.get(pair[0], "")) != "":
			out[pair[1]] = String(values[pair[0]])
	for pair: Array in ([["painel", "c1"], ["cor", "c2"]] if part == "ligas" else [["cor1", "c1"], ["cor2", "c2"]]):
		if Color.html_is_valid(String(values.get(pair[0], ""))):
			out[pair[1]] = Color(String(values[pair[0]]))
	return out


static func _shrunk(img: Image) -> Image:
	var big := maxi(img.get_width(), img.get_height())
	if big > 640:
		img = img.duplicate()
		img.resize(maxi(1, img.get_width() * 640 / big), maxi(1, img.get_height() * 640 / big), Image.INTERPOLATE_LANCZOS)
	return img


## O que acompanha a foto na pasta: o padrão em que ela está e o recorte feito à mão.
const MARKS := ["", ".std", ".crop"]


static func _drop_file(file: String) -> void:
	for mark: String in MARKS:
		if FileAccess.file_exists(file + mark):
			DirAccess.remove_absolute(file + mark)


## A linha inteira, com os arquivos da imagem, para desfazer uma mudança. {} quando o pacote não existe.
static func line(id: String, part: String, name: String) -> Dictionary:
	var p := get_pack(id)
	if p.is_empty():
		return {}
	var files := {}
	var file := image_path(p, part, name)
	for mark: String in MARKS:
		if file != "" and FileAccess.file_exists(file + mark):
			files[file + mark] = FileAccess.get_file_as_bytes(file + mark)
	return {"id": id, "parte": part, "nome": name, "linha": (p[part].get(name, {}) as Dictionary).duplicate(true), "arquivos": files}


static func put_line(was: Dictionary) -> void:
	var p := get_pack(String(was.get("id", "")))
	if p.is_empty():
		return
	var now := image_path(p, was.parte, was.nome)
	if now != "" and not (was.arquivos as Dictionary).has(now):
		_drop_file(now)
	for file: String in was.arquivos:
		var f := FileAccess.open(file, FileAccess.WRITE)
		if f != null:
			f.store_buffer(was.arquivos[file])
	_put(p, was.parte, was.nome, (was.linha as Dictionary).duplicate(true))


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
	if is_empty(p):
		return "O pacote ainda está vazio."
	var m := p.duplicate(true)
	for key: String in ["ativo", "meu", "origem", "edicao", "fora"]:
		m.erase(key)
	if int(p.edicao) > 0:
		m.revisao = mini(999999, int(p.revisao) + 1)
	var temp := ModPacks.ROOT + "saindo.part"
	var zip := ZIPPacker.new()
	if zip.open(temp) != OK:
		return ModPacks.NO_ROOM
	var ok := zip.start_file(ModPacks.MANIFEST) == OK and zip.write_file(JSON.stringify(m, " ").to_utf8_buffer()) == OK and zip.close_file() == OK
	for part: String in ModPacks.IMAGES:
		for name: String in m[part]:
			var file := image_path(p, part, name)
			if file != "" and ok:
				ok = zip.start_file(m[part][name][ModPacks.IMAGES[part]]) == OK and zip.write_file(FileAccess.get_file_as_bytes(file)) == OK and zip.close_file() == OK
	var sent := {}
	for image: String in ModPacks.images_of(p):
		var bytes := WorkshopImages.bytes_of(image)
		if ok and not sent.has(image) and not bytes.is_empty():
			sent[image] = true
			ok = zip.start_file("imagens/" + image + ".webp") == OK and zip.write_file(bytes) == OK and zip.close_file() == OK
	if ok and p.has("capa"):
		ok = zip.start_file(ModPacks.COVER) == OK and zip.write_file(FileAccess.get_file_as_bytes(cover_path(p))) == OK and zip.close_file() == OK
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
	return "" if ok else ModPacks.NO_ROOM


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
