"""Repertório individual dos atletas do Mundo real.

Execute na raiz do jogo com a pasta dos CSVs do UFCStats (mesma revisão de ufc_sample.py):

    python3 tools/repertorio_real.py PASTA_DOS_CSVS [--write]

Lê as lutas do UFC de cada atleta do elenco (data/world/mundo_real.json, campo `ufcstats`) e
resume onde ele golpeia (cabeça, corpo, perna), de onde (distância, clinch, chão), em que ritmo,
quanto derruba, controla e finaliza, e com que arma encerrou as lutas que venceu. Daí sai o
`data/world/repertorio_real.json`, que o jogo aplica na criação do Mundo real (`RealRep`):

- `t`: marcas a mais no repertório (as mesmas de styles.json › traits e Archetype.MARKS).
- `g`: multiplicadores por golpe de escola (jab, gancho, chute_alto...).
- `s`: pesos a mais nas finalizações (mata_leao, guilhotina...).
- `j`: estilo de jogo (Archetype.IDS) quando os números apontam um com clareza.
- `mv`: [cadência, quique, pressão, pêndulo] para a luta 2D.
- `sig`: golpe da casa quando a ficha ou os números o identificam.
- `z`, `p`, `r`: partes de cabeça/corpo/perna, distância/clinch/chão e golpes tentados por minuto.

Com `--write`, o elenco recebe também o que faltava: `perfil` (pontos fortes e fracos pelos
números), `estilo` no lugar do "mma" genérico quando a amostra é clara, e `golpes` das fichas
escritas à mão (GOLPES abaixo). O que já estava escrito no elenco não é trocado.
Os números são de simulação: interpretam a amostra do UFC e não descrevem a formação real.
"""
from collections import Counter, defaultdict
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ufc_sample import rows, norm, time_s  # noqa: E402

WORLD = Path("data/world")

# Golpes marcantes conhecidos de cada atleta (chaves de escola do motor; o primeiro vira o golpe
# da casa). Interpretação para o jogo a partir de lutas públicas, não uma estatística.
GOLPES = {
	"Alex Pereira": ["gancho", "chute_baixo", "joelhada"],
	"Ciryl Gane": ["chute_corpo", "jab", "chute_frontal"],
	"Tom Aspinall": ["direto", "gancho", "jab"],
	"Alexander Volkov": ["chute_frontal", "direto", "chute_corpo"],
	"Sergei Pavlovich": ["overhand", "gancho", "direto"],
	"Curtis Blaydes": ["cotovelada", "direto", "jab"],
	"Jailton Almeida": ["direto", "jab"],
	"Derrick Lewis": ["uppercut", "overhand", "gancho"],
	"Magomed Ankalaev": ["chute_corpo", "direto", "chute_alto"],
	"Jiří Procházka": ["gancho", "cotovelada_giratoria", "joelhada_voadora"],
	"Khalil Rountree Jr.": ["chute_baixo", "gancho", "chute_corpo"],
	"Aleksandar Rakić": ["chute_alto", "chute_baixo", "direto"],
	"Jamahal Hill": ["direto", "jab", "gancho"],
	"Jan Błachowicz": ["gancho", "chute_corpo", "direto"],
	"Dominick Reyes": ["gancho", "chute_alto", "direto"],
	"Paulo Costa": ["chute_corpo", "gancho", "uppercut"],
	"Carlos Ulberg": ["direto", "gancho", "chute_corpo"],
	"Volkan Oezdemir": ["gancho", "direto", "chute_baixo"],
	"Sean Strickland": ["jab", "direto", "chute_frontal"],
	"Khamzat Chimaev": ["direto", "gancho", "joelhada"],
	"Dricus du Plessis": ["overhand", "gancho", "chute_corpo"],
	"Nassourdine Imavov": ["jab", "direto", "chute_corpo"],
	"Israel Adesanya": ["chute_baixo", "chute_frontal", "gancho"],
	"Robert Whittaker": ["direto", "chute_alto", "gancho"],
	"Caio Borralho": ["chute_baixo", "direto", "chute_corpo"],
	"Gregory Rodrigues": ["gancho", "direto", "joelhada"],
	"Anthony Hernandez": ["direto", "gancho"],
	"Marvin Vettori": ["direto", "jab", "chute_corpo"],
	"Jared Cannonier": ["chute_baixo", "direto", "gancho"],
	"Islam Makhachev": ["chute_corpo", "direto", "chute_alto"],
	"Leon Edwards": ["chute_alto", "jab", "cotovelada"],
	"Kamaru Usman": ["jab", "direto", "joelhada"],
	"Belal Muhammad": ["jab", "direto", "chute_baixo"],
	"Jack Della Maddalena": ["direto", "gancho", "uppercut"],
	"Ian Machado Garry": ["chute_corpo", "jab", "direto"],
	"Carlos Prates": ["joelhada", "gancho", "cotovelada"],
	"Shavkat Rakhmonov": ["chute_alto", "chute_corpo", "direto"],
	"Joaquin Buckley": ["gancho", "direto", "chute_giratorio"],
	"Gilbert Burns": ["overhand", "gancho", "direto"],
	"Colby Covington": ["jab", "direto"],
	"Stephen Thompson": ["chute_lateral", "chute_alto", "chute_giratorio"],
	"Michael Morales": ["direto", "gancho", "chute_corpo"],
	"Justin Gaethje": ["chute_baixo", "gancho", "uppercut"],
	"Ilia Topuria": ["gancho", "uppercut", "direto"],
	"Arman Tsarukyan": ["chute_corpo", "direto", "joelhada"],
	"Charles Oliveira": ["joelhada", "gancho", "chute_corpo"],
	"Max Holloway": ["jab", "direto", "gancho"],
	"Paddy Pimblett": ["gancho", "uppercut", "joelhada"],
	"Benoît Saint Denis": ["chute_corpo", "gancho", "cotovelada"],
	"Rafael Fiziev": ["chute_baixo", "chute_corpo", "chute_giratorio"],
	"Mateusz Gamrot": ["direto", "chute_corpo"],
	"Dan Hooker": ["joelhada", "chute_baixo", "gancho"],
	"Michael Chandler": ["overhand", "gancho", "direto"],
	"Beneil Dariush": ["gancho", "chute_corpo", "direto"],
	"Renato Moicano": ["jab", "direto", "chute_baixo"],
	"Maurício Ruffy": ["chute_alto", "direto", "chute_pergunta"],
	"Alexander Volkanovski": ["chute_panturrilha", "jab", "direto"],
	"Movsar Evloev": ["direto", "jab"],
	"Diego Lopes": ["chute_giratorio", "gancho", "direto"],
	"Aljamain Sterling": ["chute_corpo", "chute_baixo", "joelhada"],
	"Yair Rodríguez": ["chute_alto", "chute_giratorio", "cotovelada_giratoria"],
	"Brian Ortega": ["direto", "cotovelada"],
	"Arnold Allen": ["direto", "gancho", "chute_corpo"],
	"Josh Emmett": ["overhand", "gancho", "direto"],
	"Jean Silva": ["gancho", "uppercut", "joelhada"],
	"Lerone Murphy": ["chute_corpo", "direto", "joelhada"],
	"Merab Dvalishvili": ["direto", "jab", "chute_baixo"],
	"Petr Yan": ["direto", "jab", "chute_corpo"],
	"Sean O'Malley": ["direto", "chute_alto", "chute_frontal_rosto"],
	"Umar Nurmagomedov": ["chute_corpo", "chute_alto", "direto"],
	"Cory Sandhagen": ["chute_giratorio", "joelhada_voadora", "jab"],
	"Song Yadong": ["direto", "gancho", "chute_baixo"],
	"Marlon Vera": ["chute_frontal_rosto", "cotovelada", "chute_corpo"],
	"Deiveson Figueiredo": ["gancho", "joelhada", "direto"],
	"Alexandre Pantoja": ["direto", "gancho", "chute_corpo"],
	"Brandon Royval": ["joelhada_voadora", "direto", "chute_corpo"],
	"Brandon Moreno": ["jab", "direto", "chute_corpo"],
	"Kai Kara-France": ["gancho", "direto", "chute_baixo"],
	"Manel Kape": ["gancho", "direto", "chute_corpo"],
	"Joshua Van": ["direto", "gancho", "jab"],
	"Tatsuro Taira": ["direto", "jab"],
	"Kyoji Horiguchi": ["direto", "chute_baixo", "superman"],
	"Amir Albazi": ["direto", "jab"],
	"Valentina Shevchenko": ["chute_giratorio", "direto", "chute_corpo"],
	"Alexa Grasso": ["direto", "jab", "gancho"],
	"Natália Silva": ["chute_corpo", "direto", "gancho"],
	"Manon Fiorot": ["jab", "direto", "chute_corpo"],
	"Rose Namajunas": ["chute_alto", "jab", "direto"],
	"Weili Zhang": ["direto", "cotovelada_giratoria", "chute_corpo"],
	"Mackenzie Dern": ["direto", "jab"],
	"Tatiana Suarez": ["direto", "joelhada"],
	"Jéssica Andrade": ["gancho", "chute_corpo", "overhand"],
	"Xiaonan Yan": ["jab", "direto", "chute_corpo"],
	"Amanda Nunes": ["direto", "gancho", "chute_alto"],
	"Kayla Harrison": ["cotovelada", "direto", "joelhada"],
	"Julianna Peña": ["direto", "gancho"],
	"Raquel Pennington": ["jab", "direto", "joelhada"],
	"Holly Holm": ["chute_alto", "direto", "chute_corpo"],
	"Dakota Ditcheva": ["joelhada", "chute_corpo", "gancho"],
	"Johnny Eblen": ["direto", "jab"],
	"Jesus Pinedo": ["direto", "gancho"],
}

# Atletas sem amostra do UFC (a maioria da PFL): pontos fortes e golpes escritos à mão, pelas
# lutas públicas. Estimativas de jogo, aplicadas só onde o elenco ainda não tem `perfil`/`golpes`.
SEM_AMOSTRA = {
	"Vadim Nemkov": ("chutes+ queda+ por_cima+ cardio+", ["chute_corpo", "chute_alto", "direto"]),
	"Usman Nurmagomedov": ("maos+ chutes+ queda+ def_queda+", ["chute_corpo", "direto", "joelhada"]),
	"AJ McKee": ("finalizacao++ velocidade+ maos+", ["direto", "chute_alto", "joelhada_voadora"]),
	"Corey Anderson": ("queda+ cardio+ por_cima+ potencia-", ["jab", "direto", "chute_corpo"]),
	"Johnny Eblen": ("queda+ def_queda+ por_cima+ cardio+", ["direto", "jab"]),
	"Dakota Ditcheva": ("clinch++ chutes+ potencia+", ["joelhada", "chute_corpo", "gancho"]),
	"Liz Carmouche": ("queda+ por_cima+ coracao+", ["direto", "cotovelada"]),
	"Taila Santos": ("queda+ clinch+ maos+", ["direto", "joelhada"]),
	"Sergio Pettis": ("velocidade+ defesa+ maos+ potencia-", ["direto", "chute_corpo", "backfist"]),
	"Alexandr Romanov": ("forca++ queda+ por_cima+ cardio-", ["direto", "gancho"]),
	"Denis Goltsov": ("potencia+ queda+ forca+", ["gancho", "direto"]),
	"Abdoul Abdouraguimov": ("finalizacao++ por_cima+ def_queda+", ["jab", "direto"]),
	"Timur Khizriev": ("queda++ por_cima+ cardio+", ["direto", "jab"]),
	"Gadzhi Rabadanov": ("queda+ por_cima+ cardio+", ["direto", "chute_baixo"]),
	"Fabian Edwards": ("maos+ potencia+ defesa+", ["direto", "gancho", "joelhada"]),
	"Impa Kasanganay": ("maos+ velocidade+ queda+", ["direto", "gancho"]),
	"Bryan Battle": ("maos+ forca+ potencia+", ["gancho", "direto", "chute_baixo"]),
	"Natan Schulte": ("queda+ por_cima+ cardio+ potencia-", ["jab", "direto"]),
	"Shamil Musaev": ("potencia+ maos+ queda+", ["gancho", "direto"]),
	"Magomed Umalatov": ("queda+ potencia+", ["direto", "gancho"]),
	"Paul Hughes": ("maos+ queda+ cardio+", ["direto", "jab", "chute_corpo"]),
	"Jesus Pinedo": ("maos+ potencia+ chutes+", ["direto", "gancho"]),
	"Adam Borics": ("chutes+ velocidade+ maos+", ["joelhada_voadora", "chute_alto", "direto"]),
	"Denise Kielholtz": ("chutes+ potencia+ queda-", ["chute_alto", "direto", "chute_corpo"]),
	"Taylor Lapilus": ("maos+ defesa+ movimentacao+", ["jab", "direto", "chute_baixo"]),
	"Thad Jean": ("potencia+ maos+", ["gancho", "direto"]),
	"Oleg Popov": ("potencia+ forca+", ["gancho", "overhand"]),
	"Josh Silveira": ("queda+ por_cima+", ["direto", "chute_baixo"]),
	"Dalton Rosta": ("queda+ por_cima+ forca+", ["direto", "cotovelada"]),
	"Tyrell Fortune": ("", ["direto", "gancho"]),
}

SUBS = [("Rear Naked", "mata_leao"), ("Guillotine", "guilhotina"), ("Arm Triangle", "katagatame"),
	("Triangle", "triangulo"), ("Armbar", "chave_braco"), ("D'Arce", "darce"), ("Anaconda", "anaconda"),
	("Kimura", "kimura"), ("Heel Hook", "chave_calcanhar"), ("Kneebar", "chave_joelho"), ("Ankle", "botinha"),
	("Neck Crank", "neck_crank"), ("Ezekiel", "ezekiel"), ("Twister", "twister"), ("Americana", "americana"),
	("Omoplata", "omoplata"), ("North-South", "norte_sul"), ("Peruvian", "darce"), ("Von Flue", "katagatame")]

SCHOOLS = ["jab", "direto", "gancho", "uppercut", "overhand", "chute_baixo", "chute_corpo", "chute_alto",
	"chute_frontal", "joelhada", "cotovelada", "chute_panturrilha", "chute_giratorio", "chute_rodado",
	"backfist", "superman", "joelhada_voadora", "chute_lateral", "chute_machado", "cotovelada_giratoria",
	"chute_pergunta", "chute_frontal_rosto", "chute_interno", "gancho_tras"]


def weapon(detail):
	"""Arma de um nocaute a partir do texto do UFCStats ("Kick to Head At Distance")."""
	d = detail.lower()
	if "spinning back fist" in d:
		return "backfist", "dist"
	if "wheel" in d or "spinning" in d and "kick" in d:
		return "chute_giratorio", "dist"
	if "flying knee" in d:
		return "joelhada_voadora", "dist"
	where = "chao" if any(w in d for w in ("ground", "mount", "guard", "back control", "side control", "crucifix", "slam")) \
		else "clinch" if "clinch" in d else "dist"
	if "elbow" in d:
		return "cotovelada", where
	if "knee" in d:
		return "joelhada", where
	if "kick" in d:
		if "head" in d:
			return "chute_alto", where
		if "body" in d:
			return "chute_corpo", where
		if "leg" in d:
			return "chute_baixo", where
	if "punch" in d:
		return ("soco_corpo" if "body" in d else "soco"), where
	return "", where


def sub_of(detail):
	for text, key in SUBS:
		if text.lower() in detail.lower():
			return key
	return ""


def gather(folder, wanted):
	"""Soma, por atleta, todos os rounds das lutas do UFC com estatística completa."""
	rounds = defaultdict(list)
	for row in rows(folder, "fight_stats"):
		rounds[row["EVENT"], row["BOUT"]].append(row)
	out = defaultdict(Counter)
	for fight in rows(folder, "fight_results"):
		event, bout = fight["EVENT"], fight["BOUT"]
		names = [norm(n) for n in bout.split(" vs. ")]
		if "UFC" not in event or len(names) != 2 or not wanted.intersection(names):
			continue
		if "5-" not in fight["TIME FORMAT"]:
			continue
		last = int(fight["ROUND"])
		duration = 300 * (last - 1) + time_s(fight["TIME"])
		data = rounds[event, bout]
		if not duration or len(data) != last * 2:
			continue
		stats = defaultdict(Counter)
		for row in data:
			c = stats[norm(row["FIGHTER"])]
			for field, key in [("SIG.STR.", "sig"), ("TD", "td"), ("HEAD", "head"), ("BODY", "body"), ("LEG", "leg"),
					("DISTANCE", "dist"), ("CLINCH", "clinch"), ("GROUND", "ground")]:
				made, thrown = map(int, row[field].split(" of "))
				c[key] += made
				c[key + "_att"] += thrown
			c["kd"] += int(float(row["KD"]))
			c["sub"] += int(float(row["SUB.ATT"]))
			c["rev"] += int(float(row["REV."]))
			c["ctrl"] += time_s(row["CTRL"]) if ":" in row["CTRL"] else 0
		if set(stats) != set(names):
			continue
		for i, name in enumerate(names):
			if name not in wanted:
				continue
			other = stats[names[1 - i]]
			c = out[name]
			c.update(stats[name])
			c.update({"n": 1, "s": duration})
			for k in ("td", "td_att", "sig", "sig_att", "kd", "ctrl", "head", "leg_att"):
				c["opp_" + k] += other[k]
			outcome = fight["OUTCOME"].split("/")[i]
			method, detail = fight["METHOD"], fight["DETAILS"]
			if outcome == "L" and (method.startswith("KO") or method.startswith("TKO")):
				c["ko_l"] += 1
			if outcome != "W":
				continue
			# Coração: vence tarde, vence depois de ir ao chão, vence em cinco rounds.
			if last >= 3 or method.startswith("Decision"):
				c["late_w"] += 1
			if other["kd"] > 0:
				c["kd_back"] += 1
			if "5 Rnd" in fight["TIME FORMAT"] and last >= 4:
				c["w5"] += 1
			if method.startswith("KO") or method.startswith("TKO"):
				arm, where = weapon(detail)
				c["ko"] += 1
				if arm:
					c["ko:" + arm] += 1
				c["ko@" + where] += 1
			elif method == "Submission":
				key = sub_of(detail)
				c["fin"] += 1
				if key:
					c["fin:" + key] += 1
	return out


def pct_table(values):
	ordered = sorted(values)
	n = len(ordered)

	def pct(v):
		lo = sum(1 for x in ordered if x < v)
		eq = sum(1 for x in ordered if x == v)
		return (lo + 0.5 * eq) / n
	return pct


def shrink(made, tries, prior, weight):
	return (made + prior * weight) / (tries + weight)


def metrics(c):
	"""Taxas moderadas: pouca amostra puxa para a média do UFC."""
	mins = c["s"] / 60.0
	units = c["s"] / 900.0
	att = c["sig_att"]
	m = {}
	m["n"] = c["n"]
	m["ritmo"] = shrink(att, mins, 7.6, 20.0)
	m["head"] = shrink(c["head_att"], att, 0.70, 120.0)
	m["body"] = shrink(c["body_att"], att, 0.15, 120.0)
	m["leg"] = shrink(c["leg_att"], att, 0.15, 120.0)
	m["dist"] = shrink(c["dist_att"], att, 0.80, 120.0)
	m["clinch"] = shrink(c["clinch_att"], att, 0.09, 120.0)
	m["ground"] = shrink(c["ground_att"], att, 0.11, 120.0)
	m["prec"] = shrink(c["sig"], att, 0.46, 150.0)
	m["defesa"] = 1.0 - shrink(c["opp_sig"], c["opp_sig_att"], 0.46, 150.0)
	m["sofre"] = shrink(c["opp_sig"], mins, 3.6, 20.0)
	m["saldo"] = shrink(c["sig"] - c["opp_sig"], mins, 0.0, 25.0)
	m["kd"] = shrink(c["kd"], units, 0.30, 4.0)
	m["td"] = shrink(c["td_att"], units, 2.4, 4.0)
	m["td_prec"] = shrink(c["td"], c["td_att"], 0.37, 12.0)
	m["td_def"] = 1.0 - shrink(c["opp_td"], c["opp_td_att"], 0.33, 12.0)
	m["sub"] = shrink(c["sub"], units, 0.5, 4.0)
	m["ctrl"] = shrink(c["ctrl"], c["s"], 0.17, 1800.0)
	m["ctrl_sofre"] = shrink(c["opp_ctrl"], c["s"], 0.17, 1800.0)
	m["rev"] = shrink(c["rev"], units, 0.1, 4.0)
	m["coracao"] = shrink(c["late_w"] + 1.5 * c["kd_back"] + 0.5 * c["w5"], c["n"], 0.35, 5.0)
	m["queixo"] = -(3.0 * shrink(c["ko_l"], c["n"], 0.12, 6.0) + shrink(c["opp_kd"], units, 0.3, 4.0))
	return m


def clamp(v, lo, hi):
	return max(lo, min(hi, v))


def derive(c, m, P):
	"""O que o jogo lê. P[campo](valor) devolve o percentil no elenco."""
	p = {k: P[k](m[k]) for k in P}
	t = {}

	def mark(key, value):
		if value >= 0.08:
			t[key] = round(clamp(value, 0.0, 1.0), 2)
	mark("volume", (p["ritmo"] - 0.6) * 2.2)
	mark("power", (p["kd"] - 0.6) * 1.8 + 0.04 * min(c["ko"], 6))
	mark("counter", (p["defesa"] - 0.5) * 1.2 + (0.5 - p["ritmo"]) * 1.0 + (p["saldo"] - 0.5) * 0.6 - 0.2)
	mark("head_movement", (p["defesa"] - 0.6) * 2.0)
	mark("low_kicks", (p["leg"] - 0.6) * 2.2)
	mark("body", (p["body"] - 0.6) * 2.2)
	mark("cage", (p["clinch"] - 0.65) * 2.4 + (p["ctrl"] - 0.6) * 0.5)
	mark("dirty", (p["clinch"] - 0.7) * 2.0 + 0.1 * c["ko@clinch"])
	mark("plum", 0.12 * (c["ko:joelhada"] + c["ko:joelhada_voadora"]) + (p["clinch"] - 0.75) * 1.5)
	mark("elbows", 0.15 * c["ko:cotovelada"] + (p["ground"] - 0.8) * 1.2)
	mark("chain", (p["td"] - 0.6) * 1.8 + (p["td_prec"] - 0.5) * 0.6)
	mark("ride", (p["ctrl"] - 0.6) * 2.2)
	mark("gnp", (p["ground"] - 0.6) * 1.8 + 0.12 * c["ko@chao"])
	mark("sprawl", (p["td_def"] - 0.6) * 2.0 + (0.5 - p["td"]) * 0.8)
	mark("scramble", (p["rev"] - 0.65) * 2.0 + (0.5 - p["ctrl_sofre"]) * 0.6)
	mark("guard", (p["sub"] - 0.7) * 2.0 + 0.1 * (c["fin:triangulo"] + c["fin:chave_braco"] + c["fin:omoplata"]))
	mark("back", 0.14 * c["fin:mata_leao"] + (p["sub"] - 0.75) * 1.0)
	mark("guillotine", 0.2 * (c["fin:guilhotina"] + c["fin:darce"] + c["fin:anaconda"]))
	mark("legs", 0.3 * (c["fin:chave_calcanhar"] + c["fin:chave_joelho"] + c["fin:botinha"]))
	mark("spin", 0.3 * (c["ko:chute_giratorio"] + c["ko:backfist"]))
	mark("blitz", (p["ritmo"] - 0.5) * 0.6 + (p["dist"] - 0.7) * 1.4 + (p["leg"] + p["body"] - 1.2) * 0.6)

	# Golpes de escola: cabeça contra chutes, clinch e as armas dos nocautes.
	g = {}
	head_k = clamp((m["head"] / 0.70) ** 1.2, 0.75, 1.3)
	for k in ("jab", "direto", "gancho", "uppercut", "overhand"):
		g[k] = head_k
	kick_k = clamp(((m["leg"] + m["body"]) / 0.30) ** 0.9, 0.55, 1.8)
	for k in ("chute_corpo", "chute_alto", "chute_frontal", "chute_lateral"):
		g[k] = kick_k
	clinch_k = clamp((m["clinch"] / 0.09) ** 0.7, 0.6, 1.9)
	for k in ("joelhada", "cotovelada"):
		g[k] = clinch_k
	for arm in ("chute_alto", "chute_corpo", "chute_baixo", "joelhada", "cotovelada", "chute_giratorio",
			"backfist", "joelhada_voadora"):
		if c["ko:" + arm]:
			g[arm] = g.get(arm, 1.0) * min(2.0, 1.0 + 0.3 * c["ko:" + arm])
	g = {k: round(v, 2) for k, v in g.items() if abs(v - 1.0) >= 0.05}

	s = {}
	for key in {k.split(":")[1] for k in c if k.startswith("fin:")}:
		s[key] = round(1.5 * c["fin:" + key], 1)

	# Estilo de jogo quando a amostra é clara (n >= 4): senão o jogo decide pelos atributos.
	j = ""
	if m["n"] >= 4:
		grappler = p["td"] + p["ctrl"]
		if p["sub"] >= 0.88 and (c["fin"] >= 2 or p["sub"] >= 0.95):
			j = "finalizador"
		elif p["td"] >= 0.8 and p["ctrl"] >= 0.75 and p["ground"] >= 0.7:
			j = "pressao_chao"
		elif p["ctrl"] >= 0.82 and p["td"] >= 0.7:
			j = "controle"
		elif p["clinch"] >= 0.9 and grappler >= 1.0:
			j = "grade"
		elif p["td"] >= 0.72 and p["dist"] <= 0.6 and p["ritmo"] >= 0.4:
			j = "wrestleboxe"
		elif p["kd"] >= 0.88 and c["ko"] >= 2 and p["ritmo"] <= 0.75:
			j = "nocauteador"
		elif p["ritmo"] >= 0.85 and grappler < 1.2:
			j = "pressao"
		elif p["td_def"] >= 0.8 and p["td"] <= 0.35 and p["dist"] >= 0.6:
			j = "sprawl"
		elif p["defesa"] >= 0.75 and p["ritmo"] <= 0.45 and p["saldo"] >= 0.5:
			j = "contragolpe"
		elif p["leg"] + p["body"] >= 1.55 and p["dist"] >= 0.65:
			j = "distancia"
		elif p["sofre"] >= 0.85 and p["ritmo"] >= 0.6 and p["defesa"] <= 0.35:
			j = "brigador"

	# Movimento no palco: cadência, quique, pressão (avança) e pêndulo (cintura).
	tempo = 0.9 + 0.26 * p["ritmo"]
	bounce = 0.6 + 0.7 * (p["dist"] * 0.6 + p["defesa"] * 0.4) - 0.35 * max(0.0, p["td"] + p["ctrl"] - 1.2)
	press = clamp((p["ritmo"] - 0.5) * 1.2 + (p["sofre"] - 0.5) * 0.5 - (p["defesa"] - 0.5) * 0.6 + (0.4 if j in ("pressao", "pressao_chao", "brigador", "grade") else 0.0)
		- (0.4 if j in ("contragolpe", "distancia") else 0.0), -1.0, 1.0)
	sway = 0.55 + 1.0 * p["defesa"]
	mv = [round(tempo, 2), round(clamp(bounce, 0.4, 1.5), 2), round(press, 2), round(sway, 2)]

	sig = ""
	best = max(("chute_alto", "chute_corpo", "chute_baixo", "joelhada", "cotovelada", "chute_giratorio", "backfist", "joelhada_voadora"),
		key=lambda a: c["ko:" + a])
	if c["ko:" + best] >= 2:
		sig = best
	elif s:
		top = max(s, key=lambda k: s[k])
		if c["fin:" + top] >= 2:
			sig = top
	z = [round(m["head"], 2), round(m["body"], 2), round(m["leg"], 2)]
	pos = [round(m["dist"], 2), round(m["clinch"], 2), round(m["ground"], 2)]
	out = {"n": m["n"], "z": z, "p": pos, "r": round(m["ritmo"], 1), "mv": mv}
	if m["n"] >= 4:
		out["cr"] = round(p["coracao"], 2)
		out["qx"] = round(p["queixo"], 2)
	for key, value in (("t", t), ("g", g), ("s", s), ("j", j), ("sig", sig)):
		if value:
			out[key] = value
	return out, p


PERFIL_KEYS = [
	("maos", lambda p: 0.6 * p["prec"] + 0.4 * p["saldo"]),
	("defesa", lambda p: p["defesa"]),
	("potencia", lambda p: p["kd"]),
	("cardio", lambda p: p["ritmo"]),
	("queda", lambda p: 0.6 * p["td"] + 0.4 * p["td_prec"]),
	("def_queda", lambda p: p["td_def"]),
	("por_cima", lambda p: p["ctrl"]),
	("finalizacao", lambda p: p["sub"]),
	("clinch", lambda p: p["clinch"]),
	("chutes", lambda p: 0.5 * p["leg"] + 0.5 * p["body"]),
]


def perfil_of(p, n):
	"""Pontos fortes e fracos (até quatro) pelos percentis. Pouca luta, pouca certeza."""
	if n < 4:
		return ""
	scored = [(key, fn(p)) for key, fn in PERFIL_KEYS]
	tokens = []
	for key, v in sorted(scored, key=lambda kv: -kv[1]):
		if v >= 0.95 and n >= 6:
			tokens.append(key + "++")
		elif v >= 0.86:
			tokens.append(key + "+")
		if len(tokens) >= 3:
			break
	for key, v in sorted(scored, key=lambda kv: kv[1]):
		if v <= 0.08 and key not in ("finalizacao", "clinch", "potencia"):
			tokens.append(key + "-")
			break
	return " ".join(tokens)


def estilo_of(m, p, c):
	"""Arte de base para quem veio como "mma" genérico, só com sinal forte."""
	if m["n"] < 5:
		return ""
	if p["td"] >= 0.85 and p["ctrl"] >= 0.8:
		return "wrestling"
	if p["sub"] >= 0.9 and c["fin"] >= 3:
		return "bjj"
	if p["leg"] >= 0.85 and p["clinch"] >= 0.8 and c["ko:joelhada"] + c["ko:cotovelada"] >= 1:
		return "muay_thai"
	if p["leg"] + p["body"] >= 1.7 and p["dist"] >= 0.7 and p["td"] <= 0.5:
		return "kickboxing"
	if p["head"] >= 0.88 and p["leg"] <= 0.25 and p["td"] <= 0.5:
		return "boxe"
	return ""


def main(folder, write):
	roster_path = WORLD / "mundo_real.json"
	roster = json.loads(roster_path.read_text(encoding="utf8"))
	athletes = [a for div in roster["categorias"].values() for a in div]
	tott = {}
	for row in rows(folder, "fighter_tott"):
		tott[row["URL"].split("/")[-1]] = norm(row["FIGHTER"])
	by_id = {a["ufcstats"]: a for a in athletes if a.get("ufcstats")}
	names = {tott[i]: i for i in by_id if i in tott}
	data = gather(folder, set(names))
	ms = {names[k]: metrics(c) for k, c in data.items() if c["n"] > 0}
	keys = ["ritmo", "head", "body", "leg", "dist", "clinch", "ground", "prec", "defesa", "sofre", "saldo", "kd",
		"td", "td_prec", "td_def", "sub", "ctrl", "ctrl_sofre", "rev", "coracao", "queixo"]
	P = {k: pct_table([m[k] for m in ms.values()]) for k in keys}
	rep = {}
	old = json.loads((WORLD / "repertorio_real.json").read_text(encoding="utf8"))
	changes = Counter()
	for uid, m in sorted(ms.items()):
		c = data[tott[uid]]
		entry, p = derive(c, m, P)
		a = by_id[uid]
		full = (a["nome"] + " " + a["sobrenome"]).strip()
		golpes = a.get("golpes") or GOLPES.get(full)
		if golpes:
			entry["sig"] = golpes[0]
			entry["gol"] = golpes
		if "k" in old.get(uid, {}):  # os hábitos round a round são de tools/conduta_real.py
			entry["k"] = old[uid]["k"]
		rep[uid] = entry
		if not write:
			continue
		if "perfil" not in a:
			perf = perfil_of(p, m["n"])
			if perf:
				a["perfil"] = perf
				changes["perfil"] += 1
		if a.get("estilo") == "mma":
			new = estilo_of(m, p, c)
			if new:
				a["estilo"] = new
				changes["estilo " + new] += 1
	if write:
		for a in athletes:
			full = (a["nome"] + " " + a["sobrenome"]).strip()
			if full in GOLPES and "golpes" not in a:
				a["golpes"] = GOLPES[full]
				changes["golpes"] += 1
			if full in SEM_AMOSTRA and a.get("ufcstats") not in rep:
				perf, golpes = SEM_AMOSTRA[full]
				if perf and "perfil" not in a:
					a["perfil"] = perf
					changes["perfil à mão"] += 1
				if "golpes" not in a:
					a["golpes"] = golpes
					changes["golpes"] += 1
		roster_path.write_text(json.dumps(roster, indent="\t", ensure_ascii=False) + "\n", encoding="utf8")
		lines = [f'\t"{uid}": ' + json.dumps(v, sort_keys=True, ensure_ascii=False) for uid, v in sorted(rep.items())]
		(WORLD / "repertorio_real.json").write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf8")
	jogos = Counter(v.get("j", "-") for v in rep.values())
	missing = [k for k in list(GOLPES) + list(SEM_AMOSTRA) if k.strip() not in {(a["nome"] + " " + a["sobrenome"]).strip() for a in athletes}]
	print(len(rep), "repertórios;", dict(jogos))
	print("alterações no elenco:", dict(changes))
	if missing:
		print("GOLPES sem atleta no elenco:", ", ".join(missing))
	return rep


if __name__ == "__main__":
	main(Path(sys.argv[1]), "--write" in sys.argv)
