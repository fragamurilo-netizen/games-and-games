extends SceneTree
## Cinturões por entidade no boxe: quatro por categoria, o 0 sempre com o campeão mundial, troca só na luta,
## unificação e campeão indiscutível, carreira antiga recebendo a distribuição inicial e arquivo que guarda tudo.
## godot --headless --path . --script res://tools/boxing_belts_probe.gd [-- --mostra]
const League := preload("res://scripts/systems/boxing_world.gd")
var checks := 0
var failures := 0
var path := "user://sonda-cinturoes-%d.cpb" % Time.get_ticks_usec()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(detail)


func _sound(l, tag: String) -> void:
	for d in l.ladder.size():
		var row: Array = l.belts[d]
		_check(row.size() == League.BODIES.size(), "%s: quatro cinturões na categoria %d" % [tag, d])
		_check(int(row[0]) == int(l.crowns[d]) and int(l.ladder[d][0]) == int(l.crowns[d]), "%s: o cinturão 0 é do campeão mundial (%d)" % [tag, d])
		for id: int in row:
			_check((l.ladder[d] as Array).has(id) and l.w.fighters.has(id), "%s: dono fora do ranking da categoria %d" % [tag, d])


func _init() -> void:
	var l := League.new()
	l.generate(905, true)
	_sound(l, "início")
	var spread := {}
	for d in l.ladder.size():
		var owners := {}
		for id: int in l.belts[d]:
			owners[id] = true
		spread[owners.size()] = true
	_check(spread.size() >= 3, "as categorias começam com distribuições diferentes de cinturões")
	# Carreira de verdade: o atleta luta, o circuito anda e os cinturões só mudam de mão em luta.
	l.choose(l.ladder[2][5])
	var changes := 0
	var unifications := 0
	var undisputed := {}
	var strips := 0
	var player_titles := 0
	for night in 70:
		var before: Array = l.belts.duplicate(true)
		var options: Array = l.options()
		if options.is_empty():
			break
		# Prefere quem tem cinturão: é o caminho novo que esta prova quer exercitar.
		var pick: int = options[0]
		for id: int in options:
			if not l.belts_of(id).is_empty():
				pick = id
				break
		var offer: Dictionary = l.quote(l.player, pick)
		var stake: Array = l.belts_at_stake(l.player, pick)
		_check(offer.belts == stake, "a proposta lista os cinturões em jogo")
		if not stake.is_empty():
			_check(int(offer.rounds) == int(League.DIVISIONS[offer.div][3]), "luta por cinturão vai à distância máxima")
		_check(l.book(pick, League.CAMP.keys()[night % 4]), "luta marcada (noite %d)" % night)
		var outcome: Dictionary = l.simulate([])
		var row: Dictionary = l.finish(outcome, [])
		_sound(l, "noite %d" % night)
		# Cada troca tem de aparecer numa luta desta noite com aquele cinturão em jogo.
		var fights: Array = [row] + l.archive
		for d in l.ladder.size():
			for k in League.BODIES.size():
				if int(before[d][k]) == int(l.belts[d][k]):
					continue
				changes += 1
				var found := false
				for bout: Dictionary in fights:
					if int(bout.div) == d and (bout.get("belts", []) as Array).has(k) and int(bout.result.winner) >= 0:
						var winner := int(bout.a if int(bout.result.winner) == 0 else bout.b)
						var loser := int(bout.b if int(bout.result.winner) == 0 else bout.a)
						if winner == int(l.belts[d][k]) and loser == int(before[d][k]):
							found = true
							_check((bout.took as Array).has(k), "a luta registra o cinturão que mudou de mão")
				# A outra forma de trocar: a entidade tira o cinturão de um campeão unificado que não enfrentou o desafiante dela.
				for bout: Dictionary in fights:
					if int(bout.div) == d and (bout.get("stripped", []) as Array).has(k) and int(before[d][k]) in [int(bout.a), int(bout.b)]:
						found = true
						strips += 1
						_check(before[d].count(before[d][k]) >= 2, "só perde cinturão por prazo quem tinha mais de um")
						_check(before[d].count(l.belts[d][k]) == 0, "o cinturão retirado vai para quem não tinha nenhum")
				_check(found, "cinturão %s da categoria %d mudou de dono sem luta nem prazo (noite %d)" % [League.BODIES[k][0], d, night])
		for bout: Dictionary in fights:
			if bool(bout.get("unify", false)) and int(bout.result.winner) >= 0:
				unifications += 1
				var winner := int(bout.a if int(bout.result.winner) == 0 else bout.b)
				_check(l.belts_of(winner).size() >= 2, "quem vence a unificação sai com os cinturões dos dois")
		for d in l.ladder.size():
			if l.belt_rank(int(l.crowns[d])) == "indiscutivel":
				undisputed[d] = true
		if not l.belts_of(l.player).is_empty():
			player_titles += 1
	_check(changes >= 20, "os cinturões circulam (%d trocas)" % changes)
	_check(unifications >= 3, "há lutas de unificação (%d)" % unifications)
	_check(not undisputed.is_empty(), "aparece campeão indiscutível")
	_check(strips >= 5, "as entidades retiram cinturão de quem foge do desafiante (%d)" % strips)
	var all_four := 0
	var owners := 0
	for d in l.ladder.size():
		all_four += int(l.belt_rank(int(l.crowns[d])) == "indiscutivel")
		var seen := {}
		for id: int in l.belts[d]:
			seen[id] = true
		owners += seen.size()
	_check(all_four <= l.ladder.size() * 2 / 3, "os cinturões não acabam todos na mão do campeão mundial (%d de %d categorias)" % [all_four, l.ladder.size()])
	_check(owners * 10 >= l.ladder.size() * 14, "na média há mais de um campeão por categoria (%d donos)" % owners)
	for d in l.ladder.size():
		for k in League.BODIES.size():
			_check(int(l.belt_runs[d][k]) >= 0 and int(l.belt_runs[d][k]) < League.STRIP_AFTER, "prazo da entidade dentro do limite")
	# O arquivo guarda os cinturões e recusa um dono de outra categoria.
	_check(l.options().size() > 0 and l.save(path), "carreira salva")
	var back := League.new()
	_check(back.restore(path) and back.belts == l.belts, "cinturões voltam do arquivo")
	var data: Dictionary = l._snapshot().duplicate(true)
	data.belts[0][1] = int(l.ladder[1][3])
	var payload := var_to_bytes(data)
	_check(League._decode("CPB1".to_ascii_buffer() + League._digest(payload) + payload).is_empty(), "arquivo com dono de outra categoria é recusado")
	data = l._snapshot().duplicate(true)
	data.belts[0][0] = int(l.ladder[0][2])
	payload = var_to_bytes(data)
	_check(League._decode("CPB1".to_ascii_buffer() + League._digest(payload) + payload).is_empty(), "arquivo com o cinturão 0 fora do campeão mundial é recusado")
	# Carreira de antes dos cinturões por entidade: abre, recebe a distribuição e salva de novo.
	data = l._snapshot().duplicate(true)
	data.erase("belts")
	for bout: Dictionary in data.journal + data.archive:
		for key in ["belts", "took", "held", "unify"]:
			bout.erase(key)
	payload = var_to_bytes(data)
	var old_path := path + ".antiga"
	var file := FileAccess.open(old_path, FileAccess.WRITE)
	file.store_buffer("CPB1".to_ascii_buffer() + League._digest(payload) + payload)
	file.close()
	var old := League.new()
	_check(old.restore(old_path, false), "carreira antiga abre")
	_sound(old, "carreira antiga")
	_check(old.save(old_path) and League.new().restore(old_path, false), "carreira antiga salva com os cinturões")
	for p in [path, path + ".bak", path + ".tmp", old_path, old_path + ".bak", old_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if "--mostra" in OS.get_cmdline_user_args():
		print("trocas=%d unificações=%d retiradas=%d indiscutíveis no fim=%d donos no fim=%d categorias que tiveram indiscutível=%d noites do atleta com cinturão=%d" % [changes,
			unifications, strips, all_four, owners, undisputed.size(), player_titles])
	print("Cinturões do boxe • %d verificações, %d falhas" % [checks, failures])
	quit(1 if failures else 0)
