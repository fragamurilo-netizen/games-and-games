extends Node
## Exercita os solvers de passe em campo e quadra, inclusive com uma passada no meio de um quadro.
var bad := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		bad += 1
		print("FALHOU ",label)


class PassProbe extends TeamSport:
	var returned_to: Mover

	func _pass(_m: Mover, receiver: Mover, _lob := false) -> void:
		returned_to = receiver


func _return_pass() -> void:
	var s := PassProbe.new()
	s.hud = Hud.new()
	s.st = "jogo"
	s.kind = "basquete"
	var a := Mover.new(Athlete.new(), Vector3.ZERO)
	var b := Mover.new(Athlete.new(), Vector3(0,0,5))
	var defender := Mover.new(Athlete.new(), Vector3(0,0,4.2))
	a.data = {"s":0}
	b.data = {"s":0}
	defender.data = {"s":1}
	s.bp = Vector3(0,0,4)
	for variant in ["normal","desvio","rebatida","atraso"]:
		s.returned_to = null
		s.own = null
		s.last = a
		s.rcv = b
		Ctl.clear()
		Ctl._now = {"a":true}
		s._early_pass(b,Vector3.ZERO)
		check(not s.first_order.is_empty(), "ordem antes de receber")
		Ctl._now = {}
		if variant in ["desvio","rebatida"]:
			s.last = defender
			s.rcv = null
			if variant == "desvio":
				s._early_pass(b,Vector3.ZERO)
				check(s.first_order.is_empty(),"desvio cancela a ordem")
		s.t += 0.40 if variant=="atraso" else 0.11
		s.gain(b)
		s._early_pass(b,Vector3.ZERO)
		check((s.returned_to==a) == (variant=="normal"), "devolução após "+variant)
		check(s.first_order.is_empty(),"não repete a ordem")
	Ctl.clear()
	for m: Mover in [a,b,defender]:
		m.a.free()
	s.hud.free()
	s.free()


func _ready() -> void:
	_return_pass()
	var team := TeamSport.new()
	team._rules()
	var basket := Basket.new()
	basket.kind = "basquete"
	basket._rules()
	var origin_spin := Vector3(2,5,8)
	for cut in range(1,Grass.MOWING.size()):
		Grass.mowing = cut
		var turf := Grass.pitch(52)
		team.turf_drag = turf[4]
		var pass_v := TeamSport.ground_pass(12.0,false,team.turf_drag)
		var state := [Vector3(0,0.11,0), Vector3.FORWARD*pass_v.x]
		for k in 70:
			team._advance_ball(state,pass_v.y/70)
		check(absf(state[0].z+12.0)<0.02,"passe em "+str(cut))
	for frames in [30,60,120]:
		for h: float in [0.56,0.98,1.45,1.72]:
			for d: float in [2.2,3.0,5.5,8.2,9.6,12.6]:
				var duration := clampf(0.23+d/16.0,0.40,0.88)
				var pos := Vector3(0,h,0)
				var aim := Vector3(0,1.35,-d)
				basket.bspin = origin_spin
				var velocity := basket.floor_velocity(pos,aim,duration)
				check(basket.bspin == origin_spin,"giro alterado pelo cálculo")
				basket.bspin = Vector3.ZERO
				var flight := [pos,velocity]
				var hits := 0
				var n := ceili(duration * frames)
				for k in n:
					var prior: float = flight[1].y
					basket._advance_ball(flight,duration/n)
					if prior<0 and flight[1].y>0:
						hits += 1
				check(hits==1 and aim.distance_to(flight[0])<0.16,"picado %.2f m desde %.2f m a %d Hz · %s" % [d,h,frames,flight[0]])
	team.free()
	basket.free()
	print("Opções de passe: %d verificações, %d falhas" % [count,bad])
	get_tree().quit(int(bad>0))
