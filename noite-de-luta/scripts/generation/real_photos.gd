class_name RealPhotos
extends RefCounted
## Fotos de verdade dos lutadores do Mundo real (1.80, versão pessoal). Ficam só no aparelho, em
## `user://fotos_reais/<slug>.png` (nunca no repositório): baixadas no celular pelo
## `RealPhotoFetcher` (site do UFC primeiro, Wikipédia se não achar) ou escolhidas na galeria pela
## ficha do lutador. Valem pelo nome, então passam de uma carreira para a outra.
##
## Com foto, o retrato do lutador (Portraits, `spec.photo`) é a foto recortada no rosto e nos
## ombros; o boneco da luta 2D continua desenhado.

const DIR := "user://fotos_reais"
const SIDE := 512
const ACCENTS := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ą": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"ę": "e", "ě": "e", "í": "i", "ì": "i", "î": "i", "ï": "i", "ı": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o", "ő": "o",
	"ø": "o", "ú": "u", "ù": "u", "û": "u", "ü": "u", "ů": "u", "ű": "u", "ç": "c", "č": "c", "ć": "c", "ñ": "n", "ń": "n", "ň": "n",
	"ř": "r", "š": "s", "ś": "s", "ș": "s", "ş": "s", "ž": "z", "ź": "z", "ż": "z", "ď": "d", "đ": "d", "ť": "t", "ț": "t", "ł": "l",
	"ľ": "l", "ý": "y", "ğ": "g", "ė": "e", "İ": "i"}

## Sobe a cada foto nova ou apagada (o retrato guardado na memória troca).
static var rev := 0
static var _has := {}
static var _profiles := {}
static var _modeled := {}
static var _merged := {}
static var _provisional := {}
static var _baked := {}
static var _baked_loaded := false
static var baked_models := true
const BAKED := "res://data/world/modelos_foto.json"
static var _links := {}
static var _pfl := {}
static var _one := {}
static var _pages := {}
static var _aca_pages := {}
static var _photo_leagues := {}
static var _espn_ids := {}
static var _directory: Array = []
const ONE_CDN := "https://cdn.onefc.com/wp-content/uploads/"
const UFC_IMAGES := "https://www.ufc.com.br/images/"
const PFL_HEADSHOTS := "https://pflmma-prod.s3.amazonaws.com/fighters/headshots/"
## A grafia da ficha às vezes difere da usada no ranking.
# edicao_loja: inicio
const PAGES := {"anthony-romero":"anthony-romero-0", "regina-tarin":"regina-malpica-rivera", "abusupiyan-magomedov":"abus-magomedov",
	"sharabutdin-magomedov":"shara-magomedov", "beatriz-mesquita":"bia-mesquita",
	"patricio-pitbull":"patricio-freire", "quinton-jackson":"rampage-jackson"}
const HEADINGS := {"maheshate-hayisaer":"maheshate", "rong-zhu":"rongzhu", "alateng-heili":"alatengheili",
	"mingyang-zhang":"zhang-mingyang", "weili-zhang":"zhang-weili",
	"xiaonan-yan":"yan-xiaonan", "cong-wang":"wang-cong",
	"su-mudaerji":"sumudaerji", "mizuki-inoue":"mizuki", "benson-henderson":"ben-henderson",
	"abusupiyan-magomedov":"abus-magomedov", "sharabutdin-magomedov":"shara-magomedov",
	"beatriz-mesquita":"bia-mesquita", "quinton-jackson":"rampage-jackson"}
## O endereço sem sufixo é do peso-leve canadense. Só aceitar a
## ficha de Los Angeles para o atleta do peso-pena, inclusive ao renovar a foto.
const HOMONYMS := {"anthony-romero": "Los Angeles"}
# edicao_loja: fim
static var _versions := {}
static var _cleared_at := 0

class Updates:
	extends RefCounted
	signal changed(path: String)
static var updates := Updates.new()

## Fichas conferidas em 15/12/2026 com tools/real_photo_catalog.py.
## Só caminhos e nomes. Não há imagens no pacote.
static func official_source(key: String) -> String:
	if _links.is_empty():
		_links = DataDB._load("res://data/world/fotos_ufc.json")
		_pfl = DataDB._load("res://data/world/fotos_pfl.json")
		_one = DataDB._load("res://data/world/fotos_one.json")
	if _one.has(key):
		return "one"
	if _pfl.has(key):
		return "pfl"
	return "ufc" if _links.has(key) else ""


## A chave do arquivo no aparelho continua sendo o nome. A URL de origem
## usa a grafia da ficha da organização, inclusive em apelidos e homônimos.
static func page_slug(key: String, source: String) -> String:
	if _pages.is_empty():
		_pages = DataDB._load("res://data/world/fotos_paginas.json")
	var fallback: String = PAGES.get(key, key) if source == "ufc" else key
	return _pages.get(source, {}).get(key, fallback)


static func official_url(key: String) -> String:
	var url := ""
	match official_source(key):
		"one": url = ONE_CDN + String(_one[key])
		"pfl": url = PFL_HEADSHOTS + String(_pfl[key])
		"ufc":
			var leaf := String(_links[key])
			if leaf.is_empty() or ".." in leaf or ":" in leaf or leaf.begins_with("/"):
				return ""
			url = UFC_IMAGES + leaf
	return url if is_site_photo(url) else ""


## As lendas aposentadas da primeira temporada entram pelo arquivo de
## história, sem a marca de lutador ativo. A chave da história vale só
## dentro do próprio mundo, inclusive em carreiras de versões anteriores.
static func eligible(f: Fighter, w: GameWorld = null) -> bool:
	if FaceDesign.touched(f):
		return false
	# A chave de outra liga distingue homônimos. Não emprestar ao
	# atleta do ONE a foto, o estudo ou o rosto do atleta da PFL.
	if f != null and (f.vida.has("chave_ligas") or f.vida.has("espelho")):
		return false
	if MirrorWorld.is_mirror(w):
		return false
	if RealWorld.is_real_fighter(f):
		return true
	return w != null and f != null and (f.retired or f.vida.has("back")) and RealWorld.is_real(w) and w.fighter(f.id) == f and History.is_legend(w, f)


## Chave do rosto e do jeito medidos deste atleta, ou vazio. Na edição da loja o personagem fictício
## também tem a dele, sem ganhar com isso a busca de fotos do atleta real.
static func likeness_key(f: Fighter, w: GameWorld = null) -> String:
	if eligible(f, w) or worn(f):
		return slug_of(f)
	return ""


## Personagem da loja com o rosto do próprio jogo. O homônimo de outra liga fica de fora.
static func worn(f: Fighter) -> bool:
	return Edition.faces and f != null and f.vida.has("espelho") and not f.vida.has("chave_ligas") and not FaceDesign.touched(f)


## Alguns homônimos têm ficha real, mas não podem compartilhar uma foto por nome.
static func real_identity(f: Fighter, w: GameWorld = null) -> bool:
	# Quem ganhou outro rosto na Oficina deixa de usar a foto, a silhueta e as medidas do atleta real.
	if FaceDesign.touched(f):
		return false
	return eligible(f, w) or (RealWorld.is_real_fighter(f) and not f.vida.has("espelho") and not MirrorWorld.is_mirror(w))


static func needs_silhouette(f: Fighter, w: GameWorld = null) -> bool:
	return real_identity(f, w) and not has_photo(f, w) and (AppSettings.portrait_style == "2d" or PortraitLikeness.key_for(f, w).is_empty())


static func _changed(path: String) -> void:
	# 3.45: a fila de fotos grava nas threads dela; o aviso às telas vem na thread principal.
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		RealPhotos._changed.call_deferred(path)
		return
	_img_lock.lock()
	_shown.clear()
	_shown_order.clear()
	_master.clear()
	_master_order.clear()
	rev += 1
	if path == "":
		_has.clear()
		_versions.clear()
		_cleared_at = rev
	else:
		_has.erase(path)
		_versions[path] = rev
	_img_lock.unlock()
	updates.changed.emit(path)


## A escolha posterior do jogador prevalece sobre uma fila já iniciada.
static func changed_since(first: String, last: String, since: int) -> bool:
	var path := path_for(first, last)
	_img_lock.lock()
	var v := int(_versions.get(path, _cleared_at))
	_img_lock.unlock()
	return v > since


## As tabelas que as threads da fila de fotos consultam, carregadas antes na thread principal
## (carregar a mesma tabela preguiçosa em duas threads ao mesmo tempo corrompe o Dictionary).
## Os identificadores são somente de fichas públicas. Nenhuma imagem é
## incluída no jogo ou obtida ao carregar este índice local.
static func sports_index() -> void:
	if not _photo_leagues.is_empty():
		return
	_aca_pages = DataDB._load("res://data/world/fotos_aca.json")
	var cards := DataDB._load("res://data/world/elenco_regional.json")
	for group: Array in cards.get("categorias", {}).values():
		for entry: Variant in group:
			if not entry is Dictionary or entry.has("chave_ligas"):
				continue
			var key := slug(entry.get("nome",""),entry.get("sobrenome",""))
			if key != "" and not HOMONYMS.has(key):
				_photo_leagues[key] = entry.get("org","")
	var rows := DataDB._load("res://data/world/lutas_ligas.json")
	for label: String in rows:
		if not "|" in label or not rows[label] is Dictionary:
			continue
		var key := slug(label.get_slice("|",0),label.get_slice("|",1))
		var id := str(rows[label].get("espn",""))
		if id.is_valid_int() and id.to_int() > 0 and not HOMONYMS.has(key):
			# Duas fichas de mesmo nome nunca dão uma escolha automática.
			_espn_ids[key] = id if _espn_ids.get(key,id) == id else ""


static func sports_league(key: String) -> String:
	sports_index()
	return _photo_leagues.get(key,"")


static func aca_page(key: String) -> String:
	sports_index()
	return _aca_pages.get(key,"")


static func sports_id(key: String) -> String:
	sports_index()
	return _espn_ids.get(key,"")


static func warm_for_threads() -> void:
	sports_index()
	official_source("")
	page_slug("", "ufc")
	league_names()
	FaceFinder.ready()
	FacePoints.ready()


## Cada nova foto só invalida a textura do respectivo atleta.
static func bind_photo(spec: Dictionary) -> void:
	var path := String(spec.photo_path)
	if _available(path):
		spec["photo"] = "%s#%d" % [path, int(_versions.get(path, 0))]
		spec["temp"] = true
	else:
		spec.erase("photo")
		spec.erase("temp")


## Estudo de rosto para a foto estática. Os índices são os do editor, em ordem
## de formato, olhos, nariz, boca, sobrancelhas, queixo e expressão. As medidas
## locais an_* seguem VisualIdentity. O desenho é uma interpretação artística.
static func profile(key: String) -> Dictionary:
	var base := study(key)
	var model := PhotoModel.applicable_keys(PhotoModel.stored(key))
	if model.is_empty() or base.is_empty():
		return base
	if not _modeled.has(key):
		# 3.16: o modelo medido nas fotos (no aparelho) entra por cima do estudo.
		var out := base.duplicate()
		out.merge(model, true)
		_modeled[key] = out
	return _modeled[key]


## Esquece o estudo montado com o modelo das fotos (depois de medir de novo ou desfazer).
static func forget_profile(key: String) -> void:
	_modeled.erase(key)
	rev += 1
	updates.changed.emit(path_for(key, ""))


## O estudo do retrato sem o modelo das fotos.
static func study(key: String) -> Dictionary:
	if _profiles.is_empty():
		_profiles = DataDB._load("res://data/world/retratos_reais.json")
	var study: Dictionary = _profiles.get(key, {})
	if not study.has_all(["fs", "es", "ns", "mt", "bw", "cn", "ex"]) and not official_url(key).is_empty():
		# Quando só temos a ficha e o endereço oficial, o desenho provisório
		# usa variações moderadas, estáveis por atleta e independentes da vaga.
		# Não inventar uma análise facial nem copiar a foto no save ou no rig.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["retrato provisório", key])
		var fallback := {}
		for part: String in ["fs", "es", "ns", "mt", "bw", "cn"]:
			fallback[part] = rng.randi_range(0, RosterLook.OPTIONS[part].size() - 1)
		fallback["ex"] = [0, 1, 3, 5][rng.randi_range(0, 3)]
		for part: String in fallback:
			if not study.has(part):
				_provisional[key] = _provisional.get(key, []) + [part]
		study.merge(fallback, false)
		_profiles[key] = study
	# 3.16: medidas tiradas de fotos de cada atleta (ESPN e Sherdog), já no jogo.
	# Só completam o que o estudo feito à mão não definiu.
	if baked_models:
		var baked := baked_model(key)
		if not baked.is_empty():
			if not _merged.has(key):
				var out := study.duplicate()
				out.merge(baked, false)
				# 3.23: o que a foto mostra com clareza (corte, barba, cor) vale por cima.
				for k: Variant in baked_forced(key):
					if baked.has(k):
						out[k] = baked[k]
				_with_seen(key, out)
				_merged[key] = out
			return _merged[key]
	if not seen(key).is_empty():
		if not _merged.has(key):
			var out := study.duplicate()
			_with_seen(key, out)
			_merged[key] = out
		return _merged[key]
	return study


## Aparência conferida na foto de corpo inteiro (data/world/atletas_reais.json, 3.64): corte, barba,
## cor, tatuagens e corpo. Só escolhas do editor e medidas; as fotos ficam fora do jogo.
const SEEN := "res://data/world/atletas_reais.json"
static var _seen: Dictionary = {}
static var _seen_eth: Dictionary = {}
static var _seen_loaded := false


static func seen(key: String) -> Dictionary:
	if not _seen_loaded:
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(SEEN)) if FileAccess.file_exists(SEEN) else null
		if raw is Dictionary and raw.get("atletas") is Dictionary:
			var all := {}
			for slug_key: String in raw.atletas:
				var row: Dictionary = raw.atletas[slug_key]
				if row.has("eth"):
					_seen_eth[slug_key] = NameGenerator.ethnicity_index(String(row.eth))
					row.erase("eth")
				if not row.is_empty():
					all[slug_key] = RosterLook._controls(row)
			_seen = all
		_seen_loaded = true
	return _seen.get(key, {})


## Origem do atleta (índice da etnia) quando o país sozinho não diz. -1 sem anotação.
static func seen_origin(f: Fighter) -> int:
	if f.vida.has("chave_ligas") or f.vida.has("espelho"):
		return -1
	var key := slug_of(f)
	seen(key)
	return int(_seen_eth.get(key, -1))


## Carreiras de antes da 3.64: quem já estava no mundo recebe a origem, o corpo e as tatuagens
## conferidos na foto. O visual editado pelo jogador fica como está.
static func migrate(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f) or f.look.has("fis"):
			continue
		var origin := seen_origin(f)
		if origin >= 0 and not f.look.has("ed"):
			f.eth = origin
		wear_seen(f)


static func _with_seen(key: String, out: Dictionary) -> void:
	out.merge(seen(key), true)


## Corpo e tatuagens de verdade na ficha de quem entra no mundo. O físico segue a carreira daqui
## em diante (treino, idade e categoria mexem nele), por isso vai para a ficha e não só para o desenho.
static func wear_seen(f: Fighter) -> void:
	# Homônimo de outra liga não herda o corpo do atleta fotografado.
	if f.vida.has("chave_ligas") or f.vida.has("espelho"):
		return
	var row := seen(slug_of(f))
	if row.is_empty() or f.look.has("ed"):
		return
	f.look.merge(row, true)
	# 1 = o físico também veio da foto; 0 = só o que não é corpo (cabelo, barba, grisalho).
	f.look["fis"] = 1 if row.has("ms") else 0


## Partes do rosto (formato, olhos, nariz...) que o estudo só sorteou, sem análise à mão.
static func provisional(key: String) -> Array:
	study(key)
	return _provisional.get(key, [])


## Traços medidos nas fotos e gravados no jogo (data/world/modelos_foto.json, 3.16).
static func baked_forced(key: String) -> Array:
	baked_model(key)
	var entry: Variant = _baked.get(key)
	return (entry as Dictionary).get("forca", []) if entry is Dictionary else []


static func baked_model(key: String) -> Dictionary:
	if not _baked_loaded:
		_baked_loaded = true
		if FileAccess.file_exists(BAKED):
			var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKED))
			if raw is Dictionary and raw.get("atletas") is Dictionary:
				_baked = raw.atletas
	var entry: Variant = _baked.get(key, {})
	return PhotoModel.applicable_keys(entry) if entry is Dictionary else {}


## Para comparar com a 3.11 (ferramentas): liga ou desliga as medidas gravadas.
static func use_baked(on: bool) -> void:
	baked_models = on
	_merged.clear()
	_modeled.clear()


## A ficha antiga também recebe o retrato. Nunca gravar esta cópia no lutador,
## no save nem no rig. Respeitar edições e o elenco do jogador.
## Visual feito à mão (de fábrica ou no editor, sem original sorteado guardado).
static func hand_made(f: Fighter) -> bool:
	return f.look.has("ed") and (f.look0.is_empty() or f.look0.has("ed"))


## Penteado e cor escolhidos no editor valem mais que o cabelo recortado da foto (3.28).
const HAIR_KEYS := ["hs", "hc", "hair_taper", "hair_tint"]


## Tira o cabelo da foto (`scanh`) quando o jogador escolheu o cabelo no editor.
static func _photo_hair_rule(f: Fighter, look: Dictionary) -> Dictionary:
	if not look.has("scanh"):
		return look
	var selected: Array = f.look0.get("portrait_keys", [])
	for k: String in HAIR_KEYS:
		if k in selected:
			look.erase("scanh")
			break
	return look


## Depois de aplicar um novo escaneamento, o cabelo da foto volta a valer sobre o do editor.
static func forget_hair_choice(f: Fighter) -> void:
	if f == null or not f.look0.has("portrait_keys"):
		return
	var selected: Array = f.look0.portrait_keys
	for k: String in HAIR_KEYS:
		selected.erase(k)


## Os atletas com visual de fábrica (Alex Pereira, Islam, Topuria...) também recebem o molde e as cores
## da foto (3.82), enquanto o jogador não mexer no rosto.
const PHOTO_TONES := ["tm", "pm", "ps", "hs", "bd"]


static func _factory_look(f: Fighter, key: String) -> Dictionary:
	var row := seen(key)
	if int(row.get("fab", -1)) != int(f.look.get("semente", -2)):
		return f.look
	if not f.look0.is_empty():
		for control: String in MOULD_KEYS + ["hs", "hc", "bd", "sk"]:
			if f.look.get(control) != f.look0.get(control):
				return f.look
	var out := f.look.duplicate()
	for control: String in PHOTO_TONES:
		if row.has(control):
			out[control] = row[control]
	if FaceMould.has(key):
		out["molde"] = key
	return out


static func portrait_look(f: Fighter, w: GameWorld = null) -> Dictionary:
	if likeness_key(f, w) == "":
		return f.look
	# Um visual importado ou uma edição sem original guardado já é uma
	# interpretação completa do jogador.
	var key := slug_of(f)
	if hand_made(f):
		# 3.27: escanear pelas fotos no aparelho vem depois da edição e vale por cima dela.
		var scanned := PhotoModel.stored(key)
		if not (scanned.has("scan") or scanned.has("scanb")):
			return _factory_look(f, key)
		var edited := f.look.duplicate()
		edited.merge(PhotoModel.applicable_keys(scanned), true)
		return _photo_hair_rule(f, edited)
	var study := profile(key)
	if study.is_empty():
		# 3.27: atleta sem estudo à mão (ligas regionais, ONE, PFL): o escaneamento feito no
		# aparelho entra por cima do visual sorteado, com a mesma semente.
		var own := PhotoModel.applicable_keys(PhotoModel.stored(key))
		if own.is_empty():
			return f.look
		var mine := f.look.duplicate()
		mine.merge(own, true)
		return _photo_hair_rule(f, mine)
	var out := f.look.duplicate()
	var seed_value := hash(["retrato", key])
	out["semente"] = seed_value
	# A vaga sorteada não escolhe maxilar, cor do cabelo ou marcas do rosto.
	var dna := VisualIdentity.genome(seed_value)
	for axis: String in VisualIdentity.AXES:
		dna[axis] = snappedf(float(dna[axis]) * 0.33, 0.001)
	out["dna"] = dna
	out["portrait_turn"] = (float(seed_value % 101) - 50.0) * 0.006
	out["portrait_roll"] = 0.0
	out["portrait_pitch"] = 0.14
	out["sc"] = 0.0
	out["marks"] = 0
	# Nada de palavras, brasões ou desenhos sorteados no peito.
	out["tt"] = 0
	out["chest_hair"] = minf(0.32, float(out.get("chest_hair", 0.1)))
	out["er"] = 0
	out.merge(study, true)
	if FaceMould.has(key):
		out["molde"] = key
	# Um ajuste de roupa não troca o rosto. Em edições antigas, comparar
	# com o original. Nas novas, também vale selecionar o valor de fábrica.
	if f.look.has("ed"):
		var selected: Array = f.look0.get("portrait_keys", [])
		for control: String in out.keys():
			if control in selected or f.look.get(control) != f.look0.get(control):
				if f.look.has(control):
					out[control] = f.look[control]
				else:
					out.erase(control)
		# Quem mudou o rosto no editor fica com o rosto que escolheu.
		for control: String in MOULD_KEYS:
			if f.look.get(control) != f.look0.get(control):
				out.erase("molde")
				break
	return _photo_hair_rule(f, out)


## Formas do rosto que o molde da foto (FaceMould) já traz resolvidas.
const MOULD_KEYS := ["fs", "es", "ns", "mt", "bw", "cn", "an_width", "an_length", "an_jaw", "an_chin", "an_cheek", "an_eyes",
	"an_spacing", "an_nose", "an_mouth", "an_lips"]


## Eixos do genoma que desenham a cabeça. Os demais são do corpo e continuam
## vindo da ficha do lutador, para a troca de rosto não mexer no porte.
const HEAD_AXES := ["width", "length", "jaw", "chin", "cheek", "eyes", "spacing", "lid", "nose", "bridge", "tip",
	"mouth", "lips", "asym", "density", "volume", "growth", "brow", "brow_gap", "slant", "orbit", "ears"]
## Só fazem sentido na fotografia do retrato.
const PORTRAIT_ONLY := ["portrait_turn", "portrait_roll", "portrait_pitch"]
## O retrato limpa o peito e as marcas. O boneco mantém o que a ficha diz.
const BODY_KEEP := ["tt", "er", "sc", "marks", "chest_hair"]


## O rosto do retrato levado ao boneco da luta, ao corpo inteiro e ao vestiário (3.16).
## O boneco usava só a ficha e saía com outra cara. Agora segue o mesmo estudo do
## retrato (traços, cabelo, barba, pele e medidas an_*). O porte continua o da ficha.
## Nunca gravar no lutador nem no save: é montado a cada desenho.
static func model_look(f: Fighter, w: GameWorld = null) -> Dictionary:
	if f == null:
		return {}
	var portrait := portrait_look(f, w)
	if is_same(portrait, f.look):
		return f.look
	var study := profile(slug_of(f))
	var out := portrait.duplicate()
	for key: String in PORTRAIT_ONLY:
		out.erase(key)
	for key: String in BODY_KEEP:
		if study.has(key):
			continue
		if f.look.has(key):
			out[key] = f.look[key]
		else:
			out.erase(key)
	if not f.look.has("ed") and not study.has("tt"):
		# Sem registro de tatuagem, o atleta real entra limpo: o sorteio não inventa desenho em gente de verdade.
		out["tt"] = 0
	# O físico da ficha muda com a carreira. Um save de antes da 3.64 ainda tem o sorteado.
	if int(f.look.get("fis", 0)) == 1 or not study.has("ms"):
		for key: String in ["ms", "bf"]:
			if f.look.has(key):
				out[key] = f.look[key]
	# O genoma do retrato é mais neutro (um terço do sorteio). No corpo, manter
	# os eixos já resolvidos da ficha, inclusive o tipo físico e o treino.
	var body := VisualIdentity.resolve(f.face_seed, f.look)
	for axis: String in VisualIdentity.AXES + VisualIdentity.DETAILS:
		if axis in HEAD_AXES or study.has("an_" + axis):
			continue
		out["an_" + axis] = snappedf(float(body.get(axis, 0.0)), 0.001)
	return out


## O nome no jeito dos endereços do site do UFC: "Jiří Procházka" → "jiri-prochazka".
static func slug(first: String, last: String) -> String:
	var s := (first + " " + last).to_lower().strip_edges()
	var out := ""
	for ch in s:
		var c: String = ACCENTS.get(ch, ch)
		if c == " " or c == "-":
			if not out.ends_with("-") and out != "":
				out += "-"
		elif (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out.trim_suffix("-")


## A chave do que o jogo sabe deste atleta. Não muda quando ele troca de nome.
static func slug_of(f: Fighter) -> String:
	var root := f.root_name()
	return slug(root[0], root[1])


static func path_for(first: String, last: String) -> String:
	return DIR.path_join(slug(first, last) + ".png")


static func path_of(f: Fighter) -> String:
	if f == null:
		return ""
	var key := String(f.vida.get("portrait_key", ""))
	var own := key.length() == 32 and key.is_valid_hex_number(false)
	if own:
		var private := DIR.path_join("_local_" + key + ".png")
		# 4.22: carreira trazida de outro aparelho não traz o retrato particular. A foto baixada
		# pelo nome vale no lugar dele, em vez da silhueta.
		if _available(private) or not _by_name(f):
			return private
	var packed := ModPacks.photo(f)
	if packed != "":
		return packed
	var path := path_for(f.first, f.last)
	if _available(path) or not _by_name(f):
		return path
	for former: String in _former_paths(f):
		if _available(former):
			return former
	return path


## A foto deste atleta é achada pelo nome (o homônimo de outra liga e o personagem espelhado não
## usam a foto de quem tem o mesmo nome).
static func _by_name(f: Fighter) -> bool:
	return RealWorld.is_real_fighter(f) and not f.vida.has("chave_ligas") and not f.vida.has("espelho")


## Onde a foto está quando o atleta mudou de nome: no editor da carreira (`vida.nome0`) ou entre
## uma versão do elenco e outra (a chave das ligas e a ficha do UFCStats não mudam).
static func _former_paths(f: Fighter) -> Array:
	var out: Array = []
	for name: String in [String(f.vida.get("nome0", "")), String(f.vida.get("ligas", "")), RealWorld.name_of_stats(String(f.vida.get("ufcstats", "")))]:
		if "|" in name:
			out.append(path_for(name.get_slice("|", 0), name.get_slice("|", 1)))
	return out


## O retrato local é independente do nome e dos downloads do mundo real.
static func has_photo(f: Fighter, w: GameWorld = null) -> bool:
	return f != null and (eligible(f, w) or path_of(f).get_file().begins_with("_local_")) and _available(path_of(f))


## Um pacote entrou ou saiu: as fotos dele aparecem ou somem sem reabrir o jogo.
static func forget_files() -> void:
	_img_lock.lock()
	_has.clear()
	_shown.clear()
	_shown_order.clear()
	_master.clear()
	_img_lock.unlock()
	rev += 1


static func _available(path: String) -> bool:
	if not _has.has(path):
		if _has.size() > 4000:
			_has.clear()
		_has[path] = FileAccess.file_exists(path)
	return bool(_has[path])


## A foto disponível no aparelho entra na ficha, nas listas e nos cards.
static func show_photo(f: Fighter, w: GameWorld = null) -> bool:
	# O retrato particular continua disponível depois de aplicar as guias.
	# A preferência por desenho não substitui uma foto oficial.
	return has_photo(f, w) and not FaceDesign.touched(f) and (real_identity(f, w) or int(f.look.get("drawn_portrait", 0)) != 1)


static func count() -> int:
	var d := DirAccess.open(DIR)
	if d == null:
		return 0
	var n := 0
	for fn in d.get_files():
		if fn.ends_with(".png"):
			n += 1
	return n


static func remove_all() -> void:
	var d := DirAccess.open(DIR)
	if d != null:
		for fn in d.get_files():
			if fn.ends_with(".png") or fn.ends_with(".png.credit") or fn.ends_with(".png.bust.webp") or fn.ends_with(".png.pose.webp") or fn.ends_with(".png.crop") or fn.ends_with(".png.std"):
				d.remove(fn)
	_changed("")


static func remove(f: Fighter) -> void:
	if f != null and FileAccess.file_exists(path_of(f)):
		DirAccess.remove_absolute(path_of(f))
		_clear_bust(path_of(f))
		if FileAccess.file_exists(path_of(f) + ".credit"):
			DirAccess.remove_absolute(path_of(f) + ".credit")
		_mark_manual(path_of(f), false)
		_mark_standard(path_of(f), false)
		_changed(path_of(f))


# --- Imagem ------------------------------------------------------------------------------------

## A imagem de um arquivo baixado ou escolhido (JPG, PNG ou WebP, pelo começo do arquivo).
static func image_from_buffer(buf: PackedByteArray) -> Image:
	if buf.size() < 12:
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if buf[0] == 0xFF and buf[1] == 0xD8:
		err = img.load_jpg_from_buffer(buf)
	elif buf[0] == 0x89 and buf[1] == 0x50:
		err = img.load_png_from_buffer(buf)
	elif buf[0] == 0x52 and buf[1] == 0x49 and buf[8] == 0x57:
		err = img.load_webp_from_buffer(buf)
	return img if err == OK and not img.is_empty() else null


## O maior trecho contínuo evita confundir luva levantada, franja
## solta ou ruído nas bordas com a posição horizontal da cabeça.
static func _span(img: Image, used: Rect2i, row: int) -> Vector2i:
	var step := maxi(1, used.size.x / 384)
	var best := Vector2i.ZERO
	var start := -1
	for x in range(used.position.x, used.end.x, step):
		if img.get_pixel(x, row).a >= 0.52:
			if start < 0:
				start = x
			var width := x - start + step
			if width > best.y:
				best = Vector2i((start + x) / 2, width)
		else:
			start = -1
	return best


## Quadrado em volta de um rosto já medido: cabelo acima, queixo e o começo do peito
## abaixo, rosto no centro. Cabe na foto; se não couber o rosto inteiro, devolve vazio.
static func frame_around_face(face: Rect2, w: int, h: int) -> Rect2i:
	if face.size.x < 8.0 or face.size.y < 8.0 or w < 16 or h < 16:
		return Rect2i()
	var side := int(clampf(maxf(face.size.x * 2.45, face.size.y * 3.05), 32.0, float(mini(w, h))))
	var cx := face.position.x + face.size.x * 0.5
	var x := clampi(int(round(cx - float(side) * 0.5)), 0, w - side)
	var y := clampi(int(round(face.position.y - face.size.y * 0.62)), 0, h - side)
	var box := Rect2i(x, y, side, side)
	var guard := 0
	while guard < 6:
		var grown := Rect2(box).grow(2.0)
		if grown.has_point(face.position) and grown.has_point(face.position + face.size):
			return box
		side = int(float(side) * 0.86)
		if side < 32 or side > mini(w, h):
			return Rect2i()
		x = clampi(int(round(cx - float(side) * 0.5)), 0, w - side)
		y = clampi(int(round(face.position.y - face.size.y * 0.45)), 0, h - side)
		box = Rect2i(x, y, side, side)
		guard += 1
	return Rect2i()


## Busca a passagem do pescoço para os ombros. A transição pode vir
## antes da metade da foto quando a ficha traz também o tronco. A mesma
## regra serve para as poses de corpo inteiro e para os recortes da galeria.
## Foto opaca tenta antes o rosto (FaceFinder).
static func framing(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	# Foto com fundo (JPEG de site): o rosto manda no enquadramento. Recorte com
	# transparência continua pela silhueta, que já acha o pescoço.
	if img.detect_alpha() == Image.ALPHA_NONE:
		var faces := FaceFinder.find(img, 0.12)
		if not faces.is_empty():
			var faced := frame_around_face(faces[0].rect, w, h)
			if faced.size.x > 0:
				return faced
	var side := mini(w, h)
	var center := w / 2
	var y := 0 if h <= w else mini(int(h * 0.04), h - side)
	if img.detect_alpha() == Image.ALPHA_NONE:
		return Rect2i(center - side / 2, y, side, side)
	var used := img.get_used_rect()
	var tall := used.size.y
	if used.size.x < 16 or tall < 32:
		return Rect2i(center - side / 2, y, side, side)
	var centers: Array[int] = []
	var widths: Array[int] = []
	# A escala vem da silhueta, inclusive se o enquadramento for largo.
	var ref := mini(tall, used.size.x * 3)
	for pct: int in [6, 8, 10, 12, 14]:
		var span := _span(img, used, used.position.y + ref * pct / 100)
		if span.y >= used.size.x / 12:
			centers.append(span.x)
			widths.append(span.y)
	var full := float(tall) / used.size.x > 1.6
	var target := roundi(tall * 0.28) if full else tall
	if centers.size() >= 3:
		centers.sort()
		widths.sort()
		center = centers[centers.size() / 2]
		var head := widths[widths.size() / 2]
		var run := 0
		var stride := maxi(1, tall / 100)
		for row in range(ref * 12 / 100, tall * 60 / 100, stride):
			var upper := _span(img, used, used.position.y + row)
			if upper.y >= 1.55 * head and absi(upper.x - center) < head:
				run += 1
				if run == 3:
					var neck := row - 2 * stride
					# Restringir o zoom para não cortar a cabeça quando o cabelo
					# forma um pequeno trecho isolado no alto da foto.
					if neck >= head * 0.78 and neck <= head * 2.5:
						target = maxi(roundi(neck * 1.71), roundi(head * 1.94))
					break
			else:
				run = 0
	else:
		center = used.get_center().x
	side = clampi(target, mini(side, 16), side)
	y = clampi(used.position.y - int(side * 0.065), 0, h - side)
	return Rect2i(clampi(center - side / 2, 0, w - side), y, side, side)


## O retrato no padrão único (PortraitStandard): rosto no mesmo lugar e no mesmo tamanho em
## toda foto, de qualquer fonte. O recorte escolhido à mão não passa por aqui.
static func normalize_square(img: Image) -> Image:
	if img == null or img.is_empty():
		return img
	return PortraitStandard.apply(img)


## A foto guardada já está na régua atual do padrão?
static func standard_current(path: String) -> bool:
	return FileAccess.file_exists(path + ".std") and FileAccess.get_file_as_string(path + ".std").strip_edges() == str(PortraitStandard.VERSION)


static func _mark_standard(path: String, on: bool) -> void:
	if on:
		var f := FileAccess.open(path + ".std", FileAccess.WRITE)
		if f != null:
			f.store_string(str(PortraitStandard.VERSION))
			f.close()
	elif FileAccess.file_exists(path + ".std"):
		DirAccess.remove_absolute(path + ".std")


static func manual_crop(path: String) -> bool:
	return FileAccess.file_exists(path + ".crop")


static func _mark_manual(path: String, on: bool) -> void:
	var mark := path + ".crop"
	if on:
		var f := FileAccess.open(mark, FileAccess.WRITE)
		if f != null:
			f.store_string("{\"manual\":true}")
			f.close()
	elif FileAccess.file_exists(mark):
		DirAccess.remove_absolute(mark)


static func crop(src: Image, frame: Rect2i = Rect2i()) -> Image:
	if frame.size.x <= 0 or frame.size.x != frame.size.y or not Rect2i(Vector2i.ZERO, src.get_size()).encloses(frame):
		frame = framing(src)
	var out := src.get_region(frame)
	if out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	var alpha := out.detect_alpha() != Image.ALPHA_NONE
	if alpha:
		out.fix_alpha_edges()
	out.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	if not alpha:
		_soft_edges(out)
	return out


## Foto com fundo: o pé e os lados somem aos poucos, para assentar no cartaz e no quadro do
## retrato como as fotos recortadas.
static func _soft_edges(img: Image) -> void:
	var s := img.get_width()
	for y in s:
		var fy := clampf((1.0 - float(y) / s) / 0.22, 0.0, 1.0)
		for x in s:
			var e := minf(float(x), float(s - 1 - x)) / s
			var a := fy * clampf(e / 0.05, 0.0, 1.0)
			if a < 1.0:
				var c := img.get_pixel(x, y)
				c.a *= a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, c)


## A ONE fotografa o atleta sobre fundo cinza quase preto. Só se
## elimina o fundo quando os dois lados concordam no tom de estúdio.
## Percorrer das bordas para dentro preserva olhos, tinta e roupa escura.
static func studio_cutout(src: Image) -> Image:
	if src.detect_alpha() != Image.ALPHA_NONE or mini(src.get_width(), src.get_height()) < 96:
		return src
	var w := src.get_width()
	var h := src.get_height()
	var bg := src.get_pixel(1, int(h * 0.15))
	if bg.v > 0.19 or bg.v - minf(bg.r, minf(bg.g, bg.b)) > 0.028:
		return src
	for edge: int in [1, w - 2]:
		for level: float in [0.02, 0.15, 0.27, 0.38]:
			if _difference(src.get_pixel(edge, int(h * level)), bg) > 0.037:
				return src
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var clear := Color(0, 0, 0, 0)
	for y in h:
		var left := 0
		var right := w - 1
		# Salto curto para as margens uniformes do JPEG. A transição de
		# três pixels mantém o recorte suave antes da redução de tamanho.
		while left + 3 < w and _difference(img.get_pixel(left + 3, y), bg) < 0.039:
			left += 4
		while left < w and _difference(img.get_pixel(left, y), bg) < 0.039:
			left += 1
		if left > 0:
			img.fill_rect(Rect2i(0, y, left, 1), clear)
		if left >= w:
			continue
		while right - 3 > left and _difference(img.get_pixel(right - 3, y), bg) < 0.039:
			right -= 4
		while right > left and _difference(img.get_pixel(right, y), bg) < 0.039:
			right -= 1
		if right + 1 < w:
			img.fill_rect(Rect2i(right + 1, y, w - right - 1, 1), clear)
		if right - left > 6:
			for i in 3:
				for x: int in [left + i, right - i]:
					var c := img.get_pixel(x, y)
					c.a = maxf(smoothstep(0.037, 0.146, _difference(c, bg)), (i + 1) * 0.25)
					img.set_pixel(x, y, c)
	var used := img.get_used_rect()
	if used.size.y < h * 0.59 or used.size.x < w * 0.24:
		return src
	return img


static func _difference(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


## Arquivo adicional apenas para fotografias oficiais com tronco.
## Fichas e miniaturas compartilham a mesma versão do retrato.
static func _clear_bust(path: String) -> void:
	for suffix: String in [".bust.webp", ".pose.webp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


static func bust_image(src: Image, studio := false) -> Image:
	if src.detect_alpha() == Image.ALPHA_NONE:
		return null
	var used := src.get_used_rect()
	if used.size.y < 160 or used.size.x < 88:
		return null
	var frame := framing(src)
	# A foto com só o rosto e os ombros deve continuar em primeiro plano.
	if not studio and used.size.y < frame.size.y * 1.23:
		return null
	var height := mini(used.size.y, roundi(frame.size.y * 2.17))
	return _studio_frame(src, used, height)


static func _studio_frame(src: Image, used: Rect2i, height: int) -> Image:
	var rect := Rect2i(used.position, Vector2i(used.size.x, height))
	var cut := src.get_region(rect)
	cut.convert(Image.FORMAT_RGBA8)
	cut.fix_alpha_edges()
	var k := float(SIDE) * 0.953 / maxi(height, rect.size.x)
	cut.resize(maxi(1, roundi(rect.size.x * k)), maxi(1, roundi(height * k)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), Vector2i((SIDE - cut.get_width()) / 2, SIDE - cut.get_height()))
	return out


## Guarda a foto (já recortada) de um lutador. "" se deu certo, senão o motivo.
static func save_for(first: String, last: String, img: Image, frame: Rect2i = Rect2i(), source: Dictionary = {}, torso: Image = null) -> String:
	return _save_path(path_for(first, last), img, frame, source, torso)


static func save_portrait(w: GameWorld, f: Fighter, img: Image, frame: Rect2i) -> String:
	if eligible(f, w):
		return save_for(f.first, f.last, img, frame)
	var key := String(f.vida.get("portrait_key", ""))
	if key.length() != 32 or not key.is_valid_hex_number(false):
		key = Crypto.new().generate_random_bytes(16).hex_encode()
	var err := _save_path(DIR.path_join("_local_" + key + ".png"), img, frame, {}, null)
	if err == "":
		f.vida["portrait_key"] = key
	return err


static func _save_path(path: String, img: Image, frame: Rect2i, source: Dictionary, torso: Image) -> String:
	if img == null or img.is_empty():
		return "Imagem inválida."
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := path + ".part"
	var automatic: bool = frame == Rect2i() and source.get("source", "") in ["ufc", "pfl", "one"]
	var studio: bool = automatic and source.source == "one"
	var original := studio_cutout(img) if studio else img
	# Sem recorte escolhido à mão, toda foto entra no padrão único (rosto como régua).
	var manual := frame != Rect2i()
	PortraitStandard.cut_scenes = AppSettings.photo_cutout
	if manual and AppSettings.photo_cutout and original.detect_alpha() == Image.ALPHA_NONE:
		# 3.45: o recorte escolhido à mão também sai sem o fundo (mesmo tamanho: o quadro vale).
		var m := PortraitStandard.measure(original)
		if m.get("how", "") == "rosto":
			original = BackgroundCut.cut(original, m.face)
	var framed := crop(original, frame) if manual else PortraitStandard.apply(img)
	if framed == null or framed.get_used_rect().size.y < SIDE / 4:
		framed = crop(img, frame)
	_mark_manual(path, manual)
	if framed.save_png(tmp) != OK or DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return "Não foi possível guardar a foto."
	# Uma troca manual de enquadramento também substitui a versão
	# aberta. Não reutilizar o busto do arquivo anterior na nova ficha.
	_clear_bust(path)
	_mark_standard(path, not manual)
	if automatic:
		var bust := bust_image(torso if torso != null else original, studio)
		if bust != null and bust.save_webp(tmp, true, 0.94) == OK:
			if DirAccess.rename_absolute(tmp, path + ".bust.webp") != OK:
				DirAccess.remove_absolute(tmp)
		# Na busca individual, a mesma ficha pode fornecer a foto em pé.
		# Preserva o enquadramento até o calção sem uma nova requisição.
		if bust != null and torso != null and source.source == "ufc":
			var used := torso.get_used_rect()
			if used.size.y > used.size.x * 1.35:
				var h := mini(used.size.y, roundi(used.size.x * 2.1))
				var pose := _studio_frame(torso, used, h)
				if pose.save_webp(tmp, true, 0.94) == OK and DirAccess.rename_absolute(tmp, path + ".pose.webp") != OK:
					DirAccess.remove_absolute(tmp)
	var credit := path + ".credit"
	if FileAccess.file_exists(credit):
		DirAccess.remove_absolute(credit)
	if not source.is_empty():
		var f := FileAccess.open(credit, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"credit":source.credit, "page":source.page, "source":source.source}))
			f.close()
	_changed(path)
	return ""


static func credit_for(first: String, last: String) -> Dictionary:
	var file := path_for(first, last) + ".credit"
	if not FileAccess.file_exists(file):
		return {}
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if info is Dictionary and info.get("credit") is String and info.get("page") is String and info.get("source") is String:
		return info
	return {}


## Foto escolhida na galeria para um lutador.
static func gallery_image(src: String) -> Image:
	var fa := FileAccess.open(src, FileAccess.READ)
	if fa == null:
		return null
	var img := image_from_buffer(fa.get_buffer(fa.get_length()))
	if img != null:
		var longest := maxi(img.get_width(), img.get_height())
		if longest > 2048:
			var scale_k := 2048.0 / longest
			img.resize(maxi(1, roundi(img.get_width() * scale_k)), maxi(1, roundi(img.get_height() * scale_k)), Image.INTERPOLATE_BILINEAR)
	return img


## A foto no tamanho pedido, com a cor já multiplicada pela opacidade (como os retratos do
## Portraits), ou null. Roda na thread dos retratos.
static var _shown: Dictionary = {}
static var _shown_order: Array[String] = []
## Quadrado já normalizado e pré-multiplicado, no tamanho do arquivo. Outro px só redimensiona.
static var _master: Dictionary = {}
static var _master_order: Array[String] = []
## 3.45: até três threads de retrato chamam `image_at` ao mesmo tempo (e a principal limpa os
## caches quando chega foto nova). Sem trava, duas threads mexiam nos mesmos Dictionary/Array e
## gravavam o mesmo arquivo: no celular, com fotos baixadas, isso derruba o jogo sem aviso.
static var _img_lock := Mutex.new()


## Solta as fotos decodificadas (aviso de pouca memória do sistema). São refeitas do arquivo.
static func trim_images() -> void:
	_img_lock.lock()
	_shown.clear()
	_shown_order.clear()
	_master.clear()
	_master_order.clear()
	_img_lock.unlock()


static func image_at(path: String, px: int) -> Image:
	_img_lock.lock()
	var img := _image_at(path, px)
	_img_lock.unlock()
	return img


static func _image_at(path: String, px: int) -> Image:
	var key := "%s@%d" % [path, px]
	if _shown.has(key):
		return _shown[key]
	var src: Image = _master.get(path)
	if src == null:
		if not FileAccess.file_exists(path):
			return null
		src = image_from_buffer(FileAccess.get_file_as_bytes(path))
		if src == null or src.is_empty() or not src.get_used_rect().has_area():
			return null
		if src.get_format() != Image.FORMAT_RGBA8:
			src.convert(Image.FORMAT_RGBA8)
		# Arquivo que não é quadrado (de uma versão antiga ou posto à mão na pasta): entra no padrão.
		if src.get_width() != src.get_height():
			src = crop(src)
		# Foto guardada com uma régua anterior entra no padrão uma vez e é regravada.
		if not manual_crop(path) and not path.ends_with(".bust.webp") and not path.ends_with(".pose.webp") and not standard_current(path):
			var ruled := PortraitStandard.apply(src)
			# O recorte do fundo que apaga a pessoa não pode apagar a foto guardada.
			if ruled != null and ruled.get_used_rect().size.y >= SIDE / 4:
				src = ruled
			if src.save_png(path + ".part") == OK and DirAccess.rename_absolute(path + ".part", path) == OK:
				_mark_standard(path, true)
		# Reduzir depois da pré-multiplicação impede que a cor de fundo
		# invisível se misture aos fios de cabelo em miniatura.
		src.premultiply_alpha()
		_master[path] = src
		_master_order.append(path)
		while _master_order.size() > 16:
			_master.erase(_master_order.pop_front())
	var img := src
	if src.get_width() != px:
		img = src.duplicate()
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	_shown[key] = img
	_shown_order.append(key)
	while _shown_order.size() > 48:
		_shown.erase(_shown_order.pop_front())
	return img


# --- Onde está a foto ----------------------------------------------------------------------------

## Busca por nome e sobrenome, nunca pelo nome de um adversário citado
## na página. Só aceita a ficha se o título também identificar o atleta.
static func page_matches(html: String, key: String) -> bool:
	if HOMONYMS.has(key) and not html.contains(String(HOMONYMS[key])):
		return false
	var h := html.find("hero-profile__name")
	if h < 0:
		return false
	var i := html.find(">", h)
	var j := html.find("<", i + 1)
	if i < 0 or j <= i or j - i > 128:
		return false
	var label := html.substr(i + 1, j - i - 1).strip_edges().xml_unescape()
	var title := slug(label.replace("’", "'").replace("&#039;", "'"), "")
	return title == key or title == HEADINGS.get(key, key)


## Alguns caminhos históricos de imagem do UFC usam barras duplamente
## codificadas. Só a chave literal em fotos_ufc é uma exceção válida.
static func known_legacy_photo(url: String) -> bool:
	if not url.begins_with(UFC_IMAGES) or not "%252F" in url:
		return false
	if _links.is_empty():
		official_source("")
	return _links.find_key(url.trim_prefix(UFC_IMAGES)) != null


static func is_site_photo(url: String) -> bool:
	if not url.begins_with("https://"):
		return false
	if url.begins_with(ONE_CDN):
		var file_one := url.trim_prefix(ONE_CDN)
		return RegEx.create_from_string("^[0-9]{4}/[0-9]{2}/[A-Za-z0-9_-]+[.](jpg|png|webp)$").search(file_one) != null
	if url.begins_with(PFL_HEADSHOTS):
		var file := url.trim_prefix(PFL_HEADSHOTS)
		return file.ends_with(".png") and file.get_file() == file and not ".." in file and file.trim_suffix(".png").replace("-", "").is_valid_hex_number()
	var host := url.get_slice("/", 2).to_lower()
	if host not in ["www.ufc.com", "ufc.com", "www.ufc.com.br", "dmxg5wxfqgb4u.cloudfront.net"]:
		return false
	for word: String in ["logo", "comingsoon", "no_image", "no-profile-image", "placeholder", "default-avatar", "/photo_galleries/"]:
		if url.to_lower().contains(word):
			return false
	return true


## A ficha atual do UFC fornece o retrato de rosto em og:image. No
## histórico da mesma página há também fotos dos adversários.
static func _portrait_url(html: String) -> String:
	var m := html.find('property="og:image"')
	if m < 0:
		return ""
	var c := html.find('content="', m)
	if c < 0 or c > m + 200 or html.find(">", m) < c:
		return ""
	var end := html.find('"', c + 9)
	if end <= c + 9:
		return ""
	var url := html.substr(c + 9, end - c - 9).xml_unescape()
	return url if is_site_photo(url) else ""


## Se o retrato mudou de endereço, usar o novo. Se o próprio endereço
## da ficha já falhou, tentar o corpo inteiro, que permite recorte local.
static func parse_ufc(html: String, failed_url: String = "") -> String:
	var portrait := _portrait_url(html)
	if portrait != "" and (failed_url == "" or portrait.get_slice("/images/", 1) != failed_url.get_slice("/images/", 1)):
		return portrait
	var i := html.find("styles/athlete_bio_full_body/")
	if i < 0:
		var h := html.find("hero-profile__image")
		if h >= 0:
			var s2 := html.find("src=\"", h)
			if s2 >= 0 and s2 - h < 800:
				i = s2 + 5
	if i >= 0:
		var url := ""
		# srcset traz vários endereços separados por espaço: fica o da foto.
		for tok in _quoted_at(html, i).split(" ", false):
			if tok.contains("/") and (url == "" or tok.contains("athlete_bio_full_body") and not url.contains("athlete_bio_full_body")):
				url = tok.trim_suffix(",")
		if url.begins_with("/"):
			url = "https://www.ufc.com" + url
		if url.begins_with("http"):
			return url
	return ""


## O texto entre aspas que contém a posição `i`.
static func _quoted_at(html: String, i: int) -> String:
	var a := maxi(html.rfind("\"", i), html.rfind("'", i))
	var b := html.find("\"", i)
	var b2 := html.find("'", i)
	if b < 0 or (b2 >= 0 and b2 < b):
		b = b2
	if a < 0 or b < 0 or b - a > 1200:
		return ""
	return html.substr(a + 1, b - a - 1).replace("&amp;", "&").strip_edges()


## Para as lendas sem foto no catálogo do UFC, consultar o verbete exato.
## Para nomes importados ou se o site mudou, buscar com a modalidade.
static func wiki_url(first: String, last: String) -> String:
	var api := "https://en.wikipedia.org/w/api.php?action=query&format=json&redirects=1&prop=pageimages&piprop=thumbnail&pithumbsize=640&pilicense=free"
	var key := slug(first, last)
	var title := (first + " " + last).strip_edges()
	if not profile(key).is_empty() and official_url(key).is_empty():
		if key == "maurice-smith":
			title += " (fighter)"
		return api + "&titles=" + title.uri_encode()
	return api + "&generator=search&gsrlimit=1&gsrsearch=" + (title + " mixed martial artist").uri_encode()


static func parse_wiki(body: String, key: String = "") -> String:
	var d: Variant = JSON.parse_string(body)
	if not d is Dictionary or not d.get("query") is Dictionary:
		return ""
	var pages: Variant = d.query.get("pages", {})
	if not pages is Dictionary:
		return ""
	for k: Variant in pages:
		if not pages[k] is Dictionary:
			continue
		var p: Dictionary = pages[k]
		var title := slug(String(p.get("title", "")).get_slice(" (", 0), "")
		if key != "" and title != key:
			continue
		var t: Variant = p.get("thumbnail")
		if not t is Dictionary:
			continue
		var url := String(t.get("source", ""))
		if not url.begins_with("https://upload.wikimedia.org/") and not url.begins_with("https://thumb.wikimedia.org/"):
			continue
		# Evitar miniaturas de eventos, duplas ou logotipos.
		var file := slug(url.get_slice("?", 0).get_file().uri_decode().replace("_", " "), "")
		if key == "" or (not file.contains("-vs-") and file.replace("-", "").contains(key.replace("-", ""))):
			return url
	return ""


## As fichas publicadas também aparecem no diretório fora da carreira.
## Uma foto salva para um convidado não o adiciona ao mundo da simulação.
static func _directory_names() -> Array:
	if _directory.is_empty():
		var guests: Dictionary = DataDB._load(RealWorld.UFC_PROFILES).get("convidados", {})
		var leagues: Dictionary = DataDB._load("res://data/world/perfis_ligas.json").get("atletas", {}) if FileAccess.file_exists("res://data/world/perfis_ligas.json") else {}
		for group: Dictionary in [guests, leagues]:
			for key: String in group:
				var title := String(group[key].get("nome", "")).strip_edges()
				if slug(title, "") != key or official_source(key).is_empty():
					continue
				var first := title.get_slice(" ", 0)
				_directory.append([first, title.trim_prefix(first).strip_edges(), key])
	return _directory


## [[nome, sobrenome, slug do UFC]]. Campeões, elenco, história e diretório.
static func wanted(include_directory := true) -> Array:
	var out: Array = []
	var seen := {}
	var cats: Dictionary = RealWorld.doc().get("categorias", {})
	# Baixar primeiro os campeões de todas as categorias, depois os
	# primeiros colocados de cada uma. Uma fila longa pode ser interrompida.
	var depth := 0
	for group: Array in cats.values():
		depth = maxi(depth, group.size())
	for index in depth:
		for div: String in cats:
			if index >= cats[div].size() or not cats[div][index] is Dictionary:
				continue
			var e: Dictionary = cats[div][index]
			var n := String(e.get("nome", ""))
			var s := String(e.get("sobrenome", ""))
			var k := slug(n, s)
			if k != "" and not seen.has(k):
				seen[k] = true
				out.append([n, s, String(e.get("ufc", k))])
	var hist := DataDB._load("res://data/world/historia_real.json")
	for key: String in (hist.get("lendas", {}) as Dictionary):
		var d: Dictionary = hist["lendas"][key]
		var k2 := slug(String(d["n"]), String(d["s"]))
		if not seen.has(k2):
			seen[k2] = true
			out.append([String(d["n"]), String(d["s"]), k2])
	if include_directory:
		# 4.22: as promessas do Mundo real também estão na carreira e ficavam fora da fila de fotos.
		for group: Variant in (DataDB._load(RealWorld.PROSPECTS).get("categorias", {}) as Dictionary).values():
			for e: Variant in group:
				var k3 := slug(String(e.get("nome", "")), String(e.get("sobrenome", ""))) if e is Dictionary else ""
				if k3 != "" and not seen.has(k3):
					seen[k3] = true
					out.append([String(e.nome), String(e.get("sobrenome", "")), k3])
		for row: Array in _directory_names():
			if not seen.has(row[2]):
				seen[row[2]] = true
				out.append(row.duplicate())
		# 3.27: todos os lugares reais do jogo, não só o UFC: elenco do ONE, KSW, Oktagon, ACA,
		# RIZIN e quem tem a carreira das outras ligas (PFL e regionais). Busca pela ESPN e Sherdog.
		for row: Array in league_names():
			if not seen.has(row[2]):
				seen[row[2]] = true
				out.append(row.duplicate())
	return out


static var _league_rows: Array = []


## [[nome, sobrenome, chave]] de quem está nas outras ligas de verdade do jogo.
static func league_names() -> Array:
	if _league_rows.is_empty():
		var seen := {}
		var cats: Dictionary = DataDB._load(RealWorld.REGIONAL).get("categorias", {})
		for div: String in cats:
			for e: Variant in cats[div]:
				if e is Dictionary and not e.has("chave_ligas"):
					_league_row(String(e.get("nome", "")), String(e.get("sobrenome", "")), seen)
		var careers: Dictionary = DataDB._load("res://data/world/lutas_ligas.json")
		for k: String in careers:
			if "|" in k:
				_league_row(k.get_slice("|", 0), k.get_slice("|", 1), seen)
	return _league_rows


static func _league_row(first: String, last: String, seen: Dictionary) -> void:
	var k := slug(first, last)
	if k == "" or seen.has(k):
		return
	seen[k] = true
	_league_rows.append([first, last, k])


## Atleta das outras ligas, sem ficha oficial de UFC, PFL ou ONE no catálogo de fotos.
static func from_other_league(key: String) -> bool:
	if official_source(key) != "":
		return false
	for row: Array in league_names():
		if row[2] == key:
			return true
	return false
