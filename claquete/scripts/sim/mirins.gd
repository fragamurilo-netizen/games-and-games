class_name Mirins
extends RefCounted
## Atores mirins e adolescentes. São sempre inventados: gente real só entra no jogo a partir dos 18 anos.
## A trava da casa mora aqui: quem tem menos de 18 fica fora de romance, escândalo, favores, conversa de camarim e temas adultos,
## e o filme que tem um papel assim não recebe gênero, classificação, cena, tom nem composição de capa desses assuntos.

const ADULTO := 18
const MIN := 5
const GENEROS := ["aventura", "comedia", "drama", "fantasia", "musical", "ficcao", "historico"]
const PUBLICOS := ["livre", "12"]
const TIPOS_FORA := ["romance", "luta", "susto"]
const CENAS_FORA := ["bar_briga", "ritual", "sessao", "casa_escura", "fundo_poco", "mentira", "batalha", "cerco", "duelo_verbal", "traicao", "interrogatorio", "cofre", "planejamento", "voz_perdida"]
const CAPAS_FORA := ["real_abraco", "ficha_policial", "espia", "alvo", "cabeca", "real_fuga", "real_olhos", "au_termica", "au_raiox", "au_investigacao", "au_teia", "au_fios", "au_campo", "taro"]
const POSES := ["parado", "cintura", "aceno", "mostra", "heroi", "queixo", "aponta"]
const EXPR := ["sorriso", "riso", "surpresa", "determinado", "neutro"]
const EM_CASA := 16   ## quantos jovens a agência mantém

## A história quando quem conduz é criança ou adolescente: [menino, menina], gatilho, objetivo, obstáculo, aposta.
const PROT := [["um garoto que desenha mapas de lugares que não existem", "uma garota que desenha mapas de lugares que não existem"], ["o aluno novo da escola", "a aluna nova da escola"], ["o caçula de uma família barulhenta", "a caçula de uma família barulhenta"],
	["um menino que conserta rádios", "uma menina que conserta rádios"], ["o filho do faroleiro", "a filha do faroleiro"], ["um garoto que fala com os bichos do bairro", "uma garota que fala com os bichos do bairro"], ["o goleiro reserva do time da rua", "a goleira reserva do time da rua"], ["um menino que cuida do avô", "uma menina que cuida do avô"]]
const GATILHO := ["encontra uma caixa enterrada no quintal", "recebe uma carta endereçada a outra pessoa", "descobre uma passagem atrás da estante", "ouve um pedido de ajuda no rádio", "acha um bicho que ninguém sabe o nome", "vê o parque do bairro ganhar uma placa de venda", "herda o caderno do avô", "perde o último ônibus da excursão"]
const OBJETIVO := ["quer chegar ao fim do mapa antes das férias acabarem", "tenta juntar a turma que ninguém escolheu", "precisa levar o visitante de volta para casa", "decide montar o maior espetáculo que a cidade já viu", "quer provar que a história do avô era verdade", "tenta salvar o parque com uma ideia maluca", "atravessa a cidade para entregar o que prometeu"]
const OBSTACULO := ["um inverno que não quer acabar", "o prefeito que não gosta de barulho", "uma diretora que nunca perde uma aposta", "um colecionador muito paciente", "a própria turma, que já não acredita", "um relógio que anda para trás"]
const APOSTA := ["se der certo, a cidade inteira muda de ideia", "se falhar, a turma se separa no fim do verão", "o que está em jogo é a última casa da rua", "ninguém vai lembrar se eles desistirem agora", "crescer vai custar alguma coisa, e vai valer a pena"]


# ---------------------------------------------------------------- a trava

static func menor(m: Mundo, id: String) -> bool:
	if id == "": return false
	var p := m.pessoa(id)
	return not p.is_empty() and m.ano() - int(p.nasc) < ADULTO


static func papel(p: Dictionary) -> bool:
	return not p.is_empty() and int(p.get("idade_max", 99)) < ADULTO


## O filme tem criança ou adolescente em algum papel?
static func tem(f: Dictionary) -> bool:
	return f.get("papeis", []).any(papel)


static func quantos(f: Dictionary) -> int:
	return f.get("papeis", []).filter(papel).size()


## O gênero e a classificação deixam ter papel de menor de idade?
static func cabe(f: Dictionary) -> bool:
	return f.genero in GENEROS and (f.get("genero2", "") == "" or f.genero2 in GENEROS) and f.get("publico", "12") in PUBLICOS and not f.has("adulto")


## Por que esta pessoa não pode ficar com este papel; vazio quando pode. Vale para os dois lados.
static func impede(m: Mundo, id: String, f: Dictionary, cargo: String) -> String:
	var jovem := menor(m, id)
	if not cargo.begins_with("p"): return "Menor de 18 anos só atua" if jovem else ""
	var pap: Dictionary = f.papeis[cargo.substr(1).to_int()]
	if papel(pap):
		return "" if jovem else "O papel é de criança ou adolescente"
	if jovem: return "Este papel é para maiores de 18"
	return ""


static func cena_cabe(c: Dictionary) -> bool:
	return c.tipo not in TIPOS_FORA and c.id not in CENAS_FORA


static func capa_cabe(comp: String) -> bool:
	return comp not in CAPAS_FORA


# ---------------------------------------------------------------- roteiro

## O lugar da criança na história: "" (não tem), "apoio", "par" ou "heroi". r já tem gênero, classificação e tema.
static func sortear(m: Mundo, r: Dictionary) -> String:
	if not cabe(r): return ""
	var x := m.rng.randf()
	var livre: bool = r.publico == "livre"
	if x < (0.11 if livre else 0.05): return "heroi"
	if x < (0.19 if livre else 0.09): return "par"
	if x < (0.42 if livre else 0.2): return "apoio"
	return ""


static func idade_central(m: Mundo) -> int:
	return m.sortear([7, 9, 10, 11, 12, 13, 14, 15, 16])


static func enredo(m: Mundo, sexo: String) -> Dictionary:
	return {"prot": m.sortear(PROT)[0 if sexo == "M" else 1], "gat": m.sortear(GATILHO), "obj": m.sortear(OBJETIVO), "ant": m.sortear(OBSTACULO), "apo": m.sortear(APOSTA)}


## Última conferência do roteiro, venha ele de onde vier (sequência, sorteio com peças presas, encontro de sagas):
## a faixa de idade nunca atravessa os 18 e, se o filme deixou de caber, quem era criança cresceu entre um filme e outro.
static func regular(m: Mundo, r: Dictionary) -> void:
	var serve := cabe(r)
	for p in r.papeis:
		var meio := (int(p.idade_min) + int(p.idade_max)) / 2.0
		if meio >= ADULTO or not serve:
			var sobe := maxi(0, ADULTO - int(p.idade_min))
			p.idade_min = int(p.idade_min) + sobe
			p.idade_max = maxi(int(p.idade_max), p.idade_min + 6)
		elif int(p.idade_max) >= ADULTO or int(p.idade_min) < MIN:
			p.idade_min = maxi(MIN, int(p.idade_min))
			p.idade_max = mini(ADULTO - 1, maxi(int(p.idade_max), int(p.idade_min) + 2))
	if not tem(r): return
	var fora: Array = range(r.cenas.size()).filter(func(k): return not cena_cabe(r.cenas[k]))
	if fora.is_empty(): return
	var usadas := {}
	for c in r.cenas: usadas[c.id] = true
	for k in fora: r.cenas[k] = Roteiro.montar_cena(r, _outra(m, r, int(r.cenas[k].slot), usadas), int(r.cenas[k].slot))


static func _outra(m: Mundo, r: Dictionary, slot: int, usadas: Dictionary) -> Dictionary:
	var livres: Array = Banco.roteiros.cenas.filter(func(c): return cena_cabe(c) and float(slot) in c.slot)
	for f in [func(c): return not usadas.has(c.id) and r.genero in c.generos, func(c): return not usadas.has(c.id), func(_c): return true]:
		var v := livres.filter(f)
		if v.size():
			var c: Dictionary = m.sortear(v)
			usadas[c.id] = true
			return c
	return Banco.roteiros.cenas[1]


# ---------------------------------------------------------------- gente

## A agência mantém jovens de várias idades. Roda num fluxo de sorteio próprio para não mexer na sorte da partida.
static func povoar(m: Mundo) -> void:
	_a_parte(m, ["mirins", m.ano0, m.ano()], func():
		var ha := 0
		for id in m.novatos: if menor(m, id): ha += 1
		var mundo := ["US", "GB", "BR", "KR", "FR", "MX", "JP", "IN", "NG", "ES", "CA", "AU"]
		for i in range(ha, EM_CASA):
			var iso: String = m.estudio.pais if i % 2 == 0 else mundo[m.rng.randi() % mundo.size()]
			_novo(m, iso, "F" if i % 4 < 2 else "M", 6 + (i * 5) % 12))


static func _novo(m: Mundo, iso: String, sexo: String, idade: int) -> String:
	var p := m.novo_talento("ator", iso, sexo, clampi(idade, MIN, ADULTO - 1), 63.0)
	p.id = m.novo_id("n")
	p.mirim = true
	p.desc = "talento mirim"
	p.fama = m.rng.randf_range(3, 16)
	p.bio = "Personagem do jogo. Começou a atuar aos %d anos, com a família por perto em cada set." % idade
	m.novatos[p.id] = p
	return p.id


## Pelo menos quatro jovens possíveis para cada papel de menor do filme, na língua dele.
static func agencia(m: Mundo, f: Dictionary) -> void:
	if not tem(f): return
	_a_parte(m, ["agencia", f.id], func():
		var pais: String = f.get("pais", m.estudio.pais)
		if Banco.paises.get(pais, {}).get("lingua", "") != f.lingua: pais = m.estudio.pais
		for pap in f.papeis:
			if not papel(pap): continue
			var ha := 0
			for id in m.novatos:
				var p: Dictionary = m.novatos[id]
				var a := m.ano() - int(p.nasc)
				if a >= int(pap.idade_min) and a <= int(pap.idade_max) and p.sexo == pap.sexo and f.lingua in p.linguas and m.vivo(id).get("agenda", []).is_empty(): ha += 1
			for k in range(ha, 4): _novo(m, pais, pap.sexo if pap.sexo in ["F", "M"] else ["F", "M"][k % 2], m.rng.randi_range(int(pap.idade_min), int(pap.idade_max))))


## Teste aberto para um papel jovem: a fila é toda de talentos inventados da idade certa.
static func audicao(m: Mundo, f: Dictionary, pap: Dictionary, n: int) -> Array:
	var ids := []
	_a_parte(m, ["audicao", f.id, m.semana, pap.nome], func():
		var pais: String = f.get("pais", m.estudio.pais)
		for i in n: ids.append(_novo(m, pais, pap.sexo if pap.sexo in ["F", "M"] else ["F", "M"][i % 2], m.rng.randi_range(int(pap.idade_min), int(pap.idade_max)))))
	for id in ids:
		var mg := 9.0 - m.nivel("elenco")
		m.mexe(id).merge({"achado": m.semana, "visto": {"v": clampf(float(m.pessoa(id).talento) + ((absi(hash(id)) % 100) / 50.0 - 1.0) * mg * 0.5, 20, 99), "mg": mg}}, true)
	return ids


static func _a_parte(m: Mundo, chave: Array, faz: Callable) -> void:
	var s := m.rng.seed
	var e := m.rng.state
	m.rng.seed = hash([s] + chave)
	faz.call()
	m.rng.seed = s
	m.rng.state = e


## Quem faz 18 passa à carreira adulta. Quem nunca filmou nem tem compromisso segue outra vida.
static func virar_ano(m: Mundo) -> void:
	for id in m.novatos.keys():
		var p: Dictionary = m.novatos[id]
		if not p.get("mirim", false) or m.ano() - int(p.nasc) < ADULTO: continue
		p.erase("mirim")
		p.desc = "talento novo"
		var e := m.vivo(id)
		if e.get("filmes", []).size():
			p.cresceu = m.ano()
			m.noticia("elenco", "%s faz 18 anos com %d %s no currículo e começa a carreira adulta." % [p.nome, e.filmes.size(), "filme" if e.filmes.size() == 1 else "filmes"], "", id)
		elif id not in m.favoritos and e.get("agenda", []).is_empty() and not m.filmes.values().any(func(f): return id in Producao.gente(f)):
			m.novatos.erase(id)
			m.vivos.erase(id)
	povoar(m)


# ---------------------------------------------------------------- set

## Jornada curta, escola no set e responsável presente: a filmagem fica mais longa e um pouco mais cara.
static func semanas(f: Dictionary) -> int:
	return 0 if f.get("tecnica", "live") != "live" else mini(3, quantos(f))


static func custo_semana(m: Mundo, f: Dictionary) -> float:
	return 0.0 if f.fase != "filmagem" else 0.0022 * quantos(f) * m.indice()


static func regra(p: Dictionary) -> String:
	return "%s no set, escola todo dia e responsável sempre presente." % ("Até 4 horas" if int(p.get("idade_max", 12)) <= 8 else ("Até 6 horas" if int(p.get("idade_max", 12)) <= 15 else "Até 8 horas"))
