extends RefCounted
## Curadoria do portal. Uma chamada aponta para o recorte da luta arquivada.
## O treino usa uma simulação isolada e só entra com a identificação de treino.
const Player := preload("res://scripts/ui/components/combate_player.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")


static func feature(w: GameWorld, bout_id := -1, fighter_id := -1, cue: Array = []) -> Control:
	var list := _program(w, bout_id, fighter_id, false)
	if list.is_empty():
		return null
	# Ao abrir o Raio X, a primeira foto e o atalho da TV devem mostrar
	# a sequência citada. Se o arquivo mudar, não atribua outra ação à frase.
	if not cue.is_empty():
		var b := w.bout(bout_id)
		if not b or cue.size() != 6 or int(cue[0]) < 0 or int(cue[0]) >= b.reel.size():
			return null
		var seq := Reel.unpack(b.reel[int(cue[0])])
		var at := int(cue[1])
		if at < 0 or at >= seq.size():
			return null
		var beat: Dictionary = seq[at]
		if int(beat.r) != int(cue[2]) or int(beat.t) != int(cue[3]) or beat.type != cue[4] or int(beat.side) != int(cue[5]):
			return null
		list[0].clip = int(cue[0])
		list[0].round = int(beat.r)
		list[0].step = at
	var player := Player.new()
	player.setup(w, list, false)
	return player


static func section(w: GameWorld) -> Control:
	var list := _program(w, -1, -1, true)
	if list.is_empty():
		return UIKit.state_block("empty", "Sem gravações", "A próxima luta gravada entra aqui.")
	var player := Player.new()
	player.setup(w, list, true)
	return player


static func _program(w: GameWorld, bout_id: int, fighter_id: int, gallery: bool) -> Array:
	var list := []
	if bout_id >= 0:
		# Nunca substitui a prova de uma luta por um duelo parecido.
		_archived(w, w.bout(bout_id), list)
		return list
	var candidates := []
	for b: Bout in w.bouts.values():
		if (fighter_id >= 0 and not b.has(fighter_id)) or not Reel.playable(w, b):
			continue
		var score := b.week * 100 + 25 * int(b.home_reel or w.followed.has(b.a) or w.followed.has(b.b))
		score += 12 * int(b.title) + 6 * int(b.main_event) + 4 * int(not Reel.notable(b, w.event(b.event_id)).is_empty())
		candidates.append([score,b.id])
	candidates.sort()
	for i in range(candidates.size()-1, -1, -1):
		_archived(w, w.bout(candidates[i][1]), list)
		if list.size() >= (6 if gallery else 1):
			break
	if gallery or list.is_empty():
		_practice(w, fighter_id, list, 4 if gallery else 1)
	return list


static func _archived(w: GameWorld, b: Bout, list: Array) -> void:
	if not Reel.playable(w, b):
		return
	var index := -1
	var score := -1.0
	for i in b.reel.size():
		var clip: Array = b.reel[i]
		if clip.size() < 2 or (clip[1] as Array).is_empty():
			continue
		var value := Reel.climax(clip)
		if value > score and (clip[1] as Array).any(func(row: Array):
				return row.size() >= 11 and String(row[1]) in Player.ACTIONS):
			score = value
			index = i
	if index >= 0:
		list.append({"a":b.a, "b":b.b, "bout":b.id, "clip":index,
			"source":w.event(b.event_id).name, "round":int(b.reel[index][0])})


## Uma dupla por categoria, dando lugar aos atletas seguidos e ao elenco
## da academia. A segunda vaga nunca é de outro peso, sexo ou modalidade.
static func _practice(w: GameWorld, fid: int, list: Array, limit: int) -> void:
	var first := w.fighter(fid) if fid >= 0 else null
	if fid >= 0 and (first == null or first.retired or RealPhotos.real_identity(first, w)):
		return
	var groups := {}
	for f: Fighter in w.fighters.values():
		if f.retired or f.id == fid or (first != null and (f.division != first.division or f.sex != first.sex)):
			continue
		if RealPhotos.real_identity(f, w):
			continue
		var key := "%s/%s" % [f.division,f.sex]
		if not groups.has(key):
			groups[key] = []
		var score := f.popularity + 40.0 * float(w.is_user_fighter(f) or w.is_followed(f))
		# Rodízio semanal determinístico sem sorteio na carreira.
		score += float(hash([f.id, w.week]) % 190) / 10.0
		groups[key].append([score, f.id])
	var pairs := []
	for members: Array in groups.values():
		members.sort()
		if not first and members.size() < 2:
			continue
		var a: int = first.id if first != null else int(members.pop_back()[1])
		pairs.append([members[-1][0],a,members[-1][1]])
	pairs.sort()
	var chosen := {}
	for pass_id in 2:
		for idx in range(pairs.size()-1, -1, -1):
			var pair: Array = pairs[idx]
			var f := w.fighter(pair[1])
			if chosen.has(f.id) or (pass_id == 0 and chosen.has(f.sex)):
				continue
			list.append({"a":f.id, "b":pair[2], "bout":-1, "clip":-1, "source":Matchmaker.division_short(f.division)})
			chosen[f.id] = true
			chosen[f.sex] = true
			limit -= 1
			if limit <= 0:
				return
