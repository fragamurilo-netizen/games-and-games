extends Node
## Confere os atributos por modalidade: toda prova tem a sua, a média bate com a força, os jeitos diferem e o dia pesa.
## --ev=ID mostra os atletas da prova.
var bad := 0
var checks := 0


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		print("FALHOU ", msg)
		bad += 1


func _ready() -> void:
	Sport.draw_anim = false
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
				check(t > 0.0 and absf(a / t - float(p["forca_base"])) < 0.00001, "média ponderada em " + str(ev.id))
				var body := Person.Physique.fitness(p.spec)
				var tuned := Atributos.fitness(p, body)
				var change := 0.0
				for axis: String in body:
					change += float(tuned[axis]) - float(body[axis])
					check(float(tuned[axis]) >= 0.95999 and float(tuned[axis]) <= 1.04001, "limites de " + axis)
				check(absf(change) < 0.00001 and tuned.reach == body.reach, "mesma capacidade física e envergadura")
				var force: float = p.forca
				Atributos.refaz(p)
				check(force == p.forca, "a condição do dia não acumula a cada leitura")
				estilos[p["estilo"]] = int(estilos.get(p["estilo"], 0)) + 1
				machucados += int(float(p["cond"]["lesao"]) > 0.0)
				dif += absf(float(p["forca"]) - float(p["forca_base"]))
				if ev["id"] == so and sd == 0:
					print("%s %s, %s, força %.2f (dia %+.3f) %s" % [Person.full(p), p["pais"], Atributos.estilo_nome(p), p["forca"], Atributos.ajuste(p), Atributos.recado(p)])
					for l: Array in Atributos.lista(p):
						print("   %-28s %-8s %.2f" % [l[1], Atributos.GRUPOS[l[2]], l[3]])
	_conditions()
	_lineups()
	_weather()
	_endurance()
	check(estilos.size() == Atributos.ESTILOS.size(), "variedade de estilos")
	print("Atributos · %d provas · %d verificações" % [DB.sports.size(), checks])
	print("jeitos ", estilos)
	print("%d atletas, %d com lesão, dia muda a força em %.3f na média, %d falhas" % [n, machucados, dif / n, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _conditions() -> void:
	var ev := Roster.event("tenis_f")
	var people := Roster.make(ev, "BRA", 23)
	var p: Dictionary = people[0]
	var same := Roster.person(ev, "BRA", 23)
	check(same.atr == p.atr and same.cond == p.cond, "atributos reproduzíveis")
	check(p.semente != Roster.person(ev, "BRA", 23, 1).semente, "segunda vaga")
	var match_sport := Sport.new()
	match_sport.setup(ev, people, null, 154)
	var rng := RandomNumberGenerator.new()
	rng.seed = 154
	check(match_sport.rng.state == rng.state, "o clima não consome o sorteio da partida")
	match_sport.game_plan = -1.0
	match_sport.dif = 2
	check(match_sport.athlete_plan(0) == -1.0 and match_sport.athlete_plan(1) == Person.preference(people[1], ev), "escolha e plano tático")
	check(match_sport.dom(0,"saque") == Atributos.v(p,"saque"), "sem bônus de dificuldade para o jogador")
	check(match_sport.dom_k(0,"inexistente") == 1.0, "fundamento ausente é neutro")
	var before := match_sport.dom(0,"saque")
	match_sport.gasta(0,0.35)
	check(match_sport.dom(0,"saque") < before and match_sport.fadiga(1) == 0.0, "fadiga individual")
	match_sport.gasta(0,-1.0)
	check(match_sport.dom(0,"saque") == before, "recuperação")
	var safe := match_sport.decide(1, {"placar": 0.8, "resta": 0.2})
	var late := match_sport.decide(1, {"placar": -0.8, "resta": 0.2})
	check(late.risco > safe.risco and late.agr > safe.agr, "desvantagem leva a mais risco")
	match_sport.free()


func _lineups() -> void:
	var ev := Tournament.configure(Roster.event("fut_m"))
	var format := Regulamento.formato(ev)
	check(format.inscritos == ev.n and format.grupos == ev.pools, "regulamento preserva a fase de grupos")
	var captain := Roster.make(ev, "BRA", 1)[0] as Dictionary
	var team := Roster.mates(captain, 10, "equipe")
	check(team[0].funcao == "goleiro" and team[9].funcao == "atacante", "funções em campo")
	for mate: Dictionary in team:
		check(mate.forca == captain.forca and mate.atr != captain.atr, "colegas únicos, força coletiva estável")


func _weather() -> void:
	var old := FieldWeather.mode
	FieldWeather.mode = 3
	for id in ["basq_f", "futsal_m", "keirin", "mesa_m", "50livre"]:
		var day := Clima.prova(Roster.event(id), 11)
		check(day.coberto and day.vento == 0.0 and day.chuva == 0.0 and Ar.base == Vector3.ZERO, "arena coberta em " + id)
	var ev := Roster.event("fut_m")
	var wet := Clima.prova(ev, 11)
	var grip := Clima.pega("grama")
	check(wet == Clima.prova(ev, 11) and wet.chuva == FieldWeather.intensity(ev, 11), "chuva reproduzível")
	FieldWeather.mode = 1
	var dry := Clima.prova(ev, 11)
	check(dry.chuva == 0.0 and grip < Clima.pega("grama"), "tração no molhado")
	FieldWeather.mode = old


func _endurance() -> void:
	var ev := Roster.event("maratona")
	var race := preload("res://scripts/sports/race_pace.gd").new()
	var ps := Roster.make(ev,"BRA",2)
	race.setup(ev, ps, null, 3)
	race.kind = "maratona"
	Ar.define(10.0, 0.4, 0.0)
	var cool := race._pace_profile(0)
	Ar.define(31.0, 0.7, 0.0)
	var hot := race._pace_profile(0)
	check(hot.cost > cool.cost and hot.sprint_k == cool.sprint_k, "o calor desgasta sem mudar a arrancada")
	ps[0].atr.resistencia = 0.15
	var tired := race._pace_profile(0)
	ps[0].atr.resistencia = 0.95
	check(race._pace_profile(0).cost < tired.cost, "a resistência altera o custo real")
	race.free()
