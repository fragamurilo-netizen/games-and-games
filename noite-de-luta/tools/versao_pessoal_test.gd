extends SceneTree
## A versão pessoal (o próprio projeto) continua licenciada: mundo real de fábrica, UFC com o
## próprio nome e carreira salva do mundo real sem nenhuma troca. A edição da loja é uma cópia
## à parte, feita por tools/edicao_loja.sh, e não passa por aqui.

const GM := preload("res://scripts/autoload/game_manager.gd")
const SAVES := "res://tests/saves/"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _assert(ok: bool, what: String) -> void:
	print(("ok " if ok else "FALHA ") + what)
	if not ok:
		failures += 1


func _run() -> void:
	_assert(not Edition.store, "o projeto não é a edição da loja")
	_assert(AppSettings.world_real, "mundo real de fábrica")
	var preset := FileAccess.get_file_as_string("res://export_presets.cfg")
	_assert(preset.contains("package/unique_name=\"com.noitedeluta.mma\""), "app pessoal com o id de sempre")
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en.json"))
	_assert(en["Octógono"] == "Octagon", "textos da versão pessoal sem troca")
	var real := 0
	for file: String in DirAccess.get_files_at(SAVES):
		if not file.ends_with(".gz"):
			continue
		var raw := FileAccess.get_file_as_bytes(SAVES + file).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var decoded: Dictionary = GM.decode(raw)
		var read: Variant = decoded["data"] if not decoded.is_empty() else JSON.parse_string(raw.get_string_from_utf8())
		if not read is Dictionary:
			_assert(false, "carreira lida: " + file)
			continue
		var save: Dictionary = read
		if int(save.get("ev_count", {}).get("_mirror", 0)) == 1:
			continue
		real += 1
		var before := JSON.stringify(save)
		MirrorWorld.refit(save)
		ModPacks.fit(save)
		_assert(JSON.stringify(save) == before, "carreira intacta: " + file)
	_assert(real > 0, "há carreiras do mundo real na prova")
	print("Versão pessoal: OK" if failures == 0 else "Versão pessoal: %d falhas" % failures)
	quit(1 if failures else 0)
