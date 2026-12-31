extends SceneTree
## Quanto dois atletas da mesma escola lutam diferente (4.33). Monta `--n` atletas iguais em escola e nível,
## põe cada um em `--lutas` lutas contra os mesmos rivais e compara a mistura de golpes de um com a do outro
## (distância de variação total, de 0 a 100: 0 é igual, 100 é nenhum golpe em comum). Roda duas vezes na
## mesma execução, sem e com o estilo próprio, e confere que as armas de cada um aparecem na luta.
## godot --headless --path . --script res://tools/estilo_proprio_luta_probe.gd [-- --escolas=boxe,muay_thai --n=8 --lutas=10 --seed=7]

var fails := 0


func check(ok: bool, what: String) -> void:
	fails += int(not ok)
	if not ok:
		print("FALHA ", what)


func _make(w: GameWorld, base: String, div: String, lvl: float) -> Fighter:
	var f := FighterGenerator.make(w, div, lvl)
	f.base = base
	f.base2 = ""
	f.gift = ""
	FighterGenerator._make_attrs(f, w.rng, lvl, 28, DataDB.division(div))
	f.vida.erase("rep")
	return f


## Mistura de golpes (fração de cada golpe), parte das armas, parte das combinações próprias e resultado.
func _fights(me: Fighter, rivals: Array, seed_v: int) -> Dictionary:
	var kinds := {}
	var total := 0
	var arms := 0
	var own_combo := 0
	var combo := 0
	var ko := 0
	var card := OwnStyle.card(me)
	var names := {}
	for c: Dictionary in card.combos:
		names[c.name] = true
	for i in rivals.size():
		var side := i % 2
		var opp: Fighter = rivals[i]
		var e := FightEngine.new()
		var r := RandomNumberGenerator.new()
		r.seed = hash([seed_v, i, "luta"])
		e.setup(me if side == 0 else opp, opp if side == 0 else me, 3, false, r, {"narrate": true})
		var res := e.run_all()
		ko += int(String(res.get("method", "")) in ["KO", "TKO"])
		for b: Dictionary in e.beats:
			if int(b.get("side", -1)) != side or String(b.get("type", "")) != "golpe":
				continue
			var k := String(b.get("k", ""))
			kinds[k] = int(kinds.get(k, 0)) + 1
			total += 1
			arms += int(k in card.armas)
			combo += int(bool(b.get("sc", false)))
	for k: String in kinds:
		kinds[k] = float(kinds[k]) / maxf(1.0, total)
	return {"mix": kinds, "arms": 100.0 * arms / maxf(1.0, total), "combo": 100.0 * combo / maxf(1.0, total), "ko": ko, "n": total}


static func _distance(a: Dictionary, b: Dictionary) -> float:
	var sum := 0.0
	var keys := {}
	for k: String in a:
		keys[k] = true
	for k: String in b:
		keys[k] = true
	for k: String in keys:
		sum += absf(float(a.get(k, 0.0)) - float(b.get(k, 0.0)))
	return 50.0 * sum


func _initialize() -> void:
	var schools: Array = ["boxe", "muay_thai", "wrestling", "bjj", "karate", "mma"]
	var n := 8
	var bouts := 10
	var seed_v := 7
	var div := "M77"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--escolas="):
			schools = Array(a.substr(10).split(","))
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--lutas="):
			bouts = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var rivals: Array = []
	for i in bouts:
		rivals.append(FighterGenerator.make(w, div, 70.0))
	print("escola        diferença sem → com | armas na luta sem → com | séries sem → com | nocautes sem → com")
	var sum_off := 0.0
	var sum_on := 0.0
	for base: String in schools:
		var cast: Array = []
		for i in n:
			cast.append(_make(w, base, div, 72.0))
		var rows := [[], []]
		for mode in 2:
			OwnStyle.off = mode == 0
			OwnStyle.reset()
			for f: Fighter in cast:
				rows[mode].append(_fights(f, rivals, seed_v))
		OwnStyle.off = false
		var dist := [0.0, 0.0]
		var arms := [0.0, 0.0]
		var combo := [0.0, 0.0]
		var ko := [0, 0]
		for mode in 2:
			var pairs := 0
			for i in n:
				arms[mode] += float(rows[mode][i].arms) / n
				combo[mode] += float(rows[mode][i].combo) / n
				ko[mode] += int(rows[mode][i].ko)
				for j in range(i + 1, n):
					dist[mode] += _distance(rows[mode][i].mix, rows[mode][j].mix)
					pairs += 1
			dist[mode] /= maxf(1.0, pairs)
		sum_off += dist[0]
		sum_on += dist[1]
		print("%-13s %5.1f → %5.1f          | %5.1f%% → %5.1f%%        | %4.1f%% → %4.1f%%   | %d → %d de %d" % [base, dist[0], dist[1], arms[0], arms[1], combo[0], combo[1], ko[0], ko[1], n * bouts])
		check(dist[1] > dist[0] + 3.0, base + ": os atletas da escola não ficaram mais diferentes")
		check(arms[1] > arms[0] * 1.4, base + ": as armas de cada um não aparecem mais na luta")
	print("média: %.1f → %.1f" % [sum_off / schools.size(), sum_on / schools.size()])
	print("falhas: %d" % fails)
	quit(1 if fails > 0 else 0)
