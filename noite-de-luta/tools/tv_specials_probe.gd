extends SceneTree
## godot --headless --path . --script res://tools/tv_specials_probe.gd
const Special := preload("res://scripts/systems/tv_specials.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
var errors := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)


func _initialize() -> void:
	var source := GameWorld.new()
	source.rng.seed = 29345
	var ids := []
	for i in 8:
		var f := FighterGenerator.make(source, "F57", 82 - i * 3)
		source.fighters[f.id] = f
		ids.append(f.id)
	var before := source.to_dict().duplicate(true)
	var gp := Special.new()
	var slot := -10000 - OS.get_process_id()
	gp.open_library(slot, "probe")
	_check(not gp.start(source, [1,1,1,1,1,1,1,1], false, true, 11), "Chave inválida")
	_check(gp.start(source, ids, false, true, 11), "GP")
	_check(not Promotions.rules(gp.w, gp.ev).cage, "Ringue")
	for i in 7:
		if i == 4:
			_check(gp.save_library(), "Gravar quartas")
			_check(not Special.can_invite(slot, "probe"), "Evitar sobrescrever a chave ativa")
			_check(Special.headline(slot, "probe").contains("Semifinal") and not Special.headline(slot, "outra").contains("Semifinal"), "Capa da TV")
			var again := Special.new()
			again.open_library(slot, "probe")
			_check(again.advanced == gp.advanced and again.wear == gp.wear, "Retomar na semi")
			var other := Special.new()
			other.open_library(slot, "outra carreira")
			_check(other.ev == null, "Isolamento de carreira")
			var expected := gp.play("press")
			gp = again
			var actual := gp.play("press")
			_check(expected.result == actual.result and actual.reel == expected.reel, "Mesmo resultado após retomada")
			_check(actual.a == gp.advanced[0] and actual.b == gp.advanced[1], "Chave da semi")
		else:
			gp.play(["auto", "counter", "ground"][i % 3], i % 2)
		var b := gp.w.bout(i + 1)
		_check(Reel.playable(gp.w, b) and not Reel.unpack(b.reel[0]).is_empty(), "Replay do GP")
		_check(b.rounds == (5 if i == 6 else 3) and gp.fatigue(b.a) > 0.0, "Duração e desgaste")
	_check(gp.ev.done and gp.play() == null, "Fim do torneio")
	_check(gp.start(source, ids, true, false, 12), "Série")
	_check(Promotions.rules(gp.w, gp.ev).cage, "Grade")
	while not gp.ev.done:
		var b := gp.play()
		_check(b.title and b.a == ids[0] and b.b == ids[8 - b.id] and b.rounds == 5, "Ordem das defesas")
	_check(gp.wins == gp.best and gp.save_library(), "Recorde")
	_check(Special.can_invite(slot, "probe"), "Liberar revanche após o torneio")
	var library := Special.new()
	library.open_library(slot, "probe")
	_check(library.ev.done and library.belt and library.wins == gp.wins, "Série arquivada")
	var old := Special.new()
	_check(old.restore(library.archive[0]) and old.ev.done and old.ev.bouts.size() == 7, "Arquivo do GP")
	_check(source.to_dict() == before, "Carreira e sorteios intactos")
	DirAccess.remove_absolute(gp._path)
	print("CagePulse TV | 7 lutas no GP, %d disputas de título, %d falhas" % [library.ev.bouts.size(), errors])
	quit(1 if errors else 0)
