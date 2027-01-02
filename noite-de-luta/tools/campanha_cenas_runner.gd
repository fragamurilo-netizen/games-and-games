extends "res://tools/modos_cenas_runner.gd"
## Fotos da campanha em cada etapa, sem jogar as lutas: o motor da história anda sozinho até a fase pedida.
## --runner=campanha_cenas_runner --out=DIR --so=criar,abertura,propostas,treino,encarada,card,recap,capa,cartel,fim
const Run := preload("res://scripts/systems/campaign_run.gd")
const Night := preload("res://scripts/systems/fight_night.gd")

var _c: Variant


## Uma campanha com `wins` vitórias, parada na fase `phase`.
func _story(phase: String, wins := 0) -> void:
	Run.forget()
	var me: Fighter = Run.prospect(73, "M77", "boxe")
	me.first = "Caio"
	me.last = "Andrade"
	var run: Variant = Run.create(me, 73)
	for n in wins:
		_win(run)
	_walk(run, phase)
	run.save()
	_c = await _open("campaign")
	_c._show_page("run")
	_c._auto = false
	if _c._film != null:
		_c._film._auto = false
	await _frames(4)


## Anda até a fase sem passar por uma luta.
func _walk(run: Variant, phase: String) -> void:
	for step in 8:
		match String(run.state.phase):
			phase:
				return
			"offer":
				run.choose(0)
			"camp":
				run.train(0)
			"fight":
				_fight(run, 0)
			_:
				run.advance("heat")


func _fight(run: Variant, winner: int) -> void:
	var w: GameWorld = run.card_for()
	var b: Bout = w.bouts.values()[0]
	var e: FightEngine = Night.engine(w, b, false)
	var res := e.run_all()
	res["winner"] = winner
	if String(res.method) in ["EMP", "NC", "SR"]:
		res["method"] = "DU"
	Night.settle(w, b, e, res)
	run.record(w)


func _win(run: Variant) -> void:
	_walk(run, "fight")
	_fight(run, 0)
	_walk(run, "recap")
	run.advance()


func _capa() -> void:
	Run.forget()
	_c = await _open("campaign")
	await _snap("campanha-nova")
	await _story("offer", 2)
	_c._show_page("cover")
	await _frames(4)
	await _snap("campanha-em-curso")


func _criar() -> void:
	Run.forget()
	_c = await _open("campaign")
	_c._pick_seed = 73
	_c._regenerate()
	await _frames(4)
	await _snap("campanha-criar")


func _abertura() -> void:
	await _story("opening")
	await _snap("campanha-cena")
	_c._film._next()
	await _frames(20)
	await _snap("campanha-cena2")


func _propostas() -> void:
	await _story("offer", 2)
	await _snap("campanha-propostas")


func _treino() -> void:
	await _story("camp", 2)
	await _snap("campanha-treino")


func _encarada() -> void:
	await _story("weigh", 2)
	await _snap("campanha-encarada")
	_c._film._jump()
	await _frames(4)
	await _snap("campanha-resposta")


func _card() -> void:
	await _story("fight", 2)
	await _snap("campanha-card")


func _recap() -> void:
	await _story("recap", 3)
	await _snap("campanha-recap")


func _cartel() -> void:
	await _story("offer", 4)
	_c._archive()
	await _frames(4)
	await _snap("campanha-cartel")


func _fim() -> void:
	await _story("recap", 7)
	_c._run.advance()
	_c._show_page("credits")
	await _frames(4)
	await _snap("campanha-fim")
