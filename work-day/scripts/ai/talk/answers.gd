class_name Answers
extends RefCounted
## Perguntas respondidas com o que é verdade: a vida de quem fala, o estado dos colegas, o que a
## pessoa acha do chefe, projeto, caixa, relógio. Padrões em data/ia/papo/perguntas.json, falas em
## fontes.json. `sim` pode faltar (conversa em casa): aí só valem as perguntas pessoais.

static var bank: Dictionary = {}
static var lines: Dictionary = {}
const WEEKDAY := ["segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira"]
const PLACES := {"banheiro": "banheiro", "copa": "comer", "cozinha": "comer", "refeitorio": "comer", "cafeteira": "cafe", "impressora": "imprimir", "bebedouro": "agua", "filtro": "agua",
	"rh": "rh", "recepcao": "R", "reuniao": "reuniao", "sofa": "descansar", "sinuca": "sinuca", "servidor": "T", "lounge": "L", "descanso": "L", "biblioteca": "A", "arquivo": "A", "almoxarifado": "T", "minha sala": "C", "sala chefe": "C"}


static func boot() -> void:
	if bank.is_empty():
		bank = DB._read("ia/papo/perguntas.json", {})
		lines = DB._read("ia/papo/fontes.json", {})
		var more: Dictionary = DB._read("ia/papo/telas.json", {})
		for group: String in ["eu", "colega", "empresa"]:
			bank[group].append_array(more[group])
		lines.merge(more.fontes)


# ------------------------------------------------------------------ padrões

## Palavras e verbos da oração, para casar com os padrões.
static func bag(f: Dictionary) -> Dictionary:
	var words := {}
	var verbs := {}
	for t: Dictionary in f.toks:
		var n := str(t.n)
		words[n] = true
		if n.contains(" "):
			for w: String in n.split(" ", false):
				words[w] = true
		if t.has("verb") and (t.pos == "v" or t.get("lean", "") == "v"):
			for a: Array in t.verb:
				verbs[a[0]] = true
	if f.verb != "":
		verbs[f.verb] = true
	var text := " " + str(f.norm) + " "
	return {"w": words, "v": verbs, "text": text, "tense": f.tense, "prog": f.get("prog", false)}


static func matches(pattern: String, b: Dictionary) -> float:
	var score := 0.0
	for part: String in pattern.split(" ", false):
		if part.begins_with("!"):
			var no := part.substr(1)
			if (no.begins_with("@") and b.v.has(no.substr(1))) or b.w.has(no):
				return 0.0
			continue
		if part.begins_with("t:"):
			if part.substr(2) != b.tense:
				return 0.0
			score += 0.6
			continue
		if part.begins_with("p:"):
			if not b.prog:
				return 0.0
			score += 0.6
			continue
		var hit := false
		for alt: String in part.split("/", false):
			if (alt.begins_with("@") and b.v.has(alt.substr(1))) or b.w.has(alt):
				hit = true
				break
		if not hit:
			return 0.0
		score += 1.15 if part.contains("@") else 1.0
	return score


static func find(group: String, f: Dictionary, b := {}) -> Dictionary:
	boot()
	if b.is_empty():
		b = bag(f)
	var best := {}
	var top := 0.0
	for q: Dictionary in bank[group]:
		for p: String in q.p:
			var s := matches(p, b)
			if s > top:
				top = s
				best = q
	return {} if best.is_empty() else {"q": best, "score": top}


# ------------------------------------------------------------------ campos da própria pessoa

static func fields(e: Employee, day: int, sim: OfficeSim = null) -> Dictionary:
	var f := {"nome": e.apelido, "nome_completo": e.nome if e.nome != "" else e.apelido, "idade": str(e.idade), "idade_mais": str(e.idade + 34), "cargo": e.cargo.to_lower()}
	for k: String in ["bairro", "irmaos", "pais", "formacao", "primeiro_emprego", "sonho_vida", "medo", "orgulho", "arrependimento", "defeito", "qualidade", "mania", "idioma",
			"instrumento", "danca", "cozinha", "conselho", "vergonha", "lugar_feliz", "ontem", "fds_passado", "planos_hoje", "planos_fds", "comida_hoje", "dormiu"]:
		f[k] = Tastes.fact(e, k, day)
	f.conselho_min = low(f.conselho)
	f.planos_fds_min = low(f.planos_fds)
	f.qualidade_min = low(f.qualidade)
	f.defeito_min = low(f.defeito)
	f.medo_de = f.medo
	f.orgulho_de = f.orgulho
	f.transporte = {"metro": "metrô", "onibus": "ônibus", "carro": "carro", "bike": "bicicleta", "ape": "a pé", "app": "carro de aplicativo", "moto": "moto"}.get(str(e.vida.get("transporte", "")), "ônibus")
	var likes := e.gostos()
	f.hobby = ""
	if not likes.is_empty():
		var said: Array = likes[int(Tastes.roll(e, "hob%d" % day) * likes.size())].get("fala", [])
		f.hobby = Tastes.pick(e, said, "hobfala%d" % day)
	if f.hobby == "":
		f.hobby = "Gosto de ficar em casa vendo série e inventando receita."
	for c: String in ["livro", "serie", "musica", "filme"]:
		var fv := Tastes.fav(e, c)
		f[c] = fv[0]
		f[c + "_motivo"] = cap(fv[1])
	if str(e.vida.get("musica", "")) != "":
		f.musica = str(e.vida.musica)
	var b := Tastes.birthday(e)
	f.aniversario = "%d de %s" % [b[0], Tastes.MONTHS[int(b[1])]]
	f.signo = Tastes.sign_of(e)
	f.saida = Dialogue._fmt_h(e.saida_h)
	var kids := int(e.vida.get("filhos", 0))
	f.filhos = "um filho" if kids == 1 else "%s filhos" % {2: "dois", 3: "três", 4: "quatro"}.get(kids, str(kids))
	var pet: Dictionary = e.vida.get("pet", {})
	f.pet = "%s, %s" % [str(pet.get("nome", "")), e._art(str(pet.get("tipo", "")))] if not pet.is_empty() else ""
	f.time = str(e.vida.get("time", ""))
	f.salario = "R$ " + sim._money(e.salario) if sim != null else ""
	var status := e.relationship_status()
	f.com_quem = {"casado": "Moro com quem casou comigo e aceitou o contrato todo.", "noivo": "Já moro com a pessoa. O casamento é só pra ter festa.", "namorando": "Moro sozinho(a), mas a escova de dente extra já apareceu."}.get(status, "Moro sozinho(a). Eu e o barulho da geladeira.")
	if kids > 0:
		f.com_quem = "Moro com %s. Silêncio é artigo de luxo." % f.filhos
	if sim != null:
		f.nome_chefe = str(sim.boss.get("aparencia", {}).get("nome", "chefe"))
		f.hora = sim.clock_text()
	return f


static func low(s: String) -> String:
	return s if s.length() < 2 else s[0].to_lower() + s.substr(1)


static func cap(s: String) -> String:
	return s if s == "" else s[0].to_upper() + s.substr(1)


# ------------------------------------------------------------------ fontes

## Chave em fontes.json e campos extras para uma pergunta calculada. {} se não se aplica.
static func source(id: String, e: Employee, f: Dictionary, post: Dictionary, sim: OfficeSim, other: Employee = null) -> Dictionary:
	var x := {}
	var key := ""
	match id:
		"vida:estado_civil":
			key = "caso" if e.caso else e.relationship_status()
		"vida:filhos":
			key = "filhos_sim" if int(e.vida.get("filhos", 0)) > 0 else "filhos_nao"
		"vida:pet":
			key = "pet_sim" if not (e.vida.get("pet", {}) as Dictionary).is_empty() else "pet_nao"
		"vida:time":
			key = "time_nao" if str(e.vida.get("time", "não")).begins_with("não") or str(e.vida.get("time", "")) == "" else "time_sim"
		"salario":
			key = "salario_ok" if e.v("satisfacao") > 0.5 else "salario_ruim"
		"empresa_opiniao":
			var s := e.v("satisfacao")
			key = "empresa_boa" if s > 0.6 else ("empresa_media" if s > 0.36 else "empresa_ruim")
		"fazendo":
			key = "fazendo"
			x.fazendo = _doing(e)
		"humor":
			var h := e.v("humor") * 0.6 + e.v("energia") * 0.2 - e.v("estresse") * 0.45 + 0.28
			key = "humor_otimo" if h > 0.72 else ("humor_bom" if h > 0.5 else ("humor_medio" if h > 0.32 else ("humor_ruim" if h > 0.14 else "humor_pessimo")))
			x.motivo = line_of("motivo_" + _why_mood(e, post), e, sim)
			x.porque = {"estresse": "tá tudo acumulado em cima de mim", "energia": "eu não tenho dormido direito", "chefe": "você pegou pesado comigo", "fome": "eu ainda não comi nada", "vida": "tem umas coisas fora daqui me ocupando"}[_why_mood(e, post)]
		"melhoria":
			key = "melhoria_salario" if e.v("satisfacao") < 0.4 else ("melhoria_ritmo" if e.v("estresse") > 0.55 else ("melhoria_clima" if Tastes.roll(e, "melhoria") > 0.5 else "melhoria_nada"))
		"segredo":
			key = "segredo_conta" if float(post.confia) > 0.55 and float(post.raiva) < 0.35 else "segredo_nao"
			x.segredo = Tastes.fact(e, "vergonha") + "."
		"paixao":
			key = "paixao_chefe" if e.atracao_chefe > 0.45 and not e.recusou else ("paixao_colega" if _crush(e) != "" else "paixao_nada")
		"amigo", "rival":
			var o: Employee = sim.ai.dialogue._friend(e) if id == "amigo" and sim != null else (sim.ai.dialogue._rival(e) if sim != null else null)
			key = id + ("_sim" if o != null else "_nao")
			if o != null:
				x[id] = o.apelido
				x.inicial = o.apelido.left(1)
		"sair":
			var s := e.v("satisfacao") + float(post.confia) * 0.4 - e.v("estresse") * 0.3
			key = "sair_nao" if s > 0.55 else ("sair_talvez" if s > 0.3 else "sair_sim")
		"ambicao":
			key = "ambicao_sim" if e.t("ambicao") > 0.5 else "ambicao_nao"
		"oferta_cafe":
			key = "cafe_nao" if Tastes.stance(e, "cafe") == "odeia" else "cafe_sim"
		"acha_chefe":
			var s := float(post.confia) + e.v("respeito") * 0.35 - float(post.raiva) * 0.7
			key = "acha_otimo" if s > 0.85 else ("acha_bom" if s > 0.6 else ("acha_medio" if s > 0.38 else ("acha_ruim" if s > 0.12 else "acha_pessimo")))
		"gosta_chefe":
			if f.words > 0 and ("bravo" in f.norm or "brava" in f.norm or "raiva" in f.norm or "chatead" in f.norm):
				key = "brava_sim" if float(post.raiva) > 0.4 else "brava_nao"
				x.motivo_briga = line_of("motivo_chefe", e, sim)
			else:
				var s := e.v("simpatia") - float(post.raiva) * 0.5
				key = "gosta_muito" if s > 0.62 else ("gosta_sim" if s > 0.36 else "gosta_nao")
		"medo_chefe":
			key = "medo_sim" if e.v("medo") > 0.42 else "medo_nao"
		"confia_chefe":
			key = "confia_sim" if float(post.confia) > 0.5 else "confia_nao"
		"aparencia_chefe":
			var s := e.v("simpatia") + e.atracao_chefe * 0.6 - float(post.raiva) * 0.5
			key = "aparencia_boa" if s > 0.55 else ("aparencia_media" if s > 0.3 else "aparencia_ruim")
		_:
			if sim == null:
				return {}
			var got := ScreenTalk.source(id, e, post, sim, other)
			return got if not got.is_empty() else _world(id, e, f, post, sim, other)
	return {"key": key, "x": x}


static func _world(id: String, e: Employee, f: Dictionary, post: Dictionary, sim: OfficeSim, o: Employee) -> Dictionary:
	var x := {}
	var key := ""
	if o != null:
		x.alvo_idade = str(o.idade + int(Tastes.roll(e, o.id) * 5) - 2)
	match id:
		"colega_onde", "colega_fazendo":
			if o == null:
				return {}
			if not o.present():
				key = "colega_fora"
			else:
				key = id
				x.onde = _where(sim, o)
				x.fazendo_alvo = _doing(o)
		"colega_humor":
			if o == null:
				return {}
			var h := o.v("humor") * 0.7 - o.v("estresse") * 0.4 + 0.25
			key = "colega_bem" if h > 0.5 else ("colega_medio" if h > 0.25 else "colega_mal")
		"colega_chefe":
			if o == null:
				return {}
			if e.t("sociabilidade") * 0.6 + float(post.confia) * 0.6 - e.t("etica") * 0.35 < 0.22:
				key = "colega_chefe_nao"
			else:
				var s := o.v("simpatia") - float(NpcMind.posture(o, sim.day).raiva) * 0.5
				key = "colega_chefe_bem" if s > 0.55 else ("colega_chefe_medio" if s > 0.32 else "colega_chefe_mal")
		"colega_opiniao", "colega_quem":
			if o == null:
				return {}
			var a := float(e.rel(o.id).amizade)
			var how := "opiniao_boa" if a > 22 else ("opiniao_ruim" if a < -14 else "opiniao_media")
			key = how
			if id == "colega_quem":
				key = "colega_quem"
				x.cargo_alvo = o.cargo.to_lower()
				x.opiniao = line_of(how, e, sim, {"alvo": o.apelido})
		"colega_vida":
			if o == null:
				return {}
			key = "colega_solteiro" if o.relationship_status() in ["solteiro", "separado", "divorciado", "viuvo", ""] else "colega_comprometido"
			x.genero = o.sexo
		"colega_trabalho":
			if o == null:
				return {}
			key = "colega_preguica" if o.t("disciplina") < 0.35 else ("colega_bom" if o.habilidade > 0.52 else "colega_fraco")
		"colega_casal":
			if o == null:
				return {}
			key = "casal_nao"
			for id2: String in f.ids:
				if id2 != o.id and o.rel(id2).get("stage", "") == "couple":
					key = "casal_sim"
		"projeto":
			if sim.projects.is_empty():
				key = "projeto_sem"
			else:
				var p: Dictionary = sim.projects[0]
				var pct := clampf(float(p.feito) / maxf(1.0, float(p.pontos)), 0.0, 1.0)
				var left := int(p.prazo_dia) - sim.day
				x.projeto = str(p.nome)
				x.pct = str(roundi(pct * 100.0))
				x.prazo = "hoje" if left == 0 else ("amanhã" if left == 1 else ("em %d dias" % left if left > 0 else "já passou"))
				key = "projeto_ok" if pct >= 1.0 - float(left + 1) * 0.28 and left >= 0 else "projeto_apertado"
		"caixa":
			x.caixa = "R$ " + sim._money(sim.money)
			var wages := 0.0
			for w: Employee in sim.active_staff():
				wages += w.salario
			var months := sim.money / maxf(1.0, wages)
			key = "caixa_bom" if months > 1.2 else ("caixa_medio" if months > 0.4 else "caixa_ruim")
		"moral":
			var s := 0.0
			var n := 0
			for w: Employee in sim.active_staff():
				s += w.v("humor") - w.v("estresse") * 0.5
				n += 1
			s /= maxf(1.0, n)
			key = "moral_boa" if s > 0.38 else ("moral_media" if s > 0.16 else "moral_ruim")
		"quantos":
			x.n = str(sim.active_staff().size())
			x.presentes = str(sim.active_staff().filter(func(w: Employee) -> bool: return w.present()).size())
			key = "quantos"
		"fofoca":
			var r: Dictionary = sim.rumors.for_boss(e, o.id if o != null else "")
			key = "rolando_nada"
			if not r.is_empty():
				key = "boato_nao"
				if e.t("sociabilidade") * 0.45 + e.v("simpatia") * 0.4 + float(post.confia) * 0.5 - e.t("etica") * 0.42 + (0.12 if r.verdade else 0.2) > 0.34:
					key = "boato"
					x.noticia = sim.rumors.boss_line(e, r)
					x._boato = r.id
			elif o != null:
				key = "opiniao_media"
		"fama":
			var r: Dictionary = sim.rumors.about_boss(e)
			if e.v("medo") * 0.6 + e.t("etica") * 0.2 - float(post.confia) * 0.6 - e.v("simpatia") * 0.3 > 0.22:
				key = "fama_nao"
			elif not r.is_empty():
				key = "fama_boato"
				x.noticia = sim.rumors.boss_line(e, r)
			else:
				var s := 0.0
				var n := 0
				for w: Employee in sim.active_staff():
					s += w.v("respeito") * 0.5 + w.v("simpatia") * 0.5
					n += 1
				s /= maxf(1.0, n)
				key = "fama_boa" if s > 0.6 else ("fama_media" if s > 0.42 else "fama_ruim")
		"ferido", "briga":
			var last: Dictionary = e.mente.get("briga", {})
			var hurt: Dictionary = e.mente.get("ferido", {})
			if last.is_empty() or sim.day - int(last.dia) > 6:
				key = "ferido_nada" if id == "ferido" else "briga_nada"
				if not hurt.is_empty() and hurt.get("por", "") == Brawls.BOSS:
					key = "ferido_chefe"
			else:
				x.alvo_briga = "você" if last.com == Brawls.BOSS else str(sim.by_id[last.com].apelido if sim.by_id.has(last.com) else "aquela pessoa")
				x.motivo_briga = str(sim.brawls._motive(last.motivo).nome)
				if id == "ferido" and not hurt.is_empty():
					key = "ferido_chefe" if last.com == Brawls.BOSS else ("ferido_ganhou" if int(last.get("deu", 0)) >= int(last.get("levou", 0)) else "ferido_perdeu")
				else:
					var peace: bool = last.fim == "paz" or float(sim.by_id[last.com].rel(e.id).amizade) > 5.0 if sim.by_id.has(last.com) else false
					var said := " " + str(f.get("norm", "")) + " "
					if "acert" in said or "entend" in said or "resolv" in said or "pazes" in said:
						key = "briga_paz" if peace else "briga_semfim"
					elif "comec" in said:
						key = "briga_comecei" if last.get("comecou", false) else "briga_outro"
					elif "por que" in said or "porque" in said or "motivo" in said:
						key = "briga_porque"
					elif "quem" in said:
						key = "briga_quem"
					else:
						key = "briga_paz" if peace else ("briga_comecei" if last.get("comecou", false) else "briga_foi")
		"briga_andar":
			key = "briga_andar_nada"
			for r: Dictionary in sim.rumors.list:
				if r.tipo in ["briga", "bate_boca", "briga_chefe", "chefe_bate"] and sim.rumors.knows(e.id, r) and r.sobre != e.id and r.com != e.id:
					key = "briga_andar"
					x.noticia = sim.rumors.boss_line(e, r)
					x._boato = r.id
			if key == "briga_andar_nada" and not e.mente.get("briga", {}).is_empty() and sim.day - int(e.mente.briga.dia) < 4:
				return source("briga", e, f, post, sim, o)
		"rolando":
			key = "rolando_nada"
			for row: Dictionary in sim.log:
				if row.tipo in ["ruim", "bom", "historia", "segredo", "alerta", "evento"] and row.quem != e.id and str(row.texto).length() < 150:
					key = "rolando"
					x.noticia = str(row.texto)
					break
		"horas":
			x.hora = sim.clock_text()
			var left := maxf(0.0, float(sim._cfg_t.get("fim", 18.0)) - sim.hour)
			x.falta = "pouco" if left < 0.6 else ("%d horas" % roundi(left) if left >= 1.5 else "uma hora")
			key = "horas"
		"dia":
			x.dia = str(sim.day)
			x.semana = WEEKDAY[(sim.day - 1) % 5]
			key = "dia"
		"tempo":
			var inside := sim.climate.temperature(sim.layout.room_at(e.pos))
			if inside > 26.5 and not "chov" in str(f.norm):
				key = "tempo_abafado"
			else:
				key = "tempo_" + weather(sim)
		"onde_sala":
			for w: String in PLACES:
				if (" " + str(f.norm) + " ").contains(w):
					var spot := place(sim, PLACES[w])
					if spot == "":
						continue
					x.lugar = _the(sim.layout.room_name(spot))
					var d := sim.layout.room_center(spot) - e.pos
					x.direcao = "aqui do lado" if d.length() < 6.0 else ("no fim do corredor, à %s" % ("direita" if d.x > 0 else "esquerda") if absf(d.x) > absf(d.z) else ("lá na frente" if d.z > 0 else "lá no fundo"))
					key = "onde_sala"
					break
	return {} if key == "" else {"key": key, "x": x}


## Tempo do dia, o mesmo para todo mundo que perguntar.
static func weather(sim: OfficeSim) -> String:
	var r := float(absi(hash("tempo|%s|%d" % [str(sim.company.get("id", "")), sim.day])) % 1000) / 1000.0
	return "chuva" if r < 0.24 else ("calor" if r < 0.52 else ("frio" if r < 0.68 else "ok"))


## Letra da sala para uma marca de móvel ou letra; "" se o escritório não tem.
static func place(sim: OfficeSim, what: String) -> String:
	if what.length() == 1:
		return what if sim.layout.rooms.has(what) else ""
	for s: Dictionary in sim.layout.slots_by_tag(what):
		return s.room
	return ""


static func _the(room: String) -> String:
	var r := room.to_lower().replace("recursos humanos", "RH")
	var fem := r.begins_with("sala") or r.begins_with("copa") or r.begins_with("recep") or r.begins_with("biblio")
	return ("a " if fem else "o ") + r


static func _where(sim: OfficeSim, o: Employee) -> String:
	var room := sim.layout.room_at(o.pos)
	if room == "":
		return "no corredor"
	var the := _the(sim.layout.room_name(room))
	return "na mesa" if o.doing("trabalhar") else ("na " if the.begins_with("a ") else "no ") + the.substr(2)


static func _doing(o: Employee) -> String:
	if o.moving:
		return "andando de um lado pro outro"
	var n := str(o.act.get("nome", ""))
	return n if n != "" else "sem fazer nada muito definido"


static func _why_mood(e: Employee, post: Dictionary) -> String:
	if float(post.raiva) > 0.4:
		return "chefe"
	if e.v("estresse") > 0.55:
		return "estresse"
	if e.v("energia") < 0.38:
		return "energia"
	if e.v("fome") > 0.65:
		return "fome"
	return "vida"


static func _crush(e: Employee) -> String:
	for id: String in e.relacoes:
		if float(e.relacoes[id].get("atracao", 0.0)) > 30.0:
			return id
	return ""


## Quem é "o mais ..." da equipe, na opinião de `e`.
static func superlative(e: Employee, word: String, sim: OfficeSim, least := false) -> Employee:
	boot()
	var src := str(bank.mais.get(word, ""))
	if src == "" or sim == null:
		return null
	var best: Employee = null
	var top := -INF
	for o: Employee in sim.active_staff():
		var v := {"hab": o.habilidade, "idade": o.idade / 60.0, "beleza": Tastes.roll(o, "beleza"), "simpatia_minha": clampf(float(e.rel(o.id).amizade) / 100.0, -1.0, 1.0) if o != e else 0.2}
		for k: String in ["sociabilidade", "excessos", "disciplina", "temperamento", "orgulho", "empatia", "etica", "ambicao", "lealdade", "romantismo"]:
			v[k] = o.t(k)
		for k: String in ["humor", "estresse", "energia", "simpatia"]:
			v[k] = o.v(k)
		var s := sim.formula(src, v) * (-1.0 if least else 1.0) - (0.25 if o == e else 0.0)
		if s > top:
			top = s
			best = o
	return best


static func line_of(key: String, e: Employee, _sim: OfficeSim, x := {}) -> String:
	boot()
	var list: Array = lines.get(key, []).filter(func(s: String) -> bool: return not s[0] in ["+", "-", "!", "*"])
	if list.is_empty():
		return ""
	var s: String = list[int(Tastes.roll(e, key) * list.size()) % list.size()]
	for k: String in x:
		s = s.replace("{" + k + "}", str(x[k]))
	return s


# ------------------------------------------------------------------ conta de cabeça

## "quanto é 7 x 8", "15% de 200", "raiz de 81". Devolve o texto do resultado ou "".
static func arithmetic(raw: String) -> String:
	var t := Language.strip(raw).replace("vezes", "*").replace("mais", "+").replace("menos", "-").replace("dividido por", "/").replace("dividido", "/").replace("÷", "/").replace("×", "*").replace("elevado a", "^")
	var rx := RegEx.create_from_string("(\\d+(?:[.,]\\d+)?)\\s*(%\\s*de|[-+*/^x])\\s*(\\d+(?:[.,]\\d+)?)((?:\\s*[-+*/x]\\s*\\d+(?:[.,]\\d+)?)*)")
	var m := rx.search(t)
	if m == null:
		var root := RegEx.create_from_string("raiz(?: quadrada)?(?: de)? (\\d+)").search(t)
		if root != null:
			return _num(sqrt(float(root.get_string(1))))
		return ""
	var a := float(m.get_string(1).replace(",", "."))
	var b := float(m.get_string(3).replace(",", "."))
	var op := m.get_string(2).strip_edges()
	if op.begins_with("%"):
		return _num(a * b / 100.0)
	if op == "^":
		return _num(pow(a, minf(b, 12.0)))
	if op == "/" and b == 0.0:
		return "zero"
	var src := "%f %s %f" % [a, "*" if op == "x" else op, b]
	for more: RegExMatch in RegEx.create_from_string("([-+*/x])\\s*(\\d+(?:[.,]\\d+)?)").search_all(m.get_string(4)):
		src += " %s %f" % ["*" if more.get_string(1) == "x" else more.get_string(1), float(more.get_string(2).replace(",", "."))]
	var ex := Expression.new()
	if ex.parse(src) != OK:
		return ""
	var v: Variant = ex.execute()
	return "" if ex.has_execute_failed() else _num(float(v))


static func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return ("%.2f" % v).trim_suffix("0").replace(".", ",")
