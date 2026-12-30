extends SceneTree
## Compara o corpo 3D com a ficha: quilos pelo volume da malha, estatura e as medidas do `HumanFrame`.
## godot --headless --path . --script res://tools/corpo_medidas_probe.gd -- [--n=4] [--divs=M77,F57] [--semente=11] [--ver]
const DIVS := "F52,F57,F61,F66,M57,M61,M66,M70,M77,M84,M93,M120"
var _errors := 0


func _arg(k: String, base: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return base


func _check(ok: bool, label: String) -> void:
	if not ok:
		_errors += 1
		printerr(label)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "11"))
	var show := "--ver" in OS.get_cmdline_user_args()
	var d := HumanData.get_one()
	var mass := 0.0
	var worst := 0.0
	var gap := {}
	var ms := 0.0
	var count := 0
	for div in _arg("divs", DIVS).split(","):
		for n in int(_arg("n", "4")):
			var f := FighterGenerator.make(w, div, 74.0, 0, false, ["BRA", "USA", "RUS", "NGA"][n % 4])
			var r := Rig2D.from_fighter(w, f, 1.0)
			var holder := Node3D.new()
			var t0 := Time.get_ticks_usec()
			var b := Human3D.make(r, holder)
			ms += (Time.get_ticks_usec() - t0) / 1000.0
			count += 1
			var fat := AthleteAnatomy.fight_fat(r.face)
			var kg := HumanFrame.kilos(r, d, b.shape_pos, b.H)
			# A cabeça desenhada é maior que a da malha e responde por uns 2% do peso.
			var off := kg / (0.98 * float(r.face.weight_kg)) - 1.0
			mass += absf(off)
			worst = maxf(worst, absf(off))
			var got := HumanFrame.read(r, d, b.shape_pos, b.shape_joints, b.H)
			var want := HumanFrame.goal(r)
			var line := ""
			for key: String in want:
				var miss := float(got[key]) / float(want[key]) - 1.0
				gap[key] = float(gap.get(key, 0.0)) + absf(miss)
				line += " %s %.1f/%.1f" % [key, got[key], want[key]]
			var tag := "%s %s %d cm %.1f kg" % [div, f.display_name(), f.height_cm, r.face.weight_kg]
			if show:
				print("%-44s malha %5.1f (%+.1f%%) gordura %.2f músculo %.2f |%s" % [tag, kg, off * 100.0, fat, r.face.muscle, line])
			_check(absf(off) < 0.09, "Peso fora da ficha: %s, malha %.1f" % [tag, kg])
			holder.free()
	var parts := PackedStringArray()
	for key: String in gap:
		parts.append("%s %.1f%%" % [key, 100.0 * float(gap[key]) / count])
		_check(float(gap[key]) / count < 0.05, "Medida longe do alvo: " + key)
	_check(mass / count < 0.04, "Peso médio fora da ficha")
	print("Medidas do corpo · %d atletas · peso: erro médio %.1f%%, pior %.1f%% · %s · %.0f ms por corpo · %d falhas" % [count, mass / count * 100.0, worst * 100.0, ", ".join(parts), ms / count, _errors])
	quit(int(_errors > 0))
