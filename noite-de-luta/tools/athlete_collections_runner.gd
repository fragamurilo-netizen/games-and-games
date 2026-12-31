extends "res://tools/menus_navegacao_runner.gd"
## Perfil de teste vazio. Importa o exemplo incluído, sem abrir um seletor nativo.
const Controls := preload("res://scripts/ui/components/mod_controls.gd")
const Sheet := preload("res://scripts/ui/components/athlete_preset_sheet.gd")
const Library := Controls.Collections


func _run() -> void:
	if FileAccess.file_exists(Library.PATH):
		printerr("Use um perfil de teste vazio para as coleções.")
		get_tree().quit(1)
		return
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	var career := GameManager.world
	var before := GameManager.save_summary()
	UIManager.goto("menu")
	UIManager.push("mods", {"tab": "instalados"})
	await _frames(6)
	var panel: Controls
	for node: Node in UIManager.current().find_children("*", "VBoxContainer", true, false):
		if node is Controls:
			panel = node
			break
	if panel == null:
		_check(false, "Opções oferece coleções")
		get_tree().quit(1)
		return
	await _tap("Ver coleção de exemplo")
	await _frames(4)
	_check(Library.available().is_empty(), "Prévia sem mudança")
	await _shot("colecao")
	await _tap("Instalar coleção")
	_check(Library.available().size() == 1, "Instalação pela prévia")
	await _tap("Dupla do litoral")
	await _tap("Desativar coleção")
	_check(Library.available().is_empty(), "Coleção oculta")
	await _tap("Dupla do litoral")
	await _tap("Ativar coleção")
	UIManager.back()
	await _frames(4)
	UIManager.push("free_fight")
	await _frames(4)
	var quick: Variant = UIManager.current()
	quick._select(0)
	await _tap("Dupla do litoral")
	await _tap("Breno Nobre")
	_check(quick._pair[0].first == "Breno" and quick._pair[0].base == "bjj", "Modelo no cartaz")
	await _shot("cartaz")
	quick._change_division("F57")
	var selected := []
	var sheet := Sheet.new()
	sheet.open(quick._pool, quick._pair[1], func(p: Dictionary, groups: Array):
		selected.append([p.nome, groups])
		return true)
	await _frames(3)
	await _tap("Dupla do litoral")
	await _tap("Lia Duarte")
	await _tap("Levar ao rascunho")
	_check(selected == [["Lia Duarte", ["visual"]]], "Editor aplica apenas os grupos escolhidos")
	UIManager.back()
	await _frames(4)
	UIManager.push("mods", {"tab": "instalados"})
	await _frames(6)
	await _tap("Dupla do litoral")
	await _tap("Remover coleção")
	await _tap("Remover")
	_check(Library.library().items.is_empty() and UIManager._modals.is_empty(), "Remoção confirmada")
	_check(GameManager.world == career and GameManager.save_summary() == before, "Carreira intacta")
	if fails == 0:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Library.PATH))
	print("Coleções · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
