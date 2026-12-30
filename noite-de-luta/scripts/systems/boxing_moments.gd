extends RefCounted
## Momentos decisivos no boxe (4.23), com a mesma medida do MMA (`FightMoments`): no máximo três por
## luta, um guardado para o último round. No boxe o córner só tem uma ordem por round, então o momento
## gasta essa ordem. O round já foi simulado quando ele é procurado; a tela só o mostra quando a
## imagem chega lá, e `BoxingMatch` refaz dali em diante com a escolha.

const PER_FIGHT := 3
const BEFORE_LAST := 2
const HURT := 0.47
const TIRED := 0.34
const Match := preload("res://scripts/systems/boxing_match.gd")


static func memo() -> Dictionary:
	return {"n": 0, "round": 0, "gas": false, "foe": false}


## O momento deste round, ou {}. `trend` é a conta do córner (positiva = na frente). Devolve
## {"i": lance que a imagem precisa ter mostrado, "t": segundo, "key", "title", "picks"}.
static func find(rd: Dictionary, rounds: int, trend: int, m: Dictionary, names: Array) -> Dictionary:
	var last := int(rd.round) == rounds
	if int(m.n) >= (PER_FIGHT if last else BEFORE_LAST) or int(m.round) == int(rd.round):
		return {}
	var limit := float(rd.limit)
	var beats: Array = rd.beats
	for i in beats.size():
		var b: Dictionary = beats[i]
		var t := float(b.t)
		if String(b.type) == "kd":
			# A contagem corre antes: a escolha é de quem já levantou.
			t += float(b.count)
		if t < 6.0 or t > limit - 14.0:
			continue
		var kind := ""
		match String(b.type):
			"kd":
				kind = "abalou" if int(b.side) == 0 else "abalo"
			"golpe":
				if bool(b.hit) and float((b.rock as Array)[1 - int(b.side)]) >= HURT and float((b.rock as Array)[int(b.side)]) < 0.4:
					kind = "abalou" if int(b.side) == 0 else "abalo"
		if kind == "" and last and t >= limit - 62.0:
			kind = "final"
		if kind == "" and not last and t >= 20.0 and t < limit - 45.0:
			var gas: Array = b.stamina
			if not bool(m.gas) and float(gas[0]) < TIRED:
				kind = "gas"
			elif not bool(m.foe) and float(gas[1]) < TIRED + 0.04 and float(gas[0]) > float(gas[1]) + 0.1:
				kind = "cansou"
		if kind == "":
			continue
		var out := _make(kind, b, limit - t, trend, names)
		out["i"] = i
		out["t"] = t
		return out
	return {}


static func _make(kind: String, b: Dictionary, left: float, trend: int, names: Array) -> Dictionary:
	var me := String(names[0])
	var foe := String(names[1])
	var down := String(b.type) == "kd"
	match kind:
		"abalou":
			return _out(kind, (I18n.t("%s foi à lona") if down else I18n.t("%s sentiu o golpe")) % foe, [
				_pick("acabar", I18n.t("Ir para acabar"), I18n.t("Meio minuto de pressão. Sua guarda abre.")),
				_pick("cortar", I18n.t("Fechar as saídas"), I18n.t("Finta e cerca. Espera a guarda abrir.")),
				_pick("baixo", I18n.t("Bater no corpo"), I18n.t("Tira o fôlego para os próximos rounds."))])
		"abalo":
			return _out(kind, (I18n.t("%s foi à lona") if down else I18n.t("%s sentiu o golpe")) % me, [
				_pick("pare", I18n.t("Amarrar e respirar"), I18n.t("Corta a troca. O árbitro pode descontar ponto.")),
				_pick("sair", I18n.t("Jab e saída"), I18n.t("Gira para longe das cordas. Pontua pouco.")),
				_pick("trocar", I18n.t("Trocar no meio"), I18n.t("Os dois se abrem. Vira a luta ou acaba ali."))])
		"gas":
			return _out(kind, I18n.t("O gás de %s está no fim") % me, [
				_pick("sair", I18n.t("Jab e pernas"), I18n.t("Entrega o round para respirar.")),
				_pick("pare", I18n.t("Amarrar"), I18n.t("Descansa no abraço. Pode custar um ponto.")),
				_pick("trocar", I18n.t("Gastar o que sobrou"), I18n.t("Os dois se abrem. Vira a luta ou acaba ali."))])
		"cansou":
			return _out(kind, I18n.t("%s está sem gás") % foe, [
				_pick("baixo", I18n.t("Bater no corpo"), I18n.t("Tira o que sobrou de fôlego.")),
				_pick("acabar", I18n.t("Ir para acabar"), I18n.t("Meio minuto de pressão. Sua guarda abre.")),
				_pick("cortar", I18n.t("Fechar as saídas"), I18n.t("Finta e cerca. Espera a guarda abrir."))])
	var clock := Fmt.clock(left)
	if trend < 0:
		return _out(kind, I18n.t("%s está atrás a %s do fim") % [me, clock], [
			_pick("aposta", I18n.t("Tudo no nocaute"), I18n.t("Bate até o gongo, sem guarda.")),
			_pick("cortar", I18n.t("Fechar as saídas"), I18n.t("Tenta ganhar o round nas cordas.")),
			_pick("agora", I18n.t("Acelerar nos 30 segundos"), I18n.t("Guarda o gás para o fim."))])
	if trend > 0:
		return _out(kind, I18n.t("%s está na frente a %s do fim") % [me, clock], [
			_pick("sair", I18n.t("Proteger a vantagem"), I18n.t("Jab, giro e pernas até o gongo.")),
			_pick("pare", I18n.t("Amarrar"), I18n.t("Gasta o relógio. Pode custar um ponto.")),
			_pick("aposta", I18n.t("Tudo no nocaute"), I18n.t("Bate até o gongo, sem guarda."))])
	return _out(kind, I18n.t("Luta empatada a %s do fim") % clock, [
		_pick("agora", I18n.t("Acelerar nos 30 segundos"), I18n.t("Guarda o gás para o fim.")),
		_pick("cortar", I18n.t("Fechar as saídas"), I18n.t("Tenta ganhar o round nas cordas.")),
		_pick("aposta", I18n.t("Tudo no nocaute"), I18n.t("Bate até o gongo, sem guarda."))])


static func _out(key: String, title: String, picks: Array) -> Dictionary:
	return {"key": key, "title": title, "picks": picks}


static func _pick(key: String, text: String, note: String) -> Dictionary:
	return {"key": key, "text": text, "note": note}


static func used(m: Dictionary, rd: Dictionary, key: String) -> void:
	m.n = int(m.n) + 1
	m.round = int(rd.round)
	m.gas = bool(m.gas) or key == "gas"
	m.foe = bool(m.foe) or key == "cansou"


## O que a ordem rendeu no resto do round, em uma linha: [1 | 0 | -1, texto]. `from`: placar de
## golpes ({landed, kd} de cada lado) na hora da ordem.
static func outcome(rd: Dictionary, from: Array, result: Dictionary) -> Array:
	if bool(rd.end) and String(result.get("method", "")) in ["KO", "TKO"] and int(result.round) == int(rd.round):
		return [1, I18n.t("Acabou ali.")] if int(result.winner) == 0 else [-1, I18n.t("Custou a luta.")]
	var mine: Dictionary = rd.stats[0]
	var his: Dictionary = rd.stats[1]
	if int(his.kd) > int(from[1].kd):
		return [-1, I18n.t("Foi à lona.")]
	if int(mine.kd) > int(from[0].kd):
		return [1, I18n.t("Derrubou o rival.")]
	if int(mine.get("deductions", 0)) > int(from[0].get("deductions", 0)):
		return [-1, I18n.t("O árbitro tirou um ponto.")]
	var hit := int(mine.landed) - int(from[0].landed)
	var took := int(his.landed) - int(from[1].landed)
	return [signi(hit - took) if absi(hit - took) >= 2 else 0, I18n.t("Acertou %d golpes, levou %d.") % [hit, took]]
