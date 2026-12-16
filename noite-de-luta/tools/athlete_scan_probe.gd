extends SceneTree
## Escanear todos os atletas (3.30) com a internet de verdade: monta a fila de uma carreira nova
## do Mundo real, escaneia os N primeiros pelo lote (`AthleteScan`) e confere que cada um ficou com
## rosto (e, quando a foto deixa, cabelo e corpo) aplicado. Com --parar, pede para parar no meio
## do segundo: ele termina e o terceiro fica de fora.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 600x600 \
##   --script res://tools/athlete_scan_probe.gd -- --n=3 [--parar]


func _initialize() -> void:
	var n := 3
	var stop := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a == "--parar":
			stop = true
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var first := AthleteScan.order(w)
	print("fila: %d atletas; primeiros: %s" % [first.size(), ", ".join(PackedStringArray(first.slice(0, 8).map(func(f: Fighter) -> String:
		return "%s (%d)" % [f.display_name(), w.rank_of(f)])))])
	var failures := 0
	if first.is_empty():
		print("FALHA: fila vazia")
		quit(1)
		return
	var s := AthleteScan.start(self, w)
	s.queue = s.queue.slice(0, n)
	s.total = s.queue.size()
	var t0 := Time.get_ticks_msec()
	var last := [t0, 0]
	s.progress.connect(func(done: int, total: int, ok: int, name: String):
		if name == "":
			var now := Time.get_ticks_msec()
			print("  %d de %d (%d com rosto) em %d ms" % [done, total, ok, now - int(last[0])])
			last[0] = now
			last[1] = done
		else:
			print("escaneando ", name)
			if stop and done == 1:
				AthleteScan.current.cancel())
	var result := [-1, -1]
	s.finished.connect(func(ok: int, total: int): result[0] = ok; result[1] = total)
	while result[0] < 0:
		await process_frame
	print("lote: %d de %d com rosto, %d ms" % [result[0], result[1], Time.get_ticks_msec() - t0])
	for f: Fighter in first.slice(0, n):
		var key := RealPhotos.slug(f.first, f.last)
		var stored := PhotoModel.stored(key)
		var keys := PackedStringArray(stored.keys().filter(func(k: String) -> bool: return k.begins_with("scan")))
		print("  %s: %s" % [f.display_name(), ", ".join(keys) if not keys.is_empty() else "sem escaneamento"])
	if stop:
		if result[0] > 2 or AthleteScan.running() or AthleteScan.scanned(RealPhotos.slug(first[2].first, first[2].last)):
			print("FALHA: parar não parou")
			failures += 1
	elif result[0] == 0:
		print("FALHA: nenhum atleta escaneado")
		failures += 1
	if AthleteScan.order(w).size() != first.size() - int(last[1]):
		print("FALHA: a fila de novo não pulou os escaneados (%d → %d)" % [first.size(), AthleteScan.order(w).size()])
		failures += 1
	print("ok falhas %d" % failures)
	quit(1 if failures > 0 else 0)
