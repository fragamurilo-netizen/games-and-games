extends SceneTree
## Erro das proporções do rosto 3D contra as do atleta, em desvios-padrão das fotos reais.
func _initialize() -> void:
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var d := HumanData.get_one()
	var list := []
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w): list.append(f)
	var sums := {}
	var goals := {}
	var signed := {}
	var n := 24
	for i in n:
		var f: Fighter = list[i * list.size() / n]
		var r := Rig2D.from_fighter(w, f, 1.0)
		var holder := Node3D.new()
		var b := Human3D.make(r, holder)
		var got := HumanFit.face_ratios(d, b.shape_pos)
		var goal := HumanFit.face_goal(r.face)
		for k in PhotoModel._cal.ratios.size():
			var name: String = PhotoModel._cal.ratios[k]
			var e := (float(got[name]) - float(goal[name])) / float(PhotoModel._cal.real.std[k])
			sums[name] = float(sums.get(name, 0.0)) + absf(e) / n
			signed[name] = float(signed.get(name, 0.0)) + e / n
			goals[name] = float(goals.get(name, 0.0)) + float(goal[name]) / n
		holder.free()
	var total := 0.0
	var m := 0
	for name in sums:
		print("%-16s erro %.2f  vies %+.2f  alvo %.3f" % [name, sums[name], signed[name], goals[name]])
		if not name in HumanFit.PAINTED:
			total += sums[name]; m += 1
	print("MEDIA %.2f desvios" % (total / m))
	quit()
