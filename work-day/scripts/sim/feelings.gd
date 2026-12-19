extends RefCounted
## Sentimentos direcionais. O vínculo pertence à pessoa que sente. O mesmo
## colega pode ser um amigo para ela e evitar a aproximação do outro lado.
var rules: Dictionary = DB._read("ia/sentimentos.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func read(e: Employee, o: Employee = null) -> Dictionary:
	# Atração é disposição. Interesse é a vontade atual de se aproximar.
	# Para a chefia a condição de consentimento continua em WorkplaceBonds.
	if o == null:
		var blocked := e.assedio > 0
		var boundary := blocked or e.recusou
		var interest := e.atracao_chefe if sim.bonds.willing(e) else 0.0
		return {"attraction": e.atracao_chefe, "interest": interest, "sympathy": e.v("simpatia") * 2.0 - 1.0,
			"blocked": blocked, "boundary": boundary}
	var row: Dictionary = e.relacoes.get(o.id, {})
	var back: Dictionary = o.relacoes.get(e.id, {})
	var blocked := bool(row.get("blocked", false) or back.get("blocked", false))
	var boundary := blocked or bool(row.get("boundary", false) or back.get("boundary", false))
	var sympathy := clampf((float(row.get("amizade", 0)) + float(row.get("impression", 0)) + float(row.get("confianca", 0)) * 0.25) / 100.0, -1, 1)
	var attraction := clampf(float(row.get("atracao", 0)) / 100.0, 0, 1)
	var interest := 0.0
	if attraction > 0.0 and not boundary and sympathy > rules.dislike and e.v("estresse") < 0.78 and e != o:
		if sim.social.peers._eligible(e, o) and sim.social.peers._eligible(o, e):
			interest = clampf(attraction * (0.80 + 0.30 * e.t("romantismo") + 0.4 * sympathy - e.v("estresse") * 0.28), 0, 1)
	return {"attraction": attraction, "interest": interest, "sympathy": sympathy, "blocked": blocked, "boundary": boundary}


func player(e: Employee) -> Dictionary:
	# Só as escolhas da pessoa que joga expressam seu interesse.
	var row: Dictionary = e.mente.get("player_attitude", {})
	var blocked := e.assedio > 0
	var boundary := blocked or e.recusou
	var expressed := float(row.get("expressed", 0))
	return {"attraction": expressed, "interest": 0.0 if boundary or e.gone() else expressed,
		"sympathy": float(row.get("warmth", 0)) / 100.0, "blocked": blocked, "boundary": boundary}


func introduce(e: Employee, others: Array[Employee]) -> void:
	# Pares gerados podem ter química inicial. Não sorteia de novo ao abrir
	# uma ficha, nem sobrescreve paixões de um lado só escritas no elenco.
	for o: Employee in others:
		if o == e or o.gone() or not (e.gerado or o.gerado):
			continue
		if not sim.social.peers._eligible(e, o) or not sim.social.peers._eligible(o, e):
			continue
		var forward := e.rel(o.id)
		var reverse := o.rel(e.id)
		if forward.has("impressions") or reverse.has("impressions") or forward.atracao or reverse.atracao:
			continue
		if minf(float(forward.amizade), float(reverse.amizade)) < -5.0:
			continue
		var pair := e.id + "|" + o.id if e.id < o.id else o.id + "|" + e.id
		var chemistry := float(absi(hash(str(sim.company.id) + "|" + pair)) % 100) / 100.0
		var common := _common(e, o)
		if chemistry < (0.70 if common else 0.84):
			continue
		for who: Employee in [e, o]:
			var other := o if who == e else e
			var relation := who.rel(other.id)
			var affinity := 0.5 - absf(who.t("etica") - other.t("etica"))
			var points := (chemistry - 0.7) * 55.0 + who.t("romantismo") * 21.0 + affinity * 10.0
			relation.atracao = clampf(roundf(points + (9.0 if common else 3.0)), 0.0, 50.0)


static func _common(e: Employee, o: Employee) -> bool:
	for preference: String in e.vida.get("gostos", []):
		if preference in o.vida.get("gostos", []):
			return true
	return false


func label(affinity: float) -> String:
	if affinity <= rules.hate:
		return "Ódio"
	if affinity <= rules.dislike:
		return "Antipatia"
	if affinity >= rules.like:
		return "Simpatia"
	return "Neutro"


func _remember(row: Dictionary, day: int, key: String, note: String) -> bool:
	var history: Array = row.get("impressions", [])
	for memo: Dictionary in history:
		if memo.day == day and memo.kind == key:
			return false
	history.push_front({"day": day, "kind": key, "note": note})
	if history.size() > int(rules.history):
		history.pop_back()
	row["impressions"] = history
	return true


func after_pair(e: Employee, o: Employee, key: String, day: int) -> void:
	if not rules.peers.has(key) or e == o or e.gone() or o.gone():
		return
	var effect: Array = rules.peers[key]
	for who: Employee in [e, o]:
		var other := o if who == e else e
		var row := who.rel(other.id)
		if not _remember(row, day, key, effect[3]):
			continue
		var impression := float(effect[0] if who == e else effect[1])
		var intensity := 0.65 + who.t("empatia") * 0.6 + who.t("lealdade") * 0.25
		if impression < 0.0:
			intensity = 0.65 + who.t("orgulho") * 0.55 + who.t("temperamento") * 0.65
		row.impression = clampf(float(row.get("impression", 0)) + impression * intensity, -100.0, 100.0)
		var change := float(effect[2])
		if change > 0.0:
			var affinity := read(who, other)
			if affinity.boundary or affinity.sympathy < 0.0 or not sim.social.peers._eligible(who, other) or not sim.social.peers._eligible(other, who):
				change = 0.0
			else:
				change *= (0.25 + who.t("romantismo")) * (1.3 if _common(who, other) else 0.75)
		who.add_rel(other.id, "atracao", change)
		sim.bonds.touch(who)


func after_manager(e: Employee, action: String, result := "") -> void:
	if e.gone() or result in ["repeat", "expired"]:
		return
	var key := action if result.is_empty() else result
	var note := ""
	if result != "":
		note = str(sim.bonds.data.outcomes[key][2])
	elif rules.boss.has(action):
		note = str(DB.boss_actions[action].nome)
	else:
		return
	var row: Dictionary = e.mente.get("player_attitude", {})
	e.mente["player_attitude"] = row
	if action in ["flertar", "sair_junto", "start_relationship", "couple_check"] or result in ["yes", "date", "couple", "stay"]:
		row.expressed = 1.0
	if e.recusou or result in ["end", "withdraw", "harass"]:
		row.expressed = 0.0
	if not _remember(row, sim.social.runtime_day(sim.day), key, note):
		return
	var effect: Array = rules.boss.get(key, [0, 0])
	row.warmth = clampf(float(row.get("warmth", 0)) + float(effect[1]), -100, 100)
	var change := float(effect[0]) / 100.0
	if change > 0.0:
		# Ajudar ou elogiar não compra interesse. Só há crescimento numa
		# relação em que já existe atração, afinidade e segurança.
		if e.recusou or e.assedio > 0 or e.atracao_chefe < 0.12 or e.v("simpatia") < 0.50 or e.v("medo") > 0.45 or sim.bonds.committed(e):
			change = 0.0
		else:
			change *= 0.25 + e.t("romantismo")
	elif change < 0.0:
		change *= 0.65 + e.t("orgulho") * 0.5 + e.t("etica") * 0.45
	e.atracao_chefe = clampf(e.atracao_chefe + change, 0, 1)
	sim.bonds.touch(e)


# Somente dados do vínculo. A rotina física, convites pendentes e travas
# momentâneas nunca voltam de uma sessão de jogo anterior.
const TIE_FIELDS := ["amizade", "atracao", "confianca", "respeito_profissional", "impression",
	"impressions", "stage", "boundary", "blocked", "turned_down", "bond_day", "conflict_day"]
const EXTRA_FIELDS := ["player_attitude", "boss_bond", "peer_partner", "peer_conflict", "peer_incident", "peer_note"]


func save_tie(row: Dictionary, day: int) -> Dictionary:
	var out := {}
	for key: String in TIE_FIELDS:
		if row.has(key):
			out[key] = row[key]
	for key: String in ["bond_day", "conflict_day"]:
		if out.has(key):
			out[key] = int(out[key]) - day
	return out


func _history(source: Variant) -> Array:
	var out: Array = []
	if source is Array:
		for item: Variant in source:
			if item is Dictionary and item.get("note") is String and item.get("kind") is String and (item.get("day") is float or item.get("day") is int):
				out.append({"kind": str(item.kind).left(40), "note": str(item.note).left(200), "day": int(item.day)})
			if out.size() >= int(rules.history):
				break
	return out


func restore_tie(row: Dictionary, source: Dictionary) -> void:
	for key: String in TIE_FIELDS:
		var v: Variant = source.get(key)
		match key:
			"impressions":
				if v is Array:
					row[key] = _history(v)
			"boundary", "blocked", "turned_down":
				if v is bool:
					row[key] = v
			"stage":
				if v in ["flirt", "date", "couple"]:
					row[key] = v
			"bond_day", "conflict_day":
				if v is float or v is int:
					row[key] = mini(0, int(v))
			_:
				if v is float or v is int:
					row[key] = clampf(float(v), 0.0 if key == "atracao" else -100.0, 100.0)


func save_person(e: Employee, day: int) -> Dictionary:
	var out := {}
	for key: String in EXTRA_FIELDS:
		if e.mente.has(key):
			out[key] = e.mente[key]
	if out.has("boss_bond"):
		var bond: Dictionary = out.boss_bond.duplicate()
		bond.offer = ""
		bond.days = {}
		bond.since = int(bond.since) - day
		bond.next_offer = int(bond.get("next_offer", 0)) - day
		bond.erase("friend_day")
		out.boss_bond = bond
	if out.has("player_attitude") or e.recusou or e.assedio > 0 or e.caso:
		out.merge({"attraction":e.atracao_chefe, "warmth":e.estado.simpatia, "respect":e.estado.respeito,
			"fear":e.estado.medo, "reports":e.assedio, "refused":e.recusou, "dates":e.encontros})
	return out


func restore_person(e: Employee, d: Dictionary, ids: Dictionary) -> void:
	for key: String in ["peer_incident", "peer_conflict"]:
		var item: Variant = d.get(key)
		if item is Dictionary and ids.has(item.get("other")) and item.other != e.id:
			if key == "peer_conflict":
				item["mediation"] = bool(item.get("mediation", false))
			e.mente[key] = item
	if d.get("peer_note") is String:
		e.mente.peer_note = str(d.peer_note).left(200)
	var partner: Employee = ids.get(d.get("peer_partner"))
	if partner != null and partner != e:
		var tie := e.rel(partner.id)
		if tie.get("stage") in ["couple", "date"] and not tie.get("boundary", false) and not tie.get("blocked", false):
			e.mente.peer_partner = partner.id
	if d.get("player_attitude") is Dictionary:
		var p: Dictionary = d.player_attitude
		e.mente.player_attitude = {"impressions": _history(p.get("impressions")), "warmth": clampf(float(p.get("warmth", 0)), -100.0, 100.0),
			"expressed": clampf(float(p.get("expressed", 0)), 0, 1)}
	if d.get("boss_bond") is Dictionary:
		var b: Dictionary = d.boss_bond
		if b.get("stage") in ["neutral", "friend", "interest", "ambiguous", "planned", "dated", "together", "boundary", "ended", "report"]:
			b.merge({"offer": "", "days": {}, "since": 0, "last": "", "score": 0})
			e.mente.boss_bond = b
			e.caso = b.stage == "together"
	if d.has("attraction"):
		e.atracao_chefe = clampf(float(d.attraction), 0, 1)
		e.estado.simpatia = clampf(float(d.get("warmth", 50)), 0, 100)
		e.estado.respeito = clampf(float(d.get("respect", 50)), 0, 100)
		e.estado.medo = clampf(float(d.get("fear", 20)), 0, 100)
		e.assedio = maxi(0, int(d.get("reports", 0)))
		e.recusou = bool(d.get("refused", false)) or e.assedio > 0
		e.encontros = maxi(0, int(d.get("dates", 0)))
