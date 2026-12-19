"""Cartel de lutas no UFC de cada atleta do Mundo real, luta a luta.

Execute na raiz do jogo com a pasta dos CSVs do UFCStats (mesma revisão de ufc_sample.py):

    python3 tools/lutas_ufc.py PASTA_DOS_CSVS

Grava data/world/lutas_ufc.json: identificador do UFCStats → lista, da mais antiga para a mais
nova, de [data AAAA-MM-DD, resultado V/D/E/SR, adversário, método KO/TKO/FIN/DEC/EMP/SR, detalhe,
round, tempo m:ss, evento, cinturão (0 nenhum, 1 cinturão, 2 interino, 3 BMF, 4 final de torneio: TUF ou
Road to UFC), identificador do adversário no elenco (vazio se ele não estiver), categoria da luta (M70...,
vazio no peso combinado ou aberto). A categoria e o tipo de cinturão separam, por exemplo, a disputa do
cinturão dos leves de Volkanovski (campeão dos penas) das defesas dele nos penas. O jogo usa essa lista no lugar das lutas reconstruídas
na liga (PastFights): antes, as lutas reais que não eram de cinturão viravam lutas inventadas em
circuitos regionais, algumas com data recente em eventos onde o atleta lutou há muitos anos.
"""
from collections import defaultdict
from datetime import datetime
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ufc_sample import ALIASES, HOMONYMS, norm, rows  # noqa: E402
from repertorio_real import SUBS, weapon  # noqa: E402

WORLD = Path("data/world")
ARMA = {"soco": "socos", "soco_corpo": "socos no corpo", "chute_alto": "chute alto", "chute_corpo": "chute no corpo",
	"chute_baixo": "chutes nas pernas", "joelhada": "joelhada", "joelhada_voadora": "joelhada voadora",
	"cotovelada": "cotoveladas", "chute_giratorio": "chute giratório", "backfist": "backfist giratório"}
SUB_PT = {"mata_leao": "mata-leão", "guilhotina": "guilhotina", "katagatame": "katagatame", "triangulo": "triângulo",
	"chave_braco": "chave de braço", "darce": "d'arce", "anaconda": "anaconda", "kimura": "kimura",
	"chave_calcanhar": "chave de calcanhar", "chave_joelho": "chave de joelho", "botinha": "botinha",
	"neck_crank": "chave de pescoço", "ezekiel": "ezequiel", "twister": "twister", "americana": "americana",
	"omoplata": "omoplata", "norte_sul": "estrangulamento norte-sul"}


def method_of(result, method, detail):
	method = method.strip()
	detail = detail.strip()
	if result == "E":
		return "EMP", "empate" + (" dividido" if "Split" in method else " majoritário" if "Majority" in method else "")
	if method == "Overturned" or result == "SR":
		return "SR", "sem resultado"
	if method.startswith("Decision"):
		kind = "dividida" if "Split" in method else "majoritária" if "Majority" in method else "unânime"
		return "DEC", "decisão " + kind
	if method == "Submission":
		key = next((k for t, k in SUBS if t.lower() in detail.lower()), "")
		return "FIN", "finalização (%s)" % SUB_PT.get(key, "outra")
	if "Doctor" in method:
		return "TKO", "interrupção médica"
	if method == "KO/TKO":
		arm, where = weapon(detail)
		text = ARMA.get(arm, "socos")
		if where == "chao":
			text += " no chão"
		return "TKO" if where == "chao" or "Punches" in detail else "KO", "nocaute (%s)" % text
	if method == "DQ":
		return "DQ", "desclassificação"
	if method == "Could Not Continue":
		return "TKO", "não pôde continuar"
	return "DEC", "decisão"


DIVS = {"Flyweight": "M57", "Bantamweight": "M61", "Featherweight": "M66", "Lightweight": "M70", "Welterweight": "M77",
	"Middleweight": "M84", "Light Heavyweight": "M93", "Heavyweight": "M120", "Women's Strawweight": "F52",
	"Women's Flyweight": "F57", "Women's Bantamweight": "F61", "Women's Featherweight": "F66"}
## O cinturão BMF não aparece no UFCStats: as lutas que valeram o título, pela data e pelo par.
BMF = {("2019-11-02", "Jorge Masvidal", "Nate Diaz"), ("2023-07-29", "Justin Gaethje", "Dustin Poirier"),
	("2024-04-13", "Max Holloway", "Justin Gaethje"), ("2025-07-19", "Max Holloway", "Dustin Poirier"),
	("2026-03-07", "Charles Oliveira", "Max Holloway")}


def division_of(weightclass):
	"""Categoria da luta pelo texto do UFCStats ("UFC Interim Lightweight Title Bout" -> M70)."""
	for name in sorted(DIVS, key=len, reverse=True):
		if name in weightclass:
			return DIVS[name]
	return ""


def title_kind(weightclass, day, names):
	if (day, names[0], names[1]) in BMF or (day, names[1], names[0]) in BMF:
		return 3
	if "Title" not in weightclass:
		return 0
	if "Tournament" in weightclass or "Ultimate Fighter" in weightclass or "Road" in weightclass:
		return 4
	if "Superfight" in weightclass:
		return 1
	return 2 if "Interim" in weightclass else 1


def main(folder):
	roster = json.loads((WORLD / "mundo_real.json").read_text(encoding="utf8"))
	tott = {r["URL"].split("/")[-1]: r for r in rows(folder, "fighter_tott")}
	# O cadastro de Juan Adrian Luna usa o nome civil. A súmula do galo
	# contra Davey Grant e a ficha do UFC usam Adrián Luna Martinetti.
	if "e3b30b573e7f0d19" in tott:
		tott["e3b30b573e7f0d19"]["FIGHTER"] = "Adrian Luna Martinetti"
	wanted = {}
	weights = {}
	for division in roster["categorias"].values():
		for a in division:
			uid = a.get("ufcstats")
			if not uid or uid not in tott:
				continue
			name = (a["nome"] + " " + a["sobrenome"]).strip()
			key = norm(tott[uid]["FIGHTER"])
			wanted[key] = uid
			if name in HOMONYMS:
				weights[key] = HOMONYMS[name][1]
	dates = {r["EVENT"].strip(): datetime.strptime(r["DATE"], "%B %d, %Y").date().isoformat()
		for r in rows(folder, "event_details") if r["DATE"]}
	dates.setdefault("UFC Fight Night: Lopes vs. Silva", dates.get("Noche UFC: Lopes vs. Silva", ""))
	dates.setdefault("UFC Fight Night: Grasso vs. Shevchenko 2", dates.get("Noche UFC: Grasso vs. Shevchenko 2", ""))
	out = defaultdict(list)
	for fight in rows(folder, "fight_results"):
		event = fight["EVENT"].strip()
		day = dates.get(event, "")
		names = [n.strip() for n in fight["BOUT"].split(" vs. ")]
		if not day or "UFC" not in event or len(names) != 2:
			continue
		outcome = fight["OUTCOME"].split("/")
		for i, name in enumerate(names):
			key = norm(name)
			if key not in wanted or len(outcome) != 2:
				continue
			if key in weights and weights[key] + " Bout" not in fight["WEIGHTCLASS"]:
				continue
			res = {"W": "V", "L": "D", "D": "E"}.get(outcome[i], "SR")
			method, detail = method_of(res, fight["METHOD"], fight["DETAILS"])
			title = title_kind(fight["WEIGHTCLASS"], day, names)
			opp = wanted.get(norm(names[1 - i]), "")
			out[wanted[key]].append([day, res, names[1 - i], method, detail, int(fight["ROUND"]), fight["TIME"], event, title, opp,
				division_of(fight["WEIGHTCLASS"])])
	# Homônimos (dois Bruno Silva, dois Jean Silva): só liga o adversário se a mesma luta está nos dois lados.
	names = {uid: norm(tott[uid]["FIGHTER"]) for uid in out}
	for uid, fights in out.items():
		for fight in fights:
			opp = fight[9]
			if opp and not any(x[0] == fight[0] and norm(x[2]) == names[uid] for x in out.get(opp, [])):
				fight[9] = ""
	lines = []
	for uid in sorted(out):
		fights = sorted(out[uid])
		lines.append(f'\t"{uid}": ' + json.dumps(fights, ensure_ascii=False))
	(WORLD / "lutas_ufc.json").write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf8")
	total = sum(len(v) for v in out.values())
	print(len(out), "atletas,", total, "lutas no UFC")


if __name__ == "__main__":
	main(Path(sys.argv[1]))
