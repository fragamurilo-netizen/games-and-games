extends SceneTree
## Confere o perfil de movimento dos atletas (`Movimento`): quem tem perfil próprio, se os números estão na régua, se o mesmo
## atleta anda igual em todo mundo, se dá para reconhecer cada um e se o elenco, na média, anda como nos vídeos de luta real.
## godot --headless --path . --script res://tools/movimento_probe.gd -- [--ver=alex-pereira,sean-omalley]

const REGUA := ["mao_f", "longe_f", "mao_t", "perfil", "tronco", "base", "altura", "cadencia", "quica", "passada", "vai", "gira", "dist", "puxa", "linha", "rola", "finta", "troca"]
## O que as análises publicadas dizem e o perfil tem de mostrar: [quem, campo, sinal, limite].
const SABIDO := [
	["alex-pereira", "mao_f", -1, 1.2], ["alex-pereira", "mao_t", -1, 1.4], ["alex-pereira", "altura", 1, 1.6], ["alex-pereira", "troca", -1, 0.1],
	["ilia-topuria", "tronco", 1, 2.5], ["ilia-topuria", "altura", -1, 0.5], ["ilia-topuria", "linha", 1, 2.0], ["ilia-topuria", "vai", 1, 1.5],
	["sean-strickland", "tronco", -1, 0.4], ["sean-strickland", "altura", 1, 1.6], ["sean-strickland", "vai", 1, 1.5], ["sean-strickland", "mao_f", -1, 1.4],
	["israel-adesanya", "perfil", 1, 2.5], ["israel-adesanya", "longe_f", 1, 1.6], ["israel-adesanya", "puxa", 1, 2.0], ["israel-adesanya", "troca", 1, 1.2],
	["ciryl-gane", "gira", 1, 2.4], ["ciryl-gane", "dist", 1, 0.7], ["ciryl-gane", "troca", 1, 1.4], ["ciryl-gane", "quica", 1, 1.4],
	["petr-yan", "mao_f", 1, 2.5], ["petr-yan", "troca", 1, 1.4], ["justin-gaethje", "mao_f", 1, 2.5], ["justin-gaethje", "vai", 1, 1.5],
	["jiri-prochazka", "mao_f", -1, 0.6], ["jiri-prochazka", "linha", 1, 2.0], ["max-holloway", "gira", 1, 1.6], ["max-holloway", "troca", 1, 1.4],
	["alexander-volkanovski", "finta", 1, 2.5], ["alexander-volkanovski", "troca", 1, 1.2], ["merab-dvalishvili", "vai", 1, 1.6], ["charles-oliveira", "mao_t", 1, 2.5],
	["tom-aspinall", "quica", 1, 1.4], ["tom-aspinall", "mao_f", -1, 1.3], ["sean-omalley", "gira", 1, 1.4], ["stephen-thompson", "perfil", 1, 2.4]]

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FALHA: " + what)


func _initialize() -> void:
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var cast := {}
	var tally := [0, 0, 0]
	var others: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		var m := Movimento.de(f)
		_range(f, m)
		if RealWorld.is_real_fighter(f):
			cast[OwnStyle.key(f)] = f
			tally[int(m.fonte)] += 1
		else:
			others.append(f)
	var rows: Dictionary = Movimento._rows().atletas
	var inside := 0
	for key: String in rows:
		inside += int(cast.has(key))
	print("atletas reais: %d à mão, %d pelos números do UFC, %d pelo jeito e peso; linhas do arquivo no elenco: %d de %d; outros %d" % [tally[2], tally[1], tally[0], inside, rows.size(), others.size()])
	check(tally[2] >= 165 and tally[1] >= 470 and inside >= 640, "perfil próprio não chegou ao elenco")
	_known(cast)
	_apart(cast)
	_average(cast.values(), "elenco real")
	if others.size() >= 200:
		_average(others, "gerados")
	# O mesmo atleta, outra vez e no mundo fictício: o mesmo perfil.
	var first := {}
	for key: String in cast:
		first[key] = JSON.stringify(Movimento.de(cast[key]))
	Movimento.reset()
	OwnStyle.reset()
	var moved := 0
	for key: String in cast:
		moved += int(JSON.stringify(Movimento.de(cast[key])) != first[key])
	check(moved == 0, "%d perfis mudaram na segunda leitura" % moved)
	MirrorWorld.pending = true
	RealWorld.pending = true
	var mirror := WorldGenerator.generate(2027)
	var same := 0
	var total := 0
	for f: Fighter in mirror.fighters.values():
		if f.retired or not RealWorld.is_real_fighter(f) or not rows.has(OwnStyle.key(f)) or not cast.has(OwnStyle.key(f)):
			continue
		total += 1
		var a := Movimento.de(f)
		var b := Movimento.de(cast[OwnStyle.key(f)])
		same += int(int(a.fonte) == int(b.fonte) and absf(float(a.mao_f) - float(b.mao_f)) < 0.65 and (int(a.fonte) < 2 or JSON.stringify(a) == JSON.stringify(b)))
	print("mundo fictício: %d de %d personagens andam como o atleta de origem" % [same, total])
	check(total >= 600 and same >= int(0.97 * total), "o perfil não chegou ao mundo fictício")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ver="):
			for key in a.substr(6).split(","):
				if cast.has(key):
					print(key, " ", Movimento.de(cast[key]), "\n   guarda ", OwnStyle.guard(cast[key], Rig2D.guard_of(cast[key]).trim_prefix("mma_")))
	print("falhas: %d" % fails)
	quit(1 if fails > 0 else 0)


func _range(f: Fighter, m: Dictionary) -> void:
	for k: String in REGUA:
		var span: Array = Movimento.FAIXA.get(k, [0.0, 3.0])
		if not m.has(k) or not is_finite(float(m[k])) or float(m[k]) < float(span[0]) - 0.001 or float(m[k]) > float(span[1]) + 0.001:
			check(false, "%s: %s fora da régua (%s)" % [f.display_name(), k, str(m.get(k))])
			return


func _known(cast: Dictionary) -> void:
	var n := 0
	for rule: Array in SABIDO:
		if not cast.has(rule[0]):
			continue
		n += 1
		var v := float(Movimento.de(cast[rule[0]])[rule[1]])
		check((v - float(rule[3])) * float(rule[2]) >= -0.001, "%s: %s em %.1f" % [rule[0], rule[1], v])
	print("traços conhecidos conferidos: ", n)
	check(n >= 30 or Edition.store, "poucos traços conhecidos no elenco")


## Distância entre dois perfis, em desvios do elenco: o vizinho mais próximo de cada nome da tabela não pode ser cópia dele.
func _apart(cast: Dictionary) -> void:
	var keys: Array = cast.keys().filter(func(k: String) -> bool: return int(Movimento.de(cast[k]).fonte) == 2)
	var mean := {}
	var dev := {}
	for k: String in REGUA:
		var v: Array = keys.map(func(x: String) -> float: return float(Movimento.de(cast[x])[k]))
		mean[k] = v.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / v.size()
		dev[k] = maxf(0.05, sqrt(v.reduce(func(a: float, b: float) -> float: return a + pow(b - float(mean[k]), 2.0), 0.0) / v.size()))
	var near: Array = []
	for a: String in keys:
		var best := INF
		var who := ""
		for b: String in keys:
			if a == b:
				continue
			var d := 0.0
			for k: String in REGUA:
				d += pow((float(Movimento.de(cast[a])[k]) - float(Movimento.de(cast[b])[k])) / float(dev[k]), 2.0)
			if d < best:
				best = d
				who = b
		near.append([sqrt(best), a, who])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	print("vizinho mais parecido, em desvios: mediana %.2f; os mais parecidos: %s" % [near[near.size() / 2][0], ", ".join(near.slice(0, 5).map(func(x: Array) -> String: return "%s e %s %.1f" % [x[1], x[2], x[0]]))])
	check(float(near[near.size() / 2][0]) >= 1.6, "atletas da tabela parecidos demais entre si")


func _average(list: Array, title: String) -> void:
	var sum := {}
	for f: Fighter in list:
		var m := Movimento.de(f)
		for k: String in REGUA:
			sum[k] = float(sum.get(k, 0.0)) + float(m[k]) / list.size()
	print(title, " (", list.size(), "): ", "  ".join(PackedStringArray(REGUA.map(func(k: String) -> String: return "%s %.2f" % [k, sum[k]]))))
	# Vídeo de luta real: mão da frente entre o peito e o queixo, a de trás mais alta, corpo meio de lado e quase em pé.
	check(float(sum.mao_f) > 1.2 and float(sum.mao_f) < 2.1 and float(sum.mao_t) > float(sum.mao_f) and float(sum.perfil) > 0.8 and float(sum.perfil) < 1.9 \
		and float(sum.tronco) > 0.9 and float(sum.tronco) < 1.9 and float(sum.vai) > 0.4, title + ": a média fugiu do que se vê na luta real")
