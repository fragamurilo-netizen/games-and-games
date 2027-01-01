extends Node
## Idade, número de lutas e resultados dos gerados fora do UFC, em carreira nova, e o acerto único
## dos saves antigos. Os limites vêm de cards do LFA, do Contender Series e de listas de promessas.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=cartel_circuito_test --out=/tmp/x
const Refit := preload("res://scripts/systems/circuit_records.gd")
var out_dir := ""
var prefix := ""
var fails := 0


func _ready() -> void:
	var real := "--ficticio" not in OS.get_cmdline_user_args()
	RealWorld.pending = real
	var w := Career.new_career("Teste", "TST", "BRA", "Rio de Janeiro", Color.RED, Color.BLUE, 50000.0, 2027)
	_measure(w, "carreira nova")
	_old_save(w)
	print("RESULTADO: ", "TUDO CERTO" if fails == 0 else "%d FALHAS" % fails)
	get_tree().quit(mini(fails, 1))


func _ok(valid: bool, text: String) -> void:
	print("ok: " if valid else "FALHA: ", text)
	fails += int(not valid)


func _pool(w: GameWorld) -> Array:
	return w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.is_pro() and not f.retired and not RealWorld.is_real_fighter(f) and not Promotions.on_roster(w, f) and not History.is_pre_game(w, f))


func _measure(w: GameWorld, tag: String) -> void:
	var pool := _pool(w)
	var adult := 0
	var few := 0
	var hopeless := 0
	var bad_sum := 0
	var young: Array = []
	for f: Fighter in pool:
		var age := w.age_of(f)
		var r := f.record
		if int(r.w) != int(r.ko_w) + int(r.sub_w) + int(r.dec_w) or int(r.l) != int(r.ko_l) + int(r.sub_l) + int(r.dec_l) or absi(f.streak) > f.fights():
			bad_sum += 1
		if age >= 27:
			adult += 1
			few += int(f.fights() <= 5)
			hopeless += int(int(r.l) >= int(r.w) + 2 and f.fights() < 12)
		elif age in [22, 23]:
			young.append(f.fights())
		var past := PastFights.of(w, f)
		if past.size() != f.fights() - f.history.size():
			bad_sum += 1
	young.sort()
	_ok(pool.size() >= 40, "%s: %d gerados fora do UFC" % [tag, pool.size()])
	_ok(float(few) / adult <= 0.03, "%s: %d de %d com 27 anos ou mais têm até 5 lutas" % [tag, few, adult])
	_ok(float(hopeless) / adult <= 0.01, "%s: %d veteranos em atividade só com derrotas" % [tag, hopeless])
	_ok(bad_sum == 0, "%s: cartel, sequência e lista de lutas combinam (%d erros)" % [tag, bad_sum])
	_ok(not young.is_empty() and int(young[young.size() / 2]) in range(3, 9), "%s: aos 22 e 23 anos a mediana é de %s lutas" % [tag, young[young.size() / 2] if not young.is_empty() else "-"])


## Repete o defeito do save antigo: 4-0 e 0-4 aos 28 anos ou mais.
func _old_save(w: GameWorld) -> void:
	var pool := _pool(w).filter(func(f: Fighter) -> bool: return w.age_of(f) >= 27 and f.history.is_empty() and LeaguePast.of(w, f).is_empty())
	var kept := {}
	for i in pool.size():
		var f: Fighter = pool[i]
		var won := i % 2 == 0
		f.record = {"w": 4 if won else 0, "l": 0 if won else 4, "d": 0, "nc": 0, "ko_w": 2 if won else 0, "sub_w": 0, "dec_w": 2 if won else 0,
			"ko_l": 0 if won else 2, "sub_l": 0, "dec_l": 0 if won else 2}
		f.streak = 4 if won else -4
	var mine: Fighter = pool[0]
	mine.team_id = w.user_team_id
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f) or w.is_user_fighter(f):
			kept[f.id] = f.record_text()
	w.event_counters.erase(Refit.FLAG)
	var n := Refit.refit(w)
	_ok(n >= pool.size() - 1, "save antigo: %d de %d cartéis acertados" % [n, pool.size()])
	_ok(kept.keys().all(func(id: int) -> bool: return w.fighter(id).record_text() == kept[id]), "save antigo: reais e atletas do jogador intactos")
	_ok(Refit.refit(w) == 0, "save antigo: o acerto só acontece uma vez")
	mine.team_id = -1
	mine.retired = true
	_measure(w, "save antigo")
