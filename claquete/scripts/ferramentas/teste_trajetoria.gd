extends RefCounted
## Regressões do Camarim. O elenco e as obras criados para a prova são fictícios.


static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var m := Mundo.novo("Farol", "medio", 2012, "BR", 713)
	var estado := m.rng.state
	var pessoas := m.novatos.keys().filter(func(id): return id.begins_with("n_companhia_"))
	ok.call(pessoas.size() == 24, "companhia em qualquer país e com bastidores desligados")
	var tracos := {}
	for id in pessoas:
		var p := m.pessoa(id)
		var f := Figurino.ficticia(p, m.ano())
		var velha := Figurino.ficticia(p, m.ano() + 35)
		ok.call(f.assimetria == velha.assimetria and f.semente == velha.semente and f.olhos == velha.olhos and f.queixo_alt == velha.queixo_alt, "traços persistem em outra idade")
		tracos[hash([f.assimetria, f.nariz_comp, f.queixo_alt, f.compleicao])] = true
		Trajetoria.convite(m, id)
		Trajetoria.opcoes(m, id)
	ok.call(tracos.size() == 24 and m.rng.state == estado, "rosto e corpo distintos sem sorteio no relógio da partida")
	var veterano: String = pessoas[7]
	var cv := Elenco.carreira(m, veterano)
	ok.call(cv.size() >= 6 and cv.any(func(x): return x.serie) and cv.any(func(x): return not x.serie), "veterano tem obras anteriores no cinema e na televisão")
	ok.call(cv.all(func(x): return x.ano < m.ano() and m.obra(x.id).anterior and m.pessoa(veterano).nasc + 18 <= x.ano), "créditos anteriores respeitam ano e maioridade")
	ok.call(Trajetoria.responder(m, veterano, "lembrar") and m.vivo(veterano).conversas[0].fala.contains(m.obra(cv[0].id).papel), "a pessoa se lembra do papel anterior")
	var a: String = pessoas[0]
	var b: String = pessoas[1]
	var c: String = pessoas[2]
	var p := m.pessoa(a)
	var f := Figurino.ficticia(p, m.ano())
	var jovem := Fisico.em(f, 22)
	var idosa := Fisico.em(f, 75)
	ok.call(jovem.altura > idosa.altura and idosa.velho > jovem.velho and idosa.gris > jovem.gris, "mudança gradual do corpo, pele e cabelo")
	var imagem := Retrato.novo(m, a, 160, 200)
	ok.call(not imagem.foto and not imagem.esboco and imagem.tex.get_width() >= 160, "o motor desenha o retrato da pessoa fictícia")
	imagem.free()
	ok.call(not Trajetoria.pode_conversar(m, "Q38111") and not Trajetoria.responder(m, "Q38111", "ouvir"), "sem atribuir conversa a pessoa real")
	ok.call(Trajetoria.responder(m, a, "ouvir") and not Trajetoria.responder(m, a, "ouvir"), "uma escuta não repete a recompensa")
	ok.call(Trajetoria.responder(m, a, "principal") and not Trajetoria.responder(m, a, "elenco"), "uma promessa por vez")
	var caixa: float = m.estudio.caixa
	ok.call(Trajetoria.responder(m, b, "teste") and m.estudio.caixa < caixa and m.vivo(b).testado and not Trajetoria.responder(m, b, "teste"), "teste de câmera único e pago")
	ok.call(Trajetoria.responder(m, c, "elenco"), "prazo de apoio aberto")
	Trajetoria.gravar(m, {"papeis": [{"ator": b}, {"ator": a}], "titulo": "Hora marcada"})
	ok.call(m.trajetos.prazos.has(a), "papel secundário não quita protagonista")
	var antes := m.rng.state
	ok.call(m.salvar("teste_camarim_11") == OK, "salvou elenco e prazos")
	m = Mundo.abrir("teste_camarim_11")
	ok.call(m and m.rng.state == antes and m.trajetos.prazos.has(c) and m.trajetos.prazos.size() == 2 and m.vivo(a).conversas.size() == 2, "voltou com a mesma agenda, diálogo e sorte")
	ok.call(hash(Figurino.ficticia(m.pessoa(a), m.ano())) == hash(f), "mesma interpretação visual após abrir")
	ok.call(Elenco.carreira(m, veterano) == cv, "acervo da carreira persiste")
	var s := Series.criar(m, {"titulo": "Linha de Porto", "formato": "semanal", "genero": "drama"})
	for i in s.papeis.size():
		s.papeis[i].ator = pessoas[0 if i == 0 else i + 3]
		s.papeis[i].cache = 0.01
	ok.call(Series.gravar_piloto(m, s) and m.vivo(a).get("palavra", "") == "cumpriu" and m.vivo(a).rel > 10 and not m.trajetos.prazos.has(a), "piloto com o papel prometido fortalece relação")
	m.semana = m.trajetos.prazos[c].ate
	Trajetoria.semana(m)
	ok.call(m.trajetos.prazos.has(c), "última semana do compromisso ainda vale")
	m.semana += 1
	Trajetoria.semana(m)
	ok.call(m.vivo(c).palavra == "quebrou" and m.vivo(c).rel < 0 and not m.trajetos.prazos.has(c), "promessa vencida é cobrada")
	ok.call(Trajetoria.responder(m, c, "desculpa") and m.vivo(c).rel < 0, "desculpa repara parte do dano")
	var rep := Trajetoria.reputacao(m, b)
	var pop := Trajetoria.popularidade(m, b)
	Trajetoria.publicado(m, b, "filme/77", "77", "A noite de estreia", 22, 98, 3, 1.0)
	var pico := Trajetoria.popularidade(m, b)
	ok.call(Trajetoria.reputacao(m, b) < rep and pico > pop, "sucesso de público com crítica ruim separa os indicadores")
	Trajetoria.publicado(m, b, "filme/77", "77", "A noite de estreia", 22, 98, 3, 1.0)
	ok.call(Trajetoria.popularidade(m, b) == pico, "sem duplicar estreia")
	m.semana += 52
	ok.call(Trajetoria.popularidade(m, b) < pico, "efeito de estreia perde força")
	var q := {"cerimonia": "sala", "nome": "Sala", "ano": 2013}
	var cat := {"cat": "atriz", "vence": "77", "pessoa": b, "indicados": [{"pessoa": b, "meu": false, "obra": "77", "titulo": "A noite de estreia"}, {"pessoa": a, "meu": true, "obra": "76", "titulo": "Linha de Porto"}]}
	for i in 2: Trajetoria.premio(m, q, cat)
	ok.call(m.vivo(b).juri.size() == 1 and m.vivo(b).juri[0].ganhou and not m.vivo(a).juri[0].ganhou and m.vivo(b).premios.size() == 1, "vencedor e indicação em separado, sem duplicar")
	m.novatos[b].nasc = m.ano() - 105
	m.compromisso(b, m.semana, m.semana + 1, "Rodagem", "77")
	Trajetoria.virar_ano(m)
	ok.call(not Trajetoria.morte(m, b), "preserva compromissos de filmagem")
	m.semana += 52
	Trajetoria.virar_ano(m)
	var fim := Trajetoria.morte(m, b)
	ok.call(fim == m.ano() and b in m.trajetos.memorial and not Elenco.ativo(m, b) and not Trajetoria.pode_conversar(m, b), "memorial sem nova contratação ou conversa")
	m.semana += 52
	ok.call(Elenco.idade(m, b) == fim - m.novatos[b].nasc and m.vivo(b).juri.size() == 1 and m.vivo(b).trajeto.size() == 2, "idade congelada e legado preservado")
	var ator := {"papel": 0, "ritmo": 0.31, "tipo": "dialogo", "estilo": "contida", "eixo": 1.0}
	var corte := {"dur": 5.0, "foco": 0, "legenda": "A carta chegou."}
	var gesto := Interpretacao.pose(ator, corte, 1.12, false)
	ok.call(gesto == Interpretacao.pose(ator, corte, 1.12, false) and gesto.gesto != Interpretacao.pose(ator, corte, 1.89, false).gesto, "gestos respondem ao relógio do filme")
	ok.call(Interpretacao.pose(ator, corte, 1.12, true) == Interpretacao.pose(ator, corte, 1.89, true), "movimento reduzido estabiliza pose")
