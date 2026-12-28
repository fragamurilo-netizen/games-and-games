extends Node
## Percorre todos os caminhos do mata-mata com resultados conhecidos e
## confere folgas, chaves, desempate, classificação e medalhas.
var bad := 0
var total := 0


func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		if bad < 12:
			print("FALHOU ",label)
		bad += 1


func _ready() -> void:
	var count := 0
	for origin: Dictionary in DB.sports:
		var event := Tournament.configure(origin)
		if not event.has("pools"):
			continue
		count += 1
		check(not origin.has("pools"), "catálogo preservado")
		var id := str(event.id)
		for seed in 20:
			var teams := Roster.make(event,"BRA",seed)
			var cup := Tournament.new()
			cup.start(event,teams,0)
			var games := 0
			var pool := {}
			while cup.stage != "" and games < 12:
				var phase := cup.stage
				var i := cup.opponent
				check(i>0 and i<teams.size(),id+" adversário")
				if phase.begins_with("g"):
					check(not pool.has(i),id+" rival repetido")
					pool[i] = true
				var win := seed%4 == 0 or (seed%4 == 1 and phase != "s") or (seed%4 == 2 and games%2 == 1)
				var tie := cup.can_draw() and seed%4 == 3
				cup.submit(3 if win else 1,1 if win or tie else 3,win)
				games += 1
			check(pool.size() == cup.groups[0].size()-1, id+" todos contra todos")
			check(cup.ranked.size()==teams.size(), id+" classificação")
			for i in teams.size():
				check(cup.ranked.count(i)==1,id+" representação")
				check(cup.table[i].played==pool.size(),id+" número de jogos")
			if seed%4<=1 and cup.saida != "final":
				check(cup.ranked.find(0) == (0 if seed%4==0 else 2),id+" medalha")
			for row: Array in cup.history:
				var phase := str(row[0])
				var same: bool = cup.table[row[1]].group == cup.table[row[2]].group
				if phase == ("o" if cup.sport=="praia" else "q") and cup.sport!="b3":
					check(not same,id+" cruzamento")
				if phase.begins_with("g"):
					check(same,id+" grupo")
				else:
					check(row[5] >= 0,id+" sem empate no mata-mata")
			if seed%4==3 and cup.sport=="fut":
				check(cup.table[0].points==3,id+" três empates")
	check(count>=32,"%d torneios com grupos" % count)
	var chaves := _chaves()
	print("Chaves: %d provas" % chaves)
	print("Torneios: %d formatos em %d provas, %d verificações, %d falhas" % [count,count,total,bad])
	get_tree().quit(int(bad>0))


## Mata-mata desde a primeira rodada: rodadas certas, rival sempre novo, medalha e classificação completas.
func _chaves() -> int:
	var n := 0
	for origin: Dictionary in DB.sports:
		var event := Tournament.configure(origin)
		if not event.has("chave"):
			continue
		n += 1
		var id := str(event.id)
		check(not origin.has("chave"), id + " catálogo preservado")
		for seed in 12:
			var teams := Roster.make(event, "BRA", seed)
			check(teams.size() == int(event.chave), "%s com %d de %d" % [id, teams.size(), event.chave])
			var cup := Tournament.new()
			cup.start(event, teams, 0)
			var games := 0
			var seen := {}
			while cup.stage != "" and games < 10:
				var i := cup.opponent
				check(i > 0 and not seen.has(i), id + " rival novo")
				seen[i] = true
				var win := seed % 3 == 0 or games < seed % 6
				cup.submit(3 if win else 1, 1 if win else 3, win)
				games += 1
			check(cup.ranked.size() == teams.size(), "%s classificação %d de %d" % [id, cup.ranked.size(), teams.size()])
			for i in teams.size():
				check(cup.ranked.count(i) == 1, id + " representação")
			if seed % 3 == 0:
				check(cup.ranked.find(0) == 0, id + " ouro")
				check(1 << games == int(event.chave), "%s: %d jogos até o ouro numa chave de %d" % [id, games, event.chave])
	return n
