extends "res://tools/play_pad_runner.gd"
## Luta jogada para os vídeos: os comandos entram de verdade pelo controle ou pelo toque (nada é encenado
## fora do jogo) e a tela mostra o painel, os botões e o anel da finalização.
## --parte=toque (em pé, no toque) | anel (disputa no chão, no controle) --janelas=0-240 [--atacante=1]

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")

var _n := 0
var _cam := 0


func _arg2(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


## Um quadro de vídeo: anda 1/30 s de jogo, desenha e guarda.
func _film(secs: float, save := true) -> void:
	for i in roundi(secs * 30.0):
		RenderingServer.render_loop_enabled = save
		await get_tree().process_frame
		_s._pad._process(DT)
		_s._process(DT)
		_s._stage._process(DT)
		if save and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, _n], 0.95)
			_n += 1


func _tap_pad(key: String, secs := 0.1, save := true) -> void:
	var at: Vector2 = _s._pad._spots[key].at
	_finger(1, at, true)
	await _film(secs, save)
	_finger(1, at, false)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.world_real = false
	AppSettings.lang = _arg2("lang", "pt")
	AppSettings.fight_view = "octagon3d"
	AppSettings.fight_quality = 1
	AppSettings.fight_controls = "jogo"
	AppSettings.pad_level = "amador"
	AppSettings.fight_speed = 0
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	I18n.apply(_arg2("lang", "pt"))
	await Roster.ensure(get_tree())
	var show := Show.plan("ufc")
	show.belt = true
	var s := int(_arg2("semente", "3"))
	seed(s)
	var w := Show.create(show, 1, s)
	var div := _arg2("peso", "M77")
	var pick := _arg2("dupla", "19,13").split(",")
	var pair: Array[Fighter] = [Roster.fighters("ufc", div)[int(pick[0])], Roster.fighters("ufc", div)[int(pick[1])]]
	var b: Bout = w.bouts.values()[0]
	Show.book(w, b, pair, show)
	UIManager.goto("menu")
	UIManager.push("fight", {"exhibition": w, "bout": b.id, "control": 0, "view": "octagon3d", "spectator": true, "series": Vector2i.ZERO, "city": 0})
	_s = UIManager.current() as FightScreen
	await _frames(5)
	_s.set_process(false)
	_s._pad.set_process(false)
	_s._stage.set_process(false)
	if _s._stage.holding():
		_s._advance_broadcast()
	await _film(1.0, false)
	print("controle ", _s._e.control_side, " cenas ", _s._stage.holding())
	if _arg2("parte", "toque") == "toque":
		_finger(0, Vector2(4, 4), true)
		_finger(0, Vector2(4, 4), false)
		print("botoes ", _s._pad._spots.keys())
		_stand()
		await _film(0.8, false)
		var plan := _arg2("golpes", "oeste,norte,leste,oeste,norte,sul").split(",")
		await _film(0.6)
		for k: String in plan:
			if _s._e.finished:
				break
			if k == "le":
				_finger(2, _s._pad._spots.le.at + Vector2(_s._pad._spots.le.r * 0.7, 0), true)
				await _film(0.5)
				_finger(2, _s._pad._spots.le.at, false)
				continue
			await _tap_pad(k)
			await _film(float(_arg2("pausa", "0.55")))
			print("%04d %s -> %s" % [_n + roundi(_s._e.clock if "clock" in _s._e else 0.0), k, "%s pos=%s dist=%s" % [_last(0), _s._e.pos, _s._e.dist]])
		await _film(0.6)
	else:
		var att := 0 if _arg2("atacante", "1") == "1" else 1
		_button(JOY_BUTTON_DPAD_UP, true)
		_button(JOY_BUTTON_DPAD_UP, false)
		_force_ring(0, att, _arg2("posicao", "lateral"), _arg2("chave", "kimura"))
		await _film(1.2, false)
		var duel := _s._e.direct_duel
		for k in roundi(float(_arg2("dura", "7")) * 30.0):
			if _s._e.direct_duel == null:
				break
			var goal := Vector2.from_angle((float(duel.at[1]) if att == 0 else float(duel.at[0]) + 0.5) * TAU)
			_axis(JOY_AXIS_LEFT_X, goal.x)
			_axis(JOY_AXIS_LEFT_Y, goal.y)
			# Guarda o começo e a reta final; o miolo da disputa corre sem gravar.
			await _film(DT, k < 40 or duel.meter > float(_arg2("reta", "0.72")))
		print("%04d fim do anel, medidor %.2f acabou=%s" % [_n, duel.meter, _s._e.finished])
		await _film(0.9)
	print("quadros: ", _n)
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
