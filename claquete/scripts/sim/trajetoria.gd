class_name Trajetoria
extends RefCounted
## A trajetória é da pessoa, mesmo quando o estúdio muda. Consultas não alteram o mundo.
## "vivos" já é salvo com o restante da partida. A agenda de promessas só contém prazos em aberto.

const HISTORIAS := [
	"Aprendeu a decorar falas passando o texto com a mãe no intervalo dos ensaios. Ainda anota as pausas à mão.",
	"Começou pela sonoplastia no teatro. Costuma pedir para ouvir o ambiente antes de gravar.",
	"Passou por uma companhia itinerante. Prefere ensaios em dupla e muda o ritmo conforme a resposta do público.",
	"Veio de uma rádio local. Na primeira audição, pediu uma segunda chance para fazer a cena inteira em silêncio.",
	"Estudou fotografia. Na leitura do roteiro, faz esboços de onde os personagens estariam em cada cena.",
	"Trabalhou em uma sala de cinema. Acompanhava as últimas sessões de pé, perto da saída, para ouvir as reações.",
	"Começou filmando curtas com amigos do bairro. Guarda os primeiros contratos numa caixa de sapatos.",
	"Veio da dança. Descobre como um personagem anda antes de escolher como ele fala."
]
const PERFIS := ["Ofício", "Alcance", "Parceria", "Autonomia"]
const MOTIVOS := [
	"Quer tempo para preparar o papel e espaço para correr riscos.",
	"Procura uma história que chegue a muita gente.",
	"Prefere voltar a trabalhar com uma equipe em que confia.",
	"Valoriza liberdade de interpretação e propostas claras."
]

## Um elenco inicial em todas as décadas, mesmo com a coluna de bastidores desligada.
## Um fluxo de sorteios isolado não desloca a sequência de um save antigo.
static func preparar(m: Mundo) -> void:
	if m.trajetos.get("versao", 0) >= 1: return
	m.trajetos = {"versao": 1, "prazos": {}, "memorial": [], "arquivo": {}}
	var seed_ant := m.rng.seed
	var estado := m.rng.state
	m.rng.seed = hash([seed_ant, "companhia"])
	var paises := ["BR", "MX", "US", "KR", "FR", "NG", "IN", "AR", "JP", "GB"]
	for i in 24:
		var sexo := "F" if i % 2 == 0 else "M"
		var iso: String = m.estudio.pais if i % 4 in [0, 3] else paises[(i / 2) % paises.size()]
		var idade: int = [24, 34, 29, 52, 26, 39, 57, 31, 28, 64, 37, 23][i / 2] + m.rng.randi_range(-2, 2)
		var p := m.novo_talento("ator", iso, sexo, idade, 62.0 + float(idade) * 0.16)
		p.id = "n_companhia_%02d" % i
		p.fama = m.rng.randf_range(15, 34) if idade < 40 else m.rng.randf_range(29, 56)
		p.entrada = m.ano()
		m.novatos[p.id] = p
	_passado(m)
	m.rng.seed = seed_ant
	m.rng.state = estado


## Trabalhos anteriores da companhia inicial. Ficam fora das bilheterias e disputas
## históricas e não consomem ids, verba ou sorte da carreira do jogador.
static func _passado(m: Mundo) -> void:
	var usados := {}
	var r := m.rng
	for i in 24:
		var p: Dictionary = m.novatos["n_companhia_%02d" % i]
		var iso: String = p.pais
		var inicio := maxi(1900, int(p.nasc) + r.randi_range(18, 23))
		var anos := m.ano() - inicio
		if anos < 1: continue
		var n := clampi(1 + int(anos * 0.44), 1, 12)
		p.passado = []
		p.louros = []
		for k in n:
			var ano := inicio + int(anos * (k + 0.45) / n)
			var gen: String = p.fortes[k % p.fortes.size()]
			var tv := ano >= 1955 and (k + i) % 3 == 1
			var dados := {"genero": gen, "pais": iso, "loc": m.sortear(Banco.locacoes).id, "papeis": Nomes.dupla(m, iso)}
			var titulo := ""
			for j in 15:
				titulo = Nomes.serie(r, dados, ano) if tv else Nomes.titulo(r, dados, ano)
				if not usados.has(titulo) and Banco.obra_de_titulo(titulo) == null and titulo.length() <= 39: break
			if usados.has(titulo) or Banco.obra_de_titulo(titulo) != null: continue
			usados[titulo] = true
			var obra := "acervo_%02d_%02d" % [i, k]
			var nota := clampi(roundi(0.64 * p.talento + r.randfn(18, 13)), 19, 96)
			var custo := maxf(0.001, Banco.indice(ano) * Banco.custo_pais(iso) * float(Banco.generos[gen].orc) * r.randf_range(0.06, 0.58))
			var festival := nota >= 83 and k > 0
			var papel := Nomes.pessoa(r, iso, p.sexo, ano - 27)
			var o := {"id": obra, "anterior": true, "papel": papel, "serie": tv, "real": false, "meu": false, "titulo": titulo, "ano": ano,
				"fim": ano, "semana": 0, "semana_abs": m.semana_abs(ano, 0), "genero": gen, "genero2": "", "elenco": [p.id], "diretor": "",
				"critica": nota, "bil": 0.0 if tv else custo * r.randf_range(0.6, 3.6), "est": true, "custo": custo, "ret": Rivais.retencao(gen, nota, ano),
				"pais": iso, "estudio": Nomes.estudio(r, iso), "n": 20, "lingua": p.linguas[0], "trofeu": festival, "dur": 0 if tv else r.randi_range(76, 135)}
			if tv: o.merge({"eps": r.randi_range(6, 22), "temporadas": 1, "audiencia": r.randf_range(0.16, 4.5)})
			if festival: p.louros.push_front(["Troféu Ribalta · Interpretação", ano, titulo])
			m.trajetos.arquivo[obra] = o
			p.passado.append(obra)


static func morte(m: Mundo, id: String) -> int:
	var a := int(m.pessoa(id).get("morte", 0))
	return a if a > 0 and a <= m.ano() else 0


static func pode_conversar(m: Mundo, id: String) -> bool:
	return id != Fundador.ID and m.novatos.has(id) and m.novatos[id].get("ficticio", false) and Elenco.ativo(m, id) and not Mirins.menor(m, id)


static func perfil(id: String) -> int:
	return hash(id + "|motivacao") % PERFIS.size()


static func historia(m: Mundo, id: String) -> String:
	var p := m.pessoa(id)
	var texto: String = HISTORIAS[hash(id + "|historia") % HISTORIAS.size()]
	var v: Dictionary = m.vivo(id)
	if v.get("ultimo", "") != "": texto += " O trabalho mais recente registrado foi “%s”." % v.ultimo
	elif p.get("passado", []):
		var primeiro := m.obra(p.passado[0])
		var ultimo := m.obra(p.passado[-1])
		if primeiro: texto += " Estreou em “%s”, em %d." % [primeiro.titulo, primeiro.ano]
		if ultimo and primeiro and primeiro.id != ultimo.id: texto += " Em “%s”, interpretou %s." % [ultimo.titulo, ultimo.papel]
	if morte(m, id): texto += " Morreu em %d." % p.morte
	elif v.get("apos", false): texto += " Encerrou a carreira."
	else: texto += " " + MOTIVOS[perfil(id)]
	return texto


## Popularidade mede o público recente e esfria com o tempo. Reputação é cumulativa.
static func popularidade(m: Mundo, id: String) -> float:
	var e := m.vivo(id)
	var janela := maxf(0, m.semana - int(e.get("pulso_s", 0))) / 52.0
	return clampf(m.fama(id) + float(e.get("pulso", 0)) * pow(0.55, janela), 0, 100)


static func reputacao(m: Mundo, id: String) -> float:
	var p := m.pessoa(id)
	if id == Fundador.ID: return float(m.fundador.get("reputacao", 0))
	var proj := minf(19, float(p.get("fama", 0)) * 0.22 + 2.5 * p.get("louros", []).size()) if p.get("ficticio", false) else minf(18, m.fama(id) * 0.19)
	return clampf(0.64 * float(p.get("talento", 0)) + proj + float(m.vivo(id).get("oficio", 0)), 0, 100)


static func registrar(m: Mundo, id: String, chave: String, titulo: String, arte: float, publico: float, obra := "") -> void:
	if id == "" or m.pessoa(id).is_empty(): return
	var e := m.mexe(id)
	if not e.has("trajeto"): e.trajeto = {}
	if e.trajeto.has(chave): return
	var antes := popularidade(m, id)
	var base := reputacao(m, id)
	e.pulso = clampf(antes - m.fama(id) + publico, -32, 35)
	e.pulso_s = m.semana
	e.oficio = clampf(float(e.get("oficio", 0)) + arte, -32.0, 52.0)
	var rep := reputacao(m, id)
	var pop := popularidade(m, id)
	e.trajeto[chave] = {"s": m.semana, "texto": titulo, "obra": obra, "rep": rep, "pop": pop, "dr": rep - base, "dp": pop - antes}


static func publicado(m: Mundo, id: String, chave: String, obra: String, titulo: String, nota: float, publico: float, alcance: float, peso: float) -> void:
	if id == "": return
	var e := m.mexe(id)
	if e.get("trajeto", {}).has(chave): return
	Estrelato.publicado(m, id, publico, alcance, peso)
	var impacto := clampf((publico - 55) * 0.22 + alcance, -7.0, 13.0)
	registrar(m, id, chave, titulo, clampf((nota - 58) * 0.14, -5, 6) * peso, impacto * peso, obra)
	e.ultimo = titulo


static func filme(m: Mundo, f: Dictionary, alcance: float) -> void:
	var vistos := {}
	for cargo in Producao.cargos(f):
		var id := Producao.quem(f, cargo)
		if id == "": continue
		var w := maxf(0.28, float(f.papeis[cargo.substr(1).to_int()].peso)) if cargo.begins_with("p") else (0.85 if cargo == "direcao" else 0.38)
		vistos[id] = maxf(vistos.get(id, 0), w)
	for id in vistos: publicado(m, id, "filme/" + f.id, f.id, f.titulo, f.critica, f.publico_nota, alcance, vistos[id])


static func premio(m: Mundo, q: Dictionary, cat: Dictionary) -> void:
	if q.get("festival", false): return # o festival seleciona a obra, não o intérprete
	for x in cat.indicados:
		var id: String = x.get("pessoa", "")
		if id == "" or (not x.meu and not m.novatos.has(id)): continue
		var venceu: bool = x.obra == cat.vence and id == cat.pessoa
		var chave := "juri/%s/%d/%s/%s" % [q.cerimonia, q.ano, cat.cat, x.obra]
		var titulo := "%s · %s · %s" % [q.nome, Banco.categorias.get(cat.cat, cat.cat), x.titulo]
		var e := m.mexe(id)
		if e.get("trajeto", {}).has(chave): continue
		if not e.has("juri"): e.juri = []
		e.juri.push_front({"ano": q.ano, "ganhou": venceu, "titulo": titulo, "obra": x.obra})
		if venceu and not x.meu: e.premios.push_front(["%s · %s" % [q.nome, Banco.categorias.get(cat.cat, cat.cat)], q.ano, x.titulo])
		registrar(m, id, chave, ("Vitória · " if venceu else "Indicação · ") + titulo, 5.5 if venceu else 1.3, 3.8 if venceu else 0.9, x.obra)


static func _ocupado(m: Mundo, id: String) -> bool:
	if m.vivo(id).get("agenda", []).any(func(x): return int(x.ate) >= m.semana): return true
	for f in m.filmes.values():
		if f.fase in ["desenvolvimento", "pre", "filmagem"] and id in Producao.gente(f): return true
	for s in m.series.values():
		if s.fase != "encerrada" and s.papeis.any(func(x): return x.ator == id): return true
	return false


static func virar_ano(m: Mundo) -> void:
	Mirins.virar_ano(m)
	Estrelato.virar_ano(m)
	# Ano histórico só entra no memorial quando chega ao calendário.
	for id in m.favoritos + m.vivos.keys():
		if m.novatos.has(id) or id in m.trajetos.memorial: continue
		var p := m.pessoa(id)
		if p and int(p.get("morte", 0)) == m.ano():
			m.trajetos.memorial.push_front(id)
	for id in m.novatos:
		var p: Dictionary = m.novatos[id]
		if id == Fundador.ID or not p.get("ficticio", false) or int(p.morte) != 0: continue
		var idade := m.ano() - int(p.nasc)
		if idade < 67 or _ocupado(m, id): continue
		# Só personagens simulados. Sem inventar circunstâncias ou causas.
		var risco := clampf(0.009 * pow(1.102, idade - 67), 0.0, 0.60)
		if idade < 105 and m.rng.randf() >= risco: continue
		p.morte = m.ano()
		var e := m.mexe(id)
		e.apos = true
		e.agenda = []
		m.trajetos.prazos.erase(id)
		m.olheiros.casa.erase(id)
		m.bastidores.casais = m.bastidores.casais.filter(func(c): return c.a != id and c.b != id)
		m.trajetos.memorial.push_front(id)
		var obra := String(e.get("ultimo", ""))
		m.noticia("elenco", "%s morre aos %d anos.%s" % [p.nome, idade, " O público recorda “%s”." % obra if obra else ""], "", id)


static func semana(m: Mundo) -> void:
	Constituicao.semana(m)
	Estrelato.semana(m)
	for id in m.trajetos.prazos.keys():
		if m.semana > int(m.trajetos.prazos[id].ate): resolver(m, id, "")


static func gravar(m: Mundo, producao: Dictionary) -> void:
	for k in producao.papeis.size():
		var id: String = producao.papeis[k].ator
		var promessa: Dictionary = m.trajetos.prazos.get(id, {})
		if promessa and (promessa.tipo == "elenco" or k == 0): resolver(m, id, producao.titulo)


static func resolver(m: Mundo, id: String, titulo: String) -> void:
	if not m.trajetos.prazos.has(id): return
	var e := m.mexe(id)
	m.trajetos.prazos.erase(id)
	var cumpriu := titulo != ""
	var efeito := 13.0 if cumpriu else -16.0
	m.mudar_relacao(id, efeito)
	e.palavra = "cumpriu" if cumpriu else "quebrou"
	e.conversas.push_front({"s": m.semana, "eu": "Compromisso cumprido · " + titulo if cumpriu else "O prazo terminou sem uma escalação.",
		"fala": "Você guardou meu lugar. Vou levar isso comigo para o set." if cumpriu else "Recusei uma leitura porque contei com essa vaga. Da próxima vez, quero a proposta por escrito.", "efeito": efeito})
	m.noticia("elenco", "%s · %s" % [m.pessoa(id).nome, e.conversas[0].eu], "", id)


static func convite(m: Mundo, id: String) -> String:
	if not pode_conversar(m, id): return ""
	var e := m.vivo(id)
	var p := m.pessoa(id)
	if m.trajetos.prazos.has(id): return "Ainda estou separando as datas. Já temos roteiro?"
	if e.get("palavra", "") == "quebrou": return "A última proposta ficou só na conversa. O que mudou?"
	if e.get("palavra", "") == "cumpriu": return "Você cumpriu o combinado. Vim ouvir o que vem depois."
	if e.get("juri", []): return "Depois da cerimônia eu só conseguia pensar na próxima cena. O que você tem em mãos?"
	if e.has("ultimo"): return "Depois de “%s”, queria mostrar outro lado meu. O que você imagina?" % e.ultimo
	return ["Se eu topar, posso testar a cena de dois jeitos antes de escolhermos?", "Será que vão se lembrar de mim quando saírem do cinema?", "Quero conhecer quem vai contracenar comigo. Como você costuma ensaiar?", "Pode me contar por que pensou em mim para um filme de %s?" % Banco.genero(p.fortes[0]).to_lower()][perfil(id)]


static func opcoes(m: Mundo, id: String) -> Array:
	if not pode_conversar(m, id) or m.trajetos.prazos.has(id): return []
	var e := m.vivo(id)
	if m.semana < int(e.get("voltar", 0)): return []
	var v := []
	if not e.get("testado", false):
		v.append(["teste", "Vamos ensaiar agora. Quero ver sua leitura.", "Teste de câmera · " + m.dinheiro(Olheiros.custo_teste(m))])
	var p := m.pessoa(id)
	if p.get("passado", []) and not e.get("lembranca", false):
		var ob := m.obra(p.passado[-1])
		v.append(["lembrar", "Como você encontrou o jeito de interpretar %s em “%s”?" % [ob.papel, ob.titulo], "Conversar sobre um trabalho anterior"])
	if not e.get("conheci", false):
		v.append(["ouvir", "Antes de decidir, me conta o que você quer fazer.", "Ouvir sem assumir um compromisso"])
	if int(m.pessoa(id).bits) & 1:
		v.append(["elenco", "Quero você no elenco, mesmo em um papel menor.", "Iniciar a produção de um filme ou piloto em até 16 semanas"])
		v.append(["principal", "A primeira posição no elenco é sua.", "Iniciar um filme ou piloto no papel principal em até 26 semanas"])
	if e.get("palavra", "") == "quebrou": v.append(["desculpa", "Eu falhei com você. Desculpa por ter segurado a sua agenda.", "Reconhecer o atraso"])
	v.append(["adiar", "Preciso ler mais um roteiro. Não reserve datas por mim.", "Encerrar a reunião sem compromisso"])
	return v


static func responder(m: Mundo, id: String, acao: String) -> bool:
	var lista := opcoes(m, id).filter(func(x): return x[0] == acao)
	if lista.is_empty(): return false
	var e := m.mexe(id)
	var tom := perfil(id)
	var fala := ""
	var efeito := 0
	match acao:
		"teste":
			if not Olheiros.testar(m, id): return false
			fala = ["Na segunda tomada deixei o silêncio durar. Deu para sentir a diferença?", "Na última, olhei direto para a lente. Essa eu mostraria ao público.", "Posso voltar com alguém para ler a outra parte?", "Eu mudei o fim da fala. Era esse risco que eu queria correr."][tom]
			efeito = 6 if tom in [0, 2] else 3
		"lembrar":
			e.lembranca = true
			var ob := m.obra(m.pessoa(id).passado[-1])
			fala = ["Comecei tirando quase todas as falas. Queria saber se dava para entender %s pelo jeito de entrar na sala.", "Guardei uma carta de quem assistiu. A pessoa jurava que conhecia alguém igual a %s.", "No ensaio, um colega me interrompeu. Eu perdi a fala, dei risada e ali apareceu %s.", "O roteiro dizia que %s chorava. Pedi outra tomada e deixei só a voz falhar. É a que ficou."][tom] % ob.papel
			efeito = 3
		"ouvir":
			e.conheci = true
			fala = ["Quero interpretar alguém que esconde o que sente. Se der para ensaiar, melhor.", "Quero que a minha família consiga ver o filme na cidade dela. Pensa na distribuição também.", "Me chama para fazer a leitura com o elenco. É ouvindo os outros que encontro a personagem.", "Quero opinar na última cena. Posso até mudar de ideia no ensaio."][tom]
			efeito = 4 if tom == 2 else 2
		"principal", "elenco":
			var principal := acao == "principal"
			var ate := m.semana + (26 if principal else 16)
			m.trajetos.prazos[id] = {"desde": m.semana, "ate": ate, "tipo": acao}
			fala = ("Um papel principal? Vou me preparar." if principal else "Topo fazer parte da equipe.") + " Posso contar com isso até " + m.data_curta(ate) + "?"
		"desculpa":
			e.palavra = "reparou"
			fala = "Obrigada por reconhecer. Vou ouvir a próxima proposta." if m.pessoa(id).sexo == "F" else "Obrigado por reconhecer. Vou ouvir a próxima proposta."
			efeito = 4
		"adiar":
			fala = "Combinado. Vou seguir com os outros testes."
	if not e.has("conversas"): e.conversas = []
	e.conversas.push_front({"s": m.semana, "eu": lista[0][1], "fala": fala, "efeito": efeito})
	e.voltar = m.semana if acao in ["ouvir", "lembrar"] else m.semana + 4
	m.mudar_relacao(id, efeito)
	return true
