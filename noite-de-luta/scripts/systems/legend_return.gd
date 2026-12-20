extends RefCounted
## Convite feito pela presidência. Ler a proposta nunca altera a carreira.
const Catalog := preload("res://scripts/systems/real_catalog.gd")


static func candidate(w: GameWorld, f: Fighter) -> bool:
	return f != null and f.retired and w.fighter(f.id) == f and w.plays_ufc() and Promotions.expanded(w) and History.is_legend(w, f) and f.is_pro() and not Catalog.memorial_block(w, f)


static func block(w: GameWorld, f: Fighter) -> String:
	if not candidate(w, f) or not Promotions.ready(w):
		return I18n.t("Convite indisponível.")
	if f.vida.has("noback") or f.vida.has("back") or History.legend(History.key_of(w, f)).get("definitiva", false):
		return I18n.t("Aposentadoria definitiva.")
	if not Promotions.has_division(w, f.division):
		return I18n.t("O UFC não tem essa categoria.")
	var age := w.age_of(f)
	var limit := 43 if f.division in ["M93", "M120"] else 41
	if age > limit or w.week - f.retired_week > 260:
		return I18n.t("Decidi encerrar minha carreira. Já passou a hora de voltar.")
	if w.week - f.retired_week < 12:
		return I18n.t("Acabei de parar. Podemos falar de novo em %s.") % Fmt.plural(12 - w.week + f.retired_week, "semana", "semanas")
	if not f.injury.is_empty() or f.suspension > 0 or Doping.suspended(f) or f.conc_until > w.week:
		return I18n.t("Sem liberação para negociar o retorno.")
	if f.wear >= 12.0 or f.sequelae.size() >= 3 or f.streak <= -4:
		return I18n.t("O desgaste pesou na minha decisão. Vou ficar fora do octógono.")
	if f.bout_id >= 0 or Rival.signed(f) or Leagues.signed(f) or Reality.busy(f) or f.promo.get("org") == "ufc":
		return I18n.t("Há outro compromisso em vigor.")
	if f.promo.has("ex") and f.promo.get("why") != "Aposentadoria":
		return I18n.t("A saída anterior do UFC impede o retorno direto.")
	return ""


## Quem já foi campeão no peso de cima pode voltar sem o corte antigo.
static func divisions(w: GameWorld, f: Fighter) -> Array:
	var options := [f.division]
	var up := WeightPlan.neighbor(f, 1)
	if up != "" and Promotions.has_division(w, up):
		for reign: Dictionary in w.title_history.get(up, []):
			if int(reign.get("id", -1)) == f.id:
				options.append(up)
				break
	return options


static func terms(w: GameWorld, f: Fighter, div: String, fights: int) -> Dictionary:
	var reason := block(w, f)
	if reason != "":
		return {"reason":reason}
	if not fights in [1, 2] or div not in divisions(w, f):
		return {"reason":I18n.t("Essa proposta não está disponível.")}
	var age := w.age_of(f)
	var idle := w.week - (f.last_fight_week if f.last_fight_week > -900 else f.retired_week)
	var burden := maxi(0, age - 34) + int(idle / 52.0) + int(f.wear * 0.6) + f.sequelae.size() + maxi(0, -f.streak)
	var drive := int(Persona.has(f, "guerreiro")) + int(f.streak >= 2)
	if burden - drive >= 13:
		return {"reason":I18n.t("Gosto da ideia, mas não aguentaria outra preparação. Vou manter minha decisão.")}
	if fights == 2 and (age >= 41 or burden - drive >= 8 or f.streak <= -2):
		return {"reason":I18n.t("Não quero me comprometer por duas lutas. Topo conversar sobre uma despedida.")}
	var camp := clampi(10 + burden + (3 if div != f.division else 0), 12, 26)
	var fee := snappedf(25000.0 + pow(f.popularity / 100.0, 3) * 450000.0 + mini(3, f.titles_won) * 50000.0, 5000.0)
	if fights == 2:
		fee = snappedf(fee * 1.35, 5000.0)
	var floor_pay := snappedf(fee * (0.8 if fights == 1 else 0.55), 1000.0)
	return {"reason":"", "id":f.id, "week":w.week, "div":div, "n":fights, "fee":fee, "floor":floor_pay, "ready":maxi(f.rest_until, w.week + camp)}


static func sign_contract(w: GameWorld, f: Fighter, offer: Dictionary) -> String:
	var current := terms(w, f, offer.get("div",""), int(offer.get("n",0)))
	if current.reason != "":
		return current.reason
	if current != offer:
		return I18n.t("Os termos mudaram. Converse novamente antes de assinar.")
	if w.user_team().balance < current.fee:
		return I18n.t("Caixa insuficiente para as luvas de assinatura.")
	f.retired = false
	Promotions.sign_up(w, f, "lenda", current.n, false)
	if not Promotions.on_roster(w, f):
		f.retired = true
		return I18n.t("Não foi possível registrar o contrato.")
	if f.division != current.div:
		WeightPlan.change(w, f, current.div, "Retorno ao UFC")
	f.vida.erase("rank_in")
	Vida._comeback(w, f)
	f.vida.erase("back_n")
	f.vida.erase("back_f")
	f.vida.erase("path")
	f.vida.erase("path_wk")
	f.promo["legend_fee"] = current.floor
	f.promo["legend_n"] = current.n
	f.rest_until = current.ready
	w.user_team().add_money(w.week, I18n.t("Retorno de %s") % f.display_name(), -current.fee)
	Fortuna.earn(w, f, current.fee)
	Rankings.rebuild(w)
	w.add_news("contrato", I18n.t("%s volta ao UFC por %s. Pode lutar a partir de %s.") % [f.display_name(), Fmt.plural(current.n,"luta","lutas"), GameWorld.week_short(current.ready)], [f.id], true)
	return ""
