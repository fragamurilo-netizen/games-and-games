extends SceneTree
## Três espaços de carreira (GameManager.slot): grava uma carreira em cada, confere que um não
## apaga o outro, que o resumo de cada um diz quem é, que apagar mexe só no espaço atual e que o
## espaço 1 continua sendo o `carreira.sav` de sempre. Usa o user:// de verdade (limpa no fim).
## godot --headless --path . --script res://tools/slots_test.gd

const GM := preload("res://scripts/autoload/game_manager.gd")

var fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "FALHA", what])
	if not ok:
		fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var gm: Node = root.get_node("GameManager")
	var keep_last := AppSettings.last_slot
	for n in range(1, GM.SLOTS + 1):
		gm.use_slot(n, false)
		gm.delete_save()
	_check(GM.free_slot() == 1 and not GM.any_save(), "começa sem carreira")
	var names := ["Academia Um", "Liga Dois", "Academia Três"]
	for n in range(1, GM.SLOTS + 1):
		gm.use_slot(n, false)
		var w: GameWorld
		if n == 2:
			w = Org.new_career(names[n - 1], "", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 100 + n)
		else:
			w = Career.new_career(names[n - 1], "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 100 + n)
		gm.start_career(w)
		gm.close_career()
		_check(GM.slot_used(n), "espaço %d gravado" % n)
	_check(FileAccess.file_exists("user://carreira.sav") and FileAccess.file_exists("user://carreira_2.sav") and FileAccess.file_exists("user://carreira_3.sav"), "arquivos dos três espaços")
	_check(GM.free_slot() == -1, "sem espaço livre")
	for n in range(1, GM.SLOTS + 1):
		var meta := GM.slot_summary(n)
		_check(String(meta.get("team", "")) == names[n - 1], "resumo do espaço %d: %s" % [n, String(meta.get("team", ""))])
	_check(String(GM.slot_summary(2).get("role", "")) == "presidente", "o espaço 2 é de presidente")
	gm.use_slot(2, false)
	_check(gm.load_save() and gm.world.user_team().name == "Liga Dois", "abre o espaço 2")
	gm.close_career()
	gm.use_slot(3, false)
	gm.delete_save()
	_check(not GM.slot_used(3) and GM.slot_used(1) and GM.slot_used(2), "apagar o 3 deixa o 1 e o 2")
	_check(GM.free_slot() == 3, "o 3 fica livre")
	for n in range(1, GM.SLOTS + 1):
		gm.use_slot(n, false)
		gm.delete_save()
	AppSettings.last_slot = keep_last
	print("FALHAS: %d" % fails)
	quit(1 if fails > 0 else 0)
