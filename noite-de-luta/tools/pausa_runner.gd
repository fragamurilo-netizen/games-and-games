extends Node
## A pausa da luta: abre pelo botão, pelo voltar, pela tecla e pelo Start; anda por dentro dela; muda ajustes com
## a luta parada; devolve a luta no mesmo instante; recomeça, troca de atletas e sai.
## Sem tela serve de prova: godot --headless --path . --script res://tools/design_shots.gd -- --runner=pausa_runner
## Com tela (xvfb) e --out=DIR grava as imagens. `--vista=2d|octagon3d`, `--pc`, `--boxe`.

const Night := preload("res://scripts/systems/fight_night.gd")
const Ring := preload("res://scripts/systems/boxing_world.gd")

var out_dir := "user://shots"
var prefix := ""
var _bad := 0
var _ok := 0
var _view := "2d"
var _photo := false


func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _check(ok: bool, what: String) -> void:
	_ok += int(ok)
	_bad += int(not ok)
	if not ok:
		printerr("ERRO ", what)
		push_error(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(14)
	if not _photo:
		return
	RenderingServer.render_loop_enabled = true
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("[foto] ", name)


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = down
		get_viewport().push_input(ev, true)
	await _frames(2)


func _joy(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = down
		ev.pressure = 1.0 if down else 0.0
		get_viewport().push_input(ev, true)
	await _frames(2)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev, true)
		await _frames(1)
	await _frames(2)


func _menu() -> PauseMenu:
	var top := UIManager.top_modal()
	return top.get_child(0) as PauseMenu if top != null and top.get_child_count() > 0 else null


func _line(words: String) -> PosterButton:
	for n: Node in _menu().find_children("*", "PosterButton", true, false):
		if not n.is_queued_for_deletion() and (n as PosterButton).title == words:
			return n
	return null


func _go(words: String) -> void:
	var b := _line(words)
	_check(b != null, "linha na pausa: " + words)
	if b != null:
		await _tap(b.get_global_rect().get_center())


func _row(words: String) -> OptionRow:
	for n: Node in _menu().find_children("*", "OptionRow", true, false):
		if not n.is_queued_for_deletion() and (n as OptionRow).title == words:
			return n
	return null


func _ready() -> void:
	_photo = DisplayServer.get_name() != "headless"
	_view = _arg("vista", "2d")
	AppSettings.fight_view = _view
	AppSettings.intro = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	if _photo:
		RenderingServer.render_loop_enabled = false
	await _frames(8)
	await UIManager.screens_ready()
	await _quick()
	print("pausa: %d certas, %d erradas" % [_ok, _bad])
	get_tree().quit(int(_bad > 0))


func _open(control: int, more := {}) -> FightScreen:
	var w: GameWorld = Night.create(0, 1, 77)
	var pair: Array[Fighter] = []
	for i in 2:
		pair.append(FighterGenerator.make(w, "M77", 82.0 - i, 27 + i, false, ["BRA", "USA"][i]))
	Night.replace_pair(w, w.bouts.values()[0], pair, 3)
	UIManager.goto("menu")
	await _frames(2)
	var p := {"exhibition": w, "bout": w.bouts.keys()[0], "control": control, "view": _view, "spectator": true, "series": Vector2i.ZERO, "city": 0}
	p.merge(more, true)
	UIManager.push("fight", p)
	await _frames(4)
	var fs := UIManager.current() as FightScreen
	if fs._stage != null and fs._stage.holding():
		fs._stage.skip_intro()
	# Uns segundos de luta, para a foto ter o que mostrar.
	for i in 120:
		fs._process(1.0 / 20.0)
		if fs._stage != null:
			fs._stage._process(1.0 / 20.0)
		if fs._view3d != null:
			fs._view3d._process(1.0 / 20.0)
	await _frames(2)
	return fs


func _quick() -> void:
	# --- Quem joga ---
	var fs := await _open(0)
	_check(fs._pad != null, "a luta abriu com o controle na mão")
	await _shot("00_antes")
	var t := fs._e.t
	UIManager.handle_back()
	await _frames(2)
	_check(_menu() != null and fs._desk_paused, "o voltar abre a pausa e para a luta")
	_check(not fs._pad.visible, "os botões da luta somem na pausa")
	await _shot("01_pausa")
	for i in 10:
		fs._process(0.1)
	_check(is_equal_approx(fs._e.t, t), "o relógio não anda na pausa")
	UIManager.handle_back()
	await _frames(12)
	_check(not UIManager.has_modal() and not fs._desk_paused and fs._pad.visible, "voltar de novo devolve a luta e os botões")
	await _key(KEY_SPACE) if AppSettings.only_3d() else await _joy(JOY_BUTTON_START)
	_check(_menu() != null, "a tecla de pausa abre a pausa")
	await _go("Golpes")
	_check(_menu()._path.size() == 2, "a lista de golpes abre na própria pausa")
	await _shot("02_golpes")
	UIManager.handle_back()
	await _frames(3)
	_check(_menu() != null and _menu()._path.size() == 1, "voltar sai da página, não da pausa")
	await _go("Trocar de lado")
	await _shot("03_lado")
	UIManager.handle_back()
	await _frames(3)
	await _go("Números")
	await _shot("04_numeros")
	_menu()._turn_to("danos")
	await _shot("05_danos")
	UIManager.handle_back()
	await _frames(3)
	FrameLog._ms.clear()
	for i in 300:
		FrameLog._ms.append(16.0 if i % 10 else 40.0)
	_check(FrameLog.stats() == {"fps": 54, "low": 25}, "a pausa sabe como a luta rodou: " + str(FrameLog.stats()))
	await _go("Opções")
	await _shot("06_graficos")
	var quality := _row("Qualidade")
	_check(quality != null, "a página de gráficos tem o nível geral")
	var was := AppSettings.fight_quality
	quality.grab_focus()
	await _frames(2)
	await _key(KEY_RIGHT)
	_check(AppSettings.fight_quality != was or GraphicsOptions.preset() != "auto", "a seta muda o nível na hora")
	_row("Imagem").pressed.emit()
	await _frames(3)
	var shade := _row("Sombras")
	_check(shade.visible, "o assunto abre os itens dele na pausa")
	shade.nudge(1)
	await _frames(2)
	_check(String(_row("Qualidade").value()) == "meu", "mexer num item muda o nível para Do seu jeito")
	GraphicsOptions.use_preset("auto")
	await _shot("07_graficos_mexido")
	_menu()._turn_to("som")
	await _shot("08_som")
	var music := AppSettings.music_volume
	_row("Música").nudge(-1)
	_check(AppSettings.music_volume == maxi(0, roundi(music / 10.0) * 10 - 10), "o volume anda de dez em dez")
	_menu()._turn_to("controles")
	await _shot("09_controles")
	_menu()._turn_to("luta")
	await _shot("10_luta")
	UIManager.handle_back()
	await _frames(3)
	await _go("Recomeçar")
	await _shot("11_pergunta")
	_check(_menu()._path.size() == 2, "recomeçar pergunta antes")
	await _go("Recomeçar")
	await _frames(10)
	var again := UIManager.current() as FightScreen
	_check(again != null and again != fs and not UIManager.has_modal(), "a luta recomeça do zero")
	# --- Quem assiste ---
	fs = await _open(-1)
	_check(fs._pad == null, "a luta abriu só para assistir")
	await _shot("20_antes")
	fs._pause_menu()
	await _shot("21_pausa")
	var speed := fs._speed
	await _go(fs._speed_line())
	_check(fs._speed != speed and _menu() != null, "a velocidade muda sem sair da pausa")
	fs._set_speed(speed)
	await _go("Entrar na luta")
	await _shot("22_entrar")
	await _tap(_menu()._buttons[0].get_global_rect().get_center())
	await _frames(12)
	_check(fs._pad != null and not fs._desk_paused and not UIManager.has_modal(), "escolher o atleta já solta a luta com ele")
	fs._pause_menu()
	await _frames(2)
	await _go("Menu principal")
	await _go("Menu principal")
	await _frames(8)
	_check(UIManager.current().screen_name == "menu" and not UIManager.has_modal(), "sai para o menu")
