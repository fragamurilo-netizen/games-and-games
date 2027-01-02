extends BaseScreen
## Passo a passo de como criar um mod: dentro do jogo, no computador e como mandar para os outros.
## Cada passo mostra a peça de verdade da tela, com um exemplo já preenchido.

const Mods := preload("res://scripts/ui/screens/mods_screen.gd")
## Pacote de mentira, só para desenhar os exemplos.
const SAMPLE := {"id": "_exemplo", "atletas": {"Alan Peres": {"nome": "Tadeu Montanha", "apelido": "Bigorna"}},
	"academias": {}, "ligas": {"VANTA": {"nome": "Liga Farol", "sigla": "LF", "cor": "#ff8c39"}}}
const BEFORE := {"id": "_exemplo", "atletas": {}, "academias": {}, "ligas": {}}
var _tab := "jogo"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Como criar um mod"
	show_nav = false
	max_content_width = 820.0
	_tab = String(p.get("tab", _tab))


func refresh() -> void:
	var c := reset()
	c.add_child(UIKit.gap(UITokens.S1))
	sections([["jogo", "No jogo"], ["computador", "No computador"], ["mandar", "Compartilhar"]], _tab, func(key: String):
		_tab = key
		params["tab"] = key
		refresh())
	match _tab:
		"computador":
			_steps(c, [
				["Salve as planilhas em branco", "O zip já vem com todos os nomes do jogo e explica as pastas.", null],
				["Preencha o que quiser trocar", "Abra atletas.csv no Excel ou no Google Planilhas. A primeira coluna é o nome no jogo: não mude. Linha em branco fica como está.",
					_sheet([ModTable.PARTS.atletas, ["Alan Peres", "Tadeu Montanha", "Bigorna"], ["Toby Ashford", "", ""]])],
				["Ponha as imagens", "O nome do arquivo é o nome no jogo. Vale JPG, PNG e WebP.",
					_code("atletas/Alan Peres.jpg\nacademias/Albion Elite Team.png\nligas/VANTA.png")],
				["Junte tudo num .zip", "Pode ser só planilha, só foto ou os dois.", null],
				["Abra no jogo", "Em Mods, Explorar, toque em Abrir arquivo do aparelho. No computador, dá para soltar o arquivo em cima da janela do jogo. Se algum nome não bater, o jogo avisa qual.", null]])
			c.add_child(UIKit.button("Salvar planilhas em branco", "PrimaryButton", Mods.blank.bind(self), "table"))
		"mandar":
			_steps(c, [
				["Exporte", "No pacote, toque em Exportar para compartilhar. Sai um arquivo .cagemod com tudo dentro.", null],
				["Mande o arquivo", "Quem recebe abre em Mods, Explorar, Abrir arquivo do aparelho.", null],
				["Ou mande um link", "Guarde o arquivo no Google Drive ou no Dropbox, libere para qualquer pessoa com o link e mande o endereço. Quem recebe cola em Explorar e toca em Baixar.", null],
				["Mudou alguma coisa?", "Exporte e mande de novo. O pacote novo entra no lugar do antigo.", null],
				["Use só o que é seu", "Nomes, fotos e marcas de outras pessoas só com autorização.", null]])
		_:
			_steps(c, [
				["Crie o pacote", "Em Mods, Criar, toque em Criar pacote e dê um nome.", null],
				["Escolha quem mudar", "Procure o atleta, a academia ou a liga e toque no nome.", ModRow.make(BEFORE, "atletas", "Alan Peres", Callable(), I18n.t("Atleta"))],
				["Troque e salve", "Atleta tem nome, apelido e foto. Academia tem nome, escudo e duas cores. Liga tem nome, sigla, escudo, cores, lema e canal de TV.", _pair()],
				["Leve o rosto e o corpo", "Na ficha do atleta, toque em Editar e abra Visual e luta. Mude o que quiser, toque em Levar ao meu pacote e depois em Usar o visual desta carreira.", null],
				["Mude muitos de uma vez", "Em lote, Colar uma lista: um por linha, com o apelido entre parênteses.", _code("Alan Peres = Tadeu Montanha (Bigorna)\nToby Ashford = Raul Quintela (Trovão)")],
				["Veja no jogo", "Saia do pacote e pronto: a carreira aberta já usa os nomes, as fotos e as cores.", null]])
			c.add_child(UIKit.button("Criar pacote", "PrimaryButton", Mods.new_pack, "plus"))


func _steps(c: Container, list: Array) -> void:
	for i in list.size():
		var card := UIKit.card("Card", 10)
		var head := UIKit.hbox(14)
		var number := UIKit.badge(str(i + 1), UIColors.RED, 24, 48)
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(number)
		var title := UIKit.label(list[i][0], "H3", true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(title)
		card.add_child(head)
		card.add_child(UIKit.label(list[i][1], "Body", true))
		if list[i][2] != null:
			card.add_child(list[i][2])
		c.add_child(UIKit.card_panel(card))


func _pair() -> Control:
	var v := UIKit.vbox(0)
	v.add_child(ModRow.make(SAMPLE, "atletas", "Alan Peres", Callable()))
	v.add_child(ModRow.make(SAMPLE, "ligas", "VANTA", Callable()))
	return v


## Texto que o jogador escreve igual: nada aqui é traduzido.
func _code(text: String) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(&"panel", _paper())
	var v := UIKit.vbox(6)
	for line: String in text.split("\n"):
		v.add_child(ModRow._plain(line, "Body"))
	box.add_child(v)
	return box


func _sheet(rows: Array) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(&"panel", _paper())
	var grid := GridContainer.new()
	grid.columns = rows[0].size()
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 8)
	for i in rows.size():
		for cell: String in rows[i]:
			var l := ModRow._plain(cell, "Meta" if i == 0 else "Body")
			l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(l)
	box.add_child(grid)
	return box


func _paper() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = UIColors.SURFACE_2
	s.set_content_margin_all(16)
	return s
