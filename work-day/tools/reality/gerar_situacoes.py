#!/usr/bin/env python3
"""Gera data/reality/situacoes.json: cenas curtas da casa, com elenco, falas e desvios (ver scripts/reality/sim/situations.gd).

Passo: d = minutos de jogo depois do anterior; q = papel; ao = para quem; fala = opções; pose, dur; perto = chega a essa distância;
lugar = {"vai": [marcas], "sala": letra}; par = contato entre os dois; junta = chama gente; reage = reação de quem viu (sorteio);
emo/emoao/rel/relao = o que fica; mundo = o que muda na casa; se = desvio {q, base, tr, rel} com sim/nao; fim = manchete.
Nas falas, [o|a] segue quem fala, <o|a> segue a outra pessoa e {papel} vira o apelido.
"""
import json, os

CENAS = []


def cena(id, nome, peso, tom, forca, papeis, passos, **k):
    CENAS.append(dict(id=id, nome=nome, peso=peso, tom=tom, forca=forca, papeis=papeis, passos=passos if isinstance(passos, dict) else {"ini": passos}, **k))


def p(d, q="", *fala, **k):
    o = {"d": d}
    if q:
        o["q"] = q
    if fala:
        o["fala"] = list(fala)
    o.update(k)
    return o


def se(q, base, sim, nao, tr=None, rel=None, espera=0.6, **k):
    c = {"q": q, "base": base}
    if tr: c["tr"] = tr
    if rel: c["rel"] = rel
    return dict(d=k.pop("d", 0.4), se=c, sim=sim, nao=nao, espera=espera, **k)


def fim(d, *txt, **k):
    f = {"txt": list(txt)}
    f.update({x: k.pop(x) for x in ("tom", "forca") if x in k})
    return dict(d=d, fim=f, **k)


RISO = ["riso", "riso", "riso_preso", "palmas", "nega"]
SUSTO = ["susto", "susto", "boca_aberta", "recua"]
TORTO = ["revira_olhos", "nega", "suspira", "bufa", "desvia"]
CHOQUE = ["boca_aberta", "espanto", "testa", "riso_preso", "olhos_molhados"]
DOCE = ["sorriso", "mao_peito", "palmas", "olhos_molhados"]

# ------------------------------------------------------------------ sustos e imprevistos

cena("barata", "Barata!", 1.0, "engracado", 0.42,
     {"a": {"tr": {"sensibilidade": 1.0, "autoconfianca": -0.8, "risco": -0.6}}, "b": {"tr": {"risco": 1.0, "autoconfianca": 0.7, "evita_conflito": -0.3}, "jogador": 0}},
     {"ini": [
         p(0, "a", "BARATA! BARATA!", "Gente, tem uma barata aqui! Uma barata!", "Ai, meu Deus, é uma barata voadora!", alto=1, pose="gritar", dur=1.5, susto=1, emo={"medo": 0.35}),
         p(0.7, "todos", reage=SUSTO),
         p(0.8, "a", "Tira, tira, tira!", "Ela tá olhando pra mim!", "Eu não vou descer daqui enquanto isso não morrer!", pose="pular", dur=2.4, alto=1),
         p(0.9, "b", "Onde? Cadê ela?", "Calma. Deixa comigo.", "Me dá esse chinelo aqui.", ao="a", perto=1.3),
         p(1.6, "b", pose="agachado", dur=2.2),
         se("b", 0.55, "mata", "foge", tr={"risco": 0.6, "autoconfianca": 0.4}, espera=1.8)],
      "mata": [
          p(0, "b", "Pronto. Morreu.", "Já era.", "Foi. Pode respirar.", pose="chutar", dur=1.0, efeito="tapinha", ao="a"),
          p(1.0, "a", "Tira isso de perto de mim!", "Você é meu herói, sabia?", "Eu te devo a minha vida.", ao="b", rel={"afinidade": 0.05, "respeito": 0.03}, emo={"alivio": 0.3}),
          p(0.8, "todos", reage=["palmas", "riso", "sorriso"]),
          fim(1.0, "{a} subiu o tom por causa de uma barata, e {b} resolveu no chinelo", "Barata na casa: {a} gritou, {b} matou")],
      "foge": [
          p(0, "b", "Ih... sumiu.", "Ela entrou ali embaixo. Perdi.", "Gente, ela voou. Eu não sei onde tá.", ao="a", pose="em_pe"),
          p(1.0, "a", "Como assim, SUMIU?", "Então ninguém dorme hoje!", "Eu não fico nesse cômodo. Não fico.", ao="b", alto=1, pose="tapar_ouvidos", dur=1.6, emo={"ansiedade": 0.2}),
          p(1.0, "todos", reage=["boca_aberta", "riso_preso", "recua", "testa"]),
          fim(1.4, "A barata sumiu, e {a} se recusa a voltar para o cômodo", "{b} deixou a barata escapar e a casa ficou em alerta"),
          p(0.4, "a", sai=1)]}, salas="SKABJ", cada=16, se=["calmo"])

cena("apagao", "Apagão", 0.8, "neutro", 0.6,
     {"a": {"tr": {"extroversao": 0.8, "nec_atencao": 0.6}}, "b": {"tr": {"sensibilidade": 0.9, "autoconfianca": -0.6}}, "c": {"tr": {"humor": 0.9}, "opcional": 1, "longe": 1}},
     {"ini": [
         p(0, mundo=["apagao:13"], efeito="clique", susto=1),
         p(0.5, "a", "ÊÊÊÊ! Acabou a luz!", "Opa! Quem apagou?", "Gente? GENTE? Tá tudo escuro!", alto=1, pose="gritar", dur=1.4),
         p(0.6, "todos", reage=SUSTO, emo={"medo": 0.05, "entusiasmo": 0.12}),
         p(0.9, "b", "Quem tá aí? Quem encostou em mim?", "Eu não gosto disso. Não gosto.", "Alguém segura a minha mão, por favor?", emo={"medo": 0.3}, pose="roer_unha", dur=2),
         p(1.4, "a", "Vem todo mundo pra cá, senta aqui!", "Todo mundo junto, ninguém se perde!", alto=1, junta=7, pose_junta="chao", fica=8.0, pose="chao", dur=9),
         p(2.2, "c", "Dizem que nessa casa morava uma senhora que nunca saiu...", "Vocês ouviram esse barulho? Não? Só eu?", "A última pessoa que ficou no escuro aqui foi eliminada, viu?", tom="engracado", reage=None),
         p(1.6, "b", "Para com isso, {c}! É sério!", "Não tem graça nenhuma!", "Eu vou embora. Eu vou embora agora.", alto=1),
         p(1.2, "todos", reage=RISO),
         p(2.6, "a", "Tá... mas até que é gostoso, né? Todo mundo aqui.", "Faz tempo que a gente não ficava assim, junto.", "Olha só, sem luz não tem jogo. Só gente."),
         p(2.2, mundo=["luz_volta"], efeito="clique"),
         p(0.4, "todos", "ÊÊÊÊÊ!", reage=["palmas", "riso", "sorriso"], alto=1, emo={"felicidade": 0.12, "alivio": 0.12}, efeito="aplauso"),
         p(0.7, "b", "Graças a Deus!", "Nunca mais apaguem isso."),
         fim(1.0, "A luz caiu, e a casa inteira se juntou no escuro", "Apagão: medo, piada e todo mundo no chão da sala")]},
     salas="SKJE", cada=22, dia=3, gente=7, se=["noite", "calmo"], hora=[19.5, 25])

cena("queimou", "Queimou a comida", 1.2, "irritante", 0.38,
     {"a": {"est": "cozinhando"}, "b": {"tr": {"paciencia": -0.6, "leitura_social": 0.5}, "longe": 1}, "c": {"tr": {"humor": 1.0}, "longe": 1, "opcional": 1}},
     {"ini": [
         p(0, mundo=["fumaca:11"]),
         p(2.0, "b", "Que cheiro é esse?", "Tá queimando alguma coisa!", "Gente, tem fumaça na cozinha!", alto=1, ao="a"),
         p(0.7, "a", "Ai! O arroz!", "Não, não, não, não!", "Meu Deus, eu esqueci a panela!", alto=1, pose="tossir", dur=2.4, emo={"vergonha": 0.25, "estresse": 0.15}, efeito="panela"),
         p(1.3, "todos", reage=["testa", "recua", "boca_aberta", "riso_preso"]),
         p(0.8, "c", "Hoje o cardápio é carvão?", "Chama os bombeiros e o garçom.", "Tá no ponto: ponto de interrogação.", ao="a", perto=2.0, tom="engracado"),
         se("a", 0.5, "ri", "explode", tr={"humor": 0.8, "paciencia": 0.6, "orgulho": -0.4})],
      "ri": [
          p(0, "a", "Pode rir. Eu também riria.", "Quem quiser reclamar, a frigideira tá ali.", "É defumado. Vocês não entendem de cozinha.", pose="rir", dur=2.2),
          p(1.0, "todos", reage=RISO),
          fim(1.2, "{a} queimou a comida e riu junto com todo mundo", "Fumaça na cozinha: {a} transformou o jantar em carvão")],
      "explode": [
          p(0, "a", "Se tá achando ruim, vem você cozinhar pra vinte!", "Eu cozinho todo dia e é isso que eu escuto?", "Ninguém ajuda, mas todo mundo tem opinião.", alto=1, pose="discutir", dur=2.4, ao="b", emo={"raiva": 0.3}, rel={"ressentimento": 0.05}),
          p(1.0, "b", "Calma, ninguém falou nada demais.", "Era só ficar de olho na panela.", "Tá bom, tá bom. Desculpa.", ao="a", pose="ouvir", relao={"ressentimento": 0.03}),
          p(0.8, "todos", reage=TORTO),
          fim(1.0, "{a} queimou o jantar e estourou com quem reclamou", "A panela queimou, e {a} também", tom="agressivo")]}, cada=6, gente=5)

cena("agua_fria", "Banho gelado", 1.0, "engracado", 0.2,
     {"a": {"est": "banho", "tr": {"extroversao": 0.4}}, "b": {"tr": {"humor": 0.9}, "longe": 1}},
     [p(0, "a", "AI! Tá GELADA!", "Acabou a água quente! Quem gastou tudo?", "Não! Agora não! Eu tô cheio de shampoo!", alto=1, fala_so=1, efeito="", susto=0),
      p(1.4, "b", "Canta que esquenta!", "Banho frio faz bem pra pele!", "Quem mandou demorar?", alto=1),
      p(1.4, "a", "Vai rindo! Amanhã é você!", "Eu vou lembrar disso, hein!", "Alguém liga essa água, pelo amor de Deus!", alto=1, fala_so=1),
      fim(0.8, "Acabou a água quente no meio do banho de {a}", "{a} gritou no chuveiro gelado, e {b} achou ótimo")], cada=5)

cena("canta_banho", "Show no chuveiro", 0.9, "engracado", 0.18,
     {"a": {"est": "banho", "tr": {"extroversao": 0.8, "autoconfianca": 0.5}}, "b": {"tr": {"humor": 0.6}, "longe": 1}},
     [p(0, "a", "♪ Lá lá laaaá, lá lá laaaaá! ♪", "♪ Eu nasci pra brilhaaaar! ♪", "♪ Oooh, oooh, oooooh! ♪", alto=1, fala_so=1),
      p(1.8, "b", "Gente, quem tá gritando?", "Alguém avisa que o microfone tá ligado.", "Até que afina, hein?", alto=1),
      p(1.4, "a", "♪ E ninguém vai me paraaaar! ♪", "Obrigado, obrigado! Tem mais!", alto=1, fala_so=1),
      p(1.0, "todos", reage=RISO),
      fim(0.6, "{a} fez um show inteiro no chuveiro", "O banho de {a} virou programa musical")], cada=6)

cena("quebrou", "Quebrou, e agora?", 0.9, "neutro", 0.35,
     {"a": {"tr": {"impulsividade": 0.6}}, "b": {"tr": {"organizacao": 0.9, "leitura_social": 0.6}, "longe": 1}},
     {"ini": [
         p(0, "a", "Ops...", "Ih.", "Não, não, não...", efeito="vidro", susto=1, mundo=["marca:caco"], pose="testa_mao", dur=1.4),
         p(1.4, "a", pose="agachado", dur=2.4),
         p(1.6, "b", "Que barulho foi esse?", "O que quebrou?", "Quem foi?", alto=1, ao="a", perto=1.6),
         se("a", 0.45, "assume", "mente", tr={"honestidade": 1.0, "reconhece_erro": 0.7, "autocontrole": -0.2})],
      "assume": [
          p(0, "a", "Fui eu. Escorregou da minha mão.", "Eu quebrei. Já tô limpando.", "Foi sem querer, desculpa. Cuidado com o pé.", ao="b", pose="ouvir", relao={"confianca": 0.05, "respeito": 0.03}),
          p(1.2, "b", "Relaxa. Pega a vassoura que eu te ajudo.", "Acontece. Só não pisa descalço.", "Obrigad[o|a] por falar.", ao="a", mundo=["limpa"]),
          fim(1.0, "{a} quebrou um copo e assumiu na hora", tom="generoso", forca=0.2)],
      "mente": [
          p(0, "a", "Quando eu cheguei já tava assim.", "Sei lá, deve ter sido o vento.", "Não vi. Acho que foi o {alvo}.", ao="b", pose="cruzar", dur=2, emo={"culpa": 0.25, "ansiedade": 0.15}, reage="coca_nuca"),
          p(1.3, "b", "O vento. Sei.", "Engraçado, porque só tem você aqui.", "Aham. E o seu pé tá molhado por quê?", ao="a", rel={"confianca": -0.09, "respeito": -0.03}, reage="duvida"),
          p(1.0, "a", reage="engole"),
          fim(0.8, "{a} quebrou um copo e jogou a culpa no vento; {b} não acreditou", "Um copo quebrado, uma mentira pequena e {b} de olho em {a}", tom="irritante", forca=0.42)]}, salas="KSJE", cada=9)

cena("tropeco", "Tombo", 1.1, "engracado", 0.34,
     {"a": {"tr": {"impulsividade": 0.4}}, "b": {"tr": {"empatia": 0.7}, "raio": 6}},
     {"ini": [
         p(0, "a", "Ôôôpa!", "Ai!", "Eita!", alto=1, pose="desmaio", dur=2.2, susto=1, efeito="bumbo"),
         p(0.5, "todos", reage=["susto", "boca_aberta", "testa", "riso_preso"]),
         p(0.7, "b", "Machucou?!", "Nossa, você tá bem?", "Não levanta ainda! Mexe o pé.", ao="a", perto=0.95, alto=1, pose="ouvir", relao={"afinidade": 0.04}),
         se("a", 0.6, "ri", "braba", tr={"humor": 0.9, "orgulho": -0.7, "vaidade": -0.4}, espera=1.6)],
      "ri": [
          p(0, "a", "Tô ótim[o|a]. O chão é que não sei.", "Alguém filmou? Claro que filmaram.", "Esse tapete me odeia desde o primeiro dia.", pose="rir", dur=2.2, ao="b"),
          p(0.7, "todos", reage=RISO, emo={"felicidade": 0.08}),
          fim(1.0, "{a} caiu no meio da casa e levantou rindo", "Tombo do dia: {a}, com nota dez da plateia")],
      "braba": [
          p(0, "a", "Não tem graça.", "Podem parar de rir?", "Quem deixou isso no meio do caminho?", alto=1, pose="cruzar", dur=2, emo={"vergonha": 0.3, "raiva": 0.15}),
          p(0.9, "todos", reage=["riso_preso", "desvia", "testa"]),
          fim(1.0, "{a} caiu e não achou graça nenhuma", tom="irritante"),
          p(0.3, "a", sai=1)]}, salas="SKJEGF", cada=8)

cena("gato", "Visita no jardim", 0.8, "carinhoso", 0.4,
     {"a": {"tr": {"sensibilidade": 0.6}}, "b": {"tr": {"humor": 0.5}, "longe": 1, "raio": 14}},
     {"ini": [
         p(0, "a", "Gente! Tem um gato no jardim!", "Vem ver! Vem ver! Um gatinho no muro!", "Shhh! Ninguém corre. Tem um gato ali.", alto=1, lugar={"vai": ["conversar"], "sala": "G"}),
         p(1.0, "a", pose="agachado", dur=6.0, junta=5, pose_junta="ouvir", fica=7.0),
         p(1.6, "b", "Olha a cara dele! Parece o {alvo}.", "Ele já entrou com mais seguidores que eu.", "Vota nele. Eu voto nele pra ganhar.", ao="a", perto=1.2),
         p(1.2, "todos", reage=RISO + DOCE),
         p(1.4, "a", "Vai se chamar Paredão.", "Vem cá, vem. Ninguém vai te eliminar, não.", "Que saudade do meu bichinho...", emo={"saudade": 0.15, "felicidade": 0.2}),
         p(2.0, "a", "Ah... foi embora.", "Pulou o muro. Quem dera fosse fácil assim.", "Tchau, amigo. Conta lá fora que a gente tá bem.", pose="em_pe"),
         p(0.8, "todos", reage=["suspira", "sorriso", "sorriso_torto"], emo={"felicidade": 0.1}),
         fim(0.8, "Um gato visitou o jardim e parou a casa", "O gato do muro ganhou nome e torcida")]}, salas="GEPF", cada=24, se=["seco", "calmo"], hora=[9, 23])

cena("varal", "Corre, a chuva!", 1.3, "engracado", 0.32,
     {"a": {"tr": {"organizacao": 0.8}}, "b": {"tr": {"humor": 0.5, "risco": 0.8, "extroversao": 0.4}, "longe": 1, "raio": 20}},
     [p(0, "a", "A roupa! A roupa no varal!", "Gente, tá chovendo! Quem tem roupa lá fora?", alto=1, pose="correr_lugar", dur=1.2),
      p(1.0, "a", lugar={"vai": ["conversar", "varanda"], "sala": "G"}),
      p(0.6, "b", "Deixa molhar! Vem!", "Faz quanto tempo que você não toma banho de chuva?", "Uhuuul!", alto=1, ao="a", perto=1.8, acao_visual=1),
      p(1.4, "b", pose="pular", dur=4.0, mundo=["molha"], emo={"euforia": 0.25}),
      p(1.4, "a", "Você é louc<o|a>!", "Eu tô ensopad[o|a] e a culpa é sua!", "Ah, quer saber? Dane-se!", ao="b", pose="rir", dur=3, mundo=["molha"], emo={"felicidade": 0.25}, rel={"afinidade": 0.05, "intimidade": 0.04}),
      p(1.6, "todos", reage=RISO),
      fim(1.4, "Foram salvar a roupa e acabaram dançando na chuva: {a} e {b}", "{b} arrastou {a} para o banho de chuva")], cada=7, se=["chuva"])

# ------------------------------------------------------------------ madrugada

cena("ronco", "Ronco", 1.5, "irritante", 0.3,
     {"a": {"est": "dormindo", "tr": {"paciencia": -0.2}}, "b": {"est": "dormindo", "tr": {"paciencia": -0.9, "agressividade": 0.3}}},
     {"ini": [
         p(0, "b", "Não acredito...", "De novo isso?", "Alguém vira ess<e|a> criatura de lado?", ao="a", pose="deitado", dur=3, acorda=1, emo={"frustracao": 0.2}),
         p(1.6, "b", "Psiu. Ei! Você tá roncando.", "{a}... {a}! Vira de lado.", "Pelo amor de Deus, {a}.", ao="a", pose="deitado", dur=3),
         se("b", 0.45, "travesseiro", "sofa", tr={"agressividade": 0.8, "humor": 0.5, "evita_conflito": -0.8})],
      "travesseiro": [
          p(0, "b", pose="arremessar", dur=1.0, ao="a", mundo=["marca:travesseiro"], efeito="bumbo"),
          p(0.6, "a", "QUE FOI? O QUE FOI?", "Hã? Quem me bateu?", "Tá doid<o|a>?", ao="b", pose="deitado", acorda=1, dur=3, alto=1, emo={"frustracao": 0.2}, rel={"ressentimento": 0.03}),
          p(1.1, "b", "Você tava serrando uma árvore inteira.", "Eu tô acordad[o|a] faz duas horas por sua causa.", ao="a", pose="deitado"),
          p(1.1, "a", "Eu? Eu não ronco.", "Mentira. Eu nem tava dormindo.", "Quem ronca é o {alvo}.", ao="b", pose="deitado"),
          fim(1.0, "{b} acordou {a} na base do travesseiro por causa do ronco", "{a} jura que não ronca; {b} jura que não dorme", tom="engracado")],
      "sofa": [
          p(0, "b", "Chega. Vou pra sala.", "Desisto. O sofá é meu.", pose="em_pe", dur=1.4),
          fim(0.6, "{b} trocou a cama pelo sofá por causa do ronco de {a}"),
          p(0.2, "b", acao="dormir_sofa")]}, salas="AB", cada=4, hora=[0.8, 5.5])

cena("pesadelo", "Pesadelo", 0.9, "triste", 0.4,
     {"a": {"est": "dormindo", "emo": {"ansiedade": 1.0, "medo": 0.8, "estresse": 0.5}}, "b": {"est": "dormindo", "tr": {"empatia": 1.0}, "rel": [["a", "afinidade", 0.8]]}},
     [p(0, "a", "Não... não... NÃO!", "Me solta! ME SOLTA!", "Mãe? MÃE!", alto=1, pose="deitado", acorda=1, dur=3, susto=1, emo={"medo": 0.35}),
      p(1.2, "b", "{a}? O que foi?", "Ei, ei. Calma. Foi sonho.", ao="a", pose="deitado", acorda=1, dur=2),
      p(1.4, "b", "Respira comigo. Já passou.", "Tô aqui. Ninguém vai te fazer nada.", "Quer água? Quer que eu fique aqui?", ao="a", perto=0.8, pose="agachado", dur=5),
      p(1.6, "a", "Sonhei que eu saía daqui e ninguém lembrava de mim.", "Era a minha casa, mas vazia. Não tinha ninguém.", "Que vergonha... desculpa acordar vocês.", ao="b", pose="deitado", emo={"alivio": 0.25}, rel={"intimidade": 0.08, "confianca": 0.07, "afinidade": 0.05}),
      p(1.6, "b", "Acordar pra isso eu acordo sempre.", "Vergonha nenhuma. Dorme, que eu espero.", ao="a", pose="agachado", dur=3, rel={"intimidade": 0.05}),
      fim(1.6, "{a} acordou de um pesadelo, e {b} ficou do lado até passar", "Madrugada difícil para {a}; {b} segurou a barra", tom="carinhoso")], salas="AB", cada=9, hora=[1, 6])

cena("sonambulo", "Sonâmbulo", 0.45, "estranho", 0.45,
     {"a": {"est": "dormindo", "emo": {"estresse": 0.8, "ansiedade": 0.6}}, "b": {"longe": 1, "raio": 60, "tr": {"humor": 0.4}, "opcional": 1}},
     [p(0, "a", "As galinhas... fecharam o portão das galinhas?", "Não pode votar no abajur.", "Mais três... faltam mais três...", acorda=1, pose="em_pe", dur=2),
      p(1.0, "a", lugar={"vai": ["conversar"], "sala": "K"}, pose="andar_leve"),
      p(1.4, "b", "{a}? Tá tudo bem?", "Você tá... dormindo?", "Gente. Gente. Vem ver isso.", ao="a", perto=1.5),
      p(1.4, "a", "Já paguei o ônibus.", "Fala pra produção que o sapato é da minha avó.", "O leite não gosta de você.", pose="em_pe"),
      p(1.4, "b", "Tá certo. Vamos dormir, vamos?", "Meu Deus. Dizem que não pode acordar, né?", ao="a", reage="riso_preso"),
      p(1.8, "a", "Hã? Por que eu tô na cozinha?", "O quê? Que horas são?", reage="espanto", emo={"vergonha": 0.2}),
      fim(1.0, "{a} levantou dormindo e foi conversar com a geladeira", "Sonambulismo na casa: {a} deu ordens às galinhas", tom="engracado"),
      p(0.2, "a", sai=1)], salas="AB", cada=30, uma_vez=1, hora=[2, 5])

cena("insonia", "Insônia a dois", 1.3, "carinhoso", 0.36,
     {"a": {"est": "dormindo", "emo": {"ansiedade": 1.0, "saudade": 0.7, "tristeza": 0.5}}, "b": {"est": "dormindo", "emo": {"ansiedade": 0.8, "saudade": 0.5}, "rel": [["a", "afinidade", 0.6]]}},
     [p(0, "a", "Não consigo dormir...", "Chega. Vou levantar.", acorda=1, pose="deitado", dur=1.4),
      p(1.2, "a", lugar={"vai": ["conversar", "sentar"], "sala": "K"}),
      p(3.0, "b", acorda=1, pose="em_pe", dur=1.0),
      p(0.6, "b", "Você também?", "Achei que era só eu.", "Tem alguém acordad<o|a> nessa casa, então.", ao="a", perto=1.1),
      p(1.4, "a", "Cabeça não desliga.", "Fico repassando o dia todo na cabeça.", "É o silêncio. De dia não dá tempo de pensar.", ao="b", rel={"intimidade": 0.05}),
      p(1.6, "b", "De madrugada tudo parece maior.", "Conta. Ninguém tá ouvindo. Bom... quase ninguém.", ao="a"),
      fim(1.0, "{a} e {b} se encontraram na cozinha de madrugada, sem sono", "Duas insônias e uma conversa baixa: {a} e {b}"),
      p(0.3, "a", ao="b", inter="desabafar", ok=1)], salas="AB", cada=6, hora=[1.5, 5])

cena("noia", "Conversa no escuro", 0.9, "neutro", 0.3,
     {"a": {"est": "dormindo", "tr": {"int_estrategica": 0.8, "inseguranca": 0.5}}, "b": {"est": "dormindo", "rel": [["a", "confianca", 1.0]]}},
     [p(0, "a", "Tá acordad<o|a>?", "Ei. Psiu. {b}.", ao="b", acorda=1, pose="deitado", dur=3),
      p(1.3, "b", "Agora eu tô.", "Hmm? Que foi?", "Fala baixo.", ao="a", acorda=1, pose="deitado", dur=3),
      p(1.4, "a", "O {alvo} tá muito quieto. Você não achou?", "E se for a gente no domingo?", "Contei os votos de novo. Não fecha.", ao="b", pose="deitado", mundo=["voto"]),
      p(1.6, "b", "Amanhã a gente vê isso. Dorme.", "Eu pensei a mesma coisa hoje no almoço.", "Você pensa demais. Mas tá certo.", ao="a", pose="deitado", rel={"confianca": 0.03}),
      p(1.4, "a", "Tá. Boa noite.", "Não consigo desligar.", pose="deitado"),
      fim(0.6, "Estratégia no escuro: {a} e {b} cochicharam de cama em cama")], salas="AB", cada=5, dia=4, hora=[0.3, 4])

# ------------------------------------------------------------------ gente junta

cena("riso", "Crise de riso", 1.3, "engracado", 0.36,
     {"a": {"tr": {"humor": 1.0}, "emo": {"felicidade": 0.5}}, "b": {"tr": {"humor": 0.6}, "rel": [["a", "afinidade", 0.7]], "raio": 6}},
     [p(0, "a", "Não olha pra mim. Não olha pra mim que eu vou rir.", "Você viu a cara d<ele|ela>?", "Lembrei de um negócio...", ao="b", perto=1.2, reage="riso_preso"),
      p(1.0, "b", reage="riso_preso", ao="a"),
      p(0.8, "a", "Hahaha! Para! Para!", "Hahahaha!", pose="rir", dur=5.5, alto=1, emo={"euforia": 0.25}),
      p(0.6, "b", "Hahaha! Você começou!", "Ai, minha barriga!", pose="rir", dur=5.0, ao="a", alto=1, emo={"euforia": 0.25}, rel={"afinidade": 0.05, "intimidade": 0.03}),
      p(1.2, "todos", reage=["riso", "riso", "sorriso", "duvida", "nega"], emo={"felicidade": 0.06}),
      p(1.8, "a", "Chega... ai... eu tô chorando.", "Não lembro nem do que eu tava rindo.", pose="rir", dur=2),
      fim(1.2, "{a} e {b} tiveram uma crise de riso sem motivo", "Ninguém entendeu a piada, mas {a} e {b} choraram de rir")], salas="SKJABGEP", cada=5)

cena("verdade", "Verdade ou consequência", 1.0, "engracado", 0.5,
     {"a": {"tr": {"extroversao": 1.0, "lideranca": 0.5, "fofoca": 0.5}}, "b": {"raio": 12, "tr": {"extroversao": 0.3}}, "c": {"raio": 12, "tr": {"honestidade": 0.4}}},
     {"ini": [
         p(0, "a", "Roda! Todo mundo no chão! Verdade ou consequência!", "Vamos brincar? Verdade ou consequência, valendo tudo!", alto=1, pose="palmas", dur=1.6),
         p(0.8, "a", pose="chao", dur=9, junta=6, pose_junta="chao", fica=13),
         p(0.6, "b", ao="a", perto=1.5, pose="chao", dur=9),
         p(0.6, "c", ao="a", perto=1.6, pose="chao", dur=9),
         p(2.0, "a", "{b}, verdade: quem você não levaria pra final?", "{b}, verdade: em quem você votaria se fosse agora?", "{b}, verdade: quem aqui é falso?", ao="b", pose="chao", dur=9),
         p(0.6, "todos", reage=["boca_aberta", "riso_preso", "espanto"]),
         se("b", 0.42, "fala", "foge", tr={"sinceridade": 0.9, "risco": 0.6, "int_estrategica": -0.6}, espera=1.4)],
      "fala": [
          p(0, "b", "{alvo}. Pronto, falei.", "Já que é verdade... {alvo}.", "Todo mundo sabe que é o {alvo}.", pose="chao", dur=8, alto=1, mundo=["voto"]),
          p(0.6, "todos", reage=CHOQUE, efeito=""),
          p(1.0, "a", "EITA!", "Não acredito que você falou!", "Olha... corajos<o|a>, hein?", ao="b", pose="chao", dur=6, alto=1),
          p(1.4, "b", "É brincadeira, gente. Mais ou menos.", "Não me arrependo.", pose="chao", dur=5, emo={"ansiedade": 0.12}),
          fim(1.4, "Na roda de verdade ou consequência, {b} entregou um alvo na frente de todo mundo", "Brincadeira séria: {b} disse o nome que não levaria para a final", tom="corajoso", forca=0.62)],
      "foge": [
          p(0, "b", "Consequência! Troco pra consequência!", "Passo! Prefiro pagar mico.", pose="chao", dur=5, reage="riso_preso"),
          p(0.9, "a", "Então imita alguém da casa! Agora!", "Galinha! Dá a volta na sala de galinha!", ao="b", pose="chao", dur=8),
          p(1.2, "b", "Eu vou me arrepender disso...", "Có, có, có, cocóóó!", pose="galinha", dur=4, alto=1),
          p(0.9, "todos", reage=RISO, emo={"felicidade": 0.1}, efeito="aplauso"),
          p(1.6, "c", "Dez! Nota dez!", "Isso vai pro ao vivo, com certeza.", "Nunca mais eu olho pra você do mesmo jeito.", ao="b", pose="chao", dur=3),
          fim(1.4, "{b} fugiu da pergunta e pagou mico na roda", "Entre a verdade e a galinha, {b} escolheu a galinha")]}, salas="SGFE", cada=9, dia=3, gente=6, se=["calmo"], hora=[15, 24.5])

cena("roda_violao", "Roda de violão", 1.0, "carinhoso", 0.36,
     {"a": {"tr": {"carisma": 0.6, "sensibilidade": 0.6}}, "b": {"raio": 14, "tr": {"extroversao": 0.4}}, "c": {"raio": 16, "tr": {"humor": 0.5}, "opcional": 1}},
     [p(0, "a", "Essa aqui a minha mãe cantava.", "Peraí que eu lembro de uma.", "Quem sabe canta. Quem não sabe finge.", pose="chao", objeto="violao", dur=14, junta=5, pose_junta="chao", fica=12),
      p(2.6, "b", "♪ Laiá, laiá, laiááá... ♪", "♪ Oh, oh, oh, saudadeee... ♪", ao="a", perto=1.6, pose="cantar", dur=5),
      p(1.6, "todos", reage=["sorriso", "mao_peito", "olhos_molhados", "palmas"], emo={"felicidade": 0.08, "saudade": 0.08}),
      p(1.8, "c", "Desafinou, mas com sentimento.", "Toca aquela! Você sabe qual!", "Eu vou chorar. Já tô chorando.", ao="a"),
      p(2.4, "a", "Obrigad[o|a], obrigad[o|a]. Não aceito pedido, só elogio.", "Bonito, né? Que coisa boa.", pose="chao", objeto="violao", dur=3, emo={"felicidade": 0.2, "orgulho": 0.1}),
      p(0.8, "todos", reage=["palmas", "palmas", "sorriso"], efeito="aplauso"),
      fim(1.0, "{a} puxou o violão, e a casa cantou junto", "Roda de violão com {a}: teve coro e teve choro")], salas="SGEF", cada=8, se=["calmo", "seco"], hora=[17, 25])

cena("travesseiros", "Guerra de travesseiro", 1.0, "engracado", 0.36,
     {"a": {"tr": {"humor": 1.0, "impulsividade": 0.4}}, "b": {"rel": [["a", "afinidade", 0.8]], "tr": {"humor": 0.5}}, "c": {"opcional": 1, "tr": {"humor": 0.4, "paciencia": -0.2}}},
     [p(0, "a", "Ei, {b}! Pega!", "Acorda pra vida!", ao="b", perto=1.8, pose="arremessar", dur=1.0, mundo=["marca:travesseiro"], efeito="bumbo"),
      p(0.8, "b", "Ah, é? AH, É?", "Você não fez isso.", "Agora você mexeu com quem não devia!", ao="a", alto=1, reage="boca_aberta"),
      p(0.7, "b", pose="arremessar", dur=1.0, ao="a", mundo=["marca:travesseiro"], efeito="bumbo", rel={"afinidade": 0.05}),
      p(0.8, "c", "GUERRAAAA!", "Eu também quero!", ao="a", pose="arremessar", dur=1.0, alto=1, mundo=["marca:travesseiro"], efeito="bumbo"),
      p(0.7, "a", "Dois contra um não vale!", "Socorro! Socorro!", pose="pular", dur=2, alto=1, emo={"euforia": 0.25}),
      p(1.0, "todos", reage=RISO, emo={"felicidade": 0.12}),
      p(1.0, "b", "Trégua! Trégua!", "Entrou pena na minha boca.", pose="rir", dur=2.2, ao="a", emo={"euforia": 0.2}),
      fim(1.2, "Guerra de travesseiro no quarto: {a} começou, {b} terminou", "Voou travesseiro para todo lado, e ninguém perdeu")], salas="AB", cada=9, hora=[10, 25])

cena("aniversario", "Festa surpresa", 0.55, "generoso", 0.6,
     {"a": {"jogador": 0, "tr": {"carisma": 0.2}, "raio": 30}, "b": {"longe": 1, "tr": {"empatia": 0.6, "lideranca": 0.5}, "rel": [["a", "afinidade", 1.0]]}},
     [p(0, "b", "Shhh! {a} faz aniversário hoje! Todo mundo pra sala, quietinho!", "Gente, é o aniversário d<ele|ela>! Corre, corre!", lugar={"vai": ["conversar"], "sala": "J"}, junta=9, pose_junta="palmas", fica=12, alto=1),
      p(3.4, "a", "Ué. Cadê todo mundo?", "Por que tá esse silêncio?", ao="b", perto=1.8),
      p(1.6, "b", "SURPRESAAAA!", "PARABÉNS!", alto=1, ao="a", pose="pular", dur=1.6, susto=1, efeito="aplauso"),
      p(0.5, "a", reage="boca_aberta", emo={"felicidade": 0.5, "saudade": 0.2}),
      p(0.8, "todos", "♪ Parabéns pra você, nessa data queridaaa! ♪", reage=["palmas", "palmas", "sorriso"]),
      p(0.2, "b", "♪ Parabéns pra você, nessa data queridaaa! ♪", ao="a", pose="cantar", dur=3.5, alto=1),
      p(2.6, "a", "Eu achei que ninguém sabia...", "Vocês não existem. Eu tô tremendo.", "É o primeiro longe da minha família. Obrigad[o|a]. De verdade.", ao="b", pose="chorar", dur=2.6, rel={"afinidade": 0.12, "intimidade": 0.08}),
      p(1.8, "b", ao="a", perto=0.8, par="abraco", dur=2.6, rel={"afinidade": 0.05}),
      p(2.4, "todos", reage=DOCE, emo={"felicidade": 0.12}),
      fim(0.8, "A casa fez festa surpresa para {a}, que chorou de verdade", "{b} organizou a surpresa, e {a} desabou de emoção")], cada=26, uma_vez=1, dia=4, gente=6, se=["calmo"], hora=[14, 23], salas="SKJGEAB")

cena("treinao", "Treino coletivo", 0.9, "neutro", 0.26,
     {"a": {"tr": {"competitividade": 0.7, "lideranca": 0.7}}, "b": {"tr": {"preguica": 0.9, "humor": 0.4}, "raio": 12}},
     {"ini": [
         p(0, "a", "Bora, bora! Vinte polichinelos!", "Quem é que vai treinar comigo?", "Levanta! O corpo agradece!", alto=1, pose="polichinelo", dur=9, junta=4, pose_junta="polichinelo", fica=7),
         p(2.2, "b", "Eu tô treinando a mente.", "Me chama quando for alongamento.", "Já corri hoje. Corri de você.", ao="a", perto=2.2),
         se("b", 0.45, "vai", "nao", tr={"flexibilidade": 0.6, "preguica": -0.8, "nec_aprovacao": 0.5}, espera=1.2)],
      "vai": [
          p(0, "a", "Dez! Só dez e eu te deixo em paz!", ao="b", pose="polichinelo", dur=5),
          p(0.9, "b", "Tá! Um... dois... dois e meio...", "Se eu morrer, a culpa é sua!", pose="polichinelo", dur=3.4, mundo=["suor:0.6"], nec={"exercicio": 0.3}),
          p(1.8, "b", "Chega. Vi Deus.", "Quantos foram? Três?", pose="desmaio", dur=2.6),
          p(0.8, "todos", reage=RISO),
          fim(1.0, "{a} botou a casa para treinar, e {b} quase não sobreviveu")],
      "nao": [
          p(0, "a", "Depois reclama que perde prova.", "Na hora da prova eu lembro disso, hein?", ao="b", relao={"afinidade": -0.02}),
          p(1.0, "b", "Na hora da prova a gente conversa.", "Eu ganho no cérebro.", ao="a", pose="cruzar", dur=2),
          fim(1.0, "{a} chamou todo mundo para o treino; {b} ficou só na torcida")]}, salas="GMEF", cada=6, se=["seco"], hora=[7, 20])

cena("aula_danca", "Aula de dança", 1.0, "engracado", 0.3,
     {"a": {"tr": {"extroversao": 0.7, "carisma": 0.4}}, "b": {"rel": [["a", "afinidade", 0.7], ["a", "atracao", 0.4]], "tr": {"flexibilidade": 0.3}}},
     [p(0, "a", "Vem cá que eu te ensino.", "Você não sabe dançar isso? Dá a mão.", ao="b", perto=0.9),
      p(1.0, "b", "Eu tenho dois pés esquerdos.", "Se eu pisar no seu pé, a culpa é sua.", ao="a"),
      p(1.0, "a", "Dois pra lá, dois pra cá. Solta o quadril!", "Olha pra mim, não pro chão!", ao="b", par="danca_junto", dur=5.5, rel={"afinidade": 0.04, "intimidade": 0.05}, relao={"afinidade": 0.05, "intimidade": 0.05}),
      p(2.8, "todos", reage=["palmas", "riso", "sorriso"]),
      p(2.8, "b", "Ai! Desculpa!", "Peguei! Olha, peguei!", "Tá vendo? Pisei.", ao="a", reage="riso", emo={"felicidade": 0.2}),
      fim(1.2, "{a} deu aula de dança para {b} no meio da casa", "{b} aprendeu dois passos e pisou em três pés")], salas="SEGFJ", cada=7)

cena("ioga", "Aula de meditação", 0.8, "engracado", 0.3,
     {"a": {"tr": {"autocontrole": 0.8, "paciencia": 0.6}}, "b": {"raio": 14, "tr": {"humor": 1.0, "autocontrole": -0.6}}},
     [p(0, "a", "Senta, fecha o olho, solta o ombro.", "Hoje a gente vai respirar. Só isso.", alto=1, pose="meditar", dur=11, junta=5, pose_junta="meditar", fica=8),
      p(1.4, "b", ao="a", perto=1.7, pose="meditar", dur=7),
      p(1.8, "a", "Inspira... segura... solta...", "Deixa o pensamento passar...", pose="meditar", dur=8, nec={"calma": 0.3}),
      p(2.2, "b", "Pfff...", "Desculpa. Desculpa. Pode continuar.", "Minha barriga roncou. Foi mal.", pose="chao", dur=5, reage="riso_preso"),
      p(1.0, "todos", reage=["riso_preso", "riso", "riso", "suspira"]),
      p(1.0, "a", "Eu tô vendo quem é, hein?", "Era pra acalmar, gente...", ao="b", pose="chao", dur=3, reage="riso_preso"),
      p(1.2, "b", "Hahaha! Não dá! Não dá!", pose="rir", dur=2.4, alto=1),
      fim(1.0, "{a} tentou guiar uma meditação; {b} teve ataque de riso", "Durou um minuto e meio a paz de {a}")], salas="GEPM", cada=11, se=["seco", "calmo"], hora=[7, 19])

cena("estrelas", "Deitados na grama", 1.0, "carinhoso", 0.32,
     {"a": {"tr": {"sensibilidade": 0.8, "romantismo": 0.5}, "emo": {"saudade": 0.5}}, "b": {"rel": [["a", "afinidade", 0.8], ["a", "atracao", 0.6]], "raio": 16}},
     [p(0, "a", "Olha esse céu...", "Faz tempo que eu não parava pra olhar pra cima.", lugar={"vai": ["conversar"], "sala": "G"}, pose="desmaio", dur=14),
      p(3.0, "b", "Tem lugar aí?", "Posso deitar aqui?", ao="a", perto=0.95),
      p(1.4, "b", pose="desmaio", dur=9, ao="a"),
      p(1.4, "a", "Será que lá fora tá todo mundo olhando a mesma lua?", "Minha avó dizia que estrela é gente que foi embora.", "Aqui dentro a gente esquece que o mundo é grande.", pose="desmaio", dur=7, rel={"intimidade": 0.06}),
      p(2.4, "b", "Você fica diferente quando não tá jogando.", "Se eu sair daqui, é disso que eu vou lembrar.", "Fica quiet<o|a> e escuta. Tem grilo.", pose="desmaio", dur=5, rel={"intimidade": 0.07, "afinidade": 0.05}, emo={"felicidade": 0.15}),
      fim(3.0, "{a} e {b} ficaram na grama olhando o céu", "Noite calma: {a} e {b}, a grama e as estrelas")], salas="GEPFS", cada=8, se=["noite", "seco", "calmo"], gente=4)

cena("saudade_mesa", "Saudade de casa", 1.0, "triste", 0.46,
     {"a": {"min_emo": ["saudade", 0.25], "emo": {"saudade": 1.0}, "tr": {"vulnerabilidade": 0.5}}, "b": {"raio": 14, "tr": {"empatia": 1.0}, "rel": [["a", "afinidade", 0.6]]}, "c": {"raio": 16, "tr": {"sensibilidade": 0.6}, "opcional": 1}},
     [p(0, "a", "Hoje a minha filha faria a apresentação da escola.", "Lá em casa, essa hora, a mesa tá posta.", "Eu queria só ouvir a voz da minha mãe. Só um minuto.", emo={"tristeza": 0.2}),
      p(1.6, "b", "Vem cá.", "Conta dela. Como ela é?", "Eles tão te vendo. E tão orgulhosos.", ao="a", perto=0.85),
      p(1.4, "a", pose="chorar", dur=5, ao="b", emo={"tristeza": 0.15}),
      p(1.0, "b", ao="a", par="consolar", dur=4.5, rel={"intimidade": 0.05, "afinidade": 0.05}, relao={"intimidade": 0.09, "afinidade": 0.08, "confianca": 0.06}),
      p(1.6, "c", "Para que eu choro também...", "Já foi. Tô chorando.", ao="a", perto=1.3, reage="olhos_molhados", emo={"saudade": 0.2}),
      p(1.4, "todos", reage=["olhos_molhados", "mao_peito", "suspira"], emo={"saudade": 0.06}),
      p(2.0, "a", "Obrigad[o|a]. Precisava botar pra fora.", "Que bobagem... passou.", ao="b", emo={"alivio": 0.35}),
      fim(1.0, "{a} desabou de saudade, e {b} não saiu do lado", "Saudade bateu forte em {a} hoje")], salas="SJKGEAB", cada=5, dia=5)

cena("choro_escondido", "Choro escondido", 1.1, "triste", 0.44,
     {"a": {"min_emo": ["tristeza", 0.3], "emo": {"tristeza": 1.0, "solidao": 0.7}}, "b": {"longe": 1, "raio": 60, "tr": {"empatia": 0.9, "leitura_social": 0.6}, "rel": [["a", "afinidade", 0.5]]}},
     {"ini": [
         p(0, "a", lugar={"vai": ["conversar"], "sala": "V"}, pose="cruzar"),
         p(1.4, "a", pose="chorar", dur=9, emo={"solidao": 0.05}),
         p(3.4, "b", "{a}? Tava te procurando.", "Ei... o que aconteceu?", "Achei que tinha ouvido alguém aqui.", ao="a", perto=1.0),
         se("a", 0.55, "abre", "fecha", tr={"vulnerabilidade": 0.9, "orgulho": -0.7}, rel=[["b", "confianca", 0.7]], espera=1.3)],
      "abre": [
          p(0, "a", "Cansei de fingir que tá tudo bem.", "Ninguém me escolhe pra nada. Nunca.", "Eu achei que aguentava mais.", ao="b", pose="chorar", dur=4, rel={"intimidade": 0.1, "confianca": 0.08}),
          p(1.4, "b", ao="a", par="abraco", dur=4.0),
          p(1.0, "b", "Você não precisa ser forte o tempo todo.", "Chora. Eu fico aqui.", ao="a"),
          p(2.8, "a", "Não conta pra ninguém, tá?", "Obrigad[o|a] por ter vindo.", ao="b", emo={"alivio": 0.35}),
          fim(1.0, "{b} encontrou {a} chorando escondid<o|a> e ficou", "{a} se escondeu para chorar; {b} achou", tom="carinhoso")],
      "fecha": [
          p(0, "a", "Tá tudo bem. É alergia.", "Me deixa um pouco, por favor.", "Não é nada. Pode ir.", ao="b", pose="cruzar", dur=3, reage="desvia"),
          p(1.3, "b", "Tá. Mas eu tô ali, se quiser.", "Alergia. Tá bom.", ao="a", relao={"afinidade": 0.03}),
          fim(1.0, "{a} chorou escondid[o|a] e disse que era alergia"),
          p(0.2, "b", sai=1)]}, cada=5, dia=4)

cena("cabelo", "Salão improvisado", 0.9, "carinhoso", 0.22,
     {"a": {"tr": {"vaidade": 0.7, "empatia": 0.3}}, "b": {"rel": [["a", "afinidade", 0.9], ["a", "intimidade", 0.5]]}},
     [p(0, "a", "Deixa eu mexer nesse cabelo.", "Vem cá que eu dou um jeito nisso.", ao="b", perto=0.9),
      p(1.0, "b", "Pode, mas não corta!", "Você sabe o que tá fazendo?", ao="a"),
      p(0.8, "a", ao="b", par="cafune", dur=5.0, rel={"intimidade": 0.04, "afinidade": 0.03}, relao={"intimidade": 0.05, "afinidade": 0.05}),
      p(2.0, "b", "Que delícia... pode continuar até o fim do programa.", "Tô quase dormindo em pé.", ao="a", emo={"felicidade": 0.18}, nec={"afeto": 0.25}),
      p(2.6, "a", "Pronto. Tá capa de revista.", "Agora sim, pode ir pro ao vivo.", ao="b"),
      fim(1.0, "{a} arrumou o cabelo de {b}, e virou papo de salão")], salas="ABWSE", cada=5, hora=[8, 24])

# ------------------------------------------------------------------ atritos

cena("louca", "Quem deixou essa pia assim?", 1.4, "irritante", 0.46,
     {"a": {"tr": {"organizacao": 1.0, "paciencia": -0.7, "sinceridade": 0.4}}, "b": {"tr": {"organizacao": -0.9}, "longe": 1, "raio": 14}, "c": {"tr": {"evita_conflito": 0.6, "trabalho_grupo": 0.6}, "longe": 1, "raio": 14, "opcional": 1}},
     {"ini": [
         p(0, "a", "Quem foi que deixou essa pia assim?", "Reunião de louça! Agora!", "Eu não sou empregad[o|a] de ninguém aqui, não!", alto=1, efeito="panela", emo={"raiva": 0.2, "frustracao": 0.2}, junta=4, fica=7),
         p(1.0, "todos", reage=TORTO + ["testa"]),
         p(1.4, "b", "Ih, começou.", "Eu lavei ontem.", "Não olha pra mim.", ao="a", perto=1.8, pose="cruzar", dur=3),
         p(1.4, "a", "Ontem? Você nunca encostou nessa esponja!", "Engraçado que na hora de comer todo mundo aparece.", ao="b", pose="discutir", dur=3, alto=1, rel={"ressentimento": 0.05}),
         se("b", 0.4, "lava", "briga", tr={"reconhece_erro": 0.8, "evita_conflito": 0.6, "orgulho": -0.6, "agressividade": -0.5})],
      "lava": [
          p(0, "b", "Tá certo. Hoje é minha.", "Desculpa. Eu lavo, vai.", ao="a", reage="suspira", relao={"respeito": 0.05, "ressentimento": -0.04}),
          p(1.0, "a", "Obrigad[o|a]. Era só isso.", "Milagre em rede nacional.", ao="b"),
          fim(0.8, "{a} cobrou a louça, e {b} assumiu a pia", tom="corajoso", forca=0.3),
          p(0.2, "b", acao="faxina")],
      "briga": [
          p(0, "b", "Quem te elegeu fiscal?", "Fala direito comigo!", "Todo dia é esse sermão. Cansou.", ao="a", alto=1, pose="discutir", dur=2.6, rel={"ressentimento": 0.06, "rivalidade": 0.04}, emo={"raiva": 0.2}),
          p(1.2, "c", "Gente, gente. Eu lavo. Pronto.", "Para, para. É uma panela, não é a final.", ao="a", perto=1.6, tom="generoso"),
          p(1.2, "todos", reage=["testa", "nega", "revira_olhos"]),
          fim(0.9, "A pia suja virou bate-boca entre {a} e {b}", "Louça suja se lava em casa: {a} contra {b}", tom="agressivo"),
          p(0.2, "a", ao="b", inter="cobrar_louca", ok=0)]}, salas="KJS", cada=5, se=["suja"], gente=5, hora=[8, 24])

cena("pudim", "Quem comeu?", 1.0, "irritante", 0.48,
     {"a": {"tr": {"agressividade": 0.4, "organizacao": 0.4}, "emo": {"frustracao": 0.4}}, "b": {"rel": [["a", "ressentimento", 0.3]], "longe": 1, "raio": 14}, "c": {"tr": {"honestidade": -0.8, "humor": 0.5}, "longe": 1, "raio": 14}},
     {"ini": [
         p(0, "a", "Quem comeu o MEU pudim?", "Tinha nome. NOME! No pote!", "Eu guardei um pedaço de bolo aqui. Cadê?", alto=1, pose="discutir", dur=2.4, junta=4, fica=8, emo={"raiva": 0.2}),
         p(1.2, "c", reage="engole", emo={"culpa": 0.2}),
         p(1.0, "a", "Foi você, {b}?", "{b}, olha pra mim. Foi você.", ao="b", perto=1.5),
         p(1.2, "b", "Eu? Nem gosto de doce!", "Tá me acusando de quê?", "Prova. Prova que fui eu.", ao="a", reage="boca_aberta", rel={"ressentimento": 0.05, "confianca": -0.04}),
         se("c", 0.35, "confessa", "cala", tr={"honestidade": 1.0, "reconhece_erro": 0.6, "medo_rejeicao": -0.3}, espera=1.4)],
      "confessa": [
          p(0, "c", "Fui eu. Foi de madrugada. Eu tava com fome.", "Tá bom! Fui eu! Tava uma delícia!", ao="a", perto=1.7, pose="ouvir", emo={"vergonha": 0.2, "alivio": 0.15}),
          p(0.8, "todos", reage=CHOQUE + RISO),
          p(1.0, "a", "Você ficou ouvindo eu acusar <o|a> outr<o|a>?!", "Eu não tô com raiva. Tô decepcionad[o|a].", ao="c", rel={"confianca": -0.05, "respeito": 0.02}),
          p(1.2, "b", "E o meu pedido de desculpa?", "Tô esperando, viu?", ao="a"),
          p(1.0, "a", "Desculpa, {b}. Foi mal.", "Tá, tá. Errei.", ao="b", relao={"ressentimento": -0.04}),
          fim(0.8, "{c} confessou o crime do pudim depois de {a} acusar {b}", "Mistério da geladeira resolvido: foi {c}", tom="engracado")],
      "cala": [
          p(0, "c", "Nossa, que absurdo fazerem isso.", "Quem faz uma coisa dessas, né?", ao="a", reage="coca_nuca"),
          p(1.2, "a", "Eu vou descobrir. Podem ter certeza.", "Daqui a pouco a edição mostra, e eu vou rir.", alto=1, rel={"afinidade": 0.0}),
          p(0.9, "todos", reage=["duvida", "riso_preso", "desvia"]),
          fim(0.9, "{a} acusou {b} de comer o pudim; quem comeu foi {c}, e ficou quiet[o|a]", "O público sabe quem comeu o pudim. {a} não sabe", forca=0.55),
          p(0.2, "a", ao="b", inter="acusar", ok=0)]}, salas="KJS", cada=10, dia=3, gente=6)

cena("ar", "Guerra do ar-condicionado", 1.0, "irritante", 0.3,
     {"a": {"tr": {"paciencia": -0.4}}, "b": {"tr": {"flexibilidade": -0.7, "orgulho": 0.4}}, "c": {"opcional": 1, "tr": {"humor": 0.7}}},
     {"ini": [
         p(0, "a", "Quem desligou o ar?", "Tá um forno isso aqui. Eu vou ligar.", ao="b"),
         p(1.2, "b", "Eu. Tô com frio.", "Se ligar, eu desligo de novo.", ao="a", perto=1.6),
         p(1.2, "a", "Então põe um casaco! Eu não posso tirar a pele!", "Vinte e três graus. É o mínimo.", ao="b", pose="discutir", dur=2),
         p(1.0, "c", "Eu voto por abrir a janela e acabar com o casamento de vocês.", "Isso dura até a final, já vi.", ao="a", reage="riso_preso", tom="engracado"),
         se("b", 0.45, "acordo", "birra", tr={"flexibilidade": 0.9, "paciencia": 0.5}, rel=[["a", "afinidade", 0.6]])],
      "acordo": [
          p(0, "b", "Tá. Uma hora ligado, uma desligado.", "Liga, então. Mas eu durmo com a sua coberta.", ao="a", relao={"afinidade": 0.04}),
          p(1.0, "a", "Fechado.", "Negócio.", ao="b", par="aperto_mao", dur=2.0),
          fim(1.6, "{a} e {b} assinaram a paz do ar-condicionado", tom="engracado", forca=0.2)],
      "birra": [
          p(0, "b", "Não. E acabou.", "Quer calor humano? Se vira.", ao="a", pose="cruzar", dur=3, rel={"ressentimento": 0.04}),
          p(1.0, "a", "Inacreditável.", "É por isso que ninguém te aguenta.", ao="b", rel={"ressentimento": 0.06}, reage="bufa"),
          fim(0.8, "O ar-condicionado dividiu o quarto: {a} no calor, {b} no frio"),
          p(0.2, "a", sai=1)]}, salas="ABS", cada=6)

cena("banheiro_fila", "Fila do banheiro", 1.1, "irritante", 0.24,
     {"a": {"est": "banho", "tr": {"vaidade": 0.6}}, "b": {"longe": 1, "raio": 40, "tr": {"paciencia": -0.7}}},
     [p(0, "b", "Tem gente aí há quarenta minutos!", "Ô de casa! Vai morar aí?", lugar={"vai": ["conversar"], "sala": "W"}, alto=1),
      p(1.4, "b", "Tem mais gente que toma banho nessa casa!", "A água é de todo mundo, viu?", alto=1, efeito="porta", pose="cruzar", dur=4),
      p(1.4, "a", "Já vai! Tô tirando o creme!", "Cinco minutinhos!", "Beleza leva tempo!", alto=1, fala_so=1),
      p(1.4, "b", "Você falou cinco minutos faz vinte!", "Eu vou tomar banho de mangueira.", alto=1, pose="cruzar", dur=2, emo={"frustracao": 0.15}, rel={"ressentimento": 0.02}, ao="a"),
      p(0.8, "todos", reage=["riso_preso", "revira_olhos", "concorda"]),
      fim(0.8, "{a} trancou o banheiro, e {b} perdeu a paciência na porta")], cada=4, gente=7, hora=[7, 23])

cena("imitacao", "Imitação pega no pulo", 1.0, "engracado", 0.46,
     {"a": {"tr": {"humor": 1.0, "nec_atencao": 0.4}}, "b": {"rel": [["a", "afinidade", 0.6]]}, "c": {"longe": 1, "raio": 40, "tr": {"orgulho": 0.3}, "rel": [["a", "ressentimento", 0.3]]}},
     {"ini": [
         p(0, "a", "Olha, olha: quem sou eu?", "Adivinha quem é.", ao="b", perto=1.8, junta=3, fica=8),
         p(1.2, "a", "\"Eu sou uma pessoa muito transparente, gente.\"", "\"Eu não falo pelas costas. Nunca!\"", "\"No meu jogo mando eu!\"", pose="discursar", dur=4, alto=1),
         p(0.9, "b", "Hahaha! É igualzinho <ao|à> {c}!", "Faz o andar! Faz o andar!", pose="rir", dur=3, alto=1),
         p(1.0, "c", ao="a", perto=2.2, pose="cruzar", dur=6),
         p(1.6, "b", reage="boca_aberta", ao="c"),
         p(0.7, "c", "Continua. Tá ótimo.", "Não para por minha causa, não.", ao="a", pose="cruzar", dur=4),
         p(0.6, "a", reage="engole", emo={"vergonha": 0.35}, ao="c", pose="em_pe"),
         se("c", 0.5, "ri", "fecha", tr={"humor": 1.0, "orgulho": -0.8}, rel=[["a", "afinidade", 0.6]], espera=1.4)],
      "ri": [
          p(0, "c", "Faltou a mão na cintura. Assim, ó.", "Hahaha! Eu falo assim mesmo?", ao="a", pose="pose", dur=2.6, alto=1, rel={"afinidade": 0.05}),
          p(0.8, "todos", reage=RISO, emo={"felicidade": 0.08}),
          p(1.0, "a", "Eu amo você, sabia?", "Meu coração parou agora.", ao="c", reage="testa", rel={"afinidade": 0.06, "respeito": 0.04}),
          fim(1.0, "{c} flagrou {a} fazendo sua imitação e ensinou o gesto certo")],
      "fecha": [
          p(0, "c", "Engraçadíssimo.", "Na minha frente você não faz, né?", "Anotado.", ao="a", rel={"ressentimento": 0.1, "afinidade": -0.08}, emo={"raiva": 0.2, "vergonha": 0.15}),
          p(1.0, "a", "Era brincadeira...", "Não é o que parece.", ao="c", reage="coca_nuca"),
          p(0.6, "todos", reage=["desvia", "testa", "riso_preso"]),
          fim(0.9, "{a} imitava {c} para a plateia quando {c} entrou", tom="irritante", forca=0.55),
          p(0.2, "c", sai=1)]}, salas="SKJGEAB", cada=8, dia=3, gente=5)

cena("grupinho", "Quando a porta abre", 1.4, "estranho", 0.44,
     {"a": {"tr": {"int_estrategica": 0.8}}, "b": {"rel": [["a", "confianca", 0.9]], "raio": 7}, "c": {"longe": 1, "raio": 40, "rel": [["a", "confianca", -0.4]], "tr": {"leitura_social": 0.4}}},
     [p(0, "a", "Fala baixo. O nome é {alvo}.", "Fecha com a gente e ninguém precisa saber.", ao="b", perto=0.9, mundo=["voto"]),
      p(0.8, "a", ao="b", par="sussurrar", dur=3.4),
      p(2.0, "c", ao="a", perto=2.4),
      p(1.2, "b", "...e aí eu falei pra minha mãe que o bolo queimou.", "...então, o segredo do feijão é a folha de louro.", "Nossa, que calor hoje, né?", ao="a", alto=1, reage="coca_nuca"),
      p(1.0, "c", "Interrompi alguma coisa?", "Podem continuar. Do bolo, né?", "Engraçado: toda vez que eu entro, o assunto acaba.", ao="a", reage="duvida", rel={"confianca": -0.07}, emo={"desconfianca": 0.3}),
      p(1.2, "a", "Imagina! Senta aí.", "Que isso. A gente já tava saindo.", ao="c", reage="sorriso_torto"),
      p(1.2, "c", "Aham.", "Sei.", ao="b", rel={"confianca": -0.05}),
      fim(0.8, "{c} entrou, e a conversa de {a} e {b} virou receita de bolo", "Silêncio suspeito: {a} e {b} mudaram de assunto quando {c} chegou", tom="irritante"),
      p(0.2, "c", sai=1)], salas="ABDVKE", cada=4, dia=4, gente=5)

cena("mesma_porta", "Sozinhos na cozinha", 1.0, "estranho", 0.3,
     {"a": {"tr": {"orgulho": 0.3}}, "b": {"rel": [["a", "ressentimento", 1.2], ["a", "rivalidade", 0.6], ["a", "afinidade", -0.5]], "longe": 1, "raio": 25}},
     {"ini": [
         p(0, "b", ao="a", perto=1.0),
         p(1.0, "a", "Pode passar.", "Vai você.", ao="b", reage="desvia"),
         p(1.1, "b", "Não, pode ir.", "Você chegou primeiro.", ao="a", reage="desvia"),
         p(1.4, "a", "...", "Tá quente hoje, né?", ao="b", reage="suspira"),
         se("b", 0.4, "quebra", "gela", tr={"perdao": 0.8, "humor": 0.6, "orgulho": -0.7}, rel=[["a", "ressentimento", -0.6]], espera=1.4)],
      "quebra": [
          p(0, "b", "A gente é ridículo, né?", "Até quando isso, hein?", ao="a", reage="riso_preso", rel={"ressentimento": -0.08, "afinidade": 0.05}),
          p(1.1, "a", "Muito. Muito ridículo.", "Eu nem lembro mais como começou.", ao="b", reage="riso", rel={"ressentimento": -0.08, "afinidade": 0.05}),
          fim(0.9, "{a} e {b} quebraram o gelo na cozinha", tom="carinhoso", forca=0.42)],
      "gela": [
          p(0, "b", "Hum.", "Com licença.", reage="revira_olhos"),
          p(0.9, "a", reage="bufa", emo={"frustracao": 0.12}),
          fim(0.8, "Dava para cortar o clima com faca: {a} e {b} na mesma cozinha"),
          p(0.2, "b", sai=1)]}, salas="KDWV", cada=6, dia=4)

cena("nome_errado", "Nome errado", 0.6, "irritante", 0.62,
     {"a": {"comprometido": 1, "jogador": 0}, "b": {"par": "a", "longe": 1, "raio": 14, "est": ""}},
     {"ini": [
         p(0, "a", "Amor, pega ali pra mim, {alvo}? Quer dizer...", "Tô indo, {alvo}. Ai.", ao="b", perto=1.0, reage="boca_aberta", emo={"vergonha": 0.4, "medo": 0.15}),
         p(0.9, "b", "Do que você me chamou?", "Repete.", ao="a", alto=1, pose="cruzar", dur=3, emo={"raiva": 0.3}, rel={"confianca": -0.08}),
         p(0.6, "todos", reage=CHOQUE),
         p(1.2, "a", "Foi sem querer! A gente tava falando disso agora há pouco!", "Eu troco nome de todo mundo, você sabe!", ao="b", reage="coca_nuca"),
         se("b", 0.35, "ri", "sai", tr={"humor": 0.8, "ciume": -1.0, "autoconfianca": 0.6}, espera=1.2)],
      "ri": [
          p(0, "b", "Dorme no sofá hoje, seu besta.", "Eu devia te trocar também.", ao="a", reage="riso_preso"),
          p(0.8, "todos", reage=RISO),
          fim(0.8, "{a} trocou o nome de {b} e escapou por pouco", tom="engracado", forca=0.45)],
      "sai": [
          p(0, "b", "Fica com {alvo}, então.", "Não fala comigo hoje.", ao="a", alto=1, rel={"ciume": 0.15, "ressentimento": 0.1, "afinidade": -0.06}, emo={"tristeza": 0.2}),
          p(0.8, "a", "Volta aqui! {b}!", "Eu sou um<|a> idiota.", ao="b", reage="testa", emo={"culpa": 0.35}),
          fim(0.8, "{a} chamou {b} pelo nome errado, e o casal rachou na frente de todo mundo"),
          p(0.2, "b", sai=1)]}, cada=14, dia=5)

cena("ciume_olho", "Ciúme à vista", 1.0, "irritante", 0.5,
     {"c": {"comprometido": 1, "tr": {"ciume": 1.0}}, "a": {"par": "c", "raio": 10}, "b": {"raio": 10, "rel": [["a", "atracao", 0.8], ["a", "afinidade", 0.5]]}},
     {"ini": [
         p(0, "b", "Você fica bem de azul, sabia?", "Só você pra me fazer rir hoje.", ao="a", perto=0.9, reage="sorriso"),
         p(1.0, "a", "Para, bob<o|a>.", "Hahaha! Você não existe.", ao="b", reage="riso"),
         p(0.8, "c", ao="a", reage="trinca", emo={"raiva": 0.2, "ansiedade": 0.15}, pose="cruzar", dur=4),
         p(1.4, "c", "Tá animado aí, né?", "Atrapalho?", ao="a", perto=1.3, alto=1),
         se("a", 0.45, "acalma", "piora", tr={"empatia": 0.6, "int_social": 0.6, "impulsividade": -0.5}, espera=1.2)],
      "acalma": [
          p(0, "a", "Vem cá, ciument<o|a>. É só com você.", "Ninguém aqui me tira de você.", ao="c", par="abraco", dur=3.0, rel={"afinidade": 0.04}, relao={"ciume": -0.05}),
          p(1.6, "b", reage="desvia"),
          fim(1.4, "{c} sentiu ciúme de {b}, e {a} resolveu no abraço", tom="carinhoso", forca=0.36)],
      "piora": [
          p(0, "a", "Agora eu não posso nem conversar?", "Lá vem você com isso.", ao="c", pose="discutir", dur=2.4, alto=1),
          p(1.0, "c", "Conversar. Tá bom. Conversar.", "Pergunta pro Brasil o que ele achou.", ao="a", alto=1, rel={"ciume": 0.1, "ressentimento": 0.06}, relao={"ressentimento": 0.05}),
          p(0.8, "todos", reage=CHOQUE),
          fim(0.8, "Ciúme na frente das câmeras: {c} cobrou {a} por causa de {b}"),
          p(0.2, "c", ao="a", inter="cena_ciume", ok=0)]}, salas="SKJGEPF", cada=6, dia=5)

cena("dr_ouvida", "A casa inteira ouviu", 0.8, "irritante", 0.46,
     {"a": {"comprometido": 1, "emo": {"frustracao": 0.6, "raiva": 0.5}}, "b": {"par": "a", "raio": 14}, "c": {"longe": 1, "raio": 25, "tr": {"fofoca": 1.0}}},
     [p(0, "a", "A gente precisa conversar. Agora.", "Você acha isso normal? Eu não acho.", ao="b", perto=1.1, alto=1),
      p(1.4, "b", "Fala baixo, a casa toda tá ouvindo.", "De novo isso?", ao="a"),
      p(1.2, "a", "Que ouçam!", "Eu não tenho nada pra esconder!", ao="b", alto=1, pose="discutir", dur=2.4),
      p(0.9, "c", "Shhh! Escuta, escuta!", "Pega a pipoca.", reage="boca_aberta", tom="engracado"),
      p(0.8, "todos", reage=["riso_preso", "testa", "desvia", "boca_aberta"]),
      fim(0.8, "{a} e {b} discutiram a relação com a casa de plateia", "DR em alto volume: {a} e {b}"),
      p(0.2, "a", ao="b", inter="tirar_satisfacao")], salas="ABSGEJ", cada=8, dia=6)

cena("escuta_pega", "Ouvido na porta", 1.0, "estranho", 0.5,
     {"a": {"tr": {"fofoca": 1.0, "inseguranca": 0.4}}, "b": {"longe": 1, "raio": 40, "tr": {"sinceridade": 0.4}}},
     [p(0, "a", lugar={"vai": ["conversar"], "sala": "H"}, pose="escutar_porta"),
      p(1.0, "a", pose="escutar_porta", dur=7, emo={"ansiedade": 0.1}),
      p(2.8, "b", ao="a", perto=1.3),
      p(1.6, "b", "Perdeu alguma coisa aí?", "Tá boa a novela?", "Quer um copo pra ouvir melhor?", ao="a", alto=1),
      p(0.5, "a", "AI! Que susto!", "Eu tava... amarrando o sapato.", "Achei que tinha alguém passando mal!", ao="b", reage="susto", emo={"vergonha": 0.4}, relao={"confianca": -0.08, "respeito": -0.04}),
      p(1.3, "b", "Você tá descalç<o|a>.", "Claro. Muito nobre.", ao="a", reage="riso_preso"),
      fim(1.0, "{b} pegou {a} com o ouvido colado na porta", "{a} jura que não estava ouvindo atrás da porta", tom="engracado"),
      p(0.2, "a", sai=1)], cada=9, dia=4, gente=6, hora=[9, 26])

# ------------------------------------------------------------------ festa e dia seguinte

cena("eu_amo_voces", "Discurso de fim de festa", 1.6, "engracado", 0.48,
     {"a": {"bebado": 0.5, "tr": {"extroversao": 0.8}}, "b": {"raio": 14, "tr": {"empatia": 0.6}, "rel": [["a", "afinidade", 0.6]]}},
     [p(0, "a", "ATENÇÃO! Eu quero falar uma coisa!", "Para o som! PARA O SOM!", alto=1, pose="discursar", dur=9, junta=5, fica=8),
      p(1.4, "a", "Eu amo vocês. TODOS vocês. Até quem votou em mim.", "Vocês são a minha família. Menos dois. Vocês sabem quem são.", alto=1, pose="discursar", dur=6, emo={"euforia": 0.3}),
      p(1.4, "todos", reage=RISO + ["testa"]),
      p(1.4, "b", "Tá bom, tá bom. Vamos beber uma água?", "Desce, vai. Lindo discurso.", ao="a", perto=1.0),
      p(1.4, "a", "Você é a melhor pessoa desse mundo, sabia?", "Eu não tô bêbad[o|a]. O chão é que tá torto.", ao="b", par="abraco", dur=3.0, rel={"afinidade": 0.06}),
      p(2.4, "b", reage="riso_preso", ao="a"),
      fim(0.8, "{a} parou a festa para declarar amor à casa inteira", "Discurso da noite: {a}, com {b} segurando pela cintura")], se=["festa"], cada=5)

cena("derrubou", "Banho de drinque", 1.4, "irritante", 0.4,
     {"a": {"bebado": 0.25, "tr": {"impulsividade": 0.3}}, "b": {"raio": 10, "tr": {"vaidade": 0.4}}},
     {"ini": [
         p(0, "a", ao="b", perto=0.9),
         p(0.6, "a", "Opa!", "Ai, não!", "Ih, molhei!", ao="b", par="copo_na_cara", dur=1.6, efeito="vidro", mundo=["marca:bebida"], alto=1),
         p(0.7, "b", reage="boca_aberta", ao="a", emo={"raiva": 0.15}),
         p(0.6, "todos", reage=CHOQUE),
         p(0.6, "a", "Desculpa! Desculpa! Foi sem querer!", "Eu juro que foi o tapete!", ao="b", reage="testa", emo={"vergonha": 0.3}),
         se("b", 0.5, "ri", "raiva", tr={"paciencia": 0.8, "humor": 0.6, "vaidade": -0.6}, rel=[["a", "afinidade", 0.7]])],
      "ri": [
          p(0, "b", "Tava com calor mesmo.", "Pelo menos era do bom.", ao="a", pose="rir", dur=2.0, rel={"afinidade": 0.03}),
          fim(1.0, "{a} deu um banho de drinque em {b}, e os dois riram", tom="engracado")],
      "raiva": [
          p(0, "b", "Olha a minha roupa! OLHA!", "Sem querer, sei. Justo em mim?", ao="a", alto=1, pose="discutir", dur=2.6, rel={"ressentimento": 0.09, "afinidade": -0.05}),
          p(1.2, "a", reage="recua", ao="b"),
          fim(0.8, "{a} derrubou bebida em {b}, que não acreditou no \"sem querer\""),
          p(0.2, "b", sai=1)]}, se=["festa"], cada=5)

cena("ressaca", "Fala baixo", 1.8, "engracado", 0.3,
     {"a": {"ressaca": 0.3}, "b": {"tr": {"humor": 0.9, "empatia": -0.3}, "longe": 1, "raio": 25}, "c": {"opcional": 1, "longe": 1, "raio": 25, "tr": {"empatia": 0.9}}},
     [p(0, "a", "Fala baixo...", "Quem deixou o sol ligado?", "Eu nunca mais bebo na minha vida.", pose="tapar_ouvidos", dur=4),
      p(1.4, "b", "BOM DIAAAA!", "LEVANTA QUE O DIA TÁ LINDO!", alto=1, ao="a", perto=1.4, efeito="panela", pose="gritar", dur=1.6),
      p(0.7, "a", "Eu te odeio. Eu te odeio tanto.", "Sai de perto de mim.", ao="b", pose="tapar_ouvidos", dur=3, rel={"ressentimento": 0.02}),
      p(1.0, "todos", reage=RISO),
      p(0.9, "b", "Lembra o que você fez ontem? Não? Que pena...", "Quer que eu conte ou espera a edição?", ao="a", reage="riso_preso"),
      p(1.0, "a", "O que eu fiz? O QUE EU FIZ?", "Não me conta. Não quero saber.", ao="b", emo={"vergonha": 0.25, "ansiedade": 0.15}, reage="boca_aberta"),
      p(1.3, "c", "Toma água, vai. E come alguma coisa.", "Deixa quiet<o|a>, gente.", ao="a", perto=1.0, tom="generoso", relao={"afinidade": 0.05}),
      fim(1.0, "Ressaca: {a} pediu silêncio, e {b} trouxe a panela", "O dia seguinte cobrou de {a}, com juros de {b}")], cada=3, hora=[8, 14])

cena("salva_bebado", "Hora de ir para a cama", 1.4, "generoso", 0.36,
     {"a": {"bebado": 0.7}, "b": {"raio": 14, "tr": {"empatia": 1.0, "autocontrole": 0.4}, "rel": [["a", "afinidade", 0.6]]}},
     [p(0, "a", "Tá rodando... tá tudo rodando...", "Eu vou só sentar aqui um pouquinho.", pose="chao", dur=6),
      p(1.4, "b", "Opa, opa. Chega por hoje.", "Me dá esse copo. Agora água.", ao="a", perto=0.9),
      p(1.4, "a", "Você é um anjo. Você tem asa?", "Não conta pra minha mãe.", ao="b", pose="chao", dur=4),
      p(1.4, "b", "Tenho. Vamos, levanta. Devagar.", "Sua mãe tá vendo ao vivo. Vem.", ao="a", reage="riso_preso", relao={"confianca": 0.08, "afinidade": 0.08}, rel={"afinidade": 0.02}),
      p(1.4, "a", ao="b", par="maos_dadas", dur=2.0),
      fim(1.2, "{b} tirou o copo da mão de {a} e levou para a água", "{b} cuidou de {a} no fim da festa")], se=["festa"], cada=4)

cena("farinha", "Guerra de farinha", 0.8, "engracado", 0.4,
     {"a": {"est": "cozinhando", "tr": {"humor": 0.5}}, "b": {"longe": 1, "raio": 12, "tr": {"humor": 0.9, "impulsividade": 0.5}, "rel": [["a", "afinidade", 0.7]]}},
     {"ini": [
         p(0, "b", "Hum, que cheiro bom. O que é isso aqui?", "Precisa de ajuda, chef?", ao="a", perto=1.0),
         p(1.2, "b", "Tem uma coisa no seu rosto. Aqui, ó.", ao="a", pose="arremessar", dur=1.0, mundo=["marca:comida"]),
         p(0.7, "a", reage="boca_aberta", ao="b"),
         p(0.6, "a", "Você. Não. Fez. Isso.", "Ah, você quer farinha?", ao="b", alto=1),
         se("a", 0.6, "guerra", "seca", tr={"humor": 1.0, "organizacao": -0.7, "paciencia": 0.3})],
      "guerra": [
          p(0, "a", pose="arremessar", dur=1.0, ao="b", mundo=["marca:comida", "sujeira:0.15"], efeito="bumbo", emo={"euforia": 0.25}),
          p(0.8, "b", "Para! No cabelo não!", "Trégua! TRÉGUA!", ao="a", pose="rir", dur=3, alto=1, rel={"afinidade": 0.06, "intimidade": 0.05}, relao={"afinidade": 0.06, "intimidade": 0.05}),
          p(0.8, "todos", reage=RISO + ["nega"]),
          fim(1.0, "{a} e {b} transformaram a cozinha em guerra de farinha")],
      "seca": [
          p(0, "a", "Eu tô trabalhando aqui. Limpa.", "Muito engraçado. Agora limpa.", ao="b", pose="cruzar", dur=2, reage="bufa"),
          p(1.0, "b", "Credo, que humor.", "Tá bom, tá bom, foi mal.", ao="a", reage="encolhe"),
          fim(0.8, "{b} brincou com a farinha, e {a} não achou graça", tom="irritante", forca=0.25)]}, cada=9)

cena("vinganca", "O troco", 0.9, "engracado", 0.36,
     {"a": {"tr": {"humor": 0.9, "autocontrole": 0.3}}, "b": {"rel": [["a", "afinidade", 0.6]], "tr": {"autoconfianca": -0.4}, "longe": 1, "raio": 14}},
     [p(0, "a", "Shhh. Ninguém fala nada.", "Agora vocês vão ver.", pose="andar_leve", dur=2, reage="riso_preso"),
      p(1.0, "a", ao="b", perto=0.95, pose="andar_leve"),
      p(0.6, "a", "BUUU!", "AAAAAH!", ao="b", alto=1, susto=1, pose="gritar", dur=1.0),
      p(0.3, "b", "AAAAAAAAI!", "QUE SUSTO, DESGRAÇA!", "Meu coração! MEU CORAÇÃO!", ao="a", alto=1, reage="susto", emo={"medo": 0.35}),
      p(0.8, "a", "Hahaha! Sua cara! A sua cara!", "Um a zero!", pose="rir", dur=3, ao="b", emo={"euforia": 0.2}),
      p(0.8, "todos", reage=RISO),
      p(1.0, "b", "Vai ter volta. Dorme de olho aberto.", "Eu vou te matar. Com carinho, mas vou.", ao="a", reage="riso_preso", rel={"afinidade": 0.03, "intimidade": 0.03}),
      fim(1.0, "{a} deu um susto em {b} que a casa inteira ouviu", "Susto do dia: {b} pulou, {a} chorou de rir")], salas="SKJABGEHW", cada=6)

cena("oracao", "Agradecer antes de comer", 0.8, "calmo", 0.24,
     {"a": {"tr": {"empatia": 0.5, "consistencia_moral": 0.7}}, "b": {"raio": 14}},
     [p(0, "a", "Antes de todo mundo comer, posso falar uma coisa?", "Dá a mão, gente. Rapidinho.", alto=1, junta=6, pose_junta="ouvir", fica=6),
      p(2.0, "a", "Obrigad[o|a] por essa comida e por quem fez.", "Que ninguém aqui esqueça de onde veio.", "Que amanhã a gente ainda consiga sentar junto.", pose="reverencia", dur=2.4),
      p(1.8, "b", "Amém. Agora passa o arroz.", "Amém!", ao="a", reage="sorriso"),
      p(0.8, "todos", reage=["concorda", "sorriso", "mao_peito"], emo={"felicidade": 0.06}, nec=None),
      fim(0.8, "{a} pediu um minuto de gratidão antes do almoço")], salas="JKS", cada=9, se=["refeicao"], gente=6)

cena("voto_vespera", "Véspera", 1.4, "estranho", 0.4,
     {"a": {"tr": {"inseguranca": 0.8}, "emo": {"ansiedade": 0.8}}, "b": {"rel": [["a", "confianca", 0.7]], "raio": 12}},
     {"ini": [
         p(0, "a", "Olha no meu olho: você vai votar em mim?", "Me fala a verdade. Eu tô na sua lista?", ao="b", perto=0.95),
         p(1.2, "b", ao="a", reage="engole"),
         se("b", 0.6, "nao_vou", "enrola", rel=[["a", "afinidade", 0.8], ["a", "lealdade", 0.6]], tr={"sinceridade": 0.3}, espera=1.2)],
      "nao_vou": [
          p(0, "b", "Não. E se alguém for, eu te aviso.", "Você é a última pessoa em quem eu votaria.", ao="a", relao={"confianca": 0.08, "lealdade": 0.05}),
          p(1.2, "a", "Precisava ouvir isso.", "Tá. Eu acredito.", ao="b", par="abraco", dur=2.6, emo={"alivio": 0.35}),
          fim(2.2, "{a} perguntou na cara, e {b} garantiu que não vota", tom="carinhoso", forca=0.36)],
      "enrola": [
          p(0, "b", "Voto é secreto, né?", "Eu ainda tô pensando...", "Que pergunta é essa, do nada?", ao="a", reage="desvia"),
          p(1.2, "a", "Entendi. Já respondeu.", "Era só isso que eu queria saber.", ao="b", rel={"confianca": -0.12, "ressentimento": 0.05}, emo={"ansiedade": 0.25}),
          fim(1.0, "{a} perguntou o voto de {b} e não gostou da resposta", tom="irritante", forca=0.5),
          p(0.2, "a", sai=1)]}, cada=5, dia=5, se=["voto"])


def limpa(o):
    if isinstance(o, dict):
        return {k: limpa(v) for k, v in o.items() if v is not None and not (k in ("alto", "susto") and v == 0) and not (k == "efeito" and v == "")}
    if isinstance(o, list):
        return [limpa(x) for x in o]
    return o


def main():
    aqui = os.path.dirname(os.path.abspath(__file__))
    destino = os.path.join(aqui, "..", "..", "data", "reality", "situacoes.json")
    cenas = [limpa(c) for c in CENAS]
    vistos = set()
    for c in cenas:
        assert c["id"] not in vistos, c["id"]
        vistos.add(c["id"])
        papeis = set(c["papeis"]) | {"todos"}
        for ramo, l in c["passos"].items():
            for x in l:
                for k in ("q", "ao"):
                    assert x.get(k, "todos") in papeis, (c["id"], ramo, x)
                if "se" in x:
                    assert x["sim"] in c["passos"] and x["nao"] in c["passos"], (c["id"], ramo)
                    assert l[-1] is x, (c["id"], ramo, "desvio no meio")
    with open(destino, "w", encoding="utf-8") as f:
        json.dump({"cenas": cenas}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    falas = sum(len(x.get("fala", [])) for c in cenas for l in c["passos"].values() for x in l)
    print(len(cenas), "situações,", sum(len(c["passos"]) for c in cenas), "caminhos,", falas, "falas")


if __name__ == "__main__":
    main()
