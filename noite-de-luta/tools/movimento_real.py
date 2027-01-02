"""Perfil de movimento dos atletas do Mundo real: como cada um se posta, anda, finge, entra e sai.

Execute na raiz do jogo:

    python3 tools/movimento_real.py [--write] [--mostra nome-do-atleta ...]

Três fontes, da mais forte para a mais fraca:

1. `tools/movimento_real.tsv`, a tabela escrita à mão de quem todo mundo reconhece. A coluna `visto` diz o que as
   análises publicadas confirmam (endereços em FONTES); o resto é leitura de luta, sem fonte para citar.
2. Os números do UFC de cada atleta (`data/world/perfis_ufc.json`) e a escola dele (`mundo_real.json`). Uma regressão
   aprende com os atletas da tabela o que aqueles números dizem sobre o movimento e estima os outros. Ela é julgada
   deixando um atleta de fora por vez; campo que os números não explicam fica na média de quem é da mesma escola.
3. Quem não tem luta medida no UFC não entra no arquivo: o jogo monta o movimento dele pela escola e pelo jeito de
   lutar (`scripts/systems/movimento.gd`).

Sai `data/world/movimento_real.json`: uma linha de números por atleta, em décimos, na ordem de `campos`.
O motor da luta não lê nada daqui. É só o que se vê na luta 3D.
"""
from collections import defaultdict
import json
import math
from pathlib import Path
import sys

WORLD = Path("data/world")
TABLE = Path(__file__).with_name("movimento_real.tsv")
OUT = WORLD / "movimento_real.json"

FONTES = {
	"EV1": "https://evolve-mma.com/blog/how-to-fight-like-alex-pereira-breaking-down-the-style-of-poatan/",
	"EV2": "https://evolve-mma.com/blog/breaking-down-conor-mcgregors-style-of-fighting/",
	"EV3": "https://evolve-mma.com/blog/breaking-down-jon-joness-style-of-fighting/",
	"EV4": "https://evolve-mma.com/blog/breaking-down-khabib-nurmagomedovs-style-of-fighting/",
	"ES": "https://www.essentiallysports.com/ufc-mma-news-why-does-alex-pereira-keep-his-hands-low",
	"ES2": "https://africa.espn.com/mma/story/_/id/46706704/ufc-321-secrets-tom-aspinall-heavyweight-fighting-approach",
	"SH1": "https://www.sherdog.com/news/articles/Scouting-Report-Sean-Strickland-190383/amp",
	"SH2": "https://www.sherdog.com/news/articles/Scouting-Report-Ilia-Topuria-190316/amp",
	"SH3": "https://www.sherdog.com/news/articles/Scouting-Report-Alex-Pereira-190600/amp",
	"SH4": "https://www.sherdog.com/news/articles/Scouting-Report-Islam-Makhachev-188257/amp",
	"FL1": "https://fightlibrary.substack.com/p/how-alex-pereira-conducts-his-offensive",
	"FL2": "https://fightlibrary.substack.com/p/sean-strickland-and-the-use-of-foundational",
	"FL3": "https://fightlibrary.substack.com/p/what-can-yadong-song-do-to-beat-petr",
	"FL4": "https://fightlibrary.substack.com/p/merab-dvalishvili-climbing-the-mountain",
	"FL5": "https://fightlibrary.substack.com/p/ufc-paris-aftermath-ciryl-ganes-perfect",
	"FL6": "https://fightlibrary.substack.com/p/how-reinier-de-ridder-stopped-robert",
	"FL7": "https://fightlibrary.substack.com/p/taekwondo-sanda-natalia-silva-defeats",
	"FL8": "https://fightlibrary.substack.com/p/the-contender-nobody-wants-movsar",
	"FL9": "https://fightlibrary.substack.com/p/khamzat-chimaev-film-study-how-borz",
	"FL10": "https://fightlibrary.substack.com/p/tatsuro-taira-is-very-good-at-fist",
	"FP1": "https://www.fightprimer.com/ilia-topuria-and-the-v-step-and-the-pivot-and-the-shoulder-roll",
	"FP2": "https://www.fightprimer.com/advanced-striking-20-alexander-volkanovski-inside-low-kick-footsie",
	"FP3": "https://www.fightprimer.com/a-new-look-for-jiri-prochazka",
	"FP4": "https://www.fightprimer.com/alexandre-pantoja-why-you-no-grapple-man",
	"FP5": "https://www.fightprimer.com/articles/2019/7/4/ktk",
	"FP6": "https://www.fightprimer.com/advanced-striking-20-dustin-poirier-and-his-sexy-ass-hair",
	"FP7": "https://www.fightprimer.com/the-unorthodox-kicking-game-of-shara-bullet",
	"FP8": "https://www.fightprimer.com/sandhagen-vs-moraes-post-fight-99",
	"FP9": "https://www.fightprimer.com/jean-silva-the-thoughtful-striking-of-a-madman",
	"MD1": "https://www.themmadraw.com/p/ufc-308-technical-preview-topuria",
	"MD2": "https://www.themmadraw.com/p/ufc-302-technical-preview-can-poirier",
	"MD3": "https://www.themmadraw.com/p/alexander-volkanovski-objects-in",
	"MD4": "https://www.themmadraw.com/p/ufc-301-technical-preview-steve-erceg",
	"MD5": "https://www.themmadraw.com/p/ufc-292-sean-omalley-better-than",
	"MD6": "https://www.themmadraw.com/p/making-sense-of-dricus-du-plessis",
	"MD7": "https://www.themmadraw.com/p/amanda-nunes-and-charles-oliveira",
	"UC1": "https://www.ufc.com/news/coach-conversation-ufc-317-topuria-vs-oliveira",
	"UC2": "https://www.ufc.com/news/coach-conversation-ufc-330-islam-makhachev-vs-ian-machado-garry",
	"UC3": "https://www.ufc.com/news/coach-conversation-ufc-333-alexander-volkanovski-vs-movsar-evloev",
	"UC4": "https://www.ufc.com/news/coach-conversation-ufc-333-petr-yan-vs-merab-dvalishvili-3",
	"UC5": "https://www.ufc.com/news/coach-conversation-polymarket-ufc-334-ciryl-gane-vs-josh-hokit",
	"UC6": "https://www.ufc.com/news/coach-conversation-ufc-327-prochazka-vs-ulberg",
	"UC7": "https://www.ufc.com/news/coach-conversation-cryptocom-ufc-331-joshua-van-vs-alexandre-pantoja-2",
	"UC8": "https://www.ufc.com/news/coach-conversation-justin-gaethje-vs-paddy-pimblett",
	"UC10": "https://www.ufc.com/news/coach-conversation-ufc-315-shevchenko-vs-fiorot",
	"BE1": "https://bloodyelbow.com/2025/10/05/what-alex-pereira-changed-to-knock-out-magomed-ankalaev-in-ufc-320-title-rematch/",
	"BE2": "https://bloodyelbow.com/2020/06/19/ufc-merab-dvalishvili-takedown-breakdown-overhand-punches-mma-wrestling-technique-analysis/",
	"BE3": "https://bloodyelbow.com/2020/05/09/ufc-249-tony-ferguson-vs-justin-gaethje-toe-to-toe-preview-complete-breakdown/",
	"BE4": "https://bloodyelbow.com/2021/05/15/ufc-262-charles-oliveira-michael-chandler-toe-to-toe-preview-complete-breakdown/",
	"BE5": "https://bloodyelbow.com/2019/04/12/ufc-236-max-holloway-dustin-poirier-footwork-aldo-ortega-fight-technique-gif/",
	"BE6": "https://bloodyelbow.com/2018/11/02/ufc-230-israel-adesanya-striking-technique-breakdown-derek-brunson-fight-overview-editorial-mma/",
	"BE7": "https://bloodyelbow.com/2019/06/07/valentina-shevchenko-begrudging-analysis-jessica-eye-ufc-238-mma-technique-gif/",
	"BE8": "https://bloodyelbow.com/2023/03/17/what-is-wrong-with-leon-edwards-kamaru-usman-ufc-286-fight-mma-technique-strategy-gameplan-style/",
	"BE9": "https://bloodyelbow.com/2019/12/14/ufc-245-kamaru-usman-versus-colby-covington-toe-to-toe-preview-complete-breakdown/",
	"BE10": "https://bloodyelbow.com/2014/09/26/ufc-178-dominick-cruz-mizugaki-mma-technique-footwork-judo-chop-bridge-builder-gif/",
	"BE11": "https://bloodyelbow.com/2021/04/28/namajunas-vs-zhang-aint-that-a-kick-in-the-head-mma-fight-technique/",
	"BE12": "https://bloodyelbow.com/2020/03/07/ufc-248-adesanya-vs-romero-zhang-weili-vs-joanna-jedrzejczyk-toe-to-toe-preview-complete-breakdown/",
	"BE13": "https://bloodyelbow.com/2021/03/27/ufc-260-stipe-miocic-francis-ngannou-2-toe-to-toe-preview-complete-breakdown-analysis/",
	"BE14": "https://bloodyelbow.com/2018/05/26/ufc-fight-night-liverpool-stephen-thompson-vs-darren-till-toe-to-toe-preview-a-complete-breakdown/",
}

# O tipo de passo em três medidas: pressa dos pés, quanto quica e tamanho da passada (1 = comum).
PASSO = {"p": (0.5, 0.2, 0.7), "d": (1.0, 0.8, 1.0), "q": (1.6, 1.8, 0.9), "e": (1.4, 1.2, 1.6)}
CABECA = {"r": "puxa", "s": "linha", "o": "rola"}
FINTAS = ["jab", "mao", "dir", "niv", "cab", "omb", "chu"]
ENTRA = ["jab", "dir", "ovr", "raj", "niv", "chu", "cli", "mao", "esp"]
SAI = ["reto", "ang", "fica", "agarra"]
ORDEM = [1.0, 0.75, 0.5, 0.4]
CAMPOS = ["mao_f", "longe_f", "mao_t", "perfil", "tronco", "base", "altura", "cadencia", "quica", "passada",
	"vai", "gira", "lado", "dist", "puxa", "linha", "rola", "finta", *["f_" + k for k in FINTAS],
	*["e_" + k for k in ENTRA], *["s_" + k for k in SAI], "troca", "fonte"]
FAIXA = {"vai": (-2, 2), "lado": (-1, 1), "dist": (-1, 1), "longe_f": (0, 2.4), "base": (0, 2), "altura": (0, 2), "troca": (0, 2),
	**{"f_" + k: (0, 1) for k in FINTAS}, **{"e_" + k: (0, 1) for k in ENTRA}, **{"s_" + k: (0, 1) for k in SAI}}
# Campos que nenhum número do UFC poderia dizer: para quem não está na tabela valem zero ou a média da escola.
MEDIA = {"lado"}


def table() -> dict:
	lines = [x for x in TABLE.read_text(encoding="utf-8").splitlines() if x and not x.startswith("#")]
	head = lines[0].split("\t")
	out = {}
	for line in lines[1:]:
		row = dict(zip(head, line.split("\t"), strict=True))
		v = {k: float(row[k]) for k in ["mao_f", "longe_f", "mao_t", "perfil", "tronco", "base", "altura", "vai", "gira", "lado", "dist", "troca"]}
		v["cadencia"], v["quica"], v["passada"] = PASSO[row["passo"]]
		for k in CABECA.values():
			v[k] = 0.0
		v[CABECA[row["cabeca"][-1]]] = float(row["cabeca"][:-1])
		amount, _, kinds = row["finta"].partition(":")
		v["finta"] = float(amount)
		for group, text, known in [("f_", kinds, FINTAS), ("e_", row["entra"], ENTRA), ("s_", row["sai"], SAI)]:
			for k in known:
				v[group + k] = 0.0
			for n, k in enumerate(x for x in text.split(",") if x):
				v[group + k] = ORDEM[n]
		sources = [] if row["fontes"] == "-" else row["fontes"].split(",")
		seen = [] if row["visto"] == "-" else row["visto"].split(",")
		assert all(s in head for s in seen), (row["atleta"], seen)
		v["fonte"] = 2.0
		out[row["atleta"]] = {"v": v, "mania": "" if row["mania"] == "-" else row["mania"], "fontes": sources, "visto": seen}
	return out


# --- O que os números do UFC dizem ------------------------------------------------------------------------------

GRUPOS = {"chute": {"kickboxing", "muay_thai", "dutch_kb", "karate", "taekwondo", "sanda", "savate", "kyokushin", "capoeira", "lethwei", "kenpo", "kudo"},
	"tradicional": {"karate", "taekwondo", "sanda", "kenpo", "savate", "capoeira"}, "thai": {"muay_thai", "lethwei"}, "boxe": {"boxe"},
	"luta": {"wrestling", "folkstyle", "greco", "sambo", "combat_sambo", "judo", "catch", "kurash"}, "chao": {"bjj", "nogi", "luta_livre"}}


def features(p: dict, world: dict) -> list:
	"""As pistas de um atleta. Amostra curta puxa para o meio do elenco."""
	minutes = p["segundos"] / 60.0
	landed, tried = p["golpes"]
	total = max(1, landed)
	out = {
		"tenta": tried / minutes, "sofre": p.get("sapm", 0.0), "acerto": landed / max(1, tried), "defesa": p.get("defesa", 50) / 100.0,
		"perna": p["alvo"][2] / total, "corpo": p["alvo"][1] / total, "clinch": p["posicao"][1] / total, "chao": p["posicao"][2] / total,
		"quedas": math.sqrt(p["quedas"][1] / minutes * 15.0), "controle": p.get("controle", 0) / max(1, p["segundos"]),
		"kd": math.sqrt(p.get("kd", 0) / minutes * 15.0), "sub": math.sqrt(p.get("sub", 0) / minutes * 15.0)}
	weight = minutes / (minutes + 20.0)
	body = {"alto": p.get("altura", 0) or 0, "braco": (p.get("envergadura", 0) or 0) - (p.get("altura", 0) or 0)}
	school = {world.get("estilo", ""), world.get("estilo2", "")} - {""}
	stance = str(p.get("base", ""))
	flat = {"peso": math.log(max(50.0, float(p.get("peso") or 70.0))), "idade": float(p.get("idade") or 30), "mulher": float(world.get("mulher", 0)),
		"canhoto": float(stance == "Southpaw"), "troca": float(stance == "Switch")}
	for k, names in GRUPOS.items():
		flat["g_" + k] = len(school & names) / max(1, len(school))
	return out, weight, body, flat


def matrix(people: dict, world: dict) -> tuple:
	raw = {}
	for slug, p in people.items():
		if p.get("golpes") and p.get("segundos", 0) > 0 and p.get("alvo") and p.get("posicao") and p.get("quedas"):
			raw[slug] = features(p, world.get(slug, {}))
	names = list(next(iter(raw.values()))[0])
	# Altura em relação à categoria.
	by = defaultdict(list)
	for slug, r in raw.items():
		if r[2]["alto"]:
			by[world.get(slug, {}).get("div", "")].append(r[2]["alto"])
	mean_h = {k: sum(v) / len(v) for k, v in by.items()}
	middle = {k: sum(r[0][k] for r in raw.values()) / len(raw) for k in names}
	rows = {}
	for slug, (stats, w, body, flat) in raw.items():
		tall = body["alto"] - mean_h.get(world.get(slug, {}).get("div", ""), body["alto"]) if body["alto"] else 0.0
		rows[slug] = [middle[k] + (stats[k] - middle[k]) * w for k in names] + [tall, body["braco"] if body["alto"] else 0.0] + list(flat.values())
	labels = names + ["alto", "braco"] + list(next(iter(raw.values()))[3])
	n = len(labels)
	mu = [sum(r[i] for r in rows.values()) / len(rows) for i in range(n)]
	sd = [max(1e-6, math.sqrt(sum((r[i] - mu[i]) ** 2 for r in rows.values()) / len(rows))) for i in range(n)]
	return labels, {s: [1.0] + [(r[i] - mu[i]) / sd[i] for i in range(n)] for s, r in rows.items()}


def solve(a: list, b: list) -> list:
	"""Gauss com pivô: o arquivo roda só com a biblioteca padrão."""
	n = len(a)
	m = [row[:] + b[i][:] for i, row in enumerate(a)]
	for c in range(n):
		pivot = max(range(c, n), key=lambda r: abs(m[r][c]))
		m[c], m[pivot] = m[pivot], m[c]
		d = m[c][c]
		m[c] = [x / d for x in m[c]]
		for r in range(n):
			if r != c and m[r][c]:
				k = m[r][c]
				m[r] = [x - k * y for x, y in zip(m[r], m[c])]
	return [row[n:] for row in m]


def ridge(x: list, y: list, punish: float) -> tuple:
	"""Coeficientes e a matriz inversa regularizada, para tirar um atleta por vez sem refazer a conta."""
	n = len(x[0])
	gram = [[sum(r[i] * r[j] for r in x) + (punish if i == j and i > 0 else 0.0) for j in range(n)] for i in range(n)]
	eye = [[1.0 if i == j else 0.0 for j in range(n)] for i in range(n)]
	inverse = solve(gram, eye)
	xy = [sum(r[i] * t for r, t in zip(x, y)) for i in range(n)]
	return [sum(inverse[i][j] * xy[j] for j in range(n)) for i in range(n)], inverse


def judge(x: list, y: list, punish: float) -> tuple:
	"""R² com um atleta de fora por vez."""
	beta, inverse = ridge(x, y, punish)
	mean = sum(y) / len(y)
	miss = spread = 0.0
	for r, t in zip(x, y):
		lever = sum(r[i] * sum(inverse[i][j] * r[j] for j in range(len(r))) for i in range(len(r)))
		left = (t - sum(a * b for a, b in zip(beta, r))) / max(0.05, 1.0 - lever)
		miss += left * left
		spread += (t - mean) ** 2
	return 1.0 - miss / max(1e-9, spread), beta


def clip(field: str, value: float) -> float:
	low, high = FAIXA.get(field, (0, 3))
	return min(high, max(low, value))


def build(quiet: bool = False) -> tuple:
	known = table()
	people = json.loads((WORLD / "perfis_ufc.json").read_text(encoding="utf-8"))["atletas"]
	by_id = {}
	for div, rows in json.loads((WORLD / "mundo_real.json").read_text(encoding="utf-8"))["categorias"].items():
		for r in rows:
			if r.get("ufcstats"):
				by_id[r["ufcstats"]] = {"estilo": r.get("estilo", ""), "estilo2": r.get("estilo2", ""), "div": div, "mulher": div.startswith("F")}
	world = {slug: by_id.get(p.get("ufcstats"), {}) for slug, p in people.items()}
	labels, x = matrix(people, world)
	learn = [s for s in known if s in x]
	rest = [s for s in x if s not in known]
	rows = {s: {"v": dict(known[s]["v"])} for s in known}
	for s in rest:
		rows[s] = {"v": {"fonte": 1.0}}
	report = {}
	for field in CAMPOS[:-1]:
		y = [known[s]["v"][field] for s in learn]
		best = (-9.0, None, 0.0)
		for punish in (8.0, 20.0, 50.0, 120.0, 300.0):
			r2, beta = judge([x[s] for s in learn], y, punish)
			if r2 > best[0]:
				best = (r2, beta, punish)
		mean = sum(y) / len(y)
		report[field] = (best[0], best[2], mean, sorted(zip(labels, best[1][1:]), key=lambda t: -abs(t[1]))[:4])
		for s in rest:
			guess = sum(a * b for a, b in zip(best[1], x[s])) if best[0] > 0.02 and field not in MEDIA else mean
			rows[s]["v"][field] = clip(field, 0.0 if field in MEDIA else guess)
	if not quiet:
		print("campo         R2 fora   castigo  média   pistas mais fortes")
		for field, (r2, punish, mean, top) in report.items():
			print("%-12s %6.2f   %5.0f   %5.2f   %s" % (field, r2, punish, mean, "  ".join("%s %+.2f" % t for t in top)))
	return known, rows, report, world


def packed(row: dict) -> list:
	return [round(10 * clip(k, row[k]) if k != "fonte" else row[k]) for k in CAMPOS]


def main() -> None:
	known, rows, report, world = build()
	names = [a for a in sys.argv[1:] if not a.startswith("--")]
	for n in names:
		print(n, {k: round(v, 2) for k, v in rows[n]["v"].items()})
	cited = [s for s in known if known[s]["fontes"]]
	print("na tabela %d | com análise publicada %d (%d campos confirmados) | pelos números %d" % (
		len(known), len(cited), sum(len(known[s]["visto"]) for s in cited), len(rows) - len(known)))
	missing = sorted({f for s in known for f in known[s]["fontes"]} - set(FONTES))
	assert not missing, missing
	if "--write" in sys.argv:
		doc = {"_doc": "Gerado por tools/movimento_real.py. Como cada atleta se posta e anda, em décimos, na ordem de campos.",
			"campos": CAMPOS, "manias": {s: known[s]["mania"] for s in sorted(known) if known[s]["mania"]}, "atletas": {s: packed(rows[s]["v"]) for s in sorted(rows)}}
		text = json.dumps({k: v for k, v in doc.items() if k != "atletas"}, ensure_ascii=False, indent="\t")[:-2]
		lines = ",\n".join('\t\t"%s": %s' % (s, json.dumps(v, separators=(",", ":"))) for s, v in doc["atletas"].items())
		OUT.write_text(text + ',\n\t"atletas": {\n' + lines + "\n\t}\n}\n", encoding="utf-8")
		print("escrito", OUT, OUT.stat().st_size)


if __name__ == "__main__":
	main()
