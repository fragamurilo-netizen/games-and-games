extends SceneTree
## Godot --headless --script res://tools/mma_evidence_test.gd -- --espelho
const Evidence := preload("res://scripts/generation/mma_evidence.gd")
var failures := 0


func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		if failures < 15:
			printerr("FALHA · ",why)


func _fixtures() -> void:
	var rows := []
	for i in 6:
		rows.append(["202%d-01-01" % i, "V", "Rival", "FIN", "finalização (guilhotina)", 1, "1:14", "Evento", 0, "x"])
	rows.append(rows[0])
	rows.append(["2027-01-10", "V", "Outro", "TKO", "nocaute", 1, "1:00", "Evento", 0, "y"])
	var sample := Evidence.count(rows, 2)
	check(sample.n == 6 and sample.fin == 6 and sample.rematches == 5, "data, duplicata e reencontros")
	var f := Fighter.new()
	f.base = "boxe"
	f.record.w = 6
	for key: String in Fighter.ATTRS:
		f.attrs[key] = 60.0
	var record := f.record.duplicate()
	Evidence._apply(f, {}, sample, {})
	check(f.base2 == "nogi" and f.sig == "guilhotina", "técnica repetida e segunda arte")
	check(f.a("finalizacao") > 60 and f.a("finalizacao") <= 64 and f.record == record, "ajuste limitado sem novo cartel")
	check(not Evidence.description(f.vida.amostra_mma).is_empty(), "descrição da técnica")
	f.base2 = ""
	f.sig = "jab"
	f.attrs.finalizacao = 51.0
	Evidence._apply(f, {"atributos":{"finalizacao":51.0}, "estilo2":"", "golpes":["jab"]}, sample, {})
	check(f.sig == "jab" and f.base2 == "" and f.a("finalizacao") == 51.0, "editor tem prioridade")
	var bare := Fighter.new()
	bare.record.w = 12
	bare.record.ko_w = 10
	bare.attrs = {"potencia": 55.0}
	Evidence._apply(bare, {"cartel":"12-0"}, Evidence.count([], 0), {})
	check(bare.a("potencia") == 55.0 and bare.sig == "" and bare.base2 == "", "métodos estimados não viram prova")
	var ambiguous := Evidence.count([["2020-01-01","V","X","TKO","lesão",1,"1:30","Noite",0,""]],2)
	check(ambiguous.r1 == 0 and ambiguous.power == 0, "interrupção por lesão")
	var saved := Fighter.from_dict(f.to_dict())
	check(saved.vida.amostra_mma == f.vida.amostra_mma and saved.sig == f.sig, "save")
	var alternative := Fighter.new()
	alternative.record.w = 21
	var scoped := Evidence._weights(alternative,{},Evidence.count([],0),{"escopo":"ONE","vitorias":[1,2,5],"cartel":[8,3,0]})
	check(scoped.finalizacao > 2.0 and alternative.record.w == 21, "ONE usa o denominador da organização")


func _stats(w: GameWorld) -> Dictionary:
	var groups := {}
	var stats := {}
	var attrs := {}
	var counts := {"elenco":0,"historicos":0,"lutas":0,"assinaturas":0,"duplas":0,"arquivo":0,"descricoes":0,"sem_historico":0}
	var sources := {}
	for f: Fighter in w.fighters.values():
		var official := RealWorld.is_real_fighter(f)
		if not official and not f.vida.has("amostra_mma"):
			continue
		var x: Dictionary = f.vida.get("amostra_mma", {})
		check(not x.is_empty(), "perfil sem leitura %s" % f.id)
		if x.is_empty():
			continue
		var source := int(x.src)
		sources[source] = int(sources.get(source, 0)) + 1
		var org := String(f.vida.get("liga_real", ""))
		if not official:
			org = "arquivo"
			counts.arquivo += 1
		else:
			counts.elenco += 1
			if org.is_empty():
				org = "promessas" if f.vida.has("promessa") else ("pfl" if f.league.get("o","") == "vfl" else "ufc")
		var group := org + "/" + f.sex
		if not groups.has(group):
			groups[group] = [0,0,0,0]
		var row: Array = groups[group]
		row[0] += 1
		row[1] += int(x.n > 0)
		row[2] += int(x.n)
		row[3] += int(x.has("key"))
		counts.historicos += int(x.n > 0)
		counts.sem_historico += int(x.n == 0)
		counts.lutas += int(x.n)
		counts.assinaturas += int(x.has("key"))
		counts.duplas += int(x.has("secondary"))
		var desc := Evidence.description(x)
		var journey := Evidence.journey(x)
		counts.descricoes += int(not desc.is_empty())
		check(x.n < 2 or not journey.is_empty(), "histórico sem linha")
		check(f.base2.is_empty() or f.base != f.base2, "escola duplicada")
		for key: String in Fighter.ATTRS:
			check(f.a(key) >= 1.0 and f.a(key) <= 100.0, "nota inválida")
		var profile := []
		for key: String in Fighter.ATTRS:
			profile.append(roundi(f.a(key)))
		check(not attrs.has(profile), "atributos iguais %d" % f.id)
		attrs[profile] = true
		if x.n > 0:
			check(int(x.get("w",0)) + int(x.get("l",0)) + int(x.get("d",0)) + int(x.get("nc",0)) == x.n, "soma da amostra")
		var saved := Fighter.from_dict(f.to_dict())
		check(saved.vida.get("amostra_mma", {}) == x, "dados no save")
		stats[f.id] = hash([f.base, f.base2, f.sig, f.attrs, f.record, x, desc, journey])
	check(counts.elenco >= 2100 and counts.arquivo >= 180 and counts.historicos >= 1550, "cobertura")
	print("Perfis ", counts, " · canais ", sources, " · combinações ", attrs.size())
	var keys := groups.keys()
	keys.sort()
	for key: String in keys:
		print("  ", key, " · atletas/históricos/lutas/técnicas ", groups[key])
	return stats


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_fixtures()
	var menu := load("res://scripts/ui/screens/new_career_screen.gd")
	var spec := {"real":true, "top":true, "role":"presidente", "funds":1, "seed":2027}
	var w: GameWorld = menu._make_world(spec)
	var before := w.rng.state
	var stats := _stats(w)
	check(w.rng.state == before, "consulta sem consumir sorteios")
	if "--espelho" in OS.get_cmdline_user_args():
		spec.real = false
		var mirror: GameWorld = menu._make_world(spec)
		var twins := _stats(mirror)
		check(stats == twins, "mesmas notas, métodos, atributos e histórico no espelho")
		check(mirror.rng.state == before, "estado do gerador equivalente")
		print("Paridade de ", twins.size(), " perfis ", twins == stats)
	print("MMA · falhas ", failures)
	quit(int(failures != 0))
