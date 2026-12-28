class_name TelasPartida
extends RefCounted
## Montagem da prova livre: a sua seleção, o adversário, o tipo de disputa, a escalação e os ajustes, antes de entrar em cena.
## A mesma tela de escalação abre na pausa, onde as trocas viram substituições.

const M := Ui.M
const INK := Brand.INK
const DURA := ["Curta", "Normal", "Longa", "Regulamentar"]
const DIF := ["Fácil", "Normal", "Difícil"]
const RITMO := [0.5, 0.75, 1.0]
const JOGO := preload("res://scripts/core/game.gd")
const LineupPanel := preload("res://scripts/ui/lineup_panel.gd")

var ev := {}
var elencos := [[], []]            # as duas seleções inteiras, titulares e banco
var ordem := [[], []]
var forma := ["", ""]
var _chave := ""
var pega := -1                     # atleta marcado para trocar de lugar
var lado := 0                      # time que a tela de escalação mostra
var alvo := ""                     # qual país a grade está escolhendo: "meu" ou "rival"
var jogo: TeamSport                # partida em andamento, quando a tela abre na pausa
var _rolagem := 0
var _nota := {}
var modo := "livre"                # livre, jogos (campanha) ou carreira
var pagina := 0
const PAGINAS := ["Partida", "Lugar", "Regras"]


# ------------------------------------------------------------------ escolhas

static func duelo(e: Dictionary) -> bool:
	return str(e.get("script", "")) in ["team", "basket", "rugby", "flag", "volley", "baseball", "cricket", "racket", "fight", "grapple", "fencing"]


func meu(g: Node) -> String:
	if modo == "carreira" and VidaAtleta.atual != null:
		return str(VidaAtleta.atual.d["pais"])
	if modo == "jogos" and not g.games().is_empty():
		return str(g.games()["pais"])
	return str(Save.d["opcoes"].get("pais_livre", g.games().get("pais", "BRA")))


func rival(g: Node) -> String:
	var r := str(Save.d["opcoes"].get("rival_livre", "ARG"))
	if r != meu(g) and not DB.country(r).is_empty():
		return r
	return "FRA" if meu(g) != "FRA" else "BRA"


## Uma partida só contra o rival escolhido. Do contrário, o torneio (ou a prova) inteiro.
func unico(e: Dictionary) -> bool:
	return duelo(e) and int(Save.d["opcoes"].get("disputa", 0)) == 0


## Confronto montado à mão: só na prova livre e no formato padrão. Na campanha, na carreira e nos outros formatos, o rival é sorteado.
func livre(g: Node) -> bool:
	return modo == "livre" and g.format == g.Format.STANDARD


func abre(g: Node, e: Dictionary, m := "livre") -> void:
	ev = Roster.Committee.scheduled(g.games(),e) if m == "jogos" else e
	modo = m
	pagina = 0
	jogo = null
	g._open("partida")
	_chave = ""
	_prepara(g)
	g.sel = linhas(g).size()        # o foco começa em Jogar: quem não quer mudar nada só confirma de novo


func _prepara(g: Node) -> void:
	var k := "%s|%s|%s" % [ev["id"], meu(g), rival(g)]
	if k == _chave:
		return
	_chave = k
	_nota.clear()
	for s in 2:
		var cod := meu(g) if s == 0 else rival(g)
		var p := Roster.entrant(ev, cod, int(g.games().sd) if modo == "jogos" else Escalacao.MUNDO)
		p["eu"] = s == 0
		if s == 0:
			PlayerLooks.apply_to(p)
		if Escalacao.chave(ev) == "":
			elencos[s] = [p]
			ordem[s] = [0]
			forma[s] = ""
			continue
		elencos[s] = Escalacao.elenco(ev, p)
		var n: int = Escalacao.medidas(ev)[0]
		var g0 := Escalacao.guardada(ev, cod) if s == 0 else {}
		ordem[s] = Escalacao.valid_order(g0.get("o", []),elencos[s].size())
		forma[s] = str(g0.get("f", ""))
		if not forma[s] in Escalacao.formas(ev):
			forma[s] = Escalacao.costume(ev, cod) if s == 1 else ("" if Escalacao.formas(ev).is_empty() else str(Escalacao.formas(ev)[0]))
		if (ordem[s] as Array).size() < n:
			ordem[s] = range(elencos[s].size())


func titulares(s: int) -> Array:
	var n: int = Escalacao.medidas(ev)[0] if Escalacao.chave(ev) != "" else 1
	return (ordem[s] as Array).slice(0, n).map(func(i: int) -> Dictionary: return elencos[s][i])


## Leva a escalação para quem vai jogar: a seleção de cada lado recebe a ordem e a formação da tela.
func veste(g: Node, pessoas: Array) -> void:
	if Escalacao.chave(ev) == "" or g.base_ev.get("id", "") != ev.get("id", "-"):
		return
	_prepara(g)
	for p: Dictionary in pessoas:
		if p.get("eu", false):
			p["escala"] = {"o": ordem[0].duplicate(), "f": forma[0]}
		else:
			p["escala"] = {"o": [], "f": Escalacao.costume(ev, str(p["pais"]))}


## As páginas que têm o que escolher nesta prova.
func paginas(g: Node) -> Array:
	return range(3).filter(func(i: int) -> bool: return not linhas(g, i).is_empty())


## Linhas da página: [nome, chave, valor, explicação].
func linhas(g: Node, pg := -1) -> Array:
	match pagina if pg < 0 else pg:
		1: return _lugar()
		2: return _regras()
	return _partida(g)


## Linha feita da tabela PARTIDA do jogo.
func _opcao(k: String, nome := "") -> Array:
	for o: Array in JOGO.PARTIDA:
		if o[1] == k:
			return [nome if nome != "" else o[0], k, JOGO.opt_text(o), o[5]]
	return []


func _lugar() -> Array:
	var f := Lugares.familia(ev)
	var tipo := str(ev.get("p", {}).get("tipo", "")) if ev.get("p") is Dictionary else ""
	var s := str(ev.get("script", ""))
	var out := []
	if f == "tenis":
		out.append(_opcao("piso_tenis", "Piso"))
	if Lugares.QUADRAS.has(f) and (f != "tenis" or int(Save.opt("piso_tenis")) <= 1):
		var nome: String = {"mesa": "Mesa e piso", "praia": "Areia", "hoquei": "Campo", "tenis": "Cor da quadra dura"}.get(f, "Quadra")
		out.append([nome, "quadra", Lugares.QUADRAS[f][Lugares.quadra(f)][0], ""])
	if not Lugares.locais(f).is_empty():
		out.append([{"tenis": "Horário", "praia": "Horário", "3x3": "Horário", "futebol": "Estádio", "hoquei": "Estádio", "lacrosse": "Estádio"}.get(f, "Lugar"), "local", Lugares.locais(f)[Lugares.local(f)], ""])
	if f in ["futebol", "hoquei", "lacrosse"]:
		out.append(_opcao("hora", "Horário"))
	if f in ["futebol", "hoquei", "lacrosse"] or s in ["rugby", "flag"]:
		out.append(_opcao("clima", "Clima"))
	if f in ["futebol", "lacrosse"] or s in ["rugby", "flag"]:
		out.append(_opcao("gramado"))
	if not Lugares.aberta(ev) and (f in ["futebol", "hoquei", "lacrosse", "basquete", "volei", "handebol", "futsal", "badminton", "mesa", "squash", "piscina"] or s in ["swim", "air", "routine", "fight", "grapple", "fencing", "shooting", "lifting"]):
		out.append(_opcao("sede_3d"))
	out.append(_opcao("publico"))
	return out


func _regras() -> Array:
	var out := []
	if modo != "carreira":
		out.append(_opcao("edicao", "Regras de"))
	if Lugares.familia(ev) == "futebol":
		for k: String in ["imped", "vantagem", "cartoes"]:
			out.append(_opcao(k))
	return out


func _partida(g: Node) -> Array:
	if not livre(g):
		var q: Array = []
		if modo == "livre":
			q.append(["Seu país", "meu", Person.country(meu(g))["nome"]])
		elif modo == "jogos":
			q.append(_opcao("percurso", "Disputa"))
		elif VidaAtleta.atual != null and VidaAtleta.atual.completo():
			q.append(_opcao("percurso", "Disputa"))
		if modo != "livre" or not g.format in [g.Format.TRAINING, g.Format.ELITE]:
			q.append(_opcao("dif"))
		if duelo(ev):
			q.append(_opcao("dur", "Duração"))
		return q
	var out: Array = [["Sua seleção", "meu", Person.country(meu(g))["nome"]]]
	out.append(["Adversário" if duelo(ev) else "Rival na prova", "rival", Person.country(rival(g))["nome"]])
	if duelo(ev):
		out.append(["Disputa", "disputa", ["Jogo único", "Torneio completo"][int(Save.d["opcoes"].get("disputa", 0))]])
	else:
		out.append(["Disputa", "percurso", ["Desde as eliminatórias", "Final direta"][mini(int(Save.opt("percurso")), 1)]])
	if Escalacao.chave(ev) != "":
		if not Escalacao.formas(ev).is_empty():
			out.append(["Formação", "forma", forma[0]])
		out.append(["Escalação", "escala", "%d de geral" % Escalacao.geral(ev, titulares(0), forma[0])])
	out.append(["Plano", "plano", TelasProvas.choice(ev, float(g._last_plan))[0]])
	out.append(["Dificuldade", "dif", DIF[clampi(int(Save.opt("dif")), 0, 2)]])
	if duelo(ev):
		out.append(["Duração", "dur", DURA[clampi(int(Save.opt("dur")), 0, 3)]])
	return out


func passo(g: Node) -> void:
	_prepara(g)
	var ps := paginas(g)
	var salto := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if salto != 0 or (g._clicked and g._hover.begins_with("aba")):
		pagina = ps[posmod(ps.find(pagina) + salto, ps.size())] if salto != 0 else ps[int(g._hover.substr(3))]
		g.sel = 0
		Sfx.play("ui_move")
		return
	var l := linhas(g)
	g.sel = g._nav(l.size() + 1, mini(g.sel, l.size()))
	if g._back():
		_sai(g)
		return
	if Ctl.hit("x") or (g._clicked and g._hover == "joga"):
		_joga(g)
		return
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if g.sel >= l.size():
		if g._ok():
			_joga(g)
		return
	var k: String = l[g.sel][1]
	if d != 0:
		_muda(g, k, d)
		Sfx.play("ui_move")
	elif g._ok():
		match k:
			"meu", "rival":
				alvo = k
				g._open("pais_partida")
			"escala": abre_escala(g, 0)
			_:
				_muda(g, k, 1)
				Sfx.play("ui_move")


## Volta para a tela de onde a prova foi escolhida.
func _sai(g: Node) -> void:
	var de := modo
	modo = "livre"
	g._open({"jogos": "programa", "carreira": "vida"}.get(de, "lista"))
	if de == "jogos":
		g.sel = maxi(0, g.day_events(int(g.games()["dia"])).find(ev))


func _muda(g: Node, k: String, d: int) -> void:
	var o: Dictionary = Save.d["opcoes"]
	match k:
		"quadra", "local": Lugares.muda(k, Lugares.familia(ev), d)
		"piso_tenis", "hora", "sede_3d", "clima", "gramado", "publico", "edicao", "imped", "vantagem", "cartoes":
			for q: Array in JOGO.PARTIDA:
				if q[1] == k:
					var v := posmod(int(o[k]) + d, (q[3] as Array).size() if q[2] == "l" else 2)
					o[k] = v if q[2] == "l" else v == 1
			Save.apply()
		"meu", "rival":
			var cod := meu(g) if k == "meu" else rival(g)
			var outro := rival(g) if k == "meu" else meu(g)
			var i := DB.ordem.find(DB.country(cod))
			for q in 2:
				i = wrapi(i + d, 0, DB.ordem.size())
				if str(DB.ordem[i]["cod"]) != outro:
					break
			o["pais_livre" if k == "meu" else "rival_livre"] = str(DB.ordem[i]["cod"])
		"disputa": o["disputa"] = 1 - int(o.get("disputa", 0))
		"percurso": o["percurso"] = 1 - mini(int(o.get("percurso", 0)), 1)
		"forma": _muda_forma(d)
		"escala":
			pass
		"plano": g._last_plan = float(wrapi(int(g._last_plan) + d, -1, 2))
		"dif": o["dif"] = wrapi(int(o["dif"]) + d, 0, 3)
		"dur": o["dur"] = wrapi(int(o["dur"]) + d, 0, 4)
	_prepara(g)
	if k == "forma":
		Escalacao.guarda(ev, meu(g), ordem[0], forma[0])
	Save.write()


func _muda_forma(d: int) -> void:
	var f := Escalacao.formas(ev)
	if not f.is_empty():
		forma[0] = str(f[wrapi(f.find(forma[0]) + d, 0, f.size())])


func escolheu(g: Node, cod: String) -> void:
	if cod == (rival(g) if alvo == "meu" else meu(g)):
		# escolher o país do outro lado troca os dois de lugar
		Save.d["opcoes"]["rival_livre" if alvo == "meu" else "pais_livre"] = meu(g) if alvo == "meu" else rival(g)
	Save.d["opcoes"]["pais_livre" if alvo == "meu" else "rival_livre"] = cod
	Save.write()
	volta(g)


func volta(g: Node) -> void:
	g._open("partida")
	pagina = 0
	g.sel = 0 if alvo == "meu" else 1
	_prepara(g)


func _joga(g: Node) -> void:
	if Escalacao.chave(ev) != "":
		Escalacao.guarda(ev, meu(g), ordem[0], forma[0])
	var m := modo
	if m != "livre":
		modo = "livre"             # a montagem volta a valer para a prova livre
	g.open_event(ev, m)


# ------------------------------------------------------------------ escalação

func abre_escala(g: Node, s: int) -> void:
	lado = s
	_aviso = ""
	pega = -1
	_rolagem = 0
	if jogo == null:
		g._open("escalacao")


## Abre na pausa, com os times que estão em campo.
func abre_no_jogo(g: Node, s: TeamSport) -> void:
	jogo = s
	_aviso = ""
	ev = s.ev
	_chave = ""
	_nota.clear()
	for i in 2:
		elencos[i] = s.elenco_do_jogo(i)
		ordem[i] = range(elencos[i].size())
		forma[i] = str((s.P() if i == 0 else s.foe_p()).get("escala", {}).get("f", ""))
		if forma[i] == "" and not Escalacao.formas(ev).is_empty():
			forma[i] = str(Escalacao.formas(ev)[0])
	lado = 0
	pega = -1
	_rolagem = 0
	g.sel = 0


## Devolve true quando a tela deve fechar.
func passo_escala(g: Node) -> bool:
	var l: Array = ordem[lado]
	var n: int = Escalacao.medidas(ev)[0]
	g.sel = g._nav(l.size(), g.sel)
	var d := int(Ctl.hit("right") or Ctl.hit("r")) - int(Ctl.hit("left") or Ctl.hit("l"))
	if g._back():
		if pega >= 0:
			pega = -1
			_aviso = ""
			Sfx.play("ui_move")
			return false
		if jogo == null:
			Escalacao.guarda(ev, meu(g), ordem[0], forma[0])
			g._open("partida")
			g.sel = maxi(0, linhas(g).find_custom(func(x: Array) -> bool: return x[1] == "escala"))
		return true
	if Ctl.hit("y") or (g._clicked and g._hover == "lado"):
		lado = 1 - lado
		_aviso = ""
		pega = -1
		g.sel = 0
		Sfx.play("ui_move")
	elif lado == 1:
		return false                 # o time do rival é só para estudar
	elif d != 0 and Escalacao.formas(ev).size() > 1:
		_muda_forma(d)
		_aviso = ""
		if jogo != null:
			jogo.muda_forma(forma[0])
		Sfx.play("ui_move")
		Hud.speak("Formação " + forma[0])
	elif Ctl.hit("x") and jogo == null:
		var novo := Escalacao.melhor(ev, elencos[0], forma[0])
		for i in elencos[0].size():
			if not i in novo:
				novo.append(i)
		ordem[0] = novo
		pega = -1
		Sfx.play("ui_ok")
		Hud.speak("Melhor time escalado")
	elif jogo != null and jogo.trocas.limitado() and (Ctl.hit("x") or (g._clicked and g._hover == "bench")):
		_compare_bench(g, n)
	elif g._ok():
		if pega < 0:
			_aviso = ""
			pega = g.sel
			Sfx.play("ui_move")
		elif pega == g.sel:
			pega = -1
			_aviso = ""
		else:
			_troca(g, pega, g.sel, n)
			pega = -1
	return false


## A opção anunciada e o próximo toque no botão apontam para a mesma pessoa.
static func _next_choice(choices: Array, selected: int) -> Dictionary:
	var current := choices.find_custom(func(c: Dictionary) -> bool: return c.index == selected)
	return choices[(current + 1) % choices.size()]


func _compare_bench(g: Node, starters: int) -> void:
	var slot: int = pega if pega >= 0 and pega < starters else g.sel
	if slot >= starters:
		_aviso = "Marque primeiro quem está em campo"
		return
	var choices := LineupPanel.bench(jogo, forma[0], elencos[0], slot)
	if choices.is_empty():
		var state := jogo.trocas.status(0, slot)
		_aviso = state if state != "" else ("Sem substituições restantes" if jogo.subs_livres() == 0 else "Sem reservas disponíveis para a vaga")
		return
	pega = slot
	g.sel = _next_choice(choices, g.sel).index
	_aviso = "Compare as opções e confirme a troca quando quiser"
	Sfx.play("ui_move")


func _troca(g: Node, a: int, b: int, n: int) -> void:
	if jogo != null:
		var erro := jogo.pede_troca(mini(a, b), maxi(a, b))
		if erro != "":
			Sfx.play("ui_volta")
			jogo.hud.pop(erro, Hud.CORAL)
			_aviso = erro
			return
		_aviso = "Entra na próxima bola parada" if maxi(a, b) >= n else ""
		# A fila retira do banco a pessoa que vai entrar. Refazer a
		# lista evita que o segundo pedido aponte para outro reserva.
		elencos[0] = jogo.elenco_do_jogo(0)
		ordem[0] = range(elencos[0].size())
		g.sel = mini(a, b) if maxi(a, b) >= n else b
		_nota.clear()
		Sfx.play("ui_ok")
		return
	var t: int = ordem[0][a]
	ordem[0][a] = ordem[0][b]
	ordem[0][b] = t
	Sfx.play("ui_ok")


var _aviso := ""


# ------------------------------------------------------------------ desenho

func desenha(g: Node, h: Hud) -> void:
	_prepara(g)
	Ui.veil(h, h.W * 0.50)
	h.grad(Rect2(h.W - 760, 0, 240, h.H), Color(INK, 0), Color(INK, 0.86))
	h.draw_rect(Rect2(h.W - 520, 0, 520, h.H), Color(INK, 0.86))
	Ui.head(h, ev["esporte"], "", str(ev["esporte"]), Brand.place(ev["esporte"]).lightened(0.25))
	h.text(Vector2(M, 128), "%s, %s" % [ev["prova"], TelasProvas.SEX[ev["sexo"]]] if not str(ev["prova"]).contains(TelasProvas.SEX[ev["sexo"]]) else ev["prova"], 23, Hud.DIM, "texto", -1, 0, h.W * 0.5)
	var w := minf(600.0, h.W * 0.42)
	# páginas: o que se joga, onde e com que regra
	var ps := paginas(g)
	var top := 236.0
	var ax := M + h.key(Vector2(M, 184), "l", 28) + 22.0
	var nomes := ps.map(func(i: int) -> String: return ("Atleta" if i == 0 and not duelo(ev) else PAGINAS[i]))
	Ui.tabs(h, Vector2(ax, 184), nomes, ps.find(pagina), 27)
	for n: String in nomes:
		ax += h.text_w(n, 27, "destaque") + 40.0
	h.key(Vector2(ax - 14, 184), "r", 28)
	var l := linhas(g)
	var rh := minf(66.0, (h.H - top - 200.0) / l.size())
	if g.sel < l.size():
		Ui.pick(h, "partida%d" % pagina, Rect2(M - 20, top + g.sel * rh, w + 20, rh - 6))
	for i in l.size():
		var r := Rect2(M - 20, top + i * rh, w + 20, rh - 6)
		var on: bool = i == g.sel
		var c := Ui.row(h, r, on, str(i))
		var y := r.get_center().y + 1
		h.text(Vector2(M, y), l[i][0], 21, Color(c, 0.75), "texto_forte", -1)
		var x := r.end.x - 24.0
		if on and l[i][1] != "escala":
			h.arrow(Vector2(x, y), "▶", 8, c)
			x -= 22.0
		var tw := h.text(Vector2(x, y), l[i][2], 27, c, "destaque", 1, 0, w - 190)
		if l[i][1] in ["meu", "rival"]:
			h.flag(meu(g) if l[i][1] == "meu" else rival(g), Rect2(x - tw - 58, y - 15, 42, 31))
			tw += 58
		if on and l[i][1] != "escala":
			h.arrow(Vector2(x - tw - 18, y), "◀", 8, c)
	var by := top + l.size() * rh + 18.0
	Ui.button(h, Rect2(M - 20, by, w + 20, 64), "Entrar em campo" if Escalacao.chave(ev) in ["futebol", "futsal", "areia", "hoquei"] else ("Entrar em quadra" if Escalacao.chave(ev) != "" else "Começar"), g.sel == l.size(), str(l.size()), 32)
	if g.sel < l.size() and l[g.sel].size() > 3 and l[g.sel][3] != "":
		h.para(Vector2(M, by + 92.0), l[g.sel][3], 20, w, Hud.DIM.lightened(0.2))
	if pagina == 1:
		_onde(h, h.W - M - 420.0, 420.0)
	elif livre(g):
		_frente(g, h, h.W - M - 420.0, 420.0)
	else:
		_seu(g, h, h.W - M - 420.0, 420.0)
	Ui.foot(h, "{ok} escolhe     {left}{right} muda     {x} começa já     {back} volta")
	var say := "Entrar" if g.sel >= l.size() else "%s: %s" % [l[g.sel][0], l[g.sel][2]]
	if say != g._said:
		g._said = say
		Hud.speak(say)


## Página do lugar: a quadra escolhida vista de cima.
func _onde(h: Hud, x: float, w: float) -> void:
	var f := Lugares.familia(ev)
	if f == "":
		h.icon(ev["esporte"], Vector2(x + w * 0.5, h.H * 0.34), 220, Brand.place(ev["esporte"]).lightened(0.2))
		return
	Lugares.desenha(h, ev, Rect2(x, 90, w, 330))
	var y := 470.0
	if Lugares.QUADRAS.has(f):
		# as outras cores da família, em amostras
		var n: int = Lugares.QUADRAS[f].size()
		var cw := w / n
		for i in n:
			var c: Dictionary = Lugares.QUADRAS[f][i][1]
			var r := Rect2(x + i * cw + 4, y, cw - 8, 46)
			if i == Lugares.quadra(f):
				h.draw_rect(r.grow(4), Hud.CHALK)
			if c.is_empty():
				h.draw_rect(r, Color("#2b3340"))
				h.text(r.get_center(), "oficial", 16, Hud.WHITE, "texto_forte", 0, 0, cw - 12)
			else:
				h.draw_rect(r, Color(str(c.get("f", "#1f2530"))))
				h.draw_rect(r.grow_individual(-10, -10, -10, -10), Color(str(c.get("d", "#888888"))))
		y += 84.0


## Campanha, carreira e formatos sem rival escolhido: o seu atleta e os fundamentos dele.
func _seu(g: Node, h: Hud, x: float, w: float) -> void:
	var p: Dictionary = VidaAtleta.atual.pessoa() if modo == "carreira" and VidaAtleta.atual != null else elencos[0][0]
	h.flag(meu(g), Rect2(x + w * 0.5 - 62, 78, 124, 92))
	h.text(Vector2(x + w * 0.5, 200), Person.country(meu(g))["nome"], 32, Hud.WHITE, "destaque", 0, 0, w)
	h.text(Vector2(x + w * 0.5, 238), Person.full(p), 24, Hud.GOLD, "texto_forte", 0, 0, w)
	h.text(Vector2(x + w * 0.5, 268), Atributos.estilo_nome(p), 19, Hud.DIM, "texto", 0, 0, w)
	var y := 316.0
	for a: Array in Atributos.lista(p, 7):
		var v := roundi(100.0 * float(a[3]))
		h.text(Vector2(x, y), a[1], 20, Hud.WHITE, "texto", -1, 0, w - 80)
		h.text(Vector2(x + w, y), str(v), 24, cor_nota(v), "numero", 1)
		h.draw_rect(Rect2(x, y + 15, w, 4), Color(1, 1, 1, 0.13))
		h.draw_rect(Rect2(x, y + 15, w * v * 0.01, 4), cor_nota(v))
		y += 48.0


## As duas seleções lado a lado: nota geral, setores e fundamentos.
func _frente(g: Node, h: Hud, x: float, w: float) -> void:
	var cods := [meu(g), rival(g)]
	var mid := x + w * 0.5
	var cor := [Hud.TEAL, Hud.GOLD]
	for s in 2:
		var cx := x + w * (0.22 if s == 0 else 0.78)
		h.flag(cods[s], Rect2(cx - 48, 78, 96, 70))
		h.text(Vector2(cx, 174), Person.country(cods[s])["nome"], 28, Hud.WHITE, "destaque", 0, 0, w * 0.46)
		h.level(Vector2(cx - 40, 222), int(Person.country(cods[s])["nivel"]), Hud.GOLD)
	h.text(Vector2(mid, 114), "×", 40, Hud.DIM, "cartaz")
	var y := 262.0
	var rows: Array = []
	if Escalacao.chave(ev) != "":
		var a := titulares(0)
		var b := titulares(1)
		rows.append(["Geral", Escalacao.geral(ev, a, forma[0]), Escalacao.geral(ev, b, forma[1])])
		var sa := Escalacao.setores(ev, a, forma[0])
		var sb := Escalacao.setores(ev, b, forma[1])
		for q: Array in sa:
			for z: Array in sb:
				if z[0] == q[0]:
					rows.append([q[0], q[1], z[1]])
	else:
		for r: Array in TelasProvas.Scouting.rows(elencos[0][0], elencos[1][0]).slice(0, 7):
			rows.append(r)
	for i in rows.size():
		var big := i == 0 and Escalacao.chave(ev) != ""
		_barra(h, x, y, w, rows[i], cor, 40.0 if big else 24.0)
		y += 62.0 if big else 46.0
	y += 10.0
	h.draw_rect(Rect2(x, y, w, 1), Color(1, 1, 1, 0.18))
	y += 26.0
	# os destaques de cada lado
	for s in 2:
		var ax := x if s == 0 else x + w
		var al := -1 if s == 0 else 1
		var p: Dictionary = elencos[s][0]
		if Escalacao.chave(ev) != "":
			p = elencos[s][Escalacao.medidas(ev)[1]]
		h.text(Vector2(ax, y), "Destaque" if Escalacao.chave(ev) != "" else "Atleta", 18, cor[s], "texto_forte", al)
		h.text(Vector2(ax, y + 28), Person.full(p), 22, Hud.WHITE, "destaque", al, 0, w * 0.48)
		h.text(Vector2(ax, y + 54), Atributos.estilo_nome(p), 18, Hud.DIM, "texto", al, 0, w * 0.48)
		if forma[s] != "":
			h.text(Vector2(ax, y + 82), forma[s], 24, Hud.WHITE, "numero", al)


func _barra(h: Hud, x: float, y: float, w: float, r: Array, cor: Array, sz: float) -> void:
	h.text(Vector2(x + w * 0.5, y), r[0], 20, Hud.WHITE, "texto_forte", 0, 0, w - 130)
	h.text(Vector2(x, y), str(r[1]), sz, cor[0], "numero", -1)
	h.text(Vector2(x + w, y), str(r[2]), sz, cor[1], "numero", 1)
	var span := w * 0.5 - 4.0
	var by := y + sz * 0.5 + 6.0
	h.draw_rect(Rect2(x, by, span, 4), Color(1, 1, 1, 0.13))
	h.draw_rect(Rect2(x + w - span, by, span, 4), Color(1, 1, 1, 0.13))
	var a := span * clampf(float(r[1]) / 100.0, 0, 1)
	var b := span * clampf(float(r[2]) / 100.0, 0, 1)
	h.draw_rect(Rect2(x + span - a, by, a, 4), cor[0])
	h.draw_rect(Rect2(x + w - span, by, b, 4), cor[1])


func _nota_de(s: int, i: int, f: String) -> int:
	var k := "%d|%d|%s" % [s, i, f]
	if not _nota.has(k) or jogo != null:
		_nota[k] = Escalacao.nota(elencos[s][i], f)
	return _nota[k]


static func cor_nota(n: int) -> Color:
	return Hud.TEAL if n >= 78 else (Hud.GOLD if n >= 62 else (Color("#ff9d42") if n >= 48 else Hud.CORAL))


func desenha_escala(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.80)
	var field := Escalacao.chave(ev) == "futebol"
	var cod: String = meu(g) if lado == 0 else rival(g)
	if jogo != null:
		cod = str((jogo.P() if lado == 0 else jogo.foe_p())["pais"])
	var n: int = Escalacao.medidas(ev)[0]
	var l: Array = ordem[lado]
	h.flag(cod, Rect2(M, 52, 68, 50))
	h.text(Vector2(M + 88, 78), Person.country(cod)["nome"], 46, Hud.WHITE, "cartaz", -1, 0, h.W * 0.34)
	h.clickables.append([Rect2(M, 44, 420, 66), "lado"])
	if field:
		var start := M + 101.0 + h.W * 0.34
		LineupPanel.shape_header(h, forma[lado], start, h.W - M - start)
	var sub := "Geral %d" % Escalacao.geral(ev, titulares(lado), forma[lado])
	if forma[lado] != "":
		sub += "   ·   " + forma[lado]
	if jogo != null and lado == 0:
		sub += "   ·   " + ("%d substituições restantes" % jogo.subs_livres() if jogo.trocas.limitado() else "trocas livres")
	h.text(Vector2(M, 128), sub, 22, Hud.DIM.lightened(0.2), "texto_forte", -1)
	# lista: titulares e banco
	var space := h.W - 2.0 * M
	var w := minf(560.0, h.W * 0.36) if not field else minf(560.0, space * 0.38)
	var top := 158.0
	var rh := 39.0
	var per := maxi(1, int((h.H - top - 106.0) / rh))
	_rolagem = clampi(_rolagem, g.sel - per + 1, g.sel)
	_rolagem = clampi(_rolagem, 0, maxi(0, l.size() - per))
	Ui.pick(h, "escala", Rect2(M - 14, top + (g.sel - _rolagem) * rh, w + 14, rh - 3), 12)
	for k in mini(per, l.size() - _rolagem):
		var i: int = k + _rolagem
		var p: Dictionary = elencos[lado][l[i]]
		var r := Rect2(M - 14, top + k * rh, w + 14, rh - 3)
		var c := Ui.row(h, r, i == g.sel, str(i))
		if i == pega:
			h.draw_rect(Rect2(r.position.x, r.position.y, 6, r.size.y), Hud.CORAL)
		if i == n and k > 0:
			h.draw_rect(Rect2(M - 14, r.position.y - 2, w + 14, 2), Color(Hud.GOLD, 0.8))
		var y := r.get_center().y + 1
		var f := Escalacao.funcao(ev, forma[lado], i) if i < n else str(p.get("funcao", "atacante"))
		var name := Escalacao.vaga(ev, forma[lado], i)
		if field and i >= n and pega >= 0 and pega < n:
			f = Escalacao.funcao(ev, forma[lado], pega)
		if field and jogo != null:
			if i < n:
				var state := jogo.trocas.status(lado, i)
				if not state.is_empty():
					name = "FORA" if state == "Expulsão" else "FILA"
			elif p.get("saiu", false):
				name = "SAIU"
		h.text(Vector2(M, y), name, 17, Color(c, 0.75) if i < n else (Color(c, 0.75) if i == g.sel else Hud.GOLD), "texto_forte", -1)
		h.text(Vector2(M + 74, y), str(p.get("num", "")), 18, Color(c, 0.75), "numero", 0)
		h.text(Vector2(M + 100, y), Person.full(p), 21, c, "destaque", -1, 0, maxf(64.0, w - (220 if jogo != null else 168)))
		if jogo != null and lado == 0:
			var e := jogo.folego_de(p)
			h.draw_rect(Rect2(r.end.x - 118, y - 3, 46, 5), Color(c, 0.2))
			h.draw_rect(Rect2(r.end.x - 118, y - 3, 46 * e, 5), Hud.TEAL if e > 0.6 else (Hud.GOLD if e > 0.35 else Hud.CORAL))
		var q := _nota_de(lado, l[i], f)
		h._box(Rect2(r.end.x - 56, y - 14, 44, 27), cor_nota(q), 0, 9, 0, 0)
		h.text(Vector2(r.end.x - 34, y), str(q), 21, INK, "numero")
	Ui.scroll(h, M + w + 8, top, per * rh, _rolagem, per, l.size())
	if field:
		var gap := clampf(space * 0.026, 18.0, 44.0)
		var panel := clampf(space * 0.285, 220.0, 435.0)
		var pitch := Rect2(M + w + gap, 156.0, space - w - panel - 2.0 * gap, h.H - 270.0)
		_campo(g, h, pitch, l, n)
		_football_card(g, h, h.W - M - panel, panel, l, n)
	else:
		_campo(g, h, Rect2(M + w + 46, 150, minf(400.0, h.W * 0.27), h.H - 260), l, n)
		_ficha(g, h, h.W - M - 330.0, 330.0, l, n)
	var foot := "{y} " + ("sua seleção" if lado == 1 else "adversário") + "     {back} volta"
	if lado == 0:
		var option := "{x} melhor time     " if jogo == null else ("{x} comparar banco     " if field else "")
		foot = ("{ok} trocar     " if pega >= 0 else "{ok} marcar     ") + ("{l}{r} formação     " if Escalacao.formas(ev).size() > 1 else "") + option + foot
	Ui.foot(h, foot)
	if _aviso != "" and jogo != null:
		h.text(Vector2(h.W * 0.5, h.H - 92), _aviso, 22, Hud.GOLD, "texto_forte")
	var say := Person.full(elencos[lado][l[g.sel]])
	if field:
		var person: Dictionary = elencos[lado][l[g.sel]]
		say += ", " + (Escalacao.vaga(ev, forma[lado], g.sel) if g.sel < n else "reserva de " + LineupPanel.natural(person))
		if jogo != null and lado == 0:
			say += ", vigor %d por cento" % roundi(jogo.folego_de(person) * 100.0)
	if say != g._said:
		g._said = say
		Hud.speak(say)


## Desenho do campo com cada titular no lugar dele.
func _campo(g: Node, h: Hud, r: Rect2, l: Array, n: int) -> void:
	var quadra := Escalacao.chave(ev) in ["basquete", "3x3", "volei", "handebol"]
	h._box(r, Color("#7d5a38") if quadra else (Color("#1f6fa3") if Escalacao.chave(ev) == "polo" else (Color("#c9a56a") if Escalacao.chave(ev) == "areia" else Color("#1d5c34"))), 0, 0, 0, 0)
	if not quadra:
		for i in 8:
			if i % 2 == 0:
				h.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * i / 8.0, r.size.x, r.size.y / 8.0), Color(1, 1, 1, 0.035))
	var c := Color(1, 1, 1, 0.42)
	var q := r.grow(-10)
	h.draw_rect(q, c, false, 1.5)
	# basquete e vôlei mostram só a metade em que o time ataca
	var meia := Escalacao.chave(ev) in ["basquete", "3x3", "volei"]
	if not meia:
		h.draw_line(Vector2(q.position.x, q.get_center().y), Vector2(q.end.x, q.get_center().y), c, 1.5)
		h.draw_arc(q.get_center(), q.size.x * 0.13, 0, TAU, 40, c, 1.5, true)
	elif Escalacao.chave(ev) == "volei":
		h.draw_line(Vector2(q.position.x, q.position.y + q.size.y * 0.33), Vector2(q.end.x, q.position.y + q.size.y * 0.33), c, 1.5)
	else:
		h.draw_arc(Vector2(q.get_center().x, q.position.y + q.size.y * 0.06), q.size.x * 0.45, 0, PI, 60, c, 1.5, true)
	for s: float in ([0.0] if Escalacao.chave(ev) in ["basquete", "3x3"] else ([] if meia else [0.0, 1.0])):
		var ah := q.size.y * 0.13
		h.draw_rect(Rect2(q.position.x + q.size.x * 0.22, q.position.y if s == 0.0 else q.end.y - ah, q.size.x * 0.56, ah), c, false, 1.5)
	var pos := Escalacao.desenho(ev, forma[lado])
	# quadra de vôlei e meia quadra: o time ocupa a altura toda
	var y0 := 1.0
	var y1 := 0.0
	for v: Vector2 in pos:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	for i in mini(n, pos.size()):
		var v: Vector2 = pos[i]
		var u := lerpf(0.07, 0.90, (v.y - y0) / maxf(0.01, y1 - y0))
		var at := Vector2(q.get_center().x + v.x * q.size.x * 0.46, q.end.y - u * q.size.y)
		at.x = h.glide("vx%d" % i, at.x)
		at.y = h.glide("vy%d" % i, at.y)
		var p: Dictionary = elencos[lado][l[i]]
		var on: bool = i == g.sel or i == pega
		var cor := Person.col(str(p["pais"]), 0)
		h.draw_circle(at, 21.0 if on else 17.0, Hud.CHALK if i == g.sel else (Hud.CORAL if i == pega else Color(INK, 0.7)))
		h.draw_circle(at, 15.0, cor)
		h.text(at + Vector2(0, 1), str(p.get("num", "")), 17, INK if cor.get_luminance() > 0.45 else Hud.WHITE, "numero")
		h.text(at + Vector2(0, 29), str(p["sobrenome"]), 16, Hud.WHITE, "texto_forte", 0, 4, 110)


## A comparação usa a mesma posição para quem entra e quem sai.
func _football_card(g: Node, h: Hud, x: float, width: float, order: Array, n: int) -> void:
	var view := LineupPanel.preview(g.sel, pega, n)
	var person: Dictionary = elencos[lado][order[view.x]]
	var other: Dictionary = elencos[lado][order[view.y]] if view.y >= 0 else {}
	var role := Escalacao.funcao(ev, forma[lado], view.z) if view.z >= 0 else str(person.get("funcao", ""))
	var description := LineupPanel.describe(ev, forma[lado], person, view.z)
	var rating := _nota_de(lado, order[view.x], role)
	var comparison := not other.is_empty()
	var gas := jogo.folego_de(person) if jogo != null else float(person.get("gas", 1.0))
	var style := Atributos.estilo_nome(person)
	var foot := "Pé esquerdo" if person.get("pe", person.get("mao", "D")) == "E" else "Pé direito"
	var stage := "Reserva" if view.x >= n else Escalacao.vaga(ev, forma[lado], view.x)
	if jogo != null and view.x < n:
		var state := jogo.trocas.status(lado, view.x)
		if state != "":
			stage = state
	elif jogo != null and person.get("saiu", false):
		stage = "Já saiu"
	var role_label := stage + "   ·   " + LineupPanel.natural(person) + "   ·   " + foot
	var short := h.H < 760.0
	var y := 170.0
	var line := 23.0 if short else 28.0
	h.text(Vector2(x, y), Person.full(person), 29, Hud.WHITE, "destaque", -1, 0, width)
	y += line + 4.0
	h.text(Vector2(x, y), role_label, 19, Hud.DIM.lightened(0.24), "texto_forte", -1, 0, width)
	y += line
	var spec: Dictionary = person.get("spec", {})
	var build := "%d anos   ·   %s m   ·   %d kg" % [int(spec.get("idade", 26)), Sport.num(float(spec.get("altura", 1.75)), 2),
		roundi(Person.Physique.weight_kg(spec, str(person.get("sexo", "m")) == "f"))]
	h.text(Vector2(x, y), build + "   ·   " + style, 18, Hud.WHITE, "texto", -1, 0, width)
	y += line + 9.0
	h.draw_rect(Rect2(x, y - 13, 4.0, line + 27.0), cor_nota(rating))
	h.text(Vector2(x + 12, y), str(description[0]), 21, Hud.GOLD, "texto_forte", -1, 0, width - 57)
	h.text(Vector2(x + 12, y + line), str(description[1]), 17, Hud.WHITE, "texto", -1, 0, width - 57)
	h.text(Vector2(x + width, y + line * 0.48), str(rating), 32, cor_nota(rating), "numero", 1)
	y += 2.0 * line + 7.0
	var vigor := "Vigor  %d%%" % roundi(100.0 * gas)
	if comparison:
		var previous := _nota_de(lado, order[view.y], role)
		var delta := rating - previous
		if jogo != null:
			vigor += "   ·   %d%% antes" % roundi(jogo.folego_de(other) * 100.0)
		h.text(Vector2(x, y), "Na vaga de " + str(other.get("sobrenome", "")), 19, Hud.WHITE, "texto_forte", -1, 0, width - 55)
		h.text(Vector2(x + width, y), "%+d" % delta, 20, Hud.TEAL if delta >= 0 else Hud.CORAL, "numero", 1)
		y += line
	h.text(Vector2(x, y), vigor, 18, LineupPanel.gas_color(gas), "texto_forte", -1, 0, width)
	h.draw_rect(Rect2(x, y + 14, width, 4), Color(Hud.WHITE, 0.16))
	h.draw_rect(Rect2(x, y + 14, width * gas, 4), LineupPanel.gas_color(gas))
	y += line + 11.0
	var rows := Atributos.lista(person)
	var weights := Atributos.pesos(str(person.get("mod", "")))
	var bonus: Dictionary = Atributos.FUNCOES.get(role, {})
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		return 0.6 * float(weights.get(a[0], 0.0)) + 14.0 * float(bonus.get(a[0], 0.0)) > 0.6 * float(weights.get(b[0], 0.0)) + 14.0 * float(bonus.get(b[0], 0.0)))
	var edge := h.H - 120.0
	if jogo != null and lado == 0 and view.z >= 0:
		edge -= 49.0
		var choices := LineupPanel.bench(jogo, forma[0], elencos[0], view.z)
		var tip := "Sem reserva disponível"
		if not choices.is_empty():
			var suggestion := _next_choice(choices, g.sel)
			var option: Dictionary = elencos[0][suggestion.index]
			tip = "%s   ·   %d na vaga   ·   %d%%" % [option.sobrenome, suggestion.rating, roundi(suggestion.gas * 100.0)]
			h.clickables.append([Rect2(x, edge + 4.0, width, 46.0), "bench"])
		h.text(Vector2(x, edge + 13), "OPÇÃO DO BANCO", 15, Hud.GOLD, "texto_forte", -1)
		h.text(Vector2(x, edge + 36), tip, 18, Hud.WHITE, "texto_forte", -1, 0, width)
	var gap := clampf((edge - y) / maxi(rows.size(), 1), 20.0, 38.0)
	for row: Array in rows:
		if y > edge - 7.0:
			break
		var value := roundi(100.0 * float(row[3]))
		h.text(Vector2(x, y), row[1], 18, Hud.WHITE, "texto", -1, 0, width - 87.0)
		h.text(Vector2(x + width, y), str(value), 20, cor_nota(value), "numero", 1)
		if comparison:
			var diff := value - roundi(100.0 * Atributos.v(other, row[0]))
			h.text(Vector2(x + width - 39, y), "%+d" % diff, 17, Hud.TEAL if diff >= 0 else Hud.CORAL, "numero", 1)
		if gap >= 27.0:
			h.draw_rect(Rect2(x, y + 11, width, 2), Color(Hud.WHITE, 0.16))
			h.draw_rect(Rect2(x, y + 11, width * value / 100.0, 2), cor_nota(value))
		y += gap


## Ficha do atleta escolhido; com outro marcado, os dois lado a lado.
func _ficha(g: Node, h: Hud, x: float, w: float, l: Array, n: int) -> void:
	var p: Dictionary = elencos[lado][l[g.sel]]
	var outro: Dictionary = elencos[lado][l[pega]] if pega >= 0 and pega != g.sel else {}
	h.text(Vector2(x, 172), Person.full(p), 30, Hud.WHITE, "destaque", -1, 0, w)
	var sp: Dictionary = p.get("spec", {})
	var txt := "%d anos" % int(sp.get("idade", 26))
	txt += "   ·   %s m   ·   %d kg" % [Sport.num(float(sp.get("altura", 1.75)), 2), roundi(Person.Physique.weight_kg(sp, str(p.get("sexo", "m")) == "f"))]
	h.text(Vector2(x, 204), txt, 20, Hud.DIM.lightened(0.2), "texto_forte", -1, 0, w)
	h.text(Vector2(x, 232), Atributos.estilo_nome(p) + (("   ·   contra " + str(outro["sobrenome"])) if not outro.is_empty() else ""), 20, Hud.GOLD, "texto_forte", -1, 0, w)
	var at := Atributos.lista(p)
	var w0 := Atributos.pesos(str(p.get("mod", "")))
	var f := Escalacao.funcao(ev, forma[lado], g.sel) if g.sel < n else str(p.get("funcao", ""))
	var ext: Dictionary = Atributos.FUNCOES.get(f, {})
	at.sort_custom(func(a: Array, b: Array) -> bool:
		return float(w0.get(a[0], 0.0)) + float(ext.get(a[0], 0.0)) > float(w0.get(b[0], 0.0)) + float(ext.get(b[0], 0.0)))
	var y := 272.0
	var rh := minf(42.0, (h.H - y - 120.0) / maxi(1, at.size()))
	for a: Array in at:
		var v := roundi(100.0 * float(a[3]))
		h.text(Vector2(x, y), a[1], 19, Hud.WHITE, "texto", -1, 0, w - 110)
		h.text(Vector2(x + w, y), str(v), 22, cor_nota(v), "numero", 1)
		if not outro.is_empty():
			var o := roundi(100.0 * Atributos.v(outro, a[0]))
			h.text(Vector2(x + w - 44, y), "%+d" % (v - o), 18, Hud.TEAL if v >= o else Hud.CORAL, "numero", 1)
		h.draw_rect(Rect2(x, y + 13, w, 3), Color(1, 1, 1, 0.12))
		h.draw_rect(Rect2(x, y + 13, w * v * 0.01, 3), cor_nota(v))
		y += rh
		if y > h.H - 120.0:
			break
