class_name LeaguePast
extends RefCounted
## A liga antes do jogo: as lutas de elite que os lutadores já tinham quando a carreira começa,
## com gente de verdade dos dois lados.
##
## Antes cada lutador inventava o próprio passado (PastFights) e as lutas na liga, inclusive as
## de cinturão, eram contra nomes que não existiam no mundo. Agora, na criação do mundo (ou ao
## abrir um save antigo), cada categoria ganha a sua história recente:
## - quem está na liga hoje tem as últimas lutas nela; o campeão, as de cinturão;
## - cada luta é casada com um adversário de verdade da categoria, com resultado e método que
##   batem com o cartel dos dois, numa noite da liga (semana par; cinturão nas numeradas);
## - quando ninguém encaixa, entra um veterano aposentado, gerado com ficha, e o cinturão do
##   campeão foi tomado de um ex-campeão aposentado, que tem as defesas dele;
## - a linhagem do cinturão (`title_history`) ganha esse começo.
##
## Cada luta fica uma vez em `w.league_past`: [semana, vencedor, perdedor, tipo, cinturão] (tipo
## "ko", "sub", "dec", "e" empate ou "nc" sem resultado; no empate e no sem resultado a ordem dos
## dois não diz nada). Quem sai do save (Legacy._prune) vira -1 e deixa o nome em [5] (o da
## posição 1) ou [6] (o da posição 2).

## Semanas de folga entre a noite de um lutador e a do adversário que serve para ele.
const WIN := 16
## Quantas lutas na liga um veterano aposentado (gerado para fechar o casamento) pode ter.
const GHOST_MAX := 8

static var rev := 0
static var _ix := {}
static var _ix_key := ""


# --- Leitura ---------------------------------------------------------------------------------

## As lutas na liga de antes do jogo de um lutador, da mais antiga para a mais nova.
static func of(w: GameWorld, f: Fighter) -> Array:
	if f == null or w.league_past.is_empty():
		return []
	var key := "%d:%d:%d" % [w.get_instance_id(), w.league_past.size(), rev]
	if key != _ix_key:
		_ix = {}
		for e: Array in w.league_past:
			for side in [1, 2]:
				var id := int(e[side])
				if id < 0:
					continue
				if not _ix.has(id):
					_ix[id] = []
				(_ix[id] as Array).append(e)
		for id: int in _ix:
			(_ix[id] as Array).sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		_ix_key = key
	return _ix.get(f.id, [])


## [resultado, tipo] de uma luta para um dos lados: ["V", "ko"], ["D", "dec"], ["E", "dec"], ["SR", "nc"].
static func result_for(e: Array, id: int) -> Array:
	var kind := String(e[3])
	if kind == "e":
		return ["E", "dec"]
	if kind == "nc":
		return ["SR", "nc"]
	return ["V" if int(e[1]) == id else "D", kind]


## A linha da luta como PastFights mostra (mesmo formato de `Fighter.history`).
static func entry(w: GameWorld, e: Array, f: Fighter) -> Dictionary:
	var wk := int(e[0])
	var a := int(e[1])
	var b := int(e[2])
	var title := int(e[4]) == 1
	var me_a := a == f.id
	var oid := b if me_a else a
	var o := w.fighter(oid) if oid >= 0 else null
	var oname := ""
	if o != null:
		oname = o.display_name()
	else:
		oid = -1
		var slot := 6 if me_a else 5
		oname = String(e[slot]) if e.size() > slot else "?"
	var rk := result_for(e, f.id)
	var r := RandomNumberGenerator.new()
	r.seed = hash([wk, a, b, "luta da liga"])
	var h := PastFights.how(r, String(rk[0]), String(rk[1]), 5 if title else 3)
	h.merge({"week": wk, "opp": oid, "opp_name": oname, "opp_nation": o.nation if o != null else "", "res": rk[0],
		"event": event_name(w, wk, title), "tier": 2, "title": title, "bout": -1, "past": true}, true)
	# Luta da história feita à mão: método, round e golpe da ficha; país de quem só tem nome.
	History.entry_extra(e, h, me_a, w)
	return h


## O nome da noite da liga numa semana de antes do jogo.
static func event_name(w: GameWorld, wk: int, title: bool) -> String:
	var short := w.league_short()
	# Antes do fim de 2023 a numeração das noites numeradas é a da história (o número 1 em 1993).
	if wk < History.NUM_W0 and (title or wk % 4 == 0):
		return History.event_name(w, wk)
	if w.is_president():
		if title or Org.is_ppv_week(wk):
			var np := Calendar.num_at(w, "ppv", "", wk)
			return "%s %d" % [short, np] if np >= 1 else short
		var nf := Calendar.num_at(w, "fn", "", wk)
		return "%s Fight Night %d" % [short, nf] if nf >= 1 else "%s Fight Night" % short
	if title or wk % 4 == 0:
		return "%s %d" % [short, Calendar.num_at(w, "ufc_ppv", "", wk)]
	return "%s Fight Night %d" % [short, Calendar.num_at(w, "ufc_fn", "", wk)]


# --- Save ------------------------------------------------------------------------------------

## Quem não pode sair do save: os dois lados de toda luta de antes do jogo em que um deles ainda
## está na ativa.
static func keep_ids(w: GameWorld, keep: Dictionary) -> void:
	for e: Array in w.league_past:
		var fa := w.fighter(int(e[1]))
		var fb := w.fighter(int(e[2]))
		if (fa != null and not fa.retired) or (fb != null and not fb.retired):
			keep[int(e[1])] = true
			keep[int(e[2])] = true


## Um lutador saiu do save: as lutas dele guardam só o nome; as que ficaram sem ninguém somem.
static func forget(w: GameWorld, gone: Dictionary) -> void:
	if gone.is_empty() or w.league_past.is_empty():
		return
	var out: Array = []
	for e: Array in w.league_past:
		var e2 := e
		for side in [1, 2]:
			var id := int(e2[side])
			if id >= 0 and gone.has(id):
				e2 = e2.duplicate()
				while e2.size() < 7:
					e2.append("")
				e2[side] = -1
				e2[side + 4] = String(gone[id])
		if int(e2[1]) < 0 and int(e2[2]) < 0:
			continue
		out.append(e2)
	w.league_past = out
	rev += 1


## Nome das noites da linhagem: na criação do mundo a organização do presidente ainda não existe.
static func rename_lineage(w: GameWorld) -> void:
	for div: String in w.title_history:
		for h: Dictionary in w.title_history[div]:
			if bool(h.get("pre", false)) or bool(h.get("hist", false)):
				h["event"] = event_name(w, int(h["week"]), true)
	for a: Dictionary in w.awards:
		for it: Dictionary in a.get("items", []):
			if it.has("week") and bool(a.get("hist", false)):
				it["event"] = event_name(w, int(it["week"]), true)


# --- Montagem --------------------------------------------------------------------------------

## Monta a história da liga antes do jogo (mundo novo ou save antigo, que não tinha).
static func build(w: GameWorld) -> void:
	w.league_past = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, "liga antes do jogo"])
	for d: Dictionary in DataDB.divisions():
		_division(w, String(d["id"]), rng)
	rev += 1


static func _division(w: GameWorld, div: String, rng: RandomNumberGenerator) -> void:
	var L := Rankings.lgc_size(div)
	var real := RealWorld.is_real(w)
	var parts: Array = []
	for f: Fighter in w.fighters.values():
		if f.division != div or not f.is_pro():
			continue
		# Mundo real: as lutas de quem está na história real são as de verdade (History).
		if real and History.is_legend(w, f):
			continue
		# E quem tem as lutas de verdade no UFC (RealBouts) não ganha lutas inventadas na liga.
		if real and RealBouts.has(f):
			continue
		var c := PastFights.counts(f)
		var n := 0
		for k: String in c:
			n += int(c[k])
		if n <= 0:
			continue
		var pr := RandomNumberGenerator.new()
		pr.seed = hash([f.id, f.face_seed, "liga"])
		var r := w.rank_of(f)
		var wins := int(c["ko_w"]) + int(c["sub_w"]) + int(c["dec_w"])
		var belts := f.titles_won + f.title_defenses
		for h: Dictionary in f.history:
			if bool(h.get("title", false)) and String(h.get("res", "")) == "V":
				belts -= 1
		belts = clampi(belts, 0, wins)
		# Quantas das últimas lutas foram na liga.
		var k := 0
		if belts > 0:
			k = belts + pr.randi_range(1, 4)
		elif r >= 1 and r <= L:
			var q := float(r - 1) / float(L)
			if pr.randf() >= 0.08 + 0.25 * q:
				k = maxi(1, int(round(float(n) * lerpf(0.55, 0.25, q) * pr.randf_range(0.75, 1.2))))
		elif r > L and r <= L + 15:
			if pr.randf() < 0.5:
				k = pr.randi_range(1, 2)
		elif wins >= 8 and pr.randf() < 0.2:
			k = pr.randi_range(1, 3)
		# Ninguém estreia no profissional já na liga: algumas lutas antes, nos circuitos.
		k = mini(mini(k, maxi(belts, n - clampi(n / 3, 1, 4))), 14)
		var hist_empty := f.history.is_empty()
		var S := f.streak if hist_empty else f.pre_streak
		# Quem não está entre os de cima pode ter passado pela liga antes, perdido e voltado para os
		# circuitos: as lutas na liga ficam no meio da carreira e as últimas são fora dela.
		var after := 0
		var losses := int(c["ko_l"]) + int(c["sub_l"]) + int(c["dec_l"])
		if k == 0 and belts == 0 and (r < 0 or r > L) and losses >= 1 and n >= 4 and wins >= maxi(2, losses / 2) and pr.randf() < 0.42:
			after = after_count(f, S, n)
			# E chegou à liga com pelo menos uma luta nos circuitos.
			k = mini(pr.randi_range(1, 3), n - after - 1)
		if k <= 0:
			continue
		var first_in := int((f.history[0] as Dictionary).get("week", 0)) if not hist_empty else w.week
		var E := f.last_fight_week if hist_empty else f.pre_week
		if E < -900:
			E = first_in - pr.randi_range(8, 22)
		E = mini(E, first_in - 1)
		if E >= 0:
			# Chegou ao mundo já com o jogo andando (save antigo): o passado dele não é desta liga.
			continue
		if after > 0:
			for i in after:
				E -= pr.randi_range(10, 24)
			parts.append({"f": f, "seq": _slots_cut(c, k, S, pr), "pool": _pool(c), "i": 0, "cur": E, "rank": r if r >= 0 else 999,
				"lvl": float(f.level()), "kind": "cut", "rng": pr, "bouts": []})
			continue
		# A sequência com que ele chegou manda no fim da lista; o campeão chega invicto no cinturão.
		if belts > 0 and belts > S:
			S = belts
			if hist_empty:
				f.streak = S
			else:
				f.pre_streak = S
		parts.append({"f": f, "seq": _slots(c, k, S, belts, pr), "pool": _pool(c), "i": 0, "cur": E, "rank": r if r >= 0 else 999,
			"lvl": float(f.level()), "kind": "real", "rng": pr, "bouts": []})
	if parts.is_empty():
		return
	var ghosts: Array = []
	var met := {}
	var lineage: Array = []
	while true:
		var A: Dictionary = {}
		for p: Dictionary in parts:
			if int(p["i"]) >= (p["seq"] as Array).size():
				continue
			if A.is_empty() or int(p["cur"]) > int(A["cur"]) or (int(p["cur"]) == int(A["cur"]) and (p["f"] as Fighter).id < (A["f"] as Fighter).id):
				A = p
		if A.is_empty():
			break
		var fa: Fighter = A["f"]
		var B: Dictionary = {}
		var kind := ""
		if bool((A["seq"][int(A["i"])] as Dictionary).get("belt", false)):
			# A conquista do cinturão: foi em cima do campeão anterior.
			kind = _pick_kind(A, "V", {}, "", rng)
			B = _ex_champ(w, div, A, rng)
			parts.append(B)
		else:
			var best := INF
			var pick: Array = []
			for p: Dictionary in parts:
				if p == A or int(p["i"]) >= (p["seq"] as Array).size() or int(p["cur"]) < int(A["cur"]) - WIN:
					continue
				if bool((p["seq"][int(p["i"])] as Dictionary).get("belt", false)):
					continue
				var pid := (p["f"] as Fighter).id
				var times := int(met.get(_pair(fa.id, pid), 0))
				if times >= 2:
					continue
				var m := _match(A, p)
				if m.is_empty():
					continue
				var t2 := bool((A["seq"][int(m[0])] as Dictionary).get("t", false)) or bool((p["seq"][int(m[1])] as Dictionary).get("t", false))
				var cost := absf(float(int(A["rank"]) - int(p["rank"]))) + float(int(A["cur"]) - int(p["cur"])) * 1.5 + rng.randf() * 6.0 + times * 25.0
				if t2:
					# Quem disputa o cinturão vem do alto do ranking.
					var challenger := int(p["rank"]) if bool((A["seq"][int(m[0])] as Dictionary).get("t", false)) else int(A["rank"])
					cost += maxf(0.0, float(challenger) - 5.0) * 4.0
				if cost < best:
					best = cost
					B = p
					pick = m
			if not B.is_empty():
				_bring(A, int(pick[0]))
				_bring(B, int(pick[1]))
				var la := String((A["seq"][int(A["i"])] as Dictionary)["r"])
				kind = _pick_kind(A, la, B, String((B["seq"][int(B["i"])] as Dictionary)["r"]), rng)
		if B.is_empty():
			B = _filler(w, div, A, ghosts, met, rng)
			kind = _pick_kind(A, String((A["seq"][int(A["i"])] as Dictionary)["r"]), {}, "", rng)
		var s: Dictionary = A["seq"][int(A["i"])]
		var bs: Dictionary = {} if String(B["kind"]) == "filler" else B["seq"][int(B["i"])]
		var title := bool(s.get("t", false)) or bool(bs.get("t", false))
		# A semana: a noite da liga mais perto que serve para os dois (cinturão nas numeradas).
		var wk := mini(int(A["cur"]), int(B["cur"]))
		wk -= posmod(wk, 4 if title else 2)
		var fb: Fighter = B["f"]
		var res := String(s["r"])
		var e: Array
		if res == "V":
			e = [wk, fa.id, fb.id, kind, 1 if title else 0]
		elif res == "D":
			e = [wk, fb.id, fa.id, kind, 1 if title else 0]
		else:
			e = [wk, fa.id, fb.id, "e" if res == "E" else "nc", 0]
		w.league_past.append(e)
		(A["bouts"] as Array).append(e)
		(B["bouts"] as Array).append(e)
		met[_pair(fa.id, fb.id)] = int(met.get(_pair(fa.id, fb.id), 0)) + 1
		_use(A, res, kind)
		if not bs.is_empty():
			_use(B, String(bs["r"]), kind)
		# Cinturão que trocou de mão: entra na linhagem.
		if title and (bool(s.get("belt", false)) or bool(s.get("vac", false)) or bool(bs.get("vac", false))):
			var win_f: Fighter = fa if res == "V" else fb
			var los_f: Fighter = fb if res == "V" else fa
			var vac := bool(s.get("vac", false)) or bool(bs.get("vac", false))
			lineage.append({"week": wk, "id": win_f.id, "name": win_f.display_name(),
				"how": ("cinturão vago, venceu %s" if vac else "venceu %s") % los_f.display_name(), "event": "", "pre": true})
		A["i"] = int(A["i"]) + 1
		A["cur"] = wk - _gap(A["rng"])
		if String(B["kind"]) != "filler":
			B["i"] = int(B["i"]) + 1
		B["cur"] = wk - _gap(B["rng"])
	# Datas e cartel de quem entrou: a última luta de antes do jogo passa a ser a da liga.
	for p: Dictionary in parts + ghosts:
		var bouts: Array = p["bouts"]
		if bouts.is_empty():
			continue
		var f: Fighter = p["f"]
		var last := int((bouts[0] as Array)[0])
		if String(p["kind"]) == "real":
			if f.history.is_empty():
				f.last_fight_week = last
			else:
				f.pre_week = last
		elif String(p["kind"]) != "cut":
			_settle_ghost(w, f, bouts, rng)
	# A linhagem do cinturão: o começo de antes do jogo no lugar do "campeão no começo".
	if not lineage.is_empty():
		lineage.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["week"]) < int(b["week"]))
		for h: Dictionary in lineage:
			h["event"] = event_name(w, int(h["week"]), true)
		var old: Array = w.title_history.get(div, [])
		var keep: Array = old.filter(func(h: Dictionary) -> bool: return String(h.get("how", "")) != "campeão no começo da carreira" and not bool(h.get("pre", false)))
		w.title_history[div] = lineage + keep


static func _pair(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]


static func _gap(r: RandomNumberGenerator) -> int:
	var g := r.randi_range(10, 24)
	if r.randf() < 0.12:
		g += r.randi_range(14, 40)
	return g


## Os métodos que sobram do cartel de um lutador, por resultado (null: veterano, que se ajusta).
static func _pool(c: Dictionary) -> Dictionary:
	return {"V": {"ko": int(c["ko_w"]), "sub": int(c["sub_w"]), "dec": int(c["dec_w"])},
		"D": {"ko": int(c["ko_l"]), "sub": int(c["sub_l"]), "dec": int(c["dec_l"])}}


## As lutas que um lutador pode fazer agora: a próxima da lista, se ela é fixa (cinturão, a
## sequência com que chegou); senão qualquer uma das que faltam (o resto do cartel não tem ordem).
static func _options(p: Dictionary) -> Array:
	var seq: Array = p["seq"]
	var i := int(p["i"])
	if bool((seq[i] as Dictionary).get("fx", false)):
		return [i]
	var out: Array = []
	var seen := {}
	for j in range(i, seq.size()):
		var r := String((seq[j] as Dictionary)["r"])
		if not seen.has(r):
			seen[r] = true
			out.append(j)
	return out


## Resultado de um lado casa com o do outro: vitória com derrota (e um método que os dois têm),
## empate com empate, sem resultado com sem resultado; dois cinturões na mesma luta, não.
static func _match(A: Dictionary, p: Dictionary) -> Array:
	for ia: int in _options(A):
		var sa: Dictionary = A["seq"][ia]
		for ip: int in _options(p):
			var sp: Dictionary = p["seq"][ip]
			var a := String(sa["r"])
			var b := String(sp["r"])
			if a == "E" or a == "SR":
				if a == b:
					return [ia, ip]
				continue
			if not ((a == "V" and b == "D") or (a == "D" and b == "V")):
				continue
			if bool(sa.get("t", false)) and bool(sp.get("t", false)):
				continue
			if not _kinds(A, a, p, b).is_empty():
				return [ia, ip]
	return []


static func _kinds(A: Dictionary, la: String, B: Dictionary, lb: String) -> Dictionary:
	var out := {}
	for k: String in ["ko", "sub", "dec"]:
		var wa := 1
		if A.get("pool") != null:
			wa = int((A["pool"][la] as Dictionary).get(k, 0))
		var wb := 1
		if not B.is_empty() and B.get("pool") != null:
			wb = int((B["pool"][lb] as Dictionary).get(k, 0))
		if wa > 0 and wb > 0:
			out[k] = wa * wb
	return out


## O método da luta: um que os dois lados ainda têm no cartel.
static func _pick_kind(A: Dictionary, la: String, B: Dictionary, lb: String, rng: RandomNumberGenerator) -> String:
	if la == "E":
		return "e"
	if la == "SR":
		return "nc"
	var ks := _kinds(A, la, B, lb)
	if ks.is_empty():
		ks = _kinds(A, la, {}, "")
	if ks.is_empty():
		return "dec"
	return String(RngUtil.weighted_key(rng, ks))


static func _use(p: Dictionary, r: String, kind: String) -> void:
	if p.get("pool") == null or not r in ["V", "D"]:
		return
	var d: Dictionary = p["pool"][r]
	d[kind] = maxi(0, int(d.get(kind, 0)) - 1)


## Traz para a vez a luta `j` da lista (as que não são fixas não têm ordem entre si).
static func _bring(p: Dictionary, j: int) -> void:
	var i := int(p["i"])
	if j == i:
		return
	var seq: Array = p["seq"]
	var it: Dictionary = seq[j]
	seq.remove_at(j)
	seq.insert(i, it)


## As últimas `k` lutas (a mais nova primeiro), só o resultado: o cinturão do campeão e a
## sequência com que ele chegou são fixos (`fx`); o resto sai na proporção do cartel. O método
## (nocaute, finalização, decisão) só se escolhe na hora de casar com o adversário.
static func _slots(c: Dictionary, k: int, S: int, belts: int, r: RandomNumberGenerator) -> Array:
	var left := {"V": int(c["ko_w"]) + int(c["sub_w"]) + int(c["dec_w"]), "D": int(c["ko_l"]) + int(c["sub_l"]) + int(c["dec_l"]),
		"E": int(c["d"]), "SR": int(c["nc"])}
	var out: Array = []
	var take := func(res: String, fx: bool) -> Dictionary:
		if int(left[res]) <= 0:
			return {}
		left[res] = int(left[res]) - 1
		return {"r": res, "fx": fx}
	# 1. Cinturão: as últimas vitórias; a mais antiga delas foi a conquista.
	for i in mini(belts, k):
		var sl: Dictionary = take.call("V", true)
		if sl.is_empty():
			break
		sl["t"] = true
		out.append(sl)
	if not out.is_empty():
		(out.back() as Dictionary)["belt"] = true
	# 2. A sequência com que ele chegou.
	var want := "V" if S > 0 else ("D" if S < 0 else "")
	var run := absi(S) - (out.size() if S > 0 else 0)
	var closed := false
	if want != "":
		while run > 0 and out.size() < k:
			var sl2: Dictionary = take.call(want, true)
			if sl2.is_empty():
				break
			out.append(sl2)
			run -= 1
		closed = run <= 0
	elif out.size() < k:
		var sl3: Dictionary = take.call("E", true)
		if sl3.is_empty():
			sl3 = take.call("SR", true)
		if not sl3.is_empty():
			out.append(sl3)
	# 3. Logo antes da sequência vem outro resultado (senão ela seria maior).
	if closed and out.size() < k:
		var other: Dictionary = take.call("D" if want == "V" else "V", true)
		if other.is_empty():
			other = take.call("E", true)
		if other.is_empty():
			other = take.call("SR", true)
		if not other.is_empty():
			out.append(other)
	# 4. O resto, na proporção do cartel.
	while out.size() < k:
		var tot := int(left["V"]) + int(left["D"]) + int(left["E"]) + int(left["SR"])
		if tot <= 0:
			break
		var sl4: Dictionary = take.call(_draw(left, 2.0, r), false)
		if sl4.is_empty():
			break
		out.append(sl4)
	return out


## Um resultado do que sobrou do cartel; derrota pesa `dw` vezes mais (na liga o nível sobe).
static func _draw(left: Dictionary, dw: float, r: RandomNumberGenerator) -> String:
	var wv := float(left["V"])
	var wd := float(left["D"]) * dw
	var we := float(left["E"])
	var ws := float(left["SR"])
	var x := r.randf() * (wv + wd + we + ws)
	if x < wv:
		return "V"
	if x < wv + wd:
		return "D"
	return "E" if x < wv + wd + we or ws <= 0.0 else "SR"


## Quantas lutas fora da liga vieram depois da passagem por ela (a sequência com que ele chega
## ao jogo cabe inteira nelas, com o resultado de antes dela). PastFights usa o mesmo número.
static func after_count(f: Fighter, S: int, n: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "depois da liga"])
	return clampi(maxi(absi(S) + 1, r.randi_range(2, 4)), 1, n - 1)


## A passagem pela liga de quem voltou para os circuitos: mais derrota que vitória, e sem tocar no
## que a sequência de agora precisa.
static func _slots_cut(c: Dictionary, k: int, S: int, r: RandomNumberGenerator) -> Array:
	var left := {"V": int(c["ko_w"]) + int(c["sub_w"]) + int(c["dec_w"]), "D": int(c["ko_l"]) + int(c["sub_l"]) + int(c["dec_l"]),
		"E": int(c["d"]), "SR": int(c["nc"])}
	var want := "V" if S > 0 else ("D" if S < 0 else "")
	if want != "":
		left[want] = maxi(0, int(left[want]) - absi(S))
		var other := "D" if want == "V" else "V"
		for o: String in [other, "E", "SR"]:
			if int(left[o]) > 0:
				left[o] = int(left[o]) - 1
				break
	else:
		for o: String in ["E", "SR"]:
			if int(left[o]) > 0:
				left[o] = int(left[o]) - 1
				break
	var out: Array = []
	while out.size() < k:
		if int(left["V"]) + int(left["D"]) + int(left["E"]) + int(left["SR"]) <= 0:
			break
		var res := _draw(left, 3.0, r)
		if int(left[res]) <= 0:
			break
		left[res] = int(left[res]) - 1
		out.append({"r": res, "fx": false})
	return out


## O campeão anterior: tomou o cinturão vago, defendeu algumas vezes, perdeu para o campeão de
## hoje e se aposentou.
static func _ex_champ(w: GameWorld, div: String, A: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var wk := int(A["cur"])
	var f := _ghost(w, div, clampf(float(A["lvl"]) - rng.randf_range(0.0, 4.0), 55.0, 92.0), wk, rng)
	var defs := rng.randi_range(0, 3)
	f.titles_won = 1
	f.title_defenses = defs
	f.popularity = clampf(f.popularity + 15.0, 0.0, 85.0)
	# O primeiro item (a derrota para o campeão de hoje) é a luta de agora.
	var seq: Array = [{"r": "D", "t": true, "fx": true}]
	for i in defs + 1:
		seq.append({"r": "V", "t": true, "fx": true})
	(seq.back() as Dictionary)["vac"] = true
	var gr := RandomNumberGenerator.new()
	gr.seed = hash([f.id, "ex-campeão"])
	return {"f": f, "seq": seq, "pool": null, "i": 0, "cur": wk, "rank": 1, "lvl": float(f.level()), "kind": "champ", "rng": gr, "bouts": []}


## Um veterano para fechar a luta: reaproveita um que estava livre naquela época, do mesmo nível,
## ou gera outro.
static func _filler(w: GameWorld, div: String, A: Dictionary, ghosts: Array, met: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var fa: Fighter = A["f"]
	var lvl := float(A["lvl"])
	var best: Dictionary = {}
	var bd := 9.0
	for g: Dictionary in ghosts:
		if int(g["cur"]) < int(A["cur"]) - WIN or (g["bouts"] as Array).size() >= GHOST_MAX:
			continue
		if met.has(_pair(fa.id, (g["f"] as Fighter).id)):
			continue
		var d := absf(float(g["lvl"]) - lvl)
		if d < bd:
			bd = d
			best = g
	if not best.is_empty():
		return best
	var f := _ghost(w, div, clampf(lvl + rng.randf_range(-5.0, 3.0), 45.0, 90.0), int(A["cur"]), rng)
	var gr := RandomNumberGenerator.new()
	gr.seed = hash([f.id, "veterano"])
	var g2 := {"f": f, "seq": [], "pool": null, "i": 0, "cur": int(A["cur"]), "rank": int(A["rank"]), "lvl": float(f.level()), "kind": "filler", "rng": gr, "bouts": []}
	ghosts.append(g2)
	return g2


## Lutador gerado de verdade (rosto, nome, cartel), aposentado logo depois da última luta.
static func _ghost(w: GameWorld, div: String, lvl: float, wk: int, rng: RandomNumberGenerator) -> Fighter:
	var years := float(w.week - wk) / 52.0
	var age_now := clampi(int(round(float(rng.randi_range(28, 35)) + years)), 26, 47)
	var f := FighterGenerator.make(w, div, lvl, age_now)
	f.team_id = -1
	f.contract = {}
	f.retired = true
	f.popularity = clampf(f.popularity * 0.6, 1.0, 70.0)
	w.fighters[f.id] = f
	return f


## Cartel, sequência e datas do veterano a partir das lutas que ele fez na liga.
static func _settle_ghost(w: GameWorld, f: Fighter, bouts: Array, rng: RandomNumberGenerator) -> void:
	var need := {"ko_w": 0, "sub_w": 0, "dec_w": 0, "ko_l": 0, "sub_l": 0, "dec_l": 0, "d": 0, "nc": 0}
	var list := bouts.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for e: Array in list:
		var rk := result_for(e, f.id)
		var key := ("d" if rk[0] == "E" else "nc") if rk[0] in ["E", "SR"] else String(rk[1]) + ("_w" if rk[0] == "V" else "_l")
		need[key] = int(need[key]) + 1
	var rec := f.record.duplicate()
	for k: String in need:
		rec[k] = maxi(int(rec.get(k, 0)), int(need[k]))
	# Antes da liga ele lutou nos circuitos: algumas lutas a mais, quase todas vitórias.
	var tot := 0
	for k: String in ["ko_w", "sub_w", "dec_w", "ko_l", "sub_l", "dec_l", "d", "nc"]:
		tot += int(rec.get(k, 0))
	var extra := bouts.size() + rng.randi_range(3, 8) - tot
	for i in maxi(0, extra):
		var x := rng.randf()
		var k2 := "ko_w" if x < 0.3 else ("sub_w" if x < 0.48 else ("dec_w" if x < 0.78 else ("ko_l" if x < 0.86 else ("sub_l" if x < 0.92 else "dec_l"))))
		rec[k2] = int(rec.get(k2, 0)) + 1
	rec["w"] = int(rec["ko_w"]) + int(rec["sub_w"]) + int(rec["dec_w"])
	rec["l"] = int(rec["ko_l"]) + int(rec["sub_l"]) + int(rec["dec_l"])
	f.record = rec
	# Sequência: o que se repete a partir da última luta (empate zera).
	var first := String(result_for(list[0], f.id)[0])
	var run := 0
	for e: Array in list:
		if String(result_for(e, f.id)[0]) != first:
			break
		run += 1
	f.streak = run if first == "V" else (-run if first == "D" else 0)
	var last := int((list[0] as Array)[0])
	f.last_fight_week = last
	f.retired_week = mini(-1, last + rng.randi_range(3, 30)) if last < 0 else last + rng.randi_range(3, 30)
	f.retired_week = mini(f.retired_week, w.week - 1)
	f.wear = maxf(f.wear, f.fights() * 0.05)
