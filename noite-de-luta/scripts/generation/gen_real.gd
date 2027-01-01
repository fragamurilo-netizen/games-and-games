class_name GenReal
extends RefCounted
## O gerador de lutadores medido contra a vida real (dados do UFC de 2016 a 2026: AgentMMA, ESPN
## e os rankings). Daqui saem a idade de quem está em cada degrau, o corpo (altura, envergadura e o
## peso de fora da balança) e o cartel, montado luta a luta como uma carreira de verdade: a
## estreia na idade do caminho de cada um, o começo contra gente mais fraca nos circuitos, a
## subida, o topo e, para o veterano, a queda. Os métodos de vitória seguem a categoria (o pesado
## nocauteia, o mosca e as mulheres vão para a decisão) e o jeito de lutar de cada um.
## `tools/gen_probe.gd` compara o mundo gerado com estes números.

## Altura média por categoria (UFC, ativos, 2026). Homens e mulheres.
const HEIGHT := {"M57": 167.7, "M61": 171.9, "M66": 174.2, "M70": 177.6, "M77": 182.7, "M84": 185.8, "M93": 189.1, "M120": 190.8,
	"F52": 160.6, "F57": 166.7, "F61": 170.8, "F66": 173.0}
## Envergadura menos altura, em média (no UFC a envergadura passa a altura: +3 no mosca, +6 no médio
## e no pesado; nas mulheres quase empata).
const APE := {"M57": 3.0, "M61": 3.8, "M66": 5.2, "M70": 4.4, "M77": 5.7, "M84": 6.3, "M93": 5.1, "M120": 6.3,
	"F52": 0.6, "F57": 2.1, "F61": 1.7, "F66": 2.0}
## Como acabam as lutas no UFC por categoria (2016-2026): [nocaute, finalização, decisão] em %.
const FINISH := {"M57": [23.7, 22.5, 52.9], "M61": [26.8, 17.5, 54.2], "M66": [30.9, 15.8, 52.8], "M70": [35.2, 17.8, 46.2],
	"M77": [34.4, 16.0, 48.4], "M84": [38.5, 18.1, 41.8], "M93": [47.0, 16.8, 34.5], "M120": [46.3, 12.9, 38.2],
	"F52": [14.9, 18.1, 66.4], "F57": [17.1, 19.5, 63.4], "F61": [19.5, 18.0, 62.0], "F66": [24.1, 17.2, 58.6]}

## Diferença de altura do país (cm), dentro da mesma categoria pesa pela metade: o holandês e o
## croata são compridos, o mexicano, o peruano e o filipino mais baixos e mais largos.
const NATION_HEIGHT := {"NED": 4.0, "SRB": 3.0, "CRO": 3.0, "BIH": 3.0, "LTU": 3.0, "ISL": 3.0, "SWE": 2.0, "GER": 2.0, "CZE": 2.0,
	"NOR": 2.0, "DEN": 2.0, "FIN": 1.5, "POL": 1.5, "UKR": 1.5, "BLR": 1.5, "RUS": 0.5, "NZL": 1.5, "AUS": 1.0, "CMR": 1.0, "NGA": 1.0,
	"SEN": 2.0, "COD": 1.0, "USA": 0.5, "ENG": 0.5, "IRL": 0.5, "CAN": 0.5, "FRA": 0.5, "BRA": -0.5, "MEX": -2.5, "PER": -3.0,
	"ECU": -2.5, "COL": -2.0, "VEN": -1.0, "BOL": -3.0, "JPN": -2.0, "KOR": -1.5, "CHN": -1.0, "THA": -2.5, "PHI": -3.0, "VIE": -3.0,
	"TPE": -1.5, "IND": -1.5, "KAZ": 0.0, "UZB": -0.5, "KGZ": -1.0, "TJK": -0.5, "GEO": 0.5}
## Envergadura a mais para quem tem origem africana (braço longo para a altura) e a menos para o
## leste da Ásia, em cm.
const NATION_APE := {"CMR": 3.0, "NGA": 3.0, "SEN": 3.0, "COD": 3.0, "GHA": 3.0, "ANG": 2.5, "JAM": 2.5, "RSA": 1.0, "DOM": 1.5,
	"PUR": 1.0, "CUB": 1.5, "JPN": -1.5, "KOR": -1.5, "CHN": -1.0, "THA": -0.5, "VIE": -1.5, "TPE": -1.5, "PHI": -1.0}

## Idade da estreia no profissional por caminho até o MMA: [média, desvio].
const DEBUT := {"academia": [22.0, 1.8], "prodigio": [19.3, 1.0], "rua": [21.5, 2.0], "selecao": [24.3, 1.8],
	"universitario": [23.6, 1.2], "estadio": [24.5, 2.2], "faixa_preta": [24.0, 2.2], "tardio": [26.5, 1.8]}


static func division_wt(div: String) -> float:
	return float(DataDB.division(div).get("wt", 0.5))


## Idade de quem está num nível. No UFC, o top 15 tem 32 anos em média (30 no mosca, 33 no
## pesado); o meio da tabela tem 30; embaixo, os circuitos misturam garotos e veteranos que
## nunca subiram. A cauda vai para cima: tem lutador de 38 no ranking, mas quase ninguém de 22.
static func age_for(rng: RandomNumberGenerator, level: float, div: String, fem: bool) -> int:
	var wt := division_wt(div)
	var el := clampf((level - 50.0) / 34.0, 0.0, 1.0)
	var mean := 27.2 + 4.2 * el + (wt * 2.6 if not fem else 0.8)
	var z := rng.randfn(0.0, 1.0)
	var a := mean + z * (3.6 if z < 0.0 else 4.4)
	# Ninguém chega à elite sem estrada: o nível alto pede anos de luta.
	var lo := 20.0 + clampf((level - 58.0) / 4.5, 0.0, 6.0)
	return clampi(int(round(a)), int(lo), 40)


## Altura, envergadura, canhoto e o peso de fora da balança, pela categoria, pelo país e por um
## pouco de sorte. Quem é alto para a categoria anda mais pesado e corta mais.
static func body(f: Fighter, rng: RandomNumberGenerator, div: String, known_height: int = 0) -> void:
	var fem := f.is_female()
	var hmean := float(HEIGHT.get(div, 176.0)) + 0.3 * float(NATION_HEIGHT.get(f.nation, 0.0))
	var sd := 4.8 if fem else (6.3 if div == "M120" else 5.4)
	# O peso segura a altura: no meio-médio quase ninguém passa de 1,91 m.
	var z := clampf(rng.randfn(0.0, 1.0), -2.2, 2.0)
	f.height_cm = int(round(clampf(hmean + z * sd, float(HEIGHT.get(div, 176.0)) - 14.0, float(HEIGHT.get(div, 176.0)) + 13.0)))
	if known_height > 0:
		f.height_cm = known_height
		z = clampf((known_height - hmean) / sd, -2.2, 2.0)
	var ape := float(APE.get(div, 3.0)) + 0.5 * float(NATION_APE.get(f.nation, 0.0))
	var ape_sd := 4.6 if fem else 5.6
	var dape := clampf(rng.randfn(0.0, ape_sd), -2.45 * ape_sd, 2.3 * ape_sd)
	f.reach_cm = f.height_cm + clampi(roundi(ape + dape), -15, 25)
	var d := DataDB.division(div)
	var limit := float(d.get("limit_kg", 70.0))
	if div == "M120":
		# Pesados naturais e atletas que chegam acima do teto coexistem na mesma divisão.
		f.natural_kg = snappedf(clampf(112.0 + z * 4.1 + rng.randfn(0.0, 6.3), 94.0, 129.0), 0.1)
	else:
		var avg := 0.095 if fem else (0.09 if div == "M93" else 0.111)
		var pct := avg + 0.014 * z + rng.randfn(0.0, 0.028)
		f.natural_kg = snappedf(limit * (1.0 + clampf(pct, 0.01, 0.2)), 0.1)
	# Canhoto: 1 em cada 5 no UFC; mais entre quem veio do boxe e da trocação.
	var fam := Styles.family(f.base)
	f.southpaw = rng.randf() < (0.24 if fam == "trocacao" else 0.18)


## Quanto o país pesa em cada categoria: o mexicano, o japonês e o filipino nas leves, o croata,
## o holandês e o camaronês nas pesadas (o russo sobe para o meio-médio e o meio-pesado).
static func size_mult(sz: float, wt: float) -> float:
	if sz == 0.0 or wt < 0.0:
		return 1.0
	return exp(sz * 1.7 * (wt - 0.45))


## Lutas profissionais que alguém dessa idade já tem nos circuitos. Conferido em cards do LFA, no
## Contender Series e em listas de promessas (2023 a 2026): aos 22 ou 23 anos, 3 a 10 lutas; aos
## 25, de 8 a 10; aos 28, quase sempre 8 ou mais. Quem chega de outro esporte estreia depois.
static func road(age: int, kind: String, fem: bool) -> int:
	var late := kind in ["selecao", "universitario", "estadio", "faixa_preta", "tardio"]
	var n := (age - 21) * 0.95 if late else (age - 20) * 1.15
	return clampi(roundi(n * (0.78 if fem else 1.0)), 1, 9 if late else 12)


## Um cartel que ainda deixa alguém em atividade. Com 0-4 aos 30 ou 1-4 aos 28 ninguém é mais
## chamado, e quem está no nível de assinar contrato venceu mais do que perdeu.
static func credible(rec: Dictionary, floor_n: int, level: float, age: int) -> bool:
	var w := int(rec.w)
	var l := int(rec.l)
	if w + l < floor_n:
		return false
	if age >= 23 and l >= w + 2 and w + l < 12:
		return false
	var share := float(w) / maxf(1.0, w + l)
	return share >= (0.60 if level >= 58.0 else (0.50 if level >= 51.0 else 0.38)) or w + l <= 2


## Atleta gerado: a mesma carreira, sorteada de novo enquanto a idade e o número de lutas não
## combinarem. Um em cada doze vindos da seleção ou da faculdade ainda é exceção de verdade: o
## campeão de outro esporte que estreou tarde, invicto e com poucas lutas (Richie Lewis, 4-0 aos 28).
static func career(f: Fighter, rng: RandomNumberGenerator, level: float, age: int, path: String, generated: bool = false, capacity: int = 46) -> Dictionary:
	if not generated:
		return _career(f, rng, level, age, path, false, capacity)
	var kind := path.split(":")[0] if path != "" else "academia"
	var floor_n := mini(road(age, kind, f.is_female()), capacity)
	var star := kind in ["selecao", "universitario"] and age >= 25 and level >= 60.0 and rng.randf() < 0.08
	if star:
		floor_n = 3
	var best := {}
	var top := -INF
	for attempt in 9:
		var c := _career(f, rng, level, age, path, true, capacity, 0 if star else floor_n)
		var rec: Dictionary = c.record
		if credible(rec, floor_n, level, age) and (not star or int(rec.l) == 0 or int(rec.w) >= 7):
			return c
		var score := float(mini(int(rec.w) + int(rec.l), floor_n)) + 6.0 * (int(rec.w) - int(rec.l)) / maxf(1.0, int(rec.w) + int(rec.l))
		if score > top:
			top = score
			best = c
	return best


## O cartel, luta a luta. Devolve {record, streak, debut, last5} e deixa o resto com quem chamou.
## `level`: o nível de hoje; `path`: o caminho até o MMA (de onde vem a idade da estreia).
static func _career(f: Fighter, rng: RandomNumberGenerator, level: float, age: int, path: String, generated: bool, capacity: int, floor_n: int = 0) -> Dictionary:
	var fem := f.is_female()
	var kind := path.split(":")[0] if path != "" else "academia"
	var dd: Array = DEBUT.get(kind, DEBUT["academia"])
	var debut := float(dd[0]) + rng.randfn(0.0, float(dd[1])) + (0.8 if fem else 0.0)
	# Ninguém chega à elite com cinco lutas: o nível alto pede estrada (e puxa a estreia para trás).
	var min_years := maxf(0.0, (level - 60.0) / 2.2) / (2.9 * (0.82 if fem else 1.0))
	debut = minf(debut, float(age) - min_years)
	var floor_age := 18.0
	if generated:
		# A experiência vem de outras modalidades. Não inventar anos de MMA
		# antes da fase universitária, da faixa ou da mudança de esporte.
		floor_age = float({"tardio": 23, "universitario": 22, "faixa_preta": 21, "selecao": 20, "estadio": 20}.get(kind, 18))
		# Tempo de estrada para o número de lutas da idade, com duas ou três por ano.
		debut = minf(debut, float(age) - floor_n / (2.5 * (0.82 if fem else 1.0)))
	debut = clampf(debut, floor_age, maxf(floor_age, float(age) - 0.3))
	var years := maxf(0.3, float(age) - debut + rng.randf())
	# O auge: a idade em que ele foi (ou vai ser) o melhor que pode. Passou dela, o nível de hoje
	# já é a queda, e o auge foi mais alto.
	var peak_lvl := level
	if age > f.peak_age:
		peak_lvl = level + float(age - f.peak_age) * rng.randf_range(0.7, 1.6)
	# Na estreia ele era bem menos; o prodígio e o atleta de seleção já chegam prontos.
	var start := minf(level, 41.0 + rng.randf_range(0.0, 9.0) + (6.0 if kind in ["selecao", "universitario", "estadio", "faixa_preta"] else 0.0) + (3.0 if kind == "prodigio" else 0.0))
	var t_peak := maxf(0.5, float(f.peak_age) - debut)
	# Ritmo: 3 a 4 lutas por ano no começo, 2 depois; elas lutam menos; e cada carreira tem pausas
	# (lesão, contrato, filho, faculdade).
	var talent := clampf((level - 57.0) / 26.0, -0.5, 1.0) * 10.5
	var lvl_t := 0.0
	var t := 0.0
	var out: Array = []
	var rec := {"w": 0, "l": 0, "d": 0, "nc": 0, "ko_w": 0, "sub_w": 0, "dec_w": 0, "ko_l": 0, "sub_l": 0, "dec_l": 0}
	var fin: Array = FINISH.get(f.division, [33.0, 17.0, 50.0])
	var style := _style_tilt(f, level)
	var pace_k := (0.82 if fem else 1.0) * rng.randf_range(0.8, 1.2)
	while t < years and out.size() < capacity:
		# Nível naquela altura da carreira.
		if t <= t_peak:
			lvl_t = lerpf(start, peak_lvl, pow(clampf(t / t_peak, 0.0, 1.0), 0.8))
		else:
			lvl_t = lerpf(peak_lvl, level, clampf((t - t_peak) / maxf(0.5, years - t_peak), 0.0, 1.0))
		# Adversário: no começo, o empresário escolhe (o famoso cartel "inflado" dos circuitos); depois
		# vem gente do mesmo tamanho; o veterano em queda vira degrau para quem está subindo.
		# Quem chegou longe foi quase sempre melhor do que quem estava na frente no caminho.
		var pad := lerpf(9.0, 1.0, clampf(t / 3.5, 0.0, 1.0)) + talent
		if t > t_peak and age > f.peak_age:
			pad = talent * 0.6 - 2.0
		var opp := lvl_t - pad + rng.randfn(0.0, 6.0)
		var gap := lvl_t - opp
		var p_win := 1.0 / (1.0 + exp(-gap / 5.5))
		var r := rng.randf()
		if r < 0.011:
			rec["d"] += 1
			out.append("E")
		elif r < 0.016:
			rec["nc"] += 1
			out.append("SR")
		elif rng.randf() < p_win:
			var m := _method(rng, fin, style, gap, true)
			rec[m + "_w"] += 1
			rec["w"] += 1
			out.append("V")
		else:
			var m2 := _method(rng, fin, style, -gap, false)
			rec[m2 + "_l"] += 1
			rec["l"] += 1
			out.append("D")
		# Quem perde muito mais do que ganha para de ser chamado: some dos cartazes por um tempo.
		if int(rec["l"]) - int(rec["w"]) >= 5 and t > 3.0 and rng.randf() < 0.5:
			break
		var tail := 0
		for i in range(out.size() - 1, -1, -1):
			if String(out[i]) != "D":
				break
			tail += 1
		if tail >= 4 and rng.randf() < 0.55:
			break
		var per_year := (3.4 if t < 3.0 else 2.3) * pace_k
		var interval := maxf(0.12, 1.0 / per_year + rng.randfn(0.0, 0.08))
		if generated and debut + t < 25.0:
			# Preparação mais longa depois de derrota, sobretudo em sequência.
			interval = maxf(interval, (10.0 if tail == 0 else 15.0 + mini(3,tail) * 2.0) / 52.0)
		t += interval
		if rng.randf() < 0.07:
			t += rng.randf_range(0.5, 1.6) # a pausa: lesão, contrato, a vida
	if out.is_empty():
		out.append("V")
		rec["w"] += 1
		rec["dec_w"] += 1
	# Sequência atual: o que se repete a partir da última luta (empate e sem resultado zeram).
	var last := String(out[out.size() - 1])
	var run := 0
	for i in range(out.size() - 1, -1, -1):
		if String(out[i]) != last:
			break
		run += 1
	var streak := run if last == "V" else (-run if last == "D" else 0)
	return {"record": rec, "streak": streak, "debut": int(debut), "seq": out}


## O jeito de lutar puxa o método: quem bate forte nocauteia, o faixa-preta finaliza, o de muito
## fôlego e pouca pancada vence nos pontos. Medido contra o próprio nível (não contra o mundo):
## o pancadeiro dos circuitos nocauteia tanto quanto o da elite.
static func _style_tilt(f: Fighter, level: float) -> Dictionary:
	var strike := (f.a("maos") + f.a("chutes")) / 2.0
	var ko := (f.a("potencia") - level) / 16.0 + (strike - level) / 30.0
	var sub := (f.a("finalizacao") - level) / 13.0 + (f.a("por_cima") - level) / 40.0
	var dec := (f.a("cardio") - level) / 30.0 + (f.a("qi") - level) / 40.0 - maxf(ko, 0.0) * 0.25
	var chin := (f.a("queixo") - 60.0) / 18.0
	var subdef := (f.a("def_finalizacao") - level) / 14.0
	return {"ko": clampf(ko, -1.4, 1.6), "sub": clampf(sub, -1.6, 1.8), "dec": clampf(dec, -1.0, 1.0),
		"chin": clampf(chin, -1.6, 1.6), "subdef": clampf(subdef, -1.4, 1.4)}


## Método de uma luta. `gap`: quanto o vencedor era melhor (luta desigual acaba antes do fim).
## Nos circuitos as lutas acabam mais cedo do que no UFC.
static func _method(rng: RandomNumberGenerator, fin: Array, st: Dictionary, gap: float, won: bool) -> String:
	var close := exp(-absf(gap) / 7.0)
	var pk := float(fin[0])
	var ps := float(fin[1])
	var pd := float(fin[2]) * lerpf(0.55, 1.0, close)
	if won:
		pk *= exp(float(st["ko"]))
		ps *= exp(float(st["sub"]))
		pd *= exp(float(st["dec"]))
	else:
		# Perdeu: o queixo decide o nocaute, a defesa de finalização a finalização.
		pk *= exp(-float(st["chin"]))
		ps *= exp(-float(st["subdef"]))
	var x := rng.randf() * (pk + ps + pd)
	if x < pk:
		return "ko"
	if x < pk + ps:
		return "sub"
	return "dec"
