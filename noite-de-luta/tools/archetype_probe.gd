extends SceneTree
## Como os estilos de jogo e as artes de base se espalham num mundo gerado.
## godot --headless --path . --script res://tools/archetype_probe.gd [-- --seed=3]


func _initialize() -> void:
	var sd := 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			sd = int(a.substr(7))
	var w := WorldGenerator.generate(sd)
	var arch := {}
	var bases := {}
	var by_base := {}
	var n := 0
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		n += 1
		var id := Archetype.of(f)
		arch[id] = int(arch.get(id, 0)) + 1
		bases[f.base] = int(bases.get(f.base, 0)) + 1
		var bb: Dictionary = by_base.get(f.base, {})
		bb[id] = int(bb.get(id, 0)) + 1
		by_base[f.base] = bb
	print("lutadores: %d" % n)
	var ks := arch.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return int(arch[a]) > int(arch[b]))
	for k: String in ks:
		print("  %-22s %5d  %4.1f%%" % [Archetype.name_of(k), int(arch[k]), 100.0 * int(arch[k]) / n])
	print("artes de base:")
	var kb := bases.keys()
	kb.sort_custom(func(a: String, b: String) -> bool: return int(bases[a]) > int(bases[b]))
	for k: String in kb:
		var bb: Dictionary = by_base[k]
		var top := bb.keys()
		top.sort_custom(func(a: String, b: String) -> bool: return int(bb[a]) > int(bb[b]))
		var parts: Array = []
		for t: String in top.slice(0, 3):
			parts.append("%s %d" % [Archetype.name_of(t), int(bb[t])])
		print("  %-26s %4d  %s" % [Styles.name(k), int(bases[k]), ", ".join(parts)])
	quit()
