class_name CareerKit
extends RefCounted
## Peças da ficha e da academia que vieram com a 1.22: saúde, reputação, o jeito único do
## lutador, contrato com a organização, peso e dieta, diário dos atributos, notas das lutas,
## rivalidades encerradas, passagens por equipes, ex-atletas e a comissão técnica.


## O título da folha e, na ponta, a situação em uma palavra (em cor só quando a cor avisa alguma coisa).
static func _head(card: VBoxContainer, title: String, tag: String = "", tag_color: Color = UIColors.MUTED, state: int = 0) -> void:
	card.add_child(UIKit.label(title, "Section", true))
	if tag != "":
		card.add_child(UIKit.colored(tag, tag_color if state < 0 or tag_color == UIColors.GOLD else UIColors.TEXT, "H3", true))


## A saúde em uma palavra: [texto, cor], ou vazio quando não há o que contar (as mesmas contas do cartão).
static func health_word(w: GameWorld, f: Fighter) -> Array:
	if not f.injury.is_empty():
		return [I18n.t("Fora por %s") % Fmt.plural(int(f.injury.get("weeks", 1)), "semana", "semanas"), UIColors.RED]
	if int(f.dope.get("left", 0)) > 0 or f.suspension > 0:
		return ["Suspensa" if f.is_female() else "Suspenso", UIColors.ORANGE]
	if Health.relapse_text(w, f) != "" or Doping.status_text(w, f) != "":
		return [I18n.t("Exige cuidado"), UIColors.ORANGE]
	var kos := Health.recent_kos(w, f)
	if kos > 0:
		return [I18n.t("%s em 18 meses") % Fmt.plural(kos, "nocaute", "nocautes"), UIColors.ORANGE if kos >= 2 else Color(0, 0, 0, 0)]
	if f.sequelae.is_empty() and f.inj_log.is_empty():
		return []
	return [I18n.t("Com sequelas") if not f.sequelae.is_empty() else I18n.t("Inteira" if f.is_female() else "Inteiro"), Color(0, 0, 0, 0)]


## Com quem ele tem contrato, em poucas palavras.
static func deal_word(w: GameWorld, f: Fighter) -> String:
	var org := ""
	var left := -1
	if Leagues.signed(f) and f.is_pro():
		org = Leagues.name_of(Leagues.org_of(f))
		left = int(f.league.get("n", 0))
	elif Rival.signed(f) and not w.rival.is_empty():
		org = Rival.name(w)
	elif Reality.busy(f):
		org = Reality.SHOW
	elif Promotions.ready(w) and Promotions.on_roster(w, f):
		org = Promotions.top_name()
		left = int(f.promo.get("n", 0))
	elif Houses.of(w, f) != "":
		org = Houses.name_of(Houses.of(w, f))
		left = Houses.contract_left(f)
	if org == "":
		var wait := int(w.sign_block.get(f.id, 0))
		return I18n.t("Livre no mercado") if w.is_president() or wait <= w.week else I18n.t("Ouve proposta em %s") % GameWorld.week_short(wait)
	return org if left < 0 else "%s, %s" % [org, Fmt.plural(maxi(0, left), "luta", "lutas")]


# --- Saúde -----------------------------------------------------------------------------------

## Lesão e tratamento, recaída, suspensões, nocautes recentes e sequelas.
## Saúde na ficha. 1.75: o lutador inteiro, sem lesão, suspensão, doping, nocaute recente nem
## histórico, não ganha cartão (só repetia a linha de situação do topo da ficha): devolve null.
static func health_card(w: GameWorld, f: Fighter) -> Control:
	if f.injury.is_empty() and int(f.dope.get("left", 0)) <= 0 and f.suspension <= 0 and Health.relapse_text(w, f) == "" \
			and Doping.status_text(w, f) == "" and Health.recent_kos(w, f) <= 0 and f.sequelae.is_empty() and f.inj_log.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	var tag := "Machucada" if f.is_female() else "Machucado"
	var tag_c := UIColors.RED
	if f.injury.is_empty():
		if int(f.dope.get("left", 0)) > 0 or f.suspension > 0:
			tag = "Suspensa" if f.is_female() else "Suspenso"
			tag_c = UIColors.ORANGE
		else:
			tag = "Saudável"
			tag_c = UIColors.GREEN
	_head(card, "Saúde", tag, tag_c, 1 if tag_c == UIColors.GREEN else -1)
	if not f.injury.is_empty():
		var inj := f.injury
		card.add_child(UIKit.kv(String(inj.get("name", "Lesão")), Fmt.plural(int(inj.get("weeks", 1)), "semana", "semanas") + " fora", UIColors.RED))
		var tr := String(inj.get("tr", ""))
		if tr == "":
			card.add_child(UIKit.colored("Esperando a decisão do tratamento.", UIColors.GOLD, "Small", true))
		else:
			card.add_child(UIKit.kv("Tratamento", Health.treat_name(tr)))
	var rel := Health.relapse_text(w, f)
	if rel != "":
		card.add_child(UIKit.kv("Recaída", rel.trim_prefix("risco de recaída "), UIColors.ORANGE))
	if f.suspension > 0:
		card.add_child(UIKit.kv("Suspensão médica", Fmt.plural(f.suspension, "semana", "semanas"), UIColors.ORANGE))
	var dt := Doping.status_text(w, f)
	if dt != "":
		card.add_child(UIKit.colored(dt, UIColors.RED, "Small", true))
	var kos := Health.recent_kos(w, f)
	if kos > 0:
		card.add_child(UIKit.kv("Nocautes sofridos em 18 meses", str(kos), UIColors.RED if kos >= 2 else UIColors.TEXT))
	if not f.sequelae.is_empty():
		var parts: Array = []
		for s: Dictionary in f.sequelae:
			var nm := Health.part_name(String(s.get("p", ""))).to_lower()
			if not parts.has(nm):
				parts.append(nm)
		card.add_child(UIKit.kv("Sequelas", ", ".join(parts), UIColors.ORANGE))
	if not f.inj_log.is_empty():
		var last: Array = f.inj_log.back()
		card.add_child(UIKit.kv("Lesões na carreira", "%d · última: %s" % [f.inj_log.size(), String(last[1]).to_lower()]))
	return UIKit.card_panel(card)


# --- Reputação e jeito -----------------------------------------------------------------------

static func repute_card(w: GameWorld, f: Fighter) -> Control:
	Repute.ensure(f)
	var card := UIKit.card("Card", UITokens.S2)
	_head(card, "Reputação")
	for it: Array in [["Com o público", Repute.image_label(f), (f.image + 100.0) * 0.5], ["No meio da luta", Repute.respect_label(f), f.respect]]:
		var v := UIKit.vbox(6)
		v.add_child(UIKit.kv(String(it[0]), String(it[1])))
		v.add_child(UIKit.meter(float(it[2])))
		card.add_child(v)
	var sk := Repute.sponsor_k(f)
	if absf(sk - 1.0) >= 0.05:
		card.add_child(UIKit.kv("Patrocínio", "%+d%%" % int(round((sk - 1.0) * 100.0)), UIColors.GREEN if sk > 1.0 else UIColors.RED))
	return UIKit.card_panel(card)


## Jeito na encarada e comemoração (vão no cartão da noite de luta).
static func signature_rows(f: Fighter) -> Array:
	return [UIKit.kv("Na encarada", Signature.habit(f)), UIKit.kv("Comemoração", Signature.celebration(f))]


# --- Organização -----------------------------------------------------------------------------

## Contrato com o UFC ou o caminho até ele.
static func promo_card(w: GameWorld, f: Fighter) -> Control:
	if Leagues.signed(f) and f.is_pro():
		return league_card(w, f)
	if Rival.signed(f) and not f.retired and not w.rival.is_empty():
		# Na liga rival do presidente (Rival): fora do ranking até o contrato acabar.
		var rc := UIKit.card("Card", UITokens.S1)
		_head(rc, Rival.name(w), "Contrato", UIColors.RED, -1)
		rc.add_child(UIKit.kv("Volta a poder lutar na %s" % w.league_short(), GameWorld.week_text(int(f.promo["rv"]))))
		if f.promo.has("rvo"):
			rc.add_child(UIKit.label("Saiu da %s atrás de luvas e bolsas maiores." % w.league_short(), "Small", true))
		return UIKit.card_panel(rc)
	if Reality.busy(f) and not f.retired:
		# No reality do presidente (Reality): só luta nos episódios e na final.
		var rs := Reality.season(w)
		var xc := UIKit.card("Card", UITokens.S1)
		var coach := f.promo.has("rc")
		_head(xc, "%s %d" % [Reality.SHOW, int(rs.get("n", 0))], "Técnico" if coach else "Na casa", UIColors.RED)
		if coach:
			xc.add_child(UIKit.label("Comanda um dos times e enfrenta o outro técnico na noite da final.", "Small", true))
		else:
			xc.add_child(UIKit.kv("Rodada", Reality.round_name(int(rs.get("round", 16)))))
			xc.add_child(UIKit.label("Quem vence a final ganha lugar na liga.", "Small", true))
		return UIKit.card_panel(xc)
	if not Promotions.ready(w) or not f.is_pro() or f.retired:
		return null
	var card := UIKit.card("Card", UITokens.S1)
	if f.promo.has("rsw"):
		card.add_child(UIKit.kv("Reality", "Venceu %s %d" % [Reality.SHOW, int(f.promo["rsw"])], UIColors.GOLD))
	var top := Promotions.top_name()
	if Promotions.on_roster(w, f):
		_head(card, top, "Elenco", UIColors.GREEN, 1)
		card.add_child(UIKit.kv("Contrato", Fmt.plural(maxi(0, int(f.promo.get("n", 0))), "luta restante", "lutas restantes")))
		var how: String = {"ranking": "em alta no ranking", "cinturao": "campeão continental",
			"dwcs": "Contender Series", "presidente": I18n.t("convite da presidência"), "retorno": I18n.t("nova passagem"),
			"reality": I18n.t("reality"), "olheiro": I18n.t("avaliação dos olheiros"), "substituto": "substituto de última hora", "estreia": "venceu na estreia"}.get(String(f.promo.get("how", "")), "")
		if how != "":
			card.add_child(UIKit.kv("Como chegou", how))
		var l := Promotions.ufc_losses(f)
		if l > 0:
			card.add_child(UIKit.kv("Derrotas seguidas", str(l), UIColors.RED if l >= Promotions.CUT_STREAK else UIColors.ORANGE))
		return UIKit.card_panel(card)
	if Houses.of(w, f) != "":
		return _house_card(w, f, card, top)
	var confed := Promotions.circuit_of(f)
	_head(card, "Fora do %s" % top)
	card.add_child(UIKit.kv("Circuito", Promotions.circuit_name(confed)))
	var cc := Promotions.cont_champ(w, confed, f.division)
	if cc != null and cc.id == f.id:
		card.add_child(UIKit.colored("%s do circuito: o %s está de olho." % ["Campeã" if f.is_female() else "Campeão", top], UIColors.GOLD, "Small", true))
	elif Promotions.dwcs_eligible(w, f):
		card.add_child(UIKit.label("Pode ser chamado para o Contender Series (agosto e setembro).", "Small", true))
	if f.promo.has("ex"):
		card.add_child(UIKit.kv("Saiu do %s" % top, String(f.promo.get("why", ""))))
	return UIKit.card_panel(card)


## Contrato com uma organização fora do UFC (3.65.0, ver Houses): lutas, posto na casa e porta de saída.
static func _house_card(w: GameWorld, f: Fighter, card: VBoxContainer, top: String) -> Control:
	var code := Houses.of(w, f)
	var place := Houses.rank_of(w, f)
	var interim := Houses.interim(w, code, f.division) == f
	var tag := I18n.t("Elenco")
	if place == 0:
		tag = I18n.t("Campeã" if f.is_female() else "Campeão")
	elif interim:
		tag = I18n.t("Interina" if f.is_female() else "Interino")
	elif place > 0:
		tag = I18n.t("%dº do ranking") % place
	_head(card, Houses.name_of(code), tag, UIColors.GOLD if place == 0 or interim else UIColors.GREEN, 0 if place == 0 or interim else 1)
	card.add_child(UIKit.kv("Contrato", Fmt.plural(maxi(0, Houses.contract_left(f)), "luta restante", "lutas restantes")))
	if place == 0 or interim:
		var r := Houses.reign_of(w, code, f.division, interim)
		card.add_child(UIKit.kv("Defesas", str(int(r.get("d", 0)))))
	card.add_child(UIKit.kv("Saída para o %s" % top, I18n.t("Livre" if Houses.can_leave(w, f) else "No fim do contrato")))
	if f.promo.has("ex"):
		card.add_child(UIKit.kv("Saiu do %s" % top, String(f.promo.get("why", ""))))
	return UIKit.card_panel(card)


## Contrato com uma liga rival (VFL ou Zenith): lutas, bolsa, cinturão e a temporada.
static func league_card(w: GameWorld, f: Fighter) -> Control:
	var o := Leagues.org_of(f)
	var card := UIKit.card("Card", UITokens.S1)
	var ch := Leagues.champion(w, o, f.division)
	var champion := ch != null and ch.id == f.id
	_head(card, Leagues.name_of(o), ("Campeã" if f.is_female() else "Campeão") if champion else "Elenco", UIColors.GOLD if champion else UIColors.GREEN, 0 if champion else 1)
	card.add_child(UIKit.kv("Contrato", Fmt.plural(maxi(0, int(f.league.get("n", 0))), "luta restante", "lutas restantes")))
	card.add_child(UIKit.kv("Bolsa por luta", Fmt.money(float(f.league.get("pay", 0.0)))))
	if o == "vfl":
		var s := Leagues.season(w)
		var br: Dictionary = (s.get("b", {}) as Dictionary).get(f.division, {})
		if not br.is_empty():
			var alive := Leagues._alive(br)
			var txt := "Fora do mata-mata"
			if int(br.get("ch", -1)) == f.id:
				txt = "Campeão da temporada" if not f.is_female() else "Campeã da temporada"
			elif alive.has(f.id):
				txt = "Vivo na temporada %d" % int(s.get("y", w.year())) if not f.is_female() else "Viva na temporada %d" % int(s.get("y", w.year()))
			card.add_child(UIKit.kv("Temporada", txt, UIColors.GOLD if alive.has(f.id) else UIColors.TEXT))
	elif ch != null and ch.id != f.id:
		card.add_child(UIKit.kv("Cinturão", ch.display_name()))
	return UIKit.card_panel(card)


## Redes e dinheiro: seguidores, publis, quanto ganhou e os últimos posts.
static func social_money_card(w: GameWorld, f: Fighter) -> Control:
	if not f.is_pro():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	_head(card, "Redes e dinheiro", Social.handle(f), UIColors.MUTED)
	card.add_child(UIKit.kv("Seguidores", Social.followers_text(f)))
	var pb := Social.publi(f)
	if pb > 0.0:
		card.add_child(UIKit.kv("Publis", "%s por semana" % Fmt.money(pb), UIColors.GREEN))
	card.add_child(UIKit.kv("Ganhou na carreira", Fmt.money(Fortuna.career_total(f))))
	var y := Fortuna.year_total(f, w.year())
	if y > 0.0:
		card.add_child(UIKit.kv("Em %d" % w.year(), Fmt.money(y)))
	if float(f.earn.get("big", 0.0)) > 0.0:
		card.add_child(UIKit.kv("Maior contrato", Fmt.money(float(f.earn["big"]))))
	if not f.retired:
		if Fortuna.broke(f):
			card.add_child(UIKit.colored("Precisa lutar para pagar as contas.", UIColors.ORANGE, "Small", true))
		elif Fortuna.rich(f):
			card.add_child(UIKit.colored("Fez a vida: não precisa mais lutar por dinheiro.", UIColors.GOLD, "Small", true))
	var posts: Array = Social.feed(w).filter(func(p: Dictionary) -> bool: return int(p["f"]) == f.id)
	for p: Dictionary in posts.slice(maxi(0, posts.size() - 2)):
		card.add_child(UIKit.label("\"%s\"" % String(p["t"]), "Small", true))
	return UIKit.card_panel(card)


# --- Peso e dieta ----------------------------------------------------------------------------

static func diet_card(w: GameWorld, f: Fighter, on_change: Callable) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var c := WeightPlan.cut_for(f, f.division)
	_head(card, "Peso e dieta", WeightPlan.cut_label(c), WeightPlan.cut_color(c), -1 if WeightPlan.cut_color(c) in [UIColors.RED, UIColors.ORANGE] else 1)
	card.add_child(UIKit.kv("Corte para a categoria", "%d%%" % int(round(c * 100.0)), WeightPlan.cut_color(c)))
	var items: Array = []
	for k: String in WeightPlan.DIETS:
		items.append([k, WeightPlan.diet_name(k)])
	card.add_child(UIKit.segment(items, f.diet, func(k: String):
		WeightPlan.set_diet(w, f, k)
		GameManager.save_now()
		on_change.call()))
	card.add_child(UIKit.label(String(WeightPlan.diet_of(f).get("desc", "")), "Small", true))
	var why := WeightPlan.block_reason(w, f)
	var btn := UIKit.button("Avaliar troca de categoria", "GhostButton", func():
		var msg := WeightPlan.request(w, f)
		GameManager.save_now()
		var d := Decisions.find(w, "div", f.id)
		if not d.is_empty():
			DecisionSheet.open(w, int(d["id"]), on_change)
		elif msg != "":
			UIManager.info("Categoria", msg)
		on_change.call())
	btn.disabled = why != ""
	card.add_child(btn)
	if why != "":
		card.add_child(UIKit.label(why, "Muted", true))
	return UIKit.card_panel(card)


# --- Evolução e lutas ------------------------------------------------------------------------

## Diário dos atributos: o que subiu e caiu, e por quê (treino, camp, idade, sequela...).
static func attr_log_card(w: GameWorld, f: Fighter) -> Control:
	if f.alog.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	_head(card, "Diário dos atributos")
	var since := w.week - 26
	var bc := Evolution.by_cause(f, since)
	if not bc.is_empty():
		var fl := UIKit.flow(8)
		for k: String in bc:
			var up := float(bc[k][0])
			var dn := float(bc[k][1])
			if up > 0.0:
				fl.add_child(UIKit.colored("%s +%d" % [Evolution.cause_name(k), int(round(up))], UIColors.GREEN, "Small"))
			if dn < 0.0:
				fl.add_child(UIKit.colored("%s %d" % [Evolution.cause_name(k), int(round(dn))], UIColors.RED, "Small"))
		card.add_child(UIKit.label("Últimos seis meses", "Caps"))
		card.add_child(fl)
	for e: Array in Evolution.recent(f, 8):
		var d := float(e[2])
		var nm := String(Fighter.ATTR_NAMES.get(String(e[1]), String(e[1])))
		card.add_child(UIKit.kv("%s · %s" % [nm, Evolution.cause_name(String(e[3])).to_lower()], "%s · %s" % [Fmt.signed(int(round(d))), GameWorld.week_short(int(e[0]))], UIColors.GREEN if d > 0.0 else UIColors.RED))
	return UIKit.card_panel(card)


## Notas das últimas lutas (0 a 100) em barras, com a média.
static func scores_card(f: Fighter) -> Control:
	var sc := Evolution.scores(f, 12)
	if sc.size() < 2:
		return null
	var card := UIKit.card("Card", UITokens.S1)
	var avg := Evolution.avg_score(f, 5)
	_head(card, "Notas das lutas", Evolution.score_label(int(round(avg))), UIColors.GOLD if avg >= 55.0 else UIColors.MUTED)
	var res: Array = []
	for h: Dictionary in f.history:
		if h.has("pf"):
			res.append(String(h.get("res", "")))
	res = res.slice(maxi(0, res.size() - sc.size()))
	var bars := ScoreBars.new()
	bars.scores = sc
	bars.results = res
	bars.custom_minimum_size = Vector2(0, 120)
	card.add_child(bars)
	card.add_child(UIKit.kv("Média das últimas cinco", str(int(round(avg)))))
	return UIKit.card_panel(card)


## Rivalidades que acabaram (aposentadoria, troca de categoria, alguém abriu vantagem).
static func past_rivals_card(w: GameWorld, f: Fighter) -> Control:
	var lst := Rivalry.past(f)
	if lst.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	_head(card, "Rivalidades encerradas")
	for it: Dictionary in lst.slice(0, 5):
		var oid := int(it.get("o", -1))
		var o := w.fighter(oid)
		var line := "%s · %s" % [Rivalry.label(float(it.get("h", 0.0))), String(it.get("why", ""))]
		var end := "terminou: %s" % Rivalry.end_text(String(it.get("end", "")))
		var h2h := Rivalry.h2h_text(f, oid)
		if o != null:
			var fid := f.id
			card.add_child(FightKit.fighter_row(w, o, func(): UIManager.push("rivalidade", {"a": fid, "b": oid}), line + " · " + end, Color(0, 0, 0, 0), h2h))
		else:
			card.add_child(UIKit.kv(String(it.get("n", "")), line))
	return UIKit.card_panel(card)


## Por onde passou: as equipes antigas, com o cartel lá.
static func teams_card(w: GameWorld, f: Fighter) -> Control:
	if f.past_teams.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	_head(card, "Passagens por equipes")
	for i in range(f.past_teams.size() - 1, -1, -1):
		var st: Dictionary = f.past_teams[i]
		var y0 := int(GameWorld.date_of(maxi(0, int(st.get("s", 0))))["year"]) if int(st.get("s", -999)) > -900 else 0
		var y1 := int(GameWorld.date_of(int(st.get("e", w.week)))["year"])
		var when := ("%d–%d" % [y0, y1]) if y0 > 0 and y0 != y1 else str(y1)
		card.add_child(UIKit.kv("%s · %s" % [String(st.get("n", "")), when], "%s · %s" % [Alumni.stint_text(st), Alumni.why_text(String(st.get("why", ""))).to_lower()]))
	return UIKit.card_panel(card)


# --- Academia --------------------------------------------------------------------------------

## Ex-atletas da academia do jogador.
static func alumni_block(w: GameWorld, limit: int = 30) -> Control:
	var lst := Alumni.of_team(w, w.user_team_id)
	var box := UIKit.vbox(UITokens.S1)
	# Sem ex-atletas a seção nem aparece (uma frase dizendo que está vazia não ajuda ninguém).
	if lst.is_empty():
		return box
	box.add_child(UIKit.section_header("Ex-atletas"))
	for it: Array in lst.slice(0, limit):
		var f: Fighter = it[0]
		var st: Dictionary = it[1]
		var fid := f.id
		# Onde está hoje na linha; por que e quando saiu na etiqueta; a passagem à direita.
		var d := GameWorld.date_of(int(st.get("e", w.week)))
		var why := "%s · %s" % [Alumni.why_text(String(st.get("why", ""))), Fmt.month_year(int(d["month"]), int(d["year"]))]
		box.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "Hoje: %s" % Alumni.now_text(w, f), Color(0, 0, 0, 0), Alumni.stint_text(st), null, why))
	return box


## Clima da comissão técnica e o jeito de cada um.
static func crew_card(w: GameWorld) -> Control:
	var t := w.user_team()
	if t == null:
		return null
	var card := UIKit.card("Card", UITokens.S1)
	_head(card, "Comissão técnica", Crew.climate_label(t.climate), Crew.climate_color(t.climate), -1 if Crew.climate_color(t.climate) in [UIColors.RED, UIColors.ORANGE] else (1 if Crew.climate_color(t.climate) == UIColors.GREEN else 0))
	card.add_child(UIKit.bar(t.climate, 100.0, Crew.climate_color(t.climate), 8))
	if t.staff.is_empty():
		card.add_child(UIKit.label("Sem staff contratado.", "Muted", true))
	for s: Dictionary in t.staff:
		card.add_child(UIKit.kv("%s · %s" % [String(s["name"]), StaffMarket.role_name(String(s["role"])).to_lower()], Crew.pers_name(s)))
	var pair := Crew.conflict_pair(t)
	if not pair.is_empty():
		card.add_child(UIKit.colored("%s e %s não se bicam." % [String((pair[0] as Dictionary)["name"]), String((pair[1] as Dictionary)["name"])], UIColors.ORANGE, "Small", true))
	return UIKit.card_panel(card)


## Programa antidoping da academia: liga e desliga, com o custo.
static func dope_program_card(w: GameWorld, on_change: Callable) -> Control:
	var t := w.user_team()
	if t == null:
		return null
	var card := UIKit.card("Card", UITokens.S1)
	_head(card, "Programa antidoping", "Ligado" if t.dope_prog else "Desligado", UIColors.GREEN if t.dope_prog else UIColors.MUTED, 1 if t.dope_prog else 0)
	var cost := Doping.PROGRAM_COST * maxi(1, w.user_fighters().size())
	card.add_child(UIKit.kv("Custo por semana", Fmt.money(cost)))
	card.add_child(UIKit.label("Suplementos testados e exames de rotina: menos risco de caso positivo e mais chance de provar contaminação.", "Small", true))
	card.add_child(UIKit.button("Desligar" if t.dope_prog else "Ligar", "GhostButton", func():
		t.dope_prog = not t.dope_prog
		GameManager.save_now()
		on_change.call()))
	return UIKit.card_panel(card)
