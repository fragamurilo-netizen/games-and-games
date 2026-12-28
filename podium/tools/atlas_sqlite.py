"""Converte as partes NDJSON do atlas do PODIUM em uma base SQLite opcional."""

import argparse
import json
import math
from pathlib import Path
import sqlite3
import sys
import tempfile
import unicodedata


DATA = Path(__file__).resolve().parents[1] / "data"
SCHEMA = """
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;
PRAGMA user_version = 1;
CREATE TABLE paises (
    cod TEXT PRIMARY KEY, nome TEXT NOT NULL
) WITHOUT ROWID;
CREATE TABLE provas (
    id TEXT PRIMARY KEY, esporte TEXT NOT NULL, prova TEXT NOT NULL,
    unidade TEXT NOT NULL, menor INTEGER NOT NULL CHECK(menor IN (0,1))
) WITHOUT ROWID;
CREATE TABLE clubes (
    pais TEXT REFERENCES paises(cod), nome TEXT NOT NULL,
    PRIMARY KEY (pais, nome)
) WITHOUT ROWID;
CREATE TABLE atletas (
    id TEXT PRIMARY KEY, pais TEXT NOT NULL REFERENCES paises(cod),
    prova_id TEXT NOT NULL REFERENCES provas(id),
    nome TEXT NOT NULL, nome_busca TEXT NOT NULL COLLATE NOCASE,
    sexo TEXT NOT NULL, idade INTEGER NOT NULL CHECK(idade > 0),
    altura REAL NOT NULL CHECK(altura > 0), peso REAL NOT NULL CHECK(peso > 0),
    mao TEXT NOT NULL, pe TEXT NOT NULL, funcao TEXT NOT NULL,
    estilo TEXT NOT NULL, cidade TEXT NOT NULL, clube TEXT,
    tecnica TEXT NOT NULL, bio TEXT NOT NULL, forca REAL NOT NULL,
    marca TEXT, marca_ano INTEGER,
    FOREIGN KEY (pais, clube) REFERENCES clubes(pais, nome)
) WITHOUT ROWID;
CREATE TABLE atributos (
    atleta_id TEXT REFERENCES atletas(id), atributo TEXT NOT NULL, valor REAL NOT NULL,
    PRIMARY KEY (atleta_id, atributo)
) WITHOUT ROWID;
CREATE TABLE historico (
    atleta_id TEXT REFERENCES atletas(id), ordem INTEGER NOT NULL,
    ano INTEGER NOT NULL, descricao TEXT NOT NULL,
    medalha INTEGER NOT NULL CHECK(medalha BETWEEN 0 AND 3),
    categoria INTEGER NOT NULL CHECK(categoria BETWEEN 0 AND 2),
    PRIMARY KEY (atleta_id, ordem)
) WITHOUT ROWID;
CREATE TABLE recordes (
    prova_id TEXT NOT NULL REFERENCES provas(id),
    tipo TEXT NOT NULL CHECK(tipo IN ('mundial','jogos','nacional')),
    pais TEXT REFERENCES paises(cod), valor REAL NOT NULL,
    ano INTEGER, estimado INTEGER NOT NULL CHECK(estimado IN (0,1)),
    CHECK ((tipo = 'nacional') = (pais IS NOT NULL))
);
CREATE UNIQUE INDEX recorde_geral ON recordes(prova_id, tipo) WHERE pais IS NULL;
CREATE UNIQUE INDEX recorde_pais ON recordes(pais, prova_id) WHERE pais IS NOT NULL;
CREATE INDEX recorde_prova ON recordes(prova_id, tipo, valor);
CREATE INDEX atleta_nome ON atletas(nome);
CREATE INDEX atleta_busca ON atletas(nome_busca);
CREATE INDEX atleta_prova ON atletas(prova_id, pais);
CREATE INDEX atleta_pais ON atletas(pais, prova_id);
CREATE INDEX atleta_clube ON atletas(clube, pais);
CREATE INDEX historico_ano ON historico(ano, categoria, medalha);
CREATE INDEX atributo_valor ON atributos(atributo, valor DESC);
"""


def catalog(name, key, expected):
    rows = json.loads((DATA / (name + ".json")).read_text(encoding="utf-8"))[name]
    ids = {row[key] for row in rows}
    if len(ids) != expected or len(rows) != expected:
        raise ValueError(f"catálogo {name} precisa de {expected} IDs distintos")
    return ids


def text(value, label, required=False):
    if not isinstance(value, str) or (required and not value.strip()):
        raise ValueError(f"texto inválido em {label}")
    return value


def number(value, label, integer=False):
    if type(value) not in (int, float) or not math.isfinite(value):
        raise ValueError(f"número inválido em {label}")
    if integer and int(value) != value:
        raise ValueError(f"esperado inteiro em {label}")
    return int(value) if integer else value


def flag(value, label):
    if type(value) is not bool:
        raise ValueError(f"esperado booleano em {label}")
    return int(value)


def search_key(name):
    return "".join(c for c in unicodedata.normalize("NFKD", name.casefold())
                   if not unicodedata.combining(c))


class Atlas:
    def __init__(self, db):
        self.db = db
        self.countries = catalog("paises", "cod", 206)
        self.events = catalog("esportes", "id", 166)
        self.labels = {}
        self.records = {}

    def dimension(self, table, key, values, sql):
        # Uma parte não pode renomear um país nem mudar a unidade de uma prova.
        if (table, key) not in self.labels:
            self.db.execute(sql, (key, *values))
            self.labels[table, key] = values
        elif self.labels[table, key] != values:
            raise ValueError(f"dados incompatíveis em {table} para {key}")

    def records_for(self, country, event, records):
        if not isinstance(records, dict) or records.keys() - {"mundial", "jogos", "nacional"}:
            raise ValueError("recordes inválidos")
        for kind, item in records.items():
            if item == {}:
                continue
            if not isinstance(item, dict):
                raise ValueError(f"recorde {kind} inválido")
            key = (event, kind, country if kind == "nacional" else None)
            values = (number(item["v"], "v"), number(item.get("ano", 0), "ano", True) or None,
                      flag(item.get("estimado", False), "estimado"))
            if key not in self.records:
                self.db.execute("INSERT INTO recordes VALUES (?,?,?,?,?,?)", key + values)
                self.records[key] = values
            elif self.records[key] != values:
                raise ValueError(f"recordes divergentes para {key}")

    def add(self, row):
        country = text(row["pais"], "pais", True)
        event = text(row["prova_id"], "prova_id", True)
        uid = text(row["id"], "id", True)
        if country not in self.countries or event not in self.events:
            raise ValueError(f"país ou prova fora do catálogo em {uid}")
        if not uid.startswith(f"{country}:{event}:") or not uid.split(":")[-1]:
            raise ValueError(f"ID incompatível com país e prova em {uid}")
        self.dimension("paises", country, (text(row["delegacao"], "delegacao", True),),
                       "INSERT INTO paises VALUES (?,?)")
        self.dimension("provas", event, (text(row["esporte"], "esporte", True),
                       text(row["prova"], "prova", True), text(row["unidade"], "unidade"),
                       flag(row["menor"], "menor")), "INSERT INTO provas VALUES (?,?,?,?,?)")
        name = text(row["nome"], "nome", True)
        club = text(row["clube"], "clube") or None
        if club:
            self.db.execute("INSERT OR IGNORE INTO clubes VALUES (?,?)", (country, club))
        self.db.execute("INSERT INTO atletas VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
            uid, country, event, name, search_key(name), text(row["sexo"], "sexo", True),
            number(row["idade"], "idade", True), number(row["altura"], "altura"),
            number(row["peso"], "peso"), text(row["mao"], "mao"), text(row["pe"], "pe"),
            text(row["funcao"], "funcao"), text(row["estilo"], "estilo"),
            text(row["cidade"], "cidade"), club, text(row["tecnica"], "tecnica"),
            text(row["bio"], "bio"), number(row["forca"], "forca"),
            text(row["marca"], "marca") or None, number(row["marca_ano"], "marca_ano", True) or None))
        if not isinstance(row["atributos"], dict) or not isinstance(row["eventos"], list):
            raise ValueError("esperados atributos em objeto e eventos em lista")
        self.db.executemany("INSERT INTO atributos VALUES (?,?,?)",
                            ((uid, text(k, "atributo", True), number(v, k)) for k, v in row["atributos"].items()))
        for index, entry in enumerate(row["eventos"]):
            if not isinstance(entry, list) or len(entry) != 4:
                raise ValueError(f"evento inválido na posição {index}")
            year, description, medal, category = entry
            self.db.execute("INSERT INTO historico VALUES (?,?,?,?,?,?)", (
                uid, index, number(year, "ano", True), text(description, "descricao", True),
                number(medal, "medalha", True), number(category, "categoria", True)))
        self.records_for(country, event, row["recordes"])

    def validate(self, partial):
        count = self.db.execute("SELECT count(*) FROM atletas").fetchone()[0]
        if not count:
            raise ValueError("atlas vazio")
        pairs = set(self.db.execute("SELECT DISTINCT pais, prova_id FROM atletas"))
        missing = len(self.countries) * len(self.events) - len(pairs)
        if missing and not partial:
            example = next((c, e) for c in sorted(self.countries) for e in sorted(self.events)
                           if (c, e) not in pairs)
            raise ValueError(f"faltam {missing} combinações de país e prova, incluindo {example}")
        if self.db.execute("PRAGMA foreign_key_check").fetchone():
            raise ValueError("referência inválida")
        if self.db.execute("PRAGMA integrity_check").fetchone() != ("ok",):
            raise ValueError("falha de integridade do SQLite")
        return f"{count} atletas, {len(pairs)}/34196 combinações, {len(self.records)} recordes"


def convert(inputs, output, partial=False):
    if output.suffix.lower() not in {".sqlite", ".db", ".sqlite3"} or output.resolve() in {p.resolve() for p in inputs}:
        raise ValueError("escolha uma saída .sqlite ou .db distinta das entradas")
    output.parent.mkdir(parents=True, exist_ok=True)
    # A publicação por troca no mesmo volume protege a base anterior até
    # de uma interrupção durante a leitura da última parte.
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        dest = Path(tmp) / "atlas.sqlite"
        db = sqlite3.connect(dest)
        try:
            with db:
                db.executescript(SCHEMA)
                atlas = Atlas(db)
                for path in inputs:
                    with path.open(encoding="utf-8-sig") as stream:
                        for line_no, line in enumerate(stream, 1):
                            if not line.strip():
                                continue
                            try:
                                atlas.add(json.loads(line))
                            except (KeyError, ValueError, TypeError, OverflowError, sqlite3.Error) as exc:
                                raise ValueError(f"{path}, linha {line_no} • {exc}") from exc
                info = atlas.validate(partial)
                db.execute("ANALYZE")
        finally:
            db.close()
        dest.replace(output)
    return info


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="arquivo SQLite de destino")
    parser.add_argument("--parcial", action="store_true", help="aceitar cobertura incompleta para testes")
    parser.add_argument("partes", nargs="+", type=Path, help="uma ou mais partes NDJSON do mesmo atlas")
    args = parser.parse_args()
    try:
        print(convert(args.partes, args.out, args.parcial))
    except (OSError, ValueError, sqlite3.Error) as exc:
        print(f"Erro ao montar o atlas • {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
