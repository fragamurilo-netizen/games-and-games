#!/usr/bin/env python3
"""Monta data/world/elenco_regional.json a partir das listas "List of current ... fighters" da
Wikipedia em inglês (texto cru, `?action=raw`), baixadas antes para uma pasta própria.

Uso (rodar com -I, os arquivos baixados são dados de fora):
    python3 -I tools/elenco_regional.py PASTA_DAS_LISTAS data/world/mundo_real.json \
        data/world/elenco_regional.json

Arquivos esperados na pasta (nome do arquivo = título da página com "_"):
    List_of_current_ONE_fighters.wiki                      -> one (só a parte de MMA)
    List_of_current_Konfrontacja_Sztuk_Walki_fighters.wiki -> ksw
    List_of_current_Oktagon_MMA_fighters.wiki              -> oktagon
    List_of_current_Absolute_Championship_Akhmat_fighters.wiki -> aca
    List_of_current_Rizin_Fighting_Federation_fighters.wiki    -> rizin

Só entra quem tem nome e sobrenome, país do jogo, cartel profissional de MMA e não está no
elenco do UFC/PFL (mundo_real.json). Quem aparece em duas listas fica na primeira.
"""
import json
import re
import sys
import unicodedata
from pathlib import Path

SOURCES = [
    ("one", "List_of_current_ONE_fighters"),
    ("ksw", "List_of_current_Konfrontacja_Sztuk_Walki_fighters"),
    ("oktagon", "List_of_current_Oktagon_MMA_fighters"),
    ("aca", "List_of_current_Absolute_Championship_Akhmat_fighters"),
    ("rizin", "List_of_current_Rizin_Fighting_Federation_fighters"),
]

# Categorias pelo nome da seção. O ONE pesa hidratado com limite uma faixa acima do UFC, mas usa
# os mesmos nomes: o peso-leve deles (77 kg, sem corte) é o leve do UFC (70 kg, com corte).
STANDARD = [
    ("women's strawweight", "F52"), ("women's atomweight", "F52"), ("women's super atomweight", "F52"),
    ("women's flyweight", "F57"), ("women's bantamweight", "F61"), ("women's featherweight", "F61"),
    ("light heavyweight", "M93"), ("heavyweight", "M120"), ("middleweight", "M84"),
    ("welterweight", "M77"), ("lightweight", "M70"), ("featherweight", "M66"),
    ("bantamweight", "M61"), ("flyweight", "M57"), ("strawweight", "M57"),
]

FIX_NATION = {"IRI": "IRN", "PHL": "PHI", "DEU": "GER", "NLD": "NED", "CHE": "SUI", "PRT": "POR", "HRV": "CRO", "SVN": "SVN", "LVA": "LVA", "MYS": "MAS", "IDN": "IDN", "GBR": "ENG", "UK": "ENG", "MGL": "MNG", "INA": "IDN", "SIN": "SGP",
              "SLO": "SVN", "LAT": "LVA", "NGR": "NGA", "ROM": "ROU", "GDR": "GER", "FRG": "GER",
              "TAN": "TAN", "PRC": "CHN", "RUS": "RUS"}

RECORD = re.compile(r"^(\d+)\s*[–-]\s*(\d+)(?:\s*[–-]\s*(\d+))?(?:\s*\((\d+)(?:\s*NC)?\))?$")


def norm(s: str) -> str:
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-")


def strip_markup(s: str) -> str:
    s = re.sub(r"<ref[^>]*/>", "", s)
    s = re.sub(r"<ref[^>]*>.*?</ref>", "", s, flags=re.S)
    s = re.sub(r"<span[^>]*>.*?</span>", "", s, flags=re.S)
    s = re.sub(r"<[^>]+>", "", s)
    s = re.sub(r"\{\{ntsh\|[^}]*\}\}", "", s)
    s = re.sub(r"\{\{sortname\|([^|}]*)\|([^|}]*)(?:\|[^}]*)?\}\}", r"\1 \2", s)
    s = re.sub(r"\[\[[^\]|]*\|([^\]]*)\]\]", r"\1", s)
    s = re.sub(r"\[\[([^\]]*)\]\]", r"\1", s)
    s = re.sub(r"\{\{[^}]*\}\}", "", s)
    s = s.replace("'''", "").replace("''", "").replace("&nbsp;", " ")
    return re.sub(r"\s+", " ", s).strip()


def division_of(heading: str, _org: str) -> str:
    h = heading.lower()
    for key, div in STANDARD:
        if key in h:
            return div
    return ""


def split_cells(row_lines):
    cells = []
    for ln in row_lines:
        if ln.startswith("!"):
            continue
        if not ln.startswith("|"):
            if cells:
                cells[-1] += "\n" + ln
            continue
        body = ln[1:]
        # células na mesma linha separadas por "||"
        for part in body.split("||"):
            # "style=...|conteúdo": tira o atributo da célula
            pre = part.split("|", 1)[0]
            if "|" in part and "=" in pre and not any(x in pre for x in ("{{", "[[", "<")):
                part = part.split("|", 1)[1]
            cells.append(part.strip())
    return cells


def header_of(lines):
    hdr = []
    for ln in lines:
        if ln.startswith("!"):
            for part in ln[1:].split("!!"):
                txt = part.split("|", 1)[1] if "|" in part and "=" in part.split("|", 1)[0] else part
                hdr.append(strip_markup(txt).lower())
    return hdr


def parse(path: Path, org: str, year_now: int):
    text = path.read_text(encoding="utf-8")
    if org == "one":
        a = text.find("==Mixed martial arts==")
        b = text.find("== Kickboxing")
        text = text[a:b] if a >= 0 else ""
    out = []
    div = ""
    lines = text.split("\n")
    i = 0
    while i < len(lines):
        ln = lines[i].rstrip()
        if ln.startswith("=="):
            div = division_of(ln.strip("= "), org)
            i += 1
            continue
        if ln.startswith("{|") and div:
            j = i + 1
            block = []
            while j < len(lines) and not lines[j].startswith("|}"):
                block.append(lines[j].rstrip())
                j += 1
            rows, cur = [], []
            hdr_lines = []
            for bl in block:
                if not bl.strip():
                    continue
                if bl.startswith("|-"):
                    if cur:
                        rows.append(cur)
                    cur = []
                elif bl.startswith("!") and not rows and not cur:
                    hdr_lines.append(bl)
                else:
                    cur.append(bl)
            if cur:
                rows.append(cur)
            hdr = header_of(hdr_lines)
            for r in rows:
                e = row_entry(r, hdr, org, div, year_now)
                if e:
                    out.append(e)
            i = j + 1
            continue
        i += 1
    return out


def row_entry(r, hdr, org, div, year_now):
    raw = split_cells(r)
    if len(raw) < 4 or any(c.startswith("!a") for c in raw):
        return None
    flag = re.search(r"\{\{flag(?:icon|s|country)?\|([A-Z]{3})", raw[0]) or re.search(r"\{\{flag(?:icon|s)\|([A-Z]{3})", " ".join(raw[:2]))
    if not flag:
        return None
    nation = FIX_NATION.get(flag.group(1), flag.group(1))
    # Colunas pelo cabeçalho (a ordem muda de lista para lista).
    col = {}
    for k, h in enumerate(hdr):
        if "name" in h and "nick" not in h:
            col.setdefault("name", k)
        elif "nick" in h:
            col.setdefault("nick", k)
        elif h.startswith("age"):
            col.setdefault("age", k)
        elif h.startswith("ht"):
            col.setdefault("ht", k)
        elif "mma record" in h:
            col.setdefault("rec", k)
        elif "last" in h:
            col.setdefault("last", k)
    if "name" not in col or "rec" not in col or len(raw) < len(hdr) - 1:
        return None
    def cell(key):
        k = col.get(key, -1)
        return raw[k] if 0 <= k < len(raw) else ""
    name_raw = cell("name")
    champ = bool(re.search(r"\((?:C|c)\)", name_raw)) and "interim" not in name_raw.lower()
    name = strip_markup(re.sub(r"\[\[[^\]]*\|\((?:C|IC|c)\)\]\]", "", name_raw))
    name = re.sub(r"\((?:C|IC|c)\)", "", name).strip()
    name = re.sub(r"\s*\(.*?\)\s*$", "", name).strip()
    parts = name.split(" ")
    if len(parts) < 2 or not re.match(r"^[\w .'\-]+$", name, re.U):
        return None
    rec = strip_markup(cell("rec"))
    m = RECORD.match(rec)
    if not m:
        return None
    w, l, d, nc = int(m.group(1)), int(m.group(2)), int(m.group(3) or 0), int(m.group(4) or 0)
    if w + l + d < 2:
        return None
    last = strip_markup(cell("last"))
    ly = re.search(r"(20\d\d)", last)
    if ly and int(ly.group(1)) < year_now - 2:
        return None
    e = {"nome": parts[0], "sobrenome": " ".join(parts[1:]), "apelido": strip_markup(cell("nick")).strip("| "),
         "pais": nation, "cartel": "%d-%d-%d" % (w, l, d), "org": org}
    if nc:
        e["sem_resultado"] = nc
    born = re.search(r"\{\{(?:age nts|birth date and age|bda)\|(\d{4})\|(\d{1,2})\|(\d{1,2})", cell("age"), re.I)
    if born:
        e["nascimento"] = int(born.group(1))
        e["mes"] = int(born.group(2))
    ht = cell("ht")
    hm = re.search(r"ft=(\d+)\|in=(\d+(?:\.\d+)?)", ht)
    if hm:
        e["altura"] = int(round((int(hm.group(1)) * 12 + float(hm.group(2))) * 2.54))
    else:
        cm = re.search(r"\|m=(\d\.\d+)", ht) or re.search(r"cm=(\d{3})", ht)
        if cm:
            v = float(cm.group(1))
            e["altura"] = int(round(v * 100 if v < 3 else v))
    if "altura" in e and not 145 <= e["altura"] <= 215:
        e.pop("altura")
    if champ:
        e["campeao"] = True
    e["_div"] = div
    return e


def main():
    folder, roster_path, out_path = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    nations = set(json.loads((Path(roster_path).parent / "nations.json").read_text(encoding="utf-8"))["nations"].keys())
    roster = json.loads(roster_path.read_text(encoding="utf-8"))
    taken = set()
    for rows in roster["categorias"].values():
        for e in rows:
            taken.add(norm(e["nome"] + " " + e["sobrenome"]))
    hist = json.loads((Path(roster_path).parent / "historia_real.json").read_text(encoding="utf-8"))
    for d in hist.get("lendas", {}).values():
        taken.add(norm("%s %s" % (d.get("n", ""), d.get("s", ""))))
    cats = {}
    count = {}
    for org, title in SOURCES:
        p = folder / (title + ".wiki")
        if not p.exists():
            continue
        for e in parse(p, org, 2026):
            key = norm(e["nome"] + " " + e["sobrenome"])
            if key in taken or e["pais"] not in nations:
                continue
            taken.add(key)
            div = e.pop("_div")
            cats.setdefault(div, []).append(e)
            count[org] = count.get(org, 0) + 1
    # As casas montadas à mão (Cage Warriors, LFA, Brave...) não têm lista na Wikipedia: ficam como
    # estão no arquivo, depois das listas, sem repetir quem a lista trouxe.
    mine = {org for org, _ in SOURCES}
    kept = {}
    old_doc, old_consulta = "", "2026-12-15"
    if out_path.exists():
        old = json.loads(out_path.read_text(encoding="utf-8"))
        old_doc, old_consulta = old.get("_doc", ""), old.get("consulta", old_consulta)
        for div, rows in old.get("categorias", {}).items():
            for e in rows:
                if e.get("org") in mine or norm(e["nome"] + " " + e["sobrenome"]) in taken:
                    continue
                taken.add(norm(e["nome"] + " " + e["sobrenome"]))
                kept.setdefault(div, []).append(e)
                count[e["org"]] = count.get(e["org"], 0) + 1
    def quality(e):
        w, l, d = (int(x) for x in e["cartel"].split("-"))
        # Campeões, depois o ONE (a liga asiática do jogo vive deles), depois o melhor cartel.
        return (0 if e.get("campeao") else 1, 0 if e["org"] == "one" else 1, -(w - 0.8 * l + 0.15 * min(w + l, 30)))
    for div in cats:
        cats[div].sort(key=quality)
    for div, rows in kept.items():
        cats.setdefault(div, []).extend(rows)
    order = ["M120", "M93", "M84", "M77", "M70", "M66", "M61", "M57", "F61", "F57", "F52"]
    doc = {
        "_doc": old_doc if out_path.exists() else "Elenco atual das ligas regionais e do ONE (MMA) para o Mundo real.",
        "consulta": old_consulta,
        "ligas": count,
        "categorias": {d: cats[d] for d in order if d in cats},
    }
    out_path.write_text(json.dumps(doc, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print("total", sum(count.values()), count, {d: len(v) for d, v in doc["categorias"].items()})


if __name__ == "__main__":
    main()
