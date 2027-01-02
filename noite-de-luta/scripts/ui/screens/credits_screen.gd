extends BaseScreen
## Créditos: a marca, a versão, quem assina (data/credits.json), do que o jogo é feito (com as
## licenças, que a Godot e a fonte pedem que acompanhem o jogo), o aviso de universo fictício e
## a nota de privacidade.

const DATA := "res://data/credits.json"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Créditos"
	show_nav = false
	max_content_width = 820.0


static func signature() -> Array:
	var out: Array = []
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f == null:
		return out
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return out
	for line: Variant in (d as Dictionary).get("assinatura", []):
		if line is Array and (line as Array).size() >= 2 and String(line[1]).strip_edges() != "":
			out.append([String(line[0]), String(line[1]).strip_edges()])
	return out


func refresh() -> void:
	var c := reset()
	c.add_child(UIKit.gap(UITokens.S2))
	c.add_child(BrandLogo.new(150.0, 96))
	var ver := UIKit.label("Versão %s" % GameManager.app_version(), "Muted")
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(ver)

	var game := UIKit.card()
	game.add_child(UIKit.section("O jogo"))
	game.add_child(UIKit.label("CagePulse MMA é um jogo de gestão de MMA. Como empresário, você monta uma equipe e leva seus lutadores até o cinturão. Como presidente, você comanda a liga: monta os eventos, negocia a TV e responde aos sócios.", "Muted", true))
	for line: Array in signature():
		game.add_child(UIKit.kv(String(line[0]), String(line[1])))
	c.add_child(UIKit.card_panel(game))

	c.add_child(UIKit.section_header("Feito com"))
	c.add_child(UIKit.menu_group([
		UIKit.menu_row("gear", "Godot Engine %s" % _engine_version(), "Motor do jogo. Licença MIT.", func(): UIManager.push("licenses", {"doc": "godot"})),
		UIKit.menu_row("book", "Archivo", "Letra dos menus e dos cartazes, de Omnibus-Type.", func(): UIManager.push("licenses", {"doc": "archivo"})),
		UIKit.menu_row("book", "Barlow", "Letra da transmissão da luta, de Jeremy Tribby.", func(): UIManager.push("licenses", {"doc": "barlow"})),
		UIKit.menu_row("book", "Cage Pulse Jornal", "Letra do Combate, feita da Noticia Text, de JM Solé.", func(): UIManager.push("licenses", {"doc": "jornal"})),
		UIKit.menu_row("book", "Saira", "Letra da marca, de Omnibus-Type.", func(): UIManager.push("licenses", {"doc": "saira"})),
		UIKit.menu_row("book", "Anton e Oswald", "Letras dos uniformes, de Vernon Adams e outros.", func(): UIManager.push("licenses", {"doc": "kit"})),
		UIKit.menu_row("book", "Noto Sans", "Letras do russo e do chinês, do Google.", func(): UIManager.push("licenses", {"doc": "noto"})),
		UIKit.menu_row("book", "FluidR3_GM", "Instrumentos gravados da trilha e dos sons, de Frank Wen. Licença MIT.", func(): UIManager.push("licenses", {"doc": "fluid"})),
		UIKit.menu_row("book", "Bandeiras", "Bandeiras dos países, de flag-icons e country-flag-icons. Licença MIT.", func(): UIManager.push("licenses", {"doc": "bandeiras"})),
		UIKit.menu_row("book", "Mapa do mundo", "Costa, fronteiras e cidades da Natural Earth (domínio público) e da GeoNames (CC BY 4.0).", func(): UIManager.push("licenses", {"doc": "mapa"})),
		UIKit.menu_row("book", "Vozes da cabine", "Narração da luta com vozes sintéticas do Kokoro (Apache 2.0) e do Piper (gravações CC0).", func(): UIManager.push("licenses", {"doc": "vozes"})),
		UIKit.menu_row("archive", "Componentes da Godot", "Avisos de direitos autorais e licenças de terceiros.", func(): UIManager.push("licenses")),
	]))

	var fic := UIKit.card()
	fic.add_child(UIKit.section("Carreiras"))
	fic.add_child(UIKit.label("Atletas, equipes, ligas e eventos deste jogo são fictícios. As lutas da carreira são simulações." if Edition.store else "O mundo real usa dados esportivos publicados. O mundo fictício adapta os elencos e campeonatos com outros nomes. As lutas da carreira são simulações.", "Muted", true))
	fic.add_child(UIKit.section("Luta em 3D"))
	fic.add_child(UIKit.label("Corpo a partir do MakeHuman e da anatomia do Human Base Meshes, do Blender Studio, pele de Toigo (CC0). Tatuagens a partir de gravuras em domínio público do Openclipart e da Grande Onda, de Hokusai, com letras do Google Fonts (OFL). Pontos do rosto pelo MediaPipe, do Google (Apache 2.0). Movimentos: The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.", "Muted", true))
	fic.add_child(UIKit.label("Chutes de caratecas gravados por A. Szczęsna, M. Błaszczyszyn e M. Pawlyta (CC0). Quedas, passagens e raspagens a partir do GrappleMap, de Eelis van der Weegen (domínio público).", "Muted", true))
	if not Edition.store:
		fic.add_child(UIKit.section("Música das entradas"))
		fic.add_child(UIKit.label("Trechos de 30 segundos tocados pelo Deezer, sem cópia no aparelho. Os direitos são dos artistas e das gravadoras.", "Muted", true))
	c.add_child(UIKit.card_panel(fic))

	var priv := UIKit.card()
	priv.add_child(UIKit.section("Privacidade"))
	priv.add_child(UIKit.label("A carreira fica no aparelho e funciona offline. A internet só é usada quando você baixa um pacote em Mods." if Edition.store else "A carreira fica no aparelho e funciona offline. Buscar fotos e históricos online envia a consulta aos sites esportivos.", "Muted", true))
	c.add_child(UIKit.card_panel(priv))

	var bye := UIKit.label("Obrigado por jogar.", "Muted")
	bye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(bye)


static func _engine_version() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d" % [int(v["major"]), int(v["minor"]), int(v["patch"])]
