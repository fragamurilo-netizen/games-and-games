extends RefCounted
## Circuito de boxe profissional. O calendário, o sorteio, as bolsas e os
## títulos ficam separados das três carreiras de MMA. Os retratos e a
## transmissão recebem os mesmos objetos Fighter das fichas do circuito.
const Gym := preload("res://scripts/systems/boxing_gym.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Record := preload("res://scripts/systems/boxing_record.gd")
const Match := preload("res://scripts/systems/boxing_match.gd")
const Talk := preload("res://scripts/systems/boxing_press.gd")
const PATH := "user://boxe.cpb"
const LIMIT := 14
const HISTORY_LIMIT := 128
const CONTRACTS := {"garantia":"Fixa","vitoria":"Bônus","tv":"TV"}
const CAMPS := {"acelerado":"5 semanas","normal":"8 semanas","longo":"12 semanas"}
# Código de constituição física, nome da divisão, limite em kg e título.
const COMPACT := 8
# Os oito índices originais são permanentes, inclusive nas reprises e nos
# históricos de atletas já aposentados. A ordem visual segue o peso.
const WORLD_ORDER := [8,9,10,11,12,13,0,14,1,15,2,16,3,17,4,18,5,6,19,20,7]
const DIVISIONS := [
	["M57", "Pena", 57.15, 12], ["M61", "Leve", 61.24, 12],
	["M66", "Meio-médio", 66.68, 12], ["M70", "Médio", 72.57, 12],
	["M84", "Meio-pesado", 79.38, 12], ["M120", "Pesado", 0.0, 12],
	["F52", "Mosca feminino", 50.8, 10], ["F61", "Leve feminino", 61.24, 10],
	["M57", "Palha", 47.63, 12], ["M57", "Mosca-ligeiro", 48.99, 12],
	["M57", "Mosca", 50.80, 12], ["M57", "Supermosca", 52.16, 12],
	["M57", "Galo", 53.52, 12], ["M57", "Supergalo", 55.34, 12],
	["M61", "Superpena", 58.97, 12], ["M66", "Superleve", 63.50, 12],
	["M70", "Supermeio-médio", 69.85, 12], ["M77", "Supermédio", 76.20, 12],
	["M93", "Cruzador", 90.72, 12], ["F52", "Supermosca feminino", 52.16, 10],
	["F57", "Pena feminino", 57.15, 10]]
const STYLES := {"pressao":"Pressão", "distancia":"Longa distância", "contra":"Contra-ataque", "corpo":"Golpes no corpo", "equilibrado":"Completo"}
const PLANS := {"equilibrado":"Equilíbrio", "pressao":"Pressão", "distancia":"Distância", "contra":"Contra-ataque", "corpo":"Tronco", "clinch":"Amarrar"}
const CAMP := {"manoplas":["maos", "qi"], "pernas":["movimentacao", "cardio"], "sparring":["defesa","velocidade"], "forca":["potencia","forca"]}
const GYMS := {"manoplas":"Manoplas", "pernas":"Passos", "sparring":"Sparring", "forca":"Força"}
const VENUES := ["São Paulo", "Las Vegas", "Londres", "Cidade do México", "Tóquio", "Manchester", "Nova York", "Buenos Aires", "San Juan", "Montréal", "Los Angeles", "Dublin"]
const MARKETS := ["USA","MEX","GBR","JPN","UKR","ARG","BRA","FRA","CUB","AUS","CAN","PHI","ESP","ITA","GER","KAZ","THA","NGA"]
## As quatro entidades que sancionam cinturões (todas inventadas). O cinturão 0 é o do topo do ranking: quem é
## campeão mundial da categoria é sempre o dono dele. Os outros três andam de mão em mão nas lutas.
const BODIES := [["UGR", "União Global do Ringue", "E9B949"], ["LAB", "Liga Atlântica", "D94A3D"],
	["FCB", "Federação Continental", "3F8FE0"], ["APB", "Aliança do Pacífico", "3FB68B"]]
## Como os cinturões começam em cada categoria (posição no ranking de quem tem cada um).
## Cada entidade tem o desafiante dela. Campeão com mais de um cinturão que faz este número de lutas sem enfrentar
## o desafiante de uma entidade perde o cinturão dela: é assim que os cinturões voltam a se espalhar.
const STRIP_AFTER := 4
const BELT_STARTS := [[0, 0, 1, 2], [0, 1, 1, 2], [0, 0, 0, 1], [0, 1, 2, 3], [0, 0, 1, 1], [0, 0, 0, 0]]
const FOCUS := {"pressao":["potencia","cardio"],"distancia":["maos","movimentacao"],"contra":["qi","defesa"],"corpo":["forca","potencia"],"equilibrado":["velocidade","maos"]}
var gym := Gym.new()
var w := GameWorld.new()
var player := 0
var balance := 0
var cycle := 0
var crowns := []
## Dono de cada um dos quatro cinturões, por categoria.
var belts := []
## Lutas do dono desde que ganhou o cinturão ou enfrentou o desafiante da entidade (só conta para quem tem mais de um).
var belt_runs := []
var legacy := []
var reigns := []
var history := []
var ladder := []
var archive := []
var journal := []
var pending := {}
var loaded_backup := false


func generate(seed_value: int, worldwide := false) -> void:
	w = GameWorld.new()
	gym = Gym.new()
	loaded_backup = false
	w.seed = seed_value
	w.rng.seed = seed_value
	crowns = []
	belts = []
	belt_runs = []
	legacy = []
	history = []
	reigns = []
	ladder = []
	player = 0
	cycle = 0
	balance = 0
	pending = {}
	archive = []
	journal = []
	_add_divisions(DIVISIONS.size() if worldwide else COMPACT)


func expand() -> bool:
	if ladder.size() != COMPACT or not pending.is_empty():
		return false
	_add_divisions(DIVISIONS.size())
	return true


func divisions_by_weight() -> Array:
	return WORLD_ORDER if ladder.size() > COMPACT else range(COMPACT)


func _add_divisions(count: int) -> void:
	for d in range(ladder.size(),count):
		reigns.append({"since":w.week, "defenses":0, "challenger":0, "due":0})
		var ids := []
		for j in LIMIT:
			var age := w.rng.randi_range(19, 25) if j >= 10 else w.rng.randi_range(24, 34)
			var f := _boxer(d, j, age)
			ids.append(f.id)
		ladder.append(ids)
		history.append([])
		crowns.append(ids[0])
		belts.append(_belt_start(d, ids))
		belt_runs.append([0, 0, 0, 0])


## Distribuição inicial dos cinturões da categoria `d`. Não consome o sorteio do mundo: as carreiras antigas, que
## não tinham cinturões por entidade, recebem a mesma distribuição ao abrir.
func _belt_start(d: int, ids: Array) -> Array:
	var plan: Array = BELT_STARTS[(d * 7 + absi(w.seed) % 97) % BELT_STARTS.size()]
	var out := []
	for k in BODIES.size():
		out.append(int(ids[int(plan[k])]))
	return out


## O desafiante da entidade `k` na categoria: entre os que não têm cinturão, o primeiro do ranking para a LAB, o
## segundo para a FCB e o terceiro para a APB. O da UGR é o desafiante oficial do campeão mundial.
func belt_challenger(d: int, k: int) -> int:
	if k <= 0:
		return int(reigns[d].challenger)
	var free := []
	for id: int in ladder[d]:
		if not (belts[d] as Array).has(id):
			free.append(id)
	return int(free[(k - 1) % free.size()]) if not free.is_empty() else 0


## Lutas que restam ao dono antes de a entidade `k` tirar o cinturão (-1 quando não há prazo: um cinturão só).
func belt_deadline(d: int, k: int) -> int:
	if k <= 0 or belts_of(int(belts[d][k])).size() < 2:
		return -1
	return maxi(0, STRIP_AFTER - int(belt_runs[d][k]))


## Cinturões (índices de BODIES) que o atleta tem hoje.
func belts_of(id: int) -> Array:
	var out := []
	if id == 0 or not w.fighters.has(id):
		return out
	var d := div_of(id)
	if d < belts.size():
		for k in BODIES.size():
			if int(belts[d][k]) == id:
				out.append(k)
	return out


## Em jogo numa luta entre `a` e `b`: tudo o que os dois têm. Quem tem cinturão põe em jogo toda vez que luta.
func belts_at_stake(a: int, b: int) -> Array:
	var out := belts_of(a)
	for k: int in belts_of(b):
		if not out.has(k):
			out.append(k)
	out.sort()
	return out


## "indiscutivel" (os quatro), "unificado" (dois ou três), "campeao" (um) ou "".
func belt_rank(id: int) -> String:
	var n := belts_of(id).size()
	return "indiscutivel" if n == BODIES.size() else ("unificado" if n >= 2 else ("campeao" if n == 1 else ""))


## Siglas dos cinturões, na ordem das entidades: "UGR + FCB".
static func belt_names(list: Array) -> String:
	var names := PackedStringArray()
	for k: int in list:
		names.append(String(BODIES[k][0]))
	return " + ".join(names)


func _boxer(d: int, position: int, age: int) -> Fighter:
	var rng := w.rng
	var country: String = MARKETS[rng.randi_range(0, MARKETS.size()-1)]
	var level := 86.0 - position * 2.52 + rng.randf_range(-1.6, 1.6)
	var f := FighterGenerator.make(w, DIVISIONS[d][0], level, age, false, country)
	f.base = "boxe"
	f.base2 = ""
	f.path = ""
	f.look.bx_div = d
	f.look.bx_since = w.week
	# A divisão de origem fornece o molde do corpo. O peso fora da
	# pesagem deve acompanhar o limite específico do boxe.
	var limit := float(DIVISIONS[d][2])
	f.natural_kg = snappedf(limit * (1.03 + (f.face_seed % 70) * 0.001) if limit > 0 else clampf(f.natural_kg,94,130),0.01)
	f.look.body_kg = f.natural_kg
	if d >= COMPACT and d < 14:
		# O menor molde de MMA representa 57 kg. Encurtar também
		# envergadura e estatura evita mini-moscas com corpo de pena.
		var cm := roundi((57.15 - limit) * 0.95)
		f.height_cm -= cm
		f.reach_cm -= cm
		f.look.body_h = f.height_cm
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
	gym.begin(player,w.week)


## O vencedor da eliminatória fica em primeiro e tem preferência na
## próxima disputa. O campeão pode fazer uma defesa livre antes do prazo.
func _reset_titles() -> void:
	reigns.clear()
	for d in ladder.size():
		reigns.append({"since":w.week, "defenses":0, "challenger":0, "due":0})


func _nominate(d: int, id: int) -> void:
	reigns[d].challenger = id
	reigns[d].due = cycle + 2 if id != 0 else 0


func mandatory(d: int) -> bool:
	return reigns[d].challenger != 0 and cycle >= int(reigns[d].due)


func _stage(a: int, b: int) -> String:
	var d := div_of(a)
	var high := mini(rank_of(a),rank_of(b))
	var low := maxi(rank_of(a),rank_of(b))
	var challenger := int(reigns[d].challenger)
	if high == 0:
		return "mandatory" if challenger in [a,b] else "title"
	if challenger == 0 and high <= 2 and low <= 4 and mini(w.fighter(a).streak,w.fighter(b).streak) > -2:
		return "eliminator"
	return "comeback" if w.fighter(a).streak < 0 and rank_of(b) > rank_of(a) else "ranked"


func options() -> Array:
	if player == 0 or gym.priority(self) not in [0,player]:
		return []
	return rivals(player)


func rivals(boxer: int) -> Array:
	if boxer == 0:
		return []
	var d := div_of(boxer)
	var rank := rank_of(boxer)
	var ids: Array = ladder[d]
	var challenger := int(reigns[d].challenger)
	var out := []
	# Um desafiante já classificado não precisa arriscar a vaga. Se
	# aceitar outra luta, a comissão libera a vaga para a próxima eliminatória.
	if challenger == boxer:
		out.append(ids[0])
		if mandatory(d):
			return out
	elif rank == 0 and challenger != 0:
		out.append(challenger)
		if mandatory(d):
			return out
	elif challenger == 0 and ((rank == 1 and w.fighter(boxer).streak >= 0) or (rank in [2,3] and w.fighter(boxer).streak >= 2)):
		out.append(ids[0])
	var last := -1
	for row: Dictionary in journal:
		if row.a == boxer:
			last = row.b
			break
	var later := []
	for pos in range(1, ids.size()):
		var id := int(ids[pos])
		if id in [boxer, challenger]:
			continue
		if (rank == 0 and pos > 4) or (rank > 0 and (pos < rank - 3 or pos > rank + 2)):
			continue
		if id == last:
			later.append(id)
		else:
			out.append(id)
	out.append_array(later)
	# Quem tem cinturão de outra entidade e está no Top 8 pode ser desafiado por quem também está: é o caminho da
	# unificação para o campeão e uma segunda porta para o título para os demais.
	var mine := belts_of(boxer)
	if mine.size() >= 2:
		for k: int in mine:
			var due := belt_challenger(d, k) if k > 0 else 0
			if due != 0 and due not in [boxer, challenger] and not out.has(due):
				out.append(due)
	if rank <= 7:
		for k in range(1, BODIES.size()):
			var holder := int(belts[d][k])
			if holder not in [boxer, last, challenger] and not out.has(holder) and rank_of(holder) <= 7 and rank_of(holder) > 0:
				out.append(holder)
	return out


## O poder de negociação leva em conta a bilheteria dos dois lados,
## sequência recente e a posição do desafiante perante a comissão.
func quote(a: int, b: int, contract := "garantia", camp := "normal") -> Dictionary:
	var d := div_of(a)
	var stage := _stage(a,b)
	var title := stage in ["title","mandatory"]
	var high := mini(rank_of(a), rank_of(b))
	var stake := belts_at_stake(a, b)
	var n := int(DIVISIONS[d][3]) if title or not stake.is_empty() else (10 if high <= 3 else (8 if high < 8 else (6 if cycle > 0 else 4)))
	var red := w.fighter(a)
	var blue := w.fighter(b)
	var leverage := clampf((red.popularity + blue.popularity) * 0.004 + 0.035 * clampi(red.streak,-3,4), -0.08, 0.86)
	var base := 1300 + roundi(220000 * pow((LIMIT - high) / float(LIMIT), 4.5)) + (370000 if title else 0)
	# Cinturão de entidade em jogo fora da disputa mundial também enche a casa; unificação paga mais.
	if not title:
		base += 120000 * stake.size()
	elif not belts_of(a).is_empty() and not belts_of(b).is_empty():
		base += 90000 * (stake.size() - 1)
	base = roundi(base * (0.92 + leverage + (0.16 if stage in ["mandatory","eliminator"] else 0.0)))
	var purse := roundi(base * (0.73 if contract == "vitoria" else (1.12 if contract == "tv" else 1.0)))
	var win_bonus := roundi(base * 0.62) if contract == "vitoria" else 0
	var weeks := 12 if camp == "longo" else (5 if camp == "acelerado" else 8)
	var camp_cost := mini(800, purse / 5)
	if camp == "longo":
		camp_cost += roundi(0.11 * purse)
	elif camp == "acelerado":
		camp_cost /= 2
	# O descanso médico antecede o treino. Nunca se pode encurtá-lo.
	var start := maxi(w.week, maxi(red.rest_until,blue.rest_until))
	var date := start + weeks + (2 if contract == "tv" else 0)
	var gym_cost := gym.weekly() * (date - w.week) if a == player else 0
	var cost := roundi(purse * 0.28) + camp_cost + gym_cost
	return {"a":a,"b":b,"div":d,"rounds":n,"title":title,"week":date,"gross":purse,
		"venue":VENUES[(a + b + cycle + w.seed) % VENUES.size()],"corner":true,"pro":true,"stage":stage,
		"contract":contract,"camp":camp,"weeks":weeks,"cost":cost,"gym_cost":gym_cost,"win_bonus":win_bonus,
		"rest":start - w.week,"ranks":[rank_of(a),rank_of(b)],"belts":stake,
		"unify":not belts_of(a).is_empty() and not belts_of(b).is_empty()}


func carried_load() -> int:
	return int(gym.cards[player].fatigue) if gym.holds(player) else 0


func project(row: Dictionary, focus: String, prep: Dictionary) -> Dictionary:
	if not CAMP.has(focus) or not Camp.valid(prep) or player == 0 or row.get("a") != player:
		return {}
	return Camp.calculate(w.fighter(player), row, CAMP[focus], prep, camp_gain(row.camp,row.contract),
		conditioning(row.camp,row.contract), carried_load(), DIVISIONS[div_of(player)][2])


func book(b: int, focus: String, contract := "garantia", camp := "normal", prep: Dictionary = {}) -> bool:
	if player == 0 or not pending.is_empty() or not CAMP.has(focus) or not options().has(b):
		return false
	if not CONTRACTS.has(contract) or not CAMPS.has(camp):
		return false
	var row := quote(player,b,contract,camp)
	if row.cost > row.gross:
		return false
	var f := w.fighter(player)
	var projection := {}
	if not prep.is_empty():
		projection = project(row,focus,prep)
		if projection.is_empty() or projection.net < 0 or projection.advance > balance:
			return false
		if projection.has("weigh"):
			# Antes de assinar ainda se pode rever o camp sem consumir o sorteio,
			# cobrar a entrada ou dar ao atleta qualquer ganho de treino.
			if projection.weigh.excess > 0.0:
				return false
			row.weigh = projection.weigh
			row.training = projection.training
		row.prep = prep.duplicate(true)
		row.advance = projection.advance
		row.cost += row.advance
		balance -= row.advance
		for key: String in projection.gains:
			f.attrs[key] = snappedf(f.a(key) + float(projection.gains[key]), 0.01)
	else:
		for attr in CAMP[focus]:
			var gain := (2.3 if f.a(attr) < f.potential else 0.45) * camp_gain(camp,contract)
			f.attrs[attr] = snappedf(minf(99, f.a(attr) + gain), 0.01)
	pending = row
	pending.focus = focus
	_prepare(pending, projection.get("boost",{}))
	return true


static func camp_gain(camp: String, contract: String) -> float:
	var development := 1.28 if camp == "longo" else (0.57 if camp == "acelerado" else 1.0)
	return development * (0.8 if contract == "tv" else 1.0)


## Só a ficha da pesagem recebe o ajuste de condição. Os atributos
## adquiridos no treino permanecem na carreira após a luta.
static func conditioning(camp: String, contract: String) -> int:
	return (3 if camp == "longo" else (-4 if camp == "acelerado" else 0)) - (2 if contract == "tv" else 0)


func _prepare(row: Dictionary, boost: Dictionary = {}) -> void:
	row.seed = w.rng.randi()
	row.plans = []
	row.corner = true
	row.red = w.fighter(row.a).to_dict().duplicate(true)
	row.blue = w.fighter(row.b).to_dict().duplicate(true)
	if row.has("weigh"):
		row.red.look.body_kg = row.weigh.night
	var readiness := conditioning(row.camp,row.contract)
	if not boost.is_empty():
		for key: String in boost:
			var ix := Fighter.ATTRS.find(key)
			row.red.attrs[ix] = clampf(float(row.red.attrs[ix]) + int(boost[key]), 25.0, 99.0)
	elif readiness != 0:
		for key in ["cardio","velocidade"]:
			var ix := Fighter.ATTRS.find(key)
			row.red.attrs[ix] = clampf(float(row.red.attrs[ix]) + readiness, 25.0, 99.0)


func open_match(row: Dictionary):
	var match_engine := Match.new()
	match_engine.setup(Fighter.from_dict(row.red.duplicate(true)), Fighter.from_dict(row.blue.duplicate(true)),
		row.rounds, row.seed, {"corner":bool(row.get("corner",false)), "pro":bool(row.get("pro",false)), "played":row.get("played",[])})
	return match_engine


func simulate(plans: Array = [], orders: Array = []) -> Dictionary:
	if pending.is_empty():
		return {}
	var engine = open_match(pending)
	for pair: Array in plans:
		if not engine.result.is_empty():
			break
		var played: Dictionary = engine.run_round(pair[0], pair[1])
		orders.append(played.plans)
	if pending.has("prep"):
		while engine.result.is_empty():
			var played: Dictionary = engine.run_round(Camp.next_order(pending.prep,engine),"")
			orders.append(played.plans)
	return engine.run_all()


func _update(row: Dictionary, result: Dictionary) -> void:
	var d := int(row.div)
	var ids := [int(row.a), int(row.b)]
	var win := int(result.winner)
	var ko: bool = result.method in ["KO","TKO"]
	var due := [0]
	for k in range(1, BODIES.size()):
		due.append(belt_challenger(d, k))
	var gap := w.fighter(ids[0]).rating - w.fighter(ids[1]).rating
	var change := (0.5 if win < 0 else float(win == 0)) - 1.0 / (1.0 + pow(10.0, -gap / 400.0))
	for i in 2:
		var f := w.fighter(ids[i])
		f.last_fight_week = int(row.week)
		# A ficha grava centésimos. A mesma precisão vale antes de fechar
		# o jogo para não desempatar o peso por peso ao carregar a carreira.
		f.rating = snappedf(f.rating + change * (96 if i == 0 else -96),0.01)
		f.rest_until = int(row.week) + (10 if ko and win == 1-i else 2)
		f.record["w" if i == win else ("d" if win < 0 else "l")] += 1
		f.streak = maxi(1, f.streak + 1) if win == i else (0 if win < 0 else mini(-1, f.streak-1))
		if win >= 0:
			f.record[("ko_" if ko else "dec_") + ("w" if win == i else "l")] += 1
		f.popularity = clampf(f.popularity + (4 if win == i else -1), 3, 100)
	# Vencer alguém acima faz subir no ranking. A diferença de pontos
	# e uma sequência de vitórias ajudam a conquistar posições extras.
	var list: Array = ladder[d]
	if win >= 0:
		var winner := int(ids[win])
		var loser := int(ids[1-win])
		if row.title:
			if reigns[d].challenger in ids:
				_nominate(d,0)
			if winner == crowns[d]:
				w.fighter(winner).title_defenses += 1
				reigns[d].defenses += 1
			else:
				Record.remember(self,d,row.week,winner)
				crowns[d] = winner
				w.fighter(winner).titles_won += 1
				reigns[d].since = row.week
				reigns[d].defenses = 0
				list.erase(winner)
				list.push_front(winner)
		elif row.get("stage","") == "eliminator":
			_nominate(d,winner)
		elif w.fighter(loser).streak <= -2 and list.find(loser) > list.find(winner):
			# Sequências de derrotas abrem espaço para quem vem abaixo.
			var slide := mini(list.size()-1, list.find(loser) + 1)
			list.erase(loser)
			list.insert(slide,loser)
		elif list.find(winner) > list.find(loser):
			var up := 1 + int(w.fighter(winner).streak >= 2) + int(w.fighter(winner).rating > w.fighter(loser).rating)
			var position := maxi(list.find(loser),list.find(winner) - up)
			list.erase(winner)
			list.insert(position,winner)
	# Cinturões de entidade: quem perde entrega os dele. O 0 acompanha o campeão mundial.
	row.took = []
	if win >= 0:
		var winner := int(ids[win])
		var loser := int(ids[1-win])
		for k: int in row.get("belts", []):
			if int(belts[d][k]) == loser:
				belts[d][k] = winner
				row.took.append(k)
		belts[d][0] = int(crowns[d])
		if not row.took.is_empty() and winner != int(crowns[d]) and list.find(winner) > 1:
			# Campeão de entidade fica logo abaixo do campeão mundial.
			list.erase(winner)
			list.insert(1, winner)
	for k: int in row.took:
		belt_runs[d][k] = 0
	# O prazo das entidades: enfrentar o desafiante dela zera a conta; qualquer outra luta gasta uma.
	row.stripped = []
	for side in 2:
		var held := belts_of(ids[side])
		if held.size() < 2:
			continue
		for k: int in held:
			if k == 0 or row.took.has(k):
				continue
			belt_runs[d][k] = 0 if int(ids[1-side]) == int(due[k]) else int(belt_runs[d][k]) + 1
			if int(belt_runs[d][k]) >= STRIP_AFTER:
				var heir := belt_challenger(d, k)
				if heir != 0:
					belts[d][k] = heir
					belt_runs[d][k] = 0
					row.stripped.append(k)
	row.held = [belts_of(ids[0]), belts_of(ids[1])]
	# A vaga na disputa é protegida até a defesa, inclusive na troca de campeão.
	var challenger := int(reigns[d].challenger)
	if challenger != 0:
		list.erase(challenger)
		list.insert(1,challenger)
	row.after = [rank_of(ids[0]),rank_of(ids[1])]


## Só os resultados vão para a cronologia longa. O clipe da TV tem
## também os dois atletas completos e é bem maior.
func _remember(row: Dictionary) -> void:
	var result: Dictionary = row.result
	var item := {"a":row.a,"b":row.b,"red":row.red.last,"blue":row.blue.last,
		"week":row.week,"stage":row.get("stage","title" if row.title else "ranked"),
		"winner":result.winner,"method":result.method,"round":result.round,"venue":row.venue,
		"net":row.get("net",row.get("commission",0)),"after":row.get("after",[])}
	if not (row.get("belts", []) as Array).is_empty():
		item.belts = (row.belts as Array).duplicate()
		item.took = (row.get("took", []) as Array).duplicate()
		item.unify = bool(row.get("unify", false))
		if not (row.get("stripped", []) as Array).is_empty():
			item.stripped = (row.stripped as Array).duplicate()
	item.metrics = Record.digest(result)
	var nights: Array = history[row.div]
	nights.push_front(item)
	if nights.size() > HISTORY_LIMIT:
		nights.pop_back()


func recent(d: int, id := 0, count := 5) -> Array:
	var items := []
	for item: Dictionary in history[d]:
		if id == 0 or id in [item.a,item.b]:
			items.append(item)
			if items.size() == count:
				break
	return items


func _ai_bout(a: int, b: int, fresh: Array, delegated := false) -> void:
	var row := quote(a,b)
	row.week = w.week
	var debt := int(gym.cards[a].fatigue) if delegated else 0
	_prepare(row, {"cardio":-debt,"velocidade":-debt} if debt else {})
	var e = open_match(row)
	var result: Dictionary = e.run_all()
	_update(row,result)
	row.result = result
	if delegated:
		gym.commission(self,row)
	_remember(row)
	fresh.append(row)


func _ai_night(start := -1) -> void:
	var fresh := []
	for d in ladder.size():
		var pool: Array = []
		var pair := gym.delegate(self,d,start) if start >= 0 else []
		if not pair.is_empty():
			_ai_bout(pair[0],pair[1],fresh,true)
		var champ := int(crowns[d])
		var challenger := int(reigns[d].challenger)
		for id: int in ladder[d]:
			var f := w.fighter(id)
			if not gym.holds(id) and f.last_fight_week < w.week and f.rest_until <= w.week:
				pool.append(id)
		var can_defend := champ in pool and (cycle+d) % 3 == 0
		var bouts := int(not pair.is_empty())
		# O mês do cinturão não impede uma defesa obrigatória. Sem
		# os dois atletas liberados, a vaga continua reservada.
		if challenger != 0:
			if champ in pool and challenger in pool and (mandatory(d) or can_defend):
				_ai_bout(champ,challenger,fresh)
				bouts += 1
			pool.erase(challenger)
		elif can_defend and pool.size() >= 2:
			var rival := int(pool[1])
			if (rank_of(rival) == 1 and w.fighter(rival).streak >= 0) or (rank_of(rival) <= 3 and w.fighter(rival).streak >= 2):
				_ai_bout(champ,rival,fresh)
				pool.erase(rival)
				bouts += 1
		pool.erase(champ)
		while bouts < 2 and pool.size() >= 2:
			# Prioridade a quem espera há mais tempo. A outra vaga
			# é sorteada entre vizinhos para movimentar a base do ranking.
			var slot := w.rng.randi_range(0, pool.size()-2)
			if bouts == 0:
				slot = 0
				if challenger != 0 or rank_of(pool[0]) > 2:
					for j in range(1,pool.size()-1):
						if w.fighter(pool[j]).last_fight_week < w.fighter(pool[slot]).last_fight_week:
							slot = j
			var a: int = pool.pop_at(slot)
			var b: int = pool.pop_at(mini(slot + w.rng.randi_range(0,1),pool.size()-1))
			_ai_bout(a,b,fresh)
			bouts += 1
	archive = fresh


func finish(outcome: Dictionary, plans: Array) -> Dictionary:
	if pending.is_empty() or outcome.is_empty():
		return {}
	# A ferramenta de simulação pode enviar só as ordens manuais. Complete
	# as automáticas antes de arquivar para a TV reproduzir a mesma luta.
	if pending.has("prep") and plans.size() < int(outcome.get("round",0)):
		var complete := []
		if simulate(plans,complete) == outcome:
			plans = complete
	var row := pending
	pending = {}
	row.plans = plans.duplicate(true)
	row.result = outcome.duplicate(true)
	var start := w.week
	w.week = int(row.week)
	if not row.title and reigns[row.div].challenger == player:
		_nominate(row.div,0)
	_update(row, outcome)
	var gross := int(row.gross)
	row.cost = row.get("cost",roundi(gross * 0.28) + mini(800, gross / 5))
	row.bonus = int(row.get("win_bonus",0)) if outcome.winner == 0 else 0
	row.net = gross + int(row.bonus) - int(row.cost)
	if row.get("contract","") == "tv":
		var f := w.fighter(player)
		f.popularity = minf(100.0,f.popularity + 3.0)
	Talk.settle(row,outcome,w.fighter(player))
	_remember(row)
	if row.has("prep"):
		row.fatigue = Camp.carry(row, outcome)
	# A entrada foi descontada ao contratar. Pague só os custos restantes.
	balance += int(row.net) + int(row.get("advance", 0))
	gym.book_result(self,row,row.net,int(row.get("fatigue",0)))
	cycle += 1
	journal.push_front(row)
	if journal.size() > 10:
		journal.pop_back()
	_ai_night(start)
	_develop()
	gym.develop(self,start)
	return row


func _develop() -> void:
	# Também há renovação de adversários no circuito. Os campeões
	# conservam o posto até perderem o cinturão dentro do ringue.
	for d in ladder.size():
		var list: Array = ladder[d]
		for ix in range(1, list.size()):
			var f := w.fighter(list[ix])
			if gym.holds(f.id) or not belts_of(f.id).is_empty():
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
	return {"boxe":1,"gym":gym.snapshot(),"legacy":legacy,"seed":w.seed,"rng":w.rng.state,"week":w.week,"next":w.next_id,
		"roster":list,"player":player,"balance":balance,"cycle":cycle,"crowns":crowns,"belts":belts,"belt_runs":belt_runs,
		"reigns":reigns,"history":history,"ladder":ladder,"pending":pending,"journal":journal,"archive":archive}


static func _boxer_valid(f: Variant) -> bool:
	if not f is Dictionary or not f.get("id") is int or f.get("base") != "boxe":
		return false
	if not f.get("look") is Dictionary or not STYLES.has(f.look.get("bx_style")):
		return false
	if not f.look.get("bx_since",0) is int or f.look.get("bx_since",0) < 0:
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
	if not b.get("corner",false) is bool or not CONTRACTS.has(b.get("contract","garantia")) or not CAMPS.has(b.get("camp","normal")):
		return false
	if b.has("press") and not Talk.valid(b.press):
		return false
	if not Camp.valid_row(b) or not Camp.Weeks.valid_record(b, DIVISIONS[b.div][2]):
		return false
	if b.has("training"):
		if not CAMP.has(b.get("focus")) or b.weeks != {"acelerado":5,"normal":8,"longo":12}.get(b.get("camp")):
			return false
	if not b.get("stage","ranked") in ["ranked","comeback","title","mandatory","eliminator"]:
		return false
	for key in ["cost","win_bonus","bonus","net","weeks","rest"]:
		if b.has(key) and (not b[key] is int or b[key] < 0):
			return false
	for key in ["belts","took","stripped"]:
		if b.has(key):
			if not b[key] is Array or b[key].size() > BODIES.size():
				return false
			for k in b[key]:
				if not k is int or k < 0 or k >= BODIES.size():
					return false
	if b.has("unify") and not b.unify is bool:
		return false
	if b.has("held"):
		if not b.held is Array or b.held.size() != 2:
			return false
		for side in b.held:
			if not side is Array or side.size() > BODIES.size():
				return false
			for k in side:
				if not k is int or k < 0 or k >= BODIES.size():
					return false
	var modern := bool(b.get("corner",false))
	if not b.get("pro",false) is bool or (b.get("pro",false) and not modern):
		return false
	for p in b.plans:
		if not p is Array or p.size() != 2 or not Match.valid_plan(p[0],modern) or not Match.valid_plan(p[1],modern):
			return false
		for order: String in p:
			if not b.get("pro",false) and (order.count("|") > 3 or "@" in order):
				return false
			if "@" in order and DIVISIONS[b.div][3] == 10 and Match.call_info(order).at >= 120:
				return false
	if b.has("played"):
		if not b.played is Array or b.played.size() > b.rounds:
			return false
		for rec in b.played:
			if not Match.Bout.valid(rec, 120.0 if DIVISIONS[b.div][3] == 10 else 180.0):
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
	var count: int = d.ladder.size()
	if count not in [COMPACT, DIVISIONS.size()] or d.crowns.size() != count or not d.get("pending") is Dictionary:
		return {}
	if d.roster.size() != LIMIT * count or d.journal.size() > 10 or d.archive.size() > 2 * count:
		return {}
	var ids := {}
	for f in d.roster:
		if not _boxer_valid(f) or ids.has(f.id) or f.id > d.next:
			return {}
		ids[f.id] = f.look.bx_div
	if not ids.has(d.player):
		return {}
	var seen := {}
	for i in count:
		var group: Variant = d.ladder[i]
		if not group is Array or group.size() != LIMIT or group[0] != d.crowns[i]:
			return {}
		for id in group:
			if ids.get(id,-1) != i or seen.has(id):
				return {}
			seen[id] = true
	if d.has("reigns") or d.has("history"):
		if not _history_valid(d):
			return {}
	if d.has("belts") and not _belts_valid(d, ids):
		return {}
	if not d.pending.is_empty():
		var p: Dictionary = d.pending
		if not _bout_valid(p) or p.a != d.player or ids.get(p.b,-1) != p.div or ids[p.a] != p.div:
			return {}
		if not CAMP.has(p.get("focus")) or p.plans.size() >= p.rounds or p.has("result"):
			return {}
	for b in d.journal + d.archive:
		if not _bout_valid(b) or b.div >= count or not b.get("result") is Dictionary:
			return {}
		if not b.result.get("winner") in [-1,0,1] or not b.result.get("round") is int or not b.result.get("method") in ["KO","TKO","DD","DU","DM","EMP"]:
			return {}
	if not Record.valid(d) or not Gym.valid(d,ids,CAMP):
		return {}
	return d


## Quatro donos por categoria, todos do ranking dela, e o cinturão 0 com o campeão mundial.
static func _belts_valid(data: Dictionary, ids: Dictionary) -> bool:
	if not data.belts is Array or data.belts.size() != data.ladder.size():
		return false
	for d in data.ladder.size():
		var row: Variant = data.belts[d]
		if not row is Array or row.size() != BODIES.size() or row[0] != data.crowns[d]:
			return false
		for id in row:
			if not id is int or ids.get(id, -1) != d:
				return false
	if data.has("belt_runs"):
		if not data.belt_runs is Array or data.belt_runs.size() != data.ladder.size():
			return false
		for runs in data.belt_runs:
			if not runs is Array or runs.size() != BODIES.size():
				return false
			for n in runs:
				if not n is int or n < 0 or n > STRIP_AFTER:
					return false
	return true


static func _history_valid(data: Dictionary) -> bool:
	for key in ["history","reigns"]:
		if not data.get(key) is Array or data[key].size() != data.ladder.size():
			return false
	for d in data.ladder.size():
		var state: Variant = data.reigns[d]
		if not state is Dictionary or not data.history[d] is Array or data.history[d].size() > HISTORY_LIMIT:
			return false
		for key in ["since","defenses","challenger","due"]:
			if not state.get(key) is int or state[key] < 0:
				return false
		if not state.challenger in [0,data.ladder[d][1]]:
			return false
		for item in data.history[d]:
			if not item is Dictionary or not item.get("winner") in [-1,0,1]:
				return false
			for key in ["a","b","week","net","round"]:
				if not item.get(key) is int:
					return false
			var metrics: Variant = item.get("metrics",[])
			if not metrics is Array or (not metrics.is_empty() and metrics.size() != 2 * Record.KEYS.size()):
				return false
			for metric in metrics:
				if not metric is int or metric < 0 or metric > 20000:
					return false
			for key in ["stage","red","blue","venue","method"]:
				if not item.get(key) is String:
					return false
			if not item.get("after") is Array or not item.after.size() in [0,2]:
				return false
			for pos in item.after:
				if not pos is int or pos < 0 or pos >= LIMIT:
					return false
	return true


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
	legacy = d.get("legacy",[])
	# Carreira de antes dos cinturões por entidade: recebe a distribuição inicial sobre o ranking de hoje.
	belts = d.get("belts", [])
	if belts.is_empty():
		for i in ladder.size():
			belts.append(_belt_start(i, ladder[i]))
	belt_runs = d.get("belt_runs", [])
	if belt_runs.size() != ladder.size():
		belt_runs = []
		for i in ladder.size():
			belt_runs.append([0, 0, 0, 0])
	journal = d.journal
	archive = d.archive
	pending = d.pending
	gym.load_data(d)
	if d.has("reigns"):
		reigns = d.reigns
		history = d.history
	else:
		# As carreiras antigas não guardavam o início do reinado.
		_reset_titles()
		history = []
		for i in ladder.size():
			history.append([])
			reigns[i].since = 0
		for i in range(journal.size()-1,-1,-1):
			_remember(journal[i])
		for row in archive:
			_remember(row)
	return true
