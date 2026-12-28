class_name Escalacao
extends RefCounted
## Elenco das seleções: titulares na ordem das vagas, reservas, formação e nota de cada atleta na função da vaga.
## Sem escolha do jogador, os titulares são os mesmos que cada esporte sempre montou.

## Uma seleção tem sempre o mesmo elenco no jogo livre: os nomes saem da edição de 2028.
const MUNDO := 2028
const Five := preload("res://scripts/sports/five_a_side.gd")

const VAGAS := {
	"futebol": ["GOL", "LE", "ZAG", "ZAG", "LD", "VOL", "MC", "MC", "PE", "CA", "PD"],
	"futsal": ["GOL", "FIX", "ALA", "ALA", "PIV"], "areia": ["GOL", "FIX", "ALA", "ALA", "PIV"],
	"hoquei": ["GOL", "LE", "ZAG", "ZAG", "LD", "VOL", "MC", "MC", "PE", "CA", "PD"],
	"handebol": ["GOL", "PE", "AE", "CEN", "AD", "PD", "PIV"], "polo": ["GOL", "PE", "AE", "CEN", "AD", "PD", "PIV"],
	"lacrosse": ["GOL", "DEF", "DEF", "ATA", "MEI", "ATA"],
	"basquete": ["ARM", "ALA", "ALA", "ALP", "PIV"], "3x3": ["ARM", "ALA", "PIV"],
	"volei": ["LEV", "PON", "CEN", "OPO", "LIB", "PON"],
}
## Função de cada vaga (chaves de Atributos.FUNCOES).
const FUNCAO := {"GOL": "goleiro", "LE": "lateral", "LD": "lateral", "ZAG": "defensor", "FIX": "defensor", "DEF": "defensor", "VOL": "meio", "MC": "meio",
	"MEI": "meio", "CEN": "meio", "AE": "meio", "AD": "meio", "PE": "atacante", "PD": "atacante", "CA": "atacante", "ATA": "atacante", "ALA": "ala", "ALP": "ala",
	"PIV": "pivo", "ARM": "armador", "LEV": "armador", "PON": "ala", "OPO": "ala", "LIB": "libero"}
const CAMISAS := [1, 6, 4, 3, 2, 5, 8, 10, 11, 9, 7]
const BANCO := {
	"futebol": ["goleiro", "defensor", "lateral", "meio", "meio", "atacante", "atacante"],
	"futsal": ["goleiro", "defensor", "meio", "atacante"], "areia": ["goleiro", "defensor", "meio", "atacante"],
	"hoquei": ["goleiro", "defensor", "meio", "meio", "atacante"],
	"handebol": ["goleiro", "ala", "meio", "meio", "pivo"], "polo": ["goleiro", "ala", "defensor", "atacante"],
	"lacrosse": ["goleiro", "defensor", "atacante"],
	"basquete": ["armador", "ala", "ala", "pivo", "pivo"], "3x3": ["ala"], "volei": ["armador", "ala", "pivo", "ala"],
}
## Formações, na ordem das vagas. x de lado a lado (-1 a 1), y do próprio gol (0) ao do rival (1).
const FORMAS := {
	"futebol": {
		"4-3-3": [Vector2(0, 0.02), Vector2(-0.72, 0.27), Vector2(-0.26, 0.19), Vector2(0.26, 0.19), Vector2(0.72, 0.27), Vector2(0, 0.38), Vector2(-0.40, 0.52), Vector2(0.40, 0.52), Vector2(-0.72, 0.76), Vector2(0, 0.82), Vector2(0.72, 0.76)],
		"4-4-2": [Vector2(0, 0.02), Vector2(-0.72, 0.27), Vector2(-0.26, 0.19), Vector2(0.26, 0.19), Vector2(0.72, 0.27), Vector2(-0.20, 0.42), Vector2(-0.74, 0.54), Vector2(0.24, 0.46), Vector2(-0.22, 0.78), Vector2(0.20, 0.82), Vector2(0.74, 0.56)],
		"4-2-3-1": [Vector2(0, 0.02), Vector2(-0.72, 0.28), Vector2(-0.26, 0.19), Vector2(0.26, 0.19), Vector2(0.72, 0.28), Vector2(-0.24, 0.40), Vector2(0, 0.61), Vector2(0.24, 0.41), Vector2(-0.72, 0.66), Vector2(0, 0.82), Vector2(0.72, 0.66)],
		"3-5-2": [Vector2(0, 0.02), Vector2(-0.80, 0.45), Vector2(-0.40, 0.20), Vector2(0.40, 0.20), Vector2(0.80, 0.45), Vector2(0, 0.17), Vector2(-0.28, 0.48), Vector2(0.28, 0.48), Vector2(-0.22, 0.80), Vector2(0.20, 0.82), Vector2(0, 0.62)],
		"5-4-1": [Vector2(0, 0.02), Vector2(-0.80, 0.25), Vector2(-0.38, 0.18), Vector2(0.38, 0.18), Vector2(0.80, 0.25), Vector2(0, 0.16), Vector2(-0.24, 0.45), Vector2(0.24, 0.45), Vector2(-0.70, 0.57), Vector2(0, 0.80), Vector2(0.70, 0.57)],
	},
	"futsal": {
		"1-2-1": [Vector2(0, 0.055), Vector2(0, 0.27), Vector2(-0.72, 0.53), Vector2(0.72, 0.53), Vector2(0, 0.80)],
		"2-2": [Vector2(0, 0.055), Vector2(-0.46, 0.30), Vector2(-0.50, 0.70), Vector2(0.46, 0.32), Vector2(0.44, 0.76)],
		"3-1": [Vector2(0, 0.055), Vector2(0, 0.25), Vector2(-0.74, 0.40), Vector2(0.74, 0.40), Vector2(0, 0.80)],
	},
}
## Nomes das vagas que mudam com a formação.
const TROCA := {"4-4-2": {6: "ME", 8: "CA", 10: "MD", 5: "MC"}, "4-2-3-1": {6: "MEI", 7: "VOL"}, "3-5-2": {5: "ZAG", 1: "ALE", 4: "ALD", 8: "CA", 10: "MEI"}, "5-4-1": {5: "ZAG", 8: "ME", 10: "MD"}}
const FUNCAO_EXTRA := {"ME": "meio", "MD": "meio", "ALE": "lateral", "ALD": "lateral"}


## Chave do esporte nas tabelas daqui, ou vazio quando não há time para escalar.
static func chave(ev: Dictionary) -> String:
	var p: Dictionary = ev.get("p", {})
	var k := str(p.get("tipo", ""))
	match str(ev.get("script", "")):
		"volley": return "volei" if k == "quadra" else ""
		"team", "basket":
			k = str(p.get("modalidade", k))
			return k if VAGAS.has(k) else ""
	return ""


static func formas(ev: Dictionary) -> Array:
	var k := chave(ev)
	return (FORMAS["futsal" if k == "areia" else k] as Dictionary).keys() if k in ["futebol", "futsal", "areia"] else []


static func desenho(ev: Dictionary, forma: String) -> Array:
	var k := chave(ev)
	var d: Dictionary = FORMAS.get("futsal" if k == "areia" else k, {})
	if d.has(forma):
		return d[forma]
	if not d.is_empty():
		return d.values()[0]
	if TeamSport.FORM.has(k):
		return TeamSport.FORM[k]
	match k:
		"basquete": return [Vector2(0, 0.42), Vector2(-0.70, 0.56), Vector2(0.70, 0.56), Vector2(-0.40, 0.80), Vector2(0.26, 0.86)]
		"3x3": return [Vector2(0, 0.45), Vector2(-0.60, 0.66), Vector2(0.24, 0.84)]
		"volei": return [Vector2(0.62, 0.78), Vector2(-0.62, 0.78), Vector2(0, 0.80), Vector2(0.62, 0.36), Vector2(-0.62, 0.30), Vector2(0, 0.28)]
	return []


static func vaga(ev: Dictionary, forma: String, i: int) -> String:
	var l: Array = VAGAS.get(chave(ev), [])
	if i >= l.size():
		return "RES"
	return str(TROCA.get(forma, {}).get(i, l[i])) if chave(ev) == "futebol" else str(l[i])


static func funcao(ev: Dictionary, forma: String, i: int) -> String:
	var v := vaga(ev, forma, i)
	if v in ["ALA", "PIV"] and chave(ev) in ["futsal", "areia"]:
		return "meio" if v == "ALA" else "atacante"
	return str(FUNCAO.get(v, FUNCAO_EXTRA.get(v, "")))


## Titulares na ordem das vagas do esporte. O craque (a pessoa que representa o país) ocupa a vaga de sempre.
static func base(p: Dictionary, n: int, craque: int, corpo: String) -> Array:
	var ms := Roster.mates(p, n - 1, corpo)
	var out: Array = []
	var k := 0
	for i in n:
		if i == craque:
			out.append(p)
		else:
			out.append(ms[k])
			k += 1
	# camisas da tradição do futebol; quem o jogador criou fica com o número que ele escolheu
	if n == 11 and corpo == "equipe":
		for i in n:
			if i != craque or not p.get("eu", false):
				out[i]["num"] = CAMISAS[i]
		for i in n:
			if i != craque and p.get("eu", false) and out[i]["num"] == p["num"]:
				out[i]["num"] = CAMISAS[craque]
	elif n in [5, 7] and out[0].get("funcao", "") == "goleiro":
		out[0]["num"] = 1 if craque != 0 and int(p["num"]) != 1 else 12
	return out


static func banco(ev: Dictionary, p: Dictionary, corpo: String, usados: Array) -> Array:
	var fs: Array = BANCO.get(chave(ev), [])
	if fs.is_empty():
		return []
	var q := p.duplicate()
	q["semente"] = int(p["semente"]) + 7919
	q["forca_base"] = float(p.get("forca_base", p["forca"])) - 0.055     # o banco fica um degrau abaixo
	q["forca"] = float(p["forca"]) - 0.055
	var out := Roster.mates(q, fs.size(), corpo, [], fs, usados)
	var num := {}
	for t: Dictionary in usados:
		num[int(t.get("num", 0))] = true
	var livre := 12
	for r: Dictionary in out:
		while num.has(livre):
			livre += 1
		r["num"] = livre
		num[livre] = true
	return out


## Uma escalação salva precisa conter uma vez cada titular e cada reserva.
static func valid_order(saved: Variant, count: int) -> Array:
	if not saved is Array or saved.size() != count:
		return range(count)
	var order := []
	var used := {}
	for value: Variant in saved:
		if not (value is int or value is float) or not is_finite(value) or value != int(value):
			return range(count)
		var i := int(value)
		if i < 0 or i >= count or used.has(i):
			return range(count)
		used[i] = true
		order.append(i)
	return order


## Os titulares que entram em quadra: a escolha do jogador, quando existe, sobre a base do esporte.
static func time(ev: Dictionary, p: Dictionary, n: int, craque: int, corpo: String) -> Array:
	var l := base(p, n, craque, corpo)
	var o: Array = p.get("escala", {}).get("o", [])
	if o.size() < n:
		return l
	var todos := l + banco(ev, p, corpo, l)
	var out: Array = []
	var usado := {}
	for i in n:
		var j := int(o[i])
		if j < 0 or j >= todos.size() or usado.has(j):
			return l                     # escolha antiga que não cabe mais neste elenco
		usado[j] = true
		out.append(todos[j])
	return out


## [n, craque, corpo] do esporte.
static func medidas(ev: Dictionary) -> Array:
	if str(ev.get("script", "")) == "volley":
		return [6, 1, "alto"]
	var k := str(ev["p"]["tipo"])
	var c: Dictionary = Basket.RULES[k] if Basket.RULES.has(k) else TeamSport.CFG[k]
	if str(ev["p"].get("modalidade", "campo")) in Five.RULES:
		c = Five.configure(c, str(ev["p"]["modalidade"]) == "areia")
	return [int(c["n"]), int(c["craque"]), str(c["corpo"])]


## Elenco inteiro (titulares de fábrica e depois o banco) para as telas.
static func elenco(ev: Dictionary, p: Dictionary) -> Array:
	var m := medidas(ev)
	var l := base(p, m[0], m[1], m[2])
	return l + banco(ev, p, m[2], l)


## Nota de 0 a 100 do atleta naquela função: pesa mais o que a função pede.
static func nota(p: Dictionary, func_: String) -> int:
	var w := Atributos.pesos(str(p.get("mod", "")))
	var f: Dictionary = Atributos.FUNCOES.get(func_, {})
	var soma := 0.0
	var peso := 0.0
	for k: String in p.get("atr", {}):
		var x := maxf(0.0, 0.6 * float(w.get(k, 0.0)) + 14.0 * float(f.get(k, 0.0)))
		soma += x * Atributos.v(p, k)
		peso += x
	var geral_ := float(p.get("forca", 0.6))
	return clampi(roundi(100.0 * (0.62 * soma / peso + 0.38 * geral_ if peso > 0.0 else geral_)), 1, 99)


## Média do time por setor: [[nome, nota], ...].
static func setores(ev: Dictionary, titulares: Array, forma: String) -> Array:
	var nomes := {"goleiro": "Gol", "defensor": "Defesa", "lateral": "Defesa", "meio": "Meio", "atacante": "Ataque"}
	if chave(ev) in ["basquete", "3x3"]:
		nomes = {"armador": "Armação", "ala": "Alas", "pivo": "Garrafão"}
	elif chave(ev) == "volei":
		nomes = {"armador": "Levantamento", "ala": "Ataque", "meio": "Bloqueio", "libero": "Defesa"}
	elif chave(ev) in ["handebol", "polo"]:
		nomes = {"goleiro": "Gol", "meio": "Armação", "atacante": "Pontas", "pivo": "Pivô"}
	var s := {}
	var ordem: Array = []
	for i in titulares.size():
		var f := funcao(ev, forma, i)
		var n: String = nomes.get(f, "Time")
		if not s.has(n):
			s[n] = [0.0, 0.0]
			ordem.append(n)
		s[n][0] += nota(titulares[i], f if f != "meio" or chave(ev) != "volei" else "pivo")
		s[n][1] += 1.0
	ordem.reverse()
	return ordem.map(func(n: String) -> Array: return [n, roundi(s[n][0] / s[n][1])])


static func geral(ev: Dictionary, titulares: Array, forma: String) -> int:
	var s := 0.0
	for i in titulares.size():
		s += nota(titulares[i], funcao(ev, forma, i))
	return roundi(s / maxi(1, titulares.size()))


## Melhor time do elenco: parte dos titulares de fábrica e troca dois a dois enquanto a soma das notas subir.
static func melhor(ev: Dictionary, todos: Array, forma: String) -> Array:
	var n: int = medidas(ev)[0]
	var tab: Array = []              # nota de cada um em cada vaga
	for v in n:
		var f := funcao(ev, forma, v)
		tab.append(todos.map(func(p: Dictionary) -> int: return nota(p, f)))
	var o := range(todos.size())
	var mudou := true
	while mudou:
		mudou = false
		for a in n:
			for b in range(a + 1, o.size()):
				var antes: int = tab[a][o[a]] + (tab[b][o[b]] if b < n else 0)
				var depois: int = tab[a][o[b]] + (tab[b][o[a]] if b < n else 0)
				if depois > antes:
					var t: int = o[a]
					o[a] = o[b]
					o[b] = t
					mudou = true
	return o.slice(0, n)


## Escolha guardada para uma prova e um país: {"o": ordem, "f": formação}.
static func guardada(ev: Dictionary, cod: String) -> Dictionary:
	return (Save.d.get("escala", {}) as Dictionary).get("%s|%s" % [ev["id"], cod], {})


static func guarda(ev: Dictionary, cod: String, ordem: Array, forma: String) -> void:
	if not Save.d.has("escala"):
		Save.d["escala"] = {}
	Save.d["escala"]["%s|%s" % [ev["id"], cod]] = {"o": ordem, "f": forma}
	Save.write()


## Formação de costume de cada seleção: os rivais não jogam todos do mesmo jeito.
static func costume(ev: Dictionary, cod: String) -> String:
	var l := formas(ev)
	return "" if l.is_empty() else str(l[absi(hash(cod + "forma")) % l.size()])
