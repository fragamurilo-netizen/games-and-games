class_name FightHud
extends RefCounted
## Peças do HUD da luta, no jeito de uma transmissão: a linha de números do placar, a
## comparação ao vivo (round ou luta inteira), o placar não oficial da transmissão e a ficha
## oficial dos juízes, round a round. Nada aqui gasta sorteio: lê o que o motor já contou.

## Juízes fictícios; três por luta, sempre os mesmos para a mesma luta.
const JUDGES: Array[String] = ["A. Brandão", "D. Okafor", "M. Lindqvist", "R. Tavares", "S. Yamada", "J. Castellano",
	"P. Novak", "H. Mwangi", "L. Ferreira", "C. Whitlock", "T. Azevedo", "E. Marchetti", "K. Sandoval", "N. Petrov",
	"B. Achterberg", "G. Monteiro", "I. Haddad", "V. Kowalczyk", "F. Arantes", "O. Lindahl"]

## Linhas da comparação: [chave, rótulo]. "sig" e "td" mostram "certos de tentados".
const ROWS: Array = [["sig", "Golpes significativos"], ["accuracy", "Precisão"],
	["clean", "Acertos limpos"], ["glance", "De raspão"], ["hurt", "Abalos causados"], ["head", "Cabeça"], ["body", "Corpo"], ["legs", "Pernas"],
	["kd", "Knockdowns"], ["td", "Quedas"], ["sub_att", "Finalizações tentadas"], ["ctrl", "Controle"],
	["pressure", "Pressão em pé"], ["escapes", "Saídas laterais"],
	["counters", "Contragolpes certos"], ["intercepts", "Séries interrompidas"],
	["turns", "Giros para sair da grade"], ["rides", "Subidas defendidas"], ["linked", "Quedas encadeadas"], ["sub_lock", "Finalizações encaixadas"]]
const KEYS: Array[String] = ["sig_att", "sig_land", "head", "body", "legs", "kd", "td_att", "td", "sub_att", "ctrl", "rev", "adv", "dmg", "clean", "glance", "hurt", "pressure", "escapes", "sub_lock", "counters", "linked", "intercepts", "turns", "rides"]


static func judge_names(b: Bout) -> Array:
	var saved: Array = b.result.get("judges", [])
	if saved.size() == 3:
		return saved.map(func(j: Dictionary) -> String: return String(j.get("name", "")))
	# Resultados anteriores à 1.16 conservam os nomes que já apareciam na ficha.
	var r := RandomNumberGenerator.new()
	r.seed = hash([b.id, b.a, b.b, "juizes"])
	var pool: Array = JUDGES.duplicate()
	var out: Array = []
	for _i in 3:
		var k := r.randi_range(0, pool.size() - 1)
		out.append(pool[k])
		pool.remove_at(k)
	return out


static func blank() -> Dictionary:
	var d := {}
	for k: String in KEYS:
		d[k] = 0.0
	return d


## Soma os números de vários rounds.
static func sum(list: Array) -> Dictionary:
	var d := blank()
	for st: Dictionary in list:
		for k: String in KEYS:
			d[k] = float(d[k]) + float(st.get(k, 0.0))
	return d


static func value(key: String, st: Dictionary) -> float:
	if key == "accuracy":
		return 100.0 * float(st.get("sig_land", 0.0)) / maxf(1.0, float(st.get("sig_att", 0.0)))
	if key == "sig":
		return float(st.get("sig_land", 0.0))
	return float(st.get(key, 0.0))


static func text(key: String, st: Dictionary) -> String:
	match key:
		"guard_reserve", "grip_reserve":
			return "%d%%" % roundi(value(key, st))
		"accuracy":
			return "%d%%" % roundi(value(key, st)) if int(st.get("sig_att", 0)) > 0 else "—"
		"sig":
			return "%d de %d" % [int(st.get("sig_land", 0.0)), int(st.get("sig_att", 0.0))]
		"td":
			return "%d de %d" % [int(st.get("td", 0.0)), int(st.get("td_att", 0.0))]
		"ctrl", "pressure":
			return Fmt.elapsed(float(st.get(key, 0.0)))
	return str(int(st.get(key, 0.0)))


## Quanto cada lado fez no round, na leitura não oficial da transmissão.
static func weight(st: Dictionary) -> float:
	return float(st.get("sig_land", 0.0)) + float(st.get("kd", 0.0)) * 8.0 + float(st.get("td", 0.0)) * 2.5 \
		+ float(st.get("ctrl", 0.0)) / 25.0 + float(st.get("sub_att", 0.0)) * 1.5 + float(st.get("dmg", 0.0)) * 1.5


## Round pela transmissão: [nota A, nota B]. Não é o cartão dos juízes.
static func broadcast_round(a: Dictionary, b: Dictionary) -> Array:
	var sa := weight(a)
	var sb := weight(b)
	if absf(sa - sb) < 0.75 and maxf(sa, sb) < minf(sa, sb) * 1.08 + 0.75:
		return [10, 10]
	var w := 0 if sa > sb else 1
	var sts := [a, b]
	var hi := maxf(sa, sb)
	var lo := minf(sa, sb)
	var big: bool = hi / maxf(0.5, lo) > 4.0 and (float(sts[w].get("kd", 0.0)) >= 1.0 or float(sts[w].get("dmg", 0.0)) > 10.0 or float(sts[w].get("ctrl", 0.0)) > 220.0)
	var card := [10, 10]
	card[1 - w] = 8 if big else 9
	return card


## Frase curta de quem está levando o round agora.
static func lean_text(a: Dictionary, b: Dictionary, name_a: String, name_b: String, whole := false) -> String:
	var sa := weight(a)
	var sb := weight(b)
	if maxf(sa, sb) < 1.0:
		return "Luta ainda sem dono" if whole else "Round ainda sem dono"
	if absf(sa - sb) < 0.75 or maxf(sa, sb) < minf(sa, sb) * 1.15:
		return "Luta parelha" if whole else "Round parelho"
	var who := name_a if sa > sb else name_b
	if maxf(sa, sb) > minf(sa, sb) * 2.2 + 2.0:
		return ("%s domina a luta" if whole else "%s domina o round") % who
	return ("%s na frente na luta" if whole else "%s na frente no round") % who


static func corner_color(i: int) -> Color:
	return UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


## Tom claro da cor do corner, para texto sobre o fundo escuro.
static func corner_ink(i: int) -> Color:
	return corner_color(i).lerp(UIColors.TEXT, 0.45)


## Legenda dos corners: "■ Fulano   ■ Beltrano" (o primeiro número é sempre do vermelho).
static func legend(name_a: String, name_b: String) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S2)
	var names := [name_a, name_b]
	for i in 2:
		var item := UIKit.hbox(6)
		var sw := ColorRect.new()
		sw.color = corner_color(i)
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(sw)
		var l := UIKit.label(String(names[i]), "Caps")
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.add_child(l)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(item)
	return h


## Barra dividida: o vermelho cresce da esquerda, o azul da direita, na proporção dos dois.
class DuelBar:
	extends Control
	var a := 0.0
	var b := 0.0
	var split := 0.5
	var _tw: Tween

	func _init(h: int = 6) -> void:
		custom_minimum_size = Vector2(0, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(x: float, y: float) -> void:
		if is_equal_approx(x, a) and is_equal_approx(y, b):
			return
		a = x
		b = y
		var to := 0.5 if a + b <= 0.0 else clampf(a / (a + b), 0.06, 0.94)
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if Anim.on() and is_inside_tree():
			_tw = create_tween()
			_tw.tween_property(self, "split", to, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_tw.parallel().tween_method(func(_k: float): queue_redraw(), 0.0, 1.0, 0.3)
		else:
			split = to
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gap := 3.0
		var x := roundf((w - gap) * split)
		var idle := a + b <= 0.0
		var ca := UIColors.SURFACE_3 if idle else (FightHud.corner_color(0) if a >= b else FightHud.corner_color(0).darkened(0.45))
		var cb := UIColors.SURFACE_3 if idle else (FightHud.corner_color(1) if b >= a else FightHud.corner_color(1).darkened(0.45))
		draw_rect(Rect2(0, 0, x, h), ca)
		draw_rect(Rect2(x + gap, 0, w - x - gap, h), cb)


## Uma linha da comparação: valor do vermelho, rótulo, valor do azul e a barra dividida.
class StatRow:
	extends VBoxContainer
	var key := ""
	var la: Label
	var lb: Label
	var bar: FightHud.DuelBar

	func _init(k: String, caption: String, side_w: int = 120) -> void:
		key = k
		add_theme_constant_override(&"separation", 4)
		var r := UIKit.hbox(8)
		la = UIKit.label("0", "H3")
		la.custom_minimum_size.x = side_w
		la.add_theme_font_override(&"font", DataTable.tabular_font())
		r.add_child(la)
		var n := UIKit.label(caption, "Caps")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		r.add_child(n)
		lb = UIKit.label("0", "H3")
		lb.custom_minimum_size.x = side_w
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lb.add_theme_font_override(&"font", DataTable.tabular_font())
		r.add_child(lb)
		add_child(r)
		bar = FightHud.DuelBar.new(6)
		add_child(bar)

	func set_stats(sa: Dictionary, sb: Dictionary) -> void:
		var va := FightHud.value(key, sa)
		var vb := FightHud.value(key, sb)
		la.text = FightHud.text(key, sa)
		lb.text = FightHud.text(key, sb)
		la.add_theme_color_override(&"font_color", UIColors.TEXT if va >= vb and va > 0.0 else UIColors.MUTED)
		lb.add_theme_color_override(&"font_color", UIColors.TEXT if vb >= va and vb > 0.0 else UIColors.MUTED)
		bar.set_values(va, vb)


## No quadro de acertos o lado representa o autor dos golpes. A escala é
## única para as seis contagens. Nunca usa os valores de lesão do adversário.
class Targets:
	extends BodyMap
	const REGIONS := ["Cabeça", "Tronco", "Pernas"]
	var _hits: Array = []

	func set_hits(a: Dictionary, b: Dictionary) -> void:
		var hits := []
		for side: Dictionary in [a, b]:
			hits.append([int(side.get("head", 0)), int(side.get("body", 0)), int(side.get("legs", 0))])
		if hits != _hits:
			_hits = hits
			queue_redraw()


	func _draw() -> void:
		if _hits.is_empty() or size.x < 200.0:
			return
		var mid := size.x * 0.5
		var width := minf(96.0, size.x * 0.19)
		var span := mid - width - 14.0
		var high := maxi(1, maxi(_hits[0].max(), _hits[1].max()))
		draw_rect(Rect2(Vector2.ZERO, size), UIColors.INK)
		draw_string(_font, Vector2(0, 28), I18n.t("Acertos por alvo").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, UIColors.ON_INK)
		for i in 2:
			var ink := FightHud.corner_color(i).lightened(0.17)
			var x := width * 0.5 if i == 0 else size.x - width * 0.5
			draw_rect(Rect2(x - width * 0.5, 0, width, 4), ink)
			var tint: Array[Color] = []
			for j in 3:
				var value := int(_hits[i][j])
				var share := float(value) / high
				tint.append(NEUTRAL.lerp(ink, sqrt(share)))
				var y := 62.0 + j * 48.0
				var left := width if i == 0 else size.x - width - 50.0
				draw_string(_font, Vector2(left, y), str(value), HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 50, 24, UIColors.ON_INK)
				if i == 0:
					var caption := I18n.t(REGIONS[j]).to_upper()
					draw_string(_font, Vector2(width, y), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x - width * 2, 19, UIColors.ON_INK_MUTED)
				draw_rect(Rect2(width if i == 0 else mid + 14.0, y + 7, span, 7), UIColors.INK_LINE)
				if value > 0:
					draw_rect(Rect2(width if i == 0 else size.x - width - share * span, y + 7, share * span, 7), ink)
			var scale_k := minf(width / 144.0, 0.54)
			draw_set_transform(Vector2(x, 16), 0, Vector2(scale_k, scale_k))
			_shape(tint[0], tint[1], tint[2])
			draw_set_transform(Vector2.ZERO)


## Rastro dos últimos segundos, em coordenadas normalizadas da lona.
## Os pontos são estimativas a partir de distância, profundidade e pressão
## dos lances já entregues à tela, sem antecipar a próxima decisão do motor.
class FloorMap:
	extends Control
	var ring := false
	var marks: Array = []
	var status: Label
	var detail: Label
	var names: Array

	func _init(corners: Array, ropes: bool) -> void:
		names = corners
		ring = ropes
		custom_minimum_size.y = 208
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var captions := UIKit.vbox(UITokens.S1)
		add_child(captions)
		captions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		captions.offset_left = 218
		captions.offset_right = -10
		captions.alignment = BoxContainer.ALIGNMENT_CENTER
		status = UIKit.label(I18n.t("Centro livre"), "H3", true)
		detail = UIKit.label("", "Small", true)
		captions.add_child(UIKit.label(I18n.t("Posição estimada"), "Caps"))
		captions.add_child(status)
		captions.add_child(detail)

	func receive(b: Dictionary) -> void:
		var time := float(b.get("t", 0.0))
		var z := String(b.get("pos", "solto"))
		var moving := z == "solto"
		var gap: float = [0.38, 0.28, 0.17][clampi(int(b.get("dist", 1)), 0, 2)] if moving else 0.085
		var center := clampf(float(b.get("space", 0.0)), -1.0, 1.0)
		if bool(b.get("cage", false)):
			center = signf(center) if absf(center) > 0.15 else (1.0 if int(b.get("control", 0)) == 0 else -1.0)
		var depth := float(b.get("lane", 0.0)) * 0.29 * (1.0 - 0.50 * absf(center)) if moving else 0.0
		var x := center * (0.83 - gap)
		var mark := [time, Vector2(x - gap, depth), Vector2(x + gap, -depth)]
		if not marks.is_empty() and is_equal_approx(float(marks.back()[0]), time):
			marks.pop_back()
		marks.append(mark)
		while marks.size() > 14 or time - float(marks[0][0]) > 40.0:
			marks.pop_front()
		var side := int(b.get("mover", -1))
		var label := I18n.t("Centro livre")
		var hint := I18n.t("Estudo à distância")
		if z == "chao":
			side = int(b.get("top", -1))
			label = I18n.t("Por cima")
			hint = String(FightEngine.GPOS_NAME.get(b.get("g", ""), I18n.t("No chão")))
		elif z == "clinch":
			side = int(b.get("control", -1))
			label = I18n.t("Clinch na grade") if b.get("cage", false) else I18n.t("Clinch")
			hint = I18n.t("Disputa de pegada")
		elif b.get("move", "") in ["cortar", "recuar"]:
			label = I18n.t("Pressão na grade") if b.get("cage", false) else I18n.t("Corta a saída")
			hint = I18n.t("Avança sobre o rival")
		else:
			var edge := float(b.get("angle", 0.0))
			side = (0 if edge > 0.0 else 1) if absf(edge) > 0.24 else -1
			if side >= 0:
				label = I18n.t("Melhor ângulo")
				hint = I18n.t("Sai pela lateral")
		status.text = label
		detail.text = (String(names[side]) + "\n" if side in [0, 1] else "") + hint
		detail.add_theme_color_override(&"font_color", FightHud.corner_color(side).lerp(UIColors.ON_INK, 0.52) if side in [0, 1] else UIColors.ON_INK_MUTED)
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(104.0, size.y * 0.5)
		var sides := 4 if ring else 8
		var border := PackedVector2Array()
		for i in sides + 1:
			border.append(center + Vector2.from_angle(TAU * (i + 0.5) / sides) * 89.0 / cos(PI / sides))
		draw_rect(Rect2(Vector2.ZERO, size), UIColors.INK)
		draw_polyline(border, UIColors.ON_INK_MUTED, 3.0, true)
		draw_arc(center, 46.0, 0.0, TAU, 40, UIColors.INK_LINE, 2.0, true)
		for i in 2:
			if marks.is_empty():
				continue
			var point := center + 89.0 * Vector2(marks[0][i + 1])
			var color := FightHud.corner_color(i)
			for k in range(1, marks.size()):
				var to := center + 89.0 * Vector2(marks[k][i + 1])
				draw_line(point, to, Color(color, 0.18 + 0.7 * k / marks.size()), 5.0, true)
				point = to
			draw_circle(point, 9.0, UIColors.ON_INK, true, -1.0, true)
			draw_circle(point, 7.0, color, true, -1.0, true)


## A comparação completa (todas as linhas de ROWS, ou só as de `keys`).
class StatPanel:
	extends VBoxContainer
	var rows: Array = []
	var targets: FightHud.Targets

	func _init(keys: Array = [], side_w: int = 120) -> void:
		add_theme_constant_override(&"separation", UITokens.S2)
		if keys.is_empty():
			targets = FightHud.Targets.new()
			targets.custom_minimum_size.y = 192
			targets.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(targets)
		for r: Array in FightHud.ROWS:
			if targets != null and r[0] in ["head", "body", "legs"]:
				continue
			if not keys.is_empty() and not keys.has(r[0]):
				continue
			var row := FightHud.StatRow.new(String(r[0]), I18n.t(String(r[1])), side_w)
			rows.append(row)
			add_child(row)

	func set_stats(sa: Dictionary, sb: Dictionary) -> void:
		if targets != null:
			targets.visible = sa.has("head") and sb.has("head")
			if targets.visible:
				targets.set_hits(sa, sb)
		for row: FightHud.StatRow in rows:
			# As lutas antigas não registravam a qualidade de cada contato.
			row.visible = row.key not in ["clean", "glance", "hurt", "pressure", "escapes", "sub_lock", "counters", "linked"] or (sa.has(row.key) and sb.has(row.key))
			if row.key in ["intercepts", "turns", "rides"]:
				row.visible = maxf(float(sa.get(row.key, 0)), float(sb.get(row.key, 0))) > 0.0
			if row.visible:
				row.set_stats(sa, sb)


## Linha de números do placar, sempre à vista: golpes, quedas e controle da luta inteira.
class MiniLine:
	extends HBoxContainer
	var cells: Array = [] # [chave, Label vermelho, Label azul]

	func _init() -> void:
		add_theme_constant_override(&"separation", 0)
		var items := [["sig", "Golpes"], ["td", "Quedas"], ["ctrl", "Controle"]]
		for i in items.size():
			if i > 0:
				var sep := ColorRect.new()
				sep.color = UITokens.HAIRLINE
				sep.custom_minimum_size = Vector2(2, 22)
				sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				add_child(sep)
			var cell := UIKit.hbox(6)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.alignment = BoxContainer.ALIGNMENT_CENTER
			var la := UIKit.label("0", "H3")
			la.add_theme_font_override(&"font", DataTable.tabular_font())
			la.add_theme_font_size_override(&"font_size", UITokens.F_META)
			var cap := UIKit.label(String(items[i][1]), "Caps")
			var lb := UIKit.label("0", "H3")
			lb.add_theme_font_override(&"font", DataTable.tabular_font())
			lb.add_theme_font_size_override(&"font_size", UITokens.F_META)
			cell.add_child(la)
			cell.add_child(cap)
			cell.add_child(lb)
			add_child(cell)
			cells.append([String(items[i][0]), la, lb])

	func set_stats(sa: Dictionary, sb: Dictionary) -> void:
		for c: Array in cells:
			var key: String = c[0]
			var va := FightHud.value(key, sa)
			var vb := FightHud.value(key, sb)
			var la: Label = c[1]
			var lb: Label = c[2]
			la.text = Fmt.elapsed(va) if key == "ctrl" else str(int(va))
			lb.text = Fmt.elapsed(vb) if key == "ctrl" else str(int(vb))
			la.add_theme_color_override(&"font_color", FightHud.corner_ink(0) if va > vb else (UIColors.TEXT if va == vb and va > 0.0 else UIColors.MUTED))
			lb.add_theme_color_override(&"font_color", FightHud.corner_ink(1) if vb > va else (UIColors.TEXT if va == vb and vb > 0.0 else UIColors.MUTED))


## Bolinhas dos rounds no placar: os que passaram, o atual e os que faltam.
class Pips:
	extends Control
	var total := 3
	var current := 1
	var over := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_round(n: int, of: int, done: bool = false) -> void:
		current = n
		total = of
		over = done
		custom_minimum_size.x = of * 16.0 - 6.0
		queue_redraw()

	func _draw() -> void:
		var w := total * 16.0 - 6.0
		var x0 := (size.x - w) * 0.5
		for i in total:
			var col := UIColors.SURFACE_3
			if i + 1 < current or (over and i + 1 <= current):
				col = UIColors.MUTED
			elif i + 1 == current:
				col = UIColors.GOLD
			draw_rect(Rect2(x0 + i * 16.0, 2, 10, 6), col)


## Uma linha por atleta, com uma coluna provisória para o round ao vivo.
## As notas fechadas vêm da transmissão. O cartão oficial só aparece no fim.
class LiveCard:
	extends GridContainer
	var totals := [0, 0]
	var live_cells: Array[Label] = []
	var sums: Array[Label] = []

	func _init(names: Array, closed: Array, rounds: int) -> void:
		columns = rounds + 2
		add_theme_constant_override(&"h_separation", 6)
		add_theme_constant_override(&"v_separation", 5)
		var tag := UIKit.label(I18n.t("Projeção"), "Caps")
		tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(tag)
		for r in rounds + 1:
			var title := UIKit.label(I18n.t("Total") if r == rounds else "R%d" % (r + 1), "Caps")
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if r == closed.size():
				title.add_theme_color_override(&"font_color", UIColors.GOLD)
			add_child(title)
		for i in 2:
			var athlete := UIKit.hbox(10)
			var stripe := ColorRect.new()
			stripe.color = FightHud.corner_color(i)
			stripe.custom_minimum_size = Vector2(5, 40)
			athlete.add_child(stripe)
			var name_label := UIKit.label(String(names[i]), "H3")
			name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			name_label.uppercase = true
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			athlete.add_child(name_label)
			add_child(athlete)
			for r in rounds + 1:
				var cell := UIKit.label("–", "H3" if r == rounds else "Small")
				cell.custom_minimum_size.x = 68 if r == rounds else 40
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cell.add_theme_font_override(&"font", DataTable.tabular_font())
				add_child(cell)
				if r == rounds:
					sums.append(cell)
					cell.add_theme_color_override(&"font_color", FightHud.corner_ink(i))
				elif r == closed.size():
					live_cells.append(cell)
					cell.add_theme_color_override(&"font_color", UIColors.GOLD)
				elif r < closed.size():
					totals[i] += int(closed[r][i])
					cell.text = str(closed[r][i])
				else:
					cell.add_theme_color_override(&"font_color", UIColors.MUTED)

	func set_stats(a: Dictionary, b: Dictionary) -> void:
		var started := maxf(FightHud.weight(a), FightHud.weight(b)) >= 1.0
		var estimate := FightHud.broadcast_round(a, b) if started else [0, 0]
		for i in 2:
			live_cells[i].text = str(estimate[i]) if started else "–"
			sums[i].text = str(int(totals[i]) + int(estimate[i])) if started or totals[i] > 0 else "–"


## Tabela de cartões round a round. `names`: rótulo de cada linha (os juízes, ou "Transmissão").
## `per_row`: para cada linha, a lista de [nota A, nota B] por round. Rounds que não chegaram a
## acontecer ficam com um traço. Devolve o VBox; as linhas ficam em meta "rows" para revelar.
static func cards_table(names: Array, per_row: Array, rounds: int, pending_round: int = -1) -> VBoxContainer:
	var v := UIKit.vbox(2)
	# Cinco rounds: células mais estreitas e letra menor, para caber na coluna do celular deitado.
	var tight := rounds > 3
	var cw := 50 if tight else 62
	var tw := 70 if tight else 82
	var head := UIKit.hbox(0)
	var hn := UIKit.label("", "Caps")
	hn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hn)
	for r in rounds:
		var hl := UIKit.label("R%d" % (r + 1), "Caps")
		hl.custom_minimum_size.x = cw
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(hl)
	var ht := UIKit.label("Total", "Caps")
	ht.custom_minimum_size.x = tw
	ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(ht)
	v.add_child(UIKit.margin(head, 14, 0, 14, 0))
	var rows: Array = []
	for j in names.size():
		var cards: Array = per_row[j] if j < per_row.size() else []
		var p := PanelContainer.new()
		p.theme_type_variation = "CardFlat"
		var row := UIKit.hbox(0)
		row.custom_minimum_size.y = 36
		var nm := UIKit.label(String(names[j]), "Meta" if tight else "Small")
		nm.add_theme_color_override(&"font_color", UIColors.TEXT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(nm)
		var tot := [0, 0]
		for r in rounds:
			var cell := UIKit.label("–", "Meta")
			cell.custom_minimum_size.x = cw
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_theme_font_override(&"font", DataTable.tabular_font())
			if tight:
				cell.add_theme_font_size_override(&"font_size", UITokens.F_CAPTION)
			if r < cards.size():
				var c: Array = cards[r]
				var ca := int(c[0])
				var cb := int(c[1])
				tot[0] += ca
				tot[1] += cb
				cell.text = "%d-%d" % [ca, cb]
				cell.add_theme_color_override(&"font_color", corner_ink(0) if ca > cb else (corner_ink(1) if cb > ca else UIColors.TEXT))
			elif r == pending_round:
				cell.text = "…"
			row.add_child(cell)
		var tl := UIKit.label("%d-%d" % [tot[0], tot[1]] if not cards.is_empty() else "–", "H3")
		tl.custom_minimum_size.x = tw
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tl.add_theme_font_override(&"font", DataTable.tabular_font())
		if tot[0] != tot[1]:
			tl.add_theme_color_override(&"font_color", corner_ink(0) if tot[0] > tot[1] else corner_ink(1))
		row.add_child(tl)
		p.add_child(row)
		v.add_child(p)
		rows.append(p)
	v.set_meta(&"rows", rows)
	return v


## Placar da transmissão até aqui: uma linha, com os rounds já fechados.
static func broadcast_cards(round_stats: Array, upto: int) -> Array:
	var out: Array = []
	for r in mini(upto, round_stats.size()):
		var rs: Array = round_stats[r]
		out.append(broadcast_round(rs[0], rs[1]))
	return out


## Comparação dos números finais de uma luta (totais guardados no resultado).
static func totals_panel(b: Bout) -> Control:
	var st: Array = b.result.get("stats", [])
	if st.size() < 2:
		return null
	var p := StatPanel.new()
	p.set_stats(st[0], st[1])
	var per: Array = b.result.get("rstats", [])
	if per.size() < 2:
		return p
	# Luta inteira ou round a round, como a ficha do UFCStats.
	var box := UIKit.vbox(UITokens.S2)
	var options := [["luta", I18n.t("Luta")]]
	for i in per.size():
		options.append([str(i), I18n.t("R%d") % (i + 1)])
	box.add_child(UIKit.segment(options, "luta", func(key: String) -> void:
		if key == "luta":
			p.set_stats(st[0], st[1])
		else:
			var r: Array = per[clampi(key.to_int(), 0, per.size() - 1)]
			p.set_stats(r[0], r[1])))
	box.add_child(p)
	return box


## Cada coluna representa o tempo de luta, inclusive quando o último
## trecho é curto. À direita do gongo fica a parte que não foi disputada.
class PaceChart:
	extends Control
	var rounds: Array
	var selected := 0
	var font := BrandLogo.font(700, 78)

	func _init(data: Array) -> void:
		rounds = data
		selected = data.size() - 1
		custom_minimum_size.y = 226
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func select(key: String) -> void:
		selected = clampi(key.to_int(), 0, rounds.size() - 1)
		queue_redraw()

	func _label(text: String, x: float, y: float, w: float, color: Color, px := 20) -> void:
		draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, w, px, color)

	func _draw() -> void:
		if rounds.is_empty() or size.x < 120:
			return
		var row: Array = rounds[selected]
		if row.size() < 5:
			return
		var width := size.x - 24.0
		var step := width / 10.0
		var high := 3
		for k in range(3, row.size()):
			high = maxi(high, int(row[k]))
		draw_rect(Rect2(Vector2.ZERO, size), UIColors.INK)
		for k in 10:
			var x := 12.0 + k * step
			var index := 3 + 2 * k
			if index + 1 >= row.size():
				continue
			draw_rect(Rect2(x + 1, 9, step - 2, 112), UIColors.INK_LINE.darkened(0.37))
			for side in 2:
				var hits := int(row[index + side])
				if hits == 0:
					continue
				var h := 34.0 * hits / high
				var color := FightHud.corner_color(side).lightened(0.16)
				draw_rect(Rect2(x + 3, 64 - h if side == 0 else 66, step - 6, h), color)
				_label(str(hits), x, 60 - h if side == 0 else 83 + h, step, UIColors.ON_INK, 17)
		draw_line(Vector2(12, 65), Vector2(width + 12, 65), UIColors.ON_INK_MUTED, 1.0)
		for k in 6:
			_label("%d:00" % k, 12 + k * step * 2 - 24 if k > 0 and k < 5 else (0 if k == 0 else size.x - 48), 143, 48, UIColors.ON_INK_MUTED, 17)
		var seconds := maxi(1, int(row[0] + row[1] + row[2]))
		var names := [I18n.t("Em pé"), I18n.t("Clinch"), I18n.t("Chão")]
		var colors := [Color("F4F4F5"), Color("F0B347"), Color("6CC9B4")]
		var offset := 12.0
		for j in 3:
			var part := width * int(row[j]) / seconds
			draw_rect(Rect2(offset, 154, part, 10), colors[j])
			offset += part
			_label(names[j], 12 + j * width / 3, 187, width / 3, colors[j])
			_label(Fmt.elapsed(float(row[j])), 12 + j * width / 3, 215, width / 3, UIColors.ON_INK, 24)


static func pace_panel(rounds: Array, a: String, b: String) -> Control:
	var box := UIKit.vbox(UITokens.S1)
	var chart := PaceChart.new(rounds)
	var options := []
	for i in rounds.size():
		options.append([str(i), I18n.t("R%d") % (i + 1)])
	box.add_child(UIKit.label(I18n.t("Ritmo da luta"), "Section"))
	if options.size() > 1:
		box.add_child(UIKit.segment(options, str(chart.selected), chart.select))
	box.add_child(legend(a, b))
	box.add_child(chart)
	box.add_child(UIKit.label(I18n.t("Golpes certos a cada 30 segundos e tempo em cada posição."), "Meta", true))
	return box
