class_name Mundo
extends RefCounted
## Estado vivo da partida e o relógio semanal. Não conhece tela nenhuma: a interface lê e chama métodos.
## Dinheiro em milhões de dólares da época. Quem vive na base mundial só ganha registro aqui quando algo muda.

const Mostra := preload("res://scripts/sim/mostra.gd")
const VERSAO := 2
static var PASTA := "user://partidas"   ## os testes trocam por outra, para não tocar nas partidas de ninguém
const ANO_MIN := 1920
const ANO_MAX := 2027

var rng := RandomNumberGenerator.new()
var ano0 := 2027
var semana := 0
var contador := 0
var estudio := {}
var fundador: Dictionary = {}
var diretoria: Dictionary = {}
var mercado_vivo: Dictionary = {}
var vivos := {}        ## id -> estado de quem cruzou com a partida
var trajetos := {}
var novatos := {}      ## pessoas fictícias que renovam o mercado
var filmes := {}       ## filmes do jogador
var series := {}
var gerados := {}      ## ano -> filmes concorrentes inventados (2027 em diante)
var tv := {}           ## ano -> séries inventadas da safra (2027 em diante)
var alterados := {}    ## filme real -> o que a partida mudou nele
var roteiros := []
var titulos := {}
var demanda := {}
var franquias := {}
var negociacoes := {}
var pendencias := []
var noticias := []
var redes := []
var recebiveis := []
var historico := []
var temporada := {}
var premiacoes := []
var anais := {}        ## premiação -> ano -> categoria -> [obra, título, pessoa, é meu, quem perdeu o lugar]
var conquistas := {}
var metas := []
var anuario := []      ## um resumo por ano fechado
var favoritos := []
var olheiros := {}     ## equipe de olheiros, relatórios e contratos de revelação (Olheiros)
var bastidores := {}  ## casais, favores, polêmicas e censura (Bastidores); vazio em partidas antigas
var acervo := {}          ## notas de quem joga, lista e sabatina (Acervo)
var jornal := {}          ## última conversa com a imprensa e última publicação (Jornal)
var viagens := {}         ## visitas a locações e equipes na estrada (Viagens)
var fim := ""

var _obras := {}       ## cache de obras no formato comum
var _agenda_rivais := {}  ## participações por pessoa, só para a safra em produção


func _campos() -> Array:
	return ["ano0", "semana", "contador", "estudio", "fundador", "diretoria", "mercado_vivo", "vivos", "trajetos", "novatos", "filmes", "series", "gerados", "tv", "alterados", "roteiros", "titulos", "demanda", "franquias", "negociacoes", "pendencias",
		"noticias", "redes", "recebiveis", "historico", "temporada", "premiacoes", "anais", "conquistas", "metas", "anuario", "favoritos", "olheiros", "bastidores", "viagens", "jornal", "acervo", "fim"]


# ---------------------------------------------------------------- início, salvar e carregar

static func novo(nome: String, porte: String, ano := 2027, pais := "BR", semente := 0, bastidor := 0, op: Dictionary = {}) -> Mundo:
	Banco.carregar()
	var m := Mundo.new()
	m.rng.seed = semente if semente else int(Time.get_unix_time_from_system() * 1000.0)
	m.ano0 = clampi(ano, ANO_MIN, ANO_MAX)
	var ini: Dictionary = Banco.mercado.inicios[porte]
	var i := Banco.indice(m.ano0)
	# Dinheiro local compra o mesmo filme local: em país barato o cofre começa menor.
	var custo: float = 0.04 + 0.96 * Banco.custo_pais(pais)
	m.estudio = {"nome": nome, "pais": pais, "porte": porte, "caixa": float(ini.caixa) * i * custo, "prestigio": float(ini.prestigio), "divida": 0.0, "negativo": 0, "deps": {}, "faturou": 0.0, "gastou": 0.0, "fundado": m.ano0, "seguidores": 1000}
	m.estudio.historia_alternativa = op.get("historia_alternativa", true)
	for d in Banco.mercado.departamentos: m.estudio.deps[d] = int(ini.deps)
	for g in Banco.generos: m.demanda[g] = Banco.entre(Banco.generos[g].moda, m.ano0) * m.rng.randf_range(0.92, 1.08)
	Rivais.gerar_ano(m, m.ano0)
	Rivais.gerar_ano(m, m.ano0 + 1)
	Series.gerar_ano(m, m.ano0)
	Olheiros.comecar(m)
	Bastidores.comecar(m, bastidor)
	Viagens.comecar(m)
	Jornal.comecar(m)
	Acervo.comecar(m)
	Diretoria.preparar(m)
	Fundador.comecar(m, op)
	Diretoria.montar_equipe(m)
	Rivais.preparar_semana(m)
	m._renovar_roteiros()
	m._novas_metas()
	Trajetoria.preparar(m)
	Estrelato.preparar(m)
	Mirins.povoar(m)
	if op.get("selo", "") != "": Selo.fundar(m, op.selo)
	if op.get("rivais", true): Concorrentes.comecar(m)
	Vivencia.comecar(m)
	if op.has("regras"): Regras.aplicar(m, op.regras)
	m.historico.append({"s": 0, "caixa": m.estudio.caixa, "prestigio": m.estudio.prestigio})
	m.noticia("estudio", "%s abre as portas %s, em %d." % [nome, Banco.no_pais(pais), m.ano0])
	return m


## Estúdio de mentira para o fundo do menu inicial.
static func vitrine() -> Mundo:
	var m := Mundo.new()
	m.estudio = {"nome": "Filmdom", "caixa": 1.0, "prestigio": 80.0, "pais": "US", "deps": {}}
	return m


## A vaga em que esta partida se grava sozinha: a carreira livre em "auto", a lata da campanha na dela.
func casa() -> String:
	return Campanha.VAGA if Campanha.e_lata(self) else "auto"


## Cópias no tempo de uma lata não passam por cima das da carreira livre.
func lata_de(nome: String) -> String:
	return "c_" + nome if Campanha.e_lata(self) else nome


func salvar(vaga := "") -> Error:
	if vaga == "": vaga = casa()
	DirAccess.make_dir_recursive_absolute(PASTA)
	var d := {"versao": VERSAO, "rng_seed": rng.seed, "rng_state": rng.state}
	for c in _campos(): d[c] = get(c)
	# Grava ao lado e só então troca, para uma queda no meio não estragar a partida salva.
	var tmp := "%s/%s.tmp" % [PASTA, vaga]
	var a := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if a == null: return FileAccess.get_open_error()
	a.store_var(d)
	var gravado := a.get_error()
	a.close()
	if gravado != OK: return gravado
	var r := DirAccess.rename_absolute(tmp, "%s/%s.sav" % [PASTA, vaga])
	if r == OK: _guarda_ficha(vaga)
	return r


## O cartão de visita da partida, que o menu mostra sem abrir o arquivo inteiro.
func ficha() -> Dictionary:
	var fs := lancados()
	fs.sort_custom(func(a, b): return a.lancado > b.lancado)
	var premios := 0
	for f in fs: premios += f.premios.size()
	var e := estudio
	return {"v": 1, "estudio": e.nome, "marca": e.get("marca", {"nome": e.nome, "pais": e.pais}).duplicate(true), "semente": rng.seed, "semana": semana, "ano": ano(), "data": data_txt(semana), "caixa": dinheiro(e.caixa), "vermelho": e.caixa < 0.0,
		"prestigio": int(e.prestigio), "filmes": fs.size(), "fazendo": meus().filter(func(f): return f.lancado < 0 and f.fase != "cancelado").size(), "premios": premios, "fundador": fundador.get("nome", ""),
		"cidade": Sedes.nome(e.cidade) if e.has("cidade") else Banco.pais(e.pais), "fim": fim, "capas": fs.slice(0, 5).map(func(f): return Cartaz.de(self, f).duplicate(true)), "titulos": fs.slice(0, 5).map(func(f): return f.titulo), "lata": Campanha.de(self).get("cap", "") if Campanha.e_lata(self) else ""}


func _guarda_ficha(vaga: String) -> Dictionary:
	var d := ficha()
	d.bytes = _tamanho(vaga)
	var a := FileAccess.open("%s/%s.ficha" % [PASTA, vaga], FileAccess.WRITE)
	if a: a.store_var(d)
	return d


static func _tamanho(vaga: String) -> int:
	var a := FileAccess.open("%s/%s.sav" % [PASTA, vaga], FileAccess.READ)
	return a.get_length() if a else -1


## A ficha de uma vaga. Se faltar, ou se a partida mudou por fora, abre a partida uma vez e refaz.
static func ficha_vaga(vaga: String) -> Dictionary:
	if not existe(vaga): return {}
	var a := FileAccess.open("%s/%s.ficha" % [PASTA, vaga], FileAccess.READ)
	if a:
		var d = a.get_var()
		if d is Dictionary and int(d.get("v", 0)) == 1 and int(d.get("bytes", -2)) == _tamanho(vaga): return d
	var m := abrir(vaga)
	return m._guarda_ficha(vaga) if m else {"v": 1, "ruim": true, "estudio": "Arquivo ilegível", "marca": {"nome": "?"}, "capas": [], "titulos": []}


## Tira uma partida do disco. Só o menu chama, depois de confirmar.
static func apagar(vaga: String) -> bool:
	var ok := DirAccess.remove_absolute("%s/%s.sav" % [PASTA, vaga]) == OK
	if FileAccess.file_exists("%s/%s.ficha" % [PASTA, vaga]): DirAccess.remove_absolute("%s/%s.ficha" % [PASTA, vaga])
	return ok


## A vaga anterior só é trocada depois da gravação da nova carreira.
## Se faltar espaço, tanto o menu quanto os dois arquivos permanecem como antes.
func assumir_vaga() -> bool:
	if casa() != "auto" or not existe(): return salvar() == OK
	var dir := ProjectSettings.globalize_path(PASTA)
	var temporario := dir.path_join("anterior.tmp")
	var atual := dir.path_join("auto.sav")
	if DirAccess.copy_absolute(atual, temporario) != OK: return false
	var velha := dir.path_join("auto.ficha")
	if FileAccess.file_exists(velha): DirAccess.copy_absolute(velha, dir.path_join("anterior.ficha"))
	if salvar() != OK:
		DirAccess.remove_absolute(temporario)
		return false
	if DirAccess.rename_absolute(temporario, dir.path_join("anterior.sav")) == OK: return true
	DirAccess.rename_absolute(temporario, atual)
	return false


static func existe(vaga := "auto") -> bool:
	return FileAccess.file_exists("%s/%s.sav" % [PASTA, vaga])


## O que dizer de uma partida guardada sem abri-la inteira.
static func resumo(vaga: String) -> Dictionary:
	var a := FileAccess.open_compressed("%s/%s.sav" % [PASTA, vaga], FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if a == null: return {}
	var d = a.get_var()
	if not d is Dictionary or int(d.get("versao", 0)) != VERSAO: return {}
	var x := Mundo.new()
	x.ano0 = d.ano0
	x.estudio = d.estudio
	return {"semana": int(d.semana), "semente": d.rng_seed, "estudio": d.estudio.nome, "txt": "%s, %s em caixa, %d filmes" % [x.data_txt(int(d.semana)), x.dinheiro(d.estudio.caixa), d.filmes.values().filter(func(f): return f.get("estudio", "") == "jogador").size()]}


static func abrir(vaga := "auto") -> Mundo:
	Banco.carregar()
	var a := FileAccess.open_compressed("%s/%s.sav" % [PASTA, vaga], FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if a == null: return null
	var d = a.get_var()
	if not d is Dictionary or int(d.get("versao", 0)) != VERSAO: return null
	var m := Mundo.new()
	for c in m._campos():
		if d.has(c): m.set(c, d[c])
	m.rng.seed = d.rng_seed
	m.rng.state = d.rng_state
	if m.olheiros.is_empty(): Olheiros.comecar(m)
	if m.bastidores.is_empty(): Bastidores.comecar(m, 0)
	if m.viagens.is_empty(): Viagens.comecar(m)
	if m.jornal.is_empty(): Jornal.comecar(m)
	if m.acervo.is_empty(): Acervo.comecar(m)
	Diretoria.preparar(m)
	# Indexa as próprias referências da simulação, sem serializar cópias.
	for fonte in [m.gerados, m.tv]:
		for lista in fonte.values():
			for g in lista: m._obras[g.id] = g
	Rivais.migrar(m)
	Fundador.preparar(m)
	if m.fundador:   # carreira de versão anterior ganha o álbum e os momentos pessoais
		Vivencia.traduz(m.fundador)
		Vivencia.comecar(m)
	Trajetoria.preparar(m)
	Estrelato.preparar(m)
	Mirins.povoar(m)
	return m


# ---------------------------------------------------------------- tempo e dinheiro

func ano() -> int:
	return ano0 + semana / 52


func ano_f() -> float:
	return ano0 + semana / 52.0


func semana_abs(a: int, s: int) -> int:
	return (a - ano0) * 52 + s


func data_txt(s := -99999) -> String:
	if s == -99999: s = semana
	var dia := posmod(s, 52) * 7
	var mes := mini(11, int(dia / 30.4))
	return "%d de %s de %d" % [mini(28, int(dia - mes * 30.4) + 1), Elenco.MESES[mes], ano0 + int(floor(s / 52.0))]


func data_curta(s: int) -> String:
	var dia := posmod(s, 52) * 7
	var mes := mini(11, int(dia / 30.4))
	return "%d %s %d" % [mini(28, int(dia - mes * 30.4) + 1), String(Elenco.MESES[mes]).left(3), ano0 + int(floor(s / 52.0))]


func indice() -> float:
	return Banco.indice(ano_f())


func dinheiro(v: float) -> String:
	var s := "-" if v < 0 else ""
	v = absf(v)
	if v >= 1000.0: return s + "US$ " + ("%.2f bi" % (v / 1000.0)).replace(".", ",")
	if v < 0.000005: return "US$ 0"
	if v < 0.01:
		var d := int(round(v * 100000.0)) * 10
		return s + "US$ " + (str(d) if d < 1000 else "%d.%03d" % [d / 1000, d % 1000])
	if v < 1.0: return s + "US$ %d mil" % int(round(v * 1000.0))
	return s + "US$ " + ("%.1f mi" % v).replace(".", ",")


static func semanas_txt(n: int) -> String:
	return "1 semana" if n == 1 else "%d semanas" % n


static func gente_txt(v: float) -> String:
	if v >= 1.0: return ("%.1f milh%s" % [v, "ão" if v < 2.0 else "ões"]).replace(".", ",")
	return "%d mil" % int(v * 1000.0)


func pagar(v: float) -> void:
	estudio.caixa -= v
	estudio.gastou += v


func receber(v: float) -> void:
	estudio.caixa += v
	estudio.faturou += v


## Gasto e receita de um filme com sócio: cada lado entra com a sua parte.
func paga_filme(f: Dictionary, v: float) -> void:
	v *= 1.0 - float(f.socio.parte)
	pagar(v)
	f.gasto += v


func recebe_filme(f: Dictionary, v: float) -> void:
	v *= 1.0 - float(f.socio.fica)
	receber(v)
	f.receita += v


func fatia(iso: String) -> float:
	return Banco.fatias(ano()).get(iso, 0.0003)


func custo_fixo() -> float:
	var t := 0.014
	for d in estudio.deps: t += 0.0085 * pow(estudio.deps[d], 1.75)
	if estudio.get("sala", false): t = 0.0
	return (Fundador.fixo(self) + Diretoria.folha(self) + t * indice() * (0.08 + 0.92 * Banco.custo_pais(estudio.pais)) + Olheiros.folha(self) + Bastidores.folha(self)) * Regras.f(self, "custos")


func limite_credito() -> float:
	return maxf(0.0, (12.0 + estudio.prestigio * 1.9) * indice() * (0.06 + 0.94 * Banco.custo_pais(estudio.pais)) * (1.0 + Vivencia.efeito(self, "credito")) - estudio.divida)


## O que as produções em andamento ainda vão gastar até ficarem prontas.
func comprometido() -> float:
	var t := 0.0
	for f in filmes.values():
		if f.fase not in Producao.FASES: continue
		var parte := {"pre": 0.15, "filmagem": 0.6, "pos": 0.25}
		var k := Producao.FASES.find(f.fase)
		for i in range(k, 3):
			var n: String = Producao.FASES[i]
			var falta := 1.0 - (float(f.semana_fase) / maxf(1.0, f.prazo[n]) if i == k else 0.0)
			t += falta * (f.orcamento * parte[n] + (Producao.custo_pessoas(f) if n == "filmagem" else 0.0)) * (1.0 - (Producao.fomento_parte(self, f) if n != "pos" else 0.0)) * (1.0 - float(f.socio.parte))
	for s in series.values():
		t += Series.comprometido(s)
	return t


func juros() -> float:
	return estudio.divida * 0.09 / 52.0


func lucro(f: Dictionary) -> float:
	return f.receita - f.gasto


# ---------------------------------------------------------------- consultas

func roupa_de(p: Dictionary, ano_foto: int) -> String:
	var manual: String = vivo(p.id).get("traje_pessoal", "")
	if manual and Moda.aceita(manual, ano_foto): return manual
	return Figurino.traje(p, ano_foto)


func pessoa(id: String) -> Dictionary:
	if novatos.has(id): return novatos[id]
	if id.begins_with("chefe_"): return Concorrentes.chefe(self, id)
	if id.begins_with("b"): return bastidores.get("gente", {}).get(id, {})
	return Banco.pessoa(id)


const _VAZIO := {"rel": 0.0, "df": 0.0}

## Leitura do estado de alguém, sem criar registro.
func vivo(id: String) -> Dictionary:
	return vivos.get(id, _VAZIO)


## Estado para alterar.
func mexe(id: String) -> Dictionary:
	if not vivos.has(id): vivos[id] = {"rel": 0.0, "df": 0.0, "agenda": [], "filmes": [], "premios": []}
	return vivos[id]


func fama(id: String) -> float:
	if novatos.has(id): return clampf(novatos[id].fama + vivo(id).df, 1, 100)
	var i := Banco.linha(id)
	return clampf(Banco.famas(ano())[i] + vivo(id).df, 1.0, 100.0) if i >= 0 else 1.0


func fama_em(id: String, iso: String) -> float:
	var f := fama(id)
	var p := pessoa(id)
	if p.pais == iso:
		if novatos.has(id): return minf(100.0, f * 1.3)
		return clampf(maxf(f, Banco.fama_em_casa(p.i, ano()) + vivo(id).df), 1, 100)
	return f * (1.02 if Banco.paises.get(iso, {}).get("lingua", "") == Banco.paises.get(p.pais, {}).get("lingua", "x") else 0.97)


func nivel(dep: String) -> int:
	return mini(5, int(estudio.deps.get(dep, 1)) + Diretoria.nivel(self, dep))


func meus(fase := "") -> Array:
	return filmes.values().filter(func(f): return fase == "" or f.fase == fase)


func lancados() -> Array:
	return filmes.values().filter(func(f): return f.lancado >= 0)


func alcance_idioma(f: Dictionary) -> float:
	var fat := Banco.fatias(ano())
	var t := 0.0
	for iso in Bilheteria.praca(self, f): t += fat[iso] * Bilheteria.afinidade(self, f, iso)
	return clampf(t, 0.02, 1.5)


## Filme ou série em formato comum, seja da base real, do jogador ou inventado.
func obra(id: String) -> Dictionary:
	if filmes.has(id): return _obra_minha(filmes[id])
	if series.has(id): return Series.obra(self, series[id])
	if id.begins_with("ext_"): return Fundador.obra_externa(self, id)
	if id.begins_with("Q"):
		var n := int(id.substr(1))
		if Banco.filme_de.has(n): return Rivais.real(self, Banco.filme_de[n])
		if Banco.serie_de.has(n): return Series.real(self, Banco.serie_de[n])
		return {}
	if id.begins_with("acervo_"): return trajetos.get("arquivo", {}).get(id, {})
	return _obras.get(id, {})


func _obra_minha(f: Dictionary) -> Dictionary:
	var l: int = f.lancado if f.lancado >= 0 else (f.data if f.data >= 0 else semana)
	return {"id": f.id, "real": false, "meu": true, "titulo": f.titulo, "ano": ano0 + l / 52, "semana": l % 52, "semana_abs": l, "genero": f.genero, "genero2": f.genero2, "elenco": f.papeis.map(func(p): return p.ator), "diretor": f.equipe.direcao.id, "produtor": f.get("produtor", ""),
		"critica": f.critica, "bil": f.bilheteria if f.lancado >= 0 else 0.0, "est": false, "pais": f.get("marca", {}).get("pais", estudio.pais), "estudio": f.get("marca", {}).get("nome", estudio.nome), "n": 20, "lingua": f.lingua, "dur": int(f.corte.get("dur", f.dur)), "custo": Producao.custo_total(f), "ret": 0.5}


func noticia(tipo: String, txt: String, filme := "", quem := "") -> void:
	for anterior in noticias:
		if anterior.s != semana: break
		if anterior.tipo == tipo and anterior.txt == txt and anterior.filme == filme and anterior.quem == quem: return
	var registro := {"s": semana, "tipo": tipo, "txt": txt, "filme": filme, "quem": quem}
	noticias.push_front(registro)
	if filmes.has(filme): Jornal.registrar(self, filmes[filme], registro)
	if noticias.size() > 400: noticias.resize(400)


func postar(conta: String, txt: String, filme: String, curtidas: int, respostas: int, humor: String) -> void:
	for x in redes.slice(0, 40): if x.s == semana and x.txt == txt: return   # a mesma frase não sai de duas contas na mesma semana
	redes.push_front({"s": semana, "conta": conta, "txt": txt, "filme": filme, "curtidas": curtidas, "respostas": respostas, "humor": humor})
	if redes.size() > 160: redes.resize(160)


func mudar_relacao(id: String, v: float) -> void:
	if id == "": return
	var e := mexe(id)
	v *= 1.0 + Vivencia.efeito(self, "amizade" if v > 0.0 else "magoa")
	e.rel = clampf(e.rel + v, -100.0, 100.0)


## Quanto mais alta a fama, mais difícil subir; a queda pesa menos para quem já é lenda.
func soma_fama(id: String, v: float) -> void:
	if id == "": return
	var f := fama(id)
	mexe(id).df += v * ((100.0 - f) / 34.0 if v > 0 else 0.55)


func compromisso(id: String, de: int, ate: int, txt: String, filme: String) -> void:
	var e := mexe(id)
	e.agenda = e.agenda.filter(func(c): return c.ate >= semana and c.filme != filme)
	e.agenda.append({"de": de, "ate": ate, "txt": txt, "filme": filme})


func estender(id: String, filme: String, n: int) -> void:
	for c in vivo(id).get("agenda", []):
		if c.filme == filme: c.ate += n


func sortear(lista: Array) -> Variant:
	return lista[rng.randi() % lista.size()]


func novo_id(prefixo: String) -> String:
	contador += 1
	return prefixo + str(contador)


# ---------------------------------------------------------------- roteiros

func comprar_roteiro(id: String) -> Dictionary:
	for r in roteiros:
		if r.id == id and r.preco <= estudio.caixa:
			pagar(r.preco)
			roteiros.erase(r)
			var f := Producao.criar(self, r)
			filmes[f.id] = f
			return f
	return {}


## Encomenda: quem joga define a história, o texto sai em algumas semanas com a qualidade de quem escreveu.
func custo_encomenda(autor: String) -> float:
	if autor == Fundador.ID and fundador: return 0.0
	var t: float = pessoa(autor).talento if autor != "" else 45.0
	return snappedf((0.12 + pow(t / 100.0, 4.0) * 3.4) * indice(), 0.001)


func encomendar(o: Dictionary) -> Dictionary:
	var custo := custo_encomenda(o.get("autor", ""))
	if custo > estudio.caixa: return {}
	pagar(custo)
	var t: float = pessoa(o.autor).talento if o.get("autor", "") != "" else 45.0
	o.base = 18.0 + t * 0.55 + nivel("roteiro") * 1.7 + rng.randfn(0, 7)
	if o.get("autor", "") != "":
		var g: float = pessoa(o.autor).generos[o.genero]
		o.base += (g - 66.0) * 0.14
		mudar_relacao(o.autor, 3.0)
	var r := Roteiro.criar(self, o)
	if o.has("proposta"):   # a história já foi sorteada e aprovada; quem escreve decide a qualidade
		for k in ["papeis", "premissa", "sinopse", "gancho", "cenas", "dur", "titulo"]: r[k] = o.proposta[k].duplicate(true) if o.proposta[k] is Array else o.proposta[k]
		titulos[r.titulo] = true
	r.preco = custo
	var f := Producao.criar(self, r)
	f.reescrita_ate = semana + 4 + int(t / 20.0)
	Fundador.escrever(self, f)
	filmes[f.id] = f
	return f


func continuar_franquia(origem: Dictionary) -> Dictionary:
	return Franquias.criar(self, origem, "sequencia", {"titulo": "%s %d" % [Franquias.nome(origem), int(Franquias.de(self, origem).get("partes", 1)) + 1]})


func renomear(f: Dictionary, t: String) -> void:
	t = t.strip_edges()
	if t == "" or f.fase in ["cartaz", "catalogo"]: return
	if f.capa.get("titulo", "") == f.titulo: f.capa.titulo = t
	f.titulo = t
	if f.get("copia", {}):
		f.copia.titulo = t
		if f.copia.get("capa", {}): f.copia.capa.titulo = t
	titulos[t] = true


## Batiza uma personagem de novo e corrige a sinopse e as cenas.
func batizar(f: Dictionary, i: int, nome: String, iso := "") -> void:
	var p: Dictionary = f.papeis[i]
	var velho := Nomes.chama(p)
	p.nome = nome.strip_edges()
	if iso != "": p.iso = iso
	p.chama = Nomes.apelido(p.nome, p.get("iso", ""))
	for k in f.sinopse.size(): f.sinopse[k] = String(f.sinopse[k]).replace(velho, p.chama)
	for c in f.cenas: c.texto = String(c.texto).replace(velho, p.chama)


func custo_reescrita(f: Dictionary) -> float:
	return snappedf(0.1 * indice() + f.roteiro_preco * 0.28, 0.001)


## Reescrever com um foco: sobe a parte escolhida e às vezes desarruma outra.
func reescrever(f: Dictionary, foco := "estrutura") -> bool:
	var custo := custo_reescrita(f)
	if f.reescritas >= 4 or custo > estudio.caixa or f.get("reescrita_ate", 0) > semana: return false
	paga_filme(f, custo)
	f.reescritas += 1
	f.partes[foco] = clampf(f.partes[foco] + rng.randf_range(3.0, 13.0 - f.reescritas * 2.0) + nivel("roteiro") * 0.9, 0, 97)
	var outra: String = sortear(f.partes.keys())
	if outra != foco: f.partes[outra] = clampf(f.partes[outra] - rng.randf_range(0.0, 4.5 - nivel("roteiro") * 0.7), 3, 97)
	f.q = Roteiro.geral(f)
	f.leitura = Roteiro.ler(self, f)
	f.reescrita_ate = semana + 3
	return true


func _renovar_roteiros() -> void:
	roteiros = roteiros.filter(func(r): return semana - int(r.criado) < (26 if r.has("da_casa") else 10))
	while roteiros.size() < 9 + nivel("roteiro"):
		var o := {}
		if rng.randf() < 0.3: o.base = 20.0 + estudio.prestigio * 0.18 + nivel("roteiro") * 2.0 + 30.0 * rng.randf() + 14.0
		var r := Roteiro.criar(self, o)
		r.criado = semana - rng.randi() % 6
		roteiros.append(r)


# ---------------------------------------------------------------- equipe e elenco

func propor(f: Dictionary, id: String, cargo: String, of: Dictionary) -> Dictionary:
	var r := Elenco.propor(self, id, f, cargo, of)
	if r.r == "aceito": contratar(f, id, cargo, of)
	return r


func contratar(f: Dictionary, id: String, cargo: String, of: Dictionary) -> void:
	var c := Producao.contrato(f, cargo)
	c.merge({"cache": of.cache, "pct": of.get("pct", 0.0), "bonus": of.get("bonus", 0.0)}, true)
	if cargo.begins_with("p"): c.merge({"ator": id, "nome_cartaz": of.get("nome", false)}, true)
	else: c.id = id
	var e := mexe(id)
	if not e.has("entrou_com"): e.entrou_com = fama(id)
	if fama(id) > 70.0 or fama_em(id, estudio.pais) > 86.0:
		f.hype += 3.0
		noticia("elenco", "%s entra para %s, de %s." % [pessoa(id).nome, f.titulo, estudio.nome], f.id, id)
		Critica.comentar(self, f, "anuncio", 2)


## Desfazer um contrato antes do sinal verde custa 10% do cachê.
func dispensar(f: Dictionary, cargo: String) -> void:
	var id := Producao.quem(f, cargo)
	var c := Producao.contrato(f, cargo)
	paga_filme(f, c.cache * 0.1)
	mudar_relacao(id, -6.0)
	c.merge({"cache": 0.0, "pct": 0.0, "bonus": 0.0}, true)
	if cargo.begins_with("p"): c.merge({"ator": "", "nome_cartaz": false}, true)
	else: c.id = ""


## O departamento de elenco fecha todos os cargos vazios com os melhores nomes que cabem na verba.
func escalar_tudo(f: Dictionary) -> Array:
	var novos := []
	for c in Producao.cargos(f):
		if Producao.quem(f, c) != "": continue
		for s in Elenco.sugerir(self, f, c, 5):
			if Producao.gente(f).has(s[0]) and c.begins_with("p"): continue
			contratar(f, s[0], c, {"cache": snappedf(s[2] * 1.05, 0.001), "pct": 0.0})
			novos.append(s[0])
			break
	return novos


func motivo_sem_sinal(f: Dictionary) -> String:
	var veto := Fundador.veto(self, f)
	if veto: return veto
	if f.get("reescrita_ate", 0) > semana: return "O roteiro fica pronto em %s." % semanas_txt(f.reescrita_ate - semana)
	var falta := Producao.falta(f)
	if not falta.is_empty(): return "Falta contratar: " + ", ".join(falta.slice(0, 4)) + ("." if falta.size() <= 4 else " e mais %d." % (falta.size() - 4))
	var p := Producao.prazos(self, f)
	for c in Producao.cargos(f):
		var id := Producao.quem(f, c)
		if not Elenco.ativo(self, id): return "%s encerrou a carreira. Escolha outro nome." % pessoa(id).nome
		var recusa := Censura.aceita(self, f, id, c)
		if recusa: return "%s: %s" % [pessoa(id).nome, recusa.to_lower()]
		if c in ["musica", "montagem"]: continue
		var x := Elenco.conflito(self, id, semana + int(p.pre), semana + int(p.pre) + int(p.filmagem))
		if not x.is_empty() and x.filme != f.id: return "%s está em %s até %s." % [pessoa(id).nome, x.txt, data_txt(x.ate)]
	return ""


func sinal_verde(f: Dictionary) -> bool:
	if motivo_sem_sinal(f) != "": return false
	Producao.sinal_verde(self, f)
	Trajetoria.gravar(self, f)
	f.marca = estudio.get("marca", {"nome": estudio.nome, "pais": estudio.pais}).duplicate(true)
	for p in diretoria.equipe:
		if p.inicio <= semana and (p.obra == "" or p.obra == f.id): p.projetos.append(f.id)
	noticia("producao", "%s dá sinal verde para %s, com direção de %s." % [estudio.nome, f.titulo, pessoa(f.equipe.direcao.id).nome], f.id, f.equipe.direcao.id)
	return true


func cancelar(f: Dictionary) -> void:
	var andando: bool = f.fase in Producao.FASES
	for id in Producao.gente(f):
		if andando: mudar_relacao(id, -8.0)
		if vivos.has(id): vivos[id].agenda = vivos[id].get("agenda", []).filter(func(c): return c.filme != f.id)
	if andando:
		estudio.prestigio = maxf(1.0, estudio.prestigio - 2.0)
		noticia("producao", "%s cancela %s." % [estudio.nome, f.titulo], f.id)
	if fundador and vivos.has(Fundador.ID):
		vivos[Fundador.ID].agenda = vivos[Fundador.ID].get("agenda", []).filter(func(c): return c.filme != f.id)
	f.fase = "cancelado"
	pendencias = pendencias.filter(func(p): return p.get("filme", "") != f.id)


# ---------------------------------------------------------------- pós, teste e estreia

## Sessão-teste: a plateia responde por segmento, com algum erro, e aponta o que incomodou.
func testar_publico(f: Dictionary) -> void:
	var custo := 0.12 * indice()
	paga_filme(f, custo)
	if f.fase == "pos":
		f.comp = Producao.componentes(self, f)
	Producao.finalizar(self, f)
	var seg := {}
	for s in f.seg: seg[s] = int(clampf(f.seg[s] + rng.randfn(0, 4), 1, 99))
	f.testado = {"publico": int(clampf(f.publico_nota + rng.randfn(0, 3), 1, 99)), "critica": int(clampf(f.critica + rng.randfn(0, 5), 1, 99)), "seg": seg, "falas": _falas_teste(f), "s": semana}


func _falas_teste(f: Dictionary) -> Array:
	var v := Producao.parecer_corte(f)
	var g: Dictionary = Banco.generos[f.genero]
	if f.corte.ritmo > float(g.ritmo) + 14: v.append("Achei corrido demais, não deu tempo de gostar de ninguém.")
	if f.corte.ritmo < float(g.ritmo) - 14: v.append("Olhei o relógio duas vezes.")
	if f.corte.dur > Producao.dur_ideal(self, f) + 14: v.append("É longo. Dá para tirar uns %d minutos." % int(f.corte.dur - Producao.dur_ideal(self, f)))
	if f.corte.dur < Producao.dur_ideal(self, f) - 14: v.append("Acabou de repente. Queria saber mais dessa gente.")
	var pior: Dictionary = {}
	var melhor: Dictionary = {}
	for c in f.cenas:
		if not c.corte: continue
		if pior.is_empty() or c.nota < pior.nota: pior = c
		if melhor.is_empty() or c.nota > melhor.nota: melhor = c
	if not melhor.is_empty(): v.append("A cena \"%s\" é a melhor do filme." % melhor.nome)
	if not pior.is_empty() and pior.nota < 58: v.append("Não entendi por que a cena \"%s\" está ali." % pior.nome)
	if Producao.quimica(self, f) < 0: v.append("Não acreditei no casal principal." if f.genero in ["romance", "comedia"] else "Os dois protagonistas não parecem do mesmo filme.")
	elif Producao.quimica(self, f) > 5: v.append("Os dois protagonistas juntos são o melhor do filme.")
	if f.corte.final == "aberto" and f.publico_nota < 70: v.append("E o final? Alguém me explica o final?")
	return v.slice(0, 5)


func pode_lancar(f: Dictionary) -> bool:
	return f.fase == "pronto" and f.data < 0


func custo_lancamento(f: Dictionary, plano: Dictionary, estreia: String, alcance: String) -> float:
	var t: float = float(Banco.mercado.estreias[estreia].custo) * indice() * Bilheteria.tamanho_praca(self, f, alcance) + Bilheteria.ALCANCES[alcance][1] * indice() * (0.3 if estreia == "limitado" else 1.0)
	t += Bilheteria.operacao(self, f, estreia, alcance)
	for c in plano: t += plano[c]
	return t


func agendar(f: Dictionary, data: int, estreia: String, plano: Dictionary, alcance := "mundo", gancho := "historia") -> bool:
	var custo := custo_lancamento(f, plano, estreia, alcance)
	if data < int(f.get("reserva_festival", 0)) or not pode_lancar(f) or custo * (1.0 - float(f.socio.parte)) > estudio.caixa or data <= semana or data < int(f.get("livre_em", 0)): return false
	paga_filme(f, custo)
	f.marketing = plano.duplicate()
	f.estreia = estreia
	f.alcance = alcance
	f.gancho_campanha = gancho
	f.data = data
	_obras.erase(f.id)
	noticia("estreia", "%s marca %s para %s." % [estudio.nome, f.titulo, data_txt(data)], f.id)
	Critica.comentar(self, f, "anuncio", 2)
	return true


## Só um festival por vez, antes da estreia. Custa a cópia, a viagem e a espera.
func inscrever(f: Dictionary, fest: String) -> bool:
	var custo := 0.08 * indice()
	var c := Premios.festival(fest)
	if not c or ano() < int(c.desde) or not Viagens.aberto(self, c) or not Viagens.pode_inscrever(f): return false
	if custo * (1.0 - float(f.socio.parte)) > estudio.caixa: return false
	if filmes.values().any(func(x): return x.festival == fest and x.get("fest_fase", "") in ["inscrito", "selecionado"]): return false
	if Viagens.exclusivo(c):
		if f.get("circuito", []) or (f.data >= 0 and f.data <= semana + Viagens.semanas_ate(self, c)): return false
		if Licencas.disponivel(self, f, "*", "*", true): return false
		f.reserva_festival = semana + Viagens.semanas_ate(self, c) + 1
	paga_filme(f, custo)
	f.festival = fest
	f.fest_fase = "inscrito"
	noticia("festival", "%s entra na seleção do %s.%s" % [f.titulo, c.nome, " Primeira exibição reservada até " + data_curta(f.reserva_festival - 1) + "." if f.get("reserva_festival", 0) > semana else ""], f.id)
	return true


func retirar_festival(f: Dictionary) -> bool:
	if f.get("fest_fase", "") not in ["inscrito", "selecionado"]: return false
	var c := Premios.festival(f.festival)
	if not c: return false
	if f.get("comitiva", 0) > 0: Viagens.levar(self, f, 0)
	f.fest_fase = "retirado"
	f.reserva_festival = 0
	f.festival = ""
	noticia("festival", "%s abre mão do %s. A taxa de inscrição fica com a mostra." % [f.titulo, c.nome], f.id)
	return true


func oferta_direta(f: Dictionary) -> float:
	var disputa := 1.0
	if ano() >= 2013:   # quem mais quer o filme puxa o preço
		var l := Plataformas.leilao(self, f, 1.0, 1)
		disputa = clampf(0.72 + (l[0].valor if l else 0.0) * 0.34, 0.72, 1.2)
	return snappedf(disputa * Producao.custo_total(f) * (0.06 + pow(f.publico_nota / 100.0, 1.8) * 1.05 + Bilheteria.estrela(self, f) * 0.35) * (1.0 if ano() >= 2013 else 0.6), 0.001)


## Pular as salas: TV e vídeo nas épocas deles, streaming depois de 2013.
func vender_direto(f: Dictionary) -> void:
	if f.fase != "pronto" or f.data >= 0 or Licencas.disponivel(self, f, "*", "*", true) != "": return
	var v := oferta_direta(f)
	recebe_filme(f, v)
	var disputa := Plataformas.leilao(self, f, v, 1) if ano() >= 2013 else []
	f.janela = disputa[0].nome if disputa else comprador()
	if disputa: Plataformas.entra(self, f, disputa[0].id, 104, v, true)
	Licencas.lote(self, f, v, 104, f.janela)
	Producao.Negativo.lacrar(self, f)
	f.lancado = semana
	f.fase = "catalogo"
	Critica.resenhar(self, f)
	Critica.comentar(self, f, "estreia", 3)
	_repercutir(f, 0.7)
	Fundador.estreia(self, f)
	noticia("streaming", "%s vai direto para a %s." % [f.titulo, f.janela], f.id)


func comprador() -> String:
	var a := ano()
	if a < 1980: return sortear(["TV aberta", "rede educativa", "sessão da tarde"])
	if a < 2012: return sortear(["TV por assinatura", "distribuidora de vídeo", "TV aberta"])
	return sortear(["Netflix", "Prime Video", "MUBI", "Max", "Globoplay", "Apple TV"])


# ---------------------------------------------------------------- estúdio

func custo_melhoria(dep: String) -> float:
	return [0.0, 3.0, 9.0, 24.0, 58.0, 0.0][int(estudio.deps.get(dep, 1))] * indice() * (0.06 + 0.94 * Banco.custo_pais(estudio.pais))


func melhorar(dep: String) -> bool:
	var c := custo_melhoria(dep)
	if int(estudio.deps.get(dep, 1)) >= 5 or c > estudio.caixa: return false
	Dados.expansao(self, String(Banco.mercado.departamentos[dep].nome), c)
	pagar(c)
	estudio.deps[dep] += 1
	noticia("estudio", "%s amplia o setor de %s." % [estudio.nome, String(Banco.mercado.departamentos[dep].nome).to_lower()])
	return true


func emprestar(v: float) -> void:
	v = minf(v, limite_credito())
	estudio.divida += v
	estudio.caixa += v


func quitar(v: float) -> void:
	v = minf(minf(v, estudio.divida), maxf(0.0, estudio.caixa))
	if fundador: Fundador.amortizar(self, v)
	estudio.divida -= v
	estudio.caixa -= v


func decidir(indice_: int) -> String:
	_conta_decisao()
	var p: Dictionary = pendencias.pop_front()
	var op: Dictionary = p.opcoes[indice_]
	match p.tipo:
		"producao":
			paga_filme(filmes[p.filme], op.custo)
			return Producao.aplicar_evento(self, filmes[p.filme], op)
		"janela": return _vender_janela(filmes[p.filme], op)
		"campanha":
			pagar(op.custo)
			if temporada.has(p.cerimonia): temporada[p.cerimonia].campanha = op.forca
			return op.r
		"serie": return Series.decidir(self, p, op)
		"talento": return Olheiros.decidir(self, p, op)
		"bastidor": return Bastidores.decidir(self, p, op)
		"censura": return Censura.decidir(self, p, op)
		"rival": return Concorrentes.decidir(self, p, op)
		"vida": return Vivencia.decidir(self, p, op)
	return ""


## Conta a decisão para a lata da campanha antes de respondê-la.
func _conta_decisao() -> void:
	if not pendencias.is_empty(): Campanha.evento(self, "decisao:" + String(pendencias[0].tipo))


# ---------------------------------------------------------------- relógio

## Avança uma semana. Só anda sem decisão pendente.
func avancar() -> bool:
	if not pendencias.is_empty() or fim != "": return false
	semana += 1
	Trajetoria.semana(self)
	if semana % 52 == 0: _virada_de_ano()
	Rivais.preparar_semana(self)
	for f in filmes.values(): _andar_filme(f)
	for s in series.values(): Series.semana(self, s)
	Premios.rodar_semana(self)
	Olheiros.semana(self)
	Bastidores.semana(self)
	Viagens.semana(self)
	_mundo_real()
	for g in demanda:
		var base := Banco.entre(Banco.generos[g].moda, ano_f())
		demanda[g] = clampf(demanda[g] + rng.randfn(0, 0.011) + (base - demanda[g]) * 0.014, 0.3, 1.7)
	Diretoria.semana(self)
	Licencas.semana(self)
	Mostra.semana(self)
	pagar(custo_fixo() + juros())
	Fundador.semana(self)
	for r in recebiveis:
		if filmes.has(r.filme): recebe_filme(filmes[r.filme], r.valor)
		else:
			receber(r.valor)
			if series.has(r.filme): series[r.filme].receita += r.valor
		r.semanas -= 1
	recebiveis = recebiveis.filter(func(r): return r.semanas > 0)
	if semana % 2 == 0: _renovar_roteiros()
	estudio.negativo = estudio.negativo + 1 if estudio.caixa < 0 else 0
	var prazo := Regras.banco(self)
	if estudio.negativo == 1: noticia("estudio", ("O caixa de %s ficou negativo. O banco dá %d semanas para resolver." % [estudio.nome, prazo]) if prazo > 0 else "O caixa de %s ficou negativo." % estudio.nome)
	elif prazo > 0 and estudio.negativo >= prazo: fim = "falencia"
	if semana % 4 == 0: historico.append({"s": semana, "caixa": estudio.caixa, "prestigio": estudio.prestigio})
	_conferir_conquistas()
	Tomate.semana(self)
	Franquias.semana(self)
	Plataformas.semana(self)
	Selo.semana(self)
	Concorrentes.semana(self)
	Assistente.semana(self)
	Vivencia.semana(self)
	return true


func _andar_filme(f: Dictionary) -> void:
	match f.fase:
		"pre", "filmagem", "pos":
			var antes: String = f.fase
			paga_filme(f, Producao.avancar(self, f))
			if f.fase == "pronto":
				if f.capa_nota <= 0.0: capa_da_casa(f)
				noticia("producao", "%s está pronto para lançar." % f.titulo, f.id)
				Censura.examinar(self, f)
			else:
				if f.fase != antes and f.fase == "filmagem": noticia("producao", "Começam as filmagens de %s." % f.titulo, f.id)
				var ev := Producao.sortear_evento(self, f)
				if not ev.is_empty() and not Diretoria.delegar(self, f, ev): pendencias.append(ev)
		"pronto":
			if f.data >= 0 and f.data <= semana: _estrear(f)
		"cartaz": _semana_cartaz(f)
	Exibicao.semana(self, f)


## O departamento de arte faz algumas provas de capa e fica com a melhor.
func capa_da_casa(f: Dictionary) -> void:
	var c := Cartaz.melhor(self, f, 1 + nivel("arte"), hash(f.id))
	f.capa = c.capa
	f.capa_nota = minf(99.0, c.nota + (8.0 if Regras.tem(self, "cartazista") else 0.0))


func _estrear(f: Dictionary) -> void:
	f.fase = "cartaz"
	Producao.Negativo.lacrar(self, f)
	f.lancado = semana
	_obras.erase(f.id)
	_semana_cartaz(f)
	Critica.comentar(self, f, "estreia", 5)
	pendencias.append({"tipo": "estreia", "filme": f.id, "titulo": f.titulo, "texto": "", "opcoes": [{"t": "Continuar", "det": "", "custo": 0.0, "r": ""}]})


func _semana_cartaz(f: Dictionary) -> void:
	var renda := Bilheteria.semana(self, f)
	var liquido: float = f.parte_semana * (1.0 - Producao.percentual(f) / 100.0)
	recebe_filme(f, liquido)
	estudio.seguidores += int(f.publico_nota * renda / indice() * 6.0)
	if f.cartaz_semana == 1: noticia("estreia", "%s estreia com %s." % [f.titulo, dinheiro(renda)], f.id)
	elif f.cartaz_semana <= 4: Critica.comentar(self, f, "estreia", 1)
	if f.saiu:
		f.fase = "catalogo"
		_repercutir(f, 1.0)
		_oferecer_janela(f)


## Vida depois das salas: soma do que cada janela da época paga.
func valor_janelas(f: Dictionary) -> Dictionary:
	var a := ano_f()
	var d := {}
	for j in Banco.mercado.janelas:
		if a < float(j.desde) or a > float(j.ate): continue
		var v: float = f.bilheteria * 0.55 * Banco.entre(j.peso, a) * (0.55 + f.publico_nota / 130.0) + Producao.custo_total(f) * 0.05 * f.publico_nota / 60.0
		if f.fase in ["pronto", "pos"]: v = maxf(v, Producao.custo_total(f) * 0.025)
		if v > 0.0005 * indice(): d[j.id] = [j.nome, v]
	return d


func _oferecer_janela(f: Dictionary) -> void:
	if Licencas.disponivel(self, f, "*", "*", true) != "":
		noticia("estudio", "%s tem pré-vendas. Negocie as outras licenças na Diretoria." % f.titulo, f.id)
		return
	var js := valor_janelas(f)
	var v := 0.0
	var nomes := []
	for k in js:
		v += js[k][1]
		nomes.append(String(js[k][0]).to_lower())
	if v < 0.002 * indice(): return
	var c := comprador()
	var lances := Plataformas.leilao(self, f, v) if ano() >= 2010 else []
	var maior: Dictionary = {"t": "Vender tudo para uma só compradora", "det": dinheiro(v) + " agora", "v": v, "sem": 0, "pl": c}
	if lances: maior = _lance(lances[0])
	pendencias.append({"tipo": "janela", "filme": f.id, "titulo": "Depois das salas",
		"texto": "%s saiu de cartaz com %s no mundo. Agora vêm %s. Como explorar o filme?" % [f.titulo, dinheiro(f.bilheteria), ", ".join(nomes)],
		"opcoes": [
			maior,
			{"t": "Seguir cada janela no seu tempo", "det": dinheiro(v * 1.22) + " em 45 semanas", "v": v * 1.22, "sem": 45, "pl": "janelas"},
			{"t": "Guardar os direitos no catálogo", "det": dinheiro(v * 1.6) + " em quatro anos", "v": v * 1.6, "sem": 208, "pl": "catálogo próprio"},
			{"t": "Negociar por território", "det": "Escolher as licenças na Diretoria", "v": 0.0, "sem": -1, "pl": "manual"}] + lances.slice(1).map(_lance)})


func _lance(l: Dictionary) -> Dictionary:
	return {"t": "Fechar com a %s" % l.nome, "det": "%s agora, por %d meses. Bônus de %s se passar de %s em quatro semanas." % [dinheiro(l.valor), int(l.semanas) / 4.33, dinheiro(l.bonus), Plataformas.views(l.meta)], "v": l.valor, "sem": 0, "pl": l.nome, "svc": l.id, "semanas": l.semanas, "bonus": l.bonus, "meta": l.meta}


func _vender_janela(f: Dictionary, op: Dictionary) -> String:
	if int(op.sem) < 0: return "A mesa de licenças está aberta na Diretoria."
	if Licencas.disponivel(self, f, "*", "*", true) != "": return "Já há uma licença vigente."
	f.janela = op.pl
	if op.has("svc"): Plataformas.entra(self, f, op.svc, op.semanas, op.v)
	elif op.pl == "janelas" and ano() >= 2010:
		var l := Plataformas.leilao(self, f, op.v, 1)
		if l: Plataformas.entra(self, f, l[0].id, 52, op.v * 0.4, false, 8)
	Licencas.lote(self, f, op.v, maxi(104, op.sem), op.pl)
	if op.sem == 0:
		recebe_filme(f, op.v)
	else: recebiveis.append({"filme": f.id, "valor": op.v / op.sem, "semanas": op.sem})
	return "Acordo fechado para %s." % f.titulo


## Depois da carreira do filme: fama do elenco, prestígio do estúdio, franquia e moda do gênero.
func _repercutir(f: Dictionary, peso: float) -> void:
	var retorno: float = f.bilheteria / maxf(0.001, Producao.custo_total(f) * 2.2)
	var exito := clampf(log(maxf(0.08, retorno)) * 2.4, -4.0, 5.0) if f.bilheteria > 0 else 0.0
	exito += clampf(log(maxf(0.01, f.bilheteria / indice() / 60.0)), -1.0, 2.2) if f.bilheteria > 0 else 0.0
	Trajetoria.filme(self, f, exito)
	var arte: float = (f.critica - 60.0) * 0.07
	for c in Producao.cargos(f):
		var id := Producao.quem(f, c)
		var w: float = maxf(0.25, f.papeis[c.substr(1).to_int()].peso) if c.begins_with("p") else (0.8 if c == "direcao" else 0.3)
		soma_fama(id, (exito * 0.72 + arte * (1.0 if c.begins_with("p") else 1.3)) * peso * w)
		mudar_relacao(id, clampf(exito * 1.2 + arte * 2.0, -6.0, 12.0) * maxf(0.4, w))
		var e := mexe(id)
		if f.id not in e.filmes: e.filmes.append(f.id)
	var dp: float = (arte * 0.55 + exito * 0.3) * peso
	dp *= pow((100.0 - estudio.prestigio) / 62.0, 1.5) * 0.62 if dp > 0 else 0.8 + estudio.prestigio / 250.0
	estudio.prestigio = clampf(estudio.prestigio + dp, 1.0, 100.0)
	if f.bilheteria > 0:
		noticia("estudio", "%s fecha a carreira nas salas com %s e %s." % [f.titulo, dinheiro(f.bilheteria), "deu lucro" if lucro(f) > 0 else "ainda não se pagou"], f.id)
	demanda[f.genero] = clampf(demanda[f.genero] + exito * 0.008, 0.3, 1.7)
	Franquias.encerrou(self, f, exito)
	Selo.encerrou(self, f, peso)


# ---------------------------------------------------------------- o mundo lá fora

func _mundo_real() -> void:
	var s := semana % 52
	var a := ano()
	if s == absi(hash("marco%d" % a)) % 44 + 3 and Banco.publico.marcos.has(str(a)):
		noticia("historia", Banco.publico.marcos[str(a)])
	var cal := Rivais.calendario(self, a)
	for k in mini(24, cal.size()):
		var o: Dictionary = cal[k]
		if o.semana_abs == semana:
			var quem := ""
			if not o.elenco.is_empty(): quem = pessoa(o.elenco[0]).nome
			var dir: String = pessoa(o.diretor).nome if o.diretor != "" else ""
			noticia("mercado", "Estreia %s%s%s." % [o.titulo, ", de " + dir if dir else "", ", com " + quem if quem and quem != dir else ""], o.id)
			if alterados.has(o.id): noticia("elenco", "%s chega às salas com elenco diferente do planejado." % o.titulo, o.id)


func _virada_de_ano() -> void:
	var a := ano()
	estudio.prestigio -= maxf(0.0, estudio.prestigio - 25.0) * 0.045   # a memória do público é curta
	_fechar_anuario(a - 1)
	Trajetoria.virar_ano(self)
	Rivais.gerar_ano(self, a + 1)
	Series.gerar_ano(self, a)
	for g in tv.get(a - 16, []): _obras.erase(g.id)
	tv.erase(a - 16)
	for id in vivos:
		if id == Fundador.ID: continue
		var e: Dictionary = vivos[id]
		e.df *= 0.94
		e.rel *= 0.95
		if e.get("apos", false): continue
		var p := pessoa(id)
		if not p.ficticio and int(p.morte) == a:
			if e.rel > 5 or not e.filmes.is_empty() or id in favoritos: noticia("elenco", "%s · %d a %d. A filmografia está no memorial." % [p.nome, p.nasc, a], "", id)
		elif int(p.morte) == 0 and a > 2027 and a - int(p.nasc) > 80 and rng.randf() < (a - int(p.nasc) - 78) * 0.02:
			e.apos = true
			# gente real só deixa de aceitar papéis: nenhuma manchete inventada sobre a vida dela
			if p.ficticio and not e.filmes.is_empty(): noticia("elenco", "%s encerra a carreira." % p.nome, "", id)
	# Para o mercado não envelhecer depois que a base acaba, chegam talentos fictícios.
	if a > 2024:
		for i in 26: _novato(["ator", "ator", "ator", "ator", "direcao", "roteiro", "ator", "ator", "fotografia", "musica", "ator", "ator", "montagem"][i % 13])
	_novas_metas()


## Talento fictício que chega ao mercado por conta própria.
func _novato(papel: String) -> void:
	var iso: String = sortear(["US", "BR", "GB", "KR", "IN", "FR", "JP", "MX", "ES", "IT", "CN", "NG", "AR", "DE", "AU", "TR", "SE", "PL", estudio.pais, estudio.pais])
	var p := novo_talento(papel, iso, "M" if rng.randf() < 0.5 else "F", rng.randi_range(18, 30) if papel == "ator" else rng.randi_range(25, 40), 66.0)
	p.id = novo_id("n")
	p.fama = rng.randf_range(8, 32)
	novatos[p.id] = p


## Pessoa inventada, com nome do país e da geração dela. Só entra na partida quando alguém lhe dá um id.
func novo_talento(papel: String, iso: String, sexo: String, idade: int, media := 66.0, puxa := {}) -> Dictionary:
	var nome: String = Nomes.pessoa(rng, iso, sexo, ano() - idade)
	var t := int(clampf(rng.randfn(media, 11), 34, 97))
	var gen := {}
	for g in Banco.GEN: gen[g] = int(clampf(t * 0.62 + rng.randf_range(-4, 30), 10, 99))
	var fortes := Banco.GEN.duplicate()
	fortes.sort_custom(func(x, y): return gen[x] > gen[y])
	var at := {}
	for k in Banco.ATRIB_ATOR + Banco.ATRIB_TEC: at[k] = int(clampf(t + rng.randfn(-4, 10) + float(puxa.get(k, 0)), 12, 98))
	var alt := int(rng.randfn(Banco.ALTURA[sexo] + int(Banco.ALTURA_PAIS.get(iso, 0)), 6))
	var lingua: String = Banco.paises.get(iso, {}).get("lingua", "en")
	return {"id": "", "i": -1, "visual": hash([rng.state, nome, iso]), "nome": nome, "bits": int(Banco.PAPEIS[papel]), "sexo": sexo, "nasc": ano() - idade, "dia": rng.randi_range(1, 12) * 100 + rng.randi_range(1, 28), "morte": 0, "pais": iso, "local": "", "iso_nasc": iso,
		"altura": alt, "altura_est": false, "peso": int(pow(alt / 100.0, 2.0) * lerpf(18.3, 36.6, pow(rng.randf(), 1.68))), "peso_est": false, "linguas": [lingua] + (["en"] if rng.randf() < 0.45 and lingua != "en" else []),
		"talento": t, "atrib": at, "generos": gen, "fortes": fortes.slice(0, 3), "premios": [], "oficios": [], "desc": "talento novo", "ficticio": true, "fama": rng.randf_range(3, 9),
		"bio": "Personagem do jogo. Chegou ao mercado em %d, com %d anos, vindo %s." % [ano(), idade, Banco.do_pais(iso)] if sexo == "M" else "Personagem do jogo. Chegou ao mercado em %d, com %d anos, vinda %s." % [ano(), idade, Banco.do_pais(iso)]}


# ---------------------------------------------------------------- fechamento, metas e conquistas

## Números do ano até agora (ou do ano inteiro, se já fechou).
func resumo_ano(a: int) -> Dictionary:
	var fs := lancados().filter(func(f): return ano0 + int(f.lancado) / 52 == a)
	var bil := 0.0
	var ing := 0.0
	var cr := 0.0
	for f in fs:
		bil += f.bilheteria
		ing += f.ingressos
		cr += f.critica
	var topo := Rivais.maiores(self, a, a, 3, false, semana_abs(a, 51))
	var pr := 0
	for q in premiacoes: if q.ano == a: for c in q.cats: if c.meu: pr += 1
	return {"ano": a, "filmes": fs.size(), "bilheteria": bil, "ingressos": ing, "critica": cr / fs.size() if fs else 0.0, "faturou": estudio.faturou, "gastou": estudio.gastou, "caixa": estudio.caixa, "prestigio": estudio.prestigio, "premios": pr,
		"topo": topo.map(func(o): return [o.id, o.titulo, o.bil]), "indice": Banco.indice(a)}


func _fechar_anuario(a: int) -> void:
	anuario.append(resumo_ano(a))
	for t in metas:
		if not t.get("feita", false) and _meta_cumprida(t, anuario[-1]): _paga_meta(t)
	estudio.faturou = 0.0
	estudio.gastou = 0.0


func _novas_metas() -> void:
	var n: int = {"independente": 1, "medio": 2, "gigante": 4}[estudio.porte] + (1 if estudio.prestigio > 60 else 0)
	var i := Banco.indice(ano())
	var esc: float = {"independente": 5.0, "medio": 40.0, "gigante": 260.0}[estudio.porte] * (0.05 + 0.95 * Banco.custo_pais(estudio.pais)) * (0.6 + estudio.prestigio / 80.0)
	var op := [{"tipo": "filmes", "alvo": n, "txt": "Lançar %d filme%s no ano" % [n, "" if n == 1 else "s"], "pr": 1.5},
		{"tipo": "critica", "alvo": int(clampf(58.0 + estudio.prestigio * 0.2, 58, 78)), "pr": 2.0},
		{"tipo": "bilheteria", "alvo": snappedf(esc * i, 0.1 if esc * i > 1 else 0.01), "pr": 1.5}, {"tipo": "premio", "alvo": 1, "txt": "Ganhar um prêmio ou festival", "pr": 2.5}, {"tipo": "lucro", "alvo": 0.0, "txt": "Fechar o ano com mais receita do que despesa", "pr": 1.5}]
	op[1].txt = "Ter média %d ou mais na crítica" % op[1].alvo
	op[2].txt = "Somar %s nas bilheterias" % dinheiro(op[2].alvo)
	metas = [op[0], op[1 + rng.randi() % 2], op[3 + rng.randi() % 2]]


func _meta_cumprida(t: Dictionary, a: Dictionary) -> bool:
	match t.tipo:
		"filmes": return a.filmes >= t.alvo
		"critica": return a.filmes > 0 and a.critica >= t.alvo
		"bilheteria": return a.bilheteria >= t.alvo
		"premio": return a.premios >= t.alvo
		"lucro": return a.faturou > a.gastou
	return false


func _paga_meta(t: Dictionary) -> void:
	t.feita = true
	estudio.prestigio = minf(100.0, estudio.prestigio + t.pr * (1.05 - estudio.prestigio / 100.0))
	noticia("estudio", "Meta cumprida: %s." % String(t.txt).to_lower())


const CONQUISTAS := {"primeiro": ["Luz, câmera", "Lançar o primeiro filme"], "lucro": ["No azul", "Fechar um filme com lucro"], "acerto": ["Aplausos de pé", "Nota 90 ou mais da crítica"], "publico": ["Fila na porta", "Um milhão de ingressos com um filme"],
	"dez_mi": ["Dez milhões na sala", "Dez milhões de ingressos com um filme"], "premio": ["A primeira estatueta", "Ganhar um prêmio"], "oscar": ["E o Oscar vai para", "Ganhar o Oscar de melhor filme"], "palma": ["Tapete em Cannes", "Ganhar a Palma de Ouro"],
	"historia": ["A história mudou", "Vencer um filme que ganhou na vida real"], "olheiro": ["Eu vi primeiro", "Contratar alguém com fama abaixo de 20 que passe de 70"], "franquia": ["Trilogia", "Chegar à parte 3 de uma franquia"], "mundo": ["Passaporte carimbado", "Filmar em cinco países"],
	"serie": ["Horário nobre", "Ter uma série renovada"], "decada": ["Dez anos de estrada", "Manter o estúdio por dez anos"], "seculo": ["Testemunha do século", "Atravessar cinco décadas"], "antologica": ["Cena antológica", "Filmar uma cena que entra para a história"], "arte": ["Capa de colecionador", "Criar uma capa nota 90"]}


func _conferir_conquistas() -> void:
	var ls := lancados()
	if ls: _ganhou("primeiro")
	for f in ls:
		if f.fase == "catalogo" and lucro(f) > 0: _ganhou("lucro")
		if f.critica >= 90: _ganhou("acerto")
		if f.ingressos >= 1.0: _ganhou("publico")
		if f.ingressos >= 10.0: _ganhou("dez_mi")
		if f.premios: _ganhou("premio")
		if int(f.parte) >= 3: _ganhou("franquia")
		if f.capa_nota >= 90: _ganhou("arte")
		if f.cenas.any(func(c): return c.antologica): _ganhou("antologica")
	if semana % 13 == 0:
		var isos := {}
		for f in ls: for l in f.locais: isos[Banco.locacao(l).iso] = true
		if isos.size() >= 5: _ganhou("mundo")
		for id in vivos:
			if vivos[id].get("entrou_com", 99.0) < 20.0 and fama(id) > 70.0: _ganhou("olheiro")
		for q in premiacoes:
			for c in q.cats:
				if c.meu and c.mudou: _ganhou("historia")
				if c.meu and q.cerimonia == "oscar" and c.cat == "filme": _ganhou("oscar")
				if c.meu and q.cerimonia == "cannes": _ganhou("palma")
		if series.values().any(func(s): return s.temporada > 1): _ganhou("serie")
	if semana >= 520: _ganhou("decada")
	if semana >= 2600: _ganhou("seculo")


func _ganhou(k: String) -> void:
	if conquistas.has(k): return
	conquistas[k] = semana
	noticia("conquista", "Conquista: %s." % CONQUISTAS[k][0])
