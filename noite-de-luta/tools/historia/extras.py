# -*- coding: utf-8 -*-
"""Eras, a organização, lutas marcantes fora de cinturão, prêmios e o Hall da Fama de antes do jogo.

{org} vira o nome da organização de topo (UFC, a Liga Global ou a organização do presidente).
"""

ORG = {
    "fundacao": "1993-11",
    "fundador": "Marty Kessler",
    "donos": "irmãos Castellano",
    "presidente": "Walter Brandt",
    "pres_de": 2001,
    "texto": "Nasceu em 1993 como um torneio de uma noite para descobrir qual arte marcial vence. "
             "Quase faliu em 2000, foi comprada pelos irmãos Castellano e virou, sob Walter Brandt, a maior organização de MMA do planeta.",
}

ERAS = [
    {"de": 1993, "ate": 1996, "nome": "Os torneios sem regras",
     "texto": "Oito homens, uma noite, nenhuma categoria de peso. Lutava-se de kimono, de sunga ou de bota, e a pergunta era uma só: qual arte vence."},
    {"de": 1997, "ate": 2000, "nome": "A travessia do deserto",
     "texto": "Políticos chamaram de rinha humana e as TVs a cabo tiraram do ar. Vieram as categorias, as luvas e os rounds de cinco minutos; a liga quase faliu."},
    {"de": 2001, "ate": 2004, "nome": "As regras unificadas",
     "texto": "Os irmãos Castellano compraram a marca quebrada e puseram Walter Brandt na presidência. Comissões atléticas, exame médico e regras unificadas tiraram o esporte da clandestinidade."},
    {"de": 2005, "ate": 2010, "nome": "O estouro",
     "texto": "Um reality show na TV aberta virou febre. As noites passaram a lotar arenas, o pay-per-view passou de um milhão de compras e os primeiros astros viraram garotos-propaganda."},
    {"de": 2011, "ate": 2015, "nome": "Um esporte global",
     "texto": "Vieram as categorias de baixo, as mulheres, a TV aberta e as noites em São Paulo, Londres e Sydney. O campeão já não precisava ser americano."},
    {"de": 2016, "ate": 2019, "nome": "Antidoping e cifras bilionárias",
     "texto": "Um programa antidoping independente pegou campeões no exame surpresa. A liga foi vendida por mais de quatro bilhões de dólares e os supercards pagaram as maiores bolsas da história."},
    {"de": 2020, "ate": 2022, "nome": "A ilha da luta",
     "texto": "Na pandemia, as noites foram para um complexo isolado numa ilha, sem público. Ali apareceu a geração do Cáucaso e da Ásia Central que domina as categorias de hoje."},
    {"de": 2023, "ate": 2026, "nome": "A geração de agora",
     "texto": "Os veteranos da era de ouro se despedem, os cinturões trocam de mão mais rápido do que nunca e toda noite tem um estreante pedindo passagem. É aqui que a sua história começa."},
]

# Lutas marcantes que não valeram cinturão: [data, a, b, tipo (do ponto de vista de a: "ko", "sub", "dec", "e"), round, extras]
LUTAS = [
    ("2005-04", "N:Shane Boyd|USA", "N:Kyle Dorsey|USA", "dec", 3, {"div": "M93",
        "nota": "A final do primeiro reality show: quinze minutos de troca franca na TV aberta. Os dois ganharam contrato e a liga ganhou o país."}),
    ("2009-07", "paixao", "N:Wes Kimbrough|USA", "ko", 1, {"div": "M93", "det": "pisão",
        "nota": "Na volta ao Brasil, Rogério Paixão lotou o ginásio do Ibirapuera."}),
    ("2014-11", "cavalcanti", "N:Ruslan Gataullin|RUS", "ko", 1, {"div": "M120", "det": "cruzado",
        "nota": "A primeira noite da liga em Salvador, com 18 mil pessoas no ginásio."}),
    ("2016-03", "N:Nate Vickers|USA", "doherty", "sub", 2, {"div": "M77", "det": "mata-leão",
        "nota": "A derrota que Cian Doherty mais comenta: subiu duas categorias por causa de uma aposta e foi finalizado."}),
    ("2019-07", "mensah", "whitfield", "ko", 1, {"div": "M84", "det": "chute alto",
        "nota": "A revanche que Brodie Whitfield pediu por dois anos durou três minutos."}),
]

# Prêmios de cada ano (antes do jogo): lutador do ano e luta do ano ([a, b, nota]).
PREMIOS = {
    2005: {"lutador": "hutchins", "luta": ["N:Shane Boyd|USA", "N:Kyle Dorsey|USA"]},
    2006: {"lutador": "sarmento", "luta": ["tolliver", "kahale"]},
    2007: {"lutador": "okonkwo", "luta": ["russo", "lavallee"]},
    2008: {"lutador": "lavallee", "luta": ["ishizaki", "paixao"]},
    2009: {"lutador": "okafor", "luta": ["okafor", "paixao"]},
    2010: {"lutador": "cavalcanti", "luta": ["sarmento", "N:Kamil Wróbel|POL"]},
    2011: {"lutador": "wells", "luta": ["lazzaro", "N:Grady Malone|USA"]},
    2012: {"lutador": "wells", "luta": ["brennan", "cavalcanti"]},
    2013: {"lutador": "sullivan", "lutadora": "calloway", "luta": ["lavallee", "brannigan"]},
    2014: {"lutador": "nakamura", "lutadora": "calloway", "luta": ["sorensen", "siqueira"]},
    2015: {"lutador": "doherty", "lutadora": "kowalczyk", "luta": ["vance", "calloway"]},
    2016: {"lutador": "doherty", "lutadora": "bastos", "luta": ["doherty", "nogara"]},
    2017: {"lutador": "mensah", "lutadora": "lindqvist", "luta": ["kapanadze", "teles"]},
    2018: {"lutador": "gadzhimuradov", "lutadora": "bastos", "luta": ["gadzhimuradov", "doherty"]},
    2019: {"lutador": "albuquerque", "lutadora": "tokhtarova", "luta": ["albuquerque", "majewski"]},
    2020: {"lutador": "adeyemi", "lutadora": "xu", "luta": ["xu", "lindqvist"]},
}

# Hall da Fama: ano da turma e a frase.
HALL = {
    "arruda": (2003, "O jiu-jítsu que ganhou os torneios sem regras."),
    "varga": (2004, "Campeão do quinto torneio e profeta do lutador completo."),
    "pruitt": (2006, "Primeiro campeão dos pesados e pai do ground and pound."),
    "mazur": (2007, "Campeão do último torneio sem categoria e pioneiro do MMA polonês."),
    "lasko": (2008, "Primeiro campeão dos meio-médios e formador de campeões."),
    "brandao": (2009, "O carcará do Recife, campeão dos médios em 2001."),
    "morioka": (2009, "Primeiro campeão dos meio-pesados e ponte entre a liga e o Japão."),
    "hutchins": (2010, "O rosto da era do reality show: quatro defesas, todas por nocaute."),
    "delaney": (2010, "Campeão aos 39 anos, o mais velho da história."),
    "corrigan": (2011, "Cinco defesas e o primeiro astro de pay-per-view."),
    "tolliver": (2012, "Sete defesas de cinturão e a força de fazenda de Illinois."),
    "verbeek": (2012, "O primeiro campeão estrangeiro da liga."),
    "saveliev": (2013, "Quase oito anos sem perder e quatro defesas dos pesados."),
    "figueira": (2014, "Campeão dos pesados e a luta mais dura da vida de Saveliev."),
    "kahale": (2015, "Campeão em duas categorias, com o jiu-jítsu mais bonito da liga."),
    "okonkwo": (2015, "O primeiro campeão africano da liga."),
    "lavallee": (2016, "Nove defesas seguidas e quase nenhum round perdido."),
    "harcourt": (2017, "O primeiro campeão inglês e a primeira arena lotada em Londres."),
    "paixao": (2017, "O monstro de Londrina, campeão dos meio-pesados em 2007."),
    "okafor": (2018, "Do reality show ao cinturão dos meio-pesados."),
    "calloway": (2019, "A primeira campeã da liga e seis defesas."),
    "sarmento": (2020, "Dez defesas e sete anos de cinturão nos médios."),
    "brennan": (2021, "O primeiro bicampeão dos pesados."),
    "juric": (2021, "Três defesas com o chute alto de canhota."),
    "vance": (2021, "A boxeadora que acabou com a invencibilidade de Jessie Calloway."),
    "nakamura": (2022, "Onze defesas de cinturão, o recorde da liga."),
    "cavalcanti": (2022, "O primeiro brasileiro campeão dos pesados."),
    "kowalczyk": (2023, "Cinco defesas e a primeira campeã polonesa."),
    "herrera": (2023, "Primeiro campeão dos galos, duas vezes."),
    "lazzaro": (2024, "O baixinho que sempre levantava."),
    "tran": (2024, "Três defesas e a maior virada técnica dos leves."),
    "teles": (2025, "Sete defesas e quase dez anos sem perder nos penas."),
    "pike": (2025, "O metalúrgico de Cleveland que foi campeão dos pesados."),
    "prado": (2026, "Dezessete nocautes e o cinturão dos penas."),
    "prentiss": (2026, "Quatro defesas nos meio-médios."),
}
