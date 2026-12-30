#!/usr/bin/env python3
"""Tabelas para o gerador de nomes: prenomes por país, sexo e época de nascimento, e sobrenomes por país.

Saem da base real (data/mundo/gente.json). Só entra pedaço de nome que se repete no país; assim ninguém real é copiado
inteiro e nome artístico raro fica de fora. O jogo ainda recusa a combinação que já existe na base.

  python3 tools/pipeline/nomes.py            grava data/mundo/nomes_gente.json
  python3 tools/pipeline/nomes.py KR BR EG   só mostra exemplos
"""
import hashlib, json, random, re, sys
from collections import Counter, defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CORTES = [1915, 1940, 1965, 1985]   # nascidos antes de 1915, até 1939, até 1964, até 1984 e depois
MINIMO = 150                        # país com menos gente do que isto completa o sorteio com os vizinhos
VIZINHOS = [
    "MX AR CO CL PE VE CU UY EC DO PR BO PY GT CR PA SV HN NI", "PT AO MZ CV GW ST", "EG SY LB IQ JO PS SA AE KW QA SD LY YE BH OM MR", "MA DZ TN", "CZ SK", "RS HR BA ME SI MK",
    "CM CI SN ML BF GA CD CG BJ TG NE TD GN RW BI MG", "NG GH", "KE UG TZ RW ET ER SO", "ZA ZW NA BW ZM MW LS SZ", "KZ UZ KG TJ TM", "MY SG BN", "TH LA", "VN", "KH", "CN HK TW MO SG",
    "SE", "NO", "DK", "IS", "FI", "EE", "LV LT", "NL BE LU", "RO MD", "RU BY", "GE", "AM", "AZ", "GR CY", "AL XK", "BG", "TR", "LK", "NP", "BD", "PK", "MM", "MN", "KP KR", "JM TT BB BS HT GY SR", "FJ WS PG TO", "MT", "GB", "IE", "NZ", "AU", "AF IR"]
PARTICULAS = {"da", "de", "do", "das", "dos", "del", "della", "di", "van", "von", "der", "den", "le", "la", "el", "al", "bin", "ben", "bint", "ter", "ten", "du", "des", "zu", "af", "av", "mac", "st.", "san", "abu", "abou", "e", "y", "dello", "dalla", "of", "and", "the"}
SUFIXOS = {"jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "filho", "neto", "júnior", "junior", "sobrinho", "bey", "efendi"}
FORA = {"lady", "mr", "mr.", "dj", "mc", "king", "miss", "sir", "dr", "dr.", "madame", "queen", "prince", "princess", "big", "little", "baby", "the", "sister", "brother", "saint", "abdul", "abd", "xxx", "lil", "daddy", "captain", "count"}
SOBRENOME_ANTES = {"KR", "KP", "CN", "TW", "HK", "MO", "SG", "VN", "KH"}
ZH = {"CN", "TW", "HK", "MO", "SG"}
# Sobrenome muda com o sexo: a lista feminina sai das mulheres do país, completada por regra onde a regra é segura.
FLEXAO = {"RU", "UA", "BY", "BG", "MK", "KZ", "UZ", "KG", "TJ", "TM", "AZ", "PL", "CZ", "SK", "IS", "GR", "LT", "LV"}
REGRAS = [(r"(ov|ev|yov|in|yn)$", r"\1a", "RU UA BY BG KZ UZ KG TJ TM AZ"), (r"(sky|skiy|skii)$", "skaya", "RU BY KZ"), (r"(sky|skyi)$", "ska", "UA"), (r"ski$", "ska", "PL BG MK"), (r"cki$", "cka", "PL"), (r"dzki$", "dzka", "PL")]
A_MAO = {"VN": {"M": "Minh Quân|Văn Hùng|Quốc Anh|Đức Thắng|Tuấn Kiệt|Hoàng Nam|Thanh Tùng|Gia Bảo|Hữu Phước|Anh Dũng|Minh Khôi|Quang Huy|Trung Hiếu|Đình Trọng|Xuân Bách|Thành Long|Nhật Nam|Công Danh|Việt Hoàng|Bảo Long",
                "F": "Thị Lan|Ngọc Anh|Thu Hà|Minh Châu|Thanh Hằng|Bảo Ngọc|Phương Linh|Thảo Vy|Kim Ngân|Mai Phương|Hồng Nhung|Thúy An|Diệu Linh|Hải Yến|Khánh Linh|Tường Vi|Quỳnh Như|Ánh Nguyệt|Bích Trâm|Yến Nhi",
                "S": "Nguyễn|Trần|Lê|Phạm|Huỳnh|Hoàng|Phan|Vũ|Võ|Đặng|Bùi|Đỗ|Hồ|Ngô|Dương|Lý|Đinh|Trịnh|Đoàn|Lâm|Cao|Đào|Trương|Hà|Lưu", "antes": 1}}
FAMOSOS = 9000                      # sobrenome que só um nome muito conhecido usa fica de fora


def partes(nome, iso, frentes):
    """(prenome, sobrenome) ou None quando o nome não se divide com segurança."""
    nome = re.sub(r"\s*\(.*?\)|\s+[\"“].*?[\"”]", "", nome).replace("’", "'")
    t = [x for x in nome.split() if x]
    while len(t) > 2 and t[-1].lower() in SUFIXOS:
        t.pop()
    if len(t) < 2 or any(re.search(r"[\d.&/!]", x) and not re.fullmatch(r"[A-Z]\.", x) for x in t):
        return None
    if t[0].lower() in FORA or t[0].isupper() or t[-1].isupper():
        return None
    if iso in SOBRENOME_ANTES and t[0] in frentes:
        resto = t[1:]
        if len(resto) == 1 or iso == "VN" or (iso in ("KR", "KP") and len(resto) == 2):
            return " ".join(resto) if iso == "VN" else "-".join([resto[0]] + [x.lower() for x in resto[1:]]), t[0]
        return None
    if re.fullmatch(r"[A-Z]\.", t[0]) or not t[0][0].isupper() or t[-1].lower() in SUFIXOS:
        return None
    if iso in SOBRENOME_ANTES and (len(t) > 2 or "-" in t[1] or t[1] not in frentes):
        return None
    k = len(t) - 1
    while k > 1 and t[k - 1].lower() in PARTICULAS:
        k -= 1
    sobre = " ".join(t[k:])
    if k == 1 and t[1].lower() in PARTICULAS and len(t) == 2:
        return None
    # Quem usa prenome ocidental onde o sobrenome vem antes: o til avisa o jogo para manter o prenome na frente.
    return ("~" if iso in SOBRENOME_ANTES else "") + t[0], sobre


def acaso(x):
    """Desempate estável sem ordem alfabética, para a lista curta não ficar só com nomes em A."""
    return hashlib.md5(x.encode()).hexdigest()


def limpo(x):
    x = x.lstrip("~")
    return 1 < len(x) < 17 and re.fullmatch(r"[^\W\d_][\w'’\- ]*", x) and not re.search(r"[a-z][A-Z]", x.replace("Mc", "").replace("Mac", "").replace("De", "").replace("Di", "").replace("O'", "").replace("La", "").replace("Le", ""))


def main():
    gente = json.loads((RAIZ / "data" / "mundo" / "gente.json").read_text(encoding="utf-8"))
    # Nas línguas em que o sobrenome vem antes, sobrenome é o primeiro pedaço que se repete muito.
    prim = defaultdict(Counter)
    for r in gente:
        if r[7] in SOBRENOME_ANTES and " " in r[1]:
            prim["ZH" if r[7] in ("CN", "TW", "HK", "MO", "SG") else r[7]][r[1].split()[0]] += 1
    conhecidos = {"ZH": set("Wang Li Zhang Liu Chen Yang Huang Zhao Wu Zhou Xu Sun Ma Zhu Hu Guo He Lin Gao Luo Zheng Liang Xie Song Tang Han Feng Deng Cao Peng Zeng Xiao Tian Dong Pan Yuan Cai Jiang Yu Du Ye Cheng Wei Su Lu Ding Ren Shen Yao Jin Fan Fang Shi Tan Liao Zou Xiong Bai Meng Qin Qiu Hou Jia Xia Fu Yan Gu Mao Chang Wan Qian Dai Mo Kong Xiang Chan Wong Cheung Lau Leung Kwok Lam Yeung Ho Ng Chow Tsui Yip Yuen Tse Chiu Lo Hui Mok Fong Kwan Tam Poon Lee Tsai Hsu Hsieh Chou Chiang Lai Kuo Tseng Chu Shih Hung Chiu Liao Chien Ke".split())}
    frentes = {iso: ({n for n, v in prim[iso].items() if v >= (3 if iso == "KR" else 2) and "-" not in n} if iso not in ("CN", "TW", "HK", "MO", "SG") else conhecidos["ZH"]) for iso in SOBRENOME_ANTES}
    pre, sob, tot, soh = defaultdict(Counter), defaultdict(Counter), Counter(), {}
    for i, r in enumerate(gente):
        iso, sexo, nasc = r[7], r[3], r[4]
        p = partes(r[1], iso, frentes.get(iso, set()))
        if p is None or sexo not in "MF":
            continue
        a, b = p
        if limpo(a) and limpo(b):
            tot[iso] += 1
            pre[(iso, sexo, sum(nasc >= c for c in CORTES))][a] += 1
            sob[(iso, sexo)][b] += 1
            soh.setdefault(b, i)
    grupo = {}
    for g in VIZINHOS:
        for iso in g.split():
            grupo.setdefault(iso, g.split())
    fora = {}
    for iso in sorted(tot):
        if tot[iso] < 12:
            continue
        juntos = [iso] + ([x for x in grupo.get(iso, []) if x != iso] if tot[iso] < MINIMO else [])
        grande = sum(tot[x] for x in juntos) >= MINIMO
        d = {"M": [], "F": []}
        for sexo in "MF":
            geral = Counter()
            for x in juntos:
                for f in range(5):
                    geral.update(pre[(x, sexo, f)])
            for f in range(5):
                c = Counter()
                for x in juntos:
                    peso = 3 if x == iso else 1
                    for df, w in ((0, 6), (-1, 2), (1, 2)):      # a época vizinha completa sem mandar
                        for n, v in pre[(x, sexo, f + df)].items():
                            if geral[n] >= (2 if grande else 1):
                                c[n] += v * w * peso
                l = [n for n, _ in sorted(c.items(), key=lambda z: (-z[1], acaso(z[0])))][:70]
                if len(l) < 12:                                  # época com pouca gente usa o país inteiro
                    l += [n for n, _ in geral.most_common(60) if n not in l]
                d[sexo].append("|".join(l[:70]))
        def sobrenomes(sexos):
            c = Counter()
            for x in juntos:
                for sx in sexos:
                    for n, v in sob[(x, sx)].items():
                        c[n] += v * (3 if x == iso else 1)
            bruto = Counter()
            for x in juntos:
                for sx in "MF":
                    bruto.update(sob[(x, sx)])
            return [n for n, _ in sorted(c.items(), key=lambda z: (-z[1], acaso(z[0]))) if bruto[n] > 1 or (iso not in SOBRENOME_ANTES and soh[n] > FAMOSOS)]
        if iso in FLEXAO:
            h, f = sobrenomes("M"), sobrenomes("F")
            f = [n for n in f if n not in h or iso in ("AZ", "KZ", "UZ", "KG", "TJ", "TM", "PL", "UA", "BY")]
            for n in h:
                for r_, para, onde in REGRAS:
                    if iso in onde.split() and re.search(r_, n):
                        y = re.sub(r_, para, n)
                        if y not in f:
                            f.append(y)
                        break
            f = [n for n in f if not any(iso in onde.split() and re.search(r_, n) for r_, _, onde in REGRAS)]
            h = [n for n in h if n not in f]
            d["SF"] = "|".join(f[:200])
            d["S"] = "|".join(h[:200])
        else:
            d["S"] = "|".join(sobrenomes("MF")[:260])
        if iso in SOBRENOME_ANTES:
            d["antes"] = 1
        if min(len(d["M"][0]), len(d["F"][0]), len(d["S"])) > 60:
            fora[iso] = d
    for iso, d in A_MAO.items():
        fora[iso] = {"M": [d["M"]] * 5, "F": [d["F"]] * 5, "S": d["S"], "antes": d.get("antes", 0)}
    # Quem ficou sem tabela usa a do vizinho mais povoado.
    alias = {}
    for g in VIZINHOS:
        com = [x for x in g.split() if x in fora]
        for x in g.split():
            if x not in fora and com:
                alias.setdefault(x, com[0])
    pais = [a for a in sys.argv[1:] if a in fora]
    if pais:
        r = random.Random(4)
        for iso in pais:
            d = fora[iso]
            print("==", iso, tot[iso], len(d["S"].split("|")), "sobrenomes")
            for f in (0, 2, 4):
                v = []
                for i in range(9):
                    pr, so = d["MF"[i % 2]][f].split("|"), (d.get("SF") if i % 2 and d.get("SF") else d["S"]).split("|")
                    a, b = pr[int(r.random() ** 1.5 * len(pr))], so[int(r.random() ** 1.5 * len(so))]
                    v.append(f"{b} {a}" if d.get("antes") and a[0] != "~" else f"{a.lstrip('~')} {b}")
                print("  ", ["<1915", "", "1940-64", "", "1985+"][f], ", ".join(v))
        return
    t = json.dumps({"cortes": CORTES, "alias": alias, "pais": fora}, ensure_ascii=False, separators=(",", ":"))
    (RAIZ / "data" / "mundo" / "nomes_gente.json").write_text(t, encoding="utf-8")
    print(f"{len(fora)} países com nomes próprios, {len(alias)} usam os do vizinho, {len(t.encode()) / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
