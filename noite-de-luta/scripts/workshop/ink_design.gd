class_name InkDesign
extends RefCounted
## As tatuagens de um atleta numa ficha que dá para guardar e levar para outro: peças do catálogo (`InkCatalog`), cada uma
## com o lugar na pele. No atleta moram em `look.tinta`, no mesmo formato.
##
## Atleta de antes do catálogo tem as tatuagens do sorteio antigo (`look.tt` e `look.ink`), que não são peças. `tinha` diz que
## ele as tem, e `velhas`, se ficam. Nos modelos guardados as duas não entram.

const G := "Tatuagens"
const KEYS := ["tinta", "tt", "ink"]
## No corpo feminino o top cobre estes lugares.
const COVERED := ["pec", "chest", "sternum"]
const WEAR := [[0, "Da idade dele"], [1, "Nova"], [2, "Gasta"]]

static var _fields: Array = []
static var _sheets := {}
static var _drawings: Array = []
static var _ready: Array = []


static func fields() -> Array:
	if _fields.is_empty():
		var D := DesignSpec
		var had := D.flag("tinha", "", false, G)
		had["fixo"] = true
		var list := D.items("pecas", "Tatuagem", InkCatalog.LIMIT, [], sheet, label, G)
		list["tinta"] = true
		list["mini"] = func(it: Dictionary, _d: Dictionary) -> Texture2D: return InkPlate.thumb(it.m)
		list["onde"] = func(it: Dictionary) -> String: return I18n.t(InkCatalog.ZONES[it.z])
		_fields = [had, list, D.always(D.when(D.flag("velhas", "Manter as tatuagens antigas", true, G), "tinha", [true]))]
	return _fields


## As linhas de uma peça: as pontas de cada régua são as do lugar em que ela está.
static func sheet(it: Dictionary) -> Array:
	var z := String(it.get("z", "")) if it.get("z") is String else ""
	if not InkCatalog.ROOM.has(z):
		z = "forearm"
	if not _sheets.has(z):
		var D := DesignSpec
		var room: Vector3 = InkCatalog.ROOM[z]
		var m := D.pick("m", "Desenho", drawings(), drawings()[0][0])
		m["tinta"] = true
		var out := [m, D.pick("z", "Lugar", InkCatalog.ZONES.keys().map(func(k: String) -> Array: return [k, InkCatalog.ZONES[k]]), "forearm")]
		var s := D.pick("s", "Lado", [[1, "Esquerdo"], [-1, "Direito"]], 1)
		out.append(D.seen(s, func(d: Dictionary) -> bool: return d.get("z") not in InkCatalog.CENTRAL))
		out.append_array([
			D.measured(D.num("cm", "Tamanho", 1.0, room.z, minf(12.0, room.z), "", "", 0.5), " cm", 1.0, 1),
			D.measured(D.num("x", "Para o lado", -room.x, room.x, 0.0, "", "", 0.1), " cm", 1.0, 1),
			D.measured(D.num("y", "Para baixo", -room.y, room.y, 0.0, "", "", 0.1), " cm", 1.0, 1),
			D.measured(D.num("g", "Giro", -180.0, 180.0, 0.0, "", "", 1.0), "°"),
			D.pick("tone", "Cor", range(InkStudio.TONES.size()).map(func(i: int) -> Array: return [i, InkStudio.TONES[i]]), 0),
			D.pick("wear", "Desgaste", WEAR, 0),
			D.flag("flip", "Espelhar", false)])
		_sheets[z] = out
	return _sheets[z]


static func label(it: Dictionary) -> String:
	return I18n.tc("tinta", String(InkCatalog.find(it.m).get("nome", "")))


## [id, nome, tema] de todos os desenhos.
static func drawings() -> Array:
	if _drawings.is_empty():
		_drawings = InkCatalog.all().map(func(c: Dictionary) -> Array: return [c.id, c.nome, c.tema])
	return _drawings


## A peça nova deste desenho, do tamanho que um tatuador faria ali.
static func fresh(id: String, z := "", s := 1) -> Dictionary:
	var card := InkCatalog.find(id)
	if z == "":
		z = card.partes[0]
	return {"m": id, "z": z, "s": 1 if z in InkCatalog.CENTRAL else s, "cm": fit(card, z)}


static func fit(card: Dictionary, z: String) -> float:
	var cm := float(card.cm)
	if not card.get("volta", false) and not card.get("par", false):
		cm = clampf(cm, InkWear.SPAN[z].x, InkWear.SPAN[z].y)
	return minf(cm, InkCatalog.ROOM[z].z)


## A cópia vai para o outro lado do corpo, espelhada; no meio do corpo, um pouco abaixo.
static func twin(it: Dictionary) -> Dictionary:
	var out := it.duplicate(true)
	if it.z in InkCatalog.CENTRAL:
		out.y = clampf(float(it.y) + 4.0, -InkCatalog.ROOM[it.z].y, InkCatalog.ROOM[it.z].y)
		return out
	out.s = -int(it.s)
	out.x = -float(it.x)
	out.g = -float(it.g)
	# Letra espelhada não se lê.
	if InkCatalog.find(it.m).get("estilo", "") != "letra" and not InkCatalog.find(it.m).get("par", false):
		out.flip = not it.flip
	return out


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func full(raw: Variant) -> Dictionary:
	return DesignSpec.full(fields(), raw)


## Num modelo guardado entram só as peças.
static func shelf(data: Dictionary) -> Dictionary:
	return {"pecas": data.get("pecas", [])}


# --- No atleta ---------------------------------------------------------------------------------

static func _old(f: Fighter, look: Dictionary) -> bool:
	return FaceGen.tattoo_amount(look, f.face_seed, f.eth, 27) > 0 or InkStudio.clean(look.get("ink")).values().any(func(p: Dictionary) -> bool: return p.m != "none")


static func taken_from(f: Fighter, w: GameWorld = null) -> Dictionary:
	var look := RealPhotos.model_look(f, w)
	var first := RealPhotos.model_look(_born(f), w)
	var old := _old(f, look)
	return clean({"pecas": InkCatalog.clean(f.look.get("tinta")), "velhas": old or not _old(f, first), "tinha": old or _old(f, first)})


## Ele antes da mão do jogador.
static func _born(f: Fighter) -> Fighter:
	if f.look0.is_empty():
		return f
	var out := Workshop.double_of(f)
	# A ficha inteira de nascença: a marca de editado, sozinha, já tira dele a leitura da foto, e com ela o "sem tatuagem".
	out.look = out.look0.duplicate(true)
	return out


static func has_own(f: Fighter) -> bool:
	return not f.look0.is_empty() and KEYS.any(func(k: String) -> bool: return not FaceDesign._alike(f.look.get(k), f.look0.get(k)))


static func put_on(f: Fighter, raw: Dictionary) -> void:
	_give_back(f)
	if raw.is_empty():
		FaceDesign.calm(f)
		return
	BodyDesign.keep_birth(f)
	var d := full(raw)
	var list := InkCatalog.clean(d.pecas)
	if list.is_empty() and not f.look0.has("tinta"):
		f.look.erase("tinta")
	else:
		f.look["tinta"] = list
	# Modelo de fora (sem `tinha`) entra na pele limpa.
	if not (bool(d.velhas) and bool(d.tinha)):
		f.look["tt"] = 0
		f.look["ink"] = {}
	f.look["ed"] = 1
	FaceDesign.calm(f)


static func _give_back(f: Fighter) -> void:
	if f.look0.is_empty():
		return
	for k: String in KEYS:
		if f.look0.has(k):
			f.look[k] = f.look0[k].duplicate(true) if f.look0[k] is Dictionary or f.look0[k] is Array else f.look0[k]
		else:
			f.look.erase(k)


static func model(data: Dictionary) -> Fighter:
	var f := Workshop.sample("m")
	put_on(f, shelf(data))
	return f


static func thumb(data: Dictionary, size: Vector2i) -> Texture2D:
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var list: Array = (data.get("pecas", []) as Array).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("cm", 12.0)) > float(b.get("cm", 12.0)))
	var n := mini(3, list.size())
	for i in n:
		var tex := InkPlate.thumb(list[i].m)
		if tex == null:
			continue
		var art := tex.get_image()
		if art.has_mipmaps():
			art.clear_mipmaps()
		art.convert(Image.FORMAT_RGBA8)
		var cell := Vector2(size.x / float(n) - 4.0, size.y)
		var k := minf(cell.x / art.get_width(), cell.y / art.get_height())
		art.resize(maxi(1, roundi(art.get_width() * k)), maxi(1, roundi(art.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		out.blit_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), Vector2i(roundi((cell.x + 4.0) * i + (cell.x - art.get_width()) * 0.5), (size.y - art.get_height()) / 2))
	return ImageTexture.create_from_image(out)


# --- Sortear e prontos ---------------------------------------------------------------------------

static func shuffle(_group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var d := now.duplicate(true)
	d["velhas"] = false
	var list := []
	while list.is_empty():
		list = InkWear.outfit(rng.randi(), rng.randi_range(1, 3), InkWear.TASTE.keys()[rng.randi() % InkWear.TASTE.size()], rng.randf() < 0.3, 27)
	d["pecas"] = DesignSpec.value(DesignSpec.field(fields(), "pecas"), list)
	return d


## [chave, nome, semente, quantas (1 a 3), terra, só lugares que o top não cobre]
const READY := [
	["tradicional_fechado", "Clássica fechada", 11, 3, "eua", false], ["japonesa", "Japonesa", 12, 3, "asia", false], ["polinesia", "Polinésia", 13, 3, "pacifico", false],
	["nordica", "Nórdica", 14, 3, "norte", false], ["mexicana", "Mexicana", 15, 3, "mexico", false], ["fe_familia", "Fé e família", 16, 3, "brasil", false],
	["leste", "Lobos e cruzes", 17, 3, "leste", false], ["ilhas", "Marinheiro", 18, 3, "ilhas", false], ["tailandesa", "Tailandesa", 19, 2, "tailandia", false],
	["um_braco", "Um braço", 20, 2, "geral", false], ["espalhadas", "Espalhadas", 21, 2, "latino", false], ["poucas", "Poucas", 22, 1, "geral", false],
	["fina_f", "Traço fino", 23, 2, "geral", true], ["flores_f", "Braço e perna", 24, 3, "asia", true], ["delicadas_f", "Pequenas", 25, 1, "brasil", true],
	["fechada_f", "Corpo todo", 26, 3, "eua", true]]


static func presets() -> Array:
	if _ready.is_empty():
		for it: Array in READY:
			_ready.append([it[0], it[1], clean({"pecas": InkWear.outfit(it[2], it[3], it[4], it[5], 27)})])
	return _ready
