extends Node
## Capturas da ficha do lutador e do caminho de um retrato da lista até a ficha (1.75).
##
## 1. A lista da equipe com o disco de retratos vazio: mede o pior quadro e quantos quadros passam
##    de 50 ms enquanto os retratos chegam (a "travada" de quando eles carregam).
## 2. A ficha aberta a partir da lista: fotografa os primeiros quadros (`troca_*`) para ver se o
##    retrato do topo troca de enquadramento ou de nitidez no meio do caminho.
## 3. As abas da ficha inteiras, dobra a dobra, de um lutador da casa e de um campeão de fora.
##
## Disco frio: aponte XDG_DATA_HOME para uma pasta vazia.
## XDG_DATA_HOME=/tmp/vazio xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 \
##   --script res://tools/design_shots.gd -- --runner=perfil_shots_runner --out=DIR --in=SAVE.json [--only=lista,troca,ficha]

var out_dir := "user://shots"
var prefix := ""
var _only: Array = []
var _deltas: Array = []
var _last := 0


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_deltas.append(float(now - _last) / 1000.0)
	_last = now


func _wants(name: String) -> bool:
	return _only.is_empty() or _only.has(name)


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _settle() -> void:
	await _frames(6)
	var guard := 0
	while Portraits.pending() > 0 and guard < 2400:
		await get_tree().process_frame
		guard += 1
	var host: Node = UIManager.main.toast_host if UIManager.main != null else null
	guard = 0
	while host != null and host.get_child_count() > 0 and guard < 600:
		await get_tree().process_frame
		guard += 1
	await get_tree().create_timer(0.6).timeout
	await get_tree().process_frame


## Os retratos da tela atual que já mostram alguma imagem e os que já mostram a do tamanho certo.
func _portraits_state() -> Array:
	var cur := UIManager.current()
	var shown := 0
	var real := 0
	var total := 0
	if cur == null:
		return [0, 0, 0]
	for p: Node in cur.find_children("*", "Portrait", true, false):
		if not (p as Control).is_visible_in_tree():
			continue
		total += 1
		if p.get(&"_tex") != null:
			shown += 1
		if bool(p.get(&"_real")):
			real += 1
	return [total, shown, real]


## Espera os retratos da tela atual chegarem, medindo os quadros no caminho.
func _measure(label: String) -> void:
	_deltas.clear()
	_last = 0
	var t0 := Time.get_ticks_usec()
	var first_all := -1.0
	while true:
		await get_tree().process_frame
		var st := _portraits_state()
		if int(st[0]) > 0 and int(st[2]) == int(st[0]) and first_all < 0.0:
			first_all = float(Time.get_ticks_usec() - t0) / 1000.0
		if Portraits.pending() == 0 and first_all >= 0.0:
			break
		if Time.get_ticks_usec() - t0 > 90_000_000:
			print("  tempo esgotado")
			break
	var worst := 0.0
	var slow := 0
	var sum := 0.0
	for d: float in _deltas:
		worst = maxf(worst, d)
		sum += d
		if d > 50.0:
			slow += 1
	print("[medida] %-26s retratos na tela %d · todos prontos em %7.1f ms · quadros %d · pior quadro %6.1f ms · quadros acima de 50 ms: %d (%.0f ms somados)" % [
		label, int(_portraits_state()[0]), first_all, _deltas.size(), worst, slow, _sum_over(50.0)])


func _sum_over(limit: float) -> float:
	var s := 0.0
	for d: float in _deltas:
		if d > limit:
			s += d
	return s


## A tela atual, dobra a dobra, até o fim da rolagem.
func _page(name: String, max_pages: int = 6) -> void:
	await _settle()
	var cur := UIManager.current()
	if cur == null:
		return
	var sc := cur.scroll()
	if sc == null:
		await _save(name + "_1")
		return
	sc.scroll_vertical = 0
	var step := maxf(200.0, sc.size.y - 120.0)
	for i in max_pages:
		await _settle()
		await _save("%s_%d" % [name, i + 1])
		var bar := sc.get_v_scroll_bar()
		var last := bar.max_value - bar.page
		if float(sc.scroll_vertical) >= last - 2.0:
			break
		sc.scroll_vertical = int(minf(last, float(sc.scroll_vertical) + step))


func _run() -> void:
	var in_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			in_path = a.substr(5)
		if a.begins_with("--only="):
			_only = Array(a.substr(7).split(","))
		if a == "--tablet":
			UILayout.force_tablet = true
	var raw := FileAccess.get_file_as_string(in_path)
	if raw.find("\n") > 0 and raw.find("\n") < 400:
		raw = raw.substr(raw.find("\n") + 1)
	var w := GameWorld.from_dict(JSON.parse_string(raw))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	GameManager.world = w
	GameManager.world_changed.emit()
	print("PORTRAITS VERSION %d · disco %s" % [Portraits.VERSION, Portraits.DIR])
	get_tree().process_frame.connect(_tick)
	UIManager.goto("hub")
	await _measure("início (disco frio)")
	await _settle()
	if _wants("lista"):
		await _save("lista_0_inicio")
	# A equipe: as linhas da lista (retratos pequenos).
	UIManager.switch_area("team")
	await _measure("equipe (disco frio)")
	await _settle()
	if _wants("lista"):
		await _save("lista_1_equipe")
	# Da lista para a ficha: os primeiros quadros mostram o que aparece no topo enquanto o retrato
	# grande fica pronto.
	var mine := w.user_fighters()
	var star: Fighter = mine[0] if not mine.is_empty() else null
	if star != null:
		UIManager.push("fighter", {"id": star.id})
		var shots := [1, 2, 4, 8, 14, 24, 40]
		var n := 0
		_deltas.clear()
		_last = 0
		var t0 := Time.get_ticks_usec()
		for i in 60:
			await get_tree().process_frame
			n += 1
			if _wants("troca") and n in shots:
				var st := _portraits_state()
				await _save("troca_%02d_q%d_%dms_%d-%d-%d" % [shots.find(n), n, int((Time.get_ticks_usec() - t0) / 1000), int(st[0]), int(st[1]), int(st[2])])
		await _measure("ficha (disco frio)")
		await _settle()
		if _wants("troca"):
			await _save("troca_99_final")
	get_tree().process_frame.disconnect(_tick)
	if _wants("ficha") and star != null:
		for tab: String in ["ficha", "biografia", "linha", "carreira", "treino", "contrato"]:
			UIManager.goto("hub")
			UIManager.push("fighter", {"id": star.id, "tab": tab})
			await _page("casa_" + tab)
	# Um campeão de fora da equipe (o cinturão no topo).
	if _wants("campeao"):
		var champ: Fighter = null
		for div: String in w.champions:
			var c := w.fighter(int(w.champions[div]))
			if c != null and not w.is_user_fighter(c):
				champ = c
				break
		if champ != null:
			for tab: String in ["ficha", "biografia", "linha", "carreira"]:
				UIManager.goto("hub")
				UIManager.push("fighter", {"id": champ.id, "tab": tab})
				await _page("campeao_" + tab)
	print("fim")
	get_tree().quit()
