extends SceneTree
## Registro de produção, comparação de modo rápido e transmissão, desvio no
## intervalo, aparência histórica, recompensas e orçamento das fitas longas.
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Recording := preload("res://scripts/systems/bout_recording.gd")
var failures := 0

class Witness extends "res://scripts/systems/fight_reel.gd":
	var actions := []
	func record(e, kind: String, side: int, data: Dictionary) -> void:
		super.record(e, kind, side, data)
		if kind not in ["round", "fim_round", "estudo", "aviso"]:
			actions.append([e.round_no, e.t, kind, side, e.pos, e.gpos, e.top, e.cage, e.space, e.dist,
				e.s[0].st, e.s[1].st, data.duplicate(true)])


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHA ", label)
	else:
		print("OK ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := Duel.create()
	var b: Bout = w.bouts.values()[0]
	var gold: Array
	var a: Fighter = w.fighter(b.a)
	var model := RealPhotos.model_look(a, w).duplicate(true)
	var wkit := Wardrobe.fight_kit(w, a)
	var age := w.age_of(a)
	# Os golpes mudam a luta; a guarda e a entrada, só a imagem.
	for kind: String in ["movimento", "noite"]:
		Workshop.put_on(kind, a, Workshop.presets(kind)[1].dados)
	var own := Workshop.card_of(a)
	for broadcast in [false,true]:
		var e := Night.engine(w,b,broadcast)
		var witness := Witness.new()
		e.reel = witness
		Duel.prepare(e)
		var result := e.run_all()
		var state := [result,e.cards,e.round_stats,e.round_damage,e.t,e.rng.state,witness.actions]
		if not broadcast:
			gold = state
			continue
		_check(state == gold, "Modo rápido e transmissão · %d ações e mesmos cartões, relógio, dano e estado do RNG" % witness.actions.size())
		Night.settle(w,b,e,result)
		var saved := JSON.stringify(b.to_dict())
		Night.settle(w,b,e,{"method":"SR","winner":-1})
		_check(JSON.stringify(b.to_dict()) == saved, "Resultado fechado é idempotente")
		var restored := Bout.from_dict(JSON.parse_string(saved))
		var tape := Recording.unpack(restored.result.get("tape"))
		_check(tape == e.beats and not tape.is_empty(),"Fita no JSON · %d lances · %d bytes em texto" % [tape.size(), saved.length()])
		for k in tape.size():
			var selection := Recording.clip(tape,k)
			if selection.is_empty() or selection.back().id != k+1 or selection.size() > 6 or selection[0].r != tape[k].r:
				_check(false,"Busca por identificação do lance " + str(k))
				break
		for path in OS.get_cmdline_user_args():
			if path.begins_with("--json="):
				var file := FileAccess.open(path.trim_prefix("--json="),FileAccess.WRITE)
				file.store_string(JSON.stringify({"seed":w.seed,"names":[a.display_name(),w.fighter(b.b).display_name()],"beats":tape,"result":result}))
		w.week += 3*52
		Workshop.set_card(a, {})
		a.look["hs"] = 17
		a.look["bd"] = 7
		a.team_id = 73
		a.division = "M84"
		a.natural_kg += 8
		var old := Recording.fighters(w,restored)[0]
		_check(old != a and old.replay_look == model and old.replay_kit == wkit and w.age_of(old) == age and old.division == "M77" and old.team_id != 73, "Aparência e kit de três temporadas atrás")
		_check(not own.is_empty() and Workshop.card_of(old) == own and Workshop.card_of(a).is_empty(), "A guarda e a entrada da Oficina como eram naquela noite")
		restored.drop_diagnostics()
		_check(not restored.to_dict().res.has("tape") and not restored.reel.is_empty() and restored.result.has("rcards"), "Tirar análise longa preserva fita curta e cartões")
		restored.result.erase("cast")
		_check(Recording.fighters(w,restored)[0] == a and Recording.unpack(null).is_empty(), "Fallback das carreiras antigas")
	_branches()
	_settle_once()
	print("FALHAS ", failures)
	quit(int(failures != 0))


func _branches() -> void:
	var first: Array
	var previous_round: Array
	for pace in [0, 2]:
		var w := Duel.create()
		var e := Night.engine(w,w.bouts.values()[0])
		Duel.prepare(e)
		e.run_round()
		e.between_rounds()
		var advice := e.apply_corner(0)
		e.apply_corner(1)
		var ids := FightStudy.examples(e,0,advice.evidence)
		_check(not ids.is_empty() and e.beats[ids.front()].r == 1, "O córner encontra a evidência do primeiro round")
		var change: Dictionary = e.plans[0].duplicate()
		change.ritmo = pace
		e.set_plan(0,change)
		var checkpoint := [e.beats.duplicate(true), e.rng.state]
		e.run_round()
		print("INTERVALO ",[pace,advice.tip,ids,e.round_stats[1][0].sig_att,e.round_stats[1][1].sig_att])
		if pace == 0:
			first = checkpoint
			previous_round = e.round_stats[1]
		else:
			_check(first == checkpoint and previous_round != e.round_stats[1], "Mesmo intervalo, planos distintos e efeito no segundo round")


func _ledger(w: GameWorld,b: Bout) -> String:
	return JSON.stringify([w.user_team().ledger,w.user_team().balance,w.rankings,w.fighter(b.a).record,w.fighter(b.b).record,
		w.fighter(b.a).history,w.fighter(b.b).history,w.rng.state,b.result,b.reel])


func _settle_once() -> void:
	var raw := FileAccess.get_file_as_bytes("res://tests/saves/3.99.0-empresario-26sem.json.gz")
	var json := raw.decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP)
	var unpacked: Dictionary = preload("res://scripts/autoload/game_manager.gd").decode(json)
	var w := GameWorld.from_dict(unpacked.data if not unpacked.is_empty() else JSON.parse_string(json.get_string_from_utf8()))
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.week = w.week
	ev.tier = 2
	ev.city = "Recife"
	ev.nation = "BRA"
	ev.name = "Duelo de teste"
	w.events[ev.id] = ev
	var a := FighterGenerator.make(w,"M77",75,27,false,"BRA")
	var b := FighterGenerator.make(w,"M77",73,27,false,"USA")
	a.team_id = w.user_team_id
	a.contract = {"cut":0.2,"fights":6}
	for f: Fighter in [a,b]:
		f.promo = {"org":"ufc","n":12,"s":w.week}
		w.fighters[f.id] = f
	var bout := Matchmaker.make_bout(w,ev,a,b,false,true)
	var label := "%s vs %s" % [a.short_name(),b.short_name()]
	var payment := func(row: Dictionary) -> bool: return row.week == w.week and row.label == label and row.value > 0
	var before := [w.user_team().ledger.filter(payment).size(), a.history.size(),b.history.size(),a.record.w+b.record.w]
	var e := Career.engine_for(w,bout,true)
	var res := e.run_all()
	Career.resolve(w,bout,res,e)
	var after := [w.user_team().ledger.filter(payment).size(), a.history.size(),b.history.size(),a.record.w+b.record.w]
	var signature := _ledger(w,bout)
	var fee := (float(bout.purse_of(a.id).show) + (float(bout.purse_of(a.id).win) if bout.result.winner_id == a.id else 0.0)
		+ float(bout.result.get("ppv_" + str(a.id), 0.0)) + WeightPlan.fine(bout,b.id) - WeightPlan.fine(bout,a.id)) * 0.2
	var paid := w.user_team().ledger.filter(payment)
	_check(not paid.is_empty() and is_equal_approx(float(paid.back().value), fee), "Crédito da equipe confere com a bolsa e a comissão")
	Career.resolve(w,bout,res,e)
	print("CARREIRA ",[before,after,res.method,bout.result.has("cast")])
	_check(signature == _ledger(w,bout) and after[1]==before[1]+1 and after[2]==before[2]+1 and after[3]==before[3]+1 and after[0]==before[0]+1, "Somente uma vitória e um acerto financeiro, sem duplicar o ranking")
	# A poda normal de lutas regionais não deve apagar a carreira ao mudar de equipe.
	a.team_id = -1
	w.week = ceili(float(w.week+156)/8.0)*8
	Career._trim(w)
	_check(w.bout(bout.id) != null and w.event(ev.id) != null and not bout.reel.is_empty(), "Histórico do ex-atleta três anos depois")
