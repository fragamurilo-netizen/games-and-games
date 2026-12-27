extends Node
## O passado das provas e a biografia de cada atleta: pódios sem repetir ninguém, idades possíveis, anos do calendário real,
## a mesma ficha a cada leitura e texto sem lacuna. bash tools/run.sh historico_test [--ver=100m,JAM,3]
var bad := 0


func check(ok: bool, txt: String) -> void:
	if not ok:
		bad += 1
		if bad < 25:
			print("FALHOU ", txt)


func _ready() -> void:
	Save.dry = true
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--ver="):
			_ver(s.trim_prefix("--ver=").split(","))
	seed(41)
	var antes := randi()
	seed(41)
	var t0 := Time.get_ticks_msec()
	var fichas := 0
	var textos := {}
	var medalhas := 0
	for ev: Dictionary in DB.sports:
		var id := str(ev["id"])
		var sd := 5
		for tipo: String in ["J", "M"]:
			for e: Dictionary in Historico.podios(ev, sd, tipo):
				var v := {}
				for q: Dictionary in e["podio"]:
					v["%s|%s" % [q["cod"], q["nome"]]] = true
				check(v.size() == 3, "%s %s pódio repete nome" % [id, e["nome"]])
				check(int(e["ano"]) < Historico.ANO, id + " edição no futuro")
		var podio := {}
		for cod: String in ["BRA", "USA", "JPN", "KEN", "TUV", "NOR"]:
			for k in (1 if ev.get("time", false) else 2):
				var p := Roster.person(ev, cod, sd, k)
				var f := Historico.de(p, ev)
				check(f == Historico.de(p, ev), id + " ficha muda")
				var nasc: int = Historico.ANO - int(p["spec"]["idade"])
				for e: Dictionary in f["jogos"] + f["mundiais"]:
					check(int(e["ano"]) - nasc >= 14, "%s %s disputou %s com %d anos" % [id, Person.full(p), e["nome"], int(e["ano"]) - nasc])
				for e: Dictionary in f["jogos"]:
					if e["pos"] <= 3:
						medalhas += 1
						var chave := "%s|%d|%d" % [id, e["ano"], e["pos"]]
						check(not podio.has(chave) or podio[chave] == cod, chave + " tem dois donos")
						podio[chave] = cod
				var tx := str(f["texto"])
				check(tx.length() > 80 and "%" not in tx.replace(" %", "") and "  " not in tx and "null" not in tx, id + " texto: " + tx)
				check(not Historico.manchete(p, ev).is_empty(), id + " manchete")
				check((f["linha"] as Array).size() >= 3, id + " linha do tempo curta")
				var ano := 0
				for l: Array in f["linha"]:
					check(int(l[0]) >= ano and int(l[0]) >= nasc, id + " linha fora de ordem")
					ano = int(l[0])
				textos[tx] = true
				fichas += 1
	check(randi() == antes, "a ficha gastou o sorteio global")
	check(textos.size() > fichas * 0.97, "biografias repetidas: %d de %d" % [textos.size(), fichas])
	check(DB.sports.all(func(e: Dictionary) -> bool: return Historico.continente("JAM") == "AM"), "continente")
	print("%d fichas, %d textos, %d medalhas em Jogos, %d ms, %d falhas" % [fichas, textos.size(), medalhas, Time.get_ticks_msec() - t0, bad])
	get_tree().quit(int(bad > 0))


func _ver(a: PackedStringArray) -> void:
	var ev := Roster.event(a[0])
	var sd := int(a[2]) if a.size() > 2 else 1
	for tipo: String in ["J", "M"]:
		for e: Dictionary in Historico.podios(ev, sd, tipo):
			print(e["nome"], ": ", ", ".join((e["podio"] as Array).map(func(q: Dictionary) -> String: return "%s (%s)" % [q["nome"], q["cod"]])))
	for k in 2:
		var p := Roster.person(ev, a[1], sd, k)
		print("\n", Person.full(p), " ", p["spec"]["idade"], " anos, força ", snappedf(p["forca"], 0.01), " · ", Historico.manchete(p, ev))
		var f := Historico.de(p, ev)
		print(f["texto"], "\nranking ", f["ranking"])
		for l: Array in f["linha"]:
			print("  ", l)
