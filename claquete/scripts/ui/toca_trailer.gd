class_name TocaTrailer
extends Control
## Projetor do trailer: carrega os quadros atrás da contagem de película, corta na batida, move a câmera em três
## camadas e toca a trilha. Serve em tela cheia e dentro da sala de montagem.

signal acabou
signal fechar

const VOZES := 26
const LARGURA := 1024
const OLHAR := {   ## como a cópia envelheceu em cada época
	"mudo": {"grao": 0.16, "riscos": 1.0, "pisca": 1.0, "pb": 1.0, "tinta": Vector3(1.05, 0.98, 0.84), "treme": 1.0, "vinheta": 0.85}, "classico": {"grao": 0.1, "riscos": 0.45, "pisca": 0.3, "treme": 0.4, "satura": 1.12, "vinheta": 0.6},
	"moderno": {"grao": 0.11, "riscos": 0.25, "satura": 0.92, "tinta": Vector3(1.05, 1.0, 0.9), "treme": 0.25}, "video": {"grao": 0.07, "satura": 1.08, "fulgor": 0.06}, "atual": {"grao": 0.05, "satura": 0.98, "vinheta": 0.5, "fulgor": 0.05}}
const PELICULA := """
shader_type canvas_item;
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform float t = 0.0; uniform float grao = 0.06; uniform float riscos = 0.0; uniform float pisca = 0.0;
uniform float pb = 0.0; uniform vec3 tinta = vec3(1.0); uniform float satura = 1.0; uniform float treme = 0.0; uniform float vinheta = 0.55; uniform float fulgor = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	float q = floor(t * 24.0);
	vec2 d = vec2(h(vec2(q, 1.0)) - 0.5, h(vec2(q, 2.0)) - 0.5) * treme * SCREEN_PIXEL_SIZE * 3.0;
	vec3 c = texture(tela, SCREEN_UV + d).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, satura * (1.0 - pb));
	c = mix(c, c * tinta * 1.06, step(0.01, abs(tinta.r - tinta.b)));
	c = mix(c, smoothstep(0.0, 1.0, c), 0.28);
	c += c * c * fulgor;
	vec2 u = UV - 0.5;
	c *= 1.0 - vinheta * smoothstep(0.32, 0.86, length(u * vec2(1.15, 1.0)));
	c += (h(floor(FRAGCOORD.xy / 1.6) + q * 7.0) - 0.5) * grao * (1.2 - l);
	float x = h(vec2(floor(q / 3.0), 5.0));
	c += riscos * 0.35 * smoothstep(0.0012, 0.0, abs(UV.x - x)) * step(0.45, h(vec2(q, 9.0)));
	c += riscos * step(0.9992, h(floor(UV * vec2(170.0, 95.0)) + q)) * 0.6;
	c *= 1.0 - pisca * 0.12 * h(vec2(q, 3.0));
	COLOR = vec4(c, 1.0);
}
"""

var m: Mundo
var f: Dictionary
var tr: Dictionary
var cheio := false
var t := 0.0
var tocando := false
var pronto := false
var era := "atual"
var formato := 2.2
var cortes := []
var ini := PackedFloat32Array()
var total := 0.0

var _quadro: Control
var _a: Control            ## plano que sai
var _b: Control            ## plano que entra
var _pelicula: ColorRect
var _guia: Control
var _barra: Control
var _tex := {}             ## chave -> textura ou {fundo, gente, frente}
var _pedidos := {}         ## chave -> Callable que desenha
var _tarefas := []
var _feito := {}
var _trava := Mutex.new()
var _notas := []
var _n := 0
var _vozes := []
var _projetor: AudioStreamPlayer
var _espera := 0.0
var _atual := -1
var _ruido := FastNoiseLite.new()
var _volume := 1.0


static func novo(mundo: Mundo, filme: Dictionary, trailer: Dictionary, op := {}) -> TocaTrailer:
	var x := TocaTrailer.new()
	x.m = mundo
	x.f = filme
	x.tr = trailer
	x.cheio = op.get("cheio", false)
	return x


## Abre em tela cheia por cima do jogo.
static func abre(jogo: Node, filme: Dictionary, trailer: Dictionary) -> TocaTrailer:
	var x := novo(jogo.m, filme, trailer, {"cheio": true})
	jogo.define_veloc(0)
	jogo.add_child(x)
	x.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	x.fechar.connect(x.queue_free)
	x.grab_focus()
	return x


func _ready() -> void:
	focus_mode = FOCUS_ALL
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	era = Trailer.era(m.ano())
	formato = Trailer.formato(m.ano())
	cortes = tr.cortes
	total = Trailer.duracao(cortes)
	var s := 0.0
	for c in cortes:
		ini.append(s)
		s += c.dur
	_quadro = Control.new()
	_quadro.clip_contents = true
	_quadro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_quadro)
	for i in 2:
		var q := Control.new()
		q.clip_contents = true
		q.mouse_filter = MOUSE_FILTER_IGNORE
		_quadro.add_child(q)
		if i == 0: _a = q
		else: _b = q
	_a.draw.connect(func(): _pinta(_a, _atual - 1))
	_b.draw.connect(func(): _pinta(_b, _atual))
	_guia = Control.new()
	_guia.mouse_filter = MOUSE_FILTER_IGNORE
	_guia.draw.connect(_contagem)
	_quadro.add_child(_guia)
	_pelicula = ColorRect.new()
	_pelicula.mouse_filter = MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = PELICULA
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for q in OLHAR[era]: mat.set_shader_parameter(q, OLHAR[era][q])
	if f.formato in ["pb", "mudo"]: mat.set_shader_parameter("pb", 1.0)
	_pelicula.material = mat
	_quadro.add_child(_pelicula)
	_barra = _comandos()
	add_child(_barra)
	resized.connect(_arruma)
	_arruma()
	_som()
	_prepara()


func _exit_tree() -> void:
	for x in _tarefas: WorkerThreadPool.wait_for_task_completion(x)
	_tarefas.clear()


func _arruma() -> void:
	var pe := 0.0 if cheio else 40.0
	var area := size - Vector2(0, pe)
	var w := minf(area.x, area.y * formato)
	var q := Vector2(w, w / formato).floor()
	_quadro.position = ((area - q) * 0.5).floor()
	_quadro.size = q
	for x in [_a, _b, _guia, _pelicula]:
		x.position = Vector2.ZERO
		x.size = q
	_barra.position = Vector2(0, size.y - 40)
	_barra.size = Vector2(size.x, 40)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)


# ---------------------------------------------------------------- preparação

func _cores() -> Array:
	return Quadro.cores({"genero": Trailer.genero(f, tr.promessa), "noite": true, "ext": false, "pb": f.formato in ["mudo", "pb"]})


## Um pedido por imagem diferente; quem repete usa a mesma.
func _prepara() -> void:
	var capa := Cartaz.de(m, f)
	for c in cortes:
		c = c as Dictionary
		var k := chave(c)
		if c.t == "quadro" and c.cena >= 0:
			if not _pedidos.has(k):
				var d := Quadro.dados(m, f, c.cena, {"plano": c.plano, "foco": c.foco, "semente": c.sem, "adereco": Banco.trailers.adereco.get(f.cenas[c.cena].set, "")})
				_pedidos[k] = func(): return Quadro.camadas(d, LARGURA)
		if c.t in ["cartela", "credito", "titulo", "data", "estudio"] or (c.t == "quadro" and c.txt != ""):
			var kt := chave_txt(c)
			if not _pedidos.has(kt):
				var d := {"t": c.t, "txt": c.txt, "sub": c.sub, "era": era, "genero": Trailer.genero(f, tr.promessa), "cores": _cores(), "capa": capa, "estudio": m.estudio.nome, "sobre": c.t == "quadro", "pb": f.formato in ["mudo", "pb"]}
				var fo := formato
				_pedidos[kt] = func(): return Cartela.desenha(d, LARGURA, fo)
	for n in Som.NOTAS: _pedidos["som|" + n] = func(): return Som.amostra(n)
	for k in _pedidos:
		_tarefas.append(WorkerThreadPool.add_task(func():
			var r = _pedidos[k].call()
			_trava.lock()
			_feito[k] = r
			_trava.unlock()))


func chave(c: Dictionary) -> String:
	return "q|%d|%s|%d|%d" % [c.cena, c.plano, c.foco, c.sem]


func chave_txt(c: Dictionary) -> String:
	return "t|%s|%s|%s" % [c.t, c.txt, c.sub]


func _recolhe() -> void:
	_trava.lock()
	var v := _feito
	_feito = {}
	_trava.unlock()
	for k in v:
		var r = v[k]
		if r is Dictionary:
			for q in r: r[q] = ImageTexture.create_from_image(r[q])
			_tex[k] = r
		elif r is Image: _tex[k] = ImageTexture.create_from_image(r)
		else: _tex[k] = r


func _som() -> void:
	if AudioServer.get_bus_index("Trailer") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Trailer")
		var ec := AudioEffectReverb.new()
		ec.room_size = 0.72
		ec.wet = 0.2
		ec.damping = 0.5
		AudioServer.add_bus_effect(i, ec)
		AudioServer.add_bus_effect(i, AudioEffectHardLimiter.new())
	for i in VOZES:
		var p := AudioStreamPlayer.new()
		p.bus = "Trailer"
		add_child(p)
		_vozes.append(p)
	_projetor = AudioStreamPlayer.new()
	_projetor.bus = "Trailer"
	add_child(_projetor)
	_notas = Som.partitura(cortes, Trailer.musica(f, tr), era)


func _nota(q: Array) -> void:
	var a: AudioStream = _tex.get("som|" + q[1])
	if a == null: return
	var v: AudioStreamPlayer = _vozes[0]
	for x in _vozes:
		if not x.playing:
			v = x
			break
		if x.get_playback_position() / maxf(x.stream.get_length(), 0.01) > v.get_playback_position() / maxf(v.stream.get_length(), 0.01) if v.stream else false: v = x
	v.stream = a
	v.pitch_scale = clampf(pow(2.0, float(q[2]) / 12.0), 0.1, 4.0)
	v.volume_db = linear_to_db(maxf(0.001, float(q[3]) * 0.55 * _volume))
	v.play()


# ---------------------------------------------------------------- andamento

func toca() -> void:
	if t >= total: volta(0.0)
	tocando = true


func pausa() -> void:
	tocando = false
	for v in _vozes: v.stop()


func volta(para: float) -> void:
	t = clampf(para, 0.0, total)
	_n = 0
	while _n < _notas.size() and _notas[_n][0] < t - 0.001: _n += 1
	for v in _vozes: v.stop()
	_atual = -1


func _process(dt: float) -> void:
	_recolhe()
	if not pronto:
		_espera += dt
		_guia.queue_redraw()
		if _tex.size() < _pedidos.size() or _espera < 2.0: return
		pronto = true
		_guia.visible = false
		if era in ["mudo", "classico"]:
			_projetor.stream = _tex["som|projetor"]
			_projetor.volume_db = linear_to_db(0.10 if era == "mudo" else 0.035)
			_projetor.play()
		volta(t)
		tocando = true
		return
	if tocando:
		t += minf(dt, 0.1)
		while _n < _notas.size() and _notas[_n][0] <= t:
			if _notas[_n][0] > t - 0.25: _nota(_notas[_n])
			_n += 1
		if t >= total:
			t = total
			tocando = false
			_projetor.stop()
			acabou.emit()
	var k := 0
	while k < cortes.size() - 1 and ini[k + 1] <= t: k += 1
	_atual = k
	_transita()
	(_pelicula.material as ShaderMaterial).set_shader_parameter("t", t)
	_a.queue_redraw()
	_b.queue_redraw()
	if _barra.visible: _barra.get_node("linha").queue_redraw()


## Como o plano novo toma o lugar do velho.
func _transita() -> void:
	var c: Dictionary = cortes[_atual]
	var s := t - ini[_atual]
	var q := _quadro.size
	_b.modulate = Color.WHITE
	_b.position = Vector2.ZERO
	_b.size = q
	_a.visible = false
	match c.trans:
		"fade":
			if s < 0.4 and _atual > 0:
				_a.visible = true
				_b.modulate.a = s / 0.4
		"cortina":
			if s < 0.45 and _atual > 0:
				_a.visible = true
				_b.size.x = q.x * smoothstep(0.0, 1.0, s / 0.45)


func _pinta(no: Control, k: int) -> void:
	if k < 0 or not pronto: return
	var c: Dictionary = cortes[k]
	var q := _quadro.size
	var s := clampf(t - ini[k], 0.0, c.dur + 0.45)
	var u := clampf(s / maxf(c.dur, 0.01), 0.0, 1.1)
	no.draw_rect(Rect2(Vector2.ZERO, q), Color.BLACK)
	if c.t == "quadro" and c.cena >= 0:
		var x = _tex.get(chave(c))
		if x: for z in [["fundo", 0.55], ["gente", 1.0], ["frente", 2.1]]: _camada(no, x[z[0]], c, s, u, z[1], q)
		if c.txt != "":
			var l: Texture2D = _tex.get(chave_txt(c))
			if l:
				var e := 1.0 + 0.7 * pow(1.0 - clampf(s / 0.22, 0.0, 1.0), 2.0)
				no.draw_texture_rect(l, _meio(q, e), false, Color(1, 1, 1, clampf(s / 0.12, 0, 1)))
	elif c.t != "preto":
		var l: Texture2D = _tex.get(chave_txt(c))
		if l:
			var some := clampf((c.dur - s) / 0.25, 0.0, 1.0) if era != "mudo" and c.t != "titulo" else 1.0
			match c.t:
				"estudio": no.draw_texture_rect(l, _meio(q, 1.0 + 0.06 * u), false, Color(1, 1, 1, clampf(s / 0.8, 0, 1) * some))
				"titulo":
					var soco := 1.0 + (0.5 * pow(1.0 - clampf(s / 0.18, 0.0, 1.0), 2.0) if era in ["atual", "video", "moderno"] else 0.0)
					no.draw_texture_rect(l, _meio(q, soco * (0.94 + 0.09 * u)), false, Color(1, 1, 1, clampf(s / 0.1, 0, 1)))
					if era in ["atual", "video"]: no.draw_rect(Rect2(Vector2.ZERO, q), Color(1, 1, 1, 0.75 * pow(1.0 - clampf(s / 0.3, 0.0, 1.0), 2.0)))
				_: no.draw_texture_rect(l, _meio(q, (0.96 + 0.07 * u) if era != "mudo" else 1.0), false, Color(1, 1, 1, clampf(s / (0.35 if era != "atual" else 0.18), 0, 1) * some))
	match c.trans:
		"flash": if s < 0.22: no.draw_rect(Rect2(Vector2.ZERO, q), Color(1, 1, 1, 0.85 * (1.0 - s / 0.22)))
		"preto": if s < 0.3: no.draw_rect(Rect2(Vector2.ZERO, q), Color(0, 0, 0, 1.0 - s / 0.3))
		"iris":
			var fecha := clampf((c.dur - s) / 0.45, 0.0, 1.0)
			var raio := q.length() * 0.55 * minf(smoothstep(0.0, 0.55, s) * 1.02, fecha)
			if raio < q.length() * 0.54: _iris(no, q, raio)


func _meio(q: Vector2, e: float) -> Rect2:
	return Rect2(q * 0.5 - q * e * 0.5, q * e)


static func _suaviza(u: float) -> float:
	return u * u * (3.0 - 2.0 * u) * 0.55 + u * 0.45


func _camada(no: Control, tx: Texture2D, c: Dictionary, s: float, u: float, fundo: float, q: Vector2) -> void:
	var k := _suaviza(clampf(u, 0.0, 1.1))
	var z := 1.05
	var d := Vector2.ZERO
	var anda := clampf(c.dur / 3.0, 0.35, 1.0)
	match c.mov:
		"aprox": z = 1.04 + 0.13 * k * anda * fundo
		"afasta": z = 1.04 + 0.13 * (1.0 - k * anda) * fundo
		"dir": d.x = (0.5 - k) * 0.07 * fundo * anda
		"esq": d.x = (k - 0.5) * 0.07 * fundo * anda
		"sobe": d.y = (k - 0.5) * 0.07 * fundo * anda
		"desce": d.y = (0.5 - k) * 0.07 * fundo * anda
		"treme":
			z = 1.09 + 0.05 * k * fundo
			d = Vector2(_ruido.get_noise_2d(s * 420.0, 3.0), _ruido.get_noise_2d(7.0, s * 420.0)) * 0.028 * (0.6 + 0.4 * fundo)
	if c.mov in ["dir", "esq", "sobe", "desce"]: z = 1.03 + 0.1 * fundo
	# o quadro é 16:9 e cobre a tela inteira, seja ela larga ou quadrada
	var base := maxf(q.x, q.y * 16.0 / 9.0)
	var tam := Vector2(base, base * 9.0 / 16.0) * z
	no.draw_texture_rect(tx, Rect2(q * 0.5 - tam * 0.5 + d * base, tam), false)


func _iris(no: Control, q: Vector2, raio: float) -> void:
	var o := q * 0.5
	var fora := q.length()
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		no.draw_colored_polygon(PackedVector2Array([o + Vector2.from_angle(a) * raio, o + Vector2.from_angle(b) * raio, o + Vector2.from_angle(b) * fora, o + Vector2.from_angle(a) * fora]), Color.BLACK)


## Contagem de película enquanto os quadros são revelados.
func _contagem() -> void:
	var q := _guia.size
	var o := q * 0.5
	var r := q.y * 0.36
	_guia.draw_rect(Rect2(Vector2.ZERO, q), Color("b9b4a6"))
	var volta_ := fmod(_espera, 1.0)
	var p := PackedVector2Array([o])
	for i in 41: p.append(o + Vector2.from_angle(-PI / 2 + TAU * volta_ * i / 40.0) * q.length())
	if volta_ > 0.02: _guia.draw_colored_polygon(p, Color("8d897d"))
	_guia.draw_line(Vector2(0, o.y), Vector2(q.x, o.y), Color("2a2824"), 2.0)
	_guia.draw_line(Vector2(o.x, 0), Vector2(o.x, q.y), Color("2a2824"), 2.0)
	for k in [1.0, 0.88]: _guia.draw_arc(o, r * k, 0, TAU, 64, Color("f4f1e6"), 5.0, true)
	var falta := 1.0 - float(_tex.size()) / maxf(_pedidos.size(), 1.0)
	var n := clampi(int(ceil(falta * 5.0)), 1, 5)
	var tam := int(r * 1.25)
	var ft := Letras.fonte("LeagueGothic")
	var larg := ft.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_guia.draw_string(ft, o + Vector2(-larg * 0.5, tam * 0.37), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("1c1a17"))


# ---------------------------------------------------------------- comandos

func _comandos() -> Control:
	var linha := Control.new()
	linha.name = "linha"
	linha.custom_minimum_size = Vector2(100, 24)
	Ui.cresce(linha)
	linha.size_flags_vertical = SIZE_SHRINK_CENTER
	linha.draw.connect(func():
		var w := linha.size.x
		var y := 12.0
		linha.draw_rect(Rect2(0, y - 3, w, 6), Color(1, 1, 1, 0.16))
		linha.draw_rect(Rect2(0, y - 3, w * t / maxf(total, 0.01), 6), Ui.AMARELO)
		for i in range(1, cortes.size()): linha.draw_rect(Rect2(w * ini[i] / total, y - 5, 1, 10), Color(0, 0, 0, 0.7) if ini[i] < t else Color(1, 1, 1, 0.35))
		linha.draw_circle(Vector2(w * t / maxf(total, 0.01), y), 7, Color.WHITE, true, -1, true))
	linha.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT): volta(total * clampf(e.position.x / linha.size.x, 0, 1)))
	var l := Ui.linha([Ui.bot_ic("play", func(): pausa() if tocando else toca(), "Tocar e parar"), Ui.bot_ic("repetir", func(): volta(0.0); toca(), "Do começo"), linha], 8)
	var som := HSlider.new()
	som.min_value = 0.0
	som.max_value = 1.0
	som.step = 0.05
	som.value = _volume
	som.custom_minimum_size.x = 90
	som.size_flags_vertical = SIZE_SHRINK_CENTER
	som.tooltip_text = "Volume"
	som.value_changed.connect(func(v): _volume = v)
	l.add_child(som)
	if cheio: l.add_child(Ui.bot("Fechar", func(): fechar.emit()))
	return Ui.margem(l, 12, 2, 12, 4)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and pronto: pausa() if tocando else toca()


func _unhandled_key_input(e: InputEvent) -> void:
	if not cheio or not e.is_pressed(): return
	if e.keycode == KEY_ESCAPE: fechar.emit()
	elif e.keycode == KEY_SPACE and pronto: pausa() if tocando else toca()
	get_viewport().set_input_as_handled()
