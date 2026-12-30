"""Gera o dicionário offline de identidades fictícias. Executar na pasta do jogo.

As fichas principais têm nomes escolhidos à mão. Nos outros casos, usar o repertório
de nomes do jogo, com prioridade à cultura, ao gênero e ao som. O catálogo não
depende de rede ou da semente da carreira. A ordem de prioridade é elenco,
arquivo e, por último, adversários citados só nos históricos.
"""

import collections
import difflib
import json
import re
import sys
import unicodedata
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "data"
OUT = ROOT / "world/espelho.json"


def load(name):
    return json.loads((ROOT / (name + ".json")).read_text(encoding="utf8"))


def fold(s):
    return re.sub("[^a-z0-9]", "", unicodedata.normalize("NFKD", s.casefold().replace("ł", "l")))


def close(source, alias):
    """Quanto o nome fictício repete do nome de origem, de 0 a 1."""
    plain = lambda s: re.sub("[^a-z ]", "", unicodedata.normalize("NFKD", s.casefold().replace("ł", "l")))
    return difflib.SequenceMatcher(None, plain(source), plain(alias), autojunk=False).ratio()


def table(text):
    return dict(row.split("=", 1) for row in text.strip().splitlines())


PRINCIPAIS = table("""
Aleksandar Rakić=Andrej Radovan
Gilbert Burns=Guilherme Barros
Alexandr Romanov=Anatol Romanciuc
Shamil Musaev=Shakir Mustafin
Bilal Hasan=Basim Haddad
Tahir Abdullayev=Taleh Abbasov
André Lima=Adriano Lins
Charles Johnson=Chester Jameson
Gabriel Lorenço=Guido Lourival
Kevin Christian=Kelson Cristo
Michelle Waterson-Gomez=Mila Watkins
Michelle Waterson=Mila Watkins
Aaron Pico=Adam Pike
Tracy Cortez=Trina Cortés
Tagir Ulanbekov=Tahir Uzbekov
Tabatha Ricci=Talita Ribeiro
Asu Almabayev=Askar Altynbayev
Josh Emmett=Jonah Everett
Tyrell Fortune=Tyron Ford
Yana Santos=Yulia Santiago
Joe Pyfer=Joel Piper
Raul Rosas Jr.=Ramón Rosales
Steve Garcia=Stefan Garza
Abdul-Rakhman Yakhyaev=Abdul-Rashid Yakubov
Miranda Maverick=Michelle Mercer
Angela Hill=Angelina Hayes
Casey O'Neill=Carly O'Shea
Aiemann Zahabi=Adnan Zahir
Jasmine Jasudavicius=Jade Jankauskas
Maycee Barber=Madison Barnes
Serghei Spivac=Sorin Spiru
Yaroslav Amosov=Yevhen Antonenko
Alonzo Menifield=Alton Mayfield
Tim Elliott=Timothy Ellison
Michelle Montague=Mila Montgomery
Ikram Aliskerov=Ismail Alizov
Uroš Medić=Uran Marković
Azamat Murzakanov=Azat Muradov
Rizvan Kuniev=Rashid Kurbanov
Fatima Kline=Farah Klein
Steve Erceg=Stanley Ernst
Luana Santos=Luísa Santana
Tom Nolan=Tommy Newman
Vitor Petrino=Vicente Peixoto
Su Mudaerji=Sun Muren
Cong Wang=Rong Wei
Joselyne Edwards=Jocelyn Ellis
Jacqueline Cavalcanti=Jaqueline Carvalho
Nora Cornolle=Noémie Corbin
Pat Sabatini=Patrick Salvati
Chelsea Chandler=Chloe Chapman
Marcus McGhee=Marquis McGill
Eduarda Moura=Elisa Mourão
Ante Delija=Anton Delić
Piera Rodríguez=Paula Rojas
Mike Malott=Mikey Malloy
Gregory Rodrigues=Gregório Ribeiro
Daniel Rodriguez=David Romero
Regina Tarin=Renata Tapia
David Martínez=Diego Marín
Mario Bautista=Marco Benítez
Payton Talbott=Parker Taylor
Alexia Thainara=Alessia Tavares
Reinier de Ridder=Ruben de Ruiter
Alex Perez=Alec Peña
Beatriz Mesquita=Bianca Menezes
Karine Silva=Karen Silveira
Raoni Barcelos=Ramon Barros
Abusupiyan Magomedov=Abdulla Magarov
Waldo Cortes-Acosta=Walter Cruz-Aguilar
Mizuki Inoue=Misaki Ishii
Gabriella Fernandes=Graziela Ferraz
Loopy Godinez=Lola González
Joaquin Buckley=Jermaine Bentley
Lone'er Kavanagh=Landon Kennedy
Anthony Hernandez=Andrés Herrera
Xiaonan Yan=Xiulan Yang
Ailín Pérez=Alma Perea
Christian Leroy Duncan=Chris Leon Dawson
Bryce Mitchell=Blake Miller
Melissa Croden=Megan Cross
Bogdan Guskov=Boris Gusev
Quillan Salkilld=Quinten Saunders
David Onama=Daniel Okoro
Roman Kopylov=Rodion Kozlov
Karol Rosa=Kátia Rocha
Gillian Robertson=Gina Roberts
Ramazan Temirov=Ravshan Tursunov
Alex Pereira=Alan Peres
Ilia Topuria=Iuri Toriba
Aleksandre Topuria=Aleks Toriba
Michel Pereira=Miguel Peres
Alice Pereira=Alana Peres
Ciryl Gane=Cédric Garet
Tom Aspinall=Toby Ashford
Alexander Volkov=Alexei Volnin
Josh Hokit=Jonah Hawkins
Sergei Pavlovich=Semyon Pavlov
Curtis Blaydes=Calvin Blayke
Johnny Walker=Jonas Wallis
Valter Walker=Vítor Wallis
Derrick Lewis=Darren Lewisby
Carlos Ulberg=Carl Underhill
Magomed Ankalaev=Murad Ankarov
Navajo Stirling=Nolan Stratton
Jiri Prochazka=Jakub Prochala
Khalil Rountree Jr.=Karim Rowland
Dominick Reyes=Damian Reyna
Paulo Costa=Pablo Castro
Robert Whittaker=Ryan Whitmore
Jan Blachowicz=Jarek Blachowski
Nikita Krylov=Nikolai Krygin
Sean Strickland=Shane Strickler
Khamzat Chimaev=Khalid Chishev
Dricus du Plessis=Dries du Preez
Nassourdine Imavov=Nassim Isanov
Brendan Allen=Brady Alden
Caio Borralho=Cauã Barroso
Israel Adesanya=Isaac Adeyemi
Bo Nickal=Beau Nichols
Sharabutdin Magomedov=Shamil Magarov
Islam Makhachev=Ilyas Makarov
Ian Machado Garry=Ivan Macedo Gray
Carlos Prates=César Prado
Michael Morales=Mateo Morán
Jack Della Maddalena=Jace Della Marina
Gabriel Bonfim=Guilherme Bonetti
Ismael Bonfim=Isaías Bonetti
Sean Brady=Seth Bradley
Belal Muhammad=Bilal Mahmoud
Leon Edwards=Levi Edmonds
Kamaru Usman=Kamari Usoro
Kevin Holland=Kenny Holden
Justin Gaethje=Jesse Gentry
Arman Tsarukyan=Aram Tarosyan
Charles Oliveira=Carlos Oliva
Paddy Pimblett=Patrick Pritchard
Max Holloway=Mack Hollis
Benoit Saint Denis=Bastien Saint Clair
Mauricio Ruffy=Murilo Rufino
Salahdine Parnasse=Salim Parmentier
Mateusz Gamrot=Maciej Gromek
Rafael Fiziev=Rauf Farziev
Dan Hooker=Dean Boulter
Renato Moicano=Renan Monteiro
Alexander Volkanovski=Anton Volansky
Movsar Evloev=Mousa Evlanov
Diego Lopes=Diogo Lemos
Lerone Murphy=Leon Murray
Jean Silva=Jairo Silveira
Kevin Vallejos=Kelvin Vargas
Aljamain Sterling=Alvin Stevens
Arnold Allen=Arthur Alden
Yair Rodriguez=Yago Romero
Youssef Zalal=Yassin Ziani
Patricio Pitbull=Patrício Pitão
Patricio Freire=Patrício Pitão
Petr Yan=Pavel Yarov
Merab Dvalishvili=Mirian Davitadze
Sean O'Malley=Shawn O'Mara
Song Yadong=Sun Yalong
Umar Nurmagomedov=Omar Nurmatov
Usman Nurmagomedov=Ruslan Nurmatov
Khabib Nurmagomedov=Karim Nurmatov
Cory Sandhagen=Cody Sanderson
Marlon Vera=Marco Vega
Deiveson Figueiredo=Davi Figueira
Joshua Van=Jonas Vann
Manel Kape=Manuel Kalu
Alexandre Pantoja=André Paiva
Brandon Royval=Brent Royal
Tatsuro Taira=Takeru Takara
Kyoji Horiguchi=Koji Hoshino
Brandon Moreno=Bruno Molina
Amir Albazi=Amjad Albasri
Mackenzie Dern=Maddie Dyer
Weili Zhang=Weilan Zhou
Zhang Weili=Weilin Zhao
Tatiana Suarez=Tania Suero
Denise Gomes=Daniela Gama
Amanda Lemos=Amália Lima
Amanda Ribas=Ana Rios
Jessica Andrade=Júlia Andrada
Natalia Silva=Natália Silveira
Valentina Shevchenko=Veronika Shevelko
Antonina Shevchenko=Anastasia Shevelko
Alexa Grasso=Alina Granados
Manon Fiorot=Marion Fontaine
Erin Blanchfield=Erica Blackwell
Rose Namajunas=Rosa Navickas
Kayla Harrison=Kara Harrington
Amanda Nunes=Amélia Neves
Julianna Pena=Julieta Palma
Raquel Pennington=Rachel Pendleton
Sergei Bilostenniy=Sergey Belousov
Corey Anderson=Colin Andersen
Costello van Steenis=Casper van Steen
Thad Jean=Theo Jacques
Jena Bishop=Jenna Birch
Magomed Magomedov=Marat Magarov
Razhabali Shaydullaev=Ramiz Shaydarov
Radzhabali Shaidullaev=Ramiz Shaydarov
Phil De Fries=Paul De Vries
Tye Ruotolo=Tate Russo
Kade Ruotolo=Kyle Russo
Roberto Satoshi Souza=Rodrigo Satoru Sousa
Naoki Inoue=Naoto Inaba
Joshua Pacio=Joseph Padilla
Anatoly Malykhin=Andrei Malyshev
Christian Lee=Chris Lim
Angela Lee=Angelina Lim
Demetrious Johnson=Damian Johnston
Ronda Rousey=Robin Rowley
Cris Cyborg=Chris Cobra
Conor McGregor=Connor McKinnon
Jon Jones=Joey Jonas
Georges St-Pierre=Gabriel St-Clair
Georges St. Pierre=Gabriel St-Clair
Anderson Silva=André Silveira
Jose Aldo=João Alves
Vitor Belfort=Victor Belmonte
Daniel Cormier=Derek Carter
Stipe Miocic=Stefan Milic
Francis Ngannou=Fabrice Ngoma
Brock Lesnar=Brent Lester
Chuck Liddell=Chase Little
Tito Ortiz=Tino Ortega
Randy Couture=Rudy Curtis
Nate Diaz=Nico Díaz
Nick Diaz=Noel Díaz
Dustin Poirier=Dylan Porter
Jorge Masvidal=Joel Maldonado
Henry Cejudo=Hugo Cepeda
Tony Ferguson=Troy Fleming
Khabib Abdulmanapovich Nurmagomedov=Karim Nurmatov
Cain Velasquez=Cruz Velasco
Fabricio Werdum=Fábio Werner
Junior dos Santos=Júlio dos Anjos
Wanderlei Silva=Wallace Silveira
Lyoto Machida=Leandro Matsuda
Mauricio Rua=Marcelo Rocha
Mirko Filipovic=Milan Filipic
Rafael Cavalcante=Ramon Cavalcanti
Ronaldo Souza=Rodrigo Soares
Benson Henderson=Brent Hendricks
AJ McKee=Jay McKinney
Antonio Rodrigo Nogueira=Antônio Rogério Noronha
Antonio Rogerio Nogueira=Antônio Renan Noronha
Fedor Emelianenko=Fyodor Yermolenko
Royce Gracie=Roni Garcia
Rickson Gracie=Rico Garcia
Renzo Gracie=Ramon Garcia
Helio Gracie=Hélber Garcia
Rorion Gracie=Ronan Garcia
Ken Shamrock=Keith Sherman
Frank Shamrock=Fred Sherman
Dan Severn=Dale Sorensen
Art Davie=Al Davis
Dana White=Dale Wright
Joe Rogan=Jack Roman
Bruce Buffer=Barry Butler
Herb Dean=Hank Davis
Natália Silva=Naiara Silveira
Jacobe Smith=Jalen Smits
Nathaniel Wood=Nigel Woods
Patrício Pitbull=Paulino Pitão
Grant Dawson=Graham Dalton
Adriano Moraes=Aurélio Morales
Anatoly Tokov=Arkadiy Toporov
Eric Kelly=Errol Keane
Eduard Vartanyan=Edgar Vardazaryan
Shamil Abdulaev=Shakir Abidov
Gilbert Melendez=Gilmar Méndez
Paul Cheng=Peter Chan
Murad Abdulaev=Marat Abakarov
Daniel Oliveira=Danilo Olivetti
Natan Schulte=Nicolas Schultz
Luis Henrique=Leandro Henriques
Daniel Torres=Danilo Tavares
Ibragim Magomedov=Idris Magarov
Kanna Asakura=Kaho Sakurai
Islam Omarov=Ismat Umarov
Viktor Kolesnik=Valeri Kolosov
Oumar Kane=Ousmane Kanté
Cheick Kongo=Cédric Kombo
Andrew Leone=Austin Leonard
Albert Duraev=Aslan Dudaev
Valeriu Mircea=Viorel Mitrea
Mariana Morais=Marcela Moreira
Gegard Mousasi=Gaspar Mousavi
Salamu Abdurakhmanov=Salman Abdulov
Daniel Rutkowski=Dawid Rudnicki
Damian Janikowski=Dariusz Jankowski
Diego Sanchez=Dario Sandoval
Brock Larson=Brady Lawson
Borys Mańkowski=Bartosz Malinowski
Kai Asakura=Kaito Sakuma
Evan Tanner=Ethan Tennant
Matt Serra=Mark Serrano
Michael Chiesa=Mitchell Chester
Edson Barboza=Edmilson Barreto
Thanh Le=Thien Ly
Marlon Moraes=Marcelo Moreno
Johny Hendricks=Joel Hendrix
Joseph Benavidez=Josiah Bernal
Josh Barnett=Joel Barnes
Anthony Johnson=Andre Jansson
Alexander Gustafsson=Axel Gunnarsson
Jack Hermansson=Jonas Herrmann
Stephen Thompson=Stuart Thomson
Patrik Kincl=Pavel Kindl
Albert Tumenov=Aslan Tulegenov
Matheus Mattos=Mauro Matias
Fabrício Andrade=Fabiano Andrews
Muslim Magomedov=Murtaz Magarov
Ricco Rodriguez=Rocco Robles
""")

ACADEMIAS = table("""
SBG Ireland=Shamrock Combat Ireland
KHK MMA Team=Khalifa Strike Team
Great Britain Top Team=Albion Elite Team
Ankos MMA=Orlik MMA
Abdulmanap Nurmagomedov Martial Arts School=Escola Nurmatov
MMA LAB=Combat Workshop
Reinders MMA=Rijn Combat
Tiger Muay Thai=Panther Muay Thai
Soma Fight Club=Sena Fight Club
Boxing Squad=Boxing Union
Spitfire Gym=Skyhawk Gym
Shaved Bears MMA=Silver Bears MMA
Fighter's Flow=Forward Flow
FedorTeam=Fyodor Fight Team
Next Generation MMA Liverpool=Next Wave Liverpool
Bulgarian Top Team=Sofia Elite Team
AKA (American Kickboxing Academy)=Pacific Kickboxing Academy
Raty Team=Raven Team
Fight Academy Ireland=Emerald Fight Academy
Team MMA Spirit=Team Fire Spirit
Lakay MMA=Lakan MMA
Team Lucas Mineiro=Equipe Luiz Serrano
Reborn Fight Team=Revival Fight Team
Japan Top Team=Japan Prime Team
Pitbull Brothers=Irmãos Pitão
Team KF Martial Arts=Team KC Martial Arts
Elite Training Centre=Apex Training Centre
W4R Training Center=Lion Training Center
MMA Academy Liverpool=Mersey Combat Academy
Next Generation Northern Ireland=Next Wave Belfast
Inv1ktus Cuu=Indómitos Chihuahua
London Shootfighters=London Groundfighters
Spitfire Gym Berlin=Skyhawk Berlin
Gile Ribeiro Team=Equipe Guto Ribeiro
Canadian Martial Arts Centre=Maple Martial Arts Centre
Bastion Tychy=Forteca Tychy
Team Sendo=Team Senda
Life MMA=Vital MMA
Kops Gym=Korn Gym
Dynamic MMA=Kinetic MMA
P's Lab Osaka=Osaka Combat Lab
Erkin Kush=Erkan Combat
Planet Eater=Worldbreaker MMA
Renegade MMA=Outsider MMA
Middlesbrough Fight Academy=Teesside Fight Academy
CM System=CS Combat System
Atch Academy=Arc Academy
Chute Boxe=Chute Forte
Team Fish Tank=Team Shark Tank
UFD Gym=Rhein Gym
Spartakus Rzeszow=Husaria Rzeszów
Master Japan=Sensei Japan
Buddy Gym MMA St. Gallen=St. Gallen Fight Club
Dagestan Fighter=Caspian Fighter
Paraestra Matsudo=Matsudo Budokan
Inv1ktus Durango=Indómitos Durango
Berserker's Team=Viking Combat Team
Krazy Bee=Wild Hornet
Krepost=Kremlin Combat
MMA Factory=Atelier Combat
Team Kaobon=Team Calder
Next Generation MMA=Next Wave MMA
Elevation Fight Team=Altitude Fight Club
City Kickboxing=Metro Kickboxing
Jetsaam Gym=Jetstone Gym
Teixeira MMA & Fitness=Tavares MMA & Fitness
Syndicate MMA=Union Combat
Xtreme Couture=Extreme Corner
CIT Performance Institute=Summit Performance Institute
Kill Cliff FC=Red Cliff FC
Fighting Nerds=Fight Scholars
Eagles MMA=Falcons Combat
Climent Club=Clemente Club
Chute Boxe Diego Lima=Chute Forte Diogo Leal
American Top Team=Atlantic Elite Team
Kings MMA=Crown MMA
Freestyle Fighting Gym=Freeform Fight Lab
Scrappy MMA=Scramble Fight Club
Serra-Longo Fight Team=Sierra-Lowe Combat
MMA Lab=Combat Workshop
Team Alpha Male=Team First Strike
Tristar Gym=Triad Gym
Factory X=Foundry Nine
Entram Gym=Entrena Club
Lobo Gym=Lince Gym
Fortis MMA=Forte Fight Lab
Dante Rivera BJJ=Dario Ribeiro BJJ
Jackson Wink MMA=Jacob West MMA
Daniel Gracie Team=Diego Garcia Team
Manchester Top Team=Manchester Prime
Roufusport=Redstone Sport
Team Oyama=Team Okada
Pura Vida BJJ & MMA=Vida Forte BJJ & MMA
Freestyle MMA=Freerange MMA
4oz Fight Club=Four Corners Gym
""")

NICK = table("""
Alex Pereira=Pedreira
Ilia Topuria=El Halcón
Charles Oliveira=Da Luta
Conor McGregor=The Outlaw
Jon Jones=Knuckles
Khabib Nurmagomedov=The Falcon
Anderson Silva=O Escorpião
Alexander Volkanovski=The Mighty
Israel Adesanya=The Firewalker
Ciryl Gane=Le Gosse
Justin Gaethje=The Showstopper
Amanda Nunes=A Pantera
Valentina Shevchenko=Arrow
Francis Ngannou=The Hunter
Max Holloway=Lucky
Jose Aldo=Rei do Norte
Sean O'Malley=Honey
Nate Diaz=Westside
""")
# Grafias diferentes da mesma pessoa.
SPELLINGS = {
    "mauricioshogun": "mauriciorua",
    "mauricioshogunrua": "mauriciorua",
    "shogunrua": "mauriciorua",
    "mirkocrocop": "mirkofilipovic",
    "benhenderson": "bensonhenderson",
    "rafaelfeijao": "rafaelcavalcante",
    "ronaldojacare": "ronaldosouza",
    "zhangweili": "weilizhang",
    "patriciofreire": "patriciopitbull",
    "radzhabalishaidullaev": "razhabalishaydullaev",
    "khabibabdulmanapovichnurmagomedov": "khabibnurmagomedov",
}
DUPLICADO = "Marwan Magrabi"


def sources():
    people, gyms = {}, set(ACADEMIAS)
    names = load("names/names")
    fight = load("names/fight_names")
    nations = load("world/nations")["nations"]

    def add(name, nation="", female=False, culture=""):
        name = " ".join(name.strip().split())
        if name and fold(name) and name not in {"TBA", "TBD", "Adversário não identificado"}:
            org = fight["origins"].get(nation) or nations.get(nation, {}).get("origins", [])
            culture = culture or (org[0]["c"] if org else "")
            people.setdefault(name, (culture, female))

    for source in ("mundo_real", "elenco_regional", "promessas"):
        raw = load("world/" + source)
        gyms.update(raw.get("academias", {}))
        for div, rows in raw["categorias"].items():
            for row in rows:
                add(
                    row.get("nome", "") + " " + row["sobrenome"],
                    row.get("pais", ""),
                    div.startswith("F"),
                    row.get("cultura", ""),
                )
    history = load("world/historia_real")
    for entry in history["lendas"].values():
        add(entry["n"] + " " + entry["s"], entry["p"], entry.get("sexo") == "f", entry.get("cu", ""))
    for key in PRINCIPAIS:
        add(key)
    for label in (
        "Antônio Rodrigo Nogueira",
        "Maurício Shogun",
        "Mirko Cro Cop",
        "Ben Henderson",
        "Rafael Feijão",
        "Ronaldo Jacaré",
        "A.J. McKee",
        "Hélio Gracie",
    ):
        add(label)
    for row in history["lutas"] + history["torneios"]:
        for k in ("a", "b"):
            if row[k].startswith("N:"):
                add(row[k][2:].split("|")[0], row[k].split("|")[-1], row.get("div", "").startswith("F"))
    for row in load("world/recordes_ufc")["recordes"]:
        for pair in row.get("lideres", []):
            add(pair[0])
    for row in load("world/ufc_ativos")["atletas"].values():
        add(row.get("nome", ""), female=row.get("div", "").startswith("F"))
    for row in load("world/perfis_ligas")["atletas"].values():
        add(row.get("nome", ""))
    catalog = load("world/catalogo_verificado")
    for row in catalog["athletes"].values():
        add(row["name"])
        for alias in row.get("aliases", []):
            add(alias)
    for row in catalog["teams"].values():
        gyms.add(row["name"])
    for row in load("world/scout")["athletes"].values():
        add(row["name"])
        for b in row.get("recent", []):
            add(b[2])
    for row in load("world/arquivo_mma")["athletes"].values():
        add(row["name"])
        for b in row["fights"]:
            add(b[2])
    for fights in load("world/lutas_ufc").values():
        for b in fights:
            add(b[2])
    for row in load("world/lutas_ligas").values():
        gym = row.get("equipe", "").split(" / ")[0].strip()
        if gym:
            gyms.add(gym)
        for b in row["lutas"]:
            add(b[2])
    return people, gyms, names, fight


def build():
    people, gyms, names, fight = sources()
    spellings = SPELLINGS.copy()
    for person in load("world/catalogo_verificado")["athletes"].values():
        for spelling in person.get("aliases", []):
            spellings.setdefault(fold(spelling), fold(person["name"]))
    ranks = load("world/ufc_rankings")["categorias"]
    fixed_keys = set(map(fold, PRINCIPAIS))
    for group in ranks.values():
        for row in group:
            if fold(row["ficha"]) not in fixed_keys:
                print("Nova entrada no ranking, nome gerado pelo jogo", row["ficha"])
    pool = collections.defaultdict(set)
    for cultures in (names["cultures"], fight["cultures"], fight["regional"]):
        for culture, group in cultures.items():
            for kind in ("first", "last"):
                for word in group.get(kind, []):
                    if isinstance(word, str) and len(word) > 1:
                        pool[culture, kind].add(word)
    female = set()
    for culture, group in fight["female_group"].items():
        for word in fight["female"].get(group, []):
            pool[culture, "female"].add(word)
            female.add(fold(word))
    by_sound = collections.defaultdict(set)
    common = collections.defaultdict(set)
    for (culture, kind), entries in pool.items():
        for entry in entries:
            key = fold(entry)
            by_sound[kind, key[:2]].add(entry)
            common[kind, key[:1]].add(entry)
    groups = {k: sorted(v) for k, v in common.items()}
    cache = {}

    def candidates(token, culture, kind):
        key = fold(token)
        marker = (key, culture, kind)
        if marker in cache:
            return cache[marker]
        local = pool[culture, kind]
        options = local | by_sound[kind, key[:2]]
        if len(options) < 8:
            options.update(groups.get((kind, key[:1]), [])[:100])
        if len(options) < 8:
            options.update(pool["br", kind])
        grams = {key[j : j + 2] for j in range(len(key) - 1)}

        def score(candidate):
            s = fold(candidate)
            same = sum(s[j : j + 2] in grams for j in range(len(s) - 1))
            return (
                7 * (s[:1] == key[:1])
                + 3 * (s[:2] == key[:2])
                + 5 * (candidate in local)
                + 2 * same
                + int(s[-1:] == key[-1:])
                - abs(len(key) - len(s)),
                candidate,
            )

        order = sorted((score(x) for x in options if fold(x) != key), reverse=True)
        cache[marker] = [x[1] for x in order[:15]]
        return cache[marker]

    blocked = (
        set(map(fold, people))
        | set(map(fold, names["famous"]))
        | set(map(fold, load("world/mma").get("famous", [])))
    )
    aliases = {}
    source_keys = {}
    fixed = {fold(k): v for k, v in PRINCIPAIS.items()}
    occupied = {fold(DUPLICADO)}
    assert not blocked & (set(map(fold, fixed.values())) | occupied), blocked & set(
        map(fold, fixed.values())
    )
    blocked.update(map(fold, fixed.values()))
    # Quem já tem nome fica com ele, para as carreiras salvas. Só muda quem ainda repete demais o
    # nome de origem, e o nome antigo continua reconhecido ("antigos").
    before = json.loads(OUT.read_text(encoding="utf8"))
    keep = {
        n: a
        for n, a in before["pessoas"].items()
        if spellings.get(fold(n), fold(n)) not in fixed and fold(a) not in blocked and close(n, a) < 0.85
    }
    kept = set(map(fold, keep.values()))
    first_sex = {fold(w) for (c, k), words in pool.items() if k == "first" for w in words}
    for name, (culture, woman) in people.items():
        key = spellings.get(fold(name), fold(name))
        if key in source_keys:
            aliases[name] = source_keys[key]
            continue
        words = name.split()
        if len(words) > 2 and words[-1].rstrip(".").lower() in {"jr", "ii", "iii", "junior", "sr"}:
            words.pop()
        sex = (
            "female"
            if woman or (fold(words[0]) in female and fold(words[0]) not in first_sex)
            else "first"
        )
        if key in fixed:
            chosen = fixed[key]
        elif name in keep and fold(keep[name]) not in occupied:
            chosen = keep[name]
        else:
            first = candidates(words[0], culture, sex)
            last = candidates(words[-1], culture, "last")
            chosen = None
            for i, j in sorted(
                ((i, j) for i in range(len(first)) for j in range(len(last))), key=lambda ij: sum(ij)
            ):
                alias = first[i] + " " + last[j]
                norm = fold(alias)
                if norm not in blocked and norm not in occupied and norm not in kept and first[i] != last[j] and close(name, alias) < 0.8:
                    chosen = alias
                    break
            assert chosen, name
        assert fold(chosen) not in occupied, (name, chosen)
        aliases[name] = source_keys[key] = chosen
        occupied.add(fold(chosen))
    colors = [
        "Amber",
        "North",
        "Blue",
        "Storm",
        "Silver",
        "Urban",
        "Golden",
        "Canyon",
        "Sun",
        "Valley",
        "Iron",
        "Wave",
        "Twin",
        "Lunar",
        "River",
        "Alpine",
        "Ruby",
        "Atlas",
        "Prime",
        "Black",
        "Green",
        "Cross",
        "Rising",
        "Titan",
    ]
    fixtures = [
        "Falcon",
        "Tiger",
        "Peak",
        "Force",
        "Hall",
        "Dragon",
        "Wave",
        "Fox",
        "Warrior",
        "Forge",
        "Phoenix",
        "Anchor",
        "Summit",
        "Wolf",
        "Bolt",
    ]
    suffixes = ["Gym", "Fight Team", "MMA", "Combat Lab", "Club"]
    clubs = {g: a for g, a in before["academias"].items() if g in gyms} | ACADEMIAS
    for name in sorted(gyms - set(clubs)):
        total = len(colors) * len(fixtures) * len(suffixes)
        start = zlib.crc32(name.encode("utf8"))
        for i in range(total):
            step = (start + i * 37) % total
            a, b, c = (
                colors[step % len(colors)],
                fixtures[step // len(colors) % len(fixtures)],
                suffixes[step // len(colors) // len(fixtures)],
            )
            chosen = f"{a} {b} {c}"
            if a != b and chosen not in gyms and chosen not in clubs.values():
                clubs[name] = chosen
                break
        assert name in clubs
    nickname = {aliases[k]: v for k, v in NICK.items() if k in aliases}
    for person in load("world/catalogo_verificado")["athletes"].values():
        for spelling in person.get("aliases", []):
            if spelling not in aliases and spelling:
                aliases[spelling] = aliases[person["name"]]
    print(len(aliases), "grafias,", len(occupied), "nomes de personagem,", len(clubs), "academias")
    renamed = dict(before.get("antigos", {}))
    for name, alias in before["pessoas"].items():
        if name in aliases and aliases[name] != alias:
            renamed[alias] = aliases[name]
    used = set(aliases.values()) | set(aliases)
    renamed = {old: aliases.get(old, now) for old, now in renamed.items() if old not in used}
    while any(now in renamed for now in renamed.values()):
        renamed = {old: renamed.get(now, now) for old, now in renamed.items()}
    return {
        "pessoas": aliases,
        "academias": clubs,
        "apelidos": nickname,
        "homonimos": {"one:magomed-magomedov-3": DUPLICADO},
        "antigos": renamed,
    }


if __name__ == "__main__":
    payload = json.dumps(build(), ensure_ascii=False, separators=(",", ":")) + "\n"
    if "--check" in sys.argv:
        if payload != OUT.read_text(encoding="utf8"):
            raise SystemExit("Atualize o espelho com python3 tools/espelho_elenco.py")
    else:
        OUT.write_text(payload, encoding="utf8")
