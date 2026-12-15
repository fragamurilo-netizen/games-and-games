extends RefCounted
## Circuito de boxe profissional. O calendário, o sorteio, as bolsas e os
## títulos ficam separados das três carreiras de MMA. Os retratos e a
## transmissão recebem os mesmos objetos Fighter das fichas do circuito.
const Match := preload("res://scripts/systems/boxing_match.gd")
const PATH := "user://boxe.cpb"
const LIMIT := 14
# Código de constituição física, nome da divisão, limite em kg e título.
const DIVISIONS := [
	["M57", "Pena", 57.15, 12], ["M61", "Leve", 61.24, 12],
	["M66", "Meio-médio", 66.68, 12], ["M70", "Médio", 72.57, 12],
	["M84", "Meio-pesado", 79.38, 12], ["M120", "Pesado", 0.0, 12],
	["F52", "Mosca feminino", 50.8, 10], ["F61", "Leve feminino", 61.24, 10]]
const STYLES := {"pressao":"Pressão", "distancia":"Longa distância", "contra":"Contra-ataque", "corpo":"Golpes no corpo", "equilibrado":"Completo"}
const PLANS := {"equilibrado":"Equilíbrio", "pressao":"Pressão", "distancia":"Distância", "contra":"Contra-ataque", "corpo":"Tronco", "clinch":"Amarrar"}
const CAMP := {"manoplas":["maos", "qi"], "pernas":["movimentacao", "cardio"], "sparring":["defesa","velocidade"], "forca":["potencia","forca"]}
const GYMS := {"manoplas":"Manoplas", "pernas":"Passos", "sparring":"Sparring", "forca":"Força"}
const VENUES := ["São Paulo", "Las Vegas", "Londres", "Cidade do México", "Tóquio", "Manchester", "Nova York", "Buenos Aires", "San Juan", "Montréal", "Los Angeles", "Dublin"]
const MARKETS := ["USA","MEX","GBR","JPN","UKR","ARG","BRA","FRA","CUB","AUS","CAN","PHI","ESP","ITA","GER","KAZ","THA","NGA"]
const FOCUS := {"pressao":["potencia","cardio"],"distancia":["maos","movimentacao"],"contra":["qi","defesa"],"corpo":["forca","potencia"],"equilibrado":["velocidade","maos"]}
var w := GameWorld.new()
var player := 0
var balance := 0
var cycle := 0
var crowns := []
var ladder := []
var archive := []
var journal := []
var pending := {}
var loaded_backup := false


func generate(seed_value: int) -> void:
	w = GameWorld.new()
	loaded_backup = false
	w.seed = seed_value
	w.rng.seed = seed_value
	crowns = []
	ladder = []
	player = 0
	cycle = 0
	balance = 0
	pending = {}
	archive = []
	journal = []
	for d in DIVISIONS.size():
		var ids := []
		for j in LIMIT:
			var age := w.rng.randi_range(19, 25) if j >= 10 else w.rng.randi_range(24, 34)
			var f := _boxer(d, j, age)
			ids.append(f.id)
		ladder.append(ids)
		crowns.append(ids[0])


func _boxer(d: int, position: int, age: int) -> Fighter:
	var rng := w.rng
	var country: String = MARKETS[rng.randi_range(0, MARKETS.size()-1)]
	var level := 86.0 - position * 2.52 + rng.randf_range(-1.6, 1.6)
	var f := FighterGenerator.make(w, DIVISIONS[d][0], level, age, false, country)
	f.base = "boxe"
	f.base2 = ""
	f.path = ""
	f.look.bx_div = d
	# A divisão de origem fornece o molde do corpo. O peso fora da
	# pesagem deve acompanhar o limite específico do boxe.
	var limit := float(DIVISIONS[d][2])
	f.natural_kg = snappedf(limit * (1.03 + (f.face_seed % 70) * 0.001) if limit > 0 else clampf(f.natural_kg,94,130),0.01)
	f.look.body_kg = f.natural_kg
	var style: String = STYLES.keys()[(position + d + w.seed % 5) % 5]
	f.look.bx_style = style
	f.southpaw = rng.randf() < 0.211
	f.condition = 100.0
	f.wear = 0.0
	f.rating = 1800 - position * 48
	f.streak = 0
	f.last_fight_week = -99
	f.rest_until = 0
	f.history.clear()
	f.popularity = clampf(level - 48.0 + (35 if position == 0 else 0), 5.0, 100.0)
	f.potential = maxf(f.potential, 89.0 if position >= 10 else level + 2)
	for key in ["maos","defesa","movimentacao","potencia","velocidade","cardio","queixo","forca","qi","coracao","clinch"]:
		var emphasis := 8 if key in FOCUS[style] else (3 if key == "maos" else 0)
		f.attrs[key] = clampf(roundf(level + rng.randfn(0.0, 5.8) + emphasis), 34, 98)
	var wins := rng.randi_range(2, 6) if position >= 10 else mini((age - 17) * 4, rng.randi_range(15, 31) - position)
	var losses := rng.randi_range(0, 1 if position >= 10 else 4)
	var ko := roundi(wins * clampf((f.a("potencia") - 22) / 100.0 + rng.randf_range(-0.14,0.23), 0.11, 0.92))
	var stopped := rng.randi_range(0, mini(losses, 2))
	f.record = {"w":wins, "l":losses,"d":0,"nc":0,"ko_w":ko,"ko_l":stopped,"sub_w":0,"sub_l":0,"dec_w":wins-ko,"dec_l":losses-stopped}
	f.title_defenses = 0
	f.titles_won = int(position == 0)
	w.fighters[f.id] = f
	return f


func div_of(id: int) -> int:
	return int(w.fighter(id).look.bx_div)


func rank_of(id: int) -> int:
	return ladder[div_of(id)].find(id)


func choose(id: int) -> void:
	if player != 0 or not w.fighters.has(id):
		return
	player = id
	balance = 3000


func options() -> Array:
	var d := div_of(player)
	var rank := rank_of(player)
	var ids: Array = ladder[d]
	var out := []
	# O primeiro colocado sempre pode desafiar o campeão. Do 2º
	# e do 3º, é preciso vencer duas seguidas para furar a fila.
	if rank == 1 or (rank in [2, 3] and w.fighter(player).streak >= 2):
		out.append(ids[0])
	var last := int(journal[0].b) if not journal.is_empty() else -1
	var candidates := []
	for id: int in ids:
		var pos := ids.find(id)
		if id == player or pos == 0:
			continue
		if (rank == 0 and pos > 4) or (rank > 0 and (pos < rank - 3 or pos > rank + 2)):
			continue
		if id == last:
			candidates.append(id)
			continue
		out.append(id)
	out.append_array(candidates)
	return out


func quote(a: int, b: int) -> Dictionary:
	var d := div_of(a)
	var title: bool = a == crowns[d] or b == crowns[d]
	var high := mini(rank_of(a), rank_of(b))
	var n := int(DIVISIONS[d][3]) if title else (10 if high <= 3 else (8 if high < 8 else (6 if cycle > 0 else 4)))
	var purse := 1300 + roundi(220000 * pow((LIMIT - high) / float(LIMIT), 4.5)) + (370000 if title else 0)
	var date := maxi(w.week + 8, maxi(w.fighter(a).rest_until,w.fighter(b).rest_until) + 5)
	return {"a":a,"b":b,"div":d,"rounds":n,"title":title,"week":date,"gross":purse,
		"venue":VENUES[(a + b + cycle + w.seed) % VENUES.size()]}


func book(b: int, focus: String) -> bool:
	if player == 0 or not pending.is_empty() or not CAMP.has(focus) or not options().has(b):
		return false
	pending = quote(player, b)
	var f := w.fighter(player)
	for attr in CAMP[focus]:
		f.attrs[attr] = snappedf(minf(99, f.a(attr) + (2.3 if f.a(attr) < f.potential else 0.45)), 0.01)
	pending.focus = focus
	_prepare(pending)
	return true


func _prepare(row: Dictionary) -> void:
	row.seed = w.rng.randi()
	row.plans = []
	# A transmissão só lê esta fotografia da pesagem. Evolução do
	# elenco e visitas à TV não alteram os sorteios da noite.
	row.red = w.fighter(row.a).to_dict().duplicate(true)
	row.blue = w.fighter(row.b).to_dict().duplicate(true)


func open_match(row: Dictionary):
	var match_engine := Match.new()
	match_engine.setup(Fighter.from_dict(row.red.duplicate(true)), Fighter.from_dict(row.blue.duplicate(true)), row.rounds, row.seed)
	return match_engine


func simulate(plans: Array = []) -> Dictionary:
	if pending.is_empty():
		return {}
	var engine = open_match(pending)
	for pair: Array in plans:
		if not engine.result.is_empty():
			break
		engine.run_round(pair[0], pair[1])
	return engine.run_all()


func _update(row: Dictionary, result: Dictionary) -> void:
	var d := int(row.div)
	var ids := [int(row.a), int(row.b)]
	var win := int(result.winner)
	var ko: bool = result.method in ["KO","TKO"]
	var gap := w.fighter(ids[0]).rating - w.fighter(ids[1]).rating
	var change := (0.5 if win < 0 else float(win == 0)) - 1.0 / (1.0 + pow(10.0, -gap / 400.0))
	for i in 2:
		var f := w.fighter(ids[i])
		f.last_fight_week = int(row.week)
		f.rating += change * (96 if i == 0 else -96)
		f.rest_until = int(row.week) + (10 if ko and win == 1-i else 2)
		f.record["w" if i == win else ("d" if win < 0 else "l")] += 1
		f.streak = maxi(1, f.streak + 1) if win == i else (0 if win < 0 else mini(-1, f.streak-1))
		if win >= 0:
			f.record[("ko_" if ko else "dec_") + ("w" if win == i else "l")] += 1
		f.popularity = clampf(f.popularity + (4 if win == i else -1), 3, 100)
	if win < 0:
		return
	var winner := int(ids[win])
	var loser := int(ids[1-win])
	var list: Array = ladder[d]
	if row.title:
		if winner == crowns[d]:
			w.fighter(winner).title_defenses += 1
		else:
			crowns[d] = winner
			w.fighter(winner).titles_won += 1
	if list.find(winner) > list.find(loser):
		list.erase(winner)
		list.insert(list.find(loser), winner)


func _ai_night() -> void:
	var fresh := []
	for d in DIVISIONS.size():
		var pool: Array = []
		var title := (cycle+d) % 3 == 0 and w.week >= w.fighter(crowns[d]).rest_until
		for id: int in ladder[d]:
			var f := w.fighter(id)
			if id != player and f.last_fight_week < w.week and f.rest_until <= w.week and (title or id != crowns[d]):
				pool.append(id)
		if pool.size() < 4:
			continue
		# Uma luta entre os primeiros e outra no meio do ranking.
		for k in 2:
			var slot := 0 if k == 0 else w.rng.randi_range(0, pool.size()-2)
			var a: int = pool.pop_at(slot)
			var b: int = pool.pop_at(mini(slot + w.rng.randi_range(0, 1), pool.size()-1))
			var row := quote(a,b)
			row.week = w.week
			_prepare(row)
			var e = open_match(row)
			var result: Dictionary = e.run_all()
			_update(row,result)
			row.result = result
			fresh.append(row)
	archive = fresh


func finish(outcome: Dictionary, plans: Array) -> Dictionary:
	if pending.is_empty() or outcome.is_empty():
		return {}
	var row := pending
	pending = {}
	row.plans = plans.duplicate(true)
	row.result = outcome.duplicate(true)
	w.week = int(row.week)
	_update(row, outcome)
	var gross := int(row.gross)
	row.cost = roundi(gross * 0.28) + mini(800, gross / 5)
	row.net = gross - int(row.cost)
	balance += row.net
	cycle += 1
	journal.push_front(row)
	if journal.size() > 10:
		journal.pop_back()
	_ai_night()
	_develop()
	return row


func _develop() -> void:
	# Também há renovação de adversários no circuito. Os campeões
	# conservam o posto até perderem o cinturão dentro do ringue.
	for d in ladder.size():
		var list: Array = ladder[d]
		for ix in range(1, list.size()):
			var f := w.fighter(list[ix])
			if f.id == player:
				continue
			var age := w.age_of(f)
			if age > 39 and ix >= 8 and w.rng.randf() < 0.38:
				var rookie := _boxer(d, LIMIT-1, w.rng.randi_range(19,24))
				list[ix] = rookie.id
				w.fighters.erase(f.id)
				continue
			var shift := 0.54 if age < f.peak_age else (-0.65 if age >= 34 else 0.04)
			for attr in ["maos","defesa","movimentacao","potencia","cardio"]:
				f.attrs[attr] = snappedf(clampf(f.a(attr) + shift + w.rng.randf_range(-0.4,0.4),30.0,96.0), 0.01)



func _snapshot() -> Dictionary:
	var list := []
	for f: Fighter in w.fighters.values():
		list.append(f.to_dict())
	return {"boxe":1,"seed":w.seed,"rng":w.rng.state,"week":w.week,"next":w.next_id,
		"roster":list,"player":player,"balance":balance,"cycle":cycle,"crowns":crowns,
		"ladder":ladder,"pending":pending,"journal":journal,"archive":archive}


static func _boxer_valid(f: Variant) -> bool:
	if not f is Dictionary or not f.get("id") is int or f.get("base") != "boxe":
		return false
	if not f.get("look") is Dictionary or not STYLES.has(f.look.get("bx_style")):
		return false
	var d: Variant = f.look.get("bx_div")
	if not d is int or d < 0 or d >= DIVISIONS.size() or f.get("div") != DIVISIONS[d][0]:
		return false
	if not f.get("attrs") is Array or not f.get("first") is String or not f.get("last") is String or not f.get("rec") is Dictionary:
		return false
	for key in ["w","l","d","ko_w","ko_l","dec_w","dec_l"]:
		if not f.rec.get(key) is int or f.rec[key] < 0:
			return false
	return true


static func _bout_valid(b: Variant) -> bool:
	if not b is Dictionary or not _boxer_valid(b.get("red")) or not _boxer_valid(b.get("blue")):
		return false
	for key in ["a","b","div","week","gross","rounds","seed"]:
		if not b.get(key) is int:
			return false
	if b.a == b.b or b.red.id != b.a or b.blue.id != b.b or b.div != b.red.look.bx_div or b.div != b.blue.look.bx_div:
		return false
	if not b.get("venue") is String or not b.get("title") is bool or not b.get("plans") is Array:
		return false
	if not b.rounds in [4,6,8,10,12] or b.rounds > DIVISIONS[b.div][3] or b.plans.size() > b.rounds:
		return false
	for p in b.plans:
		if not p is Array or p.size() != 2 or not PLANS.has(p[0]) or not PLANS.has(p[1]):
			return false
	return true


static func _decode(bytes: PackedByteArray) -> Dictionary:
	# Não desserializa objetos nem executa scripts de arquivos importados.
	if bytes.size() < 36 or bytes.size() > 12000000 or bytes.slice(0,4).get_string_from_ascii() != "CPB1":
		return {}
	var payload := bytes.slice(36)
	if Crypto.new().constant_time_compare(bytes.slice(4,36), _digest(payload)) == false:
		return {}
	var d: Variant = bytes_to_var(payload)
	if not d is Dictionary or d.get("boxe") != 1:
		return {}
	for k in ["player","rng","seed","week","next","balance","cycle"]:
		if not d.get(k) is int:
			return {}
	for k in ["roster","ladder","crowns","journal","archive"]:
		if not d.get(k) is Array:
			return {}
	if d.ladder.size() != DIVISIONS.size() or d.crowns.size() != DIVISIONS.size() or not d.get("pending") is Dictionary:
		return {}
	if d.roster.size() != LIMIT * DIVISIONS.size() or d.journal.size() > 10 or d.archive.size() > 2 * DIVISIONS.size():
		return {}
	var ids := {}
	for f in d.roster:
		if not _boxer_valid(f) or ids.has(f.id) or f.id > d.next:
			return {}
		ids[f.id] = f.look.bx_div
	if not ids.has(d.player):
		return {}
	var seen := {}
	for i in DIVISIONS.size():
		var group: Variant = d.ladder[i]
		if not group is Array or group.size() != LIMIT or group[0] != d.crowns[i]:
			return {}
		for id in group:
			if ids.get(id,-1) != i or seen.has(id):
				return {}
			seen[id] = true
	if not d.pending.is_empty():
		var p: Dictionary = d.pending
		if not _bout_valid(p) or p.a != d.player or ids.get(p.b,-1) != p.div or ids[p.a] != p.div:
			return {}
		if not CAMP.has(p.get("focus")) or p.plans.size() >= p.rounds or p.has("result"):
			return {}
	for b in d.journal + d.archive:
		if not _bout_valid(b) or not b.get("result") is Dictionary:
			return {}
		if not b.result.get("winner") in [-1,0,1] or not b.result.get("round") is int or not b.result.get("method") in ["KO","TKO","DD","DU","DM","EMP"]:
			return {}
	return d


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


func pack() -> PackedByteArray:
	var payload := var_to_bytes(_snapshot())
	return "CPB1".to_ascii_buffer() + _digest(payload) + payload


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var stream := FileAccess.open(path, FileAccess.READ)
	if stream == null or stream.get_length() > 12000000:
		return {}
	return _decode(stream.get_buffer(stream.get_length()))


static func _write(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_buffer(bytes)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok


func export_copy(path: String) -> bool:
	return player != 0 and _write(path, pack())


func save(path: String = PATH) -> bool:
	if player == 0:
		return false
	var tmp := path + ".tmp"
	if not _write(tmp, pack()) or _read(tmp).is_empty():
		return false
	if FileAccess.file_exists(path) and not _read(path).is_empty():
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak")) != OK:
			return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


func restore(path: String = PATH, backup: bool = true) -> bool:
	var d := _read(path)
	loaded_backup = false
	if d.is_empty() and backup:
		d = _read(path + ".bak")
		loaded_backup = not d.is_empty()
	if d.is_empty():
		return false
	w = GameWorld.new()
	w.seed = d.seed
	w.rng.seed = w.seed
	w.rng.state = d.rng
	w.week = d.week
	w.next_id = d.next
	for item in d.roster:
		var f := Fighter.from_dict(item)
		w.fighters[f.id] = f
	player = d.player
	cycle = d.cycle
	balance = d.balance
	ladder = d.ladder
	crowns = d.crowns
	journal = d.journal
	archive = d.archive
	pending = d.pending
	return true
