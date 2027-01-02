class_name Signing
extends RefCounted
## Contratar e dispensar. O lutador olha a reputação da academia contra o tamanho dele, a
## comissão de empresário (sobre bolsas, bônus e patrocínios), a mensalidade que ele paga para
## treinar aqui, quantas lutas o contrato prende e as luvas (bônus de assinatura). Gente da terra
## assina mais fácil; quem vem de fora olha o alojamento. Recusou, só volta a ouvir propostas
## daqui a quatro semanas.

const CUTS := [0.1, 0.15, 0.2, 0.25, 0.3]
const FIGHTS := [3, 5, 8]
const BONUS := [0.0, 5000.0, 15000.0, 40000.0, 100000.0]
## Quanto da mensalidade cheia de atleta ele paga: bolsa integral, meia ou cheia.
const FEES := [0.0, 0.5, 1.0]


static func status(f: Fighter) -> float:
	return f.level() * 0.75 + f.popularity * 0.25


static func chance(w: GameWorld, f: Fighter, cut: float, fights: int, bonus: float, fee_share: float = 0.0) -> float:
	var t := w.user_team()
	var st := status(f)
	var p := 0.55 + (t.reputation - (st - 28.0)) / 40.0
	p -= (cut - 0.18) * 2.4
	p += bonus / (3000.0 + st * st * 6.0) * 0.4
	p -= (fights - 4) * 0.03
	if f.history.is_empty() and not f.is_pro():
		p += 0.1 # amador quer uma chance
	# Lutador da terra olha se a cidade está com a academia (ver Season).
	p += Season.sign_bonus(w, f)
	p += home_bonus(w, f)
	# Pagar para treinar: o amador aceita; quem já é alguém quer treinar de graça.
	p -= fee_share * (0.04 + maxf(0.0, st - 35.0) / 260.0)
	return clampf(p, 0.02, 0.97)


## Terra: o aluno da casa assina quase sempre; o conterrâneo, bem mais fácil (a língua, a família
## perto), o da mesma cidade mais ainda. Quem vem de outro país pensa duas vezes, a não ser que a
## academia tenha alojamento ou nome no mundo.
static func home_bonus(w: GameWorld, f: Fighter) -> float:
	var t := w.user_team()
	if t == null:
		return 0.0
	if f.from_gym == t.id:
		return 0.3
	var lodge := Facilities.lodging_bonus(t)
	if f.nation == t.nation:
		if t.city != "" and f.city == t.city:
			return 0.18
		if Bio.region(f) != "" and Bio.region(f) == Bio.region_at(t.nation, t.city):
			return 0.14
		return 0.1 + lodge * 0.4
	return -0.1 + lodge + clampf((t.reputation - 55.0) / 250.0, 0.0, 0.1)


## Por que a terra pesa na proposta, em uma linha ("" quando não pesa).
static func home_reason(w: GameWorld, f: Fighter) -> String:
	var t := w.user_team()
	if t == null:
		return ""
	if f.from_gym == t.id:
		return "Cria da casa: treinou aqui como aluno."
	if f.nation == t.nation:
		if t.city != "" and f.city == t.city:
			return "Da mesma cidade da academia: assina mais fácil."
		return "Conterrâneo: assina mais fácil."
	if Facilities.level(t, "aloja") == 0:
		return "Vem de fora e a academia não tem alojamento."
	return "Vem de fora: o alojamento ajuda."


## Mensalidade de atleta de cada opção, por semana.
static func fee_value(w: GameWorld, share: float) -> float:
	return snappedf(Facilities.athlete_fee(w.user_team()) * share, 5.0)


static func chance_label(p: float) -> String:
	if p >= 0.75:
		return "Alta"
	if p >= 0.5:
		return "Boa"
	if p >= 0.3:
		return "Incerta"
	if p >= 0.12:
		return "Baixa"
	return "Quase nenhuma"


static func block_reason(w: GameWorld, f: Fighter) -> String:
	if w.is_president() or w.role == "atleta" or w.user_team() == null:
		return "Este contrato de representação é do modo Empresário."
	if f == null or w.fighter(f.id) != f:
		return "A ficha do atleta não está disponível nesta carreira."
	if f.retired:
		return "Aposentadoria registrada nesta carreira."
	if f.team_id >= 0:
		var t := w.team(f.team_id)
		return "Já representa sua equipe." if w.is_user_fighter(f) else ("Tem contrato com %s." % t.name if t != null else "Tem vínculo ativo com outra equipe.")
	if int(w.sign_block.get(f.id, -1)) > w.week:
		return "Ainda no intervalo de negociação: %s até voltar a ouvir propostas." % Fmt.plural(int(w.sign_block[f.id]) - w.week, "semana", "semanas")
	var booked := w.bout(f.bout_id)
	if booked != null and booked.status == "marcada":
		return "Já tem uma luta assinada; aguarde o card para fazer proposta."
	if Reality.busy(f):
		return "Tem compromisso com uma seletiva ou torneio."
	return ""

## {ok, text}
static func offer(w: GameWorld, f: Fighter, cut: float, fights: int, bonus: float, fee_share: float = 0.0) -> Dictionary:
	var why := block_reason(w, f)
	if why != "":
		return {"ok": false, "text": why}
	var t := w.user_team()
	if bonus > t.balance:
		return {"ok": false, "text": "Não há caixa para pagar essas luvas."}
	if w.rng.randf() >= chance(w, f, cut, fights, bonus, fee_share):
		w.sign_block[f.id] = w.week + 4
		return {"ok": false, "text": "%s recusou a proposta." % f.display_name()}
	f.team_id = t.id
	Alumni.joined(w, f)
	Memoria.assinou(w, f)
	Fase.new_gym(w, f, w.team(f.team_id))
	f.contract = {"cut": cut, "fights": fights}
	if fee_share > 0.0:
		f.contract["fee"] = fee_value(w, fee_share)
	f.training = {"focus": "equilibrado", "intensity": 1}
	f.known = maxf(f.known, 0.45)
	if f.snaps.is_empty():
		CareerStats.snapshot(w, f)
	Morale.bump(w, f, 6.0 + minf(4.0, bonus / 10000.0), "Assinou com a equipe")
	if bonus > 0.0:
		t.add_money(w.week, "Luvas de %s" % f.display_name(), -bonus)
	w.add_news("equipe", "%s assina com %s: %d lutas, %d%% de comissão." % [f.display_name(), t.name, fights, int(round(cut * 100.0))], [f.id], true)
	Season.bump(w, "signed")
	Season.check(w)
	# A primeira luta pela equipe já chega com a assinatura (ver Matchmaker.first_offer).
	Matchmaker.first_offer(w, f)
	return {"ok": true, "text": "%s agora é da %s!" % [f.display_name(), t.name]}


## Chance de ele renovar com esses termos (0–1).
static func renew_chance(w: GameWorld, f: Fighter, cut: float, fights: int) -> float:
	return clampf(chance(w, f, cut, fights, 0.0) + 0.2 + clampf(f.streak, -2, 4) * 0.02 + Morale.renew_mod(f) + CareerPlan.renew_mod(w, f), 0.05, 0.97)


static func renew(w: GameWorld, f: Fighter, cut: float, fights: int) -> Dictionary:
	if w.role == "atleta":
		return {"ok":false,"text":"O fundo de treino já faz parte do seu contrato."}
	var t := w.user_team()
	if w.rng.randf() >= renew_chance(w, f, cut, fights):
		release(w, f, false, "nao_renovou")
		return {"ok": false, "text": "%s não renovou e saiu da equipe." % f.display_name()}
	var fee := float(f.contract.get("fee", 0.0))
	f.contract = {"cut": cut, "fights": fights}
	if fee > 0.0:
		f.contract["fee"] = fee
	Morale.bump(w, f, 4.0, "Contrato renovado")
	return {"ok": true, "text": "%s renovou com a %s." % [f.display_name(), t.name]}


static func release(w: GameWorld, f: Fighter, by_user: bool = true, why: String = "") -> void:
	if w.role == "atleta" and w.is_user_fighter(f):
		return
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		Career.cancel_bout(w, b, "%s saiu da equipe" % f.display_name())
	Alumni.left(w, f, why if why != "" else ("dispensado" if by_user else "saiu"))
	f.team_id = -1
	f.contract = {}
	w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) != f.id)
	if by_user:
		w.add_news("equipe", "%s foi dispensado da equipe." % f.display_name(), [f.id])
		Season.on_release(w, f)
	w.sign_block[f.id] = w.week + 8


## Só a ação explícita do empresário usa este termo. Renovações e saídas
## automáticas conservam o fluxo anterior; não há multa no contrato da academia.
static func exit_snapshot(w: GameWorld, f: Fighter) -> Dictionary:
	if w.is_president() or w.role == "atleta" or f == null or w.fighter(f.id) != f or not w.is_user_fighter(f):
		return {}
	var b := w.bout(f.bout_id)
	var bout_id := b.id if b != null and b.status == "marcada" else -1
	return {"fighter":f.id, "team":f.team_id, "week":w.week, "bout":bout_id,
		"contract":f.contract.duplicate(true), "promotion":f.promo.duplicate(true), "league":f.league.duplicate(true)}


static func exit_text(snapshot: Dictionary) -> String:
	var text := "O contrato com a equipe termina; o vínculo com a organização não muda. Sem multa no caixa. O atleta só ouvirá nova proposta sua em oito semanas."
	if int(snapshot.get("bout", -1)) >= 0:
		text += " A luta já marcada será cancelada."
	return text


static func terminate_user(w: GameWorld, f: Fighter, snapshot: Dictionary) -> Dictionary:
	var current := exit_snapshot(w, f)
	if current.is_empty() or current != snapshot:
		return {"ok":false,"text":"O vínculo ou o calendário mudou. Reveja os termos antes de rescindir."}
	release(w, f, true, "rescindido")
	# Uma oferta da academia não sobrevive à rescisão. Nenhuma opção padrão
	# pode assinar por um atleta que já não pertence à equipe.
	w.decisions = w.decisions.filter(func(d: Dictionary) -> bool: return int(d.get("f", -1)) != f.id)
	return {"ok":true,"text":"Contrato com a equipe rescindido. Caixa e vínculo com a promoção preservados."}



## Fatia dos lutadores em atividade que as academias rivais seguram (é a do mundo novo). Abaixo
## dela, elas contratam profissionais livres para repor o elenco.
const CPU_SHARE := 0.8
## Fatia dos profissionais que pode ficar sem equipe e em atividade (no mundo novo é uns 11%).
## Acima dela, as rivais contratam os melhores desses livres: o número de profissionais cresce com
## os anos e a fatia das rivais, presa aos ativos, não acompanhava (o mercado de livres passava de
## 1,5 vez o do ano 2 no portão de dez anos do presidente).
const FREE_PRO_SHARE := 0.12
## Amador sem equipe a partir desta idade: a academia da terra dele chama para treinar (os mais
## novos ficam no mercado, para o jogador).
const AMATEUR_GYM_AGE := 23
const AMATEUR_GYM_CHANCE := 0.08


## Mensal: as academias rivais contratam os melhores sem equipe, cada um numa do país dele, e
## repõem o elenco que perderam (contrato que acabou, lutador infeliz). Sem a reposição, o elenco das
## rivais encolhia um quarto em quatro anos e o mercado de livres dobrava (tools/decade_gate.gd).
static func cpu_signings(w: GameWorld) -> void:
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.team_id < 0)
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for i in mini(10, free.size()):
		var f: Fighter = free[i]
		if w.rng.randf() < 0.6:
			_cpu_sign(w, f)
	# Reposição: profissionais livres em atividade, do melhor para baixo.
	var active := 0
	var cpu := 0
	var pros := 0
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		active += 1
		if f.is_pro():
			pros += 1
		if f.team_id >= 0 and not w.is_user_fighter(f):
			cpu += 1
	var deficit := int(active * CPU_SHARE) - cpu
	if deficit > 0:
		var want := mini(25, int(ceil(deficit * 0.3)))
		for f: Fighter in free:
			if want <= 0:
				break
			if f.team_id >= 0 or not f.is_pro() or w.week - f.last_fight_week > 52:
				continue
			if _cpu_sign(w, f):
				want -= 1
	# Mercado cheio: profissionais livres em atividade acima da fatia, do melhor para baixo.
	var free_act: Array = free.filter(func(f: Fighter) -> bool: return f.team_id < 0 and f.is_pro() and w.week - f.last_fight_week <= 78)
	var extra := free_act.size() - int(pros * FREE_PRO_SHARE)
	if extra > 0:
		var want2 := mini(25, int(ceil(extra * 0.3)))
		for f: Fighter in free_act:
			if want2 <= 0:
				break
			if _cpu_sign(w, f):
				want2 -= 1
	# Amadores que passaram da idade de promessa sem equipe vão treinar numa academia da terra.
	var y := w.year()
	var m := w.month()
	for f: Fighter in free:
		if f.team_id < 0 and not f.is_pro() and not f.vida.has("cena") and f.age(y, m) >= AMATEUR_GYM_AGE and w.rng.randf() < AMATEUR_GYM_CHANCE:
			_cpu_sign(w, f)


static func _cpu_sign(w: GameWorld, f: Fighter) -> bool:
	var t := WorldGenerator.team_for(w, f, w.rng)
	if t == null:
		return false
	f.team_id = t.id
	Alumni.joined(w, f)
	Fase.new_gym(w, f, w.team(f.team_id))
	f.contract = {"cut": 0.2, "fights": 4}
	return true


## Mensal (1.56.0): as academias rivais também se mexem, como no MMA de verdade. Quem sobe no
## ranking numa academia pequena vai para um grande centro (do país ou de fora, os campos de
## elite) para o camp do cinturão; quem perde três seguidas troca de ares. Sorteio próprio do mês.
static func cpu_moves(w: GameWorld) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "trocas"])
	var elite: Array = w.teams.values().filter(func(t: Team) -> bool: return not t.is_user and t.kind == "academia")
	elite.sort_custom(func(a: Team, b: Team) -> bool: return a.reputation > b.reputation)
	elite = elite.slice(0, 10)
	if elite.is_empty():
		return
	var ids: Array = w.fighters.keys()
	ids.sort()
	var moved := 0
	for fid: int in ids:
		if moved >= 6:
			break
		var f: Fighter = w.fighters[fid]
		if f.retired or not f.is_pro() or f.team_id < 0 or w.is_user_fighter(f) or f.bout_id >= 0:
			continue
		var t := w.team(f.team_id)
		if t == null or t.is_user:
			continue
		var age := w.age_of(f)
		var rk := w.rank_of(f)
		var why := ""
		var dest: Team = null
		if rk >= 1 and rk <= 20 and age <= 32 and not elite.has(t) and r.randf() < 0.025:
			# Para o grande centro: do país dele se houver entre os de elite; senão os de fora.
			var ws: Array = []
			for e: Team in elite:
				ws.append((3.0 if e.nation == f.nation else 1.0) * e.reputation)
			dest = elite[maxi(0, RngUtil.weighted_index(r, ws))]
			why = "vai treinar num grande centro para brigar pelo topo"
		elif f.streak <= -3 and age <= 34 and r.randf() < 0.05:
			var home := WorldGenerator.teams_of(w, f.nation).filter(func(x: Team) -> bool: return x.id != t.id)
			if home.is_empty():
				continue
			dest = home[r.randi_range(0, mini(home.size() - 1, 5))]
			why = "troca de ares depois de %d derrotas seguidas" % -f.streak
		if dest == null or dest.id == t.id:
			continue
		Alumni.left(w, f, "saiu")
		f.team_id = dest.id
		Alumni.joined(w, f)
		Fase.new_gym(w, f, w.team(f.team_id))
		moved += 1
		if rk >= 1 and rk <= 15 or w.is_followed(f):
			w.add_news("mercado", "%s deixa a %s e %s: agora é da %s." % [f.display_name(), t.name, why, dest.name], [f.id])
