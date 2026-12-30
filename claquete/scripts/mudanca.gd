class_name Mudanca
extends RefCounted
## O jogo se chamava Claquete e virou Filmdom. A pasta de dados do Godot leva o nome do jogo,
## então as partidas antigas ficariam para trás. Aqui elas são copiadas para a casa nova. Os originais não são tocados.

const ANTIGOS := ["Claquete"]


## Pasta de dados de um nome antigo, ao lado da atual.
static func pasta_de(nome: String) -> String:
	return OS.get_user_data_dir().get_base_dir().path_join(nome)


## Copia o que ainda não existe aqui. Devolve quantas partidas vieram.
static func trazer(de := "", para := "") -> int:
	var destino := para if para else OS.get_user_data_dir()
	var n := 0
	for origem in ([de] if de else ANTIGOS.map(pasta_de)):
		if origem == destino or not DirAccess.dir_exists_absolute(origem): continue
		var pref := String(origem).path_join("preferencias.cfg")
		if FileAccess.file_exists(pref) and not FileAccess.file_exists(destino.path_join("preferencias.cfg")):
			DirAccess.make_dir_recursive_absolute(destino)
			DirAccess.copy_absolute(pref, destino.path_join("preferencias.cfg"))
		var velha := String(origem).path_join("partidas")
		var nova := destino.path_join("partidas")
		if not DirAccess.dir_exists_absolute(velha): continue
		DirAccess.make_dir_recursive_absolute(nova)
		for arq in DirAccess.get_files_at(velha):
			if arq.get_extension() not in ["sav", "json"] or FileAccess.file_exists(nova.path_join(arq)): continue   # partidas e visuais guardados
			# copia ao lado e só então dá o nome certo: uma queda no meio não deixa partida pela metade
			var tmp := nova.path_join(arq.get_basename() + ".vindo")
			if DirAccess.copy_absolute(velha.path_join(arq), tmp) == OK and DirAccess.rename_absolute(tmp, nova.path_join(arq)) == OK: n += int(arq.get_extension() == "sav")
			elif FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	return n


## Na primeira abertura com o nome novo. Depois disso, só por pedido em Opções.
static func ao_abrir() -> int:
	if DirAccess.dir_exists_absolute(Mundo.PASTA) or FileAccess.file_exists("user://preferencias.cfg"): return 0
	return trazer()


## Ainda há partida antiga que não veio?
static func pendente() -> bool:
	for nome in ANTIGOS:
		var velha := pasta_de(nome).path_join("partidas")
		if pasta_de(nome) == OS.get_user_data_dir() or not DirAccess.dir_exists_absolute(velha): continue
		for arq in DirAccess.get_files_at(velha):
			if arq.get_extension() == "sav" and not FileAccess.file_exists(Mundo.PASTA.path_join(arq)): return true
	return false
