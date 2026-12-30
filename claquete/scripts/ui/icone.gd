class_name Icone
extends RefCounted
## Ícones de linha, 24 por 24, desenhados para o jogo. Icone.no("play", 20, cor) devolve um TextureRect.

const L := {
	"ajustes": "M4 7h9 M18 7h2 M15.500 4.700a2.300 2.300 0 1 0 0.010 0Z M4 16.500h3 M12 16.500h8 M9.500 14.200a2.300 2.300 0 1 0 0.010 0Z",
	"lua": "M19.5 14.5 A8 8 0 1 1 10 4 A6.300 6.300 0 0 0 19.5 14.5 Z", "sol": "M12 8a4 4 0 1 0 0.010 0Z M12 2.500v2.500 M12 19v2.500 M2.500 12h2.500 M19 12h2.500 M5.300 5.300l1.700 1.700 M17 17l1.700 1.700 M18.700 5.300l-1.700 1.700 M7 17l-1.700 1.700",
	"lote": "M12 3.500 L21 8.500 L12 13.500 L3 8.500 Z M3 12.500 L12 17.500 L21 12.500 M3 16.500 L12 21.500 L21 16.500", "selo": "M12 2.800 L14.700 5 L18.200 4.800 L18.900 8.200 L21.700 10.300 L20.200 13.500 L20.700 17 L17.300 17.900 L15.200 20.700 L12 19.300 L8.800 20.700 L6.700 17.900 L3.300 17 L3.800 13.500 L2.300 10.300 L5.100 8.200 L5.800 4.800 L9.300 5 Z M8.500 12 L11 14.500 L15.500 9.500",
	"faisca": "F M12 2 L14 9.500 L21.500 12 L14 14.500 L12 22 L10 14.500 L2.500 12 L10 9.500 Z",
	"play": "F M7 4.5 L20 12 L7 19.5 Z", "pausa": "F M6 4h4v16h-4Z M14 4h4v16h-4Z", "rapido": "F M3 5 L12 12 L3 19 Z M12 5 L21 12 L12 19 Z",
	"turbo": "F M1.5 6 L8.5 12 L1.5 18 Z M8.5 6 L15.5 12 L8.5 18 Z M15.5 6 L22.5 12 L15.5 18 Z", "pular": "F M4 5 L14 12 L4 19 Z M16 5h3.5v14h-3.5Z",
	"desfaz": "M8.5 5.500 L4 10 L8.500 14.500 M4 10 H14.500 a4.800 4.800 0 0 1 0 9.600 H10.500", "refaz": "M15.500 5.500 L20 10 L15.500 14.500 M20 10 H9.500 a4.800 4.800 0 0 0 0 9.600 H13.500",
	"fechar": "M5 5 L19 19 M19 5 L5 19", "voltar": "M14 5 L7 12 L14 19", "avante": "M10 5 L17 12 L10 19", "mais": "M12 5v14 M5 12h14", "menos": "M5 12h14",
	"busca": "M10.5 4a6.5 6.5 0 1 0 0.01 0Z M15.5 15.5 L20.5 20.5", "estrela": "F M12 2.6 L14.9 9 L21.8 9.7 L16.6 14.4 L18.1 21.2 L12 17.7 L5.9 21.2 L7.4 14.4 L2.2 9.7 L9.1 9 Z",
	"estrela_o": "M12 3.6 L14.6 9.4 L20.8 10 L16.1 14.2 L17.5 20.3 L12 17.1 L6.5 20.3 L7.9 14.2 L3.2 10 L9.4 9.4 Z", "ok": "M4.5 12.5 L10 18 L20 6.5",
	"dinheiro": "M3 6.5h18v11h-18Z M12 9a3 3 0 1 0 0.01 0Z M6 9.5v5 M18 9.5v5", "calendario": "M4 6h16v14h-16Z M4 10.5h16 M8 3.5v4 M16 3.5v4", "relogio": "M12 3.5a8.5 8.5 0 1 0 0.01 0Z M12 7.5v5 L15.5 14.5",
	"dado": "M4 6.5a2.5 2.5 0 0 1 2.5 -2.5h11a2.5 2.5 0 0 1 2.5 2.5v11a2.5 2.5 0 0 1 -2.5 2.5h-11a2.5 2.5 0 0 1 -2.5 -2.5Z M8.3 7.8a0.5 0.5 0 1 0 0.01 0Z M15.7 7.8a0.5 0.5 0 1 0 0.01 0Z M12 11.5a0.5 0.5 0 1 0 0.01 0Z M8.3 15.2a0.5 0.5 0 1 0 0.01 0Z M15.7 15.2a0.5 0.5 0 1 0 0.01 0Z",
	"claquete": "M3.5 10h17v10h-17Z M3.5 10 L2.6 6.6 L19.4 2.8 L20.3 6.2 L3.5 10 M7 5.7 L9.2 8.7 M12 4.6 L14.2 7.5 M16.6 3.5 L18.6 6.5", "camera": "M3 8h11v9h-11Z M14 11 L21 7.5 V17.5 L14 14 M6 4.5a1.8 1.8 0 1 0 0.01 0Z M11 4.5a1.8 1.8 0 1 0 0.01 0Z",
	"pessoa": "M12 4a4 4 0 1 0 0.01 0Z M4.5 20.5c0-5 3.4-7.5 7.5-7.5s7.5 2.5 7.5 7.5", "pessoas": "M9 5a3.4 3.4 0 1 0 0.01 0Z M2.5 19.5c0-4.4 3-6.5 6.5-6.5s6.5 2.1 6.5 6.5 M16 5.4a3 3 0 0 1 0 5.8 M17.5 13.4c2.4 0.6 4 2.5 4 6",
	"coracao": "F M12 20.5 C5 15.5 2.8 12 2.8 8.8 A4.7 4.7 0 0 1 12 7 A4.7 4.7 0 0 1 21.2 8.8 C21.2 12 19 15.5 12 20.5 Z", "comentario": "M4 5h16v11h-9.5 L6.5 19.5 V16 H4 Z", "repetir": "M4 11 V8.5 H17 M14 5 L17.5 8.5 L14 12 M20 13 V15.5 H7 M10 12 L6.5 15.5 L10 19",
	"trofeu": "M7.5 4h9v6a4.5 4.5 0 0 1 -9 0Z M7.5 5.5h-4c0 4 1.8 5.5 4.3 5.7 M16.5 5.5h4c0 4 -1.8 5.5 -4.3 5.7 M12 14.5v3.5 M8 20.5h8 M9.5 18h5", "grafico": "M4 4v16h16 M7.5 15.5 L11.5 10.5 L14.5 13 L19.5 6.5", "barras": "M4 20.5h16.5 M6.5 17v-6 M11 17v-11 M15.5 17v-8 M20 17v-4",
	"globo": "M12 3.5a8.5 8.5 0 1 0 0.01 0Z M3.5 12h17 M12 3.5c-5.4 5.4 -5.4 11.6 0 17 M12 3.5c5.4 5.4 5.4 11.6 0 17", "tv": "M3.5 6.5h17v11.5h-17Z M8 21h8 M8 2.8 L12 6.4 L16 2.8", "jornal": "M4 5h13v14.5h-11a2 2 0 0 1 -2 -2Z M17 9h3.5v8.5a2 2 0 0 1 -3.5 1.4 M7 8.5h7 M7 12h7 M7 15.5h4.5",
	"varinha": "M4 20 L14.5 9.5 M17.5 2.8v4.4 M15.3 5h4.4 M20 10.5v3 M18.5 12h3 M10.5 3.5v3 M9 5h3", "lapis": "M4 20 L5 15.5 L16.5 4 L20 7.5 L8.5 19 Z M14 6.5 L17.5 10", "tesoura": "M6 5a2.6 2.6 0 1 0 0.01 0Z M6 13.8a2.6 2.6 0 1 0 0.01 0Z M8.2 9 L20 17.5 M8.2 15 L20 6.5", "nota": "M9 18V5.5 L19 3.5 V16 M6.5 15.5a2.5 2.5 0 1 0 0.01 0Z M16.5 13.5a2.5 2.5 0 1 0 0.01 0Z",
	"olho": "M2.5 12c5 -8 14 -8 19 0c-5 8 -14 8 -19 0Z M12 9a3 3 0 1 0 0.01 0Z", "cadeado_aberto": "M5.5 11h13v9.5h-13Z M8 11V7.5a4 4 0 0 1 7.6 -1.7", "cadeado": "M5.5 11h13v9.5h-13Z M8 11V8a4 4 0 0 1 8 0v3", "alerta": "M12 3.5 L22 20.5 H2 Z M12 10v5 M12 17.6v0.3", "casa": "M3.5 11.5 L12 4 L20.5 11.5 M6 9.8V20h12V9.8",
	"engrenagem": "M18.4 10.2 L21.1 10.4 L21.1 13.6 L18.4 13.8 L17.7 15.3 L19.5 17.3 L17.3 19.5 L15.3 17.7 L13.8 18.4 L13.6 21.1 L10.4 21.1 L10.2 18.4 L8.7 17.7 L6.7 19.5 L4.5 17.3 L6.3 15.3 L5.6 13.8 L2.9 13.6 L2.9 10.4 L5.6 10.2 L6.3 8.7 L4.5 6.7 L6.7 4.5 L8.7 6.3 L10.2 5.6 L10.4 2.9 L13.6 2.9 L13.8 5.6 L15.3 6.3 L17.3 4.5 L19.5 6.7 L17.7 8.7 Z M12 9a3 3 0 1 0 0.01 0Z", "salvar": "M4 4h13l3 3v13h-16Z M8 4v5h7V4 M7.5 20v-6.5h9V20", "bilhete": "M3 7h18v3.2a1.8 1.8 0 0 0 0 3.6V17H3v-3.2a1.8 1.8 0 0 0 0 -3.6Z M14.5 7v10",
	"rolo": "M12 3.5a8.5 8.5 0 1 0 0.01 0Z M12 6.4a1.7 1.7 0 1 0 0.01 0Z M12 14.2a1.7 1.7 0 1 0 0.01 0Z M8 10.3a1.7 1.7 0 1 0 0.01 0Z M16 10.3a1.7 1.7 0 1 0 0.01 0Z", "fogo": "F M12 2.5c1 4 5.5 5.5 5.5 11a5.6 5.6 0 0 1 -11.2 0c0-2.6 1.4-4 2.2-5.6c0.8 1 1.2 1.6 1.4 2.6C11.6 8.600 12.400 5.600 12 2.500Z",
	"sobe": "F M12 5 L20 18 H4 Z", "desce": "F M12 19 L4 6 H20 Z", "teclado": "M2.500 7h19v10.500h-19Z M6 10.500h0.300 M9 10.500h0.300 M12 10.500h0.300 M15 10.500h0.300 M18 10.500h0.300 M7.500 14.200h9", "lista": "M8.500 6h12 M8.500 12h12 M8.500 18h12 M4 6h0.300 M4 12h0.300 M4 18h0.300", "grade": "M4 4h7v7h-7Z M13.500 4h7v7h-7Z M4 13.500h7v7h-7Z M13.500 13.500h7v7h-7Z", "mascara": "M4 5c5 2 11 2 16 0v7c0 5 -4 8 -8 9c-4 -1 -8 -4 -8 -9Z M8 10.500c1 -1 2 -1 3 0 M13 10.500c1 -1 2 -1 3 0 M8.500 14.500c2 2 5 2 7 0",
	"megafone": "M4 10v4h3.500 L17 19V5 L7.500 10Z M20 9.500v5 M8 14.200 L9.500 20h2.500 L10.800 15.600", "pincel": "M20 3.500 L10.500 13 L13 15.500 L20.500 5Z M10 13.500c-3 0 -3.500 2 -3.500 3.500c0 1.500 -1 2.500 -2.500 2.500c4 2 8.500 0.500 8.500 -3.500", "aviao": "M2.500 13.500 L21 5 L15 19.500 L11.500 14Z M11.500 14 L21 5", "binoculo": "M8.500 5.500h-3.500L2.500 14.500 M15.500 5.500h3.500L21.500 14.500 M8.500 5.500v9 M15.500 5.500v9 M8.500 8.500h7 M8.500 12.500h7 M5.500 12.700a3.400 3.400 0 1 0 0.010 0Z M18.500 12.700a3.400 3.400 0 1 0 0.010 0Z", "aperto": "M2.500 8 L7 6 L12 8 L17 6 L21.500 8 M2.500 15.500 L5 15.500 L10.500 20 L18.500 15.500 H21.500 M12 8 L8.500 11.500 L11 13.500 L14 11.500 L18.500 15.500"}


static func tex(nome: String, tam := 20, cor := Color.WHITE) -> Texture2D:
	return Fabrica.textura("ic|%s|%d|%s" % [nome, tam, cor.to_html()], func():
		var d: String = L.get(nome, L.mais)
		var cheio := d.begins_with("F ")
		if cheio:
			d = d.substr(2)
		var est := 'fill="%s"' % Svg.hexa(cor) if cheio else 'fill="none" stroke="%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"' % Svg.hexa(cor)
		var im := Image.new()
		im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" %s fill-opacity="%s" stroke-opacity="%s"/></svg>' % [d, est, Svg.g(cor.a), Svg.g(cor.a)], tam * Ui.nitidez / 24.0)
		im.fix_alpha_edges()
		return im, true)


static func no(nome: String, tam := 20, cor := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(nome, tam, Ui.legivel(cor))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(tam, tam)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
