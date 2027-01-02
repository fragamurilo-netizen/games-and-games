extends Node
## Luta em tela cheia: capturas em pé e deitado, 2D e 3D, e a prova do modo (entrar, girar,
## esconder os controles, intervalo, voltar). Roda pelo design_shots.gd.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 450x1000 --script res://tools/design_shots.gd -- --runner=tela_cheia_runner --out=DIR [--view=2d] [--deitado] [--cheia] [--t=40]
## Sem --shots só confere (headless, no CI).

var out_dir := "user://shots"
var prefix := ""
var fails := 0
var checks := 0
var _args := OS.get_cmdline_user_args()


func _opt(key: String, def: String) -> String:
	for a in _args:
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return def


func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		fails += 1
		push_error("Falhou: " + what)
	return ok


func _shot(name: String) -> void:
	if "--shots" not in _args:
		return
	# Fora da captura a tela não é desenhada: sem placa de vídeo, desenhar a espera custava quase todo o tempo.
	RenderingServer.render_loop_enabled = true
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("captura ", name)


func _find(w: GameWorld, slug: String) -> Fighter:
	for f: Fighter in w.fighters.values():
		if RealPhotos.slug(f.first, f.last) == slug:
			return f
	return null


func _step(f: FightScreen, dt: float) -> void:
	# Momento decisivo aberto para o atleta do jogador: deixa com o córner, como nas outras provas.
	# Sem isso a luta fica parada no cartão e a prova confere a tela cheia com o relógio preso.
	if is_instance_valid(f._moment_card):
		f._moment_card.leave()
		_freeze(f)
	if f._stage != null:
		f._stage._process(dt)
	f._process(dt)


func _open(w: GameWorld, spectator: bool, turn: int = 0) -> FightScreen:
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.name = "UFC 340"
	ev.tier = 2
	ev.week = w.week
	ev.slots = 5
	ev.city = "Las Vegas"
	ev.nation = "USA"
	ev.ppv = true
	w.events[ev.id] = ev
	var pair := _opt("real", "ilia-topuria,max-holloway").split(",")
	var a := _find(w, pair[0])
	var z := _find(w, pair[1])
	if a == null or z == null:
		# Dois trocadores: a prova precisa de um golpe certo em pé depois do segundo pedido, e dois agarradores passam o round no chão.
		var pool := w.fighters.values().filter(func(x: Fighter) -> bool: return x.division == "M70" and not x.retired and x.base in ["boxe", "muay_thai", "kickboxing", "karate"])
		pool.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.level() > y.level())
		a = pool[turn * 2]
		z = pool[turn * 2 + 1]
	if not spectator:
		a.team_id = w.user_team_id
		a.contract = {"cut": 0.2, "fights": 5}
	var b := Matchmaker.make_bout(w, ev, a, z, false, true)
	UIManager.push("fight", {"bout": b.id, "spectator": spectator})
	return UIManager.current() as FightScreen


func _freeze(f: FightScreen) -> void:
	f.set_process(false)
	if f._stage != null:
		f._stage.set_process(false)


func _run_to(f: FightScreen, sec: float) -> void:
	f._stage.skip()
	for i in 9000:
		if f._state != "round" or f._clock >= sec and String(f._stage.st.get("pos", "")) == "solto" and bool(f._stage._act.get("hit", false)):
			break
		# Luta toda agarrada: para com o round ainda correndo, porque depois da buzina não há o que pausar.
		if f._clock >= 240.0:
			break
		_step(f, 1.0 / 30.0)
		if i % 200 == 0:
			await get_tree().process_frame
	if f._view3d != null:
		for i in 20:
			f._view3d._process(1.0 / 30.0)


func _ready() -> void:
	GameManager.delete_save()
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.fight_view = _opt("view", "2d")
	AppSettings.fight_speed = 0
	# Primeiro o caminho de quem prefere os painéis; `_clean` prova o de quem nunca mexeu em nada.
	AppSettings.fight_panels = true
	RenderingServer.render_loop_enabled = "--shots" not in _args
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = "--shots" in _args
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	w.pops.clear()
	UIManager.goto("hub")
	await _frames(3)
	var win := get_window()
	if DisplayServer.get_name() == "headless":
		win.size = Vector2i(450, 1000)
		await _frames(8)
	if "--deitado" in _args:
		win.size = Vector2i(win.size.y, win.size.x)
		await _frames(8)
	if "--so-limpa" in _args:
		await _clean(w)
		GameManager.delete_save()
		print("TELA LIMPA ", checks, " / falhas ", fails)
		get_tree().quit(1 if fails else 0)
		return
	var f: FightScreen = null
	for turn in 6:
		f = _open(w, "--atleta" not in _args, turn)
		_freeze(f)
		await _frames(4)
		await _run_to(f, float(_opt("t", "40")))
		_freeze(f)
		if f._state == "round":
			break
		# Acabou antes do segundo pedido (nocaute ou round no chão): a prova da tela quer uma luta em andamento.
		UIManager.pop_to_root()
		await _frames(4)
	await _shot("luta")
	print("palco ", f._stage.size if f._view3d == null else f._view3d.size, " tela ", UILayout.viewport)
	if "--so-antes" not in _args:
		await _cinema(f, w)
		await _clean(w)
	GameManager.delete_save()
	print("TELA CHEIA ", checks, " / falhas ", fails)
	get_tree().quit(1 if fails else 0)


## Botão visível pelo texto, pela dica ou pelo nome para leitor de tela (as linhas de menu só têm este).
func _tap(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion() and text in [b.text, b.tooltip_text, b.accessibility_name]:
			return b
	return null


func _view(f: FightScreen) -> Control:
	return f._view3d if f._view3d != null else f._stage


func _full(f: FightScreen, label: String) -> void:
	var seen := _view(f).get_global_rect()
	var vp := f.get_viewport_rect().size
	_check(f._cinema and f._theater != null, label + ": tela cheia ligada")
	_check(seen.size.x >= vp.x - 1.0 and seen.size.y >= vp.y - 1.0, "%s: a luta ocupa a tela (%s de %s)" % [label, seen.size, vp])
	_check(not f._board_holder.is_visible_in_tree() and not f._scroll_node.is_visible_in_tree() and not f._footer_node.is_visible_in_tree()
		and not UIManager.main.top_bar.visible, label + ": sem painéis")
	_check(f._stage.theater, label + ": placar pequeno")


func _panels(f: FightScreen, label: String) -> void:
	_check(not f._cinema and f._theater == null and not f._stage.theater, label + ": tela cheia desligada")
	_check(f._board_holder.is_visible_in_tree() and f._scroll_node.is_visible_in_tree() and f._footer_node.is_visible_in_tree()
		and UIManager.main.top_bar.visible, label + ": painéis de volta")


func _turn() -> void:
	var win := get_window()
	win.size = Vector2i(win.size.y, win.size.x)
	await _frames(10)


## Com a pausa aberta: Opções, Luta, "Ao assistir".
func _watch(f: FightScreen, mode: String) -> bool:
	_check(UIManager.has_modal() and f._desk_paused, "A pausa para a luta")
	for words: String in [I18n.t("Opções"), I18n.t("Luta").to_upper()]:
		var step := _tap(UIManager.main, words)
		if not _check(step != null, words + " na pausa"):
			return false
		step.pressed.emit()
		await _frames(4)
	var how: OptionRow
	for n: Node in UIManager.main.find_children("*", "OptionRow", true, false):
		if not n.is_queued_for_deletion() and (n as OptionRow).title == I18n.t("Ao assistir"):
			how = n
	if not _check(how != null, "O jeito de assistir nas opções"):
		return false
	for i in how.values.size():
		if how.value() != mode:
			how.nudge(1)
	var now: String = how.value()
	UIManager.close_modal()
	await _frames(6)
	return _check(now == mode and not UIManager.has_modal() and not f._desk_paused, "A pausa fecha e a luta segue")


func _cinema(f: FightScreen, _w: GameWorld) -> void:
	var win := get_window()
	var upright := win.size.y > win.size.x
	if upright:
		_panels(f, "Em pé")
		# A tela cheia mora na pausa (4.63): Opções, Luta, "Ao assistir".
		var stop := _tap(f._footer_box, I18n.t("Pausa"))
		if not _check(stop != null, "Pausa no rodapé"):
			return
		stop.pressed.emit()
		await _frames(6)
		if not await _watch(f, "deitada"):
			return
		_freeze(f)
		await _full(f, "Botão, em pé")
		_check(AppSettings.fight_theater, "Escolha guardada")
		f._theater.rest()
		await _shot("cheia_em_pe")
		# O aparelho deita: a mesma luta, no mesmo relógio.
		var mark := [f._e.get_instance_id(), f._clock, f._bi, f._stage.get_instance_id()]
		await _turn()
		_freeze(f)
		_check(mark == [f._e.get_instance_id(), f._clock, f._bi, f._stage.get_instance_id()], "Girar não mexe na luta")
	await _full(f, "Deitado")
	f._theater.rest()
	await _settle(f)
	await _shot("cheia_deitado")
	f._theater.wake()
	await _frames(3)
	await _shot("cheia_comandos")
	_check(f._theater.awake() and f._theater.button("pause") != null, "Um toque mostra os comandos")
	if f._side >= 0:
		_check(f._shout_row.is_visible_in_tree(), "Gritos do corner na tela cheia")
	for b: Button in f._theater._buttons.values():
		_check(b.size.y >= 44.0 and f.get_viewport_rect().encloses(b.get_global_rect()), "Botão alcançável: " + b.text)
	f._theater._process(10.0)
	_check(not f._theater.awake(), "Comandos somem sozinhos")
	f._theater.press("pause")
	await _frames(3)
	_check(f._desk_paused and UIManager.has_modal(), "Pausar abre o menu da luta")
	var t0 := f._clock
	f._process(0.5)
	_check(t0 == f._clock, "Pausa para o relógio")
	UIManager.handle_back()
	await _frames(3)
	_check(not f._desk_paused and not UIManager.has_modal(), "Voltar na pausa devolve a luta")
	_freeze(f)
	f._theater.press("score")
	_check(not f._stage.theater_score, "Sem placar")
	f._theater.rest()
	await _shot("cheia_sem_placar")
	f._theater.press("score")
	f._theater.press("view")
	_check(f._stage.theater and f._cinema, "Trocar 2D e 3D segue na tela cheia")
	await _frames(4)
	await _full(f, "Outra câmera")
	f._theater.press("view")
	_freeze(f)
	await _frames(3)
	# Recorte da câmera: a imagem passa por baixo, o placar não.
	var main: Node = UIManager.main
	main._safe = Rect2(70, 0, 0, 20)
	main.safe_area.add_theme_constant_override(&"margin_left", 70)
	main.safe_area.add_theme_constant_override(&"margin_bottom", 20)
	f._sync_cinema()
	await _frames(4)
	await _full(f, "Com recorte")
	_check(f._stage.theater_inset.x == 70.0, "Placar fora do recorte")
	main._update_safe_area()
	f._sync_cinema()
	await _frames(3)
	# Voltar do Android abre a pausa, não larga a luta; dali se volta aos painéis.
	UIManager.handle_back()
	await _frames(4)
	_check(UIManager.current() == f and AppSettings.fight_theater, "Voltar não sai da luta nem muda a escolha")
	if not await _watch(f, "paineis"):
		return
	_check(not AppSettings.fight_theater and AppSettings.fight_panels, "Com números ao lado vira a escolha")
	_panels(f, "Depois do voltar")
	await _turn()
	_panels(f, "Em pé de novo")
	await _turn()
	_freeze(f)
	await _full(f, "Virar o aparelho abre a luta")
	# Até o intervalo e o fim, com a preferência ligada pelo sensor.
	var spect := f._side < 0
	var saw_corner := false
	for i in 40000:
		match f._state:
			"round":
				if not f._cinema:
					_check(false, "Round na tela cheia")
					break
				_step(f, 0.1 if f._clock > 20.0 else 0.05)
				if f._stage.holding():
					f._stage.skip()
				if f._clock < 200.0 and f._bi > 2:
					f._theater.press("skip")
			"recap":
				_check(f._cinema, "Reprise na tela cheia")
				if not saw_corner:
					await _shot("cheia_reprise")
				f._theater.press("recap_skip")
			"corner":
				if not saw_corner:
					saw_corner = true
					if spect:
						_check(f._cinema and is_instance_valid(f._next_button), "Quem assiste segue na tela cheia no intervalo")
						for k in 60:
							f._stage._process(1.0 / 30.0)
						await _shot("cheia_intervalo")
						f._process(0.5)
						_check(f._state == "corner", "A contagem espera")
					else:
						_check(not f._cinema and f._footer_node.is_visible_in_tree(), "Quem comanda vê o plano no intervalo")
				if spect:
					f._process(30.0)
				else:
					f._start_round()
				_freeze(f)
				_check(f._state == "round" and f._cinema, "Round seguinte volta à tela cheia")
			"done":
				break
		if i % 300 == 0:
			await get_tree().process_frame
	_check(f._state == "done", "Luta terminou")
	print("fim: ", f._b.result.get("method"), " intervalo ", saw_corner)
	_check(f._cinema, "O fim da luta fica na tela cheia (%s)" % f._b.result.get("method"))
	f._theater.wake()
	_check(f._theater.extra.visible and _tap(f._theater, I18n.t("Ver resultado").to_upper()) != null, "Ver resultado na bandeja")
	await _shot("cheia_fim")
	f._theater.press("exit")
	await _frames(5)
	_panels(f, "Resultado")
	await _shot("resultado")
	await _replay(f._b)
	UIManager.back()
	await _frames(3)
	_check(UIManager.main.screen_host.clip_contents, "Menus voltam ao quadro normal")


## O padrão (4.63): a luta abre com a imagem inteira e sem botão nenhum por cima.
func _clean(w: GameWorld) -> void:
	AppSettings.fight_theater = false
	AppSettings.fight_panels = false
	var win := get_window()
	if win.size.x > win.size.y:
		await _turn()
	for spectator: bool in [true, false]:
		var who := "Assistir" if spectator else "Treinador"
		var f := _open(w, spectator)
		_freeze(f)
		f._process(0.05)
		await _frames(4)
		_full(f, who + ", abertura em pé")
		_check(f._theater._row.get_child_count() == 3 and f._theater.button("skip") == f._theater._row.get_child(0), who + ": pular a entrada é o primeiro comando")
		f._theater._process(10.0)
		_check(not f._theater.awake(), who + ": a entrada passa sem botões")
		await _shot("limpa_entrada_" + who.to_lower())
		await _run_to(f, 40.0)
		_freeze(f)
		await _frames(3)
		f._theater._process(10.0)
		_full(f, who + ", luta em pé")
		_check(not f._theater.awake() and not f._theater.extra.is_visible_in_tree(), who + ": imagem sem comandos")
		_check(f._stage.theater_gas == not spectator, who + ": fôlego no placar só para quem dirige o córner")
		if spectator:
			_check(not f._theater.calls.visible and f._stage.theater_foot == 0.0, "Quem assiste tem o pé da tela livre")
		else:
			var row := f._shout_row.get_global_rect()
			var lean: Rect2 = FightScreen.EssentialTV.score(f._stage, f._stage.size.x, f._stage.size.y, {"a": "A", "b": "B"}, 0.0, false, Vector2(0.0, f._stage.theater_foot))
			_check(f._shout_row.is_visible_in_tree() and f.get_viewport_rect().encloses(row), "Gritos à mão com o aparelho em pé")
			_check(lean.end.y <= row.position.y, "Placar acima dos gritos (%.0f, %.0f)" % [lean.end.y, row.position.y])
		await _shot("limpa_luta_" + who.to_lower())
		await _turn()
		_freeze(f)
		f._theater._process(10.0)
		_full(f, who + ", luta deitada")
		if not spectator:
			_check(not f._shout_row.is_visible_in_tree(), "Deitado, os gritos esperam o toque")
			f._theater.wake()
			_check(f._shout_row.is_visible_in_tree(), "Um toque traz os gritos")
		f._theater.rest()
		await _shot("limpa_deitada_" + who.to_lower())
		f._theater.press("more")
		await _frames(4)
		_check(UIManager.has_modal() and f._desk_paused and _tap(UIManager.main, I18n.t("Tela cheia")) == null, who + ": ajustes abrem por cima da imagem")
		UIManager.close_modal()
		await _frames(4)
		_freeze(f)
		_check(not f._desk_paused and f._cinema, who + ": fechar os ajustes devolve a luta")
		UIManager.handle_back()
		await _frames(3)
		_check(UIManager.current() == f and f._desk_paused and f._cinema and UIManager.has_modal(), who + ": voltar para a luta e abre a pausa")
		_check(not AppSettings.fight_theater and not AppSettings.fight_panels, who + ": voltar não troca a preferência")
		UIManager.handle_back()
		await _frames(4)
		_freeze(f)
		_check(UIManager.current() == f and not f._desk_paused and not UIManager.has_modal(), who + ": voltar de novo devolve a luta, sem sair dela")
		UIManager.back()
		await _frames(3)
		await _turn()
	AppSettings.fight_panels = true


func _replay(b: Bout) -> void:
	UIManager.push("replay", {"bout": b.id})
	var r: Node = UIManager.current()
	await _frames(4)
	r._motion(false)
	r.set_process(false)
	_check(not r._cinema and r._slot.is_ancestor_of(r._display), "Replay abre na página")
	r._set_cinema(true)
	await _frames(4)
	var vp: Vector2 = r.get_viewport_rect().size
	_check(r._cinema and r._stage.theater and r._display.size.is_equal_approx(vp), "Replay ocupa a tela")
	for i in 90:
		r._stage._process(1.0 / 30.0)
		r._process(1.0 / 30.0)
	if r._display != r._stage:
		for i in 20:
			r._display._process(1.0 / 30.0)
	await _shot("replay_cheio")
	if r._b.reel.size() > 1:
		r._theater.press("next")
		await _frames(2)
		_check(r._index > 0 and r._cinema and r._display.size.is_equal_approx(vp), "Próximo lance segue na tela cheia")
	r._theater.press("toggle")
	_check(r._pause and r._theater.awake(), "Replay em pausa mostra os comandos")
	r._theater.press("toggle")
	r._done = true
	r._score()
	await _frames(3)
	_check(not r._cinema and r._slot.is_ancestor_of(r._display) and UIManager.main.top_bar.visible, "Fim do replay volta à página")
	r._play(0)
	await _frames(3)
	_check(r._cinema, "Rever volta à tela cheia")
	UIManager.handle_back()
	await _frames(3)
	_check(UIManager.current() == r and not r._cinema, "Voltar sai só da tela cheia do replay")
	UIManager.back()
	await _frames(3)


func _settle(f: FightScreen) -> void:
	for i in 24:
		if f._view3d != null:
			f._view3d._process(1.0 / 30.0)
		else:
			f._stage._camera(1.0 / 30.0, false)
	f._stage.queue_redraw()
	await _frames(2)
