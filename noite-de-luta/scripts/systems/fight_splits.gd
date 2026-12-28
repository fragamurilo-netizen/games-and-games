extends RefCounted
## Recortes das estatísticas (4.21.0): o que o total da carreira esconde. Momento recente contra a
## carreira, em que round as lutas acabam, cartel por estilo e por nível do adversário, quem luta
## parecido e a projeção de um encontro. Só lê o histórico: não grava nem sorteia.

const Stats := preload("res://scripts/systems/fighter_stats.gd")
const FAMILIES := {"trocacao": "Contra strikers", "agarrada": "Contra grapplers", "completa": "Contra completos"}
const RECENT := 5
## Medidas que definem o jeito de lutar, para achar quem é parecido.
const SHAPE := ["slpm", "acc", "sapm", "def", "td15", "tddef", "sub15", "ctrl15", "kd"]


## Todas as lutas dele com resultado, da mais velha para a mais nova.
static func log_of(w: GameWorld, f: Fighter) -> Array:
	return (PastFights.of(w, f) + f.history).filter(func(h: Dictionary) -> bool: return String(h.get("res", "")) in ["V", "D", "E"])


static func seconds(h: Dictionary) -> int:
	return maxi(1, 300 * maxi(0, int(h.get("round", 1)) - 1) + clampi(roundi(float(h.get("time", 0))), 0, 300))


## As últimas lutas com súmula, nas mesmas medidas da carreira. {} com menos de duas.
static func recent(f: Fighter, count := RECENT) -> Dictionary:
	var sum := [0, 0, 0, 0, 0, 0, 0, 0]
	var secs := 0
	var n := 0
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		var row: Variant = h.get("st")
		if not row is Array or (row as Array).size() < 8:
			continue
		for k in 8:
			sum[k] += int(row[k])
		secs += seconds(h)
		n += 1
		if n >= count:
			break
	if n < 2:
		return {}
	var mins := secs / 60.0
	return {"n": n, "slpm": sum[0] / mins, "acc": sum[0] / maxf(1.0, sum[1]), "sapm": sum[7] / mins, "dif": (sum[0] - sum[7]) / mins,
		"td15": sum[2] / (mins / 15.0), "ctrl15": sum[6] / (mins / 15.0), "kd": sum[5] / float(n)}


## Onde as lutas acabam: [[rótulo, vitórias, derrotas], ...], os rounds e a decisão.
static func endings(w: GameWorld, f: Fighter) -> Array:
	var out := [["1º round", 0, 0], ["2º round", 0, 0], ["3º round", 0, 0], ["4º ou 5º", 0, 0], ["Decisão", 0, 0]]
	for h: Dictionary in log_of(w, f):
		if h.res == "E":
			continue
		var at := 4 if String(h.get("method", "")).begins_with("DEC") else clampi(int(h.get("round", 1)) - 1, 0, 3)
		out[at][1 if h.res == "V" else 2] += 1
	return out


## Cartel por escola do adversário: {família: [v, d, e]}. Só quem ainda está no mundo.
static func by_family(w: GameWorld, f: Fighter) -> Dictionary:
	var out := {}
	for h: Dictionary in log_of(w, f):
		var o := w.fighter(int(h.get("opp", -1)))
		if o == null:
			continue
		var fam := Styles.family(o.base)
		if fam == "completa" and o.base2 != "":
			fam = Styles.family(o.base2)
		_count(out, fam, String(h.res))
	return out


## Cartel pelo nível do adversário na medida de hoje: "acima", "parelho" ou "abaixo" do dele.
static func by_level(w: GameWorld, f: Fighter) -> Dictionary:
	var out := {}
	for h: Dictionary in log_of(w, f):
		var o := w.fighter(int(h.get("opp", -1)))
		if o == null:
			continue
		var gap := o.level() - f.level()
		_count(out, "acima" if gap >= 3 else ("abaixo" if gap <= -3 else "parelho"), String(h.res))
	return out


## Cartel com cinturão em jogo e contra adversário ranqueado na época.
static func by_stage(w: GameWorld, f: Fighter) -> Dictionary:
	var out := {}
	for h: Dictionary in log_of(w, f):
		if bool(h.get("title", false)):
			_count(out, "cinturao", String(h.res))
		var r := int(h.get("opp_rank", -1))
		if r >= 0 and r <= 15:
			_count(out, "ranking", String(h.res))
	return out


static func _count(out: Dictionary, key: String, res: String) -> void:
	if not out.has(key):
		out[key] = [0, 0, 0]
	out[key][["V", "D", "E"].find(res)] += 1


## Quem luta parecido na categoria: [[id, semelhança de 0 a 1], ...]. Cada medida pesa pelo quanto
## ela varia entre os lutadores, para o controle em segundos não esconder o resto.
static func similar(rows: Dictionary, id: int, count := 3) -> Array:
	if not rows.has(id) or rows.size() < 4:
		return []
	var mean := {}
	var dev := {}
	for key: String in SHAPE:
		var total := 0.0
		for o: int in rows:
			total += float(rows[o][key])
		mean[key] = total / rows.size()
		var spread := 0.0
		for o: int in rows:
			spread += pow(float(rows[o][key]) - float(mean[key]), 2.0)
		dev[key] = maxf(0.0001, sqrt(spread / rows.size()))
	var list: Array = []
	for o: int in rows:
		if o == id:
			continue
		var gap := 0.0
		for key: String in SHAPE:
			gap += pow(clampf((float(rows[o][key]) - float(rows[id][key])) / float(dev[key]), -3.0, 3.0), 2.0)
		list.append([o, exp(-sqrt(gap / SHAPE.size()) * 0.55)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if is_equal_approx(a[1], b[1]) else a[1] > b[1])
	return list.slice(0, count)


## Os números que o encontro tende a produzir em 15 minutos, para cada um: golpes certos, quedas e
## controle. Cruza o que um faz com o que o outro permite, na régua da categoria. Não é previsão
## de resultado: é o ritmo que a carreira dos dois aponta.
static func project(a: Dictionary, b: Dictionary, rows: Dictionary) -> Array:
	var open := 0.0
	for id: int in rows:
		open += 1.0 - float(rows[id].tddef)
	open = maxf(0.12, open / maxf(1.0, rows.size()))
	var out: Array = []
	for pair: Array in [[a, b], [b, a]]:
		var me: Dictionary = pair[0]
		var foe: Dictionary = pair[1]
		var door := clampf((1.0 - float(foe.tddef)) / open, 0.35, 1.9)
		out.append({"strikes": (float(me.slpm) + float(foe.sapm)) * 0.5 * 15.0, "td": float(me.td15) * door, "ctrl": minf(600.0, float(me.ctrl15) * door)})
	# O tempo é um só: o controle de um tira golpes em pé dos dois.
	var held := clampf((float(out[0].ctrl) + float(out[1].ctrl)) / 900.0, 0.0, 0.8)
	for side: Dictionary in out:
		side.strikes = float(side.strikes) * (1.0 - held * 0.35)
	return out


## Onde a luta se decide: as maiores diferenças entre os dois, em posições da categoria.
## [[chave, lado que leva, distância de 0 a 1], ...]
static func edges(rows_a: Dictionary, a: int, rows_b: Dictionary, b: int, count := 3) -> Array:
	var list: Array = []
	for key: String in SHAPE:
		var gap := float(Stats.standing(rows_a, a, key).share) - float(Stats.standing(rows_b, b, key).share)
		if absf(gap) >= 0.15:
			list.append([key, 0 if gap > 0.0 else 1, absf(gap)])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[2] > y[2])
	return list.slice(0, count)
