extends RefCounted

const MODEL := "Modelo/qwen2.5-7b-instruct-q8_0-0000%d-of-00003.gguf"
const STYLES := ["Original", "Orla", "Mata", "Noite", "Solar"]


static func root() -> String:
	if OS.has_feature("editor") and OS.has_environment("VIGIADOS_ESTUDIO"):
		return OS.get_environment("VIGIADOS_ESTUDIO")
	return OS.get_executable_path().get_base_dir().path_join("Estudio")


static func server() -> String:
	return root().path_join("Windows/llama-server.exe" if OS.get_name() == "Windows" else "Linux/llama-server")


static func has_model() -> bool:
	if OS.get_name() not in ["Windows", "Linux"] or not FileAccess.file_exists(server()): return false
	for i in range(1, 4):
		if not FileAccess.file_exists(root().path_join(MODEL % i)): return false
	return true


static func has_art() -> bool:
	return has_hd() or FileAccess.file_exists(root().path_join("Casa/512/herringbone_parquet_diff.jpg"))


static func has_hd() -> bool:
	return FileAccess.file_exists(root().path_join("Casa/herringbone_parquet_diff.jpg"))


static func default_style() -> String:
	return "Original"      # a luz da casa foi calculada com ele; os outros se escolhem em Nova temporada e em Produção
