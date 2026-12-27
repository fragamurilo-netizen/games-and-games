extends RefCounted
## Simulação das provas (sem tela). Cada pessoa recebe um desempenho 0..1 (habilidades + traços + emoções + dia bom
## ou ruim), e a prova corre no tempo a partir dele: desistências, erros por rodada, etapas somadas, times.
##   run(def, pessoas, rng, nota_do_jogador, id_do_jogador) ->
##     {ordem:[ids], placar:{id:0..1}, momentos:[{t,id,txt}], times:[{nome, ids, pontos}], vencedor:id}
## A nota do minigame (0..1) entra na mesma escala: 0,55 é mediano, acima de 0,85 costuma ganhar.
## Sem id_do_jogador, vale def.player_id; senão, a primeira pessoa com `player`/`jogador` verdadeiro; senão, a primeira.

const F_TXT := "res://data/reality/provas_momentos.json"
const F_DEF := "res://data/reality/provas.json"
const SPREAD := 1.15      # quanto a habilidade separa as pessoas
const LUCK := 0.105       # desvio do "dia" de cada um
const FATIGUE := 0.12

static var _txt := {}
static var _defs: Array = []


static func all() -> Array:
	if _defs.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(F_DEF))
		if d is Array:
			_defs = d
	return _defs


static func by_id(id: String) -> Dictionary:
	for d: Dictionary in all():
		if d.id == id:
			return d
	return {}


static func for_use(uso: String) -> Array:
	return all().filter(func(d: Dictionary) -> bool: return uso in d.uso)


## Aptidão 0..1 da pessoa para a prova, sem sorte (também serve para a interface e para a IA avaliar chances).
static func aptitude(def: Dictionary, p: Object) -> float:
	var s := 0.0
	var w := 0.0
	var skills: Dictionary = p.skills
	var traits: Dictionary = p.traits
	var pesos: Dictionary = def.get("pesos", {})
	for k: String in pesos:
		s += float(skills.get(k, 0.5)) * float(pesos[k])
		w += float(pesos[k])
	var tr: Dictionary = def.get("traits", {})
	for k: String in tr:
		var c := float(tr[k])
		var v := float(traits.get(k, 0.5))
		s += (v if c > 0.0 else 1.0 - v) * absf(c)
		w += absf(c)
	var a := s / w if w > 0.0 else 0.5
	var emo: Dictionary = def.get("emo", {})
	for k: String in emo:
		a += float(emo[k]) * float(p.emo_v(k))
	if def.get("tipo", "") != "sorte":
		a -= FATIGUE * maxf(0.0, float(p.emo_v("exaustao")) - 0.3)
	return clampf(a, 0.0, 1.0)


static func run(def: Dictionary, entrants: Array, rng: RandomNumberGenerator, player_score := -1.0, player_id := -1) -> Dictionary:
	var out := {"ordem": [], "placar": {}, "momentos": [], "times": [], "vencedor": -1}
	if entrants.is_empty():
		return out
	if _txt.is_empty():
		_txt = JSON.parse_string(FileAccess.get_file_as_string(F_TXT))
	var c := Ctx.new()
	c.def = def
	c.rng = rng
	c.out = out
	c.ps = entrants
	c.tipo = str(def.get("tipo", "habilidade"))
	c.dur = maxf(1.0, float(def.get("duracao_min", 30)))
	c.txt = _txt
	var luck := c.tipo == "sorte"
	var mean := 0.0
	var apt := PackedFloat32Array()
	for p: Object in entrants:
		var a := aptitude(def, p)
		apt.append(a)
		mean += a
	mean /= entrants.size()
	# Mantém metade do nível absoluto do elenco: um grupo forte dá trabalho ao jogador.
	var center := 0.5 + (mean - 0.5) * 0.5
	for i in entrants.size():
		var v := center + (apt[i] - mean) * (0.35 if luck else SPREAD) + rng.randfn(0.0, 0.17 if luck else LUCK)
		c.perf.append(clampf(v, 0.02, 0.98))
	if player_score >= 0.0:
		var at := -1
		var pid := player_id if player_id >= 0 else int(def.get("player_id", -1))
		for i in entrants.size():
			var p: Object = entrants[i]
			if pid >= 0 and p.id == pid or pid < 0 and (p.get("player") == true or p.get("jogador") == true):
				at = i
				break
		if at < 0 and pid < 0:
			at = 0
		if at >= 0:
			c.perf[at] = clampf(player_score + rng.randfn(0.0, 0.05), 0.0, 1.0)
			c.me = at
	if entrants.size() == 1:
		out.ordem = [entrants[0].id]
		out.placar[entrants[0].id] = snappedf(c.perf[0], 0.001)
		out.vencedor = entrants[0].id
		out.momentos.append({"t": 0.0, "id": entrants[0].id, "txt": c.fmt(c.pick(_txt.abre["habilidade"]), 0)})
		return out
	match c.tipo:
		"resistencia": c.endure()
		"memoria": c.rounds(false)
		"sorte": c.rounds(true)
		"equipe", "dupla": c.teams()
		_: c.stages()
	out.vencedor = out.ordem[0]
	return out


## Estado de uma prova em andamento.
class Ctx extends RefCounted:
	var def := {}
	var rng: RandomNumberGenerator
	var out := {}
	var ps: Array = []
	var perf := PackedFloat32Array()
	var tipo := ""
	var dur := 30.0
	var txt := {}
	var me := -1
	var used := {}

	func pick(list: Array) -> String:
		var at := rng.randi() % list.size()
		var s := str(list[at])
		for k in list.size():     # prefere frase ainda não usada nesta prova
			s = str(list[(at + k) % list.size()])
			if not used.has(s):
				break
		used[s] = true
		return s

	func fmt(s: String, a: int, b := -1, ex := {}) -> String:
		var pa: Object = ps[a]
		var f: bool = str(pa.sexo) == "f"
		s = s.replace("{a}", str(pa.apelido)).replace("{x}", "a" if f else "o").replace("{ele}", "ela" if f else "ele")
		if b >= 0:
			s = s.replace("{b}", str(ps[b].apelido))
		for k: String in ex:
			s = s.replace("{" + k + "}", str(ex[k]))
		return s

	func say(t: float, list: Array, a: int, b := -1, ex := {}) -> void:
		out.momentos.append({"t": snappedf(t if tipo == "resistencia" else minf(t, dur), 0.1), "id": ps[a].id, "txt": fmt(pick(list), a, b, ex)})

	func scene(k: String) -> Array:
		return def.get("cena", {}).get(k, [])

	func sorted_by(v: PackedFloat32Array) -> Array:
		var idx := range(v.size())
		idx.sort_custom(func(x: int, y: int) -> bool: return v[x] > v[y] if v[x] != v[y] else x < y)
		return idx

	## Grava ordem e placar decrescentes. `best` é o placar do primeiro.
	func close(idx: Array, val: PackedFloat32Array) -> void:
		var last := 2.0
		for i: int in idx:
			var s := minf(snappedf(clampf(val[i], 0.0, 1.0), 0.001), last)
			last = s
			out.ordem.append(ps[i].id)
			out.placar[ps[i].id] = s

	## Causa mais provável da desistência: o ponto mais fraco da pessoa entre os que pesam na prova.
	func cause(i: int) -> String:
		var p: Object = ps[i]
		if float(p.emo_v("exaustao")) > 0.62 and rng.randf() < 0.6:
			return "exaustao"
		var w: Dictionary = def.get("pesos", {})
		var best := "resistencia"
		var low := 9.0
		for k: String in ["forca", "equilibrio", "resistencia"]:
			if w.has(k):
				var v := float(p.skills.get(k, 0.5)) - 0.12 * float(w[k]) + rng.randf() * 0.15
				if v < low:
					low = v
					best = k
		var head := (float(p.traits.get("res_pressao", 0.5)) + float(p.traits.get("tol_frustracao", 0.5))) * 0.5 + rng.randf() * 0.15
		return "cabeca" if head < low else best

	func hours(t: float) -> String:
		var h := int(t) / 60
		var m := int(t) % 60
		if h == 0:
			return "%d minutos" % maxi(2, m)
		var s := "%d hora%s" % [h, "s" if h > 1 else ""]
		return s if m < 5 else s + " e %d minutos" % m

	func leave_line(t: float, i: int, why: String) -> void:
		var own := scene("sai").filter(func(s: String) -> bool: return not used.has(s))
		say(t, own if own.size() and rng.randf() < 0.6 else txt.sai[why], i)

	# --- resistência: energia que se gasta cada vez mais depressa; um a um vão saindo ---
	func endure() -> void:
		var n := ps.size()
		var en := PackedFloat32Array()
		var held := PackedFloat32Array()
		held.resize(n)
		var alive: Array[int] = []
		for i in n:
			en.append(0.12 + perf[i])
			alive.append(i)
		say(0.0, txt.abre.resistencia, rng.randi() % n)
		var step := dur / 48.0
		var t := 0.0
		var warned := {}
		var gone: Array[int] = []
		var said_n := {}
		var cheer := 2
		while alive.size() > 1:
			t += step
			var k := 0.0125 * (0.55 + 1.1 * t / dur)
			var out_now: Array[int] = []
			for i in alive:
				en[i] -= k * (1.0 if i == me else rng.randf_range(0.55, 1.45))
				if en[i] <= 0.0:
					out_now.append(i)
			if out_now.is_empty():
				if alive.size() > 2 and rng.randf() < 0.22:
					var i: int = alive[rng.randi() % alive.size()]
					if en[i] < 0.24 and not warned.has(i):
						warned[i] = true
						say(t, txt.cansa[cause(i)], i)
					elif cheer > 0 and en[i] > 0.4:
						cheer -= 1
						say(t, scene("boa") if scene("boa").size() else txt.cansa.resistencia, i)
				continue
			# alguém sempre vence: o que tinha mais fôlego fica
			out_now.sort_custom(func(x: int, y: int) -> bool: return en[x] < en[y])
			if out_now.size() == alive.size():
				out_now.pop_back()
			for i in out_now:
				alive.erase(i)
				gone.push_front(i)
				held[i] = t
			if alive.size() == 1:
				break
			if out_now.size() >= 2:
				say(t, txt.sai_junto, out_now[0], out_now[1])
			else:
				leave_line(t, out_now[0], cause(out_now[0]))
			if alive.size() == 2:
				say(t + step * 0.4, txt.duelo, alive[0], alive[1])
				if rng.randf() < 0.5:
					say(t + step * 0.8, txt.acordo, alive[1], alive[0])
			elif alive.size() in [3, 5, 10] and not said_n.has(alive.size()):
				said_n[alive.size()] = true
				say(t + step * 0.3, txt.restam, alive[rng.randi() % alive.size()], -1, {"n": alive.size()})
		var win := alive[0]
		gone.push_front(win)
		# o tempo real pode passar da previsão: normaliza os momentos pela duração vivida
		var total := maxf(t, 1.0)
		for i in n:
			held[i] = held[i] / total * 0.97
		held[win] = 1.0
		var scale := minf(1.0, dur / total)
		for m: Dictionary in out.momentos:
			m.t = snappedf(m.t * scale, 0.1)
		close(gone, held)
		say(minf(total, dur), txt.vence.resistencia, win, gone[1], {"h": hours(minf(total, dur))})

	# --- memória e sorte: rodadas, duas vidas (memória) ou uma (sorte) ---
	func rounds(luck: bool) -> void:
		var n := ps.size()
		var life := PackedInt32Array()
		var val := PackedFloat32Array()
		val.resize(n)
		var alive: Array[int] = []
		for i in n:
			life.append(1 if luck else 2)
			alive.append(i)
		say(0.0, txt.abre[tipo], rng.randi() % n)
		var gone: Array[int] = []
		var r := 0
		var said_boa := 2
		var rt := dur / (7.0 if luck else 9.0)
		var t := 0.0
		while alive.size() > 1 and r < 40:
			r += 1
			t = dur * (1.0 - exp(-r / 5.0))
			var hard := 0.24 + 0.062 * r
			var lost: Array[int] = []
			for i in alive:
				var margin := perf[i] - hard + rng.randfn(0.0, 0.07 if i != me else 0.03)
				var fail := rng.randf() < clampf(0.34 - (perf[i] - 0.5) * 0.55, 0.04, 0.9) if luck else margin < 0.0
				if fail:
					life[i] -= 1
					val[i] = r + perf[i]
					if life[i] <= 0:
						lost.append(i)
					elif rng.randf() < 0.35 and out.momentos.size() < 16:
						say(t, txt.erro, i)
				else:
					val[i] = r + 1.0 + perf[i]
			lost.sort_custom(func(x: int, y: int) -> bool: return val[x] < val[y])
			if lost.size() == alive.size():
				# todos erraram: na sorte, o melhor palpite passa; na memória, vale quem estava melhor
				lost.pop_back()
			for i in lost:
				alive.erase(i)
				gone.push_front(i)
			if alive.size() > 1:
				if lost.size() >= 3 and rng.randf() < 0.5 or lost.size() >= 2:
					say(t + rt * 0.2, txt.sai_junto, lost[0], lost[1])
				elif lost.size() == 1:
					leave_line(t + rt * 0.2, lost[0], "sorte" if luck else "erro")
				if alive.size() == 2 and lost.size():
					say(t + rt * 0.5, txt.duelo, alive[0], alive[1])
				elif said_boa > 0 and rng.randf() < 0.5:
					said_boa -= 1
					var i := alive[rng.randi() % alive.size()]
					say(t + rt * 0.4, scene("boa") if scene("boa").size() else txt.sorte_boa, i)
		alive.sort_custom(func(x: int, y: int) -> bool: return val[x] > val[y])
		for k in range(alive.size() - 1, -1, -1):
			gone.push_front(alive[k])
		var top := val[gone[0]]
		for i in n:
			val[i] = val[i] / maxf(top, 1.0)
		out.momentos.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.t < y.t)
		close(gone, val)
		say(dur, txt.vence[tipo], gone[0], gone[1])

	# --- habilidade e raciocínio: cinco etapas somadas, com trocas de liderança ---
	func stages() -> void:
		var n := ps.size()
		var sum := PackedFloat32Array()
		sum.resize(n)
		var lead := -1
		say(0.0, txt.abre.get(tipo, txt.abre.habilidade), rng.randi() % n)
		var count := clampi(int(def.get("etapas", 5)), 3, 9)
		var final_weight := float(def.get("final_valor", 1.0))
		for e in count:
			var t := dur * (e + 0.8) / count
			var worst := -1
			var wv := 9.0
			var bestv := -9.0
			var star := -1
			for i in n:
				var g := clampf(perf[i] + rng.randfn(0.0, 0.10 if i != me else 0.03), 0.0, 1.0)
				sum[i] += g * (final_weight if e == count - 1 else 1.0)
				if g < wv:
					wv = g
					worst = i
				if g > bestv:
					bestv = g
					star = i
			var idx := sorted_by(sum)
			if e < count - 1:
				if idx[0] != lead:
					say(t, txt.lidera, idx[0])
				elif rng.randf() < 0.5:
					say(t, txt.segue, idx[0])
				elif sum[idx[0]] - sum[idx[1]] < 0.12:
					say(t, txt.encosta, idx[0], idx[1])
				if rng.randf() < 0.55:
					say(t - dur * 0.06, scene("sai") if scene("sai").size() and rng.randf() < 0.75 else txt.tropeco, worst)
				elif scene("boa").size():
					say(t - dur * 0.06, scene("boa"), star)
			lead = idx[0]
		for i in n:
			sum[i] /= count - 1 + final_weight
		out.momentos.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.t < y.t)
		var idx := sorted_by(sum)
		close(idx, sum)
		say(dur, txt.vence.get(tipo, txt.vence.habilidade), idx[0], idx[1])

	# --- equipe e dupla ---
	func teams() -> void:
		var n := ps.size()
		var groups: Array = []
		if def.get("times", []) is Array and (def.get("times", []) as Array).size() > 1:
			for ids: Array in def.times:
				var g: Array[int] = []
				for i in n:
					if ps[i].id in ids:
						g.append(i)
				if g.size():
					groups.append(g)
			for i in n:     # quem ficou sem time entra no menor
				if not groups.any(func(g: Array) -> bool: return i in g):
					groups.sort_custom(func(x: Array, y: Array) -> bool: return x.size() < y.size())
					groups[0].append(i)
		else:
			var idx := range(n)
			for i in range(n - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var a: int = idx[i]
				idx[i] = idx[j]
				idx[j] = a
			var k := 2 if tipo == "equipe" else maxi(1, n / 2)
			if n < 4 and tipo == "equipe":
				k = n
			for i in k:
				groups.append([] as Array[int])
			for i in n:
				groups[i % k].append(idx[i])
		var ng := groups.size()
		var names: Array = []
		var pool: Array = (txt.times as Array).duplicate()
		var pts := PackedFloat32Array()
		pts.resize(ng)
		var base := PackedFloat32Array()
		var cap: Array[int] = []
		var weak: Array[int] = []
		for g: Array in groups:
			var s := 0.0
			var best: int = g[0]
			var low: int = g[0]
			var glue := 0.0
			for i: int in g:
				s += perf[i]
				glue += float(ps[i].traits.get("trabalho_grupo", 0.5))
				var lead := float(ps[i].traits.get("lideranca", 0.5)) * 0.5 + perf[i]
				if lead > float(ps[best].traits.get("lideranca", 0.5)) * 0.5 + perf[best]:
					best = i
				if perf[i] < perf[low]:
					low = i
			s /= g.size()
			# a média de um time varia menos que uma pessoa: amplia a diferença e soma o entrosamento
			base.append(clampf(0.5 + (s - 0.5) * sqrt(minf(g.size(), 6.0)) * 0.8 + (glue / g.size() - 0.5) * 0.18 + rng.randfn(0.0, 0.06), 0.02, 0.98))
			cap.append(best)
			weak.append(low)
			if tipo == "equipe":
				var j := rng.randi() % maxi(1, pool.size())
				names.append(pool.pop_at(j) if pool.size() else "Time %d" % (names.size() + 1))
			elif g.size() == 1:
				names.append(str(ps[g[0]].apelido))
			else:
				names.append(" e ".join(g.map(func(i: int) -> String: return str(ps[i].apelido))))
		var mate := func(g: int, i: int) -> int:
			for j: int in groups[g]:
				if j != i:
					return j
			return i
		var pair := tipo == "dupla"
		var g0 := rng.randi() % ng
		var solo := func(g: int) -> bool: return groups[g].size() < 2
		if pair and solo.call(g0):
			for g in ng:
				if not solo.call(g):
					g0 = g
		if ng > 1 and not (pair and solo.call(g0)):
			say(0.0, txt.abre[tipo], cap[g0], mate.call(g0, cap[g0]), {"t1": names[g0], "t2": names[(g0 + 1) % ng]})
		else:
			say(0.0, txt.abre.habilidade, cap[g0])
		var lead := -1
		const E := 5
		for e in E:
			var t := dur * (e + 0.8) / E
			var low := 0
			var lowv := 9.0
			for g in ng:
				var v := clampf(base[g] + rng.randfn(0.0, 0.10), 0.0, 1.0)
				pts[g] += v / E
				if v < lowv:
					lowv = v
					low = g
			var ord := sorted_by(pts)
			var top: int = ord[0]
			if e < E - 1:
				if top != lead and not (pair and solo.call(top)):
					var kind := "lidera" if lead < 0 else "vira"
					say(t, txt[("dupla_" if pair else "time_") + kind], cap[top], mate.call(top, cap[top]), {"t1": names[top]})
				if not solo.call(low) and rng.randf() < 0.5:
					var a := weak[low]
					var list: Array = scene("sai") if rng.randf() < 0.6 else txt["dupla_racha" if pair else "time_racha"]
					say(t - dur * 0.05, list, a, mate.call(low, a), {"t1": names[low]})
				elif not solo.call(top) and rng.randf() < 0.6:
					say(t - dur * 0.05, scene("boa"), cap[top], mate.call(top, cap[top]))
			lead = top
		var order := sorted_by(pts)
		out.momentos.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.t < y.t)
		var val := PackedFloat32Array()
		val.resize(n)
		var flat: Array = []
		var ceiling := 1.0
		for g: int in order:
			var members: Array = groups[g].duplicate()
			members.sort_custom(func(x: int, y: int) -> bool: return perf[x] > perf[y])
			var ids := []
			for i: int in members:
				# nota do time com um toque da contribuição individual, sem passar o time da frente
				val[i] = minf(ceiling, clampf(pts[g] + (perf[i] - 0.5) * 0.05, 0.0, 1.0))
				flat.append(i)
				ids.append(ps[i].id)
			ceiling = val[members[-1]]
			out.times.append({"nome": names[g], "ids": ids, "pontos": snappedf(pts[g], 0.001)})
		close(flat, val)
		var w: int = order[0]
		if pair and solo.call(w):
			say(dur, txt.vence.habilidade, cap[w], flat[-1])
		else:
			say(dur, txt.vence[tipo], cap[w], mate.call(w, cap[w]), {"t1": names[w]})
