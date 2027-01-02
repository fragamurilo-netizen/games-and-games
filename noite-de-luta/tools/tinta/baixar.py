"""Baixa as gravuras e as letras usadas nas tatuagens: python3 tools/tinta/baixar.py PASTA

Gravuras: Openclipart, todas em domínio público (CC0). A onda é "A Grande Onda de Kanagawa", de Hokusai, em
domínio público. Letras: Google Fonts, licença SIL Open Font License."""
import os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
GRAVURAS = """123 369 3271 3874 4586 15011 20058 26761 27166 110671 117895 168398 175534 177017 181430 181807 192723 195869 202710 214114 216895 217509 220718 220731 221374 223009 240302 255311 266685 287994 291101 298467 300010 306687 308015 312999 314839 316052 317292 318468 319582 319650 320482 321460 325826 325881 326071 327019 327234 332452 336361 336512 337351 337353 337356 337357 338127 339173 339484 339496 340578 344245 346758 348323 348604 352188 352197 353346""".split()
LETRAS = {"GreatVibes": "greatvibes/GreatVibes-Regular.ttf", "Pinyon": "pinyonscript/PinyonScript-Regular.ttf",
          "Fraktur": "unifrakturcook/UnifrakturCook-Bold.ttf", "Pirata": "pirataone/PirataOne-Regular.ttf",
          "Cinzel": "cinzel/Cinzel%5Bwght%5D.ttf", "Monsieur": "monsieurladoulaise/MonsieurLaDoulaise-Regular.ttf",
          "Maguntia": "unifrakturmaguntia/UnifrakturMaguntia-Book.ttf", "Grenze": "grenzegotisch/GrenzeGotisch%5Bwght%5D.ttf",
          "Rocker": "newrocker/NewRocker-Regular.ttf", "MeaCulpa": "meaculpa/MeaCulpa-Regular.ttf", "Italianno": "italianno/Italianno-Regular.ttf",
          "AlexBrush": "alexbrush/AlexBrush-Regular.ttf", "Rye": "rye/Rye-Regular.ttf", "Fell": "imfellenglish/IMFeENrm28P.ttf",
          "Sedgwick": "sedgwickavedisplay/SedgwickAveDisplay-Regular.ttf", "Kaushan": "kaushanscript/KaushanScript-Regular.ttf",
          "YujiBoku": "yujiboku/YujiBoku-Regular.ttf", "Marck": "marckscript/MarckScript-Regular.ttf", "Ruslan": "ruslandisplay/RuslanDisplay-Regular.ttf",
          "ZhiMang": "zhimangxing/ZhiMangXing-Regular.ttf", "Aref": "arefruqaa/ArefRuqaa-Bold.ttf", "Nanum": "nanumbrushscript/NanumBrushScript-Regular.ttf",
          "Typewriter": "../apache/specialelite/SpecialElite-Regular.ttf", "RockSalt": "../apache/rocksalt/RockSalt-Regular.ttf"}


def baixa(par):
    url, destino = par
    if not os.path.exists(destino):
        pedido = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(pedido, timeout=60) as r, open(destino, "wb") as f:
            f.write(r.read())
    return destino, os.path.getsize(destino)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    pasta = sys.argv[1]
    for sub in ("g", "f"):
        os.makedirs(os.path.join(pasta, sub), exist_ok=True)
    fila = [("https://openclipart.org/image/1600px/" + i, os.path.join(pasta, "g", i + ".png")) for i in GRAVURAS]
    fila += [("https://raw.githubusercontent.com/google/fonts/main/ofl/" + v, os.path.join(pasta, "f", k + ".ttf")) for k, v in LETRAS.items()]
    fila.append(("https://upload.wikimedia.org/wikipedia/commons/a/a5/Tsunami_by_hokusai_19th_century.jpg", os.path.join(pasta, "g", "hokusai.jpg")))
    with ThreadPoolExecutor(6) as ex:
        for destino, bytes_ in ex.map(baixa, fila):
            print(destino, bytes_)
