extends "res://tools/career_diary_runner.gd"
## Fluxos de UI do mercado: candidatos de QA no mundo normal, controles
## existentes dos dois papéis e Continue no save real de um perfil descartável.
const Market := preload("res://scripts/systems/athlete_market_read.gd")
var checks_role := "empresario"


func _candidate(w: GameWorld, top: bool = false) -> Fighter:
	var f := _sport(w, 61)
	f.promo = {"org":"ufc", "n":2, "s":w.week} if top else {}
	f.league.clear()
	f.contract.clear()
	f.streak = 3
	f.record.w = 6
	f.record.l = 1
	f.last_fight_week = w.week - 5
	f.popularity = 52.0
	f.known = 0.67
	f.suspension = 0
	f.rest_until = w.week
	return f


func _show(w: GameWorld, f: Fighter) -> void:
	UIManager.goto("hub")
	await _frames()
	UIManager.push("talentos", {"id":f.id})
	await _frames()


func _pick_rng(w: GameWorld, f: Fighter, good: bool) -> bool:
	var chance := Signing.chance(w, f, 0.2, 5, 0.0, 0.0)
	for s in range(1, 512):
		w.rng.seed = s
		var st := w.rng.state
		var value := w.rng.randf()
		if (value < chance) == good:
			w.rng.state = st
			return true
	return false


func _manager_flow(w: GameWorld) -> void:
	var free := _candidate(w, true)
	var refused := _candidate(w)
	var old := _candidate(w)
	var opponent := _candidate(w, true)
	var launch_balance := w.user_team().balance
	var initial_promo_json := JSON.stringify(free.promo)
	var f := free.id
	var r := refused.id
	# Rejeição e aceitação exercitam o sorteio real, com seeds previsíveis só no teste.
	old.birth_year = w.year() - 39
	old.streak = -3
	old.last_fight_week = w.week - 55
	_check("fim de carreira" in " ".join(Market.profile(w, old).rows), "Idade e inatividade dão sinal, não aposentadoria")
	old.streak = 3
	old.last_fight_week = w.week - 4
	_check(not ("fim de carreira" in " ".join(Market.profile(w, old).rows)), "Idade isolada não aposenta nem rotula")
	old.retired = true
	_check(not Market.profile(w, old).can_propose and Market.profile(w, old).rows.is_empty(), "Aposentadoria registrada bloqueia proposta e não vira hipótese")
	var rng_before := w.rng.state
	var original := Market.profile(w, free)
	_check(w.rng.state == rng_before and original.can_propose and "Em alta" in " ".join(original.rows)
		and "perto do fim" in " ".join(original.rows) and not free.retired, "Potencial, hype e contrato não mudam RNG ou elegibilidade")
	GameManager.use_slot(1)
	Tutorial.skip(w)
	GameManager.start_career(w)
	await _show(w, free)
	_fit("mercado do Empresário")
	_check(_said("No mercado") and _said("Em alta") and _said("Potencial estimado")
		and _said("Pode propor contrato de representação"), "A interface mostra a origem dos sinais e papel do Empresário")
	if not _check(_pick_rng(w, free, true), "Seed descartável de aceite") or not await _tap("Fazer proposta"):
		return
	_check(_modal_has("Chance de aceitar"), "Conferir termos antes de enviar não faz contratação")
	if not await _tap("3 lutas") or not await _tap("Enviar proposta"):
		return
	var earned := w.user_team().ledger.filter(func(row: Dictionary) -> bool: return String(row.label).begins_with("Meta cumprida: Ter 3"))
	var signed_balance := w.user_team().balance
	_check(w.is_user_fighter(free) and int(free.contract.fights) == 3
		and JSON.stringify(free.promo) == initial_promo_json and not _visible("Fazer proposta"),
		"Aceite assina só representação e não duplica a ação")
	_check(earned.size() == 1 and signed_balance == launch_balance + float(earned[0].value),
		"Dinheiro do aceite vem da meta existente, não da assinatura sem luvas")
	await _show(w, refused)
	if not _check(_pick_rng(w, refused, false), "Seed descartável de recusa") or not await _tap("Fazer proposta") or not await _tap("Enviar proposta"):
		return
	_check(refused.team_id < 0 and int(w.sign_block.get(r,-1)) == w.week + 4 and w.user_team().balance == signed_balance
		and _said("intervalo de negociação") and not _visible("Fazer proposta"), "Recusa mantém atleta livre, sem taxa nem novo clique durante intervalo")
	var e := _arena(w, "Card do vínculo de teste", w.week + 5)
	var match_bout := Matchmaker.make_bout(w, e, free, opponent, false, true)
	var bid := match_bout.id
	UIManager.push("fighter", {"id":f, "tab":"contrato"})
	await _frames()
	_fit("contrato e rescisão")
	if not await _tap("Rescindir contrato"):
		return
	_check(_modal_has("luta já marcada será cancelada") and _modal_has("Sem multa no caixa"), "Confirmação mostra cancelamento, vínculo e saldo")
	if not await _tap("Cancelar"):
		return
	_check(w.is_user_fighter(free) and match_bout.status == "marcada", "Cancelar modal não muda contrato ou luta")
	if not await _tap("Contrato"):
		return
	var snap := Signing.exit_snapshot(w, free)
	var stale := snap.duplicate(true)
	stale.bout = -1
	_check(not Signing.terminate_user(w, free, stale).ok and match_bout.status == "marcada", "Mudança no calendário invalida confirmação antiga")
	if not await _tap("Rescindir contrato") or not await _tap("Rescindir agora"):
		return
	_check(free.team_id < 0 and free.contract.is_empty() and JSON.stringify(free.promo) == initial_promo_json
		and w.user_team().balance == signed_balance and match_bout.status == "cancelada", "Rescisão única cancela a luta e preserva vínculo de promoção e saldo")
	_check(not Signing.terminate_user(w, free, snap).ok and int(w.sign_block.get(f,-1)) == w.week + 8,
		"Snapshot repetido não rescinde outra vez")
	await _show(w, free)
	_check(_said("intervalo de negociação") and not _visible("Fazer proposta"), "Rescisão mantém intervalo visível nas propostas")
	var reopened := await _save(w, 1)
	if not _check(reopened != null, "Abriu o arquivo real do Empresário com Continuar"):
		return
	var ff := reopened.fighter(f)
	_check(ff != null and ff.team_id < 0 and ff.contract.is_empty() and int(ff.promo.n) == 2
		and reopened.bout(bid).status == "cancelada" and reopened.user_team().balance == signed_balance
		and int(reopened.sign_block.get(r,-1)) == reopened.week + 4 and int(reopened.sign_block.get(f,-1)) == reopened.week + 8,
		"Continue preserva recusa, rescisão, luta cancelada, promoção e caixa")
	await _show(reopened, ff)
	_check(_said("intervalo de negociação") and not _visible("Fazer proposta"), "A disponibilidade depois de Continue não retrocede")


func _president_flow(w: GameWorld) -> void:
	var free := _candidate(w)
	var locked := _candidate(w)
	locked.league = {"o":"vfl", "n":2, "s":w.week, "pay":10000.0}
	var veteran := _candidate(w, true)
	veteran.birth_year = w.year() - 37
	veteran.last_fight_week = w.week - 56
	veteran.streak = -3
	var funds := w.user_team().balance
	_check(w.plays_ufc() and Promotions.expanded(w), "Presidente do UFC nesta carreira, sem permissão da academia")
	_check("fim de carreira" in " ".join(Market.profile(w, veteran).rows)
		and "perto do fim" in " ".join(Market.profile(w, veteran).rows) and not Market.profile(w, veteran).can_propose, "Leitura compartilhada não dá poder de negociar com quem já contratou")
	_check(not Signing.offer(w, free, 0.2, 5, 0.0).ok and free.team_id < 0,
		"Presidente não pode executar o contrato de representação do Empresário")
	GameManager.use_slot(1)
	Tutorial.skip(w)
	GameManager.start_career(w)
	await _show(w, locked)
	_fit("mercado do Presidente")
	_check(_said("Exclusividade") and not _visible("Propor contrato ao atleta"), "Exclusividade da promoção impede negociar mesmo com atleta em alta")
	await _show(w, free)
	_check(_said("Em alta") and _said("Potencial estimado") and not _visible("Fazer proposta"), "Presidente lê os mesmos sinais, sem botões da academia")
	if not await _tap("Propor contrato ao atleta"):
		return
	_check(_modal_has("Contrato de") and not Promotions.on_roster(w, free), "Abre termos, não assina ao consultar")
	if not await _tap("Cancelar"):
		return
	_check(not Promotions.on_roster(w, free), "Cancelar termos preserva o mercado")
	if not await _tap("Propor contrato ao atleta") or not await _tap("Confirmar proposta"):
		return
	var id := free.id
	_check(Promotions.on_roster(w, free) and int(free.promo.n) == Promotions.CONTRACT
		and free.team_id < 0 and not _visible("Propor contrato ao atleta"), "Aceite presidencial registra apenas um contrato de promoção")
	var re := await _save(w, 1)
	if not _check(re != null and Promotions.on_roster(re, re.fighter(id)),
		"Continuar mantém o contrato de promoção e o papel Presidente"):
		return
	var f := re.fighter(id)
	await _show(re, f)
	if not await _tap("Dispensar do UFC") or not await _tap("Dispensar agora"):
		return
	_check(not Promotions.on_roster(re, f) and f.promo.has("ex") and re.user_team().balance == funds
		and not _visible("Propor contrato ao atleta"), "Dispensa presidencial guarda a saída e bloqueia nova proposta pela carência")
	var last := await _save(re, 1)
	if not _check(last != null and last.fighter(id).promo.has("ex"), "Continue conserva a dispensa e os termos anteriores"):
		return
	await _show(last, last.fighter(id))
	_check(_said("intervalo de negociação") and Market.profile(last, last.fighter(id)).can_propose == false,
		"Carência presidencial continua visível depois de Continue")
	last.user_team().is_ufc = false
	_check(not Market.profile(last, last.fighter(id)).can_propose
		and "Este mandato" in String(Market.profile(last, last.fighter(id)).reason),
		"Presidência de outra promoção não toma contratos do UFC")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			checks_role = a.substr(7)
		if a.begins_with("--fixture="):
			base_save = a.substr(10)
	var profile_path := OS.get_user_data_dir()
	if not profile_path.contains("CagePulse-case-113a767d") or GameManager.any_save() or base_save.is_empty():
		push_error("Ative o perfil descartável da prova e use a fixture local.")
		get_tree().quit(1)
		return
	get_tree().root.size = Vector2i(320, 720)
	_check(get_tree().root.size == Vector2i(320,720), "Janela virtual 320x720")
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.reduce_motion = true
	RealWorld.pending = false
	AppSettings.real_ufc = checks_role == "presidente"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	RealWorld.pending = false
	AppSettings.real_ufc = checks_role == "presidente"
	if checks_role == "presidente":
		# A Presidência do UFC com contratos completos usa o elenco local já empacotado.
		RealWorld.pending = true
		var w := Org.new_career("UFC", "UFC", "USA", Color.WHITE, Color.BLACK, 25000000.0, 2027, "", "", true)
		await _president_flow(w)
	else:
		var data = JSON.parse_string(FileAccess.get_file_as_string(base_save))
		if _check(data is Dictionary and data.fighters.size() == 1292, "Carreira 1292 atletas do build base"):
			await _manager_flow(GameWorld.from_dict(data))
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("MERCADO %s 320x720: %d verificações; %d falhas | %s" % [checks_role, checks, fails, profile_path])
	get_tree().quit(1 if fails else 0)
