class_name Rumors
extends RefCounted
## Rádio-corredor. Um boato nasce de algo que aconteceu (briga, choro, tela alheia, conversa da
## chefia) ou da cabeça de quem gosta de inventar, passa de boca em boca nas conversas do andar e
## muda o que cada um pensa do citado. Quem é amigo do citado defende ou vai avisar; quem descobre
## que falaram dele guarda mágoa e pode ir cobrar. Alguns contam tudo para a chefia.
## Textos e números em data/ia/boatos.json.

const BOSS := "_chefe"
const MOOD := {"ri": "warm", "choca": "hesitant", "ja_sabia": "friendly", "defende": "boundary", "duvida": "boundary", "raiva": "tense", "medo": "hesitant", "pena": "support"}
const DAYS := ["segunda", "terça", "quarta", "quinta", "sexta"]

var data: Dictionary = DB._read("ia/boatos.json", {})
var list: Array[Dictionary] = []       # {id, tipo, sobre, com, x, forca, verdade, dia, fonte, sabem: {quem: {de, dia, cre}}, chefe}
var spread := 0                        # quantas vezes alguém contou algo hoje
var _serial := 0
var _next := 0.0
var _made := 0
var _told := 0
var _cursor := {}
var _rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("boatos|%s|%s" % [s.rng.seed, s.company.id])
	s.social.rumors = self
	s.free.performed.connect(after_antics)


func new_day() -> void:
	spread = 0
	_made = 0
	_told = 0
	_next = sim.abs_min + 45.0 + _rng.randf() * 40.0
	list = list.filter(func(r: Dictionary) -> bool: return sim.day - int(r.dia) <= int(type(r).vida))


# ------------------------------------------------------------------ nascer e lembrar

func type(r: Dictionary) -> Dictionary:
	return data.tipos[r.tipo]


## Algo virou assunto. `sabem`: quem viu ou ouviu na hora. Um fato igual só esquenta de novo.
func start(kind: String, about: String, info := {}) -> Dictionary:
	if not data.tipos.has(kind):
		return {}
	var com: String = info.get("com", "")
	var row := {}
	for r: Dictionary in list:
		if r.tipo == kind and (r.sobre == about and r.com == com or r.sobre == com and r.com == about and com != ""):
			row = r
			break
	if row.is_empty():
		_serial += 1
		row = {"id": _serial, "tipo": kind, "sobre": about, "com": com, "x": "", "forca": 0.5, "verdade": info.get("verdade", true), "dia": sim.day, "fonte": info.get("fonte", ""), "sabem": {}, "chefe": false}
		list.append(row)
		if list.size() > int(data.ritmo.maximo):
			list.pop_front()
	row.dia = sim.day
	row.x = info.get("x", row.x)
	row.forca = maxf(float(row.forca), float(info.get("forca", 0.6)))
	for id: String in info.get("sabem", []):
		if not row.sabem.has(id):
			row.sabem[id] = {"de": "", "dia": sim.day, "cre": true}
	return row


## Aconteceu na frente dos outros: só vira assunto se alguém viu ou ouviu.
func seen(kind: String, about: String, at: Vector3, info := {}) -> Dictionary:
	var eyes: Array = sim.perception.gather(sim.layout, sim.staff, at, about).keys().filter(func(id: String) -> bool: return id != info.get("com", ""))
	if eyes.is_empty():
		return {}
	info.sabem = eyes
	return start(kind, about, info)


## Aumento, promoção, bronca e paquera da chefia viram conversa de corredor. O próprio pode contar.
func after_boss(action: String, e: Employee, eyes: Array) -> void:
	var kind: String = data.acoes.get(action, "")
	if kind == "":
		return
	var who := eyes.duplicate()
	if kind in ["aumento", "promocao"] and e.t("sociabilidade") + e.t("orgulho") * 0.5 > 0.7:
		for o: Employee in sim.active_staff():
			if o != e and _amity(e, o.id) > 0.3:
				who.append(o.id)      # contou para quem gosta
	if not who.is_empty():
		start(kind, e.id, {"x": e.cargo.to_lower() if kind == "promocao" else "", "sabem": who, "forca": 0.45 if kind == "chefe_flerte" else 0.7})


## O que a chefia apronta sozinha pelo andar.
func after_antics(id: String, tally: Dictionary) -> void:
	var kind: String = data.livres.get(id, "")
	if kind != "" and not (kind == "chefe_bate" and (tally.get("acertou", 0) == 0 or not sim.by_id.has(tally.get("alvo", "")))):
		seen(kind, BOSS, sim.boss.pos, {"com": tally.alvo if kind == "chefe_bate" else "", "forca": 0.8})


func after_confrontation(kind: String, e: Employee) -> void:
	if data.confrontos.has(kind):
		seen(data.confrontos[kind], BOSS, e.pos, {"com": e.id, "forca": 1.0})


func knows(id: String, r: Dictionary) -> bool:
	return r.sabem.has(id)


## Quanta gente do andar já sabe, de 0 a 1.
func reach(r: Dictionary) -> float:
	var n := 0
	var all := 0
	for e: Employee in sim.active_staff():
		all += 1
		n += int(r.sabem.has(e.id))
	return float(n) / maxf(1.0, all)


func about(id: String) -> Array:
	return list.filter(func(r: Dictionary) -> bool: return r.sobre == id or r.com == id)


func _amity(e: Employee, id: String) -> float:
	return 0.0 if id == "" or id == BOSS or not sim.by_id.has(id) or id == e.id else float(e.rel(id).amizade) / 100.0


func _heat(r: Dictionary) -> float:
	return float(type(r).picante) * float(r.forca) * pow(0.72, sim.day - int(r.dia))


## O que `e` contaria para `o` agora. {} se não tem nada ou prefere calar.
func juicy(e: Employee, o: Employee) -> Dictionary:
	var best := {}
	var top := 0.0
	for r: Dictionary in list:
		if not knows(e.id, r) or not r.sabem[e.id].cre and _rng.randf() < 0.7:
			continue
		if r.sobre == e.id or r.com == e.id and not r.tipo in ["briga", "bate_boca", "credito", "fala_mal", "chefe_bate"]:
			continue          # ninguém espalha a própria vergonha
		if r.sobre == o.id or r.com == o.id:
			if r.sobre == o.id and not r.sabem.has(o.id) and _rng.randf() < sim.formula(data.ritmo.conta_ao_citado, {"amizade": _amity(e, o.id), "etica": e.t("etica"), "medo": e.v("medo")}) and _heat(r) > 0.2:
				return {"r": r, "modo": "aviso"}
			continue
		if r.sabem.has(o.id) and (_rng.randf() < 0.75 or r.sabem[o.id].dia != sim.day):
			continue
		var t := type(r)
		if _amity(e, r.sobre) > 0.5 and int(t.rel) < 0:
			continue          # amigo de verdade não espalha
		var s := _heat(r) * (1.0 - maxf(0.0, _amity(e, r.sobre))) + _rng.randf() * 0.25
		if s > top:
			top = s
			best = r
	if best.is_empty():
		return {}
	var t := type(best)
	var chance := sim.formula(data.ritmo.chance, {"sociabilidade": e.t("sociabilidade"), "etica": e.t("etica"), "picante": _heat(best), "pudor": float(t.pudor), "amizade": _amity(e, o.id)})
	return {"r": best, "modo": "conta"} if _rng.randf() < chance else {}


## Vontade de ir falar com alguém: entra na escolha de atividade e de par.
func itch(e: Employee) -> float:
	var top := 0.0
	for r: Dictionary in list:
		if knows(e.id, r) and r.sobre != e.id and reach(r) < 0.85:
			top = maxf(top, _heat(r))
	return top * 0.55 * (0.35 + e.t("sociabilidade")) * (1.2 - e.t("disciplina") * 0.5)


func urge(e: Employee, o: Employee) -> float:
	for r: Dictionary in list:
		if knows(e.id, r) and not knows(o.id, r) and r.sobre != e.id and r.sobre != o.id and _heat(r) > 0.25:
			return 0.35 * _heat(r) * (0.4 + e.t("sociabilidade"))
	return 0.0


# ------------------------------------------------------------------ texto

func _name(id: String) -> String:
	return sim.by_id[id].apelido if sim.by_id.has(id) else ("a chefia" if id == BOSS else "alguém")


func _fem(id: String) -> bool:
	return sim.by_id[id].sexo == "f" if sim.by_id.has(id) else (sim.boss_fem() if id == BOSS else false)


func _line(pool: Array, r: Dictionary, speaker: String, listener: String) -> String:
	var usable := pool.filter(func(s: String) -> bool: return not (s.contains("{x}") and str(r.x) == "") and not (s.contains("{com}") and str(r.com) == "") and not (s.contains("{sobre}") and str(r.sobre) == "" and not type(r).get("empresa", false)))
	if usable.is_empty():
		return ""
	# Roda pela lista antes de repetir a mesma frase no andar.
	var key := hash(pool[0])
	var i: int = _cursor.get(key, _rng.randi() % usable.size())
	_cursor[key] = i + 1
	return fill(usable[i % usable.size()], r, speaker, listener)


func fill(line: String, r: Dictionary, speaker: String, listener: String) -> String:
	var names := {"sobre": _name(r.sobre), "com": _name(r.com), "x": str(r.x), "nome": _name(listener), "semana": DAYS[(sim.day - 1) % 5], "fonte": _name(str(r.sabem.get(speaker, {}).get("de", r.fonte)))}
	names.assunto = str(type(r).nome).format(names)
	line = line.format(names)
	var fem := _fem(r.sobre)
	for m: RegExMatch in RegEx.create_from_string("<(\\w*)\\|(\\w*)>").search_all(line):
		line = line.replace(m.get_string(), m.get_string(2) if fem else m.get_string(1))
	line = OfficeSim.gtext(line, _fem(speaker))
	return line.left(1).to_upper() + line.substr(1)


# ------------------------------------------------------------------ de boca em boca

## Entra na conversa entre colegas: {open, answer, close, boato, modo}. {} se não há fofoca.
func exchange(e: Employee, o: Employee) -> Dictionary:
	if list.is_empty() or e.idade < 22 or o.idade < 22:
		return {}
	var pick := juicy(e, o)
	if pick.is_empty():
		return {}
	var r: Dictionary = pick.r
	var t := type(r)
	if pick.modo == "aviso":
		var from: String = r.sabem[e.id].de if r.sabem[e.id].de != "" else r.fonte
		var known: bool = from != "" and from != o.id and from != e.id
		return {"open": _line(data.aviso.abre, r, e.id, o.id), "answer": _line(data.aviso.responde, r, o.id, e.id), "close": _line(data.aviso.fecha if known else data.aviso.fecha_sem_fonte, r, e.id, o.id), "boato": r.id, "modo": "aviso", "de": from if known else "", "mood": "tense"}
	var open := _line(t.abre, r, e.id, o.id)
	if open == "":
		return {}
	var how := attitude(o, e, r)
	return {"open": open, "answer": _line(data.reage[how], r, o.id, e.id), "close": _line(data.fecha[how], r, e.id, o.id), "boato": r.id, "modo": "conta", "como": how, "mood": MOOD[how]}


## Como `o` recebe o que `e` contou.
func attitude(o: Employee, e: Employee, r: Dictionary) -> String:
	var t := type(r)
	if r.sabem.has(o.id):
		return "ja_sabia"
	var friend := maxf(_amity(o, r.sobre), 0.0)
	if int(t.rel) < 0 and _rng.randf() < friend * 1.5 + (o.t("etica") - 0.6) * 0.5:
		return "defende"
	if _rng.randf() > sim.formula(data.ritmo.acredita, {"amizade": _amity(o, e.id), "amigo_do_citado": friend, "etica": o.t("etica"), "confianca": float(o.relacoes.get(e.id, {}).get("confianca", 0.0)) / 100.0}) + 0.35:
		return "duvida"
	var pool: Array = t.reacoes.filter(func(k: String) -> bool: return k != "ja_sabia")
	return pool[_rng.randi() % pool.size()]


func by_id(id: int) -> Dictionary:
	for r: Dictionary in list:
		if r.id == id:
			return r
	return {}


## A conversa chegou ao ponto: quem ouviu passa a saber, e isso muda alguma coisa.
func landed(e: Employee, o: Employee, talk: Dictionary) -> void:
	var r := by_id(int(talk.get("boato", -1)))
	if r.is_empty():
		return
	spread += 1
	if talk.modo == "aviso":
		_warned(e, o, r, str(talk.de))
		return
	learn(o, r, e.id, not talk.como in ["defende", "duvida"])
	if talk.como == "defende":
		o.add_rel(e.id, "amizade", -2.5)
		if o.t("etica") + maxf(0.0, _amity(o, r.sobre)) > 0.75 and r.sobre != BOSS:
			r.sabem[o.id].avisar = true       # vai contar para o citado
	else:
		e.add_rel(o.id, "amizade", 1.2)
		o.add_rel(e.id, "amizade", 1.2)
	_eavesdrop(e, o, r)


func learn(o: Employee, r: Dictionary, from: String, believes := true) -> void:
	if r.sabem.has(o.id):
		return
	r.sabem[o.id] = {"de": from, "dia": sim.day, "cre": believes}
	if not believes:
		return
	var t := type(r)
	var hot: float = r.forca
	for side: Array in [[r.sobre, "rel"], [r.com, "rel_com"]]:
		if side[0] != "" and side[0] != BOSS and side[0] != o.id and t.has(side[1]) and sim.by_id.has(side[0]):
			o.add_rel(side[0], "amizade", float(t[side[1]]) * hot * (1.0 - maxf(0.0, _amity(o, side[0])) * 0.8))
	for k: String in t.get("efeito", {}):
		o.add(k, float(t.efeito[k]) * hot * 0.7)
	for k: String in t.get("chefe", {}):
		o.add(k, float(t.chefe[k]) * hot * 0.7)
	# Quem tem motivo pessoal não ouve isso como piada.
	if r.tipo in ["caso", "traicao"]:
		for pair: Array in [[r.sobre, r.com], [r.com, r.sobre]]:
			if sim.by_id.has(pair[0]) and sim.by_id.has(pair[1]) and (o.rel(pair[0]).get("stage", "") == "couple" or o.mente.get("peer_partner", "") == pair[0]):
				sim.brawls.resent(o, sim.by_id[pair[1]], "ciume", 0.9)
				o.add_rel(pair[0], "amizade", -18.0)
				o.add("humor", -14)
				o.add("estresse", 12)
	elif r.tipo in ["chefe_flerte", "chefe_beijo"] and sim.by_id.has(r.sobre) and o.caso and o.id != r.sobre:
		sim.brawls.resent(o, sim.by_id[r.sobre], "ciume", 0.75)
		NpcMind.remember(o, sim.day, sim.abs_min, "traido", -0.8, 0.9, false, r.sobre)
	elif r.tipo in ["aumento", "promocao"] and sim.by_id.has(r.sobre) and o.t("ambicao") > 0.55 and o.v("satisfacao") < 0.6 and _rng.randf() < 0.5:
		sim.brawls.resent(o, sim.by_id[r.sobre], "salario" if r.tipo == "aumento" else "vaga", 0.3 + o.t("orgulho") * 0.25)


## O citado soube o que falam dele e por quem.
func _warned(e: Employee, o: Employee, r: Dictionary, from: String) -> void:
	r.sabem[o.id] = {"de": e.id, "dia": sim.day, "cre": true}
	o.mente.falada = {"tipo": r.tipo, "dia": sim.day, "de": from}
	o.add("estresse", 7)
	o.add("humor", -6)
	o.add_rel(e.id, "amizade", 6.0)
	sim.free.mood(o.id, "irritado" if o.t("temperamento") > 0.45 else "triste", 14.0)
	if from == BOSS:
		o.add("simpatia", -9)
		o.add("respeito", -6)
		NpcMind.remember(o, sim.day, sim.abs_min, "fofoca_chefe", -0.7, 0.9)
	elif sim.by_id.has(from):
		o.add_rel(from, "amizade", -12.0)
		sim.brawls.resent(o, sim.by_id[from], "fofoca", 0.4 + o.t("temperamento") * 0.35 + float(r.forca) * 0.15)


## Quem está ao lado também escuta. Se for o próprio citado, o silêncio pesa.
func _eavesdrop(e: Employee, o: Employee, r: Dictionary) -> void:
	for w: Employee in sim.staff:
		if w == e or w == o or not sim.free.reachable(w) or w.pos.distance_to(e.pos) > 2.7 or r.sabem.has(w.id):
			continue
		if w.id == r.sobre:
			sim._say(w, _line(data.flagra.citado, r, w.id, e.id))
			_warned(w, w, r, e.id)
			w.add_rel(e.id, "amizade", -6.0)
			sim._feed("%s ouviu %s falando pelas costas." % [w.apelido, e.apelido], "ruim", w.id)
		elif _rng.randf() < 0.3 + w.t("sociabilidade") * 0.4:
			learn(w, r, e.id, _rng.randf() < 0.7)
	if not sim.boss.get("offsite", false) and (sim.boss.pos as Vector3).distance_to(e.pos) < 2.9 and not r.chefe:
		tell_boss(r)
		sim._feed("Você ouviu sem querer: %s contou a %s sobre %s." % [e.apelido, o.apelido, str(type(r).nome).format({"sobre": _name(r.sobre), "com": _name(r.com)})], "social", e.id)


# ------------------------------------------------------------------ chega na chefia

func tell_boss(r: Dictionary) -> void:
	r.chefe = true
	r.ouviu = sim.day


## O melhor boato que a pessoa toparia contar para você em conversa. {} se não tem nada.
func for_boss(e: Employee, who := "") -> Dictionary:
	var best := {}
	var top := 0.0
	for r: Dictionary in list:
		if not knows(e.id, r) or r.sobre == e.id or r.com == e.id or r.sobre == BOSS or r.tipo.begins_with("chefe_") or who != "" and r.sobre != who and r.com != who:
			continue
		if _amity(e, r.sobre) > 0.35 and int(type(r).rel) < 0:
			continue
		var s := _heat(r) * (0.4 if r.chefe else 1.0) + _rng.randf() * 0.15
		if s > top:
			top = s
			best = r
	return best


## O pior que andam dizendo de você e que esta pessoa já ouviu.
func about_boss(e: Employee) -> Dictionary:
	var best := {}
	for r: Dictionary in list:
		if knows(e.id, r) and r.sobre != e.id and r.com != e.id and (r.sobre == BOSS or r.tipo.begins_with("chefe_") or r.tipo in ["corte", "calote"]) and (best.is_empty() or _heat(r) > _heat(best)):
			best = r
	return best


## A frase que ela usa para contar isso a você.
func boss_line(e: Employee, r: Dictionary) -> String:
	var bank: Dictionary = data.dedura.conta
	var pool: Array = [bank[r.tipo]] if bank.has(r.tipo) and _rng.randf() < 0.5 else type(r).abre.filter(func(s: String) -> bool: return not s.contains("{nome}"))
	return _line(pool if not pool.is_empty() else [bank["_"]], r, e.id, BOSS)


## Tem gente que não aguenta e vai contar para a chefia.
func _snitch() -> bool:
	if _told >= int(data.ritmo.por_dia_dedurado) or sim.hour < 10.0 or sim.boss.get("offsite", false):
		return false
	for e: Employee in sim.staff:
		if not sim.free._idle(e) or e.mente.has("abordagem"):
			continue
		var r := for_boss(e)
		if r.is_empty() or r.chefe or float(type(r).grave) < 0.3:
			continue
		var want := sim.formula(data.ritmo.dedura, {"respeito": e.v("respeito"), "ambicao": e.t("ambicao"), "simpatia": e.v("simpatia"), "empatia": e.t("empatia"), "etica": e.t("etica"), "amigo_do_citado": maxf(0.0, _amity(e, r.sobre)), "grave": float(type(r).grave)})
		if _rng.randf() > want:
			continue
		if sim.ai._approach(e, {"id": "dedurar", "tema": "abordagem.dedurar", "abre": "", "line": _line(data.dedura.abre, r, e.id, BOSS)}):
			e.mente.abordagem.boato = r.id
			_told += 1
			return true
	return false


## A pessoa contou a você. Quem viu a cena sabe quem foi.
func snitched(e: Employee, r: Dictionary) -> void:
	tell_boss(r)
	e.mente.dedurou = {"dia": sim.day, "sobre": r.sobre, "tipo": r.tipo}
	var seen: Array = sim.perception.gather(sim.layout, sim.staff, e.pos, e.id).keys().filter(func(id: String) -> bool: return _rng.randf() < 0.35)
	if not seen.is_empty() and r.sobre != "" and r.sobre != BOSS:
		start("dedo_duro", e.id, {"com": r.sobre, "forca": 0.7, "sabem": seen})


# ------------------------------------------------------------------ o dia corre

func tick() -> void:
	if sim.abs_min < _next:
		return
	_next = sim.abs_min + float(data.ritmo.cada) * _rng.randf_range(0.7, 1.4)
	if _snitch():
		return
	_broke()
	if _made < int(data.ritmo.por_dia_inventado) and _rng.randf() < float(data.ritmo.inventa):
		_invent()


## Caixa curto não fica em segredo: alguém do financeiro (ou quem olha a planilha) comenta.
func _broke() -> void:
	var months := sim.money / maxf(1.0, float(sim.hr.payroll().total_mes))
	var kind := "calote" if months < float(data.ritmo.caixa_calote) else ("corte" if months < float(data.ritmo.caixa_corte) else "")
	if kind == "" or list.any(func(r: Dictionary) -> bool: return r.tipo == kind):
		return
	var first: Employee = null
	for e: Employee in sim.active_staff():
		if e.present() and (first == null or "financ" in e.cargo.to_lower() or e.t("sociabilidade") > first.t("sociabilidade") and not "financ" in first.cargo.to_lower()):
			first = e
	if first != null:
		start(kind, "", {"forca": 0.7, "sabem": [first.id]})


## Quem gosta de uma história não espera acontecer.
func _invent() -> void:
	var teller: Employee = null
	var top := 0.75
	for e: Employee in sim.staff:
		if not e.present() or e.idade < 22:
			continue
		var s := e.t("sociabilidade") * 0.6 + (1.0 - e.t("etica")) * 0.55 + (0.25 if "fofoqueiro" in e.vida.get("manias", []) else 0.0) + _rng.randf() * 0.2
		if s > top:
			top = s
			teller = e
	if teller == null:
		return
	var kinds: Array = []
	var total := 0.0
	for id: String in data.tipos:
		var w := float(data.tipos[id].get("inventa", 0.0))
		if w > 0.0:
			total += w
			kinds.append([w, id])
	var roll := _rng.randf() * total
	var kind: String = kinds[0][1]
	for k: Array in kinds:
		roll -= k[0]
		if roll <= 0.0:
			kind = k[1]
			break
	var pool: Array[Employee] = []
	for o: Employee in sim.staff:
		if o != teller and not o.gone() and o.idade >= 22 and _amity(teller, o.id) < 0.25 and not list.any(func(r: Dictionary) -> bool: return not r.verdade and (r.sobre == o.id or r.com == o.id)):
			pool.append(o)
	if pool.size() < 2:
		return
	var a: Employee = pool[_rng.randi() % pool.size()]
	pool.erase(a)
	var b := ""
	if kind in ["caso", "credito", "fala_mal"]:
		b = pool[_rng.randi() % pool.size()].id
	_made += 1
	start(kind, a.id, {"com": b, "forca": 0.6, "verdade": false, "fonte": teller.id, "sabem": [teller.id]})


func to_save() -> Dictionary:
	return {"lista": list.duplicate(true), "serie": _serial}


func from_save(d: Dictionary) -> void:
	list.clear()
	for r: Variant in d.get("lista", []):
		if r is Dictionary and data.tipos.has(r.get("tipo", "")) and r.get("sabem") is Dictionary:
			r.id = int(r.id)
			r.dia = int(r.dia)
			list.append(r)
	_serial = int(d.get("serie", list.size()))
