extends Node
## Deixa prontas as imagens 3D dos atletas que abrem a luta rápida: campeão e ranqueados de cada categoria,
## nos dois cantos. Saem em data/elenco3d, que o preset do Windows leva no pacote e o git não guarda.
## Chamado por tools/assar_elenco.gd. Opções: --top=16 (atletas por categoria), --org=ufc.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var top := 16
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--top="):
			top = int(arg.trim_prefix("--top="))
		if arg.begins_with("--org="):
			only = arg.trim_prefix("--org=")
	AppSettings.world_real = true
	AppSettings.fight_quality = Quality.ULTRA
	DirAccess.make_dir_recursive_absolute(Figure.PACKED)
	var w: GameWorld = await Roster.ensure(get_tree())
	var org: String = only if only != "" else String(Roster.orgs()[0])
	var wanted := {}
	var made := 0
	for div: String in Roster.divisions(org):
		var list := Roster.fighters(org, div)
		for side in 2:
			var figure := Figure.new(side)
			figure.faceoff = true
			figure.printed = true
			figure.size = Vector2(300, 480)
			add_child(figure)
			for f: Fighter in list.slice(0, top):
				HumanPortrait.ensure(f, w)
				while not HumanPortrait.ensure(f, w) and HumanPortrait.usable(f, w):
					await get_tree().process_frame
				var file := figure._shelf_name(w, f, false)
				wanted[file + ".bin"] = true
				var target := "%s/%s.bin" % [Figure.PACKED, file]
				if FileAccess.file_exists(target):
					continue
				figure.show_athlete(w, f, false)
				var limit := Time.get_ticks_msec() + 30000
				while not FileAccess.file_exists(Figure._shelf_path(file)) and Time.get_ticks_msec() < limit:
					await get_tree().process_frame
				var bytes := FileAccess.get_file_as_bytes(Figure._shelf_path(file))
				if bytes.is_empty():
					printerr("Sem imagem: ", f.display_name())
					continue
				var out := FileAccess.open(target, FileAccess.WRITE)
				out.store_buffer(bytes)
				out.close()
				made += 1
			figure.queue_free()
		print("%s pronta (%d novas)" % [div, made])
	for old: String in DirAccess.get_files_at(Figure.PACKED):
		if not wanted.has(old):
			DirAccess.remove_absolute(Figure.PACKED.path_join(old))
	print("Elenco pronto: %d imagens" % wanted.size())
	get_tree().quit(0 if wanted.size() > 0 else 1)
