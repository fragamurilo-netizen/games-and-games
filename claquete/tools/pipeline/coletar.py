#!/usr/bin/env python3
"""Coleta gente de cinema na Wikidata, biografias na Wikipédia e fotos livres no Wikimedia Commons.

Tudo passa por um cache em disco (build/cache), então a coleta pode ser interrompida e retomada, e uma
segunda rodada só busca o que falta. Nada aqui define regra de jogo: os atributos saem do montar.py.

  python3 tools/pipeline/coletar.py                     atores e diretores com 35+ Wikipédias
  python3 tools/pipeline/coletar.py --minimo 20         elenco maior
  python3 tools/pipeline/coletar.py --limite 50         amostra rápida
  python3 tools/pipeline/coletar.py --sem-fotos         só os dados
  python3 tools/pipeline/coletar.py --atualizar         ignora o cache de dados (as fotos ficam)
"""
import argparse, hashlib, html, io, json, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CACHE = RAIZ / "build" / "cache"
SAIDA = RAIZ / "data" / "fonte" / "wikidata.json"
FOTOS = RAIZ / "assets" / "fotos"
AGENTE = "offline-dataset-builder/1.0"
SPARQL = "https://query.wikidata.org/sparql"
WD = "https://www.wikidata.org/w/api.php"
WP = "https://pt.wikipedia.org/w/api.php"
WP_EN = "https://en.wikipedia.org/w/api.php"
COMMONS = "https://commons.wikimedia.org/w/api.php"
LICENCAS = re.compile(r"^(cc0.*|cc[- ]by([- ]sa)?([- ]\d.*)?|public domain.*|pd|no restrictions|attribution|gfdl.*)$", re.I)
OFICIOS = {"ator": ["Q10800557", "Q33999"], "diretor": ["Q2526255"]}
OSCARS = {"Q103916", "Q103618", "Q106291", "Q106301", "Q103360"}
ESPERA = 0.25
FRESCO = False


def baixar(url, dados=None, guardar=True, binario=False):
    chave = hashlib.sha1((url + "|" + (dados or "")).encode()).hexdigest()
    arq = CACHE / chave[:2] / chave
    if arq.exists() and not (FRESCO and not binario):
        bruto = arq.read_bytes()
        return bruto if binario else json.loads(bruto)
    for tentativa in range(6):
        req = urllib.request.Request(url, data=dados.encode() if dados else None, headers={
            "User-Agent": AGENTE, "Accept": "*/*" if binario else "application/sparql-results+json, application/json"})
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                bruto = r.read()
            break
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 502, 503, 504) or tentativa == 5:
                raise
            pausa = e.headers.get("Retry-After", "")
            time.sleep(float(pausa) if pausa.isdigit() else 2 ** (tentativa + 1))
        except (urllib.error.URLError, TimeoutError):
            if tentativa == 5:
                raise
            time.sleep(2 ** (tentativa + 1))
    time.sleep(ESPERA)
    saida = bruto if binario else json.loads(bruto)
    if guardar:
        arq.parent.mkdir(parents=True, exist_ok=True)
        arq.write_bytes(bruto)
    return saida


def sparql(consulta):
    r = baixar(SPARQL, urllib.parse.urlencode({"query": consulta, "format": "json"}))
    return [{k: v["value"] for k, v in linha.items()} for linha in r["results"]["bindings"]]


def api(base, **p):
    p.update(format="json", formatversion="2", maxlag="5")
    r = baixar(base + "?" + urllib.parse.urlencode(p))
    if "error" in r:
        raise RuntimeError("%s: %s" % (base, r["error"].get("info")))
    return r


def lotes(itens, n):
    itens = list(itens)
    return [itens[i:i + n] for i in range(0, len(itens), n)]


def qid(uri):
    return uri.rsplit("/", 1)[-1]


def candidatos(papel, minimo, ano_atual):
    """Fatia por década de nascimento para caber no tempo limite do serviço de consulta."""
    achados = {}
    for oficio in OFICIOS[papel]:
        for ini in list(range(1925, 1970, 5)) + list(range(1970, ano_atual - 17, 2)):
            fim = min(ini + (5 if ini < 1970 else 2), ano_atual - 17)
            for l in sparql(f"""SELECT ?p ?n WHERE {{
  ?p wdt:P106 wd:{oficio}; wikibase:sitelinks ?n; wdt:P569 ?d; wdt:P18 ?foto.
  FILTER(?n >= {minimo})
  FILTER(?d >= "{ini}-01-01T00:00:00Z"^^xsd:dateTime && ?d < "{fim}-01-01T00:00:00Z"^^xsd:dateTime)
  FILTER NOT EXISTS {{ ?p wdt:P570 ?morte }} }}"""):
                achados[qid(l["p"])] = int(l["n"])
            print(f"  {papel} {oficio} {ini}: {len(achados)}", flush=True)
    return achados


def afirmacoes(ent, prop):
    fora = []
    todas = [c for c in ent.get("claims", {}).get(prop, []) if c.get("rank") != "deprecated"]
    melhores = [c for c in todas if c.get("rank") == "preferred"] or todas
    for c in melhores:
        v = c.get("mainsnak", {}).get("datavalue", {}).get("value")
        if v is not None:
            fora.append(v)
    return fora


def rotulo(ent):
    for l in ("pt-br", "pt", "en", "mul"):
        if l in ent.get("labels", {}):
            return ent["labels"][l]["value"]
    return next(iter(ent.get("labels", {}).values()), {}).get("value", "")


def entidades(ids, props):
    fora = {}
    for i, lote in enumerate(lotes(ids, 50)):
        r = api(WD, action="wbgetentities", ids="|".join(lote), props=props, languages="pt-br|pt|en|mul")
        fora.update(r.get("entities", {}))
        if i % 10 == 0:
            print(f"  entidades {len(fora)}/{len(ids)}", flush=True)
    return fora


def filmografia(ids, papel):
    prop = "P161" if papel == "ator" else "P57"
    filmes = {}
    for i, lote in enumerate(lotes(ids, 40)):
        vals = " ".join("wd:" + q for q in lote)
        for l in sparql(f"""SELECT ?p ?f ?n (MIN(YEAR(?d)) AS ?ano) (GROUP_CONCAT(DISTINCT ?g; separator="|") AS ?gs) WHERE {{
  VALUES ?p {{ {vals} }} ?f wdt:{prop} ?p; wikibase:sitelinks ?n; wdt:P31/wdt:P279* wd:Q11424.
  FILTER(?n >= 8) OPTIONAL {{ ?f wdt:P577 ?d }} OPTIONAL {{ ?f wdt:P136 ?g }} }} GROUP BY ?p ?f ?n"""):
            filmes.setdefault(qid(l["p"]), []).append({
                "id": qid(l["f"]), "n": int(l["n"]), "ano": int(l["ano"]) if l.get("ano") else 0,
                "g": [qid(g) for g in l.get("gs", "").split("|") if g]})
        if i % 10 == 0:
            print(f"  filmografia {min((i + 1) * 40, len(ids))}/{len(ids)}", flush=True)
    return filmes


def biografias(titulos, base):
    """titulos: qid -> título da página. Devolve qid -> primeiro parágrafo."""
    fora, inverso = {}, {t: q for q, t in titulos.items()}
    for lote in lotes(titulos.values(), 20):
        r = api(base, action="query", prop="extracts", exintro=1, explaintext=1, exlimit=20, redirects=1, titles="|".join(lote))
        de_para = {d["to"]: d["from"] for k in ("normalized", "redirects") for d in r.get("query", {}).get(k, [])}
        for p in r.get("query", {}).get("pages", []):
            t = p["title"]
            while t not in inverso and t in de_para:
                t = de_para[t]
            if t in inverso and p.get("extract"):
                fora[inverso[t]] = resumir(p["extract"])
    return fora


def resumir(texto, limite=620):
    texto = re.sub(r"\s*\([^()]*(?:\([^()]*\)[^()]*)*\)", "", texto, count=1)
    texto = re.sub(r"\s+", " ", texto).replace(" ,", ",").strip()
    if len(texto) <= limite:
        return texto
    corte = texto[:limite]
    fim = max(corte.rfind(". "), corte.rfind("! "))
    return corte[:fim + 1] if fim > 150 else corte.rsplit(" ", 1)[0] + "…"


def limpo(s):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", s or ""))).strip()


def fotos(arquivos):
    """arquivos: qid -> nome no Commons. Só entra licença livre; autor e licença vão para a ficha."""
    from PIL import Image, ImageOps
    FOTOS.mkdir(parents=True, exist_ok=True)
    creditos, por_nome = {}, {}
    for q, a in arquivos.items():
        por_nome.setdefault(a.replace("_", " "), []).append(q)
    for i, lote in enumerate(lotes(por_nome, 50)):
        r = api(COMMONS, action="query", prop="imageinfo", iiprop="url|extmetadata", iiurlwidth=330,
                iiextmetadatafilter="Artist|LicenseShortName|LicenseUrl", titles="|".join("File:" + a for a in lote))
        for p in r.get("query", {}).get("pages", []):
            nome, info = p["title"].split(":", 1)[-1], (p.get("imageinfo") or [None])[0]
            if not info:
                continue
            m = info.get("extmetadata", {})
            lic = limpo(m.get("LicenseShortName", {}).get("value"))
            if not LICENCAS.match(lic):
                print("  sem licença livre:", nome, lic)
                continue
            for q in por_nome.get(nome, []):
                alvo = FOTOS / f"{q}.webp"
                if not alvo.exists():
                    try:
                        im = Image.open(io.BytesIO(baixar(info.get("thumburl") or info["url"], guardar=False, binario=True)))
                        im = ImageOps.exif_transpose(im).convert("RGB")
                        ImageOps.fit(im, (240, 300), Image.LANCZOS, centering=(0.5, 0.18)).save(alvo, "WEBP", quality=78, method=6)
                    except Exception as e:
                        print("  foto falhou:", nome, e)
                        continue
                creditos[q] = {"autor": limpo(m.get("Artist", {}).get("value"))[:120] or "Autor não informado",
                               "licenca": lic, "url": info.get("descriptionurl", ""), "licenca_url": m.get("LicenseUrl", {}).get("value", "")}
        print(f"  fotos {len(creditos)}/{len(arquivos)}", flush=True)
    return creditos


def main():
    global FRESCO
    ap = argparse.ArgumentParser()
    ap.add_argument("--minimo", type=int, default=35, help="mínimo de Wikipédias em que a pessoa aparece")
    ap.add_argument("--limite", type=int, default=0)
    ap.add_argument("--sem-fotos", action="store_true")
    ap.add_argument("--atualizar", action="store_true")
    a = ap.parse_args()
    FRESCO = a.atualizar
    ano = time.gmtime().tm_year
    saida = []
    for papel in ("ator", "diretor"):
        print("Buscando", papel)
        n = candidatos(papel, a.minimo, ano)
        ids = sorted(n, key=lambda q: (-n[q], q))
        if a.limite:
            ids = ids[:a.limite]
        ents = entidades(ids, "labels|claims|sitelinks")
        filmes = filmografia(ids, papel)
        # Ator de um filme só (cantor, político, atleta) fica fora do elenco.
        ids = [q for q in ids if len(filmes.get(q, [])) >= (4 if papel == "ator" else 2)]
        for q in ids:
            filmes[q].sort(key=lambda f: -f["n"])
        refs = {f["id"] for q in ids for f in filmes[q][:6]} | {g for q in ids for f in filmes[q] for g in f["g"]}
        refs |= {v["id"] for q in ids for v in afirmacoes(ents[q], "P27")[:1]}
        nomes = {k: rotulo(v) for k, v in entidades(sorted(refs), "labels").items()}
        pt = {q: ents[q]["sitelinks"]["ptwiki"]["title"] for q in ids if "ptwiki" in ents[q].get("sitelinks", {})}
        bios = biografias(pt, WP)
        cred = {}
        if not a.sem_fotos:
            cred = fotos({q: afirmacoes(ents[q], "P18")[0] for q in ids if afirmacoes(ents[q], "P18")})
        for q in ids:
            e = ents[q]
            nasc = afirmacoes(e, "P569")
            sexo = (afirmacoes(e, "P21") or [{}])[0].get("id", "")
            pais = (afirmacoes(e, "P27") or [{}])[0].get("id", "")
            premios = [v["id"] for v in afirmacoes(e, "P166")]
            generos = {}
            for f in filmes[q]:
                for g in f["g"]:
                    generos[nomes.get(g, "")] = generos.get(nomes.get(g, ""), 0) + 1
            saida.append({
                "id": q, "papel": papel, "nome": rotulo(e), "nasc": int(nasc[0]["time"][1:5]),
                "sexo": {"Q6581097": "M", "Q2449503": "M", "Q6581072": "F", "Q1052281": "F"}.get(sexo, "X"),
                "pais": nomes.get(pais, ""), "wikis": n[q], "premios": len(premios),
                "indicacoes": len(afirmacoes(e, "P1411")), "oscars": sum(p in OSCARS for p in premios),
                "filmes": [[nomes.get(f["id"], ""), f["ano"]] for f in filmes[q][:6]], "n_filmes": len(filmes[q]),
                "generos": generos, "bio": bios.get(q, ""), "bio_url": ("https://pt.wikipedia.org/wiki/" + urllib.parse.quote(pt[q].replace(" ", "_"))) if q in bios else "",
                "credito": cred.get(q)})
    SAIDA.write_text(json.dumps(saida, ensure_ascii=False, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{len(saida)} pessoas em {SAIDA.relative_to(RAIZ)}")


if __name__ == "__main__":
    sys.exit(main())
