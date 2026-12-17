extends "res://tools/inicio_shots_runner.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=scout_runner
const Catalog := preload("res://scripts/generation/scout_catalog.gd")
const Sample := preload("res://tools/career_editor_probe.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
var _failed := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		_failed += 1


func _take(title: String) -> void:
	await _frames(5)
	if DisplayServer.get_name() != "headless":
		await _shot(title)
	print("[pesquisa] ",title)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(6)
	var w := Sample.scene_world()
	GameManager.world = w
	Tutorial.skip(w)
	var before := w.rng.state
	var count := w.fighters.size()
	var uid := w.next_id
	UIManager.goto("settings")
	UIManager.push("career_editor")
	UIManager.push("scout", {"create":true})
	await _take("01-criar")
	var s: Variant = UIManager.current()
	s._countries()
	await _frames(2)
	UIManager.close_modal()
	s._nation = "BRA"
	s._div = "F57"
	s._base = "boxe"
	s._regenerate()
	await _take("02-academia")
	var box: GameWorld = s._draft
	var f := box.fighter(box.next_id)
	_check(f.is_female() and f.base == "boxe" and box.next_id == uid + 1, "perfil inicial")
	UIManager.replace("career_editor", {"fighter":f.id, "studio":box})
	await _take("03-nova")
	var ed: Variant = UIManager.current()
	ed._study()
	await _frames(5)
	s = UIManager.current()
	_check(Catalog.size() >= 4630, "índice")
	_check(not Catalog.find("CíryL Gane").is_empty(), "acentos")
	var hits := Catalog.find("Charles Oliveira")
	_check(not hits.is_empty(), "busca")
	if hits.is_empty():
		get_tree().quit(1)
		return
	var selected: Dictionary = hits[0]
	_check(Catalog.find("https://ufcstats.com/fighter-details/" + str(selected.id))[0].id == selected.id, "ID da ficha")
	_check(Catalog.combine(selected, {"id":"outro","name":"outra pessoa"}) == selected, "mescla indevida")
	_check(selected.recent.size() > 20 and selected.recent[-1].size() == 11, "amostra com nomes, eventos e números")
	s._query = "oliveira"
	s.refresh()
	await _take("04-arquivo")
	s._open(selected)
	await _take("05-estilo")
	s._tab = "history"
	s.refresh()
	await _take("06-lutas")
	s._tab = "bio"
	s.refresh()
	await _take("07-biografia")
	_check(s._report.can_apply and s._report.confidence > 0, "estimativa")
	var old_name := f.display_name()
	var old_look := f.look.duplicate(true)
	var old_record := f.record.duplicate(true)
	s._compare()
	await _take("08-comparar")
	s._use_style()
	await _take("09-estilo-novo")
	_check(UIManager.current() == ed and ed._tab == "estilo", "devolução ao editor")
	_check(w.next_id == uid and w.rng.state == before and w.fighters.size() == count, "rascunho alterou carreira")
	var draft: Fighter = ed._sample(box, f)
	_check(draft.display_name() == old_name and draft.look == old_look and draft.record == old_record, "dados de identidade")
	_check(Edit.preview(box, ed._edit).error == "", "prévia de estilo inválida")
	ed._review()
	await _take("10-salvar")
	UIManager.close_modal()
	UIManager.back()
	await _frames(4)
	_check(w.next_id == uid and w.rng.state == before and w.fighters.size() == count, "cancelamento")
	var other := w.fighter(w.fighters.keys()[0])
	var duplicate := Catalog.prepare(w, "M70", 69, 29, false, 91)
	var copy := duplicate.fighter(duplicate.next_id)
	copy.first = other.first
	copy.last = other.last
	_check(Catalog.insert(w, duplicate, copy.id) != "" and w.next_id == uid, "duplicata")
	box.fighters[f.id] = draft
	_check(Catalog.insert(w, box, draft.id) == "", "inserção")
	_check(w.next_id == uid + 1 and w.rng.state == before and w.fighters.size() == count + 1, "inserção isolada")
	_check(Catalog.insert(w, duplicate, copy.id) != "", "consulta vencida")
	var saved := GameWorld.from_dict(w.to_dict().duplicate(true))
	_check(saved.fighter(draft.id) != null and saved.fighter(draft.id).base == draft.base, "save")
	print("[pesquisa] biblioteca, criação, consulta e rascunho. Falhas ", _failed)
	get_tree().quit(int(_failed > 0))
