extends BaseScreen
## Laboratório: a luta 3D ao vivo em cima e, embaixo, o teste do aparelho e os ajustes de luz, atleta,
## roupa e imagem. Tudo muda na hora, sem reabrir a luta. Os ajustes ficam em `LabTuning` e só valem nas
## lutas de verdade se a pessoa ligar a opção. Nada daqui muda o resultado de uma luta.

const Overlay := preload("res://scripts/lab/lab_overlay.gd")
const TABS := [["teste", "Teste"], ["luz", "Luz"], ["atleta", "Atleta"], ["roupa", "Roupa"], ["ver", "Ver"]]
const PAIRS := [["medio", "Meio-médios"], ["pesado", "Pesados"], ["mulheres", "Mulheres"]]
const STATES := [["suor", "Suor"], ["cansaco", "Cansaço"], ["sangue", "Sangue"], ["hematoma", "Hematoma"], ["inchaco", "Inchaço"]]
const BODY := [["waist", "Cintura"], ["delts", "Ombros"], ["pecs", "Peitoral"], ["lats", "Dorsais"], ["biceps", "Bíceps"],
	["forearms", "Antebraços"], ["quads", "Coxas"], ["neck_width", "Pescoço"], ["cuts", "Definição"]]
const FOLDER := "user://medidas"

## Quadros por cena e por nível no teste do aparelho.
var test_frames := 150
var level_frames := 60

var _tab := "teste"
var _bench: FightBench
var _overlay: Overlay
var _monitor: Label
var _stage_box: Control
var _playing := true
var _speed := 1.0
var _angle := "transmissao"
var _was_on := false
var _acc := 0.0
var _count := 0
var _script_ms := 0.0
var _last := {}
var _testing := false
var _rebuild: Timer


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Laboratório"
	show_nav = false
	intro_enabled = false
	fit_content = false
	_tab = String(p.get("aba", "teste"))
	LabTuning.restore()
	_was_on = LabTuning.on
	LabTuning.forget()
	LabTuning.on = true
	_last = _latest()
	_stage_box = Control.new()
	_stage_box.name = "Previa"
	_stage_box.clip_contents = true
	add_child(_stage_box)
	_bench = FightBench.new()
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_box.add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay = Overlay.new()
	_overlay.bench = _bench
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_box.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_monitor = Label.new()
	_monitor.position = Vector2(8, 6)
	_monitor.add_theme_font_size_override(&"font_size", 15)
	_monitor.add_theme_color_override(&"font_color", Color("#FFCF0D"))
	_monitor.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_monitor.add_theme_constant_override(&"outline_size", 5)
	_stage_box.add_child(_monitor)
	_rebuild = Timer.new()
	_rebuild.one_shot = true
	_rebuild.timeout.connect(_load)
	add_child(_rebuild)
	resized.connect(_layout)


func on_show() -> void:
	super.on_show()
	_layout()
	if _bench.view == null:
		_bench.scenes = ["trocacao"]
		_load.call_deferred()


func _exit_tree() -> void:
	LabTuning.on = _was_on
	LabTuning.bypass = false
	LabTuning.forget()


## Em pé, a prévia ocupa o alto. Deitado e no PC, a metade esquerda.
func _layout() -> void:
	var body := get_node("Body") as Control
	if size.x > size.y * 1.05:
		body.anchor_left = 0.5
		body.offset_top = 0.0
		_stage_box.position = Vector2.ZERO
		_stage_box.size = Vector2(size.x * 0.5, size.y)
	else:
		var h := size.y * 0.44
		body.anchor_left = 0.0
		body.offset_top = h
		_stage_box.position = Vector2.ZERO
		_stage_box.size = Vector2(size.x, h)
	body.offset_left = 0.0


var _scene := "trocacao"


func _load() -> void:
	if _testing or not is_inside_tree():
		return
	LabTuning.forget()
	_bench.mount(_scene)
	_bench.lead_in()
	_apply_view()


func _process(delta: float) -> void:
	if _testing or _bench == null or _bench.view == null:
		return
	if _playing:
		_bench.advance(minf(delta, 0.05) * _speed)
	else:
		_bench.advance(0.0)
	_place_camera()
	_acc += delta
	_count += 1
	_script_ms += (_bench._brain_us + _bench._view_us) / 1000.0
	if _acc >= 0.5:
		var rid := _bench.view._vp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var calls := 0
		var tris := 0
		for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			calls += RenderingServer.viewport_get_render_info(rid, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			tris += RenderingServer.viewport_get_render_info(rid, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
		_monitor.text = "%d FPS · %.1f ms\nscripts %.1f ms · desenho %.1f ms%s\n%d chamadas · %d mil triângulos\nvídeo %d MB · memória %d MB" % [
			roundi(_count / _acc), 1000.0 * _acc / _count, _script_ms / _count,
			RenderingServer.viewport_get_measured_render_time_cpu(rid), (" · placa %.1f ms" % gpu) if gpu > 0.0 else "", calls, tris / 1000,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576]
		_acc = 0.0
		_count = 0
		_script_ms = 0.0


func _place_camera() -> void:
	if _scene in ["rosto", "arena"] or _angle == "transmissao":
		return
	var fig: Dictionary = _bench.view._figs[0]
	var side := float(fig.rig.dir)
	var head: Vector3 = fig.frame_head
	var hip: Vector3 = fig.frame_hip
	var goal := hip.lerp(head, 0.35)
	var from: Vector3 = {"frente": Vector3(side, 0.05, 0.0), "lado": Vector3(0.0, 0.05, 1.0), "costas": Vector3(-side, 0.05, 0.25)}[_angle]
	_bench.view._cam.fov = 30.0
	_bench.view._cam.look_at_from_position(goal + from * 17.0, goal)


## Deitado, o conteúdo só tem a metade direita da tela.
func content_width() -> float:
	return super.content_width() if size.x <= size.y * 1.05 else size.x * 0.5 - UITokens.GUTTER * 2


func refresh() -> void:
	var c := reset()
	sections(TABS, _tab, func(key: String): _tab = key)
	match _tab:
		"teste": _tab_test(c)
		"luz": _tab_tuning(c, LabTuning.LIGHT, "Cada ajuste multiplica o valor original. 100% é o jogo como ele é.")
		"atleta": _tab_athlete(c)
		"roupa": _tab_tuning(c, LabTuning.CLOTH, "")
		"ver": _tab_view(c)


func _refresh_soon() -> void:
	refresh.call_deferred()


# --- Ajustes -------------------------------------------------------------------------------

func _tab_tuning(c: VBoxContainer, rows: Array, note: String) -> void:
	_tuning_bar(c)
	var card := UIKit.card()
	if note != "":
		card.add_child(UIKit.label(note, "Meta", true))
	for row: Array in rows:
		_slider(card, row[1], float(LabTuning.values.get(row[0], 1.0)), 0.0, row[5], func(v: float): LabTuning.put(row[0], v))
	c.add_child(UIKit.card_panel(card))
	_keep_card(c)


func _tuning_bar(c: VBoxContainer) -> void:
	var bar := UIKit.hbox(UITokens.S2)
	var compare := UIKit.button("Segure para ver o original", "GhostButton")
	compare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compare.button_down.connect(func(): LabTuning.bypass = true)
	compare.button_up.connect(func(): LabTuning.bypass = false)
	bar.add_child(compare)
	bar.add_child(UIKit.button("Zerar", "GhostButton", func():
		LabTuning.reset_all()
		_refresh_soon()))
	c.add_child(bar)


func _keep_card(c: VBoxContainer) -> void:
	var card := UIKit.card()
	var toggle := CheckButton.new()
	toggle.text = "Usar estes ajustes nas lutas"
	toggle.button_pressed = _was_on
	toggle.toggled.connect(func(yes: bool): _was_on = yes)
	card.add_child(toggle)
	card.add_child(UIKit.button("Salvar ajustes", "InkButton", func():
		LabTuning.on = _was_on
		var ok := LabTuning.store()
		LabTuning.on = true
		UIManager.toast("Ajustes salvos." if ok else "Não foi possível salvar.", UIColors.GREEN if ok else UIColors.RED)))
	c.add_child(UIKit.card_panel(card))


func _slider(box: Control, title: String, value: float, lo: float, hi: float, cb: Callable, unit := "%") -> void:
	var head := UIKit.hbox(8)
	var name_l := UIKit.label(title, "Muted")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var show := func(v: float) -> String: return ("%d%%" % roundi(v * 100.0)) if unit == "%" else "%+d" % roundi(v * 100.0)
	var number := UIKit.label(show.call(value), "Muted")
	head.add_child(number)
	box.add_child(head)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = value
	s.custom_minimum_size.y = 48
	s.accessibility_name = title
	s.value_changed.connect(func(v: float):
		number.text = show.call(v)
		cb.call(v))
	box.add_child(s)


func _tab_athlete(c: VBoxContainer) -> void:
	c.add_child(UIKit.segment(PAIRS, _bench.pair, func(key: String):
		_bench.pair = key
		_load()))
	_tab_tuning(c, LabTuning.SKIN, "")
	var state := UIKit.card()
	state.add_child(UIKit.label("Desgaste da luta", "H3"))
	state.add_child(UIKit.label("Só na prévia. Na luta, quem decide é o que aconteceu nela.", "Meta", true))
	for row: Array in STATES:
		_slider(state, row[1], float(_bench.condition.get(row[0], 0.0)), 0.0, 1.0, func(v: float): _bench.condition[row[0]] = v)
	state.add_child(UIKit.button("Voltar ao desgaste da luta", "GhostButton", func():
		_bench.condition = {}
		_load()
		_refresh_soon()))
	c.add_child(UIKit.card_panel(state))
	var body := UIKit.card()
	body.add_child(UIKit.label("Corpo", "H3"))
	body.add_child(UIKit.label("Só na prévia. Para mudar um atleta da carreira, use o editor dele. O corpo é refeito quando você solta a barra.", "Meta", true))
	for row: Array in BODY:
		_slider(body, row[1], float(_bench.look.get("an_" + row[0], 0.0)), -1.0, 1.0, func(v: float):
			_bench.look["an_" + row[0]] = v
			_rebuild.start(0.45), "±")
	c.add_child(UIKit.card_panel(body))


# --- Visualizar ----------------------------------------------------------------------------

func _tab_view(c: VBoxContainer) -> void:
	var card := UIKit.card()
	card.add_child(UIKit.label("Cena", "Muted"))
	var grid: Array = []
	for code: String in FightBench.CODES:
		grid.append([code, FightBench.NAMES[code], ""])
	card.add_child(UIKit.option_grid(grid, _scene, func(key: String):
		_scene = key
		_load()
		_refresh_soon()))
	if _scene not in ["rosto", "arena"]:
		card.add_child(UIKit.label("Câmera", "Muted"))
		card.add_child(UIKit.segment([["transmissao", "TV"], ["frente", "Frente"], ["lado", "Lado"], ["costas", "Costas"]], _angle, func(key: String):
			_angle = key
			_bench.view._snap = true))
	card.add_child(UIKit.label("Ritmo", "Muted"))
	card.add_child(UIKit.segment([["0", "Parado"], ["0.25", "25%"], ["0.5", "50%"], ["1", "Normal"]], str(_speed) if _playing and _speed < 1.0 else ("1" if _playing else "0"), func(key: String):
		_playing = key != "0"
		_speed = maxf(0.01, float(key))))
	c.add_child(UIKit.card_panel(card))
	var layers := UIKit.card()
	layers.add_child(_switch("Esqueleto", _overlay.bones, func(yes: bool): _overlay.bones = yes; _overlay.queue_redraw()))
	layers.add_child(_switch("Cápsulas de contato", _overlay.capsules, func(yes: bool): _overlay.capsules = yes; _overlay.queue_redraw()))
	layers.add_child(_switch("Medidas na tela", _monitor.visible, func(yes: bool): _monitor.visible = yes))
	layers.add_child(UIKit.label("Superfície", "Muted"))
	layers.add_child(UIKit.segment([["0", "Final"], [str(Viewport.DEBUG_DRAW_UNSHADED), "Sem luz"], [str(Viewport.DEBUG_DRAW_OVERDRAW), "Sobreposição"], [str(Viewport.DEBUG_DRAW_WIREFRAME), "Malha"]], str(_surface), func(key: String):
		_surface = int(key)
		# A malha de arame só existe se for pedida antes de as peças nascerem.
		RenderingServer.set_debug_generate_wireframes(_surface == Viewport.DEBUG_DRAW_WIREFRAME)
		if _surface == Viewport.DEBUG_DRAW_WIREFRAME:
			_load()
		_apply_view()))
	c.add_child(UIKit.card_panel(layers))


var _surface := 0


func _apply_view() -> void:
	_bench.view._vp.debug_draw = _surface as Viewport.DebugDraw


func _switch(title: String, value: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = title
	b.button_pressed = value
	b.toggled.connect(cb)
	return b


# --- Teste do aparelho ---------------------------------------------------------------------

func _tab_test(c: VBoxContainer) -> void:
	if not _last.is_empty():
		_result(c, _last)
	else:
		var hello := UIKit.card()
		hello.add_child(UIKit.label("Quanto este aparelho aguenta?", "H3"))
		hello.add_child(UIKit.label("O teste roda cinco cenas da luta em tela cheia e os níveis de qualidade. Leva perto de um minuto. Deixe o aparelho fora da tomada e sem o modo de economia de bateria.", "Muted", true))
		c.add_child(UIKit.card_panel(hello))
	c.add_child(UIKit.button("Medir de novo" if not _last.is_empty() else "Medir este aparelho", "PrimaryButton", _test))


func _result(c: VBoxContainer, r: Dictionary) -> void:
	var s: Dictionary = r.resumo
	var card := UIKit.card()
	var verdict := "Segura 60 quadros por segundo" if s.cumpre_60 else ("Segura 30, mas não 60" if s.cumpre_30 else "Não segura 30 quadros por segundo")
	card.add_child(UIKit.label(verdict, "H3", true))
	card.add_child(UIKit.label("%s · %s · nível %s" % [r.maquina.aparelho if r.maquina.celular else r.maquina.processador, r.maquina.video, FightBench.LEVELS[int(r.nivel)]], "Meta", true))
	for code: String in r.cenas:
		var t: Dictionary = r.cenas[code].quadro_ms
		card.add_child(UIKit.kv(r.cenas[code].nome, "%d FPS · %.1f ms (piores %.1f)" % [roundi(1000.0 / float(t.media)), t.media, t.p95],
			UIColors.GREEN if float(t.media) <= 17.2 else (UIColors.TEXT if float(t.media) <= 34.4 else UIColors.RED)))
	var g: Dictionary = r.get("gargalo", {})
	if not g.is_empty():
		card.add_child(UIKit.label("Quem segura o quadro é %s. Com metade da resolução, %.1f ms viram %.1f ms." % [
			"a placa de vídeo" if g.culpado == "placa" else "o processador", g.inteira_ms, g.metade_ms], "Muted", true))
	c.add_child(UIKit.card_panel(card))
	var lv: Dictionary = r.get("qualidade", {})
	var best := int(lv.get("para_60", -1))
	var target := 60
	if best < 0:
		best = int(lv.get("para_30", -1))
		target = 30
	if best >= 0:
		var tip := UIKit.card()
		tip.add_child(UIKit.label("O nível mais alto que segura %d quadros aqui é %s." % [target, FightBench.LEVELS[best]], "Muted", true))
		tip.add_child(UIKit.button("Usar o nível " + FightBench.LEVELS[best], "InkButton", func():
			if OS.has_feature("mobile"):
				AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
			else:
				AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
			AppSettings.fight_quality = best
			AppSettings.save_settings()
			UIManager.toast("Nível %s nas próximas lutas." % FightBench.LEVELS[best], UIColors.GREEN)
			_load()))
		c.add_child(UIKit.card_panel(tip))
	c.add_child(UIKit.button("Copiar o relatório", "InkButton", func():
		DisplayServer.clipboard_set(text_of(r))
		UIManager.toast("Relatório copiado. Cole na conversa.", UIColors.GREEN)))


## O relatório em texto, para colar numa conversa.
static func text_of(r: Dictionary) -> String:
	var m: Dictionary = r.maquina
	var out := PackedStringArray(["CagePulse %s · teste de %s" % [r.versao, r.quando],
		"%s · %s · %s · %d núcleos · %d MB · tela %s Hz" % [m.sistema, m.aparelho, m.processador, m.nucleos, m.ram_mb, m.hz],
		"Vídeo: %s · %s · nível %s" % [m.video, m.api, FightBench.LEVELS[int(r.nivel)]]])
	for code: String in r.cenas:
		var c: Dictionary = r.cenas[code]
		out.append("%s: %.1f ms, p95 %.1f, p99 %.1f · scripts %.1f + %.1f · desenho %.1f · placa %.1f · %d chamadas · %d mil tri · %dx%d · montagem %d ms" % [
			c.nome, c.quadro_ms.media, c.quadro_ms.p95, c.quadro_ms.p99, c.palco_ms.media, c.cena_ms.media, c.desenho_ms.media,
			c.placa_ms.media, c.chamadas, c.triangulos / 1000, c.resolucao[0], c.resolucao[1], c.montagem_ms])
	var g: Dictionary = r.get("gargalo", {})
	if not g.is_empty():
		out.append("Gargalo: %s (%.1f ms inteira, %.1f ms na metade da resolução)" % [g.culpado, g.inteira_ms, g.metade_ms])
	var lv: Dictionary = r.get("qualidade", {}).get("niveis", {})
	for level: Variant in lv:
		out.append("Nível %s: %.1f ms, p95 %.1f" % [FightBench.LEVELS[int(level)], lv[level].media, lv[level].p95])
	return "\n".join(out)


static func _latest() -> Dictionary:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return {}
	var files := Array(DirAccess.get_files_at(FOLDER)).filter(func(f: String) -> bool: return f.ends_with(".json"))
	files.sort()
	while not files.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join(files.pop_back())))
		if d is Dictionary and int(d.get("formato", 0)) == FightBench.FORMAT and not (d.get("resumo", {}) as Dictionary).is_empty():
			return d
	return {}


func _test() -> void:
	if _testing:
		return
	_testing = true
	_bench.clear()
	LabTuning.on = _was_on
	LabTuning.forget()
	var layer := CanvasLayer.new()
	layer.layer = 90
	get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var probe := FightBench.new()
	probe.step = 1.0 / 60.0
	probe.frames = test_frames
	layer.add_child(probe)
	probe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var foot := UIKit.vbox(8)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_left = 20
	foot.offset_right = -20
	foot.offset_bottom = -28
	layer.add_child(foot)
	var status := UIKit.colored("", Color.WHITE)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(status)
	foot.add_child(UIKit.button("Cancelar", "GhostButton", probe.cancel))
	probe.progress.connect(func(what: String, part: float): status.text = "Medindo: %s · %d%%" % [what, roundi(part * 100.0)])
	var report: Dictionary = await probe.run()
	if not report.cancelada:
		status.text = "Procurando o que segura o quadro"
		probe.unleash()
		probe.frames = level_frames
		report["gargalo"] = await probe.limiter()
		report["qualidade"] = await probe.levels()
		probe.settle()
		report.cancelada = report.gargalo.is_empty() or probe._stop
	layer.queue_free()
	_testing = false
	LabTuning.on = true
	if not report.cancelada:
		DirAccess.make_dir_recursive_absolute(FOLDER)
		var f := FileAccess.open("%s/%s.json" % [FOLDER, String(report.quando).replace(":", "-").replace(" ", "_")], FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report))
			f.close()
		_last = report
	_load()
	refresh()
