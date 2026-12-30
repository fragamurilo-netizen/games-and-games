extends RefCounted
## Exercita os botões de pausa e a estante das partidas. Somente com um diretório de dados descartável.

var jogo: Node
var falhas := 0
var feitos := 0


func _ok(cond: bool, nome: String) -> void:
	feitos += 1
	if not cond:
		falhas += 1
		print("FALHOU: ", nome)


func _botao(raiz: Node, nome: String) -> void:
	for b in raiz.find_children("*", "Button", true, false):
		if b.text == nome and b.is_visible_in_tree():
			b.pressed.emit()
			return
	_ok(false, "botão ausente · " + nome)


func _comandos() -> Array:
	return jogo.get_child(0).find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.text)


## Botões da estante com aquela marca ("vaga" abre, "apaga" apaga), por vaga.
func _estante(meta := "vaga") -> Dictionary:
	jogo.get_child(0)._estante()
	return _latas(meta)


func _latas(meta: String) -> Dictionary:
	var r := {}
	for b in jogo.get_child(0).pagina.find_children("*", "Button", true, false):
		if b.has_meta(meta) and not b.disabled: r[b.get_meta(meta)] = b
	return r


func _abrir(vaga: String) -> void:
	var b := _estante()
	_ok(b.has(vaga), "vaga na estante · " + vaga)
	if b.has(vaga): b[vaga].pressed.emit()


## Um ingresso do intervalo, pelo título.
func _bilhete(nome: String) -> void:
	for b in jogo.camada.find_children("*", "Bilhete", true, false):
		if not b.is_queued_for_deletion() and b.titulo == nome:
			b.usa()
			return
	_ok(false, "ingresso ausente · " + nome)


## Abre a pausa e guarda a partida numa das três latas. A ocupada pede um segundo clique.
func _lata(n: int, confirma := true) -> void:
	jogo.menu_pausa()
	_bilhete("Guardar uma cópia")
	var cheia: bool = Mundo.existe("manual%d" % n)
	_bilhete("Lata %d vazia" % n if not cheia else "Lata %d" % n)
	if cheia and confirma: _bilhete("Trocar a lata %d?" % n)


func _sair() -> void:
	jogo.menu_pausa()
	_bilhete("Sair para o menu")


func _dados(m: Mundo) -> Dictionary:
	if not m: return {}
	return {"semana": m.semana, "ano": m.ano0, "semente": m.rng.seed, "rng": m.rng.state,
		"ficha": m.pessoa(Fundador.ID), "fundador": m.fundador, "estudio": m.estudio, "diretoria": m.diretoria}.duplicate(true)


func _arquivo(vaga: String, esperado: Dictionary) -> void:
	_ok(_dados(Mundo.abrir(vaga)) == esperado, "dados gravados em " + vaga)


func _avancar() -> void:
	while jogo.m.pendencias: jogo.m.decidir(0)
	_ok(jogo.m.avancar(), "avanço de uma semana")
	jogo.atualizar()


func _retomar(vaga: String, esperado: Dictionary, anterior: Dictionary) -> void:
	_abrir(vaga)
	_ok(_dados(jogo.m) == esperado, "recupera a carreira em " + vaga)
	_arquivo("auto", esperado)
	_arquivo("anterior", anterior)
	if jogo.m: _sair()


func rodar(raiz: Node) -> int:
	# A ferramenta não pode gravar uma vaga pessoal. O CI passa a mesma pasta temporária nas duas variáveis.
	var pasta := OS.get_environment("FILMDOM_TESTE_VAGAS")
	if pasta.is_empty() or pasta != OS.get_environment("XDG_DATA_HOME") or not ProjectSettings.globalize_path("user://").begins_with(pasta.path_join("godot/")) or DirAccess.dir_exists_absolute(Mundo.PASTA):
		print("FALHOU: use uma pasta XDG_DATA_HOME nova, exclusiva do teste de vagas.")
		return 1
	jogo = raiz
	jogo.mostrar_menu()
	await jogo.get_tree().process_frame
	_ok(not Mundo.existe() and "Continuar" not in _comandos() and "Nova carreira" in _comandos(), "instalação limpa")

	# Abertura de uma carreira A e três momentos independentes de uma negociação.
	var menu = jogo.get_child(0)
	_botao(menu, "Jogar O Último Rolo")
	menu.opt.civil = "Inês Dourado"
	menu.opt.artistico = "Inês Luz"
	menu.criacao.estudio = "Aurora Filmes"
	menu.opt.capital = "socio"
	_botao(menu, "Abrir o estúdio")
	_ok(jogo.m.fundador.nome == "Inês Luz" and jogo.m.fundador.votos == 65 and not Mundo.existe("anterior"), "primeira carreira")
	_arquivo("auto", _dados(jogo.m))
	var estado_rng: int = jogo.m.rng.state
	jogo.menu_pausa()
	_bilhete("Opções")
	_botao(jogo.camada, "110%")
	_ok(is_equal_approx(jogo.get_window().content_scale_factor, 1.1), "a escala muda sem sair da partida")
	_botao(jogo.camada, "100%")
	_botao(jogo.camada, "Voltar à pausa")
	_bilhete("Guia da semana")
	_ok(jogo.camada.visible and jogo.veloc == 0 and jogo.m.rng.state == estado_rng, "o guia da partida não avança tempo ou sorteios")
	_botao(jogo.camada, "Voltar à partida")
	jogo.estado("fundador").externo = "antigo"
	jogo.abrir_convites()
	_ok(jogo.local == "fundador" and jogo.estado("fundador").externo == jogo.m.fundador.agencia.ativos[0].id, "o atalho abre a oferta com prazo mais próximo")
	jogo.voltar()
	var proposta: Dictionary = jogo.m.diretoria.vagas[0].lista[0]
	Diretoria.entrevistar(jogo.m, proposta, Pauta.atual(jogo.m))
	proposta.pretensao = 90
	var arquivos := []
	for i in 3:
		if i > 0: _avancar()
		Pauta.atual(jogo.m).notas = "Tratamento %d" % (i + 1)
		arquivos.append(_dados(jogo.m))
		_lata(i + 1)
	for i in 3: _arquivo("manual%d" % (i + 1), arquivos[i])
	_lata(1, false)
	_bilhete("Voltar aos ingressos")
	_arquivo("manual1", arquivos[0])
	_bilhete("Sair para o menu")
	_arquivo("auto", arquivos[2])
	# Se o aviso de salvamento ficar preso à raiz, ele tenta ocultar um painel já liberado.
	await jogo.get_tree().create_timer(3.5).timeout

	# A segunda carreira usa outra pessoa, ano, cidade, país e fonte de capital.
	menu = jogo.get_child(0)
	_ok("Continuar" in _comandos(), "o menu oferece a última carreira")
	_botao(menu, "Nova carreira")
	menu.opt.civil = "Breno Oliveira"
	menu.opt.artistico = "Breno Mar"
	menu.criacao.estudio = "Brisa Cinema"
	menu.criacao.semente = "942"
	menu.criacao.bastidor = 0
	menu.opt.capital = "credito"
	menu.onde.merge({"ano": 2025, "iso": "KR", "cidade": "seul"}, true)
	menu.etapa(menu.FIM)
	_botao(menu, "Abrir o estúdio")
	_ok(jogo.m.fundador.nome == "Breno Mar" and jogo.m.estudio.pais == "KR", "segunda carreira")
	_arquivo("anterior", arquivos[2])
	_arquivo("auto", _dados(jogo.m))
	_avancar()
	var b := _dados(jogo.m)
	_lata(3)
	_arquivo("manual3", b)
	_arquivo("manual1", arquivos[0])
	_arquivo("manual2", arquivos[1])
	_sair()
	_ok(_estante().size() == 5, "há cinco carreiras na estante")
	_fichas(b)
	_retomar("anterior", arquivos[2], b)
	_retomar("manual1", arquivos[0], arquivos[2])
	_retomar("manual3", b, arquivos[0])
	_retomar("manual2", arquivos[1], b)
	_retomar("auto", arquivos[1], b)

	# Simula uma falha de escrita da automática depois de iniciar a cópia da anterior.
	var destino := Mundo.PASTA.path_join("auto.tmp")
	_ok(DirAccess.make_dir_absolute(destino) == OK, "simulação de destino indisponível")
	_abrir("anterior")
	_ok(jogo.m == null and not jogo.get_child(0).aviso.text.is_empty(), "a falha mantém o menu e informa a pessoa")
	_arquivo("auto", arquivos[1])
	_arquivo("anterior", b)
	_ok(DirAccess.remove_absolute(destino) == OK, "escrita disponível novamente")
	if not jogo.m: _retomar("anterior", b, arquivos[1])
	_apaga(arquivos[2])
	_vindas()
	_acervo()
	print("%d verificações, %d falhas" % [feitos, falhas])
	return mini(falhas, 1)


## A estante lê uma ficha miúda ao lado da partida; quando ela falta, é refeita a partir do arquivo inteiro.
func _fichas(b: Dictionary) -> void:
	var f := Mundo.ficha_vaga("manual3")
	_ok(f.estudio == "Brisa Cinema" and f.fundador == "Breno Mar" and int(f.semana) == int(b.semana), "a ficha resume a carreira")
	_ok(not f.marca.is_empty() and f.marca.nome == "Brisa Cinema", "a ficha leva a marca para a estante")
	_ok(DirAccess.remove_absolute(Mundo.PASTA.path_join("manual3.ficha")) == OK, "a ficha fica ao lado da partida")
	var g := Mundo.ficha_vaga("manual3")
	_ok(g.estudio == f.estudio and int(g.semana) == int(f.semana) and FileAccess.file_exists(Mundo.PASTA.path_join("manual3.ficha")), "a ficha perdida é refeita")
	_ok(Mundo.ficha_vaga("copia9").is_empty(), "vaga vazia não tem ficha")


func _apaga(resta: Dictionary) -> void:
	var b := _estante("apaga")
	b.manual2.pressed.emit()
	_ok(Mundo.existe("manual2"), "apagar pede um segundo clique")
	_latas("apaga").manual2.pressed.emit()
	_ok(not Mundo.existe("manual2") and not FileAccess.file_exists(Mundo.PASTA.path_join("manual2.ficha")), "o segundo clique apaga a partida e a ficha")
	_ok(_latas("vaga").size() == 4 and Mundo.existe("manual1") and Mundo.existe("manual3"), "as outras carreiras continuam na estante")
	_ok(not resta.is_empty(), "o teste guardou a carreira A")


## O jogo se chamava Claquete e guardava as partidas em outra pasta.
func _vindas() -> void:
	var raiz := OS.get_environment("FILMDOM_TESTE_VAGAS")
	var de := raiz.path_join("antiga")
	var para := raiz.path_join("nova")
	DirAccess.make_dir_recursive_absolute(de.path_join("partidas"))
	DirAccess.make_dir_recursive_absolute(para)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(Mundo.PASTA).path_join("manual1.sav"), de.path_join("partidas/manual1.sav"))
	FileAccess.open(de.path_join("partidas/visuais.json"), FileAccess.WRITE).store_string("[]")
	FileAccess.open(de.path_join("preferencias.cfg"), FileAccess.WRITE).store_string("[jogo]\nescala=1.1\n")
	var antes := FileAccess.get_md5(de.path_join("partidas/manual1.sav"))
	_ok(Mudanca.trazer(de, para) == 1, "traz a partida do nome antigo")
	_ok(FileAccess.file_exists(para.path_join("partidas/visuais.json")) and FileAccess.file_exists(para.path_join("preferencias.cfg")), "os visuais guardados e as preferências vêm junto")
	_ok(antes != "" and FileAccess.get_md5(para.path_join("partidas/manual1.sav")) == antes and FileAccess.get_md5(de.path_join("partidas/manual1.sav")) == antes, "a cópia é igual e a de origem fica")
	FileAccess.open(para.path_join("partidas/visuais.json"), FileAccess.WRITE).store_string("[1]")
	_ok(Mudanca.trazer(de, para) == 0 and FileAccess.get_file_as_string(para.path_join("partidas/visuais.json")) == "[1]", "não traz duas vezes nem escreve por cima")
	_ok(Mudanca.trazer(raiz.path_join("nada"), para) == 0, "sem jogo antigo, segue normal")


func _acervo() -> void:
	# A busca vazia precisa trazer tudo. Em GDScript, "" in "filme" é falso.
	var m := Mundo.novo("Acervo do Sul", "medio", 2027, "BR", 908)
	var f := m.comprar_roteiro(m.roteiros[0].id)
	f.merge({"fase": "catalogo", "titulo": "Estação das Flores", "lancado": 1, "favorito": true, "memoria_pessoal": "A luz era azul."}, true)
	var s := Series.criar(m, {"formato": "curta", "genero": "drama", "titulo": "Mar de Outubro"})
	s.estreou = 2
	s.temporadas.append({"aud": [0.2], "critica": 78.0})
	m.semana = 4
	_ok(m.salvar("acervo") == OK, "salva filmes e séries")
	var tela = load("res://scripts/ui/tela_cinemateca.gd").new()
	tela.m = Mundo.abrir("acervo")
	var antes: int = tela.m.rng.state
	var obras: Array = tela._lista()
	_ok(obras.size() == 2 and obras[0].id == s.id, "a coleção abre com todos os lançamentos em ordem")
	tela.est.tipo = "favorito"
	_ok(tela._lista().size() == 1 and tela.m.filmes[f.id].memoria_pessoal == "A luz era azul.", "notas e favoritos persistem ao carregar")
	tela.est = {"busca": "OUTUBRO", "tipo": "serie"}
	var filtradas: Array = tela._lista()
	_ok(filtradas.size() == 1 and filtradas[0].id == s.id and tela.m.rng.state == antes, "a busca na TV ignora maiúsculas e preserva os sorteios")
	tela.free()
