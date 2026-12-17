extends RefCounted
## Uma noite de exibição na TV. Só o elenco convidado entra no mundo isolado.
## Os ids das lutas são locais a cada edição. Nunca passam por Career.resolve.

const Reel := preload("res://scripts/systems/fight_reel.gd")
const SEEDS := [0, 7, 3, 4, 1, 6, 2, 5]
const PLANS := {
	"auto": {},
	"press": {"postura": 2, "ritmo": 2, "distancia": 0, "combinacoes": 2},
	"counter": {"postura": 0, "ritmo": 1, "contra": 1, "distancia": 2},
	"ground": {"jogo": 2, "distancia": 0, "por_cima": 1},
}
const LIMIT := 3
var w: GameWorld
var ev: FightEvent
var belt := false
var seeds: Array = []
var advanced: Array = []
var wear: Dictionary = {}
var wins := 0
var ended_early := false
var edition := 0
var best := 0
var archive: Array = []
var _owner := ""
var _path := ""
## Um atendimento extra por edição. Os palpites são pessoais e não entram
## na semente, no plano, nas condições ou no resultado do combate.
const CARE := 0.15
var corner_bout := -1
var corner_fighter := -1
var picks: Dictionary = {}


static func eligible(f: Fighter) -> bool:
	return f != null and not f.retired and not RealWorld.is_real_fighter(f)


func start(source: GameWorld, ids: Array, defense: bool, ring: bool, draw_seed: int) -> bool:
	if ids.size() != 8 or (ev != null and not ev.done):
		return false
	var invite := GameWorld.new()
	for fid: int in ids:
		var f := source.fighter(fid)
		if not eligible(f) or invite.fighters.has(fid) or f.division != source.fighter(ids[0]).division:
			return false
		var guest := Fighter.from_dict(f.to_dict().duplicate(true))
		guest.history = []
		guest.team_id = -1
		invite.fighters[fid] = guest
	if ev != null and not ev.bouts.is_empty():
		archive.push_front(snapshot())
		archive.resize(mini(archive.size(), LIMIT))
	w = invite
	w.seed = draw_seed
	w.rng.seed = w.seed
	w.week = source.week
	edition += 1
	ended_early = false
	corner_bout = -1
	corner_fighter = -1
	picks = {}
	belt = defense
	seeds = ids.duplicate()
	advanced = []
	wear = {}
	wins = 0
	ev = FightEvent.new()
	ev.id = 1
	ev.week = w.week
	ev.slots = 7
	ev.name = "CagePulse TV · %s #%d" % ["Defesas" if belt else "GP", edition]
	ev.tier = 1
	ev.city = "Tóquio" if ring else "São Paulo"
	ev.nation = "JPN" if ring else "BRA"
	w.events[ev.id] = ev
	if belt:
		w.champions[division()] = seeds[0]
	return true


func division() -> String:
	return w.fighter(seeds[0]).division


func pair_at(index: int) -> Array:
	if index < 0 or index >= 7:
		return []
	if belt:
		return [seeds[0], seeds[7 - index]]
	if index < 4:
		return [seeds[SEEDS[2 * index]], seeds[SEEDS[2 * index + 1]]]
	var prev := 2 * (index - 4)
	return [advanced[prev] if advanced.size() > prev else -1, advanced[prev + 1] if advanced.size() > prev + 1 else -1]


func stage(index: int) -> String:
	if belt:
		return "Desafio %d de 7" % (index + 1)
	if index < 4:
		return "Quartas %d/4" % (index + 1)
	return "Semifinal %d/2" % (index - 3) if index < 6 else "Final"


func fatigue(fid: int) -> float:
	return float(wear.get(fid, 0.0))


func _mods(fid: int) -> Dictionary:
	var load := fatigue(fid)
	return {"cardio": -load * 20, "movimentacao": -load * 13, "velocidade": -load * 10, "defesa": -load * 9}


func _carry(fid: int, state: Dictionary) -> void:
	var work := 1.0 - clampf(state.st, 0.0, 1.0)
	var impact := clampf((state.head + state.body + state.legs) * 0.12 + state.kd * 0.10, 0.0, 0.48)
	# A série de defesas dá mais tempo de descanso que o GP de uma noite.
	wear[fid] = minf(0.80, (fatigue(fid) + work * 0.30 + impact) * (0.38 if belt else 0.65))


func can_recover(fid: int) -> bool:
	return ev != null and not ev.done and corner_bout < 0 and fatigue(fid) > 0.005 and pair_at(ev.bouts.size()).has(fid)


func recover(fid: int) -> bool:
	if not can_recover(fid):
		return false
	corner_fighter = fid
	corner_bout = ev.bouts.size()
	wear[fid] = maxf(0.0, fatigue(fid) - CARE)
	return true


func predict(fid: int) -> bool:
	if ev == null or ev.done:
		return false
	var next := ev.bouts.size()
	if fid == -1:
		picks.erase(next)
		return true
	if not pair_at(next).has(fid):
		return false
	picks[next] = fid
	return true


func score() -> Vector2i:
	var result := Vector2i.ZERO
	for i in ev.bouts.size():
		if not picks.has(i):
			continue
		var b := w.bout(ev.bouts[i])
		var winner := int(b.result.get("winner_id", -1))
		if winner >= 0:
			result.y += 1
			if winner == int(picks[i]):
				result.x += 1
	return result


func play(plan: String = "auto", side: int = 0) -> Bout:
	if ev == null or ev.done or not PLANS.has(plan) or side < 0 or side > 1:
		return null
	var i := ev.bouts.size()
	var pair := pair_at(i)
	var b := Bout.new()
	b.id = i + 1
	b.event_id = ev.id
	b.a = pair[0]
	b.b = pair[1]
	b.week = ev.week
	b.division = division()
	b.title = belt
	b.main_event = belt or i == 6
	b.rounds = 5 if b.main_event else 3
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, i, b.a, b.b])
	var engine := FightEngine.new()
	engine.setup(w.fighter(b.a), w.fighter(b.b), b.rounds, belt, rng, {
		"ko": DataDB.division(b.division).get("ko", 1.0), "rules": Promotions.rules(w, ev),
		"mods": [_mods(b.a), _mods(b.b)], "narrate": false, "capture": true})
	engine.set_plan(side, engine.plans[side].merged(PLANS[plan], true))
	b.result = engine.run_all()
	b.reel = engine.reel.pack()
	b.status = "feita"
	var winner := int(b.result.winner)
	b.result["winner_id"] = pair[winner] if winner >= 0 else -1
	for j in 2:
		_carry(pair[j], engine.s[j])
	# O empate permanece no resultado. Só o chaveamento requer um classificado.
	if winner < 0:
		winner = 0 if belt or float(engine.s[0].total.dmg) >= float(engine.s[1].total.dmg) else 1
	advanced.append(pair[winner])
	ev.bouts.append(b.id)
	w.bouts[b.id] = b
	ev.done = i == 6 or (belt and winner == 1)
	if belt:
		w.champions[b.division] = pair[winner]
		if int(b.result.winner) == 0:
			wins += 1
			best = maxi(wins, best)
	return b


func snapshot() -> Dictionary:
	if ev == null:
		return {}
	return {"world": w.to_dict(), "ended": ended_early, "belt": belt, "seeds": seeds, "advanced": advanced,
		"wear": wear, "wins": wins, "edition": edition, "care": corner_bout,
		"attended": corner_fighter, "picks": picks}


func restore(d: Dictionary) -> bool:
	if not d.get("world") is Dictionary or not d.get("seeds") is Array or d.seeds.size() != 8:
		return false
	# A migração de uma carreira completa também cria atletas e equipes.
	# A TV reconstitui só os convidados e as lutas gravadas.
	var saved := GameWorld.new()
	saved.seed = d.world.seed
	saved.week = d.world.week
	saved.champions = d.world.champions
	for row: Dictionary in d.world.fighters:
		saved.fighters[row.id] = Fighter.from_dict(row)
	for row: Dictionary in d.world.events:
		saved.events[row.id] = FightEvent.from_dict(row)
	for row: Dictionary in d.world.bouts:
		saved.bouts[row.id] = Bout.from_dict(row.duplicate(true))
	var event := saved.event(1)
	if event == null or event.bouts.size() > 7 or event.bouts.size() != d.get("advanced", []).size():
		return false
	for fid: int in d.seeds:
		if saved.fighter(fid) == null:
			return false
	for id: int in event.bouts:
		if not Reel.playable(saved, saved.bout(id)):
			return false
	w = saved
	ev = event
	belt = d.belt
	seeds = d.seeds
	advanced = d.advanced
	wear = d.wear
	wins = d.wins
	edition = d.edition
	ended_early = d.get("ended", false)
	corner_bout = int(d.get("care", -1))
	corner_fighter = int(d.get("attended", -1))
	picks = d.get("picks", {}).duplicate()
	return true


static func _file(slot: int) -> String:
	return "user://cagepulse_especiais_%d.bin" % slot


static func can_invite(slot: int, owner: String) -> bool:
	if not FileAccess.file_exists(_file(slot)):
		return true
	var f := FileAccess.open_compressed(_file(slot), FileAccess.READ)
	if f == null or f.get_pascal_string() != owner:
		return true
	f.get_pascal_string()
	return f.get_8() != 0


## A capa da TV lê só a chamada, sem descompactar as lutas.
static func headline(slot: int, owner: String) -> String:
	if FileAccess.file_exists(_file(slot)):
		var f := FileAccess.open_compressed(_file(slot), FileAccess.READ)
		if f != null and f.get_pascal_string() == owner:
			return f.get_pascal_string()
	return "GP de oito  ·  Defesa do cinturão"


func open_library(slot: int, owner: String) -> void:
	_owner = owner
	_path = _file(slot)
	if not FileAccess.file_exists(_path):
		return
	var f := FileAccess.open_compressed(_path, FileAccess.READ)
	if f == null or f.get_pascal_string() != owner:
		return
	f.get_pascal_string()
	f.get_8()
	var data: Variant = f.get_var(false)
	if data is Dictionary and data.get("owner") == _owner and restore(data.get("current", {})):
		best = int(data.get("best", 0))
		archive = data.get("archive", []).slice(0, LIMIT)


func save_library() -> bool:
	if _path == "" or ev == null:
		return false
	var f := FileAccess.open_compressed(_path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	var label := "Defesas" if belt else "Grand Prix"
	var action := "Rever" if ev.done else stage(ev.bouts.size())
	if ev.bouts.is_empty() and ev.done:
		action = "Novo especial"
	f.store_pascal_string(_owner)
	f.store_pascal_string("%s  ·  %s  ·  %s" % [label, Matchmaker.division_short(division()), action])
	f.store_8(int(ev.done))
	f.store_var({"owner": _owner, "best": best, "current": snapshot(), "archive": archive})
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(_path + ".tmp", _path) == OK
