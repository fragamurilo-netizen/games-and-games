class_name Manual
extends RefCounted
## Como jogar: o manual ilustrado. Abre no menu, na pausa e pelo guia da semana, com ou sem partida.
## Cada capítulo é uma pintura, uma frase que resume e poucos pontos. O dos lugares sai da lista do próprio jogo.

## [nome, ícone, pintura, resumo, pontos]. Um ponto é [título, texto].
const CAPITULOS := [
	["O caminho de um filme", "claquete", "primeiro", "Todo filme passa pelas mesmas oito paradas. Aprendeu uma vez, vale para sempre.", [
		["1. Roteiro", "Compre um texto pronto, encomende ou sorteie uma ideia, na Casa dos roteiros. A leitura da casa diz o que o texto vale."],
		["2. Equipe e elenco", "Direção, fotografia, música, montagem e os papéis. Cada pessoa tem cachê, agenda e gosto próprio."],
		["3. Sinal verde", "Com todos contratados e a verba definida, o filme sai do papel. Dali em diante o dinheiro sai toda semana."],
		["4. Filmagem", "Pré-produção, filmagem e pós. Quando algo sai do plano, o tempo para e a decisão é sua."],
		["5. Montagem", "Ritmo, duração e final. A sessão-teste mostra como a plateia reage antes de o filme ir para a rua."],
		["6. Capa e trailer", "A capa e o trailer criam a procura. Sem eles, até filme bom estreia para sala vazia."],
		["7. Estreia", "Escolha a data, o tamanho do circuito e a campanha. A previsão muda a cada escolha."],
		["8. Depois das salas", "Reprise, televisão, vídeo, streaming: as janelas de cada época continuam pagando por anos."]]],
	["O relógio", "relogio", "e_visao", "O tempo só anda quando você manda. Nada acontece pelas suas costas.", [
		["Parado por padrão", "Dentro dos lugares você mexe em tudo com o relógio parado. Ele só corre no lote."],
		["Soltar e pausar", "Espaço solta e pausa. As teclas 1, 2 e 3 escolhem a velocidade."],
		["Avançar", "Corre até acontecer algo que peça você: uma decisão, uma estreia, uma mudança de fase."],
		["Decisões", "Imprevisto no set, proposta de canal, noite de estreia: o tempo para e espera a sua resposta. Dá para espiar o estúdio antes de responder."],
		["Voltar no tempo", "Ctrl+Z desfaz a última semana. O jogo também guarda cópias de começo de trimestre."]]],
	["O dinheiro", "dinheiro", "banco", "O caixa paga a estrutura toda semana e os filmes enquanto são feitos. A renda volta devagar.", [
		["Caixa e estrutura", "Aluguel, folha e setores saem toda semana, com filme ou sem. O Escritório mostra a conta."],
		["Verba do filme", "A história pede um tamanho de verba. Verba de menos derruba a nota; verba demais não se paga."],
		["A fatia das salas", "Da bilheteria, uma parte fica com os cinemas. O que volta para a casa depende do país e da época."],
		["Vermelho", "Caixa negativo por semanas seguidas faz o banco fechar a casa. Empréstimo resolve na hora e custa juros."],
		["Prestígio", "Crítica boa, prêmios e metas cumpridas sobem o prestígio. Ele abre elenco, crédito e festival."]]],
	["A gente", "pessoas", "agencia", "Cinema é feito por pessoas com agenda, preço e vontade própria.", [
		["Elenco e equipe", "Procure artistas do mundo todo, de verdade e inventados. O talento aparece com margem de erro até você trabalhar com a pessoa."],
		["Casa de talentos", "Olheiros viajam e mandam relatórios. Teste de câmera tira a dúvida, e o contrato de revelação segura quem é bom antes da fama."],
		["Estrelato", "Quem nasce anônimo pode virar lenda. A fama sobe a cada estreia e muda o cachê e a bilheteria."],
		["Diretoria", "Executivos decidem sem você dentro do limite que você der. Ideias viram projeto na reunião."],
		["Bastidores", "Romances, brigas e segredos mexem com o set. Ali só circulam personagens inventados."]]],
	["Lançar", "bilhete", "multidao", "Filme pronto ainda não é filme visto. O lançamento decide metade do resultado.", [
		["A data", "Cada semana do ano tem um público diferente. Olhe quem mais estreia junto antes de marcar."],
		["Circuito e campanha", "Circuito grande precisa de campanha grande. Cada canal de divulgação funciona melhor para certos gêneros."],
		["Festivais", "Os grandes querem ser a primeira exibição: inscreva antes de estrear. Seleção e aplauso viram procura e contratos."],
		["Prêmios", "As cerimônias têm data fixa. Campanha de prêmio custa caro e muda a carreira de quem ganha."],
		["Séries", "Piloto, canal, temporada e renovação. A audiência responde capítulo a capítulo."]]],
	["A Lia", "comentario", "time", "Sua produtora sabe o que está esperando por você e faz por você o que for entregue a ela.", [
		["Próximo passo", "No lote, o balão da Lia diz o que mais pesa agora e leva você até lá."],
		["Resolver", "Muitas tarefas têm um botão que a Lia executa na hora, mostrando antes quanto custa."],
		["Entregar áreas", "Histórias, equipe, sinal verde, arte, estreia, decisões, talentos e festivais: entregue o que quiser e fique com o resto."],
		["Um filme inteiro", "Em Meus filmes, a Lia pode tocar um filme do começo ao fim enquanto você cuida de outro."],
		["Pedir por escrito", "Abra a Lia com a tecla L e escreva o que quer: marcar a estreia, achar um roteiro, cuidar do caixa."]]]]

const TECLAS := [["Espaço", "Soltar e pausar o tempo"], ["1, 2, 3", "Velocidade"], ["4", "Avançar até acontecer algo"], ["5", "Agenda: pular até uma data"], ["L", "Abrir a Lia"], ["M", "Central: todos os lugares"],
	["T", "Contratar todo mundo do filme em preparação"], ["Ctrl+K", "Procurar pessoa, filme, lugar ou comando"], ["Ctrl+S", "Salvar"], ["Ctrl+Z", "Desfazer a última semana"], ["F1", "Guia da semana"], ["F2", "Cinemateca"], ["F3", "Camarim"], ["F11", "Tela cheia"], ["Esc", "Voltar; no lote, abre a pausa"]]
const TOQUES := [["Avançar", "O botão do meio solta o tempo. Com ele correndo, pausa."], ["Início", "Dentro de um lugar, o botão do meio volta para o começo."], ["Barra de baixo", "As cinco etapas do estúdio e Tudo, com todos os lugares."], ["Voltar", "O Voltar do aparelho fecha o que estiver por cima e depois a tela."], ["Engrenagem", "No começo, abre a pausa: salvar, opções e sair."]]


static func abrir(j, cap := 0) -> void:
	if j.m: j.define_veloc(0)
	var n := CAPITULOS.size()
	var nomes := CAPITULOS.map(func(c): return c[0]) + ["Os lugares", "Toques" if Ui.cel else "Teclas"]
	var icones := CAPITULOS.map(func(c): return c[1]) + ["grade", "teclado"]
	cap = clampi(cap, 0, nomes.size() - 1)
	var corpo: Control
	if cap < n: corpo = _capitulo(CAPITULOS[cap])
	elif cap == n: corpo = _lugares(j)
	else: corpo = _teclas()
	corpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cab := Ui.coluna([Ui.sobretitulo("Como jogar", Ui.AMARELO, 13), Ui.tit(nomes[cap], 40 if not Ui.cel else 28)], -3)
	if Ui.cel:
		var itens := []
		for i in nomes.size(): itens.append([i, nomes[i]])
		j.janela(Ui.coluna([cab, Ui.guias(itens, cap, func(v): abrir(j, int(v))), corpo, Ui.bot("Fechar", j._fecha_camada)], 10), 0, true)
		return
	var rola := Ui.rola(corpo)
	rola.custom_minimum_size = Vector2(0 if Ui.cel else 720, 470 if not Ui.cel else 0)
	rola.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rola.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lista := Ui.coluna([], 3)
	for i in nomes.size():
		var linha := Ui.linha([Icone.no(icones[i], 19, Ui.AMARELO if i == cap else Ui.CINZA), Ui.rot(nomes[i], 16, Ui.TINTA if i == cap else Ui.CINZA, i == cap)], 10)
		lista.add_child(Ui.clicavel(linha, func(): abrir(j, i), i == cap, 9))
	lista.custom_minimum_size.x = 232
	lista.add_child(Ui.enche(Ui.espaco()))
	if Campanha.herancas().size() < Campanha.latas().size(): lista.add_child(Ui.rot("Prefere aprender jogando? A campanha Sete Latas ensina um pedaço por vez.", 13, Ui.CINZA, false, true))
	var pe := Ui.linha([Ui.bot("‹  Anterior", func(): abrir(j, cap - 1)), Ui.bot("Próximo  ›", func(): abrir(j, cap + 1), cap < nomes.size() - 1), Ui.espaco(), Ui.bot("Fechar", j._fecha_camada)], 10)
	pe.get_child(0).disabled = cap == 0
	pe.get_child(1).disabled = cap == nomes.size() - 1
	j.janela(Ui.linha([lista, Ui.cresce(Ui.coluna([cab, rola, pe], 10))], 24), 1040, true)


static func _capitulo(c: Array) -> Control:
	var arte := Gravura.nova(c[2], 150 if Ui.cel else 190, 5)
	var col := Ui.coluna([arte, Ui.rot(c[3], 18 if not Ui.cel else 16, Ui.TINTA, true, true)], 10)
	var g := Ui.grade(1 if Ui.cel else 2, [], 12)
	g.add_theme_constant_override("v_separation", 10)
	for p in c[4]:
		var b := Ui.coluna([Ui.rot(p[0], 16, Ui.sobre_painel(Ui.AMARELO), true), Ui.rot(p[1], 15, Ui.TINTA, false, true)], 1)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	col.add_child(g)
	return col


## Os cinco grupos do menu e o que mora em cada um.
static func _lugares(j) -> Control:
	var col := Ui.coluna([Ui.rot("O estúdio tem cinco etapas. No computador, cada uma é um carretel do menu do lado; no celular, uma aba da barra de baixo.", 16, Ui.TINTA, true, true)], 12)
	for i in j.GRUPOS.size():
		var g: Array = j.GRUPOS[i]
		var cor: Color = Carreteis.ETAPAS[i][2]
		var itens := Ui.grade(1 if Ui.cel else 2, [], 14)
		itens.add_theme_constant_override("v_separation", 6)
		for k in g[1]:
			var b := Ui.linha([Icone.no(j.LUGARES[k][4], 18, Ui.sobre_painel(cor)), Ui.coluna([Ui.rot(j.CURTOS[k][0], 15, Ui.TINTA, true), Ui.rot(j.CURTOS[k][1], 13, Ui.CINZA, false, true)], 0)], 9)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			itens.add_child(b)
		col.add_child(Ui.coluna([Ui.sobretitulo(g[0], Ui.sobre_painel(cor), 13), itens], 5))
	return col


static func _teclas() -> Control:
	var g := Ui.grade(2, [], 16)
	g.add_theme_constant_override("v_separation", 8)
	for t in (TOQUES if Ui.cel else TECLAS):
		g.add_child(Ui.etiqueta(t[0], Ui.PAINEL2, Ui.TINTA, 14) if not Ui.cel else Ui.rot(t[0], 15, Ui.sobre_painel(Ui.AMARELO), true))
		var r := Ui.rot(t[1], 15, Ui.TINTA, false, true)
		g.add_child(r)
	return Ui.coluna([Ui.rot("Tudo o que o teclado faz, também dá para fazer com o ponteiro." if not Ui.cel else "O jogo inteiro cabe no polegar.", 16, Ui.TINTA, true, true), g], 12)
