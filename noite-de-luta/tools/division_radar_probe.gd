extends SceneTree
## godot --headless -s res://tools/division_radar_probe.gd
const Radar := preload("res://scripts/systems/division_radar.gd")
var failures := 0


func _check(ok: bool, title: String) -> void:
	if not ok:
		failures += 1
		push_error(title)


func _sample(w: GameWorld, results: String, fame: float, last := 130) -> Fighter:
	var f := Fighter.new()
	f.id = w.fighters.size() + 1
	f.popularity = fame
	for i in results.length():
		var code := results[i]
		f.history.append({"res":code, "week":last - (results.length() - i - 1) * 10, "method":"DEC"})
		f.record[{"V":"w", "D":"l", "E":"d"}[code]] += 1
	w.fighters[f.id] = f
	return f


func _initialize() -> void:
	var w := GameWorld.new()
	w.week = 130
	var prospect := _sample(w, "DVVV", 10)
	var star := _sample(w, "VDD", 98)
	var finisher := _sample(w, "DVVV", 25)
	finisher.history.back().method = "FIN"
	finisher.history.back().opp_rank = 6
	prospect.history.append_array([{"week":130,"res":"D","div":"M77"}, {"week":130,"res":"SR"}, {"week":131,"res":"D"}])
	_sample(w, "VVVVVV", 20, 65)
	_sample(w, "VVE", 10)
	_sample(w, "DDDD", 99).retired = true
	_sample(w, "VVV", 99).division = "F52"
	var rng := w.rng.state
	var data := Radar.groups(w, "M70", "all")
	_check(data.up.size() == 2 and data.up[0].fighter == finisher, "Interrupção e vitória sobre top 15")
	_check(data.down.size() == 1 and data.down[0].fighter == star, "Sequência de derrotas")
	_check(data.hype.size() == 5 and data.hype[0].fighter == star, "Hype independente da fase")
	_check(Radar.read(w, prospect).run == 3, "Divisão, data futura e sem resultado")
	_check(Radar.groups(w, "F52", "all").up.size() == 1, "Outra divisão")
	_check(Radar.groups(w, "M77", "all").hype.is_empty(), "Categoria vazia")
	_check(w.rng.state == rng, "Só consulta")
	print("Radar · %d falhas" % failures)
	quit(1 if failures else 0)
