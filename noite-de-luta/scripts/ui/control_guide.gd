class_name ControlGuide
extends RefCounted
## A folha de golpes da luta jogada, com o desenho dos botões do controle ligado ou as
## teclas. A pausa da luta, as opções e a ajuda do controle mostram as mesmas páginas.

const Pad := preload("res://scripts/ui/components/play_pad.gd")
## Cada linha: peças (vírgula separa as que se apertam juntas) e o que acontece.
const PAGES := [
	["Em pé", [
		["oeste|norte", "Soco com a mão esquerda ou direita"],
		["sul|leste", "Chute com a perna esquerda ou direita"],
		["le_frente,oeste", "Golpe forte. Para trás sai o golpe de baixo para cima"],
		["l1,norte", "Golpe técnico: chute alto, cotovelo, giratório e o da escola do atleta"],
		["l2,sul", "Golpe baixo: soco no corpo ou chute na perna"],
		["l1,le_tras", "Recue e segure Técnica. No toque, deslize de Técnica até o membro. Na base canhota, inverta os lados."],
		["l1,le_tras,oeste", "Jab chicote com a mão da frente. Volta rápido para a guarda."],
		["l1,le_tras,norte", "Soco bolo com a mão de trás. Entre por baixo na curta distância."],
		["l1,le_tras,sul", "Chute de contenção com a perna da frente. Use a sola na coxa para frear o avanço."],
		["l1,le_tras,leste", "Chute brasileiro com a perna de trás. Ameace embaixo e vire o quadril para atingir o rosto."],
		["le_frente", "Toque seco: passo. Segure para andar"],
		["l3", "Avançar de uma vez. Golpeie no caminho"],
		["r3", "Trocar de base"],
		["dpad", "Provocar"]]],
	["Defesa", [
		["r1", "Bloqueio alto. No tempo certo, apara o soco"],
		["r2", "Bloqueio baixo: protege corpo e pernas, deixa a cabeça"],
		["r1,le_frente", "Pêndulo por baixo do gancho. Cuidado com uppercuts e joelhos."],
		["r1,le_gira", "Gire sem soltar para emendar esquivas. Parar segura a cabeça fora da linha"],
		["r1,r2,le_frente", "Incline o tronco com os pés parados. Solte a mão do lado para onde inclinou"],
		["le_tras,norte", "Na saída do pêndulo, responda com uppercut"],
		["l2,oeste", "Alterne com o soco no corpo para quebrar a leitura do rival"],
		["oeste|norte", "Use o jab quando o rival abre o ombro para cortar o golpe largo"],
		["r1,r2,oeste", "Finta de golpe"],
		["r1,r2,ld_frente", "Finta de queda"],
		["ld_tras", "Segure para trancar queda, clinch e transição"],
		["ld_baixo", "Checar o chute baixo"],
		["ld_cima", "Agarrar o golpe alto na hora em que ele vem"]]],
	["Socar com o analógico", [
		["", "Escolha Socar em Opções, Controles. Em pé, o analógico direito vira as duas mãos. No clinch e no chão ele continua agarrando."],
		["ld_no|ld_ne", "Jab e direto. A metade esquerda é a mão esquerda. Reto para cima, as mãos se alternam"],
		["ld_tras|ld_frente", "Ganchos"],
		["ld_so|ld_se", "Uppercuts"],
		["l2,ld_frente", "O mesmo soco no corpo"],
		["l1,ld_frente", "O mesmo soco com mais força. Colado, sai cotovelo"],
		["le_frente,ld_no", "Os pés mudam o soco: entrando, saindo ou circulando"],
		["oeste", "Clinch. Com L1, empurra para abrir espaço"],
		["norte", "Queda. Se o rival vier nas suas pernas, defende"],
		["r2,sul", "Checar o chute baixo"],
		["r1,leste", "Agarrar o golpe alto"],
		["l2,r2", "Segure para trancar a base"],
		["r1,r2,ld_ne", "Finta de soco"]]],
	["Quedas e clinch", [
		["ld_frente", "Clinch"],
		["l1,ld_frente", "Empurrar quem colou, para abrir espaço"],
		["l2,ld_frente", "Queda"],
		["ld_gira", "Defendeu a queda? Gire e insista"],
		["oeste|norte", "Cotovelos na curta distância"],
		["l1,norte", "Soco curto por dentro da guarda"],
		["l2,ld_cima", "Prenda a nuca para preparar a joelhada. No Pro, use o quarto de volta menor."],
		["l2,ld_baixo", "Passe o braço por dentro para soltar a nuca ou preparar o giro"],
		["", "Depois de ganhar o braço, mantenha o analógico esquerdo para cima ou para baixo por meio segundo. Domine ou solte para girar."],
		["le_gira", "Preso na grade: ande de lado, finja para um lado e saia pelo outro. O botão acende quando o quadril está livre"],
		["le_frente", "Prendendo na grade: empurre para manter o peso e acompanhe o passo dele para os lados"],
		["r2", "Bloqueie no instante da joelhada para abrir o calço"],
		["sul|leste", "No clinch: joelhadas. Com L2, na coxa"],
		["ld_cima|ld_baixo", "Ganhar o braço ou dominar. Com controle, derruba"],
		["l1,sul", "Joelhada com puxada"],
		["l1,ld_cima", "Calço"],
		["l1,ld_baixo", "Cinturada"],
		["l3", "Soltar"]]],
	["Chão", [
		["ld_cima", "Transição menor: passa uma posição"],
		["ld_baixo", "Transição maior: pula uma posição, com mais risco"],
		["ld_gira", "No nível Pro, as transições pedem o quarto de volta"],
		["oeste|norte", "Socos. Com direção, mais fortes. Com L1, cotovelos"],
		["le_frente", "Toque seco: erguer a postura ou, por baixo, puxar o rival"],
		["r1", "Por baixo, proteger o rosto"],
		["l3", "Levantar"],
		["r3", "Finalizar, com a pegada pronta"]]],
	["Finalização", [
		["le_gira|ld_gira", "Mova sua barra pelo octógono com qualquer analógico"],
		["", "Quem ataca cobre a barra do rival e segura. Quem defende foge até a pegada cansar."],
		["", "A vantagem na posição, a técnica e o fôlego aumentam a barra de quem ataca."],
		["r3", "Trocar de chave quando o botão aparecer no meio do anel"],
		["l3", "Largar a chave e manter a posição"]]],
	["Boxe", [
		["oeste|norte", "Jab e direto: a mão esquerda e a direita"],
		["sul|leste", "Ganchos. Com o esquerdo para trás, uppercuts"],
		["ld_gira", "As duas mãos no analógico direito: reto, arco e de baixo para cima"],
		["l2,oeste", "O mesmo soco no corpo"],
		["l1,norte", "O mesmo soco com mais força"],
		["l2,le_gira", "Cabeça solta, com os pés plantados. Para o lado sai da reta, por baixo passa do gancho, para trás foge do uppercut"],
		["r1,le_frente", "Esquiva curta: sai e volta sozinha. Gire sem soltar para levar a cabeça com a guarda no alto"],
		["", "No toque, segure Guarda e mova o direcional. A cabeça vai junto com o polegar."],
		["", "Espere o soco sair. Cabeça parada fora do lugar é achada do mesmo jeito, e balanço sempre igual o rival decora."],
		["", "Quem passa no vazio tomba para a frente. Responda com a mão do lado para onde você saiu: ela está carregada."],
		["r1|r2", "Guarda alta ou baixa. No tempo certo, apara"],
		["r1,r2,oeste", "Finta. Quem cai nela tira a cabeça antes da hora"],
		["l2,r2", "Firmar os pés"],
		["r3", "Amarrar. Com Força, empurra para abrir espaço"]]],
	["Corner do boxe", [
		["le_gira", "Levar a ferramenta até o rosto"],
		["r2", "Apertar. Sangue pede pressão parada, inchaço pede o ferro gelado"],
		["l1|r1", "Trocar de ferramenta"],
		["norte", "Voltar para a luta"]]],
]


class Keys:
	extends Control
	var parts: Array = []
	var pad := true

	func _init(combo: String, gamepad: bool) -> void:
		pad = gamepad
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(182, 40)
		for group in combo.split("|", false):
			if not parts.is_empty():
				parts.append("/")
			for piece in group.split(",", false):
				if not parts.is_empty() and parts.back() != "/":
					parts.append("+")
				parts.append(piece)

	func _draw() -> void:
		var font := Fonts.ui(820, 78)
		var h := 34.0
		var x := 0.0
		var full := 0.0
		var widths: Array[float] = []
		for part: String in parts:
			var w := 16.0
			if part.length() > 1:
				w = PadIcons.width(part, h) if pad else maxf(30.0, font.get_string_size(String(Pad.KEY_NAMES.get(part, part)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 14.0)
				if part == "dpad" and not pad:
					w = 30.0
			widths.append(w)
			full += w + 3.0
		var squeeze := minf(1.0, size.x / maxf(1.0, full))
		for k in parts.size():
			var part: String = parts[k]
			var w := widths[k] * squeeze
			var at := Vector2(x + w * 0.5, size.y * 0.5)
			if part.length() == 1:
				var n := 18
				draw_string(font, at + Vector2(-5, 6), part, HORIZONTAL_ALIGNMENT_LEFT, -1, n, PadIcons.RIM)
			elif pad:
				PadIcons.paint(self, part, at, h * squeeze)
			else:
				var mark := "T" if part == "dpad" else String(Pad.KEY_NAMES.get(part, part))
				var box := StyleBoxFlat.new()
				box.bg_color = PadIcons.INK
				box.border_color = PadIcons.RIM
				box.set_border_width_all(2)
				box.set_corner_radius_all(5)
				draw_style_box(box, Rect2(x, size.y * 0.5 - 15, w, 30))
				var n := roundi(18 * squeeze)
				var wide := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
				draw_string(font, at + Vector2(-wide * 0.5, 6), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color.WHITE)
			x += w + 3.0 * squeeze


## A página do momento da luta: de pé, com o analógico agarrando ou socando, no clinch, no chão ou na finalização.
static func page_for(pos: String, locked: bool) -> int:
	if locked:
		return 5
	match pos:
		"clinch":
			return 3
		"chao":
			return 4
	return 2 if AppSettings.pad_right == "socar" else 0


## Uma página da folha: os botões à esquerda e o que eles fazem.
static func page(i: int, gamepad: bool) -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S1)
	for row: Array in PAGES[clampi(i, 0, PAGES.size() - 1)][1]:
		var line := UIKit.hbox(UITokens.S2)
		var text := UIKit.label(I18n.t(row[1]), "Small", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not String(row[0]).is_empty():
			line.add_child(Keys.new(row[0], gamepad))
		line.add_child(text)
		v.add_child(line)
	return v


## Os capítulos de um assunto: o que leva o nome dele e os que falam dele. Sem assunto, todos.
static func chapters(first := "") -> Array:
	var all := range(PAGES.size())
	if first == "":
		return all
	var mine := all.filter(func(i: int) -> bool: return PAGES[i][0] == first)
	if mine.is_empty():
		return all
	mine.append_array(all.filter(func(i: int) -> bool: return String(PAGES[i][0]).contains(first.to_lower())))
	return mine


## Com `first` a folha mostra só os capítulos daquele assunto: quem está no ringue não precisa do chão.
static func pages(gamepad: bool, first := "") -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S1)
	for i: int in chapters(first):
		v.add_child(UIKit.section_header(I18n.t(PAGES[i][0])))
		v.add_child(page(i, gamepad))
	return v


## No celular sem controle os desenhos ainda servem: a ordem dos botões na tela é a mesma.
static func gamepad_shown() -> bool:
	return not Input.get_connected_joypads().is_empty() or DisplayServer.is_touchscreen_available()


static func open(first := "") -> Control:
	var col := UIKit.vbox(UITokens.S2)
	col.custom_minimum_size.x = minf(600.0, UILayout.viewport.x - 112.0)
	col.add_child(UIKit.label(I18n.t("Golpes"), "H2"))
	var body := UIKit.vbox(0)
	var gamepad := gamepad_shown()
	var tabs: Array = []
	for i: int in chapters(first):
		tabs.append([str(i), PAGES[i][0]])
	var show := func(key: String):
		UIKit.clear(body)
		body.add_child(page(int(key), gamepad))
	col.add_child(UIKit.scroll_tabs(tabs, tabs[0][0], show))
	col.add_child(body)
	show.call(tabs[0][0])
	col.add_child(UIKit.button(I18n.t("Fechar"), "PrimaryButton", UIManager.close_modal))
	return UIManager.show_modal(col)
