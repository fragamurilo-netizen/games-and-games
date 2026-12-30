extends Tela
## A mesa de cada filme: do roteiro ao balanço final. As abas mudam com a fase do projeto.

const Carreira := preload("res://scripts/ui/tela_fundador.gd")
const ABAS := {
	"desenvolvimento": [["geral", "Mesa do produtor"], ["roteiro", "Roteiro"], ["equipe", "Equipe e elenco"], ["preparo","Preparação"], ["verba", "Dinheiro"], ["locais", "Locações"], ["cenas", "Storyboard"]],
	"producao": [["set", "No set"], ["cenas", "Cenas"], ["equipe", "Equipe e elenco"], ["diario", "Diário"], ["roteiro", "Roteiro"]],
	"pronto": [["set", "Pronto"], ["cenas", "Cenas"], ["equipe", "Equipe e elenco"], ["diario", "Diário"], ["roteiro", "Roteiro"]],
	"fim": [["resultado", "Balanço"], ["critica", "Críticas"], ["salas", "Bilheteria"], ["cenas", "Cenas"], ["equipe", "Equipe e elenco"], ["roteiro", "Roteiro"]]}

var f := {}


func _grupo() -> String:
	return "desenvolvimento" if f.fase == "desenvolvimento" else ("producao" if f.fase in Producao.FASES else ("pronto" if f.fase == "pronto" else "fim"))


func _escolhe() -> void:
	var meus := m.meus().filter(func(x): return x.fase != "cancelado")
	if meus.is_empty():
		f = {}
		return
	if not meus.any(func(x): return x.id == jogo.filme_sel):
		var vivos := meus.filter(func(x): return x.fase != "catalogo")
		jogo.filme_sel = (vivos if vivos else meus)[-1].id
	f = m.filmes[jogo.filme_sel]


func topo() -> Control:
	_escolhe()
	if f.is_empty() or (Ui.cel and not est.get("_dentro", false)): return null
	var a: Array = ABAS[_grupo()]
	return abas("aba", a, a[0][0])


func monta() -> Control:
	_escolhe()
	if f.is_empty():
		return vazio("Nenhum filme ainda", "Todo filme começa por um roteiro. Compre um texto pronto ou encomende a sua história.", Ui.bot("Ir à casa dos roteiros", func(): jogo.ir("roteiros"), true))
	var lista := Ui.coluna([], 4)
	var meus := m.meus().filter(func(x): return x.fase != "cancelado")
	meus.sort_custom(func(a, b): return [a.fase == "catalogo", -a.criado] < [b.fase == "catalogo", -b.criado] if (a.fase == "catalogo") == (b.fase == "catalogo") else b.fase == "catalogo")
	if Ui.cel and not est.get("_dentro", false): return _meus_cel(meus)
	for x in meus: lista.add_child(_item(x))
	var corpo_: Control
	match est.get("aba", "geral"):
		"geral": corpo_ = _geral()
		"roteiro": corpo_ = _roteiro()
		"equipe": corpo_ = _equipe()
		"preparo": corpo_ = Provador.papel(self,f)
		"verba": corpo_ = _verba()
		"locais": corpo_ = _locais()
		"cenas": corpo_ = FilmeCenas.monta(self, f)
		"set": corpo_ = _no_set()
		"diario": corpo_ = _diario()
		"resultado": corpo_ = FilmeBalanco.geral(self, f)
		"critica": corpo_ = FilmeBalanco.criticas(self, f)
		"salas": corpo_ = FilmeBalanco.salas(self, f)
		_: corpo_ = _geral()
	return mestre("filme", rola("filmes", lista), Ui.coluna([_cabeca(), Ui.enche(corpo_)], 14), 266)


## Celular: todos os filmes da casa, os vivos em cartões grandes e o catálogo em prateleira de capas.
func _meus_cel(meus: Array) -> Control:
	_chave_item = "filme"
	var c := Ui.coluna([], 10)
	var vivos := meus.filter(func(x): return x.fase != "catalogo")
	var velhos := meus.filter(func(x): return x.fase == "catalogo")
	var abre := func(x): return func():
		jogo.filme_sel = x.id
		est.aba = ""
		entra()
		jogo.atualizar()
	if vivos: c.add_child(InicioCel.titulo("Em andamento"))
	for x in vivos:
		var s := Hud.situacao(m, x)
		var nome := Ui.tit(x.titulo, 27)
		nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nome.max_lines_visible = 2
		nome.add_theme_constant_override("line_spacing", -6)
		var quem: String = m.pessoa(x.equipe.direcao.id).nome if x.equipe.direcao.id else ""
		var tx := Ui.coluna([Ui.linha([Pecas.tarja(x.genero), Ui.cresce(Ui.corta(Ui.rot(quem, 13, Ui.CINZA)))], 8), nome, Ui.rot(s.txt, 14, s.cor, true, true)], 3)
		tx.add_child(Ui.barra(s.pct, s.cor, 6))
		Ui.cresce(tx)
		tx.size_flags_vertical = SIZE_SHRINK_CENTER
		c.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, x, 82), tx, Icone.no("avante", 15, Ui.APAGADO)], 13), abre.call(x), false, 10, Ui.PAINEL))
	c.add_child(Ui.pe(Ui.bot_ic("mais", jogo.ir.bind("roteiros"), "", 18, "Novo projeto")))
	if velhos:
		c.add_child(Ui.margem(InicioCel.titulo("Catálogo da casa", Ui.rot("%d" % velhos.size(), 15, Ui.CINZA)), 0, 10, 0, 0))
		var g := Ui.grade(3, [], 10)
		for x in velhos:
			var o := m.obra(x.id)
			var lucro := m.lucro(x)
			g.add_child(Ui.cresce(Ui.clicavel(Ui.coluna([Poster.novo(m, x, 110), Ui.corta(Ui.rot(x.titulo, 13, Ui.TINTA, true)), Ui.linha([Ui.rot(str(o.ano), 12, Ui.CINZA), Ui.espaco(), Ui.rot(m.dinheiro(lucro), 12, Ui.BOM if lucro > 0.0 else Ui.RUIM, true)], 4)], 2), abre.call(x), false, 4)))
		for q in g.get_children(): q.set_meta("cel_quer", 118.0)
		c.add_child(g)
	return c


func _item(x: Dictionary) -> Control:
	var s := Hud.situacao(m, x)
	var tx := Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(s.txt if x.fase != "catalogo" else "%d, %s" % [m.obra(x.id).ano, m.dinheiro(x.bilheteria)], 13, s.cor))], 1)
	if x.fase in Producao.FASES: tx.add_child(Ui.barra(s.pct, s.cor, 5))
	Ui.cresce(tx)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	return Ui.clicavel(Ui.linha([Poster.novo(m, x, 38), tx], 10), func(): jogo.filme_sel = x.id; entra(); jogo.atualizar(), x.id == f.id, 5)


func _cabeca() -> Control:
	var s := Hud.situacao(m, f)
	if Ui.cel: return _cabeca_cel(s)
	var pro: Dictionary = m.pessoa(f.equipe.direcao.id) if f.equipe.direcao.id else {}
	var nome := Ui.linha([Ui.tit(f.titulo, 50)], 12)
	if f.fase not in ["cartaz", "catalogo"]:
		nome.add_child(Ui.bot_ic("lapis", func(): Caderno.titulos(jogo, f, f.titulo, func(t): m.renomear(f, t); m.salvar(); jogo.atualizar()), "Mudar o título", 18))
		nome.get_child(1).size_flags_vertical = SIZE_SHRINK_CENTER
	var tx := Ui.coluna([nome, Ui.linha([Pecas.tarja(f.genero), Ui.rot("Direção de %s" % pro.nome if pro else "Sem direção", 15, Ui.CINZA), Ui.rot(s.txt, 15, s.cor, true)], 12)], 0)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var nums := Ui.linha([], 26)
	if f.fase == "desenvolvimento":
		nums.add_child(Pecas.numero(m.dinheiro(Producao.custo_total(f)), "custo previsto", Ui.TINTA, 32))
		nums.add_child(Pecas.numero(m.dinheiro(m.estudio.caixa - m.comprometido()), "livre no caixa", Ui.BOM if m.estudio.caixa - m.comprometido() > Producao.custo_total(f) else Ui.RUIM, 32))
	else:
		nums.add_child(Pecas.numero(m.dinheiro(f.gasto), "gasto", Ui.TINTA, 32))
		if f.receita > 0: nums.add_child(Pecas.numero(m.dinheiro(f.receita), "recebido", Ui.TINTA, 32))
		if f.fase in Producao.FASES: nums.add_child(Pecas.numero(m.dinheiro(m.comprometido()), "ainda a pagar no estúdio", Ui.MEDIO, 32))
	return Ui.linha([Poster.novo(m, f, 72), Ui.cresce(tx), nums], 16)


func _cabeca_cel(s: Dictionary) -> Control:
	var nome := Ui.tit(f.titulo, 36 if String(f.titulo).length() < 24 else 29)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.add_theme_constant_override("line_spacing", -7)
	var l := Ui.linha([Ui.cresce(nome)], 6)
	if f.fase not in ["cartaz", "catalogo"]:
		var lap := Ui.bot_ic("lapis", func(): Caderno.titulos(jogo, f, f.titulo, func(t): m.renomear(f, t); m.salvar(); jogo.atualizar()), "Mudar o título", 16)
		lap.size_flags_vertical = SIZE_SHRINK_BEGIN
		l.add_child(lap)
	var tx := Ui.coluna([l, Ui.linha([Pecas.tarja(f.genero), Ui.cresce(Ui.corta(Ui.rot("de " + m.pessoa(f.equipe.direcao.id).nome if f.equipe.direcao.id else "sem direção", 14, Ui.CINZA)))], 8), Ui.rot(s.txt, 14, s.cor, true, true)], 4)
	Ui.cresce(tx)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var livre: float = m.estudio.caixa - m.comprometido()
	var ns := []
	if f.fase == "desenvolvimento": ns = [[Producao.custo_total(f), "custo previsto", Ui.TINTA], [livre, "livre no caixa", Ui.BOM if livre > Producao.custo_total(f) else Ui.RUIM]]
	else:
		ns = [[f.gasto, "gasto", Ui.TINTA]]
		if f.receita > 0: ns.append([f.receita, "recebido", Ui.BOM if f.receita > f.gasto else Ui.TINTA])
		if f.fase in Producao.FASES: ns.append([m.comprometido(), "ainda a pagar", Ui.MEDIO])
	var nums := Ui.linha([], 8)
	for n in ns: nums.add_child(Ui.cresce(Pecas.numero(m.dinheiro(n[0]), n[1], n[2], 25)))
	return Ui.painel(Ui.coluna([Ui.linha([Poster.novo(m, f, 88), tx], 13), nums], 10), 12)


## Faz, salva, avisa e redesenha.
func faz(txt: String, fn: Callable) -> Callable:
	return func():
		fn.call()
		m.salvar()
		if txt: jogo.avisar(txt)
		jogo.atualizar()


# ---------------------------------------------------------------- mesa do produtor

func _geral() -> Control:
	var falta := m.motivo_sem_sinal(f)
	var ideal := Producao.orc_ideal(m, f)
	var pes: int = f.papeis.filter(func(p): return p.ator != "").size()
	var tec := ["fotografia", "musica", "montagem"].filter(func(c): return f.equipe[c].id != "").size()
	var plan: int = f.cenas.filter(func(c): return c.abordagem != "").size()
	var k: float = f.orcamento / maxf(0.0001, ideal)
	var c := Ui.coluna([], 6)
	if m.fundador:
		var papel := Fundador.papel(f)
		var txt := "Seu nome na produção e no elenco"
		if papel: txt = ("Produção + " if Fundador.produz(m, f) else "") + "Atuação · " + Producao.nome_cargo(f, papel)
		c.add_child(Ui.painel(Ui.coluna([Ui.bot_ic("claquete", Carreira.dupla.bind(jogo, f), "Escolher papel e cachê", 19, "Produzir e atuar"), Ui.corta(Ui.rot(txt, 14, Carreira.AGUA))], 4), 9, Ui.sup("192e34")))
	for x in [
		["lapis", "Roteiro", "Leitura %d, com %d reescrita%s" % [f.leitura.geral, f.reescritas, "" if f.reescritas == 1 else "s"], f.leitura.geral >= 58, "roteiro"],
		["megafone", "Direção", m.pessoa(f.equipe.direcao.id).nome if f.equipe.direcao.id else "Ninguém ainda", f.equipe.direcao.id != "", "equipe"],
		["pessoas", "Elenco", "%d de %d papéis" % [pes, f.papeis.size()], pes == f.papeis.size(), "equipe"],
		["camera", "Equipe técnica", "%d de 3 contratados" % tec, tec == 3, "equipe"],
		["dinheiro", "Verba", "%s, %d%% do que a história pede" % [m.dinheiro(f.orcamento), int(k * 100)], k >= 0.5, "verba"],
		["globo", "Locações", ", ".join(f.locais.map(func(l): return Banco.locacao(l).nome)) if f.locais else "Tudo em estúdio", true, "locais"],
		["claquete", "Storyboard", "%d de %d cenas planejadas por você" % [plan, f.cenas.size()], true, "cenas"],
		["aperto", "Sócios", "%s paga %d%%" % [f.socio.nome, int(f.socio.parte * 100)] if f.socio.nome else "O estúdio paga sozinho", true, "verba"]]:
		var tx := Ui.coluna([Ui.rot(x[1], 16, Ui.TINTA, true), Ui.corta(Ui.rot(x[2], 14, Ui.CINZA))], 0)
		Ui.cresce(tx)
		c.add_child(Ui.clicavel(Ui.linha([Icone.no(x[0], 24, Ui.BOM if x[3] else Ui.RUIM), tx, Icone.no("avante", 14, Ui.APAGADO)], 14), func(): muda("aba", x[4]), false, 9, Ui.PAINEL))
	var sinal := Ui.bot("Dar sinal verde", func(): _sinal(), true)
	sinal.disabled = falta != ""
	sinal.add_theme_font_size_override("font_size", 20)
	var motivo := Ui.rot(falta if falta else "Tudo pronto. O gasto começa nesta semana.", 14, Ui.RUIM if falta else Ui.BOM, false, true)
	var esq := Ui.coluna([rola("itens", c), Ui.pe(Ui.coluna([sinal, motivo], 4))], 10)
	var p := Producao.prazos(m, f)
	var tot: int = int(p.pre) + int(p.filmagem) + int(p.pos)
	var dir := Ui.coluna([], 16)
	dir.add_child(secao("Como o filme está hoje", _radar()))
	dir.add_child(secao("Para onde vai o dinheiro", _contas()))
	dir.add_child(secao("Calendário", Ui.coluna([_linha_tempo(p), Ui.rot("Pronto em %d semanas, por volta de %s." % [tot, m.data_txt(m.semana + tot)], 15, Ui.CINZA)], 6)))
	var tex := Ui.coluna([Pecas.folha(FolhaRoteiro.monta(m, f, true), 18)], 14)
	tex.add_child(Ui.bot("Abandonar o projeto", _cancela))
	return Ui.linha([Ui.enche(esq, 0.8), Ui.enche(rola("resumo", dir), 1.0), Ui.enche(rola("texto", tex), 0.95)], 22)


func _sinal() -> void:
	var tot := Producao.custo_total(f) * (1.0 - float(f.socio.parte))
	var livre: float = m.estudio.caixa - m.comprometido()
	var vai := func():
		if m.sinal_verde(f):
			est.aba = "set"
			m.salvar()
			jogo._fecha_camada()
			jogo.avisar("Sinal verde para %s." % f.titulo)
			jogo.atualizar()
	if tot > livre:
		jogo.janela(Ui.coluna([Ui.tit("Falta dinheiro para terminar", 40), Ui.rot("%s vai custar %s ao estúdio e só há %s livres no caixa. Se nada entrar até lá, o banco cobra." % [f.titulo, m.dinheiro(tot), m.dinheiro(maxf(0, livre))], 17, Ui.TINTA, false, true),
			Ui.linha([Ui.bot("Rever o projeto", jogo._fecha_camada, true), Ui.bot("Filmar assim mesmo", vai)], 12)], 14), 620, true)
	else: vai.call()


func _cancela() -> void:
	jogo.janela(Ui.coluna([Ui.tit("Abandonar %s?" % f.titulo, 40), Ui.rot("O que já foi gasto não volta.", 17, Ui.CINZA),
		Ui.linha([Ui.bot("Continuar com o filme", jogo._fecha_camada, true), Ui.bot("Abandonar", func(): m.cancelar(f); m.salvar(); jogo._fecha_camada(); jogo.atualizar())], 12)], 14), 560, true)


## Estimativa das partes com quem já está contratado; o que falta aparece no mínimo.
func _partes() -> Dictionary:
	var d := {}
	d.Roteiro = float(f.leitura.geral)
	d["Direção"] = Elenco.encaixe_visto(m, f.equipe.direcao.id, f, "direcao") if f.equipe.direcao.id else 0.0
	var e := 0.0
	var w := 0.0
	for i in f.papeis.size():
		w += f.papeis[i].peso
		if f.papeis[i].ator: e += Elenco.encaixe_visto(m, f.papeis[i].ator, f, "p%d" % i) * f.papeis[i].peso
	d.Elenco = e / maxf(0.01, w)
	d.Fotografia = (Elenco.encaixe_visto(m, f.equipe.fotografia.id, f, "fotografia") * 0.62 if f.equipe.fotografia.id else 0.0) + Producao.nota_verba(m, f, "fotografia") * 0.38
	d.Arte = Producao.nota_verba(m, f, "cenarios") * 0.5 + Producao.nota_verba(m, f, "figurino") * 0.22 + Producao.autenticidade(f) * 0.28
	d.Efeitos = maxf(Producao.nota_verba(m, f, "efeitos"), Producao.nota_verba(m, f, "acao"))
	d["Música"] = (Elenco.encaixe_visto(m, f.equipe.musica.id, f, "musica") * 0.65 if f.equipe.musica.id else 0.0) + Producao.nota_verba(m, f, "musica") * 0.35
	d.Montagem = Elenco.encaixe_visto(m, f.equipe.montagem.id, f, "montagem") if f.equipe.montagem.id else 0.0
	return d


func _radar() -> Control:
	var d := _partes()
	return Grafico.radar(d.keys(), [{"nome": "Hoje", "v": d.values(), "cor": Pecas.cor_genero(f.genero).lightened(0.15)}], {"alt": 236})


func _contas() -> Control:
	var it := [["Produção", f.orcamento, Grafico.SERIE[0]], ["Elenco e direção", Producao.custo_pessoas(f), Grafico.SERIE[1]], ["Roteiro", f.roteiro_preco, Grafico.SERIE[2]]]
	var fo := Producao.fomento_parte(m, f)
	var c := Ui.coluna([Grafico.barras(it, {"fmt": func(v): return m.dinheiro(v), "num": 96, "nome": 124})], 6)
	if fo > 0: c.add_child(Pecas.corpo_icone("ok", "O incentivo %s cobre %d%% da filmagem." % [Banco.do_pais(m.estudio.pais), int(fo * 100)], Ui.BOM))
	if Producao.percentual(f) > 0: c.add_child(Ui.rot("%s%% da receita das salas prometida a quem trabalha no filme." % str(snappedf(Producao.percentual(f), 0.1)).replace(".", ","), 14, Ui.CINZA, false, true))
	return c


func _linha_tempo(p: Dictionary, onde := -1.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(200, 46)
	Ui.cresce(c)
	c.draw.connect(func():
		var tot := 0.0
		for k in Producao.FASES: tot += float(p[k])
		var x := 0.0
		for i in 3:
			var w: float = (c.size.x - 4.0) * float(p[Producao.FASES[i]]) / tot
			c.draw_style_box(Ui.caixa(Color(["3f5f7a", "9a6a1c", "6a4a86"][i]), 3), Rect2(x, 0, w - 2, 26))
			c.draw_string(Ui.forte, Vector2(x + 8, 18), Fala.t("%d sem." % int(p[Producao.FASES[i]])), HORIZONTAL_ALIGNMENT_LEFT, w - 10, 13, Ui.CLARO)
			c.draw_string(Ui.texto, Vector2(x + 2, 42), Fala.t(Producao.NOME_FASE[Producao.FASES[i]]), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Ui.CINZA)
			x += w
		if onde >= 0.0:
			var px := (c.size.x - 4.0) * onde
			c.draw_line(Vector2(px, -3), Vector2(px, 30), Ui.AMARELO, 3)
			c.draw_circle(Vector2(px, 0), 6, Ui.AMARELO))
	return c


# ---------------------------------------------------------------- roteiro

func _roteiro() -> Control:
	var folha := Pecas.folha(FolhaRoteiro.monta(m, f), 18 if Ui.cel else 30)
	var dir := Ui.coluna([], 10)
	dir.custom_minimum_size.x = 340
	if f.fase == "desenvolvimento":
		var espera: int = int(f.get("reescrita_ate", 0)) - m.semana
		var custo := m.custo_reescrita(f)
		dir.add_child(Ui.tit("Reescrever", 26, Ui.destaque.lightened(0.3)))
		dir.add_child(Ui.rot("O texto volta em %d semana%s." % [espera, "" if espera == 1 else "s"] if espera > 0 else "Escolha o que precisa melhorar. Leva três semanas e custa %s. Restam %d de 4." % [m.dinheiro(custo), 4 - int(f.reescritas)], 15, Ui.MEDIO if espera > 0 else Ui.CINZA, false, true))
		for k in Roteiro.PARTES:
			var b := Ui.bot("%s, hoje perto de %d" % [Roteiro.PARTES[k], f.leitura[k]], faz("O roteiro voltou para a mesa.", func(): m.reescrever(f, k)))
			b.disabled = espera > 0 or f.reescritas >= 4 or custo > m.estudio.caixa
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			dir.add_child(b)
	if f.autor: dir.add_child(Pecas.pessoa(m, f.autor, jogo, "assina o texto"))
	return Ui.linha([Ui.enche(rola("texto", Ui.margem(folha, 6, 4, 10, 12))), dir], 20)


# ---------------------------------------------------------------- equipe

func _equipe() -> Control:
	var pode: bool = f.fase == "desenvolvimento"
	var g := Ui.fluxo([], 12)
	for c in Producao.cargos(f): if c.begins_with("p"): g.add_child(_vaga(c, pode))
	var vagas := Ui.coluna([ElencoGrupo.chefia(self, f, pode, func(c, id):
		if id == Fundador.ID: faz("Função liberada.", func(): Fundador.assumir(m, f, c)).call()
		else: _trocar(c, id)), g], 14)
	var col := Ui.coluna([], 12)
	if m.fundador:
		var lista := Fundador.funcoes(f)
		if Fundador.produz(m, f) and "Produção" not in lista: lista.push_front("Produção")
		if lista or pode:
			var tx: String = m.fundador.nome + "    /    " + ("   +   ".join(lista) if lista else "Sem créditos")
			var barra := Ui.linha([Retrato.novo(m, Fundador.ID, 42, 49), Ui.cresce(Ui.rot(tx, 16, Carreira.AGUA, true, true))], 14)
			if pode: barra.add_child(Ui.bot("Produzir e atuar", Carreira.dupla.bind(jogo, f)))
			barra.add_child(Ui.bot("Meus filmes", func(): jogo.estado("fundador").aba = "agenda"; jogo.ir("fundador")))
			col.add_child(Ui.painel(barra, 9, Ui.sup("192e34")))
	if pode:
		var falta := Producao.falta(f)
		col.add_child(Ui.linha([Ui.cresce(Ui.rot(("Toque" if Ui.cel else "Clique") + " num cargo para procurar alguém e negociar." if falta else "Equipe fechada. Dá para trocar pagando 10% do cachê.", 15, Ui.CINZA)),
			Ui.bot_ic("dado", func(): Sorteio.nomes_novos(m, f); m.salvar(); jogo.atualizar(), "Batizar todas as personagens de novo", 17, "Sortear nomes"),
			Ui.bot("Contratar todos de uma vez", Escalacao.abre.bind(jogo, f), true)]))
	col.add_child(Ui.linha([Ui.enche(rola("vagas", vagas)), Ui.larg(rola("grupo", ElencoGrupo.monta(self, f, pode)), 290)], 18))
	Ui.enche(col.get_child(-1)).get_child(1).size_flags_horizontal = SIZE_FILL
	return col


func _vaga(c: String, pode: bool) -> Control:
	var id := Producao.quem(f, c)
	var pap: Dictionary = f.papeis[c.substr(1).to_int()] if c.begins_with("p") else {}
	var cab := Ui.rot(Producao.nome_cargo(f, c), 16, Ui.TINTA, true)
	var sub: String = "%s, %d a %d anos" % [Conjunto.funcao(f, c.substr(1).to_int()), pap.idade_min, pap.idade_max] if pap else {"direcao": "Comanda o set inteiro", "fotografia": "Luz e câmera", "musica": "Trilha original", "montagem": "O ritmo final"}[c]
	var topo_: Control = Ui.corta(cab)
	if pap and f.fase in ["desenvolvimento", "pre"]:
		var i := c.substr(1).to_int()
		var lap := Ui.bot_ic("lapis", func(): Caderno.gente(jogo, {"iso": pap.get("iso", f.pais), "sexo": pap.sexo, "epoca": f.epoca, "idade": (int(pap.idade_min) + int(pap.idade_max)) / 2, "atual": pap.nome}, func(n, iso): m.batizar(f, i, n, iso); m.salvar(); jogo.atualizar()), "Mudar o nome da personagem", 13)
		for e in ["normal", "hover", "pressed"]: lap.add_theme_stylebox_override(e, Ui.caixa(Ui.SOBRE if e == "hover" else Color.TRANSPARENT, 3, 3))
		topo_ = Ui.linha([Ui.cresce(Ui.corta(cab)), lap], 2)
	var col := Ui.coluna([topo_, Ui.corta(Ui.rot(sub, 13, Ui.CINZA))], 2)
	if Mirins.papel(pap):
		var sel := Ui.etiqueta("Papel jovem", Ui.destaque)
		sel.tooltip_text = Mirins.regra(pap)
		sel.mouse_filter = Control.MOUSE_FILTER_STOP
		col.add_child(sel)
	if pap: col.add_child(Ui.corta(Ui.rot(", ".join(pap.tracos.map(func(t): return Banco.roteiros.tracos[t].nome)), 13, Ui.CINZA)))
	if id:
		var k := Producao.contrato(f, c)
		var enc := Elenco.encaixe_visto(m, id, f, c)
		var foto := Pecas.cartao(m, id, jogo.abrir_pessoa.bind(id), {"w": 150.0, "nota": enc})
		col.add_child(foto)
		var ct := [m.dinheiro(k.cache)]
		if k.pct > 0: ct.append("%s%%" % str(k.pct).replace(".", ","))
		if k.bonus > 0: ct.append("bônus por prêmio")
		col.add_child(Ui.corta(Ui.rot(" + ".join(ct), 14, Ui.TINTA)))
		if pode:
			if id == Fundador.ID: col.add_child(Ui.bot("Sair", faz("Função liberada.", func(): Fundador.assumir(m, f, c))))
			else: col.add_child(Ui.bot("Trocar", _trocar.bind(c, id)))
	else:
		var v := Control.new()
		v.custom_minimum_size = Vector2(156, 204)
		v.draw.connect(func():
			v.draw_style_box(Ui.caixa(Ui.PAINEL2, 4, 0, Ui.BORDA), Rect2(Vector2.ZERO, v.size))
			v.draw_texture_rect(Icone.tex("mais", 46, Ui.destaque), Rect2(v.size * 0.5 - Vector2(23, 34), Vector2(46, 46)), false)
			v.draw_string(Ui.forte, Vector2(0, v.size.y * 0.5 + 40), Fala.t("Procurar"), HORIZONTAL_ALIGNMENT_CENTER, v.size.x, 16, Ui.TINTA))
		col.add_child(Ui.clicavel(v, jogo.escalar.bind(f.id, c), false, 0) if pode else v)
	col.custom_minimum_size.x = 160
	return Ui.painel(col, 10)


func _trocar(c: String, id: String) -> void:
	var k := Producao.contrato(f, c)
	jogo.janela(Ui.coluna([Ui.tit("Trocar %s?" % m.pessoa(id).nome, 38), Ui.rot("Desfazer o contrato custa %s, e a relação sente." % m.dinheiro(k.cache * 0.1), 17, Ui.CINZA, false, true),
		Ui.linha([Ui.bot("Manter", jogo._fecha_camada, true), Ui.bot("Trocar", func(): m.dispensar(f, c); m.salvar(); jogo._fecha_camada(); jogo.escalar(f.id, c))], 12)], 14), 560, true)


# ---------------------------------------------------------------- dinheiro

func _verba() -> Control:
	var ideal := Producao.orc_ideal(m, f)
	var saida := {}
	var conta := func():
		var x: float = f.orcamento / Producao.orc_ideal(m, f)
		saida.val.text = m.dinheiro(f.orcamento)
		saida.txt.text = "%d%% do que esta história costuma pedir. %s" % [int(x * 100), "Vai faltar tudo no set." if x < 0.25 else ("Produção modesta, cada cena contada." if x < 0.55 else ("Verba justa." if x < 1.1 else "Dinheiro de sobra: o ganho por dólar diminui."))]
		for k in f.alocacao: saida[k].text = str(int(Producao.nota_verba(m, f, k)))
	var v := Ui.tit("", 56)
	saida.val = v
	saida.txt = Ui.rot("", 15, Ui.CINZA, false, true)
	# Escala logarítmica: dá precisão tanto ao filme de quintal quanto à superprodução.
	var des := Ui.desliza(log(f.orcamento / ideal / 0.02) / log(125.0), 0.0, 1.0, 0.002, func(q): f.orcamento = snappedf(ideal * 0.02 * pow(125.0, q), 0.0001); conta.call())
	des.drag_ended.connect(func(_x): refaz())
	var esq := Ui.coluna([Ui.linha([v, Ui.coluna([Ui.rot("verba de produção, fora os cachês", 14, Ui.CINZA), Ui.rot("a história pede perto de %s" % m.dinheiro(ideal), 14, Ui.CINZA)], 0)], 14), des, saida.txt, Ui.espaco(2), Ui.tit("Como dividir", 24, Ui.destaque.lightened(0.3))], 8)
	for k in Banco.mercado.verbas:
		var num := Ui.larg(Ui.ao_lado(Ui.rot("", 16, Ui.TINTA, true)), 34)
		saida[k] = num
		var s := Ui.desliza(f.alocacao[k], 0.0, 0.8, 0.01, func(q): _aloca(k, q); conta.call())
		s.drag_ended.connect(func(_x): refaz())
		var pede := float(Banco.generos[f.genero].pesos[k])
		var l := Ui.linha([Ui.larg(Ui.rot(Banco.mercado.verbas[k], 15, Ui.TINTA), 190), s, Ui.larg(Ui.ao_lado(Ui.rot("%d%%" % int(round(f.alocacao[k] * 100)), 14, Ui.CINZA)), 40), num], 10)
		l.tooltip_text = "Um filme de %s costuma usar %d%% aqui." % [Banco.genero(f.genero).to_lower(), int(pede * 100)]
		esq.add_child(l)
	esq.add_child(Ui.linha([Ui.bot("Dividir como o gênero pede", func(): f.alocacao = Banco.generos[f.genero].pesos.duplicate(); refaz()), Ui.rot("O número à direita é o resultado esperado de cada setor.", 13, Ui.CINZA, false, true)]))
	conta.call()
	var meio := Ui.coluna([], 14)
	var fm := Ui.coluna([], 4)
	for k in Banco.mercado.formatos:
		var d: Dictionary = Banco.mercado.formatos[k]
		if m.ano() < int(d.desde) or m.ano() > int(d.ate): continue
		fm.add_child(_opcao(d.nome, d.desc, "custo %s" % Ui.sinal((float(d.custo) * (1.0 + (Banco.entre(d.extra, m.ano_f()) if d.has("extra") else 0.0)) - 1.0) * 100.0, "%"), f.formato == k, func(): f.formato = k; refaz()))
	meio.add_child(secao("Imagem", fm))
	var tc := Ui.coluna([], 4)
	for k in Banco.mercado.tecnicas:
		var d: Dictionary = Banco.mercado.tecnicas[k]
		if m.ano() < int(d.desde): continue
		tc.add_child(_opcao(d.nome, "", "tempo x%s" % str(d.tempo).replace(".", ","), f.tecnica == k, _tecnica.bind(k)))
	meio.add_child(secao("Técnica", tc))
	meio.add_child(secao("Ensaios", Ui.escolha([[1, "Leitura de mesa"], [2, "Duas semanas"], [3, "Um mês"]], int(f.ensaio), func(q): f.ensaio = q; refaz(), 14)))
	var dir := Ui.coluna([], 6)
	dir.add_child(_opcao("Pagar sozinho", "Todo o risco e todo o ganho ficam com o estúdio.", "100%", f.socio.nome == "", func(): f.socio = {"nome": "", "iso": "", "parte": 0.0, "fica": 0.0}; refaz()))
	for s in Producao.socios(m, f):
		dir.add_child(_opcao(s.nome, s.txt, "paga %d%%, fica com %d%%" % [int(s.parte * 100), int(s.fica * 100)], f.socio.nome == s.nome, func(): f.socio = s.duplicate(); refaz()))
	var tot := Producao.custo_total(f)
	var res := Ui.coluna([Grafico.barras([["Produção", f.orcamento], ["Pessoas", Producao.custo_pessoas(f), Grafico.SERIE[1]]], {"fmt": func(q): return m.dinheiro(q), "num": 96, "nome": 90}),
		Ui.linha([Ui.cresce(Ui.rot("Parte do estúdio", 15, Ui.CINZA)), Ui.rot(m.dinheiro(tot * (1.0 - float(f.socio.parte))), 17, Ui.TINTA, true)]), Ui.linha([Ui.cresce(Ui.rot("Livre no caixa", 15, Ui.CINZA)), Ui.rot(m.dinheiro(m.estudio.caixa - m.comprometido()), 17, Ui.BOM if m.estudio.caixa - m.comprometido() > tot else Ui.RUIM, true)])], 6)
	var fo := Producao.fomento_parte(m, f)
	if fo > 0: res.add_child(Pecas.corpo_icone("ok", "Incentivo cobre %d%% da filmagem" % int(fo * 100), Ui.BOM))
	return Ui.linha([Ui.enche(rola("v1", esq), 1.25), Ui.enche(rola("v2", meio), 1.0), Ui.enche(rola("v3", Ui.coluna([secao("Quem paga", dir), secao("Conta", res)], 16)), 0.95)], 24)


func _tecnica(k: String) -> void:
	f.tecnica = k
	if k != "live": f.locais = []
	refaz()


## Muda uma fatia e encolhe as outras na mesma proporção.
func _aloca(k: String, v: float) -> void:
	var resto := 0.0
	for x in f.alocacao: if x != k: resto += f.alocacao[x]
	for x in f.alocacao: if x != k: f.alocacao[x] = (1.0 - v) * (f.alocacao[x] / resto if resto > 0.001 else 1.0 / (f.alocacao.size() - 1))
	f.alocacao[k] = v


func _opcao(nome: String, desc: String, det: String, sim: bool, acao: Callable) -> Control:
	var c := Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(nome, 15, Ui.TINTA, true)), Ui.rot(det, 13, Ui.CINZA)])], 1)
	if desc: c.add_child(Ui.rot(desc, 13, Ui.CINZA, false, true))
	return Ui.clicavel(c, acao, sim, 8, Ui.PAINEL)


# ---------------------------------------------------------------- locações

func _locais() -> Control:
	if f.tecnica != "live": return vazio("Tudo no estúdio de animação", "Filme animado não viaja. A verba de cenários vai para os desenhos de fundo.")
	var mp := Mapa.novo(480)
	var alvo := Banco.locacao(f.loc)
	for l in Banco.locacoes:
		var sim: bool = l.id in f.locais
		var hist: bool = l.id == f.loc
		var serve: bool = l.visual == alvo.get("visual", "") or l.iso == alvo.get("iso", "") or f.genero in l.bom
		mp.marcas.append({"lat": l.lat, "lon": l.lon, "r": 8.0 if sim or hist else (6.0 if serve else 4.0), "cor": Ui.AMARELO if sim else (Color("e76624") if hist else (Color("338ced") if serve else Ui.APAGADO)),
			"txt": "%s, %s\n%s\nCusto %s da média do país" % [l.nome, Banco.pais(l.iso), l.frase, str(l.custo).replace(".", ",")], "acao": func(): _marca_local(l.id)})
	var c := Ui.coluna([], 8)
	var aut := Producao.autenticidade(f)
	c.add_child(Pecas.numero(str(int(aut)), "quanto o cenário convence", Ui.cor_nota(aut), 46))
	c.add_child(Ui.rot("A história se passa em %s. Filmar no lugar convence mais; um dublê com a mesma cara custa menos. Cada parada soma uma semana." % alvo.nome, 15, Ui.CINZA, false, true))
	for id in f.locais:
		var l := Banco.locacao(id)
		c.add_child(Ui.painel(Ui.linha([Bandeira.no(l.iso, 16), Ui.cresce(Ui.coluna([Ui.rot(l.nome, 16, Ui.TINTA, true), Ui.rot(l.frase, 13, Ui.CINZA, false, true)], 0)), Ui.bot_ic("fechar", _marca_local.bind(id), "Tirar", 14)], 10), 10, Ui.PAINEL2))
	if f.locais.is_empty():
		c.add_child(Ui.painel(Ui.rot("Por enquanto, tudo em estúdio, com cenário construído.", 15, Ui.TINTA, false, true), 12, Ui.PAINEL2))
		c.add_child(Ui.bot("Filmar em %s" % alvo.nome, _marca_local.bind(f.loc), true))
	c.add_child(Ui.separador())
	c.add_child(Ui.linha([Ui.cresce(Ui.rot("A história pede", 14, Ui.CINZA)), Ui.rot(m.dinheiro(Producao.orc_ideal(m, f)), 16, Ui.TINTA, true)]))
	c.add_child(Ui.linha([Ui.cresce(Ui.rot("Verba atual", 14, Ui.CINZA)), Ui.rot(m.dinheiro(f.orcamento), 16, Ui.TINTA, true)]))
	c.add_child(Ui.fluxo([Pecas.corpo_icone("estrela", "onde a história se passa", Color("e76624"), 13), Pecas.corpo_icone("estrela", "combina com o filme", Color("338ced"), 13), Pecas.corpo_icone("estrela", "escolhida", Ui.AMARELO, 13)], 12))
	c.custom_minimum_size.x = 330
	return Ui.linha([Ui.enche(mp), c], 18)


func _marca_local(id: String) -> void:
	if id in f.locais: f.locais.erase(id)
	else:
		f.locais.append(id)
		if f.locais.size() > 3: f.locais.pop_front()
	refaz()


# ---------------------------------------------------------------- no set

func _no_set() -> Control:
	var c := Ui.coluna([], 14)
	if f.fase in Producao.FASES:
		var tot := 0.0
		var ja := 0.0
		for i in 3:
			tot += float(f.prazo[Producao.FASES[i]])
			if i < Producao.FASES.find(f.fase): ja += float(f.prazo[Producao.FASES[i]])
		c.add_child(_linha_tempo(f.prazo, (ja + f.semana_fase) / tot))
	c.add_child(Ui.enche(FilmeSet.monta(self, f)))
	return c


func _diario() -> Control:
	if f.diario.is_empty(): return vazio("Nada anotado ainda", "O diário começa junto com as filmagens.")
	var c := Ui.coluna([], 10)
	for d in f.diario:
		c.add_child(FolhaRoteiro._par(Ui.larg(Pecas.maquina_forte(m.data_curta(d[0]), 14, Color("8a3b2a")), 120), Pecas.maquina(d[1], 16)))
	return Ui.linha([Ui.espaco(), Ui.larg(rola("diario", Ui.margem(Pecas.folha(c, 28), 6, 4, 10, 12)), 860), Ui.espaco()])
