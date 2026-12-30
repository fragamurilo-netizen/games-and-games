class_name TelasProvas
extends RefCounted
## Escolha da prova livre, carregamento, apresentação da prova e pausa.

const M := Ui.M
const INK := Brand.INK
const Scouting := preload("res://scripts/ui/scouting.gd")
const SEX := {"m": "masculino", "f": "feminino", "x": "misto"}


static func list(g: Node, h: Hud) -> void:
	Ui.veil(h, h.W * 0.60)
	h.grad(Rect2(h.W - 660, 0, 260, h.H), Color(INK, 0), Color(INK, 0.84))
	h.draw_rect(Rect2(h.W - 400, 0, 400, h.H), Color(INK, 0.84))
	var l: Array = g.list()
	var e: Dictionary = l[g.sel] if g.sel < l.size() else {}
	var col := Brand.place(str(e.get("esporte", "")))
	h.text(Vector2(M, 78), "Prova livre", 50, Hud.WHITE, "cartaz", -1, 0, minf(325.0, h.W * 0.30))
	var lw := minf(640.0, h.W * 0.41)
	_selector(g, h)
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
		if g.format == g.Format.ELITE:
			b = 1 if Save.d["elite"].has(q["id"]) else 99
		elif g.format == g.Format.SERIES:
			b = 1 if Save.d["series"].has(q["id"]) else 99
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
	var foot_y := h.H - (326.0 if e.has("rm") else 226.0)
	var room := foot_y - 158.0
	if g._regras:
		# regulamento: como é na competição de verdade e o que esta versão encurta
		var rg: Array = g.rules().get(str(e["esporte"]), [])
		var y := 164.0
		for k in rg.size():
			h.text(Vector2(x, y), ["Na competição oficial", "Neste jogo"][k], 19, Hud.GOLD, "texto_forte", -1)
			y += 26.0 + g._help_line(h, Vector2(x, y + 18), str(rg[k]), pw, 18.0) + 14.0
		Regulamento.pela_opcao(int(Save.opt("edicao")))
		h.text(Vector2(x, y), "Formato  ·  " + str(Regulamento.edicao()["nome"]), 19, Hud.GOLD, "texto_forte", -1)
		g._help_line(h, Vector2(x, y + 28), Regulamento.resumo(e), pw, 18.0)
	else:
		g._help_box(h, Vector2(x, 160), e["ajuda"], pw, room, e)
	var y := foot_y + 14.0
	h.draw_rect(Rect2(x, y - 12, pw, 1), Color(1, 1, 1, 0.2))
	var ls: Array = []
	if e.has("rm"):
		var rr: Dictionary = Save.d["recordes"].get(e["id"], {})
		var pais := str(Save.d["opcoes"].get("pais_livre", g.games().get("pais", "BRA")))
		var rj := Recordes.dos_jogos(e)
		ls = [["Recorde mundial", g.mark(e, float(Recordes.mundial(e)["v"]))]]
		if not rj.is_empty():
			ls.append(["Recorde dos Jogos", g.mark(e, float(rj["v"])) + ("  (%d)" % int(rj["ano"]) if rj.has("ano") else "")])
		ls += [["Recorde nacional", Recordes.nacional_txt(g, e, pais)], ["Sua melhor marca", str(rr["txt"]) if not rr.is_empty() else "nenhuma"]]
	else:
		ls = [["Melhor colocação", "%dº" % int(Save.d["total"][e["id"]]) if Save.d["total"].has(e["id"]) else "ainda não disputou"]]
	for q: Array in ls:
		h.text(Vector2(x, y + 10), q[0], 20, Hud.DIM, "texto", -1)
		h.text(Vector2(x + pw, y + 10), q[1], 26, Hud.WHITE, "numero", 1)
		y += 36.0 if ls.size() < 3 else 29.0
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
	g._help_box(h, Vector2(M, y + 24), ev["ajuda"], w, h.H - y - 215.0, ev)
	var rg: Array = g.rules().get(str(ev["esporte"]), [])
	if rg.size() > 0:
		h.text(Vector2(M, h.H - 168), "Na competição oficial", 21, Hud.GOLD, "texto_forte", -1)
		h.para(Vector2(M, h.H - 148), rg[0], 20, w, Hud.DIM.lightened(0.2))
	# as raias dão a volta no símbolo, uma atrás da outra
	var p := Vector2(h.W - M - 92.0, h.H - 176.0)
	if Hud.calm:
		h.art("simbolo", p, 110)
	else:
		h.art("simbolo_branco", p, 110, Color(1, 1, 1, 0.16))
	for i in (0 if Hud.calm else 3):
		var u := fposmod(g.t * 0.75 - 0.14 * i, 1.5)
		var pts := Brand.cut(Brand.lane(i), u - 0.5, u)
		if pts.size() > 1:
			for j in pts.size():
				pts[j] = p + pts[j] * 110.0 / 150.0
			h.draw_polyline(pts, Brand.LANES[i], 14.0 * 110.0 / 150.0, true)
	h.text(Vector2(p.x - 26, p.y + 60), "Preparando os atletas" if Mount.progress < 0.5 else "Montando a arena", 22, Hud.WHITE, "texto_forte", 1)
	g._load_k = lerpf(g._load_k, Mount.progress, 0.12) if Mount.progress > g._load_k else Mount.progress
	h.draw_rect(Rect2(p.x - 326, p.y + 82, 300, 4), Color(1, 1, 1, 0.18))
	h.draw_rect(Rect2(p.x - 326, p.y + 82, 300 * float(g._load_k), 4), Hud.WHITE)


## Cada prova interpreta o plano nos seus próprios cálculos de movimento,
## esforço ou posicionamento. A opção central mantém o ajuste original.
const PLANS := {
	"winter": ["Curva curta", "Vire com mais agilidade. A lâmina perde embalo.",
		"Linha longa", "Ganhe velocidade. Antecipe a troca de borda."],
	"race_track": ["Final forte", "Saída gradual. Mais velocidade nos últimos 40 m.",
		"Explosão", "Acelere mais na saída. O ritmo cai antes da linha."],
	"field_jump": ["Passos curtos", "Mais controle da passada e menos velocidade na chamada.",
		"Embalado", "Entre mais rápido. O ritmo da chamada exige precisão."],
	"field_throw": ["Setor seguro", "Menos desvio lateral e menor velocidade de saída.",
		"Potência", "Mais velocidade na soltura. Um atraso amplia o desvio."],
	"swim": ["Deslize", "Poupe energia com braçadas mais longas e lentas.",
		"Tração", "Mais propulsão por braçada. O lactato sobe depressa."],
	"boat_race": ["Cadência leve", "Poupe energia em cada remada e perca impulso.",
		"Pá carregada", "Ganhe força por remada. O desgaste aumenta."],
	"race_run": ["Economia", "Passo mais curto: gasta menos por metro e chega com chute menor.",
		"Potência", "Passada longa: chute mais forte no fim, com mais gasto por metro."],
	"race_pace": ["Economia", "Picos de velocidade menores para poupar energia.",
		"Ataque", "Arranque mais forte. Sustentar o ritmo custa energia."],
	"track_cycling": ["Relação leve", "Arranque antes de todos. As pernas giram demais na reta.",
		"Relação pesada", "Mais velocidade no fim. Demora para embalar."],
	"track_team": ["Relação leve", "A equipe arranca antes. As pernas giram demais nas últimas voltas.",
		"Relação pesada", "Mais velocidade no fim. A saída do bloco demora."],
	"track_bunch": ["Relação leve", "Responde na hora aos ataques. As pernas giram demais no sprint.",
		"Relação pesada", "Mais velocidade na chegada. Demora para embalar."],
	"time_trial": ["Motor constante", "Sustenta mais potência, com reserva menor para as rampas.",
		"Reserva maior", "Mais fôlego para subidas e retomadas. Sustenta um pouco menos."],
	"road_race": ["Motor constante", "Sustenta mais potência no plano, com menos reserva para atacar.",
		"Reserva maior", "Ataques e sprint mais longos. Sustenta um pouco menos."],
	"pentathlon": ["Reserva", "Poupe energia na água e na pista para estabilizar a mira.",
		"Ritmo alto", "Force na água e na pista. Recupere o fôlego para atirar."],
	"combined": ["Constância", "Menos risco em cada prova: marca segura e pernas para as próximas.",
		"Ataque", "Mais velocidade e mais erro em cada prova. Um zero custa o pódio."],
	"archery": ["Puxada suave", "Mira mais estável. Leva mais tempo para tensionar o arco.",
		"Puxada rápida", "Arme o arco mais cedo e lide com maior oscilação."],
	"shooting": ["Apoio firme", "Mira mais estável. Os ajustes finos demoram mais.",
		"Mira solta", "Reposicione depressa. A oscilação é maior."],
	"skeet": ["Varredura curta", "Acompanhe com precisão. Vire mais devagar e retome antes.",
		"Varredura ampla", "Cubra mais céu. A mira demora mais a se recuperar."],
	"golf": ["Swing curto", "Reduza a dispersão e a distância fora do green.",
		"Swing longo", "Ganhe alcance. Erros de contato acentuam o efeito."],
	"lifting": ["Base firme", "Mais estabilidade no alto. Exige precisão na puxada.",
		"Puxada fluida", "Mais margem ao soltar. Controle o balanço na recepção."],
	"air": ["Abertura rápida", "Mais tempo para frear. Entrar em posição leva mais tempo.",
		"Grupamento rápido", "Gire antes. Antecipe a abertura para frear."],
	"gym_geral": ["Regularidade", "Mais margem para concluir cada série. Cravar exige precisão extra.",
		"Amplitude", "Mais espaço para cravar em cada aparelho. Desvios grandes custam mais."],
	"routine": ["Regularidade", "Mais margem para concluir. Cravar exige precisão extra.",
		"Amplitude", "Mais espaço para cravar. Desvios grandes custam mais."],
	"fight": ["Cadência leve", "Golpes mais lentos poupam fôlego para combinações.",
		"Pressão rápida", "Golpeie mais depressa. A sequência longa esgota o fôlego."],
	"grapple": ["Pegada móvel", "Troque de direção cedo. Menos força no contato.",
		"Pegada firme", "Desloque o rival com força. Gasta mais e demora para inverter."],
	"fencing": ["Recuo rápido", "Recue depressa e avance com cautela.",
		"Marcha", "Ganhe terreno mais cedo. Recue com menos velocidade."],
	"racket": ["Passos econômicos", "Mova-se com economia e acelere aos poucos.",
		"Arranque", "Chegue mais cedo à jogada. Custa mais fôlego."],
	"volley": ["Saque colocado", "Mais controle perto das linhas. A defesa tem tempo de chegar.",
		"Saque tenso", "Bola rápida. Erre o tempo e o desvio lateral aumenta."],
	"team": ["Bloco compacto", "Aproxime os apoios pelo centro. Sobram espaços nas alas.",
		"Amplitude", "Abra o ataque pelas alas. Os passes internos ficam mais longos."],
	"basket": ["Recomposição", "Poupe um atleta no rebote para fechar o contra-ataque.",
		"Rebote ofensivo", "Mais um jogador no rebote. Cuidado com a volta."],
	"rugby": ["Apoio curto", "Encurte os passes e chegue cedo à disputa pela bola.",
		"Linha larga", "Estique a defesa. Os apoios ficam longe do contato."],
	"flag": ["Rotas curtas", "Corte mais cedo, com menos ganho por passe.",
		"Rotas fundas", "Receba mais longe. A proteção precisa durar mais."],
	"baseball": ["Contato", "Acerte com mais margem de tempo. A bola sai mais lenta.",
		"Swing longo", "Busque a cerca com maior velocidade e menos margem de tempo."],
	"cricket": ["Rasteira", "Baixe a trajetória para evitar capturas. Menos alcance.",
		"Por cima", "Busque a borda do campo. A bola fica mais tempo no ar."],
	"dirt": ["Relação curta", "Retome mais cedo. A pedalada satura nas retas.",
		"Relação longa", "Velocidade nas retas. A retomada fica mais lenta."],
	"surf": ["Prancha curta", "Troque de borda depressa. Menos velocidade em linha.",
		"Prancha longa", "Ganhe na parede. Comece as curvas mais cedo."],
	"skate": ["Curvas fechadas", "Vire em pouco espaço. A curva consome mais embalo.",
		"Curvas abertas", "Mantenha o embalo. Precisará de espaço para virar."],
	"climb": ["Estática", "Dose o impulso com calma e poupe os antebraços.",
		"Dinâmica", "Carregue o salto depressa. Cada lance gasta mais força."],
	"climb_speed": ["Apoios seguros", "Mais margem no contato e mais tempo em cada agarra.",
		"Em sequência", "Suba depressa. Atrasos e saltos exigem mais precisão."],
	"sail": ["Manobra", "Gire depressa. Perde velocidade em vento constante.",
		"Velocidade", "Aproveite os bordos longos. Antecipe as viradas."],
	"slalom": ["Pivô", "Gire mais perto da porta. Menos impulso para avançar.",
		"Projeção", "Avance com remadas fortes. Abra a curva antes da porta."],
	"equestrian": ["Galope reunido", "Reduza a velocidade depressa. Retomadas mais suaves.",
		"Galope estendido", "Acelere rápido e comece a frear antes dos obstáculos."],
	"hip_adestramento": ["Regularidade", "Mais margem no ritmo. A nota máxima da figura cai.",
		"Expressão", "Mais pontos por figura. A cadência exige precisão."],
}


static func choice(ev: Dictionary, plan: float) -> Array:
	var pair: Array = PLANS.get(ev["id"], PLANS[ev["script"]])
	if is_zero_approx(plan):
		return ["Equilíbrio", "Outros planos   ·   %s   /   %s" % [pair[0], pair[2]]]
	return pair.slice(0, 2) if plan < 0.0 else pair.slice(2, 4)


static func _strategy(g: Node, h: Hud, x: float, width: float) -> void:
	var plan: float = g.sport.game_plan
	var row := choice(g.ev, plan)
	var y := h.H - 252.0
	var r := Rect2(x, y, width, 145)
	var color := Hud.TEAL if not g.elite() else Hud.GOLD
	h.slab(r, Color(INK, 0.94), 24)
	h.draw_rect(Rect2(x, y, 5, 145), color)
	var mode := "PLANO DE PROVA"
	if g.training():
		mode = "TREINO   ·   Sem recordes"
	elif g.elite():
		mode = "ELITE   ·   %d / %d ouros" % [Save.d["elite"].size(), DB.sports.size()]
	elif g.rivalry():
		mode = "%s   ·   %s   ·   vence com 2" % [g.series.label, g.series.score()]
	h.text(Vector2(x + 22, y + 23), mode, 19, color, "texto_forte", -1, 0, width - 132)
	if g.training() and not g.paused:
		h.hint_at(Vector2(r.end.x - 147, y + 22), "{guide} guia" if g.guide_shortcut() else "{start} guia", 18)
	else:
		for i in 3:
			h.draw_rect(Rect2(r.end.x - 96 + 23 * i, y + 20, 18, 5), color if i == int(plan) + 1 else Color(Hud.WHITE, 0.22))
	for j in 2:
		var p := Vector2(x + 23 + 49 * j, y + 62)
		h.key(p, (["left", "right"] if g.paused else ["up", "down"])[j], 30)
		h.clickables.append([Rect2(p.x - 9, y + 38, 48, 48), "plan_left" if j == 0 else "plan_right"])
	var space := width - 146
	if g.plan_bests.has(int(plan)):
		var best: String = "Melhor  ·  " + str(g.plan_bests[int(plan)]["txt"])
		var limit := space * 0.45
		space -= minf(limit, h.text_w(best, 20, "texto_forte")) + 12
		h.text(Vector2(r.end.x - 22, y + 62), best, 20, color, "texto_forte", 1, 0, limit)
	h.text(Vector2(x + 124, y + 61), row[0], 32, Hud.WHITE, "destaque", -1, 0, space)
	h.para(Vector2(x + 22, y + 88), row[1], 19, width - 42, Hud.CHALK, "texto_forte")


## Apresentação da prova, por cima da cena.
static func intro(g: Node, h: Hud) -> void:
	var ev: Dictionary = g.ev
	var col := Brand.place(ev["esporte"])
	var u := Hud.ease_out(clampf(g.sport.pt / 0.5, 0, 1)) if not Hud.calm else 1.0
	h.al = u
	h.grad(Rect2(0, 0, h.W * 0.62, h.H), Color(INK, 0.80), Color(INK, 0))
	var x := M - 40.0 * (1.0 - u)
	h.icon(ev["esporte"], Vector2(x + 34, 96), 68, col.lightened(0.25))
	var pw := minf(470.0, h.W * 0.36)
	var title_width := minf(h.W * 0.52, h.W - pw - 2.0 * M - 112.0)
	h.text(Vector2(x + 88, 78), ev["prova"], 46, Hud.WHITE, "cartaz", -1, 0, title_width)
	h.text(Vector2(x + 90, 118), "%s, %s" % [ev["esporte"], SEX[ev["sexo"]]], 23, Hud.DIM.lightened(0.25), "texto_forte", -1)
	var w := minf(560.0, h.W * 0.38)
	var hh := minf(400.0, h.H - 485.0)
	h.text(Vector2(x, 194), "Como jogar", 21, Hud.GOLD, "texto_forte", -1)
	g._help_box(h, Vector2(x, 220), ev["ajuda"], w, hh)
	var ps: Array = g.people
	if not ps.is_empty():
		# a ficha de quem está em destaque: o seu atleta e, com esquerda e direita, cada adversário
		var i := clampi(g.sport.destaque, 0, ps.size() - 1)
		var q: Dictionary = ps[i]
		var tag := "" if not ev.get("time", false) else (", capitã" if str(q.get("sexo", "m")) == "f" else ", capitão")
		var px := h.W - pw - M + 60.0 * (1.0 - u)
		var ph := Scouting.draw(g, h, px, 62, pw) if g.show_matchup else (h.career(q, px, 62, pw, ev) if g.show_career else h.profile(q, px, 62, pw, tag, ev))
		if g.show_matchup:
			var line := 62.0 + ph + 27.0
			for side in 2:
				var arrow := Vector2(px + 26 + (pw - 52) * side, line)
				h.key(arrow, "left" if side == 0 else "right", 26)
				h.clickables.append([Rect2(arrow.x - 24, line - 22, 52, 44), "match_prev" if side == 0 else "match_next"])
			h.text(Vector2(px + pw * 0.5, line), "Trocar rival", 20, Hud.WHITE, "texto_forte", 0, 4)
		elif ps.size() > 1:
			var opponent := "Adversária" if q.get("sexo", "m") == "f" else "Adversário"
			h.text(Vector2(px, 62 + ph + 26), "Você" if q.get("eu", false) else opponent, 20, Hud.WHITE, "texto_forte", -1, 5)
			h.text(Vector2(px + pw, 62 + ph + 26), "%d de %d" % [i + 1, ps.size()], 20, Hud.WHITE, "numero", 1, 5)
	_strategy(g, h, x, minf(555.0, h.W * 0.43))
	h.al = 1.0
	if g.mode == "online":
		h.hint("Duelo online   •   Início automático em %d s" % maxi(1,ceili(5.0-g.sport.pt)))
		return
	if g.sport.pt > 0.4:
		if ps.size() < 2:
			h.hint("{ok} começar")
			return
		var prefix := "{ok} começar     {left}{right} " + ("rival" if g.show_matchup else "ver os atletas")
		var action := "Carreira" if g.show_matchup else ("Biografia" if g.show_career else "Comparar")
		var prompt := prefix + "     " + ("{guide} " if g.guide_shortcut() else "") + action
		var sz := minf(27.0, 27.0 * (h.W - 2.0 * M) / h.hint_w(prompt, 27.0))
		h.hint(prompt, -1, sz)
		var left := (h.W - h.hint_w(prompt, sz)) * 0.5
		var start := left + h.hint_w(prefix, sz)
		if Hud.tips != 2:
			h.clickables.append([Rect2(start, h.H - 84, h.W - left - start + 15, 64), "matchup"])


# ------------------------------------------------------------------ pausa

## Opções da pausa: [nome, explicação, chave].
static func pausa_opcoes(g: Node) -> Array:
	var out := [["Continuar", "", "segue"]]
	if g.mode == "online":
		return out + [["Sair do duelo", "Encerra a conexão para os dois jogadores", "sair_rede"]]
	if g.sport is TeamSport and Escalacao.chave(g.ev) != "" and not g.local_duel():
		out.append(["Escalação", "Substituições, posições e formação", "escala"])
	out.append(["Recomeçar", "A prova volta ao começo", "recomeca"])
	out.append(["Opções", "Câmera, placar, som e acessibilidade", "opcoes"])
	out.append(["Sair da prova", "O resultado desta tentativa se perde", "sai"])
	if g.guide_available():
		out.append(["Guia de treino", "Veja cada comando e volte a este instante", "guia"])
	return out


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
	var options := pausa_opcoes(g)
	for i in options.size():
		var r := Rect2(M - 24, y0 + i * rh, w, rh - 8)
		h.clickables.append([r, str(i)])
		h.text(Vector2(M, r.get_center().y + 1), options[i][0], 36, INK if i == g.psel else Hud.WHITE, "destaque", -1)
	if Hud.voice:
		var say: String = "Pausa. " + ". ".join(options[g.psel].slice(0, 2))
		if say != g._said:
			g._said = say
			Hud.speak(say)
	if options[g.psel][1] != "":
		h.text(Vector2(M, y0 + rh * options.size() + 18), options[g.psel][1], 21, Hud.DIM.lightened(0.2), "texto", -1)
	if g.live_plan():
		_strategy(g, h, M, minf(555.0, h.W * 0.43))
	if g.sport is Duel and g.sport.cup != null:
		var label := "{guide} Como jogar" if g.show_group else "{guide} Classificação"
		h.hint_at(Vector2(h.W-M-246,h.H-103),label,22,Hud.GOLD)
		h.clickables.append([Rect2(h.W-M-270,h.H-129,285,52),"grupo"])
		if g.show_group:
			GroupBoard.draw(h,g.sport,true)
			Ui.foot(h, "{ok} escolhe     {start} continua")
			return
	# os comandos da prova sempre à mão
	var pw := minf(520.0, h.W * 0.40)
	var x := h.W - M - pw
	h.rect(Rect2(x - 32, 62, pw + 64, h.H - 190), Color(INK, 0.90), 24)
	h.icon(ev["esporte"], Vector2(x + 20, 110), 40, Brand.place(ev["esporte"]).lightened(0.25))
	h.text(Vector2(x + 56, 111), "Como jogar", 28, Hud.WHITE, "destaque", -1)
	g._help_box(h, Vector2(x, 150), ev["ajuda"], pw, h.H - 300)
	Ui.foot(h, "{ok} escolhe     {start} continua")


## O formato vale para a prova inteira, sem substituir as opções da campanha.
static func _selector(g: Node, h: Hud) -> void:
	var x := M + minf(325.0, h.W * 0.30) + 32.0
	var width := minf(590.0, h.W - M - minf(410.0, h.W * 0.32) - x - 36)
	var r := Rect2(x, 34, width, 73)
	var k: int = g.format
	var accent: Color = [Hud.CHALK, Hud.TEAL, Hud.GOLD, Hud.CORAL, Color("#7CCDFB")][k]
	h.slab(r, Color(INK, 0.94), 22)
	h.clickables.append([r, "formato"])
	h.draw_rect(Rect2(x, 34, 5, 73), accent)
	var kw := h.key(Vector2(x + 17, 71), "guide", 28)
	var label := x + kw + 31
	var room := r.end.x - label - 15
	# Margem da sequência de modos.
	h.text(Vector2(label, 54), "Modo  ·  " + str(g.FORMATS[k]), 24, accent, "destaque", -1, 0, room - 88)
	var sub := "Vale sua melhor marca"
	if k == g.Format.TRAINING:
		sub = "Ritmo reduzido e guia passo a passo"
	elif k == g.Format.ELITE:
		sub = "Difícil   ·   %d de %d ouros" % [Save.d["elite"].size(), DB.sports.size()]
	elif k == g.Format.SERIES:
		sub = "Supere o mesmo rival duas vezes   ·   %d/%d" % [Save.d["series"].size(),DB.sports.size()]
	elif k == g.Format.LOCAL:
		sub = "2 jogadores   ·   Um controle, por turnos"
	h.text(Vector2(label, 86), sub, 18, Hud.WHITE, "texto_forte", -1, 0, room)
	for i in g.FORMATS.size():
		h.draw_rect(Rect2(r.end.x - 92 + i * 16, 52, 11, 5), accent if i == k else Color(Hud.WHITE, 0.23))


## No treino é possível estudar uma ação por vez sem perder o instante da jogada.
static func guide(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.67)
	var prompts: Array = g.ev["ajuda"]
	var i: int = g.lesson
	var w := minf(h.W - 2 * M, 832.0)
	var line: String = prompts[i]
	var size := 28.0
	var height: float = g._help_line(h, Vector2.ZERO, line, w - 88, size, false)
	while height > h.H - 330 and size > 16:
		size -= 2.0
		height = g._help_line(h, Vector2.ZERO, line, w - 88, size, false)
	var r := Rect2(0, 0, w, maxf(340.0, height + 246.0))
	r.position = (Vector2(h.W, h.H) - r.size) * 0.5
	h.slab(r, Color(INK, 0.98), 40)
	var p := r.position + Vector2(44, 42)
	h.text(p, "TREINO EM PAUSA", 21, Hud.TEAL, "texto_forte", -1)
	h.text(Vector2(r.end.x - 44, p.y), "%d / %d" % [i + 1, prompts.size()], 25, Hud.WHITE, "numero", 1)
	h.text(p + Vector2(0, 50), g.ev["prova"], 39, Hud.WHITE, "destaque", -1, 0, w - 88)
	var stride := (w - 82) / prompts.size()
	for j in prompts.size():
		h.draw_rect(Rect2(p.x + j * stride, p.y + 88, stride - 6, 5), Hud.TEAL if j == i else Color(Hud.WHITE, 0.2))
	g._help_line(h, p + Vector2(0, 122), line, w - 88, size)
	var y := r.end.y - 56
	for j in 2:
		var x := p.x + j * 70
		h.clickables.append([Rect2(x - 10, y - 25, 60, 50), "anterior" if j == 0 else "seguinte"])
		h.key(Vector2(x, y), "left" if j == 0 else "right", 32)
	h.text(Vector2(p.x + 132, y), "Ver dicas", 21, Hud.DIM, "texto_forte", -1)
	var button := Rect2(r.end.x - 266, y - 29, 222, 58)
	h.slab(button, Hud.TEAL if g._hover == "retomar" else Hud.CHALK, 16)
	h.clickables.append([button, "retomar"])
	var bw := h.key(button.position + Vector2(15, 29), "ok", 26)
	h.text(button.position + Vector2(30 + bw, 29), "Retomar", 26, INK, "destaque", -1)
