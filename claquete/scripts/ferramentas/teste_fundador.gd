extends RefCounted
const Palcos := preload("res://scripts/sim/palcos.gd")
## Abertura, carreira e transações com o mesmo relógio e as mesmas regras da interface.


static func rodar(t: Variant) -> void:
	var ok: Callable = t if t is Callable else t.ok
	Banco.carregar()
	var op := Fundador.opcoes()
	op.merge({"capital": "credito", "idade": 14, "artistico": "Elisa Machado", "civil": "Elisa Melo"}, true)
	var a := Fundador.plano("independente", 2027, "BR", op)
	var m := Mundo.novo("Luz", "independente", 2027, "BR", 1080, 0, op)
	var d := m.fundador
	var e := m.estudio
	ok.call(d.nome == "Elisa Machado" and d.civil == "Elisa Melo" and m.ano() - m.pessoa(Fundador.ID).nasc == 18, "Carreira começa adulta com nome artístico")
	ok.call(e.cidade == "poa" and e.sala and is_equal_approx(e.caixa, a.total) and is_equal_approx(e.divida, a.credito), "Sala e crédito de abertura conferem com a prévia")
	ok.call(is_equal_approx(d.patrimonio, a.saldo) and is_equal_approx(a.base, m.custo_fixo() + m.juros() + Fundador.parcela(m)), "Aporte separado do caixa e fôlego da empresa")
	ok.call(Sedes.ficha("poa", 1920).janelas != Sedes.ficha("poa", 2027).janelas and Sedes.cambio("BR", 1920) == 0, "Sede respeita a época e evita câmbio fora da série")
	var semanal := Fundador.teto_salario(m) * 0.5
	var juros := m.juros()
	ok.call(Fundador.salario(m, semanal).is_empty() and m.avancar(), "Gestor define pró-labore")
	ok.call(is_equal_approx(d.patrimonio, a.saldo + semanal) and is_equal_approx(a.total - e.caixa, m.custo_fixo() + juros + a.parcela), "Parcela e pró-labore pagos só uma vez")
	Fundador.semana(m)
	ok.call(e.parcelas == Fundador.PARCELAS - 1 and is_equal_approx(e.divida, a.credito - a.parcela), "Idempotência da semana e saldo da dívida")
	m.quitar(e.divida)
	ok.call(e.parcelas == 0 and Fundador.parcela(m) == 0.0, "Quitação antecipada encerra as parcelas")
	var total: float = e.caixa + d.patrimonio
	ok.call(not Fundador.reinvestir(m, -1).is_empty() and Fundador.reinvestir(m, semanal).is_empty() and is_equal_approx(total, e.caixa + d.patrimonio), "Reinvestir preserva o total e recusa valor negativo")
	var f := Pauta.aprovar(m, Pauta.criar(m, true), 0)
	ok.call(f.autor == Fundador.ID and m.vivo(Fundador.ID).agenda.any(func(c): return c.filme == f.id), "Roteiro autoral reserva a agenda")
	ok.call(Fundador.assumir(m, f, "direcao").is_empty() and Fundador.assumir(m, f, "p0").is_empty() and not Fundador.veto(m, f).is_empty(), "Atuar e dirigir exige delegar a produção")
	ok.call(Fundador.assumir(m, f, "producao").is_empty() and Fundador.veto(m, f).is_empty() and Fundador.funcoes(f).size() == 3, "Créditos acumulados após delegação")
	m.receber(0.1)
	ok.call(Sedes.instalar(m, "seul", "filial").is_empty() and Sedes.presente(m, "KR") and not Sedes.instalar(m, "seul", "filial").is_empty(), "Filial não duplica")
	ok.call(Sedes.instalar(m, "seul", "sede").is_empty() and e.pais == "KR" and Sedes.presente(m, "BR") and not e.filiais, "Transferir sede deixa parceria e elimina aluguel duplicado")
	var vaga := "teste_fundador_%d" % OS.get_process_id()
	var salvo := m.salvar(vaga)
	var copia := Mundo.abrir(vaga)
	DirAccess.remove_absolute("%s/%s.sav" % [Mundo.PASTA, vaga])
	ok.call(salvo == OK and copia != null and copia.fundador == d and copia.rng.state == m.rng.state and copia.estudio.marca == e.marca, "Reabertura preserva perfil, contas, logotipo e sorteios")
	_dupla(ok)
	_legado(ok)
	_palcos(ok)
	_migracao(ok)


static func _legado(ok: Callable) -> void:
	var m := Mundo.novo("Sol", "independente", 2027, "BR", 751, 0, Fundador.opcoes())
	m.receber(0.15)
	var d := m.fundador
	var caixa: float = m.estudio.caixa
	var saldo: float = d.patrimonio
	ok.call(Fundador.cotas(m, 20, "emitir").is_empty() and d.votos == 80 and m.estudio.caixa > caixa and d.patrimonio == saldo, "Emissão dilui votos e capitaliza a empresa")
	ok.call(Fundador.distribuir(m, 0.1).is_empty() and is_equal_approx(d.patrimonio - saldo, 0.08) and not Fundador.distribuir(m, 0.1).is_empty(), "Dividendo proporcional sem distribuir o mesmo lucro duas vezes")
	ok.call(Fundador.formar(m, "Ari").is_empty() and not Fundador.transferir(m).is_empty(), "Sucessão precisa de formação")
	for i in Fundador.duracao_formacao(m):
		while m.pendencias: m.decidir(0)
		m.avancar()
	ok.call(Fundador.transferir(m).is_empty() and d.gestao == "sucessao" and Fundador.transferir(m, true).is_empty(), "Entrega e retomada da gestão")
	ok.call(Fundador.cotas(m, 30, "vender").is_empty() and d.gestao == "conselho" and not Sedes.instalar(m, "seul", "filial").is_empty(), "Perda da maioria bloqueia expansão")
	ok.call(Fundador.cotas(m, 10, "comprar").is_empty() and Fundador.transferir(m, true).is_empty(), "Recompra permite recuperar a gestão")
	ok.call(Fundador.cotas(m, d.participacao, "vender").is_empty() and Fundador.recomecar(m, "Lua").is_empty() and m.estudio.nome == "Lua" and d.empresas[0].nome == "Sol" and d.votos == 100, "A carreira atravessa a venda e a nova empresa")


static func _migracao(ok: Callable) -> void:
	var m := Mundo.novo("Antiga", "independente", 1920, "BR", 383)
	var caixa: float = m.estudio.caixa
	var fixo := m.custo_fixo()
	var rng := m.rng.state
	Fundador.comecar(m, Fundador.opcoes("BR", 1920), true)
	Fundador.comecar(m, Fundador.opcoes(), false)
	ok.call(m.estudio.caixa == caixa and m.custo_fixo() == fixo and m.rng.state == rng and m.fundador.migrado, "Adesão de partida antiga preserva caixa, despesas e sorteios")


static func _palcos(ok: Callable) -> void:
	var op := Fundador.opcoes()
	op.sala = false
	var m := Mundo.novo("Lago", "independente", 2027, "BR", 911, 0, op)
	m.receber(100)
	var f := m.comprar_roteiro(m.roteiros[0].id)
	for cargo in Producao.cargos(f):
		var papel: bool = cargo.begins_with("p")
		var p := m.novo_talento("ator" if papel else cargo, "BR", Producao.contrato(f, cargo).get("sexo", "F"), 31)
		p.id = m.novo_id("n")
		m.novatos[p.id] = p
		m.contratar(f, p.id, cargo, {"cache": 0.01})
	f.tecnica = "live"
	f.locais = ["poa"]
	ok.call(m.sinal_verde(f) and f.get("palco", 0) == 1 and f.get("foto_equipe", []).size() > 1 and f.ajuste > 0, "Produção reserva palco, registra a equipe e aproveita a acústica")
	var g := m.comprar_roteiro(m.roteiros[0].id)
	g.tecnica = "live"
	Fundador.assumir(m, g, "producao")
	ok.call(not Fundador.veto(m, g).is_empty() and Palcos.reserva(m, 1).id == f.id, "Sem espaço para duas reservas simultâneas")
	var fixo := m.custo_fixo()
	ok.call(Palcos.gerir(m, "galpao").is_empty() and Fundador.veto(m, g).is_empty() and is_equal_approx(m.custo_fixo() - fixo, Palcos.semanal(m, "galpao")), "Galpão libera uma segunda produção e cobra o aluguel exato")
	ok.call(Palcos.gerir(m, "devolver", 2).is_empty() and is_equal_approx(fixo, m.custo_fixo()), "Devolução elimina aluguel")
	g.preferencia_palco = 0
	g.locais = []
	ok.call(not Fundador.veto(m, g).is_empty(), "Filmagem fora requer locação")
	g.locais = ["poa"]
	ok.call(Fundador.veto(m, g).is_empty() and Palcos.planejar(m, g).custo > 0, "Locação externa dispensa o palco e custa transporte")
	g.preferencia_palco = 2
	ok.call(Palcos.gerir(m, "proprio").is_empty() and not Fundador.veto(m, g).is_empty() and m.mercado_vivo.get("expansoes", []).size() == 2, "Expansão registra o caixa anterior e exige tempo de obra")
	for i in Palcos.OBRA:
		while m.pendencias: m.decidir(0)
		m.avancar()
	ok.call(Fundador.veto(m, g).is_empty() and Palcos.planejar(m, g).acustica == 90, "Palco novo liberado na data combinada")
	var p := Palcos.palco(m, 1)
	for i in 24:
		if f.fase == "filmagem": break
		while m.pendencias: m.decidir(0)
		m.avancar()
	ok.call(p.uso > 0 and not Palcos.gerir(m, "revisar", 1).is_empty(), "Desgaste pela rodagem e proteção da agenda durante revisão")
	m.cancelar(f)
	ok.call(Palcos.gerir(m, "revisar", 1).is_empty() and p.uso == 0 and p.libera == m.semana + 2 and p.obras[0].id == f.id, "Revisão bloqueia o espaço por duas semanas e preserva o histórico")


static func _dupla(ok: Callable) -> void:
	var op := Fundador.opcoes("BR", 2012)
	op.merge({"origem": "interprete", "experiencia": Fundador.sugestao("interprete"), "sala": false, "contato": "Agentes"}, true)
	var m := Mundo.novo("Aurora", "independente", 2012, "BR", 713, 0, op)
	var d := m.fundador
	var id := Fundador.ID
	var ficha := m.pessoa(id)
	var nivel: int = ficha.atrib.atuacao
	ok.call(Fundador.pontos(d.experiencia) == Fundador.PONTOS and nivel == 86 and m.fama(id) == 16.0, "Intérprete começa com experiência, voz treinada e visibilidade")
	m.receber(100)
	var f := m.comprar_roteiro(m.roteiros[0].id)
	var livre := Producao.custo_total(f)
	var saldo: float = d.patrimonio
	var cache := Fundador.cache_atuacao(m, f, "p0")
	ok.call(Fundador.produzir_e_atuar(m, f, "p1").is_empty() and Producao.custo_total(f) == livre and Fundador.papel(f) == "p1", "Produção com papel sem cachê")
	ok.call(Fundador.produzir_e_atuar(m, f, "p0", 50).is_empty() and f.papeis[1].ator == "" and is_equal_approx(Producao.custo_total(f), livre + cache / 2), "Trocar de papel libera o anterior e atualiza o orçamento")
	ok.call(Fundador.produzir_e_atuar(m, f, "p0", 100).is_empty() and is_equal_approx(Producao.custo_total(f), livre + cache) and d.patrimonio == saldo, "Cachê integral entra no orçamento sem antecipação")
	var creditos := ["Produção", "Atuação · " + f.papeis[0].nome]
	ok.call(Fundador.funcoes(f) == creditos and Fundador.veto(m, f) == "", "Produção e atuação dão dois créditos e não exigem delegação")
	for cargo in Producao.cargos(f):
		if Producao.quem(f, cargo): continue
		var p := m.novo_talento("ator" if cargo.begins_with("p") else cargo, "BR", Producao.contrato(f, cargo).get("sexo", "F"), 33)
		p.id = m.novo_id("n")
		m.novatos[p.id] = p
		m.contratar(f, p.id, cargo, {"cache": 0.01})
	var outro: String = f.papeis[1].ator
	ok.call(not Fundador.produzir_e_atuar(m, f, "p1").is_empty() and f.papeis[1].ator == outro and f.papeis[0].ator == id, "Um contrato alheio exige confirmação antes de qualquer troca")
	ok.call(m.sinal_verde(f) and m.vivo(id).agenda.size() == 1 and f.cache_em_aberto == cache and not Fundador.produzir_e_atuar(m, f, "p0").is_empty(), "Uma única agenda e cachê fechado no sinal verde")
	for i in 85:
		if f.fase == "pronto": break
		while m.pendencias: m.decidir(0)
		m.avancar()
	ok.call(f.fase == "pronto" and is_equal_approx(d.patrimonio, saldo + cache) and d.caches == cache and f.cache_em_aberto == 0, "Ao fim das filmagens o cachê chega uma vez ao patrimônio pessoal")
	m.vender_direto(f)
	ok.call(d.filmografia.size() == 1 and m.obra(f.id).produtor == id and id in m.obra(f.id).elenco, "Venda direta registra créditos duplos no mesmo dia")
	var geral := Elenco.carreira(m, id)
	ok.call(geral.size() == 1 and geral[0].producao and int(geral[0].bits) & 1, "Ficha geral soma atuação e produção sem duplicar o filme")
	for i in 2:
		while m.pendencias: m.decidir(0)
		m.avancar()
	ok.call(d.filmografia.size() == 1 and d.filmografia[0].funcoes == creditos and d.filmografia[0].cache == cache and ficha.atrib.atuacao > nivel, "Estreia registra função dupla, cachê e evolução artística uma vez")
	var vaga := "teste_dupla_%d" % OS.get_process_id()
	var salvo := m.salvar(vaga)
	var copia := Mundo.abrir(vaga)
	DirAccess.remove_absolute("%s/%s.sav" % [Mundo.PASTA, vaga])
	ok.call(salvo == OK and copia != null and copia.fundador == d and copia.pessoa(id).atrib.atuacao == ficha.atrib.atuacao and Fundador.funcoes(copia.filmes[f.id]) == creditos, "Créditos, cachês e técnica permanecem ao carregar a carreira")
