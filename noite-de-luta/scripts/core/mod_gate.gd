class_name ModGate
extends RefCounted
## A porta de entrada do que vem de fora. Recebe qualquer mistura de arquivos e pastas e diz o que há ali:
## pacotes, criações da Oficina e coleções de atletas. Fotos e planilhas soltas viram um pacote. Nada é
## instalado aqui: quem mostra ao jogador e decide é a `ModArrival`.

const WORK := "user://mods/chegada/"
const MANIFEST := ModPacks.MANIFEST
const TABLES := ["csv", "txt", "tsv"]
const MAX_ENTRIES := 6000
const Collections := preload("res://scripts/systems/athlete_collections.gd")


## {pacotes: [{arquivo, dados, capa, sobras, tamanho}], criacoes: [{tipo, nome, autor, dados}], colecoes: [pacote],
## recusados: [nome do arquivo]}. Os pacotes ficam em disco até `sweep()`.
static func look(paths: PackedStringArray) -> Dictionary:
	sweep()
	var out := {"pacotes": [], "criacoes": [], "colecoes": [], "recusados": []}
	var loose := PackedStringArray()
	for path: String in paths:
		if DirAccess.dir_exists_absolute(path):
			_folder(path, out)
			continue
		var name := path.uri_decode().get_file()
		var ext := name.get_extension().to_lower()
		if ext in ModTable.PICTURES or ext in TABLES:
			loose.append(path)
			continue
		var file := _near(path)
		if file == "" or not _file(file, name, out):
			out.recusados.append(name)
	if not loose.is_empty():
		var packed := _zip(loose, "", I18n.t("Meu pacote") if loose.size() > 1 else loose[0].uri_decode().get_file().get_basename())
		if packed == "" or not _pack(packed, packed.get_file(), out):
			for path in loose:
				out.recusados.append(path.uri_decode().get_file())
	return out


static func is_empty(found: Dictionary) -> bool:
	return found.pacotes.is_empty() and found.criacoes.is_empty() and found.colecoes.is_empty()


## Apaga as cópias de trabalho.
static func sweep() -> void:
	if not DirAccess.dir_exists_absolute(WORK):
		return
	for file: String in DirAccess.get_files_at(WORK):
		DirAccess.remove_absolute(WORK + file)


## O seletor do Android devolve um endereço, não um arquivo. Ler o zip pede uma cópia.
static func _near(path: String) -> String:
	if not path.begins_with("content://"):
		return path
	var src := FileAccess.open(path, FileAccess.READ)
	if src == null or src.get_length() > ModPacks.MAX_FILE:
		return ""
	return _keep(path.uri_decode().get_file(), src.get_buffer(src.get_length()))


static func _keep(name: String, bytes: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(WORK)
	var path := WORK + "%d-%s" % [DirAccess.get_files_at(WORK).size(), name.validate_filename().right(60)]
	var f := FileAccess.open(path, FileAccess.WRITE)
	return path if f != null and f.store_buffer(bytes) else ""


## Pelo que o arquivo é, não pela extensão: um .zip do Discord pode chegar sem nome nenhum.
static func _file(path: String, name: String, out: Dictionary) -> bool:
	if ModPacks._zip_ok(path):
		return _pack(path, name, out)
	var got := Workshop.read_file(path)
	if not got.is_empty():
		out.criacoes.append(got)
		return true
	var people := Collections.read_pack(path)
	if not people.is_empty():
		out.colecoes.append(people)
		return true
	return false


static func _pack(path: String, name: String, out: Dictionary) -> bool:
	var seen := ModPacks.peek(path, name)
	var any := false
	if seen.erro == "":
		seen["arquivo"] = path
		seen["titulo"] = name
		out.pacotes.append(seen)
		any = true
	if not ModPacks.is_pack(path):
		# Um zip só com criações soltas, que é o que alguém junta à mão para mandar várias.
		var zip := ZIPReader.new()
		if zip.open(path) != OK:
			return any
		for file: String in zip.get_files().slice(0, MAX_ENTRIES):
			if file.get_extension().to_lower() == "json" and not file.begins_with("__MACOSX"):
				var got := Workshop.read_text(zip.read_file(file).get_string_from_utf8())
				if not got.is_empty():
					out.criacoes.append(got)
					any = true
		zip.close()
	return any


## Uma pasta do computador. Com manifesto ou fotos ela é um pacote; senão vale o que houver dentro.
static func _folder(path: String, out: Dictionary) -> void:
	var files := PackedStringArray()
	_walk(path, files, 0)
	var packed := _zip(files, path.trim_suffix("/") + "/", path.trim_suffix("/").get_file())
	var any := packed != "" and _pack(packed, packed.get_file(), out)
	for file in files:
		if file.get_extension().to_lower() in ["cagemod", "zip"]:
			any = _file(file, file.get_file(), out) or any
	if not any:
		out.recusados.append(path.trim_suffix("/").get_file())


static func _walk(path: String, files: PackedStringArray, deep: int) -> void:
	if deep > 4:
		return
	for file: String in DirAccess.get_files_at(path):
		if files.size() < MAX_ENTRIES:
			files.append(path.path_join(file))
	for dir: String in DirAccess.get_directories_at(path):
		if not dir.begins_with("."):
			_walk(path.path_join(dir), files, deep + 1)


## Junta os arquivos num zip com o nome da pasta, para seguir o mesmo caminho de qualquer pacote.
static func _zip(files: PackedStringArray, root: String, title: String) -> String:
	DirAccess.make_dir_recursive_absolute(WORK)
	var clean := title.validate_filename().left(60)
	var path := WORK + (clean if clean != "" else "pacote") + ".zip"
	var zip := ZIPPacker.new()
	if zip.open(path) != OK:
		return ""
	var total := 0
	for file in files:
		var name := file.trim_prefix(root) if root != "" else file.uri_decode().get_file()
		var ext := name.get_extension().to_lower()
		if not (ext in ModTable.PICTURES or ext in TABLES or ext == "json"):
			continue
		var bytes := FileAccess.get_file_as_bytes(file)
		total += bytes.size()
		if total > ModPacks.MAX_FILE:
			break
		if zip.start_file(name) == OK:
			zip.write_file(bytes)
			zip.close_file()
	zip.close()
	return path if total > 0 and total <= ModPacks.MAX_FILE else ""


## O que muda em relação ao que já está no aparelho: "" novo, "novo" atualiza, "igual", "antigo" volta para trás,
## "meu" quando o jogador tem o mesmo pacote em Criar.
static func against(p: Dictionary) -> String:
	var have := ModPacks.installed(p.id)
	if have.is_empty():
		return ""
	if have.meu:
		return "meu"
	return "igual" if int(have.revisao) == int(p.revisao) else ("novo" if int(have.revisao) < int(p.revisao) else "antigo")


## Instala com as partes escolhidas. Se o jogador tem o mesmo em Criar, este entra ao lado, com outro id.
static func bring(seen: Dictionary, out_of: Array) -> String:
	var stamp := {"fora": out_of}
	if against(seen.dados) == "meu":
		stamp["id"] = "%s-%s" % [String(seen.dados.id).left(40), Crypto.new().generate_random_bytes(3).hex_encode()]
	return ModPacks.install(seen.arquivo, "", seen.titulo, stamp)


## Quantas entraram na Oficina, e a última: {n, tipo, id}.
static func store(list: Array) -> Dictionary:
	var out := {"n": 0, "tipo": "", "id": ""}
	for got: Dictionary in list:
		var id := Workshop.put(got.tipo, Workshop.free_name(got.tipo, got.nome), got.dados, "", got.autor)
		if id != "":
			out = {"n": out.n + 1, "tipo": got.tipo, "id": id}
	return out


## As primeiras imagens do pacote, com o nome que vai aparecer: [[nome, Image], ...].
static func shots(seen: Dictionary, most := 5) -> Array:
	var out := []
	var zip := ZIPReader.new()
	if zip.open(seen.arquivo) != OK:
		return out
	for part: String in ModPacks.IMAGES:
		for name: String in seen.dados[part]:
			var row: Dictionary = seen.dados[part][name]
			var file := String(seen.raiz) + String(row.get(ModPacks.IMAGES[part], ""))
			if out.size() >= most:
				break
			if row.has(ModPacks.IMAGES[part]) and zip.file_exists(file):
				var img := ModPacks._image(zip.read_file(file), 320)
				if img != null:
					out.append([String(row.get("nome", name)), img])
	zip.close()
	return out
