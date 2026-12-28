extends Node
const Plan := preload("res://scripts/core/committee.gd")
var checks := 0
var failures := 0


func verify(value: bool, label: String) -> void:
	checks += 1
	if not value:
		if failures < 14:
			print("Falhou ",label)
		failures += 1


func _ready() -> void:
	Save.dry = true
	var game := {"pais":"BRA","sd":67303,"res":{},"dia":0}
	for e: Dictionary in DB.sports:
		var base := Roster.person(e,"BRA",game.sd)
		var normal := Roster.entrant(e,"BRA",game.sd)
		verify(base.semente == normal.semente and base.atr == normal.atr,e.id+" sem comitê")
		verify(Plan.assign(game,[e],e,1,2),e.id+" aplica")
		var selected := Plan.scheduled(game,e)
		var athlete := Roster.entrant(selected,"BRA",game.sd)
		verify(not e.has("plan") and athlete.semente != base.semente and athlete.workout == 2,e.id+" convocação")
		var fresh := Roster.person(e,"BRA",Plan.edition(game.sd,1))
		verify(athlete.cond.fadiga > fresh.cond.fadiga and athlete.atr != fresh.atr,e.id+" adaptação")
		var updated := athlete.duplicate(true)
		Plan.train(updated,2)
		verify(updated.atr == athlete.atr and updated.cond == athlete.cond,e.id+" dose única")
		verify(not Roster.entrant(selected,"ARG",game.sd).has("workout") and not Roster.entrant(selected,"BRA",game.sd+1).has("workout"),e.id+" isolamento")
		verify(Roster.make(selected,"BRA",game.sd)[0].semente == athlete.semente,e.id+" partida")
		var sim := Roster.simulate(selected,game.sd,"BRA").filter(func(r: Dictionary) -> bool: return r.p.eu)
		verify(sim.size() == 1 and sim[0].p.semente == athlete.semente and sim[0].p.atr == athlete.atr,e.id+" resultado automático")
		if e.id == "100m":
			var field := Percurso.inscritos(selected,"BRA",game.sd,32)
			verify(field[0].semente == athlete.semente and field[0].cond == athlete.cond,"classificatórias")
		if e.id == "fut_m":
			athlete.eu = true
			var team := Roster.mates(athlete,4,"equipe")
			for mate: Dictionary in team:
				verify(mate.workout == 2 and mate.cond.fadiga > 0.0,"treino da equipe")
	game.comite.clear()
	var es := DB.sports.slice(0,3)
	verify(Plan.assign(game,es,es[0],2,2) and Plan.assign(game,es,es[1],1,2),"duas sessões")
	verify(Plan.used(game,es)==6 and not Plan.assign(game,es,es[2],0,3),"teto")
	verify(Plan.assign(game,es,es[0],0,0) and Plan.used(game,es)==3,"devolver horas")
	verify(Plan.assign(game,es,es[2],2,4) and Plan.used(game,es)==5,"remanejamento")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(game))
	verify(Plan.plan(copy,es[2]) == Plan.plan(game,es[2]),"restaurar")
	copy.res[es[2].id] = {}
	verify(not Plan.assign(copy,es,es[2],0,0),"prova encerrada")
	var recovery := Roster.person(es[0],"BRA",game.sd)
	recovery.cond.lesao = 0.5
	recovery.cond.fadiga = 0.6
	Plan.train(recovery,3)
	verify(recovery.cond.lesao<0.5 and recovery.cond.fadiga<0.6,"recuperação")
	for pair: Array in [["andar",2.2],["corrida_leve",2.2],["corrida_leve",5.0],["corrida",5.0]]:
		var cycle: String = pair[0]
		for n in 120:
			cycle = Athlete.gait(float(pair[1])+0.09*cos(n*2.11),cycle)
			verify(cycle == pair[0],"troca de ritmo")
	verify(Athlete.gait(6.1,"andar") == "corrida" and Athlete.gait(0.0,"corrida") == "parado","aceleração e parada")
	_particles()
	print("Comitê e contato · %d verificações, %d falhas" % [checks,failures])
	get_tree().quit(int(failures > 0))


func _particles() -> void:
	var fx := Impacto.new()
	add_child(fx)
	var level := Gfx.level
	Gfx.level = Gfx.ALTA
	fx.monta("grama")
	fx._chuva = 1.0
	fx.solta(Vector3.ZERO,Vector3(4,1,2),1.0)
	verify(fx._wet.has(1.0) and fx._n.is_empty(),"respingos sem poeira")
	for frame in 180:
		fx._voa(1.0/60.0)
	verify(fx._wet.is_empty() and fx._p.is_empty() and fx._mm.visible_instance_count == 0,"repouso")
	Gfx.level = level
	fx.free()
