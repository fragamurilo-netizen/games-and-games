# -*- coding: utf-8 -*-
"""A organização, as eras, lutas marcantes fora da linhagem e o Hall da Fama reais do UFC (modo Mundo real)."""

ORG = {
    "fundacao": "1993-11",
    "fundador": "Art Davie e Rorion Gracie",
    "donos": "Zuffa (irmãos Fertitta) desde 2001, Endeavor desde 2016 e TKO desde 2023",
    "presidente": "Dana White",
    "pres_de": 2001,
    "texto": "Nasceu em 1993 em Denver como um torneio de uma noite para descobrir qual arte marcial vence. "
             "Quase faliu no fim dos anos 90, foi comprado pelos irmãos Fertitta por 2 milhões de dólares em 2001 e virou, "
             "com Dana White, a maior organização de MMA do planeta.",
}

ERAS = [
    {"de": 1993, "ate": 1996, "nome": "Os torneios sem regras",
     "texto": "Oito homens, uma noite, nenhuma categoria de peso. Royce Gracie, de kimono, ganhou três dos quatro primeiros torneios e mostrou ao mundo o jiu-jítsu."},
    {"de": 1997, "ate": 2000, "nome": "A travessia do deserto",
     "texto": "O senador John McCain chamou de rinha humana e as TVs a cabo tiraram o UFC do ar. Vieram as categorias, as luvas e os rounds; a SEG quase faliu."},
    {"de": 2001, "ate": 2004, "nome": "Zuffa e as regras unificadas",
     "texto": "Os irmãos Fertitta compraram a marca por 2 milhões de dólares e puseram Dana White na presidência. As comissões atléticas aprovaram as regras unificadas."},
    {"de": 2005, "ate": 2010, "nome": "O estouro do The Ultimate Fighter",
     "texto": "A final de Forrest Griffin e Stephan Bonnar no reality show salvou o UFC. Vieram o UFC 100, a compra do Pride e do WEC e os primeiros astros do pay-per-view."},
    {"de": 2011, "ate": 2015, "nome": "Um esporte global",
     "texto": "O UFC chegou à TV aberta americana, comprou o Strikeforce e abriu as portas às mulheres com Ronda Rousey. Anderson Silva, Georges St-Pierre e Jon Jones dominaram."},
    {"de": 2016, "ate": 2019, "nome": "Antidoping e cifras bilionárias",
     "texto": "Com a USADA, campeões caíram no exame surpresa. A WME-IMG comprou o UFC por 4 bilhões de dólares e Conor McGregor virou o primeiro campeão de duas categorias ao mesmo tempo."},
    {"de": 2020, "ate": 2022, "nome": "A Ilha da Luta",
     "texto": "Na pandemia, as noites foram para Abu Dhabi, sem público. Khabib se aposentou invicto e a geração do Daguestão tomou conta."},
    {"de": 2023, "ate": 2026, "nome": "A era TKO e a Casa Branca",
     "texto": "O UFC se juntou à WWE na TKO e fechou com a Paramount. Em junho de 2026 houve luta no gramado da Casa Branca, e os cinturões nunca trocaram de mão tão rápido. É aqui que a sua história começa."},
]

# Lutas marcantes fora da linhagem: [data, a (vencedor), b, tipo, round, extras]
LUTAS = [
    ("1995-04", "royce", "kshamrock", "e", 1, {"div": "", "t": "36:00",
        "nota": "A superluta do UFC 5 terminou empatada depois de 36 minutos, sem juízes."}),
    ("2005-04", "griffin", "N:Stephan Bonnar|USA", "dec", 3, {"div": "M93",
        "nota": "A final do primeiro The Ultimate Fighter, na TV aberta: os dois ganharam contrato e o UFC ganhou o país."}),
    ("2011-11", "N:Dan Henderson|USA", "shogun", "dec", 5, {"div": "M93",
        "nota": "Cinco rounds de guerra no UFC 139, para muitos a maior luta da história."}),
    ("2015-07", "mcgregor", "N:Chad Mendes|USA", "ko", 2, {"div": "M66", "nota": "Pelo cinturão interino, no UFC 189."}),
    ("2016-03", "N:Nate Diaz|USA", "mcgregor", "sub", 2, {"div": "M77", "det": "mata-leão",
        "nota": "Nate Diaz entrou com onze dias de aviso e finalizou Conor McGregor."}),
    ("2016-08", "mcgregor", "N:Nate Diaz|USA", "dec", 5, {"div": "M77", "nota": "A revanche do UFC 202."}),
    ("2024-04", "holloway", "gaethje", "ko", 5, {"div": "M70", "t": "4:59",
        "nota": "Pelo cinturão BMF, Max Holloway apontou para o chão e nocauteou com um segundo no relógio."}),
]

PREMIOS = {}

# Hall da Fama do UFC (ala dos pioneiros e dos lutadores modernos): ano da turma e a frase.
HALL = {
    "royce": (2003, "Campeão de três dos quatro primeiros torneios: o jiu-jítsu que mudou as artes marciais."),
    "kshamrock": (2003, "O homem mais perigoso do mundo, o primeiro astro do UFC."),
    "severn": (2005, "Campeão do UFC 5 e do Ultimate Ultimate."),
    "couture": (2006, "Seis vezes campeão em duas categorias, a última aos 43 anos."),
    "coleman": (2008, "O pai do ground and pound, primeiro campeão dos pesados."),
    "liddell": (2009, "O Iceman, rosto do UFC na era do The Ultimate Fighter."),
    "hughes": (2010, "Nove defesas nos meio-médios em duas passagens."),
    "tito": (2012, "Cinco defesas seguidas nos meio-pesados, o garoto-problema de Huntington Beach."),
    "griffin": (2013, "O homem da luta que salvou o UFC."),
    "miletich": (2014, "Primeiro campeão dos meio-médios e formador de campeões."),
    "penn": (2015, "Campeão de duas categorias, o Prodígio do Havaí."),
    "rutten": (2015, "O holandês do chute no fígado, campeão dos pesados."),
    "frye": (2016, "Campeão do UFC 8 e da guerra com Takayama no Pride."),
    "faber": (2017, "O rosto dos pesos leves desde o WEC."),
    "serra": (2018, "Autor da maior zebra da história, em 2007."),
    "rousey": (2018, "A primeira campeã do UFC, que trouxe as mulheres ao octógono."),
    "franklin": (2019, "Campeão dos médios e professor de matemática."),
    "bisping": (2019, "Campeão aos 37 anos com duas semanas de aviso."),
    "gsp": (2020, "Campeão de duas categorias, nove defesas seguidas nos meio-médios."),
    "dc": (2022, "Campeão de duas categorias ao mesmo tempo."),
}

# As outras organizações da história (aba Outras ligas do Combate, no Mundo real): nome, sigla,
# anos, país, a frase e os campeões que marcaram cada uma.
OUTRAS = [
    {"nome": "Pride Fighting Championships", "sigla": "PRIDE", "de": 1997, "ate": 2007, "pais": "Japão",
     "texto": "O ringue de Saitama lotava estádios no Japão. O UFC comprou o Pride em 2007 e trouxe as estrelas.",
     "campeoes": ["Pesados: Antônio Rodrigo Nogueira (2001) e Fedor Emelianenko (2003 a 2007)",
                  "Médios: Wanderlei Silva (2001 a 2007) e Dan Henderson (2007)",
                  "Meio-médios: Dan Henderson (2005 a 2007)", "Leves: Takanori Gomi (2005 a 2007)",
                  "Grand Prix: Mark Coleman (2000), Wanderlei Silva (2003), Maurício Shogun (2005) e Mirko Cro Cop (2006)"]},
    {"nome": "World Extreme Cagefighting", "sigla": "WEC", "de": 2001, "ate": 2010, "pais": "Estados Unidos",
     "texto": "A casa dos pesos leves. A Zuffa comprou o WEC em 2006 e juntou ao UFC no fim de 2010.",
     "campeoes": ["Penas: Urijah Faber, Mike Brown e José Aldo", "Galos: Miguel Torres, Brian Bowles e Dominick Cruz",
                  "Leves: Jamie Varner, Ben Henderson e Anthony Pettis"]},
    {"nome": "Strikeforce", "sigla": "SF", "de": 2006, "ate": 2013, "pais": "Estados Unidos",
     "texto": "Nasceu no kickboxing de San Jose e chegou à TV aberta. O UFC comprou em 2011 e fechou em 2013.",
     "campeoes": ["Pesados: Alistair Overeem; Grand Prix de 2012: Daniel Cormier",
                  "Meio-pesados: Gegard Mousasi, Muhammed Lawal, Rafael Feijão e Dan Henderson",
                  "Médios: Jake Shields, Ronaldo Jacaré e Luke Rockhold", "Meio-médios: Nick Diaz e Tarec Saffiedine",
                  "Leves: Gilbert Melendez", "Femininos: Cris Cyborg, Sarah Kaufman, Marloes Coenen, Miesha Tate e Ronda Rousey"]},
    {"nome": "Bellator MMA", "sigla": "BELLATOR", "de": 2008, "ate": None, "pais": "Estados Unidos",
     "texto": "Torneios em vez de fila. Foi a segunda maior organização dos Estados Unidos até a PFL comprá-la em 2023.",
     "campeoes": ["Pesados e meio-pesados: Ryan Bader e Vadim Nemkov", "Médios: Gegard Mousasi e Johnny Eblen",
                  "Meio-médios: Douglas Lima e Yaroslav Amosov", "Leves: Michael Chandler, Eddie Alvarez e Usman Nurmagomedov",
                  "Penas: Patrício Pitbull e A.J. McKee", "Feminino: Cris Cyborg"]},
    {"nome": "Professional Fighters League", "sigla": "PFL", "de": 2018, "ate": None, "pais": "Estados Unidos",
     "texto": "Herdeira do WSOF: temporada, mata-mata e um milhão de dólares para cada campeão.",
     "campeoes": ["Natan Schulte, campeão dos leves em 2018 e 2019", "Kayla Harrison, campeã das leves em 2019 e 2021",
                  "Larissa Pacheco, campeã das leves em 2022 e das penas em 2023", "Francis Ngannou, campeão dos pesados das superlutas (2024)"]},
    {"nome": "ONE Championship", "sigla": "ONE", "de": 2011, "ate": None, "pais": "Singapura",
     "texto": "A maior da Ásia: ringue, teste de hidratação e as maiores bolsas para quem tem nome.",
     "campeoes": ["Moscas: Adriano Moraes e Demetrious Johnson", "Leves e meio-médios: Christian Lee",
                  "Médios e meio-pesados: Aung La N Sang e Reinier de Ridder", "Pesados: Brandon Vera e Anatoly Malykhin",
                  "Femininos: Angela Lee e Xiong Jing Nan"]},
]
