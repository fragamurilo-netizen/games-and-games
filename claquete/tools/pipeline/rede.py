"""Acesso educado à Wikimedia: uma requisição por vez, cache em disco, respeito ao Retry-After e retomada."""
import hashlib, http.client, json, os, random, re, threading, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CACHE = RAIZ / "build" / "cache"
AGENTE = "offline-dataset-builder/1.0"
SPARQL = "https://query.wikidata.org/sparql"


class Recusado(Exception):
    pass


def _pedir(url, corpo=None, aceita="application/json", tentativas=8, limite=75, teto_espera=60):
    espera, cortes = 2.0, 0
    for i in range(tentativas):
        req = urllib.request.Request(url, data=corpo, headers={"User-Agent": AGENTE, "Accept": aceita})
        try:
            with urllib.request.urlopen(req, timeout=limite) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code == 404:
                raise Recusado("404") from e
            if e.code not in (429, 500, 502, 503, 504):
                raise
            if e.code in (500, 504) and "sparql" in url:
                raise Recusado("tempo") from e  # consulta grande demais: quem chamou divide o lote
            ra = e.headers.get("Retry-After", "")
            pausa = float(ra) if ra.isdigit() else espera
            time.sleep(min(max(pausa, 1.0), teto_espera) + random.random())
        except http.client.HTTPException as e:
            cortes += 1  # o servidor corta a resposta no meio quando a consulta passa do tempo
            if cortes >= 2:
                raise Recusado("tempo") from e
            time.sleep(espera)
        except (urllib.error.URLError, TimeoutError, ConnectionError, OSError):
            time.sleep(espera)
        espera = min(espera * 1.7, teto_espera)
    raise Recusado("limite")


def _arq(chave):
    h = hashlib.sha1(chave.encode()).hexdigest()
    return CACHE / h[:2] / h


def guardado(chave, buscar):
    a = _arq(chave)
    if a.exists():
        return a.read_bytes()
    if os.environ.get("SO_CACHE"):  # monta com o que já foi baixado, sem ir à rede
        raise Recusado("fora do cache")
    b = buscar()
    a.parent.mkdir(parents=True, exist_ok=True)
    t = a.with_suffix(".%d.tmp" % threading.get_ident())
    t.write_bytes(b)
    t.replace(a)
    return b


def sparql(consulta):
    consulta = " ".join(consulta.split())

    def buscar():
        b = _pedir(SPARQL, urllib.parse.urlencode({"query": consulta, "format": "json"}).encode(), "application/sparql-results+json")
        try:
            json.loads(b)  # resposta cortada no meio não pode entrar no cache
        except ValueError as e:
            raise Recusado("tempo") from e
        time.sleep(0.2)
        return b
    d = json.loads(guardado("sparql|" + consulta, buscar))
    return [{k: v["value"].rsplit("/", 1)[-1] if v["type"] == "uri" and "/entity/" in v["value"] else v["value"] for k, v in l.items()}
            for l in d["results"]["bindings"]]


def em_lotes(ids, molde, tam=200, nome=""):
    """Roda o molde com VALUES em lotes; lote que estoura o tempo é partido ao meio."""
    ids = [q for q in ids if re.fullmatch(r"Q\d+", q)]  # valor desconhecido vem como nó sem número
    fila = [ids[i:i + tam] for i in range(0, len(ids), tam)]
    feito, t0 = 0, time.time()
    while fila:
        l = fila.pop(0)
        try:
            yield from sparql(molde.replace("$IDS", " ".join("wd:" + q for q in l)))
        except Recusado as e:
            if len(l) == 1:
                print("  desisti de", l[0], e, flush=True)
            else:
                m = len(l) // 2
                fila[:0] = [l[:m], l[m:]]
                continue
        feito += len(l)
        if nome and (feito // tam) % 10 == 0:
            print(f"  {nome}: {feito}/{len(ids)} ({time.time() - t0:.0f}s)", flush=True)


def api(base, **p):
    p.update(format="json", formatversion="2")
    url = base + "?" + urllib.parse.urlencode(sorted(p.items()))
    r = json.loads(guardado("api|" + url, lambda: _pedir(url, tentativas=40, teto_espera=20)))
    if "error" in r:
        _arq("api|" + url).unlink(missing_ok=True)
        raise RuntimeError(str(r["error"]))
    return r


def arquivo(url):
    return _pedir(url, aceita="*/*", tentativas=12, limite=60, teto_espera=30)
