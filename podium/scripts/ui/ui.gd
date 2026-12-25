class_name Ui
extends RefCounted
## Peças das telas de menu, desenhadas no Hud. Margem M nos quatro lados; o texto manda, a placa clara marca a escolha.
## Tudo se mede por h.W e h.H, para valer de 4:3 a ultralargo e com a interface a 130%.

const M := 72.0
const INK := Brand.INK
const CHALK := Brand.CHALK


## Entrada de um elemento da tela: ajusta a opacidade e devolve quanto ele ainda está deslocado para a esquerda.
static func enter(h: Hud, t: float, i := 0) -> float:
	if Hud.calm:
		h.al = 1.0
		return 0.0
	var u := Hud.ease_out(clampf((t - 0.035 * i) / 0.32, 0.0, 1.0))
	h.al = u
	return -34.0 * (1.0 - u)


## Sombra que cobre o lado do menu e some para o lado dos atletas.
static func veil(h: Hud, w: float, a := 0.94) -> void:
	h.draw_rect(Rect2(0, 0, w * 0.55, h.H), Color(INK, a))
	h.grad(Rect2(w * 0.55, 0, w * 0.75, h.H), Color(INK, a), Color(INK, 0))


static func shade(h: Hud, a := 0.86) -> void:
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(INK, a))


## Título da tela. Devolve onde o conteúdo começa.
static func head(h: Hud, a: String, b := "", ic := "", c := Brand.GOLD) -> float:
	var x := M
	if ic != "":
		h.icon(ic, Vector2(x + 25, 78), 50, c)
		x += 72
	h.text(Vector2(x, 78), a, 50, Hud.WHITE, "cartaz", -1, 0, h.W - x - M)
	if b != "":
		h.text(Vector2(M, 128), b, 23, Hud.DIM, "texto", -1, 0, h.W - 2 * M)
		return 168.0
	return 140.0


## Comandos no pé da tela, à esquerda, e a marca à direita.
static func foot(h: Hud, s: String) -> void:
	h.al = 1.0
	var y := h.H - 46.0
	h.grad(Rect2(0, h.H - 130, h.W, 130), Color(INK, 0), Color(INK, 0.92), true)
	h.hint_at(Vector2(M - 7, y), s, 21.0, Hud.DIM.lightened(0.2))
	h.art("marca_branca", Vector2(h.W - M - Brand.width("marca_branca", 30), y - 13), 30, Color(1, 1, 1, 0.55))


## Placa clara que desliza até o item escolhido. Desenhe antes dos textos.
static func pick(h: Hud, key: String, r: Rect2, curve := 18.0) -> void:
	var y := h.glide(key + "y", r.position.y, 22.0)
	var w := h.glide(key + "w", r.size.x, 22.0)
	var x := h.glide(key + "x", r.position.x, 22.0)
	h._box(Rect2(x, y, w, r.size.y), CHALK, 0, minf(curve * 1.5, r.size.y * 0.5), 0, 0)


## Linha de lista: fio embaixo quando solta, placa clara quando escolhida (use pick antes). Devolve a cor do texto.
static func row(h: Hud, r: Rect2, on: bool, id: String) -> Color:
	h.clickables.append([r, id])
	if not on:
		h.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(1, 1, 1, 0.13 * h.al))
	return INK if on else Hud.WHITE


## Botão de ação: contorno quando solto, placa clara quando escolhido.
static func button(h: Hud, r: Rect2, s: String, on: bool, id: String, sz := 26.0) -> void:
	h.clickables.append([r, id])
	if on:
		h._box(r, CHALK, 0, minf(24, r.size.y * 0.5), 0, 0)
	else:
		h.rect(r, Color(1, 1, 1, 0.08), 16)
	h.text(Vector2(r.position.x + 24, r.get_center().y + 1), s, sz, INK if on else Hud.WHITE, "destaque", -1, 0, r.size.x - 44)


## Barra de rolagem: um traço à direita da lista.
static func scroll(h: Hud, x: float, y: float, hh: float, from: int, per: int, n: int) -> void:
	if n <= per:
		return
	h.draw_rect(Rect2(x, y, 3, hh), Color(1, 1, 1, 0.12))
	var k := hh * per / n
	h.draw_rect(Rect2(x, y + (hh - k) * from / maxf(1, n - per), 3, k), Hud.CHALK)


## Abas: textos lado a lado com um fio embaixo da escolhida.
static func tabs(h: Hud, p: Vector2, names: Array, cur: int, sz := 26.0) -> void:
	var x := p.x
	for i in names.size():
		var w := h.text_w(names[i], sz, "destaque")
		h.clickables.append([Rect2(x - 8, p.y - 22, w + 16, 50), "aba%d" % i])
		h.text(Vector2(x, p.y), names[i], sz, Hud.WHITE if i == cur else Hud.DIM, "destaque", -1)
		if i == cur:
			h.draw_rect(Rect2(h.glide("abax", x), p.y + 22, h.glide("abaw", w), 4), Hud.GOLD)
		x += w + 40


## Passagem de tela: três faixas escuras com a borda na cor das raias. u vai de 0 a 1 cobrindo; negativo, descobrindo.
static func wipe(h: Hud, u: float) -> void:
	h.al = 1.0
	if Hud.calm:
		h.draw_rect(Rect2(0, 0, h.W, h.H), Color(INK, clampf(absf(u), 0, 1)))
		return
	var hh := h.H / 3.0
	for k in 3:
		var y := k * hh
		if u >= 0.0:
			var x := h.W * clampf(u * 1.5 - 0.25 * k, 0.0, 1.0)
			h.draw_rect(Rect2(0, y, x, hh + 1), INK)
			if x < h.W:
				h.draw_rect(Rect2(x, y, 14, hh + 1), Brand.LANES[k])
		else:
			var x := h.W * clampf((1.0 + u) * 1.5 - 0.25 * k, 0.0, 1.0)
			h.draw_rect(Rect2(x, y, h.W - x, hh + 1), INK)
			if x > 0.0:
				h.draw_rect(Rect2(x - 14, y, 14, hh + 1), Brand.LANES[k])


## Símbolo desenhado raia por raia: u de 0 a 1.
static func draw_mark(h: Hud, p: Vector2, hh: float, u: float) -> void:
	var k := hh / 150.0
	for i in 3:
		var v := Hud.ease_out(clampf((u - 0.16 * i) / 0.68, 0.0, 1.0))
		var pts := Brand.cut(Brand.lane(i), 0.0, v)
		if pts.size() < 2:
			continue
		for j in pts.size():
			pts[j] = p + pts[j] * k
		h.draw_polyline(pts, Color(Brand.LANES[i], h.al), 14.0 * k, true)
