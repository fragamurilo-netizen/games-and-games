class_name TvGfx
extends RefCounted
## Gráficos de TV da noite (1.62.0), no pacote de cada organização (OrgLook), como as
## transmissões de verdade fazem:
## - `bumper`: na apresentação, a faixa que diz que luta é (luta principal, card principal,
##   preliminares), a categoria, os rounds e se vale cinturão;
## - `round_stats`: no intervalo, os números do round lado a lado com as barras (golpes
##   significativos, precisão, cabeça/corpo/pernas, quedas, knockdowns);
## - `scorecards`: na decisão, os três juízes com a nota de cada um, um por vez;
## - `result`: o resultado oficial (vencedor, como acabou, round e tempo).
## Tudo é desenho direto no CanvasItem do palco; nada aqui gasta RNG nem guarda estado.

const RED := Color("#C8102E")
const BLUE := Color("#1F5FD6")


static func _corner(i: int) -> Color:
	return UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


static func _fit(font: Font, text: String, fs: int, maxw: float) -> int:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw <= maxw or tw <= 0.0:
		return fs
	return maxi(7, int(floor(float(fs) * maxw / tw)))


static func _text(ci: CanvasItem, font: Font, at: Vector2, t: String, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	ci.draw_string(font, at, t, align, width, fs, col)


## Painel da casa: o corpo no corte da organização, a textura bem apagada, o filete em cima.
static func panel(ci: CanvasItem, r: Rect2, look: Dictionary, a: float, flip: bool = false, stripe: bool = true) -> void:
	var cut := String(look.get("cut", "inclinada"))
	var dep := minf(r.size.y, 36.0)
	var pts := OrgLook.plate_points(r, cut, flip, dep)
	var pc: Color = look.get("panel", Color(0.03, 0.03, 0.04))
	ci.draw_colored_polygon(OrgLook.plate_points(Rect2(r.position + Vector2(dep * 0.08, dep * 0.1), r.size), cut, flip, dep), Color(0, 0, 0, 0.35 * a))
	ci.draw_colored_polygon(pts, Color(pc, 0.95 * a))
	if stripe:
		var sc: Color = look.get("stripe", RED)
		var top := Rect2(r.position, Vector2(r.size.x, maxf(2.0, r.size.y * 0.045)))
		ci.draw_colored_polygon(OrgLook.plate_points(top, "reta"), Color(sc, a))


## A marca da casa com altura `mh` encostada em `at` (canto de cima à esquerda). Devolve a largura.
static func mark_at(ci: CanvasItem, tex: Texture2D, at: Vector2, mh: float, a: float, max_w: float = INF) -> float:
	if tex == null:
		return 0.0
	var mw := minf(mh * OrgMarks.aspect(tex), max_w)
	var h2 := mw / OrgMarks.aspect(tex)
	ci.draw_texture_rect(tex, Rect2(at + Vector2(0, (mh - h2) * 0.5), Vector2(mw, h2)), false, Color(1, 1, 1, a))
	return mw


# --- Apresentação ------------------------------------------------------------------------

## A faixa da luta na apresentação. `d`: {"slot", "div", "rounds", "title", "event"}.
## `k`: 0 fora, 1 no lugar (entra subindo do pé do quadro).
static func bumper(ci: CanvasItem, w: float, h: float, u: float, k: float, look: Dictionary, mark: Texture2D, d: Dictionary) -> void:
	if k <= 0.0 or d.is_empty():
		return
	var a := clampf(k * 1.5, 0.0, 1.0)
	var font := OrgLook.title_font(look)
	var small := BrandLogo.font(700.0, 92.0)
	var pw := minf(w - u * 0.6, u * 12.0)
	var ph := u * 2.15
	var x0 := (w - pw) * 0.5
	var y0 := h - ph - u * 0.5 + (1.0 - k) * (ph + u)
	var r := Rect2(x0, y0, pw, ph)
	panel(ci, r, look, a)
	var tex_w := 0.0
	if mark != null:
		tex_w = mark_at(ci, mark, Vector2(x0 + u * 0.45, y0 + ph * 0.5 - u * 0.5), u * 1.0, a, u * 1.7)
	var tx := x0 + u * 0.45 + (tex_w + u * 0.35 if tex_w > 0.0 else 0.0)
	var maxw := pw - (tx - x0) - u * 0.5
	var acc: Color = look.get("accent", UIColors.GOLD)
	var top := String(d.get("event", "")).to_upper()
	var slot := I18n.t(String(d.get("slot", ""))).to_upper()
	var line1 := slot if top == "" else "%s  ·  %s" % [top, slot]
	_text(ci, small, Vector2(tx, y0 + u * 0.62), line1, _fit(small, line1, int(u * 0.34), maxw), Color(acc, a))
	var main := I18n.t(String(d.get("div", ""))).to_upper()
	if bool(d.get("title", false)):
		main = "%s  ·  %s" % [I18n.t("DISPUTA DE CINTURÃO"), main]
	_text(ci, font, Vector2(tx, y0 + u * 1.32), main, _fit(font, main, int(u * 0.62), maxw), Color(1, 1, 1, a))
	var rounds := I18n.t("%d ROUNDS DE 5 MINUTOS") % int(d.get("rounds", 3))
	var ch := String(look.get("channel", ""))
	var l3 := rounds if ch == "" else "%s  ·  %s" % [rounds, ch.to_upper()]
	_text(ci, small, Vector2(tx, y0 + u * 1.82), l3, _fit(small, l3, int(u * 0.3), maxw), Color(0.82, 0.83, 0.86, a))


# --- Intervalo --------------------------------------------------------------------------

## Os números do round que acabou, lado a lado. `st`: [{"g", "a", "q", "qa", "kd", "h", "c", "p"}] x2.
static func round_stats(ci: CanvasItem, w: float, h: float, u: float, k: float, look: Dictionary, mark: Texture2D, names: Array, st: Array, round_no: int) -> void:
	if k <= 0.0 or st.size() < 2 or names.size() < 2:
		return
	var a := clampf(k * 1.6, 0.0, 1.0)
	var font := OrgLook.title_font(look)
	var small := BrandLogo.font(640.0, 92.0)
	var num_font := BrandLogo.font(860.0, 96.0)
	var rows := [
		["GOLPES SIGNIFICATIVOS", int(st[0].get("g", 0)), int(st[1].get("g", 0)), ""],
		["PRECISÃO", _pct(st[0]), _pct(st[1]), "%"],
		["NA CABEÇA", int(st[0].get("h", 0)), int(st[1].get("h", 0)), ""],
		["NO CORPO", int(st[0].get("c", 0)), int(st[1].get("c", 0)), ""],
		["NAS PERNAS", int(st[0].get("p", 0)), int(st[1].get("p", 0)), ""],
		["QUEDAS", int(st[0].get("q", 0)), int(st[1].get("q", 0)), ""],
		["KNOCKDOWNS", int(st[0].get("kd", 0)), int(st[1].get("kd", 0)), ""],
	]
	var head := u * 0.95
	var rh := u * 0.6
	var pw := minf(w - u * 0.5, u * 11.2)
	var ph := head + rh * float(rows.size()) + u * 0.3
	var x0 := (w - pw) * 0.5
	var y0 := maxf(u * 0.3, (h - ph) * 0.46) + (1.0 - k) * u * 1.2
	var r := Rect2(x0, y0, pw, ph)
	panel(ci, r, look, a, false)
	ci.draw_rect(Rect2(x0, y0, u * 0.1, ph), Color(_corner(0), a))
	ci.draw_rect(Rect2(x0 + pw - u * 0.1, y0, u * 0.1, ph), Color(_corner(1), a))
	# Cabeçalho: a marca, "ROUND N" no meio, os dois nomes nas pontas.
	var title := I18n.t("ROUND %d") % round_no
	var tfs := _fit(font, title, int(u * 0.5), pw * 0.3)
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
	var mw := 0.0
	if mark != null:
		mw = u * 0.42 * OrgMarks.aspect(mark)
	var cx := w * 0.5
	var bx := cx - (mw + (u * 0.15 if mw > 0.0 else 0.0) + tw) * 0.5
	if mark != null:
		mark_at(ci, mark, Vector2(bx, y0 + head * 0.5 - u * 0.21 + u * 0.03), u * 0.42, a)
	_text(ci, font, Vector2(bx + mw + (u * 0.15 if mw > 0.0 else 0.0), y0 + head * 0.5 + tfs * 0.42), title, tfs, Color(1, 1, 1, a))
	for i in 2:
		var nm := String(names[i])
		var nfs := _fit(font, nm, int(u * 0.44), pw * 0.3)
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		var nx := x0 + u * 0.35 if i == 0 else x0 + pw - u * 0.35 - nw
		_text(ci, font, Vector2(nx, y0 + head * 0.5 + nfs * 0.42), nm, nfs, Color(1, 1, 1, a))
	ci.draw_rect(Rect2(x0 + u * 0.25, y0 + head - 1.0, pw - u * 0.5, 1.0), Color(1, 1, 1, 0.16 * a))
	for ri in rows.size():
		var row: Array = rows[ri]
		var ry := y0 + head + rh * float(ri)
		var va := float(row[1])
		var vb := float(row[2])
		var tot := maxf(1.0, va + vb)
		if String(row[3]) == "%":
			tot = 100.0
		# Barras crescendo do meio para fora, na cor de cada canto.
		var half := pw * 0.5 - u * 1.6
		var bh := rh * 0.18
		var by := ry + rh * 0.72
		ci.draw_rect(Rect2(cx - half, by, half * 2.0, bh), Color(1, 1, 1, 0.07 * a))
		var la := half * clampf(va / tot, 0.0, 1.0)
		var lb := half * clampf(vb / tot, 0.0, 1.0)
		ci.draw_rect(Rect2(cx - la, by, la, bh), Color(_corner(0).lightened(0.1), 0.95 * a))
		ci.draw_rect(Rect2(cx, by, lb, bh), Color(_corner(1).lightened(0.15), 0.95 * a))
		var lb_t := I18n.t(String(row[0]))
		var lfs := _fit(small, lb_t, int(u * 0.26), pw * 0.5)
		_text(ci, small, Vector2(x0, ry + rh * 0.52), lb_t, lfs, Color(0.7, 0.71, 0.75, a), HORIZONTAL_ALIGNMENT_CENTER, pw)
		var suf := String(row[3])
		var vfs := int(u * 0.42)
		var ta := "%d%s" % [int(va), suf]
		var tb := "%d%s" % [int(vb), suf]
		var lead_a := va > vb
		var lead_b := vb > va
		_text(ci, num_font, Vector2(x0 + u * 0.4, ry + rh * 0.62), ta, vfs, Color(1, 1, 1, a) if lead_a else Color(0.78, 0.79, 0.82, a))
		var tbw := num_font.get_string_size(tb, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x
		_text(ci, num_font, Vector2(x0 + pw - u * 0.4 - tbw, ry + rh * 0.62), tb, vfs, Color(1, 1, 1, a) if lead_b else Color(0.78, 0.79, 0.82, a))


static func _pct(d: Dictionary) -> int:
	var att := int(d.get("a", 0))
	if att <= 0:
		return 0
	return int(round(100.0 * float(d.get("g", 0)) / float(att)))


# --- Decisão ----------------------------------------------------------------------------

## Os três juízes: [[nome, nota A, nota B], ...]; `shown` quantos já foram lidos (0 a 3).
static func scorecards(ci: CanvasItem, w: float, h: float, u: float, k: float, look: Dictionary, mark: Texture2D, names: Array, cards: Array, shown: int) -> void:
	if k <= 0.0 or cards.is_empty():
		return
	var a := clampf(k * 1.6, 0.0, 1.0)
	var font := OrgLook.title_font(look)
	var small := BrandLogo.font(660.0, 92.0)
	var num_font := BrandLogo.font(880.0, 96.0)
	var head := u * 0.9
	var rh := u * 0.72
	var pw := minf(w - u * 0.5, u * 10.4)
	var ph := head + rh * float(cards.size()) + u * 0.25
	var x0 := (w - pw) * 0.5
	var y0 := h - ph - u * 0.45 + (1.0 - k) * (ph + u)
	panel(ci, Rect2(x0, y0, pw, ph), look, a)
	var title := I18n.t("CARTÕES DOS JUÍZES")
	var mw := 0.0
	if mark != null:
		mw = mark_at(ci, mark, Vector2(x0 + u * 0.35, y0 + head * 0.5 - u * 0.2 + u * 0.03), u * 0.4, a)
	var tx := x0 + u * 0.35 + (mw + u * 0.2 if mw > 0.0 else 0.0)
	_text(ci, font, Vector2(tx, y0 + head * 0.5 + u * 0.2), title, _fit(font, title, int(u * 0.46), pw * 0.5), Color(1, 1, 1, a))
	# Os dois sobrenomes à direita, com a cor do canto, em colunas.
	var col_b := x0 + pw - u * 0.5
	var col_a := col_b - u * 1.9
	for i in 2:
		var nm := String(names[i]).substr(0, 9)
		var cx := col_a if i == 0 else col_b
		var nfs := _fit(small, nm, int(u * 0.28), u * 1.8)
		var nw := small.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		_text(ci, small, Vector2(cx - nw * 0.5, y0 + head * 0.5 + u * 0.12), nm, nfs, Color(_corner(i).lightened(0.4), a))
	for j in cards.size():
		var c: Array = cards[j]
		var ry := y0 + head + rh * float(j)
		if j % 2 == 0:
			ci.draw_rect(Rect2(x0 + u * 0.15, ry, pw - u * 0.3, rh), Color(1, 1, 1, 0.04 * a))
		var jn := String(c[0])
		_text(ci, small, Vector2(x0 + u * 0.4, ry + rh * 0.62), jn, _fit(small, jn, int(u * 0.34), pw * 0.45), Color(0.86, 0.87, 0.9, a))
		if j >= shown:
			continue
		var sa := int(c[1])
		var sb := int(c[2])
		for i in 2:
			var v := sa if i == 0 else sb
			var wins := (sa > sb and i == 0) or (sb > sa and i == 1)
			var cx := col_a if i == 0 else col_b
			var t := str(v)
			var fs := int(u * 0.5)
			var tw := num_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if wins:
				ci.draw_rect(Rect2(cx - u * 0.55, ry + rh * 0.14, u * 1.1, rh * 0.72), Color(_corner(i), 0.9 * a))
			_text(ci, num_font, Vector2(cx - tw * 0.5, ry + rh * 0.66), t, fs, Color(1, 1, 1, a) if wins else Color(0.75, 0.76, 0.8, a))


# --- Resultado oficial ----------------------------------------------------------------------

## A placa do resultado. `d`: {"side", "name", "nick", "method", "when", "caption"}.
static func result(ci: CanvasItem, w: float, h: float, u: float, k: float, look: Dictionary, mark: Texture2D, d: Dictionary) -> void:
	if k <= 0.0 or d.is_empty():
		return
	var a := clampf(k * 1.5, 0.0, 1.0)
	var font := OrgLook.title_font(look)
	var small := BrandLogo.font(700.0, 92.0)
	var side := int(d.get("side", -1))
	# Placa lateral para manter o corpo e o cinturão livres no close da vitória.
	var right := bool(d.get("align_right", false))
	var pw := minf(w * 0.59, u * 9.28)
	var ph := u * 1.97
	var x0 := w - pw - u * 0.32 if right else u * 0.32
	var slide := (1.0 - k) * pw * (0.38 if right else -0.38)
	var y0 := h - ph - u * 0.29
	var r := Rect2(x0 + slide, y0, pw, ph)
	panel(ci, r, look, a, right, false)
	var cc := _corner(side) if side >= 0 else Color(0.5, 0.5, 0.52)
	ci.draw_rect(Rect2(r.position.x, y0, pw, u * 0.075), Color(cc, a))
	# Etiqueta "VENCEDOR" no canto de cima, com a cor da casa.
	var acc: Color = look.get("accent", UIColors.GOLD)
	var tag := I18n.t("VENCEDOR") if side >= 0 else I18n.t("EMPATE")
	var cap := String(d.get("caption", ""))
	if cap != "":
		tag = I18n.t(cap).trim_suffix("!")
		acc = Color("#FFD273")
		ci.draw_rect(Rect2(r.position.x, y0, pw * 0.38, u * 0.075), Color(acc, a))
	var tx := r.position.x + u * 0.42
	var mw := 0.0
	if mark != null:
		mw = minf(u * 0.42 * OrgMarks.aspect(mark), 1.14 * u)
		mark_at(ci, mark, Vector2(r.end.x - u * 0.35 - mw, y0 + u * 0.25), u * 0.42, a, mw)
	var maxw := pw - u * 0.96 - mw
	_text(ci, small, Vector2(tx, y0 + u * 0.55), tag, _fit(small, tag, int(u * 0.32), maxw), Color(acc, a))
	var nm := String(d.get("name", "")).to_upper()
	_text(ci, font, Vector2(tx, y0 + u * 1.22), nm, _fit(font, nm, int(u * 0.67), pw - u), Color(1, 1, 1, a))
	var how := String(d.get("method", ""))
	var when := String(d.get("when", ""))
	var l3 := how if when == "" else "%s  ·  %s" % [how, when]
	_text(ci, small, Vector2(tx, y0 + u * 1.69), l3, _fit(small, l3, int(u * 0.35), pw - u), Color(0.85, 0.86, 0.89, a))


## Placa da entrevista no octógono (1.73), para as casas sem o pacote do UFC: embaixo, à esquerda,
## a etiqueta na cor da casa, o nome de quem está com o microfone e uma linha sobre ele.
static func interview(ci: CanvasItem, w: float, h: float, u: float, k: float, look: Dictionary, mark: Texture2D, tag: String, name: String, side: int,
		sub: String) -> void:
	if k <= 0.0 or name == "":
		return
	var a := clampf(k * 1.5, 0.0, 1.0)
	var font := OrgLook.title_font(look)
	var small := BrandLogo.font(700.0, 92.0)
	var pw := minf(w - u * 0.6, u * 8.8)
	var ph := u * 1.95
	var y0 := h - ph - u * 0.4
	var slide := (1.0 - k) * (pw * 0.4)
	var r := Rect2(u * 0.3 - slide, y0, pw, ph)
	panel(ci, r, look, a)
	var cc := _corner(side) if side >= 0 else Color(0.5, 0.5, 0.52)
	ci.draw_rect(Rect2(r.position.x, y0, u * 0.16, ph), Color(cc, a))
	var acc: Color = look.get("accent", UIColors.GOLD)
	var tx := r.position.x + u * 0.5
	var mw := 0.0
	if mark != null:
		mw = mark_at(ci, mark, Vector2(r.end.x - u * 0.4 - u * 0.42 * OrgMarks.aspect(mark), y0 + u * 0.26), u * 0.42, a)
	var maxw := pw - u * 1.1 - mw
	tag = I18n.t(tag)
	_text(ci, small, Vector2(tx, y0 + u * 0.55), tag, _fit(small, tag, int(u * 0.3), maxw), Color(acc, a))
	var nm := name.to_upper()
	_text(ci, font, Vector2(tx, y0 + u * 1.22), nm, _fit(font, nm, int(u * 0.62), maxw), Color(1, 1, 1, a))
	if sub != "":
		_text(ci, small, Vector2(tx, y0 + u * 1.7), sub, _fit(small, sub, int(u * 0.3), pw - u * 1.0), Color(0.85, 0.86, 0.89, a))
