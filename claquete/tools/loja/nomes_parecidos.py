#!/usr/bin/env python3
"""Nomes parecidos para a edição da loja: ninguém real aparece pelo nome, e a pessoa continua reconhecível.

Cada pedaço do nome vira sempre o mesmo pedaço novo (famílias continuam famílias). Primeiro procura um nome de
verdade, usado no mundo do jogo, a uma ou duas letras de distância; quando não há, troca uma letra do meio.
O resultado é sempre igual para a mesma base. Uso: python3 -I tools/loja/nomes_parecidos.py PASTA [--mostra]
"""
import collections
import json
import pathlib
import re
import sys
import unicodedata
import zlib

FICA = {"de", "da", "do", "dos", "das", "del", "della", "di", "du", "van", "von", "der", "den", "ten", "ter", "la", "le", "el", "al", "bin", "bint",
        "ibn", "abu", "y", "e", "and", "of", "the", "jr.", "jr", "sr.", "sr", "ii", "iii", "iv", "san", "st.", "mc", "af", "av", "o", "a", "dr.", "sir", "lady", "ben", "zu"}
FEIO = {"puta", "puto", "merda", "cunt", "dick", "penis", "nazi", "hitler", "porn", "bunda", "negro", "nigga", "rape", "shit", "fuck", "slut", "whore", "corno", "gay",
        "fag", "tits", "anal", "anus", "coco", "cocks", "kok", "burro", "besta", "stalin", "dead", "death", "kill", "pinto", "rola", "pica", "cock", "bitch", "pussy"}
VOGAL = {"a": "e", "e": "a", "i": "e", "o": "u", "u": "o", "y": "i"}
CONS = {"b": "p", "c": "k", "d": "t", "f": "v", "g": "c", "h": "", "j": "y", "k": "c", "l": "r", "m": "n", "n": "m", "p": "b", "q": "k", "r": "l", "s": "z",
        "t": "d", "v": "f", "w": "v", "x": "ks", "z": "s"}
# Primeiros nomes comuns trocados à mão: uma letra ao acaso daria "Tam" e "Juhn".
PRIMEIRO = dict(x.split(":") for x in """
Tom:Tim Chris:Craig James:Jamie John:Jon Jon:John Matt:Mark Jason:Jayson Ben:Len Emma:Ella Sam:Sid Paul:Saul Ron:Rob Jim:Jem Tim:Tom Will:Bill
Ryan:Bryan Ethan:Nathan Ian:Iain Cate:Kate Kate:Cate Charlotte:Carlotta Nicole:Nicola Peter:Pete David:Davis Michelle:Mishelle Colin:Corin
Pedro:Pietro Penélope:Penélopa Joe:Joey Jeff:Geoff Adam:Aidan Danny:Denny George:Jorge Josh:Joss Sean:Shane Orlando:Rolando Sebastian:Bastian
Elle:Ella Eva:Ava Ava:Eva Jack:Jake Jake:Jack Alan:Alain Dan:Don Don:Dan Al:Hal Hugh:Hugo Zoe:Chloe Wes:Les Jude:Judd Gary:Garry Todd:Tod Judi:Judy
Jet:Jed Jane:Jean Jean:Jane Jeanne:Joanne Rob:Bob Bob:Rob Lena:Lina Luc:Lucas Guy:Gui Mel:Neil Spike:Mike Uma:Una Zac:Zach Zack:Zach Ana:Anna
Olga:Olha Jesse:Jessie Oliver:Olivier Ruth:Rute Owen:Ewen Gal:Gael Karl:Carl Carl:Karl Ed:Ned Ted:Ned Max:Marx Kim:Kym Rose:Rosa Rosa:Rose Mary:Marie
Maria:Mária Anna:Hanna José:Josué João:Joel Pedro:Pietro Carlos:Carles Luiz:Luís Luis:Luiz Paulo:Pablo Pablo:Paulo Marcos:Marcus Fernanda:Fernandina
Wagner:Vagner Rodrigo:Rodolfo Juan:Joan Jorge:Georges Raj:Ravi Mario:Marius Vin:Vince Idris:Idriss Cillian:Killian Sandra:Sandy Ang:Han Lana:Lara
Lara:Lana Aaron:Aron Kurt:Curt Dakota:Dakotah Orson:Orlon Marlon:Marlin Roger:Rodger Alfred:Alfredo Grace:Gracie Ingrid:Ingra Clint:Flint Burt:Bert
Rock:Brock Henry:Harry Harry:Henry Fred:Freddy Frank:Franklin Buster:Baxter Charlie:Charley Charles:Charley Walt:Walter Billy:Willy Diane:Diana
Michael:Mitchell Isabelle:Isabella Alain:Alan Tony:Toni Eddie:Teddy Terry:Perry Susan:Suzan Sylvester:Silvester Scarlett:Scarlet Viola:Violet
Nina:Mina Kirk:Dirk Gene:Gino Cary:Corey Joan:Joanne Bette:Betty Audrey:Audra Sidney:Sydney Sharon:Shannon Glenn:Glen Amber:Ambra Lily:Lilly
Sofia:Sophie Sophia:Sofia Ali:Alim Wang:Wan Li:Lin Zhang:Zhan Chen:Cheng Kang:Kan Song:Son Lee:Leigh""".split())
# Os mais conhecidos foram escolhidos à mão: o nome novo tem de soar como nome.
A_MAO = dict(x.split("=") for x in """
Scarlett Johansson=Scarlet Johanson
Leonardo DiCaprio=Leonard DiCarpio
Brad Pitt=Brady Pett
Tom Holland=Tim Hollande
Keanu Reeves=Keoni Reeve
Christopher Nolan=Christoph Nolen
Robert De Niro=Roberto De Nero
Charlize Theron=Charlise Terron
Steven Spielberg=Stefan Spielbaum
Matt Damon=Mark Daymon
Sigourney Weaver=Signey Weever
James Cameron=Jamie Cameroun
Emma Stone=Ella Stowe
Johnny Depp=Jonny Dapp
Martin Scorsese=Marvin Scorsone
Anne Hathaway=Anna Hathoway
Nicole Kidman=Nicola Kidwell
Ridley Scott=Ripley Scotti
Angelina Jolie=Angela Jolly
Tom Cruise=Tim Cruz
Robert Pattinson=Rupert Patterson
Selena Gomez=Selina Gomes
Will Smith=Bill Smyth
Cate Blanchett=Kate Blanchard
Dwayne Johnson=Wayne Jonson
Robert Downey Jr.=Rupert Downing Jr.
Quentin Tarantino=Quintin Tarantella
Harrison Ford=Harris Forde
Russell Crowe=Russel Crewe
Woody Allen=Woodie Alden
Kate Winslet=Cate Winslow
Bradley Cooper=Bradly Hooper
Timothée Chalamet=Timothy Chalumet
Mark Ruffalo=Marco Ruffolo
Denis Villeneuve=Denys Villeneau
Natalie Portman=Nathalie Porter
Meryl Streep=Merrill Streed
Hugh Jackman=Hugo Jackson
Samuel L. Jackson=Saul L. Jacksen
Jennifer Lawrence=Jenny Lawrance
Hayao Miyazaki=Hayato Miyazawa
Tom Hanks=Tim Hankes
Jim Carrey=Jem Carrie
Chris Evans=Craig Evens
Antonio Banderas=Antonino Bandeira
Willem Dafoe=Wilhelm Dufoe
Penélope Cruz=Penélopa Cruise
Pedro Almodóvar=Pietro Almodar
Sylvester Stallone=Silvester Stallion
Ben Affleck=Len Affleton
David Fincher=Davis Finch
Javier Bardem=Xavier Bardot
Gal Gadot=Gaia Gadeau
Jason Momoa=Jayson Mamoa
Arnold Schwarzenegger=Arnaud Schwarzenberg
Morgan Freeman=Morton Freedman
Francis Ford Coppola=Franco Ford Coppelli
Anthony Hopkins=Antony Hopkirk
Sandra Bullock=Sandy Bullard
Mel Gibson=Neil Gilson
Chris Hemsworth=Craig Hemsley
Pedro Pascal=Pietro Pascoal
Jason Statham=Jayson Stratham
Vin Diesel=Vince Dieselli
Florence Pugh=Florance Pugsley
George Lucas=Jorge Lukas
George Clooney=Jorge Cloney
Nicolas Cage=Nicholas Gage
Chris Pratt=Craig Prett
Zendaya=Zendeya
Margot Robbie=Margo Robson
Ryan Gosling=Bryan Gosney
Ryan Reynolds=Bryan Reynard
Cillian Murphy=Killian Murphey
Al Pacino=Hal Paccino
Denzel Washington=Denzil Worthington
Julia Roberts=Juliana Robertson
Fernanda Montenegro=Fernandina Montenero
Fernanda Torres=Fernandina Torrez
Wagner Moura=Vagner Mourão
Walter Salles=Valter Salez
Selton Mello=Shelton Melo
Rodrigo Santoro=Rodolfo Santouro
Alice Braga=Alicia Bragança
Lázaro Ramos=Lázaro Romas
Kleber Mendonça Filho=Cleber Mendonza Filho
Marilyn Monroe=Marylin Monrose
Alfred Hitchcock=Alfredo Hitchcot
Charlie Chaplin=Charley Chaplain
Orson Welles=Orlon Wells
Stanley Kubrick=Stanly Kubrich
Marlon Brando=Marlin Brandão
Audrey Hepburn=Audra Hepworth
Akira Kurosawa=Akio Kurozawa
Bong Joon-ho=Bang Joon-hoo
Greta Gerwig=Gretta Gerwin
Grande Otelo=Grande Otero
Glauber Rocha=Glauco Rochas
José Mojica Marins=Josué Mojica Marinho""".strip().split("\n"))


def liso(t):
    return "".join(c for c in unicodedata.normalize("NFD", t.lower()) if not unicodedata.combining(c)).replace("ø", "o").replace("ł", "l")


def distancia(a, b, teto=2):
    if abs(len(a) - len(b)) > teto:
        return 9
    ant = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        lin = [i]
        for j, y in enumerate(b, 1):
            lin.append(min(ant[j] + 1, lin[-1] + 1, ant[j - 1] + (x != y)))
        if min(lin) > teto:
            return 9
        ant = lin
    return ant[-1]


def chaves(p, n):
    """A palavra sem até n letras: duas palavras próximas dividem alguma chave."""
    s = {p}
    frente = {p}
    for _ in range(n):
        frente = {q[:i] + q[i + 1:] for q in frente for i in range(1, len(q))}
        s |= frente
    return s


class Troca:
    def __init__(self, gente):
        self.nomes = {g[1] for g in gente}
        self.lisos = {liso(n) for n in self.nomes}
        self.onde = {"p": collections.defaultdict(collections.Counter), "s": collections.defaultdict(collections.Counter)}
        self.sexo = collections.defaultdict(collections.Counter)
        self.forma = {}
        for g in gente:
            ps = g[1].split()
            for k, p in enumerate(ps):
                if not re.fullmatch(r"[^\W\d_]{3,}", p) or not p[0].isupper() or liso(p) in FICA:
                    continue
                t = "p" if k == 0 and len(ps) > 1 else "s"
                self.onde[t][liso(p)][g[7].split(",")[0]] += 1
                self.sexo[liso(p)][g[3]] += t == "p"
                self.forma.setdefault(liso(p), p)
        self.ind = {}
        for t in self.onde:
            d = collections.defaultdict(list)
            for p in self.onde[t]:
                for c in chaves(p, 2 if len(p) >= 6 else 1):
                    d[c].append(p)
            self.ind[t] = d
        self.feito = {}

    def pedaco(self, p, tipo, sexo, pais, giro=0):
        ch = (p, tipo, sexo if tipo == "p" else "", giro)
        if ch in self.feito:
            return self.feito[ch]
        if liso(p) in FICA or len(re.sub(r"\W", "", p)) < 3 or not any(c.isalpha() for c in p):
            r = p
        elif tipo == "p" and p in PRIMEIRO and giro == 0:
            r = PRIMEIRO[p]
        elif "-" in p.strip("-"):
            r = "-".join(self.pedaco(x, tipo, sexo, pais, giro) if x[:1].isupper() else x for x in p.split("-"))
        elif re.match(r"(Mc|Mac|O'|D'|Di|De|Le|La|Fitz|Van|Del)[A-Z]", p):
            m = re.match(r"(Mc|Mac|O'|D'|Di|De|Le|La|Fitz|Van|Del)", p)
            r = m[0] + self.pedaco(p[m.end():], tipo, sexo, pais, giro)
        else:
            r = self._vizinho(p, tipo, sexo, pais, giro) or self._letra(p, giro, tipo == "p")
        self.feito[ch] = r
        return r

    def _vizinho(self, p, tipo, sexo, pais, giro):
        b = liso(p)
        if len(b) < 4:
            return None
        perto = {q for c in chaves(b, 2 if len(b) >= 6 else 1) for q in self.ind[tipo].get(c, ())}
        notas = []
        for q in perto:
            if q == b or q[0] != b[0] or q in FEIO or len(q) < 4:
                continue
            d = distancia(b, q)
            if d > (2 if len(b) >= 6 else 1):
                continue
            onde = self.onde[tipo][q]
            if tipo == "p":
                s = self.sexo[q]
                if s[sexo] < 0.8 * sum(s.values()):
                    continue
            meu = pais.split(",")[0]
            raiz = 0
            while raiz < min(len(b), len(q)) and b[raiz] == q[raiz]:
                raiz += 1
            nota = min(6, onde[meu]) * 1.0 + min(4, sum(onde.values())) * 0.3 + raiz * 0.9 - d * 1.5
            if b.rstrip("s") == q.rstrip("s") or b.replace("h", "") == q.replace("h", ""):
                nota -= 2
            if onde[meu] == 0:
                nota -= 3
            notas.append((-nota, q))
        notas.sort()
        if not notas or -notas[min(giro, len(notas) - 1)][0] < 1.2:
            return None
        return self.forma[notas[giro % len(notas)][1]] if giro < len(notas) else None

    def _letra(self, p, giro, primeiro=False):
        """Troca uma letra do miolo: primeiro vogal, longe das pontas."""
        n = len(p)
        ordem = sorted(range(1, n), key=lambda i: (p[i].lower() not in VOGAL, abs(i - n * 0.55), i))
        if primeiro and n > 4:
            ordem = [i for i in ordem if i < n - 1]      # Pedro não vira Pedra
        sem = zlib.crc32(p.encode()) >> 8
        for k in range(len(ordem)):
            i = ordem[(k + giro) % len(ordem)]
            c = liso(p[i])
            tab = VOGAL if c in VOGAL else CONS
            if c not in tab or (c == "h" and i == n - 1):
                continue
            novo = tab[c]
            if c in VOGAL and sem & 1 and giro % 2 == 0:
                novo = {"a": "o", "e": "i", "i": "y", "o": "a", "u": "a", "y": "e"}[c]
            if i + 1 < n and novo and liso(p[i + 1]) == novo or novo and liso(p[i - 1]) == novo:
                continue
            q = p[:i] + (novo.upper() if p[i].isupper() else novo) + p[i + 1:]
            if liso(q) not in FEIO and liso(q) != liso(p):
                return q
        return p + "o"

    def nome(self, g, usados):
        if g[1] in A_MAO and liso(A_MAO[g[1]]) not in self.lisos and A_MAO[g[1]] not in usados:
            return A_MAO[g[1]]
        ps = g[1].split()
        for giro in range(12):
            saida = []
            for k, p in enumerate(ps):
                t = "p" if k == 0 and len(ps) > 1 else "s"
                # O sobrenome muda sempre; o primeiro nome gira depois, se o par já existir.
                saida.append(self.pedaco(p, t, g[3], g[7], giro if t == "s" else giro // 3))
            n = " ".join(saida)
            if liso(n) != liso(g[1]) and liso(n) not in self.lisos and n not in usados:
                return n
        # Nomes curtos, como os coreanos: muda uma letra em qualquer pedaço, até no de duas letras.
        for giro in range(40):
            q = list(ps)
            k = len(ps) - 1 - giro % len(ps)
            if liso(q[k]) in FICA and len(ps) > 1 and k:
                continue
            q[k] = "-".join(self._letra(x, giro // len(ps)) if (j == (giro // len(ps)) % len(q[k].split("-"))) else x for j, x in enumerate(q[k].split("-")))
            n = " ".join(q)
            if liso(n) != liso(g[1]) and liso(n) not in self.lisos and n not in usados:
                return n
        return " ".join(saida) + " Neto"


def mapa(pasta):
    gente = json.loads((pasta / "data/mundo/gente.json").read_text(encoding="utf-8"))
    t = Troca(gente)
    usados, m = set(), {}
    for g in gente:
        n = t.nome(g, usados)
        usados.add(n)
        m[int(g[0])] = n
    return gente, m


if __name__ == "__main__":
    pasta = pathlib.Path(sys.argv[1])
    gente, m = mapa(pasta)
    k = int(sys.argv[3]) if len(sys.argv) > 3 else 200
    print(" | ".join(f"{g[1]}>{m[int(g[0])]}" for g in gente[:k]))
    print("…", " | ".join(f"{g[1]}>{m[int(g[0])]}" for g in gente[3000::1500]))
