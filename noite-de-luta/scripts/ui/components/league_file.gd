extends RefCounted
## A ficha de uma liga para a página dela: as noites, os campeões, a fila e a linhagem, com as mesmas perguntas para a
## liga de cima, o ONE, a PFL, as casas do Mundo real e os circuitos dos mundos inventados. Só lê a carreira.

const Watch := preload("res://scripts/systems/competition_watch.gd")
const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const ENDS := {"perdeu": "perdeu para %s", "ufc": "foi para o UFC", "saiu": "deixou a organização", "vago": "deixou vago", "unificou": "unificou",
	"peso": "não bateu o peso", "categoria": "mudou de categoria", "aposentou": "se aposentou", "lesao": "lesão", "tirado": "perdeu o posto", "inativo": "parado"}

var w: GameWorld
var route := ""
var ident := {}
var look := {}
var real := {}
## "vfl" (a PFL), "zen" (o ONE) ou vazio.
var org := ""
## O código em Houses, para quem tem livro de cinturões próprio.
var code := ""
## A liga de cima: o UFC, a marca espelhada ou a do presidente.
var top := false
var next: Array = []
var past: Array = []
var lead: FightEvent
## Os nomes que as noites dela usam, sem o número.
var names := {}


static func of(world: GameWorld, guide: Guide, key: String) -> RefCounted:
	var lg := new()
	lg.w = world
	lg.route = key
	lg.ident = guide.resolve(world, key)
	lg.look = OrgLook.of(lg.ident)
	lg.real = RealOrgs.of(lg.ident)
	lg.org = String(lg.ident.get("league", ""))
	if lg.org not in Leagues.KINDS:
		lg.org = ""
	lg.top = String(lg.ident.get("key", "")) in ["ufc", "lgc", "org"]
	lg.code = String(Houses.LEAGUE_OF.find_key(lg.org)) if lg.org != "" else String(lg.real.get("elenco", lg.real.get("id", "")))
	if not Houses.active(world) or not (Houses.data().has(lg.code) or Houses.LEAGUE_OF.has(lg.code)):
		lg.code = ""
	var when := guide.schedule(lg.ident, world.week)
	lg.next = when.next
	lg.past = when.past
	lg.lead = when.lead
	lg.names = when.names
	return lg


func name() -> String:
	return String(ident.get("name", route))


## O nome que cabe num cartaz: "Professional Fighters League" vira PFL.
func short() -> String:
	if org != "":
		return Leagues.short_of(org)
	var logo := String(ident.get("logo", ""))
	return logo if name().length() > 18 and logo != "" else name()


func profile() -> Dictionary:
	return Leagues.spec(w, org) if org != "" else Promotions.profile_of(w, ident)


func second() -> Color:
	return FightPoster.inks(look)["second"]


# --- Cinturões ---------------------------------------------------------------------------

func divisions() -> Array:
	if top:
		return Promotions.divisions(w).map(func(d: Dictionary) -> String: return String(d.id))
	if org != "":
		return Leagues.spec(w, org).get("divs", [])
	if code != "":
		return Houses.divisions(w, code)
	return DataDB.divisions().map(func(d: Dictionary) -> String: return String(d.id)).filter(func(div: String) -> bool: return champion(div) != null)


func champion(div: String) -> Fighter:
	return Watch.champion(w, ident, div)


func interim(div: String) -> Fighter:
	if top:
		return Titles.interim_of(w, div)
	return Houses.interim(w, code, div) if code != "" else null


## A disputa já marcada da categoria.
func booked(div: String) -> Bout:
	if top:
		return Titles.booked(w, div)
	var belt := Houses.belt_of(code) if code != "" else String(ident.get("key", ""))
	var best: Bout = null
	for b: Bout in w.bouts.values():
		if b.status != "marcada" or b.division != div or (best != null and b.week >= best.week):
			continue
		if (org == "" and belt != "" and b.belt == belt) or (org == "zen" and b.lg == "zen:t") or (org == "vfl" and b.lg == "vfl:f"):
			best = b
	return best


## {"n": defesas, "since": semana ou -1}
func reign(div: String, is_interim := false) -> Dictionary:
	if top:
		var f := interim(div) if is_interim else champion(div)
		return {"n": f.title_defenses if f != null else 0, "since": -1}
	var r := Houses.reign_of(w, code, div, is_interim) if code != "" else {}
	return {"n": int(r.get("d", 0)), "since": int(r.get("s", -1))} if not r.is_empty() else {}


static func defenses(n: int) -> String:
	return Fmt.plural(n, "defesa", "defesas") if n > 0 else I18n.t("Nenhuma defesa")


## A fila do cinturão, da primeira posição em diante.
func queue(div: String) -> Array:
	var ids: Array = []
	if code != "":
		ids = Houses.ranking(w, code, div).slice(0, int(Houses.RANK_KEEP[Houses.level_of(code)])).map(func(id: int) -> Fighter: return w.fighter(id))
	if org == "zen" and ids.is_empty():
		ids = Leagues.zen_order(w, div)
	var champ := champion(div)
	return ids.filter(func(f: Fighter) -> bool: return f != null and f != champ)


## Os reinados, do mais novo para o mais antigo: {n, na, id, s, f, d, i, how}.
func lineage(div: String) -> Array:
	var out: Array = []
	for r: Dictionary in (Houses.lineage(w, code, div) if code != "" else []):
		var how := ""
		if r.has("f"):
			how = I18n.t(String(ENDS.get(String(r.get("m", "vago")), "deixou vago")))
			if how.contains("%s"):
				how = how % String(r.x) if String(r.get("x", "")) != "" else I18n.t("perdeu o cinturão")
		out.append(r.merged({"how": how}, true))
	return out


# --- Gente -------------------------------------------------------------------------------

## Quem vai na capa da liga: o nome mais conhecido da próxima luta principal; sem noite marcada, o campeão mais
## conhecido.
func star() -> Fighter:
	var best: Fighter = null
	var b := Guide.main(w, lead)
	if b != null:
		best = w.fighter(b.a)
		var other := w.fighter(b.b)
		return other if other.popularity > best.popularity else best
	for div: String in divisions():
		var f := champion(div)
		if f != null and (best == null or f.popularity > best.popularity):
			best = f
	if best == null and not past.is_empty():
		b = Guide.main(w, past.front())
		if b != null:
			best = w.fighter(b.winner()) if w.fighter(b.winner()) != null else w.fighter(b.a)
	return best


## O atleta luta por esta liga?
func member(f: Fighter) -> bool:
	if top:
		return f.is_pro() and (Org.eligible(w, f) if w.is_president() else Promotions.on_roster(w, f))
	if org != "":
		return Leagues.org_of(f) == org
	if String(ident.get("key", "")) == "rival":
		return Rival.signed(f)
	var house := String(real.get("elenco", real.get("id", "")))
	return house != "" and RealOrgs.roster_code(w, f) == house


## Quem da equipe do jogador luta por ela ou está num card dela.
func mine() -> Array:
	return w.user_fighters().filter(func(f: Fighter) -> bool:
		var b := w.bout(f.bout_id)
		var ev := w.event(b.event_id) if b != null else null
		return member(f) or (ev != null and not ev.done and next.has(ev)))


# --- A casa ------------------------------------------------------------------------------

## Onde passa. O pacote da marca já traz o canal do site, e o inventado de quem não tem um.
static func channel_of(house_look: Dictionary) -> String:
	return String(house_look.get("channel", ""))


static func month(wk: int) -> String:
	var d := GameWorld.date_of(wk)
	return Fmt.month_year(int(d.month), int(d.year))


## O regulamento em pares para a tabela e, à parte, o que só ela tem.
func rules() -> Dictionary:
	var r: Dictionary = {}
	var nights := next + past
	if not nights.is_empty():
		r = Promotions.rules(w, nights[0])
	elif not real.is_empty():
		r = RealOrgs.apply_rules((Promotions.RULES["unificadas"] as Dictionary).duplicate(), real)
	else:
		return {}
	var rounds: Array = r.get("rounds", [3, 5])
	var ground := I18n.t("Joelhada na cabeça") if bool(r.get("ground_knees", false)) else I18n.t("Joelhada só no corpo")
	if bool(r.get("soccer", false)):
		ground = I18n.t("Chute, pisão e joelhada") if bool(r.get("ground_knees", false)) else I18n.t("Chute e pisão")
	var long := rounds.size() > 1 and int(rounds[1]) != int(rounds[0])
	var rows := [
		[I18n.t("Palco"), I18n.t("Jaula circular ou ringue") if org == "zen" and not "palco" in real.get("propria", []) else I18n.t(RealOrgs.stage_name(r))],
		[I18n.t("Rounds"), I18n.t("%d de 5 min, %d no título") % [int(rounds[0]), int(rounds[1])] if long else I18n.t("%d de 5 min") % int(rounds[0])],
		[I18n.t("Cotovelada"), I18n.t("Liberada") if bool(r.get("elbows", true)) else I18n.t("Proibida")],
		[I18n.t("No chão"), ground],
		[I18n.t("Juízes"), I18n.t("Pela luta inteira") if String(r.get("judging", "round")) == "luta" else I18n.t("Round a round")],
		[I18n.t("Pesagem"), I18n.t(String({"vespera": "Na véspera", "mesmo_dia": "No dia da luta", "hidratacao": "Com teste de hidratação"}.get(String(r.get("weigh", "vespera")), "Na véspera")))]]
	var own: Array = ((real.get("regras", {}) as Dictionary).get("extra", []) as Array).duplicate()
	for x: String in ["Árbitro pode rever o lance no vídeo", "Quem perde o peso começa com 1 ponto a menos", "Cartão amarelo por falta ou passividade",
			"Juízes sempre apontam um vencedor", "Disputa de título não termina empatada", "Luta principal em 5 rounds, mesmo sem cinturão"]:
		if x in RealOrgs.rule_lines(r) and not own.any(func(o: Variant) -> bool: return String(o).begins_with(x.left(14))):
			own.append(x)
	return {"name": String((real.get("regras", {}) as Dictionary).get("nome", r.get("name", "Regras"))), "rows": rows, "own": own}


## As abas com as palavras do site da casa: [noites, cinturões, atletas, a casa].
func words() -> Dictionary:
	var out := {"noites": "Eventos", "cinturoes": "Torneio" if org == "vfl" else "Campeões", "atletas": "Atletas", "casa": "A liga"}
	for it: Array in real.get("menu", []):
		match String(it[1]):
			"eventos":
				out.noites = String(it[0])
			"atletas":
				out.atletas = String(it[0])
			"campeoes":
				if org != "vfl":
					out.cinturoes = String(it[0])
	# No menu do site alguns nomes tomam a tela do celular.
	if String(out.cinturoes).length() > 12:
		out.cinturoes = "Campeões"
	if String(out.noites).length() > 12:
		out.noites = "Eventos"
	return out
