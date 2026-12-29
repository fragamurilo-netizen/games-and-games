extends RefCounted
## A mesma fundadora pode tomar caminhos diferentes sem que abrir uma tela altere o futuro.

static func rodar(t: RefCounted) -> void:
	Banco.carregar()
	var op := Fundador.opcoes("BR", 2012)
	op.cidade = "poa"
	op.sala = true
	var m := Mundo.novo("Luz do Sul", "independente", 2012, "BR", 713, 0, op)
	var coreia := Mundo.novo("Luz do Sul", "independente", 2012, "KR", 713, 0, op)
	t.ok(m.fundador.nome == coreia.fundador.nome and coreia.fundador.nacionalidade == "BR" and m.estudio.cidade != coreia.estudio.cidade and m.custo_fixo() != coreia.custo_fixo(), "sede independente da nacionalidade e custo local")
	t.ok(m.estudio.cidade == "poa" and m.meus().is_empty() and Diretoria.vagas_livres(m) == 1, "sala de Porto Alegre para uma pessoa")
	var i := Pauta.criar(m, true)
	i.notas = "A projeção deixa o rosto na sombra."
	var a := Diretoria.abrir_vaga(m, "producao")
	var b := Diretoria.abrir_vaga(m, "desenvolvimento")
	t.ok(a.lista.size() == 3 and b.lista.size() == 3, "três finalistas por cargo")
	var antes := m.rng.state
	var caixa: float = m.estudio.caixa
	for p in a.lista:
		Diretoria.entrevistar(m, p, i)
		Diretoria.entrevistar(m, p, i, true)
		t.ok(is_equal_approx(p.proposta, i.teto * 0.8), "entrevista com corte de 20%")
	t.ok(a.lista[0].plano != a.lista[1].plano, "planos distintos")
	for k in 3:
		var plano := Pauta.debater(m, i, k)
		t.ok(is_equal_approx(plano.saldo, plano.fluxo[-1][1]) and plano.cenarios[0] < plano.cenarios[2], "fluxo semanal fecha nos três cenários")
		for cargo in ["producao", "financas", "distribuicao"]:
			for pergunta in 4: t.ok(not Pauta.parecer(m, plano, cargo, pergunta).is_empty(), "parecer contextual")
	t.ok(m.semana == 0 and antes == m.rng.state and caixa == m.estudio.caixa, "consultar e pensar é livre")
	a.lista[0].pretensao = 60
	Diretoria.propor(m, a, a.lista[0])
	t.ok(a.lista[0].tentativas == 1 and m.diretoria.equipe.is_empty(), "a contraproposta não contrata")
	var slot := "teste_rh_" + str(OS.get_process_id())
	t.ok(m.salvar(slot) == OK, "gravar durante entrevista")
	var copia := Mundo.abrir(slot)
	var outra := Mundo.abrir(slot)
	DirAccess.remove_absolute("%s/%s.sav" % [Mundo.PASTA, slot])
	t.ok(copia.diretoria == m.diretoria and copia.fundador.votos == m.fundador.votos and copia.rng.state == antes, "preserva proposta, texto, prazo, sorteio e votos")
	for x in [m, copia, outra]:
		var v: Dictionary = x.diretoria.vagas[0 if x == outra else 1]
		v.lista[0].pretensao = 100
		Diretoria.propor(x, v, v.lista[0])
		t.ok(x.diretoria.equipe.size() == 1 and Diretoria.vagas_livres(x) == 0 and x.diretoria.ex.size() == 2, "uma escolha e dois nomes no histórico")
		x.avancar()
	t.ok(m.rng.state == copia.rng.state and m.estudio == copia.estudio and m.diretoria == copia.diretoria, "a semana não muda ao reabrir")
	t.ok(Pauta.prazo(m) == 4 and Pauta.prazo(outra) == 2, "desenvolvimento adianta o tratamento")
	t.ok(Pauta.debater(m, i, 0).semanas + 2 == Pauta.debater(outra, Pauta.atual(outra), 0).semanas, "produção antecipa a rodagem")
	print("Luz do Sul · semente 713 · produção e desenvolvimento · prazos ", Pauta.prazo(m), "/", Pauta.prazo(outra), " semanas · caixa ", m.dinheiro(m.estudio.caixa), "/", outra.dinheiro(outra.estudio.caixa))
	var f := Pauta.aprovar(m, i, 2)
	t.ok(f.papeis[0].nome == "Inês" and f.argumento.notas == i.notas and f.loc == "poa" and f.socio.parte == 0.4, "texto, personagem, locação e plano chegam à produção")
	t.ok(Pauta.aprovar(m, i, 0).is_empty(), "a mesma aprovação não gera duas obras")
	f.fase = "pos"
	var j := m.valor_janelas(f)
	t.ok(not j.is_empty(), "pré-venda antes de haver crítica ou bilheteria")
	if j:
		var midia: String = j.keys()[0]
		var d := Licencas.oferta(m, f, "BR", midia, 26, true)
		var saldo: float = m.estudio.caixa
		Licencas.assinar(m, f, d)
		t.ok(m.estudio.caixa > saldo and Licencas.disponivel(m, f, "KR", midia, true).is_empty(), "recebe pela venda local e conserva a Coreia")
		saldo = m.estudio.caixa
		Licencas.assinar(m, f, d)
		t.ok(m.estudio.caixa == saldo and not Licencas.disponivel(m, f, "*", "*", true).is_empty(), "a venda não se repete nem é sobreposta")
		m.semana += 26
		t.ok(Licencas.disponivel(m, f, "*", "*", true).is_empty(), "expiração devolve a licença")
	var arquivo := "user://" + slot + ".csv"
	t.ok(Licencas.csv(m, arquivo) == OK and "O Último Rolo" in FileAccess.get_file_as_string(arquivo), "CSV de catálogo")
	DirAccess.remove_absolute(arquivo)
	var retratos := hash(Banco.rostos)
	for q in Banco.rostos.keys().slice(0, 20): Figurino.ficha(m.pessoa("Q" + q))
	t.ok(hash(Banco.rostos) == retratos, "a ilustração preserva os dados de origem")
	t.ok(not DirAccess.dir_exists_absolute("res://data/fotos") and not FileAccess.file_exists("res://data/mundo/fotos.json"), "o jogo não carrega fotografia de ninguém")

	_festival_e_memoria(t)


static func _festival_e_memoria(t: RefCounted) -> void:
	var m := Mundo.novo("Estúdio Livre", "medio", 2012, "BR", 334)
	var f := m.comprar_roteiro(m.roteiros[0].id)
	f.fase = "pronto"
	m.noticia("estudio", "Uma produção", f.id)
	var edicao: Dictionary = m.noticias[0]
	var arquivo := Jornal.materia(m, edicao, 0)
	var n := m.noticias.size()
	m.noticia("estudio", "Uma produção", f.id)
	t.ok(m.noticias.size() == n, "uma notícia por acontecimento")
	t.ok(m.inscrever(f, "cannes") and not m.inscrever(f, "cannes"), "festival reserva a cópia uma vez")
	t.ok(not m.agendar(f, 1, "limitado", {}, "casa"), "primeira exibição reservada bloqueia estreia em salas")
	m.vender_direto(f)
	t.ok(f.fase == "pronto" and m.retirar_festival(f) and not m.retirar_festival(f), "a exclusividade também vale fora das salas")
	t.ok(arquivo.corpo == Jornal.materia(m, edicao, 0).corpo, "a edição fechada preserva o que era conhecido")
	m.semana = 51
	var c := Premios.cerimonia("otelo")
	var v := Premios.elegiveis(m, c, 2012)
	t.ok(v.size() >= Rivais.calendario(m, 2012).filter(func(x): return x.pais == "BR").size() and v.all(func(x): return x.semana_abs <= m.semana), "o prêmio inclui obras locais além da parada global")
	f.fase = "catalogo"
	f.lancado = 0
	f.copia = {"seg": 100.0, "cortes": [Trailer._corte("preto", 1.0, "fim")], "capitulos": [[0, "Início"]]}
	var original := hash(f.copia)
	t.ok(not Licencas.restauro(m, f), "não há edição de aniversário no primeiro ano")
	m.semana = 260
	var d := Licencas.restauro(m, f)
	var saldo: float = m.estudio.caixa
	Licencas.restaurar(m, f)
	Licencas.restaurar(m, f)
	t.ok(is_equal_approx(saldo - m.estudio.caixa, d.casa), "a restauração não cobra duas vezes")
	m.semana += d.semanas
	Licencas.semana(m)
	t.ok(f.restauro.entregue and hash(f.copia) == original and f.restauro.sessao.capitulos[0][0] == 1, "nova cartela preserva a cópia original")
	_mostra(t, m, f, original)


static func _mostra(t: RefCounted, m: Mundo, f: Dictionary, original: int) -> void:
	var sorteio := m.rng.state
	var saldo: float = m.estudio.caixa
	f.critica = 82.0
	f.publico_nota = 68.0
	f.por_pais = {"BR": 0.6, "KR": 0.4}
	f.bilheteria = 1.0
	f.socio.parte = 0.25
	f.socio.fica = 0.30
	var a := Mundo.Mostra.plano(m, f, "BR", 1, 2)
	var b := Mundo.Mostra.plano(m, f, "KR", 0, 1)
	t.ok(not a.trava and not b.trava and b.lugares < a.lugares and a.maximo <= a.lugares and a.data > b.data, "mostra regional e cinema de bairro têm custos, capacidades e prazos próprios")
	t.ok(sorteio == m.rng.state and saldo == m.estudio.caixa, "a prévia da reprise é só uma estimativa")
	var falso := a.duplicate(true)
	falso.casa = 0.0
	t.ok(Mundo.Mostra.reservar(m, falso) != "" and saldo == m.estudio.caixa, "orçamento adulterado é recusado")
	Licencas.lote(m, f, 0.2, 3, "Cessão integral")
	t.ok(Mundo.Mostra.reservar(m, a) != "" and saldo == m.estudio.caixa, "licença mundial impede a reprise")
	m.semana += 3
	t.ok(Mundo.Mostra.reservar(m, a) != "", "orçamento vencido")
	a = Mundo.Mostra.plano(m, f, "BR", 1, 2)
	t.ok(Mundo.Mostra.reservar(m, a) == "" and Mundo.Mostra.reservar(m, a) != "", "uma única reserva")
	t.ok(is_equal_approx(saldo - m.estudio.caixa, a.casa) and not Licencas.disponivel(m, f, "*", "*", true).is_empty(), "reserva desconta só a parte da casa e impede a venda global")
	var slot := "mostra_" + str(OS.get_process_id())
	t.ok(m.salvar(slot) == OK, "salva sessão agendada")
	var copia := Mundo.abrir(slot)
	DirAccess.remove_absolute("%s/%s.sav" % [Mundo.PASTA, slot])
	for mundo in [m, copia]:
		mundo.semana = a.data - 1
		Mundo.Mostra.semana(mundo)
		t.ok(is_equal_approx(mundo.estudio.caixa, saldo - a.casa), "nenhum ingresso creditado antes da hora")
		mundo.semana = a.data
		Mundo.Mostra.semana(mundo)
		Mundo.Mostra.semana(mundo)
	var r: Dictionary = f.mostras[0]
	t.ok(m.rng.state == copia.rng.state and r == copia.filmes[f.id].mostras[0] and m.estudio.caixa == copia.estudio.caixa, "mesmo desfecho após carregar")
	t.ok(r.pessoas <= r.lugares and r.pessoas >= a.minimo and r.pessoas <= a.maximo and is_equal_approx(saldo + r.saldo, m.estudio.caixa), "lotação e repasse líquido corretos sem duplicidade")
	t.ok(f.bilheteria == 1.0 and hash(f.copia) == original, "contas da estreia e cópia de época preservadas")
	t.ok(Mundo.Mostra.plano(m, f, "BR", 0, 0).trava != "" and Mundo.Mostra.plano(m, f, "KR", 0, 0).trava == "", "intervalo de descanso por mercado")
	m.semana += 52
	t.ok(Mundo.Mostra.plano(m, f, "BR", 2, 0).trava == "", "retorno após um ano")
	print("Reprise · %d pessoas, %d fãs, resultado de %s" % [r.pessoas, r.fas, m.dinheiro(r.saldo)])
