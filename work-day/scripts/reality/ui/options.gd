extends Control
## Opções: imagem, som, fala e a reescrita opcional por IA local. Guarda em user://vigiados/opcoes.json.

signal closed

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const LLM = preload("res://scripts/reality/talk/llm.gd")
const Pack = preload("res://scripts/reality/pack.gd")
const DEFAULTS := {"mix": "tv", "cinema": true, "volumes": {"geral": 0.9, "musica": 0.6, "ambiente": 0.7, "efeitos": 0.8, "vozes": 0.9, "interface": 0.6}, "tela_cheia": false, "tts": false, "legendas": true, "texto_vel": 1.0,
	"video": {"limite": 0.0, "dinamica": false},
	"ia": {"inclusa": false, "ligada": false, "url": "http://127.0.0.1:11434/v1/chat/completions", "modelo": "llama3.2"}}
const PERF := "res://scripts/reality/ui/desempenho.gd"      # carregado na hora: ele também usa este arquivo
const SOBRE := {"baixa": "Para placa integrada e notebook simples. A cena é desenhada menor e ampliada.",
	"media": "Para placa de entrada. Sombra e grama mais curtas.",
	"alta": "Recomendado. Reflexos, luz indireta e sombra das luminárias.",
	"ultra": "Para placa dedicada forte. Raios de luz, sombras finas e mais detalhe ao longe.",
	"cinema": "Para fotos e placas de ponta. Tudo no máximo e a cena desenhada maior que a tela."}
const VOL := {"geral": "Geral", "musica": "Música", "ambiente": "Ambiente", "efeitos": "Efeitos", "vozes": "Vozes", "interface": "Menus"}

var ctx: Dictionary = {}
var o: Dictionary


static func load_options() -> Dictionary:
	var d := DEFAULTS.duplicate(true)
	_merge(d, L.read(L.DIR + "opcoes.json", {}))
	return d


static func _merge(d: Dictionary, s: Dictionary) -> void:
	for k: String in d:
		if not s.has(k):
			continue
		if d[k] is Dictionary and s[k] is Dictionary:
			_merge(d[k], s[k])
		elif typeof(d[k]) == typeof(s[k]):
			d[k] = s[k]


static func apply(opt: Dictionary, c: Dictionary, _vp: Viewport = null) -> void:
	var a: Variant = c.get("audio")
	if a != null and is_instance_valid(a):
		for b: String in opt["volumes"]:
			a.set_volume(b, float(opt["volumes"][b]))
		if a.has_method("set_profile"): a.set_profile(opt.get("mix", "tv"))
		if "tts" in a:
			a.tts = opt["tts"]
	if DisplayServer.get_name() != "headless":
		load(PERF).limitar(opt["video"]["limite"])
		var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if full != bool(opt["tela_cheia"]):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if opt["tela_cheia"] else DisplayServer.WINDOW_MODE_WINDOWED)


func _commit() -> void:
	L.write(L.DIR + "opcoes.json", o)
	apply(o, ctx)


func back() -> void:
	closed.emit()


func _init() -> void:
	o = load_options()
	mouse_filter = MOUSE_FILTER_IGNORE
	var v := K.vbox(26)
	v.add_child(L.header("Opções", back))
	var h := K.hbox(30)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var a := _block(h, "Imagem")
	a.add_child(K.label("Qualidade", 24, K.WHITE, K.HEAD))
	var lv: Array = GraphicsQuality.ORDER.filter(func(x: String) -> bool: return GraphicsQuality.levels().has(x)).map(func(x: String) -> Array: return [x, GraphicsQuality.label(x)])
	var about := K.label(SOBRE.get(GraphicsQuality.current_id(), ""), 21, K.SOFT, K.BODY, true)
	about.custom_minimum_size.y = 62
	a.add_child(L.seg(lv, GraphicsQuality.current_id(), func(x: String) -> void:
		about.text = SOBRE.get(x, "")
		GraphicsQuality.set_level(x)
		load(PERF).aplicar(get_viewport(), _house()), 24, 2))
	a.add_child(about)
	a.add_child(K.label("Limite de quadros por segundo", 24, K.WHITE, K.HEAD))
	a.add_child(L.seg([[0.0, "Livre"], [30.0, "30"], [60.0, "60"], [120.0, "120"]], float(o["video"]["limite"]), func(x: float) -> void:
		o["video"]["limite"] = x
		_commit(), 22))
	_switch(a, "Resolução automática", "Desenha a cena menor quando a placa não dá conta.", o["video"]["dinamica"], func(x: bool) -> void: o["video"]["dinamica"] = x)
	a.add_child(K.label("Durante a temporada, F3 mostra o medidor e F9 testa os cinco níveis em 1 minuto.", 21, K.SOFT, K.BODY, true))
	a.add_child(L.gap(0, 4))
	_switch(a, "Tela cheia", "", o["tela_cheia"], func(x: bool) -> void: o["tela_cheia"] = x)
	_switch(a, "Cenas em 3D", "Estreia, liderança, saída e final.", o.cinema, func(x: bool) -> void: o.cinema = x)
	var s := _block(h, "Som")
	s.add_child(K.label("Mixagem", 24, K.WHITE, K.HEAD))
	s.add_child(L.seg([["tv", "TV"], ["cinema", "Cinema"], ["noite", "Noturno"]], o.mix, func(x: String) -> void:
		o.mix = x
		_commit(), 23))
	for k: String in VOL:
		var row := L.slider(VOL[k], float(o["volumes"][k]), 0.0, 1.0, func(x: float) -> void:
			o["volumes"][k] = x
			_commit(), func(x: float) -> String: return "%d%%" % roundi(x * 100.0), 0.05, 130)
		row.custom_minimum_size.y = 52
		s.add_child(row)
		if k in ["efeitos", "interface"]:
			(row.get_node("s") as HSlider).drag_ended.connect(func(_c: bool) -> void: L.sfx("ponto" if k == "interface" else "aplauso"))
	var t := _block(h, "Fala e texto")
	_switch(t, "Legendas", "Mostra o que cada um diz.", o["legendas"], func(x: bool) -> void: o["legendas"] = x)
	_switch(t, "Vozes do Windows", "Lê as falas em voz alta com as vozes instaladas.", o["tts"], func(x: bool) -> void: o["tts"] = x)
	t.add_child(K.label("Velocidade do texto", 24, K.WHITE, K.HEAD))
	t.add_child(L.seg([[0.6, "Calma"], [1.0, "Normal"], [1.6, "Rápida"]], float(o["texto_vel"]), func(x: float) -> void:
		o["texto_vel"] = x
		_commit(), 24))
	t.add_child(L.gap(0, 10))
	var box := K.vbox(10)
	var available := Pack.has_model()
	var choices := [[0, "Do jogo"], [1, "Servidor local"]]
	if available: choices.insert(1, [2, "Qwen 7B"])
	var current := 0
	if o.ia.ligada:
		current = (2 if available else 0) if o.ia.inclusa else 1
	t.add_child(K.label("Diálogos e episódios", 24, K.WHITE, K.HEAD))
	t.add_child(L.seg(choices, current, func(x: int) -> void:
		o.ia.ligada = x > 0
		o.ia.inclusa = x == 2
		box.visible = x == 1
		_commit(), 21))
	if available:
		t.add_child(K.label("Qwen roda offline ao entrar na casa. Recomendamos 16 GB de RAM. A IA pode errar.", 20, K.SOFT, K.BODY, true))
	box.visible = current == 1
	t.add_child(box)
	var warn := K.label("", 20, K.RED, K.BODY, true)
	box.add_child(L.edit(o["ia"]["url"], func(x: String) -> void:
		var ok := LLM.is_local(x)
		warn.text = "" if ok else "Só vale endereço da própria máquina: http://localhost ou http://127.0.0.1"
		if ok:
			o["ia"]["url"] = x
			_commit(), 20, "http://localhost:11434/v1/chat/completions"))
	box.add_child(L.edit(o["ia"]["modelo"], func(x: String) -> void:
		o["ia"]["modelo"] = x
		_commit(), 20, "Nome do modelo"))
	box.add_child(warn)
	add_child(L.margin(v))


## A casa que aparece atrás do menu, para o nível valer nela na hora.
func _house() -> Node:
	if ctx.get("house") != null:
		return ctx["house"]
	var n: Node = self
	while n != null:
		if "house" in n:
			return n.house
		n = n.get_parent()
	return null


func _block(h: Control, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_SHRINK_BEGIN
	p.custom_minimum_size = Vector2(560, 720)
	p.add_theme_stylebox_override("panel", K.box(Color(K.PANEL, 0.93), 16, 0, K.LINE, 30))
	var v := K.vbox(14)
	p.add_child(v)
	v.add_child(K.label(title, 46, K.WHITE, K.TITLE))
	h.add_child(p)
	return v


func _switch(v: Control, name_: String, help: String, on: bool, cb: Callable) -> void:
	var h := K.hbox(18)
	var t := K.vbox(0)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.add_child(K.label(name_, 26, K.WHITE, K.HEAD))
	if help != "":
		t.add_child(K.label(help, 21, K.SOFT, K.BODY, true))
	h.add_child(t)
	h.add_child(L.sw(on, func(x: bool) -> void:
		cb.call(x)
		_commit()))
	v.add_child(h)
	v.add_child(L.gap(0, 4))


func _ready() -> void:
	(find_children("*", "Button", true, false)[0] as Control).grab_focus()
