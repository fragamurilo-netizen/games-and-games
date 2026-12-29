"""Cobertura de arquivo por origem. Os números contam fichas e créditos presentes, sem extrapolar."""
import json
from collections import Counter
from pathlib import Path
from montar_mundo import RAIZ, SAIDA, ler

def dados(nome):
    return json.loads((SAIDA / (nome + ".json")).read_text(encoding="utf-8"))

g, f, s = map(dados, ("gente", "filmes", "series"))
fontes = dados("fontes_titulos")
rostos, fotos = dados("rostos"), dados("fotos")
t = ler("titulos")
regional = json.loads((RAIZ / "data/paises.json").read_text(encoding="utf-8"))["paises"]
principais = ["BR", "KR", "IN", "NG", "JP", "MX", "TR", "AR", "US"]
paises = set(x[7] for x in g) | {iso for tab, k in [(f,7),(s,8)] for x in tab for iso in x[k].split(",")}
pessoas = Counter(x[7] for x in g)
filmes = Counter(iso for x in f for iso in x[7].split(","))
series = Counter(iso for x in s for iso in x[8].split(","))
oficios = [Counter(x[7] for x in g if x[2]&mask) for mask in (1,2,4,8,16,32)]
tracos = Counter(x[7] for x in g if str(x[0]) in rostos)
perfis = Counter(x[7] for x in g if str(x[0]) in fotos)
decadas = [Counter(x[3]//10*10 for x in tab) for tab in (f,s)]
fonte = [Counter(fontes.get("Q"+str(x[0]),[0])[0] for x in tab) for tab in (f,s)]
lidas = sum(bool(len(a) > 3 and a[3]) for a in t.values())
artigos = sum(bool(a[1]) for a in t.values())
doc = ["# Cobertura do acervo do Claquete", "",
       f"O jogo contém {len(g):,} profissionais, {len(f):,} filmes e {len(s):,} séries. Há {len(rostos):,} fichas de traços e {len(fotos)} fotos individuais com créditos.".replace(",",".").replace("profissionais.","profissionais,"),
       "", f"Das {artigos} obras com artigo em português, {lidas} tiveram a abertura consultada ou já traziam título extraído. Algumas páginas não identificam o nome brasileiro. A ausência de título confirmado preserva o nome disponível e os demais rótulos pesquisáveis.",
       "", "| Fonte do título exibido | Filmes | Séries |","|---|---:|---:|"]
for i, categoria in enumerate(["Catálogo sem confirmação brasileira", "Campo de lançamento no Brasil do artigo", "Rótulo pt-BR da Wikidata", "Artigo em português sem confirmação brasileira"]):
    doc.append(f"| {categoria} | {fonte[0][i]} | {fonte[1][i]} |")
doc += ["", "## Mercados e créditos", "", "A primeira coluna de contagem usa a origem principal de cada pessoa. Ofícios podem se sobrepor. Uma coprodução aparece em cada país registrado. Uma linha vazia indica uma lacuna no arquivo. O total de mercados jogáveis é independente desta tabela.",
        "", "| País | Pessoas | Atuação | Direção | Roteiro | Música | Fotografia | Montagem | Filmes | Séries | Traços | Fotos |", "|---|"+"---:|"*11]
for iso in principais+sorted(paises-set(principais)):
    nome = regional.get(iso,{}).get("nome",iso) or "Não informado"
    doc.append("| "+nome+" | "+" | ".join(str(it[iso]) for it in [pessoas]+oficios+[filmes,series,tracos,perfis])+" |")
doc += ["","## Décadas de estreia", "", "| Década | Filmes | Séries |", "|---|---:|---:|"]
for a in sorted(set(decadas[0])|set(decadas[1])):
    doc.append(f"| {a} | {decadas[0][a]} | {decadas[1][a]} |")
doc += ["","## Filmes indianos por idioma principal disponível", "", "| Código da língua | Filmes |", "|---|---:|"]
for lingua, quantidade in Counter(x[17] or "Sem registro" for x in f if "IN" in x[7].split(",")).most_common():
    doc.append(f"| {lingua} | {quantidade} |")
arte = dados("cartazes")
guias = arte["guias"]
diretas = Counter(v[8] for v in guias.values())
temas = sum(1 for mapa in (arte["filmes"],arte["series"]) for valor in mapa if valor & 255)
doc += ["", "## Cartazes do acervo", "",
        f"O desenhista usa {len(guias)} estudos individuais ({diretas[0]} filmes e {diretas[1]} séries), com origens principais em {len(set(v[9] for v in guias.values()))} países. Cada um sugere uma direção visual e um símbolo. Os outros títulos recebem uma releitura a partir de um desses estudos. Há {temas} casos em que uma palavra do título também sugere cenário e motivo.", "",
        "O ano, o gênero, o país e o formato orientam a escolha. A ficha identifica a referência específica ou a interpretação por afinidade. São artes originais desenhadas na hora. Não há imagens de pôsteres oficiais, nem a pretensão de que cada lançamento tenha passado por comparação visual individual. A televisão e o ateliê também permitem adaptar essas referências a novas obras."]
doc += ["", "## Procedência", "", "A chave Q de cada obra remete à Wikidata. As indicações de lançamento brasileiro vêm dos dados abertos da Wikidata e dos campos da Wikipédia em português. A consulta é automática, sujeita a erros de grafia, ano e edição. Os créditos das imagens têm origem e licença por arquivo em `data/mundo/fotos.json`. Os atributos artísticos, as previsões e as consequências de carreira são simulações.", ""]
(RAIZ / "docs/COBERTURA.md").write_text("\n".join(doc),encoding="utf-8")
