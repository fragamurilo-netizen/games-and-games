extends RefCounted
## Fighter Stats (3.99): as medidas de cada lutador e onde ele fica entre os profissionais da
## categoria. Lê os totais de `CareerStats`; não sorteia nem grava nada além do que ele já guarda.

const Watch := preload("res://scripts/systems/form_watch.gd")
## chave: [nome, formato, sentido (1 mais é melhor, -1 menos é melhor), nome curto].
const METRICS := {
	"slpm": ["Golpes certos por minuto", "dec", 1, "Golpes por minuto"],
	"acc": ["Precisão dos golpes", "pct", 1, "Precisão"],
	"sapm": ["Golpes sofridos por minuto", "dec", -1, "Golpes sofridos"],
	"def": ["Defesa de golpes", "pct", 1, "Defesa"],
	"dif": ["Saldo de golpes por minuto", "sig", 1, "Saldo de golpes"],
	"kd": ["Knockdowns por luta", "dec", 1, "Knockdowns"],
	"kdt": ["Knockdowns sofridos por luta", "dec", -1, "Knockdowns sofridos"],
	"td15": ["Quedas a cada 15 min", "dec", 1, "Quedas"],
	"tdacc": ["Precisão das quedas", "pct", 1, "Precisão das quedas"],
	"tddef": ["Defesa de quedas", "pct", 1, "Defesa de quedas"],
	"tds15": ["Quedas sofridas a cada 15 min", "dec", -1, "Quedas sofridas"],
	"sub15": ["Finalizações tentadas a cada 15 min", "dec", 1, "Finalizações tentadas"],
	"ctrl15": ["Controle a cada 15 min", "time", 1, "Controle"],
	"win": ["Aproveitamento", "pct", 1, "Aproveitamento"],
	"fin": ["Vitórias por nocaute ou finalização", "pct", 1, "Vitórias sem decisão"],
	"dur": ["Derrotas só por decisão", "pct", 1, "Resistência"],
	"avg_t": ["Tempo médio de luta", "time", 0, "Tempo médio"],
}
const STRIKING := ["slpm", "acc", "sapm", "dif", "def", "kd", "kdt"]
const GRAPPLING := ["td15", "tdacc", "tddef", "tds15", "sub15", "ctrl15"]
const CAREER := ["win", "fin", "dur", "avg_t"]
## As pontas do hexágono: volume, precisão e defesa em pé; queda, finalização e defesa no chão.
const WHEEL := [["slpm", "Volume"], ["acc", "Precisão"], ["def", "Defesa"], ["td15", "Quedas"], ["sub15", "Finalização"], ["tddef", "Def. de quedas"]]
## Com menos lutas que isto um lutador não entra na lista da categoria: uma luta só dá 100% de tudo.
const MIN_BOUTS := 3


static func values(f: Fighter) -> Dictionary:
	var r := CareerStats.rates(f)
	var st := CareerStats.ensure(f)
	var rec := f.record
	var wins := int(rec["w"])
	r["kdt"] = float(st["kdt"]) / float(maxi(1, int(st["n"])))
	r["dif"] = float(r["slpm"]) - float(r["sapm"])
	r["tds15"] = float(st["otd"]) / maxf(1.0, float(st["t"])) * 900.0
	# Quem nunca perdeu não foi parado: conta como resistência inteira.
	var losses := int(rec["l"])
	r["dur"] = float(int(rec["dec_l"])) / float(losses) if losses > 0 else 1.0
	r["win"] = float(wins) / float(maxi(1, f.fights()))
	r["fin"] = float(int(rec["ko_w"]) + int(rec["sub_w"])) / float(maxi(1, wins))
	return r


static func text(key: String, v: float) -> String:
	match String((METRICS[key] as Array)[1]):
		"pct":
			return Fmt.percent(v)
		"time":
			return Fmt.elapsed(v)
		"sig":
			return ("+" if v > 0.004 else "") + Fmt.dec(v, 2)
	return Fmt.dec(v, 2)


## É do elenco da liga principal (o ranking lista também quem luta fora dela).
static func in_league(w: GameWorld, f: Fighter) -> bool:
	return not f.retired and Watch.home(w, f)


## Os números dos profissionais em atividade na categoria: {id: valores}. `league` fica só com quem
## é do elenco da liga: contra o mundo inteiro, com os circuitos pequenos, todo ranqueado parece
## igual. `keep` entra sempre (o lutador da tela, mesmo com poucas lutas ou aposentado).
static func table(w: GameWorld, div: String, keep: Array = [], league := false) -> Dictionary:
	var out := {}
	for f: Fighter in w.in_division(div):
		if f.is_pro() and f.fights() >= MIN_BOUTS and (not league or in_league(w, f)):
			out[f.id] = values(f)
	for f: Fighter in keep:
		if f != null and not out.has(f.id) and f.is_pro() and f.fights() > 0:
			out[f.id] = values(f)
	return out


## Onde ele fica: {pos, of, share (0 pior, 1 melhor), mean (a média da categoria na mesma régua)}.
static func standing(rows: Dictionary, id: int, key: String) -> Dictionary:
	if not rows.has(id):
		return {}
	var sense := int((METRICS[key] as Array)[2])
	if sense == 0:
		sense = 1
	var mine := float(rows[id][key]) * sense
	var sum := 0.0
	var better := 0
	var worse := 0
	for other: int in rows:
		var v := float(rows[other][key]) * sense
		sum += v
		if v > mine + 0.00001:
			better += 1
		elif v < mine - 0.00001:
			worse += 1
	var avg := sum / rows.size()
	var under := 0
	for other: int in rows:
		if float(rows[other][key]) * sense < avg:
			under += 1
	var span := float(maxi(1, rows.size() - 1))
	return {"pos": better + 1, "of": rows.size(), "share": clampf(worse / span, 0.0, 1.0) if rows.size() > 1 else 1.0,
		"mean": clampf(under / span, 0.0, 1.0)}


## A categoria do melhor para o pior numa medida: [id, ...].
static func order(rows: Dictionary, key: String) -> Array:
	var sense := int((METRICS[key] as Array)[2])
	if sense == 0:
		sense = 1
	var ids := rows.keys()
	ids.sort_custom(func(a: int, b: int) -> bool:
		var x := float(rows[a][key]) * sense
		var y := float(rows[b][key]) * sense
		return a < b if is_equal_approx(x, y) else x > y)
	return ids


## Quem leva a melhor numa medida: 0 o primeiro, 1 o segundo, -1 quando dá no mesmo ou não se compara.
static func winner(key: String, a: float, b: float) -> int:
	var sense := int((METRICS[key] as Array)[2])
	if sense == 0 or text(key, a) == text(key, b):
		return -1
	return 0 if a * sense > b * sense else 1


## Com quem a tela sugere comparar: o próximo adversário, o campeão e os quinze do ranking.
static func rivals(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var next := Camp.bout_of(w, f)
	if next != null:
		out.append(next.b if next.a == f.id else next.a)
	out.append(int(w.champions.get(f.division, -1)))
	out.append_array((w.rankings.get(f.division, []) as Array).slice(0, 15))
	var seen := {f.id: true}
	var list: Array = []
	for id: int in out:
		var o := w.fighter(id)
		if o == null or seen.has(id) or not o.is_pro() or o.fights() <= 0:
			continue
		seen[id] = true
		list.append(o)
	return list
