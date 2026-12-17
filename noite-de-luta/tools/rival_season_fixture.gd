extends SceneTree
## Só fixture descartável. Não abre user:// do jogador, não cria rival ou luta manualmente.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := ""
	var source := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
		elif arg.begins_with("--in="):
			source = arg.substr(5)
	if out == "" or FileAccess.file_exists(out):
		push_error("Informe arquivo de destino novo")
		quit(1)
		return
	var w: GameWorld
	if source != "":
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(source))
		if not (parsed is Dictionary):
			push_error("Fixture original ilegível")
			quit(1)
			return
		w = GameWorld.from_dict(parsed)
	else:
		w = Org.new_career("Liga Teste","LT","BRA",Color.RED,Color.BLACK,25000000.0,2027,"Recife")
		Career.parallel_fights = true
		for i in 100:
			Career.advance_week(w,true)
			if i % 8 == 0:
				print("Semana ",w.week," · cards ",w.events.size())
			var rf := Rival.raid_fighter(w)
			if w.week < 52 or rf == null or int(rf.promo.get("n",0)) <= 0 or not Promotions.on_roster(w,rf):
				continue
			if _date_exists(w,rf):
				break
	if Rival.raid(w).is_empty() or not _date_exists(w,Rival.raid_fighter(w)):
		push_error("Temporada sem proposta elegível natural")
		quit(1)
		return
	var file := FileAccess.open(out,FileAccess.WRITE)
	if file == null:
		push_error("Não escreveu fixture")
		quit(1)
		return
	file.store_string(JSON.stringify(w.to_dict()))
	file.close()
	print("Temporada com proposta: ",w.week," · ",Rival.name(w)," · ",Rival.raid_fighter(w).short_name()," · ",w.bouts.size()," lutas")
	quit()


func _date_exists(w: GameWorld, f: Fighter) -> bool:
	if f == null:
		return false
	var opponents := Org.roster(w,f.division)
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.week < w.week+3 or ev.week > w.week+8 or ev.done or ev.closed or ev.report.has("sales"):
			continue
		for o: Fighter in opponents:
			if o.id == f.id or int(o.promo.get("n",0)) <= 0 or Rival.signed(o) or not Promotions.on_roster(w,o):
				continue
			var title := w.rank_of(f)==0 or w.rank_of(o)==0
			if Org.book_reason(w,ev,f,o)=="" and (not title or Org.title_reason(w,f,o)==""):
				return true
	return false
