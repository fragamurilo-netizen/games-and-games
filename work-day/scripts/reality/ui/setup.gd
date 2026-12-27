extends Control
## Nova temporada em três passos: papel do jogador, regras do programa e elenco. Emite `start(cfg)`.

signal start(cfg: Dictionary)
signal closed

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const CastView = preload("res://scripts/reality/ui/cast_view.gd")
const Season = preload("res://scripts/reality/sim/season.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Pack = preload("res://scripts/reality/pack.gd")
const STEPS := [["modo", "Seu papel"], ["regras", "O programa"], ["elenco", "O elenco"]]
const MODES := [
	["participante", "Participante", "Entre na casa. Converse, faça alianças, dispute provas e tente chegar à final.", "Uma vida, uma vaga"],
	["diretor", "Diretor", "Comande as câmeras, solte surpresas, mude regras e decida o que vai ao ar.", "Sua mão na edição"],
	["espectador", "Espectador", "Assista sem interferir. Eles vivem, você torce, vota e tira conclusões.", "Só observar"],
	["sandbox", "Livre", "Mexa em tudo: humor, relações, prova, paredão. Sem certo nem errado.", "Sem limites"],
]
const THEMES := {
	"anonimos": "Gente comum, de todo canto do país.", "celebridades": "Todos já chegam com fama e com reputação a perder.",
	"geracoes": "Cinco gerações, dos 22 aos 82 anos.", "sessenta": "Toda a casa tem 60 anos ou mais.",
	"veteranos": "Só gente com mais de 45 anos.", "duplas": "Cada pessoa entra com alguém que já conhece e confia.",
	"rivais": "Cada pessoa reencontra um desafeto lá de fora.", "allstars": "Personalidades fortes voltando para a casa.",
	"misto": "Famosos e desconhecidos dividindo o quarto."}
const TOGGLES := [
	["imunidade", "Prova do Escudo", "Quem vence fica fora do paredão."],
	["contragolpe", "Contragolpe", "O mais votado leva alguém junto."],
	["bate_volta", "Bate e volta", "Uma última prova salva um indicado."],
	["voto_aberto", "Voto aberto", "Todos ouvem em quem você votou."],
	["castigo", "Castigo", "O líder escolhe quem passa aperto."],
	["quarto_secreto", "Quarto secreto", "Um eliminado pode espiar e voltar."],
	["roda_verdade", "Roda da Verdade", "Toda semana, conta-se tudo na cara."],
	["banquete", "Divisão da comida", "Parte da casa come bem, parte não."],
	["alcool", "Bebida nas festas", "Solta a língua e cobra no dia seguinte."],
	["adulto", "Conteúdo adulto", "Palavrão, brigas, dança solo e noites de casal com corte de câmera."],
	["gravura", "Nudez artística", "Com conteúdo adulto, o banho individual vira uma silhueta em tinta plana."],
	["mutirao", "Mutirão", "Em dias alternados a casa trabalha em equipe e pode ganhar um café."],
	["desistencia", "Desistências", "Quem não aguenta pode pedir para sair."],
]

var ctx: Dictionary = {}
var step := 0
var cfg: Dictionary = {}
var cards: Array = []
var player := -1
var cast_view: Control
var _body: Control
var _chips: Array = []
var _next: Button
var _hint: Label
var _made := ""                 # tema e semente com que o elenco foi sorteado


func _init() -> void:
	cfg = {"modo": "participante", "regras": Season.defaults(), "seed": randi() % 1000000, "programa": str(Defs.db().regras["programa"])}
	cfg["regras"]["tema"] = "anonimos"
	cfg["regras"]["decor"] = Pack.default_style()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var v := K.vbox(20)
	var h := K.hbox(14)
	v.add_child(h)
	var b := L.btn("Voltar", back, 24)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(b)
	h.add_child(L.gap(10))
	h.add_child(K.label("Nova temporada", 64, K.WHITE, K.TITLE))
	h.add_child(L.spring())
	for i in STEPS.size():
		var c := L.btn("%d  %s" % [i + 1, STEPS[i][1]], func() -> void: show_step(i), 26)
		c.size_flags_vertical = SIZE_SHRINK_CENTER
		_chips.append(c)
		h.add_child(c)
	_body = Control.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_body)
	var f := K.hbox(20)
	v.add_child(f)
	_hint = K.label("", 24, K.SOFT, K.BODY, true)
	f.add_child(_hint)
	_next = L.btn("", advance, 34, K.PINK)
	_next.custom_minimum_size = Vector2(340, 68)
	f.add_child(_next)
	add_child(L.margin(v, 80, 40))
	show_step(0)


func back() -> void:
	if step == 2 and cast_view != null and cast_view.close_overlay():
		return
	if step > 0:
		show_step(step - 1)
	else:
		closed.emit()


func advance() -> void:
	if step < 2:
		show_step(step + 1)
	else:
		_begin()


func show_step(i: int) -> void:
	if i == 2:
		_ensure_cast()
	step = i
	for k in _chips.size():
		L.dressed(_chips[k], k == i)
	if cast_view != null and cast_view.get_parent() != null:
		cast_view.get_parent().remove_child(cast_view)     # o elenco continua vivo entre os passos
	K.clear(_body)
	var c: Control
	match i:
		0: c = _modes()
		1: c = K.scroll(_rules())
		_: c = cast_view
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_body.add_child(c)
	_next.text = ["Escolher as regras", "Conhecer o elenco", "Abrir a casa"][i]
	_refresh_hint()
	K.slide_in(c, Vector2(70, 0), 0.3)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(cast_view) and cast_view.get_parent() == null:
		cast_view.free()


func _refresh_hint() -> void:
	match step:
		0: _hint.text = ""
		1: _hint.text = forecast(cfg["regras"])
		2:
			var part: bool = cfg["modo"] == "participante"
			_next.disabled = part and player < 0
			_hint.text = "" if not part else ("Escolha quem é você: abra uma ficha e marque “Este sou eu”." if player < 0 else "Você entra como %s." % cards[player]["nome"])
			return
	_next.disabled = false


func config() -> Dictionary:
	var out := cfg.duplicate(true)
	out["regras"]["participantes"] = cards.size()
	out["elenco"] = cards.duplicate(true)
	out["jogador"] = player if cfg["modo"] == "participante" else -1
	if str(out["programa"]).strip_edges() == "":
		out["programa"] = str(Defs.db().regras["programa"])
	return out


func _begin() -> void:
	if cfg["modo"] == "participante" and player < 0:
		L.sfx("erro_leve")
		return
	L.sfx("vinheta")
	start.emit(config())


# ------------------------------------------------------------------ passo 1

func _modes() -> Control:
	var v := K.vbox(0)
	v.add_child(L.spring())
	var h := K.hbox(26)
	v.add_child(h)
	var all: Array = []
	for m: Array in MODES:
		var c := ModeCard.new(m)
		c.on = m[0] == cfg["modo"]
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		all.append(c)
		h.add_child(c)
		c.pressed.connect(func() -> void:
			var again: bool = cfg["modo"] == m[0]
			cfg["modo"] = m[0]
			for x: ModeCard in all:
				x.on = x == c
			if cast_view != null:
				cast_view.set_mode(m[0])
			if again:
				advance())
	v.add_child(L.spring())
	(func() -> void:
		for x: ModeCard in all:
			if is_instance_valid(x) and x.is_inside_tree() and x.on:
				x.grab_focus()).call_deferred()
	return v


class ModeCard extends Button:
	var m: Array
	var on := false
	var k := 0.0
	var h := 0.0
	var t := 0.0

	func _init(p_m: Array) -> void:
		m = p_m
		custom_minimum_size = Vector2(380, 690)
		for s: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		L.wire(self)
		var v := K.vbox(8)
		v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		v.offset_left = 30
		v.offset_right = -26
		v.offset_top = -240
		v.offset_bottom = -20
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(K.label(m[1], 58, K.WHITE, K.TITLE))
		v.add_child(K.label(m[2], 24, Color("d3daf5"), K.BODY, true))
		add_child(v)

	func _process(dt: float) -> void:
		t += dt
		k = lerpf(k, 1.0 if on else 0.0, 1.0 - exp(-12.0 * dt))
		h = lerpf(h, 1.0 if is_hovered() or has_focus() else 0.0, 1.0 - exp(-12.0 * dt))
		queue_redraw()

	func _draw() -> void:
		var up := -14.0 * k - 6.0 * h
		draw_set_transform(Vector2(0, up))
		(get_child(0) as Control).offset_top = -240 + up
		(get_child(0) as Control).offset_bottom = -20 + up
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(K.box(K.PANEL.lerp(Color("2a1140"), k), 18, 0), r)
		var art := Rect2(12, 12, size.x - 24, size.y - 275)
		draw_set_transform(Vector2(art.position.x, art.position.y + up))
		Art.paint(self, m[0], art.size, t, maxf(k, h * 0.6))
		draw_set_transform(Vector2(0, up))
		var b := K.box(Color(0, 0, 0, 0), 18, int(3 + 2 * k), K.LINE.lerp(K.CYAN, h).lerp(K.PINK, k), 0)
		draw_style_box(b, r)
		if k > 0.05:
			var c := Vector2(size.x - 46, 46)
			draw_circle(c, 22 * k, K.PINK, true, -1, true)
			draw_polyline(PackedVector2Array([c + Vector2(-9, 0) * k, c + Vector2(-2, 8) * k, c + Vector2(10, -8) * k]), K.WHITE, 5, true)


class Art:
	## Ilustrações dos modos, em formas chapadas e luz de estúdio.
	static func grad(ci: CanvasItem, r: Rect2, a: Color, b: Color) -> void:
		ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))

	static func person(ci: CanvasItem, c: Vector2, s: float, col: Color, hair := 0) -> void:
		## Busto: c = centro da cabeça, s = raio.
		var body := PackedVector2Array()
		for i in 21:
			var a := PI + PI * i / 20.0
			body.append(c + Vector2(cos(a) * s * 2.05, s * 3.25 + sin(a) * s * 1.75))
		body.append(c + Vector2(s * 2.05, s * 6.4))
		body.append(c + Vector2(-s * 2.05, s * 6.4))
		if hair == 1:
			ci.draw_circle(c + Vector2(0, -s * 0.1), s * 1.3, col.darkened(0.35), true, -1, true)
			ci.draw_rect(Rect2(c + Vector2(-s * 1.3, 0), Vector2(s * 2.6, s * 1.6)), col.darkened(0.35))
		elif hair == 2:
			ci.draw_circle(c + Vector2(0, -s * 0.35), s * 1.42, col.darkened(0.35), true, -1, true)
		ci.draw_rect(Rect2(c + Vector2(-s * 0.4, s * 0.6), Vector2(s * 0.8, s * 1.2)), col)
		ci.draw_colored_polygon(body, col)
		ci.draw_circle(c, s, col, true, -1, true)
		if hair == 3:
			ci.draw_circle(c + Vector2(0, -s * 1.15), s * 0.45, col.darkened(0.35), true, -1, true)

	static func paint(ci: CanvasItem, id: String, z: Vector2, t: float, k: float) -> void:
		var u := z.x / 360.0
		match id:
			"participante":
				grad(ci, Rect2(Vector2.ZERO, z), Color("3a1257"), Color("0d1230"))
				for i in 2:      # refletores
					var x := z.x * (0.2 + 0.6 * i)
					var w := sin(t * 0.7 + i * 2.0) * 40.0 * u
					var c := Color(K.PINK if i == 0 else K.CYAN, 0.3 + 0.2 * k)
					ci.draw_polygon(PackedVector2Array([Vector2(x - 8, 0), Vector2(x + 8, 0), Vector2(z.x * 0.5 + 130 * u + w, z.y), Vector2(z.x * 0.5 - 130 * u + w, z.y)]), PackedColorArray([c, c, Color(c, 0), Color(c, 0)]))
				for q: Array in [[0.12, 0.60, 25, 1], [0.33, 0.52, 25, 2], [0.68, 0.53, 25, 0], [0.89, 0.60, 25, 3]]:
					person(ci, Vector2(z.x * q[0], z.y * q[1]), q[2] * u, Color("2a2f63"), q[3])
				var me := Vector2(z.x * 0.5, z.y * 0.5 - 4.0 * k)
				person(ci, me + Vector2(5, 0) * u, 41 * u, K.CYAN, 0)
				person(ci, me, 41 * u, K.PINK, 0)
				grad(ci, Rect2(0, z.y * 0.78, z.x, z.y * 0.22), Color(K.PANEL, 0), Color(K.PANEL, 1))
			"diretor":
				grad(ci, Rect2(Vector2.ZERO, z), Color("0c2a44"), Color("0a0f26"))
				var sel := int(t * 0.8) % 6
				var cw := (z.x - 56 * u) / 2.0
				var ch := (z.y - 110 * u) / 3.0
				var tints := ["37508f", "6a2f6e", "1f6b66", "7a4a22", "2f3f7d", "23603f"]
				for i in 6:
					var r := Rect2(20 * u + (i % 2) * (cw + 16 * u), 20 * u + (i / 2) * (ch + 12 * u), cw, ch)
					grad(ci, r, Color(tints[i]).lightened(0.15), Color(tints[i]).darkened(0.45))
					for j in 1 + (i * 2 + 1) % 3:
						var s := 11.0 * u
						var q := Vector2(r.position.x + cw * (0.28 + 0.24 * j) + sin(t * 0.6 + i + j) * 4, r.position.y + ch * 0.5)
						ci.draw_circle(q, s, Color(tints[i]).lightened(0.55))
						ci.draw_rect(Rect2(q + Vector2(-s * 1.4, s * 1.3), Vector2(s * 2.8, r.end.y - q.y - s * 1.3)), Color(tints[i]).lightened(0.55))
					ci.draw_rect(r, K.RED if i == sel else Color("1b2550"), false, 5 if i == sel else 3)
				for i in 9:      # mesa de corte
					var on := i == sel
					ci.draw_rect(Rect2(20 * u + i * (z.x - 40 * u) / 9.0, z.y - 48 * u, (z.x - 40 * u) / 9.0 - 8 * u, 26 * u), K.RED if on else Color("33407a"))
			"espectador":
				grad(ci, Rect2(Vector2.ZERO, z), Color("0a0f26"), Color("05070f"))
				var f := 0.8 + 0.2 * sin(t * 3.1) * sin(t * 1.7)
				var tv := Rect2(z.x * 0.14, z.y * 0.13, z.x * 0.72, z.y * 0.4)
				for i in 6:
					ci.draw_rect(tv.grow(i * 9.0 * u), Color(K.CYAN, 0.04 * f))
				grad(ci, tv, Color("0f7f9a").lightened(0.1 * f), Color("4a1a6b"))
				person(ci, Vector2(tv.position.x + tv.size.x * 0.34, tv.position.y + tv.size.y * 0.42), 17 * u, Color("ff8fb8"), 1)
				person(ci, Vector2(tv.position.x + tv.size.x * 0.66, tv.position.y + tv.size.y * 0.42), 17 * u, Color("ffd77a"), 0)
				ci.draw_rect(Rect2(tv.position.x - 4, tv.end.y, tv.size.x + 8, z.y * 0.06), Color("0a0f26"))
				ci.draw_rect(tv, Color("05070f"), false, 8)
				ci.draw_polygon(PackedVector2Array([Vector2(tv.position.x, tv.end.y + 6), Vector2(tv.end.x, tv.end.y + 6), Vector2(z.x, z.y), Vector2(0, z.y)]), PackedColorArray([Color(K.CYAN, 0.2 * f), Color(K.CYAN, 0.2 * f), Color(K.CYAN, 0), Color(K.CYAN, 0)]))
				for q: Array in [[0.32, 24, 2], [0.53, 21, 1], [0.72, 24, 0]]:
					person(ci, Vector2(z.x * q[0], z.y * 0.71 + sin(t * 1.3 + q[0] * 9) * 2), q[1] * u, Color("1c2448"), q[2])
				ci.draw_style_box(K.box(Color("2b1746"), 22, 0), Rect2(z.x * 0.08, z.y * 0.83, z.x * 0.84, z.y * 0.3))
				ci.draw_rect(Rect2(0, z.y, z.x, z.y * 0.14), K.PANEL.lerp(Color("2a1140"), k))
			_:
				grad(ci, Rect2(Vector2.ZERO, z), Color("123a4a"), Color("0b1026"))
				var o := Vector2(z.x * 0.5, z.y * 0.4)
				var cols := ["ff2e7e", "19e3ff", "ffc93c", "3ddc97"]
				for i in 4:      # quatro cômodos em perspectiva isométrica
					var g := Vector2(i % 2, i / 2)
					var lift := maxf(0.0, sin(t * 0.9 + i * 1.6)) * 26.0 * u * (0.4 + 0.6 * k)
					var e := 78.0 * u
					var c := o + Vector2((g.x - g.y) * e, (g.x + g.y - 1.0) * e * 0.55 - lift)
					var top := Color(cols[i])
					var a := c + Vector2(0, -e * 0.55)
					var b := c + Vector2(e, 0)
					var d := c + Vector2(0, e * 0.55)
					var w := c + Vector2(-e, 0)
					var dn := Vector2(0, 22 * u)
					ci.draw_colored_polygon(PackedVector2Array([a, b, d, w]), top.darkened(0.25))
					ci.draw_colored_polygon(PackedVector2Array([w, d, d + dn, w + dn]), top.darkened(0.55))
					ci.draw_colored_polygon(PackedVector2Array([d, b, b + dn, d + dn]), top.darkened(0.68))
					var wall := Vector2(0, -46 * u)
					ci.draw_colored_polygon(PackedVector2Array([w, a, a + wall, w + wall]), Color(top.lightened(0.25), 0.9))
					ci.draw_colored_polygon(PackedVector2Array([a, b, b + wall, a + wall]), Color(top, 0.9))
				for i in 3:      # controles
					var y := z.y - (74 - i * 25) * u
					var v := 0.5 + 0.38 * sin(t * (0.5 + i * 0.22) + i * 2.0)
					ci.draw_line(Vector2(z.x * 0.16, y), Vector2(z.x * 0.84, y), Color("33407a"), 6 * u)
					ci.draw_line(Vector2(z.x * 0.16, y), Vector2(z.x * lerpf(0.16, 0.84, v), y), K.CYAN, 6 * u)
					ci.draw_circle(Vector2(z.x * lerpf(0.16, 0.84, v), y), 10 * u, K.WHITE, true, -1, true)


# ------------------------------------------------------------------ passo 2

static func forecast(r: Dictionary) -> String:
	## Mesma conta do calendário da simulação (Season._calendar), só para explicar o ritmo.
	var need := int(r["participantes"]) - int(r["finalistas"])
	var days := int(r["dias"])
	var len_ := 7
	for x: int in [7, 5, 4, 3]:
		len_ = x
		if int((days - 3.0 - (2 if x == 7 else 0)) / x) * 1.7 >= need:
			break
	var day := 0
	var sch: Dictionary = Defs.db().regras["ciclos"][str(len_)]
	for d: String in sch:
		for e: Array in sch[d]:
			if e[1] == "eliminacao":
				day = int(d)
	var n := 0
	for d in range(4, days):
		if (d - 1) % len_ + 1 == day and (len_ == 7 or d >= len_):
			n += 1
	var t := "%d pessoas saem até a final, com um ciclo de paredão a cada %d dias" % [need, len_]
	if need > n:
		t += ". Vai ter eliminação dupla"
		if need > n * 2:
			t = "%d pessoas para poucos dias: haverá noites com três ou mais eliminações" % need
	elif need < n:
		t += " e alguns paredões falsos"
	return t + "."


func _rules() -> Control:
	var r: Dictionary = cfg["regras"]
	var h := K.hbox(36)
	# esquerda: identidade do programa
	var l := K.vbox(10)
	l.custom_minimum_size.x = 500
	h.add_child(l)
	l.add_child(K.label("Nome do programa", 24, K.SOFT, K.HEAD))
	var e := L.edit(cfg["programa"], func(t: String) -> void: cfg["programa"] = t, 44, "VIGIADOS")
	e.add_theme_font_override("font", K.TITLE)
	e.max_length = 22
	l.add_child(e)
	l.add_child(L.gap(0, 8))
	l.add_child(K.label("Quem entra na casa", 24, K.SOFT, K.HEAD))
	var rows: Array = []
	var lineup := K.vbox(8)
	l.add_child(K.scroll(lineup))
	var temas: Dictionary = Defs.db().elenco["temas"]
	for id: String in temas:
		var b := L.btn("", func() -> void: pass, 24)
		b.custom_minimum_size.y = 74
		b.set_meta("v", id)
		var v := K.vbox(-2)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		v.offset_left = 18
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(K.label(str(temas[id]), 28, K.WHITE, K.HEAD))
		v.add_child(K.label(THEMES.get(id, ""), 19, Color("d3daf5")))
		b.add_child(v)
		L.dressed(b, r["tema"] == id)
		rows.append(b)
		b.pressed.connect(func() -> void:
			r["tema"] = id
			for x: Button in rows:
				L.dressed(x, x == b))
		lineup.add_child(b)
	var sd := K.hbox(12)
	sd.add_child(K.label("Semente", 24, K.SOFT, K.HEAD))
	var se := L.edit(str(cfg["seed"]), func(t: String) -> void: cfg["seed"] = absi(t.to_int()) if t.is_valid_int() else absi(hash(t)), 24)
	se.tooltip_text = "A mesma semente com o mesmo elenco repete a edição."
	sd.add_child(se)
	sd.add_child(L.btn("Sortear", func() -> void:
		cfg["seed"] = randi() % 1000000
		se.text = str(cfg["seed"]), 22))
	l.add_child(sd)
	# direita: números grandes, intensidade e chaves
	var d := K.vbox(18)
	d.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(d)
	var big := K.hbox(18)
	d.add_child(big)
	big.add_child(_number("participantes", "Participantes", 12, 30, 1, "Mais gente, mais grupos."))
	big.add_child(_number("dias", "Dias", 21, 120, 1, "Mais tempo para mudar de lado."))
	big.add_child(_number("finalistas", "Finalistas", 2, 4, 1, "Quantos disputam a final."))
	big.add_child(_number("premio", "Prêmio", 500000, 10000000, 500000, "Pesa na ambição de cada um."))
	var lv := K.hbox(18)
	d.add_child(lv)
	if Pack.has_art():
		var style := K.hbox(14)
		style.add_child(K.label("Casa", 24, K.CYAN, K.HEAD))
		var choices := []
		for id: String in Pack.STYLES: choices.append([id, id])
		style.add_child(L.seg(choices, r.get("decor", "Orla"), func(id: String) -> void: r["decor"] = id, 21))
		d.add_child(style)
	lv.add_child(_level("festas", "Festas por semana", [[0, "Nenhuma"], [1, "Uma"], [2, "Duas"]], "Aproximam, soltam e geram assunto."))
	lv.add_child(_level("dinamicas", "Surpresas", [[0.0, "Nunca"], [0.3, "Raras"], [0.6, "Normais"], [1.0, "Sempre"]], "Telefone, veto, voto em dobro."))
	lv.add_child(_level("dificuldade", "Dificuldade", [[0.25, "Leve"], [0.5, "Justa"], [0.8, "Dura"]], "Exigência das provas que você joga."))
	var g := GridContainer.new()
	g.columns = 5
	g.size_flags_vertical = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	for t: Array in TOGGLES:
		g.add_child(_toggle(t))
	d.add_child(g)
	return h


func _card(pad := 18) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", K.box(Color(K.PANEL, 0.92), 14, 0, K.LINE, pad))
	var v := K.vbox(4)
	p.add_child(v)
	return [p, v]


static func money(n: int) -> String:
	if n >= 1000000:
		var m := n / 1000000.0
		return "R$ " + (("%d" % int(m)) if is_equal_approx(m, floorf(m)) else ("%.1f" % m).replace(".", ",")) + " mi"
	return "R$ %d mil" % int(n / 1000.0)


func _number(key: String, name_: String, lo: int, hi: int, st: int, help: String) -> Control:
	var c := _card()
	var v: VBoxContainer = c[1]
	v.add_child(K.label(name_, 24, K.CYAN, K.HEAD))
	var show := func(x: int) -> String: return money(x) if key == "premio" else str(x)
	var n := K.label(show.call(int(cfg["regras"][key])), 66 if key != "premio" else 50, K.WHITE, K.TITLE)
	n.custom_minimum_size.y = 78
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var s := HSlider.new()
	s.name = key
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = cfg["regras"][key]
	s.custom_minimum_size.y = 28
	s.scrollable = false
	var h := K.hbox(6)
	h.add_child(n)
	h.add_child(L.spring())
	for q: Array in [["−", -1], ["+", 1]]:
		var b := L.btn(q[0], func() -> void: s.value += q[1] * st, 32)
		b.custom_minimum_size = Vector2(50, 50)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.focus_mode = FOCUS_NONE
		h.add_child(b)
	v.add_child(h)
	v.add_child(s)
	v.add_child(K.label(help, 20, K.SOFT, K.BODY, true))
	s.value_changed.connect(func(x: float) -> void:
		cfg["regras"][key] = int(x)
		n.text = show.call(int(x))
		_refresh_hint())
	return c[0]


func _level(key: String, name_: String, opts: Array, help: String) -> Control:
	var c := _card()
	c[1].add_child(K.label(name_, 24, K.CYAN, K.HEAD))
	var cur: Variant = cfg["regras"][key]
	cur = int(cur) if opts[0][0] is int else float(cur)
	c[1].add_child(L.seg(opts, cur, func(x: Variant) -> void: cfg["regras"][key] = x, 22))
	c[1].add_child(K.label(help, 20, K.SOFT, K.BODY, true))
	return c[0]


func _toggle(t: Array) -> Control:
	var c := _card(16)
	c[0].size_flags_vertical = SIZE_EXPAND_FILL
	var on: bool = cfg["regras"][t[0]]
	var name_ := K.label(t[1], 26, K.WHITE, K.HEAD)
	var help := K.label(t[2], 20, K.SOFT, K.BODY, true)
	var tint := func(v: bool) -> void:
		name_.modulate.a = 1.0 if v else 0.6
		help.modulate.a = 1.0 if v else 0.75
	var s := L.sw(on, func(v: bool) -> void:
		cfg["regras"][t[0]] = v
		tint.call(v))
	s.name = t[0]
	tint.call(on)
	c[1].add_child(s)
	c[1].add_child(L.gap(0, 2))
	c[1].add_child(name_)
	c[1].add_child(help)
	return c[0]


# ------------------------------------------------------------------ passo 3

func _ensure_cast() -> void:
	var r: Dictionary = cfg["regras"]
	var tag := "%s|%d" % [r["tema"], int(cfg["seed"])]
	if cast_view == null:
		cast_view = CastView.new()
		cast_view.ctx = ctx
		cast_view.changed.connect(func() -> void:
			cards = cast_view.cards
			player = cast_view.player
			cfg["regras"]["participantes"] = cards.size()
			if step == 2:
				_refresh_hint())
	cast_view.tema = r["tema"]
	cast_view.set_mode(cfg["modo"])
	if tag != _made:
		cast_view.fill(int(r["participantes"]), int(cfg["seed"]), true)
		_made = tag
	else:
		cast_view.fill(int(r["participantes"]), int(cfg["seed"]), false)
	cards = cast_view.cards
	player = cast_view.player
