class_name UfcTv
extends RefCounted
## Pacote de TV do UFC (1.64.0), montado na estrutura da transmissão de verdade: gráficos baixos
## e retos, preto, grafite e o vermelho da casa, o dourado só para cinturão e campeão, a letra
## pesada e estreita em caixa alta. Nada aqui é arte copiada: tudo é desenhado no CanvasItem do
## palco, com a marca que o jogo já tem (OrgMarks.ufc).
## - `clock`: o relógio da luta no canto de baixo à esquerda: a marca, os dois nomes empilhados
##   (canto, bandeira, ranking), round e tempo, a aba da categoria em cima e a aba de números
##   que abre ao lado de vez em quando (golpes significativos, quedas);
## - `name_super`: a placa de nome da caminhada e da apresentação, entrando da esquerda;
## - `tale`: a ficha técnica de tela cheia, os dois frente a frente com o retrato de cada um;
## - `round_stats`: os números do round no intervalo, com os do motor (certos/tentados, quedas,
##   tempo de controle);
## - `scorecards` e `result`: os cartões oficiais e o resultado oficial;
## - `interview`: a placa da entrevista no octógono.
## Nada gasta RNG nem guarda estado.

const BLACK := Color("#0A0A0B")
const COAL := Color("#18181A")
const COAL2 := Color("#222225")
const GREY := Color("#8C8C92")
const RED := Color("#D20A0A")
const GOLD := Color("#C9A54C")

static var _heavy: Font = null
static var _mid: Font = null
static var _num: Font = null


static func heavy() -> Font:
	if _heavy == null:
		_heavy = BrandLogo.font(780.0, 86.0)
	return _heavy


static func mid() -> Font:
	if _mid == null:
		_mid = BrandLogo.font(600.0, 92.0)
	return _mid


static func num() -> Font:
	if _num == null:
		_num = BrandLogo.font(860.0, 90.0)
	return _num


static func corner(i: int) -> Color:
	return UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


static func fit(font: Font, text: String, fs: int, maxw: float) -> int:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw <= maxw or tw <= 0.0:
		return fs
	return maxi(7, int(floor(float(fs) * maxw / tw)))


static func tw(font: Font, text: String, fs: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Texto com a linha de base no meio da altura `rh` que começa em `y`.
static func mid_text(ci: CanvasItem, font: Font, x: float, y: float, rh: float, t: String, fs: int, col: Color) -> void:
	ci.draw_string(font, Vector2(x, y + rh * 0.5 + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Etiqueta de ranking: "C" (ou "IC") no quadrado dourado, o número em grafite.
static func rank_chip(ci: CanvasItem, x: float, y: float, h: float, tag: String, a: float) -> float:
	if tag == "":
		return 0.0
	var champ := tag == "C" or tag == "IC"
	var t := tag if champ else "#" + tag.trim_prefix("#")
	var fs := int(h * 0.72)
	var wd := maxf(h, tw(heavy(), t, fs) + h * 0.34)
	ci.draw_rect(Rect2(x, y, wd, h), Color(GOLD if champ else Color("#3A3A3E"), a))
	ci.draw_string(heavy(), Vector2(x + (wd - tw(heavy(), t, fs)) * 0.5, y + h * 0.5 + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Color(0.06, 0.06, 0.06, a) if champ else Color(1, 1, 1, a))
	return wd


static func flag(ci: CanvasItem, painter: FlagView, nat: String, r: Rect2, a: float) -> void:
	if painter == null or nat == "" or a < 0.5:
		return
	painter.paint_on(ci, nat, r)


# --- Relógio da luta ----------------------------------------------------------------------

static func live(ci: CanvasItem, w: float, u: float, mark: Texture2D, info: Dictionary, seconds: int, replay: bool = false) -> void:
	var h := u * 0.43
	var right := w - u * 0.4
	var y := u * 0.4
	var label := I18n.t("REPLAY") if replay else I18n.t("AO VIVO")
	var fs := maxi(7, int(h * 0.68))
	var width := tw(heavy(), label, fs) + h * 0.68
	var x := right - width
	var mw := OrgMarks.aspect(mark) * h
	ci.draw_rect(Rect2(x - mw - h * 0.62, y - 0.12 * h, mw + h * 0.62, h * 1.24), Color(BLACK, 0.86))
	OrgMarks.draw_centered(ci, mark, Vector2(x - mw * 0.5 - h * 0.31, y + h * 0.5), h)
	ci.draw_rect(Rect2(x, y - 0.12 * h, width, h * 1.24), RED)
	mid_text(ci, heavy(), x + h * 0.34, y, h, label, fs, Color.WHITE)
	var place := String(info.get("venue", ""))
	if place == "":
		place = String(info.get("city", ""))
	if seconds >= 270 and place != "":
		var cap := place.to_upper()
		var ps := fit(heavy(), cap, fs, w * 0.4)
		var left := right - tw(heavy(), cap, ps) - h * 0.6
		ci.draw_rect(Rect2(left, y + 1.12 * h, right - left, h * 1.14), Color(BLACK, 0.86))
		mid_text(ci, heavy(), left + h * 0.3, y + 1.12 * h, h * 1.14, cap, ps, Color.WHITE)


## `d`: {"a", "b", "ta", "tb", "na", "nb", "r", "rounds", "clock", "tab", "gold"} e, para a aba de
## números, "stat": {"label", "va", "vb", "k"} (k de 0 a 1, abrindo). `k`: entrada (0 a 1).
static func clock(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, d: Dictionary, painter: FlagView) -> void:
	if k <= 0.0:
		return
	var a := clampf(k * 1.4, 0.0, 1.0)
	var rh := u * 0.54
	var x0 := u * 0.3 - (1.0 - k) * u * 3.0
	var y1 := h - u * 0.3
	var y0 := y1 - rh * 2.0
	var lw := rh * 2.0 * 1.05
	var nw := minf(u * 4.7, w * 0.42)
	var cw := u * 1.85
	# Marca: o bloco preto com o logo branco.
	ci.draw_rect(Rect2(x0, y0, lw, rh * 2.0), Color(BLACK, 0.96 * a))
	if mark != null:
		var mh := rh * 0.62
		var mw := minf(mh * OrgMarks.aspect(mark), lw - rh * 0.4)
		mh = mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(x0 + (lw - mw) * 0.5, y0 + rh - mh * 0.5, mw, mh), false, Color(1, 1, 1, a))
	# Os dois nomes, um em cima do outro: vermelho em cima, azul embaixo.
	var nx := x0 + lw
	for i in 2:
		var ry := y0 + rh * float(i)
		ci.draw_rect(Rect2(nx, ry, nw, rh), Color(COAL if i == 0 else COAL2, 0.95 * a))
		ci.draw_rect(Rect2(nx, ry, rh * 0.13, rh), Color(corner(i), a))
		var tx := nx + rh * 0.3
		var nat := String(d.get("na" if i == 0 else "nb", ""))
		if nat != "" and painter != null:
			var fh := rh * 0.42
			flag(ci, painter, nat, Rect2(tx, ry + (rh - fh) * 0.5, fh * 1.5, fh), a)
			tx += fh * 1.5 + rh * 0.22
		var tag := String(d.get("ta" if i == 0 else "tb", ""))
		var cwid := rank_chip(ci, tx, ry + rh * 0.2, rh * 0.6, tag, a)
		if cwid > 0.0:
			tx += cwid + rh * 0.2
		var nm := String(d.get("a" if i == 0 else "b", ""))
		var fs := fit(heavy(), nm, int(rh * 0.6), nx + nw - tx - rh * 0.2)
		mid_text(ci, heavy(), tx, ry, rh, nm, fs, Color(1, 1, 1, a))
	ci.draw_rect(Rect2(nx, y0 + rh - 0.5, nw, 1.0), Color(0, 0, 0, 0.6 * a))
	# Round e tempo: o round pequeno em cima, o relógio grande embaixo (vermelho nos últimos 10 s).
	var cx := nx + nw
	ci.draw_rect(Rect2(cx, y0, cw, rh * 2.0), Color(BLACK, 0.96 * a))
	var r := int(d.get("r", 1))
	var rounds := int(d.get("rounds", 3))
	var rt := I18n.t("ROUND %d") % r
	var rfs := int(rh * 0.42)
	ci.draw_string(mid(), Vector2(cx + rh * 0.28, y0 + rh * 0.62), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, Color(GREY.lightened(0.2), a))
	# Riscos dos rounds à direita do "ROUND N".
	var px := cx + rh * 0.28 + tw(mid(), rt, rfs) + rh * 0.2
	for j in rounds:
		var bx := px + float(j) * rh * 0.2
		if bx + rh * 0.1 > cx + cw - rh * 0.15:
			break
		ci.draw_rect(Rect2(bx, y0 + rh * 0.3, rh * 0.1, rh * 0.34), Color(RED, a) if j < r else Color(1, 1, 1, 0.25 * a))
	var clk := String(d.get("clock", ""))
	var late := _secs(clk) >= 0 and _secs(clk) <= 10 and _secs(clk) > 0
	var cfs := int(rh * 0.98)
	ci.draw_string(num(), Vector2(cx + rh * 0.26, y0 + rh * 1.78), clk, HORIZONTAL_ALIGNMENT_LEFT, -1, fit(num(), clk, cfs, cw - rh * 0.5),
		Color(Color("#FF3B30") if late else Color.WHITE, a))
	# Aba da categoria em cima ("PESO-LEVE · DISPUTA DE CINTURÃO" em dourado no cinturão).
	var tab := String(d.get("tab", ""))
	if tab != "":
		var gold := bool(d.get("gold", false))
		var th := rh * 0.62
		var tfs := int(th * 0.66)
		var twd := minf(tw(heavy(), tab, tfs) + th * 0.8, lw + nw + cw)
		ci.draw_rect(Rect2(x0, y0 - th, twd, th), Color(GOLD if gold else BLACK, 0.95 * a))
		if not gold:
			ci.draw_rect(Rect2(x0, y0 - th, th * 0.12, th), Color(RED, a))
		ci.draw_string(heavy(), Vector2(x0 + th * 0.4, y0 - th * 0.5 + tfs * 0.36), tab, HORIZONTAL_ALIGNMENT_LEFT, -1, fit(heavy(), tab, tfs, twd - th * 0.6),
			Color(0.05, 0.05, 0.05, a) if gold else Color(1, 1, 1, a))
	# Aba de números: abre à direita do relógio, um número na altura de cada nome.
	var stt: Dictionary = d.get("stat", {})
	var sk := float(stt.get("k", 0.0))
	if sk > 0.0:
		var sx := cx + cw
		var sw := minf(u * 2.55, w - sx - u * 0.2)
		if sw < rh * 1.65:
			return
		var sa := a * clampf(sk * 2.0 - 1.0, 0.0, 1.0)
		ci.draw_rect(Rect2(sx, y0, sw * sk, rh * 2.0), Color(COAL, 0.96 * a))
		if sa <= 0.0:
			return
		var lab := String(stt.get("label", ""))
		var lfs := fit(heavy(), lab, int(rh * 0.43), sw - rh * 0.3)
		ci.draw_rect(Rect2(sx, y0 - rh * 0.62, sw, rh * 0.62), Color(RED, sa))
		mid_text(ci, heavy(), sx + (sw - tw(heavy(), lab, lfs)) * 0.5, y0 - rh * 0.62, rh * 0.62, lab, lfs, Color(1, 1, 1, sa))
		for i in 2:
			var ry := y0 + rh * float(i)
			var v := String(stt.get("va" if i == 0 else "vb", ""))
			var vfs := fit(num(), v, int(rh * 0.64), sw - rh * 0.4)
			ci.draw_rect(Rect2(sx, ry, sw, rh), Color(COAL if i == 0 else COAL2, sa))
			ci.draw_rect(Rect2(sx, ry, rh * 0.12, rh), Color(corner(i), sa))
			mid_text(ci, num(), sx + (sw - tw(num(), v, vfs)) * 0.5, ry, rh, v, vfs, Color(1, 1, 1, sa))


## "4:59" -> 299; -1 se não der para ler.
static func _secs(clk: String) -> int:
	if not clk.contains(":"):
		return -1
	return int(clk.get_slice(":", 0)) * 60 + int(clk.get_slice(":", 1))


# --- Placa de nome ------------------------------------------------------------------------

## `d`: {"tag", "name", "nick", "line", "nat", "rank", "side"}. Entra da esquerda, a faixa
## abrindo primeiro e o texto depois, como a placa da TV. `k`: 0 fora, 1 no lugar.
## 3.29: onde fica o retrato (o rosto escaneado, quando há) em pé sobre a ponta da faixa do nome.
## Mesmas medidas de `name_super`.
static func super_slot(w: float, h: float, u: float, k: float, walk: bool) -> Rect2:
	var pw := minf(w - u * 0.8, u * (10.6 if walk else 9.6))
	var x0 := u * (0.4 if walk else 0.3)
	var y0 := h - u * (0.45 + 0.56 + 1.05 + 0.48)
	var side := u * 3.0
	return Rect2(x0 + pw * smoothstep(0.0, 0.6, k) - side - u * 0.1, y0 - side, side, side)


static func name_super(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, d: Dictionary, painter: FlagView) -> void:
	if k <= 0.0:
		return
	var side := int(d.get("side", 0))
	var open := smoothstep(0.0, 0.6, k)
	var ta := smoothstep(0.45, 1.0, k)
	var walk := d.has("walk")
	var pw := minf(w - u * 0.8, u * (10.6 if walk else 9.6))
	var x0 := u * (0.4 if walk else 0.3)
	var nh := u * 1.05
	var lh := u * 0.56
	var th := u * 0.48
	var y0 := h - u * 0.45 - lh - nh - th
	var cur := pw * open
	# Aba de cima: canto e apelido; faixa do nome; linha de baixo com cartel e país.
	var tag := String(d.get("tag", ""))
	var tfs := fit(heavy(), tag, maxi(7, int(th * 0.62)), pw - th * 0.9)
	var tabw := minf(tw(heavy(), tag, tfs) + th * 0.9, cur)
	var cc := corner(side) if side >= 0 else RED
	ci.draw_rect(Rect2(x0, y0, tabw, th), Color(cc, 0.96))
	ci.draw_string(heavy(), Vector2(x0 + th * 0.4, y0 + th * 0.5 + tfs * 0.36), tag, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, tabw - th * 0.5), tfs, Color(1, 1, 1, ta))
	var panel: Color = d.get("panel", BLACK)
	if panel.get_luminance() > 0.16:
		panel = panel.darkened(0.72)
	var rank := String(d.get("rank", ""))
	var brand: Color = GOLD if rank in ["C", "IC"] else d.get("brand", cc)
	ci.draw_rect(Rect2(x0, y0 + th, cur, nh), Color(panel, 0.96))
	ci.draw_rect(Rect2(x0, y0 + th + nh, cur, lh), Color(panel.lerp(COAL2, 0.9), 0.98))
	if walk:
		var alias := String(d.get("alias", ""))
		if alias != "" and cur > tabw + th * 2.0:
			var nick := "“%s”" % alias.to_upper()
			var size := fit(heavy(), nick, tfs, pw - tabw - th)
			var length := minf(cur - tabw, tw(heavy(), nick, size) + th)
			ci.draw_rect(Rect2(x0 + tabw, y0, length, th), Color(panel, 0.9))
			ci.draw_string(heavy(), Vector2(x0 + tabw + th * 0.49, y0 + th * 0.5 + size * 0.36), nick,
				HORIZONTAL_ALIGNMENT_LEFT, length - th * 0.9, size, Color(1, 1, 1, ta))
		ci.draw_rect(Rect2(x0, y0 + th + nh + lh, cur * float(d["walk"]), maxf(u * 0.038, 1.0)), brand)
	ci.draw_rect(Rect2(x0, y0 + th, maxf(0.0, minf(cur, u * 0.12)), nh + lh), cc)
	if ta <= 0.0:
		return
	var tx := x0 + u * 0.42
	var rw := rank_chip(ci, tx, y0 + th + nh * 0.22, nh * 0.56, rank, ta)
	if rw > 0.0:
		tx += rw + u * 0.22
	var nm := String(d.get("name", ""))
	var mw := 0.0
	if mark != null:
		var mark_height := 0.62 if walk and OrgMarks.aspect(mark) < 1.65 else 0.32
		mw = minf(u * mark_height * OrgMarks.aspect(mark), u * 1.2)
		var mh := mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(x0 + pw - mw - u * 0.35, y0 + th + (nh - mh) * 0.5, mw, mh), false, Color(1, 1, 1, ta * 0.9))
	var nfs := fit(heavy(), nm, int(nh * 0.72), x0 + pw - tx - mw - u * 0.6)
	mid_text(ci, heavy(), tx, y0 + th, nh, nm, nfs, Color(1, 1, 1, ta))
	var lx := x0 + u * 0.42
	var nat := String(d.get("nat", ""))
	if nat != "" and painter != null:
		var fh := lh * 0.5
		flag(ci, painter, nat, Rect2(lx, y0 + th + nh + (lh - fh) * 0.5, fh * 1.5, fh), ta)
		lx += fh * 1.5 + u * 0.18
	var line := String(d.get("line", ""))
	var change := float(d.get("change", 0.0))
	var slide := change if change < 0.5 else change - 1.0
	var opacity := ta * absf(2.0 * change - 1.0)
	var lfs := fit(mid(), line, maxi(8, int(lh * 0.61)), x0 + pw - lx - u * 0.3)
	mid_text(ci, mid(), lx, y0 + th + nh - slide * lh * 0.44, lh, line, lfs, Color(0.92, 0.92, 0.97, opacity))


# --- Ficha técnica ------------------------------------------------------------------------

## Onde ficam os dois retratos (o palco põe os Portrait por cima): [Rect2 vermelho, Rect2 azul].
static func tale_slots(w: float, h: float, u: float, k: float) -> Array:
	var g := _tale_geom(w, h, u, k)
	var r: Rect2 = g[0]
	var head: float = g[1]
	var pw := g[2] as float
	var sw := pw * 0.25
	var sh := r.size.y - head
	return [Rect2(r.position.x, r.position.y + head, sw, sh), Rect2(r.end.x - sw, r.position.y + head, sw, sh)]


static func _tale_geom(w: float, h: float, u: float, k: float) -> Array:
	var pw := minf(w - u * 0.4, u * 12.2)
	var head := u * 0.95
	var rh := u * 0.6
	var ph := head + rh * 7.0 + u * 0.25
	var x0 := (w - pw) * 0.5
	var y0 := (h - ph) * 0.42 + (1.0 - k) * u * 0.8
	return [Rect2(x0, y0, pw, ph), head, pw, rh]


## `d`: {"names": [..], "nats": [..], "ranks": [..], "rows": [[rótulo, a, b], ...]}.
static func tale(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, d: Dictionary, painter: FlagView) -> void:
	if k <= 0.0:
		return
	var a := clampf(k * 1.5, 0.0, 1.0)
	var g := _tale_geom(w, h, u, k)
	var r: Rect2 = g[0]
	var head: float = g[1]
	var pw: float = g[2]
	var rh: float = g[3]
	ci.draw_rect(r, Color(BLACK, 0.95 * a))
	ci.draw_rect(Rect2(r.position, Vector2(pw, maxf(2.0, u * 0.07))), Color(RED, a))
	# Lados dos retratos: degradê da cor do canto subindo do pé.
	var slots := tale_slots(w, h, u, k)
	for i in 2:
		var s: Rect2 = slots[i]
		var c0 := Color(corner(i).darkened(0.35), 0.0)
		var c1 := Color(corner(i).darkened(0.2), 0.85 * a)
		ci.draw_polygon(PackedVector2Array([s.position, s.position + Vector2(s.size.x, 0), s.end, s.position + Vector2(0, s.size.y)]),
			PackedColorArray([c0, c0, c1, c1]))
	# Cabeçalho: os nomes nas pontas com a bandeira e o ranking; no meio a marca e o título.
	var title := I18n.t("FICHA TÉCNICA")
	var tfs := fit(heavy(), title, int(u * 0.4), pw * 0.32)
	var mw := 0.0
	if mark != null:
		mw = minf(u * 0.3 * OrgMarks.aspect(mark), u * 1.1)
	var cx := r.position.x + pw * 0.5
	var bw := mw + u * 0.15 + tw(heavy(), title, tfs)
	if mark != null:
		var mh := mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(cx - bw * 0.5, r.position.y + (head - mh) * 0.5, mw, mh), false, Color(1, 1, 1, a))
	ci.draw_string(heavy(), Vector2(cx - bw * 0.5 + mw + u * 0.15, r.position.y + head * 0.5 + tfs * 0.36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(1, 1, 1, a))
	var names: Array = d.get("names", ["", ""])
	var nats: Array = d.get("nats", ["", ""])
	var ranks: Array = d.get("ranks", ["", ""])
	for i in 2:
		var nm := String(names[i])
		var room := pw * 0.3
		var nfs := fit(heavy(), nm, int(u * 0.46), room - u * 0.9)
		var nwid := tw(heavy(), nm, nfs)
		var fh := u * 0.26
		var x := r.position.x + u * 0.3 if i == 0 else r.end.x - u * 0.3 - nwid
		var fx := x + nwid + u * 0.14 if i == 0 else x - u * 0.14 - fh * 1.5
		ci.draw_string(heavy(), Vector2(x, r.position.y + head * 0.5 + nfs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(1, 1, 1, a))
		if String(nats[i]) != "":
			flag(ci, painter, String(nats[i]), Rect2(fx, r.position.y + head * 0.5 - fh * 0.5, fh * 1.5, fh), a)
		var rk := String(ranks[i])
		if rk != "":
			var chh := u * 0.36
			var t := rk if rk == "C" or rk == "IC" else "#" + rk
			var cwd := maxf(chh, tw(heavy(), t, int(chh * 0.72)) + chh * 0.34)
			rank_chip(ci, r.position.x + u * 0.3 if i == 0 else r.end.x - u * 0.3 - cwd, r.position.y + head + u * 0.15, chh, rk, a)
	# Linhas: valor vermelho | rótulo | valor azul, no miolo entre os retratos.
	var rows: Array = d.get("rows", [])
	var mx0 := r.position.x + pw * 0.25
	var mx1 := r.end.x - pw * 0.25
	var mwid := mx1 - mx0
	for j in rows.size():
		var row: Array = rows[j]
		var ry := r.position.y + head + u * 0.1 + rh * float(j)
		if j % 2 == 0:
			ci.draw_rect(Rect2(mx0, ry, mwid, rh), Color(1, 1, 1, 0.045 * a))
		var lb := I18n.t(String(row[0])).to_upper()
		var lfs := fit(mid(), lb, int(rh * 0.42), mwid * 0.36)
		ci.draw_string(mid(), Vector2(mx0, ry + rh * 0.5 + lfs * 0.36), lb, HORIZONTAL_ALIGNMENT_CENTER, mwid, lfs, Color(GREY.lightened(0.3), a))
		for i in 2:
			var v := String(row[1 + i])
			var vfs := fit(heavy(), v, int(rh * 0.5), mwid * 0.31)
			var vx := mx0 + u * 0.15 if i == 0 else mx1 - u * 0.15 - tw(heavy(), v, vfs)
			ci.draw_string(heavy(), Vector2(vx, ry + rh * 0.5 + vfs * 0.36), v, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color(1, 1, 1, a))


# --- Intervalo ----------------------------------------------------------------------------

## Números do round: `rows` = [[rótulo, texto A, texto B, valor A, valor B], ...] (os valores dizem
## quem lidera e enchem a barra).
static func round_stats(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, names: Array, rows: Array, round_no: int) -> void:
	if k <= 0.0 or rows.is_empty():
		return
	var a := clampf(k * 1.6, 0.0, 1.0)
	var head := u * 0.95
	var rh := u * 0.62
	var pw := minf(w - u * 0.5, u * 11.0)
	var ph := head + rh * float(rows.size()) + u * 0.2
	var x0 := (w - pw) * 0.5 + (1.0 - k) * u * 1.5
	var y0 := maxf(u * 0.3, (h - ph) * 0.42)
	ci.draw_rect(Rect2(x0, y0, pw, ph), Color(BLACK, 0.95 * a))
	ci.draw_rect(Rect2(x0, y0, pw, maxf(2.0, u * 0.07)), Color(RED, a))
	ci.draw_rect(Rect2(x0, y0 + head, u * 0.1, ph - head), Color(corner(0), a))
	ci.draw_rect(Rect2(x0 + pw - u * 0.1, y0 + head, u * 0.1, ph - head), Color(corner(1), a))
	var title := I18n.t("NÚMEROS DO ROUND %d") % round_no
	var tfs := fit(heavy(), title, int(u * 0.4), pw * 0.4)
	var mw := 0.0
	if mark != null:
		mw = minf(u * 0.3 * OrgMarks.aspect(mark), u * 1.1)
	var bw := mw + u * 0.15 + tw(heavy(), title, tfs)
	var cx := x0 + pw * 0.5
	if mark != null:
		var mh := mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(cx - bw * 0.5, y0 + (head - mh) * 0.5, mw, mh), false, Color(1, 1, 1, a))
	ci.draw_string(heavy(), Vector2(cx - bw * 0.5 + mw + u * 0.15, y0 + head * 0.5 + tfs * 0.36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(1, 1, 1, a))
	for i in 2:
		var nm := String(names[i])
		var nfs := fit(heavy(), nm, int(u * 0.4), pw * 0.27)
		var nx := x0 + u * 0.35 if i == 0 else x0 + pw - u * 0.35 - tw(heavy(), nm, nfs)
		ci.draw_string(heavy(), Vector2(nx, y0 + head * 0.5 + nfs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(corner(i).lightened(0.45), a))
	for j in rows.size():
		var row: Array = rows[j]
		var ry := y0 + head + rh * float(j)
		if j % 2 == 0:
			ci.draw_rect(Rect2(x0 + u * 0.1, ry, pw - u * 0.2, rh), Color(1, 1, 1, 0.04 * a))
		var lb := I18n.t(String(row[0]))
		var lfs := fit(mid(), lb, int(rh * 0.42), pw * 0.42)
		ci.draw_string(mid(), Vector2(x0, ry + rh * 0.5 + lfs * 0.36), lb, HORIZONTAL_ALIGNMENT_CENTER, pw, lfs, Color(GREY.lightened(0.35), a))
		var va := float(row[3])
		var vb := float(row[4])
		for i in 2:
			var t := String(row[1 + i])
			var lead := (va > vb) if i == 0 else (vb > va)
			var vfs := int(rh * 0.56)
			var box := tw(num(), t, vfs) + u * 0.3
			var bx := x0 + u * 0.3 if i == 0 else x0 + pw - u * 0.3 - box
			if lead:
				ci.draw_rect(Rect2(bx, ry + rh * 0.12, box, rh * 0.76), Color(corner(i), 0.9 * a))
			ci.draw_string(num(), Vector2(bx + u * 0.15, ry + rh * 0.5 + vfs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs,
				Color(1, 1, 1, a) if lead else Color(0.82, 0.82, 0.86, a))


# --- Decisão e resultado ------------------------------------------------------------------

## Cartões oficiais: [[juiz, nota A, nota B], ...]; `shown` quantos o locutor já leu.
static func scorecards(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, names: Array, cards: Array, shown: int) -> void:
	if k <= 0.0 or cards.is_empty():
		return
	var a := clampf(k * 1.6, 0.0, 1.0)
	var head := u * 0.85
	var rh := u * 0.7
	var pw := minf(w - u * 0.5, u * 9.6)
	var ph := head + rh * float(cards.size())
	var x0 := u * 0.3 - (1.0 - k) * u * 2.0
	var y0 := h - ph - u * 0.4
	ci.draw_rect(Rect2(x0, y0, pw, ph), Color(BLACK, 0.95 * a))
	ci.draw_rect(Rect2(x0, y0, u * 0.12, ph), Color(RED, a))
	var title := I18n.t("CARTÕES OFICIAIS")
	var mw := 0.0
	if mark != null:
		mw = minf(u * 0.3 * OrgMarks.aspect(mark), u * 1.1)
		var mh := mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(x0 + u * 0.4, y0 + (head - mh) * 0.5, mw, mh), false, Color(1, 1, 1, a))
	var tx := x0 + u * 0.4 + (mw + u * 0.18 if mw > 0.0 else 0.0)
	var col_b := x0 + pw - u * 0.75
	var col_a := col_b - u * 1.6
	ci.draw_string(heavy(), Vector2(tx, y0 + head * 0.5 + u * 0.14), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fit(heavy(), title, int(u * 0.4), col_a - u * 0.8 - tx), Color(1, 1, 1, a))
	for i in 2:
		var nm := String(names[i]).substr(0, 10)
		var cx := col_a if i == 0 else col_b
		var nfs := fit(mid(), nm, int(u * 0.28), u * 1.5)
		ci.draw_rect(Rect2(cx - u * 0.72, y0 + head - u * 0.08, u * 1.44, u * 0.06), Color(corner(i), a))
		ci.draw_string(mid(), Vector2(cx - tw(mid(), nm, nfs) * 0.5, y0 + head * 0.5 + u * 0.12), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(0.9, 0.9, 0.93, a))
	for j in cards.size():
		var c: Array = cards[j]
		var ry := y0 + head + rh * float(j)
		ci.draw_rect(Rect2(x0 + u * 0.12, ry, pw - u * 0.12, rh), Color(COAL if j % 2 == 0 else COAL2, 0.9 * a))
		var jn := String(c[0]).to_upper()
		mid_text(ci, mid(), x0 + u * 0.4, ry, rh, jn, fit(mid(), jn, int(rh * 0.42), col_a - u * 1.0 - x0), Color(0.85, 0.85, 0.89, a))
		if j >= shown:
			continue
		var sa := int(c[1])
		var sb := int(c[2])
		for i in 2:
			var v := str(sa if i == 0 else sb)
			var wins := (sa > sb and i == 0) or (sb > sa and i == 1)
			var cx := col_a if i == 0 else col_b
			var fs := int(rh * 0.62)
			if wins:
				ci.draw_rect(Rect2(cx - u * 0.5, ry + rh * 0.12, u * 1.0, rh * 0.76), Color(corner(i), 0.95 * a))
			ci.draw_string(num(), Vector2(cx - tw(num(), v, fs) * 0.5, ry + rh * 0.5 + fs * 0.36), v, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1, 1, 1, a) if wins else Color(0.7, 0.7, 0.74, a))


## Resultado oficial. `d`: {"side", "name", "method", "when", "caption", "nat", "rank"}.
static func result(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, d: Dictionary, painter: FlagView) -> void:
	if k <= 0.0 or d.is_empty():
		return
	var side := int(d.get("side", -1))
	var open := smoothstep(0.0, 0.55, k)
	var ta := smoothstep(0.4, 1.0, k)
	var pw := minf(w * 0.61, u * 9.83)
	var x0 := w - pw - u * 0.3 if d.get("align_right", false) else u * 0.3
	var th := u * 0.5
	var nh := u * 1.1
	var lh := u * 0.6
	var y0 := h - u * 0.4 - th - nh - lh
	var cur := pw * open
	var cc := corner(side) if side >= 0 else Color(0.45, 0.45, 0.48)
	var cap := String(d.get("caption", ""))
	var tag := I18n.t("VENCEDOR") if side >= 0 else I18n.t("EMPATE")
	if cap != "":
		tag = "%s  ·  %s" % [tag, I18n.t(cap).trim_suffix("!")]
	var gold := cap != ""
	var tfs := fit(heavy(), tag, int(th * 0.62), pw - th * 0.9)
	var tabw := minf(tw(heavy(), tag, tfs) + th * 0.9, cur)
	ci.draw_rect(Rect2(x0, y0, tabw, th), Color(GOLD if gold else RED, 0.97))
	ci.draw_string(heavy(), Vector2(x0 + th * 0.4, y0 + th * 0.5 + tfs * 0.36), tag, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, tabw - th * 0.5), tfs,
		Color(0.05, 0.05, 0.05, ta) if gold else Color(1, 1, 1, ta))
	ci.draw_rect(Rect2(x0, y0 + th, cur, nh), Color(BLACK, 0.96))
	ci.draw_rect(Rect2(x0, y0 + th + nh, cur, lh), Color(COAL2, 0.96))
	ci.draw_rect(Rect2(x0, y0 + th, minf(cur, u * 0.14), nh + lh), cc)
	if ta <= 0.0:
		return
	var tx := x0 + u * 0.45
	var rw := rank_chip(ci, tx, y0 + th + nh * 0.22, nh * 0.56, String(d.get("rank", "")), ta)
	if rw > 0.0:
		tx += rw + u * 0.22
	var mw := 0.0
	if mark != null:
		mw = minf(u * 0.34 * OrgMarks.aspect(mark), u * 1.3)
		var mh := mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(x0 + pw - mw - u * 0.35, y0 + th + (nh - mh) * 0.5, mw, mh), false, Color(1, 1, 1, ta * 0.9))
	var nm := String(d.get("name", "")).to_upper()
	mid_text(ci, heavy(), tx, y0 + th, nh, nm, fit(heavy(), nm, int(nh * 0.7), x0 + pw - tx - mw - u * 0.6), Color(1, 1, 1, ta))
	var lx := x0 + u * 0.45
	var nat := String(d.get("nat", ""))
	if nat != "" and painter != null:
		var fh := lh * 0.5
		flag(ci, painter, nat, Rect2(lx, y0 + th + nh + (lh - fh) * 0.5, fh * 1.5, fh), ta)
		lx += fh * 1.5 + u * 0.18
	var how := String(d.get("method", "")).to_upper()
	var when := String(d.get("when", "")).to_upper()
	var l3 := how if when == "" else "%s  ·  %s" % [how, when]
	mid_text(ci, mid(), lx, y0 + th + nh, lh, l3, fit(mid(), l3, int(lh * 0.56), x0 + pw - lx - u * 0.3), Color(0.9, 0.9, 0.93, ta))


## Placa da entrevista no octógono: quem fala, ainda suado, logo depois do resultado.
static func interview(ci: CanvasItem, w: float, h: float, u: float, k: float, mark: Texture2D, name: String, side: int) -> void:
	if k <= 0.0:
		return
	var open := smoothstep(0.0, 0.6, k)
	var ta := smoothstep(0.45, 1.0, k)
	var pw := minf(w - u * 0.6, u * 8.0)
	var x0 := u * 0.3
	var th := u * 0.46
	var nh := u * 0.9
	var y0 := h - u * 0.4 - th - nh
	var cur := pw * open
	var tag := I18n.t("ENTREVISTA NO OCTÓGONO")
	var tfs := int(th * 0.62)
	var tabw := minf(tw(heavy(), tag, tfs) + th * 0.9, cur)
	ci.draw_rect(Rect2(x0, y0, tabw, th), Color(RED, 0.96))
	ci.draw_string(heavy(), Vector2(x0 + th * 0.4, y0 + th * 0.5 + tfs * 0.36), tag, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, tabw - th * 0.5), tfs, Color(1, 1, 1, ta))
	ci.draw_rect(Rect2(x0, y0 + th, cur, nh), Color(BLACK, 0.95))
	ci.draw_rect(Rect2(x0, y0 + th, minf(cur, u * 0.12), nh), corner(side) if side >= 0 else GREY)
	if ta <= 0.0:
		return
	var mw := 0.0
	if mark != null:
		mw = minf(u * 0.3 * OrgMarks.aspect(mark), u * 1.1)
		var mh := mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(x0 + pw - mw - u * 0.3, y0 + th + (nh - mh) * 0.5, mw, mh), false, Color(1, 1, 1, ta * 0.9))
	var nm := name.to_upper()
	mid_text(ci, heavy(), x0 + u * 0.42, y0 + th, nh, nm, fit(heavy(), nm, int(nh * 0.62), pw - mw - u * 1.1), Color(1, 1, 1, ta))
