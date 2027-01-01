"""Como cada atleta do Mundo real se porta dentro da luta e na carreira, pelos números do UFCStats round a round.

    python3 tools/conduta_real.py PASTA_DOS_CSVS [--write]

Lê os mesmos CSVs de `tools/ufc_sample.py` e junta a chave "k" em cada atleta de `data/world/repertorio_real.json`,
que o jogo guarda no lutador (`RealRep`) e lê por `Conduta`:

    n   lutas com placar round a round          q   quedas tentadas em 15 minutos
    f   finalizações tentadas em 15 minutos     c   parte do tempo no controle (0 a 1)
    i   volume do 1º round contra a média dele  d   volume do 3º round em diante contra a média dele
    vf  volume com um round de vantagem         va  volume com um round de desvantagem
    qf  quedas com um round de vantagem         qa  quedas com um round de desvantagem
    w   fecha a luta no round em que derruba    l   sai rápido de baixo (0 a 1, média 0,5)
    r   inversões em 15 minutos                 t   volta a tentar a queda no round em que errou uma
    g   dias entre uma luta e a outra           m   mudanças de peso por luta
    b   1 quando o UFC diz que ele troca de base

Amostra pequena puxa para a média do tipo dele. O peso da média (K) saiu da confiabilidade de cada hábito entre metades da
carreira de 718 atletas com oito lutas ou mais: quedas repetem quase sempre, o que muda com o placar quase nunca.
"""
from collections import Counter, defaultdict
from datetime import datetime
import json
from math import exp, log
from pathlib import Path
import sys

from ufc_sample import HOMONYMS, WORLD, norm, rows, time_s

REP = WORLD / "repertorio_real.json"
# Lutas da média somadas às dele.
K = {"q": 1.5, "f": 6.5, "c": 3.0, "i": 24.0, "d": 20.0, "vf": 40.0, "va": 40.0, "qf": 16.0, "qa": 18.0, "w": 17.0, "l": 6.0, "r": 12.0,
	"t": 10.0, "g": 8.5, "m": 8.0}


def edge(a, b):
	"""Quem levou o round, na conta do estudo: golpes, knockdowns, controle e quedas."""
	return (a["sig"] - b["sig"]) + 8 * (a["kd"] - b["kd"]) + (a["ctrl"] - b["ctrl"]) / 8 + 2 * (a["td"] - b["td"])


def read(row):
	c = Counter()
	c["sig"], c["sig_att"] = map(int, row["SIG.STR."].split(" of "))
	c["td"], c["td_att"] = map(int, row["TD"].split(" of "))
	c["kd"], c["sub"], c["rev"] = (int(float(row[k] or 0)) for k in ("KD", "SUB.ATT", "REV."))
	c["ctrl"] = time_s(row["CTRL"]) if ":" in row["CTRL"] else 0
	return c


def gather(folder, wanted):
	"""Uma conta por atleta: a soma de tudo, a dos primeiros rounds, a dos últimos e a de cada situação de placar."""
	day = {}
	for r in rows(folder, "event_details"):
		if r["DATE"]:
			day[r["EVENT"]] = datetime.strptime(r["DATE"], "%B %d, %Y").date()
	by_fight = defaultdict(lambda: defaultdict(dict))
	for row in rows(folder, "fight_stats"):
		if row["ROUND"].startswith("Round"):
			by_fight[row["EVENT"], row["BOUT"]][int(row["ROUND"].split()[1])][norm(row["FIGHTER"])] = row
	same = {norm(n): w for n, (_, w) in HOMONYMS.items()}
	out = defaultdict(Counter)
	nights = defaultdict(list)
	for fight in rows(folder, "fight_results"):
		names = [norm(n) for n in fight["BOUT"].split(" vs. ")]
		if len(names) != 2 or not wanted.intersection(names) or "5-" not in fight["TIME FORMAT"]:
			continue
		data = by_fight[fight["EVENT"], fight["BOUT"]]
		last = int(fight["ROUND"])
		if len(data) != last or any(set(x) != set(names) for x in data.values()):
			continue
		for i, name in enumerate(names):
			if name not in wanted or (name in same and same[name] + " Bout" not in fight["WEIGHTCLASS"]):
				continue
			c = out[name]
			c["n"] += 1
			if fight["EVENT"] in day:
				nights[name].append((day[fight["EVENT"]], fight["WEIGHTCLASS"].replace("UFC ", "").replace("Interim ", "").replace("Title ", "").replace(" Bout", "").strip()))
			lead = 0
			for rnd in range(1, last + 1):
				me, he = read(data[rnd][name]), read(data[rnd][names[1 - i]])
				s = 300 if rnd < last else time_s(fight["TIME"])
				for group in ["", "i:" if rnd == 1 else ("d:" if rnd >= 3 else "x:"), "vf:" if lead > 0 else ("va:" if lead < 0 else "x:")]:
					c[group + "s"] += s
					c[group + "sig"] += me["sig_att"]
					c[group + "td"] += me["td_att"]
				c["sub"] += me["sub"]
				c["rev"] += me["rev"]
				c["ctrl"] += me["ctrl"]
				c["held"] += he["ctrl"]
				c["taken"] += he["td"]
				if me["td_att"] > me["td"]:
					c["missed"] += 1
					c["again"] += me["td_att"] > 1
				if me["kd"] > 0:
					c["hurt"] += 1
					won = fight["OUTCOME"].split("/")[i] == "W" and "KO" in fight["METHOD"] and rnd == last
					c["closed"] += won
				won_round = edge(me, he)
				lead += 1 if won_round > 0 else (-1 if won_round < 0 else 0)
	for name, seen in nights.items():
		seen.sort()
		c = out[name]
		gaps = [(b[0] - a[0]).days for a, b in zip(seen, seen[1:]) if (b[0] - a[0]).days > 10]
		c["gaps"] = len(gaps)
		c["log_gap"] = sum(log(g) for g in gaps)
		c["moves"] = sum(a[1] != b[1] for a, b in zip(seen, seen[1:]) if "Catch" not in a[1] + b[1])
	return out


def rate(c, key, per, scale=1.0):
	return scale * c[key] / max(1, c[per])


def means(cs):
	"""A média de um grupo de atletas, na mesma régua de `habits`."""
	t = Counter()
	for c in cs:
		t.update(c)
	sig, td = rate(t, "sig", "s"), rate(t, "td", "s")
	return {"q": td * 900, "f": rate(t, "sub", "s", 900), "c": rate(t, "ctrl", "s"), "i": rate(t, "i:sig", "i:s") / sig,
		"d": rate(t, "d:sig", "d:s") / sig, "vf": rate(t, "vf:sig", "vf:s") / sig, "va": rate(t, "va:sig", "va:s") / sig,
		"qf": rate(t, "vf:td", "vf:s") / td, "qa": rate(t, "va:td", "va:s") / td, "w": rate(t, "closed", "hurt"),
		"l": rate(t, "held", "taken"), "r": rate(t, "rev", "s", 900), "t": rate(t, "again", "missed"),
		"g": exp(t["log_gap"] / max(1, t["gaps"])), "m": rate(t, "moves", "gaps"), "s": t["s"] / max(1, t["n"]), "v": sig * 60}


def habits(c, mean, everyone):
	"""Os hábitos dele, com a média do tipo valendo K lutas."""
	n = c["n"]
	w = {k: n / (n + v) for k, v in K.items()}
	sig, td = rate(c, "sig", "s"), rate(c, "td", "s")
	out = {"n": n}
	out["q"] = lerp(mean["q"], td * 900, w["q"])
	out["f"] = lerp(mean["f"], rate(c, "sub", "s", 900), w["f"])
	out["c"] = lerp(mean["c"], rate(c, "ctrl", "s"), w["c"])
	out["r"] = lerp(everyone["r"], rate(c, "rev", "s", 900), w["r"])
	for key, part in [("i", "i:"), ("d", "d:"), ("vf", "vf:"), ("va", "va:")]:
		enough = min(1.0, c[part + "s"] / 1200)
		out[key] = mean[key] * exp(w[key] * enough * log(max(0.3, min(3.0, rate(c, part + "sig", part + "s") / sig / mean[key]))) if sig and c[part + "s"] else 0.0)
	for key, part in [("qf", "vf:"), ("qa", "va:")]:
		enough = min(1.0, c[part + "s"] / 1800) * min(1.0, c["td"] / 8)
		mine = (rate(c, part + "td", part + "s") / td if td and c[part + "s"] else mean[key])
		out[key] = lerp(mean[key], min(3.0, mine), w[key] * enough)
	out["w"] = (c["closed"] + mean["w"] * K["w"]) / (c["hurt"] + K["w"])
	out["t"] = (c["again"] + mean["t"] * K["t"]) / (c["missed"] + K["t"])
	held = (c["held"] + everyone["l"] * K["l"]) / (c["taken"] + K["l"]) / everyone["l"]
	out["l"] = 1.0 / (1.0 + held ** 2)
	gap = (c["log_gap"] + log(everyone["g"]) * K["g"]) / (c["gaps"] + K["g"])
	out["g"] = exp(gap)
	out["m"] = (c["moves"] + everyone["m"] * K["m"]) / (c["gaps"] + K["m"])
	return out


def lerp(a, b, t):
	return a + (b - a) * t


DIGITS = {"q": 1, "f": 2, "c": 2, "g": 0, "m": 2, "n": 0, "r": 2}


def main(folder, write):
	rep = json.loads(REP.read_text(encoding="utf8"))
	tott = {r["URL"].split("/")[-1]: r for r in rows(folder, "fighter_tott")}
	ids = {norm(tott[i]["FIGHTER"]): i for i in rep if i in tott}
	data = {ids[k]: c for k, c in gather(folder, set(ids)).items() if c["s"] > 0}
	everyone = means(data.values())
	types = defaultdict(list)
	for uid, c in data.items():
		types[rep[uid].get("j") or "completo"].append(c)
	table = {k: means(v) for k, v in types.items()}
	for uid, c in data.items():
		k = habits(c, table[rep[uid].get("j") or "completo"], everyone)
		k = {key: (int(round(v)) if DIGITS.get(key, 2) == 0 else round(v, DIGITS.get(key, 2))) for key, v in k.items()}
		if tott[uid]["STANCE"] == "Switch":
			k["b"] = 1
		rep[uid]["k"] = k
	order = ["v", "q", "f", "c", "i", "d", "vf", "va", "qf", "qa", "w", "l", "r", "t", "g", "m"]
	print(len(data), "atletas")
	print("%-13s%5s" % ("tipo", "n") + "".join("%7s" % k for k in order))
	for name, m in [("todos", everyone), *sorted(table.items())]:
		print("%-13s%5d" % (name, len(types.get(name, data))) + "".join("%7.2f" % m[k] if k != "g" else "%7.0f" % m[k] for k in order))
	if write:
		lines = [f'\t"{uid}": ' + json.dumps(v, sort_keys=True, ensure_ascii=False) for uid, v in sorted(rep.items())]
		REP.write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf8")
	return rep


if __name__ == "__main__":
	main(Path(sys.argv[1]), "--write" in sys.argv)
