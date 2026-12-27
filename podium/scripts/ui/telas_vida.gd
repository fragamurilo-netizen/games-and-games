class_name TelasVida
extends RefCounted
## Telas do modo carreira: quem começa, o painel da temporada, o treino, o que acontece fora da prova e a despedida.

const M := Ui.M
const IDADES := [16, 17, 18, 19, 20, 21, 22]
const TRACOS := ["calmo", "explosivo", "showman", "timido", "focado", "brincalhao", "frio", "emotivo"]
const TIPO := {"N": "Nacional", "E": "Circuito", "C": "Continental", "M": "Mundial", "J": "Jogos", "F": "Final"}

static var nova := {"esporte": 0, "prova": 0, "pais": "BRA", "idade": 2, "atleta": 0, "traco": 0}
static var aviso := ""
static var aviso_t := 0.0


# ------------------------------------------------------------------ escolhas do começo

static func esportes(g: Node) -> Array:
	return g.filters().slice(1)


static func provas(g: Node) -> Array:
	var e: String = esportes(g)[clampi(int(nova["esporte"]), 0, esportes(g).size() - 1)]
	return DB.sports.filter(func(x: Dictionary) -> bool: return x["esporte"] == e)


static func prova(g: Node) -> Dictionary:
	var l := provas(g)
	return l[clampi(int(nova["prova"]), 0, l.size() - 1)]


## Atletas que o jogador já criou e que podem ocupar esta vaga: [nome, ficha]. O primeiro é um nome sorteado.
static func atletas(g: Node) -> Array:
	var sx := str(prova(g)["sexo"])
	var out := [["Um nome novo", {}]]
	for s: String in PlayerLooks.SLOTS:
		var c := PlayerLooks.read(s)
		if not c.is_empty() and (sx == "x" or s.left(1) == sx):
			out.append([Person.full(c), c])
	return out


static func linhas(g: Node) -> Array:
	var p := prova(g)
	return [["Esporte", str(esportes(g)[int(nova["esporte"])])], ["Prova", "%s, %s" % [p["prova"], TelasProvas.SEX[p["sexo"]]]], ["País", str(DB.country(nova["pais"])["nome"])],
		["Atleta", str(atletas(g)[mini(int(nova["atleta"]), atletas(g).size() - 1)][0])], ["Idade", "%d anos" % IDADES[nova["idade"]]], ["Jeito", str(Person.TRACO_TXT[TRACOS[nova["traco"]]][1 if p["sexo"] == "f" else 0])], ["Começar a carreira", ""]]


static func muda(g: Node, i: int, d: int) -> void:
	match i:
		0:
			nova["esporte"] = posmod(int(nova["esporte"]) + d, esportes(g).size())
			nova["prova"] = 0
			nova["atleta"] = 0
		1:
			nova["prova"] = posmod(int(nova["prova"]) + d, provas(g).size())
			nova["atleta"] = 0
		2:
			var k := 0
			for j in DB.ordem.size():
				if DB.ordem[j]["cod"] == nova["pais"]:
					k = j
			nova["pais"] = DB.ordem[posmod(k + d, DB.ordem.size())]["cod"]
		3: nova["atleta"] = posmod(int(nova["atleta"]) + d, atletas(g).size())
		4: nova["idade"] = clampi(int(nova["idade"]) + d, 0, IDADES.size() - 1)
		5: nova["traco"] = posmod(int(nova["traco"]) + d, TRACOS.size())


static func comeca(g: Node) -> void:
	var c: Dictionary = (atletas(g)[mini(int(nova["atleta"]), atletas(g).size() - 1)][1] as Dictionary).duplicate(true)
	if c.is_empty():
		c = {"traco": TRACOS[nova["traco"]]}
	VidaAtleta.nova(prova(g), nova["pais"], IDADES[nova["idade"]], c)


static func criar(g: Node, h: Hud) -> void:
	Ui.veil(h, h.W * 0.62)
	var top := Ui.head(h, "Nova carreira", "Escolha quem começa em 2025. O objetivo é chegar aos Jogos, e voltar.", "carreira")
	var w := minf(700.0, h.W * 0.48)
	var l := linhas(g)
	var rh := minf(62.0, (h.H - top - 130.0) / l.size())
	Ui.pick(h, "vidanova", Rect2(M - 20, top + g.sel * rh, w + 20, rh - 6))
	for i in l.size():
		var r := Rect2(M - 20, top + i * rh, w + 20, rh - 6)
		var on: bool = i == g.sel
		var c := Ui.row(h, r, on, str(i))
		h.text(Vector2(M, r.get_center().y + 1), l[i][0], 26, c, "destaque" if i == l.size() - 1 else "texto_forte", -1)
		if l[i][1] != "":
			h.text(Vector2(r.end.x - (52 if on else 24), r.get_center().y + 1), l[i][1], 26, c, "destaque", 1, 0, w * 0.62)
			if on:
				h.arrow(Vector2(r.end.x - 24, r.get_center().y), "▶", 8, c)
				h.arrow(Vector2(r.end.x - 52 - minf(w * 0.62, h.text_w(l[i][1], 26, "destaque")) - 20, r.get_center().y), "◀", 8, c)
				h.clickables.append([Rect2(r.end.x - 60, r.position.y, 60, r.size.y), "mais"])
	var trad := DB.tradicao(prova(g), nova["pais"])
	var tx := "%s é potência nesta prova: a seletiva nacional é uma das mais duras do mundo." if trad > 0.7 else ("%s tem tradição aqui, e a cobrança vem junto." if trad > 0.25 else "%s nunca teve um grande nome nesta prova. Pode ser você.")
	h.para(Vector2(M, top + l.size() * rh + 14), tx % DB.country(nova["pais"])["nome"], 21, w, Hud.DIM.lightened(0.2))
	Ui.foot(h, "{up}{down} escolhe     {left}{right} muda     {ok} confirma     {back} volta")


# ------------------------------------------------------------------ painel da temporada

static func acoes(v: VidaAtleta) -> Array:
	if v.d["fim"]:
		return [["Linha do tempo", "tempo"], ["Começar outra carreira", "nova"], ["Voltar", "volta"]]
	var a := v.agora()
	var o := []
	var q := v.vaga()
	if q[0]:
		o.append(["Competir: %s" % a["nome"], "compete"])
		if int(v.d["blocos"]) > 0:
			o.append(["Treinar   ·   %s" % ("%d blocos livres" % v.d["blocos"] if int(v.d["blocos"]) > 1 else "1 bloco livre"), "treino"])
		o.append(["Ficar de fora e descansar", "pula"])
	else:
		if int(v.d["blocos"]) > 0:
			o.append(["Treinar   ·   %s" % ("%d blocos livres" % v.d["blocos"] if int(v.d["blocos"]) > 1 else "1 bloco livre"), "treino"])
		o.append(["Seguir em frente", "pula"])
	o.append(["Linha do tempo", "tempo"])
	o.append(["Encerrar a carreira", "encerra"])
	o.append(["Voltar", "volta"])
	return o


static func _barra(h: Hud, x: float, y: float, w: float, nome: String, v: float, c: Color, txt := "") -> void:
	h.text(Vector2(x, y), nome, 19, Hud.DIM.lightened(0.2), "texto_forte", -1)
	h.text(Vector2(x + w, y), txt if txt != "" else str(roundi(v * 100.0)), 19, Hud.WHITE, "numero", 1)
	h.draw_rect(Rect2(x, y + 15, w, 5), Color(1, 1, 1, 0.14 * h.al))
	h.draw_rect(Rect2(x, y + 15, w * clampf(h.glide("vd" + nome, v), 0, 1), 5), Color(c, h.al))


static func painel(g: Node, h: Hud) -> void:
	var v := VidaAtleta.atual
	if v == null:
		return
	var p: Dictionary = v.d["p"]
	var ev := v.ev()
	Ui.veil(h, h.W * 0.52)
	h.grad(Rect2(h.W * 0.62, 0, h.W * 0.38, h.H), Color(Ui.INK, 0), Color(Ui.INK, 0.94))
	# quem é
	h.flag(v.d["pais"], Rect2(M, 58, 74, 55))
	h.text(Vector2(M + 94, 74), Person.full(p), 42, Hud.WHITE, "cartaz", -1, 0, h.W * 0.40)
	h.text(Vector2(M + 94, 110), "%s  ·  %d anos  ·  %dº do mundo" % [ev["prova"], v.idade(), v.ranking()], 22, Hud.DIM.lightened(0.25), "texto_forte", -1, 0, h.W * 0.42)
	# calendário do ano
	var w := minf(600.0, h.W * 0.40)
	var y := 160.0
	h.text(Vector2(M, y), "Temporada %d" % v.d["ano"] if not v.d["fim"] else "Carreira encerrada", 24, Hud.GOLD, "destaque", -1)
	y += 26.0
	if not v.d["fim"]:
		var l := v.ano_todo()
		for i in l.size():
			var r := Rect2(M - 14, y, w + 14, 40)
			var foi: bool = i < int(v.d["etapa"])
			var agora: bool = i == int(v.d["etapa"])
			if agora:
				h.rect(r, Color(Hud.GOLD, 0.18), 10)
				h.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(Hud.GOLD, h.al))
			var c := Hud.WHITE if agora else (Hud.DIM if foi else Hud.WHITE.darkened(0.15))
			h.text(Vector2(M, y + 21), str(l[i]["mes"]).capitalize().left(3), 18, Hud.DIM, "texto_forte", -1)
			h.text(Vector2(M + 60, y + 21), l[i]["nome"], 22, c, "texto_forte", -1, 0, w - 220)
			var fim := ""
			if foi:
				fim = "não foi"
				for q: Dictionary in v.d["res"]:
					if int(q["ano"]) == int(v.d["ano"]) and str(q["nome"]) == str(l[i]["nome"]):
						fim = "%dº" % int(q["pos"]) if int(q["pos"]) > 0 else "sem marca"
						if int(q["pos"]) in [1, 2, 3]:
							h.medal(Vector2(M + w - 74, y + 20), int(q["pos"]) - 1, 12)
			h.text(Vector2(M + w - 12, y + 21), fim if foi else TIPO[l[i]["tipo"]], 19, Hud.WHITE if foi else (Hud.GOLD if l[i]["tipo"] in ["M", "J"] else Hud.DIM), "texto_forte", 1)
			y += 43.0
		var q := v.vaga()
		if str(q[1]) != "":
			h.text(Vector2(M, y + 14), q[1], 19, Hud.TEAL.lightened(0.2) if q[0] else Hud.CORAL.lightened(0.25), "texto_forte", -1, 0, w)
		y += 32.0
	# o que fazer
	var a := acoes(v)
	var rh := minf(50.0, (h.H - 116.0 - y) / a.size())
	Ui.pick(h, "vida", Rect2(M - 20, y + g.sel * rh, w + 20, rh - 5))
	for i in a.size():
		var r := Rect2(M - 20, y + i * rh, w + 20, rh - 5)
		var c := Ui.row(h, r, i == g.sel, str(i))
		h.text(Vector2(M, r.get_center().y + 1), a[i][0], minf(25.0, rh * 0.52), c, "destaque", -1, 0, w - 20)
	# corpo, cabeça e medalhas, à direita
	var x := h.W - M - 330.0
	var yy := 74.0
	h.text(Vector2(x, yy), "Como você está", 22, Hud.GOLD, "destaque", -1)
	yy += 34.0
	var e := float(v.d["energia"])
	_barra(h, x, yy, 330, "Energia", e, Hud.CORAL if e < 0.35 else Hud.TEAL)
	_barra(h, x, yy + 40, 330, "Forma", float(v.d["forma"]) * 0.5 + 0.5, Hud.TEAL)
	_barra(h, x, yy + 80, 330, "Confiança", float(v.d["moral"]), Hud.TEAL)
	_barra(h, x, yy + 120, 330, "Torcida", float(v.d["torcida"]) / 100.0, Hud.GOLD)
	yy += 164.0
	var les: Dictionary = v.d["lesao"]
	if not les.is_empty():
		h.text(Vector2(x, yy), "Lesão %s  ·  %s" % [les["onde"], "não pode competir" if float(les["peso"]) > 0.75 else "compete com dor"], 19, Hud.CORAL.lightened(0.25), "texto_forte", -1, 0, 330)
		yy += 30.0
	yy += 8.0
	h.text(Vector2(x, yy), "Seus fundamentos", 22, Hud.GOLD, "destaque", -1)
	yy += 32.0
	var q := v.pessoa()
	for f: Array in Atributos.lista(q, 6 if h.H > 820.0 else 4):
		_barra(h, x, yy, 330, f[1], float(f[3]), Hud.CHALK)
		yy += 37.0
	yy += 12.0
	h.text(Vector2(x, yy), "Medalhas", 22, Hud.GOLD, "destaque", -1)
	yy += 32.0
	for t: Array in [["J", "Jogos"], ["M", "Mundiais"], ["C", "Continentais"], ["E", "Circuito"]]:
		var m := v.medalhas(t[0])
		if t[0] == "E":
			var mf := v.medalhas("F")
			for k in 3:
				m[k] += mf[k]
		h.text(Vector2(x, yy), t[1], 19, Hud.DIM.lightened(0.2), "texto_forte", -1)
		for k in 3:
			h.medal(Vector2(x + 160 + k * 62, yy), k, 11)
			h.text(Vector2(x + 178 + k * 62, yy + 1), str(m[k]), 21, Hud.WHITE if m[k] > 0 else Hud.DIM, "numero", -1)
		yy += 31.0
	if aviso_t > 0.0 and aviso != "":
		var aw := minf(h.W * 0.5, h.text_w(aviso, 23, "texto_forte") + 70.0)
		h.slab(Rect2(h.W * 0.5 - aw * 0.5, 24, aw, 52), Color(Ui.INK, 0.96), 16)
		h.text(Vector2(h.W * 0.5, 51), aviso, 23, Hud.WHITE, "texto_forte", 0, 0, aw - 40)
	if g.state != "vida_evento":
		Ui.foot(h, "{up}{down} escolhe     {ok} confirma     {back} volta")


static func treino(g: Node, h: Hud) -> void:
	var v := VidaAtleta.atual
	Ui.veil(h, h.W * 0.60)
	var top := Ui.head(h, "Treino", "%s em %s. Você tem %s." % [v.agora()["nome"], v.agora()["mes"], "%d blocos" % v.d["blocos"] if int(v.d["blocos"]) != 1 else "1 bloco"], "carreira")
	var w := minf(720.0, h.W * 0.50)
	var rh := minf(82.0, (h.H - top - 200.0) / VidaAtleta.TREINOS.size())
	Ui.pick(h, "vtreino", Rect2(M - 20, top + g.sel * rh, w + 20, rh - 8))
	for i in VidaAtleta.TREINOS.size():
		var t: Array = VidaAtleta.TREINOS[i]
		var r := Rect2(M - 20, top + i * rh, w + 20, rh - 8)
		var on: bool = i == g.sel
		var c := Ui.row(h, r, on, str(i))
		h.text(Vector2(M, r.position.y + rh * 0.30), t[0], 27, c, "destaque", -1)
		h.text(Vector2(M, r.position.y + rh * 0.64), t[2], 19, Color(c, 0.75), "texto", -1, 0, w - 130)
		h.text(Vector2(r.end.x - 22, r.get_center().y), "%+d energia" % roundi(-float(t[3]) * 100.0), 20, c, "numero", 1)
	var y := top + VidaAtleta.TREINOS.size() * rh + 22.0
	var e := float(v.d["energia"])
	_barra(h, M, y, w, "Energia", e, Hud.CORAL if e < 0.35 else Hud.TEAL)
	if e < 0.45:
		h.text(Vector2(M, y + 44), "Treinar assim rende menos e pode machucar.", 20, Hud.CORAL.lightened(0.25), "texto_forte", -1)
	elif aviso != "" and aviso_t > 0.0:
		h.text(Vector2(M, y + 44), aviso, 21, Hud.WHITE, "texto_forte", -1, 0, w)
	Ui.foot(h, "{up}{down} escolhe     {ok} treina     {back} volta")


static func evento(g: Node, h: Hud) -> void:
	var v := VidaAtleta.atual
	var e := v.evento()
	Ui.shade(h, 0.55)
	var w := minf(860.0, h.W - 2.0 * M)
	var x := (h.W - w) * 0.5
	if e.is_empty():
		return
	var n: int = e[2].size()
	var hh := 250.0 + n * 66.0
	var y := (h.H - hh) * 0.5 - 20.0
	h.slab(Rect2(x, y, w, hh), Color(Ui.INK, 0.97), 34)
	h.draw_rect(Rect2(x, y, 6, 60), Hud.GOLD)
	h.text(Vector2(x + 34, y + 42), "Fora da prova", 24, Hud.GOLD, "destaque", -1)
	h.para(Vector2(x + 34, y + 72), e[1], 30, w - 68, Hud.WHITE, "destaque")
	var yy := y + hh - n * 66.0 - 22.0
	Ui.pick(h, "vev", Rect2(x + 24, yy + g.sel * 66.0, w - 48, 58))
	for i in n:
		var r := Rect2(x + 24, yy + i * 66.0, w - 48, 58)
		var c := Ui.row(h, r, i == g.sel, str(i))
		h.text(Vector2(x + 48, r.get_center().y + 1), e[2][i][0], 26, c, "destaque", -1, 0, w - 96)
	Ui.foot(h, "{up}{down} escolhe     {ok} responde")


static func tempo(g: Node, h: Hud) -> void:
	var v := VidaAtleta.atual
	Ui.shade(h, 0.88)
	var p: Dictionary = v.d["p"]
	var top := Ui.head(h, Person.full(p), v.ficha()["texto"], "carreira")
	var l: Array = v.d["diario"]
	var rh := 36.0
	var cabe := int((h.H - top - 120.0) / rh)
	g._rola = clampi(g._rola, 0, maxi(0, l.size() - cabe))
	var w := h.W * 0.56
	var ano := 0
	for k in mini(cabe, l.size()):
		var e: Array = l[k + g._rola]
		var y := top + 10.0 + k * rh
		if int(e[0]) != ano:
			ano = int(e[0])
			h.text(Vector2(M, y), str(ano), 24, Hud.GOLD, "numero", -1)
		if int(e[2]) > 0:
			h.medal(Vector2(M + 88, y), int(e[2]) - 1, 13)
		else:
			h.draw_circle(Vector2(M + 88, y), 4.5, Hud.DIM)
		h.text(Vector2(M + 114, y), e[1], 22, Hud.WHITE if int(e[2]) > 0 else Hud.CHALK.darkened(0.1), "texto_forte" if int(e[2]) > 0 else "texto", -1, 0, w - 120)
	Ui.scroll(h, M + w + 6, top, cabe * rh, g._rola, cabe, l.size())
	# o ranking do momento
	var x := M + w + 50.0
	var rw := h.W - x - M
	h.text(Vector2(x, top + 10), "Ranking mundial", 24, Hud.GOLD, "destaque", -1)
	var t := v.tabela(12)
	var minha := v.ranking()
	for i in t.size():
		_pos(h, x, top + 48.0 + i * 36.0, rw, i + 1, t[i])
	if minha > 12:
		_pos(h, x, top + 58.0 + 12 * 36.0, rw, minha, {"nome": Person.full(p), "cod": v.d["pais"], "pontos": float(v.meus_pontos()), "eu": true})
	Ui.foot(h, "{up}{down} rola     {back} volta")


static func _pos(h: Hud, x: float, y: float, w: float, i: int, q: Dictionary) -> void:
	var c := Hud.GOLD if q["eu"] else Hud.WHITE
	if q["eu"]:
		h.draw_rect(Rect2(x - 8, y - 17, w + 8, 34), Color(Hud.GOLD, 0.14))
	h.text(Vector2(x + 32, y), str(i), 21, c, "numero", 1)
	h.flag(q["cod"], Rect2(x + 44, y - 11, 32, 23))
	h.text(Vector2(x + 88, y), q["nome"], 21, c, "texto_forte", -1, 0, w - 160)
	h.text(Vector2(x + w - 6, y), str(roundi(float(q["pontos"]))), 20, c, "numero", 1)


## Depois da prova, no pé da tela de resultado: o que ela valeu para a carreira.
static func saldo(h: Hud, r: Dictionary) -> void:
	if r.is_empty():
		return
	var s := "+%d pontos   ·   %dº do ranking mundial" % [r["pontos"], r["ranking"]]
	var w := h.text_w(s, 24, "texto_forte") + 60.0
	h.slab(Rect2(h.W - M - w, 40, w, 50), Color(Ui.INK, 0.92), 16)
	h.text(Vector2(h.W - M - w * 0.5, 66), s, 24, Hud.GOLD, "texto_forte", 0)
