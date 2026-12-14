extends SceneTree
## godot --headless --path . --script res://tools/reel_probe.gd
## Lutas da CPU e ao vivo. O replay não consome o sorteio, não altera o placar e
## continua reconhecendo a sequência do golpe depois de passar pelo JSON do save.

const Reel := preload("res://scripts/systems/fight_reel.gd")
var failures := 0


func _check(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		push_error(what)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 4567
	var clips := 0
	var pairs := 0
	for div: Dictionary in DataDB.divisions():
		for trial in 5:
			var fa := FighterGenerator.make(w, div.id, 68.0)
			var fb := FighterGenerator.make(w, div.id, 68.0)
			var baseline := {}
			var state := 0
			var reel := []
			for mode in 3:
				var rng := RandomNumberGenerator.new()
				rng.seed = 904 + pairs
				var e := FightEngine.new()
				e.setup(fa, fb, 5 if trial == 0 else 3, false, rng, {"ko": div.ko, "narrate": mode == 2, "capture": mode > 0})
				var result := e.run_all()
				if mode == 0:
					baseline = result
					state = rng.state
					continue
				_check(result == baseline and rng.state == state, "O replay alterou a simulação")
				if mode == 1:
					reel = e.reel.pack()
					_check(e.beats.is_empty(), "Luta simulada com filmagem completa")
					continue
				_check(e.reel.pack() == reel, "Gravação diferente na transmissão")
				var b := Bout.new()
				b.reel = reel
				b.home_reel = true
				var saved := Bout.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
				_check(saved.home_reel and saved.reel.size() == e.round_no, "O arquivo perdeu um round")
				for clip: Array in saved.reel:
					clips += 1
					var recorded := Reel.unpack(clip)
					_check(recorded.size() <= Reel.LEAD + 1, "Recorte além do limite")
					var i := 0
					for act: Dictionary in e.beats:
						var target: Dictionary = recorded[i]
						if act.type != target.type or act.r != target.r or act.side != target.side or absf(act.t - target.t) > 0.006:
							continue
						if act.get("k") != target.get("k") or act.get("sub") != target.get("sub"):
							continue
						i += 1
						if i == recorded.size():
							break
					_check(i == recorded.size(), "Lance sem correspondência na luta")
				if result.method in ["KO", "TKO", "FIN"]:
					var last: Dictionary = Reel.unpack(saved.reel.back()).back()
					_check(last.type == "fim" and last.get("m") == result.method and last.side == result.winner, "O replay perdeu o desfecho")
			pairs += 1
	_check(Bout.from_dict({"id": 1}).reel.is_empty(), "Gravação criada para luta de save antigo")
	print("Melhores momentos · %d confrontos · %d recortes · falhas %d" % [pairs, clips, failures])
	quit(1 if failures else 0)
