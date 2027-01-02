extends BaseScreen
## Licenças. Sem parâmetro, a lista dos componentes que a Godot traz dentro dela (vem da própria
## engine: `Engine.get_copyright_info`). Com `component`, os avisos de um deles. Com `license`,
## o texto de uma licença. Com `doc`, o de uma peça do jogo (`DOCS`).

const FONTS := "res://assets/fonts/OFL-%s.txt"
## Peça: [nome, de quem é e para que serve, arquivos com o texto da licença, o que mostrar sem eles].
const DOCS := {
	"godot": ["Godot Engine", "Este jogo usa a Godot Engine, distribuída sob a licença MIT. O texto da licença, como ela pede, segue abaixo.", [], ""],
	"archivo": ["Archivo", "Os menus e os cartazes usam a fonte Archivo, de Omnibus-Type, distribuída sob a SIL Open Font License 1.1. O texto da licença segue abaixo.", ["Archivo"], ""],
	"barlow": ["Barlow", "A transmissão da luta usa a fonte Barlow, de Jeremy Tribby, distribuída sob a SIL Open Font License 1.1. O texto da licença segue abaixo.", ["Barlow"], ""],
	"jornal": ["Cage Pulse Jornal", "Os textos do Combate usam a Cage Pulse Jornal, feita a partir da fonte Noticia Text, de JM Solé, distribuída sob a SIL Open Font License 1.1. O texto da licença segue abaixo.", ["NoticiaText"], ""],
	"saira": ["Saira", "A marca usa a fonte Saira, de Omnibus-Type, distribuída sob a SIL Open Font License 1.1. O texto da licença segue abaixo.", ["Saira"], ""],
	"kit": ["Anton e Oswald", "As letras dos uniformes usam também as fontes Anton e Oswald, de Vernon Adams e outros, distribuídas sob a SIL Open Font License 1.1. Os textos das licenças seguem abaixo.", ["Anton", "Oswald"], ""],
	"noto": ["Noto Sans", "Para o russo e o chinês, o jogo usa partes das fontes Noto Sans e Noto Sans SC, do Google, distribuídas sob a SIL Open Font License 1.1. Os textos das licenças seguem abaixo.", ["NotoSans", "NotoSansSC"], ""],
	"fluid": ["FluidR3_GM", "A trilha e os sons da luta usam instrumentos gravados do banco FluidR3_GM, de Frank Wen, distribuído sob a licença MIT. O texto da licença, como ela pede, segue abaixo.",
		["res://assets/audio/LICENCA_FLUIDR3.txt"], "FluidR3_GM, Copyright (c) 2000-2002, 2008 Frank Wen. MIT License."],
	"vozes": ["Vozes da cabine", "A narração da luta usa vozes sintéticas. As vozes em inglês e a do narrador em espanhol vêm do modelo Kokoro-82M, de hexgrad, sob a licença Apache 2.0. As demais vêm do Piper, treinadas em gravações CC0. O texto da licença segue abaixo.",
		["res://assets/audio/LICENCA_KOKORO.txt"], "Apache License 2.0: https://www.apache.org/licenses/LICENSE-2.0"],
	"bandeiras": ["Bandeiras", "As bandeiras dos países vêm de flag-icons, de Panayiotis Lipiridis, e de country-flag-icons, de Nikolay Kuchumov, distribuídas sob a licença MIT. Os textos das licenças seguem abaixo.",
		["res://assets/ui/ranking/LICENSE-flag-icons.txt", "res://assets/ui/ranking/LICENSE-country-flag-icons.txt"], "flag-icons, Copyright (c) 2013 Panayiotis Lipiridis. country-flag-icons. MIT License."],
	"mapa": ["Mapa do mundo", "O mapa usa a costa, as fronteiras e as cidades da Natural Earth, em domínio público, pelo pacote world-atlas, de Michael Bostock. As cidades que ela não traz vêm da GeoNames, sob a licença Creative Commons Attribution 4.0, com a posição arredondada.",
		["res://assets/ui/mundo/LICENCA_MAPA.txt"], "Natural Earth (domínio público), world-atlas (ISC), GeoNames (CC BY 4.0): https://creativecommons.org/licenses/by/4.0/"],
}


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 820.0
	if p.has("doc"):
		screen_title = DOCS[_known(String(p["doc"]))][0]
	elif p.has("license"):
		screen_title = String(p["license"])
	elif p.has("component"):
		screen_title = "Avisos"
	else:
		screen_title = "Componentes"


static func _known(which: String) -> String:
	return which if DOCS.has(which) else "archivo"


func refresh() -> void:
	var c := reset()
	if params.has("doc"):
		_doc(c, _known(String(params["doc"])))
	elif params.has("license"):
		_text(c, String(Engine.get_license_info().get(String(params["license"]), "")))
	elif params.has("component"):
		_component(c, int(params["component"]))
	else:
		_list(c)


func _doc(c: VBoxContainer, which: String) -> void:
	var it: Array = DOCS[which]
	c.add_child(UIKit.label(String(it[1]), "Muted", true))
	if which == "godot":
		_text(c, Engine.get_license_text())
		return
	for path: String in it[2]:
		var f := FileAccess.open(path if path.begins_with("res://") else FONTS % path, FileAccess.READ)
		_text(c, f.get_as_text() if f != null else (String(it[3]) if it[3] != "" else "SIL Open Font License 1.1: https://openfontlicense.org"))


## Texto longo de licença num cartão. Vai como veio (em inglês, sem tradução automática).
func _text(c: VBoxContainer, text: String) -> void:
	var card := UIKit.card()
	var l := UIKit.label(_reflow(text), "Small", true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	card.add_child(l)
	c.add_child(UIKit.card_panel(card))


## Os textos vêm quebrados a cada 80 letras; aqui as linhas de um parágrafo se juntam de novo e
## a tela quebra onde couber. Continuam em linha própria os itens de lista, o que vem depois
## de uma linha curta (títulos) e some o tracejado que separa as partes.
static func _reflow(text: String) -> String:
	var item := RegEx.create_from_string("^(\\d+[.)]|[-*•]|\\([a-z0-9]+\\))\\s")
	var out: Array = []
	for para: String in text.replace("\r", "").split("\n\n", false):
		var lines: Array = []
		var prev_len := 0
		for raw: String in para.split("\n", false):
			var line := raw.strip_edges()
			if line == "" or line.lstrip("-=_ ") == "":
				prev_len = 0
				continue
			if lines.is_empty() or prev_len < 45 or item.search(line) != null:
				lines.append(line)
			else:
				lines[lines.size() - 1] = String(lines[lines.size() - 1]) + " " + line
			prev_len = line.length()
		if not lines.is_empty():
			out.append("\n".join(lines))
	return "\n\n".join(out)


func _list(c: VBoxContainer) -> void:
	c.add_child(UIKit.label("A Godot Engine inclui os componentes abaixo. Toque em um deles para ver os avisos de direitos autorais e a licença.", "Muted", true))
	var info := Engine.get_copyright_info()
	var rows := UIKit.vbox(UITokens.S1)
	c.add_child(rows)
	UIKit.fill_rows(rows, info.size(), func(i: int) -> Control:
		var comp: Dictionary = info[i]
		var row := UIKit.menu_row("", String(comp["name"]), ", ".join(_licenses(comp)), func(): UIManager.push("licenses", {"component": i}))
		for l in row.find_children("*", "Label", true, false):
			(l as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		return row, 14, 12)


## As licenças citadas num componente, sem repetir ("Expat and Zlib" vira as duas).
static func _licenses(comp: Dictionary) -> Array:
	var out: Array = []
	for p: Dictionary in comp.get("parts", []):
		for name: String in String(p.get("license", "")).replace(" and ", "|").replace(" or ", "|").split("|", false):
			var n := name.strip_edges()
			if n != "" and n not in out:
				out.append(n)
	return out


func _component(c: VBoxContainer, index: int) -> void:
	var info := Engine.get_copyright_info()
	if index < 0 or index >= info.size():
		return
	var comp: Dictionary = info[index]
	var head := UIKit.label(String(comp["name"]), "H2", true)
	head.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	c.add_child(head)
	for p: Dictionary in comp.get("parts", []):
		var card := UIKit.card()
		var lines: Array = []
		for cr: String in p.get("copyright", []):
			lines.append("© " + cr)
		var l := UIKit.label("\n".join(lines), "Small", true)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(l)
		card.add_child(UIKit.kv("Licença", String(p.get("license", ""))))
		c.add_child(UIKit.card_panel(card))
	var known := Engine.get_license_info()
	var rows: Array = []
	for name: String in _licenses(comp):
		if known.has(name):
			rows.append(UIKit.menu_row("book", name, "Ler o texto da licença", func(): UIManager.push("licenses", {"license": name})))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))
