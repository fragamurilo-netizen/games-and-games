extends SceneTree
## Os elencos que vão prontos no jogo (Luta rápida, Modo Competição, Noite, Fliperama, modos históricos).
##   godot --headless --path . --script res://tools/elencos.gd              confere se estão em dia
##   godot --headless --path . --script res://tools/elencos.gd -- --gravar  monta e grava
## Grave de novo sempre que mudar o gerador do mundo, os dados de data/world ou a ficha dos atletas.
## --mundo=real ou --mundo=ficticio faz um só. Na edição da loja só existe o fictício, feito na própria cópia.
## Use um perfil de usuário vazio: uma edição do elenco salva no aparelho entraria no arquivo.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Base := preload("res://scripts/systems/world_editor_base.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := Array(OS.get_cmdline_user_args())
	var write := "--gravar" in args
	var fails := 0
	for path: String in Roster._edits():
		if FileAccess.file_exists(path):
			printerr("Há uma edição do elenco neste perfil: ", path)
			quit(1)
			return
	for real: bool in ([false] if Edition.store else [true, false]):
		AppSettings.world_real = real
		var tag := Roster._tag()
		if args.any(func(a: String) -> bool: return a.begins_with("--mundo=") and a != "--mundo=" + tag):
			continue
		var path := Roster.SHIPPED % tag
		var start := Time.get_ticks_msec()
		Base.release()
		var w := Roster._slim(Base.build_now())
		var took := Time.get_ticks_msec() - start
		if write:
			if not Roster._write(w, path, ProjectSettings.get_setting("application/config/version")):
				printerr("Não foi possível gravar ", path)
				fails += 1
		var old := Roster._read(path)
		start = Time.get_ticks_msec()
		var back := Roster._unpack(old)
		var open := Time.get_ticks_msec() - start
		var same := back != null and old == Roster.pack(w)
		if not same:
			fails += 1
			printerr("O elenco %s está velho. Rode este arquivo com --gravar." % tag)
		print("%s · %d atletas · montar %d ms · abrir %d ms · %d KB · %s" % [tag, w.fighters.size(), took, open,
			FileAccess.get_file_as_bytes(path).size() / 1024 if FileAccess.file_exists(path) else 0, "em dia" if same else "velho"])
	print("Elencos: %d falhas" % fails)
	quit(1 if fails > 0 else 0)
