extends Node
## godot --headless -s res://tools/design_shots.gd -- --runner=competition_world_runner
const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const Pack := preload("res://scripts/ui/brand/org_package.gd")
const TV := preload("res://scripts/ui/fight2d/competition_tv.gd")
var out_dir := "user://mundo"
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _audit(w: GameWorld, label: String) -> void:
	var initial := w.rng.state
	var guide := Guide.new()
	guide.index(w)
	var tv := TV.new()
	var seen := {}
	var verified := 0
	var covered := 0
	var grouped := {}
	for route: String in guide.routes:
		var ident := guide.resolve(w,route)
		var pack := Pack.of(OrgLook.of(ident))
		grouped[guide.groups[route]] = 1 + int(grouped.get(guide.groups[route],0))
		_check(not pack.badge.is_empty() and not pack.channel.is_empty(),route)
		var schedule := guide.schedule(ident,w.week)
		for ev: FightEvent in schedule.mine:
			tv.configure(OrgLook.of_event(w,ev))
			_check(tv.package.uid == pack.uid, "Transmissão de outra liga em "+route)
			_check(not seen.has(ev.id), "Evento repetido em "+route)
			seen[ev.id] = true
		var report := Guide.form(w,schedule.past,0,"")
		var count := 0
		for list: Array in report.methods.values():
			count += list.size()
		_check(count == report.bouts.size(), "Súmula duplicada em "+route)
		var slice_count := 0
		var divisions := {}
		for id: int in report.bouts:
			divisions[w.bout(id).division] = true
		for div: String in divisions:
			var slice := Guide.form(w,schedule.past,0,div)
			slice_count += slice.bouts.size()
			for id: int in slice.bouts:
				_check(w.bout(id).division == div,"Outra categoria em "+route)
		_check(slice_count == count,"Filtro de categoria em "+route)
		var recent := Guide.form(w,schedule.past,13,"")
		var both := Guide.form(w,schedule.past,26,"")
		_check(recent.bouts.size()+recent.benchmark == both.bouts.size(),"Períodos em "+route)
		verified += count
		covered += report.clips.size()
	_check(initial == w.rng.state, "Sorteio durante a consulta")
	_check(seen.size() == w.events.size(),"Evento sem liga")
	_check(guide.routes.size() >= 40,"Catálogo incompleto")
	print(label, " | organizações ",guide.routes.size()," ",grouped," | eventos ",seen.size()," | lutas ",verified," | gravações ",covered)


func _run() -> void:
	AppSettings.load_settings()
	for i in 3:
		AppSettings.real_ufc = i == 1
		RealWorld.activate(i>0,i==2)
		_audit(GameWorld.new(),["Ficcional","Real","Espelho"][i])
	RealWorld.activate(false)
	var bytes := FileAccess.get_file_as_bytes("res://tests/saves/4.3.0-empresario-26sem.json.gz").decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP)
	var doc := GameManager.decode(bytes)
	var raw: Dictionary = JSON.parse_string(bytes.get_string_from_utf8()) if doc.is_empty() else doc.data
	var previous := GameWorld.from_dict(raw)
	_audit(previous,"Empresário 4.3.0")
	var president := Org.new_career("Liga Atlântica","LAT","BRA",Color.RED,Color.WHITE,2000000.0,2027,"Recife")
	_audit(president,"Presidente")
	print("MUNDO | falhas=",failures)
	get_tree().quit(int(failures > 0))
