class_name TelasPercurso
extends RefCounted
## O caminho até a final: a linha das fases, as séries sorteadas e o quadro de quem passou.

const M := Ui.M


## As fases numa linha só, com a atual em destaque e o que o atleta já fez nas anteriores.
static func trilho(g: Node, h: Hud, y: float) -> void:
	var r: Percurso = g.route
	var nomes := r.fases.map(func(f: Array) -> String: return f[0])
	nomes.append("Final")
	var w := (h.W - M * 2.0) / nomes.size()
	var agora := r.i if g.state == "caminho" else r.i - 1
	for k in nomes.size():
		var x := M + k * w
		var feito: bool = k < agora
		var cor := Hud.GOLD if k == agora else (Hud.WHITE if feito else Hud.DIM)
		h.draw_rect(Rect2(x, y, w - 10, 5), Hud.GOLD if k == agora else Color(1, 1, 1, 0.55 if feito else 0.16))
		h.text(Vector2(x, y + 28), nomes[k], 24, cor, "destaque", -1, 0, w - 20)
		for e: Dictionary in r.historia:
			if e["fase"] == nomes[k]:
				h.text(Vector2(x, y + 58), "%dº na série %d  ·  %s" % [e["pos"], e["serie"], e["txt"]] if int(e["serie"]) > 0 else "%dº  ·  %s" % [e["pos"], e["txt"]], 19, Hud.WHITE, "texto_forte", -1, 0, w - 20)
		if k == agora and g.state == "caminho":
			h.text(Vector2(x, y + 58), "Você descansa" if r.minha < 0 else ("Série %d de %d" % [r.minha + 1, r.series.size()] if r.series.size() > 1 else "Vale medalha"), 19, Hud.GOLD, "texto_forte", -1, 0, w - 20)


static func caminho(g: Node, h: Hud) -> void:
	var r: Percurso = g.route
	Ui.shade(h, 0.40)
	Ui.veil(h, h.W, 0.90)
	var top := Ui.head(h, g.base_ev["prova"], "%s  ·  %s" % [r.fase()[0], r.regra()])
	trilho(g, h, top)
	var y := top + 96.0
	var n := r.series.size()
	var duelos: bool = (r.series[0] as Array).size() == 2
	var cols := mini(n, 4 if duelos or n > 9 else 3)
	var por := ceili(n / float(cols))
	var cw := (h.W - M * 2.0 - 18.0 * (cols - 1)) / cols
	var alto := (h.H - y - 104.0) / por
	for s in n:
		var c := Vector2(M + (s % cols) * (cw + 18.0), y + (s / cols) * alto)
		var gente: Array = (r.series[s] as Array).duplicate()
		gente.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["forca"]) > float(b["forca"]))
		var minha: bool = s == r.minha
		var caixa := alto - (8.0 if duelos else 14.0)
		h.draw_rect(Rect2(c, Vector2(cw, caixa)), Color(Hud.NAVY, 0.72))
		h.draw_rect(Rect2(c, Vector2(cw, 4) if not duelos else Vector2(4, caixa)), Hud.GOLD if minha else Color(1, 1, 1, 0.2))
		var cab := 0.0 if duelos and n > 1 else 48.0
		if cab > 0.0:
			h.text(c + Vector2(16, 24), ("Série %d" % (s + 1)) + ("  ·  a sua" if minha else "") if n > 1 else "Finalistas", 21, Hud.GOLD if minha else Hud.DIM, "destaque", -1)
			if n <= 9:
				h.text(c + Vector2(cw - 16, 24), r.coluna(), 17, Hud.DIM, "texto_forte", 1)
		var rh := minf(42.0, (caixa - cab - (0.0 if duelos else 6.0)) / gente.size())
		for k in gente.size():
			var p: Dictionary = gente[k]
			var cy := c.y + cab + rh * (k + 0.5)
			var eu: bool = p.get("eu", false)
			if eu:
				h.draw_rect(Rect2(c.x, cy - rh * 0.5, cw, rh), Color(Hud.GOLD, 0.20))
			h.flag(p["pais"], Rect2(c.x + 16, cy - rh * 0.33, rh * 0.90, rh * 0.66))
			h.text(Vector2(c.x + 28 + rh * 0.90, cy), p["time"] if p.has("time") else Person.full(p), rh * 0.56, Hud.GOLD if eu else Hud.WHITE, "texto_forte", -1, 0, cw - rh - 150)
			var ano := r.temporada(p)
			if ano != "":
				h.text(Vector2(c.x + cw - 16, cy), ano, rh * 0.56, Hud.GOLD if eu else Hud.DIM.lightened(0.25), "numero", 1)
			else:
				# sem marca nem nota: a posição no ranking dá a medida do favoritismo
				h.text(Vector2(c.x + cw - 16, cy), "%dº" % r.ranking(p), rh * 0.56, Hud.GOLD if eu else Hud.DIM.lightened(0.25), "numero", 1)
	Ui.foot(h, "{ok} " + ("Segue para a próxima fase" if r.minha < 0 else "Disputa") + "     {x} Simula     {back} Sai")


static func fase(g: Node, h: Hud) -> void:
	var r: Percurso = g.route
	Ui.shade(h, 0.34)
	Ui.veil(h, h.W, 0.90)
	var ult: Dictionary = r.historia[-1] if not r.historia.is_empty() else {}
	var passou: bool = not r.eliminado
	var top := Ui.head(h, "Você avança" if passou else "Fim do caminho", "%s  ·  %s" % [g.base_ev["prova"], ult.get("fase", "")])
	trilho(g, h, top)
	var y := top + 100.0
	var linhas: Array = r.tabela.duplicate()
	# quem passou primeiro, por marca; depois os eliminados
	linhas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["vaga"] != "") != (b["vaga"] != ""):
			return a["vaga"] != ""
		if int(a["pos"]) != int(b["pos"]) and str(g.base_ev.get("un", "")) == "":
			return int(a["pos"]) < int(b["pos"])
		return r.tabela_melhor(a, b))
	var cols := 2 if linhas.size() <= 24 else 3
	var por := ceili(linhas.size() / float(cols))
	var cw := (h.W - M * 2.0 - 26.0 * (cols - 1)) / cols
	var rh := minf(40.0, (h.H - y - 96.0) / por)
	for k in linhas.size():
		var l: Dictionary = linhas[k]
		var p: Dictionary = l["p"]
		var x := M + (k / por) * (cw + 26.0)
		var cy := y + (k % por + 0.5) * rh
		var eu: bool = p.get("eu", false)
		var viva: bool = l["vaga"] != ""
		if eu:
			h.draw_rect(Rect2(x - 8, cy - rh * 0.5, cw + 8, rh - 2), Color(Hud.GOLD, 0.24))
		var cor := Hud.GOLD if eu else (Hud.WHITE if viva else Hud.DIM)
		h.text(Vector2(x + 14, cy), str(k + 1), rh * 0.54, cor, "numero")
		h.flag(p["pais"], Rect2(x + 36, cy - rh * 0.31, rh * 0.86, rh * 0.62))
		h.text(Vector2(x + 48 + rh * 0.86, cy), p["time"] if p.has("time") else Person.full(p), rh * 0.52, cor, "texto_forte", -1, 0, cw * 0.52)
		h.text(Vector2(x + cw - 104, cy), str(l["txt"]), rh * 0.54, cor, "numero", 1)
		h.text(Vector2(x + cw - 64, cy), "S%d" % (int(l["serie"]) + 1), rh * 0.42, Hud.DIM, "texto_forte")
		h.text(Vector2(x + cw - 20, cy), str(l["vaga"]), rh * 0.56, Hud.TEAL, "destaque")
	Ui.foot(h, "{ok} " + ("Próxima fase" if passou else "Classificação geral"))
