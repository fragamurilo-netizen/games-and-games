class_name ShortsDesign
extends RefCounted
## O calção feito à mão: cores livres, corte, estampa do jogo e um desenho próprio em camadas (KitArt). O atleta
## guarda a ficha em `look.calcao`; Wardrobe.fight_kit chama `dress`, e o corpo 3D chama `on_rig` e `on_cloth`.

const Spec := preload("res://scripts/workshop/design_spec.gd")
const MAX_LAYERS := 12
const SIDES := [["duas", "As duas"], ["direita", "Direita"], ["esquerda", "Esquerda"]]

static var _sheet: Array = []
static var _kinds := {}
static var _ready: Array = []


static func fields() -> Array:
	if not _sheet.is_empty():
		return _sheet
	_sheet = [
		Spec.tint("pano", "Pano", "#16171b", "Cores"),
		Spec.flag("duas", "Pernas de cores diferentes", false, "Cores"),
		Spec.when(Spec.tint("pano2", "Perna direita", "#d20a0a", "Cores"), "duas", [true]),
		Spec.tint("cos", "Cós", "#16171b", "Cores"),
		Spec.tint("vivo", "Barra e laterais", "#d20a0a", "Cores"),
		Spec.tint("linha", "Frisos", "#f1f0ec", "Cores"),
		Spec.tint("topo", "Top das lutadoras", "#16171b", "Cores"),
		Spec.pick("corte", "Corte", _named(Wardrobe.CUTS), 0, "Corte"),
		Spec.num("comp", "Comprimento", 0.82, 1.12, 1.0, "Corte"),
		Spec.num("folga", "Folga", 0.65, 1.3, 1.0, "Corte"),
		Spec.pick("tecido", "Tecido", _named(Wardrobe.FABRICS), 0, "Corte"),
		Spec.flag("lateral", "Faixa lateral", true, "Corte"),
		Spec.pick("recorte", "Recortes", _named(Wardrobe.PANELLING), 0, "Corte"),
		Spec.flag("frisos", "Frisos", false, "Corte"),
		Spec.pick("estampa", "Estampa", _named(Wardrobe.PRINTS), 0, "Estampa"),
		Spec.tint("tinta", "Cor da estampa", "#d20a0a", "Estampa"),
		Spec.when(Spec.tint("tinta2", "Segunda cor", "#5b5e66", "Estampa"), "estampa", range(Wardrobe.ALL_OVER, Wardrobe.PRINTS.size())),
		Spec.pick("traco", "Traço", _named(Wardrobe.WEIGHTS), 1, "Estampa"),
		Spec.items("camadas", "Camada", MAX_LAYERS, _fresh(), layer_fields, layer_name, "Desenho").merged({"mini": layer_tile}),
		Spec.pick("etiqueta", "Nome e bandeira", [["padrao", "Padrão"], ["sim", "Sempre"], ["nao", "Nunca"]], "padrao", "Detalhes"),
		Spec.flag("marcas", "Patrocinadores", true, "Detalhes"),
		Spec.flag("escudo", "Etiquetas do tecido", true, "Detalhes"),
		Spec.pick("campeao", "Com o cinturão", [["igual", "O mesmo desenho"], ["preto", "Preto e ouro"], ["branco", "Branco e ouro"]], "igual", "Detalhes"),
		Spec.pick("luva", "Luvas", [["canto", "Cor do canto"], ["propria", "Cor própria"]], "canto", "Detalhes"),
		Spec.when(Spec.tint("cor_luva", "Cor das luvas", "#16171b", "Detalhes"), "luva", ["propria"]),
	]
	return _sheet


static func _named(names: Array) -> Array:
	var out := []
	for i in names.size():
		out.append([i, names[i]])
	return out


# --- Camadas -----------------------------------------------------------------------------------

const KINDS := [["texto", "Texto"], ["simbolo", "Símbolo"], ["tatuagem", "Tatuagem"], ["forma", "Forma"], ["faixa", "Faixa"], ["malha", "Malha"],
	["degrade", "Degradê"], ["bandeira", "Bandeira"], ["academia", "Escudo da academia"], ["imagem", "Imagem"]]


static func _fresh() -> Array:
	return KINDS.map(func(k: Array) -> Array: return [{"tipo": k[0]}, k[1]])


static func _spot(x: float, y: float, size: float, side := "esquerda") -> Array:
	return [
		Spec.pick("perna", "Perna", SIDES, side),
		Spec.measured(Spec.num("x", "Da frente para trás", 0.0, 100.0, x)),
		Spec.measured(Spec.num("y", "Do cós para a barra", 0.0, 100.0, y)),
		Spec.measured(Spec.num("tam", "Tamanho", 0.2, 6.0, size), " cm", 10.0),
		Spec.num("larg", "Largura", 0.3, 2.5, 1.0),
		Spec.measured(Spec.num("giro", "Giro", -180.0, 180.0, 0.0), "°"),
		Spec.num("alfa", "Opacidade", 0.05, 1.0, 1.0),
	]


## A ficha de uma camada, pelo tipo dela.
static func layer_fields(l: Dictionary) -> Array:
	var kind: Variant = l.get("tipo")
	if not kind is String:
		return []
	if _kinds.has(kind):
		return _kinds[kind]
	var ink := Spec.tint("cor", "Cor", "#f1f0ec")
	var ink2 := Spec.tint("cor2", "Segunda cor", "#101014")
	var edge := Spec.num("borda", "Contorno", 0.0, 1.0, 0.0)
	var out := []
	match kind:
		"texto":
			out = [Spec.words("txt", "Texto", 18, "", "Vazio, sai o sobrenome do atleta."), Spec.pick("letra", "Letra", _faces(), "cartaz"), ink] + _spot(50.0, 62.0, 0.9) + [
				Spec.num("espaco", "Espaço entre letras", -0.15, 0.6, 0.0), Spec.measured(Spec.num("inclina", "Inclinar", -30.0, 30.0, 0.0), "°"), Spec.num("arco", "Curvar", -160.0, 160.0, 0.0), edge, ink2]
		"simbolo":
			out = [Spec.pick("simbolo", "Símbolo", GymLogo.ICONS.map(func(k: String) -> Array: return [k, GymLogo.ICON_NAMES[k]]), "lobo"),
				Spec.pick("estilo", "Estilo", [["cores", "Colorido"], ["chapado", "Uma cor"]], "chapado"), ink, ink2] + _spot(30.0, 64.0, 2.0) + [edge]
		"tatuagem":
			out = [Spec.pick("motivo", "Desenho", KitArt.MOTIFS.map(func(k: String) -> Array: return [k, InkStudio.NAMES[k]]), "storm_dragon"), ink, ink2] + _spot(40.0, 60.0, 2.6)
		"forma":
			out = [Spec.pick("forma", "Forma", KitArt.SHAPES.keys().map(func(k: String) -> Array: return [k, KitArt.SHAPES[k][0]]), "raio"), ink] + _spot(50.0, 55.0, 1.6, "duas") + [edge, ink2]
		"faixa":
			out = [ink] + _spot(50.0, 80.0, 0.4, "duas").filter(func(f: Dictionary) -> bool: return f.k != "larg") + [
				Spec.measured(Spec.num("quantas", "Quantas", 1.0, 6.0, 1.0, "", "", 1.0)), Spec.num("vao", "Espaço entre elas", 0.1, 3.0, 0.8),
				Spec.pick("ponta", "Borda", KitArt.BORDERS, "reta"), edge, ink2]
		"malha":
			out = [Spec.pick("malha", "Malha", KitArt.MESHES, "bolinhas"), ink, ink2, Spec.pick("perna", "Perna", SIDES, "duas"),
				Spec.measured(Spec.num("tam", "Tamanho", 0.35, 3.0, 0.7), " cm", 10.0), Spec.measured(Spec.num("giro", "Giro", -180.0, 180.0, 0.0), "°"), Spec.num("alfa", "Opacidade", 0.05, 1.0, 1.0),
				Spec.measured(Spec.num("de", "Começa em", 0.0, 100.0, 0.0)), Spec.measured(Spec.num("ate", "Vai até", 0.0, 100.0, 100.0)), Spec.measured(Spec.num("esfuma", "Sumir aos poucos", 0.0, 100.0, 0.0))]
		"degrade":
			out = [ink, Spec.pick("de", "Sai de", KitArt.FADES, "barra"), Spec.pick("perna", "Perna", SIDES, "duas"),
				Spec.measured(Spec.num("ate", "Alcance", 5.0, 100.0, 60.0)), Spec.num("alfa", "Opacidade", 0.05, 1.0, 1.0)]
		"bandeira":
			out = [Spec.pick("pais", "País", _nations(), ""), Spec.pick("recorte", "Recorte", [["inteira", "Inteira"], ["circulo", "Círculo"], ["escudo", "Escudo"], ["rasgada", "Rasgada"]], "inteira")] + _spot(26.0, 70.0, 0.9) + [edge, ink2]
		"academia":
			out = _spot(28.0, 66.0, 1.5)
		"imagem":
			out = [Spec.image("img", "Imagem"), Spec.pick("fundo", "Fundo da imagem", [["manter", "Manter"], ["tirar", "Tirar o liso"]], "manter")] + _spot(30.0, 62.0, 1.8)
		_:
			return []
	for f: Dictionary in out:
		if f.k in ["forma", "simbolo", "motivo", "letra", "malha", "ponta", "pais"]:
			f["mini"] = tile.bind(f.k)
			f["nomes"] = f.k == "pais"
	var type := Spec.pick("tipo", "Tipo", [[kind, kind]], kind)
	type["fixo"] = true
	out.push_front(type)
	out.append(Spec.flag("oculta", "Esconder", false))
	_kinds[kind] = out
	return out


static var _tiles := {}


## Miniatura de uma opção numa grade do editor: a forma, o símbolo, a malha, a letra...
static func tile(v: Variant, k: String) -> Texture2D:
	var key := "%s|%s" % [k, v]
	if _tiles.has(key):
		return _tiles[key]
	var l := {"tam": 1.0, "larg": 1.0, "giro": 0.0, "alfa": 1.0, "borda": 0.0, "cor": "#f1f0ec", "cor2": "#8b8f99", "estilo": "chapado", "espaco": 0.0, "inclina": 0.0, "arco": 0.0, "recorte": "inteira"}
	var body := ""
	match k:
		"forma", "simbolo", "motivo":
			l["tipo"] = {"forma": "forma", "simbolo": "simbolo", "motivo": "tatuagem"}[k]
			l[k] = v
			body = '<g transform="translate(64 64) scale(%.3f)">%s</g>' % [1.02 if k == "forma" else 1.14, KitArt.piece(l, 0, {})]
		"letra":
			l.merge({"tipo": "texto", "letra": v, "txt": "ABC", "tam": 0.5}, true)
			body = '<g transform="translate(64 64)">%s</g>' % KitArt.piece(l, 0, {})
		"malha":
			body = '<clipPath id="q"><rect x="6" y="6" width="116" height="116"/></clipPath><g clip-path="url(#q)"><g transform="translate(64 64)">%s</g></g>' % KitArt.mesh(String(v), 34.0, 92.0, "#f1f0ec", "#8b8f99", 101, Vector2(60, 60))
		"ponta":
			body = '<clipPath id="q"><rect x="6" y="6" width="116" height="116"/></clipPath><g clip-path="url(#q)" fill="#f1f0ec"><g transform="translate(64 64)"><path d="%s"/></g></g>' % KitArt.strip(120.0, 54.0, 0.0, String(v), 31)
		"pais":
			var at: int = KitArt.NationFlagArt._codes.find(v)
			if at < 0:
				return null
			var cut := AtlasTexture.new()
			cut.atlas = KitArt.NationFlagArt.FLAGS
			cut.region = Rect2(104 * (at % 16) + 4, 72 * (at >> 4) + 4, 96, 64)
			_tiles[key] = cut
			return cut
	if body == "":
		return null
	var img := Image.new()
	if img.load_svg_from_string(KitArt._root(Vector2i(128, 128), body), 1.0) != OK:
		return null
	_tiles[key] = ImageTexture.create_from_image(img)
	return _tiles[key]


## A camada sozinha, sobre a cor do pano.
static func layer_tile(l: Dictionary, d: Dictionary) -> Texture2D:
	var body := '<rect width="132" height="96" fill="%s"/>' % (d.pano2 if bool(d.duas) and l.get("perna") == "direita" else d.pano)
	if l.tipo in ["faixa", "malha", "degrade"]:
		var size := KitArt.sheet(Vector4(0.67, 0.3, 0.0, -0.18))
		var flat := l.duplicate()
		flat["oculta"] = false
		body += '<g transform="translate(%.1f 0) scale(%.4f)">%s</g>' % [-132.0 if l.get("perna") != "direita" else 0.0, 264.0 / size.x, KitArt.layer(flat, 0, {"d": d}, size)]
	else:
		var flat := l.duplicate()
		flat["larg"] = 1.0
		if flat.tipo == "texto":
			var words := String(flat.txt) if String(flat.txt) != "" else "SILVA"
			var wide: float = KitArt.letters(words, flat.letra).largura / 200.0 / 0.72 * (1.0 + float(flat.espaco) * 1.6)
			flat["tam"] = minf(0.5, 1.16 / maxf(0.1, wide))
			flat["arco"] = 0.0
		else:
			flat["tam"] = 0.86
		body += '<g transform="translate(66 48) rotate(%.1f)">%s</g>' % [float(l.get("giro", 0.0)), KitArt.piece(flat, 0, {"nome": "SILVA", "pais": "BRA", "casa": ["lobo", "brasao", "#16171b", "#d20a0a"]})]
	var img := Image.new()
	return ImageTexture.create_from_image(img) if img.load_svg_from_string(KitArt._root(Vector2i(132, 96), body), 1.0) == OK else null


static func _faces() -> Array:
	return KitArt.FACES.keys().map(func(k: String) -> Array: return [k, KitArt.FACES[k][0]])


static func _nations() -> Array:
	var out := []
	for code: String in KitArt.NationFlagArt._codes:
		out.append([code, DataDB.nation_name(code)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return String(a[1]).naturalnocasecmp_to(b[1]) < 0)
	out.push_front(["", "Do atleta"])
	return out


static func layer_name(l: Dictionary) -> String:
	match String(l.tipo):
		"texto":
			return "“%s”" % l.txt if String(l.txt) != "" else I18n.t("Sobrenome")
		"simbolo", "tatuagem", "forma", "malha":
			return Spec.shown(Spec.field(layer_fields(l), l.tipo if l.tipo != "tatuagem" else "motivo"), l.simbolo if l.tipo == "simbolo" else (l.motivo if l.tipo == "tatuagem" else l[l.tipo]))
		"bandeira":
			return Spec.shown(Spec.field(layer_fields(l), "pais"), l.pais) if String(l.pais) != "" else I18n.t("Bandeira")
	for k: Array in KINDS:
		if k[0] == l.tipo:
			return I18n.t(k[1])
	return ""


# --- Sortear -----------------------------------------------------------------------------------

## Pano, cós, vivo e friso que combinam.
const PALETTES := [["#141519", "#141519", "#d20a0a", "#f1f0ec"], ["#f1f0ec", "#16171b", "#d20a0a", "#16171b"], ["#b01420", "#f3ead0", "#e8b73a", "#f3ead0"],
	["#1746b8", "#101218", "#f2c230", "#f1f0ec"], ["#0d1a3a", "#0d1a3a", "#f4d22f", "#f1f0ec"], ["#1f4d33", "#e9c13b", "#e9c13b", "#f1ecd8"],
	["#150c2b", "#150c2b", "#ff2f8e", "#27e0f5"], ["#0f8a8d", "#f6efe0", "#f58a5c", "#f6efe0"], ["#efe3c6", "#6b2f1b", "#c6521f", "#e9a22c"],
	["#f2d9dd", "#3a1320", "#b3405d", "#3a1320"], ["#59603b", "#23261a", "#b9ae82", "#e9e2c4"], ["#d9a04a", "#15120e", "#15120e", "#f0c988"],
	["#1b1d21", "#0d0e10", "#aab2bd", "#dfe4ea"], ["#5a1f78", "#1b0c26", "#f0c35a", "#f4ecff"], ["#e2741a", "#16130f", "#16130f", "#fff1de"],
	["#f4f1e9", "#b18434", "#b18434", "#3a2c12"], ["#7fb4d8", "#12263a", "#12263a", "#f4fbff"], ["#8c1c13", "#1a0605", "#f2a541", "#fff0d9"],
	["#2b2d33", "#c9ff3d", "#c9ff3d", "#f1f0ec"], ["#0a3c46", "#0a3c46", "#3ee0b0", "#eafff8"], ["#c9c4b6", "#2c2a26", "#2c2a26", "#9a2a1e"]]


static func shuffle(group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var d := now.duplicate(true)
	match group:
		"Cores":
			var p: Array = PALETTES[rng.randi() % PALETTES.size()]
			var was := [d.pano, d.cos, d.vivo, d.linha]
			for i in 4:
				d[["pano", "cos", "vivo", "linha"][i]] = p[i]
			d.topo = p[0]
			d.duas = rng.randf() < 0.18
			d.pano2 = p[2] if rng.randf() < 0.5 else p[3]
			d.tinta = p[2]
			_recolor(d, was)
		"Desenho":
			var from: Dictionary = full(presets()[rng.randi() % presets().size()][2])
			for _try in 6:
				if not from.camadas.is_empty() and from.camadas.size() != (now.camadas as Array).size():
					break
				from = full(presets()[rng.randi() % presets().size()][2])
			d.camadas = (from.camadas as Array).duplicate(true)
			for l: Dictionary in d.camadas:
				if l.tipo == "tatuagem" and rng.randf() < 0.8:
					l.motivo = KitArt.MOTIFS[rng.randi() % KitArt.MOTIFS.size()]
				elif l.tipo == "malha" and rng.randf() < 0.7:
					l.malha = KitArt.MESHES[rng.randi() % KitArt.MESHES.size()][0]
				elif l.tipo == "forma" and rng.randf() < 0.6:
					l.forma = KitArt.SHAPES.keys()[rng.randi() % KitArt.SHAPES.size()]
			_recolor(d, [from.pano, from.cos, from.vivo, from.linha])
		"Corte":
			d = Spec.random(fields().filter(func(f: Dictionary) -> bool: return f.grupo == group), rng, d, ["recorte"])
			d.comp = snappedf(rng.randf_range(0.92, 1.06), 0.01)
			d.folga = snappedf(rng.randf_range(0.82, 1.14), 0.01)
		_:
			d = Spec.random(fields().filter(func(f: Dictionary) -> bool: return f.grupo == group), rng, d, ["marcas", "escudo", "etiqueta", "campeao"])
	return d


## As camadas acompanham a paleta nova: a cor que era do pano vira a do pano novo, e a que sumiria nele troca.
static func _recolor(d: Dictionary, was: Array) -> void:
	var now := [d.pano, d.cos, d.vivo, d.linha]
	for l: Dictionary in d.camadas:
		for k: String in ["cor", "cor2"]:
			if not l.has(k):
				continue
			var i := was.find(l[k])
			if i >= 0:
				l[k] = now[i]
			else:
				var c := Color(String(l[k]))
				l[k] = now[2] if c.s > 0.35 else (now[3] if c.v > 0.5 else now[1])
		if l.has("cor") and l.tipo != "malha" and _near(l.cor, d.pano):
			l.cor = now[3] if not _near(now[3], d.pano) else now[2]


static func _near(a: String, b: String) -> bool:
	var x := Color(a).srgb_to_linear()
	var y := Color(b).srgb_to_linear()
	return Vector3(x.r - y.r, x.g - y.g, x.b - y.b).length() < 0.09


# --- Limpar ------------------------------------------------------------------------------------

static func clean(raw: Variant) -> Dictionary:
	return Spec.trim(fields(), raw)


static func full(raw: Variant) -> Dictionary:
	return Spec.full(fields(), raw)


## O desenho que o atleta usa, ou {}.
static func of(look: Dictionary) -> Dictionary:
	var own: Variant = look.get("calcao")
	return own if own is Dictionary else {}


# --- No atleta ---------------------------------------------------------------------------------

## Veste a criação no atleta. {} devolve o conjunto que o jogo dá a ele.
static func put_on(f: Fighter, raw: Dictionary) -> void:
	var d := clean(raw)
	if d.is_empty():
		f.look.erase("calcao")
	else:
		f.look["calcao"] = d
		WorkshopImages.adopt(Workshop.images_in("calcao", d))


## O calção que ele usa hoje, em ficha: a criação dele ou o conjunto do jogo traduzido.
static func taken_from(f: Fighter, w: GameWorld) -> Dictionary:
	if not of(f.look).is_empty():
		return clean(of(f.look))
	var kit := Wardrobe.fight_kit(w, f, true)
	var cloth: Color = kit.color
	var trim: Color = kit.trim
	var ink: Color = kit.thread
	var edge := clampi(int(f.look.get("sh_edge", 0)), 0, 3)
	var tones: Array[Color] = []
	if int(kit.pattern) >= Wardrobe.ALL_OVER:
		tones = Wardrobe.tones(cloth, ink, kit.pattern)
	var hex := func(c: Color) -> String: return "#" + c.to_html(false)
	return clean({"pano": hex.call(cloth), "pano2": hex.call(trim), "cos": hex.call(trim if kit.band else cloth.lightened(0.05)), "vivo": hex.call(trim),
		"linha": hex.call([ink, trim, Color("#F6ECD6"), Color("#DCAD49")][edge]), "topo": hex.call(cloth.darkened(0.1)), "corte": kit.cut, "tecido": kit.fabric,
		"lateral": kit.stripe, "estampa": kit.pattern, "tinta": hex.call(tones[0] if not tones.is_empty() else ink), "tinta2": hex.call(tones[1] if not tones.is_empty() else trim),
		"traco": [0.65, 1.0, 1.82].find(kit.width), "comp": float(f.look.get("sh_length", 1.0)), "folga": float(f.look.get("sh_fit", 1.0)),
		"recorte": int(f.look.get("sh_panel", 0)), "frisos": edge > 0})


## Põe a criação por cima do conjunto que o jogo daria ao atleta (Wardrobe.fight_kit).
static func dress(own: Dictionary, kit: Dictionary, w: GameWorld, f: Fighter) -> Dictionary:
	var d := full(own)
	if kit.title and d.campeao != "igual":
		var dark: bool = d.campeao == "preto"
		d.pano = "#151620" if dark else "#f3efe4"
		d.cos = d.pano
		d.topo = d.pano
		d.duas = false
		d.vivo = "#e2b558" if dark else "#b18434"
		d.linha = d.vivo
		d.tinta = d.vivo
		d.camadas = []
	kit.color = Color(String(d.pano))
	kit.trim = Color(String(d.vivo))
	kit.cut = int(d.corte)
	kit.fabric = int(d.tecido)
	kit.pattern = int(d.estampa)
	kit.thread = Color(String(d.tinta))
	kit.width = [0.65, 1.0, 1.82][int(d.traco)]
	kit.stripe = bool(d.lateral)
	kit.band = true
	match String(d.etiqueta):
		"sim":
			kit.label = KitLabel.text_of(f)
		"nao":
			kit.label = ""
	d["art"] = {"d": {"duas": d.duas, "pano2": d.pano2, "estampa": d.estampa, "traco": d.traco, "tinta": d.tinta, "camadas": d.camadas},
		"nome": f.last.to_upper(), "pais": f.nation, "casa": house(w, f)}
	kit["own"] = d
	return kit


static func house(w: GameWorld, f: Fighter) -> Array:
	var t := w.team(f.team_id) if w != null and f.team_id >= 0 else null
	if t == null:
		return []
	var out := [GymLogo.icon_of(t), GymLogo.style_of(t), "#" + t.color1.to_html(false), "#" + t.color2.to_html(false)]
	return out if t.logo_art.is_empty() else out + [{"d": t.logo_art, "nome": t.name, "sigla": t.short, "cidade": t.city}]


## O que o boneco da luta lê fora do conjunto.
static func on_rig(r: Rig2D) -> void:
	var d: Dictionary = r.kit_own
	r.kit_length = float(d.comp)
	r.kit_fit = float(d.folga)
	r.kit_panel = int(d.recorte)
	r.kit_piping = 1 if bool(d.frisos) else 0
	if not bool(d.marcas):
		r.kit_brands = {}
	if d.luva == "propria":
		r.glove = Color(String(d.cor_luva))


## O pano 3D.
static func on_cloth(m: ShaderMaterial, r: Rig2D, cut: Vector4) -> void:
	var d: Dictionary = r.kit_own
	m.set_shader_parameter("main_c", Color(String(d.pano)))
	m.set_shader_parameter("trim_c", Color(String(d.vivo)))
	m.set_shader_parameter("band_c", Color(String(d.cos)))
	m.set_shader_parameter("top_c", Color(String(d.topo)))
	m.set_shader_parameter("piping", Color(String(d.linha)))
	m.set_shader_parameter("plain", not bool(d.escudo))
	if int(d.estampa) >= Wardrobe.ALL_OVER:
		var a := Color(String(d.tinta))
		var b := Color(String(d.tinta2))
		m.set_shader_parameter("art_a", a)
		m.set_shader_parameter("art_b", b)
		m.set_shader_parameter("art_c", a.lerp(b, 0.5).darkened(0.55) if int(d.estampa) != Wardrobe.ALL_OVER + 2 else b)
	(d.art as Dictionary)["cos"] = 540.0 * (0.16 if r.boxing else (0.112 if r.kit_cut == "thai" else 0.072))
	var sheet: Texture2D = KitArt.texture(d.art, cut) if KitArt.has_art(d) else null
	m.set_shader_parameter("print_color", sheet != null)
	if sheet != null:
		m.set_shader_parameter("print_map", sheet)


## Miniatura da lista. Com um atleta (`worn` é o que `dress` deu a ele), o nome, a bandeira e a academia são os dele.
static func thumb(data: Dictionary, px: Vector2i, worn: Dictionary = {}) -> Texture2D:
	var d := full(data)
	var who: Dictionary = worn.get("art", {"nome": "SILVA", "pais": "BRA", "casa": ["lobo", "moderno", "#16171b", "#d20a0a"]})
	return KitArt.thumb({"d": d, "nome": who.nome, "pais": who.pais, "casa": who.casa, "cos": 60.0 if int(d.corte) == 4 else 44.0}, px)


# --- Prontos -----------------------------------------------------------------------------------

static func presets() -> Array:
	if _ready.is_empty():
		_ready = [
			["combate", "Combate", {"pano": "#141519", "cos": "#141519", "vivo": "#d20a0a", "linha": "#f1f0ec", "camadas": [
				{"tipo": "texto", "letra": "cartaz", "perna": "esquerda", "x": 29, "y": 62, "tam": 0.95, "cor": "#f1f0ec"},
				{"tipo": "bandeira", "perna": "direita", "x": 27, "y": 78, "tam": 0.62}]}],
			["tailandes", "Ringue tailandês", {"pano": "#b01420", "cos": "#f3ead0", "vivo": "#e8b73a", "linha": "#e8b73a", "corte": 4, "tecido": 1, "frisos": true, "lateral": false, "escudo": false, "camadas": [
				{"tipo": "faixa", "y": 92, "tam": 0.34, "ponta": "dente", "cor": "#e8b73a"},
				{"tipo": "tatuagem", "motivo": "lotus", "perna": "duas", "x": 27, "y": 60, "tam": 2.1, "cor": "#7c0b14", "cor2": "#e8b73a"},
				{"tipo": "texto", "letra": "cartaz", "perna": "esquerda", "x": 0, "y": 15, "tam": 0.56, "cor": "#8f0f1a", "espaco": 0.06}]}],
			["dragao", "Dragão", {"pano": "#0f1014", "cos": "#0f1014", "vivo": "#8a1016", "linha": "#d8a33a", "tecido": 8, "camadas": [
				{"tipo": "degrade", "cor": "#a3121b", "de": "barra", "ate": 75, "perna": "esquerda"},
				{"tipo": "tatuagem", "motivo": "storm_dragon", "perna": "esquerda", "x": 31, "y": 58, "tam": 3.4, "cor": "#f0c35a", "cor2": "#2a0709"},
				{"tipo": "texto", "letra": "estreita", "perna": "direita", "x": 25, "y": 82, "tam": 0.5, "cor": "#f0c35a", "espaco": 0.12}]}],
			["patria", "Bandeira rasgada", {"pano": "#f0eee8", "cos": "#17181d", "vivo": "#17181d", "linha": "#17181d", "camadas": [
				{"tipo": "bandeira", "recorte": "rasgada", "perna": "esquerda", "x": 31, "y": 58, "tam": 2.5, "giro": -8},
				{"tipo": "texto", "letra": "larga", "perna": "direita", "x": 27, "y": 66, "tam": 0.62, "cor": "#17181d"},
				{"tipo": "faixa", "y": 94, "tam": 0.22, "cor": "#17181d"}]}],
			["onca", "Onça", {"pano": "#d9a04a", "cos": "#15120e", "vivo": "#15120e", "linha": "#d9a04a", "tecido": 4, "camadas": [
				{"tipo": "malha", "malha": "onca", "cor": "#1b140c", "cor2": "#8f5a20", "tam": 0.62},
				{"tipo": "faixa", "y": 92, "tam": 0.5, "cor": "#15120e"},
				{"tipo": "texto", "letra": "cartaz", "perna": "esquerda", "x": 25, "y": 91.5, "tam": 0.36, "cor": "#f0c988", "espaco": 0.1}]}],
			["tigre", "Tigre", {"pano": "#16130f", "cos": "#16130f", "vivo": "#e2741a", "linha": "#e2741a", "tecido": 3, "corte": 2, "camadas": [
				{"tipo": "degrade", "cor": "#e2741a", "de": "lado", "ate": 100},
				{"tipo": "malha", "malha": "tigre", "cor": "#16130f", "cor2": "#16130f", "tam": 1.0, "giro": 90},
				{"tipo": "texto", "letra": "estreita", "perna": "esquerda", "x": 30, "y": 84, "tam": 0.42, "cor": "#f6e7cf"}]}],
			["meio", "Meio a meio", {"pano": "#1746b8", "duas": true, "pano2": "#f1f0ec", "cos": "#101218", "vivo": "#101218", "linha": "#f2c230", "lateral": false, "camadas": [
				{"tipo": "forma", "forma": "raio", "perna": "esquerda", "x": 27, "y": 56, "tam": 2.5, "giro": 8, "cor": "#f2c230", "borda": 0.25, "cor2": "#101218"},
				{"tipo": "texto", "letra": "cartaz", "perna": "direita", "x": 29, "y": 64, "tam": 0.9, "cor": "#1746b8"},
				{"tipo": "faixa", "y": 95, "tam": 0.2, "cor": "#f2c230"}]}],
			["pincelada", "Pincelada", {"pano": "#ece7db", "cos": "#1a1a1d", "vivo": "#1a1a1d", "linha": "#c5281c", "lateral": false, "camadas": [
				{"tipo": "faixa", "y": 62, "tam": 1.25, "giro": -14, "ponta": "pincel", "cor": "#c5281c", "perna": "duas"},
				{"tipo": "forma", "forma": "respingo", "perna": "esquerda", "x": 74, "y": 44, "tam": 1.5, "cor": "#1a1a1d"},
				{"tipo": "texto", "letra": "cartaz", "perna": "esquerda", "x": 44, "y": 62, "tam": 0.8, "giro": -14, "cor": "#f6f2e8"}]}],
			["neon", "Néon", {"pano": "#150c2b", "cos": "#150c2b", "vivo": "#ff2f8e", "linha": "#27e0f5", "tecido": 4, "frisos": true, "camadas": [
				{"tipo": "malha", "malha": "zigue", "cor": "#27e0f5", "cor2": "#ff2f8e", "tam": 0.9, "de": 46, "esfuma": 90},
				{"tipo": "forma", "forma": "triangulo", "perna": "esquerda", "x": 27, "y": 58, "tam": 1.9, "giro": 180, "cor": "#ff2f8e"},
				{"tipo": "texto", "letra": "tecnica", "perna": "esquerda", "x": 28, "y": 58, "tam": 0.62, "inclina": 12, "cor": "#f4fbff"}]}],
			["nobre", "Nobre arte", {"pano": "#f4f1e9", "cos": "#b18434", "vivo": "#b18434", "linha": "#b18434", "corte": 3, "tecido": 1, "frisos": true, "escudo": false, "camadas": [
				{"tipo": "texto", "letra": "larga", "perna": "esquerda", "x": 0, "y": 6, "tam": 0.26, "cor": "#f4f1e9"},
				{"tipo": "texto", "letra": "fina", "perna": "esquerda", "x": 27, "y": 74, "tam": 0.5, "cor": "#b18434", "espaco": 0.14},
				{"tipo": "faixa", "y": 92, "tam": 0.14, "quantas": 2, "vao": 1.0, "cor": "#b18434"}]}],
			["selva", "Selva", {"pano": "#59603b", "cos": "#23261a", "vivo": "#23261a", "linha": "#b9ae82", "corte": 3, "tecido": 2, "camadas": [
				{"tipo": "malha", "malha": "manchas", "cor": "#2f3520", "cor2": "#8f8a5c", "tam": 1.7},
				{"tipo": "texto", "letra": "tecnica", "perna": "esquerda", "x": 27, "y": 74, "tam": 0.56, "cor": "#e9e2c4"}]}],
			["casa", "Da academia", {"pano": "#191a1f", "cos": "#f1f0ec", "vivo": "#f1f0ec", "linha": "#f1f0ec", "camadas": [
				{"tipo": "academia", "perna": "esquerda", "x": 27, "y": 60, "tam": 2.0},
				{"tipo": "malha", "malha": "grade", "cor": "#3a3c45", "cor2": "#3a3c45", "tam": 0.4, "perna": "direita"},
				{"tipo": "texto", "letra": "cartaz", "perna": "direita", "x": 29, "y": 64, "tam": 0.86, "cor": "#f1f0ec"}]}],
			["ilhas", "Ilhas", {"pano": "#101113", "cos": "#101113", "vivo": "#101113", "linha": "#f1f0ec", "corte": 7, "lateral": false, "camadas": [
				{"tipo": "tatuagem", "motivo": "polinesio", "perna": "esquerda", "x": 42, "y": 60, "tam": 3.4, "cor": "#f1ede2", "cor2": "#101113"},
				{"tipo": "faixa", "y": 92, "tam": 0.34, "ponta": "dente", "perna": "direita", "cor": "#f1ede2"},
				{"tipo": "texto", "letra": "estreita", "perna": "direita", "x": 25, "y": 78, "tam": 0.5, "cor": "#f1ede2"}]}],
			["litoral", "Litoral", {"pano": "#0f8a8d", "cos": "#f6efe0", "vivo": "#f6efe0", "linha": "#f6efe0", "corte": 3, "tecido": 4, "lateral": false, "camadas": [
				{"tipo": "degrade", "cor": "#f58a5c", "de": "barra", "ate": 70},
				{"tipo": "tatuagem", "motivo": "palm", "perna": "duas", "x": 25, "y": 62, "tam": 2.6, "cor": "#0a3c46", "cor2": "#0a3c46"},
				{"tipo": "forma", "forma": "circulo", "perna": "esquerda", "x": 66, "y": 50, "tam": 1.1, "cor": "#ffe2a6"},
				{"tipo": "faixa", "y": 90, "tam": 0.3, "ponta": "onda", "cor": "#f6efe0"}]}],
			["carbono", "Carbono", {"pano": "#1b1d21", "cos": "#0d0e10", "vivo": "#aab2bd", "linha": "#aab2bd", "tecido": 6, "camadas": [
				{"tipo": "malha", "malha": "carbono", "cor": "#33363d", "cor2": "#0d0e10", "tam": 0.34},
				{"tipo": "faixa", "y": 70, "tam": 0.22, "giro": 62, "quantas": 2, "vao": 0.7, "cor": "#aab2bd", "perna": "esquerda", "x": 31},
				{"tipo": "texto", "letra": "tecnica", "perna": "direita", "x": 26, "y": 66, "tam": 0.6, "cor": "#dfe4ea"}]}],
			["tempestade", "Tempestade", {"pano": "#0d1a3a", "cos": "#0d1a3a", "vivo": "#f4d22f", "linha": "#f4d22f", "lateral": false, "escudo": false, "camadas": [
				{"tipo": "malha", "malha": "raios", "cor": "#2b4a94", "cor2": "#2b4a94", "tam": 1.1, "giro": 12},
				{"tipo": "forma", "forma": "raio", "perna": "duas", "x": 29, "y": 56, "tam": 2.8, "giro": 10, "cor": "#f4d22f"},
				{"tipo": "texto", "letra": "cartaz", "perna": "esquerda", "x": 0, "y": 7, "tam": 0.26, "cor": "#f4d22f", "espaco": 0.1}]}],
			["brasa", "Em brasa", {"pano": "#100d0e", "cos": "#100d0e", "vivo": "#ff7a18", "linha": "#ffc23d", "lateral": false, "camadas": [
				{"tipo": "degrade", "cor": "#d3260f", "de": "barra", "ate": 62},
				{"tipo": "forma", "forma": "chama", "perna": "duas", "x": 20, "y": 82, "tam": 1.7, "cor": "#ff7a18"},
				{"tipo": "forma", "forma": "chama", "perna": "duas", "x": 47, "y": 76, "tam": 2.2, "larg": 1.15, "cor": "#ff9a2a"},
				{"tipo": "forma", "forma": "chama", "perna": "duas", "x": 76, "y": 82, "tam": 1.7, "cor": "#ff7a18"},
				{"tipo": "forma", "forma": "chama", "perna": "duas", "x": 47, "y": 85, "tam": 1.2, "cor": "#ffd45a"},
				{"tipo": "texto", "letra": "cartaz", "perna": "esquerda", "x": 44, "y": 40, "tam": 0.6, "cor": "#ffd45a"}]}],
			["caveira", "Caveira", {"pano": "#1a1b1f", "cos": "#e9e5da", "vivo": "#1a1b1f", "linha": "#e9e5da", "lateral": false, "camadas": [
				{"tipo": "malha", "malha": "tinta", "cor": "#2c2e35", "cor2": "#2c2e35", "tam": 1.4},
				{"tipo": "tatuagem", "motivo": "skull", "perna": "esquerda", "x": 25, "y": 58, "tam": 2.4, "cor": "#e9e5da", "cor2": "#1a1b1f"},
				{"tipo": "texto", "letra": "estreita", "perna": "direita", "x": 25, "y": 78, "tam": 0.56, "cor": "#e9e5da", "espaco": 0.08}]}],
			["anos80", "Anos 80", {"pano": "#efe3c6", "cos": "#6b2f1b", "vivo": "#6b2f1b", "linha": "#6b2f1b", "corte": 1, "tecido": 1, "lateral": false, "camadas": [
				{"tipo": "faixa", "y": 78, "x": 50, "tam": 0.3, "giro": 30, "cor": "#6b2f1b"},
				{"tipo": "faixa", "y": 66, "x": 50, "tam": 0.3, "giro": 30, "cor": "#c6521f"},
				{"tipo": "faixa", "y": 54, "x": 50, "tam": 0.3, "giro": 30, "cor": "#e9a22c"}]}],
			["xadrez", "Xadrez", {"pano": "#c3121f", "cos": "#111215", "vivo": "#f1f0ec", "linha": "#f1f0ec", "corte": 5, "camadas": [
				{"tipo": "malha", "malha": "xadrez", "cor": "#111215", "cor2": "#f1f0ec", "tam": 0.42, "de": 74, "ate": 100},
				{"tipo": "texto", "letra": "larga", "perna": "esquerda", "x": 28, "y": 50, "tam": 0.6, "inclina": 14, "cor": "#f1f0ec"}]}],
			["valetudo", "Vale-tudo", {"pano": "#1f4d33", "cos": "#e9c13b", "vivo": "#e9c13b", "linha": "#e9c13b", "corte": 6, "tecido": 3, "frisos": true, "camadas": [
				{"tipo": "bandeira", "recorte": "circulo", "perna": "esquerda", "x": 27, "y": 62, "tam": 1.1, "borda": 0.3, "cor2": "#e9c13b"},
				{"tipo": "texto", "letra": "reta", "perna": "direita", "x": 25, "y": 74, "tam": 0.44, "cor": "#e9c13b"}]}],
			["sakura", "Sakura", {"pano": "#f2d9dd", "cos": "#3a1320", "vivo": "#3a1320", "linha": "#b3405d", "corte": 7, "topo": "#3a1320", "camadas": [
				{"tipo": "degrade", "cor": "#b3405d", "de": "barra", "ate": 55},
				{"tipo": "tatuagem", "motivo": "sakura", "perna": "duas", "x": 29, "y": 58, "tam": 2.8, "cor": "#3a1320", "cor2": "#fff3f1"}]}],
		]
	return _ready
