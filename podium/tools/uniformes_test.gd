extends Node
## O uniforme do rival não repete a cor da nossa camisa. Vale para camisa, segunda cor (manga, lateral) e calção, em
## todos os confrontos entre seleções. bash tools/run.sh uniformes_test
const MINIMO := 0.30          # distância em RGB; amarelo do Brasil e amarelo da Espanha ficam a 0,13


func _ready() -> void:
	Save.dry = true
	var falhas := 0
	var n := 0
	var cods := DB.countries.map(func(c: Dictionary) -> String: return c["cod"])
	for nosso: String in cods:
		var camisa: Color = Person.col(nosso, 0)
		for rival: String in cods:
			if rival == nosso:
				continue
			var cores := Kits.cores({"pais": rival, "spec": {"evita": camisa.to_html(false)}}, _troca(nosso, rival))
			n += 1
			for i in 2:
				if _dist(cores[i], camisa) < MINIMO:
					falhas += 1
					if falhas <= 8:
						print("FALHOU %s x %s: cor %d %s perto de %s" % [nosso, rival, i, cores[i].to_html(false), camisa.to_html(false)])
	falhas += _substitutions()
	print("uniformes: %d confrontos · %d falhas" % [n, falhas])
	get_tree().quit(1 if falhas > 0 else 0)


func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _troca(nosso: String, rival: String) -> bool:
	return _dist(Person.col(rival, 1), Person.col(nosso, 0)) > _dist(Person.col(rival, 0), Person.col(nosso, 0))


## Compara a roupa efetiva do titular com a que a mesa prepara para o
## suplente, inclusive quando a seleção precisa trocar a camisa original.
func _substitutions() -> int:
	var saved: Dictionary = Save.d.colecoes
	var stub := Cast.stub
	Save.d.colecoes = {}
	Cast.stub = true
	var failures := 0
	var tests := 0
	var alternatives := {}
	for id: String in ["fut_m","futsal_f","areia_m","basq_f","b3_m"]:
		var ev := Roster.event(id)
		var game: TeamSport = Basket.new() if ev.script == "basket" else TeamSport.new()
		game.ev = ev
		var n := int(Escalacao.medidas(ev)[0])
		for variant in 3:
			var host := Roster.person(ev, "BRA", Escalacao.MUNDO)
			var guest := Roster.person(ev, "ESP", Escalacao.MUNDO)
			Kits.Collection.select(guest, variant)
			game.people = [host, guest]
			var expected := game.swap_kit(guest)
			alternatives[expected] = true
			var starters := game._visita(guest)
			# Duel._split remonta o visitante já com a cor de contraste.
			var repeated := game._side(guest, true)
			var side := Escalacao.elenco(ev, guest)
			var subs := Trocas.new(game)
			for i in mini(2, side.size()-n):
				var source: Array = starters[i]
				var player: Dictionary = side[n+i]
				subs._poe_na_fila(1, i, player)
				var kit: Array = subs.fila.back().kit
				var a: Dictionary = Kits.make(source[1],source[0],source[2])[1]
				var b: Dictionary = Kits.make(kit[0],player,kit[1])[1]
				var ok: bool = kit[0] == source[1] and kit[1] == expected and repeated[i][2] == expected
				ok = ok and player.spec.get("evita","") == source[0].spec.evita
				for k: String in ["top_col","top_col2","top_pattern","bot_col","bot_pattern","sub","punho"]:
					ok = ok and a.get(k) == b.get(k)
				tests += 1
				if not ok:
					print("FALHOU uniforme do reserva ", id, " coleção ", variant, " vaga ", i)
					failures += 1
		game.free()
	Save.d.colecoes = saved
	Cast.stub = stub
	if alternatives.size() != 2:
		failures += 1
		print("FALHOU cobertura da escolha de camisa")
	print("Uniforme de visitantes · %d substituições · %d falhas" % [tests,failures])
	return failures
