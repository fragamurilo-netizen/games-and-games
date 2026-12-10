extends Node
## Sonda dos retratos: quanto custa cada parte do caminho de um retrato (montar o PortraitView na
## thread principal, as camadas na thread, a foto no SubViewport, a leitura de volta, o arquivo
## em disco) e quanto tempo uma tela com 24 retratos leva para ficar completa, com o disco vazio
## e com o disco cheio. Mostra também o pior quadro da thread principal enquanto eles chegam.
## Use uma pasta de dados vazia para medir o disco frio:
## XDG_DATA_HOME=/tmp/x DISPLAY=:17 godot --path . --resolution 780x1688 \
##   --script res://tools/design_shots.gd -- --runner=portrait_perf_runner --out=DIR --in=SAVE.json

var out_dir := ""
var prefix := ""
var _worst := 0.0
var _last := 0


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_worst = maxf(_worst, float(now - _last) / 1000.0)
	_last = now


func _run() -> void:
	var in_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			in_path = a.substr(5)
	var raw := FileAccess.get_file_as_string(in_path)
	if raw.find("\n") > 0 and raw.find("\n") < 400:
		raw = raw.substr(raw.find("\n") + 1)
	var w := GameWorld.from_dict(JSON.parse_string(raw))
	GameManager.world = w
	await _frames(4)
	var all: Array = []
	for f: Fighter in w.fighters.values():
		if f.is_pro() and not f.retired:
			all.append(f)
	all.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	print("PORTRAITS VERSION %d · %d threads · disco %s" % [Portraits.VERSION, Portraits._threads.size(), Portraits.DIR])
	# 1) O custo de cada parte, um retrato por vez (média de 8).
	var t_view := 0.0
	var t_build := 0.0
	for i in 8:
		var f: Fighter = all[i * 7]
		var spec := Portraits.spec_of(w, f)
		var t0 := Time.get_ticks_usec()
		var pv := Portraits._view(spec, 112)
		t_view += float(Time.get_ticks_usec() - t0) / 1000.0
		t0 = Time.get_ticks_usec()
		var layers: Array = pv.build_layers()
		t_build += float(Time.get_ticks_usec() - t0) / 1000.0
		pv.free()
		layers.clear()
	print("montar o PortraitView (thread principal): %.1f ms · camadas (na thread): %.1f ms, por retrato" % [t_view / 8.0, t_build / 8.0])
	# 2) Uma tela com 24 retratos de 72 px, disco vazio.
	get_tree().process_frame.connect(_tick)
	for round_i in 3:
		var pick: Array = all.slice(40 + round_i * 30, 40 + round_i * 30 + 24)
		var label: String = ["disco vazio (montar)", "disco cheio (ler)", "memória"][round_i]
		if round_i == 1:
			# Os mesmos de antes, agora no disco: limpa só a memória.
			pick = all.slice(40, 64)
			Portraits._mem.clear()
			Portraits._order.clear()
			Portraits._bytes = 0
		if round_i == 2:
			pick = all.slice(40, 64)
		await _frames(3)
		var holders: Array = []
		var box := Control.new()
		add_child(box)
		_worst = 0.0
		_last = 0
		var main0 := Portraits.main_ms
		Portraits.main_worst_ms = 0.0
		var made0 := Portraits.made
		var loaded0 := Portraits.loaded
		var t0 := Time.get_ticks_usec()
		for f: Fighter in pick:
			var p := FightKit.portrait(w, f, 72)
			box.add_child(p)
			holders.append(p)
		var ask := float(Time.get_ticks_usec() - t0) / 1000.0
		var first := -1.0
		var seen := -1.0
		while true:
			var n := 0
			var vis := 0
			for p: Portrait in holders:
				if p._real:
					n += 1
				if p._tex != null:
					vis += 1
			if vis == holders.size() and seen < 0.0:
				seen = float(Time.get_ticks_usec() - t0) / 1000.0
			if n > 0 and first < 0.0:
				first = float(Time.get_ticks_usec() - t0) / 1000.0
			if n == holders.size():
				break
			if Time.get_ticks_usec() - t0 > 60_000_000:
				print("  TEMPO ESGOTADO: %d de %d" % [n, holders.size()])
				break
			await get_tree().process_frame
		var all_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		print("%-22s pedir 24: %6.1f ms · todos com imagem: %7.1f ms · primeiro: %7.1f ms · todos: %7.1f ms · pior quadro: %5.1f ms · montados %d, lidos %d · thread principal %.1f ms (pior %.1f)" % [
			label, ask, seen, first, all_ms, _worst, Portraits.made - made0, Portraits.loaded - loaded0, Portraits.main_ms - main0, Portraits.main_worst_ms])
		box.queue_free()
		await _frames(30)
	get_tree().process_frame.disconnect(_tick)
	print("leitura de volta da GPU, total: %.1f ms" % Portraits.read_ms)
	get_tree().quit()
