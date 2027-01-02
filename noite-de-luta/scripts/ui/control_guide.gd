class_name ControlGuide
extends RefCounted
## A folha de comandos da luta jogada, com o desenho dos botões do controle ligado ou as
## teclas. A pausa da luta, as opções e a ajuda do controle abrem a mesma folha.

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
		["", "Escolha Socar nas opções abaixo. Em pé, o analógico direito vira as duas mãos. No clinch e no chão ele continua agarrando."],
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


## Preferências do modo jogo. `changed` avisa a tela que estiver aberta.
static func options(changed: Callable = Callable()) -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S2)
	var save := func():
		AppSettings.save_settings()
		if changed.is_valid():
			changed.call()
	v.add_child(UIKit.label(I18n.t("Comandos da luta"), "Muted"))
	v.add_child(UIKit.segment([["jogo", I18n.t("Jogo")], ["painel", I18n.t("Painel de ações")]], AppSettings.fight_controls, func(k: String):
		AppSettings.fight_controls = k
		save.call()))
	v.add_child(UIKit.label(I18n.t("Analógico direito em pé"), "Muted"))
	v.add_child(UIKit.segment([["agarrar", I18n.t("Agarrar")], ["socar", I18n.t("Socar")]], AppSettings.pad_right, func(k: String):
		AppSettings.pad_right = k
		save.call()))
	v.add_child(UIKit.label(I18n.t("Transições no analógico direito"), "Muted"))
	v.add_child(UIKit.segment([["amador", I18n.t("Amador: empurrar")], ["pro", I18n.t("Pro: quarto de volta")]], AppSettings.pad_level, func(k: String):
		AppSettings.pad_level = k
		save.call()))
	v.add_child(UIKit.label(I18n.t("Botões de toque"), "Muted"))
	v.add_child(UIKit.segment([["0", "85%"], ["1", "100%"], ["2", "105%"]], str(AppSettings.pad_size), func(k: String):
		AppSettings.pad_size = int(k)
		save.call()))
	v.add_child(UIKit.label(I18n.t("Altura dos controles"), "Muted"))
	v.add_child(UIKit.segment([["0", I18n.t("Acima")], ["1", I18n.t("Padrão")], ["2", I18n.t("Abaixo")]], str(AppSettings.pad_position), func(k: String):
		AppSettings.pad_position = int(k)
		save.call()))
	v.add_child(UIKit.label(I18n.t("Arraste do bloqueio ao golpe para responder com o mesmo polegar."), "Small", true))
	return v


## Com `first` a folha mostra só os capítulos daquele assunto: quem está no ringue não precisa do chão.
static func pages(gamepad: bool, first := "") -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S1)
	var order: Array = PAGES.filter(func(p: Array) -> bool: return p[0] == first)
	if order.is_empty():
		order = PAGES
	else:
		order.append_array(PAGES.filter(func(p: Array) -> bool: return String(p[0]).contains(first.to_lower())))
	for page: Array in order:
		v.add_child(UIKit.section_header(I18n.t(page[0])))
		for row: Array in page[1]:
			var line := UIKit.hbox(UITokens.S2)
			var text := UIKit.label(I18n.t(row[1]), "Small", true)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not String(row[0]).is_empty():
				line.add_child(Keys.new(row[0], gamepad))
			line.add_child(text)
			v.add_child(line)
	return v


static func open(first := "") -> Control:
	var col := UIKit.vbox(UITokens.S2)
	col.custom_minimum_size.x = minf(600.0, UILayout.viewport.x - 112.0)
	col.add_child(UIKit.label(I18n.t("Comandos da luta"), "H2"))
	var ids := Input.get_connected_joypads()
	var caption := Input.get_joy_name(ids[0]) if not ids.is_empty() else I18n.t("Conecte o controle por USB ou Bluetooth.")
	var device := UIKit.label(caption, "Meta", true)
	device.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(device)
	# No celular sem controle os desenhos ainda servem: a ordem dos botões na tela é a mesma.
	col.add_child(pages(not ids.is_empty() or DisplayServer.is_touchscreen_available(), first))
	col.add_child(UIKit.button(I18n.t("Fechar"), "PrimaryButton", UIManager.close_modal))
	return UIManager.show_modal(col)
