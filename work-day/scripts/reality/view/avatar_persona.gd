extends RefCounted
## Junta as escolhas de aparência numa pessoa só: de onde veio, tom de pele, fio, idade, trabalho e jeito puxam o
## estilo, e o estilo puxa penteado, tintura, barba, maquiagem, tatuagem e enfeite. As tabelas ficam em
## data/reality/coerencia.json; aqui só se sorteia com elas.
## ctx (tudo opcional): {uf, regiao, profissao, classe, traits}. profissao é o nome feminino do catálogo do elenco.

const PATH := "res://data/reality/coerencia.json"
const LETTER := {"liso": "l", "ondulado": "o", "cacheado": "c", "crespo": "k"}

static var _d: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _d


static func roll(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var tot := 0.0
	for k: String in w:
		tot += maxf(0.0, float(w[k]))
	var x := rng.randf() * tot
	var last := ""
	for k: String in w:
		last = k
		x -= maxf(0.0, float(w[k]))
		if x <= 0.0:
			break
	return last


static func tone(mel: float) -> String:
	return "clara" if mel < 0.3 else ("media" if mel < 0.55 else "escura")


## Perfis de origem do lugar: {peso, eur, afr, ind, asi}.
static func origins(ctx: Dictionary) -> Array:
	var o: Dictionary = data()["origem"]
	var rows: Array = o.get(str(ctx.get("uf", "")), o.get(str(ctx.get("regiao", "")), o[""]))
	return rows.map(func(r: Array) -> Dictionary: return {"peso": r[0], "eur": r[1], "afr": r[2], "ind": r[3], "asi": r[4]})


## Sobrenome que combina com a origem e o estado; "" mantém o que já veio.
static func surname(anc: Dictionary, uf: String, now: String, rng: RandomNumberGenerator) -> String:
	var s: Dictionary = data()["sobrenomes"]
	if float(anc.get("asi", 0.0)) > 0.55:
		return s["asi"][rng.randi() % s["asi"].size()]
	if float(anc.get("ind", 0.0)) > 0.6 and rng.randf() < 0.35:
		return s["ind"][rng.randi() % s["ind"].size()]
	if float(anc.get("eur", 0.0)) > 0.75 and (uf in ["RS", "SC", "PR"] and rng.randf() < 0.6 or uf in ["SP", "ES"] and rng.randf() < 0.25):
		return s["eur_sul"][rng.randi() % s["eur_sul"].size()]
	if now in s["restritos"] and not (now in s["eur_sul"] and float(anc.get("eur", 0.0)) > 0.7):
		return ["Silva", "Santos", "Oliveira", "Souza", "Pereira", "Lima", "Costa", "Rodrigues"][rng.randi() % 8]
	return ""


static func style(sexo: String, idade: int, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var D := data()
	var w: Dictionary = (D["profissao"].get(str(ctx.get("profissao", "")), D["profissao"][""]) as Dictionary).duplicate()
	var uf := str(ctx.get("uf", ""))
	var age: Dictionary = D["idade_estilo"]
	var tr: Dictionary = ctx.get("traits", {})
	for k: String in w:
		var v := float(w[k])
		if k == "praiano" and uf != "":
			v *= 1.8 if uf in D["litoral"] else 0.4
		if k == "sertanejo" and uf != "":
			v *= 2.4 if uf in D["interior"] else (0.35 if uf == "RJ" else 1.0)
		if idade > 50:
			v *= float((age["velho"] as Dictionary).get(k, 1.0))
		elif idade < 28:
			v *= float((age["novo"] as Dictionary).get(k, 1.0))
		if D["traco_estilo"].has(k) and tr.has(D["traco_estilo"][k]):
			v *= 0.4 + 1.2 * float(tr[D["traco_estilo"][k]])
		w[k] = v
	return roll(w, rng)


static func bold(p: Dictionary) -> float:
	return float((data()["ousadia"] as Dictionary).get(str(p.get("estilo", "")), 0.3))


static func hair(p: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var D := data()
	var sexo := str(p["sexo"])
	var idade := int(p["idade"])
	var fio: String = LETTER.get(str(p["textura"]), "l")
	var b := bold(p) + 0.12 * (float((ctx.get("traits", {}) as Dictionary).get("risco", 0.5)) - 0.5)
	var farda: bool = str(ctx.get("profissao", "")) in D["farda"]
	var w := {}
	for id: String in D["penteados"]:
		if id == "_doc":
			continue
		var h: Dictionary = D["penteados"][id]
		if not h.has(sexo) or not fio in str(h["fio"]):
			continue
		var v := float(h[sexo])
		# o fio principal do penteado é a primeira letra
		if str(h["fio"]).length() > 1 and str(h["fio"]).length() < 4 and str(h["fio"])[0] != fio:
			v *= 0.6
		var lo := int(h["idade"][0])
		var hi := int(h["idade"][1])
		v *= 1.0 - smoothstep(0.0, 6.0, maxf(lo - idade, idade - hi))
		v *= exp(-maxf(0.0, float(h["ous"]) - b) * 5.5)
		if h.has("cresce"):
			v *= 0.4 + maxf(0.0, idade - 30) * 0.07
		if farda:
			v *= 0.03 if sexo == "m" and not id in ["raspado", "militar", "degrade", "curto", "curto_fino", "black_baixo", "careca"] else (2.5 if id in ["coque_baixo", "rabo_baixo", "coque"] else 1.0)
		if v > 0.0:
			w[id] = v
	return roll(w, rng) if not w.is_empty() else "curto"


## Cor do cabelo no dia da entrada: natural, grisalha ou tingida. A sobrancelha e a barba seguem a natural.
static func dye(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var T: Dictionary = data()["tintura"]
	var sexo := str(p["sexo"])
	var idade := int(p["idade"])
	var b := bold(p)
	var greys := ["#6d6a66", "#8f8b85", "#b8b4ad"]
	if rng.randf() < clampf((idade - 42) / 26.0, 0.0, 0.85) * (1.0 if sexo == "m" else 0.4):
		p["cabelo_cor"] = greys[clampi(int((idade - 44) / 9.0 + rng.randf_range(-0.6, 0.8)), 0, 2)]
		return
	var id := str(p["cabelo"])
	if sexo == "m":
		if idade < 34 and b >= 0.6 and id in T["nevou"] and rng.randf() < 0.10:
			p["cabelo_cor"] = "#cdb98c"        # nevou
		return
	if rng.randf() > float(T["chance"]["f"]) * (0.6 + 0.9 * b):
		return
	if idade < 38 and b >= 0.7 and rng.randf() < 0.22:
		p["cabelo_cor"] = roll(_rows(T["fantasia"], 9.0), rng)
		return
	p["cabelo_cor"] = roll(_rows(T[tone(float(p["melanina"]))], b), rng)


static func _rows(rows: Array, b: float) -> Dictionary:
	var w := {}
	for r: Array in rows:
		w[r[0]] = float(r[1]) * (exp(-maxf(0.0, float(r[2]) - b) * 5.0) if r.size() > 2 else 1.0)
	return w


static func beard(p: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	if str(p["sexo"]) != "m":
		return "nenhuma"
	var B: Dictionary = data()["barba"]
	if str(ctx.get("profissao", "")) in data()["farda"]:
		return roll(B["farda"], rng)
	var anc: Dictionary = p["ancestralidade"]
	var few := float(anc.get("asi", 0.0)) + float(anc.get("ind", 0.0)) > 0.55
	var w: Dictionary = (B["pouca" if few else "geral"] as Dictionary).duplicate()
	if not few:
		var more: Dictionary = (B["extra"] as Dictionary).get(str(p["estilo"]), {})
		for k: String in more:
			if not (k in ["lenhador", "ancora"] and int(p["idade"]) < 25):
				w[k] = float(w.get(k, 0.0)) + float(more[k])
	# careca com barba é clássico; cabelo comprido também puxa barba
	if str(p["cabelo"]) in ["careca", "raspado", "samurai", "long_bob", "dreads_longo"]:
		w["nenhuma"] = float(w["nenhuma"]) * 0.45
	return roll(w, rng)


static func extras(p: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	## Batom, brinco, relógio, óculos, chapéu, maquiagem: pelo estilo, e a cor pelo tom de pele.
	var D := data()
	var st := str(p["estilo"])
	var sexo := str(p["sexo"])
	var idade := int(p["idade"])
	var tn := tone(float(p["melanina"]))
	var acc: Array = []
	var E: Dictionary = D["enfeite"]
	if rng.randf() < (0.72 if sexo == "f" else float((E["brincos_m"] as Dictionary).get(st, 0.03))):
		acc.append("brincos")
	for k: String in ["relogio", "pulseira", "anel"]:
		if rng.randf() < float((E[k] as Dictionary).get(st, 0.06)) * (1.0 if sexo == "f" or k == "relogio" else 0.6):
			acc.append(k)
	if rng.randf() < float((E["colar"] as Dictionary).get(st, 0.1)) * (1.0 if sexo == "f" else 0.35):
		acc.append("colar")
	if sexo == "f" and rng.randf() < float((D["batom"]["chance"] as Dictionary).get(st, 0.2)):
		acc.append("batom")
	p["acessorios"] = acc
	p["metal"] = "ouro" if rng.randf() < (0.68 if tn != "clara" else 0.45) else "prata"
	var lips: Array = D["batom"][tn]
	p["cor_batom"] = lips[rng.randi() % lips.size()]
	p.erase("make")
	if sexo == "f" and rng.randf() < float((D["make"] as Dictionary).get(st, 0.4)):
		var bl: Array = D["blush"][tn]
		var heavy := bold(p)
		p["make"] = {"blush": [bl[rng.randi() % bl.size()], snappedf(rng.randf_range(0.1, 0.32), 0.01)], "delineado": "gatinho" if rng.randf() < heavy * 0.4 else ("fino" if rng.randf() < 0.6 else ""),
			"contorno": snappedf(rng.randf_range(0.0, 0.15 + 0.2 * heavy), 0.01), "gloss": snappedf(rng.randf_range(0.0, 0.45), 0.01)}
	p["oculos"] = ""
	var need := 0.12 + maxf(0.0, idade - 43) * 0.014 + (0.2 if str(ctx.get("profissao", "")) in D["oculos_mais"] else 0.0)
	if rng.randf() < need:
		p["oculos"] = "redondo" if st in ["alternativo", "romantico", "fashion"] and rng.randf() < 0.6 else ("quadrado" if st in ["urbano", "basico", "esportivo"] and rng.randf() < 0.6 else "grau")
	p["cabeca"] = ""
	if D["chapeu"].has(st) and idade < 58:
		var h: Array = D["chapeu"][st]
		var tall: bool = str(p["cabelo"]) in ["black", "black_power", "black_quadrado", "abacaxi", "puff_duplo", "coque_alto", "topete_alto", "moicano", "moicano_crespo", "rabo_alto", "rabo_cacheado", "tranca_alta", "dois_coques"]
		if not tall and rng.randf() < float(h[1]) * (1.0 if sexo == "m" else 0.45):
			p["cabeca"] = h[0]
			p["cor_cabeca"] = h[2][rng.randi() % h[2].size()]


static func ink_chance(p: Dictionary, ctx: Dictionary) -> float:
	if str(ctx.get("profissao", "")) == "tatuadora":
		return 1.0
	if str(ctx.get("profissao", "")) == "missionária":
		return 0.04
	return float((data()["tatuagem"] as Dictionary).get(str(p["estilo"]), 0.3)) * (1.0 if int(p["idade"]) < 45 else 0.45)


## Cor de roupa que some na pele deixa a pessoa com cara de sem roupa: troca por outra da mesma paleta.
static func off_skin(cols: Array, now: String, skin: String, rng: RandomNumberGenerator) -> String:
	for i in 8:
		var a := Color.html(now)
		var b := Color.html(skin)
		if Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() > 0.24:
			return now
		now = cols[rng.randi() % cols.size()]
	return now
