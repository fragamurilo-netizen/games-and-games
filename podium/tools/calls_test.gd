extends Node
## Uma chamada de lance pertence ao instante em que ele ocorreu. Confere
## a fala, a correspondente legenda e os silêncios entre dois eventos.
var bad := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHOU ",label)


func _ready() -> void:
	var voice := Locutor.new()
	add_child(voice)
	var clips := 0
	for key: String in voice.subtitles:
		if not key.begins_with("lance_") and not key.begins_with("analise_"):
			continue
		var file := load(Locutor.PASTA+key+".ogg") as AudioStreamOggVorbis
		check(file!=null and file.get_length()>0.45 and not file.loop,key)
		check(not str(voice.subtitles[key]).strip_edges().is_empty(),"legenda "+key)
		clips += 1
	check(voice.exchange("entrada","intro_booth","intro_field"),"conversa na abertura")
	check(voice._fila == ["lance_intro_booth","analise_intro_field"],"dois microfones em ordem")
	check(not voice.exchange("intervalo","mark","back_down"),"espera para conversar")
	voice.close_segment("entrada")
	check(voice._fila.is_empty(),"entrada pulada sem resposta atrasada")
	var cup_game := Basket.new()
	cup_game.ev = Roster.event("basq_m")
	cup_game.cine = Diretor.new(cup_game)
	cup_game.cine.estado = "abre"
	cup_game.cine._t = 2.2
	cup_game.stage = "g1"
	voice.nova_prova({})
	voice.ouve(cup_game)
	check(voice._short_question and voice._fila == ["lance_intro_booth","analise_intro_hoop"], "pergunta na fase de grupos")
	cup_game.cine.estado = ""
	voice.ouve(cup_game)
	check(voice._fila.size()==2,"comentarista termina na apresentação")
	voice.close_segment("entrada")
	check(not voice._short_question,"rearmar a pergunta completa")
	cup_game.cine.free()
	cup_game.free()
	var stream := LiveCommentary.new()
	var s := TeamSport.new()
	s.ev = Roster.event("fut_m")
	s.people = Roster.make(s.ev,"BRA",5)
	s.live = true
	s.phase = "play"
	s.C = TeamSport.CFG.futebol
	s.kick = {"tipo":"saida"}
	check(stream.choose(s,0,false)=="lance_center","saída")
	s.st = "jogo"
	stream.choose(s,7.0,false)
	s.st = "parada"
	s.kick = {"tipo":"falta","lug":{}}
	check(stream.choose(s,8.0,false)=="","sem barreira")
	s.kick = {"tipo":"escanteio"}
	check(stream.choose(s,10.0,true)=="","não sobrepor escanteio")
	check(stream.choose(s,11.0,false)=="","não repetir cobrança atrasada")
	s.kick = {"tipo":"tiro"}
	check(stream.choose(s,14.0,false)=="lance_goal_kick","tiro de meta")
	s.kick = {"tipo":"lateral"}
	check(stream.choose(s,22.0,false)=="lance_touchline","lateral")
	s.st = "jogo"
	s.stats.profundidade = [1,0]
	check(stream.choose(s,23.0,false)=="lance_through","passe vertical")
	s.stats.cruzamentos = [0,1]
	check(stream.choose(s,25.0,false)=="lance_cross","cruzamento")
	s.stats.defesas = [1,0]
	check(stream.choose(s,32.0,false)=="lance_save_low","defesa baixa")
	s.stats.defesas = [1,1]
	check(stream.choose(s,39.0,false)=="","evitar repetição")
	s.stats.defesas = [1,2]
	check(stream.choose(s,40.0,false)=="lance_save_two","mesmo goleiro")
	s.stats.carrinhos_limpos = [1,0]
	check(stream.choose(s,41.0,false) == "lance_slide","carrinho na bola")
	s.stats.encaixes = [0,1]
	check(stream.choose(s,42.0,false) == "lance_glove","defesa segura")
	s.stats.pressao_alta = [1,0]
	check(stream.choose(s,43.0,false) == "lance_press","recuperação no ataque")
	for i in [0,1,1]:
		s.st = "jogo"
		voice.ouve(s)
		s.st = "gol"
		s.shot = {"s":i}
		s.pts[i] += 1
		voice.ouve(s)
		check(voice._fila[0]=="gol","gol prioritário")
		if s.pts[1]>0:
			check(voice._fila.back()==("lance_equalizer" if s.pts[0]==s.pts[1] else "lance_comeback"),"virada")
	s.free()
	var v := Volley.new()
	v.win_pts = 25
	v.set_target = 3
	v.sets_won = [1,1]
	v.pts = [24,23]
	check(stream.game(v,"volley","ponto")!="net_point","só fecha o set")
	v.pts = [0,0]
	check(stream.game(v,"volley","saque")=="","o novo set não é um empate")
	v.pts = [24,23]
	v.sets_won = [2,1]
	check(stream.game(v,"volley","ponto")=="net_point","ponto do jogo")
	v.free()
	stream = LiveCommentary.new()
	var race := preload("res://scripts/sports/race_track.gd").new()
	race.dist = 400.0
	race.relay = true
	race.run = [{"s":283.0,"leg":2}]
	stream.race(race,"race_track")
	race.run[0].s = 289
	check(stream.race(race,"race_track")!="relay_last","bastão ainda na mão")
	race.run[0].leg = 3
	check(stream.race(race,"race_track")=="relay_last","última troca")
	race.free()
	var climb := ClimbSpeed.new()
	climb.ev = Roster.event("esc_vel_f")
	climb.phase = "play"
	climb.t = 5.0
	climb.state = "prova"
	climb.qual = true
	stream = LiveCommentary.new()
	check(stream.choose(climb,5.0,false)=="lance_climb_speed","abertura da classificatória")
	climb.qual = false
	stream = LiveCommentary.new()
	check(stream.choose(climb,5.0,false)=="","silêncio na troca de adversário")
	climb.free()
	var game := Basket.new()
	game.half = false
	Save.d.opcoes.dur = 3
	check(game.possession_limit()==24.0,"24 segundos")
	stream = LiveCommentary.new()
	for i in 3:
		game.pts[0] += 2
		var line := stream.game(game,"basket","cesta")
		check((line=="basket_run")==(i==2),"sequência de seis")
	game.half = true
	check(game.possession_limit()==12.0,"12 segundos")
	game.free()
	print("Narração em jogo · %d falas, %d verificações, %d falhas" % [clips,checks,bad])
	get_tree().quit(int(bad>0))
