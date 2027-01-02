class_name Team
extends RefCounted
## Equipe (academia) de lutadores. A do jogador começa pequena; as outras são as rivais que
## disputam os mesmos lutadores e as mesmas bolsas.

var id: int = -1
var name: String = ""
## Sigla de até 3 letras (selo e listas apertadas).
var short: String = ""
var nation: String = "BRA"
var city: String = ""
var color1: Color = Color("#B3262E")
var color2: Color = Color("#F1F0EC")
## Escudo: formato (TeamBadge.SHAPES) e desenho na segunda cor (TeamBadge.PATTERNS).
var crest_shape: int = 0
var crest_pattern: int = 0
## Logo (1.50, ver GymLogo): símbolo (GymLogo.ICONS) e moldura (GymLogo.STYLES); -1 = pelo nome
## e pelo formato antigo do escudo.
var logo_icon: int = -1
var logo_style: int = -1
## O logo montado pelo jogador (ficha da LogoDesign, só com o que mudou). Vazia: o logo de sempre, pelos índices.
var logo_art: Dictionary = {}
## Especialidade da casa (só a academia do jogador; ver Facilities.SPECS).
var spec: String = "completo"
## Só a organização do presidente: é o próprio UFC (licenciado), não uma liga inventada.
var is_ufc: bool = false
## Só a organização do presidente: a arena da casa, onde ela luta quando a noite é na sede.
var arena: String = ""
## Reputação 0–100: abre portas (lutadores aceitam assinar, propostas melhores chegam).
var reputation: float = 20.0
var balance: float = 0.0
var is_user: bool = false
## "academia" (as equipes de lutadores) ou "organizacao" (a Liga Global do jogador presidente).
var kind: String = "academia"
## Staff contratado: [{id, name, role, quality, age, wage, nation, since}]
var staff: Array = []
## Lançamentos da semana para a tela de finanças: [{week, label, value}] (últimos 80).
var ledger: Array = []
## Só a equipe do jogador: caixa e reputação no fim de cada semana (últimas 26), para o painel
## inicial mostrar a tendência.
var cash_log: Array = []
var rep_log: Array = []
## Só a academia do jogador: nível de cada parte da estrutura ({"tatame": 1, ...}, ver
## Facilities) e a obra em andamento ({"key", "left", "to"}).
var facilities: Dictionary = {}
var works: Dictionary = {}
## Programa antidoping da academia (só na do jogador; ver Doping).
var dope_prog: bool = false
## Clima da comissão técnica (0 a 100; ver Crew) e a semana da última reunião de conciliação.
var climate: float = 60.0
var crew_meet: int = -999


func add_money(week: int, label: String, value: float) -> void:
	balance += value
	ledger.append({"week": week, "label": label, "value": value})
	if ledger.size() > 120:
		ledger = ledger.slice(ledger.size() - 120)


## Fecha a semana no histórico do painel (caixa em milhares, reputação com uma casa).
func log_week() -> void:
	cash_log.append(int(round(balance / 1000.0)))
	rep_log.append(snappedf(reputation, 0.1))
	if cash_log.size() > 26:
		cash_log = cash_log.slice(cash_log.size() - 26)
		rep_log = rep_log.slice(rep_log.size() - 26)


func staff_of(role: String) -> Dictionary:
	for s: Dictionary in staff:
		if String(s["role"]) == role:
			return s
	return {}


## Qualidade do profissional da função (0 quando não há ninguém). Equipes rivais não têm staff
## nomeado: a reputação faz as vezes dele.
func staff_quality(role: String) -> float:
	if not is_user:
		return clampf(reputation * 0.8 + 10.0, 20.0, 85.0)
	var s := staff_of(role)
	return float(s.get("quality", 0.0))


func weekly_wages() -> float:
	var t := 0.0
	for s: Dictionary in staff:
		t += float(s["wage"])
	return t


func to_dict() -> Dictionary:
	var d := {"id": id, "name": name, "short": short, "nation": nation, "city": city, "c1": color1.to_html(false),
		"c2": color2.to_html(false), "rep": reputation, "bal": balance, "user": is_user, "staff": staff, "ledger": ledger, "kind": kind}
	if crest_shape != 0 or crest_pattern != 0:
		d["crest"] = [crest_shape, crest_pattern]
	if arena != "":
		d["arena"] = arena
	if logo_icon >= 0 or logo_style >= 0:
		d["logo"] = [logo_icon, logo_style]
	if not logo_art.is_empty():
		d["logo_art"] = logo_art
	if spec != "completo":
		d["spec"] = spec
	if is_ufc:
		d["ufc"] = true
	if not cash_log.is_empty():
		d["clog"] = cash_log
		d["rlog"] = rep_log
	if not facilities.is_empty():
		d["fac"] = facilities
	if not works.is_empty():
		d["obra"] = works
	if dope_prog:
		d["dprog"] = true
	if is_user:
		d["clima"] = snappedf(climate, 0.1)
	if crew_meet > -900:
		d["cmeet"] = crew_meet
	return d


static func from_dict(d: Dictionary) -> Team:
	var t := Team.new()
	t.id = int(d["id"])
	t.name = String(d.get("name", ""))
	t.short = String(d.get("short", ""))
	t.nation = String(d.get("nation", "BRA"))
	t.city = String(d.get("city", ""))
	t.color1 = Color(String(d.get("c1", "B3262E")))
	t.color2 = Color(String(d.get("c2", "F1F0EC")))
	t.reputation = float(d.get("rep", 20.0))
	t.balance = float(d.get("bal", 0.0))
	t.is_user = bool(d.get("user", false))
	t.staff = d.get("staff", [])
	t.ledger = d.get("ledger", [])
	t.kind = String(d.get("kind", "academia"))
	# Save de antes dos escudos: as equipes do mundo ganham o seu; a do jogador fica com o de sempre.
	var cr: Array = d.get("crest", [0, 0] if t.is_user else IdentityGen.crest_of(t))
	t.crest_shape = int(cr[0])
	t.crest_pattern = int(cr[1])
	t.arena = String(d.get("arena", ""))
	var lg: Array = d.get("logo", [-1, -1])
	t.logo_icon = int(lg[0]) if lg.size() > 0 else -1
	t.logo_style = int(lg[1]) if lg.size() > 1 else -1
	t.logo_art = d.logo_art if d.get("logo_art") is Dictionary else {}
	t.spec = String(d.get("spec", "completo"))
	t.is_ufc = bool(d.get("ufc", false))
	t.dope_prog = bool(d.get("dprog", false))
	t.climate = float(d.get("clima", 60.0))
	t.crew_meet = int(d.get("cmeet", -999))
	t.cash_log = (d.get("clog", []) as Array).map(func(v): return int(v))
	t.rep_log = (d.get("rlog", []) as Array).map(func(v): return float(v))
	var fac: Dictionary = d.get("fac", {})
	for k in fac:
		t.facilities[String(k)] = int(fac[k])
	var ob: Dictionary = d.get("obra", {})
	if not ob.is_empty():
		t.works = {"key": String(ob.get("key", "")), "left": int(ob.get("left", 1)), "to": int(ob.get("to", 1))}
	return t
