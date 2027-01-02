extends SceneTree
## godot --headless --script res://tools/sparring_probe.gd
## O treino de sparring sem tela: cada parceiro faz só o que o treino diz, ninguém se machuca de verdade no leve, quem bate
## recomeça, o técnico paga quem obedece e a ficha dos atletas não muda.
const Training := preload("res://scripts/systems/fight_training.gd")
const Strikes := preload("res://scripts/systems/direct_striking.gd")
const DT := 1.0 / 30.0
var _errors := 0
var _checks := 0
var _me: Fighter
var _mate: Fighter


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _engine(opts: Dictionary, seed_value: int) -> FightEngine:
	var e := Training.engine(Training.params(_me, _mate, opts), seed_value)
	e.begin_round()
	e.set_control(0)
	return e


## Joga até o gongo. "solta": golpes variados; "obedece": o que o técnico pede, na distância certa; "parado": nada.
func _play(e: FightEngine, how: String, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var next := 0.0
	while e.round_live:
		var act := ""
		var axis := Vector2.ZERO
		if how != "parado":
			if e.pos == "solto":
				axis.x = clampf(1.3 - e.direct_range, -1.0, 1.0)
			if e.t >= next and e.direct_ready() <= 0.0:
				next = e.t + (rng.randf_range(0.35, 1.3) if how == "solta" else 0.20)
				var acts := e.direct_actions(false)
				if how == "solta":
					act = acts[rng.randi() % acts.size()] if not acts.is_empty() else ""
					if e.pos == "solto" and not e.direct_threat.is_empty() and rng.randf() < 0.5:
						act = ["guarda", "esquiva"][rng.randi() % 2]
				else:
					act = _asked(e)
		e.direct_step(DT, axis, act)


const ANSWER := {"jab": "jab", "reto": "direto", "gancho": "gancho", "upper": "uppercut", "mao": "jab", "corpo": "direto_corpo", "perna": "chute_baixo",
	"chute": "chute_corpo", "contra": "direto", "checa": "checar", "defende": "guarda", "sai": "esquiva", "queda": "queda", "clinch": "clinch"}


func _asked(e: FightEngine) -> String:
	var c: RefCounted = e.spar.coach
	if c.state != "pede" or c.at >= c.steps.size():
		return ""
	var want := String(c.steps[c.at])
	if want in ["sai", "defende", "checa"]:
		return ANSWER[want] if not e.direct_threat.is_empty() else ""
	return want.substr(1) if want.begins_with("=") else String(ANSWER.get(want, ""))


func _contract() -> void:
	var p := Training.params(_me, _mate, {"behavior": "inventado", "round_s": 5.0, "rounds": 90, "intensity": 7.0, "level": 40})
	_expect(p.behavior == "livre" and p.round_s == 30.0 and p.rounds == 12 and p.intensity == 1.0 and p.level == 4, "opção fora da faixa não foi corrigida: %s" % p)
	var before := [_me.to_dict().hash(), _mate.to_dict().hash()]
	var e := _engine({"round_s": 60.0, "intensity": 0.6, "goals": [{"k": "jab", "n": 3}, {"k": "max_taken", "n": 4}]}, 9)
	_play(e, "solta", 9)
	_expect(before == [_me.to_dict().hash(), _mate.to_dict().hash()], "o treino mexeu na ficha dos atletas")
	_expect(e.doctor == null and e.hurt == null, "médico da luta apareceu no treino")
	var r: Dictionary = e.spar.report(e, true, 1, 60.0)
	for key: String in ["finished", "rounds", "seconds", "landed", "thrown", "blocked", "slipped", "takedowns", "control_s", "best_combo", "marks", "goals", "by", "taken", "level_end", "points", "calls"]:
		_expect(r.has(key), "o resumo saiu sem %s" % key)
	_expect(r.goals.size() == 2 and r.goals[0].t == "3 jabs", "metas erradas: %s" % [r.goals])
	_expect(r.landed[0] <= r.thrown[0] and r.landed[1] <= r.thrown[1], "mais acertos do que golpes")


func _partners() -> void:
	for key: String in Training.BEHAVIORS:
		var sheet: Dictionary = Training.BEHAVIORS[key]
		var strikes := 0
		var kicks := 0
		var wrong := {}
		var holds := 0
		var down := 0.0
		var right := 0.0
		var time := 0.0
		for n in 3:
			var e := _engine({"behavior": key, "intensity": 0.4, "round_s": 90.0, "adapt": true}, 300 + n)
			_expect(e.level == 2, "nível inicial errado")
			_play(e, "solta", n)
			time += e.t
			_expect(not e.finished, "%s: treino leve terminou em %s" % [key, e.result])
			_expect(absi(e.level - 2) <= 1, "%s: o nível saiu da faixa" % key)
			_expect(int(e.s[0].kd) + int(e.s[1].kd) == 0, "%s: alguém caiu no treino leve" % key)
			for b: Dictionary in e.beats:
				if b.type == "golpe" and int(b.side) == 1:
					var kind := Strikes.family(String(b.k))
					strikes += 1
					kicks += int(FightEngine.STRIKES[kind].skill == "chutes")
					if not e.spar.allows(kind) and b.get("pos", "solto") == "solto":
						wrong[kind] = int(wrong.get(kind, 0)) + 1
				elif b.type in ["queda", "clinch"] and int(b.side) == 1:
					holds += 1
			down += e.spar.control[0] + e.spar.control[1]
			right += e.spar.control[int(sheet.get("floor", 0))]
		_expect(wrong.is_empty(), "%s: o parceiro saiu do treino: %s" % [key, wrong])
		if float(sheet.pace) <= 0.0:
			_expect(strikes == 0, "%s: o parceiro bateu %d vezes" % [key, strikes])
		elif not sheet.has("floor"):
			_expect(strikes >= 8, "%s: o parceiro quase não bateu (%d)" % [key, strikes])
		if key == "chutes":
			_expect(kicks > strikes * 0.6, "chutes: só %d de %d" % [kicks, strikes])
		if sheet.has("holds"):
			_expect(holds >= 3, "%s: só %d tentativas" % [key, holds])
		if sheet.has("floor"):
			_expect(right > time * 0.6, "%s: %.0f s na posição de %.0f s" % [key, right, time])
		print("%-9s golpes %3d, chutes %3d, agarra %2d, no lugar %3.0f de %3.0f s" % [key, strikes, kicks, holds, right, time])


## Bater devolve os dois ao começo; o nocaute só existe no treino duro.
func _endings() -> void:
	for key: String in ["livre", "por_cima", "por_baixo"]:
		var e := _engine({"behavior": key, "intensity": 0.4}, 21)
		for n in 30:
			e.direct_step(DT, Vector2.ZERO, "")
		var was: int = e.spar.round_points
		e._finish(0, "FIN", "", {"sub": "mata_leao"})
		e.direct_step(DT, Vector2.ZERO, "")
		_expect(not e.finished and e.round_live and e.spar.taps[0] == 1, "%s: bater encerrou o treino" % key)
		_expect(e.spar.round_points > was, "%s: a finalização não valeu ponto" % key)
		_expect(e.pos == ("solto" if key == "livre" else "chao"), "%s: recomeçou em %s" % [key, e.pos])
		if key != "livre":
			_expect(e.top == (1 if key == "por_cima" else 0), "%s: recomeçou com o lado trocado" % key)
	var soft := _engine({"intensity": 0.5}, 5)
	soft._finish(1, "KO", "")
	_expect(not soft.finished, "nocaute no treino leve")
	var hard := _engine({"intensity": 1.0}, 5)
	hard._finish(1, "KO", "")
	_expect(hard.finished and hard.spar.report(hard, true, 1, 1.0).knockout, "o treino duro não terminou no nocaute")


func _rounds() -> void:
	var e := _engine({"round_s": 40.0, "rounds": 2, "intensity": 0.4}, 31)
	_play(e, "solta", 1)
	var first: int = e.spar.round_points
	var total: int = e.spar.points
	_expect(first > 0 and total == first, "pontos do 1º round: %d e %d" % [first, total])
	e.between_rounds()
	e.begin_round()
	e.set_control(0)
	_expect(e.round_no == 2 and e.spar.round_points == 0 and e.spar.points == total, "o 2º round não começou limpo")
	_play(e, "solta", 2)
	_expect(e.spar.points == total + e.spar.round_points, "a soma dos rounds não fecha")


## Ouvir o técnico rende mais do que ficar parado e mais do que soltar qualquer coisa.
func _coach() -> void:
	var got := {"obedece": [0, 0, 0], "solta": [0, 0, 0], "parado": [0, 0, 0]}
	for how: String in got:
		for n in 4:
			var e := _engine({"behavior": "defende", "intensity": 0.4, "round_s": 90.0}, 70 + n)
			_play(e, how, n)
			got[how][0] += e.spar.coach.done
			got[how][1] += e.spar.coach.asked
			got[how][2] += e.spar.points
	print("técnico (cumpridos, pedidos, pontos): ", got)
	_expect(got.obedece[1] >= 16, "o técnico pediu só %d vezes em 6 min" % got.obedece[1])
	_expect(got.obedece[0] > got.obedece[1] * 0.55, "quem obedece cumpriu só %d de %d" % [got.obedece[0], got.obedece[1]])
	_expect(got.obedece[0] > got.solta[0] and got.parado[0] == 0 and got.parado[2] == 0, "o técnico pagou quem não fez nada")


## O golpe afiado entra um pouco mais na luta jogada, e não existe na simulação.
func _honed() -> void:
	var e := _engine({"intensity": 0.5}, 3)
	_expect(e._honed(0, "jab") == 0.0, "golpe afiado sem treino")
	e.f[0].vida["fio"] = {"jab": 5.0}
	_expect(e._honed(0, "jab") == 1.0 and e._honed(0, "direto") == 0.0 and e._honed(1, "jab") == 0.0, "golpe afiado fora do lugar")
	e.set_control(-1)
	_expect(e._honed(0, "jab") == 0.0, "golpe afiado valeu na simulação")


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 41
	_me = FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "muay_thai")
	_mate = FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "wrestling")
	_me.id = 9001
	_mate.id = 9002
	_contract()
	_partners()
	_endings()
	_rounds()
	_coach()
	_honed()
	print("sparring: %d verificações, %d falhas" % [_checks, _errors])
	quit(mini(_errors, 1))
