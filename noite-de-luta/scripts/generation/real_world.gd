class_name RealWorld
extends RefCounted
## Mundo real (1.77, versão pessoal da dona do projeto, pedido dela): a carreira nova pode sair com
## os lutadores de verdade do UFC no topo de cada categoria, as academias de verdade e as
## organizações de verdade no lugar das inventadas.
##
## O elenco mora em `data/world/mundo_real.json` (do campeão para baixo, na ordem do ranking). Um
## arquivo importado nas Configurações (`user://mundo_real.json`, mesmo formato) vale no lugar do
## que vem no jogo. Cada lutador real toma o lugar do gerado que estava na mesma posição do
## ranking: o nível, o rating e a fama ficam os do lugar, então campeões, rankings, eventos e
## contratos continuam coerentes. Nome, apelido, país, idade, estilo, cartel e academia vêm do
## arquivo. A ficha usa o retrato individual de RealPhotos ou uma foto do aparelho.
##
## O mundo real fica marcado no save (`event_counters._real`); `sync` troca os nomes das
## organizações nos dados do jogo quando a carreira aberta é de mundo real e devolve os inventados
## quando não é.

const Evidence := preload("res://scripts/generation/mma_evidence.gd")
const AthleteBook := preload("res://scripts/systems/athlete_book.gd")
const BUNDLED := "res://data/world/mundo_real.json"
const UFC_RANKINGS := "res://data/world/ufc_rankings.json"
const UFC_PROFILES := "res://data/world/ufc_ativos.json"
const USER := "user://mundo_real.json"
const REGIONAL := "res://data/world/elenco_regional.json"
## Promessas que ainda não estão no elenco principal nem no regional.
const PROSPECTS := "res://data/world/promessas.json"

## Pedido da tela de carreira nova: o próximo mundo gerado sai real (o gerador apaga o pedido).
static var pending := false
static var _active := false
static var _orig: Dictionary = {}
static var _doc: Dictionary = {}
static var _base: Dictionary = {}


# --- Arquivo do elenco -------------------------------------------------------------------------

static func doc() -> Dictionary:
	# Não importar nomes, fotografias ou fichas privadas do outro modo.
	if MirrorWorld.active():
		if _base.is_empty():
			_base = _read(BUNDLED)
		return _base
	if _doc.is_empty():
		_doc = _read(USER)
		if _doc.is_empty():
			_doc = _read(BUNDLED)
	return _doc


static func uses_import() -> bool:
	return not MirrorWorld.active() and has_user_file()


static func has_user_file() -> bool:
	return FileAccess.file_exists(USER)


static func _read(path: String) -> Dictionary:
	path = DataDB.WorldMod.path_for(path)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and (parsed as Dictionary).get("categorias", null) is Dictionary:
		return parsed
	return {}


## Peso listado na ficha esportiva, em kg. É uma referência histórica,
## separada do limite da divisão atual e do peso habitual da simulação.
## Em um save anterior, não associar a ficha atual a uma carreira já editada.
static func profile_kg(f: Fighter) -> float:
	if not is_real_fighter(f):
		return 0.0
	var value: Variant = f.vida.get("peso_ficha")
	return float(value) if _number(value, 35.0, 150.0) else 0.0


static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low and float(value) <= high


## Só centímetros inteiros. O editor também aceita fichas parciais, nas
## quais uma medida publicada convive com outra estimada pelo gerador.
static func _measure_error(e: Dictionary, div: String) -> String:
	var limit := float(DataDB.division(div).get("limit_kg", 0.0))
	if e.has("altura") and (not _number(e.altura, 145.0, 215.0) or int(e.altura) != e.altura):
		return "A altura deve ser um número inteiro de 145 a 215 cm."
	var low := float(e.get("altura", 145.0)) - 15.0
	var high := float(e.get("altura", 215.0)) + 25.0
	if e.has("envergadura") and (not _number(e.envergadura, low, high) or int(e.envergadura) != e.envergadura):
		return "A envergadura deve ser um número inteiro de %d a %d cm." % [int(low), int(high)]
	if e.has("peso_ficha") and not _number(e.peso_ficha, 35.0, 150.0):
		return "O peso da ficha deve ser informado em kg, entre 35 e 150."
	var min_kg := limit * (0.78 if div == "M120" else 0.87)
	if e.has("peso_habitual") and not _number(e.peso_habitual, min_kg, limit * 1.2):
		return "O peso habitual deve estar entre %.1f e %.1f kg." % [ceilf(min_kg * 10.0) / 10.0, floorf(limit * 12.0) / 10.0]
	return ""


## Lê um arquivo de elenco e diz o que há de errado ("" = serve).
static func check_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "Arquivo não encontrado."
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return "O arquivo não é um JSON válido."
	var cats: Variant = (parsed as Dictionary).get("categorias", null)
	if not cats is Dictionary or (cats as Dictionary).is_empty():
		return "Falta a lista \"categorias\"."
	var n := 0
	for div: String in cats:
		if DataDB.division(div).is_empty():
			return "Categoria desconhecida: %s." % div
		if not cats[div] is Array:
			return I18n.t("Lista de lutadores inválida em %s.") % div
		for e: Variant in (cats[div] as Array):
			if not e is Dictionary or String((e as Dictionary).get("sobrenome", "")) == "":
				return "Lutador sem sobrenome em %s." % div
			var issue := _measure_error(e, div)
			if issue != "":
				return "%s (%s) · %s" % [String(e.sobrenome), div, issue]
			if not e.get("visual", {}) is Dictionary:
				return I18n.t("Visual inválido em %s.") % div
			if e.has("mes") and (not (e.mes is int or e.mes is float) or e.mes < 1 or e.mes > 12 or int(e.mes) != e.mes):
				return I18n.t("Mês de nascimento inválido em %s.") % div
			if e.has("sem_resultado") and (not (e.sem_resultado is int or e.sem_resultado is float) or e.sem_resultado < 0 or e.sem_resultado > 999 or int(e.sem_resultado) != e.sem_resultado):
				return I18n.t("Cartel inválido em %s.") % div
			if e.has("alterna") and not e.alterna is bool:
				return I18n.t("Base alternada inválida em %s.") % div
			if e.has("estilo2") and (not e.estilo2 is String or (e.estilo2 != "" and not Styles.bases().has(e.estilo2))):
				return I18n.t("Segunda arte inválida em %s.") % div
			var overrides: Variant = e.get("atributos", {})
			if not overrides is Dictionary:
				return I18n.t("Atributos inválidos em %s.") % div
			for key: String in overrides:
				var value: Variant = overrides[key]
				if key not in Fighter.ATTRS or not (value is float or value is int) or not (value >= 1 and value <= 100):
					return I18n.t("Atributo inválido em %s.") % div
			n += 1
	return "" if n > 0 else "Nenhum lutador no arquivo."


## Traz um arquivo de elenco para o jogo. Devolve "" ou o erro.
static func import_file(path: String) -> String:
	var err := check_file(path)
	if err != "":
		return err
	var src := FileAccess.get_file_as_string(path)
	var f := FileAccess.open(USER, FileAccess.WRITE)
	if f == null:
		return "Não foi possível guardar o elenco."
	f.store_string(src)
	f.close()
	_doc = {}
	_by_name = {}
	_by_stats = {}
	return ""


## Volta para o elenco que vem no jogo.
static func reset_file() -> void:
	if has_user_file():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER))
	_doc = {}
	_by_name = {}
	_by_stats = {}


## Grava o elenco em uso num arquivo para editar fora do jogo.
static func export_file(path: String, w: GameWorld = null) -> bool:
	var src := FileAccess.get_file_as_string(USER if has_user_file() else DataDB.WorldMod.path_for(BUNDLED))
	if is_real(w) and not MirrorWorld.is_mirror(w):
		var copy := doc().duplicate(true)
		var rows := {}
		# O ranking e a categoria podem mudar. Evita transferir um visual entre homônimos.
		for group: Array in copy.categorias.values():
			for row: Dictionary in group:
				var key := [row.get("nome", ""), row.sobrenome]
				rows[key] = null if rows.has(key) else row
		for fighter: Fighter in w.fighters.values():
			if not is_real_fighter(fighter) or not fighter.look.has("ed"):
				continue
			var row: Variant = rows.get([fighter.first, fighter.last])
			if row is Dictionary:
				RosterLook.write(row, fighter)
		src = JSON.stringify(copy, "\t", false)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(src)
	f.close()
	return true


static func count() -> int:
	var n := 0
	for div: String in (doc().get("categorias", {}) as Dictionary):
		n += (doc()["categorias"][div] as Array).size()
	return n


# --- Mundo marcado -----------------------------------------------------------------------------

static func is_real(w: GameWorld) -> bool:
	return w != null and int(w.event_counters.get("_real", 0)) == 1


static func is_real_fighter(f: Fighter) -> bool:
	return f != null and f.vida.has("real")


static func sync(w: GameWorld) -> void:
	activate(is_real(w), MirrorWorld.is_mirror(w))


## Os nomes de verdade estão nos dados do jogo agora (carreira do Mundo real aberta).
static func active() -> bool:
	return _active


## Troca os nomes das organizações inventadas pelos de verdade nos dados do jogo (ou desfaz).
static func activate(on: bool, mirror := false, building := false) -> void:
	var same := on == _active and mirror == MirrorWorld.active()
	MirrorWorld.activate(mirror, building)
	if same:
		return
	_by_name.clear()
	var m := DataDB.mma()
	if _orig.is_empty():
		_orig = {"continental": (m.get("continental", {}) as Dictionary).duplicate(true),
			"national_promos": (m.get("national_promos", {}) as Dictionary).duplicate(true),
			"promo_marks": (m.get("promo_marks", {}) as Dictionary).duplicate(true)}
	for k: String in _orig:
		m[k] = (_orig[k] as Dictionary).duplicate(true)
	_active = on
	# A história do UFC muda junto (History lê historia_real.json no mundo real).
	History._key_rev = ""
	if not on:
		return
	var orgs: Dictionary = doc().get("organizacoes", {})
	var cont: Dictionary = m["continental"]
	var co: Dictionary = orgs.get("continentais", {})
	for confed: String in co:
		var nm := _org_name(co[confed])
		if nm != "" and cont.has(confed):
			cont[confed] = MirrorBrands.name_of(nm) if mirror else nm
	var promos: Dictionary = m["national_promos"]
	var marks: Dictionary = m["promo_marks"]
	var na: Dictionary = orgs.get("nacionais", {})
	for nat: String in na:
		if not promos.has(nat):
			continue
		var lst: Array = promos[nat]
		var names: Array = na[nat]
		for i in mini(lst.size(), names.size()):
			var nm := String(names[i]).strip_edges()
			if nm == "":
				continue
			var row: Array = lst[i]
			var old := String(row[0])
			row[0] = MirrorBrands.name_of(nm) if mirror else nm
			# Sede, fundação e a próxima noite numerada de verdade (3.13.0, competicoes_reais.json).
			# A cidade só troca o nome sorteado; o sorteio da semana anda igual.
			var real: Dictionary = ((RealOrgs.doc().get("orgs", {}) as Dictionary).get(nm, {}) as Dictionary)
			if String(real.get("cidade", "")) != "":
				row[1] = String(real["cidade"])
			if int(real.get("desde", 0)) > 0:
				row[2] = int(real["desde"])
			if int(real.get("numero", 0)) > 0:
				row[3] = int(real["numero"])
			if marks.has(old):
				var mk: Dictionary = (marks[old] as Dictionary).duplicate()
				var words := String(row[0]).split(" ", false)
				mk["s"] = String(words[0]).to_upper()
				mk["sub"] = " ".join(words.slice(1)).to_upper() if words.size() > 1 else ""
				marks[row[0]] = mk


static func _org_name(v: Variant) -> String:
	if v is Dictionary:
		return String((v as Dictionary).get("nome", ""))
	return String(v)


## Mundo real: as promoções paradas que ficam só como história (nação -> nomes). Não montam
## noite nova; a ficha delas segue em competicoes_reais.json para o histórico e os saves antigos.
static func historic_promos() -> Dictionary:
	if not _active:
		return {}
	var history: Dictionary = doc().get("organizacoes", {}).get("historicas", {})
	if not MirrorWorld.active():
		return history
	var other := {}
	for country: String in history:
		other[country] = history[country].map(MirrorBrands.name_of)
	return other


## O nome de verdade de uma liga rival (Leagues: "vfl" é a PFL, "zen" é o ONE) no mundo real; ""
## fora dele.
static func league_name(o: String, short: bool) -> String:
	if not _active:
		return ""
	var v: Variant = ((doc().get("organizacoes", {}) as Dictionary).get("ligas", {}) as Dictionary).get(o, null)
	if v is Dictionary:
		var label := String((v as Dictionary).get("sigla" if short else "nome", ""))
		return MirrorBrands.name_of(label) if MirrorWorld.active() else label
	return ""


## A sigla do circuito continental no emblema (no mundo real, a da organização de verdade).
static func circuit_logo(confed: String, dflt: String) -> String:
	if not _active:
		return dflt
	var v: Variant = ((doc().get("organizacoes", {}) as Dictionary).get("continentais", {}) as Dictionary).get(confed, null)
	if v is Dictionary and String((v as Dictionary).get("sigla", "")) != "":
		if MirrorWorld.active():
			return MirrorBrands.short(String(RealOrgs.of_name(String(v.nome)).get("id", "")))
		return String(v["sigla"])
	return dflt


# --- Geração -----------------------------------------------------------------------------------

## Só para estreias com o arquivo do jogo. A classificação da mídia decide o peso de
## quem aparece nela (inclusive quando a ficha ainda indica a categoria anterior).
## Os empates conservam a ordem de publicação. O simulador precisa de uma fila única.
static func _opening_categories(cats: Dictionary, profiles: Dictionary, ranking: Dictionary) -> Dictionary:
	var indexed := {}
	var result := {}
	var outside := {}
	var pfl := {}
	for div: String in cats:
		result[div] = []
		outside[div] = []
		pfl[div] = []
		for row: Dictionary in cats[div]:
			if row.has("pfl"):
				pfl[div].append(AthleteBook.opening(row))
				continue
			var name := ("%s %s" % [row.nome, row.sobrenome]).strip_edges()
			var bio: Dictionary = profiles.get(RealPhotos.slug(row.nome, row.sobrenome), {})
			var entry := AthleteBook.opening(row)
			if bio.get("cartel", "") != "":
				entry.cartel = bio.cartel
			entry["_profile"] = bio
			indexed[name] = [div, entry]
	# Quando o mesmo atleta consta em dois rankings, a ficha determina a
	# categoria de contrato. O cinturão tem prioridade sobre essa escolha.
	var primary := {}
	var champions := {}
	for div: String in ranking:
		for pos: Dictionary in ranking[div]:
			var name := String(pos.ficha)
			if indexed.has(name):
				if int(pos.rank) == 0:
					champions[name] = div
				elif indexed[name][1]._profile.get("div", "") == div:
					primary[name] = div
	primary.merge(champions, true)
	for div: String in ranking:
		if not result.has(div):
			continue
		for pos: Dictionary in ranking[div]:
			var name := String(pos.ficha)
			if indexed.has(name) and primary.get(name, div) == div:
				result[div].append(indexed[name][1])
				indexed.erase(name)
	# Ordem do arquivo para o restante, sem perder a vaga de quem mudou de peso.
	for item: Array in indexed.values():
		var entry: Dictionary = item[1]
		var bio: Dictionary = entry._profile
		var div := String(bio.get("div", item[0]))
		if not result.has(div):
			div = item[0]
		if bio.get("status", "") == "ativo":
			result[div].append(entry)
		else:
			outside[div].append(entry)
	for div: String in result:
		result[div].append_array(outside[div])
		result[div].append_array(pfl[div])
	return result


## A ficha traz as últimas lutas da mais nova para a mais antiga. A sequência
## da amostra anterior não deve sobreviver a uma derrota, empate ou sem resultado.
static func _recent_form(f: Fighter, recent: Array) -> void:
	if recent.is_empty():
		return
	var last := String(recent[0].res)
	var run := 0
	for bout: Dictionary in recent:
		if bout.res != last or last not in ["V", "D"]:
			break
		run += 1 if last == "V" else -1
	f.streak = clampi(run, -int(f.record.l), int(f.record.w))
	if run > 0 and int(f.record.l) + int(f.record.d) + int(f.record.nc) == 0:
		f.streak = int(f.record.w)


## Uma luta do histórico de cinturão já conta no cartel publicado. Reserve cada
## resultado antes que History.build o recoloque, inclusive nas fichas atualizadas.
static func _legend_record(f: Fighter, old: Dictionary, counts: Dictionary, profile: Dictionary) -> void:
	if profile.get("cartel", "") == "":
		History._set_record(f, old, counts)
		return
	var rec := f.record
	var adjusted := {"rec": [rec.w, rec.l, rec.d, maxi(int(rec.nc), int(old.rec[3]))]}
	for side: String in ["w", "l"]:
		var extra := int(rec[side])
		var methods := []
		for method: String in ["ko_", "sub_", "dec_"]:
			var n := int(counts.get(method + side, 0))
			methods.append(n)
			extra -= n
		for i in 3:
			var key := String(["ko_", "sub_", "dec_"][i]) + side
			var add := clampi(int(rec[key]) - int(methods[i]), 0, maxi(0, extra))
			methods[i] += add
			extra -= add
		adjusted["k" + side] = methods
	History._set_record(f, adjusted, counts)


## Os contratos do UFC não podem consumir as vagas da PFL, do ONE nem as
## dos profissionais que alimentam os circuitos e o Contender Series.
const CIRCUIT_PROS := 24


static func _complete_pool(w: GameWorld, div: String, entries: Array, slots: Array) -> void:
	var active := 0
	var retired := 0
	for row: Dictionary in entries:
		match row.get("_profile", {}).get("status", ""):
			"ativo":
				active += 1
			"aposentado":
				retired += 1
	var pros := active + CIRCUIT_PROS
	for org: String in Leagues.KINDS:
		var league := Leagues.spec(w, org)
		if div in league.divs:
			pros += int(league.per_div)
	# As inscrições iniciais da PFL já ocupam parte das vagas de liga.
	# Preserve também as fichas aposentadas, fora da meta de reposição mensal.
	var size := maxi(slots.size(), maxi(entries.size(), pros + retired))
	var amateurs := maxi(4, int(int(DataDB.division(div).count) * 0.14))
	w.event_counters["_pool_" + div] = size - retired + amateurs
	for i in range(slots.size(), size):
		var f := FighterGenerator.make(w, div, w.rng.randf_range(46.0, 65.0), w.rng.randi_range(22, 31))
		if w.rng.randf() >= 0.08:
			var team := WorldGenerator.team_for(w, f, w.rng)
			if team != null:
				f.team_id = team.id
				f.contract = {"cut": 0.2, "fights": w.rng.randi_range(2, 6)}
		w.fighters[f.id] = f
		slots.append(f)


## Põe o elenco real no mundo recém-gerado (antes das famílias, dos rankings e dos campeões).
static func apply(w: GameWorld) -> void:
	var d := doc()
	if d.is_empty():
		return
	w.event_counters["_real"] = 1
	w.event_counters["_pfl8"] = 1
	activate(true, MirrorWorld.is_mirror(w), true)
	# Uma atleta do arquivo histórico pode estar de volta no elenco atual.
	# Só reunir a ficha aposentada se nome, país e nascimento coincidirem.
	var archived := {}
	var by_name := {}
	var HL := History.legends()
	for key: String in HL:
		var hd: Dictionary = HL[key]
		if bool(hd.get("ativo", false)):
			by_name[String(hd["n"]) + "|" + String(hd["s"])] = key
		else:
			archived[[hd.n, hd.s, hd.p, int(hd.nasc[0])]] = key
	var ids := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, "mundo real"])
	var gyms := _gyms(w, d.get("academias", {}))
	if not uses_import():
		gyms.merge(_gyms(w, _league_gyms(d, gyms), gyms, 62.0))
	var supplemental: Array = []
	var free := {}
	var cats: Dictionary = d.get("categorias", {})
	var official := not uses_import()
	if official:
		var profiles: Dictionary = DataDB._load(UFC_PROFILES).get("atletas", {})
		var ranking: Dictionary = DataDB._load(UFC_RANKINGS).get("categorias", {})
		cats = _opening_categories(cats, profiles, ranking)
		if not ranking.is_empty() and Promotions.expanded(w):
			# O painel oficial é a decisão inicial. A regra de inatividade volta na primeira virada.
			w.event_counters[Rankings.UFC_OPENING_WEEK] = w.week
	for div: String in cats:
		if DataDB.division(div).is_empty():
			continue
		var slots: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
			return f.division == div and f.is_pro() and not f.retired)
		var lst: Array = cats[div]
		if w.event_counters.has("_ufc_full"):
			_complete_pool(w, div, lst, slots)
		slots.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.rating > b.rating)
		var put: Array = []
		var inactive: Array = []
		for i in mini(lst.size(), slots.size()):
			if lst[i] is Dictionary:
				if lst[i].has("pfl"):
					supplemental.append([slots[i], lst[i], i])
					continue
				var nf := _put(w, slots[i], lst[i], gyms, rng, i)
				var profile: Dictionary = lst[i].get("_profile", {}) if official else {}
				if w.event_counters.has("_ufc_full") and profile.get("status") == "ativo":
					nf.vida["ufc_start"] = 1
				# A carreira inteira já deu a sequência de verdade, com as lutas de fora do UFC.
				if not RealBouts.full(RealBouts.key_of(nf)):
					_recent_form(nf, profile.get("ultimas", []))
				if profile.get("status") == "aposentado":
					nf.retired = true
					nf.retired_week = -1
					Vida.real_retirement(nf, lst[i])
					nf.contract = {}
					nf.team_id = -1
				elif profile.get("status") == "inativo":
					inactive.append(nf)
				else:
					put.append(nf)
				var lk := String(by_name.get(nf.first + "|" + nf.last, ""))
				if lk == "":
					lk = String(archived.get([nf.first, nf.last, nf.nation, int(lst[i].get("nascimento", 0))], ""))
				if lk != "" and not ids.has(lk):
					# O cartel da ficha da história, sem as lutas que a história põe na liga.
					ids[lk] = nf.id
					var le: Dictionary = lst[i]
					var ltr: Array = (HL[lk] as Dictionary).get("tracos", [])
					if not le.has("tracos") and ltr.size() >= 2:
						nf.traits = [String(ltr[0]), String(ltr[1])]
					_legend_record(nf, HL[lk], History._counts(lk), profile)
					# History.build repõe as lutas históricas antes do primeiro card.
					if profile.is_empty():
						nf.streak = clampi(nf.streak, -int(nf.record["l"]), int(nf.record["w"]))
		if w.event_counters.has("_ufc_full") and Promotions.has_division(w, div):
			FighterGenerator.Profile.regional(w, div, slots.slice(lst.size()))
		if not inactive.is_empty():
			# Complete a faixa elegível do presidente com profissionais livres antes de
			# quem já deixou o UFC. Os inativos ainda podem lutar em outros circuitos.
			var vacancies := maxi(0, Rankings.lgc_size(div) + 16 - put.size())
			put.append_array(slots.slice(lst.size(), lst.size() + vacancies))
			put.append_array(inactive)
		_order(w, div, put)
		# Quem sobrou gerado (fora da fila do UFC e da equipe do jogador) pode dar lugar ao elenco
		# regional, do melhor para o pior.
		free[div] = slots.slice(mini(lst.size(), slots.size())).filter(func(x: Fighter) -> bool:
			return not put.has(x) and not w.is_user_fighter(x))
	# Substitui vagas livres depois dos elencos originais, mantendo seus IDs e sorteios.
	var previous := w.rng.state
	var next_id := w.next_id
	var added := {}
	var spec := Leagues.spec(w, "vfl")
	for link: Array in supplemental:
		var old: Fighter = link[0]
		var pos := int(added.get(old.division, 0))
		var f := _put(w, old, link[1], gyms, rng, int(link[2]), pos)
		w.fighters.erase(f.id)
		f.id = old.id
		w.fighters[f.id] = f
		if f.division in spec.divs and pos < int(spec.per_div):
			Leagues.join(w, f, "vfl", Leagues.offer_pay(w, f, "vfl"), 4, "", false)
			f.league["seed"] = int(link[1].get("pfl_rank", pos))
			if official and bool(link[1].get("campeao", false)):
				f.league["c"] = 1
		added[f.division] = pos + 1
	w.next_id = next_id
	w.rng.state = previous
	if official:
		w.event_counters["_circuitos_reais"] = 1
		_regional(w, free, gyms, rng)
		_prospects(w, free, gyms, rng)
	RealRefino.release()
	RealBouts.release()
	# Quem ainda luta na história e não está no elenco entra gerado pela ficha, numa equipe inventada.
	w.lore = {"v": 0, "ids": ids}
	History.add_active(w)
	for key: String in (w.lore.get("ids", {}) as Dictionary):
		var lf := History.fighter_of(w, key)
		if lf != null and not ids.has(key):
			lf.vida["real"] = 1
			lf.team_id = _fictional_team(w, lf, gyms, rng)
			lf.contract = {"cut": 0.2, "fights": 4} if lf.team_id >= 0 else {}


## Elenco das ligas regionais (KSW, Oktagon, ACA, RIZIN) e do ONE (3.18): cada atleta entra no
## lugar de um gerado livre da mesma categoria, de preferência do mesmo país, e fica com o nível,
## o rating e o id dele. Acabadas as vagas, até REGIONAL_EXTRA por categoria entram como atletas
## a mais (a meta de reposição do circuito sobe junto). O arquivo vem do melhor para o pior, com
## os campeões na frente. Os do ONE assinam com a liga asiática, cada um numa vaga nova (3.26: não
## tiram ninguém dos circuitos), e o campeão de verdade fica com o cinturão (Leagues.ensure). Só com o elenco do jogo: um elenco importado não traz estes nomes.
## 3.48: sem teto prático. Antes eram 28 por categoria e quase 500 nomes do elenco regional
## ficavam fora da carreira (o editor mostrava o atleta, mas ele não existia no jogo).
const REGIONAL_EXTRA := 999

## A chave explícita separa homônimos de casas diferentes.
static func _league_key(e: Dictionary) -> String:
	return String(e.get("chave_ligas", String(e.get("nome", "")) + "|" + String(e.get("sobrenome", ""))))


static func _regional(w: GameWorld, free: Dictionary, gyms: Dictionary, rng: RandomNumberGenerator) -> void:
	var cats: Dictionary = DataDB._load(REGIONAL).get("categorias", {})
	var zen: Array = Leagues.spec(w, "zen")["divs"]
	for div: String in cats:
		if DataDB.division(div).is_empty():
			continue
		var pool: Array = free.get(div, [])
		var used := {}
		var one_pos := 0
		var extra := 0
		# Campeões, depois o ONE, depois as outras casas alternadas (3.37: cada casa com elenco leva a
		# sua parte das vagas, em vez de as listas grandes tomarem tudo). Quem tem a carreira na ESPN
		# (3.23) vem numa volta antes dos outros; dentro dela, a ordem do arquivo.
		var rows: Array = []
		var turn := {}
		var listed: Array = []
		for i in (cats[div] as Array).size():
			var r: Dictionary = cats[div][i]
			var has_c := RealBouts.has_league_item(_league_key(r))
			listed.append([0 if has_c else 1, i, r])
		listed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		for item: Array in listed:
			var r: Dictionary = item[2]
			var org := String(r.get("org", ""))
			var pri := 0 if bool(r.get("campeao", false)) or bool(r.get("interino", false)) else (1 if org == "one" else 2 + int(item[0]))
			var k := 0
			if pri >= 2:
				# 3.43: primeiro uma volta pelas casas com quem tem a carreira de verdade, depois
				# outra com o resto (com 40 casas, a vez de cada uma tirava as carreiras do mundo).
				var tk := org + "|" + str(pri)
				k = int(turn.get(tk, 0))
				turn[tk] = k + 1
			rows.append([pri, k, int(item[1]), r])
		rows.sort_custom(func(a: Array, b: Array) -> bool:
			return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
		for row: Array in rows:
			var e: Dictionary = row[3]
			var one := String(e.get("org", "")) == "one" and div in zen
			var pfl := String(e.get("org", "")) == "pfl" or bool(e.get("pfl_campeao", false))
			var old: Fighter = null
			# Quem é do ONE assina com a liga asiática: entra numa vaga nova, sem tirar ninguém
			# dos circuitos (com as vagas tomadas, uma categoria ficava com menos de dez por nível).
			if not one and not pfl:
				for cand: Fighter in pool:
					if not used.has(cand.id) and cand.nation == String(e.get("pais", "")):
						old = cand
						break
				if old == null:
					for cand: Fighter in pool:
						if not used.has(cand.id):
							old = cand
							break
			var lvl := -1.0
			if old == null:
				if not one and not pfl and extra >= REGIONAL_EXTRA:
					continue
				# Vaga nova, no nível de quem chega dos eventos nacionais (do ONE, no da liga). Só a
				# moldura que _put lê (sem gerar um lutador inteiro para jogar fora).
				lvl = clampf(78.0 - 1.6 * one_pos + rng.randf_range(-2.0, 2.0), 52.0, 80.0) if one else rng.randf_range(50.0, 64.0)
				old = Fighter.new()
				old.id = w.new_id()
				old.division = div
				old.nation = String(e.get("pais", ""))
				old.rating = 1000.0 + (lvl - 44.0) * 17.0 + rng.randfn(0.0, 25.0)
				old.popularity = clampf((lvl - 45.0) * 1.3 + rng.randf_range(0.0, 10.0), 1.0, 90.0)
				old.last_fight_week = w.week - rng.randi_range(2, 22)
				old.contract = {"cut": 0.2, "fights": rng.randi_range(2, 6)}
				if not one and not pfl:
					extra += 1
			if not one:
				# A vaga sorteada não define o nível de um veterano ou campeão.
				# A estimativa é esportiva, a ficha importada continua soberana.
				var record := String(e.get("cartel", "")).split("-")
				if record.size() >= 2:
					var wins := maxi(0, int(record[0]))
					var losses := maxi(0, int(record[1]))
					var share := (wins + 3.0) / (wins + losses + 6.0)
					var base := 52.0 + 22.0 * (share - 0.5) + minf(8.0, wins * 0.48)
					if bool(e.get("campeao", false)):
						base += 7.0
					elif bool(e.get("interino", false)):
						base += 5.0
					elif bool(e.get("promessa", false)):
						base += 2.0
					if pfl:
						base += 8.0
					lvl = clampf(base + (absi(hash([e.nome, e.sobrenome, div])) % 501) * 0.01 - 2.5, 47.0, 78.0)
					old.rating = 1000.0 + (lvl - 44.0) * 17.0
			used[old.id] = true
			var f := _put(w, old, e, gyms, rng, 99, one_pos if one else -1, lvl)
			w.fighters.erase(f.id)
			f.id = old.id
			w.fighters[f.id] = f
			f.vida["liga_real"] = String(e.get("org", ""))
			if bool(e.get("campeao", false)):
				f.vida["liga_real_c"] = 1
				if not one and not pfl:
					var key := RealOrgs.belt_key(String(e.org), div)
					if not w.cont_belts.has(key):
						w.cont_belts[key] = f.id
			elif bool(e.get("interino", false)):
				# Cinturão interino (ou linear vago com interino): Houses.ensure abre o reinado.
				f.vida["liga_real_i"] = 1
			if bool(e.get("promessa", false)):
				# Prospecto da casa que a imprensa aponta para o UFC: entra no radar da contratação.
				f.vida["promessa"] = 1
			if e.get("contender") is Array:
				# Passou pelo Contender Series e saiu sem contrato: os casamenteiros ainda lembram.
				ContenderSeries.ja_passou(f, int(e.contender[0]), String(e.contender[1]))
			if one:
				Leagues.join(w, f, "zen", Leagues.offer_pay(w, f, "zen"), 4, "", false)
				if bool(e.get("campeao", false)):
					f.league["c"] = 1
				one_pos += 1
			elif pfl:
				Leagues.join(w, f, "vfl", Leagues.offer_pay(w, f, "vfl"), 4, "", false)
				if e.has("circuito"):
					f.league["circuito"] = String(e.circuito)
				if e.has("pfl_rank"):
					f.league["seed"] = int(e.pfl_rank)
				if bool(e.get("pfl_campeao", false)):
					f.league["c"] = 1
					f.league["seed"] = -1
		if extra > 0 and w.event_counters.has("_pool_" + div):
			w.event_counters["_pool_" + div] = int(w.event_counters["_pool_" + div]) + extra


## Promessas ainda fora do elenco principal. Entram no lugar de um gerado livre da categoria
## (de preferência do mesmo país) e não criam vaga nova, para não inflar a população.
static func _prospects(w: GameWorld, free: Dictionary, gyms: Dictionary, rng: RandomNumberGenerator) -> void:
	var cats: Dictionary = DataDB._load(PROSPECTS).get("categorias", {})
	var have := {}
	for f: Fighter in w.fighters.values():
		if is_real_fighter(f):
			have[f.first + "|" + f.last] = true
			have[RealPhotos.slug(f.first, f.last)] = true
	for div: String in cats:
		if DataDB.division(div).is_empty():
			continue
		var pool: Array = []
		for cand: Fighter in w.fighters.values():
			if cand.division != div or cand.retired:
				continue
			if is_real_fighter(cand) or w.is_user_fighter(cand):
				continue
			pool.append(cand)
		var extra := 0
		for e: Dictionary in cats[div]:
			var key := String(e.get("nome", "")) + "|" + String(e.get("sobrenome", ""))
			var slug := RealPhotos.slug(String(e.get("nome", "")), String(e.get("sobrenome", "")))
			if have.has(key) or (slug != "" and have.has(slug)):
				continue
			var old: Fighter = null
			var lvl := -1.0
			for cand: Fighter in pool:
				if cand.nation == String(e.get("pais", "")):
					old = cand
					break
			if old == null and not pool.is_empty():
				old = pool[0]
			if old != null:
				pool.erase(old)
			else:
				lvl = rng.randf_range(52.0, 64.0)
				old = Fighter.new()
				old.id = w.new_id()
				old.division = div
				old.nation = String(e.get("pais", "USA"))
				old.rating = 1000.0 + (lvl - 44.0) * 17.0
				old.popularity = clampf((lvl - 45.0) * 1.3, 1.0, 40.0)
				old.last_fight_week = w.week - 8
				old.contract = {"cut": 0.2, "fights": 3}
				extra += 1
			var f := _put(w, old, e, gyms, rng, 40, -1, lvl)
			w.fighters.erase(f.id)
			f.id = old.id
			w.fighters[f.id] = f
			f.vida["promessa"] = 1
			have[key] = true
			if slug != "":
				have[slug] = true
		if extra > 0 and w.event_counters.has("_pool_" + div):
			w.event_counters["_pool_" + div] = int(w.event_counters["_pool_" + div]) + extra


## As academias de verdade: cada uma toma o nome de uma equipe inventada do mesmo país (as de
## mais nome primeiro) ou entra como equipe nova.
static func _gyms(w: GameWorld, src: Dictionary, prior: Dictionary = {}, floor_rep: float = 78.0) -> Dictionary:
	var out := {}
	var used := {}
	for nm: String in prior:
		used[(prior[nm] as Team).id] = true
	var ci := prior.size()
	for nm: String in src:
		var g: Dictionary = src[nm] if src[nm] is Dictionary else {}
		var nat := String(g.get("pais", "USA"))
		if DataDB.nation(nat).is_empty():
			nat = "USA"
		# Fica sempre ao menos uma equipe inventada no país, para quem não tem academia no arquivo.
		var t: Team = null
		var free: Array = WorldGenerator.teams_of(w, nat).filter(func(c: Team) -> bool: return not used.has(c.id))
		if free.size() > 1:
			t = free[0]
		if t == null:
			t = Team.new()
			t.id = w.new_id()
			t.nation = nat
			var cc: Array = WorldGenerator.TEAM_COLORS[ci % WorldGenerator.TEAM_COLORS.size()]
			ci += 1
			t.color1 = Color(String(cc[0]))
			t.color2 = Color(String(cc[1]))
			w.teams[t.id] = t
		used[t.id] = true
		t.name = nm
		t.short = WorldGenerator.short_of(nm)
		if String(g.get("cidade", "")) != "":
			t.city = String(g["cidade"])
		var cr := IdentityGen.crest_of(t)
		t.crest_shape = int(cr[0])
		t.crest_pattern = int(cr[1])
		t.logo_style = absi(hash(t.name + "logo")) % GymLogo.STYLES.size()
		t.reputation = clampf(maxf(t.reputation, floor_rep + float(absi(hash(nm)) % 14)), 0.0, 92.0)
		t.balance = maxf(t.balance, t.reputation * 20000.0)
		out[nm] = t
	return out


## O lutador real no lugar do gerado: mesmo nível, rating e fama do lugar; o resto do arquivo.
static func _put(w: GameWorld, old: Fighter, e: Dictionary, gyms: Dictionary, rng: RandomNumberGenerator, rank: int, pfl_rank: int = -1, lvl: float = -1.0) -> Fighter:
	var div := old.division
	var dd := DataDB.division(div)
	# Das outras ligas (PFL do elenco, ONE, regionais): a ficha da ESPN completa o que a linha não diz.
	var lkey := _league_key(e)
	var lg: Dictionary = RealBouts.league_item(lkey) if not e.has("ufcstats") else {}
	if not lg.is_empty():
		e = _with_league(e, lg, gyms)
	# 3.67: a ficha refinada (nível, atributos, artes e traços pela carreira inteira dele).
	var fine := RealRefino.row(e)
	if not fine.is_empty():
		e = RealRefino.fill(e, fine, gyms)
	var level := lvl if lvl >= 0.0 else float(old.level())
	if not fine.is_empty():
		level = float(fine["n"])
	elif pfl_rank >= 0:
		level = maxf(level, 78.0 - 1.6 * pfl_rank)
	var by := int(e.get("nascimento", 0))
	var age := clampi(w.year() - by, 18, 46) if by > 1900 else 0
	var nat := String(e.get("pais", old.nation))
	if DataDB.nation(nat).is_empty():
		nat = old.nation
	var f := FighterGenerator.make(w, div, level, age, false, nat)
	f.first = String(e.get("nome", ""))
	f.last = String(e.get("sobrenome", ""))
	f.family_first = false
	f.nickname = String(e.get("apelido", ""))
	f.vida["real"] = 1
	# Não herdar da vaga a arte secundária, o físico, o aniversário ou os talentos.
	var local := RandomNumberGenerator.new()
	local.seed = hash(["fundamentos", f.first, f.last, div])
	var st := String(e.get("estilo", ""))
	if Styles.bases().has(st):
		f.base = st
	if by > 1900:
		f.birth_year = clampi(by, w.year() - 46, w.year() - 18)
		f.birth_month = clampi(int(e.get("mes", f.birth_month)), 1, 12)
	if String(e.get("cidade", "")) != "":
		f.city = String(e["cidade"])
	# Arquivos antigos podem ter sido copiados fora da tela de importação.
	# Não deixar unidade inválida chegar à simulação nem alterar o JSON original.
	if _measure_error(e, div) != "":
		e = e.duplicate()
		for key: String in ["altura", "envergadura", "peso_ficha", "peso_habitual"]:
			if not e.has(key):
				continue
			var check := {key: e[key]}
			if key == "envergadura" and e.has("altura"):
				check["altura"] = e.altura
			if _measure_error(check, div) != "":
				e.erase(key)
	GenReal.body(f, local, div, int(e.get("altura", 0)))
	if e.has("envergadura"):
		f.reach_cm = int(e.envergadura)
		if not e.has("altura"):
			f.height_cm = clampi(f.height_cm, maxi(145, f.reach_cm - 25), mini(215, f.reach_cm + 15))
	if e.has("peso_ficha"):
		f.vida["peso_ficha"] = float(e.peso_ficha)
	if e.has("peso_habitual"):
		f.natural_kg = float(e.peso_habitual)
	f.southpaw = bool(e.get("canhoto", f.southpaw))
	if bool(e.get("alterna", false)):
		f.vida["alterna"] = true
	if e.has("ufcstats"):
		f.vida["ufcstats"] = String(e.ufcstats)
	if e.has("chave_ligas"):
		f.vida["chave_ligas"] = lkey
	if not lg.is_empty():
		f.vida["ligas"] = lkey
	# Bits independentes para medidas fornecidas, inclusive as do editor.
	f.vida["medidas"] = (1 if e.has("altura") else 0) | (2 if e.has("envergadura") else 0) | (4 if e.has("peso_habitual") else 0)
	var sample := UfcSample.of(f)
	# Sem indicação de escola, usa a evidência de golpes e finalizações.
	# Na falta de amostra a ficha fica generalista, sem herdar a arte da vaga.
	if not e.has("estilo"):
		f.base = _league_style(lg.get("lutas", []))
	# "mma" genérico vira a escola que a amostra de lutas mostra, antes de montar os números.
	if fine.is_empty():
		_sharpen_base(f, e, sample)
	# Uma segunda arte escrita no elenco prevalece inclusive quando vazia.
	# Amostra fraca deixa só a base em vez de atribuir uma escola por sorteio.
	f.base2 = String(e.estilo2) if e.has("estilo2") else UfcSample.complement(f.base, sample)
	if f.base2 == f.base or not Styles.bases().has(f.base2):
		f.base2 = ""
	FighterGenerator._make_attrs(f, local, level, f.age(w.year(), w.month()), dd)
	if not fine.is_empty():
		RealRefino.attributes(f, e, fine)
	_profile(f, e, level)
	if fine.is_empty():
		UfcSample.calibrate(f, sample)
	else:
		# Os pontos fortes escritos no elenco já estão na conta da ficha.
		RealRefino.attributes(f, e, fine)
	RealRep.apply(f, e, fine.is_empty())
	if e.get("atributos") is Dictionary:
		for key: String in Fighter.ATTRS:
			var value: Variant = e.atributos.get(key)
			if value is int or value is float:
				f.attrs[key] = clampf(float(value), 1.0, 100.0)
	if not fine.is_empty():
		f.potential = float(fine["p"])
	f.potential = maxf(f.potential, float(f.level()))
	_record(f, e, sample)
	var observed := RealBouts.raw(f)
	if not observed.is_empty():
		RealBouts.fit_record(f)
	# Cartel, escola e jeito têm de contar a mesma história. O que está escrito no arquivo fica.
	Evidence.opening(f, e, lg, observed, fine.is_empty())
	if fine.is_empty():
		if not lg.is_empty():
			_temper(f, String(e.get("_traco", "")), e.has("tracos"))
		_tune_form(f, e, observed)
		_align(f, e)
	f.potential = maxf(f.potential, float(f.level()))
	f.wear = f.fights() * 0.03 + float(f.record.ko_l) * 0.12
	# O arquivo traz a ficha descritiva e os controles opcionais do editor.
	# O que a pessoa ajustou tem prioridade sobre os padrões do perfil.
	# 3.64: corpo, cabelo, barba e tatuagens conferidos na foto. O que o editor mudou vem por cima.
	RealPhotos.wear_seen(f)
	RosterLook.apply(e, f)
	# Cinturões do UFC só os da história real (History), nunca os do gerado.
	f.titles_won = 0
	f.title_defenses = 0
	f.rating = old.rating
	if not fine.is_empty() and not e.has("_profile"):
		# Fora do UFC a vaga não diz quem ele é. No UFC a fila do ranking oficial acerta (_order).
		f.rating = 1000.0 + (level - 44.0) * 17.0 + local.randfn(0.0, 12.0)
	f.popularity = clampf(maxf(old.popularity, f.popularity) + maxf(0.0, 12.0 - rank) * 1.5, 1.0, 100.0)
	f.last_fight_week = old.last_fight_week
	# Quem segue no UFC chega com a última luta na data de verdade (RealBouts).
	var status := String((e.get("_profile", {}) as Dictionary).get("status", "ativo")) if e.get("_profile") is Dictionary else "ativo"
	if not e.has("pfl") and not e.has("org") and status == "ativo":
		RealBouts.settle(f)
	elif not lg.is_empty() and RealBouts.complete(f):
		# Das outras ligas: a última luta é a de verdade, mas ninguém do elenco atual chega parado
		# há mais de um ano.
		f.last_fight_week = maxi(RealBouts.last_week(f), -52)
	var gym := String(e.get("academia", ""))
	if gyms.has(gym):
		f.team_id = (gyms[gym] as Team).id
	else:
		# Sem academia no arquivo: uma inventada (nunca uma academia real que não é a dele).
		f.team_id = _fictional_team(w, f, gyms, rng)
	f.contract = old.contract.duplicate() if not old.contract.is_empty() else ({"cut": 0.2, "fights": 4} if f.team_id >= 0 else {})
	w.fighters.erase(old.id)
	w.fighters[f.id] = f
	return f


## As equipes da ESPN de quem é das outras ligas que ainda não são academias do jogo e reúnem ao
## menos dois atletas do elenco (o país é o da maioria). Quem treina sozinho numa equipe pequena
## fica numa inventada do país.
static func _league_gyms(d: Dictionary, gyms: Dictionary) -> Dictionary:
	var rows: Array = []
	for div: String in (d.get("categorias", {}) as Dictionary):
		for e: Variant in d["categorias"][div]:
			if e is Dictionary and (e as Dictionary).has("pfl"):
				rows.append(e)
	var reg: Dictionary = DataDB._load(REGIONAL).get("categorias", {})
	for div: String in reg:
		rows.append_array(reg[div])
	var count := {}
	var nations := {}
	for e: Dictionary in rows:
		var it := RealBouts.league_item(_league_key(e))
		var nm := String(it.get("equipe", "")).split(" / ")[0].strip_edges()
		if nm == "" or nm.length() > 34 or _gym_named(gyms, nm) != "":
			continue
		count[nm] = int(count.get(nm, 0)) + 1
		var nc: Dictionary = nations.get(nm, {})
		var nat := String(e.get("pais", "USA"))
		nc[nat] = int(nc.get(nat, 0)) + 1
		nations[nm] = nc
	var out := {}
	for nm: String in count:
		if int(count[nm]) < 2:
			continue
		var best := ""
		for nat: String in (nations[nm] as Dictionary):
			if best == "" or int(nations[nm][nat]) > int(nations[nm][best]):
				best = nat
		out[nm] = {"pais": best}
	return out


## A linha do elenco com o que a ficha da ESPN acrescenta: nascimento, altura, envergadura e
## apelido quando a linha não tem; a equipe quando é uma das academias de verdade do jogo; os pontos
## fortes, o repertório e o traço que o cartel mostra. A linha escrita sempre prevalece.
static func _with_league(e: Dictionary, lg: Dictionary, gyms: Dictionary) -> Dictionary:
	var out := e.duplicate()
	var nasc := String(lg.get("nasc", "")).split("-")
	if not out.has("nascimento") and nasc.size() == 3 and nasc[0].is_valid_int():
		out["nascimento"] = int(nasc[0])
		out["mes"] = int(nasc[1])
	for k: String in ["altura", "envergadura", "apelido", "perfil"]:
		if not out.has(k) and lg.has(k):
			out[k] = lg[k]
	if String(out.get("apelido", "")) == "":
		out.erase("apelido")
		if lg.has("apelido"):
			out["apelido"] = lg["apelido"]
	if not out.has("academia") and lg.has("equipe"):
		var gym := _gym_named(gyms, String(lg["equipe"]).split(" / ")[0].strip_edges())
		if gym != "":
			out["academia"] = gym
	if lg.get("rep") is Dictionary:
		out["_rep"] = lg["rep"]
	if lg.has("traco"):
		out["_traco"] = lg["traco"]
	return out


## A academia de verdade do jogo com esse nome (sem diferença de caixa, acento, "Team"/"MMA").
static func _gym_named(gyms: Dictionary, name: String) -> String:
	var want := _gym_key(name)
	if want == "":
		return ""
	for g: String in gyms:
		if _gym_key(g) == want:
			return g
	return ""


## Numa carreira grande a normalização das mesmas equipes era repetida
## para cada atleta. Aqui o cache só guarda textos, sem referências ao save.
static var _gym_keys := {}


static func _gym_key(name: String) -> String:
	if _gym_keys.has(name):
		return _gym_keys[name]
	var words: Array = []
	for t: String in RealPhotos.slug(name, "").split("-", false):
		if not t in ["team", "mma", "the", "academy", "gym", "fight", "club", "fc"]:
			words.append(t)
	var key := "".join(words)
	if _gym_keys.size() >= 2048:
		_gym_keys.clear()
	_gym_keys[name] = key
	return key


## Base aproximada pelo modo de terminar as lutas. TKO genérico não prova
## boxe, assim como vencer por decisão não identifica wrestling.
static func _league_style(fights: Array) -> String:
	var wins := 0
	var subs := 0
	var kick := 0
	var hands := 0
	var ground := 0
	for row: Array in fights:
		if row[1] != "V":
			continue
		wins += 1
		var detail := String(row[4]).to_lower()
		if row[3] == "FIN":
			subs += 1
		elif row[3] in ["KO", "TKO"]:
			if detail.contains("no chão"):
				ground += 1
			elif detail.contains("chute") or detail.contains("joelhada"):
				kick += 1
			elif detail.contains("soco") or detail.contains("direto") or detail.contains("cruzado"):
				hands += 1
	if subs >= 3 and subs * 2 >= wins:
		return "bjj"
	if ground >= 3 and ground * 3 >= wins:
		return "wrestling"
	if kick >= 2 and kick > hands:
		return "kickboxing"
	if hands >= 3 and hands * 3 >= wins:
		return "boxe"
	return "mma"


## Amostra recente da carreira anterior ao save. Acumula sinais por técnica,
## com peso decrescente e teto baixo. Uma atuação isolada não define o atleta.
static func _tune_form(f: Fighter, e: Dictionary, fights: Array) -> void:
	if fights.size() < 4:
		return
	var locked: Dictionary = e.get("atributos", {}) if e.get("atributos") is Dictionary else {}
	var signals := {}
	var observed := 0
	for i in range(fights.size() - 1, -1, -1):
		var fight: Array = fights[i]
		if fight[1] not in ["V", "D"]:
			continue
		var weight := 1.0 - observed * 0.065
		observed += 1
		var detail := String(fight[4]).to_lower()
		var evidence: Array = []
		if fight[1] == "V":
			if int(fight[5]) >= 4:
				evidence.append_array(["cardio", "qi"])
			if fight[3] == "FIN":
				evidence.append("por_baixo" if detail.contains("triângulo") or detail.contains("chave de braço") else "por_cima")
			elif fight[3] in ["KO", "TKO"]:
				if detail.contains("no chão"):
					evidence.append("por_cima")
				elif detail.contains("joelhada") or detail.contains("cotovelada"):
					evidence.append("clinch")
				elif detail.contains("chute"):
					evidence.append("chutes")
				elif detail.contains("soco") or detail.contains("cruzado"):
					evidence.append("maos")
		elif fight[3] == "FIN":
			evidence.append("def_finalizacao")
		elif fight[3] in ["KO", "TKO"] and detail.contains("nocaute") and not detail.contains("no chão"):
			evidence.append("defesa")
		for key: String in evidence:
			signals[key] = float(signals.get(key, 0.0)) + weight * (1.0 if fight[1] == "V" else -1.0)
		if observed == 10:
			break
	for key: String in signals:
		var value := float(signals[key])
		if absf(value) >= 1.25:
			_bump(f, key, clampf(value * 1.25, -4.0, 5.0), locked)


## "Formado no MMA" sem escola escrita: a amostra longa escolhe wrestling, jiu-jítsu, kickboxing
## ou boxe. A segunda arte do arquivo nunca é sobrescrita, e a base nova não pode ser igual a ela.
static func _sharpen_base(f: Fighter, e: Dictionary, sample: Dictionary) -> void:
	if String(e.get("estilo", "mma")) != "mma" or sample.is_empty():
		return
	if int(sample.get("n", 0)) < 4 or float(sample.get("s", 0.0)) < 2700.0:
		return
	var units := float(sample.s) / 900.0
	var attempts := maxf(1.0, float(sample.get("sig_att", 0)))
	var leg_share := float(sample.get("leg_att", 0)) / attempts
	var td_per := float(sample.get("td", 0)) / units
	var sub_per := float(sample.get("sub", 0)) / units
	var next := ""
	if td_per >= 2.4 and float(sample.get("td_att", 0)) >= 14.0:
		next = "wrestling"
	elif sub_per >= 1.0 and float(sample.get("sub", 0)) >= 5.0:
		next = "bjj"
	elif leg_share >= 0.2 and float(sample.get("leg_att", 0)) >= 50.0:
		next = "kickboxing"
	elif leg_share <= 0.07 and attempts >= 280.0:
		next = "boxe"
	var written2 := String(e.get("estilo2", ""))
	if next != "" and next != f.base and next != written2 and Styles.bases().has(next):
		f.base = next


## Alinhar a escola depois de considerar as evidências. A estimativa de
## métodos das lutas ausentes nunca volta aos atributos como se fosse observada.
static func _align(f: Fighter, e: Dictionary) -> void:
	var locked: Dictionary = e.get("atributos", {}) if e.get("atributos") is Dictionary else {}
	var fam := Styles.family(f.base)
	if fam == "agarrada":
		var primary := "finalizacao" if f.base in ["bjj", "nogi", "luta_livre", "judo", "sambo", "combat_sambo"] else "queda"
		_lift_pair(f, primary, "queda" if primary == "finalizacao" else "finalizacao", "maos", "chutes", locked)
	elif fam == "trocacao":
		var primary := "chutes" if f.base in ["kickboxing", "muay_thai", "dutch_kb", "karate", "taekwondo", "kyokushin", "sanda"] else "maos"
		_lift_pair(f, primary, "maos" if primary == "chutes" else "chutes", "queda", "finalizacao", locked)
	_align_persona(f, e)


static func _bump(f: Fighter, key: String, delta: float, locked: Dictionary) -> void:
	if locked.has(key):
		return
	f.attrs[key] = clampf(f.a(key) + delta, 15.0, 98.0)


## A soma da arma da escola fica à frente da soma do outro lado. O que o arquivo travou não sobe.
static func _lift_pair(f: Fighter, primary: String, secondary: String, other_a: String, other_b: String, locked: Dictionary) -> void:
	var gap := (f.a(other_a) + f.a(other_b)) - (f.a(primary) + f.a(secondary) + 6.0)
	if gap <= 0.0:
		return
	if locked.has(primary) and locked.has(secondary):
		return
	var first := primary if not locked.has(primary) else secondary
	var second := secondary if first == primary else primary
	var give := minf(gap, 98.0 - f.a(first))
	_bump(f, first, give, locked)
	gap -= give
	if gap > 0.01 and not locked.has(second):
		_bump(f, second, minf(gap, 98.0 - f.a(second)), locked)


static func _align_persona(f: Fighter, e: Dictionary) -> void:
	var written: Array = e.get("tracos", []) if e.get("tracos") is Array else []
	if written.size() >= 2:
		return
	var hint := String(e.get("_traco", ""))
	if hint != "" and f.traits.has(hint):
		return
	var pair := _persona_pair(f)
	f.traits = pair
	if Persona.TRAITS.has(pair[0]):
		var ex: Array = (Persona.TRAITS[pair[0]] as Dictionary)["ex"]
		f.look["ex"] = int(ex[0])


static func _persona_pair(f: Fighter) -> Array:
	var wins := maxi(1, int(f.record.get("w", 0)))
	var ko := float(f.record.get("ko_w", 0)) / float(wins)
	var sub := float(f.record.get("sub_w", 0)) / float(wins)
	var dec := float(f.record.get("dec_w", 0)) / float(wins)
	var fam := Styles.family(f.base)
	var primary := "disciplinado"
	if wins >= 4 and ko >= 0.5 and fam == "trocacao":
		primary = "matador"
	elif wins >= 4 and sub >= 0.4:
		primary = "estrategista"
	elif int(f.record.get("w", 0)) + int(f.record.get("l", 0)) >= 10 and dec >= 0.6:
		primary = "disciplinado" if fam == "trocacao" else "cauteloso"
	elif fam == "agarrada":
		primary = "estrategista"
	elif fam == "trocacao":
		primary = "guerreiro"
	elif f.streak >= 5:
		primary = "frio"
	var second := "leal"
	if primary == "matador":
		second = "guerreiro"
	elif primary == "estrategista":
		second = "frio" if f.streak >= 4 else "disciplinado"
	elif primary == "cauteloso":
		second = "humilde"
	elif primary == "guerreiro":
		second = "leal"
	elif primary == "frio":
		second = "estrategista"
	elif primary == "disciplinado":
		second = "humilde"
	if second == primary or Persona._clashes(second, [primary]):
		second = "leal" if primary != "leal" else "humilde"
	return [primary, second]


## O traço que a carreira mostra (frio em noite de cinturão, matador, showman...) entra no lugar
## de um dos dois sorteados, sem formar par que não combina. Traços escritos no elenco prevalecem.
static func _temper(f: Fighter, hint: String, written: bool) -> void:
	if written or hint == "" or not Persona.TRAITS.has(hint) or f.traits.has(hint):
		return
	var keep := ""
	for t: Variant in f.traits:
		if not Persona._clashes(String(t), [hint]):
			keep = String(t)
			break
	if keep == "":
		for t: String in ["disciplinado", "humilde", "leal", "estrategista", "guerreiro"]:
			if t != hint and not Persona._clashes(t, [hint]):
				keep = t
				break
	f.traits = [hint, keep]
	f.look["ex"] = int(((Persona.TRAITS[hint] as Dictionary)["ex"] as Array)[0])


static func _fictional_team(w: GameWorld, f: Fighter, gyms: Dictionary, rng: RandomNumberGenerator) -> int:
	var real := {}
	for t: Team in gyms.values():
		real[t.id] = true
	var home: Array = WorldGenerator.teams_of(w, f.nation).filter(func(t: Team) -> bool: return not real.has(t.id))
	if not home.is_empty():
		return (home[mini(home.size() - 1, rng.randi_range(0, 1))] as Team).id
	for _i in 6:
		var t := WorldGenerator.team_for(w, f, rng)
		if t != null and not real.has(t.id):
			return t.id
	return -1


## A fila de abertura: o rating de cada um fica acima do seguinte, levando em conta
## a sequência. O último da fila fica acima de todo gerado que ainda não entrou nela.
static func _order(w: GameWorld, div: String, put: Array) -> void:
	if put.is_empty():
		return
	var floor_sc := -INF
	for f: Fighter in w.fighters.values():
		if f.division == div and f.is_pro() and not f.retired and not is_real_fighter(f) and not put.has(f):
			floor_sc = maxf(floor_sc, Rankings.score(w, f))
	var prev := INF
	var scores: Array = []
	for f: Fighter in put:
		var sc := minf(Rankings.score(w, f), prev - 6.0)
		scores.append(sc)
		prev = sc
	var lift := maxf(0.0, floor_sc + 6.0 - float(scores[scores.size() - 1]))
	for i in put.size():
		var f: Fighter = put[i]
		f.rating += float(scores[i]) + lift - Rankings.score(w, f)


# --- Perfil de verdade (1.78): rosto, corpo, jeito de lutar, personalidade e história -------

const EYES := {"castanho-escuro": 0, "castanho": 1, "mel": 2, "verde": 3, "azul": 4, "cinza": 5, "preto": 6, "azul-claro": 9}
static var _by_name: Dictionary = {}
static var _by_stats: Dictionary = {}


## Aplica o que o arquivo diz da pessoa: etnia e cultura (rosto, cabelo e barba da terra dela),
## pontos fortes e fracos ("perfil": "queda+ por_cima+ por_baixo-"), físico, cabelo, barba, pele,
## olhos, tatuagens, marcas e os dois traços de personalidade. Sorteio próprio pelo nome: o mesmo
## lutador sai igual em toda carreira.
static func _profile(f: Fighter, e: Dictionary, level: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(["mundo real", f.first, f.last])
	if e.has("etnia"):
		f.eth = NameGenerator.ethnicity_index(String(e["etnia"]))
	else:
		# 3.64: país com gente de várias origens (Doumbé é francês e saía europeu).
		var origin := RealPhotos.seen_origin(f)
		if origin >= 0:
			f.eth = origin
	# Pontos fortes e fracos.
	var perfil := String(e.get("perfil", ""))
	if perfil != "":
		for tok: String in perfil.split(" ", false):
			var up := tok.ends_with("+")
			var down := tok.ends_with("-")
			var k := tok.trim_suffix("+").trim_suffix("-").trim_suffix("+")
			if not f.attrs.has(k):
				continue
			var strong := tok.ends_with("++")
			if up:
				f.attrs[k] = clampf(maxf(float(f.attrs[k]), level + (18.0 if strong else 10.0) + r.randf_range(-2.0, 2.0)), 20.0, 98.0)
			elif down:
				f.attrs[k] = clampf(minf(float(f.attrs[k]), level - 14.0 + r.randf_range(-3.0, 3.0)), 15.0, 98.0)
		f.potential = maxf(f.potential, float(f.level()))
	# Rosto e corpo da terra dela, já com o físico dos atributos.
	var cu := String(e.get("cultura", f.look.get("cu", "en")))
	for k: String in ["hs", "bd", "er", "ns", "sc", "ms", "bf", "tr", "tt", "hc", "sk", "ey", "fs", "es", "mt", "bw", "cn", "fx", "gr"]:
		f.look.erase(k)
	f.look["cu"] = cu
	FighterGenerator._grooming(f, r, cu)
	FighterGenerator._marks(f, r)
	FighterGenerator.physique(f, r, cu)
	var v: Dictionary = e.get("visual", {}) if e.get("visual") is Dictionary else {}
	if v.has("cabelo"):
		var hi := FaceGen.HAIR_STYLES.find(String(v["cabelo"]))
		if hi >= 0:
			f.look["hs"] = hi
	if v.has("cor_cabelo"):
		var ci := FaceGen.HAIR_COLOR_NAMES.find(String(v["cor_cabelo"]))
		if ci >= 0:
			f.look["hc"] = ci
	if v.has("barba"):
		var bi := FaceGen.BEARDS.find(String(v["barba"]))
		if bi >= 0:
			f.look["bd"] = bi
	if v.has("pele"):
		f.look["sk"] = clampf(float(v["pele"]), FaceGen.SKIN_MIN, FaceGen.SKIN_MAX)
	if v.has("grisalho"):
		f.look["gr"] = clampf(float(v["grisalho"]), 0.0, 0.9)
	if v.has("olhos") and EYES.has(String(v["olhos"])):
		f.look["ey"] = int(EYES[String(v["olhos"])])
	if v.has("tatuagens"):
		var tt := clampi(int(v["tatuagens"]), 0, 3)
		if tt > 0:
			f.look["tt"] = tt
		else:
			f.look.erase("tt")
	for pair: Array in [["musculo", "ms"], ["gordura", "bf"], ["trapezio", "tr"]]:
		if v.has(pair[0]):
			f.look[pair[1]] = snappedf(clampf(float(v[pair[0]]), 0.0, 1.0), 0.01)
	if v.has("orelha"):
		if bool(v["orelha"]):
			f.look["er"] = 6
		else:
			f.look.erase("er")
	if v.has("nariz"):
		if bool(v["nariz"]):
			f.look["ns"] = 23
		else:
			f.look.erase("ns")
	# Os traços do rosto, pelos nomes do FaceGen, e o ajuste fino ({traço: fator}).
	var ro: Dictionary = e.get("rosto", {}) if e.get("rosto") is Dictionary else {}
	for spec: Array in [["formato", "fs", FaceGen.FACE_SHAPES], ["olhos", "es", FaceGen.EYE_SHAPES], ["nariz", "ns", FaceGen.NOSE_TYPES],
			["boca", "mt", FaceGen.MOUTH_TYPES], ["sobrancelha", "bw", FaceGen.BROW_TYPES], ["queixo", "cn", FaceGen.CHIN_TYPES]]:
		if ro.has(spec[0]):
			var ix := (spec[2] as Array).find(String(ro[spec[0]]))
			if ix >= 0:
				f.look[spec[1]] = ix
	if ro.get("ajuste") is Dictionary and not (ro["ajuste"] as Dictionary).is_empty():
		f.look["fx"] = (ro["ajuste"] as Dictionary).duplicate()
	var tr: Array = e.get("tracos", []) if e.get("tracos") is Array else []
	if tr.size() >= 2 and Persona.TRAITS.has(String(tr[0])) and Persona.TRAITS.has(String(tr[1])):
		f.traits = [String(tr[0]), String(tr[1])]
		var ex: Array = (Persona.TRAITS[String(tr[0])] as Dictionary)["ex"]
		f.look["ex"] = int(ex[0])
	if ro.has("expressao"):
		var xi := FaceGen.EXPRESSIONS.find(String(ro["expressao"]))
		if xi >= 0:
			f.look["ex"] = xi


## A entrada do arquivo de um lutador real, pelo nome ({} se não houver).
static func entry_of(f: Fighter) -> Dictionary:
	if not is_real_fighter(f):
		return {}
	var d := doc()
	if _by_name.is_empty():
		for div: String in (d.get("categorias", {}) as Dictionary):
			for it: Variant in d["categorias"][div]:
				if it is Dictionary:
					_by_name[String(it.get("nome", "")) + "|" + String(it.get("sobrenome", ""))] = it
					_by_name[(String(it.get("nome", "")) + " " + String(it.get("sobrenome", ""))).strip_edges()] = it
	if f.vida.has("espelho"):
		var source := MirrorWorld.original(f.display_name())
		return _by_name.get(source, {})
	return _by_name.get(FightHistoryWeb.key_of(f), {})


## "Nome|Sobrenome" no elenco de hoje de quem tem esta ficha do UFCStats ("" sem ficha).
static func name_of_stats(uid: String) -> String:
	if uid == "":
		return ""
	if _by_stats.is_empty():
		for group: Array in (doc().get("categorias", {}) as Dictionary).values():
			for it: Variant in group:
				if it is Dictionary and it.has("ufcstats"):
					_by_stats[String(it.ufcstats)] = String(it.get("nome", "")) + "|" + String(it.get("sobrenome", ""))
	return _by_stats.get(uid, "")


## A biografia escrita no arquivo (vazia se não houver).
static func bio_of(f: Fighter) -> Array:
	if f != null and f.vida.has("espelho"):
		# O perfil usa o texto esportivo gerado. Uma biografia factual pode
		# citar terceiros e detalhes pessoais que não pertencem ao personagem.
		return []
	var b: Variant = entry_of(f).get("bio", [])
	return (b as Array).duplicate() if b is Array else []


## O total e os métodos preenchidos no elenco prevalecem sobre os estimados.
static func _record(f: Fighter, e: Dictionary, sample: Dictionary) -> void:
	var parts := String(e.get("cartel", "")).replace(" ", "").split("-")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return
	var wv := maxi(0, int(parts[0]))
	var lv := maxi(0, int(parts[1]))
	var dv := maxi(0, int(parts[2])) if parts.size() > 2 and parts[2].is_valid_int() else 0
	var wins := UfcSample.methods(f, "_w", wv, sample)
	var losses := UfcSample.methods(f, "_l", lv, sample)
	var sub := clampi(int(e.get("finalizacoes", wins[1])), 0, wv)
	var ko := clampi(int(e.get("nocautes", wins[0])), 0, wv - (sub if e.has("finalizacoes") else 0))
	sub = mini(sub, wv - ko)
	var kol := losses[0]
	var subl := losses[1]
	f.record = {"w": wv, "l": lv, "d": dv, "nc": clampi(int(e.get("sem_resultado", 0)), 0, 999), "ko_w": ko, "sub_w": sub, "dec_w": wv - ko - sub,
		"ko_l": kol, "sub_l": subl, "dec_l": lv - kol - subl}
	f.streak = clampi(UfcSample.streak(sample), -lv, wv)
	if lv == 0:
		f.streak = wv
