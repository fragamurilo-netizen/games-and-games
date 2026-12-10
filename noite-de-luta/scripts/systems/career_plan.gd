class_name CareerPlan
extends RefCounted
## Plano de carreira: uma meta de doze meses combinada com cada lutador da equipe do jogador
## (estrear, vencer duas, subir dez posições, ganhar o cinturão do circuito, chegar ao UFC, entrar
## no top 15 ou no top 5, disputar ou defender o cinturão). Só entram as metas que cabem em doze
## meses para quem ele é agora (ver `options` e tools/plan_probe.gd). O lutador tem a meta que ele quer (`wish`, pelo jeito
## dele); combinar essa agrada, combinar outra agrada menos.
## Com o plano em dia a moral sobe um pouco; atrasado, pesa. Cumprir rende moral, fama e facilidade
## para renovar; deixar vencer pesa na moral e na renovação. As propostas que ajudam a meta dizem
## isso (`offer_text`, na leitura da proposta).
## Guardado no lutador (`Fighter.plan`, "plan" no save): {g, s, e, w0, d0, r0} e, quando termina,
## {res: "ok" ou "no", at}.

const WEEKS := 52
## Das mais seguras para as mais ousadas, em cada situação (ver `options`).
const GOALS := {
	"estreia": {"t": "Estrear e vencer como profissional", "d": "Uma vitória profissional em doze meses."},
	"vitorias": {"t": "Vencer duas lutas no ano", "d": "Duas vitórias em doze meses, contra quem vier."},
	"subir": {"t": "Subir dez posições no ranking", "d": "Passar dez nomes da categoria em doze meses."},
	"continental": {"t": "Ganhar o cinturão do circuito", "d": "O cinturão do circuito %s, que chama a atenção do %s."},
	"ufc": {"t": "Chegar ao %s", "d": "Um contrato com o %s em doze meses: vencer bem, ir ao Contender Series ou ganhar o cinturão do circuito."},
	"top15": {"t": "Entrar no top 15", "d": "Terminar entre os quinze primeiros do ranking da categoria."},
	"top5": {"t": "Entrar no top 5", "d": "Chegar entre os cinco primeiros, a porta da disputa de cinturão."},
	"cinturao": {"t": "Disputar o cinturão", "d": "Uma luta valendo o cinturão da categoria em doze meses."},
	"defesas": {"t": "Defender o cinturão duas vezes", "d": "Duas defesas do cinturão em doze meses."},
}
## Quem vai atrás do mais ousado e quem prefere o seguro (os outros querem o do meio).
const BOLD := ["falastrao", "matador", "mercenario", "showman", "encrenqueiro", "guerreiro"]
const SAFE := ["cauteloso", "humilde", "nervoso"]


static func title(w: GameWorld, g: String) -> String:
	var t := String((GOALS.get(g, {}) as Dictionary).get("t", g))
	return t % Promotions.top_short() if g == "ufc" else t


static func desc(w: GameWorld, f: Fighter, g: String) -> String:
	var d := String((GOALS.get(g, {}) as Dictionary).get("d", ""))
	if g == "continental":
		return d % [Promotions.circuit_name(Promotions.circuit_of(f)), Promotions.top_short()]
	if g == "ufc":
		return d % Promotions.top_short()
	return d


static func active(f: Fighter) -> bool:
	return not f.plan.is_empty() and not f.plan.has("res")


## As metas que fazem sentido agora, da mais segura para a mais ousada (até três).
static func options(w: GameWorld, f: Fighter) -> Array:
	if not f.is_pro():
		return ["estreia", "vitorias"]
	var r := w.rank_of(f)
	if r == 0:
		return ["vitorias", "defesas"]
	var roster := Promotions.ready(w) and Promotions.on_roster(w, f)
	if Promotions.ready(w) and not roster:
		# Fora do UFC: a fila de quem não tem contrato decide quem entra quando abre vaga.
		var pos := outside_pos(w, f)
		var out: Array = ["vitorias", "subir"]
		if Promotions.circuit_of(f) != "" and pos <= 20:
			out.append("continental")
		if pos <= 6 or Promotions._holds_cont_belt(w, f):
			out.append("ufc")
		if out.size() > 3:
			out.erase("subir")
		return out
	if r >= 1 and r <= 5:
		return ["vitorias", "cinturao"]
	if r >= 1 and r <= 15:
		return ["vitorias", "top5", "cinturao"]
	return ["vitorias", "top15", "top5"]


## Lugar na fila de fora do UFC (1 = o primeiro sem contrato da categoria).
static func outside_pos(w: GameWorld, f: Fighter) -> int:
	var n := 0
	for id: int in w.rankings.get(f.division, []):
		var o := w.fighter(id)
		if o == null or Promotions.on_roster(w, o):
			continue
		n += 1
		if id == f.id:
			return n
	return 999


## A meta que ele quer: o ousado vai atrás da mais alta, o cauteloso da mais segura, os outros da
## do meio (o novato com potencial alto também mira alto).
static func wish(w: GameWorld, f: Fighter) -> String:
	var ops := options(w, f)
	for t: String in BOLD:
		if Persona.has(f, t):
			return String(ops.back())
	for t: String in SAFE:
		if Persona.has(f, t):
			return String(ops[0])
	if ops.size() >= 3:
		return String(ops[1])
	return String(ops.back()) if w.age_of(f) <= 25 or f.potential >= 80.0 else String(ops[0])


## Combina a meta `g` com o lutador. Devolve a frase da reação dele.
static func start(w: GameWorld, f: Fighter, g: String) -> String:
	var want := wish(w, f)
	f.plan = {"g": g, "s": w.week, "e": w.week + WEEKS, "w0": int(f.record["w"]), "d0": f.title_defenses, "r0": w.rank_of(f)}
	var he := "Ela" if f.is_female() else "Ele"
	if g == want:
		Morale.bump(w, f, 5.0, "Combinou o plano que queria")
		return "%s gostou: era o que %s queria. A moral subiu." % [he, "ela" if f.is_female() else "ele"]
	var ops := options(w, f)
	if ops.find(g) < ops.find(want):
		Morale.bump(w, f, -2.0, "Queria um plano mais ousado")
		return "%s topou, mas queria ir atrás de %s." % [he, title(w, want).to_lower()]
	Morale.bump(w, f, 1.0, "Plano de carreira combinado")
	return "%s topou. Achou ousado, mas vai atrás." % he


## A meta saiu?
static func met(w: GameWorld, f: Fighter) -> bool:
	var p := f.plan
	var s := int(p.get("s", 0))
	match String(p.get("g", "")):
		"estreia":
			return f.is_pro() and int(f.record["w"]) > int(p.get("w0", 0))
		"vitorias":
			return int(f.record["w"]) - int(p.get("w0", 0)) >= 2
		"subir":
			var rs := w.rank_of(f)
			var r0 := int(p.get("r0", -1))
			return rs >= 0 and (r0 < 0 or r0 - rs >= 10)
		"ufc":
			return Promotions.on_roster(w, f)
		"top15":
			var r := w.rank_of(f)
			return r >= 0 and r <= 15
		"top5":
			var r5 := w.rank_of(f)
			return r5 >= 0 and r5 <= 5
		"cinturao":
			if w.rank_of(f) == 0:
				return true
			for h: Dictionary in f.history:
				if int(h.get("week", -1)) >= s and bool(h.get("title", false)):
					return true
			return false
		"defesas":
			return f.title_defenses - int(p.get("d0", 0)) >= 2
		"continental":
			for h: Dictionary in f.history:
				if int(h.get("week", -1)) < s or String(h.get("res", "")) != "V":
					continue
				var b := w.bout(int(h.get("bout", -1)))
				if b != null and b.belt != "":
					return true
			return false
	return false


## Quanto da meta já saiu, de 0 a 1 (para dizer se o plano está em dia).
static func progress(w: GameWorld, f: Fighter) -> float:
	var p := f.plan
	match String(p.get("g", "")):
		"vitorias":
			return clampf((int(f.record["w"]) - int(p.get("w0", 0))) / 2.0, 0.0, 1.0)
		"subir":
			var r0s := int(p.get("r0", -1))
			var rn := w.rank_of(f)
			return 1.0 if r0s < 0 and rn >= 0 else clampf(float(r0s - rn) / 10.0, 0.0, 1.0)
		"defesas":
			return clampf((f.title_defenses - int(p.get("d0", 0))) / 2.0, 0.0, 1.0)
		"top15", "top5":
			var target := 15 if String(p["g"]) == "top15" else 5
			var r0 := int(p.get("r0", -1))
			var r := w.rank_of(f)
			var from := float(r0) if r0 > target else 40.0
			var now := float(r) if r > 0 else (0.0 if r == 0 else 45.0)
			return clampf((from - now) / maxf(1.0, from - target), 0.0, 1.0)
	# Metas de um passo só: luta marcada que vale a meta conta meio caminho.
	if met(w, f):
		return 1.0
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and _bout_helps(w, f, b):
		return 0.5
	return 0.0


## Em dia: até a metade do prazo sempre; depois, o progresso não pode ficar muito atrás do tempo.
static func on_track(w: GameWorld, f: Fighter) -> bool:
	if not active(f):
		return true
	var elapsed := float(w.week - int(f.plan["s"])) / float(WEEKS)
	return elapsed < 0.5 or progress(w, f) >= elapsed - 0.25


## Texto curto de onde ele está em relação à meta.
static func status_text(w: GameWorld, f: Fighter) -> String:
	var p := f.plan
	var g := String(p.get("g", ""))
	match g:
		"vitorias":
			return "%d de 2 vitórias" % mini(2, int(f.record["w"]) - int(p.get("w0", 0)))
		"subir":
			var r0t := int(p.get("r0", -1))
			var rt := w.rank_of(f)
			return "%s (era #%d)" % [w.rank_text(f), r0t] if r0t > 0 and rt > 0 else w.rank_text(f)
		"defesas":
			return "%d de 2 defesas" % mini(2, f.title_defenses - int(p.get("d0", 0)))
		"top15", "top5", "cinturao":
			return w.rank_text(f)
		"estreia":
			return "Ainda amador" if not f.is_pro() else "%d-%d-%d no profissional" % [int(f.record["w"]), int(f.record["l"]), int(f.record["d"])]
		"ufc":
			return "Fora do %s" % Promotions.top_short()
		"continental":
			var c := Promotions.cont_champ(w, Promotions.circuit_of(f), f.division)
			return ("Campeão do circuito: %s" % c.short_name()) if c != null else "Cinturão do circuito vago"
	return ""


static func weeks_left(w: GameWorld, f: Fighter) -> int:
	return maxi(0, int(f.plan.get("e", w.week)) - w.week)


## Luta que conta para a meta (marcada ou proposta).
static func _bout_helps(w: GameWorld, f: Fighter, b: Bout) -> bool:
	var ev := w.event(b.event_id)
	match String(f.plan.get("g", "")):
		"estreia", "vitorias":
			return true
		"ufc":
			return ev != null and (ev.tier == 2 or ev.kind == "dwcs")
		"continental":
			return b.belt != ""
		"cinturao", "defesas":
			return b.title
		"top15", "top5", "subir":
			var o := w.fighter(b.other(f.id))
			var ro := w.rank_of(o)
			var me := w.rank_of(f)
			return ro >= 1 and (me < 0 or ro < me + 3)
	return false


## O que a proposta faz pelo plano (vazio se não conta). `read` é o OfferRead.read da proposta.
static func offer_text(w: GameWorld, f: Fighter, o: Dictionary, read: Dictionary) -> String:
	if f == null or not active(f) or not w.is_user_fighter(f):
		return ""
	var ev := w.event(int(o.get("event", -1)))
	var g := String(f.plan["g"])
	match g:
		"estreia":
			return "Vencer cumpre o plano" if not f.is_pro() or int(f.record["w"]) == int(f.plan.get("w0", 0)) else ""
		"vitorias":
			var left := 2 - (int(f.record["w"]) - int(f.plan.get("w0", 0)))
			return "Vencer cumpre o plano" if left <= 1 else "Vencer conta: faltam %d" % left
		"subir":
			var wr0 := int(read.get("win_rank", -1))
			var r0o := int(f.plan.get("r0", -1))
			if wr0 >= 0 and r0o > 0 and r0o - wr0 >= 10:
				return "Vencer cumpre o plano"
			if wr0 >= 0 and wr0 < int(read.get("now", 999)):
				return "Vencer sobe no ranking"
			return ""
		"ufc":
			if ev != null and ev.kind == "dwcs":
				return "Contender Series: vencer bem pode render o contrato"
			if ev != null and ev.tier == 2:
				return "Luta no %s" % Promotions.top_short()
			# Fora do UFC, quem sobe na fila é chamado quando abre vaga.
			var wu := int(read.get("win_rank", -1))
			return "Vencer sobe na fila do %s" % Promotions.top_short() if wu >= 0 and wu < int(read.get("now", 999)) else ""
		"continental":
			return "Vale o cinturão do circuito" if String(o.get("belt", "")) != "" else ""
		"cinturao":
			return "Vale o cinturão" if bool(o.get("title", false)) or bool(o.get("interim", false)) else ""
		"defesas":
			return "Vencer conta como defesa" if bool(o.get("title", false)) else ""
		"top15", "top5":
			var target := 15 if g == "top15" else 5
			var wr := int(read.get("win_rank", -1))
			var now := int(read.get("now", -1))
			if wr >= 0 and wr <= target:
				return "Vencer cumpre o plano"
			if wr >= 0 and (now < 0 or wr < now):
				return "Vencer aproxima do plano"
	return ""


## Fatia a mais (ou a menos) na chance de renovar: quem cumpriu o plano há pouco renova fácil; quem
## viu o plano vencer há pouco desconfia.
static func renew_mod(w: GameWorld, f: Fighter) -> float:
	var res := String(f.plan.get("res", ""))
	var since := w.week - int(f.plan.get("at", -999))
	if res == "ok" and since <= WEEKS:
		return 0.12
	if res == "no" and since <= 26:
		return -0.08
	return 0.0


## O que o plano pesa na moral, para `Morale.factors` ([texto, pontos] ou vazio).
static func morale_factor(w: GameWorld, f: Fighter) -> Array:
	if not active(f):
		return []
	return ["Plano de carreira em dia", 3.0] if on_track(w, f) else ["Plano de carreira atrasado", -4.0]


## Semanal: fecha os planos que saíram ou venceram. Quem saiu da equipe perde o plano.
static func week(w: GameWorld) -> void:
	if w.is_president():
		return
	for f: Fighter in w.fighters.values():
		if f.plan.is_empty():
			continue
		if f.retired or not w.is_user_fighter(f):
			f.plan = {}
			continue
		if not active(f):
			continue
		var g := title(w, String(f.plan["g"])).to_lower()
		if met(w, f):
			f.plan["res"] = "ok"
			f.plan["at"] = w.week
			Morale.bump(w, f, 12.0, "Cumpriu o plano de carreira")
			Fame.add(w, f, 2.0)
			w.add_news("equipe", "%s cumpriu o plano de carreira: %s. Dá para combinar o próximo na ficha." % [f.display_name(), g], [f.id], true)
		elif w.week >= int(f.plan["e"]):
			f.plan["res"] = "no"
			f.plan["at"] = w.week
			var bold := false
			for t: String in BOLD:
				bold = bold or Persona.has(f, t)
			Morale.bump(w, f, -10.0 if bold else -7.0, "O plano de carreira não saiu")
			w.add_news("equipe", "O plano de %s não saiu: %s em doze meses. Dá para combinar outro na ficha." % [f.display_name(), g], [f.id], true)
