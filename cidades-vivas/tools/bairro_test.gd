extends Node
## Confere que quem mora combina com o bairro e que o centro tem escritório de verdade:
## renda e tamanho da família pelo perfil do bairro (vida.json: perfis_bairro), torre de
## escritórios sem morador e com gente de roupa social trabalhando em horário comercial.
##   godot --headless --path . -- --tool=bairro_test

const Wardrobe = preload("res://scripts/life/wardrobe.gd")

var g: Node
var reg: RegionSim
var _fails := 0


var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _office_photo() -> void:
	## Com tela: entra (como visita) num escritório do centro com gente trabalhando e fotografa.
	var best := -1
	var most := 0
	for bid: int in _office_seen:
		var n := 0
		for p: Person in reg.people:
			if HomeLife.is_in(p, bid) and String(p.get_meta("trabalho", {}).get("nome", "")) == "escritorio":
				n += 1
		if n > most:
			most = n
			best = bid
	if best < 0:
		print("  (nenhum escritório com gente agora para a foto)")
		return
	var streamer: InteriorStreamer = g.interiors
	var door := reg._door_by_id(best)
	var pl: Node3D = g.player
	pl.global_position = Vector3(door.x, reg._ground(door + Vector3(0, 2, 0), true) + 0.1, door.z)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 240000 and not streamer.live.has(best):
		await _secs(1.0)
	await _secs(4.0)
	var hl: HomeLife = reg.home_life
	for qid: int in hl.inside:
		var q: Person = hl.inside[qid]
		if int(q.goal.get("site", -1)) != best or bool(q.goal.get("walk", false)):
			continue
		var site: Dictionary = hl.sites[best]
		var g2: AStarGrid2D = site["grids"].get(q.floor_i)
		var c := hl._free_near(g2, hl._cell_of(site, q.pos) + Vector2i(2, 2))
		if c.x < 0:
			continue
		var cons: Variant = g.get("consequences")
		g.set("consequences", null)
		pl.global_position = hl._cell_world(site, q.floor_i, c) + Vector3(0, 0.1, 0)
		if g.get("camera"):
			g.camera.zoom = 14.0
		await _secs(3.0)
		get_viewport().get_texture().get_image().save_png("%s/escritorio.png" % _out)
		print("foto: escritorio (%d pessoas trabalhando no prédio %d)" % [most, best])
		pl.global_position = pl.global_position + Vector3(0, 0, 0)
		g.set("consequences", cons)
		return


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


var _office_count := 0
var _office_seen := {}
var _workers := {}
var _at_desk := 0
var _suits := 0


func _district(city: String, estilo: String) -> Dictionary:
	for d: Dictionary in reg.data.districts:
		if String(d.get("cidade", "")) == city and String(d.get("estilo", "")) == estilo:
			return d
	return {}


func _offices(_seen: Dictionary) -> void:
	for bid: int in reg.by_building:
		if _office_seen.has(bid):
			continue
		var b := reg.data.building(bid)
		if reg.is_office(b):
			_office_seen[bid] = true
			_office_count += 1
			if not (reg.by_building[bid] as Array).is_empty():
				_fail("prédio de escritórios %d com moradores" % bid)


func _office_workers() -> void:
	var oc: Dictionary = reg.cfg.get("escritorios", {})
	var jobs: Array = reg.cfg.get("empregos", {}).get("escritorio", [])
	for p: Person in reg.people:
		var job: Dictionary = p.get_meta("trabalho", {})
		if String(job.get("nome", "")) != "escritorio" or _workers.has(p.id):
			continue
		_workers[p.id] = true
		if not p.job in jobs:
			_fail("%s trabalha em escritório como %s" % [p.first, p.job])
		var start := float(p.get_meta("entrada", 0.0)) / 60.0
		var w: Array = oc.get("entrada", [7.75, 9.5])
		if start < float(w[0]) - 0.01 or start > float(w[1]) + 0.01 or not bool(p.get_meta("folga_sabado", false)):
			_fail("%s tem horário de escritório fora do comercial (%.2f h)" % [p.first, start])
		if HomeLife.is_in(p, int(job.get("bid", -1))):
			_at_desk += 1
		if Wardrobe.uniform_for(p.job) == "executivo":
			_suits += 1
			var ctx := Wardrobe.context(p)
			ctx["ocasiao"] = "trabalho"
			var lk := Wardrobe.outfit(p, ctx)
			if not String(lk.get("calca", "")) in ["calca_social", "saia_social"]:
				_fail("%s (%s) vai ao escritório de %s" % [p.first, p.job, lk.get("calca", "")])


func _tally(by: Dictionary, seen: Dictionary) -> void:
	for bid: int in reg.by_building:
		var ids: Array = reg.by_building[bid]
		if ids.is_empty() or seen.has(bid):
			continue
		seen[bid] = true
		var homes := {}
		for id: int in ids:
			var p: Person = reg.by_id.get(id)
			if p == null:
				continue
			var key := String(p.get_meta("perfil", "?"))
			if not by.has(key):
				by[key] = {"casas": 0, "gente": 0, "filhos": 0, "dinheiro": 0, "adultos": 0, "sem_emprego": 0}
			var row: Dictionary = by[key]
			var fam_key := "%d:%s" % [bid, p.home_unit]
			if not homes.has(fam_key):
				homes[fam_key] = true
				row.casas += 1
			row.gente += 1
			if p.age < 18:
				row.filhos += 1
			elif p.age < 68:
				row.adultos += 1
				row.dinheiro += p.money
				if p.job in ["desempregado", "do lar", ""]:
					row.sem_emprego += 1


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	reg = g.region
	if reg == null:
		print("FALHA: sem mapa gerado")
		get_tree().quit(1)
		return
	# dia útil, meio da manhã
	while Clock.is_weekend():
		Clock.advance(1440.0)
	Clock.advance(fposmod(10.5 * 60.0 - Clock.minute_of_day(), 1440.0))
	var tw := Time.get_ticks_msec()
	while reg.by_building.size() < 60 and Time.get_ticks_msec() - tw < 120000:
		await _secs(1.0)
	await _secs(6.0)
	# 1) perfil por bairro: a praça e mais dois bairros de Porto Aurora (um pobre e o centro)
	var by: Dictionary = {}       # perfil -> {casas, gente, filhos, dinheiro, adultos, sem_emprego}
	var seen := {}
	_tally(by, seen)
	for estilo: String in ["favela", "centro_historico", "mansoes"]:
		var d := _district("Porto Aurora", estilo)
		if d.is_empty():
			continue
		var q := Vector3(float(d.c[0]), 0, float(d.c[1]))
		var pl: Node3D = g.player
		pl.global_position = Vector3(q.x, reg._ground(q + Vector3(0, 50, 0), true) + 0.2, q.z)
		var n0 := reg.by_building.size()
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 60000:
			await _secs(2.0)
			if reg.by_building.size() > n0 + 40 and reg.near_jobs(150.0) == 0:
				break
		print("visitou %s (%s): %d prédios com gente" % [d.nome, estilo, reg.by_building.size()])
		var kc := {}
		for b: Dictionary in reg.data.nearby_buildings(q, 500.0, 60.0):
			var kn: String = reg.kinds[int(b["kind"])]
			kc[kn] = int(kc.get(kn, 0)) + 1
		print("  tipos num raio de 500 m: %s" % kc)
		_tally(by, seen)
		_offices(seen)
		_office_workers()
		if estilo == "centro_historico" and _out != "" and DisplayServer.get_name() != "headless":
			await _office_photo()
	print("perfis (%d prédios com gente vistos):" % seen.size())
	var avg := {}
	for key: String in by:
		var row: Dictionary = by[key]
		var money := float(row.dinheiro) / maxf(1.0, float(row.adultos))
		var kids := float(row.filhos) / maxf(1.0, float(row.casas))
		avg[key] = [money, kids]
		print("  %-18s %4d casas, %5d pessoas, %.2f filhos por casa, R$ %.0f na mão, %.0f%% sem emprego" % [key, row.casas, row.gente, kids, money, 100.0 * float(row.sem_emprego) / maxf(1.0, float(row.adultos))])
	if by.has("?"):
		_fail("morador sem perfil de bairro")
	var rich := ""
	var poor := ""
	for key: String in ["mansoes", "orla_alta", "condominio", "casas_nobres", "centro_alto", "torres"]:
		if avg.has(key) and rich == "":
			rich = key
	for key: String in ["favela", "palafitas", "vila", "conjunto"]:
		if avg.has(key) and poor == "":
			poor = key
	if rich != "" and poor != "":
		if float(avg[rich][0]) <= float(avg[poor][0]) * 2.0:
			_fail("renda de %s (%.0f) não passa do dobro da de %s (%.0f)" % [rich, avg[rich][0], poor, avg[poor][0]])
		if float(avg[rich][1]) >= float(avg[poor][1]):
			_fail("%s tem tantos filhos por casa quanto %s" % [rich, poor])
	else:
		print("  (sem bairro rico e pobre carregados ao mesmo tempo para comparar)")
	# 2) escritórios
	var offices := int(_office_count)
	var office_people := _workers.size()
	var at_desk := _at_desk
	var suits := _suits
	print("escritórios: %d prédios carregados, %d pessoas trabalham neles, %d no escritório agora (%s), %d de roupa social" % [offices, office_people, at_desk, Clock.hhmm(), suits])
	if office_people == 0:
		print("  (nenhum escritório perto da praça neste mapa)")
	elif at_desk == 0:
		_fail("às %s de dia útil ninguém está no escritório" % Clock.hhmm())
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)
