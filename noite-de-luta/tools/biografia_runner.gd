extends Node
## A Biografia, a Linha do tempo e as abas do perfil, tocadas de verdade: o índice leva à seção, "Ver
## todos" abre a lista, a faixa mostra a luta tocada, o filtro e a ordem mudam os anos, nada passa da
## largura da tela e ler não muda a carreira.
## xvfb-run -a godot --audio-driver Dummy --path . --resolution 390x844 --script res://tools/design_shots.gd
##   -- --runner=biografia_runner [--save=carreira.json] [--real]

var out_dir := "user://shots"
var prefix := ""
var _checks := 0
var _bad := 0


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
		print("FALHA ", what)


func _find(name: String) -> Node:
	return UIManager.current().content().find_child(name, true, false)


## O botão com este começo de texto dentro de `root`.
func _button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text.begins_with(text):
			return b
	return null


func _run() -> void:
	var saved := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			saved = a.trim_prefix("--save=")
	GameManager.delete_save()
	get_tree().root.add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
	await _frames(6)
	var w: GameWorld
	if saved != "":
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(saved)))
	else:
		RealWorld.pending = "--real" in OS.get_cmdline_user_args()
		w = Career.new_career("Equipe Nova Era", "NOV", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	Tutorial.skip(w)
	await _frames(3)
	var list := _cast(w)
	# A ficha e os números guardam na primeira visita contas que já guardavam (estatísticas e curva de
	# evolução), e a primeira ficha de um mundo novo monta o cinturão BMF. A biografia e a linha do
	# tempo só leem.
	await _open(list[0], "ficha")
	var before := hash(var_to_bytes(w.to_dict()))
	for f: Fighter in list:
		await _open(f, "biografia")
		await _open(f, "linha")
	_check(hash(var_to_bytes(w.to_dict())) == before, "ler a biografia e a linha do tempo não muda a carreira")
	for f: Fighter in list:
		for tab: String in ["ficha", "carreira", "tecnicas"]:
			await _open(f, tab)
	await _bio(w, list[0])
	await _line(w, list[0])
	print("Biografia na tela · %d verificações · %d falhas" % [_checks, _bad])
	GameManager.close_career()
	get_tree().quit(int(_bad > 0))


## Quem tem mais história, um campeão, um aposentado, um estreante sem lutas e um da equipe.
func _cast(w: GameWorld) -> Array:
	var all := w.fighters.values().filter(func(f: Fighter) -> bool: return f.is_pro())
	all.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return float(a.titles_won * 40 + a.fights()) > float(b.titles_won * 40 + b.fights()) if a.titles_won * 40 + a.fights() != b.titles_won * 40 + b.fights() else a.id < b.id)
	var out: Array = [all[0]]
	for want: Callable in [func(f: Fighter) -> bool: return int(w.champions.get(f.division, -1)) == f.id, func(f: Fighter) -> bool: return f.retired,
			func(f: Fighter) -> bool: return f.fights() == 0, func(f: Fighter) -> bool: return w.is_user_fighter(f), func(f: Fighter) -> bool: return f.is_female() and f.fights() > 5]:
		for f: Fighter in w.fighters.values():
			if want.call(f) and not out.has(f):
				out.append(f)
				break
	return out


func _open(f: Fighter, tab: String) -> void:
	UIManager.push("fighter", {"id": f.id, "tab": tab})
	await _frames(4)
	var s := UIManager.current()
	_check(s.get("_tab") == tab, "%s abre em %s" % [f.display_name(), tab])
	var edge := s.scroll().get_global_rect().end.x + 1.0
	for l: Label in s.content().find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.get_global_rect().end.x > edge and l.find_parent("AthleteHero") == null:
			_check(false, "%s, %s: passa da tela: %s" % [f.display_name(), tab, l.text.left(60)])
			break
	UIManager.back()
	await _frames(2)


func _bio(w: GameWorld, f: Fighter) -> void:
	UIManager.push("fighter", {"id": f.id})
	await _frames(4)
	var go := _find("OpenBiography") as Button
	_check(go != null, "A ficha convida para a biografia")
	if go == null:
		return
	go.pressed.emit()
	await _frames(4)
	var s := UIManager.current()
	_check(s.get("_tab") == "biografia", "O convite abre a biografia")
	var bio := Biography.of(w, f)
	for it: Array in [["historia", bio.chapters], ["lutas", bio.fights], ["momentos", bio.moments], ["promessa", bio.promise], ["decepcoes", bio.letdowns], ["voltas", bio.comebacks], ["rivais", bio.rivals], ["legado", bio.legacy]]:
		_check((_find("Bio_" + String(it[0])) != null) == not (it[1] as Array).is_empty(), "Seção %s só com conteúdo" % it[0])
	var index := _find("BiographyIndex")
	var chip := _button(index, "Decepções") if index != null else null
	if chip != null:
		chip.pressed.emit()
		await _frames(3)
		var y := (_find("Bio_decepcoes") as Control).global_position.y - s.scroll().global_position.y
		_check(y > 0.0 and y < 200.0, "O índice leva às decepções (%d)" % int(y))
	if (bio.moments as Array).size() > BiographyKit.FIRST:
		_button(_find("Bio_momentos"), "Ver todos").pressed.emit()
		await _frames(3)
		_check(_button(_find("Bio_momentos"), "Mostrar menos") != null, "Ver todos abre os momentos")
	UIManager.back()
	await _frames(2)


func _line(w: GameWorld, f: Fighter) -> void:
	UIManager.push("fighter", {"id": f.id, "tab": "linha"})
	await _frames(4)
	var strip := _find("CareerStrip") as CareerStrip
	_check(strip != null and strip.rows.size() == (CareerLog.of(w, f).rows as Array).size(), "A faixa tem todas as lutas")
	if strip != null:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.position = Vector2(2, 40)
		strip._gui_input(tap)
		await _frames(2)
		var first: Dictionary = strip.rows[0]
		_check(_find("StripPick").find_children("*", "Control", true, false).any(func(l: Control) -> bool: return l is PosterLabel and (l as PosterLabel).text == String(first.name)), "Tocar na primeira barra mostra a primeira luta")
	var years := func() -> Array:
		return UIManager.current().content().find_children("Year*", "VBoxContainer", true, false).map(func(n: Node) -> int: return int(String(n.name).trim_prefix("Year")))
	var a: Array = years.call()
	var down := a.duplicate()
	down.sort()
	down.reverse()
	_check(a.size() > 1 and (a == down or UIManager.current().content_width() > 860), "Começa pelo ano mais novo")
	(_find("TimelineOrder") as Button).pressed.emit()
	await _frames(3)
	var up: Array = years.call()
	_check(up.size() == a.size() and int(up[0]) == int(down.back()), "A ordem vira")
	var all := _button(_find("TimelineFilter"), "TUDO")
	all.pressed.emit()
	await _frames(4)
	_check((years.call() as Array).size() == CareerTimeline.years(w, f, "tudo").size(), "Tudo mostra todos os anos")
	UIManager.back()
	await _frames(2)
