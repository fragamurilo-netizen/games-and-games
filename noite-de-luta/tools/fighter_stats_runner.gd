extends "res://tools/menus_navegacao_runner.gd"
## Fighter Stats (3.99): a lista da categoria, a página de um lutador, o frente a frente e as contas
## por trás deles.
## bash tools/ci_run.sh fighter-stats res://tools/design_shots.gd -- --runner=fighter_stats_runner
## Com tela (xvfb) também grava as capturas em --out. `--escuro` usa a aparência escura.

const Splits := preload("res://scripts/systems/fight_splits.gd")
const Stats := preload("res://scripts/systems/fighter_stats.gd")


func _run() -> void:
	AppSettings.appearance = "escuro" if "--escuro" in OS.get_cmdline_user_args() else "claro"
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	await UIManager.screens_ready()
	RealWorld.pending = true
	var w := Career.new_career("Equipe Nova Era", "NOV", "BRA", "São Paulo", Color("#D20A0A"), Color("#101114"), 250000, 8)
	GameManager.start_career(w)
	Tutorial.skip(w)
	var div := "M70"
	if (w.rankings.get(div, []) as Array).size() < 4:
		div = String(w.rankings.keys()[0])
	_numbers(w, div)
	await _screens(w, div)
	print("Fighter Stats · %d falhas" % fails)
	GameManager.close_career()
	get_tree().quit(int(fails > 0))


func _numbers(w: GameWorld, div: String) -> void:
	var before := w.rng.state
	var rows := Stats.table(w, div)
	var home := Stats.table(w, div, [], true)
	_check(home.size() > 12 and home.size() < rows.size(), "A liga é um recorte da categoria")
	for id: int in home:
		_check(rows.has(id), "Quem é da liga também está no mundo")
	for key: String in Stats.METRICS:
		var ids := Stats.order(rows, key)
		_check(ids.size() == rows.size(), "Ninguém some da ordem: " + key)
		_check(int(Stats.standing(rows, int(ids[0]), key).pos) == 1, "O primeiro da lista é o 1º: " + key)
		for id: int in rows:
			var v := float(rows[id][key])
			var at := Stats.standing(rows, id, key)
			if not is_finite(v) or (v < 0.0 and key != "dif") or (String(Stats.METRICS[key][1]) == "pct" and v > 1.0):
				_check(false, "Valor fora da faixa: %s de %d" % [key, id])
			if int(at.pos) < 1 or int(at.pos) > rows.size() or float(at.share) < 0.0 or float(at.share) > 1.0:
				_check(false, "Posição fora da faixa: %s de %d" % [key, id])
	_check(Stats.winner("sapm", 2.0, 4.0) == 0 and Stats.winner("slpm", 2.0, 4.0) == 1, "Sofrer menos golpes é vantagem")
	_check(Stats.winner("avg_t", 100.0, 400.0) == -1, "Tempo médio não tem vencedor")
	# Recortes: as contas fecham com o cartel e a projeção é a mesma dos dois lados.
	var top := int((w.rankings[div] as Array)[0])
	var f := w.fighter(top)
	var log := Splits.log_of(w, f)
	var ends := 0
	for it: Array in Splits.endings(w, f):
		ends += int(it[1]) + int(it[2])
	_check(ends == log.filter(func(h: Dictionary) -> bool: return h.res != "E").size(), "Os rounds somam o cartel")
	var near := Splits.similar(rows, top)
	_check(near.size() == 3 and int(near[0][0]) != top and float(near[0][1]) >= float(near[2][1]), "Parecidos em ordem e sem ele mesmo")
	var foe := int((w.rankings[div] as Array)[1])
	var one := Splits.project(rows[top], rows[foe], rows)
	var two := Splits.project(rows[foe], rows[top], rows)
	_check(is_equal_approx(one[0].strikes, two[1].strikes) and is_equal_approx(one[1].td, two[0].td), "A projeção não depende da ordem")
	for side: Dictionary in one:
		_check(is_finite(side.strikes) and side.strikes >= 0.0 and side.strikes < 250.0 and side.td < 20.0 and side.ctrl <= 600.0, "Projeção plausível")
	_check(w.rng.state == before, "Abrir os números não sorteia nada no mundo")


## Gira uma linha de opção até o valor pedido, como o dedo na seta.
func _turn(title: String, value: String) -> void:
	for n: Node in UIManager.current().find_children("*", "", true, false):
		if n is OptionRow and (n as OptionRow).title == title:
			var row := n as OptionRow
			for it: Array in row.values:
				if it[0] == value:
					row._act.call(value)
					await _frames(12)
					return
	_check(false, "Linha ausente: %s, %s" % [title, value])


func _labels(word: String) -> bool:
	for l: Label in UIManager.current().find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text.contains(word):
			return true
	return false


## Nada passa da largura da tela.
func _fits(where: String) -> void:
	var page := UIManager.current()
	var wide := page.get_global_rect().end.x + 1.0
	for n: Control in page.content().find_children("*", "Control", true, false):
		if n is Label and n.is_visible_in_tree() and n.get_global_rect().end.x > wide and not _in_strip(n):
			_check(false, "%s: \"%s\" passa da tela" % [where, (n as Label).text])


func _in_strip(n: Node) -> bool:
	while n != null:
		if n is ScrollContainer:
			return n != UIManager.current().scroll()
		n = n.get_parent()
	return false


func _screens(w: GameWorld, div: String) -> void:
	UIManager.goto("fighter_stats", {"div": div})
	await _frames(12)
	_check(UIManager.current().find_children("*", "", true, false).any(func(n: Node) -> bool: return n is OptionRow and (n as OptionRow).hint == "Golpes certos por minuto"), "A lista diz qual é a medida")
	_fits("Lista")
	await _shot("1_categoria")
	await _turn("Número", "tddef")
	_check(UIManager.current().get("_metric") == "tddef", "A linha troca a medida")
	await _shot("2_medidas")
	await _turn("Ver como", "mapa")
	_check(UIManager.current().find_child("StatMap", true, false) != null, "A categoria tem o mapa")
	_fits("Mapa")
	await _shot("2_mapa")
	await _turn("Ver como", "lista")
	var f := w.fighter(int(w.rankings[div][0]))
	UIManager.push("fighter_stats", {"id": f.id})
	await _frames(12)
	_check(UIManager.current().has_swipe(), "A página do lutador tem seções")
	for tab: Array in [["Geral", "3_geral"], ["Em pé", "4_em_pe"], ["Chão", "5_chao"], ["Lutas", "6_lutas"]]:
		await _tap(String(tab[0]))
		_fits(String(tab[0]))
		await _shot(String(tab[1]))
		UIManager.current().scroll().scroll_vertical = 900
		await _shot(String(tab[1]) + "_b")
		UIManager.current().scroll().scroll_vertical = 0
		await _frames(3)
	await _tap("Comparar")
	_check(UIManager.has_modal(), "Comparar abre os adversários")
	await _shot("7_escolher")
	var foe := Stats.rivals(w, f)[0] as Fighter
	await _tap(foe.short_name())
	_check(int(UIManager.current().params.get("vs", -1)) == foe.id, "A escolha entra no frente a frente")
	_fits("Frente a frente")
	await _shot("8_versus")
	UIManager.current().scroll().scroll_vertical = 900
	await _shot("8_versus_b")
	await _tap("Só %s" % f.short_name())
	_check(not UIManager.current().params.has("vs"), "Volta para os números dele")
	# Os caminhos até a tela.
	UIManager.goto("fighter", {"id": f.id})
	await _frames(12)
	var link := UIManager.current().find_child("FighterStatsLink", true, false)
	_check(link != null, "A ficha leva ao Fighter Stats")
	if link != null:
		(link as Button).pressed.emit()
		await _frames(8)
		_check(UIManager.current().screen_title == "Fighter Stats", "O atalho da ficha abre a tela")
	UIManager.goto("secoes")
	await _frames(12)
	_check(UIManager.current().find_children("*", "Button", true, false).any(func(b: Node) -> bool: return b is ProgrammeLine and (b as ProgrammeLine).title == "Fighter Stats"), "O Menu tem o Fighter Stats")
	await _shot("9_menu")
