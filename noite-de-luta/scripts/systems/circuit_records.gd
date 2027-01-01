extends RefCounted
## Acerto único dos saves de antes da 4.15.0. Um gerado de 28 anos podia ser promessa com 4-0, ou
## seguir em atividade com 0-4. Aqui ele ganha as lutas de circuito que faltam para a idade, todas
## anteriores às que o save já mostra. Nenhum resultado existente muda, nem a sequência atual.
## Ficam de fora os atletas do jogador, os reais, o Mundo espelho e quem ainda é amador.

const FLAG := "_cartel_v"
const VERSION := 1


static func refit(w: GameWorld) -> int:
	if w == null or int(w.event_counters.get(FLAG, 0)) >= VERSION:
		return 0
	w.event_counters[FLAG] = VERSION
	var changed := 0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or w.is_user_fighter(f) or f.id == int(w.athlete.get("id", -1)) or f.vida.has("espelho") \
				or RealWorld.is_real_fighter(f) or f.look.has("ed") or f.division not in GenReal.FINISH:
			continue
		if History.is_pre_game(w, f):
			continue
		if _extend(w, f):
			changed += 1
	return changed


static func _extend(w: GameWorld, f: Fighter) -> bool:
	var age := w.age_of(f)
	var kind := f.path.split(":")[0] if f.path != "" else "academia"
	var need := GenReal.road(age, kind, f.is_female())
	var rec := f.record.duplicate()
	var level := float(f.level())
	if GenReal.credible(rec, need, level, age):
		return false
	# Quem estreou dentro da carreira tem todas as lutas registradas. Não há espaço antes delas.
	if f.fights() <= f.history.size():
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.id, f.face_seed, "estrada"])
	var fin: Array = GenReal.FINISH[f.division]
	var chance := clampf(0.70 + (level - 55.0) * 0.012, 0.58, 0.90)
	var added := 0
	while added < 12 and not GenReal.credible(rec, need + rng.randi_range(0, 1), level, age):
		var won := rng.randf() < chance or int(rec.l) > int(rec.w)
		var x := rng.randf() * 100.0
		var how := "ko" if x < float(fin[0]) else ("sub" if x < float(fin[0]) + float(fin[1]) else "dec")
		var key := "_w" if won else "_l"
		rec[key.right(1)] = int(rec[key.right(1)]) + 1
		rec[how + key] = int(rec[how + key]) + 1
		added += 1
	if added == 0:
		return false
	f.record = rec
	var years := ceili(added / (2.5 * (0.82 if f.is_female() else 1.0)))
	f.vida["estreia_mma"] = clampi(int(f.vida.get("estreia_mma", age - 1)) - years, 18, age)
	return true
