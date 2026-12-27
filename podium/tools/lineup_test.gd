extends Node
## Entrada dos times e corte entre rodadas, inclusive se o usuário pular.
var bad := 0
var samples := 0
const DT := 1.0/60.0


func check(ok: bool, why: String) -> void:
	samples += 1
	if not ok:
		if bad < 6:
			print("FALHOU ",why)
		bad += 1


func _ready() -> void:
	Cast.stub = true
	Diretor.force = true
	Sport.draw_anim = true
	for id in ["volei_f","praia_m","fut_m","b3_m"]:
		var ev := Tournament.configure(Roster.event(id))
		var hud := Hud.new()
		var s: Duel = (load("res://scripts/sports/%s.gd" % ev.script) as Script).new()
		add_child(hud)
		add_child(s)
		s.setup(ev,Roster.make(ev,"BRA",17),hud,27)
		Cast.wait(Cast.start(s.specs()))
		s.build()
		check(is_same(s.athlete_of(s.me).info,s.P()),id+" protagonista")
		check(is_same(s.athlete_of(s.foe).info,s.foe_p()),id+" rival")
		var d := s.cine
		var old: Array = s.ath.map(func(a: Athlete) -> Transform3D: return a.transform)
		var visible_ball: bool = s.ball.visible
		for skip in [false,true]:
			var e := Entrada.new()
			check(e.begin(s),id+" abertura")
			var prev := {}
			var closeup := false
			for frame in (90 if skip else ceili(e.dur*60.0)):
				var time := frame*DT
				e.step(time,DT)
				if frame==18:
					var phases := {}
					for actor: Athlete in e.gente:
						phases[int(actor.clip_t*4.0/Clips.length("andar"))] = true
					check(phases.size()>=mini(3,e.gente.size()),id+" variação dos passos")
				if frame%3==0:
					e.camera(d.rcam,time,DT*3)
				for member: Dictionary in e._g:
					var athlete: Athlete = member.a
					if s is Basket and s.half:
						check(athlete.position.z < 0.0 and athlete.position.z > -s.HL,id+" dentro da meia quadra")
						if frame % 3 == 0:
							check(d.rcam.global_position.z < 1.8,id+" câmera antes da grade")
					if s is Volley:
						check(athlete.position.z*member.ate.z>0,id+" lado da rede")
					if prev.has(athlete):
						check(athlete.position.distance_to(prev[athlete])<0.03,id+" deslocamento")
					prev[athlete] = athlete.position
				if e.rival_shot:
					closeup = true
					check(e.rival.info.pais==s.foe_p().pais,id+" país do retrato")
					check(d.rcam.is_position_in_frustum(e._rosto(e.rival)),id+" enquadramento do rosto")
			check(skip != closeup,id+" corte para adversário")
			e.end()
			for index in s.ath.size():
				check(s.ath[index].transform.is_equal_approx(old[index]),id+" posição restaurada")
			check(s.ball.visible==visible_ball,id+" visibilidade da bola")
		# O placar antigo é preservado até o instante coberto pela vinheta.
		s.phase = "play"
		s._open()
		var current := s.foe
		var attachments := s.home[0].sk.get_child_count()
		s.pts = [1,0]
		if s is Volley:
			s.sets_won = [1,0]
		s.over(true,"1 a 0")
		var next := s.cup.opponent
		check(current!=next and s.foe==current,id+" placar")
		d.next_match(s._swap)
		for i in 23:
			d.hold(DT)
		check(s.foe==current and not s.live,id+" antes do corte")
		var first_step := -1.0
		for i in 43:
			if not d.hold(DT) and first_step<0.0:
				first_step = d._wipe
				s._tick(DT)
		check(absf(first_step-Diretor.FECHO)<=DT,id+" primeira pose sob a vinheta")
		if id=="fut_m":
			check(s.home[0].sk.get_child_count()==attachments,"luvas sem sobreposição")
		check(s.foe==next and s.live and d.estado=="",id+" retorno ao jogo")
		s.free()
		hud.free()
	print("Entrada das equipes · %d verificações, %d falhas" % [samples,bad])
	get_tree().quit(int(bad>0))
