extends Control
## Menu do VIGIADOS: tela de abertura, carregar jogo e a troca entre as telas de menu.
## Fundo transparente (o jogo mostra a casa atrás). Sinais: start(cfg), load_save(path), quit.

signal start(cfg: Dictionary)
signal load_save(path: String)
signal quit

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const Setup = preload("res://scripts/reality/ui/setup.gd")
const Options = preload("res://scripts/reality/ui/options.gd")
const Hall = preload("res://scripts/reality/ui/hall.gd")
const MODES := {"participante": "Participante", "diretor": "Diretor", "espectador": "Espectador", "sandbox": "Livre"}
const FROST := "shader_type canvas_item;\nuniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear_mipmap;\nuniform float k = 0.0;\nuniform float left = 1.0;\nvoid fragment() {\n\tvec3 c = vec3(0.0);\n\tfloat lod = 4.2 * k;\n\tvec2 px = SCREEN_PIXEL_SIZE * 9.0 * k;\n\tfor (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) c += textureLod(scr, SCREEN_UV + vec2(float(x), float(y)) * px, lod).rgb;\n\tc /= 9.0;\n\tvec3 night = vec3(0.024, 0.035, 0.09);\n\tfloat side = (1.0 - smoothstep(0.18, 0.72, UV.x)) * 0.94 + smoothstep(0.69, 1.0, UV.y) * 0.66;\n\tnight += vec3(0.0,0.06,0.082) * (1.0 - UV.y) + vec3(0.08,0.0,0.04) * UV.y;\n\tfloat gloss = 1.0 - smoothstep(0.0,0.26,abs(UV.x + UV.y*0.16 - 0.67));\n\tc *= 0.94 + 0.06 * gloss;\n\tfloat a = mix(clamp(side, 0.0, 0.94) * left, 0.84, k);\n\tCOLOR = vec4(mix(c, night, a), 1.0);\n}"


var ctx: Dictionary = {"portrait": null, "audio": null}
var screen: Control
var where := ""
var _frost: ColorRect
var _holder: Control
var _wipe: Wipe
var _busy := false
var _desc: Label
var _last := ""


func setup(c: Dictionary) -> void:
	ctx.merge(c, true)
	L.audio = ctx.get("audio")
	Options.apply(Options.load_options(), ctx, get_viewport() if is_inside_tree() else null)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	if theme == null:
		theme = K.theme()
	_frost = ColorRect.new()
	_frost.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = FROST
	_frost.material = m
	add_child(_frost)
	_holder = Control.new()
	_holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_holder)
	_wipe = Wipe.new()
	_wipe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_wipe)
	_swap("inicio")


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and not _busy and where != "inicio":
		get_viewport().set_input_as_handled()
		if screen.has_method("back"):
			screen.back()
		else:
			go("inicio")


func go(id: String) -> void:
	if _busy:
		return
	_busy = true
	L.sfx("abrir")
	var tw := create_tween()
	_wipe.show()
	tw.tween_property(_wipe, "k", 0.5, 0.24).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(_swap.bind(id))
	tw.tween_interval(0.05)
	tw.tween_property(_wipe, "k", 1.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_wipe.hide()
		_busy = false)


func _swap(id: String) -> void:
	K.clear(_holder)
	where = id
	match id:
		"nova":
			var s := Setup.new()
			s.ctx = ctx
			s.start.connect(func(cfg: Dictionary) -> void: start.emit(cfg))
			s.closed.connect(go.bind("inicio"))
			screen = s
		"opcoes":
			var o := Options.new()
			o.ctx = ctx
			o.closed.connect(go.bind("inicio"))
			screen = o
		"salao":
			var h := Hall.new()
			h.ctx = ctx
			h.closed.connect(go.bind("inicio"))
			h.wants_new.connect(go.bind("nova"))
			h.watch.connect(func(path: String) -> void: load_save.emit(path))
			h.returning.connect(func(cfg: Dictionary) -> void: start.emit(cfg))
			screen = h
		"carregar":
			screen = _load_screen()
		_:
			screen = _home()
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_holder.add_child(screen)
	create_tween().tween_method(func(v: float) -> void: (_frost.material as ShaderMaterial).set_shader_parameter("k", v), 1.0 if id == "inicio" else 0.0, 0.0 if id == "inicio" else 1.0, 0.35)
	if id == "inicio":
		_focus_home.call_deferred()


# ------------------------------------------------------------------ abertura

static func saves() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(L.DIR):
		return out
	for f: String in DirAccess.get_files_at(L.DIR):
		if f.get_extension() == "sav":
			var d: Dictionary = L.read(L.DIR + f.get_basename() + ".json", {})
			d["path"] = L.DIR + f
			d["arq"] = f.get_basename()
			d["t"] = FileAccess.get_modified_time(L.DIR + f)
			out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["t"] > b["t"])
	return out


static func resume_of(d: Dictionary) -> String:
	if d.get("fim", false):
		return "Edição encerrada no dia %d" % int(d.get("dia", 1))
	return "Dia %d, %d pessoas na casa, modo %s" % [int(d.get("dia", 1)), int(d.get("restam", 0)), str(MODES.get(d.get("modo", ""), "Espectador")).to_lower()]


func _home() -> Control:
	var root := Control.new()
	root.mouse_filter = MOUSE_FILTER_IGNORE
	var v := K.vbox(0)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var live := Live.new()
	var mark := K.hbox(16)
	mark.add_child(live)
	if preload("res://scripts/reality/pack.gd").has_hd():
		mark.add_child(K.tag("EDIÇÃO ESTÚDIO    /    0.10", K.NIGHT, 21))
	v.add_child(mark)
	v.add_child(L.gap(0, 18))
	v.add_child(L.new(202.0))
	var slogan := K.label("Ninguém se esconde de todo mundo.", 34, K.SOFT, K.HEAD)
	v.add_child(slogan)
	v.add_child(L.gap(0, 38))
	var sv := saves()
	var alive: Array = sv.filter(func(d: Dictionary) -> bool: return not d.get("fim", false))
	var items: Array = [["Nova temporada", "Escolha o seu papel, as regras e quem entra na casa.", go.bind("nova")]]
	if not alive.is_empty():
		items.push_front(["Continuar", "%s. %s." % [alive[0].get("programa", "VIGIADOS"), resume_of(alive[0])], func() -> void: load_save.emit(alive[0]["path"])])
	if not sv.is_empty():
		items.append(["Carregar", "%d temporada%s guardada%s." % [sv.size(), "s" if sv.size() > 1 else "", "s" if sv.size() > 1 else ""], go.bind("carregar")])
	items.append_array([["Carreira e Salão da Fama", "Reveja as edições encerradas ou entre de novo com o mesmo elenco.", go.bind("salao")], ["Opções", "Imagem, som, voz e texto.", go.bind("opcoes")], ["Sair", "Desligar as câmeras.", func() -> void: quit.emit()]])
	var list := K.vbox(2)
	list.name = "itens"
	var i := 0
	for it: Array in items:
		var b := Item.new(it[0], i + 1)
		b.pressed.connect(it[2])
		b.lit.connect(func() -> void: _tell(it[1]))
		list.add_child(b)
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(0.15 + i * 0.055)
		tw.tween_property(b, "modulate:a", 1.0, 0.25)
		i += 1
	v.add_child(list)
	v.add_child(L.spring())
	_desc = K.label("", 26, K.SOFT)
	v.add_child(_desc)
	root.add_child(L.margin(v, 110, 56))
	var h: Array = L.read(L.DIR + "historico.json", [])
	if not h.is_empty() and h[0].get("campeao", {}) is Dictionary and not (h[0].get("campeao", {}) as Dictionary).is_empty():
		root.add_child(_champ_card(h[0]))
	return root


func _tell(t: String) -> void:
	if _desc != null and is_instance_valid(_desc) and _desc.text != t:
		_desc.text = t
		_desc.modulate.a = 0.0
		_desc.create_tween().tween_property(_desc, "modulate:a", 1.0, 0.2)


func _focus_home() -> void:
	if screen != null and where == "inicio":
		var l := screen.find_child("itens", true, false)
		if l != null:
			(l.get_child(0) as Control).grab_focus()


func _champ_card(e: Dictionary) -> Control:
	var c: Dictionary = e["campeao"]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.box(Color(K.NIGHT, 0.88), 14, 0, K.LINE, 16))
	var h := K.hbox(18)
	p.add_child(h)
	var ph := L.Photo.new(Vector2(112, 140))
	h.add_child(ph)
	ph.ask(ctx, c)
	var v := K.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(K.label("Quem venceu a última edição" , 20, K.GOLD, K.HEAD))
	v.add_child(K.label(str(c.get("nome", "")), 38, K.WHITE, K.TITLE))
	v.add_child(K.label("%s, %s%% dos votos" % [e.get("programa", "VIGIADOS"), Hall.pct(e.get("pct", 0))], 20, K.SOFT))
	h.add_child(v)
	p.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 56)
	p.grow_horizontal = GROW_DIRECTION_BEGIN
	p.grow_vertical = GROW_DIRECTION_BEGIN
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


# ------------------------------------------------------------------ carregar

func _load_screen() -> Control:
	var v := K.vbox(24)
	v.add_child(L.header("Carregar temporada", go.bind("inicio")))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 22)
	for d: Dictionary in saves():
		g.add_child(_save_card(d))
	v.add_child(K.scroll(g))
	return L.margin(v)


func _save_card(d: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", K.box(Color(K.PANEL, 0.94), 14, 2, K.LINE, 24))
	var v := K.vbox(8)
	p.add_child(v)
	var h := K.hbox(12)
	v.add_child(h)
	h.add_child(K.label("Dia %d" % int(d.get("dia", 1)), 62, K.WHITE, K.TITLE))
	h.add_child(L.spring())
	var end: bool = d.get("fim", false)
	var tg := K.tag("Encerrada" if end else str(MODES.get(d.get("modo", ""), "Espectador")), K.GOLD if end else K.PINK, 20, K.NIGHT if end else K.WHITE)
	tg.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(tg)
	v.add_child(K.label(str(d.get("programa", d["arq"])), 30, K.CYAN, K.HEAD))
	v.add_child(K.label("Restam %d na casa" % int(d.get("restam", 0)), 22, K.WHITE))
	v.add_child(K.label("Salvo em %s, arquivo %s" % [_when(str(d.get("quando", ""))), d["arq"]], 20, K.SOFT))
	v.add_child(L.gap(0, 6))
	var b := K.hbox(12)
	v.add_child(b)
	var go_b := L.btn("Rever" if end else "Continuar", func() -> void: load_save.emit(d["path"]), 26, K.PINK)
	go_b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_child(go_b)
	var del := L.btn("Apagar", func() -> void: pass, 22)
	del.pressed.connect(func() -> void:
		if not del.has_meta("certo"):
			del.set_meta("certo", true)
			del.text = "Apagar mesmo?"
			del.add_theme_color_override("font_color", K.RED)
			return
		for x: String in [".sav", ".json"]:
			DirAccess.remove_absolute(L.DIR + d["arq"] + x)
		_swap("carregar" if not saves().is_empty() else "inicio"))
	b.add_child(del)
	return p


static func _when(s: String) -> String:
	var a := s.replace("T", " ").split(" ")
	var q := a[0].split("-")
	if q.size() < 3:
		return s
	return "%s/%s/%s%s" % [q[2], q[1], q[0], (" às " + a[1].left(5)) if a.size() > 1 else ""]


# ------------------------------------------------------------------ peças

class Live extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(170, 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0045)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(166, 0), Vector2(158, 44), Vector2(0, 44)]), Color("e0123a"))
		draw_circle(Vector2(32, 22), 9.0 + p * 5.0, Color(1, 1, 1, 0.28 * (1.0 - p)), true, -1, true)
		draw_circle(Vector2(32, 22), 8.0, Color(1, 1, 1, 0.55 + 0.45 * p), true, -1, true)
		draw_string(K.TITLE, Vector2(52, 33), "AO VIVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)


class Item extends Button:
	## Opção grande da abertura: a tarja entra por trás quando está em foco.
	signal lit
	var k := 0.0
	var txt := ""
	var number := 1
	func _init(t: String, index: int) -> void:
		number = index
		txt = t
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(518, 69)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for s: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)
		pressed.connect(func() -> void: L.sfx("clique"))
		focus_entered.connect(func() -> void:
			L.sfx("passar")
			lit.emit())

	func _process(dt: float) -> void:
		var to := 1.0 if has_focus() else 0.0
		if not is_equal_approx(k, to):
			k = lerpf(k, to, 1.0 - exp(-16.0 * dt))
			if absf(k - to) < 0.004:
				k = to
			queue_redraw()

	func _draw() -> void:
		var w := size.x * k
		if w > 6.0:
			draw_colored_polygon(PackedVector2Array([Vector2(12, 3), Vector2(w + 12, 3), Vector2(w, 65), Vector2(0, 65)]), K.PINK)
			draw_colored_polygon(PackedVector2Array([Vector2(w + 18, 3), Vector2(w + 26, 3), Vector2(w + 14, 65), Vector2(w + 6, 65)]), K.CYAN)
		draw_string(K.MONO, Vector2(18, 43), "%02d" % number, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, K.WHITE if k > 0.4 else K.CYAN)
		draw_string(K.TITLE, Vector2(66 + 13 * k, 51), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 49, K.WHITE if k > 0.4 else Color(K.WHITE, 0.86))
		if k > 0.6:
			draw_polyline(PackedVector2Array([Vector2(476, 22), Vector2(487, 34), Vector2(476, 46)]), Color(K.WHITE, k), 4.0, true)


class Wipe extends Control:
	## Vinheta de troca de tela: faixas inclinadas atravessam o quadro.
	var k := 0.0:
		set(v):
			k = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false

	func _draw() -> void:
		var s := size.y * 0.25
		var W := size.x + s * 2.0
		for b: Array in [[K.CYAN, 0.0, 0.16], [K.PINK, 0.05, 0.1], [K.NIGHT, 0.12, 0.0]]:
			var q := k * 2.0
			var a := -s + W * clampf((q - 1.0 - b[2] * 0.5) / 0.92, 0.0, 1.0)
			var e := -s + W * clampf((q - b[1]) / 0.86, 0.0, 1.0)
			if e > a:
				draw_colored_polygon(PackedVector2Array([Vector2(a + s, 0), Vector2(e + s, 0), Vector2(e, size.y), Vector2(a, size.y)]), b[0])
