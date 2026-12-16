extends Node
## Prédios de serviço no mapa grande: escolhe pelo CivicPlan quais prédios são escola, posto,
## hospital, delegacia, quartel, hotel, mercado... e confere que
##  - toda cidade grande tem o básico (posto, hospital, UPA, bombeiros, delegacia, escola, mercado);
##  - os nomes não se repetem na mesma cidade;
##  - a escolha é sempre a mesma (duas rodadas iguais);
##  - uma amostra de cada uso vira interior de verdade com o spec do streamer (planta, nome, letreiro).
## Uso: godot --headless --path . -- --tool=civic_map_test [--v] [--amostra=2]

var fails: Array = []


func _ready() -> void:
	var verbose := "--v" in OS.get_cmdline_user_args()
	var amostra := 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--amostra="):
			amostra = int(a.substr(10))
	var cv := CostaVerde.new()
	if not cv.data.load_all():
		print("civic_map_test: sem mapa (rode tools/world/bake_world.py); nada a conferir")
		cv.free()
		get_tree().quit(0)
		return
	var plan := CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	print("plano: %d prédios de serviço em %d ms" % [plan.by_id.size(), plan.ms])
	print("  ", plan.count)
	var again := CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	if JSON.stringify(again.by_id) != JSON.stringify(plan.by_id):
		fails.append("duas rodadas deram planos diferentes")
	# por cidade
	var per_city := {}
	var names := {}
	for id in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		var cn := String(e["cidade"])
		if not per_city.has(cn):
			per_city[cn] = {}
		per_city[cn][e["uso"]] = int(per_city[cn].get(e["uso"], 0)) + 1
		var nk := "%s|%s" % [cn, e["nome"]]
		if names.has(nk):
			fails.append("nome repetido em %s: %s" % [cn, e["nome"]])
		names[nk] = true
	var must := ["posto_saude", "hospital", "upa", "bombeiros", "delegacia", "escola", "supermercado"]
	for cn in per_city:
		if verbose:
			print("  %s: %s" % [cn, per_city[cn]])
		if cn in ["Porto Aurora", "Nova Paulânia", "Ribeira do Norte", "Planalto Central"]:
			for u in must:
				if not per_city[cn].has(u):
					fails.append("%s sem %s" % [cn, u])
	# amostra: vira interior com o spec do streamer
	var st := InteriorStreamer.new()
	st.costa = cv
	st.civic = plan
	var seen := {}
	var t0 := Time.get_ticks_msec()
	var built := 0
	for id in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		var u := String(e["uso"])
		if int(seen.get(u, 0)) >= amostra:
			continue
		var bd := cv.data.building(int(id))
		if not st.supported(bd):
			continue
		seen[u] = int(seen.get(u, 0)) + 1
		var spec := st.spec_for(bd)
		var t1 := Time.get_ticks_msec()
		var def: Dictionary = InteriorGen.generate(spec)
		built += 1
		var ms := Time.get_ticks_msec() - t1
		if def.is_empty() or (def.get("andares", []) as Array).is_empty():
			fails.append("%s (%s) não gerou planta" % [e["nome"], u])
			continue
		if String(def.get("nome", "")) != String(e["nome"]):
			fails.append("%s: o interior ficou com outro nome (%s)" % [e["nome"], def.get("nome", "")])
		if String(def.get("fachada", {}).get("letreiro", "")) == "":
			fails.append("%s: sem letreiro" % e["nome"])
		if String(def["gerado"].get("predio", "")) != u:
			fails.append("%s: gerou %s em vez de %s" % [e["nome"], def["gerado"].get("predio", ""), u])
		if verbose:
			print("  %s · %s, %s (%s) %dx%d x%d: %d ms, %d cômodos" % [e["nome"], e["bairro"], e["cidade"], u, spec["w"], spec["d"], spec["andares"], ms, def["comodos"].size()])
	print("amostra: %d interiores em %d ms" % [built, Time.get_ticks_msec() - t0])
	for u in ["posto_saude", "hospital", "escola", "delegacia", "supermercado", "hotel"]:
		if not seen.has(u):
			fails.append("nenhum %s montável no mapa (tamanho ou andares fora do limite)" % u)
	st.free()
	cv.free()
	if fails.is_empty():
		print("civic_map_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("civic_map_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)
