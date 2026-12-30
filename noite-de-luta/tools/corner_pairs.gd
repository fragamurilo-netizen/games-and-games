extends SceneTree
## godot --headless -s res://tools/corner_pairs.gd -- --out=/tmp/pares.csv --pairs=300
## A e B repetem o primeiro assalto. Abertas as duas janelas, muda só uma
## instrução do atleta 0. Mantemos os planos até o fim, inclusive o do rival.
const TESTS := {"distancia":[0,2], "postura":[0,2], "ritmo":[0,2], "combinacoes":[0,2],
	"alvo":[1,3], "jogo":[0,2], "por_cima":[0,1], "por_baixo":[0,1], "contra":[0,1], "base":[1,2]}
const HEADER := "par,semente,divisao,instrucao,ramo,valor,round,lado,perfil,oponente,segundos,em_pe_s,distancia,grade_s,clinch_s,solo_s,ritmo_min,tentativas,acertos,evitados,def_queda,tent_queda,quedas,reversoes,controle_s,ameacas,encaixes,desgaste,gas_final,cabeca,corpo,pernas,contras,dano,desfecho,vencedor"
var errors := 0


func _initialize() -> void:
	var path := "user://pares.csv"
	var count := 300
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			path = arg.trim_prefix("--out=")
		if arg.begins_with("--pairs="):
			count = maxi(1, int(arg.trim_prefix("--pairs=")))
	var csv := FileAccess.open(path, FileAccess.WRITE)
	if not csv:
		printerr("Sem acesso a ", path)
		quit(1)
		return
	csv.store_line(HEADER)
	var world := GameWorld.new()
	world.rng.seed = 209805
	var divisions := DataDB.divisions()
	var pair := 0
	var trial := 0
	while pair < count and trial < 5 * count:
		var div: Dictionary = divisions[trial % divisions.size()]
		var level := world.rng.randf_range(55.0, 83.0)
		var a := FighterGenerator.make(world, div.id, level)
		var b := FighterGenerator.make(world, div.id, level)
		var key := String(TESTS.keys()[pair % TESTS.size()])
		var number := 511003 + trial
		trial += 1
		var left := _simulate(a,b,number,key,0)
		if left.is_empty():
			continue # Sem intervalo não há intervenção possível.
		var right := _simulate(a,b,number,key,1)
		if right.is_empty() or left[0] != right[0] or left[1] != right[1]:
			printerr("Divergência anterior à intervenção ", number)
			errors += 1
			break
		for branch in 2:
			var run: Array = [left,right][branch]
			for row: Array in run:
				csv.store_csv_line(PackedStringArray([pair,number,div.id,key,branch,TESTS[key][branch]] + row))
		pair += 1
	csv.close()
	print("Pares completos ", pair, " · sem intervalo ", trial - pair, " · divergências ", errors)
	quit(0 if pair == count and errors == 0 else 1)


func _simulate(a: Fighter, b: Fighter, number: int, key: String, branch: int) -> Array:
	var e := FightEngine.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	e.setup(a,b,3,false,dice,{"narrate":false,"adjustments":true,"ko":DataDB.division(a.division).get("ko",1.0)})
	var profiles := [Archetype.of(a),Archetype.of(b)]
	var rows := []
	while not e.is_over():
		e.begin_round()
		var gas := [e.s[0].st,e.s[1].st]
		var range_time := 0.0
		var fence := 0.0
		var seconds := {"solto":0.0,"clinch":0.0,"chao":0.0}
		while e.round_live:
			var phase := e.pos
			var distance := e.dist
			var cage := e.cage
			var before := e.t
			var more := e.step_round()
			var dt := e.t - before
			seconds[phase] += dt
			if phase == "solto":
				range_time += dt * distance
			if cage:
				fence += dt
			if not more:
				break
		for i in 2:
			var own: Dictionary = e.round_stats.back()[i]
			var opp: Dictionary = e.round_stats.back()[1-i]
			rows.append([e.round_no,i,profiles[i],profiles[1-i],e.t,seconds.solto,
				range_time / seconds.solto if seconds.solto else "",fence,seconds.clinch,seconds.chao,
				60.0 * own.sig_att / maxf(e.t,0.001),own.sig_att,own.sig_land,opp.sig_att-opp.sig_land,opp.td_att-opp.td,
				own.td_att,own.td,own.rev,own.ctrl,own.sub_att,own.sub_lock,gas[i]-e.s[i].st,e.s[i].st,
				own.head,own.body,own.legs,own.counters,own.dmg,"",""])
		if not e.is_over():
			e.between_rounds()
		if e.round_no == 1:
			if e.finished:
				return []
			var change: Dictionary = e.plans[0].duplicate()
			change[key] = TESTS[key][branch]
			e.set_plan(0,change)
	var result := e.finalize()
	for i in 2:
		rows[-1-i][-2] = result.method
		rows[-1-i][-1] = result.winner
	return rows
