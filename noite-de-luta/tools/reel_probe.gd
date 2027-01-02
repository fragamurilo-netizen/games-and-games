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


func _selection() -> void:
	var w := GameWorld.new()
	var ev := FightEvent.new()
	ev.id = 7
	ev.bouts = [3, 2, 4, 1]
	w.events[ev.id] = ev
	w.fighters[11] = Fighter.new()
	w.fighters[22] = Fighter.new()
	for id: int in ev.bouts:
		var fight := Bout.new()
		fight.id = id
		fight.a = 11
		fight.b = 22
		fight.status = "feita"
		fight.event_id = ev.id
		if id != 4:
			fight.reel = [[]]
		w.bouts[id] = fight
	var ids := Reel.event_order(w, ev, {1: true, 3: true, 4: true})
	_check(ids == [3, 1], "A sessão misturou a ordem do card, lutas sem gravação ou fora do filtro")
	var b := w.bout(1)
	_check(Reel.notable(b, ev).is_empty(), "Resultado sem dados ganhou destaque")
	b.result = {"method": "TKO", "round": 1, "time": 60.0}
	_check(Reel.notable(b, ev) == I18n.t("Definição no primeiro minuto"), "Fim rápido")
	b.result = {"method": "FIN", "round": 2, "time": 297.0}
	_check(Reel.notable(b, ev).is_empty(), "Penúltimo round contado como último")
	b.result.round = b.rounds
	_check(Reel.notable(b, ev) == I18n.t("Definição no último minuto"), "Fim no último minuto")
	b.result = {"method": "DEC", "cards": [[30, 27], [28, 29], [29, 28]]}
	_check(Reel.notable(b, ev) == I18n.t("Decisão dividida"), "Divergência nas papeletas")
	b.result = {"winner_id": 22, "stats": [{"kd": 1}, {"kd": 0}]}
	_check(Reel.notable(b, ev) == I18n.t("Virada após knockdown"), "O vencedor se recuperou de um knockdown")
	b.result.stats[1].kd = 1
	_check(Reel.notable(b, ev) == I18n.t("Knockdowns dos dois lados"), "Knockdowns de ambos os atletas")
	ev.report = {"fotn": b.id}
	_check(Reel.notable(b, ev) == I18n.t("Luta da noite"), "Prêmio da organização não teve prioridade")


func _initialize() -> void:
	_selection()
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
						# Uma rajada no chão compartilha o instante do motor. A
						# gravação pode começar no segundo ou no terceiro golpe.
						if act.type == "gnp":
							if target.get("gk") != act.gk or target.get("hit") != act.hit or target.get("z") != act.z:
								continue
							if absf(float(target.get("pin", -5)) - float(act.pin)) > 0.001:
								continue
							if absf(float(target.get("posture", -5)) - float(act.posture)) > 0.001 or absf(float(target.get("frame", -5)) - float(act.frame)) > 0.001:
								continue
						# No clinch a pegada pode trocar de dono no mesmo instante: são dois lances, e a força diz qual é.
						if act.type == "clinch" and absf(float(target.get("impulse", -5)) - float(act.get("impulse", -5))) > 0.001:
							continue
						if act.has("control"):
							_check(act.grip == target.get("grip") and act.control == target.get("control"), "A gravação perdeu a pegada")
							_check(target.get("grip_load", []).size() == 2, "A gravação perdeu a carga dos braços")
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
