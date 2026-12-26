extends Node
## Teste das provas, sem tela: 2.000 provas por tipo, momentos válidos, tempo, e calibragem dos minigames com piloto.
##   -- --tool=reality/trial_test [--n=2000] [--parte=sim|mini] [--so=id] [--mostra=1]
const Sim := preload("res://scripts/reality/trials/trial_sim.gd")
const Mini := preload("res://scripts/reality/trials/minigame.gd")
const SK := ["forca", "equilibrio", "coordenacao", "resistencia", "memoria", "concentracao", "raciocinio", "agilidade", "natacao", "cozinha"]
const TR := ["paciencia", "res_pressao", "tol_frustracao", "competitividade", "trabalho_grupo", "lideranca", "risco", "int_estrategica", "leitura_social",
	"impulsividade", "autocontrole", "organizacao", "humor", "extroversao", "autoconfianca", "adaptacao", "int_social", "fofoca", "flexibilidade", "preguica"]
const NM := ["Bia", "Caio", "Duda", "Enzo", "Flá", "Gui", "Helô", "Ivan", "Jô", "Kleber", "Lia", "Muri", "Nanda", "Otto", "Pri", "Quim", "Rafa", "Sol", "Téo", "Vivi"]

class P extends RefCounted:
	var id := 0
	var apelido := ""
	var sexo := "f"
	var traits := {}
	var skills := {}
	var emo := {}
	func emo_v(n: String) -> float: return emo.get(n, 0.0)

var fails := 0
var rng := RandomNumberGenerator.new()


func _bad(s: String) -> void:
	fails += 1
	if fails < 40:
		print("FALHA: ", s)


func _cast(n: int) -> Array:
	var out := []
	for i in n:
		var p := P.new()
		p.id = 100 + i
		p.apelido = NM[i]
		p.sexo = "f" if i % 2 == 0 else "m"
		for k: String in SK: p.skills[k] = clampf(rng.randfn(0.5, 0.18), 0.03, 0.97)
		for k: String in TR: p.traits[k] = clampf(rng.randfn(0.5, 0.18), 0.03, 0.97)
		for k: String in ["exaustao", "ansiedade", "estresse", "tedio", "frustracao", "raiva", "medo", "euforia", "entusiasmo"]: p.emo[k] = pow(rng.randf(), 2.0) * 0.8
		out.append(p)
	return out


func _ready() -> void:
	var n := 2000
	var parte := ""
	var so := ""
	var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="): n = int(a.substr(4))
		if a.begins_with("--parte="): parte = a.substr(8)
		if a.begins_with("--so="): so = a.substr(5)
		if a == "--mostra=1": show = true
	rng.seed = 42
	if parte in ["", "sim"]:
		_defs()
		_sims(n, show)
	if parte == "bruto":
		_raws(so)
	elif parte != "sim":
		_minis(so)
	print("OK" if fails == 0 else "FALHOU: %d" % fails)
	get_tree().quit(1 if fails else 0)


func _defs() -> void:
	var ids := {}
	var all := Sim.all()
	if all.size() < 36: _bad("só %d provas" % all.size())
	for d: Dictionary in all:
		if ids.has(d.id): _bad("id repetido " + d.id)
		ids[d.id] = true
		if not d.minigame in Mini.ids(): _bad("minigame " + d.minigame)
		for k: String in d.pesos:
			if not k in SK: _bad("%s: habilidade %s" % [d.id, k])
		for k: String in d.traits:
			if not k in TR: _bad("%s: traço %s" % [d.id, k])
		if d.uso.is_empty() or str(d.texto).length() < 40 or str(d.regra).length() < 20: _bad(d.id + ": texto ou uso")
		if d.cena.sai.size() < 2 or d.cena.boa.size() < 2: _bad(d.id + ": cena")
	for u in ["lider", "imunidade", "castigo", "bate_volta"]:
		if Sim.for_use(u).size() < 8: _bad("poucas provas de " + u)
	print("provas: ", all.size())


func _sims(n: int, show: bool) -> void:
	var by := {}
	for d: Dictionary in Sim.all():
		by.get_or_add(d.tipo, []).append(d)
	var worst := 0.0
	var texts := {}
	var total_m := 0
	for tipo: String in by:
		var best_w := 0
		var top3 := 0
		var cor := 0.0
		var us := 0
		var pwin := [0, 0, 0]
		var mcount := 0
		var np := 14
		for k in n:
			var d: Dictionary = by[tipo][k % by[tipo].size()]
			var c := _cast(np)
			var apt := {}
			for p: P in c: apt[p.id] = Sim.aptitude(d, p)
			var t0 := Time.get_ticks_usec()
			var r := Sim.run(d, c, rng)
			us += Time.get_ticks_usec() - t0
			_valid(d, c, r)
			mcount += r.momentos.size()
			total_m += r.momentos.size()
			for m: Dictionary in r.momentos: texts[m.txt] = true
			if show and k < 1:
				print("--- ", d.nome, " ", r.placar.values().slice(0, 4), " ", r.times)
				for m: Dictionary in r.momentos: print("   %5.1f %s" % [m.t, m.txt])
			# correlação de postos entre aptidão e colocação (em times, pela média do time)
			var ids := apt.keys()
			ids.sort_custom(func(x: int, y: int) -> bool: return apt[x] > apt[y])
			var dd := 0.0
			for i in np:
				var df: float = i - r.ordem.find(ids[i])
				dd += df * df
			cor += 1.0 - 6.0 * dd / (np * (np * np - 1.0))
			if r.ordem[0] == ids[0]: best_w += 1
			if r.ordem[0] in ids.slice(0, 3): top3 += 1
			if k < 600:
				for j in 3:
					var w := Sim.run(d, c, rng, [0.3, 0.58, 0.9][j], 103)
					if 103 == w.vencedor or w.times.size() and 103 in w.times[0].ids: pwin[j] += 1
		cor /= n
		var bw := float(best_w) / n
		print("%-12s correlação %.2f | melhor vence %4.1f%% | dos 3 melhores %4.1f%% | jogador 0,30/0,58/0,90 vence %s%% | %.2f ms | %.1f momentos" % [
			tipo, cor, bw * 100, 100.0 * top3 / n, pwin.map(func(x: int) -> int: return x * 100 / mini(n, 600)), us / 1000.0 / n, float(mcount) / n])
		var team: bool = tipo in ["equipe", "dupla"]
		if tipo == "sorte":
			if cor > 0.4 or cor < 0.02: _bad("sorte com correlação %.2f" % cor)
		else:
			if cor < (0.12 if team else 0.45) or cor > 0.93: _bad("%s: correlação %.2f" % [tipo, cor])
			if bw < 1.3 / np or bw > 0.7: _bad("%s: melhor vence %.2f" % [tipo, bw])
		if pwin[2] <= pwin[1] or pwin[1] < pwin[0]: _bad(tipo + ": nota do jogador não ajuda")
	# 20 pessoas: tempo
	for tipo: String in by:
		var c := _cast(20)
		var t0 := Time.get_ticks_usec()
		for k in 200: Sim.run(by[tipo][k % by[tipo].size()], c, rng)
		var ms := (Time.get_ticks_usec() - t0) / 200000.0
		worst = maxf(worst, ms)
	print("20 pessoas: pior tipo %.2f ms | %d frases diferentes em %d" % [worst, texts.size(), total_m])
	if worst > 2.0: _bad("lento: %.2f ms" % worst)
	for sz in [1, 2, 3, 5]:
		for d: Dictionary in Sim.all():
			var c := _cast(sz)
			_valid(d, c, Sim.run(d, c, rng, 0.6, 100))
	var d := (by.equipe[0] as Dictionary).duplicate()
	d["times"] = [[100, 101, 102], [103, 104, 105]]
	var r := Sim.run(d, _cast(6), rng)
	if r.times.size() != 2 or not (r.times[0].ids.has(100) != r.times[1].ids.has(100)) or not r.ordem.slice(0, 3).all(func(x: int) -> bool: return x in r.times[0].ids): _bad("times fixos")


func _valid(d: Dictionary, c: Array, r: Dictionary) -> void:
	if r.ordem.size() != c.size() or r.placar.size() != c.size(): _bad(d.id + ": ordem incompleta")
	var last := 1.0
	for id: int in r.ordem:
		if r.placar[id] > last + 0.0001 or r.placar[id] < 0.0: _bad(d.id + ": placar fora de ordem")
		last = r.placar[id]
	if r.momentos.is_empty(): _bad(d.id + ": sem momentos")
	var t := -1.0
	for m: Dictionary in r.momentos:
		var s := str(m.txt)
		if s.length() < 8 or s.contains("{") or s.contains("}") or s.contains("null"): _bad("%s: texto '%s'" % [d.id, s])
		if m.t < 0.0 or m.t > float(d.duracao_min) + 0.1 or m.t < t - 0.001: _bad("%s: tempo %s" % [d.id, m.t])
		t = m.t
		if not c.any(func(p: P) -> bool: return p.id == m.id): _bad(d.id + ": id do momento")


func _minis(so: String) -> void:
	print("minigame      perícia 0,10  0,50  0,90 | médio fácil/difícil | médio sem/com bônus")
	for id: String in Mini.ids():
		if so != "" and so != id: continue
		var d := {"nome": id, "minigame": id}
		var a := _avg(d, 0.5, 0.5, 0.1)
		var b := _avg(d, 0.5, 0.5, 0.5)
		var c := _avg(d, 0.5, 0.5, 0.9)
		var e := _avg(d, 0.2, 0.5, 0.5)
		var f := _avg(d, 0.8, 0.5, 0.5)
		var g := _avg(d, 0.5, 0.0, 0.5)
		var i := _avg(d, 0.5, 1.0, 0.5)
		print("%-12s  %.2f  %.2f  %.2f | %.2f / %.2f | %.2f / %.2f" % [id, a, b, c, e, f, g, i])
		if b < 0.48 or b > 0.67: _bad("%s: médio %.2f" % [id, b])
		if c < (b if id == "caixas" else 0.83): _bad("%s: ótimo %.2f" % [id, c])
		if id != "caixas" and a > b - 0.08: _bad("%s: fraco %.2f" % [id, a])
		if i < g - 0.02: _bad("%s: bônus atrapalha %.2f %.2f" % [id, g, i])


## Média do desempenho bruto por perícia, para ajustar as curvas: --parte=bruto
func _raws(so: String) -> void:
	for id: String in Mini.ids():
		if so != "" and so != id: continue
		var line := "%-12s" % id
		for p in [0.1, 0.3, 0.5, 0.7, 0.9]:
			var m := Mini.new()
			var v := []
			for k in 24:
				m.auto_run({"minigame": id}, 0.5, 0.5, p, 1000 + k)
				v.append(m.game.raw())
			v.sort()
			line += "  %.1f: %.2f [%.2f %.2f]" % [p, v[12], v[4], v[19]]
			m.free()
		print(line)


func _avg(d: Dictionary, dif: float, bonus: float, p: float) -> float:
	var m := Mini.new()
	var s := 0.0
	var n := 24
	for k in n:
		s += m.auto_run(d, dif, bonus, p, 1000 + k)
	m.free()
	return s / n
