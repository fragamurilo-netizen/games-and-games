extends SceneTree
const Catalog := preload("res://scripts/systems/real_catalog.gd")
var fails := 0
func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
func ok(value: bool, msg: String) -> void:
	print(("OK " if value else "FAIL ") + msg)
	if not value: fails += 1
func find(w: GameWorld, key: String) -> Fighter:
	for f: Fighter in w.fighters.values():
		if Catalog.key_of(w, f) == key: return f
	return null
func _run() -> void:
	var fictional := GameWorld.new()
	var fictional_before := JSON.stringify(fictional.to_dict())
	Catalog.opening(fictional)
	ok(JSON.stringify(fictional.to_dict())==fictional_before,"mundo fictício não recebe patch factual")
	var a := Catalog.athlete("jose-aldo")
	ok(Catalog.status_at(a,"2023-01-01") == "aposentado_mma", "Aldo aposentadoria de2022")
	ok(Catalog.status_at(a,"2024-06-01") == "retorno_mma", "Aldo retorno de2024 prevalece")
	ok(Catalog.status_at(a,"2026-01-01") == "aposentado_mma", "Aldo nova aposentadoria de2025")
	ok(Catalog.status_at(Catalog.athlete("bruna-brasil"),"2027-01-01") == "inativo_na_promocao", "Not Fighting não vira aposentadoria")
	ok(Catalog.status_at(Catalog.athlete("andrei-arlovski"),"2027-01-01") == "inativo_na_promocao", "Arlovski saída não vira aposentadoria")
	ok(Catalog.matches(Catalog.athlete("mauricio-ruffy"),"Nerds"), "busca encontra equipe histórica")
	ok(Catalog.matches(Catalog.athlete("mauricio-ruffy"),"Freestyle"), "busca encontra equipe atual")

	ok(Catalog.matches(Catalog.athlete("chan-sung-jung"),"Korean Zombie"),"apelido encontra a mesma ficha do Zombie")
	ok(Catalog.matches(Catalog.athlete("mauricio-rua"),"Shogun"),"apelido encontra a mesma ficha do Shogun")
	ok(Catalog.status_at(Catalog.athlete("chuck-liddell"),"2012-01-01")=="aposentado_mma","Liddell primeira aposentadoria")
	ok(Catalog.status_at(Catalog.athlete("chuck-liddell"),"2019-01-01")=="retorno_mma","Liddell luta2018 mantém uma identidade")
	ok(Catalog.status_at(Catalog.athlete("chuck-liddell"),"2026-01-01")=="aposentado_mma","Liddell nova aposentadoria2020")
	ok(Catalog.team_name("american-kickboxing-academy")=="American Kickboxing Academy","AKA distinta de American Top Team")
	ok(Catalog.doc().teams["teixeira-mma-&-fitness"].city=="Bethel","sede factual Bethel sem alterar Team de save")
	for key: String in ["kenny-florian", "brian-stann", "martin-kampmann", "mark-munoz"]:
		var row := Catalog.athlete(key)
		ok(not row.is_empty() and bool(row.get("factual_only",false)), "quinta coorte factual: " + key)
		ok(Catalog.status_at(row,"2026-12-19")=="aposentado_mma", "aposentadoria com fonte: " + key)
	ok(Catalog.matches(Catalog.athlete("mark-munoz"),"Muñoz"), "busca acentuada Munoz sem criar homônimo")
	ok(Catalog.matches(Catalog.athlete("kenny-florian"),"KenFlo"), "KenFlo aponta ao mesmo Florian")
	ok(Catalog.team_name("florian-martial-arts-center")=="Florian Martial Arts Center", "academia documentada Florian")
	for key: String in ["takeya-mizugaki", "masanori-kanehara", "miyuu-yamamoto"]:
		var row := Catalog.athlete(key)
		ok(not row.is_empty() and bool(row.get("factual_only",false)), "sexta coorte factual: " + key)
		ok(Catalog.status_at(row,"2026-12-19")=="aposentado_mma", "aposentadoria MMA com fonte: " + key)
	ok(Catalog.matches(Catalog.athlete("masanori-kanehara"),"Masanori Kanehara"), "nome romanizado identifica Masanori")
	ok(not Catalog.matches(Catalog.athlete("masanori-kanehara"),"Hiromitsu"), "Hiromitsu não é alias de Masanori")
	ok(Catalog.team_name("reversal-gym-tachikawa-alpha")=="Reversal Gym Tachikawa ALPHA", "ALPHA documental")
	ok(Catalog.athlete("miyuu-yamamoto").post_career[0].text.contains("boxe"), "Miyuu MMA aposentada e boxe documentado")
	for role: String in ["manager","org"]:
		RealWorld.pending = true
		var w := Career.new_career("Teste catálogo", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027) if role == "manager" else Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000.0, 2028, "Las Vegas", "UFC APEX", true)
		ok(RealWorld.is_real(w),role + " mundo real")

		for added_key: String in ["randy-couture","chuck-liddell","matt-hughes","rich-franklin","michael-bisping","forrest-griffin","mauricio-rua","glover-teixeira","frankie-edgar","carlos-condit","chan-sung-jung"]:
			var person := find(w,added_key)
			ok(person!=null and person.retired,role+" coorte ligada ao ID histórico e aposentada: "+added_key)
			if person!=null:
				ok(not Matchmaker.bookable(w,person),role+" coorte não entra no matchmaking: "+added_key)
		# Triagem é exclusivamente factual, sem escrever na abertura da carreira.
		var factual_count := 0
		var factual_lookup := 0
		for key: String in Catalog.doc().athletes:
			var historical := Catalog.athlete(key)
			if not bool(historical.get("factual_only", false)):
				continue
			factual_count += 1
			var person := find(w, key)
			if (historical.match_ids.history as Array).is_empty():
				factual_lookup += 1
				ok(person == null, role + " consulta sem Fighter adicional: " + key)
			else:
				ok(person != null and not person.vida.has("catalogo_consulta"), role + " ID ligado sem reescrever atleta: " + key)
		ok(factual_count == 35 and factual_lookup == 12, role + " coortes factuais mantêm 35 fichas e doze só de consulta")
		ok(Catalog.matches(Catalog.athlete("joanne-wood"), "Joanne Calderwood"), role + " Calderwood encontra Wood")
		for excluded: String in ["cody-garbrandt", "holly-holm", "jorge-masvidal", "amanda-nunes", "miesha-tate"]:
			ok(not bool(Catalog.athlete(excluded).get("verified", false)), role + " triagem não declara aposentadoria atual: " + excluded)
		var ruffy := find(w,"mauricio-ruffy")
		ok(ruffy != null and w.team(ruffy.team_id) != null and w.team(ruffy.team_id).name == "Freestyle MMA", role + " Ruffy atual na Freestyle")
		var caio := find(w,"caio-borralho")
		ok(caio != null and w.team(caio.team_id).name == "Fighting Nerds", role + " Caio Fighting Nerds")
		var homonym := Fighter.new()
		homonym.id = -812
		homonym.first = caio.first
		homonym.last = caio.last
		homonym.birth_year = caio.birth_year
		homonym.nation = caio.nation
		homonym.vida["real"] = 1
		ok(Catalog.key_of(w,homonym) == "",role + " homônimo mesmo nome/ano/país sem ID não funde")
		homonym.vida["ufcstats"] = "outro-id"
		ok(Catalog.key_of(w,homonym) == "",role + " IDs diferentes não fundem")
		var dead := find(w,"kevin-randleman")
		ok(dead != null and dead.retired, role + " falecido preservado no arquivo")
		if dead != null:
			Vida._comeback(w,dead)
			ok(dead.retired and not Matchmaker.bookable(w,dead) and not Matchmaker.can_fight_on(w,dead,w.week+52), role + " morte bloqueia volta/matchmaking")
			dead.vida.erase("catalogo_status")
			Vida._comeback(w,dead)
			ok(dead.retired,role+" falecido em save legado sem metadado não retorna")
			dead.retired=false
			ok(not Matchmaker.bookable(w,dead) and not Matchmaker.can_fight_on(w,dead,w.week+52),role+" falecido sem flag retired ainda bloqueado por ID factual")
			dead.retired=true
		var gsp := find(w,"georges-st-pierre")
		ok(gsp != null and gsp.retired and not Matchmaker.bookable(w,gsp), role + " aposentado fora de matchmaking")
		if gsp != null:
			var record := JSON.stringify(gsp.record)
			Vida._after(w,gsp,w.year(),w.month())
			ok(gsp.retired,role + " sem retorno aleatório")
			Vida._comeback(w,gsp)
			ok(not gsp.retired and JSON.stringify(gsp.record)==record,role + " retorno deliberado preservado sem apagar cartel")
		# Exercita a aplicação na abertura, não só o classificador, com relógio antes/depois.
		var aldo := find(w,"jose-aldo")
		var birth_record := JSON.stringify(aldo.record)
		var reference_id := aldo.id
		var clock_week := w.week
		for sample: Array in [["2023-01-09",true],["2024-06-03",false],["2025-06-02",true]]:
			var when := int(Time.get_unix_time_from_datetime_string(sample[0]+"T12:00:00"))
			w.week=int((when-GameWorld._unix_of(0,0))/604800)
			Catalog.opening(w)
			ok(aldo.retired==sample[1] and aldo.id==reference_id and JSON.stringify(aldo.record)==birth_record,role+" Aldo abertura "+sample[0]+" preserva pessoa/cartel")
		w.week=clock_week
		Catalog.opening(w)
		var arlovski := find(w,"andrei-arlovski")
		ok(arlovski!=null and arlovski.vida.get("catalogo_status","")=="inativo_na_promocao",role+" Arlovski catalogado como inativo, não aposentado factual")
		if arlovski!=null:
			Vida._after(w,arlovski,w.year(),w.month())
			ok(arlovski.retired and not Matchmaker.bookable(w,arlovski),role+" Arlovski não volta automaticamente por saída do UFC")
		# Save legado/editado: nenhuma migração do catálogo é executada na carga ou consulta.
		if ruffy != null:
			ruffy.team_id = caio.team_id
			ruffy.vida.erase("catalogo_status")
		var saved := w.to_dict()
		var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(saved)))
		var before := JSON.stringify(back.to_dict())
		for f: Fighter in back.fighters.values(): Catalog.key_of(back,f)
		ok(before == JSON.stringify(back.to_dict()),role + " consulta não muta save")
		ok(ruffy != null and back.fighter(ruffy.id).team_id == caio.team_id,role + " transferência do usuário preservada ao carregar")
		var counts := {}
		for f: Fighter in back.fighters.values():
			var k := Catalog.key_of(back,f)
			if k != "": counts[k] = int(counts.get(k,0))+1
		ok(counts.values().all(func(n): return n==1),role + " nenhum atleta do catálogo duplicado no mundo")
		var verified_count := 0
		for k: String in counts:
			if bool(Catalog.athlete(k).get("verified",false)):verified_count+=1
		ok(verified_count==50,role+" coortes runtime têm 50 pessoas, sem criar novos Fighters ("+str(verified_count)+")")
		var path := "user://catalog-state-"+role+".json"
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify(saved));file.close()
		print("FIXTURE ",ProjectSettings.globalize_path(path))
	print("CATALOGO FAILS=",fails)
	quit(1 if fails else 0)
