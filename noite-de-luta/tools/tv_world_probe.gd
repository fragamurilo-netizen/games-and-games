extends "res://tools/competition_tv_probe.gd"
## godot --headless --script res://tools/tv_world_probe.gd
## Cobertura dos cadastros reais da carreira e do catálogo espelhado. Não abre um save.

func _run() -> void:
	var tv := TV.new()
	for mode in 3:
		AppSettings.real_ufc = mode == 1
		RealWorld.activate(mode > 0, mode == 2)
		var mma := DataDB.mma()
		var names := {}
		for row in mma.national_promos.values():
			if row is Array:
				for entry in row:
					names[entry[0]] = true
		for confed: String in mma.continental:
			names[Promotions.circuit_name(confed)] = true
		for league: String in Leagues.KINDS:
			names[Leagues.short_of(league)] = true
		names[Promotions.top_short()] = true
		names[MirrorBrands.name_of("Contender Series") if mode == 2 else "Contender Series"] = true
		if mode > 0:
			for org: String in RealOrgs.doc()["orgs"]:
				names[MirrorBrands.name_of(org) if mode == 2 else org] = true
		else:
			for brand: String in mma.promo_marks:
				if not brand.begins_with("_"):
					names[brand] = true
		var identities := {}
		var families := {}
		var styles := {}
		for series: String in names:
			tv.configure(OrgLook.of(Promotions.ident_of_name(null, series+" 17")))
			var uid: String = tv.package.uid
			identities[uid] = true
			families[tv.family] = true
			styles[tv.style] = true
			_check(not tv.channel.is_empty() and not tv.badge.is_empty(), "Sem emissora/sigla: "+series)
			_check(tv.package.panel == tv.panel and tv.package.stripe == tv.stripe, "Cor trocada: "+series)
			var style := tv.style
			tv.configure(OrgLook.of(Promotions.ident_of_name(null, series+" 18")))
			_check(tv.package.uid == uid and style == tv.style, "Edição mudou o pacote: "+series)
			_layouts(tv)
		_check(families.size() == 7 and styles.size() == 7, "Família ausente no mundo "+str(mode))
		print("MUNDO ",mode," | entradas ",names.size()," pacotes após aliases ",identities.size()," layouts ",families.keys()," placares ",styles.keys())
	for elapsed in range(301):
		_check(tv.window_at(elapsed,300-elapsed,true,false) == "event","Arquivo não pode atribuir estatísticas")
		_check(tv.window_at(elapsed,300-elapsed,false,true) != "grappling","Quedas no boxe")
		if elapsed >= 285:
			_check(tv.window_at(elapsed,300-elapsed,false,false).is_empty(),"Arte sobre contagem final")
	var windows := {1:"event",31:"reach",60:"record",120:"targets",198:"grappling",257:"targets"}
	for second in windows:
		_check(tv.window_at(second,300-second,false,false) == windows[second],"Relógio em "+str(second))
	RealWorld.activate(false)
	print("TV WORLD: ",samples," quadros; falhas=",failures)
	quit(int(failures > 0))
