class_name Viagens
extends RefCounted
## Festivais e viagens: quem vai defender o filme, o que se vende no mercado de lá e as visitas a locações.

const COMITIVAS := [["Só a cópia do filme", "A lata vai sozinha. Ninguém apresenta a sessão.", 0.0], ["Direção", "Quem dirigiu apresenta e responde às perguntas.", 0.03],
	["Direção e protagonistas", "Tapete vermelho, fotos e uma mesa no mercado.", 0.12], ["Elenco inteiro e festa", "Uma noite da cidade é do seu filme.", 0.42]]
const ACHADOS := ["A prefeitura fecha a rua de graça se o filme mostrar a cidade.", "Um galpão vazio perto do centro serve de estúdio.", "O sindicato local topa um acordo para a equipe toda.",
	"Um dono de hotel hospeda a equipe na baixa temporada.", "A comissão de cinema da região devolve parte dos gastos.", "Um produtor local empresta caminhões e gerador.", "A luz do fim da tarde dispensa metade dos refletores."]
const DESCONTO := 0.88


static func comecar(m: Mundo) -> void:
	m.viagens = {"visitas": {}, "indo": []}


## Distância pelo globo, de 0 (em casa) a 1 (outro lado do mundo).
static func distancia(m: Mundo, lat: float, lon: float) -> float:
	var p: Dictionary = Banco.paises.get(m.estudio.pais, {"lat": 0.0, "lon": 0.0})
	var a := deg_to_rad(p.lat)
	var b := deg_to_rad(lat)
	return acos(clampf(sin(a) * sin(b) + cos(a) * cos(b) * cos(deg_to_rad(lon - p.lon)), -1.0, 1.0)) / PI


## De navio até os anos 50, de avião depois.
static func navio(ano: int) -> bool:
	return ano < 1952


# ---------------------------------------------------------------- festivais

static func exclusivo(c: Dictionary) -> bool:
	return c.get("reserva_estreia", false)


static func pode_inscrever(f: Dictionary) -> bool:
	return f.fase in ["pos", "pronto"] and f.get("fest_fase", "") not in ["inscrito", "selecionado"]


## Chance de passar na seleção, pela leitura que a casa faz do filme.
static func chance(m: Mundo, f: Dictionary, c: Dictionary) -> float:
	var n: float = float(Bilheteria.leitura(m, f).critica) + m.estudio.prestigio * 0.12 + (6.0 if f.genero in c.bom else -5.0) + Vivencia.efeito(m, "festival")
	return clampf(1.0 / (1.0 + exp(-(n - 52.0 - float(c.peso) * 0.22) / 3.2)), 0.02, 0.98)


static func semanas_ate(m: Mundo, c: Dictionary) -> int:
	return posmod(int(c.semana) - m.semana % 52, 52)


## A seleção fecha três semanas antes.
static func aberto(m: Mundo, c: Dictionary) -> bool:
	return semanas_ate(m, c) > 3


static func custo_comitiva(m: Mundo, c: Dictionary, k: int) -> float:
	return float(COMITIVAS[k][2]) * m.indice() * (0.45 + 1.1 * distancia(m, c.lat, c.lon))


## Troca quem viaja; a diferença já paga volta.
static func levar(m: Mundo, f: Dictionary, k: int) -> bool:
	if f.get("fest_fase", "") not in ["inscrito", "selecionado"]: return false
	var c := Premios.festival(f.festival)
	var dif := custo_comitiva(m, c, k) - custo_comitiva(m, c, f.get("comitiva", 0))
	if dif > m.estudio.caixa: return false
	m.paga_filme(f, dif)
	f.comitiva = k
	if k > 0: Campanha.evento(m, "comitiva")
	return true


## A sessão no festival: aplauso, imprensa e contratos de distribuição.
static func sessao(m: Mundo, f: Dictionary, c: Dictionary) -> void:
	if f.get("circuito", []).any(func(x): return x.fest == c.id and x.s == m.semana): return
	var k: int = f.get("comitiva", 0)
	var gosto: float = f.critica * 0.65 + f.publico_nota * 0.35 + (4.0 if f.genero in c.bom else 0.0)
	var palmas := maxi(0, int(round((gosto - 52.0) * 0.17 + k * 0.8 + m.rng.randfn(0, 1.2))))
	f.hype += float(c.peso) * 0.025 * k
	var n := clampi(int(round((gosto - 45.0) / 45.0 * float(c.peso) / 100.0 * (3.0 + 3.0 * k))), 0, 14)
	var vendas: Array = f.get("vendas", [])
	var alvo := []
	for iso in Banco.paises:
		if m.diretoria.direitos.any(func(d): return d.filme == f.id and d.fim >= m.semana and d.iso in ["*", iso]): continue
		if iso != m.estudio.pais and iso not in vendas: alvo.append([iso, m.fatia(iso) * m.rng.randf_range(0.4, 1.6) * (1.0 + 0.6 * float(iso == c.iso))])
	alvo.sort_custom(func(a, b): return a[1] > b[1])
	var novos := alvo.slice(0, n).map(func(x): return x[0])
	n = novos.size()
	f.vendas = vendas + novos
	var adiante: float = Producao.custo_total(f) * 0.006 * n * clampf(gosto / 70.0, 0.4, 1.3)
	if n:
		m.recebe_filme(f, adiante)
		for iso in novos:
			m.diretoria.direitos.append({"filme": f.id, "titulo": f.titulo, "midia": "salas", "nome": "Distribuição em salas · " + c.nome,
				"iso": iso, "exclusiva": true, "inicio": m.semana, "fim": m.semana + 51, "dur": 52, "valor": adiante/n, "pre": true})
	if not f.has("circuito"): f.circuito = []
	f.circuito.append({"fest": c.id, "s": m.semana, "palmas": palmas, "vendas": novos, "adiante": adiante, "comitiva": k})
	f.comitiva = 0
	var t := "%s é recebido em silêncio no %s." % [f.titulo, c.nome]
	if palmas >= 7: t = "%s para o %s: %d minutos de aplauso de pé." % [f.titulo, c.nome, palmas]
	elif palmas >= 2: t = "%s sai do %s com %d minutos de aplauso." % [f.titulo, c.nome, palmas]
	elif palmas == 1: t = "Aplauso educado para %s no %s." % [f.titulo, c.nome]
	if n: t += " Distribuidoras de %d %s fecham negócio." % [n, "país" if n == 1 else "países"]
	m.noticia("festival", t, f.id)


# ---------------------------------------------------------------- locações

static func visitada(m: Mundo, id: String) -> bool:
	return m.viagens.visitas.has(id)


static func a_caminho(m: Mundo, id: String) -> Dictionary:
	for v in m.viagens.indo: if v.loc == id: return v
	return {}


static func custo_visita(m: Mundo, l: Dictionary) -> float:
	return 0.05 * m.indice() * (0.35 + 1.5 * distancia(m, l.lat, l.lon))


static func semanas_visita(m: Mundo, l: Dictionary) -> int:
	return 1 + int(round(distancia(m, l.lat, l.lon) * (9.0 if navio(m.ano()) else 1.6)))


static func visitar(m: Mundo, id: String) -> bool:
	var l := Banco.locacao(id)
	if visitada(m, id) or a_caminho(m, id) or m.viagens.indo.size() >= 3 or custo_visita(m, l) > m.estudio.caixa: return false
	m.pagar(custo_visita(m, l))
	m.viagens.indo.append({"loc": id, "ini": m.semana, "volta": m.semana + semanas_visita(m, l)})
	return true


static func semana(m: Mundo) -> void:
	for v in m.viagens.indo.duplicate():
		if m.semana < int(v.volta): continue
		m.viagens.indo.erase(v)
		m.viagens.visitas[v.loc] = {"s": m.semana, "achado": m.rng.randi() % ACHADOS.size()}
		m.noticia("estudio", "Sua equipe volta de %s com contatos e fotos. Filmar lá ficou mais barato." % Banco.locacao(v.loc).nome)


## Quem já conhece o lugar gasta menos para filmar nele.
static func fator(m: Mundo, id: String) -> float:
	return DESCONTO if visitada(m, id) else 1.0


## Filmes da casa rodados neste lugar.
static func filmados(m: Mundo, id: String) -> Array:
	return m.filmes.values().filter(func(f): return id in f.locais and f.fase not in ["desenvolvimento", "pre", "cancelado"])


## Carimbos do passaporte, do mais recente para o mais antigo: {tipo, id, s, nome, iso, filme}.
static func carimbos(m: Mundo) -> Array:
	var v := []
	for id in m.viagens.visitas: v.append({"tipo": "visita", "id": id, "s": m.viagens.visitas[id].s, "nome": Banco.locacao(id).nome, "iso": Banco.locacao(id).iso, "filme": ""})
	for f in m.filmes.values():
		if f.fase not in ["desenvolvimento", "pre", "cancelado"]:
			for id in f.locais: v.append({"tipo": "filmagem", "id": id, "s": f.get("filmado", m.semana), "nome": Banco.locacao(id).nome, "iso": Banco.locacao(id).iso, "filme": f.id})
		for x in f.get("circuito", []):
			var c := Premios.festival(x.fest)
			v.append({"tipo": "premio" if f.premios.any(func(p): return p[3] == c.id) else "festival", "id": c.id, "s": x.s, "nome": c.nome, "iso": c.iso, "filme": f.id})
	v.sort_custom(func(a, b): return a.s > b.s)
	return v
