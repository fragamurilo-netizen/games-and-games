extends "res://scripts/ui/boxing/life/life_screen.gd"
## A carreira de empresário. A mesa mostra o que pede resposta nesta semana (a história, a conta da noite, o contrato que
## vence, a proposta) e a agenda da casa. Os boxeadores, o garimpo, o mundo e o escritório ficam nas outras abas.

const Office := preload("res://scripts/systems/boxing_life/office.gd")

## Até onde alguém pode ir, do ginásio do bairro à história do boxe.
const TIERS := ["Iniciante", "Preliminar", "Regional", "Nacional", "Ranking mundial", "Cinturão mundial", "Fora de série"]
const NAMED := [[12, "Sem nome ainda"], [25, "Nome no bairro"], [42, "Nome na cidade"], [62, "Nome no país"], [85, "Nome no mundo"], [999, "Lenda do boxe"]]
const PLACES := {"academia": ["Academia do bairro", "Gente que nunca lutou. Sai barato e demora a virar."],
	"amador": ["Torneio amador", "Quem já ganhou e perdeu na frente dos outros."],
	"noitada": ["Noite de ginásio", "Profissional sem empresário, com cartel para olhar."],
	"viagem": ["Viajar atrás de talento", "Gente de outro país, quase sempre melhor do que a daqui."]}
const LANDS := ["América do Sul", "América do Norte", "Europa", "África", "Ásia e Pacífico"]
const PROMISE := {"": "Nenhuma", "ativo": "Quatro lutas por ano", "nacional": "Cinturão nacional em dois anos", "casa": "Luta em casa", "mundial": "Cinturão mundial em quatro anos"}
const WISHES := [["casa", "Luta para ganhar cartel", "Alguém com nome e menos perna."], ["teste", "Luta dura", "Gente do mesmo tamanho. Vale mais no ranking."],
	["estrada", "Bolsa maior fora de casa", "Paga bem e a torcida é do outro lado."], ["cinturao", "Um cinturão", "Nacional, continental ou internacional."]]
const MOOD := ["Você está brincando comigo.", "Eu esperava mais do que isso.", "Está chegando perto. Me convence.", "Onde é que eu assino?"]
const TALKS := [["ouvir", "Ouvir", "Deixar falar, sem pressa e sem telefone.", "Falou por uma hora e saiu mais leve.", "Respondeu uma palavra de cada vez."],
	["cobrar", "Cobrar", "Treino, peso e horário. Serve para quem tem disciplina.", "Ouviu em silêncio e chegou cedo no treino seguinte.", "Bateu a porta. O treino saiu, a conversa ficou na garganta."],
	["empolgar", "Falar do futuro", "Cinturão, cartaz na avenida, casa nova.", "Desenhou o próprio cartaz num guardanapo.", "Disse que promessa não paga aluguel."]]
const CREW := {"olheiro": ["Olheiro", "Olheira", "Traz nomes novos todo mês e afina a sua leitura."], "casamenteiro": ["Casador de lutas", "Casadora de lutas", "Mais telefonemas, rival escolhido com calma e uma tarde a mais por semana."],
	"advogado": ["Advogado", "Advogada", "Arranca mais na mesa e segura quem os outros tentam levar."], "assessor": ["Assessor de imprensa", "Assessora de imprensa", "A fama dos seus sobe todo mês e a sua noite enche mais."],
	"medico": ["Médico", "Médica", "Menos lesão no camp e volta mais rápida."]}
const CRAFT := ["", "Começando", "Competente", "De nome no meio", "O melhor da praça"]
const ROOMS := ["Mesa da cozinha", "Sala em cima da academia", "Escritório no centro", "Agência"]
const HALLS := ["Salão do clube", "Ginásio da cidade", "Arena"]

var g: Office
var _pick := 0
## O boxeador em que o empresário mexeu por último.
var _who := 0
var _coaches: Array = []


func _league() -> Life:
	return Office.new()


func _file() -> String:
	return Office.FILE


func setup(p: Dictionary) -> void:
	super.setup(p)
	g = l


func _tabs() -> Array:
	return [["agora", "Mesa"], ["casa", "Atletas"], ["garimpo", "Garimpo"], ["mundo", "Ranking"], ["sala", "Escritório"]]


func _heading() -> Array:
	return ["%s %s" % [g.chief.first, g.chief.last], "%s, %s, %s" % [_when(), BoxKit.cash(g.balance), _free()]]


## O tempo da semana é contado em tardes: cada visita, telefonema ou conversa gasta uma.
func _free() -> String:
	return I18n.t("sem tarde livre") if g.time_left <= 0 else Fmt.plural(g.time_left, "tarde livre", "tardes livres")


func _tab(c: VBoxContainer) -> void:
	match tab:
		"agora": _now(c)
		"casa": _house_tab(c)
		"garimpo": _scout_tab(c)
		"mundo": _world_tab(c)
		"sala": _room_tab(c)


func _own_page(c: VBoxContainer, name_: String, data: Dictionary) -> void:
	match name_:
		"atleta": _boxer_page(c, int(data.id))
		"contrato": _contract_page(c, data)
		"achado": _find_page(c, int(data.id))
		"treinadores": _coach_page(c, int(data.id))
		"equipe": _crew_page(c)
		"endereco": _address_page(c)
		"noite": _night_page(c, data)
		"promotoras": _ties_page(c)
		"diario": _diary_page(c)


func _mine_id() -> int:
	if _who != 0 and l.pug(_who) != null:
		return _who
	return l.player if l.player != 0 else (int(g.stable[0]) if not g.stable.is_empty() else 0)


func _is_mine(id: int) -> bool:
	return g.stable.has(id)


func _person_page(c: VBoxContainer, id: int) -> void:
	if g.stable.has(id):
		_boxer_page(c, id)
	else:
		super(c, id)


# ---------------------------------------------------------------- gente

func _me_face(role := "") -> Dictionary:
	var chief: Dictionary = g.chief
	return {"name": "%s %s" % [chief.first, chief.last], "role": role, "sheet": Kit.sheet(int(chief.seed), String(chief.nation), bool(chief.fem), 46 + (g.w.week - int(chief.since)) / 52),
		"low": I18n.t(ROOMS[g.room]), "far": String(chief.city)}


func _other_face(name_: String) -> Dictionary:
	var land := g.home
	for r: Array in Office.RIVALS:
		if r[0] == name_:
			land = r[1]
	return {"name": name_, "role": "", "sheet": Kit.sheet(hash(name_) & 0x7FFFFFFF, land, name_ in Office.LADIES, 51),
		"low": I18n.t("Empresária de boxe") if name_ in Office.LADIES else I18n.t("Empresário de boxe"), "far": Kit.nation(land)}


func _named() -> String:
	for it: Array in NAMED:
		if g.rep < float(it[0]):
			return I18n.t(it[1])
	return ""


## Quem está no cartaz de uma história: o primeiro nome que ela cita.
func _voice(x: Dictionary) -> Dictionary:
	var e := g.event(x)
	var id := int(x.id)
	var raw := String(e.get("title", "")) + " " + String(e.get("text", ""))
	var at := raw.find("{")
	var key := raw.substr(at + 1, raw.find("}", at) - at - 1).to_lower() if at >= 0 else ""
	var said: Dictionary = g.words(id).w
	match key:
		"treinador":
			if id != 0 and not g.teacher(id).is_empty():
				return Kit.coach(g.teacher(id))
		"rival": return _other_face(String(said.rival))
		"chefe", "promotora":
			for i in Atlas.HOUSES.size():
				if Atlas.HOUSES[i][Atlas.H_BOSS] == said.chefe:
					return Kit.boss(i)
		"proximo":
			var b := g.bout_of(id)
			if not b.is_empty():
				return Kit.boxer(l, int(b.b), I18n.t("Próxima luta"))
	return Kit.boxer(l, id) if id != 0 and l.pug(id) != null else _me_face()


func _reply(ix: int, data: Dictionary) -> Dictionary:
	return g.answer(data.item, ix)


# ---------------------------------------------------------------- a mesa

func _now(c: VBoxContainer) -> void:
	if g.flags.get("depois", false):
		_who = int(l.last.deal.a)
		_after_page(c, func(): _home())
		return
	var s := g.stop()
	match String(s.kind):
		"ringue":
			_who = int(l.pending.a)
			_ring_page(c)
		"evento":
			var sc := g.scene(s)
			if sc.is_empty():
				g.desk.erase(s)
				_now(c)
				return
			_scene(c, sc, _voice(s), {"item": s})
		"ano": _year_page(c, s)
		"noite": _gate_page(c, s)
		"assedio": _poach_page(c, s)
		"renovacao": _contract_page(c, _renewal(int(s.id)))
		"luta":
			_who = int(s.deal.a)
			_scale_page(c, s.deal, func():
				g.stage(s.deal)
				_save()
				_home())
		_: _desk(c)


## A semana de trabalho: o telefone que tocou, quem luta quando e quanto tempo sobra.
func _desk(c: VBoxContainer) -> void:
	var booked := _agenda()
	var poster: Control
	if not booked.is_empty():
		poster = Kit.duel(l, booked[0], func(side: int): open_page("pessoa", {"id": int(booked[0].b) if side == 1 else int(booked[0].a)}), 0.33, true, 0.84)
	elif not g.stable.is_empty():
		var id := _star()
		poster = Kit.solo(l, id, Kit.rank_words(l, id) if l.pug(id).fights() > 0 else I18n.t("Antes da estreia"), BoxKit.weight(l.div_of(id)), 0.33, true, 0.84)
		(poster as MatchPoster).touched.connect(func(_side: int): open_page("atleta", {"id": id}))
	else:
		poster = Kit.person(_me_face(), 0.36)
	var parts: Array = [[HubKit.LOOK, poster]]
	if not news.is_empty():
		parts.append([HubKit.ACT, _told()])
	if not g.offers.is_empty():
		var sheet := UIKit.vbox(0)
		# As propostas do mesmo boxeador ficam juntas, da maior bolsa para a menor.
		var queue: Array = g.offers.duplicate()
		queue.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return [g.stable.find(int(x.a)), -int(x.purse)] < [g.stable.find(int(y.a)), -int(y.purse)])
		for o: Dictionary in queue:
			sheet.add_child(_call_row(o))
		var box := UIKit.vbox(4)
		box.add_child(UIKit.section_header(I18n.t("Propostas na mesa")))
		box.add_child(PaperSheet.of(sheet, 12))
		parts.append([HubKit.ACT, box])
	var lines: Array = []
	for id: int in _by_need().slice(0, 7):
		var s := _status(id)
		lines.append(ProgrammeLine.make(l.last_of(id), s[0], func(): open_page("atleta", {"id": id}), s[1]))
	if g.stable.size() > 7:
		lines.append(ProgrammeLine.make(I18n.t("Todos os boxeadores"), str(g.stable.size()), func(): _home("casa")))
	if not g.show.is_empty():
		lines.append(ProgrammeLine.make(I18n.t("A sua noite"), Kit.in_weeks(int(g.show.week) - g.w.week), func(): open_page("noite")))
	if not lines.is_empty():
		parts.append([HubKit.ACT, HubKit.index(lines)])
	var month := int(g.monthly().total)
	parts.append([HubKit.ACT, DuelSheet.facts([[I18n.t("Tardes livres"), I18n.t("%d de %d") % [g.time_left, g.hours()], UIColors.TEXT if g.time_left > 0 else UIColors.MUTED],
		[I18n.t("Sai por mês"), BoxKit.cash(month), UIColors.RED if g.balance < month else (UIColors.ORANGE if g.balance < month * 3 else UIColors.TEXT)],
		[I18n.t("Nome na praça"), _named()], [I18n.t("Vagas"), I18n.t("%d de %d") % [g.stable.size(), g.slots()]]])])
	HubKit.arrange(c, parts)
	if g.stable.is_empty():
		_foot([[I18n.t("Fechar a semana"), "GhostButton", _go.bind(false)], [I18n.t("Procurar boxeador"), "PrimaryButton", func(): _home("garimpo")]])
	elif g.offers.is_empty():
		_foot([[I18n.t("Até o telefone tocar"), "GhostButton", _go.bind(true)], [I18n.t("Fechar a semana"), "PrimaryButton", _go.bind(false)]])
	else:
		_foot([[I18n.t("Fechar a semana"), "PrimaryButton", _go.bind(false)]])


func _agenda() -> Array:
	var out: Array = []
	for id: int in g.stable:
		var b := g.bout_of(id)
		if not b.is_empty():
			out.append(b)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.week) < int(y.week))
	return out


## O rosto da casa: o mais bem colocado, ou quem luta melhor.
func _star() -> int:
	var best := int(g.stable[0])
	for id: int in g.stable:
		if [-l.rank_of(id), l.pug(id).skill] > [-l.rank_of(best), l.pug(best).skill]:
			best = id
	return best


## Quem precisa de alguma coisa vem primeiro.
func _by_need() -> Array:
	var out: Array = g.stable.duplicate()
	out.sort_custom(func(x: int, y: int) -> bool: return _status(x)[2] < _status(y)[2])
	return out


## [o que se passa com ele, cor, ordem na agenda].
func _status(id: int) -> Array:
	var p := l.pug(id)
	var c := l.card(id)
	var b := g.bout_of(id)
	if not b.is_empty():
		var n := int(b.week) - g.w.week
		return ["%s, %s" % [l.last_of(int(b.b)), Kit.in_weeks(n)], UIColors.L_RED if n <= 0 else Color(0, 0, 0, 0), 20 + n]
	var calls := g.offers.filter(func(o: Dictionary) -> bool: return int(o.a) == id).size()
	if calls > 0:
		return [Fmt.plural(calls, "proposta", "propostas"), UIColors.GREEN, 0]
	if p.ready > g.w.week:
		return [I18n.t("pode lutar em %s") % Fmt.plural(p.ready - g.w.week, "semana", "semanas"), UIColors.MUTED, 60 + p.ready - g.w.week]
	var idle := g.w.week - maxi(p.last_week, int(c.deal.since))
	if idle >= 12:
		return [I18n.t("sem lutar faz %s") % Fmt.plural(idle, "semana", "semanas"), UIColors.ORANGE, 10 - mini(idle, 90) / 10]
	return [I18n.t("sem luta marcada"), Color(0, 0, 0, 0), 15]


## Uma ligação: para quem é, contra quem, quanto paga e até quando vale.
func _call_row(o: Dictionary) -> PaperRow:
	var r := PaperRow.of(l.w, l.figure(int(o.a)), func():
		_who = int(o.a)
		open_page("proposta", {"deal": o}))
	r.lead = Kit.place(l, int(o.a))
	var ends := int(o.until) <= g.w.week
	r.under = I18n.t("%s, contra %s") % [Kit.stake(o), l.last_of(int(o.b))]
	r.loud = not (o.belts as Array).is_empty() or String(o.minor) != "" or int(o.elim) >= 0
	r.side = BoxKit.cash(int(o.purse))
	r.low = I18n.t("só até esta semana") if ends else I18n.t("%d rounds, %s") % [int(o.rounds), Kit.in_weeks(int(o.lead))]
	return r


func _go(rush: bool) -> void:
	var known := {}
	for o: Dictionary in g.offers:
		known[int(o.id)] = true
	_pass_weeks(12 if rush else 1, func() -> Array: return g.advance().news, func(n: int) -> bool:
		return String(g.stop().kind) == "mesa" and (n == 0 or g.offers.all(func(o: Dictionary) -> bool: return known.has(int(o.id)))))


# ---------------------------------------------------------------- propostas

## Do outro lado da mesa está quem manda na promotora.
func _dealer(deal: Dictionary) -> Dictionary:
	return Kit.boss(int(deal.house)) if int(deal.house) >= 0 else {}


func _nego() -> float:
	return g.skill_nego()


func _eye() -> float:
	return g.eye()


func _pocket(deal: Dictionary) -> Array:
	var p := l.pug(int(deal.a))
	var s := Purse.slip(deal, false, g._terms(p, deal))
	return [[I18n.t("Sua parte"), BoxKit.cash(_cut_of(s)), UIColors.GREEN], [I18n.t("Fica com %s") % l.last_of(p.id), BoxKit.cash(int(s.net))]]


static func _cut_of(slip: Dictionary) -> int:
	for line: Array in slip.lines:
		if line[0] == "empresario":
			return -int(line[1])
	return 0


func _sign(deal: Dictionary) -> void:
	_who = int(deal.a)
	if g.accept(deal):
		stack = [["camp", {"id": _who}]]
		scroll().scroll_vertical = 0
		refresh()
	else:
		UIManager.toast(I18n.t("A proposta caiu."))
		_home()


func _walk_away(deal: Dictionary) -> void:
	g.refuse(deal)


func _camp_page(c: VBoxContainer, id: int) -> void:
	_who = id
	_camp(c, id, g.bout_of(id))
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


## Na noite em que luta alguém da casa, a conta fecha com o que sobra para ele e com a parte do escritório.
func _slip_of(x: Dictionary) -> Control:
	var rows: Array = []
	for it: Array in x.slip.lines:
		rows.append([I18n.t(String(Kit.SLIP[it[0]])), BoxKit.cash(int(it[1]))])
	rows.append([I18n.t("Fica com %s") % l.last_of(int(x.deal.a)), BoxKit.cash(int(x.slip.net))])
	var v := UIKit.vbox(10)
	v.add_child(DuelSheet.facts([[I18n.t("Sua comissão"), BoxKit.cash(int(x.get("commission", 0))), UIColors.GREEN]]))
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("A conta da noite"), [""], rows).bill()))
	return v


# ---------------------------------------------------------------- boxeadores da casa

func _house_tab(c: VBoxContainer) -> void:
	if g.stable.is_empty():
		HubKit.arrange(c, [[HubKit.LOOK, Kit.person(_me_face(), 0.36)], [HubKit.ACT, PosterLabel.make(I18n.t("Ninguém na casa"), 46, UIColors.TEXT, 104.0)],
			[HubKit.ACT, Kit.plain(I18n.t("Um empresário vive do que os boxeadores dele ganham. O primeiro está em algum ginásio por aí."), "Body")]])
		_foot([[I18n.t("Procurar boxeador"), "PrimaryButton", func(): _home("garimpo")]])
		return
	var sheet := UIKit.vbox(0)
	var ids: Array = g.stable.duplicate()
	ids.sort_custom(func(x: int, y: int) -> bool: return l.rank_of(x) < l.rank_of(y) if l.rank_of(x) != l.rank_of(y) else l.pug(x).skill > l.pug(y).skill)
	for id: int in ids:
		var s := _status(id)
		var r := PaperRow.of(l.w, l.figure(id), func(): open_page("atleta", {"id": id}))
		r.lead = Kit.place(l, id)
		r.under = "%s, %s" % [l.pug(id).record(), s[0]]
		r.loud = s[2] == 0
		r.side = str(roundi(l.card(id).trust))
		r.level = clampf(float(l.card(id).trust) / 100.0, 0.0, 1.0)
		sheet.add_child(r)
	var left := g.slots() - g.stable.size()
	var lines: Array = [ProgrammeLine.make(I18n.t("Procurar boxeador"), Fmt.plural(left, "vaga", "vagas") if left > 0 else I18n.t("Casa cheia"), func(): _home("garimpo")),
		ProgrammeLine.make(I18n.t("A sua noite"), I18n.t("Montar um card") if g.show.is_empty() else Kit.in_weeks(int(g.show.week) - g.w.week), func(): open_page("noite"))]
	HubKit.arrange(c, [[HubKit.LOOK, PaperSheet.of(sheet, 12)], [HubKit.ACT, HubKit.index(lines)], [HubKit.ACT, DuelSheet.facts(_house_facts())]])


func _house_facts() -> Array:
	var wins := 0
	var total := 0
	for id: int in g.stable:
		var start: Array = l.card(id).deal.start
		wins += l.pug(id).rec[Pug.W] - int(start[1])
		total += l.pug(id).fights() - int(start[0])
	return [[I18n.t("Lutas pela casa"), str(total)], [I18n.t("Vitórias"), str(wins)], [I18n.t("Cinturões mundiais"), str(g.champions()) if g.champions() > 0 else ""],
		[I18n.t("Comissões até hoje"), BoxKit.cash(int(g.flags.get("comissoes", 0)))]]


static func _tone(v: float) -> Color:
	return UIColors.GREEN if v >= 65.0 else (UIColors.TEXT if v >= 40.0 else (UIColors.ORANGE if v >= 22.0 else UIColors.RED))


## Tudo o que se resolve com um boxeador da casa.
func _boxer_page(c: VBoxContainer, id: int) -> void:
	_who = id
	var p := l.pug(id)
	var k := l.card(id)
	if p == null or not g.stable.has(id):
		c.add_child(Kit.plain(I18n.t("Não é mais da casa."), "Section"))
		_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])
		return
	var deal: Dictionary = k.deal
	var bout := g.bout_of(id)
	var left := int(deal.until) - g.w.week
	var poster := Kit.solo(l, id, Kit.rank_words(l, id) if p.fights() > 0 else I18n.t("Antes da estreia"), BoxKit.weight(p.div), 0.38, false)
	var s := _status(id)
	var facts: Array = [[I18n.t("Agora"), s[0], s[1] if (s[1] as Color).a > 0.0 else UIColors.TEXT], [I18n.t("Confiança em você"), str(roundi(k.trust)), _tone(float(k.trust))],
		[I18n.t("Contrato"), I18n.t("até %s") % GameWorld.week_short(int(deal.until)), UIColors.ORANGE if left <= 26 else UIColors.TEXT],
		[I18n.t("Sua parte"), "%d%%" % roundi(float(deal.cut) * 100.0)], [I18n.t("Ajuda por mês"), BoxKit.cash(int(deal.allow)) if int(deal.allow) > 0 else ""],
		[I18n.t("No amador"), "%d-%d" % [p.ama[0], p.ama[1]] if p.fights() < 6 and p.ama[0] + p.ama[1] > 0 else ""], [I18n.t("Você prometeu"), I18n.t(PROMISE[deal.promise]) if String(deal.promise) != "" else "", UIColors.ORANGE], [I18n.t("Já rendeu"), BoxKit.cash(int(deal.paid))]]
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.LOOK, _belt_row(l.belts_of(id))], [HubKit.ACT, DuelSheet.facts(facts)]]
	var calls := g.offers.filter(func(o: Dictionary) -> bool: return int(o.a) == id)
	if not calls.is_empty():
		var sheet := UIKit.vbox(0)
		for o: Dictionary in calls:
			sheet.add_child(_offer_row(o, func(): open_page("proposta", {"deal": o})))
		parts.append([HubKit.ACT, PaperSheet.of(sheet, 12)])
	var lines: Array = []
	if not bout.is_empty():
		lines.append(ProgrammeLine.make(I18n.t("Camp"), I18n.t("Semana %d de %d") % [int(k.camp.done) + 1, int(k.camp.weeks)], func(): open_page("camp", {"id": id})))
		lines.append(ProgrammeLine.make(I18n.t("Desistir da luta"), "", _pull_out.bind(bout)))
	else:
		lines.append(ProgrammeLine.make(I18n.t("Ligar atrás de luta"), I18n.t("1 tarde") if p.ready <= g.w.week + 9 else I18n.t("Ainda sem luvas"), _pitch.bind(id)))
	lines.append(ProgrammeLine.make(I18n.t("Conversar"), I18n.t("1 tarde") if g.w.week - int(g.spoke.get(id, -99)) >= 3 else I18n.t("Falaram agora há pouco"), _talk.bind(id)))
	var t := g.teacher(id)
	lines.append(ProgrammeLine.make(I18n.t("Treinador"), "%s %s" % [t.first, t.last] if not t.is_empty() else "", func():
		_coaches.clear()
		_pick = 0
		open_page("treinadores", {"id": id})))
	if left <= 60:
		lines.append(ProgrammeLine.make(I18n.t("Renovar contrato"), Fmt.plural(maxi(0, left), "semana", "semanas"), func(): _open_contract(id, true), UIColors.L_RED if left <= 26 else Color(0, 0, 0, 0)))
	parts.append([HubKit.ACT, HubKit.index(lines)])
	if bout.is_empty():
		parts.append([HubKit.ACT, _routine(k)])
	var skills: Array = []
	for i in Pug.KEYS.size():
		skills.append([p.at(i), BoxKit.skill(Pug.KEYS[i])])
	skills.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	parts.append([HubKit.LOOK, PaperSheet.of(PaperTable.make(I18n.t("No ringue"), [""], skills.map(func(x: Array) -> Array: return [x[1], str(roundi(x[0]))])).versus())])
	parts.append([HubKit.ACT, DuelSheet.facts(_shape(k))])
	parts.append([HubKit.ACT, _past_table(id, 8)])
	parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Dispensar"), "", _let_go.bind(id))])])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


func _shape(k: Dictionary) -> Array:
	var out: Array = [[I18n.t("Físico"), "%d%%" % roundi(k.cond), UIColors.TEXT if float(k.cond) >= 70.0 else UIColors.ORANGE], [I18n.t("Moral"), str(roundi(k.moral)), UIColors.TEXT if float(k.moral) >= 45.0 else UIColors.ORANGE],
		[I18n.t("Cansaço"), str(roundi(k.load)), UIColors.TEXT if float(k.load) <= 50.0 else UIColors.ORANGE]]
	for it: Array in Clinic.chart(k):
		out.append([I18n.t(Kit.CHART[it[0]]), I18n.t(Kit.GRADE[int(it[1])]), [UIColors.GREEN, UIColors.TEXT, UIColors.ORANGE, UIColors.RED][int(it[1])]])
	return out


func _routine(k: Dictionary) -> Control:
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Foco do treino"), Kit.FOCUS.keys().map(func(it: String) -> Array: return [it, I18n.t(Kit.FOCUS[it])]), String(k.get("drill", "jab")), func(it: String):
		k.drill = it
		_save()))
	var steps := [[0.2, "Leve"], [0.55, "Normal"], [0.85, "Forte"]]
	var at := 0
	for i in steps.size():
		if absf(float(k.get("effort", 0.55)) - float(steps[i][0])) < absf(float(k.get("effort", 0.55)) - float(steps[at][0])):
			at = i
	rows.add(OptionRow.pick(I18n.t("Treino sem luta"), range(steps.size()).map(func(i: int) -> Array: return [i, I18n.t(steps[i][1])]), at, func(i: int):
		k.effort = steps[i][0]
		_save()))
	return rows


func _no_time() -> bool:
	if g.time_left > 0:
		return false
	UIManager.toast(I18n.t("A semana acabou. Não sobrou tarde livre."))
	return true


## Liga para as promotoras pedindo um tipo de luta.
func _pitch(id: int) -> void:
	var p := l.pug(id)
	if p.ready > g.w.week + 9:
		UIManager.toast(I18n.t("A comissão ainda não liberou."))
		return
	if _no_time():
		return
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Que luta você quer?"), "Title"))
	var wishes: Array = WISHES if l.belts_of(id).is_empty() else [["", "Defender o cinturão", "Desafiante obrigatório, unificação ou defesa por conta própria."]]
	for it: Array in wishes:
		v.add_child(AnswerRow.make(I18n.t(it[1]), I18n.t(it[2]), func():
			UIManager.close_modal()
			var got := g.pitch(id, it[0])
			_save()
			if got.is_empty():
				UIManager.toast(I18n.t("Ninguém atendeu com uma luta nesta semana."))
			elif got.size() == 1:
				stack.append(["proposta", {"deal": got[0]}])
				scroll().scroll_vertical = 0
			refresh()))
	UIManager.show_modal(v, true)


func _talk(id: int) -> void:
	if g.w.week - int(g.spoke.get(id, -99)) < 3:
		UIManager.toast(I18n.t("Falaram agora há pouco. Dê um tempo."))
		return
	if _no_time():
		return
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Conversar com %s") % l.pug(id).first, "Title"))
	for it: Array in TALKS:
		v.add_child(AnswerRow.make(I18n.t(it[1]), I18n.t(it[2]), func():
			UIManager.close_modal()
			var out := g.talk(id, it[0])
			if out.is_empty():
				return
			_save()
			open_page("resultado", {"title": I18n.t(it[1]), "out": I18n.t(it[3] if out.good else it[4]), "changes": [["trust", float(out.trust)]], "who": Kit.boxer(l, id)})))
	UIManager.show_modal(v, true)


func _pull_out(deal: Dictionary) -> void:
	UIManager.confirm(I18n.t("Desistir da luta?"), I18n.t("A multa é de %s e a promotora não esquece.") % BoxKit.cash(Purse.tidy(int(deal.purse) * 0.35)), I18n.t("Desistir"), func():
		g.pull_out(deal)
		_save()
		refresh(), true)


func _let_go(id: int) -> void:
	UIManager.confirm(I18n.t("Dispensar %s?") % l.pug(id).first, I18n.t("O contrato acaba hoje e qualquer um pode assinar."), I18n.t("Dispensar"), func():
		g.let_go(id, "dispensa")
		_who = 0
		_save()
		_home("casa"), true)


func _coach_page(c: VBoxContainer, id: int) -> void:
	if _coaches.is_empty():
		_coaches = g.coach_market()
		_save()
	var now := g.teacher(id)
	var all: Array = ([now] if not now.is_empty() else []) + _coaches.filter(func(t: Dictionary) -> bool: return now.is_empty() or int(t.id) != int(now.id))
	_pick = clampi(_pick, 0, all.size() - 1)
	var t: Dictionary = all[_pick]
	var sheet := UIKit.vbox(0)
	for i in all.size():
		var one: Dictionary = all[i]
		var r := Kit.person_row(Kit.coach(one), func():
			_pick = i
			refresh())
		r.under = I18n.t(Kit.COACH_LEVEL[int(one.level)])
		r.side = BoxKit.cash(_coach_month(one))
		r.low = I18n.t(Kit.FOCUS[one.focus])
		r.mine = not now.is_empty() and int(one.id) == int(now.id)
		r.chosen = i == _pick
		sheet.add_child(r)
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(Kit.coach(t), 0.34, false)], [HubKit.ACT, PaperSheet.of(sheet, 12)], [HubKit.ACT, Kit.plain(I18n.t(Kit.WAYS[int(t.way)]) + ".", "Body")],
		[HubKit.ACT, DuelSheet.facts([[I18n.t("Ensina melhor"), I18n.t(Kit.FOCUS[t.focus])], [I18n.t("Você paga por mês"), BoxKit.cash(_coach_month(t))], [I18n.t("De cada bolsa"), "%d%%" % roundi(float(t.fee) * 100.0)]])]])
	_foot([[I18n.t("Voltar"), "GhostButton", close_page], [I18n.t("Treinar com ele"), "PrimaryButton", func():
		g.set_coach(id, int(t.id))
		_coaches.clear()
		_pick = 0
		_save()
		close_page(), not now.is_empty() and int(t.id) == int(now.id) or not g.bout_of(id).is_empty()]])


func _coach_month(t: Dictionary) -> int:
	return roundi(int(t.get("month", 0)) * (0.45 + 0.55 * Purse.local_rate(g.home)))


# ---------------------------------------------------------------- garimpo

## O palpite em palavras: de onde até onde ele pode estar.
func _guess(span: Array) -> String:
	var a := Office.tier(float(span[0]))
	var b := Office.tier(float(span[1]))
	return I18n.t(TIERS[a]) if a == b else I18n.t("De %s a %s") % [I18n.t(TIERS[a]).to_lower(), I18n.t(TIERS[b]).to_lower()]


## O cartaz de quem ainda não é da casa traz números de olho, não de balança.
func _rough(id: int, upright: float, tabs: bool) -> MatchPoster:
	var p := l.pug(id)
	var poster := Kit.solo(l, id, I18n.t("%d anos") % int(p.age(g.w.week)), BoxKit.weight(p.div), upright, tabs)
	var s := g.scope(id)
	var off := (float(s.now[0]) + float(s.now[1])) * 0.5 - p.skill
	poster.marks = BoxKit.MARKS.map(func(k: String) -> Array: return [BoxKit.skill(k), snappedf(clampf(float(p.a(k)) + off, 20.0, 99.0), 5.0)])
	return poster


func _scout_tab(c: VBoxContainer) -> void:
	var parts: Array = []
	if g.board.is_empty():
		var cover := CoverPoster.make(I18n.t("Garimpo"), "corner")
		BoxKit.tall(cover, 0.30, true, 0.92)
		parts.append([HubKit.LOOK, cover])
	else:
		var sheet := UIKit.vbox(0)
		for one: Dictionary in g.board:
			var q := l.pug(int(one.id))
			if q == null:
				continue
			var r := PaperRow.of(l.w, l.figure(q.id), func(): open_page("achado", {"id": q.id}))
			r.under = I18n.t("Teto: %s") % _guess(g.scope(q.id).top).to_lower()
			r.side = Kit.years(l, q)
			r.low = I18n.t("até %s") % GameWorld.week_short(int(one.until))
			sheet.add_child(r)
		parts.append([HubKit.LOOK, PaperSheet.of(sheet, 12)])
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Onde procurar")))
	for key: String in Office.PLACES:
		var need := int(Office.PLACES[key][0])
		var cost := int(Office.PLACES[key][1])
		var r := AnswerRow.make(I18n.t(PLACES[key][0]), I18n.t(PLACES[key][1]), _search.bind(key), [], "%s, %s" % [Fmt.plural(need, "tarde", "tardes"), BoxKit.cash(cost)])
		r.disabled = g.time_left < need or g.balance < cost
		if r.disabled:
			r.modulate.a = 0.45
		v.add_child(r)
	parts.append([HubKit.ACT, v])
	HubKit.arrange(c, parts)


## Um nome da lista: o que o olho já viu, o que ainda é palpite e a porta do contrato.
func _find_page(c: VBoxContainer, id: int) -> void:
	_who = id
	var p := l.pug(id)
	var e := g._entry(id)
	if p == null or e.is_empty():
		c.add_child(Kit.plain(I18n.t("Já assinou com outro empresário."), "Section"))
		_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])
		return
	var s := g.scope(id)
	var want := g.asks(id)
	var facts: Array = [[I18n.t("Hoje"), _guess(s.now)], [I18n.t("Pode chegar a"), _guess(s.top)], [I18n.t("Cartel"), Kit.record(p)], [I18n.t("Estilo"), Kit.guard(l, p)],
		[I18n.t("De onde"), "%s, %s" % [p.city, Kit.nation(p.nation)] if p.city != "" else Kit.nation(p.nation)], [I18n.t("Pede para assinar"), BoxKit.cash(int(want.bonus)) if int(want.bonus) > 0 else I18n.t("Nada")],
		[I18n.t("Na lista até"), GameWorld.week_short(int(e.until))]]
	var parts: Array = [[HubKit.LOOK, _rough(id, 0.42, false)], [HubKit.ACT, DuelSheet.facts(facts)]]
	if int(e.seen) < 4:
		parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Ver treinar de novo"), I18n.t("1 tarde"), func():
			if _no_time():
				return
			g.look_again(id)
			_save()
			refresh())])])
	parts.append([HubKit.ACT, _past_table(id, 6)])
	HubKit.arrange(c, parts)
	var full := g.stable.size() >= g.slots()
	_foot([[I18n.t("Voltar"), "GhostButton", close_page], [I18n.t("Fazer proposta") if not full else I18n.t("Sem vaga na casa"), "PrimaryButton", _open_contract.bind(id, false), full]])


func _search(key: String) -> void:
	if key == "viagem":
		var lands := range(LANDS.size()).map(func(i: int) -> Array: return [str(i), I18n.t(LANDS[i]), ""])
		PickSheet.open("Para onde?", lands, "", func(i: String): _found(g.scout(key, false, int(i))))
		return
	_found(g.scout(key))


func _found(ids: Array) -> void:
	if ids.is_empty():
		UIManager.toast(I18n.t("Ninguém que valesse a viagem."))
	else:
		UIManager.toast(I18n.t("%s na sua lista.") % Fmt.plural(ids.size(), "nome novo", "nomes novos"))
	_pick = 0
	_save()
	scroll().scroll_vertical = 0
	refresh()


# ---------------------------------------------------------------- contrato com o boxeador

func _renewal(id: int) -> Dictionary:
	var d: Dictionary = l.card(id).deal
	if not d.has("table"):
		g.open_renew(id)
		d.table = {"cut": float(d.cut), "bonus": 0, "allow": int(d.allow), "years": 3, "promise": ""}
	return {"id": id, "renew": true, "terms": d.table, "said": d.get("said", "")}


func _open_contract(id: int, renew: bool) -> void:
	_who = id
	if renew:
		open_page("contrato", _renewal(id))
		return
	var want := g.asks(id)
	open_page("contrato", {"id": id, "renew": false, "terms": {"cut": float(want.cut), "bonus": mini(int(want.bonus), maxi(0, g.balance)), "allow": int(want.allow), "years": 3, "promise": ""}})


static func _money_steps(want: int, now: int, base: int, step: int) -> Array:
	var set_ := {0: true, want: true, now: true}
	for k: float in [0.25, 0.5, 0.75, 1.25, 1.5, 2.0, 3.0]:
		set_[roundi(maxi(want, base) * k / step) * step] = true
	var out := set_.keys()
	out.sort()
	return out.map(func(v: int) -> Array: return [v, BoxKit.cash(v) if v > 0 else I18n.t("Nada")])


## A mesa do contrato: quatro números e uma promessa, com a cara de quem está do outro lado mudando a cada ajuste.
func _contract_page(c: VBoxContainer, d: Dictionary) -> void:
	var id := int(d.id)
	var renew := bool(d.get("renew", false))
	_who = id
	var p := l.pug(id)
	var inner := not stack.is_empty()
	if p == null or not renew and g._entry(id).is_empty():
		c.add_child(Kit.plain(I18n.t("Já assinou com outro empresário."), "Section"))
		_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])
		return
	var t: Dictionary = d.terms
	var want := g.asks(id)
	var face := g.mood(id, t, renew)
	var said := String(d.get("said", ""))
	var redo := func(key: String, v: Variant):
		t[key] = v
		d.said = ""
		refresh()
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Sua parte"), range(10, 34).map(func(n: int) -> Array: return [n, "%d%%" % n]), roundi(float(t.cut) * 100.0), func(n: int): redo.call("cut", n / 100.0), I18n.t("Esperam pagar %d%%.") % roundi(float(want.cut) * 100.0)))
	rows.add(OptionRow.pick(I18n.t("Luvas"), _money_steps(int(want.bonus), int(t.bonus), 1000, 100), int(t.bonus), func(n: int): redo.call("bonus", n), I18n.t("Pediram %s para assinar.") % BoxKit.cash(int(want.bonus)) if int(want.bonus) > 0 else I18n.t("Não pediram dinheiro para assinar.")))
	rows.add(OptionRow.pick(I18n.t("Ajuda por mês"), _money_steps(int(want.allow), int(t.allow), 200, 50), int(t.allow), func(n: int): redo.call("allow", n), I18n.t("Precisam de %s por mês para viver de treino.") % BoxKit.cash(int(want.allow))))
	rows.add(OptionRow.pick(I18n.t("Duração"), range(1, 6).map(func(n: int) -> Array: return [n, Fmt.plural(n, "ano", "anos")]), int(t.years), func(n: int): redo.call("years", n), I18n.t("Contrato curto assusta menos.")))
	rows.add(OptionRow.pick(I18n.t("O que você promete"), Office.PROMISES.map(func(k: String) -> Array: return [k, I18n.t(PROMISE[k])]), String(t.promise), func(k: String): redo.call("promise", k), I18n.t("Promessa quebrada custa a confiança de quem assinou.")))
	var total := int(t.bonus) + int(t.allow) * 12 * int(t.years)
	var facts: Array = [[I18n.t("Sai do seu caixa hoje"), BoxKit.cash(int(t.bonus)), UIColors.RED if int(t.bonus) > g.balance else UIColors.TEXT], [I18n.t("Até o fim do contrato"), BoxKit.cash(total)]]
	if renew:
		facts.push_front([I18n.t("Contrato de hoje"), I18n.t("%d%%, até %s") % [roundi(float(l.card(id).deal.cut) * 100.0), GameWorld.week_short(int(l.card(id).deal.until))]])
	var poster: MatchPoster = Kit.solo(l, id, I18n.t("Renovação"), BoxKit.weight(p.div), 0.34, not inner) if renew else _rough(id, 0.34, false)
	var tries := int(l.card(id).deal.get("tries", 3)) if renew else int(g._entry(id).tries)
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.ACT, Kit.says(Kit.boxer(l, id), I18n.t(said if said != "" else String(MOOD[face])))], [HubKit.ACT, _explained(rows)], [HubKit.ACT, DuelSheet.facts(facts)]]
	if tries <= 1:
		parts.append([HubKit.ACT, Kit.plain(I18n.t("Mais um não e a conversa acaba."), "Small", UIColors.ORANGE)])
	HubKit.arrange(c, parts)
	var blocked := int(t.bonus) > maxi(0, g.balance) or not renew and (g.stable.size() >= g.slots() or g.time_left < 1)
	var words := I18n.t("Fazer proposta")
	if not renew and g.time_left < 1:
		words = I18n.t("Sem tarde livre")
	elif int(t.bonus) > maxi(0, g.balance):
		words = I18n.t("Falta caixa")
	_foot([[I18n.t("Deixar correr") if renew and not inner else I18n.t("Voltar"), "GhostButton", func():
		if renew and not inner:
			g.let_run(id)
			_save()
			_home()
		else:
			close_page()], [words, "PrimaryButton", _propose.bind(d), blocked]])


func _propose(d: Dictionary) -> void:
	var id := int(d.id)
	var renew := bool(d.get("renew", false))
	var who := Kit.boxer(l, id)
	var got := g.renew(id, d.terms) if renew else g.propose(id, d.terms)
	match got:
		"sim":
			Sfx.play("stamp", -4.0)
			if renew:
				l.card(id).deal.erase("table")
				l.card(id).deal.erase("said")
			_save()
			stack = [["resultado", {"title": I18n.t("Contrato assinado"), "out": I18n.t("%s é da casa até %s.") % [who.name, GameWorld.week_short(int(l.card(id).deal.until))], "changes": [], "who": who}]]
			if not renew:
				tab = "agora"
		"fora":
			_save()
			stack = [["resultado", {"title": I18n.t("Não deu"), "out": I18n.t("%s vai cumprir o que falta e sair.") % who.name if renew else I18n.t("%s assinou com outro empresário.") % who.name, "changes": [], "who": who}]]
		_:
			d.said = "Quase. Melhora uma coisa e a gente fecha." if got == "quase" else "Não. Assim não dá."
			if renew:
				l.card(id).deal.said = d.said
			_save()
	scroll().scroll_vertical = 0
	refresh()


## Outro empresário pôs dinheiro na mesa de alguém da casa.
func _poach_page(c: VBoxContainer, x: Dictionary) -> void:
	var id := int(x.id)
	_who = id
	var p := l.pug(id)
	var k := l.card(id)
	var rival := g.agent_name(int(x.agent))
	var who := _other_face(rival)
	var left := clampf((int(k.deal.until) - g.w.week) / 52.0, 0.2, 3.0)
	var price := Purse.tidy(int(x.bonus) * (0.8 + left * 0.7))
	var v := UIKit.vbox(10)
	v.add_child(PosterLabel.make(I18n.t("Querem levar %s") % l.last_of(id), 46, UIColors.TEXT, 104.0))
	v.add_child(Kit.plain(I18n.t("%s ofereceu %s para tirar %s da sua casa. A conversa já aconteceu, e você foi o último a saber.") % [rival, BoxKit.cash(int(x.bonus)), p.first], "Body"))
	var rows := UIKit.vbox(0)
	var done := func(how: String, title: String, lines: Dictionary):
		var out := g.answer_poach(x, how)
		_save()
		stack = [["resultado", {"title": I18n.t(title), "out": I18n.t(String(lines[out])).format({"b": p.first, "r": rival}), "changes": [], "who": Kit.boxer(l, id) if out == "fica" else who}]]
		scroll().scroll_vertical = 0
		refresh()
	var cover := AnswerRow.make(I18n.t("Cobrir a oferta"), I18n.t("O mesmo dinheiro, na mesma semana."), done.bind("cobrir", "Cobrir a oferta", {"fica": "O dinheiro caiu no mesmo dia e o assunto acabou."}), [], BoxKit.cash(-int(x.bonus)), UIColors.RED)
	cover.disabled = int(x.bonus) > g.balance
	if cover.disabled:
		cover.modulate.a = 0.45
	rows.add_child(cover)
	rows.add_child(AnswerRow.make(I18n.t("Conversar"), I18n.t("Lembrar quem estava lá quando ninguém estava."), done.bind("conversar", "Conversar", {"fica": "{b} ficou. Disse que {r} nunca apareceu num treino.", "sai": "{b} já tinha assinado quando você chegou."}), [],
		I18n.t("Confiança %d") % roundi(k.trust), _tone(float(k.trust))))
	rows.add_child(AnswerRow.make(I18n.t("Vender o contrato"), I18n.t("Quem quer leva, e paga por isso."), done.bind("vender", "Vender o contrato", {"vendido": "{r} pagou à vista. {b} esvaziou o armário na mesma tarde.", "fica": ""}), [], "+ " + BoxKit.cash(price), UIColors.GREEN))
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(who, 0.34)], [HubKit.ACT, v], [HubKit.ACT, rows]])


# ---------------------------------------------------------------- a própria noite

func _night_page(c: VBoxContainer, d: Dictionary) -> void:
	if not g.show.is_empty():
		var deals: Array = []
		for b: Dictionary in l.bouts:
			if (g.show.deals as Array).has(int(b.id)):
				deals.append(b)
		var cover := CoverPoster.make(I18n.t("A sua noite"), "corner", "%s, %s" % [I18n.t(HALLS[int(g.show.hall)]), GameWorld.fight_date_text(int(g.show.week), false)])
		BoxKit.tall(cover, 0.34, false, 0.92)
		var sheet := UIKit.vbox(0)
		for b: Dictionary in deals:
			sheet.add_child(_offer_row(b, func(): open_page("camp", {"id": int(b.a)})))
			(sheet.get_child(-1) as PaperRow).under = I18n.t("contra %s") % l.last_of(int(b.a))
		HubKit.arrange(c, [[HubKit.LOOK, cover], [HubKit.ACT, PaperSheet.of(sheet, 12) if not deals.is_empty() else null], [HubKit.ACT, DuelSheet.facts([[I18n.t("Lugares"), str(int(Office.HALLS[int(g.show.hall)][1]))], [I18n.t("Ingresso"), BoxKit.cash(_ticket(int(g.show.hall)))]])]])
		_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])
		return
	var hall := clampi(int(d.get("hall", g.room - 1)), 0, maxi(0, g.room - 1))
	d.hall = hall
	if not d.has("ids"):
		d.ids = []
	var picked: Array = d.ids
	var cover := CoverPoster.make(I18n.t("A sua noite"), "corner", I18n.t(HALLS[hall]))
	BoxKit.tall(cover, 0.30, false, 0.92)
	var parts: Array = [[HubKit.LOOK, cover]]
	if g.room < 1:
		parts.append([HubKit.ACT, Kit.plain(I18n.t("Ninguém aluga um salão para quem atende na cozinha. Primeiro, um endereço."), "Body")])
		HubKit.arrange(c, parts)
		_foot([[I18n.t("Voltar"), "GhostButton", close_page], [I18n.t("Mudar de endereço"), "PrimaryButton", func(): open_page("endereco")]])
		return
	var h: Array = Office.HALLS[hall]
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Salão"), range(mini(g.room, HALLS.size())).map(func(i: int) -> Array: return [i, I18n.t(HALLS[i])]), hall, func(i: int):
		d.hall = i
		refresh()))
	rows.head(I18n.t("Quem luta"))
	var free: Array = []
	for id: int in g.stable:
		if g.bout_of(id).is_empty() and l.pug(id).ready <= g.w.week + 6:
			free.append(id)
			rows.add(OptionRow.pick(l.last_of(id), [[false, I18n.t("Fora")], [true, I18n.t("No cartaz")]], picked.has(id), func(on: bool):
				picked.erase(id)
				if on:
					picked.append(id)
				refresh()))
	for id: int in picked.duplicate():
		if not free.has(id):
			picked.erase(id)
	parts.append([HubKit.ACT, rows])
	var facts: Array = [[I18n.t("Aluguel do salão"), BoxKit.cash(int(h[2]))], [I18n.t("Lugares"), str(int(h[1]))], [I18n.t("Ingresso"), BoxKit.cash(_ticket(hall))], [I18n.t("Casa cheia rende"), BoxKit.cash(int(h[1]) * _ticket(hall)), UIColors.GREEN],
		[I18n.t("As bolsas"), I18n.t("Saem do seu caixa")], [I18n.t("Quando"), I18n.t("em %d semanas") % 6]]
	parts.append([HubKit.ACT, DuelSheet.facts(facts)])
	if free.size() < 2:
		parts.append([HubKit.ACT, Kit.plain(I18n.t("Uma noite precisa de pelo menos dois da casa sem luta marcada."), "Small", UIColors.ORANGE)])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Voltar"), "GhostButton", close_page], [I18n.t("Montar a noite"), "PrimaryButton", func():
		if g.time_left < 2:
			UIManager.toast(I18n.t("Montar uma noite leva duas tardes."))
			return
		if g.plan_show(hall, picked):
			_save()
			refresh()
		else:
			UIManager.toast(I18n.t("Não apareceu rival para todos. Tente outra semana.")), picked.size() < 2 or g.balance < int(h[2])]])


func _ticket(hall: int) -> int:
	return roundi(int(Office.HALLS[hall][3]) * (0.45 + 0.55 * Purse.local_rate(g.home)))


func _gate_page(c: VBoxContainer, x: Dictionary) -> void:
	var full := float(x.sold) / maxf(1.0, float(x.cap))
	var words := I18n.t("Casa lotada") if full > 0.94 else (I18n.t("Casa boa") if full > 0.55 else I18n.t("Cadeira vazia"))
	var cover := CoverPoster.make(words, "corner", "%s, %s" % [I18n.t(HALLS[int(x.hall)]), GameWorld.fight_date_text(int(x.week), false)])
	BoxKit.tall(cover, 0.38, true, 0.92)
	var rows: Array = [[I18n.t("Bilheteria"), BoxKit.cash(int(x.gate))], [I18n.t("Aluguel do salão"), BoxKit.cash(-int(x.cost))], [I18n.t("Sobrou antes das bolsas"), BoxKit.cash(int(x.gate) - int(x.cost))]]
	HubKit.arrange(c, [[HubKit.LOOK, cover], [HubKit.ACT, DuelSheet.facts([[I18n.t("Público"), I18n.t("%d de %d") % [int(x.sold), int(x.cap)], UIColors.GREEN if full > 0.8 else UIColors.TEXT], [I18n.t("Vitórias da casa"), I18n.t("%d de %d") % [int(x.wins), int(x.of)]]])],
		[HubKit.ACT, PaperSheet.of(PaperTable.make(I18n.t("A conta da noite"), [""], rows).bill())]])
	_foot([[I18n.t("Continuar"), "PrimaryButton", func():
		g.desk.erase(x)
		_save()
		_home()]])


# ---------------------------------------------------------------- ano

func _year_page(c: VBoxContainer, x: Dictionary) -> void:
	var y: Dictionary = x.sum
	var poster := Kit.person(_me_face(), 0.36)
	var facts: Array = [[I18n.t("Lutas da casa"), I18n.t("%d vitórias, %d derrotas") % [int(y.w), int(y.l)]], [I18n.t("Nocautes"), str(int(y.ko))], [I18n.t("Bolsas negociadas"), BoxKit.cash(int(y.money))],
		[I18n.t("Comissões"), BoxKit.cash(int(y.get("cut", 0))), UIColors.GREEN], [I18n.t("Despesas"), BoxKit.cash(int(y.get("life", 0)))], [I18n.t("Em caixa"), BoxKit.cash(g.balance), UIColors.RED if g.balance < 0 else UIColors.TEXT]]
	var rows: Array = []
	var mine := -1
	for it: Array in x.table:
		if int(it[0]) == Life.MINE:
			mine = rows.size()
		rows.append([g.agent_name(int(it[0])), str(roundi(it[1]))])
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, PosterLabel.make(I18n.t("O ano que passou"), 46, UIColors.TEXT, 104.0)], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, PaperSheet.of(PaperTable.make(I18n.t("Empresários do ano"), [I18n.t("Pontos")], rows).marks(mine))]])
	_foot([[I18n.t("Continuar"), "PrimaryButton", func():
		g.desk.erase(x)
		_save()
		_home()]])


# ---------------------------------------------------------------- escritório

func _room_tab(c: VBoxContainer) -> void:
	var facts: Array = [[I18n.t("Nome na praça"), _named()]]
	for it: Array in [["olho", "Olho para talento"], ["nego", "Negociação"], ["cuidado", "Cuidado com gente"], ["contatos", "Contatos"]]:
		facts.append([I18n.t(it[1]), I18n.t("%s de 10") % Kit.dec(float(g.skills[it[0]])), UIColors.GREEN if float(g.skills[it[0]]) >= 7.0 else UIColors.TEXT])
	var next := g.room + 1
	var lines: Array = [ProgrammeLine.make(I18n.t("Endereço"), I18n.t(ROOMS[g.room]), func(): open_page("endereco"), UIColors.GREEN if next < ROOMS.size() and g.balance >= int(Office.ROOMS[next][3]) * 2 else Color(0, 0, 0, 0)),
		ProgrammeLine.make(I18n.t("Equipe"), I18n.t("%d de %d") % [g.staff.size(), g.room * 2], func(): open_page("equipe")),
		ProgrammeLine.make(I18n.t("A sua noite"), I18n.t("Montar um card") if g.show.is_empty() else Kit.in_weeks(int(g.show.week) - g.w.week), func(): open_page("noite")),
		ProgrammeLine.make(I18n.t("Promotoras"), "", func(): open_page("promotoras")),
		ProgrammeLine.make(I18n.t("Metas"), I18n.t("%d de %d") % [g.goals.size(), Office.GOALS.size()], _goals),
		ProgrammeLine.make(I18n.t("Livro-caixa"), BoxKit.cash(g.balance), _ledger, UIColors.RED if g.balance < 0 else Color(0, 0, 0, 0)),
		ProgrammeLine.make(I18n.t("Diário"), "", func(): open_page("diario"))]
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(_me_face(), 0.34, true)], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, HubKit.index(lines)], [HubKit.LOOK, _month_bill()]])


## O que sai do caixa todo mês, tenha luta ou não.
func _month_bill() -> Control:
	var m := g.monthly()
	var bill: Array = []
	for it: Array in [["rent", "Aluguel"], ["wages", "Equipe"], ["allow", "Ajuda aos boxeadores"], ["coaches", "Treinadores"], ["living", "A sua vida"]]:
		if int(m[it[0]]) > 0:
			bill.append([I18n.t(it[1]), BoxKit.cash(-int(m[it[0]]))])
	bill.append([I18n.t("Por mês"), BoxKit.cash(-int(m.total))])
	return PaperSheet.of(PaperTable.make(I18n.t("As contas"), [""], bill).bill())


func _address_page(c: VBoxContainer) -> void:
	var v := UIKit.vbox(0)
	for i in ROOMS.size():
		var it: Array = Office.ROOMS[i]
		var words := Fmt.plural(int(it[1]), "boxeador", "boxeadores")
		if int(it[2]) > 0:
			words = I18n.t("%s, %s na equipe e aluguel de %s por mês.") % [words, str(i * 2), BoxKit.cash(int(it[2]))]
		else:
			words += "."
		var end := I18n.t("Você está aqui") if i == g.room else (BoxKit.cash(int(it[3])) if i > g.room else "")
		var r := AnswerRow.make(I18n.t(ROOMS[i]), words, func():
			UIManager.confirm(I18n.t("Mudar para %s?") % I18n.t(ROOMS[i]).to_lower(), BoxKit.cash(int(it[3])), I18n.t("Mudar"), func():
				if g.move_room():
					_save()
				refresh()), [], end, UIColors.GREEN if i == g.room else (UIColors.RED if i == g.room + 1 and g.balance < int(it[3]) else Color(0, 0, 0, 0)))
		r.disabled = i != g.room + 1 or g.balance < int(it[3])
		if r.disabled and i != g.room:
			r.modulate.a = 0.45
		v.add_child(r)
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(_me_face(), 0.34, false)], [HubKit.ACT, PosterLabel.make(I18n.t("Endereço"), 46, UIColors.TEXT, 104.0)], [HubKit.ACT, v]])
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


func _crew_page(c: VBoxContainer) -> void:
	var desks := g.room * 2
	var v := UIKit.vbox(0)
	for role: String in Office.STAFF:
		var it: Array = CREW[role]
		if g.staff.has(role):
			var who: Dictionary = g.staff[role]
			v.add_child(AnswerRow.make("%s %s" % [who.first, who.last], "%s, %s. %s" % [I18n.t(it[1] if who.fem else it[0]), I18n.t(CRAFT[int(who.level)]).to_lower(), I18n.t(it[2])], func():
				UIManager.confirm(I18n.t("Dispensar %s?") % who.first, I18n.t("Sai da folha deste mês."), I18n.t("Dispensar"), func():
					g.dismiss(role)
					_save()
					refresh()), [], I18n.t("%s por mês") % BoxKit.cash(int(who.pay)), UIColors.GREEN))
			continue
		var r := AnswerRow.make(I18n.t(it[0]), I18n.t(it[2]), func():
			if g.hire(role):
				_save()
				var got: Dictionary = g.staff[role]
				UIManager.toast(I18n.t("%s começa amanhã.") % got.first)
			refresh(), [], I18n.t("perto de %s por mês") % BoxKit.cash(roundi(int(Office.STAFF[role]) * (0.5 + 0.5 * Purse.local_rate(g.home)) / 50.0) * 50))
		r.disabled = g.staff.size() >= desks
		if r.disabled:
			r.modulate.a = 0.45
		v.add_child(r)
	var head := UIKit.vbox(4)
	head.add_child(PosterLabel.make(I18n.t("Equipe"), 46, UIColors.TEXT, 104.0))
	head.add_child(Kit.plain(I18n.t("Na cozinha de casa não cabe ninguém.") if desks == 0 else I18n.t("%d de %d mesas ocupadas.") % [g.staff.size(), desks], "Section"))
	HubKit.arrange(c, [[HubKit.LOOK, head], [HubKit.LOOK, v], [HubKit.ACT, _month_bill()]])
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


## Com quem dá para contar do outro lado da mesa.
func _ties_page(c: VBoxContainer) -> void:
	var all: Array = range(Atlas.HOUSES.size())
	all.sort_custom(func(x: int, y: int) -> bool: return float(g.ties[x]) > float(g.ties[y]))
	var sheet := UIKit.vbox(0)
	for i: int in all:
		var h: Array = Atlas.HOUSES[i]
		var r := Kit.person_row(Kit.boss(i))
		r.title = String(h[Atlas.H_NAME])
		r.under = "%s, %s" % [h[Atlas.H_BOSS], Kit.nation(h[Atlas.H_NATION])]
		r.side = str(roundi(g.ties[i]))
		r.level = clampf(float(g.ties[i]) / 100.0, 0.0, 1.0)
		sheet.add_child(r)
	HubKit.arrange(c, [[HubKit.ACT, PosterLabel.make(I18n.t("Promotoras"), 46, UIColors.TEXT, 104.0)], [HubKit.ACT, Kit.plain(I18n.t("Quem confia em você paga melhor e liga primeiro."), "Body")], [HubKit.LOOK, PaperSheet.of(sheet, 12)]])
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


func _goals() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Metas"), "Title"))
	var done: Array = []
	var ahead: Array = []
	for key: String in Office.GOALS:
		if g.goals.has(key):
			done.append([I18n.t(Kit.GOALS[key]), GameWorld.week_short(int(g.goals[key]))])
		else:
			ahead.append([I18n.t(Kit.GOALS[key]), ""])
	if not done.is_empty():
		v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Já aconteceu"), [""], done).versus()))
	if not ahead.is_empty():
		v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Falta"), [""], ahead).versus()))
	UIManager.show_modal(v, true)
