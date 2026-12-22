extends Node
## Testa autonomia pela simulação normal sem boss_act, mais memória entre dias/empresas.

func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var one := _autonomy(cid, 777)
		var two := _autonomy(cid, 777)
		assert(one == two, "seed reproduzível em " + cid)
		assert(int(one["completed"]) > 5 and int(one["recalled"]) > 0, "conversas com retorno " + cid)
		print("SOCIAL_PASS ", cid, " ", JSON.stringify(one))
	var s := OfficeSim.new()
	s.setup("agencia", "m", 19)
	var a: Employee = s.staff[0]
	var b: Employee = s.staff[1]
	a.vida["gostos"] = ["corrida"]
	b.vida["gostos"] = ["corrida"]
	b.estado["estresse"] = 95.0
	var affinity := float(b.rel(a.id)["amizade"])
	assert(s.social.begin(a, b, 1, 1.0, "Pauta de teste", 0.7) != "")
	assert(not s.social.advance(a,b,1,3.5)["closed"])
	assert(s.social.advance(a,b,1,5.8)["closed"])
	assert(s.social.records[b.id][0]["outcome"] == "limite_respeitado")
	assert(b.rel(a.id)["amizade"] == affinity)
	assert(b.rel(a.id)["confianca"] > 0.0)
	assert(b.rel(a.id)["respeito_profissional"] > 0.0)
	assert(s.social.begin(a,b,1,7.0,"Pauta de teste",0.7).is_empty())
	s.social._persist = true
	assert(s.social.save_company(s.staff, 1))
	# Sobrescrever com segurança sem apagar nem consultar o save do editor de NPC.
	assert(s.social.save_company(s.staff, 1))
	var restored := OfficeSim.new()
	restored.setup("agencia", "m", 19, true)
	assert(restored.social.records[b.id][0]["other"] == a.id)
	assert(restored.social.runtime_day(1) == 2)
	assert(restored.by_id[b.id].rel(a.id)["confianca"] == b.rel(a.id)["confianca"])
	var isolated := OfficeSim.new()
	isolated.setup("advocacia","m",19,true)
	assert(isolated.social.records.is_empty() and isolated.social.runtime_day(1) == 1)
	print("SOCIAL_PASS limites sem aumento de afinidade, persistência e isolamento por empresa")
	get_tree().quit()


func _autonomy(cid: String, seed_value: int) -> Dictionary:
	var s := OfficeSim.new()
	s.setup(cid, "m", seed_value)
	for day_num in 5:
		s._next_check = INF
		for k in 1800:
			s.tick(0.5)
			if s.day_over:
				break
		assert(s.day_over)
		if day_num < 4:
			s.next_day()
	var unique := 0
	for rows: Array in s.social.records.values():
		assert(rows.size() <= OfficeSocial.HISTORY_LIMIT)
		unique += 1
	return {"completed": s.social.completed, "recalled": s.social.recalled,
		"participants": unique, "memory_hash": hash(s.social.records)}
