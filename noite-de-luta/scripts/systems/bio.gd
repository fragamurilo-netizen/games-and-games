class_name Bio
extends RefCounted
## A vida de cada lutador: de onde veio (cidade e região pela cultura), como começou, o que fazia
## antes, o que o move, uma mania, o dom raro (quando tem) e a linha do tempo da carreira (das
## lutas de antes do jogo e das de dentro). Os textos saem de `data/world/bio.json` e da semente
## do lutador. A cronologia usa o cartel, a cidade e a semana de entrada no mundo.

const Profile := preload("res://scripts/generation/generated_profile.gd")

static var _doc: Dictionary = {}
static var _region_of: Dictionary = {}


static func doc() -> Dictionary:
	if _doc.is_empty():
		var f := FileAccess.open("res://data/world/bio.json", FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_doc = parsed if parsed is Dictionary else {"homes": {}}
	return _doc


static func _rng(f: Fighter, salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d:%d:%s" % [f.id, f.face_seed, salt])
	return r


## A cultura de nome do lutador ("dag", "us"...; a de casa em "us+dag").
static func culture(f: Fighter) -> String:
	return String(f.look.get("cu", "")).split("+")[0]


static func family_culture(f: Fighter) -> String:
	var c := String(f.look.get("cu", "")).split("+")
	return String(c[1]) if c.size() > 1 and String(c[1]) != "m" else ""


# --- Terra ---------------------------------------------------------------------------------

## Cidade natal de quem tem a cultura `cult` no país `nation` ("" = a lista comum do país).
static func home(rng: RandomNumberGenerator, nation: String, cult: String) -> String:
	var hn: Dictionary = (doc().get("homes", {}) as Dictionary).get(nation, {})
	var h: Dictionary = hn.get(cult.split("+")[0], hn.get("*", {}))
	var cities: Array = h.get("cities", [])
	if cities.is_empty():
		return ""
	# As primeiras da lista são as maiores: saem mais.
	var i := int(floor(pow(rng.randf(), 1.6) * float(cities.size())))
	return String(cities[clampi(i, 0, cities.size() - 1)])


static func region(f: Fighter) -> String:
	return region_at(f.nation, f.city)


## Região de uma cidade do país ("Makhachkala" → "Daguestão", "Recife" → "Nordeste"; "" sem região).
static func region_at(nation: String, city: String) -> String:
	var key := nation + ":" + city
	if _region_of.has(key):
		return _region_of[key]
	var out := ""
	var homes: Dictionary = (doc().get("homes", {}) as Dictionary).get(nation, {})
	for c: String in homes:
		if ((homes[c] as Dictionary).get("cities", []) as Array).has(city):
			out = String((homes[c] as Dictionary).get("region", ""))
			break
	if out == "":
		for c: Array in DataDB.cities(nation):
			if String(c[0]) == city and c.size() > 2:
				out = String(c[2])
				break
	_region_of[key] = out
	return out


## "Grozny, Chechênia" ou "Recife, Nordeste" ou só a cidade.
static func hometown(f: Fighter) -> String:
	var r := region(f)
	if f.city == "":
		return DataDB.nation_name(f.nation)
	return "%s, %s" % [f.city, r] if r != "" else f.city


## "chechena" para quem tem nome de uma cultura que não é a do país (a família veio de fora).
static func heritage(f: Fighter) -> String:
	var her: Dictionary = doc().get("heritage", {})
	var fam := family_culture(f)
	if fam != "" and her.has(fam):
		return String(her[fam])
	var c := culture(f)
	var main := ""
	var best := -1.0
	for o: Dictionary in DataDB.origins(f.nation):
		if float(o.get("w", 0.0)) > best and not o.has("h"):
			best = float(o["w"])
			main = String(o["c"])
	# Dentro do próprio país (o daguestanês na Rússia) a terra já diz tudo.
	if c == "" or c == main or not her.has(c) or ((doc().get("homes", {}) as Dictionary).get(f.nation, {}) as Dictionary).has(c):
		return ""
	return String(her[c])


# --- Raridades -----------------------------------------------------------------------------

static func gift(f: Fighter) -> Dictionary:
	if f.gift == "":
		return {}
	return (doc().get("gifts", {}) as Dictionary).get(f.gift, {})


static func gift_name(f: Fighter) -> String:
	return String(gift(f).get("name", ""))


## Uma arte rara para o país dele, de vez em quando ("" = segue a escola da terra).
static func rare_base(rng: RandomNumberGenerator, fem: bool) -> String:
	if rng.randf() >= float(doc().get("rare_base_chance", 0.0)):
		return ""
	var w := {}
	var table: Dictionary = doc().get("rare_bases", {})
	for k: String in table:
		var m := float(Styles.base(k).get("fem", 1.0)) if fem else 1.0
		if m > 0.0:
			w[k] = float(table[k]) * m
	return "" if w.is_empty() else String(RngUtil.weighted_key(rng, w))


## Sorteia o dom (ou nenhum) e soma os pontos dele aos atributos e ao teto.
static func roll_gift(rng: RandomNumberGenerator, f: Fighter) -> void:
	if rng.randf() >= float(doc().get("gift_chance", 0.0)):
		return
	var fam := Styles.family(f.base)
	var w := {}
	var gifts: Dictionary = doc().get("gifts", {})
	for k: String in gifts:
		var need := String((gifts[k] as Dictionary).get("fam", ""))
		if need == "" or need == fam or fam == "completa":
			w[k] = float((gifts[k] as Dictionary).get("w", 1.0))
	if w.is_empty():
		return
	f.gift = String(RngUtil.weighted_key(rng, w))
	var g: Dictionary = gifts[f.gift]
	for a: String in (g.get("attrs", {}) as Dictionary):
		f.attrs[a] = clampf(float(f.attrs.get(a, 50.0)) + float(g["attrs"][a]), 20.0, 99.0)
	f.potential = clampf(maxf(f.potential, float(f.level())) + float(g.get("potential", 0.0)), 0.0, 97.0)


# --- Vida ----------------------------------------------------------------------------------

static func _fill(t: String, f: Fighter, age: int) -> String:
	var fem := f.is_female()
	return t.format({"age": age, "city": f.city if f.city != "" else DataDB.nation_name(f.nation), "art": Styles.name(f.base) if I18n.lang == "de" else Styles.name(f.base).to_lower(),
		"o": "a" if fem else "o", "ao": "ã" if fem else "ão", "ele": "ela" if fem else "ele", "dele": "dela" if fem else "dele"})


## De três a seis frases curtas sobre ele: terra, começo, o caminho até o MMA (Trajetoria), a vida
## antes, uma virada ou a família, o que o move (pela idade) e a mania.
static func lines(w: GameWorld, f: Fighter) -> Array:
	# Lutador do Mundo real com a história escrita no arquivo (vale mais que a da lenda).
	var rb := RealWorld.bio_of(f)
	if not rb.is_empty():
		return rb
	# Lenda da história feita à mão: a biografia escrita para ela.
	var hb := History.bio(w, f)
	if not hb.is_empty():
		return hb.duplicate()
	var d := doc()
	var rng := _rng(f, "vida")
	var out: Array = []
	var fem := f.is_female()
	var her := heritage(f)
	var born := "Nascid%s em %s" % ["a" if fem else "o", hometown(f)]
	out.append("%s, de família %s." % [born, her] if her != "" else born + ".")
	# Como começou: a frase da cultura quando a arte bate, senão a da arte.
	var st: Dictionary = (d.get("start", {}) as Dictionary).get(f.base, (d.get("start", {}) as Dictionary).get("*", {}))
	var sc: Dictionary = (d.get("start_by_culture", {}) as Dictionary).get(culture(f), {})
	if not sc.is_empty() and (sc.get("arts", []) as Array).has(f.base) and rng.randf() < 0.75:
		st = sc
	var ages: Array = st.get("age", [10, 16])
	var debut := debut_age(w, f)
	var age := mini(rng.randi_range(int(ages[0]), int(ages[1])), maxi(5, debut - 2))
	var ls: Array = st.get("lines", [])
	# O caminho: quem chegou tarde ou é prodígio conta o começo do jeito dele; os outros contam o
	# começo e, depois, o que conquistaram antes do MMA (seleção, faculdade, estádio, faixa).
	var kind := String(Trajetoria.of(f)[0])
	var path := Trajetoria.line(f, _rng(f, "caminho"), debut)
	if kind in ["tardio", "prodigio"] and path != "":
		out.append(path)
	else:
		if not ls.is_empty():
			out.append(_fill(String(ls[rng.randi() % ls.size()]), f, age))
		if path != "":
			out.append(path)
	var jobs: Array = d.get("jobs", [])
	if not jobs.is_empty() and kind != "prodigio" and rng.randf() < (0.35 if path != "" else 0.6):
		out.append(_fill(String(jobs[rng.randi() % jobs.size()]), f, age))
	# Uma virada na vida ou a família (sorteio à parte: não muda as frases de antes).
	var r2 := _rng(f, "virada")
	var life: Array = d.get("turn" if r2.randf() < 0.5 else "family", [])
	if not life.is_empty() and r2.randf() < 0.55:
		out.append(_fill(String(life[r2.randi() % life.size()]), f, age))
	var now := w.age_of(f)
	var drive: Array = d.get("drive", [])
	if now <= 23 and r2.randf() < 0.5:
		drive = d.get("drive_young", drive)
	elif now >= 33 and r2.randf() < 0.6:
		drive = d.get("drive_vet", drive)
	var quirk: Array = d.get("quirk", [])
	var r := rng.randf()
	if not drive.is_empty() and r < 0.7:
		out.append(_fill(String(drive[rng.randi() % drive.size()]), f, age))
	if not quirk.is_empty() and (r >= 0.45 or out.size() < 3):
		out.append(_fill(String(quirk[rng.randi() % quirk.size()]), f, age))
	return out


## Idade na estreia profissional (a de hoje para quem ainda é amador).
static func debut_age(w: GameWorld, f: Fighter) -> int:
	var past := PastFights.of(w, f)
	var wk := w.week
	if not past.is_empty():
		wk = int((past[0] as Dictionary)["week"])
	elif not f.history.is_empty():
		wk = int((f.history[0] as Dictionary)["week"])
	var dt := GameWorld.date_of(wk)
	return f.age(int(dt["year"]), int(dt["month"]))


## Os momentos da carreira, do mais antigo para o mais novo: [{week, year, title, text, tone}]
## (tone: "gold" cinturão, "good", "bad", "").
static func timeline(w: GameWorld, f: Fighter) -> Array:
	var all: Array = PastFights.of(w, f).duplicate()
	all.append_array(f.history)
	var out: Array = []
	var circuit := f.vida.has("circuito") and not RealWorld.is_real_fighter(f) and not History.is_pre_game(w, f)
	if circuit:
		var amateur := Profile.amateur_stage(f, all)
		if not amateur.is_empty():
			out.append(amateur)
	# A vida fora do octógono (casamento, filho, faixa, a volta...) entra na mesma linha do tempo.
	for e: Array in Vida.log_of(f):
		out.append({"week": int(e[0]), "year": int(GameWorld.date_of(int(e[0]))["year"]), "title": String(e[2]), "text": String(e[3]), "tone": String(e[4])})
	# As viradas da carreira (Fase) e o dia em que virou a sensação.
	for e2: Array in Fase.arc(f).slice(maxi(0, Fase.arc(f).size() - 6)):
		var k := String(e2[1])
		out.append({"week": int(e2[0]), "year": int(GameWorld.date_of(int(e2[0]))["year"]), "title": Fase.name_of(f, k),
			"text": Fase.cause_text(w, f, k, String(e2[2]), int(e2[4]) if e2.size() > 4 else -1), "tone": "good" if int(Fase.KINDS[k]["tone"]) > 0 else "bad"})
	if f.vida.has("sens"):
		var since := int(f.vida.sens.s)
		out.append({"week": since, "year": int(GameWorld.date_of(since)["year"]), "title": "A sensação", "text": "O nome mais comentado da categoria.", "tone": "good"})
	if all.is_empty():
		return out
	var add := func(h: Dictionary, title: String, text: String, tone: String) -> void:
		out.append({"week": int(h["week"]), "year": int(GameWorld.date_of(int(h["week"]))["year"]), "title": title, "text": text, "tone": tone})
	var how := func(h: Dictionary) -> String:
		var t := String(h.get("detail", ""))
		if not Bout.full_time(h):
			t += ", %dº round" % int(h.get("round", 1))
		return t
	var first: Dictionary = all[0]
	var tpl: String = {"V": "Vence %s por %s.", "D": "Perde para %s por %s.", "E": "Empata com %s por %s."}.get(String(first["res"]), "Enfrenta %s por %s.")
	var ev := String(first.get("event", ""))
	if ev != "":
		tpl = tpl.trim_suffix(".") + " em %s."
	add.call(first, "Estreia profissional", tpl % ([String(first["opp_name"]), how.call(first), ev] if ev != "" else [String(first["opp_name"]), how.call(first)]), "")
	var streak := 0
	var best := 0
	var best_end := -1
	var first_loss := false
	var belts := 0
	var top := -1
	var top_w := -1
	var international := -1
	var opponent_country := ""
	for i in all.size():
		var h: Dictionary = all[i]
		var res := String(h["res"])
		if res == "V":
			streak += 1
			# Adversário de outro país não implica viagem para o exterior.
			if circuit and international < 0 and int(h.get("tier", 0)) >= 1:
				var nation := String(h.get("opp_nation", ""))
				if nation == "":
					var rival := w.fighter(int(h.get("opp", -1)))
					if rival != null:
						nation = rival.nation
				if nation != "" and nation != f.nation:
					opponent_country = nation
					international = i
			if streak > best:
				best = streak
				best_end = i
			if bool(h.get("title", false)):
				belts += 1
				if belts == 1:
					add.call(h, "Campe%s" % ("ã" if f.is_female() else "ão"), "Conquista o cinturão contra %s: %s. %s." % [String(h["opp_name"]), how.call(h), String(h.get("event", ""))], "gold")
			elif i > 0 and h.has("opp_rec"):
				var ow := int(String(h["opp_rec"]).split("-")[0])
				if ow > top_w and int(h.get("tier", 0)) >= 1:
					top_w = ow
					top = i
		else:
			if res == "D":
				if not first_loss and i >= 3:
					add.call(h, "Primeira derrota", "Cai para %s: %s." % [String(h["opp_name"]), how.call(h)], "bad")
				first_loss = true
				if bool(h.get("dethroned", false)) or (bool(h.get("title", false)) and belts > 0):
					add.call(h, "Perde o cinturão", "%s leva o título: %s." % [String(h["opp_name"]), how.call(h)], "bad")
			streak = 0
	# Defesa é vencer pelo cinturão já sendo o dono dele: outro cinturão ou a reconquista não contam.
	if f.title_defenses > 0:
		var last_def: Dictionary = {}
		var held := false
		for h: Dictionary in all:
			if not bool(h.get("title", false)):
				continue
			if String(h["res"]) == "V" and held:
				last_def = h
			held = String(h["res"]) != "D"
		if not last_def.is_empty():
			add.call(last_def, Fmt.plural(f.title_defenses, "defesa de cinturão", "defesas de cinturão"), "A mais recente contra %s." % String(last_def["opp_name"]), "gold")
	if top >= 0 and belts == 0:
		var h2: Dictionary = all[top]
		add.call(h2, "A maior vitória", "Bate %s (%s): %s." % [String(h2["opp_name"]), String(h2["opp_rec"]), how.call(h2)], "good")
	if best >= 4:
		add.call(all[best_end], "%d vitórias seguidas" % best, "A maior sequência da carreira.", "good")
	if international > 0:
		var win: Dictionary = all[international]
		var week := int(win.week)
		if not out.any(func(item: Dictionary) -> bool: return int(item.week) == week):
			var text := "Supera %s (%s) por %s." % [win.opp_name, DataDB.nation_name(opponent_country), how.call(win)]
			add.call(win, "Vitória no circuito internacional", text, "good")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["week"]) < int(b["week"]))
	return out
