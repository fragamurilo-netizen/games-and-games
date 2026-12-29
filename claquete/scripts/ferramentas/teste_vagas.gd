extends RefCounted
## Exercita os botões de pausa e o seletor de partidas. Somente com um diretório de dados descartável.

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


func _seletor() -> OptionButton:
	for o in jogo.get_child(0).find_children("*", "OptionButton", true, false):
		if o.item_count and o.get_item_text(0) == "Automática": return o
	return null


func _abrir(nome: String) -> void:
	var o := _seletor()
	if o:
		for i in o.item_count:
			if o.get_item_text(i) != nome: continue
			o.select(i)
			o.item_selected.emit(i)
			_botao(jogo.get_child(0), "Continuar")
			return
	_ok(false, "vaga indisponível · " + nome)


func _pausa(nome: String) -> void:
	jogo.menu_pausa()
	_botao(jogo.camada, nome)


func _sair() -> void:
	_pausa("Salvar e voltar ao menu")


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


func _retomar(nome: String, esperado: Dictionary, anterior: Dictionary) -> void:
	_abrir(nome)
	_ok(_dados(jogo.m) == esperado, "recupera a carreira em " + nome)
	_arquivo("auto", esperado)
	_arquivo("anterior", anterior)
	if jogo.m: _sair()


func rodar(raiz: Node) -> int:
	# A ferramenta não pode gravar uma vaga pessoal. O CI passa a mesma pasta temporária nas duas variáveis.
	var pasta := OS.get_environment("CLAQUETE_TESTE_VAGAS")
	if pasta.is_empty() or pasta != OS.get_environment("XDG_DATA_HOME") or not ProjectSettings.globalize_path("user://").begins_with(pasta.path_join("godot/")) or DirAccess.dir_exists_absolute(Mundo.PASTA):
		print("FALHOU: use uma pasta XDG_DATA_HOME nova, exclusiva do teste de vagas.")
		return 1
	jogo = raiz
	jogo.mostrar_menu()
	await jogo.get_tree().process_frame
	_ok(not Mundo.existe() and not _seletor(), "instalação limpa")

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
	_botao(jogo.camada, "Opções")
	_botao(jogo.camada, "Ampliada")
	_ok(is_equal_approx(jogo.get_window().content_scale_factor, 1.1), "a escala muda sem sair da partida")
	_botao(jogo.camada, "Normal")
	_botao(jogo.camada, "Voltar à pausa")
	_botao(jogo.camada, "Guia da semana   ·   F1")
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
		_pausa("Arquivo %d" % (i + 1))
	for i in 3: _arquivo("manual%d" % (i + 1), arquivos[i])
	_pausa("Arquivo 1 •")
	_botao(jogo.camada, "Voltar")
	_arquivo("manual1", arquivos[0])
	_botao(jogo.camada, "Salvar e voltar ao menu")
	_arquivo("auto", arquivos[2])
	# Se o aviso de salvamento ficar preso à raiz, ele tenta ocultar um painel já liberado.
	await jogo.get_tree().create_timer(3.5).timeout

	# A segunda carreira usa outra pessoa, ano, cidade, país e fonte de capital.
	menu = jogo.get_child(0)
	_botao(menu, "Criar minha carreira")
	menu.opt.civil = "Breno Oliveira"
	menu.opt.artistico = "Breno Mar"
	menu.criacao.estudio = "Brisa Cinema"
	menu.criacao.semente = "942"
	menu.criacao.bastidor = 0
	menu.opt.capital = "credito"
	menu.onde.merge({"ano": 2025, "iso": "KR", "cidade": "seul"}, true)
	menu.etapa(4)
	_botao(menu, "Abrir o estúdio")
	_ok(jogo.m.fundador.nome == "Breno Mar" and jogo.m.estudio.pais == "KR", "segunda carreira")
	_arquivo("anterior", arquivos[2])
	_arquivo("auto", _dados(jogo.m))
	_avancar()
	var b := _dados(jogo.m)
	_pausa("Arquivo 3 •")
	_botao(jogo.camada, "Substituir")
	_arquivo("manual3", b)
	_arquivo("manual1", arquivos[0])
	_arquivo("manual2", arquivos[1])
	_sair()
	_ok(_seletor() != null and _seletor().item_count == 5, "há cinco opções ao continuar")
	_retomar("Carreira anterior", arquivos[2], b)
	_retomar("Arquivo 1", arquivos[0], arquivos[2])
	_retomar("Arquivo 3", b, arquivos[0])
	_retomar("Arquivo 2", arquivos[1], b)
	_retomar("Automática", arquivos[1], b)

	# Simula uma falha de escrita da automática depois de iniciar a cópia da anterior.
	var destino := Mundo.PASTA.path_join("auto.tmp")
	_ok(DirAccess.make_dir_absolute(destino) == OK, "simulação de destino indisponível")
	_abrir("Carreira anterior")
	_ok(jogo.m == null and not jogo.get_child(0).aviso.text.is_empty(), "a falha mantém o menu e informa a pessoa")
	_arquivo("auto", arquivos[1])
	_arquivo("anterior", b)
	_ok(DirAccess.remove_absolute(destino) == OK, "escrita disponível novamente")
	if not jogo.m: _retomar("Carreira anterior", b, arquivos[1])
	_acervo()
	print("%d verificações, %d falhas" % [feitos, falhas])
	return mini(falhas, 1)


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
