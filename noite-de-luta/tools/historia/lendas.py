# -*- coding: utf-8 -*-
"""As lendas feitas à mão do Noite de Luta (antes de 2027).

Cada lenda: nome, apelido, país, cidade, cultura do nome (cu) e etnia do rosto (et), nascimento,
categoria, arte de base e a segunda, físico, cartel (vitórias, derrotas, empates, sem resultado)
com o método das vitórias (kw: nocaute, finalização, decisão) e das derrotas (kl), estreia e
aposentadoria ("dyn": o fim depende de quando a linhagem do mundo gerado começa), nível no auge,
traços de personalidade, popularidade e a biografia em frases curtas.

Tudo inventado: nenhum lutador de verdade.
"""

L = {}


def lenda(key, nome, sobrenome, apelido, pais, cidade, cu, et, nasc, div, base, base2, alt, env,
          rec, kw, kl, estreia, fim, nivel, tracos=(), pop=70, bio=(), canhoto=False, ativo=False,
          sexo="m", familia_primeiro=False, pot=0, amador=None):
    assert key not in L, key
    L[key] = {
        "n": nome, "s": sobrenome, "a": apelido, "p": pais, "c": cidade, "cu": cu, "et": et,
        "nasc": nasc, "div": div, "base": base, "base2": base2, "alt": alt, "env": env,
        "rec": list(rec), "kw": list(kw), "kl": list(kl), "estreia": estreia, "fim": fim,
        "nivel": nivel, "tracos": list(tracos), "pop": pop, "bio": list(bio), "canhoto": canhoto,
        "ativo": ativo, "sexo": sexo, "ff": familia_primeiro, "pot": pot, "amador": amador,
    }


# --- Os torneios sem categoria (1993-1996) ---------------------------------------------------

lenda("arruda", "Rodolfo", "Arruda", "Magrelo", "BRA", "Rio de Janeiro", "br", "eur", [1966, 4], "M84",
      "bjj", "judo", 180, 182, [13, 2, 1, 0], [1, 12, 0], [0, 0, 2], 1991, 2000, 80,
      ["humilde", "frio"], 92, [
          "Faixa-preta de jiu-jítsu de uma família de professores da Zona Sul do Rio.",
          "Pesava 79 kg quando ganhou o primeiro torneio, contra homens de 120. Venceu três dos cinco primeiros sem dar um soco.",
          "Na final do quarto torneio apanhou por quinze minutos e encaixou um triângulo. É a luta mais vista do arquivo da liga.",
          "Abriu academias em três continentes; boa parte dos campeões de jiu-jítsu da liga treinou com um aluno dele.",
      ])
lenda("hollister", "Buck", "Hollister", "Roughneck", "USA", "Tulsa", "us", "nor", [1964, 9], "M120",
      "wrestling", "boxe", 188, 190, [9, 6, 0, 0], [7, 0, 2], [2, 3, 1], 1992, 1998, 66,
      ["encrenqueiro", "guerreiro"], 55, [
          "Peão de plataforma de petróleo em Oklahoma que se inscreveu no terceiro torneio por causa do prêmio.",
          "Ganhou a noite de luva de couro de trabalho na mão direita, porque a outra tinha rasgado no aquecimento.",
      ])
lenda("varga", "Kenny", "Varga", "Hooks", "USA", "Sacramento", "us", "eur", [1967, 2], "M93",
      "catch", "wrestling", 183, 185, [21, 9, 2, 0], [3, 15, 3], [4, 2, 3], 1993, 2003, 72,
      ["disciplinado", "frio"], 52, [
          "Filho de imigrantes húngaros, aprendeu catch wrestling numa garagem de Sacramento com um velho lutador de circo.",
          "Ganhou o quinto torneio com três chaves de calcanhar na mesma noite.",
          "Foi o primeiro a dizer na TV que o lutador do futuro precisaria saber tudo: socar, derrubar e finalizar.",
      ])
lenda("mazur", "Leszek", "Mazur", "Niedźwiedź", "POL", "Gdańsk", "pl", "slv", [1968, 1], "M120",
      "greco", "boxe", 190, 192, [14, 7, 0, 0], [6, 1, 7], [3, 2, 2], 1994, 2002, 71,
      ["disciplinado", "guerreiro"], 60, [
          "Reserva da seleção polonesa de greco-romana que trabalhava de estivador no porto de Gdańsk.",
          "Ganhou o sétimo torneio e disputou o primeiro cinturão de pesos-pesados da história da liga, em 1997.",
          "Voltou para a Polônia e fundou a academia que formou a primeira geração de lutadores do país.",
      ])
lenda("pruitt", "Duane", "Pruitt", "Iron Horse", "USA", "Columbus", "us", "nor", [1966, 7], "M120",
      "wrestling", "boxe", 185, 188, [16, 7, 0, 0], [11, 0, 5], [4, 1, 2], 1995, 2001, 79,
      ["disciplinado", "guerreiro"], 80, [
          "Luta livre olímpica em Ohio; trocou o tatame pela jaula para pagar a hipoteca da fazenda da família.",
          "Inventou o que hoje se chama ground and pound: derrubava, montava e batia até o árbitro entrar.",
          "Primeiro campeão dos pesados, em 1997, no mesmo ano em que a liga criou as categorias de peso.",
      ])

# --- Pesados (M120) -----------------------------------------------------------------------------

lenda("verbeek", "Remco", "Verbeek", "De Hamer", "NED", "Amsterdã", "nl", "nor", [1970, 11], "M120",
      "dutch_kb", "judo", 196, 201, [19, 7, 0, 0], [15, 1, 3], [3, 3, 1], 1996, 2006, 81,
      ["mercenario", "frio"], 76, [
          "Campeão europeu de kickboxing que veio para a jaula com 27 anos e sem saber cair.",
          "Nocauteou Duane Pruitt com um chute alto em 41 segundos e virou o primeiro campeão estrangeiro da liga.",
          "Brigou por dinheiro e foi lutar no Japão com o cinturão na mala; a liga tirou o título dele em 1999.",
      ])
lenda("novak", "Gus", "Novak", "Bohemian", "USA", "Omaha", "us", "slv", [1971, 5], "M120",
      "wrestling", "", 191, 193, [13, 8, 0, 0], [8, 1, 4], [3, 3, 2], 1996, 2005, 74,
      ["humilde", "guerreiro"], 48, [
          "Neto de tchecos, lutou wrestling universitário em Nebraska e dava aula de educação física numa escola rural.",
          "Ganhou o cinturão vago em 1999 e só largou o emprego de professor depois da segunda defesa.",
      ])
lenda("figueira", "Josué", "Figueira", "Trator", "BRA", "Curitiba", "br", "eur", [1972, 3], "M120",
      "bjj", "wrestling", 191, 194, [22, 7, 1, 0], [6, 11, 5], [3, 1, 3], 1995, 2009, 82,
      ["humilde", "guerreiro"], 78, [
          "Cresceu carregando saco de cimento na obra do pai, em Curitiba, e chegou ao jiu-jítsu aos 17 anos.",
          "Pegou o cinturão com uma kimura em Gus Novak e defendeu duas vezes sem perder um round.",
          "A revanche de cinco rounds contra Viktor Saveliev, em 2004, é a luta que os dois chamam de a mais dura da vida.",
      ])
lenda("boone", "Tyrell", "Boone", "Big T", "USA", "Detroit", "us", "afr", [1974, 8], "M120",
      "boxe", "wrestling", 193, 203, [17, 9, 0, 0], [13, 0, 4], [4, 3, 2], 1999, 2008, 77,
      ["falastrao", "showman"], 66, [
          "Peso-pesado do boxe amador de Detroit que mudou de esporte depois de duas derrotas na seletiva olímpica.",
          "Nocauteou Josué Figueira no segundo round, em 2002, e anunciou a luta seguinte com o microfone ainda quente.",
      ])
lenda("saveliev", "Viktor", "Saveliev", "Medved", "RUS", "Stary Oskol", "ru", "slv", [1975, 9], "M120",
      "combat_sambo", "judo", 183, 186, [32, 3, 0, 1], [11, 16, 5], [2, 0, 1], 1998, 2012, 90,
      ["humilde", "frio"], 88, [
          "Campeão mundial de sambo de combate, filho de metalúrgico de uma cidade do interior da Rússia.",
          "Ficou quase oito anos sem perder e defendeu o cinturão quatro vezes contra gente vinte quilos mais pesada.",
          "Treinava num ginásio sem aquecimento e voltava para casa de trem depois de cada noite de cinturão.",
          "Ninguém lembra dele levantando a voz. A filha, Polina, segue o mesmo caminho no sambo.",
      ])
lenda("okonkwo", "Chidi", "Okonkwo", "Iroko", "NGA", "Lagos", "ng", "afr", [1978, 2], "M120",
      "boxe", "wrestling", 195, 206, [14, 6, 0, 0], [12, 0, 2], [3, 2, 1], 2002, 2012, 80,
      ["showman", "guerreiro"], 70, [
          "Saiu de Lagos aos 19 anos com uma bolsa de futebol americano numa faculdade do Texas.",
          "Um cruzado de direita aos 2:10 do primeiro round acabou com sete anos de invencibilidade de Viktor Saveliev.",
          "Primeiro campeão africano da liga; voltou a Lagos com o cinturão e parou o trânsito da cidade.",
      ])
lenda("brennan", "Wade", "Brennan", "The Wall", "USA", "Duluth", "us", "nor", [1980, 6], "M120",
      "folkstyle", "boxe", 193, 196, [19, 4, 0, 0], [12, 1, 6], [3, 0, 1], 2004, 2016, 87,
      ["disciplinado", "guerreiro"], 74, [
          "Wrestler universitário de Minnesota com o cardio de um peso-leve e 115 quilos de pressão.",
          "Primeiro bicampeão dos pesados: perdeu o cinturão para Juliano Cavalcanti e foi buscar de volta em cinco rounds.",
          "Hoje é bombeiro voluntário em Duluth e treina a seleção estadual de wrestling.",
      ])
lenda("cavalcanti", "Juliano", "Cavalcanti", "Mamute", "BRA", "Salvador", "br", "mix", [1983, 1], "M120",
      "boxe", "bjj", 193, 198, [22, 8, 0, 0], [15, 3, 4], [4, 0, 4], 2005, 2019, 84,
      ["humilde", "showman"], 82, [
          "Vendia picolé na praia de Itapuã e aprendeu a boxear numa academia de bairro em troca de faxina.",
          "Nocauteou Wade Brennan em 64 segundos e virou o primeiro brasileiro campeão dos pesados.",
          "As três lutas com Brennan venderam mais de três milhões de pay-per-views somadas.",
      ])
lenda("juric", "Tomislav", "Jurić", "Kobra", "CRO", "Split", "hr", "bal", [1982, 4], "M120",
      "kickboxing", "greco", 194, 199, [23, 6, 0, 1], [17, 2, 4], [3, 1, 2], 2006, 2018, 84,
      ["frio", "disciplinado"], 72, [
          "Ex-policial de Split que lutava kickboxing nos fins de semana até a liga ligar.",
          "Defendeu o cinturão três vezes com o mesmo chute alto de canhota que o fez campeão.",
      ], canhoto=True)
lenda("pike", "Garrett", "Pike", "Ironside", "USA", "Cleveland", "us", "nor", [1984, 8], "M120",
      "wrestling", "boxe", 193, 203, [20, 4, 0, 0], [13, 1, 6], [2, 1, 1], 2010, 2021, 85,
      ["humilde", "disciplinado"], 70, [
          "Metalúrgico em Cleveland, chegou à liga com 26 anos e um cartel feito em ginásio de escola.",
          "Nocauteou Tomislav Jurić em 54 segundos e defendeu o cinturão duas vezes sem nunca trocar de academia.",
      ])
lenda("ngassa", "Samuel", "Ngassa", "Le Lion", "FRA", "Paris", "cm", "afr", [1987, 3], "M120",
      "boxe", "judo", 193, 211, [18, 3, 0, 0], [15, 0, 3], [2, 0, 1], 2012, "dyn", 88,
      ["humilde", "frio"], 84, [
          "Nasceu em Douala e chegou a Paris aos 22 anos; dormiu meses no chão de uma academia de boxe em Saint-Denis.",
          "Tem o soco mais forte já medido pela liga num treino aberto.",
          "Primeiro campeão francês da história da liga, ao nocautear Garrett Pike no primeiro round.",
      ])

# --- Meio-pesados (M93) -------------------------------------------------------------------------

lenda("morioka", "Kenji", "Morioka", "Hayabusa", "JPN", "Yokohama", "jp", "eas", [1969, 10], "M93",
      "catch", "judo", 180, 183, [25, 12, 2, 0], [4, 17, 4], [5, 2, 5], 1992, 2006, 76,
      ["humilde", "frio"], 62, [
          "Lutador de shoot wrestling de Yokohama que aprendeu a finalizar nos dojôs de luta profissional.",
          "Ganhou o primeiro cinturão dos meio-pesados com uma chave de calcanhar e voltou para o Japão seis meses depois.",
          "O filho, Kenta, estreou no amador em 2026.",
      ])
lenda("corrigan", "Lance", "Corrigan", "The Outlaw", "USA", "Huntington Beach", "us", "cel", [1975, 1], "M93",
      "wrestling", "boxe", 188, 193, [18, 9, 1, 0], [10, 3, 5], [5, 2, 2], 1997, 2009, 81,
      ["falastrao", "encrenqueiro"], 84, [
          "Lutador universitário de Huntington Beach que vestia camiseta com ofensa ao adversário na pesagem.",
          "Defendeu o cinturão cinco vezes e virou o primeiro astro de pay-per-view da liga.",
          "Brigou com Walter Brandt por dinheiro durante uma década; hoje os dois dividem camarote.",
      ])
lenda("delaney", "Hank", "Delaney", "Captain", "USA", "Portland", "us", "cel", [1963, 6], "M93",
      "greco", "boxe", 188, 190, [16, 9, 0, 0], [6, 1, 9], [5, 2, 2], 1997, 2007, 76,
      ["disciplinado", "humilde"], 70, [
          "Medalhista olímpico de greco-romana que começou no MMA aos 34 anos, por curiosidade.",
          "Aos 39 anos anulou Lance Corrigan por cinco rounds e virou o campeão mais velho da história da liga.",
      ])
lenda("hutchins", "Clay", "Hutchins", "The Reaper", "USA", "Santa Bárbara", "us", "nor", [1972, 12], "M93",
      "kickboxing", "wrestling", 188, 193, [21, 8, 0, 0], [16, 1, 4], [5, 1, 2], 1998, 2008, 83,
      ["showman", "frio"], 90, [
          "Kickboxer de moicano e cara fechada que só pensava em nocaute.",
          "Quatro defesas seguidas, todas por nocaute, fizeram dele o rosto da era do reality show.",
          "Nocauteou Lance Corrigan duas vezes; a segunda foi a noite em que as arenas começaram a lotar.",
      ])
lenda("paixao", "Rogério", "Paixão", "Monstro", "BRA", "Londrina", "br", "mix", [1977, 5], "M93",
      "muay_thai", "bjj", 185, 190, [26, 10, 1, 0], [18, 4, 4], [5, 2, 3], 1997, 2014, 84,
      ["guerreiro", "showman"], 80, [
          "Cria de uma academia de muay thai de Londrina famosa pelos treinos de sparring sem dó.",
          "Pisou em quem estava no chão no Japão por cinco anos antes de chegar à liga, onde isso era proibido.",
          "Nocauteou Clay Hutchins em 2007 e levou o cinturão dos meio-pesados para o Paraná.",
      ])
lenda("ishizaki", "Takeshi", "Ishizaki", "Samurai", "JPN", "Osaka", "jp", "eas", [1979, 7], "M93",
      "karate", "sambo", 185, 188, [17, 5, 0, 0], [8, 2, 7], [3, 1, 1], 2001, 2014, 82,
      ["disciplinado", "frio"], 64, [
          "Filho de mestre de caratê shotokan de Osaka; luta de lado, entra e sai antes de o adversário reagir.",
          "Ganhou cinco rounds de Rogério Paixão em 2008 sem nunca deixar o brasileiro encostar nele.",
      ])
lenda("okafor", "Desmond", "Okafor", "D-Train", "USA", "Atlanta", "ng", "afr", [1979, 9], "M93",
      "wrestling", "boxe", 185, 191, [20, 6, 0, 0], [9, 2, 9], [3, 1, 2], 2003, 2014, 82,
      ["falastrao", "disciplinado"], 72, [
          "Filho de nigerianos em Atlanta, lutou wrestling universitário e passou pelo reality show da liga.",
          "Campeão em 2009, perdeu o cinturão para um garoto de 23 anos que tinha sido parceiro de treino dele.",
      ])
lenda("wells", "Darius", "Wells", "The Prodigy", "USA", "Rochester", "us", "afr", [1987, 7], "M93",
      "wrestling", "muay_thai", 193, 215, [27, 1, 0, 1], [11, 8, 8], [0, 0, 1], 2008, 2022, 93,
      ["frio", "encrenqueiro"], 92, [
          "Aos 23 anos virou o campeão mais novo da história da liga, com uma joelhada voadora no terceiro round.",
          "Nove defesas e uma única derrota na carreira, numa decisão num evento regional quando tinha 21 anos.",
          "Pego duas vezes no antidoping: perdeu o cinturão no escritório, nunca no octógono.",
          "Até hoje a pergunta de bar: ele foi o maior de todos?",
      ])
lenda("majewski", "Krzysztof", "Majewski", "Kowal", "POL", "Cieszyn", "pl", "slv", [1983, 6], "M93",
      "kickboxing", "", 190, 193, [27, 9, 0, 0], [18, 2, 7], [3, 2, 4], 2005, 2021, 83,
      ["humilde", "guerreiro"], 70, [
          "Trabalhou de ferreiro na oficina do pai em Cieszyn até os 25 anos; daí o apelido.",
          "Perdeu para Darius Wells em 2015, esperou o cinturão ficar vago e ganhou a disputa aos 34 anos.",
      ])
lenda("albuquerque", "Cícero", "Albuquerque", "Sertão", "BRA", "Juazeiro do Norte", "br", "mix", [1979, 2], "M93",
      "bjj", "luta_livre", 186, 192, [34, 12, 0, 0], [8, 21, 5], [5, 2, 5], 2000, "dyn", 82,
      ["humilde", "guerreiro"], 86, [
          "Vendedor de rapadura na feira de Juazeiro do Norte, aprendeu jiu-jítsu num projeto social aos 15 anos.",
          "Perdeu duas disputas de cinturão, rodou o mundo em eventos pequenos e voltou à liga com 37 anos.",
          "Aos 40, depois de 19 anos de carreira, finalizou Krzysztof Majewski num triângulo e chorou no octógono.",
      ])

# --- Médios (M84) -------------------------------------------------------------------------------

lenda("wheeler", "Bobby", "Wheeler", "Bulldog", "USA", "Des Moines", "us", "nor", [1974, 3], "M84",
      "wrestling", "", 180, 183, [12, 6, 0, 0], [4, 2, 6], [2, 3, 1], 1997, 2004, 72,
      ["disciplinado", "humilde"], 40, [
          "Campeão estadual de wrestling em Iowa e o primeiro dono do cinturão dos médios.",
      ])
lenda("brandao", "Edvaldo", "Brandão", "Carcará", "BRA", "Recife", "br", "mix", [1970, 8], "M84",
      "bjj", "judo", 182, 186, [18, 6, 1, 0], [3, 13, 2], [2, 1, 3], 1994, 2006, 80,
      ["humilde", "frio"], 72, [
          "Pernambucano faixa-preta da primeira turma que Rodolfo Arruda formou no Recife.",
          "Finalizou Bobby Wheeler com um mata-leão e defendeu o cinturão uma vez antes de ir para o Japão, atrás de bolsas três vezes maiores.",
          "Hoje dá aula no Recife. O filho, Davi, é faixa-marrom e quer estrear no profissional.",
      ])
lenda("kincaid", "Travis", "Kincaid", "The Saint", "USA", "Norman", "us", "nor", [1973, 11], "M84",
      "wrestling", "bjj", 185, 188, [24, 9, 0, 0], [7, 8, 9], [4, 2, 3], 1996, 2008, 78,
      ["humilde", "disciplinado"], 52, [
          "Filho de pastor em Oklahoma, nunca falou palavrão numa entrevista em doze anos de carreira.",
          "Campeão em 2003, perdeu o cinturão para Liam Harcourt e a revanche também.",
      ])
lenda("harcourt", "Liam", "Harcourt", "Gunner", "ENG", "Manchester", "en", "nor", [1977, 4], "M84",
      "kickboxing", "wrestling", 185, 190, [22, 8, 0, 0], [12, 2, 8], [3, 1, 4], 1999, 2013, 81,
      ["falastrao", "showman"], 76, [
          "Torcedor fanático de futebol de Manchester que aprendeu kickboxing num clube de bairro.",
          "Primeiro campeão inglês da liga, em 2004, e o primeiro a lotar uma arena em Londres.",
          "Perdeu o cinturão para Valdir Sarmento numa joelhada no clinch que virou vinheta de transmissão.",
      ])
lenda("sarmento", "Valdir", "Sarmento", "Índio", "BRA", "Belém", "br", "and", [1975, 4], "M84",
      "muay_thai", "bjj", 188, 197, [34, 9, 0, 1], [22, 6, 6], [4, 2, 3], 1997, 2016, 94,
      ["showman", "frio"], 96, [
          "Paraense que aprendeu muay thai num galpão de Belém e chegou à liga com 31 anos, depois de rodar o Japão e a Inglaterra.",
          "Dez defesas seguidas e sete anos de cinturão: o reinado mais longo de um peso-médio.",
          "Lutava de braços abaixados, provocando. A joelhada no clinch que tirou o título de Liam Harcourt é ensinada em academia até hoje.",
          "Perdeu o cinturão aos 38 anos para um wrestler de Long Island que ninguém levava a sério.",
      ])
lenda("sullivan", "Nate", "Sullivan", "All-American", "USA", "Long Island", "us", "cel", [1984, 6], "M84",
      "wrestling", "boxe", 188, 198, [15, 5, 0, 0], [8, 2, 5], [3, 0, 2], 2008, 2020, 85,
      ["disciplinado", "humilde"], 68, [
          "Wrestler de Long Island que lavava louça num restaurante de frutos do mar até a segunda luta na liga.",
          "Nocauteou Valdir Sarmento no segundo round, em 2013, e fechou o reinado mais longo dos médios.",
      ])
lenda("whitfield", "Brodie", "Whitfield", "The Croc", "AUS", "Brisbane", "en", "nor", [1988, 11], "M84",
      "kickboxing", "wrestling", 183, 188, [26, 9, 0, 0], [12, 3, 11], [4, 1, 4], 2008, None, 79,
      ["guerreiro", "humilde"], 70, [
          "Salva-vidas da Gold Coast que entrou no kickboxing para perder peso e não saiu mais.",
          "Primeiro australiano campeão da liga, em 2015, ao nocautear Nate Sullivan no primeiro round.",
          "Aos 38 anos, ainda luta para ter mais uma chance pelo cinturão.",
      ], ativo=True)
lenda("mensah", "Kwame", "Mensah", "The Ghost", "ENG", "Londres", "gh", "afr", [1990, 7], "M84",
      "kickboxing", "taekwondo", 193, 203, [23, 4, 0, 0], [15, 1, 7], [2, 0, 2], 2012, None, 84,
      ["showman", "frio"], 86, [
          "Nasceu em Kumasi e foi para Londres aos 11 anos; aprendeu a lutar com vídeos de kickboxing japonês.",
          "Dança na entrada, provoca de braços soltos e quase nunca é acertado em cheio.",
          "Campeão em 2017, perdeu o cinturão para Ruslan Mutaliev depois de 25 minutos no chão e quer a revanche desde então.",
      ], ativo=True)
lenda("mutaliev", "Ruslan", "Mutaliev", "Volk", "RUS", "Grozny", "chech", "cau", [1986, 2], "M84",
      "wrestling", "combat_sambo", 185, 190, [24, 2, 0, 0], [6, 9, 9], [1, 0, 1], 2009, "dyn", 87,
      ["disciplinado", "humilde"], 72, [
          "Campeão europeu júnior de luta livre em Grozny, treinou anos na Polônia antes de chegar à liga.",
          "Tirou o cinturão de Kwame Mensah com 25 minutos de controle por cima e não deu entrevista depois.",
      ])

# --- Meio-médios (M77) --------------------------------------------------------------------------

lenda("lasko", "Cody", "Lasko", "Ironman", "USA", "Cedar Rapids", "us", "slv", [1970, 2], "M77",
      "wrestling", "boxe", 178, 180, [29, 7, 2, 0], [10, 9, 10], [3, 2, 2], 1995, 2006, 80,
      ["disciplinado", "guerreiro"], 60, [
          "Fundador de uma das primeiras academias de MMA do Meio-Oeste americano, num galpão de Cedar Rapids.",
          "Primeiro campeão dos meio-médios: quatro defesas e meia dúzia de campeões formados na academia dele.",
      ])
lenda("duarte", "Marcelo", "Duarte", "Malandro", "BRA", "Rio de Janeiro", "br", "mix", [1976, 9], "M77",
      "bjj", "capoeira", 178, 182, [16, 9, 1, 0], [4, 9, 3], [3, 3, 3], 1997, 2008, 77,
      ["showman", "preguicoso"], 58, [
          "Capoeirista do Morro dos Macacos que virou faixa-preta de jiu-jítsu aos 20 anos.",
          "Tirou o cinturão de Cody Lasko com uma chave de braço e perdeu na primeira defesa, seis meses depois.",
      ])
lenda("tolliver", "Jesse", "Tolliver", "Country Strong", "USA", "Peoria", "us", "nor", [1973, 10], "M77",
      "folkstyle", "", 175, 178, [41, 9, 0, 0], [17, 12, 12], [3, 4, 2], 1998, 2011, 86,
      ["disciplinado", "humilde"], 80, [
          "Filho de fazendeiro de Illinois que levantava fardo de feno antes do treino e ainda conserta trator nas férias.",
          "Cinco defesas seguidas, perdeu o cinturão e foi buscar de volta: sete defesas no total.",
          "Prendia o adversário contra a grade e só soltava quando o árbitro mandava.",
      ])
lenda("kahale", "Kainoa", "Kahale", "Big Island", "USA", "Hilo", "pac", "pac", [1979, 12], "M70",
      "bjj", "boxe", 175, 178, [16, 10, 2, 0], [7, 6, 3], [3, 1, 6], 2001, 2014, 86,
      ["preguicoso", "frio"], 82, [
          "Faixa-preta de jiu-jítsu em três anos e campeão mundial de kimono aos 21: o havaiano que nunca precisou de plano B.",
          "Ganhou o cinturão dos meio-médios subindo de categoria e foi embora numa briga de contrato meses depois.",
          "Voltou para os leves e fez três defesas; os fãs juram que ele mal treinava.",
      ])
lenda("lavallee", "Étienne", "Lavallée", "Le Patron", "CAN", "Montreal", "fr", "eur", [1981, 5], "M77",
      "kyokushin", "wrestling", 178, 193, [26, 2, 0, 0], [8, 6, 12], [2, 0, 0], 2002, 2013, 94,
      ["disciplinado", "frio"], 94, [
          "Faxineiro de madrugada e caratê de manhã: o quebequense pagou os primeiros treinos limpando o ginásio onde treinava.",
          "Nove defesas seguidas e quase nenhum round perdido em seis anos.",
          "Perdeu o cinturão uma vez, para um azarão de 10 para 1, e passou dois anos sem conseguir assistir à luta.",
          "Devolveu o cinturão em 2013, depois de uma decisão dividida, e nunca mais lutou. O sobrinho, Gabriel, estreia no amador.",
      ])
lenda("russo", "Nicky", "Russo", "Jersey", "USA", "Newark", "it", "med", [1974, 6], "M77",
      "bjj", "boxe", 170, 173, [11, 7, 0, 0], [4, 5, 2], [2, 2, 3], 2000, 2010, 74,
      ["falastrao", "guerreiro"], 66, [
          "Faixa-preta de Nova Jersey que ganhou a vaga para a disputa num reality show de veteranos.",
          "Azarão de 10 para 1, acertou uma direita atrás da orelha de Étienne Lavallée e o ginásio veio abaixo.",
      ])
lenda("brannigan", "Jake", "Brannigan", "Ox", "USA", "Amarillo", "us", "cel", [1983, 9], "M77",
      "wrestling", "boxe", 178, 183, [18, 6, 0, 0], [12, 0, 6], [3, 0, 3], 2007, 2018, 84,
      ["guerreiro", "preguicoso"], 58, [
          "Bicampeão universitário de wrestling no Texas com a mão pesada de um peso-médio.",
          "Perdeu para Étienne Lavallée numa dividida que ninguém aceitou e ganhou o cinturão vago quatro meses depois.",
      ])
lenda("prentiss", "Jamal", "Prentiss", "The Sniper", "USA", "St. Louis", "us", "afr", [1982, 4], "M77",
      "wrestling", "boxe", 175, 188, [20, 6, 1, 0], [9, 2, 9], [2, 1, 3], 2009, 2021, 85,
      ["frio", "mercenario"], 62, [
          "Wrestler All-American em Missouri; espera de guarda alta e explode com um cruzado de direita.",
          "Quatro defesas em quatro anos e uma briga pública com a liga por bolsa a cada renovação.",
      ])
lenda("adeyemi", "Babatunde", "Adeyemi", "Nightmare", "NGA", "Auchi", "ng", "afr", [1987, 5], "M77",
      "wrestling", "boxe", 183, 193, [21, 1, 0, 0], [9, 1, 11], [0, 1, 0], 2012, "dyn", 89,
      ["disciplinado", "humilde"], 76, [
          "Lutou wrestling pela Nigéria no Mundial júnior e ganhou bolsa numa universidade do Nebraska.",
          "Tirou o cinturão de Jamal Prentiss com cinco rounds de pressão e não perdeu um round em dois anos de reinado.",
      ])

# --- Leves (M70) --------------------------------------------------------------------------------

lenda("galvin", "Tommy", "Galvin", "The Kid", "USA", "Davenport", "us", "cel", [1975, 12], "M70",
      "wrestling", "boxe", 170, 170, [22, 14, 1, 0], [11, 3, 8], [6, 3, 5], 1998, 2012, 74,
      ["mercenario", "guerreiro"], 50, [
          "Primeiro campeão dos leves, em 2001, com 25 anos e um emprego de carteiro em Davenport.",
          "Brigou por dinheiro, foi tentar o boxe e deixou a categoria quatro anos sem dono.",
      ])
lenda("kettering", "Ross", "Kettering", "Mule", "USA", "St. Cloud", "us", "nor", [1973, 8], "M70",
      "wrestling", "", 168, 170, [33, 4, 1, 0], [8, 12, 13], [1, 2, 1], 1999, 2010, 80,
      ["disciplinado", "preguicoso"], 46, [
          "O homem mais forte da categoria: supino de 180 quilos pesando 70.",
          "Campeão em 2006, perdeu o título no escritório depois de um esteroide no exame da comissão.",
      ])
lenda("lazzaro", "Robbie", "Lazzaro", "Rocky", "USA", "Toms River", "it", "med", [1981, 10], "M70",
      "wrestling", "boxe", 168, 173, [23, 7, 1, 0], [8, 4, 11], [2, 1, 4], 2005, 2019, 84,
      ["guerreiro", "humilde"], 76, [
          "Baixinho de Nova Jersey que lutava contra homens bem maiores e sempre levantava.",
          "Caído três vezes no primeiro round, levantou e nocauteou Grady Malone no quarto. A luta abre todo vídeo da categoria.",
      ])
lenda("tran", "Marcus", "Tran", "Ninja", "USA", "Houston", "vn", "sea", [1983, 11], "M70",
      "taekwondo", "wrestling", 175, 178, [22, 6, 0, 0], [6, 6, 10], [2, 1, 3], 2006, 2017, 83,
      ["humilde", "disciplinado"], 66, [
          "Filho de refugiados vietnamitas em Houston, faixa-preta de taekwondo aos 12 e wrestler no colégio.",
          "Tirou o cinturão de Robbie Lazzaro por decisão e ganhou a revanche por uma dividida.",
      ])
lenda("villasenor", "Héctor", "Villaseñor", "El Toro", "MEX", "Guadalajara", "mx", "lat", [1985, 3], "M70",
      "boxe", "bjj", 175, 180, [21, 6, 0, 0], [11, 6, 4], [2, 2, 2], 2006, 2022, 83,
      ["guerreiro", "showman"], 80, [
          "Boxeador amador de Guadalajara que conheceu o jiu-jítsu num ginásio de San Diego.",
          "Primeiro campeão mexicano da liga, com uma guilhotina em Marcus Tran em 2013.",
      ])
lenda("nogara", "Wellington", "Nogara", "Pitbull", "BRA", "Niterói", "br", "eur", [1984, 7], "M70",
      "muay_thai", "bjj", 175, 180, [27, 10, 0, 0], [12, 9, 6], [3, 3, 4], 2004, 2020, 82,
      ["guerreiro", "falastrao"], 72, [
          "Filho de pescador em Niterói, aprendeu a lutar na rua antes de ver uma academia.",
          "Campeão em 2015, perdeu o cinturão em Nova York para Cian Doherty, na noite em que o irlandês virou duplo campeão.",
      ])
lenda("doherty", "Cian", "Doherty", "The Wolf", "IRL", "Dublin", "ie", "cel", [1988, 7], "M70",
      "boxe", "karate", 175, 188, [22, 6, 0, 0], [19, 1, 2], [1, 4, 1], 2008, None, 84,
      ["falastrao", "showman"], 98, [
          "Aprendiz de encanador em Dublin que recebia seguro-desemprego até a estreia na liga.",
          "Nocauteou Jaílson Teles em 16 segundos e virou o primeiro campeão de duas categorias ao mesmo tempo da história da liga.",
          "Perdeu o cinturão dos leves no escritório, por inatividade, e a revanche contra Zaurbek Gadzhimuradov virou a maior venda de pay-per-view da história.",
          "Aos 38 anos, rico e famoso, ainda diz que vai recuperar o cinturão.",
      ], canhoto=True, ativo=True)
lenda("gadzhimuradov", "Zaurbek", "Gadzhimuradov", "Orel", "RUS", "Makhachkala", "dag", "cau", [1988, 9], "M70",
      "combat_sambo", "wrestling", 178, 180, [29, 0, 0, 0], [8, 11, 10], [0, 0, 0], 2008, "dyn", 92,
      ["disciplinado", "humilde"], 90, [
          "Cresceu numa vila nas montanhas do Daguestão e lutava com filhotes de urso no quintal do avô, segundo a lenda da família.",
          "Invicto em 29 lutas, nunca perdeu um round de verdade na liga.",
          "Finalizou Cian Doherty no quarto round e pulou a grade para brigar com o córner do irlandês.",
      ])

# --- Penas (M66) --------------------------------------------------------------------------------

lenda("teles", "Jaílson", "Teles", "Furacão", "BRA", "Manaus", "br", "and", [1986, 9], "M66",
      "muay_thai", "bjj", 170, 178, [28, 5, 0, 0], [15, 2, 11], [3, 0, 2], 2004, 2023, 91,
      ["humilde", "frio"], 88, [
          "Saiu de Manaus aos 17 anos para varrer o chão de uma academia no Rio em troca de treino.",
          "Sete defesas e quase dez anos sem perder: o maior chute baixo que a categoria já viu.",
          "Perdeu o cinturão em 16 segundos para Cian Doherty e passou quatro anos tentando a revanche.",
      ])
lenda("kapanadze", "Aleksandre", "Kapanadze", "Lomi", "GEO", "Tbilisi", "ge", "cau", [1990, 1], "M66",
      "wrestling", "karate", 170, 175, [19, 3, 0, 0], [8, 3, 8], [1, 0, 2], 2011, None, 84,
      ["disciplinado", "humilde"], 74, [
          "Luta livre desde os 6 anos em Tbilisi e caratê com o tio, que tinha uma academia no porão de casa.",
          "Primeiro campeão georgiano da liga; perdeu o cinturão para Tiago Vilaça numa decisão que a Geórgia inteira contestou.",
      ], ativo=True)
lenda("vilaca", "Tiago", "Vilaça", "Corsário", "POR", "Porto", "pt", "med", [1986, 6], "M66",
      "kickboxing", "bjj", 173, 178, [24, 6, 0, 0], [11, 5, 8], [2, 1, 3], 2008, "dyn", 85,
      ["frio", "showman"], 80, [
          "Pescador de bacalhau na adolescência, aprendeu kickboxing num clube de Matosinhos.",
          "Primeiro campeão português da história da liga, por decisão contra Aleksandre Kapanadze, em 2019.",
          "O Dragão lotou para ver a defesa contra Jaílson Teles.",
      ])

# --- Galos (M61) --------------------------------------------------------------------------------

lenda("herrera", "Dominic", "Herrera", "Fantasma", "USA", "San Diego", "mx", "lat", [1985, 3], "M61",
      "wrestling", "boxe", 173, 173, [22, 3, 0, 0], [5, 1, 16], [1, 0, 2], 2005, 2020, 87,
      ["frio", "falastrao"], 76, [
          "Mexicano-americano de San Diego com o jogo de pernas mais estranho que a categoria já viu.",
          "Primeiro campeão dos galos, perdeu dois anos para lesões no joelho e voltou para ganhar o cinturão de novo.",
      ])
lenda("siqueira", "Renato", "Siqueira", "Bala", "BRA", "Natal", "br", "mix", [1987, 1], "M61",
      "bjj", "muay_thai", 168, 170, [34, 3, 0, 1], [14, 15, 5], [2, 0, 1], 2005, 2019, 86,
      ["humilde", "disciplinado"], 66, [
          "Potiguar que ficou 32 lutas sem perder antes de chegar ao cinturão.",
          "Perdeu o título na primeira defesa, nocauteado no quinto round por Kyle Sorensen, a maior zebra da categoria.",
      ])
lenda("sorensen", "Kyle", "Sorensen", "Viper", "USA", "Boise", "us", "nor", [1986, 1], "M61",
      "wrestling", "kickboxing", 168, 170, [17, 5, 0, 0], [11, 0, 6], [2, 0, 3], 2008, 2021, 85,
      ["encrenqueiro", "falastrao"], 60, [
          "Wrestler de Idaho que aprendeu kickboxing com um campeão tailandês num shopping de Boise.",
          "Duas vezes campeão; perdeu o segundo cinturão no escritório, pego com EPO no exame surpresa.",
      ])
lenda("tsukaev", "Aslan", "Tsukaev", "Volk", "RUS", "Grozny", "chech", "cau", [1989, 4], "M61",
      "wrestling", "kickboxing", 170, 175, [21, 4, 0, 0], [6, 4, 11], [1, 0, 3], 2011, None, 81,
      ["disciplinado", "frio"], 60, [
          "Treinou wrestling em Grozny e boxe em Moscou antes de ganhar o cinturão em cima de Dominic Herrera.",
          "Perdeu o título para Kyle Sorensen e o recorde de quedas da categoria para ninguém.",
      ], ativo=True)
lenda("barreto", "Thiago", "Barreto", "Tufão", "BRA", "São Paulo", "br", "afr", [1987, 12], "M61",
      "muay_thai", "bjj", 170, 175, [23, 5, 0, 0], [14, 4, 5], [2, 1, 2], 2008, "dyn", 84,
      ["showman", "guerreiro"], 70, [
          "Cria do Capão Redondo, entrou no muay thai por um projeto social da prefeitura.",
          "Nocauteou Thiago Matos na disputa do cinturão vago, em 2019.",
      ])

# --- Moscas (M57) -------------------------------------------------------------------------------

lenda("nakamura", "Tyler", "Nakamura", "Turbo", "USA", "Tacoma", "jp", "eas", [1986, 8], "M57",
      "wrestling", "muay_thai", 160, 168, [30, 3, 1, 0], [6, 8, 16], [1, 0, 2], 2007, 2020, 93,
      ["humilde", "disciplinado"], 70, [
          "Trabalhava de dia numa fábrica de baterias em Tacoma e treinava à noite.",
          "Onze defesas seguidas, o recorde da liga, quase todas sem perder um round.",
          "A categoria era a menos vista da liga; ele lotava a agenda de quatro academias para aprender tudo.",
      ])
lenda("rendon", "Manuel", "Rendón", "El Gallito", "MEX", "Tijuana", "mx", "lat", [1987, 7], "M57",
      "boxe", "wrestling", 163, 165, [15, 4, 0, 0], [6, 1, 8], [1, 1, 2], 2010, 2022, 84,
      ["falastrao", "guerreiro"], 62, [
          "Boxeador de Tijuana que treinava wrestling num ginásio do outro lado da fronteira.",
          "Acabou com as onze defesas de Tyler Nakamura numa decisão dividida em 2018.",
      ])
lenda("brito", "Elivelton", "Brito", "Moleque Doido", "BRA", "Belém", "br", "mix", [1988, 1], "M57",
      "muay_thai", "bjj", 165, 173, [21, 3, 1, 0], [11, 6, 4], [1, 1, 1], 2009, "dyn", 84,
      ["showman", "encrenqueiro"], 70, [
          "Mototaxista em Belém até os 22 anos, entrou na academia para perder a barriga.",
          "O soco mais forte da categoria: nocauteou Manuel Rendón no terceiro round e tomou o cinturão.",
      ])

# --- Galo feminino (F61) ------------------------------------------------------------------------

lenda("calloway", "Jessie", "Calloway", "Wildfire", "USA", "Los Angeles", "us", "eur", [1987, 2], "F61",
      "judo", "boxe", 170, 173, [12, 2, 0, 0], [3, 9, 0], [2, 0, 0], 2010, 2017, 88,
      ["falastrao", "showman"], 94, [
          "Medalhista olímpica de judô que mudou de esporte porque o judô não pagava o aluguel.",
          "Primeira campeã da história da liga, em 2013, com uma chave de braço em 48 segundos.",
          "Seis defesas, quase todas no primeiro minuto. Perdeu o cinturão e se aposentou dois anos depois.",
      ], sexo="f")
lenda("vance", "Courtney", "Vance", "Mirage", "USA", "Albuquerque", "us", "eur", [1982, 6], "F61",
      "boxe", "kickboxing", 173, 175, [13, 6, 0, 0], [8, 0, 5], [1, 2, 3], 2011, 2019, 80,
      ["humilde", "frio"], 70, [
          "Campeã mundial de boxe em três categorias antes de estrear no MMA aos 30.",
          "Desmontou a invencibilidade de Jessie Calloway com um chute alto no segundo round, em Melbourne.",
      ], sexo="f")
lenda("bastos", "Kelly", "Bastos", "Leoa", "BRA", "Salvador", "br", "afr", [1988, 5], "F61",
      "muay_thai", "bjj", 173, 175, [21, 4, 0, 0], [13, 5, 3], [1, 1, 2], 2008, "dyn", 92,
      ["frio", "disciplinado"], 90, [
          "Baiana do bairro da Liberdade que trocou o vôlei pelo muay thai aos 16 anos.",
          "Perdeu para Jessie Calloway no começo da carreira e voltou para destronar todo mundo que veio depois.",
          "Primeira lutadora com dois cinturões ao mesmo tempo na história da liga.",
      ], sexo="f")

# --- Pena feminino (F66) ------------------------------------------------------------------------

lenda("degraaf", "Femke", "de Graaf", "Valkyrie", "NED", "Utrecht", "nl", "nor", [1985, 4], "F66",
      "dutch_kb", "", 175, 178, [10, 4, 0, 0], [5, 0, 5], [2, 0, 2], 2011, 2019, 79,
      ["frio", "mercenario"], 56, [
          "Campeã holandesa de kickboxing; primeira campeã dos penas, por decisão.",
          "Perdeu o cinturão no escritório ao recusar a luta contra Natália Prado.",
      ], sexo="f")
lenda("prado", "Natália", "Prado", "Marreta", "BRA", "Curitiba", "br", "eur", [1985, 7], "F66",
      "muay_thai", "", 173, 175, [21, 3, 0, 1], [18, 0, 3], [2, 0, 1], 2005, 2022, 89,
      ["encrenqueiro", "guerreiro"], 84, [
          "A lutadora mais temida de uma geração: dezessete nocautes, quase todos no primeiro round.",
          "Ficou anos sem categoria na liga, à espera de que criassem os penas para ela.",
          "Perdeu o cinturão em 51 segundos para Kelly Bastos e nunca aceitou a derrota.",
      ], sexo="f")

# --- Palha (F52) --------------------------------------------------------------------------------

lenda("mattox", "Erin", "Mattox", "Little Bear", "USA", "Fresno", "us", "nor", [1987, 10], "F52",
      "wrestling", "bjj", 160, 160, [18, 6, 0, 0], [2, 6, 10], [1, 1, 4], 2010, 2020, 77,
      ["humilde", "disciplinado"], 52, [
          "Wrestler universitária da Califórnia; primeira campeã dos palhas, no reality show de 2014.",
      ], sexo="f")
lenda("kowalczyk", "Agnieszka", "Kowalczyk", "Wilczyca", "POL", "Olsztyn", "pl", "slv", [1987, 8], "F52",
      "muay_thai", "", 168, 168, [16, 4, 0, 0], [4, 1, 11], [1, 0, 3], 2012, 2021, 88,
      ["falastrao", "disciplinado"], 82, [
          "Cinco vezes campeã mundial de muay thai amador antes de estrear no MMA.",
          "Cinco defesas em dois anos e meio, todas de pé, todas com a mesma pressão de jab.",
          "A primeira polonesa campeã da liga lotou um estádio em Gdańsk. A irmã, Zuzanna, está invicta.",
      ], sexo="f")
lenda("lindqvist", "Tessa", "Lindqvist", "Orkanen", "SWE", "Gotemburgo", "se", "nor", [1992, 6], "F52",
      "taekwondo", "bjj", 165, 165, [13, 4, 0, 0], [5, 3, 5], [1, 0, 3], 2013, None, 82,
      ["humilde", "nervoso"], 70, [
          "Taekwondo desde os 5 anos em Gotemburgo; largou a faculdade de enfermagem pela estreia na liga.",
          "Nocauteou Agnieszka Kowalczyk no primeiro round em 2017 e venceu a revanche por decisão.",
          "A luta com Xu Yiran em 2020 deixou as duas no hospital e foi eleita a luta do ano.",
      ], sexo="f", ativo=True)
lenda("moraes", "Juliana", "Moraes", "Bate-Estaca", "BRA", "Itajaí", "br", "eur", [1991, 9], "F52",
      "judo", "wrestling", 157, 160, [22, 8, 0, 0], [8, 9, 5], [3, 1, 4], 2010, None, 80,
      ["guerreiro", "showman"], 74, [
          "Judoca de Itajaí que levanta peso-pena no treino por diversão.",
          "Ganhou o cinturão com um bate-estaca que derrubou Tessa Lindqvist inconsciente no segundo round.",
      ], sexo="f", ativo=True)
lenda("xu", "Yiran", "Xu", "", "CHN", "Kunming", "cn", "eas", [1989, 8], "F52",
      "sanda", "wrestling", 163, 163, [21, 2, 0, 0], [11, 3, 7], [1, 0, 1], 2012, "dyn", 89,
      ["disciplinado", "frio"], 80, [
          "Campeã nacional de sanda que treinava numa academia em Kunming, a dois mil metros de altitude.",
          "Primeira campeã chinesa da liga: nocauteou Juliana Moraes em 42 segundos.",
      ], sexo="f", familia_primeiro=True)

# --- Mosca feminino (F57) -----------------------------------------------------------------------

lenda("ortega", "Nayeli", "Ortega", "La Avispa", "MEX", "Hermosillo", "mx", "lat", [1989, 3], "F57",
      "boxe", "bjj", 163, 165, [11, 5, 0, 0], [4, 2, 5], [1, 1, 3], 2012, 2021, 76,
      ["nervoso", "guerreiro"], 56, [
          "Primeira campeã dos moscas, em 2017. Perdeu o cinturão no hospital, na véspera da primeira defesa, por causa do corte de peso.",
      ], sexo="f")
lenda("tokhtarova", "Aizhan", "Tokhtarova", "Barys", "KAZ", "Almaty", "kz", "cas", [1990, 2], "F57",
      "kickboxing", "kurash", 168, 170, [19, 2, 0, 0], [8, 4, 7], [0, 1, 1], 2011, "dyn", 88,
      ["disciplinado", "frio"], 70, [
          "Campeã mundial de kickboxing pelo Cazaquistão; treinava em Bishkek com a irmã gêmea.",
          "Quatro defesas sem perder um round e o apelido de leopardo-das-neves.",
      ], sexo="f")

# --- Na ativa: os nomes feitos à mão que estão no mundo quando a carreira começa ----------------

lenda("garza", "Ulises", "Garza", "El Pantera", "MEX", "Monterrey", "mx", "lat", [1996, 4], "M66",
      "boxe", "wrestling", 173, 180, [17, 2, 0, 0], [11, 2, 4], [1, 0, 1], 2016, None, 79,
      ["falastrao", "guerreiro"], 66, [
          "Boxeador de Monterrey criado num bairro de oficinas mecânicas; promete ser o próximo campeão mexicano.",
      ], ativo=True)
lenda("davi", "Davi", "Brandão", "Carcarazinho", "BRA", "Recife", "br", "mix", [2006, 3], "M77",
      "bjj", "wrestling", 180, 185, [0, 0, 0, 0], [0, 0, 0], [0, 0, 0], None, None, 52,
      ["humilde", "disciplinado"], 20, [
          "Filho de Edvaldo Brandão, campeão dos médios em 2001. Faixa-marrom de jiu-jítsu aos 20.",
          "Treina wrestling escondido do pai, que acha que jiu-jítsu basta.",
      ], ativo=True, pot=86, amador=[9, 0])
lenda("polina", "Polina", "Savelieva", "", "RUS", "Stary Oskol", "ru", "slv", [2005, 11], "F57",
      "combat_sambo", "judo", 168, 170, [2, 0, 0, 0], [0, 2, 0], [0, 0, 0], 2026, None, 56,
      ["humilde", "frio"], 28, [
          "Filha de Viktor Saveliev. Campeã mundial júnior de sambo de combate em 2024.",
          "Duas lutas no profissional, duas finalizações no primeiro round.",
      ], sexo="f", ativo=True, pot=88)
lenda("kenta", "Kenta", "Morioka", "", "JPN", "Yokohama", "jp", "eas", [2004, 5], "M70",
      "catch", "judo", 175, 178, [0, 0, 0, 0], [0, 0, 0], [0, 0, 0], None, None, 50,
      ["disciplinado", "nervoso"], 18, [
          "Filho de Kenji Morioka, o primeiro campeão dos meio-pesados. Faixa-preta de judô.",
          "Estreou no amador em 2026, com a chave de calcanhar que o pai ensinou.",
      ], ativo=True, pot=82, amador=[6, 1])
lenda("gabriel", "Gabriel", "Lavallée", "", "CAN", "Montreal", "fr", "eur", [2005, 1], "M77",
      "kyokushin", "wrestling", 180, 188, [0, 0, 0, 0], [0, 0, 0], [0, 0, 0], None, None, 51,
      ["disciplinado", "frio"], 22, [
          "Sobrinho de Étienne Lavallée, que o treina três vezes por semana em Montreal.",
          "Ganhou o Canadá de caratê kyokushin aos 18 e nunca lutou de luva fina no profissional.",
      ], ativo=True, pot=85, amador=[7, 1])
lenda("zuzanna", "Zuzanna", "Kowalczyk", "", "POL", "Olsztyn", "pl", "slv", [1999, 2], "F52",
      "muay_thai", "bjj", 165, 168, [7, 0, 0, 0], [4, 1, 2], [0, 0, 0], 2022, None, 66,
      ["falastrao", "guerreiro"], 40, [
          "Irmã mais nova de Agnieszka Kowalczyk, que fica no córner em todas as lutas.",
          "Está invicta em sete lutas, quatro por nocaute, e a um passo da liga.",
      ], sexo="f", ativo=True, pot=82)
lenda("benhadj", "Yanis", "Benhadj", "Le Sabre", "FRA", "Marselha", "maghreb", "naf", [2003, 6], "M77",
      "karate", "kickboxing", 180, 188, [5, 0, 0, 0], [4, 0, 1], [0, 0, 0], 2024, None, 60,
      ["showman", "falastrao"], 36, [
          "Campeão francês de caratê de Marselha com estilo de esgrimista: entra, acerta e sai.",
          "Cinco lutas, quatro nocautes, e uma legião de seguidores nas redes.",
      ], ativo=True, pot=86)
lenda("barrionuevo", "Tomás", "Barrionuevo", "El Gaucho", "ARG", "Córdoba", "rio", "eur", [2005, 8], "M70",
      "boxe", "bjj", 175, 180, [0, 0, 0, 0], [0, 0, 0], [0, 0, 0], None, None, 50,
      ["guerreiro", "falastrao"], 20, [
          "Boxeador amador de Córdoba que sonha em ser o primeiro argentino campeão da liga.",
      ], ativo=True, pot=84, amador=[11, 2])
lenda("malik", "Malik", "Prentiss", "", "USA", "St. Louis", "us", "afr", [2004, 9], "M84",
      "folkstyle", "boxe", 185, 193, [3, 0, 0, 0], [1, 0, 2], [0, 0, 0], 2025, None, 58,
      ["frio", "disciplinado"], 30, [
          "Filho de Jamal Prentiss, ex-campeão dos meio-médios. All-American de wrestling no Missouri.",
      ], ativo=True, pot=87)
lenda("ikaika", "Ikaika", "Kahale", "", "USA", "Hilo", "pac", "pac", [2004, 3], "M66",
      "bjj", "boxe", 170, 173, [4, 1, 0, 0], [0, 3, 1], [0, 0, 1], 2023, None, 60,
      ["preguicoso", "showman"], 34, [
          "Sobrinho de Kainoa Kahale, faixa-preta aos 19 e o mesmo jeito de quem não precisa treinar muito.",
      ], ativo=True, pot=85)
lenda("iker", "Iker", "Etxeberria", "El Leñador", "ESP", "Bilbau", "eus", "eur", [2001, 5], "M93",
      "kickboxing", "", 190, 193, [9, 1, 0, 0], [7, 1, 1], [1, 0, 0], 2021, None, 64,
      ["guerreiro", "humilde"], 34, [
          "Cortador de troncos no campeonato basco de esportes rurais antes de calçar a luva.",
          "Nove vitórias, sete por nocaute: o espanhol mais perto da liga.",
      ], ativo=True, pot=80)
