class_name History
extends RefCounted
## A história da liga antes do jogo, feita à mão (data/world/historia.json, que sai de
## tools/historia_build.py): as eras desde os torneios sem regras de 1993, as lendas com nome,
## rosto, cartel e biografia, a linhagem de cada cinturão até 2020, os torneios de uma noite, as
## lutas marcantes, os prêmios de 2005 a 2020 e o Hall da Fama.
##
## É a mesma em toda carreira: cada lenda tem semente própria (o rosto não muda) e as datas são
## as mesmas. O que muda de mundo para mundo é a ponta: a linhagem gerada (LeaguePast) começa entre
## 2021 e 2026 com um cinturão vago; o último campeão feito à mão deixa o cinturão pouco antes, ou
## o perde para campeões gerados que preenchem os anos do meio (`_bridge`).
##
## Na criação do mundo: `add_active` antes do ranking (os nomes feitos à mão que ainda lutam: ex-
## campeões veteranos e prospectos), `build` depois de LeaguePast.build (as lendas aposentadas, a
## linhagem, as lutas em `w.league_past`, o Hall e os prêmios). Save antigo: `build` ao abrir,
## sem os da ativa. `w.lore` guarda {v, ids: chave da lenda → id do lutador}.
##
## Nada aqui gasta `w.rng`: cada lenda sorteia com a própria semente e o resto com uma do mundo.

const V := 1
const Evidence := preload("res://scripts/generation/mma_evidence.gd")
const Mirror := preload("res://scripts/systems/history_mirror.gd")
## Semana a partir da qual a numeração das noites é a do Calendar (fim de 2023).
const NUM_W0 := -157
## A numeração das noites numeradas da organização de topo antes disso: [ano, mês, número].
const NUM_CURVE := [[1993, 11, 1], [1995, 12, 8], [1997, 12, 15], [2000, 12, 28], [2003, 12, 46],
	[2005, 12, 57], [2007, 12, 79], [2009, 12, 107], [2011, 12, 141], [2013, 12, 168], [2015, 12, 195],
	[2017, 12, 219], [2019, 12, 245], [2021, 12, 269]]
const CURVE_END := 296.0
## Mundo real: a numeração de verdade do UFC por data (UFC 3 em set 1994, UFC 100 em jul 2009...).
const REAL_CURVE := [[1993, 11, 1], [1994, 3, 2], [1994, 9, 3], [1994, 12, 4], [1995, 4, 5], [1995, 7, 6], [1995, 9, 7],
	[1996, 2, 8], [1996, 7, 10], [1997, 2, 12], [1997, 10, 15], [1998, 10, 19], [1999, 11, 23], [2000, 11, 28], [2001, 9, 33],
	[2002, 3, 36], [2003, 2, 41], [2004, 1, 46], [2005, 2, 51], [2006, 2, 57], [2007, 3, 68], [2008, 3, 82], [2009, 7, 100],
	[2010, 10, 121], [2011, 12, 141], [2012, 12, 155], [2013, 7, 162], [2014, 5, 173], [2015, 7, 189], [2015, 12, 194],
	[2016, 7, 200], [2016, 11, 205], [2017, 11, 217], [2018, 10, 229], [2019, 10, 243], [2020, 7, 251], [2021, 3, 260],
	[2022, 6, 275], [2023, 1, 283], [2023, 11, 295]]
## Por que deixam o cinturão os campeões dos anos preenchidos (entre a história e a linhagem gerada).
const VACATE := ["subiu de categoria e deixou o cinturão vago", "se aposentou campeão",
	"rompeu o ligamento do joelho e deixou o cinturão vago", "brigou por contrato e deixou a liga",
	"perdeu o cinturão no escritório: pego no antidoping"]
## Fim de reinado em `reigns`: ainda campeão / deixou vago sem data guardada.
const END_NOW := 1 << 30
const END_OPEN := -(1 << 30)
const KIND_HOW := {"ko": "nocauteou %s", "sub": "finalizou %s", "dec": "venceu %s por decisão", "e": "empatou com %s"}

static var _doc: Dictionary = {}
## A história de verdade do UFC (modo Mundo real, 1.78): sai de `tools/historia_build.py --real`.
static var _doc_real: Dictionary = {}
static var _key_of: Dictionary = {}
static var _key_rev := ""


# --- Dados -------------------------------------------------------------------------------------

static func doc() -> Dictionary:
	if RealWorld._active:
		if _doc_real.is_empty():
			_doc_real = DataDB._load("res://data/world/historia_real.json")
		return _doc_real
	if _doc.is_empty():
		_doc = DataDB._load("res://data/world/historia.json")
	return _doc


static func legends() -> Dictionary:
	return doc().get("lendas", {})


static func legend(key: String) -> Dictionary:
	return legends().get(key, {})


static func fights() -> Array:
	return doc().get("lutas", [])


static func _mirror(w: GameWorld) -> bool:
	return MirrorWorld.ready() and MirrorWorld.is_mirror(w)


static func eras(w: GameWorld = null) -> Array:
	var source: Array = doc().get("eras", [])
	var result: Array = Mirror.periods(source) if _mirror(w) else source.duplicate()
	if w == null or w.week <= 0:
		return result
	# O fim de um reinado longo ou a troca de metade dos campeões fecha
	# um ciclo. Reconstituir pela linhagem também funciona em saves antigos.
	var shifts := {}
	var leaders := {}
	for div: String in w.title_history:
		for reign: Dictionary in reigns(w,div):
			if reign.interim or int(reign.id) < 0:
				continue
			if int(reign.start) >= 0 and int(reign.start) <= w.week and not reign.hist:
				var year := int(GameWorld.date_of(reign.start).year)
				if not shifts.has(year):
					shifts[year] = []
				shifts[year].append(div)
			var last := int(reign.end)
			if last == END_NOW:
				last = w.week
			if last < 0 or last > w.week or int(reign.def) < 3 or last - maxi(0,int(reign.start)) < 52:
				continue
			var end_year := int(GameWorld.date_of(last).year)
			if int(reign.def) > int(leaders.get(end_year,{}).get("def",0)):
				leaders[end_year] = reign
	var start := int(GameWorld.START.year)
	var changed := {}
	var total := 0
	var leader := {}
	for year in range(start,w.year()+1):
		for div: String in shifts.get(year,[]):
			changed[div] = true
			total += 1
		var recent: Dictionary = leaders.get(year,{})
		if int(recent.get("def",0)) > int(leader.get("def",0)):
			leader = recent
		var turnover := changed.size() >= maxi(3,ceili(w.title_history.size()*0.5))
		var dynasty := not leader.is_empty() and int(leader.end) != END_NOW
		if year < w.year() and (year == start or not (turnover or dynasty or year-start >= 4)):
			continue
		if total == 0 and leader.is_empty():
			continue
		var title := "Troca de guarda" if turnover else "Estabilidade no topo"
		var summary := "%s em %s." % [Fmt.plural(total,"novo reinado","novos reinados"),Fmt.plural(changed.size(),"divisão","divisões")]
		if total == 0:
			summary = "Nenhum novo reinado começou no período."
		if not leader.is_empty():
			title = "A era de " + String(leader.name)
			summary = "%s somou %d defesas no reinado. " % [leader.name, leader.def] + summary
		result.append({"de":start,"ate":year,"nome":title,"texto":summary,"live":true})
		start = year + 1
		changed = {}
		leader = {}
		total = 0
	return result


static func classics(w: GameWorld) -> Array:
	var out := []
	for rows: Array in w.site.get("classics",{}).values():
		out.append_array(rows.duplicate(true))
	# Os prêmios de anos encerrados recuperam também a memória de saves
	# anteriores, que não registravam knockdowns no acervo.
	for season: Dictionary in w.awards:
		for award: Dictionary in season.get("items",[]):
			if award.get("key") != "luta" or int(season.year) < int(GameWorld.START.year) or int(award.get("week",-1)) < 0 or not award.has_all(["a","b","text","event"]):
				continue
			var existing := out.filter(func(r: Dictionary) -> bool:
				return int(r.week) == int(award.week) and int(r.a) == int(award.a) and int(r.b) == int(award.b))
			var label := "Luta do ano · %d" % int(season.year)
			if existing.is_empty():
				var row := award.duplicate()
				row.note = label
				out.append(row)
			else:
				existing[0].note = label + " · " + String(existing[0].note)
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.week) > int(b.week))
	return out


static func org(w: GameWorld = null) -> Dictionary:
	var source: Dictionary = doc().get("org", {})
	return Mirror.organization(source) if _mirror(w) else source


static func organizations(w: GameWorld) -> Array:
	var source: Array = doc().get("outras", [])
	if not _mirror(w):
		return source
	var out := []
	for info: Dictionary in source:
		var row := {"de":info.de, "ate":info.get("ate"), "pais":info.pais, "nome":MirrorBrands.name_of(info.nome),
			"texto":Mirror.text(info.texto), "titulares":[]}
		for hero: Array in info.get("titulares", []):
			row.titulares.append([MirrorWorld.athlete(hero[0]), hero[1]])
		out.append(row)
	return out


static func _raw_week(y: int, m: int, d: int = 12) -> int:
	var base := Time.get_unix_time_from_datetime_dict({"year": GameWorld.START.year, "month": GameWorld.START.month, "day": GameWorld.START.day, "hour": 12, "minute": 0, "second": 0})
	var t := Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0})
	return int(floor(float(t - base) / 604800.0))


## A semana de uma data da história ([ano, mês]): a da noite numerada daquele mês.
static func week_of(ym: Array) -> int:
	# No mundo real, a semana fica dentro do mês da luta de verdade.
	var wk := _raw_week(int(ym[0]), int(ym[1]), 26 if RealWorld._active else 12)
	return wk - posmod(wk, 4)


static func _curve(wk: int) -> float:
	var prev_w := 0
	var prev_n := 1.0
	var first := true
	for c: Array in (REAL_CURVE if RealWorld._active else NUM_CURVE):
		var cw := _raw_week(int(c[0]), int(c[1]))
		var cn := float(c[2])
		if wk <= cw:
			if first:
				return cn
			return lerpf(prev_n, cn, float(wk - prev_w) / float(maxi(1, cw - prev_w)))
		prev_w = cw
		prev_n = cn
		first = false
	return lerpf(prev_n, CURVE_END, clampf(float(wk - prev_w) / float(maxi(1, NUM_W0 - prev_w)), 0.0, 1.0))


## O número da noite numerada numa semana da história (o UFC 1 em 1993, o 100 em 2009); na
## organização do presidente, a mesma curva até onde a numeração dela começa.
static func ppv_num(w: GameWorld, wk: int) -> int:
	var c0 := Calendar.num_at(w, "ppv" if w.is_president() else "ufc_ppv", "", NUM_W0)
	if c0 <= 1:
		return 0
	var u := _curve(wk)
	return clampi(int(round(1.0 + (u - 1.0) * float(c0 - 1) / (CURVE_END - 1.0))), 1, c0)


static func event_name(w: GameWorld, wk: int) -> String:
	var short := w.league_short()
	var n := ppv_num(w, wk)
	return "%s %d" % [short, n] if n >= 1 else short


static func _display(d: Dictionary) -> String:
	if bool(d.get("ff", false)):
		return "%s %s" % [String(d["s"]), String(d["n"])]
	return "%s %s" % [String(d["n"]), String(d["s"])]


## Nome de quem aparece na história: lenda (chave) ou só nome ("N:Nome|PAÍS").
static func ref_name(ref: String) -> String:
	if ref.begins_with("N:"):
		return ref.substr(2).split("|")[0]
	return _display(legend(ref))


static func ref_nation(ref: String) -> String:
	if ref.begins_with("N:"):
		var p := ref.substr(2).split("|")
		return p[1] if p.size() > 1 else ""
	return String(legend(ref).get("p", ""))


# --- Quem é lenda ------------------------------------------------------------------------------

static func id_of(w: GameWorld, key: String) -> int:
	return int((w.lore.get("ids", {}) as Dictionary).get(key, -1))


static func fighter_of(w: GameWorld, key: String) -> Fighter:
	return w.fighter(id_of(w, key))


## A chave da lenda ("" se o lutador não é feito à mão).
static func key_of(w: GameWorld, f: Fighter) -> String:
	if f == null or w.lore.is_empty():
		return ""
	var ids: Dictionary = w.lore.get("ids", {})
	var rk := "%d:%d" % [w.get_instance_id(), ids.size()]
	if rk != _key_rev:
		_key_of = {}
		for k: String in ids:
			_key_of[int(ids[k])] = k
		_key_rev = rk
	return String(_key_of.get(f.id, ""))


static func is_legend(w: GameWorld, f: Fighter) -> bool:
	return key_of(w, f) != ""


## Lenda ou campeão dos anos do meio (os dois são da história de antes do jogo).
static func is_pre_game(w: GameWorld, f: Fighter) -> bool:
	return is_legend(w, f) or (w.lore.get("fill", []) as Array).has(f.id)


## A biografia feita à mão (vazia para quem não é lenda).
static func bio(w: GameWorld, f: Fighter) -> Array:
	var k := key_of(w, f)
	if k == "":
		return []
	if _mirror(w):
		# O personagem mantém o percurso esportivo, sem a vida pessoal da
		# pessoa, os sobrenomes de terceiros ou os nomes de equipes externas.
		var d := legend(k)
		var lines := [I18n.t("Estreou em %d com base em %s.") % [d.estreia, Styles.name(f.base)]]
		if f.title_defenses > 0:
			lines.append(Fmt.plural(f.title_defenses, "defesa de cinturão", "defesas de cinturão") + " · " + w.league_short())
		if int(f.record.w) > 0:
			lines.append(I18n.t("Soma %d vitórias por nocaute e %d por finalização.") % [f.record.ko_w, f.record.sub_w])
		return lines
	return legend(k).get("bio", [])


## Os da história não saem do save.
static func keep_ids(w: GameWorld, keep: Dictionary) -> void:
	for k: String in (w.lore.get("ids", {}) as Dictionary):
		keep[int(w.lore["ids"][k])] = true
	for id: Variant in w.lore.get("fill", []):
		keep[int(id)] = true


# --- Criar as lendas ---------------------------------------------------------------------------

## Um lutador com a ficha da lenda: nome, terra, rosto da etnia certa, físico, arte, personalidade
## e cartel. `active`: idade e nível de hoje (quem ainda luta); senão, os do auge.
static func _make(w: GameWorld, key: String, d: Dictionary, active: bool) -> Fighter:
	var r := RandomNumberGenerator.new()
	r.seed = hash(["lenda", key])
	var keep := w.rng
	w.rng = r
	var div := String(d["div"])
	var by := int((d["nasc"] as Array)[0])
	var age := clampi(w.year() - by, 17, 45) if active else 30
	var amateur := active and d.get("amador") != null
	var lvl := float(d.get("nivel", 70))
	var f := FighterGenerator.make(w, div, lvl, age, amateur, String(d["p"]))
	w.rng = keep
	f.first = String(d["n"])
	f.last = String(d["s"])
	f.nickname = String(d.get("a", ""))
	f.family_first = bool(d.get("ff", false))
	f.city = String(d.get("c", f.city))
	f.birth_year = by
	f.birth_month = int((d["nasc"] as Array)[1])
	f.height_cm = int(d.get("alt", f.height_cm))
	f.reach_cm = int(d.get("env", f.reach_cm))
	f.southpaw = bool(d.get("canhoto", false))
	f.base = String(d["base"])
	f.base2 = String(d.get("base2", ""))
	f.eth = NameGenerator.ethnicity_index(String(d.get("et", "eur")))
	# Atributos de novo, já com a arte certa.
	FighterGenerator._make_attrs(f, r, lvl, age, DataDB.division(div))
	if active and int(d.get("pot", 0)) > 0:
		f.potential = clampf(float(d["pot"]), float(f.level()), 96.0)
	else:
		f.potential = maxf(float(f.level()), lvl)
	_set_record(f, d, {})
	if amateur:
		var am: Array = d["amador"]
		f.amateur = {"w": int(am[0]), "l": int(am[1])}
	f.streak = clampi(f.streak, -int(f.record["l"]), int(f.record["w"]))
	if not f.is_pro():
		f.streak = 0
		f.last_fight_week = -999
	# Rosto e corpo da cultura dele.
	var cu := String(d.get("cu", "en"))
	for k: String in ["hs", "bd", "er", "ns", "sc", "ms", "bf", "tr", "tt", "ex"]:
		f.look.erase(k)
	f.look["cu"] = cu
	FighterGenerator._grooming(f, r, cu)
	FighterGenerator._marks(f, r)
	FighterGenerator.physique(f, r, cu)
	var tr: Array = d.get("tracos", [])
	if tr.size() >= 2:
		f.traits = [String(tr[0]), String(tr[1])]
	var ex: Array = (Persona.TRAITS.get(String(f.traits[0]), {"ex": [0, 0]}) as Dictionary)["ex"]
	f.look["ex"] = int(ex[0])
	if RealWorld.is_real(w) and w.week == 0 and not amateur:
		Evidence.historic(f, key)
	f.popularity = clampf(float(d.get("pop", 50)), 1.0, 100.0)
	f.rating = 1000.0 + (float(f.level()) - 44.0) * 17.0 + (int(f.record["w"]) - int(f.record["l"])) * 2.0
	return f


## Cartel da ficha menos `minus` (as lutas da história que ainda não estão na liga).
static func _set_record(f: Fighter, d: Dictionary, minus: Dictionary) -> void:
	var kw: Array = d["kw"]
	var kl: Array = d["kl"]
	var rec: Array = d["rec"]
	var r := {"ko_w": int(kw[0]), "sub_w": int(kw[1]), "dec_w": int(kw[2]), "ko_l": int(kl[0]), "sub_l": int(kl[1]), "dec_l": int(kl[2]),
		"d": int(rec[2]), "nc": int(rec[3])}
	for k: String in minus:
		r[k] = maxi(0, int(r[k]) - int(minus[k]))
	r["w"] = int(r["ko_w"]) + int(r["sub_w"]) + int(r["dec_w"])
	r["l"] = int(r["ko_l"]) + int(r["sub_l"]) + int(r["dec_l"])
	f.record = r


## As lutas de uma lenda na história, por chave do cartel ("ko_w", "d"...).
static func _counts(key: String) -> Dictionary:
	var c := {}
	for it: Dictionary in fights():
		var a := String(it["a"])
		var b := String(it["b"])
		if a != key and b != key:
			continue
		var k := String(it["k"])
		var ck := "d" if k == "e" else ("nc" if k == "nc" else k + ("_w" if a == key else "_l"))
		c[ck] = int(c.get(ck, 0)) + 1
	return c


## Mundo novo, antes do ranking: os feitos à mão que ainda lutam (ex-campeões veteranos e
## prospectos). O cartel deles fica sem as lutas da história até `build` pôr essas lutas na liga.
static func add_active(w: GameWorld) -> void:
	var ids: Dictionary = (w.lore.get("ids", {}) as Dictionary).duplicate()
	var L := legends()
	for key: String in L:
		var d: Dictionary = L[key]
		if not bool(d.get("ativo", false)) or ids.has(key):
			continue
		var f := _make(w, key, d, true)
		_set_record(f, d, _counts(key))
		f.streak = clampi(f.streak, -int(f.record["l"]), int(f.record["w"]))
		w.fighters[f.id] = f
		ids[key] = f.id
	w.lore = {"v": 0, "ids": ids}
	_key_rev = ""


# --- A história no mundo -----------------------------------------------------------------------

## Põe a história no mundo (uma vez por save): as lendas aposentadas, a linhagem de cada cinturão
## antes da gerada, as lutas da história na liga, o Hall da Fama e os prêmios de antes do jogo.
static func build(w: GameWorld) -> void:
	if int(w.lore.get("v", 0)) >= V or doc().is_empty():
		return
	var ids: Dictionary = (w.lore.get("ids", {}) as Dictionary).duplicate()
	var L := legends()
	var actives := {}
	for key: String in ids:
		actives[key] = true
	for key: String in L:
		var d: Dictionary = L[key]
		if ids.has(key) or bool(d.get("ativo", false)):
			continue
		var f := _make(w, key, d, false)
		f.retired = true
		f.team_id = -1
		f.contract = {}
		f.injury = {}
		w.fighters[f.id] = f
		ids[key] = f.id
	w.lore = {"v": 0, "ids": ids, "fill": []}
	_key_rev = ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, "história da liga"])
	# Onde começa a liga gerada de quem ainda luta (a história dele termina antes).
	var first_proc := {}
	for e: Array in w.league_past:
		for side in [1, 2]:
			var id := int(e[side])
			if id >= 0:
				first_proc[id] = mini(int(first_proc.get(id, 1 << 30)), int(e[0]))
	var F := fights()
	var used := {}
	var rows: Array = []
	var dyn_end := {}
	var fill_bouts := {}
	for div: String in (doc().get("linhagem", {}) as Dictionary):
		_division(w, div, F, rng, first_proc, used, rows, dyn_end, fill_bouts)
	# Torneios de uma noite e as lutas marcantes fora de cinturão.
	for i in F.size():
		var it: Dictionary = F[i]
		if used.has(i) or int(it.get("c", 0)) == 1:
			continue
		var wk := week_of(it["d"])
		if _blocked(w, it, wk, first_proc):
			continue
		rows.append(_row(w, it, i, wk, false))
		used[i] = true
	w.league_past.append_array(rows)
	# Quem só existia para fechar os anos do meio: cartel e datas a partir das lutas.
	for fid: int in fill_bouts:
		var ff := w.fighter(fid)
		if ff != null:
			LeaguePast._settle_ghost(w, ff, fill_bouts[fid], rng)
			(w.lore["fill"] as Array).append(fid)
	_settle(w, rows, dyn_end, actives)
	_hall(w)
	_awards(w)
	w.lore["v"] = V
	LeaguePast.rev += 1


## Uma luta da história como linha de `w.league_past` ([semana, vencedor, perdedor, tipo,
## cinturão, nome do vencedor, nome do perdedor, "h:índice"]); quem não é lenda entra só com o nome.
static func _row(w: GameWorld, it: Dictionary, idx: int, wk: int, title: bool) -> Array:
	var a := String(it["a"])
	var b := String(it["b"])
	var ia := -1 if a.begins_with("N:") else id_of(w, a)
	var ib := -1 if b.begins_with("N:") else id_of(w, b)
	return [wk, ia, ib, String(it["k"]), 1 if title else 0, ref_name(a) if ia < 0 else "", ref_name(b) if ib < 0 else "", "h:%d" % idx]


## A luta pega alguém que ainda luta numa data em que ele já está na liga gerada.
static func _blocked(w: GameWorld, it: Dictionary, wk: int, first_proc: Dictionary) -> bool:
	for side: String in ["a", "b"]:
		var r := String(it[side])
		if r.begins_with("N:"):
			continue
		var id := id_of(w, r)
		if first_proc.has(id) and wk >= int(first_proc[id]) - 6:
			return true
	return false


static func _division(w: GameWorld, div: String, F: Array, rng: RandomNumberGenerator, first_proc: Dictionary, used: Dictionary,
		rows: Array, dyn_end: Dictionary, fill_bouts: Dictionary) -> void:
	var reigns: Array = (doc()["linhagem"] as Dictionary).get(div, [])
	var hist: Array = w.title_history.get(div, [])
	# A linhagem gerada começa na primeira entrada que já existe; a da história termina antes.
	var P := w.week
	for h: Dictionary in hist:
		if not bool(h.get("hist", false)):
			P = mini(P, int(h.get("week", w.week)))
	var lim := P - rng.randi_range(6, 16)
	# Mundo real: a história vai até hoje e o último dono é o campeão do elenco.
	var real := RealWorld.is_real(w)
	if real:
		lim = w.week + 1000
	var lineage: Array = []
	var holder := -1
	var holder_key := ""
	var entry: Dictionary = {}
	var last_w := -99999
	var dyn_txt := ""
	var vac_w := -99999
	for rg: Dictionary in reigns:
		var fi := int(rg["luta"])
		var it: Dictionary = F[fi]
		var wk := week_of(it["d"])
		if wk >= lim - 4 or _blocked(w, it, wk, first_proc):
			break
		var row := _row(w, it, fi, wk, true)
		rows.append(row)
		used[fi] = true
		var key := String(rg["id"])
		holder = id_of(w, key)
		holder_key = key
		var opp := String(it["b"])
		var how := String(KIND_HOW.get(String(it["k"]), "venceu %s")) % ref_name(opp)
		if int(it.get("v", 0)) == 1:
			how = "cinturão vago, " + how
		if rg.has("desde"):
			# O interino que virou o campeão linear: o reinado começa na promoção.
			how = "promovido do cinturão interino (%s)" % how
			wk = week_of(rg["desde"])
		entry = {"week": wk, "id": holder, "name": ref_name(key), "how": how, "event": event_name(w, wk), "hist": true, "def": 0}
		lineage.append(entry)
		last_w = wk
		var cut := false
		for di: Variant in rg.get("def", []):
			var d_it: Dictionary = F[int(di)]
			var wd := week_of(d_it["d"])
			if wd >= lim - 4 or _blocked(w, d_it, wd, first_proc):
				cut = true
				break
			rows.append(_row(w, d_it, int(di), wd, true))
			used[int(di)] = true
			if String(d_it["k"]) != "e":
				entry["def"] = int(entry["def"]) + 1
			last_w = wd
		if cut:
			break
		var fim: Dictionary = rg.get("fim", {})
		if fim.is_empty() or String(fim.get("como", "")) != "vago":
			continue
		if fim["d"] is Array:
			var wv := week_of(fim["d"])
			if wv >= lim - 4:
				dyn_txt = String(fim.get("txt", ""))
				break
			entry["fim"] = String(fim.get("txt", ""))
			entry["fim_w"] = wv
			holder = -1
			holder_key = ""
			vac_w = wv
		else:
			dyn_txt = String(fim.get("txt", ""))
			break
	# Disputas de cinturão vago que terminaram empatadas.
	for i in F.size():
		var it2: Dictionary = F[i]
		if String(it2.get("div", "")) != div or int(it2.get("v", 0)) != 1 or String(it2["k"]) != "e" or used.has(i):
			continue
		var we := week_of(it2["d"])
		if we < lim - 4 and not _blocked(w, it2, we, first_proc):
			rows.append(_row(w, it2, i, we, true))
			used[i] = true
	if real:
		_real_tail(w, div, holder, entry, last_w, lineage, hist)
		return
	# A ponta: quem tem o cinturão no fim do que foi feito à mão deixa vago perto do começo da
	# linhagem gerada, ou o perde para os campeões que fecham os anos do meio.
	if holder >= 0:
		_bridge(w, div, holder, holder_key, entry, last_w, lim, dyn_txt, rng, rows, lineage, dyn_end, fill_bouts)
	elif vac_w > -99999 and lim - vac_w > 40:
		_bridge(w, div, -1, "", {}, vac_w, lim, "", rng, rows, lineage, dyn_end, fill_bouts)
	if lineage.is_empty():
		return
	var keep2: Array = hist.filter(func(h: Dictionary) -> bool: return not bool(h.get("hist", false)))
	w.title_history[div] = lineage + keep2


## Mundo real: a linhagem é toda a da história. O último dono é o campeão de hoje (o reinado
## segue aberto e as defesas daqui em diante contam); se o elenco tiver outro campeão, o último da
## história deixa o cinturão vago antes do jogo.
static func _real_tail(w: GameWorld, div: String, holder: int, entry: Dictionary, last_w: int, lineage: Array, hist: Array) -> void:
	if lineage.is_empty():
		return
	var champ := int(w.champions.get(div, -1))
	var keep2: Array = []
	if holder >= 0 and holder == champ:
		entry["def_h"] = int(entry.get("def", 0))
		entry.erase("def")
	else:
		if holder >= 0:
			entry["fim"] = "deixou o cinturão vago"
			entry["fim_w"] = mini(last_w + 8, w.week - 2)
		keep2 = hist.filter(func(h: Dictionary) -> bool: return not bool(h.get("hist", false)) and not bool(h.get("pre", false)))
	w.title_history[div] = lineage + keep2


## Os anos entre o fim da história e o começo da linhagem gerada.
static func _bridge(w: GameWorld, div: String, holder: int, holder_key: String, entry: Dictionary, last_w: int, lim: int, txt: String,
		rng: RandomNumberGenerator, rows: Array, lineage: Array, dyn_end: Dictionary, fill_bouts: Dictionary) -> void:
	var gap := lim - last_w
	if holder >= 0 and gap <= 60:
		var wv := maxi(last_w + 4, lim - rng.randi_range(0, 4))
		entry["fim"] = txt if txt != "" else String(VACATE[rng.randi() % VACATE.size()])
		entry["fim_w"] = wv
		dyn_end[holder_key] = wv
		return
	var t := last_w + (rng.randi_range(20, 44) if holder >= 0 else rng.randi_range(8, 20))
	t -= posmod(t, 4)
	var prev := holder
	var prev_entry := entry
	# A ficha diz como o reinado acabou (aposentou invicto, subiu de categoria...): deixa vago.
	if holder >= 0 and (txt != "" or rng.randf() < 0.4):
		entry["fim"] = txt if txt != "" else String(VACATE[rng.randi() % VACATE.size()])
		entry["fim_w"] = t
		dyn_end[holder_key] = t
		prev = -1
		t += rng.randi_range(8, 16)
		t -= posmod(t, 4)
	var used_names := {}
	var lvl := 82.0
	while t < lim - 8:
		var fl := _filler(w, div, lvl + rng.randf_range(-3.0, 3.0), t, rng)
		fill_bouts[fl.id] = []
		var kind := _kind(rng)
		var row: Array
		var how := ""
		if prev >= 0:
			row = [t, fl.id, prev, kind, 1, "", "", ""]
			how = String(KIND_HOW[kind]) % w.fighter(prev).display_name()
			if fill_bouts.has(prev):
				(fill_bouts[prev] as Array).append(row)
			elif holder_key != "" and prev == holder:
				dyn_end[holder_key] = t + rng.randi_range(8, 40)
		else:
			var nm := _name_only(w, div, rng, used_names)
			row = [t, fl.id, -1, kind, 1, "", String(nm[0]), "n:" + String(nm[1])]
			how = "cinturão vago, " + String(KIND_HOW[kind]) % String(nm[0])
		rows.append(row)
		(fill_bouts[fl.id] as Array).append(row)
		var e := {"week": t, "id": fl.id, "name": fl.display_name(), "how": how, "event": event_name(w, t), "hist": true, "def": 0}
		lineage.append(e)
		fl.titles_won = 1
		# Defesas, até alguém tirar o cinturão (o próximo da fila) ou a história acabar.
		var u := t + rng.randi_range(22, 34)
		u -= posmod(u, 4)
		while u < lim - 8 and rng.randf() < 0.65:
			var nm2 := _name_only(w, div, rng, used_names)
			var k2 := _kind(rng)
			var r2 := [u, fl.id, -1, k2, 1, "", String(nm2[0]), "n:" + String(nm2[1])]
			rows.append(r2)
			(fill_bouts[fl.id] as Array).append(r2)
			e["def"] = int(e["def"]) + 1
			u += rng.randi_range(22, 34)
			u -= posmod(u, 4)
		fl.title_defenses = int(e["def"])
		prev = fl.id
		prev_entry = e
		t = u
	# O último a ter o cinturão deixa vago pouco antes da linhagem gerada.
	if not prev_entry.is_empty() and not prev_entry.has("fim"):
		prev_entry["fim"] = String(VACATE[rng.randi() % VACATE.size()])
		prev_entry["fim_w"] = maxi(t - 20, lim - 4)
		if holder_key != "" and prev == holder:
			dyn_end[holder_key] = int(prev_entry["fim_w"])


static func _kind(rng: RandomNumberGenerator) -> String:
	var x := rng.randf()
	return "ko" if x < 0.42 else ("sub" if x < 0.62 else "dec")


## Um campeão dos anos do meio: gerado com rosto e ficha, aposentado antes do jogo.
static func _filler(w: GameWorld, div: String, lvl: float, wk: int, rng: RandomNumberGenerator) -> Fighter:
	var keep := w.rng
	w.rng = rng
	var f := LeaguePast._ghost(w, div, clampf(lvl, 70.0, 90.0), wk, rng)
	w.rng = keep
	f.popularity = clampf(f.popularity + 20.0, 10.0, 80.0)
	return f


## Desafiante que só tem nome (defesas dos campeões dos anos do meio): [nome, país].
static func _name_only(w: GameWorld, div: String, rng: RandomNumberGenerator, used: Dictionary) -> Array:
	var fem := String(DataDB.division(div).get("sex", "m")) == "f"
	var nat := FighterGenerator.pick_nation(rng, fem, 80.0)
	var origin := NameGenerator.pick_origin(rng, nat, fem)
	var nm := NameGenerator.generate(rng, String(origin["c"]), used, fem, null, nat, {"eth": origin.eth, "born": w.year() - 42})
	var full := (String(nm["last"]) + " " + String(nm["first"])) if bool(nm.get("family_first", false)) else (String(nm["first"]) + " " + String(nm["last"]))
	return [full, nat]


## Datas, sequência e cinturões de cada lenda a partir das lutas que entraram na liga.
static func _settle(w: GameWorld, rows: Array, dyn_end: Dictionary, actives: Dictionary) -> void:
	var by_id := {}
	for e: Array in rows:
		for side in [1, 2]:
			var id := int(e[side])
			if id < 0:
				continue
			if not by_id.has(id):
				by_id[id] = []
			(by_id[id] as Array).append(e)
	var titles := {}
	var defs := {}
	for div: String in w.title_history:
		for h: Dictionary in w.title_history[div]:
			if not bool(h.get("hist", false)):
				continue
			var hid := int(h.get("id", -1))
			titles[hid] = int(titles.get(hid, 0)) + 1
			defs[hid] = int(defs.get(hid, 0)) + int(h.get("def", h.get("def_h", 0)))
	var L := legends()
	var real := RealWorld.is_real(w)
	for key: String in L:
		var f := fighter_of(w, key)
		if f == null:
			continue
		var d: Dictionary = L[key]
		if real and actives.has(key):
			# O campeão do elenco ganhou um cinturão de enfeite ao nascer; valem os da história.
			f.titles_won = 0
			f.title_defenses = 0
		f.titles_won += int(titles.get(f.id, 0))
		f.title_defenses += int(defs.get(f.id, 0))
		if actives.has(key):
			# Quem ainda luta: o cartel volta a ser o da ficha (as lutas da história que caíram no
			# meio da liga gerada não aparecem na lista, mas contam no cartel).
			var back := _counts(key)
			for k: String in back:
				f.record[k] = int(f.record.get(k, 0)) + int(back[k])
			f.record["w"] = int(f.record["ko_w"]) + int(f.record["sub_w"]) + int(f.record["dec_w"])
			f.record["l"] = int(f.record["ko_l"]) + int(f.record["sub_l"]) + int(f.record["dec_l"])
			continue
		var mine: Array = by_id.get(f.id, [])
		mine.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
		var last := int((mine[0] as Array)[0]) if not mine.is_empty() else week_of([2000, 6])
		# O que a ficha diz mais as derrotas para os campeões dos anos do meio.
		for e: Array in mine:
			if int(e[1]) != f.id and int(e[2]) == f.id and String(e[7]) == "":
				var lk := String(e[3]) + "_l"
				f.record[lk] = int(f.record.get(lk, 0)) + 1
				f.record["l"] = int(f.record["l"]) + 1
		var fim: Variant = d.get("fim")
		var ret := last + 12
		if fim is float or fim is int:
			var fw := week_of([int(fim), 10])
			if fw > last + 52:
				# Terminou a carreira longe da liga, nos circuitos.
				f.last_fight_week = fw - 8
				f.streak = -1
				ret = fw
			else:
				f.last_fight_week = last
				ret = maxi(last + 8, fw)
		else:
			f.last_fight_week = last
			ret = int(dyn_end.get(key, last + 12))
		if f.last_fight_week == last:
			var first := String(LeaguePast.result_for(mine[0], f.id)[0]) if not mine.is_empty() else "V"
			var run := 0
			for e: Array in mine:
				if String(LeaguePast.result_for(e, f.id)[0]) != first:
					break
				run += 1
			f.streak = run if first == "V" else (-run if first == "D" else 0)
		if real and d.has("ultima_mma"):
			var date: Array = d.ultima_mma
			f.last_fight_week = _raw_week(int(date[0]), int(date[1]), int(date[2]))
			f.streak = int(d.sequencia_mma)
		f.retired_week = mini(-2, maxi(ret, f.last_fight_week + 2))
		f.wear = maxf(f.wear, f.fights() * 0.05)
		if real:
			Vida.real_retirement(f, d)


## Hall da Fama de antes do jogo (a turma de cada ano), mais quem a linhagem aposentou cedo.
static func _hall(w: GameWorld) -> void:
	var have := {}
	for h: Dictionary in w.hall:
		have[int(h["id"])] = true
	var add: Array = []
	var H: Dictionary = doc().get("hall", {})
	for key: String in H:
		var f := fighter_of(w, key)
		if f == null or have.has(f.id):
			continue
		var it: Array = H[key]
		add.append({"id": f.id, "name": f.display_name(), "year": int(it[0]), "div": f.division, "nation": f.nation,
			"text": String(it[1]), "score": snappedf(Legacy.legacy_score(f), 0.1), "hist": true})
	# Os campeões do fim da história que se aposentaram cedo entram dois anos depois.
	for key: String in legends():
		var f2 := fighter_of(w, key)
		if f2 == null or not f2.retired or have.has(f2.id) or H.has(key) or str(legend(key).get("fim")) != "dyn":
			continue
		var y := int(GameWorld.date_of(f2.retired_week)["year"]) + 2
		if y > 2026 or Legacy.legacy_score(f2) < Legacy.HOF_MIN:
			continue
		var why := "Campe%s dos %s, %s" % ["ã" if f2.is_female() else "ão", Matchmaker.division_name(f2.division, true),
			Fmt.plural(f2.title_defenses, "defesa", "defesas")]
		add.append({"id": f2.id, "name": f2.display_name(), "year": y, "div": f2.division, "nation": f2.nation, "text": why,
			"score": snappedf(Legacy.legacy_score(f2), 0.1), "hist": true})
	add.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["year"]) < int(b["year"]))
	w.hall = add + w.hall


## Prêmios de 2005 a 2020 (lutador, lutadora e luta do ano).
static func _awards(w: GameWorld) -> void:
	var have := {}
	for a: Dictionary in w.awards:
		have[int(a["year"])] = true
	var P: Dictionary = doc().get("premios", {})
	var out: Array = []
	var ys: Array = P.keys()
	ys.sort()
	for ys_k: Variant in ys:
		var y := int(ys_k)
		if have.has(y):
			continue
		var p: Dictionary = P[ys_k]
		var items: Array = []
		for k: String in ["lutador", "lutadora"]:
			if not p.has(k):
				continue
			var f := fighter_of(w, String(p[k]))
			if f == null:
				continue
			items.append({"key": k, "title": "Lutador do ano" if k == "lutador" else "Lutadora do ano", "id": f.id, "name": f.display_name(),
				"text": _year_text(String(p[k]), y)})
		var pair: Array = p.get("luta", [])
		if pair.size() == 2:
			var it := _find_fight(String(pair[0]), String(pair[1]), y)
			if not it.is_empty():
				var ia := -1 if String(pair[0]).begins_with("N:") else id_of(w, String(pair[0]))
				var ib := -1 if String(pair[1]).begins_with("N:") else id_of(w, String(pair[1]))
				var wk := week_of(it["d"])
				var aw := {"key": "luta", "title": "Luta do ano", "name": "%s vs %s" % [ref_name(String(pair[0])), ref_name(String(pair[1]))],
					"text": "%s vs %s, %s" % [ref_name(String(it["a"])), ref_name(String(it["b"])), fight_how(it)], "event": event_name(w, wk), "week": wk}
				if ia >= 0 and ib >= 0:
					aw["a"] = ia
					aw["b"] = ib
				items.append(aw)
		if not items.is_empty():
			out.append({"year": y, "items": items, "hist": true})
	w.awards = out + w.awards


static func _find_fight(a: String, b: String, y: int) -> Dictionary:
	for it: Dictionary in fights():
		if int((it["d"] as Array)[0]) != y:
			continue
		var s := [String(it["a"]), String(it["b"])]
		if s.has(a) and s.has(b):
			return it
	return {}


## O ano da lenda numa frase: o cinturão ganho, as defesas, a vitória marcante.
static func _year_text(key: String, y: int) -> String:
	var wins := 0
	var belt := false
	var defs := 0
	for it: Dictionary in fights():
		if int((it["d"] as Array)[0]) != y or String(it["a"]) != key or String(it["k"]) == "e":
			continue
		wins += 1
		if int(it.get("c", 0)) == 1:
			var reign_start := false
			for div: String in (doc()["linhagem"] as Dictionary):
				for rg: Dictionary in doc()["linhagem"][div]:
					if String(rg["id"]) == key and fights()[int(rg["luta"])] == it:
						reign_start = true
			if reign_start:
				belt = true
			else:
				defs += 1
	if belt and defs > 0:
		return "Conquistou o cinturão e defendeu %s" % Fmt.plural(defs, "vez", "vezes")
	if belt:
		return "Conquistou o cinturão"
	if defs > 0:
		return "Defendeu o cinturão %s" % Fmt.plural(defs, "vez", "vezes")
	return Fmt.plural(wins, "vitória", "vitórias")


## "nocaute (chute alto), 1º round" de uma luta da história.
static func fight_how(it: Dictionary) -> String:
	var h := detail(it, RandomNumberGenerator.new())
	var t := String(h["detail"])
	if not Bout.full_time(h):
		t += ", %dº round" % int(h["round"])
	return t


## Método, detalhe, round e tempo de uma luta da história (o que a ficha não diz, a semente da
## luta decide).
static func detail(it: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var k := String(it["k"])
	var rd := int(it.get("r", 3))
	var det := String(it.get("det", ""))
	var h := {}
	if k == "e":
		h = {"method": "EMP", "detail": "empate", "round": rd, "time": 300.0}
	elif k == "dec":
		var x := r.randf()
		h = {"method": "DEC", "detail": "decisão unânime" if x < 0.68 else ("decisão dividida" if x < 0.9 else "decisão majoritária"), "round": rd, "time": 300.0}
	elif k == "sub":
		h = {"method": "FIN", "detail": "finalização (%s)" % (det if det != "" else "mata-leão"), "round": rd, "time": r.randf_range(40.0, 290.0)}
	else:
		var tko := det in ["socos no chão", "socos", "chutes na perna", "pisão"] or (det == "" and r.randf() < 0.5)
		if tko:
			h = {"method": "TKO", "detail": "nocaute técnico (%s)" % (det if det != "" else "socos"), "round": rd, "time": r.randf_range(30.0, 295.0)}
		else:
			h = {"method": "KO", "detail": "nocaute (%s)" % (det if det != "" else "direto"), "round": rd, "time": r.randf_range(20.0, 295.0)}
	if int(it.get("t", 0)) > 0:
		h["time"] = float(it["t"])
	return h


# --- Para as telas -----------------------------------------------------------------------------

## Os reinados de uma categoria, do primeiro ao de hoje: [{n (nº do campeão; 0 no interino), id,
## name, start, end (semana em que acabou; END_NOW ainda campeão; END_OPEN deixou vago sem data),
## how, event, def, fim, interim}]. O interino não encerra o reinado de quem tem o cinturão.
static func reigns(w: GameWorld, div: String) -> Array:
	var hist: Array = w.title_history.get(div, [])
	var cur := int(w.champions.get(div, -1))
	var out: Array = []
	var n := 0
	for i in hist.size():
		var h: Dictionary = hist[i]
		var id := int(h.get("id", -1))
		var how := String(h.get("how", ""))
		var interim := how.begins_with("interino,")
		var start := int(h.get("week", 0))
		var end := END_OPEN
		if h.has("fim_w"):
			end = int(h["fim_w"])
		else:
			for j in range(i + 1, hist.size()):
				var nx: Dictionary = hist[j]
				if interim or not String(nx.get("how", "")).begins_with("interino,"):
					end = int(nx.get("week", start))
					break
			if end == END_OPEN and id >= 0 and (cur == id or (interim and int(w.interim.get(div, -1)) == id)):
				end = END_NOW
		if not interim:
			n += 1
		var r := {"n": 0 if interim else n, "id": id, "name": String(h.get("name", "")), "start": start, "end": end, "how": how,
			"event": String(h.get("event", "")), "fim": String(h.get("fim", "")), "interim": interim, "hist": bool(h.get("hist", false))}
		r["def"] = int(h["def"]) if h.has("def") else (0 if interim else _defenses(w, id, start, end))
		if _mirror(w):
			var owner := w.fighter(id)
			r.name = owner.display_name() if owner != null else MirrorWorld.athlete(r.name)
			r.how = Mirror.text(r.how)
			r.fim = Mirror.text(r.fim)
			r.event = MirrorWorld.mask(r.event)
		out.append(r)
	return out


## A carreira registra semanas, inclusive antes da semana zero. Não inventar uma
## data de vacância para saves antigos que não têm o fim do reinado.
static func reign_duration(w: GameWorld, r: Dictionary) -> String:
	var end := int(r.end)
	if end == END_OPEN:
		return ""
	var weeks := (w.week if end == END_NOW else end) - int(r.start)
	if weeks < 0:
		return ""
	if weeks == 0:
		return "Menos de 1 semana"
	return Fmt.plural(weeks * 7, "dia", "dias")


## Defesas de um reinado (lutas de cinturão vencidas depois da conquista, dentro do reinado).
static func _defenses(w: GameWorld, id: int, start: int, end: int) -> int:
	var f := w.fighter(id)
	if f == null:
		return 0
	var stop := w.week + 1 if end == END_NOW or end == END_OPEN else end
	var n := 0
	for e: Dictionary in PastFights.of(w, f) + f.history:
		var wk := int(e.get("week", -99999))
		if bool(e.get("title", false)) and String(e.get("res", "")) == "V" and wk > start and wk <= stop:
			n += 1
	return n


## Os campeões coroados entre dois anos (todas as categorias), do que mais defendeu ao que menos.
static func era_champions(w: GameWorld, y0: int, y1: int) -> Array:
	var w0 := _raw_week(y0, 1, 1)
	var w1 := _raw_week(y1 + 1, 1, 1)
	var out: Array = []
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		for r: Dictionary in reigns(w, div):
			if int(r["n"]) > 0 and int(r["start"]) >= w0 and int(r["start"]) < w1:
				r["div"] = div
				out.append(r)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["def"]) > int(b["def"]) if int(a["def"]) != int(b["def"]) else int(a["start"]) < int(b["start"]))
	return out

## A linha da luta da história para `LeaguePast.entry` (round, tempo e golpe da ficha, e o país de
## quem só tem nome).
static func entry_extra(e: Array, h: Dictionary, me_a: bool, w: GameWorld = null) -> void:
	if e.size() < 8:
		return
	var ref := String(e[7])
	if ref.begins_with("h:"):
		var idx := int(ref.substr(2))
		if idx < 0 or idx >= fights().size():
			return
		var it: Dictionary = fights()[idx]
		var r := RandomNumberGenerator.new()
		r.seed = hash([idx, "luta da história"])
		h.merge(detail(it, r), true)
		var opp := String(it["b"] if me_a else it["a"])
		if opp.begins_with("N:"):
			h["opp_nation"] = ref_nation(opp)
		if int(it.get("tor", -1)) >= 0:
			h["note"] = "Torneio de uma noite"
		if String(it.get("nota", "")) != "":
			h["note"] = note_of(e, w)
	elif ref.begins_with("n:"):
		h["opp_nation"] = ref.substr(2)


## A nota de uma luta da história (frase da tela de história), se houver.
static func note_of(e: Array, w: GameWorld = null) -> String:
	if e.size() < 8 or not String(e[7]).begins_with("h:"):
		return ""
	var idx := int(String(e[7]).substr(2))
	if idx < 0 or idx >= fights().size():
		return ""
	var note := String((fights()[idx] as Dictionary).get("nota", ""))
	return Mirror.text(note) if _mirror(w) else note


## As lutas marcantes (com nota), da mais antiga para a mais nova, como estão na liga do save.
static func memorable(w: GameWorld) -> Array:
	var out: Array = []
	for e: Array in w.league_past:
		var n := note_of(e)
		if n != "":
			out.append(e)
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	return out


## Os torneios de uma noite (1993-1996): [{week, winner (id ou -1), name, final}].
static func tournaments(w: GameWorld) -> Array:
	var out: Array = []
	for t: Dictionary in doc().get("torneios", []):
		var it: Dictionary = fights()[int(t["luta"])]
		var wk := week_of(t["d"])
		var winner := ref_name(String(t.a))
		var runner_up := ref_name(String(t.b))
		var note := String(it.get("nota", ""))
		if _mirror(w):
			winner = MirrorWorld.athlete(winner)
			runner_up = MirrorWorld.athlete(runner_up)
			note = Mirror.text(note)
		out.append({"week":wk, "id":id_of(w, String(t.a)), "name":winner, "finalist":runner_up,
			"finalist_id":id_of(w, String(t.b)), "text":fight_how(it), "note":note, "event":event_name(w, wk)})
	return out


## As lendas que estão no save (aposentadas e na ativa), da maior para a menor.
static func legend_fighters(w: GameWorld) -> Array:
	var out: Array = []
	for key: String in (w.lore.get("ids", {}) as Dictionary):
		var f := fighter_of(w, key)
		if f != null:
			out.append(f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return Legacy.legacy_score(a) > Legacy.legacy_score(b))
	return out


# --- Começo de carreira ----------------------------------------------------------------------

## Mensagens do primeiro dia: o que o jogador precisa saber da liga que encontra (quem tem
## cinturão, quem domina, as lendas que ainda lutam, o recorde a bater e a luta que todo mundo
## quer ver). Presidente: a carta do antecessor e o dossiê do matchmaker; empresário: a matéria do
## Combate e o recado do olheiro. [{key, from, t, x, f (ids), act, arg}]
static func briefing(w: GameWorld) -> Array:
	var out: Array = []
	var league := w.league_name()
	var now_y := int(GameWorld.date_of(w.week)["year"])
	var cur: Array = []
	var record := {}
	for div: String in w.champions.keys():
		for r: Dictionary in reigns(w, div):
			if bool(r["interim"]):
				continue
			if record.is_empty() or int(r["def"]) > int(record["def"]):
				record = r.duplicate()
				record["div"] = div
			if int(r["end"]) == END_NOW and w.fighter(int(r["id"])) != null:
				var x := r.duplicate()
				x["div"] = div
				cur.append(x)
	cur.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["def"]) != int(b["def"]):
			return int(a["def"]) > int(b["def"])
		return int(a["start"]) < int(b["start"]))
	var actives: Array = legend_fighters(w).filter(func(f: Fighter) -> bool: return not f.retired and f.titles_won > 0)
	var champ_ids: Array = cur.slice(0, 3).map(func(r: Dictionary) -> int: return int(r["id"]))
	# A luta que todo mundo quer: o campeão que mais defendeu contra o primeiro do ranking
	var fight_txt := ""
	for r: Dictionary in cur:
		var lst: Array = w.rankings.get(String(r["div"]), [])
		if lst.is_empty():
			continue
		var c := w.fighter(int(lst[0]))
		var ch := w.fighter(int(r["id"]))
		if c == null or ch == null:
			continue
		fight_txt = "%s contra %s (%s), pelo cinturão dos %s" % [ch.display_name(), c.display_name(), c.record_text(), Matchmaker.division_name(String(r["div"]), true)]
		break
	var lines: PackedStringArray = []
	if not cur.is_empty():
		var top: Dictionary = cur[0]
		lines.append("%s domina os %s há %s, com %s." % [String(top["name"]), Matchmaker.division_name(String(top["div"]), true),
			_span_txt(w.week - int(top["start"])), Fmt.plural(int(top["def"]), "defesa", "defesas")])
		var newest: Dictionary = cur[cur.size() - 1]
		for r: Dictionary in cur:
			if int(r["start"]) > int(newest["start"]):
				newest = r
		if newest != top:
			var nf := w.fighter(int(newest["id"]))
			lines.append(("A campeã mais nova é %s, dos %s, com o cinturão há %s." if nf != null and nf.is_female() else "O campeão mais novo é %s, dos %s, com o cinturão há %s.") % [
				String(newest["name"]), Matchmaker.division_name(String(newest["div"]), true), _span_txt(w.week - int(newest["start"]))])
	if not actives.is_empty():
		var a: Fighter = actives[0]
		lines.append(("%s, ex-campeã e lenda da casa, ainda luta aos %d anos." if a.is_female() else "%s, ex-campeão e lenda da casa, ainda luta aos %d anos.") % [a.display_name(), w.age_of(a)])
	if not record.is_empty():
		lines.append("O recorde de defesas é de %s: %s nos %s." % [String(record["name"]), Fmt.plural(int(record["def"]), "defesa", "defesas"), Matchmaker.division_name(String(record["div"]), true)])
	if w.is_president():
		var o := org()
		var memo := "Presidente, a %s é sua. Eu cheguei em %d, quando ninguém queria passar o nosso evento na TV, e saio com %s com dono." % [
			league, int(o.get("pres_de", 2001)), Fmt.plural(cur.size(), "cinturão", "cinturões")]
		if not lines.is_empty():
			memo += " " + lines[0]
		if fight_txt != "":
			memo += " A luta que o público pede é %s." % fight_txt
		memo += " Os cards das próximas semanas já estão fechados; os seguintes são seus. Boa sorte. %s" % _initials(String(o.get("presidente", "Walter Brandt")))
		out.append({"key": "hist:carta", "from": String(o.get("presidente", "Walter Brandt")), "t": "Carta do presidente que sai",
			"x": memo, "f": champ_ids, "act": "history", "arg": {"tab": "eras"}})
		out.append({"key": "hist:dossie", "from": "Matchmaker", "t": "A liga que você recebe",
			"x": "%s anos de história, %s. %s Toque para ver os campeões de cada categoria desde 1993." % [now_y - 1993, Fmt.plural(cur.size(), "campeão em atividade", "campeões em atividade"), " ".join(lines.slice(1))],
			"f": actives.slice(0, 3).map(func(f: Fighter) -> int: return f.id), "act": "history", "arg": {"tab": "campeoes"}})
	else:
		var x := "O %s chega a %d com %d anos de história e %s em jogo. %s" % [league, now_y, now_y - 1993, Fmt.plural(cur.size(), "cinturão", "cinturões"), " ".join(lines)]
		if fight_txt != "":
			x += " A luta que todo mundo quer ver: %s." % fight_txt
		out.append({"key": "hist:combate", "from": "Combate", "t": "A história até aqui", "x": x + " Toque para ver os campeões de cada categoria desde 1993.",
			"f": champ_ids, "act": "history", "arg": {"tab": "campeoes"}})
		# O olheiro aponta as promessas sem equipe: é por elas que uma academia nova começa
		var free: Array = Combate.prospects(w, 30).filter(func(f: Fighter) -> bool: return f.team_id < 0).slice(0, 3)
		if not free.is_empty():
			var names: PackedStringArray = []
			for f: Fighter in free:
				names.append("%s (%d anos, %s)" % [f.display_name(), w.age_of(f), Matchmaker.division_name(f.division)])
			out.append({"key": "hist:olheiro", "from": Scouting.scout_name(w), "t": "Promessas sem equipe",
				"x": "Quase todo campeão da história começou numa academia pequena. Hoje, as melhores promessas sem contrato são %s. Quem chegar primeiro leva." % _join_e(names),
				"f": free.map(func(f: Fighter) -> int: return f.id), "act": "market", "arg": {}})
	return out


static func _initials(nm: String) -> String:
	var out := ""
	for p: String in nm.split(" ", false):
		out += p.substr(0, 1).to_upper() + ". "
	return out.strip_edges()


static func _join_e(a: PackedStringArray) -> String:
	if a.size() <= 1:
		return "".join(a)
	return ", ".join(a.slice(0, a.size() - 1)) + " e " + a[a.size() - 1]


static func _span_txt(weeks: int) -> String:
	var months := int(round(maxi(weeks, 1) / 4.345))
	var y := months / 12
	var m := months % 12
	if y <= 0:
		return Fmt.plural(maxi(1, m), "mês", "meses")
	if m == 0:
		return Fmt.plural(y, "ano", "anos")
	return "%s e %s" % [Fmt.plural(y, "ano", "anos"), Fmt.plural(m, "mês", "meses")]


## Põe as mensagens do primeiro dia na caixa de entrada (avisos, sem cobrar decisão).
static func post_briefing(w: GameWorld) -> void:
	for b: Dictionary in briefing(w):
		Inbox._add(w, {"key": b["key"], "cat": "mundo", "from": b["from"], "t": b["t"], "x": b["x"], "f": b["f"], "act": b["act"],
			"arg": b["arg"], "pri": 1}, false)
