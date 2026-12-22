extends SceneTree
## Editor do Mundo Real (3.48): o mundo do editor acha cada atleta, as edições salvas entram nas
## carreiras novas (atributos, apelido, visual), "voltar ao original" apaga, e o arquivo antigo
## (só apelido de busca e nota) continua legível.
## godot --headless --path . --script res://tools/editor_mundo_real_test.gd

const Index := preload("res://scripts/systems/world_editor_index.gd")

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _row(name: String) -> Dictionary:
	for row: Dictionary in Index.all().values():
		if String(row.name) == name:
			return row
	return {}


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Index.OVERLAY))
	# Arquivo da 3.47 (apelido de busca e nota): segue legível e recebe edições sem perder nada.
	var old_doc := {"version": 1, "rows": {"legacy-history:ngannou": {"alias": "Predador", "note": "nota antiga"}}}
	var fa := FileAccess.open(Index.OVERLAY, FileAccess.WRITE)
	fa.store_string(JSON.stringify(old_doc))
	fa.close()
	_ok(Index.read_personal().ok, "arquivo da 3.47 é lido")
	var t0 := Time.get_ticks_msec()
	var base := WorldEditorBase.build_now()
	print("     mundo do editor em %d ms, %d atletas" % [Time.get_ticks_msec() - t0, base.fighters.size()])
	var found := 0
	var total := 0
	for row: Dictionary in Index.all().values():
		if row.orgs.has("pfl") and String(row.id).begins_with("pfl:fonte:"):
			continue
		total += 1
		if Index.career_fighter(base, row) != null:
			found += 1
	_ok(found >= total - 120, "fichas achadas no mundo do editor: %d de %d" % [found, total])
	var miller := _row("Jim Miller")
	var regional := {}
	for row: Dictionary in Index.all().values():
		if row.orgs.has("ksw") and Index.career_fighter(base, row) != null:
			regional = row
			break
	_ok(not miller.is_empty() and not regional.is_empty(), "Jim Miller e um atleta do KSW no índice")
	var f := Index.career_fighter(base, miller)
	_ok(f != null and Index.row_for(base, f) == String(miller.id), "volta da ficha do jogo para a do índice")
	# Edição: atributos, apelido e visual.
	var look := {"look": f.look.duplicate(true), "look0": f.look0.duplicate(true)}
	look.look["teste"] = 1
	_ok(Index.write_edits(String(miller.id), {"maos": 97.0, "nickname": "A-10 Teste", "cash": 5.0}, look) == OK, "grava a edição")
	_ok(Index.write_edits(String(regional.id), {"queda": 91.0}) == OK, "grava a edição de um regional")
	var doc := Index.read_personal()
	var e: Dictionary = doc.rows.get(String(miller.id), {})
	_ok(e.has("edit") and not (e.edit as Dictionary).has("cash"), "dinheiro e contrato ficam de fora")
	_ok(String((doc.rows["legacy-history:ngannou"] as Dictionary).alias) == "Predador", "apelido antigo continua")
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 31, "Las Vegas", "", true)
	var cf := Index.career_fighter(w, miller)
	_ok(cf != null and is_equal_approx(cf.a("maos"), 97.0) and cf.nickname == "A-10 Teste", "carreira nova traz Jim Miller editado")
	_ok(cf != null and int(cf.look.get("teste", 0)) == 1, "o visual editado entra")
	var rf := Index.career_fighter(w, regional)
	_ok(rf != null and is_equal_approx(rf.a("queda"), 91.0), "carreira nova traz o regional editado")
	# Voltar ao original.
	_ok(Index.write_edits(String(miller.id), {}, {}, true) == OK, "apaga as edições")
	RealWorld.pending = true
	var w2 := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 31, "Las Vegas", "", true)
	var cf2 := Index.career_fighter(w2, miller)
	_ok(cf2 != null and cf2.nickname != "A-10 Teste", "sem edição, volta o apelido de verdade")
	# Mundo inventado não recebe nada.
	RealWorld.pending = false
	var fict := WorldGenerator.generate(5, false)
	_ok(fict.fighters.values().all(func(x: Fighter) -> bool: return not x.vida.has("editado")), "mundo inventado não muda")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Index.OVERLAY))
	print("falhas: %d" % fails)
	quit(1 if fails > 0 else 0)
