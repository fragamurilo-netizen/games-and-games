extends Node
const Athlete := preload("res://scripts/systems/athlete_career.gd")
## Toca em todos os botões das cinco áreas e, em cada tela aberta, em até 25 botões (macaco), numa
## carreira nova do Mundo real. Pula o que sai, apaga, baixa ou vira a semana. Erros aparecem no log.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=monkey_runner --out=/tmp/mk [--papel=empresario|atleta] [--2d]
var out_dir := "user://shots"
var prefix := ""
const SKIP := ["Sair", "Apagar", "Excluir", "Baixar", "Adiantar", "Escanear", "Buscar dados", "Fotos online", "Restaurar", "Importar", "Exportar", "Compartilhar", "Copiar", "Desistir", "Recomeçar", "Nova carreira"]
var pressed := 0

func _ready() -> void:
	_run()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _buttons(root: Node) -> Array:
	var out: Array = []
	for n in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and not b.disabled:
			out.append(b)
	return out

func _label(b: BaseButton) -> String:
	var t := ""
	if b is Button:
		t = (b as Button).text
	if t == "":
		t = b.tooltip_text
	if t == "":
		for l in b.find_children("*", "Label", true, false):
			t += (l as Label).text + " "
	return t.strip_edges().substr(0, 40)

func _press(b: BaseButton) -> void:
	if b is CheckButton or b is CheckBox:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()
	pressed += 1
	if pressed % 250 == 0:
		print("[mem] toques ", pressed, " mem ", OS.get_static_memory_usage() / 1048576, " tela ", UIManager.current().name if UIManager.current() != null else "")

func _host() -> Node:
	return UIManager.main

func _visit(area: String, depth: int) -> void:
	UIManager.close_all_modals()
	UIManager.switch_area(area)
	UIManager.pop_to_root()
	await _frames(4)
	var n := _buttons(_host()).size()
	for i in mini(n, 40):
		UIManager.close_all_modals()
		UIManager.switch_area(area)
		UIManager.pop_to_root()
		await _frames(3)
		var bs := _buttons(_host())
		if i >= bs.size():
			break
		var b: BaseButton = bs[i]
		var lab := _label(b)
		var bad := false
		for s: String in SKIP:
			if lab.contains(s):
				bad = true
		if bad or lab.contains("Fechar a semana") or lab.contains("Simular"):
			continue
		print("[toque] %s #%d %s" % [area, i, lab])
		_press(b)
		await _frames(6)
		if depth > 1:
			var bs2 := _buttons(_host())
			for j in mini(bs2.size(), 25):
				var bs3 := _buttons(_host())
				if j >= bs3.size():
					break
				var b2: BaseButton = bs3[j]
				var lab2 := _label(b2)
				var bad2 := false
				for s: String in SKIP:
					if lab2.contains(s):
						bad2 = true
				if bad2 or lab2.contains("Fechar a semana") or lab2.contains("Simular"):
					continue
				var cur := UIManager.current()
				print("[toque]   %s > %s #%d %s" % [area, lab, j, lab2])
				_press(b2)
				await _frames(5)
				UIManager.close_all_modals()
				if UIManager.current() != cur:
					UIManager.back()
					await _frames(2)

func _run() -> void:
	var role := "presidente"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--papel="):
			role = a.substr(8)
		if a == "--2d":
			AppSettings.portrait_style = "2d"
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	RealWorld.pending = true
	var w: GameWorld
	if role == "atleta":
		# Carreira individual (3.49): o primeiro profissional livre do mundo gerado.
		w = WorldGenerator.generate(8)
		for f: Fighter in w.fighters.values():
			if f.is_pro() and Athlete.eligible(f) and Athlete.begin(w, f):
				break
	elif role == "presidente":
		w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	else:
		w = Career.new_career("Teste", "TST", "BRA", "Recife", Color.RED, Color.BLUE, 250000, 2027)
	GameManager.start_career(w)
	for k in 3:
		GameManager.advance_week()
	UIManager.goto("hub")
	await _frames(10)
	for area: String in UIManager.tabs():
		await _visit(area, 2)
	print("[fim] toques ", pressed, " mem ", OS.get_static_memory_usage()/1048576, " pico ", OS.get_static_memory_peak_usage()/1048576)
	get_tree().quit()
