extends RefCounted
## Salvamentos, histórico de edições e a vida depois do programa.

const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const DIR := "user://vigiados/"


static func save(g: Node, name_: String) -> bool:
	var s: RefCounted = g.s
	if s == null:
		return false
	DirAccess.make_dir_recursive_absolute(DIR)
	if not s.save_file(DIR + name_ + ".sav"):
		return false
	var f := FileAccess.open(DIR + name_ + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"programa": g.programa, "dia": s.day(), "modo": g.mode, "restam": s.inside.size(), "quando": Time.get_datetime_string_from_system(false, true), "fim": s.finished}))
	return true


static func history(root := DIR) -> Array:
	var p := root + "historico.json"
	if not FileAccess.file_exists(p):
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v if v is Array else []


static func store(g: Node, root := DIR) -> void:
	var s: RefCounted = g.s
	DirAccess.make_dir_recursive_absolute(root + "edicoes")
	var file := "edicoes/%d-%d.sav" % [int(Time.get_unix_time_from_system() * 1000000), s.seed_v]
	if not s.save_file(root + file): file = ""
	var h := history(root)
	var fin: Array = s.out_order.filter(func(o: Dictionary) -> bool: return o["tipo"] == "final")
	var pct: Dictionary = s.results[-1]["pct"]
	h.push_front({"programa": g.programa, "partida": file, "pessoas": s.cast.map(func(p: RefCounted) -> String: return p.nome), "edicao": s.cfg.get("edicao", 1), "quando": Time.get_date_string_from_system(), "dias": s.day(), "modo": g.mode, "seed": s.seed_v,
		"campeao": CastGen.card(s.cast[s.champion]), "vice": s.cast[fin[-1]["id"]].nome if not fin.is_empty() else "",
		"finalistas": [s.cast[s.champion].apelido] + fin.map(func(o: Dictionary) -> String: return s.cast[o["id"]].apelido), "pct": pct.values().max(),
		"momentos": highlights(s),
		"stats": {"beijos": int(s.cast.reduce(func(x: int, p: RefCounted) -> int: return x + p.st["beijos"], 0) / 2.0), "conflitos": int(s.cast.reduce(func(x: int, p: RefCounted) -> int: return x + p.st["conflitos"], 0) / 2.0), "audiencia": s.audience.ratings.max()},
		"depois": afterlife(s).map(func(x: Dictionary) -> String: return x["txt"])})
	var f := FileAccess.open(root + "historico.json", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(h.slice(0, 60)))


static func highlights(s: RefCounted) -> Array:
	var pool := []
	var chosen := []
	for a: Dictionary in s.story.arcs:
		var idx: int = a.caps.size() - 1
		if a.fase == "fim" and idx > 0 and a.caps[idx].ev < 0: idx -= 1
		if idx < 0: continue
		var c: Dictionary = a.caps[idx]
		var score: float = minf(1.0, 0.12 * idx) + 0.42 * a.calor
		if a.tipo in ["palco", "companhia", "versao", "reparo", "retorno"]: score += 0.65
		pool.append({"dia": c.dia, "txt": c.txt, "nome": a.titulo, "tipo": a.tipo, "score": score})
	var kinds := {}
	var days := {}
	var used := {}
	while not pool.is_empty() and chosen.size() < 14:
		var highest := -INF
		var pick := -1
		for i in pool.size():
			var item: Dictionary = pool[i]
			if used.has(item.txt): continue
			var score: float = item.score - 0.73 * kinds.get(item.tipo, 0) - 0.64 * days.get(item.dia, 0)
			if score > highest:
				highest = score
				pick = i
		if pick < 0: break
		var c: Dictionary = pool.pop_at(pick)
		used[c.txt] = true
		kinds[c.tipo] = int(kinds.get(c.tipo, 0)) + 1
		days[c.dia] = int(days.get(c.dia, 0)) + 1
		chosen.append(c)
	chosen.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.dia < y.dia)
	return chosen.map(func(c: Dictionary) -> String:
		var caption: String = c.nome + "  ·  " + c.txt if c.txt.begins_with("“") else c.txt
		return "Dia %d. %s" % [c.dia, caption])


static func afterlife(s: RefCounted) -> Array:
	## O que acontece com cada um depois: nasce do que a pessoa viveu e de como o público a viu.
	var r := RandomNumberGenerator.new()
	r.seed = hash([s.seed_v, "depois"])
	var out: Array = []
	for p: RefCounted in s.cast:
		var pop: float = s.audience.popularity(p.id)
		var pol: float = s.audience.polarization(p.id)
		var a := "a" if p.sexo == "f" else "o"
		var seg: int = p.st["seguidores"]
		var t := ""
		if p.id == s.champion:
			var m := str(p.bio["motivo_id"])
			t = {"familia": "comprou a casa da mãe na primeira semana", "divida": "quitou a dívida e dormiu doze horas seguidas", "tratamento": "pagou o tratamento e chorou no hospital", "negocio": "abriu o próprio negócio com fila na porta"}.get(m, "ainda não gastou nada do prêmio e diz que está esperando a ficha cair")
		elif pop > 0.35 and p.t("carisma") > 0.5:
			t = r_pick(r, ["fechou três contratos de publicidade", "virou repórter de um programa de variedades", "lançou um podcast que vive entre os mais ouvidos", "assinou para apresentar um quadro na TV"])
		elif pop < -0.12:
			t = r_pick(r, ["passou um mês fora das redes", "gravou um vídeo pedindo desculpas", "voltou para o emprego antigo e pede para não falarem do programa"])
		elif pol > 0.25:
			t = r_pick(r, ["divide opiniões em toda entrevista que dá", "foi confirmad%s em outro reality" % a, "faz sucesso comentando a própria edição"])
		else:
			t = r_pick(r, ["voltou para a rotina de %s, agora com gente pedindo foto" % p.profissao, "abriu uma lojinha virtual", "está estudando de novo", "viaja o país fazendo presença em eventos"])
		out.append({"id": p.id, "txt": "%s %s. %s seguidores." % [p.apelido, t, num(seg)]})
	for p: RefCounted in s.cast:
		for o: int in p.kissed:
			if o > p.id:
				var x: float = (p.rel[o] as PackedFloat32Array)[Defs.ATRA] + (p.rel[o] as PackedFloat32Array)[Defs.AFIN]
				var y: float = (s.cast[o].rel[p.id] as PackedFloat32Array)[Defs.ATRA] + (s.cast[o].rel[p.id] as PackedFloat32Array)[Defs.AFIN]
				if minf(x, y) > 0.9:
					out.append({"id": p.id, "txt": "%s e %s continuam juntos seis meses depois." % [p.apelido, s.cast[o].apelido]})
				elif int(p.kissed[o]) > 2:
					out.append({"id": p.id, "txt": "O romance de %s e %s não resistiu ao mundo aqui fora." % [p.apelido, s.cast[o].apelido]})
			if o > p.id and (p.rel[o] as PackedFloat32Array)[Defs.RIVA] > 0.55:
				pass
	for i in s.cast.size():
		for j in range(i + 1, s.cast.size()):
			var a: PackedFloat32Array = s.cast[i].rel[j]
			var b: PackedFloat32Array = s.cast[j].rel[i]
			if minf(a[Defs.AFIN], b[Defs.AFIN]) > 0.8 and not s.cast[i].kissed.has(j) and out.size() < s.cast.size() + 8:
				out.append({"id": i, "txt": "%s e %s seguem amigos e se falam todo dia." % [s.cast[i].apelido, s.cast[j].apelido]})
			elif minf(a[Defs.RIVA], b[Defs.RIVA]) > 0.5 and out.size() < s.cast.size() + 12:
				out.append({"id": i, "txt": "%s e %s não dividiram o sofá no reencontro." % [s.cast[i].apelido, s.cast[j].apelido]})
	return out


static func r_pick(r: RandomNumberGenerator, a: Array) -> String:
	return a[r.randi() % a.size()]


static func num(n: int) -> String:
	if n >= 1000000:
		return ("%.1f mi" % (n / 1000000.0)).replace(".", ",")
	if n >= 1000:
		return "%d mil" % int(n / 1000.0)
	return str(n)
