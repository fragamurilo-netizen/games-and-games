extends SceneTree
## Ensaio das gotas em voo, das marcas na lona e da transferência por
## contato. Com janela também verifica os lotes 3D sob os três filtros.
const Effects := preload("res://scripts/ui/fight2d/arena_effects_3d.gd")
var failures := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha em ", what)


func _spray() -> Dictionary:
	return {"kind":"blood", "film":true, "seed":742, "x":0.34, "y":5.87, "depth":-0.46, "v":1.0,
		"pw":0.85, "angle":-0.52, "speed_k":1.08, "twist":0.28, "yaw":-0.18, "t":0.0}


func _run(stage: FightStage2D, steps: int) -> Dictionary:
	stage._fx = [_spray()]
	stage.stains.clear()
	for i in steps:
		stage._tick_fx(1.1 / steps)
	var landed := {}
	for mark: Dictionary in stage.stains:
		landed[mark.seed] = Vector4(mark.x, mark.depth, mark.w, mark.age)
	return landed


func _trajectory(stage: FightStage2D) -> void:
	var e := _spray()
	var once := _run(stage, 1)
	check(once.size() == FightStage2D._drop_count(e), "Toda gota chega ao solo uma vez")
	for steps in [22, 33, 66, 132]:
		var sampled := _run(stage, steps)
		check(sampled.size() == once.size(), "Quantidade de gotas com %d passos" % steps)
		for id: int in once:
			check(sampled.has(id) and Vector4(sampled[id]).distance_to(once[id]) < 0.0002,
				"Pouso e secagem da gota %d com %d passos" % [id, steps])
	for i in range(0, once.size() - 1, 2):
		check(FightStage2D._drop_delay(e, i) < FightStage2D._drop_delay(e, i + 1), "Separação de filamento")
		check(FightStage2D._drop_drag(e.seed, i) < FightStage2D._drop_drag(e.seed, i + 1), "Desaceleração da gota fina")
	e.v = -1.0
	stage._fx = [e]
	stage.stains.clear()
	stage._tick_fx(1.1)
	for mark: Dictionary in stage.stains:
		var left: Vector4 = once[mark.seed]
		check(absf(left.x + float(mark.x) - 2.0 * float(e.x)) < 0.0002 and is_equal_approx(left.y, mark.depth),
			"Reprise espelhada mantém o lado do leque")
	var point := FightStage2D._spray_depth(e, 0, 0.0, 0.3)
	check(absf(point - float(e.depth)) > 0.001, "Voo fora do plano em golpe vertical")
	var water := {"seed":41, "angle":-0.2, "pw":0.86, "v":1.0, "mat":true}
	for i in 12:
		var jet := FightStage2D._sweat_velocity(water, i, 0.55)
		var smaller := FightStage2D._sweat_velocity(water, i ^ 1, 0.2)
		check(jet.y < 0 and signf(jet.z) == signf(smaller.z), "Par de gotas de suor no mesmo lado da queda")


func _surface(stage: FightStage2D) -> void:
	var mark := {"age":0.05, "speed":0.0, "w":0.04, "fall":7.5}
	var plumb := FightStage2D._stain_state(mark)
	mark.cross = 4.0
	var fresh := FightStage2D._stain_state(mark)
	mark.age = 8.0
	var aged := FightStage2D._stain_state(mark)
	mark.w = 0.22
	var thick := FightStage2D._stain_state(mark)
	check(plumb.z < fresh.z and fresh.y > aged.y and thick.y > aged.y, "Ângulo e absorção segundo o volume")
	stage.stains.clear()
	stage._pool(0.2, 0.045, 0.4)
	var initial := float(stage.stains[0].w)
	stage._pool(0.21, 0.045, 0.4)
	check(stage.stains.size() == 1 and float(stage.stains[0].w) > initial, "Acúmulo no local")
	var old := stage._frame(1.0/60.0)
	for i in 2 * FightStage2D.STAIN_LIMIT:
		stage._spot(1.0,0.015,i,0.2)
	check(stage.stains.size() == FightStage2D.STAIN_LIMIT and stage.stains[0].get("pool",false), "Limite e retenção da poça")
	stage._restore_damage(old)
	check(stage.stains.size() == 1 and stage.stains[0].get("pool",false), "Piso recuperado na reprise")


func _replay(stage: FightStage2D) -> void:
	stage.stains.clear()
	stage._fx = [{"kind":"drip", "seed":95, "y":5.4, "x":1.3, "vx":0.5, "vy":0.4, "pw":0.55, "t":0.0}]
	var t := FightStage2D._landing_time(Vector2(0.5,0.4), 5.4, 0.0, 1.0, 0.83)
	stage._tick_fx(t - 0.012)
	var a := stage._frame(0.0)
	stage._tick_fx(0.032)
	var b := stage._frame(0.032)
	b.at = float(a.at) + 0.032
	stage._apply_frame(a,b,0.25)
	check(stage.stains.is_empty(), "Sem marca antes do pouso")
	stage._apply_frame(a,b,0.75)
	check(stage.stains.size() == 1 and absf(stage.stains[0].age - 0.012) < 0.0001, "Pouso entre quadros da reprise")
	check(a.stains.is_empty() and b.stains.size() == 1, "Gravação original intacta")
	stage._apply_frame(a,b,0.75,true,0.0)
	check(stage.stains.size() == 1 and is_equal_approx(stage.stains[0].x, -b.stains[0].x), "Pouso espelhado")


func _profiles(stage: FightStage2D) -> void:
	var host := Node3D.new()
	var effects := Effects.new()
	effects.setup(host)
	var event := _spray()
	event.t = 0.102
	var mist := {"kind":"sweat", "water":0.86, "seed":88, "x":1.0, "y":6.0, "pw":0.72, "v":1, "t":0.071}
	for setting in [0,1,2]:
		AppSettings.injuries = setting
		effects.frame([event,mist],stage.stains)
		if DisplayServer.get_name() != "headless":
			check((effects._red.visible_instance_count > 0) == (setting == 0), "Filtro de sangue em voo")
			check((effects._floor.visible_instance_count > 0) == (setting == 0), "Filtro no piso")
			check(effects._water.visible_instance_count > 0, "Suor preservado")
		if setting != 0:
			stage._fx = [_spray()]
			stage._tick_fx(1.1)
			check(stage.stains.size() == 1, "Filtro no pouso")
	AppSettings.injuries = 0
	host.free()


func _contact(stage: FightStage2D, cut: float, landed: bool) -> void:
	stage.intro = false
	stage._start({"type":"golpe", "k":"direto", "z":"head", "r":1, "t":24.3, "side":0, "pos":"solto",
		"g":"", "top":-1, "cage":false, "dist":1, "hit":landed, "dmg":0.84, "bleed":[0.0,0.74], "cut":[0.0,cut]})
	var at := FightStage2D._contact_time("direto")
	for i in 14:
		stage._act.p = at * float(i + 1) / 14.0
		stage._animate(1.0/60.0)
	stage._impact()
	var stained := stage._fx.any(func(f: Dictionary) -> bool: return f.kind == "blood")
	check(stained == (cut > 0.0 and landed), "Sangue exige corte e contato")
	check((stage.rigs[0].glove_blood > 0.0) == stained, "Transferência só no toque")
	if stained:
		var transfer := float(stage.rigs[0].glove_blood)
		stage._between = true
		stage._tick_fx(1.0)
		check(stage.rigs[0].glove_blood < transfer, "Limpeza no intervalo")
		stage._between = false


func _runoff() -> void:
	var jump := Rig2D.BodyWear.new()
	var live := Rig2D.BodyWear.new()
	jump.tick(14.0, 0.45, false)
	for i in 840:
		live.tick(1.0/60.0, 0.45, false)
	check(jump.blood.distance_to(live.blood) < 0.0003 and jump.blood.z == 0.0, "Descida até o peito no avanço rápido")
	jump.tick(24.0, 0.45, false)
	for i in 1440:
		live.tick(1.0/60.0, 0.45, false)
	check(jump.blood.distance_to(live.blood) < 0.0003 and jump.blood.z > 0.0, "Absorção posterior no calção")
	var cloth := jump.blood.z
	jump.tick(14.0, 0.0, true)
	for i in 840:
		live.tick(1.0/60.0, 0.0, true)
	check(jump.blood.distance_to(live.blood) < 0.0003 and jump.blood.z == cloth, "Limpeza sem apagar o tecido")


## A gota de quem está por cima atinge o oponente, ou a lona se
## houver folga em profundidade. Inclui a reprodução espelhada.
func _transfer(stage: FightStage2D) -> void:
	var target: Rig2D = stage.rigs[1]
	var a := stage._torso_volume(target).affine_inverse()
	var point := a * Vector3(.36,0.,-.22)
	var drop := {"kind":"drip","t":0.,"x":point.x,"y":-point.y + 2.6,"vx":0.,"vy":.2,
		"depth":point.z,"source_side":0,"pw":.75,"seed":19}
	var hit := Vector4.ZERO
	for steps: int in [1,30,60,120]:
		stage._fx = [drop.duplicate()]
		target.wear.clear()
		stage.stains.clear()
		var start := stage._frame(0.)
		for i in steps:
			stage._tick_fx(1./steps)
		check(int(stage._fx[0].get("caught",0)) == 1 and stage.stains.is_empty(), "Sem pouso duplicado")
		check(target.wear.prints.size() == 1, "Uma marca no adversário a %d passos" % steps)
		if target.wear.prints.size() != 1:
			continue
		var mark := target.wear.prints[0]
		if steps == 1:
			hit = mark
		check(mark.distance_to(hit) < .01, "Ponto de contato estável")
		check(target.wear.print_ages[0] > .5, "Secagem depois da queda")
		var end := stage._frame(1.)
		end.at = float(start.at) + 1.
		for mirror: bool in [false,true]:
			stage._apply_frame(start,end,.01,mirror,0.)
			check(target.wear.prints.is_empty(), "Sem marca antecipada")
			stage._apply_frame(start,end,.79,mirror,0.)
			check(target.wear.prints.size() == 1 and stage.stains.is_empty(), "Reprise entre quadros")
		stage._apply_frame(end)
		target.wear.deposit(Vector3(mark.x,mark.y,mark.z),.31)
		check(target.wear.prints.size() == 1 and target.wear.prints[0].w > mark.w, "Contato sobre o mesmo ponto")
		stage._apply_frame(end)
		check(target.wear.prints[0] == mark, "Gravação independente")
		target.wear.tick(45.,0.,false)
		check(target.wear.print_ages[0] > 45., "O depósito envelhece na pele")
		target.wear.tick(20.,0.,true)
		check(target.wear.prints.is_empty(), "Limpeza no canto")
	stage._fx = [drop.duplicate()]
	stage._fx[0].depth += 2.5
	stage._tick_fx(.98)
	check(stage.stains.size()==1 and target.wear.prints.is_empty(), "Passa ao lado em profundidade")
	stage.stains.clear()
	for mode in [1,2]:
		AppSettings.injuries = mode
		stage._fx = [drop.duplicate()]
		stage._tick_fx(.98)
		check(stage.stains.is_empty() and target.wear.prints.is_empty(), "Filtros sem depósito")
	AppSettings.injuries = 0
	target.wear.deposit(Vector3.RIGHT,.23)
	target.wear.restore(target.wear.snapshot().slice(0,3))
	check(target.wear.prints.is_empty(), "Quadro antigo sem depósito")


func _soles(stage: FightStage2D) -> void:
	stage.stains.clear()
	stage._fx.clear()
	stage._clear_supports()
	stage._canvas_pads.resize(8)
	stage._canvas_pads.fill(Vector2.INF)
	stage._spot(.1,.21,499,0.,.14)
	var center := Vector2(.1,.14)
	stage._canvas_pad(0,center,.21)
	stage._canvas_pad(0,center,.21)
	check(stage.stains.size() == 1 and stage._sole_load == Vector4.ZERO, "Pé parado não multiplica o pigmento")
	stage._canvas_pad(0,Vector2.INF,.21)
	check(stage._sole_load.x > .5 and stage.stains[0].w < .21, "Transfere uma fração da área úmida")
	stage._canvas_pad(4,Vector2.ONE,.21)
	stage._canvas_pad(0,center + Vector2(.06,0.),.21)
	check(stage.stains.size() == 1, "Sem cópia no outro atleta nem no mesmo apoio")
	stage._canvas_pad(0,Vector2.INF,.21)
	stage._canvas_pad(0,Vector2(.92,.27),.21,Vector2(1.,-.3))
	stage._canvas_pad(0,Vector2.INF,.21)
	var old := stage._frame(0.)
	stage._canvas_pad(0,Vector2(1.7,.08),.21)
	check(stage.stains.size() == 3 and stage.stains[1].load > stage.stains[2].load, "Marca residual menor no passo seguinte")
	stage._apply_frame(old,{},0.,true,0.)
	check(stage.stains.size() == 2 and stage.stains[1].sole.x < 0. and old.stains[1].sole.x > 0.,
		"Reprise espelha o apoio sem alterar o quadro original")
	stage._canvas_pads.resize(8)
	stage._canvas_pads.fill(Vector2.INF)
	stage._canvas_pad(0,Vector2(-.92,.27),.21)
	stage._canvas_pad(0,Vector2.INF,.21)
	check(stage._sole_load == Vector4.ZERO, "Uma impressão não gera novas impressões")
	stage._age_floor(50.)
	stage._canvas_pad(0,Vector2(-.1,.14),.21)
	stage._canvas_pad(0,Vector2.INF,.21)
	check(stage._sole_load == Vector4.ZERO, "Marca seca não transfere")
	for mode in [1,2]:
		stage._sole_load = Vector4.ONE
		AppSettings.injuries = mode
		stage._canvas_contact(.05,true)
		check(stage._sole_load == Vector4.ZERO, "Filtro descarta o pigmento pendente")
	AppSettings.injuries = 0
	var opp: Rig2D = stage.rigs[1]
	opp.wear.clear()
	var inverse := stage._torso_volume(opp).affine_inverse()
	var wet := stage._wet_contact(opp,inverse * Vector3(.81,.48,-.21),.16)
	check(wet > .8 and opp.wear.prints.size() == 1 and opp.wear.prints[0].z < 0., "Projeção no lado de contato da pele")
	var gap := stage._wet_contact(opp,inverse * Vector3(.81,.48,2.7),.16)
	check(gap == 0. and opp.wear.prints.size() == 1, "Sem transferência no clinch afastado")
	opp.wear.clear()


func _threads() -> void:
	var event := _spray()
	var age := .017
	var pos := FightStage2D._flight(FightStage2D._drop_velocity(event,0),age,FightStage2D._drop_drag(event.seed,0))
	var head := Vector3(pos.x,pos.y,FightStage2D._spray_depth(event,0,pos.x,age))
	var link := FightStage2D._film_link(event,0,age,head)
	check(link.w > 0. and link.w <= 1., "Ponte entre gotas do mesmo jato")
	check(FightStage2D._film_link(event,0,.18,head) == Vector4.ZERO, "Ruptura da ponte")
	event.caught = 2
	check(FightStage2D._film_link(event,0,age,head) == Vector4.ZERO, "Sem fio preso à gota absorvida")
	var host := Node3D.new()
	var effects := Effects.new()
	effects.setup(host)
	effects._level = 2
	event.caught = 0
	event.t = age
	var events := [event]
	events.resize(12)
	events.fill(event)
	effects.frame(events,[])
	if DisplayServer.get_name() != "headless":
		check(effects._red.visible_instance_count <= Effects.BLOOD_LIMIT, "Orçamento de gotas e filamentos")
		effects.frame([event],[])
		var full := effects._red.visible_instance_count
		AppSettings.reduce_motion = true
		effects.frame([event],[])
		check(effects._red.visible_instance_count < full and effects._red.visible_instance_count > 0,
			"Movimento reduzido mantém somente as trajetórias de pouso")
		AppSettings.reduce_motion = false
	host.free()


func _initialize() -> void:
	var setting := AppSettings.injuries
	var reduce := AppSettings.reduce_motion
	AppSettings.injuries = 0
	AppSettings.reduce_motion = false
	var world := GameWorld.new()
	world.rng.seed = 121
	var a := FighterGenerator.make(world, "M70", 70, 28)
	var b := FighterGenerator.make(world, "M70", 70, 28)
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	_runoff()
	_trajectory(stage)
	_surface(stage)
	_replay(stage)
	_profiles(stage)
	_transfer(stage)
	_soles(stage)
	_threads()
	stage._drip_t[0] = 0.9
	stage._best = {"at": 1.3}
	stage._reel.append(stage._best)
	stage._record_tick = 0.015
	stage._replayed = true
	stage.setup(world, a, b)
	check(stage.stains.is_empty() and stage._fx.is_empty() and stage._drip_t[0] == 0.0, "Outra luta recebe piso limpo")
	check(stage._best.is_empty() and stage._reel.is_empty() and not stage._replayed and stage._record_tick == 0.0,
		"Outra luta inicia sem destaques nem frações de tempo da anterior")
	stage.free()
	for sample: Array in [[0.0,true],[0.55,false],[0.55,true]]:
		stage = FightStage2D.new()
		stage.setup(world,a,b)
		_contact(stage, sample[0], sample[1])
		stage.free()
	AppSettings.injuries = setting
	AppSettings.reduce_motion = reduce
	print("Gotas, lona e transferência em ", DisplayServer.get_name(), " – ", checks, " verificações, falhas ", failures)
	quit(int(failures > 0))
