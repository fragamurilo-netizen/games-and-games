extends "res://tools/decade_gate.gd"
## godot --headless -s res://tools/calendar_audit.gd -- --years=10 --role=presidente --seed=2027 --csv=/tmp/calendario.csv
## Observação anterior/posterior a cada virada, sem simular lutas extras nem
## alterar o RNG, calendário, automação do presidente ou limites do portão.
var _scheduled := {}
var _starts := {}
var _known := {}
var _examples := {}
var _numbers := {}
var _year := 0
var _series: FileAccess
var _unopposed := {}


func _add(key: String, n := 1) -> void:
	_numbers[key] = int(_numbers.get(key,0)) + n


func _flag(key: String, b: Bout, fid: int) -> void:
	_add(key)
	if not _examples.has(key):
		_examples[key] = [b.week, b.id, fid]


func _record(f: Fighter) -> Vector4i:
	return Vector4i(f.record.w, f.record.l, f.record.d, f.record.get("nc",0))


func _restriction(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return "aposentado"
	if f.suspension > 0:
		return "suspenso"
	if Doping.suspended(f):
		return "doping"
	if not f.injury.is_empty():
		return "lesao"
	if Matchmaker.free_from(w,f) > w.week:
		return "descanso"
	if Vida.blocked(f,w.week):
		return "data_restrita"
	if Reality.busy(f) and not _own_show(w,f):
		return "reality"
	return ""


func _before(w: GameWorld) -> void:
	if _starts.is_empty():
		for f: Fighter in w.fighters.values():
			if not f.retired:
				_starts[f.id] = f.level()
	var book := {}
	for b: Bout in w.bouts.values():
		if b.status != "marcada":
			continue
		for id: int in [b.a,b.b]:
			if book.has(id):
				var key := Vector2i(mini(book[id],b.id),maxi(book[id],b.id))
				if not _known.has(key):
					_known[key] = true
					_flag("dupla_marcacao",b,id)
			book[id] = b.id
		if b.week != w.week:
			continue
		var entry := {"bout":b}
		for id: int in [b.a,b.b]:
			var f := w.fighter(id)
			if f == null:
				_flag("ausente",b,id)
				continue
			entry[id] = [_record(f),_restriction(w,f)]
		_scheduled[b.id] = entry
	# Janela de marcação da liga. Conta opções entre os cinco primeiros
	# fisicamente livres para a janela, sem inferir aceitação de proposta.
	for div: String in w.champions:
		var champ := w.fighter(int(w.champions[div]))
		if not Matchmaker.ready_to_book(w,champ,Matchmaker.BOOK_AHEAD):
			continue
		_add("campeao_livre")
		var found := false
		for id: int in (w.rankings.get(div,[]) as Array).slice(0,5):
			var other := w.fighter(id)
			if other != champ and Org.eligible(w,other) and Matchmaker.ready_to_book(w,other,Matchmaker.BOOK_AHEAD):
				found = true
				break
		_unopposed[div] = 0 if found else int(_unopposed.get(div,0))+1
		if not found:
			_add("sem_top5")
			_numbers["pico_sem_top5"] = maxi(_numbers.get("pico_sem_top5",0),_unopposed[div])


func _after(w: GameWorld) -> void:
	var played := {}
	for entry: Dictionary in _scheduled.values():
		var b: Bout = entry.bout
		if b.status != "feita":
			_add("sem_resultado_da_agenda")
			continue
		_add("verificadas")
		var winner := int(b.result.get("winner_id",-1))
		if winner != -1 and not b.has(winner):
			_flag("vencedor_invalido",b,winner)
		for id: int in [b.a,b.b]:
			if played.has(id):
				_flag("dupla_luta",b,id)
			played[id] = true
			var f := w.fighter(id)
			if not entry.has(id) or f == null:
				_flag("substituido_ou_ausente",b,id)
				continue
			var reason: String = entry[id][1]
			if reason != "":
				_flag(reason,b,id)
			var expected: Vector4i = entry[id][0]
			var which := 3 if b.result.method == "SR" or b.result.get("overturned",false) else (2 if winner < 0 else (0 if winner == id else 1))
			expected[which] += 1
			if _record(f) != expected:
				_flag("cartel",b,id)
	_scheduled.clear()


func _president_turn(w: GameWorld) -> void:
	_after(w)
	super._president_turn(w)
	_before(w)


func _sample(w: GameWorld, role: String, week_ms: float, methods: Dictionary) -> Dictionary:
	_after(w)
	var row := super._sample(w,role,week_ms,methods)
	_year += 1
	var changes := {}
	for id: int in _starts:
		var f := w.fighter(id)
		if f == null or f.retired:
			continue
		var change := f.level() - int(_starts[id])
		changes[change] = int(changes.get(change,0))+1
		_add("subiram" if change > 0 else ("cairam" if change < 0 else "iguais"))
	_numbers["deltas_distintos"] = changes.size()
	print("AUDITORIA ",_year," ",_numbers," exemplos [semana, luta, atleta] ",_examples)
	# Saída independente das réguas herdadas. Um registro mesmo se a execução for interrompida.
	if _series == null:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--csv="):
				_series = FileAccess.open(arg.trim_prefix("--csv=").get_basename()+".jsonl",FileAccess.WRITE)
	if _series != null:
		_series.store_line(JSON.stringify({"ano":_year,"contagem":_numbers,"exemplos":_examples,"delta_nivel":changes,"portao":row}))
		_series.flush()
	_examples.clear()
	_numbers.clear()
	_starts.clear()
	_unopposed.clear()
	return row


func _own_show(w: GameWorld, f: Fighter) -> bool:
	var s := Reality.season(w)
	return s.get("bouts",{}).has(str(f.bout_id)) or f.bout_id in [s.get("fb",-1),s.get("cb",-1)]
