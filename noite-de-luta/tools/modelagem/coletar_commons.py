#!/usr/bin/env python3
"""Coleta fotos livres (Wikimedia Commons) de cada atleta do Mundo real, fora do repositório.

Fontes, na ordem: verbete da Wikipédia em vários idiomas (imagem principal e arquivos do
artigo com o nome do atleta), o item do Wikidata (P18, imagem; P373, categoria do Commons) e a
categoria do atleta no Commons. Só arquivos com licença e autor registrados entram no manifesto.

As imagens servem para medir proporções (tools/modelagem/medir.py) e para treinar o detector
de pontos do jogo. Nunca vão para o git nem para o APK.

    python3 tools/modelagem/coletar_commons.py --saida /tmp/fotos [--max 10] [--so alex-pereira,...]

Usa uma conexão por vez, com pausa entre pedidos, e um User-Agent genérico do projeto.
"""
import argparse
import hashlib
import json
import os
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request

UA = "CagePulseFaceModelBuilder/0.1 (game asset research; non-commercial)"
LANGS = ["en", "pt", "es", "ru", "fr", "de", "pl", "ja", "zh", "ka", "uk"]
EXT = (".jpg", ".jpeg", ".png", ".webp")
PAUSE = float(os.environ.get("PAUSA", "1.0"))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def slug(text):
    s = unicodedata.normalize("NFKD", text.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = s.replace("ł", "l").replace("ø", "o").replace("đ", "d").replace("ı", "i")
    out = re.sub(r"[^a-z0-9]+", "-", s).strip("-")
    return out


_last = [0.0]


def get(url, binary=False, tries=4):
    for attempt in range(tries):
        wait = PAUSE - (time.time() - _last[0])
        if wait > 0:
            time.sleep(wait)
        _last[0] = time.time()
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=40) as r:
                data = r.read()
                return data if binary else json.loads(data.decode("utf-8"))
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and attempt + 1 < tries:
                # O limite é por endereço e por minuto. Esperar mais a cada tentativa.
                time.sleep(20 * (attempt + 1))
                continue
            return None
        except Exception:
            if attempt + 1 < tries:
                time.sleep(2 * (attempt + 1))
                continue
            return None
    return None


def api(host, **params):
    params.setdefault("format", "json")
    params.setdefault("formatversion", "2")
    return get("https://%s/w/api.php?%s" % (host, urllib.parse.urlencode(params)))


def roster():
    """Nome e slug dos atletas do Mundo real e das fichas da PFL e do ONE."""
    out = {}
    d = json.load(open(os.path.join(ROOT, "data/world/mundo_real.json"), encoding="utf-8"))
    for rows in d.get("categorias", {}).values():
        for e in rows:
            name = ("%s %s" % (e.get("nome", ""), e.get("sobrenome", ""))).strip()
            if name:
                out[slug(name)] = name
    p = json.load(open(os.path.join(ROOT, "data/world/perfis_ligas.json"), encoding="utf-8"))
    for e in p.get("atletas", {}).values():
        name = str(e.get("nome", "")).strip()
        if name and slug(name) not in out:
            out[slug(name)] = name
    return out


SPORT = ("martial", "mma", "fighter", "kickbox", "wrestler", "judoka", "boxer", "grappler", "jiu-jitsu")


def summary(lang, title):
    return get("https://%s.wikipedia.org/api/rest_v1/page/summary/%s" % (lang, urllib.parse.quote(title.replace(" ", "_"), safe="")))


def find_entity(name):
    """O item do Wikidata do verbete de lutador em inglês (o nome, "(fighter)" ou "(mixed martial artist)")."""
    for title in [name, name + " (fighter)", name + " (mixed martial artist)"]:
        js = summary("en", title)
        if not js or js.get("type") == "disambiguation":
            continue
        text = ((js.get("description") or "") + " " + (js.get("extract") or "")).lower()
        if any(w in text for w in SPORT) and js.get("wikibase_item"):
            return js["wikibase_item"]
    return ""


def entity(q):
    js = get("https://www.wikidata.org/wiki/Special:EntityData/%s.json" % q)
    if not js:
        return {}
    ent = js.get("entities", {}).get(q) or next(iter(js.get("entities", {}).values()), {})
    claims = ent.get("claims", {})
    vals = lambda p: [c["mainsnak"]["datavalue"]["value"] for c in claims.get(p, []) if "datavalue" in c.get("mainsnak", {})]
    sites = {k[:-4]: v["title"] for k, v in ent.get("sitelinks", {}).items() if k.endswith("wiki") and k[:-4] in LANGS}
    return {"p18": vals("P18"), "p373": (vals("P373") or [""])[0], "sites": sites}


def media_list(lang, title, key):
    js = get("https://%s.wikipedia.org/api/rest_v1/page/media-list/%s" % (lang, urllib.parse.quote(title.replace(" ", "_"), safe="")))
    out = []
    for it in (js or {}).get("items", []):
        if it.get("type") != "image":
            continue
        name = urllib.parse.unquote(it["title"]).split(":", 1)[-1].replace("_", " ")
        s = slug(name)
        if not name.lower().endswith(EXT) or "flag" in s or "logo" in s or "map" in s.split("-"):
            continue
        if it.get("leadImage") or key in s:
            out.append(name)
    return out


def category(cat):
    raw = get("https://commons.wikimedia.org/wiki/Category:" + urllib.parse.quote(cat.replace(" ", "_")), binary=True)
    if not raw:
        return []
    names = []
    for f in re.findall(r'href="/wiki/File:([^"#?]+)"', raw.decode("utf-8", "replace")):
        name = urllib.parse.unquote(f).replace("_", " ")
        if name.lower().endswith(EXT) and name not in names:
            names.append(name)
    return names


def thumb(name, px=1280):
    under = name.replace(" ", "_")
    md = hashlib.md5(under.encode("utf-8")).hexdigest()
    q = urllib.parse.quote(under)
    base = "https://thumb.wikimedia.org/wikipedia/commons/thumb/%s/%s/%s/%dpx-%s" % (md[0], md[:2], q, px, q)
    if under.lower().endswith(".webp"):
        base += ".png"
    return base, "https://upload.wikimedia.org/wikipedia/commons/%s/%s/%s" % (md[0], md[:2], q)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--saida", required=True)
    ap.add_argument("--max", type=int, default=8, help="fotos por atleta")
    ap.add_argument("--so", default="", help="slugs separados por vírgula")
    ap.add_argument("--idiomas", default="en,pt,ru", help="verbetes consultados além do Wikidata")
    args = ap.parse_args()
    names = roster()
    if args.so:
        wanted = set(args.so.split(","))
        names = {k: v for k, v in names.items() if k in wanted}
    os.makedirs(args.saida, exist_ok=True)
    manifest_path = os.path.join(args.saida, "manifesto.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    langs = args.idiomas.split(",")
    done = 0
    todo = [k for k in sorted(names) if k not in manifest]
    for key in todo:
        q = find_entity(names[key])
        rows = []
        if q:
            ent = entity(q)
            ordered = list(ent.get("p18", []))
            for lang in langs:
                if lang in ent.get("sites", {}):
                    ordered += media_list(lang, ent["sites"][lang], key)
            cat = category(ent["p373"]) if ent.get("p373") else []
            # Primeiro os arquivos com o nome do atleta, depois o resto da categoria.
            ordered += [n for n in cat if key in slug(n)] + [n for n in cat if key not in slug(n)]
            seen = []
            for n in ordered:
                if n not in seen:
                    seen.append(n)
            folder = os.path.join(args.saida, key)
            for n in seen:
                if len(rows) >= args.max:
                    break
                small, original = thumb(n)
                data = get(small, binary=True) or get(original, binary=True)
                if not data or len(data) < 8000 or len(data) > 30 * 1024 * 1024:
                    continue
                os.makedirs(folder, exist_ok=True)
                ext = ".png" if data[:4] == b"\x89PNG" else (".webp" if data[8:12] == b"WEBP" else ".jpg")
                fn = "%02d%s" % (len(rows), ext)
                with open(os.path.join(folder, fn), "wb") as fh:
                    fh.write(data)
                rows.append({"file": fn, "title": "File:" + n, "page": "https://commons.wikimedia.org/wiki/File:" + urllib.parse.quote(n.replace(" ", "_")),
                             "main": n in ent.get("p18", [])})
        manifest[key] = {"name": names[key], "wikidata": q, "fotos": rows}
        done += 1
        if done % 10 == 0 or done == len(todo):
            json.dump(manifest, open(manifest_path, "w"), ensure_ascii=False, indent=1)
            print("%d/%d atletas, %d com fotos, %d fotos" % (done, len(todo), sum(1 for v in manifest.values() if v["fotos"]),
                                                           sum(len(v["fotos"]) for v in manifest.values())), flush=True)
    json.dump(manifest, open(manifest_path, "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    sys.exit(main())
