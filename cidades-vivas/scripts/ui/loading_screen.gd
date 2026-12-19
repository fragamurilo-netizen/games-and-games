class_name LoadingScreen
extends CanvasLayer
## Tela de carregamento da partida. O main.gd cria o game_root com `staged = true` (monta uma
## etapa por quadro) e esta tela fica por cima: nome da etapa, barra e um fundo escuro com a
## silhueta da baía. Quando a partida termina de montar, ainda espera as ruas em volta do jogador
## (células do mapa) e as famílias mais perto ficarem prontas, com um limite de tempo, e some.

signal finished

const ACCENT := Color("ff6b4a")
const TXT := Color(0.96, 0.95, 0.93)
const SETTLE_MAX_S := 4.0       ## espera no máximo isto pelas células e famílias em volta

var game: Node
var _bar: ColorRect
var _bar_bg: ColorRect
var _label: Label
var _hint: Label
var _pct: Label
var _tip: Label
var _tip_id := -1
var _displayed := -1
const TIPS := [
	"M abre o mapa. O botão direito marca a rota no GPS.",
	"J abre o celular. Veja suas missões na Agenda.",
	"F5 salva sua partida. Você também pode salvar pelo menu de pausa.",
	"Use V para alternar entre a vista isométrica e a câmera aberta."
]
var _frac := 0.0
var _shown := 0.0
var _t0 := 0
var _hidden_world: Viewport


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


## Começa a montar `g` (ainda fora da árvore) em etapas, debaixo de `parent`.
func begin(g: Node, parent: Node) -> void:
	game = g
	_t0 = Time.get_ticks_msec()
	# A tela de carga é opaca e toda em 2D. Evita desenhar ruas, sombras e
	# reflexos a cada lote enquanto o cenário ainda está sendo montado.
	if not get_viewport().disable_3d:
		_hidden_world = get_viewport()
		_hidden_world.disable_3d = true
	g.set("staged", true)
	g.connect("progress", _on_progress)
	g.connect("ready_to_play", _on_ready, CONNECT_ONE_SHOT)
	# a tela entra primeiro e desenha um quadro antes da primeira etapa
	await get_tree().process_frame
	parent.add_child(g)


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.04, 0.055)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sky := _Skyline.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)
	var f_med: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	var f_title: Font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	var mark := _mk_label("CIDADES VIVAS    /    COSTA VERDE", f_med, 27, Color("ffac94"))
	mark.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mark.position = Vector2(110, 82)
	add_child(mark)
	_tip = _mk_label("", f_med, 26, Color("d2dfed"))
	_tip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_tip.offset_left = 110
	_tip.offset_top = -76
	_tip.offset_right = 1310
	_tip.offset_bottom = -36
	add_child(_tip)
	_pct = _mk_label("0%", f_title, 58, TXT)
	_pct.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_pct.offset_left = -380
	_pct.offset_right = -110
	_pct.offset_top = -182
	_pct.offset_bottom = -110
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_pct)
	var title := _mk_label("PORTO AURORA", f_title, 64, TXT)
	title.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	title.offset_left = 110
	title.offset_top = -230
	title.offset_right = 900
	title.offset_bottom = -160
	add_child(title)
	_label = _mk_label("Preparando a partida", f_med, 28, Color(1, 1, 1, 0.8))
	_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_label.offset_left = 110
	_label.offset_top = -150
	_label.offset_right = 1000
	_label.offset_bottom = -115
	add_child(_label)
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(1, 1, 1, 0.12)
	_bar_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_bg.offset_left = 110
	_bar_bg.offset_right = -110
	_bar_bg.offset_top = -96
	_bar_bg.offset_bottom = -90
	add_child(_bar_bg)
	_bar = ColorRect.new()
	_bar.color = ACCENT
	_bar.position = Vector2.ZERO
	_bar.size = Vector2(0, 6)
	_bar_bg.add_child(_bar)
	var quality: String = TitleScreen.QUALITY.get(DB.cfg("grafico.qualidade"), "Média")
	_hint = _mk_label("Qualidade gráfica    /    " + quality, f_med, 22, Color("b4bccf"))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -500
	_hint.offset_top = -80
	_hint.offset_right = -110
	_hint.offset_bottom = -50
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_hint)


func _mk_label(text: String, f: Font, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _frac, delta * 1.5)
	if _bar_bg:
		_bar.size = Vector2(_bar_bg.size.x * _shown, 6)
	var progress := floori(_shown * 100.0)
	if progress != _displayed:
		_displayed = progress
		_pct.text = "%d%%" % progress
	var tip := int((Time.get_ticks_msec() - _t0) / 6500) % TIPS.size()
	if tip != _tip_id:
		_tip_id = tip
		_tip.text = ("Abra o menu de pausa para ver os controles, salvar e consultar o celular." if Pad.active else TIPS[tip])


func _on_progress(frac: float, label: String) -> void:
	_frac = frac * 0.9
	if label != "" and _label:
		_label.text = label + "…"


func _restore_world() -> void:
	if is_instance_valid(_hidden_world):
		_hidden_world.disable_3d = false
	_hidden_world = null


func _exit_tree() -> void:
	_restore_world()


func _on_ready() -> void:
	# a partida já existe; espera as ruas e as famílias em volta do jogador, sem travar
	_label.text = "Chegando…"
	var t := 0.0
	while t < SETTLE_MAX_S:
		var costa: Variant = game.get("costa")
		var region: Variant = game.get("region")
		var cells_left: int = costa._missing() if costa else 0
		var fam_left: int = region.near_jobs(120.0) if region else 0
		if cells_left == 0 and fam_left == 0:
			break
		_frac = 0.9 + 0.1 * clampf(t / SETTLE_MAX_S, 0.0, 1.0)
		await get_tree().process_frame
		t += get_process_delta_time()
	_frac = 1.0
	_shown = 1.0
	_restore_world()
	# Compila o primeiro quadro completo ainda sob a tela opaca.
	await get_tree().process_frame
	print("[carregamento] pronto em %d ms" % (Time.get_ticks_msec() - _t0))
	finished.emit()
	var tw := create_tween()
	for c in get_children():
		if c is CanvasItem:
			tw.parallel().tween_property(c, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)


## Silhueta da baía desenhada aqui mesmo (morros e prédios), sem imagem de fora.
class _Skyline extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var base := h * 0.72
		var sky := Color("0b1730")
		var horizon := Color("b35a55")
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, base), Vector2(0, base)]),
			PackedColorArray([sky, sky, horizon, horizon]))
		var sun := Vector2(w * 0.69, h * 0.53)
		for i in 8:
			draw_circle(sun, h * (0.19 - i * 0.016), Color(1.0, 0.75, 0.38, 0.055))
		draw_circle(sun, h * 0.064, Color("ffda9d"))
		var hills := PackedVector2Array([Vector2(0, h)])
		for i in 41:
			var x := w * i / 40.0
			var y := base - 70.0 - 60.0 * sin(i * 0.37) - 35.0 * sin(i * 1.13 + 1.0)
			hills.append(Vector2(x, y))
		hills.append(Vector2(w, h))
		draw_colored_polygon(hills, Color(0.07, 0.08, 0.1))
		var rng := RandomNumberGenerator.new()
		rng.seed = 2026
		var x := 0.0
		while x < w:
			var bw := rng.randf_range(18.0, 46.0)
			var bh := rng.randf_range(20.0, 150.0) * (1.4 if absf(x - w * 0.55) < w * 0.12 else 1.0)
			draw_rect(Rect2(x, base - bh, bw - 3.0, bh + h - base), Color(0.1, 0.11, 0.14))
			for k in int(bh / 14.0):
				if rng.randf() < 0.3:
					draw_rect(Rect2(x + 4.0 + rng.randf_range(0.0, bw - 14.0), base - bh + 6.0 + k * 14.0, 4, 5), Color(1.0, 0.8, 0.5, 0.55))
			x += bw
		draw_rect(Rect2(0, base + 30.0, w, h - base - 30.0), Color("0b111f"))
		for i in 26:
			var y := base + 34 + i * 7
			var len := rng.randf_range(34.0, 140.0)
			draw_rect(Rect2(sun.x + rng.randf_range(-45.0, 45.0) - len * 0.5, y, len, 3),
				Color(1.0, 0.58, 0.41, lerpf(0.32, 0.0, float(i) / 26.0)))
