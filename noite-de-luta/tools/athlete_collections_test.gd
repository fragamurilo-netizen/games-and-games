extends SceneTree
## Uma pasta temporária mantém a coleção de teste isolada dos dados pessoais.
## XDG_DATA_HOME="$(mktemp -d)" godot --headless --script res://tools/athlete_collections_test.gd
const Library := preload("res://scripts/systems/athlete_collections.gd")
const EXAMPLE := "res://data/mods/dupla-litoral.json"
var checks := 0
var failed := 0


func _initialize() -> void:
	if FileAccess.file_exists(Library.PATH):
		printerr("Use um perfil de teste vazio para as coleções.")
		quit(1)
		return
	var ok := _run()
	print("[coleções] %d verificações, %d falhas" % [checks, failed])
	quit(int(failed > 0 or not ok))


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		printerr("FALHOU ", what)
		failed += 1


func _run() -> bool:
	var pack := Library.read_pack(EXAMPLE)
	_check(not pack.is_empty(), "exemplo completo")
	if pack.is_empty():
		return false
	var w := GameWorld.new()
	w.rng.seed = 138
	var f := FighterGenerator.make(w, "M70", 72, 27, false, "BRA", "boxe")
	w.fighters[f.id] = f
	var original := w.to_dict().duplicate(true)
	_check(Library.install(pack, true).is_empty() and not FileAccess.file_exists(Library.PATH), "prévia sem instalar")
	_check(Library.install(pack).is_empty() and Library.available() == [pack], "instalação e leitura")
	var digest := FileAccess.get_sha256(Library.PATH)
	var addon := pack.duplicate(true)
	addon.id = "dupla-2"
	addon.nome = "Outra coleção"
	addon.requer = {"dupla-litoral": 2}
	_check(not Library.install(addon).is_empty(), "revisão da dependência insuficiente")
	_check(not Library.install(pack).is_empty(), "revisão duplicada")
	for field: String in Library.FIELDS:
		var invalid := pack.duplicate(true)
		invalid[field] = null
		_check(not Library.install(invalid).is_empty(), "tipo inválido em " + field)
	for pair: Array in [["id","../carreira.sav"], ["id","a/b"], ["id","res://"], ["id",""], ["revisao",1.5], ["revisao",0], ["requer",{"x":0}], ["requer",{"inexistente":1}], ["requer",{"dupla-litoral":1}], ["jogo_min","5.0.0"], ["jogo_max","4.0.0"], ["jogo_max","4.*"], ["licenca"," "], ["autor","A\nB"], ["script", "res://arquivo.gd"]]:
		var invalid := pack.duplicate(true)
		invalid.revisao = 2
		invalid[pair[0]] = pair[1]
		_check(not Library.install(invalid).is_empty(), "valor inválido em " + pair[0])
	var bad := pack.duplicate(true)
	bad.revisao = 2
	bad.modelos[1].ficha.team_id = 51
	_check(not Library.install(bad).is_empty(), "um único modelo indevido invalida a coleção")
	bad.modelos[1] = bad.modelos[0]
	_check(not Library.install(bad).is_empty(), "atleta repetido")
	_check(FileAccess.get_sha256(Library.PATH) == digest, "biblioteca inalterada após rejeições")
	pack.revisao = 2
	_check(Library.install(pack).is_empty() and Library.install(addon).is_empty(), "atualização e dependência aceita")
	var loop := pack.duplicate(true)
	loop.revisao = 3
	loop.requer = {"dupla-2":1}
	_check(not Library.install(loop).is_empty(), "ciclo detectado")
	_check(not Library.change(pack.id, false).is_empty(), "dependência em uso")
	_check(not Library.change(pack.id, false, true).is_empty(), "remoção de dependência em uso")
	_check(Library.change(addon.id, false).is_empty() and Library.change(pack.id, false).is_empty() and Library.available().is_empty(), "desativação")
	_check(not Library.change(addon.id, true).is_empty(), "dependência desligada")
	_check(Library.change(pack.id, true).is_empty() and Library.change(addon.id, true).is_empty() and Library.available().size() == 2, "reativação")
	var p: Dictionary = Library.available()[0].modelos[1]
	var edit := Library.Preset.Edit.begin(w, "fighter", f.id)
	var trial := Library.Preset.prepare(w, edit, f, p, Library.Preset.GROUPS.keys())
	_check(trial.error.is_empty() and trial.draft.first == "Breno", "cópia do modelo para rascunho")
	_check(Library.change(addon.id, false, true).is_empty() and Library.change(pack.id, false, true).is_empty() and Library.available().is_empty(), "remoção")
	_check(w.to_dict() == original and p.ficha.first == "Breno", "mundo e cópia continuam intactos")
	var file := FileAccess.open(Library.PATH, FileAccess.WRITE)
	file.store_string("[{")
	file.close()
	_check(Library.available().is_empty() and not Library.install(pack).is_empty() and FileAccess.get_file_as_string(Library.PATH) == "[{", "registro truncado isolado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Library.PATH))
	return true
