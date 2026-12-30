class_name Assistente
extends RefCounted
## A Lia, produtora do estúdio. Olha a partida e diz o que fazer agora, faz quando a pessoa pede e, nas áreas que ela
## entregar, toca sozinha toda semana. Só usa os comandos que a pessoa também tem: não ganha dinheiro nem tempo de graça.

## área: [nome, o que ela faz sozinha]
const AREAS := {
	"historias": ["Escolher histórias", "Compra o melhor roteiro à venda quando há caixa e espaço para mais um filme."],
	"equipe": ["Montar equipe e elenco", "Preenche os cargos vazios com quem combina e cabe na verba, e troca quem não tem agenda."],
	"sinal": ["Dar o sinal verde", "Começa a filmar assim que tudo estiver contratado e o caixa aguentar."],
	"arte": ["Capa e trailer", "Pede provas de capa melhores e monta o trailer quando o filme fica pronto."],
	"estreia": ["Marcar estreias", "Escolhe data, circuito, praças e campanha com o melhor resultado previsto."],
	"decisoes": ["Resolver imprevistos", "Responde aos problemas de produção, vendas e campanhas sem parar o relógio."],
	"talentos": ["Procurar talentos", "Mantém os olheiros viajando e avisa quando aparece alguém bom."],
	"festivais": ["Inscrever em festivais", "Leva o filme ao festival que tem mais a cara dele."]}
const URGE := {"agora": 0, "bom": 1, "ideia": 2}


static func dados(m: Mundo) -> Dictionary:
	if not m.estudio.has("lia"): m.estudio.lia = {"areas": [], "diario": []}
	return m.estudio.lia


static func cuida(m: Mundo, area: String) -> bool:
	return area in m.estudio.get("lia", {}).get("areas", [])


static func entregar(m: Mundo, area: String, sim: bool) -> void:
	var d := dados(m)
	d.areas.erase(area)
	if sim: d.areas.append(area)


static func _t(id: String, area: String, lugar: String, urg: String, titulo: String, txt: String, op := {}) -> Dictionary:
	return {"id": id, "area": area, "lugar": lugar, "urg": urg, "titulo": titulo, "txt": txt, "filme": "", "faz": "", "bot": "Fazer por mim", "custo": 0.0, "ir": "Eu cuido"}.merged(op, true)


## Quanto dá para gastar sem atrapalhar o que já foi prometido.
static func livre(m: Mundo) -> float:
	return maxf(0.0, m.estudio.caixa - m.comprometido() * 1.2)


# ---------------------------------------------------------------- o que fazer agora

static func tarefas(m: Mundo) -> Array:
	var v := []
	if m.estudio.caixa < 0.0:
		var falta: float = -m.estudio.caixa * 1.15 + m.custo_fixo() * 8.0
		var pode: float = maxf(0.0, m.limite_credito() - m.estudio.divida)
		v.append(_t("vermelho", "", "escritorio", "agora", "O caixa está no vermelho", "Há %s assim. Com 16, o banco fecha o estúdio. Um empréstimo de %s dá fôlego de oito semanas." % [Mundo.semanas_txt(m.estudio.negativo), m.dinheiro(minf(falta, pode))],
			{"faz": "emprestar" if pode > 0.0 else "", "valor": minf(falta, pode), "bot": "Pegar o empréstimo", "aba": "contas", "ir": "Ver as contas"}))
	var ativos := 0
	for f in m.meus():
		if f.fase in ["catalogo", "cancelado", "cartaz"]: continue
		ativos += 1
		v.append_array(_do_filme(m, f))
	var rs := historias(m)
	if ativos == 0:
		v.append(_t("historia", "historias", "roteiros", "agora", "Escolher a próxima história", ("Todo filme começa por um roteiro. O que mais combina com a casa hoje é \"%s\", %s, por %s." % [rs[0].titulo, Pecas.generos(rs[0]).to_lower(), m.dinheiro(rs[0].preco)]) if rs else "Nada à venda cabe no caixa. Dá para encomendar uma história mais simples.",
			{"faz": "historia" if rs else "", "roteiro": rs[0].id if rs else "", "bot": "Comprar esse", "custo": rs[0].preco if rs else 0.0, "ir": "Ver roteiros"}))
	elif ativos < espaco(m) and rs:
		v.append(_t("historia", "historias", "roteiros", "ideia", "Cabe mais um filme", "Estúdio parado custa %s por semana. \"%s\" sai por %s." % [m.dinheiro(m.custo_fixo()), rs[0].titulo, m.dinheiro(rs[0].preco)],
			{"faz": "historia", "roteiro": rs[0].id, "bot": "Comprar esse", "custo": rs[0].preco, "ir": "Ver roteiros"}))
	for f in m.meus("pronto"):   # estreia rival em cima da sua
		if f.data <= m.semana + 1: continue
		for c in Concorrentes.casas(m):
			for id in c.carteira:
				var o := m.obra(id)
				if o.is_empty() or absi(int(o.semana_abs) - int(f.data)) > 1: continue
				v.append(_t("rival|" + o.id, "", "rivais", "bom", "%s estreia junto com %s" % [o.titulo, f.titulo], ("É de %s e do mesmo gênero. O público vai se dividir." if o.genero == f.genero else "É de %s. Outro gênero, mas as mesmas salas.") % c.nome, {"aba": "agenda", "ir": "Ver o calendário"}))
	if not Selo.tem(m):
		if m.lancados(): v.append(_t("selo", "", "selo", "ideia", "Que filmes só esta casa faria?", "Com um selo, o público reconhece o estúdio antes do título. Escolha um rumo e cada filme com essa cara traz fãs.", {"ir": "Escolher o rumo"}))
	else:
		var bons: Array = Selo.mercado(m).get("filmes", []).filter(func(x): return x.estado == "aberto" and x.burburinho >= 66.0 and x.pede < livre(m) * 0.16 and Selo.cara(m, x.roteiro).v >= 58.0)
		if bons: v.append(_t("compra", "", "selo", "bom", "\"%s\" está à venda" % bons[0].titulo, "Filme pronto no %s, com a cara da casa e crítica perto de %d. Pedem %s." % [m.estudio.selo.mercado.nome, int(bons[0].burburinho), m.dinheiro(bons[0].pede)], {"aba": "comprar", "ir": "Ver o mercado"}))
	var novos: int = m.olheiros.relatorios.filter(func(r): return r.estado == "novo").size()
	if novos: v.append(_t("relatorios", "", "olheiros", "bom", "%d talento%s para conhecer" % [novos, "" if novos == 1 else "s"], "Os olheiros mandaram relatórios. Quem é bom não espera: outro estúdio pode chegar antes.", {"aba": "caderno", "ir": "Ler os relatórios"}))
	var parados: Array = m.olheiros.equipe.filter(func(s): return s.missao.is_empty())
	if parados: v.append(_t("olheiros", "talentos", "olheiros", "ideia", "%s sem viagem marcada" % ("Um olheiro" if parados.size() == 1 else "%d olheiros" % parados.size()), "Cada viagem pode revelar um nome antes da fama.", {"faz": "olheiros", "bot": "Mandar viajar", "aba": "buscas", "custo": parados.reduce(func(a, s): return a + _missao(m, s)[1], 0.0)}))
	if m.estudio.divida > 0.0 and m.estudio.caixa > m.estudio.divida * 2.5:
		v.append(_t("divida", "", "escritorio", "ideia", "Dá para quitar a dívida", "Os juros param de correr. O caixa continua com %s." % m.dinheiro(m.estudio.caixa - m.estudio.divida), {"faz": "quitar", "bot": "Quitar tudo", "custo": m.estudio.divida, "aba": "contas", "ir": "Ver as contas"}))
	for s in m.series.values():
		if s.fase == "piloto" and Series.impedimento_piloto(m, s) == "": v.append(_t("piloto|" + s.id, "", "series", "bom", "O piloto de %s pode ser gravado" % s.titulo, "Com o piloto pronto, os canais fazem propostas.", {"ir": "Abrir a série", "aba": "minhas"}))
	for x in promessas(m):
		var falta: int = int(x.ate) - m.semana
		v.append(_t("promessa|" + x.id, "", "elenco", "bom" if falta < 20 else "ideia", x.titulo, "%s Faltam %s." % [x.txt, Mundo.semanas_txt(maxi(1, falta))], {"ir": "Ver o elenco"}))
	var ofertas: Array = m.fundador.get("agencia", {}).get("ativos", []).filter(func(x): return x.estado == "oferta")
	if ofertas: v.append(_t("convites", "", "fundador", "bom", "%d convite%s de trabalho para você" % [ofertas.size(), "" if ofertas.size() == 1 else "s"], "O mais próximo vence em %s." % m.data_curta(ofertas.map(func(x): return x.prazo).min()), {"aba": "convites", "ir": "Ler o convite"}))
	v.sort_custom(func(a, b): return URGE[a.urg] < URGE[b.urg])
	return v


## O que o estúdio prometeu e ainda não cumpriu.
static func promessas(m: Mundo) -> Array:
	var v := []
	var d: Dictionary = m.fundador.get("vida", {}).get("promessa", {})
	if d: v.append({"id": "dupla", "ate": d.ate, "titulo": "Você prometeu um filme a %s" % m.pessoa(d.quem).nome, "txt": "Vale qualquer cargo num filme com sinal verde."})
	for x in m.bastidores.get("promessas", []):
		v.append({"id": x.x, "ate": x.ate, "titulo": "Um filme para %s e %s" % [m.pessoa(x.x).nome, m.pessoa(x.y).nome], "txt": "A promessa ao casal vale quando os dois estiverem no mesmo elenco, com sinal verde."})
	return v


## Quantos filmes o caixa e os palcos aguentam ao mesmo tempo.
static func espaco(m: Mundo) -> int:
	var u: float = m.indice() * (0.04 + 0.96 * Banco.custo_pais(m.estudio.pais))
	var l := livre(m)
	var n := 1 if l < 14 * u else (2 if l < 70 * u else (4 if l < 300 * u else 6))
	return mini(n, Fundador.Palcos.lista(m).size() + 1) if m.fundador else n


## Roteiros à venda em ordem de quanto fazem sentido para a casa.
static func historias(m: Mundo) -> Array:
	var bolso := livre(m)
	var v := m.roteiros.filter(func(r): return r.preco <= bolso * 0.2)
	var nota := {}
	for r in v:
		var custo: float = float(Banco.generos[r.genero].orc) * float(Banco.roteiros.epocas[r.epoca].custo) * m.indice() * Banco.custo_pais(m.estudio.pais)
		nota[r.id] = r.leitura.geral + r.leitura.comercial * 0.25 + (m.demanda[r.genero] - 1.0) * 20.0 - r.preco / m.indice() * 2.0 - 34.0 * (1.0 - minf(1.0, bolso * 0.26 / custo)) + (Selo.gosto(m, r) if m.estudio.has("selo") else 0.0)
	v.sort_custom(func(a, b): return nota[a.id] > nota[b.id])
	return v


static func _do_filme(m: Mundo, f: Dictionary) -> Array:
	var v := []
	var o := {"filme": f.id}
	match f.fase:
		"desenvolvimento":
			if int(f.get("reescrita_ate", 0)) > m.semana: return []
			var falta := Producao.falta(f)
			var ideal := Producao.orc_ideal(m, f)
			if falta:
				v.append(_t("equipe|" + f.id, "equipe", "filmes", "agora", "%s precisa de gente" % f.titulo, "Falta contratar %s. Eu procuro quem combina com cada papel e cabe na verba. Ninguém recebe antes do sinal verde." % (falta[0] if falta.size() == 1 else "%d pessoas" % falta.size()), o.merged({"faz": "equipe", "aba": "equipe"})))
			else:
				var nao := m.motivo_sem_sinal(f)
				if nao == "":
					var custo := Producao.custo_total(f) * (1.0 - float(f.socio.parte))
					var bolso := livre(m)
					v.append(_t("sinal|" + f.id, "sinal", "filmes", "agora", "%s está pronto para filmar" % f.titulo, "Tudo contratado. Custa %s até o fim da pós%s." % [m.dinheiro(custo), "" if custo < bolso * 0.7 else ", e isso pesa: o caixa livre é %s" % m.dinheiro(bolso)], o.merged({"faz": "sinal", "bot": "Dar o sinal verde", "custo": custo, "aba": "equipe"})))
				elif nao.contains("agenda") or nao.contains(" está em ") or nao.contains("encerrou") or nao.contains(": "):
					v.append(_t("agenda|" + f.id, "equipe", "filmes", "agora", "Um nome trava %s" % f.titulo, nao + " Posso trocar por alguém livre.", o.merged({"faz": "agenda", "bot": "Trocar por mim", "aba": "equipe"})))
				else: v.append(_t("veto|" + f.id, "", "filmes", "agora", "%s está travado" % f.titulo, nao, o.merged({"ir": "Resolver", "aba": "equipe"})))
			if f.leitura.geral < 60 and int(f.get("reescritas", 0)) < 2 and m.custo_reescrita(f) < livre(m) * 0.1:
				v.append(_t("texto|" + f.id, "", "filmes", "bom", "O roteiro de %s pode melhorar" % f.titulo, "A leitura deu %d. Uma revisão custa %s e leva algumas semanas." % [f.leitura.geral, m.dinheiro(m.custo_reescrita(f))], o.merged({"faz": "texto", "bot": "Pedir revisão", "custo": m.custo_reescrita(f), "aba": "roteiro", "ir": "Ler o roteiro"})))
			if f.orcamento < ideal * 0.3 and livre(m) > ideal * 1.4:
				v.append(_t("verba|" + f.id, "", "filmes", "bom", "%s está com pouca verba" % f.titulo, "A história pede perto de %s e tem %s." % [m.dinheiro(ideal), m.dinheiro(f.orcamento)], o.merged({"faz": "verba", "bot": "Ajustar para %s" % m.dinheiro(minf(ideal * 0.8, livre(m) * 0.45)), "aba": "equipe"})))
		"pronto":
			if f.get("trailer", {}).is_empty() and Trailer.pode(f) and f.data < 0:
				v.append(_t("trailer|" + f.id, "arte", "montagem", "bom", "%s ainda não tem trailer" % f.titulo, "O trailer faz o público saber que o filme existe. Eu monto uma versão sem entregar o final.", o.merged({"faz": "trailer", "bot": "Montar e publicar", "aba": "trailer", "ir": "Montar eu mesmo"})))
			if f.capa_nota < 72.0 and not f.get("lia_capa", false) and f.data < 0:
				v.append(_t("capa|" + f.id, "arte", "atelie", "bom", "A capa de %s pode vender mais" % f.titulo, "A atual tem nota %d. Peço doze provas novas e fico com a melhor." % int(f.capa_nota), o.merged({"faz": "capa", "bot": "Fazer doze provas", "ir": "Abrir o ateliê"})))
			if f.testado.is_empty() and f.data < 0 and livre(m) > 2.0 * m.indice():
				v.append(_t("teste|" + f.id, "", "montagem", "ideia", "Mostrar %s a uma plateia" % f.titulo, "A sessão-teste custa %s e diz quem gosta do filme antes da estreia." % m.dinheiro(0.12 * m.indice()), o.merged({"faz": "teste", "bot": "Fazer a sessão", "custo": 0.12 * m.indice(), "aba": "ritmo"})))
			if f.data < 0:
				var c := melhor_festival(m, f)
				if c: v.append(_t("festival|" + f.id, "festivais", "viagens", "bom", "%s tem cara de %s" % [f.titulo, c.nome], "Chance de entrar na seleção: %d%%. Festival em %s." % [int(Viagens.chance(m, f, c) * 100.0), Mundo.semanas_txt(Viagens.semanas_ate(m, c))], o.merged({"faz": "festival", "fest": c.id, "bot": "Inscrever", "custo": 0.08 * m.indice(), "aba": "festivais"})))
				if f.get("fest_fase", "") not in ["inscrito", "selecionado"]:
					v.append(_t("estreia|" + f.id, "estreia", "mercado", "agora", "Marcar a estreia de %s" % f.titulo, "O filme está pronto e só rende depois de estrear. Comparo as datas, as praças e as campanhas e escolho o plano com melhor resultado.", o.merged({"faz": "estreia", "bot": "Planejar por mim", "aba": "estreias"})))
	return v


## O festival aberto em que o filme tem mais chance de entrar e de valer a pena. Vazio quando não compensa.
static func melhor_festival(m: Mundo, f: Dictionary) -> Dictionary:
	if not Viagens.pode_inscrever(f) or f.get("fest_fase", "") != "": return {}
	var melhor := {}
	var nota := 0.0
	for c in Banco.festivais:
		if m.ano() < int(c.desde) or not Viagens.aberto(m, c) or Viagens.semanas_ate(m, c) > 16: continue
		if Viagens.exclusivo(c) and (f.get("circuito", []) or Licencas.disponivel(m, f, "*", "*", true) != ""): continue   # quer ser a primeira exibição
		if m.filmes.values().any(func(x): return x.festival == c.id and x.get("fest_fase", "") in ["inscrito", "selecionado"]): continue
		var p := Viagens.chance(m, f, c)
		if p < 0.45: continue
		var n: float = p * float(c.peso)
		if n > nota:
			nota = n
			melhor = c
	return melhor


## Quantas tarefas urgentes ou boas cada lugar tem, para o número do menu.
static func avisos(m: Mundo) -> Dictionary:
	var v := {}
	for t in tarefas(m): if t.urg != "ideia" and not cuida(m, t.area): v[t.lugar] = v.get(t.lugar, 0) + 1
	return v


# ---------------------------------------------------------------- mãos à obra

## Faz a tarefa e conta o que fez. Texto vazio quando não deu.
static func fazer(m: Mundo, t: Dictionary) -> String:
	var f: Dictionary = m.filmes.get(t.filme, {})
	match t.faz:
		"emprestar":
			m.emprestar(t.valor)
			return "Empréstimo de %s na conta." % m.dinheiro(t.valor)
		"quitar":
			m.quitar(m.estudio.divida)
			return "Dívida quitada."
		"historia":
			var x := m.comprar_roteiro(t.roteiro)
			return "Comprei \"%s\". O próximo passo é a equipe." % x.titulo if x else ""
		"equipe":
			var antes := Producao.falta(f).size()
			_verba(m, f)
			var novos := m.escalar_tudo(f)
			if novos.is_empty(): return "Ninguém aceitou com essa verba. Aumente o orçamento ou espere a agenda de alguém abrir."
			var resto := Producao.falta(f).size()
			return "Contratei %s para %s%s." % [m.pessoa(novos[0]).nome if novos.size() == 1 else "%d pessoas" % novos.size(), f.titulo, ", e ainda falta%s %d de %d" % ["" if resto == 1 else "m", resto, antes] if resto else ""]
		"agenda":
			var p := Producao.prazos(m, f)
			var fora := []
			for c in Producao.cargos(f):
				var id := Producao.quem(f, c)
				if id in ["", Fundador.ID]: continue
				var x := {} if c in ["musica", "montagem"] else Elenco.conflito(m, id, m.semana + int(p.pre), m.semana + int(p.pre) + int(p.filmagem))
				if not Elenco.ativo(m, id) or Censura.aceita(m, f, id, c) != "" or (not x.is_empty() and x.filme != f.id):
					fora.append(m.pessoa(id).nome)
					m.dispensar(f, c)
			m.escalar_tudo(f)
			return "Troquei %s em %s." % [" e ".join(fora.slice(0, 2)), f.titulo] if fora else "Não achei quem trocar. Veja a equipe comigo."
		"sinal": return "Sinal verde para %s." % f.titulo if m.sinal_verde(f) else m.motivo_sem_sinal(f)
		"texto":
			var k := "estrutura"
			for x in ["personagens", "dialogos"]: if f.leitura[x] < f.leitura[k]: k = x
			return "Pedi uma revisão com foco em %s." % {"estrutura": "estrutura", "personagens": "personagens", "dialogos": "diálogos"}[k] if m.reescrever(f, k) else ""
		"verba":
			f.orcamento = snappedf(minf(Producao.orc_ideal(m, f) * 0.8, livre(m) * 0.45), 0.001)
			return "Verba de %s ajustada para %s." % [f.titulo, m.dinheiro(f.orcamento)]
		"trailer":
			f.trailer = Trailer.montar(m, f, {"revela": 1, "semente": int(hash(f.id) & 0xffff)})
			return "Trailer de %s publicado." % f.titulo if Trailer.soltar(m, f) else "O trailer está montado. Falta publicar."
		"capa":
			f.lia_capa = true
			var c := Cartaz.melhor(m, f, 12, hash([f.id, m.semana]))
			if c.nota <= f.capa_nota: return "Das doze provas, nenhuma bateu a capa atual, com nota %d. Fico com ela." % int(f.capa_nota)
			var velha := int(f.capa_nota)
			f.capa = c.capa
			f.capa_nota = c.nota
			return "Capa nova para %s: a nota foi de %d para %d." % [f.titulo, velha, int(c.nota)]
		"teste":
			m.testar_publico(f)
			return "Sessão-teste feita. O público deu %d e a crítica convidada, %d." % [f.testado.publico, f.testado.critica]
		"festival":
			return "%s inscrito em %s." % [f.titulo, Premios.festival(t.fest).nome] if m.inscrever(f, t.fest) else "A inscrição não saiu. Confira as datas e o caixa."
		"estreia": return _estrear(m, f)
		"olheiros":
			var n := 0
			for s in m.olheiros.equipe:
				if s.missao.is_empty() and Olheiros.enviar(m, s.id, _missao(m, s)[0]): n += 1
			return "%s na estrada por doze semanas." % ("Um olheiro" if n == 1 else "%d olheiros" % n) if n else ""
	return ""


## Verba que a história pede, dentro do que o caixa aguenta.
static func _verba(m: Mundo, f: Dictionary) -> void:
	var bom := minf(Producao.orc_ideal(m, f) * 0.9, livre(m) * 0.36)
	if f.orcamento < bom * 0.8: f.orcamento = snappedf(bom, 0.001)
	elif f.orcamento > livre(m) * 0.6: f.orcamento = snappedf(maxf(bom, 0.001), 0.001)


static func _estrear(m: Mundo, f: Dictionary) -> String:
	var melhor := -9.0
	var data: int = m.semana + 4
	for k in range(4, 18):
		var n := Bilheteria.calendario(f, (m.semana + k) % 52) * Bilheteria.concorrencia(m, f, m.semana + k) - k * 0.01
		if m.semana + k >= int(f.get("livre_em", 0)) and n > melhor:
			melhor = n
			data = m.semana + k
	var p := Bilheteria.melhor_plano(m, f, data, m.estudio.caixa * 0.55)
	if p.is_empty(): return "Não há plano de estreia que caiba no caixa. Um empréstimo ou a venda direta resolve."
	if not m.agendar(f, data, p.estreia, p.plano, p.alcance, "historia"): return "A data não fechou. Vamos ver a mesa de estreia."
	return "%s estreia em %s. Previsão de %s nas salas." % [f.titulo, m.data_txt(data), m.dinheiro(p.total)]


static func _missao(m: Mundo, s: Dictionary) -> Array:
	var iso: String = s.contatos[absi(hash([s.id, m.semana])) % s.contatos.size()]
	var fs := Olheiros.fontes(m.ano(), "ator")
	var mi := {"iso": iso, "fonte": fs[absi(hash([s.id, m.semana, 2])) % fs.size()], "papel": "ator", "semanas": 12}
	return [mi, Olheiros.custo_missao(m, mi.iso, mi.fonte, 12)]


# ---------------------------------------------------------------- piloto

static func anotar(m: Mundo, txt: String) -> void:
	var d := dados(m)
	d.diario.push_front([m.semana, txt])
	if d.diario.size() > 40: d.diario.resize(40)


## Toda semana, faz o que a pessoa entregou. Gastos grandes seguem o mesmo limite de caixa das sugestões.
static func semana(m: Mundo) -> void:
	var autos := m.meus().filter(func(f): return f.get("auto", false) and f.fase not in ["cartaz", "catalogo", "cancelado"])
	if m.estudio.get("lia", {}).get("areas", []).is_empty() and autos.is_empty(): return
	if cuida(m, "decisoes") or autos:
		while m.pendencias and m.pendencias[0].tipo in ["producao", "janela", "campanha"]:
			var p: Dictionary = m.pendencias[0]
			if not cuida(m, "decisoes") and not autos.any(func(f): return f.id == p.get("filme", "")): break
			var k := escolha(m, p)
			var o: Dictionary = p.opcoes[k]
			var r := m.decidir(k)
			anotar(m, "%s: escolhi \"%s\".%s" % [p.titulo, o.t, " " + r if r else ""])
	for t in tarefas(m):
		var meu: bool = cuida(m, t.area) or (t.filme != "" and m.filmes[t.filme].get("auto", false))
		if t.faz == "" or not meu or t.custo > livre(m) * (0.7 if t.faz == "sinal" else 0.25): continue
		if t.faz in ["equipe", "agenda"] and int(m.filmes[t.filme].get("lia_tentou", -9)) > m.semana - 3: continue
		if t.faz == "estreia" and (Trailer.pode(m.filmes[t.filme]) and m.filmes[t.filme].get("trailer", {}).is_empty() and (cuida(m, "arte") or m.filmes[t.filme].get("auto", false))): continue
		if t.filme: m.filmes[t.filme].lia_tentou = m.semana
		var r := fazer(m, t)
		if r: anotar(m, r)


## A opção de uma decisão que cabe no bolso e preserva mais o filme.
static func escolha(m: Mundo, p: Dictionary) -> int:
	if p.tipo == "janela": return 0 if m.estudio.caixa < m.indice() * 30.0 or p.opcoes.size() < 2 else 1
	if p.tipo == "campanha": return 1 if p.opcoes.size() > 1 and m.estudio.caixa > p.opcoes[1].custo * 6.0 else p.opcoes.size() - 1
	for i in p.opcoes.size(): if p.opcoes[i].get("custo", 0.0) <= livre(m) * 0.12: return i
	return p.opcoes.size() - 1


# ---------------------------------------------------------------- pedido escrito

const PEDIDOS := [
	[["dinheiro", "caixa", "divida", "emprest", "conta", "quebr", "falenc"], "dinheiro"], [["estreia", "estrear", "lanc", "data", "campanha", "marketing"], "estreia"],
	[["trailer"], "trailer"], [["capa", "cartaz", "poster"], "capa"], [["festival", "cannes", "berlim", "veneza", "sundance"], "festival"],
	[["teste", "plateia", "sessao"], "teste"], [["olheir", "talento", "revelac"], "olheiros"], [["sinal", "filmar", "rodar", "gravar"], "sinal"],
	[["roteiro", "historia", "ideia", "filme novo", "comprar"], "historia"], [["elenco", "ator", "atriz", "diretor", "equipe", "contrat", "escal"], "equipe"]]
const SEM_TAREFA := {
	"estreia": "Nenhum filme está esperando data de estreia agora.", "trailer": "Nenhum filme pronto está sem trailer. Dá para montar outro na sala de montagem.", "capa": "As capas estão boas ou ainda não há filme pronto. O ateliê está aberto para testar.",
	"festival": "Nenhum festival aberto combina com um filme pronto neste momento.", "teste": "Não há filme pronto sem sessão-teste.", "olheiros": "Todos os olheiros estão viajando, ou ainda não há nenhum contratado.",
	"sinal": "Nenhum filme está pronto para começar a filmar. Primeiro vêm a equipe e o elenco.", "equipe": "Nenhum filme em preparação tem cargo vazio."}
const ONDE := {"estreia": ["mercado", "estreias"], "trailer": ["montagem", "trailer"], "capa": ["atelie", ""], "festival": ["viagens", "festivais"], "teste": ["montagem", "ritmo"], "olheiros": ["olheiros", "buscas"], "sinal": ["filmes", ""], "equipe": ["elenco", ""], "historia": ["roteiros", "venda"], "dinheiro": ["escritorio", "contas"]}


## Entende um pedido curto. Devolve {"fala", "tarefas", "lugar", "aba"}; fala vazia quando não entendeu.
static func pedir(m: Mundo, texto: String) -> Dictionary:
	var t := Banco.simples(texto.strip_edges())
	var genero := ""
	for g in Banco.generos: if t.contains(Banco.simples(Banco.generos[g].nome)): genero = g
	var alvo := "historia" if genero else ""
	for p in PEDIDOS:
		if alvo == "" and p[0].any(func(x): return t.contains(x)): alvo = p[1]
	if alvo == "" and ["o que", "ajuda", "agora", "tudo", "proximo", "fazer"].any(func(x): return t.contains(x)):
		var v := tarefas(m)
		return {"fala": "Isto é o que eu faria agora, na ordem." if v else "Tudo em dia. Deixe o tempo correr.", "tarefas": v.slice(0, 4), "lugar": "", "aba": ""}
	if alvo == "": return {"fala": "", "tarefas": [], "lugar": "", "aba": ""}
	var r := {"fala": "", "tarefas": [], "lugar": ONDE[alvo][0], "aba": ONDE[alvo][1]}
	if alvo == "dinheiro":
		var meses: float = m.estudio.caixa / maxf(0.0001, m.custo_fixo())
		r.fala = "O caixa tem %s, com %s já prometidos aos filmes em produção. A estrutura custa %s por semana%s. A dívida é de %s." % [m.dinheiro(m.estudio.caixa), m.dinheiro(m.comprometido()), m.dinheiro(m.custo_fixo()), ", o bastante para %d semanas paradas" % int(meses) if meses > 0 else "", m.dinheiro(m.estudio.divida)]
		r.tarefas = tarefas(m).filter(func(x): return x.lugar == "escritorio")
		return r
	if alvo == "historia":
		var rs := historias(m)
		if genero: rs = rs.filter(func(x): return x.genero == genero or x.genero2 == genero)
		if rs.is_empty():
			r.fala = "Não achei nenhum roteiro%s à venda que caiba no caixa. Na aba de sorteio eu invento um." % (" de " + String(Banco.generos[genero].nome).to_lower() if genero else "")
			r.aba = "surpresa"
			return r
		r.fala = "Separei %s." % ("o melhor à venda" if rs.size() == 1 else "os melhores à venda")
		for x in rs.slice(0, 3): r.tarefas.append(_t("compra|" + x.id, "historias", "roteiros", "bom", x.titulo, "%s, leitura %d. %s" % [Pecas.generos(x), x.leitura.geral, x.get("logline", "")], {"faz": "historia", "roteiro": x.id, "bot": "Comprar", "custo": x.preco, "aba": "venda", "ir": "Ler antes", "sel": x.id}))
		return r
	r.tarefas = tarefas(m).filter(func(x): return x.faz == alvo or (alvo == "equipe" and x.faz == "agenda"))
	r.fala = SEM_TAREFA[alvo] if r.tarefas.is_empty() else "Posso resolver já."
	return r
