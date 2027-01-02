extends SceneTree
## A porta de entrada dos mods: pacote, zip sem manifesto, zip só de criações, pasta, fotos soltas, criação,
## código, coleção, lixo e mistura de tudo; partes escolhidas, pacote igual a um de Criar, cópia editável, capa
## e conferência. Use um XDG_DATA_HOME vazio.

const DIR := "user://prova_porta/"
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHOU ", what)


func _run() -> void:
	if not ModPacks.library().is_empty():
		print("Use uma pasta de testes vazia.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(DIR + "pasta/atletas")
	DirAccess.make_dir_recursive_absolute(DIR + "pasta/vazia")
	_packs()
	_pieces()
	_folders()
	_builder()
	print("Porta dos mods: %d conferências, %d falhas" % [checks, failures])
	quit(mini(failures, 1))


func _look(files: Array) -> Dictionary:
	return ModGate.look(PackedStringArray(files.map(func(f: String) -> String: return ProjectSettings.globalize_path(f))))


func _picture(color: Color, size := Vector2i(900, 600)) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return img


func _packs() -> void:
	var id := ModBuilder.create("Liga do Farol", "Ana")
	ModBuilder.describe(id, {"nome": "Liga do Farol", "autor": "Ana", "resumo": "Nomes, fotos e a liga do Farol"})
	ModBuilder.edit(id, "atletas", "Alan Peres", {"nome": "Tadeu Montanha", "apelido": "Bigorna"})
	ModBuilder.set_image(id, "atletas", "Alan Peres", _picture(Color.STEEL_BLUE))
	ModBuilder.edit(id, "ligas", "VANTA", {"nome": "Liga Farol", "sigla": "LF"})
	var look: Dictionary = Workshop.presets("filtro")[1]
	_ok(ModBuilder.add_creation(id, "filtro", "Neblina", look.dados) != "", "criação no pacote")
	_ok(ModBuilder.set_cover(id, _picture(Color.ORANGE_RED, Vector2i(1280, 720))), "capa")
	_ok(ModBuilder.review(id).all(func(it: Array) -> bool: return it[0] < 2), "pronto para mandar %s" % [ModBuilder.review(id)])
	_ok(ModBuilder.export(id, DIR + "farol.cagemod") == "", "exporta")

	var found := _look([DIR + "farol.cagemod"])
	_ok(found.pacotes.size() == 1 and found.criacoes.is_empty() and found.recusados.is_empty(), "um pacote %s" % [found.recusados])
	var seen: Dictionary = found.pacotes[0]
	_ok(seen.dados.nome == "Liga do Farol" and seen.capa != null and int(seen.tamanho) > 0, "prévia com capa e tamanho")
	var shots := ModGate.shots(seen)
	_ok(shots.size() == 1 and shots[0][0] == "Tadeu Montanha", "foto com o nome novo %s" % [shots.map(func(s: Array) -> String: return s[0])])
	_ok(ModPacks.parts_of(seen.dados).map(func(it: Array) -> String: return it[0]) == ["nomes", "fotos", "ligas", "criacoes"], "partes %s" % [ModPacks.parts_of(seen.dados)])
	_ok(ModPacks.library().size() == 1, "a prévia não instala nada")
	_ok(ModGate.against(seen.dados) == "meu", "reconhece o que está em Criar")
	_ok(ModGate.bring(seen, ["fotos"]) == "", "entra ao lado do meu")
	var fresh := ModPacks.installed(ModPacks.last)
	_ok(ModPacks.library().size() == 2 and fresh.id != id and not fresh.meu, "outro id")
	_ok(not ModPacks.takes(fresh, "fotos") and ModPacks.takes(fresh, "nomes"), "fotos ficaram de fora")
	ModPacks.remove(fresh.id)
	ModPacks.remove(id)

	_ok(ModGate.bring(seen, []) == "" and ModPacks.installed(id).nome == "Liga do Farol", "instala com o id dele")
	_ok(ModGate.against(seen.dados) == "igual", "mesma revisão")
	var newer: Dictionary = seen.dados.duplicate()
	newer.revisao = int(seen.dados.revisao) + 1
	_ok(ModGate.against(newer) == "novo", "revisão nova")
	ModPacks.set_part(id, "nomes", false)
	_ok(not ModPacks.takes(ModPacks.installed(id), "nomes"), "desligar uma parte depois")
	ModPacks.set_part(id, "nomes", true)

	var copy := ModBuilder.copy_of(id)
	var p := ModBuilder.get_pack(copy)
	_ok(p.get("nome", "") == "Liga do Farol (cópia)" and p.atletas == ModPacks.installed(id).atletas and not p.criacoes.is_empty(), "cópia editável com tudo")
	_ok(not ModPacks.installed(id).ativo and FileAccess.file_exists(ModBuilder.cover_path(p)), "original desligado, capa copiada")
	ModBuilder.edit(copy, "atletas", "Alan Peres", {"nome": "Outro Nome"})
	_ok(ModPacks.installed(id).atletas["Alan Peres"].nome == "Tadeu Montanha", "mexer na cópia não mexe no original")
	ModPacks.remove(copy)
	ModPacks.remove(id)


func _pieces() -> void:
	var paths := []
	for kind: String in ["filtro", "calcao", "camera"]:
		var row: Dictionary = Workshop.presets(kind)[0]
		var path: String = DIR + kind + ".json"
		Workshop._write(path, Workshop.parcel(kind, {"nome": "Peça " + kind, "autor": "Bia", "dados": row.dados}))
		paths.append(path)
	var found := _look(paths)
	_ok(found.criacoes.size() == 3 and found.pacotes.is_empty(), "três criações")
	var kept := ModGate.store(found.criacoes)
	_ok(kept.n == 3 and kept.tipo == "camera" and Workshop.find("camera", kept.id).nome == "Peça camera", "guardadas na Oficina %s" % [kept])

	var zip := ZIPPacker.new()
	zip.open(DIR + "juntas.zip")
	for path: String in paths:
		zip.start_file("coisas/" + path.get_file())
		zip.write_file(FileAccess.get_file_as_bytes(path))
		zip.close_file()
	zip.close()
	found = _look([DIR + "juntas.zip"])
	_ok(found.criacoes.size() == 3 and found.pacotes.is_empty() and found.recusados.is_empty(), "zip só de criações %s" % [found.recusados])

	var code := FileAccess.open(DIR + "codigo.txt.cage", FileAccess.WRITE)
	code.store_string("olha o meu filtro " + Workshop.code("filtro", {"nome": "Do chat", "autor": "", "dados": Workshop.presets("filtro")[2].dados}))
	code.close()
	found = _look([DIR + "codigo.txt.cage"])
	_ok(found.criacoes.size() == 1 and found.criacoes[0].nome == "Do chat", "código dentro de um texto")

	found = _look(["res://data/mods/dupla-litoral.json"])
	_ok(found.colecoes.size() == 1, "coleção de atletas")

	for junk: Array in [["vazio.zip", ""], ["lixo.zip", "PK nada"], ["lixo.json", "{\"a\": 1}"], ["nota.pdf", "oi"]]:
		var f := FileAccess.open(DIR + junk[0], FileAccess.WRITE)
		f.store_string(junk[1])
		f.close()
		found = _look([DIR + junk[0]])
		_ok(ModGate.is_empty(found) and found.recusados == [junk[0]], "recusa %s" % junk[0])


func _folders() -> void:
	_picture(Color.SEA_GREEN).save_png(DIR + "pasta/atletas/Alan Peres.png")
	_picture(Color.SEA_GREEN).save_png(DIR + "pasta/atletas/Fulano Sumido.png")
	var f := FileAccess.open(DIR + "pasta/atletas.csv", FileAccess.WRITE)
	f.store_string("jogo;nome;apelido\nIuri Toriba;Raul Quintela;Trovão\n")
	f.close()
	var found := _look([DIR + "pasta"])
	_ok(found.pacotes.size() == 1, "pasta vira pacote")
	var seen: Dictionary = found.pacotes[0]
	_ok(seen.dados.nome == "pasta" and seen.dados.atletas.size() == 2 and seen.sobras.size() == 1, "foto, planilha e sobra %s" % [seen.sobras])
	_ok(ModGate.bring(seen, []) == "" and ModPacks.installed(seen.dados.id).atletas.has("Iuri Toriba"), "instala a pasta")
	ModPacks.remove(seen.dados.id)
	found = _look([DIR + "pasta/vazia"])
	_ok(ModGate.is_empty(found) and found.recusados == ["vazia"], "pasta vazia %s" % [found.recusados])

	found = _look([DIR + "pasta/atletas/Alan Peres.png", DIR + "pasta/atletas.csv", DIR + "filtro.json", DIR + "farol.cagemod"])
	_ok(found.pacotes.size() == 2 and found.criacoes.size() == 1 and found.recusados.is_empty(), "mistura de tudo: %d pacotes, %d criações" % [found.pacotes.size(), found.criacoes.size()])
	found = _look([DIR + "pasta/atletas/Fulano Sumido.png"])
	_ok(ModGate.is_empty(found) and found.recusados.size() == 1, "foto de ninguém")
	ModGate.sweep()
	_ok(DirAccess.get_files_at(ModGate.WORK).is_empty(), "não deixa cópia de trabalho")


func _builder() -> void:
	var id := ModBuilder.create("Peças", "Ana")
	_ok(ModBuilder.is_empty(ModBuilder.get_pack(id)) and ModBuilder.review(id)[0][0] == 2, "vazio não sai")
	var one := Workshop.read_file(ProjectSettings.globalize_path(DIR + "calcao.json"))
	_ok(ModBuilder.take_creations(id, [one]) == 1 and ModBuilder.get_pack(id).criacoes.has("calcao"), "criação de arquivo no pacote")
	var key: String = ModBuilder.get_pack(id).criacoes.calcao.keys()[0]
	_ok(ModBuilder.take_creations(id, [one]) == 1 and ModBuilder.get_pack(id).criacoes.calcao.keys() == [key], "a mesma de novo troca a que havia")
	var row: GDScript = load("res://scripts/ui/components/mod_row.gd")
	_ok(row.call(&"counts", ModBuilder.get_pack(id)) == "1 criação", "conta a criação")
	ModBuilder.drop_creation(id, "calcao", key)
	_ok(ModBuilder.is_empty(ModBuilder.get_pack(id)), "tirar do pacote")
	ModPacks.remove(id)
