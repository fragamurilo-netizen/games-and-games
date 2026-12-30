class_name Procura
extends RefCounted
## Busca única (Ctrl+K): lugares, comandos, filmes da casa, gente do mundo todo e obras do acervo na mesma lista.

static func abrir(j) -> void:
	var campo := LineEdit.new()
	campo.placeholder_text = "Pessoa, filme, lugar ou comando"
	campo.add_theme_font_size_override("font_size", 21)
	var lista := Ui.coluna([], 3)
	var rola := Ui.rola(lista)
	rola.custom_minimum_size.y = 470
	var achados := []
	var enche := func(t: String):
		Ui.limpar(lista)
		achados.assign(achar(j, t))
		var g := ""
		for a in achados:
			if a[0] != g:
				g = a[0]
				lista.add_child(Ui.margem(Ui.rot(g, 13, Ui.APAGADO, true), 8, 7, 0, 1))
			var tx := Ui.linha([a[4] if a[4] else Icone.no(a[1], 20, Ui.CINZA), Ui.rot(a[2], 16, Ui.TINTA, true), Ui.cresce(Ui.corta(Ui.rot(a[3], 14, Ui.CINZA)))], 11)
			lista.add_child(Ui.clicavel(tx, func(): j._fecha_camada(); a[5].call(), false, 7))
		if achados.is_empty(): lista.add_child(Ui.margem(Ui.rot("Nada com esse nome.", 16, Ui.CINZA), 8, 12))
	campo.text_changed.connect(enche)
	campo.text_submitted.connect(func(_t):
		if achados:
			var a: Array = achados[0]
			j._fecha_camada()
			a[5].call())
	enche.call("")
	j.janela(Ui.coluna([campo, rola, Ui.espaco(1) if Ui.cel else Ui.rot("Enter abre o primeiro da lista   ·   Esc fecha", 13, Ui.APAGADO)], 10), 720, true)
	campo.grab_focus.call_deferred()


## [grupo, ícone, nome, explicação, retrato ou nulo, ação]
static func achar(j, t: String) -> Array:
	var m: Mundo = j.m
	var q := Banco.simples(t.strip_edges())
	var v := []
	var bate := func(x: String) -> bool: return q == "" or Banco.simples(x).contains(q)
	for k in j.CURTOS: if bate.call(j.CURTOS[k][0]) or (q.length() > 3 and bate.call(j.CURTOS[k][1])): v.append(["Lugares", j.LUGARES[k][4], j.CURTOS[k][0], j.CURTOS[k][1], null, j.ir.bind(k)])
	for x in [["pular", "Avançar até algo importante", "Tecla 4", j.pular], ["faisca", "Falar com a Lia", "Tecla L", j.assistente], ["sol", "Trocar modo claro e escuro", "", j.troca_modo], ["engrenagem", "Opções", "Som, tela cheia, tamanho das letras", j.opcoes],
		["dado", "Sortear um roteiro", "Uma história nova, que você ajusta antes de aceitar", func(): j.estado("roteiros").aba = "surpresa"; j.ir("roteiros")], ["bilhete", "Salvar a partida", "", j._guardar.bind("auto", false)]]:
		if bate.call(x[1]): v.append(["Comandos", x[0], x[1], x[2], null, x[3]])
	if q.length() < 2: return v if q == "" else v.slice(0, 12)
	for f in m.meus(): if bate.call(f.titulo): v.append(["Seus filmes", "claquete", f.titulo, Producao.NOME_FASE[f.fase], null, j.abrir_filme.bind(f.id)])
	var gente := Elenco.procurar(m, {"texto": t, "quantos": 8, "idade_min": 18})
	for id in gente:
		var p := m.pessoa(id)
		v.append(["Pessoas", "pessoas", p.nome, "%s, %d anos" % [Banco.pais(p.pais), Elenco.idade(m, id)], null, j.abrir_pessoa.bind(id)])
	v.append(["Acervo", "rolo", "Procurar \"%s\" na história do cinema" % t.strip_edges(), "Filmes e séries reais", null, func():
		j.estado("acervo").erase("obra")
		j.estado("acervo").texto = t.strip_edges()
		j.ir("acervo")])
	return v
