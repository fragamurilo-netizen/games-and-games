class_name TelasJogos
extends RefCounted
## Campanha: escolha do país, programa do dia, quadro de medalhas, resultado, cerimônia e carreira.

const M := Ui.M
const INK := Brand.INK
const SEX := {"m": "masculino", "f": "feminino", "x": "misto"}


const COLS := 13


static func countries(g: Node, h: Hud) -> void:
	Ui.veil(h, h.W * 0.92, 0.94)
	var top := Ui.head(h, "Escolha seu país", "%d delegações. A força de cada uma muda de prova para prova, como na vida real" % DB.ordem.size())
	var gw := h.W * 0.70 - M
	var cw := gw / COLS
	var rows := ceili(DB.ordem.size() / float(COLS))
	var ch := cw * 0.92
	var baixo := 206.0
	var per := maxi(3, int((h.H - top - baixo) / ch))
	ch = (h.H - top - baixo) / per
	var fh := minf(ch - 32.0, (cw - 14.0) * 0.72)
	# a janela acompanha a escolha, com uma linha de folga em cima e embaixo
	var linha: int = g.sel / COLS
	g._rola = clampi(g._rola, maxi(0, linha - per + (2 if linha < rows - 1 else 1)), maxi(0, linha - (1 if linha > 0 else 0)))
	g._rola = clampi(g._rola, 0, maxi(0, rows - per))
	for i in range(g._rola * COLS, mini(DB.ordem.size(), (g._rola + per) * COLS)):
		var c: Dictionary = DB.ordem[i]
		var r := Rect2(M - 8 + (i % COLS) * cw, top + (i / COLS - g._rola) * ch, cw - 4, ch - 4)
		h.clickables.append([r, str(i)])
		var on: bool = i == g.sel
		if on:
			h._box(r, Hud.CHALK, 0, 16, 0, 0)
		h.flag(c["cod"], Rect2(r.get_center().x - fh * 0.667, r.position.y + 6, fh * 1.333, fh))
		h.text(Vector2(r.get_center().x, r.end.y - 12), c["cod"], 17, INK if on else Hud.DIM, "texto_forte")
	Ui.scroll(h, M + gw + 4, top, per * ch - 6, g._rola, per, rows)
	var c: Dictionary = DB.ordem[g.sel]
	var y := h.H - baixo + 32.0
	h.text(Vector2(M, y), c["nome"], 44, Hud.WHITE, "cartaz", -1, 0, gw - 130)
	h.level(Vector2(M + gw - 100, y + 18), int(c["nivel"]), Hud.GOLD)
	var fs: Array = forts(c)
	var x := M
	h.text(Vector2(M, y + 46), "Pontos fortes" if fs.size() > 0 else "Delegação pequena: aqui toda medalha é história", 20, Hud.DIM, "texto", -1)
	if fs.size() > 0:
		x += h.text_w("Pontos fortes", 20, "texto") + 24.0
		for s: String in fs:
			h.icon(s, Vector2(x + 16, y + 46), 30, Brand.place(s).lightened(0.3))
			x += 40.0
	quadro_real(h, c["cod"], Vector2(M, y + 84), gw)
	Ui.foot(h, "{ok} escolhe     {l} {r} Outra letra     {back} volta")
	if g._said != c["nome"]:
		g._said = c["nome"]
		Hud.speak(c["nome"])


## Medalhas que o país tem na vida real, somando todas as edições de verão e de inverno.
static func quadro_real(h: Hud, cod: String, p: Vector2, w: float) -> void:
	var q: Dictionary = DB.quadro.get(cod, {})
	if q.is_empty():
		h.text(p, "Na vida real: ainda sem medalha", 20, Hud.DIM, "texto", -1, 0, w)
		return
	var x := p.x
	for par: Array in [["verao", "Verão"], ["inverno", "Inverno"]]:
		if not q.has(par[0]):
			continue
		var m: Array = q[par[0]]
		h.text(Vector2(x, p.y), par[1], 20, Hud.DIM, "texto", -1)
		x += h.text_w(par[1], 20, "texto") + 18.0
		for k in 3:
			h.draw_circle(Vector2(x + 7, p.y), 7.0, Color([Hud.GOLD, Hud.SILVER, Hud.BRONZE][k], h.al), true, -1, true)
			h.text(Vector2(x + 20, p.y), str(int(m[k])), 22, Hud.WHITE, "numero", -1)
			x += 32.0 + h.text_w(str(int(m[k])), 22, "numero")
		x += 26.0


## Esportes em que o país é forte.
static func forts(c: Dictionary) -> Array:
	var out: Array = []
	for f: Array in DB.provas_fortes(c["cod"]):
		if not (f[1]["esporte"] in out):
			out.append(f[1]["esporte"])
	return out.slice(0, 9)


static func program(g: Node, h: Hud) -> void:
	if g.games().is_empty() or int(g.games()["dia"]) >= g.DAYS:
		return
	Ui.veil(h, h.W * 0.62)
	h.grad(Rect2(h.W - 660, 0, 260, h.H), Color(INK, 0), Color(INK, 0.80))
	h.draw_rect(Rect2(h.W - 400, 0, 400, h.H), Color(INK, 0.80))
	var day := int(g.games()["dia"])
	var cod := str(g.games()["pais"])
	var c := Person.country(cod)
	var lw := minf(720.0, h.W * 0.46)
	h.flag(cod, Rect2(M, 56, 60, 45))
	h.text(Vector2(M + 80, 80), "Dia %d" % (day + 1), 50, Hud.WHITE, "cartaz", -1)
	TelasInicio.days(h, Rect2(M, 118, lw, 6), day, g.DAYS)
	h.text(Vector2(M, 146), "Dispute as provas que quiser. O resto do dia é simulado.", 20, Hud.DIM, "texto", -1, 0, lw)
	var es: Array = g.day_events(day)
	var top := 172.0
	var rh := clampf((h.H - top - 176.0) / maxf(1, es.size()), 40.0, 56.0)
	var per := mini(es.size(), int((h.H - top - 172.0) / rh))
	g.scroll = clampi(clampi(g.scroll, g.sel - per + 1, g.sel), 0, es.size() - per)
	Ui.scroll(h, M + lw + 12, top, per * rh, g.scroll, per, es.size())
	var fz := clampf(rh * 0.50, 19.0, 26.0)
	if g.sel < es.size():
		Ui.pick(h, "prog", Rect2(M - 20, top + (g.sel - g.scroll) * rh, lw + 20, rh - 3))
	for n in per:
		var i: int = g.scroll + n
		var e: Dictionary = es[i]
		var on: bool = i == g.sel
		var r := Rect2(M - 20, top + n * rh, lw + 20, rh - 3)
		var tx := Ui.row(h, r, on, str(i))
		var dn: bool = g.games()["res"].has(e["id"])
		var y := r.get_center().y + 1
		h.al = 0.55 if dn and not on else 1.0
		h.icon(e["esporte"], Vector2(M + 13, y), minf(28.0, rh - 10), tx if on else Brand.place(e["esporte"]).lightened(0.25))
		h.text(Vector2(M + 44, y), e["prova"], fz, tx, "destaque", -1, 0, lw * 0.44)
		h.text(Vector2(M + 60 + lw * 0.44, y), SEX[e["sexo"]], 17, Color(tx, 0.7), "texto", -1)
		h.al = 1.0
		if dn:
			var p: Array = g.games()["res"][e["id"]]["podio"]
			for k in p.size():
				h.flag(p[k], Rect2(r.end.x - 128 + k * 37, y - 11, 31, 23))
			var ps := int(g.games()["res"][e["id"]]["pos"])
			if ps >= 1 and ps <= 3:
				h.medal(Vector2(r.end.x - 156, y), ps - 1, 12)
			elif ps > 0:
				h.text(Vector2(r.end.x - 144, y), "%dº" % ps, 21, tx, "numero", 1)
		elif DB.tradicao(e, c["cod"]) > 0.6:
			h.text(Vector2(r.end.x - 18, y), "ponto forte", 18, Color("#9a6a00") if on else Hud.GOLD, "texto_forte", 1)
	var y := h.H - 158.0
	Ui.button(h, Rect2(M - 20, y, lw * 0.5, 52), "Encerrar o dia", g.sel == es.size(), str(es.size()))
	Ui.button(h, Rect2(M - 8 + lw * 0.5, y, lw * 0.5 + 8, 52), "Quadro de medalhas", g.sel == es.size() + 1, str(es.size() + 1))
	_medal_box(g, h, h.W - M - 380, 62, 380, int((h.H - 260) / 40.0))
	Ui.foot(h, "{ok} escolhe     {back} volta")
	var say: String = "%s, %s" % [es[g.sel]["prova"], SEX[es[g.sel]["sexo"]]] if g.sel < es.size() else ["Encerrar o dia", "Quadro de medalhas"][g.sel - es.size()]
	if say != g._said:
		g._said = say
		Hud.speak(say)


static func _medal_head(h: Hud, x: float, y: float, w: float) -> void:
	for k in 3:
		h.medal(Vector2(x + w - 156 + k * 42, y), k, 12)
	h.text(Vector2(x + w - 20, y), "Total", 16, Hud.DIM, "texto_forte")


static func _medal_box(g: Node, h: Hud, x: float, y: float, w: float, n: int) -> void:
	var m: Array = g.medals()
	h.text(Vector2(x, y + 14), "Medalhas", 26, Hud.WHITE, "destaque", -1)
	_medal_head(h, x, y + 14, w)
	h.draw_rect(Rect2(x, y + 36, w, 2), Hud.WHITE)
	if m.is_empty():
		h.text(Vector2(x, y + 62), "Nenhuma medalha ainda", 20, Hud.DIM, "texto", -1)
		return
	var mine := str(g.games()["pais"])
	var at := -1
	for i in m.size():
		if m[i][0] == mine:
			at = i
	var shown := 0
	for i in m.size():
		# o seu país sempre aparece, mesmo lá embaixo
		if i >= n - (1 if at >= n else 0) and i != at:
			continue
		if shown >= n:
			break
		_medal_row(h, x, y + 40 + shown * 40, w, i + 1, m[i], i == at)
		shown += 1


static func _medal_row(h: Hud, x: float, y: float, w: float, pos: int, m: Array, mine: bool) -> void:
	var fg := INK if mine else Hud.WHITE
	if mine:
		h._box(Rect2(x - 10, y, w + 10, 38), Hud.CHALK, 0, 16, 0, 0)
	else:
		h.draw_rect(Rect2(x, y + 38, w, 1), Color(1, 1, 1, 0.13 * h.al))
	h.text(Vector2(x + 14, y + 20), str(pos), 21, Color(fg, 0.75), "numero")
	h.flag(m[0], Rect2(x + 36, y + 8, 30, 22))
	h.text(Vector2(x + 78, y + 20), Person.country(m[0])["nome"], 21, fg, "texto_forte", -1, 0, w - 264)
	for k in 3:
		h.text(Vector2(x + w - 156 + k * 42, y + 20), str(int(m[k + 1])), 23, fg if int(m[k + 1]) > 0 else Color(fg, 0.35), "numero")
	h.text(Vector2(x + w - 20, y + 20), str(int(m[1]) + int(m[2]) + int(m[3])), 23, fg, "numero")


static func table(g: Node, h: Hud) -> void:
	if g.games().is_empty():
		return
	Ui.shade(h, 0.90)
	var m: Array = g.medals()
	var mine := str(g.games()["pais"])
	var top := 0.0
	var pos := 0
	for i in m.size():
		if m[i][0] == mine:
			pos = i + 1
	if g.state == "final":
		top = Ui.head(h, "Fim dos Jogos", ("%s terminou em %dº lugar" % [Person.country(mine)["nome"], pos]) if pos > 0 else "Seu país ficou sem medalhas desta vez", "jogos")
	else:
		top = Ui.head(h, "Quadro de medalhas", "Depois de %d %s de disputa" % [int(g.games()["dia"]), "dia" if int(g.games()["dia"]) == 1 else "dias"] if g.state == "quadro" else "Até agora, neste dia", "carreira")
	var cw := (h.W - 2 * M - 70.0) * 0.5
	var per := int((h.H - top - 150.0) / 40.0)
	for c in 2:
		if m.size() > c * per:
			var x := M + c * (cw + 70.0)
			_medal_head(h, x, top + 12, cw)
			h.draw_rect(Rect2(x, top + 34, cw, 2), Hud.WHITE)
	for i in mini(m.size(), per * 2):
		h.al = 1.0
		var dx := Ui.enter(h, g.t, i % per)
		# Como no programa, reserve a última linha para o país do jogador
		# se o aumento da interface deixou sua posição fora do quadro.
		var row := pos - 1 if i == per * 2 - 1 and pos > per * 2 else i
		_medal_row(h, M + (i / per) * (cw + 70.0) + dx, top + 38 + (i % per) * 40, cw, row + 1, m[row], m[row][0] == mine)
	h.al = 1.0
	Ui.foot(h, "{ok} continua")


# ------------------------------------------------------------------ resultado e cerimônia

const PLACE := ["Ouro", "Prata", "Bronze"]


static func result(g: Node, h: Hud) -> void:
	var t: float = g.t
	Ui.shade(h, 0.30)
	Ui.veil(h, h.W * 0.72, 0.93)
	var ev: Dictionary = g.ev
	var rs: Array = g.results
	h.text(Vector2(M, 76), ev["prova"], 44, Hud.WHITE, "cartaz", -1, 0, h.W * 0.56)
	h.text(Vector2(M, 120), "Resultado final, %s" % str(ev["esporte"]).to_lower(), 22, Hud.DIM.lightened(0.2), "texto_forte", -1)
	var w := minf(780.0, h.W * 0.52)
	var top := 158.0
	var rh := minf(58.0, (h.H - top - 110.0) / maxf(1, mini(rs.size(), 10)))
	var n := mini(rs.size(), int((h.H - top - 110.0) / rh))
	var mine := 0
	for i in rs.size():
		if rs[i]["p"]["eu"]:
			mine = i + 1
	for vaga in n:
		# lista longa: a última linha mostra o seu lugar quando ele fica abaixo do corte
		var i: int = mine - 1 if vaga == n - 1 and mine > n else vaga
		var u := Hud.ease_out(clampf(t * 3.0 - (n - vaga) * 0.2, 0, 1)) if not Hud.calm else 1.0
		if u <= 0.0:
			continue
		h.al = u
		var r: Dictionary = rs[i]
		var p: Dictionary = r["p"]
		var x := M - 60.0 * (1.0 - u)
		var y := top + vaga * rh
		var c := INK if p["eu"] else Hud.WHITE
		if p["eu"]:
			h._box(Rect2(x - 20, y, w + 20, rh - 4), Hud.CHALK, 0, 24, 0, 0)
		else:
			h.draw_rect(Rect2(x, y + rh - 3, w, 1), Color(1, 1, 1, 0.14 * u))
		var cy := y + rh * 0.5 - 1
		if i < 3:
			h.medal(Vector2(x + 18, cy), i, 17)
		else:
			h.text(Vector2(x + 18, cy), str(i + 1), 26, c, "numero")
		h.flag(p["pais"], Rect2(x + 52, cy - 14, 38, 28))
		var tw := h.text(Vector2(x + w - 20, cy), r["txt"], 30, c, "numero", 1)
		var selo := Recordes.selo(g.quedas, p)
		if selo != "":
			var sr := Rect2(x + w - 20 - tw - 62, cy - 15, 50, 30)
			h._box(sr, Hud.GOLD if selo != "RN" else Hud.TEAL, 0, 8, 0, 0)
			h.text(sr.get_center(), selo, 20, INK, "destaque", 0)
			tw += 62
		h.text(Vector2(x + 106, cy), p["time"] if p.has("time") else Person.full(p), 26, c, "texto_forte", -1, 0, w - 106 - tw - 50)
	h.al = 1.0
	# o seu lugar, grande
	if mine > 0 and t > 0.7:
		h.al = clampf((t - 0.7) * 3.0, 0, 1)
		var s: String = PLACE[mine - 1] if mine <= 3 else "%dº lugar" % mine
		var col: Color = Brand.LANES[mine - 1] if mine <= 3 else Hud.WHITE
		var sz := minf(104.0, 104.0 * (h.W * 0.38) / h.text_w(s, 104, "cartaz"))
		h.text(Vector2(h.W - M, h.H - 190), s, sz, col, "cartaz", 1, 10)
		var caiu: String = Recordes.selo(g.quedas, rs[mine - 1]["p"])
		if g.flash_rec or caiu != "":
			h.text(Vector2(h.W - M, h.H - 118), str(Recordes.NOME[caiu]) + "!" if caiu != "" else "Novo recorde pessoal", 32, Hud.WHITE, "destaque", 1, 7)
		if g.mode == "livre":
			_rematch_panel(g, h, mine)
	h.al = 1.0
	Ui.foot(h, "{ok} continua")
	if g.sport != null:
		var r := Rect2(M + 210, h.H - 74, 260, 56)
		h.clickables.append([r,"numeros"])
		h.hint_at(r.position + Vector2(4,28),"{guide} Estatísticas",21.0,Hud.GOLD)
		if mine > 0:
			var talk := Rect2(r.end.x, r.position.y, 204, 56)
			h.clickables.append([talk,"entrevista"])
			h.hint_at(talk.position + Vector2(4,28),"{y} Entrevista",21.0,Hud.WHITE)


## A classificação fica à distância de um toque. Em chaves eliminatórias
## cada página guarda os números da partida, mesmo quando muda o adversário.
static func report_rows(g: Node) -> Array:
	var data: EventReport = g.sport.report
	if data.games.is_empty():
		return data.individual(g.sport,g.results)
	return data.games[g.report_page]["rows"]


static func rows_per_sheet(height: float) -> int:
	return maxi(1,floori((height - 294.0) / 37.0))


static func sheet_count(count: int, height: float) -> int:
	return maxi(1,ceili(float(count) / rows_per_sheet(height)))


static func report(g: Node, h: Hud) -> void:
	var data: EventReport = g.sport.report
	var duels := not data.games.is_empty()
	var game: Dictionary = data.games[g.report_page] if duels else {}
	var player: Dictionary = g.sport.P()
	var rows := report_rows(g)
	var sheets := sheet_count(rows.size(),h.H)
	g.report_sheet = clampi(g.report_sheet,0,sheets-1)
	var per_sheet := ceili(float(rows.size()) / sheets)
	var start: int = g.report_sheet * per_sheet
	rows = rows.slice(start,start + per_sheet)
	Ui.shade(h,0.91)
	var size := minf(h.W - 2*M, 1070.0)
	var x := (h.W - size)*0.5
	var sub: String = g.ev["prova"]
	if duels:
		sub += "    /    " + str(game["round"]) + "    /    %d vitórias em %d" % [data.wins,data.games.size()]
	h.text(Vector2(x,66), "Estatísticas",46,Hud.WHITE,"cartaz",-1)
	h.text(Vector2(x,114),sub,22,Hud.DIM,"texto_forte",-1,0,size)
	var top := 201.0
	var y := 168.0
	var left := x + size*0.60
	var right := x + size*0.88
	h.draw_rect(Rect2(x,139,size,58),Brand.INK2)
	h.flag(player["pais"],Rect2(x+16,y-16,43,32))
	h.text(Vector2(x+78,y),Person.full(player),24,Hud.WHITE,"destaque",-1,0,size*0.40)
	if duels:
		h.text(Vector2(left,y),player["pais"],25,Hud.GOLD,"destaque")
		h.text(Vector2(right,y),game["foe"],25,Hud.WHITE,"destaque")
		h.text(Vector2((left+right)*0.5,y),game["score"],20,Hud.WHITE,"numero",0,0,size*0.19)
	else:
		h.text(Vector2(x+size-18,y),player["pais"],23,Hud.GOLD,"destaque",1)
	var rh := minf(64.0,(h.H-294.0) / maxi(1,rows.size()))
	for i in rows.size():
		var line: Array = rows[i]
		y = top+(i+0.5)*rh
		h.draw_rect(Rect2(x,y+rh*0.5,size,1),Color(Hud.WHITE,0.15))
		h.text(Vector2(x+16,y),line[0],minf(22,rh*0.52),Hud.DIM,"texto_forte",-1,0,size*0.48)
		if line.size()==3:
			h.text(Vector2(left,y),line[1],minf(28,rh*0.63),Hud.GOLD,"numero")
			h.text(Vector2(right,y),line[2],minf(28,rh*0.63),Hud.WHITE,"numero")
			var a := float(str(line[1]).trim_suffix("%"))
			var b := float(str(line[2]).trim_suffix("%"))
			if a+b > 0:
				var span := size*0.13
				var bar := Rect2((left+right-span)*0.5,y-3,span,6)
				h.draw_rect(bar,Hud.WHITE)
				bar.size.x *= a/(a+b)
				h.draw_rect(bar,Hud.GOLD)
		else:
			h.text(Vector2(x+size-18,y),line[1],minf(26,rh*0.60),Hud.WHITE,"destaque",1,0,size*0.46)
	Ui.foot(h,"{back} Resultado")
	h.clickables.append([Rect2(M,h.H-80,215,65),"voltar"])
	if sheets > 1:
		var nav := Vector2(x+size-112,66)
		h.text(nav,"Página %d de %d" % [g.report_sheet+1,sheets],21,Hud.WHITE,"texto_forte")
		for j in [-1,1]:
			var button := nav + Vector2(j*93,0)
			h.key(button,"up" if j<0 else "down",28)
			h.clickables.append([Rect2(button-Vector2(24,26),Vector2(48,52)),"stat_prev" if j<0 else "stat_next"])
	if data.games.size()>1:
		var center := Vector2(h.W*0.5,h.H-46)
		h.text(center,"Partida %d de %d" % [g.report_page+1,data.games.size()],22,Hud.WHITE,"texto_forte")
		for i in [-1,1]:
			var c := center + Vector2(i*129,0)
			h.arrow(c,"◀" if i<0 else "▶",10,Hud.GOLD)
			h.clickables.append([Rect2(c-Vector2(30,30),Vector2(60,60)),"menos" if i<0 else "mais"])


## Na prova livre, um objetivo por vez. Mostra a marca que vale a próxima
## medalha e mantém a tentativa anterior à vista, inclusive nos confrontos.
static func _rematch_panel(g: Node, h: Hud, mine: int) -> void:
	var width := minf(444.0, h.W * 0.36)
	var x := h.W - M - width
	var y := h.H - 457.0
	var r := Rect2(x, y, width, 176)
	var player: Dictionary = g.results[mine - 1]["p"]
	if y > 242.0 and player.has("traco"):
		var phrase := Person.quote(player, 1 if mine == 1 else 2, g.ev)
		var by := str(player["nome"]) if player.has("time") else Person.full(player)
		var top := y - (188.0 if g.training() or g.elite() else 134.0)
		h.draw_rect(Rect2(x, top + 2, 4, 96), Hud.TEAL)
		h.text(Vector2(x + 20, top + 15), by, 20, Hud.TEAL, "texto_forte", -1, 0, width - 30)
		h.para(Vector2(x + 20, top + 32), "“%s”" % phrase, 24, width - 26, Hud.WHITE, "destaque")
	if g.training() or g.elite():
		var stripe := Rect2(x, y - 55, width, 48)
		h.slab(stripe, Color(INK, 0.95), 18)
		var message := "Treino  ·  resultado sem registro"
		if g.elite():
			message = "%s  ·  %d / %d ouros" % ["Novo ouro na Elite" if g.new_gold else "Elite", Save.d["elite"].size(), DB.sports.size()]
		h.text(stripe.get_center(), message, 24, Hud.TEAL if g.training() else Hud.GOLD, "destaque", 0, 0, width - 24)
	h._box(r, Color(INK, 0.92), 0, 30, 0, 0)
	var goal := "Defenda o ouro"
	if mine > 1:
		var target := mini(mine - 2, 2)
		goal = ["Busque o ouro", "Busque a prata", "Busque o bronze"][target]
		if g.ev.has("rm") and Save.valid_mark(g.results[target]):
			goal += "  ·  " + str(g.results[target]["txt"])
	elif g.ev.has("rm"):
		goal = "Complete a prova"
		if Save.valid_mark(g.results[0]):
			goal = "Supere sua marca  ·  " + str(g.results[0]["txt"])
	if g.rivalry():
		goal = "%s   ·   %s" % [g.series.last, g.series.score()]
	h.text(Vector2(x + 24, y + 34), goal, 30, Hud.WHITE, "destaque", -1, 0, width - 48)
	var sub := "Mesmos adversários" if g.previous == "" else "Anterior    " + str(g.previous)
	if g.rivalry():
		sub = "Rival   ·   " + str(g.series.label)
	h.text(Vector2(x + 24, y + 73), sub, 22, Hud.DIM.lightened(0.25), "texto_forte", -1, 0, width - 48)
	var action := Rect2(x + 14, y + 100, width - 28, 60)
	h.clickables.append([action, "revanche"])
	h._box(action, Brand.GOLD if g._hover == "revanche" else Hud.CHALK, 0, 18, 0, 0)
	var w := h.glyph(Vector2(action.position.x + 16, action.get_center().y), Ctl.glyph("retry"), 28)
	var retry := "Revanche  ·  tentativa %d" % (g.attempt + 1)
	if g.rivalry():
		retry = "Nova série" if g.series.complete() else "Rodada %d" % (g.attempt + 1)
	h.text(Vector2(action.position.x + w + 30, action.get_center().y), retry, 24, INK, "destaque", -1, 0, action.size.x - w - 44)


static func podium(g: Node, h: Hud) -> void:
	var rs: Array = g.results
	var u := Hud.ease_out(clampf(g.t / 0.6, 0, 1)) if not Hud.calm else 1.0
	h.al = u
	h.grad(Rect2(0, 0, h.W, 170), Color(INK, 0.8), Color(INK, 0), true)
	h.icon(g.ev["esporte"], Vector2(M + 24, 70), 48, Hud.WHITE)
	h.text(Vector2(M + 66, 72), g.ev["prova"], 42, Hud.WHITE, "cartaz", -1, 0, h.W * 0.6)
	h.grad(Rect2(0, h.H - 260, h.W, 260), Color(INK, 0), Color(INK, 0.85), true)
	var n := mini(3, rs.size())
	var w := minf(400.0, (h.W - 2 * M - 40.0) / 3.0)
	for i in n:
		var k: int = [1, 0, 2][i] if n > 2 else i
		var p: Dictionary = rs[k]["p"]
		var x := h.W * 0.5 + (i - (n - 1) * 0.5) * (w + 20) - w * 0.5
		var y := h.H - 158.0 - (18.0 if k == 0 else 0.0) + 50.0 * (1.0 - u)
		var mine: bool = p["eu"]
		h._box(Rect2(x, y, w, 68), Hud.CHALK if mine else Color(Brand.INK2, 0.96), 0, 28, 0, 0)
		h.draw_rect(Rect2(x, y + 68, w, 5), Color(Brand.LANES[k], u))
		h.medal(Vector2(x + 34, y + 35), k, 18)
		h.flag(p["pais"], Rect2(x + 66, y + 20, 40, 30))
		h.text(Vector2(x + 120, y + 36), p["time"] if p.has("time") else Person.full(p), 25, INK if mine else Hud.WHITE, "destaque", -1, 0, w - 146)
	h.al = 1.0
	if g.t > 2.0:
		h.hint_at(Vector2(M - 7, h.H - 40), "{ok} continua", 21, Hud.WHITE)


# ------------------------------------------------------------------ carreira

const TABS := ["Medalhas", "Recordes", "Campanhas"]


static func career(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.90)
	Ui.head(h, "Carreira", "", "carreira")
	Ui.tabs(h, Vector2(M, 142), TABS, g.ctab)
	match int(g.ctab):
		0: _cabinet(g, h, 196.0)
		1: _records(g, h, 196.0)
		2: _history(g, h, 196.0)
	Ui.foot(h, "{left}{right} muda     " + ("{up}{down} anda     " if g.ctab > 0 else "") + "{back} volta")


## Medalhas da carreira: total de cada cor e, por esporte, quantas provas já deram pódio.
static func _cabinet(g: Node, h: Hud, top: float) -> void:
	var tot := [0, 0, 0]
	var done := 0
	var by := {}
	for e: Dictionary in DB.sports:
		var s: String = e["esporte"]
		if not by.has(s):
			by[s] = [0, 0, 9]            # provas, pódios, melhor lugar
		by[s][0] += 1
		var b := int(Save.d["total"].get(e["id"], 99))
		if b < 99:
			done += 1
		if b >= 1 and b <= 3:
			tot[b - 1] += 1
			by[s][1] += 1
			by[s][2] = mini(by[s][2], b)
	var x := M
	for k in 3:
		h.medal(Vector2(x + 26, top + 32), k, 26)
		x += 66 + h.text(Vector2(x + 66, top + 34), str(tot[k]), 60, Hud.WHITE, "cartaz", -1) + 34
	h.text(Vector2(h.W - M, top + 20), "%d de %d provas disputadas" % [done, DB.sports.size()], 24, Hud.WHITE, "destaque", 1)
	h.draw_rect(Rect2(h.W - M - 340, top + 46, 340, 7), Color(1, 1, 1, 0.16))
	h.draw_rect(Rect2(h.W - M - 340, top + 46, 340.0 * done / DB.sports.size(), 7), Hud.GOLD)
	var y0 := top + 92.0
	# Com 51 esportes, dez colunas jogavam o futebol de areia no rodapé.
	var rows := 5
	var cols := ceili(float(by.size()) / rows)
	var cw := (h.W - 2 * M) / cols
	var ch := (h.H - y0 - 96.0) / rows
	var i := 0
	for s: String in by:
		var c := Vector2(M + (i % cols + 0.5) * cw, y0 + (i / cols) * ch)
		var b: Array = by[s]
		var col: Color = Brand.LANES[int(b[2]) - 1] if int(b[2]) <= 3 else Color(1, 1, 1, 0.38)
		var low := ch < 80.0
		var ih := minf(52.0, ch - (38.0 if low else 57.0))
		h.icon(s, c + Vector2(0, ih * 0.5 + 2), ih, col)
		var ink := Hud.WHITE if int(b[2]) <= 3 else Hud.DIM
		var mid := c + Vector2(0, ih + 20)
		# Nomes compostos ganham duas linhas antes de reduzir o corpo da fonte.
		if s.contains(" ") and h.text_w(s, 14, "texto_forte") > cw - 8:
			var cut := s.find(" ")
			var widest := INF
			for j in s.length():
				if s[j] != " ":
					continue
				var longest := maxf(h.text_w(s.left(j), 14, "texto_forte"), h.text_w(s.substr(j + 1), 14, "texto_forte"))
				if longest < widest:
					cut = j
					widest = longest
			h.text(mid - Vector2(0, 7), s.left(cut), 14, ink, "texto_forte", 0, 0, cw - 8)
			h.text(mid + Vector2(0, 7), s.substr(cut + 1), 14, ink, "texto_forte", 0, 0, cw - 8)
		else:
			h.text(mid, s, 16, ink, "texto_forte", 0, 0, cw - 8)
		if not low:
			h.text(c + Vector2(0, ih + 43), "%d de %d" % [b[1], b[0]], 15, Hud.DIM, "texto")
		i += 1


static func _records(g: Node, h: Hud, top: float) -> void:
	var l: Array = g.record_list()
	var rh := 46.0
	var per := int((h.H - top - 130.0) / rh)
	g.scroll = clampi(g.scroll, g.sel - per + 1, g.sel)
	g.scroll = clampi(g.scroll, 0, maxi(0, l.size() - per))
	var w := h.W - 2 * M
	var xm := M + w * 0.42
	var xj := M + w * 0.53
	var xn := M + w * 0.64
	var xs := M + w * 0.75
	var cod := str(g.games().get("pais", Save.d["opcoes"].get("pais_livre", "BRA")))
	h.text(Vector2(xm, top), "Mundial", 19, Hud.GOLD, "texto_forte", 1)
	h.text(Vector2(xj, top), "Dos Jogos", 19, Hud.GOLD, "texto_forte", 1)
	h.text(Vector2(xn, top), "Nacional", 19, Hud.GOLD, "texto_forte", 1)
	h.flag(cod, Rect2(xn - h.text_w("Nacional", 19, "texto_forte") - 34, top - 9, 26, 18))
	h.text(Vector2(xs, top), "Sua marca", 19, Hud.GOLD, "texto_forte", 1)
	var y0 := top + 18.0
	Ui.pick(h, "rec", Rect2(M - 20, y0 + (g.sel - g.scroll) * rh, w + 20, rh - 3))
	for k in mini(per, l.size() - g.scroll):
		var i: int = g.scroll + k
		var e: Dictionary = l[i]
		var on: bool = i == g.sel
		var r := Rect2(M - 20, y0 + k * rh, w + 20, rh - 3)
		var c := Ui.row(h, r, on, str(i))
		var y := r.get_center().y + 1
		h.icon(e["esporte"], Vector2(M + 14, y), 27, c if on else Brand.place(e["esporte"]).lightened(0.25))
		var nw := h.text(Vector2(M + 44, y), e["prova"], 24, c, "destaque", -1, 0, w * 0.21)
		h.text(Vector2(M + 58 + nw, y), SEX[e["sexo"]], 17, Color(c, 0.7), "texto", -1)
		h.text(Vector2(xm, y), g.mark(e, float(Recordes.mundial(e)["v"])), 23, c, "numero", 1)
		var rj := Recordes.dos_jogos(e)
		h.text(Vector2(xj, y), g.mark(e, float(rj["v"])) if not rj.is_empty() else "não há", 23 if not rj.is_empty() else 17, c if not rj.is_empty() else Color(c, 0.5), "numero" if not rj.is_empty() else "texto", 1)
		h.text(Vector2(xn, y), Recordes.nacional_txt(g, e, cod), 23, c, "numero", 1)
		var rr: Dictionary = Save.d["recordes"].get(e["id"], {})
		if not rr.is_empty():
			h.text(Vector2(xs, y), rr["txt"], 24, c, "numero", 1)
			h.flag(rr["pais"], Rect2(xs + 24, y - 12, 32, 24))
			h.text(Vector2(xs + 70, y), rr["nome"], 20, c, "texto_forte", -1, 0, w * 0.17)
		else:
			h.text(Vector2(xs, y), "sem marca", 18, Color(c, 0.5), "texto", 1)
		var b := int(Save.d["total"].get(e["id"], 99))
		if b <= 3 and b > 0:
			h.medal(Vector2(r.end.x - 28, y), b - 1, 13)
	Ui.scroll(h, M + w + 14, y0, per * rh, g.scroll, per, l.size())


static func _history(g: Node, h: Hud, top: float) -> void:
	var l: Array = Save.d["historico"].get("lista", [])
	if l.is_empty():
		h.icon("historico", Vector2(M + 40, top + 60), 80, Color(1, 1, 1, 0.4))
		h.text(Vector2(M, top + 142), "Nenhuma campanha terminada", 32, Hud.WHITE, "destaque", -1)
		h.text(Vector2(M, top + 180), "Dispute os %d dias dos Jogos com um país. O resultado final fica guardado aqui." % g.DAYS, 22, Hud.DIM, "texto", -1, 0, h.W - 2 * M)
		return
	var w := minf(980.0, h.W - 2 * M)
	var rh := 58.0
	var per := int((h.H - top - 110.0) / rh)
	g.scroll = clampi(clampi(g.scroll, g.sel - per + 1, g.sel), 0, maxi(0, l.size() - per))
	Ui.pick(h, "hist", Rect2(M - 20, top + (g.sel - g.scroll) * rh, w + 20, rh - 4))
	for k in mini(per, l.size() - g.scroll):
		var i: int = g.scroll + k
		var q: Dictionary = l[l.size() - 1 - i]
		var r := Rect2(M - 20, top + k * rh, w + 20, rh - 4)
		var c := Ui.row(h, r, i == g.sel, str(i))
		var y := r.get_center().y + 1
		h.text(Vector2(M, y), "%dº" % int(q["pos"]) if int(q["pos"]) > 0 else "–", 30, c, "numero", -1)
		h.flag(q["pais"], Rect2(M + 70, y - 16, 43, 32))
		h.text(Vector2(M + 130, y), Person.country(q["pais"])["nome"], 27, c, "destaque", -1, 0, 260)
		h.text(Vector2(M + 420, y), "%d provas disputadas" % int(q["jogadas"]), 19, Color(c, 0.75), "texto", -1)
		for m in 3:
			h.medal(Vector2(r.end.x - 230 + m * 74, y), m, 13)
			h.text(Vector2(r.end.x - 210 + m * 74, y), str(int(q["medalhas"][m])), 25, c, "numero", -1)
