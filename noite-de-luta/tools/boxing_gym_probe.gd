extends SceneTree
## godot --headless --path . --script res://tools/boxing_gym_probe.gd
const League := preload("res://scripts/systems/boxing_world.gd")
const Gym := preload("res://scripts/systems/boxing_gym.gd")
var checks := 0
var failures := 0
var path := "user://academia-%d.cpb" % Time.get_ticks_usec()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)


func _encode(snapshot: Dictionary) -> PackedByteArray:
	var bytes := var_to_bytes(snapshot)
	return "CPB1".to_ascii_buffer() + League._digest(bytes) + bytes


func _injury() -> void:
	var l := League.new()
	l.generate(7)
	l.choose(l.ladder[2][9])
	var g := l.gym
	var id := int(l.ladder[3][13])
	var f := l.w.fighter(id)
	_check(g.sign(l,id) and g.assign(l,id,"spar","forca"),"Dupla de treino")
	# Seleciona um sorteio de lesão sem fixar a sequência do gerador.
	var state := l.w.rng.state
	for i in 200:
		state = l.w.rng.state
		if l.w.rng.randi_range(1,100) <= Gym.injury_chance(0,4):
			break
	l.w.rng.state = state
	l.w.week += 4
	g.develop(l,l.w.week-4)
	_check(f.rest_until == l.w.week + 4 and g.cards[id].fatigue == 3,"Lesão individual")
	var power := f.a("forca")
	l.w.week += 4
	g.develop(l,l.w.week-4)
	_check(f.a("forca") == power and g.cards[id].fatigue == 2,"Repouso sem treino")
	_check(g.release(l,id),"Dispensa após lesão")
	l.w.week += Gym.RETURN_DELAY
	_check(g.sign(l,id) and g.cards[id].fatigue == 2,"Recontratação preserva a ficha")


func _initialize() -> void:
	_injury()
	var l := League.new()
	l.generate(78)
	l.choose(l.ladder[2][10])
	var g := l.gym
	var lead := l.player
	var second := int(l.ladder[6][13])
	var third := int(l.ladder[7][13])
	var fourth := int(l.ladder[0][13])
	var before := l.balance
	var price := Gym.price(l,second)
	_check(not g.sign(l,l.crowns[6]) and not g.sign(l,l.ladder[2][13]),"Conflito de interesses")
	_check(not g.sign(l,l.ladder[1][2]) and l.balance == before,"Limite financeiro")
	_check(g.sign(l,second) and l.balance == before - price and not g.sign(l,second),"Luvas cobradas uma vez")
	_check(g.sign(l,third) and g.sign(l,fourth) and not g.sign(l,l.ladder[1][13]),"Quatro vagas")
	_check(g.weekly() == 3 * Gym.BASE_FEE,"Custo do elenco")
	var snapshot := l.pack()
	_check(g.switch_to(l,second) and g.switch_to(l,lead) and snapshot == l.pack(),"Troca sem novo sorteio")
	_check(g.assign(l,second,"tour","manoplas") and g.assign(l,third,"work","pernas"),"Segundos")
	_check(g.assign(l,fourth,"spar","forca") and not g.assign(l,lead,"fraude","forca"),"Intensidade")
	var feet := l.w.fighter(third).a("movimentacao")
	var rival := int(l.options()[0])
	var prep := {"drill":"jab","plan":"pressao","finish":"hard","staff":"gym","policy":"coach"}
	before = l.balance
	var start := l.w.week
	_check(l.book(rival,"pernas","garantia","longo",prep),"Luta principal")
	_check(l.pending.gym_cost == g.weekly() * (l.pending.week-start),"Folha até a noite")
	snapshot = l.pack()
	_check(not g.switch_to(l,second) and not g.release(l,second) and not g.advance(l),"Agenda fechada")
	_check(not g.assign(l,second,"work","forca") and snapshot == l.pack(),"Plano fechado")
	_check(l.save(path) and l.restore(path,false) and l.gym.cards[second].program == "tour","Agenda persistente")
	var changed := l._snapshot().duplicate(true)
	changed.pending.gym_cost = 0
	_check(League._decode(_encode(changed)).is_empty(),"Folha inválida")
	var paid := l.finish(l.simulate(),[])
	var income := 0
	var fought := {}
	for row: Dictionary in l.archive:
		for id in [row.a,row.b]:
			_check(id not in fought and id not in [lead,third,fourth],"Conflito de agenda")
			fought[id] = true
		if row.a == second:
			income += row.commission
			row.commission += 1
			_check(League._decode(l.pack()).is_empty(),"Comissão adulterada")
			row.commission -= 1
			_check(l.open_match(row).run_all() == row.result,"Reprise do segundo")
	_check(income > 0 and l.balance == before + paid.net + income,"Comissão e líquido")
	_check(l.w.fighter(third).a("movimentacao") > feet and g.cards[fourth].fatigue > 0,"Treino individual")
	_check(g.cards[second].bouts == 1 and g.cards[third].bouts == 0,"Cartéis independentes")
	_check(g.switch_to(l,second) and l.carried_load() == g.cards[second].fatigue,"Desgaste individual")
	_check(g.switch_to(l,lead) and l.carried_load() == paid.fatigue,"Carga preservada")
	_check(l.save(path) and l.restore(path,false) and g.cards[second].income == income,"Contas persistentes")
	var load_before := int(g.cards[fourth].fatigue)
	g.assign(l,fourth,"rest","pernas")
	start = l.w.week
	before = l.balance
	_check(g.advance(l) and l.w.week == start + 4 and l.balance == before - g.wait_cost(),"Tempo e caixa compartilhados")
	_check(g.cards[fourth].fatigue < load_before and g.cards[second].bouts == 1,"Descanso")
	_check(not g.release(l,lead) and g.release(l,second) and not g.sign(l,second),"Dispensa sem recontratação imediata")
	_check(l.save(path) and l.restore(path,false) and g.cards[second].return_at == l.w.week+Gym.RETURN_DELAY,"Carência salva")
	changed = l._snapshot().duplicate(true)
	changed.gym.cards[lead].fatigue = 9
	_check(League._decode(_encode(changed)).is_empty(),"Ficha inválida")
	changed = l._snapshot().duplicate(true)
	changed.gym.cards[l.ladder[2][0]] = changed.gym.cards[lead]
	_check(League._decode(_encode(changed)).is_empty(),"Peso duplicado")
	changed = l._snapshot().duplicate(true)
	changed.erase("gym")
	_check(League._write(path,_encode(changed)) and l.restore(path,false),"Migração CPB1")
	_check(g.team() == [lead] and l.carried_load() == paid.fatigue and l.balance == changed.balance,"Primeira ficha")
	l.generate(17,true)
	l.choose(l.ladder[0][0])
	g = l.gym
	_check(g.sign(l,l.ladder[20][13]) and g.switch_to(l,l.ladder[20][13]),"Elenco no circuito ampliado")
	l._nominate(0,l.ladder[0][1])
	l.reigns[0].due = l.cycle
	_check(l.options().is_empty() and not g.advance(l) and not g.release(l,l.crowns[0]),"Defesa não pode ser evitada")
	_check(g.switch_to(l,l.crowns[0]) and l.options() == [l.ladder[0][1]],"Convocação")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Academia de boxe • %d verificações, %d falhas" % [checks,failures])
	quit(int(failures > 0))
