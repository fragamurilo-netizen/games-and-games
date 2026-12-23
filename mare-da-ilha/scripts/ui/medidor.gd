class_name Medidor
extends Control
## Painel da tecla F3: quadros por segundo, tempo da placa e do processador e ajuste de imagem em uso.

const JANELA := 240
var _q := PackedFloat32Array()
var _ant := 0
var _txt := PackedStringArray()
var _cd := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		visible = not visible
		_q.clear()
		_ant = 0
		_cd = 0.0


func _process(dt: float) -> void:
	if not visible:
		return
	var t := Time.get_ticks_usec()
	if _ant > 0:
		_q.append((t - _ant) / 1000.0)
		if _q.size() > JANELA:
			_q.remove_at(0)
	_ant = t
	_cd -= dt / maxf(Engine.time_scale, 0.05)
	if _cd <= 0.0 and _q.size() > 5:
		_cd = 0.4
		_txt = linhas()
		queue_redraw()


func linhas() -> PackedStringArray:
	var o := _q.duplicate()
	o.sort()
	var soma := 0.0
	for x in o:
		soma += x
	var vp := get_viewport()
	var g := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	var c := RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
	var esc := float(Perfil.d["escala"])
	var tam := vp.get_visible_rect().size if vp.get_window() == null else Vector2(vp.get_window().size)
	return PackedStringArray([
		"%d quadros por segundo" % roundi(1000.0 * o.size() / maxf(soma, 0.001)),
		("piores: %d   placa: %.1f ms   preparo: %.1f ms" % [roundi(1000.0 / maxf(o[int(o.size() * 0.99)], 0.001)), g, c]).replace(".", ","),
		"%s   %d x %d, interna %d%%" % [["Leve", "Média", "Alta", "Máxima"][clampi(int(Perfil.d["qualidade"]), 0, 3)], int(tam.x), int(tam.y), roundi(esc * 100)],
		"%s   versão %s" % [RenderingServer.get_video_adapter_name(), ProjectSettings.get_setting("application/config/version", "")]])


func _draw() -> void:
	if _txt.is_empty():
		return
	var o := Vector2(get_viewport_rect().size.x * 0.5 - 330.0, 18.0)
	Tema.caixa(self, Rect2(o, Vector2(660, 128)), Color(Tema.TINTA, 0.86), 6)
	for i in _txt.size():
		Tema.texto(self, o + Vector2(22, 34 + i * 27 + (0 if i == 0 else 4)), _txt[i], "cond_b" if i == 0 else "txt", 26 if i == 0 else 19, Tema.ESPUMA if i == 0 else Tema.CINZA)
