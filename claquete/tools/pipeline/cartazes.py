"""Associa cada ficha a uma referência de direção de arte e procura temas no nome da obra.

As saídas só guardam parâmetros do desenhista 2D. As artes são produzidas localmente
em cada resolução, sem arquivos de imagem de terceiros nem chamadas no jogo.
"""
import json
import re
import unicodedata
from functools import lru_cache
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
BASE = RAIZ / "data/mundo"


def ler(p):
    return json.loads(p.read_text(encoding="utf-8"))


# A ordem favorece objetos concretos em vez de palavras abstratas frequentes.
OBJETOS = """
submarino mar submarine submarino
ancora mar titanic navio navios oceano ocean marinheiro sailors maritimo
barco mar boat boats ship ships sailing yacht jangada barco balsa ferry naufragio
baleia mar whale baleia
peixe mar shark tubarao peixe fish piranha
onda praia surf beach praia praias onda ondas wave waves
farol mar lighthouse farol
torii montanhas samurai ronin xogum shogun
floco neve snow winter inverno neve gelo glacial frozen ice
satelite filme_espaco orbita orbit satellite satelite
planeta filme_espaco universo universe planet planeta terraqueos aliens galaxy galaxia mars marte
foguete filme_espaco space espaco astronaut astronauts astronauta astronautas
robo grade robo robos robots robot android androide
digital grade matrix hacker internet cyber digital
dna lugar_laboratorio virus epidemic epidemia pandemia contagio clone
atomo lugar_laboratorio atomic nuclear atomo
trem lugar_estacao train railway station ferrovia trem metro express expresso estacao
carro estrada car cars carro corrida velocidade racing taxi drive driver motorista estrada road highway asfalto
aviao lugar_aeroporto flight fly airplane aeroplane voo aviao aeroporto piloto
ponte cidade bridge ponte
onibus estrada omnibus onibus bus
moto estrada moto motorcycle biker
bicicleta estrada bicicleta bicycle bike ciclista
relogio espiral tempo time hour horas hora minutos seconds minuto minuto futuro future
coroa castelo rainha rei prince princess princesses principe princesa imperador trono throne crown coroa imperio king kingdom queen royal
espada castelo sword espada swords duelo knight cavaleiro guerra wars battle batalha
cavalo campo horse horses cavalos cavalo western oeste cowboy cowboys
cacto deserto desert deserto sertao dunes dunas
arvore floresta forest floresta bosque jungle selva woods arvore tree arvores trees
palmeira praia ilha island islands ilhas havai hawaii paradise paraiso
guarda_chuva chuva rain chuva tempestade storm
chama fogo fire fogo incendios incendio inferno burning chamas arder
lua cidade moon lua lunar noite midnight night noites noites
sol campo sun solar sol sunset sunrise amanhecer sunshine
chuteira arena futebol football soccer gol
luva arena boxe boxing luta ringue ringside fight fighter
bola arena baseball basquete basketball sport esporte campeao campeoes
balanca lugar_tribunal juiz justiça tribunal court judge julgamento trial law advogado lawyer
algema lugar_delegacia crime criminal crimes police policial preso prison prisao penitenciaria jail
lupa rua detective detetive detetives mystery misterio mysteries
chave lugar_corredor chave keys key hotel hoteis hotels
casa casa lar house home casa mansao vizinho neighbors vizinhos mansion
predio cidade city cidade metropole town downtown york paulo angeles
espelho lugar_quarto mirror espelho reflexo
nuvem lugar_quarto sonho sonhos dream dreams sleep dormir
fantasma filme_floresta fantasmas fantasma ghost ghosts haunted assombrada haunt
morcego filme_castelo vampire vampires vampiro vampiros dracula
aranha janela spider spiders aranha aranhas
lobo floresta lobos wolf wolves lobo
tigre floresta tiger tigres tigre
cobra floresta snakes snake cobra cobras serpente
gato lugar_sala gato gatos cat cats
corvo filme_ceu passaros birds bird passaro corvo raven
olho liso olho eyes olhar olhos eye see olhar
mao papel hands hand maos mao
carta papel cartas carta letter letters correio
anel flores casamento noiva wedding married casamento noivo bride marido wife esposa
coracao_partido chuva divorcio divorce adeus goodbye despedida
rosa flores rosa rose roses rosas flower flowers flor flores
coracao flores heart hearts coracao coracoes romance amor paixao kiss beijo love
garrafa lugar_bar cerveja beer drink bar vinho wine
talheres lugar_cozinha cozinheiro cozinha chef kitchen restaurante comida jantar dinner
microfone palco cantor cantora singer sing canto cancao musica song voz voz
piano palco piano pianista opera jazz
vinil palco dance danca dançar rock disco
camera lugar_camarim camera fotografia fotografias photos photo photographer fotografo
rolo filme_palco cinema movie movies filme filmes hollywood
livro papel livro livros book books diario diary
telefone lugar_escritorio telefone ligacao phone call
moeda lugar_cofre ouro gold dinheiro money fortuna milionarios dollar million banco bilhao
"""



def simples(t):
    return re.findall("[a-z0-9]+", unicodedata.normalize("NFKD", t.casefold()).encode("ascii","ignore").decode())


def indices():
    a = {}
    for linha in OBJETOS.strip().splitlines():
        motivo, fundo, *palavras = linha.split()
        for palavra in palavras:
            a.setdefault(simples(palavra)[0], (motivo, fundo))
    return a


def main():
    filmes, series = (ler(BASE / f"{nome}.json") for nome in ("filmes","series"))
    guias = ler(RAIZ / "data/fonte/cartazes.json")
    banco = {}
    obras = []
    termos = indices()
    motivos = []
    for tv, tab in enumerate((filmes, series)):
        for obra in tab:
            q = "Q" + str(obra[0])
            gen = obra[6+tv] or [3]
            ano, pais = obra[3], obra[7+tv].split(",")[0]
            obras.append((tv, q, obra, gen[0], pais, ano))
            if q in guias:
                banco[q] = guias[q] + [obra[1], ano, tv, pais, gen[0]]
    assert set(banco) == set(guias), set(guias)-set(banco)
    chaves = list(banco)
    @lru_cache(None)
    def possibilidades(tv, genero, pais, decada):
        def peso(i):
            _, ano, tipo, iso, g = banco[chaves[i]][6:]
            # Favorece o mesmo meio, época, gênero e escola nacional.
            return (g != genero)*65 + (tv != tipo)*46 + (iso != pais)*23 + min(abs(ano - decada - 4), 75)
        v = sorted(range(len(chaves)), key=peso)
        corte = peso(v[0])+14
        return [i for i in v[:7] if peso(i) <= corte]

    ids = {q:i for i,q in enumerate(chaves)}
    mapa = [[], []]
    for tv,q,r,g,pais,ano in obras:
        h = int(q[1:]) * 2654435761 + tv
        if q in banco:
            i = ids[q]
            m = 0
        else:
            v = possibilidades(tv,g,pais,ano//10*10)
            i = v[h%len(v)]
            m = 0
            for palavra in simples(r[1]+" "+r[2]):
                if palavra not in termos: continue
                par = termos[palavra]
                if par not in motivos: motivos.append(par)
                m = motivos.index(par)+1
                break
        # 16 bits para o guia, 8 para o tema. Índices separados por formato
        # pois uma minissérie e sua montagem de cinema podem ter o mesmo Q.
        mapa[tv].append((i<<8)+m)
    saida = dict(guias=banco,ordem=chaves,temas=motivos,filmes=mapa[0],series=mapa[1])
    (BASE / "cartazes.json").write_text(json.dumps(saida, ensure_ascii=False, separators=(",", ":"))+"\n",encoding="utf-8")
    print("Direção de arte:",len(banco),"estudos por título,",len(mapa[0]),"filmes,",len(mapa[1]),"séries,",sum(1 for t in mapa for x in t if x&255),"leituras de tema")


if __name__ == "__main__":
    main()
