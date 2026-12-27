extends Control
## Anfitrião dos minigames das provas: palco, contagem, relógio, placar, partículas, tremor e resultado.
## A lógica de cada jogo fica nos mg_*.gd (ver mg_base.gd). Desenho em tela virtual de 1280x720.
##   var m = preload("res://scripts/reality/trials/minigame.gd").new(); add_child(m)
##   m.finished.connect(func(nota): ...); m.start(prova, 0.5, habilidade_do_personagem)

signal finished(score: float)
signal sfx(id: String)

const Base := preload("res://scripts/reality/trials/mg_base.gd")
const GAMES := {
	"slalom": preload("res://scripts/reality/trials/mg_slalom.gd"),
	"rede": preload("res://scripts/reality/trials/mg_rede.gd"),
	"equilibrio": preload("res://scripts/reality/trials/mg_equilibrio.gd"),
	"barra": preload("res://scripts/reality/trials/mg_barra.gd"),
	"sequencia": preload("res://scripts/reality/trials/mg_sequencia.gd"),
	"pares": preload("res://scripts/reality/trials/mg_pares.gd"),
	"ritmo": preload("res://scripts/reality/trials/mg_ritmo.gd"),
	"labirinto": preload("res://scripts/reality/trials/mg_labirinto.gd"),
	"empilhar": preload("res://scripts/reality/trials/mg_empilhar.gd"),
	"soma": preload("res://scripts/reality/trials/mg_soma.gd"),
	"reflexo": preload("res://scripts/reality/trials/mg_reflexo.gd"),
	"pontaria": preload("res://scripts/reality/trials/mg_pontaria.gd"),
	"caixas": preload("res://scripts/reality/trials/mg_caixas.gd"),
	"cabo": preload("res://scripts/reality/trials/mg_cabo.gd"),
}
const VW := 1280.0
const VH := 720.0
const NIGHT := Color("0b1026")
const PANEL := Color("161d40")
const LINE := Color("2c3670")
const MAG := Color("ff2e7e")
const CYAN := Color("19e3ff")
const YEL := Color("ffc93c")
const GREEN := Color("3df08f")
const WHITE := Color("f4f6ff")
const DIM := Color("9aa5d6")

const KEYS := {
	KEY_LEFT: "esq", KEY_A: "esq", KEY_RIGHT: "dir", KEY_D: "dir", KEY_UP: "cima", KEY_W: "cima", KEY_DOWN: "baixo",
	KEY_S: "baixo", KEY_SPACE: "acao", KEY_ENTER: "ok", KEY_KP_ENTER: "ok", KEY_F: "f", KEY_J: "j", KEY_K: "k",
	KEY_1: "1", KEY_2: "2", KEY_3: "3", KEY_4: "4", KEY_5: "5", KEY_6: "6", KEY_7: "7", KEY_8: "8", KEY_9: "9",
	KEY_KP_1: "1", KEY_KP_2: "2", KEY_KP_3: "3", KEY_KP_4: "4", KEY_KP_5: "5", KEY_KP_6: "6", KEY_KP_7: "7", KEY_KP_8: "8", KEY_KP_9: "9",
}

var game: Base
var def := {}
var phase := ""            # contagem, jogo, fim
var clock := 0.0           # tempo dentro da fase
var life := 0.0            # tempo total, para animação
var mouse := Vector2(VW, VH) * 0.5
var held := {}
var result := -1.0
var bot_p := -1.0          # >= 0: piloto automático joga com essa perícia (testes e fotos)
var auto_close := true     # fecha sozinho depois do resultado
var bot_seed := 0

var f_title: Font
var f_bold: Font
var f_body: Font
var glow: Texture2D
var xf := Transform2D.IDENTITY
var over := 1.0

var _parts: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _shake := 0.0
var _flash := 0.0
var _flash_c := WHITE
var _count := -1
var _boxes := {}
var _sent := false
var _stars := PackedVector3Array()


func _init() -> void:
	f_title = load("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
	f_bold = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	f_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	glow = gt
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 46:
		_stars.append(Vector3(r.randf(), r.randf(), r.randf()))


static func ids() -> Array:
	return GAMES.keys()


func start(d: Dictionary, dificuldade := 0.5, bonus := 0.5) -> void:
	def = d
	var id := str(d.get("minigame", "equilibrio"))
	if not GAMES.has(id):
		push_warning("minigame desconhecido: " + id)
		id = "equilibrio"
	game = GAMES[id].new()
	game.h = self
	game.rng.seed = bot_seed if bot_seed else randi()
	game.dif = clampf(dificuldade, 0.0, 1.0)
	game.bonus = clampf(bonus, 0.0, 1.0)
	# A habilidade do personagem alivia um pouco: no máximo 0,2 de dificuldade para cima ou para baixo.
	game.d = clampf(game.dif - (game.bonus - 0.5) * 0.4, 0.0, 1.0)
	game.setup()
	phase = "contagem"
	clock = 0.0
	result = -1.0
	_count = -1
	_sent = false
	_parts.clear()
	_pops.clear()
	held.clear()
	if is_inside_tree():
		grab_focus()
		snd("prova_abre")
	queue_redraw()


## Encerra na hora com a nota obtida até aqui (o integrador usa se o jogador fechar a prova).
func abort() -> void:
	if phase in ["contagem", "jogo"]:
		_finish()
		clock = 9.0


## Roda o jogo inteiro sem tela com o piloto automático e devolve a nota. Só para testes.
func auto_run(d: Dictionary, dificuldade: float, bonus: float, p: float, semente: int) -> float:
	bot_seed = semente
	start(d, dificuldade, bonus)
	bot_p = p
	phase = "jogo"
	clock = 0.0
	var guard := 0
	while phase == "jogo" and guard < 60 * 180:
		step(1.0 / 60.0)
		guard += 1
	return result


func _process(dt: float) -> void:
	if phase == "":
		return
	step(minf(dt, 0.05))
	queue_redraw()


func step(dt: float) -> void:
	life += dt
	clock += dt
	_shake = maxf(0.0, _shake - dt * 2.6)
	_flash = maxf(0.0, _flash - dt * 3.0)
	_fx(dt)
	match phase:
		"contagem":
			var c := int(clock / 0.8)
			if c != _count:
				_count = c
				snd("contagem" if c < 4 else "contagem_ja")
			if clock >= 4.0 * 0.8:
				phase = "jogo"
				clock = 0.0
				flash(WHITE, 0.35)
		"jogo":
			if bot_p >= 0.0:
				game.bot(bot_p, dt)
			game.t = clock
			game.tick(dt)
			if game.done or clock >= game.time_total:
				_finish()
		"fim":
			if auto_close and clock > 2.8 and not _sent:
				_sent = true
				finished.emit(result)


func _finish() -> void:
	if phase == "fim":
		return
	result = clampf(game.score(), 0.0, 1.0)
	phase = "fim"
	clock = 0.0
	held.clear()
	snd("prova_boa" if result >= 0.5 else "prova_fraca")
	if result >= 0.5:
		for i in 60:
			burst(Vector2(randf_range(200, 1080), randf_range(100, 300)), 1, [MAG, CYAN, YEL, GREEN][i % 4], 220.0, 1.6)


func snd(id: String) -> void:
	sfx.emit(id)
	if is_inside_tree():
		get_tree().call_group("reality_audio", "play", id)


func press(k: String) -> void:
	if held.get(k, false):
		return
	held[k] = true
	if phase == "jogo":
		game.key(k, true)


func release(k: String) -> void:
	if held.get(k, false):
		held[k] = false
		if phase == "jogo":
			game.key(k, false)


func tap(k: String) -> void:
	press(k)
	release(k)


func click(pos: Vector2) -> void:
	mouse = pos
	if phase == "jogo":
		game.click(pos, true)


func _input(ev: InputEvent) -> void:
	if phase == "" or not is_visible_in_tree() or bot_p >= 0.0:
		return
	if ev is InputEventMouseMotion:
		mouse = xf.affine_inverse() * get_local_mouse_position()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		mouse = xf.affine_inverse() * get_local_mouse_position()
		held["botao"] = ev.pressed
		if phase == "jogo":
			game.click(mouse, ev.pressed)
		elif phase == "fim" and ev.pressed and clock > 0.9:
			clock = 9.0
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and not ev.echo:
		var code: int = ev.physical_keycode if ev.physical_keycode else ev.keycode
		var k := str(KEYS.get(code, KEYS.get(ev.keycode, "")))
		if k == "":
			return
		if ev.pressed:
			if phase == "fim" and clock > 0.9 and k in ["acao", "ok"]:
				clock = 9.0
			press(k)
		else:
			release(k)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		for k: String in held.keys():
			release(k)


# --- efeitos ---------------------------------------------------------------

func shake(a: float) -> void:
	_shake = maxf(_shake, a)


func flash(c: Color, a := 0.4) -> void:
	_flash = a
	_flash_c = c


func burst(p: Vector2, n: int, c: Color, speed := 260.0, dur := 0.7, grav := 520.0) -> void:
	if not is_inside_tree():
		return
	for i in n:
		if _parts.size() > 320:
			return
		var a := randf() * TAU
		_parts.append({"p": p, "v": Vector2(cos(a), sin(a)) * speed * randf_range(0.3, 1.0) + Vector2(0, -speed * 0.3),
			"c": c, "s": randf_range(3.0, 8.0), "l": dur * randf_range(0.6, 1.0), "t": 0.0, "g": grav, "r": randf() * TAU})


func pop(p: Vector2, s: String, c: Color, size := 34) -> void:
	if is_inside_tree():
		_pops.append({"p": p, "s": s, "c": c, "t": 0.0, "z": size})


func _fx(dt: float) -> void:
	for i in range(_parts.size() - 1, -1, -1):
		var q := _parts[i]
		q.t += dt
		if q.t >= q.l:
			_parts.remove_at(i)
			continue
		q.v.y += q.g * dt
		q.p += q.v * dt
		q.r += dt * 6.0
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i].t += dt
		if _pops[i].t > 0.9:
			_pops.remove_at(i)


# --- pincéis ---------------------------------------------------------------

## Texto. al: -1 esquerda, 0 centro, 1 direita (em relação a p). style: "t" título, "n" número, "c" corpo.
func txt(s: String, p: Vector2, size: int, c := WHITE, al := 0, style := "n") -> void:
	var f: Font = f_title if style == "t" else (f_body if style == "c" else f_bold)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := p.x - (w * 0.5 if al == 0 else (w if al > 0 else 0.0))
	draw_string(f, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c, 3, 0, 0, over)


func txt_w(s: String, size: int, style := "n") -> float:
	var f: Font = f_title if style == "t" else (f_body if style == "c" else f_bold)
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func rbox(r: Rect2, c: Color, rad := 14, bw := 0, bc := LINE) -> void:
	var key := [c.to_rgba32(), rad, bw, bc.to_rgba32()]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		if _boxes.size() > 400:
			_boxes.clear()
		sb = StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(rad)
		sb.set_border_width_all(bw)
		sb.border_color = bc
		sb.corner_detail = 10
		_boxes[key] = sb
	draw_style_box(sb, r)


func light(p: Vector2, radius: float, c: Color) -> void:
	draw_texture_rect(glow, Rect2(p - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, c)


func disc(p: Vector2, r: float, c: Color) -> void:
	draw_circle(p, r, c, true, -1.0, true)


func ring(p: Vector2, r: float, c: Color, w := 3.0) -> void:
	draw_arc(p, r, 0, TAU, 64, c, w, true)


func limb(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	draw_line(a, b, c, w, true)
	disc(a, w * 0.5, c)
	disc(b, w * 0.5, c)


func reset_xf() -> void:
	draw_set_transform_matrix(xf)


## Aplica um deslocamento e giro na tela virtual (desfaça com reset_xf).
func push_xf(p: Vector2, rot := 0.0, sc := Vector2.ONE) -> void:
	draw_set_transform_matrix(xf * Transform2D(rot, sc, 0.0, p))


# --- desenho ---------------------------------------------------------------

func _draw() -> void:
	if phase == "" or game == null:
		return
	var s := minf(size.x / VW, size.y / VH)
	var sh := Vector2(sin(life * 71.0), cos(life * 57.0)) * _shake * 14.0
	xf = Transform2D(0.0, Vector2(s, s), 0.0, (size - Vector2(VW, VH) * s) * 0.5 + sh * s)
	over = s * maxf(0.5, get_viewport().get_final_transform().get_scale().x) if is_inside_tree() else 1.0
	_backdrop()
	reset_xf()
	game.draw()
	reset_xf()
	for q: Dictionary in _parts:
		var k: float = 1.0 - q.t / q.l
		var dir: Vector2 = Vector2(cos(q.r), sin(q.r)) * float(q.s) * k
		draw_line(q.p - dir, q.p + dir, Color(q.c, k), maxf(1.0, q.s * 0.8 * k), true)
	for q: Dictionary in _pops:
		var k: float = q.t / 0.9
		var z: int = int(q.z * (1.0 + 0.35 * maxf(0.0, 1.0 - k * 6.0)))
		txt(q.s, q.p + Vector2(2, 2 - 46.0 * k), z, Color(0, 0, 0, 0.5 * (1.0 - k)), 0, "t")
		txt(q.s, q.p + Vector2(0, -46.0 * k), z, Color(q.c, 1.0 - k * k), 0, "t")
	_header()
	if phase == "contagem":
		_countdown()
	elif phase == "fim":
		_result()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(_flash_c, _flash))


func _backdrop() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var top := NIGHT
	var bot := Color("1a1548")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([top, top, bot, bot]))
	var u := size.y / VH
	for q in _stars:
		var a := 0.12 + 0.16 * (0.5 + 0.5 * sin(life * (0.6 + q.z) + q.z * 40.0))
		draw_circle(Vector2(q.x * size.x, q.y * size.y * 0.75), (1.0 + q.z * 1.6) * u, Color(0.75, 0.82, 1.0, a))
	# refletores de estúdio varrendo o fundo
	for i in 4:
		var x := size.x * (0.14 + 0.24 * i)
		var a := sin(life * 0.35 + i * 1.7) * 0.32
		var dir := Vector2(sin(a), cos(a))
		var n := Vector2(dir.y, -dir.x)
		var c: Color = [MAG, CYAN, YEL, CYAN][i]
		var o := Vector2(x, -30.0 * u)
		var far := o + dir * size.y * 1.05
		draw_polygon(PackedVector2Array([o - n * 8 * u, o + n * 8 * u, far + n * 120 * u, far - n * 120 * u]),
			PackedColorArray([Color(c, 0.14), Color(c, 0.14), Color(c, 0.0), Color(c, 0.0)]))


func _header() -> void:
	var left := maxf(0.0, game.time_total - (clock if phase == "jogo" else (0.0 if phase == "contagem" else game.t)))
	rbox(Rect2(28, 18, 1224, 62), Color(PANEL, 0.92), 16, 2)
	draw_colored_polygon(PackedVector2Array([Vector2(44, 28), Vector2(56, 28), Vector2(50, 70), Vector2(38, 70)]), MAG)
	txt(str(def.get("nome", game.title)).to_upper(), Vector2(68, 60), 33, WHITE, -1, "t")
	# relógio
	var frac := left / game.time_total
	var tc := CYAN if frac > 0.25 else (MAG if int(life * 4.0) % 2 == 0 else YEL)
	rbox(Rect2(560, 42, 330, 14), Color("0a0e22"), 7)
	if frac > 0.02:
		rbox(Rect2(560, 42, 330.0 * frac, 14), tc, 7)
	txt("%d" % ceili(left), Vector2(912, 60), 32, tc, -1)
	txt(game.hud(), Vector2(1230, 60), 32, YEL, 1)
	# regra do jogo, sempre visível
	var hint: String = game.hint
	var w := txt_w(hint, 21, "c") + 44.0
	rbox(Rect2(640 - w * 0.5, 672, w, 36), Color(NIGHT, 0.86), 18, 1)
	txt(hint, Vector2(640, 697), 21, WHITE, 0, "c")


func _countdown() -> void:
	draw_rect(Rect2(-VW, -VH, VW * 3, VH * 3), Color(NIGHT, 0.55))
	var c := int(clock / 0.8)
	var f := fmod(clock, 0.8) / 0.8
	var s: String = ["3", "2", "1", "JÁ!"][mini(c, 3)]
	var col: Color = [CYAN, YEL, MAG, GREEN][mini(c, 3)]
	var z := int(lerpf(300, 190, ease(minf(1.0, f * 2.2), 0.3)))
	var a := 1.0 - maxf(0.0, f - 0.75) * 4.0
	light(Vector2(640, 350), 330, Color(col, 0.30 * a))
	draw_arc(Vector2(640, 350), 172, -PI / 2, -PI / 2 + TAU * (1.0 - f), 72, Color(col, a), 9.0, true)
	txt(s, Vector2(640, 350 + z * 0.35), z, Color(col, a), 0, "t")
	txt(hint_big(), Vector2(640, 590), 34, WHITE, 0, "c")


func hint_big() -> String:
	return game.hint


func _result() -> void:
	var k := clampf(clock / 0.35, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	draw_rect(Rect2(-VW, -VH, VW * 3, VH * 3), Color(NIGHT, 0.62 * k))
	push_xf(Vector2(640, 372), 0.0, Vector2(e, e).max(Vector2(0.01, 0.01)))
	rbox(Rect2(-290, -190, 580, 380), PANEL, 26, 3, MAG if result < 0.5 else CYAN)
	var shown := result * clampf((clock - 0.3) / 0.9, 0.0, 1.0)
	var word := "FOI POR POUCO"
	if result >= 0.85: word = "ESPETACULAR!"
	elif result >= 0.65: word = "MANDOU BEM!"
	elif result >= 0.45: word = "BOA PROVA"
	elif result < 0.25: word = "NÃO FOI O DIA"
	txt(word, Vector2(0, -118), 58, WHITE, 0, "t")
	draw_arc(Vector2(0, 14), 92, PI * 0.75, PI * 2.25, 64, Color("0a0e22"), 20.0, true)
	var col := MAG.lerp(YEL, clampf(shown * 2.0, 0, 1)).lerp(GREEN, clampf(shown * 2.0 - 1.0, 0, 1))
	if shown > 0.005:
		draw_arc(Vector2(0, 14), 92, PI * 0.75, PI * 0.75 + PI * 1.5 * shown, 64, col, 20.0, true)
	txt("%d" % roundi(shown * 100.0), Vector2(0, 42), 84, col)
	txt("de 100 pontos", Vector2(0, 112), 21, DIM, 0, "c")
	txt(game.summary(), Vector2(0, 156), 25, WHITE, 0, "c")
	reset_xf()
