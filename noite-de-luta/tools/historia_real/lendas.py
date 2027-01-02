# -*- coding: utf-8 -*-
"""As lendas do Mundo real (1.78): campeões e nomes que marcaram o UFC de 1993 a 2026.

Mesmo formato de tools/historia/lendas.py. Cartéis e anos aproximados (de memória e da
Wikipedia), para a versão pessoal da dona do projeto. Quem tem fim=None ainda luta: no mundo real
é o lutador do elenco (data/world/mundo_real.json) com o mesmo nome e sobrenome.
"""

L = {}

# Cultura do nome e etnia do rosto por país (o resto vem em cu=/et=).
CU = {"USA": ("us", "nor"), "BRA": ("br", "mix"), "RUS": ("ru", "slv"), "ENG": ("en", "nor"), "IRL": ("ie", "cel"),
      "FRA": ("fr", "eur"), "NED": ("nl", "nor"), "BLR": ("east_slav", "slv"), "CRO": ("hr", "bal"), "CAN": ("en", "nor"),
      "NZL": ("en", "nor"), "AUS": ("en", "nor"), "MEX": ("mx", "lat"), "JPN": ("jp", "eas"), "CHN": ("cn", "eas"),
      "KGZ": ("ru", "slv"), "POL": ("pl", "slv"), "CZE": ("cz", "slv"), "GEO": ("ge", "cau"), "NGA": ("ng", "afr"),
      "RSA": ("rsa", "eur"), "SWE": ("se", "nor"), "ECU": ("ec", "lat"), "MDA": ("ro", "slv"), "ARM": ("am", "cau"),
      "UKR": ("ua", "slv"), "KAZ": ("kz", "cas"), "PER": ("pe", "and"), "VEN": ("ve", "lat")}
# Altura e envergadura típicas por categoria (quando a ficha não diz).
ALT = {"M57": (165, 168), "M61": (170, 173), "M66": (173, 178), "M70": (177, 182), "M77": (182, 188), "M84": (186, 193),
       "M93": (189, 196), "M120": (192, 199), "F52": (162, 163), "F57": (166, 168), "F61": (170, 172), "F66": (173, 175)}


def _split(n, ko, sub, prof):
    if ko is None and sub is None:
        a = round(n * prof[0])
        b = round(n * prof[1])
        return [a, b, n - a - b]
    ko = ko or 0
    sub = sub or 0
    return [ko, sub, max(0, n - ko - sub)]


def R(key, nome, sobrenome, apelido, pais, nasc, div, base, rec, fim, nivel, tracos=("disciplinado", "guerreiro"),
      bio=(), ko=None, sub=None, kol=None, subl=None, base2="", cidade="", cu=None, et=None, alt=None, env=None,
      pop=75, estreia=None, sexo=None, canhoto=False, ff=False):
    assert key not in L, key
    p = [int(x) for x in rec.split("-")] + [0, 0]
    w, l, d = p[0], p[1], p[2]
    cu0, et0 = CU.get(pais, ("en", "eur"))
    a0, e0 = ALT[div]
    by = nasc if isinstance(nasc, list) else [nasc, 6]
    L[key] = {
        "n": nome, "s": sobrenome, "a": apelido, "p": pais, "c": cidade, "cu": cu or cu0, "et": et or et0,
        "nasc": by, "div": div, "base": base, "base2": base2, "alt": alt or a0, "env": env or e0,
        "rec": [w, l, d, 0], "kw": _split(w, ko, sub, (0.45, 0.25)), "kl": _split(l, kol, subl, (0.4, 0.2)),
        "estreia": estreia or by[0] + 22, "fim": fim, "nivel": nivel, "tracos": list(tracos), "pop": pop,
        "bio": list(bio), "canhoto": canhoto, "ativo": fim is None, "sexo": sexo or ("f" if div.startswith("F") else "m"),
        "ff": ff, "pot": 0, "amador": None,
    }
    if not cidade:
        del L[key]["c"]


# --- Os pioneiros (1993-1997) ---------------------------------------------------------------

R("royce", "Royce", "Gracie", "", "BRA", [1966, 12], "M84", "bjj", "15-2-3", 2016, 86, ("humilde", "frio"), [
    "Filho de Hélio Gracie, foi escolhido pela família para mostrar o jiu-jítsu ao mundo no primeiro UFC, em 1993.",
    "Ganhou três dos quatro primeiros torneios de kimono, finalizando homens muito maiores.",
    "Entrou no primeiro Hall da Fama do UFC, em 2003."], sub=11, ko=2, cidade="Rio de Janeiro", et="eur", estreia=1983, pop=95)
R("kshamrock", "Ken", "Shamrock", "The World's Most Dangerous Man", "USA", [1964, 2], "M93", "catch", "28-17-2", 2016, 82,
  ("encrenqueiro", "guerreiro"), [
    "Vindo do Pancrase japonês, foi o grande rival de Royce Gracie nos primeiros torneios.",
    "Campeão do superfight do UFC e primeiro a entrar no Hall da Fama ao lado de Royce, em 2003."], sub=13, ko=12, estreia=1993)
R("severn", "Dan", "Severn", "The Beast", "USA", [1958, 6], "M120", "wrestling", "101-19-7", 2013, 80, ("disciplinado", "frio"), [
    "Lutador olímpico de luta livre que venceu o UFC 5 e o Ultimate Ultimate 95.",
    "Lutou mais de cem vezes e entrou no Hall da Fama em 2005."], estreia=1994)
R("taktarov", "Oleg", "Taktarov", "The Russian Bear", "RUS", [1967, 8], "M120", "sambo", "17-5-2", 2007, 76, ("guerreiro", "frio"), [
    "Sambista russo que ganhou o UFC 6 finalizando Tank Abbott.",
    "Depois virou ator de cinema em Hollywood."], sub=12, estreia=1994)
R("ruas", "Marco", "Ruas", "The King of the Streets", "BRA", [1961, 1], "M120", "luta_livre", "9-4-1", 2007, 78, ("estrategista", "guerreiro"), [
    "Mestre de luta livre e muay thai do Rio, campeão do UFC 7.",
    "Chamou o próprio estilo de vale-tudo completo antes de existir a palavra MMA."], estreia=1984, cidade="Rio de Janeiro", et="eur")
R("frye", "Don", "Frye", "The Predator", "USA", [1965, 11], "M120", "wrestling", "20-9-1", 2011, 78, ("showman", "guerreiro"), [
    "Bombeiro do Arizona de bigode famoso, venceu o UFC 8 e o Ultimate Ultimate 96.",
    "Depois virou ídolo no Pride. Hall da Fama em 2016."], estreia=1996)
R("coleman", "Mark", "Coleman", "The Hammer", "USA", [1964, 12], "M120", "wrestling", "16-10", 2010, 82, ("guerreiro", "obcecado"), [
    "O pai do ground and pound: lutador olímpico que venceu o UFC 10 e o UFC 11.",
    "Primeiro campeão dos pesados do UFC, em 1997, e depois campeão do Grand Prix do Pride em 2000."], estreia=1996)
R("msmith", "Maurice", "Smith", "", "USA", [1961, 12], "M120", "kickboxing", "12-14", 2000, 78, ("frio", "estrategista"), [
    "Campeão mundial de kickboxing que provou que um striker podia vencer um lutador de wrestling no chão.",
    "Tomou o cinturão de Mark Coleman em 1997."], et="afr", cu="afam", estreia=1991)
R("rutten", "Bas", "Rutten", "El Guapo", "NED", [1965, 2], "M120", "kyokushin", "28-4-1", 1999, 85, ("showman", "frio"), [
    "Lenda do Pancrase no Japão, venceu Kevin Randleman pelo cinturão dos pesados em 1999.",
    "Se aposentou campeão e virou comentarista. Hall da Fama em 2015."], estreia=1993)
R("randleman", "Kevin", "Randleman", "The Monster", "USA", [1971, 8], "M120", "wrestling", "17-16", 2011, 80, ("guerreiro", "nervoso"), [
    "Campeão universitário de luta livre por Ohio State, campeão dos pesados do UFC em 1999.",
    "Morreu em 2016, aos 44 anos."], et="afr", cu="afam", estreia=1996)

# --- Pesados -------------------------------------------------------------------------------

R("couture", "Randy", "Couture", "The Natural", "USA", [1963, 6], "M93", "greco", "19-11", 2010, 88, ("disciplinado", "lider"), [
    "Militar e lutador olímpico de greco-romana, foi campeão dos pesados três vezes e dos meio-pesados duas.",
    "Voltou da aposentadoria aos 43 anos para tomar o cinturão de Tim Sylvia.",
    "Hall da Fama em 2006."], estreia=1997, pop=92)
R("barnett", "Josh", "Barnett", "The Warmaster", "USA", [1977, 11], "M120", "catch", "35-8", 2016, 84, ("frio", "estrategista"), [
    "O mais jovem campeão dos pesados do UFC, aos 24 anos, em 2002.",
    "Perdeu o cinturão no antidoping e virou astro no Japão."], estreia=1997)
R("ricco", "Ricco", "Rodriguez", "Suave", "USA", [1977, 8], "M120", "bjj", "53-26", 2016, 79, ("festeiro", "guerreiro"), [
    "Campeão mundial de jiu-jítsu que tomou o cinturão vago de Randy Couture em 2002."], cu="mx", et="lat", estreia=1999)
R("sylvia", "Tim", "Sylvia", "The Maine-iac", "USA", [1976, 3], "M120", "boxe", "31-10", 2015, 82, ("cauteloso", "disciplinado"), [
    "Gigante de 2,03 m que foi campeão dos pesados duas vezes."], alt=203, env=206, estreia=2001)
R("mir", "Frank", "Mir", "", "USA", [1979, 5], "M120", "bjj", "19-13", 2021, 83, ("estrategista", "falastrao"), [
    "Quebrou o braço de Tim Sylvia para ganhar o cinturão em 2004.",
    "Um acidente de moto o tirou da categoria por mais de um ano."], estreia=2001)
R("arlovski", "Andrei", "Arlovski", "The Pit Bull", "BLR", [1979, 2], "M120", "sambo", "34-24", 2025, 84, ("disciplinado", "guerreiro"), [
    "Sambista bielorrusso, campeão dos pesados em 2005 e o homem com mais vitórias da história da categoria."], estreia=1999)
R("lesnar", "Brock", "Lesnar", "", "USA", [1977, 7], "M120", "wrestling", "5-3", 2016, 84, ("showman", "matador"), [
    "Astro do wrestling profissional que virou campeão dos pesados com só quatro lutas de MMA.",
    "Fez do UFC 100 a noite mais vendida da história até então."], estreia=2007, pop=95)
R("cain", "Cain", "Velasquez", "", "USA", [1982, 7], "M120", "wrestling", "14-3", 2019, 92, ("disciplinado", "obcecado"), [
    "Filho de imigrantes mexicanos, campeão dos pesados duas vezes com um ritmo que ninguém aguentava.",
    "Lesões nas costas e nos joelhos encurtaram a carreira."], cu="mx", et="lat", estreia=2006)
R("jds", "Junior", "dos Santos", "Cigano", "BRA", [1984, 1], "M120", "boxe", "21-10", 2021, 88, ("humilde", "guerreiro"), [
    "Ex-ajudante de cozinha de Salvador, nocauteou Cain Velasquez em 64 segundos na estreia do UFC na TV aberta americana."],
  ko=15, cidade="Salvador", estreia=2006)
R("werdum", "Fabrício", "Werdum", "Vai Cavalo", "BRA", [1977, 7], "M120", "bjj", "24-9-1", 2020, 88, ("falastrao", "estrategista"), [
    "Campeão mundial de jiu-jítsu que finalizou Fedor e depois tomou o cinturão de Cain Velasquez no México."], sub=11,
  cidade="Porto Alegre", et="eur", estreia=2002)
R("miocic", "Stipe", "Miocic", "", "USA", [1982, 8], "M120", "boxe", "20-5", 2024, 91, ("humilde", "disciplinado"), [
    "Bombeiro de Cleveland, o pesado com mais defesas seguidas da história do UFC.",
    "A trilogia com Daniel Cormier definiu a categoria."], cu="hr", et="bal", estreia=2010)
R("dc", "Daniel", "Cormier", "DC", "USA", [1979, 3], "M93", "wrestling", "22-3", 2020, 93, ("lider", "falastrao"), [
    "Lutador olímpico que foi campeão de duas categorias ao mesmo tempo.",
    "Só perdeu para Jon Jones e Stipe Miocic. Hall da Fama em 2022."], cu="afam", et="afr", alt=180, env=183, estreia=2009)
R("ngannou", "Francis", "Ngannou", "The Predator", "FRA", [1986, 9], "M120", "boxe", "18-3", 2023, 91, ("matador", "humilde"), [
    "Saiu de Camarões, atravessou o deserto e dormiu na rua em Paris antes de virar o maior nocauteador do UFC.",
    "Deixou o UFC campeão numa briga de contrato e foi para a PFL e o boxe."], cu="cm", et="afr", ko=12, estreia=2013, pop=90)
R("jones", "Jon", "Jones", "Bones", "USA", [1987, 7], "M93", "wrestling", "28-1", 2025, 97, ("matador", "encrenqueiro"), [
    "O campeão mais jovem da história do UFC, aos 23 anos, e para muitos o maior de todos.",
    "Só perdeu por desclassificação, por cotoveladas ilegais.",
    "Campeão dos meio-pesados e dos pesados; perdeu cinturões no escritório por problemas fora do octógono."],
  cu="afam", et="afr", alt=193, env=215, estreia=2008, pop=96)

# --- Meio-pesados ----------------------------------------------------------------------------

R("fshamrock", "Frank", "Shamrock", "The Legend", "USA", [1972, 12], "M84", "catch", "23-10-2", 2009, 88, ("estrategista", "frio"), [
    "Irmão adotivo de Ken, primeiro campeão da categoria abaixo dos pesados, de 1997 a 1999.",
    "Se aposentou invicto como campeão por falta de adversários."], estreia=1994)
R("tito", "Tito", "Ortiz", "The Huntington Beach Bad Boy", "USA", [1975, 1], "M93", "wrestling", "21-12-1", 2018, 86,
  ("falastrao", "showman"), [
    "O primeiro grande vilão do UFC: cinco defesas seguidas e a rixa com Ken Shamrock.",
    "Hall da Fama em 2012."], cu="mx", et="lat", estreia=1997, pop=88)
R("belfort", "Vitor", "Belfort", "The Phenom", "BRA", [1977, 4], "M84", "boxe", "26-14", 2018, 87, ("matador", "nervoso"), [
    "Venceu o torneio dos pesados do UFC 12 aos 19 anos e foi campeão dos meio-pesados em 2004.",
    "O nocauteador mais rápido de uma geração."], ko=18, cidade="Rio de Janeiro", et="eur", estreia=1996)
R("liddell", "Chuck", "Liddell", "The Iceman", "USA", [1969, 12], "M93", "kickboxing", "21-9", 2018, 89, ("matador", "festeiro"), [
    "O moicano mais famoso do esporte: quatro defesas, todas por nocaute.",
    "Foi o rosto do UFC no estouro dos anos 2000. Hall da Fama em 2009."], ko=13, estreia=1998, pop=95)
R("rampage", "Quinton", "Jackson", "Rampage", "USA", [1978, 6], "M93", "wrestling", "38-14", 2019, 87, ("showman", "matador"), [
    "Do Pride ao UFC: nocauteou Chuck Liddell para ganhar o cinturão em 2007."], cu="afam", et="afr", estreia=1999)
R("griffin", "Forrest", "Griffin", "", "USA", [1979, 7], "M93", "mma", "19-7", 2012, 83, ("humilde", "guerreiro"), [
    "Policial da Geórgia que venceu o primeiro The Ultimate Fighter numa guerra com Stephan Bonnar em 2005.",
    "Aquela luta salvou o UFC. Campeão em 2008, Hall da Fama em 2013."], estreia=2001)
R("evans", "Rashad", "Evans", "Suga", "USA", [1979, 9], "M93", "wrestling", "19-8-1", 2018, 85, ("falastrao", "estrategista"), [
    "Venceu o segundo The Ultimate Fighter e tomou o cinturão de Forrest Griffin em 2008."], cu="afam", et="afr", estreia=2004)
R("machida", "Lyoto", "Machida", "The Dragon", "BRA", [1978, 5], "M93", "karate", "26-11", 2021, 89, ("frio", "estrategista"), [
    "Caratê shotokan de família japonesa de Belém, campeão invicto em 2009.",
    "Fez a era do caratê no MMA."], cidade="Salvador", cu="jp", et="eas", estreia=2003)
R("shogun", "Maurício", "Rua", "Shogun", "BRA", [1981, 11], "M93", "muay_thai", "27-14-1", 2023, 88, ("guerreiro", "humilde"), [
    "Campeão do Grand Prix do Pride em 2005 e dos meio-pesados do UFC em 2010, nocauteando Lyoto Machida.",
    "Escola Chute Boxe de Curitiba."], cidade="Curitiba", et="eur", estreia=2002)
R("glover", "Glover", "Teixeira", "", "BRA", [1979, 10], "M93", "boxe", "33-9", 2023, 85, ("humilde", "lider"), [
    "Ex-jardineiro de Sobrália que virou o campeão mais velho dos meio-pesados, aos 42 anos, em 2021."], cidade="Sobrália", estreia=2002)
R("prochazka", "Jiří", "Procházka", "BJP", "CZE", [1992, 10], "M93", "muay_thai", "31-5-1", None, 89, ("guerreiro", "obcecado"), [
    "Samurai tcheco de Brno, finalizou Glover Teixeira no último minuto da luta do ano de 2022.",
    "Devolveu o cinturão com o ombro machucado."])
R("hill", "Jamahal", "Hill", "Sweet Dreams", "USA", [1991, 5], "M93", "boxe", "12-4", None, 84, ("falastrao", "matador"), [
    "Veio do Contender Series e ganhou o cinturão vago de Glover Teixeira em 2023.",
    "Rompeu o tendão de Aquiles jogando basquete e deixou o cinturão vago."], cu="afam", et="afr")
R("blachowicz", "Jan", "Błachowicz", "Prince of Cieszyn", "POL", [1983, 2], "M93", "kickboxing", "29-11-2", None, 86,
  ("humilde", "frio"), ["O primeiro polonês campeão do UFC, em 2020. Defendeu contra Israel Adesanya."])
R("pereira", "Alex", "Pereira", "Poatan", "BRA", [1987, 7], "M120", "kickboxing", "13-4", None, 92, ("frio", "matador"), [
    "Ex-borracheiro de São Bernardo que venceu Israel Adesanya no kickboxing e no MMA.",
    "Campeão dos médios e duas vezes dos meio-pesados; em 2026 subiu aos pesados."], cu="br", et="and", ko=10)
R("ankalaev", "Magomed", "Ankalaev", "", "RUS", [1992, 6], "M93", "wrestling", "21-2-1", None, 89, ("frio", "cauteloso"), [
    "Daguestanês que tomou o cinturão de Alex Pereira em 2025 e perdeu a revanche no primeiro round."], cu="dag", et="cau")
R("ulberg", "Carlos", "Ulberg", "Black Jag", "NZL", [1990, 11], "M93", "kickboxing", "15-1", None, 88, ("frio", "humilde"), [
    "Kickboxer samoano da City Kickboxing, de Auckland, campeão dos meio-pesados em 2026."], cu="pac", et="pac")

# --- Médios --------------------------------------------------------------------------------

R("menne", "Dave", "Menne", "The Warrior", "USA", [1974, 9], "M84", "mma", "41-18-2", 2010, 78, ("humilde", "guerreiro"), [
    "Primeiro campeão dos médios do UFC, em 2001."], estreia=1992)
R("bustamante", "Murilo", "Bustamante", "", "BRA", [1966, 7], "M84", "bjj", "15-8-1", 2014, 82, ("estrategista", "frio"), [
    "Faixa-preta da Brazilian Top Team, campeão dos médios em 2002.",
    "Deixou o UFC para lutar no Pride."], cidade="Rio de Janeiro", et="eur", estreia=1991)
R("tanner", "Evan", "Tanner", "", "USA", [1971, 2], "M84", "mma", "32-8", 2008, 82, ("humilde", "obcecado"), [
    "Aprendeu a lutar sozinho com fitas de vídeo e foi campeão dos médios em 2005."], estreia=1997)
R("franklin", "Rich", "Franklin", "Ace", "USA", [1974, 10], "M84", "kickboxing", "29-7", 2012, 86, ("disciplinado", "humilde"), [
    "Professor de matemática de Cincinnati que virou campeão dos médios em 2005.",
    "Hall da Fama em 2019."], estreia=1999)
R("anderson", "Anderson", "Silva", "Spider", "BRA", [1975, 4], "M84", "muay_thai", "34-11", 2020, 96, ("showman", "frio"), [
    "Dez defesas seguidas, o recorde do UFC por anos, com golpes que ninguém tinha visto.",
    "O chute frontal em Vitor Belfort e o nocaute de costas na grade viraram filme."], cidade="São Paulo", et="afr", ko=23,
  estreia=1997, pop=97, canhoto=True, alt=188, env=196, base2="bjj")
L["anderson"]["rec"][3] = 1
R("sonnen", "Chael", "Sonnen", "The American Gangster", "USA", [1977, 4], "M84", "wrestling", "31-17-1", 2019,
  84, ("falastrao", "guerreiro"), [
    "Disputou o título dos médios contra Anderson Silva duas vezes e o dos meio-pesados contra Jon Jones.",
    "No Bellator 222, em junho de 2019, anunciou a aposentadoria do MMA após enfrentar Lyoto Machida."],
  ko=8, sub=4, kol=7, subl=9, base2="boxe", cidade="West Linn", estreia=1997, pop=89, alt=185, env=185, canhoto=True)
L["sonnen"]["definitiva"] = True
R("weidman", "Chris", "Weidman", "The All-American", "USA", [1984, 6], "M84", "wrestling", "16-8", 2025, 88, ("disciplinado", "humilde"), [
    "Nocauteou Anderson Silva em 2013 e quebrou a perna dele na revanche."], cu="it", et="med", estreia=2009)
R("rockhold", "Luke", "Rockhold", "", "USA", [1984, 10], "M84", "bjj", "16-6", 2022, 86, ("falastrao", "festeiro"), [
    "Último campeão dos médios do Strikeforce e campeão do UFC em 2015."], estreia=2007)
R("bisping", "Michael", "Bisping", "The Count", "ENG", [1979, 2], "M84", "kickboxing", "30-9", 2017, 86, ("falastrao", "guerreiro"), [
    "O primeiro britânico campeão do UFC: aceitou a luta com Luke Rockhold com duas semanas de aviso e nocauteou.",
    "Lutou anos com um olho só. Hall da Fama em 2019."], estreia=2004)
R("gsp", "Georges", "St-Pierre", "GSP", "CAN", [1981, 5], "M77", "kyokushin", "26-2", 2017, 97, ("disciplinado", "humilde"), [
    "O maior meio-médio da história: nove defesas seguidas e as duas derrotas vingadas.",
    "Voltou depois de quatro anos para ganhar o cinturão dos médios de Michael Bisping.",
    "Hall da Fama em 2020."], cu="fr", et="eur", cidade="Montréal", estreia=2002, pop=96)
R("whittaker", "Robert", "Whittaker", "The Reaper", "AUS", [1990, 12], "M84", "karate", "27-8", None, 90, ("humilde", "guerreiro"), [
    "Primeiro australiano campeão do UFC, depois das duas guerras com Yoel Romero."], cu="en", et="pac")
R("adesanya", "Israel", "Adesanya", "The Last Stylebender", "NGA", [1989, 7], "M84", "kickboxing", "24-5", None, 93,
  ("showman", "frio"), [
    "Nigeriano criado na Nova Zelândia, ex-kickboxer, campeão dos médios duas vezes.",
    "Recuperou o cinturão nocauteando Alex Pereira, o único que o tinha derrotado no kickboxing."])
R("strickland", "Sean", "Strickland", "Tarzan", "USA", [1991, 2], "M84", "boxe", "30-7", None, 88, ("encrenqueiro", "falastrao"), [
    "Zebra que tomou o cinturão de Israel Adesanya em 2023 e voltou a ser campeão em 2026, contra Khamzat Chimaev."])
R("ddp", "Dricus", "du Plessis", "Stillknocks", "RSA", [1994, 1], "M84", "mma", "23-3", None, 90, ("falastrao", "guerreiro"), [
    "Primeiro sul-africano campeão do UFC, em 2024. Finalizou Israel Adesanya."])
R("chimaev", "Khamzat", "Chimaev", "Borz", "SWE", [1994, 5], "M84", "wrestling", "15-1", None, 92, ("matador", "obcecado"), [
    "Checheno criado na Suécia, campeão dos médios invicto em 2025, dominando Dricus du Plessis."], cu="chech", et="cau")

# --- Meio-médios -----------------------------------------------------------------------------

R("miletich", "Pat", "Miletich", "The Croatian Sensation", "USA", [1968, 3], "M77", "mma", "29-8-2", 2023, 84,
  ("lider", "disciplinado"), [
    "Primeiro campeão dos meio-médios, em 1998, e técnico de uma geração de campeões em Iowa.",
    "Hall da Fama em 2014."], cu="hr", et="bal", estreia=1995)
R("newton", "Carlos", "Newton", "The Ronin", "CAN", [1976, 8], "M77", "bjj", "16-10", 2006, 82, ("frio", "showman"), [
    "Finalizou Pat Miletich com o golpe que chamava de dragon sleeper em 2001."], et="afr", cu="afam", estreia=1996)
R("hughes", "Matt", "Hughes", "", "USA", [1973, 10], "M77", "wrestling", "45-9", 2011, 92, ("disciplinado", "frio"), [
    "Fazendeiro de Illinois, campeão dos meio-médios duas vezes e sete defesas no total.",
    "Hall da Fama em 2010."], estreia=1998)
R("penn", "B.J.", "Penn", "The Prodigy", "USA", [1978, 12], "M70", "bjj", "16-14-2", 2019, 92, ("guerreiro", "nervoso"), [
    "Primeiro americano campeão mundial de jiu-jítsu e campeão do UFC em duas categorias.",
    "Hall da Fama em 2015."], cu="pac", et="pac", estreia=2001)
R("serra", "Matt", "Serra", "The Terror", "USA", [1974, 6], "M77", "bjj", "11-7", 2010, 80, ("falastrao", "humilde"), [
    "Venceu Georges St-Pierre em 2007, a maior zebra da história do UFC. Hall da Fama em 2018."], cu="it", et="med", estreia=1998)
R("hendricks", "Johny", "Hendricks", "Bigg Rigg", "USA", [1983, 9], "M77", "wrestling", "18-8", 2018, 86, ("guerreiro", "festeiro"), [
    "Campeão universitário que ganhou o cinturão vago contra Robbie Lawler em 2014."], estreia=2007)
R("lawler", "Robbie", "Lawler", "Ruthless", "USA", [1982, 3], "M77", "boxe", "30-17", 2024, 88, ("guerreiro", "frio"), [
    "Guerreiro de 22 anos de carreira, campeão em 2014 com lutas que viraram clássicos."], estreia=2001)
R("woodley", "Tyron", "Woodley", "The Chosen One", "USA", [1982, 4], "M77", "wrestling", "19-7-1", 2021, 88, ("falastrao", "cauteloso"), [
    "Nocauteou Robbie Lawler em 2016 e fez quatro defesas."], cu="afam", et="afr", estreia=2009)
R("usman", "Kamaru", "Usman", "The Nigerian Nightmare", "NGA", [1987, 5], "M77", "wrestling", "20-5", None, 93,
  ("disciplinado", "frio"), ["Primeiro africano campeão do UFC, cinco defesas entre 2019 e 2021."])
R("edwards", "Leon", "Edwards", "Rocky", "ENG", [1991, 8], "M77", "kickboxing", "22-6", None, 89, ("humilde", "frio"), [
    "Nascido na Jamaica e criado em Birmingham, tomou o cinturão de Kamaru Usman com um chute alto no último minuto."],
  cu="jm", et="afr")
R("belal", "Belal", "Muhammad", "Remember the Name", "USA", [1988, 7], "M77", "wrestling", "24-5", None, 87, ("disciplinado", "falastrao"), [
    "Filho de palestinos de Chicago, campeão dos meio-médios em 2024."], cu="arab", et="arb")
R("jdm", "Jack", "Della Maddalena", "", "AUS", [1996, 9], "M77", "boxe", "18-4", None, 88, ("frio", "humilde"), [
    "Boxeador de Perth que tomou o cinturão de Belal Muhammad em 2025."])
R("makhachev", "Islam", "Makhachev", "", "RUS", [1991, 10], "M77", "combat_sambo", "29-1", None, 96, ("disciplinado", "frio"), [
    "Amigo de infância e aluno de Khabib Nurmagomedov, campeão dos leves com quatro defesas.",
    "Subiu aos meio-médios e virou campeão de duas categorias em 2025."], cu="dag", et="cau", pop=92)

# --- Leves ---------------------------------------------------------------------------------

R("pulver", "Jens", "Pulver", "Little Evil", "USA", [1974, 12], "M70", "boxe", "27-19-1", 2012, 82, ("guerreiro", "nervoso"), [
    "Primeiro campeão dos leves do UFC, em 2001. Venceu B.J. Penn na decisão."], estreia=1999)
R("sherk", "Sean", "Sherk", "The Muscle Shark", "USA", [1973, 8], "M70", "wrestling", "36-4-1", 2010, 84, ("disciplinado", "frio"), [
    "Ganhou o cinturão vago dos leves em 2006 e perdeu no antidoping."], estreia=1999)
R("edgar", "Frankie", "Edgar", "The Answer", "USA", [1981, 10], "M70", "wrestling", "24-11-1", 2022, 88, ("humilde", "guerreiro"), [
    "Venceu B.J. Penn duas vezes e sobreviveu às guerras com Gray Maynard.",
    "Lutou pelo cinturão em três categorias."], cu="it", et="med", estreia=2005)
R("bendo", "Benson", "Henderson", "Smooth", "USA", [1983, 11], "M70", "taekwondo", "30-12", 2024, 86, ("disciplinado", "humilde"), [
    "Campeão dos leves em 2012 com três defesas, todas por decisão."], cu="kr", et="eas", estreia=2006)
R("pettis", "Anthony", "Pettis", "Showtime", "USA", [1987, 1], "M70", "taekwondo", "25-14", 2023, 86, ("showman", "matador"), [
    "O chute na grade no WEC e o cinturão dos leves em 2013, finalizando Benson Henderson."], cu="mx", et="lat", estreia=2007)
R("rda", "Rafael", "dos Anjos", "RDA", "BRA", [1984, 10], "M70", "bjj", "32-17", 2025, 87, ("disciplinado", "guerreiro"), [
    "Niteroiense que dominou Anthony Pettis para ganhar o cinturão em 2015."], cidade="Niterói", et="eur", estreia=2004)
R("alvarez", "Eddie", "Alvarez", "The Underground King", "USA", [1984, 1], "M70", "boxe", "30-8", 2023, 85, ("guerreiro", "falastrao"), [
    "Campeão do Bellator e do UFC, nocauteou Rafael dos Anjos em 2016."], cu="pt", et="med", estreia=2003)
R("mcgregor", "Conor", "McGregor", "The Notorious", "IRL", [1988, 7], "M70", "boxe", "22-6", 2021, 93, ("falastrao", "showman"), [
    "Encanador de Dublin que virou o maior astro da história do UFC.",
    "Nocauteou José Aldo em 13 segundos e foi o primeiro campeão de duas categorias ao mesmo tempo."], ko=19, estreia=2008, pop=99,
  canhoto=True)
R("khabib", "Khabib", "Nurmagomedov", "The Eagle", "RUS", [1988, 9], "M70", "combat_sambo", "29-0", 2020, 97, ("disciplinado", "lider"), [
    "Lutava com ursos quando criança no Daguestão. Se aposentou invicto, 29 a 0, depois de três defesas.",
    "A vitória sobre Conor McGregor em 2018 é o maior pay-per-view da história do UFC."], cu="dag", et="cau", pop=98, ko=8, sub=11)
R("oliveira", "Charles", "Oliveira", "do Bronx", "BRA", [1989, 10], "M70", "bjj", "35-11", None, 92, ("humilde", "guerreiro"), [
    "Do Jardim Vicente de Carvalho, no Guarujá, para o recorde de finalizações e de bônus da história do UFC.",
    "Perdeu o cinturão na balança, por meio quilo."], sub=21)
R("gaethje", "Justin", "Gaethje", "The Highlight", "USA", [1988, 11], "M70", "folkstyle", "27-5", None, 90, ("guerreiro", "showman"), [
    "Mineiro de Safford, no Arizona, das trocas mais violentas da categoria.",
    "Campeão interino duas vezes e, em 2026, campeão linear ao vencer Ilia Topuria na Casa Branca."], cu="us", et="nor")
R("topuria", "Ilia", "Topuria", "El Matador", "GEO", [1997, 1], "M70", "mma", "17-1", None, 94, ("falastrao", "matador"), [
    "Georgiano criado em Alicante, nocauteou Volkanovski, Holloway e Charles Oliveira.",
    "Campeão de duas categorias, perdeu o cinturão dos leves para Justin Gaethje em 2026."])
R("holloway", "Max", "Holloway", "Blessed", "USA", [1991, 12], "M70", "boxe", "27-8", None, 92, ("guerreiro", "showman"), [
    "Havaiano de Waianae, campeão dos penas com o recorde de golpes conectados.",
    "O nocaute de Justin Gaethje no último segundo, apontando para o chão, é um dos momentos da história."], cu="pac", et="pac")

# --- Penas ---------------------------------------------------------------------------------

R("aldo", "José", "Aldo", "Junior", "BRA", [1986, 9], "M66", "muay_thai", "32-9", 2025, 95, ("humilde", "frio"), [
    "Manauara que morou na academia da Nova União, o rei dos penas por dez anos entre WEC e UFC.",
    "Sete defesas no UFC; os chutes na perna viraram marca."], cidade="Manaus", et="mix", estreia=2004, pop=93)
R("volk", "Alexander", "Volkanovski", "The Great", "AUS", [1988, 9], "M66", "mma", "28-4", None, 95, ("disciplinado", "humilde"), [
    "Ex-jogador de rúgbi de Shellharbour, venceu Max Holloway três vezes.",
    "Perdeu o cinturão para Ilia Topuria e o recuperou aos 36 anos, contra Diego Lopes."], cu="mk", et="bal")
R("sterling", "Aljamain", "Sterling", "Funk Master", "USA", [1989, 7], "M66", "wrestling", "25-5", None, 88, ("falastrao", "estrategista"), [
    "Campeão dos galos com três defesas; depois subiu aos penas."], cu="jm", et="afr")

# --- Galos ---------------------------------------------------------------------------------

R("cruz", "Dominick", "Cruz", "The Dominator", "USA", [1985, 3], "M61", "mma", "24-4", 2022, 92, ("estrategista", "falastrao"), [
    "O primeiro campeão dos galos do UFC, que revolucionou o jogo de pernas.",
    "Ficou três anos parado por lesões e voltou para recuperar o cinturão em 2016."], cu="mx", et="lat", estreia=2005)
R("barao", "Renan", "Barão", "", "BRA", [1987, 1], "M61", "muay_thai", "34-9", 2023, 88, ("humilde", "frio"), [
    "Potiguar da Nova União, passou mais de 30 lutas sem perder."], cidade="Natal", estreia=2005)
R("dillashaw", "T.J.", "Dillashaw", "", "USA", [1986, 2], "M61", "wrestling", "17-5", 2022, 89, ("obcecado", "estrategista"), [
    "Tomou o cinturão de Renan Barão em 2014 e o de Cody Garbrandt em 2017. Perdeu o cinturão no antidoping."], estreia=2010)
R("garbrandt", "Cody", "Garbrandt", "No Love", "USA", [1991, 7], "M61", "boxe", "14-6", 2025, 85, ("matador", "nervoso"), [
    "Tirou o cinturão de Dominick Cruz em 2016."], estreia=2013)
R("cejudo", "Henry", "Cejudo", "Triple C", "USA", [1987, 2], "M57", "wrestling", "16-5", 2025, 90, ("falastrao", "disciplinado"), [
    "Campeão olímpico de luta livre em 2008 e campeão de duas categorias do UFC.",
    "Encerrou o reinado de Demetrious Johnson."], cu="mx", et="lat", estreia=2013)
R("yan", "Petr", "Yan", "No Mercy", "RUS", [1993, 2], "M61", "boxe", "21-5", None, 92, ("frio", "matador"), [
    "Siberiano de Omsk, campeão dos galos em 2020 e de novo em 2025, vencendo Merab Dvalishvili."])
R("merab", "Merab", "Dvalishvili", "The Machine", "GEO", [1991, 1], "M61", "wrestling", "21-6", None, 92, ("disciplinado", "humilde"), [
    "O recorde de quedas da história do UFC, campeão dos galos com três defesas em 2025."])
R("omalley", "Sean", "O'Malley", "Suga", "USA", [1994, 10], "M61", "kickboxing", "18-3", None, 88, ("showman", "festeiro"), [
    "Nocauteou Aljamain Sterling em 2023 e virou um dos maiores astros da nova geração."])
R("figueiredo", "Deiveson", "Figueiredo", "Deus da Guerra", "BRA", [1987, 12], "M57", "mma", "25-5-1", None, 89, ("guerreiro", "humilde"), [
    "Paraense de Soure, campeão dos moscas duas vezes na tetralogia com Brandon Moreno."])

# --- Moscas --------------------------------------------------------------------------------

R("dj", "Demetrious", "Johnson", "Mighty Mouse", "USA", [1986, 8], "M57", "mma", "32-4-1", 2024, 97, ("disciplinado", "humilde"), [
    "O primeiro campeão dos moscas e dono do recorde de onze defesas seguidas.",
    "A finalização com suplex em Ray Borg virou o golpe mais famoso da categoria."], cu="afam", et="afr", estreia=2007)
R("moreno", "Brandon", "Moreno", "The Assassin Baby", "MEX", [1993, 12], "M57", "bjj", "23-8-2", None, 88, ("humilde", "guerreiro"), [
    "Primeiro mexicano campeão do UFC, em 2021."])
R("pantoja", "Alexandre", "Pantoja", "The Cannibal", "BRA", [1990, 4], "M57", "bjj", "30-7", None, 90, ("guerreiro", "humilde"), [
    "Do Rio para a American Top Team: campeão dos moscas com quatro defesas."])
R("van", "Joshua", "Van", "The Fearless", "USA", [2001, 10], "M57", "boxe", "18-2", None, 89, ("frio", "humilde"), [
    "Refugiado de Mianmar criado em Houston, o segundo campeão mais jovem da história do UFC, em 2025."], cu="vn", et="sea")

# --- Mulheres ------------------------------------------------------------------------------

R("esparza", "Carla", "Esparza", "Cookie Monster", "USA", [1987, 10], "F52", "wrestling", "20-8", 2024, 84, ("disciplinado", "humilde"), [
    "A primeira campeã dos palhas do UFC, em 2014, e de novo em 2022."], cu="mx", et="lat", estreia=2010)
R("jj", "Joanna", "Jędrzejczyk", "Joanna Champion", "POL", [1987, 8], "F52", "muay_thai", "16-5", 2022, 93, ("falastrao", "obcecado"), [
    "Campeã polonesa de muay thai, cinco defesas seguidas dos palhas.",
    "A guerra com Zhang Weili em 2020 é uma das maiores lutas femininas da história."], estreia=2012)
R("rose", "Rose", "Namajunas", "Thug", "USA", [1992, 6], "F57", "karate", "14-7", None, 89, ("humilde", "frio"), [
    "Campeã dos palhas duas vezes, as duas com nocaute na primeira conquista."], cu="lt", et="slv")
R("andrade", "Jéssica", "Andrade", "Bate Estaca", "BRA", [1991, 9], "F52", "mma", "26-14", None, 86, ("guerreiro", "humilde"), [
    "Paranaense de Umuarama, campeã dos palhas com um bate-estaca em Rose Namajunas."])
R("zhang", "Weili", "Zhang", "Magnum", "CHN", [1990, 8], "F52", "sanda", "26-5", None, 93, ("disciplinado", "guerreiro"), [
    "A primeira campeã chinesa do UFC, duas vezes campeã dos palhas.",
    "Em 2025 subiu ao peso-mosca para desafiar Valentina Shevchenko."])
R("dern", "Mackenzie", "Dern", "", "BRA", [1993, 3], "F52", "bjj", "17-5", None, 87, ("showman", "humilde"), [
    "Campeã mundial de jiu-jítsu, filha de Wellington Megaton, campeã dos palhas em 2025."], et="eur")
R("montano", "Nicco", "Montaño", "", "USA", [1988, 12], "F57", "mma", "4-3", 2019, 75, ("nervoso", "humilde"), [
    "Venceu o The Ultimate Fighter e foi a primeira campeã dos moscas, em 2017."], cu="mx", et="lat", estreia=2015)
R("shevchenko", "Valentina", "Shevchenko", "Bullet", "KGZ", [1988, 3], "F57", "muay_thai", "25-4-1", None, 95,
  ("disciplinado", "frio"), [
    "Nascida no Quirguistão, campeã mundial de muay thai, dona da categoria dos moscas por quase uma década.",
    "Deixou o cinturão vago por lesão em 2026."])
R("grasso", "Alexa", "Grasso", "", "MEX", [1993, 8], "F57", "boxe", "16-5-1", None, 88, ("humilde", "frio"), [
    "Primeira mexicana campeã do UFC, finalizou Valentina Shevchenko em 2023."])
R("natalia", "Natália", "Silva", "", "BRA", [1997, 3], "F57", "karate", "20-5-1", None, 89, ("frio", "humilde"), [
    "Mineira de Belo Horizonte, campeã dos moscas em 2026."])
R("rousey", "Ronda", "Rousey", "Rowdy", "USA", [1987, 2], "F61", "judo", "12-2", 2016, 93, ("showman", "matador"), [
    "Medalhista olímpica de judô que convenceu o UFC a abrir as portas para as mulheres.",
    "Seis defesas, quase todas no primeiro round. Hall da Fama em 2018."], sub=9, ko=3, estreia=2011, pop=98)
R("holm", "Holly", "Holm", "The Preacher's Daughter", "USA", [1981, 10], "F61", "boxe", "15-7", 2024, 86, ("humilde", "disciplinado"), [
    "Campeã mundial de boxe que nocauteou Ronda Rousey com um chute alto em 2015."], estreia=2011)
R("tate", "Miesha", "Tate", "Cupcake", "USA", [1986, 8], "F61", "wrestling", "20-10", None, 85, ("guerreiro", "falastrao"), [
    "Finalizou Holly Holm no último round para ganhar o cinturão em 2016."])
R("nunes", "Amanda", "Nunes", "The Lioness", "BRA", [1988, 5], "F61", "boxe", "23-6", None, 97, ("matador", "humilde"), [
    "Baiana de Pojuca, a maior lutadora da história: campeã de duas categorias ao mesmo tempo.",
    "Venceu Ronda Rousey, Cris Cyborg e Valentina Shevchenko duas vezes. Voltou da aposentadoria em 2026."], ko=13, sub=4, kol=2, subl=3, cu="br", et="afr")
R("pena", "Julianna", "Peña", "The Venezuelan Vixen", "USA", [1989, 8], "F61", "bjj", "12-6", None, 85, ("falastrao", "guerreiro"), [
    "Finalizou Amanda Nunes em 2021, numa das maiores zebras da história."], cu="ve", et="lat")
R("pennington", "Raquel", "Pennington", "Rocky", "USA", [1988, 9], "F61", "boxe", "16-10", None, 84, ("disciplinado", "humilde"), [
    "Campeã dos galos em 2024, depois de onze anos de UFC."])
R("harrison", "Kayla", "Harrison", "", "USA", [1990, 7], "F61", "judo", "20-1", None, 93, ("disciplinado", "frio"), [
    "Bicampeã olímpica de judô e bicampeã da PFL, campeã dos galos do UFC em 2025."])
R("aspinall", "Tom", "Aspinall", "", "ENG", [1993, 4], "M120", "bjj", "15-3", None, 93, ("humilde", "matador"), [
    "Pesado de Salford com velocidade de leve, campeão interino em 2023 e linear em 2025.",
    "Lesões nos olhos o tiraram do cinturão em 2026."])
R("gane", "Ciryl", "Gane", "Bon Gamin", "FRA", [1990, 4], "M120", "muay_thai", "15-2", None, 91, ("humilde", "frio"), [
    "Ex-vendedor de móveis de La Roche-sur-Yon, campeão mundial de muay thai antes do MMA.",
    "Venceu Alex Pereira na Casa Branca e virou campeão dos pesados em 2026."], cu="fr", et="afr")
R("faber", "Urijah", "Faber", "The California Kid", "USA", [1979, 5], "M61", "wrestling", "35-11", 2019, 88, ("lider", "showman"), [
    "O rosto do WEC e dos pesos leves, fundador da Team Alpha Male. Hall da Fama em 2017."], estreia=2003)


# --- Métodos conferidos (vitórias e derrotas por nocaute, finalização e decisão) --------------

def M(key, kw=None, kl=None):
    if kw:
        assert sum(kw) == L[key]["rec"][0], key
        L[key]["kw"] = list(kw)
    if kl:
        assert sum(kl) == L[key]["rec"][1], key
        L[key]["kl"] = list(kl)


M("couture", kl=(6, 4, 1))
M("miocic", kl=(4, 0, 1))
M("dc", kl=(1, 0, 2))
M("prochazka", kl=(4, 0, 1))
M("anderson", kw=(23, 3, 8), kl=(4, 2, 5))
M("gsp", kw=(8, 6, 12), kl=(1, 1, 0))
M("mcgregor", kl=(2, 4, 0))
M("oliveira", kw=(10, 21, 4))
M("topuria", kw=(8, 7, 2), kl=(1, 0, 0))
M("dj", kl=(1, 1, 2))
M("jj", kl=(2, 0, 3))
M("rousey", kw=(3, 9, 0), kl=(2, 0, 0))
M("gane", kl=(0, 1, 1))

# Arquivo do UFC. Estreia e fim delimitam o período no UFC, inclusive para quem lutou em outras ligas.
R("arquivo_alistair_overeem", "Alistair", "Overeem", "", "NED", [1980, 5], "M120", "kickboxing", "47-19-0", 2021, 85, estreia=2011, alt=193, env=203)
R("arquivo_mark_hunt", "Mark", "Hunt", "", "NZL", [1974, 3], "M120", "kickboxing", "13-14-1", 2018, 85, estreia=2010, alt=178, env=183)
R("arquivo_roy_nelson", "Roy", "Nelson", "", "USA", [1976, 6], "M120", "bjj", "23-14-0", 2017, 85, estreia=2009, alt=183, env=185)
R("arquivo_ben_rothwell", "Ben", "Rothwell", "", "USA", [1981, 10], "M120", "boxe", "39-14-0", 2021, 85, estreia=2009, alt=193, env=198)
R("arquivo_stefan_struve", "Stefan", "Struve", "", "NED", [1988, 2], "M120", "kickboxing", "33-13-0", 2020, 85, estreia=2009, alt=211, env=213)
R("arquivo_cheick_kongo", "Cheick", "Kongo", "", "FRA", [1975, 5], "M120", "kickboxing", "28-8-2", 2013, 85, estreia=2006, alt=193, env=208)
R("arquivo_antonio_silva", "Antonio", "Silva", "", "BRA", [1979, 9], "M120", "bjj", "19-10-0", 2016, 79, estreia=2012, alt=193, env=208)
R("arquivo_travis_browne", "Travis", "Browne", "", "USA", [1982, 7], "M120", "boxe", "18-7-1", 2017, 85, estreia=2010, alt=198, env=201)
R("arquivo_gabriel_gonzaga", "Gabriel", "Gonzaga", "", "BRA", [1979, 5], "M120", "bjj", "17-11-0", 2016, 85, estreia=2005, alt=188, env=193)
R("arquivo_matt_mitrione", "Matt", "Mitrione", "", "USA", [1978, 7], "M120", "boxe", "9-5-0", 2016, 82, estreia=2009, alt=190, env=208)
R("arquivo_todd_duffee", "Todd", "Duffee", "", "USA", [1985, 12], "M120", "boxe", "9-3-0", 2019, 74, estreia=2009, alt=190, env=198)
R("arquivo_brendan_schaub", "Brendan", "Schaub", "", "USA", [1983, 3], "M120", "boxe", "11-5-0", 2014, 79, estreia=2009, alt=193, env=198)
R("arquivo_shane_carwin", "Shane", "Carwin", "", "USA", [1975, 1], "M120", "wrestling", "12-2-0", 2011, 74, estreia=2008, alt=188, env=203)
R("arquivo_pat_barry", "Pat", "Barry", "", "USA", [1979, 7], "M120", "kickboxing", "8-7-0", 2013, 80, estreia=2008, alt=180, env=188)
R("arquivo_aleksei_oleinik", "Aleksei", "Oleinik", "", "RUS", [1977, 6], "M120", "sambo", "60-17-1", 2022, 85, estreia=2014, alt=188, env=203)
R("arquivo_junior_albini", "Junior", "Albini", "", "BRA", [1991, 3], "M120", "bjj", "14-6-0", 2019, 73, estreia=2017, alt=190, env=188)
R("arquivo_brandon_vera", "Brandon", "Vera", "", "USA", [1977, 10], "M93", "muay_thai", "12-7-0", 2013, 84, estreia=2005, alt=190, env=198)
R("arquivo_wanderlei_silva", "Wanderlei", "Silva", "", "BRA", [1976, 7], "M93", "muay_thai", "35-12-1", 2013, 80, estreia=1998, alt=180, env=188)
R("arquivo_dan_henderson", "Dan", "Henderson", "", "USA", [1970, 8], "M93", "greco", "32-15-0", 2016, 85, estreia=1998, alt=180, env=188)
R("arquivo_alexander_gustafsson", "Alexander", "Gustafsson", "", "SWE", [1987, 1], "M93", "boxe", "18-8-0", 2022, 85, estreia=2009, alt=196, env=201)
R("arquivo_anthony_johnson", "Anthony", "Johnson", "", "USA", [1984, 3], "M93", "wrestling", "22-6-0", 2017, 85, estreia=2007, alt=188, env=198)
R("arquivo_phil_davis", "Phil", "Davis", "", "USA", [1984, 9], "M93", "wrestling", "13-3-0", 2015, 81, estreia=2010, alt=188, env=201)
R("arquivo_ryan_bader", "Ryan", "Bader", "", "USA", [1983, 6], "M93", "wrestling", "22-5-0", 2016, 85, estreia=2008, alt=188, env=188)
R("arquivo_gegard_mousasi", "Gegard", "Mousasi", "", "NED", [1985, 8], "M84", "kickboxing", "42-6-2", 2017, 80, estreia=2013, alt=188, env=193)
R("arquivo_keith_jardine", "Keith", "Jardine", "", "USA", [1975, 10], "M93", "kickboxing", "16-11-2", 2010, 81, estreia=2005, alt=188, env=193)
R("arquivo_james_irvin", "James", "Irvin", "", "USA", [1978, 9], "M93", "boxe", "14-7-0", 2010, 78, estreia=2005, alt=188, env=190)
R("arquivo_jimi_manuwa", "Jimi", "Manuwa", "", "ENG", [1980, 2], "M93", "boxe", "17-6-0", 2019, 80, estreia=2012, alt=185, env=201)
R("arquivo_thiago_silva", "Thiago", "Silva", "", "BRA", [1982, 11], "M93", "bjj", "16-3-0", 2013, 80, estreia=2007, alt=188, env=188)
R("arquivo_thiago_santos", "Thiago", "Santos", "", "BRA", [1984, 1], "M93", "muay_thai", "22-11-0", 2022, 85, estreia=2013, alt=188, env=193)
R("arquivo_yoel_romero", "Yoel", "Romero", "", "CUB", [1977, 4], "M84", "wrestling", "13-5-0", 2020, 81, estreia=2013, alt=183, env=185, canhoto=True)
R("arquivo_nate_marquardt", "Nate", "Marquardt", "", "USA", [1979, 4], "M84", "shootfighting", "38-19-2", 2017, 85, estreia=2005, alt=183, env=188)
R("arquivo_demian_maia", "Demian", "Maia", "", "BRA", [1977, 11], "M77", "bjj", "28-11-0", 2021, 85, estreia=2007, alt=185, env=183, canhoto=True)
R("arquivo_thales_leites", "Thales", "Leites", "", "BRA", [1981, 9], "M84", "bjj", "27-9-0", 2018, 85, estreia=2006, alt=185, env=198)
R("arquivo_yushin_okami", "Yushin", "Okami", "", "JPN", [1981, 7], "M84", "judo", "34-13-0", 2018, 85, estreia=2006, alt=188, env=190, canhoto=True)
R("arquivo_yoshihiro_akiyama", "Yoshihiro", "Akiyama", "", "JPN", [1975, 7], "M84", "judo", "15-6-0", 2015, 75, estreia=2009, alt=178, env=190)
R("arquivo_brian_stann", "Brian", "Stann", "", "USA", [1980, 9], "M84", "boxe", "12-6-0", 2013, 79, estreia=2009, alt=185, env=188)
R("arquivo_alan_belcher", "Alan", "Belcher", "", "USA", [1984, 4], "M84", "muay_thai", "17-7-0", 2013, 83, estreia=2006, alt=188, env=190)
R("arquivo_uriah_hall", "Uriah", "Hall", "", "JAM", [1984, 7], "M84", "karate", "18-11-0", 2022, 85, estreia=2013, alt=183, env=201)
R("arquivo_tim_kennedy", "Tim", "Kennedy", "", "USA", [1979, 9], "M84", "wrestling", "18-6-0", 2016, 73, estreia=2013, alt=180, env=188)
R("arquivo_tim_boetsch", "Tim", "Boetsch", "", "USA", [1981, 1], "M84", "wrestling", "21-13-0", 2019, 85, estreia=2008, alt=183, env=188)
R("arquivo_nick_diaz", "Nick", "Diaz", "", "USA", [1983, 8], "M77", "bjj", "26-11-0", 2021, 83, estreia=2003, alt=185, env=193, canhoto=True)
R("arquivo_nate_diaz", "Nate", "Diaz", "", "USA", [1985, 4], "M70", "bjj", "22-13-0", 2022, 85, estreia=2007, alt=183, env=193, canhoto=True)
R("arquivo_jorge_masvidal", "Jorge", "Masvidal", "", "USA", [1984, 11], "M77", "boxe", "35-17-0", 2023, 85, estreia=2013, alt=180, env=188)
R("arquivo_carlos_condit", "Carlos", "Condit", "", "USA", [1984, 4], "M77", "muay_thai", "32-14-0", 2021, 85, estreia=2009, alt=188, env=190)
R("arquivo_rory_macdonald", "Rory", "MacDonald", "", "CAN", [1989, 7], "M77", "mma", "18-4-0", 2016, 81, estreia=2010, alt=183, env=193)
R("arquivo_jake_shields", "Jake", "Shields", "", "USA", [1979, 1], "M77", "bjj", "29-7-1", 2014, 76, estreia=2010, alt=183, env=183)
R("arquivo_jon_fitch", "Jon", "Fitch", "", "USA", [1978, 2], "M77", "wrestling", "27-5-1", 2013, 85, estreia=2005, alt=183, env=188)
R("arquivo_josh_koscheck", "Josh", "Koscheck", "", "USA", [1977, 11], "M77", "wrestling", "19-10-0", 2015, 85, estreia=2005, alt=178, env=185)
R("arquivo_paulo_thiago", "Paulo", "Thiago", "", "BRA", [1981, 1], "M77", "bjj", "15-8-0", 2014, 81, estreia=2009, alt=180, env=188)
R("arquivo_martin_kampmann", "Martin", "Kampmann", "", "DEN", [1982, 4], "M77", "kickboxing", "20-7-0", 2013, 85, estreia=2006, alt=183, env=183)
R("arquivo_mike_swick", "Mike", "Swick", "", "USA", [1979, 6], "M77", "kickboxing", "15-6-0", 2015, 83, estreia=2005, alt=185, env=196)
R("arquivo_thiago_alves", "Thiago", "Alves", "", "BRA", [1983, 10], "M77", "muay_thai", "28-15-0", 2019, 85, estreia=2005, alt=175, env=178)
R("arquivo_brian_ebersole", "Brian", "Ebersole", "", "USA", [1980, 11], "M77", "wrestling", "51-17-1", 2015, 76, estreia=2011, alt=183, env=185, canhoto=True)
R("arquivo_matt_brown", "Matt", "Brown", "", "USA", [1981, 1], "M77", "muay_thai", "26-19-0", 2023, 85, estreia=2008, alt=183, env=190)
R("arquivo_alan_jouban", "Alan", "Jouban", "", "USA", [1981, 11], "M77", "muay_thai", "17-7-0", 2020, 81, estreia=2014, alt=183, env=185, canhoto=True)
R("arquivo_dan_hardy", "Dan", "Hardy", "", "ENG", [1982, 5], "M77", "kickboxing", "25-10-0", 2012, 78, estreia=2008, alt=183, env=188)
R("arquivo_donald_cerrone", "Donald", "Cerrone", "", "USA", [1983, 3], "M70", "muay_thai", "36-17-0", 2022, 85, estreia=2011, alt=185, env=185)
R("arquivo_diego_sanchez", "Diego", "Sanchez", "", "USA", [1981, 12], "M77", "wrestling", "32-13-0", 2020, 85, estreia=2005, alt=178, env=183, canhoto=True)
R("arquivo_jake_ellenberger", "Jake", "Ellenberger", "", "USA", [1985, 3], "M77", "wrestling", "31-15-0", 2018, 85, estreia=2009, alt=175, env=180)
R("arquivo_tony_ferguson", "Tony", "Ferguson", "", "USA", [1984, 2], "M70", "wrestling", "26-11-0", 2024, 85, estreia=2011, alt=180, env=193)
R("arquivo_clay_guida", "Clay", "Guida", "", "USA", [1981, 12], "M70", "wrestling", "38-22-0", 2024, 85, estreia=2006, alt=170, env=178)
R("arquivo_joe_lauzon", "Joe", "Lauzon", "", "USA", [1984, 5], "M70", "bjj", "28-16-0", 2019, 85, estreia=2006, alt=178, env=180)
R("arquivo_gray_maynard", "Gray", "Maynard", "", "USA", [1979, 5], "M70", "wrestling", "14-8-1", 2018, 85, estreia=2007, alt=175, env=178)
R("arquivo_melvin_guillard", "Melvin", "Guillard", "", "USA", [1983, 3], "M70", "boxe", "48-14-3", 2014, 85, estreia=2005, alt=175, env=180)
R("arquivo_yves_edwards", "Yves", "Edwards", "", "BAH", [1976, 9], "M70", "kickboxing", "42-22-1", 2014, 85, estreia=2001, alt=175, env=185, canhoto=True)
R("arquivo_takanori_gomi", "Takanori", "Gomi", "", "JPN", [1978, 9], "M70", "boxe", "35-14-0", 2017, 81, estreia=2010, alt=170, env=178, canhoto=True)
R("arquivo_nate_quarry", "Nate", "Quarry", "", "USA", [1972, 3], "M84", "mma", "18-4-0", 2010, 78, estreia=2005, alt=183, env=183)
R("arquivo_gleison_tibau", "Gleison", "Tibau", "", "BRA", [1983, 10], "M70", "bjj", "40-14-0", 2018, 85, estreia=2006, alt=178, env=180, canhoto=True)
R("arquivo_spencer_fisher", "Spencer", "Fisher", "", "USA", [1976, 5], "M70", "kickboxing", "25-9-0", 2012, 85, estreia=2005, alt=170, env=173, canhoto=True)
R("arquivo_sam_stout", "Sam", "Stout", "", "CAN", [1984, 4], "M70", "kickboxing", "21-12-1", 2015, 85, estreia=2006, alt=175, env=178)
R("arquivo_ross_pearson", "Ross", "Pearson", "", "ENG", [1984, 9], "M70", "boxe", "22-16-0", 2019, 85, estreia=2009, alt=173, env=175)
R("arquivo_joe_stevenson", "Joe", "Stevenson", "", "USA", [1982, 6], "M70", "bjj", "36-14-0", 2011, 84, estreia=2005, alt=170, env=178)
R("arquivo_kurt_pellegrino", "Kurt", "Pellegrino", "", "USA", [1979, 5], "M70", "bjj", "21-6-0", 2011, 80, estreia=2006, alt=173, env=178)
R("arquivo_zabit_magomedsharipov", "Zabit", "Magomedsharipov", "", "RUS", [1991, 3], "M66", "sanda", "18-1-0", 2019, 74, estreia=2017, alt=185, env=185)
R("arquivo_kyle_bochniak", "Kyle", "Bochniak", "", "USA", [1987, 2], "M66", "boxe", "8-5-0", 2019, 75, estreia=2016, alt=170, env=178)
R("arquivo_chan_sung_jung", "Chan", "Sung Jung", "", "KOR", [1987, 3], "M66", "taekwondo", "17-8-0", 2023, 80, estreia=2011, alt=170, env=183)
R("arquivo_chad_mendes", "Chad", "Mendes", "", "USA", [1985, 5], "M66", "wrestling", "18-5-0", 2018, 82, estreia=2011, alt=168, env=168)
R("arquivo_ricardo_lamas", "Ricardo", "Lamas", "", "USA", [1982, 5], "M66", "wrestling", "20-8-0", 2020, 85, estreia=2011, alt=173, env=180)
R("arquivo_dennis_siver", "Dennis", "Siver", "", "GER", [1979, 1], "M66", "kickboxing", "23-11-0", 2017, 85, estreia=2007, alt=168, env=178)
R("arquivo_kenny_florian", "Kenny", "Florian", "", "USA", [1976, 5], "M70", "bjj", "16-6-0", 2011, 85, estreia=2005, alt=178, env=188, canhoto=True)
R("arquivo_joseph_benavidez", "Joseph", "Benavidez", "", "USA", [1984, 7], "M57", "wrestling", "28-8-0", 2021, 85, estreia=2011, alt=163, env=165, canhoto=True)
R("arquivo_marlon_moraes", "Marlon", "Moraes", "", "BRA", [1988, 4], "M61", "muay_thai", "23-10-1", 2022, 79, estreia=2017, alt=168, env=170)
R("arquivo_john_dodson", "John", "Dodson", "", "USA", [1984, 9], "M61", "wrestling", "22-12-0", 2020, 85, estreia=2011, alt=160, env=168)
R("arquivo_takeya_mizugaki", "Takeya", "Mizugaki", "", "JPN", [1983, 12], "M61", "boxe", "21-11-2", 2016, 82, estreia=2011, alt=170, env=175)
R("arquivo_scott_jorgensen", "Scott", "Jorgensen", "", "USA", [1982, 9], "M61", "wrestling", "15-12-0", 2015, 80, estreia=2011, alt=165, env=168)
R("arquivo_eddie_wineland", "Eddie", "Wineland", "", "USA", [1984, 6], "M61", "boxe", "24-16-1", 2022, 84, estreia=2011, alt=170, env=175)
R("arquivo_brad_pickett", "Brad", "Pickett", "", "ENG", [1978, 9], "M61", "boxe", "26-14-0", 2017, 82, estreia=2011, alt=168, env=173)
R("arquivo_jussier_formiga", "Jussier", "Formiga", "", "BRA", [1985, 4], "M57", "bjj", "23-8-0", 2020, 84, estreia=2012, alt=165, env=170)
R("arquivo_dustin_ortiz", "Dustin", "Ortiz", "", "USA", [1988, 12], "M57", "wrestling", "19-8-0", 2019, 82, estreia=2013, alt=165, env=165)
R("arquivo_john_moraga", "John", "Moraga", "", "USA", [1984, 3], "M57", "wrestling", "19-7-0", 2018, 82, estreia=2012, alt=168, env=168)
R("arquivo_ian_mccall", "Ian", "McCall", "", "USA", [1984, 5], "M57", "wrestling", "13-5-1", 2015, 74, estreia=2012, alt=165, env=163)
R("arquivo_wilson_reis", "Wilson", "Reis", "", "BRA", [1985, 1], "M57", "bjj", "23-10-0", 2019, 81, estreia=2013, alt=163, env=165, canhoto=True)
R("arquivo_ray_borg", "Ray", "Borg", "", "USA", [1993, 8], "M57", "wrestling", "13-5-0", 2020, 80, estreia=2014, alt=163, env=160)
R("arquivo_cat_zingano", "Cat", "Zingano", "", "USA", [1982, 7], "F61", "wrestling", "10-4-0", 2018, 75, estreia=2013, alt=168, env=173, canhoto=True)
R("arquivo_sara_mcmann", "Sara", "McMann", "", "USA", [1980, 9], "F61", "wrestling", "13-6-0", 2022, 81, estreia=2013, alt=168, env=168)
R("arquivo_alexis_davis", "Alexis", "Davis", "", "CAN", [1984, 10], "F61", "bjj", "21-11-0", 2022, 82, estreia=2013, alt=168, env=173)
R("arquivo_bethe_correia", "Bethe", "Correia", "", "BRA", [1983, 6], "F61", "boxe", "11-6-1", 2021, 80, estreia=2013, alt=165, env=163)
R("arquivo_jessica_eye", "Jessica", "Eye", "", "USA", [1986, 7], "F61", "boxe", "15-11-0", 2022, 84, estreia=2013, alt=168, env=168)
R("arquivo_sarah_kaufman", "Sarah", "Kaufman", "", "CAN", [1985, 9], "F61", "boxe", "17-4-0", 2015, 72, estreia=2013, alt=165, env=168)
R("arquivo_tonya_evinger", "Tonya", "Evinger", "", "USA", [1981, 6], "F61", "wrestling", "19-8-0", 2019, 71, estreia=2017, alt=170, env=178)
R("arquivo_marion_reneau", "Marion", "Reneau", "", "USA", [1977, 6], "F61", "bjj", "9-8-1", 2021, 81, estreia=2015, alt=168, env=173)
R("arquivo_joanne_wood", "Joanne", "Wood", "", "SCO", [1985, 12], "F57", "muay_thai", "17-8-0", 2024, 85, estreia=2014, alt=168, env=165)
R("arquivo_roxanne_modafferi", "Roxanne", "Modafferi", "", "USA", [1982, 9], "F57", "bjj", "25-21-0", 2022, 80, estreia=2013, alt=170, env=175)
R("arquivo_lauren_murphy", "Lauren", "Murphy", "", "USA", [1983, 7], "F57", "wrestling", "16-7-0", 2025, 83, estreia=2014, alt=165, env=170)
R("arquivo_jessica_rose_clark", "Jessica-Rose", "Clark", "", "AUS", [1987, 11], "F57", "kickboxing", "11-9-0", 2023, 77, estreia=2017, alt=165, env=163)
R("arquivo_paige_vanzant", "Paige", "VanZant", "", "USA", [1994, 3], "F52", "mma", "8-5-0", 2020, 77, estreia=2014, alt=163, env=165)
R("arquivo_felice_herrig", "Felice", "Herrig", "", "USA", [1984, 9], "F52", "kickboxing", "14-10-0", 2022, 78, estreia=2014, alt=163, env=165)
R("arquivo_claudia_gadelha", "Claudia", "Gadelha", "", "BRA", [1988, 12], "F52", "bjj", "18-5-0", 2020, 80, estreia=2014, alt=163, env=160)
R("arquivo_randa_markos", "Randa", "Markos", "", "CAN", [1985, 8], "F52", "wrestling", "11-12-1", 2021, 85, estreia=2014, alt=163, env=160)
R("arquivo_bec_rawlings", "Bec", "Rawlings", "", "AUS", [1989, 2], "F52", "boxe", "7-8-0", 2018, 75, estreia=2014, alt=168, env=163)
