class_name ScoutNetwork
extends RefCounted
## Departamento de olheiros (3.36). O olheiro deixa de olhar o mundo inteiro do mesmo jeito: a
## equipe tem contatos por região (as seis confederações do mapa) e só enxerga bem onde tem gente.
##
## - Rede: cada região tem uma cobertura de 0 a 100. A casa começa em 50 e não cai disso; as
##   regiões em foco sobem toda semana (mais rápido com um olheiro melhor) e custam por mês; as
##   outras esfriam devagar. Quantas regiões em foco ao mesmo tempo depende do olheiro.
## - A cobertura muda o que se sabe de quem luta ali (`base_factor`), o preço e o tempo de uma
##   observação e de onde saem as indicações do mês.
## - Pedidos de busca: o jogador pede nomes por categoria, perfil (promessa ou pronto) e região;
##   em 3 a 5 semanas chegam três ou quatro candidatos já com relatório.
## - Indicações do mês: valem para empresário e presidente, puxadas para as regiões cobertas e,
##   no presidente, para as categorias com vaga aberta.
##
## Tudo mora em `w.scouting` (salvo como está): "rede", "foco", "pedidos" e as "finds" com origem.
## Nada aqui usa `w.rng`: o sorteio do mês sai de um gerador próprio (semana e equipe), então abrir
## telas e consultar relatórios não muda a semana seguinte.

const REGIONS := ["CONMEBOL", "CONCACAF", "UEFA", "CAF", "AFC", "OFC"]
const REGION_NAMES := {"CONMEBOL": "América do Sul", "CONCACAF": "América do Norte", "UEFA": "Europa",
	"CAF": "África", "AFC": "Ásia", "OFC": "Oceania"}
const PROFILES := [["", "Qualquer perfil"], ["promessa", "Promessa"], ["pronto", "Pronto para lutar"]]
## A casa nunca fica abaixo disso enquanto houver olheiro.
const HOME_FLOOR := 50.0
## Manter gente numa região fora de casa, por mês.
const MONTHLY := 600.0


static func region_name(reg: String) -> String:
	if reg == "":
		return I18n.t("Qualquer região")
	return I18n.t(String(REGION_NAMES.get(reg, reg)))


static func region_of(f: Fighter) -> String:
	return Promotions.circuit_of(f)


static func home(w: GameWorld) -> String:
	var t := w.user_team()
	return Promotions.circuit_of_nation(t.nation) if t != null else ""


## Cobertura da região (0–100).
static func coverage(w: GameWorld, reg: String) -> float:
	var net: Dictionary = w.scouting.get("rede", {})
	if net.has(reg):
		return float(net[reg])
	return HOME_FLOOR if reg == home(w) and Scouting.quality(w) > 0.0 else 0.0


## Quanto da qualidade do olheiro vira conhecimento de base de quem luta na região: 30% sem
## contato nenhum, 40% na casa e até 50% numa região bem coberta.
static func base_factor(w: GameWorld, f: Fighter) -> float:
	return 0.30 + 0.20 * coverage(w, region_of(f)) / 100.0


static func coverage_text(cov: float) -> String:
	if cov >= 85.0:
		return I18n.t("Conhece todo mundo")
	if cov >= 60.0:
		return I18n.t("Boa rede")
	if cov >= 35.0:
		return I18n.t("Alguns contatos")
	if cov > 5.0:
		return I18n.t("Poucos contatos")
	return I18n.t("Sem contatos")


# --- Foco ---------------------------------------------------------------------------------

static func focus(w: GameWorld) -> Array:
	return w.scouting.get("foco", [])


## Regiões que dá para ter em foco ao mesmo tempo.
static func slots(w: GameWorld) -> int:
	var q := Scouting.quality(w)
	if q <= 0.0:
		return 0
	return 1 + (1 if q >= 55.0 else 0) + (1 if q >= 75.0 else 0) + (1 if w.is_president() else 0)


static func monthly_cost(w: GameWorld, reg: String) -> float:
	if reg == home(w):
		return 0.0
	return MONTHLY * (2.0 if w.is_president() else 1.0)


static func focus_block(w: GameWorld, reg: String) -> String:
	if Scouting.quality(w) <= 0.0:
		return I18n.t("Contrate um olheiro no Mercado.")
	if focus(w).has(reg):
		return ""
	if focus(w).size() >= slots(w):
		return I18n.t("Todas as regiões em foco estão ocupadas. Tire o foco de uma antes.")
	var t := w.user_team()
	if t != null and t.balance < monthly_cost(w, reg):
		return I18n.t("Caixa curto para manter gente lá.")
	return ""


## Põe ou tira gente da região. Devolve o erro ou "".
static func toggle_focus(w: GameWorld, reg: String) -> String:
	var lst: Array = focus(w).duplicate()
	if lst.has(reg):
		lst.erase(reg)
		w.scouting["foco"] = lst
		return ""
	var why := focus_block(w, reg)
	if why != "":
		return why
	lst.append(reg)
	w.scouting["foco"] = lst
	return ""


# --- Semana -------------------------------------------------------------------------------

static func week(w: GameWorld) -> void:
	var q := Scouting.quality(w)
	var foc: Array = focus(w)
	if q <= 0.0 and not foc.is_empty():
		foc = []
		w.scouting["foco"] = foc
	elif foc.size() > slots(w):
		foc = foc.slice(0, slots(w))
		w.scouting["foco"] = foc
	if q <= 0.0 and not w.scouting.has("rede"):
		_briefs_week(w)
		return
	var net: Dictionary = w.scouting.get("rede", {})
	var h := home(w)
	var gain := 2.0 + q / 25.0
	for reg: String in REGIONS:
		var cur := coverage(w, reg)
		var low := HOME_FLOOR if reg == h and q > 0.0 else 0.0
		if q > 0.0 and foc.has(reg):
			cur = minf(100.0, cur + gain)
		elif cur > low:
			cur = maxf(low, cur - (1.0 if q > 0.0 else 2.5))
		else:
			cur = low
		net[reg] = snappedf(cur, 0.1)
	w.scouting["rede"] = net
	_briefs_week(w)


## Cobrança do mês das regiões em foco fora de casa.
static func charge(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null:
		return
	for reg: String in focus(w):
		var cost := monthly_cost(w, reg)
		if cost > 0.0:
			t.add_money(w.week, I18n.t("Olheiros: rede na região %s") % region_name(reg), -cost)


# --- Quem dá para trazer ------------------------------------------------------------------

## Quem a equipe (ou a organização) consegue trazer: o empresário assina quem está sem equipe; o
## presidente traz quem está fora do elenco e sem contrato com outra liga.
static func available(w: GameWorld, f: Fighter) -> bool:
	if f == null or f.retired or w.is_user_fighter(f):
		return false
	if w.is_president():
		return not Promotions.on_roster(w, f) and not Leagues.signed(f) and not Rival.signed(f) and Promotions.has_division(w, f.division)
	return f.team_id < 0


## O teto como o olheiro enxerga (com o erro dele) e um erro a mais onde a rede é fraca.
static func _seen(w: GameWorld, f: Fighter, k: float) -> float:
	var miss := 1.0 - coverage(w, region_of(f)) / 100.0
	return f.potential + Scouting._noise(f, "olheiro") * (1.0 - k) * 9.0 + Scouting._noise(f, "rede") * miss * 5.0


static func _add_find(w: GameWorld, f: Fighter, src: String, label: String) -> void:
	var lst: Array = (w.scouting.get("finds", []) as Array).filter(func(x: Dictionary) -> bool: return int(x["id"]) != f.id)
	var row := {"id": f.id, "week": w.week, "src": src, "reg": region_of(f)}
	if label != "":
		row["brief"] = label
	lst.append(row)
	w.scouting["finds"] = lst.slice(maxi(0, lst.size() - 40))


# --- Indicações do mês --------------------------------------------------------------------

static func month(w: GameWorld) -> void:
	var q := Scouting.quality(w)
	if q <= 0.0:
		return
	charge(w)
	var have := {}
	for x: Dictionary in w.scouting.get("finds", []):
		have[int(x["id"])] = true
	var pres := w.is_president()
	var max_age := 30 if pres else 26
	var pool: Array = []
	for f: Fighter in w.fighters.values():
		if have.has(f.id) or w.age_of(f) > max_age or not available(w, f):
			continue
		if pres and not f.is_pro():
			continue
		if coverage(w, region_of(f)) < 8.0:
			continue
		pool.append(f)
	if pool.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.week, w.user_team_id, "olheiros-mes"])
	var want := clampi(8 + int(q / 6.0) + 4 * focus(w).size(), 8, 40)
	var seen: Array = []
	var picked := {}
	for _i in want * 4:
		if seen.size() >= want:
			break
		var f: Fighter = pool[rng.randi_range(0, pool.size() - 1)]
		if picked.has(f.id):
			continue
		# Onde há gente em campo, o nome chega; onde não há, só de vez em quando.
		if rng.randf() > 0.25 + 0.75 * coverage(w, region_of(f)) / 100.0:
			continue
		picked[f.id] = true
		seen.append(f)
	var k := 0.3 + q * 0.003
	var mark := {}
	for f: Fighter in seen:
		var view := _seen(w, f, k)
		if pres:
			view = view * 0.55 + f.level() * 0.45 + (3.0 if Promotions.openings(w, f.division) > 0 else 0.0)
		mark[f.id] = view
	seen.sort_custom(func(a: Fighter, b: Fighter) -> bool: return float(mark[a.id]) > float(mark[b.id]) if mark[a.id] != mark[b.id] else a.id < b.id)
	var n := mini(3, 1 + (1 if q >= 60.0 else 0) + (1 if focus(w).size() >= 2 else 0))
	for f: Fighter in seen:
		if n <= 0:
			break
		if not pres and _seen(w, f, k) - float(f.level()) < 6.0:
			continue
		if pres and f.level() < ScoutReport.bar(w, f) - 14.0:
			continue
		n -= 1
		f.known = maxf(f.known, minf(Scouting.cap(w), k))
		_add_find(w, f, "rede", "")
		var first := ScoutReport.grade(w, f)
		var says := I18n.t("%s indicam %s (%s, %d anos, %s). Nota %s: %s.") if pres else I18n.t("%s indica %s (%s, %d anos, %s). Nota %s: %s.")
		w.add_news("olheiro", says % [Scouting.scout_name(w), f.display_name(), Matchmaker.division_short(f.division), w.age_of(f), region_name(region_of(f)), first, String(ScoutReport.VERDICTS.get(first, "")).to_lower()], [f.id], true)


# --- Pedidos de busca ---------------------------------------------------------------------

static func briefs(w: GameWorld) -> Array:
	return w.scouting.get("pedidos", [])


static func max_briefs(w: GameWorld) -> int:
	var q := Scouting.quality(w)
	if q <= 0.0:
		return 0
	return 2 if w.is_president() or q >= 70.0 else 1


static func brief_weeks(w: GameWorld, reg: String) -> int:
	var n := 3
	if reg != "" and coverage(w, reg) < 40.0:
		n += 1
	if Scouting.quality(w) < 50.0:
		n += 1
	return n


static func brief_cost(w: GameWorld, reg: String) -> float:
	var cost := 900.0 + 250.0 * brief_weeks(w, reg)
	if reg != "" and reg != home(w) and coverage(w, reg) < 40.0:
		cost += 700.0
	return snappedf(cost, 50.0)


static func brief_label(b: Dictionary) -> String:
	var parts := PackedStringArray()
	parts.append(Matchmaker.division_short(String(b.get("div", ""))) if String(b.get("div", "")) != "" else I18n.t("Todas as categorias"))
	for p: Array in PROFILES:
		if String(p[0]) == String(b.get("perfil", "")) and String(p[0]) != "":
			parts.append(I18n.t(String(p[1])))
	if String(b.get("reg", "")) != "":
		parts.append(region_name(String(b["reg"])))
	return "  ·  ".join(parts)


static func brief_block(w: GameWorld, reg: String) -> String:
	if Scouting.quality(w) <= 0.0:
		return I18n.t("Contrate um olheiro no Mercado.")
	if briefs(w).size() >= max_briefs(w):
		return I18n.t("O departamento já está com o máximo de pedidos.")
	var t := w.user_team()
	if t != null and t.balance < brief_cost(w, reg):
		return I18n.t("Caixa curto para a busca.")
	return ""


## Abre um pedido. Devolve o erro ou "".
static func order(w: GameWorld, div: String, perfil: String, reg: String) -> String:
	var why := brief_block(w, reg)
	if why != "":
		return why
	var n := brief_weeks(w, reg)
	var cost := brief_cost(w, reg)
	var b := {"id": int(w.scouting.get("pedido_seq", 0)) + 1, "div": div, "perfil": perfil, "reg": reg, "left": n, "total": n, "cost": cost, "week": w.week}
	w.scouting["pedido_seq"] = int(b["id"])
	w.user_team().add_money(w.week, I18n.t("Olheiros: pedido de busca (%s)") % brief_label(b), -cost)
	var lst: Array = briefs(w)
	lst.append(b)
	w.scouting["pedidos"] = lst
	return ""


static func _briefs_week(w: GameWorld) -> void:
	if briefs(w).is_empty():
		return
	var keep: Array = []
	for b: Dictionary in briefs(w):
		b["left"] = int(b["left"]) - 1
		if int(b["left"]) > 0:
			keep.append(b)
			continue
		var t := w.user_team()
		if Scouting.quality(w) <= 0.0:
			if t != null:
				t.add_money(w.week, I18n.t("Reembolso: pedido de busca"), float(b.get("cost", 0.0)))
			w.add_news("olheiro", I18n.t("O pedido de busca (%s) foi cancelado: a equipe ficou sem olheiro.") % brief_label(b))
			continue
		var found := search(w, b)
		if found.is_empty():
			if t != null:
				t.add_money(w.week, I18n.t("Reembolso: pedido de busca"), float(b.get("cost", 0.0)) * 0.5)
			w.add_news("olheiro", I18n.t("A busca (%s) não achou ninguém que valha a pena. Metade do custo voltou.") % brief_label(b), [], true)
			continue
		var q := Scouting.quality(w)
		var names := PackedStringArray()
		var ids: Array = []
		for f: Fighter in found:
			f.known = maxf(f.known, minf(Scouting.cap(w), 0.45 + q * 0.002))
			_add_find(w, f, "pedido", brief_label(b))
			names.append(f.display_name())
			ids.append(f.id)
		w.add_news("olheiro", I18n.t("Busca concluída (%s): %s.") % [brief_label(b), ", ".join(names)], ids, true)
	w.scouting["pedidos"] = keep


## Os melhores nomes para um pedido, pela conta do olheiro (não sorteia nada).
static func search(w: GameWorld, b: Dictionary) -> Array:
	var div := String(b.get("div", ""))
	var reg := String(b.get("reg", ""))
	var perfil := String(b.get("perfil", ""))
	var q := Scouting.quality(w)
	var k := 0.45 + q * 0.002
	var pool: Array = []
	var mark := {}
	for f: Fighter in w.fighters.values():
		if not available(w, f) or (div != "" and f.division != div) or (reg != "" and region_of(f) != reg):
			continue
		var age := w.age_of(f)
		if age > 35 or (perfil == "promessa" and age > 24) or (perfil == "pronto" and not f.is_pro()):
			continue
		if w.is_president() and not f.is_pro() and perfil != "promessa":
			continue
		var view := _seen(w, f, k)
		var lv := float(f.level())
		var score := view * 0.6 + lv * 0.4
		if perfil == "promessa":
			score = view + clampf((24.0 - age) * 0.5, 0.0, 3.0)
		elif perfil == "pronto":
			score = lv * 0.75 + view * 0.25
		mark[f.id] = score
		pool.append(f)
	pool.sort_custom(func(a: Fighter, c: Fighter) -> bool: return float(mark[a.id]) > float(mark[c.id]) if mark[a.id] != mark[c.id] else a.id < c.id)
	return pool.slice(0, 4 if q >= 70.0 else 3)
