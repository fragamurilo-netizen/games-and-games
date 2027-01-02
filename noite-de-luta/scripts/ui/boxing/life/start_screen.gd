extends BaseScreen
## O começo das duas carreiras de boxe: de onde a pessoa vem e quem ela é, com o cartaz dela mudando na hora. Enquanto
## isso, 14 anos de boxe mundial passam em segundo plano (`maker.gd`), para o ranking, os cinturões e os rivais já terem
## passado quando a carreira abrir.

const Kit := preload("res://scripts/ui/boxing/life/kit.gd")
const Maker := preload("res://scripts/ui/boxing/life/maker.gd")
const Boxer := preload("res://scripts/systems/boxing_life/boxer.gd")
const Office := preload("res://scripts/systems/boxing_life/office.gd")
const Life := preload("res://scripts/systems/boxing_life/career.gd")
const Pug := preload("res://scripts/systems/boxing_life/pug.gd")
const Atlas := preload("res://scripts/systems/boxing_life/atlas.gd")
const ModRow := preload("res://scripts/ui/components/mod_row.gd")

const BOXER_FROM := [
	["projeto", "Projeto social", "Aprendeu a bater numa garagem do bairro. Entrega comida de dia e treina de noite.", ["velocidade", "coracao"]],
	["familia", "Família de boxe", "O pai lutou, o pai treina. Cada erro do sparring volta no jantar.", ["qi", "defesa"]],
	["selecao", "Seleção amadora", "Quase cem lutas de luva grande com a camisa do país. Falta aprender a bater sem contar ponto.", ["movimentacao", "maos"]],
	["ringue", "Outro ringue", "Veio do kickboxing. Já sabe o que é luz na cara e soco de verdade, mas no boxe começa do zero.", ["potencia", "queixo"]],
	["tarde", "Começo tardio", "Entrou na academia para perder peso e derrubou um profissional no sparring.", ["potencia", "forca"]],
	["longe", "Longe de casa", "Lava prato num país onde ninguém acerta o seu nome. Treina no horário que sobra.", ["coracao", "cardio"]]]
const BOSS_FROM := [
	["luvas", "Pendurou as luvas", "Lutou, perdeu mais do que ganhou e conhece cada vestiário do país. Um velho amigo ainda quer lutar.", ["olho para talento", "cuidado com gente"]],
	["gravata", "Mesa de contratos", "Nunca levou um soco. Lê letra miúda como ninguém e tem dinheiro para começar.", ["negociação", "dinheiro"]],
	["ginasio", "Academia de bairro", "Abre a porta às seis da manhã faz vinte anos. Dois garotos já confiam em você.", ["cuidado com gente", "olho para talento"]],
	["televisao", "Voz da televisão", "Narrou luta por dez anos. Toda promotora atende o seu telefone.", ["contatos", "dinheiro"]]]
const TALENTS := [["operario", "Operário", "Chega ao título só quem trabalha mais do que todo mundo."], ["promessa", "Promessa", "Tem jeito para a coisa. O resto é com o treino."],
	["fenomeno", "Fenômeno", "Dá para ver na primeira semana de academia."]]

var role := "boxeador"
var path := ""
var step := 0
var who := {}
var maker: Maker
var _lab := Life.new()
var _rng := RandomNumberGenerator.new()
var _noise: Array = []
var _poster: MatchPoster
var _opening := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	show_money = false
	max_content_width = 1700.0
	scroll().follow_focus = true
	intro_enabled = false
	role = String(p.get("role", "boxeador"))
	path = String(p.get("path", Boxer.FILE if role == "boxeador" else Office.FILE))
	_rng.seed = int(p.get("seed", randi()))
	_lab.w = GameWorld.new()
	maker = Maker.new()
	maker.start(Boxer if role == "boxeador" else Office, int(_rng.randi() % 2147483647))
	var land := "BRA" if I18n.lang == "pt" else ("MEX" if I18n.lang == "es" else "USA")
	who = {"nation": land, "fem": false, "div": 3, "origin": "projeto" if role == "boxeador" else "luvas", "talent": "promessa", "amateur": true, "style": "equilibrado", "left": false, "nick": ""}
	for i in Pug.KEYS.size():
		_noise.append(_rng.randfn())
	who.noise = _noise
	_new_person(true)


func on_show() -> void:
	refresh()


func editor_back() -> bool:
	if _opening:
		return true
	if step == 1:
		step = 0
		scroll().scroll_vertical = 0
		refresh()
		return true
	return false


func refresh() -> void:
	screen_title = I18n.t("Novo boxeador") if role == "boxeador" else I18n.t("Novo empresário")
	if bool(who.fem):
		screen_title = I18n.t("Nova boxeadora") if role == "boxeador" else I18n.t("Nova empresária")
	UIManager.refresh_chrome()
	_poster = null
	var c := reset()
	if step == 0:
		_origins(c)
	elif role == "boxeador":
		_boxer(c)
	else:
		_boss(c)


# ---------------------------------------------------------------- de onde vem

func _origins(c: VBoxContainer) -> void:
	var cover := CoverPoster.make(I18n.t("De onde você vem"), "boxe" if role == "boxeador" else "corner")
	BoxKit.tall(cover, 0.30, false, 0.92)
	var v := UIKit.vbox(0)
	for it: Array in (BOXER_FROM if role == "boxeador" else BOSS_FROM):
		var good: Array = (it[3] as Array).map(func(k: String) -> Array: return [BoxKit.skill(k).to_lower() if role == "boxeador" else I18n.t(k), true])
		var end := I18n.t("%d anos") % int(Boxer.ORIGINS[it[0]].age) if role == "boxeador" else BoxKit.cash(int(Office.ORIGINS[it[0]][0]))
		v.add_child(AnswerRow.make(I18n.t(it[1]), I18n.t(it[2]), func():
			who.origin = it[0]
			if it[0] in ["selecao", "ringue"]:
				who.amateur = false
			step = 1
			scroll().scroll_vertical = 0
			refresh(), good, end))
	HubKit.arrange(c, [[HubKit.LOOK, cover], [HubKit.ACT, v]])


# ---------------------------------------------------------------- o boxeador

## Outra pessoa do mesmo país e do mesmo sexo: nome, rosto e corpo.
func _new_person(names: bool) -> void:
	var f: Fighter = maker.borrow(func() -> Fighter:
		var lab := GameWorld.new()
		lab.seed = int(_rng.randi())
		lab.rng.seed = lab.seed
		return FighterGenerator.make(lab, Life.DIVISIONS[int(who.div)][0], 45.0, 22, false, String(who.nation)))
	if names:
		who.first = f.first
		who.last = f.last
		who.flip = f.family_first
		var cities := DataDB.cities(String(who.nation))
		who.city = f.city if f.city != "" else (String(cities[0]) if not cities.is_empty() else "")
	who.hero = f.to_dict().duplicate(true)
	who.seed = int(_rng.randi() & 0x7FFFFFFF)
	_measure()


func _measure() -> void:
	var tall := roundi(_lab._frame(int(who.div)) + _rng.randf_range(-3.0, 3.0))
	who.cm = tall
	who.reach = tall + _rng.randi_range(0, 6)


func _draft() -> Pug:
	var o: Dictionary = Boxer.ORIGINS[String(who.origin)]
	var p := Pug.new()
	p.id = 1
	p.seed = int(who.seed)
	p.first = who.first
	p.last = who.last
	p.nick = who.nick
	p.flip = bool(who.get("flip", false))
	p.nation = who.nation
	p.city = who.city
	p.div = int(who.div)
	p.born = -int(float(o.age) * 52.0)
	p.style = who.style
	p.left = bool(who.left)
	p.cm = int(who.cm)
	p.reach = int(who.reach)
	p.skill = float(o.skill)
	p.fame = float(o.fame)
	p.ama = PackedInt32Array([int(o.ama[0]), int(o.ama[1]), 0])
	p.off = Boxer.sketch(String(who.origin), p.style, _noise)
	return p


## Reimprime só o cartaz: a ficha fica onde a pessoa está mexendo.
func _print() -> void:
	if not is_instance_valid(_poster):
		return
	var p := _draft()
	_lab.pugs = {1: p}
	_lab.hero = (who.hero as Dictionary).duplicate(true)
	_lab.hero.id = 1
	_lab.w.fighters.erase(1)
	var f := _lab.figure(1)
	_poster.marks = BoxKit.MARKS.map(func(k: String) -> Array: return [BoxKit.skill(k), f.a(k)])
	_poster.seat(0, _lab.w, f)
	_poster.set_night(BoxKit.look(), _origin_name(), "", "", BoxKit.weight(p.div))


func _origin_name() -> String:
	for it: Array in BOXER_FROM + BOSS_FROM:
		if it[0] == who.origin:
			return I18n.t(it[1])
	return ""


func _full_name() -> String:
	return "%s %s" % ([who.last, who.first] if bool(who.get("flip", false)) else [who.first, who.last])


func _boxer(c: VBoxContainer) -> void:
	_poster = MatchPoster.table(true)
	BoxKit.tall(_poster, 0.40, false, 1.0)
	var rows := OptionList.new()
	rows.head(I18n.t("Quem é"))
	rows.add(OptionRow.go(I18n.t("Nome"), _names, "", _full_name()))
	rows.add(OptionRow.go(I18n.t("País"), _nations, "", Kit.nation(who.nation)))
	rows.add(OptionRow.go(I18n.t("Cidade"), _cities, "", String(who.city)))
	rows.add(OptionRow.pick(I18n.t("Boxe"), [[false, I18n.t("Masculino")], [true, I18n.t("Feminino")]], bool(who.fem), _sex))
	rows.add(OptionRow.go(I18n.t("Sortear outro rosto"), func():
		_new_person(false)
		refresh()))
	rows.add(OptionRow.go(I18n.t("Aparência"), _tailor, "", I18n.t("Editar")))
	rows.head(I18n.t("No ringue"))
	rows.add(OptionRow.pick(I18n.t("Categoria"), Life.ladder_of(int(who.div)).map(func(d: int) -> Array: return [d, BoxKit.weight(d)]), int(who.div), func(d: int):
		who.div = d
		_measure()
		_print()))
	rows.add(OptionRow.pick(I18n.t("Estilo"), Life.STYLES.keys().map(func(k: String) -> Array: return [k, I18n.t(String(Life.STYLES[k]))]), String(who.style), func(k: String):
		who.style = k
		_print()))
	rows.add(OptionRow.pick(I18n.t("Guarda"), [[false, I18n.t("Destro")], [true, I18n.t("Canhoto")]] if not bool(who.fem) else [[false, I18n.t("Destra")], [true, I18n.t("Canhota")]], bool(who.left), func(on: bool):
		who.left = on
		_print()))
	rows.add(_span("Altura", "cm", roundi(_lab._frame(int(who.div))), 13))
	rows.add(_span("Alcance", "reach", roundi(_lab._frame(int(who.div))) + 3, 16))
	rows.head(I18n.t("Começo"))
	rows.add(OptionRow.pick(I18n.t("Talento"), TALENTS.map(func(it: Array) -> Array: return [it[0], I18n.t(it[1])]), String(who.talent), func(k: String): who.talent = k, I18n.t(_talent_words())))
	rows.add(OptionRow.pick(I18n.t("Primeira luta"), [[true, I18n.t("No amador")], [false, I18n.t("Como profissional")]], bool(who.amateur), func(on: bool): who.amateur = on))
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, rows]])
	_print()
	_begin_bar()


func _talent_words() -> String:
	for it: Array in TALENTS:
		if it[0] == who.talent:
			return it[2]
	return ""


func _span(title: String, key: String, mid: int, far: int) -> OptionRow:
	var list := range(mini(mid - far, int(who[key])), maxi(mid + far, int(who[key])) + 1).map(func(n: int) -> Array: return [n, "%d cm" % n])
	return OptionRow.pick(I18n.t(title), list, int(who[key]), func(n: int):
		who[key] = n
		_print())


func _sex(fem: bool) -> void:
	who.fem = fem
	var kg := float(Life.DIVISIONS[int(who.div)][2])
	var best := 0
	var miss := 9999.0
	for d: int in (Life.WOMEN if fem else Life.MEN):
		var gap := absf(float(Life.DIVISIONS[d][2]) - kg)
		if gap < miss:
			miss = gap
			best = d
	who.div = best
	_new_person(true)
	refresh()


func _names() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 520
	v.add_child(UIKit.label(I18n.t("Nome"), "Title"))
	var first := ModRow.field(v, "Nome", who.first, 18)
	var last := ModRow.field(v, "Sobrenome", who.last, 20)
	var nick: LineEdit = ModRow.field(v, "Apelido", who.nick, 20) if role == "boxeador" else null
	DuelSheet.answers(v, [[I18n.t("Sortear"), "GhostButton", func():
		var n: Dictionary = maker.borrow(func() -> Dictionary:
			var o := NameGenerator.pick_origin(_rng, String(who.nation), bool(who.fem), 0.0)
			return NameGenerator.generate(_rng, String(o["c"]), {}, bool(who.fem), null, String(who.nation), {"eth": o.eth, "born": 2005}))
		first.text = String(n.first)
		last.text = String(n.last)], [I18n.t("Usar"), "PrimaryButton", func():
		if first.text.strip_edges() != "":
			who.first = first.text.strip_edges()
		who.last = last.text.strip_edges()
		if nick != null:
			who.nick = nick.text.strip_edges()
		UIManager.close_modal()
		refresh()]])
	UIManager.show_modal(v, true)


func _nations() -> void:
	var items: Array = Atlas.NATIONS.keys().map(func(code: String) -> Array: return [code, DataDB.nation_name(code)])
	items.sort_custom(func(x: Array, y: Array) -> bool: return I18n.t(String(x[1])) < I18n.t(String(y[1])))
	PickSheet.open("País", items, String(who.nation), func(key: String):
		who.nation = key
		_new_person(true)
		refresh())


func _cities() -> void:
	var items: Array = DataDB.cities(String(who.nation)).map(func(name_: String) -> Array: return [name_, name_])
	if items.is_empty():
		return
	PickSheet.open("Cidade", items, String(who.city), func(key: String):
		who.city = key
		refresh())


func _tailor() -> void:
	var f := _lab.figure(1)
	var copy := Fighter.from_dict(f.to_dict().duplicate(true))
	UIManager.push("look", {"id": f.id, "desk": _lab.w, "sample": copy, "view": "3d", "tab": "corpo", "weight_limit": float(Life.DIVISIONS[int(who.div)][2]), "measured": true, "accept": func(made: Fighter):
		who.hero = made.to_dict().duplicate(true)})


# ---------------------------------------------------------------- o empresário

func _boss(c: VBoxContainer) -> void:
	var face := {"name": _full_name(), "sheet": Kit.sheet(int(who.seed), String(who.nation), bool(who.fem), 46), "low": _origin_name(), "far": String(who.city)}
	# O rosto sai da mesma semente que a carreira guarda.
	var rows := OptionList.new()
	rows.add(OptionRow.go(I18n.t("Nome"), _names, "", _full_name()))
	rows.add(OptionRow.go(I18n.t("País"), _nations, "", Kit.nation(who.nation)))
	rows.add(OptionRow.go(I18n.t("Cidade"), _cities, "", String(who.city)))
	rows.add(OptionRow.pick(I18n.t("Quem é"), [[false, I18n.t("Homem")], [true, I18n.t("Mulher")]], bool(who.fem), func(on: bool): _sex(on)))
	rows.add(OptionRow.go(I18n.t("Sortear outro rosto"), func():
		who.seed = int(_rng.randi() & 0x7FFFFFFF)
		refresh()))
	var o: Array = Office.ORIGINS[String(who.origin)]
	var marks: Array = [["Olho para talento", o[2]], ["Negociação", o[3]], ["Cuidado com gente", o[4]], ["Contatos", o[5]]]
	var facts: Array = [[I18n.t("Em caixa"), BoxKit.cash(int(o[0]))]]
	for m: Array in marks:
		facts.append([I18n.t(m[0]), "%d de 10" % int(m[1]), UIColors.GREEN if float(m[1]) >= 7.0 else UIColors.TEXT])
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(face, 0.40, false)], [HubKit.ACT, rows], [HubKit.ACT, DuelSheet.facts(facts)]])
	_begin_bar()


# ---------------------------------------------------------------- começar

func _begin_bar() -> void:
	DuelSheet.answers(footer(), [[I18n.t("Voltar"), "GhostButton", func(): editor_back()], [I18n.t("Começar"), "PrimaryButton", _begin]])
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"


func _begin() -> void:
	if _opening:
		return
	_opening = true
	if not maker.finished():
		UIManager.busy("Montando o mundo do boxe", "", "boxe_mundo")
		while not maker.finished():
			await get_tree().process_frame
			if not is_inside_tree():
				return
		UIManager.busy_done()
	var l: Life = maker.league
	l.begin(who)
	_opening = false
	if not l.save(path):
		UIManager.info("Falha ao salvar", "Libere espaço e salve de novo antes de sair do boxe.")
	UIManager.replace("box_life" if role == "boxeador" else "box_office", {"league": l, "path": path})
