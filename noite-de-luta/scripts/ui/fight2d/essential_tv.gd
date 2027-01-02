extends RefCounted
## A transmissão enxuta (4.63). Com a luta no ar fica só o que a imagem não conta: quem são, o round e o tempo. O resto
## entra um de cada vez, por poucos segundos, sempre na mesma letra e no mesmo lugar, e sai.
## Serve às duas vistas, ao controle de jogo e ao boxe. Só lê o palco: não guarda estado e não gasta sorteio.
## `AppSettings.tv_full` devolve o pacote completo (placas, abas de números e papeleta da cabine).
const Ink := preload("res://scripts/ui/fight2d/broadcast_score.gd")
const NIGHT := Color(0.022, 0.025, 0.031)
const PLATE := Color(0.052, 0.057, 0.068)
const SNOW := Color(0.965, 0.97, 0.98)
const GOLD := Color("#E7BE62")
const LATE := Color("#FF6A5C")
## Distância da borda, fração da altura: a mesma área segura de um televisor.
const SAFE := 0.045
## Segundos de cada coisa no ar.
const NAME_S := 4.2
const STATS_S := 4.4
const FINISH_S := 4.0
const MARK_S := 5.0


static func corner(i: int) -> Color:
	return UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


## Uma escala só para tudo. No celular deitado a letra não encolhe junto com a tela.
static func unit(w: float, h: float) -> float:
	return minf(clampf(minf(h / 720.0, w / 640.0), 0.74, 3.2), w / 430.0)


## Espaço que o placar ocupa embaixo, do pé da tela até o topo dele, com uma folga.
static func foot(w: float, h: float) -> float:
	return h * SAFE + 50.0 * unit(w, h)


## O mesmo, no alto, quando o placar sobe para dar o pé da tela aos dedos.
static func head(w: float, h: float) -> float:
	return h * SAFE * 0.6 + 48.0 * unit(w, h)


static func _line(ci: CanvasItem, font: Font, at: Vector2, words: String, px: int, ink: Color) -> void:
	ci.draw_string(font, at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


static func _mid(ci: CanvasItem, font: Font, box: Rect2, words: String, px: int, ink: Color) -> void:
	var wide := UfcTv.tw(font, words, px)
	_line(ci, font, Vector2(box.get_center().x - wide * 0.5, box.get_center().y + px * 0.35), words, px, ink)


# --- Placar -------------------------------------------------------------------------------

## `d`: {a, b, r, clock, title, gas: [0..1, 0..1], burst: [0..1, 0..1], mine, late}. Sem `gas` some a linha de fôlego,
## que é coisa de quem está lutando ou no córner. `top`: no alto, para o toque ter o pé da tela inteiro.
static func score(ci: CanvasItem, w: float, h: float, d: Dictionary, k: float = 1.0, top: bool = false, inset: Vector2 = Vector2.ZERO) -> Rect2:
	var u := unit(w, h)
	var high := 38.0 * u
	var names := [String(d.get("a", "")).to_upper(), String(d.get("b", "")).to_upper()]
	var font := UfcTv.heavy()
	var px := roundi(23.0 * u)
	var cell := 86.0 * u
	for i in 2:
		cell = maxf(cell, UfcTv.tw(font, names[i], px) + 30.0 * u)
	cell = minf(cell, 184.0 * u)
	var hub := 114.0 * u
	var tick := 5.0 * u
	var wide := (cell + tick) * 2.0 + hub
	var at := Vector2((w - wide) * 0.5, h * SAFE * 0.6 + inset.y if top else h - h * SAFE - inset.y - high)
	var box := Rect2(at, Vector2(wide, high))
	if k <= 0.0:
		return box
	at.y += (1.0 - k) * 14.0 * u * (-1.0 if top else 1.0)
	var gas: Array = d.get("gas", [])
	var burst: Array = d.get("burst", [])
	var mine := int(d.get("mine", -1))
	for i in 2:
		var x := at.x if i == 0 else at.x + tick + cell + hub
		var pane := Rect2(x + (tick if i == 0 else 0.0), at.y, cell, high)
		ci.draw_rect(pane, Color(PLATE, 0.88 * k))
		ci.draw_rect(Rect2(x if i == 0 else x + cell, at.y, tick, high), Color(corner(i), k))
		var size := UfcTv.fit(font, names[i], px, cell - 18.0 * u)
		var body := Rect2(pane.position, Vector2(cell, high - (5.0 * u if not gas.is_empty() else 0.0)))
		_mid(ci, font, body, names[i], size, Color(SNOW, k * (1.0 if mine < 0 or mine == i else 0.74)))
		if gas.size() != 2:
			continue
		# O fôlego esvazia na direção do relógio. O trecho claro é o que dá para gastar agora.
		var track := Rect2(pane.position.x, at.y + high - 4.5 * u, cell, 4.5 * u)
		ci.draw_rect(track, Color(1, 1, 1, 0.12 * k))
		var left := clampf(float(gas[i]), 0.0, 1.0)
		var tint := LATE if left < 0.2 else (GOLD if left < 0.36 else corner(i))
		_bar(ci, track, left, i == 0, Color(tint.darkened(0.25), k))
		if burst.size() == 2:
			_bar(ci, track, left * clampf(float(burst[i]), 0.0, 1.0), i == 0, Color(tint.lightened(0.24), k))
		else:
			_bar(ci, track, left, i == 0, Color(tint, k))
	var mid := Rect2(at.x + tick + cell, at.y, hub, high)
	ci.draw_rect(mid, Color(NIGHT, 0.96 * k))
	var title := bool(d.get("title", false))
	ci.draw_rect(Rect2(mid.position, Vector2(hub, 2.0 * u)), Color(GOLD if title else Color(d.get("accent", SNOW)), k))
	var clock := String(d.get("clock", ""))
	var round_tag := "R%d" % maxi(1, int(d.get("r", 1)))
	var small := roundi(17.0 * u)
	var big := roundi(25.0 * u)
	var gap := 9.0 * u
	# O relógio reserva sempre a mesma largura: o placar não treme a cada segundo.
	var clock_w := UfcTv.tw(UfcTv.num(), "0:00" if clock.length() <= 4 else "00:00", big)
	var tag_w := UfcTv.tw(font, round_tag, small)
	var x0 := mid.get_center().x - (tag_w + gap + clock_w) * 0.5
	_line(ci, font, Vector2(x0, mid.get_center().y + small * 0.36 + u), round_tag, small, Color(GOLD if title else Color(0.7, 0.73, 0.78), k))
	var secs := UfcTv._secs(clock)
	var ink := LATE if secs > 0 and secs <= 10 else SNOW
	_line(ci, UfcTv.num(), Vector2(x0 + tag_w + gap, mid.get_center().y + big * 0.35 + u), clock, big, Color(ink, k))
	return box


static func _bar(ci: CanvasItem, track: Rect2, value: float, from_right: bool, ink: Color) -> void:
	var r := track
	r.size.x *= value
	if from_right:
		r.position.x = track.end.x - r.size.x
	ci.draw_rect(r, ink)


## Acabou antes do gongo: o placar vira o aviso, por poucos segundos, no mesmo lugar.
static func finish(ci: CanvasItem, w: float, h: float, side: int, name: String, how: String, k: float, lift: float = 0.0) -> void:
	if k <= 0.0 or side not in [0, 1]:
		return
	var u := unit(w, h)
	var high := 38.0 * u
	var font := UfcTv.heavy()
	var px := roundi(23.0 * u)
	var a := name.to_upper()
	var b := how.to_upper()
	var left := minf(UfcTv.tw(font, a, px) + 32.0 * u, 230.0 * u)
	var right := UfcTv.tw(font, b, px) + 32.0 * u
	var at := Vector2((w - left - right) * 0.5, h - h * SAFE - lift - high + (1.0 - k) * 14.0 * u)
	ci.draw_rect(Rect2(at, Vector2(left, high)), Color(corner(side), k))
	ci.draw_rect(Rect2(at + Vector2(left, 0), Vector2(right, high)), Color(NIGHT, 0.95 * k))
	_mid(ci, font, Rect2(at, Vector2(left, high)), a, UfcTv.fit(font, a, px, left - 20.0 * u), Color(1, 1, 1, k))
	_mid(ci, font, Rect2(at + Vector2(left, 0), Vector2(right, high)), b, px, Color(SNOW, k))


# --- Nome embaixo -------------------------------------------------------------------------

## Nome e uma linha, sem caixa: um escurecido suave no pé do quadro dá leitura sem tapar a imagem.
static func lower(ci: CanvasItem, w: float, h: float, k: float, tint: Color, name: String, line: String, right: bool = false, lift: float = 0.0, kicker: String = "") -> void:
	if k <= 0.0 or name.is_empty():
		return
	var u := unit(w, h)
	var font := UfcTv.heavy()
	var room := w * (0.52 if w > h else 0.88)
	var px := UfcTv.fit(font, name, roundi(50.0 * u), room)
	var small := roundi(22.0 * u)
	line = Ink.fit_text(UfcTv.mid(), line, small, room).text
	var base := h - h * SAFE - lift - 6.0 * u
	var tall := px * 0.86 + (small * 1.42 if line != "" else 0.0) + (small * 1.3 if kicker != "" else 0.0)
	_shade(ci, w, h, base - tall - 54.0 * u, right, 0.74 * k)
	var slide := (1.0 - k) * 22.0 * u * (1.0 if right else -1.0)
	if AppSettings.reduce_motion:
		slide = 0.0
	var edge := w * 0.05
	var x := (w - edge if right else edge) + slide
	var bar := Rect2(x - (5.0 * u if right else 0.0), base - tall, 5.0 * u, tall + 3.0 * u)
	ci.draw_rect(bar, Color(tint, k))
	var y := base - tall
	for row: Array in [[kicker, UfcTv.mid(), roundi(small * 0.92), 1.3 * small, tint.lightened(0.42)], [name, font, px, px * 0.86, SNOW], [line, UfcTv.mid(), small, small * 1.42, Color(0.84, 0.86, 0.9)]]:
		if String(row[0]).is_empty():
			continue
		y += float(row[3])
		var wide := UfcTv.tw(row[1], row[0], row[2])
		var tx := x - 15.0 * u - wide if right else x + 15.0 * u
		_line(ci, row[1], Vector2(tx, y), row[0], row[2], Color(row[4], k))


## Escurecido do canto de baixo, da borda para dentro. Duas faixas bastam e não pesam no celular.
static func _shade(ci: CanvasItem, w: float, h: float, top: float, right: bool, a: float) -> void:
	var deep := Color(0.0, 0.0, 0.0, a)
	var none := Color(0.0, 0.0, 0.0, 0.0)
	var far := w * (0.62 if w > h else 1.0)
	var x0 := w if right else 0.0
	var x1 := w - far if right else far
	var mid := lerpf(top, h, 0.42)
	ci.draw_polygon(PackedVector2Array([Vector2(x0, top), Vector2(x1, top), Vector2(x1, mid), Vector2(x0, mid)]),
		PackedColorArray([none, none, none, Color(deep, a * 0.62)]))
	ci.draw_polygon(PackedVector2Array([Vector2(x0, mid), Vector2(x1, mid), Vector2(x1, h), Vector2(x0, h)]),
		PackedColorArray([Color(deep, a * 0.62), none, none, deep]))


# --- Legenda ------------------------------------------------------------------------------

## Fala de quem não tem voz gravada, como a legenda de um programa: branca, no pé, sem caixa.
static func subtitle(ci: CanvasItem, w: float, h: float, words: String, who: String, tint: Color, k: float, lift: float = 0.0) -> void:
	if k <= 0.0 or words.is_empty():
		return
	var u := unit(w, h)
	var font: Font = Fonts.ui(620, 88)
	var px := roundi((27.0 if w > h else 30.0) * u)
	var room := w * (0.70 if w > h else 0.9)
	var lines := fold(font, words, px, room)
	while lines.size() > 2 and px > 12:
		px -= 1
		lines = fold(font, words, px, room)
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

## Os três números que explicam o round, numa faixa baixa: o meio do quadro continua do córner.
static func round_stats(ci: CanvasItem, w: float, h: float, names: Array, rows: Array, round_no: int, k: float, lift: float = 0.0) -> void:
	if k <= 0.0 or rows.is_empty():
		return
	var u := unit(w, h)
	var tall := w < h
	var high := 34.0 * u
	var wide := minf(w * 0.92, (620.0 if not tall else 430.0) * u)
	var body := high * (1.24 if not tall else float(rows.size()) * 0.9)
	var at := Vector2((w - wide) * 0.5, h - h * SAFE - lift - high - body + (1.0 - k) * 12.0 * u)
	ci.draw_rect(Rect2(at, Vector2(wide, high)), Color(NIGHT, 0.94 * k))
	ci.draw_rect(Rect2(at + Vector2(0, high), Vector2(wide, body)), Color(PLATE, 0.88 * k))
	var font := UfcTv.heavy()
	var px := roundi(22.0 * u)
	for i in 2:
		ci.draw_rect(Rect2(at.x if i == 0 else at.x + wide - 5.0 * u, at.y, 5.0 * u, high + body), Color(corner(i), k))
		var name := String(names[i]).to_upper()
		var size := UfcTv.fit(font, name, px, wide * 0.34)
		var x := at.x + 17.0 * u if i == 0 else at.x + wide - 17.0 * u - UfcTv.tw(font, name, size)
		_line(ci, font, Vector2(x, at.y + high * 0.5 + size * 0.35), name, size, Color(SNOW, k))
	_mid(ci, UfcTv.mid(), Rect2(at, Vector2(wide, high)), I18n.t("ROUND %d") % round_no, roundi(18.0 * u), Color(0.72, 0.75, 0.8, k))
	var pen := Rect2(at + Vector2(0, high), Vector2(wide, body))
	for n in rows.size():
		var cell := Rect2(pen.position + Vector2(wide * n / rows.size(), 0), Vector2(wide / rows.size(), body)) if not tall \
			else Rect2(pen.position + Vector2(0, body * n / rows.size()), Vector2(wide, body / rows.size()))
		_stat(ci, cell, rows[n], u, k)


static func _stat(ci: CanvasItem, cell: Rect2, row: Array, u: float, k: float) -> void:
	var num := UfcTv.num()
	var big := roundi(27.0 * u)
	var small := roundi(15.0 * u)
	var label := I18n.t(String(row[0]))
	var lw := UfcTv.tw(UfcTv.mid(), label, small)
	var spread := maxf(lw * 0.5 + 12.0 * u, 34.0 * u)
	var c := cell.get_center()
	_line(ci, UfcTv.mid(), Vector2(c.x - lw * 0.5, c.y + small * 0.36), label, small, Color(0.72, 0.75, 0.8, k))
	var a := String(row[1])
	var b := String(row[2])
	_line(ci, num, Vector2(c.x - spread - UfcTv.tw(num, a, big), c.y + big * 0.35), a, big, Color(SNOW, k * (1.0 if float(row[3]) >= float(row[4]) else 0.55)))
	_line(ci, num, Vector2(c.x + spread, c.y + big * 0.35), b, big, Color(SNOW, k * (1.0 if float(row[4]) >= float(row[3]) else 0.55)))


## Os cartões, um por vez, só com os números: quem levou é o locutor que diz.
static func cards(ci: CanvasItem, w: float, h: float, list: Array, shown: int, k: float, lift: float = 0.0, whose := false) -> void:
	if k <= 0.0 or list.is_empty():
		return
	var u := unit(w, h)
	var n := list.size()
	var cell := minf(138.0 * u, w * 0.94 / n)
	var gap := 8.0 * u
	var high := 74.0 * u
	var x := (w - cell * n - gap * (n - 1)) * 0.5
	var y := h - h * SAFE - lift - high
	for i in mini(shown, n):
		var box := Rect2(x + (cell + gap) * i, y, cell, high)
		ci.draw_rect(box, Color(NIGHT, 0.92 * k))
		var who := String(list[i][0]).to_upper()
		var px := UfcTv.fit(UfcTv.mid(), who, roundi(15.0 * u), cell - 12.0 * u)
		_mid(ci, UfcTv.mid(), Rect2(box.position + Vector2(0, 4.0 * u), Vector2(cell, 20.0 * u)), who, px, Color(0.72, 0.75, 0.8, k))
		var hi := maxi(int(list[i][1]), int(list[i][2]))
		var lo := mini(int(list[i][1]), int(list[i][2]))
		if whose and hi != lo:
			# O canto já foi dito em voz alta: a linha em cima lembra de quem é o cartão.
			ci.draw_rect(Rect2(x + (cell + gap) * i, y, cell, 4.0 * u), Color(corner(0 if int(list[i][1]) == hi else 1), k))
		_mid(ci, UfcTv.num(), Rect2(box.position + Vector2(0, 22.0 * u), Vector2(cell, high - 24.0 * u)), "%d–%d" % [hi, lo], roundi(37.0 * u), Color(SNOW, k))


## Reprise: a palavra no alto e, embaixo, de quem foi e o que foi. Nada mais.
static func replay(stage: FightStage2D, ci: CanvasItem, w: float, h: float, inset: Vector2 = Vector2.ZERO) -> void:
	var u := unit(w, h)
	var k := 1.0 if AppSettings.reduce_motion else smoothstep(0.10, 0.42, float(stage.replay.get("shown", 1.0)))
	var word := I18n.t("REPLAY")
	var px := roundi(19.0 * u)
	var font := UfcTv.heavy()
	var at := inset + Vector2(w * 0.05 * (1.0 if w > h else 0.8), h * SAFE * (1.0 if w > h else 0.6))
	var wide := UfcTv.tw(font, word, px) + 18.0 * u
	ci.draw_rect(Rect2(at, Vector2(wide, px * 1.44)), Color(SNOW, 0.94))
	_mid(ci, font, Rect2(at, Vector2(wide, px * 1.44)), word, px, NIGHT)
	var beat: Dictionary = stage.replay_info().get("beat", {})
	var side := ReplayGraphics.star(beat) if not beat.is_empty() else -1
	if side not in [0, 1]:
		return
	var what := I18n.t(ReplayGraphics.label_for(beat))
	if String(beat.get("type", "")) == "fin" and beat.has("sub"):
		what = I18n.t(String(Styles.sub(String(beat.sub)).get("name", "")))
	if beat.has("t") and beat.has("r"):
		what += "   ·   R%d  %s" % [int(beat.r), Fmt.clock(FightEngine.ROUND_S - float(beat.t))]
	lower(ci, w, h, k, corner(side), stage.replay_name(side).to_upper(), what, false, stage.theater_foot)


# --- Vinheta --------------------------------------------------------------------------------

## A lâmina que cobre um corte: entra pela esquerda, fecha a tela no meio do tempo (é aí que a imagem troca) e sai pela
## direita. Fundo quase preto, a cor da casa só no fio das bordas e a marca parada no centro. `k` vai de 0 a 1.
static func wipe(stage: FightStage2D, ci: CanvasItem, w: float, h: float, k: float) -> void:
	var slant := h * 0.20
	var far := w + slant * 2.0
	var lead := lerpf(-slant - w * 0.08, far, smoothstep(0.0, 1.0, clampf(k / 0.47, 0.0, 1.0)))
	var tail := lerpf(-slant - w * 0.08, far, smoothstep(0.0, 1.0, clampf((k - 0.53) / 0.47, 0.0, 1.0)))
	if lead <= tail:
		return
	var tint: Color = stage._org if stage._ufc() else stage._broadcast.stripe
	_blade(ci, tail, lead, slant, h, Color(NIGHT, 1.0))
	# Três chapas mais claras correm por dentro, cada uma no seu passo: dá metal à lâmina sem foto nem brilho.
	for i in 3:
		var at := lerpf(tail, lead, fposmod(0.18 + 0.31 * i + k * (0.20 + 0.07 * i), 1.0))
		_blade(ci, maxf(tail, at), minf(lead, at + w * (0.10 + 0.05 * i)), slant, h, Color(1, 1, 1, 0.030 + 0.012 * i))
	var thick := maxf(5.0, w * 0.014)
	for edge: Array in [[lead, -1.0], [tail, 1.0]]:
		var x: float = edge[0]
		var inward: float = edge[1]
		_blade(ci, minf(x, x + inward * thick), maxf(x, x + inward * thick), slant, h, tint)
		var fine := x + inward * thick * 1.9
		_blade(ci, minf(fine, fine + inward * thick * 0.28), maxf(fine, fine + inward * thick * 0.28), slant, h, Color(SNOW, 0.85))
	# A marca só aparece com a chapa inteira atrás dela.
	var mid := Vector2(w, h) * 0.5
	var tex := stage._package_logo()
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
	var words := stage.wipe_text
	if tex != null:
		ci.draw_texture_rect(tex, box, false, Color(1, 1, 1, show))
	else:
		var px := UfcTv.fit(UfcTv.heavy(), stage.logo.to_upper(), roundi(high * 0.62), w * 0.62)
		_mid(ci, UfcTv.heavy(), box, stage.logo.to_upper(), px, Color(SNOW, show))
	if words != "":
		var u := unit(w, h)
		var px := roundi(19.0 * u)
		_mid(ci, UfcTv.heavy(), Rect2(0, box.end.y + 8.0 * u, w, px * 1.4), I18n.t(words).to_upper(), px, Color(tint.lightened(0.35), show))


static func _blade(ci: CanvasItem, from: float, to: float, slant: float, h: float, ink: Color) -> void:
	if to - from < 0.5:
		return
	ci.draw_colored_polygon(PackedVector2Array([Vector2(from + slant * 0.5, 0), Vector2(to + slant * 0.5, 0), Vector2(to - slant * 0.5, h), Vector2(from - slant * 0.5, h)]), ink)


# --- Quem está no ar ------------------------------------------------------------------------

static func _window(t: float, from: float, to: float, ease_s: float = 0.32) -> float:
	if t <= from or t >= to:
		return 0.0
	return 1.0 if AppSettings.reduce_motion else smoothstep(from, from + ease_s, t) * (1.0 - smoothstep(to - ease_s, to, t))


## Um gráfico por vez, na ordem em que a noite acontece.
static func draw(stage: FightStage2D, ci: CanvasItem, w: float, h: float) -> void:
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
		lower(ci, w, h, _window(stage._loc_t, 0.2, 3.0), GOLD, stage.program.host.to_upper(), I18n.t("Locutor oficial"), false, lift)
	elif stage._intro_p() >= 0.0:
		_intro(stage, ci, w, h, lift)
	elif stage._corner_on():
		_corner(stage, ci, w, h, lift)
	elif stage._ended:
		_over(stage, ci, w, h, lift)
	_speech(stage, ci, w, h, lift)


static func _live(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var k := 1.0 if AppSettings.reduce_motion else smoothstep(0.0, 0.4, stage.score_age)
	# Com o jogador na lona a tela é só a contagem e o equilíbrio dele.
	if (stage.theater_score or not stage.theater) and not stage._act.has("rise"):
		score(ci, w, h, frame(stage), k, false, Vector2(0.0, lift))
	if stage._act.has("count") and stage._boxing_count() >= 1.0:
		stage._draw_boxing_count(w)
		return
	if stage.archive_clip:
		replay_mark(ci, w, h, stage.theater_inset)
	else:
		_mark(stage, ci, w, h, _window(stage.score_age, 0.5, MARK_S, 0.5))
	# Ponto tirado, médico e advertência mudam a luta: ficam, em uma linha, enquanto valem.
	if stage._caption_t > 0.0 and stage._cap_rule and stage._caption != "":
		subtitle(ci, w, h, stage._caption, I18n.t("ARBITRAGEM"), GOLD, clampf(stage._caption_t * 3.0, 0.0, 1.0), lift + 62.0 * unit(w, h))


static func replay_mark(ci: CanvasItem, w: float, h: float, inset: Vector2) -> void:
	var u := unit(w, h)
	var px := roundi(17.0 * u)
	var word := I18n.t("REPLAY")
	var at := inset + Vector2(w * 0.05, h * SAFE)
	ci.draw_string_outline(UfcTv.heavy(), at + Vector2(0, px), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.5))
	_line(ci, UfcTv.heavy(), at + Vector2(0, px), word, px, Color(1, 1, 1, 0.8))


static func frame(stage: FightStage2D) -> Dictionary:
	var d := {"a": stage.bug.get("a", ""), "b": stage.bug.get("b", ""), "r": stage.bug.get("r", 1), "clock": stage.bug.get("clock", ""),
		"title": bool(stage.bout_info.get("title", false)), "accent": stage._broadcast.stripe if not stage._ufc() else UfcTv.RED}
	if stage.theater_gas and not stage.archive_clip:
		d["gas"] = [stage.stamina[0], stage.stamina[1]]
	return d


## A marca da casa aparece na volta de cada round e sai, como o selo de um canal.
static func _mark(stage: FightStage2D, ci: CanvasItem, w: float, h: float, k: float) -> void:
	var tex := stage._tv_mark()
	if tex == null or k <= 0.0:
		return
	var u := unit(w, h)
	var high := 24.0 * u
	var wide := minf(high * OrgMarks.aspect(tex), 120.0 * u)
	high = wide / OrgMarks.aspect(tex)
	# Com alguém no controle, o canto direito é da câmera e da pausa.
	var at := Vector2(w * 0.05 if stage.direct_side() >= 0 else w * 0.95 - wide, h * SAFE) + Vector2(stage.theater_inset.x if stage.direct_side() >= 0 else 0.0, stage.theater_inset.y)
	ci.draw_texture_rect(tex, Rect2(at, Vector2(wide, high)), false, Color(1, 1, 1, 0.62 * k))


static func _rank(stage: FightStage2D, i: int) -> String:
	var tag := stage._rank_tag(i)
	if tag in ["C", "IC"]:
		var fem := bool((stage._info[i] as Dictionary).get("fem", false))
		if tag == "IC":
			return I18n.t("CAMPEÃ INTERINA") if fem else I18n.t("CAMPEÃO INTERINO")
		return I18n.t("CAMPEÃ") if fem else I18n.t("CAMPEÃO")
	return "#" + tag if tag != "" else ""


## Cartel, país e ranking: o que o público quer saber de quem está entrando.
static func person(stage: FightStage2D, i: int) -> String:
	var parts := PackedStringArray()
	if stage._fgt.size() == 2:
		var f: Fighter = stage._fgt[i]
		parts.append(f.record_text() if f.is_pro() else I18n.t("Amador"))
		parts.append(DataDB.nation_name(f.nation))
	else:
		parts.append(String((stage._info[i] as Dictionary).get("sub", "")))
	return "   ·   ".join(parts)


static func _walk(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var t := stage._wk.local_t()
	var i := stage._wk.who()
	lower(ci, w, h, _window(t, stage._wk.name_at(), stage._wk.name_at() + NAME_S), corner(i), String((stage._info[i] as Dictionary).name).to_upper(),
		person(stage, i), false, lift, _rank(stage, i))


static func _intro(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var p := stage._intro_p()
	for i in 2:
		var a0 := 0.02 if FightStage2D._slot(i) == 0 else 0.24
		lower(ci, w, h, _window(p, a0, a0 + 0.17, 0.02), corner(i), String((stage._info[i] as Dictionary).name).to_upper(), person(stage, i), i == 1, lift, _rank(stage, i))
	if not stage.boxing:
		# O nome dele entra quando ele está sozinho no quadro; sem esse plano, na encarada.
		var at := Vector2(0.445, 0.496) if stage.tv_opens() and bool(stage._act.full) else Vector2(0.72, 0.84)
		lower(ci, w, h, _window(p, at.x, at.y, 0.008 if stage.tv_opens() else 0.02), GOLD, stage.program.referee.to_upper(), I18n.t("Árbitro"), false, lift)


static func _corner(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	if stage._medical_side >= 0:
		return
	var t := stage._bt - 0.8 - stage._girl_span()
	var k := _window(t, 0.25, STATS_S)
	if k > 0.0:
		round_stats(ci, w, h, stage._short_names(), three(stage), stage._stat_r, k, lift)


## Golpes certos, quedas e controle. Um knockdown toma o lugar do controle: é ele que decide o round.
static func three(stage: FightStage2D) -> Array:
	var s: Array = stage._stat
	var rows := [["GOLPES", str(int(s[0].g)), str(int(s[1].g)), int(s[0].g), int(s[1].g)]]
	if not stage.boxing:
		rows.append(["QUEDAS", str(int(s[0].q)), str(int(s[1].q)), int(s[0].q), int(s[1].q)])
	if int(s[0].kd) + int(s[1].kd) > 0:
		rows.append(["KNOCKDOWNS", str(int(s[0].kd)), str(int(s[1].kd)), int(s[0].kd), int(s[1].kd)])
	elif stage._rs_eng.size() == 2:
		var a := float(stage._rs_eng[0].get("ctrl", 0.0))
		var b := float(stage._rs_eng[1].get("ctrl", 0.0))
		if a + b >= 10.0:
			rows.append(["CONTROLE", Fmt.elapsed(a), Fmt.elapsed(b), a, b])
	return rows


static func side_of(stage: FightStage2D) -> int:
	return int(stage.result_info.get("side", -1))


static func _over(stage: FightStage2D, ci: CanvasItem, w: float, h: float, lift: float) -> void:
	var how: String = {"KO": "NOCAUTE", "TKO": "NOCAUTE TÉCNICO", "FIN": "FINALIZAÇÃO", "FINT": "FINALIZAÇÃO", "medical": "NOCAUTE TÉCNICO"}.get(stage._method, "")
	if stage._ann < 0.0:
		if how != "" and stage._winner >= 0:
			finish(ci, w, h, stage._winner, String(stage._short_names()[stage._winner]), I18n.t(how), _window(stage._end_t, 0.9, 0.9 + FINISH_S), lift)
		return
	if not stage._ann_on or stage.result_info.is_empty():
		return
	var info: Dictionary = stage.result_info
	var list: Array = info.get("cards", [])
	if stage._method in ["DEC", "EMP"] and not list.is_empty():
		if stage.verdict_on():
			# Cada nota entra quando o locutor termina de ler, e a papeleta some quando o braço sobe.
			var at := stage.verdict_time()
			var read: Array = (stage._verdict.cards as Array).filter(func(t: float) -> bool: return at >= t)
			if not read.is_empty():
				cards(ci, w, h, list, read.size(), _window(at, float(read[0]), float(stage._verdict.call) + 0.5), lift, not FightStage2D.RingVoice.unanimous(list, side_of(stage)))
		else:
			cards(ci, w, h, list, clampi(int((stage._ann - 0.35) / 0.6) + 1, 0, list.size()), _window(stage._ann, 0.0, 2.8), lift)
	var side := int(info.get("side", -1))
	var line := String(info.get("method", ""))
	if String(info.get("when", "")) != "":
		line += "   ·   " + String(info.when)
	var title := I18n.t(String(info.get("caption", ""))).trim_suffix("!")
	if title.is_empty() and side < 0:
		title = I18n.t("EMPATE")
	var until := minf(6.9, FightStage2D.GESTURE_AT + 0.42) if stage._signature > 0 or stage._party > 0.0 else 6.9
	lower(ci, w, h, _window(stage._ann, 2.75, until), GOLD if stage._ann_belt else (corner(side) if side >= 0 else SNOW),
		String(info.get("name", "")).to_upper(), line, side == 1, lift, title)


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
			subtitle(ci, w, h, stage._caption, I18n.t("ARBITRAGEM"), GOLD, k, lift)
		return
	var up := lift
	if stage._intro_p() >= 0.0 or stage._walk_on() or stage._loc_on():
		# O nome de quem está no quadro ocupa o canto de baixo: a fala do locutor sobe um andar.
		up += 118.0 * u
	elif stage._corner_on():
		up += 96.0 * u
	subtitle(ci, w, h, said[1], said[0], GOLD, k, up)
