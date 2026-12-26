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


static func history() -> Array:
	var p := DIR + "historico.json"
	if not FileAccess.file_exists(p):
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v if v is Array else []


static func store(g: Node) -> void:
	var s: RefCounted = g.s
	var h := history()
	var fin: Array = s.out_order.filter(func(o: Dictionary) -> bool: return o["tipo"] == "final")
	var pct: Dictionary = s.results[-1]["pct"]
	h.push_front({"programa": g.programa, "quando": Time.get_date_string_from_system(), "dias": s.day(), "modo": g.mode, "seed": s.seed_v,
		"campeao": CastGen.card(s.cast[s.champion]), "vice": s.cast[fin[-1]["id"]].nome if not fin.is_empty() else "",
		"finalistas": [s.cast[s.champion].apelido] + fin.map(func(o: Dictionary) -> String: return s.cast[o["id"]].apelido), "pct": pct.values().max(),
		"momentos": s.story.arcs.filter(func(a: Dictionary) -> bool: return a["caps"].size() > 0).slice(0, 14).map(func(a: Dictionary) -> String: return "Dia %d. %s" % [a["ini"], a["caps"][-1]["txt"]]),
		"stats": {"beijos": int(s.cast.reduce(func(x: int, p: RefCounted) -> int: return x + p.st["beijos"], 0) / 2.0), "conflitos": int(s.cast.reduce(func(x: int, p: RefCounted) -> int: return x + p.st["conflitos"], 0) / 2.0), "audiencia": s.audience.ratings.max()},
		"depois": afterlife(s).map(func(x: Dictionary) -> String: return x["txt"])})
	var f := FileAccess.open(DIR + "historico.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(h.slice(0, 60)))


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
