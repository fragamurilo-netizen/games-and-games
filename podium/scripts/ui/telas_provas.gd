class_name TelasProvas
extends RefCounted
## Escolha da prova livre, carregamento, apresentação da prova e pausa.

const M := Ui.M
const INK := Brand.INK
const SEX := {"m": "masculino", "f": "feminino", "x": "misto"}


## Como jogar, com os botões que valem dentro da prova (na mira, os gatilhos).
static func _help(g: Node, h: Hud, e: Dictionary, p: Vector2, w: float, room: float) -> void:
	var was := Ctl.aiming
	Ctl.aiming = bool(e.get("mouse", false))
	g._help_box(h, p, e["ajuda"], w, room)
	Ctl.aiming = was


## Contagem curta ao sair da pausa.
static func resume(g: Node, h: Hud) -> void:
	var u: float = g.resume_t / g.RESUME * 3.0
	var k := 1.0 if Hud.calm else 1.0 + 0.25 * fposmod(u, 1.0)
	h.text(Vector2(h.W * 0.5, h.H * 0.44), str(clampi(ceili(u), 1, 3)), 130.0 * k, Hud.WHITE, "cartaz", 0, 12)


static func list(g: Node, h: Hud) -> void:
	Ui.veil(h, h.W * 0.60)
	h.grad(Rect2(h.W - 660, 0, 260, h.H), Color(INK, 0), Color(INK, 0.84))
	h.draw_rect(Rect2(h.W - 400, 0, 400, h.H), Color(INK, 0.84))
	var l: Array = g.list()
	var e: Dictionary = l[g.sel] if g.sel < l.size() else {}
	var col := Brand.place(str(e.get("esporte", "")))
	h.text(Vector2(M, 78), "Prova livre", 50, Hud.WHITE, "cartaz", -1)
	var lw := minf(640.0, h.W * 0.41)
	_sports(g, h, Vector2(M, 140), lw)
	# provas
	var top := 196.0
	var rh := 54.0
	var per := int((h.H - top - 100.0) / rh)
	g.scroll = clampi(g.scroll, g.sel - per + 3, g.sel - 2)
	g.scroll = clampi(g.scroll, 0, maxi(0, l.size() - per))
	Ui.pick(h, "lista", Rect2(M - 20, top + (g.sel - g.scroll) * rh, lw + 20, rh - 4))
	for k in mini(per, l.size() - g.scroll):
		var i: int = g.scroll + k
		var q: Dictionary = l[i]
		var r := Rect2(M - 20, top + k * rh, lw + 20, rh - 4)
		var c := Ui.row(h, r, i == g.sel, str(i))
		var y := r.get_center().y + 1
		h.icon(q["esporte"], Vector2(M + 14, y), 30, c if i == g.sel else Brand.place(q["esporte"]).lightened(0.25))
		var b := int(Save.d["total"].get(q["id"], 99))
		var md := b <= 3 and b > 0
		var rw := h.text(Vector2(r.end.x - (56 if md else 20), y), SEX[q["sexo"]], 18, Color(c, 0.72), "texto", 1)
		h.text(Vector2(M + 46, y), q["prova"], 26, c, "destaque", -1, 0, lw - 46 - rw - (76 if md else 40))
		if md:
			h.medal(Vector2(r.end.x - 30, y), b - 1, 14)
	Ui.scroll(h, M + lw + 12, top, per * rh - 4, g.scroll, per, l.size())
	if e.is_empty():
		return
	if str(e["id"]) != g._said:
		g._said = str(e["id"])
		Hud.speak("%s, %s, %s" % [e["prova"], e["esporte"], SEX[e["sexo"]]])
	# ficha da prova, à direita
	var pw := minf(410.0, h.W * 0.32)
	var x := h.W - M - pw
	h.text(Vector2(x, 72), e["esporte"], 21, col.lightened(0.3), "texto_forte", -1)
	h.text(Vector2(x, 106), e["prova"], 38, Hud.WHITE, "destaque", -1, 0, pw)
	h.draw_rect(Rect2(x, 134, pw, 3), col)
	var foot_y := h.H - (262.0 if e.has("rm") else 226.0)
	var room := foot_y - 158.0
	if g._regras:
		# regulamento: como é na competição de verdade e o que esta versão encurta
		var rg: Array = g.rules().get(str(e["esporte"]), [])
		var y := 164.0
		for k in rg.size():
			h.text(Vector2(x, y), ["Na competição oficial", "Neste jogo"][k], 19, Hud.GOLD, "texto_forte", -1)
			y += 26.0 + g._help_line(h, Vector2(x, y + 18), str(rg[k]), pw, 19.0) + 16.0
	else:
		_help(g, h, e, Vector2(x, 160), pw, room)
	var y := foot_y + 14.0
	h.draw_rect(Rect2(x, y - 12, pw, 1), Color(1, 1, 1, 0.2))
	var ls: Array = []
	if e.has("rm"):
		var rr: Dictionary = Save.d["recordes"].get(e["id"], {})
		ls = [["Recorde mundial", g.mark(e, float(e["rm"]))], ["Sua melhor marca", str(rr["txt"]) if not rr.is_empty() else "nenhuma"]]
	else:
		ls = [["Melhor colocação", "%dº" % int(Save.d["total"][e["id"]]) if Save.d["total"].has(e["id"]) else "ainda não disputou"]]
	for q: Array in ls:
		h.text(Vector2(x, y + 10), q[0], 20, Hud.DIM, "texto", -1)
		h.text(Vector2(x + pw, y + 10), q[1], 26, Hud.WHITE, "numero", 1)
		y += 36.0
	var cod := str(Save.d["opcoes"].get("pais_livre", g.games().get("pais", "BRA")))
	var pr := Rect2(x, h.H - 162.0, pw, 54)
	h.clickables.append([pr, "pais"])
	h.rect(pr, Color(1, 1, 1, 0.10), 12)
	h.flag(cod, Rect2(x + 14, pr.position.y + 11, 43, 32))
	h.text(Vector2(x + 72, pr.get_center().y + 1), Person.country(cod)["nome"], 24, Hud.WHITE, "texto_forte", -1, 0, pw - 130)
	h.key(Vector2(x + pw - 14 - h.key_w("x", 30), pr.get_center().y), "x", 30)
	Ui.foot(h, "{ok} disputa     {left}{right} esporte     {l}{r} pula     {x} país     {y} " + ("controles" if g._regras else "regras") + "     {back} volta")


## Faixa de esportes: o escolhido no meio do nome, os vizinhos em ícone.
static func _sports(g: Node, h: Hud, p: Vector2, w: float) -> void:
	var fs: Array = g.filters()
	var at := fs.find(g.filter)
	var cell := 46.0
	var name_w := h.text_w(g.filter, 26, "destaque") + 60.0
	var n := int((w - name_w - 40.0) / cell)
	h.clickables.append([Rect2(p.x - 14, p.y - 22, 34, 44), "ant"])
	h.arrow(Vector2(p.x + 4, p.y), "◀", 9, Hud.WHITE)
	var x := p.x + 30.0
	h._box(Rect2(x, p.y - 21, name_w, 42), Brand.place(g.filter) if at > 0 else Color(1, 1, 1, 0.16), 0, 20, 0, 0)
	h.icon(g.filter if at > 0 else "livre", Vector2(x + 24, p.y), 28)
	h.text(Vector2(x + 46, p.y + 1), g.filter, 26, Hud.WHITE, "destaque", -1)
	x += name_w + 8.0
	for k in mini(n, fs.size() - 1):
		var f: String = fs[(at + 1 + k) % fs.size()]
		h.al = 1.0 - 0.75 * float(k) / maxf(1, n)
		h.clickables.append([Rect2(x, p.y - 22, cell, 44), "esp:" + f])
		h.icon(f if f != "Todos" else "livre", Vector2(x + cell * 0.5, p.y), 28, Hud.DIM)
		x += cell
	h.al = 1.0
	h.clickables.append([Rect2(p.x + w - 14, p.y - 22, 34, 44), "prox"])
	h.arrow(Vector2(p.x + w - 2, p.y), "▶", 9, Hud.WHITE)


# ------------------------------------------------------------------ carregamento e apresentação

## Carregamento: o símbolo é corrido raia por raia enquanto se lê como a prova funciona.
static func loading(g: Node, h: Hud) -> void:
	var ev: Dictionary = g.ev
	var col := Brand.place(ev["esporte"])
	h.draw_rect(Rect2(0, 0, h.W, h.H), INK)
	h.grad(Rect2(h.W * 0.35, 0, h.W * 0.65, h.H), Color(col, 0), Color(col, 0.42))
	h.icon(ev["esporte"], Vector2(h.W * 0.80, h.H * 0.46), h.H * 0.86, Color(1, 1, 1, 0.10))
	var w := minf(760.0, h.W * 0.62)
	h.text(Vector2(M, 96), "%s, %s" % [ev["esporte"], SEX[ev["sexo"]]], 24, col.lightened(0.35), "texto_forte", -1)
	h.text(Vector2(M, 156), ev["prova"], 66, Hud.WHITE, "cartaz", -1, 0, h.W - 2 * M)
	var y := 222.0
	h.text(Vector2(M, y), "Como jogar", 21, Hud.GOLD, "texto_forte", -1)
	_help(g, h, ev, Vector2(M, y + 24), w, h.H - y - 215.0)
	var rg: Array = g.rules().get(str(ev["esporte"]), [])
	if rg.size() > 0:
		h.text(Vector2(M, h.H - 168), "Na competição oficial", 21, Hud.GOLD, "texto_forte", -1)
		h.para(Vector2(M, h.H - 148), rg[0], 20, w, Hud.DIM.lightened(0.2))
	# as raias dão a volta no símbolo, uma atrás da outra
	var p := Vector2(h.W - M - 92.0, h.H - 176.0)
	h.art("simbolo_branco", p, 110, Color(1, 1, 1, 0.16))
	for i in 3:
		var u := fposmod(g.t * 0.75 - 0.14 * i, 1.5)
		var pts := Brand.cut(Brand.lane(i), u - 0.5, u)
		if pts.size() > 1:
			for j in pts.size():
				pts[j] = p + pts[j] * 110.0 / 150.0
			h.draw_polyline(pts, Brand.LANES[i], 14.0 * 110.0 / 150.0, true)
	h.text(Vector2(p.x - 26, p.y + 60), "Preparando os atletas", 22, Hud.WHITE, "texto_forte", 1)


## Apresentação da prova, por cima da cena.
static func intro(g: Node, h: Hud) -> void:
	var ev: Dictionary = g.ev
	var col := Brand.place(ev["esporte"])
	var u := Hud.ease_out(clampf(g.sport.pt / 0.5, 0, 1)) if not Hud.calm else 1.0
	h.al = u
	h.grad(Rect2(0, 0, h.W * 0.62, h.H), Color(INK, 0.80), Color(INK, 0))
	var x := M - 40.0 * (1.0 - u)
	h.icon(ev["esporte"], Vector2(x + 34, 96), 68, col.lightened(0.25))
	h.text(Vector2(x + 88, 78), ev["prova"], 46, Hud.WHITE, "cartaz", -1, 0, h.W * 0.52)
	h.text(Vector2(x + 90, 118), "%s, %s" % [ev["esporte"], SEX[ev["sexo"]]], 23, Hud.DIM.lightened(0.25), "texto_forte", -1)
	var w := minf(560.0, h.W * 0.38)
	var hh := minf(400.0, h.H - 360.0)
	h.text(Vector2(x, 194), "Como jogar", 21, Hud.GOLD, "texto_forte", -1)
	g._help_box(h, Vector2(x, 220), ev["ajuda"], w, hh)
	var ps: Array = g.people
	if not ps.is_empty():
		# a ficha de quem está em destaque: o seu atleta e, com esquerda e direita, cada adversário
		var i := clampi(g.sport.destaque, 0, ps.size() - 1)
		var q: Dictionary = ps[i]
		var tag := "" if not ev.get("time", false) else (", capitã" if str(q.get("sexo", "m")) == "f" else ", capitão")
		var pw := minf(470.0, h.W * 0.36)
		var px := h.W - pw - M + 60.0 * (1.0 - u)
		var ph := h.profile(q, px, 62, pw, tag)
		if ps.size() > 1:
			h.text(Vector2(px, 62 + ph + 26), "Você" if q.get("eu", false) else "Adversário", 20, Hud.WHITE, "texto_forte", -1, 5)
			h.text(Vector2(px + pw, 62 + ph + 26), "%d de %d" % [i + 1, ps.size()], 20, Hud.WHITE, "numero", 1, 5)
	h.al = 1.0
	if g.sport.pt > 0.4:
		h.hint("{ok} começar     {left}{right} ver os atletas" if ps.size() > 1 else "{ok} começar", -1, 30)


# ------------------------------------------------------------------ pausa

const PAUSE := [["Continuar", ""], ["Recomeçar", "A prova volta ao começo"], ["Opções", "Câmera, placar, som e acessibilidade"], ["Sair da prova", "O resultado desta tentativa se perde"]]


static func pause(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.62)
	Ui.veil(h, h.W * 0.62, 0.90)
	g._mouse_scan()
	var ev: Dictionary = g.ev
	h.text(Vector2(M, 92), "Pausa", 60, Hud.WHITE, "cartaz", -1)
	h.text(Vector2(M, 142), "%s, %s" % [ev["esporte"], str(ev["prova"]).left(1).to_lower() + str(ev["prova"]).substr(1)], 23, Hud.DIM.lightened(0.2), "texto_forte", -1)
	var y0 := 206.0
	var rh := 70.0
	var w := 430.0
	Ui.pick(h, "pausa", Rect2(M - 24, y0 + g.psel * rh, w, rh - 8), 22)
	for i in PAUSE.size():
		var r := Rect2(M - 24, y0 + i * rh, w, rh - 8)
		h.clickables.append([r, str(i)])
		h.text(Vector2(M, r.get_center().y + 1), PAUSE[i][0], 36, INK if i == g.psel else Hud.WHITE, "destaque", -1)
	if PAUSE[g.psel][1] != "":
		h.text(Vector2(M, y0 + rh * PAUSE.size() + 18), PAUSE[g.psel][1], 21, Hud.DIM.lightened(0.2), "texto", -1)
	# os comandos da prova sempre à mão
	var pw := minf(520.0, h.W * 0.40)
	var x := h.W - M - pw
	h.rect(Rect2(x - 32, 62, pw + 64, h.H - 190), Color(INK, 0.90), 24)
	h.icon(ev["esporte"], Vector2(x + 20, 110), 40, Brand.place(ev["esporte"]).lightened(0.25))
	h.text(Vector2(x + 56, 111), "Como jogar", 28, Hud.WHITE, "destaque", -1)
	g._help_box(h, Vector2(x, 150), ev["ajuda"], pw, h.H - 300)
	Ui.foot(h, "{ok} escolhe     {start} continua" + ("" if g.sport == null or g.sport.cam.locked else "     {cam} câmera, durante a prova"))
