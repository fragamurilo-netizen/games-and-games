extends Node
## Confere os atributos por modalidade: toda prova tem a sua, a média bate com a força, os jeitos diferem e o dia pesa.
## --ev=ID mostra três atletas da prova.
func _ready() -> void:
	var bad := 0
	var n := 0
	var so := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--ev="):
			so = s.substr(5)
	var estilos := {}
	var machucados := 0
	var dif := 0.0
	for ev: Dictionary in DB.sports:
		var mod := Atributos.modalidade(ev)
		if mod == "" or Atributos.pesos(mod).is_empty():
			bad += 1
			print("SEM ATRIBUTOS ", ev["id"])
			continue
		for sd in 2:
			for p: Dictionary in Roster.make(ev, "BRA", sd + 1):
				n += 1
				var w := Atributos.pesos(mod)
				var a := 0.0
				var t := 0.0
				for k: String in w:
					a += float(p["atr"][k]) * float(w[k])
					t += float(w[k])
				if absf(a / maxf(t, 0.01) - float(p["forca_base"])) > 0.035:
					bad += 1
					print("MÉDIA FORA %s %.3f x %.3f" % [ev["id"], a / t, p["forca_base"]])
				estilos[p["estilo"]] = int(estilos.get(p["estilo"], 0)) + 1
				machucados += int(float(p["cond"]["lesao"]) > 0.0)
				dif += absf(float(p["forca"]) - float(p["forca_base"]))
				if ev["id"] == so and sd == 0:
					print("%s %s, %s, força %.2f (dia %+.3f) %s" % [Person.full(p), p["pais"], Atributos.estilo_nome(p), p["forca"], Atributos.ajuste(p), Atributos.recado(p)])
					for l: Array in Atributos.lista(p):
						print("   %-28s %-8s %.2f" % [l[1], Atributos.GRUPOS[l[2]], l[3]])
	print("jeitos ", estilos)
	print("%d atletas, %d com lesão, dia muda a força em %.3f na média, %d falhas" % [n, machucados, dif / n, bad])
	get_tree().quit(1 if bad > 0 else 0)
