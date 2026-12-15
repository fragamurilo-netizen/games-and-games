extends SceneTree
## Confere o passado dos atletas do Mundo real contra as lutas de verdade no UFC (RealBouts).
##
##   godot --headless --path . --script res://tools/historico_real_probe.gd
##
## Falha se faltar luta real, se a lista sair fora de ordem, se houver luta inventada na liga para
## quem tem arquivo, se quem segue no UFC tiver luta depois da última no UFC, ou se os dois lados de
## uma luta entre atletas do elenco não baterem.


func _initialize() -> void:
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	var fails := 0
	var checked := 0
	var real_fights := 0
	var after_out := 0
	var left := 0
	var mirror_ok := 0
	var mirror_bad := 0
	for f: Fighter in w.fighters.values():
		var ufc := RealBouts.before_game(w, f)
		if ufc.is_empty():
			continue
		checked += 1
		var list := PastFights.of(w, f)
		var real_in := list.filter(func(h: Dictionary) -> bool: return bool(h.get("real", false)))
		real_fights += real_in.size()
		if real_in.size() != ufc.size():
			fails += 1
			print("FALTA ", f.display_name(), " ", real_in.size(), "/", ufc.size())
		var prev := -100000
		for h: Dictionary in list:
			if int(h["week"]) < prev:
				fails += 1
				print("ORDEM ", f.display_name(), " ", h["week"], " < ", prev)
				break
			prev = int(h["week"])
			if int(h.get("tier", 0)) == 2 and not bool(h.get("real", false)):
				fails += 1
				print("LIGA INVENTADA ", f.display_name(), " ", h["event"])
				break
		var lw := RealBouts.week_of(String((ufc.back() as Array)[0]))
		var after_n := 0
		for h: Dictionary in list:
			if int(h["week"]) > lw:
				after_n += 1
		if after_n > 0:
			left += 1
			if lw > f.last_fight_week - 52:
				after_out += 1
				print("DEPOIS DO UFC ", f.display_name(), " ", after_n, " lutas; última no UFC ", lw, " última ", f.last_fight_week)
		# O outro lado da luta.
		for h: Dictionary in real_in:
			var o := w.fighter(int(h["opp"]))
			if o == null or RealBouts.before_game(w, o).is_empty():
				continue
			var hit := PastFights.of(w, o).any(func(x: Dictionary) -> bool:
				return int(x["opp"]) == f.id and int(x["week"]) == int(h["week"]))
			if hit:
				mirror_ok += 1
			else:
				mirror_bad += 1
				print("LADO ", f.display_name(), " x ", o.display_name(), " semana ", h["week"], " ", h["event"])
	fails += after_out
	print("atletas com arquivo: %d · lutas reais na lista: %d · saíram do UFC e lutaram fora depois: %d" % [checked, real_fights, left])
	print("os dois lados batem: %d · não batem: %d" % [mirror_ok, mirror_bad])
	if mirror_bad > 0:
		fails += 1
	print("FALHAS: %d" % fails)
	quit(1 if fails > 0 else 0)
