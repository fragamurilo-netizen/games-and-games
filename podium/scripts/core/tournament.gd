class_name Tournament
extends RefCounted
## Calendário de seleções. Uma rodada inteira avança por vez. O sorteio dos
## outros jogos não altera a semente que governa a bola e os adversários.
## O tamanho dos grupos e das chaves, a saída para o mata-mata e a repescagem vêm da edição (data/regulamentos.json).
const VOLTAS := {64:"r1", 32:"r2", 16:"o", 8:"q", 4:"s"}

var sport: String
var teams: Array
var groups := []
var table := []
var calendar := []
var fixtures := []
var history := []
var ranked := []
var stage := ""
var me: int
var opponent := -1
var duration := 1
var group_day := 0
var rounds := 0
var rng := RandomNumberGenerator.new()
var _bye := []
var _out := []
var _bronze := []
var saida := ""                    # como os grupos viram mata-mata
var bronzes := 1
var repescagem := ""               # "", "quartas" (judô) ou "finalistas" (luta e taekwondo)
var _passos := {}                  # fase -> [vencedores, perdedores] de cada confronto, na ordem da chave
var _bronzes := []                 # confrontos que valem bronze, à espera da repescagem


static func configure(ev: Dictionary) -> Dictionary:
	var f := Regulamento.torneio(ev)
	if f.is_empty():
		return ev
	var event := ev.duplicate(true)
	if f.has("chave"):
		event.n = mini(int(f.chave), 1 << int(log(DB.countries.size()) / log(2.0)))
		event.chave = event.n
	else:
		event.n = int(f.grupos)*int(f.times)
		event.pools = int(f.grupos)
	event.saida = str(f.get("saida", ""))
	event.bronzes = int(f.get("bronzes", 1))
	event.repescagem = str(f.get("repescagem", ""))
	return event


func start(event: Dictionary, people: Array, player: int) -> void:
	sport = str(event.id).get_slice("_",0)
	me = player
	duration = clampi(int(Save.opt("dur")),0,3)
	teams = people
	saida = str(event.get("saida", ""))
	bronzes = int(event.get("bronzes", 1))
	repescagem = str(event.get("repescagem", ""))
	rng.seed = hash("%s:%s" % [event.id, teams[me].semente])
	if event.has("chave"):
		_monta_chave()
		_find_game()
		return
	var draw := range(teams.size())
	for i in range(draw.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var tmp: int = draw[i]
		draw[i] = draw[j]
		draw[j] = tmp
	for i in int(event.pools):
		groups.append([])
	for i in draw.size():
		var g := i % groups.size()
		groups[g].append(draw[i])
		table.append({"group":0,"played":0,"points":0,"wins":0,"scored":0,"against":0,"seed":0})
	for g in groups.size():
		var wheel: Array = groups[g].duplicate()
		for i: int in wheel:
			table[i].group = g
			table[i].seed = draw.find(i)
		if wheel.size() % 2:
			wheel.append(-1)
		for day in wheel.size()-1:
			if day == calendar.size():
				calendar.append([])
			for i in wheel.size() >> 1:
				var a := int(wheel[i])
				var b := int(wheel[-1-i])
				if mini(a,b) >= 0:
					calendar[day].append([a,b])
			wheel.insert(1,wheel.pop_back())
	rounds = calendar.size()
	_next_group_day()
	_find_game()


## Sorteio dirigido: 1 e 2 em pontas opostas, 3 e 4 nas outras metades, o resto por sorteio dentro da faixa.
func _monta_chave() -> void:
	var n := teams.size()
	var forca := []
	for i in n:
		forca.append([float(teams[i].forca) + rng.randfn(0.0, 0.05), i])
		table.append({"group":i,"played":0,"points":0,"wins":0,"scored":0,"against":0,"seed":0})
	forca.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var ordem := forca.map(func(x: Array) -> int: return x[1])
	var cabecas := n >> 2
	var resto := ordem.slice(cabecas)
	for i in range(resto.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = resto[i]
		resto[i] = resto[j]
		resto[j] = tmp
	ordem = ordem.slice(0, cabecas) + resto
	for i in n:
		table[ordem[i]].seed = i
	var vagas := [0]
	while vagas.size() < n:
		var nova := []
		for v: int in vagas:
			nova.append(v)
			nova.append(vagas.size() * 2 - 1 - v)
		vagas = nova
	fixtures = []
	for i in range(0, n, 2):
		fixtures.append([ordem[vagas[i]], ordem[vagas[i + 1]]])
	stage = "r1" if n > 16 else VOLTAS[n]


func _next_group_day() -> void:
	fixtures = calendar[group_day]
	group_day += 1
	stage = "g%d" % group_day


func can_draw() -> bool:
	return stage.begins_with("g") and sport in ["fut","hand","hoq","rug","futsal"]


func _find_game() -> void:
	opponent = -1
	while stage != "":
		for pair: Array in fixtures:
			if me in pair:
				opponent = int(pair[1] if pair[0] == me else pair[0])
				return
		# Folga em chave ímpar, vaga direta ou eliminação.
		_play_day(0,0,false)


func submit(a: int, b: int, won: bool) -> void:
	_play_day(a,b,won)
	_find_game()


func _simulate(a: int,b: int) -> Array:
	var edge := clampf(float(teams[a].forca)-float(teams[b].forca),-0.5,0.5)
	if sport in ["judo", "boxe", "luta", "greco"]:
		return [1, 0] if rng.randf() < 0.50 + edge * 0.8 else [0, 1]
	var target := int({"volei":3, "praia":2, "tenis":2, "mesa":4, "badminton":2, "squash":3, "tkd":2}.get(sport,0))
	if target:
		if duration<3:
			target = 1
		var losing := rng.randi_range(0,target-1)
		return [target,losing] if rng.randf() < 0.50+edge*0.7 else [losing,target]
	var base := float({"basq":81, "b3":17, "hand":29, "hoq":2, "polo":10, "rug":18, "futsal":3.2, "areia":4.5, "lax":13, "flag":26, "beisebol":4.6, "softbol":3.8, "cricket":148, "espada":13, "florete":13, "sabre":13}.get(sport,1.4))
	# Os jogos paralelos usam a mesma escala de tempo da partida em campo.
	if duration<3:
		var compressed := float({"basq":11, "b3":5, "hand":6, "hoq":1.4, "polo":4, "rug":8, "futsal":2.4, "areia":3.2, "lax":6, "flag":14, "beisebol":3.4, "softbol":3.0, "cricket":38, "espada":13, "florete":10, "sabre":10}.get(sport,1.1))
		base = compressed*float([0.7,1.0,1.8][duration])
	var spread := sqrt(base)
	var x := maxi(0,roundi(rng.randfn(base+edge*spread,spread)))
	var y := maxi(0,roundi(rng.randfn(base-edge*spread,spread)))
	if sport == "b3":
		x = mini(21,x)
		y = mini(21,y)
	if sport == "rug":
		x = _tries(x)
		y = _tries(y)
	if x == y and not can_draw() and sport != "polo":
		var extra := 5 if sport == "rug" else 1
		if rng.randf() < 0.50+edge*0.7:
			x += extra
		else:
			y += extra
	return [x,y]


func _tries(score: int) -> int:
	var total := 0
	for i in roundi(score/6.0):
		total += 7 if rng.randf() < 0.63 else 5
	return total


func _record(i: int,x: int,y: int,win: bool) -> void:
	var row: Dictionary = table[i]
	row.played += 1
	row.scored += x
	row.against += y
	row.wins += int(win)
	match sport:
		"basq","praia": row.points += 2 if win else 1
		"b3": row.points += int(win)
		"rug": row.points += 3 if win else (2 if x == y else 1)
		"hand": row.points += 2 if win else int(x == y)
		"volei":
			var tie_break := maxi(x,y) == 3 and mini(x,y) == 2
			row.points += (2 if win else 1) if tie_break else (3 if win else 0)
		"polo": row.points += (2 if win else 1) if x == y else (3 if win else 0)
		_: row.points += 3 if win else int(x == y)


func better(i: int,j: int) -> bool:
	var a: Dictionary = table[i]
	var b: Dictionary = table[j]
	if sport == "volei" and a.wins != b.wins:
		return a.wins > b.wins
	if a.points != b.points:
		return a.points > b.points
	if sport in ["volei","praia"]:
		var ratio_a := float(a.scored)/maxf(a.against,0.01)
		var ratio_b := float(b.scored)/maxf(b.against,0.01)
		if ratio_a != ratio_b:
			return ratio_a > ratio_b
	if sport != "b3" and a.scored-a.against != b.scored-b.against:
		return a.scored-a.against > b.scored-b.against
	if a.scored != b.scored:
		return a.scored > b.scored
	return a.seed < b.seed


func _play_day(a: int,b: int,won: bool) -> void:
	var winners := []
	var losers := []
	var group := stage.begins_with("g")
	for pair: Array in fixtures:
		var i := int(pair[0])
		var j := int(pair[1])
		var user := me in pair
		var score := ([a,b] if i == me else [b,a]) if user else _simulate(i,j)
		var left := (won == (i == me)) if user else (int(score[0]) > int(score[1]))
		var draw: bool = can_draw() and score[0] == score[1]
		if not user and not draw and score[0] == score[1]:
			# No polo, desempate por pênaltis vale dois pontos e não entra no saldo.
			left = rng.randf() < 0.5
		history.append([stage,i,j,score[0],score[1],-1 if draw else (i if left else j)])
		if group:
			_record(i,score[0],score[1],left and not draw)
			_record(j,score[1],score[0],not left and not draw)
		else:
			winners.append(i if left else j)
			losers.append(j if left else i)
	if group:
		for pool: Array in groups:
			pool.sort_custom(better)
		if group_day < rounds:
			_next_group_day()
		else:
			_qualify()
		return
	_passos[stage] = [winners, losers]
	match stage:
		"s":
			_bronze = losers
			if repescagem != "":
				_chama_repescagem()
				return
			stage = "f"
			fixtures = [winners]
		"f":
			ranked = winners+losers
			if bronzes == 2:
				# sem disputa (boxe), os dois semifinalistas são bronze; com repescagem, já lutaram por ele
				_encerra(_bronze)
				return
			fixtures = [_bronze]
			stage = "b"
		"b":
			if repescagem != "":
				_bronze = winners+losers
				stage = "f"
				fixtures = [_passos["s"][0]]
				return
			ranked += winners+losers
			_encerra([])
		"p":
			if repescagem != "":
				for x: int in losers:
					_out.push_front(x)
				# quem sai da repescagem enfrenta um semifinalista vencido: no judô, o da outra metade
				stage = "b"
				var sf: Array = _passos["s"][1]
				fixtures = [[winners[0], sf[1 if repescagem == "quartas" else 0]], [winners[1], sf[0 if repescagem == "quartas" else 1]]]
				return
			losers.sort_custom(better)
			_out = losers + _out
			var cabecas := _bye
			_bye = []
			_seed(cabecas + winners)
		_:
			if stage == "q" and repescagem == "quartas":
				pass                         # os quatro ainda voltam pela repescagem
			else:
				var saem := losers.duplicate()
				saem.sort_custom(better)
				_out = saem + _out
			if not _bye.is_empty():
				# folga: os líderes entram na semifinal, cada um do lado oposto ao seu grupo
				stage = "s"
				fixtures = [[_bye[0], winners[1]], [_bye[1], winners[0]]]
				_bye = []
				return
			stage = VOLTAS[winners.size()]
			fixtures = []
			for i in range(0,winners.size(),2):
				fixtures.append([winners[i],winners[i+1]])


func _encerra(meio: Array) -> void:
	ranked = ranked + meio + _out
	stage = ""
	fixtures = []


## Segunda chance. No judô voltam os quatro derrotados nas quartas; na luta e no taekwondo, quem perdeu para um finalista.
func _chama_repescagem() -> void:
	stage = "p"
	fixtures = []
	if repescagem == "quartas":
		var q: Array = _passos["q"][1]
		fixtures = [[q[0], q[1]], [q[2], q[3]]]
		return
	for finalista: int in _passos["s"][0]:
		var vitimas := []
		for fase: String in ["o", "q"]:
			vitimas.append(int(_passos[fase][1][(_passos[fase][0] as Array).find(finalista)]))
		for x: int in vitimas:
			_out.erase(x)
		fixtures.append(vitimas)


func _qualify() -> void:
	var seeds := []
	for place in groups[0].size():
		var line := []
		for pool: Array in groups:
			line.append(pool[place])
		line.sort_custom(better)
		seeds += line
	match saida:
		"b3", "praia":
			var direct := 2 if saida == "b3" else 14
			_bye = seeds.slice(0,direct)
			_out = seeds.slice(direct+4)
			stage = "p"
			fixtures = [[seeds[direct],seeds[direct+3]], [seeds[direct+1],seeds[direct+2]]]
			return
		"b3x12":
			# primeiro e segundo esperam nas quartas; terceiro pega o sexto do outro grupo, quarto pega o quinto
			_bye = seeds.slice(0,4)
			_out = []
			stage = "p"
			var a: Array = groups[0]
			var b: Array = groups[1]
			fixtures = [[a[2],b[5]], [b[2],a[5]], [a[3],b[4]], [b[3],a[4]]]
			return
		"semi":
			_out = seeds.slice(4)
			stage = "s"
			fixtures = [[groups[0][0], groups[1][1]], [groups[1][0], groups[0][1]]] if groups.size() == 2 else [[seeds[0], seeds[3]], [seeds[1], seeds[2]]]
			return
		"final":
			_out = seeds.slice(4)
			_bronze = [seeds[2], seeds[3]]
			stage = "f"
			fixtures = [[seeds[0], seeds[1]]]
			return
		"folga":
			_bye = [groups[0][0], groups[1][0]]
			_out = []
			stage = "q"
			fixtures = [[groups[0][1], groups[1][2]], [groups[1][1], groups[0][2]]]
			return
	if groups.size() == 16:
		_out = seeds.slice(16)
		_seed(seeds.slice(0, 16))
		return
	_out = seeds.slice(8)
	if groups.size() == 2:
		stage = "q"
		fixtures = []
		for i in [0,2,1,3]:
			fixtures.append([groups[0][i],groups[1][3-i]])
	elif groups.size() == 4:
		stage = "q"
		fixtures = []
		for i in [0,2,1,3]:
			fixtures.append([groups[i][0],groups[i^1][1]])
	else:
		_seed(seeds.slice(0,8))


## Cabeças de chave em metades opostas. Evita reencontro já na estreia.
func _seed(seeds: Array) -> void:
	stage = {4:"s",8:"q",16:"o"}[seeds.size()]
	if seeds.size() == 4:
		fixtures = [[seeds[0],seeds[3]],[seeds[1],seeds[2]]]
		return
	var half := seeds.size() >> 1
	var bottom := seeds.slice(half)
	bottom.reverse()
	fixtures = []
	if not _pair(seeds.slice(0,half),bottom):
		# todos os que sobraram vieram do mesmo grupo: aí o reencontro é inevitável
		fixtures = []
		for i in half:
			fixtures.append([seeds[i], bottom[i]])
	var order := [0,3,1,2] if half == 4 else [0,7,3,4,1,6,2,5]
	var matches := fixtures
	fixtures = []
	for k: int in order:
		fixtures.append(matches[k])


func _pair(top: Array, bottom: Array) -> bool:
	if bottom.is_empty():
		return true
	var i := int(top[fixtures.size()])
	for j: int in bottom:
		if table[i].group == table[j].group:
			continue
		var rest := bottom.duplicate()
		rest.erase(j)
		fixtures.append([i,j])
		if _pair(top,rest):
			return true
		fixtures.pop_back()
	return false
