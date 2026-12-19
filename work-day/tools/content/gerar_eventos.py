#!/usr/bin/env python3
"""Gera data/eventos.json: o que acontece no escritório sem o chefe pedir.

Campos de um evento:
  id, titulo, texto, tipo (evento|romance|crise|bom|ruim), chance (por checagem, a cada 20 min de jogo),
  cooldown (dias), horario [de, até], condicao (fórmula sobre o escritório), papeis {a, b, ...: fórmula sobre
  cada funcionário; o maior valor positivo ganha o papel; em b valem amizade_ab, atracao_ab, atracao_ba},
  gera_projeto (oferece um projeto novo: {projeto}, {cliente}, {valor}, {prazo}),
  escolhas [{texto, requer, resultado, efeitos: [{alvo: a|b|todos, estado{}, dinheiro, estilo, reputacao,
  projeto, prazo, progresso, lembrar, salario, consequencia, relacao [a, b], amizade, atracao}]}].
Textos usam {a}, {b}, {a_nome}, {a_cargo}, {empresa}. Todo o elenco é adulto; romance é consentido e nunca explícito.
"""
import json, pathlib
from compilar_eventos_autorais import from_packs
OUT = pathlib.Path(__file__).resolve().parents[2] / "data" / "eventos.json"

def fx(alvo=None, **kw):
    d = dict(kw)
    if alvo: d["alvo"] = alvo
    return d

E = []
def ev(**kw): E.append(kw)

ev(id="cliente_novo", titulo="Cliente novo na linha", tipo="bom", chance=0.02, cooldown=1, horario=[9, 17], gera_projeto=True,
   condicao="projetos < 4",
   texto="{cliente} quer contratar {empresa} para {projeto}. Pagam {valor} e querem em {prazo}.",
   escolhas=[
     {"texto": "Aceitar", "resultado": "Contrato assinado. A equipe já sabe que vem mais trabalho.", "efeitos": [fx(projeto=1), fx("todos", estado={"estresse": 3})]},
     {"texto": "Aceitar e prometer em menos tempo", "resultado": "O cliente adorou. A equipe, nem tanto.", "efeitos": [fx(projeto=1), fx(prazo=-1), fx(reputacao=2), fx("todos", estado={"estresse": 7, "motivacao": -3})]},
     {"texto": "Recusar, a equipe está no limite", "resultado": "Você recusou. O pessoal percebeu e gostou.", "efeitos": [fx("todos", estado={"simpatia": 3, "estresse": -3}), fx(reputacao=-1), fx(estilo=2)]}])

ev(id="cliente_grita", titulo="Cliente furioso no telefone", tipo="crise", chance=0.015, cooldown=2, horario=[9.5, 17.5],
   papeis={"a": "0.4 + (1.0 - habilidade) * 0.5 + prazo * 0.4"},
   texto="Um cliente ligou gritando com {a} por causa de um erro na última entrega. {a} desligou tremendo e está olhando pra você.",
   escolhas=[
     {"texto": "Ligar pro cliente e assumir a culpa pela equipe", "resultado": "Você segurou o cliente. {a} não vai esquecer isso.", "efeitos": [fx("a", estado={"simpatia": 14, "respeito": 8, "humor": 6, "estresse": -10}), fx("todos", estado={"respeito": 2}), fx(estilo=3), fx(reputacao=-1)]},
     {"texto": "Mandar {a} resolver, é responsabilidade de quem errou", "resultado": "{a} resolveu sozinho(a), com a voz embargada.", "efeitos": [fx("a", estado={"estresse": 14, "medo": 6, "humor": -8}), fx(estilo=-1)]},
     {"texto": "Dar uma bronca em {a} na frente de todo mundo", "resultado": "O escritório inteiro ficou em silêncio.", "efeitos": [fx("a", estado={"humor": -22, "simpatia": -15, "medo": 14, "estresse": 12}), fx("todos", estado={"medo": 5, "simpatia": -3}), fx(estilo=-5)]}])

ev(id="aniversario", titulo="Aniversário no escritório", tipo="bom", chance=0.012, cooldown=4, horario=[14, 17],
   papeis={"a": "0.3 + t_sociabilidade"},
   texto="Hoje é aniversário de {a}. Alguém já espalhou que vai ter bolo na copa.",
   escolhas=[
     {"texto": "Pagar bolo e salgado para todo mundo (R$ 450)", "requer": "dinheiro > 1", "resultado": "Quinze minutos de festa na copa. O clima melhorou.", "efeitos": [fx(dinheiro=-450), fx("todos", estado={"humor": 8, "simpatia": 3, "social": -20}), fx("a", estado={"humor": 15, "simpatia": 10}), fx(estilo=2)]},
     {"texto": "Dar os parabéns pessoalmente", "resultado": "{a} sorriu de verdade.", "efeitos": [fx("a", estado={"humor": 8, "simpatia": 6})]},
     {"texto": "Nada de festa em horário de trabalho", "resultado": "O bolo ficou na geladeira e o clima esfriou.", "efeitos": [fx("todos", estado={"humor": -4, "simpatia": -3}), fx("a", estado={"humor": -10}), fx(estilo=-3)]}])

ev(id="pedido_aumento", titulo="Pedido de aumento", tipo="evento", chance=0.012, cooldown=3, horario=[10, 17],
   papeis={"a": "t_ambicao * 0.8 + (1.0 - satisfacao) * 0.6 + habilidade * 0.3 - 0.6"},
   texto="{a} pediu cinco minutos. Fechou a porta e disse que merece ganhar mais. Mostrou as entregas do último mês.",
   escolhas=[
     {"texto": "Dar 10% de aumento", "resultado": "{a} saiu da sala de outro jeito.", "efeitos": [fx("a", salario=0.10, estado={"satisfacao": 18, "motivacao": 15, "simpatia": 10, "humor": 10})]},
     {"texto": "Prometer para o mês que vem", "resultado": "{a} aceitou, mas vai cobrar.", "efeitos": [fx("a", estado={"satisfacao": 3, "motivacao": 2}, lembrar="Você prometeu um aumento para o mês que vem.")]},
     {"texto": "Negar e lembrar que tem fila lá fora", "resultado": "{a} engoliu seco e voltou pra mesa.", "efeitos": [fx("a", estado={"satisfacao": -18, "simpatia": -14, "medo": 8, "motivacao": -12}), fx(estilo=-3)]}])

ev(id="proposta_concorrente", titulo="A concorrência ligou", tipo="crise", chance=0.009, cooldown=4, horario=[9, 18],
   papeis={"a": "habilidade * 0.8 + (1.0 - satisfacao) * 0.5 + (1.0 - t_lealdade) * 0.4 - 0.7"},
   texto="Você ficou sabendo que {a} recebeu uma proposta de uma empresa concorrente, 30% a mais.",
   escolhas=[
     {"texto": "Cobrir a proposta", "resultado": "{a} fica. E agora sabe quanto vale.", "efeitos": [fx("a", salario=0.30, estado={"satisfacao": 15, "simpatia": 6, "respeito": -4})]},
     {"texto": "Chamar para conversar sobre o futuro dele(a) aqui", "resultado": "Uma conversa franca. {a} pediu uns dias para pensar.", "efeitos": [fx("a", estado={"simpatia": 8, "satisfacao": 6, "motivacao": 5})]},
     {"texto": "Deixar ir, ninguém é insubstituível", "resultado": "{a} aceitou a proposta.", "efeitos": [fx("a", consequencia="pede_demissao"), fx("todos", estado={"satisfacao": -3}), fx(estilo=-1)]}])

ev(id="paixao_colegas", titulo="Clima entre colegas", tipo="romance", chance=0.01, cooldown=3, horario=[11, 19],
   papeis={"a": "t_romantismo - 0.3", "b": "atracao_ab * 1.5 + atracao_ba - 0.3"},
   texto="Todo mundo já reparou: {a} e {b} almoçam juntos todo dia e riem de tudo o que o outro fala.",
   escolhas=[
     {"texto": "Deixar, a vida é deles", "resultado": "Você fingiu que não viu.", "efeitos": [fx(relacao=["a", "b"], amizade=8, atracao=10), fx("a", estado={"humor": 6}), fx("b", estado={"humor": 6})]},
     {"texto": "Lembrar a política de relacionamento no trabalho", "resultado": "Os dois ficaram vermelhos e passaram a almoçar separados.", "efeitos": [fx("a", estado={"simpatia": -6, "humor": -6}), fx("b", estado={"simpatia": -6, "humor": -6}), fx(relacao=["a", "b"], atracao=-8)]},
     {"texto": "Fazer piada na frente de todo mundo", "resultado": "Risada geral. {a} e {b} não acharam graça.", "efeitos": [fx("a", estado={"humor": -12, "simpatia": -10}), fx("b", estado={"humor": -12, "simpatia": -10}), fx("todos", estado={"humor": 2}), fx(estilo=-2)]}])

ev(id="briga", titulo="Discussão no meio do escritório", tipo="crise", chance=0.012, cooldown=2, horario=[9.5, 18],
   papeis={"a": "t_temperamento + estresse - 0.9", "b": "-amizade_ab * 1.5 + t_temperamento * 0.4 - 0.2"},
   texto="{a} e {b} começaram a discutir alto perto da impressora. Já tem gente filmando.",
   escolhas=[
     {"texto": "Separar os dois e conversar com cada um", "resultado": "Os ânimos esfriaram. Pelo menos por hoje.", "efeitos": [fx("a", estado={"estresse": -6, "simpatia": 4}), fx("b", estado={"estresse": -6, "simpatia": 4}), fx(relacao=["a", "b"], amizade=6), fx(estilo=2)]},
     {"texto": "Dar razão para {a}", "resultado": "{a} ganhou a briga. {b} ganhou um motivo.", "efeitos": [fx("a", estado={"simpatia": 8, "humor": 6}), fx("b", estado={"simpatia": -14, "humor": -10, "satisfacao": -8}), fx(relacao=["a", "b"], amizade=-15)]},
     {"texto": "Gritar mais alto que os dois", "resultado": "Silêncio absoluto. Ninguém mais olhou pra você até o fim do dia.", "efeitos": [fx("a", estado={"medo": 12, "simpatia": -8}), fx("b", estado={"medo": 12, "simpatia": -8}), fx("todos", estado={"medo": 6, "humor": -4}), fx(estilo=-5)]}])

ev(id="queda_internet", titulo="Caiu a internet", tipo="crise", chance=0.008, cooldown=5, horario=[9, 17],
   texto="A internet do andar caiu. O provedor fala em até quatro horas. A equipe está olhando para o celular.",
   escolhas=[
     {"texto": "Pagar técnico de emergência (R$ 2.500)", "requer": "dinheiro > 3", "resultado": "Voltou em quarenta minutos.", "efeitos": [fx(dinheiro=-2500)]},
     {"texto": "Mandar todo mundo trabalhar do celular, roteando", "resultado": "Funcionou mal e todo mundo se irritou.", "efeitos": [fx("todos", estado={"estresse": 8, "humor": -6}), fx(progresso=-10)]},
     {"texto": "Liberar a equipe pelo resto do dia", "resultado": "O escritório esvaziou em dez minutos, com sorrisos.", "efeitos": [fx("todos", estado={"humor": 14, "simpatia": 6, "estresse": -12}, consequencia="sai_cedo"), fx(estilo=4)]}])

ev(id="sexta_bar", titulo="Happy hour", tipo="bom", chance=0.02, cooldown=5, horario=[16.5, 18],
   condicao="media_humor > 0.4",
   texto="O pessoal está combinando um bar depois do expediente e perguntaram se você vai.",
   escolhas=[
     {"texto": "Ir e pagar a primeira rodada (R$ 600)", "requer": "dinheiro > 1", "resultado": "Você virou assunto bom no dia seguinte.", "efeitos": [fx(dinheiro=-600), fx("todos", estado={"simpatia": 7, "humor": 8, "social": -30, "energia": -8}), fx(estilo=3)]},
     {"texto": "Ir, mas cada um paga o seu", "resultado": "Foi divertido e ninguém achou ruim.", "efeitos": [fx("todos", estado={"simpatia": 4, "humor": 5, "social": -20})]},
     {"texto": "Recusar", "resultado": "Eles foram sem você. E falaram de você.", "efeitos": [fx("todos", estado={"simpatia": -2})]}])

ev(id="erro_grave", titulo="Erro grave numa entrega", tipo="crise", chance=0.01, cooldown=3, horario=[10, 17],
   papeis={"a": "(1.0 - t_disciplina) * 0.6 + (1.0 - energia) * 0.6 + estresse * 0.4 - 0.6"},
   texto="{a} mandou a versão errada para o cliente. Vai ter que refazer um pedaço do projeto.",
   escolhas=[
     {"texto": "Todo mundo erra. Corrigir e seguir", "resultado": "{a} ficou aliviado(a) e caprichou na correção.", "efeitos": [fx(progresso=-15), fx("a", estado={"simpatia": 10, "motivacao": 8, "estresse": -6}), fx(estilo=2)]},
     {"texto": "Descontar o prejuízo do salário de {a}", "resultado": "{a} saiu pra fumar e demorou a voltar.", "efeitos": [fx(progresso=-15), fx("a", salario=-0.05, estado={"satisfacao": -20, "simpatia": -18, "humor": -14}), fx(estilo=-4)]},
     {"texto": "Demitir {a}", "resultado": "A sala ficou em silêncio.", "efeitos": [fx(progresso=-15), fx("a", consequencia="demitir"), fx("todos", estado={"medo": 10, "humor": -6}), fx(estilo=-6)]}])

ev(id="cafe_acabou", titulo="Acabou o café", tipo="evento", chance=0.01, cooldown=4, horario=[8.5, 15],
   texto="A máquina de café quebrou e o pó acabou. Já tem gente falando em greve.",
   escolhas=[
     {"texto": "Comprar uma máquina nova e boa (R$ 3.800)", "requer": "dinheiro > 4", "resultado": "A máquina nova virou a celebridade do andar.", "efeitos": [fx(dinheiro=-3800), fx("todos", estado={"humor": 8, "satisfacao": 4, "energia": 6})]},
     {"texto": "Mandar alguém comprar pó na padaria", "resultado": "Café ralo, mas é café.", "efeitos": [fx(dinheiro=-60), fx("todos", estado={"humor": 1})]},
     {"texto": "Café não é obrigação da empresa", "resultado": "A tarde ficou longa.", "efeitos": [fx("todos", estado={"humor": -6, "energia": -8, "simpatia": -3}), fx(estilo=-2)]}])

ev(id="choro_banheiro", titulo="Alguém chorando", tipo="evento", chance=0.012, cooldown=2, horario=[9.5, 18],
   papeis={"a": "(1.0 - humor) + estresse - 1.0"},
   texto="Você ouviu {a} chorando no banheiro. Saiu com os olhos vermelhos e foi direto pra mesa.",
   escolhas=[
     {"texto": "Chamar para um café e perguntar o que houve", "resultado": "{a} desabafou. Você ouviu sem interromper.", "efeitos": [fx("a", estado={"humor": 14, "estresse": -14, "simpatia": 14}, consequencia="revela_capitulo"), fx(estilo=3)]},
     {"texto": "Dar o resto do dia de folga", "resultado": "{a} agradeceu baixinho e foi embora.", "efeitos": [fx("a", estado={"humor": 10, "estresse": -20, "simpatia": 10}, consequencia="sai_cedo"), fx(estilo=2)]},
     {"texto": "Fingir que não viu", "resultado": "Ninguém falou nada.", "efeitos": [fx("a", estado={"humor": -3})]}])

ev(id="flerte_comigo", titulo="Um bilhete na sua mesa", tipo="romance", chance=0.008, cooldown=5, horario=[10, 18],
   papeis={"a": "atracao * 1.6 + t_romantismo * 0.4 + simpatia * 0.4 - 1.2 - recusou * 2.0 - caso * 2.0"},
   texto="Tinha um bilhete na sua mesa: \"Se um dia você quiser tomar alguma coisa depois do trabalho...\". A letra é de {a}.",
   escolhas=[
     {"texto": "Aceitar o convite", "resultado": "Vocês saíram depois do expediente. Ninguém precisa saber. Por enquanto.", "efeitos": [fx("a", estado={"humor": 18, "simpatia": 14}, consequencia="encontro")]},
     {"texto": "Agradecer com gentileza e dizer que não", "resultado": "{a} ficou sem graça, mas agradeceu a delicadeza.", "efeitos": [fx("a", estado={"humor": -6, "simpatia": 4}, consequencia="recusa_flerte")]},
     {"texto": "Mostrar o bilhete para os outros e rir", "resultado": "{a} passou o resto do dia sem levantar a cabeça.", "efeitos": [fx("a", estado={"humor": -30, "simpatia": -35, "satisfacao": -20}, consequencia="recusa_flerte"), fx("todos", estado={"respeito": -6, "simpatia": -4}), fx(estilo=-8)]}])

ev(id="caso_descoberto", titulo="Alguém viu vocês", tipo="romance", chance=0.02, cooldown=4, horario=[9, 18],
   papeis={"a": "caso * (1.0 + encontros_placeholder)"},
   texto="Um colega viu você e {a} juntos fora do escritório. A notícia já está correndo pelos corredores.",
   escolhas=[
     {"texto": "Assumir o relacionamento", "resultado": "Você falou abertamente. Uns respeitaram, outros torceram o nariz.", "efeitos": [fx("todos", estado={"respeito": -4}), fx("a", estado={"humor": 10, "simpatia": 10})]},
     {"texto": "Negar tudo", "resultado": "Ninguém acreditou, e {a} não gostou de ser negado(a).", "efeitos": [fx("todos", estado={"respeito": -6}), fx("a", estado={"humor": -14, "simpatia": -12})]},
     {"texto": "Terminar com {a} na hora", "resultado": "{a} saiu do escritório sem dizer nada.", "efeitos": [fx("a", consequencia="fim_caso", estado={"humor": -30, "simpatia": -25}), fx("todos", estado={"respeito": -3})]}])

ev(id="flagra_sinuca", titulo="Fila na sinuca", tipo="evento", chance=0.012, cooldown=2, horario=[10, 17],
   condicao="expediente > 0.5 and atrasados > 0",
   papeis={"a": "(1.0 - t_disciplina) + (1.0 - motivacao) - 1.0"},
   texto="Com projeto atrasado, {a} está há quarenta minutos na sala de descanso. Os outros estão de olho em como você vai reagir.",
   escolhas=[
     {"texto": "Chamar {a} de lado e pedir foco", "resultado": "{a} pediu desculpa e voltou pra mesa.", "efeitos": [fx("a", estado={"motivacao": 6, "respeito": 6, "simpatia": -2}, consequencia="acelera")]},
     {"texto": "Dar um esporro na frente de todo mundo", "resultado": "Recado dado para o andar inteiro.", "efeitos": [fx("a", estado={"humor": -16, "simpatia": -14, "medo": 12}, consequencia="acelera"), fx("todos", estado={"medo": 6}), fx(estilo=-4)]},
     {"texto": "Deixar. Ninguém rende cansado", "resultado": "{a} voltou meia hora depois, mais leve.", "efeitos": [fx("a", estado={"humor": 6, "energia": 10}), fx("todos", estado={"respeito": -2})]}])

ev(id="vazamento", titulo="Fofoca no grupo", tipo="evento", chance=0.01, cooldown=3, horario=[9, 18],
   papeis={"a": "t_sociabilidade + (1.0 - t_lealdade) - 1.0"},
   texto="{a} encaminhou sem querer pra você um print do grupo de mensagens da equipe. Tem coisa ali sobre você e sobre os outros.",
   escolhas=[
     {"texto": "Ler tudo", "resultado": "Você agora sabe de umas coisas.", "efeitos": [fx("a", consequencia="revela_fofoca"), fx("todos", consequencia="segredo")]},
     {"texto": "Apagar sem ler e avisar {a}", "resultado": "{a} ficou aliviado(a) e grato(a).", "efeitos": [fx("a", estado={"simpatia": 12, "respeito": 8}), fx(estilo=2)]}])

ev(id="sindicato", titulo="Conversa sobre sindicato", tipo="crise", chance=0.02, cooldown=6, horario=[10, 17],
   condicao="media_satisfacao < 0.38 or estilo < -0.35",
   papeis={"a": "t_etica + t_sociabilidade + (1.0 - satisfacao) - 1.4"},
   texto="{a} está organizando os colegas para levar reclamações ao sindicato: hora extra sem pagar, gritaria, pressão.",
   escolhas=[
     {"texto": "Abrir uma conversa com todo mundo", "resultado": "Uma hora de reunião difícil. Saiu uma lista de mudanças.", "efeitos": [fx("todos", estado={"satisfacao": 8, "simpatia": 6, "estresse": -6}), fx(progresso=-8), fx(estilo=6)]},
     {"texto": "Pagar as horas extras atrasadas (R$ 9.000)", "requer": "dinheiro > 10", "resultado": "Ninguém mais falou em sindicato esta semana.", "efeitos": [fx(dinheiro=-9000), fx("todos", estado={"satisfacao": 10, "respeito": 4})]},
     {"texto": "Demitir {a} para servir de exemplo", "resultado": "Funcionou. Por medo.", "efeitos": [fx("a", consequencia="demitir"), fx("todos", estado={"medo": 18, "satisfacao": -10, "simpatia": -10}), fx(estilo=-10), fx(reputacao=-4)]}])

ev(id="visita_cliente", titulo="Cliente visitando o escritório", tipo="evento", chance=0.01, cooldown=4, horario=[10, 16],
   texto="O diretor de um cliente grande avisou que passa aqui em uma hora para ver como está o projeto.",
   escolhas=[
     {"texto": "Arrumar o escritório e ensaiar a apresentação", "resultado": "Ele saiu impressionado.", "efeitos": [fx(reputacao=4), fx("todos", estado={"estresse": 6}), fx(progresso=-5)]},
     {"texto": "Receber do jeito que está", "resultado": "Foi honesto. O cliente achou o lugar movimentado.", "efeitos": [fx(reputacao=1)]},
     {"texto": "Pedir que alguém da equipe apresente no seu lugar", "resultado": "Uma boa chance para quem apresentou.", "efeitos": [fx("todos", estado={"motivacao": 3}), fx(reputacao=1)]}])

ev(id="saude_parente", titulo="Emergência de família", tipo="evento", chance=0.008, cooldown=4, horario=[9, 17],
   papeis={"a": "0.3 + t_empatia * 0.3"},
   texto="{a} recebeu uma ligação do hospital. Um parente passou mal. Está pegando a bolsa com as mãos tremendo.",
   escolhas=[
     {"texto": "Mandar ir agora, sem desconto", "resultado": "{a} saiu correndo e agradeceu do elevador.", "efeitos": [fx("a", estado={"simpatia": 18, "lealdade_placeholder": 0}, consequencia="sai_cedo", lembrar="Você liberou sem desconto quando a família precisou."), fx("todos", estado={"simpatia": 3}), fx(estilo=4)]},
     {"texto": "Liberar, mas descontar as horas", "resultado": "{a} foi. A conta veio depois.", "efeitos": [fx("a", estado={"simpatia": -6, "satisfacao": -6}, consequencia="sai_cedo")]},
     {"texto": "Pedir para terminar a tarefa antes", "resultado": "{a} ficou mais quarenta minutos, chorando na frente do computador.", "efeitos": [fx("a", estado={"simpatia": -30, "humor": -25, "satisfacao": -22}), fx("todos", estado={"simpatia": -6, "medo": 4}), fx(estilo=-8)]}])

ev(id="ideia_genial", titulo="Ideia que pode virar ouro", tipo="bom", chance=0.01, cooldown=3, horario=[9.5, 17],
   papeis={"a": "habilidade + motivacao + t_ambicao * 0.3 - 1.2"},
   texto="{a} apareceu com uma ideia que pode cortar dias do projeto atual. Quer apresentar para a equipe.",
   escolhas=[
     {"texto": "Apostar na ideia e dar o crédito a {a}", "resultado": "Funcionou. O projeto andou e {a} ganhou moral.", "efeitos": [fx(progresso=30), fx("a", estado={"motivacao": 18, "simpatia": 12, "satisfacao": 10})]},
     {"texto": "Apresentar a ideia como sua para o cliente", "resultado": "O cliente amou você. {a} ficou sabendo.", "efeitos": [fx(progresso=30), fx(reputacao=3), fx("a", estado={"simpatia": -25, "motivacao": -18, "satisfacao": -15}), fx(estilo=-5)]},
     {"texto": "Agora não, sigam o plano", "resultado": "{a} guardou a ideia na gaveta.", "efeitos": [fx("a", estado={"motivacao": -10})]}])

ev(id="ressaca_coletiva", titulo="Ressaca coletiva", tipo="evento", chance=0.03, cooldown=5, horario=[8.5, 10.5],
   condicao="dia > 1",
   papeis={"a": "t_excessos - 0.5"},
   texto="Metade do escritório chegou com óculos escuros. Parece que o bar de ontem rendeu, e {a} foi quem saiu por último.",
   escolhas=[
     {"texto": "Rir e pedir um café reforçado pra todo mundo", "resultado": "A manhã foi lenta, mas leve.", "efeitos": [fx(dinheiro=-120), fx("todos", estado={"humor": 5, "energia": 6})]},
     {"texto": "Avisar que hoje ninguém sai antes de entregar", "resultado": "Ninguém reclamou em voz alta.", "efeitos": [fx("todos", estado={"humor": -6, "estresse": 6}, consequencia="hora_extra")]}])

ev(id="assedio_colega", titulo="Denúncia de assédio entre colegas", tipo="crise", chance=0.008, cooldown=6, horario=[9.5, 17],
   papeis={"a": "(1.0 - humor) * 0.5 + t_etica * 0.4 - 0.2", "b": "(1.0 - t_etica) * 0.8 + t_romantismo * 0.5 + atracao_ba * 0.6 - 0.9"},
   texto="{a} veio até você, nervoso(a), dizer que {b} faz comentários e insiste em convites mesmo depois de ouvir não.",
   escolhas=[
     {"texto": "Levar ao RH e afastar {b} durante a apuração", "resultado": "A apuração começou. {a} se sentiu protegido(a).", "efeitos": [fx("a", estado={"simpatia": 18, "respeito": 12, "medo": -10}), fx("b", estado={"humor": -20, "simpatia": -15}, consequencia="sai_cedo"), fx("todos", estado={"respeito": 4}), fx(estilo=4)]},
     {"texto": "Demitir {b} na hora", "resultado": "{b} saiu escoltado(a) pela recepção.", "efeitos": [fx("b", consequencia="demitir"), fx("a", estado={"simpatia": 12}), fx("todos", estado={"medo": 4, "respeito": 3})]},
     {"texto": "Dizer que é exagero e pedir discrição", "resultado": "{a} saiu da sala em silêncio. Isso não vai acabar aqui.", "efeitos": [fx("a", estado={"simpatia": -30, "satisfacao": -25, "humor": -20}, consequencia="queixa_rh"), fx(estilo=-6)]}])

ev(id="fiscalizacao", titulo="Fiscal do trabalho", tipo="crise", chance=0.02, cooldown=10, horario=[10, 16],
   condicao="estilo < -0.4",
   texto="Uma denúncia anônima trouxe um fiscal do Ministério do Trabalho. Ele quer ver ponto, hora extra e conversar com a equipe.",
   escolhas=[
     {"texto": "Abrir tudo e colaborar", "resultado": "Saiu uma multa e uma lista de correções.", "efeitos": [fx(dinheiro=-18000), fx("todos", estado={"satisfacao": 6, "respeito": 3}), fx(reputacao=-2)]},
     {"texto": "Pedir para a equipe dizer que está tudo bem", "resultado": "Nem todo mundo topou. A multa veio maior.", "efeitos": [fx(dinheiro=-42000), fx("todos", estado={"simpatia": -10, "medo": 6}), fx(reputacao=-6), fx(estilo=-4)]}])

ev(id="premio", titulo="Indicação a prêmio do setor", tipo="bom", chance=0.01, cooldown=8, horario=[10, 17],
   condicao="reputacao > 0.6",
   texto="{empresa} foi indicada a um prêmio do setor pelo trabalho do último trimestre. A cerimônia é semana que vem.",
   escolhas=[
     {"texto": "Levar a equipe toda na cerimônia (R$ 8.000)", "requer": "dinheiro > 9", "resultado": "Noite inesquecível. A equipe se sentiu parte daquilo.", "efeitos": [fx(dinheiro=-8000), fx(reputacao=6), fx("todos", estado={"satisfacao": 12, "simpatia": 8, "humor": 10}), fx(estilo=5)]},
     {"texto": "Ir sozinho(a) representar a empresa", "resultado": "Você subiu no palco. A equipe viu pelo Instagram.", "efeitos": [fx(reputacao=5), fx("todos", estado={"simpatia": -4})]}])

for e in E:
    if "papeis" in e:
        for k, v in e["papeis"].items():
            e["papeis"][k] = v.replace("encontros_placeholder", "0.0")
    for ch in e.get("escolhas", []):
        for f in ch.get("efeitos", []):
            if "estado" in f:
                f["estado"].pop("lealdade_placeholder", None)
extras = from_packs()
if set(e["id"] for e in E) & set(e["id"] for e in extras):
    raise ValueError("ID autoral colide com evento original")
E.extend(extras)
OUT.write_text(json.dumps(E, ensure_ascii=False, indent=1), encoding="utf-8")
print(len(E), "eventos")
