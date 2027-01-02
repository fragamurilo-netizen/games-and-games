class_name PastFights
extends RefCounted
## As lutas de antes do jogo: o cartel com que cada lutador chega (`Fighter.record` menos o que já
## está em `history`) vira uma lista de lutas com adversário, evento, data, método e round.
##
## As últimas, na liga, são de verdade: vêm de `LeaguePast` (adversário que existe no mundo, a
## mesma luta nos dois lados, cinturão com linhagem). O que vem antes delas, nos circuitos
## regional e continental, sai sempre igual da semente do lutador e não vai para o save; ali os
## adversários sem ID abrem uma ficha daquela noite, com o nome e o cartel da época. O que amarra a data e a sequência é o que ele tinha ao estrear no jogo (`pre_week`,
## `pre_streak`, guardados na primeira luta dentro do jogo).
##
## Cada item tem as mesmas chaves de `Fighter.history` mais `past` (true) e `opp_rec`; `opp` é o
## id do adversário nas lutas da liga e -1 nas outras.

const Archive := preload("res://scripts/systems/fight_archive.gd")
const KO_HOW := ["direto", "gancho", "cruzado", "uppercut", "overhand", "chute alto", "joelhada", "cotovelada", "joelhada voadora"]
const SUB_W := {"mata_leao": 30, "guilhotina": 18, "chave_braco": 16, "triangulo": 12, "kimura": 7, "katagatame": 6, "darce": 4, "americana": 3, "chave_calcanhar": 3, "anaconda": 1}

## Sem luta na liga (as do UFC de verdade começam em 1993, bem antes da semana -900).
const NONE := -99999

static var _cache: Dictionary = {}
static var _raw_cache: Dictionary = {}


## Quantas lutas ele tinha antes do jogo, por resultado e método.
static func counts(f: Fighter) -> Dictionary:
	var c := {"ko_w": int(f.record["ko_w"]), "sub_w": int(f.record["sub_w"]), "dec_w": int(f.record["dec_w"]),
		"ko_l": int(f.record["ko_l"]), "sub_l": int(f.record["sub_l"]), "dec_l": int(f.record["dec_l"]),
		"d": int(f.record["d"]), "nc": int(f.record.get("nc", 0))}
	for h: Dictionary in f.history:
		var res := String(h.get("res", ""))
		var m := String(h.get("method", ""))
		var kind := "ko" if m in ["KO", "TKO"] else ("sub" if m == "FIN" else "dec")
		if res == "V":
			c[kind + "_w"] -= 1
		elif res == "D":
			c[kind + "_l"] -= 1
		elif res == "E":
			c["d"] -= 1
		else:
			c["nc"] -= 1
	for k: String in c:
		c[k] = maxi(0, int(c[k]))
	return c


static func total(f: Fighter) -> int:
	var n := 0
	var c := counts(f)
	for k: String in c:
		n += int(c[k])
	return n


## A lista, da mais antiga para a mais nova.
static func of(w: GameWorld, f: Fighter) -> Array:
	if f == null or f.fights() <= f.history.size():
		return []
	var c := counts(f)
	var key := "%d|%s|%d|%d|%d|%d|%d|%d" % [f.id, str(c.values()), f.pre_week, f.last_fight_week if f.history.is_empty() else 0, f.history.size(),
		w.get_instance_id(), w.league_past.size(), LeaguePast.rev]
	if f.vida.has("espelho"):
		key += "/espelho"
	var hit: Dictionary = _cache.get(f.id, {})
	if String(hit.get("key", "")) == key:
		return hit["list"]
	var list := _build(w, f, c, true)
	if _cache.size() > 400:
		_cache.clear()
	_cache[f.id] = {"key": key, "list": list}
	return list


## A mesma lista sem o cartel dos adversários da liga (é dela que esse cartel sai).
static func without_opponent_records(w: GameWorld, f: Fighter) -> Array:
	if f == null or f.fights() <= f.history.size():
		return []
	var c := counts(f)
	var key := "%d|%s|%d|%d|%d|%d|%d|%d" % [f.id, str(c.values()), f.pre_week, f.last_fight_week if f.history.is_empty() else 0, f.history.size(),
		w.get_instance_id(), w.league_past.size(), LeaguePast.rev]
	if f.vida.has("espelho"):
		key += "/espelho"
	var hit: Dictionary = _raw_cache.get(f.id, {})
	if String(hit.get("key", "")) == key:
		return hit["list"]
	var list := _build(w, f, c, false)
	if _raw_cache.size() > 800:
		_raw_cache.clear()
	_raw_cache[f.id] = {"key": key, "list": list}
	return list


## A última luta dele, de dentro ou de antes do jogo ({} se nunca lutou).
static func last(w: GameWorld, f: Fighter) -> Dictionary:
	if not f.history.is_empty():
		return f.history.back()
	var l := of(w, f)
	return {} if l.is_empty() else l.back()


static func _rng(f: Fighter, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d:%d:%d:passado" % [f.id, f.face_seed, salt])
	return r


static func _build(w: GameWorld, f: Fighter, c0: Dictionary, rec: bool) -> Array:
	var pro := Archive.documented(w, f)
	if not pro.is_empty():
		var published := []
		for bout: Array in pro:
			var line := RealBouts.entry(w, f, bout)
			var rival := Archive.fighter(w, String(bout[9]))
			if rival != null and rival != f:
				line.opp = rival.id
				line.opp_name = rival.display_name()
				line.opp_nation = rival.nation
			published.append(line)
		return published
	var rng := _rng(f, 0)
	# 0. As últimas, na liga, são de verdade; o resto do cartel fica para os circuitos de antes.
	# Atleta do Mundo real com lutas no UFC: valem as de verdade, com data, adversário e evento.
	var ufc: Array = RealBouts.before_game(w, f)
	var lp: Array = LeaguePast.of(w, f) if ufc.is_empty() else []
	var c := c0.duplicate()
	var lres: Array = []
	for b: Array in ufc:
		lres.append(String(b[1]))
		var bk := RealBouts.count_key(b)
		c[bk] = maxi(0, int(c[bk]) - 1)
	for e: Array in lp:
		var rk := LeaguePast.result_for(e, f.id)
		lres.append(String(rk[0]))
		var key := ("d" if rk[0] == "E" else "nc") if rk[0] in ["E", "SR"] else String(rk[1]) + ("_w" if rk[0] == "V" else "_l")
		c[key] = maxi(0, int(c[key]) - 1)
	# 1. Os resultados, embaralhados, com o fim acertado pela sequência com que ele chegou.
	var outs: Array = []
	for k: String in ["ko_w", "sub_w", "dec_w"]:
		for i in int(c[k]):
			outs.append(["V", k.left(k.length() - 2)])
	for k: String in ["ko_l", "sub_l", "dec_l"]:
		for i in int(c[k]):
			outs.append(["D", k.left(k.length() - 2)])
	for i in int(c["d"]):
		outs.append(["E", "dec"])
	for i in int(c["nc"]):
		outs.append(["SR", "nc"])
	var n := outs.size()
	var n0 := n + lres.size()
	# Quem passou pela liga e voltou para os circuitos: as últimas `after` são depois dela.
	var end_total := f.last_fight_week if f.history.is_empty() else f.pre_week
	var after := 0
	var l_end := int((lp.back() as Array)[0]) if not lp.is_empty() else NONE
	var l_start := int((lp[0] as Array)[0]) if not lp.is_empty() else NONE
	if not ufc.is_empty():
		l_start = RealBouts.week_of(String((ufc[0] as Array)[0]))
		l_end = RealBouts.week_of(String((ufc.back() as Array)[0]))
		# Só lutou fora depois do UFC quem saiu de lá há mais de um ano.
		if end_total < l_end + 52:
			end_total = l_end
	if l_end > NONE and end_total > -900 and l_end < end_total:
		after = mini(LeaguePast.after_count(f, f.pre_streak if not f.history.is_empty() else f.streak, n0), n)
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Array = outs[i]
		outs[i] = outs[j]
		outs[j] = tmp
	# Derrota pesa mais no começo e no fim da carreira; quem chega em alta ganhou as últimas.
	var streak := f.pre_streak if not f.history.is_empty() else f.streak
	if n > 0 and (f.history.is_empty() or f.pre_week > -900):
		if lres.is_empty() or after > 0:
			_fix_tail(outs, streak)
		elif streak != 0:
			# A sequência começa nas lutas da liga; se elas todas fazem parte dela, o fim daqui continua.
			var want := "V" if streak > 0 else "D"
			var run := 0
			for i in range(lres.size() - 1, -1, -1):
				if String(lres[i]) != want:
					break
				run += 1
			if run == lres.size():
				if run < absi(streak):
					_fix_tail(outs, (absi(streak) - run) * signi(streak))
				else:
					_end_not(outs, want)
	# 2. Até onde ele chegou antes da liga (regional, continental).
	var wins := int(c["ko_w"]) + int(c["sub_w"]) + int(c["dec_w"])
	var rate := float(wins) / float(maxi(1, n))
	var peak := 0
	if l_start > NONE or (wins >= 9 and rate >= 0.7):
		peak = 2
	elif wins >= 5 and rate >= 0.55:
		peak = 1
	# 3. As datas, de trás para a frente, terminando um pouco antes da estreia na liga.
	var end_w := end_total
	if l_start > NONE:
		end_w = l_start - rng.randi_range(10, 24)
	elif end_w < -900:
		end_w = (int((f.history[0] as Dictionary).get("week", 0)) if not f.history.is_empty() else w.week) - rng.randi_range(8, 22)
	var nb := n - after
	var gaps: Array = []
	var span := 0
	for i in maxi(0, nb - 1):
		var g := rng.randi_range(11, 26)
		if rng.randf() < 0.12:
			g += rng.randi_range(14, 40)
		gaps.append(g)
		span += g
	# Ninguém estreia no profissional antes dos 18.
	var w18 := _week_of_age(f, 18)
	if nb > 1 and end_w - span < w18:
		var k := maxf(0.2, float(maxi(nb * 5, end_w - w18)) / float(span))
		for i in gaps.size():
			gaps[i] = maxi(4, int(float(gaps[i]) * k))
	var weeks: Array = []
	weeks.resize(n)
	var wk := end_w
	for i in range(nb - 1, -1, -1):
		weeks[i] = wk
		if i > 0:
			wk -= int(gaps[i - 1])
	if after > 0:
		var l_last := l_end
		for j in after:
			weeks[nb + j] = l_last + int(round(float(j + 1) * float(end_total - l_last) / float(after)))
	# Estreia simulada no gerador. A cronologia de ambas as fichas da liga
	# é compartilhada e não pode ser movida. Só distribuir a fase regional.
	if f.vida.has("estreia_mma") and nb > 1 and not RealWorld.is_real_fighter(f) and not History.is_pre_game(w, f):
		var debut := first_week(f, int(f.vida.estreia_mma))
		if end_w - debut >= nb - 1:
			var width := end_w - debut - (nb - 1)
			var total := 0
			for i in nb - 1:
				total += int(gaps[i])
			var elapsed := 0
			for i in nb - 1:
				weeks[i] = debut + i + roundi(float(width) * elapsed / maxi(1, total))
				elapsed += int(gaps[i])
	# 4. Cada luta.
	var fem := f.is_female()
	var used := {f.display_name(): true}
	var fresh := w.event_counters.has(NameGenerator.MARK)
	var confed := String(DataDB.nation(f.nation).get("confed", "UEFA"))
	var cont := String((DataDB.mma()["continental"] as Dictionary).get(confed, "Circuito Continental"))
	var pats: Array = DataDB.mma()["regional_patterns"]
	var home := f.city if f.city != "" else DataDB.nation_name(f.nation)
	var list: Array = []
	for i in n:
		var res := String(outs[i][0])
		var kind := String(outs[i][1])
		var p := float(i) / float(maxi(1, nb))
		var tier := 0
		if i >= nb:
			tier = 1 if rng.randf() < 0.6 else 0
		elif peak == 2:
			tier = 1 if p >= 0.3 else 0
		elif peak == 1:
			tier = 1 if p >= 0.5 else 0
		var h := how(rng, res, kind, 3)
		if res == "V" and kind in ["ko", "sub"] and RealRep.of(f).get("treino", false):
			FighterGenerator.Circuit.finish_detail(f, h, i)
		# Adversário: no começo, gente da terra; mais para cima, do mundo todo.
		var nat := f.nation if rng.randf() < [0.78, 0.4][tier] else FighterGenerator.pick_nation(rng, fem)
		var origin := NameGenerator.pick_origin(rng, nat, fem)
		var nm := NameGenerator.generate(rng, String(origin["c"]), used, fem, null, nat if fresh or f.vida.has("estreia_mma") else "",
			NameGenerator.recall(w, {"eth": origin.eth, "born": f.birth_year}, true))
		var opp_name := (String(nm["last"]) + " " + String(nm["first"])) if bool(nm.get("family_first", false)) else (String(nm["first"]) + " " + String(nm["last"]))
		var o_w := maxi(0, int(float(i) * rng.randf_range(0.55, 1.15)) + rng.randi_range(0, 3) + tier * 2)
		var o_l := int(float(o_w) * rng.randf_range(0.08, 0.6)) + (rng.randi_range(0, 2) if tier == 0 else 0)
		# Evento.
		var week_i := int(weeks[i])
		var ev := ""
		if tier == 1:
			var num2 := Calendar.num_at(w, "cont", confed, week_i)
			ev = "%s %d" % [cont, num2] if num2 >= 1 else cont
		else:
			var city := home
			if nat != f.nation or rng.randf() < 0.35:
				var cs: Array = DataDB.cities(f.nation)
				if not cs.is_empty():
					city = String((cs[rng.randi_range(0, mini(cs.size() - 1, 9))] as Array)[0])
			var key2 := String(pats[abs(hash(city)) % pats.size()]).format({"c": city})
			var num3 := Calendar.num_at(w, "reg", key2, week_i)
			ev = "%s %d" % [key2, num3] if num3 >= 1 else key2
		h.merge({"week": week_i, "opp": -1, "opp_name": opp_name, "opp_rec": "%d-%d" % [o_w, o_l], "opp_nation": nat, "res": res,
			"event": ev, "tier": tier, "title": false, "bout": -1, "past": true}, true)
		list.append(h)
	# 5. As da liga, com o cartel que o adversário tinha naquela noite.
	var tail: Array = list.slice(nb)
	list = list.slice(0, nb)
	for b: Array in ufc:
		var it := RealBouts.entry(w, f, b)
		var o := w.fighter(int(it["opp"]))
		if rec and o != null:
			it["opp_rec"] = _rec_before(w, o, int(it["week"]))
		list.append(it)
	for e: Array in lp:
		var it := LeaguePast.entry(w, e, f)
		var o := w.fighter(int(it["opp"]))
		if rec and o != null:
			it["opp_rec"] = _rec_before(w, o, int(e[0]))
		list.append(it)
	list.append_array(tail)
	return list


## O cartel que um lutador tinha numa semana de antes do jogo.
static func _rec_before(w: GameWorld, o: Fighter, wk: int) -> String:
	var vw := 0
	var vl := 0
	for h: Dictionary in without_opponent_records(w, o):
		if int(h["week"]) >= wk:
			break
		if String(h["res"]) == "V":
			vw += 1
		elif String(h["res"]) == "D":
			vl += 1
	return "%d-%d" % [vw, vl]


## Método, detalhe, round e tempo de uma luta (`res` V/D/E/SR, `kind` ko/sub/dec/nc).
static func how(rng: RandomNumberGenerator, res: String, kind: String, rounds: int) -> Dictionary:
	var method := "DEC"
	var detail := ""
	var rd := rounds
	var tm := 300.0
	if res == "SR":
		method = "SR"
		detail = ["sem resultado (dedo no olho)", "sem resultado (golpe ilegal)", "sem resultado (choque de cabeças)"][rng.randi() % 3]
		rd = rng.randi_range(1, 2)
		tm = rng.randf_range(40.0, 280.0)
	elif res == "E":
		method = "EMP"
		detail = "empate"
	elif kind == "dec":
		var r := rng.randf()
		detail = "decisão unânime" if r < 0.68 else ("decisão dividida" if r < 0.9 else "decisão majoritária")
	else:
		rd = _round(rng, rounds)
		tm = rng.randf_range(18.0, 296.0)
		if kind == "ko":
			var r2 := rng.randf()
			if r2 < 0.5:
				method = "KO"
				detail = "nocaute (%s)" % String(KO_HOW[rng.randi() % KO_HOW.size()])
			else:
				method = "TKO"
				detail = "nocaute técnico (socos)" if r2 < 0.72 else ("nocaute técnico (socos no chão)" if r2 < 0.93 else ("interrupção médica (corte)" if r2 < 0.97 else "chutes nas pernas"))
		else:
			method = "FIN"
			detail = "finalização (%s)" % String(Styles.sub(String(RngUtil.weighted_key(rng, SUB_W)))["name"])
	return {"method": method, "detail": detail, "round": rd, "time": tm}


## A última luta da lista não pode ser `want` (a sequência já fechou nas lutas da liga).
static func _end_not(outs: Array, want: String) -> void:
	var n := outs.size()
	if n == 0 or String(outs[n - 1][0]) != want:
		return
	for i in range(n - 2, -1, -1):
		if String(outs[i][0]) != want:
			var it: Array = outs[i]
			outs.remove_at(i)
			outs.append(it)
			return


## Acerta o fim da lista para bater com a sequência (+3 = três vitórias seguidas, -2 = duas derrotas).
static func _fix_tail(outs: Array, streak: int) -> void:
	var n := outs.size()
	if n == 0:
		return
	if streak == 0:
		# Sequência zerada: a última foi empate ou sem resultado, se ele tem algum.
		for i in range(n - 1, -1, -1):
			if not String(outs[i][0]) in ["V", "D"]:
				var it: Array = outs[i]
				outs.remove_at(i)
				outs.append(it)
				return
		return
	var want := "V" if streak > 0 else "D"
	var need := mini(absi(streak), n)
	# Traz para o fim `need` resultados do tipo certo.
	var pos := n - 1
	for k in need:
		var found := -1
		for i in range(pos, -1, -1):
			if String(outs[i][0]) == want:
				found = i
				break
		if found < 0:
			return
		var item: Array = outs[found]
		outs.remove_at(found)
		outs.insert(pos, item)
		pos -= 1
	# O que vem logo antes da sequência precisa ser outro resultado (senão ela seria maior).
	if pos >= 0 and String(outs[pos][0]) == want:
		for i in range(pos - 1, -1, -1):
			if String(outs[i][0]) != want:
				var tmp: Array = outs[i]
				outs[i] = outs[pos]
				outs[pos] = tmp
				break


static func _round(rng: RandomNumberGenerator, rounds: int) -> int:
	var r := rng.randf()
	if rounds >= 5:
		return 1 if r < 0.3 else (2 if r < 0.55 else (3 if r < 0.75 else (4 if r < 0.9 else 5)))
	return 1 if r < 0.46 else (2 if r < 0.78 else 3)


## Primeira segunda-feira do mês em que o atleta completa a idade.
static func first_week(f: Fighter, age: int) -> int:
	var month := Time.get_unix_time_from_datetime_dict({"year": f.birth_year + age, "month": f.birth_month, "day": 1})
	return ceili((month - GameWorld._unix_of(0, 0)) / 604800.0)


## A semana do jogo em que ele fez `age` anos (negativa: antes do início).
static func _week_of_age(f: Fighter, age: int) -> int:
	var start: Dictionary = GameWorld.START
	var months := (f.birth_year + age - int(start["year"])) * 12 + (f.birth_month - int(start["month"]))
	return int(round(float(months) * 52.0 / 12.0))
