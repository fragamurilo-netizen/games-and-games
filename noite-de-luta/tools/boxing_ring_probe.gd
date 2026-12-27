extends SceneTree
## godot --headless --script res://tools/boxing_ring_probe.gd
## Repete a mesma dupla e a mesma semente, alterando uma só instrução.
const Match := preload("res://scripts/systems/boxing_match.gd")
const League := preload("res://scripts/systems/boxing_world.gd")
const N := 80
const NEUTRAL := "equilibrado|movel|regular|folego"
var missed := 0
var tests := 0
var a: Fighter
var b: Fighter


func _expect(ok: bool, reason: String) -> void:
	tests += 1
	if not ok:
		missed += 1
		if missed < 8:
			push_error(reason)


func _boxer(left: bool) -> Fighter:
	var f := Fighter.new()
	f.base = "boxe"
	f.sex = "m"
	f.southpaw = left
	f.look.bx_style = "equilibrado"
	f.reach_cm = 178
	f.natural_kg = 70.0
	for k in Fighter.ATTRS:
		f.attrs[k] = 75.0
	return f


func _start(k: int, record := false, rounds := 1):
	var e := Match.new()
	e.setup(a,b,rounds,k,{"corner":true,"pro":true,"record":record})
	return e


func _batch(ix: int, option: String) -> Dictionary:
	var order := Match.orders(NEUTRAL)
	order[ix] = option
	var key := Match.command(order[0],order[1],order[2],order[3],order[4],order[5],order[6],order[7])
	_expect(Match.orders(key) == order, "Persistência da ordem " + key)
	var totals := {}
	for k in N:
		var e = _start(k+400)
		var rd: Dictionary = e.run_round(key,NEUTRAL)
		var s: Dictionary = rd.stats[0]
		var other: Dictionary = rd.stats[1]
		_expect(s.power_att + s.jab_att == s.thrown and s.power_hit + s.jab_hit == s.landed, "Divisão por família")
		_expect(s.landed + other.slip + other.block + other.parry == s.thrown, "Cada mão só tem um desfecho")
		_expect(s.body_att >= s.body and s.ropes + other.ropes <= rd.limit + 1, "Alvos e cordas")
		for field in s:
			totals[field] = totals.get(field,0) + s[field]
		totals["held"] = float(totals.get("held",0)) + other.ropes
		totals["gas"] = float(totals.get("gas",0)) + rd.stamina[0]
	print("%-9s • jab %d • corpo %d • giro %d • finta %d • preso %d s • clinche %d • mão %.3f • fôlego %.1f%%" % [option,totals.jabs,totals.body_att,totals.pivots,totals.feints,totals.held,totals.clinches,totals.power/totals.landed,totals.gas*100.0/N])
	return totals


func _strategy() -> void:
	var base := _batch(4,"livre")
	_expect(_batch(4,"duplo").jabs > base.jabs * 1.2,"Jab dobrado")
	_expect(_batch(4,"tronco").body_att > base.body_att * 1.2,"Entrada no tronco")
	_expect(_batch(4,"isca").feints > base.feints * 1.5,"Mais fintas")
	_expect(_batch(5,"pivo").pivots > base.pivots * 1.4,"Passo lateral")
	_expect(_batch(5,"cerco").held > base.held * 1.1,"Cortar o ringue prende o rival")
	_expect(_batch(5,"amarrar").clinches > base.clinches * 1.4,"Trava na curta")
	var touch := _batch(7,"toque")
	var force := _batch(7,"peso")
	_expect(touch.power / touch.landed < force.power / force.landed and touch.gas > force.gas,"Força e gasto")
	var finish := _batch(6,"roubar")
	_expect(finish.rush > 0 and finish.thrown > base.thrown, "Arrancada")
	var e = _start(300)
	e._ring.start(e._pair,Match.orders(NEUTRAL + "|livre|livre|salvar|livre"),Match.orders(NEUTRAL + "|livre|livre|ferir|livre"))
	e._ring.situation(e._pair,145.0)
	_expect(not e._ring.survival[0] and not e._ring.pressure[1],"Sem gatilho imaginário")
	e._pair[0].shock = 0.55
	e._ring.situation(e._pair,140.0)
	_expect(e._ring.survival[0] and e._ring.pressure[1],"Um sobrevive e outro ataca")
	e._pair[0].shock = 0.0
	e._ring.situation(e._pair,133.0)
	_expect(not e._ring.survival[0] and not e._ring.pressure[1],"Fim do risco")


func _film() -> void:
	var refs := {}
	var profiles := {}
	var shots := 0
	for k in 24:
		var e = _start(k,true,6)
		refs[e.referee_name()] = 1
		for name: String in e.judge_names():
			profiles[name] = 1
		var orders := []
		var tape := []
		while e.result.is_empty():
			var advice: Dictionary = e.suggest(1)
			var original: Array = e.cards.duplicate(true)
			e.cards[0] = [100,0]
			_expect(e.suggest(1) == advice,"Canto sem acesso aos cartões")
			e.cards = original
			var rd: Dictionary = e.run_round()
			_expect(rd.plans[1] == advice.order, "Ordem fechada antes da troca")
			tape.append(rd)
			orders.append(rd.plans)
			var landed := [0,0]
			for event: Dictionary in rd.beats:
				if event.type != "golpe":
					continue
				shots += 1
				landed[event.side] += int(event.hit)
				_expect(FightEngine.STRIKES[event.k].skill == "maos" and event.z in ["head","body"], "Golpe legal")
				_expect(event.stats[event.side].landed == landed[event.side], "Placar no instante do contato")
		var replay = _start(k,true,6)
		_expect(replay.replay(orders) == tape and e.result == replay.result, "Mesma luta na televisão")
		var sim = _start(k,false,6)
		_expect(sim.run_all() == e.result, "Sem desvio ao pular a luta")
	_expect(refs.size() == 3 and profiles.size() == 6, "Diversidade de oficiais")
	print("24 lutas, %d golpes, %d perfis de árbitro e %d de jurados" % [shots,refs.size(),profiles.size()])


func _world() -> void:
	var l := League.new()
	l.generate(117)
	l.choose(l.ladder[1][10])
	var before := l.ladder.duplicate(true)
	_expect(l.expand() and not l.expand() and l.ladder.slice(0,8)==before,"Ampliação preserva ranking")
	_expect(l.w.fighters.size()==294 and l.ladder.size()==21, "21 pesos")
	for d: int in l.divisions_by_weight():
		var f := l.w.fighter(l.ladder[d][0])
		_expect(f.is_female() == (l.DIVISIONS[d][3]==10) and l.div_of(f.id) == d,"Divisão e regulamento")
		_expect(l.quote(f.id,l.ladder[d][1]).rounds == l.DIVISIONS[d][3],"Duração da disputa")
	var file := "user://teste-21-%d.cpb" % Time.get_ticks_usec()
	_expect(l.book(l.options()[0],"manoplas") and l.pending.pro, "Luta nova")
	var engine = l.open_match(l.pending)
	var advanced := Match.command("corpo","fechada","regular","gelo","tronco","pivo","ferir","peso")
	var rd: Dictionary = engine.run_round(advanced,"")
	l.pending.plans = [rd.plans]
	_expect(l.save(file) and l.restore(file,false) and l.pending.plans[0][0]==advanced,"Retomada mundial com oito ordens")
	var outcome := l.simulate(l.pending.plans)
	l.finish(outcome,l.pending.plans)
	var order := League.Record.leaders(l,false)
	var champions := League.Record.hall(l)
	_expect(l.archive.size()==42 and l.save(file) and l.restore(file,false),"42 lutas do circuito")
	_expect(League.Record.leaders(l,false) == order and League.Record.hall(l) == champions,"Pontuação e reinados após leitura")
	for f: Fighter in l.w.fighters.values():
		_expect(f.rating == snappedf(f.rating,0.01),"Pontuação com a precisão da ficha")
	for row: Dictionary in l.archive + l.journal:
		var film = l.open_match(row)
		film.replay(row.plans)
		_expect(film.result == row.result, "Resultados do circuito mundial")
	for ext in ["",".bak"]:
		if FileAccess.file_exists(file+ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file+ext))


## --temporada valida as posições imediatamente antes e depois de cada
## gravação, inclusive nos pontos que ficam perto do empate por arredondamento.
func _season() -> void:
	var l := League.new()
	l.generate(531,true)
	l.choose(l.ladder[15][11])
	var file := "user://temporada-%d.cpb" % Time.get_ticks_usec()
	var methods := {}
	var fights := 0
	var shots := 0
	var landed := 0
	var rounds := 0
	var downs := 0
	var medical := 0
	for i in 30:
		var rivals := l.options()
		if rivals.is_empty() or not l.book(rivals[0],"manoplas","garantia","normal"):
			_expect(false, "Calendário bloqueado na noite %d" % (i+1))
			break
		var row := l.finish(l.simulate(),[])
		_expect(not row.is_empty(),"Liquidação da bolsa")
		for event: Dictionary in l.archive + [row]:
			var outcome: Dictionary = event.result
			methods[outcome.method] = methods.get(outcome.method,0) + 1
			fights += 1
			_expect(event.a != event.b, "Confronto entre atletas diferentes")
			rounds += outcome.round
			for stat: Dictionary in outcome.stats:
				shots += stat.thrown
				landed += stat.landed
				downs += stat.kd
			medical += int(outcome.medical)
		var copy := League.new()
		if not l.save(file) or not copy.restore(file,false):
			_expect(false, "Ler o arquivo gravado na noite %d" % (i+1))
			break
		_expect(copy.w.fighters.size() == 294, "Reposição de atletas")
		_expect(l.legacy == copy.legacy and League.Record.hall(copy) == League.Record.hall(l),"Reinados")
		for women in [true,false]:
			_expect(League.Record.leaders(copy,women) == League.Record.leaders(l,women),"Peso por peso na noite %d" % (i+1))
		var form := League.Record.measure(l,l.player)
		_expect(not form.is_empty() and form == League.Record.measure(copy,copy.player),"Histórico do atleta")
		l = copy
		if (i+1) % 5 == 0:
			print("%d noites • %d semanas • %d lutas • %d reinados encerrados • %d bytes" % [i+1,l.w.week,fights,l.legacy.size(),l.pack().size()])
	_expect(not l.legacy.is_empty() and fights == 1290,"30 noites completas")
	print("Métodos ",methods," • golpes ",landed,"/",shots," • rounds ",rounds," • knockdowns ",downs," • interrupções médicas ",medical)
	for ext in ["",".bak",".tmp"]:
		if FileAccess.file_exists(file + ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file + ext))


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	a = _boxer(false)
	b = _boxer(true)
	_expect(not Match.valid_plan(NEUTRAL+"|peso",true) and not Match.valid_plan(NEUTRAL+"|duplo|pivo|ferir|forte",true), "Rejeitar plano incompleto ou desconhecido")
	for suffix: String in ["@0.sair","@01.baixo","@180.cortar","@9.baixo@10.sair","@2.duplo","@1.5.pare"]:
		_expect(not Match.valid_plan(NEUTRAL+suffix,true),"Instrução indevida "+suffix)
	_strategy()
	_film()
	_world()
	if "--temporada" in OS.get_cmdline_user_args():
		_season()
	print("Boxe profissional • %d verificações • %d falhas" % [tests,missed])
	quit(int(missed>0))
