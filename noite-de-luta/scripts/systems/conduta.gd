class_name Conduta
extends RefCounted
## Como cada atleta se porta: quanto bate, quando muda de nível, o que faz na frente, atrás e balançado, e de quanto em
## quanto tempo luta. O simulador e o rival da luta jogada leem daqui; o mundo lê a parte da carreira.
##
## Atleta com lutas no UFC sai dos números dele round a round (`vida.rep.k`, tools/conduta_real.py). O inventado sai do
## tipo, do temperamento e de um sinal próprio e estável, com a diferença que existe entre atletas do mesmo tipo.
## Leitura pura: não usa o gerador do mundo, não grava nada e pode rodar nas lutas em paralelo.

## UFC de 2014 a 2026, por tipo: golpes tentados por minuto, quedas e finalizações tentadas em 15 minutos, parte do
## tempo no controle, parte dos golpes na perna, no corpo, no clinch e no chão, volume do 1º round e do 3º em diante contra
## a média dele, volume e quedas com um round de vantagem e com um de desvantagem, quantas vezes fecha a luta no round em
## que derruba e quantas volta a tentar a queda no round em que errou uma.
const KEYS := ["volume", "quedas", "fin", "controle", "perna", "corpo", "clinch", "chao", "inicio", "fim", "vf", "va", "qf", "qa", "fecha", "insiste"]
const TYPE := {
	"brigador": [9.8, 3.1, 0.25, 0.13, 0.08, 0.12, 0.06, 0.04, 0.90, 1.06, 1.08, 1.04, 1.42, 0.80, 0.61, 0.61],
	"completo": [7.9, 3.2, 0.34, 0.17, 0.09, 0.14, 0.07, 0.07, 0.94, 1.05, 1.10, 0.96, 1.35, 0.75, 0.56, 0.65],
	"contragolpe": [6.4, 3.6, 0.31, 0.20, 0.11, 0.15, 0.07, 0.09, 0.95, 1.01, 1.09, 0.97, 1.26, 0.73, 0.52, 0.62],
	"controle": [7.1, 7.0, 0.47, 0.36, 0.09, 0.13, 0.07, 0.10, 0.98, 1.04, 1.02, 1.00, 1.14, 0.71, 0.45, 0.81],
	"distancia": [8.8, 2.7, 0.36, 0.13, 0.16, 0.21, 0.06, 0.03, 0.96, 1.06, 1.12, 0.88, 1.34, 0.63, 0.53, 0.53],
	"finalizador": [6.8, 5.6, 1.29, 0.28, 0.08, 0.13, 0.08, 0.11, 0.97, 1.03, 0.98, 1.04, 1.33, 0.62, 0.53, 0.77],
	"grade": [7.1, 4.5, 0.32, 0.25, 0.11, 0.17, 0.19, 0.09, 0.95, 1.03, 1.09, 0.99, 1.30, 0.80, 0.63, 0.66],
	"nocauteador": [7.6, 1.9, 0.24, 0.11, 0.12, 0.14, 0.07, 0.08, 0.95, 1.02, 1.14, 0.94, 1.37, 0.88, 0.65, 0.60],
	"pressao": [12.0, 1.9, 0.23, 0.10, 0.09, 0.14, 0.06, 0.04, 0.91, 1.09, 1.15, 0.95, 1.29, 0.82, 0.59, 0.50],
	"pressao_chao": [6.7, 8.7, 0.47, 0.40, 0.07, 0.13, 0.09, 0.17, 0.95, 1.05, 1.01, 1.08, 1.11, 0.67, 0.51, 0.87],
	"sprawl": [8.6, 1.4, 0.10, 0.08, 0.09, 0.16, 0.06, 0.03, 0.91, 1.04, 1.17, 0.94, 1.34, 0.88, 0.54, 0.45],
	"wrestleboxe": [9.3, 6.0, 0.31, 0.22, 0.09, 0.13, 0.09, 0.09, 0.91, 1.06, 1.09, 1.00, 1.23, 0.76, 0.58, 0.75],
}
## Quanto atletas do mesmo tipo diferem entre si (desvio do logaritmo do hábito, sem o acaso de cada luta). Os atributos do
## atleta inventado já explicam parte das quedas e do chão.
const SPREAD := {"volume": 0.15, "quedas": 0.42, "fin": 0.34, "controle": 0.25, "perna": 0.45, "corpo": 0.30, "clinch": 0.40, "chao": 0.24,
	"inicio": 0.07, "fim": 0.05, "vf": 0.05, "va": 0.05, "qf": 0.10, "qa": 0.15, "fecha": 0.10, "insiste": 0.14}
## O que o jogador pode escrever no editor (`vida.conduta`) e até onde: do menor ao maior valor do elenco do UFC.
const LIMITES := {"volume": Vector2(3.3, 20.0), "quedas": Vector2(0.2, 18.0), "fin": Vector2(0.03, 4.5), "controle": Vector2(0.03, 0.64),
	"perna": Vector2(0.02, 0.36), "corpo": Vector2(0.04, 0.33), "clinch": Vector2(0.02, 0.29), "chao": Vector2(0.01, 0.45), "inicio": Vector2(0.75, 1.11),
	"fim": Vector2(0.70, 1.28), "pressao": Vector2(-1.0, 1.0), "contra": Vector2(0.0, 1.0), "faro": Vector2(0.05, 1.0), "levanta": Vector2(0.1, 0.85),
	"raspa": Vector2(0.03, 0.75), "insiste": Vector2(0.3, 1.0)}
## Dias entre uma luta e a outra no UFC (mediana, 2014 a 2026) e o quanto isso muda de atleta para atleta.
const GAP := 176.0
const GAP_SPREAD := 0.19


## O sinal próprio do atleta: o mesmo número em toda leitura, sem gerador do mundo nem campo no save.
static func _own(f: Fighter) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "conduta"])
	return r


static func _real(f: Fighter) -> Dictionary:
	var k: Variant = RealRep.of(f).get("k")
	return k if k is Dictionary else {}


## Como ele luta. `prof` é o perfil de `Archetype.profile`, para quem já o tem na mão.
##
## volume: golpes tentados por minuto. quedas e fin: tentativas em 15 minutos. perna, corpo, clinch e chao: parte dos golpes.
## controle: parte do tempo por cima ou na grade. inicio e fim: volume do 1º round e do 3º em diante contra a média dele.
## pressao: de -1 (recua) a 1 (anda para a frente). contra: de 0 a 1, quanto espera para responder.
## na_frente e atras: {"volume", "quedas"}, o que muda com um round de vantagem ou de desvantagem. faro: de 0 a 1, quanto parte
## para cima de quem balançou. aperto: balançado, o peso de {"amarrar", "trocar", "recuar"}. levanta: de 0 a 1, quanto sai
## rápido de baixo. raspa: inversões em 15 minutos. insiste: de 0 a 1, quanto volta a tentar a queda que errou.
## base: "destro", "canhoto" ou "troca". n: lutas do UFC por trás do número (0 é inventado). tipo: o de `Archetype`.
static func luta(f: Fighter, prof: Dictionary = {}) -> Dictionary:
	var kind := Archetype.of(f)
	var mean: Array = TYPE.get(kind, TYPE["completo"])
	var out := {"tipo": kind, "n": 0}
	var rng := _own(f)
	for i in KEYS.size():
		var k := String(KEYS[i])
		out[k] = float(mean[i]) * exp(clampf(rng.randfn(), -2.2, 2.2) * float(SPREAD[k]))
		if LIMITES.has(k):
			out[k] = clampf(float(out[k]), LIMITES[k].x, LIMITES[k].y)
	var luck := clampf(rng.randfn(), -2.0, 2.0)
	var traits: Dictionary = (prof if not prof.is_empty() else Archetype.profile(f)).get("traits", {})
	out["levanta"] = clampf(0.5 + (f.a("por_baixo") * 0.5 + f.a("velocidade") * 0.2 + f.a("forca") * 0.3 - f.level()) / 60.0
		+ 0.18 * float(traits.get("scramble", 0.0)) - 0.14 * float(traits.get("guard", 0.0)) + 0.07 * luck, 0.05, 0.95)
	out["raspa"] = clampf(0.17 * exp((f.a("por_baixo") - f.level()) / 22.0) * (1.0 + 0.5 * float(traits.get("scramble", 0.0))), 0.03, 0.9)
	out["base"] = "troca" if rng.randf() < (0.16 if kind in ["distancia", "completo"] and f.a("movimentacao") > f.level() else 0.04) \
		else ("canhoto" if f.southpaw else "destro")
	var rep := RealRep.of(f)
	if RealRep.measured(f):
		_measured(f, rep, out)
	out["pressao"] = clampf(float(RealRep.motion(f)[2]), -1.0, 1.0)
	out["contra"] = clampf(float(traits.get("counter", 0.0)), 0.0, 1.0)
	var mind := Persona.profile(f)
	var bold := float(mind["boldness"]) - 0.5
	var calm := float(mind["composure"]) - 0.5
	out["faro"] = clampf(0.5 + (float(out["fecha"]) - 0.57) * 1.5 + 0.55 * bold + 0.10 * float(traits.get("power", 0.0))
		+ (0.18 if Persona.has(f, "matador") else 0.0) - (0.22 if Persona.has(f, "cauteloso") else 0.0), 0.05, 1.0)
	out["aperto"] = _trouble(f, bold, calm)
	out["na_frente"] = {"volume": out["vf"], "quedas": out["qf"]}
	out["atras"] = {"volume": out["va"], "quedas": out["qa"]}
	for k: String in ["vf", "va", "qf", "qa", "fecha"]:
		out.erase(k)
	out["insiste"] = clampf(float(out["insiste"]), 0.1, 1.0)
	out["volume"] *= marcado(f)
	var own: Variant = f.vida.get("conduta")
	if own is Dictionary:
		for k: String in own:
			if LIMITES.has(k):
				var lim: Vector2 = LIMITES[k]
				out[k] = clampf(float(own[k]), lim.x, lim.y)
	return out


## O que a derrota recente deixa: nas duas lutas depois de ser nocauteado o atleta se solta menos (no UFC, 0,64 golpe a menos por
## minuto), e na luta depois de perder nos cartões, um pouco menos também (0,35). Comparado com ele mesmo.
static func marcado(f: Fighter) -> float:
	for i in range(1, mini(2, f.history.size()) + 1):
		var h: Dictionary = f.history[f.history.size() - i]
		if String(h.get("res", "")) == "D":
			if String(h.get("method", "")) in ["KO", "TKO"]:
				return 0.92
			if i == 1 and String(h.get("method", "")) == "DEC":
				return 0.96
	return 1.0


## Os números do atleta real no lugar dos do tipo. Poucas lutas ficam perto da média: a conta já vem assim da ferramenta.
static func _measured(f: Fighter, rep: Dictionary, out: Dictionary) -> void:
	if rep.has("r"):
		out["volume"] = float(rep["r"])
	var z: Array = rep.get("z", [])
	var p: Array = rep.get("p", [])
	if z.size() == 3 and p.size() == 3:
		out.merge({"corpo": float(z[1]), "perna": float(z[2]), "clinch": float(p[1]), "chao": float(p[2])}, true)
	var k := _real(f)
	if k.is_empty():
		return
	out["n"] = int(k.get("n", 0))
	for pair: Array in [["quedas", "q"], ["fin", "f"], ["controle", "c"], ["inicio", "i"], ["fim", "d"], ["vf", "vf"], ["va", "va"], ["qf", "qf"],
			["qa", "qa"], ["fecha", "w"], ["levanta", "l"], ["raspa", "r"], ["insiste", "t"]]:
		if k.has(pair[1]):
			out[pair[0]] = float(k[pair[1]])
	out["base"] = "troca" if int(k.get("b", 0)) == 1 else ("canhoto" if f.southpaw else "destro")


## Balançado, o que ele faz primeiro. Quem tem queda ou clinch e cabeça fria amarra; quem é ousado troca; quem se mexe recua.
static func _trouble(f: Fighter, bold: float, calm: float) -> Dictionary:
	var level := float(f.level())
	var hold := exp((maxf(f.a("clinch"), f.a("queda")) - level) / 18.0 + 1.1 * calm + (f.a("qi") - level) / 40.0)
	var brawl := 0.55 * exp(1.9 * bold - 1.0 * calm + (f.a("coracao") + f.a("queixo") - 2.0 * level) / 60.0 + (0.5 if Persona.has(f, "guerreiro") else 0.0))
	var leave := 0.8 * exp((f.a("movimentacao") - level) / 18.0 - 0.6 * bold)
	var all := hold + brawl + leave
	return {"amarrar": hold / all, "trocar": brawl / all, "recuar": leave / all}


## O elenco real tem atributos de outra altura: com a mesma vontade de derrubar, estes tipos tentavam menos que no UFC.
const REAL_SHOTS := {"pressao": 1.45, "distancia": 1.9, "brigador": 1.7, "grade": 1.55, "pressao_chao": 1.2, "sprawl": 1.35, "contragolpe": 1.15,
	"controle": 1.05}


## Estes tipos passam tanto tempo por cima que batiam lá o dobro do que batem no UFC (36% dos golpes contra 17%).
const CHAO_TIPO := {"pressao_chao": 0.55, "wrestleboxe": 0.75}


## O jeito dele contra a média do tipo, em fatores que o simulador multiplica: {"queda", "fin", "clinch", "chao", "inicio", "fim",
## "na_frente", "atras"}. 1,0 é a média. O volume e os alvos que o jogador escreveu no editor entram direto no perfil (`prof`).
static func factors(f: Fighter, prof: Dictionary) -> Dictionary:
	var c := luta(f, prof)
	var mean: Array = TYPE.get(String(c["tipo"]), TYPE["completo"])
	var own: Variant = f.vida.get("conduta")
	if own is Dictionary:
		if (own as Dictionary).has("volume"):
			prof["own"] = clampf(float(c["volume"]) / float(mean[0]), 0.45, 2.0)
			prof["pace"] = clampf(pow(float(c["volume"]) / 7.6, 0.85), 0.7, 1.45)
		if (own as Dictionary).has("perna") or (own as Dictionary).has("corpo"):
			var head := 1.0 - float(c["perna"]) - float(c["corpo"])
			prof["zone"] = {"head": clampf(head / 0.76, 0.7, 1.25), "body": clampf(pow(float(c["corpo"]) / 0.14, 1.1), 0.5, 2.2),
				"legs": clampf(pow(float(c["perna"]) / 0.10, 1.1), 0.45, 2.4)}
	return {
		"queda": clampf(pow(float(c["quedas"]) / float(mean[1]), 0.85), 0.2, 2.8) * (float(REAL_SHOTS.get(c["tipo"], 1.0)) if RealRep.measured(f) else 1.0),
		"fin": clampf(pow(float(c["fin"]) / float(mean[2]), 0.8), 0.3, 2.6),
		"clinch": clampf(pow(float(c["clinch"]) / 0.074, 0.6), 0.45, 2.2),
		"chao": clampf(pow(float(c["chao"]) / float(mean[7]), 0.6), 0.5, 1.7) * float(CHAO_TIPO.get(c["tipo"], 1.0)),
		"inicio": clampf(float(c["inicio"]) / 0.94, 0.75, 1.25) * marcado(f),
		"fim": clampf(float(c["fim"]) / 1.06, 0.8, 1.2) * marcado(f),
		"na_frente": float(c["na_frente"]["quedas"]) - 1.0,
		"atras": float(c["atras"]["quedas"]) - 1.0,
	}


## De quanto em quanto tempo ele luta, contra a média (1,0). Acima de 1 é quem some entre uma luta e outra.
static func espera(f: Fighter) -> float:
	var k := _real(f)
	if RealRep.measured(f) and k.has("g"):
		return clampf(float(k["g"]) / GAP, 0.6, 1.7)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.id, f.face_seed, "agenda"])
	var mind := Persona.profile(f)
	return clampf(exp(rng.randfn() * GAP_SPREAD - 0.35 * (float(mind["ambition"]) - 0.5) - 0.2 * (float(mind["discipline"]) - 0.5)
		- (0.12 if Persona.has(f, "guerreiro") else 0.0) + (0.10 if Persona.has(f, "festeiro") else 0.0)), 0.6, 1.7)
