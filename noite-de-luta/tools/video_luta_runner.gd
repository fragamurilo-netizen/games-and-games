extends "res://tools/momentos_runner.gd"
## Grava uma luta de verdade na tela do jogo, para mostrar como ela está. A mesma luta corre igual toda
## vez (semente e passo fixos): primeiro o ensaio lista os lances e os planos da câmera com o número do
## quadro; depois a gravação desenha só as janelas pedidas, e o som sai de uma passada à parte.
##
## ensaio:   godot --headless --fixed-fps 30 --path . --script res://tools/design_shots.gd -- --runner=video_luta_runner
## imagem:   xvfb-run … --resolution 720x1558 --fixed-fps 30 … -- --runner=video_luta_runner --out=DIR --janelas=120-420,900-1300
## som:      xvfb-run … --resolution 90x195 --write-movie DIR/som.avi --fixed-fps 30 … -- --runner=video_luta_runner
## lupa:     --lupa=1:0:12,0:2:8 repete cada quadro com a câmera apontada para um osso (atleta:osso:abertura[:giro em graus])
##           --luzes=rim:0.3,fill:0.1,lampadas:0 troca a força das luzes só nesses recortes
## `--mundo` cria a carreira, `--luta` escolhe como a luta corre e `--grito` diz em que segundo o córner grita.

## Quadros de apresentação antes de pular, de leitura do momento antes do toque e de resultado no fim.
const INTRO := 105
const READ := 110
const RESULT := 420

var _n := -1
var _win: Array = []
var _touch: Control
var _seen_beats := 0
var _last_shot := ""
var _cuts := [0.0, 0.0]


## O dedo de quem joga: um círculo claro em cima do botão, alguns quadros antes do toque.
class Finger:
	extends Control
	var at := Vector2(-200, -200)
	var left := 0

	func _process(_d: float) -> void:
		left -= 1
		visible = left > 0
		queue_redraw()

	func _draw() -> void:
		var k := clampf(left / 14.0, 0.0, 1.0)
		draw_circle(at, 34.0, Color(1, 1, 1, 0.34 * k))
		draw_arc(at, 34.0, 0.0, TAU, 40, Color(1, 1, 1, 0.85 * k), 3.0, true)


func _tap(b: Button) -> void:
	if b == null:
		return
	_touch.set("at", b.get_global_rect().get_center())
	_touch.set("left", 20)


func _in_window(n: int) -> bool:
	return _win.any(func(r: Array) -> bool: return n >= int(r[0]) and n <= int(r[1]))


## A primeira opção do momento, ou nenhuma com `--deixa`: a luta segue como o motor sorteou.
func _pick(fs: FightScreen) -> String:
	return "Deixar com o atleta" if "--deixa" in OS.get_cmdline_user_args() else String((fs._moment.picks as Array)[0].text)


## Um quadro: anda, anota os lances e, dentro de uma janela, guarda a imagem.
func _tick(fs: FightScreen) -> void:
	var draw := _in_window(_n + 1)
	if not _win.is_empty():
		RenderingServer.render_loop_enabled = draw
	await get_tree().process_frame
	_n += 1
	if draw and not _win.is_empty():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, _n], 0.94)
		_zoom(fs)
	if fs._view3d != null and String(fs._view3d._shot) != _last_shot:
		_last_shot = String(fs._view3d._shot)
		print("%05d  câmera: %s" % [_n, _last_shot])
	if fs._stage != null and fs._stage.rigs.size() == 2:
		for i in 2:
			var cut := snappedf(float(fs._stage.rigs[i].cut), 0.1)
			if cut > _cuts[i]:
				_cuts[i] = cut
				print("%05d  corte lado=%d: %.1f, sangra %.1f" % [_n, i, cut, fs._stage.rigs[i].bleed])
	while _seen_beats < fs._bi and _seen_beats < fs._e.beats.size():
		var b: Dictionary = fs._e.beats[_seen_beats]
		_seen_beats += 1
		if String(b.type) not in ["move", "step", "idle"]:
			print("%05d  R%d %5.1f  %s %s lado=%s pos=%s%s" % [_n, int(b.r), float(b.t), b.type, b.get("k", ""), b.side, b.pos, " grade" if bool(b.get("cage", false)) else ""])


## O mesmo instante de perto: a câmera fica no lugar dela e só fecha a lente no osso pedido.
func _zoom(fs: FightScreen) -> void:
	var view := fs._view3d
	if view == null or _arg("lupa", "") == "":
		return
	if "--tinta" in OS.get_cmdline_user_args():
		for i in 2:
			var ink: Variant = (view._figs[i].body as Human3D).surface.get_shader_parameter("ink_map")
			if ink is Texture2D:
				(ink as Texture2D).get_image().save_png("%s/tinta_%d.png" % [out_dir, i])
	var home := view._cam.global_transform
	var fov := view._cam.fov
	for pair: String in _arg("luzes", "").split(",", false):
		var v := float(pair.get_slice(":", 1))
		match pair.get_slice(":", 0):
			"rim": view._rim.light_energy = v
			"key": view._sun.light_energy = v
			"amb": view._env.ambient_light_energy = v
			"fill":
				for l: DirectionalLight3D in view._fill:
					l.light_energy = v
			"lampadas":
				for n in view._vp.get_children():
					if n is SpotLight3D:
						(n as SpotLight3D).light_energy = v
	for item: String in _arg("lupa", "").split(",", false):
		var part := item.split(":")
		var body: Human3D = view._figs[int(part[0])].body
		var spot := body.skel.global_transform * body.skel.get_bone_global_pose(int(part[1])).origin
		var from := (home.origin - spot).rotated(Vector3.UP, deg_to_rad(float(part[3]) if part.size() > 3 else 0.0))
		view._cam.look_at_from_position(spot + from, spot)
		# Fora do passo normal da cena, a posição nova só chega ao desenho se for mandada na hora.
		view._cam.force_update_transform()
		view._cam.fov = float(part[2])
		for i in 2:
			RenderingServer.force_draw()
		view._vp.get_texture().get_image().save_png("%s/%05d_%s.png" % [out_dir, _n, "_".join(part)])
	view._cam.global_transform = home
	view._cam.fov = fov


func _ready() -> void:
	AppSettings.fight_view = _arg("vista", "octagon3d")
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	AppSettings.fight_theater = "--cheia" in OS.get_cmdline_user_args()
	AppSettings.fight_panels = not AppSettings.fight_theater
	AppSettings.fight_speed = 0
	for r: String in _arg("janelas", "").split(",", false):
		_win.append([int(r.get_slice("-", 0)), int(r.get_slice("-", 1))])
	var stop := int(_arg("ate", "0"))
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var b := _manager(int(_arg("mundo", "7")))
	if b == null:
		push_error("sem luta para gravar")
		get_tree().quit(1)
		return
	var w: GameWorld = GameManager.world
	Career.weigh_in(w, b)
	w.seed = int(_arg("luta", "100067"))
	seed(w.seed)
	UIManager.goto("hub")
	UIManager.push("fight", {"bout": b.id})
	var fs := UIManager.current() as FightScreen
	fs._speed = 0
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)
	_touch = Finger.new()
	_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_touch)
	print("%s vs %s, %s" % [w.fighter(b.a).display_name(), w.fighter(b.b).display_name(), w.event(b.event_id).name])
	var shout_at := float(_arg("grito", "30"))
	var shouted := false
	var card_since := -1
	var done_since := -1
	var echo := ""
	while _n < 20000 and (stop <= 0 or _n < stop):
		await _tick(fs)
		if fs._echo != null and is_instance_valid(fs._echo) and fs._echo.text() != echo:
			echo = fs._echo.text()
			print("%05d  faixa: %s" % [_n, echo])
		if _n == INTRO and fs._stage != null and fs._stage.holding():
			fs._advance_broadcast()
		if fs._state == "round" and not shouted and fs._clock >= shout_at - 0.5 and fs._e.round_no == 1:
			shouted = true
			print("%05d  grito" % _n)
			var sh: Array = FightScreen.SHOUTS.pe[int(_arg("qual", "2"))]
			_tap(_button(fs, String(sh[1]).trim_suffix("!")))
			for i in 14:
				await _tick(fs)
			fs._shout(sh)
			await _tick(fs)
			print("%05d  faixa: %s" % [_n, fs._echo.text()])
		if is_instance_valid(fs._moment_card) and not fs._moment_card.is_queued_for_deletion():
			if card_since < 0:
				card_since = _n
				print("%05d  momento: %s" % [_n, fs._moment.title])
			elif _n - card_since == READ:
				_tap(_button(fs._moment_card, _pick(fs)))
			elif _n - card_since == READ + 14:
				print("%05d  escolha: %s" % [_n, _pick(fs)])
				if "--deixa" in OS.get_cmdline_user_args():
					fs._moment_card.leave()
				else:
					fs._moment_card.pick_index(0)
				card_since = -1
		if fs._state == "recap" and _n % 2 == 0:
			fs._leave_recap()
		elif fs._state == "corner":
			fs._start_round()
		elif fs._state == "done":
			if done_since < 0:
				done_since = _n
				print("%05d  resultado: %s" % [_n, b.result.get("method", "")])
			var t := _n - done_since
			if t > 170 and t < 330:
				fs.scroll().scroll_vertical = int(620.0 * smoothstep(0.0, 1.0, (t - 170) / 160.0))
			if t >= RESULT:
				break
	print("quadros: ", _n)
	GameManager.delete_save()
	get_tree().quit()
