extends SceneTree
## Músculo e gordura do elenco por categoria, real e fictício (3.64).
## godot --headless --path . --script res://tools/fisico_probe.gd

func _initialize() -> void:
	for real: bool in [true, false]:
		RealWorld.pending = real
		var w := WorldGenerator.generate(2027)
		var by := {}
		for f: Fighter in w.fighters.values():
			if f.retired:
				continue
			var kind := "ficticio"
			if real:
				kind = "sorteado"
				if RealPhotos.eligible(f, w):
					kind = "conferido" if not RealPhotos.seen(RealPhotos.slug(f.first, f.last)).is_empty() else "sem foto"
			var key := "%s %s" % [kind, f.division]
			if not by.has(key):
				by[key] = [[], []]
			by[key][0].append(float(f.look.get("ms", 0.5)))
			by[key][1].append(float(f.look.get("bf", 0.15)))
		var keys := by.keys()
		keys.sort()
		for key: String in keys:
			var a: Array = by[key][0]
			var b: Array = by[key][1]
			a.sort()
			b.sort()
			var n := a.size()
			print("%-18s n=%4d  ms %.2f %.2f %.2f   bf %.2f %.2f %.2f" % [key, n, a[n / 10], a[n / 2], a[n * 9 / 10], b[n / 10], b[n / 2], b[n * 9 / 10]])
	quit()
