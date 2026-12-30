extends SceneTree
## Bancada da luta 3D pela linha de comando. Mesmas cenas, mesmos atletas, mesmos quadros.
## Tempo:   xvfb-run -a -s "-screen 0 1200x1700x24" godot --path . --resolution 390x844 --disable-vsync \
##            --audio-driver Dummy --script res://tools/bancada.gd -- --out=DIR [--nivel=1] [--quadros=24] [--cenas=rosto,chao]
## Imagens: o mesmo com --imagens [--fotos=0,14,28] (quadros de cada cena, sem medir) [--par=medio|pesado|mulheres]
## Script:  --headless ... --out=DIR mede só o custo dos scripts, sem desenho.
## Compare duas pastas com tools/bancada_compara.py. O relatório diz em que máquina foi feito: número de
## computador não vale como número de celular.

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _run() -> void:
	var out := _arg("out", "user://bancada")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	# Os ajustes guardados neste computador não podem mudar a medida.
	AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.fight_quality = int(_arg("nivel", "1"))
	AppSettings.world_real = false
	AppSettings.cinema = true
	AppSettings.reduce_motion = false
	var bench: Node = load("res://scripts/lab/fight_bench.gd").new()
	bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bench)
	bench.pair = _arg("par", "medio")
	bench.frames = int(_arg("quadros", "24"))
	if _arg("cenas", "") != "":
		bench.scenes = Array(_arg("cenas", "").split(","))
	if "--imagens" in OS.get_cmdline_user_args():
		bench.still = true
		# --fotos=0,3,6 troca os quadros: uma sequência curta serve para julgar movimento.
		bench.shots = Array(_arg("fotos", "0,14,28").split(",")).map(func(v: String) -> int: return int(v))
		bench.frames = int(bench.shots.max()) + 1
		bench.capture = func(code: String, i: int) -> void:
			bench.view._vp.get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [out, bench.pair, code, i])
	var report: Dictionary = await bench.run()
	if not bench.still:
		var file := FileAccess.open(out.path_join("bancada_n%d_%s.json" % [AppSettings.fight_quality, bench.pair]), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
		for code: String in report.cenas:
			var c: Dictionary = report.cenas[code]
			print("BANCADA %-9s quadro %.1f ms (p95 %.1f) · palco %.2f · cena %.2f · desenho %.2f · placa %.2f · %d chamadas · %d mil triângulos · %dx%d · vídeo %.0f MB · montagem %.0f ms" % [
				code, c.quadro_ms.media, c.quadro_ms.p95, c.palco_ms.media, c.cena_ms.media, c.desenho_ms.media, c.placa_ms.media,
				c.chamadas, c.triangulos / 1000, c.resolucao[0], c.resolucao[1], c.video_mb, c.montagem_ms])
	quit()
