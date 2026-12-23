extends "res://tools/ranking_event_layout_runner.gd"
## godot --resolution 390x844 -s res://tools/design_shots.gd -- --runner=rank_board_runner --out=/tmp/rankings

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.real_ufc = true
	AppSettings.roster_view = "lista"
	var w := preload("res://tools/career_editor_probe.gd").scene_world(true)
	w.user_team().is_ufc = true
	w.event_counters["_roster"] = 1
	w.event_counters["_ufc_full"] = 1
	var ids := []
	var names := ["Lima","Ramos","Kobayashi","Reis","Ferraz","Nolan","Da Costa","Santiago","Mendes","Evans","Hassan","Nunes","Wolff","Laurent","Jiménez","Oliveira"]
	for i in 16:
		var f := Fighter.new()
		f.id = w.new_id()
		f.first = ["Lucas","Davi","Ren","José","Fabrice","Ryan","Flávio","Luis","Nelson","Rui","Yuki","Alex","Marco","Émile","Diego","Andrés"][i]
		f.last_fight_week = w.week - 4
		f.last = names[i]
		f.nation = ["USA","BRA","JPN","ESP","FRA","AUS","BRA","MEX"][i % 8]
		f.division = "M70"
		f.birth_year = w.year() - 27
		f.face_seed = 912753 + i * 119
		f.eth = i % FaceGen.ETH_COUNT
		f.natural_kg = 80
		f.height_cm = 179
		f.reach_cm = 181
		f.record.w = 22 - i
		f.record.l = 3
		f.promo = {"org":"ufc","n":3}
		f.look = {"dna":VisualIdentity.genome(f.face_seed),"body_kg":80.0}
		w.fighters[f.id] = f
		ids.append(f.id)
	w.champions.M70 = ids.pop_front()
	w.rankings.M70 = ids
	w.rank_prev.M70 = ids.slice(1, 15)
	w.rank_prev.M70[1] = ids[4]
	w.rank_prev.M70[3] = ids[2]
	var state := w.rng.state
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("rankings", {"div":"M70"})
	await _capture("painel")
	var page := UIManager.current()
	var board := page.find_child("UFCRankingBoard",true,false)
	_check(board != null, "Painel ativo")
	if board != null:
		_check(board.get_node("Rank0").get_meta("fighter_id") == w.champions.M70, "Campeão")
		_check(board.get_node("Rank15").get_meta("fighter_id") == ids.back(), "Último da fila")
		_check(board.get_node("Rank1").get_meta("movement_kind") == "new", "Entrada")
		_check(board.get_node("Rank3").get_meta("movement_kind") == "up", "Subida")
		_check(board.get_node("Rank2").get_meta("movement_kind") == "down", "Queda")
		_check(board.get_node("Rank15").get_rect().end.x <= board.size.x, "Movimentos dentro do quadro")
		await _tap("Lista")
		_check(page.find_child("UFCRankingBoard",true,false) == null, "Volta à tabela")
		await _tap("TV")
		w.site["p4p0"] = {"m":Rankings.p4p(w, "m").slice(1)}
		await _pick("Peso por peso")
		await _capture("p4p")
		var p4p := page.find_child("UFCRankingBoard",true,false)
		_check(p4p != null, "Painel peso por peso")
		if p4p != null:
			_check(p4p.get_node("Rank1").get_meta("fighter_id") == Rankings.p4p(w, "m")[0], "Líder por pontos")
			_check(p4p.get_node("Rank9").position.x > p4p.get_node("Rank8").position.x, "Segunda coluna")
		await _tap("Ver pontos")
		await _tap("Fechar")
		page._set_division("M70")
		w.rank_prev.clear()
		for fid: int in [w.champions.M70] + ids:
			w.fighter(fid).vida.real = 1
		page.refresh()
		await _capture("sem-fotos")
		w.champions.M70 = -1
		page.refresh()
		await _capture("vago")
		page.find_child("Rank2",true,false).pressed.emit()
		await _frames(4)
		await get_tree().create_timer(0.55).timeout
		_check(UIManager.current().params.get("id") == ids[1], "Toque abre o atleta certo")
	_check(w.rng.state == state, "Navegação não avança a carreira")
	UIManager.goto("menu")
	await _frames()
	await get_tree().create_timer(0.45).timeout
	GameManager.world = null
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Painel · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
