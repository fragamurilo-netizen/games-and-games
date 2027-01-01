class_name PcAssets
extends RefCounted
## Material que só vai na edição do computador (pasta res://pc/, fora do APK e do App Bundle; ver pc/LEIA-ME.md).
## Quem usa diz o que fica no lugar quando o arquivo não veio.

const ROOT := "res://pc/"


## A edição do PC, ou uma ferramenta aberta no renderizador dela.
static func on() -> bool:
	return AppSettings.desktop_build or ArenaRender.advanced()


static func has(path: String) -> bool:
	return on() and (ResourceLoader.exists(ROOT + path) or FileAccess.file_exists(ROOT + path))


## O recurso do PC; sem ele, `otherwise` (caminho do que todo aparelho tem) ou nada.
static func take(path: String, otherwise := "") -> Resource:
	if on() and ResourceLoader.exists(ROOT + path):
		return load(ROOT + path)
	return load(otherwise) if otherwise != "" else null


static func bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(ROOT + path) if has(path) else PackedByteArray()
