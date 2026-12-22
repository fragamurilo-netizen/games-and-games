extends SceneTree
## Perfil de teste vazio. -- --file=CAMINHO, --fetch ou --reload
const Mod := preload("res://scripts/core/world_mod.gd")

func _initialize() -> void:
	_run.call_deferred()


func _progress(done: int, total: int) -> void:
	print("Mundo ", done, "/", total)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Mod.start()
	var source := RealWorld.BUNDLED
	if "--reload" in args:
		assert(Mod.path_for(source) == Mod.folder() + "mundo_real.json")
		assert(Mod.path_for("res://data/world/nations.json") == "res://data/world/nations.json")
		assert(RealWorld.count() > 600)
		assert(DataDB._load("res://data/world/academias_reais.json").teams.size() > 500)
		var kits := "res://data/world/indumentaria_ufc.json"
		assert(Mod.path_for(kits) == Mod.folder() + kits.get_file())
		assert(DataDB._load(kits).atletas.size() >= 685)
		assert(Mod.select(false) == OK)
		assert(not Mod.selected())
		print("Reabertura do pacote OK")
		quit()
		return
	if Mod.selected():
		print("Use uma pasta de testes vazia.")
		quit(1)
		return
	assert(Mod.store("../fora.json", PackedByteArray()) != OK)
	var junk := FileAccess.get_file_as_bytes(source)
	junk[0] = 0
	assert(Mod.store("mundo_real.json", junk) != OK)
	assert(Mod.install(source) != OK)
	var rc := ERR_INVALID_PARAMETER
	if "--fetch" in args:
		rc = await Mod.download(self, _progress)
	else:
		for arg in args:
			if arg.begins_with("--file="):
				rc = Mod.install(arg.substr(7))
	print("Instalação ", error_string(rc))
	if rc != OK or not Mod.ready() or not Mod.selected() or Mod.path_for(source) != source:
		quit(1)
		return
	print("Pacote validado. Sessão em andamento preservada.")
	quit()
