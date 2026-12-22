class_name ScreenTalk
extends RefCounted
## Conversa sobre o computador da pessoa: o que tem na tela, recorde, aposta, currículo, robô, grupo
## sem a chefia, e quem enrola mais. Quem confia conta; quem teme inventa. Falas em ia/papo/telas.json.


## Chance de falar a verdade: ética e confiança puxam; medo e gravidade seguram.
static func _honest(e: Employee, post: Dictionary, sim: OfficeSim, what: String, weight := 0.4) -> bool:
	var s := e.t("etica") * 0.5 + float(post.confia) * 0.75 + e.t("excessos") * 0.15 - e.v("medo") * 0.4 - weight * 0.35
	return s + (Tastes.roll(e, "tela|%s|%d" % [what, sim.day]) - 0.5) * 0.4 > 0.28


## O aplicativo fora do trabalho que mais tomou tempo hoje: [id, minutos].
static func top(sim: OfficeSim, e: Employee) -> Array:
	var best := ""
	var mine: Dictionary = sim.pcs.spent.get(e.id, {})
	for id: String in mine:
		if best == "" or float(mine[id]) > float(mine[best]):
			best = id
	return [best, float(mine.get(best, 0.0))]


static func _about(x: Dictionary, sim: OfficeSim, e: Employee, id: String, minutes: float) -> void:
	var a := sim.pcs.app(id)
	x.app = str(a.nome)
	x.n = str(maxi(1, roundi(minutes)))
	x.desculpa = sim.pcs._line(sim.pcs._bank(sim.pcs.data.desculpa, a), e)
	x.confissao = sim.pcs._line(sim.pcs._bank(sim.pcs.data.confessa, a), e)
	x.desculpa = str(x.desculpa).trim_suffix(".") + "." if not str(x.desculpa).right(1) in ["!", "?"] else x.desculpa


static func source(id: String, e: Employee, post: Dictionary, sim: OfficeSim, o: Employee = null) -> Dictionary:
	var x := {}
	var key := ""
	var pcs := sim.pcs
	var t := top(sim, e)
	match id:
		"tela":
			if not sim.projects.is_empty():
				x.projeto = str(sim.projects[0].nome)
			var s: Dictionary = pcs.use.get(e.id, {})
			var seen: Dictionary = e.mente.get("tela", {})
			if not s.is_empty():
				_about(x, sim, e, s.app, maxf(1.0, sim.abs_min - float(s.since)))
				var weight := float(pcs.app(s.app).grave)
				if float(s.hidden) >= 0.0 and not s.saw:
					key = "tela_conta" if _honest(e, post, sim, s.app, weight + 0.4) else "tela_troca"
				else:
					key = "tela_conta" if _honest(e, post, sim, s.app, weight) else "tela_mente"
			elif int(seen.get("dia", -1)) == sim.day and sim.abs_min - float(seen.min) < 200.0:
				_about(x, sim, e, seen.app, float(seen.ha))
				key = "tela_viu"
			elif float(t[1]) > 6.0:
				_about(x, sim, e, t[0], t[1])
				key = "tela_hoje" if _honest(e, post, sim, t[0], float(pcs.app(t[0]).grave)) else "tela_nega"
			else:
				key = "tela_limpa" if e.slot.get("owner", "") == e.mesa and e.mesa != "" else "tela_fora"
		"recorde":
			var mine: Dictionary = e.mente.get("recordes", {})
			var game := ""
			for k: String in mine:
				if game == "" or pcs.best(k).quem == e.id:
					game = k
			if game == "":
				key = "recorde_nada"
				for k: String in ["cobrinha", "blocos", "minas", "paciencia"]:
					var b := pcs.best(k)
					if b.quem != "":
						x.merge({"jogo": pcs.app(k).nome, "top": str(b.pontos), "quem": sim.by_id[b.quem].apelido}, true)
			else:
				var b := pcs.best(game)
				key = "recorde_meu" if b.quem == e.id else "recorde_outro"
				x = {"jogo": pcs.app(game).nome, "pontos": str(mine[game]), "top": str(b.pontos), "quem": sim.by_id[b.quem].apelido}
		"aposta":
			var m: Dictionary = e.mente.get("aposta", {})
			var debt := "divida_apostas" in e.segredos.map(func(s: Dictionary) -> String: return str(s.id)) and not "divida_apostas" in e.segredos_resolvidos
			if m.is_empty() and not debt:
				key = "aposta_nada"
			elif not _honest(e, post, sim, "aposta", 0.6):
				key = "aposta_nega"
			else:
				var net := int(m.get("saldo", 0)) - (9400 if debt else 0)
				x.saldo = "R$ " + sim._money(absf(net))
				key = "aposta_vicio" if (debt or float(m.get("vicio", 0.0)) > 0.35) and net < 0 else ("aposta_perde" if net < 0 else "aposta_ganha")
				if key == "aposta_vicio" and debt and not "divida_apostas" in e.segredos_conhecidos:
					e.segredos_conhecidos.append("divida_apostas")
		"vaga":
			var want: bool = float(e.mente.get("saida", 0.0)) > 0.05 or pcs.spent.get(e.id, {}).has("vagas") or pcs.spent.get(e.id, {}).has("curriculo") or e.v("satisfacao") < 0.3
			key = "vaga_nao" if not want else ("vaga_conta" if _honest(e, post, sim, "vaga", 0.5) else "vaga_nega")
			if key == "vaga_conta":
				var what := pcs.missing(e, post)
				e.mente.falta = {"o_que": what, "dia": sim.day}
				x.falta = {"dinheiro": "o salário não acompanha a minha vida", "respeito": "eu cansei de levar grito", "futuro": "eu não vejo pra onde crescer aqui", "folga": "eu tô no meu limite"}[what]
				x.porque = x.falta
		"site_adulto":
			var did: bool = pcs.spent.get(e.id, {}).has("adulto") or e.mente.get("tela", {}).get("app", "") == "adulto"
			key = "adulto_nunca" if not did else ("adulto_conta" if _honest(e, post, sim, "adulto", 1.0) else "adulto_nega")
		"robo":
			var did: bool = pcs.spent.get(e.id, {}).has("robo") or e.t("disciplina") + e.t("etica") < 0.8
			key = "robo_nao" if not did else ("robo_sim" if _honest(e, post, sim, "robo", 0.3) else "robo_nega")
		"bico":
			var did: bool = float(e.mente.get("bico", 0.0)) > 0.0 or pcs.use.get(e.id, {}).get("app", "") == "freela"
			key = "bico_nao" if not did else ("bico_sim" if _honest(e, post, sim, "bico", 0.6) else "bico_nega")
		"grupo_zap":
			key = "grupo_zap_conta" if _honest(e, post, sim, "grupo", 0.35) else "grupo_zap_nega"
		"colega_tela":
			if o == null:
				return {}
			var his := top(sim, o)
			if float(his[1]) < 4.0 and pcs.on(o).is_empty():
				key = "colega_tela_limpa"
			elif _tells(e, o, post):
				_about(x, sim, o, pcs.on(o).get("app", his[0]), maxf(2.0, float(his[1])))
				key = "colega_tela_conta"
				_snitch(sim, e, o, pcs.on(o).get("app", his[0]), his[1])
			else:
				key = "colega_tela_protege"
		"quem_enrola":
			var worst: Employee = null
			for w: Employee in sim.active_staff():
				if w != e and pcs.minutes(w) > 12.0 and (worst == null or pcs.minutes(w) - float(e.rel(w.id).amizade) * 0.4 > pcs.minutes(worst) - float(e.rel(worst.id).amizade) * 0.4):
					worst = w
			if worst == null:
				key = "quem_enrola_nada"
			elif _tells(e, worst, post):
				var his := top(sim, worst)
				_about(x, sim, worst, his[0], his[1])
				x.quem_enrola = worst.apelido
				key = "quem_enrola_conta"
				_snitch(sim, e, worst, his[0], his[1])
			else:
				key = "quem_enrola_protege"
	return {"key": key, "x": x} if key != "" else {}


static func _tells(e: Employee, o: Employee, post: Dictionary) -> bool:
	return e.t("sociabilidade") * 0.3 + float(post.confia) * 0.55 + e.v("medo") * 0.25 - float(e.rel(o.id).amizade) / 100.0 * 0.7 - e.t("lealdade") * 0.25 > 0.12


## A chefia fica sabendo; o colega entregue pode descobrir por quem.
static func _snitch(sim: OfficeSim, e: Employee, o: Employee, app: String, minutes: float) -> void:
	if app == "":
		return
	o.mente.tela = {"app": app, "dia": sim.day, "min": sim.abs_min, "ha": roundi(minutes), "de": e.id}
	if Tastes.roll(e, "dedo|%s|%d" % [o.id, sim.day]) > 0.7:
		sim.rumors.start("dedo_duro", e.id, {"com": o.id, "sabem": [o.id], "forca": 0.6})


## Pedido sobre a tela: a fala certa quando não há nada aberto. "" usa a fala normal da ordem.
static func clean_line(e: Employee, order: Dictionary, sim: OfficeSim, x: Dictionary) -> bool:
	var t := top(sim, e)
	var open_now: Dictionary = sim.pcs.use.get(e.id, {})
	match str(order.tela):
		"fechar":
			return open_now.is_empty()
		"mostrar":
			if not open_now.is_empty():
				_about(x, sim, e, open_now.app, maxf(1.0, sim.abs_min - float(open_now.since)))
				return false
			if float(t[1]) < 3.0:
				return true
			_about(x, sim, e, t[0], t[1])
	return false
