"""Replaying each factual cohort against its own roster and the current data."""

import hashlib
import json
import os
import subprocess
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OLD = "8d31d2d2bb5d6468343591ddffc7fd99c039e3b9"
ORDER = ("noite", "triagem", "oficial", "veteranos", "rizin")
CATEGORIES = ("sources", "athletes", "teams")
SRC = "tools/catalogo_real/revisados.json"


def read(path):
    return json.loads((ROOT / path).read_bytes())


def digest(obj):
    data = json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(data.encode()).hexdigest()


@lru_cache(None)
def historical_bytes(path):
    location = os.environ.get("CATALOGO_348")
    if location:
        return (Path(location) / path).read_bytes()
    try:
        return subprocess.check_output(
            ["git", "cat-file", "blob", f"{OLD}:noite-de-luta/{path}"],
            cwd=ROOT,
        )
    except (OSError, subprocess.CalledProcessError) as err:
        raise SystemExit(f"Falta o histórico {OLD}. Veja CATALOGO_348 em docs/CATALOGO_REAL.md.") from err


def historical(path):
    return json.loads(historical_bytes(path))


def check_cohort(target):
    if not __debug__:
        raise SystemExit("As validações exigem Python sem -O.")
    current = read(SRC)
    original = historical(SRC)
    lock = read("tools/catalogo_real/revisao_349.json")
    assert lock["base"] == OLD
    assert digest(original) == lock["base_digest"], "Catálogo histórico divergente"
    assert digest(current) == lock["current_digest"], "Catálogo atual divergente"
    previous, checksums, projected = {}, {}, {}
    for stage in ORDER:
        path = f"tools/catalogo_real/coorte_20261219_{stage}.json"
        manifest = read(path)
        assert manifest == historical(path), path
        assert set(manifest["preserved"]) == set(manifest["added"]) == set(CATEGORIES)
        layer = {}
        for category in CATEGORIES:
            info = manifest["preserved"][category]
            keys = info["keys"]
            added = manifest["added"][category]
            assert len(keys) == len(set(keys)) and len(added) == len(set(added))
            assert not set(keys).intersection(added), (stage, category)
            if previous:
                assert set(keys) == set(previous[category]), (stage, category)
            assert digest({k: current[category][k] for k in keys}) == info["sha256"], (stage, category)
            layer[category] = {k: current[category][k] for k in keys + added}
        if stage == target:
            projected = layer
        previous = layer
        for path, expected in manifest["unchanged_files_sha256"].items():
            assert checksums.setdefault(path, expected) == expected, path
    assert projected, target
    for category in CATEGORIES:
        assert previous[category] == original[category], category
        additions = lock["added"][category]
        assert set(current[category]) == set(previous[category]).union(additions), category
        assert set(current[category]) - set(previous[category]) == set(additions), category
    assert checksums.keys() <= lock["current_files_sha256"].keys()
    for path, expected in checksums.items():
        assert hashlib.sha256(historical_bytes(path)).hexdigest() == expected, "Base histórica " + path
    for path, expected in lock["current_files_sha256"].items():
        assert hashlib.sha256((ROOT / path).read_bytes()).hexdigest() == expected, "Revisão 3.49 " + path
    return projected
