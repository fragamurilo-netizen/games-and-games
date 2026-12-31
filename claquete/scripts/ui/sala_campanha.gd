class_name SalaCampanha
extends RefCounted
## A cabine do Cine Aurora: as sete latas na parede, o que cada uma ensina e o que já foi conquistado.
## Daqui a pessoa abre uma lata, continua a que parou ou revê uma sessão.

const METAIS := ["b08a4a", "9aa2aa", "a8705a", "8a9a8a", "b0a070", "8a8aa0", "c0a060"]


static func abrir(j, sel := "") -> void:
	if j.m: j.define_veloc(0)
	if not Campanha.viu("abertura"):
		Campanha.marca_visto("abertura")
		Cinejornal.passar(j, [{"cartela": "Campanha", "txt": Campanha.dados().titulo, "sub": Campanha.dados().frase}] + Campanha.dados().abertura, func(): abrir(j, sel))
		return
	if sel == "":
		for l in Campanha.latas(): if Campanha.aberta_para_jogar(l.id): sel = l.id
	var s := SalaPintada.abrir(j, "cabine", true)
	s.telao.com_epoca = false      # a cabine é de hoje, mesmo vista de dentro de uma lata de 1947
	s.telao.mostra("cabine", 2027)
	s.set_meta("sel", sel)
	s.tecla = func(e: InputEvent) -> bool:
		if e.keycode in [KEY_LEFT, KEY_RIGHT]:
			var n := clampi(Campanha.numero(s.get_meta("sel")) + (1 if e.keycode == KEY_RIGHT else -1), 1, Campanha.latas().size())
			_monta(s, Campanha.latas()[n - 1].id)
			return true
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER] and Campanha.aberta_para_jogar(s.get_meta("sel")):
			if guardada() == s.get_meta("sel"): continuar(j)
			else: pedir(j, s.get_meta("sel"))
			return true
		return false
	_monta(s, sel)


## A lata que ficou guardada pela metade; vazio se não houver.
static func guardada() -> String:
	if not Mundo.existe(Campanha.VAGA): return ""
	return String(Mundo.ficha_vaga(Campanha.VAGA).get("lata", ""))


static func _monta(s: SalaPintada, sel: String) -> void:
	var j = s.jogo
	s.set_meta("sel", sel)
	Ui.limpar(s.pagina)
	s._presos.clear()
	var l := Campanha.lata(sel)
	var total := Campanha.total_estrelas()
	if Ui.cel:
		_em_pe(s, sel)
		return
	Ui.no_escuro(func():
		# cabeçalho
		var placar := Ui.linha([Icone.no("estrela", 26, Ui.AMARELO), Ui.fixa(Ui.tit("%d de %d" % [total, Campanha.latas().size() * 3], 34), Ui.AMARELO)], 8)
		placar.tooltip_text = "Uma estrela por lata vencida e mais uma por objetivo de bônus."
		var cab := Ui.linha([Ui.coluna([Ui.sobretitulo("Campanha", Ui.AMARELO, 13), Ui.sombreia(Ui.tit(Campanha.dados().titulo, 62, Cinejornal.CREME)), Ui.sombreia(Ui.fixa(Ui.rot(Campanha.dados().frase, 17), Color("eadcc8")))], -4), Ui.espaco(40), placar], 10)
		s.painel(cab, 46, 26, 1120, 190)
		# as sete latas
		var fila := Ui.linha([], 6)
		for x in Campanha.latas(): fila.add_child(Lata.nova(x, x.id == sel, func(): _monta(s, x.id)))
		s.painel(fila, 40, 196, 1070, 408)
		# a ficha da lata escolhida
		s.painel(_ficha(s, l), 40, 420, 1070, -76)
		# quem cuida da cabine
		var fala := "Escolha uma lata. A luz do projetor faz o resto." if total == 0 else ("Faltam %d. Eu seguro o foco." % (Campanha.latas().size() - Campanha.herancas().size()) if not Campanha.completa() else "A prateleira está completa. A casa é sua.")
		var nic := Ui.linha([Hud.Medalha.nova(Cinejornal.rosto("nicanor"), 64.0, Ui.AMARELO), Ui.cresce(Ui.coluna([Ui.fixa(Ui.sobretitulo("Seu Nicanor", Ui.AMARELO, 12), Ui.AMARELO), Ui.sombreia(Ui.fixa(Ui.rot(fala, 16, Ui.TINTA, false, true), Cinejornal.CREME))], 1))], 12)
		s.painel(nic, -500, -168, -40, -80)
		var rever := Ui.bot("Rever a abertura", func(): Cinejornal.passar(j, Campanha.dados().abertura))
		var pe := [Ui.bot_ic("voltar", j._fecha_camada, "Esc", 17, "Voltar"), rever]
		if Campanha.completa(): pe.append(Ui.bot("Rever a reabertura", func(): Cinejornal.passar(j, Campanha.dados().final)))
		pe.append(Ui.espaco())
		pe.append(Ui.rot("← →  trocar de lata   ·   Enter  abrir   ·   Esc  voltar", 14, Ui.CINZA))
		s.pe(pe))


## A ficha: a pintura da cidade, o que a lata ensina, os objetivos e o que ela deixa de herança.
static func _ficha(s: SalaPintada, l: Dictionary) -> Control:
	var j = s.jogo
	var n := Campanha.numero(l.id)
	var feita := Campanha.feita(l.id)
	var aberta := Campanha.aberta_para_jogar(l.id)
	var tinta := Pecas.TINTA_PAPEL
	var cinza := Pecas.CINZA_PAPEL
	var arte := Gravura.nova(l.abre[0].arte, 150, 3)
	arte.custom_minimum_size = Vector2(264, 150)
	arte.longe = not aberta
	var esq := Ui.coluna([arte], 8)
	if feita.get("titulo", "") != "":
		var capa := TextureRect.new()
		capa.texture = Capa.textura(feita.capa, 160) if not feita.get("capa", {}).is_empty() else null
		capa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		capa.custom_minimum_size = Vector2(66, 99)
		capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tx := Ui.coluna([Ui.fixa(Ui.sobretitulo("O filme desta lata", cinza, 11), cinza), Ui.corta(Ui.fixa(Ui.rot(feita.titulo, 16, tinta, true), tinta)),
			Ui.fixa(Ui.rot("Crítica %d · %s" % [int(feita.get("critica", 0)), feita.get("renda", "")], 13), cinza), Ui.fixa(Ui.rot("Em %d semanas" % int(feita.get("semanas", 0)), 13), cinza)], 0)
		tx.custom_minimum_size.x = 180
		esq.add_child(Ui.linha([capa, tx], 10))
	else:
		esq.add_child(Ui.fixa(Ui.rot("O cartaz do filme que você fizer fica aqui.", 13, cinza, false, true), cinza))
	esq.custom_minimum_size.x = 264
	# miolo
	var chips := Ui.fluxo([], 6)
	for x in l.sistemas: chips.add_child(Ui.etiqueta(x, Color("d9c9a3"), tinta, 13))
	var objs := Ui.coluna([], 1)
	for o in l.objetivos:
		var bonus: bool = o.get("bonus", false)
		var ic := Icone.no(("estrela" if Campanha.estrelas_de(l.id) >= 3 else "estrela_o") if bonus else ("ok" if Campanha.feita(l.id) else "avante"), 15, Color("a8242c") if bonus else Color("4a6a3a"))
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		objs.add_child(Ui.linha([ic, Ui.fixa(Ui.rot(o.txt, 15, tinta, false, true), tinta if not bonus else Color("7a3a2a"))], 8))
	var h: Array = Regras.HERANCAS[l.heranca]
	var meio := Ui.coluna([Ui.fixa(Ui.sobretitulo("Lata %d   ·   %s, %d" % [n, Sedes.nome(l.cidade), int(l.ano)], Color("8a5a1c"), 12), Color("8a5a1c")),
		Ui.fixa(Ui.tit(l.titulo, 40), tinta), Ui.fixa(Ui.rot(l.sub, 16, cinza, false, true), cinza), Ui.espaco(2), chips, Ui.espaco(4),
		Ui.fixa(Ui.sobretitulo("Para fechar a lata   ·   %d semanas" % int(l.prazo), cinza, 11), cinza), objs], 3)
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# direita: estrelas, herança e o comando
	var est := Ui.linha([], 4)
	for k in 3: est.add_child(Icone.no("estrela", 34, Color("d99a1c") if k < Campanha.estrelas_de(l.id) else Color("cbbd9c")))
	est.alignment = BoxContainer.ALIGNMENT_CENTER
	var her := Pecas.folha(Ui.coluna([Ui.fixa(Ui.sobretitulo("Herança da lata" if feita.is_empty() else "Herança conquistada", Color("8a5a1c"), 11), Color("8a5a1c")), Ui.fixa(Ui.rot(h[0], 16, tinta, true), tinta), Ui.fixa(Ui.rot(h[1], 13, cinza, false, true), cinza)], 1), 10, Color("e6d9b8"))
	var dir := Ui.coluna([est, her, Ui.enche(Ui.espaco())], 10)
	dir.custom_minimum_size.x = 250
	if not aberta:
		dir.add_child(Ui.linha([Icone.no("cadeado", 18, cinza), Ui.fixa(Ui.rot("Feche a lata %d para abrir esta." % (n - 1), 14, cinza, false, true), cinza)], 8))
	else:
		if guardada() == l.id:
			var c := Ui.bot("Continuar de onde parou", func(): continuar(j), true)
			c.add_theme_font_size_override("font_size", 18)
			dir.add_child(c)
			dir.add_child(Pecas.bot_papel("Começar de novo", func(): pedir(j, l.id)))
		else:
			var b := Ui.bot("Abrir a lata" if feita.is_empty() else "Jogar de novo", func(): pedir(j, l.id), true)
			b.add_theme_font_size_override("font_size", 19)
			dir.add_child(b)
		if not feita.is_empty(): dir.add_child(Pecas.bot_papel("Rever a sessão", func(): Cinejornal.passar(j, sessao(l, false) + l.fecha)))
	return Pecas.folha(Ui.linha([esq, meio, dir], 22), 20)


## Os quadros de abertura de uma lata: a cartela e a história. com_cartela = false devolve só a história.
static func sessao(l: Dictionary, com_cartela := true) -> Array:
	var v := []
	if com_cartela: v.append({"cartela": "Lata %d" % Campanha.numero(l.id), "txt": l.titulo, "sub": "%s, %d" % [Sedes.nome(l.cidade), int(l.ano)]})
	return v + l.abre


## Passa a sessão de abertura e entra na partida da lata.
## Só uma lata fica guardada pela metade. Antes de passar por cima dela, a pessoa confirma.
static func pedir(j, id: String) -> void:
	var g := guardada()
	if g == "":
		comecar(j, id)
		return
	var txt := "Começar de novo apaga o que você já fez nesta lata." if g == id else "A lata %d, %s, está guardada pela metade. Abrir outra apaga o que foi feito nela." % [Campanha.numero(g), Campanha.lata(g).titulo]
	var pe := Ui.linha([Ui.espaco(), Ui.bot("Começar de novo" if g == id else "Abrir assim mesmo", func(): comecar(j, id), true), Ui.bot("Voltar", j._fecha_camada)], 10)
	j.janela(Ui.coluna([Ui.tit("Começar de novo?" if g == id else "Trocar de lata?", 34 if not Ui.cel else 26), Ui.rot(txt, 16, Ui.TINTA, false, true), pe], 12), 520, true)


static func comecar(j, id: String) -> void:
	var l := Campanha.lata(id)
	j._fecha_camada()
	Cinejornal.passar(j, sessao(l), func():
		var m := Campanha.comecar(id)
		if m == null or not m.assumir_vaga():
			if j.m == null and j.get_child_count(): j.get_child(0).avisa("Não foi possível guardar a lata. Confira o espaço livre.")
			return
		j.iniciar(m)
		Missao.boas_vindas(j))


static func continuar(j) -> void:
	var m := Mundo.abrir(Campanha.VAGA)
	if m == null: return
	j._fecha_camada()
	j.iniciar(m)


# ---------------------------------------------------------------- celular

static func _em_pe(s: SalaPintada, sel: String) -> void:
	var j = s.jogo
	var col := Ui.coluna([], 10)
	Ui.no_escuro(func():
		col.add_child(Ui.linha([Icone.no("estrela", 20, Ui.AMARELO), Ui.fixa(Ui.rot("%d de %d estrelas" % [Campanha.total_estrelas(), Campanha.latas().size() * 3], 16, Ui.AMARELO, true), Ui.AMARELO)], 6))
		for l in Campanha.latas():
			var n := Campanha.numero(l.id)
			var aberta := Campanha.aberta_para_jogar(l.id)
			var est := Ui.linha([], 2)
			for k in 3: est.add_child(Icone.no("estrela", 16, Ui.AMARELO if k < Campanha.estrelas_de(l.id) else Color(1, 1, 1, 0.22)))
			var cab := Ui.linha([Ui.cresce(Ui.coluna([Ui.fixa(Ui.sobretitulo("Lata %d   ·   %s, %d" % [n, Sedes.nome(l.cidade), int(l.ano)], Ui.AMARELO, 11), Ui.AMARELO), Ui.fixa(Ui.tit(l.titulo, 26), Cinejornal.CREME if aberta else Color(1, 1, 1, 0.45))], -2)), est if aberta else Icone.no("cadeado", 18, Color(1, 1, 1, 0.4))], 8)
			var item := Ui.coluna([cab], 6)
			if l.id == sel:
				var arte := Gravura.nova(l.abre[0].arte, 150, 4)
				arte.longe = not aberta
				item.add_child(arte)
				item.add_child(Ui.fixa(Ui.rot(l.sub, 15, Ui.TINTA, false, true), Color("eadcc8")))
				for o in l.objetivos:
					var bonus: bool = o.get("bonus", false)
					var ic := Icone.no(("estrela" if Campanha.estrelas_de(l.id) >= 3 else "estrela_o") if bonus else ("ok" if Campanha.feita(l.id) else "avante"), 14, Ui.AMARELO if bonus else Color("9be8b8"))
					ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
					item.add_child(Ui.linha([ic, Ui.fixa(Ui.rot(o.txt, 14, Ui.TINTA, false, true), Color("d8cbb8"))], 8))
				var h: Array = Regras.HERANCAS[l.heranca]
				item.add_child(Ui.fixa(Ui.rot("Herança: %s. %s" % [h[0], h[1]], 13, Ui.CINZA, false, true), Color("c8b89a")))
				var feita := Campanha.feita(l.id)
				if feita.get("titulo", "") != "": item.add_child(Ui.fixa(Ui.rot("O filme desta lata: %s. Crítica %d, em %d semanas." % [feita.titulo, int(feita.get("critica", 0)), int(feita.get("semanas", 0))], 13, Ui.CINZA, false, true), Color("c8b89a")))
				if not aberta: item.add_child(Ui.fixa(Ui.rot("Feche a lata %d para abrir esta." % (n - 1), 14, Ui.CINZA, false, true), Color("c8b89a")))
				elif guardada() == l.id:
					item.add_child(Ui.como_esta(Ui.bot("Continuar de onde parou", func(): continuar(j), true)))
					item.add_child(Ui.como_esta(Ui.bot("Começar de novo", func(): pedir(j, l.id))))
				else:
					item.add_child(Ui.como_esta(Ui.bot("Abrir a lata" if feita.is_empty() else "Jogar de novo", func(): pedir(j, l.id), true)))
				if not feita.is_empty(): item.add_child(Ui.como_esta(Ui.bot("Rever a sessão", func(): Cinejornal.passar(j, sessao(l, false) + l.fecha))))
			col.add_child(Ui.clicavel(item, func(): _monta(s, l.id), l.id == sel, 12, Color(0.1, 0.06, 0.09, 0.82)))
		col.add_child(Ui.como_esta(Ui.bot("Rever a abertura", func(): Cinejornal.passar(j, Campanha.dados().abertura)))))
	s.em_pe(Campanha.dados().titulo, Campanha.dados().frase, col)


# ---------------------------------------------------------------- a lata na parede

## Uma lata de filme vista de cima, com o número, o nome e as estrelas. Fechada fica no escuro.
class Lata extends Control:
	var l := {}
	var sel := false
	var acao := Callable()
	var _luz := 0.0

	static func nova(l_: Dictionary, sel_: bool, acao_: Callable) -> Lata:
		var x := Lata.new()
		x.l = l_
		x.sel = sel_
		x.acao = acao_
		x.custom_minimum_size = Vector2(140, 204)
		x.focus_mode = FOCUS_ALL
		x.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		x.tooltip_text = l_.sub
		x._luz = 1.0 if sel_ else 0.0
		x.set_process(false)
		x.mouse_entered.connect(func(): x.set_process(true))
		x.mouse_exited.connect(func(): x.set_process(true))
		return x

	func _process(dt: float) -> void:
		var alvo := 1.0 if sel else (0.55 if get_global_rect().has_point(get_global_mouse_position()) or has_focus() else 0.0)
		_luz = alvo if Ui.calmo else move_toward(_luz, alvo, dt * 6.0)
		queue_redraw()
		if _luz == alvo: set_process(false)

	func _gui_input(e: InputEvent) -> void:
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			accept_event()
			Sons.toque("escolhe", 0.6)
			acao.call()

	func _draw() -> void:
		var n := Campanha.numero(l.id)
		var aberta := Campanha.aberta_para_jogar(l.id)
		var feita := Campanha.estrelas_de(l.id) > 0
		var c := Vector2(size.x * 0.5, 62.0 - 8.0 * _luz)
		var metal := Color(SalaCampanha.METAIS[(n - 1) % 7])
		if not aberta: metal = metal.darkened(0.62)
		var rx := 58.0
		var ry := 24.0
		if _luz > 0.01: draw_circle(c + Vector2(0, 4), 74.0, Color(Ui.AMARELO, 0.16 * _luz), true, -1.0, true)
		_elipse(c + Vector2(4, 30), rx, ry, Color(0, 0, 0, 0.5))
		_elipse(c + Vector2(0, 18), rx, ry, metal.darkened(0.45))
		draw_rect(Rect2(c.x - rx, c.y, rx * 2.0, 18), metal.darkened(0.3))
		draw_rect(Rect2(c.x - rx * 0.5, c.y, rx * 0.5, 18), metal.lightened(0.12))
		_elipse(c, rx, ry, metal.lightened(0.18))
		_elipse(c, rx * 0.86, ry * 0.86, metal)
		_anel(c, rx * 0.86, ry * 0.86, Color(0, 0, 0, 0.25), 1.5)
		if feita:      # a lata vencida ganha rótulo
			_elipse(c, rx * 0.56, ry * 0.56, Color("f6ecd4"))
			_anel(c, rx * 0.5, ry * 0.5, Color("a8242c"), 1.5)
		if sel: _anel(c, rx + 5.0, ry + 4.0, Ui.AMARELO, 3.0)
		var num := str(n)
		draw_string(Ui.titulo, Vector2(c.x - 30, c.y + 12), num, HORIZONTAL_ALIGNMENT_CENTER, 60, 34, Color("a8242c") if feita else Color(0.08, 0.05, 0.04, 0.7 if aberta else 0.9))
		if not aberta: draw_texture_rect(Icone.tex("cadeado", 20, Color(1, 1, 1, 0.5)), Rect2(c.x + 26, c.y - 30, 20, 20), false)
		# nome em até duas linhas e as estrelas
		var tinta := Cinejornal.CREME if aberta else Color(1, 1, 1, 0.4)
		var y := 122.0
		for linha in _quebra(Fala.t(l.titulo).to_upper(), size.x - 6.0, 22):
			draw_string_outline(Ui.titulo, Vector2(3, y), linha, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6.0, 22, 6, Color(0, 0, 0, 0.55))
			draw_string(Ui.titulo, Vector2(3, y), linha, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6.0, 22, tinta.lerp(Ui.AMARELO, _luz * 0.6))
			y += 23.0
		var e := Campanha.estrelas_de(l.id)
		for k in 3:
			draw_texture_rect(Icone.tex("estrela", 30, Ui.AMARELO if k < e else Color(1, 1, 1, 0.2 if aberta else 0.1)), Rect2(size.x * 0.5 - 33.0 + k * 22.0, y - 14.0, 20, 20), false)

	func _quebra(t: String, larg: float, tam: int) -> Array:
		if Ui.titulo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x <= larg: return [t]
		var ps := t.split(" ")
		var melhor := [t]
		var menor := INF
		for k in range(1, ps.size()):
			var a := " ".join(ps.slice(0, k))
			var b := " ".join(ps.slice(k))
			var w := maxf(Ui.titulo.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x, Ui.titulo.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x)
			if w < menor:
				menor = w
				melhor = [a, b]
		return melhor

	func _elipse(c: Vector2, rx: float, ry: float, cor: Color) -> void:
		var v := PackedVector2Array()
		for k in 40: v.append(c + Vector2(cos(TAU * k / 40.0) * rx, sin(TAU * k / 40.0) * ry))
		draw_colored_polygon(v, cor)

	func _anel(c: Vector2, rx: float, ry: float, cor: Color, l_: float) -> void:
		var v := PackedVector2Array()
		for k in 41: v.append(c + Vector2(cos(TAU * k / 40.0) * rx, sin(TAU * k / 40.0) * ry))
		draw_polyline(v, cor, l_, true)
