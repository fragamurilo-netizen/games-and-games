#!/usr/bin/env python3
"""Cartel luta a luta dos atletas reais fora do UFC (PFL do elenco, ONE e ligas regionais).

Duas etapas, para a rede ficar separada da leitura:

    python3 tools/lutas_ligas.py baixar CACHE      # busca na ESPN e guarda as páginas cruas
    python3 -I tools/lutas_ligas.py montar CACHE   # lê o cache e grava data/world/lutas_ligas.json

Rode na raiz do jogo. Atletas: as linhas da PFL em data/world/mundo_real.json (chave "pfl") e todas
as de data/world/elenco_regional.json. A ESPN acha o id pela busca
(site.web.api.espn.com/apis/common/v3/search) e a página de histórico
(espn.com/mma/fighter/history/_/id/ID) traz as lutas no JSON window['__espnfitt__'].

Formato de saída: "Nome|Sobrenome" (como na linha do elenco) → {"espn": id, "nasc": AAAA-MM-DD,
"altura": cm, "envergadura": cm, "equipe": texto, "apelido": texto, "pais_espn": sigla,
"rep": repertório (n, s, gol, sig, j, cr, qx como em repertorio_real.json), "perfil": pontos fortes
("potencia+ finalizacao-"), "traco": traço de personalidade, "lutas": [...]}, com as lutas da mais
antiga para a mais nova no mesmo formato de lutas_ufc.json: [data, V/D/E/SR, adversário,
KO/TKO/FIN/DEC/EMP/SR, detalhe, round, m:ss, evento, cinturão 0/1, "Nome|Sobrenome" do adversário se
ele também estiver no arquivo e a luta aparecer dos dois lados].

A lista é recusada quando passa do cartel do elenco (outro atleta com o mesmo nome ou cartel velho)
ou quando é parcial e o país não bate. A ESPN só cobre parte dos eventos regionais: a lista parcial
vale e o jogo sorteia o resto do cartel antes dela.

O arquivo também guarda carreiras do Sherdog. A montagem da ESPN preserva essa fonte e
as fichas de atletas ainda presentes que não estejam no cache. Homônimos com chave_ligas
exigem identificação individual e ficam fora da busca por nome.
"""
import json
import re
import sys
import time
import unicodedata
from collections import Counter
import urllib.parse
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lutas_ufc import ARMA, SUB_PT  # noqa: E402
from repertorio_real import SUBS, weapon  # noqa: E402

WORLD = Path("data/world")
UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) CagePulse-data/1.0"}


def norm(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", " ", s).strip()


def athletes():
    out = []
    roster = json.loads((WORLD / "mundo_real.json").read_text(encoding="utf8"))
    for div, rows in roster["categorias"].items():
        for e in rows:
            if "pfl" in e:
                out.append((e["nome"], e["sobrenome"], e.get("pais", ""), div, "pfl", e.get("cartel", ""), bool(e.get("campeao"))))
    reg = json.loads((WORLD / "elenco_regional.json").read_text(encoding="utf8"))
    for div, rows in reg["categorias"].items():
        for e in rows:
            if e.get("chave_ligas"):
                continue
            out.append((e["nome"], e["sobrenome"], e.get("pais", ""), div, e.get("org", ""), e.get("cartel", ""), bool(e.get("campeao"))))
    return out


def key_of(nome, sobrenome):
    return "%s|%s" % (nome, sobrenome)


def file_of(cache, nome, sobrenome, kind):
    return cache / ("%s.%s" % (norm(nome + " " + sobrenome).replace(" ", "-"), kind))


def get(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read()


def baixar(cache):
    cache.mkdir(parents=True, exist_ok=True)
    todo = athletes()
    for i, (nome, sobrenome, *_resto) in enumerate(todo):
        sf = file_of(cache, nome, sobrenome, "busca.json")
        if not sf.exists():
            q = urllib.parse.quote(nome + " " + sobrenome)
            try:
                sf.write_bytes(get("https://site.web.api.espn.com/apis/common/v3/search?query=%s&type=player&limit=10" % q))
            except Exception as ex:  # rede: tenta de novo na próxima rodada
                print("busca falhou", nome, sobrenome, ex)
                time.sleep(2)
                continue
            time.sleep(0.35)
        pid = pick(json.loads(sf.read_text(encoding="utf8")), nome, sobrenome)
        hf = file_of(cache, nome, sobrenome, "historico.html")
        if pid and not hf.exists():
            try:
                hf.write_bytes(get("https://www.espn.com/mma/fighter/history/_/id/%s" % pid))
            except Exception as ex:
                print("histórico falhou", nome, sobrenome, ex)
                time.sleep(2)
                continue
            time.sleep(0.35)
        if i % 50 == 0:
            print(i, "/", len(todo))


def pick(search, nome, sobrenome):
    want = norm(nome + " " + sobrenome)
    toks = set(want.split())
    best = ""
    for it in search.get("items", []):
        if it.get("sport") != "mma":
            continue
        got = norm(it.get("displayName", ""))
        if got == want:
            return str(it.get("id", ""))
        # Mesmos nomes em outra ordem ou com um nome do meio a mais/menos.
        gt = set(got.split())
        if not best and len(toks & gt) >= 2 and (toks <= gt or gt <= toks):
            best = str(it.get("id", ""))
    return best


def page_json(html):
    m = re.search(r"window\['__espnfitt__'\]\s*=\s*(\{.*?\});\s*</script>", html, re.S)
    return json.loads(m.group(1)) if m else {}


def method_of(rs, dcsn):
    """Resultado (V/D/E/SR), método e detalhe a partir do "rslt" e do "dcsn" da ESPN.

    A ESPN marca empate e sem resultado com o mesmo "D"; o texto separa os dois."""
    d = (dcsn or "").strip()
    low = d.lower()
    inner = d[d.find("(") + 1:d.rfind(")")] if "(" in d and ")" in d else ""
    if not inner and " - " in d:
        inner = d.split(" - ", 1)[1]
    res = {"W": "V", "L": "D", "D": "E"}.get(rs, "SR")
    if "no contest" in low or "overturned" in low or res == "SR" or (res == "E" and not d):
        return "SR", "SR", "sem resultado"
    if res == "E":
        return "E", "EMP", "empate" + (" dividido" if "split" in low else " majoritário" if "majority" in low else "")
    if "decision" in low or low.startswith("dec"):
        kind = "dividida" if "split" in low else "majoritária" if "majority" in low else "unânime"
        return res, "DEC", "decisão " + kind
    if "submission" in low:
        key = next((k for t, k in SUBS if t.lower() in inner.lower()), "")
        return res, "FIN", ("finalização (%s)" % SUB_PT[key]) if key in SUB_PT else "finalização"
    if "doctor" in low:
        return res, "TKO", "interrupção médica"
    if "retirement" in low or "corner" in low:
        return res, "TKO", "desistência no córner"
    if "injury" in low:
        return res, "TKO", "lesão"
    if "ko" in low:
        arm, where = weapon(inner)
        kind = "TKO" if low.startswith("tko") or where == "chao" else "KO"
        if arm:
            text = ARMA.get(arm, "socos") + (" no chão" if where == "chao" else "")
            return res, kind, "nocaute (%s)" % text
        if where == "chao":
            return res, "TKO", "nocaute (socos no chão)"
        return res, kind, "nocaute técnico" if kind == "TKO" else "nocaute"
    if low.startswith("dq") or "disqualif" in low:
        return res, "DEC", "desclassificação"
    return res, "DEC", ""


def height_cm(txt):
    m = re.match(r"\s*(\d+)'\s*(\d+)", txt or "")
    return int(round((int(m.group(1)) * 12 + int(m.group(2))) * 2.54)) if m else 0


STRIKE_ARMS = ("chute_alto", "chute_corpo", "chute_baixo", "joelhada", "cotovelada", "chute_giratorio", "backfist",
	"joelhada_voadora")
FLASHY = ("chute_giratorio", "backfist", "joelhada_voadora")
GUARD_SUBS = ("triangulo", "chave_braco", "omoplata")


def wld(cartel):
    p = [x for x in str(cartel).replace(" ", "").split("-")]
    if len(p) < 2 or not p[0].isdigit() or not p[1].isdigit():
        return None
    return int(p[0]), int(p[1]), int(p[2]) if len(p) > 2 and p[2].isdigit() else 0


ALIAS = {"BRN": "BHR", "DRC": "COD", "NGR": "NGA", "IRI": "IRN", "LAT": "LVA", "SKO": "KOR", "PHL": "PHI"}


def check(tally, cartel, pais, pais_espn):
    """A lista da ESPN é dessa pessoa? "maior" quando passa do cartel do elenco (outro atleta ou
    cartel velho), "pais" quando a lista é parcial e o país não bate (homônimo). Lista parcial do
    mesmo país vale: a ESPN só cobre parte dos eventos regionais e o jogo sorteia o resto."""
    c = wld(cartel)
    if c is None:
        return "ok"
    w, l, _d = tally
    if w > c[0] + max(2, round(0.2 * c[0])) or l > c[1] + max(2, round(0.35 * c[1])):
        return "maior"
    full = (w + l) >= 0.8 * (c[0] + c[1])
    if not full and pais_espn and ALIAS.get(pais_espn, pais_espn) != pais:
        return "pais"
    return "ok"


def profile_of(fights, extra, champion):
    """Repertório, pontos fortes e um traço de personalidade pelo que o cartel mostra."""
    n = len(fights)
    wins = [i for i, f in enumerate(fights) if f[1] == "V"]
    losses = [i for i, f in enumerate(fights) if f[1] == "D"]
    nw = max(1, len(wins))
    ko_w = [i for i in wins if fights[i][3] in ("KO", "TKO")]
    sub_w = [i for i in wins if fights[i][3] == "FIN"]
    dec_w = [i for i in wins if fights[i][3] == "DEC"]
    ko_l = sum(1 for i in losses if fights[i][3] in ("KO", "TKO"))
    sub_l = sum(1 for i in losses if fights[i][3] == "FIN")
    arms = Counter(extra[i][0] for i in ko_w if extra[i][0] in STRIKE_ARMS)
    gnp = sum(1 for i in ko_w if extra[i][1] == "chao")
    subs = Counter(extra[i][2] for i in sub_w if extra[i][2])
    late = sum(1 for i in wins if fights[i][3] in ("KO", "TKO", "FIN") and int(fights[i][5]) >= 3)
    five = sum(1 for i in wins if int(fights[i][5]) >= 4)
    bounce = sum(1 for i in wins if i > 0 and fights[i - 1][1] == "D")
    belts = sum(1 for i in wins if fights[i][8])
    r1 = sum(1 for i in ko_w + sub_w if int(fights[i][5]) == 1)
    fin = len(ko_w) + len(sub_w)
    rep = {"n": n}
    if subs:
        rep["s"] = {k: round(1.5 * v, 1) for k, v in subs.items()}
    gol = [a for a, v in arms.most_common() if v >= 2 or v / max(1, len(ko_w)) >= 0.25][:3]
    if gol:
        rep["gol"] = gol
    if arms and arms.most_common(1)[0][1] >= 2:
        rep["sig"] = arms.most_common(1)[0][0]
    elif subs and subs.most_common(1)[0][1] >= 2:
        rep["sig"] = subs.most_common(1)[0][0]
    if n >= 6:
        if len(sub_w) >= 3 and len(sub_w) / nw >= 0.45:
            rep["j"] = "finalizador"
        elif gnp >= 3:
            rep["j"] = "pressao_chao"
        elif len(ko_w) >= 4 and len(ko_w) / nw >= 0.6 and len(sub_w) / nw < 0.2:
            rep["j"] = "nocauteador"
    perfil = []
    if len(ko_w) >= 4 and len(ko_w) / nw >= 0.5:
        perfil.append("potencia++" if len(ko_w) >= 8 and len(ko_w) / nw >= 0.7 else "potencia+")
    if len(sub_w) >= 3 and len(sub_w) / nw >= 0.35:
        perfil.append("finalizacao++" if len(sub_w) >= 6 and len(sub_w) / nw >= 0.55 else "finalizacao+")
    if sum(arms[a] for a in ("chute_alto", "chute_corpo", "chute_baixo", "chute_giratorio")) >= 2:
        perfil.append("chutes+")
    if arms["joelhada"] + arms["cotovelada"] + arms["joelhada_voadora"] >= 2:
        perfil.append("clinch+")
    if gnp >= 2:
        perfil.append("por_cima+")
    if sum(subs[k] for k in GUARD_SUBS) >= 2:
        perfil.append("por_baixo+")
    if len(dec_w) >= 4 and five >= 2:
        perfil.append("cardio+")
    if sub_l >= 3 and sub_l / max(1, len(losses)) >= 0.4:
        perfil.append("def_finalizacao-")
    if ko_l >= 3 and ko_l / max(1, n) >= 0.2:
        perfil.append("defesa-")
    trait = ""
    if belts >= 3 or (champion and belts >= 2):
        trait = "frio"
    elif fin >= 6 and fin / nw >= 0.75 and r1 / max(1, fin) >= 0.5:
        trait = "matador"
    elif sum(arms[a] for a in FLASHY) >= 1:
        trait = "showman"
    elif n >= 30:
        trait = "guerreiro"
    elif n >= 8 and len(dec_w) / nw >= 0.7 and fin / nw <= 0.2:
        trait = "cauteloso"
    elif n >= 8 and len(dec_w) / nw >= 0.55 and len(wins) / max(1, n) >= 0.75:
        trait = "estrategista"
    raw = {"qx": (ko_l + 0.5) / (n + 2), "cr": (late + 1.5 * five + 0.5 * bounce) / (n + 2)}
    return rep, " ".join(perfil), trait, raw


def reconciliar(antes, novos, elenco):
    """Preserva fontes validadas e aceita o vínculo só quando as duas fichas ainda o trazem."""
    ambos = {k: v for k, v in antes.items() if k in elenco}
    for k, item in novos.items():
        if "sherdog" not in ambos.get(k, {}):
            ambos[k] = item
    seen = set()
    for k, item in ambos.items():
        pid = item.get("espn")
        if pid and pid in seen:
            raise ValueError("ID compartilhado por duas fichas da ESPN " + str(pid))
        if pid:
            seen.add(pid)
        for f in item["lutas"]:
            other = f[9]
            if other and not any(r[0] == f[0] and r[9] == k for r in ambos.get(other, {}).get("lutas", [])):
                f[9] = ""
    return ambos


def montar(cache):
    out = {}
    by_espn = {}
    raws = {}
    fora = []
    rows = athletes()
    for nome, sobrenome, pais, _div, org, cartel, champion in rows:
        hf = file_of(cache, nome, sobrenome, "historico.html")
        if not hf.exists():
            continue
        d = page_json(hf.read_text(encoding="utf8", errors="replace"))
        p = d.get("page", {}).get("content", {}).get("player", {})
        hdr = p.get("plyrHdr", {}).get("ath", {})
        fights = []
        extra = []
        for f in p.get("fghtHstr", []) or []:
            day = str(f.get("hdate", ""))[:10]
            if not re.match(r"^\d{4}-\d\d-\d\d$", day):
                continue
            dcsn = str(f.get("dcsn", "") or "")
            res, method, detail = method_of(str(f.get("rslt", "")).upper(), dcsn)
            rnd = int(f.get("rnd")) if str(f.get("rnd", "")).isdigit() else 1
            rnd = min(5, max(1, rnd))
            tm = str(f.get("htime", "") or "5:00")
            if not re.match(r"^\d{1,2}:\d\d$", tm):
                tm = "5:00"
            m = re.search(r"/id/(\d+)", str(f.get("oppLnk", "")))
            inner = dcsn[dcsn.find("(") + 1:dcsn.rfind(")")] if "(" in dcsn and ")" in dcsn else dcsn.split(" - ", 1)[-1]
            arm, where = weapon(inner) if method in ("KO", "TKO") else ("", "")
            sub = next((k for t, k in SUBS if t.lower() in inner.lower()), "") if method == "FIN" else ""
            fights.append([day, res, str(f.get("opp", "")).strip(), method, detail, rnd, tm,
                           str(f.get("evnt", "")).strip(), 1 if f.get("ttlFght") else 0, m.group(1) if m else ""])
            extra.append((arm, where, sub))
        if not fights:
            continue
        order = sorted(range(len(fights)), key=lambda i: fights[i][0])
        fights = [fights[i] for i in order]
        extra = [extra[i] for i in order]
        tally = (sum(1 for f in fights if f[1] == "V"), sum(1 for f in fights if f[1] == "D"), sum(1 for f in fights if f[1] == "E"))
        k = key_of(nome, sobrenome)
        why = check(tally, cartel, pais, str(hdr.get("cntryShrt", "") or ""))
        if why != "ok":
            fora.append("%s (%s): ESPN %d-%d-%d, elenco %s, %s" % (k, why, tally[0], tally[1], tally[2], cartel, hdr.get("cntryShrt")))
            continue
        item = {"espn": str(p.get("playerId", "")), "lutas": fights}
        dob = str(hdr.get("dobRaw", ""))
        m = re.match(r"(\d{1,2})/(\d{1,2})/(\d{4})", dob)
        if m:
            item["nasc"] = "%s-%02d-%02d" % (m.group(3), int(m.group(1)), int(m.group(2)))
        h = height_cm(hdr.get("htOnly", ""))
        if 145 <= h <= 215:
            item["altura"] = h
        m = re.match(r"\s*([\d.]+)", str(hdr.get("rch", "")))
        if m:
            rc = int(round(float(m.group(1)) * 2.54))
            if 150 <= rc <= 220 and (not h or abs(rc - h) <= 25):
                item["envergadura"] = rc
        if hdr.get("tm"):
            item["equipe"] = str(hdr["tm"]).strip()
        if hdr.get("ncknm"):
            item["apelido"] = str(hdr["ncknm"]).strip()
        if hdr.get("cntryShrt"):
            item["pais_espn"] = str(hdr["cntryShrt"]).strip()
        rep, perfil, trait, raw = profile_of(fights, extra, champion)
        item["rep"] = rep
        if perfil:
            item["perfil"] = perfil
        if trait:
            item["traco"] = trait
        if len(fights) >= 4:
            raws[k] = raw
        out[k] = item
        by_espn[item["espn"]] = k
    # Coração e queixo em percentis dentro deste elenco (como os do UFC no repertório).
    for field, better_low in (("qx", True), ("cr", False)):
        keys = sorted(raws, key=lambda x: raws[x][field], reverse=better_low)
        for i, x in enumerate(keys):
            out[x]["rep"][field] = round(i / max(1, len(keys) - 1), 2)
    # Adversário ligado pelo id da ESPN, e só se a mesma luta está nos dois lados.
    links = {}
    for k, item in out.items():
        for i, f in enumerate(item["lutas"]):
            ok = by_espn.get(f[9], "")
            if ok and ok != k and any(x[0] == f[0] and x[9] == item["espn"] for x in out[ok]["lutas"]):
                links[(k, i)] = ok
    for k, item in out.items():
        for i, f in enumerate(item["lutas"]):
            f[9] = links.get((k, i), "")
    anterior = WORLD / "lutas_ligas.json"
    if anterior.exists():
        elenco = {key_of(nome, sobrenome) for nome, sobrenome, *_ in rows}
        reg = json.loads((WORLD / "elenco_regional.json").read_text(encoding="utf8"))
        elenco.update(e["chave_ligas"] for div in reg["categorias"].values() for e in div if e.get("chave_ligas"))
        out = reconciliar(json.loads(anterior.read_text(encoding="utf8")), out, elenco)
    lines = []
    for k in sorted(out):
        lines.append("\t" + json.dumps(k, ensure_ascii=False) + ": " + json.dumps(out[k], ensure_ascii=False))
    (WORLD / "lutas_ligas.json").write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf8")
    total = sum(len(v["lutas"]) for v in out.values())
    print(len(out), "atletas,", total, "lutas;", len(fora), "fora por cartel diferente:")
    for x in fora:
        print("  ", x)


if __name__ == "__main__":
    {"baixar": baixar, "montar": montar}[sys.argv[1]](Path(sys.argv[2]))
