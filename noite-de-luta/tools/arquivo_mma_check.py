"""Auditoria offline do arquivo de 19/12/2026 e das identidades publicadas."""
from collections import Counter
from datetime import date
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data/world"
SRC = ROOT / "tools/catalogo_real"


def read(path):
    return json.loads(path.read_text(encoding="utf8"))


def prior_catalog():
    # As coortes históricas têm snapshots fechados. Provar que o conteúdo
    # anterior continua íntegro mesmo com novas pessoas no arquivo atual.
    prior = read(SRC / "coorte_20261219_rizin.json")
    source = read(SRC / "revisados.json")
    checks = {
        "athletes": "a4cdd79e65a80330c84a2d42fa453415a84c14793fcbcd5e443404d6bdb6e95f",
        "teams": "afbe216b7b5ef5cac972e33c51f376f7d8f6c6167abda19fcbde8ac2c64a016c",
        "sources": "9bbeb30e0c8b3060c7f5e8d0c74b68ee9a9789f6ef2e559d32d42649bdf7b2df",
    }
    for group, digest in checks.items():
        names = set(prior["preserved"][group]["keys"]) | set(prior["added"][group])
        rows = {key: source[group][key] for key in names}
        raw = json.dumps(rows, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        assert hashlib.sha256(raw.encode()).hexdigest() == digest, group
    people = read(DATA / "catalogo_verificado.json")["athletes"]
    assert people["anderson-silva"]["canonical_id"] == "legacy-history:anderson"
    assert people["anderson-silva"]["status"] == "inativo_na_promocao"
    assert people["chael-sonnen"]["status"] == "aposentado_mma"


def main():
    prior_catalog()
    archive = read(DATA / "arquivo_mma.json")
    history = read(DATA / "historia_real.json")
    scout = read(DATA / "scout.json")["athletes"]
    aliases = read(DATA / "espelho.json")["pessoas"]
    people = archive["athletes"]
    links = archive["links"]
    historical = history["lendas"]
    assert {row["history"] for row in people.values()} == {k for k, row in historical.items() if not row["ativo"]}
    assert len({row["history"] for row in people.values()}) == len(people)
    uids = [r["uid"] for r in people.values() if r.get("uid")] + list(links.values())
    assert len(uids) == len(set(uids)) and set(uids) <= set(scout)
    opposition = set()
    n_bouts = n_titles = n_unknown = 0
    for key, row in people.items():
        assert key == "s:" + row["path"].rsplit("-", 1)[1]
        assert row["name"] in aliases and row["name"] != aliases[row["name"]]
        fighter = historical[row["history"]]
        bouts = row["fights"]
        assert bouts and [x[0] for x in bouts] == sorted(x[0] for x in bouts)
        results = Counter(b[1] for b in bouts)
        assert fighter["rec"] == [results[k] for k in ("V", "D", "E", "SR")]
        assert sum(fighter["rec"]) == len(bouts)
        assert fighter["ultima_mma"] == [int(s) for s in bouts[-1][0].split("-")]
        assert sum(fighter["kw"]) == results["V"] and sum(fighter["kl"]) == results["D"]
        for b in bouts:
            assert len(b) in (10, 11) and b[2] and b[7] and b[9] != key
            assert date.fromisoformat(b[0]) <= date.fromisoformat(archive["checked"])
            n_bouts += 1
            n_titles += bool(b[8])
            if b[9]:
                assert b[9].startswith("s:") and b[9][2:].isdigit()
                assert b[2] in aliases and b[2] != aliases[b[2]]
                opposition.add(b[9])
            else:
                assert b[2] == "Adversário não identificado"
                n_unknown += 1
    assert set(links) <= opposition - set(people)
    assert historical["anderson"]["rec"] == [34, 11, 0, 1]
    assert historical["sonnen"]["rec"] == [31, 17, 1, 0]
    for first, other, result in [("s:1356", "s:4112", "V"), ("s:4112", "s:1356", "D")]:
        series = [b for b in people[first]["fights"] if b[9] == other]
        assert [(b[0], b[1], b[3], b[5], b[6]) for b in series] == [
            ("2010-08-07", result, "FIN", 5, "3:10"), ("2012-07-07", result, "TKO", 2, "1:55")]
        assert all(b[8] == 1 and b[10] == "M84" for b in series)
    champions = [x[0] for group in history["outras"] for x in group["titulares"]]
    assert len(champions) == 61 and set(champions) <= set(aliases)
    print(f"Arquivo OK · {len(people)} perfis · {n_bouts} resultados · {n_titles} títulos e finais")
    print(f"{len(opposition - set(people))} adversários adicionais · {len(links)} IDs cruzados · {n_unknown} sem nome")


if __name__ == "__main__":
    main()
