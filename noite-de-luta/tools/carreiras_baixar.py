#!/usr/bin/env python3
"""Baixa a carreira completa (Sherdog) de todo atleta real do jogo para um cache fora do repositório.

    python3 tools/carreiras_baixar.py CACHE [--wikidata=ARQUIVO] [--limite=N] [--refazer] [--rivais]

Atletas: mundo_real.json, elenco_regional.json e promessas.json. A página de cada um é achada, na
ordem, pelo endereço já conferido em lutas_ligas.json, pelo Wikidata (nome e ano de nascimento, a
consulta SPARQL da propriedade P2818 salva em ARQUIVO) e pela busca do Sherdog. Toda página passa
por `confere`: o nascimento ou o cartel têm de bater com a linha do elenco. Quem não bate fica em
CACHE/recusados.json, com o motivo, e não entra.

CACHE/paginas/ID.html.gz guarda as páginas; CACHE/fichas.json liga cada atleta à página dele. Rodar
de novo continua de onde parou. `carreiras_montar.py` lê esse cache e grava os dados do jogo.
"""
import gzip
import html as H
import json
import re
import sys
import threading
import time
import unicodedata
import urllib.parse
import urllib.request
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

WORLD = Path("data/world")
SITE = "https://www.sherdog.com"
UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) CagePulse-data/1.0"}
MES = {m: i + 1 for i, m in enumerate("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split())}
NOVOS = {
    "M120": [{"nome": "Will", "sobrenome": "Fleury", "pais": "IRL", "org": "oktagon", "campeao": True, "cartel": "17-4-0", "sid": "149881"},
             {"nome": "Bevon", "sobrenome": "Lewis", "pais": "USA", "org": "cffc", "campeao": True, "cartel": "9-6-0", "sid": "211153"}],
    "M84": [{"nome": "Mohammad", "sobrenome": "Fakhreddine", "pais": "LBN", "org": "brave", "campeao": True, "cartel": "18-6-0", "sid": "121381"}],
    "M66": [{"nome": "Igeu", "sobrenome": "Kabesa", "pais": "RSA", "org": "efc", "campeao": True, "cartel": "19-3-0", "sid": "149817"}],
    "M61": [{"nome": "Danny", "sobrenome": "Sabatello", "pais": "USA", "org": "rizin", "campeao": True, "cartel": "19-4-1", "sid": "293067"},
            {"nome": "Vitalii", "sobrenome": "Yakymenko", "pais": "UKR", "org": "ksw", "campeao": True, "cartel": "12-2-0", "sid": "308845"}],
    "F61": [{"nome": "Sara", "sobrenome": "Luzar-Smajić", "pais": "CRO", "org": "ksw", "campeao": True, "cartel": "7-3-0", "sid": "271535"}],
}
_vez = threading.Lock()
_ultimo = [0.0]


def norm(s):
    s = s.replace("ł", "l").replace("Ł", "L").replace("ø", "o").replace("Ø", "O").replace("đ", "d").replace("ı", "i").replace("ß", "ss")
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    s = re.sub(r"\b(jr|junior|sr|ii|iii)\b\.?", " ", s)
    return re.sub(r"[^a-z0-9]+", " ", s.replace("'", "").replace(".", "")).strip()


def get(url, pausa=0.25):
    """Um pedido por vez a cada `pausa` segundos, com três tentativas."""
    for n in range(3):
        with _vez:
            espera = _ultimo[0] + pausa - time.time()
            if espera > 0:
                time.sleep(espera)
            _ultimo[0] = time.time()
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40) as r:
                return r.read().decode("utf8", "replace")
        except Exception as ex:
            if getattr(ex, "code", 0) == 404:
                return ""
            time.sleep(3 * (n + 1))
    return ""


def atletas():
    """(chave, linha do elenco, categoria, arquivo) de cada atleta real, sem repetir a pessoa."""
    out = []
    for arq in ("mundo_real", "elenco_regional", "promessas"):
        doc = json.loads((WORLD / (arq + ".json")).read_text(encoding="utf8"))
        for div, rows in doc["categorias"].items():
            for e in rows:
                out.append((e.get("chave_ligas") or "%s|%s" % (e["nome"], e["sobrenome"]), e, div, arq))
    # Quem ainda vai entrar no elenco por outra frente, com a página já conferida à mão (`sid`).
    tem = {x[0] for x in out}
    for div, rows in NOVOS.items():
        out += [("%s|%s" % (e["nome"], e["sobrenome"]), e, div, "elenco_regional") for e in rows if "%s|%s" % (e["nome"], e["sobrenome"]) not in tem]
    return out


def pagina(cache, sid):
    """O HTML da página do atleta `sid` (número do Sherdog), do cache ou da rede."""
    p = cache / "paginas" / (sid + ".html.gz")
    if p.exists():
        return gzip.decompress(p.read_bytes()).decode("utf8")
    t = get("%s/fighter/x-%s" % (SITE, sid))
    if "FIGHT HISTORY" in t or "fighter-info" in t:
        # Só o miolo: a ficha e as tabelas de luta, sem anúncio nem menu.
        a = t.find("fighter-info")
        b = t.find("</section>", t.rfind("new_table fighter"))
        t = t[max(0, a - 20):b if b > 0 else len(t)]
        p.write_bytes(gzip.compress(t.encode("utf8")))
        return t
    return ""


def limpo(s):
    return re.sub(r"\s+", " ", H.unescape(re.sub(r"<[^>]+>", " ", s))).strip()


def ficha(t):
    """Os dados da página: nome, apelido, país, nascimento, medidas, equipe, cartel e lutas cruas."""
    def pega(rx):
        m = re.search(rx, t, re.S)
        return limpo(m.group(1)) if m else ""
    d = {"nome": pega(r'class="fn">(.*?)</span>'), "apelido": pega(r'class="nickname">.*?<em>(.*?)</em>'),
         "pais": pega(r'itemprop="nationality">(.*?)</strong>'), "cidade": pega(r'class="locality">(.*?)</span>'),
         "equipe": pega(r'class="association".*?itemprop="name">(.*?)</span>'), "nasc": "", "altura": 0, "peso": 0.0}
    m = re.search(r"^(\w{3}) (\d+), (\d{4})$", pega(r'itemprop="birthDate">(.*?)</span>'))
    if m and m.group(1) in MES:
        d["nasc"] = "%s-%02d-%02d" % (m.group(3), MES[m.group(1)], int(m.group(2)))
    m = re.search(r'itemprop="height">.*?/</em>\s*([\d.]+) cm', t, re.S)
    if m:
        d["altura"] = round(float(m.group(1)))
    m = re.search(r'itemprop="weight">.*?/</em>\s*([\d.]+) kg', t, re.S)
    if m:
        d["peso"] = float(m.group(1))
    lutas = []
    i = t.find("FIGHT HISTORY - PRO<")
    if i >= 0:
        fim = t.find("</table>", i)
        for linha in re.findall(r"<tr>(.*?)</tr>", t[i:fim], re.S):
            c = re.findall(r"<td[^>]*>(.*?)</td>", linha, re.S)
            if len(c) < 6:
                continue
            m = re.search(r"(\w{3}) / (\d+) / (\d{4})", c[2])
            rival = re.search(r'/fighter/[^"]*?-?(\d+)"[^>]*>(.*?)</a>', c[1], re.S)
            ev = re.search(r"<a[^>]*>(.*?)</a>", c[2], re.S)
            met = re.search(r"<b>(.*?)</b>", c[3], re.S)
            lutas.append([
                "%s-%02d-%02d" % (m.group(3), MES[m.group(1)], int(m.group(2))) if m and m.group(1) in MES else "",
                limpo(c[0]).lower(), limpo(rival.group(2)) if rival else limpo(c[1]), rival.group(1) if rival else "",
                limpo(met.group(1)) if met else limpo(c[3]), limpo(c[4]), limpo(c[5]), limpo(ev.group(1)) if ev else limpo(c[2])])
    d["lutas"] = lutas[::-1]
    d["cartel"] = [sum(1 for f in lutas if f[1] == r) for r in ("win", "loss", "draw", "nc")]
    return d


def cartel(txt):
    p = str(txt).replace(" ", "").split("-")
    return [int(x) if x.isdigit() else 0 for x in (p + ["0", "0"])[:3]]


def confere(e, d):
    """"" quando a página é do atleta da linha; senão, o motivo da recusa."""
    if not d["lutas"]:
        return "sem lutas"
    a, b = set(norm(e["nome"] + " " + e["sobrenome"]).split()), set(norm(d["nome"]).split())
    nome = len(a & b) / max(1, min(len(a), len(b)))
    c = cartel(e.get("cartel", ""))
    folga = abs(d["cartel"][0] - c[0]) + abs(d["cartel"][1] - c[1])
    perto = folga <= max(2, round(0.15 * (c[0] + c[1])))
    ano = int(d["nasc"][:4]) if d["nasc"] else 0
    quer = int(e.get("nascimento", 0) or 0)
    if ano and quer and ano == quer and int(e.get("mes", 0) or 0) in (0, int(d["nasc"][5:7])):
        return "" if nome > 0 or perto else "nome"
    if ano and quer and abs(ano - quer) > 1:
        return "" if perto and nome >= 0.99 and folga <= 1 else "nascimento %d x %d" % (ano, quer)
    if perto and nome >= 0.5:
        return ""
    # O mesmo nome por extenso com o cartel do elenco atrasado: a página só pode ter mais lutas.
    if nome >= 0.99 and len(a) >= 2 and sum(c[:2]) >= 4 and 0 <= d["cartel"][0] - c[0] <= 8 and 0 <= d["cartel"][1] - c[1] <= 5:
        return ""
    return "cartel %s x %s" % (d["cartel"], e.get("cartel"))


def busca(cache, e):
    """Os números das páginas que a busca do Sherdog devolve, dos nomes mais parecidos primeiro."""
    out = []
    # "JooSang Yoo" está no Sherdog como "Joo Sang Yoo".
    solto = re.sub(r"(?<=[a-z])(?=[A-Z])", " ", e["nome"])
    for q in (e["nome"] + " " + e["sobrenome"], solto + " " + e["sobrenome"] if solto != e["nome"] else "", e["sobrenome"].split(" ")[-1] if len(e["sobrenome"]) > 4 else ""):
        if not q:
            continue
        t = get("%s/stats/fightfinder?SearchTxt=%s&weight=&association=" % (SITE, urllib.parse.quote_plus(norm(q))))
        i = t.find("FIGHTER RESULTS")
        quer = set(norm(solto + " " + e["sobrenome"]).split())
        achou = []
        for m in re.finditer(r'<td><a href="/fighter/[^"]*?-?(\d+)">(.*?)</a>', t[i:t.find("REFEREE RESULTS", i)] if i >= 0 else "", re.S):
            tem = set(norm(limpo(m.group(2))).split())
            achou.append((-len(quer & tem) / max(1, len(quer | tem)), m.group(1)))
        out += [s for p, s in sorted(achou) if p <= -0.3 and s not in out][:4]
        if any(p <= -0.99 for p, _ in achou):
            break
    return out[:5]


def pelos_rivais(cache, fichas, recusa):
    """Quem a busca não achou aparece na página de quem lutou com ele: a mesma noite, o mesmo sobrenome."""
    ufc = json.loads((WORLD / "lutas_ufc.json").read_text(encoding="utf8"))
    ligas = json.loads((WORLD / "lutas_ligas.json").read_text(encoding="utf8"))
    de_uid = {e["ufcstats"]: k for k, e, *_ in atletas() if e.get("ufcstats")}
    noites = defaultdict(list)
    for k, sid in fichas.items():
        for f in ficha(pagina(cache, sid))["lutas"]:
            noites[f[0]].append((k, norm(f[2]), f[3]))
    achados = 0
    for k, e, *_ in atletas():
        if k in fichas:
            continue
        votos = defaultdict(int)
        nome = set(norm(re.sub(r"(?<=[a-z])(?=[A-Z])", " ", e["nome"]) + " " + e["sobrenome"]).split())
        for f in ufc.get(e.get("ufcstats", ""), []) + ligas.get(k, {}).get("lutas", []):
            rival = de_uid.get(f[9], f[9]) if len(f) > 9 else ""
            for dono, visto, sid in noites.get(f[0], []):
                if sid and (dono == rival or norm(f[2]) == norm(dono.replace("|", " "))) and (nome & set(visto.split()) or (rival and dono == rival)):
                    votos[sid] += 1
        if votos:
            sid = max(votos, key=votos.get)
            if ficha(pagina(cache, sid))["lutas"]:
                fichas[k] = sid
                recusa.pop(k, None)
                achados += 1
    print("achados pelos rivais:", achados)


def main():
    cache = Path(sys.argv[1])
    (cache / "paginas").mkdir(parents=True, exist_ok=True)
    opt = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    wiki = defaultdict(list)
    if "wikidata" in opt:
        for r in json.loads(Path(opt["wikidata"]).read_text(encoding="utf8"))["results"]["bindings"]:
            sid = re.search(r"(\d+)$", r["s"]["value"])
            if sid:
                wiki[norm(r["pLabel"]["value"])].append(sid.group(1))
    ligas = json.loads((WORLD / "lutas_ligas.json").read_text(encoding="utf8"))
    arq, neg = cache / "fichas.json", cache / "recusados.json"
    fichas = json.loads(arq.read_text(encoding="utf8")) if arq.exists() else {}
    recusa = json.loads(neg.read_text(encoding="utf8")) if neg.exists() else {}
    if "--rivais" in sys.argv:
        opt["limite"] = 0
    if "--refazer" in sys.argv:
        recusa.clear()
    todo = [x for x in atletas() if x[0] not in fichas and x[0] not in recusa][:int(opt.get("limite", 99999))]
    print(len(todo), "atletas a buscar;", len(fichas), "prontos", flush=True)
    feito = [0]

    def um(item):
        k, e, _div, _arq = item
        tentou, motivo = set(), []
        def tenta(ids):
            for sid in ids:
                if sid in tentou:
                    continue
                tentou.add(sid)
                t = pagina(cache, sid)
                if not t:
                    continue
                d = ficha(t)
                r = confere(e, d)
                if r == "":
                    fichas[k] = sid
                    return True
                motivo.append("%s (%s): %s" % (sid, d["nome"], r))
            return False
        if e.get("sid"):
            fichas[k] = e["sid"]
            return
        conhecido = re.search(r"(\d+)$", str(ligas.get(k, {}).get("sherdog", "")))
        ok = tenta([conhecido.group(1)] if conhecido else []) or tenta(wiki.get(norm(e["nome"] + " " + e["sobrenome"]), [])) or tenta(busca(cache, e))
        if not ok:
            recusa[k] = motivo
        feito[0] += 1
        if feito[0] % 50 == 0:
            print(feito[0], "/", len(todo), "achados", len(fichas), "recusados", len(recusa), flush=True)
            with _vez:
                arq.write_text(json.dumps(dict(fichas), ensure_ascii=False, indent=0), encoding="utf8")
                neg.write_text(json.dumps(dict(recusa), ensure_ascii=False, indent=0), encoding="utf8")

    with ThreadPoolExecutor(10) as ex:
        list(ex.map(um, todo))
    pelos_rivais(cache, fichas, recusa)
    arq.write_text(json.dumps(fichas, ensure_ascii=False, indent=0, sort_keys=True), encoding="utf8")
    neg.write_text(json.dumps(recusa, ensure_ascii=False, indent=0, sort_keys=True), encoding="utf8")
    print("achados", len(fichas), "recusados", len(recusa))


if __name__ == "__main__":
    main()
