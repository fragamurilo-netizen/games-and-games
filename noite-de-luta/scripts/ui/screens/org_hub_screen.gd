extends BaseScreen
const MenuKit := preload("res://scripts/ui/career_menu.gd")
const Desk := preload("res://scripts/ui/season_desk.gd")
var _desk_open := false
var _desk_goal := ""
var _desk_event := -1
const FeaturedArt := preload("res://scripts/ui/components/featured_event_art.gd")
const Secretary := preload("res://scripts/ui/assistant_link.gd")
## Início do presidente: o painel da semana. Em cima, a organização (caixa com tendência,
## prestígio e os números); depois a noite desta semana ou a próxima, o que espera decisão (a
## caixa de entrada), a agenda, os campeões numa faixa e as notícias. O botão principal leva à
## noite de luta (se ela é nesta semana) ou fecha a semana.

const HATS := {"carreira":"Perfil da semana", "cinturao": "Cinturão", "resultado": "Resultado", "organizacao": "Sua organização", "aposentadoria": "Aposentadoria",
	"marco": "Marco", "olheiro": "Olheiros", "mercado": "Mercado", "rivalidade": "Rivalidade", "tv": "Contrato de TV", "premio": "Prêmios",
	"hall": "Hall da Fama", "categoria": "Categoria", "visual": "Visual", "meta": "Temporada", "apoio": "Sócios", "conquista": "Conquista",
	"noite": "A noite", "circuito": "Pelo mundo", "anuncio": "Luta marcada", "ranking": "Ranking", "baixa": "Fora da luta", "vida": "Vida", "contrato": "Contrato"}

## Conta as montagens do Início (a parte de baixo que chega depois confere se ainda é a dela).
var _gen := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Início"


func on_show() -> void:
	super.on_show()
	var w := world()
	if w != null:
		(func(): SeasonKit.board_event(w, refresh)).call_deferred()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	TutorialKit.sync(w)
	Inbox.scan(w)
	screen_subtitle = (Org.president(w) + " · " if Org.real_presidency(w) else I18n.t("Semana de ")) + GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	_gen += 1
	c.add_theme_constant_override(&"separation", UITokens.S2)
	var t := w.user_team()
	var champs := 0
	for div: String in w.champions:
		if int(w.champions[div]) >= 0:
			champs += 1
	var ups_all := Org.upcoming_events(w)
	var tv := String({"aberta": "Aberta", "cabo": "Assinatura", "streaming": "Streaming"}.get(String(w.tv.get("partner", "")), "Sem contrato"))
	# Primeiro o que a semana pede: a noite de hoje (ou a próxima), o passo do guia e o que espera
	# decisão. A organização, a temporada e o mundo vêm depois.
	var night := Org.night_this_week(w)
	var hero := 0
	var ups := ups_all.filter(func(e: FightEvent) -> bool: return e != night)
	if night != null:
		c.add_child(_night_card(w, night))
		hero = 1
	elif not ups.is_empty():
		var nx: FightEvent = ups[0]
		var nid0 := nx.id
		var gap := nx.week - w.week
		var when := I18n.t("Próxima semana") if gap == 1 else (I18n.t("Em %d sem.") % gap if gap > 1 else "")
		c.add_child(NightHero.make(w, nx, I18n.t("Próxima noite"), when, func(): UIManager.push("org_event", {"id": nid0})))
		hero = 1
	var guide := TutorialKit.hub_card(w, refresh)
	if guide != null:
		c.add_child(guide)
	c.add_child(Desk.shortcut(w, _toggle_desk, _desk_open))
	if _desk_open:
		var desk := Desk.new()
		c.add_child(desk)
		desk.setup(w, _refresh_desk, _desk_goal, _desk_event)
	var reserved := 0
	for div: String in Org.Eliminators.entries(w):
		if Org.Eliminators.priority(w, div) >= 0 and Org.title_booked(w, div) == null:
			reserved += 1
	var queue := Fmt.plural(reserved, "desafiante à espera", "desafiantes à espera") if reserved > 0 else "Eliminatórias e títulos"
	# As pendências mantêm a prioridade da caixa de entrada.
	c.add_child(InboxKit.todo_block(w, refresh, 3))
	for div: String in w.champions:
		if not Promotions.has_division(w, div):
			continue
		var vacancy := Org.vacancy(w, div)
		var holder := w.fighter(int(w.champions[div]))
		var alert := ""
		var reason := ""
		if not vacancy.is_empty() and w.week - int(vacancy.fim_w) <= 4:
			alert = I18n.t("Cinturão vago")
			reason = Org.vacancy_text(w, div)
		elif holder != null and holder.bout_id < 0 and w.week - holder.last_fight_week >= 53:
			alert = I18n.t("Risco de perder o cinturão")
			reason = "%s · %s" % [holder.display_name(), I18n.t("Marque uma luta antes de %s") % GameWorld.week_short(holder.last_fight_week + 61)]
		if alert != "":
			c.add_child(UIKit.menu_row("belt", "%s · %s" % [Matchmaker.division_short(div), alert], reason, UIManager.push.bind("org", {"div":div})))
	var links := [["belt", I18n.t("Divisões"), UIManager.push.bind("org", {"tab":"divisoes"}), queue, reserved]]
	if w.plays_ufc():
		links.append(["users", I18n.t("Elenco UFC"), UIManager.push.bind("ufc_roster", {"career":true})])
		if Promotions.expanded(w):
			links.append(["search", I18n.t("Mercado UFC"), UIManager.push.bind("talentos", {"ufc":true})])
			links.append(["star", I18n.t("Promessas reais"), UIManager.push.bind("talentos", {"view":"ufc", "focus":"real"})])
			links.append(["medal", I18n.t("Lendas"), UIManager.push.bind("talentos", {"view":"ufc", "focus":"legends"})])
	links.append(["globe", I18n.t("Circuito mundial"), UIManager.push.bind("circuito")])
	links.append(["play", I18n.t("CagePulse TV"), UIManager.push.bind("highlights")])
	c.add_child(MenuKit.grid(links, content_width()))
	c.add_child(Secretary.make(w))
	# 3.35: no celular o que fica abaixo da dobra (cenário, identidade, temporada, agenda, campeões,
	# notícias) chega no quadro seguinte; o toque que abriu o Início responde com metade da montagem.
	var lower := _lower.bind(w, t, c, ups_all, ups, hero, night, champs, tv)
	if UILayout.columns_for(content_width(), 2) <= 1 and int(get_meta(&"scroll_y", 0)) <= 200:
		_later(c, lower, _gen)
	else:
		lower.call()
		columnize(c, 0, 2, hero)
	SeasonKit.celebrate(w)
	DashKit.scenario_end(w)
	var foot := footer()
	var urgent := FightWeek.pending(w, night) if night != null else []
	if not urgent.is_empty():
		var first: Dictionary = urgent[0]
		foot.add_child(UIKit.button("Resolver problemas (%d)" % urgent.size(), "PrimaryButton", func(): WeekKit.open_incident(w, first, refresh)))
	elif night != null:
		var nid := night.id
		foot.add_child(UIKit.button("Ir para a noite", "PrimaryButton", func(): UIManager.push("night", {"id": nid})))
	else:
		var adv := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		if guide != null:
			foot.add_child(adv)
		else:
			var arow := UIKit.hbox(UITokens.S2)
			var skip := UIKit.button("Adiantar", "GhostButton", func(): DashKit.close_week(self, true), "skip")
			skip.custom_minimum_size.y = 76
			skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			skip.size_flags_stretch_ratio = 0.6
			arow.add_child(skip)
			adv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			arow.add_child(adv)
			foot.add_child(arow)



## A parte de baixo do Início (ver refresh).
func _lower(w: GameWorld, t: Team, c: VBoxContainer, ups_all: Array, ups: Array, hero: int, night: FightEvent, champs: int, tv: String) -> void:
	preload("res://scripts/ui/components/spotlight.gd").hub(w,c)
	var scn := DashKit.scenario_card(w)
	if scn != null:
		c.add_child(scn)
	c.add_child(DashKit.identity(w, t, Org.president(w) + " · " + DataDB.nation_name(t.nation), "Prestígio", [
		[str(ups_all.size()), "Noites marcadas"], ["%d/%d" % [champs, w.champions.size()], "Campeões"], [tv, "TV"]], intro_pending))
	var season := SeasonKit.hub_card(w, intro_pending)
	if season != null:
		c.add_child(season)
	var ag := DashKit.agenda(w, _agenda(w, ups, hero == 1 and night == null), 7)
	if ag != null:
		c.add_child(ag)
	c.add_child(_champions_strip(w))
	OrgKit.awards_banner(w, c)
	OrgKit.followed_section(w, c)
	c.add_child(FeaturedArt.heading(DashKit.combate_card(w), I18n.t("Combate")))
	var nb := UIKit.vbox(UITokens.S1)
	DashKit.news(w, nb, HATS)
	c.add_child(FeaturedArt.heading(nb, I18n.t("Notícias")))


func _later(c: Control, build: Callable, gen: int) -> void:
	await get_tree().process_frame
	# Outra montagem no meio do caminho (refresh de novo): a parte de baixo antiga não entra.
	if gen == _gen and is_instance_valid(c) and not c.is_queued_for_deletion():
		build.call()

func _night_card(w: GameWorld, ev: FightEvent) -> Control:
	return NightHero.make(w, ev, I18n.t("Noite de luta"), I18n.t("Hoje"), func(): UIManager.push("org_event", {"id": ev.id}))


func _night_body(w: GameWorld, ev: FightEvent, card: VBoxContainer) -> void:
	var head := UIKit.hbox(8)
	var k := UIKit.kicker("Noite de luta")
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	head.add_child(UIKit.live_tag(I18n.t("Hoje")))
	card.add_child(head)
	var nm := UIKit.label(RealOrgs.title_of(w, ev), "Title")
	card.add_child(UIKit.fit_font(nm, UITokens.F_SECTION))
	var lst := Org.event_bouts(w, ev)
	var done := lst.filter(func(b: Bout) -> bool: return b.status == "feita").size()
	card.add_child(UIKit.label("%s · %s" % [GameWorld.fight_date_text(ev.week), ev.city], "Small", true))
	if not lst.is_empty():
		var progress := UIKit.hbox(4)
		for i in lst.size():
			var bar := ColorRect.new()
			bar.custom_minimum_size.y = 7
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.color = UIColors.GREEN if i < done else (UIColors.INK_ACCENT if i == done else UIColors.INK_LINE)
			progress.add_child(bar)
		card.add_child(progress)
		card.add_child(UIKit.kicker(I18n.t("%d de %d lutas feitas") % [done, lst.size()], UIColors.ON_INK_MUTED))
	if not lst.is_empty():
		var main: Bout = lst.back()
		card.add_child(FightKit.faceoff(w, w.fighter(main.a), w.fighter(main.b), 200 if UILayout.viewport.y >= 1200 else 128, true, false, ArenaArt.fight(main) == ArenaArt.Scene.TITLE))
		if main.title:
			card.add_child(UIKit.colored("Valendo o cinturão dos %s" % Matchmaker.division_name(main.division, true), UIColors.GOLD, "Small"))
		elif main.interim:
			card.add_child(UIKit.colored("Valendo o cinturão interino dos %s" % Matchmaker.division_name(main.division, true), UIColors.GOLD, "Small"))
		var hv := Hype.event_value(w, ev)
		var hb := HeatBar.new()
		hb.bar_h = 8.0
		hb.marker = false
		Anim.grow(hb, "value", hv, 0.6, 0.1)
		card.add_child(hb)
		card.add_child(EventKit.hype_tag(hv, true))
	else:
		card.add_child(UIKit.colored("O card está vazio: a noite vai ser cancelada se ninguém lutar.", UIColors.RED, "Small", true))


## As próximas noites (menos a que já está em destaque), a venda de ingressos, o fim do contrato
## de TV e a virada do ano.
func _agenda(w: GameWorld, ups: Array, skip_first: bool) -> Array:
	var items: Array = []
	var k := 0
	for ev: FightEvent in ups:
		var id := ev.id
		k += 1
		var lock := ev.week - Venue.LOCK_WEEKS
		if lock > w.week and k <= 2:
			items.append({"week": lock, "title": "Ingressos da %s à venda" % RealOrgs.title_of(w, ev), "text": "Sede e arena travam: %s, %s" % [ev.city, Venue.type_name(ev).to_lower()],
				"cb": func(): UIManager.push("venue", {"id": id})})
		if skip_first and k == 1:
			continue
		if k > 5:
			continue
		var n := Org.event_bouts(w, ev).size()
		var belt := Card.has_belt(w, ev)
		items.append({"week": ev.week, "title": RealOrgs.title_of(w, ev), "text": "%s · %d de %d lutas%s" % [ev.city, n, ev.slots, " · hype %d" % int(round(Hype.event_value(w, ev))) if n > 0 else ""],
			"color": UIColors.GOLD if belt else Color(0, 0, 0, 0), "cb": func(): UIManager.push("org_event", {"id": id})})
	var until := int(w.tv.get("until", 0))
	if until > w.week and until - w.week <= 16:
		items.append({"week": until, "title": "Fim do contrato de TV", "text": "%s · as propostas chegam %d semanas antes" % [String(TVDeal.partner_of(w).get("name", "")), TVDeal.NOTICE],
			"cb": func(): UIManager.push("tv")})
	var aw := DashKit.awards_week(w)
	if aw >= 0:
		items.append({"week": aw, "title": "Noite de gala de %d" % w.year(), "text": "Prêmios do ano, balanço das metas e metas novas", "color": UIColors.GOLD,
			"cb": func(): UIManager.push("season")})
	return items


## Os campeões da liga, categoria por categoria: quando defendem, quem está fora e o que vagou.
func _champions_strip(w: GameWorld) -> Control:
	var tiles: Array = []
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var f := w.fighter(int(w.champions.get(div, -1)))
		var tag := Matchmaker.division_short(div)
		if f == null:
			var tb := Org.title_booked(w, div)
			tiles.append(DashKit.fighter_tile(w, null, tag, Color(0, 0, 0, 0), "Disputa " + DashKit.short_when(w, tb.week) if tb != null else "Sem disputa",
				UIColors.TEXT if tb != null else UIColors.RED, func(): UIManager.switch_area("titles")))
			continue
		var fid := f.id
		var line := "Sem luta"
		var col := UIColors.MUTED
		var b := w.bout(f.bout_id)
		var out := Titles.champion_out(w, div)
		if b != null and b.status == "marcada" and b.has(fid):
			var defending := b.title and not b.interim and b.division == div
			line = I18n.t("Defende %s" if defending else "Luta %s") % DashKit.short_when(w, b.week)
			col = UIColors.TEXT
		elif out != "":
			line = "Fora de combate"
			col = UIColors.RED
		elif Titles.interim_of(w, div) != null:
			line = "Falta unificar"
			col = UIColors.ORANGE
		tiles.append(FeaturedArt.champion(w, f, tag, line, col, func(): UIManager.push("fighter", {"id": fid})))
	return FeaturedArt.heading(DashKit.strip("Campeões", tiles, "Cinturões", func(): UIManager.switch_area("titles")), I18n.t("Campeões"))

func _toggle_desk() -> void:
	_desk_open = not _desk_open
	refresh()


func _refresh_desk(goal: String, event_id: int) -> void:
	_desk_goal = goal
	_desk_event = event_id
	refresh()
