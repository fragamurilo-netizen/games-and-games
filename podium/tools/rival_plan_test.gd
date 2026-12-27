extends Node
## Verifica a leitura dos perfis, a reação ao placar e os dois lados
## das trocas de risco. Usa a mesma escala de força nas duas opções.
var checks := 0
var bad := 0


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHOU ",msg)


func _catalog() -> void:
	for ev: Dictionary in DB.sports:
		var profiles := {}
		for n in 32:
			var p := {"visual":n,"traco":Person.TRACOS[n % Person.TRACOS.size()],"forca":0.61}
			var style := Person.preference(p,ev)
			profiles[style] = true
			p["forca"] = 0.95
			p["spec"] = {"altura":1.89}
			check(style == Person.preference(p,ev),"preferência independente de força e medidas")
			check(not str(TelasProvas.choice(ev,style)[0]).is_empty(),ev["id"])
		check(profiles.size() == 3, "três tendências em " + str(ev["id"]))


func _score() -> void:
	var s := Basket.new()
	var roster := Roster.make(Roster.event("basq_m"),"BRA",11)
	roster.reverse()
	s.setup(Roster.event("basq_m"),roster,null,42)
	s.game_plan = -1.0
	s.T_all = 100.0
	s.foe = 1
	s.tm = 0.0
	s.pts = [65,62]
	check(s.me == roster.size()-1 and s.side_plan(0) == -1.0,"a chave não troca o lado controlado")
	check(s.side_plan(1) == Person.preference(roster[s.foe],s.ev),"abertura conforme o rival")
	s.tm = 97.0
	check(s.side_plan(1) == 1.0 and s.side_plan(0) == -1.0,"buscar rebote sem alterar plano do jogador")
	s.pts = [62,65]
	check(s.side_plan(1) == -1.0,"proteger a vantagem")
	s.pts = [65,65]
	check(s.side_plan(1) == s.athlete_plan(s.foe),"empate preserva o estilo")
	s.report.begin(s)
	s.report.tally("Teste",0)
	s.report.tally("Teste",0)
	s.report.tally("Teste",1)
	s.game_plan = 1.0
	s.report.close(s,false,"65 a 66")
	s.report.begin(s)
	check(s.report.counts.is_empty() and s.report.games[0].rows.has(["Teste","2","1"]),"contagem independente por jogo")
	check(s.report.games[0].rows.has(["Seu plano inicial","Recomposição"]),"guardar o plano de abertura")
	s.free()


func _tradeoffs() -> void:
	var skeet := preload("res://scripts/sports/skeet.gd").new()
	skeet.people = [{"forca":0.8},{"forca":0.8},{"forca":0.8}]
	skeet._preferences = PackedFloat32Array([0,-1,1])
	skeet.station = 4
	check(skeet._chance(2,false) > skeet._chance(1,false),"varredura longa alcança o prato cruzado")
	check(skeet._chance(2,true) < skeet._chance(1,true),"varredura curta volta antes")
	skeet.free()
	var field := FieldEvent.new()
	field.ev = Roster.event("peso_arr")
	field.people = [{"forca":0.8},{"forca":0.8},{"forca":0.8}]
	field._preferences = PackedFloat32Array([0,-1,1])
	field.marks = [[],[],[]]
	field.rng.seed = 11
	var fouls := [0,0,0]
	var total := [0.0,0.0,0.0]
	for i in [1,2]:
		for j in 1000:
			var d := field.rival_mark(i)
			if d < 0.0:
				fouls[i] += 1
			else:
				total[i] += d
	check(fouls[1] < fouls[2],"a potência eleva o risco de queimar")
	check(total[1]/(1000-fouls[1]) < total[2]/(1000-fouls[2]),"a potência aumenta o alcance")
	field.marks = [[],[-1.0],[-1.0]]
	for i in 12:
		field.rng.seed = i + 1
		var safe := field.rival_mark(1)
		field.rng.seed = i + 1
		check(safe == field.rival_mark(2),"assegurar marca após queimar")
	field.free()


func _ready() -> void:
	Sport.draw_anim = false
	_catalog()
	_score()
	_tradeoffs()
	print("Tática dos rivais · %d provas · %d verificações · %d falhas" % [DB.sports.size(),checks,bad])
	get_tree().quit(int(bad>0))
