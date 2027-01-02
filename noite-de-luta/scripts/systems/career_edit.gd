extends RefCounted
## Edição local de uma carreira. O rascunho contém só campos escalares.
## A comparação é refeita na confirmação, inclusive para o vínculo e o card.

const TEXT := {"first": 36, "last": 48, "nickname": 36, "city": 50, "name": 60, "short": 3, "arena": 60}
const NUMBERS := {
	"age": [18, 65], "height_cm": [145, 215], "reach_cm": [130, 240], "natural_kg": [35, 155],
	"potential": [1, 100], "popularity": [0, 100], "morale": [0, 100], "condition": [0, 100],
	"reputation": [1, 100], "climate": [0, 100], "balance": [-999999999, 9999999999],
	"cash": [-999999999, 9999999999], "cut": [0, 100], "fights": [1, 30], "fee": [0, 1000000],
	"show": [0, 100000000], "win": [0, 100000000], "pay": [1, 100000000], "rate": [10, 1000],
	"tv": [0, 100000000], "tv_ppv": [0, 100000000],
}
const AMOUNTS := ["balance", "cash", "show", "win", "fee", "pay", "tv", "tv_ppv"]
const LABELS := {
	"first": "Nome", "last": "Sobrenome", "nickname": "Apelido", "city": "Cidade", "nation": "País",
	"age": "Idade", "height_cm": "Altura (cm)", "reach_cm": "Envergadura (cm)", "natural_kg": "Peso habitual (kg)",
	"base": "Estilo principal", "base2": "Segunda arte", "stance": "Guarda", "trait_a": "Primeiro traço", "trait_b": "Segundo traço",
	"potential": "Potencial", "popularity": "Popularidade", "condition": "Condição", "morale": "Moral",
	"cash": "Patrimônio", "cut": "Comissão (%)", "fights": "Lutas restantes", "fee": "Taxa semanal da academia",
	"show": "Bolsa de presença", "win": "Bônus por vitória", "rate": "Tabela da liga (%)", "pay": "Bolsa por luta",
	"name": "Nome", "short": "Sigla", "arena": "Arena", "reputation": "Prestígio", "climate": "Clima da equipe",
	"balance": "Caixa", "spec": "Especialidade", "color1": "Cor principal", "color2": "Cor secundária", "logo_icon": "Símbolo", "logo_style": "Moldura", "logo_art": "Logo",
	"tv": "TV por noite regular", "tv_ppv": "TV por evento numerado",
}
const STANCES := {"orthodox": "Ortodoxa", "southpaw": "Canhota", "switch": "Alternada"}
const SPORT := ["age", "nation", "base", "base2", "stance", "height_cm", "reach_cm", "natural_kg", "condition", "trait_a", "trait_b", "morale"]


static func label(key: String) -> String:
	return I18n.t(String(Fighter.ATTR_NAMES.get(key, LABELS.get(key, key))))


static func display(key: String, value: Variant, team: Team = null) -> String:
	var v := str(value)
	if key in AMOUNTS:
		var cents := roundi(absf(float(value)) * 100.0)
		return "US$ " + ("−" if float(value) < 0 else "") + Fmt.thousands(floori(cents / 100.0)) + (",%02d" % (cents % 100) if cents % 100 else "")
	if key == "nation":
		return DataDB.nation_name(v)
	if key in ["base", "base2"]:
		return Styles.name(v) if v != "" else I18n.t("Nenhuma")
	if key == "spec":
		return I18n.t(Facilities.spec_name(v))
	if key == "stance":
		return I18n.t(String(STANCES.get(v, v)))
	if key in ["trait_a", "trait_b"]:
		return I18n.t(Persona.name_of(v))
	if key == "logo_icon":
		return I18n.t(String(GymLogo.ICON_NAMES[GymLogo.ICONS[int(value)]])) if int(value) >= 0 and int(value) < GymLogo.ICONS.size() else I18n.t("Automático")
	if key == "logo_style":
		var styles := GymLogo.styles_for(team)
		return I18n.t(GymLogo.style_name(styles[int(value)])) if int(value) >= 0 and int(value) < styles.size() else I18n.t("Automática")
	if key == "logo_art":
		return I18n.t("Montado na Oficina") if not (value as Dictionary).is_empty() else I18n.t("Clássico")
	if key in ["color1", "color2"]:
		return "#" + v.to_upper()
	if value is float:
		return number(value)
	return v if v != "" else "—"


static func number(value: float) -> String:
	if value == floorf(value):
		return str(int(value))
	return String.num(value, 3).replace(".", ",")


## Fortuna.ensure faz uma estimativa na primeira consulta. Calcular na cópia
## evita escrever no atleta ao abrir o editor ou ao desistir da edição.
static func _wealth(f: Fighter) -> Dictionary:
	if f.earn.has("c"):
		return f.earn.duplicate(true)
	var copy := Fighter.new()
	copy.id = f.id
	copy.face_seed = f.face_seed
	copy.attrs = f.attrs
	copy.record = f.record
	copy.traits = f.traits
	copy.popularity = f.popularity
	Fortuna.ensure(copy)
	return copy.earn


static func scheduled(w: GameWorld, f: Fighter) -> Bout:
	var b := w.bout(f.bout_id)
	if b == null or b.status != "marcada" or not b.has(f.id) or b.week < w.week:
		return null
	var ev := w.event(b.event_id)
	if ev == null or ev.done or ev.closed or b.id not in ev.bouts or ev.week != b.week:
		return null
	return b


static func athlete_values(w: GameWorld, f: Fighter) -> Dictionary:
	var data := {
		"first": f.first, "last": f.last, "nickname": f.nickname, "city": f.city, "age": f.age(w.year(), w.month()),
		"nation": f.nation, "height_cm": f.height_cm, "reach_cm": f.reach_cm, "natural_kg": f.natural_kg,
		"base": f.base, "base2": f.base2, "stance": "switch" if f.vida.has("alterna") else ("southpaw" if f.southpaw else "orthodox"),
		"potential": f.potential, "popularity": f.popularity, "condition": f.condition, "morale": f.morale,
		"cash": float(_wealth(f).get("cash", 0.0)),
	}
	if f.traits.size() >= 2:
		data["trait_a"] = f.traits[0]
		data["trait_b"] = f.traits[1]
	for k: String in Fighter.ATTRS:
		data[k] = f.a(k)
	if not f.retired and w.team(f.team_id) != null and not f.contract.is_empty() and not (w.role == "atleta" and w.is_user_fighter(f)):
		if f.contract.has("cut"):
			data["cut"] = snappedf(float(f.contract.cut) * 100.0, 0.001)
		if f.contract.has("fights"):
			data["fights"] = int(f.contract.fights)
		if w.is_user_fighter(f) or f.contract.has("fee"):
			data["fee"] = float(f.contract.get("fee", 0.0))
	if Leagues.signed(f):
		data["pay"] = float(f.league.get("pay", 10000.0))
	elif Promotions.on_roster(w, f) or (w.is_president() and Org.eligible(w, f)):
		data["rate"] = snappedf(float(f.promo.get("k", 1.0)) * 100.0, 0.001)
	var b := scheduled(w, f)
	if b != null and b.weigh.is_empty() and not w.event(b.event_id).report.has("sales"):
		var purse := b.purse_of(f.id)
		data["show"] = float(purse.get("show", 0.0))
		data["win"] = float(purse.get("win", 0.0))
	return data


static func team_values(w: GameWorld, t: Team) -> Dictionary:
	var data := {"city": t.city, "nation": t.nation, "reputation": t.reputation, "balance": t.balance}
	# A identidade oficial vem da licença. Editar uma liga criada pelo jogador
	# não deve ativar, desligar ou substituir a identificação de uma liga real.
	if not t.is_ufc and not (t.is_user and w.role == "atleta"):
		data.merge({"name": t.name, "short": t.short, "logo_icon": t.logo_icon, "logo_style": t.logo_style, "logo_art": t.logo_art,
			"color1": t.color1.to_html(false), "color2": t.color2.to_html(false)})
	if t.kind == "organizacao":
		data["arena"] = t.arena
		if w.is_president() and w.user_team_id == t.id and w.tv.has("fee") and w.tv.has("fee_ppv"):
			data["tv"] = float(w.tv.fee)
			data["tv_ppv"] = float(w.tv.fee_ppv)
	elif t.is_user:
		data["climate"] = t.climate
		if Facilities.spec_settling(t) == 0:
			data["spec"] = Facilities.spec(t)
	return data


## Os IDs nunca são editáveis. Não há cópia de cronograma, equipe ou
## histórico no rascunho que possa sobrescrever uma mudança de carreira.
static func begin(w: GameWorld, kind: String, id: int) -> Dictionary:
	if w == null:
		return {}
	var data := {}
	var links := [w.get_instance_id(), w.week, w.role, w.user_team_id]
	if kind == "fighter":
		var f := w.fighter(id)
		if f == null:
			return {}
		data = athlete_values(w, f)
		var b := scheduled(w, f)
		links.append_array([f.team_id, f.bout_id, f.division, f.retired, Leagues.org_of(f), f.promo.get("org", ""),
			b.event_id if b != null else -1, b.other(f.id) if b != null else -1, b.week if b != null else -1])
	elif kind == "team":
		var t := w.team(id)
		if t == null:
			return {}
		data = team_values(w, t)
		links.append_array([t.kind, t.is_ufc, w.tv.get("partner", ""), w.tv.get("until", -1)])
	else:
		return {}
	return {"kind": kind, "id": id, "links": links, "original": data, "draft": data.duplicate()}


static func _invalid(message: String) -> Dictionary:
	return {"error": message, "changes": {}}


static func _text_ok(value: String) -> bool:
	for i in value.length():
		var n := value.unicode_at(i)
		if n < 32 or n == 127 or n in [0x2028, 0x2029, 0x202e, 0x2066, 0x2067, 0x2068, 0x2069]:
			return false
	return true


static func _parse(key: String, raw: Variant, t: Team) -> Variant:
	if key == "logo_art":
		return LogoDesign.clean(raw) if raw is Dictionary else null
	var v := str(raw).strip_edges()
	if TEXT.has(key):
		if (v.is_empty() and key not in ["last", "nickname"]) or v.length() > int(TEXT[key]) or not _text_ok(v):
			return null
		if key == "short":
			if not ("A" + v).is_valid_identifier() or v.contains("_"):
				return null
			return v.to_upper()
		return v
	if key == "nation":
		return v if not DataDB.nation(v).is_empty() else null
	if key in ["base", "base2"]:
		return v if (v.is_empty() and key == "base2") or Styles.bases().has(v) else null
	if key in ["trait_a", "trait_b"]:
		return v if Persona.TRAITS.has(v) else null
	if key == "spec":
		return v if Facilities.SPECS.has(v) else null
	if key == "stance":
		return v if STANCES.has(v) else null
	if key in ["color1", "color2"]:
		return v.to_lower() if v.length() == 6 and v.is_valid_html_color() else null
	if key in ["logo_icon", "logo_style"]:
		var options: Array = GymLogo.ICONS if key == "logo_icon" else GymLogo.styles_for(t)
		return int(v) if v.is_valid_int() and int(v) >= -1 and int(v) < options.size() else null
	var band: Array = NUMBERS.get(key, [1, 100])
	v = v.replace(",", ".")
	if v.length() > 16 or v.to_lower().contains("e") or not v.is_valid_float():
		return null
	var value := float(v)
	if not is_finite(value) or value < float(band[0]) or value > float(band[1]):
		return null
	if key in ["age", "height_cm", "reach_cm", "fights"]:
		return int(value) if value == floorf(value) else null
	var step := 0.01 if key in AMOUNTS or key == "natural_kg" else 0.001
	if key in AMOUNTS and v.contains(".") and v.get_slice(".", 1).length() > 2:
		return null
	return snappedf(value, step)


static func preview(w: GameWorld, edit: Dictionary) -> Dictionary:
	var stale := I18n.t("A carreira mudou. Abra a ficha novamente.")
	if not edit.has_all(["kind", "id", "links", "original", "draft"]):
		return _invalid(stale)
	var fresh := begin(w, String(edit.kind), int(edit.id))
	if fresh.is_empty() or edit.links != fresh.links or edit.original != fresh.original:
		return _invalid(stale)
	var draft: Dictionary = edit.draft
	var original: Dictionary = edit.original
	var t := w.team(int(edit.id)) if edit.kind == "team" else null
	var changes := {}
	var values := original.duplicate()
	for k: String in draft:
		if not original.has(k):
			return _invalid(I18n.t("Campo indisponível para esta ficha."))
		if typeof(draft[k]) == typeof(original[k]) and draft[k] == original[k]:
			continue
		var parsed: Variant = _parse(k, draft[k], t)
		if parsed == null:
			var band: Array = NUMBERS.get(k, [1, 100])
			if k in Fighter.ATTRS or NUMBERS.has(k):
				return _invalid(I18n.t("%s deve ficar entre %s e %s.") % [label(k), str(band[0]), str(band[1])])
			return _invalid(I18n.t("Confira o campo %s.") % label(k))
		if parsed != original[k]:
			changes[k] = parsed
			values[k] = parsed
	if changes.is_empty():
		return {"error": "", "changes": {}}
	if t == null:
		var f := w.fighter(int(edit.id))
		var b := scheduled(w, f)
		if b != null and (not b.weigh.is_empty() or w.event(b.event_id).report.has("sales")):
			for k: String in changes:
				if k in SPORT or k in Fighter.ATTRS:
					return _invalid(I18n.t("Evento em andamento. Edite a parte esportiva depois da luta."))
		if (changes.has("base") or changes.has("base2")) and values.base == values.base2:
			return _invalid(I18n.t("Escolha duas artes diferentes ou retire a segunda."))
		if changes.has("trait_a") or changes.has("trait_b"):
			if values.trait_a == values.trait_b or Persona._clashes(values.trait_a, [values.trait_b]):
				return _invalid(I18n.t("Esses dois traços são incompatíveis."))
		if changes.has("height_cm") or changes.has("reach_cm"):
			if int(values.reach_cm) < int(values.height_cm) - 15 or int(values.reach_cm) > int(values.height_cm) + 25:
				return _invalid(I18n.t("A envergadura deve ficar entre %d e %d cm.") % [int(values.height_cm) - 15, int(values.height_cm) + 25])
		if changes.has("natural_kg"):
			var limit := float(DataDB.division(f.division).get("limit_kg", 0.0))
			var low := limit * (0.78 if f.division == "M120" else 0.87)
			if float(values.natural_kg) < low or float(values.natural_kg) > limit * 1.2:
				return _invalid(I18n.t("Peso habitual entre %.2f e %.2f kg nesta categoria.") % [low, limit * 1.2])
	else:
		if (changes.has("color1") or changes.has("color2")) and values.color1 == values.color2:
			return _invalid(I18n.t("Escolha duas cores diferentes."))
	return {"error": "", "changes": changes}


static func _apply_athlete(w: GameWorld, f: Fighter, changes: Dictionary) -> void:
	if changes.has("cash"):
		f.earn = _wealth(f)
	# A foto, o rosto, o calção e o jeito de lutar são achados pelo nome: o de origem continua levando a eles.
	if (changes.has("first") or changes.has("last") or changes.has("nickname")) and not f.vida.has("nome0"):
		var root := f.root_name()
		f.vida["nome0"] = "%s|%s|%s" % [root[0], root[1], f.vida.get("apelido0", f.nickname)]
	for k: String in changes:
		var v: Variant = changes[k]
		if k in Fighter.ATTRS:
			# Uma edição manual não é evolução esportiva nem rende matéria.
			f.vida.erase("ovr26")
			f.attrs[k] = float(v)
			continue
		match k:
			"age":
				f.birth_year = w.year() - int(v) - (1 if w.month() < f.birth_month else 0)
			"stance":
				if v == "switch":
					f.vida["alterna"] = true
				else:
					f.vida.erase("alterna")
					f.southpaw = v == "southpaw"
			"trait_a", "trait_b":
				f.traits[0 if k == "trait_a" else 1] = v
			"cash": f.earn["cash"] = v
			"cut": f.contract["cut"] = float(v) / 100.0
			"fights":
				f.contract["fights"] = int(v)
				f.contract.erase("warned")
			"fee": f.contract["fee"] = v
			"pay": f.league["pay"] = v
			"rate": f.promo["k"] = float(v) / 100.0
			"show", "win": scheduled(w, f).purse_of(f.id)[k] = v
			_: f.set(k, v)
	# Montar a prévia do editor também passa aqui. Só a ficha confirmada
	# pode alterar a equipe pessoal da carreira de atleta.
	if w.role == "atleta" and w.is_user_fighter(f) and w.fighter(f.id) == f:
		w.user_team().name = f.display_name()
		w.user_team().short = WorldGenerator.short_of(f.display_name())
	var bits := int(f.vida.get("medidas", 0))
	if changes.has("height_cm"):
		bits |= 1
	if changes.has("reach_cm"):
		bits |= 2
	if changes.has("natural_kg"):
		bits |= 4
	if bits != 0:
		f.vida["medidas"] = bits


static func _apply_team(w: GameWorld, t: Team, changes: Dictionary) -> void:
	var old := t.short
	for k: String in changes:
		var v: Variant = changes[k]
		match k:
			"balance":
				var delta := float(v) - t.balance
				t.add_money(w.week, I18n.t("Ajuste no editor de carreira"), delta)
				# Um ajuste de caixa não é lucro da temporada para os sócios.
				if t.id == w.user_team_id and w.goals.has("cash0"):
					w.goals["cash0"] = float(w.goals.cash0) + delta
			"color1", "color2": t.set(k, Color("#" + String(v)))
			"tv": w.tv["fee"] = v
			"tv_ppv": w.tv["fee_ppv"] = v
			_: t.set(k, v)
	if changes.has("short") and t.id == w.user_team_id and w.is_president() and not old.is_empty():
		for ev: FightEvent in Org.upcoming_events(w):
			if not ev.done and ev.week > w.week and ev.name.begins_with(old + " "):
				ev.name = t.short + ev.name.substr(old.length())


static func apply(w: GameWorld, edit: Dictionary) -> Dictionary:
	var result := preview(w, edit)
	if not String(result.error).is_empty() or result.changes.is_empty():
		return result
	if edit.kind == "fighter":
		_apply_athlete(w, w.fighter(int(edit.id)), result.changes)
	else:
		_apply_team(w, w.team(int(edit.id)), result.changes)
	return result


## A nota é uma média ponderada não linear. Sempre calcular com a mesma
## função da ficha, sem gravar um segundo geral ou alterar o potencial.
static func draft_level(draft: Dictionary) -> int:
	var sample := Fighter.new()
	sample.attrs = draft
	return sample.level()


static func shift_rating(draft: Dictionary, key: String, amount: int) -> void:
	if amount == 0:
		return
	if key in Fighter.ATTRS or key == "potential":
		draft[key] = clampf(float(draft[key]) + amount, 1.0, 100.0)
		return
	if key != "overall":
		return
	var target := clampi(draft_level(draft) + amount, 1, 100)
	var step := signi(amount)
	# Nas extremidades, continue deslocando quem ainda tiver espaço.
	for i in 100:
		if draft_level(draft) == target:
			break
		for attr: String in Fighter.ATTRS:
			draft[attr] = clampf(float(draft[attr]) + step, 1.0, 100.0)
