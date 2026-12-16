extends "res://tools/photo_reference_shots_runner.gd"
## Capturas da 3.30 (internet de verdade): Configurações e Fotos online com **Escanear todos os
## atletas**, o lote rodando e a ficha de um atleta antes e depois do lote.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844 \
##   --script res://tools/design_shots.gd -- --runner=scan_all_shots_runner --out=DIR [--n=2]


func _ready() -> void:
	var n := 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.world = w
	Tutorial.skip(w)
	var queue := AthleteScan.order(w)
	var first: Fighter = queue[0]
	UIManager.goto("fighter", {"id": first.id})
	await _shot("01-ficha-antes")
	UIManager.goto("settings")
	await _shot("02-configuracoes")
	UIManager.push("photo_gallery", {"id": first.id})
	await _shot("03-fotos-online")
	var s := AthleteScan.start(get_tree(), w)
	s.queue = s.queue.slice(0, n)
	s.total = s.queue.size()
	var page = UIManager.current()
	if page != null and page.has_method("_show_batch"):
		page._show_batch()
	for i in 30:
		await get_tree().process_frame
	await _shot("04-escaneando")
	var done := [false]
	s.finished.connect(func(_ok: int, _total: int): done[0] = true)
	while not done[0]:
		await get_tree().process_frame
	UIManager.goto("fighter", {"id": first.id})
	await _shot("05-ficha-depois")
	get_tree().quit()
