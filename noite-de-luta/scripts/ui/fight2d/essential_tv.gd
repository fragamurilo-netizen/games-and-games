extends RefCounted
## A transmissão enxuta (4.63). Com a luta no ar fica só o que a imagem não conta: quem são, o round e o tempo. O resto
## entra um de cada vez, por poucos segundos, sempre na mesma letra e no mesmo lugar, e sai.
## Serve às duas vistas, ao controle de jogo e ao boxe. Só lê o palco: não guarda estado e não gasta sorteio.
## `AppSettings.tv_full` devolve o pacote completo (placas, abas de números e papeleta da cabine).
## Aqui mora o desenho da transmissão do jogo. Com um pacote da Oficina no ar (`TvSkin.now().own`) cada gráfico passa a vez
## para TvBoards, que o desenha com as cores, a letra e o modelo do pacote.
const Boards := preload("res://scripts/ui/fight2d/tv_boards.gd")
const Ink := preload("res://scripts/ui/fight2d/tv_ink.gd")
const Runs := preload("res://scripts/ui/fight2d/broadcast_score.gd")
const NIGHT := Color(0.022, 0.025, 0.031)
const PLATE := Color(0.052, 0.057, 0.068)
const SNOW := Color(0.965, 0.97, 0.98)
const GOLD := Color("#E7BE62")
const LATE := Color("#FF6A5C")
## Distância da borda, fração da altura: a mesma área segura de um televisor.
const SAFE := 0.045
## Segundos de cada coisa no ar.
const NAME_S := 4.2
const STATS_S := 3.6
## O intervalo abre limpo no córner; os números entram depois destes segundos.
const STATS_AT := 1.0
const FINISH_S := 4.4
## Na volta de cada round, o selo do canal de um pacote fica por este tempo.
const MARK_S := 5.0
## Na volta de cada round a linha do placar diz o round por este tempo. Depois volta a dizer que luta é.
const ROUND_S := 4.2
## No celular a linha da categoria sai depois destes segundos de round.
const LINE_S := 12.0
## Medidas do placar: altura, a cor do calção e o selo do ranking.
const HIGH := 38.0
const TAB := 10.0
const BADGE := 19.0


static func corner(i: int) -> Color:
	return TvSkin.now().corner(i)


## A transmissão desta luta: o pacote do jogador ou, sem ele, o da competição.
static func tune(stage: FightStage2D) -> TvSkin:
	TvSkin.on_air = TvPackage.skin(stage._look.get("real", {}))
	return TvSkin.on_air


## Uma escala só para tudo. No celular deitado a letra não encolhe junto com a tela.
static func unit(w: float, h: float) -> float:
	return minf(clampf(minf(h / 720.0, w / 640.0), 0.74, 3.2), w / 430.0)


## Espaço que o placar ocupa embaixo, do pé da tela até o topo dele, com uma folga.
static func foot(w: float, h: float) -> float:
	var s := TvSkin.now()
	if s.own:
		return h * SAFE + (0.0 if s.high_up else float(Boards.TALL[s.board]) * s.size + 12.0) * unit(w, h)
	return h * SAFE + 50.0 * unit(w, h)


## O mesmo, no alto, quando o placar sobe para dar o pé da tela aos dedos.
static func head(w: float, h: float) -> float:
	var s := TvSkin.now()
	if s.own:
		return h * SAFE * 0.6 + (float(Boards.TALL[s.board if s.board != "pontas" else "barra"]) * s.size + 10.0) * unit(w, h)
	return h * SAFE * 0.6 + 48.0 * unit(w, h)


static func _line(ci: CanvasItem, font: Font, at: Vector2, words: String, px: int, ink: Color) -> void:
	ci.draw_string(font, at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


static func _mid(ci: CanvasItem, font: Font, box: Rect2, words: String, px: int, ink: Color) -> void:
	var wide := UfcTv.tw(font, words, px)
	_line(ci, font, Vector2(box.get_center().x - wide * 0.5, box.get_center().y + px * 0.35), words, px, ink)


# --- Placar -------------------------------------------------------------------------------

## Uma peça só no pé da tela, como na transmissão de verdade: nome, a cor do calção, a marca da noite, o relógio, os rounds,
## a cor do calção, nome. Embaixo dela, numa linha pequena, que luta é esta.
## `d`: {a, b, r, clock, rounds, title, tags: [posição no ranking ou "C", ...], kits: [cor, cor], mark: textura, line, gas: [0..1, 0..1],
## burst: [0..1, 0..1], mine}. Sem `gas` some a linha de fôlego, que é coisa de quem está lutando ou no córner. Com `age` (segundos
## desde a volta do round) a peça abre do relógio para fora e a linha de baixo diz primeiro qual é o round.
## `top`: no alto, para o toque ter o pé da tela inteiro.
static func score(ci: CanvasItem, w: float, h: float, d: Dictionary, k: float = 1.0, top: bool = false, inset: Vector2 = Vector2.ZERO) -> Rect2:
	var u := unit(w, h)
	var s := TvSkin.now()
	if s.own:
		return Boards.score(ci, w, h, d, s, u * s.size, k, top, inset)
	var high := HIGH * u
	# Em pé não cabe tudo: ficam os nomes, o relógio e o round.
	var slim := w < 600.0 * u
	var mark: Texture2D = null if slim else d.get("mark") as Texture2D
	var mark_w := minf(20.0 * u * OrgMarks.aspect(mark), 58.0 * u) if mark != null else 0.0
	var total := int(d.get("rounds", 0))
	var bars := total if total >= 2 and total <= 5 and not slim else 0
	var chip_w := 30.0 * u
	var rounds_w := chip_w + maxi(0, bars - 1) * 8.5 * u
	var clock_px := roundi(25.0 * u)
	var clock := String(d.get("clock", ""))
	# O relógio reserva sempre a mesma largura: a peça não treme a cada segundo.
	var clock_w := Ink.wide(digits(), "0:00" if clock.length() <= 4 else "00:00", clock_px)
	var air := 17.0 * u if not slim else 11.0 * u
	var hub := air * 2.0 + clock_w + air * 0.8 + rounds_w + (mark_w + air if mark_w > 0.0 else 0.0)
	var names := [String(d.get("a", "")).to_upper(), String(d.get("b", "")).to_upper()]
	var tags: Array = d.get("tags", ["", ""])
	var fit := _cells(w, hub, u, names, tags)
	var cell := fit.x
	var px := int(fit.y)
	var wide := cell * 2.0 + hub
	var at := Vector2((w - wide) * 0.5, h * SAFE * 0.6 + inset.y if top else h - h * SAFE - inset.y - high)
	var box := Rect2(at, Vector2(wide, high))
	if k <= 0.0:
		return box
	var still := AppSettings.reduce_motion
	var age := 99.0 if still and float(d.get("age", 99.0)) > ROUND_S else float(d.get("age", 99.0))
	var hub_k := 1.0 if still else Ink.part(age / 0.40, 0.0, 1.0)
	var cell_k := 1.0 if still else Ink.part((age - 0.14) / 0.50, 0.0, 1.0)
	var name_k := 1.0 if still else clampf((age - 0.28) / 0.52, 0.0, 1.0)
	var gas: Array = d.get("gas", [])
	var burst: Array = d.get("burst", [])
	var mine := int(d.get("mine", -1))
	var title := bool(d.get("title", false))
	var kits := tabs(d.get("kits", []))
	var open := cell * cell_k
	var left := at.x + cell
	Ink.drop(ci, Rect2(left - open, at.y, hub + open * 2.0, high), u, 0.8 * k * minf(hub_k, 1.0))
	_wings(ci, Rect2(left, at.y, hub, high), cell, open, u, k, names, tags, kits, px, name_k, mine, 4.0 * u if gas.size() == 2 else 0.0)
	for i in 2 if gas.size() == 2 and open >= 1.0 else 0:
		# O fôlego esvazia na direção do relógio. O trecho claro é o que dá para gastar agora.
		var track := Rect2(left - open if i == 0 else left + hub, at.y + high - 4.0 * u, open, 4.0 * u)
		ci.draw_rect(track, Color(0, 0, 0, 0.46 * k))
		var full := clampf(float(gas[i]), 0.0, 1.0)
		var tint := LATE if full < 0.2 else (GOLD if full < 0.36 else corner(i))
		_bar(ci, track, full, i == 0, Color(tint.darkened(0.25), k))
		if burst.size() == 2:
			_bar(ci, track, full * clampf(float(burst[i]), 0.0, 1.0), i == 0, Color(tint.lightened(0.24), k))
		else:
			_bar(ci, track, full, i == 0, Color(tint, k))
	_hub(ci, Rect2(left, at.y, hub, high), d, u, k, hub_k, {"mark": mark, "mark_w": mark_w, "air": air, "clock_w": clock_w, "clock_px": clock_px, "chip": chip_w, "bars": bars, "title": title})
	var under := minf(19.0 * u, h * SAFE - 6.0 * u) if not top else 19.0 * u
	_line_under(ci, Rect2(left, at.y + high + 5.0 * u, hub, under), d, u, k, age, still, maxf(0.0, w - 20.0 * u))
	return box


## As chapas dos nomes, dos dois lados do miolo. Deixam a imagem passar: o miolo é que é cheio, e é ele que segura a leitura.
static func _wings(ci: CanvasItem, hub: Rect2, cell: float, open: float, u: float, k: float, names: Array, tags: Array, kits: Array[Color], px: int, name_k: float, mine: int = -1, foot_h: float = 0.0) -> void:
	if open < 1.0:
		return
	var high := hub.size.y
	var badge := BADGE * u
	var gap := 1.5 * u
	var tab := TAB * u
	for i in 2:
		var pane := Rect2(hub.position.x - open if i == 0 else hub.end.x, hub.position.y, open, high)
		var dark := Color(0.135, 0.145, 0.155, 0.80 * k)
		var pale := Color(0.235, 0.25, 0.265, 0.74 * k)
		if i == 0:
			Ink.four(ci, pane, dark, pale, pale, dark)
		else:
			Ink.four(ci, pane, pale, dark, dark, pale)
		ci.draw_rect(Rect2(pane.position, Vector2(pane.size.x, maxf(1.0, 1.2 * u))), Color(1, 1, 1, 0.16 * k))
		# A cor do calção encosta no meio: é por ela que se acha quem é quem na lona.
		ci.draw_rect(Rect2(hub.position.x - tab if i == 0 else hub.end.x, hub.position.y + 5.0 * u, tab * minf(1.0, open / (tab * 2.0)), high - 10.0 * u), Color(kits[i], k))
		var has := String(tags[i]) != ""
		var word := Ink.wide(letters(), names[i], px, gap)
		var all := word + (badge + 8.0 * u if has else 0.0)
		var mid := hub.position.x - cell + (cell - tab) * 0.5 if i == 0 else hub.end.x + tab + (cell - tab) * 0.5
		var x := mid - all * 0.5
		var y := hub.position.y + (high - foot_h) * 0.5
		if has and name_k > 0.2:
			_badge(ci, Rect2(x, y - badge * 0.5, badge, badge), String(tags[i]), u, k * clampf((name_k - 0.2) / 0.5, 0.0, 1.0))
		Ink.write(ci, letters(), Vector2(x + (badge + 8.0 * u if has else 0.0), y + px * 0.36), names[i], px,
			Color(0.93, 0.94, 0.95, k * (1.0 if mine < 0 or mine == i else 0.78)), name_k, gap, i == 0)


## Largura de cada chapa de nome e o tamanho da letra: os dois nomes saem iguais, e se um precisa encolher o outro acompanha.
static func _cells(w: float, hub: float, u: float, names: Array, tags: Array) -> Vector2:
	var px := roundi(17.5 * u)
	var gap := 1.5 * u
	var most := minf((w - 16.0 * u - hub) * 0.5, 210.0 * u)
	var cell := minf(136.0 * u, most)
	for i in 2:
		cell = maxf(cell, Ink.wide(letters(), names[i], px, gap) + ((BADGE + 8.0) * u if String(tags[i]) != "" else 0.0) + 34.0 * u)
	cell = minf(cell, most)
	for i in 2:
		px = mini(px, Ink.fit(letters(), names[i], px, cell - (TAB + 22.0) * u - ((BADGE + 8.0) * u if String(tags[i]) != "" else 0.0), gap))
	return Vector2(cell, px)


## A letra do placar: larga, aberta e de peso médio. Lê de longe sem gritar.
static func letters() -> Font:
	if _letters == null:
		_letters = Fonts.saira(510.0, 92.0)
	return _letters


static func digits() -> Font:
	if _digits == null:
		_digits = Fonts.saira(720.0, 94.0)
		_digits.opentype_features = {"tnum": 1}
	return _digits


static var _letters: FontVariation
static var _digits: FontVariation


## A cor de cada calção. Calções parecidos não dizem quem é quem: aí vale a cor do canto.
static func tabs(kits: Array) -> Array[Color]:
	if kits.size() != 2:
		return [corner(0), corner(1)]
	var a: Color = kits[0]
	var b: Color = kits[1]
	if Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.26:
		return [corner(0), corner(1)]
	return [Color(a, 1.0), Color(b, 1.0)]


## Posição no ranking em cinza, campeão em dourado. A letra é sempre escura.
static func _badge(ci: CanvasItem, r: Rect2, words: String, u: float, k: float) -> void:
	var champ := words in ["C", "IC"]
	ci.draw_rect(r, Color(GOLD if champ else Color(0.72, 0.735, 0.75), 0.96 * k))
	var px := Ink.fit(digits(), words, roundi(15.0 * u), r.size.x - 3.0 * u)
	Ink.center(ci, digits(), r, words, px, Color(0.07, 0.075, 0.085, k))


static func _hub_box(ci: CanvasItem, full: Rect2, open: float, u: float, k: float) -> void:
	var box := Rect2(full.get_center().x - full.size.x * 0.5 * open, full.position.y, full.size.x * open, full.size.y)
	var top := Color(0.105, 0.11, 0.118, 0.985 * k)
	var low := Color(0.040, 0.043, 0.048, 0.985 * k)
	Ink.four(ci, box, top, top, low, low)
	ci.draw_rect(Rect2(box.position, Vector2(box.size.x, maxf(1.0, 1.2 * u))), Color(1, 1, 1, 0.20 * k))


## O miolo: a marca da noite, o relógio e os rounds. Os que passaram são barras claras, o de agora é a etiqueta, os que faltam, barras apagadas.
static func _hub(ci: CanvasItem, full: Rect2, d: Dictionary, u: float, k: float, hub_k: float, m: Dictionary) -> void:
	_hub_box(ci, full, hub_k, u, k)
	if hub_k < 0.6:
		return
	var show := k * smoothstep(0.6, 1.0, hub_k)
	var mid := full.get_center().y
	var x := full.position.x + float(m.air)
	if m.mark != null and float(m.mark_w) > 0.0:
		var tall := float(m.mark_w) / OrgMarks.aspect(m.mark)
		var spot := Rect2(Vector2(x, mid - tall * 0.5).round(), Vector2(float(m.mark_w), tall).round())
		ci.draw_texture_rect(Ink.small(m.mark, spot.size), spot, false, Color(1, 1, 1, show))
		x += float(m.mark_w) + float(m.air)
	var clock := String(d.get("clock", ""))
	var secs := UfcTv._secs(clock)
	# Os dez segundos finais: os números ficam vermelhos.
	var px: int = m.clock_px
	var have := Ink.wide(digits(), clock, px)
	ci.draw_string(digits(), Vector2(x + (float(m.clock_w) - have) * 0.5, mid + px * 0.36).round(), clock, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(LATE if secs > 0 and secs <= 10 else SNOW, show))
	x += float(m.clock_w) + float(m.air) * 0.8
	var now := maxi(1, int(d.get("r", 1)))
	var count: int = m.bars
	var tall_bar := 21.0 * u
	for n in maxi(count, 1):
		if count == 0 or n + 1 == now:
			var chip := Rect2(x, mid - tall_bar * 0.5, m.chip, tall_bar)
			ci.draw_rect(chip, Color(GOLD if bool(m.title) else Color(0.70, 0.715, 0.73), 0.96 * show))
			Ink.center(ci, digits(), chip, "R%d" % now, roundi(14.5 * u), Color(0.07, 0.075, 0.085, show))
			x += float(m.chip) + 5.0 * u
		else:
			ci.draw_rect(Rect2(x, mid - tall_bar * 0.5, 3.5 * u, tall_bar), Color(0.62, 0.635, 0.65, (0.92 if n + 1 < now else 0.34) * show))
			x += 8.5 * u


## Que luta é esta, numa linha só. Na volta do round ela diz primeiro o round. `line_s`: no celular a letra é miúda, então ela
## fica esse tempo e sai. Sem altura para a linha (a janela pequena da mesa de trabalho), fica só o placar.
static func _line_under(ci: CanvasItem, slot: Rect2, d: Dictionary, u: float, k: float, age: float, still: bool, room: float) -> void:
	if slot.size.y < 13.0 * u:
		return
	var stays := String(d.get("line", "")).to_upper()
	if d.has("line_s"):
		k *= 1.0 - clampf((age - float(d.line_s)) / 0.4, 0.0, 1.0)
		if k <= 0.0:
			return
	var round_name := String(d.get("label", ""))
	if round_name.is_empty():
		round_name = I18n.t("ROUND %d") % maxi(1, int(d.get("r", 1)))
	var first := age < ROUND_S
	var words := round_name if first else stays
	if words.is_empty():
		return
	var px := roundi(12.5 * u)
	var gap := 1.3 * u
	var show := 1.0
	if not still:
		show = Ink.part((age - 0.50) / 0.42, 0.0, 1.0) if first else 1.0
		if first and stays.is_empty():
			show *= 1.0 - Ink.part((age - ROUND_S + 0.38) / 0.38, 0.0, 1.0)
	# A troca do round para a categoria é um apagar e acender da letra; a chapa fica.
	var ink_k := 1.0 if still or stays.is_empty() else clampf(absf(age - ROUND_S) / 0.22, 0.0, 1.0)
	var wide := minf(maxf(slot.size.x, Ink.wide(letters(), words, px, gap) + 24.0 * u), room)
	px = Ink.fit(letters(), words, px, wide - 14.0 * u, gap)
	var box := Rect2(slot.get_center().x - wide * 0.5, slot.position.y, wide, slot.size.y * show)
	ci.draw_rect(box, Color(0.085, 0.09, 0.10, 0.72 * k))
	if show > 0.7:
		var tint := GOLD if first and bool(d.get("title", false)) else Color(0.90, 0.91, 0.92)
		Ink.center(ci, letters(), Rect2(box.position, Vector2(wide, slot.size.y)), words, px, Color(tint, k * ink_k * smoothstep(0.7, 1.0, show)), 1.0, gap)


static func _bar(ci: CanvasItem, track: Rect2, value: float, from_right: bool, ink: Color) -> void:
	var r := track
	r.size.x *= value
	if from_right:
		r.position.x = track.end.x - r.size.x
	ci.draw_rect(r, ink)


## Acabou antes do gongo: o placar vira o aviso, por poucos segundos, no mesmo lugar. A cor de quem venceu varre a chapa.
static func finish(ci: CanvasItem, w: float, h: float, side: int, name: String, how: String, k: Vector2, lift: float = 0.0, when: String = "") -> void:
	if k.x <= 0.0 or k.y >= 1.0 or side not in [0, 1]:
		return
	var u := unit(w, h)
	if TvSkin.now().own:
		Boards.finish(ci, w, h, side, name, how, k, lift, when, TvSkin.now(), u * TvSkin.now().size)
		return
	var high := 44.0 * u
	var px := roundi(28.0 * u)
	var small := roundi(19.0 * u)
	var a := name.to_upper()
	var b := how.to_upper()
	var left := minf(Ink.wide(Ink.BOLD, a, px) + 40.0 * u, 268.0 * u)
	var tail := Ink.wide(UfcTv.num(), when, small) + 18.0 * u if when != "" else 0.0
	var right := Ink.wide(Ink.BOLD, b, px) + 36.0 * u + tail
	var fit := minf(1.0, w * 0.95 / (left + right))
	left *= fit
	right *= fit
	px = roundi(px * fit)
	small = roundi(small * fit)
	var fade := 1.0 - k.y
	var at := Vector2((w - left - right) * 0.5, h - h * SAFE - lift - high + 3.0 * u)
	var first := Ink.part(k.x, 0.0, 0.45)
	var second := Ink.part(k.x, 0.28, 0.85)
	Ink.drop(ci, Rect2(at, Vector2(left * first + right * second, high)), u, fade)
	Ink.plate(ci, Rect2(at + Vector2(left, 0), Vector2(right * second, high)), Color(NIGHT, 0.96 * fade))
	Ink.block(ci, Rect2(at, Vector2(left * first, high)), Color(corner(side), fade))
	var room := left - 22.0 * u
	var fs := Ink.fit(Ink.BOLD, a, px, room)
	Ink.center(ci, Ink.BOLD, Rect2(at, Vector2(left, high)), a, fs, Color(1, 1, 1, fade), clampf((k.x - 0.16) / 0.5, 0.0, 1.0))
	var body := Rect2(at + Vector2(left, 0), Vector2(right - tail * fit, high))
	Ink.center(ci, Ink.BOLD, body, b, px, Color(SNOW, fade), clampf((k.x - 0.42) / 0.5, 0.0, 1.0))
	if when != "":
		Ink.write(ci, UfcTv.num(), Vector2(body.end.x - 4.0 * u, at.y + high * 0.5 + small * 0.35), when, small, Color(0.72, 0.75, 0.80, fade), clampf((k.x - 0.6) / 0.4, 0.0, 1.0))
	Ink.gleam(ci, Rect2(at, Vector2(left + right, high)), (k.x - 0.5) / 0.5, 0.22 * fade)


# --- Nome embaixo -------------------------------------------------------------------------

## Nome e uma linha, sem caixa: um escurecido suave no canto de baixo dá leitura sem tapar a imagem. A barra na cor do canto
## sobe, a etiqueta abre, o nome acende letra por letra. `k` é (abertura, saída). `nation` põe a bandeira na linha.
static func lower(ci: CanvasItem, w: float, h: float, k: Vector2, tint: Color, name: String, line: String, right: bool = false, lift: float = 0.0, kicker: String = "", nation: String = "", badge: Color = Color.TRANSPARENT) -> void:
	if k.x <= 0.0 or k.y >= 1.0 or name.is_empty():
		return
	var u := unit(w, h)
	if TvSkin.now().own:
		Boards.lower(ci, w, h, k, tint, name, line, right, lift, kicker, nation, badge, TvSkin.now(), u)
		return
	var font := Ink.BOLD
	var fade := 1.0 - k.y
	var room := w * (0.52 if w > h else 0.86)
	var px := Ink.fit(font, name, roundi(56.0 * u), room)
	var small := roundi(22.0 * u)
	var flag_w := small * 1.62 if Ink.has_flag(nation) else 0.0
	line = Runs.fit_text(UfcTv.mid(), line, small, room - flag_w).text
	var base := h - h * SAFE - lift - 6.0 * u
	var chip := roundi(17.0 * u)
	var chip_h := chip * 1.24
	var tall := px * 0.80 + (small * 1.50 if line != "" else 0.0) + (chip_h + 9.0 * u if kicker != "" else 0.0)
	var far := w * (0.66 if w > h else 1.12)
	var up := tall + 130.0 * u
	Ink.veil(ci, Rect2(w - far if right else 0.0, h - up - lift * 0.5 - h * SAFE, far, up + lift * 0.5 + h * SAFE), right, 0.86 * minf(1.0, k.x * 2.2) * fade)
	# Na saída tudo recua para trás da barra.
	var slide := 0.0 if AppSettings.reduce_motion else k.y * k.y * 26.0 * u * (1.0 if right else -1.0)
	var edge := w * 0.05
	var x := (w - edge if right else edge) + slide
	var grow := Ink.part(k.x, 0.0, 0.42)
	var bar := Rect2(x - (5.0 * u if right else 0.0), base - tall * grow, 5.0 * u, (tall + 3.0 * u) * grow)
	Ink.block(ci, bar, Color(tint, fade))
	var y := base - tall
	var tx := x - 17.0 * u if right else x + 17.0 * u
	if kicker != "":
		# Posição no ranking em claro, campeão em dourado. Quem vence leva a cor do próprio canto.
		var back := badge if badge.a > 0.0 else (SNOW if kicker[0] == "#" else GOLD)
		Ink.chip(ci, Vector2(tx, y), kicker, chip, Color(back, fade), Color(NIGHT if back.get_luminance() > 0.36 else SNOW, fade), clampf((k.x - 0.16) / 0.5, 0.0, 1.0), right)
		y += chip_h + 9.0 * u
	y += px * 0.74
	var wide := Ink.wide(font, name, px)
	var nx := tx - wide if right else tx
	var lit := clampf((k.x - 0.20) / 0.62, 0.0, 1.0)
	Ink.write(ci, font, Vector2(nx, y + 2.0 * u), name, px, Color(0, 0, 0, 0.34 * fade), lit, 0.0, right)
	Ink.write(ci, font, Vector2(nx, y), name, px, Color(SNOW, fade), lit, 0.0, right)
	if line == "":
		return
	y += px * 0.06 + small * 1.38
	var last := clampf((k.x - 0.42) / 0.55, 0.0, 1.0)
	var lw := Ink.wide(UfcTv.mid(), line, small)
	var lx := tx - lw - flag_w if right else tx
	if flag_w > 0.0:
		var flag := Vector2(small * 1.30, small * 0.87)
		Ink.flag(ci, nation, Rect2(Vector2(lx, y - small * 0.80), flag), fade * smoothstep(0.1, 0.6, last))
		lx += flag_w
	Ink.write(ci, UfcTv.mid(), Vector2(lx, y), line, small, Color(0.86, 0.88, 0.92, fade), last, 0.0, right)


# --- Legenda ------------------------------------------------------------------------------

## Fala de quem não tem voz gravada, como a legenda de um programa: branca, no pé, sem caixa.
static func subtitle(ci: CanvasItem, w: float, h: float, words: String, who: String, tint: Color, k: float, lift: float = 0.0) -> void:
	if k <= 0.0 or words.is_empty():
		return
	var u := unit(w, h)
	var s := TvSkin.now()
	var font: Font = Fonts.ui(620, 88)
	var px := roundi((27.0 if w > h else 30.0) * u * float(s.pick("legenda_tam", 1.0)))
	var room := w * (0.70 if w > h else 0.9)
	var lines := fold(font, words, px, room)
	while lines.size() > 2 and px > 12:
		px -= 1
		lines = fold(font, words, px, room)
	if s.own:
		Boards.subtitle(ci, w, h, lines, font, px, who, tint, k, lift, s, u)
		return
	var gap := px * 1.24
	var y := h - h * SAFE - lift - (lines.size() - 1) * gap - px * 0.3
	if who != "":
		var tag := roundi(px * 0.72)
		var tw := UfcTv.tw(UfcTv.mid(), who, tag)
		var at := Vector2((w - tw) * 0.5, y - px * 1.16)
		ci.draw_string_outline(UfcTv.mid(), at.round(), who, HORIZONTAL_ALIGNMENT_LEFT, -1, tag, maxi(3, roundi(4.0 * u)), Color(0, 0, 0, 0.72 * k))
		_line(ci, UfcTv.mid(), at, who, tag, Color(tint.lightened(0.5), k))
	for line in lines:
		var at := Vector2((w - UfcTv.tw(font, line, px)) * 0.5, y)
		ci.draw_string_outline(font, at.round(), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, roundi(6.0 * u)), Color(0, 0, 0, 0.66 * k))
		_line(ci, font, at, line, px, Color(1, 1, 1, k))
		y += gap


static func fold(font: Font, words: String, px: int, room: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in words.split(" ", false):
		var probe := word if cur == "" else cur + " " + word
		if cur != "" and UfcTv.tw(font, probe, px) > room:
			out.append(cur)
			cur = word
		else:
			cur = probe
	if cur != "":
		out.append(cur)
	# Duas linhas equilibradas leem melhor do que uma cheia e uma com uma palavra.
	if out.size() == 2:
		var all := words.split(" ", false)
		var best := out
		var gap := INF
		for n in range(1, all.size()):
			var a := " ".join(all.slice(0, n))
			var b := " ".join(all.slice(n))
			var wa := UfcTv.tw(font, a, px)
			var wb := UfcTv.tw(font, b, px)
			if maxf(wa, wb) <= room and absf(wa - wb) < gap:
				gap = absf(wa - wb)
				best = PackedStringArray([a, b])
		return best
	return out


## Separa quem fala do que é dito: «Dutra: “Mãos altas!”» vira [«Dutra», «Mãos altas!»]. O que não é fala devolve "".
static func speech(caption: String) -> PackedStringArray:
	var open := caption.find("“")
	if open < 0:
		return PackedStringArray(["", ""])
	var who := caption.left(open).strip_edges().trim_suffix(":")
	return PackedStringArray([who, caption.substr(open + 1).replace("”", "").strip_edges()])


# --- Intervalo, cartões e reprise ------------------------------------------------------------

## Os números que explicam o round, na mesma peça do placar: no lugar do relógio, um de cada vez, com o de cada um do lado dele.
## `t`: segundos desde que entrou.
static func round_stats(ci: CanvasItem, w: float, h: float, names: Array, rows: Array, round_no: int, k: Vector2, lift: float = 0.0, kits: Array = [], t: float = 0.0) -> void:
	if k.x <= 0.0 or k.y >= 1.0 or rows.is_empty():
		return
	var u := unit(w, h)
	var high := HIGH * u
	var hub := (250.0 if w >= 600.0 * u else 184.0) * u
	var who := [String(names[0]).to_upper(), String(names[1]).to_upper()]
	var none := ["", ""]
	var fit := _cells(w, hub, u, who, none)
	var box := Rect2((w - hub) * 0.5, h - h * SAFE - lift - high, hub, high)
	var fade := 1.0 - k.y
	var hub_k := Ink.part(k.x, 0.0, 0.5)
	var open := fit.x * Ink.part(k.x, 0.16, 0.80)
	Ink.drop(ci, Rect2(box.position.x - open, box.position.y, hub + open * 2.0, high), u, 0.8 * fade * hub_k)
	_wings(ci, box, fit.x, open, u, fade, who, none, tabs(kits), int(fit.y), clampf((k.x - 0.34) / 0.6, 0.0, 1.0))
	_hub_box(ci, box, hub_k, u, fade)
	var each := STATS_S / rows.size()
	var n := clampi(int(t / each), 0, rows.size() - 1)
	var age := t - n * each
	# Um número sai e o outro entra no mesmo lugar, como quem vira a folha.
	var turn := 1.0 if AppSettings.reduce_motion or n == 0 else Ink.part(age / 0.34, 0.0, 1.0)
	var show := fade * smoothstep(0.6, 1.0, hub_k)
	if turn < 1.0:
		_stat(ci, box, rows[n - 1], u, show * (1.0 - minf(1.0, turn * 1.6)), -turn * 9.0 * u)
	_stat(ci, box, rows[n], u, show * turn, (1.0 - turn) * 9.0 * u)
	_line_under(ci, Rect2(box.position.x, box.end.y + 5.0 * u, hub, minf(19.0 * u, h * SAFE - 6.0 * u)), {"line": I18n.t("ROUND %d") % round_no}, u, fade * smoothstep(0.5, 1.0, k.x), 99.0, true, w - 20.0 * u)


static func _stat(ci: CanvasItem, box: Rect2, row: Array, u: float, k: float, drop_y: float) -> void:
	if k <= 0.01:
		return
	var mid := box.get_center() + Vector2(0, drop_y)
	var big := roundi(24.0 * u)
	var va := float(row[3])
	var vb := float(row[4])
	var edge := 18.0 * u
	var nums := [String(row[1]), String(row[2])]
	var side := 0.0
	for i in 2:
		var wide := Ink.wide(digits(), nums[i], big)
		side = maxf(side, wide)
		var ahead := va >= vb if i == 0 else vb >= va
		ci.draw_string(digits(), Vector2(box.position.x + edge if i == 0 else box.end.x - edge - wide, mid.y + big * 0.36).round(), nums[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(SNOW, k * (1.0 if ahead else 0.52)))
	var label := I18n.t(String(row[0]))
	var gap := 1.5 * u
	var room := box.size.x - (edge + side + 10.0 * u) * 2.0
	var px := Ink.fit(letters(), label, roundi(14.0 * u), room, gap)
	Ink.center(ci, letters(), Rect2(mid.x - room * 0.5, mid.y - px, room, px * 2.0), label, px, Color(0.86, 0.87, 0.89, k), 1.0, gap)


## Os cartões. `ages` são os segundos desde que o locutor leu cada um: a nota entra quando ele termina, e só os números, que
## quem levou é ele que diz. `whose` (decisão que não é unânime) acende embaixo a cor de quem ficou com aquele cartão.
static func cards(ci: CanvasItem, w: float, h: float, list: Array, ages: Array, out: float, lift: float = 0.0, whose := false) -> void:
	if out >= 1.0 or list.is_empty():
		return
	var u := unit(w, h)
	if TvSkin.now().own:
		Boards.cards(ci, w, h, list, ages, out, lift, whose, TvSkin.now(), u)
		return
	var n := list.size()
	var gap := 7.0 * u
	var cell := minf(152.0 * u, (w * 0.94 - gap * (n - 1)) / n)
	var head := 25.0 * u
	var high := 86.0 * u
	var x := (w - cell * n - gap * (n - 1)) * 0.5
	var y := h - h * SAFE - lift - high
	var fade := 1.0 - out
	for i in mini(ages.size(), n):
		var age := float(ages[i])
		if age <= 0.0:
			continue
		var k := 1.0 if AppSettings.reduce_motion else clampf(age / 0.60, 0.0, 1.0)
		var open := Ink.part(k, 0.0, 0.7)
		var box := Rect2(x + (cell + gap) * i, y + (1.0 - open) * 20.0 * u, cell, high)
		var a := fade * clampf(k * 3.2, 0.0, 1.0)
		Ink.drop(ci, box, u, a)
		Ink.plate(ci, Rect2(box.position + Vector2(0, head), Vector2(cell, high - head)), Color(NIGHT, 0.95 * a), 0.0)
		Ink.plate(ci, Rect2(box.position, Vector2(cell, head)), Color(PLATE.lightened(0.05), 0.97 * a))
		var who := String(list[i][0]).to_upper()
		var px := Ink.fit(UfcTv.mid(), who, roundi(15.5 * u), cell - 14.0 * u, 0.5 * u)
		Ink.center(ci, UfcTv.mid(), Rect2(box.position, Vector2(cell, head)), who, px, Color(0.80, 0.83, 0.88, a), 1.0, 0.5 * u)
		var hi := maxi(int(list[i][1]), int(list[i][2]))
		var lo := mini(int(list[i][1]), int(list[i][2]))
		if whose:
			# O canto já foi dito em voz alta: a linha embaixo lembra de quem é o cartão.
			var line := Rect2(box.position.x, box.end.y - 4.0 * u, cell, 4.0 * u)
			if hi == lo:
				ci.draw_rect(line, Color(0.6, 0.63, 0.68, a * 0.7))
			else:
				var ink := corner(0 if int(list[i][1]) == hi else 1)
				Ink.four(ci, Rect2(box.position.x, box.end.y - 30.0 * u, cell, 26.0 * u), Color(ink, 0.0), Color(ink, 0.0), Color(ink, 0.34 * a), Color(ink, 0.34 * a))
				ci.draw_rect(line, Color(ink, a))
		Ink.center(ci, UfcTv.num(), Rect2(box.position + Vector2(0, head), Vector2(cell, high - head - 2.0 * u)), "%d–%d" % [hi, lo], roundi(41.0 * u), Color(SNOW, a), clampf((k - 0.2) / 0.7, 0.0, 1.0))
		Ink.gleam(ci, box, (age - 0.25) / 0.6, 0.15 * fade)


## Por quantos segundos o nome e o golpe ficam na reprise. Depois disso a imagem do detalhe passa limpa.
const REPLAY_NAME := 2.7


## A palavra REPLAY no alto, com o fio na cor da casa. `k` abre a etiqueta.
static func tag(ci: CanvasItem, w: float, h: float, inset: Vector2, accent: Color, k: float, busy := Rect2()) -> void:
	var u := unit(w, h)
	if TvSkin.now().own:
		Boards.tag(ci, w, h, inset, accent, k, TvSkin.now(), u, busy)
		return
	var at := inset + Vector2(w * 0.05 * (1.0 if w > h else 0.8), h * SAFE * (1.0 if w > h else 0.6))
	var px := roundi(20.0 * u)
	var bar := 5.0 * u
	var wide := Ink.wide(Ink.BOLD, I18n.t("REPLAY"), px, px * 0.045) + px * 0.72
	Ink.drop(ci, Rect2(at, Vector2((bar + wide) * Ink.part(k, 0.0, 0.8), px * 1.24)), u, 0.8)
	Ink.block(ci, Rect2(at, Vector2(bar, px * 1.24)), accent)
	Ink.chip(ci, at + Vector2(bar, 0), I18n.t("REPLAY"), px, Color(SNOW, 0.96), NIGHT, k)


## Reprise: a palavra no alto e, só no começo de cada lance, de quem foi e o que foi. Nada mais.
static func replay(stage: FightStage2D, ci: CanvasItem, w: float, h: float, inset: Vector2 = Vector2.ZERO) -> void:
	var shown := float(stage.replay.get("shown", 1.0))
	tag(ci, w, h, inset, _accent(stage), 1.0 if AppSettings.reduce_motion else clampf(shown / 0.4, 0.0, 1.0))
	var beat: Dictionary = stage.replay_info().get("beat", {})
	var side := ReplayGraphics.star(beat) if not beat.is_empty() else -1
	if side not in [0, 1]:
		return
	var what := I18n.t(ReplayGraphics.label_for(beat))
	if String(beat.get("type", "")) == "fin" and beat.has("sub"):
		what = I18n.t(String(Styles.sub(String(beat.sub)).get("name", "")))
	if beat.has("t") and beat.has("r"):
		what += "   ·   R%d  %s" % [int(beat.r), Fmt.clock(FightEngine.ROUND_S - float(beat.t))]
	var who := stage.replay_name(side)
	lower(ci, w, h, Ink.span(shown, 0.12, REPLAY_NAME + 0.26, 0.5), corner(side), who.to_upper() if TvSkin.now().capital else who, what, false, stage.theater_foot)


# --- A luta que vem -----------------------------------------------------------------------------

## O título da luta sobre a arena aberta, antes do primeiro atleta: qual é, a categoria e quantos rounds.
static func bout(ci: CanvasItem, w: float, h: float, k: Vector2, accent: Color, event: String, slot: String, line: String, mark: Texture2D = null, lift: float = 0.0) -> void:
	if k.x <= 0.0 or k.y >= 1.0 or slot.is_empty():
		return
	var u := unit(w, h)
	if TvSkin.now().own:
		Boards.bout(ci, w, h, k, accent, event, slot, line, mark, lift, TvSkin.now(), u)
		return
	var fade := 1.0 - k.y
	var wide := w > h
	var px := Ink.fit(Ink.BOLD, slot, roundi((78.0 if wide else 62.0) * u), w * 0.86)
	var small := Ink.fit(UfcTv.heavy(), line, roundi(25.0 * u), w * 0.86, 1.6 * u)
	var mid := Vector2(w * 0.5, h * (0.82 if wide else 0.78) - lift)
	var all := Ink.wide(Ink.BOLD, slot, px)
	# Meia-luz atrás da letra, sem borda: a arena continua inteira atrás dela.
	for right in 2:
		Ink.veil(ci, Rect2(0.0 if right == 1 else w * 0.5, mid.y - px * 1.9, w * 0.5, h - mid.y + px * 1.9), right == 1, 0.72 * minf(1.0, k.x * 2.0) * fade)
	if mark != null:
		var high := 30.0 * u
		OrgMarks.draw_centered(ci, mark, Vector2(mid.x, mid.y - px * 0.92 - high * 0.5), high, Color(1, 1, 1, fade * smoothstep(0.05, 0.5, k.x)))
	elif event != "":
		var tiny := Ink.fit(UfcTv.heavy(), event, roundi(21.0 * u), w * 0.86, 2.4 * u)
		Ink.write(ci, UfcTv.heavy(), Vector2(mid.x - Ink.wide(UfcTv.heavy(), event, tiny, 2.4 * u) * 0.5, mid.y - px * 0.92), event, tiny, Color(0.84, 0.86, 0.90, fade), clampf(k.x / 0.5, 0.0, 1.0), 2.4 * u)
	var at := Vector2(mid.x - all * 0.5, mid.y)
	var lit := clampf((k.x - 0.10) / 0.62, 0.0, 1.0)
	Ink.write(ci, Ink.BOLD, at + Vector2(0, 3.0 * u), slot, px, Color(0, 0, 0, 0.4 * fade), lit)
	Ink.write(ci, Ink.BOLD, at, slot, px, Color(SNOW, fade), lit)
	var run := Ink.part(k.x, 0.18, 0.80) * all * (1.0 - k.y)
	Ink.block(ci, Rect2(mid.x - run * 0.5, mid.y + 15.0 * u, run, 4.0 * u), Color(accent, fade))
	Ink.write(ci, UfcTv.heavy(), Vector2(mid.x - Ink.wide(UfcTv.heavy(), line, small, 1.6 * u) * 0.5, mid.y + 19.0 * u + small * 1.28), line, small, Color(SNOW, 0.94 * fade), clampf((k.x - 0.38) / 0.6, 0.0, 1.0), 1.6 * u)


# --- Vinheta --------------------------------------------------------------------------------

## A lâmina que cobre um corte: entra pela esquerda, fecha a tela no meio do tempo (é aí que a imagem troca) e sai pela
## direita. Fundo quase preto, a cor da casa só no fio das bordas e a marca parada no centro. `k` vai de 0 a 1.
static func wipe(stage: FightStage2D, ci: CanvasItem, w: float, h: float, k: float) -> void:
	var s := tune(stage)
	if s.own:
		var own := TvPackage.seal(s)
		Boards.sweep(ci, w, h, k, _accent(stage), own if own != null else stage._package_logo(), stage.logo, stage.wipe_text, s)
		return
	sweep(ci, w, h, k, _accent(stage), stage._package_logo(), stage.logo, stage.wipe_text)


static func sweep(ci: CanvasItem, w: float, h: float, k: float, tint: Color, tex: Texture2D, house: String, words: String) -> void:
	var slant := h * 0.20
	var far := w + slant * 2.0
	var lead := lerpf(-slant - w * 0.08, far, smoothstep(0.0, 1.0, clampf(k / 0.47, 0.0, 1.0)))
	var tail := lerpf(-slant - w * 0.08, far, smoothstep(0.0, 1.0, clampf((k - 0.53) / 0.47, 0.0, 1.0)))
	if lead <= tail:
		return
	# Sombra da lâmina sobre a imagem, dos dois lados.
	for edge: Array in [[lead, 1.0], [tail, -1.0]]:
		var reach: float = float(edge[0]) + float(edge[1]) * w * 0.07
		_shade_blade(ci, edge[0], reach, slant, h, 0.55)
	_blade(ci, tail, lead, slant, h, Color(NIGHT, 1.0))
	# Chapas mais claras correm por dentro, cada uma no seu passo, com a borda da frente acesa: dá metal à lâmina.
	for i in 4:
		var at := lerpf(tail, lead, fposmod(0.10 + 0.24 * i + k * (0.18 + 0.06 * i), 1.0))
		var body := w * (0.09 + 0.045 * i)
		_ramp_blade(ci, maxf(tail, at - body), minf(lead, at), slant, h, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.060 + 0.012 * i))
	var thick := maxf(5.0, w * 0.014)
	for edge: Array in [[lead, -1.0], [tail, 1.0]]:
		var x: float = edge[0]
		var inward: float = edge[1]
		_blade(ci, minf(x, x + inward * thick), maxf(x, x + inward * thick), slant, h, tint)
		var fine := x + inward * thick * 1.9
		_blade(ci, minf(fine, fine + inward * thick * 0.28), maxf(fine, fine + inward * thick * 0.28), slant, h, Color(SNOW, 0.85))
	# A marca só aparece com a chapa inteira atrás dela.
	var mid := Vector2(w, h) * 0.5
	var high := minf(h * 0.19, w * 0.26)
	var wide := high * (OrgMarks.aspect(tex) if tex != null else 3.0)
	if wide > w * 0.62:
		high *= w * 0.62 / wide
		wide = w * 0.62
	var half := wide * 0.5 + slant * 0.25
	var show := smoothstep(mid.x + half, mid.x + half + w * 0.16, lead) * (1.0 - smoothstep(mid.x - half - w * 0.16, mid.x - half, tail))
	if show <= 0.0:
		return
	var size := lerpf(1.10, 1.0, smoothstep(0.30, 0.62, k))
	var box := Rect2(mid - Vector2(wide, high) * 0.5 * size, Vector2(wide, high) * size)
	if tex != null:
		ci.draw_texture_rect(tex, box, false, Color(1, 1, 1, show))
	else:
		var px := Ink.fit(Ink.BOLD, house.to_upper(), roundi(high * 0.62), w * 0.62)
		_mid(ci, Ink.BOLD, box, house.to_upper(), px, Color(SNOW, show))
	if words != "":
		var u := unit(w, h)
		var px := roundi(21.0 * u)
		Ink.center(ci, Ink.BOLD, Rect2(0, box.end.y + 8.0 * u, w, px * 1.4), I18n.t(words).to_upper(), px, Color(tint.lightened(0.35), show), 1.0, 1.8 * u)


## Chapa inclinada com degradê de um lado para o outro.
static func _ramp_blade(ci: CanvasItem, from: float, to: float, slant: float, h: float, a: Color, b: Color) -> void:
	if to - from < 0.5:
		return
	ci.draw_polygon(PackedVector2Array([Vector2(from + slant * 0.5, 0), Vector2(to + slant * 0.5, 0), Vector2(to - slant * 0.5, h), Vector2(from - slant * 0.5, h)]),
		PackedColorArray([a, b, b, a]))


static func _shade_blade(ci: CanvasItem, edge: float, far: float, slant: float, h: float, a: float) -> void:
	if far > edge:
		_ramp_blade(ci, edge, far, slant, h, Color(0, 0, 0, a), Color(0, 0, 0, 0))
	else:
		_ramp_blade(ci, far, edge, slant, h, Color(0, 0, 0, 0), Color(0, 0, 0, a))


static func _blade(ci: CanvasItem, from: float, to: float, slant: float, h: float, ink: Color) -> void:
	if to - from < 0.5:
		return
	ci.draw_colored_polygon(PackedVector2Array([Vector2(from + slant * 0.5, 0), Vector2(to + slant * 0.5, 0), Vector2(to - slant * 0.5, h), Vector2(from - slant * 0.5, h)]), ink)


## Entra e sai com calma entre dois instantes.
static func _window(t: float, from: float, to: float, ease_s: float = 0.32) -> float:
	if t <= from or t >= to:
		return 0.0
	return 1.0 if AppSettings.reduce_motion else smoothstep(from, from + ease_s, t) * (1.0 - smoothstep(to - ease_s, to, t))


# --- Quem está no ar ------------------------------------------------------------------------

## A cor da casa, para o fio do placar, a etiqueta do replay e a vinheta.
static func _accent(stage: FightStage2D) -> Color:
	if TvSkin.now().has_house:
		return TvSkin.now().house
	return stage._org if stage._ufc() else stage._broadcast.stripe


## Um gráfico por vez, na ordem em que a noite acontece.
static func draw(stage: FightStage2D, ci: CanvasItem, w: float, h: float) -> void:
	tune(stage)
	if stage.on_tape():
		if stage.theater_score or AppSettings.theater_score:
			replay(stage, ci, w, h, stage.theater_inset)
		return
	if not stage.replay.is_empty():
		return
	var lift := stage.theater_foot
	if stage._score_visible():
		_live(stage, ci, w, h, lift)
		return
	if stage._walk_on():
		_walk(stage, ci, w, h, lift)
	elif stage._loc_on():
		lower(ci, w, h, Ink.span(stage._loc_t, 0.2, 3.0), TvSkin.now().gold, _staff("locutor", stage.program.host), I18n.t("Locutor oficial"), false, lift)
	elif stage._intro_p() >= 0.0:
		_intro(stage, ci, w, h, lift)
	elif stage._corner_on():
		_corner(stage, ci, w, h, lift)
	elif stage._ended:
		_over(stage, ci, w, h, lift)
	_speech(stage, ci, w, h, lift)


## Onde o placar do pacote foi desenhado neste quadro: a marca da casa e a palavra da reprise não caem em cima dele.
static var _board := Rect2()


static func _live(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var s := TvSkin.now()
	_board = Rect2()
	# Com o jogador na lona a tela é só a contagem e o equilíbrio dele.
	if (stage.theater_score or not stage.theater) and not stage._act.has("rise"):
		_board = score(ci, w, h, frame(stage), 1.0, false, Vector2(stage.theater_inset.x if s.own else 0.0, stage.theater_inset.y if s.high_up else lift))
	if stage._act.has("count") and stage._boxing_count() >= 1.0:
		stage._draw_boxing_count(w)
		return
	if stage.archive_clip:
		tag(ci, w, h, stage.theater_inset, _accent(stage), 1.0, _board)
	elif s.own:
		_seal(stage, ci, w, h, 1.0 if s.pick("quando", "volta") == "sempre" else _window(stage.score_age, 0.5, MARK_S, 0.5))
	# Ponto tirado, médico e advertência mudam a luta: ficam, em uma linha, enquanto valem.
	if stage._caption_t > 0.0 and stage._cap_rule and stage._caption != "":
		subtitle(ci, w, h, stage._caption, I18n.t("ARBITRAGEM"), s.gold, clampf(stage._caption_t * 3.0, 0.0, 1.0), lift + (62.0 if not s.own else (foot(w, h) - h * SAFE) / unit(w, h) + 12.0) * unit(w, h))


static func frame(stage: FightStage2D) -> Dictionary:
	var d := {"a": stage.bug.get("a", ""), "b": stage.bug.get("b", ""), "r": stage.bug.get("r", 1), "clock": stage.bug.get("clock", ""),
		"title": bool(stage.bout_info.get("title", false)), "rounds": int(stage.bout_info.get("rounds", stage.bug.get("rounds", 0))),
		"tags": [stage._rank_tag(0), stage._rank_tag(1)], "mark": stage._tv_mark(), "line": bout_line(stage)}
	d["kits"] = kit_pair(stage)
	if not stage.archive_clip:
		d["age"] = stage.score_age
		if not AppSettings.desktop_build:
			d["line_s"] = LINE_S
		if int(d.rounds) >= 3 and int(d.r) == int(d.rounds):
			d["label"] = I18n.t("ÚLTIMO ROUND")
	if stage.theater_gas and not stage.archive_clip:
		d["gas"] = [stage.stamina[0], stage.stamina[1]]
	if TvSkin.now().own:
		d.merge(card(stage), true)
	return d


## O que só um pacote mostra: nome inteiro, bandeira, rosto e quanto dura o round.
static func card(stage: FightStage2D) -> Dictionary:
	var out := {"accent": _accent(stage), "full": ["", ""], "dur": int(stage.bug.get("duration", 300)),
		"na": stage._nat(0), "nb": stage._nat(1)}
	for i in 2:
		out.full[i] = named(stage, i) if stage._info.size() == 2 else ""
		# O placar chega em caixa alta: o sobrenome como se escreve vem do atleta, quando é o mesmo nome.
		if not TvSkin.now().capital and stage._fgt.size() == 2:
			var key := "a" if i == 0 else "b"
			var plain: String = (stage._fgt[i] as Fighter).short_name()
			if plain.to_upper() == String(stage.bug.get(key, "")).to_upper():
				out[key] = plain
	if TvSkin.now().board == "retratos":
		out["faces"] = stage.tv_faces()
	return out


## O nome como a placa pede: o palco guarda tudo em caixa alta.
static func named(stage: FightStage2D, i: int) -> String:
	var up := String((stage._info[i] as Dictionary).name).to_upper()
	if TvSkin.now().capital or stage._fgt.size() != 2:
		return up
	var f: Fighter = stage._fgt[i]
	for n: String in [f.display_name(), f.short_name(), f.ring_name()]:
		if n.to_upper() == up:
			return n
	return up


## Quem trabalha na noite: o nome do pacote ou o de sempre.
static func _staff(role: String, usual: String) -> String:
	var own := String(TvSkin.now().pick(role, ""))
	if own != "":
		usual = own
	return usual.to_upper() if TvSkin.now().capital else usual


## O selo do canal de um pacote. Sem pacote, a marca da noite já está no placar.
static func _seal(stage: FightStage2D, ci: CanvasItem, w: float, h: float, k: float) -> void:
	var s := TvSkin.now()
	var channel := String(s.pick("canal", ""))
	Boards.seal(ci, w, h, k, stage._tv_mark(), channel if channel != "" else stage._tv_name, stage.direct_side() >= 0, stage.theater_inset, _board, s, unit(w, h))


static func kit_pair(stage: FightStage2D) -> Array:
	return [(stage.rigs[0] as Rig2D).shorts, (stage.rigs[1] as Rig2D).shorts] if stage.rigs.size() == 2 else []


## Cinturão, luta principal ou só a categoria.
static func bout_line(stage: FightStage2D) -> String:
	var info := stage.bout_info
	var div := I18n.t(String(info.get("div", "")))
	if bool(info.get("title", false)):
		return (I18n.t("Cinturão interino %s") if bool(info.get("interim", false)) else I18n.t("Cinturão %s")) % div if div != "" else I18n.t("Disputa de cinturão")
	if String(info.get("slot", "")) == "Luta principal" and div != "":
		return I18n.t("Luta principal %s") % div
	return div


static func _rank(stage: FightStage2D, i: int) -> String:
	if not bool(TvSkin.now().pick("nome_rank", true)):
		return ""
	var tag_now := stage._rank_tag(i)
	if tag_now in ["C", "IC"]:
		var fem := bool((stage._info[i] as Dictionary).get("fem", false))
		if tag_now == "IC":
			return I18n.t("CAMPEÃ INTERINA") if fem else I18n.t("CAMPEÃO INTERINO")
		return I18n.t("CAMPEÃ") if fem else I18n.t("CAMPEÃO")
	return "#" + tag_now if tag_now != "" else ""


## Cartel, país e ranking: o que o público quer saber de quem está entrando.
static func person(stage: FightStage2D, i: int) -> String:
	var parts := PackedStringArray()
	if stage._fgt.size() == 2:
		for what: String in TvSkin.now().pick("nome_mostra", ["pais", "cartel"]):
			var words := about(stage, i, what)
			if words != "":
				parts.append(words)
	else:
		parts.append(String((stage._info[i] as Dictionary).get("sub", "")))
	return "   ·   ".join(parts)


## Um dado do atleta como sai na placa dele.
static func about(stage: FightStage2D, i: int, what: String) -> String:
	var f: Fighter = stage._fgt[i]
	match what:
		"cartel":
			return f.record_text() if f.is_pro() else I18n.t("Amador")
		"pais":
			return DataDB.nation_name(f.nation)
		"cidade":
			return f.city
		"equipe":
			return String((stage._info[i] as Dictionary).get("team", ""))
		"idade":
			var age := String(stage._tape[i][1]) if i < stage._tape.size() else ""
			return I18n.t("%d anos") % int(age) if int(age) > 0 else ""
		"altura":
			return Fmt.height(f.height_cm)
		"alcance":
			return I18n.t("Envergadura %d cm") % f.reach_cm
		"peso":
			return I18n.t(String(stage.bout_info.get("div", "")))
		"base":
			return I18n.t(Styles.name(f.base))
		"apelido":
			return "“%s”" % f.nickname if f.nickname != "" else ""
	return ""


## Que luta é esta: o lugar dela na noite, a categoria e os rounds.
static func headline(stage: FightStage2D) -> PackedStringArray:
	var info := stage.bout_info
	var slot := I18n.t(String(info.get("slot", ""))).to_upper()
	if bool(info.get("title", false)):
		slot = I18n.t("DISPUTA DE CINTURÃO")
	var parts := PackedStringArray()
	var div := I18n.t(String(info.get("div", ""))).to_upper()
	if div != "":
		parts.append(div)
	var rounds := int(info.get("rounds", 0))
	if rounds > 0:
		parts.append(I18n.t("%d ROUNDS") % rounds)
	return PackedStringArray([slot, "   ·   ".join(parts)])


static func _walk(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var t := stage._wk.local_t()
	var i := stage._wk.who()
	if stage._wk.opening():
		var words := headline(stage)
		bout(ci, w, h, Ink.span(stage._wk.house, 0.30, stage._wk.house_s - 0.04, 0.9, 0.3), TvSkin.now().gold if bool(stage.bout_info.get("title", false)) else _accent(stage),
			String(stage.bout_info.get("event", "")).to_upper(), words[0], words[1], null, lift)
		return
	lower(ci, w, h, Ink.span(t, stage._wk.name_at(), stage._wk.name_at() + float(TvSkin.now().pick("nome_tempo", NAME_S))), corner(i), named(stage, i),
		person(stage, i), false, lift, _rank(stage, i), stage._nat(i))


static func _intro(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var p := stage._intro_p()
	for i in 2:
		var a0 := 0.02 if FightStage2D._slot(i) == 0 else 0.24
		lower(ci, w, h, Ink.span(p, a0, a0 + 0.17, 0.034, 0.014), corner(i), named(stage, i), person(stage, i), i == 1, lift, _rank(stage, i), stage._nat(i))
	if not stage.boxed():
		# O nome dele entra quando ele está sozinho no quadro; sem esse plano, na encarada.
		var at := Vector2(0.445, 0.496) if stage.tv_opens() and bool(stage._act.full) else Vector2(0.72, 0.84)
		lower(ci, w, h, Ink.span(p, at.x, at.y, 0.018 if stage.tv_opens() else 0.03, 0.008), TvSkin.now().snow, _staff("arbitro", stage.program.referee), I18n.t("Árbitro"), false, lift)


static func _corner(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	if stage._medical_side >= 0:
		return
	var t := stage._bt - 0.8 - stage._girl_span()
	if TvSkin.now().own:
		pack_stats(ci, w, h, stage._short_names(), three(stage), stage._stat_r, t, lift, [stage._nat(0), stage._nat(1)])
		return
	round_stats(ci, w, h, stage._short_names(), three(stage), stage._stat_r, Ink.span(t, STATS_AT, STATS_AT + STATS_S, 0.7), lift, kit_pair(stage), t - STATS_AT)


## Os números do intervalo no desenho do pacote que está no ar. `t`: segundos desde que o intervalo abriu.
static func pack_stats(ci: CanvasItem, w: float, h: float, names: Array, rows: Array, round_no: int, t: float, lift: float, nations: Array) -> void:
	var s := TvSkin.now()
	var by := String(s.pick("oferece", ""))
	Boards.stats(ci, w, h, names, rows, s.say(I18n.t("ROUND %d") % round_no + ("   ·   " + by if by != "" else "")),
		Ink.span(t, 0.25, 0.25 + float(s.pick("numeros_tempo", 5.0)), 0.9), lift, nations, s, unit(w, h))


## Golpes certos, quedas e controle. Um knockdown toma o lugar do controle: é ele que decide o round.
static func three(stage: FightStage2D) -> Array:
	var s: Array = stage._stat
	if TvSkin.now().own:
		return figures(s, stage._rs_eng, stage.boxed(), TvSkin.now().pick("numeros", []))
	var rows := [["GOLPES", str(int(s[0].g)), str(int(s[1].g)), int(s[0].g), int(s[1].g)]]
	if not stage.boxed():
		rows.append(["QUEDAS", str(int(s[0].q)), str(int(s[1].q)), int(s[0].q), int(s[1].q)])
	if int(s[0].kd) + int(s[1].kd) > 0:
		rows.append(["KNOCKDOWNS", str(int(s[0].kd)), str(int(s[1].kd)), int(s[0].kd), int(s[1].kd)])
	elif stage._rs_eng.size() == 2:
		var a := float(stage._rs_eng[0].get("ctrl", 0.0))
		var b := float(stage._rs_eng[1].get("ctrl", 0.0))
		if a + b >= 10.0:
			rows.append(["CONTROLE", Fmt.elapsed(a), Fmt.elapsed(b), a, b])
	return rows


## Os números que o pacote pediu, na ordem dele.
static func figures(stat: Array, engine: Array, boxing: bool, want: Array) -> Array:
	var rows := []
	for what: String in want:
		match what:
			"golpes":
				rows.append(["GOLPES", str(int(stat[0].g)), str(int(stat[1].g)), int(stat[0].g), int(stat[1].g)])
			"precisao":
				var hit := [0, 0]
				for i in 2:
					hit[i] = roundi(100.0 * float(stat[i].g) / maxf(1.0, float(stat[i].get("a", 0))))
				rows.append(["PRECISÃO", "%d%%" % hit[0], "%d%%" % hit[1], hit[0], hit[1]])
			"cabeca", "corpo", "pernas":
				var key: String = {"cabeca": "h", "corpo": "c", "pernas": "p"}[what]
				if what != "pernas" or not boxing:
					rows.append([{"cabeca": "CABEÇA", "corpo": "CORPO", "pernas": "PERNAS"}[what], str(int(stat[0].get(key, 0))), str(int(stat[1].get(key, 0))), int(stat[0].get(key, 0)), int(stat[1].get(key, 0))])
			"knockdowns":
				rows.append(["KNOCKDOWNS", str(int(stat[0].kd)), str(int(stat[1].kd)), int(stat[0].kd), int(stat[1].kd)])
			"quedas":
				if not boxing:
					rows.append(["QUEDAS", str(int(stat[0].q)), str(int(stat[1].q)), int(stat[0].q), int(stat[1].q)])
			"finalizacoes":
				if not boxing:
					rows.append(["FINALIZAÇÕES", str(int(stat[0].get("sub", 0))), str(int(stat[1].get("sub", 0))), int(stat[0].get("sub", 0)), int(stat[1].get("sub", 0))])
			"controle":
				if engine.size() == 2 and not boxing:
					var a := float(engine[0].get("ctrl", 0.0))
					var b := float(engine[1].get("ctrl", 0.0))
					rows.append(["CONTROLE", Fmt.elapsed(a), Fmt.elapsed(b), a, b])
	return rows


static func side_of(stage: FightStage2D) -> int:
	return int(stage.result_info.get("side", -1))


static func _over(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var how: String = {"KO": "NOCAUTE", "TKO": "NOCAUTE TÉCNICO", "FIN": "FINALIZAÇÃO", "FINT": "FINALIZAÇÃO", "medical": "NOCAUTE TÉCNICO"}.get(stage._method, "")
	if stage._ann < 0.0:
		if how != "" and stage._winner >= 0:
			# O tempo do resultado é o que já correu, o mesmo que o locutor lê.
			var clock := Fmt.elapsed(stage.fin_at) if stage.fin_at >= 0.0 else String(stage.bug.get("clock", ""))
			finish(ci, w, h, stage._winner, String(stage._short_names()[stage._winner]), I18n.t(how), Ink.span(stage._end_t, 0.9, 0.9 + FINISH_S, 0.85), lift,
				"R%d  %s" % [maxi(1, int(stage.bug.get("r", 1))), clock] if clock != "" else "")
		return
	if not stage._ann_on or stage.result_info.is_empty():
		return
	var info: Dictionary = stage.result_info
	var list: Array = info.get("cards", [])
	if stage._method in ["DEC", "EMP"] and not list.is_empty():
		if stage.verdict_on():
			# Cada nota entra quando o locutor termina de ler, e a papeleta some quando o braço sobe.
			var at := stage.verdict_time()
			var read: Array = stage._verdict.cards
			var ages := []
			for n in read.size():
				# Três notas iguais são lidas de uma vez: entram em escadinha.
				ages.append(at - float(read[n]) - (0.10 * n if float(read[n]) == float(read[0]) else 0.0))
			if not ages.is_empty():
				cards(ci, w, h, list, ages, Ink.span(at, float(read[0]), float(stage._verdict.call) + 0.5).y, lift, not FightStage2D.RingVoice.unanimous(list, side_of(stage)))
		else:
			cards(ci, w, h, list, range(list.size()).map(func(n: int) -> float: return stage._ann - 0.35 - 0.6 * n + 0.6), Ink.span(stage._ann, 0.0, 2.8).y if stage._ann > 0.0 else 1.0, lift)
	var side := side_of(stage)
	var line := String(info.get("method", ""))
	if String(info.get("when", "")) != "":
		line += "   ·   " + String(info.when)
	var title := I18n.t(String(info.get("caption", ""))).trim_suffix("!")
	var name := String(info.get("name", "")).to_upper()
	if side >= 0 and not TvSkin.now().capital and name == String((stage._info[side] as Dictionary).name).to_upper():
		name = named(stage, side)
	if side < 0:
		name = title if title != "" else I18n.t("EMPATE")
		title = ""
	elif title.is_empty():
		title = I18n.t("VENCEDORA") if bool((stage._info[side] as Dictionary).get("fem", false)) else I18n.t("VENCEDOR")
	var until := minf(6.9, FightStage2D.GESTURE_AT + 0.42) if stage._signature > 0 or stage._party > 0.0 else 6.9
	var ink := TvSkin.now().gold if stage._ann_belt else (corner(side) if side >= 0 else TvSkin.now().snow)
	lower(ci, w, h, Ink.span(stage._ann, 2.75, until), ink, name, line, side == 1, lift, title, "", ink)


## Locutor sem gravação, técnico no córner e entrevista. Avisos de lance e a caminhada ficam com a narração.
static func _speech(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	# Caminhada e apresentação: quem fala é a voz, e o nome já está na placa.
	if stage._caption_t <= 0.0 or stage._walk_on() or stage.tv_opens() and AppSettings.booth != 2:
		return
	var said := speech(stage._caption)
	var k := clampf(stage._caption_t * 3.0, 0.0, 1.0) * (1.0 if AppSettings.reduce_motion else smoothstep(0.0, 0.14, stage._cap_age))
	var u := unit(w, h)
	if said[1].is_empty():
		if stage._cap_rule:
			# No fim da luta a placa do resultado ocupa o pé da tela: o recado do médico fica um andar acima.
			var board := stage._ended and stage._ann < 0.0 and stage._winner >= 0
			subtitle(ci, w, h, stage._caption, I18n.t("ARBITRAGEM"), TvSkin.now().gold, k, lift + (62.0 * u if board else 0.0))
		return
	var up := lift
	if stage._intro_p() >= 0.0 or stage._walk_on() or stage._loc_on():
		# O nome de quem está no quadro ocupa o canto de baixo: a fala do locutor sobe um andar.
		up += 118.0 * u
	elif stage._corner_on():
		up += 96.0 * u
	subtitle(ci, w, h, said[1], said[0], TvSkin.now().gold, k, up)
