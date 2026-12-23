class_name Telas
extends RefCounted
## O conteúdo de cada tela do menu.

var j: Jogo
var m: Menu
var _rasc := {}                       # surfista em criação
var _pr := {}                         # prancha em criação
var _cfg := {"rivais": 1, "tempo": 1, "onda": 1.0, "hora": 1, "ceu": 0, "vento": 1, "mare": 1, "comeca": 0}
const HORAS := [["Nascer do sol", 6.3], ["Manhã", 9.2], ["Meio-dia", 12.0], ["Tarde", 15.6], ["Pôr do sol", 17.7], ["Noite de lua", 21.5]]
const CEUS := [["Aberto", 0.25, 0.0], ["Nuvens", 0.5, 0.0], ["Nublado", 0.85, 0.12], ["Chuva", 0.9, 0.55], ["Temporal", 1.0, 0.95]]
const VENTOS := [["Terral forte", 7.0], ["Terral", 3.0], ["Sem vento", 0.3], ["Maral", -3.5]]
const TEMPOS := [["3 min", 180.0], ["5 min", 300.0], ["10 min", 600.0], ["20 min", 1200.0], ["30 min (oficial)", 1800.0]]
const PAIS := {"BRA": "Brasil", "HAV": "Havaí", "EUA": "Estados Unidos", "AUS": "Austrália", "JAP": "Japão", "ITA": "Itália", "FRA": "França", "CAN": "Canadá", "AFS": "África do Sul", "POR": "Portugal", "ESA": "El Salvador", "INA": "Indonésia", "FIJ": "Fiji", "ESP": "Espanha", "PER": "Peru", "MEX": "México", "CRC": "Costa Rica", "CHI": "Chile", "ARG": "Argentina"}


func b(t: String, f: Callable, mais := {}) -> Dictionary:
	var d := {"k": "b", "t": t, "f": f}
	d.merge(mais)
	return d


func e(t: String, op: Array, i: int, f: Callable) -> Dictionary:
	return {"k": "e", "t": t, "op": op, "i": clampi(i, 0, op.size() - 1), "f": f}


func r(t: String, v: float, mi: float, ma: float, passo: float, f: Callable, fmt := Callable()) -> Dictionary:
	var d := {"k": "r", "t": t, "v": clampf(v, mi, ma), "min": mi, "max": ma, "passo": passo, "f": f}
	if fmt.is_valid():
		d["fmt"] = fmt
	return d


func s(t: String) -> Dictionary:
	return {"k": "s", "t": t}


# ------------------------------------------------------------------ início

func inicio() -> Dictionary:
	var it := [
		b("Circuito mundial", func() -> void: m.abrir(circuito()), {"sub": "Catorze etapas, um título"}),
		b("Bateria", func() -> void: m.abrir(picos("bateria")), {"sub": "Escolha o pico e os adversários"}),
		b("Free surf", func() -> void: m.abrir(picos("livre")), {"sub": "O mar do jeito que você quiser"}),
		b("A ilha", func() -> void: m.abrir(picos("praia")), {"sub": "Comece na areia, passe na loja, entre no mar"}),
		b("Escola", func() -> void: j.escola(), {"sub": "Controle completo em oito lições"}),
		b("Surfistas", func() -> void: _abre_surfistas(), {"sub": "O elenco e os seus"}),
		b("Pranchas", func() -> void: _abre_quiver(), {"sub": "Seu quiver e o shaper"}),
		b("Ajustes", func() -> void: m.abrir(ajustes()), {"sub": "Som, imagem e jogo"}),
		b("Sair", func() -> void: m.perguntar("Sair do jogo", "Seu progresso já está salvo.", "Sair", func() -> void:
			Perfil.salvar()
			j.get_tree().quit()), {"sub": ""}),
	]
	return {"id": "inicio", "titulo": "", "itens": it, "inicio": true, "painel": _p_inicio, "ao_voltar": func() -> void: m.fundo(null)}


func _p_inicio(c: Menu, q: Rect2, a: float) -> void:
	if not Circuito.ativa() or Circuito.t().get("fim", false):
		return
	# próxima etapa do circuito, no canto
	var p := Circuito.pico()
	var w := 400.0
	var o := Vector2(q.end.x - w, q.end.y - 128)
	Tema.caixa(c, Rect2(o, Vector2(w, 128)), Color(Tema.TINTA, 0.74 * a), 4)
	c.draw_rect(Rect2(o, Vector2(5, 128)), Color(Tema.CORAL, a))
	c.rotulo(o + Vector2(26, 34), "Etapa %d de %d" % [int(Circuito.t()["etapa"]) + 1, Dados.picos.size()], Color(Tema.CINZA, a))
	Tema.texto(c, o + Vector2(26, 76), str(p["nome"]).to_upper(), "tit", 40, Color(Tema.ESPUMA, a))
	var rk := Circuito.ranking()
	Tema.texto(c, o + Vector2(26, 106), "%s · %dº no ranking" % [Circuito.FASES[Circuito.t()["chave"]["fase"]], rk.find("eu") + 1], "txt", 19, Color(Tema.CINZA, a))


# ------------------------------------------------------------------ picos

func picos(modo: String) -> Dictionary:
	var it := []
	var sel := 0
	for i in Dados.picos.size():
		var p: Dictionary = Dados.picos[i]
		if p["id"] == Perfil.d["pico"]:
			sel = i
		it.append(b(str(p["nome"]), func() -> void: m.abrir(preparar(modo, p)), {"num": i + 1, "estrelas": Desafios.feitos(p["id"])}))
	return {"id": "picos", "titulo": {"bateria": "Bateria", "livre": "Free surf", "praia": "A ilha"}[modo], "sub": "Escolha o pico", "itens": it, "sel": sel, "painel": _p_pico,
		"ao_mudar": func(i: int) -> void: m.fundo(m.foto("pico_" + str(Dados.picos[i]["id"]))), "largura": 520.0, "veu": 0.90}


func _p_pico(c: Menu, q: Rect2, a: float) -> void:
	var p: Dictionary = Dados.picos[int(c.tela()["sel"])]
	_ficha_pico(c, q, a, p)


func _ficha_pico(c: Menu, q: Rect2, a: float, p: Dictionary) -> void:
	var w := 520.0
	var o := Vector2(q.end.x - w, q.end.y - 470)
	Tema.caixa(c, Rect2(o, Vector2(w, 470)), Color(Tema.TINTA, 0.82 * a), 6)
	Tema.texto(c, o + Vector2(32, 62), str(p["nome"]).to_upper(), "tit", 54, Color(Tema.ESPUMA, a))
	Tema.texto(c, o + Vector2(33, 92), str(p["lugar"]), "txt", 20, Color(Tema.CINZA, a))
	c.paragrafo(o + Vector2(33, 128), w - 66, str(p["texto"]), 19, Color(Tema.ESPUMA, 0.9 * a), 4)
	var y := 232.0
	c.dado(o + Vector2(33, y), "Tamanho", ("%.1f" % float(p["altura"])).replace(".", ","), "m", a)
	c.dado(o + Vector2(163, y), "Período", "%d" % int(p["periodo"]), "s", a)
	c.dado(o + Vector2(283, y), "Quebra para", "Esquerda" if int(p["lado"]) > 0 else "Direita", "", a)
	c.rotulo(o + Vector2(33, y + 82), "Fundo", Color(Tema.CINZA, a))
	Tema.texto(c, o + Vector2(33, y + 108), str(p["fundo_txt"]), "cond", 21, Color(Tema.ESPUMA, a))
	c.rotulo(o + Vector2(283, y + 82), "Perigo", Color(Tema.CINZA, a))
	for i in 5:
		c.draw_rect(Rect2(o + Vector2(283 + i * 30, y + 96), Vector2(24, 7)), Color(Tema.PERIGO if i < int(p["perigo"]) else Color(Tema.ESPUMA, 0.16), a if i < int(p["perigo"]) else 0.16 * a))
	c.rotulo(o + Vector2(33, y + 146), "Melhor swell", Color(Tema.CINZA, a))
	Tema.texto(c, o + Vector2(33, y + 172), str(p["melhor"]), "cond", 21, Color(Tema.ESPUMA, a))
	var rec: Dictionary = Perfil.d["recordes"].get(p["id"], {})
	c.rotulo(o + Vector2(33, y + 208) if false else o + Vector2(33, y + 206), "Seu recorde" if not rec.is_empty() else "Você ainda não surfou aqui", Color(Tema.LAGOA, a))
	if not rec.is_empty():
		Tema.texto(c, o + Vector2(140, y + 208), ("%.2f na onda · %.2f na bateria · %.1f s de tubo" % [float(rec.get("nota", 0)), float(rec.get("total", 0)), float(rec.get("tubo", 0))]).replace(".", ","), "cond", 19, Color(Tema.ESPUMA, a))


func preparar(modo: String, p: Dictionary) -> Dictionary:
	var it := []
	if modo == "bateria":
		it.append(b("Entrar na água", func() -> void: _vai(modo, p), {"dir": "→"}))
		it.append(e("Adversários", ["1", "2", "3"], int(_cfg["rivais"]) - 1, func(i: int) -> void: _cfg["rivais"] = i + 1))
		it.append(e("Duração", TEMPOS.map(func(x: Array) -> String: return x[0]), _cfg["tempo"], func(i: int) -> void: _cfg["tempo"] = i))
	elif modo == "livre":
		it.append(b("Entrar na água", func() -> void: _vai(modo, p), {"dir": "→"}))
		it.append(e("Companhia no pico", ["Sozinho", "1 surfista", "2 surfistas", "3 surfistas"], int(_cfg.get("companhia", 1)), func(i: int) -> void: _cfg["companhia"] = i))
	else:
		it.append(b("Ir para a praia", func() -> void: _vai(modo, p), {"dir": "→"}))
	it.append(s("Mar"))
	it.append(r("Tamanho da onda", _cfg["onda"], 0.5, 1.5, 0.05, func(v: float) -> void: _cfg["onda"] = v, func(v: float) -> String: return ("%.1f m" % (float(p["altura"]) * v)).replace(".", ",")))
	it.append(e("Vento", VENTOS.map(func(x: Array) -> String: return x[0]), _cfg["vento"], func(i: int) -> void: _cfg["vento"] = i))
	it.append(e("Maré", ["Seca", "Meia", "Cheia"], _cfg["mare"], func(i: int) -> void: _cfg["mare"] = i))
	it.append(s("Céu"))
	it.append(e("Hora", HORAS.map(func(x: Array) -> String: return x[0]), _cfg["hora"], func(i: int) -> void: _cfg["hora"] = i))
	it.append(e("Tempo", CEUS.map(func(x: Array) -> String: return x[0]), _cfg["ceu"], func(i: int) -> void: _cfg["ceu"] = i))
	return {"id": "preparar", "titulo": p["nome"], "sub": p["lugar"], "itens": it, "painel": func(c: Menu, q: Rect2, a: float) -> void: _p_desafios(c, q, a, p), "largura": 620.0}


func _p_desafios(c: Menu, q: Rect2, a: float, p: Dictionary) -> void:
	var w := 480.0
	var l: Array = Desafios.LISTA[p["id"]]
	var h := 74.0 + l.size() * 86.0
	var o := Vector2(q.end.x - w, q.end.y - h)
	Tema.caixa(c, Rect2(o, Vector2(w, h)), Color(Tema.TINTA, 0.82 * a), 6)
	Tema.texto(c, o + Vector2(28, 48), "DESAFIOS", "tit", 34, Color(Tema.ESPUMA, a))
	for i in l.size():
		var y := 98.0 + i * 86.0
		var ok: bool = Perfil.d["desafios"].has(Desafios.chave(p["id"], i))
		c._estrela(o + Vector2(44, y + 6), 14.0, Color(Tema.SOL, a) if ok else Color(Tema.ESPUMA, 0.2 * a), ok)
		Tema.texto(c, o + Vector2(76, y), str(l[i][0]), "cond_b", 25, Color(Tema.ESPUMA, a))
		Tema.texto(c, o + Vector2(76, y + 26), str(l[i][1]), "txt", 18, Color(Tema.CINZA, a))
		Tema.texto(c, o + Vector2(w - 28, y), "feito" if ok else "R$ " + Menu.milhar(l[i][4]), "num_m", 24, Color(Tema.LAGOA if ok else Tema.SOL, a), 1.0)


func cond_de(p: Dictionary) -> Dictionary:
	return {"altura": float(p["altura"]) * float(_cfg["onda"]), "vento": float(VENTOS[_cfg["vento"]][1]), "hora": float(HORAS[_cfg["hora"]][1]), "nuvens": float(CEUS[_cfg["ceu"]][1]), "chuva": float(CEUS[_cfg["ceu"]][2]),
		"mare": [-0.35, 0.0, 0.35][_cfg["mare"]], "semente": randi() % 999}


func _vai(modo: String, p: Dictionary) -> void:
	var c := {"pico": p["id"], "cond": cond_de(p), "titulo": p["nome"]}
	var rv := _rivais(int(_cfg["rivais"]) if modo == "bateria" else (int(_cfg.get("companhia", 1)) if modo == "livre" else 1))
	c["rivais"] = rv
	match modo:
		"bateria":
			c["modo"] = "bateria"
			c["tempo"] = TEMPOS[_cfg["tempo"]][1]
			c["cond"]["festa"] = true
		"livre":
			c["modo"] = "livre"
		"praia":
			c["modo"] = "livre"
			c["comeca"] = "praia"
	j.jogar(c)


func _rivais(n: int) -> Array:
	var f := Perfil.ficha()
	var l := Dados.surfistas.filter(func(x: Dictionary) -> bool: return x["sexo"] == f.get("sexo", "m") and x["id"] != f["id"])
	l.shuffle()
	return l.slice(0, n).map(func(x: Dictionary) -> String: return x["id"])


# ------------------------------------------------------------------ circuito

func circuito() -> Dictionary:
	if not Circuito.ativa() or Circuito.t().get("fim", false):
		var it := [b("Começar temporada", func() -> void:
			Circuito.nova(str(Perfil.d["surfista"]))
			m.pilha.pop_back()
			m.abrir(circuito()), {"dir": "→"}),
			b("Trocar de surfista", func() -> void: _abre_surfistas(), {"dir": str(Perfil.ficha()["nome"])})]
		if Circuito.t().get("fim", false):
			it.append(b("Ranking final", func() -> void: m.abrir(ranking())))
		return {"id": "circuito", "titulo": "Circuito mundial", "sub": "Catorze etapas. Quem somar mais pontos leva o título.", "itens": it, "painel": _p_calendario, "ao_voltar": func() -> void: pass}
	var p := Circuito.pico()
	var mb := Circuito.minha_bateria()
	var riv := mb.filter(func(x: String) -> bool: return x != "eu")
	var it2 := [
		b("Entrar na água", func() -> void: _bateria_circuito(), {"dir": "→"}),
		e("Duração da bateria", TEMPOS.map(func(x: Array) -> String: return x[0]), _cfg["tempo"], func(i: int) -> void: _cfg["tempo"] = i),
		b("Ranking", func() -> void: m.abrir(ranking())),
		b("Calendário", func() -> void: m.abrir({"id": "cal", "titulo": "Calendário", "sub": "Temporada %d" % int(Circuito.t()["ano"]), "itens": [b("Voltar", m.voltar)], "painel": _p_calendario})),
		b("Abandonar temporada", func() -> void: m.perguntar("Abandonar temporada", "Os pontos desta temporada serão perdidos. Dinheiro, pranchas e recordes ficam.", "Abandonar", func() -> void:
			Perfil.d["temporada"] = {}
			Perfil.salvar()
			m.voltar())),
	]
	return {"id": "circuito", "titulo": p["nome"], "sub": "Etapa %d de %d · %s" % [int(Circuito.t()["etapa"]) + 1, Dados.picos.size(), Circuito.FASES[Circuito.t()["chave"]["fase"]]], "itens": it2,
		"painel": func(c: Menu, q: Rect2, a: float) -> void: _p_bateria(c, q, a, riv), "ao_mudar": func(_i: int) -> void: m.fundo(m.foto("pico_" + str(p["id"])))}


func _bateria_circuito() -> void:
	var p := Circuito.pico()
	var riv := Circuito.minha_bateria().filter(func(x: String) -> bool: return x != "eu")
	var c := {"modo": "bateria", "pico": p["id"], "cond": Circuito.cond(), "tempo": TEMPOS[_cfg["tempo"]][1], "surfista": Circuito.t()["surfista"], "titulo": "%s · %s" % [p["nome"], Circuito.FASES[Circuito.t()["chave"]["fase"]]],
		"rivais": riv.map(func(x: String) -> Dictionary: return Circuito.ficha(x)), "ids_rivais": riv}
	j.jogar(c, true)


func _p_bateria(c: Menu, q: Rect2, a: float, riv: Array) -> void:
	var w := 500.0
	var h := 120.0 + (riv.size() + 1) * 92.0
	var o := Vector2(q.end.x - w, q.end.y - h)
	Tema.caixa(c, Rect2(o, Vector2(w, h)), Color(Tema.TINTA, 0.84 * a), 6)
	Tema.texto(c, o + Vector2(28, 50), "SUA BATERIA", "tit", 36, Color(Tema.ESPUMA, a))
	var cd := Circuito.cond()
	Tema.texto(c, o + Vector2(28, 80), ("Ondas de %.1f m, período de %d s, vento %s%s" % [cd["altura"], roundi(cd["periodo"]), "terral" if cd["vento"] > 0.5 else "maral", ", chuva" if cd["chuva"] > 0.0 else ""]).replace(".", ","), "txt", 18, Color(Tema.CINZA, a))
	var cores := ["vermelho", "azul", "branco", "amarelo"]
	var todos: Array = ["eu"] + riv
	var rk := Circuito.ranking()
	for i in todos.size():
		var f := Circuito.ficha(todos[i])
		var y := o.y + 104 + i * 92.0
		_linha_atleta(c, Rect2(o.x + 20, y, w - 40, 82), f, Tema.CAMISAS[cores[i]], "%dº · %s pontos" % [rk.find(todos[i]) + 1, Menu.milhar(int(Circuito.t()["pontos"][todos[i]]))], a, todos[i] == "eu")


func _linha_atleta(c: Menu, q: Rect2, f: Dictionary, cor: Color, sub: String, a: float, eu := false) -> void:
	Tema.caixa(c, q, Color(1, 1, 1, (0.10 if eu else 0.05) * a), 4)
	c.draw_rect(Rect2(q.position, Vector2(5, q.size.y)), Color(cor, a))
	var ft := c.foto("rosto_" + str(f["id"]))
	var x := q.position.x + 18
	if ft != null:
		var h := q.size.y
		c.draw_texture_rect_region(ft, Rect2(x, q.position.y, h, h), Rect2(ft.get_width() * 0.15, ft.get_height() * 0.25, ft.get_width() * 0.73, ft.get_height() * 0.73), Color(1, 1, 1, a))
	else:
		c.draw_circle(Vector2(x + q.size.y * 0.5, q.position.y + q.size.y * 0.5), 26, Color(Tema.LAGOA, 0.25 * a), true, -1, true)
		Tema.texto(c, Vector2(x + q.size.y * 0.5, q.position.y + q.size.y * 0.5 + 10), str(f["nome"]).left(1), "num", 30, Color(Tema.ESPUMA, a), 0.5)
	x += q.size.y + 16
	Tema.texto(c, Vector2(x, q.position.y + 36), str(f["nome"]), "cond_b", 27, Color(Tema.ESPUMA, a))
	Tema.texto(c, Vector2(x, q.position.y + 62), "%s · %s" % [PAIS.get(f.get("pais", ""), ""), sub], "txt", 17, Color(Tema.CINZA, a))


func _p_calendario(c: Menu, q: Rect2, a: float) -> void:
	var tt := Circuito.t()
	var w := 560.0
	var lin := minf(62.0, (q.size.y - 24.0) / Dados.picos.size())
	var h := lin * Dados.picos.size() + 24
	var o := Vector2(q.end.x - w, maxf(q.end.y - h, 90))
	Tema.caixa(c, Rect2(o, Vector2(w, h)), Color(Tema.TINTA, 0.84 * a), 6)
	for i in Dados.picos.size():
		var p: Dictionary = Dados.picos[i]
		var y := o.y + 12 + i * lin
		var atual: bool = not tt.is_empty() and i == int(tt["etapa"])
		if atual:
			c.draw_rect(Rect2(o.x, y, w, lin), Color(Tema.CORAL, 0.20 * a))
			c.draw_rect(Rect2(o.x, y, 5, lin), Color(Tema.CORAL, a))
		Tema.texto(c, Vector2(o.x + 44, y + 41), str(i + 1), "num_m", 30, Color(Tema.CINZA, a), 0.5)
		Tema.texto(c, Vector2(o.x + 80, y + 31), str(p["nome"]), "cond_b", 25, Color(Tema.ESPUMA, a))
		Tema.texto(c, Vector2(o.x + 80, y + 52), str(p["lugar"]), "txt", 16, Color(Tema.CINZA, a))
		if not tt.is_empty() and i < (tt["resultados"] as Array).size():
			var cp: String = tt["resultados"][i]["campeao"]
			Tema.texto(c, Vector2(o.x + w - 24, y + 39), "Você venceu" if cp == "eu" else str(Circuito.ficha(cp)["nome"]), "cond", 20, Color(Tema.SOL if cp == "eu" else Tema.CINZA, a), 1.0)
		elif atual:
			Tema.texto(c, Vector2(o.x + w - 24, y + 39), "Agora", "cond_b", 20, Color(Tema.CORAL, a), 1.0)


func ranking() -> Dictionary:
	var it := []
	var rk := Circuito.ranking()
	for i in rk.size():
		var f := Circuito.ficha(rk[i])
		it.append(b(str(f["nome"]) + ("  (você)" if rk[i] == "eu" else ""), func() -> void: pass, {"num": i + 1, "dir": Menu.milhar(int(Circuito.t()["pontos"][rk[i]])), "dir_f": "num_m", "cor": Tema.CORAL if rk[i] == "eu" else Color(0, 0, 0, 0)}))
	return {"id": "ranking", "titulo": "Ranking", "sub": "Temporada %d, depois de %d etapas" % [int(Circuito.t()["ano"]), (Circuito.t()["resultados"] as Array).size()], "itens": it, "alt": 48.0, "painel": func(c: Menu, q: Rect2, a: float) -> void:
		_ficha_atleta(c, q, a, Circuito.ficha(rk[int(c.tela()["sel"])]))}


# ------------------------------------------------------------------ surfistas

func _lista_atletas() -> Array:
	return (Perfil.d["criados"] as Array) + Dados.surfistas


func _abre_surfistas() -> void:
	j.vitrine(true)
	m.fundo(null)
	m.abrir(surfistas())


func surfistas() -> Dictionary:
	var it := [b("Criar surfista", func() -> void: _abre_criador({}), {"cor": Tema.LAGOA, "dir": "+"})]
	var l := _lista_atletas()
	var sel := 1
	var nc := (Perfil.d["criados"] as Array).size()
	for i in l.size():
		var f: Dictionary = l[i]
		if i == 0 and nc > 0:
			it.append(s("Seus surfistas"))
		if i == nc:
			it.append(s("Circuito mundial"))
		if f["id"] == Perfil.d["surfista"]:
			sel = it.size()
		it.append(b(str(f["nome"]), func() -> void:
			Perfil.d["surfista"] = f["id"]
			Perfil.d["prancha"] = -1 if int(Perfil.d["prancha"]) < 0 else Perfil.d["prancha"]
			Perfil.salvar()
			m.avisar("%s é o seu surfista" % f["nome"])
			_marca(f["id"]), {"dir": "em uso" if f["id"] == Perfil.d["surfista"] else str(f.get("pais", "")), "id": f["id"], "ficha": f}))
	var t := {"id": "surfistas", "titulo": "Surfistas", "sub": "Escolha quem vai para a água", "itens": it, "sel": sel, "alt": 48.0, "largura": 460.0, "painel": func(c: Menu, q: Rect2, a: float) -> void:
			var x: Dictionary = c.tela()["itens"][int(c.tela()["sel"])]
			if x.has("ficha"):
				_ficha_atleta(c, q, a, x["ficha"]),
		"ao_mudar": func(i: int) -> void:
			var x: Dictionary = m.tela()["itens"][i]
			if x.has("ficha"):
				j.vit.mostrar(x["ficha"], x["ficha"]["prancha"], "corpo"),
		"voltar": func() -> void:
			j.vitrine(false)
			m.pilha.pop_back()
			m.som.emit("volta")
			m._chegou()}
	t["atalhos"] = [["tubo", "Editar ou apagar", func() -> void:
		var x: Dictionary = m.tela()["itens"][int(m.tela()["sel"])]
		if x.has("ficha") and (x["ficha"] as Dictionary).get("criado", false):
			_opcoes_criado(x["ficha"])
		elif x.has("ficha"):
			m.avisar("Só os surfistas que você criou podem ser editados")]]
	return t


func _opcoes_criado(f: Dictionary) -> void:
	m.abrir({"id": "op", "titulo": f["nome"], "sub": "Surfista criado por você", "itens": [
		b("Editar", func() -> void:
			m.pilha.pop_back()
			_abre_criador(f)),
		b("Apagar", func() -> void: m.perguntar("Apagar %s" % f["nome"], "Isso não pode ser desfeito.", "Apagar", func() -> void:
			(Perfil.d["criados"] as Array).erase(f)
			if Perfil.d["surfista"] == f["id"]:
				Perfil.d["surfista"] = "medina"
			Perfil.salvar()
			m.pilha.pop_back()
			m.pilha.pop_back()
			m.abrir(surfistas())))]})


func _marca(id: String) -> void:
	for x: Dictionary in m.tela()["itens"]:
		if x.has("ficha"):
			x["dir"] = "em uso" if x["id"] == id else str(x["ficha"].get("pais", ""))


func _ficha_atleta(c: Menu, q: Rect2, a: float, f: Dictionary) -> void:
	var w := 330.0
	var o := Vector2(q.end.x - w, 100)
	Tema.caixa(c, Rect2(o, Vector2(w, 640)), Color(Tema.TINTA, 0.78 * a), 6)
	var nm := str(f["nome"]).split(" ", false, 1)
	Tema.texto(c, o + Vector2(26, 44), nm[0], "cond", 25, Color(Tema.CINZA, a))
	var sob := (nm[1] if nm.size() > 1 else nm[0]).to_upper()
	Tema.texto(c, o + Vector2(26, 90), sob, "tit", mini(50, int(50.0 * 280.0 / maxf(Tema.largura(sob, "tit", 50), 280.0))), Color(Tema.ESPUMA, a))
	Tema.texto(c, o + Vector2(26, 120), "%s · %s" % [PAIS.get(f.get("pais", ""), ""), "goofy" if f.get("base", "") == "goofy" else "regular"], "txt", 18, Color(Tema.CINZA, a))
	c.dado(o + Vector2(26, 160), "Altura", ("%.2f" % float(f["altura"])).replace(".", ","), "m", a)
	c.dado(o + Vector2(140, 160), "Peso", "%d" % int(f["peso_kg"]), "kg", a)
	c.dado(o + Vector2(238, 160), "Idade", "%d" % int(f["idade"]), "", a)
	var at: Dictionary = f["atributos"]
	var nn := {"remada": "Remada", "drop": "Drop", "curva": "Curva", "velocidade": "Velocidade", "tubo": "Tubo", "aereo": "Aéreo", "equilibrio": "Equilíbrio", "folego": "Fôlego"}
	var i := 0
	for k: String in nn:
		c.barra(o + Vector2(26, 254 + i * 46), w - 52, nn[k], float(at.get(k, 0.7)), Tema.CORAL, a)
		i += 1


# ------------------------------------------------------------------ criador de surfista

const PELES := ["#f3d3bd", "#e6bf9d", "#dba884", "#d09a73", "#c68e63", "#b67c55", "#a06a45", "#8a5a3c", "#6e4530", "#553425", "#41281d"]
const CABELOS_M := [["Curto", "curto", "short04"], ["Curto penteado", "curto", "short01"], ["Bagunçado", "medio", "curto_baguncado"], ["Ondulado médio", "medio", "bob_invertido"], ["Longo", "rabo", "long01"], ["Black", "afro", "afro01"], ["Tranças", "rabo", "braid01"], ["Raspado", "careca", ""]]
const CABELOS_F := [["Rabo de cavalo", "rabo", "ponytail01"], ["Solto e longo", "rabo", "long01"], ["Trança", "rabo", "braid01"], ["Trança francesa", "rabo", "tranca_francesa"], ["Coque solto", "rabo", "coque_solto"], ["Chanel", "medio", "bob_curvo"], ["Curto", "curto", "short03"], ["Black", "afro", "afro01"]]
const COR_CABELO := ["#120d0a", "#2a1a10", "#4a2e1a", "#6b4426", "#8e6237", "#b98a4e", "#d8b36a", "#e8d3a0", "#7a2f1a", "#8f8f8c", "#1f6f7a", "#b8336a"]
const COR_OLHO := ["#2b1a10", "#4a2e1a", "#7a5a30", "#6b7a45", "#4f7a5a", "#5b8a92", "#4a7fb5", "#7f8f9c"]
const BARBAS := [["Sem barba", "nenhuma"], ["Por fazer", "sombra"], ["Curta", "curta"], ["Bigode", "bigode"], ["Cheia", "cheia"]]
const ROUPA_CIMA_M := [["Sem camisa", "nenhuma"], ["Lycra", "lycra"], ["Lycra manga longa", "lycra_longa"], ["Borracha 2 mm", "borracha_curta_cima"], ["Long john", "borracha_cima"]]
const ROUPA_CIMA_F := [["Biquíni", "nenhuma"], ["Lycra", "lycra"], ["Lycra manga longa", "lycra_longa"], ["Borracha 2 mm", "borracha_curta_cima"], ["Long john", "borracha_cima"]]
const COR_ROUPA := ["#f4f4f2", "#101114", "#1d3557", "#2a7de1", "#22b8a8", "#1f6f50", "#f2c14e", "#ff7a1a", "#e5383b", "#ff5d8f", "#7b2cbf", "#8d6b4a"]
const ESTILOS := [["Entubador", {"agacha": 0.35, "tubo": 0.97, "aereo": 0.35, "batida": 0.65, "cutback": 0.7, "rabeta": 0.35, "solto": 0.8, "torce": 0.4, "comemora": 1}, {"tubo": 0.10, "drop": 0.06, "aereo": -0.08}],
	["Aerialista", {"agacha": 0.15, "tubo": 0.6, "aereo": 1.0, "batida": 0.8, "cutback": 0.5, "rabeta": 0.9, "solto": 1.3, "torce": 0.6, "bracos_altos": 0.4, "comemora": 2}, {"aereo": 0.12, "velocidade": 0.04, "tubo": -0.06}],
	["Power surf", {"agacha": 0.30, "tubo": 0.75, "aereo": 0.3, "batida": 0.98, "cutback": 0.95, "rabeta": 0.4, "solto": 0.8, "torce": 0.8, "base_aberta": 0.4, "comemora": 3}, {"curva": 0.10, "equilibrio": 0.04, "aereo": -0.06}],
	["Clássico", {"agacha": 0.05, "tubo": 0.6, "aereo": 0.05, "batida": 0.4, "cutback": 1.0, "rabeta": 0.2, "solto": 0.5, "torce": 0.3, "aberto": 0.3, "comemora": 0}, {"remada": 0.08, "equilibrio": 0.08, "aereo": -0.12}]]
const NOMES_M := ["Theo Marques", "Caio Bastos", "Davi Rocha", "Ian Moreira", "Luca Ferraz", "Noah Kealoha", "Enzo Paiva", "Ravi Duarte"]
const NOMES_F := ["Marina Prado", "Lia Santana", "Nina Costa", "Maya Kealoha", "Bia Arruda", "Clara Pires", "Iara Lopes", "Sol Ribeiro"]


func _abre_criador(f: Dictionary) -> void:
	if f.is_empty():
		_rasc = {"id": "cr_%d" % int(Time.get_unix_time_from_system()), "criado": true, "nome": NOMES_M[randi() % 8], "sexo": "m", "idade": 24, "altura": 1.78, "peso_kg": 74, "base": "regular", "pais": "BRA", "numero": 10 + randi() % 89,
			"pele": "#c68e63", "cabelo": "medio", "cartao": "curto_baguncado", "cabelo_cor": "#4a2e1a", "barba": "nenhuma", "corpo": {"musculo": 0.65, "gordura": 0.15, "ombros": 0.2}, "rosto": {"olhos_cor": "#4a2e1a"},
			"ancestralidade": {"eur": 0.6, "afr": 0.2, "ind": 0.2}, "blusa": "nenhuma", "cor_blusa": "#f4f4f2", "calca": "boardshort", "cor_calca": "#1d3557", "calcado": "descalco", "estilo": (ESTILOS[0][1] as Dictionary).duplicate(), "_estilo": 0,
			"atributos": {}, "prancha": (Dados.surfistas[0]["prancha"] as Dictionary).duplicate(true)}
		_atributos()
	else:
		_rasc = f.duplicate(true)
	j.vitrine(true)
	m.abrir(criador())
	_ve("corpo", true)


func _ve(modo := "corpo", ja := false) -> void:
	j.vit.mostrar(_rasc, _rasc["prancha"], modo, ja)


func _atributos() -> void:
	var es: Array = ESTILOS[int(_rasc.get("_estilo", 0))]
	var at := {}
	for k: String in ["remada", "drop", "curva", "velocidade", "tubo", "aereo", "equilibrio", "folego"]:
		at[k] = clampf(0.80 + float((es[2] as Dictionary).get(k, 0.0)), 0.5, 0.97)
	_rasc["atributos"] = at
	var e2 := (es[1] as Dictionary).duplicate()
	e2["exigencia"] = 0.6
	_rasc["estilo"] = e2


func _peso() -> void:
	var c: Dictionary = _rasc["corpo"]
	var imc := (21.5 if _rasc["sexo"] == "m" else 20.0) + float(c["musculo"]) * 2.6 + float(c["gordura"]) * 6.0
	_rasc["peso_kg"] = roundi(imc * pow(float(_rasc["altura"]), 2.0))


func criador() -> Dictionary:
	return {"id": "criador", "titulo": "Novo surfista" if not _ja_existe() else "Editar", "sub": "Corpo, rosto e jeito de surfar", "itens": [
		b("Salvar e usar", _salva_criado, {"cor": Tema.CORAL, "dir": "→"}),
		{"k": "t", "t": "Nome", "v": _rasc["nome"], "f": func(v: String) -> void: _rasc["nome"] = v},
		b("Corpo", func() -> void: m.abrir(_cr_corpo())), b("Rosto", func() -> void:
			_ve("rosto")
			m.abrir(_cr_rosto())), b("Cabelo e barba", func() -> void:
			_ve("rosto")
			m.abrir(_cr_cabelo())),
		b("Roupa", func() -> void: m.abrir(_cr_roupa())), b("Estilo de surf", func() -> void: m.abrir(_cr_estilo())),
		b("Sortear", func() -> void: _sorteia())],
		"painel": func(c: Menu, q: Rect2, a: float) -> void: _ficha_atleta(c, q, a, _rasc), "largura": 460.0,
		"ao_voltar": func() -> void: _ve("corpo"),
		"voltar": func() -> void: m.perguntar("Sair sem salvar", "As mudanças neste surfista serão perdidas.", "Sair", func() -> void:
			m.pilha.pop_back()
			m._chegou())}


func _ja_existe() -> bool:
	return (Perfil.d["criados"] as Array).any(func(x: Dictionary) -> bool: return x["id"] == _rasc["id"])


func _salva_criado() -> void:
	_peso()
	var l: Array = Perfil.d["criados"]
	for i in range(l.size() - 1, -1, -1):
		if l[i]["id"] == _rasc["id"]:
			l.remove_at(i)
	l.push_front(_rasc.duplicate(true))
	Perfil.d["surfista"] = _rasc["id"]
	Perfil.salvar()
	m.pilha.pop_back()
	if not m.pilha.is_empty() and m.tela().get("id", "") == "surfistas":
		m.pilha.pop_back()
	m.abrir(surfistas())
	m.avisar("%s está pronto para a água" % _rasc["nome"])


func _cr_corpo() -> Dictionary:
	var c: Dictionary = _rasc["corpo"]
	var pp := func(k: String) -> Callable: return func(v: float) -> void:
		c[k] = v
		_peso()
		_ve()
	return {"id": "cr_corpo", "titulo": "Corpo", "itens": [
		e("Sexo", ["Masculino", "Feminino"], 0 if _rasc["sexo"] == "m" else 1, func(i: int) -> void:
			_rasc["sexo"] = "m" if i == 0 else "f"
			_rasc["barba"] = "nenhuma"
			_rasc["cabelo"] = "medio" if i == 0 else "rabo"
			_rasc["cartao"] = "curto_baguncado" if i == 0 else "ponytail01"
			_rasc["calca"] = "boardshort" if i == 0 else "boardshort_curto"
			if _rasc["nome"] in NOMES_M or _rasc["nome"] in NOMES_F:
				_rasc["nome"] = (NOMES_M if i == 0 else NOMES_F)[randi() % 8]
			_peso()
			_ve()),
		r("Altura", _rasc["altura"], 1.50, 2.02, 0.01, func(v: float) -> void:
			_rasc["altura"] = v
			_peso()
			_ve(), func(v: float) -> String: return ("%.2f m" % v).replace(".", ",")),
		r("Idade", _rasc["idade"], 18, 60, 1, func(v: float) -> void:
			_rasc["idade"] = int(v)
			_ve(), func(v: float) -> String: return "%d anos" % int(v)),
		r("Músculo", c.get("musculo", 0.6), 0.0, 1.0, 0.05, pp.call("musculo")), r("Gordura", c.get("gordura", 0.15), 0.0, 1.0, 0.05, pp.call("gordura")),
		r("Ombros", c.get("ombros", 0.0), -0.6, 1.0, 0.05, pp.call("ombros")), r("Peito", c.get("m_peito", 0.0), -0.5, 1.0, 0.05, pp.call("m_peito")), r("Costas", c.get("m_costas", 0.0), -0.5, 1.0, 0.05, pp.call("m_costas")),
		r("Braços", c.get("m_bracos", 0.0), -0.5, 1.0, 0.05, pp.call("m_bracos")), r("Coxas", c.get("m_coxas", 0.0), -0.5, 1.0, 0.05, pp.call("m_coxas")),
		{"k": "c", "t": "Pele", "op": PELES, "i": maxi(PELES.find(_rasc["pele"]), 0), "f": func(i: int) -> void:
			_rasc["pele"] = PELES[i]
			_rasc["ancestralidade"] = {"eur": clampf(1.0 - i * 0.12, 0.0, 1.0), "afr": clampf((i - 4) * 0.16, 0.0, 1.0), "ind": 0.2}
			_ve()},
		e("País", PAIS.values(), PAIS.keys().find(_rasc["pais"]), func(i: int) -> void: _rasc["pais"] = PAIS.keys()[i]),
		e("Base", ["Regular (pé esquerdo na frente)", "Goofy (pé direito na frente)"], 1 if _rasc["base"] == "goofy" else 0, func(i: int) -> void: _rasc["base"] = "goofy" if i == 1 else "regular")],
		"alt": 50.0, "largura": 640.0}


func _cr_rosto() -> Dictionary:
	var c: Dictionary = _rasc["rosto"]
	var l := []
	for q: Array in [["Mandíbula", "mandibula"], ["Queixo", "queixo"], ["Comprimento do rosto", "rosto_comp"], ["Maçãs do rosto", "macas"], ["Bochechas", "bochechas"], ["Largura do nariz", "nariz_larg"], ["Dorso do nariz", "nariz_ponte"], ["Ponta do nariz", "nariz_ponta"], ["Comprimento do nariz", "nariz_comp"], ["Lábios", "labios"], ["Tamanho dos olhos", "olhos_tam"], ["Olhos fundos", "olhos_fundo"], ["Pálpebra", "palpebra"], ["Sobrancelha", "sobrancelha_grossa"]]:
		l.append(r(q[0], float(c.get(q[1], 0.0)), -1.0, 1.0, 0.05, func(v: float) -> void:
			c[q[1]] = v
			_ve("rosto"), func(v: float) -> String: return "%+d" % roundi(v * 100)))
	l.append({"k": "c", "t": "Cor dos olhos", "op": COR_OLHO, "i": maxi(COR_OLHO.find(c.get("olhos_cor", "")), 0), "f": func(i: int) -> void:
		c["olhos_cor"] = COR_OLHO[i]
		_ve("rosto")})
	return {"id": "cr_rosto", "titulo": "Rosto", "itens": l, "alt": 46.0, "largura": 600.0}


func _cr_cabelo() -> Dictionary:
	var ho: bool = _rasc["sexo"] == "m"
	var lc: Array = CABELOS_M if ho else CABELOS_F
	var at := 0
	for i in lc.size():
		if lc[i][2] == str(_rasc.get("cartao", "")):
			at = i
	var l := [e("Corte", lc.map(func(x: Array) -> String: return x[0]), at, func(i: int) -> void:
			_rasc["cabelo"] = lc[i][1]
			if lc[i][2] == "":
				_rasc.erase("cartao")
			else:
				_rasc["cartao"] = lc[i][2]
			_ve("rosto")),
		{"k": "c", "t": "Cor", "op": COR_CABELO, "i": maxi(COR_CABELO.find(_rasc["cabelo_cor"]), 0), "f": func(i: int) -> void:
			_rasc["cabelo_cor"] = COR_CABELO[i]
			_ve("rosto")}]
	if ho:
		l.append(e("Barba", BARBAS.map(func(x: Array) -> String: return x[0]), maxi(BARBAS.map(func(x: Array) -> String: return x[1]).find(_rasc["barba"]), 0), func(i: int) -> void:
			_rasc["barba"] = BARBAS[i][1]
			_ve("rosto")))
	return {"id": "cr_cabelo", "titulo": "Cabelo e barba" if ho else "Cabelo", "itens": l, "largura": 640.0}


func _cr_roupa() -> Dictionary:
	var rc: Array = ROUPA_CIMA_M if _rasc["sexo"] == "m" else ROUPA_CIMA_F
	var base := "boardshort" if _rasc["sexo"] == "m" else "boardshort_curto"
	return {"id": "cr_roupa", "titulo": "Roupa", "sub": "Em bateria, a lycra da cor sorteada vai por cima", "itens": [
		e("Parte de cima", rc.map(func(x: Array) -> String: return x[0]), maxi(rc.map(func(x: Array) -> String: return x[1]).find(_rasc["blusa"]), 0), func(i: int) -> void:
			_rasc["blusa"] = rc[i][1]
			_rasc["calca"] = {"borracha_cima": "borracha_baixo", "borracha_curta_cima": "borracha_curta_baixo"}.get(rc[i][1], base)
			_ve()),
		{"k": "c", "t": "Cor de cima", "op": COR_ROUPA, "i": maxi(COR_ROUPA.find(_rasc["cor_blusa"]), 0), "f": func(i: int) -> void:
			_rasc["cor_blusa"] = COR_ROUPA[i]
			_ve()},
		{"k": "c", "t": "Cor de baixo", "op": COR_ROUPA, "i": maxi(COR_ROUPA.find(_rasc["cor_calca"]), 0), "f": func(i: int) -> void:
			_rasc["cor_calca"] = COR_ROUPA[i]
			_ve()}], "largura": 640.0}


func _cr_estilo() -> Dictionary:
	var fe := ["Nenhuma", "Punho no alto", "Braços abertos", "Shaka", "Mãos na cabeça", "Soco na água", "Aponta para a areia"]
	return {"id": "cr_estilo", "titulo": "Estilo de surf", "sub": "Muda a pose, as manobras preferidas e os atributos", "itens": [
		e("Escola", ESTILOS.map(func(x: Array) -> String: return x[0]), int(_rasc.get("_estilo", 0)), func(i: int) -> void:
			_rasc["_estilo"] = i
			_atributos()),
		e("Comemoração", fe, int(_rasc["estilo"].get("comemora", 1)), func(i: int) -> void: _rasc["estilo"]["comemora"] = i),
		r("Agachamento", _rasc["estilo"].get("agacha", 0.2), 0.0, 0.6, 0.05, func(v: float) -> void: _rasc["estilo"]["agacha"] = v),
		r("Braços abertos", _rasc["estilo"].get("bracos_abertos", 0.0), 0.0, 1.0, 0.05, func(v: float) -> void: _rasc["estilo"]["bracos_abertos"] = v),
		r("Base aberta", _rasc["estilo"].get("base_aberta", 0.0), 0.0, 0.8, 0.05, func(v: float) -> void: _rasc["estilo"]["base_aberta"] = v)], "largura": 640.0,
		"painel": func(c: Menu, q: Rect2, a: float) -> void: _ficha_atleta(c, q, a, _rasc)}


func _sorteia() -> void:
	var f: bool = randf() < 0.5
	_rasc["sexo"] = "f" if f else "m"
	_rasc["nome"] = (NOMES_F if f else NOMES_M)[randi() % 8]
	_rasc["altura"] = snappedf(randfn(1.65 if f else 1.78, 0.06), 0.01)
	_rasc["idade"] = randi_range(18, 38)
	var i := randi() % PELES.size()
	_rasc["pele"] = PELES[i]
	_rasc["ancestralidade"] = {"eur": clampf(1.0 - i * 0.12, 0.0, 1.0), "afr": clampf((i - 4) * 0.16, 0.0, 1.0), "ind": randf() * 0.5}
	var cb: Array = (CABELOS_F if f else CABELOS_M)[randi() % 7]
	_rasc["cabelo"] = cb[1]; _rasc["cartao"] = cb[2]
	_rasc["cabelo_cor"] = COR_CABELO[randi() % (9 if i < 5 else 4)]
	_rasc["barba"] = "nenhuma" if f else BARBAS[randi() % 4][1]
	_rasc["corpo"] = {"musculo": randf_range(0.3, 0.9), "gordura": randf_range(0.08, 0.3), "ombros": randf_range(-0.2, 0.6)}
	for k: String in ["mandibula", "queixo", "rosto_comp", "macas", "nariz_larg", "nariz_ponte", "nariz_ponta", "labios", "olhos_tam", "palpebra"]:
		_rasc["rosto"][k] = snappedf(clampf(randfn(0.0, 0.35), -0.8, 0.8), 0.05)
	_rasc["rosto"]["olhos_cor"] = COR_OLHO[randi() % (8 if i < 5 else 3)]
	_rasc["blusa"] = "nenhuma" if randf() < 0.6 else "lycra"
	_rasc["calca"] = "boardshort_curto" if f else "boardshort"
	_rasc["cor_calca"] = COR_ROUPA[randi() % 12]; _rasc["cor_blusa"] = COR_ROUPA[randi() % 12]
	_rasc["_estilo"] = randi() % 4
	_peso()
	_atributos()
	m.tela()["itens"][1]["v"] = _rasc["nome"]
	_ve("corpo", true)


# ------------------------------------------------------------------ pranchas

const MODELOS := [
	{"n": "Shortboard", "d": "Alta performance. Vira em qualquer canto da onda.", "p": {"comprimento": 1.83, "largura": 0.476, "espessura": 0.0605, "rocker": 0.54, "quilha": 0.50, "n_quilhas": 3, "cauda": "squash", "bico": 0.62, "rabeta": 0.74}, "preco": 2600},
	{"n": "Fish", "d": "Curta e larga. Voa em onda pequena.", "p": {"comprimento": 1.70, "largura": 0.533, "espessura": 0.0635, "rocker": 0.32, "quilha": 0.42, "n_quilhas": 2, "cauda": "swallow", "bico": 0.78, "rabeta": 0.84}, "preco": 2900},
	{"n": "Step-up", "d": "Um pouco maior, para dia sério de tubo.", "p": {"comprimento": 1.98, "largura": 0.483, "espessura": 0.0635, "rocker": 0.60, "quilha": 0.60, "n_quilhas": 3, "cauda": "round", "bico": 0.56, "rabeta": 0.68}, "preco": 3200},
	{"n": "Gun", "d": "Comprida e fina, para onda grande.", "p": {"comprimento": 2.44, "largura": 0.489, "espessura": 0.073, "rocker": 0.66, "quilha": 0.74, "n_quilhas": 4, "cauda": "pin", "bico": 0.46, "rabeta": 0.55}, "preco": 4300},
	{"n": "Funboard", "d": "Rema fácil e perdoa erro. Boa para aprender.", "p": {"comprimento": 2.21, "largura": 0.546, "espessura": 0.070, "rocker": 0.36, "quilha": 0.50, "n_quilhas": 3, "cauda": "round", "bico": 0.76, "rabeta": 0.76}, "preco": 2700},
	{"n": "Longboard", "d": "Clássica. Desliza e caminha até o bico.", "p": {"comprimento": 2.79, "largura": 0.572, "espessura": 0.076, "rocker": 0.24, "quilha": 0.62, "n_quilhas": 1, "cauda": "squash", "bico": 0.84, "rabeta": 0.76}, "preco": 3900},
	{"n": "Tow-in", "d": "Estreita, pesada, com alças. Só para Nazaré.", "p": {"comprimento": 1.88, "largura": 0.419, "espessura": 0.051, "rocker": 0.48, "quilha": 0.70, "n_quilhas": 3, "cauda": "pin", "bico": 0.46, "rabeta": 0.56}, "preco": 5200}]
const CAUDAS := [["Squash", "squash"], ["Round", "round"], ["Pin", "pin"], ["Swallow", "swallow"]]
const DESENHOS := ["Lisa", "Faixas", "Bico pintado", "Diagonal", "Raios", "Degradê", "Xadrez", "Onda", "Tropical"]


static func litros(p: Dictionary) -> float:
	# bloco vezes um fator de forma típico de prancha
	return snappedf(float(p["comprimento"]) * float(p["largura"]) * float(p["espessura"]) * 1000.0 * (0.47 + 0.09 * (float(p["bico"]) + float(p["rabeta"]) - 1.3)), 0.1)


func _abre_quiver() -> void:
	j.vitrine(true)
	m.fundo(null)
	m.abrir(quiver())


func quiver(na_loja := false) -> Dictionary:
	var it := [b("Encomendar prancha", func() -> void: m.abrir(modelos()), {"cor": Tema.LAGOA, "dir": "+"}), s("No seu quiver")]
	var f := Perfil.ficha()
	var l: Array = Perfil.d["pranchas"]
	it.append(b("Prancha de %s" % str(f["nome"]).split(" ")[0], func() -> void: _usa_prancha(-1), {"dir": "em uso" if int(Perfil.d["prancha"]) < 0 else _pes(f["prancha"]), "pr": f["prancha"], "i": -1}))
	for i in l.size():
		var p: Dictionary = l[i]
		it.append(b(str(p.get("modelo", "Prancha")), func() -> void: _usa_prancha(i), {"dir": "em uso" if int(Perfil.d["prancha"]) == i else _pes(p), "pr": p, "i": i}))
	var t := {"id": "quiver", "titulo": "Pranchas", "sub": "O que você leva para a praia", "itens": it, "sel": 2, "largura": 470.0, "painel": func(c: Menu, q: Rect2, a: float) -> void:
			var x: Dictionary = c.tela()["itens"][int(c.tela()["sel"])]
			if x.has("pr"):
				_ficha_prancha(c, q, a, x["pr"], int(x["i"])),
		"ao_mudar": func(i: int) -> void:
			var x: Dictionary = m.tela()["itens"][i]
			if x.has("pr") and j.vit != null:
				j.vit.mostrar(f, x["pr"], "prancha"),
		"ao_voltar": func() -> void:
			m.pilha.pop_back()
			m.abrir(quiver(na_loja)),
		"atalhos": [["tubo", "Consertar", func() -> void: _conserta()], ["usa", "Vender", func() -> void: _vende()]]}
	if not na_loja:
		t["voltar"] = func() -> void:
			j.vitrine(false)
			m.pilha.pop_back()
			m.som.emit("volta")
			m._chegou()
	return t


static func _pes(p: Dictionary) -> String:
	var pol := roundi(float(p["comprimento"]) / 0.0254)
	return "%d'%d\"" % [pol / 12, pol % 12]


func _usa_prancha(i: int) -> void:
	Perfil.d["prancha"] = i
	Perfil.salvar()
	for x: Dictionary in m.tela()["itens"]:
		if x.has("pr"):
			x["dir"] = "em uso" if int(x["i"]) == i else _pes(x["pr"])
	m.avisar("Prancha separada para a próxima sessão" if not j.em_jogo else "Prancha na mão")
	j.trocar_prancha()


func _sel_prancha() -> Dictionary:
	return m.tela()["itens"][int(m.tela()["sel"])]


func _conserta() -> void:
	var x := _sel_prancha()
	if not x.has("pr") or int(x["i"]) < 0:
		return
	var v := float(x["pr"].get("vida", 1.0))
	if v > 0.98:
		m.avisar("Esta prancha está inteira")
		return
	var custo := int(80 + (1.0 - v) * 900)
	m.perguntar("Consertar prancha", "O conserto sai por R$ %s." % Menu.milhar(custo), "Consertar", func() -> void:
		if int(Perfil.d["dinheiro"]) < custo:
			m.avisar("Falta dinheiro para o conserto")
			return
		x["pr"]["vida"] = 1.0
		Perfil.ganhar(-custo)
		m.avisar("Prancha consertada"))


func _vende() -> void:
	var x := _sel_prancha()
	if not x.has("pr") or int(x["i"]) < 0:
		return
	var v := int(float(x["pr"].get("preco", 2600)) * 0.45 * float(x["pr"].get("vida", 1.0)))
	m.perguntar("Vender prancha", "A loja paga R$ %s." % Menu.milhar(v), "Vender", func() -> void:
		(Perfil.d["pranchas"] as Array).remove_at(int(x["i"]))
		Perfil.d["prancha"] = -1
		Perfil.ganhar(v)
		m.pilha.pop_back()
		m.abrir(quiver(j.em_jogo)))


func _ficha_prancha(c: Menu, q: Rect2, a: float, p: Dictionary, i := -1) -> void:
	var w := 330.0
	var o := Vector2(q.end.x - w, 100)
	Tema.caixa(c, Rect2(o, Vector2(w, 610)), Color(Tema.TINTA, 0.78 * a), 6)
	var nome := str(p.get("modelo", ""))
	Tema.texto(c, o + Vector2(26, 56), ("Prancha do atleta" if nome == "" else nome).to_upper(), "tit", 40 if nome != "" else 34, Color(Tema.ESPUMA, a))
	c.dado(o + Vector2(26, 96), "Tamanho", _pes(p), "", a)
	c.dado(o + Vector2(140, 96), "Volume", ("%.1f" % float(p.get("volume", litros(p)))).replace(".", ","), "L", a)
	Tema.texto(c, o + Vector2(26, 172), ("%d × %.1f × %.1f cm" % [roundi(float(p["comprimento"]) * 100), float(p["largura"]) * 100, float(p["espessura"]) * 100]).replace(".", ","), "txt", 18, Color(Tema.CINZA, a))
	Tema.texto(c, o + Vector2(26, 198), "%d quilhas · rabeta %s" % [int(p["n_quilhas"]), p["cauda"]] if int(p["n_quilhas"]) > 1 else "Monoquilha · rabeta %s" % p["cauda"], "txt", 18, Color(Tema.CINZA, a))
	var su := Surfista.new()
	su.massa = float(Perfil.ficha().get("peso_kg", 74)) + 3.0
	su.usar_prancha(p)
	var l := [["Remada", clampf((su.vel_remada - 1.3) / 1.0, 0.05, 1.0)], ["Curva", clampf(1.0 - (su.raio_min - 1.4) / 3.4, 0.05, 1.0)], ["Velocidade", clampf((0.0185 - su.k_atrito) / 0.0075, 0.05, 1.0)], ["Firmeza no tubo", clampf((su.aderencia - 1.1) / 1.5, 0.05, 1.0)], ["Estabilidade", clampf((su.estab - 0.4) / 1.2, 0.05, 1.0)]]
	su.free()
	for k in l.size():
		c.barra(o + Vector2(26, 252 + k * 52), w - 52, l[k][0], l[k][1], Tema.LAGOA, a)
	if i >= 0:
		c.barra(o + Vector2(26, 252 + 5 * 52 + 14), w - 52, "Conservação", float(p.get("vida", 1.0)), Tema.SOL if float(p.get("vida", 1.0)) > 0.4 else Tema.PERIGO, a)


func modelos() -> Dictionary:
	var it := []
	for q: Dictionary in MODELOS:
		var p: Dictionary = (q["p"] as Dictionary).duplicate()
		p["volume"] = litros(p)
		p["arte"] = {"desenho": 0, "cor1": "#f7f5ef", "cor2": "#22b8a8", "cor3": "#1d3557", "pad": "#1a1a1a"}
		p["modelo"] = q["n"]
		p["preco"] = q["preco"]
		it.append(b(q["n"], func() -> void:
			_pr = p.duplicate(true)
			m.abrir(shaper()), {"dir": "R$ " + Menu.milhar(q["preco"]), "pr": p, "d": q["d"]}))
	return {"id": "modelos", "titulo": "Shaper", "sub": "Escolha o modelo e depois ajuste tudo", "itens": it, "largura": 470.0, "painel": func(c: Menu, q: Rect2, a: float) -> void:
			_ficha_prancha(c, q, a, c.tela()["itens"][int(c.tela()["sel"])]["pr"]),
		"ao_mudar": func(i: int) -> void:
			m.tela()["sub"] = m.tela()["itens"][i]["d"]
			if j.vit != null:
				j.vit.mostrar(Perfil.ficha(), m.tela()["itens"][i]["pr"], "prancha")}


func shaper() -> Dictionary:
	var ve := func() -> void:
		_pr["volume"] = litros(_pr)
		if j.vit != null:
			j.vit.mostrar(Perfil.ficha(), _pr, "prancha")
	var rr := func(t: String, k: String, a: float, z: float, ps: float, fm: Callable) -> Dictionary: return r(t, _pr[k], a, z, ps, func(v: float) -> void:
		_pr[k] = v
		ve.call(), fm)
	var cm := func(v: float) -> String: return ("%.1f cm" % (v * 100)).replace(".", ",")
	var c: Dictionary = _pr["arte"]
	var cor := func(t: String, k: String) -> Dictionary: return {"k": "c", "t": t, "op": COR_ROUPA, "i": maxi(COR_ROUPA.find(c[k]), 0), "f": func(i: int) -> void:
		c[k] = COR_ROUPA[i]
		ve.call()}
	return {"id": "shaper", "titulo": _pr["modelo"], "sub": "Feita sob medida para %s" % Perfil.ficha()["nome"], "itens": [
		b("Encomendar", func() -> void: _compra(), {"cor": Tema.CORAL, "dir": "R$ " + Menu.milhar(int(_pr["preco"]))}),
		s("Medidas"),
		rr.call("Comprimento", "comprimento", 1.55, 3.05, 0.0254, func(_v: float) -> String: return _pes(_pr)), rr.call("Largura", "largura", 0.40, 0.60, 0.003, cm), rr.call("Espessura", "espessura", 0.048, 0.085, 0.001, cm),
		r("Rocker", _pr["rocker"], 0.1, 0.8, 0.02, func(v: float) -> void:
			_pr["rocker"] = v
			ve.call()),
		r("Bico", _pr["bico"], 0.40, 0.90, 0.02, func(v: float) -> void:
			_pr["bico"] = v
			ve.call()),
		e("Rabeta", CAUDAS.map(func(x: Array) -> String: return x[0]), maxi(CAUDAS.map(func(x: Array) -> String: return x[1]).find(_pr["cauda"]), 0), func(i: int) -> void:
			_pr["cauda"] = CAUDAS[i][1]
			ve.call()),
		e("Quilhas", ["1", "2", "3", "4"], int(_pr["n_quilhas"]) - 1, func(i: int) -> void:
			_pr["n_quilhas"] = i + 1
			ve.call()),
		r("Tamanho da quilha", _pr["quilha"], 0.2, 0.9, 0.02, func(v: float) -> void:
			_pr["quilha"] = v
			ve.call()),
		s("Pintura"),
		e("Desenho", DESENHOS, int(c["desenho"]), func(i: int) -> void:
			c["desenho"] = i
			ve.call()),
		cor.call("Fundo", "cor1"), cor.call("Cor 2", "cor2"), cor.call("Cor 3", "cor3")],
		"alt": 48.0, "largura": 600.0, "painel": func(cc: Menu, q: Rect2, a: float) -> void: _ficha_prancha(cc, q, a, _pr)}


func _compra() -> void:
	var pr := int(_pr["preco"])
	if int(Perfil.d["dinheiro"]) < pr:
		m.som.emit("nega")
		m.avisar("Faltam R$ %s. Ganhe em baterias e desafios" % Menu.milhar(pr - int(Perfil.d["dinheiro"])))
		return
	m.perguntar("Encomendar prancha", "%s de %s, R$ %s." % [_pr["modelo"], _pes(_pr), Menu.milhar(pr)], "Pagar", func() -> void:
		var p := _pr.duplicate(true)
		p["vida"] = 1.0
		(Perfil.d["pranchas"] as Array).append(p)
		Perfil.d["prancha"] = (Perfil.d["pranchas"] as Array).size() - 1
		Perfil.ganhar(-pr)
		j.som.interface("caixa")
		j.trocar_prancha()
		m.pilha.pop_back()
		m.pilha.pop_back()
		(m.tela()["ao_voltar"] as Callable).call() if m.tela().has("ao_voltar") else null
		m.avisar("Prancha nova no quiver"))


# ------------------------------------------------------------------ na ilha

func loja() -> Dictionary:
	var it := [
		b("Suas pranchas", func() -> void: m.abrir(quiver(true)), {"dir": str((Perfil.d["pranchas"] as Array).size() + 1)}),
		b("Encomendar com o shaper", func() -> void: m.abrir(modelos()), {"dir": "→"}),
		b("Consertar a prancha em uso", func() -> void: _conserta_uso()),
		b("Voltar para a praia", func() -> void: j.continuar())]
	return {"id": "loja", "titulo": "Surf shop", "sub": "Prancha, conserto e conversa", "itens": it, "painel": func(c: Menu, q: Rect2, a: float) -> void: _ficha_prancha(c, q, a, Perfil.prancha(), int(Perfil.d["prancha"]))}


func _conserta_uso() -> void:
	var d := j.se.eu.dano
	var p := Perfil.prancha()
	var v := minf(d.prancha, float(p.get("vida", 1.0)))
	if v > 0.98 and not d.quebrada and not d.solta:
		m.avisar("Sua prancha está inteira")
		return
	var custo := int(80 + (1.0 - v) * 900)
	m.perguntar("Consertar prancha", "O conserto sai por R$ %s e fica pronto agora." % Menu.milhar(custo), "Consertar", func() -> void:
		if int(Perfil.d["dinheiro"]) < custo:
			m.avisar("Falta dinheiro para o conserto")
			return
		d.reparar(int(p.get("n_quilhas", 3)))
		if int(Perfil.d["prancha"]) >= 0:
			p["vida"] = 1.0
		Perfil.ganhar(-custo)
		m.avisar("Prancha consertada"))


func quiosque() -> Dictionary:
	var comer := func(n: String, custo: int, f: Callable) -> Callable: return func() -> void:
		if int(Perfil.d["dinheiro"]) < custo:
			m.avisar("Falta dinheiro")
			return
		Perfil.ganhar(-custo)
		f.call()
		j.som.interface("caixa")
		m.avisar(n)
	var eu := j.se.eu
	return {"id": "quiosque", "titulo": "Quiosque", "sub": "Comida, água de coco e curativo", "itens": [
		b("Água de coco", comer.call("Fôlego e energia renovados", 12, func() -> void:
			eu.energia = 1.0
			eu.folego = 1.0
			j.se.meu.suor *= 0.3), {"dir": "R$ 12"}),
		b("Açaí na tigela", comer.call("Energia cheia: a remada rende mais", 28, func() -> void:
			eu.energia = 1.0
			eu.folego = 1.0), {"dir": "R$ 28"}),
		b("Curativo e gelo", comer.call("Machucados tratados", 90, func() -> void:
			for k: String in eu.dano.partes:
				eu.dano.partes[k] = 1.0
			eu.dano.sangrando = 0.0), {"dir": "R$ 90"}),
		b("Voltar para a praia", func() -> void: j.continuar())]}


func boletim() -> String:
	var mr := j.se.mar
	return ("Salva-vidas: ondas de %.1f m, período de %d s, vento %s%s" % [mr.altura, roundi(mr.periodo), "terral" if mr.vento > 0.5 else ("maral" if mr.vento < -0.5 else "parado"), ". Viram barbatana hoje" if float(mr.pico.get("tubarao", 0.0)) > 0.3 else ""]).replace(".", ",").replace("Viram", "Viram")


# ------------------------------------------------------------------ pausa e resultado

func pausa() -> Dictionary:
	var it := [b("Continuar", j.continuar)]
	if not j.se.ultima.is_empty():
		it.append(b("Rever a última onda", func() -> void: j.ver_replay(j.se.ultima, func() -> void: m.trocar(pausa()))))
	if not j.se.melhores.is_empty():
		it.append(b("Melhores momentos", func() -> void: m.abrir(momentos(j.se.melhores, func() -> void: m.trocar(pausa())))))
	if j.se.escola != null and not j.se.escola.pronta():
		it.append(b("Pular esta lição", func() -> void:
			j.continuar()
			j.se.escola.cumpre()))
	it.append(b("Caderno do mar", func() -> void: m.abrir(caderno())))
	it.append(b("Controles", func() -> void: m.abrir(controles())))
	it.append(b("Ajustes", func() -> void: m.abrir(ajustes())))
	it.append(b("Recomeçar", func() -> void: m.perguntar("Recomeçar", "A sessão volta do começo.", "Recomeçar", j.reiniciar)))
	it.append(b("Sair para o menu", func() -> void: m.perguntar("Sair para o menu", "A bateria do circuito será jogada de novo depois." if j.circ else "O que você ganhou já está salvo.", "Sair", func() -> void: j.abrir_menu())))
	return {"id": "pausa", "titulo": "Pausa", "sub": j.se.titulo, "itens": it, "voltar": j.continuar, "largura": 460.0}


## Bichos já vistos no mergulho e conchas guardadas.
func caderno() -> Dictionary:
	var cad: Dictionary = Perfil.d["caderno"]
	return {"id": "caderno", "titulo": "Caderno do mar", "sub": "%d de %d espécies, %d conchas" % [cad.size(), Vida.ESPECIES.size(), int(Perfil.d["conchas"])], "itens": [b("Voltar", m.voltar)], "painel": func(c: Menu, q: Rect2, a: float) -> void:
		var w := 640.0
		var o := Vector2(q.end.x - w, 160)
		Tema.caixa(c, Rect2(o, Vector2(w, 58.0 * Vida.ESPECIES.size() + 40)), Color(Tema.TINTA, 0.84 * a), 6)
		var i := 0
		for k: String in Vida.ESPECIES:
			var y := o.y + 54 + i * 58.0
			var tem := cad.has(k)
			Tema.texto(c, Vector2(o.x + 30, y), str(Vida.ESPECIES[k][0]) if tem else "Ainda não visto", "cond_b", 26, Color(Tema.ESPUMA if tem else Tema.CINZA, a))
			Tema.texto(c, Vector2(o.x + w - 30, y), str(Dados.pico(cad[k])["nome"]) if tem else "R$ %d" % Vida.ESPECIES[k][1], "txt", 20, Color(Tema.LAGOA if tem else Tema.SOL, a), 1.0)
			i += 1}


func momentos(l: Array, volta: Callable) -> Dictionary:
	var it := []
	for x: Dictionary in l:
		it.append(b(str(x["nome"]), func() -> void: j.ver_replay(x, volta), {"dir": ("%.2f" % float(x["nota"])).replace(".", ","), "dir_f": "num"}))
	return {"id": "momentos", "titulo": "Melhores momentos", "sub": "As ondas mais bem pontuadas da sessão", "itens": it}


func resultado(bt: Bateria, ord: Array, sd: Dictionary, melhores: Array) -> Dictionary:
	var lug := ord.find(j.se.meu_i) + 1
	var tit := "Vitória" if lug == 1 else ("%dº lugar" % lug)
	var sub := ""
	var it := []
	var volta := func() -> void: m.trocar(resultado(bt, ord, sd, melhores))
	if sd.has("livre"):
		sub = "Prêmio de R$ %s" % Menu.milhar(sd["premio"])
		it.append(b("Jogar de novo", j.reiniciar))
	else:
		if sd["fase"] == "final" and sd["vivo"]:
			tit = "Campeão" if Perfil.ficha(Circuito.t()["surfista"]).get("sexo", "m") == "m" else "Campeã"
			sub = "Você venceu a etapa: %s pontos e R$ %s" % [Menu.milhar(sd["pontos"]), Menu.milhar(sd["premio"])]
		elif sd["vivo"]:
			sub = "Classificado para: %s" % str(Circuito.FASES[Circuito.t()["chave"]["fase"]]).to_lower()
		else:
			sub = "Fim da etapa: %s pontos e R$ %s" % [Menu.milhar(sd["pontos"]), Menu.milhar(sd["premio"])]
		it.append(b("Seguir no circuito", func() -> void:
			m.trocar(inicio())
			m.abrir(circuito()), {"dir": "→"}))
	if not melhores.is_empty():
		it.append(b("Melhores momentos", func() -> void: m.abrir(momentos(melhores, volta))))
	it.append(b("Menu principal", func() -> void: j.abrir_menu()))
	return {"id": "resultado", "titulo": tit, "sub": sub, "itens": it, "voltar": func() -> void: pass, "largura": 460.0, "painel": func(c: Menu, q: Rect2, a: float) -> void: _p_resultado(c, q, a, bt, ord)}


func _p_resultado(c: Menu, q: Rect2, a: float, bt: Bateria, ord: Array) -> void:
	var w := 700.0
	var h := 90.0 + ord.size() * 116.0
	var o := Vector2(q.end.x - w, q.get_center().y - h * 0.5)
	Tema.caixa(c, Rect2(o, Vector2(w, h)), Color(Tema.TINTA, 0.86 * a), 6)
	Tema.texto(c, o + Vector2(30, 52), j.se.titulo.to_upper(), "tit", 34, Color(Tema.ESPUMA, a))
	for k in ord.size():
		var p: Dictionary = bt.gente[ord[k]]
		var y := o.y + 78 + k * 116.0
		var eu: bool = ord[k] == j.se.meu_i
		if eu:
			c.draw_rect(Rect2(o.x, y, w, 112), Color(1, 1, 1, 0.06 * a))
		c.draw_rect(Rect2(o.x, y, 7, 112), Color(Tema.CAMISAS[p["cor"]], a))
		Tema.texto(c, Vector2(o.x + 46, y + 62), str(k + 1), "num", 48, Color(Tema.CINZA, a), 0.5)
		Tema.texto(c, Vector2(o.x + 82, y + 44), str(p["nome"]), "cond_b", 28, Color(Tema.ESPUMA, a))
		var mm := bt.melhores(ord[k])
		var x := o.x + 82
		for r2: Dictionary in p["ondas"]:
			var dest: bool = r2["nota"] in mm
			var tx := ("%.2f" % float(r2["nota"])).replace(".", ",")
			Tema.caixa(c, Rect2(x, y + 60, 58, 32), Color(Tema.CORAL, a) if dest else Color(1, 1, 1, 0.08 * a), 3)
			Tema.texto(c, Vector2(x + 29, y + 84), tx, "num_m", 23, Color(Tema.ESPUMA, a), 0.5)
			x += 64
			if x > o.x + w - 210:
				break
		if p["interf"]:
			Tema.texto(c, Vector2(o.x + w - 30, y + 98), "interferência", "cond", 17, Color(Tema.PERIGO, a), 1.0)
		Tema.texto(c, Vector2(o.x + w - 30, y + 72), ("%.2f" % bt.total_de(ord[k])).replace(".", ","), "num", 56, Color(Tema.ESPUMA, a), 1.0)


# ------------------------------------------------------------------ ajustes

func controles() -> Dictionary:
	return {"id": "controles", "titulo": "Controles", "sub": "Teclado, mouse e controles de Xbox e PlayStation", "itens": [b("Voltar", m.voltar), e("Controle", ["Fácil", "Normal", "Simulação"], clampi(int(Perfil.d["controle"]), 0, 2), func(i: int) -> void:
			Perfil.d["controle"] = i
			if j.em_jogo:
				j.se.trocar_controle())], "painel": func(c: Menu, q: Rect2, a: float) -> void:
		var l := [["Direção", "Remar, curvar, andar", ["W A S D"], "Analógico esquerdo"], ["levanta", "Ficar em pé, saltar, subir à tona"], ["tubo", "Entubar, agarrar a prancha, correr"], ["fura", "Furar a onda; sentado, mergulhar"], ["usa", "Usar, voltar ao pico, acelerar o tempo"], ["gira_e", "Girar no ar para a esquerda"], ["gira_d", "Girar no ar para a direita"], ["camera", "Trocar de câmera"], ["replay", "Rever a última onda"], ["festa", "Comemorar"], ["senta", "Sentar; na areia, deixar a prancha"], ["foto", "Tirar foto"], ["pausa", "Pausa"], ["usa", "Jipe: entrar e, parado, descer"], ["levanta", "Jipe: freio de mão"]]
		if int(Perfil.d["controle"]) == 0:
			l = [["Direção", "Subir e descer a onda, remar, nadar", ["W A S D"], "Analógico esquerdo"], ["levanta", "Pegar a onda e ficar em pé"], ["levanta", "Na onda: toque faz manobra, segurar voa"], ["tubo", "Entubar; em terra e na água, ir rápido"], ["fura", "Mergulhar"], ["usa", "Usar, pegar, voltar à prancha"], ["camera", "Trocar de câmera"], ["replay", "Rever a última onda"], ["festa", "Comemorar"], ["senta", "Na areia, deixar a prancha"], ["foto", "Tirar foto"], ["pausa", "Pausa"], ["usa", "Jipe: entrar e, parado, descer"], ["levanta", "Jipe: freio de mão"]]
		var w := 640.0
		var o := Vector2(q.end.x - w, 90)
		Tema.caixa(c, Rect2(o, Vector2(w, 46.0 * l.size() + 32)), Color(Tema.TINTA, 0.84 * a), 6)
		for i in l.size():
			var y := o.y + 42 + i * 46.0
			if i == 0:
				Tema.texto(c, Vector2(o.x + 30, y + 7), l[0][3] if Controle.com_controle else "W A S D ou setas", "cond_b", 20, Color(Tema.ESPUMA, a))
				Tema.texto(c, Vector2(o.x + 240, y + 7), l[0][1], "txt", 20, Color(Tema.CINZA, a))
			else:
				Tema.tecla(c, Vector2(o.x + 30, y), l[i][0], 30)
				Tema.texto(c, Vector2(o.x + 240, y + 7), l[i][1], "txt", 20, Color(Tema.CINZA, a))}


func ajustes() -> Dictionary:
	var pc := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	var vol := func(t: String, k: String) -> Dictionary: return r(t, Perfil.d[k], 0.0, 1.0, 0.05, func(v: float) -> void:
		Perfil.d[k] = v
		j.som.volumes(), pc)
	var sn := func(t: String, k: String, f := Callable()) -> Dictionary: return e(t, ["Não", "Sim"], 1 if Perfil.d[k] else 0, func(i: int) -> void:
		Perfil.d[k] = i == 1
		if f.is_valid():
			f.call())
	return {"id": "ajustes", "titulo": "Ajustes", "itens": [
		s("Jogo"),
		e("Controle", ["Fácil", "Normal", "Simulação"], clampi(int(Perfil.d["controle"]), 0, 2), func(i: int) -> void:
			Perfil.d["controle"] = i
			if j.em_jogo:
				j.se.trocar_controle()),
		sn.call("Voltar ao pico sozinho depois da onda", "volta_auto"),
		e("Adversários", ["Amadores", "Profissionais", "Lendas"], Perfil.d["dificuldade"], func(i: int) -> void: Perfil.d["dificuldade"] = i),
		sn.call("Machucados e prancha que quebra", "dano"), sn.call("Tubarões", "tubarao"), sn.call("Câmera lenta nos aéreos", "lenta_auto"),
		b("Refazer a primeira aula", func() -> void:
			Aula.recomecar()
			m.avisar("A aula começa na próxima vez que você entrar na água")),
		s("Som"), vol.call("Volume geral", "vol_geral"), vol.call("Mar e efeitos", "vol_mar"), vol.call("Música", "vol_musica"),
		s("Imagem"),
		sn.call("Baixar a qualidade se o jogo ficar lento", "auto"),
		e("Qualidade", ["Leve", "Média", "Alta", "Máxima"], Perfil.d["qualidade"], func(i: int) -> void:
			Perfil.d["qualidade"] = i
			Perfil.d["auto"] = false
			Perfil.aplicar_qualidade()),
		r("Resolução interna", Perfil.d["escala"], 0.5, 1.0, 0.05, func(v: float) -> void:
			Perfil.d["escala"] = v
			Perfil.d["auto"] = false
			Perfil.aplicar_qualidade(), pc),
		sn.call("Tela cheia", "tela_cheia", Perfil.aplicar_tela), sn.call("Sincronia vertical", "vsync", Perfil.aplicar_tela),
		s("Controle"), r("Sensibilidade da câmera", Perfil.d["sensibilidade"], 0.3, 2.0, 0.1, func(v: float) -> void: Perfil.d["sensibilidade"] = v, pc), sn.call("Inverter câmera na vertical", "inverte_y"), sn.call("Vibração", "vibra")],
		"alt": 48.0, "largura": 640.0, "voltar": func() -> void:
			Perfil.salvar()
			m.pilha.pop_back()
			m.som.emit("volta")
			m._chegou()}
