extends Node
## Entrada do jogo. Sem argumentos, mostra a abertura (TitleScreen) e, ao escolher Novo jogo,
## monta a cidade e começa a partida ("-- --direto" pula a abertura). Com "-- --tool=NOME", roda
## a ferramenta tools/NOME.gd (testes, sondas, fotos) já com os autoloads carregados:
##   godot --headless --path . -- --tool=check


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tool="):
			var path := "res://tools/%s.gd" % a.substr(7)
			var s: Script = load(path)
			if s == null or not s.can_instantiate():
				push_error("ferramenta não encontrada ou com erro: " + path)
				get_tree().quit(2)
				return
			var n: Node = s.new()
			n.name = "Ferramenta"
			add_child(n)
			return
	# sem ferramenta: abertura com menu; a partida começa quando o jogador escolhe
	if "--direto" in OS.get_cmdline_user_args():
		TitleScreen.apply_options(TitleScreen.load_options())
		start_game()
		return
	var title := TitleScreen.new()
	title.main = self
	add_child(title)


## Começa a partida. A tela de título chama isto (opts {"continuar": true} para carregar o
## jogo salvo). A partida é montada em etapas, um quadro por etapa, debaixo da tela de
## carregamento (LoadingScreen), que some quando dá para jogar.
func start_game(opts := {}) -> void:
	var game_scene: Script = load("res://scripts/game_root.gd")
	var g: Node = game_scene.new()
	g.name = "Jogo"
	if not opts.is_empty():
		g.set_meta("opcoes_inicio", opts)
	var ls := LoadingScreen.new()
	add_child(ls)
	ls.begin(g, self)
