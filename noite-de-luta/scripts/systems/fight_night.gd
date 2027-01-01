extends RefCounted
## Uma noite independente dos espaços de carreira. O card e a luta avulsa
## entregam ao palco os mesmos atletas e as mesmas regras da simulação rápida.
const Archive := preload("res://scripts/systems/bout_recording.gd")
const ARCHIVE := "user://noites"
const FILE := "user://noite_de_lutas.sav"
const CITIES := [["São Paulo", "BRA"], ["Tóquio", "JPN"], ["Las Vegas", "USA"], ["Paris", "FRA"], ["Sydney", "AUS"]]
const MAX_BOUTS := 13
## No nome do arquivo, as noites com arena escolhida usam o número da arena a partir daqui.
const ARENA_CODE := 100
const DIVS := ["M70", "F57", "M77", "M93", "F61", "M66", "M84"]
## Como a luta abre quando não começa do zero. Fica no mundo da luta, nunca no save:
##   "corpo"   o que cada um traz da última luta (ver `body_of`), no Grand Prix e no Reinado
##   "round"   a luta abre neste round, com os anteriores já disputados, nas Lutas históricas
##   "placar"  quem chega na frente a esse round: 1 o vermelho, -1 o azul, 0 tudo igual
##   "rixa"    rivalidade, de 0 a 1
##   "regras"  o que muda no regulamento daquela noite
##   "kg"      peso de cada um na noite, para luta sem categoria
const START := &"inicio"
## Como cada um saiu da luta, depois de `settle`.
const BODIES := &"corpos"
## Do fim de uma luta para outra: o que fica no corpo.
const WEAR := ["head", "body", "legs", "calf", "cut", "swell"]
## Vantagem de quem fez a história nos rounds já disputados. Sai antes de o jogador assumir.
const LEAD := 14.0
const ENDURE := 30.0


static func create(city: int, count: int, world_seed: int, cast := true) -> GameWorld:
	var w := GameWorld.new()
	w.seed = world_seed
	w.rng.seed = world_seed
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.tier = 1
	ev.name = I18n.t("CagePulse  ·  Exibição") if count == 1 else I18n.t("Noite de lutas")
	ev.city = CITIES[city][0]
	ev.nation = CITIES[city][1]
	ev.slots = count
	w.events[ev.id] = ev
	fill(w, count, cast)
	return w


## Abre as lutas do card. Sem `cast`, os atletas chegam depois, escolhidos pelo jogador.
static func fill(w: GameWorld, count: int, cast := true) -> void:
	var ev: FightEvent = w.events.values()[0]
	var world_seed := w.seed
	for n in count:
		var b := Bout.new()
		b.id = w.new_id()
		b.a = w.new_id()
		b.b = w.new_id()
		b.main_event = n == count - 1
		b.rounds = 5 if b.main_event else 3
		b.event_id = ev.id
		w.bouts[b.id] = b
		ev.bouts.append(b.id)
		# A exibição avulsa já chega com a dupla escolhida.
		if cast and count > 1:
			var div: String = DIVS[(n + world_seed) % DIVS.size()]
			for id: int in [b.a, b.b]:
				var f := FighterGenerator.make(w, div, 68.0 + 16.0 * n / (count - 1), w.rng.randi_range(22, 34))
				f.id = id
				f.team_id = -1
				# A ficha em disco arredonda o peso e os atributos. Partimos
				# da mesma precisão para os resultados sobreviverem à retomada.
				w.fighters[id] = Fighter.from_dict(f.to_dict())
			b.division = div


static func replace_pair(w: GameWorld, b: Bout, pair: Array[Fighter], rounds: int) -> bool:
	if b.status == "feita" or pair.size() != 2 or pair[0].division != pair[1].division or rounds not in [1, 3, 5]:
		return false
	for i in 2:
		var f := Fighter.from_dict(pair[i].to_dict().duplicate(true))
		f.id = b.a if i == 0 else b.b
		f.team_id = -1
		w.fighters[f.id] = f
	b.rounds = rounds
	b.division = pair[0].division
	return true


static func engine(w: GameWorld, b: Bout, broadcast := true) -> FightEngine:
	var e := FightEngine.new()
	var start: Dictionary = w.get_meta(START, {})
	var opts := {
		"ko": DataDB.division(b.division).get("ko", 1.0), "rules": Promotions.rules(w, w.event(b.event_id)),
		"narrate": broadcast, "diagnostics": broadcast, "timeline": true, "capture": true, "adjustments": true}
	if not start.is_empty():
		opts["grudge"] = float(start.get("rixa", 0.0))
		opts["night_kg"] = start.get("kg", [])
		(opts.rules as Dictionary).merge(start.get("regras", {}), true)
		if int(start.get("round", 1)) > 1 and _play_to(e, w, b, start, opts):
			return e
	# A ordem em que o jogador assiste ou simula as lutas não muda as demais.
	_open(e, w, b, opts, hash([w.seed, b.id]))
	var bodies: Array = start.get("corpo", [])
	for i in bodies.size():
		_wear(e, i, bodies[i])
	return e


static func _open(e: FightEngine, w: GameWorld, b: Bout, opts: Dictionary, run_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	e.setup(w.fighter(b.a), w.fighter(b.b), b.rounds, b.title or b.belt != "" or b.lg in ["zen:t", "vfl:f"], rng, opts)


## O corpo de um lado no fim da luta, no formato que `engine` aceita de volta.
static func body_of(e: FightEngine, i: int) -> Dictionary:
	var out := {"marks": (e.s[i].marks as Array).duplicate(), "sites": (e.s[i].sites as Array).duplicate()}
	for key: String in WEAR:
		out[key] = float(e.s[i][key])
	out["head"] += float(e.s[i].edema) * 0.3
	out["gas"] = 1.0 - float(e.s[i].st)
	return out


## Quanto do dano ainda está no corpo depois de um descanso. `rest` vai de 0 (mal saiu do
## octógono) a 1 (inteiro). Perna e costela demoram mais; fôlego volta primeiro.
static func rested(body: Dictionary, rest: float) -> Dictionary:
	var out := {}
	for key: String in body:
		var keep := 1.0 - rest
		match key:
			"legs", "calf", "body": keep = 1.0 - rest * rest
			"gas": keep = 1.0 - sqrt(rest)
		if body[key] is Array:
			out[key] = (body[key] as Array).map(func(v: float) -> float: return v * keep)
		else:
			out[key] = float(body[key]) * keep
	return out


## De 0 (inteiro) a 1 (não devia lutar): o que a tela mostra e o médico olha.
static func wear_of(body: Dictionary) -> float:
	if body.is_empty():
		return 0.0
	return clampf(float(body.head) * 0.30 + float(body.body) * 0.34 + (float(body.legs) + float(body.calf)) * 0.34
		+ float(body.cut) * 0.42 + float(body.swell) * 0.20 + float(body.gas) * 0.14, 0.0, 1.0)


static func _wear(e: FightEngine, i: int, body: Dictionary) -> void:
	if body.is_empty():
		return
	for key: String in WEAR:
		e.s[i][key] = float(body[key])
	for k in 4:
		e.s[i].marks[k] = float(body.marks[k])
		e.s[i].sites[k] = float(body.sites[k])
	# Sem ar e com o corpo moído ninguém volta com o tanque cheio.
	e.s[i].st = clampf(1.0 - float(body.gas) * 0.5 - float(body.body) * 0.18, 0.45, 1.0)
	e.mods[i]["cardio"] = float(e.mods[i].get("cardio", 0.0)) - 9.0 * wear_of(body)
	e._reread()


## Disputa os rounds anteriores de verdade, com os dois no automático, até sobrar uma luta viva com
## o placar pedido. Dano, fôlego, cartões e estatística do jogador saem daí, sem número inventado.
static func _play_to(e: FightEngine, w: GameWorld, b: Bout, start: Dictionary, opts: Dictionary) -> bool:
	var done := clampi(int(start.round), 2, b.rounds) - 1
	var lead := int(start.get("placar", 0))
	var quiet := opts.duplicate()
	quiet.merge({"narrate": false, "diagnostics": false, "capture": false}, true)
	var best := -1
	var gap := 99
	# No empate, um juiz pode ter visto um round diferente.
	var close := 2 if lead == 0 else 0
	for attempt in 6:
		var miss := _rehearse(e, w, b, quiet, attempt, done, lead)
		if miss < gap:
			gap = miss
			best = attempt
		if miss <= close:
			break
	if best < 0:
		return false
	if gap > close:
		_rehearse(e, w, b, quiet, best, done, lead)
	e.narrate = bool(opts.narrate)
	e.enable_diagnostics(bool(opts.diagnostics))
	e.reel = FightEngine.Reel.new()
	e.events.clear()
	e.beats.clear()
	return true


## Quanto o placar ficou longe do pedido (0 é exato, 99 é luta que acabou antes). Em cada round um
## dos lados leva a vantagem: quem está na frente, ou um de cada vez quando o placar é igual.
static func _rehearse(e: FightEngine, w: GameWorld, b: Bout, opts: Dictionary, attempt: int, done: int, lead: int) -> int:
	_open(e, w, b, opts, hash([w.seed, b.id, "antes", attempt]))
	# A luta tem de chegar viva ao round pedido: ninguém apaga, bate ou joga a toalha antes.
	var ko := e.ko_factor
	var sub := e.sub_factor
	e.ko_factor *= 0.6
	e.sub_factor = 0.0
	e.own_towel = [true, true]
	for i in 2:
		e.mods[i]["queixo"] = float(e.mods[i].get("queixo", 0.0)) + ENDURE
	# A forma do dia já foi sorteada. O empurrão cobre essa diferença e mais a vantagem do round.
	var gap := _strength(e, 0) - _strength(e, 1)
	for n in done:
		var side := (n + attempt) % 2
		if lead != 0:
			# No terceiro round quem perde mostra que está na luta.
			side = (0 if lead > 0 else 1) if n != 2 or done < 4 else (1 if lead > 0 else 0)
		var push := LEAD + clampf(gap if side == 1 else -gap, -6.0, 26.0)
		_lean(e, side, push)
		e.run_round()
		_lean(e, side, -push)
		if not e.finished:
			e.between_rounds()
		if e.finished:
			return 99
		for i in 2:
			e.apply_corner(i)
	e.ko_factor = ko
	e.sub_factor = sub
	e.own_towel = [false, false]
	for i in 2:
		e.mods[i]["queixo"] -= ENDURE
	e._reread()
	var miss := 0
	for card: Array in e.cards:
		var edge := 0
		for row: Array in card:
			edge += signi(int(row[0]) - int(row[1]))
		if lead == 0:
			miss += maxi(0, absi(edge) - done % 2)
		elif edge * lead <= 0:
			miss += 2 - edge * lead
	return miss


static func _strength(e: FightEngine, side: int) -> float:
	var sum := 0.0
	for key: String in Fighter.ATTRS:
		sum += float(e.f[side].attrs.get(key, 50.0)) + (float(e.mods[side].get(key, 0.0)) if key != "queixo" else 0.0)
	return sum / Fighter.ATTRS.size()


static func _lean(e: FightEngine, side: int, by: float) -> void:
	for key: String in Fighter.ATTRS:
		if key not in ["queixo", "potencia"]:
			e.mods[side][key] = float(e.mods[side].get(key, 0.0)) + by
	e._reread()


static func settle(w: GameWorld, b: Bout, e: FightEngine, res: Dictionary) -> void:
	if b.status == "feita":
		return
	b.result = res.duplicate(true)
	b.status = "feita"
	var winner := int(res.get("winner", -1))
	b.result["winner_id"] = e.f[winner].id if winner >= 0 else -1
	b.reel = e.reel.pack()
	# Quem vai lutar de novo leva daqui o que ficou no corpo. Não entra no arquivo da noite.
	w.set_meta(BODIES, [body_of(e, 0), body_of(e, 1)])
	load("res://scripts/systems/exhibition_show.gd").crown(w, b)
	Archive.capture(w, b, e)
	w.event(b.event_id).done = w.bouts.values().all(func(matchup: Bout): return matchup.status == "feita")


static func totals(w: GameWorld) -> Dictionary:
	var t := {"done":0, "stops":0, "kd":0, "td":0, "sig_land":0, "sub_att":0}
	for b: Bout in w.bouts.values():
		if b.status != "feita":
			continue
		t.done += 1
		if b.result.get("method", "") in ["KO", "TKO", "FIN"]:
			t.stops += 1
		for stats: Dictionary in b.result.get("stats", []):
			for k in ["kd", "td", "sig_land", "sub_att"]:
				t[k] += int(stats.get(k, 0))
	return t


## Só dados locais com tipos básicos. O tamanho e a soma detectam gravações
## parciais antes da leitura. A troca só ocorre depois de fechar o novo arquivo.
static func save(w: GameWorld, path: String = FILE) -> bool:
	# O arquivo não leva noticiário, contratos ou migrações da carreira.
	var rows := {"v":1, "seed":w.seed, "next_id":w.next_id, "events":[], "fighters":[], "bouts":[]}
	for ev: FightEvent in w.events.values():
		rows.events.append(ev.to_dict())
	for f: Fighter in w.fighters.values():
		rows.fighters.append(f.to_dict())
	for b: Bout in w.bouts.values():
		rows.bouts.append(b.to_dict())
	# Competição, arena e cinturão escolhidos no Modo Noite.
	if not w.event_counters.is_empty():
		rows["flags"] = w.event_counters
		rows["belts"] = [w.champions, w.cont_belts, w.leagues]
		rows["show"] = w.get_meta(&"show", {})
	var bytes := var_to_bytes(rows)
	var tmp := path + ".tmp"
	var fp := FileAccess.open(tmp, FileAccess.WRITE)
	if fp == null:
		return false
	fp.store_32(0x43504e31)
	fp.store_32(hash(bytes))
	fp.store_buffer(bytes)
	fp.flush()
	var ok := fp.get_error() == OK and fp.get_position() == bytes.size() + 8
	fp.close()
	return ok and DirAccess.rename_absolute(tmp, path) == OK


static func restore(path: String = FILE) -> GameWorld:
	if not FileAccess.file_exists(path):
		return null
	var fp := FileAccess.open(path, FileAccess.READ)
	if fp == null or fp.get_length() <= 8 or fp.get_length() > 16777216 or fp.get_32() != 0x43504e31:
		return null
	var checksum := fp.get_32()
	var bytes := fp.get_buffer(fp.get_length() - 8)
	if hash(bytes) != checksum:
		return null
	var data: Variant = bytes_to_var(bytes)
	if not data is Dictionary or data.get("v") != 1:
		return null
	if not data.get("events") is Array or data.events.size() != 1 or not data.get("bouts") is Array or data.bouts.size() not in range(1, MAX_BOUTS + 1):
		return null
	if not data.get("fighters") is Array or data.fighters.size() != 2 * data.bouts.size():
		return null
	# GameWorld.from_dict também completa ligas da carreira. Uma exibição
	# restaura só o card jogado, sem adicionar esses elencos.
	var w := GameWorld.new()
	w.seed = int(data.seed)
	w.rng.seed = w.seed
	w.next_id = int(data.next_id)
	if data.get("flags") is Dictionary:
		w.event_counters = data.flags
		w.champions = data.belts[0]
		w.cont_belts = data.belts[1]
		w.leagues = data.belts[2]
		w.set_meta(&"show", data.show)
	var ev := FightEvent.from_dict(data.events[0])
	w.events[ev.id] = ev
	for row: Dictionary in data.fighters:
		var fighter := Fighter.from_dict(row)
		w.fighters[fighter.id] = fighter
	for row: Dictionary in data.bouts:
		var bout := Bout.from_dict(row)
		w.bouts[bout.id] = bout
	if ev.slots != w.bouts.size() or ev.bouts.size() != ev.slots or w.fighters.size() != 2 * ev.slots:
		return null
	var assigned := {}
	for id: int in ev.bouts:
		var b := w.bout(id)
		if b == null or b.event_id != ev.id or w.fighter(b.a) == null or w.fighter(b.b) == null:
			return null
		if b.a == b.b or assigned.has(b.a) or assigned.has(b.b) or b.rounds not in [1,3,5]:
			return null
		assigned[b.a] = true
		assigned[b.b] = true
		if b.status == "feita":
			if b.result.get("stats", []).size() != 2 or b.result.get("winner_id", -2) not in [-1, b.a, b.b] or not b.result.has("method"):
				return null
		elif ev.done or b.status != "marcada":
			return null
	return w


## Arquivo de eventos encerrados. Só precisamos ler os nomes para montar
## o índice. O elenco e os replays entram em memória ao escolher a noite.


static func archive(w: GameWorld) -> bool:
	var ev: FightEvent = w.events.values()[0]
	if not ev.done or DirAccess.make_dir_recursive_absolute(ARCHIVE) != OK:
		return false
	var code := -1
	var show: Dictionary = w.get_meta(&"show", {})
	if show.has("arena"):
		code = ARENA_CODE + int(show.arena)
	for i in 0 if code >= 0 else CITIES.size():
		if CITIES[i][0] == ev.city:
			code = i
	if code < 0:
		return false
	var name := "%d_%d_%d_%d.sav" % [int(Time.get_unix_time_from_system()), code, ev.slots, w.seed]
	return save(w, ARCHIVE.path_join(name))


static func _place(code: int) -> String:
	if code in range(CITIES.size()):
		return CITIES[code][0]
	var arenas: Array = load("res://scripts/systems/exhibition_show.gd").ARENAS
	return arenas[code - ARENA_CODE][1] if code - ARENA_CODE in range(arenas.size()) else ""


static func archived() -> Array:
	var library := []
	if not DirAccess.dir_exists_absolute(ARCHIVE):
		return library
	var files := DirAccess.get_files_at(ARCHIVE)
	files.sort()
	files.reverse()
	for path in files:
		if path.get_extension() != "sav":
			continue
		var parts := path.get_basename().split("_")
		if parts.size() != 4 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var code := int(parts[1])
		var stamp := int(parts[0])
		var place := _place(code)
		if place == "" or stamp < 0 or stamp > 9000000000 or int(parts[2]) not in range(1, MAX_BOUTS + 1):
			continue
		var time := Time.get_datetime_dict_from_unix_time(stamp + Time.get_time_zone_from_system().bias * 60)
		var text := "%02d/%02d/%d   %02d:%02d    ·    %s    /    %s" % [time.day, time.month, time.year, time.hour, time.minute, place, parts[2]]
		library.append({"name":text, "path":ARCHIVE.path_join(path)})
	return library
