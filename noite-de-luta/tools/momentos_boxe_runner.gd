extends Node
## A luta de boxe da 4.23: ringue, placar e cinco ordens; o efeito da ordem na faixa; ajustes num
## botão; o momento decisivo e o resultado.
## xvfb-run … --script res://tools/design_shots.gd -- --runner=momentos_boxe_runner --out=DIR [--cheia]

const Moments := preload("res://scripts/systems/boxing_moments.gd")

var out_dir := "user://shots"
var prefix := ""
var _bad := 0
var _path := "user://boxe-momentos-%d.cpb" % Time.get_ticks_usec()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(secs: float) -> void:
	Engine.time_scale = 4.0
	await _frames(ceili(secs * 15.0))
	Engine.time_scale = 1.0


## Só desenha perto da captura (`--fixed-fps 60` mantém o passo).
func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await _frames(4)
		return
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	var g := 0
	while Portraits.pending() > 0 and g < 600:
		await get_tree().process_frame
		g += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("[tela] ", name)


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "ERRO ", what, "  (%.0f s)" % (Time.get_ticks_msec() / 1000.0))
	if not ok:
		_bad += 1
		push_error(what)


func _ready() -> void:
	AppSettings.fight_theater = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	UIManager.goto("boxing", {"path": _path, "seed": 78})
	var home: Variant = UIManager.current()
	home._start(home.league.ladder[2][10])
	home._navigate("camp")
	home._training()
	home._book()
	home._live(home.league.pending,"career")
	var ring: Variant = UIManager.current()
	_check(ring.screen_name == "boxing_fight", "a luta abre")
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"
	await _frames(6)
	var seen := 0
	var called := false
	var guard := 0
	while is_instance_valid(ring) and ring._state != "done" and guard < 6000:
		guard += 1
		await get_tree().process_frame
		if ring._state == "ceremony":
			# O anúncio do vencedor no ringue: aqui só interessa o resultado.
			ring._skip()
			continue
		if ring._state == "corner":
			ring._start_round()
			ring._stage.intro = false
			await _frames(2)
			if ring._engine.round_no == 1:
				ring._stage.skip()
				ring._clock = 12.0
				await _wait(3.0)
				var seen_b: Array = ring.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return (n as Button).is_visible_in_tree() and not n.is_queued_for_deletion())
				print("botões visíveis: ", seen_b.map(func(n: Node) -> String: return (n as Button).text if (n as Button).text != "" else (n as Button).tooltip_text))
				_check(seen_b.size() <= 7, "voltar, cinco ordens e ajustes (%d)" % seen_b.size())
				await _shot("01_ringue")
				ring._options_menu()
				await _frames(12)
				_check(UIManager.has_modal() and ring._paused, "ajustes param o round")
				await _shot("02_ajustes")
				UIManager.close_modal()
				await _frames(8)
				_check(not ring._paused, "fechar solta o round")
			continue
		if is_instance_valid(ring._moment_card):
			seen += 1
			await _frames(12)
			var m: Dictionary = ring._moment
			print("momento R%d: %s | %s" % [ring._round.round, m.title, (m.picks as Array).map(func(p: Dictionary) -> String: return "%s: %s" % [p.text, p.note])])
			await _shot("04_momento_%d_%s" % [seen, m.key])
			ring._moment_card.pick_index(0)
			await _frames(3)
			_check(not ring._paused and not ring._can_call(), "a escolha gasta a ordem e solta o round")
			await _wait(2.4)
			await _shot("05_depois_%d" % seen)
			continue
		if ring._state == "live":
			if not called and ring._moment.is_empty() and ring._can_call() and ring._clock > 15.0:
				called = true
				ring._shout("baixo", "Corpo!")
				_check(ring._echo.busy(), "a faixa registra a ordem")
				await _wait(1.0)
				await _shot("03_ordem")
			ring._stage.skip()
			ring._clock += 1.5
	_check(ring._state == "done", "a luta chegou ao fim")
	_check(seen <= Moments.PER_FIGHT, "no máximo três momentos (%d)" % seen)
	print("escolhas: ", ring._decided)
	await _shot("06_resultado")
	print("boxe: %d momentos, %d falhas" % [seen, _bad])
	get_tree().quit(1 if _bad > 0 else 0)
