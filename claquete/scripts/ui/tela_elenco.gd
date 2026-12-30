extends Tela
## Agência: procurar gente do mundo inteiro, abrir a ficha de cada um e negociar contratos.

const OFICIOS := [["ator", "Atores e atrizes"], ["direcao", "Direção"], ["roteiro", "Roteiro"], ["fotografia", "Fotografia"], ["musica", "Música"], ["montagem", "Montagem"], ["lista", "Minha lista"]]
const ORDENS := [["fama", "Fama"], ["promessa", "Promessas"], ["idade", "Mais jovens"], ["barato", "Mais baratos"], ["nome", "Nome"]]
const POR_VEZ := 40
static var _paises := {}   # ofício -> [[iso, quantos]...]


func topo() -> Control:
	if jogo.pessoa_sel != "":
		return FichaPessoa.topo(self, jogo.pessoa_sel)
	if jogo.escalando:
		return Ui.linha([Ui.bot("Parar de procurar", func(): jogo.escalando = {}; jogo.atualizar())])
	if est.get("oficio", "") == "camarim": return Camarim.topo(self)
	return abas("oficio", OFICIOS, "ator")


func monta() -> Control:
	if jogo.pessoa_sel != "" and m.pessoa(jogo.pessoa_sel): return FichaPessoa.monta(self, jogo.pessoa_sel)
	if not jogo.escalando and est.get("oficio", "") == "camarim": return Camarim.listar(self)
	return _busca()


func _filme() -> Dictionary:
	return m.filmes.get(jogo.escalando.get("filme", ""), {})


func _busca() -> Control:
	var f := _filme()
	var cargo: String = jogo.escalando.get("cargo", "") if f else est.get("oficio", "ator")
	var ids := []
	var o := _pedido(f, cargo)
	if cargo == "lista": ids = m.favoritos.filter(func(id): return m.pessoa(id).size() > 0)
	else: ids = Elenco.procurar(m, o)
	var g := Ui.fluxo([], 8)
	g.add_theme_constant_override("v_separation", 8)
	for id in ids:
		var op := {"w": 148.0, "marcado": m.favoritos.has(id)}
		if f:
			op.nota = Elenco.encaixe_visto(m, id, f, cargo)
			var av := Elenco.avaliar(m, id, f, cargo)
			op.sub = "pede " + m.dinheiro(av.pedido) if av.aceita else "sem interesse agora"
		else:
			var gs := _fortes(m.pessoa(id))
			op.sub = gs
		g.add_child(Pecas.cartao(m, id, jogo.abrir_pessoa.bind(id), op))
	Pecas.enche_fila(g)
	var res := Ui.coluna([g], 14)
	if ids.is_empty(): res = Ui.coluna([Tela.vazio("Sua lista está vazia" if cargo == "lista" else "Ninguém com este perfil", "Abra a ficha de alguém e use a estrela para guardar." if cargo == "lista" else "Afrouxe um filtro ou mude o país.")])
	elif ids.size() >= int(est.get("quantos", POR_VEZ)): res.add_child(Ui.linha([Ui.espaco(), Ui.bot("Mostrar mais", func(): muda("quantos", int(est.get("quantos", POR_VEZ)) + POR_VEZ)), Ui.espaco()]))
	var dir := Ui.coluna([], 12)
	if f: dir.add_child(_faixa(f, cargo))
	Ui.enche(res)
	dir.add_child(rola("gente", res))
	if cargo == "lista": return dir
	if not Ui.cel: return dividir(_filtros(f, cargo), dir, 236)
	var usados := 0
	for k in ["ficcao", "pais", "lingua", "genero", "sexo", "i0", "i1", "f0", "f1", "fora_idade"]: usados += int(est.has(k) and str(est[k]) not in ["", "false"])
	return filtrado("Filtros", _filtros(f, cargo), dir, 236, usados, "Ver %s" % ("mais de %d nomes" % ids.size() if ids.size() >= int(est.get("quantos", POR_VEZ)) else ("1 nome" if ids.size() == 1 else "%d nomes" % ids.size())), Ui.cresce(_campo_nome()))


func _fortes(p: Dictionary) -> String:
	return ", ".join(p.fortes.slice(0, 2).map(func(g): return Banco.genero(g)))


func _pedido(f: Dictionary, cargo: String) -> Dictionary:
	var o := {"ficcao": est.get("ficcao", false), "cargo": cargo, "quantos": est.get("quantos", POR_VEZ), "texto": est.get("texto", ""), "pais": est.get("pais", ""), "lingua": est.get("lingua", ""), "genero": est.get("genero", ""), "sexo": est.get("sexo", ""),
		"idade_min": est.get("i0", 18), "idade_max": est.get("i1", 100), "fama_min": float(est.get("f0", 0)), "fama_max": float(est.get("f1", 100)), "ordem": est.get("ordem", "fama"), "livre": est.get("livre", true) and not f.is_empty()}
	if f:
		o.filme = f
		o.ordem = est.get("ordem_f", "encaixe")
		if cargo.begins_with("p"):
			o.papel = f.papeis[cargo.substr(1).to_int()]
			o.erase("sexo")
			if not est.get("fora_idade", false):
				o.idade_min = maxi(Mirins.MIN if Mirins.papel(o.papel) else 18, int(o.papel.idade_min) - 4)
				o.idade_max = int(o.papel.idade_max) + 5
	return o


func _filtros(f: Dictionary, cargo: String) -> Control:
	var c := Ui.coluna([], 9)
	if not f: c.add_child(Ui.bot("Camarim" if Ui.cel else "Camarim   ·   F3", func():
		if Ui.cel: jogo._fecha_camada()
		Camarim.abrir(jogo), not Ui.cel))
	var fic := CheckBox.new()
	fic.text = "Só artistas fictícios"
	fic.button_pressed = est.get("ficcao", false)
	fic.toggled.connect(func(v): _filtra("ficcao", v))
	c.add_child(fic)
	if not Ui.cel: c.add_child(_campo_nome())
	c.add_child(_rotulo("Ordenar por"))
	var ch := "ordem_f" if f else "ordem"
	var ords := ([["encaixe", "Encaixe no papel"]] if f else []) + ORDENS
	c.add_child(_menu(ords, est.get(ch, ords[0][0]), ch))
	c.add_child(_rotulo("País"))
	c.add_child(_menu_paises(cargo))
	c.add_child(_rotulo("Fala"))
	var ls := Banco.linguas.keys()
	ls.sort_custom(func(a, b): return Banco.lingua(a) < Banco.lingua(b))
	c.add_child(_menu([["", "Qualquer língua"]] + ls.map(func(l): return [l, Banco.lingua(l).capitalize()]), est.get("lingua", ""), "lingua"))
	c.add_child(_rotulo("Forte em"))
	c.add_child(_menu([["", "Qualquer gênero"]] + Banco.GEN.map(func(g): return [g, Banco.genero(g)]), est.get("genero", ""), "genero"))
	if not cargo.begins_with("p"):
		c.add_child(_rotulo("Quem"))
		c.add_child(Ui.escolha([["", "Todos"], ["F", "Mulheres"], ["M", "Homens"]], est.get("sexo", ""), func(v): _filtra("sexo", v), 13))
		c.add_child(_faixa_num("Idade", "i0", "i1", 18, 100))
	else:
		var b := CheckBox.new()
		b.text = "Aceitar fora da idade"
		b.button_pressed = est.get("fora_idade", false)
		b.toggled.connect(func(v): _filtra("fora_idade", v))
		c.add_child(b)
	c.add_child(_faixa_num("Fama", "f0", "f1", 0, 100))
	if f:
		var b2 := CheckBox.new()
		b2.text = "Só quem tem agenda"
		b2.button_pressed = est.get("livre", true)
		b2.toggled.connect(func(v): _filtra("livre", v))
		c.add_child(b2)
	c.add_child(Ui.bot("Limpar filtros", func():
		for k in ["ficcao", "texto", "pais", "lingua", "genero", "sexo", "i0", "i1", "f0", "f1", "fora_idade", "livre", "quantos"]: est.erase(k)
		refaz()))
	return rola("filtros", c)


func _campo_nome() -> LineEdit:
	var tx := LineEdit.new()
	tx.placeholder_text = "Buscar pelo nome"
	tx.text = est.get("texto", "")
	tx.clear_button_enabled = true
	tx.text_submitted.connect(func(t): est.texto = t; est.quantos = POR_VEZ; refaz())
	tx.text_changed.connect(func(t): if t == "" and est.get("texto", "") != "": est.texto = ""; refaz())
	return tx


func _rotulo(t: String) -> Label:
	return Ui.rot(t, 13, Ui.CINZA)


func _filtra(k: String, v: Variant) -> void:
	est.quantos = POR_VEZ
	muda(k, v)


func _menu(itens: Array, atual: Variant, k: String) -> OptionButton:
	var i := 0
	for j in itens.size(): if itens[j][0] == atual: i = j
	return Ui.opcoes(itens.map(func(x): return x[1]), i, func(n): _filtra(k, itens[n][0]))


func _menu_paises(cargo: String) -> OptionButton:
	var bit: int = 1 if cargo == "ator" or cargo.begins_with("p") else int(Banco.PAPEIS.get(cargo, 1))
	if not _paises.has(bit):
		var n := {}
		for i in Banco.G.size(): if Banco.g_bits[i] & bit: n[Banco.G[i][7]] = n.get(Banco.G[i][7], 0) + 1
		var v := []
		for k in n: if k != "": v.append([k, n[k]])
		v.sort_custom(func(a, b): return a[1] > b[1])
		_paises[bit] = v
	var o := OptionButton.new()
	o.clip_text = true
	o.add_item("Mundo inteiro")
	var lista: Array = _paises[bit]
	var sel := 0
	for i in lista.size():
		o.add_icon_item(Bandeira.tex(lista[i][0]), "%s (%s)" % [Banco.pais(lista[i][0]), TelaRede.numero(lista[i][1])])
		if lista[i][0] == est.get("pais", ""): sel = i + 1
	o.get_popup().max_size.y = 560
	o.add_theme_constant_override("icon_max_width", 20)
	o.get_popup().add_theme_constant_override("icon_max_width", 20)
	o.select(sel)
	o.item_selected.connect(func(n): _filtra("pais", "" if n == 0 else lista[n - 1][0]))
	return o


func _faixa_num(nome: String, k0: String, k1: String, a: int, b: int) -> Control:
	var rot := _rotulo("")
	var diz := func(): rot.text = "%s: %d a %d" % [nome, est.get(k0, a), est.get(k1, b)]
	diz.call()
	var s0 := Ui.desliza(est.get(k0, a), a, b, 1, func(v): est[k0] = mini(int(v), int(est.get(k1, b))); diz.call())
	var s1 := Ui.desliza(est.get(k1, b), a, b, 1, func(v): est[k1] = maxi(int(v), int(est.get(k0, a))); diz.call())
	for s in [s0, s1]: s.drag_ended.connect(func(x): if x: est.quantos = POR_VEZ; refaz.call_deferred())
	return Ui.coluna([rot, s0, s1], 2)


## Papel em aberto, no alto da busca.
func _faixa(f: Dictionary, cargo: String) -> Control:
	var tx := Ui.coluna([], 2)
	if cargo.begins_with("p"):
		var p: Dictionary = f.papeis[cargo.substr(1).to_int()]
		tx.add_child(Pecas.maquina_forte("%s, %s" % [p.nome, Conjunto.baixo(Conjunto.funcao(f, cargo.substr(1).to_int()))], 20))
		var pede: Array = p.pede.keys() if p.pede is Dictionary else p.pede
		tx.add_child(Pecas.maquina("%s, %d a %d anos. %s. Pede %s." % [{"F": "Mulher", "M": "Homem"}.get(p.sexo, "Qualquer pessoa"), p.idade_min, p.idade_max, ", ".join(p.tracos.map(func(t): return Banco.roteiros.tracos[t].nome)), " e ".join(pede.slice(0, 2).map(func(a): return String(Banco.NOME_ATRIB.get(a, a)).to_lower()))], 15))
	else:
		tx.add_child(Pecas.maquina_forte(Elenco.NOME_CARGO[cargo], 20))
		tx.add_child(Pecas.maquina("Para %s, %s." % [f.titulo, Banco.genero(f.genero).to_lower()], 15))
	tx.add_child(Pecas.maquina("O número no cartão é o encaixe: quanto mais alto, melhor para este filme.", 13, Pecas.CINZA_PAPEL))
	Ui.cresce(tx)
	var bs := Ui.coluna([], 6)
	if cargo.begins_with("p"):
		var ja: Dictionary = f.get("testes", {}).get(cargo, {})
		var novo: bool = ja.is_empty() or m.semana - int(ja.s) >= 6
		var custo := Olheiros.custo_aberto(m)
		var b := Pecas.bot_papel("Teste aberto · %s" % m.dinheiro(custo) if novo else "Rever as leituras", func():
			var ids := Olheiros.teste_aberto(m, f, cargo)
			if ids:
				if novo: m.salvar()
				jogo.noite(NoiteTeste.new(), {"filme": f.id, "cargo": cargo, "ids": ids}))
		b.tooltip_text = "Oito pessoas pouco conhecidas sobem ao palco e disputam o papel"
		b.disabled = novo and custo > m.estudio.caixa
		bs.add_child(b)
		var janela := "Hoje · nova fila em 6 sem." if novo else "%d candidatos · mais %d sem." % [ja.ids.size(), 6 - (m.semana - int(ja.s))]
		bs.add_child(Pecas.maquina(janela, 13, Pecas.CINZA_PAPEL))
	bs.add_child(Pecas.bot_papel("Voltar ao filme", func(): jogo.escalando = {}; jogo.abrir_filme(f.id)))
	return Pecas.folha(Ui.linha([Poster.novo(m, f, 52), tx, bs], 16), 12)
