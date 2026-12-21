extends SceneTree
## Compara o corpo 3D com a ficha: quilos pelo volume da malha, estatura e larguras.
## godot --headless --path . --script res://tools/corpo_medidas_probe.gd -- [--n=40] [--nomes=a,b]
func _initialize() -> void:
	var n := 40
	var names := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="): n = int(a.substr(4))
		if a.begins_with("--nomes="): names = a.substr(8).split(",")
	for k in HumanFit.bands(HumanData.get_one()): print(k, HumanFit.bands(HumanData.get_one())[k].size())
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var list := []
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w) and (names.is_empty() or RealPhotos.slug(f.first, f.last) in names):
			list.append(f)
	if names.is_empty():
		var every := maxi(1, list.size() / n)
		list = list.filter(func(f): return list.find(f) % every == 0)
	var d := HumanData.get_one()
	var err := 0.0
	var worst := 0.0
	var herr := 0.0
	var ms := 0.0
	for f: Fighter in list:
		var r := Rig2D.from_fighter(w, f, 1.0)
		var holder := Node3D.new()
		var t0 := Time.get_ticks_usec()
		var b := Human3D.make(r, holder)
		ms += (Time.get_ticks_usec() - t0) / 1000.0
		var p := b.shape_pos
		var lo := INF
		var hi := -INF
		for q in d.tris["body"]: lo = minf(lo, p[d.rpos[q]].y)
		for q in d.tris["head"]: hi = maxf(hi, p[d.rpos[q]].y)
		var kg := HumanFit.kilos(d, p, float(r.face.body_fat))
		var real := float(r.face.weight_kg)
		var e := kg / real - 1.0
		err += absf(e); worst = maxf(worst, absf(e)); herr += absf((hi - lo) * HumanFit.CM - f.height_cm)
		print("%-24s %3d cm malha %5.1f | %5.1f kg malha %5.1f (%+.0f%%) | ms %.2f bf %.2f ombro %.2f" % [f.display_name(), f.height_cm, (hi - lo) * HumanFit.CM, real, kg, e * 100, float(r.face.muscle), float(r.face.body_fat), b.sw * HumanFit.CM * 2])
		var got := HumanFit.widths(d, p, b.shape_joints, b.H)
		var want := HumanFit.targets(r)
		var line := "   "
		for i in got.size(): line += " %s %.2f/%.2f" % [HumanFit.KEYS[i], got[i], want[i]]
		print(line)
		holder.free()
	print("PESO erro medio %.1f%% pior %.1f%% | ALTURA erro medio %.1f cm | %.0f ms por corpo" % [err / list.size() * 100, worst * 100, herr / list.size(), ms / list.size()])
	quit()
