"""Confere retratos estáticos sem baixar ou guardar imagens.

python3 -B tools/real_photo_catalog.py --listar
python3 -B tools/real_photo_catalog.py PASTA [PASTA ...]

Use HTMLs oficiais <liga>-<slug>.html ou .html.gz (UFC também <slug>.html).
"""
import argparse
import gzip
import json
from pathlib import Path
import re

from ufc_ativos import WORLD, HEADINGS, HOMONYMS, PAGES, entries, field, slug

SITES = {"ufc": "https://www.ufc.com.br/athlete/", "pfl": "https://pflmma.com/all-fighter/",
         "one": "https://www.onefc.com/athletes/"}


def load(name):
    return json.loads((WORLD / ("fotos_" + name + ".json")).read_text(encoding="utf-8"))


def matches(org, key, path, body):
    photo = field(r'property="og:image"\s+content="([^"]+)"', body)
    if org == "ufc":
        title = field('hero-profile__name[^>]*>([^<]+)', body)
        return (slug(title) in (key, HEADINGS.get(key)) and HOMONYMS.get(key, "") in body
                and re.fullmatch(r"https://(?:www\.)?ufc\.com(?:\.br)?/images/.+", photo)
                and photo.split("/images/")[1].split("?")[0] == path.split("?")[0])
    if org == "pfl":
        title = field("<title>([^<]+)", body).split("|")[0]
        file = field(r'"url"\s*:\s*"https://pflmma-prod\.s3\.amazonaws\.com/fighters/headshots/([^"]+)"', body)
        return slug(title) == key and file == path
    title = re.sub(r'[“"][^”"]+[”"]', '', field('<h1[^>]*>(.*?)</h1>', body))
    banner = body.partition('class="athlete-banner')[2].partition('<h1')[0]
    return (slug(title) == key and photo in banner
            and photo == "https://cdn.onefc.com/wp-content/uploads/" + path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", type=Path, nargs="*")
    parser.add_argument("--listar", action="store_true")
    args = parser.parse_args()
    aliases = load("paginas")
    originals = dict(entries())
    failures = []
    seen = set()
    for org, site in SITES.items():
        links = load(org)
        if len(links) != len(set(links.values())) or seen.intersection(links):
            raise ValueError("Foto ou atleta duplicado em " + org)
        seen.update(links)
        for key, path in links.items():
            page = aliases[org].get(key, PAGES.get(key, key) if org == "ufc" else key)
            if not key or slug(key) != key or slug(page) != page:
                raise ValueError(key)
            if args.listar:
                print(site + page + ("/" if org == "one" else ""))
            if not args.folders:
                continue
            names = [org + "-" + page] + ([page, originals.get(key, page)] if org == "ufc" else [])
            files = (folder / (name + ext) for folder in args.folders
                     for name in names for ext in (".html.gz", ".html"))
            local = next((p for p in files if p.is_file()), None)
            if local is None:
                failures.append(key + " sem ficha")
                continue
            raw = local.read_bytes()
            if local.suffix == ".gz":
                raw = gzip.decompress(raw)
            if not matches(org, key, path, raw.decode()):
                failures.append(key + " divergente")
    if failures:
        raise SystemExit("\n".join(failures))
    if not args.listar:
        print(len(seen), "retratos distintos", "com fichas conferidas" if args.folders else "no catálogo")


if __name__ == "__main__":
    main()
