class_name PlacarTV
## Grafismo de transmissão do basquete e do futebol: placar da emissora, ficha de quem está com a bola, medidor do arremesso
## e do chute ao lado do atleta. Segue as peças do Hud (placa escura, ouro para o que acabou de mudar) e as cores de cada país.

const FUNDO := Color("#0d1116")


## Cores dos dois times para as placas: a segunda troca quando as duas ficam parecidas.
static func cores(a: Dictionary, b: Dictionary) -> Array:
	var ca := Person.col(str(a["pais"]), 0)
	var cb := Person.col(str(b["pais"]), 0)
	if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) < 0.45:
		cb = Person.col(str(b["pais"]), 1)
	return [ca, cb]


## As cores da camisa que cada time está usando em quadra. Só recorre às cores do país se elas não derem para distinguir.
static func camisas(a: Dictionary, b: Dictionary, times: Array) -> Array:
	var o: Array = []
	for s in 2:
		var gente: Array = times[s] if s < times.size() else []
		var cor: Variant = null
		if not gente.is_empty():
			var m: Mover = gente[gente.size() - 1]      # o último nunca é o goleiro
			cor = _dominante(m.a.kit)
		if not cor is Color:
			return cores(a, b)
		o.append(cor)
	if absf(o[0].r - o[1].r) + absf(o[0].g - o[1].g) + absf(o[0].b - o[1].b) < 0.30:
		return cores(a, b)
	return o


## A cor que mais aparece no uniforme visto de longe: camisa (com a estampa), calção e meia.
static func _dominante(k: Dictionary) -> Variant:
	if not k.get("top_col") is Color:
		return null
	var peso := {}
	var soma := func(c: Variant, v: float) -> void:
		if c is Color:
			peso[c] = float(peso.get(c, 0.0)) + v
	var b: float = {5: 0.5, 6: 0.5, 7: 0.4, 9: 0.5}.get(int(k.get("top_pattern", 0)), 0.0)
	soma.call(k["top_col"], 1.0 - b)
	soma.call(k.get("top_col2"), b)
	soma.call(k.get("bot_col"), 0.55)
	soma.call(k.get("sock_col"), 0.25)
	var melhor: Color = k["top_col"]
	for c: Color in peso:
		if float(peso[c]) > float(peso[melhor]) + 0.001:
			melhor = c
	return melhor


static func letra(fundo: Color) -> Color:
	return Color("#0d1116") if fundo.get_luminance() > 0.5 else Color.WHITE


static func _curto(p: Dictionary) -> String:
	return str(p.get("time", p.get("sobrenome", "")))


## Placar do basquete, embaixo e no centro. d: a, b, pa, pb, periodo, relogio, posse (s, ou -1), dono (0, 1 ou -1), faltas, limite, fase.
static func basquete(h: Hud, d: Dictionary) -> void:
	var tw := 236.0                 # nome
	var sw := 74.0                  # pontos
	var mw := 208.0                 # tempo
	var alto := 56.0
	var y := h.H - 104.0
	var x0 := h.W * 0.5 - mw * 0.5 - sw - tw
	var cor: Array = d.get("cor", cores(d["a"], d["b"]))
	var lim := int(d["limite"])
	h.draw_rect(Rect2(x0 - 3, y - 3, (tw + sw) * 2 + mw + 6, alto + 6), Color(0, 0, 0, 0.42 * h.al))
	for s in 2:
		var p: Dictionary = d["a"] if s == 0 else d["b"]
		var c: Color = cor[s]
		var bx := x0 if s == 0 else x0 + tw + sw * 2 + mw
		var r := Rect2(bx, y, tw, alto)
		var fora := c.darkened(0.34)
		h.grad(r, fora if s == 0 else c, c if s == 0 else fora)
		h.draw_rect(Rect2(bx, y, tw, 2), Color(1, 1, 1, 0.22 * h.al))
		var lc := letra(c)
		h.flag(str(p["pais"]), Rect2(bx + (12 if s == 0 else tw - 54), y + 13, 42, 30))
		h.text(Vector2(bx + (64 if s == 0 else tw - 64), y + 29), _curto(p).to_upper(), 25, lc, "titulo", -1 if s == 0 else 1, 0, tw - 96)
		# quem tem a bola
		if int(d["dono"]) == s:
			var px := bx + (tw - 13 if s == 0 else 13.0)
			var k := -1.0 if s == 0 else 1.0
			h.draw_colored_polygon(PackedVector2Array([Vector2(px - 5 * k, y + 20), Vector2(px + 5 * k, y + 28), Vector2(px - 5 * k, y + 36)]), Color(lc, h.al))
		var v := str(d["pa"] if s == 0 else d["pb"])
		var novo := h.changed("tv%d" % s, v, 1.4)
		var sx := x0 + tw if s == 0 else x0 + tw + sw + mw
		h.draw_rect(Rect2(sx, y, sw, alto), Color(FUNDO.lerp(Hud.GOLD, novo), h.al))
		h.text(Vector2(sx + sw * 0.5, y + 29), v, 42.0 + 6.0 * novo, Color.WHITE.lerp(FUNDO, novo), "numero", 0, 0, sw - 8)
		# faltas do time em tracinhos; quando estouram, o rival está no bônus
		var f := int(d["faltas"][s])
		var lw := (tw - 20.0) / lim - 4.0
		for i in lim:
			var fx := bx + 10 + i * (lw + 4.0)
			h.draw_rect(Rect2(fx, y + alto + 8, lw, 4), Color(Hud.CORAL if f >= lim else Color.WHITE, (0.95 if i < f else 0.24) * h.al))
		if int(d["faltas"][1 - s]) >= lim:
			h.text(Vector2(sx + sw * 0.5, y + alto + 11), "BÔNUS", 15, Hud.GOLD, "texto_forte", 0, 4)
	var cx := h.W * 0.5
	var mx := cx - mw * 0.5
	h.draw_rect(Rect2(mx, y, mw, alto), Color(Hud.NAVY2, h.al))
	var posse := float(d["posse"])
	var pw := 58.0
	h.text(Vector2(mx + 34, y + 29), str(d["periodo"]), 22, Hud.DIM, "texto_forte", 0, 0, 56)
	h.text(Vector2(mx + 62 + (mw - pw - 62) * 0.5 - 2, y + 29), str(d["relogio"]), 30, Hud.WHITE, "numero", 0, 0, mw - pw - 62)
	var quente := posse >= 0.0 and posse < 5.0
	h.draw_rect(Rect2(mx + mw - pw, y, pw, alto), Color(Hud.CORAL if quente else FUNDO, h.al))
	if posse >= 0.0:
		h.text(Vector2(mx + mw - pw * 0.5, y + 29), "%d" % ceili(posse) if posse >= 5.0 else "%.1f" % posse, 30 if posse >= 5.0 else 26, Color.WHITE if quente else Hud.GOLD, "numero")
	var fase := str(d["fase"])
	if fase != "":
		var fw := h.text_w(fase, 16, "texto_forte") + 46
		h.draw_rect(Rect2(cx - fw * 0.5, y - 27, fw, 24), Color(FUNDO, 0.90 * h.al))
		h.art("simbolo", Vector2(cx - fw * 0.5 + 9, y - 24), 18)
		h.text(Vector2(cx + 11, y - 14.5), fase, 16, Hud.WHITE, "texto_forte")


## Placar do futebol, no canto de cima. d: a, b, pa, pb, relogio, fase, extra (texto do acréscimo).
static func futebol(h: Hud, d: Dictionary) -> void:
	var y := 40.0
	var alto := 46.0
	var x := 48.0
	var cor: Array = d.get("cor", cores(d["a"], d["b"]))
	h.draw_rect(Rect2(x - 2, y - 2, 454, alto + 4), Color(0, 0, 0, 0.35 * h.al))
	h.draw_rect(Rect2(x, y, 48, alto), Color(FUNDO, h.al))
	h.art("simbolo", Vector2(x + 11, y + 7), 32)
	h.draw_rect(Rect2(x + 48, y, 92, alto), Color(Hud.NAVY2, h.al))
	h.text(Vector2(x + 94, y + 24), str(d["relogio"]), 25, Hud.WHITE, "numero", 0, 0, 86)
	x += 140.0
	for s in 2:
		var p: Dictionary = d["a"] if s == 0 else d["b"]
		var bx := x if s == 0 else x + 204.0
		var c: Color = cor[s]
		h.draw_rect(Rect2(bx, y, 106, alto), Color(FUNDO, h.al))
		h.draw_rect(Rect2(bx if s == 0 else bx + 100, y, 6, alto), Color(c, h.al))
		h.flag(str(p["pais"]), Rect2(bx + (14 if s == 0 else 60), y + 12, 32, 22))
		h.text(Vector2(bx + (76 if s == 0 else 30), y + 24), str(p["pais"]), 24, Hud.WHITE, "titulo", 0, 0, 52)
	var gx := x + 106.0
	var ga := h.changed("tvga", str(d["pa"]), 2.0)
	var gb := h.changed("tvgb", str(d["pb"]), 2.0)
	h.draw_rect(Rect2(gx, y, 98, alto), Color(Hud.CHALK.lerp(Hud.GOLD, maxf(ga, gb)), h.al))
	h.text(Vector2(gx + 26, y + 24), str(d["pa"]), 32.0 + 5.0 * ga, FUNDO, "numero")
	h.text(Vector2(gx + 49, y + 23), "–", 24, FUNDO, "numero")
	h.text(Vector2(gx + 72, y + 24), str(d["pb"]), 32.0 + 5.0 * gb, FUNDO, "numero")
	var ex := str(d.get("extra", ""))
	if ex != "":
		h.draw_rect(Rect2(x + 316, y, 52, alto), Color(Hud.CORAL, h.al))
		h.text(Vector2(x + 342, y + 24), ex, 23, Hud.WHITE, "numero")
	var fase := str(d["fase"])
	if fase != "":
		var fw := h.text_w(fase, 16, "texto_forte") + 28
		h.draw_rect(Rect2(48, y + alto + 2, fw, 25), Color(FUNDO, 0.82 * h.al))
		h.text(Vector2(62, y + alto + 15), fase, 16, Hud.CHALK, "texto_forte", -1)


## Ficha do atleta na lateral de baixo: número na cor do time, sobrenome e fôlego. lado: -1 à esquerda, 1 à direita.
static func atleta(h: Hud, info: Dictionary, cor: Color, stam: float, nota := "", lado := -1) -> void:
	var nome := str(info.get("sobrenome", "")).to_upper()
	var w := clampf(h.text_w(nome, 25, "titulo") + 84.0, 210.0, 330.0)
	var x := 48.0 if lado < 0 else h.W - 48.0 - w
	var y := h.H - 92.0
	h.draw_rect(Rect2(x, y, w, 44), Color(FUNDO, 0.86 * h.al))
	h.draw_rect(Rect2(x, y, 50, 44), Color(cor, h.al))
	h.text(Vector2(x + 25, y + 23), str(info.get("num", "")), 27, letra(cor), "numero", 0, 0, 44)
	h.text(Vector2(x + 63, y + 23), nome, 25, Hud.WHITE, "titulo", -1, 0, w - 74)
	if stam >= 0.0:
		h.draw_rect(Rect2(x, y + 44, w, 6), Color(0, 0, 0, 0.6 * h.al))
		h.draw_rect(Rect2(x, y + 44, w * h.glide("tvst", stam, 9.0), 6), Color(Hud.TEAL if stam > 0.25 else Hud.CORAL, h.al))
	if nota != "":
		h.text(Vector2(x if lado < 0 else x + w, y - 15), nota, 18, Hud.WHITE, "texto_forte", lado, 4)


## Medidor em arco ao lado do atleta. v de 0 a 1; zona é a faixa certa; texto fica em cima.
static func medidor(h: Hud, c: Vector2, raio: float, v: float, zona: Vector2, texto := "", cor_texto := Color.WHITE) -> void:
	var a0 := deg_to_rad(58.0)
	var a1 := deg_to_rad(-58.0)
	var na := func(u: float) -> float: return lerpf(a0, a1, clampf(u, 0.0, 1.0))
	var certo := v >= zona.x and v <= zona.y
	h.draw_arc(c, raio, a0 + 0.05, a1 - 0.05, 40, Color(0, 0, 0, 0.62), 17.0, true)
	h.draw_arc(c, raio, a0, a1, 40, Color(1, 1, 1, 0.20), 10.0, true)
	if zona.y > 0.0:
		h.draw_arc(c, raio, na.call(zona.x), na.call(zona.y), 14, Color(Hud.TEAL, 0.95), 12.0, true)
	if v > 0.01:
		h.draw_arc(c, raio, a0, na.call(v), 40, Hud.TEAL.lightened(0.45) if certo else (Hud.CORAL if zona.y > 0.0 and v > zona.y else Hud.WHITE), 7.0, true)
	var m: float = na.call(v)
	var d := Vector2(cos(m), sin(m))
	h.draw_line(c + d * (raio - 13.0), c + d * (raio + 13.0), Color.WHITE, 4.0, true)
	if texto != "":
		h.text(c + Vector2(raio * 0.62, -raio * 1.12), texto, 18, cor_texto, "texto_forte", 0, 5)


## Campo pequeno embaixo e no centro. pos devolve o ponto do mapa (0 a 1) de uma posição de jogo; gente: [posição, lado, comandado].
static func radar(h: Hud, r: Rect2, area: Vector2, gente: Array, bola: Vector2, cor: Array) -> void:
	var giz := Color(1, 1, 1, 0.42)
	h.draw_rect(r.grow(5), Color(0.03, 0.06, 0.05, 0.46 * h.al))
	for i in 6:
		if i % 2 == 0:
			h.draw_rect(Rect2(r.position.x + r.size.x * i / 6.0, r.position.y, r.size.x / 6.0, r.size.y), Color(1, 1, 1, 0.045 * h.al))
	h.draw_rect(r, giz, false, 1.4)
	var c := r.get_center()
	h.draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), giz, 1.4)
	h.draw_arc(c, r.size.y * 0.135, 0, TAU, 26, giz, 1.3, true)
	if area.x > 0.0:
		var a := Vector2(r.size.x * area.x, r.size.y * area.y)
		h.draw_rect(Rect2(Vector2(r.position.x, c.y - a.y * 0.5), a), giz, false, 1.3)
		h.draw_rect(Rect2(Vector2(r.end.x - a.x, c.y - a.y * 0.5), a), giz, false, 1.3)
	for g: Array in gente:
		var q: Vector2 = r.position + r.size * (g[0] as Vector2)
		h.draw_circle(q, 5.4, FUNDO, true, -1, true)
		h.draw_circle(q, 4.2, cor[int(g[1])], true, -1, true)
	for g: Array in gente:
		if g[2]:
			var q: Vector2 = r.position + r.size * (g[0] as Vector2)
			h.draw_colored_polygon(PackedVector2Array([q + Vector2(-7, -17), q + Vector2(7, -17), q + Vector2(0, -8)]), Hud.WHITE)
	var b := r.position + r.size * bola
	h.draw_circle(b, 4.6, FUNDO, true, -1, true)
	h.draw_circle(b, 3.4, Hud.GOLD, true, -1, true)


## Seta com a cor do time em cima de quem a pessoa comanda.
static func seta(h: Hud, c: Vector2, cor: Color, k := 1.0) -> void:
	var f := PackedVector2Array([c + Vector2(-13, -21) * k, c + Vector2(13, -21) * k, c])
	h.draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -23.5) * k, c + Vector2(17, -23.5) * k, c + Vector2(0, 4) * k]), Color(1, 1, 1, 0.95))
	h.draw_colored_polygon(f, cor)


## Força do chute ou do passe logo abaixo dos pés, em gomos. zona é a faixa boa.
static func forca(h: Hud, c: Vector2, v: float, zona: Vector2) -> void:
	var w := 118.0
	var r := Rect2(c.x - w * 0.5, c.y, w, 9)
	h.draw_rect(r.grow(3), Color(0.02, 0.03, 0.04, 0.72 * h.al))
	var n := 14
	for i in n:
		var u := (i + 0.5) / n
		var boa := u >= zona.x and u <= zona.y
		var cor := Hud.TEAL if boa else (Hud.CORAL if u > zona.y and zona.y > 0.0 else Hud.WHITE)
		h.draw_rect(Rect2(r.position.x + w * i / n + 0.8, r.position.y, w / n - 1.6, 9), Color(cor, (1.0 if u <= v else 0.20) * h.al))


## Cobranças da disputa por pênaltis: uma linha por país, acima do lance.
static func penaltis(h: Hud, a: Dictionary, b: Dictionary, lista: Array, vez: int, cor: Array) -> void:
	var n := maxi(5, maxi((lista[0] as Array).size(), (lista[1] as Array).size()))
	var w := 132.0 + n * 34.0
	var x := h.W * 0.5 - w * 0.5
	for s in 2:
		var p := a if s == 0 else b
		var y := 40.0 + s * 41.0
		h.draw_rect(Rect2(x, y, w, 38), Color(FUNDO, 0.88 * h.al))
		h.draw_rect(Rect2(x, y, 6, 38), Color(cor[s], h.al))
		h.flag(str(p["pais"]), Rect2(x + 16, y + 9, 30, 20))
		h.text(Vector2(x + 80, y + 20), str(p["pais"]), 22, Hud.WHITE, "titulo", 0, 0, 50)
		if vez == s:
			h.draw_colored_polygon(PackedVector2Array([Vector2(x + 110, y + 12), Vector2(x + 119, y + 19), Vector2(x + 110, y + 26)]), Color(Hud.GOLD, h.al))
		for i in n:
			var c := Vector2(x + 145 + i * 34, y + 19)
			h.draw_arc(c, 10, 0, TAU, 22, Color(1, 1, 1, 0.34 * h.al), 1.6, true)
			if i < (lista[s] as Array).size():
				var ok := bool(lista[s][i])
				h.draw_circle(c, 9.4, Color(Hud.TEAL if ok else Hud.CORAL, h.al), true, -1, true)
				if not ok:
					h.draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), Hud.WHITE, 2.4, true)
					h.draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), Hud.WHITE, 2.4, true)
				else:
					h.draw_polyline(PackedVector2Array([c + Vector2(-4.5, 0), c + Vector2(-1.2, 3.6), c + Vector2(4.8, -3.8)]), Hud.WHITE, 2.4, true)
