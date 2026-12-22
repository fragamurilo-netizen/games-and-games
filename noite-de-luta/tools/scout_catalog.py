"""python3 tools/scout_catalog.py PASTA_CSV, na raiz do jogo.
Dados esportivos do UFCStats espelhados em github.com/Greco1899/scrape_ufc_stats.
Nenhuma foto ou traço facial. O histórico é o recorte com estatísticas válidas
da amostra, sem simular cartel de outras ligas ou atribuir homônimos.
"""
from collections import Counter
from datetime import datetime
from pathlib import Path
import json
import re
import sys
from ufc_sample import rows, sample, norm

REVISION = "32a944381ee622963a979cc40fa6a9c12d401f4e"
SOURCE = f"https://github.com/Greco1899/scrape_ufc_stats/tree/{REVISION}"


def build(folder):
    records = list(rows(folder, "fighter_tott"))
    names = {r["URL"]: r for r in rows(folder, "fighter_details")}
    counts = Counter(norm(r["FIGHTER"]) for r in records)
    unique = {k for k, v in counts.items() if k and v == 1}
    totals = sample(folder, unique, archive=True)
    entries = {}
    for r in records:
        uid = r["URL"].split("/")[-1]
        if not re.fullmatch("[a-f0-9]{16}", uid) or not r["FIGHTER"]:
            continue
        item = {"name": r["FIGHTER"]}
        nick = names.get(r["URL"], {}).get("NICKNAME")
        if nick and nick != "--":
            item["nickname"] = nick
        if r["DOB"] not in ("--", ""):
            item["dob"] = datetime.strptime(r["DOB"], "%b %d, %Y").date().isoformat()
        if r["STANCE"] in {"Switch", "Orthodox", "Southpaw"}:
            item["stance"] = r["STANCE"]
        height = re.findall(r"\d+", r["HEIGHT"])
        if len(height) == 2:
            item["height_cm"] = round((int(height[0]) * 12 + int(height[1])) * 2.54)
        for key, stat, unit in [("weight_kg", "WEIGHT", .45359237), ("reach_cm", "REACH", 2.54)]:
            if match := re.search(r"\d+(?:\.\d+)?", r[stat]):
                item[key] = round(float(match[0]) * unit, 1)
        key = norm(item["name"])
        if key in totals:
            item.update(totals[key])
        elif key not in unique:
            item["ambiguous"] = True
        assert uid not in entries
        entries[uid] = item
    archive = {"source": SOURCE, "through": max(e.get("last", "") for e in entries.values()), "athletes": entries}
    out = Path("data/world/scout.json")
    out.write_text(json.dumps(archive, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf8")
    print(len(entries), "fichas", len(totals), "amostras", sum(e.get("n", 0) for e in entries.values()), "participações", archive["through"])


if __name__ == "__main__":
    build(Path(sys.argv[1]))
