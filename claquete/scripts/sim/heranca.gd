class_name Heranca
extends RefCounted
## O jogo se chamava Claquete. O Godot dá uma pasta de dados a cada nome, então na primeira abertura do Filmdom as partidas,
## opções e visuais da pasta antiga são copiados. A pasta antiga fica intacta.

const ANTIGO := "Claquete"
const ARQUIVOS := ["preferencias.cfg"]
const PASTAS := ["partidas"]


static func pasta_antiga() -> String:
	return ProjectSettings.globalize_path("user://").trim_suffix("/").get_base_dir().path_join(ANTIGO)


## Devolve quantos arquivos trouxe. Nunca escreve por cima do que já existe e só roda enquanto não há partida nova.
static func trazer(de := pasta_antiga(), para := ProjectSettings.globalize_path("user://")) -> int:
	if not DirAccess.dir_exists_absolute(de) or FileAccess.file_exists(para.path_join("herdado.txt")): return 0
	for p in PASTAS: if DirAccess.dir_exists_absolute(para.path_join(p)) and DirAccess.get_files_at(para.path_join(p)).size() > 0: return 0
	var n := 0
	for a in ARQUIVOS: n += _copia(de.path_join(a), para.path_join(a))
	for p in PASTAS: n += _pasta(de.path_join(p), para.path_join(p))
	var f := FileAccess.open(para.path_join("herdado.txt"), FileAccess.WRITE)
	if f: f.store_string("Partidas trazidas de %s: %d arquivos.\n" % [de, n])
	return n


static func _pasta(de: String, para: String) -> int:
	if not DirAccess.dir_exists_absolute(de): return 0
	DirAccess.make_dir_recursive_absolute(para)
	var n := 0
	for a in DirAccess.get_files_at(de): n += _copia(de.path_join(a), para.path_join(a))
	for d in DirAccess.get_directories_at(de): n += _pasta(de.path_join(d), para.path_join(d))
	return n


static func _copia(de: String, para: String) -> int:
	if not FileAccess.file_exists(de) or FileAccess.file_exists(para): return 0
	return int(DirAccess.copy_absolute(de, para) == OK)
